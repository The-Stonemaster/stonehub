class_name SLCar
extends RefCounted
## Fahrphysik eines Autos: Starrkörper mit Einzelradfederung, Reifen mit kombiniertem Schlupf, Motor, Kupplung,
## sequentielles Getriebe, Sperrdifferential und Handbremse. Ohne Fahrhilfen. Läuft ohne Szenenknoten.
##
## Vorn ist −Z, rechts +X. step() rechnet einen Takt (1/90 s) in vier Unterschritten. Reifen, Räder, Kupplung und
## Differential werden implizit gelöst (Reibkraft als „Zähigkeit“ K = µ·N / Schlupfgeschwindigkeit), deshalb
## bleibt alles auch bei stehendem Wagen und blockierten Rädern ruhig.
## Boden und Hindernisse liefert SLWorld (dieselben Daten wie die sichtbare Welt).

const TICK := 1.0 / 90.0
const SUB := 4
const H := TICK / SUB
const G := 9.81
const RPM := 60.0 / TAU
const SLIP_PEAK := 0.13      ## Schlupf bei größter Haftung (etwa 7,5° Schräglauf)
const SLIDE := 0.80          ## Reibwert beim vollen Rutschen, Anteil vom Spitzenwert
const REL := 0.28            ## Einlauflänge der Reifen in m
const WI := 0.95             ## Trägheit eines Rads samt Nabe

# --- Eingaben (setzt der Fahrer oder der Bot) ---
var in_steer := 0.0          ## −1 links … +1 rechts
var in_gas := 0.0
var in_brake := 0.0
var in_hand := 0.0
var in_clutch := false       ## getreten
var automatic := false

# --- Zustand ---
var pos := Vector3.ZERO      ## Schwerpunkt
var basis := Basis.IDENTITY
var vel := Vector3.ZERO
var ang := Vector3.ZERO      ## Winkelgeschwindigkeit (Welt)
var prev_pos := Vector3.ZERO
var prev_basis := Basis.IDENTITY
var steer := 0.0             ## Lenkwinkel in rad, rechts positiv
var gear := 0                ## −1 rückwärts, 0 Leerlauf, 1…
var rpm := 900.0
var we := 90.0               ## Motor in rad/s
var boost := 0.0
var clutch := 0.0            ## 0 offen … 1 geschlossen
var stalled := false
var starter := 0.0           ## Anlasser läuft noch so lange
var shift_t := 0.0           ## Zugkraftunterbrechung
var limiter := 0.0
var hand := 0.0
var spin := PackedFloat32Array([0, 0, 0, 0])      ## Raddrehzahl rad/s: VL, VR, HL, HR
var rot := PackedFloat32Array([0, 0, 0, 0])       ## Drehwinkel (Optik)
var comp := PackedFloat32Array([0, 0, 0, 0])      ## Federweg (Einfederung)
var load_n := PackedFloat32Array([0, 0, 0, 0])
var slip := PackedFloat32Array([0, 0, 0, 0])      ## Gleitgeschwindigkeit m/s
var grounded := PackedByteArray([0, 0, 0, 0])
var surf := PackedInt32Array([0, 0, 0, 0])
var contact := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var normal := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
var air_time := 0.0
var beta := 0.0              ## Driftwinkel in rad (Heck rechts/links mit Vorzeichen)
var speed := 0.0             ## m/s
var curve_rate := 0.0        ## Drehrate der Bewegungsrichtung (rad/s, geglättet) für die Kamera
var brake_heat := 0.0
var events: Array = []       ## {"type": …} – Schaltung, Aufprall, Abwürgen …

