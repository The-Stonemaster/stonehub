class_name TRDrivetrain
extends RefCounted
## Antriebsstrang eines LKW: Dieselmotor mit Leerlaufregler, automatische Kupplung, Getriebe mit
## Untersetzung (Low), zuschaltbarer Allrad (starr, ohne Mitteldifferential) und Achsdifferentiale,
## die offen oder gesperrt sein können.
##
## Freiheitsgrade q (Winkelgeschwindigkeiten in rad/s):
##   0 … n−1  Räder (positiv = vorwärts rollen)
##   n        Motor (Kurbelwelle)
##   n + 1    Getriebeausgang / Kardanwelle
## Starre Kopplungen sind Zwangsbedingungen C·q = 0:
##   Kupplung geschlossen      ω_Motor − i_Getriebe · ω_Kardan = 0
##   Achse, offenes Diff.      ω_Kardan − i_Achse · (ω_links + ω_rechts) / 2 = 0
##   Achse, gesperrt           ω_Kardan − i_Achse · ω_links = 0  und  ω_Kardan − i_Achse · ω_rechts = 0
## Daraus entsteht W = M⁻¹ − M⁻¹Cᵀ(CM⁻¹Cᵀ)⁻¹CM⁻¹: Ein Drehimpuls auf einen Freiheitsgrad (z. B. die
## Reifenreibung an Rad 2) ergibt über W die Änderung ALLER Drehzahlen, ohne die Kopplungen zu verletzen.
## So verteilt ein offenes Differential das Moment gleich auf beide Seiten (ein entlastetes Rad dreht
## durch, das andere bleibt stehen), eine Sperre zwingt beide Räder auf dieselbe Drehzahl, und im
## kleinen Gang wirkt die Trägheit des Motors mit dem Quadrat der Übersetzung auf die Räder.

enum Mode { AUTO, LOW }

const SHAFT_INERTIA := 0.6   ## Getriebeausgang + Kardanwellen (kg·m²)

var n := 0
var dof := 0
var inv_mass := PackedFloat64Array()
var q := PackedFloat64Array()
var W := PackedFloat64Array()
var P := PackedFloat64Array()

var axle_wheels: Array[PackedInt32Array] = []
var axle_drive := PackedInt32Array()   ## 1 = immer angetrieben, 2 = nur mit Allrad
var final_drive := 7.0
var gears := PackedFloat64Array()
var reverse_ratio := 6.0
var low_ratio := 2.0
var torque_max := 900.0
var curve := PackedVector2Array()      ## (Drehzahl, Faktor auf torque_max)
var idle_rpm := 700.0
var max_rpm := 2300.0
var clutch_max := 2500.0
var shift_time := 0.5

var gear := 1          ## −1 = R, 0 = N, 1 … = Vorwärtsgang
var mode := Mode.AUTO
var awd := false
var diff_lock := false
var clutch := 0.0      ## Einkupplung 0 … 1
var clutch_locked := false
var shift_timer := 0.0
var engine_torque_now := 0.0

var _key := ""
var _qe_before := 0.0
var _te_locked := 0.0
var _since_shift := 10.0


func setup(def: Dictionary) -> void:
	var axles: Array = def["axles"]
	n = axles.size() * 2
	dof = n + 2
	inv_mass.resize(dof)
	q.resize(dof)
	q.fill(0.0)
	for i in n:
		inv_mass[i] = 1.0 / float(def["wheel_inertia"])
	var eng: Dictionary = def["engine"]
	inv_mass[n] = 1.0 / float(eng["inertia"])
	inv_mass[n + 1] = 1.0 / SHAFT_INERTIA
	axle_wheels.clear()
	axle_drive = PackedInt32Array()
	for a in axles.size():
		var ax: Dictionary = axles[a]
		axle_wheels.append(PackedInt32Array([a * 2, a * 2 + 1]))
		axle_drive.append(int(ax["drive"]))
	final_drive = float(def["final_drive"])
	gears = PackedFloat64Array(def["gears"])
	reverse_ratio = float(def["reverse"])
	low_ratio = float(def["low"])
	torque_max = float(eng["torque"])
	curve = PackedVector2Array(eng["curve"])
	idle_rpm = float(eng["idle"])
	max_rpm = float(eng["max"])
	clutch_max = float(def["clutch_max"])
	shift_time = float(def["shift_time"])
	gear = 1
	mode = Mode.AUTO
	awd = false
	diff_lock = false
	clutch = 0.0
	clutch_locked = false
	shift_timer = 0.0
	q[n] = rpm_to_w(idle_rpm)
	_key = ""
	ensure_topology()


