class_name SLIsland
extends RefCounted
## Die Schlidderinsel (1,6 × 1,6 km): Küstenstraße, Kieselberg mit Serpentinen, Hafenstadt mit Parkhaus,
## Industriegebiet, Flugplatz und Hinterland mit Steinbruch. Dazu Garagen und alle Aufgaben.
## build() darf in einem Hintergrundfaden laufen.

const HUB := Vector3(42, 8, 37)
const PEAK := Vector3(-330, 82, -332)

const GARAGES := [
	{"id": "stadt", "name": "Garage Hafenstadt", "p": Vector2(-327, 216), "yaw": PI, "haus": Vector2(-327, 246)},
	{"id": "flugplatz", "name": "Garage Flugplatz", "p": Vector2(318, -226), "yaw": PI / 2.0, "haus": Vector2(336, -252)},
	{"id": "kieselberg", "name": "Garage Kieselberg", "p": Vector2(-104, -150), "yaw": 2.4, "haus": Vector2(-88, -170)},
	{"id": "hinterland", "name": "Garage Hinterland", "p": Vector2(34, -440), "yaw": PI / 2.0, "haus": Vector2(52, -462)},
]

## Gebiete für die Anzeige: Name, Mitte, halbe Maße.
const AREAS := [
	["Hafenstadt", Vector2(-327, 270), Vector2(170, 118)],
	["Hafen", Vector2(-335, 450), Vector2(160, 62)],
	["Flugplatz", Vector2(268, -262), Vector2(262, 110)],
	["Industriegebiet", Vector2(321, 300), Vector2(140, 124)],
	["Kieselberg", Vector2(-280, -270), Vector2(220, 200)],
	["Steinbruch", Vector2(-7, -462), Vector2(90, 80)],
]


static func area_name(p: Vector3) -> String:
	for a: Array in AREAS:
		var c: Vector2 = a[1]
		var h: Vector2 = a[2]
		if absf(p.x - c.x) < h.x and absf(p.z - c.y) < h.y:
			return a[0]
	return "Küstenstraße" if Vector2(p.x, p.z).length() > 500.0 else "Hinterland"


