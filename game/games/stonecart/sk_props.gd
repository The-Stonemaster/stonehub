class_name SKProps
extends RefCounted
## Modelle der Umgebung (facettiert, Low Poly mit Details), einmal gebaut und zwischengespeichert.
## Alle Modelle stehen auf y = 0 und schauen nach −z.

static var _cache := {}


static func get_mesh(key: String) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var m := SKMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var mat: Material = SKArt.lit(0.9, 0.15)
	match key:
		"baum_rund_0", "baum_rund_1", "baum_rund_2":
			_tree_round(m, rng, int(key.right(1)))
		"tanne_0", "tanne_1":
			_pine(m, rng, int(key.right(1)))
		"birke":
			_birch(m, rng)
		"busch_0", "busch_1":
			_bush(m, rng, int(key.right(1)))
		"fels_0", "fels_1", "fels_2":
			_rock(m, rng, int(key.right(1)), Color(0.58, 0.57, 0.55))
		"rotfels_0", "rotfels_1", "rotfels_2":
			_rock(m, rng, int(key.right(1)), Color(0.74, 0.40, 0.28))
		"blumen_0", "blumen_1", "blumen_2", "blumen_3":
			_flowers(m, rng, int(key.right(1)))
		"gras":
			_grass(m, rng)
		"heuballen":
			_haybale(m)
		"haus_0", "haus_1", "haus_2":
			_cottage(m, rng, int(key.right(1)))
		"muehle":
			_mill_body(m)
		"muehle_fluegel":
			_mill_blades(m)
		"wolke_0", "wolke_1", "wolke_2":
			_cloud(m, rng, int(key.right(1)))
			mat = SKArt.lit(1.0, 0.0, 0.25)
		"berg_0", "berg_1":
			_mountain(m, rng, int(key.right(1)))
		"kaktus_0", "kaktus_1":
			_cactus(m, rng, int(key.right(1)))
		"strauch_trocken":
			_dry_bush(m, rng)
		"tafelberg_0", "tafelberg_1", "tafelberg_2":
			_mesa(m, rng, int(key.right(1)))
		"zuschauer":
			_spectators(m, rng)
		"fahne":
			_flag(m)
		"schilf":
			_reeds(m, rng)
		"schatten":
			_shadow_disc(m)
			mat = SKArt.unshaded()
		_:
			var more := SKPropsMore.build(key, m, rng)
			if more != null:
				mat = more
	var mesh := m.commit(null, mat)
	_cache[key] = mesh
	return mesh


static func clear_cache() -> void:
	_cache.clear()


# --- Hügel ---------------------------------------------------------------------------------------

