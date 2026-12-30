// Godot-Anbindung der Erdphysik von Goldgestein: Klasse GGSoil (Überblick in basis.hpp)
#include "bagger.hpp"
#include <gdextension_interface.h>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <chrono>
#include <memory>

using namespace godot;
using gg::V3;

class GGSoil : public RefCounted {
	GDCLASS(GGSoil, RefCounted)
	gg::Soil s;
	struct Digger { gg::Machine m; float still = 0; bool asleep = false; float feet = 0; double mark[2] = {}; };
	std::vector<std::unique_ptr<Digger>> diggers;
	struct Shovel { gg::Scoop q; bool live = false, busy = true; };
	std::vector<std::unique_ptr<Shovel>> shovels;
	struct Dozer { gg::Blade b; bool live = false; };
	std::vector<std::unique_ptr<Dozer>> dozers;
	RID htex, ctex, hfar, cfar, mesh[2], marks_mesh;
	double ms = 0; bool moving = true, shown_moving = true;
	static constexpr int MARKS = 3000;
	struct Mark { V3 p, n, f; float w = .6f, life = 0; };
	std::vector<Mark> marks = std::vector<Mark>(MARKS); int mark_head = 0, mark_check = 0; bool marks_dirty = true;
	static constexpr int ROOM[2] = { 5200, 12000 };
	PackedFloat32Array gbuf[2], mbuf; int shown[2] = {};
	bool stop_on = false; float stop[4] = {};

	static Vector3 g3(const V3 &v) { return Vector3(v.x, v.y, v.z); }
	static V3 s3(const Vector3 &v) { return V3{ (float)v.x, (float)v.y, (float)v.z }; }
	static gg::M3 sb(const Basis &b) { gg::M3 r; r.x = s3(b.get_column(0)); r.y = s3(b.get_column(1)); r.z = s3(b.get_column(2)); return r; }
	static gg::Col kind_col(int k) { return k == 1 ? gg::Soil::C_KIES : (k == 2 ? gg::Soil::C_WASCH : gg::Soil::C_LEHM); }
	static PackedFloat32Array pack(std::initializer_list<float> l) { PackedFloat32Array r; r.resize(l.size()); float *p = r.ptrw(); for (float v : l) *p++ = v; return r; }
	Digger *dig(int i) const { return i >= 0 && i < (int)diggers.size() && diggers[i]->m.live ? diggers[i].get() : nullptr; }