static func build() -> SLWorld:
	var w := SLWorld.new()
	w.id = "insel"
	w.title = "Schlidderinsel"
	w.sea = 0.0
	w.init_grid(1720.0, 4.0)
	var nz := SLTracks._noise(77, 0.0045)
	var ring := SLPath.new().build(PackedVector3Array([Vector3(-180, 365, 0), Vector3(-172, 548, 60), Vector3(5, 622, 110), Vector3(300, 577, 120),
		Vector3(550, 337, 150), Vector3(640, 40, 160), Vector3(600, -270, 140), Vector3(300, -565, 150), Vector3(5, -622, 170), Vector3(-335, -640, 90),
		Vector3(-575, -425, 90), Vector3(-655, -50, 170), Vector3(-612, 250, 90), Vector3(-470, 365, 0)]), false, 5.0)
	ring.name_text = "Küstenstraße"
	# Küstenlinie: Abstand zur Ringstraße je Winkel
	var rad := PackedFloat32Array()
	rad.resize(360)
	for q in ring.P:
		var a := posmod(int(rad_to_deg(atan2(q.z, q.x))), 360)
		rad[a] = maxf(rad[a], Vector2(q.x, q.z).length())
	for k in 720:
		var i := k % 360
		if rad[i] <= 0.0:
			rad[i] = rad[(i + 359) % 360]
	for r_n in 4:
		var c := rad.duplicate()
		for i in 360:
			rad[i] = (c[(i + 359) % 360] + c[i] * 2.0 + c[(i + 1) % 360]) / 4.0
	var base := func(x: float, z: float) -> float:
		var r := Vector2(x, z).length()
		var af := fposmod(rad_to_deg(atan2(z, x)), 360.0)
		var i := int(af) % 360
		var edge := lerpf(rad[i], rad[(i + 1) % 360], af - floorf(af)) + 34.0 + nz.get_noise_2d(x * 2.2, z * 2.2) * 34.0 - r
		if z > 503.0 and x < -186.0:
			return -8.0
		var land := smoothstep(-26.0, 30.0, edge)
		if x > -500.0 and x < -168.0 and z > 280.0 and z < 503.0:
			land = 1.0
		var inner := smoothstep(20.0, 190.0, edge)
		var h := lerpf(-8.0, 4.0, land) + inner * (4.0 + nz.get_noise_2d(x, z) * 13.0)
		var dp := Vector2(x - PEAK.x, z - PEAK.z).length()
		h += 74.0 * exp(-pow(dp / 128.0, 2.0)) * land + 14.0 * exp(-pow(dp / 230.0, 2.0)) * land
		return h
	SLTracks._fill(w, base)
	for k in w.n * w.n:
		var px := (k % w.n) * w.cell - w.size / 2.0
		var pz := (k / w.n) * w.cell - w.size / 2.0
		if w.heights[k] < 2.6 and px * px + pz * pz > 480.0 * 480.0:
			w.nat[k] = SLWorld.Surf.SAND
	# --- Flächen ---
	var A := SLWorld.Ch.ASPHALT
	var K := SLWorld.Ch.CONCRETE
	var town := 5.0
	w.stamp_rect(Vector3(-325, town, 267), Vector2(152, 104), 0.0, K, 26.0)
	w.stamp_rect(Vector3(-335, 2.6, 451), Vector2(152, 50), 0.0, K, 12.0)
	w.stamp_rect(Vector3(268, 9, -330), Vector2(246, 22), 0.0, A, 26.0)
	w.stamp_rect(Vector3(227, 9, -227), Vector2(118, 42), 0.0, K, 24.0)
	w.stamp_rect(Vector3(225, 9, -286), Vector2(9, 26), 0.0, A, 20.0)
	w.stamp_rect(Vector3(321, 7, 300), Vector2(112, 90), 0.0, K, 24.0)
	w.stamp_disc(HUB, 25.0, A, 20.0)
	w.stamp_disc(PEAK, 24.0, A, 20.0)
	w.stamp_disc(Vector3(-7, 9.0, -462), 58.0, SLWorld.Ch.GRAVEL, 24.0)
	w.stamp_rect(Vector3(-100, 10.5, -152), Vector2(17, 15), 0.0, A, 12.0)
	w.stamp_rect(Vector3(-388, town, 98), Vector2(36, 20), 0.0, K, 16.0)
	# --- Straßen ---
	ring.heights(func(x: float, z: float) -> float: return maxf(4.5, base.call(x, z)), 30, town, town)
	_road(w, ring, A)
	for x: float in [-470.0, -375.0, -280.0, -180.0]:
		_street(w, Vector2(x, 170), Vector2(x, 365), town)
	for z: float in [170.0, 270.0, 365.0]:
		_street(w, Vector2(-470, z), Vector2(-180, z), town)
	w.stamp_disc(Vector3(-375, town, 270), 21.0, SLWorld.Ch.COBBLE, 10.0)
	var ramp := SLPath.new().build(PackedVector3Array([Vector3(-375, 365, 0), Vector3(-375, 412, 0)]), false, 6.0)
	ramp.heights_keys(PackedVector2Array([Vector2(0, town), Vector2(0.2, town), Vector2(1, 2.6)]))
	_road(w, ramp, A)
	var defs := [
		["Stadtstraße", [Vector3(42, 37, 0), Vector3(-55, 162, 60), Vector3(-92, 236, 60), Vector3(-180, 270, 0)], 8.0, town, 4.6, A],
		["Südstraße", [Vector3(42, 37, 0), Vector3(62, 150, 80), Vector3(118, 290, 70), Vector3(22, 440, 80), Vector3(5, 622, 0)], 8.0, NAN, 4.6, A],
		["Werkstraße", [Vector3(42, 37, 0), Vector3(130, 128, 90), Vector3(232, 226, 0)], 8.0, 7.0, 5.0, A],
		["Fliegerweg", [Vector3(42, 37, 0), Vector3(112, -64, 90), Vector3(176, -196, 0)], 8.0, 9.0, 4.6, A],
		["Ostchaussee", [Vector3(42, 37, 0), Vector3(180, 60, 90), Vector3(292, 24, 80), Vector3(417, 6, 80), Vector3(520, 50, 80), Vector3(638, 40, 0)], 8.0, NAN, 4.8, A],
		["Nordstraße", [Vector3(42, 37, 0), Vector3(74, -100, 70), Vector3(-30, -270, 80), Vector3(22, -400, 0)], 8.0, 9.0, 4.6, A],
		["Bruchweg", [Vector3(22, -500, 0), Vector3(40, -560, 40), Vector3(5, -622, 0)], 9.0, NAN, 4.6, A],
		["Bergzufahrt", [Vector3(42, 37, 0), Vector3(-34, -8, 50), Vector3(-104, -86, 50), Vector3(-120, -140, 0)], 8.0, 10.5, 4.6, A],
		["Flugplatzchaussee", [Vector3(340, -226, 0), Vector3(440, -222, 90), Vector3(520, -282, 70), Vector3(602, -262, 0)], 9.0, NAN, 4.6, A],
		["Industriering", [Vector3(425, 300, 0), Vector3(490, 296, 60), Vector3(568, 310, 0)], 7.0, NAN, 4.6, A],
		["Schotterpass", [Vector3(-560, -442, 0), Vector3(-452, -478, 50), Vector3(-330, -510, 60), Vector3(-190, -452, 60), Vector3(-108, -505, 40), Vector3(-56, -470, 0)], NAN, 9.0, 4.2, SLWorld.Ch.GRAVEL],
		["Feldweg", [Vector3(118, 290, 0), Vector3(0, 330, 50), Vector3(-60, 420, 40), Vector3(-172, 440, 0)], NAN, NAN, 3.8, SLWorld.Ch.GRAVEL],
		["Waldweg", [Vector3(74, -100, 0), Vector3(230, -110, 60), Vector3(330, -60, 50), Vector3(400, -130, 50), Vector3(540, -90, 60), Vector3(632, -100, 0)], NAN, NAN, 4.0, SLWorld.Ch.GRAVEL],
	]
	for d: Array in defs:
		var p := SLPath.new().build(PackedVector3Array(d[1]), false, d[4], 0)
		p.name_text = d[0]
		p.heights(func(x: float, z: float) -> float: return maxf(4.5, base.call(x, z)), 22, _node_h(w, d[1][0], d[2], ring), _node_h(w, d[1][d[1].size() - 1], d[3], ring))
		if int(d[5]) == SLWorld.Ch.GRAVEL:
			p.marks = "keine"
		_road(w, p, d[5])
	# Serpentinen am Kieselberg
	var c0 := Vector2(PEAK.x, PEAK.z)
	var u := (Vector2(-137, -125) - c0).normalized()
	var v := Vector2(-u.y, u.x)
	var legs: Array[Vector2] = [Vector2(236, 0), Vector2(214, 78), Vector2(176, -84), Vector2(136, 80), Vector2(98, -72), Vector2(62, 56), Vector2(20, 6)]
	var corners := PackedVector3Array([Vector3(-112, -152, 0)])
	for l in legs:
		var q := c0 + u * l.x + v * l.y
		corners.append(Vector3(q.x, q.y, 13.0))
	var berg := SLPath.new().build(corners, false, 4.6)
	berg.name_text = "Serpentinen"
	berg.heights_keys(PackedVector2Array([Vector2(0, 10.5), Vector2(0.1, 12), Vector2(0.96, 82), Vector2(1, 82)]))
	w.paths.append(berg)
	w.stamp_path(berg, A, 11.0)
	w.finish_stamps(2.4, 14.0)
	w.cut_disc(HUB, 11.0)
	w.cut_disc(Vector3(-375, town, 270), 7.0)
	# Kaikante
	var o := w.size / 2.0
	for z in w.n:
		var pz := z * w.cell - o
		if pz > 501.0:
			for x in w.n:
				var px := x * w.cell - o
				if px < -186.0 and px > -520.0:
					w.heights[z * w.n + x] = -7.0
					for ch in 4:
						w.sdf[ch][z * w.n + x] = SLWorld.FAR
	_furnish(w, ring, berg)
	w.main_path = ring
	w.spawn = garage_pos(w, "stadt")
	w.spawn_yaw = PI
	w.free_build_data()
	return w


