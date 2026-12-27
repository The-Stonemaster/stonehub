// Körner: gelöste Erde als Teilchen mit echtem Volumen und Gold, nach dem Vorbild des Bagger Simulators.
// Positionsbasiert gerechnet: Korn gegen Korn, Schale von Löffel oder Schaufel, Boden, Kipper und Trichter.
// Sie entstehen in Tool::cut dort, wo die Erde lag, und werden wieder Boden, wenn sie draußen zur Ruhe kommen.
// Jedes Werkzeug hat seine eigenen Körner.
#pragma once
#include "erde.hpp"

namespace gg {

// Lage des Löffels. Örtliche Achsen: x = quer, y = zur Schneide (t), z = Öffnung (o)
struct Pose {
	V3 at; M3 r;
	V3 out(const V3 &l) const { return at + r.mul(l); }
	V3 in(const V3 &p) const { return r.tmul(p - at); }
	static Pose mix(const Pose &a, const Pose &b, float f) {
		Pose q; auto l = [&](const V3 &u, const V3 &v) { return u + (v - u) * f; };
		q.at = l(a.at, b.at); q.r.y = norm(l(a.r.y, b.r.y)); q.r.x = l(a.r.x, b.r.x); q.r.x = norm(q.r.x - q.r.y * dot(q.r.x, q.r.y));
		q.r.z = l(a.r.z, b.r.z); q.r.z = q.r.z - q.r.y * dot(q.r.z, q.r.y); q.r.z = norm(q.r.z - q.r.x * dot(q.r.z, q.r.x)); return q;
	}
};

class Korn {
public:
	static constexpr int MAX = 2000, SUB = 3, IT = 2; // 3 Teilschritte je Takt bei 90 Hz
	static constexpr int PAIRS = 20000;
	static constexpr float PACK = .62f; // Anteil der Kugeln am Schüttvolumen
	static constexpr float MELT = .22f; // Sekunden, in denen ein ruhiges Korn in den Boden übergeht
	// Schale: gewölbtes Profil, innen liegt es auf der positiven Seite jeder Ebene
	int np = 0; float pt[16][2], nn[16][2], hw = .65f, sc = 1;
	float vol0 = .0018f, rmax = .08f;
	bool dig = false; // Schneide steckt im Boden
	bool asleep = false; float calm = 0, stir = 0; V3 slept; // eingefrorene Ladung und die Richtung der Schwerkraft, bei der sie liegt
	float inside = 0; Col col; // Ladung (m^3) und ihre mittlere Farbe
	float spill = 0; // Abgang aus dem Löffel in m^3/s, geglättet
	double dug = 0, dumped = 0; float au = 0; // Gold in der Ladung (g)
	std::vector<K> ks; float reach = 1.35f;
	std::vector<Bed *> beds; std::vector<const Box *> boxes; std::vector<Bin *> bins; // was in Reichweite steht
	int moving = 0; // lose Körner außerhalb des Löffels
	double near_vol = 0; // Ladung samt Erde, die vor der Schneide liegt
	struct Pair { int a, b; float R, wa; };
	std::vector<Pair> pairs;
	struct Hot { V3 p; float sink; V3 pp; uint32_t hit; }; // was die innere Schleife braucht, dicht gepackt
	std::vector<Hot> hot;

	static float radius(float vol) { return std::cbrt(vol * PACK * .2387324f); }
	void shape(const float (*p)[2], int n, float bw, float scale, float cap) {
		np = n; hw = bw * .5f; sc = scale; vol0 = std::min(cap / 560.f, .0100f); reach = std::sqrt(hw * hw + .82f * scale * scale * 1.5f) + .15f * scale; if ((int)ks.capacity() < MAX) ks.reserve(MAX); rmax = radius(vol0 * 1.35f);
		for (int i = 0; i < n; i++) { pt[i][0] = p[i][0]; pt[i][1] = p[i][1]; }
		for (int i = 0; i + 1 < n; i++) { float et = pt[i + 1][0] - pt[i][0], eo = pt[i + 1][1] - pt[i][1], l = std::hypot(et, eo); nn[i][0] = eo / l; nn[i][1] = -et / l; }
	}
	float brim(float t) const { return lerpf(pt[np - 1][1], pt[0][1], clampf((t - pt[np - 1][0]) / (pt[0][0] - pt[np - 1][0]), 0, 1)); } // Höhe der Öffnung
	bool contains(const V3 &l) const {
		if (std::fabs(l.x) >= hw || l.z > brim(l.y)) return false;
		for (int i = 0; i + 1 < np; i++) if ((l.y - pt[i][0]) * nn[i][0] + (l.z - pt[i][1]) * nn[i][1] <= 0) return false;
		return true;
	}
	// Haufen über der Öffnung: höchstens so steil, wie Erde liegen bleibt. Was darübersteht, trägt der Löffel nicht mit
	bool over(const V3 &l) const {
		if (std::fabs(l.x) > hw || l.y < pt[np - 1][0] - .15f * sc || l.y > pt[0][0] || l.z < brim(l.y) - .02f) return false;
		return l.z - brim(l.y) < .07f * sc + 1.05f * std::min(hw - std::fabs(l.x), pt[0][0] - l.y);
	}

