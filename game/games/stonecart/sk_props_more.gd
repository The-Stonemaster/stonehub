class_name SKPropsMore
extends RefCounted
## Weitere Umgebungsmodelle für Rankenstadt (überwucherte Hochhäuser, Autowracks, Schutt, Laternen,
## Ampeln, Skyline), Rotfels-Schlucht (Wasserturm, Steppenläufer, Wegweiser) und Sternenbahn (Raumstation,
## Sonnensegel). Aufgerufen von SKProps.get_mesh; Rückgabe: Material oder null (Standard).

const MOSS := Color(0.32, 0.55, 0.24)
const MOSS2 := Color(0.42, 0.64, 0.28)
const VINE := Color(0.26, 0.48, 0.2)


static func build(key: String, m: SKMesh, rng: RandomNumberGenerator) -> Material:
	match key:
		"hochhaus_0", "hochhaus_1", "hochhaus_2", "hochhaus_3":
			_tower(m, rng, int(key.right(1)))
		"skyline_0", "skyline_1":
			_skyline(m, rng, int(key.right(1)))
		"auto_0", "auto_1", "auto_2":
			_car(m, rng, int(key.right(1)))
		"schutt":
			_rubble(m, rng)
		"laterne":
			_lamp(m)
		"ampel":
			_traffic_light(m)
		"wasserturm":
			_water_tower(m)
		"steppenlaeufer":
			_tumbleweed(m, rng)
		"wegweiser":
			_signpost(m)
		"station":
			_station(m)
		"segel":
			_solar(m)
	return null


# --- Stadt ------------------------------------------------------------------------------------------------