static func rpm_to_w(rpm_value: float) -> float:
	return rpm_value * TAU / 60.0


func rpm() -> float:
	return q[n] * 60.0 / TAU


## Drehzahl, die der Motor bei geschlossener Kupplung hätte (aus der Kardanwelle).
func rpm_driven() -> float:
	return absf(ratio() * q[n + 1]) * 60.0 / TAU


## Gesamtübersetzung Motor → Kardanwelle (negativ im Rückwärtsgang, 0 im Leerlauf).
func ratio() -> float:
	if gear == 0:
		return 0.0
	var r: float = -reverse_ratio if gear < 0 else gears[gear - 1]
	if mode == Mode.LOW:
		r *= low_ratio
	return r


func is_driven(axle: int) -> bool:
	var d := axle_drive[axle]
	return d == 1 or (d == 2 and awd)


## Wirksame inverse Trägheit eines Freiheitsgrads (mit allem, was starr daran hängt).
func w_eff(i: int) -> float:
	return W[i * dof + i]


## Drehimpuls j auf Freiheitsgrad k: verteilt sich über W auf alle gekoppelten Drehzahlen.
func apply(k: int, j: float) -> void:
	if j == 0.0:
		return
	for i in dof:
		q[i] += W[i * dof + k] * j


func gear_label() -> String:
	if gear < 0:
		return "R"
	if gear == 0:
		return "N"
	if mode == Mode.LOW:
		return "L"
	return "A%d" % gear


# --- Motor ----------------------------------------------------------------------------

func curve_factor(r: float) -> float:
	if curve.is_empty():
		return 1.0
	if r <= curve[0].x:
		return curve[0].y
	for i in range(1, curve.size()):
		if r <= curve[i].x:
			var a := curve[i - 1]
			var b := curve[i]
			return lerpf(a.y, b.y, (r - a.x) / maxf(b.x - a.x, 1.0))
	return curve[curve.size() - 1].y


## Motormoment bei Gaspedal 0 … 1: Volllastkurve, Schleppmoment ohne Gas,
## Leerlaufregler unter der Leerlaufdrehzahl, Abregelung über der Höchstdrehzahl.
func engine_torque(throttle: float) -> float:
	var r := rpm()
	var tmax := torque_max * curve_factor(r)
	var drag := torque_max * (0.05 + 0.04 * maxf(r, 0.0) / 1000.0)
	var t := throttle * tmax - (1.0 - throttle) * drag
	if r < idle_rpm:
		t = maxf(t, torque_max * 0.7 * clampf((idle_rpm - r) / 100.0, 0.0, 1.0))
	if r > max_rpm:
		t = minf(t, -drag * 2.0)
	return t


# --- Kupplung und Schaltung -------------------------------------------------------------

func shift_to(g: int) -> void:
	if g == gear:
		return
	gear = g
	shift_timer = shift_time
	clutch = 0.0
	clutch_locked = false
	_since_shift = 0.0
	# Zwischengas / Drehzahl angleichen (wie ein geübter Fahrer): kein Ruck beim Einkuppeln
	if gear != 0:
		q[n] = clampf(ratio() * q[n + 1], rpm_to_w(idle_rpm), rpm_to_w(max_rpm))


