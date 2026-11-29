class_name WWSky
extends Node3D
## Himmel von Würfelwelt: Farbverlauf, eckige Sonne und Mond (Retro), Sterne, Sonnenauf- und
## -untergang, blockige Wolken. Ein Tag dauert 20 Minuten (10 Tag, je 1,5 Dämmerung, 7 Nacht).
## Berechnet die Tageshelligkeit und setzt Licht und Nebel der Weltmaterialien.

const DAY_LENGTH := 1200.0
const CLOUD_Y := 116.0
const CLOUD_CELL := 12.0

const SKY_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 top_col : source_color;
uniform vec3 hor_col : source_color;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float night = 0.0;
uniform float dusk = 0.0;
varying vec3 dir;
void vertex() { dir = VERTEX; }
vec2 proj(vec3 d, vec3 c) {
	vec3 up = abs(c.y) < 0.98 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 ax = normalize(cross(up, c));
	vec3 ay = cross(c, ax);
	return vec2(dot(d, ax), dot(d, ay)) / max(dot(d, c), 0.0001);
}
void fragment() {
	vec3 d = normalize(dir);
	float h = d.y;
	vec3 col = mix(hor_col, top_col, smoothstep(-0.02, 0.5, h));
	if (h < 0.0) col = hor_col;  // unter dem Horizont wie der Nebel → keine sichtbare Kante
	vec3 s = normalize(sun_dir);
	float glow = pow(max(dot(d, s), 0.0), 6.0) * dusk * smoothstep(0.45, -0.05, h);
	col = mix(col, vec3(1.0, 0.52, 0.28), glow * 0.85);
	if (dot(d, s) > 0.0) {
		vec2 q = proj(d, s);
		float m = max(abs(q.x), abs(q.y));
		if (m < 0.075) col = vec3(1.0, 0.96, 0.72);
		else col = mix(col, vec3(1.0, 0.92, 0.65), (1.0 - smoothstep(0.075, 0.26, m)) * 0.4);
	}
	if (dot(d, -s) > 0.0) {
		vec2 q = proj(d, -s);
		float m = max(abs(q.x), abs(q.y));
		col = mix(col, vec3(0.7, 0.75, 0.9), (1.0 - smoothstep(0.055, 0.16, m)) * 0.12 * night);
		if (m < 0.055) {
			vec2 c = floor(q / 0.0275 + 2.0);
			float crater = (c.x == 1.0 && c.y == 2.0) || (c.x == 2.0 && c.y == 0.0) ? 0.78 : 1.0;
			col = mix(col, vec3(0.86, 0.88, 0.95) * crater, 0.95);
		}
	}
	if (night > 0.0 && h > 0.02) {
		vec3 cell = floor(d * 110.0);
		float r = fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		vec3 f = fract(d * 110.0) - 0.5;
		if (r > 0.9965 && dot(f, f) < 0.09) col += vec3(night * 0.85 * smoothstep(0.02, 0.2, h));
	}
	ALBEDO = col;
}
"""

const CLOUD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled, shadows_disabled;
uniform sampler2D mask : filter_nearest, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float shift = 0.0;
uniform float cell = 12.0;
uniform vec3 cam = vec3(0.0);
varying vec2 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 uv = (wpos + vec2(shift, 0.0)) / (cell * 64.0);
	float m = texture(mask, uv).r;
	if (m < 0.5) discard;
	float d = length(wpos - cam.xz);
	ALBEDO = tint;
	ALPHA = 0.82 * (1.0 - smoothstep(140.0, 230.0, d));
}
"""

var world: WWWorld
var time := 0.08          ## Tageszeit 0..1 (0 = Sonnenaufgang, 0,25 Mittag, 0,5 Untergang, 0,75 Mitternacht)
var day := 1
var paused := false
var daylight := 1.0
var under_water := false
var fog_far := 90.0

var _dome: MeshInstance3D
var _clouds: MeshInstance3D
var _sky_mat: ShaderMaterial
var _cloud_mat: ShaderMaterial
var _shift := 0.0