# --- Daten ---
var id := "kiesel"
var d: Dictionary = {}
var world: SLWorld
var mass := 1000.0
var inv_mass := 0.001
var inertia := Vector3.ONE   ## Hauptträgheiten im Wagen (x Nicken, y Gieren, z Rollen)
var lock := 0.8
var rate := 2.0
var radius := 0.3
var half := Vector3(0.8, 0.5, 2.1)     ## halbe Maße der Karosserie
var att := PackedVector3Array()        ## Federbein oben, relativ zum Schwerpunkt
var ks := PackedFloat32Array()
var cs := PackedFloat32Array()
var arb_f := 0.0
var arb_r := 0.0
var rest := 0.32
var mu := PackedFloat32Array()
var stiff := PackedFloat32Array()
var gears: Array = []
var final := 4.0
var diff_lock := 0.5
var acker := 0.4
var bias := 0.62
var brake_max := 0.0
var clutch_max := 0.0
var idle_w := 90.0
var red_w := 780.0
var torque_max := 150.0
var curve := PackedFloat32Array()
var _sy := PackedFloat32Array([0, 0, 0, 0])   ## eingelaufener Querschlupf (m/s)
var _head := Vector3.FORWARD
var _hit_cool := 0.0
var _auto_cool := 0.0
var _rev_wait := 0.0
var gas := 0.0               ## wirksames Gas / wirksame Bremse (die Automatik tauscht sie im Rückwärtsgang)
var brake := 0.0


func setup(car_id: String, tune: Dictionary = {}) -> void:
	id = car_id
	d = SLCars.get_car(id)
	mass = float(d["kg"]) + 75.0
	inv_mass = 1.0 / mass
	var wid := float(d["wid"])
	var lng := float(d["len"])
	var hh := float(d["h"])
	half = Vector3(wid / 2.0, 0.55, lng / 2.0)
	inertia = Vector3(mass * (lng * lng + 1.4) / 12.0 * 0.92, mass * (lng * lng + wid * wid) / 12.0 * 0.98,
		mass * (wid * wid + 1.4) / 12.0 * 1.05)
	lock = deg_to_rad(float(d["lock"]) + _t(tune, "lock") * 1.5)
	rate = deg_to_rad(float(d["rate"]))
	radius = float(d["r"])
	var base := float(d["base"])
	var fr := float(d["vorn"])
	var tr := float(d["track"]) / 2.0
	var zf := -base * (1.0 - fr)
	var zr := base * fr
	# Aufhängung oben: in Ruhelage steht der Schwerpunkt auf Höhe h
	rest = 0.34
	var mf := mass * fr / 2.0
	var mr := mass * (1.0 - fr) / 2.0
	var kf := pow(TAU * float(d["fk"]), 2.0) * mf * (1.0 + _t(tune, "sf") * 0.08)
	var kr := pow(TAU * float(d["fh"]), 2.0) * mr * (1.0 + _t(tune, "sr") * 0.08)
	ks = PackedFloat32Array([kf, kf, kr, kr])
	cs = PackedFloat32Array([0.62 * sqrt(kf * mf), 0.62 * sqrt(kf * mf), 0.62 * sqrt(kr * mr), 0.62 * sqrt(kr * mr)])
	var a := _t(tune, "arb")
	arb_f = kf * 0.55 * (1.0 - a * 0.1)
	arb_r = kr * 0.3 * (1.0 + a * 0.18)
	var yf := rest - mf * G / kf + radius - hh
	var yr := rest - mr * G / kr + radius - hh
	att = PackedVector3Array([Vector3(-tr, yf, zf), Vector3(tr, yf, zf), Vector3(-tr, yr, zr), Vector3(tr, yr, zr)])
	var muf := float(d["mu_f"]) * (1.0 - _t(tune, "pf") * 0.014)
	var mur := float(d["mu_r"]) * (1.0 - _t(tune, "pr") * 0.022)
	mu = PackedFloat32Array([muf, muf, mur, mur])
	var stf := SLIP_PEAK * (1.0 - _t(tune, "pf") * 0.03)
	var srr := SLIP_PEAK * 1.05 * (1.0 - _t(tune, "pr") * 0.03)
	stiff = PackedFloat32Array([stf, stf, srr, srr])
	gears = d["gears"]
	final = float(d["final"]) * (1.0 + _t(tune, "final") * 0.03)
	diff_lock = float(d["diff"])
	if diff_lock < 1.0:
		diff_lock = clampf(diff_lock + _t(tune, "diff") * 0.08, 0.05, 0.98)
	acker = clampf(0.4 + _t(tune, "acker") * 0.12, -0.3, 1.0)
	bias = clampf(0.64 + _t(tune, "bias") * 0.035, 0.4, 0.85)
	brake_max = mass * G * radius * 1.12
	torque_max = float(d["nm"])
	clutch_max = torque_max * 2.1
	idle_w = float(d["idle"]) / RPM
	red_w = float(d["red"]) / RPM
	curve = PackedFloat32Array(d["curve"])
	we = idle_w


