// Werkzeuge im Boden: Löffel und Schaufel (Tool) und das Schild der Raupen (Blade)
#pragma once
#include "korn.hpp"

namespace gg {

constexpr int NPROF = 8;
// Löffelprofil (t = zur Spitze, o = Öffnung), von der Schneide zum Rücken
static const float PROF_LOEFFEL[NPROF][2] = { { 1.50f, 0.00f }, { 1.32f, -0.30f }, { 1.08f, -0.56f }, { 0.80f, -0.70f }, { 0.50f, -0.68f }, { 0.26f, -0.50f }, { 0.12f, -0.20f }, { 0.20f, 0.02f } };
// Schaufelprofil des Radladers in Schaufeltiefen (f = nach vorn, u = nach oben), Ursprung unten hinten
static const float PROF_SCHAUFEL[NPROF][2] = { { 1.00f, 0.00f }, { .62f, 0.00f }, { .28f, .02f }, { .10f, .13f }, { .02f, .32f }, { .02f, .56f }, { .08f, .80f }, { .17f, .98f } };

class Tool {
public:
	static constexpr int WN = 56; // Fenster um das Werkzeug
	float PROF[NPROF][2]; float bw = 1.3f, sc = 1, cap = 1.25f, fs = 1; // Breite, Baugröße, gehäufter Inhalt, Kraftmaßstab
	float bt = .53f, bo = .85f; // Schneidrichtung im Werkzeug
	float lx = 0, ly = 0; // Schaufel: Drehung des Profils gegen den Schaufelboden
	Korn korn; std::vector<uint8_t> lumpy;
	float pend = 0, pend_au = 0; Col pend_col; // gelöste Erde, die noch kein Korn geworden ist
	// Ergebnis eines Schnitts
	V3 edgev, tipv, vd, tip_prev, heel_prev; bool has_prev = false, cuts = false;
	float latf = 0, lat = 0, drag = 0, fn = 0, dist = 0, depth_now = 0, scrape = 0, impact = 0; int cells = 0;
	bool rock = false; int blocked = 0; // Fels unter der Schneide, Schürffeld ohne Recht

	void loeffel(float s) {
		sc = s; bw = 1.30f * s; cap = 1.25f * s * s * s; fs = s * s * std::sqrt(s);
		for (int i = 0; i < NPROF; i++) for (int k = 0; k < 2; k++) PROF[i][k] = PROF_LOEFFEL[i][k] * s;
		// innen gilt die sichtbare Lippe des Modells, die Zähne davor zählen nur beim Schneiden
		float in[NPROF][2]; std::memcpy(in, PROF, sizeof in); in[0][0] = 1.42f * s; in[0][1] = .03f * s; in[1][0] = 1.335f * s; in[1][1] = -.25f * s; korn.shape(in, NPROF, bw * .97f, sc, cap);
	}
	// Schaufel mit Tiefe d. Das Profil ist so gedreht, dass t von der hinteren Oberkante zur Schneide zeigt
	void schaufel(float width, float d, float capacity) {
		bw = width; cap = capacity; sc = d / 1.15f; fs = sc * sc * std::sqrt(sc);
		const float ex = PROF_SCHAUFEL[0][0] - PROF_SCHAUFEL[7][0], ey = PROF_SCHAUFEL[0][1] - PROF_SCHAUFEL[7][1], l = std::hypot(ex, ey); lx = ex / l; ly = ey / l;
		for (int i = 0; i < NPROF; i++) { float f = (PROF_SCHAUFEL[i][0] - PROF_SCHAUFEL[7][0]) * d, u = (PROF_SCHAUFEL[i][1] - PROF_SCHAUFEL[7][1]) * d; PROF[i][0] = f * lx + u * ly; PROF[i][1] = -f * ly + u * lx; }
		float f = .94f, u = .34f; bt = f * lx + u * ly; bo = -f * ly + u * lx; korn.shape(PROF, NPROF, bw * .98f, sc, cap);
	}
	// Lage der Schaufel aus ihrem Boden: at = unten hinten, f = Richtung des Bodens, u = nach oben, side = quer
	Pose schaufel_pose(const V3 &at, const V3 &side, const V3 &f, const V3 &u, float d) const {
		Pose q; q.at = at + f * (PROF_SCHAUFEL[7][0] * d) + u * (PROF_SCHAUFEL[7][1] * d); q.r.x = side; q.r.y = f * lx + u * ly; q.r.z = f * -ly + u * lx; return q;
	}
	void clear() { korn.ks.clear(); korn.drop_load(); pend = pend_au = 0; edgev = tipv = {}; drag = fn = latf = 0; has_prev = cuts = false; }
	V3 tip(const Pose &a) const { return a.at + a.r.y * PROF[0][0] + a.r.z * PROF[0][1]; }

