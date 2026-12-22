class_name SLTaskView
extends Node3D
## Aufgaben in der Welt: leuchtende Startsäulen mit Namen und Bestmedaille, Start- und Zielbogen einer Zone,
## Tore des laufenden Torlaufs, Schliddersteine und die Einfahrten der Garagen.

const SEE := 170.0

var tasks: SLTasks
var save: SLSave
var _marks: Array = []        ## [Knoten, Aufgabe, Beschriftung]
var _stones := {}
var _gates: Array[MeshInstance3D] = []
var _goal: Node3D
var _shown := ""
var _t := 0.0
var _busy := false


func setup(p_tasks: SLTasks, p_save: SLSave) -> void:
	tasks = p_tasks
	save = p_save
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for t: Dictionary in tasks.all():
		var kind := SLTasks.kind_of(str(t["id"]))
		var col := {"zone": SLUi.ACCENT, "tor": SLUi.BLUE, "serie": SLUi.GOLD}[kind] as Color
		var n := _mesh(_pillar(kind, col), SLArt.glow(), t["p"])
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 64
		l.outline_size = 18
		l.pixel_size = 0.011
		l.position = Vector3(0, 4.4, 0)
		l.visibility_range_end = 75.0
		n.add_child(l)
		_marks.append([n, t, l])
	refresh()
	for s: Dictionary in tasks.data["steine"]:
		if not save.steine.has(s["id"]):
			var n := _mesh(_stone_mesh(), SLArt.lit(), (s["p"] as Vector3) + Vector3(0, 1.0, 0))
			n.visibility_range_end = 130.0
			_stones[s["id"]] = n
	for g: Dictionary in SLIsland.GARAGES:
		var q: Vector2 = g["p"]
		var n := _mesh(_pillar("garage", SLUi.GREEN), SLArt.glow(), Vector3(q.x, tasks.w.terrain_h(q.x, q.y), q.y))
		n.visibility_range_end = SEE