## Automatik wie in gängigen Offroad-Simulationen: A schaltet selbst durch die Gänge, L bleibt im ersten Gang mit
## Untersetzung, rückwärts gibt es einen Gang (mit L ebenfalls untersetzt).
func update_gearbox(dt: float, direction: int, throttle: float, speed_long: float, slipping: bool) -> void:
	shift_timer = maxf(0.0, shift_timer - dt)
	if direction < 0:
		if gear != -1:
			shift_to(-1)
		return
	if mode == Mode.LOW:
		if gear != 1:
			shift_to(1)
		return
	if gear <= 0:
		shift_to(1)
		return
	if shift_timer > 0.0:
		return
	if absf(speed_long) < 0.8 and throttle < 0.05 and gear > 1:
		shift_to(1)
		return
	var r := rpm_driven()
	_since_shift += dt
	if r > max_rpm * 0.88 and gear < gears.size() and throttle > 0.05 and not slipping:
		# nur hochschalten, wenn die Drehzahl danach nicht gleich wieder zum Zurückschalten führt
		if r * gears[gear] / gears[gear - 1] > idle_rpm * 1.6:
			shift_to(gear + 1)
	elif gear > 1 and (_since_shift > 1.2 or r < idle_rpm * 1.05):
		var r_down := r * gears[gear - 2] / gears[gear - 1]
		if r < idle_rpm * 1.3 or (throttle > 0.9 and r_down < max_rpm * 0.62):
			shift_to(gear - 1)


## Automatische Kupplung: Beim Anfahren schließt sie mit steigender Motordrehzahl, beim Rollen
## ohne Gas bleibt sie zu (Motorbremse), bis die Drehzahl in Richtung Leerlauf fällt.
func update_clutch(dt: float, throttle: float) -> void:
	var target := 0.0
	if gear != 0 and shift_timer <= 0.0:
		var w_drive := ratio() * q[n + 1]
		var w_idle := rpm_to_w(idle_rpm)
		if throttle > 0.02:
			var w_launch := rpm_to_w(idle_rpm + 250.0 + 450.0 * throttle)
			target = clampf((q[n] - w_idle * 1.02) / (w_launch - w_idle * 1.02), 0.0, 1.0)
			if w_drive > w_idle * 1.05:
				target = 1.0
		else:
			target = 1.0 if w_drive > w_idle * 1.15 else 0.0
	var rate := 10.0
	if target > clutch:
		# schnell, wenn Motor und Antrieb schon gleich schnell sind (nach dem Schalten), sonst sanft
		rate = 10.0 if absf(q[n] - ratio() * q[n + 1]) < 25.0 else 3.0
	clutch = move_toward(clutch, target, rate * dt)


# --- Schritt ----------------------------------------------------------------------------

## Vor dem Reifenlöser: Motormoment aufbringen, rutschende Kupplung berücksichtigen. Sind Motor und
## Antrieb nach dem Angleichen gleich schnell, schließt die Kupplung noch vor dem Reifenlöser – dann
## wirkt die Motorträgheit sofort mit auf die Räder.
func begin_step(dt: float, throttle: float) -> void:
	ensure_topology()
	engine_torque_now = engine_torque(throttle)
	_te_locked = 0.0
	if clutch_locked and gear != 0:
		_qe_before = q[n]
		_te_locked = engine_torque_now
		apply(n, engine_torque_now * dt)
		return
	q[n] += engine_torque_now * dt * inv_mass[n]
	if gear != 0 and clutch > 0.001:
		# Rutschende Kupplung: überträgt höchstens ihr Moment, gleicht Drehzahlen an
		var r := ratio()
		var rel := q[n] - r * q[n + 1]
		var k := inv_mass[n] + r * r * W[(n + 1) * dof + (n + 1)]
		var cap := clutch * clutch_max * dt
		var lam := clampf(rel / k, -cap, cap)
		q[n] -= lam * inv_mass[n]
		apply(n + 1, r * lam)
		if clutch >= 0.995 and absf(q[n] - r * q[n + 1]) < 1.5:
			clutch_locked = true
			ensure_topology()
	_qe_before = q[n]


## Nach dem Reifenlöser: Kupplung öffnen, wenn sie mehr Moment übertragen müsste, als sie kann.
func end_step(dt: float) -> void:
	if clutch_locked and gear != 0:
		var transmitted := (_te_locked * dt - (q[n] - _qe_before) / inv_mass[n]) / dt
		if absf(transmitted) > clutch * clutch_max * 1.05 + 1.0:
			clutch_locked = false
	if clutch_locked and (clutch < 0.995 or gear == 0):
		clutch_locked = false
	if q[n] < 0.0:
		q[n] = 0.0


