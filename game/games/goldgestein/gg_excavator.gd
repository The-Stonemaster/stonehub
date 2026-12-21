class_name GGExcavator
extends GGVehicle
## Kettenbagger mit ISO-Steuerung:
##   linker Stick ↔ Oberwagen schwenken, ↕ Stiel aus/ein · rechter Stick ↕ Ausleger senken/heben, ↔ Löffel
##   ankippen (links, Löffel füllt sich) / auskippen (rechts) · R2/L2 fahren vorwärts/rückwärts · Steuerkreuz ←/→
##   auf der Stelle drehen · R1 gehalten: Feingang.
##
## Hydraulik: Jeder Zylinder hat eine Höchstgeschwindigkeit und eine Kraftgrenze; die Pumpe teilt ihren Strom auf
## alle bewegten Zylinder auf. Last je Gelenk = Gewicht von Ausleger, Stiel, Löffel und Ladung + Grabwiderstand
## (über die Hebelarme). Übersteigt die Last die Kraftgrenze, bleibt das Gelenk stehen (Druckbegrenzung) – der
## Fahrer sieht es am Druck. Der Grabwiderstand wirkt am Löffel auf den ganzen Bagger: drückt man den Löffel in
## harten Boden, hebt sich der Unterwagen. Ausleger und Ladung verlagern den Schwerpunkt (Kippen ist möglich).

const LIM := [[-0.78, 1.08], [-2.75, -0.5], [-2.75, 0.62]]   ## Ausleger, Stiel (zum Ausleger), Löffel (zum Stiel)
const PUMP := 1.9               ## Pumpenstrom in „vollen Zylinderbewegungen“

var swing := 0.0
var swing_v := 0.0
var q := PackedFloat64Array([0.35, -1.75, -1.6])
var qd := PackedFloat64Array([0.0, 0.0, 0.0])
var tau_load := PackedFloat64Array([0.0, 0.0, 0.0])
var bucket_vol := 0.0
var bucket_gold := 0.0
var bucket_kv := PackedFloat32Array([0.0, 0.0, 0.0])
var dug_total := 0.0
var spilled := 0.0
var dig_force := 0.0
var dig_dir := Vector3.ZERO
var rock_hit := false
var blocked_claim := 0
var cutting := 0.0               ## Abtrag in diesem Takt (m³) – Ton
var house_y := 0.5
var boom_pivot := Vector3.ZERO
var l1 := 2.5
var l2 := 1.3
var l3 := 0.6
var bucket_w := 0.6
var cap := 0.25
var m_boom := 300.0
var m_stick := 150.0
var m_bucket := 150.0
var m_house := 2000.0
var house_com := Vector3.ZERO
var art: Dictionary = {}
var tool := GGTool.new()
var _tip_prev := Vector3.ZERO
var _f_dig := Vector3.ZERO
var _cmd_dir := Vector3.ZERO
var _edge_pt: ToolPt
var _heel_pt: ToolPt
var _tip_l_prev := Vector3.ZERO
var _heel_l_prev := Vector3.ZERO     ## gewollte Bewegungsrichtung der Zahnspitze (Welt)


