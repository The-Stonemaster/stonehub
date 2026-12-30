// Prüft die Erdphysik ohne Spiel: Menge und Gold bleiben beim Graben, Schieben, Laden und Kippen erhalten.
// Bauen und starten: sh build.sh test
#include "../bagger.hpp"
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <memory>
using namespace gg;

static int bad = 0;
static void check(bool ok, const char *what, double a = 0, double b = 0) { printf("%s %s (%.4f, %.4f)\n", ok ? "ok    " : "FEHLER", what, a, b); bad += !ok; }
static double ms(std::chrono::steady_clock::time_point t) { return std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t).count(); }

struct World {
	Soil s; std::vector<std::unique_ptr<Machine>> m; std::vector<Scoop> l; std::vector<Blade> d; double most = 0, sum = 0; int n = 0, slow = 0;
	World() { // Ebene bei y = 2: 0,5 m Abraum, 1,4 m Kies, darunter Fels. Feld 2 (x > 60) gehört niemandem
		const int c = GN * GN; std::vector<float> nat(c, 2.f), pay(c, 1.5f), base(c, .1f), grade(c, 12.f); std::vector<uint8_t> cl(c, 1), kind(c, BANK);
		for (int j = 0; j < GN; j++) for (int i = 0; i < GN; i++) if (i * .5f - HALF > 60) cl[j * GN + i] = 2;
		s.claim_k[1] = 76000; s.claim_k[2] = 92000; s.set_map(nat.data(), pay.data(), base.data(), grade.data(), cl.data(), kind.data());
	}
	void tick() { const float dt = 1 / 90.f; auto t = std::chrono::steady_clock::now(); for (auto &q : m) q->step(s, dt); s.step_slide(); s.step_grains(dt); for (Bed &b : s.beds) s.step_bed(b, dt); double e = ms(t); most = std::max(most, e); sum += e; n++; slow += e > 6; }
	Soil::Sum total() { auto t = s.total(); for (auto &q : m) add(t, q->tool); for (auto &q : l) add(t, q.t); return t; }
	static void add(Soil::Sum &t, const Tool &q) { t.vol += q.pend; t.au += q.pend_au; for (const K &k : q.korn.ks) t.vol += k.vol, t.au += k.au; }
	void conserved(const char *what) { auto t = total(); int krank = 0; for (int k = 0; k < N * N; k++) krank += !(s.solid[k] > -99 && s.loose[k] >= 0 && s.gold[k] >= 0); check(!krank, "keine Zelle mit ungültigen Werten", krank); check(std::fabs(t.vol) < .03 && std::fabs(t.au) < .6, what, t.vol, t.au); printf("       %.2f ms im Mittel, %.2f ms höchstens, %d Takte über 6 ms\n", sum / std::max(n, 1), most, slow); most = sum = 0; n = slow = 0; }
};

