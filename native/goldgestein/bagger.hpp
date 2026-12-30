// Kettenbagger nach dem Vorbild des Bagger Simulators, in drei Größen: Hydraulik mit Kraftgrenzen, Löffel und Fahrwerk
#pragma once
#include "werkzeug.hpp"

namespace gg {

struct Geo {
	float foot_f = 0.35f, foot_y = 0.95f; // Auslegerfuß im Oberwagen
	float swing_y = 1.02f; // Drehkranz über Kettenunterkante
	float lb = 5.70f, ls = 2.92f; // Ausleger, Stiel
	float bw = 1.30f; // Löffelbreite
	float cap = 1.25f; // gehäufter Inhalt m^3
	float track_l = 3.45f, gauge = 2.38f, shoe = 0.60f; // Aufstandslaenge
};
class Machine {
public:
	Geo g;
	float sc = 1, sc2 = 1, sc3 = 1, sc5 = 1; // Baugröße und Potenzen
	float JV[4], TMAX[4];
	struct Arm { V3 foot, tipb, pin, tip, ax, fd, up, d, o, side; };
	Machine() { set_scale(1); }
	void set_scale(float s) {
		sc = s; sc2 = s * s; sc3 = s * s * s; sc5 = sc2 * sc3; g = Geo();
		for (float *v : { &g.foot_f, &g.foot_y, &g.swing_y, &g.lb, &g.ls, &g.bw, &g.track_l, &g.gauge, &g.shoe }) *v *= s;
		g.cap *= sc3; mass = 21500 * sc3; tool.loeffel(s);
		for (int i = 0; i < 4; i++) { JV[i] = JV0[i] / std::sqrt(s); TMAX[i] = TMAX0[i] * sc3 * std::sqrt(s); }
	}
	// Zustand
	V3 pos{ 0, 2, 0 }, vel, w; M3 rot;
	float swing = 0, boom = 0.55f, stick = -1.75f, bucket = -0.9f; // Winkel
	float vj[4] = {}; // Gelenkgeschwindigkeiten
	float cmd[4] = {}; // Schwenken, Ausleger, Stiel, Löffel  (-1..1)
	float trk_cmd[2] = {}, trk_v[2] = {}; // links, rechts
	double trk_pos[2] = {};
	float fast = 1; // Fahrstufe
	float power = 1; // Drehzahlstufe
	V3 bristle[2][9][3];
	bool grounded[2][9][3] = {};
	float mass = 21500;
	// Löffel
	float fill = 0; Col fill_col;
	Tool tool; Pose pose0; // Erde im Löffel und davor, Lage des Löffels im letzten Takt
	float loadf = 0; // geglättete Ladung für das Gewicht
	V3 force; // Bodenkraft auf den Löffel (gefiltert) = stuetz + brems
	V3 stuetz; // federnder Anteil: Boden, Kipper und Leitungen drücken zurueck
	V3 brems; // Widerstand der Erde: bremst nur, schiebt nie zurueck
	float swf = 0; // Anteil davon, den der Schwenkmotor gerade überwindet
	float load = 0, slip = 0, spill = 0; // für Ton/Anzeige
	std::vector<int> covered; // Zellen unter den Ketten
	int uid = -1; bool live = false; // Fahrzeugnummer, Platz belegt

	static constexpr float LIM[3][2] = { { -0.95f, 1.10f }, { -2.62f, -0.55f }, { -2.45f, 0.62f } };
	static constexpr float JV0[4] = { 1.15f, 0.55f, 0.85f, 1.45f }; // rad/s
	static constexpr float ROCK = 3.f; // Dämpfung von Nicken und Wanken (1/s)
	static constexpr float SLOW = .25f, SLOWS = .8f; // m/s, darunter lässt der Widerstand der Erde weich nach (Graben, Schwenken)
	static constexpr float TMAX0[4] = { 95e3f, 780e3f, 370e3f, 235e3f }; // Nm

