// Gelände: Schichten, Gold, Rutschen, fallende Erde, Mulden und Bunker (Überblick in basis.hpp)
#pragma once
#include "basis.hpp"

namespace gg {

constexpr int N = 2048;
constexpr float CELL = 0.125f;
constexpr float HALF = N * CELL * 0.5f; // 128 m
constexpr int GN = 513, GF = 4; // Raster der Karte (GGMap): 0,5 m, also vier Zellen
constexpr int TS = 32, TN = N / TS; // Physik-Kacheln
constexpr int RS = 64, RN = N / RS; // Render-Kacheln, 8 m
constexpr int BN = N / (RS * GF); // grobe Render-Kacheln, 32 m
constexpr int RB = 2, RT = RS + 1 + 2 * RB; // Rand für Normalen, 69 Texel
constexpr float SWELL = 1.18f; // Auflockerung beim Lösen
constexpr float GRAV = 9.81f;
constexpr float RHO = 1800.f; // lockere Erde, kg/m3 (wie GGDefs.RHO)
constexpr float A_CELL = CELL * CELL;

// Oberfläche der Karte, Reihenfolge wie GGTerrain.VK
enum Kind : uint8_t { GRAS, WALDBODEN, WEG, BANK, FELS, ABRAUM, KIES, ABRAUM_LOSE, KIES_LOSE, WASCH, SAND, SCHLAMM, BETON, FELS_HELL };

struct Layer {
	Col c; // Farbe der gelockerten Erde
	float strength; // Schneidwiderstand in Pa
	float wall; // höchste stabile Stufe pro Zelle (m)
	uint8_t art; // 0 Abraum, 1 Goldkies, 2 Fels
};

struct Grain { V3 p, v; float vol, au, size; Col c; uint8_t spin; };

// Korn gelöster Erde, gerechnet in korn.hpp
struct K {
	V3 p, pp, p0, v, v0; // Lage jetzt, vor dem Teilschritt und vor dem Takt, Tempo jetzt und vor dem Takt
	V3 l, vb, w; // Lage im Löffel, dessen Geschwindigkeit dort, Drehung
	Quat q, q0;
	float r = .06f, vol = 0, vol0 = -1, au = 0;
	float sink = 0, rest = 0, wait = .1f, age = 0; // Übergang in den Boden
	float gh = 0, gx = 0, gz = 0; V3 gn; // Boden darunter
	Col c;
	uint16_t id = 0;
	uint8_t touch = 0; // 1 = Boden, 2 = Mulde
	bool in = false, load = false, held = false, fz = false, air = true, counted = false; // in: in der Schale, load: Haufen darüber
};

// Brocken auf dem Boden: rollt aus, bleibt liegen und wird verschüttet. Nur Optik, das Volumen steckt im Höhenfeld
struct Clod { V3 p, v; float r; Quat q; Col c; uint16_t id; bool rest; float sink; float lift = 1e9f; };

struct Box { V3 c, e; M3 rot; int owner = -1; };

// Mulde eines Kippers: kleines eigenes Höhenfeld. Offenes Ende bei z = tail * l / 2
struct Bed {
	static constexpr int MX = 22, MZ = 30;
	int owner = -1, nx = 14, nz = 28, tail = 1;
	V3 pos; M3 rot;
	float w = 2.3f, l = 5.0f, wall = 1.25f, tail_wall = .7f, tilt = 0, piece = .004f;
	float h[MX * MZ] = {}, out[MX] = {};
	Col col;
	float volume = 0, au = 0, dumped = 0;
	V3 com, vel; // Schwerpunkt der Ladung in der Mulde, Tempo des Fahrzeugs
	int busy = 0; bool dirty = true;
	float area() const { return (w / nx) * (l / nz); }
	bool over(const V3 &q) const { return std::fabs(q.x) < w * .5f && std::fabs(q.z) < l * .5f && q.y > -.4f && q.y < wall + 2.6f; }
	float height(const V3 &q) const {
		float gx = clampf((q.x / w + .5f) * nx - .5f, 0, nx - 1.01f), gz = clampf((q.z / l + .5f) * nz - .5f, 0, nz - 1.01f); int a = (int)gx, b = (int)gz; float u = gx - a, v = gz - b; const float *k = &h[b * nx + a];
		return lerpf(lerpf(k[0], k[1], u), lerpf(k[nx], k[nx + 1], u), v);
	}
	void add(const V3 &q, float vol, float g, const Col &c) {
		if (vol <= 0) return;
		int a = std::clamp((int)((q.x / w + .5f) * nx), 0, nx - 1), b = std::clamp((int)((q.z / l + .5f) * nz), 0, nz - 1);
		h[b * nx + a] += vol / area(); float t = vol / (volume + vol);
		col = { lerpf(col.r, c.r, t), lerpf(col.g, c.g, t), lerpf(col.b, c.b, t) }; volume += vol; au += g; busy = 60; dirty = true;
	}
	void clear() { std::memset(h, 0, sizeof h); std::memset(out, 0, sizeof out); volume = au = 0; com = {}; busy = 0; dirty = true; }
};

// Trichter der Waschanlage: Was hineinfällt, sammelt sich hier, bis das Spiel es abholt
struct Bin { float x0 = 0, z0 = 0, x1 = 0, z1 = 0, rim = 0, room = 0; bool on = false; float vol = 0, au = 0; Col col;
	bool over(const V3 &p) const { return on && room > 0 && p.y < rim && p.y > -2 && p.x > x0 && p.x < x1 && p.z > z0 && p.z < z1; }
	void add(float v, float g, const Col &c) { if (v <= 0) return; float t = v / (vol + v); col = { lerpf(col.r, c.r, t), lerpf(col.g, c.g, t), lerpf(col.b, c.b, t) }; vol += v; au += g; room -= v; }
};

class Soil {
public:
	std::vector<float> solid, loose, orig, gold; // gold: Gramm in der lockeren Schicht der Zelle
	std::vector<uint16_t> dpay, dbase; // Tiefe von Goldkies und Fels unter orig, in mm
	std::vector<uint8_t> rgba; // lockere Farbe + Verdichtung
	std::vector<uint8_t> active; // TN*TN Restlaufzeit
	std::vector<uint8_t> dirty, coarse; // RN*RN fein, BN*BN grob
	std::vector<uint8_t> touched; // TN*TN: weicht von der frischen Karte ab, kommt in den Spielstand
	std::vector<int> under; // Zelle unter einer Kette: Zielzelle daneben, sonst -1. Dorthin rutscht und fällt keine Erde
	std::vector<Grain> grains;
	std::vector<Clod> clods;
	static constexpr int CLODS = 1400, GRAINS = 1500;
	std::vector<Bed> beds; std::vector<Bin> bins; std::vector<Box> boxes;
	// Karte
	std::vector<float> g_grade; std::vector<uint8_t> g_claim, g_kind;
	bool owned[16] = {}; float claim_k[16] = {};
	Rng rng;
	uint32_t frame = 0;
	int stat_active = 0;
	float landed = 0; // zuletzt gelandete Erde (m3), für den Klang

