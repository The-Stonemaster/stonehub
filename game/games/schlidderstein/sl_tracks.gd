class_name SLTracks
extends RefCounted
## Die vier Driftstrecken: Kieselring, Mondpass, Hafenbecken und Steinbruch. build() liefert eine fertige SLWorld
## (Gelände, Beläge, Hindernisse, Deko) und darf in einem Hintergrundfaden laufen.

const ORDER: Array[String] = ["kieselring", "mondpass", "hafenbecken", "steinbruch"]
const INFO := {
	"kieselring": {"name": "Kieselring", "info": "Driftpark am Tag: Kreis, Achter, Slalom-Gerade und ein kurzer Rundkurs mit Kurven aller Art.",
		"belag": "Asphalt", "zeit": "Tag", "frei": 0, "music": "music_schlidderstein_ring"},
	"mondpass": {"name": "Mondpass", "info": "Bergstraße bei Nacht: vier Haarnadeln bergab, Leitplanken, Abhang – und in einem Zug wieder hinauf.",
		"belag": "Asphalt", "zeit": "Nacht", "frei": 0, "music": "music_schlidderstein_pass"},
	"hafenbecken": {"name": "Hafenbecken", "info": "Enge Wechselkurven zwischen Containern, danach die lange Kurve an der Kaimauer.",
		"belag": "Beton, Asphalt", "zeit": "Abend", "frei": 300_000, "music": "music_schlidderstein_hafen"},
	"steinbruch": {"name": "Steinbruch", "info": "Serpentinen über die Abbauterrassen. Schotter und Asphalt wechseln mitten in der Kurve.",
		"belag": "Schotter, Asphalt", "zeit": "Tag", "frei": 700_000, "music": "music_schlidderstein_bruch"},
}


static func build(id: String) -> SLWorld:
	var w: SLWorld
	match id:
		"mondpass":
			w = _mondpass()
		"hafenbecken":
			w = _hafen()
		"steinbruch":
			w = _steinbruch()
		_:
			id = "kieselring"
			w = _kieselring()
	w.id = id
	w.title = INFO[id]["name"]
	w.needs_track = true
	w.free_build_data()
	return w


## Umrisspunkte für den Streckenplan im Menü (schnell, ohne Gelände).
static func outline(id: String) -> SLPath:
	match id:
		"mondpass":
			return SLPath.new().build(C_PASS, true, 4.6)
		"hafenbecken":
			return SLPath.new().build(C_HAFEN, true, 5.5)
		"steinbruch":
			return SLPath.new().build(C_BRUCH, true, 6.0)
	return SLPath.new().build(C_RING, true, 5.5)


const C_RING: PackedVector3Array = [Vector3(-20, 116, 0.0), Vector3(240, 116, 62), Vector3(240, -45, 48), Vector3(122, -48, 30),
	Vector3(70, 48, 30), Vector3(0, 12, 26), Vector3(62, -84, 34), Vector3(42, -168, 34), Vector3(-52, -166, 40), Vector3(-42, -20, 60), Vector3(-78, 116, 34)]
const C_PASS: PackedVector3Array = [Vector3(70, 10, 40), Vector3(-66, 44, 13), Vector3(172, 84, 13), Vector3(-128, 118, 13), Vector3(238, 156, 14),
	Vector3(0, 240, 140), Vector3(-160, 200, 70), Vector3(-236, -19, 130), Vector3(-172, -212, 90), Vector3(-10, -255, 110),
	Vector3(172, -156, 80), Vector3(165, -14, 46)]
const C_HAFEN: PackedVector3Array = [Vector3(-160, 104, 24), Vector3(0, 90, 220), Vector3(162, 104, 28), Vector3(162, 30, 18), Vector3(62, 32, 17),
	Vector3(62, -30, 17), Vector3(166, -32, 20), Vector3(166, -102, 26), Vector3(8, -100, 22), Vector3(8, 40, 20), Vector3(-52, 40, 20),
	Vector3(-52, -100, 22), Vector3(-112, -100, 24), Vector3(-110, 32, 19), Vector3(-166, 34, 20)]
