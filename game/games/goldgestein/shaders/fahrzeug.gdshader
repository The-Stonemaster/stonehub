shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Kipper, Radlader und Raupen: alle Werkstoffe eines Teils in einem Zeichenaufruf. Eckpunktfarbe: Rot = eingebackenes AO,
// Grün = Nummer des Werkstoffs (GGMats.PALETTE). Schmutz und Kratzer wie in machine.gdshader beim Bagger.
uniform vec3 color[24] : source_color;
uniform vec4 prop[24];     // Rauheit, Metall, Schmutz, Klarlack
uniform vec2 extra[24];    // Kratzer, Eigenleuchten
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
varying vec3 ln;
varying flat vec3 mc;
varying flat vec4 mp;
varying flat vec2 mx;
void vertex() {
	lp = VERTEX; ln = NORMAL;
	int i = int(COLOR.g * 255.0 / 8.0 + 0.5);
	mc = color[i]; mp = prop[i]; mx = extra[i];
}
void fragment() {
	float ao = COLOR.r;
	vec3 a = abs(ln);
	bool xm = a.x > a.y && a.x > a.z, ym = !xm && a.y > a.z;
	vec2 uv = xm ? lp.zy : (ym ? lp.xz : lp.xy);
	bool x2 = !xm && (ym ? a.x > a.z : a.x > a.y), y2 = !ym && !x2 && (xm ? a.y > a.z : true);
	vec2 uw = x2 ? lp.zy : (y2 ? lp.xz : lp.xy);
	float hi = xm ? a.x : (ym ? a.y : a.z), lo = x2 ? a.x : (y2 ? a.y : a.z), bl = 0.5 * smoothstep(0.62, 1.0, lo / max(hi, 0.001));
	vec4 n = mix(texture(noise_tex, uv * 0.42), texture(noise_tex, uw * 0.42), bl), m = mix(texture(noise_tex, uv * 1.9 + 0.37), texture(noise_tex, uw * 1.9 + 0.37), bl);
	float d = smoothstep(0.30, 0.95, (1.0 - ao) * 0.78 + (n.r - 0.5) * 0.85 + (m.g - 0.5) * 0.6 + mp.z * 0.85 + a.y * step(0.0, ln.y) * 0.10);
	vec3 c = mc * mix(0.90, 1.07, n.g);
	float sc = smoothstep(0.62, 0.90, mix(texture(noise_tex, uv * vec2(0.9, 0.5)).a, texture(noise_tex, uw * vec2(0.9, 0.5)).a, bl)) * smoothstep(0.42, 0.72, n.b * 0.6 + m.r * 0.4) * mx.x * 0.8;
	c = mix(c, vec3(0.42, 0.40, 0.37), sc);
	ALBEDO = mix(c, vec3(0.205, 0.150, 0.098) * mix(0.7, 1.25, m.r), d * 0.88);
	EMISSION = mc * mx.y;
	ROUGHNESS = mix(clamp(mp.x + (m.b - 0.5) * 0.18, 0.05, 1.0), 0.95, d);
	METALLIC = max(mp.y, sc * 0.6) * (1.0 - d);
	CLEARCOAT = mp.w * (1.0 - d); CLEARCOAT_ROUGHNESS = 0.18;
	AO = ao; AO_LIGHT_AFFECT = 0.35;
}