func setup(p_world: WWWorld) -> void:
	world = p_world
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = Shader.new()
	_sky_mat.shader.code = SKY_SHADER
	var sphere := SphereMesh.new()
	sphere.radius = 380.0
	sphere.height = 760.0
	sphere.radial_segments = 24
	sphere.rings = 12
	_dome = MeshInstance3D.new()
	_dome.mesh = sphere
	_dome.material_override = _sky_mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_dome.extra_cull_margin = 1000.0
	add_child(_dome)
	_cloud_mat = ShaderMaterial.new()
	_cloud_mat.shader = Shader.new()
	_cloud_mat.shader.code = CLOUD_SHADER
	_cloud_mat.set_shader_parameter("mask", _cloud_mask(world.world_seed))
	_cloud_mat.set_shader_parameter("cell", CLOUD_CELL)
	var plane := PlaneMesh.new()
	plane.size = Vector2(480, 480)
	_clouds = MeshInstance3D.new()
	_clouds.mesh = plane
	_clouds.material_override = _cloud_mat
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_clouds)


## Wolkenmuster: Rauschen mit Schwelle, 64 × 64 Zellen à 12 Blöcke, wiederholt sich
static func _cloud_mask(seed_v: int) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = seed_v + 99
	n.frequency = 0.09
	n.fractal_octaves = 2
	var img := Image.create_empty(64, 64, false, Image.FORMAT_L8)
	for y in 64:
		for x in 64:
			# nahtlos: Rauschen auf einem Torus
			var a := x / 64.0 * TAU
			var b := y / 64.0 * TAU
			var v := n.get_noise_3d(cos(a) * 10.0, sin(a) * 10.0 + cos(b) * 10.0, sin(b) * 10.0)
			img.set_pixel(x, y, Color(1, 1, 1) if v > 0.18 else Color(0, 0, 0))
	return ImageTexture.create_from_image(img)


func sun_dir() -> Vector3:
	var a := time * TAU
	return Vector3(cos(a), sin(a), 0.22).normalized()


## Uhrzeit für die Anzeige („07:30“)
func clock() -> String:
	var hours := fmod(time * 24.0 + 6.0, 24.0)
	return "%02d:%02d" % [int(hours), int(fmod(hours, 1.0) * 60.0)]


func is_night() -> bool:
	return daylight < 0.45


func advance(dt: float) -> void:
	if paused:
		return
	time += dt / DAY_LENGTH
	if time >= 1.0:
		time -= 1.0
		day += 1


## Jedes Bild: Himmel um die Kamera legen, Farben und Weltlicht setzen.
func update_view(cam_pos: Vector3, delta: float) -> void:
	_dome.global_position = cam_pos
	var s := sun_dir()
	var sy := s.y
	daylight = lerpf(0.36, 1.0, smoothstep(-0.12, 0.22, sy))  # Nacht: Mondlicht, nicht stockdunkel
	var dusk := clampf(1.0 - absf(sy) / 0.32, 0.0, 1.0) * (1.0 if s.x != 0.0 else 0.0)
	var night := clampf((-sy - 0.05) / 0.2, 0.0, 1.0)
	var day_top := Color(0.33, 0.56, 0.94)
	var day_hor := Color(0.66, 0.81, 0.98)
	var night_top := Color(0.02, 0.03, 0.08)
	var night_hor := Color(0.07, 0.09, 0.17)
	var k := smoothstep(0.36, 1.0, daylight)
	var top := night_top.lerp(day_top, k)
	var hor := night_hor.lerp(day_hor, k)
	hor = hor.lerp(Color(0.95, 0.62, 0.42), dusk * 0.55)
	_sky_mat.set_shader_parameter("top_col", top)
	_sky_mat.set_shader_parameter("hor_col", hor)
	_sky_mat.set_shader_parameter("sun_dir", s)
	_sky_mat.set_shader_parameter("night", night)
	_sky_mat.set_shader_parameter("dusk", dusk)
	# Wolken
	_shift += delta * 1.1
	_clouds.global_position = Vector3(cam_pos.x, CLOUD_Y, cam_pos.z)
	_cloud_mat.set_shader_parameter("shift", _shift)
	_cloud_mat.set_shader_parameter("cam", cam_pos)
	var ct := Color(1, 1, 1).lerp(Color(0.95, 0.75, 0.66), dusk * 0.6) * lerpf(0.25, 1.0, k)
	ct.a = 1.0
	_cloud_mat.set_shader_parameter("tint", ct)
	# Weltlicht und Nebel
	var tint := Color(0.56, 0.64, 0.95).lerp(Color(1, 1, 1), k)
	if under_water:
		var wc := Color(0.12, 0.26, 0.55) * lerpf(0.3, 1.0, k)
		wc.a = 1.0
		world.set_look(daylight, tint, wc, 0.0, 18.0)
	else:
		world.set_look(daylight, tint, hor, fog_far * 0.62, fog_far)