static func _tower(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var w: float = [14.0, 12.0, 17.0, 10.0][v]
	var d: float = [12.0, 12.0, 14.0, 10.0][v]
	var h: float = [46.0, 31.0, 62.0, 22.0][v]
	var wall: Color = [Color(0.66, 0.66, 0.64), Color(0.62, 0.50, 0.42), Color(0.72, 0.74, 0.77), Color(0.56, 0.58, 0.55)][v]
	var frame := SKMesh.shade(wall, 0.8)
	m.faabb(Vector3(-w / 2.0 - 0.4, 0, -d / 2.0 - 0.4), Vector3(w / 2.0 + 0.4, 3.2, d / 2.0 + 0.4), SKMesh.shade(wall, 0.7))
	m.faabb(Vector3(-w / 2.0, 3.2, -d / 2.0), Vector3(w / 2.0, h, d / 2.0), wall, SKMesh.shade(wall, 0.9))
	# Fensterbänder je Stockwerk und Seite (blau leuchtend, manche dunkel oder zerbrochen)
	var fh := 3.6
	var floors := int((h - 4.0) / fh)
	var sides := [[Vector3(0, 0, -1), Vector3(1, 0, 0), w, d], [Vector3(0, 0, 1), Vector3(-1, 0, 0), w, d],
		[Vector3(1, 0, 0), Vector3(0, 0, 1), d, w], [Vector3(-1, 0, 0), Vector3(0, 0, -1), d, w]]
	for f in floors:
		var y0 := 4.0 + f * fh + 0.8
		var y1 := y0 + 2.0
		for sd: Array in sides:
			var nrm: Vector3 = sd[0]
			var along: Vector3 = sd[1]
			var len: float = sd[2]
			var depth: float = sd[3]
			var segs := 3
			for s in segs:
				var a := -len / 2.0 + 0.8 + s * (len - 1.6) / segs
				var b := a + (len - 1.6) / segs - 0.5
				var r := rng.randf()
				var c := SKMesh.glow(Color(0.42, 0.68, 0.92), 0.3)
				if r < 0.25:
					c = Color(0.12, 0.15, 0.2)
				elif r < 0.35:
					c = SKMesh.glow(Color(0.95, 0.85, 0.55), 0.4)
				var o := nrm * (depth / 2.0 + 0.04)
				m.fquad_out(o + along * a + Vector3(0, y0, 0), o + along * b + Vector3(0, y0, 0), o + along * b + Vector3(0, y1, 0),
					o + along * a + Vector3(0, y1, 0), c, nrm)
	# Stockwerkskanten
	for f in range(1, floors + 1, 2):
		var y := 4.0 + f * fh
		m.faabb(Vector3(-w / 2.0 - 0.15, y - 0.2, -d / 2.0 - 0.15), Vector3(w / 2.0 + 0.15, y + 0.2, d / 2.0 + 0.15), frame)
	# Dachrand und Aufbauten
	m.faabb(Vector3(-w / 2.0, h, -d / 2.0), Vector3(w / 2.0, h + 1.0, -d / 2.0 + 0.4), frame)
	m.faabb(Vector3(-w / 2.0, h, d / 2.0 - 0.4), Vector3(w / 2.0, h + 1.0, d / 2.0), frame)
	if v % 2 == 0:
		m.fcyl(Vector3(w * 0.2, h + 2.4, d * 0.15), Vector3.UP, 1.6, 3.0, 10, Color(0.5, 0.42, 0.36))
		m.fcone(Vector3(w * 0.2, h + 3.9, d * 0.15), Vector3.UP, 1.8, 0.2, 1.2, 10, Color(0.42, 0.36, 0.3))
		for lx: float in [-1.0, 1.0]:
			m.fcyl(Vector3(w * 0.2 + lx, h + 0.5, d * 0.15), Vector3.UP, 0.12, 1.0, 5, Color(0.3, 0.3, 0.3))
	else:
		m.fcyl(Vector3(-w * 0.25, h + 4.0, 0), Vector3.UP, 0.15, 8.0, 5, Color(0.6, 0.6, 0.62))
		m.fblob(Vector3(-w * 0.25, h + 8.1, 0), Vector3(0.3, 0.3, 0.3), SKMesh.glow(Color(1.0, 0.3, 0.2), 0.9), null, 0.0, Color(0, 0, 0, 0), false)
	# Moos: auf dem Dach und an den Kanten, Ranken an den Fassaden
	for i in 10:
		var p := Vector3(rng.randf_range(-w / 2.0, w / 2.0), h + 0.3, rng.randf_range(-d / 2.0, d / 2.0))
		m.fblob(p, Vector3(rng.randf_range(1.2, 2.6), rng.randf_range(0.4, 0.9), rng.randf_range(1.2, 2.6)), MOSS if i % 2 == 0 else MOSS2, rng, 0.25)
	if v != 2:
		m.fblob(Vector3(w * 0.1, h + 2.0, -d * 0.1), Vector3(2.2, 2.6, 2.2), MOSS2, rng, 0.3)
		m.fcyl(Vector3(w * 0.1, h + 0.6, -d * 0.1), Vector3.UP, 0.25, 1.6, 6, Color(0.42, 0.3, 0.2))
	for i in 9:
		var sd2: Array = sides[rng.randi() % 4]
		var nrm2: Vector3 = sd2[0]
		var along2: Vector3 = sd2[1]
		var x := rng.randf_range(-float(sd2[2]) / 2.0 + 0.6, float(sd2[2]) / 2.0 - 0.6)
		var o2 := nrm2 * (float(sd2[3]) / 2.0 + 0.1)
		var top := h + 0.5
		var length := rng.randf_range(h * 0.2, h * 0.75)
		var wdt := rng.randf_range(0.5, 1.2)
		var pts := 5
		for j in pts:
			var ya := top - length * j / pts
			var yb := top - length * (j + 1) / pts
			var xa := x + sin(j * 1.3 + i) * 0.4
			var xb := x + sin((j + 1) * 1.3 + i) * 0.4
			var ww := wdt * (1.0 - float(j) / pts * 0.6)
			m.fquad_out(o2 + along2 * (xa - ww) + Vector3(0, ya, 0), o2 + along2 * (xa + ww) + Vector3(0, ya, 0),
				o2 + along2 * (xb + ww * 0.8) + Vector3(0, yb, 0), o2 + along2 * (xb - ww * 0.8) + Vector3(0, yb, 0),
				VINE if j % 2 == 0 else MOSS, nrm2)
		m.fblob(o2 + along2 * x + Vector3(0, top - length, 0), Vector3(0.7, 0.7, 0.5), MOSS2, rng, 0.3, Color(0, 0, 0, 0), false)
	# Büsche am Fuß
	for i in 6:
		var a := rng.randf() * TAU
		var p2 := Vector3(cos(a) * (w / 2.0 + 0.8), 0.6, sin(a) * (d / 2.0 + 0.8))
		m.fblob(p2, Vector3(1.4, 1.1, 1.4), MOSS if i % 2 == 0 else MOSS2, rng, 0.25)


## Ferne Silhouette: wenige Kästen, beleuchtete Fensterstreifen.
static func _skyline(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var x := -40.0
	while x < 40.0:
		var w := rng.randf_range(8.0, 16.0)
		var h := rng.randf_range(25.0, 80.0) * (1.0 if v == 0 else 0.7)
		var c := Color(0.52, 0.56, 0.62).lerp(Color(0.62, 0.62, 0.6), rng.randf())
		m.faabb(Vector3(x, 0, -6), Vector3(x + w, h, 6), c)
		for f in int(h / 6.0):
			if rng.randf() < 0.55:
				var y := 4.0 + f * 6.0
				m.fquad_out(Vector3(x + 1, y, -6.05), Vector3(x + w - 1, y, -6.05), Vector3(x + w - 1, y + 2.0, -6.05), Vector3(x + 1, y + 2.0, -6.05),
					SKMesh.glow(Color(0.45, 0.7, 0.95), 0.35), Vector3.FORWARD)
		m.fblob(Vector3(x + w / 2.0, h + 1.0, 0), Vector3(w * 0.4, 2.0, 4.0), MOSS, rng, 0.2)
		x += w + rng.randf_range(1.0, 6.0)


static func _car(m: SKMesh, rng: RandomNumberGenerator, v: int) -> void:
	var paint: Color = [Color(0.62, 0.22, 0.2), Color(0.25, 0.38, 0.58), Color(0.78, 0.7, 0.42)][v]
	var rust := Color(0.5, 0.3, 0.18)
	var L := 4.2
	m.faabb(Vector3(-0.9, 0.35, -L / 2.0), Vector3(0.9, 1.05, L / 2.0), paint)
	# Kabine (schräge Scheiben)
	var p: Array = [Vector3(-0.85, 1.05, -0.9), Vector3(0.85, 1.05, -0.9), Vector3(0.85, 1.05, 1.2), Vector3(-0.85, 1.05, 1.2),
		Vector3(-0.75, 1.65, -0.4), Vector3(0.75, 1.65, -0.4), Vector3(0.75, 1.65, 0.9), Vector3(-0.75, 1.65, 0.9)]
	m.fhexa(p, Color(0.15, 0.2, 0.26), SKMesh.shade(paint, 0.9))
	for z: float in [-1.35, 1.3]:
		for x: float in [-0.92, 0.92]:
			m.fcyl(Vector3(x, 0.34, z), Vector3.RIGHT, 0.34, 0.28, 8, Color(0.1, 0.1, 0.11), Color(0.45, 0.45, 0.48))
	# Rost und Moos
	for i in 5:
		var q := Vector3(rng.randf_range(-0.92, 0.92), rng.randf_range(0.45, 0.95), rng.randf_range(-2.0, 2.0))
		q.x = signf(q.x) * 0.93
		m.fblob(q, Vector3(0.05, rng.randf_range(0.12, 0.28), rng.randf_range(0.2, 0.45)), rust, rng, 0.2, Color(0, 0, 0, 0), false)
	m.fblob(Vector3(0.1, 1.68, 0.3), Vector3(0.6, 0.15, 0.55), MOSS, rng, 0.3)
	m.fblob(Vector3(-0.4, 1.08, -1.7), Vector3(0.5, 0.12, 0.35), MOSS2, rng, 0.3)
	m.faabb(Vector3(-0.8, 0.55, -L / 2.0 - 0.06), Vector3(-0.45, 0.75, -L / 2.0 + 0.01), Color(0.85, 0.85, 0.7))
	m.faabb(Vector3(0.45, 0.55, -L / 2.0 - 0.06), Vector3(0.8, 0.75, -L / 2.0 + 0.01), Color(0.85, 0.85, 0.7))


static func _rubble(m: SKMesh, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var c := Color(0.66, 0.65, 0.62).lerp(Color(0.52, 0.5, 0.48), rng.randf())
		var b := Basis(Vector3(rng.randf_range(-1, 1), 1, rng.randf_range(-1, 1)).normalized(), rng.randf() * TAU)
		m.fbox(Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(0.1, 0.8), rng.randf_range(-1.5, 1.5)),
			Vector3(rng.randf_range(0.5, 1.4), rng.randf_range(0.3, 0.7), rng.randf_range(0.5, 1.2)), c, b, Color(0, 0, 0, 0), false)
	for i in 4:
		var a := Vector3(rng.randf_range(-1.0, 1.0), 0.6, rng.randf_range(-1.0, 1.0))
		m.fcyl(a, Vector3(rng.randf_range(-1, 1), 1.5, rng.randf_range(-1, 1)), 0.04, 1.4, 4, Color(0.55, 0.32, 0.2))
	for i in 3:
		m.fblob(Vector3(rng.randf_range(-1.2, 1.2), 0.3, rng.randf_range(-1.2, 1.2)), Vector3(0.6, 0.4, 0.6), MOSS2, rng, 0.3)


static func _lamp(m: SKMesh) -> void:
	var c := Color(0.36, 0.4, 0.38)
	m.fcyl(Vector3(0, 3.0, 0), Vector3(0.08, 1, 0).normalized(), 0.12, 6.0, 6, c)
	m.fcyl(Vector3(0.75, 6.0, 0), Vector3(1, 0.25, 0).normalized(), 0.08, 1.6, 5, c)
	m.fbox(Vector3(1.5, 6.1, 0), Vector3(0.8, 0.22, 0.45), c, Basis(Vector3.BACK, -0.25))
	m.faabb(Vector3(1.2, 5.92, -0.15), Vector3(1.8, 5.98, 0.15), SKMesh.glow(Color(1.0, 0.85, 0.55), 0.5))
	for i in 3:
		m.fquad_out(Vector3(-0.13, 4.5 - i * 1.2, -0.13), Vector3(0.13, 4.5 - i * 1.2, -0.13), Vector3(0.13, 3.6 - i * 1.2, -0.13),
			Vector3(-0.13, 3.6 - i * 1.2, -0.13), VINE, Vector3.FORWARD)


static func _traffic_light(m: SKMesh) -> void:
	var c := Color(0.28, 0.3, 0.3)
	m.fcyl(Vector3(0, 2.0, 0), Vector3(0.15, 1, 0).normalized(), 0.1, 4.0, 6, c)
	m.faabb(Vector3(0.0, 3.6, -0.25), Vector3(0.55, 5.0, 0.25), Color(0.18, 0.18, 0.2))
	var cols := [Color(0.5, 0.12, 0.1), SKMesh.glow(Color(1.0, 0.7, 0.15), 0.8), Color(0.1, 0.35, 0.15)]
	for i in 3:
		m.fcyl(Vector3(0.28, 4.75 - i * 0.42, -0.27), Vector3.FORWARD, 0.14, 0.05, 8, cols[i])
	m.fblob(Vector3(0.3, 5.1, 0), Vector3(0.5, 0.25, 0.4), MOSS, null, 0.0, Color(0, 0, 0, 0), false)


# --- Wüste ------------------------------------------------------------------------------------------------

static func _water_tower(m: SKMesh) -> void:
	var wood := Color(0.55, 0.38, 0.24)
	var dark := Color(0.4, 0.27, 0.17)
	for x: float in [-1.6, 1.6]:
		for z: float in [-1.6, 1.6]:
			m.fcyl(Vector3(x, 3.0, z), Vector3(-x * 0.06, 1, -z * 0.06).normalized(), 0.16, 6.2, 6, dark)
	m.fbox(Vector3(0, 2.4, 0), Vector3(3.6, 0.15, 0.15), dark, Basis(Vector3.BACK, 0.7))
	m.fbox(Vector3(0, 2.4, 0), Vector3(0.15, 0.15, 3.6), dark, Basis(Vector3.RIGHT, 0.7))
	m.fcyl(Vector3(0, 6.3, 0), Vector3.UP, 2.4, 0.3, 12, dark)
	m.fcyl(Vector3(0, 7.9, 0), Vector3.UP, 2.2, 3.0, 12, wood)
	for y: float in [6.9, 8.9]:
		m.fcyl(Vector3(0, y, 0), Vector3.UP, 2.25, 0.18, 12, Color(0.3, 0.3, 0.32))
	m.fcone(Vector3(0, 9.4, 0), Vector3.UP, 2.5, 0.1, 1.6, 12, Color(0.62, 0.3, 0.22))
	m.fcyl(Vector3(1.6, 5.0, 1.6), Vector3(0.3, -1, 0.3).normalized(), 0.12, 3.0, 5, Color(0.3, 0.3, 0.32))


static func _tumbleweed(m: SKMesh, rng: RandomNumberGenerator) -> void:
	var c := Color(0.68, 0.55, 0.36)
	for i in 26:
		var a := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * 0.6
		var b := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * 0.6
		m.fcyl((a + b) / 2.0 + Vector3(0, 0.6, 0), b - a, 0.025, a.distance_to(b), 3, c.lerp(Color(0.5, 0.4, 0.26), rng.randf()))


static func _signpost(m: SKMesh) -> void:
	var wood := Color(0.6, 0.42, 0.26)
	m.fcyl(Vector3(0, 1.4, 0), Vector3.UP, 0.1, 2.8, 6, SKMesh.shade(wood, 0.8))
	m.fbox(Vector3(0.6, 2.3, 0), Vector3(1.4, 0.35, 0.08), wood, Basis(Vector3.BACK, 0.08))
	m.fbox(Vector3(-0.5, 1.8, 0), Vector3(1.2, 0.32, 0.08), wood, Basis(Vector3.BACK, -0.1))
	m.ftri_out(Vector3(1.3, 2.5, -0.05), Vector3(1.3, 2.1, -0.05), Vector3(1.55, 2.3, -0.05), wood, Vector3.FORWARD)


# --- All ----------------------------------------------------------------------------------------------------

static func _station(m: SKMesh) -> void:
	var hull := Color(0.82, 0.84, 0.88)
	var dark := Color(0.35, 0.38, 0.45)
	var lights := SKMesh.glow(Color(0.4, 0.9, 1.0), 0.9)
	# Ring
	var ring := PackedVector3Array()
	for i in 41:
		var a := TAU * i / 40.0
		ring.append(Vector3(cos(a) * 22.0, 0, sin(a) * 22.0))
	m.tube(ring, PackedFloat32Array([2.2]), PackedColorArray([hull]), 10, false, false, 0.8)
	for i in 40:
		var a := TAU * (i + 0.5) / 40.0
		m.faabb(Vector3(cos(a) * 24.15 - 0.4, -0.5, sin(a) * 24.15 - 0.4), Vector3(cos(a) * 24.15 + 0.4, 0.5, sin(a) * 24.15 + 0.4), lights if i % 2 == 0 else dark)
	# Speichen und Nabe
	for i in 4:
		var a := TAU * i / 4.0
		m.fcyl(Vector3(cos(a) * 11.0, 0, sin(a) * 11.0), Vector3(cos(a), 0, sin(a)), 0.7, 20.0, 8, dark)
	m.fcyl(Vector3.ZERO, Vector3.UP, 4.5, 6.0, 16, hull, dark)
	m.fcyl(Vector3(0, 6.0, 0), Vector3.UP, 1.6, 6.0, 10, dark)
	m.ellipsoid(Vector3(0, 9.5, 0), Vector3(2.6, 2.6, 2.6), hull, Basis.IDENTITY, 16, 10)
	m.fcyl(Vector3(0, -5.0, 0), Vector3.UP, 1.2, 4.0, 10, dark)
	m.fcone(Vector3(0, -7.0, 0), Vector3.DOWN, 1.2, 0.2, 2.0, 10, lights)


static func _solar(m: SKMesh) -> void:
	var panel := SKMesh.glow(Color(0.18, 0.3, 0.75), 0.25)
	var frame := Color(0.75, 0.76, 0.8)
	m.fcyl(Vector3.ZERO, Vector3.RIGHT, 0.4, 30.0, 6, frame)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var x := -12.0 + i * 8.0
			var z0 := 1.2 if side > 0 else -8.8
			var z1 := 8.8 if side > 0 else -1.2
			m.faabb(Vector3(x - 3.6, -0.1, z0 - 0.2), Vector3(x + 3.6, 0.1, z1 + 0.2), frame)
			m.fquad_out(Vector3(x - 3.4, 0.12, z0), Vector3(x + 3.4, 0.12, z0), Vector3(x + 3.4, 0.12, z1), Vector3(x - 3.4, 0.12, z1), panel, Vector3.UP)
			m.fquad_out(Vector3(x - 3.4, -0.12, z0), Vector3(x + 3.4, -0.12, z0), Vector3(x + 3.4, -0.12, z1), Vector3(x - 3.4, -0.12, z1), panel, Vector3.DOWN)