func _mesh(mesh: Mesh, mat: Material, p: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = p
	n.visibility_range_end = SEE
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


## Beschriftung nach neuer Medaille auffrischen.
func refresh() -> void:
	for e: Array in _marks:
		var t: Dictionary = e[1]
		var lv := save.medal(str(t["id"]))
		var l: Label3D = e[2]
		l.text = str(t["name"]) + ("\n%s" % SLUi.medal_name(lv) if lv > 0 else "")
		l.modulate = SLUi.medal_color(lv) if lv > 0 else Color.WHITE


static var _cache := {}


static func _pillar(kind: String, col: Color) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var m := SLMesh.new()
	var n := 20
	var r := 4.4 if kind != "garage" else 6.0
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(cos(a0) * r, 0.1, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0.1, sin(a1) * r)
		var up := Vector3(0, 2.6 if kind != "garage" else 1.2, 0)
		var c := Color(col, 0.55)
		var z := Color(col, 0.0)
		m.ftri3(p0, p1, p1 + up, c, c, z)
		m.ftri3(p0, p1 + up, p0 + up, c, z, z)
		var q0 := p0 * 0.86
		var q1 := p1 * 0.86
		q0.y = 0.1
		q1.y = 0.1
		m.ftri3(p0, p1, q1, Color(col, 0.9), Color(col, 0.9), Color(col, 0.2))
		m.ftri3(p0, q1, q0, Color(col, 0.9), Color(col, 0.2), Color(col, 0.2))
	if kind != "garage":
		# dünner Lichtstrahl, von weitem sichtbar
		for a: float in [0.0, PI / 2.0]:
			var s := Vector3(cos(a), 0, sin(a)) * 0.35
			var h := Vector3(0, 26, 0)
			m.ftri3(-s, s, s + h, Color(col, 0.5), Color(col, 0.5), Color(col, 0.0))
			m.ftri3(-s, s + h, -s + h, Color(col, 0.5), Color(col, 0.0), Color(col, 0.0))
	_cache[kind] = m.commit()
	return _cache[kind]


static func _stone_mesh() -> ArrayMesh:
	if not _cache.has("stein"):
		var m := SLMesh.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		m.fblob(Vector3.ZERO, Vector3(0.55, 0.75, 0.5), SLMesh.glow(Color(0.35, 1.0, 0.55), 0.55), rng, 0.2, SLMesh.glow(Color(0.1, 0.5, 0.4), 0.45), false)
		_cache["stein"] = m.commit()
	return _cache["stein"]


static func _gate_mesh(heck: bool, hot: bool) -> ArrayMesh:
	var key := "tor%s%s" % [heck, hot]
	if not _cache.has(key):
		var m := SLMesh.new()
		var c := Color(1.0, 0.25, 0.2) if heck else Color(0.25, 0.65, 1.0)
		var g := 0.8 if hot else 0.25
		for sx: float in [-1.0, 1.0]:
			m.fcyl(Vector3(sx * SLTasks.GATE_HALF, 1.1, 0), Vector3.UP, 0.14, 2.4, 8, SLMesh.glow(c, g))
			m.fcyl(Vector3(sx * SLTasks.GATE_HALF, 0.1, 0), Vector3.UP, 0.42, 0.2, 8, Color(0.15, 0.15, 0.16))
			m.fbox(Vector3(sx * (SLTasks.GATE_HALF - 0.5), 2.0, 0), Vector3(0.9, 0.5, 0.05), SLMesh.glow(Color.WHITE if not heck else Color(1, 0.8, 0.2), g))
		_cache[key] = m.commit()
	return _cache[key]


func take_stone(id: String) -> void:
	if _stones.has(id):
		(_stones[id] as Node3D).queue_free()
		_stones.erase(id)


func update(dt: float, cam: Vector3) -> void:
	_t += dt
	var cur := str(tasks.current.get("id", ""))
	if cur != _shown:
		_shown = cur
		_build_task()
	for e: Array in _marks:
		(e[0] as Node3D).visible = cur == ""
	for id: String in _stones:
		var n: MeshInstance3D = _stones[id]
		if absf(n.position.x - cam.x) < 130.0 and absf(n.position.z - cam.z) < 130.0:
			n.rotation.y = _t * 1.6
	if tasks.kind == "tor":
		var list: Array = tasks.current["gates"]
		for i in _gates.size():
			_gates[i].visible = i >= tasks.gate_i
			_gates[i].mesh = _gate_mesh(bool(list[i]["heck"]), i == tasks.gate_i)


func _build_task() -> void:
	for g in _gates:
		g.queue_free()
	_gates.clear()
	if _goal != null:
		_goal.queue_free()
		_goal = null
	if tasks.current.is_empty():
		return
	if tasks.kind == "tor":
		for g: Dictionary in tasks.current["gates"]:
			var n := _mesh(_gate_mesh(bool(g["heck"]), false), SLArt.lit(), g["p"])
			n.rotation.y = g["yaw"]
			_gates.append(n)
	elif tasks.kind == "zone":
		_goal = Node3D.new()
		add_child(_goal)
		var path: SLPath = tasks.current["path"]
		var m := SLMesh.new()
		var i1: int = tasks.current["i1"]
		var p := path.P[i1]
		var r := path.R[i1] * (path.hw + 0.6)
		for q in 12:
			for k in 2:
				var x0 := (q / 12.0) * 2.0 - 1.0
				var x1 := ((q + 1) / 12.0) * 2.0 - 1.0
				var c := Color(1, 1, 1, 0.9) if (q + k) % 2 == 0 else Color(1.0, 0.5, 0.12, 0.7)
				var y := Vector3(0, 4.4 + k * 0.6, 0)
				var u := Vector3(0, 0.6, 0)
				m.ftri3(p + r * x0 + y, p + r * x1 + y, p + r * x1 + y + u, c, c, c)
				m.ftri3(p + r * x0 + y, p + r * x1 + y + u, p + r * x0 + y + u, c, c, c)
		for sx: float in [-1.0, 1.0]:
			m.fbox(p + r * sx + Vector3(0, 2.6, 0), Vector3(0.3, 5.4, 0.3), Color(1.0, 0.5, 0.12, 0.8))
		var mi := MeshInstance3D.new()
		mi.mesh = m.commit()
		mi.material_override = SLArt.glow()
		_goal.add_child(mi)
