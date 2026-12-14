class_name SKTrackView
extends Node3D
## Grafik einer Strecke: glatte Fahrbahn (in Abschnitten zu ca. 48 m, damit Unsichtbares wegfällt),
## Seitenstreifen, Banden je Thema, Rampen, Lückenkanten, Gelände, Wasser, Startportal. Die Umgebung
## (Bäume, Häuser, Felsen …) baut SKScenery. Alles aus denselben Daten wie die Physik (SKWorld).

const CHUNK := 48
const ROAD_SEG := 10
const SHOULDER_SEG := 3

var track: SKTrack
var theme := "huegel"
var rng := RandomNumberGenerator.new()
var animated: Array[Node3D] = []      ## Windmühlenflügel u. a. (dreht SKScenery.animate)
var anim_data: Array[Dictionary] = []
var terrain_h := {}                    ## Vector2i → Höhe (für die Umgebung)
var terrain_step := 5.0
var terrain_origin := Vector2.ZERO
var terrain_size := Vector2i.ZERO
var stats := {"tris": 0, "nodes": 0}


func build(t: SKTrack) -> void:
	track = t
	theme = str(t.def["theme"])
	rng.seed = hash(t.id) + (7 if t.mirror else 0)
	name = "Strecke"
	for p in t.world.paths:
		_build_road(p)
		_build_edges(p)
		_build_ramps(p)
		_build_gap_edges(p)
	_build_start()
	if theme != "all":
		_build_terrain()
		_build_pillars()
	SKScenery.build(self)


