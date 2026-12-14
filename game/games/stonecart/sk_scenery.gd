class_name SKScenery
extends RefCounted
## Umgebung je Thema: Banden, Geländeform und -farbe, Bäume, Häuser, Felsen, Wasser, Tunnel, Wolken,
## Berge. Aufgerufen von SKTrackView. Gleicher Zufall = gleiche Strecke.

static var _noise: FastNoiseLite
static var _noise2: FastNoiseLite


static func _n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 0.006
		_noise.fractal_octaves = 3
		_noise.seed = 77
		_noise2 = FastNoiseLite.new()
		_noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise2.frequency = 0.03
		_noise2.seed = 91
	return _noise.get_noise_2d(x, z)


static func _n2(x: float, z: float) -> float:
	_n(0, 0)
	return _noise2.get_noise_2d(x, z)


# --- Gelände ---------------------------------------------------------------------------------------

static func far_height(v: SKTrackView, x: float, z: float) -> float:
	match v.theme:
		"wueste":
			return 2.0 + (_n(x, z) * 0.5 + 0.5) * 9.0 + _n2(x, z) * 1.2
		"stadt":
			return 0.0
	return 3.0 + (_n(x, z) * 0.5 + 0.5) * 11.0 + _n2(x, z) * 1.0


static func ground_color(v: SKTrackView, p: Vector3, near_d: float) -> Color:
	var a := _n2(p.x * 2.0, p.z * 2.0)
	match v.theme:
		"wueste":
			var sand := Color(0.88, 0.62, 0.42).lerp(Color(0.80, 0.50, 0.34), a * 0.5 + 0.5)
			if p.y > 9.0:
				sand = sand.lerp(Color(0.72, 0.40, 0.28), clampf((p.y - 9.0) / 6.0, 0.0, 0.7))
			return sand
		"stadt":
			return Color(0.42, 0.44, 0.46).lerp(Color(0.36, 0.52, 0.30), clampf(a * 0.8 + 0.3, 0.0, 1.0) * 0.6)
	var g := Color(0.40, 0.60, 0.30).lerp(Color(0.54, 0.68, 0.33), a * 0.5 + 0.5)
	var b := _n(p.x * 4.0 + 300.0, p.z * 4.0)
	if b > 0.25:
		g = g.lerp(Color(0.62, 0.70, 0.36), clampf((b - 0.25) * 2.0, 0.0, 0.5))
	if p.y > 10.0:
		g = g.lerp(Color(0.62, 0.70, 0.40), clampf((p.y - 10.0) / 8.0, 0.0, 0.6))
	if near_d > -1.0 and near_d < 2.5:
		g = SKMesh.shade(g, 0.92)
	return g


# --- Banden ----------------------------------------------------------------------------------------

