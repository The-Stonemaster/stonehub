class_name SSArt
extends RefCounted
## Farben, Materialien und Shader von Schwimmstein (helle, überflutete Fliesenhallen im Anime-Look).
##
## Ein gemeinsamer Shader für Architektur, Pflanzen, Boote und Figur (WORLD_SHADER):
## - Farbe aus den Eckpunktfarben (sRGB), Fliesen aus der Weltlage (UV.x = Fliesengröße, UV.y = Fugen),
##   jede Fliese leicht anders hell, Fugen mit Kantenglättung und Ausblendung in der Ferne
## - unter Wasser (y < 0): Färbung nach Tiefe und Blickweg, Lichtnetz (Kaustik) auf nach oben zeigenden Flächen
## - in der Spiegelung (Kamera unter der Wasserfläche) wird alles unter Wasser weggeschnitten
## - Eckpunktfarbe mit Alpha < 1 leuchtet (Lampen, Glasfenster)

const TILE_WHITE := Color(0.93, 0.95, 0.96)
const TILE_BLUE := Color(0.62, 0.82, 0.90)
const TILE_DEEP := Color(0.28, 0.58, 0.72)
const TILE_MINT := Color(0.74, 0.90, 0.86)
const TILE_FLOOR := Color(0.84, 0.92, 0.95)
const LANE := Color(0.13, 0.30, 0.55)
const GROUT := Color(0.70, 0.76, 0.79)
const CEILING := Color(0.90, 0.94, 0.96)
const SOIL := Color(0.36, 0.27, 0.20)
const LEAF := [Color(0.42, 0.70, 0.30), Color(0.52, 0.78, 0.34), Color(0.34, 0.60, 0.28), Color(0.62, 0.84, 0.40)]
const LEAF_DARK := Color(0.20, 0.40, 0.22)
const MOSS := Color(0.52, 0.66, 0.40)
const TRUNK := Color(0.45, 0.34, 0.25)
const BRASS := Color(0.86, 0.70, 0.38)
const STEEL := Color(0.78, 0.82, 0.85)
const WATER_TINT := Color(0.36, 0.80, 0.84)

const LAYER_WORLD := 1       ## Architektur, Pflanzen
const LAYER_BOAT := 2        ## Boot und Figur
const LAYER_FX := 16         ## Funkeln, Partikel (nicht gespiegelt)

static var _mats := {}


static func world() -> ShaderMaterial:
	return _shader_mat("world", WORLD_SHADER)


## Wie world(), aber ohne Rückseiten-Wegschneiden (Segel, dünne Teile).
static func world_2s() -> ShaderMaterial:
	return _shader_mat("world2s", WORLD_SHADER.replace("cull_back", "cull_disabled"))


static func waterfall() -> ShaderMaterial:
	var m := _shader_mat("fall", FALL_SHADER)
	m.render_priority = 2
	return m


static func shaft() -> ShaderMaterial:
	var m := _shader_mat("shaft", SHAFT_SHADER)
	m.render_priority = 3
	return m


## Unsichtbare Abdeckung über offenen Booten: schreibt nur Tiefe, damit kein Wasser im Boot erscheint.
static func water_mask() -> ShaderMaterial:
	var m := _shader_mat("mask", MASK_SHADER)
	m.render_priority = -1
	return m


static func sparkle() -> ShaderMaterial:
	var m := _shader_mat("sparkle", SPARKLE_SHADER)
	m.render_priority = 4
	return m


static func glass() -> ShaderMaterial:
	var m := _shader_mat("glass", GLASS_SHADER)
	m.render_priority = 0
	return m


