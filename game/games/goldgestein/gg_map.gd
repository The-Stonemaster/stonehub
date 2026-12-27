class_name GGMap
extends RefCounted
## Karte von Goldgestein: ein Steinbruch (256 × 256 m) – Sohle (y = 0), Bermen im Westen und Norden (y = 7),
## Felswände bis zum bewaldeten Rand (y ≈ 14), Rampen auf die Bermen, Teich, Anlagenplatz mit Laderampe,
## Betriebshof und fünf Schürffelder. Die Karte entsteht immer gleich (fester Zufallswert); im Spielstand stehen
## nur die Veränderungen.
##
## Achsen: x nach Osten, z nach Süden (−z = Norden).

const SEED := 20261207
const CENTER := Vector2(-4, -4)
const FLOOR_Y := 0.0
const BENCH_Y := 7.0
const RIM_Y := 14.0
const RISER := 4.5

## Anlagenplatz: Laderampe von Westen (Fuß → Plattform), Aufgabebunker der Anlage am Ostende der Plattform
const PAD_RECT := Rect2(22, -17, 30, 24)
const RAMP_FOOT := Vector2(2, -6)
const RAMP_TOP := Vector2(18, -6)
const PLATFORM := Rect2(18, -13, 11.5, 21.0)      ## Kipp-Bühne: Aufgabebunker (Norden) und Vorratsbunker (Süden), beide an der Ostkante
const PLATFORM_Y := 2.0
const RAMP_HALF_W := 4.0
## Anschlagkante vor den Trichtern: Betonschwelle über die ganze Ostkante der Bühne. Räder und Ketten kommen nicht
## über STOP_X hinaus (GGVehicle), Mulde, Schaufel und Löffel reichen darüber hinweg.
const STOP_X := 29.05
const STOP_H := 0.6
const HOPPER_POS := Vector3(31.8, 0.0, -6.0)      ## Mitte des Aufgabebunkers der Anlage (Boden)
const PLANT_POS := Vector3(37.0, 0.0, -6.0)       ## Bezugspunkt der Anlage
const BUNKER_POS := Vector3(32.6, 0.0, 2.6)       ## Vorratsbunker neben dem Aufgabebunker (Öffnung an der Bühne)
const TAILS_SHORT := Vector3(47.5, 2.6, -6.0)     ## Abwurf der kurzen Austragsrinne
const TAILS_LONG := Vector3(55.0, 5.2, -4.0)      ## Abwurf des langen Haldenbands
const STACKER_PIVOT := Vector3(46.5, 0.0, -6.0)   ## Drehpunkt des Schwenk-Haldenbands
const POND_C := Vector2(20, -32)
const POND_R := 11.0
const YARD_RECT := Rect2(20, 16, 32, 22)          ## Betriebshof
const PARKING := [
	Vector3(25, 0, 21), Vector3(31, 0, 21), Vector3(37, 0, 21), Vector3(43, 0, 21), Vector3(49, 0, 21),
	Vector3(25, 0, 31), Vector3(31, 0, 31), Vector3(37, 0, 31), Vector3(43, 0, 31), Vector3(49, 0, 31),
	Vector3(18, 0, 24), Vector3(18, 0, 31)]
const PARKING_YAW := 0.0                          ## Blick nach Norden

## Rampen: Punkte (x, z) mit Höhe am Anfang und Ende
const RAMPS := [
	{"pts": [Vector2(-50, 30), Vector2(-64, 8), Vector2(-71, -15)], "y0": FLOOR_Y, "y1": BENCH_Y},
	{"pts": [Vector2(-44, -30), Vector2(-30, -56), Vector2(-12, -72)], "y0": FLOOR_Y, "y1": BENCH_Y},
]
const ROADS := [
	[Vector2(2, -6), Vector2(-6, 6), Vector2(-14, 26), Vector2(-26, 32)],
	[Vector2(2, -6), Vector2(-6, -20), Vector2(-16, -36), Vector2(-30, -42), Vector2(-44, -30)],
	[Vector2(-14, 26), Vector2(-36, 36), Vector2(-50, 30)],
	[Vector2(2, -6), Vector2(12, 10), Vector2(24, 18)],
]

