shader_type canvas_item;
// Steingott – Gelände Pixel für Pixel. Je Feld (8 × 8 Weltpixel) liegen Höhe, Feuchte und Geländeart in
// drei kleinen Texturen; der Shader macht daraus eine Pixelwelt: verwirbelte, natürliche Grenzen zwischen
// den Geländearten, Wassertiefe, Wellen, Glitzern und Brandung an den Küsten, Wälder aus einzelnen
// Bäumen (im Norden und Süden Nadelwald), Dünen, Fels mit Licht von oben links, Schneegipfel, Blumen auf
// den Wiesen und die Grenzen der Völker. Ein Kartenpixel ist ein Weltpixel; bei weitem Blick werden die
// Pixel größer und feine Muster blenden aus, damit nichts flimmert.

uniform sampler2D h_lin : filter_linear, repeat_disable;     // Höhe, weich
uniform sampler2D m_lin : filter_linear, repeat_disable;     // Feuchte, weich
uniform sampler2D t_near : filter_nearest, repeat_disable;   // Geländeart (0 … 10)
uniform sampler2D terr : filter_nearest, repeat_disable;     // Gebiete (grob, Volksfarbe, Alpha = besetzt)
uniform vec2 tiles = vec2(640.0, 400.0);
uniform float tpx = 8.0;
uniform float pix = 1.0;          // Weltpixel je Kartenpixel
uniform float detail = 1.0;       // 1 nah … 0 fern: feine Muster
uniform float anim_time = 0.0;
uniform float show_terr = 1.0;
uniform float sea = 0.392157;     // 100 / 255

const int DEEP = 0;
const int SEA = 1;
const int SHALLOW = 2;
const int BEACH = 3;
const int GRASS = 4;
const int STEPPE = 5;
const int DESERT = 6;
const int FOREST = 7;
const int HILLS = 8;
const int MOUNTAIN = 9;
const int SNOW = 10;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.07 + 5.1) * 0.3 + vnoise(p * 4.3 + 9.7) * 0.15;
}

float h_at(vec2 q) {
	return texture(h_lin, q / tiles).r;
}

int t_at(vec2 q) {
	ivec2 c = clamp(ivec2(floor(q)), ivec2(0), ivec2(tiles) - 1);
	return int(texelFetch(t_near, c, 0).r * 255.0 + 0.5);
}

bool wet(int t) {
	return t <= SHALLOW;
}

vec4 terr_at(vec2 q) {
	vec2 cs = tiles * 0.5;
	ivec2 c = clamp(ivec2(floor(q * 0.5)), ivec2(0), ivec2(cs) - 1);
	return texelFetch(terr, c, 0);
}

vec3 grass_col(float moist, float lat, float n) {
	vec3 dry = vec3(0.66, 0.66, 0.33);
	vec3 lush = vec3(0.36, 0.64, 0.27);
	vec3 deep = vec3(0.24, 0.52, 0.25);
	vec3 c = mix(dry, lush, smoothstep(0.30, 0.52, moist));
	c = mix(c, deep, smoothstep(0.62, 0.9, moist));
	c = mix(c, vec3(0.52, 0.60, 0.48), smoothstep(0.62, 0.86, lat));   // kühler Norden/Süden
	return c * (0.94 + n * 0.12);
}

int t_at_i(ivec2 c) {
	c = clamp(c, ivec2(0), ivec2(tiles) - 1);
	return int(texelFetch(t_near, c, 0).r * 255.0 + 0.5);
}

vec2 warp_at(vec2 pp) {
	vec2 w = vec2(vnoise(pp * 0.09), vnoise(pp * 0.09 + 17.3)) - 0.5;
	w += (vec2(vnoise(pp * 0.27 + 3.1), vnoise(pp * 0.27 + 41.7)) - 0.5) * 0.5;
	return w;
}

// Gebiet an einem Weltpixel, mit eigener Verwirbelung (weiche, unregelmäßige Grenzen)
vec4 terr_w(vec2 pp) {
	vec2 w = vec2(vnoise(pp * 0.06 + 71.0), vnoise(pp * 0.06 + 93.0)) - 0.5;
	return terr_at(pp / tpx + w * 1.5);
}

float sel(int a, int b) {
	return a == b ? 1.0 : 0.0;
}