static func _t(tune: Dictionary, key: String) -> float:
	return clampf(float(tune.get(key, 0)), -5.0, 5.0)


## Auto hinstellen (Punkt auf dem Boden, Richtung als Gierwinkel; 0 blickt nach −Z).
func place(p: Vector3, yaw: float) -> void:
	basis = Basis(Vector3.UP, yaw)
	pos = p + Vector3(0, float(d["h"]) + 0.02, 0)
	if world != null:
		var g := world.ground(p.x, p.z, p.y + 1.0)
		var n: Vector3 = Vector3(g.y, g.z, g.w)
		var f := -basis.z
		f = (f - n * f.dot(n)).normalized()
		basis = Basis(f.cross(n).normalized(), n, -f).orthonormalized()
		pos = Vector3(p.x, g.x, p.z) + n * (float(d["h"]) + 0.01)
	prev_pos = pos
	prev_basis = basis
	vel = Vector3.ZERO
	ang = Vector3.ZERO
	steer = 0.0
	hand = 0.0
	for i in 4:
		spin[i] = 0.0
		_sy[i] = 0.0
		comp[i] = 0.0
		slip[i] = 0.0
	gear = 1 if automatic else 0
	clutch = 0.0
	stalled = false
	starter = 0.0
	shift_t = 0.0
	boost = 0.0
	we = idle_w
	rpm = we * RPM
	air_time = 0.0
	beta = 0.0
	speed = 0.0
	curve_rate = 0.0
	_head = -basis.z


func forward() -> Vector3:
	return -basis.z


func kmh() -> float:
	return speed * 3.6


func ratio(g := gear) -> float:
	if g == 0:
		return 0.0
	if g < 0:
		return -float(gears[0]) * final * 0.95
	return float(gears[g - 1]) * final


func shift_up() -> void:
	if shift_t > 0.0 or gear >= gears.size():
		return
	gear = 1 if gear < 1 else gear + 1
	shift_t = 0.12
	events.append({"type": "gang", "up": true})


func shift_down() -> void:
	if shift_t > 0.0 or gear < 0:
		return
	if gear <= 1:
		if absf(vel.dot(forward())) > 2.0:
			return
		gear = -1
	else:
		gear -= 1
	shift_t = 0.12
	# Zwischengas-Ruck
	if gear > 0 and not stalled:
		we = minf(we + 60.0, red_w)
	events.append({"type": "gang", "up": false})


func motor_torque(w: float) -> float:
	var x := clampf(w / red_w, 0.0, 1.0) * (curve.size() - 1)
	var i := mini(int(x), curve.size() - 2)
	return torque_max * lerpf(curve[i], curve[i + 1], x - i)


## Winkel, den losgelassene Räder von selbst einnehmen (Nachlauf): Bewegungsrichtung an der Vorderachse.
func caster_angle() -> float:
	var z := absf(att[0].z)
	var f := forward()
	var v := vel + ang.cross(f * z)
	var vf := v.dot(f)
	var vr := v.dot(basis.x)
	if vf < 0.5:
		return 0.0
	return clampf(atan2(vr, vf), -lock, lock) * clampf((speed - 1.5) / 4.0, 0.0, 1.0)


# --- Takt ------------------------------------------------------------------------------------------

func step() -> void:
	prev_pos = pos
	prev_basis = basis
	_controls()
	_ground()
	for k in SUB:
		_substep()
	_collide()
	for i in 4:
		rot[i] = wrapf(rot[i] + spin[i] * TICK, -PI, PI)
	rpm = we * RPM
	_measure()


