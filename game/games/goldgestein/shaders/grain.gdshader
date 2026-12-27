shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Erdklumpen und Kruemel: gleiche Koernung und Farbe wie die lockere Erde im Gelaende (terrain.gdshader)
uniform sampler2D soil_tex : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
varying vec3 ln;
varying vec3 col;
void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * s; ln = NORMAL; // Groesse in Metern, damit die Koernung gleich bleibt, und am Korn fest
	lp += vec3(dot(COLOR.rgb, vec3(91.0, 53.0, 37.0)));
	NORMAL = normalize(NORMAL / max(s * s, vec3(1e-9)));
	col = pow(COLOR.rgb, vec3(2.2)); col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, 0.74);
}
void fragment() {
	vec3 w = pow(abs(normalize(ln)), vec3(4.0)); w /= w.x + w.y + w.z;
	vec4 s = texture(soil_tex, lp.zy * 1.1) * w.x + texture(soil_tex, lp.xz * 1.1) * w.y + texture(soil_tex, lp.xy * 1.1) * w.z;
	NORMAL = normalize(NORMAL + vec3(s.r * 2.0 - 1.0, s.g * 2.0 - 1.0, 0.0) * 0.8);
	ALBEDO = col * mix(0.62, 1.75, s.a); ROUGHNESS = 0.94; SPECULAR = 0.25; AO = 0.65 + 0.4 * s.b; AO_LIGHT_AFFECT = 0.3;
}