## Bandenstück zwischen den Abtastpunkten ka und kb auf einer Seite (pa/pb = Rand auf dem Boden).
static func wall_segment(v: SKTrackView, m: SKMesh, glow: SKMesh, p: SKPath, ka: int, kb: int, side: int,
		pa: Vector3, pb: Vector3) -> void:
	var ua := p.U[ka]
	var ub := p.U[kb]
	var out := p.R[ka] * side
	match v.theme:
		"huegel":
			if p.tunnel[ka] != 0:
				return
			var bridge := (p.surf_l[ka] if side < 0 else p.surf_r[ka]) == SKPath.Surf.METAL
			var wood := Color(0.92, 0.92, 0.9) if bridge else Color(0.55, 0.40, 0.27)
			if ka % 3 == 0:
				m.fbox(pa + ua * 0.6, Vector3(0.18, 1.2, 0.18), SKMesh.shade(wood, 0.85), Basis(p.R[ka], ua, -p.T[ka]))
			for hgt in [0.45, 0.95]:
				m.fquad_out(pa + ua * hgt, pb + ub * hgt, pb + ub * (hgt + 0.14), pa + ua * (hgt + 0.14), wood, -out)
				m.fquad_out(pa + ua * hgt + out * 0.06, pb + ub * hgt + out * 0.06, pb + ub * (hgt + 0.14) + out * 0.06,
					pa + ua * (hgt + 0.14) + out * 0.06, SKMesh.shade(wood, 0.8), out)
				m.fquad_out(pa + ua * (hgt + 0.14), pb + ub * (hgt + 0.14), pb + ub * (hgt + 0.14) + out * 0.06,
					pa + ua * (hgt + 0.14) + out * 0.06, SKMesh.shade(wood, 1.08), ua)
		"wueste":
			if (p.surf_l[ka] if side < 0 else p.surf_r[ka]) == SKPath.Surf.STONE:
				# Brücke: Brüstung aus Sandstein mit Zinnen
				var stone := Color(0.86, 0.62, 0.44)
				m.fquad_out(pa, pb, pb + ub * 0.9, pa + ua * 0.9, stone, -out)
				m.fquad_out(pa + ua * 0.9, pb + ub * 0.9, pb + ub * 0.9 + out * 0.5, pa + ua * 0.9 + out * 0.5, SKMesh.shade(stone, 1.1), ua)
				m.fquad_out(pa + out * 0.5, pb + out * 0.5, pb + ub * 0.9 + out * 0.5, pa + ua * 0.9 + out * 0.5, SKMesh.shade(stone, 0.8), out)
				if ka % 4 == 0:
					m.fbox(pa + ua * 1.15 + out * 0.25, Vector3(0.5, 0.5, 0.7), SKMesh.shade(stone, 0.95), Basis(p.R[ka], ua, -p.T[ka]))
				return
			# Felswand: gezackt, Höhe nach Lage
			var s := ka * p.step
			var ha := 2.2 + absf(_n(pa.x * 3.0, pa.z * 3.0)) * 5.5
			var hb := 2.2 + absf(_n(pb.x * 3.0, pb.z * 3.0)) * 5.5
			var lean_a := out * (0.6 + _n2(pa.x, pa.z) * 0.8)
			var lean_b := out * (0.6 + _n2(pb.x, pb.z) * 0.8)
			var rc := Color(0.74, 0.40, 0.28).lerp(Color(0.84, 0.52, 0.34), _n2(s * 0.7, side * 9.0) * 0.5 + 0.5)
			var mid_a := pa + ua * (ha * 0.5) + lean_a * 0.6 + out * 0.4
			var mid_b := pb + ub * (hb * 0.5) + lean_b * 0.6 + out * 0.4
			m.fquad_out(pa, pb, mid_b, mid_a, rc, -out)
			m.fquad_out(mid_a, mid_b, pb + ub * hb + lean_b, pa + ua * ha + lean_a, SKMesh.shade(rc, 1.08), -out + ua * 0.3)
			m.fquad_out(pa + ua * ha + lean_a, pb + ub * hb + lean_b, pb + ub * hb + lean_b + out * 3.0,
				pa + ua * ha + lean_a + out * 3.0, Color(0.82, 0.58, 0.40), ua)
		"stadt":
			# Betonleitwand (Jersey-Profil) mit rostigem Geländer auf Hochstraßen
			var conc := Color(0.78, 0.77, 0.74)
			var prof := [Vector2(0.0, 0.0), Vector2(0.06, 0.25), Vector2(0.22, 0.55), Vector2(0.28, 0.9), Vector2(0.4, 0.9), Vector2(0.4, 0.0)]
			for i in prof.size() - 1:
				var a0: Vector2 = prof[i]
				var a1: Vector2 = prof[i + 1]
				var q0 := pa - out * 0.05 + out * a0.x + ua * a0.y
				var q1 := pa - out * 0.05 + out * a1.x + ua * a1.y
				var r0 := pb - out * 0.05 + out * a0.x + ub * a0.y
				var r1 := pb - out * 0.05 + out * a1.x + ub * a1.y
				var n := Vector3(-(a1.y - a0.y), 0, (a1.x - a0.x))
				var nrm := -out * (a1.y - a0.y) + ua * (a1.x - a0.x) * -1.0
				m.fquad_out(q0, r0, r1, q1, SKMesh.shade(conc, 0.85 + 0.05 * i), -out + ua * 0.2 if i < 3 else ua)
			var elevated := p.P[ka].y > 3.0
			if elevated:
				var rust := Color(0.80, 0.42, 0.20)
				if ka % 4 == 0:
					m.fcyl(pa + out * 0.2 + ua * 1.3, ua, 0.05, 0.8, 5, rust)
				m.fcyl((pa + pb) / 2.0 + out * 0.2 + ua * 1.7, (pb - pa).normalized(), 0.05, pa.distance_to(pb) + 0.02, 5, rust,
					Color(0, 0, 0, 0), false)
			if ka % 9 == 0 and _n2(pa.x * 5.0, pa.z * 5.0) > 0.1:
				# Ranken über der Wand
				m.fblob(pa + ua * 0.9 + out * 0.2, Vector3(0.7, 0.4, 0.5), Color(0.35, 0.62, 0.30), null, 0.0, Color(0, 0, 0, 0), false)
		"all":
			# Leuchtgeländer
			var col := SKMesh.glow(Color(0.35, 0.95, 1.0) if side < 0 else Color(1.0, 0.42, 0.9), 1.0)
			if ka % 6 == 0:
				m.fcyl(pa + ua * 0.45, ua, 0.06, 0.9, 5, Color(0.25, 0.3, 0.45))
			glow.fcyl((pa + pb) / 2.0 + ua * 0.9, (pb - pa).normalized(), 0.07, pa.distance_to(pb) + 0.01, 5, col, Color(0, 0, 0, 0), false)
			glow.fcyl((pa + pb) / 2.0 + ua * 0.45, (pb - pa).normalized(), 0.05, pa.distance_to(pb) + 0.01, 5, col, Color(0, 0, 0, 0), false)


# --- Aufbau je Thema -------------------------------------------------------------------------------

static func build(v: SKTrackView) -> void:
	match v.theme:
		"huegel":
			_hills(v)
		"wueste":
			_desert(v)
		"stadt":
			_city(v)
		"all":
			_space(v)


## Zufällige Plätze im Gelände mit Abstand zur Strecke zwischen min_c und max_c.
static func scatter(v: SKTrackView, count: int, min_c: float, max_c: float, tries_per := 6) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var lo := v.terrain_origin
	var size := Vector2(v.terrain_size) * v.terrain_step
	for i in count * tries_per:
		if out.size() >= count:
			break
		var x := lo.x + v.rng.randf() * size.x
		var z := lo.y + v.rng.randf() * size.y
		var p := Vector3(x, 0, z)
		var c := v.track_clearance(p)
		if c < min_c or c > max_c:
			continue
		p.y = v.ground_at(x, z)
		out.append(p)
	return out


static func _xf(p: Vector3, yaw: float, s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), p)


## Mehrere Varianten eines Modells verteilen.
static func _place_many(v: SKTrackView, keys: Array, pts: Array[Vector3], s_min: float, s_max: float, sink := 0.1,
		shadow := 0.0) -> void:
	var lists := {}
	for k: String in keys:
		lists[k] = [] as Array[Transform3D]
	var shadows: Array[Transform3D] = []
	for p in pts:
		var k: String = keys[v.rng.randi() % keys.size()]
		var sc := v.rng.randf_range(s_min, s_max)
		(lists[k] as Array[Transform3D]).append(_xf(p - Vector3(0, sink, 0), v.rng.randf() * TAU, sc))
		if shadow > 0.0:
			var r := shadow * sc
			shadows.append(Transform3D(Basis().scaled(Vector3(r, 1.0, r)), p + Vector3(0.6 * r * 0.3, 0.08, 0.4 * r * 0.3)))
	for k: String in keys:
		var arr: Array[Transform3D] = lists[k]
		SKProps.multi(v, SKProps.get_mesh(k), arr, k)
	if not shadows.is_empty():
		SKProps.multi(v, SKProps.get_mesh("schatten"), shadows, "Schatten")


