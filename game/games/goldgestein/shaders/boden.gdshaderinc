// Boden von Goldgestein, nah und fern. Höhe, lockere Schicht, Grabtiefe und Verdichtung kommen aus der Erdphysik,
// die Art der unberührten Oberfläche und die Tiefe der Schichten aus der Karte.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray hmap : filter_linear, repeat_disable;
uniform sampler2DArray cmap : source_color, filter_linear, repeat_disable;
uniform sampler2D karte : source_color, filter_linear_mipmap, repeat_disable; // Farbe der unberührten Oberfläche
uniform sampler2D art : filter_linear_mipmap, repeat_disable; // Anteil Wiese, Beton, Fels, Waldboden
uniform sampler2D schicht : filter_linear, repeat_disable; // Tiefe von Goldkies und Fels unter der Oberfläche
uniform sampler2D soil_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cut_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 c_top : source_color;
uniform vec3 c_lehm : source_color;
uniform vec3 c_kies : source_color;
uniform vec3 c_fels : source_color;
uniform float water_y = -0.45;
uniform vec4 water_rect;
const float RT = 69.0;
varying vec3 wp;
varying vec2 tuv;
varying flat float layer; // Kachel im Texturfeld, folgt aus der Lage des Gitters

#ifdef NAH
const float ZELLE = 0.125;
const vec2 FELD = vec2(8.0, 32.0); // Größe einer Kachel (m), Kacheln je Seite
// Lockere Erde liegt klumpig, verdichtete glatt
float lump(vec2 p) { return textureLod(soil_tex, p * 0.31, 2.0).b; }
float lump_amp(vec4 d, float dist) { return 0.14 * mix(1.0, 0.3, smoothstep(7.0, 24.0, dist)) * smoothstep(0.03, 0.22, d.g) * (1.0 - d.a); }
#else
const float ZELLE = 0.5;
const vec2 FELD = vec2(32.0, 8.0);
#endif

