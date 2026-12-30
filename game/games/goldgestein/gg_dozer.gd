class_name GGDozer
extends GGVehicle
## Planierraupe: linker Stick ↔ lenken (Ketten gegenläufig), R2/L2 vorwärts/rückwärts, rechter Stick ↕ Schild
## senken/heben, ↔ Schild neigen. Das Schild schneidet ab, was über seiner Unterkante liegt, und schiebt es vor
## sich her; was höher als das Schild aufgetürmt ist, quillt darüber. Je mehr Material vor dem Schild liegt, desto
## stärker bremst es – bis die Ketten durchrutschen. Mit gesenktem Schild auf hartem Boden hebt sich die Raupe vorne.

var blade_y := 0.2               ## Unterkante des Schilds über der Kettenunterkante (m)
var blade_tilt := 0.0
var blade_w := 2.6
var blade_h := 1.0
var blade_z := -2.0
var pushed := 0.0                ## Volumen vor dem Schild (Anzeige)
var push_force := 0.0
var rock_hit := false
var blocked_claim := 0
var cutting := 0.0               ## Schaben 0 … 1 (Ton)
var moved_total := 0.0
var art: Dictionary = {}         ## Führerhaus und Augpunkt für die Kamera
var view: GGVehicleArt
var nr := -1                     ## Nummer des Schilds in der Erdphysik
var _blade_y_prev := 0.25
var _pts: Array[ToolPt] = []


func setup(vid: String, t: GGTerrain, w: Node, with_art := true) -> void:
	setup_body(vid, t, w)
	var d := def
	blade_w = float(d["blade_w"])
	blade_h = float(d["blade_h"])
	blade_z = float(d["blade_z"])
	var m := float(d["mass"])
	var gauge := float(d["track_gauge"])
	var tl := float(d["track_len"])
	var th := float(d["track_h"])
	var body: Vector3 = d["body"]
	set_base_mass(m, Vector3(0, th * 0.75, -tl * 0.05), Vector3(gauge + 0.5, th + body.y, tl + 1.0))
	add_track(gauge, tl, 0.0, 6, m * G * 0.5)
	belt_force = float(d["track_force"])
	belt_inv_m = 1.0 / (m * 0.06)
	var cab: Vector3 = d["cab"]
	var by := float(d["body_y"])
	add_boxes([
		[Vector3(0, th * 0.5, 0), Vector3(gauge + float(d["track_w"]), th, tl + 0.2)],
		[Vector3(0, by + body.y * 0.5, -0.2), body],
		[d["cab_at"] + Vector3(0, cab.y * 0.5, 0), cab],
	], [
		[Vector3(0, th * 0.62, 0), Vector3(gauge + float(d["track_w"]) * 0.6, th * 0.6, tl * 0.92)],
		[Vector3(0, by + body.y * 0.5 + cab.y * 0.4, 0.0), Vector3(body.x, body.y + cab.y * 0.8, body.z * 0.9)],
	])
	blade_y = 0.25
	_blade_y_prev = blade_y
	_pts = [add_tool(), add_tool()]
	nr = t.soil.add_blade(blade_w, blade_h)
	if with_art:
		view = GGVehicleArt.build(self)
		art = {"cab": {"root": view.cab, "eye": view.eye}}


func release() -> void:
	terrain.soil.free_blade(nr)
	nr = -1


func edge_local(side: float) -> Vector3:
	return Vector3(side * blade_w * 0.5, blade_y + side * blade_w * 0.5 * sin(blade_tilt), blade_z)


func vehicle_step(dt: float) -> void:
	var d := def
	var vt := float(d["track_speed"])
	var drive := (clampf(in_gas, 0.0, 1.0) - clampf(in_brake, 0.0, 1.0)) * vt
	var steer := _dz(in_lx)
	var turn := steer * vt * (0.55 if absf(drive) > 0.1 else 0.45)
	belt_cmd[0] = drive + turn
	belt_cmd[1] = drive - turn
	# Schild
	var lift: Array = d["blade_lift"]
	var u_lift := -_dz(in_ry)
	var u_tilt := _dz(in_rx)
	blade_y = clampf(blade_y + u_lift * float(d["blade_rate"]) * dt, float(lift[0]), float(lift[1]))
	blade_tilt = clampf(blade_tilt + u_tilt * 0.25 * dt, -0.14, 0.14)
	if not sleeping:
		_blade(dt)
	var trav := clampf((absf(belt_cmd[0]) + absf(belt_cmd[1])) / (2.0 * vt), 0.0, 1.0)
	engine_load = clampf(maxf(trav * 0.6, push_force / float(d["track_force"]) * 0.5), 0.0, 1.0)
	engine_rpm = lerpf(engine_rpm, 850.0 + 1250.0 * maxf(engine_load, 0.3 if controlled else 0.0), minf(1.0, dt * 3.0))
	pressure = clampf(push_force / (float(d["track_force"]) * 2.0), 0.0, 1.0)
	if view != null:
		view.pose()


func is_idle() -> bool:
	return absf(belt_cmd[0]) + absf(belt_cmd[1]) < 0.01 and absf(in_ry) + absf(in_rx) < 0.1


## Schild in der Erdphysik: schneidet und schiebt; Widerstand und Auflage wirken im Löser (zwei Hälften).
func _blade(dt: float) -> void:
	var xf := global_transform
	var a := xf * edge_local(-1.0)
	var b := xf * edge_local(1.0)
	var fwd := -xf.basis.z
	var r := terrain.soil.blade(nr, a, b, fwd, dt)
	pushed = r[0]
	rock_hit = r[3] > 0.5
	blocked_claim = int(r[4])
	cutting = clampf(r[5] / dt * 0.6, 0.0, 1.0)
	moved_total = r[7]
	var v_lift := xf.basis.y * ((blade_y - _blade_y_prev) / dt)
	_blade_y_prev = blade_y
	var fh := Vector3(fwd.x, 0.0, fwd.z).normalized()
	# Reibung des geschobenen Haufens: Gewicht × 0,6, rund die Hälfte davon trägt das Schild
	var drag := r[1] + pushed * GGDefs.RHO * G * 0.55
	for i in 2:
		var pt := _pts[i]
		pt.active = drag > 1.0 or r[2] > 1.0
		pt.point = a.lerp(b, 0.25 + 0.5 * i)
		pt.v_drive = v_lift
		pt.push_dir = fh * (1.0 if speed_long > -0.05 else -1.0)
		pt.lim_h = drag * 0.5
		pt.lim_lat = pt.lim_h * 0.3 + 3000.0
		pt.lim_up = minf(r[2] * 0.5, float(def["blade_force"]) * 0.5)
	push_force = absf(tool_force().dot(fh))