func _controls() -> void:
	# Lenkung: ausgelenkter Stick stellt den Winkel, Stick in der Mitte = Hände locker (Nachlauf)
	var a := absf(in_steer)
	var held := smoothstep(0.04, 0.16, a)
	var target := lerpf(caster_angle(), signf(in_steer) * pow(a, 1.25) * lock, held)
	var r := rate * lerpf(1.5, 1.0, held)
	steer = move_toward(steer, target, r * TICK)
	hand = move_toward(hand, in_hand, TICK / 0.08)
	_hit_cool = maxf(0.0, _hit_cool - TICK)
	# Anlasser
	if stalled:
		if starter > 0.0:
			starter -= TICK
			we = lerpf(we, idle_w * 0.6, 0.1)
			if starter <= 0.0:
				stalled = false
				we = idle_w
				events.append({"type": "an"})
		elif in_clutch or automatic:
			starter = 0.8
			events.append({"type": "anlasser"})
	gas = in_gas
	brake = in_brake
	if automatic:
		_automatic()
		if gear < 0:
			gas = in_brake
			brake = in_gas
	# Kupplung: treten geht sofort, loslassen schnappt – nur beim Anfahren schließt sie weich (0,35 s)
	if shift_t > 0.0:
		shift_t -= TICK
	var open := in_clutch or stalled or gear == 0 or shift_t > 0.0
	if open:
		clutch = maxf(0.0, clutch - TICK / 0.05)
	else:
		var slow := speed < 4.0 and absf(we - absf(_input_speed())) > 30.0
		clutch = minf(1.0, clutch + TICK / (0.35 if slow else 0.06))
		if automatic and not stalled:
			# Anti-Abwürgen: unter ca. 1,4-facher Leerlaufdrehzahl nur schleifen lassen
			var free := clampf((we - idle_w * 1.05) / (idle_w * 0.7), 0.0, 1.0)
			if absf(_input_speed()) < idle_w * 1.3:
				clutch = minf(clutch, free * (0.35 + 0.65 * gas))


func _input_speed() -> float:
	return (spin[2] + spin[3]) * 0.5 * ratio()


func _automatic() -> void:
	_auto_cool = maxf(0.0, _auto_cool - TICK)
	var vf := vel.dot(forward())
	if gear == 0:
		gear = 1
	if gear < 0:
		# Rückwärts: L2 fährt, R2 bremst; steht der Wagen, geht es mit Gas wieder vorwärts
		if in_gas > 0.1 and vf > -0.8:
			gear = 1
			shift_t = 0.12
		return
	# Aus dem Stand: Bremse halten legt den Rückwärtsgang ein
	if absf(vf) < 0.6 and in_brake > 0.3 and in_gas < 0.1:
		_rev_wait += TICK
		if _rev_wait > 0.35:
			gear = -1
			shift_t = 0.12
			_rev_wait = 0.0
			return
	else:
		_rev_wait = 0.0
	if shift_t > 0.0 or _auto_cool > 0.0 or in_clutch:
		return
	var up_at := red_w * lerpf(0.62, 0.965, in_gas)
	if gear < gears.size() and we > up_at and clutch > 0.9:
		# Drehen nur die Räder durch, lohnt höher schalten erst am Begrenzer
		shift_up()
		_auto_cool = 0.5
	elif gear > 1:
		var next := we * float(gears[gear - 2]) / float(gears[gear - 1])
		var low := lerpf(0.26, 0.46, in_gas) if absf(beta) < 0.25 and rear_slip() < 2.5 else 0.3
		if we < red_w * low and next < red_w * 0.8 and hand < 0.3:
			shift_down()
			_auto_cool = 0.55


## Boden unter jedem Rad einmal je Takt (als Ebene für alle Unterschritte).
func _ground() -> void:
	var up := basis.y
	for i in 4:
		var top := pos + basis * att[i]
		var wp := top - up * (rest + radius - comp[i])
		var g := world.ground(wp.x, wp.z, wp.y + 0.6)
		contact[i] = Vector3(wp.x, g.x, wp.z)
		normal[i] = Vector3(g.y, g.z, g.w)
		surf[i] = world.surface(wp.x, wp.z, g.x)


