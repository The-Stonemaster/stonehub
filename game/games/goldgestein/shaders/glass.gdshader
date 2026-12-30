shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled;
uniform vec3 color : source_color = vec3(0.10, 0.14, 0.14);
uniform float base = 0.10;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// Frontscheibe des Baggers, setzt excavator.gd (_wiper). Bei allen anderen Scheiben bleibt mud 0
uniform float mud = 0.0; // Schmutz, wo der Wischer nicht hinkommt
uniform float mud_in = 0.0; // Schmutz im Wischfeld
uniform float wiped = 0.0; // so weit hat der Wischer in diesem Zug schon gewischt, rad ab Parkstellung
const vec2 PIVOT = vec2(-1.30, 1.06);
const float REACH = 1.50; // Excavator.WIPE
varying vec3 lp;
void vertex() { lp = VERTEX; }
float specks(vec2 p, float cells, float d) {
	vec2 q = p * cells; vec2 c = floor(q);
	vec3 h = fract(sin(vec3(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)), dot(c, vec2(419.2, 371.9)))) * 43758.5453);
	float e = length((q - c - 0.3 - 0.4 * h.xy) * vec2(1.0, 0.75 + 0.3 * h.x)) + (h.y - 0.5) * 0.05;
	float r = (0.07 + 0.13 * h.x * h.y) * smoothstep(0.0, 0.12, d - h.z);
	return smoothstep(r, r * 0.45, e) * step(0.001, r);
}
void fragment() {
	float f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 4.0);
	float s = smoothstep(0.60, 0.95, texture(noise_tex, lp.xy * 0.5 + lp.z * 0.5).g) * 0.12;
	vec3 col = mix(color, vec3(0.45, 0.40, 0.33), s * 4.0); float al = clamp(base + f * 0.5 + s, 0.0, 1.0); float ro = 0.06;
	if (mud + mud_in > 0.001 && lp.z < -0.84 && lp.x > -1.295 && lp.x < -0.445) {
		vec2 w = vec2(lp.x - PIVOT.x, (lp.y - PIVOT.y) * 1.025); float r = length(w); float a = atan(w.x, w.y);
		float field = smoothstep(0.188, 0.194, r) * smoothstep(0.803, 0.797, r) * smoothstep(REACH + 0.004, REACH - 0.004, a) * step(1.0, lp.y);
		float d = mix(mud * (lp.y < 1.0 ? 0.35 : 1.0), a < wiped ? 0.0 : mud_in, field);
		float film = d * (0.05 + 0.17 * texture(noise_tex, lp.xy * 0.9).g);
		float k = max(specks(lp.xy, 17.0, d * 0.75), specks(lp.xy + 3.7, 41.0, d * 0.9));
		float m = 1.0 - (1.0 - film) * (1.0 - k * 0.8);
		col = mix(col, mix(vec3(0.42, 0.35, 0.26), vec3(0.17, 0.115, 0.07), k), clamp(m / (m + al * 0.4), 0.0, 1.0)); al = 1.0 - (1.0 - al) * (1.0 - m); ro = mix(ro, 0.9, m);
	}
	ALBEDO = col; ALPHA = al; ROUGHNESS = ro; METALLIC = 0.0; SPECULAR = 0.6;
}