static func mist() -> StandardMaterial3D:
	if _mats.has("mist"):
		return _mats["mist"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_dot()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 3
	_mats["mist"] = m
	return m


static func _shader_mat(key: String, code: String) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = code
	m.shader = sh
	_mats[key] = m
	return m


static var _dot: ImageTexture


## Weicher runder Punkt (Gischt, Nebel).
static func soft_dot() -> ImageTexture:
	if _dot != null:
		return _dot
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	_dot = ImageTexture.create_from_image(img)
	return _dot


## Einmal im Hauptthread aufrufen (Kugel-Tabelle, Materialien), bevor Hintergrund-Threads Modelle bauen.
static func prepare() -> void:
	SSMesh.ico_tris()
	SSMesh.ico20()
	world()
	world_2s()
	waterfall()
	shaft()
	water_mask()
	sparkle()
	glass()


## Zeit für alle Shader dieser Art (Wasserfälle, Kaustik) – entspricht der Wasserzeit.
static func set_time(t: float) -> void:
	for key in ["world", "world2s", "fall", "shaft"]:
		if _mats.has(key):
			var m: ShaderMaterial = _mats[key]
			m.set_shader_parameter("t", t)


static func shade(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)


const WORLD_SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float t;
uniform vec3 water_col : source_color = vec3(0.30, 0.74, 0.80);

varying vec3 v_world;
varying vec3 v_nw;

vec3 to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float caustic(vec2 p, float tm) {
	vec2 a = p * 0.85 + vec2(tm * 0.21, tm * 0.13);
	vec2 b = p * 1.15 - vec2(tm * 0.17, -tm * 0.19);
	a += 0.9 * vec2(sin(a.y * 1.3 + tm * 0.7), sin(a.x * 1.1 - tm * 0.6));
	b += 0.9 * vec2(sin(b.y * 1.2 - tm * 0.5), sin(b.x * 1.4 + tm * 0.8));
	float l1 = pow(1.0 - abs(sin(a.x + 0.7 * sin(a.y))), 7.0);
	float l2 = pow(1.0 - abs(sin(b.y + 0.7 * sin(b.x))), 7.0);
	return l1 + l2;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV.y < 0.0) {
		// Pflanzen wiegen sich leicht (UV.y = −Gewicht)
		float w = -UV.y;
		VERTEX.x += sin(t * 1.3 + v_world.y * 0.9 + v_world.z * 0.4) * 0.07 * w;
		VERTEX.z += cos(t * 1.1 + v_world.y * 0.7 + v_world.x * 0.3) * 0.06 * w;
		v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
	v_nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && v_world.y < -0.02) {
		discard;
	}
	vec3 nw = normalize(v_nw);
	if (!FRONT_FACING) {
		nw = -nw;
		NORMAL = -NORMAL;
	}
	vec3 base = to_lin(COLOR.rgb);
	float tile = UV.x;
	if (tile > 0.0) {
		vec2 tp;
		if (abs(nw.y) > 0.7) {
			tp = v_world.xz;
		} else {
			vec2 tg = normalize(vec2(-nw.z, nw.x));
			tp = vec2(dot(v_world.xz, tg), v_world.y);
		}
		vec2 q = tp / tile;
		vec2 fw = fwidth(q);
		vec2 f = abs(fract(q) - 0.5);
		float lw = 0.045;
		float gx = smoothstep(0.5 - lw - fw.x, 0.5 - lw + fw.x * 0.5, f.x);
		float gy = smoothstep(0.5 - lw - fw.y, 0.5 - lw + fw.y * 0.5, f.y);
		float fade = clamp(1.0 - (max(fw.x, fw.y) - 0.18) / 0.25, 0.0, 1.0);
		float grout = max(gx, gy) * fade * UV.y;
		float var_t = (hash2(floor(q)) - 0.5) * 0.07 * fade;
		base *= (1.0 + var_t);
		base = mix(base, base * vec3(0.74, 0.79, 0.82), grout);
		ROUGHNESS = mix(0.34, 0.8, grout);
		SPECULAR = 0.45;
	} else {
		ROUGHNESS = 0.72;
		SPECULAR = 0.3;
	}
	vec3 emit = vec3(0.0);
	if (COLOR.a < 0.99) {
		emit = base * (1.0 - COLOR.a) * 3.0;
	}
	if (v_world.y < 0.0) {
		float depth = -v_world.y;
		vec3 vd = normalize(CAMERA_POSITION_WORLD - v_world);
		float path = depth / max(abs(vd.y), 0.22);
		vec3 tr = exp(-path * vec3(0.62, 0.20, 0.15));
		float c = caustic(v_world.xz, t) * smoothstep(0.2, 0.8, nw.y) * exp(-depth * 0.35);
		emit += base * c * 0.45;
		emit += water_col * (1.0 - tr.g) * 0.42;
		base *= tr;
	}
	ALBEDO = base;
	EMISSION = emit;
}
"""

const FALL_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled;

uniform float t;

varying vec3 v_world;

float hash1(float n) {
	return fract(sin(n * 91.345) * 47453.123);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && v_world.y < -0.02) {
		discard;
	}
	// UV.x = Umfang (m), UV.y = Fallhöhe von oben (m), COLOR.a = Stärke
	float u = UV.x * 2.2;
	float col_i = floor(u);
	float fu = fract(u);
	float spd = 6.0 + hash1(col_i) * 3.0;
	float v = UV.y * 0.55 - t * spd * 0.55 + hash1(col_i + 7.0) * 10.0;
	float streak = smoothstep(0.0, 0.25, fu) * smoothstep(1.0, 0.75, fu);
	float band = 0.55 + 0.45 * sin(v * 6.2831) * sin(v * 2.7 + col_i);
	float body = streak * band;
	float top = smoothstep(0.0, 1.2, UV.y);
	float near_water = 1.0 - smoothstep(0.0, 1.1, v_world.y);
	float a = (0.18 + 0.6 * body) * top * COLOR.a;
	a = max(a, near_water * (0.25 + 0.3 * body) * COLOR.a);
	vec3 col = mix(vec3(0.70, 0.88, 0.97), vec3(0.97, 0.99, 1.0), body * 0.7 + near_water * 0.4);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.95);
}
"""

