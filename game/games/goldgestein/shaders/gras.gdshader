shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Grasbüschel laufen mit der Kamera mit, stehen nur auf Wiese und verschwinden, wo gegraben wurde
uniform sampler2DArray hmap : filter_linear, repeat_disable;
uniform sampler2D art : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 center;
uniform float span = 36.0;
varying vec3 col;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	o.xz += floor((center.xz - o.xz) / span + 0.5) * span;
	vec2 g = (o.xz + 128.0) / 32.0; vec2 t = floor(g);
	float k = 0.0; float h = 0.0;
	if (t.x >= 0.0 && t.y >= 0.0 && t.x < 8.0 && t.y < 8.0) {
		vec4 d = textureLod(hmap, vec3(((g - t) * 64.0 + 2.5) / 69.0, t.y * 8.0 + t.x), 0.0);
		h = d.r;
		float wiese = textureLod(art, ((o.xz + 128.0) * 2.0 + 0.5) / 513.0, 0.0).r;
		float n = textureLod(noise_tex, o.xz * 0.047, 0.0).g, f = distance(o.xz, center.xz) / (span * 0.5);
		k = smoothstep(0.5, 0.9, wiese) * (1.0 - smoothstep(0.012, 0.05, max(d.b, d.g))) * (1.0 - smoothstep(0.2, 0.5, d.a)) * (1.0 - smoothstep(0.72, 0.98, f)) * mix(0.45, 1.35, n);
		col = mix(vec3(0.060, 0.105, 0.022), vec3(0.170, 0.170, 0.050), smoothstep(0.40, 0.80, textureLod(noise_tex, o.xz * 0.011, 0.0).r * 0.6 + n * 0.4 + fract(o.x * 7.31) * 0.12 - 0.05));
	}
	vec3 v = mat3(MODEL_MATRIX) * VERTEX * k;
	float w = sin(TIME * 1.7 + o.x * 0.35 + o.z * 0.22) * 0.5 + sin(TIME * 3.1 + o.x) * 0.2;
	v.xz += vec2(0.10, 0.05) * w * VERTEX.y * VERTEX.y * 8.0 * k;
	col *= mix(0.55, 1.35, UV.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o.x + v.x, h + v.y - 0.01, o.z + v.z, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}
void fragment() { NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); ALBEDO = col; ROUGHNESS = 1.0; BACKLIGHT = col * 0.5; }