	void put_mark(const V3 &at, const V3 &f, float w) {
		V3 p = at; const float h = s.height(p.x, p.z); if (std::fabs(h - p.y) > .3f) return; const uint8_t kd = s.kind_at(p.x, p.z); if (kd == gg::BETON || kd == gg::FELS || kd == gg::FELS_HELL) return;
		p.y = h; marks[mark_head] = { p, s.normal(p.x, p.z), f, w, 1.f }; mark_head = (mark_head + 1) % MARKS; marks_dirty = true;
	}
	float feet(const gg::Machine &m) const { float h = 0; for (int i = -1; i <= 1; i++) for (int e = -1; e <= 1; e += 2) { V3 p = m.pos + m.rot.x * (e * m.g.gauge * .5f) + m.rot.z * (i * m.g.track_l * .45f); h += s.height(p.x, p.z); } return h; }
	void step_digger(Digger &d, float dt) {
		gg::Machine &m = d.m; bool idle = true; for (float c : m.cmd) idle &= std::fabs(c) < .02f; for (float c : m.trk_cmd) idle &= std::fabs(c) < .02f;
		if (d.asleep && idle && std::fabs(feet(m) - d.feet) < .03f) return;
		d.asleep = false; m.stop_on = stop_on; m.stop_x = stop[0]; m.stop_z0 = stop[1]; m.stop_z1 = stop[2]; m.stop_y = stop[3]; m.step(s, dt); moving = true;
		for (int t = 0; t < 2; t++) if (std::fabs(m.trk_pos[t] - d.mark[t]) > .19 * m.sc) { d.mark[t] = m.trk_pos[t]; if (m.grounded[t][4][1]) put_mark(m.pos + m.rot.mul(V3{ (t ? 1.f : -1.f) * m.g.gauge * .5f, 0, (m.trk_v[t] > 0 ? 1.f : -1.f) * 1.55f * m.sc }), m.rot.z * -1.f, m.g.shoe); }
		if (idle && gg::len(m.vel) < .02f && gg::len(m.w) < .02f && std::fabs(m.vj[0]) < .002f && m.tool.korn.moving == 0) d.still += dt; else d.still = 0;
		if (d.still > 1.5f) { d.asleep = true; d.feet = feet(m); d.still = 0; m.vel = m.w = {}; }
	}

protected:
	static void _bind_methods() {
#define B(n, ...) ClassDB::bind_method(D_METHOD(#n, ##__VA_ARGS__), &GGSoil::n)
		B(set_map, "nat", "pay", "base", "grade", "claim", "kind"); B(reset); B(set_owned, "claim", "on"); B(set_strength, "claim", "k"); B(set_stop, "x", "z0", "z1", "y");
		B(tick, "dt"); B(tick_ms); B(active_tiles); B(loose_grains);
		B(height, "x", "z"); B(bearing, "x", "z", "sink"); B(normal, "x", "z"); B(kind_at, "x", "z"); B(claim_at, "x", "z"); B(loose_at, "x", "z"); B(natural, "x", "z"); B(pay_height, "x", "z"); B(base_height, "x", "z");
		B(press, "p", "q", "amt"); B(deposit, "x", "z", "vol", "gold", "kind"); B(spawn, "pos", "vel", "vol", "gold", "kind", "size"); B(carve, "x", "z", "r", "y"); B(loose_in, "x0", "z0", "x1", "z1"); B(native_gold, "x0", "z0", "x1", "z1"); B(dug_in, "x0", "z0", "x1", "z1"); B(total); B(tread, "p", "f", "w");
		B(clear_boxes); B(add_box, "owner", "xf", "half");
		B(add_digger, "uid", "scale", "x", "z", "yaw"); B(free_digger, "i"); B(place_digger, "i", "x", "z", "yaw"); B(drive_digger, "i", "cmd"); B(digger, "i"); B(pose_digger, "i", "swing", "boom", "stick", "bucket"); B(fill_digger, "i", "vol", "gold", "kind");
		B(add_shovel, "uid", "width", "depth", "cap"); B(free_shovel, "i"); B(shovel, "i", "at", "basis", "lift", "up", "dt"); B(fill_shovel, "i", "vol", "gold", "kind");
		B(add_blade, "width", "height"); B(free_blade, "i"); B(blade, "i", "a", "b", "fwd", "dt");
		B(add_bed, "uid", "size", "tail_wall", "tail", "piece"); B(free_bed, "i"); B(set_bed, "i", "xf", "tilt", "vel"); B(bed, "i"); B(bed_heights, "i"); B(fill_bed, "i", "vol", "gold", "kind");
		B(add_bin); B(set_bin, "i", "on", "x0", "z0", "x1", "z1", "rim", "room"); B(take_bin, "i");
		B(create_images, "color", "far"); B(set_textures, "h", "c", "h_far", "c_far"); B(upload, "cam", "budget"); B(tile_bounds, "t"); B(far_bounds, "t"); B(redraw);
		B(set_meshes, "lumps", "crumbs", "marks"); B(grain_room); B(mark_room); B(draw, "f", "cam"); B(save_state); B(load_state, "d");
#undef B
	}

public:
	// ---- Karte
	void set_map(const PackedFloat32Array &nat, const PackedFloat32Array &pay, const PackedFloat32Array &base, const PackedFloat32Array &grade, const PackedByteArray &cl, const PackedByteArray &kind) {
		const int n = gg::GN * gg::GN; if (nat.size() != n || pay.size() != n || base.size() != n || grade.size() != n || cl.size() != n || kind.size() != n) { ERR_PRINT("GGSoil: falsche Kartengröße"); return; }
		s.set_map(nat.ptr(), pay.ptr(), base.ptr(), grade.ptr(), cl.ptr(), kind.ptr()); wipe();
	}
	void wipe() { for (Mark &k : marks) k.life = 0; marks_dirty = true; for (gg::Bin &b : s.bins) b.vol = b.au = 0; }
	void reset() { s.reset(); wipe(); }
	void set_owned(int i, bool on) { if (i >= 0 && i < 16) s.owned[i] = on; }
	void set_strength(int i, float k) { if (i >= 0 && i < 16) s.claim_k[i] = k; }
	void set_stop(float x, float z0, float z1, float y) { stop_on = true; stop[0] = x; stop[1] = z0; stop[2] = z1; stop[3] = y; }
	void tick(float dt) {
		auto t0 = std::chrono::steady_clock::now(); moving = false;
		for (auto &d : diggers) if (d->m.live) step_digger(*d, dt);
		s.step_slide(); s.step_grains(dt); for (gg::Bed &b : s.beds) if (b.owner >= 0) s.step_bed(b, dt);
		for (auto &q : shovels) if (q->live && !q->q.t.korn.ks.empty()) moving = true;
		moving |= !s.grains.empty() || s.clods_moving;
		for (int i = 0; i < 40; i++) { Mark &k = marks[mark_check]; mark_check = (mark_check + 1) % MARKS; if (k.life > 0 && std::fabs(s.height(k.p.x, k.p.z) - k.p.y) > .035f) { k.life = 0; marks_dirty = true; } } // zugeschüttete Spuren entfernen
		ms = ms * .95 + .05 * std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
	}
	double tick_ms() const { return ms; }
	int active_tiles() const { return s.stat_active; }
	int loose_grains() const { int n = (int)s.grains.size(); for (auto &d : diggers) if (d->m.live) n += d->m.tool.korn.moving; for (auto &q : shovels) if (q->live) n += q->q.t.korn.moving; return n; }
	// ---- Gelände
	float height(float x, float z) const { return s.height(x, z); }
	float bearing(float x, float z, float sink) const { return s.bearing(x, z, sink); }
	Vector3 normal(float x, float z) const { return g3(s.normal(x, z, .3f)); }
	int kind_at(float x, float z) const { return s.kind_at(x, z); }
	int claim_at(float x, float z) const { return s.claim(gg::Soil::near_cell(x, z)); }
	float loose_at(float x, float z) const { return s.loose[gg::Soil::near_cell(x, z)]; }
	float natural(float x, float z) const { return s.orig[gg::Soil::near_cell(x, z)]; }
	float pay_height(float x, float z) const { return s.pay_y(gg::Soil::near_cell(x, z)); }
	float base_height(float x, float z) const { return s.base_y(gg::Soil::near_cell(x, z)); }
	void press(Vector3 p, float q, float amt) { s.press(s3(p), q, amt); }
	void deposit(float x, float z, float vol, float gold, int kind) { if (vol > 0) s.splat(x, z, vol, kind_col(kind), gold); }
	void spawn(Vector3 p, Vector3 v, float vol, float gold, int kind, float size) { if (vol > 0) s.spawn(s3(p), s3(v), vol, kind_col(kind), size, gold); }
	// Mulde graben, ohne Maschine: Kegelstumpf bis Höhe y. Gibt Menge (lose) und Gold zurück
	Vector2 carve(float x, float z, float r, float y) {
		double v = 0, g = 0; s.cells(x - r, z - r, x + r, z + r, [&](int i, int j, float px, float pz) {
			float d = std::hypot(px - x, pz - z); if (d > r) return; int k = gg::Soil::id(i, j); float to = y + std::max(0.f, d - r * .6f) * .9f, l = std::min(s.loose[k], s.H(k) - to); if (l > 0) { float q = s.gold[k] * l / s.loose[k]; s.loose[k] -= l; s.gold[k] -= q; v += l; g += q; }
			float e = std::min(s.solid[k] - to, s.solid[k] - s.base_y(k)); if (e > 0 && s.allowed(k)) { g += s.pay_gold(k, s.solid[k] - e, s.solid[k]); s.solid[k] -= e; v += e * gg::SWELL; } s.wake(i, j); s.mark(i, j);
		});
		return Vector2(v * gg::A_CELL, g);
	}
	Vector2 loose_in(float a, float b, float c, float d) const { auto t = s.loose_in(a, b, c, d); return Vector2(t.vol, t.au); }
	double native_gold(float a, float b, float c, float d) const { return s.native_gold(a, b, c, d); }
	double dug_in(float a, float b, float c, float d) const { return s.dug_in(a, b, c, d); }
	// Bilanz über alles: lockere Erde minus Ausgehobenes (m3), Gold ebenso (g)
	PackedFloat64Array total() const {
		auto t = s.total(); auto add = [&](const gg::Tool &q) { t.vol += q.pend; t.au += q.pend_au; for (const gg::K &k : q.korn.ks) t.vol += k.vol, t.au += k.au; };
		for (auto &d : diggers) if (d->m.live) add(d->m.tool); for (auto &q : shovels) if (q->live) add(q->q.t); PackedFloat64Array r; r.append(t.vol); r.append(t.au); return r;
	}
	void tread(Vector3 p, Vector3 f, float w) { put_mark(s3(p), s3(f), w); }
	// ---- Bleche der Fahrzeuge
	void clear_boxes() { s.boxes.clear(); }
	void add_box(int owner, Transform3D x, Vector3 half) { gg::Box b; b.owner = owner; b.c = s3(x.origin); b.rot = sb(x.basis); b.e = s3(half); s.boxes.push_back(b); }
	// ---- Bagger
	int add_digger(int uid, float scale, float x, float z, float yaw) {
		int i = 0; while (i < (int)diggers.size() && diggers[i]->m.live) i++; if (i == (int)diggers.size()) diggers.emplace_back(new Digger); else diggers[i].reset(new Digger);
		gg::Machine &m = diggers[i]->m; m.set_scale(scale); m.uid = uid; m.live = true; place_digger(i, x, z, yaw); return i;
	}
	// Was ein Werkzeug noch hält, bleibt als Erde liegen
	void spill(gg::Tool &t) { for (gg::K &k : t.korn.ks) if (k.vol > 0) s.splat(k.p.x, k.p.z, k.vol, k.c, k.au); if (t.pend > 0) s.splat(t.tip_prev.x, t.tip_prev.z, t.pend, t.pend_col, t.pend_au); t.clear(); moving = true; }
	void free_digger(int i) { if (Digger *d = dig(i)) { spill(d->m.tool); d->m.release(s); d->m.live = false; } }
	void place_digger(int i, float x, float z, float yaw) { if (Digger *d = dig(i)) { spill(d->m.tool); d->m.release(s); d->m.reset(s, x, z, yaw); d->m.fill = 0; d->asleep = false; d->still = 0; d->mark[0] = d->m.trk_pos[0]; d->mark[1] = d->m.trk_pos[1]; } }
	// Schwenken, Ausleger, Stiel, Löffel, Kette links, Kette rechts, Fahrstufe, Drehzahl
	void drive_digger(int i, const PackedFloat32Array &c) { if (Digger *d = dig(i)) if (c.size() >= 8) { for (int n = 0; n < 4; n++) d->m.cmd[n] = c[n]; d->m.trk_cmd[0] = c[4]; d->m.trk_cmd[1] = c[5]; d->m.fast = c[6]; d->m.power = c[7]; } }
	void pose_digger(int i, float a, float b, float c, float e) { if (Digger *d = dig(i)) { d->m.swing = a; d->m.boom = b; d->m.stick = c; d->m.bucket = e; d->m.tool.has_prev = false; d->asleep = false; } }
	void fill_digger(int i, float vol, float gold, int kind) { if (Digger *d = dig(i)) { spill(d->m.tool); d->m.fill_up(s, vol, kind_col(kind), gold); d->asleep = false; moving = true; } }
	PackedFloat32Array digger(int i) const {
		Digger *d = dig(i); if (!d) return PackedFloat32Array(); const gg::Machine &m = d->m; const gg::Tool &t = m.tool; const gg::M3 &r = m.rot; const V3 tp = m.arm().tip;
		return pack({ m.pos.x, m.pos.y, m.pos.z, r.x.x, r.x.y, r.x.z, r.y.x, r.y.y, r.y.z, r.z.x, r.z.y, r.z.z, m.swing, m.boom, m.stick, m.bucket, (float)m.trk_pos[0], (float)m.trk_pos[1], // 0..17
				m.fill, m.fill_col.r, m.fill_col.g, m.fill_col.b, t.korn.au, m.load, t.scrape, m.spill, m.slip, t.impact, gg::len(m.force), m.tilt, m.flipped, m.trk_v[0], m.trk_v[1], m.vj[0], // 18..33
				t.rock ? 1.f : 0.f, (float)t.blocked, (float)t.korn.dug, (float)t.korn.dumped, m.vel.x, m.vel.y, m.vel.z, tp.x, tp.y, tp.z, t.depth_now, d->asleep ? 1.f : 0.f, (float)gg::Soil::art_of(m.fill_col), m.g.cap }); // 34..47
	}
	// ---- Schaufel der Radlader
	int add_shovel(int uid, float w, float d, float cap) { int i = 0; while (i < (int)shovels.size() && shovels[i]->live) i++; if (i == (int)shovels.size()) shovels.emplace_back(); shovels[i].reset(new Shovel); shovels[i]->q.setup(w, d, cap, uid); shovels[i]->live = true; return i; }
	bool has(int i) const { return i >= 0 && i < (int)shovels.size() && shovels[i]->live; }
	void free_shovel(int i) { if (has(i)) { spill(shovels[i]->q.t); shovels[i]->live = false; } }
	// at: Schaufelboden hinten. Achsen: x = quer, y = nach oben, z = nach hinten
	PackedFloat32Array shovel(int i, Vector3 at, Basis b, float lift, float up, float dt) {
		if (!has(i)) return PackedFloat32Array(); gg::Scoop &q = shovels[i]->q; const gg::M3 r = sb(b); q.step(s, q.t.schaufel_pose(s3(at), r.x, r.z * -1.f, r.y, q.depth), lift, up, dt); const gg::Tool &t = q.t;
		return pack({ q.fill, t.korn.au, (float)gg::Soil::art_of(t.korn.col), t.drag, t.fn, t.rock ? 1.f : 0.f, (float)t.blocked, t.scrape, t.impact, q.wall.x, q.wall.y, q.wall.z, t.korn.spill, t.korn.col.r, t.korn.col.g, t.korn.col.b, (float)t.korn.dug, t.depth_now, (float)t.cells });
	}
	void fill_shovel(int i, float vol, float gold, int kind) { if (!has(i)) return; gg::Scoop &q = shovels[i]->q; spill(q.t); q.t.korn.stock(s, q.now, vol, kind_col(kind), gold); q.fill = vol; }
	// ---- Schild der Raupen
	int add_blade(float w, float h) { int i = 0; while (i < (int)dozers.size() && dozers[i]->live) i++; if (i == (int)dozers.size()) dozers.emplace_back(); dozers[i].reset(new Dozer); dozers[i]->b.w = w; dozers[i]->b.h = h; dozers[i]->live = true; return i; }
	void free_blade(int i) { if (i >= 0 && i < (int)dozers.size() && dozers[i]->live) { dozers[i]->b.release(s); dozers[i]->live = false; } }
	PackedFloat32Array blade(int i, Vector3 a, Vector3 b, Vector3 f, float dt) {
		if (i < 0 || i >= (int)dozers.size() || !dozers[i]->live) return PackedFloat32Array(); gg::Blade &d = dozers[i]->b; d.step(s, s3(a), s3(b), s3(f), dt);
		return pack({ d.pile, d.cut_n, d.up_n, d.rock ? 1.f : 0.f, (float)d.blocked, d.moved, d.speed, (float)d.total });
	}
	// ---- Mulden
	int add_bed(int uid, Vector3 size, float tail_wall, int tail, float piece) {
		int i = 0; while (i < (int)s.beds.size() && s.beds[i].owner >= 0) i++; if (i == (int)s.beds.size()) s.beds.emplace_back();
		gg::Bed &b = s.beds[i]; b = gg::Bed(); b.owner = uid; b.w = size.x; b.wall = size.y; b.l = size.z; b.tail_wall = tail_wall; b.tail = tail; b.piece = piece; const float c = std::max({ .16f, b.w / 20.f, b.l / 28.f }); b.nx = std::clamp((int)std::lround(b.w / c), 6, gg::Bed::MX); b.nz = std::clamp((int)std::lround(b.l / c), 6, gg::Bed::MZ); return i;
	}
	bool tub(int i) const { return i >= 0 && i < (int)s.beds.size() && s.beds[i].owner >= 0; }
	void free_bed(int i) { if (tub(i)) { gg::Bed &b = s.beds[i]; if (b.volume > 0) s.splat(b.pos.x, b.pos.z, b.volume, b.col, b.au); b.clear(); b.owner = -1; } }
	void set_bed(int i, Transform3D x, float tilt, Vector3 v) { if (tub(i)) { gg::Bed &b = s.beds[i]; b.pos = s3(x.origin); b.rot = sb(x.basis); b.tilt = tilt; b.vel = s3(v); } }
	// Menge, Gold, Art, Schwerpunkt, insgesamt ausgekippt, in Bewegung, seit dem letzten bed_heights verändert
	PackedFloat32Array bed(int i) const { if (!tub(i)) return PackedFloat32Array(); const gg::Bed &b = s.beds[i]; return pack({ b.volume, b.au, (float)gg::Soil::art_of(b.col), b.com.x, b.com.y, b.com.z, b.dumped, b.busy > 0 ? 1.f : 0.f, b.dirty ? 1.f : 0.f }); }
	PackedFloat32Array bed_heights(int i) { PackedFloat32Array r; if (!tub(i)) return r; gg::Bed &b = s.beds[i]; b.dirty = false; r.resize(b.nx * b.nz + 5); float *p = r.ptrw(); p[0] = b.nx; p[1] = b.nz; p[2] = b.col.r; p[3] = b.col.g; p[4] = b.col.b; std::memcpy(p + 5, b.h, b.nx * b.nz * 4); return r; }
	void fill_bed(int i, float vol, float gold, int kind) {
		if (!tub(i)) return; gg::Bed &b = s.beds[i]; b.clear(); if (vol <= 0) return; double w = 0; auto at = [&](int x, int z) { return std::max(.05f, 1 - .9f * std::max(std::fabs((x + .5f) / b.nx * 2 - 1), std::fabs((z + .5f) / b.nz * 2 - 1))); };
		for (int z = 0; z < b.nz; z++) for (int x = 0; x < b.nx; x++) w += at(x, z); for (int z = 0; z < b.nz; z++) for (int x = 0; x < b.nx; x++) { const float q = (float)(at(x, z) / w); b.add({ ((x + .5f) / b.nx - .5f) * b.w, 0, ((z + .5f) / b.nz - .5f) * b.l }, vol * q, gold * q, kind_col(kind)); } b.busy = 200;
	}
	// ---- Trichter der Waschanlage
	int add_bin() { s.bins.emplace_back(); return (int)s.bins.size() - 1; }
	void set_bin(int i, bool on, float a, float b, float c, float d, float rim, float room) { if (i < 0 || i >= (int)s.bins.size()) return; gg::Bin &q = s.bins[i]; q.on = on; q.x0 = a; q.z0 = b; q.x1 = c; q.z1 = d; q.rim = rim; q.room = room; }
	// Menge, Gold und Art seit dem letzten Abholen
	Vector3 take_bin(int i) { if (i < 0 || i >= (int)s.bins.size()) return Vector3(); gg::Bin &q = s.bins[i]; Vector3 r(q.vol, q.au, gg::Soil::art_of(q.col)); q.vol = q.au = 0; return r; }
	// ---- Grafik
	static Ref<Image> img(bool color, const float *hf, const uint8_t *cf) {
		PackedByteArray d; const int n = gg::RT * gg::RT * 4; if (color) { d.resize(n); std::memcpy(d.ptrw(), cf, n); } else { d.resize(n * 4); std::memcpy(d.ptrw(), hf, n * 4); }
		return Image::create_from_data(gg::RT, gg::RT, false, color ? Image::FORMAT_RGBA8 : Image::FORMAT_RGBAF, d);
	}
	TypedArray<Image> create_images(bool color, bool far_) const {
		TypedArray<Image> r; std::vector<float> hf(gg::RT * gg::RT * 4); std::vector<uint8_t> cf(gg::RT * gg::RT * 4); const int n = far_ ? gg::BN * gg::BN : gg::RN * gg::RN;
		for (int t = 0; t < n; t++) { s.export_tile(t, far_ ? gg::GF : 1, hf.data(), cf.data()); r.append(img(color, hf.data(), cf.data())); } return r;
	}
	void set_textures(RID h, RID c, RID hf, RID cf) { htex = h; ctex = c; hfar = hf; cfar = cf; }
	void redraw() { s.redraw(); }
	// Geänderte Kacheln hochladen, Kameranähe zuerst, begrenzt pro Bild. Gibt feine Kacheln zurück, grobe als -1 - t
	PackedInt32Array upload(Vector3 cam, int budget) {
		PackedInt32Array out; auto *rs = RenderingServer::get_singleton(); if (!htex.is_valid() || !rs) return out;
		static float hf[gg::RT * gg::RT * 4]; static uint8_t cf[gg::RT * gg::RT * 4]; static std::vector<std::pair<float, int>> q; q.clear();
		for (int t = 0; t < gg::RN * gg::RN; t++) if (s.dirty[t]) { float x = (t % gg::RN + .5f) * 8 - gg::HALF - cam.x, z = (t / gg::RN + .5f) * 8 - gg::HALF - cam.z; q.push_back({ x * x + z * z, t }); }
		const size_t n = std::min<size_t>(budget, q.size()); std::partial_sort(q.begin(), q.begin() + n, q.end());
		for (size_t i = 0; i < n; i++) { const int t = q[i].second; s.dirty[t] = 0; s.export_tile(t, 1, hf, cf); rs->texture_2d_update(htex, img(false, hf, cf), t); rs->texture_2d_update(ctex, img(true, hf, cf), t); out.append(t); }
		int far_ = std::max(1, budget / 4); for (int i = 0; i < gg::BN * gg::BN && far_ > 0; i++) { far_next = (far_next + 1) % (gg::BN * gg::BN); const int t = far_next; if (!s.coarse[t]) continue; s.coarse[t] = 0; s.export_tile(t, gg::GF, hf, cf); rs->texture_2d_update(hfar, img(false, hf, cf), t); rs->texture_2d_update(cfar, img(true, hf, cf), t); out.append(-1 - t); far_--; }
		return out;
	}
	int far_next = 0;
	Vector2 tile_bounds(int t) const { float a, b; s.bounds(t, 1, a, b); return Vector2(a, b); }
	Vector2 far_bounds(int t) const { float a, b; s.bounds(t, gg::GF, a, b); return Vector2(a, b); }
	void set_meshes(RID a, RID b, RID m) { mesh[0] = a; mesh[1] = b; marks_mesh = m; marks_dirty = moving = shown_moving = true; }
	Vector2i grain_room() const { return Vector2i(ROOM[0], ROOM[1]); }
	int mark_room() const { return MARKS; }
	// Körner, Brocken und Spuren zeichnen. f = Anteil des laufenden Physiktakts, damit alles so weich läuft wie die Maschinen. Ruht alles, wird nichts hochgeladen
	Vector2i draw(float f, Vector3 cam_) {
		auto *rs = RenderingServer::get_singleton(); if (!rs || !mesh[0].is_valid()) return Vector2i();
		if (marks_dirty) { marks_dirty = false; upload_marks(rs); }
		if (!moving && !shown_moving) return Vector2i(shown[0], shown[1]); shown_moving = moving; const V3 cam = s3(cam_);
		float *p[2]; for (int i = 0; i < 2; i++) { if (gbuf[i].size() != ROOM[i] * 16) gbuf[i].resize(ROOM[i] * 16); p[i] = gbuf[i].ptrw(); shown[i] = 0; }
		auto put = [&](int n, const V3 &at, const gg::M3 &r, float a, float b, float c, const gg::Col &q) {
			if (shown[n] >= ROOM[n]) return; shown[n]++; float *o = p[n]; p[n] += 16;
			o[0] = r.x.x * a; o[1] = r.y.x * b; o[2] = r.z.x * c; o[3] = at.x; o[4] = r.x.y * a; o[5] = r.y.y * b; o[6] = r.z.y * c; o[7] = at.y; o[8] = r.x.z * a; o[9] = r.y.z * b; o[10] = r.z.z * c; o[11] = at.z; o[12] = q.r; o[13] = q.g; o[14] = q.b; o[15] = 1;
		};
		// Ein Korn: unregelmäßiger Klumpen, dazu Krümel, die die Lücken füllen
		static const float DIR[5][3] = { { .92f, .30f, .1f }, { -.55f, .62f, .52f }, { -.2f, -.75f, .62f }, { .35f, -.35f, -.85f }, { -.62f, .15f, -.75f } };
		auto lump = [&](const V3 &at, const gg::Quat &q, float r, uint16_t id, const gg::Col &c, int crumbs) {
			const V3 e = at - cam; const float d2 = gg::dot(e, e); if (d2 > 70 * 70) return; if (d2 > 24 * 24) crumbs = 0; const gg::M3 b = q.mat(); auto u = [&](int n) { return (float)((id >> n) & 7) * (1.f / 7.f); };
			put(0, at, b, r * (.98f + .24f * u(0)), r * (.86f + .20f * u(3)), r * (.98f + .24f * u(6)), c); const gg::M3 b2{ b.y, b.z, b.x };
			for (int n = 0; n < crumbs; n++) { const float *d = DIR[n], z = r * (.24f + .34f * u(n * 2)); put(1, at + b.mul({ d[0], d[1], d[2] }) * (r * (.86f + .26f * u(n * 2 + 1))), b2, z, z * (.75f + .3f * u(n + 3)), z * (.8f + .4f * u(n + 1)), c); }
		};
		auto load = [&](const gg::Korn &q, bool still) { const float g = still ? 1.f : f; for (const gg::K &k : q.ks) lump(k.p0 + (k.p - k.p0) * g, gg::Quat::mix(k.q0, k.q, g), k.r, k.id, k.c, 4); };
		for (auto &d : diggers) if (d->m.live) load(d->m.tool.korn, d->asleep); for (auto &q : shovels) if (q->live) load(q->q.t.korn, false);
		for (const gg::Clod &c : s.clods) lump(c.p, c.q, c.r, c.id, c.c, 2);
		for (const gg::Grain &g : s.grains) { V3 at = g.p + g.v * ((f - 1) / 90.f); lump(at, gg::Quat::axis(V3{ .5f + g.spin * .01f, 1, .7f } * (g.spin * .7f + at.y * 3.f)), g.size * .45f, (uint16_t)(g.spin * 257), g.c, 0); }
		for (int i = 0; i < 2; i++) { if (shown[i]) rs->multimesh_set_buffer(mesh[i], gbuf[i]); rs->multimesh_set_visible_instances(mesh[i], shown[i]); } return Vector2i(shown[0], shown[1]);
	}
	void upload_marks(RenderingServer *rs) {
		mbuf.resize(MARKS * 12); float *p = mbuf.ptrw();
		for (const Mark &k : marks) {
			V3 n = k.n, x = gg::norm(gg::cross(k.f, n)), z = gg::cross(x, n) * -1.f; float l = k.life > 0 ? 1.f : 0.f, a = l * k.w;
			p[0] = x.x * a; p[1] = n.x * l; p[2] = z.x * l; p[3] = k.p.x + n.x * .012f; p[4] = x.y * a; p[5] = n.y * l; p[6] = z.y * l; p[7] = k.p.y + n.y * .012f; p[8] = x.z * a; p[9] = n.z * l; p[10] = z.z * l; p[11] = k.p.z + n.z * .012f; p += 12;
		}
		rs->multimesh_set_buffer(marks_mesh, mbuf);
	}
	// ---- Spielstand: nur veränderte Kacheln. Je Zelle Grabtiefe und lockere Schicht in 0,2 mm, Gold und Farbe
	static constexpr int CELLB = 12, TILEB = 4 + gg::TS * gg::TS * CELLB;
	PackedByteArray save_state() const {
		std::vector<int> l; for (int t = 0; t < gg::TN * gg::TN; t++) if (s.touched[t]) l.push_back(t);
		PackedByteArray d; d.resize(8 + (int64_t)l.size() * TILEB); uint8_t *p = d.ptrw(); uint32_t head[2] = { 0x31454747u, (uint32_t)l.size() }; std::memcpy(p, head, 8); p += 8;
		for (int t : l) {
			std::memcpy(p, &t, 4); p += 4; const int i0 = (t % gg::TN) * gg::TS, j0 = (t / gg::TN) * gg::TS;
			for (int j = 0; j < gg::TS; j++) for (int i = 0; i < gg::TS; i++) { const int k = gg::Soil::id(i0 + i, j0 + j); uint16_t a = (uint16_t)gg::clampf((s.orig[k] - s.solid[k]) * 5000 + .5f, 0, 65535), b = (uint16_t)gg::clampf(s.loose[k] * 5000 + .5f, 0, 65535); std::memcpy(p, &a, 2); std::memcpy(p + 2, &b, 2); std::memcpy(p + 4, &s.gold[k], 4); std::memcpy(p + 8, &s.rgba[k * 4], 4); p += CELLB; }
		}
		return d;
	}
	// Setzt voraus, dass dieselbe Karte frisch aufgebaut ist
	bool load_state(const PackedByteArray &d) {
		uint32_t head[2]; if (d.size() < 8) return false; const uint8_t *p = d.ptr(); std::memcpy(head, p, 8); if (head[0] != 0x31454747u || head[1] > gg::TN * gg::TN || d.size() != 8 + (int64_t)head[1] * TILEB) return false;
		s.reset(); wipe(); p += 8;
		for (uint32_t n = 0; n < head[1]; n++) {
			int t; std::memcpy(&t, p, 4); p += 4; if (t < 0 || t >= gg::TN * gg::TN) return false; s.touched[t] = 1; const int i0 = (t % gg::TN) * gg::TS, j0 = (t / gg::TN) * gg::TS;
			for (int j = 0; j < gg::TS; j++) for (int i = 0; i < gg::TS; i++) { const int k = gg::Soil::id(i0 + i, j0 + j); uint16_t a, b; float g; std::memcpy(&a, p, 2); std::memcpy(&b, p + 2, 2); std::memcpy(&g, p + 4, 4); std::memcpy(&s.rgba[k * 4], p + 8, 4); s.solid[k] = s.orig[k] - a * .0002f; s.loose[k] = b * .0002f; s.gold[k] = std::isfinite(g) && g > 0 && b > 0 ? g : 0.f; p += CELLB; }
		}
		s.redraw(); return true;
	}
};

extern "C" GDExtensionBool GDE_EXPORT goldgestein_init(GDExtensionInterfaceGetProcAddress a, const GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) {
	godot::GDExtensionBinding::InitObject o(a, l, r);
	o.register_initializer([](ModuleInitializationLevel lv) { if (lv == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(GGSoil); });
	o.register_terminator([](ModuleInitializationLevel) {});
	o.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return o.init();
}
