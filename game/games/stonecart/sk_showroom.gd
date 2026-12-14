class_name SKShowroom
extends SubViewportContainer
## Eigene kleine 3D-Bühne für die Auswahl (Fahrer im Kart auf der Drehscheibe) und das Siegerpodest
## (drei Karts auf Stufen, Pokal). Eigene Welt mit eigenem Licht; Hintergrund durchsichtig.

var vp: SubViewport
var stage: Node3D
var cam: Camera3D
var karts: Array[SKKart] = []
var views: Array[SKKartView] = []
var deco: Node3D
var turn := 0.0
var podium := false
var t := 0.0
var _cheer := 0.0
var trophy: MeshInstance3D


func setup(size_px: Vector2i) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(size_px)
	size = Vector2(size_px)
	vp = SubViewport.new()
	vp.size = size_px
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.92)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_energy = 1.3
	stage.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 160, 0)
	rim.light_energy = 0.5
	rim.light_color = Color(1.0, 0.8, 0.6)
	stage.add_child(rim)
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.near = 0.1
	cam.far = 200.0
	stage.add_child(cam)
	cam.current = true
	deco = Node3D.new()
	stage.add_child(deco)


func _clear() -> void:
	for v in views:
		v.queue_free()
	views.clear()
	karts.clear()
	for c in deco.get_children():
		c.queue_free()
	trophy = null


func _add_kart(char_id: String, kart_id: String, pos: Vector3, yaw: float) -> SKKartView:
	var k := SKKart.new()
	k.setup(views.size(), char_id, kart_id, "150")
	k.pos = pos
	k.prev_pos = pos
	k.fwd = Vector3(sin(yaw), 0, cos(yaw))
	k.prev_fwd = k.fwd
	k.hit.ok = true
	k.hit.pos = pos
	k.hit.n = Vector3.UP
	var v := SKKartView.new()
	stage.add_child(v)
	v.setup(k)
	karts.append(k)
	views.append(v)
	return v


## Ein Fahrer im Kart auf der Drehscheibe.
func show_single(char_id: String, kart_id: String) -> void:
	_clear()
	podium = false
	_add_kart(char_id, kart_id, Vector3.ZERO, turn)
	var disc := MeshInstance3D.new()
	var m := SKMesh.new()
	m.lathe(Vector3(0, -0.12, 0), PackedVector2Array([Vector2(2.1, 0.0), Vector2(2.2, 0.06), Vector2(2.15, 0.12), Vector2(0.0, 0.12)]),
		PackedColorArray([Color(0.2, 0.22, 0.3)]), Basis.IDENTITY, 48, false, false)
	for i in 24:
		var a0 := TAU * i / 24.0
		var a1 := TAU * (i + 1) / 24.0
		var c := Color(1.0, 0.66, 0.16) if i % 2 == 0 else Color(0.95, 0.95, 1.0)
		m.ftri_out(Vector3(cos(a0) * 1.95, 0.005, sin(a0) * 1.95), Vector3(cos(a1) * 1.95, 0.005, sin(a1) * 1.95),
			Vector3(cos(a1) * 2.12, 0.005, sin(a1) * 2.12), SKMesh.glow(c, 0.3), Vector3.UP)
		m.ftri_out(Vector3(cos(a0) * 1.95, 0.005, sin(a0) * 1.95), Vector3(cos(a1) * 2.12, 0.005, sin(a1) * 2.12),
			Vector3(cos(a0) * 2.12, 0.005, sin(a0) * 2.12), SKMesh.glow(c, 0.3), Vector3.UP)
	disc.mesh = m.commit(null, SKArt.glossy())
	deco.add_child(disc)
	cam.position = Vector3(0, 2.0, 5.6)
	cam.look_at(Vector3(0, 0.75, 0), Vector3.UP)