	// Werkzeug gegen das Höhenfeld. lift: der Fahrer hebt (0..1), up: Hubtempo an der Schneide (m/s)
	void cut(Soil &s, const Pose &a, float dt, float lift, float up) {
		const V3 tp = tip(a), heel = a.at + a.r.y * PROF[3][0] + a.r.z * PROF[3][1];
		// Weg von Schneide und Rücken. Der Rücken bewegt sich beim Einkippen weiter als die Spitze
		V3 mt = has_prev ? tp - tip_prev : V3{}, mb = has_prev ? heel - heel_prev : V3{}, mv = (mt + mb) * .5f; dist = std::max(len(mt), len(mb));
		tip_prev = tp; heel_prev = heel; has_prev = true; scrape *= std::exp(-dt * 9);
		static thread_local float mh[WN * WN]; for (float &m : mh) m = 1e9f;
		V3 mid; for (int p = 0; p < NPROF; p++) mid += (a.r.y * PROF[p][0] + a.r.z * PROF[p][1]) * (1.f / NPROF); mid += a.at;
		const int wi = Soil::cx(mid.x) - WN / 2, wj = Soil::cx(mid.z) - WN / 2, NW = std::max(9, (int)std::ceil(bw / .065f) + 1);
		for (int p = 0; p + 1 < NPROF; p++) {
			float dt_ = PROF[p + 1][0] - PROF[p][0], do_ = PROF[p + 1][1] - PROF[p][1]; int n = std::max(1, (int)std::ceil(std::hypot(dt_, do_) / .07f));
			for (int q = 0; q < n; q++) {
				float t = (float)q / n; V3 c = a.at + a.r.y * (PROF[p][0] + dt_ * t) + a.r.z * (PROF[p][1] + do_ * t);
				for (int r = 0; r < NW; r++) {
					V3 pt = c + a.r.x * (((float)r / (NW - 1) - .5f) * bw); int i = (int)std::floor((pt.x + HALF) / CELL + .5f) - wi, j = (int)std::floor((pt.z + HALF) / CELL + .5f) - wj;
					if (i < 1 || j < 1 || i >= WN - 1 || j >= WN - 1) continue; float &m = mh[j * WN + i]; if (pt.y < m) m = pt.y;
				}
			}
		}
		depth_now = s.height(tp.x, tp.z) - tp.y;
		// Richtung aus der geglätteten Bewegung: Zittern im Millimeterbereich darf Kräfte nicht umschalten
		tipv += (mv * (1.f / dt) - tipv) * clampf(dt * 22.f, 0, 1); edgev += (mt * (1.f / dt) - edgev) * clampf(dt * 22.f, 0, 1);
		vd = tipv * (1.f / (len(tipv) + .03f)); const V3 vt = edgev * (1.f / (len(edgev) + .03f));
		const float cutc = dot(vt, norm(a.r.y * bt + a.r.z * bo)); cuts = cutc > (cuts ? .10f : .30f); const bool cutting = cuts && dist > 1e-5f; // mit Spielraum, sonst flattert es an der Grenze
		// Platz für neue Körner. Ist das Werkzeug samt Haufen davor voll, schiebt es die Erde nur noch
		const float room = (int)korn.ks.size() < Korn::MAX - 40 ? std::max(0.f, cap * 1.2f - (float)korn.near_vol - pend) : 0.f;
		float got = 0, fcut = 0, fpush = 0; fn = 0; cells = 0; bool lumps = false; rock = false; blocked = 0; // lumps: das volle Werkzeug schiebt Erde vor sich her
		V3 hv{ tipv.x, 0, tipv.z }; const float hl = std::min(len(hv) * dt, std::hypot(mv.x, mv.z)); { float l = len(hv); hv = l > 1e-4f ? hv * (1.f / l) : V3{}; }
		latf += (std::fabs(dot(vd, a.r.x)) - latf) * clampf(dt * 8.f, 0, 1); lat = smooth(.35f, .75f, latf); // 1 = das Werkzeug schiebt seitlich
		const float A = A_CELL;
		for (int j = 1; j < WN - 1; j++) for (int i = 1; i < WN - 1; i++) {
			const float m = mh[j * WN + i]; if (m > 1e8f) continue;
			const int gi = wi + i, gj = wj + j; if (!Soil::inside(gi, gj)) continue;
			const int k = Soil::id(gi, gj); float c = s.H(k) - m; if (c <= 0) continue;
			cells++; if (c > 3.5f) c = 3.5f;
			float take_l = std::min(c, s.loose[k]), need_s = c - take_l, take_s = 0; Layer L = s.layer_at(k, s.solid[k] - .02f);
			const bool fest = L.art == 2 || !s.allowed(k); // Fels und fremde Felder geben nicht nach
			if (fest && need_s > .015f) { if (L.art == 2) rock = true; else blocked = s.claim(k); }
			const float comp = s.rgba[k * 4 + 3] / 255.f;
			if (cutting) {
				take_s = fest ? 0.f : std::min({ need_s, .30f, s.solid[k] - s.base_y(k) }); // mehr geht pro Schritt nicht rein
				fcut += (take_s * L.strength + take_l * (7000 + 16000 * comp)) * A;
				if (need_s > take_s) fn += std::min(need_s - take_s, .3f) * (fest ? 6e6f : 1.5e6f) * A;
			} else {
				// Drücken und Planieren: fester Boden trägt. Tief im Boden steckt das Werkzeug seitlich in einer Wand, die hebt es nicht an
				fn += std::min(need_s, .12f) * (1 - lat * smooth(.25f, .6f, need_s)) * 2.4e6f * A + take_l * (6e4f + 2.0e5f * comp) * A * (1 - lat);
				if (!fest) {
					take_s = std::min(need_s, need_s * 1.2f * dt); // ganz langsames Nachgeben
					if (need_s > .02f && hl > 1e-4f) take_s += std::min(need_s, .0025f); // Abziehen kratzt
				}
				// Die Seite schiebt den Boden vor sich her: fester kostet Arbeit je Weg, lockerer nur sein Gewicht
				float side = std::min(need_s, lat * std::min(.30f, 10.f * hl)); if (!fest) take_s = std::max(take_s, side);
				fcut += side * std::min(L.strength, 6e5f) * .2f * A; fpush += lat * take_l * 17000.f * A;
				if (vd.y < -.8f) take_l *= .25f; // Andrücken: verdichtet statt zu schieben
				take_s = std::min(take_s, s.solid[k] - s.base_y(k));
			}
			if (take_s < 0) take_s = 0;
			const float v = (take_l + take_s * SWELL) * A; if (v < 1e-9f) continue;
			const float ts = take_s * SWELL / (take_l + take_s * SWELL); const Col lc = s.color(k), mc{ lerpf(lc.r, L.c.r, ts), lerpf(lc.g, L.c.g, ts), lerpf(lc.b, L.c.b, ts) };
			const float gl = s.loose[k] > 0 ? s.gold[k] * std::min(1.f, take_l / s.loose[k]) : 0.f, gs = take_s > 0 ? s.pay_gold(k, s.solid[k] - take_s, s.solid[k]) : 0.f, gpv = (gl + gs) / v;
			s.loose[k] = std::max(0.f, s.loose[k] - take_l); s.gold[k] = s.loose[k] > 0 ? std::max(0.f, s.gold[k] - gl) : 0.f; s.solid[k] -= take_s;
			if (take_s > .004f) s.rgba[k * 4 + 3] = 0;
			if (!cutting && vd.y < -.5f) s.rgba[k * 4 + 3] = (uint8_t)std::min(255, s.rgba[k * 4 + 3] + 8);
			s.wake(gi, gj); s.mark(gi, gj);
			float in = 0; if (cutting && got < room) { in = v; got += v; shed(s, a, gi, gj, m, v, mc, gpv * v); }
			float out = v - in;
			if (out > 1e-7f) {
				// vor dem Werkzeug ablegen: verteilt, nie als Turm auf eine einzelne Zelle
				V3 dd = dot(hv, hv) > .5f ? hv : V3{ a.r.z.x, 0, a.r.z.z }; if (std::hypot(dd.x, dd.z) < .05f) dd = { a.r.y.x, 0, a.r.y.z };
				float x = (float)i, z = (float)j; int st = 0, spread = 0;
				// In der Mitte schiebt das Werkzeug die Erde vor sich her, an den Ecken weicht sie zur Seite aus und bleibt als Wall liegen
				float off = clampf(((gi * CELL - HALF - mid.x) * -dd.z + (gj * CELL - HALF - mid.z) * dd.x) / (.48f * bw), -1, 1), jx = s.rng.r(-.4f, .4f) + (cutting ? 0.f : off * std::fabs(off) * 1.1f);
				dd = norm({ dd.x - dd.z * jx, 0, dd.z + dd.x * jx });
				while (st++ < 2 * WN && spread < (cutting ? 6 : 14) && out > 1e-7f) {
					x += dd.x; z += dd.z; int ii = (int)std::lround(x), jj = (int)std::lround(z), ti = wi + ii, tj = wj + jj; if (!Soil::inside(ti, tj)) break;
					if (ii >= 0 && jj >= 0 && ii < WN && jj < WN) { float mm = mh[jj * WN + ii]; if (mm < 1e8f && mm <= s.H(Soil::id(ti, tj)) + .25f) continue; } // noch unter dem Werkzeug
					spread++; float put = std::min(out, std::min(s.heap_room(ti, tj), cutting ? .004f : 1.f) * A); // voll: der Rest bleibt stehen, statt daneben aufzuwachsen
					if (put > 0) { s.deposit(ti, tj, put, mc, put * gpv); out -= put; lumps |= cutting; }
				}
				if (out > 0) { // Kein Platz: die Erde bleibt liegen, das Werkzeug steckt dann einfach in ihr
					float bs = std::min(take_s, out / (A * SWELL)), ar = out * gpv, gn = s.pay_gold(k, s.solid[k], s.solid[k] + bs);
					if (gn > ar) { bs = ar <= 0 ? 0.f : bs * .9f * ar / gn; gn = s.pay_gold(k, s.solid[k], s.solid[k] + bs); if (gn > ar) bs = gn = 0; }
					s.solid[k] += bs; const float rest = std::max(0.f, out / A - bs * SWELL); if (rest > 0) s.mix_color(k, mc, rest); s.loose[k] += rest; s.gold[k] += ar - gn;
				}
			}
		}
		if (cutting && hl > 1e-5f) fcut += rupture(s, a, tp, hv, hl);
		if (lumps) { // Überlauf: Der Wall vor dem vollen Werkzeug besteht aus Brocken, ein bis zwei je Zelle, die aus ihm hervorkommen
			lumpy.assign(WN * WN, 0); const float R = 1.7f * std::max(sc, bw * .5f);
			for (const Clod &c : s.clods) { int ci = (int)std::lround((c.p.x + HALF) / CELL) - wi, cj = (int)std::lround((c.p.z + HALF) / CELL) - wj; if (ci >= 0 && cj >= 0 && ci < WN && cj < WN) lumpy[cj * WN + ci]++; }
			for (int j = 0; j < WN; j++) for (int i = 0; i < WN; i++) {
				const int q = j * WN + i, gi = wi + i, gj = wj + j; if (lumpy[q] > (sc < .9f) || mh[q] < 1e8f || !Soil::inside(gi, gj)) continue;
				const int k = Soil::id(gi, gj); if (s.loose[k] < .05f || s.rgba[k * 4 + 3] > 60) continue;
				const float x = gi * CELL - HALF, z = gj * CELL - HALF; if ((x - tp.x) * (x - tp.x) + (z - tp.z) * (z - tp.z) > R * R || s.rng.f() > .06f) continue;
				const float r = s.rng.r(.6f, 1.05f) * Korn::radius(korn.vol0), sh = s.rng.r(.88f, 1.1f); const Col e = s.color(k);
				const size_t before = s.clods.size(); s.add_clod({ x + s.rng.r(-.05f, .05f), s.H(k) - r * 1.2f, z + s.rng.r(-.05f, .05f) }, {}, r, { e.r * sh, e.g * sh, e.b * sh }); if (s.clods.size() > before) s.clods.back().rest = true;
			}
		}
		if (cells) shove_clods(s, a, mh, wi, wj, cutting && got < room, tipv);
		fcut *= lerpf(1.f, .22f, smooth(.15f, .6f, vd.y)); fcut *= 1 - .8f * lift; fpush *= 1 - .8f * lift; // Heben: die lockere Erde gibt nach oben nach
		fn = std::min(fn, 260e3f * fs) * (1 - smooth(.05f, .35f, up)); // Anheben: der Boden drückt nicht nach
		// Schnittkraft = Festigkeit * Schnittfläche (Volumen pro Weg). Im Stillstand bleibt der letzte Wert stehen
		if (!cells) drag = 0;
		else if (dist > .02f * dt) drag += (std::min(fcut * .62f / std::max(dist, .10f * dt) + fpush, 150e3f * fs * (1 - .8f * lift)) + fn * lerpf(.35f, .10f, lat) * len(hv) - drag) * clampf(dt * 14.f, 0, 1);
		if (cells) scrape = std::max(scrape, clampf(dist / dt * .8f, 0, 1) * clampf(cells / 40.f, 0, 1));
	}
	// Bleche anderer Maschinen drücken das Werkzeug zurück
	V3 obstacles(const Pose &a, float dt) {
		V3 f; for (const Box *q : korn.boxes) { const Box &b = *q;
			for (int p = 0; p < NPROF; p++) for (int e = -1; e <= 1; e += 2) {
				V3 pt = a.at + a.r.y * PROF[p][0] + a.r.z * PROF[p][1] + a.r.x * (e * bw * .5f), l = b.rot.tmul(pt - b.c); float px = b.e.x - std::fabs(l.x), py = b.e.y - std::fabs(l.y), pz = b.e.z - std::fabs(l.z); if (px <= 0 || py <= 0 || pz <= 0) continue;
				V3 n = py < px && py < pz ? b.rot.y * (l.y > 0 ? 1.f : -1.f) : (px < pz ? b.rot.x * (l.x > 0 ? 1.f : -1.f) : b.rot.z * (l.z > 0 ? 1.f : -1.f)); f += n * (std::min({ px, py, pz }) * 1.6e6f); impact = std::max(impact, clampf(dist / dt * .5f, 0, 1));
			}
		}
		return f;
	}

private:
	// Gelöste Erde einer Zelle wird an Ort und Stelle zu Körnern, von der Schale aufwärts
	void shed(Soil &s, const Pose &b, int i, int j, float y, float v, const Col &c, float au) {
		{ float t = v / (pend + v + 1e-9f); pend_col = { lerpf(pend_col.r, c.r, t), lerpf(pend_col.g, c.g, t), lerpf(pend_col.b, c.b, t) }; pend += v; pend_au += au; }
		const float v0 = korn.vol0, r0 = Korn::radius(v0); if (v < v0 * .5f && pend < v0 * 4) return;
		const int q = std::max(1, (int)std::lround(CELL / (2.1f * r0))); const float w = CELL / q;
		for (int n = 0; pend > v0 * .5f; n++) {
			float vol = std::min(pend, v0 * s.rng.r(.45f, 1.30f)), r = Korn::radius(vol), g = pend_au * vol / pend; int e = n % (q * q);
			V3 p{ i * CELL - HALF + ((e % q + .5f) / q - .5f) * CELL + s.rng.r(-.22f, .22f) * w, y + r * .9f + (n / (q * q)) * r0 * 1.8f, j * CELL - HALF + ((e / q + .5f) / q - .5f) * CELL + s.rng.r(-.22f, .22f) * w };
			{ V3 l = b.in(p); if (l.y < korn.pt[0][0] && l.z < korn.brim(l.y)) { korn.hold_in(l, r); p = b.out(l); } } // die Schneide hat sie erfasst, also liegt sie innen
			if (!korn.add(s, b, p, V3{}, vol, r, pend_col, g)) return;
			pend -= vol; pend_au = std::max(0.f, pend_au - g);
		}
	}
	// Bodenbruch: Vor der Schneide reißt der gewachsene Boden schräg nach oben auf, lockert sich und hebt sich dabei. Gibt die Arbeit dafür zurück
	float rupture(Soil &s, const Pose &a, const V3 &tp, const V3 &hv, float hl) {
		if (depth_now < .06f * sc || dot(hv, hv) < .5f) return 0;
		constexpr float SHEAR = .62f; // Bruchfläche ca. 32 Grad
		const float R = std::min(depth_now, .75f * sc) / SHEAR, half = bw * .5f; float work = 0; int made = 0;
		V3 px{ -hv.z, 0, hv.x }; float w = half * std::max(.35f, std::fabs(a.r.x.x * px.x + a.r.x.z * px.z));
		s.cells(tp.x - R - w, tp.z - R - w, tp.x + R + w, tp.z + R + w, [&](int i, int j, float x, float z) {
			float dx = x - tp.x, dz = z - tp.z, f = dx * hv.x + dz * hv.z, l = std::fabs(dx * px.x + dz * px.z); if (f < 0 || f > R || l > w + f * .25f || i < 3 || j < 3 || i > N - 4 || j > N - 4) return;
			int k = Soil::id(i, j); if (s.under[k] >= 0 || s.under[k - 2] >= 0 || s.under[k + 2] >= 0 || s.under[k - 2 * N] >= 0 || s.under[k + 2 * N] >= 0 || !s.allowed(k)) return; // unter und neben den Ketten bleibt der Boden fest
			float y = tp.y + f * SHEAR + Soil::hash2(i, j) * .10f * sc + std::max(0.f, l - w) * 1.2f, e = s.solid[k] - y; if (e < .004f) return;
			e = std::min(e, hl * (1.6f - f / R)); if (e <= 0) return;
			const Layer L = s.layer_at(k, s.solid[k] - .02f); e = s.loosen(k, k, e, L); if (e <= 0) return; const Col c = L.c;
			s.rgba[k * 4 + 3] = (uint8_t)(s.rgba[k * 4 + 3] * .5f); s.wake(i, j); s.mark(i, j); work += e * std::min(L.strength, 6e5f) * A_CELL * .8f;
			if (made < 8 && s.rng.f() < e * 14.f) { // bindiger Boden bricht in großen Brocken
				made++; float big = s.rng.f(), sh = s.rng.r(.8f, 1.15f), size = (.035f + big * big * big * .16f) * clampf(L.wall * 1.6f, .45f, 1.3f);
				s.add_clod({ x + s.rng.r(-.06f, .06f), s.H(k) + .02f, z + s.rng.r(-.06f, .06f) }, V3{ hv.x * .5f + s.rng.r(-.3f, .3f), s.rng.r(.2f, .8f), hv.z * .5f + s.rng.r(-.3f, .3f) }, size * .5f, { c.r * sh, c.g * sh, c.b * sh });
			}
		});
		return work;
	}
	// Brocken im Weg: beim Schneiden wandern sie hinein, sonst schiebt das Werkzeug sie weg
	void shove_clods(Soil &s, const Pose &a, const float *mh, int wi, int wj, bool cutting, const V3 &v) {
		for (size_t n = 0; n < s.clods.size();) {
			Clod &c = s.clods[n]; int i = (int)std::floor((c.p.x + HALF) / CELL + .5f) - wi, j = (int)std::floor((c.p.z + HALF) / CELL + .5f) - wj;
			if (i < 0 || j < 0 || i >= WN || j >= WN || mh[j * WN + i] > c.p.y + .03f) { n++; continue; }
			if (cutting && c.r > .03f && korn.add(s, a, c.p, {}, 0, c.r, c.c, 0)) { K &k = korn.ks.back(); k.q = k.q0 = c.q; k.id = c.id; c = s.clods.back(); s.clods.pop_back(); continue; } // wird zum Korn
			c.v = { v.x * 1.1f + s.rng.r(-.2f, .2f), .25f, v.z * 1.1f + s.rng.r(-.2f, .2f) }; c.rest = false; n++;
		}
	}
};

// Schaufel eines Radladers: das Fahrzeug selbst rechnet das Spiel, hier steckt nur die Schaufel im Boden
struct Scoop {
	Tool t; float depth = 1; Pose now, before; bool has = false; float fill = 0; V3 wall; // wall: Kraft fremder Bleche
	void setup(float w, float d, float cap, int owner) { t.schaufel(w, d, cap); t.korn.owner = owner; depth = d; has = false; }
	void step(Soil &s, const Pose &p, float lift, float up, float dt) {
		if (!has) { before = p; t.has_prev = false; has = true; }
		t.korn.look(s, p.at); bool touched = false; t.impact *= std::exp(-dt * 6);
		for (int i = 0; i < 2; i++) { t.cut(s, Pose::mix(before, p, (i + 1) * .5f), dt * .5f, lift, up); touched |= t.cells > 0; }
		wall = t.obstacles(p, dt); now = p; t.korn.step(s, before, p, touched, dt); before = p; fill = t.korn.inside;
	}
};

// Schild einer Raupe: schneidet, was über seiner Unterkante liegt, und schiebt es als Haufen vor sich her.
// Seitlich läuft die Erde weg, über die Oberkante quillt sie nach hinten.
struct Blade {
	float w = 3, h = 1; V3 l, r, f; // Unterkante links und rechts, Richtung nach vorn
	V3 mid_prev; bool has = false; std::vector<int> covered;
	float pile = 0, cut_n = 0, up_n = 0, moved = 0, speed = 0; bool rock = false; int blocked = 0; double total = 0; // Haufen (m3), Schneidkraft und Tragkraft (N), geschoben in diesem Takt
	void release(Soil &s) { for (int k : covered) if (s.under[k] >= 0) s.under[k] = -1; covered.clear(); }
	void step(Soil &s, const V3 &a, const V3 &b, const V3 &fwd, float dt) {
		static thread_local std::vector<int> old; old.swap(covered); covered.clear(); for (int k : old) s.under[k] = -1;
		l = a; r = b; f = norm({ fwd.x, 0, fwd.z }); const V3 mid = (a + b) * .5f; const float v = has ? dot(mid - mid_prev, f) / dt : 0; mid_prev = mid; has = true; speed += (v - speed) * clampf(dt * 12, 0, 1);
		V3 q = b - a; const V3 side = norm({ q.x, 0, q.z }); const float hw = w * .5f, slope = (b.y - a.y) / std::max(.1f, std::hypot(q.x, q.z)), dir = speed < -.05f ? -1.f : 1.f, R = hw + h * 2.2f + .5f, D = .15f;
		pile = cut_n = up_n = moved = 0; rock = false; blocked = 0; const bool moving = std::fabs(speed) > .03f;
		struct Job { int k; float y, u; }; static thread_local std::vector<Job> jobs; jobs.clear();
		s.cells(mid.x - R, mid.z - R, mid.x + R, mid.z + R, [&](int i, int j, float x, float z) {
			const float dx = x - mid.x, dz = z - mid.z, u = dx * side.x + dz * side.z, d = dx * f.x + dz * f.z; if (std::fabs(u) > hw) return; const int k = Soil::id(i, j); const float y = mid.y + u * slope, c = s.H(k) - y;
			if (std::fabs(d) <= D) { jobs.push_back({ k, y, u }); return; }
			const float e = d * dir; if (e < 0) return;
			if (c > 0 && e < h * 1.9f) pile += std::min(s.loose[k], c) * A_CELL;
			if (e < D + .20f) { bool hart = false; // Boden dicht vor der Schneide: so viel Kraft kostet der nächste Schnitt
				const Layer L = s.layer_at(k, s.solid[k] - .02f); const bool fest = L.art == 2 || !s.allowed(k); const float n = std::min(s.solid[k] - y, .45f);
				if (n > .015f) { if (fest) { if (L.art == 2) rock = true; else blocked = s.claim(k); } cut_n += (fest ? 4e6f * std::max(0.f, n - .08f) : L.strength * .8f * n) * CELL * .625f; hart |= fest; } // auf Fels gleitet die Schneide
				if (c > -.02f) up_n += (hart ? 6e5f : n > 0 ? 9e4f : 2.2e4f) * CELL * .625f * clampf((c + .02f) * 12, 0, 1);
			}
		});
		for (const Job &q : jobs) {
			const int k = q.k; float c = s.H(k) - q.y;
			if (c > -.35f && s.under[k] < 0) { // die Schildfläche hält die Erde davor
				const int to = Soil::near_cell((k % N) * CELL - HALF + f.x * dir * (D * 2 + CELL), (k / N) * CELL - HALF + f.z * dir * (D * 2 + CELL)); s.under[k] = to; covered.push_back(k);
			}
			if (c <= 0) continue;
			const float take_l = std::min(c, s.loose[k]), need = c - take_l; const Layer L = s.layer_at(k, s.solid[k] - .02f); float take_s = 0;
			if (moving && L.art != 2 && s.allowed(k)) take_s = clampf(std::min(need, s.solid[k] - s.base_y(k)), 0, .10f);
			float vol = (take_l + take_s * SWELL) * A_CELL; if (vol <= 1e-8f) continue;
			const float ts = take_s * SWELL * A_CELL / vol; const Col lc = s.color(k), mc{ lerpf(lc.r, L.c.r, ts), lerpf(lc.g, L.c.g, ts), lerpf(lc.b, L.c.b, ts) };
			const float gl = s.loose[k] > 0 ? s.gold[k] * std::min(1.f, take_l / s.loose[k]) : 0.f, gpv = (gl + (take_s > 0 ? s.pay_gold(k, s.solid[k] - take_s, s.solid[k]) : 0.f)) / vol;
			s.loose[k] = std::max(0.f, s.loose[k] - take_l); s.gold[k] = s.loose[k] > 0 ? std::max(0.f, s.gold[k] - gl) : 0.f; s.solid[k] -= take_s; if (take_s > .003f) s.rgba[k * 4 + 3] = 90; s.wake(k % N, k / N); s.mark(k % N, k / N); moved += vol;
			// nach vorn ablegen: dicht am Schild zuerst, so steil, wie Erde liegen bleibt. An den Ecken weicht sie nach außen aus
			const float off = q.u / hw, jx = s.rng.r(-.25f, .25f) + off * std::fabs(off) * .55f; V3 dd = norm({ f.x * dir + side.x * jx, 0, f.z * dir + side.z * jx }); float x = (k % N) * CELL - HALF, z = (k / N) * CELL - HALF;
			for (float d = 0; d < h * 2.6f + .8f && vol > 0; d += CELL) {
				x += dd.x * CELL; z += dd.z * CELL; const int t = Soil::near_cell(x, z), o = Soil::near_cell(x + f.x * dir * 3 * CELL, z + f.z * dir * 3 * CELL); if (std::fabs((x - mid.x) * f.x + (z - mid.z) * f.z) <= D + .02f || s.under[t] >= 0) continue;
				const float top = q.y + h * 1.08f; float room = clampf(std::min(top, s.H(o) + .80f * 3 * CELL) - s.H(t), 0, .05f) * A_CELL, put = std::min(room, vol); if (put <= 0) continue;
				s.deposit(t % N, t / N, put, mc, put * gpv); vol -= put;
				if (s.rng.f() < put * 9.f) { const float sh = s.rng.r(.85f, 1.12f), z2 = s.rng.f(); s.add_clod({ x, s.H(t) + .03f, z }, V3{ f.x * dir * .5f + s.rng.r(-.3f, .3f), .3f, f.z * dir * .5f + s.rng.r(-.3f, .3f) }, (.03f + z2 * z2 * .07f), { mc.r * sh, mc.g * sh, mc.b * sh }); }
			}
			if (vol > 0) { const float o = -(D + .35f) * dir; s.splat(q.u * side.x + mid.x + f.x * o, q.u * side.z + mid.z + f.z * o, vol, mc, vol * gpv); } // voll: quillt über die Oberkante
		}
		for (int k : covered) if (s.under[s.under[k]] >= 0) s.under[k] = s.nearest_free(k);
		for (int k : old) if (s.under[k] < 0 && s.loose[k - 1] + s.loose[k + 1] + s.loose[k - N] + s.loose[k + N] > .02f) s.wake(k % N, k / N);
		total += moved;
	}
};
} // namespace gg