static void excavator(float sc) {
	World w; w.m.emplace_back(new Machine); Machine &m = *w.m[0]; m.set_scale(sc); m.uid = 1; m.reset(w.s, 0, 0, 0); m.live = true; double got = 0, dug = 0; float ymin = 9;
	for (int i = 0; i < 90; i++) w.tick();
	check(m.tilt < .02f && std::fabs(m.pos.y - 2) < .12f, "Bagger steht ruhig", m.tilt, m.pos.y);
	for (int c = 0; c < 6; c++) { // graben, heben, schwenken, leeren, zurück
		auto run = [&](float t, float a, float b, float st, float bk) { for (int i = 0; i < t * 90; i++) { m.cmd[0] = a; m.cmd[1] = b; m.cmd[2] = st; m.cmd[3] = bk; w.tick(); ymin = std::min(ymin, m.arm().tip.y); } };
		run(1.6f, 0, 0, .9f, .9f); run(1.7f, 0, -1, 0, 0); run(3.0f, 0, .05f, -.7f, -.35f); run(1.2f, 0, .3f, -.3f, -1); run(2.0f, 0, 1, 0, -.4f); got = std::max(got, (double)m.fill); dug += m.fill; run(1.6f, 1, .2f, 0, 0); run(1.8f, 0, 0, .3f, 1); run(1.6f, -1, 0, 0, 0);
	}
	printf("  Baugröße %.2f: Löffel höchstens %.2f von %.2f m3, tiefste Schneide %.2f\n", sc, got, m.g.cap, ymin); check(got > .6 * m.g.cap, "Löffel wird voll", got, m.g.cap); check(ymin > -.25f, "Fels hält", ymin); check(m.tool.korn.dumped > 0 && !m.flipped, "Löffel leert sich", m.tool.korn.dumped); w.conserved("Bagger: Menge und Gold");
	m.reset(w.s, 75, 0, 0); const double before = w.s.dug_in(62, -30, 100, 30); for (int i = 0; i < 400; i++) { m.cmd[0] = 0; m.cmd[1] = -.6f; m.cmd[2] = i > 150 ? -.6f : 0; m.cmd[3] = 0; w.tick(); }
	check(w.s.dug_in(62, -30, 100, 30) - before < .001 && m.tool.blocked == 2, "fremdes Feld bleibt unberührt", w.s.dug_in(62, -30, 100, 30), m.tool.blocked);
}
static void loader(float width, float d, float cap) {
	World w; w.l.resize(1); Scoop &l = w.l[0]; l.setup(width, d, cap, 1); w.s.beds.resize(1); Bed &b = w.s.beds[0]; b.owner = 2; b.pos = { 20, 2.8f, 0 }; b.w = 4.3f; b.l = 6.7f; b.nx = 17; b.nz = 26; b.piece = .03f; w.s.bins.resize(1);
	w.s.cells(-6, -9, 6, -3, [&](int i, int j, float x, float z) { float h = std::max(0.f, 3.f - 1.1f * std::hypot(x, z + 6)); w.s.deposit(i, j, h * A_CELL, Soil::C_KIES, h * A_CELL * 10); }); auto t0 = w.total();
	auto put = [&](V3 at, float tilt, float up) { V3 f{ 0, std::sin(tilt), -std::cos(tilt) }, u{ 0, std::cos(tilt), std::sin(tilt) }; l.step(w.s, l.t.schaufel_pose(at, { 1, 0, 0 }, f, u, d), up > 0, up, 1 / 90.f); w.tick(); };
	V3 at{ 0, 2.03f, 1.5f }; float t = 0; for (int i = 0; i < 260; i++) { at.z -= (6.6f - d + .8f * std::cbrt(cap)) / 260; put(at, 0, 0); } float drag = l.t.drag; for (int i = 0; i < 120; i++) { t = std::min(t + 1.f / 90, .8f); at.y += .5f / 90; at.z -= .25f / 90; put(at, t, .5f); } for (int i = 0; i < 160; i++) { at.y += 1.3f / 90; at.z += .8f / 90; put(at, t, 1); }
	printf("  Schaufel %.1f m3: %.2f m3 geladen, Widerstand im Haufen %.0f kN\n", cap, l.fill, drag / 1000); check(l.fill > .6f * cap && l.fill < 1.3f * cap, "Schaufel wird voll", l.fill, cap); const float held = l.fill;
	for (int i = 0; i < 90; i++) put(at, t, 0); check(l.fill > held * .93f, "Schaufel hält die Ladung", l.fill, held);
	at = { 20, 6.5f, 1.2f }; l.has = false; for (K &k : l.t.korn.ks) if (k.in || k.load) { k.p = k.pp = k.p0 = k.p; } for (int i = 0; i < 200; i++) { t = std::max(t - 1.2f / 90, -.95f); put(at, t, 0); } for (int i = 0; i < 90; i++) put(at, t, 0);
	check(l.fill < .06f * cap, "Schaufel leert sich", l.fill); auto e = w.total(); check(std::fabs(e.vol - t0.vol) < .02 && std::fabs(e.au - t0.au) < .3, "Radlader: Menge und Gold", e.vol - t0.vol, e.au - t0.au); printf("       %.2f ms im Mittel, %.2f ms höchstens\n", w.sum / w.n, w.most);
}
static void dozer(float width, float h) {
	World w; w.d.resize(1); Blade &d = w.d[0]; d.w = width; d.h = h; const float y = 2 - .1f * h; float z = 0, pile = 0, back = 0;
	for (int i = 0; i < 900; i++) { z -= 1.2f / 90; d.step(w.s, { -width / 2, y, z }, { width / 2, y, z }, { 0, 0, -1 }, 1 / 90.f); w.tick(); pile = std::max(pile, d.pile); }
	for (float x = -width * .4f; x < width * .4f; x += .2f) back = std::max(back, w.s.height(x, -5) - y);
	float top = 0; for (float q = 0; q < 4; q += .1f) top = std::max(top, w.s.height(0, z - q)); const float ridge = std::max(w.s.height(width / 2 + .4f, -6), w.s.height(-width / 2 - .4f, -6)) - 2;
	printf("  Schild %.1f m: Haufen %.2f m3, %.2f m hoch, Wall daneben %.2f m, Spur %.3f m über der Schneide, %.0f kN\n", width, pile, top - y, ridge, back, d.cut_n / 1000); check(pile > .25f * width * h * h, "Schild schiebt einen Haufen", pile); check(back < .12f, "Spur ist eben", back); w.conserved("Raupe: Menge und Gold");
}
static void truck(int tail) {
	World w; w.s.beds.resize(2); Bed &b = w.s.beds[0]; b.owner = 3; b.tail = tail; b.w = 2.75f; b.l = 5.3f; b.nx = 14; b.nz = 26; b.wall = 1.35f; b.tail_wall = tail > 0 ? .8f : 1.35f; b.pos = { 0, 4, 0 }; b.piece = .012f; Bin bin; bin.on = true; bin.x0 = -3; bin.x1 = 3; bin.z0 = tail > 0 ? 2.f : -8.f; bin.z1 = tail > 0 ? 8.f : -2.f; bin.rim = 3.4f; bin.room = 5; w.s.bins.push_back(bin);
	double in = 0; for (int i = 0; i < 700; i++) { w.s.spawn({ w.s.rng.r(-.6f, .6f), 7, w.s.rng.r(-1.5f, 1.5f) }, {}, .02f, Soil::C_KIES, .2f, .2f); in += .02; w.tick(); } for (int i = 0; i < 200; i++) w.tick();
	check(b.volume > 13, "Mulde fängt den Kies", b.volume, in); const float a = w.total().vol, g = w.total().au;
	for (int i = 0; i < 1500; i++) { b.tilt = std::min(1.2f, b.tilt + .2f / 90); const float q = b.tilt * tail; V3 hinge{ 0, 3.5f, tail * 2.6f }; b.rot.y = { 0, std::cos(q), std::sin(q) }; b.rot.z = { 0, -std::sin(q), std::cos(q) }; b.pos = hinge + b.rot.mul({ 0, .5f, tail * -2.6f }); w.tick(); }
	check(b.volume < .05f, "Mulde läuft leer", b.volume); check(w.s.bins[0].vol > 4.8f && w.s.bins[0].vol < 5.4f, "Bunker schluckt bis er voll ist", w.s.bins[0].vol); auto t = w.total(); check(std::fabs(t.vol - a) < .02 && std::fabs(t.au - g) < .2, "Kipper: Menge und Gold", t.vol - a, t.au - g); printf("       %.2f ms im Mittel, %.2f ms höchstens\n", w.sum / w.n, w.most);
}
int main(int argc, char **argv) { // ohne Angabe alles, sonst nur Teil 0 bis 4
	const int part = argc > 1 ? std::atoi(argv[1]) : -1; auto on = [&](int n) { return part < 0 || part == n; };
	if (on(0)) excavator(.585f); if (on(1)) excavator(1.f); if (on(2)) excavator(1.45f);
	if (on(3)) { loader(1.85f, .85f, .9f); loader(2.75f, 1.3f, 3.5f); loader(3.65f, 1.65f, 8.f); }
	if (on(4)) { dozer(2.6f, .95f); dozer(3.6f, 1.3f); dozer(4.6f, 1.8f); truck(1); truck(-1); }
	printf("%d Fehler\n", bad); return bad;
}