func _substep() -> void:
	var up := basis.y
	var f := -basis.z
	var rt := basis.x
	var force := Vector3(0, -G * mass, 0)
	var torque := Vector3.ZERO
	# Federung
	var reach := rest + radius
	var n_load := [0.0, 0.0, 0.0, 0.0]
	var arm := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for i in 4:
		var rel := basis * att[i]
		var n := normal[i]
		var un := up.dot(n)
		var c := 0.0
		if un > 0.25:
			var dist := (pos + rel - contact[i]).dot(n) / un
			c = reach - dist
		if c <= 0.0:
			comp[i] = 0.0
			grounded[i] = 0
			continue
		grounded[i] = 1
		comp[i] = minf(c, rest + 0.08)
		var ra := rel - up * (reach - c)
		arm[i] = ra
		var vn := (vel + ang.cross(ra)).dot(n)
		var fs := ks[i] * c - vn * cs[i] * (1.0 if vn < 0.0 else 1.5) * 2.0
		if c > 0.2:
			fs += (c - 0.2) * (c - 0.2) * mass * 2600.0   # Anschlag
		n_load[i] = fs
	var df := (comp[0] - comp[1]) * arb_f
	var dr := (comp[2] - comp[3]) * arb_r
	n_load[0] += df
	n_load[1] -= df
	n_load[2] += dr
	n_load[3] -= dr
	# Lenkwinkel je Rad (Ackermann)
	var k_a := acker * 0.28 * steer * absf(steer)
	var st_l := steer - k_a
	var st_r := steer + k_a
	# Reifen: Zähigkeit K je Rad
	var kk := [0.0, 0.0, 0.0, 0.0]
	var vx := [0.0, 0.0, 0.0, 0.0]
	var vy := [0.0, 0.0, 0.0, 0.0]
	var fd := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var sd := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var lim := [0.0, 0.0, 0.0, 0.0]
	var roll := [0.0, 0.0, 0.0, 0.0]
	var nom := mass * G * 0.25
	for i in 4:
		var nl: float = n_load[i]
		if grounded[i] == 0 or nl <= 0.0:
			load_n[i] = 0.0
			slip[i] = 0.0
			continue
		load_n[i] = nl
		var n := normal[i]
		var sa := 0.0
		if i == 0:
			sa = st_l
		elif i == 1:
			sa = st_r
		var wf := f
		if sa != 0.0:
			wf = f * cos(sa) + rt * sin(sa)
		wf = (wf - n * wf.dot(n)).normalized()
		var ws := wf.cross(n)
		fd[i] = wf
		sd[i] = ws
		var v: Vector3 = vel + ang.cross(arm[i])
		var x := v.dot(wf)
		var y := v.dot(ws)
		# Einlauf quer
		var blend := minf(1.0, (absf(x) + absf(y) * 0.6 + 2.5) * H / REL)
		_sy[i] += (y - _sy[i]) * blend
		y = _sy[i]
		vx[i] = x
		vy[i] = y
		var sx := spin[i] * radius - x
		var vs := sqrt(sx * sx + y * y)
		slip[i] = vs
		var vref := maxf(maxf(absf(x), absf(spin[i] * radius)), 3.0)
		var su := surf[i]
		var s := vs / vref / (stiff[i] * SLWorld.SURF_SOFT[su])
		# Kennlinie: linear in die Spitze, danach sanfter Abfall auf den Gleitwert
		var q: float
		if s < 1.0:
			q = s * (1.5 - 0.5 * s * s)
		else:
			var e := (s - 1.0)
			q = SLIDE + (1.0 - SLIDE) / (1.0 + e * e * 0.35)
		var m := mu[i] * SLWorld.SURF_MU[su] * (1.0 - 0.06 * (nl / nom - 1.0))
		var fmax := maxf(0.0, m) * nl
		lim[i] = fmax
		if vs < 0.0005:
			kk[i] = fmax * 1.5 / (stiff[i] * SLWorld.SURF_SOFT[su] * vref)
		else:
			kk[i] = fmax * q / vs
		roll[i] = SLWorld.SURF_ROLL[su] * nl
	# Vorderräder: frei rollend + Bremse
	var bt := brake * brake_max
	var bf := bt * bias * 0.5 * H
	var br := (bt * (1.0 - bias) * 0.5 + hand * mass * G * radius * 0.75) * H
	var r2 := radius * radius
	for i in 2:
		var am: float = WI + H * kk[i] * r2
		var w: float = (WI * spin[i] + H * kk[i] * radius * vx[i]) / am
		spin[i] = move_toward(w, 0.0, bf / am)
	# Motor
	var thr := 0.0 if (shift_t > 0.0 or limiter > 0.0 or stalled) else gas
	if limiter > 0.0:
		limiter -= H
	elif we > red_w and not stalled:
		limiter = 0.045
		events.append({"type": "begrenzer"})
	var full := motor_torque(we)
	var tb := float(d["turbo"])
	if tb > 0.0:
		var want := thr * clampf((we / red_w - 0.25) * 2.6, 0.0, 1.0)
		var lag := float(d["lag"])
		boost += (want - boost) * H / (lag if want > boost else lag * 0.35)
		full *= 1.0 - tb + tb * boost
	var te := full * thr - (torque_max * 0.1 + torque_max * 0.12 * we / red_w) * (1.0 - thr)
	if stalled:
		te = -we * 0.5
	elif we < idle_w and thr < 0.3:
		te += (idle_w - we) * torque_max * 0.02
	var ie := float(d["ie"])
	we = maxf(0.0, we + te / ie * H)
	# Hinterachse ohne Antrieb
	var a2: float = WI + H * kk[2] * r2
	var a3: float = WI + H * kk[3] * r2
	var w2: float = (WI * spin[2] + H * kk[2] * radius * vx[2]) / a2
	var w3: float = (WI * spin[3] + H * kk[3] * radius * vx[3]) / a3
	# Kupplung: Moment, das beide Seiten gleich schnell macht, begrenzt durch den Anpressdruck
	var gr := ratio()
	var axle := 0.0
	if gr != 0.0 and clutch > 0.0:
		var win := (w2 + w3) * 0.5 * gr
		var inv := 1.0 / ie + gr * gr * 0.25 * (1.0 / a2 + 1.0 / a3)
		var cap := clutch_max * clutch * clutch
		var tc := clampf((we - win) / (H * inv), -cap, cap)
		we = maxf(0.0, we - tc / ie * H)
		axle = tc * gr * 0.94
		w2 += axle * 0.5 * H / a2
		w3 += axle * 0.5 * H / a3
		if we < idle_w * 0.55 and not stalled and not automatic:
			stalled = true
			events.append({"type": "abgewuergt"})
	# Bremse und Handbremse hinten
	w2 = move_toward(w2, 0.0, br / a2)
	w3 = move_toward(w3, 0.0, br / a3)
	# Differential: gleicht die Räder an, soweit die Sperre es hergibt
	var need := (w2 - w3) / (H / a2 + H / a3)
	if diff_lock < 1.0:
		var share := diff_lock if axle >= 0.0 else diff_lock * float(d["coast"]) / float(d["diff"])
		var cap2 := 45.0 + absf(axle) * share * 0.5
		need = clampf(need, -cap2, cap2)
	w2 -= need * H / a2
	w3 += need * H / a3
	spin[2] = w2
	spin[3] = w3
	# Kräfte auf den Wagen
	for i in 4:
		if load_n[i] <= 0.0:
			continue
		var fx: float = kk[i] * (spin[i] * radius - vx[i])
		var fy: float = -kk[i] * vy[i]
		var mag := sqrt(fx * fx + fy * fy)
		var fl: float = lim[i]
		if mag > fl and mag > 0.001:
			fx *= fl / mag
			fy *= fl / mag
		fx -= clampf(vx[i] * 2.0, -1.0, 1.0) * float(roll[i])
		var ft: Vector3 = fd[i] * fx + sd[i] * fy + normal[i] * load_n[i]
		force += ft
		torque += (arm[i] as Vector3).cross(ft)
	# Luft
	var sp := vel.length()
	force -= vel * sp * float(d["cd"]) * 0.62
	# Starrkörper
	vel += force * inv_mass * H
	var lw := basis.transposed() * ang
	var lt := basis.transposed() * torque
	lt -= lw.cross(lw * inertia)
	lw += lt / inertia * H
	lw *= 1.0 - 0.05 * H
	ang = basis * lw
	pos += vel * H
	var an := ang.length()
	if an > 1e-6:
		basis = (Basis(ang / an, an * H) * basis)
	basis = basis.orthonormalized()