	// Neues Korn. vol = 0: Brocken ohne eigenes Volumen
	bool add(Soil &s, const Pose &b, V3 p, const V3 &v, float vol, float r, const Col &c, float au_) {
		if ((int)ks.size() >= MAX) return false;
		K k; k.vol = vol; k.au = au_; k.r = r; k.v = v; k.l = b.in(p); k.in = contains(k.l);
		if (k.in) { hold_in(k.l, r); p = b.out(k.l); }
		else { Hot m{ p, 0, p, 0 }; for (int n = 0; n < 3; n++) shell(k, m, b.in(m.p), b, b, 1.f, 0); p = m.p; k.l = b.in(p); k.in = contains(k.l); } // neben dem Blech, nicht darin
		k.p = k.pp = k.p0 = p; float sh = s.rng.r(.88f, 1.10f); k.c = { c.r * sh, c.g * sh, c.b * sh }; k.wait = s.rng.r(.06f, .30f); k.id = (uint16_t)s.rng.next();
		V3 ax = norm(V3{ s.rng.r(-1, 1), s.rng.r(-1, 1), s.rng.r(-1, 1) }); k.q = Quat::axis(ax * s.rng.r(0, 6.28f)); k.q0 = k.q; ks.push_back(k); return true;
	}
	static constexpr float SKIN = 1.12f; // Klumpen sind größer gezeichnet als ihre Kugel, so weit bleiben sie vom Blech weg
	bool hold_in(V3 &l, float r) const { // in die Schale drücken
		r *= SKIN;
		bool hit = false; float w = std::max(hw - r, 0.f); if (std::fabs(l.x) > w) { l.x = l.x > 0 ? w : -w; hit = true; }
		for (int n = 0; n < 2; n++) for (int i = 0; i + 1 < np; i++) { float d = (l.y - pt[i][0]) * nn[i][0] + (l.z - pt[i][1]) * nn[i][1]; if (d < r) { l.y += nn[i][0] * (r - d); l.z += nn[i][1] * (r - d); hit = true; } }
		return hit;
	}
	// Löffel mit einer gegebenen Menge füllen (Spielstand, Testbilder)
	void stock(Soil &s, const Pose &b, float vol, const Col &c, float au_) {
		drop_load(); const float gpv = vol > 0 ? au_ / vol : 0; float r = radius(vol0), d = r * 1.9f; asleep = false;
		for (float z = pt[3][1]; z < .55f * sc && vol > 1e-5f; z += d) for (float t = pt[6][0]; t < pt[0][0]; t += d) for (float x = -hw + r; x <= hw - r && vol > 1e-5f; x += d) {
			V3 l{ x + s.rng.r(-.2f, .2f) * r, t, z }; if (!contains(l) && !over(l)) continue;
			float v = std::min(vol, vol0 * s.rng.r(.7f, 1.3f)); if (vol - v < vol0 * .3f) v = vol; if (add(s, b, b.out(l), V3{}, v, radius(v), c, v * gpv)) vol -= v; else return;
		}
	}
	void drop_load() { for (size_t n = 0; n < ks.size();) if (ks[n].in || ks[n].load) { ks[n] = ks.back(); ks.pop_back(); } else n++; inside = au = 0; asleep = false; }