	static constexpr Col C_TOP{ .335f, .250f, .170f }, C_LEHM{ .455f, .345f, .235f }, C_KIES{ .690f, .525f, .270f }, C_FELS{ .43f, .42f, .405f }, C_WASCH{ .640f, .620f, .580f };

	Soil() {
		for (auto *v : { &solid, &loose, &orig, &gold }) v->assign(N * N, 0);
		dpay.assign(N * N, 0); dbase.assign(N * N, 0); rgba.assign(N * N * 4, 0); under.assign(N * N, -1);
		active.assign(TN * TN, 0); touched.assign(TN * TN, 0); dirty.assign(RN * RN, 1); coarse.assign(BN * BN, 1);
		g_grade.assign(GN * GN, 0); g_claim.assign(GN * GN, 0); g_kind.assign(GN * GN, BANK);
		grains.reserve(GRAINS); clods.reserve(CLODS); owned[0] = owned[1] = true;
	}
	static int id(int i, int j) { return j * N + i; }
	static int cx(float w) { return (int)std::floor((w + HALF) / CELL); }
	static int near_cell(float x, float z) { return id(std::clamp((int)std::lround((x + HALF) / CELL), 1, N - 2), std::clamp((int)std::lround((z + HALF) / CELL), 1, N - 2)); }
	float H(int k) const { return solid[k] + loose[k]; }
	float pay_y(int k) const { return orig[k] - dpay[k] * .001f; }
	float base_y(int k) const { return orig[k] - dbase[k] * .001f; }
	static bool inside(int i, int j) { return i >= 1 && j >= 1 && i < N - 1 && j < N - 1; }
	static int coarse_id(int k) { int i = (k % N + GF / 2) / GF, j = (k / N + GF / 2) / GF; return j * GN + i; }
	uint8_t claim(int k) const { return g_claim[coarse_id(k)]; }
	bool allowed(int k) const { return owned[claim(k) & 15]; }

