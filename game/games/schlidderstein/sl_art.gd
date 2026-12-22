class_name SLArt
extends RefCounted
## Shader und Materialien von Schlidderstein. Eckpunktfarben sind sRGB; Alpha < 1 heißt „leuchtet“.
## Alle Materialien werden einmal angelegt und geteilt.

const SRGB := """
vec3 lin(vec3 c) { return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, vec3(lessThan(c, vec3(0.04045)))); }
"""

const LIT := "shader_type spatial;\nrender_mode cull_back;\nuniform float rough = 0.85;\nuniform float spec = 0.2;\nuniform float glow_gain = 2.0;\n" + SRGB + """
void vertex() { COLOR.rgb = lin(COLOR.rgb); }
void fragment() {
	float g = 1.0 - COLOR.a;
	ALBEDO = COLOR.rgb * (1.0 - g);
	EMISSION = COLOR.rgb * g * glow_gain;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
"""

## Laub und Nadeln: Farbe je Baum leicht verschieden, wiegt sich im Wind.
const LEAF := "shader_type spatial;\nrender_mode cull_back;\nuniform float now = 0.0;\n" + SRGB + """
void vertex() {
	COLOR.rgb = lin(COLOR.rgb);
	vec3 o = MODEL_MATRIX[3].xyz;
	float v = fract(sin(dot(o.xz, vec2(12.98, 78.23))) * 43758.5);
	COLOR.rgb *= vec3(1.0 + v * 0.42, 1.05 + v * 0.28, 1.0 + v * 0.25);
	float k = max(VERTEX.y - 1.2, 0.0) * 0.018;
	VERTEX.x += sin(now * 1.3 + o.x * 0.2 + o.z * 0.13) * k;
	VERTEX.z += cos(now * 1.1 + o.z * 0.2) * k * 0.7;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
"""

