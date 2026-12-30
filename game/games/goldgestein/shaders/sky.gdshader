shader_type sky;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color = vec3(0.16, 0.34, 0.66);
uniform vec3 horizon : source_color = vec3(0.66, 0.76, 0.86);
uniform vec3 sun_col : source_color = vec3(1.0, 0.93, 0.80);
uniform float cover = 0.5;
float clouds(vec2 p) {
	return texture(noise_tex, p).r * 0.58 + texture(noise_tex, p * 2.7 + 0.31).g * 0.27 + texture(noise_tex, p * 7.3 + 0.7).g * 0.15;
}
void sky() {
	vec3 d = EYEDIR; float y = max(d.y, 0.0);
	vec3 c = mix(horizon, top, pow(y, 0.48));
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	c += sun_col * (pow(s, 6.0) * 0.10 + pow(s, 60.0) * 0.22);
	if (d.y > 0.015) {
		vec2 p = d.xz / (d.y + 0.12) * 0.075;
		float n = clouds(p), n2 = clouds(p + LIGHT0_DIRECTION.xz * 0.012);
		float a = smoothstep(1.0 - cover, 1.0 - cover + 0.17, n) * smoothstep(0.015, 0.16, d.y);
		vec3 cc = mix(horizon * 0.80, vec3(1.0, 0.99, 0.97) * mix(vec3(1.0), sun_col, 0.5), clamp(0.55 + (n - n2) * 6.0 + (1.0 - n) * 0.35, 0.0, 1.0));
		c = mix(c, cc * 1.05, a * 0.92);
	}
	if (!AT_CUBEMAP_PASS) c += sun_col * smoothstep(0.99985, 0.99995, s) * 12.0;
	if (d.y < 0.0) c = mix(horizon, vec3(0.16, 0.16, 0.12), smoothstep(0.0, -0.15, d.y));
	COLOR = c;
}