## Wolken am Himmel und Berge am Horizont.
static func _sky_props(v: SKTrackView, mountains := true, clouds := 24) -> void:
	var c := Vector2(v.terrain_origin) + Vector2(v.terrain_size) * v.terrain_step * 0.5
	var lists := {"wolke_0": [] as Array[Transform3D], "wolke_1": [] as Array[Transform3D], "wolke_2": [] as Array[Transform3D]}
	for i in clouds:
		var a := v.rng.randf() * TAU
		var r := v.rng.randf_range(120.0, 420.0)
		var p := Vector3(c.x + cos(a) * r, v.rng.randf_range(70.0, 130.0), c.y + sin(a) * r)
		var k: String = ["wolke_0", "wolke_1", "wolke_2"][i % 3]
		(lists[k] as Array[Transform3D]).append(_xf(p, v.rng.randf() * TAU, v.rng.randf_range(1.0, 2.0)))
	for k: String in lists:
		SKProps.multi(v, SKProps.get_mesh(k), lists[k], k)
	if mountains:
		var ml: Array[Transform3D] = []
		var ml2: Array[Transform3D] = []
		var rad := maxf(v.terrain_size.x, v.terrain_size.y) * v.terrain_step * 0.5 + 220.0
		for i in 26:
			var a := TAU * i / 26.0 + v.rng.randf() * 0.15
			var p := Vector3(c.x + cos(a) * rad * v.rng.randf_range(1.0, 1.25), -10.0, c.y + sin(a) * rad * v.rng.randf_range(1.0, 1.25))
			if i % 3 == 0:
				ml2.append(_xf(p, v.rng.randf() * TAU, v.rng.randf_range(0.8, 1.2)))
			else:
				ml.append(_xf(p, v.rng.randf() * TAU, v.rng.randf_range(0.6, 1.0)))
		var k0 := "berg_0" if v.theme != "wueste" else "tafelberg_2"
		var k1 := "berg_1" if v.theme != "wueste" else "tafelberg_1"
		SKProps.multi(v, SKProps.get_mesh(k0), ml, "Berge")
		SKProps.multi(v, SKProps.get_mesh(k1), ml2, "Berge2")