	void reset(Soil &s, float x, float z, float yaw) {
		pos = { x, s.height(x, z) + 0.15f, z }; vel = w = {}; rot = M3();
		float c = std::cos(yaw), q = std::sin(yaw); rot.x = { c, 0, -q }; rot.z = { q, 0, c }; rot.y = { 0, 1, 0 };
		swing = 0; boom = 0.62f; stick = -1.95f; bucket = -1.1f; fill = loadf = 0; tool.clear(); force = stuetz = brems = {};
		std::memset(vj, 0, sizeof vj); std::memset(trk_v, 0, sizeof trk_v); std::memset(grounded, 0, sizeof grounded); tool.has_prev = false; flipped = 0;
	}
	M3 house_rot() const {
		float c = std::cos(swing), q = std::sin(swing); M3 r;
		r.x = rot.x * c - rot.z * q; r.z = rot.x * q + rot.z * c; r.y = rot.y; return r;
	}
	Arm arm() const {
		M3 h = house_rot(); Arm a; V3 org = pos + rot.y * g.swing_y;
		a.fd = h.z * -1.f; a.up = h.y; a.side = h.x;
		auto dir = [&](float t) { return a.fd * std::cos(t) + a.up * std::sin(t); };
		a.foot = org + a.fd * g.foot_f + a.up * g.foot_y;
		a.tipb = a.foot + dir(boom) * g.lb;
		a.pin = a.tipb + dir(boom + stick) * g.ls;
		float c = boom + stick + bucket; a.d = dir(c); a.o = a.fd * std::sin(c) - a.up * std::cos(c);
		a.tip = a.pin + a.d * tool.PROF[0][0];
		a.ax = h.x; // positive Drehung hebt den Arm
		return a;
	}
	V3 com_world() const {
		// Schwerpunkt wandert mit Arm und Ladung
		Arm a = arm(); float load_m = loadf * RHO;
		V3 body = pos + rot.y * (.70f * sc) + a.fd * (-0.55f * sc); float mb = mass - 2200 * sc3; // etwas gutmütiger als echt
		V3 b = (a.foot + a.tipb) * .5f, st = (a.tipb + a.pin) * .5f, bk = a.pin + a.d * (.7f * sc);
		V3 s = body * mb + b * (1000.f * sc3) + st * (600.f * sc3) + bk * (600.f * sc3 + load_m);
		return s * (1.f / (mass + load_m));
	}

	void arm_step(Soil &s, float dt) {
		// --- Hydraulik: Geschwindigkeiten mit weichem Anlauf, Kraftgrenze über Gelenkmoment
		Arm a = arm();
		float flow = std::fabs(cmd[1]) + std::fabs(cmd[2]) + std::fabs(cmd[3]) * .8f + std::fabs(cmd[0]) * .5f;
		float share = flow > 1.9f ? 1.9f / flow : 1.f;
		V3 piv[3] = { a.foot, a.tipb, a.pin };
		float tau[4];
		tau[0] = dot(rot.y, cross(a.tip - pos, stuetz));
		for (int i = 0; i < 3; i++) tau[i + 1] = dot(a.ax, cross(a.tip - piv[i], force));
		float taus[4] = { tau[0] }; for (int i = 0; i < 3; i++) taus[i + 1] = std::fabs(cmd[i + 1]) > .02f ? dot(a.ax, cross(a.tip - piv[i], stuetz)) : tau[i + 1];
		// Hebt die Maschine ab, öffnet das Druckventil: kein Umkippen durch eigene Kraft
		float relief = 1.f - .85f * smooth(.06f, .17f, tilt);
		float *ang[4] = { &swing, &boom, &stick, &bucket };
		load = 0;
		for (int i = 0; i < 4; i++) {
			float tgt = cmd[i] * JV[i] * share * lerpf(.55f, 1.f, power);
			float acc = (i == 0 ? (std::fabs(cmd[0]) > .02f ? 1.5f : 2.4f) : (i == 1 ? 3.2f : 5.0f)) * dt;
			vj[i] += clampf(tgt - vj[i], -acc, acc);
			float v = vj[i];
			float opp = 0;
			if (std::fabs(v) > 1e-4f) opp = -tau[i] * (v > 0 ? 1.f : -1.f) / (TMAX[i] * relief);
			if (opp > 0) { v *= clampf(1.05f - opp, 0, 1); load += opp * std::fabs(cmd[i]); }
			if (i > 0 && opp > .05f) vj[i] += (v - vj[i]) * clampf(dt * 12.f, 0, 1); // gegen Widerstand baut sich kein Tempo auf, sonst schnellt der Arm beim Loskommen hoch
			if (i == 0) { // Schwenken: Widerstand wächst mit der Geschwindigkeit, hier direkt nach v aufgelöst. So pendelt es sich ohne Ruckeln ein
				float rr = std::max(std::hypot(dot(a.tip - pos, a.fd), dot(a.tip - pos, a.side)), 1.f), q = std::min(tool.drag * rr / TMAX[0], 3.f), v0 = SLOWS / rr, u = std::fabs(v);
				float b = u * (q - 1.f) + v0, x = u > 1e-5f ? (-b + std::sqrt(b * b + 4 * u * v0)) * .5f : 0; // x = u * (1 - q * x / (x + v0))
				swf = -q * TMAX[0] / rr * x / (x + v0) * (v > 0 ? 1.f : -1.f);
				if (u > 1e-5f) { load += (1 - x / u) * std::fabs(cmd[0]); v *= x / u; }
			}
			float over = std::fabs(taus[i]) / (TMAX[i] * relief) - 1.f;
			if (over > 0) v += (taus[i] > 0 ? 1.f : -1.f) * std::min(over, 1.5f) * .45f; // Druckbegrenzung gibt nach
			if (i > 0) { // Endlagendämpfung
				float lo = LIM[i - 1][0], hi = LIM[i - 1][1], x = *ang[i];
				if (v > 0) v = std::min(v, (hi - x) * 6.f + .002f); else v = std::max(v, (lo - x) * 6.f - .002f);
				*ang[i] = clampf(x + v * dt, lo, hi);
			} else swing += v * dt;
			load += std::fabs(cmd[i]) * .12f;
		}
		if (swing > 3.14159265f) swing -= 6.2831853f; if (swing < -3.14159265f) swing += 6.2831853f;
		load = clampf(load, 0, 1.2f);
		cut(s, dt);
	}