func setup(vid: String, t: GGTerrain, w: Node, with_art := true) -> void:
	setup_body(vid, t, w)
	var d := def
	house_y = float(d["house_y"])
	boom_pivot = d["boom_pivot"]
	l1 = float(d["l1"])
	l2 = float(d["l2"])
	l3 = float(d["l3"])
	bucket_w = float(d["bucket_w"])
	cap = float(d["bucket_cap"])
	m_boom = float(d["m_boom"])
	m_stick = float(d["m_stick"])
	m_bucket = float(d["m_bucket"])
	var mb := float(d["mass_base"])
	m_house = mb * 0.6
	var house: Vector3 = d["house"]
	house_com = Vector3(0, house.y * 0.45, house.z * 0.24)   # Gegengewicht hinten (im Oberwagen, über dem Drehkranz)
	var tw := float(d["track_w"])
	var gauge := float(d["track_gauge"])
	var tl := float(d["track_len"])
	var th := float(d["track_h"])
	set_base_mass(mb, Vector3(0, th * 0.55, 0), Vector3(gauge + tw, th + house.y, tl))
	var weight := (mb + m_boom + m_stick + m_bucket) * G
	add_track(gauge, tl, 0.0, 6, weight * 0.5)
	belt_force = float(d["track_force"])
	belt_inv_m = 1.0 / (mb * 0.06)
	add_boxes([
		[Vector3(0, th * 0.5, 0), Vector3(gauge + tw, th, tl + 0.3)],
		[Vector3(0, house_y + house.y * 0.5, house.z * 0.05), Vector3(house.x, house.y, house.z)],
	], [
		[Vector3(0, th * 0.62, 0), Vector3(gauge + tw * 0.6, th * 0.6, tl * 0.92)],
		[Vector3(0, house_y + house.y * 0.6, 0), Vector3(house.x * 0.9, house.y * 0.8, house.z * 0.9)],
	])
	_edge_pt = add_tool()
	_heel_pt = add_tool()
	if with_art:
		art = GGModels.build_excavator(self)


# --- Kinematik (Arbeitsebene: f nach vorne, u nach oben, Ursprung am Auslegerlager) -------------------------

func house_xf() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, swing), Vector3(0, house_y, 0))


## Punkte der Arbeitsebene: [Stielgelenk, Löffelgelenk, Zahnspitze] als (f, u)
func plane_points() -> Array[Vector2]:
	var a1 := q[0]
	var a2 := a1 + q[1]
	var a3 := a2 + q[2]
	var p1 := Vector2(cos(a1), sin(a1)) * l1
	var p2 := p1 + Vector2(cos(a2), sin(a2)) * l2
	var tip := p2 + Vector2(cos(a3), sin(a3)) * l3
	return [p1, p2, tip]


func bucket_abs() -> float:
	return q[0] + q[1] + q[2]


## Arbeitsebene → lokal im Oberwagen
func plane_to_house(p: Vector2, side := 0.0) -> Vector3:
	return boom_pivot + Vector3(side, p.y, -p.x)


func plane_to_world(p: Vector2, side := 0.0) -> Vector3:
	return global_transform * (house_xf() * plane_to_house(p, side))


func tip_world() -> Vector3:
	return plane_to_world(plane_points()[2])


## Öffnung des Löffels (Normale) in Weltkoordinaten
func mouth_world() -> Vector3:
	var a3 := bucket_abs()
	var m := Vector2(sin(a3), -cos(a3))
	return (global_transform.basis * house_xf().basis * Vector3(0, m.y, -m.x)).normalized()


func fill() -> float:
	return clampf(bucket_vol / cap, 0.0, 1.5)


## Gelenkwinkel für eine Zahnspitze bei (f, u) in der Arbeitsebene mit Löffelwinkel a3 (absolut).
## Leeres Ergebnis, wenn unerreichbar. (Für den Test-Bot und die Vorschau.)
func ik(f: float, u: float, a3: float) -> PackedFloat64Array:
	var wrist := Vector2(f, u) - Vector2(cos(a3), sin(a3)) * l3
	var d := wrist.length()
	if d > l1 + l2 - 0.01 or d < absf(l1 - l2) + 0.01:
		return PackedFloat64Array()
	var c2 := (d * d - l1 * l1 - l2 * l2) / (2.0 * l1 * l2)
	var q2 := -acos(clampf(c2, -1.0, 1.0))
	var q1 := atan2(wrist.y, wrist.x) - atan2(l2 * sin(q2), l1 + l2 * cos(q2))
	var q3 := wrapf(a3 - q1 - q2, -PI * 1.5, PI * 0.5)
	return PackedFloat64Array([q1, q2, q3])