static func garage_pos(w: SLWorld, gid: String) -> Vector3:
	for g: Dictionary in GARAGES:
		if g["id"] == gid:
			var p: Vector2 = g["p"]
			return Vector3(p.x, w.terrain_h(p.x, p.y), p.y)
	return w.spawn


## Höhe an einem Straßenende: fest vorgegeben oder die der Küstenstraße bzw. einer schon gebauten Straße dort.
static func _node_h(w: SLWorld, c: Vector3, given: float, ring: SLPath) -> float:
	if not is_nan(given):
		return given
	var best := 1e9
	var hh := NAN
	for p in w.paths:
		var i := p.nearest(Vector3(c.x, 0, c.y))
		var dd := Vector2(p.P[i].x - c.x, p.P[i].z - c.y).length()
		if dd < best:
			best = dd
			hh = p.P[i].y
	return hh if best < 25.0 else ring.P[ring.nearest(Vector3(c.x, 0, c.y))].y


static func _road(w: SLWorld, p: SLPath, ch: int) -> void:
	w.paths.append(p)
	w.stamp_path(p, ch, 14.0)


static func _street(w: SLWorld, a: Vector2, b: Vector2, y: float) -> void:
	var p := SLPath.new().build(PackedVector3Array([Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0)]), false, 5.0)
	for i in p.size():
		p.P[i].y = y
	p.name_text = "Hafenstadt"
	p.marks = "stadt"
	_road(w, p, SLWorld.Ch.ASPHALT)