	// Löffel gegen das Höhenfeld und die Kraft, die davon auf die Maschine zurückwirkt
	void cut(Soil &s, float dt) {
		const Arm a = arm(); const Pose p = pose(a);
		// Hebt der Fahrer den Löffel? Aus den Hebeln, nicht aus der Bewegung: die hängt selbst an der Kraft und würde flattern
		const float lift = smooth(.10f, .45f, dot(cross(a.ax, a.tip - a.foot), V3{ 0, 1, 0 }) * cmd[1] * JV[1]);
		const float up = (cross(a.ax, a.tip - a.foot) * vj[1] + cross(a.ax, a.tip - a.tipb) * vj[2] + cross(a.ax, a.tip - a.pin) * vj[3]).y;
		tool.cut(s, p, dt, lift, up);
		V3 f_new = V3{ 0, 1, 0 } * tool.fn, r_new = tool.vd * (-tool.drag * clampf(len(tool.tipv) / SLOW, 0, 1));
		{ // seitlich kommt nur an, was der Schwenkmotor halten kann, sonst dreht sich der ganze Bagger
			float rr = std::hypot(dot(a.tip - pos, a.fd), dot(a.tip - pos, a.side)), lim = TMAX[0] / std::max(rr, 1.f), q = dot(r_new, a.side);
			// swing > 0 dreht nach links: a.side zeigt nach rechts. Dazu bremst die Erde, wenn das Fahrwerk den Löffel mitzieht
			float want = -swf - tool.drag * clampf(dot(vel + cross(w, a.tip - pos), a.side) * .5f, -1, 1);
			r_new += a.side * (clampf(want, -lim, lim) - q);
		}
		f_new += tool.obstacles(p, dt); const float most = 330e3f * tool.fs, fl = len(f_new); if (fl > most) f_new = f_new * (most / fl);
		stuetz += (f_new - stuetz) * clampf(dt * 60.f, 0, 1); brems += (r_new - brems) * clampf(dt * 28.f, 0, 1); force = stuetz + brems;
	}
	void fill_up(Soil &s, float vol, const Col &c, float au) { // Löffel mit einer bekannten Ladung (Spielstand, Testbilder)
		pose0 = pose(arm()); tool.korn.stock(s, pose0, vol, c, au); fill = loadf = vol; fill_col = c; for (K &k : tool.korn.ks) k.counted |= k.in || tool.korn.over(k.l);
	}
	Pose pose(const Arm &a) const { Pose q; q.at = a.pin; q.r.x = a.side; q.r.y = a.d; q.r.z = a.o; return q; }
	// ---------------------------------------------------------- Fahrwerk
	void chassis_step(Soil &s, float dt) {
		{
			V3 q = rot.z * (1.7f * sc), e = rot.x * (1.2f * sc); auto hh = [&](V3 p) { return s.height(p.x, p.z); };
			V3 gn = norm(cross(V3{ 2 * q.x, hh(pos + q) - hh(pos - q), 2 * q.z }, V3{ 2 * e.x, hh(pos + e) - hh(pos - e), 2 * e.z }));
			tilt = std::acos(clampf(dot(gn, rot.y), -1, 1));
		}
		float vmax = lerpf(.9f, 2.0f, fast);
		for (int i = 0; i < 2; i++) {
			float t = trk_cmd[i] * vmax, acc = 1.8f * dt; trk_v[i] += clampf(t - trk_v[i], -acc, acc); trk_pos[i] += trk_v[i] * dt;
		}
		float m = mass + loadf * RHO; V3 com = com_world();
		V3 F{ 0, -m * GRAV, 0 }, T;
		// Baggerkraft wirkt auf die ganze Maschine zurueck
		Arm a = arm(); const float sd = sc2 * std::sqrt(sc);
		{ // die Stützkraft federt gedämpft, sonst schaukelt sich der Bagger auf dem Löffel auf
			V3 f = force; if (stuetz.y > 0) f.y -= clampf(dot(vel + cross(w, a.tip - com), V3{ 0, 1, 0 }) * 90e3f * sd, -stuetz.y, stuetz.y);
			F += f; T += cross(a.tip - com, f);
		}
		const float k = 340e3f * sc2, cd = 26e3f * sd, kb = 300e3f * sc2, mu = .85f; slip = 0;
		V3 fwd = rot.z * -1.f;
		for (int t = 0; t < 2; t++) for (int i = 0; i < 9; i++) for (int e = 0; e < 3; e++) {
			float u = i / 8.f * 2 - 1; // vorn/hinten leicht hochgezogen
			float lift = std::max(0.f, std::fabs(u) - .80f) * 1.1f * sc;
			V3 l{ (t ? 1.f : -1.f) * g.gauge * .5f + (e - 1) * g.shoe * .42f, lift, -u * (g.track_l * .5f + .15f * sc) };
			V3 p = pos + rot.mul(l); float h = s.bearing(p.x, p.z, SINK * sc), pen = h - p.y;
			V3 &b = bristle[t][i][e];
			if (pen <= 0) { grounded[t][i][e] = false; b = {}; continue; }
			V3 n = s.normal(p.x, p.z, .3f); pen *= n.y; pen = std::min(pen, .35f * sc);
			V3 r = p - com, v = vel + cross(w, r);
			float vn = dot(v, n), fnn = clampf(k / 3 * pen * (1 + 4 * pen) - cd / 3 * vn, 0, 160e3f * sc3);
			V3 vr = v - fwd * trk_v[t]; vr = vr - n * dot(vr, n);
			b += vr * dt; b = b - n * dot(b, n);
			V3 ft = b * -kb - vr * (7e3f * sd); float lim = mu * fnn, fl = len(ft);
			if (fl > lim) { ft = ft * (lim / (fl + 1e-6f)); b = ft * (-1.f / kb); slip += .02f * clampf(len(vr), 0, 1); }
			V3 f = n * fnn + ft; F += f; T += cross(r, f);
			grounded[t][i][e] = true;
			// Kettenabdruck: lockere Erde setzt sich
			if (fnn > 1500) s.press(p, clampf(fnn / 9000.f, .3f, 1.5f), (std::fabs(trk_v[t]) + .06f) * dt);
		}
		// Oberwagen, Kabine und Wannenboden gegen das Gelände
		M3 hr = house_rot();
		static const float HP[][3] = { { -1.2f, 1.15f, 2.5f }, { 1.2f, 1.15f, 2.5f }, { 1.25f, 1.15f, -.9f }, { -1.3f, 1.3f, -1.05f }, { -1.3f, 3.0f, -.8f }, { -1.3f, 3.0f, .5f }, { 1.2f, 2.3f, 1.8f }, { 0, .48f, 1.f }, { 0, .48f, -1.f }, { 0, .48f, 0 } };
		for (auto &q : HP) {
			V3 l = V3{ q[0], q[1], q[2] } * sc, p = pos + (q[1] < 1.f ? rot : hr).mul(l); float pen = (q[1] < 1.f && rot.y.y > .7f ? firm(s, p.x, p.z) : s.height(p.x, p.z)) - p.y; // lockere Erde unter dem Bauch hebt nicht
			 if (pen <= 0) continue;
			V3 n = s.normal(p.x, p.z, .3f), r = p - com, v = vel + cross(w, r); float fn = clampf(260e3f * sc2 * std::min(pen, .5f) - 30e3f * sd * dot(v, n), 0, 200e3f * sc3);
			V3 vt = v - n * dot(v, n), f = n * fn - vt * (.45f * fn / (len(vt) + .25f)); F += f; T += cross(r, f);
		}
		// Kipphilfe: ab ca. 22 Grad richtet ein Gegenmoment auf
		{
			float ang = std::acos(clampf(rot.y.y, -1, 1));
			if (ang > .38f) { V3 ax = cross(rot.y, V3{ 0, 1, 0 }); float al = len(ax); if (al > 1e-4f) { ax = ax * (1.f / al); T += ax * (std::min(ang - .38f, .5f) * 1.5e6f * sc3 * sc) - ax * (dot(w, ax) * 120e3f * sd * sc2); } }
		}
		// Rand der Karte
		const float B = 123.f, km = 9.f * m;
		if (pos.x > B) F.x -= (pos.x - B) * km + std::max(0.f, vel.x) * 3 * m; if (pos.x < -B) F.x -= (pos.x + B) * km + std::min(0.f, vel.x) * 3 * m;
		if (pos.z > B) F.z -= (pos.z - B) * km + std::max(0.f, vel.z) * 3 * m; if (pos.z < -B) F.z -= (pos.z + B) * km + std::min(0.f, vel.z) * 3 * m;
		// Anschlagkante: Wand nach Osten in Höhe des Schwerpunkts, solange die Maschine auf der Bühne steht
		if (stop_on && pos.x < stop_x && pos.x > stop_x - 14 && pos.z > stop_z0 && pos.z < stop_z1 && pos.y > stop_y - .8f) {
			float reach = 0; for (int e = -1; e <= 1; e += 2) for (int t = -1; t <= 1; t += 2) reach = std::max(reach, (rot.z * (e * (g.track_l * .5f + .30f * sc)) + rot.x * (t * (g.gauge + g.shoe) * .5f)).x);
			float over = pos.x + reach - stop_x; if (over > -.05f) F.x -= m * clampf(clampf(over + .05f, 0, .5f) * 160 + vel.x * 24, 0, 60);
		}
		for (const Box *bx : tool.korn.boxes) { // Maschine gegen andere Fahrzeuge: Kreis gegen Quader
			V3 l = bx->rot.tmul(pos + rot.y * (1.f * sc) - bx->c), q{ clampf(l.x, -bx->e.x, bx->e.x), 0, clampf(l.z, -bx->e.z, bx->e.z) }, d{ l.x - q.x, 0, l.z - q.z }; if (std::fabs(l.y) > bx->e.y + 1.5f * sc) continue;
			float dl = len(d); if (dl < 2.1f * sc && dl > 1e-3f) { V3 nn = bx->rot.mul(d * (1.f / dl)); F += nn * (m * (std::min(2.1f * sc - dl, .5f) * 42 - std::min(0.f, dot(vel, nn)) * 4.2f)); }
		}
		V3 L = rot.tmul(T);
		V3 I{ 62e3f * sc5, 66e3f * sc5, 42e3f * sc5 };
		V3 al{ L.x / I.x, L.y / I.y, L.z / I.z };
		w += rot.mul(al) * dt; { V3 yw = rot.y * dot(w, rot.y); w = yw * (1 - .6f * dt) + (w - yw) * (1 - ROCK * dt); } // Nicken klingt schnell ab, sonst wippt die Maschine beim Loskommen nach
		vel += F * (dt / m); vel = vel * (1 - .05f * dt);
		// Drehung um den Schwerpunkt
		V3 off = pos - com; V3 th = w * dt; V3 off2 = off + cross(th, off);
		rot.rotate(th); pos = com + off2 + vel * dt;
		if (rot.y.y < .15f || pos.y < -70) flipped += dt; else flipped = 0;
	}
	float flipped = 0; bool stop_on = false; float stop_x = 0, stop_z0 = 0, stop_z1 = 0, stop_y = 0; // Anschlagkante der Bühne
	float tilt = 0; // Neigung gegen den Untergrund (rad)
	static float firm(const Soil &s, float x, float z) { return Soil::lerp4(x, z, [&](int k) { return s.solid[k]; }); }
	static constexpr float SINK = .22f; // so tief sinkt die Kette in lockere Erde ein
	// Ketten belegen ihre Aufstandsfläche: Dort kommt keine Erde hinein, und lockere Erde im Weg wird zur Seite gedrückt
	void cover(Soil &s) {
		static thread_local std::vector<int> old; old.swap(covered); covered.clear(); for (int k : old) s.under[k] = -1;
		if (rot.y.y > .6f) for (int t = 0; t < 2; t++) {
			const float hw = g.shoe * .5f + .06f, hl = g.track_l * .5f + .38f * sc, off = (t ? 1.f : -1.f) * g.gauge * .5f, R = hw + hl;
			V3 c = pos + rot.x * off, ax = norm({ rot.x.x, 0, rot.x.z }), az{ -ax.z, 0, ax.x };
			s.cells(c.x - R, c.z - R, c.x + R, c.z + R, [&](int i, int j, float x, float z) {
				float dx = x - c.x, dz = z - c.z, u = dx * ax.x + dz * ax.z, v = dx * az.x + dz * az.z; if (std::fabs(u) > hw || std::fabs(v) > hl) return;
				// Unterkante der Kette an dieser Stelle, vorn und hinten läuft sie hoch
				float y = c.y - (rot.y.x * dx + rot.y.z * dz) / rot.y.y + std::max(0.f, std::fabs(v) - g.track_l * .43f) * .9f; int k = Soil::id(i, j);
				if (s.H(k) < y - .25f * sc) return; // hängt in der Luft
				float to = (u < 0 ? -1.f : 1.f) * (hw + CELL * 1.1f) - u; int q = Soil::id(std::clamp(i + (int)std::lround(ax.x * to / CELL), 1, N - 2), std::clamp(j + (int)std::lround(ax.z * to / CELL), 1, N - 2));
				s.under[k] = q; covered.push_back(k);
				float ex = std::min(s.H(k) - y - .01f, s.loose[k]); uint8_t &cp = s.rgba[k * 4 + 3];
				float hard = std::max(0.f, ex - .03f * sc) * .06f; // einzelne hohe Stellen tragen zu viel und geben auch verdichtet nach
				if (ex > .002f && (cp < 250 || hard > 0)) {
					float m = std::min(s.loose[k], ex * .35f * (1 - cp / 255.f) + hard), au = s.gold[k] * m / s.loose[k]; const Col col = s.color(k);
					s.loose[k] -= m; s.gold[k] = std::max(0.f, s.gold[k] - au); cp = (uint8_t)std::min(255.f, cp + m / (SINK * sc) * 255.f + s.rng.f()); s.mark(i, j); s.deposit(q % N, q / N, m * A_CELL, col, au);
				}
			});
		}
		for (int k : covered) if (s.under[s.under[k]] >= 0) s.under[k] = s.nearest_free(k); // Ziel darf nicht selbst belegt sein
		for (int k : old) if (s.under[k] < 0 && s.loose[k - 1] + s.loose[k + 1] + s.loose[k - N] + s.loose[k + N] > .02f) s.wake(k % N, k / N); // frei geworden: Erde darf nachrutschen
	}
	void release(Soil &s) { for (int k : covered) if (s.under[k] >= 0) s.under[k] = -1; covered.clear(); }
	void step(Soil &s, float dt) {
		bool touched = false; const int sub = 4; float h = dt / sub; tool.impact *= std::exp(-dt * 6);
		cover(s); if (!tool.has_prev) pose0 = pose(arm()); tool.korn.owner = uid; tool.korn.look(s, arm().pin);
		for (int i = 0; i < sub; i++) {
			if ((i & 1) == 0) { arm_step(s, h * 2); touched |= tool.cells > 0; }
			chassis_step(s, h);
		}
		Korn &korn = tool.korn; Pose b = pose(arm()); korn.step(s, pose0, b, touched, dt); pose0 = b;
		fill = korn.inside; fill_col = korn.col; loadf += (fill - loadf) * clampf(dt * 10, 0, 1); spill = clampf(korn.spill / (1.5f * sc3), 0, 1);
	}
};

} // namespace gg
