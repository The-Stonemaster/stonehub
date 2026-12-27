shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Land rund um den Steinbruch: Wiese, in der Ferne Felder und Wald
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	float n = texture(noise_tex, wp.xz * 0.011).r;
	vec3 c = texture(grass_tex, wp.xz * 0.42).rgb * 0.80 * mix(vec3(0.74, 0.86, 0.62), vec3(1.30, 1.12, 0.80), smoothstep(0.25, 0.75, n));
	float far = smoothstep(160.0, 330.0, length(wp.xz)), field = texture(noise_tex, wp.xz * 0.0021).r;
	vec3 fc = mix(vec3(0.075, 0.105, 0.030), vec3(0.20, 0.175, 0.062), smoothstep(0.42, 0.62, field));
	ALBEDO = mix(c, fc * mix(0.8, 1.2, texture(noise_tex, wp.xz * 0.017).g), far * 0.75);
	ROUGHNESS = 0.95; SPECULAR = 0.2;
}