static func _furnish(w: SLWorld, ring: SLPath, berg: SLPath) -> void:
	var b := SLBuild.new(w, 909)
	# Küstenstraße: Leitplanke zur See mit Lücken zum Strand
	for k in 11:
		b.rail(ring, 1.0 if _sea_right(ring) else -1.0, 0.05 + k * 0.082, 0.05 + k * 0.082 + 0.066, 1.4, "planke")
	b.rail(berg, 1.0, 0.13, 0.93, 1.2, "planke")
	b.rail(berg, -1.0, 0.13, 0.93, 1.2, "planke")
	b.arrows(berg, 0.035, 2.0)
	b.lamps(ring, 70.0, 1.0, 2.0)
	# Tunnel an der Nordwestküste
	var tp := ring.part(0.655, 0.685)
	w.solids.append({"kind": "tunnel", "pts": tp.P, "rs": tp.R, "hw": 6.4})
	for sd: float in [-1.0, 1.0]:
		for i in range(0, tp.size() - 1, 2):
			var j := mini(i + 2, tp.size() - 1)
			w.add_rail(tp.P[i] + tp.R[i] * sd * 6.4, tp.P[j] + tp.R[j] * sd * 6.4, 4.0, "wand")
	# Stadt: Häuserzeilen in den Blöcken
	var cols: Array[Color] = [Color8(222, 196, 150), Color8(206, 132, 96), Color8(168, 190, 200), Color8(236, 226, 206), Color8(150, 168, 130), Color8(214, 168, 160)]
	for bx: Vector2 in [Vector2(-422, 220), Vector2(-230, 220), Vector2(-422, 318), Vector2(-327, 318), Vector2(-230, 318)]:
		for side: float in [-1.0, 1.0]:
			for k in 3:
				var hh := b.rng.randf_range(4.0, 9.5)
				var x := bx.x - 24.0 + k * 24.0
				var z := bx.y + side * 27.0
				b.block("haus", Vector3(x, 5.0, z), Vector3(11.0, hh, 7.5), PI if side < 0.0 else 0.0, cols[b.rng.randi() % cols.size()])
		for k in 5:
			b.prop("baum_laub", bx.x - 24.0 + k * 12.0, bx.y + b.rng.randf_range(-9.0, 9.0), b.rng.randf() * TAU, 0.8, 0.35)
	for p in w.paths:
		if p.marks == "stadt":
			b.lamps(p, 32.0, 1.0, 1.6)
	b.block("brunnen", Vector3(-375, 5.0, 270), Vector3(2.6, 0.9, 2.6))
	# Hafen
	b.wall(PackedVector3Array([Vector3(-486, 2.6, 498), Vector3(-340, 2.6, 498), Vector3(-190, 2.6, 498)]), "kai", 0.7)
	for k in 7:
		for r in 2:
			if b.rng.randf() < 0.85:
				b.container(-466.0 + k * 40.0 + r * 3.0, 470.0 + r * 12.0, PI / 2.0 if k % 3 == 0 else 0.0, 1 + b.rng.randi() % 3)
	for x: float in [-440.0, -260.0]:
		w.solids.append({"kind": "kran", "c": Vector3(x, 2.6, 492.0), "yaw": 0.0, "seed": 0})
		for q: float in [-8.0, 8.0]:
			w.add_box(Vector3(x + q, 5.6, 493.5), Vector3(0.6, 3.0, 0.6), 0.0, "kran")
	w.solids.append({"kind": "schiff", "c": Vector3(-350, 0.0, 532), "yaw": 0.0, "seed": 1})
	# Parkhaus: drei Ebenen, Wendelrampe im Westen
	_parkhaus(w, b, Vector3(-408, 5.0, 98))
	# Flugplatz
	b.block("halle", Vector3(236, 9.0, -170), Vector3(34, 6.5, 14), 0.0, Color8(176, 186, 196), {"tore": 3, "text": "HANGAR 3", "rund": true})
	b.block("turm", Vector3(150, 9.0, -170), Vector3(4, 9.0, 4), 0.0, Color8(226, 228, 232))
	for k in 3:
		w.solids.append({"kind": "flugzeug", "c": Vector3(140.0 + k * 26.0, 9.0, -254.0), "yaw": 0.4, "seed": k})
		w.add_post(Vector3(140.0 + k * 26.0, 9.0, -254.0), 2.6, 3.0, "flugzeug")
	# Industriegebiet
	b.block("halle", Vector3(256, 7.0, 356), Vector3(34, 6.0, 15), PI, Color8(150, 104, 80), {"tore": 5, "text": "GIESSEREI"})
	b.block("halle", Vector3(376, 7.0, 356), Vector3(34, 7.0, 15), PI, Color8(120, 130, 146), {"tore": 4, "text": "STEINWERK"})
	b.block("halle", Vector3(350, 7.0, 288), Vector3(30, 5.5, 11), 0.0, Color8(186, 176, 150), {"tore": 5, "text": "LAGER"})
	for k in 5:
		b.container(286.0 + k * 17.0, 238.0, 0.0, 1 + b.rng.randi() % 2)
	b.block("silo", Vector3(238, 7.0, 300), Vector3(5, 9, 5), 0.0, Color8(200, 204, 208))
	b.block("silo", Vector3(238, 7.0, 314), Vector3(5, 9, 5), 0.0, Color8(200, 204, 208))
	# Leuchtturm, Steinbruch, Windräder
	var lt := ring.at(ring.length * 0.36)
	var lp := lt * ((Vector2(lt.x, lt.z).length() + 24.0) / Vector2(lt.x, lt.z).length())
	b.block("leuchtturm", Vector3(lp.x, b.h(lp.x, lp.z), lp.z), Vector3(3.4, 11, 3.4))
	w.solids.append({"kind": "bagger", "c": Vector3(-30, 9.0, -490), "yaw": 0.8, "seed": 0})
	w.add_box(Vector3(-30, 10.5, -490), Vector3(2.2, 2.0, 2.6), 0.8, "bagger")
	for q: Vector2 in [Vector2(-44, -452), Vector2(-20, -508), Vector2(10, -510)]:
		w.solids.append({"kind": "halde", "c": Vector3(q.x, b.h(q.x, q.y), q.y), "yaw": 0.0, "seed": int(q.x)})
		w.add_post(Vector3(q.x, b.h(q.x, q.y), q.y), 4.6, 3.0, "halde")
	for q: Vector2 in [Vector2(480, 170), Vector2(520, 110), Vector2(450, 120)]:
		b.block("windrad", Vector3(q.x, b.h(q.x, q.y), q.y), Vector3(1.0, 14, 1.0))
	for g: Dictionary in GARAGES:
		var q: Vector2 = g["haus"]
		b.block("garage", Vector3(q.x, b.h(q.x, q.y), q.y), Vector3(6.5, 2.6, 4.5), float(g["yaw"]) + PI if g["id"] != "stadt" else PI, Color8(230, 120, 40), {"text": "GARAGE"})
	# Hütchen auf dem Kreisel und der Landebahn
	for k in 8:
		b.prop("kegel", 180.0 + k * 22.0, -330.0)
	# Bewuchs: Wald im Norden und Osten, Felder im Süden
	var fz := SLTracks._noise(5, 0.006)
	b.scatter(9000, ["baum_nadel", "baum_laub", "baum_laub", "busch"], 7.0, true, Rect2(),
		func(x: float, z: float) -> float: return clampf(fz.get_noise_2d(x, z) * 2.2 + (0.35 if z < 0.0 else 0.0), 0.02, 0.9))
	b.scatter(3500, ["busch", "gras", "gras", "fels"], 4.5, false)
	for k in 90:
		var a := b.rng.randf() * TAU
		var rr := b.rng.randf_range(600.0, 720.0)
		var x := cos(a) * rr
		var z := sin(a) * rr
		var hh := b.h(x, z)
		if hh > 1.0 and hh < 4.0 and w.paved_dist(x, z) > 5.0:
			b.prop("palme", x, z, b.rng.randf() * TAU, b.rng.randf_range(0.8, 1.3), 0.3)
	var ow := w.size / 2.0 - 6.0
	SLTracks._edge(b)
	assert(ow > 0.0)