const C_BRUCH: PackedVector3Array = [Vector3(-168, -60, 90), Vector3(-112, -172, 70), Vector3(60, -188, 80), Vector3(172, -122, 15), Vector3(-74, -96, 14),
	Vector3(156, -40, 14), Vector3(-62, -8, 15), Vector3(122, 58, 32), Vector3(62, 152, 52), Vector3(-90, 162, 64), Vector3(-176, 60, 80)]


static func _noise(seed_n: int, freq: float) -> FastNoiseLite:
	var f := FastNoiseLite.new()
	f.seed = seed_n
	f.frequency = freq
	f.fractal_octaves = 3
	return f


static func _fill(w: SLWorld, fn: Callable) -> void:
	var o := w.size / 2.0
	for z in w.n:
		var pz := z * w.cell - o
		for x in w.n:
			w.heights[z * w.n + x] = fn.call(x * w.cell - o, pz)


static func _spawn(w: SLWorld, p: SLPath, i: int) -> void:
	w.main_path = p
	w.spawn = p.P[i]
	w.spawn_yaw = p.yaw(i)


# --- Kieselring --------------------------------------------------------------------------------------

static func _kieselring() -> SLWorld:
	var w := SLWorld.new()
	w.init_grid(680.0, 2.0)
	var nz := _noise(11, 0.006)
	_fill(w, func(x: float, z: float) -> float:
		var r := Vector2(x, z).length()
		return 6.0 + nz.get_noise_2d(x, z) * 3.0 + smoothstep(210.0, 330.0, r) * (14.0 + nz.get_noise_2d(x * 2.0 + 90.0, z * 2.0) * 16.0))
	var c := C_RING
	var p := SLPath.new().build(c, true, 5.5)
	p.marks = "strecke"
	p.heights(func(x: float, z: float) -> float: return 6.0 + nz.get_noise_2d(x, z) * 5.0, 30)
	w.paths.append(p)
	w.stamp_path(p, SLWorld.Ch.ASPHALT)
	var yy := 5.4
	# Kreis und Achter
	w.stamp_disc(Vector3(-178, yy, 4), 36.0, SLWorld.Ch.ASPHALT)
	w.stamp_disc(Vector3(-178, yy, 74), 36.0, SLWorld.Ch.ASPHALT)
	w.stamp_rect(Vector3(-178, yy, 39), Vector2(26, 30), 0.0, SLWorld.Ch.ASPHALT)
	w.stamp_rect(Vector3(-112, yy, 58), Vector2(48, 9), 0.0, SLWorld.Ch.ASPHALT)
	# Slalom-Gerade
	w.stamp_rect(Vector3(60, yy, 168), Vector2(128, 12), 0.0, SLWorld.Ch.CONCRETE)
	w.stamp_rect(Vector3(-45, yy, 142), Vector2(12, 26), 0.0, SLWorld.Ch.ASPHALT)
	w.stamp_rect(Vector3(170, yy, 142), Vector2(12, 26), 0.0, SLWorld.Ch.ASPHALT)
	w.finish_stamps()
	var b := SLBuild.new(w, 101)
	# Reifenstapel an den Außenseiten
	b.rail(p, 1.0, 0.17, 0.36, 5.0, "reifen", 1.0)
	b.rail(p, 1.0, 0.36, 0.44, 5.0, "reifen", 1.0)
	b.rail(p, -1.0, 0.46, 0.565, 5.0, "reifen", 1.0)
	b.rail(p, 1.0, 0.60, 0.78, 5.0, "reifen", 1.0)
	b.rail(p, 1.0, 0.93, 0.985, 5.0, "reifen", 1.0)
	for c2: Vector3 in [Vector3(-178, yy, 4), Vector3(-178, yy, 74)]:
		for k in 10:
			var a := TAU * k / 10.0
			b.prop("kegel", c2.x + cos(a) * 9.0, c2.z + sin(a) * 9.0)
		b.block("reifenturm", Vector3(c2.x, yy, c2.z), Vector3(1.2, 0.9, 1.2))
	for k in 9:
		b.prop("kegel", -40.0 + k * 26.0, 168.0)
	# Boxengasse, Tribünen, Fahnen
	b.block("tribuene", Vector3(70, b.h(70, 92), 92), Vector3(34, 3.2, 5.5), PI, Color8(210, 60, 50))
	b.block("halle", Vector3(-20, b.h(-20, 204), 204), Vector3(26, 3.6, 10), 0.0, Color8(214, 218, 222), {"tore": 5, "text": "DRIFTPARK"})
	b.block("tribuene", Vector3(-236, b.h(-236, 40), 40), Vector3(28, 3.2, 5.5), PI / 2.0, Color8(56, 120, 200))
	for k in 12:
		b.prop("fahne", -60.0 + k * 24.0, 130.5, 0.0, 1.0)
	b.gate(p, 26, "KIESELRING")
	b.arrows(p, 0.024, 3.4)
	b.scatter(1500, ["baum_laub", "baum_laub", "baum_nadel", "busch"], 9.0, true, Rect2(),
		func(x: float, z: float) -> float: return 0.15 + 0.85 * smoothstep(170.0, 260.0, Vector2(x, z).length()))
	b.scatter(500, ["busch", "gras", "gras", "fels"], 4.0, false)
	_edge(b)
	_spawn(w, p, 6)
	return w


