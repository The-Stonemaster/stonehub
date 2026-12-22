class_name SLFx
extends Node3D
## Reifenrauch, Staub, Funken und Reifenspuren. Alle Teilchen liegen in festen Ringpuffern (MultiMesh); Bewegung,
## Wachsen und Verblassen rechnet der Shader aus dem Geburtszeitpunkt, je Bild werden nur neue Teilchen geschrieben.

const SMOKE_MAX := 600
const SPARK_MAX := 160
const MARK_MAX := 4000
const MARK_STEP := 0.45

var now := 0.0
var marks_used := 0
var _smoke: MultiMesh
var _spark: MultiMesh
var _mark: MultiMesh
var _si := 0
var _ki := 0
var _mi := 0
var _acc := PackedFloat32Array([0, 0, 0, 0])
var _last := PackedVector3Array([Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF])
var _last_side := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _last_a := PackedFloat32Array([0, 0, 0, 0])
var _mark_mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()

const MARK_SHADER := """
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded, shadows_disabled, skip_vertex_transform;
uniform float head = 0.0;
uniform float total = 4000.0;
varying float a;
void vertex() {
	// Zeile 0–3 der Lage enthalten die vier Ecken, INSTANCE_CUSTOM: Stärke hinten/vorn, Nummer
	vec3 p0 = MODEL_MATRIX[0].xyz;
	vec3 p1 = MODEL_MATRIX[1].xyz;
	vec3 p2 = MODEL_MATRIX[2].xyz;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX.x < 0.5 ? (VERTEX.z < 0.5 ? o : o + p0) : (VERTEX.z < 0.5 ? o + p1 : o + p2);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	VERTEX *= 1.0 - 0.02 / max(length(VERTEX), 0.5);
	float age = mod(head - INSTANCE_CUSTOM.z + total, total) / total;
	a = mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, UV.x) * (1.0 - smoothstep(0.75, 1.0, age));
}
void fragment() {
	float e = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.78, UV.y);
	ALBEDO = vec3(0.012, 0.012, 0.014);
	ALPHA = a * e;
}
"""


func setup(mood: String) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.seed = 5
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	_smoke = _pool(quad, SMOKE_MAX, SLArt.smoke())
	_spark = _pool(quad, SPARK_MAX, SLArt.smoke(true))
	SLArt.smoke().set_shader_parameter("light", {"nacht": 0.42, "abend": 0.85, "insel": 0.98}.get(mood, 1.0))
	_mark_mat = SLArt._make("marks", MARK_SHADER)
	_mark_mat.set_shader_parameter("total", float(MARK_MAX))
	var m := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mark = _pool(m, MARK_MAX, _mark_mat, false)
	_mark.visible_instance_count = 0


func _pool(mesh: Mesh, count: int, mat: Material, colors := true) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3.UP, Vector3.BACK), Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(-100, 0.01, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2000, -200, -2000), Vector3(4000, 600, 4000))
	add_child(mi)
	return mm


func puff(p: Vector3, v: Vector3, life: float, size: float, col: Color) -> void:
	_smoke.set_instance_transform(_si, Transform3D(Basis(v, Vector3.UP, Vector3.BACK), p))
	_smoke.set_instance_color(_si, col)
	_smoke.set_instance_custom_data(_si, Color(now, life, size, _rng.randf()))
	_si = (_si + 1) % SMOKE_MAX


func spark(p: Vector3, v: Vector3, life: float, size: float, col: Color) -> void:
	_spark.set_instance_transform(_ki, Transform3D(Basis(v, Vector3.UP, Vector3.BACK), p))
	_spark.set_instance_color(_ki, col)
	_spark.set_instance_custom_data(_ki, Color(now, life, size, _rng.randf()))
	_ki = (_ki + 1) % SPARK_MAX


func impact(p: Vector3, n: Vector3, strength: float, art: String) -> void:
	var metal := art in ["planke", "container", "halle", "kran", "zaun"]
	for k in int(clampf(4.0 + strength * 3.0, 4.0, 26.0)):
		var v := (n * _rng.randf_range(1.0, 4.0) + Vector3(_rng.randf_range(-3, 3), _rng.randf_range(0.5, 4.0), _rng.randf_range(-3, 3))) * (0.5 + strength * 0.12)
		spark(p, v, _rng.randf_range(0.25, 0.7), 0.07 if metal else 0.1, Color(1.0, 0.75, 0.3) if metal else Color(0.5, 0.48, 0.45))
	if not metal:
		for k in 3:
			puff(p, n * 1.5 + Vector3(0, 0.8, 0), 0.9, 0.35, Color(0.7, 0.68, 0.64, 0.4))