static func _sea_right(ring: SLPath) -> bool:
	var i := ring.size() / 2
	return ring.R[i].dot(ring.P[i]) > 0.0


const PARK_LEVEL := 3.6

static func _parkhaus(w: SLWorld, b: SLBuild, c: Vector3) -> void:
	# c = Mitte der Wendel; das Gebäude schließt östlich an
	var bc := c + Vector3(33.0, 0, 0)
	var hx := 24.5
	var hz := 16.0
	w.decks.append({"kind": "helix", "c": c, "r": 13.0, "r0": 5.0, "r1": 12.4, "a0": 0.0, "rise": PARK_LEVEL, "turns": 2.0})
	for k in 2:
		w.decks.append({"kind": "rect", "c": bc + Vector3(0, PARK_LEVEL * (k + 1), 0), "r": 30.0, "ca": 1.0, "sa": 0.0, "hx": hx, "hz": hz, "slope": 0.0})
	w.add_post(c, 4.9, 9.5, "beton")
	# Außenwand der Wendel (offen zum Gebäude hin)
	for lap in 2:
		for s in 18:
			var t0 := (45.0 + s * 15.0) / 360.0
			var t1 := (45.0 + (s + 1) * 15.0) / 360.0
			var y0 := c.y + (lap + clampf((t0 - 0.125) / 0.75, 0.0, 1.0)) * PARK_LEVEL
			var y1 := c.y + (lap + clampf((t1 - 0.125) / 0.75, 0.0, 1.0)) * PARK_LEVEL
			w.add_rail(Vector3(c.x + cos(t0 * TAU) * 12.3, y0, c.z + sin(t0 * TAU) * 12.3), Vector3(c.x + cos(t1 * TAU) * 12.3, y1, c.z + sin(t1 * TAU) * 12.3), 1.0, "beton")
	for k in range(1, 3):
		var y := c.y + PARK_LEVEL * k
		var x0 := bc.x - hx + 0.3
		var x1 := bc.x + hx - 0.3
		w.add_rail(Vector3(x0, y, c.z - hz + 0.3), Vector3(x1, y, c.z - hz + 0.3), 1.0, "beton")
		w.add_rail(Vector3(x1, y, c.z - hz + 0.3), Vector3(x1, y, c.z + hz - 0.3), 1.0, "beton")
		w.add_rail(Vector3(x0, y, c.z + hz - 0.3), Vector3(x1, y, c.z + hz - 0.3), 1.0, "beton")
		for sd: float in [-1.0, 1.0]:
			w.add_rail(Vector3(x0, y, c.z + sd * 9.4), Vector3(x0, y, c.z + sd * (hz - 0.3)), 1.0, "beton")
	for i in 4:
		for sd: float in [-1.0, 1.0]:
			w.add_box(Vector3(bc.x - 18.0 + i * 12.0, c.y + 3.6, c.z + sd * 9.6), Vector3(0.35, 3.4, 0.35), 0.0, "beton")
	w.solids.append({"kind": "parkhaus", "c": c, "bc": bc, "hx": hx, "hz": hz, "seed": 0})
	# Zufahrt vom Straßenraster
	b.prop("schild_p", -366.0, 126.0)