static func _tree_round(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var trunk := Color(0.45, 0.32, 0.22)
	var leaf: Array[Color] = [Color(0.30, 0.58, 0.24), Color(0.38, 0.64, 0.26), Color(0.46, 0.66, 0.22)]
	var lc := leaf[v % 3]
	var h := 3.2 + v * 0.5
	m.fcone(Vector3.ZERO, Vector3.UP, 0.32, 0.2, h, 7, trunk)
	# zwei Äste
	m.fcyl(Vector3(0.45, h * 0.62, 0.0), Vector3(1, 1.2, 0).normalized(), 0.1, 1.2, 5, trunk)
	m.fcyl(Vector3(-0.35, h * 0.7, 0.2), Vector3(-1, 1.3, 0.4).normalized(), 0.09, 1.0, 5, trunk)
	var dark := SKMesh.shade(lc, 0.72)
	m.fblob(Vector3(0, h + 1.2, 0), Vector3(2.4, 2.0, 2.4), lc, rng, 0.12, dark)
	m.fblob(Vector3(1.3, h + 0.5, 0.4), Vector3(1.5, 1.3, 1.5), SKMesh.shade(lc, 1.05), rng, 0.12, dark)
	m.fblob(Vector3(-1.2, h + 0.6, -0.5), Vector3(1.6, 1.4, 1.5), SKMesh.shade(lc, 0.96), rng, 0.12, dark)
	m.fblob(Vector3(0.2, h + 2.4, -0.3), Vector3(1.4, 1.2, 1.4), SKMesh.shade(lc, 1.1), rng, 0.1, dark)
	if v == 2:
		# Äpfel
		for i in 6:
			var a := rng.randf() * TAU
			m.fblob(Vector3(cos(a) * 2.2, h + 0.8 + rng.randf() * 1.4, sin(a) * 2.2), Vector3(0.16, 0.16, 0.16),
				Color(0.86, 0.18, 0.15), null, 0.0, Color(0, 0, 0, 0), false)


static func _pine(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var trunk := Color(0.40, 0.28, 0.20)
	var c := Color(0.20, 0.44, 0.28) if v == 0 else Color(0.24, 0.50, 0.30)
	m.fcone(Vector3.ZERO, Vector3.UP, 0.3, 0.18, 2.0, 6, trunk)
	var y := 1.4
	var r := 2.4
	for i in 4:
		m.fcone(Vector3(0, y, 0), Vector3.UP, r, 0.0, 2.6 - i * 0.2, 8, SKMesh.shade(c, 1.0 + i * 0.06),
			Color(0, 0, 0, 0), rng.randf() * 0.5, true)
		y += 1.5
		r *= 0.76


static func _birch(m: SKMesh, rng: RandomNumberGenerator) -> void:
	var bark := Color(0.92, 0.92, 0.88)
	m.fcone(Vector3.ZERO, Vector3.UP, 0.22, 0.12, 6.0, 6, bark)
	for i in 5:
		var y := 0.8 + i * 1.1
		m.fbox(Vector3(0, y, 0), Vector3(0.46, 0.12, 0.46), Color(0.2, 0.2, 0.2), Basis(Vector3.UP, rng.randf() * TAU))
	var lc := Color(0.55, 0.74, 0.30)
	m.fblob(Vector3(0, 6.3, 0), Vector3(1.6, 2.2, 1.6), lc, rng, 0.15, SKMesh.shade(lc, 0.75))
	m.fblob(Vector3(0.8, 5.2, 0.3), Vector3(1.0, 1.4, 1.0), SKMesh.shade(lc, 1.05), rng, 0.15, SKMesh.shade(lc, 0.75))


static func _bush(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var c := Color(0.32, 0.56, 0.24) if v == 0 else Color(0.40, 0.60, 0.26)
	for i in 3:
		var a := TAU * i / 3.0 + rng.randf()
		m.fblob(Vector3(cos(a) * 0.5, 0.55, sin(a) * 0.5), Vector3(0.8, 0.65, 0.8), SKMesh.shade(c, 0.9 + i * 0.07),
			rng, 0.15, SKMesh.shade(c, 0.7), false)
	if v == 1:
		for i in 7:
			var a := rng.randf() * TAU
			m.fblob(Vector3(cos(a) * 0.9, 0.5 + rng.randf() * 0.6, sin(a) * 0.9), Vector3(0.12, 0.12, 0.12),
				Color(0.95, 0.4, 0.6) if i % 2 == 0 else Color(1.0, 0.95, 0.5), null, 0.0, Color(0, 0, 0, 0), false)


static func _rock(m: SKMesh, rng: RandomNumberGenerator, v: int, c: Color) -> void:
	var sizes: Array[Vector3] = [Vector3(1.6, 1.1, 1.3), Vector3(1.0, 1.4, 0.9), Vector3(2.4, 1.3, 2.0)]
	var s := sizes[v]
	m.fblob(Vector3(0, s.y * 0.6, 0), s, c, rng, 0.22, SKMesh.shade(c, 0.7), v != 1)
	if v == 2:
		m.fblob(Vector3(1.6, 0.4, 0.8), Vector3(0.8, 0.6, 0.7), SKMesh.shade(c, 1.05), rng, 0.2, SKMesh.shade(c, 0.7), false)


static func _flowers(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var cols: Array[Color] = [Color(0.98, 0.95, 0.4), Color(0.95, 0.45, 0.65), Color(0.98, 0.98, 0.98), Color(0.55, 0.55, 0.98)]
	var c := cols[v % 4]
	var stem := Color(0.30, 0.55, 0.22)
	for i in 7:
		var p := Vector3(rng.randf_range(-1.2, 1.2), 0.0, rng.randf_range(-1.2, 1.2))
		var h := rng.randf_range(0.25, 0.45)
		m.ftri2(p + Vector3(-0.03, 0, 0), p + Vector3(0.03, 0, 0), p + Vector3(0, h, 0), stem)
		var top := p + Vector3(0, h, 0)
		for k in 4:
			var a := TAU * k / 4.0 + rng.randf()
			var o := Vector3(cos(a), 0, sin(a)) * 0.09
			m.ftri2(top, top + o + Vector3(0, 0.03, 0), top + o.rotated(Vector3.UP, 0.8) + Vector3(0, 0.01, 0), c)
		m.fblob(top + Vector3(0, 0.02, 0), Vector3(0.03, 0.03, 0.03), Color(1.0, 0.75, 0.2), null, 0.0, Color(0, 0, 0, 0), false)


static func _grass(m: SKMesh, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var p := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
		var a := rng.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * 0.06
		var lean := Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))
		m.ftri2(p - o, p + o, p + lean + Vector3(0, rng.randf_range(0.35, 0.6), 0),
			Color(0.36, 0.62, 0.26).lerp(Color(0.55, 0.72, 0.3), rng.randf()))


static func _haybale(m: SKMesh) -> void:
	var c := Color(0.86, 0.72, 0.36)
	m.fcyl(Vector3(0, 0.75, 0), Vector3.RIGHT, 0.75, 1.3, 12, c, Color(0.78, 0.62, 0.30))
	for x in [-0.4, 0.4]:
		m.fcyl(Vector3(x, 0.75, 0), Vector3.RIGHT, 0.77, 0.06, 12, Color(0.55, 0.40, 0.22), Color(0, 0, 0, 0), false)


static func _cottage(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var wall_cols: Array[Color] = [Color(0.95, 0.90, 0.80), Color(0.88, 0.80, 0.66), Color(0.92, 0.86, 0.86)]
	var roof_cols: Array[Color] = [Color(0.72, 0.30, 0.22), Color(0.36, 0.42, 0.55), Color(0.62, 0.40, 0.22)]
	var wc := wall_cols[v]
	var rc := roof_cols[v]
	var w := 6.0 + v
	var d := 5.0
	var h := 3.4
	# Sockel und Wände
	m.faabb(Vector3(-w / 2 - 0.15, 0, -d / 2 - 0.15), Vector3(w / 2 + 0.15, 0.5, d / 2 + 0.15), Color(0.55, 0.52, 0.48))
	m.faabb(Vector3(-w / 2, 0.5, -d / 2), Vector3(w / 2, h, d / 2), wc)
	# Fachwerk
	var beam := Color(0.36, 0.24, 0.16)
	for x in [-w / 2, -w / 6, w / 6, w / 2]:
		m.faabb(Vector3(x - 0.1, 0.5, -d / 2 - 0.05), Vector3(x + 0.1, h, -d / 2 + 0.02), beam)
		m.faabb(Vector3(x - 0.1, 0.5, d / 2 - 0.02), Vector3(x + 0.1, h, d / 2 + 0.05), beam)
	m.faabb(Vector3(-w / 2, h - 0.2, -d / 2 - 0.06), Vector3(w / 2, h, d / 2 + 0.06), beam)
	# Dach (Satteldach)
	var ro := 0.6
	var top := h + 2.6
	var a := Vector3(-w / 2 - ro, h - 0.1, -d / 2 - ro)
	var b := Vector3(w / 2 + ro, h - 0.1, -d / 2 - ro)
	var c := Vector3(w / 2 + ro, top, 0)
	var dd := Vector3(-w / 2 - ro, top, 0)
	m.fquad_out(a, b, c, dd, rc, Vector3(0, 1, -1))
	var a2 := Vector3(-w / 2 - ro, h - 0.1, d / 2 + ro)
	var b2 := Vector3(w / 2 + ro, h - 0.1, d / 2 + ro)
	m.fquad_out(a2, b2, c, dd, SKMesh.shade(rc, 0.85), Vector3(0, 1, 1))
	# Giebel
	m.ftri_out(Vector3(-w / 2, h, -d / 2), Vector3(-w / 2, h, d / 2), Vector3(-w / 2, top - 0.3, 0), wc, Vector3.LEFT)
	m.ftri_out(Vector3(w / 2, h, -d / 2), Vector3(w / 2, h, d / 2), Vector3(w / 2, top - 0.3, 0), wc, Vector3.RIGHT)
	# Fenster mit Läden, Tür
	var glass := SKMesh.glow(Color(0.98, 0.86, 0.5), 0.35)
	for x in [-w / 3, w / 3]:
		m.faabb(Vector3(x - 0.55, 1.5, -d / 2 - 0.06), Vector3(x + 0.55, 2.5, -d / 2 - 0.01), glass)
		m.faabb(Vector3(x - 0.95, 1.45, -d / 2 - 0.08), Vector3(x - 0.6, 2.55, -d / 2 - 0.02), Color(0.25, 0.48, 0.32))
		m.faabb(Vector3(x + 0.6, 1.45, -d / 2 - 0.08), Vector3(x + 0.95, 2.55, -d / 2 - 0.02), Color(0.25, 0.48, 0.32))
		m.faabb(Vector3(x - 0.6, 1.35, -d / 2 - 0.3), Vector3(x + 0.6, 1.45, -d / 2 - 0.02), Color(0.45, 0.3, 0.2))
		for k in 3:
			m.fblob(Vector3(x - 0.35 + k * 0.35, 1.55, -d / 2 - 0.2), Vector3(0.16, 0.12, 0.12),
				[Color(0.95, 0.3, 0.35), Color(0.98, 0.85, 0.3), Color(0.9, 0.5, 0.9)][k], null, 0.0, Color(0, 0, 0, 0), false)
	m.faabb(Vector3(-0.6, 0.5, -d / 2 - 0.06), Vector3(0.6, 2.3, -d / 2 - 0.01), Color(0.42, 0.26, 0.16))
	m.fblob(Vector3(0.38, 1.4, -d / 2 - 0.1), Vector3(0.06, 0.06, 0.06), Color(0.9, 0.78, 0.3), null, 0, Color(0, 0, 0, 0), false)
	# Schornstein
	m.faabb(Vector3(w / 4 - 0.4, h + 1.0, -0.6), Vector3(w / 4 + 0.4, top + 0.9, 0.2), Color(0.62, 0.36, 0.30))
	m.faabb(Vector3(w / 4 - 0.5, top + 0.9, -0.7), Vector3(w / 4 + 0.5, top + 1.1, 0.3), Color(0.45, 0.42, 0.40))


static func _mill_body(m: SKMesh) -> void:
	var wc := Color(0.93, 0.90, 0.84)
	m.fcone(Vector3.ZERO, Vector3.UP, 3.4, 2.4, 11.0, 10, wc)
	m.fcone(Vector3(0, 11.0, 0), Vector3.UP, 2.8, 0.0, 3.4, 10, Color(0.55, 0.30, 0.22))
	m.faabb(Vector3(-0.8, 0, -3.5), Vector3(0.8, 2.6, -2.9), Color(0.42, 0.26, 0.16))
	for y in [4.0, 7.5]:
		m.faabb(Vector3(-0.5, y, -3.1), Vector3(0.5, y + 1.1, -2.65 + (y - 4.0) * 0.1), SKMesh.glow(Color(0.98, 0.86, 0.5), 0.3))
	# Galerie
	m.fcyl(Vector3(0, 3.2, 0), Vector3.UP, 3.6, 0.25, 12, Color(0.5, 0.36, 0.24))
	m.fcyl(Vector3(0, 11.3, -2.6), Vector3.FORWARD, 0.45, 1.6, 8, Color(0.35, 0.25, 0.18))


static func _mill_blades(m: SKMesh) -> void:
	var wood := Color(0.48, 0.34, 0.22)
	var sail := Color(0.96, 0.94, 0.88)
	m.fblob(Vector3.ZERO, Vector3(0.55, 0.55, 0.55), wood, null, 0.0, Color(0, 0, 0, 0), false)
	for i in 4:
		var a := TAU * i / 4.0
		var dir := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0)
		m.fbox(dir * 4.8, Vector3(0.25, 9.0, 0.2), wood, Basis(side, dir, Vector3.BACK))
		var p0 := dir * 1.2 + side * 0.15
		var p1 := dir * 8.8 + side * 0.15
		var p2 := dir * 8.8 + side * 1.6
		var p3 := dir * 1.6 + side * 1.4
		m.fquad_out(p0, p1, p2, p3, sail, Vector3.BACK)
		m.fquad_out(p0, p1, p2, p3, SKMesh.shade(sail, 0.85), Vector3.FORWARD)


static func _cloud(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var c := Color(0.98, 0.98, 1.0)
	var under := Color(0.78, 0.84, 0.95)
	var n := 5 + v * 2
	for i in n:
		var x := (float(i) / (n - 1) - 0.5) * (14.0 + v * 6.0)
		var r := (1.0 - absf(float(i) / (n - 1) - 0.5) * 1.2) * (5.0 + v)
		m.fblob(Vector3(x, r * 0.35 + rng.randf() * 1.5, rng.randf_range(-2.0, 2.0)), Vector3(r, r * 0.75, r * 0.8), c, rng, 0.12, under)


static func _mountain(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var c := Color(0.48, 0.58, 0.52) if v == 0 else Color(0.56, 0.60, 0.62)
	var snow := Color(0.95, 0.96, 0.98)
	var h := 70.0 + v * 30.0
	var r := 90.0 + v * 30.0
	var seg := 9
	var top := Vector3(rng.randf_range(-10, 10), h, rng.randf_range(-10, 10))
	var ring: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for i in seg:
		var a := TAU * i / seg
		var rr := r * rng.randf_range(0.8, 1.15)
		ring.append(Vector3(cos(a) * rr, 0, sin(a) * rr))
		mid.append(Vector3(cos(a + 0.3) * rr * 0.45, h * rng.randf_range(0.5, 0.65), sin(a + 0.3) * rr * 0.45))
	for i in seg:
		var j := (i + 1) % seg
		m.ftri_out(ring[i], ring[j], mid[i], c, ring[i] + ring[j])
		m.ftri_out(ring[j], mid[j], mid[i], SKMesh.shade(c, 0.92), ring[j] + mid[i])
		m.ftri_out(mid[i], mid[j], top, snow if v == 1 else SKMesh.shade(c, 1.1), mid[i] + mid[j])


# --- Wüste ---------------------------------------------------------------------------------------

static func _cactus(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var c := Color(0.30, 0.55, 0.30)
	var h := 4.2 + v * 1.2
	m.fcyl(Vector3(0, h / 2, 0), Vector3.UP, 0.42, h, 8, c, SKMesh.shade(c, 1.1))
	m.fblob(Vector3(0, h, 0), Vector3(0.42, 0.3, 0.42), SKMesh.shade(c, 1.1), null, 0.0, Color(0, 0, 0, 0), false)
	for side: float in [-1.0, 1.0]:
		if v == 0 and side > 0:
			continue
		var y := h * rng.randf_range(0.35, 0.55)
		var x := side * 0.9
		m.fcyl(Vector3(side * 0.6, y, 0), Vector3.RIGHT, 0.28, 0.9, 7, c)
		m.fcyl(Vector3(x + side * 0.1, y + 0.9, 0), Vector3.UP, 0.3, 1.9, 7, c)
		m.fblob(Vector3(x + side * 0.1, y + 1.85, 0), Vector3(0.3, 0.22, 0.3), SKMesh.shade(c, 1.1), null, 0, Color(0, 0, 0, 0), false)
	if v == 1:
		m.fblob(Vector3(0, h + 0.25, 0), Vector3(0.2, 0.15, 0.2), Color(0.98, 0.45, 0.55), null, 0, Color(0, 0, 0, 0), false)


static func _dry_bush(m: SKMesh, rng: RandomNumberGenerator) -> void:
	var c := Color(0.62, 0.52, 0.32)
	for i in 9:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a) * 0.8, rng.randf_range(0.6, 1.2), sin(a) * 0.8).normalized()
		m.fcyl(dir * 0.5, dir, 0.04, 1.1, 4, c)
	m.fblob(Vector3(0, 0.5, 0), Vector3(0.6, 0.45, 0.6), Color(0.58, 0.55, 0.34), rng, 0.3, Color(0, 0, 0, 0), false)


## Tafelberg mit roten Gesteinsschichten.
static func _mesa(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var layers: Array[Color] = [Color(0.70, 0.36, 0.24), Color(0.80, 0.46, 0.30), Color(0.66, 0.32, 0.22), Color(0.86, 0.56, 0.38)]
	var seg := 9
	var base_r := 22.0 + v * 8.0
	var h := 28.0 + v * 10.0
	var rs: Array[float] = []
	for i in seg:
		rs.append(base_r * rng.randf_range(0.78, 1.15))
	var ylev := [0.0, h * 0.3, h * 0.55, h * 0.8, h]
	for l in 4:
		var y0: float = ylev[l]
		var y1: float = ylev[l + 1]
		var s0 := 1.0 - l * 0.06
		var s1 := 1.0 - (l + 1) * 0.06
		for i in seg:
			var j := (i + 1) % seg
			var a0 := TAU * i / seg
			var a1 := TAU * j / seg
			var p0 := Vector3(cos(a0) * rs[i] * s0, y0, sin(a0) * rs[i] * s0)
			var p1 := Vector3(cos(a1) * rs[j] * s0, y0, sin(a1) * rs[j] * s0)
			var q0 := Vector3(cos(a0) * rs[i] * s1, y1, sin(a0) * rs[i] * s1)
			var q1 := Vector3(cos(a1) * rs[j] * s1, y1, sin(a1) * rs[j] * s1)
			m.fquad_out(p0, p1, q1, q0, layers[l], p0 + p1)
	var top := Vector3(0, h, 0)
	for i in seg:
		var j := (i + 1) % seg
		var a0 := TAU * i / seg
		var a1 := TAU * j / seg
		var s := 1.0 - 4 * 0.06
		m.ftri_out(Vector3(cos(a0) * rs[i] * s, h, sin(a0) * rs[i] * s), Vector3(cos(a1) * rs[j] * s, h, sin(a1) * rs[j] * s),
			top + Vector3(0, 0.5, 0), Color(0.82, 0.62, 0.42), Vector3.UP)


# --- Allgemein -----------------------------------------------------------------------------------

## Tribüne mit Zuschauern (bunte Köpfe, Fähnchen).
static func _spectators(m: SKMesh, rng: RandomNumberGenerator) -> void:
	var wood := Color(0.62, 0.46, 0.32)
	for row in 4:
		var y := 0.6 + row * 0.7
		var z := row * 0.9
		m.faabb(Vector3(-8, 0, z), Vector3(8, y, z + 0.9), SKMesh.shade(wood, 0.9 + row * 0.04))
		for i in 18:
			var x := -7.6 + i * 0.88 + rng.randf_range(-0.1, 0.1)
			var shirt := Color.from_hsv(rng.randf(), 0.6, 0.85)
			m.fbox(Vector3(x, y + 0.35, z + 0.45), Vector3(0.5, 0.7, 0.35), shirt)
			var skins: Array[Color] = [Color(0.98, 0.82, 0.68), Color(0.84, 0.62, 0.45), Color(0.55, 0.38, 0.26)]
			var skin := skins[rng.randi() % 3]
			m.fblob(Vector3(x, y + 0.9, z + 0.45), Vector3(0.2, 0.22, 0.2), skin, null, 0.0, Color(0, 0, 0, 0), false)
			if rng.randf() < 0.3:
				m.ftri2(Vector3(x + 0.2, y + 1.0, z + 0.4), Vector3(x + 0.2, y + 1.5, z + 0.4), Vector3(x + 0.6, y + 1.3, z + 0.4),
					Color.from_hsv(rng.randf(), 0.8, 0.95))
	m.faabb(Vector3(-8.2, 0, 3.6), Vector3(8.2, 4.2, 3.9), SKMesh.shade(wood, 0.8))
	for x in [-8.0, 8.0]:
		m.faabb(Vector3(x - 0.15, 0, -0.1), Vector3(x + 0.15, 5.0, 4.0), SKMesh.shade(wood, 0.7))
	m.fbox(Vector3(0, 5.1, 1.8), Vector3(16.8, 0.2, 4.6), Color(0.85, 0.25, 0.22))


static func _flag(m: SKMesh) -> void:
	m.fcyl(Vector3(0, 3.0, 0), Vector3.UP, 0.08, 6.0, 6, Color(0.85, 0.85, 0.88))
	m.ftri2(Vector3(0, 5.9, 0), Vector3(0, 4.7, 0), Vector3(1.6, 5.3, 0.15), Color(0.95, 0.75, 0.2))


static func _reeds(m: SKMesh, rng: RandomNumberGenerator) -> void:
	for i in 8:
		var p := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
		var h := rng.randf_range(1.0, 1.8)
		m.ftri2(p - Vector3(0.04, 0, 0), p + Vector3(0.04, 0, 0), p + Vector3(rng.randf_range(-0.2, 0.2), h, 0), Color(0.42, 0.58, 0.30))
		if i % 3 == 0:
			m.fcyl(p + Vector3(0, h * 0.85, 0), Vector3.UP, 0.06, 0.3, 5, Color(0.42, 0.28, 0.18))


## Weicher dunkler Fleck (Schatten unter Bäumen und Karts), Radius 1.
static func _shadow_disc(m: SKMesh) -> void:
	var c := Color(0.0, 0.02, 0.0, 0.34)
	var rim := Color(0.0, 0.02, 0.0, 0.0)
	var mid := Color(0.0, 0.02, 0.0, 0.22)
	for i in 14:
		var a0 := TAU * i / 14.0
		var a1 := TAU * (i + 1) / 14.0
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		m.ftri3(Vector3.ZERO, p1 * 0.6, p0 * 0.6, c, mid, mid)
		m.ftri3(p0 * 0.6, p1 * 0.6, p1, mid, mid, rim)
		m.ftri3(p0 * 0.6, p1, p0, mid, rim, rim)


## MultiMesh aus vielen Transformationen (ein Zeichenaufruf).
static func multi(parent: Node3D, mesh: ArrayMesh, xforms: Array[Transform3D], nm: String) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(mmi)
	return mmi