# --- Stöße -----------------------------------------------------------------------------------------

func _collide() -> void:
	# Karosserie gegen den Boden (Überschlag, harte Landung)
	var low := -float(d["h"]) + 0.14
	var roof := 1.3 - float(d["h"])
	if basis.y.y < 0.75 or air_time > 0.1 or comp[0] + comp[1] + comp[2] + comp[3] > 0.7:
		for i in 8:
			var lp := Vector3(half.x * (1.0 if i & 1 else -1.0), roof if i & 2 else low, half.z * (0.95 if i & 4 else -0.95))
			if i & 2:
				lp.x *= 0.7
				lp.z *= 0.45
			var r := basis * lp
			var p := pos + r
			var g := world.ground(p.x, p.z, p.y + 0.8)
			var n := Vector3(g.y, g.z, g.w)
			var pen := (g.x - p.y) * n.y
			if pen > 0.0:
				_impulse(r, n, 0.1, 0.4)
				pos += n * minf(pen, 0.2) * 0.3
	# Wände und Hindernisse
	for h: Array in world.hits(pos, basis, half):
		var n: Vector3 = h[0]
		var pen: float = h[1]
		var r: Vector3 = h[2]
		pos += n * pen
		var dv := _impulse(r, n, 0.18, 0.22)
		if dv > 0.8 and _hit_cool <= 0.0:
			_hit_cool = 0.12
			events.append({"type": "aufprall", "dv": dv, "pos": pos + r, "n": n, "art": h[3]})
		elif dv > 0.02:
			events.append({"type": "schleifen", "pos": pos + r, "n": n, "art": h[3]})