	// Zellwerte liegen auf den Gitterpunkten i*CELL - HALF
	template <class F> static float lerp4(float x, float z, F f) {
		float fx = clampf((x + HALF) / CELL, 0, N - 1.001f), fz = clampf((z + HALF) / CELL, 0, N - 1.001f); int i = (int)fx, j = (int)fz, k = id(i, j); float u = fx - i, v = fz - j;
		return (f(k) * (1 - u) + f(k + 1) * u) * (1 - v) + (f(k + N) * (1 - u) + f(k + N + 1) * u) * v;
	}
	float height(float x, float z) const { return lerp4(x, z, [&](int k) { return H(k); }); }
	V3 normal(float x, float z, float e = 0.25f) const {
		return norm(V3{ height(x - e, z) - height(x + e, z), 2 * e, height(x, z - e) - height(x, z + e) });
	}
	// Schicht des gewachsenen Bodens in Höhe y
	Layer layer_at(int k, float y) const {
		if (y <= base_y(k) + .002f) return { C_FELS, 4e6f, 99.f, 2 };
		if (y <= pay_y(k)) return { C_KIES, claim_k[claim(k) & 15], .50f, 1 };
		float d = orig[k] - y; if (d < .28f) return { C_TOP, 42000, .45f, 0 };
		return { C_LEHM, 62000, .60f, 0 };
	}
	// Gold (g) im Goldkies der Zelle zwischen lo und hi, zum Fels hin reicher. Der Gehalt in GGDefs gilt je m3 lockerer Erde
	float pay_gold(int k, float lo, float hi) const {
		const float b = base_y(k), th = pay_y(k) - b; if (th < .002f) return 0;
		float t0 = clampf((lo - b) / th, 0, 1), t1 = clampf((hi - b) / th, 0, 1); if (t1 <= t0) return 0;
		return g_grade[coarse_id(k)] * SWELL * (1.5f * (t1 - t0) - .5f * (t1 * t1 - t0 * t0)) * th * A_CELL;
	}
	// Art einer Menge nach ihrer Farbe: 0 Abraum, 1 Goldkies, 2 Waschberge
	static int art_of(const Col &c) {
		const Col ref[4] = { C_LEHM, C_KIES, C_WASCH, C_TOP }; float best = 1e9f; int n = 0;
		for (int i = 0; i < 4; i++) { float a = c.r - ref[i].r, b = c.g - ref[i].g, d = c.b - ref[i].b, q = a * a + b * b + d * d; if (q < best) best = q, n = i; }
		return n == 3 ? 0 : n;
	}
	Col color(int k) const { return { rgba[k * 4] / 255.f, rgba[k * 4 + 1] / 255.f, rgba[k * 4 + 2] / 255.f }; }