## Siegerpodest: entries [[Fahrer, Kart], …] für Platz 1, 2, 3; trophy_id z. B. "pokal_gold" oder "".
func show_podium(entries: Array, trophy_id := "") -> void:
	_clear()
	podium = true
	var spots := [Vector3(0, 1.2, 0), Vector3(-2.6, 0.75, 0.4), Vector3(2.6, 0.4, 0.4)]
	var cols := [SKUi.GOLD, SKUi.SILVER, SKUi.BRONZE]
	for i in mini(3, entries.size()):
		var e: Array = entries[i]
		var sp: Vector3 = spots[i]
		var step := MeshInstance3D.new()
		var m := SKMesh.new()
		m.rounded_box(Vector3(sp.x, sp.y / 2.0 - 0.01, sp.z), Vector3(2.5, sp.y, 2.6), 0.08, SKMesh.shade(cols[i], 0.85), Basis.IDENTITY, 2)
		var ds := clampf(sp.y / 0.75, 0.45, 1.0)
		m.extrude(_digit_poly(i + 1), 0.04, Color(0.08, 0.08, 0.12), Transform3D(Basis.from_scale(Vector3(ds, ds, 1.0)), Vector3(sp.x, sp.y * 0.5, sp.z + 1.31)))
		step.mesh = m.commit(null, SKArt.glossy())
		deco.add_child(step)
		var v := _add_kart(str(e[0]), str(e[1]), sp, 0.0)
		v.celebrate = i == 0
	if trophy_id != "":
		trophy = MeshInstance3D.new()
		trophy.mesh = SKItemArt.mesh(trophy_id)
		trophy.position = Vector3(0, 3.4, 0.2)
		trophy.scale = Vector3(1.1, 1.1, 1.1)
		deco.add_child(trophy)
	cam.position = Vector3(0, 3.2, 10.5)
	cam.look_at(Vector3(0, 1.5, 0), Vector3.UP)


## Ziffer als einfache Fläche (Blockform) für die Stufen.
static func _digit_poly(n: int) -> PackedVector2Array:
	match n:
		1:
			return PackedVector2Array([Vector2(-0.08, -0.3), Vector2(0.08, -0.3), Vector2(0.08, 0.3), Vector2(-0.02, 0.3), Vector2(-0.16, 0.18),
				Vector2(-0.1, 0.12), Vector2(-0.08, 0.14)])
		2:
			return PackedVector2Array([Vector2(-0.2, -0.3), Vector2(0.2, -0.3), Vector2(0.2, -0.18), Vector2(-0.02, -0.18), Vector2(0.18, 0.05),
				Vector2(0.2, 0.2), Vector2(0.1, 0.3), Vector2(-0.12, 0.3), Vector2(-0.2, 0.18), Vector2(-0.08, 0.16), Vector2(0.06, 0.16),
				Vector2(0.04, 0.06), Vector2(-0.2, -0.2)])
	return PackedVector2Array([Vector2(-0.2, -0.3), Vector2(0.12, -0.3), Vector2(0.2, -0.2), Vector2(0.2, -0.04), Vector2(0.12, 0.0),
		Vector2(0.2, 0.06), Vector2(0.2, 0.22), Vector2(0.12, 0.3), Vector2(-0.2, 0.3), Vector2(-0.2, 0.18), Vector2(0.06, 0.18),
		Vector2(0.06, 0.06), Vector2(-0.08, 0.06), Vector2(-0.08, -0.06), Vector2(0.06, -0.06), Vector2(0.06, -0.18), Vector2(-0.2, -0.18)])


## Fahrer jubelt kurz (bei der Wahl).
func cheer() -> void:
	_cheer = 1.4
	if not views.is_empty():
		views[0].celebrate = true


func _process(delta: float) -> void:
	if not is_visible_in_tree() or views.is_empty():
		return
	t += delta
	if not podium:
		turn += delta * 0.55
		var k := karts[0]
		k.prev_fwd = k.fwd
		k.fwd = Vector3(sin(turn), 0, cos(turn))
		if _cheer > 0.0:
			_cheer -= delta
			if _cheer <= 0.0:
				views[0].celebrate = false
	elif trophy != null:
		trophy.rotation.y = t * 0.8
		trophy.position.y = 3.4 + sin(t * 1.6) * 0.08
	for v in views:
		v.kart.prev_pos = v.kart.pos
		v.update(1.0, delta, cam.global_position)