# --- Aufgaben ----------------------------------------------------------------------------------------

## Alle Aufgaben: Driftzonen (30), Torläufe (12), Serienziele (10), Schliddersteine (50). Feste Kennungen für
## den Spielstand.
static func tasks(w: SLWorld) -> Dictionary:
	var zones := []
	var plan := [["Küstenstraße", 11, "Küste"], ["Serpentinen", 5, "Kieselberg"], ["Südstraße", 3, "Südstraße"], ["Ostchaussee", 3, "Ostchaussee"],
		["Nordstraße", 2, "Nordstraße"], ["Stadtstraße", 1, "Stadtbogen"], ["Fliegerweg", 1, "Fliegerweg"], ["Flugplatzchaussee", 1, "Chaussee"],
		["Schotterpass", 2, "Schotterpass"], ["Waldweg", 1, "Waldweg"]]
	for e: Array in plan:
		for p in w.paths:
			if p.name_text != e[0]:
				continue
			var cnt: int = e[1]
			var m0 := 34.0
			var slot := (p.length - m0 * 2.0) / cnt
			for k in cnt:
				var ln := clampf(slot * 0.72, 70.0, 300.0)
				var s0 := m0 + slot * k + (slot - ln) * 0.5
				var i0 := int(s0 / SLPath.STEP)
				var i1 := mini(int((s0 + ln) / SLPath.STEP), p.size() - 2)
				var gold := roundf(ln * 5.5 / 100.0) * 100.0
				if p.marks == "keine":
					gold *= 0.8
				zones.append({"id": "zone_%02d" % (zones.size() + 1), "name": "%s %d" % [e[2], k + 1] if cnt > 1 else str(e[2]), "path": p, "i0": i0, "i1": i1,
					"p": p.P[i0], "ziele": [roundf(gold * 0.3 / 50.0) * 50.0, roundf(gold * 0.62 / 50.0) * 50.0, gold]})
			break
	var gates := []
	var gdefs := [
		["Landebahn-Slalom", "slalom", Vector2(120, -330), 0.0, 9, 34.0, 12.0], ["Vorfeld-Kreis", "kreis", Vector2(270, -226), 0.0, 8, 24.0, 0.0],
		["Rollbahn-Acht", "acht", Vector2(420, -330), 0.0, 10, 13.0, 0.0], ["Großer Bogen", "slalom", Vector2(496, -330), PI, 12, 32.0, 14.0],
		["Hafenkante", "slalom", Vector2(-470, 424), 0.0, 8, 34.0, 10.0], ["Kai-Kreis", "kreis", Vector2(-240, 436), 0.0, 6, 18.0, 0.0],
		["Marktkreisel", "kreis", Vector2(-375, 270), 0.0, 6, 14.0, 0.0], ["Werkstor", "slalom", Vector2(226, 262), 0.0, 7, 26.0, 7.0],
		["Hallenrunde", "kreis", Vector2(350, 288), 0.0, 8, 42.0, 0.0], ["Bruchgrund", "kreis", Vector2(8, -462), 0.0, 8, 26.0, 0.0],
		["Gipfelkreis", "kreis", Vector2(PEAK.x, PEAK.z), 0.0, 6, 15.0, 0.0], ["Kreisverkehr", "kreis", Vector2(HUB.x, HUB.z), 0.0, 15, 18.0, 0.0],
	]
	for d: Array in gdefs:
		var c: Vector2 = d[2]
		var list := []
		var cnt: int = d[4]
		var r: float = d[5]
		for k in cnt:
			var q: Vector2
			var yaw: float
			match str(d[1]):
				"slalom":
					var dirv := Vector2(cos(float(d[3])), -sin(float(d[3])))
					var nrm := Vector2(-dirv.y, dirv.x)
					var sg := 1.0 if k % 2 == 0 else -1.0
					q = c + dirv * (18.0 + k * r) + nrm * sg * float(d[6]) * 0.6
					yaw = atan2(-dirv.x, -dirv.y)
				"kreis":
					var a := TAU * k / mini(cnt, 8) + 0.4
					q = c + Vector2(cos(a), sin(a)) * r
					yaw = atan2(sin(a), -cos(a))
				_:
					var a := TAU * k / 5.0
					var sd := 1.0 if (k / 5) % 2 == 0 else -1.0
					q = c + Vector2(sd * r - cos(a) * r * sd, sin(a) * r)
					yaw = atan2(-sin(a) * sd, -cos(a))
			list.append({"p": Vector3(q.x, w.terrain_h(q.x, q.y), q.y), "yaw": yaw, "heck": k % 3 == 2})
		var start: Vector2 = c if d[1] == "slalom" else c + Vector2(cos(-0.25), sin(-0.25)) * r
		if d[1] == "acht":
			start = c + Vector2(0, -9)
		gates.append({"id": "tor_%02d" % (gates.size() + 1), "name": d[0], "gates": list, "p": Vector3(start.x, w.terrain_h(start.x, start.y), start.y),
			"ziele": [ceilf(cnt * 0.5), ceilf(cnt * 0.75), float(cnt)]})
	var goals := []
	var sdefs := [
		["Dauerläufer", "zeit", 45.0, "", Vector2(100, -235), "Halte eine Serie 45 s"], ["Sechsfach", "mult", 6.0, "", Vector2(-280, 208), "Erreiche ×6"],
		["Bergtanz", "wechsel", 4.0, "Kieselberg", Vector2(-124, -112), "Vier Richtungswechsel am Kieselberg"], ["Stadtgespräch", "punkte", 50000.0, "Hafenstadt", Vector2(-222, 170), "Serie von 50.000 in der Hafenstadt"],
		["Querlage", "winkel", 60.0, "", Vector2(286, 262), "Halte 2 s lang über 60° Winkel"], ["Tempodrift", "tempo", 110.0, "", Vector2(380, -330), "Drifte mit 110 km/h"],
		["Staubwolke", "punkte", 15000.0, "Steinbruch", Vector2(-40, -434), "Serie von 15.000 im Steinbruch"], ["Langer Atem", "einzel", 12.0, "", Vector2(420, 262), "Ein einzelner Drift von 12 s"],
		["Hafenarbeit", "punkte", 25000.0, "Hafen", Vector2(-300, 420), "Serie von 25.000 im Hafen"], ["Zehnkämpfer", "mult", 10.0, "", Vector2(70, 60), "Erreiche ×10"],
	]
	for d: Array in sdefs:
		var q: Vector2 = d[4]
		goals.append({"id": "serie_%02d" % (goals.size() + 1), "name": d[0], "art": d[1], "wert": d[2], "gebiet": d[3], "text": d[5],
			"p": Vector3(q.x, w.terrain_h(q.x, q.y), q.y)})
	return {"zonen": zones, "tore": gates, "serien": goals, "steine": _stones(w)}