# --- Kopplungen -------------------------------------------------------------------------

## Baut W und P neu, wenn sich Gang, Kupplung, Allrad oder Sperre geändert haben, und bringt die
## Drehzahlen auf die neuen Kopplungen (Drehimpuls bleibt erhalten).
func ensure_topology() -> void:
	var key := "%d|%d|%d|%d|%.5f" % [int(clutch_locked and gear != 0), int(awd), int(diff_lock), gear, ratio()]
	if key == _key:
		return
	_key = key
	_rebuild()
	var nq := PackedFloat64Array()
	nq.resize(dof)
	for i in dof:
		var s := 0.0
		for j in dof:
			s += P[i * dof + j] * q[j]
		nq[i] = s
	q = nq


func _rebuild() -> void:
	var rows: Array[PackedFloat64Array] = []
	if clutch_locked and gear != 0:
		var r := _row()
		r[n] = 1.0
		r[n + 1] = -ratio()
		rows.append(r)
	for a in axle_wheels.size():
		if not is_driven(a):
			continue
		var wl := axle_wheels[a][0]
		var wr := axle_wheels[a][1]
		if diff_lock:
			for wi in [wl, wr]:
				var r := _row()
				r[n + 1] = 1.0
				r[wi] = -final_drive
				rows.append(r)
		else:
			var r := _row()
			r[n + 1] = 1.0
			r[wl] = -final_drive * 0.5
			r[wr] = -final_drive * 0.5
			rows.append(r)
	var m := rows.size()
	W.resize(dof * dof)
	P.resize(dof * dof)
	W.fill(0.0)
	P.fill(0.0)
	for i in dof:
		W[i * dof + i] = inv_mass[i]
		P[i * dof + i] = 1.0
	if m == 0:
		return
	var A := PackedFloat64Array()
	A.resize(m * m)
	for r in m:
		for s in m:
			var sum := 0.0
			for k in dof:
				sum += rows[r][k] * inv_mass[k] * rows[s][k]
			A[r * m + s] = sum
	var ai := _invert(A, m)
	# G = M⁻¹Cᵀ · A⁻¹  (dof × m)
	var G := PackedFloat64Array()
	G.resize(dof * m)
	for i in dof:
		for s in m:
			var g := 0.0
			for r in m:
				g += inv_mass[i] * rows[r][i] * ai[r * m + s]
			G[i * m + s] = g
	for i in dof:
		for j in dof:
			var wsum := 0.0
			var psum := 0.0
			for s in m:
				wsum += G[i * m + s] * inv_mass[j] * rows[s][j]
				psum += G[i * m + s] * rows[s][j]
			W[i * dof + j] -= wsum
			P[i * dof + j] -= psum


func _row() -> PackedFloat64Array:
	var r := PackedFloat64Array()
	r.resize(dof)
	r.fill(0.0)
	return r


## Gauß-Jordan mit Spaltenpivot (kleine Matrizen, m ≤ 8).
static func _invert(a_in: PackedFloat64Array, m: int) -> PackedFloat64Array:
	var a := a_in.duplicate()
	var inv := PackedFloat64Array()
	inv.resize(m * m)
	inv.fill(0.0)
	for i in m:
		inv[i * m + i] = 1.0
	for c in m:
		var piv := c
		var best := absf(a[c * m + c])
		for r in range(c + 1, m):
			if absf(a[r * m + c]) > best:
				best = absf(a[r * m + c])
				piv = r
		if best < 1e-12:
			continue
		if piv != c:
			for k in m:
				var t := a[c * m + k]
				a[c * m + k] = a[piv * m + k]
				a[piv * m + k] = t
				t = inv[c * m + k]
				inv[c * m + k] = inv[piv * m + k]
				inv[piv * m + k] = t
		var d := 1.0 / a[c * m + c]
		for k in m:
			a[c * m + k] *= d
			inv[c * m + k] *= d
		for r in m:
			if r == c:
				continue
			var f := a[r * m + c]
			if f == 0.0:
				continue
			for k in m:
				a[r * m + k] -= f * a[c * m + k]
				inv[r * m + k] -= f * inv[c * m + k]
	return inv