# --- Mondpass ----------------------------------------------------------------------------------------

static func _mondpass() -> SLWorld:
	var w := SLWorld.new()
	w.night = true
	w.init_grid(760.0, 2.0)
	var nz := _noise(23, 0.007)
	var base := func(x: float, z: float) -> float:
		var r := Vector2(x + 20.0, z + 40.0).length()
		return 88.0 * exp(-pow(r / 210.0, 2.0)) + nz.get_noise_2d(x, z) * 9.0 + smoothstep(290.0, 380.0, r) * -12.0 + 6.0
	_fill(w, base)
	var p := SLPath.new().build(C_PASS, true, 4.6)
	p.marks = "strasse"
	p.heights_keys(PackedVector2Array([Vector2(0, 74), Vector2(0.05, 72), Vector2(0.44, 24), Vector2(0.56, 14), Vector2(0.66, 18),
		Vector2(0.96, 74), Vector2(1, 74)]))
	w.paths.append(p)
	w.stamp_path(p, SLWorld.Ch.ASPHALT, 12.0)
	var top := Vector3(20, 80.0, -44)
	w.stamp_disc(top, 17.0, SLWorld.Ch.CONCRETE, 26.0)
	w.finish_stamps(1.8, 12.0)
	var b := SLBuild.new(w, 202)
	b.rail(p, 1.0, 0.0, 0.999, 1.1, "planke")
	b.rail(p, -1.0, 0.03, 0.47, 1.1, "planke")
	b.rail(p, -1.0, 0.62, 0.70, 1.1, "planke")
	b.lamps(p, 40.0, 1.0, 1.9)
	b.arrows(p, 0.035, 1.9)
	b.gate(p, 10, "MONDPASS")
	b.block("schrein", top + Vector3(0, 0, -4), Vector3(4, 2.6, 3), 0.0, Color8(190, 50, 40))
	b.scatter(4200, ["baum_nadel", "baum_nadel", "baum_nadel", "baum_kirsche", "fels"], 5.5)
	b.scatter(700, ["busch", "gras", "fels"], 3.6, false)
	_edge(b)
	_spawn(w, p, 4)
	return w


# --- Hafenbecken -------------------------------------------------------------------------------------

