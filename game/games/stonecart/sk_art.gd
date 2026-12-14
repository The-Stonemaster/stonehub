class_name SKArt
extends RefCounted
## Materialien, Shader und Farben von Stonecart (Retro-Look der 2000er/2010er: glatte, glänzende Figuren und
## Karts, detailreiche facettierte Umgebung, weiche Fahrbahn).
##
## Eckpunktfarben sind sRGB; Alpha < 1 = Eigenleuchten (1 − Alpha). Alle Materialien werden einmal angelegt
## und wiederverwendet (wenige Zeichenaufrufe, sparsam auf dem Steam Deck).

const LIT_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform float rough = 0.8;
uniform float spec = 0.25;
uniform float rim_amount = 0.0;
uniform float detail = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 c = COLOR.rgb;
	COLOR.rgb = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
void fragment() {
	float glow = 1.0 - COLOR.a;
	vec3 c = COLOR.rgb;
	if (detail > 0.0) {
		float n = texture(noise_tex, wpos.xz * 0.11).r * 0.6 + texture(noise_tex, wpos.xz * 0.47 + wpos.y * 0.2).r * 0.4;
		c *= 1.0 + (n - 0.5) * detail;
	}
	ALBEDO = c * (1.0 - glow);
	EMISSION = c * glow * 2.2;
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = rim_amount;
	RIM_TINT = 0.4;
}
"""

const TRANS_SHADER := """
shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_opaque;
uniform float glow = 0.35;
void vertex() {
	vec3 c = COLOR.rgb;
	COLOR.rgb = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * glow + vec3(fres * 0.35);
	ALPHA = clamp(COLOR.a + fres * 0.4, 0.0, 1.0);
	ROUGHNESS = 0.15;
	SPECULAR = 0.7;
}
"""

const UNSHADED_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
void vertex() {
	vec3 c = COLOR.rgb;
	COLOR.rgb = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
"""