const SHAFT_SHADER := """
shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, unshaded, shadows_disabled;

uniform float t;

varying vec3 v_world;
varying vec3 v_nw;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0) {
		discard;
	}
	vec3 vd = normalize(CAMERA_POSITION_WORLD - v_world);
	float side = pow(1.0 - abs(dot(normalize(v_nw), vd)), 1.5);
	float edge = 1.0 - side;
	float fall = UV.y;  // 0 oben, 1 unten
	float flick = 0.85 + 0.15 * sin(t * 0.7 + v_world.x * 0.3 + v_world.z * 0.2);
	float a = edge * edge * (1.0 - fall) * (1.0 - fall) * 0.06 * COLOR.a * flick;
	ALBEDO = vec3(1.0, 0.98, 0.9) * a;
}
"""

const MASK_SHADER := """
shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_always, unshaded, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
}
"""

const SPARKLE_SHADER := """
shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, unshaded, shadows_disabled;

uniform float pulse = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float star = max(0.0, 1.0 - abs(p.x) * 9.0) * max(0.0, 1.0 - abs(p.y) * 1.1)
		+ max(0.0, 1.0 - abs(p.y) * 9.0) * max(0.0, 1.0 - abs(p.x) * 1.1);
	float glow = exp(-r * r * 7.0);
	float a = (star * 0.9 + glow * 0.8) * pulse * COLOR.a;
	ALBEDO = vec3(1.0, 0.97, 0.85) * a;
}
"""

const GLASS_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;

varying vec3 v_world;

vec3 to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && v_world.y < -0.02) {
		discard;
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = to_lin(COLOR.rgb);
	ROUGHNESS = 0.08;
	SPECULAR = 0.9;
	ALPHA = clamp(COLOR.a + fres * 0.5, 0.0, 1.0);
}
"""