## Tunnel: Gewölbe über der Fahrbahn, Lampen, Portale, Hügel darüber.
static func _tunnel(v: SKTrackView, p: SKPath, wall_col: Color, hill_col: Color) -> void:
	var k0 := -1
	var runs: Array[Vector2i] = []
	for k in p.n + 1:
		var kk := p._idx(k)
		var t := p.tunnel[kk] != 0 and k < p.n
		if t and k0 < 0:
			k0 = k
		elif not t and k0 >= 0:
			runs.append(Vector2i(k0, k - 1))
			k0 = -1
	for run in runs:
		var m := SKMesh.new()
		var lamps := SKMesh.new()
		var arch := 10
		for k in range(run.x, run.y):
			var ka := p._idx(k)
			var kb := p._idx(k + 1)
			var ea := maxf(p.edge_l[ka], p.edge_r[ka]) + 0.4
			var eb := maxf(p.edge_l[kb], p.edge_r[kb]) + 0.4
			var wall_h := 3.2
			for j in arch:
				var a0 := PI * j / arch
				var a1 := PI * (j + 1) / arch
				var qa0 := p.P[ka] + p.R[ka] * (cos(a0) * ea) + p.U[ka] * (wall_h + sin(a0) * ea * 0.45)
				var qa1 := p.P[ka] + p.R[ka] * (cos(a1) * ea) + p.U[ka] * (wall_h + sin(a1) * ea * 0.45)
				var qb0 := p.P[kb] + p.R[kb] * (cos(a0) * eb) + p.U[kb] * (wall_h + sin(a0) * eb * 0.45)
				var qb1 := p.P[kb] + p.R[kb] * (cos(a1) * eb) + p.U[kb] * (wall_h + sin(a1) * eb * 0.45)
				var c := SKMesh.shade(wall_col, 0.75 + 0.1 * sin(a0 * 3.0))
				m.fquad_out(qa0, qb0, qb1, qa1, c, -(qa0 + qa1) / 2.0 + p.P[ka] + p.U[ka] * wall_h)
			for side: float in [-1.0, 1.0]:
				var wa := p.P[ka] + p.R[ka] * side * ea
				var wb := p.P[kb] + p.R[kb] * side * eb
				m.fquad_out(wa, wb, wb + p.U[kb] * wall_h, wa + p.U[ka] * wall_h, SKMesh.shade(wall_col, 0.7), -p.R[ka] * side)
			if k % 10 == 0:
				for side: float in [-1.0, 1.0]:
					var lp := p.P[ka] + p.R[ka] * side * (ea - 0.3) + p.U[ka] * (wall_h + 0.4)
					lamps.fbox(lp, Vector3(0.3, 0.25, 1.6), SKMesh.glow(Color(1.0, 0.85, 0.55), 1.0), Basis(p.R[ka], p.U[ka], -p.T[ka]))
		v.add_mesh(m, SKArt.lit(0.95, 0.05), "Tunnel")
		v.add_mesh(lamps, SKArt.lit(0.5, 0.2), "Tunnellampen")
		# Hügel über dem Tunnel: Raster in Fahrbahnkoordinaten, an den Portalen senkrecht abgeschnitten
		var hill := SKMesh.new()
		var s0 := run.x * p.step
		var s1 := run.y * p.step
		var ds := 4.0
		var cols := 15
		var rows := int((s1 - s0) / ds) + 1
		var grid: Array = []
		for r in rows + 1:
			var s := minf(s0 + r * ds, s1)
			var row: Array[Vector3] = []
			var mid := (s0 + s1) / 2.0
			var half := maxf((s1 - s0) / 2.0, 1.0)
			var wid := 22.0 + 20.0 * clampf(1.0 - pow((s - mid) / half, 2.0), 0.0, 1.0)
			for c in cols + 1:
				var d := lerpf(-wid, wid, float(c) / cols)
				var bell := clampf(1.0 - pow(absf(d) / wid, 1.8), 0.0, 1.0)
				var h := 9.5 * bell + _n2(s, d) * 0.8
				var e := maxf(p.edge_at(s, -1), p.edge_at(s, 1))
				if absf(d) < e + 1.5:
					h = maxf(h, 8.2)
				row.append(p.point(s, d) + Vector3(0, h - 0.4, 0))
			grid.append(row)
		for r in rows:
			for c in cols:
				var a: Vector3 = grid[r][c]
				var b: Vector3 = grid[r][c + 1]
				var cc: Vector3 = grid[r + 1][c + 1]
				var d2: Vector3 = grid[r + 1][c]
				var col := hill_col.lerp(SKMesh.shade(hill_col, 1.12), _n2(a.x, a.z) * 0.5 + 0.5)
				hill.ftri_out(a, b, cc, col, Vector3.UP)
				hill.ftri_out(a, cc, d2, SKMesh.shade(col, 0.96), Vector3.UP)
		# Portale (Steinfassade mit Bogen)
		for end: int in [0, 1]:
			var s := s0 if end == 0 else s1
			var row: Array = grid[0] if end == 0 else grid[rows]
			var t := p.tan_at(s) * (-1.0 if end == 0 else 1.0)
			var e := maxf(p.edge_at(s, -1), p.edge_at(s, 1)) + 0.4
			var center := p.point(s, 0.0)
			var up := p.up_at(s)
			var rr := p.right_at(s)
			var stone := Color(0.62, 0.60, 0.56)
			for c in cols:
				var a: Vector3 = row[c]
				var b: Vector3 = row[c + 1]
				var da := lerpf(-22.0, 22.0, float(c) / cols)
				var db := lerpf(-22.0, 22.0, float(c + 1) / cols)
				var ga := p.point(s, da) - Vector3(0, 1.0, 0)
				var gb := p.point(s, db) - Vector3(0, 1.0, 0)
				# Öffnung aussparen: Fassade nur oberhalb des Bogens bzw. außerhalb
				var top_a := a
				var top_b := b
				var bot_a := ga
				var bot_b := gb
				if absf(da) < e and absf(db) < e:
					var ya := 3.2 + sqrt(maxf(e * e - da * da, 0.0)) * 0.45
					var yb := 3.2 + sqrt(maxf(e * e - db * db, 0.0)) * 0.45
					bot_a = center + rr * da + up * ya
					bot_b = center + rr * db + up * yb
				hill.fquad_out(bot_a, bot_b, top_b, top_a, stone, t)
			# Bogenring
			for j in 12:
				var a0 := PI * j / 12.0
				var a1 := PI * (j + 1) / 12.0
				var o0 := center + rr * cos(a0) * (e + 0.6) + up * (3.2 + sin(a0) * (e + 0.6) * 0.45) + t * 0.15
				var o1 := center + rr * cos(a1) * (e + 0.6) + up * (3.2 + sin(a1) * (e + 0.6) * 0.45) + t * 0.15
				var i0 := center + rr * cos(a0) * e + up * (3.2 + sin(a0) * e * 0.45) + t * 0.15
				var i1 := center + rr * cos(a1) * e + up * (3.2 + sin(a1) * e * 0.45) + t * 0.15
				hill.fquad_out(i0, i1, o1, o0, Color(0.5, 0.48, 0.45), t)
		v.add_mesh(hill, SKArt.lit(0.95, 0.1, 0.0, 0.3), "Tunnelhuegel")
		var tops: Array[Vector3] = []
		for i in 12:
			var r := 1 + v.rng.randi() % maxi(rows - 2, 1)
			var c := 2 + v.rng.randi() % (cols - 4)
			var q: Vector3 = grid[r][c]
			tops.append(q)
		_place_many(v, ["baum_rund_0", "tanne_0", "busch_0"], tops, 0.7, 1.2, 0.3, 2.5)


## Wasserfläche (Teich, Bach) als flaches Vieleck.
static func _water_poly(v: SKTrackView, pts: PackedVector3Array) -> void:
	var m := SKMesh.new()
	var c := Vector3.ZERO
	for q in pts:
		c += q
	c /= pts.size()
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		m.ftri_out(c, a, b, Color(1, 1, 1), Vector3.UP)
	var mi := v.add_mesh(m, SKArt.water(), "Wasser")


# --- 1: Hügel (Kieselwiesen) --------------------------------------------------------------------------