	void wake(int i, int j) {
		int ti = i / TS, tj = j / TS;
		active[tj * TN + ti] = 24;
		int li = i % TS, lj = j % TS;
		if (li < 2 && ti > 0) active[tj * TN + ti - 1] = 24;
		if (li > TS - 3 && ti < TN - 1) active[tj * TN + ti + 1] = 24;
		if (lj < 2 && tj > 0) active[(tj - 1) * TN + ti] = 24;
		if (lj > TS - 3 && tj < TN - 1) active[(tj + 1) * TN + ti] = 24;
	}
	void mark(int i, int j) {
		touched[(j / TS) * TN + i / TS] = 1; coarse[(j / (RS * GF)) * BN + i / (RS * GF)] = 1;
		int ti = i / RS, tj = j / RS, li = i % RS, lj = j % RS;
		dirty[tj * RN + ti] = 1;
		bool l = li <= RB && ti > 0, r = li >= RS - RB && ti < RN - 1, u = lj <= RB && tj > 0, d = lj >= RS - RB && tj < RN - 1;
		if (l) dirty[tj * RN + ti - 1] = 1;
		if (r) dirty[tj * RN + ti + 1] = 1;
		if (u) dirty[(tj - 1) * RN + ti] = 1;
		if (d) dirty[(tj + 1) * RN + ti] = 1;
		if (l && u) dirty[(tj - 1) * RN + ti - 1] = 1;
		if (r && u) dirty[(tj - 1) * RN + ti + 1] = 1;
		if (l && d) dirty[(tj + 1) * RN + ti - 1] = 1;
		if (r && d) dirty[(tj + 1) * RN + ti + 1] = 1;
	}
	void mix_color(int k, const Col &c, float add) {
		float t = clampf(add / (loose[k] + add + 1e-5f) * 1.3f, 0, 1); uint8_t *q = &rgba[k * 4];
		q[0] = (uint8_t)(q[0] + (c.r * 255 - q[0]) * t + 0.5f); q[1] = (uint8_t)(q[1] + (c.g * 255 - q[1]) * t + 0.5f); q[2] = (uint8_t)(q[2] + (c.b * 255 - q[2]) * t + 0.5f);
	}
	// Lockere Erde der Höhe m samt ihrem Gold von einer Zelle in eine andere
	void shift(int from, int to, float m) {
		if (m <= 0) return;
		float g = gold[from] * std::min(1.f, m / loose[from]); mix_color(to, color(from), m); loose[from] -= m; gold[from] = std::max(0.f, gold[from] - g); loose[to] += m; gold[to] += g;
		if (loose[from] < 1e-6f) { loose[to] += loose[from]; gold[to] += gold[from]; loose[from] = gold[from] = 0; }
	}
	// Lockert e Meter gewachsenen Boden der Zelle k, er bleibt als lockere Erde in Zelle to. Fels bleibt stehen
	float loosen(int k, int to, float e, const Layer &L) {
		e = std::min(e, solid[k] - base_y(k)); if (e <= 0) return 0;
		float g = pay_gold(k, solid[k] - e, solid[k]); solid[k] -= e; mix_color(to, L.c, e * SWELL); loose[to] += e * SWELL; gold[to] += g; return e;
	}
	// vol in m3 mit au Gramm Gold auf eine Zelle legen
	void deposit(int i, int j, float vol, const Col &c, float au) {
		i = std::clamp(i, 1, N - 2); j = std::clamp(j, 1, N - 2);
		int k = id(i, j); if (under[k] >= 0) { k = under[k]; i = k % N; j = k / N; }
		float dh = vol / A_CELL;
		mix_color(k, c, dh);
		loose[k] += dh; gold[k] += au; rgba[k * 4 + 3] = (uint8_t)(rgba[k * 4 + 3] * 0.6f);
		wake(i, j); mark(i, j);
	}
	// Wie viel Höhe eine Zelle pro Schritt aufnehmen darf, ohne aus ihrer Umgebung herauszuragen
	float heap_room(int i, int j, float most = .02f) const {
		constexpr int R = 3; // Böschung über 3 Zellen: höchstens knapp über dem Schüttwinkel
		if (i < R || j < R || i >= N - R || j >= N - R) return 0;
		int k = id(i, j); if (under[k] >= 0) return 0; // unter der Kette ist kein Platz
		float mean = (H(k - 1) + H(k + 1) + H(k - N) + H(k + N)) * .25f;
		float low = std::min({ H(k - R), H(k + R), H(k - R * N), H(k + R * N) });
		return clampf(std::min(mean + .06f, low + .78f * R * CELL) - H(k), 0, most);
	}
	void splat(float x, float z, float vol, const Col &c, float au) {
		float fx = (x + HALF) / CELL, fz = (z + HALF) / CELL;
		int i = (int)std::floor(fx), j = (int)std::floor(fz); float u = fx - i, v = fz - j;
		const float w[4] = { (1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v };
		for (int n = 0; n < 4; n++) if (w[n] > 0) deposit(i + (n & 1), j + (n >> 1), vol * w[n], c, au * w[n]);
	}

	// ---------------------------------------------------------- Rutschen
	void step_slide() {
		frame++;
		stat_active = 0;
		const float dist[4] = { 1.f, 1.f, 1.41421f, 1.41421f };
		const int off[4] = { 1, N, N + 1, N - 1 };
		const float rep = 0.70f * CELL; // Schüttwinkel ca. 35 Grad
		// Erde haftet: Sie rutscht erst deutlich über dem Schüttwinkel los und bleibt dann stehen, statt wie Teig nachzukriechen
		constexpr float STICK = 1.07f;
		for (int t = 0; t < TN * TN; t++) {
			if (!active[t]) continue;
			active[t]--; stat_active++;
			int i0 = std::max(1, (t % TN) * TS), j0 = std::max(1, (t / TN) * TS);
			int i1 = std::min(N - 2, (t % TN) * TS + TS), j1 = std::min(N - 2, (t / TN) * TS + TS);
			bool fw = frame & 1;
			float maxmove = 0; bool any = false, edge = false;
			for (int jj = j0; jj < j1; jj++) {
				int j = fw ? jj : j1 - 1 - (jj - j0);
				for (int ii = i0; ii < i1; ii++) {
					int i = (frame & 2) ? ii : i1 - 1 - (ii - i0);
					int k = id(i, j);
					for (int n = 0; n < 4; n++) {
						int q = k + off[n];
						float d = H(k) - H(q); int hi = k, lo = q;
						if (d < 0) { d = -d; hi = q; lo = k; }
						float thr = rep * dist[n];
						if (d <= thr) continue;
						if (under[lo] >= 0 && under[hi] < 0) continue; // die Kette hält die Erde auf
						float lh = loose[hi];
						if (lh > 0.0008f) {
							// verdichtete Erde (Fahrspur) hält steiler
							float t2 = thr * (1.f + rgba[hi * 4 + 3] * (0.9f / 255.f));
							if (d > t2 * STICK) {
								float m = std::min(lh, (d - t2) * 0.24f);
								if (m > 0.0008f) {
									shift(hi, lo, m);
									if (m > maxmove) maxmove = m;
									if (m > 0.002f) rgba[lo * 4 + 3] = (uint8_t)(rgba[lo * 4 + 3] * 0.9f);
									any = true;
									if (ii - i0 < 2 || i1 - ii < 3 || jj - j0 < 2 || j1 - jj < 3) edge = true;
								}
							}
						} else if (d > .33f * dist[n] && dbase[hi]) { // so niedrig hält jede Wand
							const Layer L = layer_at(hi, solid[hi] - .02f);
							float w = L.wall * dist[n], ds = solid[hi] - H(lo);
							if (ds > w) { // Wand bricht nach: fest -> locker
								float e = loosen(hi, lo, std::min(0.10f, (ds - w) * 0.10f + 0.002f), L); if (e <= 0) continue;
								maxmove = std::max(maxmove, e * SWELL); any = true; edge = true;
								if (e > 0.03f && (rng.next() & 15) == 0) crumble(hi, L.c);
							}
						}
					}
				}
			}
			if (any) {
				int ti = t % TN, tj = t / TN;
				if (maxmove > 0.0016f) active[t] = std::max<uint8_t>(active[t], 10);
				if (edge && maxmove > 0.0012f) {
					for (int b = -1; b <= 1; b++) for (int a = -1; a <= 1; a++) {
						int x = ti + a, y = tj + b;
						if (x >= 0 && y >= 0 && x < TN && y < TN) active[y * TN + x] = std::max<uint8_t>(active[y * TN + x], 6);
					}
				}
				mark(i0, j0); mark(i1, j0); mark(i0, j1); mark(i1, j1); mark(i0 - 1, j1);
			}
		}
	}
	void crumble(int k, const Col &c) { // rein optisches Krümel ohne Volumen
		if ((int)grains.size() >= GRAINS) return;
		grains.push_back({ { (k % N) * CELL - HALF, H(k) + 0.05f, (k / N) * CELL - HALF }, { rng.r(-.4f, .4f), rng.r(0, .5f), rng.r(-.4f, .4f) }, 0.f, 0.f, rng.r(0.04f, 0.11f), c, (uint8_t)rng.next() });
	}

	// ---------------------------------------------------------- Fallende Erde
	void spawn(const V3 &p, const V3 &v, float vol, const Col &c, float size, float au) {
		if ((int)grains.size() >= GRAINS) { land(p, vol, c, au); return; }
		float s = rng.r(0.86f, 1.12f); grains.push_back({ p, v, vol, au, size, { c.r * s, c.g * s, c.b * s }, (uint8_t)rng.next() });
	}
	void land(const V3 &p, float vol, const Col &c, float au) { // sofort ablegen: Trichter, Mulde oder Boden
		landed += vol;
		for (Bin &b : bins) if (b.over(p)) { b.add(vol, au, c); return; }
		for (Bed &b : beds) if (b.owner >= 0) { V3 l = b.rot.tmul(p - b.pos); if (b.over(l) && l.y > -.3f) { b.add(l, vol, au, c); return; } }
		splat(p.x, p.z, vol, c, au);
	}
	void add_clod(const V3 &p, const V3 &v, float r, const Col &c) {
		if ((int)clods.size() > CLODS - 300) for (int n = 0; n < 2; n++) clods[rng.next() % (CLODS - 300)].sink += 1e-4f; // Platz schaffen: zwei sinken weg
		if ((int)clods.size() >= CLODS) return;
		V3 a{ rng.r(-3, 3), rng.r(-3, 3), rng.r(-3, 3) }; clods.push_back({ p, v, r, Quat::axis(a), c, (uint16_t)rng.next(), false, 0 });
	}
	void leave_clod(const K &k) { // Korn ist in den Boden übergegangen, oben schaut es noch heraus
		if ((int)clods.size() >= CLODS) return;
		add_clod(k.p, {}, k.r, k.c); Clod &c = clods.back(); c.q = k.q; c.id = k.id; c.rest = true;
	}
	bool clods_moving = false;
	void step_clods(float dt) {
		clods_moving = false;
		for (size_t n = 0; n < clods.size();) {
			Clod &c = clods[n]; bool dead = false;
			if (c.rest) {
				if (c.sink > 0) c.sink += c.r * dt * .5f, clods_moving = true;
				float h = height(c.p.x, c.p.z) - c.r * .25f - c.sink; int k = near_cell(c.p.x, c.p.z);
				if (h > c.p.y + .30f || under[k] >= 0 || c.sink > c.r * 1.5f) dead = true; // verschüttet, überrollt oder versunken
				else if (h < c.p.y - .06f) c.rest = false, c.lift = 1e9f;
				else { if (c.lift < h) c.p.y += h - c.lift; c.lift = h; float d = (h - c.p.y) * .08f; c.p.y += d; clods_moving |= std::fabs(d) > 2e-5f; } // wächst der Haufen, steigt der Brocken mit
			} else {
				clods_moving = true;
				c.v.y -= GRAV * dt; c.p += c.v * dt; float h = height(c.p.x, c.p.z) - c.r * .25f;
				for (const Bin &b : bins) if (b.on && c.p.y < b.rim && c.p.x > b.x0 && c.p.x < b.x1 && c.p.z > b.z0 && c.p.z < b.z1) dead = true;
				if (c.p.y <= h) {
					if (h - c.p.y > .5f) dead = true;
					V3 q = normal(c.p.x, c.p.z, .15f); float vn = dot(c.v, q); c.p.y = h;
					if (vn < 0) c.v = c.v - q * (vn * (vn < -1.2f ? 1.18f : 1.f)); // schwerer Boden schluckt den Aufprall
					float sp = len(c.v), brake = (.88f * GRAV * q.y + 1.2f * sp) * dt; c.v = c.v * (sp > brake ? 1 - brake / sp : 0.f);
					c.q = Quat::axis(cross(q, c.v) * (dt / std::max(c.r, .02f))) * c.q;
					if (sp < .12f && q.y > .72f) { c.rest = true; c.v = {}; }
				}
			}
			if (dead) clods_moving = true;
			if (dead || std::fabs(c.p.x) > HALF - 1 || std::fabs(c.p.z) > HALF - 1 || c.p.y < -80) { c = clods.back(); clods.pop_back(); }
			else n++;
		}
	}
	void step_grains(float dt) {
		step_clods(dt);
		for (size_t n = 0; n < grains.size();) {
			Grain &g = grains[n];
			g.v.y -= GRAV * dt; g.p += g.v * dt;
			bool dead = false;
			for (Bin &b : bins) if (b.over(g.p)) { b.add(g.vol, g.au, g.c); landed += g.vol; dead = true; break; }
			if (!dead) for (Bed &b : beds) if (b.owner >= 0) {
				V3 q = g.p - b.pos; if (dot(q, q) > 40.f) continue;
				V3 l = b.rot.tmul(q); if (b.over(l) && l.y > -.3f && l.y <= b.height(l)) { b.add(l, g.vol, g.au, g.c); landed += g.vol; dead = true; break; }
			}
			if (!dead && (g.p.y <= height(g.p.x, g.p.z) || g.p.y < -80)) {
				if (g.vol > 0) splat(g.p.x, g.p.z, g.vol, g.c, g.au), landed += g.vol;
				if (g.size > .05f && rng.f() < .45f && std::fabs(g.p.x) < HALF - 1 && std::fabs(g.p.z) < HALF - 1) { // größere Brocken kullern noch ein Stück
					V3 p = g.p, v = g.v * .35f; p.y = height(p.x, p.z) + .02f; v.x += rng.r(-.5f, .5f); v.z += rng.r(-.5f, .5f); v.y = 0; float q = rng.f(); add_clod(p, v, std::min(g.size, .22f) * lerpf(.2f, .55f, q * q), g.c);
				}
				dead = true;
			}
			if (dead) { g = grains.back(); grains.pop_back(); }
			else n++;
		}
	}
	// Mulde: Haufen rutscht nach, quillt über den Rand und läuft beim Kippen am offenen Ende aus
	void step_bed(Bed &b, float dt) {
		const float slope = b.tilt - .36f; // ab etwa 21 Grad rutscht Kies auf Stahl
		if (slope > 0 && b.volume > 0) b.busy = 30;
		if (!b.busy) return;
		b.busy--; b.dirty = true;
		const int nx = b.nx, nz = b.nz; const float cw = b.w / nx, cl = b.l / nz, area = cw * cl, gpv = b.au / std::max(b.volume, 1e-6f);
		auto leave = [&](const V3 &l, const V3 &v, float m) { float g = std::min(b.au, m * gpv); spawn(b.pos + b.rot.mul(l), b.vel + b.rot.mul(v), m, b.col, 2.2f * std::cbrt(m * .148f), g); b.volume -= m; b.au -= g; };
		float most = 0;
		for (int it = 0; it < 2; it++) for (int j = 0; j < nz; j++) for (int i = 0; i < nx; i++) {
			float &h = b.h[j * nx + i];
			auto pair = [&](float &o, float d) { float e = h - o, thr = d * .62f, m = e > thr ? (e - thr) * .25f : (-e > thr ? (e + thr) * .25f : 0.f); h -= m; o += m; most = std::max(most, std::fabs(m)); };
			if (i + 1 < nx) pair(b.h[j * nx + i + 1], cw);
			if (j + 1 < nz) pair(b.h[(j + 1) * nx + i], cl);
			const bool tail = j == (b.tail > 0 ? nz - 1 : 0), edge = i == 0 || j == 0 || i == nx - 1 || j == nz - 1; const float lim = tail ? b.tail_wall : b.wall;
			if (edge && h > lim + .01f && slope <= 0) {
				float m = (h - lim) * .5f; h -= m; V3 l{ (i + .5f) * cw - b.w * .5f, lim + .05f, (j + .5f) * cl - b.l * .5f }, v;
				if (tail || j == 0 || j == nz - 1) { float s = j == 0 ? -1.f : 1.f; l.z += s * (cl * .5f + .2f); v.z = s * .6f; } else { float s = i == 0 ? -1.f : 1.f; l.x += s * (cw * .5f + .2f); v.x = s * .6f; }
				leave(l, v, m * area); most = 1;
			}
		}
		if (slope > 0) {
			const float f = clampf(slope * 4.f * dt, 0, .6f);
			for (int r = 0; r < nz; r++) for (int i = 0; i < nx; i++) {
				const int j = b.tail > 0 ? nz - 1 - r : r; float &h = b.h[j * nx + i], m = std::min(h, std::max(h * f, .40f * dt)); h -= m;
				if (r) b.h[(j + b.tail) * nx + i] += m; else b.out[i] += m * area;
			}
			for (int i = 0; i < nx; i++) while (b.out[i] > b.piece || (b.out[i] > 0 && b.volume < b.piece * nx * 1.2f)) {
				float m = std::min(b.out[i], b.piece * rng.r(.7f, 1.3f)); b.out[i] -= m; b.dumped += m;
				leave({ (i + rng.r(.1f, .9f)) * cw - b.w * .5f, .08f + rng.r(0, .12f), b.tail * (b.l * .5f + .15f) }, { rng.r(-.2f, .2f), 0, b.tail * rng.r(1.0f, 1.9f) }, m);
			}
		}
		if (b.volume < 1e-4f) { b.clear(); return; }
		if (most > .0006f) b.busy = std::max(b.busy, 10);
		V3 s; float t = 0; for (int j = 0; j < nz; j++) for (int i = 0; i < nx; i++) { float h = b.h[j * nx + i]; s += V3{ (i + .5f) * cw - b.w * .5f, h * .5f, (j + .5f) * cl - b.l * .5f } * h; t += h; }
		if (t > 1e-5f) b.com = s * (1.f / t);
	}

	// ---------------------------------------------------------- Karte
	static float hash2(int x, int y) {
		uint32_t h = (uint32_t)x * 374761393u + (uint32_t)y * 668265263u; h = (h ^ (h >> 13)) * 1274126177u;
		return ((h ^ (h >> 16)) & 0xffffff) / 16777215.f;
	}
	static float vnoise(float x, float y) {
		int i = (int)std::floor(x), j = (int)std::floor(y); float u = x - i, v = y - j;
		u = u * u * u * (u * (u * 6 - 15) + 10); v = v * v * v * (v * (v * 6 - 15) + 10);
		return lerpf(lerpf(hash2(i, j), hash2(i + 1, j), u), lerpf(hash2(i, j + 1), hash2(i + 1, j + 1), u), v) * 2 - 1;
	}
	std::vector<float> g_nat, g_pay, g_base;
	// Karte im Raster 0,5 m übernehmen und auf die feinen Zellen bringen
	void set_map(const float *nat, const float *pay, const float *base, const float *grade, const uint8_t *cl, const uint8_t *kind) {
		const int n = GN * GN; g_nat.assign(nat, nat + n); g_pay.assign(pay, pay + n); g_base.assign(base, base + n); g_grade.assign(grade, grade + n); g_claim.assign(cl, cl + n); g_kind.assign(kind, kind + n); reset();
	}
	void reset() {
		auto cat = [](const float *p, float t) { return p[1] + .5f * t * (p[2] - p[0] + t * (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3] + t * (3 * (p[1] - p[2]) + p[3] - p[0]))); };
		for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
			const int k = id(i, j), gi = i / GF, gj = j / GF, c = gj * GN + gi; const float u = (i % GF) / (float)GF, v = (j % GF) / (float)GF, x = i * CELL - HALF, z = j * CELL - HALF;
			const float w[4] = { (1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v }; const int q[4] = { c, c + 1, c + GN, c + GN + 1 };
			float hard = 0, rock = 0, soft = 0, lo = 1e9f, hi = -1e9f, lin = 0, dp = 0, db = 0;
			for (int n = 0; n < 4; n++) {
				const int m = q[n]; lin += g_nat[m] * w[n]; lo = std::min(lo, g_nat[m]); hi = std::max(hi, g_nat[m]); dp += (g_nat[m] - g_pay[m]) * w[n]; db += (g_nat[m] - g_base[m]) * w[n];
				(g_kind[m] == BETON || g_kind[m] == WEG ? hard : (g_kind[m] == FELS ? rock : soft)) += w[n];
			}
			float h = lin;
			if (hard <= 0) { // weich gerundet, aber nie über die Nachbarn hinaus. Beton und Wege bleiben gerade
				float row[4]; for (int b = -1; b < 3; b++) { float p[4]; for (int a = -1; a < 3; a++) p[a + 1] = g_nat[std::clamp(gj + b, 0, GN - 1) * GN + std::clamp(gi + a, 0, GN - 1)]; row[b + 1] = cat(p, u); }
				h = clampf(cat(row, v), lo - .05f, hi + .05f);
			}
			h += soft * (vnoise(x * 1.7f, z * 1.7f) * .018f + vnoise(x * .55f, z * .55f) * .03f) + rock * (vnoise(x * .9f, z * .9f) * .16f + vnoise(x * 2.7f, z * 2.7f) * .07f);
			solid[k] = orig[k] = h; loose[k] = gold[k] = 0; if (hard > .99f && db < .001f) db = 0;
			dpay[k] = (uint16_t)clampf(dp * 1000 + .5f, 0, 65000); dbase[k] = (uint16_t)clampf(db * 1000 + .5f, 0, 65000);
			rgba[k * 4] = 110; rgba[k * 4 + 1] = 84; rgba[k * 4 + 2] = 58; rgba[k * 4 + 3] = (uint8_t)(hard * 180);
		}
		std::fill(active.begin(), active.end(), 0); std::fill(touched.begin(), touched.end(), 0); std::fill(under.begin(), under.end(), -1); redraw(); grains.clear(); clods.clear();
	}
	void redraw() { std::fill(dirty.begin(), dirty.end(), 1); std::fill(coarse.begin(), coarse.end(), 1); }
	template <class F> void cells(float x0, float z0, float x1, float z1, F f) const {
		for (int j = std::max(1, cx(std::min(z0, z1)) + 1); j <= std::min(N - 2, cx(std::max(z0, z1))); j++)
			for (int i = std::max(1, cx(std::min(x0, x1)) + 1); i <= std::min(N - 2, cx(std::max(x0, x1))); i++) f(i, j, i * CELL - HALF, j * CELL - HALF);
	}
	// Sichtbare Art der Oberfläche (Reibung der Räder)
	uint8_t kind_at(float x, float z) const {
		int k = near_cell(x, z); if (loose[k] > .04f) { int a = art_of(color(k)); return a == 1 ? KIES_LOSE : (a == 2 ? WASCH : ABRAUM_LOSE); }
		if (solid[k] < orig[k] - .03f) return solid[k] <= base_y(k) + .02f ? FELS_HELL : (solid[k] <= pay_y(k) ? KIES : ABRAUM);
		return g_kind[coarse_id(k)];
	}
	// Tragende Höhe: Frisch geschüttete Erde gibt nach, verdichtete trägt. sink = so tief sinkt man höchstens ein
	float bearing(float x, float z, float sink) const { return lerp4(x, z, [&](int k) { return H(k) - std::min(loose[k] * .6f, sink) * (1 - rgba[k * 4 + 3] / 255.f); }); }
	// Rad oder Kette rollt darüber: Die Erde setzt sich, der Rest weicht zur Seite
	void press(const V3 &p, float q, float amt) {
		int i = (int)std::floor((p.x + HALF) / CELL + rng.f()), j = (int)std::floor((p.z + HALF) / CELL + rng.f()); if (!inside(i, j)) return;
		int k = id(i, j); uint8_t &c = rgba[k * 4 + 3]; if (c >= 250) return;
		float a = clampf(amt * 9.f * q, 0, 1); int add = (int)(a * (255 - c) + rng.f()); if (add <= 0) return;
		c = (uint8_t)std::min(255, c + add);
		float sink = std::min(loose[k] * .10f, .03f) * a;
		if (sink > 1e-5f) { int o = rng.next() & 3, q2 = under[k] >= 0 ? under[k] : k + (o == 0 ? 3 : o == 1 ? -3 : o == 2 ? 3 * N : -3 * N); if (q2 > 0 && q2 < N * N) shift(k, q2, sink); }
		mark(i, j);
	}
	int nearest_free(int k) const {
		for (int r = 1; r < 24; r++) for (int o : { r, -r, r * N, -r * N }) { int q = k + o; if (q > N && q < N * (N - 1) && under[q] < 0) return q; }
		return k;
	}
	struct Sum { double vol = 0, au = 0; };
	Sum loose_in(float x0, float z0, float x1, float z1) const { Sum s; cells(x0, z0, x1, z1, [&](int i, int j, float, float) { s.vol += loose[id(i, j)]; s.au += gold[id(i, j)]; }); s.vol *= A_CELL; return s; }
	// Gold, das im Rechteck noch gewachsen im Boden steckt
	double native_gold(float x0, float z0, float x1, float z1) const { double g = 0; cells(x0, z0, x1, z1, [&](int i, int j, float, float) { int k = id(i, j); g += pay_gold(k, base_y(k), solid[k]); }); return g; }
	// Ausgehobenes in m3 lockerer Erde
	double dug_in(float x0, float z0, float x1, float z1) const { double v = 0; cells(x0, z0, x1, z1, [&](int i, int j, float, float) { int k = id(i, j); v += orig[k] - solid[k]; }); return v * SWELL * A_CELL; }
	Sum total() const { // lockere Erde und Gold in Gelände, Mulden, Trichtern und Luft. Körner in den Werkzeugen zählt GoldErde
		Sum s; for (int k = 0; k < N * N; k++) { s.vol += (double)(orig[k] - solid[k]) * -SWELL + loose[k]; s.au += gold[k]; if (dpay[k] < dbase[k] && solid[k] < orig[k]) s.au -= pay_gold(k, solid[k], orig[k]); }
		s.vol *= A_CELL; for (auto &g : grains) s.vol += g.vol, s.au += g.au; for (auto &b : beds) if (b.owner >= 0) s.vol += b.volume, s.au += b.au; for (auto &b : bins) s.vol += b.vol, s.au += b.au; return s;
	}