## Stoß an der Stelle r (relativ zum Schwerpunkt). Rückgabe: Geschwindigkeitsänderung des Wagens in m/s.
func _impulse(r: Vector3, n: Vector3, e: float, fr: float) -> float:
	var v := vel + ang.cross(r)
	var vn := v.dot(n)
	if vn >= 0.0:
		return 0.0
	var jn := -vn * (1.0 + (e if vn < -1.5 else 0.0)) / (inv_mass + _ang_term(r, n))
	var vt := v - n * vn
	var j := n * jn
	var tl := vt.length()
	if tl > 0.01:
		var t := vt / tl
		var jt := minf(tl / (inv_mass + _ang_term(r, t)), fr * jn)
		j -= t * jt
	vel += j * inv_mass
	ang += _inv_i(r.cross(j))
	return jn * inv_mass


func _inv_i(t: Vector3) -> Vector3:
	return basis * ((basis.transposed() * t) / inertia)


func _ang_term(r: Vector3, n: Vector3) -> float:
	return _inv_i(r.cross(n)).cross(r).dot(n)


func _measure() -> void:
	var flat := Vector3(vel.x, 0, vel.z)
	speed = vel.length()
	var on := grounded[0] + grounded[1] + grounded[2] + grounded[3]
	air_time = 0.0 if on >= 2 else air_time + TICK
	var f := forward()
	var ff := Vector3(f.x, 0, f.z).normalized()
	if flat.length() > 1.0:
		var dirv := flat.normalized()
		beta = ff.signed_angle_to(dirv, Vector3.UP)
		var turn := _head.signed_angle_to(dirv, Vector3.UP) / TICK
		curve_rate += (clampf(turn, -3.0, 3.0) - curve_rate) * 0.07
		_head = dirv
	else:
		beta = 0.0
		curve_rate *= 0.95
		_head = ff
	if brake > 0.3 and speed > 8.0:
		brake_heat = minf(1.0, brake_heat + brake * speed * TICK * 0.018)
	else:
		brake_heat = maxf(0.0, brake_heat - TICK * 0.35)


func take_events() -> Array:
	var e := events
	events = []
	return e


func rear_slip() -> float:
	return (slip[2] + slip[3]) * 0.5


func upside_down() -> bool:
	return basis.y.y < 0.35