## Wie ik(), aber nur innerhalb der Gelenkanschläge; probiert Löffelwinkel um a3 herum (±0,8 rad).
func ik_limited(f: float, u: float, a3: float) -> PackedFloat64Array:
	for k in 9:
		var da := (0.1 * ((k + 1) / 2)) * (1.0 if k % 2 == 1 else -1.0)
		var q_try := ik(f, u, a3 + da)
		if q_try.is_empty():
			continue
		var ok := true
		for j in 3:
			if q_try[j] < float(LIM[j][0]) - 0.001 or q_try[j] > float(LIM[j][1]) + 0.001:
				ok = false
		if ok:
			return q_try
	return PackedFloat64Array()


## Stick-Eingaben, die die Gelenke Richtung Ziel bewegen (P-Regler, für den Test-Bot).
func steer_to(target: PackedFloat64Array, swing_target: float, gain := 2.5) -> float:
	var rates: Array = def["rate"]
	var e0 := target[0] - q[0]
	var e1 := target[1] - q[1]
	var e2 := target[2] - q[2]
	var es := wrapf(swing_target - swing, -PI, PI)
	in_ry = clampf(e0 * gain / float(rates[1]) * 0.6 + signf(e0) * 0.2, -1.0, 1.0) if absf(e0) > 0.01 else 0.0
	in_ly = clampf(-(e1 * gain / float(rates[2]) * 0.6 + signf(e1) * 0.2), -1.0, 1.0) if absf(e1) > 0.01 else 0.0
	in_rx = clampf(e2 * gain / float(rates[3]) * 0.6 + signf(e2) * 0.2, -1.0, 1.0) if absf(e2) > 0.015 else 0.0
	in_lx = clampf(-(es * gain / float(rates[0]) * 0.8 + signf(es) * 0.2), -1.0, 1.0) if absf(es) > 0.01 else 0.0
	return absf(e0) + absf(e1) + absf(e2) + absf(es)


# --- Takt --------------------------------------------------------------------------------------------------

func vehicle_step(dt: float) -> void:
	var fine := 0.45 if in_fine else 1.0
	var rates: Array = def["rate"]
	var torque: Array = def["torque"]
	# Sollwerte aus den Sticks (ISO)
	var u_sw := -_dz(in_lx)
	var u := PackedFloat64Array([_dz(in_ry), -_dz(in_ly), _dz(in_rx)])
	var want := PackedFloat64Array([u[0] * float(rates[1]), u[1] * float(rates[2]), u[2] * float(rates[3])])
	for j in 3:
		want[j] *= fine
	# Pumpe teilt den Strom
	var demand := absf(u[0]) + absf(u[1]) * 0.9 + absf(u[2]) * 0.6 + absf(u_sw) * 0.7
	var share := minf(1.0, PUMP / maxf(demand, 0.001))
	var sw_target := u_sw * float(rates[0]) * fine * share
	_command_dir(want, share, sw_target)
	# Lasten je Gelenk: Gewicht + Grabwiderstand (aus dem letzten Takt)
	_loads()
	var pmax := 0.0
	for j in 3:
		var rate := want[j] * share
		var tmax := float(torque[j + 1])
		var load := tau_load[j]
		var against := rate * load < 0.0
		var r := absf(load) / tmax
		if absf(rate) > 1e-4:
			pmax = maxf(pmax, r)
			if against:
				rate *= clampf(1.0 - pow(r, 4.0), 0.0, 1.0)
		else:
			pmax = maxf(pmax, r * 0.6)
		var nq := clampf(q[j] + rate * dt, float(LIM[j][0]), float(LIM[j][1]))
		qd[j] = (nq - q[j]) / dt
		q[j] = nq
	pressure = clampf(pmax, 0.0, 1.0)
	# Schwenken mit Beschleunigung; Seitenlast am Löffel (im Boden) bremst das Schwenken
	var axis_w := global_transform * Vector3(0, house_y, 0)
	var t_sw := (tip_world() - axis_w).cross(_f_dig).dot(global_transform.basis.y)
	var sw_max := float(torque[0])
	if sw_target * t_sw < 0.0:
		sw_target *= clampf(1.0 - pow(absf(t_sw) / sw_max, 4.0), 0.0, 1.0)
	swing_v = move_toward(swing_v, sw_target, float(def["swing_acc"]) * dt)
	swing = wrapf(swing + swing_v * dt, -PI, PI)
	# Fahren: R2/L2 vor/zurück, Steuerkreuz drehen
	var vt := float(def["track_speed"])
	var drive := (clampf(in_gas, 0.0, 1.0) - clampf(in_brake, 0.0, 1.0)) * vt
	var turn := clampf(in_turn, -1.0, 1.0) * vt * 0.75
	belt_cmd[0] = drive + turn
	belt_cmd[1] = drive - turn
	if absf(drive) < 0.01 and absf(turn) < 0.01:
		belt_cmd[0] = 0.0
		belt_cmd[1] = 0.0
	# Motor (Ton): Last aus Hydraulik und Fahren
	var hyd := clampf(demand * 0.5, 0.0, 1.0) * (0.6 + 0.4 * pressure)
	var trav := clampf((absf(belt_cmd[0]) + absf(belt_cmd[1])) / (2.0 * vt), 0.0, 1.0)
	engine_load = clampf(maxf(hyd, trav * 0.8), 0.0, 1.0)
	engine_rpm = lerpf(engine_rpm, 900.0 + 1300.0 * maxf(engine_load, 0.35 if controlled else 0.0), minf(1.0, dt * 3.0))
	_dig(dt)
	_weights()
	if art.size() > 0:
		GGModels.update_excavator(self, dt)


