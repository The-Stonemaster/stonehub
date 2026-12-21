class_name GGLoader
extends GGVehicle
## Radlader mit Knicklenkung: linker Stick lenken, R2 Gas, L2 Bremse (im Stand gehalten: rückwärts),
## rechter Stick ↕ Hubgerüst senken/heben, ↔ Schaufel ankippen (links) / auskippen (rechts).
## Die Schaufel füllt sich, wenn man mit flacher Schaufel in einen Haufen fährt; der Haufen bremst das
## Fahrzeug (Reifen drehen durch, wenn die Zugkraft nicht reicht). Hubkraft und Reißkraft sind begrenzt.
## Die Ladung in der Schaufel ändert Masse und Schwerpunkt (bei vollem Löffel hoch oben kippelig).

const ARM_LIM := [-0.68, 0.82]
const TILT_LIM := [-1.05, 0.72]

var arm := -0.62
var tilt := 0.0                  ## Schaufelboden gegenüber dem Vorderwagen (0 = waagerecht, + = angekippt)
var bucket_vol := 0.0
var bucket_gold := 0.0
var bucket_kv := PackedFloat32Array([0.0, 0.0, 0.0])
var cap := 1.0
var bucket_w := 1.8
var bucket_d := 0.85
var arm_pivot := Vector3.ZERO
var arm_len := 2.0
var dug_total := 0.0
var spilled := 0.0
var dig_force := 0.0
var rock_hit := false
var blocked_claim := 0
var cutting := 0.0
var art: Dictionary = {}
var tool := GGTool.new()
var _lip_prev := Vector3.ZERO
var _lip_l_prev := Vector3.ZERO
var _com_t := 0.0
var _lip_pt: ToolPt


func setup(vid: String, t: GGTerrain, w: Node, with_art := true) -> void:
	setup_body(vid, t, w)
	var d := def
	cap = float(d["bucket_cap"])
	bucket_w = float(d["bucket_w"])
	bucket_d = float(d["bucket_d"])
	arm_pivot = d["arm_pivot"]
	arm_len = float(d["arm_len"])
	var r := float(d["wheel_r"])
	var m := float(d["mass"])
	var axles: Array = d["axles"]
	var wb := absf(float(axles[1]) - float(axles[0]))
	set_base_mass(m, Vector3(0, r * 0.9, wb * 0.12), Vector3(float(d["track"]) + 0.4, r * 2.2, wb + r * 2.0))
	var load := (m + cap * GGDefs.RHO * 0.4) * G / 4.0
	for a in 2:
		for s: float in [-1.0, 1.0]:
			add_wheel(Vector3(s * float(d["track"]) * 0.5, 0.0, float(axles[a])), a, s, r, float(d["wheel_w"]),
				1.0 if a == 0 else 0.0, true, load, r * 0.12, r * 0.08, 0.6)
	setup_drive(d["engine"], d["gears"], float(d["top_kmh"]), r, cap * GGDefs.RHO)
	var cab: Vector3 = d["cab"]
	var cz := float(d["cab_z"])
	add_boxes([
		[Vector3(0, r * 1.05, wb * 0.15), Vector3(float(d["track"]) * 0.8, r * 1.3, wb + r * 1.4)],
		[Vector3(0, r * 1.7 + cab.y * 0.5, cz), cab],
	])
	_lip_pt = add_tool()
	if with_art:
		art = GGModels.build_loader(self)


# --- Kinematik (Vorderwagen-Ebene: f nach vorne, u nach oben) -----------------------------------------------

## Transform des Vorderwagens relativ zum Fahrgestell (Knickgelenk).
func front_xf() -> Transform3D:
	var hz := float(def.get("hinge_z", 0.0))
	return Transform3D(Basis(Vector3.UP, steer_angle), Vector3(0, 0, hz)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -hz))


## Schaufelgelenk und Schneide (lokal am Vorderwagen)
func pivot_local() -> Vector3:
	return arm_pivot + Vector3(0, sin(arm), -cos(arm)) * arm_len


func floor_dir_local() -> Vector3:
	var a := tilt - arm * 0.15    # Parallelführung gleicht den Hub fast aus
	return Vector3(0, sin(a), -cos(a))


func lip_local() -> Vector3:
	return pivot_local() + floor_dir_local() * bucket_d + Vector3(0, -0.12, 0)


func to_world(lp: Vector3) -> Vector3:
	return global_transform * (front_xf() * lp)


func fill() -> float:
	return clampf(bucket_vol / cap, 0.0, 1.5)