## Gelände: Naturboden aus Eckpunktfarben (facettiert), Beläge gestochen scharf aus den Abstandsfeldern der Welt.
const TERRAIN := "shader_type spatial;\nrender_mode cull_back;\n" + SRGB + """
uniform sampler2D sdf : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float world_size = 700.0;
uniform float grid_n = 351.0;
uniform float wet = 0.0;
uniform float edge_lines = 1.0;
varying vec3 wpos;
void vertex() {
	COLOR.rgb = lin(COLOR.rgb);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float cover(float d, float fw) { return 1.0 - smoothstep(-fw, fw, d); }
void fragment() {
	vec2 uv = ((wpos.xz / world_size + 0.5) * (grid_n - 1.0) + 0.5) / grid_n;
	vec4 d = texture(sdf, uv);
	float px = length(fwidth(wpos.xz)) * 0.7;
	float n1 = texture(noise_tex, wpos.xz * 0.021).r;
	float n2 = texture(noise_tex, wpos.xz * 0.17).r;
	float n3 = texture(noise_tex, wpos.xz * 1.1).r;
	float near = 1.0 - smoothstep(30.0, 120.0, -VERTEX.z);
	// Naturboden mit Facetten
	vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(fn, VIEW) < 0.0) fn = -fn;
	vec3 c = COLOR.rgb * (0.84 + n1 * 0.3 + (n2 - 0.5) * 0.18 + (n3 - 0.5) * 0.22 * near);
	float r = 0.95;
	float jag = (n2 - 0.5) * 1.6 + (n3 - 0.5) * 0.5;
	// Schotter
	float g = cover(d.r + jag * 0.8, max(px, 0.25));
	vec3 gc = vec3(0.34, 0.285, 0.215) * (0.72 + n2 * 0.3 + (n3 - 0.5) * 0.7 * near + (n1 - 0.5) * 0.3);
	c = mix(c, gc, g);
	// Bankett neben Asphalt
	float sh = cover(d.a - 1.1 + jag * 0.5, max(px, 0.2)) * (1.0 - g);
	c = mix(c, vec3(0.23, 0.2, 0.15) * (0.8 + n3 * 0.4), sh * 0.8);
	// Beton mit Fugen
	float b = cover(d.g, max(px, 0.03));
	vec2 cell = abs(fract(wpos.xz / 6.0) - 0.5) * 6.0;
	float joint = (1.0 - smoothstep(0.03, 0.03 + max(px, 0.03), min(3.0 - cell.x, 3.0 - cell.y))) * near;
	float pn = fract(sin(dot(floor(wpos.xz / 6.0), vec2(12.98, 78.23))) * 43758.5);
	vec3 bc = vec3(0.33, 0.325, 0.31) * (0.86 + n1 * 0.22 + (n3 - 0.5) * 0.16 * near + (pn - 0.5) * 0.1) * (1.0 - joint * 0.45);
	c = mix(c, bc, b);
	r = mix(r, 0.85, b);
	// Pflaster
	float k = cover(d.b, max(px, 0.03));
	vec2 q = wpos.xz * vec2(3.2, 3.2);
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 f = abs(fract(q) - 0.5);
	float st = fract(sin(dot(floor(q), vec2(41.3, 17.9))) * 9731.3);
	vec3 kc = mix(vec3(0.12, 0.10, 0.09), vec3(0.34, 0.27, 0.23) * (0.75 + st * 0.5), 1.0 - smoothstep(0.36, 0.46, max(f.x, f.y)) );
	c = mix(c, mix(vec3(0.28, 0.225, 0.19), kc, near), k);
	// Asphalt mit Rissen, Flicken und Randlinie
	float a = cover(d.a, max(px, 0.03));
	vec3 ac = vec3(0.088, 0.09, 0.098) * (0.8 + n1 * 0.45 + (n3 - 0.5) * 0.5 * near + (n2 - 0.5) * 0.25);
	float line = smoothstep(-0.42 - px, -0.42 + px, d.a) * (1.0 - smoothstep(-0.27 - px, -0.27 + px, d.a));
	ac = mix(ac, vec3(0.72, 0.72, 0.68) * (0.8 + n3 * 0.3), line * edge_lines * 0.85);
	c = mix(c, ac, a);
	r = mix(r, 0.8 - wet * 0.35, a);
	float pave = max(max(a, b), max(k, sh));
	NORMAL = normalize(mix(fn, NORMAL, pave));
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = 0.18 + wet * 0.3 * a;
}
"""

## Markierungen, Randsteine, Reifenspuren: liegen knapp über dem Boden und werden zur Kamera hin versetzt.
const DECAL := "shader_type spatial;\nrender_mode cull_disabled, skip_vertex_transform, blend_mix, depth_draw_never;\n" + SRGB + """
uniform float bias = 0.996;
void vertex() {
	COLOR.rgb = lin(COLOR.rgb);
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * bias;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
}
"""

const WATER := """
shader_type spatial;
render_mode cull_back;
uniform float now = 0.0;
uniform vec3 deep : source_color = vec3(0.05, 0.22, 0.36);
uniform vec3 light_c : source_color = vec3(0.2, 0.55, 0.65);
uniform vec3 sky_c : source_color = vec3(0.9, 0.7, 0.5);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise_tex, wpos.xz * 0.018 + vec2(now * 0.006, now * 0.004)).r;
	float b = texture(noise_tex, wpos.xz * 0.05 - vec2(now * 0.011, -now * 0.007)).r;
	float h = a * 0.6 + b * 0.4;
	vec3 n = normalize(vec3((a - 0.5) * 0.5, 1.0, (b - 0.5) * 0.5));
	vec3 vn = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(vn, VIEW), 0.0, 1.0), 3.0);
	float glint = smoothstep(0.62, 0.7, h);
	ALBEDO = mix(deep, light_c, h * 0.7) + glint * 0.1;
	EMISSION = sky_c * fr * 0.22;
	NORMAL = vn;
	ROUGHNESS = 0.42;
	SPECULAR = 0.25;
}
"""