var terrain: GGTerrain
var trees: Array[Vector4] = []     ## x, y, z, Art (0 Fichte, 1 Birke, 2 Busch)
var rocks: Array[Vector4] = []     ## x, y, z, Größe
var claim_boxes := {}              ## Nummer → Rect2 (Bereich des Schürffelds)

var _rf := PackedFloat32Array()    ## Radius der Sohle je Winkelstufe
var _wb := PackedFloat32Array()    ## Breite der Berme je Winkelstufe
var _rr := PackedFloat32Array()    ## Höhenschwankung am Rand je Winkelstufe
const ANG := 720


func generate() -> GGTerrain:
	terrain = GGTerrain.new()
	terrain.setup_arrays()
	var t := terrain
	var noise := FastNoiseLite.new()
	noise.seed = SEED
	noise.frequency = 0.035
	var fine := FastNoiseLite.new()
	fine.seed = SEED + 7
	fine.frequency = 0.21
	var gn := FastNoiseLite.new()
	gn.seed = SEED + 13
	gn.frequency = 0.09
	# Form der Grube je Winkel
	_rf.resize(ANG)
	_wb.resize(ANG)
	_rr.resize(ANG)
	for a in ANG:
		var th := TAU * a / ANG - PI
		var rf := 58.0 + 3.0 * sin(3.0 * th + 1.0) + 2.0 * sin(5.0 * th + 2.3)
		# Bermen im Westen und Norden (um −135°), sonst steigt die Wand direkt bis zum Rand
		var dth := absf(wrapf(th + PI * 0.75, -PI, PI))
		var wb := 23.0 * (1.0 - smoothstep(deg_to_rad(62.0), deg_to_rad(92.0), dth))
		_rf[a] = rf
		_wb[a] = wb
		_rr[a] = 0.9 * sin(7.0 * th) + 0.6 * sin(11.0 * th + 0.7)
	var np := GGTerrain.NP
	for j in np:
		var z := GGTerrain.Z0 + j * GGTerrain.RES
		for i in np:
			var x := GGTerrain.X0 + i * GGTerrain.RES
			var k := j * np + i
			var dx := x - CENTER.x
			var dz := z - CENTER.y
			var r := sqrt(dx * dx + dz * dz)
			var a := int((atan2(dz, dx) + PI) / TAU * ANG) % ANG
			var rf := _rf[a]
			var wb := _wb[a]
			var y := 0.0
			var kind := GGTerrain.VK.BANK
			var soil := 0.8
			var rim_y := RIM_Y + _rr[a]
			var s := r - rf
			var edge := INF                  # Abstand hinter der Oberkante der Wand (Rand)
			if s < 0.0:
				y = FLOOR_Y + noise.get_noise_2d(x, z) * 0.35
			elif wb > 2.0:
				if s < RISER:
					y = lerpf(FLOOR_Y, BENCH_Y, _riser(s / RISER))
					soil = 0.0
					kind = GGTerrain.VK.FELS
				elif s < RISER + wb:
					y = BENCH_Y + noise.get_noise_2d(x * 1.3, z * 1.3) * 0.3 * smoothstep(0.0, 3.0, minf(s - RISER, RISER + wb - s))
					soil = 0.5
				elif s < RISER * 2.0 + wb:
					y = lerpf(BENCH_Y, rim_y, _riser((s - RISER - wb) / RISER))
					soil = 0.0
					kind = GGTerrain.VK.FELS
				else:
					edge = s - RISER * 2.0 - wb
			else:
				if s < RISER * 2.0:
					y = lerpf(FLOOR_Y, rim_y, _riser(s / (RISER * 2.0)))
					soil = 0.0
					kind = GGTerrain.VK.FELS
				else:
					edge = s - RISER * 2.0
			if edge < INF:
				y = rim_y + (noise.get_noise_2d(x * 0.7, z * 0.7) * 1.6 + edge * 0.015) * smoothstep(0.0, 8.0, edge)
				soil = 1.0
				kind = GGTerrain.VK.GRAS if noise.get_noise_2d(x * 2.1, z * 2.1) > -0.15 else GGTerrain.VK.WALDBODEN
			# Fels bekommt kleine Kanten
			if kind == GGTerrain.VK.FELS:
				y += fine.get_noise_2d(x, z) * 0.25
			t.nat0[k] = y
			t.base[k] = y - soil
			t.pay[k] = y - soil
			t.skind[k] = kind
	_carve_ramps()
	_carve_pond(noise)
	_carve_site()
	_paint_roads()
	_place_claims(gn)
	# Ränder der Karte: Fels, damit dort nichts gegraben wird
	for k in np * np:
		var i := k % np
		var j := k / np
		if i < 3 or j < 3 or i > np - 4 or j > np - 4:
			t.base[k] = t.nat0[k]
			t.pay[k] = t.nat0[k]
	t.water_y = -0.45
	t.water_rect = Rect2(POND_C - Vector2(POND_R + 4, POND_R + 4), Vector2(POND_R + 4, POND_R + 4) * 2.0)
	t.finish_generation()
	_place_trees(noise)
	return t


