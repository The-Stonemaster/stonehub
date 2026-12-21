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
var cutting := 0.0
var moved_total := 0.0
var art: Dictionary = {}
var tool := GGTool.new()
var _edge_prev := Vector3.ZERO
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
		[Vector3(0, by + body.y + cab.y * 0.5, float(d["cab_z"])), cab],
	], [
		[Vector3(0, th * 0.62, 0), Vector3(gauge + float(d["track_w"]) * 0.6, th * 0.6, tl * 0.92)],
		[Vector3(0, by + body.y * 0.5 + cab.y * 0.4, 0.0), Vector3(body.x, body.y + cab.y * 0.8, body.z * 0.9)],
	])
	blade_y = 0.25
	_blade_y_prev = blade_y
	_pts = [add_tool(), add_tool()]
	if with_art:
		art = GGModels.build_dozer(self)


func edge_local(side: float) -> Vector3:
	return Vector3(side * blade_w * 0.5, blade_y + side * blade_w * 0.5 * sin(blade_tilt), blade_z)


func vehicle_step(dt: float) -> void:
	var d := def
	var vt := float(d["track_speed"])
	var drive := (clampf(in_gas, 0.0, 1.0) - clampf(in_brake, 0.0, 1.0)) * vt
	var steer := GGExcavator._dz(in_lx)
	var turn := steer * vt * (0.55 if absf(drive) > 0.1 else 0.45)
	belt_cmd[0] = drive + turn
	belt_cmd[1] = drive - turn
	# Schild
	var lift: Array = d["blade_lift"]
	var u_lift := -GGExcavator._dz(in_ry)
	var u_tilt := GGExcavator._dz(in_rx)
	blade_y = clampf(blade_y + u_lift * float(d["blade_rate"]) * dt, float(lift[0]), float(lift[1]))
	blade_tilt = clampf(blade_tilt + u_tilt * 0.25 * dt, -0.14, 0.14)
	_blade(dt)
	var trav := clampf((absf(belt_cmd[0]) + absf(belt_cmd[1])) / (2.0 * vt), 0.0, 1.0)
	engine_load = clampf(maxf(trav * 0.6, push_force / float(d["track_force"]) * 0.5), 0.0, 1.0)
	engine_rpm = lerpf(engine_rpm, 850.0 + 1250.0 * maxf(engine_load, 0.3 if controlled else 0.0), minf(1.0, dt * 3.0))
	pressure = clampf(push_force / (float(d["track_force"]) * 2.0), 0.0, 1.0)
	if art.size() > 0:
		GGModels.update_dozer(self, dt)


func is_idle() -> bool:
	return absf(belt_cmd[0]) + absf(belt_cmd[1]) < 0.01 and absf(in_ry) + absf(in_rx) < 0.1


func _blade(dt: float) -> void:
	var xf := global_transform
	var a := xf * edge_local(-1.0)
	var b := xf * edge_local(1.0)
	var c := (a + b) * 0.5
	var v := (c - _edge_prev) / dt if _edge_prev != Vector3.ZERO else Vector3.ZERO
	_edge_prev = c
	var fwd := -xf.basis.z
	var v_f := v.dot(fwd)
	var moving := absf(v_f) > 0.05
	var dir := fwd * signf(v_f)
	var edge := GGTool.line(a, b, 0.45)
	var seg := blade_w / float(edge.size())
	terrain.begin_take()
	tool.reset()
	tool.cut(terrain, edge, seg, 0.0, dir if moving else Vector3.ZERO, moving, 0.45)
	cutting = tool.pushed
	moved_total += tool.pushed
	rock_hit = tool.rock
	blocked_claim = tool.blocked
	# Was höher als das Schild vor ihm liegt, quillt darüber (landet hinter dem Schild)
	var top := blade_y + blade_h
	pushed = 0.0
	for p in edge:
		for step: float in [0.6, 1.1]:
			var q := p + fwd * step
			var k := terrain.index_at(q.x, q.z)
			if k < 0:
				continue
			var over := terrain.h[k] - (xf * Vector3(0, top, blade_z)).y
			if step < 1.0 and over > 0.05 and terrain.loose[k] > 0.05:
				var mv := minf(over * 0.5, terrain.loose[k]) * GGTerrain.AREA
				terrain.begin_take()
				terrain.take(k, terrain.h[k] - mv / GGTerrain.AREA)
				var behind := p - fwd * 0.7
				terrain.deposit_at(behind.x, behind.z, terrain.out_vol, terrain.out_gold, terrain.out_kind())
			var above := terrain.h[k] - p.y
			if above > 0.0:
				pushed += minf(above, blade_h * 1.2) * GGTerrain.AREA * (seg / GGTerrain.RES)
	# Boden gegen das Schild (im Löser, zwei Hälften): Schneiden und Reibung des geschobenen Haufens wirken gegen
	# die Fahrt nach vorne (bis die Ketten durchrutschen); auf hartem Boden trägt er das Schild (Raupe hebt sich).
	var v_lift := xf.basis.y * ((blade_y - _blade_y_prev) / dt)
	_blade_y_prev = blade_y
	var fh := Vector3(fwd.x, 0.0, fwd.z).normalized()
	var pile := pushed * GGDefs.RHO * G * 0.62
	push_force = 0.0
	for i in 2:
		var half := edge.slice(0, (edge.size() + 1) / 2) if i == 0 else edge.slice(edge.size() / 2)
		var lim := GGTool.limits(terrain, half, seg, fh, 0.45, 0.25)
		var pt := _pts[i]
		pt.active = lim.x > 0.0 or lim.y > 0.0 or pile > 0.0
		pt.point = (half[0] + half[half.size() - 1]) * 0.5
		pt.v_drive = v_lift
		pt.push_dir = fh
		pt.lim_h = lim.x + pile * 0.5
		pt.lim_lat = pt.lim_h * 0.3 + 3000.0
		pt.lim_up = minf(lim.y, float(def["blade_force"]) * 0.5)
	push_force = -tool_force().dot(fh)