## Richtung, in die die Zahnspitze nach den Sticks gehen soll (für den Widerstand – auch wenn sie steht).
func _command_dir(want: PackedFloat64Array, share: float, sw_target: float) -> void:
	var p0 := plane_points()[2]
	var bak := q.duplicate()
	for j in 3:
		q[j] += want[j] * share * 0.05
	var p1 := plane_points()[2]
	q = bak
	var hb := global_transform.basis * house_xf().basis
	var dp := p1 - p0
	var d := hb * Vector3(0, dp.y, -dp.x)
	var th := plane_to_house(p0)
	d += hb.y.cross(hb * Vector3(th.x, 0, th.z)) * sw_target * 0.05
	_cmd_dir = d.normalized() if d.length() > 1e-5 else Vector3.ZERO


static func _dz(v: float) -> float:
	var a := absf(v)
	if a < 0.12:
		return 0.0
	return signf(v) * pow((a - 0.12) / 0.88, 1.4)


func is_idle() -> bool:
	return absf(swing_v) < 0.001 and absf(in_lx) + absf(in_ly) + absf(in_rx) + absf(in_ry) < 0.1 \
		and absf(belt_cmd[0]) + absf(belt_cmd[1]) < 0.01


## Gewichte (Ausleger, Stiel, Löffel mit Ladung) und Grabwiderstand → Moment je Gelenk (positiv = Winkel wächst).
func _loads() -> void:
	var pts := plane_points()
	var p1 := pts[0]
	var p2 := pts[1]
	var tip := pts[2]
	var a3 := bucket_abs()
	var mouth := Vector2(sin(a3), -cos(a3))
	var c_boom := p1 * 0.5
	var c_stick := (p1 + p2) * 0.5
	var c_buck := p2 + (tip - p2) * 0.5 + mouth * l3 * 0.22
	var m_b := m_bucket + bucket_vol * GGDefs.RHO
	var g := G
	# Gewicht wirkt nach unten (−u): Moment = (Hebel f) × (−m g) → senkt den Winkel
	var t1 := -g * (m_boom * c_boom.x + m_stick * c_stick.x + m_b * c_buck.x)
	var t2 := -g * (m_stick * (c_stick.x - p1.x) + m_b * (c_buck.x - p1.x))
	var t3 := -g * m_b * (c_buck.x - p2.x)
	# Grabwiderstand (in die Arbeitsebene projiziert) an der Zahnspitze
	var hb := global_transform.basis * house_xf().basis
	var fwd := -hb.z
	var f2 := Vector2(_f_dig.dot(fwd), _f_dig.dot(hb.y))
	t1 += _cross2(tip, f2)
	t2 += _cross2(tip - p1, f2)
	t3 += _cross2(tip - p2, f2)
	tau_load[0] = t1
	tau_load[1] = t2
	tau_load[2] = t3