const ADD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
void vertex() {
	vec3 c = COLOR.rgb;
	COLOR.rgb = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
void fragment() {
	ALBEDO = COLOR.rgb * COLOR.a;
}
"""

## Fahrbahn: Asphalt mit feinem Korn aus der Weltlage, Randlinien, Schachbrett an der Ziellinie.
## UV.x = d / halbe Breite (−1 … 1), UV.y = Weg in Metern ab der Ziellinie.
const ROAD_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 asphalt : source_color = vec3(0.34, 0.35, 0.37);
uniform vec3 asphalt2 : source_color = vec3(0.28, 0.29, 0.31);
uniform vec3 line_col : source_color = vec3(0.93, 0.93, 0.9);
uniform float lines = 1.0;
uniform float center_dash = 0.0;
uniform float track_len = 1000.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 c = COLOR.rgb;
	COLOR.rgb = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
void fragment() {
	float n1 = texture(noise_tex, wpos.xz * 0.045).r;
	float n2 = texture(noise_tex, wpos.xz * 0.6).r;
	float n3 = texture(noise_tex, wpos.xz * 2.3).r;
	vec3 c = mix(asphalt2, asphalt, 0.45 + (n1 - 0.5) * 0.5);
	c *= 0.94 + (n2 - 0.5) * 0.08 + (n3 - 0.5) * 0.12;
	float ax = abs(UV.x);
	float fw = fwidth(ax) * 1.5;
	float ln = smoothstep(0.885 - fw, 0.885 + fw, ax) * (1.0 - smoothstep(0.925 - fw, 0.925 + fw, ax));
	c = mix(c, line_col, ln * lines * 0.92);
	if (center_dash > 0.0) {
		float dash = step(0.5, fract(UV.y / 6.0));
		float cw = fwidth(UV.x) * 1.5;
		float cl = 1.0 - smoothstep(0.018 - cw, 0.018 + cw, ax);
		c = mix(c, line_col * vec3(1.0, 0.85, 0.4), cl * dash * center_dash);
	}
	// Ziellinie: 3 m Schachbrett
	float sl = mod(UV.y + 1.5, track_len);
	if (sl < 3.0) {
		float cx = floor((UV.x + 1.0) * 10.0);
		float cy = floor(sl * 2.0 / 3.0 * 2.0);
		float chk = mod(cx + cy, 2.0);
		c = mix(vec3(0.08), vec3(0.95), chk);
	}
	ALBEDO = c * COLOR.rgb;
	ROUGHNESS = 0.82;
	SPECULAR = 0.3;
}
"""

## Leuchtbahn im All: dunkles, halbdurchsichtiges Glas mit Neonkanten, wandernden Lichtbändern und Raster.
const GLOW_ROAD_SHADER := """
shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_opaque;
uniform vec3 edge_a : source_color = vec3(0.3, 0.95, 1.0);
uniform vec3 edge_b : source_color = vec3(1.0, 0.35, 0.85);
uniform float track_len = 1000.0;
void fragment() {
	float ax = abs(UV.x);
	float fw = fwidth(ax) * 1.5 + 0.002;
	vec3 base = vec3(0.03, 0.05, 0.12);
	float grid = 0.0;
	float gy = fract(UV.y / 4.0);
	float gfw = fwidth(UV.y / 4.0) * 1.5 + 0.002;
	grid += 1.0 - smoothstep(0.0, gfw * 1.5, min(gy, 1.0 - gy));
	float gx = fract(UV.x * 3.0);
	float gxw = fwidth(UV.x * 3.0) * 1.5 + 0.002;
	grid += 1.0 - smoothstep(0.0, gxw * 1.5, min(gx, 1.0 - gx));
	vec3 tint = mix(edge_a, edge_b, 0.5 + 0.5 * sin(UV.y * 0.035));
	vec3 c = base + tint * grid * 0.18;
	float pulse = smoothstep(0.92, 1.0, fract(UV.y / 40.0 - TIME * 0.6));
	c += tint * pulse * 0.25 * (1.0 - ax);
	float edge = smoothstep(0.9 - fw, 0.9 + fw, ax);
	float rim = smoothstep(0.97 - fw, 0.97 + fw, ax);
	c = mix(c, tint * 1.6, edge * 0.85);
	c = mix(c, vec3(1.0), rim * 0.5);
	float sl = mod(UV.y + 1.5, track_len);
	if (sl < 3.0) {
		float cx = floor((UV.x + 1.0) * 10.0);
		float cy = floor(sl * 2.0 / 3.0 * 2.0);
		c = mix(vec3(0.05, 0.05, 0.15), vec3(0.9, 0.95, 1.0), mod(cx + cy, 2.0));
	}
	ALBEDO = c;
	ALPHA = mix(0.82, 1.0, max(edge, grid * 0.5));
}
"""

## Wasser: bewegte Wellen über die Normalen, Glanz und Rand-Aufhellung.
const WATER_SHADER := """
shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_opaque;
uniform vec3 deep : source_color = vec3(0.12, 0.38, 0.52);
uniform vec3 shallow : source_color = vec3(0.35, 0.72, 0.78);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = wpos.xz * 0.06;
	float a = texture(noise_tex, uv + vec2(TIME * 0.02, TIME * 0.013)).r;
	float b = texture(noise_tex, uv * 1.7 - vec2(TIME * 0.017, -TIME * 0.021)).r;
	vec3 nm = normalize(vec3((a - 0.5) * 0.5, 1.0, (b - 0.5) * 0.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, a * 0.6 + fres * 0.4);
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
	ALPHA = 0.86;
}
"""

## Himmel im All: Sterne aus einem Gitter-Zufall, Nebel in Violett/Blau, ferne Sonne.
const SPACE_SKY := """
shader_type sky;
uniform vec3 sun_dir = vec3(0.4, 0.3, -0.8);
float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
		mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
		mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(vec3(0.01, 0.01, 0.04), vec3(0.03, 0.02, 0.08), d.y * 0.5 + 0.5);
	float neb = noise(d * 3.0) * 0.6 + noise(d * 7.0) * 0.4;
	neb = smoothstep(0.45, 0.9, neb);
	c += mix(vec3(0.25, 0.05, 0.35), vec3(0.05, 0.2, 0.45), noise(d * 2.0 + 4.0)) * neb * 0.55;
	vec3 g = d * 220.0;
	vec3 cell = floor(g);
	float h = hash(cell);
	vec3 fp = fract(g) - 0.5;
	float star = smoothstep(0.08, 0.0, length(fp)) * step(0.965, h);
	c += vec3(0.8 + 0.2 * h, 0.85, 1.0) * star * (0.6 + 0.8 * fract(h * 13.0));
	vec3 g2 = d * 90.0;
	float h2 = hash(floor(g2) + 7.0);
	float star2 = smoothstep(0.1, 0.0, length(fract(g2) - 0.5)) * step(0.985, h2);
	c += vec3(1.0, 0.9, 0.8) * star2 * 1.5;
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	c += vec3(1.0, 0.85, 0.6) * (pow(sd, 900.0) * 6.0 + pow(sd, 30.0) * 0.25);
	COLOR = c;
}
"""

static var _mats := {}
static var _noise: Texture2D


static func noise_tex() -> Texture2D:
	if _noise != null:
		return _noise
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.03
	fn.fractal_octaves = 3
	fn.seed = 2026
	var img := fn.get_seamless_image(256, 256)
	img.generate_mipmaps()
	_noise = ImageTexture.create_from_image(img)
	return _noise


static func _shader(key: String, code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = code
	m.shader = sh
	return m


## Beleuchtetes Material mit Eckpunktfarben. detail = Musterstärke aus der Weltlage (Gelände).
static func lit(rough := 0.8, spec := 0.25, rim := 0.0, detail := 0.0) -> ShaderMaterial:
	var key := "lit_%.2f_%.2f_%.2f_%.2f" % [rough, spec, rim, detail]
	if _mats.has(key):
		return _mats[key]
	var m := _shader(key, LIT_SHADER)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("spec", spec)
	m.set_shader_parameter("rim_amount", rim)
	m.set_shader_parameter("detail", detail)
	if detail > 0.0:
		m.set_shader_parameter("noise_tex", noise_tex())
	_mats[key] = m
	return m


## Glänzend (Karts, Figuren).
static func glossy() -> ShaderMaterial:
	return lit(0.32, 0.55, 0.18)


static func skin() -> ShaderMaterial:
	return lit(0.6, 0.3, 0.12)


static func terrain() -> ShaderMaterial:
	return lit(0.95, 0.1, 0.0, 0.35)


static func trans(glow := 0.35) -> ShaderMaterial:
	var key := "trans_%.2f" % glow
	if _mats.has(key):
		return _mats[key]
	var m := _shader(key, TRANS_SHADER)
	m.set_shader_parameter("glow", glow)
	m.render_priority = 1
	_mats[key] = m
	return m


static func unshaded() -> ShaderMaterial:
	if not _mats.has("unshaded"):
		var m := _shader("unshaded", UNSHADED_SHADER)
		m.render_priority = 2
		_mats["unshaded"] = m
	return _mats["unshaded"]


static func additive() -> ShaderMaterial:
	if not _mats.has("add"):
		var m := _shader("add", ADD_SHADER)
		m.render_priority = 3
		_mats["add"] = m
	return _mats["add"]


static func road(theme: String, track_len: float) -> ShaderMaterial:
	var key := "road_" + theme
	if _mats.has(key):
		var r: ShaderMaterial = _mats[key]
		r.set_shader_parameter("track_len", track_len)
		return r
	var m: ShaderMaterial
	if theme == "all":
		m = _shader(key, GLOW_ROAD_SHADER)
		m.render_priority = 0
	else:
		m = _shader(key, ROAD_SHADER)
		m.set_shader_parameter("noise_tex", noise_tex())
		match theme:
			"wueste":
				m.set_shader_parameter("asphalt", Color(0.58, 0.40, 0.30))
				m.set_shader_parameter("asphalt2", Color(0.50, 0.33, 0.25))
				m.set_shader_parameter("line_col", Color(0.96, 0.86, 0.62))
			"stadt":
				m.set_shader_parameter("asphalt", Color(0.36, 0.37, 0.40))
				m.set_shader_parameter("asphalt2", Color(0.27, 0.28, 0.31))
				m.set_shader_parameter("center_dash", 1.0)
			_:
				m.set_shader_parameter("asphalt", Color(0.40, 0.40, 0.42))
				m.set_shader_parameter("asphalt2", Color(0.33, 0.33, 0.36))
	m.set_shader_parameter("track_len", track_len)
	_mats[key] = m
	return m


static func water() -> ShaderMaterial:
	if not _mats.has("water"):
		var m := _shader("water", WATER_SHADER)
		m.set_shader_parameter("noise_tex", noise_tex())
		m.render_priority = 1
		_mats["water"] = m
	return _mats["water"]


static func space_sky(sun_dir: Vector3) -> ShaderMaterial:
	var m := _shader("space_sky", SPACE_SKY)
	m.set_shader_parameter("sun_dir", sun_dir)
	return m


## Farbe leicht zufällig abwandeln (gleicher Zufall = gleiche Welt).
static func vary(c: Color, rng: RandomNumberGenerator, amount := 0.06) -> Color:
	var f := 1.0 + rng.randf_range(-amount, amount)
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)


## Farben der Untergründe (Seitenstreifen, Gelände).
static func surf_color(surf: int, theme: String) -> Color:
	match surf:
		SKPath.Surf.GRASS:
			return Color(0.45, 0.64, 0.32)
		SKPath.Surf.SAND:
			return Color(0.86, 0.60, 0.40) if theme == "wueste" else Color(0.90, 0.82, 0.58)
		SKPath.Surf.DIRT:
			return Color(0.56, 0.40, 0.28)
		SKPath.Surf.SNOW:
			return Color(0.92, 0.95, 0.98)
		SKPath.Surf.STONE:
			return Color(0.55, 0.56, 0.58) if theme == "stadt" else Color(0.72, 0.52, 0.42)
		SKPath.Surf.METAL:
			return Color(0.55, 0.38, 0.24)
		SKPath.Surf.GLOW:
			return Color(0.2, 0.5, 0.9)
	return Color(0.5, 0.5, 0.5)