static func _riser(s: float) -> float:
	# steil mit kleinen Kanten oben und unten
	s = clampf(s, 0.0, 1.0)
	return s * s * (3.0 - 2.0 * s) * 0.9 + s * 0.1


# --- Einzelheiten ---------------------------------------------------------------------------------------------

func _box(rect: Rect2) -> Array:
	var r := GGTerrain.RES
	return [clampi(int((rect.position.x - GGTerrain.X0) / r), 0, GGTerrain.N),
		clampi(int((rect.position.y - GGTerrain.Z0) / r), 0, GGTerrain.N),
		clampi(int(ceilf((rect.end.x - GGTerrain.X0) / r)), 0, GGTerrain.N),
		clampi(int(ceilf((rect.end.y - GGTerrain.Z0) / r)), 0, GGTerrain.N)]


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	## Rückgabe: (Abstand, Anteil t entlang a→b)
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return Vector2(p.distance_to(a + ab * t), t)


func _carve_ramps() -> void:
	var t := terrain
	var np := GGTerrain.NP
	for rd: Dictionary in RAMPS:
		var pts: Array = rd["pts"]
		var total := 0.0
		for s in pts.size() - 1:
			total += (pts[s] as Vector2).distance_to(pts[s + 1])
		var bb := Rect2(pts[0], Vector2.ZERO)
		for p: Vector2 in pts:
			bb = bb.expand(p)
		bb = bb.grow(12.0)
		var b := _box(bb)
		for j in range(b[1], b[3] + 1):
			for i in range(b[0], b[2] + 1):
				var k := j * np + i
				var p := Vector2(GGTerrain.X0 + i * GGTerrain.RES, GGTerrain.Z0 + j * GGTerrain.RES)
				var best := INF
				var along := 0.0
				var acc := 0.0
				for s in pts.size() - 1:
					var a: Vector2 = pts[s]
					var c: Vector2 = pts[s + 1]
					var dd := _seg_dist(p, a, c)
					if dd.x < best:
						best = dd.x
						along = acc + dd.y * a.distance_to(c)
					acc += a.distance_to(c)
				var yr := lerpf(float(rd["y0"]), float(rd["y1"]), along / total)
				var half := 4.5
				if best > half + 5.0:
					continue
				var y0 := t.nat0[k]
				var y := yr
				if best > half:
					# Böschung neben der Rampe: zur ursprünglichen Höhe hin (steil, Fels)
					var w := (best - half) / 5.0
					y = lerpf(yr, y0, smoothstep(0.0, 1.0, w))
					if absf(y - y0) < 0.05:
						continue
				t.nat0[k] = y
				t.base[k] = y - (0.15 if best <= half else 0.0)
				t.pay[k] = t.base[k]
				t.skind[k] = GGTerrain.VK.WEG if best <= half else GGTerrain.VK.FELS