void fragment() {
	vec2 wp = UV * tiles * tpx;
	vec2 p = (floor(wp / pix) + 0.5) * pix;
	vec2 q = p / tpx;
	float lat = abs(q.y / tiles.y - 0.5) * 2.0;
	float det = detail;
	float n1 = vnoise(p * 0.23);
	float n2 = hash(floor(p));

	// Geländeart aus den vier umliegenden Feldmitten: je Art ein weich gemischter Anteil, dazu Rauschen
	// je Art – so werden aus Feldgrenzen natürliche, geschwungene Linien.
	vec2 qw = q + warp_at(p) * 0.45;
	vec2 g = qw - 0.5;
	ivec2 i0 = ivec2(floor(g));
	vec2 f = fract(g);
	int tk[4];
	tk[0] = t_at_i(i0);
	tk[1] = t_at_i(i0 + ivec2(1, 0));
	tk[2] = t_at_i(i0 + ivec2(0, 1));
	tk[3] = t_at_i(i0 + ivec2(1, 1));
	float wk[4];
	wk[0] = (1.0 - f.x) * (1.0 - f.y);
	wk[1] = f.x * (1.0 - f.y);
	wk[2] = (1.0 - f.x) * f.y;
	wk[3] = f.x * f.y;
	float wet_share = 0.0;
	for (int k = 0; k < 4; k++) {
		if (wet(tk[k])) wet_share += wk[k];
	}
	float thr = 0.5 + (vnoise(p * 0.19 + 5.0) - 0.5) * 0.36;
	bool is_wet = wet_share > thr;
	int t = SHALLOW;
	if (!is_wet) {
		float best = -9.0;
		t = GRASS;
		for (int k = 0; k < 4; k++) {
			if (wet(tk[k])) continue;
			float share = 0.0;
			for (int m = 0; m < 4; m++) share += wk[m] * sel(tk[m], tk[k]);
			float sc = share + (vnoise(p * 0.17 + float(tk[k]) * 7.31) - 0.5) * 0.55;
			if (sc > best) {
				best = sc;
				t = tk[k];
			}
		}
	}
	float h = h_at(q + warp_at(p) * 0.25);
	float moist = texture(m_lin, qw / tiles).r;
	float shore = abs(wet_share - thr);       // 0 an der Küste, wächst ins Land bzw. Meer

	vec3 col;
	if (is_wet) {
		// --- Wasser ---
		float depth = clamp((sea - h) / 0.30, 0.0, 1.0);
		vec3 shallow = vec3(0.24, 0.60, 0.72);
		vec3 mid = vec3(0.13, 0.37, 0.63);
		vec3 abyss = vec3(0.06, 0.15, 0.37);
		col = mix(shallow, mid, smoothstep(0.0, 0.28, depth));
		col = mix(col, abyss, smoothstep(0.35, 1.0, depth));
		col *= 0.96 + n1 * 0.08;
		// Wellenlinien, die langsam wandern
		float wv = sin(p.y * 0.42 + sin(p.x * 0.07 + anim_time * 0.5) * 2.4 + anim_time * 1.1 + vnoise(p * 0.04) * 6.0);
		float gate = vnoise(p * 0.035 + vec2(anim_time * 0.04, 0.0));
		if (wv > 0.93 && gate > 0.52) {
			col = mix(col, vec3(0.62, 0.82, 0.95), 0.32 * det * smoothstep(0.05, 0.3, depth));
		}
		// Glitzern
		vec2 cell = floor(p / 6.0);
		float hc = hash(cell + 7.0);
		float ph = fract(anim_time * 0.3 + hc * 13.0);
		if (hc > 0.9 && ph < 0.1 && all(equal(floor(p), cell * 6.0 + vec2(3.0)))) {
			col = mix(col, vec3(1.0), det * (1.0 - ph * 10.0));
		}
		// Brandung: helles Flachwasser vor der Küste, wandernde Schaumlinien, Gischt am Ufer
		if (wet_share < 0.999) {
			col = mix(col, vec3(0.34, 0.70, 0.78), 0.5 * (1.0 - smoothstep(0.05, 0.42, shore)));
			float surf = sin(anim_time * 1.7 - shore * 26.0 + n1 * 2.0);
			if (surf > 0.7 && shore > 0.08 && shore < 0.36 && n2 > 0.2) {
				col = mix(col, vec3(0.90, 0.96, 1.0), 0.5 * det);
			}
			if (shore < 0.07) {
				float foam = 0.5 + 0.5 * sin(anim_time * 2.4 + p.x * 0.31 + p.y * 0.17);
				col = mix(col, vec3(0.95, 0.98, 1.0), 0.5 + 0.4 * foam * det);
			}
		}
	} else {
		// --- Land ---
		float hs = (h_at(q - vec2(0.6)) - h_at(q + vec2(0.6))) * 4.5;      // Licht von oben links
		float rough = 0.0;
		if (t >= HILLS) {
			float r1 = fbm(p * 0.16);
			float r2 = fbm((p + vec2(1.4)) * 0.16);
			rough = (r1 - r2) * (t == HILLS ? 1.3 : 2.6);
		}
		float sh = clamp(hs + rough, -0.45, 0.45);
		bool coast = wet_share > 0.001 && shore < 0.3;
		if (t == BEACH || (coast && t != MOUNTAIN && t != SNOW && t != HILLS)) {
			col = vec3(0.87, 0.80, 0.56) * (0.95 + n1 * 0.1);
			if (shore < 0.08) col = mix(col, vec3(0.66, 0.60, 0.44), 0.55);
			if (n2 > 0.97) col *= 0.88;
		} else if (t == DESERT) {
			float dune = sin(p.x * 0.17 + p.y * 0.06 + fbm(p * 0.045) * 7.0);
			col = vec3(0.89, 0.74, 0.45);
			col *= 0.93 + 0.1 * smoothstep(0.4, 0.95, dune) * det - 0.08 * smoothstep(-0.3, -0.9, dune) * det;
			col *= 0.97 + n2 * 0.05;
			col *= 1.0 + sh * 0.4;
		} else if (t == STEPPE || t == GRASS) {
			col = grass_col(t == STEPPE ? min(moist, 0.38) : max(moist, 0.48), lat, n1);
			if (det > 0.5) {
				float fl = hash(floor(p) + 31.0);
				if (fl > 0.996) {
					float k = hash(floor(p) + 5.0);
					col = k < 0.33 ? vec3(0.98, 0.95, 0.85) : (k < 0.66 ? vec3(0.98, 0.84, 0.30) : vec3(0.88, 0.36, 0.34));
				} else if (fl > 0.95) {
					col *= 1.1;
				} else if (fl < 0.05) {
					col *= 0.88;
				}
			}
			col *= 1.0 + sh * 0.6;
		} else if (t == FOREST) {
			vec3 leaf = mix(vec3(0.22, 0.50, 0.19), vec3(0.15, 0.36, 0.22), smoothstep(0.58, 0.82, lat));
			vec3 c = leaf * (0.86 + n1 * 0.14);
			if (det > 0.25) {
				vec2 tc = floor(p / 6.0);
				vec3 floor_c = leaf * 0.42;
				c = mix(c, floor_c, det * 0.85);
				// eigene Zelle und die Nachbarn: Kronen überlappen sich wie ein Blätterdach
				for (int oy = -1; oy <= 1; oy++) {
					for (int ox = -1; ox <= 1; ox++) {
						vec2 cc = tc + vec2(float(ox), float(oy));
						vec2 ctr = cc * 6.0 + 3.0 + (vec2(hash(cc), hash(cc + 3.3)) - 0.5) * 2.6;
						vec2 dv = p - ctr;
						float r = 2.4 + hash(cc + 8.1) * 1.1;
						bool conifer = lat > 0.6 && hash(cc + 2.2) > 0.25;
						float dd = conifer ? (abs(dv.x) * 1.35 + abs(dv.y + 0.6) * 0.75) : length(dv);
						if (dd < r) {
							float lit = -(dv.x + dv.y) / r;
							vec3 tone = conifer ? vec3(0.14, 0.34, 0.24) : leaf;
							c = tone * (0.9 + 0.32 * clamp(lit, -1.0, 1.0)) * (0.9 + hash(cc + 1.7) * 0.2);
							if (dd > r - 0.9 && lit < 0.0) c *= 0.72;      // dunkler Rand unten rechts
						}
					}
				}
			}
			col = c * (1.0 + sh * 0.45);
		} else if (t == HILLS) {
			col = grass_col(moist * 0.8, lat, n1) * vec3(0.93, 0.9, 0.8);
			if (n2 > 0.985 && det > 0.5) col = vec3(0.55, 0.52, 0.48);
			col *= 1.0 + sh * 1.1;
		} else if (t == MOUNTAIN) {
			float hn = clamp((h - 0.73) / 0.15, 0.0, 1.0);
			col = mix(vec3(0.50, 0.45, 0.39), vec3(0.62, 0.60, 0.59), hn);
			col *= 0.92 + n1 * 0.12;
			col *= 1.0 + sh * 1.5;
			if (h > 0.80 && sh > -0.05) col = mix(col, vec3(0.93, 0.95, 0.98), smoothstep(0.80, 0.86, h + rough * 0.05));
		} else {
			// Schnee
			col = vec3(0.92, 0.94, 0.98) * (0.97 + n1 * 0.04);
			col *= 1.0 + sh * 0.8;
			col = mix(col, vec3(0.72, 0.80, 0.92), clamp(-sh, 0.0, 0.4));
			float hc = hash(floor(p / 5.0) + 2.0);
			if (det > 0.5 && hc > 0.94 && fract(anim_time * 0.25 + hc * 9.0) < 0.06 && n2 > 0.6) col = vec3(1.0);
		}
	}

	// --- Gebiete der Völker: leichte Tönung, an der Grenze eine Linie in Volksfarbe ---
	if (show_terr > 0.5) {
		vec4 own = terr_w(p);
		if (own.a > 0.5) {
			bool edge = false;
			for (int i = 0; i < 4; i++) {
				vec2 o = vec2(float(i == 0) - float(i == 1), float(i == 2) - float(i == 3));
				vec4 nb = terr_w(p + o * pix * 1.01);
				if (nb.a < 0.5 || distance(nb.rgb, own.rgb) > 0.01) edge = true;
			}
			if (edge) {
				col = mix(col, own.rgb * 1.1 + 0.1, 0.9);
			} else {
				col = mix(col, own.rgb, is_wet ? 0.07 : 0.10);
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