void vertex() {
	vec2 kachel = floor((MODEL_MATRIX[3].xz + 128.0) / FELD.x + 0.5);
	layer = kachel.y * FELD.y + kachel.x;
	tuv = (VERTEX.xz / ZELLE + 2.5) / RT;
	float skirt = VERTEX.y;
	vec4 d = textureLod(hmap, vec3(tuv, layer), 0.0);
	VERTEX.y = d.r + skirt;
#ifdef NAH
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (lump(at.xz) - 0.42) * lump_amp(d, distance(at, CAMERA_POSITION_WORLD));
#endif
	NORMAL = vec3(0.0, 1.0, 0.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 meadow(vec2 p, float wald, out float hgt) {
	vec4 g = texture(grass_tex, p * 0.42);
	float n = texture(noise_tex, p * 0.011).r;
	hgt = g.a;
	vec3 c = g.rgb * 0.80;
#ifdef NAH
	c = g.rgb * 0.85 * mix(vec3(1.0), texture(grass_tex, p.yx * 0.083 + 0.3).rgb * 3.6, 0.45);
#endif
	c *= mix(vec3(0.74, 0.86, 0.62), vec3(1.30, 1.12, 0.80), smoothstep(0.25, 0.75, n));
	return c * mix(vec3(1.0), vec3(0.78, 0.66, 0.60), wald);
}

void fragment() {
	float e = 1.0 / RT;
	vec4 d = texture(hmap, vec3(tuv, layer));
	float l = texture(hmap, vec3(tuv - vec2(e, 0), layer)).r, r = texture(hmap, vec3(tuv + vec2(e, 0), layer)).r;
	float u = texture(hmap, vec3(tuv - vec2(0, e), layer)).r, o = texture(hmap, vec3(tuv + vec2(0, e), layer)).r;
	vec3 n = vec3(l - r, 2.0 * ZELLE, u - o);
	float cavity = clamp(((l + r + u + o) * 0.25 - d.r) * 0.125 / ZELLE, -0.06, 0.06);
#ifdef NAH
	float la = lump_amp(d, distance(wp, CAMERA_POSITION_WORLD));
	if (la > 0.005) {
		float m = lump(wp.xz), mx = lump(wp.xz + vec2(0.09, 0.0)), mz = lump(wp.xz + vec2(0.0, 0.09));
		n.xz -= vec2(mx - m, mz - m) * la * (0.25 / 0.09); cavity += clamp((0.45 - m) * la * 0.8, -0.05, 0.05);
	}
#endif
	n = normalize(n);
	vec4 ns = texture(noise_tex, wp.xz * 0.13);
	vec2 kuv = ((wp.xz + 128.0 + (ns.rg - 0.5) * 0.7) * 2.0 + 0.5) / 513.0;
	vec4 a = texture(art, kuv); vec2 tief = texture(schicht, kuv).rg;
	float dug = d.b;
	float loose_w = smoothstep(0.012, 0.07, d.g + (ns.g - 0.5) * 0.05);
	float bare = smoothstep(0.015, 0.05, max(dug, d.g) + (ns.b - 0.5) * 0.03);
	float worn = smoothstep(0.35, 0.7, d.a + (ns.r - 0.5) * 0.5); // Fahrspuren nutzen das Gras ab
	float beton = a.g * (1.0 - bare), fels = a.b;

	// Schichten des gewachsenen Bodens, an der Grenze leicht gewellt
	float w = (texture(noise_tex, wp.xz * 0.05 + wp.y * 0.03).r - 0.5) * 0.16;
	vec3 sc = mix(c_top, c_lehm, smoothstep(-0.05, 0.05, dug + w - 0.28));
	sc = mix(sc, c_kies, smoothstep(-0.05, 0.05, dug + w - tief.x));
	float grund = smoothstep(-0.06, -0.015, dug - tief.y);
	sc = mix(sc, c_fels, grund);
	vec3 lc = texture(cmap, vec3(tuv, layer)).rgb;
	vec3 earth = mix(texture(karte, kuv).rgb, mix(sc, lc, loose_w), bare);

	// Struktur von oben, an Böschungen und Felswänden von der Seite
	float side = smoothstep(0.28, 0.55, 1.0 - n.y);
	float sw = mix(1.0 - fels, loose_w, bare); // Anteil körnig gegen fest
	vec2 uvt = wp.xz * 0.52;
	bool xs = abs(n.x) > abs(n.z);
	vec2 uvs = (xs ? wp.zy : wp.xy) * 0.52;
	vec2 dx = dFdx(uvt), dy = dFdy(uvt);
	vec3 wx = dFdx(wp) * 0.52, wy = dFdy(wp) * 0.52;
	vec2 sx = xs ? wx.zy : wx.xy, sy = xs ? wy.zy : wy.xy;
#ifdef NAH
	vec4 s = vec4(0.5), c = vec4(0.5);
	if (sw > 0.01) s = side < 0.99 ? textureGrad(soil_tex, uvt, dx, dy) : s;
	if (sw > 0.01 && side > 0.01) s = mix(s, textureGrad(soil_tex, uvs, sx, sy), side);
	if (sw < 0.99) c = side < 0.99 ? textureGrad(cut_tex, uvt * 0.8, dx * 0.8, dy * 0.8) : c;
	if (sw < 0.99 && side > 0.01) c = mix(c, textureGrad(cut_tex, uvs * 0.8, sx * 0.8, sy * 0.8), side);
	vec4 t = mix(c, s, sw);
#else
	float k = fels > 0.5 ? 0.34 : 1.0; // Felswände haben aus der Ferne grobe Kanten
	bool von_oben = side < 0.5; vec2 q = (von_oben ? uvt : uvs) * k, qx = (von_oben ? dx : sx) * k, qy = (von_oben ? dy : sy) * k;
	vec4 t = sw > 0.5 ? textureGrad(soil_tex, q, qx, qy) : textureGrad(cut_tex, q, qx, qy);
#endif
	earth *= mix(mix(0.52, 1.5, t.a), mix(0.9, 1.1, t.a), beton) * mix(0.88, 1.12, ns.r);
	earth *= mix(1.0, 0.76, smoothstep(0.1, 2.6, dug) * (1.0 - 0.5 * loose_w)); // tiefer = feuchter
	earth = mix(vec3(dot(earth, vec3(0.3, 0.55, 0.15))), earth, 0.80); // ACES sättigt nach
	earth *= mix(0.80, 1.22, texture(noise_tex, wp.xz * 0.031 + 0.4).g);
	float comp = d.a * (1.0 - beton); // verdichtete Fahrspuren sind glatter und dunkler
	earth *= 1.0 - 0.22 * comp;
	float wiese = max(a.r, a.a) * (1.0 - max(bare, worn)), gm = 0.0;
	if (wiese > 0.01) { float gh; vec3 g = meadow(wp.xz, a.a, gh); gm = clamp(wiese * 1.8 - (1.0 - gh) * 0.8, 0.0, 1.0); earth = mix(earth, g, gm); }
	// Ufer des Teichs: nass und dunkel
	float nass = wp.x > water_rect.x && wp.z > water_rect.y && wp.x < water_rect.z && wp.z < water_rect.w ? smoothstep(water_y + 0.32, water_y + 0.05, wp.y + (ns.r - 0.5) * 0.2) : 0.0;
	ALBEDO = earth * mix(1.0, 0.55, nass);
	vec2 b = (t.rg * 2.0 - 1.0) * mix(0.75, 0.35, comp) * (1.0 - gm) * (1.0 - 0.8 * beton);
	vec3 bt = vec3(b.x, 0.0, b.y), bs = xs ? vec3(0.0, b.y, b.x) : vec3(b.x, b.y, 0.0);
	n = normalize(n + mix(bt, bs, side));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(mix(mix(0.93, 0.80, comp), 0.72, beton), 0.40, nass);
	SPECULAR = 0.25;
	AO = clamp(1.0 - cavity * 7.0, 0.45, 1.0) * mix(1.0, 0.65 + 0.7 * t.b, (1.0 - gm) * sw * 0.6);
	AO_LIGHT_AFFECT = 0.45;
}
