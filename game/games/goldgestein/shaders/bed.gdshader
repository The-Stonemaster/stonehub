shader_type spatial;
uniform sampler2D hts : filter_linear, repeat_disable;
uniform vec3 color : source_color = vec3(0.4, 0.3, 0.2);
uniform vec2 size = vec2(2.3, 5.0); // Breite und Länge der Mulde
uniform sampler2D soil_tex : filter_linear_mipmap_anisotropic, repeat_enable;
// Eingezogene Kanten der Mulde (tools/modelle/kipper.py, form): Bauch, Stirnwand, Heck je (Länge, Höhe); dort liegt Blech
uniform vec2 belly = vec2(0.0, 1.0);
uniform vec2 head = vec2(0.0, 1.0);
uniform vec2 rear = vec2(0.0, 0.0);
uniform float tail = 1.0; // +1: Kippende bei +z
varying vec3 lp;
void vertex() {
	vec2 e = 1.0 / vec2(textureSize(hts, 0)); float h = textureLod(hts, UV, 0.0).r;
	float dx = textureLod(hts, UV + vec2(e.x, 0), 0.0).r - textureLod(hts, UV - vec2(e.x, 0), 0.0).r, dz = textureLod(hts, UV + vec2(0, e.y), 0.0).r - textureLod(hts, UV - vec2(0, e.y), 0.0).r;
	VERTEX.y = h - 0.03 + (textureLod(soil_tex, UV * size * 0.52, 1.0).b - 0.45) * 0.10 * smoothstep(0.0, 0.15, h);
	NORMAL = normalize(vec3(-dx / (2.0 * e.x * size.x), 1.0, -dz / (2.0 * e.y * size.y))); lp = VERTEX;
}
void fragment() {
	if (abs(lp.x) > size.x * 0.5 - belly.x * max(0.0, 1.0 - lp.y / belly.y)) discard;
	if (-lp.z * tail > size.y * 0.5 - head.x * max(0.0, 1.0 - lp.y / head.y)) discard;
	if (rear.x > 0.0 && lp.y < rear.y * (1.0 - (size.y * 0.5 - lp.z * tail) / rear.x)) discard;
	vec4 s = texture(soil_tex, lp.xz * 0.52);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4((s.r * 2.0 - 1.0) * 0.75, 0.0, (s.g * 2.0 - 1.0) * 0.75, 0.0)).xyz);
	ALBEDO = mix(vec3(dot(color, vec3(0.3, 0.55, 0.15))), color, 0.74) * mix(0.5, 1.45, s.a); ROUGHNESS = 0.95; SPECULAR = 0.2;
}
