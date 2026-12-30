shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
varying vec3 tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float r = fract(sin(dot(o.xz, vec2(12.98, 78.2))) * 43758.5);
	tint = mix(vec3(0.72, 0.92, 0.70), vec3(1.25, 1.10, 0.80), r) * COLOR.r;
	VERTEX.xz += sin(TIME * 1.1 + o.x + VERTEX.y * 0.5) * 0.015 * VERTEX.y;
}
void fragment() {
	vec4 t = texture(tex, UV); ALBEDO = t.rgb * tint; ALPHA_SCISSOR_THRESHOLD = 0.42; ALPHA = t.a;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 1.0; BACKLIGHT = t.rgb * tint * 0.55;
}