static func _cross2(r: Vector2, f: Vector2) -> float:
	return r.x * f.y - r.y * f.x


## Löffel im Boden: Abtragen, Füllen, Schieben, Widerstand; Auskippen, wenn die Öffnung nach unten zeigt.
func _dig(dt: float) -> void:
	var pts := plane_points()
	var p2 := pts[1]
	var tip := pts[2]
	var xf := global_transform * house_xf()
	var side := xf.basis.x.normalized()
	var tip_w := xf * plane_to_house(tip)
	var mouth := mouth_world()
	# Bewegung der Zahnspitze (nur durch Gelenke und Schwenken, ohne Fahrt – die zählt über die Ketten)
	var v_tip := (tip_w - _tip_prev) / dt if _tip_prev != Vector3.ZERO else Vector3.ZERO
	_tip_prev = tip_w
	var spd := v_tip.length()
	var edge := GGTool.line(tip_w - side * bucket_w * 0.45, tip_w + side * bucket_w * 0.45, 0.45)
	var seg := bucket_w / float(edge.size())
	var moving := spd > 0.04
	var dirn := v_tip / spd if moving else Vector3.ZERO
	var filling := moving and dirn.dot(mouth) > 0.2
	var room := maxf(0.0, cap * 1.12 - bucket_vol) if filling else 0.0
	terrain.begin_take()
	tool.reset()
	tool.cut(terrain, edge, seg, room, dirn if moving and not filling else Vector3.ZERO, moving, l3 * 0.75)
	cutting = tool.taken + tool.pushed
	rock_hit = tool.rock
	blocked_claim = tool.blocked
	if terrain.out_vol > 0.0:
		bucket_vol += terrain.out_vol
		bucket_gold += terrain.out_gold
		for k in 3:
			bucket_kv[k] += terrain.out_kv[k]
		dug_total += terrain.out_vol
	# Boden gegen den Löffel (im Löser): Schneide und Rücken. Bewegung durch die Gelenke, Grenzen aus Boden und
	# Hydraulik (größte Kraft, die Zylinder und Schwenkwerk an der Zahnspitze halten können).
	var torque: Array = def["torque"]
	var joints: Array[Vector2] = [Vector2.ZERO, pts[0], p2]
	var cap_up := 1.0e12
	var cap_h := 1.0e12
	for j in 3:
		var arm := tip - joints[j]
		var tm := float(torque[j + 1])
		cap_up = minf(cap_up, tm / maxf(absf(arm.x), 0.05))
		cap_h = minf(cap_h, tm / maxf(absf(arm.y), 0.05))
	var axis_w := global_transform * Vector3(0, house_y, 0)
	var r_len := maxf(Vector2(tip_w.x - axis_w.x, tip_w.z - axis_w.z).length(), 0.5)
	var cap_lat := float(torque[0]) / r_len
	var tip_l := house_xf() * plane_to_house(tip)
	var v_drive := global_transform.basis * ((tip_l - _tip_l_prev) / dt) if _tip_l_prev != Vector3.ZERO else Vector3.ZERO
	_tip_l_prev = tip_l
	var dh := Vector3(v_drive.x, 0.0, v_drive.z)
	if dh.length() < 0.02:
		dh = Vector3(_cmd_dir.x, 0.0, _cmd_dir.z)
	dh = dh.normalized() if dh.length() > 0.01 else Vector3.ZERO
	var lim := GGTool.limits(terrain, edge, seg, dh, l3 * 0.6) * (1.0 + fill() * 0.35)
	var lat := Vector3(side.x, 0.0, side.z).normalized()
	_edge_pt.active = lim.x > 0.0 or lim.y > 0.0
	_edge_pt.point = tip_w
	_edge_pt.v_drive = v_drive
	_edge_pt.lim_up = minf(lim.y, cap_up)
	_edge_pt.lim_h = minf(lim.x, cap_h)
	_edge_pt.lat = lat
	_edge_pt.lim_lat = cap_lat
	# Rücken des Löffels (liegt auf, schneidet nicht)
	var a3 := bucket_abs()
	var mouth2 := Vector2(sin(a3), -cos(a3))
	var heel := p2 + (tip - p2) * 0.62 - mouth2 * l3 * 0.3
	var heel_w := xf * plane_to_house(heel)
	var heel_l := house_xf() * plane_to_house(heel)
	var v_heel := global_transform.basis * ((heel_l - _heel_l_prev) / dt) if _heel_l_prev != Vector3.ZERO else Vector3.ZERO
	_heel_l_prev = heel_l
	var hl := GGTool.limits(terrain, GGTool.line(heel_w - side * bucket_w * 0.4, heel_w + side * bucket_w * 0.4, 0.45),
		seg, Vector3.ZERO, 0.3, 0.45)
	_heel_pt.active = hl.y > 0.0
	_heel_pt.point = heel_w
	_heel_pt.v_drive = v_heel
	_heel_pt.lim_up = minf(hl.y, cap_up)
	_heel_pt.lim_h = cap_h
	_heel_pt.mu = 0.45
	_heel_pt.lat = lat
	_heel_pt.lim_lat = cap_lat
	# Kraft des Bodens aus dem letzten Schritt: bremst Gelenke und Schwenkwerk (siehe _loads)
	_f_dig = tool_force()
	dig_force = _f_dig.length()
	# Auskippen: Öffnung zeigt unter die Waagerechte → Material fällt (als Teilchen). Beim Füllen drückt die
	# Bewegung das Material in den Löffel – dann fällt nichts heraus.
	if bucket_vol > 1e-4 and tool.taken <= 0.0:
		var mu := mouth.y
		var rate := clampf((-0.08 - mu) * 3.4, 0.0, 3.5)
		if bucket_vol > cap * 1.15:
			rate = maxf(rate, 0.6)
		if rate > 0.0:
			var dv := minf(bucket_vol, bucket_vol * rate * dt + 0.002)
			var f := dv / bucket_vol
			var dg := bucket_gold * f
			var kind := main_kind()
			for k in 3:
				bucket_kv[k] *= 1.0 - f
			bucket_vol -= dv
			bucket_gold -= dg
			if bucket_vol < 1e-4:
				bucket_vol = 0.0
				bucket_gold = 0.0
				bucket_kv.fill(0.0)
			spilled += dv
			var lip := xf * plane_to_house(tip + (p2 - tip) * 0.25)
			world.flow.emit_spread(lip + mouth * 0.15, side, bucket_w * 0.42, v_tip * 0.8 + mouth * 0.6, dv, dg, kind,
				0.02 + cap * 0.012)