static func _hafen() -> SLWorld:
	var w := SLWorld.new()
	w.sea = 0.0
	w.init_grid(640.0, 2.0)
	var nz := _noise(37, 0.008)
	_fill(w, func(x: float, z: float) -> float:
		if z > 128.0:
			return -7.0
		return 3.0 + smoothstep(-150.0, -300.0, z) * 16.0 + nz.get_noise_2d(x, z) * 3.0 + smoothstep(205.0, 300.0, absf(x)) * 7.0)
	var p := SLPath.new().build(C_HAFEN, true, 5.5)
	p.marks = "strecke"
	for i in p.size():
		p.P[i].y = 3.0
	w.paths.append(p)
	w.stamp_rect(Vector3(0, 3.0, 0), Vector2(196, 126), 0.0, SLWorld.Ch.CONCRETE, 10.0)
	w.stamp_path(p, SLWorld.Ch.ASPHALT, 6.0)
	w.finish_stamps(2.0, 10.0)
	# senkrechte Kaikante: Raster jenseits der Mauer bleibt Hafenbecken
	for z in w.n:
		if z * w.cell - w.size / 2.0 > 127.5:
			for x in w.n:
				w.heights[z * w.n + x] = -7.0
				for ch in 4:
					w.sdf[ch][z * w.n + x] = SLWorld.FAR
	var b := SLBuild.new(w, 303)
	b.wall(PackedVector3Array([Vector3(-196, 3, 124), Vector3(-60, 3, 124), Vector3(60, 3, 124), Vector3(196, 3, 124)]), "kai", 0.7)
	b.wall(PackedVector3Array([Vector3(196, 3, 124), Vector3(196, 3, 0), Vector3(196, 3, -126)]), "zaun", 2.2)
	b.wall(PackedVector3Array([Vector3(196, 3, -126), Vector3(0, 3, -126), Vector3(-196, 3, -126)]), "zaun", 2.2)
	b.wall(PackedVector3Array([Vector3(-196, 3, -126), Vector3(-196, 3, 0), Vector3(-196, 3, 124)]), "zaun", 2.2)
	# Containerreihen überall dort, wo zwischen den Fahrspuren Platz ist
	var used: Array[Vector2] = []
	for gz in range(-112, 84, 7):
		for gx in range(-182, 184, 15):
			for yaw: float in [0.0, PI / 2.0]:
				var hx := 6.6 if yaw == 0.0 else 1.8
				var hz := 1.8 if yaw == 0.0 else 6.6
				var ok := true
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					var pt := Vector3(gx + q.x * hx, 0, gz + q.y * hz)
					var i := p.nearest(pt)
					if Vector2(p.P[i].x - pt.x, p.P[i].z - pt.z).length() < p.hw + 4.4:
						ok = false
						break
				for u in used:
					if absf(u.x - gx) < 13.5 and absf(u.y - gz) < (3.4 if yaw == 0.0 else 9.0):
						ok = false
						break
				if ok and b.rng.randf() < 0.72:
					used.append(Vector2(gx, gz))
					b.container(gx, gz, yaw, 1 + b.rng.randi() % 3)
					break
	for x: float in [-120.0, 20.0, 130.0]:
		w.solids.append({"kind": "kran", "c": Vector3(x, 3.0, 119.0), "yaw": 0.0, "seed": 0})
		for q: Vector2 in [Vector2(-8, 1.5), Vector2(8, 1.5)]:
			w.add_box(Vector3(x + q.x, 6.0, 119.0 + q.y), Vector3(0.6, 3.0, 0.6), 0.0, "kran")
	b.block("halle", Vector3(-120, b.h(-120, -150), -150), Vector3(42, 6.0, 14), 0.0, Color8(170, 120, 84), {"tore": 6, "text": "LAGER 7"})
	b.block("halle", Vector3(10, b.h(10, -152), -152), Vector3(48, 7.0, 15), 0.0, Color8(120, 134, 150), {"tore": 7, "text": "HAFENBECKEN"})
	b.block("halle", Vector3(130, b.h(130, -150), -150), Vector3(36, 5.5, 14), 0.0, Color8(178, 170, 150), {"tore": 5, "text": "KUEHLHAUS"})
	w.solids.append({"kind": "schiff", "c": Vector3(-40, 0.0, 158), "yaw": 0.0, "seed": 1})
	b.lamps(p, 46.0, 1.0, 2.2)
	for x in range(-180, 181, 40):
		b.prop("laterne", x, 122.0, PI / 2.0, 1.0, 0.15)
	b.gate(p, 40, "HAFENBECKEN")
	b.arrows(p, 0.035, 2.4)
	b.scatter(900, ["baum_laub", "baum_nadel", "busch"], 6.0)
	_edge(b)
	_spawn(w, p, 18)
	return w


# --- Steinbruch --------------------------------------------------------------------------------------