## Nächste freie Stelle (spiralförmig gesucht), damit kein Stein in einer Wand steckt.
static func _free_near(w: SLWorld, p: Vector3) -> Vector3:
	var deck := p.y - w.terrain_h(p.x, p.z) > 1.0
	for k in 90:
		var a := k * 2.4
		var q := p + Vector3(cos(a), 0, sin(a)) * sqrt(float(k)) * 1.6
		if not deck:
			q.y = w.terrain_h(q.x, q.z)
		if w.is_free(q, 1.4) and q.y > 0.5:
			return q
	return p


static func _stones(w: SLWorld) -> Array:
	var out := []
	var y1 := 5.0 + PARK_LEVEL
	# von Hand versteckt
	for p: Vector3 in [Vector3(-355, y1, 98), Vector3(-392, y1 + PARK_LEVEL, 88), Vector3(-356, y1 + PARK_LEVEL, 108), Vector3(-330, NAN, -318), Vector3(-345, NAN, -346),
			Vector3(-478, NAN, 412), Vector3(-196, NAN, 412), Vector3(-196, NAN, 490), Vector3(30, NAN, -330), Vector3(505, NAN, -330), Vector3(236, NAN, -198),
			Vector3(306, NAN, 384), Vector3(424, NAN, 384), Vector3(222, NAN, 384), Vector3(-7, NAN, -512), Vector3(-58, NAN, -440), Vector3(42, NAN, 37),
			Vector3(-422, NAN, 244), Vector3(-230, NAN, 296), Vector3(-327, NAN, 340)]:
		out.append(Vector3(p.x, w.terrain_h(p.x, p.z) if is_nan(p.y) else p.y, p.z))
	# neben den Straßen und am Strand
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var guard := 0
	while out.size() < 50 and guard < 4000:
		guard += 1
		var p := w.paths[rng.randi() % w.paths.size()]
		if p.marks == "stadt" or p.length < 150.0:
			continue
		var i := rng.randi() % p.size()
		var sd := -1.0 if rng.randf() < 0.5 else 1.0
		var off := rng.randf_range(9.0, 30.0)
		var q := p.P[i] + p.R[i] * sd * (p.hw + off)
		var g := w._terrain(q.x, q.z)
		q.y = g.x
		if g.x < 0.8 or g.z < 0.9 or not w.is_free(q, 1.8):
			continue
		var ok := true
		for o: Vector3 in out:
			if o.distance_to(q) < 70.0:
				ok = false
				break
		if ok:
			out.append(q)
	for i in out.size():
		out[i] = _free_near(w, out[i])
	var list := []
	for i in out.size():
		list.append({"id": "stein_%02d" % (i + 1), "p": out[i]})
	return list
