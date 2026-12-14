class_name SKIcons
extends RefCounted
## Symbole, einmal beim ersten Start gerendert und für die Laufzeit behalten: alle Items samt Kiste und
## Münze (Item-Fach, Liste) in einem Atlas, dazu die Köpfe der acht Fahrer (Auswahl, Rangliste, Ergebnisse).
## Ohne Grafikausgabe (Tests) bleibt alles leer – die Oberflächen zeigen dann Ersatzfarben.

const CELL := 128
const COLS := 8
const WORLD_CELL := 1.4          ## Weltgröße einer Atlaszelle (Items)
const PORTRAIT := 192

static var items := {}           ## id → AtlasTexture
static var portraits := {}       ## Fahrer-ID → Texture2D
static var done := false


static func item(id: String) -> Texture2D:
	return items.get(id, null)


static func portrait(char_id: String) -> Texture2D:
	return portraits.get(char_id, null)


## Rendert alle Symbole (Koroutine, wenige Bilder lang). host: ein Knoten im Szenenbaum.
static func render_all(host: Node) -> void:
	if done:
		return
	done = true
	if DisplayServer.get_name() == "headless":
		return
	var ids: Array = SKDefs.item_ids()
	ids.append_array(["box", "coin"])
	var rows := int(ceilf(ids.size() / float(COLS)))
	var vp := _viewport(Vector2i(COLS * CELL, rows * CELL))
	host.add_child(vp)
	var root: Node3D = vp.get_node("Buehne")
	var cam: Camera3D = vp.get_node("Buehne/Kamera")
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = rows * WORLD_CELL
	cam.position = Vector3(0, 0, 30)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	var w := COLS * WORLD_CELL
	var h := rows * WORLD_CELL
	for i in ids.size():
		var id: String = ids[i]
		var mesh := SKItemArt.mesh(id)
		var aabb := mesh.get_aabb()
		var big := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		var s := 1.08 / maxf(big, 0.01)
		var holder := Node3D.new()
		holder.position = Vector3(-w / 2.0 + (i % COLS + 0.5) * WORLD_CELL, h / 2.0 - (i / COLS + 0.5) * WORLD_CELL, 0)
		holder.basis = (Basis(Vector3.RIGHT, 0.32) * Basis(Vector3.UP, PI + 0.5)).scaled(Vector3(s, s, s))
		root.add_child(holder)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = -aabb.get_center()
		holder.add_child(mi)
	var img := await _grab(vp)
	if img != null:
		var tex := ImageTexture.create_from_image(img)
		for i in ids.size():
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((i % COLS) * CELL, (i / COLS) * CELL, CELL, CELL)
			items[ids[i]] = at
	vp.queue_free()
	# Porträts einzeln (Kopf groß, leicht von der Seite)
	var pv := _viewport(Vector2i(PORTRAIT, PORTRAIT))
	host.add_child(pv)
	var proot: Node3D = pv.get_node("Buehne")
	var pcam: Camera3D = pv.get_node("Buehne/Kamera")
	pcam.fov = 30.0
	for c: Dictionary in SKDefs.CHARS:
		var k := SKKart.new()
		k.setup(0, str(c["id"]), "renner", "150")
		k.fwd = Vector3(-0.5, 0, 0.87).normalized()
		k.prev_fwd = k.fwd
		k.hit.ok = false
		var v := SKKartView.new()
		proot.add_child(v)
		v.setup(k)
		v.shadow.visible = false
		v.update(1.0, 0.016, Vector3(0, 1, 5))
		var hs := float(v.cdef["scale"])
		var head := v.head_node.global_position + Vector3(0, 0.07 * hs, 0)
		pcam.position = head + Vector3(0.22, 0.1, 1.0).normalized() * 1.35 * hs
		pcam.look_at(head, Vector3.UP)
		var pimg := await _grab(pv)
		if pimg != null:
			portraits[str(c["id"])] = ImageTexture.create_from_image(pimg)
		v.queue_free()
		k.ai = null
	pv.queue_free()


static func _viewport(size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var root := Node3D.new()
	root.name = "Buehne"
	vp.add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.8, 0.9)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -32, 0)
	sun.light_energy = 1.25
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 150, 0)
	fill.light_energy = 0.35
	root.add_child(fill)
	var cam := Camera3D.new()
	cam.name = "Kamera"
	cam.near = 0.05
	cam.far = 100.0
	root.add_child(cam)
	cam.current = true
	return vp


static func _grab(vp: SubViewport) -> Image:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var tex := vp.get_texture()
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null or img.is_empty():
		return null
	return img