func _carve_pond(noise: FastNoiseLite) -> void:
	var t := terrain
	var np := GGTerrain.NP
	var b := _box(Rect2(POND_C - Vector2(POND_R + 5, POND_R + 5), Vector2(POND_R + 5, POND_R + 5) * 2.0))
	for j in range(b[1], b[3] + 1):
		for i in range(b[0], b[2] + 1):
			var k := j * np + i
			var x := GGTerrain.X0 + i * GGTerrain.RES
			var z := GGTerrain.Z0 + j * GGTerrain.RES
			var d := Vector2(x, z).distance_to(POND_C) + noise.get_noise_2d(x * 3.0, z * 3.0) * 1.6
			if d < POND_R:
				var y := -2.3 * (1.0 - (d / POND_R) * (d / POND_R)) - 0.55
				t.nat0[k] = y
				t.base[k] = y - 0.5
				t.pay[k] = t.base[k]
				t.skind[k] = GGTerrain.VK.SCHLAMM if y < -0.6 else GGTerrain.VK.SAND
			elif d < POND_R + 3.0 and t.nat0[k] < 1.0:
				t.skind[k] = GGTerrain.VK.SAND
				t.nat0[k] = minf(t.nat0[k], lerpf(-0.55, t.nat0[k], (d - POND_R) / 3.0))


func _carve_site() -> void:
	var t := terrain
	var np := GGTerrain.NP
	# Anlagenplatz und Betriebshof: eben, Beton bzw. verdichteter Kies
	for rect: Rect2 in [PAD_RECT, YARD_RECT]:
		var b := _box(rect)
		for j in range(b[1], b[3] + 1):
			for i in range(b[0], b[2] + 1):
				var k := j * np + i
				t.nat0[k] = 0.0
				t.base[k] = 0.0 if rect == PAD_RECT else -0.3
				t.pay[k] = t.base[k]
				t.skind[k] = GGTerrain.VK.BETON if rect == PAD_RECT else GGTerrain.VK.WEG
	# Laderampe und Plattform aus Beton
	var bb := _box(Rect2(RAMP_FOOT.x - 1.0, RAMP_FOOT.y - RAMP_HALF_W - 4.0, PLATFORM.end.x - RAMP_FOOT.x + 1.0,
		RAMP_HALF_W * 2.0 + 8.0).merge(PLATFORM.grow(2.0)))
	for j in range(bb[1], bb[3] + 1):
		for i in range(bb[0], bb[2] + 1):
			var k := j * np + i
			var x := GGTerrain.X0 + i * GGTerrain.RES
			var z := GGTerrain.Z0 + j * GGTerrain.RES
			var y := 0.0
			var side := absf(z - RAMP_FOOT.y)
			if x >= PLATFORM.position.x:
				if PLATFORM.has_point(Vector2(x, z)) or (x <= PLATFORM.end.x and absf(z - PLATFORM.get_center().y) <= PLATFORM.size.y / 2.0 + 0.01):
					y = PLATFORM_Y
				elif x <= PLATFORM.end.x + 0.01:
					var out := absf(z - PLATFORM.get_center().y) - PLATFORM.size.y / 2.0
					y = maxf(0.0, PLATFORM_Y - out * 2.2)
			else:
				var s := clampf((x - RAMP_FOOT.x) / (RAMP_TOP.x - RAMP_FOOT.x), 0.0, 1.0)
				var yr := PLATFORM_Y * s
				if side <= RAMP_HALF_W:
					y = yr
				else:
					y = maxf(0.0, yr - (side - RAMP_HALF_W) * 2.2)
			if y > 0.0 or (x >= RAMP_FOOT.x and side <= RAMP_HALF_W):
				t.nat0[k] = maxf(t.nat0[k], y)
				t.base[k] = t.nat0[k]
				t.pay[k] = t.nat0[k]
				t.skind[k] = GGTerrain.VK.BETON


func _paint_roads() -> void:
	var t := terrain
	var np := GGTerrain.NP
	for pts: Array in ROADS:
		var bb := Rect2(pts[0], Vector2.ZERO)
		for p: Vector2 in pts:
			bb = bb.expand(p)
		var b := _box(bb.grow(4.0))
		for j in range(b[1], b[3] + 1):
			for i in range(b[0], b[2] + 1):
				var k := j * np + i
				if t.skind[k] != GGTerrain.VK.BANK:
					continue
				var p := Vector2(GGTerrain.X0 + i * GGTerrain.RES, GGTerrain.Z0 + j * GGTerrain.RES)
				for s in pts.size() - 1:
					if _seg_dist(p, pts[s], pts[s + 1]).x < 3.0:
						t.skind[k] = GGTerrain.VK.WEG
						break