static func _hills(v: SKTrackView) -> void:
	var p := v.track.main()
	_tunnel(v, p, Color(0.66, 0.62, 0.56), Color(0.42, 0.66, 0.30))
	# Teich unter dem Sprung
	for w in v.track.water:
		var sm := p.wrap_s((w.x + w.y) / 2.0)
		var c := p.point(sm, 0.0)
		var y := minf(p.point(w.x, 0.0).y, p.point(p.wrap_s(w.y + 6.0), 0.0).y) - 1.4
		var t := p.tan_at(sm)
		t.y = 0.0
		t = t.normalized()
		var rt := Vector3(-t.z, 0.0, t.x)
		var poly := PackedVector3Array()
		for i in 20:
			var a := TAU * i / 20.0
			var r := 1.0 + _n2(cos(a) * 30.0, sin(a) * 30.0) * 0.15
			var q := c + t * cos(a) * 9.0 * r + rt * sin(a) * 26.0 * r
			poly.append(Vector3(q.x, y, q.z))
		_water_poly(v, poly)
		var reeds: Array[Transform3D] = []
		for i in 26:
			var a := v.rng.randf() * TAU
			var q := c + t * cos(a) * 9.5 + rt * sin(a) * 27.0
			q.y = y - 0.2
			if v.track_clearance(q) > 1.0:
				reeds.append(_xf(q, v.rng.randf() * TAU, v.rng.randf_range(0.8, 1.3)))
		SKProps.multi(v, SKProps.get_mesh("schilf"), reeds, "Schilf")
	# Bach unter der Brücke: quer zur Strecke
	_creek(v, p)
	# Bäume, Büsche, Blumen, Felsen, Gras
	_place_many(v, ["baum_rund_0", "baum_rund_1", "baum_rund_2"], scatter(v, 150, 6.0, 40.0), 0.8, 1.4, 0.3, 3.4)
	_place_many(v, ["baum_rund_0", "baum_rund_1", "baum_rund_2"], scatter(v, 220, 40.0, 1000.0), 0.9, 1.5, 0.3, 3.4)
	_place_many(v, ["tanne_0", "tanne_1"], scatter(v, 200, 14.0, 1000.0), 0.9, 1.6, 0.3, 2.8)
	_place_many(v, ["birke"], scatter(v, 40, 8.0, 60.0), 0.8, 1.2, 0.3, 2.0)
	_place_many(v, ["busch_0", "busch_1"], scatter(v, 180, 3.0, 50.0), 0.8, 1.5, 0.2, 1.2)
	_place_many(v, ["blumen_0", "blumen_1", "blumen_2", "blumen_3"], scatter(v, 420, 1.5, 45.0, 4), 0.9, 1.6, 0.05)
	_place_many(v, ["gras"], scatter(v, 900, 0.8, 30.0, 3), 0.8, 1.6, 0.02)
	_place_many(v, ["fels_0", "fels_1", "fels_2"], scatter(v, 70, 5.0, 1000.0), 0.6, 1.5, 0.4)
	# Dorf an der Startgeraden (rechts) und Tribüne (links)
	var ss := v.track.start_s
	var houses: Array = [[18.0, 1], [-25.0, 0], [-70.0, 2], [55.0, 0], [-110.0, 1]]
	for h: Array in houses:
		var s := p.wrap_s(ss + float(h[0]))
		var e := p.edge_at(s, 1)
		var q := p.point(s, e + 14.0)
		q.y = v.ground_at(q.x, q.z)
		var key := "haus_%d" % int(h[1])
		var mi := MeshInstance3D.new()
		mi.mesh = SKProps.get_mesh(key)
		var face := -p.right_at(s)
		mi.transform = Transform3D(Basis.looking_at(-face, Vector3.UP), q)
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		v.add_child(mi)
	var st := MeshInstance3D.new()
	st.mesh = SKProps.get_mesh("zuschauer")
	var s_st := p.wrap_s(ss + 6.0)
	var q_st := p.point(s_st, -p.edge_at(s_st, -1) - 4.5)
	q_st.y = v.ground_at(q_st.x, q_st.z) + 0.1
	var rgt := p.right_at(s_st)
	st.transform = Transform3D(Basis(p.tan_at(s_st), Vector3.UP, -rgt).orthonormalized(), q_st)
	st.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	v.add_child(st)
	# Fahnen entlang der Startgeraden
	var flags: Array[Transform3D] = []
	for i in 10:
		for side: float in [-1.0, 1.0]:
			var s := p.wrap_s(ss - 50.0 + i * 12.0)
			var q := p.point(s, side * (p.edge_at(s, int(side)) + 1.2))
			q.y = v.ground_at(q.x, q.z)
			flags.append(_xf(q, atan2(p.tan_at(s).x, p.tan_at(s).z), 1.0))
	SKProps.multi(v, SKProps.get_mesh("fahne"), flags, "Fahnen")
	# Windmühle auf dem Hügel am Scheitel
	var s_m := p.s_of_u(5.2)
	var q_m := p.point(s_m, -p.edge_at(s_m, -1) - 26.0)
	q_m.y = v.ground_at(q_m.x, q_m.z) - 0.3
	var mill := MeshInstance3D.new()
	mill.mesh = SKProps.get_mesh("muehle")
	var to_track := (p.point(s_m, 0.0) - q_m)
	to_track.y = 0.0
	var mb := Basis.looking_at(to_track.normalized(), Vector3.UP)
	mill.transform = Transform3D(mb, q_m)
	v.add_child(mill)
	var blades := MeshInstance3D.new()
	blades.mesh = SKProps.get_mesh("muehle_fluegel")
	blades.transform = Transform3D(mb, q_m + mb * Vector3(0, 11.3, -3.5))
	blades.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	v.add_child(blades)
	v.animated.append(blades)
	v.anim_data.append({"kind": "spin_z", "speed": 0.6, "basis": mb})
	# Heuballen auf den Seitenstreifen (Hindernisse)
	var bales: Array[Transform3D] = []
	for u in [3.4, 8.5, 12.2, 12.5, 18.6]:
		var s := p.s_of_u(u)
		var side := -1.0 if int(u * 10) % 2 == 0 else 1.0
		var d := side * (p.hw_at(s) + 3.5)
		var q := p.point(s, d)
		bales.append(Transform3D(Basis(Vector3.UP, atan2(p.tan_at(s).x, p.tan_at(s).z)), q))
		v.track.world.add_obstacle(q.x, q.z, 1.0, q.y - 1.0, q.y + 1.5)
	SKProps.multi(v, SKProps.get_mesh("heuballen"), bales, "Heuballen")
	_sky_props(v)