func main_kind() -> int:
	var best := 0
	for k in 3:
		if bucket_kv[k] > bucket_kv[best]:
			best = k
	return best


## Gewichte von Oberwagen (Gegengewicht), Ausleger, Stiel und Löffel als Kräfte am Fahrgestell.
func _weights() -> void:
	var xf := global_transform * house_xf()
	var pts := plane_points()
	var p1 := pts[0]
	var p2 := pts[1]
	var tip := pts[2]
	var g := Vector3(0, -G, 0)
	# Oberwagen: Kräftepaar (Gesamtkraft steckt schon in der Masse des Fahrgestells)
	var hc := xf * house_com
	var axis := global_transform * Vector3(0, house_y, 0)
	add_ext(g * m_house, hc)
	add_ext(-g * m_house, axis)
	add_ext(g * m_boom, xf * plane_to_house(p1 * 0.5))
	add_ext(g * m_stick, xf * plane_to_house((p1 + p2) * 0.5))
	add_ext(g * (m_bucket + bucket_vol * GGDefs.RHO), xf * plane_to_house(p2 + (tip - p2) * 0.5))


## Löffel leeren/füllen (Spielstand)
func set_bucket(v: float, g: float, kind: int) -> void:
	bucket_vol = maxf(0.0, v)
	bucket_gold = maxf(0.0, g)
	bucket_kv.fill(0.0)
	bucket_kv[clampi(kind, 0, 2)] = bucket_vol