func vehicle_step(dt: float) -> void:
	steer_wheels(dt, -clampf(in_lx, -1.0, 1.0) * float(def["max_steer"]))
	drive_wheels(dt)
	# Hubgerüst und Schaufel
	var u_arm := -GGExcavator._dz(in_ry)
	var u_tilt := -GGExcavator._dz(in_rx)
	var m_b := bucket_vol * GGDefs.RHO + float(def["mass"]) * 0.05
	var lift_load := m_b * G / float(def["lift_force"])
	var r_arm := clampf(1.0 - pow(minf(lift_load + dig_force / float(def["lift_force"]) * 0.5, 1.2), 4.0), 0.0, 1.0) if u_arm > 0.0 else 1.0
	var r_tilt := clampf(1.0 - pow(minf(dig_force / float(def["breakout"]), 1.2), 4.0), 0.0, 1.0) if u_tilt > 0.0 else 1.0
	pressure = clampf(maxf(lift_load * absf(u_arm), dig_force / float(def["breakout"])), 0.0, 1.0)
	arm = clampf(arm + u_arm * float(def["arm_rate"]) * r_arm * dt, ARM_LIM[0], ARM_LIM[1])
	tilt = clampf(tilt + u_tilt * float(def["tilt_rate"]) * r_tilt * dt, TILT_LIM[0], TILT_LIM[1])
	engine_load = maxf(engine_load, clampf(absf(u_arm) * 0.6 + absf(u_tilt) * 0.4, 0.0, 1.0) * 0.8)
	_bucket(dt)
	_com_t -= dt
	if _com_t <= 0.0:
		_com_t = 0.12
		set_payload(bucket_vol * GGDefs.RHO, front_xf() * (pivot_local() + floor_dir_local() * bucket_d * 0.45))
	if art.size() > 0:
		GGModels.update_loader(self, dt)


func is_idle() -> bool:
	return absf(in_rx) + absf(in_ry) < 0.1


func _bucket(dt: float) -> void:
	var fx := global_transform * front_xf()
	var side := fx.basis.x.normalized()
	var lip := fx * lip_local()
	var v := (lip - _lip_prev) / dt if _lip_prev != Vector3.ZERO else Vector3.ZERO
	_lip_prev = lip
	var spd := v.length()
	var moving := spd > 0.05
	var dirn := v / spd if moving else Vector3.ZERO
	var floor_w := (fx.basis * floor_dir_local()).normalized()
	# Füllen: Schneide geht voraus oder hebt sich beim Ankippen durch das Material (nicht beim Auskippen)
	var filling := moving and dirn.dot(floor_w) > -0.25 and floor_w.y > -0.35
	var room := maxf(0.0, cap * 1.1 - bucket_vol) if filling else 0.0
	var edge := GGTool.line(lip - side * bucket_w * 0.46, lip + side * bucket_w * 0.46, 0.45)
	terrain.begin_take()
	tool.reset()
	tool.cut(terrain, edge, bucket_w / float(edge.size()), room, dirn if moving else Vector3.ZERO, moving, 0.7)
	# Beim Ankippen im Haufen rutscht die Wand vor der Schneide in die Schaufel
	if filling and room - tool.taken > 0.0:
		var fh0 := -fx.basis.z
		fh0 = Vector3(fh0.x, 0.0, fh0.z).normalized() * 0.45
		var ahead := PackedVector3Array()
		for p in edge:
			ahead.append(p + fh0)
		tool.cut(terrain, ahead, bucket_w / float(edge.size()), room - tool.taken, Vector3.ZERO, true, 0.7)
	cutting = tool.taken + tool.pushed
	rock_hit = tool.rock
	blocked_claim = tool.blocked
	if terrain.out_vol > 0.0:
		bucket_vol += terrain.out_vol
		bucket_gold += terrain.out_gold
		for k in 3:
			bucket_kv[k] += terrain.out_kv[k]
		dug_total += terrain.out_vol
	# Boden gegen die Schaufel (im Löser): Haufen vor der Schneide bremst die Fahrt nach vorne (bis die Reifen
	# durchdrehen), der Boden trägt die Schaufel, wenn sie aufliegt. Grenzen: Boden, Hubkraft, Reißkraft.
	var lip_l := front_xf() * lip_local()
	var v_drive := global_transform.basis * ((lip_l - _lip_l_prev) / dt) if _lip_l_prev != Vector3.ZERO else Vector3.ZERO
	_lip_l_prev = lip_l
	var fwd := -fx.basis.z
	var fh := Vector3(fwd.x, 0.0, fwd.z).normalized()
	var lim := GGTool.limits(terrain, edge, bucket_w / float(edge.size()), fh, bucket_d * 1.1, 0.3, 0.5) * (1.0 + fill() * 1.2)
	_lip_pt.active = lim.x > 0.0 or lim.y > 0.0
	_lip_pt.point = lip
	_lip_pt.v_drive = v_drive
	_lip_pt.push_dir = fh
	_lip_pt.lim_h = minf(lim.x, float(def["breakout"]) * 1.5)
	_lip_pt.lim_lat = _lip_pt.lim_h * 0.5 + 2000.0
	_lip_pt.lim_up = minf(lim.y, float(def["lift_force"]) * 1.2)
	dig_force = tool_force().length()
	# Auskippen
	if bucket_vol > 1e-4:
		var rate := clampf((-floor_w.y - 0.3) * 3.0, 0.0, 3.0)
		if bucket_vol > cap * 1.2:
			rate = maxf(rate, 0.5)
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
			world.flow.emit_spread(lip + floor_w * 0.1 + Vector3(0, -0.05, 0), side, bucket_w * 0.44,
				linear_velocity + floor_w * 0.7, dv, dg, kind, 0.02 + cap * 0.008)


func main_kind() -> int:
	var best := 0
	for k in 3:
		if bucket_kv[k] > bucket_kv[best]:
			best = k
	return best


func set_bucket(v: float, g: float, kind: int) -> void:
	bucket_vol = maxf(0.0, v)
	bucket_gold = maxf(0.0, g)
	bucket_kv.fill(0.0)
	bucket_kv[clampi(kind, 0, 2)] = bucket_vol