## Bach quer unter der Brücke (Brückenabschnitt = Untergrund METAL).
static func _creek(v: SKTrackView, p: SKPath) -> void:
	var k_mid := -1
	for k in p.n:
		if p.surf_l[k] == SKPath.Surf.METAL:
			k_mid = k
			break
	if k_mid < 0:
		return
	# Mitte des Brückenabschnitts
	var k1 := k_mid
	while p.surf_l[p._idx(k1 + 1)] == SKPath.Surf.METAL and k1 - k_mid < 200:
		k1 += 1
	var kc := p._idx((k_mid + k1) / 2)
	var c := p.P[kc]
	var dir := p.R[kc]
	dir.y = 0.0
	dir = dir.normalized()
	var along := p.T[kc]
	along.y = 0.0
	along = along.normalized()
	var y := c.y - 2.6
	# Bachbett absenken (Gelände) – einfache Wasserfläche und Uferkiesel
	var poly := PackedVector3Array()
	var half := 4.5
	var length := 140.0
	poly.append(c - dir * length / 2.0 - along * half + Vector3(0, -c.y + y, 0))
	poly.append(c + dir * length / 2.0 - along * half + Vector3(0, -c.y + y, 0))
	poly.append(c + dir * length / 2.0 + along * half + Vector3(0, -c.y + y, 0))
	poly.append(c - dir * length / 2.0 + along * half + Vector3(0, -c.y + y, 0))
	_water_poly(v, poly)
	# Gelände-Höhen im Bachbett nachträglich absenken (für Deko-Platzierung)
	# Brückenpfeiler
	var m := SKMesh.new()
	for k in range(k_mid, k1, 6):
		var kk := p._idx(k)
		for side: float in [-1.0, 1.0]:
			var q := p.P[kk] + p.R[kk] * side * (p.edge_r[kk] - 0.3)
			m.fbox(q - Vector3(0, 2.2, 0), Vector3(0.6, 4.4, 0.6), Color(0.55, 0.42, 0.30))
	for k in range(k_mid, k1):
		var kk := p._idx(k)
		var kn := p._idx(k + 1)
		var a := p.P[kk] - p.U[kk] * 0.3
		var b := p.P[kn] - p.U[kn] * 0.3
		var e := p.edge_r[kk]
		m.fquad_out(a - p.R[kk] * e, b - p.R[kn] * e, b + p.R[kn] * e, a + p.R[kk] * e, Color(0.42, 0.30, 0.22), Vector3.DOWN)
	v.add_mesh(m, SKArt.lit(0.9, 0.1), "Bruecke")
	var stones: Array[Transform3D] = []
	for i in 30:
		var t := v.rng.randf_range(-length / 2.0, length / 2.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var q := c + dir * t + along * side * (half + v.rng.randf_range(-0.5, 0.8))
		q.y = y + 0.1
		stones.append(_xf(q, v.rng.randf() * TAU, v.rng.randf_range(0.25, 0.5)))
	SKProps.multi(v, SKProps.get_mesh("fels_0"), stones, "Uferkiesel")


# --- 2: Wüste (Rotfels-Schlucht) ------------------------------------------------------------------

static func _desert(v: SKTrackView) -> void:
	var p := v.track.main()
	_place_many(v, ["kaktus_0", "kaktus_1"], scatter(v, 160, 3.5, 1000.0), 0.8, 1.4, 0.2, 1.2)
	_place_many(v, ["strauch_trocken"], scatter(v, 200, 1.5, 80.0), 0.8, 1.6, 0.1)
	_place_many(v, ["steppenlaeufer"], scatter(v, 40, 2.0, 40.0), 0.7, 1.3, -0.1)
	_place_many(v, ["rotfels_0", "rotfels_1", "rotfels_2"], scatter(v, 130, 4.0, 1000.0), 0.7, 2.4, 0.5)
	_place_many(v, ["tafelberg_0", "tafelberg_1", "tafelberg_2"], scatter(v, 16, 40.0, 1000.0, 20), 0.8, 1.3, 1.0)
	_place_many(v, ["wasserturm"], scatter(v, 3, 10.0, 40.0, 40), 1.0, 1.1, 0.1, 3.0)
	_place_many(v, ["wegweiser"], scatter(v, 6, 2.0, 6.0, 40), 1.0, 1.1, 0.1)
	_rock_arch(v, p, p.s_of_u(16.2))
	_rock_arch(v, p, p.s_of_u(3.0))
	_sky_props(v, true, 8)


## Natürlicher Felsbogen über der Fahrbahn.
static func _rock_arch(v: SKTrackView, p: SKPath, s: float) -> void:
	var m := SKMesh.new()
	var c := p.pos_at(s)
	var r := p.right_at(s)
	r.y = 0.0
	r = r.normalized()
	var span := maxf(p.edge_at(s, -1), p.edge_at(s, 1)) + 4.0
	var g := v.ground_at(c.x, c.z)
	for layer in 2:
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 15:
			var a := PI * i / 14.0
			var q := c + r * cos(a) * span + Vector3.UP * (sin(a) * (span * 0.75 + 6.0))
			if i == 0 or i == 14:
				q.y = minf(q.y, g - 1.0)
			path.append(q + p.tan_at(s) * (layer * 1.6 - 0.8))
			radii.append(lerpf(3.0, 1.8, sin(a)) * (1.0 if layer == 0 else 0.8))
		var cols := PackedColorArray([Color(0.74, 0.40, 0.27), Color(0.82, 0.48, 0.3), Color(0.66, 0.34, 0.24)])
		m.tube(path, radii, cols, 7, true, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s)
	for i in 6:
		var a2 := rng.randf_range(0.2, PI - 0.2)
		var q2 := c + r * cos(a2) * span + Vector3.UP * (sin(a2) * (span * 0.75 + 6.0) + 1.5)
		m.fblob(q2, Vector3(1.4, 1.0, 1.4), Color(0.78, 0.44, 0.3), rng, 0.3)
	v.add_mesh(m, SKArt.lit(0.95, 0.08), "Felsbogen")


# --- 3: Stadt (Rankenstadt) -------------------------------------------------------------------------

## Überwucherte Großstadt: Hochhäuser mit blauen Fenstern, Moos und Ranken, Autowracks, Laternen, Ampeln,
## Schutt, Bäume aus den Ritzen, ferne Skyline am Horizont.
static func _city(v: SKTrackView) -> void:
	var keys := ["hochhaus_0", "hochhaus_1", "hochhaus_2", "hochhaus_3"]
	var half := {"hochhaus_0": Vector2(7.5, 6.5), "hochhaus_1": Vector2(6.5, 6.5), "hochhaus_2": Vector2(9.0, 7.5), "hochhaus_3": Vector2(5.5, 5.5)}
	var lists := {}
	for k: String in keys:
		lists[k] = [] as Array[Transform3D]
	var placed: Array[Vector3] = []
	for p in scatter(v, 260, 12.0, 1000.0, 3):
		if lists.values().reduce(func(acc: int, a: Array) -> int: return acc + a.size(), 0) >= 64:
			break
		var k: String = keys[v.rng.randi() % keys.size()]
		var hs: Vector2 = half[k]
		var yaw := float(v.rng.randi() % 4) * PI / 2.0 + 0.12
		var ok := true
		var b := Basis(Vector3.UP, yaw)
		for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2.ZERO]:
			var q := p + b * Vector3(corner.x * hs.x, 0, corner.y * hs.y)
			if v.track_clearance(q) < 4.0:
				ok = false
				break
		for o in placed:
			if Vector2(o.x - p.x, o.z - p.z).length() < 19.0:
				ok = false
				break
		if not ok:
			continue
		placed.append(p)
		var sc := v.rng.randf_range(0.85, 1.15)
		(lists[k] as Array[Transform3D]).append(Transform3D(b.scaled(Vector3(1, sc, 1)), p - Vector3(0, 0.5, 0)))
	for k: String in keys:
		SKProps.multi(v, SKProps.get_mesh(k), lists[k], k)
	_place_many(v, ["auto_0", "auto_1", "auto_2"], scatter(v, 34, 1.0, 14.0, 10), 1.0, 1.0, 0.05, 2.2)
	_place_many(v, ["schutt"], scatter(v, 40, 1.0, 30.0, 8), 0.8, 1.6, 0.2)
	_place_many(v, ["baum_rund_0", "baum_rund_1", "busch_0", "busch_1"], scatter(v, 150, 2.0, 60.0, 8), 0.7, 1.4, 0.2, 2.0)
	_place_many(v, ["gras"], scatter(v, 160, 0.5, 20.0, 6), 0.8, 1.4, 0.05)
	# Laternen und Ampeln am Rand, zur Strecke gedreht
	var p := v.track.main()
	var lamps: Array[Transform3D] = []
	var lights: Array[Transform3D] = []
	var s := 15.0
	var i := 0
	while s < p.length:
		var side := -1 if i % 2 == 0 else 1
		var e := p.edge_at(s, side)
		var q := p.point(s, side * (e + 1.6))
		if v.track_clearance(q) > 0.8 and p.tunnel[int(s / p.step) % p.n] == 0 and absf(q.y - v.ground_at(q.x, q.z)) < 1.0:
			var r := p.right_at(s)
			var yaw := atan2(-r.x * side, -r.z * side) + PI / 2.0
			var xf := Transform3D(Basis(Vector3.UP, yaw + PI), q - Vector3(0, 0.1, 0))
			if i % 5 == 4:
				lights.append(xf)
			else:
				lamps.append(xf)
		s += 34.0
		i += 1
	SKProps.multi(v, SKProps.get_mesh("laterne"), lamps, "Laternen")
	SKProps.multi(v, SKProps.get_mesh("ampel"), lights, "Ampeln")
	# Skyline am Horizont statt Bergen
	var c := Vector2(v.terrain_origin) + Vector2(v.terrain_size) * v.terrain_step * 0.5
	var rad := maxf(v.terrain_size.x, v.terrain_size.y) * v.terrain_step * 0.5 + 60.0
	var sk0: Array[Transform3D] = []
	var sk1: Array[Transform3D] = []
	for j in 22:
		var a := TAU * j / 22.0
		var pos := Vector3(c.x + cos(a) * rad, -1.0, c.y + sin(a) * rad)
		var xf := Transform3D(Basis.looking_at(Vector3(c.x, 0, c.y) - pos, Vector3.UP).scaled(Vector3(1, v.rng.randf_range(0.8, 1.3), 1)), pos)
		if j % 2 == 0:
			sk0.append(xf)
		else:
			sk1.append(xf)
	SKProps.multi(v, SKProps.get_mesh("skyline_0"), sk0, "Skyline")
	SKProps.multi(v, SKProps.get_mesh("skyline_1"), sk1, "Skyline2")
	_sky_props(v, false, 26)