func _place_claims(gn: FastNoiseLite) -> void:
	var t := terrain
	var np := GGTerrain.NP
	for c: Dictionary in GGDefs.CLAIMS:
		var id := int(c["id"])
		var center: Vector2 = c["c"]
		var rad: Vector2 = c["r"]
		var rot := float(c["rot"])
		var ext := maxf(rad.x, rad.y) + 1.0
		var rect := Rect2(center - Vector2(ext, ext), Vector2(ext, ext) * 2.0)
		claim_boxes[id] = rect
		var b := _box(rect)
		var ca := cos(rot)
		var sa := sin(rot)
		for j in range(b[1], b[3] + 1):
			for i in range(b[0], b[2] + 1):
				var k := j * np + i
				var p := Vector2(GGTerrain.X0 + i * GGTerrain.RES, GGTerrain.Z0 + j * GGTerrain.RES) - center
				var lx := p.x * ca + p.y * sa
				var lz := -p.x * sa + p.y * ca
				var e2 := (lx / rad.x) * (lx / rad.x) + (lz / rad.y) * (lz / rad.y)
				if e2 >= 1.0:
					continue
				var lens := sqrt(1.0 - e2)
				var top := t.nat0[k]
				var abr := 0.8 + (float(c["abraum"]) - 0.8) * lens
				var kies := float(c["kies"]) * lens
				t.pay[k] = top - abr
				t.base[k] = top - abr - kies
				t.claim[k] = id
				var g := gn.get_noise_2d(p.x + id * 300.0, p.y) * 0.5 + 0.5
				t.grade[k] = float(c["grade"]) * (0.55 + 0.9 * g)
				if e2 < 0.92:
					t.skind[k] = GGTerrain.VK.ABRAUM


func _place_trees(noise: FastNoiseLite) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 99
	var t := terrain
	var tries := 0
	while trees.size() < 340 and tries < 12000:
		tries += 1
		var x := rng.randf_range(-124.0, 124.0)
		var z := rng.randf_range(-124.0, 124.0)
		var k := t.index_at(x, z)
		if k < 0:
			continue
		var kind := t.skind[k]
		if kind != GGTerrain.VK.GRAS and kind != GGTerrain.VK.WALDBODEN:
			continue
		# Abstand zur Kante: nicht direkt am Abbruch
		var low := minf(minf(t.height_at(x + 4, z), t.height_at(x - 4, z)), minf(t.height_at(x, z + 4), t.height_at(x, z - 4)))
		if t.nat0[k] - low > 1.2:
			continue
		var dens := noise.get_noise_2d(x * 1.7 + 40.0, z * 1.7) * 0.5 + 0.5
		if rng.randf() > 0.35 + dens * 0.65:
			continue
		var ok := true
		for tr in trees:
			if Vector2(tr.x - x, tr.z - z).length_squared() < 16.0:
				ok = false
				break
		if not ok:
			continue
		var kind_t := 0 if rng.randf() < 0.62 else (1 if rng.randf() < 0.6 else 2)
		trees.append(Vector4(x, t.nat0[k], z, kind_t + rng.randf_range(0.0, 0.9)))
	# Felsbrocken am Fuß der Wände und auf den Bermen
	tries = 0
	while rocks.size() < 60 and tries < 6000:
		tries += 1
		var x := rng.randf_range(-100.0, 100.0)
		var z := rng.randf_range(-100.0, 100.0)
		var k := t.index_at(x, z)
		if k < 0 or t.skind[k] != GGTerrain.VK.BANK:
			continue
		var steep := maxf(maxf(t.height_at(x + 3, z), t.height_at(x - 3, z)), maxf(t.height_at(x, z + 3), t.height_at(x, z - 3))) - t.nat0[k]
		if steep < 2.0:
			continue
		rocks.append(Vector4(x, t.nat0[k], z, rng.randf_range(0.5, 1.4)))


# --- Hilfen ---------------------------------------------------------------------------------------------------

## Nummer des Schürffelds an der Stelle (0 = keins).
func claim_at(x: float, z: float) -> int:
	var k := terrain.index_at(x, z)
	return 0 if k < 0 else terrain.claim[k]


static func claim_center(id: int) -> Vector2:
	return GGDefs.claim(id).get("c", Vector2.ZERO)
