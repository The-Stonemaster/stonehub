shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Abdruck eines Kettenglieds
void fragment() {
	float y = abs(UV.y - 0.5) * 2.0, x = abs(UV.x - 0.5) * 2.0;
	float bar = smoothstep(0.55, 0.30, abs(y - 0.45)) * smoothstep(1.0, 0.9, x);
	ALBEDO = vec3(0.045, 0.032, 0.022); ROUGHNESS = 1.0;
	ALPHA = bar * 0.34 * (1.0 - smoothstep(25.0, 45.0, -VERTEX.z));
}