# --- 4: All (Sternenbahn) -------------------------------------------------------------------------------

## Planet in der Wendel (mit Ring), ferne Planeten, Dyson-Ringe um die Sonne, Asteroidengürtel, Raumstation
## am Start, leuchtende Sternentore über der Bahn.
static func _space(v: SKTrackView) -> void:
	var p := v.track.main()
	var mir := -1.0 if v.track.mirror else 1.0
	# Planet in der Wendel
	var planet := MeshInstance3D.new()
	var pm := SKMesh.new()
	var band := func(q: Vector3) -> Color:
		var y := q.y
		var b := sin(y * 9.0 + sin(atan2(q.z, q.x) * 3.0) * 0.6) * 0.5 + 0.5
		return Color(0.86, 0.52, 0.32).lerp(Color(0.96, 0.82, 0.6), b).lerp(Color(0.7, 0.36, 0.3), clampf(absf(y) - 0.7, 0.0, 1.0))
	pm.ellipsoid(Vector3.ZERO, Vector3(26, 25, 26), Color.WHITE, Basis.IDENTITY, 40, 24, band)
	planet.mesh = pm.commit(null, SKArt.lit(0.7, 0.2, 0.4))
	planet.position = Vector3(-140.0 * mir, 14.0, -55.0)
	planet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	v.add_child(planet)
	v.animated.append(planet)
	v.anim_data.append({"kind": "spin_y", "speed": 0.05, "basis": Basis.IDENTITY})
	var ring := SKMesh.new()
	var rb := Basis(Vector3.RIGHT, 0.32)
	ring.lathe(Vector3.ZERO, PackedVector2Array([Vector2(29.0, 0.0), Vector2(33.5, 0.0)]),
		PackedColorArray([SKMesh.glow(Color(0.95, 0.85, 0.65), 0.25)]), rb, 64, false, false)
	ring.lathe(Vector3.ZERO, PackedVector2Array([Vector2(33.5, -0.01), Vector2(29.0, -0.01)]),
		PackedColorArray([SKMesh.glow(Color(0.85, 0.75, 0.55), 0.2)]), rb, 64, false, false)
	v.add_mesh(ring, SKArt.lit(0.9, 0.0), "Planetenring").position = planet.position
	# ferne Planeten
	var far := SKMesh.new()
	far.ellipsoid(Vector3(520 * mir, 160, -620), Vector3(90, 90, 90), Color(0.35, 0.55, 0.95), Basis.IDENTITY, 28, 16)
	far.ellipsoid(Vector3(-700 * mir, -120, 300), Vector3(60, 60, 60), Color(0.62, 0.86, 0.6), Basis.IDENTITY, 24, 14)
	far.ellipsoid(Vector3(240 * mir, -260, 760), Vector3(140, 140, 140), Color(0.78, 0.4, 0.62), Basis.IDENTITY, 32, 18)
	far.lathe(Vector3(520 * mir, 160, -620), PackedVector2Array([Vector2(110, 0), Vector2(150, 0)]),
		PackedColorArray([SKMesh.glow(Color(0.7, 0.85, 1.0), 0.3)]), Basis(Vector3.FORWARD, 0.4) * Basis(Vector3.RIGHT, 0.2), 48, false, false)
	v.add_mesh(far, SKArt.lit(1.0, 0.0, 0.35), "Ferne Planeten")
	# Dyson-Ringe (Orbitwerk) um die ferne Sonne
	var sun_c := Vector3(900 * mir, 420, -1100)
	var dy := SKMesh.new()
	for k in 3:
		var circ := PackedVector3Array()
		var bb := Basis(Vector3.RIGHT, 0.5 + k * 0.6) * Basis(Vector3.UP, k * 1.1)
		for i in 65:
			var a := TAU * i / 64.0
			circ.append(sun_c + bb * Vector3(cos(a) * (220.0 + k * 40.0), 0, sin(a) * (220.0 + k * 40.0)))
		dy.tube(circ, PackedFloat32Array([3.0]), PackedColorArray([SKMesh.glow(Color(1.0, 0.8, 0.45), 0.7)]), 6, false, false)
	dy.ellipsoid(sun_c, Vector3(70, 70, 70), SKMesh.glow(Color(1.0, 0.9, 0.6), 1.0), Basis.IDENTITY, 24, 14)
	v.add_mesh(dy, SKArt.lit(1.0, 0.0), "Dyson-Ringe")
	# Asteroidengürtel
	var ast: Array[Transform3D] = []
	var rng := v.rng
	var cnt := 0
	while ast.size() < 170 and cnt < 2000:
		cnt += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(80.0, 380.0)
		var q := Vector3(cos(a) * r - 60.0 * mir, rng.randf_range(-70.0, 60.0), sin(a) * r)
		var sc := rng.randf_range(1.0, 7.0)
		if v.track_clearance(q) < 14.0 + sc * 1.5 or q.distance_to(planet.position) < 40.0:
			continue
		if _near_road_y(p, q, 18.0 + sc):
			continue
		ast.append(Transform3D(Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), q))
	SKProps.multi(v, SKHazardArt.asteroid(), ast, "Asteroiden")
	# Raumstation neben dem Start (dreht sich), Sonnensegel
	var st_s := v.track.start_s
	var st_pos := p.point(st_s, -(p.edge_at(st_s, -1) + 46.0), 22.0)
	var station := MeshInstance3D.new()
	station.mesh = SKProps.get_mesh("station")
	station.position = st_pos
	station.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	v.add_child(station)
	v.animated.append(station)
	v.anim_data.append({"kind": "spin_y", "speed": 0.12, "basis": Basis(Vector3.FORWARD, 0.25)})
	var sails: Array[Transform3D] = []
	sails.append(Transform3D(Basis(Vector3.UP, 0.4), st_pos + Vector3(0, 30.0, 0)))
	sails.append(Transform3D(Basis(Vector3.UP, 1.2), p.point(p.wrap_s(st_s + 420.0), 70.0, 30.0)))
	SKProps.multi(v, SKProps.get_mesh("segel"), sails, "Sonnensegel")
	# Sternentore über der Bahn
	var gates := SKMesh.new()
	var gs := [60.0, 250.0, 470.0, 700.0, 900.0]
	for j in gs.size():
		var s := p.wrap_s(st_s + float(gs[j]))
		var k := int(s / p.step) % p.n
		if p.no_floor[k] != 0:
			continue
		var cpos := p.point(s, 0.0, 0.0)
		var rr := p.right_at(s)
		var uu := p.up_at(s)
		var hw := maxf(p.edge_at(s, -1), p.edge_at(s, 1)) + 2.5
		var circ := PackedVector3Array()
		for i in 25:
			var a := PI * i / 24.0
			circ.append(cpos + rr * cos(a) * hw + uu * sin(a) * hw * 0.8)
		var col := SKMesh.glow(Color(0.3, 0.95, 1.0) if j % 2 == 0 else Color(1.0, 0.35, 0.9), 0.9)
		gates.tube(circ, PackedFloat32Array([0.45]), PackedColorArray([col]), 8, true, true)
	v.add_mesh(gates, SKArt.lit(0.5, 0.4), "Sternentore")


static func _near_road_y(p: SKPath, q: Vector3, dist: float) -> bool:
	for k in range(0, p.n, 6):
		if p.P[k].distance_squared_to(q) < dist * dist:
			return true
	return false


## Bewegte Teile der Umgebung (Windmühle …), je Bild.
static func animate(v: SKTrackView, t: float) -> void:
	for i in v.animated.size():
		var n := v.animated[i]
		var d: Dictionary = v.anim_data[i]
		match str(d["kind"]):
			"spin_z":
				var b: Basis = d["basis"]
				n.basis = b * Basis(Vector3.BACK, t * float(d["speed"]))
			"spin_y":
				var b2: Basis = d["basis"]
				n.basis = b2 * Basis(Vector3.UP, t * float(d["speed"]))