## Autolack: Grundfarbe, Dekor (0 ohne, 1 Streifen, 2 Startnummer, 3 Flammen, 4 zweifarbig, 5 Inselwellen), Klarlack.
const PAINT := "shader_type spatial;\nrender_mode cull_back;\n" + """
uniform vec3 col_a : source_color = vec3(0.8);
uniform vec3 col_b : source_color = vec3(0.1);
uniform int dekor = 0;
uniform float half_len = 2.1;
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
float box(vec2 p, vec2 c, vec2 h) { vec2 q = abs(p - c) - h; return step(max(q.x, q.y), 0.0); }
void fragment() {
	vec3 c = col_a;
	float m = 0.0;
	if (dekor == 1) {
		float x = abs(lp.x);
		m = step(0.08, x) * step(x, 0.26) * step(0.4, ln.y);
		m = max(m, step(abs(lp.y - 0.44), 0.05) * step(0.5, abs(ln.x)));
	} else if (dekor == 2) {
		vec2 p = vec2(lp.z * sign(lp.x), lp.y - 0.62);
		float side = step(0.6, abs(ln.x));
		float ring = step(length(p - vec2(0.0, 0.0)), 0.25);
		p.x = -p.x;
		float dg = 0.0;
		dg = max(dg, box(p, vec2(0.09, 0.12), vec2(0.07, 0.018)));
		dg = max(dg, box(p, vec2(0.14, 0.0), vec2(0.02, 0.13)));
		dg = max(dg, box(p, vec2(-0.09, 0.0), vec2(0.02, 0.13)));
		m = ring * side;
		c = mix(c, col_b, max(m, step(abs(lp.x), 0.14) * step(0.4, ln.y)));
		c = mix(c, vec3(0.02), dg * ring * side);
		m = 0.0;
	} else if (dekor == 3) {
		float z = (lp.z + half_len) / (half_len * 2.0);
		float w = abs(fract(lp.y * 5.0 + 0.2) - 0.5) * 2.0;
		float t = abs(fract(lp.x * 3.4 + 0.5) - 0.5) * 2.0;
		float len = mix(w, t, step(0.6, ln.y));
		m = step(z, 0.12 + len * 0.36);
		c = mix(c, mix(vec3(1.0, 0.75, 0.05), col_b, smoothstep(0.0, 0.4, z)), m);
		m = 0.0;
	} else if (dekor == 4) {
		m = step(lp.y, 0.56 + 0.05 * step(0.0, lp.z));
		m = max(m, step(0.7, ln.y) * step(lp.z, -0.7));
	} else if (dekor == 5) {
		float wv = 0.5 + sin(lp.z * 3.2) * 0.1;
		m = step(lp.y, wv);
		c = mix(c, vec3(0.95), step(abs(lp.y - wv), 0.03) * step(0.3, abs(ln.x)));
	}
	c = mix(c, col_b, m);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = c * 0.76;
	METALLIC = 0.05;
	ROUGHNESS = 0.36;
	SPECULAR = 0.4;
	EMISSION = vec3(0.6, 0.7, 0.8) * fr * 0.07;
}
"""

