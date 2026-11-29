class_name WWParticles
extends MultiMeshInstance3D
## Kleine Partikel in einem einzigen Zeichenaufruf: Bruchstücke beim Abbauen (Farbe des Blocks),
## Herzen bei Tieren, Rauchwölkchen beim Besiegen.

const MAX := 96

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
"""

var _parts: Array = []   ## {pos, vel, life, max, size, col, grav}


func setup() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SHADER
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	extra_cull_margin = 64.0


func _add(p: Vector3, v: Vector3, life: float, size: float, col: Color, grav: float) -> void:
	if _parts.size() >= MAX:
		_parts.pop_front()
	_parts.append({"pos": p, "vel": v, "life": life, "max": life, "size": size, "col": col, "grav": grav})


## Bruchstücke eines Blocks (Farbe aus der Textur, Helligkeit wie der Ort)
func burst(center: Vector3, layer: int, light: float, n := 10) -> void:
	var base := WWTex.avg_colors[layer] if layer < WWTex.avg_colors.size() else Color(0.5, 0.5, 0.5)
	for i in n:
		var c := base.darkened(randf_range(-0.15, 0.25)) * light
		c.a = 1.0
		var v := Vector3(randf_range(-2.2, 2.2), randf_range(1.5, 4.5), randf_range(-2.2, 2.2))
		_add(center + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)), v,
			randf_range(0.35, 0.7), randf_range(0.08, 0.14), c, 18.0)


func hearts(p: Vector3, n := 4) -> void:
	for i in n:
		_add(p + Vector3(randf_range(-0.4, 0.4), randf_range(0.0, 0.3), randf_range(-0.4, 0.4)),
			Vector3(0, randf_range(0.6, 1.1), 0), 1.2, 0.16, Color8(240, 70, 90), 0.0)


func poof(p: Vector3) -> void:
	for i in 14:
		var g := randf_range(0.75, 0.95)
		_add(p + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.5), randf_range(-0.4, 0.4)),
			Vector3(randf_range(-0.8, 0.8), randf_range(0.4, 1.4), randf_range(-0.8, 0.8)), randf_range(0.5, 0.9),
			randf_range(0.18, 0.3), Color(g, g, g), -1.0)


func step(delta: float) -> void:
	var i := 0
	while i < _parts.size():
		var p: Dictionary = _parts[i]
		p["life"] -= delta
		if p["life"] <= 0.0:
			_parts.remove_at(i)
			continue
		p["vel"].y -= p["grav"] * delta
		p["pos"] += p["vel"] * delta
		i += 1
	var mm := multimesh
	mm.visible_instance_count = _parts.size()
	for k in _parts.size():
		var p: Dictionary = _parts[k]
		var s: float = p["size"] * (0.4 + 0.6 * p["life"] / p["max"])
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(s, s, s)), p["pos"]))
		mm.set_instance_color(k, p["col"])