## Neue Teilchen und Spurstücke für ein Bild. pose = gezeichnete Lage des Wagens.
func update(dt: float, car: SLCar) -> void:
	now += dt
	SLArt.smoke().set_shader_parameter("now", now)
	SLArt.smoke(true).set_shader_parameter("now", now)
	_mark_mat.set_shader_parameter("head", float(_mi))
	if car == null or dt <= 0.0:
		return
	var side := car.basis.x
	for i in 4:
		var paved := car.surf[i] <= SLWorld.Surf.COBBLE
		var sl := car.slip[i]
		var on := car.grounded[i] == 1 and car.load_n[i] > 300.0
		var c := car.contact[i]
		# Rauch und Staub
		var amount := 0.0
		if on:
			if paved:
				amount = clampf((sl - 3.2) / 9.0, 0.0, 1.0)
			elif car.surf[i] != SLWorld.Surf.WATER:
				amount = clampf(sl / 7.0 + car.speed / 60.0, 0.0, 1.0) if car.speed > 3.0 or sl > 2.0 else 0.0
		_acc[i] += amount * dt * (62.0 if i >= 2 else 24.0)
		while _acc[i] >= 1.0:
			_acc[i] -= 1.0
			var back := (car.basis.z * _rng.randf_range(0.3, 1.6) * clampf(sl * 0.2, 0.3, 2.0) + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(0.2, 1.0), _rng.randf_range(-0.7, 0.7)))
			var v := car.vel * 0.22 + back
			if paved:
				puff(c + Vector3(_rng.randf_range(-0.12, 0.12), 0.12, _rng.randf_range(-0.12, 0.12)), v, _rng.randf_range(0.9, 1.7) + amount * 0.6, _rng.randf_range(0.5, 0.75), Color(0.88, 0.88, 0.9, 0.3 + amount * 0.42))
			else:
				var col := {SLWorld.Surf.GRAVEL: Color(0.72, 0.66, 0.56), SLWorld.Surf.SAND: Color(0.85, 0.76, 0.56), SLWorld.Surf.DIRT: Color(0.55, 0.43, 0.32)}.get(car.surf[i], Color(0.5, 0.48, 0.34)) as Color
				col.a = 0.18 + amount * 0.24
				puff(c + Vector3(0, 0.12, 0), v, _rng.randf_range(0.8, 1.6), _rng.randf_range(0.4, 0.6), col)
				if _rng.randf() < 0.35 and sl > 2.0:
					spark(c + Vector3(0, 0.08, 0), v * 1.5 + Vector3(_rng.randf_range(-1, 1), 2.4, _rng.randf_range(-1, 1)), 0.6, 0.06, col.darkened(0.25))
		# Spuren
		var a := 0.0
		if on:
			a = clampf((sl - 1.6) / 6.0, 0.0, 1.0) * 0.72 if paved else (clampf(sl / 6.0, 0.0, 1.0) * 0.3 if car.surf[i] != SLWorld.Surf.WATER else 0.0)
		if a < 0.03 and _last_a[i] < 0.03:
			_last[i] = Vector3.INF
			continue
		c += car.normal[i] * 0.022
		if _last[i] == Vector3.INF:
			_last[i] = c
			_last_side[i] = side * 0.11
			_last_a[i] = 0.0
			if a < 0.03:
				continue
		var step := c - _last[i]
		var l := step.length()
		if l < MARK_STEP:
			continue
		if l > 5.0:
			_last[i] = Vector3.INF
			continue
		# Spurbreite quer zur Rollrichtung, im Querdrift breiter
		var t := step / l
		var w := t.cross(car.normal[i]).normalized() * (0.1 + 0.09 * absf(t.dot(side)))
		var p0 := _last[i] - _last_side[i]
		var p1 := _last[i] + _last_side[i]
		_mark.set_instance_transform(_mi, Transform3D(Basis(p1 - p0, c - w - p0, c + w - p0), p0))
		_mark.set_instance_custom_data(_mi, Color(_last_a[i], a, float(_mi), 0))
		_mi = (_mi + 1) % MARK_MAX
		marks_used = mini(marks_used + 1, MARK_MAX)
		_mark.visible_instance_count = marks_used
		_last[i] = c
		_last_side[i] = w
		_last_a[i] = a


## Nach dem Umsetzen des Wagens keine Spur quer über die Karte ziehen.
func cut() -> void:
	for i in 4:
		_last[i] = Vector3.INF
		_last_a[i] = 0.0