## Rauch und Staub: der Shader bewegt jedes Teilchen aus Geburtszeit und Startgeschwindigkeit – kein Rechnen je Bild.
## Transform: Spalte 0 = Geschwindigkeit, Spalte 3 = Ort. INSTANCE_CUSTOM: Geburt, Lebensdauer, Größe, Zufall.
const SMOKE := "shader_type spatial;\nrender_mode cull_disabled, blend_mix, depth_draw_never, unshaded, skip_vertex_transform;\n" + SRGB + """
uniform float now = 0.0;
uniform float light = 1.0;
uniform float grow = 3.0;
uniform float gravity = 0.0;
uniform float hard = 0.0;
varying float fade;
varying float rnd;
void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float t = age / max(INSTANCE_CUSTOM.y, 0.001);
	rnd = INSTANCE_CUSTOM.w;
	vec3 vel = MODEL_MATRIX[0].xyz;
	vec3 p = MODEL_MATRIX[3].xyz + vel * (1.0 - exp(-age * 1.6)) / 1.6 + vec3(0.25, 0.5, 0.1) * age * age * 0.25 * (1.0 - hard) - vec3(0.0, gravity * age * age * 0.5, 0.0);
	float s = INSTANCE_CUSTOM.z * (0.35 + grow * sqrt(clamp(t, 0.0, 1.0)));
	if (t < 0.0 || t > 1.0) s = 0.0;
	float a = rnd * 6.28 + age * (rnd - 0.5) * 1.5;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s;
	vec3 v = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	VERTEX = v + vec3(q, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	fade = clamp((1.0 - t) * 1.5, 0.0, 1.0) * clamp(t * 14.0, 0.0, 1.0) * clamp((-v.z - 0.6) * 0.8, 0.0, 1.0);
	COLOR.rgb = lin(COLOR.rgb);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float ang = atan(p.y, p.x);
	float r = length(p) * (1.0 + 0.12 * sin(ang * 5.0 + rnd * 20.0) + 0.07 * sin(ang * 9.0 + rnd * 40.0));
	float a = mix(1.0 - smoothstep(0.25, 1.0, r), 1.0 - step(0.8, r), hard);
	ALBEDO = COLOR.rgb * light * (0.9 + 0.2 * (0.5 - p.y * 0.5));
	ALPHA = a * COLOR.a * fade;
}
"""

const GLOW := "shader_type spatial;\nrender_mode cull_disabled, blend_add, depth_draw_never, unshaded;\nuniform float power = 1.0;\n" + SRGB + """
void vertex() { COLOR.rgb = lin(COLOR.rgb); }
void fragment() { ALBEDO = COLOR.rgb * COLOR.a * power; }
"""

static var _mats := {}
static var _noise: ImageTexture


static func noise_tex() -> ImageTexture:
	if _noise == null:
		var f := FastNoiseLite.new()
		f.seed = 9
		f.frequency = 0.03
		f.fractal_octaves = 4
		var img := f.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


static func _make(key: String, code: String, params := {}) -> ShaderMaterial:
	if not _mats.has(key):
		var sh := Shader.new()
		sh.code = code
		var m := ShaderMaterial.new()
		m.shader = sh
		for p: String in params:
			m.set_shader_parameter(p, params[p])
		_mats[key] = m
	return _mats[key]


static func lit() -> ShaderMaterial:
	return _make("lit", LIT)


static func glossy() -> ShaderMaterial:
	return _make("glossy", LIT, {"rough": 0.32, "spec": 0.55})


static func leaf() -> ShaderMaterial:
	return _make("leaf", LEAF)


static func decal() -> ShaderMaterial:
	return _make("decal", DECAL)


## Rauch, Staub (weich) oder Funken und Steinchen (hard).
static func smoke(hard := false) -> ShaderMaterial:
	if hard:
		return _make("smoke_hard", SMOKE, {"hard": 1.0, "gravity": 9.0, "grow": 0.4})
	return _make("smoke", SMOKE, {})


static func glow() -> ShaderMaterial:
	return _make("glow", GLOW)


static func water() -> ShaderMaterial:
	return _make("water", WATER, {"noise_tex": noise_tex()})


