class_name WWDrops
extends Node3D
## Gegenstände am Boden: fallen, liegen, drehen sich, schwimmen auf Wasser, gleiche Stapel
## verschmelzen, der Spieler sammelt sie in der Nähe ein. Nach 5 Minuten verschwinden sie.
## Dazu kleine Partikel (Bruchstücke beim Abbauen, Herzen bei Tieren, Rauch beim Besiegen).

const B := preload("ww_blocks.gd")
const LIFETIME := 300.0
const PICKUP := 1.6

var world: WWWorld
var items: Array = []    ## {id, n, w, pos, prev, vel, age, delay, node}
var _cube_cache := {}
var _sprite_mat: ShaderMaterial

const SPRITE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_nearest;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float light = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec4 c = texture(tex, region.xy + UV * region.zw);
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb * light;
}
"""


func setup(p_world: WWWorld) -> void:
	world = p_world


func spawn(p: Vector3, id: String, n: int, w: int, vel := Vector3.INF, delay := 0.0) -> void:
	if n <= 0 or id == "":
		return
	var v := vel
	if v == Vector3.INF:
		v = Vector3(randf_range(-1.2, 1.2), randf_range(2.0, 3.5), randf_range(-1.2, 1.2))
	var node := _make_node(id)
	add_child(node)
	node.position = p
	items.append({"id": id, "n": n, "w": w, "pos": p, "prev": p, "vel": v, "age": 0.0, "delay": delay,
		"node": node, "spin": randf() * TAU})


func _make_node(id: String) -> GeometryInstance3D:
	var bid: int = WWItems.def(id).get("block", -1)
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if bid >= 0 and (B.RENDER[bid] == B.Render.CUBE or B.RENDER[bid] == B.Render.CUTOUT):
		if not _cube_cache.has(bid):
			_cube_cache[bid] = WWWorld.cube_mesh(bid, 0.26, Vector3(-0.13, 0.0, -0.13))
		mi.mesh = _cube_cache[bid]
		mi.material_override = world.mat_op
	else:
		var q := QuadMesh.new()
		q.size = Vector2(0.38, 0.38)
		q.center_offset = Vector3(0, 0.19, 0)
		mi.mesh = q
		var m := ShaderMaterial.new()
		m.shader = _sprite_shader()
		m.set_shader_parameter("tex", WWIcons.atlas)
		var r := WWIcons.rect(id)
		var sz := WWIcons.atlas.get_size()
		m.set_shader_parameter("region", Vector4(r.position.x / sz.x, r.position.y / sz.y, r.size.x / sz.x, r.size.y / sz.y))
		mi.material_override = m
	return mi


func _sprite_shader() -> Shader:
	if _sprite_mat == null:
		_sprite_mat = ShaderMaterial.new()
		_sprite_mat.shader = Shader.new()
		_sprite_mat.shader.code = SPRITE_SHADER
	return _sprite_mat.shader


## Takt: Bewegung, Verschmelzen, Einsammeln. Gibt eingesammelte [id, n, w] zurück.
func step(dt: float, player: WWPlayer, inv: WWItems.Inv) -> Array:
	var picked := []
	var center := player.pos + Vector3(0, 0.9, 0)
	var i := 0
	while i < items.size():
		var it: Dictionary = items[i]
		it["prev"] = it["pos"]
		it["age"] += dt
		it["delay"] = maxf(0.0, it["delay"] - dt)
		if it["age"] > LIFETIME:
			(it["node"] as Node).queue_free()
			items.remove_at(i)
			continue
		var p: Vector3 = it["pos"]
		var v: Vector3 = it["vel"]
		var dist := p.distance_to(center)
		if dist < PICKUP and it["delay"] <= 0.0 and not player.dead:
			# zum Spieler hin ziehen, dann einsammeln
			v = (center - p).normalized() * 9.0
			if dist < 0.45 or (dist < 0.9 and v.length() > 0.0):
				var left := inv.add(it["id"], it["n"], it["w"])
				if left < int(it["n"]):
					picked.append([it["id"], int(it["n"]) - left, it["w"]])
				if left == 0:
					(it["node"] as Node).queue_free()
					items.remove_at(i)
					continue
				it["n"] = left
				it["delay"] = 1.0
		else:
			var cell := world.get_block(floori(p.x), floori(p.y + 0.1), floori(p.z), B.STONE)
			if B.is_water(cell):
				v.y = minf(v.y + 12.0 * dt, 1.0)
				v *= exp(-2.0 * dt)
			else:
				v.y -= 24.0 * dt
		var np := p + v * dt
		# Boden
		if B.SOLID[world.get_block(floori(np.x), floori(np.y), floori(np.z), B.STONE)] == 1:
			if B.SOLID[world.get_block(floori(np.x), floori(p.y), floori(np.z), B.STONE)] == 1:
				np.x = p.x
				np.z = p.z
				v.x = 0.0
				v.z = 0.0
			if B.SOLID[world.get_block(floori(np.x), floori(np.y), floori(np.z), B.STONE)] == 1:
				np.y = floorf(np.y) + 1.0
				v.y = 0.0
				v.x *= 0.5
				v.z *= 0.5
		it["pos"] = np
		it["vel"] = v
		i += 1
	# gleiche Gegenstände verschmelzen (selten prüfen)
	if Engine.get_physics_frames() % 30 == 0:
		_merge()
	return picked


func _merge() -> void:
	for a in range(items.size()):
		var ia: Dictionary = items[a]
		if ia["n"] <= 0:
			continue
		for b in range(a + 1, items.size()):
			var ib: Dictionary = items[b]
			if ib["n"] <= 0 or ib["id"] != ia["id"] or (ia["pos"] as Vector3).distance_to(ib["pos"]) > 1.0:
				continue
			var stack := WWItems.stack_of(ia["id"])
			if stack <= 1 or ia["n"] + ib["n"] > stack:
				continue
			ia["n"] += ib["n"]
			ib["n"] = 0
	var i := 0
	while i < items.size():
		if items[i]["n"] <= 0:
			(items[i]["node"] as Node).queue_free()
			items.remove_at(i)
		else:
			i += 1


func update_view(fraction: float, cam: Vector3) -> void:
	for it: Dictionary in items:
		var p: Vector3 = (it["prev"] as Vector3).lerp(it["pos"], fraction)
		var node: GeometryInstance3D = it["node"]
		var vis := p.distance_squared_to(cam) < 48.0 * 48.0
		node.visible = vis
		if not vis:
			continue
		it["spin"] += 0.02
		node.position = p + Vector3(0, 0.12 + sin(it["age"] * 2.5) * 0.06, 0)
		node.rotation.y = it["spin"]
		var light := world.brightness_at(p + Vector3(0, 0.3, 0))
		var m := node.material_override
		if m is ShaderMaterial and m != world.mat_op:
			(m as ShaderMaterial).set_shader_parameter("light", light)


func to_array() -> Array:
	var out := []
	for it: Dictionary in items:
		var p: Vector3 = it["pos"]
		out.append({"id": it["id"], "n": it["n"], "w": it["w"], "x": p.x, "y": p.y, "z": p.z, "alter": it["age"]})
	return out


func clear_all() -> void:
	for it: Dictionary in items:
		(it["node"] as Node).queue_free()
	items.clear()