static func _steinbruch() -> SLWorld:
	var w := SLWorld.new()
	w.init_grid(640.0, 2.0)
	var nz := _noise(41, 0.009)
	_fill(w, func(x: float, z: float) -> float:
		var r := Vector2(x * 0.9 - 10.0, z - 20.0).length() + nz.get_noise_2d(x, z) * 34.0
		# Terrassen zum Boden der Grube
		var t := clampf((r - 50.0) / 36.0, 0.0, 5.0)
		var st := floorf(t) + smoothstep(0.62, 1.0, t - floorf(t))
		return 4.0 + st * 9.0 + nz.get_noise_2d(x * 3.0, z * 3.0) * 1.6 + smoothstep(230.0, 320.0, r) * 10.0)
	w.nat.fill(SLWorld.Surf.DIRT)
	var o := w.size / 2.0
	for z in w.n:
		for x in w.n:
			var r := Vector2(x * w.cell - o, z * w.cell - o).length()
			if r + nz.get_noise_2d(x * 4.0, z * 4.0) * 60.0 > 262.0:
				w.nat[z * w.n + x] = SLWorld.Surf.GRASS
	var p := SLPath.new().build(C_BRUCH, true, 6.0)
	p.marks = "keine"
	p.heights_keys(PackedVector2Array([Vector2(0, 42), Vector2(0.16, 43), Vector2(0.30, 33), Vector2(0.43, 23), Vector2(0.55, 13), Vector2(0.65, 7),
		Vector2(0.76, 6), Vector2(0.84, 14), Vector2(1, 42)]))
	w.paths.append(p)
	w.stamp_path(p, SLWorld.Ch.GRAVEL, 12.0)
	for u: Vector2 in [Vector2(0.0, 0.21), Vector2(0.36, 0.47), Vector2(0.60, 0.68), Vector2(0.80, 1.0)]:
		var q := p.part(u.x, u.y)
		q.hw = 5.4
		q.marks = "strecke"
		w.paths.append(q)
		w.stamp_path(q, SLWorld.Ch.ASPHALT, 3.0)
	w.stamp_disc(Vector3(10, 5.0, 104), 34.0, SLWorld.Ch.GRAVEL, 16.0)
	w.finish_stamps(1.8, 12.0)
	var b := SLBuild.new(w, 404)
	b.rail(p, 1.0, 0.0, 0.20, 1.4, "beton", 0.85)
	b.rail(p, -1.0, 0.20, 0.30, 1.4, "beton", 0.85)
	b.rail(p, 1.0, 0.30, 0.43, 1.4, "beton", 0.85)
	b.rail(p, -1.0, 0.43, 0.54, 1.4, "beton", 0.85)
	b.rail(p, 1.0, 0.70, 0.999, 1.4, "beton", 0.85)
	b.gate(p, 14, "STEINBRUCH")
	b.arrows(p, 0.03, 2.6)
	w.solids.append({"kind": "foerderband", "c": Vector3(34, b.h(34, 108), 108), "yaw": 0.5, "seed": 0})
	w.add_box(Vector3(34, 6.0, 108), Vector3(2.0, 2.0, 2.0), 0.5, "foerderband")
	w.solids.append({"kind": "bagger", "c": Vector3(-14, b.h(-14, 112), 112), "yaw": 2.2, "seed": 0})
	w.add_box(Vector3(-14, 6.5, 112), Vector3(2.2, 2.0, 2.6), 2.2, "bagger")
	b.block("halle", Vector3(-20, b.h(-20, 222), 222), Vector3(22, 5.0, 11), PI, Color8(196, 160, 60), {"tore": 3, "text": "STEINBRUCH"})
	for q: Vector2 in [Vector2(20, 88), Vector2(2, 92), Vector2(28, 126)]:
		w.solids.append({"kind": "halde", "c": Vector3(q.x, b.h(q.x, q.y), q.y), "yaw": 0.0, "seed": int(q.x)})
		w.add_post(Vector3(q.x, b.h(q.x, q.y), q.y), 4.6, 3.0, "halde")
	b.scatter(1500, ["fels", "fels", "gras"], 5.0)
	b.scatter(1600, ["baum_nadel", "baum_laub", "busch"], 9.0, true, Rect2(),
		func(x: float, z: float) -> float: return smoothstep(230.0, 275.0, Vector2(x, z).length()))
	_edge(b)
	_spawn(w, p, 6)
	return w


## Unsichtbare Grenze am Kartenrand.
static func _edge(b: SLBuild) -> void:
	var o := b.w.size / 2.0 - 5.0
	var c: Array[Vector2] = [Vector2(-o, -o), Vector2(o, -o), Vector2(o, o), Vector2(-o, o), Vector2(-o, -o)]
	for k in 4:
		b.w.add_rail(Vector3(c[k].x, -50, c[k].y), Vector3(c[k + 1].x, 200, c[k + 1].y), 100.0, "rand")