	// Mulden, Bleche und Trichter in Reichweite
	int owner = -1; // eigenes Fahrzeug: dessen Bleche zählen nicht
	void look(Soil &s, const V3 &at) {
		beds.clear(); boxes.clear(); bins.clear(); const float R = reach + 5.f;
		for (Bed &b : s.beds) if (b.owner >= 0) { V3 d = b.pos - at; if (dot(d, d) < (R + b.l) * (R + b.l)) beds.push_back(&b); }
		for (const Box &b : s.boxes) if (b.owner != owner) { V3 d = b.c - at; float q = R + len(b.e); if (dot(d, d) < q * q) boxes.push_back(&b); }
		for (Bin &b : s.bins) if (b.on && at.x > b.x0 - R && at.x < b.x1 + R && at.z > b.z0 - R && at.z < b.z1 + R) bins.push_back(&b);
	}
	void step(Soil &s, const Pose &A, const Pose &B, bool digging, float dt) {
		dig = digging;
		moving = 0; near_vol = 0; const int n = (int)ks.size(); if (!n) { inside = au = 0; spill *= std::exp(-dt * 8); asleep = false; return; }
		const float h = dt / SUB; const float up = clampf(B.r.z.y + std::max(0.f, B.r.y.y) * .5f, -1, 1); // Öffnung nach oben
		const float carry = smooth(.05f, .45f, up);
		V3 grav{ B.r.x.y, B.r.y.y, B.r.z.y }; if (asleep && (digging || len(grav - slept) > .045f || carry < .5f)) { asleep = false; calm = 0; }
		for (K &k : ks) { k.p0 = k.p; k.v0 = k.v; k.q0 = k.q; k.touch = 0; k.fz = asleep && (k.in || k.load); }
		const float calmer = carry * (.035f + .30f * (1 - smooth(.12f, .40f, stir))); // hat sich die Ladung gesetzt, klebt sie zusammen
		find_pairs(ks); hot.resize(n);
		Pose P = A; V3 mid{ 0, .8f * sc, -.2f * sc }; const float before = inside;
		for (int q = 0; q < SUB; q++) {
			Pose C = Pose::mix(A, B, (q + 1.f) / SUB); const float push = .5f * h; // schneller als 0,5 m/s drängen sich Körner nicht auseinander
			for (K &k : ks) {
				if (k.fz) { k.pp = P.out(k.l); k.p = C.out(k.l); k.vb = (k.p - k.pp) * (1.f / h); k.held = true; continue; }
				k.v.y -= GRAV * h;
				if (k.in || k.load) { V3 vb = (C.out(k.l) - P.out(k.l)) * (1.f / h); if (k.held) k.v += (vb - k.vb) * carry; k.vb = vb; k.held = true; k.v += (vb - k.v) * calmer; } else k.held = false; // im Löffel zaehlt nur die Schwerkraft, nicht das Schwenken
				if (!k.held && k.v.y > .8f) k.v.y -= (k.v.y - .8f) * std::min(1.f, h * 14.f); // was den Löffel verlässt, fällt, statt mit seinem Tempo hochzuspritzen
				float sp = len(k.v); if (sp > 14.f) k.v = k.v * (14.f / sp);
				k.pp = k.p; k.p += k.v * h; k.air = true;
			}
			for (int i = 0; i < n; i++) hot[i] = { ks[i].p, ks[i].sink, ks[i].pp, 0 };
			for (int it = 0; it < IT; it++) {
				solve(push, (q + it) & 1);
				for (int i = 0; i < n; i++) {
					K &k = ks[i]; if (k.fz) continue; Hot &m = hot[i];
					V3 l = C.in(m.p); if (dot(l - mid, l - mid) < reach * reach) shell(k, m, l, P, C, push, carry);
					if (!k.in || carry < .5f) ground(s, k, m, it == 0, h, push); // was in der Schale liegt, trägt die Schale, auch wenn der Löffel im Boden steckt
				}
			}
			for (int i = 0; i < n; i++) { K &k = ks[i]; k.p = hot[i].p; k.pp = hot[i].pp; if (hot[i].hit) k.air = false; if (!k.fz) track(k, P, C); const float v0 = len(k.v); k.v = (k.p - k.pp) * (1.f / h);
				if (k.air || k.fz) continue; // Gedränge schiebt nur, es schleudert nicht: schneller als vorher oder als der Löffel wird kein Korn
				V3 l = C.in(k.p); float most = std::max(v0, .5f + (dot(l - mid, l - mid) < 4 * reach * reach ? 1.1f * len(C.out(l) - P.out(l)) / h : 0.f)), vn = len(k.v); if (vn > most) k.v = k.v * (most / vn);
			}
			P = C;
		}
		settle(s, A, B, dt, carry, up);
		spill += (std::max(0.f, before - inside) / dt - spill) * clampf(dt * 8, 0, 1);
	}

private:
	struct Cell { V3 p; float r; V3 v; int id; int x, y, z; bool fz; };
	std::vector<int> start, slot; std::vector<Cell> cells;
	static uint32_t hash(int x, int y, int z) { return ((uint32_t)x * 73856093u ^ (uint32_t)y * 19349663u ^ (uint32_t)z * 83492791u) & 4095u; }
	void find_pairs(const std::vector<K> &ks) { // Nachbarn über ein sortiertes Zellgitter
		const int n = (int)ks.size(); start.assign(4098, 0); slot.resize(n); cells.resize(n); pairs.clear(); const float inv = 1.f / (2 * rmax * 1.15f);
		auto at = [&](const V3 &p, int &x, int &y, int &z) { x = (int)std::floor(p.x * inv); y = (int)std::floor(p.y * inv); z = (int)std::floor(p.z * inv); };
		for (int i = 0; i < n; i++) { int x, y, z; at(ks[i].p, x, y, z); slot[i] = (int)hash(x, y, z); start[slot[i] + 2]++; }
		for (int i = 2; i < 4098; i++) start[i] += start[i - 1];
		for (int i = 0; i < n; i++) { Cell &c = cells[start[slot[i] + 1]++]; c = { ks[i].p, ks[i].r, ks[i].v, i, 0, 0, 0, ks[i].fz }; at(c.p, c.x, c.y, c.z); }
		static const int NB[14][3] = { { 0, 0, 0 }, { 1, 0, 0 }, { -1, 1, 0 }, { 0, 1, 0 }, { 1, 1, 0 }, { -1, -1, 1 }, { 0, -1, 1 }, { 1, -1, 1 }, { -1, 0, 1 }, { 0, 0, 1 }, { 1, 0, 1 }, { -1, 1, 1 }, { 0, 1, 1 }, { 1, 1, 1 } };
		for (int i = 0; i < n; i++) {
			const Cell &a = cells[i];
			for (int o = 0; o < 14; o++) {
				const int x = a.x + NB[o][0], y = a.y + NB[o][1], z = a.z + NB[o][2]; const uint32_t q = hash(x, y, z);
				for (int j = o ? start[q] : i + 1; j < start[q + 1]; j++) {
					const Cell &b = cells[j]; if (b.x != x || b.y != y || b.z != z || (a.fz && b.fz)) continue;
					V3 d = a.p - b.p, u = a.v - b.v; float R = a.r + b.r, m = R * 1.06f + clampf(std::sqrt(dot(u, u)) * .010f, 0, std::min(.04f, .30f * R)); if (dot(d, d) > m * m) continue;
					if ((int)pairs.size() >= PAIRS) return; // stark zusammengepresst: der Rest löst sich in den nächsten Takten
					float ra = a.r * a.r * a.r, rb = b.r * b.r * b.r; pairs.push_back({ a.id, b.id, R, a.fz ? 0.f : (b.fz ? 1.f : rb / (ra + rb)) });
				}
			}
		}
	}
	void solve(float push, bool rev) {
		const int n = (int)pairs.size(); Hot *hs = hot.data();
		for (int m = 0; m < n; m++) {
			const Pair &c = pairs[rev ? n - 1 - m : m]; Hot &a = hs[c.a], &b = hs[c.b]; V3 d = a.p - b.p; float R = c.R - a.sink - b.sink, d2 = dot(d, d); if (d2 >= R * R || R <= 0) continue;
			float l = std::max(std::sqrt(d2), 1e-6f); V3 nr = d * (1.f / l), rel = (a.p - a.pp) - (b.p - b.pp); float vn = dot(rel, nr), pen = std::min(R - l, std::max(0.f, -vn) + push);
			V3 t = rel - nr * vn; float tl = std::sqrt(dot(t, t)), f = tl <= .75f * pen ? 1.f : std::min(1.f, .60f * pen / tl); // Haft- und Gleitreibung
			V3 x = nr * pen - t * f; a.p += x * c.wa; b.p = b.p - x * (1 - c.wa); a.hit = b.hit = 1;
		}
	}
	// Stoß gegen eine Fläche, die sich um mv bewegt. pen = Eindringtiefe, nr zeigt heraus
	static void bump(Hot &k, const V3 &nr, float pen, const V3 &mv, float mus, float muk, float push, float most = 1.f) {
		V3 rel = k.p - k.pp - mv; float vn = dot(rel, nr); V3 t = rel - nr * vn; float tl = len(t), lim = std::min(pen, std::max(0.f, -vn) + push), f = tl > 1e-7f ? (tl < mus * lim ? 1.f : std::min(1.f, muk * lim / tl)) : 0.f;
		pen = std::min(pen, lim + most); k.p += nr * pen - t * f; if (pen > lim) k.pp += nr * (pen - lim); // der Rest ist nur Lage, kein Schwung
		k.hit = 1;
	}
	void shell(const K &k, Hot &m, const V3 &l, const Pose &P, const Pose &C, float push, float carry) {
		const float r = k.r * SKIN, soft = push * 4; auto hit = [&](float x, float t, float o, float pen, float mu) { V3 nr = C.r.mul({ x, t, o }); bump(m, nr, pen, C.out(l) - P.out(l), mu * 1.15f, mu, push, soft); };
		{ // über der Hinterkante sitzt der Stiel: dort kommt nichts nach hinten heraus
			float d = l.y - pt[np - 1][0], z = l.z - pt[np - 1][1]; if (z > 0 && z < .5f * sc && d < r && d > -.6f * r && std::fabs(l.x) < hw) hit(0, 1, 0, r - d, .2f);
		}
		const float mu = lerpf(.24f + .30f * (k.id & 7) / 7.f, .60f, carry); // manches klebt länger am Blech
		if (k.in) {
			if (l.z > brim(l.y) + .3f * r) return; // schon über der Öffnung
			float w = hw - r; if (std::fabs(l.x) > w) hit(l.x > 0 ? -1.f : 1.f, 0, 0, std::fabs(l.x) - w, mu);
			for (int i = 0; i + 1 < np; i++) { float d = (l.y - pt[i][0]) * nn[i][0] + (l.z - pt[i][1]) * nn[i][1]; if (d < r) hit(0, nn[i][0], nn[i][1], r - d, mu); }
			return;
		}
		const float ax = std::fabs(l.x); if (ax > hw + r + .02f) return;
		const bool above = l.z > brim(l.y);
		if (!above || l.y > pt[0][0] - r || l.y < pt[np - 1][0] + r || ax < hw) { // Blech als dünne Platte
			if (dig && ax < hw && l.y > pt[1][0]) { // Schneide im Boden: was vor ihr liegt, gleitet auf das Blech und nicht darunter durch
				float d = (l.y - pt[0][0]) * nn[0][0] + (l.z - pt[0][1]) * nn[0][1], f = (l.y - pt[0][0]) * -nn[0][1] + (l.z - pt[0][1]) * nn[0][0]; if (d < r && d > -r && f > -r * .7f) { hit(0, nn[0][0], nn[0][1], std::min(r - d, .6f * r), mu); return; }
			}
			float best = 1e9f, bt = 0, bo = 0;
			for (int i = 0; i + 1 < np; i++) { float et = pt[i + 1][0] - pt[i][0], eo = pt[i + 1][1] - pt[i][1], dt_ = l.y - pt[i][0], do_ = l.z - pt[i][1], f = clampf((dt_ * et + do_ * eo) / (et * et + eo * eo), 0, 1); dt_ -= et * f; do_ -= eo * f; float d = dt_ * dt_ + do_ * do_; if (d < best) { best = d; bt = dt_; bo = do_; } }
			float d = std::sqrt(best), R = r + (above ? 0.f : .03f * sc); if (ax < hw && d < R && d > 1e-6f) { hit(0, bt / d, bo / d, R - d, mu); return; }
		}
		if (ax > hw && !above) { V3 q{ 0, l.y, l.z }; if (contains(q)) { float R = hw + .02f * sc + r; if (ax < R) hit(l.x > 0 ? 1.f : -1.f, 0, 0, R - ax, mu); } }
		else if (above && l.y > pt[np - 1][0] && l.y < pt[0][0]) { float du = ax - hw, dz = l.z - brim(l.y), d = std::sqrt(du * du + dz * dz); if (d < r && d > 1e-6f) hit((l.x > 0 ? du : -du) / d, 0, dz / d, r - d, mu); } // Oberkante der Seitenwand
	}
	// Auf welcher Seite des Blechs? Wechsel nur durch die Öffnung
	void track(K &k, const Pose &P, const Pose &C) {
		V3 l = C.in(k.p);
		if (k.in) { if (l.z > brim(l.y)) k.in = false; else if (!contains(l)) { hold_in(l, k.r * .6f); V3 p = C.out(l); k.pp += p - k.p; k.p = p; if (l.z > brim(l.y)) k.in = false; } }
		else if (contains(l)) {
			if (k.l.z > brim(k.l.y) - .02f || (dig && k.l.y > pt[1][0]) || std::fabs(k.l.y) > 3 * sc) k.in = true;
			else { l = k.l; V3 p = C.out(l); k.pp += p - k.p; k.p = p; } // durchs Blech gerutscht: zurück
		}
		k.l = l;
	}
	void ground(Soil &s, K &k, Hot &m, bool fresh, float h, float push) {
		for (const Bed *b_ : beds) { const Bed &bd = *b_;
			V3 l = bd.rot.tmul(m.p - bd.pos); const float x = bd.w * .5f, z = bd.l * .5f;
			if (std::fabs(l.x) < x && std::fabs(l.z) < z && l.y > -.4f && l.y < bd.wall + 2.f) {
				if (l.y < bd.wall) { // Mulde: Wände rundum
					if (std::fabs(l.x) > x - k.r) bump(m, bd.rot.x * (l.x > 0 ? -1.f : 1.f), std::fabs(l.x) - x + k.r, {}, .3f, .3f, push);
					if (std::fabs(l.z) > z - k.r) bump(m, bd.rot.z * (l.z > 0 ? -1.f : 1.f), std::fabs(l.z) - z + k.r, {}, .3f, .3f, push);
				}
				float hh = bd.height(l), pen = hh + k.r * .8f - k.sink * 1.5f - l.y; if (pen > 0) { bump(m, bd.rot.y, pen, {}, .8f, .7f, push, .6f * h); k.touch = 2; }
				return;
			}
		}
		for (const Box *b_ : boxes) { // Kipper: nichts bleibt darauf liegen
			const Box &b = *b_; V3 d = m.p - b.c; float R = b.e.x + b.e.y + b.e.z + k.r; if (dot(d, d) > R * R) continue;
			V3 l = b.rot.tmul(d); float px = b.e.x + k.r - std::fabs(l.x), py = b.e.y + k.r - std::fabs(l.y), pz = b.e.z + k.r - std::fabs(l.z); if (px <= 0 || py <= 0 || pz <= 0) continue;
			if (l.y > 0 && py < std::max(px, pz) && py < .3f) { bump(m, b.rot.y, py, {}, 0, 0, push); const Bed *in = nullptr; for (const Bed *q : beds) if (q->owner == b.owner) in = q; const V3 to = in ? in->pos - m.p : V3{}; if (in && b.e.x < .2f && dot(to, to) < 30.f) m.p += norm({ to.x, 0, to.z }) * (.5f * h * h * 8.f); else m.p += (px < pz ? b.rot.x * (l.x > 0 ? 1.f : -1.f) : b.rot.z * (l.z > 0 ? 1.f : -1.f)) * (.5f * h * h * 8.f); }
			else bump(m, px < pz ? b.rot.x * (l.x > 0 ? 1.f : -1.f) : b.rot.z * (l.z > 0 ? 1.f : -1.f), std::min(px, pz), {}, .2f, .2f, push);
		}
		if (fresh) {
			float fx = clampf((m.p.x + HALF) / CELL, 0, N - 1.001f), fz = clampf((m.p.z + HALF) / CELL, 0, N - 1.001f); int i = (int)fx, j = (int)fz; float u = fx - i, v = fz - j; int q = Soil::id(i, j);
			float a = s.H(q), b = s.H(q + 1), c = s.H(q + N), d = s.H(q + N + 1);
			if (k.in) { k.gh = std::min({ a, b, c, d }); k.gn = { 0, 1, 0 }; } // neben dem Löffel stehende Wände drücken nicht durchs Blech
			else { k.gh = lerpf(lerpf(a, b, u), lerpf(c, d, u), v); k.gn = norm({ -lerpf(b - a, d - c, v), CELL, -lerpf(c - a, d - b, u) }); }
			k.gx = m.p.x; k.gz = m.p.z;
		}
		float y = k.gh - (k.gn.x * (m.p.x - k.gx) + k.gn.z * (m.p.z - k.gz)) / k.gn.y, pen = (y - m.p.y) * k.gn.y + k.r * .8f - k.sink * 1.5f; if (pen > 0) { bump(m, k.gn, pen, {}, .85f, .7f, push, .6f * h); k.touch = 1; }
	}
	void settle(Soil &s, const Pose &A, const Pose &B, float dt, float carry, float up) {
		inside = au = 0; float cr = 0, cg = 0, cb = 0, slow = 0; int cnt = 0; V3 turn; // Drehung des Löffels in diesem Takt
		for (const V3 *v : { &A.r.x, &A.r.y, &A.r.z }) turn += cross(*v, v == &A.r.x ? B.r.x : (v == &A.r.y ? B.r.y : B.r.z)) * .5f;
		for (size_t n = 0; n < ks.size();) {
			K &k = ks[n]; for (Bin *b : bins) if (!k.in && b->over(k.p)) { b->add(k.vol, k.au, k.c); s.landed += k.vol; if (k.counted) dumped += k.vol; k.vol = -1; break; }
			if (k.vol < 0) { k = ks.back(); ks.pop_back(); continue; }
			k.load = !k.in && up > .25f && over(k.l) && (!k.touch || k.load); const bool held = k.in || k.load; bool dead = false;
			V3 vr = held ? k.v - k.vb : k.v; float sp = len(vr);
			if (held) {
				inside += k.vol; au += k.au; cr += k.c.r * k.vol; cg += k.c.g * k.vol; cb += k.c.b * k.vol; slow += std::min(sp, 1.f); cnt++; k.rest = 0; k.age += dt; if (!k.counted && k.age > .4f) { k.counted = true; dug += k.vol; }
				k.q = Quat::axis(turn) * k.q; if (!k.fz && sp > .05f) k.q = Quat::axis(cross({ 0, 1, 0 }, vr) * (dt * .35f / k.r)) * k.q; k.w = turn * (1 / dt);
			} else {
				if (!k.air) k.w += (cross(k.touch ? k.gn : V3{ 0, 1, 0 }, k.v) * (.7f / k.r) - k.w) * .25f; float wl = len(k.w); if (wl > 9) k.w = k.w * (9 / wl);
				k.q = Quat::axis(k.w * dt) * k.q; moving += k.touch || sp > .3f;
				if (k.sink > 0 || (k.touch && sp < .45f)) k.rest += dt; else k.rest = std::max(0.f, k.rest - dt * 2);
				if (k.rest > k.wait) dead = melt(s, k, dt);
			}
			{ V3 l = B.in(k.p); if (held || (l.y > 0 && l.y < 2.6f * sc && std::fabs(l.x) < hw + .3f && l.z > -.3f && l.z < 1.2f * sc)) near_vol += k.vol; }
			if (k.p.y < -80 || !std::isfinite(k.p.x + k.p.y + k.p.z)) { if (std::isfinite(k.p.x + k.p.z)) s.splat(k.p.x, k.p.z, k.vol, k.c, k.au); dead = true; }
			if (dead) { k = ks.back(); ks.pop_back(); } else n++;
		}
		if (inside > 1e-6f) col = { cr / inside, cg / inside, cb / inside };
		stir = cnt ? slow / cnt : 0;
		if (!asleep) { calm = cnt && carry > .9f && stir < .10f ? calm + dt : 0; if (calm > .25f) { asleep = true; slept = { B.r.x.y, B.r.y.y, B.r.z.y }; } }
	}
	// Ruhiges Korn: sinkt ein, während der Boden um genau sein Volumen steigt
	bool melt(Soil &s, K &k, float dt) {
		if (k.vol0 < 0) k.vol0 = k.vol; float f = dt / MELT; k.sink += k.r * f; float v = std::min(k.vol, k.vol0 * f); if (k.sink >= k.r) v = k.vol;
		Bed *tub = nullptr; V3 l; for (Bed *b : beds) { l = b->rot.tmul(k.p - b->pos); if (b->over(l)) { tub = b; break; } }
		if (v > 0) {
			const float g = k.au * std::min(1.f, v / k.vol); s.landed += v;
			if (tub) tub->add(l, v, g, k.c); else s.splat(k.p.x, k.p.z, v, k.c, g);
			k.vol -= v; k.au -= g; if (k.counted) dumped += v;
		}
		if (k.sink < k.r) return false;
		if (!tub && (k.id & 3) == 0) s.leave_clod(k);
		return true;
	}
};
} // namespace gg