	// ---------------------------------------------------------- Kacheln für die Grafik
	// Höhe, lockere Schicht, Grabtiefe, Verdichtung und Farbe der lockeren Erde. step = 1 fein, GF grob
	void export_tile(int t, int step, float *hf, uint8_t *cf) const {
		const int n = step == 1 ? RN : BN, oi = ((t % n) * RS - RB) * step, oj = ((t / n) * RS - RB) * step;
		for (int j = 0; j < RT; j++) for (int i = 0; i < RT; i++) {
			int k = id(std::clamp(oi + i * step, 0, N - 1), std::clamp(oj + j * step, 0, N - 1)), o = (j * RT + i) * 4;
			hf[o] = H(k); hf[o + 1] = loose[k]; hf[o + 2] = orig[k] - solid[k]; hf[o + 3] = rgba[k * 4 + 3] / 255.f;
			std::memcpy(cf + o, &rgba[k * 4], 3); cf[o + 3] = 255;
		}
	}
	void bounds(int t, int step, float &mn, float &mx) const {
		const int n = step == 1 ? RN : BN, oi = (t % n) * RS * step, oj = (t / n) * RS * step; mn = 1e9f; mx = -1e9f;
		for (int j = 0; j <= RS; j += 2) for (int i = 0; i <= RS; i += 2) { float h = H(id(std::min(oi + i * step, N - 1), std::min(oj + j * step, N - 1))); mn = std::min(mn, h); mx = std::max(mx, h); }
	}
};
} // namespace gg