static func terrain(w: SLWorld) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _make("terrain", TERRAIN).shader
	var fl := PackedFloat32Array()
	var cnt := w.n * w.n
	fl.resize(cnt * 4)
	for ch in 4:
		var s := w.sdf[ch]
		var j := ch
		for i in cnt:
			fl[j] = s[i]
			j += 4
	var img := Image.create_from_data(w.n, w.n, false, Image.FORMAT_RGBAF, fl.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	m.set_shader_parameter("sdf", ImageTexture.create_from_image(img))
	m.set_shader_parameter("noise_tex", noise_tex())
	m.set_shader_parameter("world_size", w.size)
	m.set_shader_parameter("grid_n", float(w.n))
	m.set_shader_parameter("wet", 0.5 if w.night else 0.0)
	return m


static func paint(car_id: String, lack: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _make("paint", PAINT).shader
	var p: Dictionary = SLCars.PAINTS[clampi(lack, 0, SLCars.PAINTS.size() - 1)]
	var d := SLCars.get_car(car_id)
	m.set_shader_parameter("col_a", p["a"] if p.has("a") else d["farbe"])
	m.set_shader_parameter("col_b", p["b"] if p.has("b") else Color(0.05, 0.05, 0.06))
	m.set_shader_parameter("dekor", int(p["dekor"]))
	m.set_shader_parameter("half_len", float(d["len"]) / 2.0)
	return m


static func glass() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.08, 0.1, 0.62)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.metallic_specular = 0.8
		_mats["glass"] = m
	return _mats["glass"]


## Himmel, Licht und Nebel je Stimmung: „tag“, „abend“, „nacht“, „insel“.
static func environment(parent: Node, mood: String) -> Dictionary:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.4
	env.tonemap_exposure = 1.12
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.0
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var sm := ProceduralSkyMaterial.new()
	var sun := DirectionalLight3D.new()
	sun.light_specular = 0.2
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	sun.shadow_bias = 0.06
	sun.shadow_blur = 1.4
	var hor: Color
	match mood:
		"nacht":
			sm.sky_top_color = Color(0.03, 0.05, 0.13)
			hor = Color(0.15, 0.18, 0.33)
			env.ambient_light_color = Color(0.36, 0.44, 0.75)
			env.ambient_light_energy = 0.95
			env.fog_depth_begin = 60.0
			env.fog_depth_end = 420.0
			sun.light_color = Color(0.6, 0.7, 1.0)
			sun.light_energy = 0.55
			sun.rotation_degrees = Vector3(-38, 140, 0)
			sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		"abend":
			sm.sky_top_color = Color(0.16, 0.2, 0.42)
			hor = Color(0.95, 0.55, 0.32)
			env.ambient_light_color = Color(0.66, 0.58, 0.72)
			env.ambient_light_energy = 0.95
			env.fog_depth_begin = 90.0
			env.fog_depth_end = 560.0
			sun.light_color = Color(1.0, 0.68, 0.42)
			sun.light_energy = 0.95
			sun.rotation_degrees = Vector3(-17, 58, 0)
		"insel":
			sm.sky_top_color = Color(0.24, 0.42, 0.78)
			hor = Color(0.98, 0.78, 0.55)
			env.ambient_light_color = Color(0.76, 0.76, 0.86)
			env.ambient_light_energy = 0.9
			env.fog_depth_begin = 130.0
			env.fog_depth_end = 640.0
			sun.light_color = Color(1.0, 0.86, 0.64)
			sun.light_energy = 1.12
			sun.rotation_degrees = Vector3(-31, 52, 0)
		_:
			sm.sky_top_color = Color(0.2, 0.46, 0.9)
			hor = Color(0.74, 0.86, 0.97)
			env.ambient_light_color = Color(0.78, 0.86, 0.96)
			env.ambient_light_energy = 0.88
			env.fog_depth_begin = 130.0
			env.fog_depth_end = 560.0
			sun.light_color = Color(1.0, 0.96, 0.88)
			sun.light_energy = 1.12
			sun.rotation_degrees = Vector3(-48, 40, 0)
	sm.sky_horizon_color = hor
	sm.ground_horizon_color = hor
	sm.ground_bottom_color = hor.darkened(0.12)
	sm.sky_curve = 0.12
	env.fog_light_color = hor
	sky.sky_material = sm
	env.sky = sky
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	parent.add_child(sun)
	return {"env": env, "sun": sun}