func add_mesh(m: SKMesh, mat: Material, nm := "Teil", shadow := false) -> MeshInstance3D:
	if m.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m.commit(null, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	stats["tris"] += m.triangle_count()
	stats["nodes"] += 1
	return mi


# --- Fahrbahn ------------------------------------------------------------------------------------

## Querschnitt bei Abtastpunkt k: Liste der d-Werte (links nach rechts) und Art (0 Straße, 1 Streifen).
func _section_ds(p: SKPath, k: int) -> Array[float]:
	var el := p.edge_l[k]
	var er := p.edge_r[k]
	var w := p.hw[k]
	var ds: Array[float] = []
	for j in SHOULDER_SEG:
		ds.append(lerpf(-el, -w, float(j) / SHOULDER_SEG))
	for j in ROAD_SEG + 1:
		ds.append(lerpf(-w, w, float(j) / ROAD_SEG))
	for j in range(1, SHOULDER_SEG + 1):
		ds.append(lerpf(w, er, float(j) / SHOULDER_SEG))
	return ds


func _surface_point(p: SKPath, k: int, d: float) -> Vector3:
	var s := k * p.step
	var sf := track.world.surface(p, s, d)
	var z := sf.x if sf.w >= 0.0 else p.shoulder_z(s, d)
	# Rampen werden als eigene Körper gebaut
	for fi: int in p.features_at(s):
		var f: Dictionary = p.features[fi]
		if f["kind"] == "ramp" and d >= float(f["d0"]) and d <= float(f["d1"]):
			var x := p.s_delta(float(f["s0"]), s) / maxf(p.s_delta(float(f["s0"]), float(f["s1"])), 0.01)
			if x >= 0.0 and x <= 1.0:
				z -= float(f["h"]) * pow(x, 1.6)
	return p.P[k] + p.R[k] * d + p.U[k] * z


func _build_road(p: SKPath) -> void:
	var nk := p.n if p.closed else p.n - 1
	var c0 := 0
	var road_mat := SKArt.road(theme, track.length())
	var tlen := track.length()
	while c0 < nk:
		var c1 := mini(c0 + CHUNK, nk)
		var road := SKMesh.new()
		var sh := SKMesh.new()
		# Reihen von Ecken je Abtastpunkt; Lücken (kein Boden) auslassen
		var rows: Array = []
		for k in range(c0, c1 + 1):
			var kk := p._idx(k)
			rows.append(kk)
		var nds := SHOULDER_SEG * 2 + ROAD_SEG + 1
		for j in rows.size() - 1:
			var ka: int = rows[j]
			var kb: int = rows[j + 1]
			if p.no_floor[ka] != 0 or p.no_floor[kb] != 0:
				continue
			var da := _section_ds(p, ka)
			var db := _section_ds(p, kb)
			var sa := ka * p.step
			var sb := sa + p.step
			var va := fposmod(sa - track.start_s, tlen) if p.main_path else sa
			var vb := va + p.step
			for i in nds - 1:
				var a0 := _surface_point(p, ka, da[i])
				var a1 := _surface_point(p, ka, da[i + 1])
				var b0 := _surface_point(p, kb, db[i])
				var b1 := _surface_point(p, kb, db[i + 1])
				var is_road := i >= SHOULDER_SEG and i < SHOULDER_SEG + ROAD_SEG
				if is_road:
					var ua0 := da[i] / p.hw[ka]
					var ua1 := da[i + 1] / p.hw[ka]
					var ub0 := db[i] / p.hw[kb]
					var ub1 := db[i + 1] / p.hw[kb]
					var col := _road_tint(p, ka, da[i])
					var col2 := _road_tint(p, kb, db[i])
					_quad_uv(road, a0, a1, b1, b0, Vector2(ua0, va), Vector2(ua1, va), Vector2(ub1, vb), Vector2(ub0, vb),
						col, col2, p.U[ka], p.U[kb])
				else:
					var side_left := i < SHOULDER_SEG
					var surf := int(p.surf_l[ka] if side_left else p.surf_r[ka])
					var c := SKArt.surf_color(surf, theme)
					c = SKArt.vary(c, rng, 0.05)
					if p.tunnel[ka] != 0:
						c = SKMesh.shade(c, 0.55)
					_quad_flat_up(sh, a0, a1, b1, b0, c)
		add_mesh(road, road_mat, "Fahrbahn")
		add_mesh(sh, SKArt.terrain(), "Randstreifen")
		c0 = c1


## Viereck a0-a1 (quer) / b0-b1 (eine Reihe weiter), weich mit Normalen nach oben.
func _quad_uv(m: SKMesh, a0: Vector3, a1: Vector3, b1: Vector3, b0: Vector3, ua0: Vector2, ua1: Vector2,
		ub1: Vector2, ub0: Vector2, ca: Color, cb: Color, na: Vector3, nb: Vector3) -> void:
	var i0 := m.vert(a0, na, ca, ua0)
	var i1 := m.vert(a1, na, ca, ua1)
	var i2 := m.vert(b1, nb, cb, ub1)
	var i3 := m.vert(b0, nb, cb, ub0)
	# von oben gesehen: a0 (links hinten), a1 (rechts hinten), b1 (rechts vorn), b0 (links vorn)
	_tri_up(m, i0, i1, i2)
	_tri_up(m, i0, i2, i3)


func _tri_up(m: SKMesh, a: int, b: int, c: int) -> void:
	var n := (m.verts[b] - m.verts[a]).cross(m.verts[c] - m.verts[a])
	if n.dot(m.norms[a]) >= 0.0:
		m.tri_i(a, b, c)
	else:
		m.tri_i(a, c, b)


func _quad_flat_up(m: SKMesh, a0: Vector3, a1: Vector3, b1: Vector3, b0: Vector3, c: Color) -> void:
	var n := (a1 - a0).cross(b0 - a0)
	if n.y >= 0.0:
		m.fquad(a0, a1, b1, b0, c)
	else:
		m.fquad(a0, b0, b1, a1, c)


## Fahrbahnfarbe: leicht dunkler an den Rändern und im Tunnel (Umgebungsverdeckung).
func _road_tint(p: SKPath, k: int, d: float) -> Color:
	var f := 1.0 - 0.12 * smoothstep(0.75, 1.0, absf(d) / p.hw[k])
	if p.tunnel[k] != 0:
		f *= 0.55
	return Color(f, f, f)


## Turbofelder als leuchtende Pfeilfelder auf der Fahrbahn.
func _build_boost_pads(p: SKPath) -> void:
	var mesh := SKMesh.new()
	for f: Dictionary in p.features:
		if f["kind"] != "boost":
			continue
		var s0 := float(f["s0"])
		var s1 := float(f["s1"])
		var span := p.s_delta(s0, s1)
		var d0 := float(f["d0"])
		var d1 := float(f["d1"])
		var steps := maxi(2, int(span / 1.0))
		var base := Color(1.0, 0.55, 0.1)
		for j in steps:
			var sa := p.wrap_s(s0 + span * j / steps)
			var sb := p.wrap_s(s0 + span * (j + 1) / steps)
			var a0 := p.point(sa, d0, 0.035)
			var a1 := p.point(sa, d1, 0.035)
			var b0 := p.point(sb, d0, 0.035)
			var b1 := p.point(sb, d1, 0.035)
			mesh.fquad(a0, b0, b1, a1, SKMesh.glow(Color(0.95, 0.45, 0.08), 0.45))
		# Pfeile
		var dm := (d0 + d1) / 2.0
		var hwid := (d1 - d0) * 0.32
		for a in 3:
			var sa := p.wrap_s(s0 + span * (0.12 + a * 0.3))
			var sb := p.wrap_s(s0 + span * (0.12 + a * 0.3 + 0.22))
			var tip := p.point(sb, dm, 0.05)
			var l := p.point(sa, dm - hwid, 0.05)
			var r := p.point(sa, dm + hwid, 0.05)
			var lm := p.point(p.wrap_s(s0 + span * (0.12 + a * 0.3 + 0.1)), dm, 0.05)
			mesh.ftri_out(l, tip, lm, SKMesh.glow(Color(1.0, 0.92, 0.4), 0.85), p.up_at(sa))
			mesh.ftri_out(lm, tip, r, SKMesh.glow(Color(1.0, 0.92, 0.4), 0.85), p.up_at(sa))
	add_mesh(mesh, SKArt.lit(0.4, 0.5), "Turbofelder")


# --- Ränder: Banden, Abbruchkanten ------------------------------------------------------------------

## Rot-weiße Randsteine in Kurven (innen und außen), leicht erhaben.
func _build_curbs(p: SKPath) -> void:
	if theme == "all" or theme == "stadt":
		return
	var m := SKMesh.new()
	var red := Color(0.86, 0.16, 0.14) if theme != "wueste" else Color(0.9, 0.42, 0.18)
	var white := Color(0.95, 0.95, 0.93)
	for k in p.n:
		var kn := p._idx(k + 1)
		var kap := absf(p.kappa[k])
		if kap < 1.0 / 75.0 or p.no_floor[k] != 0 or p.no_floor[kn] != 0 or p.tunnel[k] != 0:
			continue
		var stripe := (k / 2) % 2 == 0
		var c := red if stripe else white
		for side: int in [-1, 1]:
			var wa := p.hw[k]
			var wb := p.hw[kn]
			var a0 := _surface_point(p, k, side * (wa - 0.35))
			var a1 := _surface_point(p, k, side * (wa + 0.9))
			var b0 := _surface_point(p, kn, side * (wb - 0.35))
			var b1 := _surface_point(p, kn, side * (wb + 0.9))
			var ua := p.U[k] * 0.07
			var ub := p.U[kn] * 0.07
			var am := _surface_point(p, k, side * (wa + 0.25)) + ua
			var bm := _surface_point(p, kn, side * (wb + 0.25)) + ub
			_quad_flat_up(m, a0 + p.U[k] * 0.01, am, bm, b0 + p.U[kn] * 0.01, c)
			_quad_flat_up(m, am, a1 + p.U[k] * 0.01, b1 + p.U[kn] * 0.01, bm, SKMesh.shade(c, 0.9))
	add_mesh(m, SKArt.lit(0.6, 0.3), "Randsteine")


func _build_edges(p: SKPath) -> void:
	_build_boost_pads(p)
	_build_curbs(p)
	var nk := p.n if p.closed else p.n - 1
	var c0 := 0
	while c0 < nk:
		var c1 := mini(c0 + CHUNK, nk)
		var m := SKMesh.new()
		var glow := SKMesh.new()
		for k in range(c0, c1):
			var ka := p._idx(k)
			var kb := p._idx(k + 1)
			for side: int in [-1, 1]:
				var wa := int(p.wall_l[ka] if side < 0 else p.wall_r[ka])
				var ea := p.edge_l[ka] if side < 0 else p.edge_r[ka]
				var eb := p.edge_l[kb] if side < 0 else p.edge_r[kb]
				var pa := _surface_point(p, ka, side * ea)
				var pb := _surface_point(p, kb, side * eb)
				var out_a := p.R[ka] * side
				var out_b := p.R[kb] * side
				# Außenkante des Streifens nach unten abschließen (Schürze)
				if p.no_floor[ka] == 0 and p.no_floor[kb] == 0:
					var depth := 1.6 if theme != "all" else 1.0
					var col := Color(0.38, 0.30, 0.22) if theme != "all" else Color(0.05, 0.08, 0.2)
					if theme == "stadt":
						col = Color(0.5, 0.5, 0.52)
					m.fquad_out(pa, pb, pb - p.U[kb] * depth, pa - p.U[ka] * depth, col, out_a + out_b)
					if theme == "all":
						# Unterseite der Bahn
						var ia := _surface_point(p, ka, -side * 0.0)
						m.fquad_out(pa - p.U[ka] * depth, pb - p.U[kb] * depth, p.P[kb] - p.U[kb] * depth,
							p.P[ka] - p.U[ka] * depth, Color(0.04, 0.06, 0.16), -p.U[ka])
				if wa == 1 and _wall_visible(p, ka, side):
					SKScenery.wall_segment(self, m, glow, p, ka, kb, side, pa, pb)
				elif wa == 0 and theme == "all" and p.no_floor[ka] == 0:
					var c := SKMesh.glow(Color(0.35, 0.95, 1.0) if side < 0 else Color(1.0, 0.4, 0.9), 1.0)
					glow.fquad_out(pa + p.U[ka] * 0.02, pb + p.U[kb] * 0.02, pb + p.U[kb] * 0.12, pa + p.U[ka] * 0.12, c, out_a)
		add_mesh(m, SKArt.lit(0.85, 0.2, 0.0, 0.25), "Rand")
		add_mesh(glow, SKArt.lit(0.5, 0.3), "Leuchtrand")
		c0 = c1


## Keine Bande, wo ein anderes Band anschließt.
func _wall_visible(p: SKPath, k: int, side: int) -> bool:
	if track.world.paths.size() <= 1:
		return true
	var e := p.edge_l[k] if side < 0 else p.edge_r[k]
	var probe := p.P[k] + p.R[k] * side * (e + 1.5) + p.U[k] * 0.3
	return not track.world.inside_any(probe, p.id)


## Turbo-Schanzen: Keil mit leuchtend orangener Oberseite und Pfeilen, Seitenwänden im Stil der Strecke
## und Lippe. Wer auffährt, bekommt Schub (SKKart._surface_boosts).
func _build_ramps(p: SKPath) -> void:
	var m := SKMesh.new()
	for f: Dictionary in p.features:
		if f["kind"] != "ramp":
			continue
		var s0 := float(f["s0"])
		var s1 := float(f["s1"])
		var span := p.s_delta(s0, s1)
		var d0 := float(f["d0"]) + 0.05
		var d1 := float(f["d1"]) - 0.05
		var h := float(f["h"])
		var steps := maxi(4, int(span / 0.8))
		var cols := [SKMesh.glow(Color(0.95, 0.45, 0.08), 0.45), SKMesh.glow(Color(0.85, 0.36, 0.06), 0.4)]
		var side_c := Color(0.62, 0.42, 0.25)
		match theme:
			"wueste":
				side_c = Color(0.62, 0.36, 0.24)
			"stadt":
				side_c = Color(0.55, 0.56, 0.58)
			"all":
				cols = [SKMesh.glow(Color(0.3, 0.9, 1.0), 0.6), SKMesh.glow(Color(0.9, 0.3, 1.0), 0.6)]
				side_c = SKMesh.glow(Color(0.25, 0.3, 0.6), 0.3)
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		var prev_lb := Vector3.ZERO
		var prev_rb := Vector3.ZERO
		for j in steps + 1:
			var x := float(j) / steps
			var s := p.wrap_s(s0 + span * x)
			var z := h * pow(x, 1.6)
			var l := p.point(s, d0, z + 0.02)
			var r := p.point(s, d1, z + 0.02)
			var lb := p.point(s, d0, 0.0)
			var rb := p.point(s, d1, 0.0)
			if j > 0:
				var c: Color = cols[(j / 2) % 2]
				m.fquad_out(prev_l, prev_r, r, l, c, p.up_at(s))
				m.fquad_out(prev_l, l, lb, prev_lb, SKMesh.shade(side_c, 0.8), -p.right_at(s))
				m.fquad_out(prev_r, r, rb, prev_rb, SKMesh.shade(side_c, 0.8), p.right_at(s))
			prev_l = l
			prev_r = r
			prev_lb = lb
			prev_rb = rb
		# Pfeile auf der Oberseite (folgen der Steigung)
		var arrow := SKMesh.glow(Color(1.0, 0.92, 0.4), 0.85) if theme != "all" else SKMesh.glow(Color(1.0, 1.0, 1.0), 0.9)
		for lane: float in [-0.5, 0.0, 0.5]:
			var dm := lerpf(d0, d1, 0.5 + lane * 0.62)
			var hwid := (d1 - d0) * 0.09
			for a in 2:
				var xa := 0.1 + a * 0.42
				var xb := xa + 0.3
				var xm := xa + 0.12
				var tip := p.point(p.wrap_s(s0 + span * xb), dm, h * pow(xb, 1.6) + 0.06)
				var lft := p.point(p.wrap_s(s0 + span * xa), dm - hwid, h * pow(xa, 1.6) + 0.06)
				var rgt := p.point(p.wrap_s(s0 + span * xa), dm + hwid, h * pow(xa, 1.6) + 0.06)
				var mid := p.point(p.wrap_s(s0 + span * xm), dm, h * pow(xm, 1.6) + 0.06)
				var nrm := p.up_at(p.wrap_s(s0 + span * xm))
				m.ftri_out(lft, tip, mid, arrow, nrm)
				m.ftri_out(mid, tip, rgt, arrow, nrm)
		# Lippe (senkrechte Front)
		m.fquad_out(prev_l, prev_r, prev_rb, prev_lb, SKMesh.shade(side_c, 0.6) if theme != "all" else SKMesh.glow(Color(0.3, 0.9, 1.0), 0.8),
			p.tan_at(s1))
	add_mesh(m, SKArt.lit(0.5, 0.4), "Schanzen")


## An Lücken: Stirnseiten der Fahrbahn nach unten.
func _build_gap_edges(p: SKPath) -> void:
	var m := SKMesh.new()
	for k in p.n:
		var kn := p._idx(k + 1)
		if p.no_floor[k] == p.no_floor[kn]:
			continue
		# Übergang: Kante bei der Seite mit Boden
		var kk := k if p.no_floor[k] == 0 else kn
		var dir := p.T[kk] * (1.0 if p.no_floor[k] == 0 else -1.0)
		var l := _surface_point(p, kk, -p.edge_l[kk])
		var r := _surface_point(p, kk, p.edge_r[kk])
		var depth := 2.5 if theme != "all" else 1.2
		var c := Color(0.42, 0.34, 0.26)
		if theme == "stadt":
			c = Color(0.62, 0.62, 0.6)
		elif theme == "all":
			c = SKMesh.glow(Color(0.3, 0.9, 1.0), 0.7)
		m.fquad_out(l, r, r - p.U[kk] * depth, l - p.U[kk] * depth, c, dir)
	add_mesh(m, SKArt.lit(0.9, 0.1), "Kanten")


# --- Start ---------------------------------------------------------------------------------------

func _build_start() -> void:
	var p := track.main()
	var s := track.start_s
	var m := SKMesh.new()
	var w := p.hw_at(s) + 1.5
	var up := p.up_at(s)
	var base_l := p.point(s, -w)
	var base_r := p.point(s, w)
	var t := p.tan_at(s)
	var post := Color(0.85, 0.86, 0.9) if theme != "all" else SKMesh.glow(Color(0.4, 0.9, 1.0), 0.6)
	var h := 7.0
	for b in [base_l, base_r]:
		m.fcyl(b + up * h / 2.0, up, 0.35, h, 8, post)
	var top_l := base_l + up * h
	var top_r := base_r + up * h
	var r := (top_r - top_l).normalized()
	var mid := (top_l + top_r) / 2.0
	var bw := top_l.distance_to(top_r)
	m.fbox(mid + up * 0.6, Vector3(bw + 1.2, 1.6, 0.5), Color(0.1, 0.12, 0.16), Basis(r, up, -t))
	# Schachbrett auf der Tafel
	var cells := 16
	for i in cells:
		for j in 2:
			var c := Color(0.95, 0.95, 0.95) if (i + j) % 2 == 0 else Color(0.08, 0.08, 0.1)
			var x0 := -bw / 2.0 + bw * i / cells
			var x1 := -bw / 2.0 + bw * (i + 1) / cells
			var y0 := 0.0 + j * 0.6
			var y1 := y0 + 0.6
			for face: float in [-1.0, 1.0]:
				var o := mid + up * 0.3 - t * face * 0.27
				var a := o + r * x0 + up * y0
				var b := o + r * x1 + up * y0
				var c2 := o + r * x1 + up * y1
				var d := o + r * x0 + up * y1
				m.fquad_out(a, b, c2, d, c, -t * face)
	add_mesh(m, SKArt.lit(0.5, 0.3), "Startportal")
	var lbl := Label3D.new()
	lbl.text = "STONECART"
	lbl.font_size = 96
	lbl.pixel_size = 0.012
	lbl.outline_size = 18
	lbl.modulate = Color(1.0, 0.86, 0.3)
	lbl.outline_modulate = Color(0.1, 0.05, 0.0)
	lbl.position = mid + up * 2.1 + t * 0.32
	lbl.basis = Basis(-r, up, t)
	lbl.double_sided = false
	add_child(lbl)
	var lbl2 := lbl.duplicate() as Label3D
	lbl2.position = mid + up * 2.1 - t * 0.32
	lbl2.basis = Basis(r, up, -t)
	add_child(lbl2)


# --- Gelände -------------------------------------------------------------------------------------

## Höhenfeld um die Strecke: nahe der Strecke unter dem Randstreifen, weiter weg Hügel (je Thema).
func _build_terrain() -> void:
	var p := track.main()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for k in range(0, p.n, 4):
		lo = lo.min(Vector2(p.P[k].x, p.P[k].z))
		hi = hi.max(Vector2(p.P[k].x, p.P[k].z))
	var margin := 150.0 if theme != "stadt" else 90.0
	lo -= Vector2(margin, margin)
	hi += Vector2(margin, margin)
	var st := terrain_step
	var nx := int((hi.x - lo.x) / st) + 1
	var nz := int((hi.y - lo.y) / st) + 1
	terrain_origin = lo
	terrain_size = Vector2i(nx, nz)
	# Nähe zur Strecke einstempeln: Abstand zum Rand, Fahrbahnhöhe dort
	var near_d := PackedFloat32Array()
	var near_h := PackedFloat32Array()
	near_d.resize(nx * nz)
	near_h.resize(nx * nz)
	near_d.fill(1e9)
	# niedrigste nahe Fahrbahn je Zelle: an Kreuzungen bleibt das Gelände unter der Brücke unten
	var low_d := PackedFloat32Array()
	var low_h := PackedFloat32Array()
	low_d.resize(nx * nz)
	low_h.resize(nx * nz)
	low_d.fill(1e9)
	low_h.fill(1e9)
	var reach := 60.0
	for pi in track.world.paths.size():
		var pp := track.world.paths[pi]
		for k in range(0, pp.n, 2):
			var c := pp.P[k]
			var e := maxf(pp.edge_l[k], pp.edge_r[k])
			var tunnel := pp.tunnel[k] != 0
			var r := e + reach
			var ix0 := int((c.x - r - lo.x) / st)
			var ix1 := int((c.x + r - lo.x) / st) + 1
			var iz0 := int((c.z - r - lo.y) / st)
			var iz1 := int((c.z + r - lo.y) / st) + 1
			for iz in range(maxi(iz0, 0), mini(iz1, nz)):
				for ix in range(maxi(ix0, 0), mini(ix1, nx)):
					var wx := lo.x + ix * st
					var wz := lo.y + iz * st
					var rel := Vector3(wx - c.x, 0.0, wz - c.z)
					var lat := absf(rel.dot(pp.R[k]))
					var along := absf(rel.dot(pp.T[k]))
					if along > 6.0:
						continue
					var side_e := pp.edge_l[k] if rel.dot(pp.R[k]) < 0.0 else pp.edge_r[k]
					var dist := lat - side_e
					var i := iz * nx + ix
					var road_y := c.y + pp.shoulder_z(k * pp.step, side_e) - 0.12
					if tunnel:
						road_y = c.y - 0.6
					if pp.no_floor[k] != 0:
						road_y = c.y - 4.0
					if dist < near_d[i]:
						near_d[i] = dist
						near_h[i] = road_y
					if dist < 10.0 and road_y < low_h[i]:
						low_h[i] = road_y
						low_d[i] = dist
	for i in nx * nz:
		if low_d[i] < 1e8 and near_h[i] - low_h[i] > 4.0:
			near_h[i] = low_h[i]
			near_d[i] = low_d[i]
	var hgt := PackedFloat32Array()
	hgt.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var i := iz * nx + ix
			var wx := lo.x + ix * st
			var wz := lo.y + iz * st
			var far := SKScenery.far_height(self, wx, wz)
			var dd := near_d[i]
			var hh: float
			if dd > 1e8:
				hh = far
			else:
				var base := near_h[i]
				if dd < 0.0:
					hh = base - 0.9 * clampf(-dd / 3.0, 0.0, 1.0)
				else:
					var blend := smoothstep(0.0, reach, dd)
					hh = lerpf(base + dd * 0.02, maxf(far, base - 2.0), blend)
			hgt[i] = hh
			terrain_h[Vector2i(ix, iz)] = hh
	# Netz in Kacheln zu 16 × 16 Zellen
	var tile := 16
	for tz in range(0, nz - 1, tile):
		for tx in range(0, nx - 1, tile):
			var m := SKMesh.new()
			for iz in range(tz, mini(tz + tile, nz - 1)):
				for ix in range(tx, mini(tx + tile, nx - 1)):
					var a := Vector3(lo.x + ix * st, hgt[iz * nx + ix], lo.y + iz * st)
					var b := Vector3(lo.x + (ix + 1) * st, hgt[iz * nx + ix + 1], lo.y + iz * st)
					var c := Vector3(lo.x + (ix + 1) * st, hgt[(iz + 1) * nx + ix + 1], lo.y + (iz + 1) * st)
					var d := Vector3(lo.x + ix * st, hgt[(iz + 1) * nx + ix], lo.y + (iz + 1) * st)
					var ca := SKScenery.ground_color(self, a, near_d[iz * nx + ix])
					var cc := SKScenery.ground_color(self, c, near_d[(iz + 1) * nx + ix + 1])
					if (ix + iz) % 2 == 0:
						_terrain_quad(m, a, b, c, d, ca, cc)
					else:
						_terrain_quad2(m, a, b, c, d, ca, cc)
			add_mesh(m, SKArt.terrain(), "Gelaende")


## Pfeiler unter frei stehenden Fahrbahnteilen (über Kreuzungen): an beiden Rändern, nie auf einer
## tieferen Fahrbahn.
func _build_pillars() -> void:
	var m := SKMesh.new()
	var col := Color(0.58, 0.55, 0.5)
	match theme:
		"wueste":
			col = Color(0.7, 0.42, 0.3)
		"stadt":
			col = Color(0.7, 0.7, 0.68)
	for p in track.world.paths:
		var k := 0
		while k < p.n:
			if p.no_floor[k] != 0 or p.tunnel[k] != 0:
				k += 1
				continue
			var placed := false
			for side: float in [-1.0, 1.0]:
				var e := p.edge_r[k] if side > 0.0 else p.edge_l[k]
				var q := p.P[k] + p.R[k] * side * (e - 0.8)
				var g := ground_at(q.x, q.z)
				var top := q.y - 0.5
				if top - g < 3.0 or _over_lower_road(q, top):
					continue
				m.fbox(Vector3(q.x, (top + g) / 2.0 - 0.5, q.z), Vector3(1.2, top - g + 1.0, 1.2), col, Basis(Vector3.UP, atan2(p.T[k].x, p.T[k].z)))
				m.fbox(Vector3(q.x, top - 0.3, q.z), Vector3(1.8, 0.6, 1.8), SKMesh.shade(col, 0.85), Basis(Vector3.UP, atan2(p.T[k].x, p.T[k].z)))
				placed = true
			k += int(14.0 / p.step) if placed else 2
	add_mesh(m, SKArt.lit(0.9, 0.1), "Pfeiler")


func _over_lower_road(q: Vector3, top: float) -> bool:
	var cell := Vector2i(floori(q.x / SKWorld.CELL), floori(q.z / SKWorld.CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var arr: PackedInt32Array = track.world.grid.get(cell + Vector2i(dx, dz), PackedInt32Array())
			for code in arr:
				var p := track.world.paths[code >> 20]
				var k := code & 0xFFFFF
				if p.P[k].y > top - 3.0:
					continue
				var rel := q - p.P[k]
				rel.y = 0.0
				if absf(rel.dot(p.T[k])) < p.step * 2.0 and absf(rel.dot(p.R[k])) < maxf(p.edge_l[k], p.edge_r[k]) + 1.5:
					return true
	return false


func _terrain_quad(m: SKMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cc: Color) -> void:
	_tri_y(m, a, c, b, ca.lerp(cc, 0.33))
	_tri_y(m, a, d, c, ca.lerp(cc, 0.66))


func _terrain_quad2(m: SKMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cc: Color) -> void:
	_tri_y(m, a, d, b, ca)
	_tri_y(m, b, d, c, cc)


func _tri_y(m: SKMesh, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.y >= 0.0:
		m.ftri(a, b, c, col)
	else:
		m.ftri(a, c, b, col)


## Geländehöhe an einer Weltstelle (aus dem Raster, bilinear).
func ground_at(x: float, z: float) -> float:
	if terrain_size == Vector2i.ZERO:
		return 0.0
	var fx := (x - terrain_origin.x) / terrain_step
	var fz := (z - terrain_origin.y) / terrain_step
	var ix := clampi(int(floorf(fx)), 0, terrain_size.x - 2)
	var iz := clampi(int(floorf(fz)), 0, terrain_size.y - 2)
	var tx := clampf(fx - ix, 0.0, 1.0)
	var tz := clampf(fz - iz, 0.0, 1.0)
	var h00: float = terrain_h.get(Vector2i(ix, iz), 0.0)
	var h10: float = terrain_h.get(Vector2i(ix + 1, iz), 0.0)
	var h01: float = terrain_h.get(Vector2i(ix, iz + 1), 0.0)
	var h11: float = terrain_h.get(Vector2i(ix + 1, iz + 1), 0.0)
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


## Abstand einer Weltstelle zum nächsten befahrbaren Rand (grob, für die Platzierung von Deko).
func track_clearance(pos: Vector3) -> float:
	var hit := SKWorld.Hit.new()
	var best := INF
	for p in track.world.paths:
		var cell := Vector2i(floori(pos.x / SKWorld.CELL), floori(pos.z / SKWorld.CELL))
		var arr: PackedInt32Array = track.world.grid.get(cell, PackedInt32Array())
		if arr.is_empty():
			continue
		for code in arr:
			if code >> 20 != p.id:
				continue
			var k := code & 0xFFFFF
			var rel := pos - p.P[k]
			rel.y = 0.0
			var lat := absf(rel.dot(p.R[k]))
			var e := maxf(p.edge_l[k], p.edge_r[k])
			best = minf(best, lat - e)
	if best == INF:
		return 500.0
	return best
