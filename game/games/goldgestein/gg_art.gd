class_name GGArt
extends RefCounted
## Materialien und Shader von Goldgestein (Retro-Look der 2000er/2010er): facettierte Low-Poly-Umgebung,
## glatte, glänzende Fahrzeuge und Führerhäuser mit Glas, leuchtende Anzeigen über Eckpunktfarben.
##
## Eckpunktfarben sind sRGB; Alpha < 1 = Eigenleuchten (1 − Alpha). Materialien werden einmal angelegt und
## wiederverwendet (wenige Zeichenaufrufe).

const LIT_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform float rough = 0.8;
uniform float spec = 0.25;
uniform float rim_amount = 0.0;
uniform float self_light = 0.0;
uniform bool flat_normals = false;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 c = COLOR.rgb;
	COLOR.rgb = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
void fragment() {
	if (flat_normals) {
		vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	}
	float glow = 1.0 - COLOR.a;
	vec3 c = COLOR.rgb;
	ALBEDO = c * (1.0 - glow);
	EMISSION = c * glow * 2.2 + (c + vec3(0.045)) * (1.0 - glow) * self_light;
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = rim_amount;
	RIM_TINT = 0.4;
}
"""

## Lack der Maschinen: wie LIT, dazu Schmutz in Flecken (unten mehr), Kratzer und Klarlack – passend zum Bagger.
const PAINT_SHADER := """
shader_type spatial;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
varying vec3 ln;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	vec3 c = COLOR.rgb;
	COLOR.rgb = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
void fragment() {
	vec3 a = abs(ln);
	vec2 uv = a.x > a.y && a.x > a.z ? lp.zy : (a.y > a.z ? lp.xz : lp.xy);
	vec4 n = texture(noise_tex, uv * 0.42), m = texture(noise_tex, uv * 1.9 + 0.37);
	float glow = 1.0 - COLOR.a;
	float d = smoothstep(0.30, 0.95, 0.16 + (n.r - 0.5) * 0.9 + (m.g - 0.5) * 0.6 + a.y * step(0.0, ln.y) * 0.14 + 0.22 * smoothstep(1.2, -0.4, lp.y)) * (1.0 - step(0.01, glow));
	float sc = smoothstep(0.62, 0.90, texture(noise_tex, uv * vec2(0.9, 0.5)).a) * smoothstep(0.42, 0.72, n.b * 0.6 + m.r * 0.4) * 0.3 * (1.0 - step(0.01, glow));
	vec3 c = mix(COLOR.rgb * mix(0.90, 1.07, n.g), vec3(0.42, 0.40, 0.37), sc);
	ALBEDO = mix(c, vec3(0.205, 0.150, 0.098) * mix(0.7, 1.25, m.r), d * 0.88) * (1.0 - glow);
	EMISSION = COLOR.rgb * glow * 2.2;
	ROUGHNESS = mix(0.38 + (m.b - 0.5) * 0.18, 0.95, d);
	METALLIC = sc * 0.6 * (1.0 - d);
	CLEARCOAT = 0.5 * (1.0 - d);
	CLEARCOAT_ROUGHNESS = 0.18;
}
"""

## Glas der Führerhäuser: leicht getönt, Spiegelung am Rand (Fresnel), von innen und außen sichtbar.
const GLASS_SHADER := """
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.55, 0.68, 0.72);
uniform float base_alpha = 0.16;
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	ALBEDO = tint * 0.35;
	EMISSION = tint * fres * 0.25;
	ALPHA = clamp(base_alpha + fres * 0.45, 0.0, 0.85);
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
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

## Laufendes Förderband: Streifen wandern in Laufrichtung (UV.y in Metern, speed in m/s).
const BELT_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform float speed = 0.0;
uniform float offset = 0.0;
void fragment() {
	float s = fract((UV.y - offset) / 0.45);
	float rib = smoothstep(0.0, 0.08, s) * (1.0 - smoothstep(0.12, 0.2, s));
	ALBEDO = vec3(0.07, 0.07, 0.075) + rib * 0.05;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
"""

## Wasser in den Rinnen: helle, schnell fließende Streifen (UV.y entlang der Rinne).
const SLUICE_WATER := """
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded;
uniform float flow = 0.0;
void fragment() {
	float t = TIME * 2.6 * flow;
	float s1 = sin(UV.y * 9.0 - t * 6.0 + sin(UV.x * 7.0) * 0.8);
	float s2 = sin(UV.y * 23.0 - t * 11.0 + UV.x * 5.0);
	float foam = smoothstep(0.55, 1.0, s1 * 0.6 + s2 * 0.5);
	vec3 c = mix(vec3(0.32, 0.36, 0.3), vec3(0.86, 0.9, 0.86), foam);
	ALBEDO = c;
	ALPHA = (0.55 + foam * 0.35) * flow;
}
"""

static var _cache := {}


static func _shader(key: String, code: String) -> ShaderMaterial:
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = code
	m.shader = sh
	_cache[key] = m
	return m


## Normales Material mit Eckpunktfarben. flat: Normalen je Dreieck (facettiert).
static func lit(rough := 0.8, spec := 0.25, flat := false, rim := 0.0) -> ShaderMaterial:
	var key := "lit_%.2f_%.2f_%s_%.2f" % [rough, spec, flat, rim]
	var m := _shader(key, LIT_SHADER)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("spec", spec)
	m.set_shader_parameter("flat_normals", flat)
	m.set_shader_parameter("rim_amount", rim)
	return m


## Innenraum der Führerhäuser: etwas Eigenlicht (Streulicht durch die Scheiben), sonst wäre er im Schatten
## des Dachs fast schwarz.
static func interior() -> ShaderMaterial:
	var m := _shader("innen", LIT_SHADER)
	m.set_shader_parameter("rough", 0.7)
	m.set_shader_parameter("spec", 0.25)
	m.set_shader_parameter("self_light", 1.1)
	return m


## Lack der Fahrzeuge: glänzend mit Klarlack, Schmutz und Kratzern.
static func paint() -> ShaderMaterial:
	var m := _shader("lack", PAINT_SHADER)
	m.set_shader_parameter("noise_tex", GGTerrainView.tex("noise"))
	return m


## Metall, Gummi, Kunststoff (matter).
static func matte() -> ShaderMaterial:
	return lit(0.75, 0.3)


## Umgebung (facettiert).
static func env() -> ShaderMaterial:
	return lit(0.92, 0.18, true)


static func glass() -> ShaderMaterial:
	return _shader("glass", GLASS_SHADER)


static func unshaded() -> ShaderMaterial:
	return _shader("unshaded", UNSHADED_SHADER)


static func belt() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BELT_SHADER
	m.shader = sh
	return m


static func sluice_water() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SLUICE_WATER
	m.shader = sh
	return m


## Mesh-Instanz mit Material anlegen (Hilfe für Modelle).
static func instance(mesh: Mesh, mat: Material, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
