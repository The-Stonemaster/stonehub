class_name TRWorld
extends TRGround
## Die Karte von Tractioneer: ein kleines Tal (288 × 288 m) mit drei Hügeln (Rundhügel, Steilhang,
## Felskuppe), Feldweg-Rundkurs, Tal mit Matschteich und Schlammpiste, Bach mit Furt, Buckelpiste,
## Bäumen und Felsen. Alles wird beim Start aus festen Zufallswerten erzeugt (immer gleich).
##
## Gelände: Höhenraster mit 2 m Abstand, Dreiecke flach schattiert (Low Poly). Die Kollision ist
## exakt dasselbe Dreiecksnetz wie die Darstellung (keine schwebenden oder versunkenen Räder).

const SIZE := 288.0
const HALF := 144.0
const CELL := 2.0
const N := 144                ## Zellen je Seite
const V := 145                ## Punkte je Seite
const ROAD_HALF := 2.7
const TRACK_HALF := 2.1
const CHUNKS := 6
const WALL := 136.0           ## unsichtbarer Rand
const NO_WATER := -1000.0

const HILLS := [
	{"name": "Rundhügel", "pos": Vector2(-62, -48), "r": 46.0, "h": 10.0, "steep": 1.0, "dir": Vector2.ZERO},
	{"name": "Steilhang", "pos": Vector2(62, -52), "r": 46.0, "h": 14.0, "steep": 1.35, "dir": Vector2(-0.7, 0.7)},
	{"name": "Felskuppe", "pos": Vector2(24, 70), "r": 30.0, "h": 12.0, "steep": 1.0, "dir": Vector2.ZERO},
]
const VALLEY := Vector2(-5, 2)
const POND_SIZE := Vector2(40, 28)
const ROAD_POINTS := [
	Vector2(-100, 108), Vector2(-118, 55), Vector2(-116, 0), Vector2(-105, -55), Vector2(-80, -100),
	Vector2(-30, -116), Vector2(20, -113), Vector2(65, -112), Vector2(108, -98), Vector2(122, -55),
	Vector2(119, -5), Vector2(114, 40), Vector2(98, 90), Vector2(50, 116), Vector2(-10, 119), Vector2(-60, 117),
]
const TRACK_POINTS := [
	Vector2(-25, -114), Vector2(-17, -75), Vector2(-9, -35), Vector2(-5, 2), Vector2(-6, 40),
	Vector2(-14, 82), Vector2(-20, 117),
]
const STREAM_POINTS := [
	Vector2(64, 22), Vector2(80, 17), Vector2(97, 23), Vector2(115, 20), Vector2(128, 25), Vector2(141, 27),
]
const MOGULS := Rect2(-112, 58, 64, 12)   ## Buckelpiste (x, z, Länge, Breite) auf dem 2-m-Raster
const MOGUL_RES := 0.5                     ## eigenes, feineres Netz für die Buckel

var heights := PackedFloat32Array()
var surf := PackedByteArray()
var water_grid := PackedFloat32Array()
var road := PackedVector2Array()
var road_h := PackedFloat32Array()
var track := PackedVector2Array()
var track_h := PackedFloat32Array()
var stream := PackedVector2Array()
var stream_level := PackedFloat32Array()
var stream_half := PackedFloat32Array()
var stream_depth := PackedFloat32Array()
var ford := Vector2.ZERO
var pond_rect := Rect2()
var pond_level := 0.0
var puddles: Array[Rect2] = []
var spawn_pos := Vector3.ZERO
var spawn_yaw := 0.0
var trees: Array = []        ## [Position (Vector3), Art, Größe, Drehung]
var rocks: Array = []        ## [Position, Größe (Vector3), Drehung, Variante]

var road_dist := PackedFloat32Array()     ## Abstand Zellmitte → Feldweg (bis 14 m, sonst 99)
var track_dist := PackedFloat32Array()
var stream_dist := PackedFloat32Array()   ## Abstand zum Bach minus halbe Wasserbreite
var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _terrain_body: StaticBody3D
var _rocks_body: StaticBody3D
var _solid_rid := RID()
var _base := PackedFloat32Array()
var _moguls_base := 0.0
var _mog_h0 := 0.0
var _mog_h1 := 0.0
var _mog_ready := false


## Baut die Karte. visuals = false nur für Tests (keine Darstellung, nur Physik und Daten).
func build(visuals := true) -> void:
	name = "Karte"
	_noise.seed = 4711
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.011
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 3
	_detail.seed = 815
	_detail.frequency = 0.09
	_build_paths()
	_build_heights()
	road_dist = _dist_grid(road, true, null)
	track_dist = _dist_grid(track, false, null)
	stream_dist = _dist_grid(stream, false, stream_half)
	_build_surfaces()
	_build_mud()
	_place_props()
	_build_collision()
	var start := road[0]
	var ahead := road[6]
	var dir := (ahead - start).normalized()
	spawn_yaw = atan2(-dir.x, -dir.y)
	spawn_pos = Vector3(start.x, height_at(start.x, start.y) + 0.15, start.y)
	if visuals:
		_build_visuals()


# --- Abfragen (TRGround) -----------------------------------------------------------------

func surface_at(p: Vector3, collider: Object) -> int:
	if collider != null and collider == _rocks_body:
		return Surf.ROCK
	var c := _cell(p.x, p.z)
	return Surf.GRASS if c < 0 else surf[c]


func water_depth(p: Vector3) -> float:
	var c := _cell(p.x, p.z)
	if c < 0:
		return 0.0
	return maxf(0.0, water_grid[c] - p.y)


func _cell(x: float, z: float) -> int:
	var i := int(floor((x + HALF) / CELL))
	var j := int(floor((z + HALF) / CELL))
	if i < 0 or j < 0 or i >= N or j >= N:
		return -1
	return j * N + i


## Geländehöhe genau wie das Dreiecksnetz (Diagonale je Zelle im Schachbrettmuster).
func height_at(x: float, z: float) -> float:
	if _in_moguls(x, z) and _mog_ready:
		return mogul_height(x, z)
	var fx := clampf((x + HALF) / CELL, 0.0, N - 0.0001)
	var fz := clampf((z + HALF) / CELL, 0.0, N - 0.0001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var h00 := heights[j * V + i]
	var h10 := heights[j * V + i + 1]
	var h01 := heights[(j + 1) * V + i]
	var h11 := heights[(j + 1) * V + i + 1]
	if (i + j) % 2 == 0:
		# Diagonale (0,0)–(1,1)
		if tx >= tz:
			return h00 + (h10 - h00) * tx + (h11 - h10) * tz
		return h00 + (h11 - h01) * tx + (h01 - h00) * tz
	# Diagonale (1,0)–(0,1)
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func slope_at(x: float, z: float) -> float:
	var e := 1.0
	var dx := (height_at(x + e, z) - height_at(x - e, z)) / (2.0 * e)
	var dz := (height_at(x, z + e) - height_at(x, z - e)) / (2.0 * e)
	return sqrt(dx * dx + dz * dz)


# --- Wege ------------------------------------------------------------------------------

func _build_paths() -> void:
	road = _catmull(ROAD_POINTS, true, 2.0)
	track = _catmull(TRACK_POINTS, false, 2.0)
	stream = _catmull(STREAM_POINTS, false, 2.0)


## Catmull-Rom-Kurve durch die Punkte, gleichmäßig etwa alle step Meter abgetastet.
static func _catmull(pts: Array, closed: bool, step: float) -> PackedVector2Array:
	var dense := PackedVector2Array()
	var n := pts.size()
	var segs := n if closed else n - 1
	for s in segs:
		var p0: Vector2 = pts[(s - 1 + n) % n] if closed or s > 0 else pts[0]
		var p1: Vector2 = pts[s]
		var p2: Vector2 = pts[(s + 1) % n]
		var p3: Vector2 = pts[(s + 2) % n] if closed or s + 2 < n else pts[n - 1]
		var steps := 40
		for k in steps:
			var t := float(k) / steps
			var t2 := t * t
			var t3 := t2 * t
			dense.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	if not closed:
		dense.append(pts[n - 1])
	# gleichmäßig neu abtasten
	var out := PackedVector2Array([dense[0]])
	var acc := 0.0
	for i in range(1, dense.size()):
		var a := dense[i - 1]
		var b := dense[i]
		var d := a.distance_to(b)
		while acc + d >= step:
			var t := (step - acc) / d
			a = a.lerp(b, t)
			d = a.distance_to(b)
			out.append(a)
			acc = 0.0
		acc += d
	if not closed and out[out.size() - 1].distance_to(dense[dense.size() - 1]) > step * 0.3:
		out.append(dense[dense.size() - 1])
	return out


static func _smooth(values: PackedFloat32Array, radius: int, closed: bool, passes: int) -> PackedFloat32Array:
	var v := values
	var n := v.size()
	for p in passes:
		var out := PackedFloat32Array()
		out.resize(n)
		for i in n:
			var sum := 0.0
			var cnt := 0
			for k in range(-radius, radius + 1):
				var j := i + k
				if closed:
					j = (j + n) % n
				elif j < 0 or j >= n:
					continue
				sum += v[j]
				cnt += 1
			out[i] = sum / cnt
		v = out
	return v


# --- Höhen -----------------------------------------------------------------------------

func _base_height(x: float, z: float) -> float:
	var h := _noise.get_noise_2d(x, z) * 2.4 - x * 0.008
	for hill: Dictionary in HILLS:
		var d: Vector2 = Vector2(x, z) - hill["pos"]
		var dist := d.length()
		var r: float = hill["r"]
		var dir: Vector2 = hill["dir"]
		if dir != Vector2.ZERO and dist > 0.01:
			var face := maxf(0.0, d.normalized().dot(dir))
			r /= lerpf(1.0, float(hill["steep"]), smoothstep(0.0, 0.6, face))
		var t := clampf(dist / r, 0.0, 1.0)
		var bump := 0.5 + 0.5 * cos(PI * t)
		var hh: float = hill["h"]
		if hill["name"] == "Felskuppe":
			hh += _detail.get_noise_2d(x * 1.3, z * 1.3) * 1.6 * bump
		h += hh * bump
	var vd := Vector2(x, z).distance_to(VALLEY)
	h -= 3.5 * (0.5 + 0.5 * cos(PI * clampf(vd / 54.0, 0.0, 1.0)))
	# Rand: steigt an
	var e := maxf(absf(x), absf(z)) - (HALF - 24.0)
	if e > 0.0:
		var gap := 1.0 - 0.85 * (1.0 - smoothstep(6.0, 26.0, Vector2(x, z).distance_to(Vector2(144, 27))))
		h += (7.0 * smoothstep(0.0, 24.0, e) + _detail.get_noise_2d(x, z) * 1.5 * smoothstep(0.0, 24.0, e)) * gap
	return h


func _build_heights() -> void:
	heights.resize(V * V)
	_base.resize(V * V)
	for j in V:
		for i in V:
			var x := -HALF + i * CELL
			var z := -HALF + j * CELL
			var h := _base_height(x, z)
			_base[j * V + i] = h
			heights[j * V + i] = h
	# Höhenverlauf der Wege: Gelände entlang des Wegs, stark geglättet
	road_h = PackedFloat32Array()
	for p in road:
		road_h.append(_base_height(p.x, p.y) - 0.15)
	road_h = _smooth(road_h, 9, true, 3)
	track_h = PackedFloat32Array()
	for p in track:
		track_h.append(_base_height(p.x, p.y) - 0.1)
	track_h = _smooth(track_h, 6, false, 3)
	# Teich im Tal
	pond_rect = Rect2(VALLEY - POND_SIZE / 2.0, POND_SIZE)
	pond_level = _base_height(VALLEY.x, VALLEY.y) + 0.2
	# Bach: Wasserspiegel folgt dem Gelände bergab, Furt an der Kreuzung mit dem Feldweg
	_build_stream_profile()
	# Buckelpiste: eben + Buckel abwechselnd links und rechts
	# Buckelpiste: Grundhöhe am Einstieg = Feldweg, zum Ende hin sanft auf das natürliche Gelände
	var entry := Vector2(MOGULS.position.x - 4.0, MOGULS.get_center().y)
	var best := 1e9
	for k in road.size():
		var d := road[k].distance_squared_to(entry)
		if d < best:
			best = d
			_mog_h0 = road_h[k]
	_mog_h1 = _base_height(MOGULS.end.x, MOGULS.get_center().y)
	_moguls_base = (_mog_h0 + _mog_h1) * 0.5
	for j in V:
		for i in V:
			var k := j * V + i
			var x := -HALF + i * CELL
			var z := -HALF + j * CELL
			var h := heights[k]
			# Buckelpiste: Gelände auf die Grundhöhe, innen abgesenkt (dort liegt das feine Buckelnetz)
			var mm := _rect_mask(MOGULS, x, z, 8.0)
			if mm > 0.0:
				h = lerpf(h, _mogul_base(x), mm)
				if x > MOGULS.position.x + 0.1 and x < MOGULS.end.x - 0.1 and z > MOGULS.position.y + 0.1 and z < MOGULS.end.y - 0.1:
					h = _mogul_base(x) - 0.6
			# Teich: Ufer auf Spiegelhöhe, Grund bis 0,9 m tiefer
			var pm := _rect_mask(pond_rect, x, z, 12.0)
			if pm > 0.0:
				var wobble := _detail.get_noise_2d(x * 0.6, z * 0.6) * 1.8
				var inner := _rect_mask(pond_rect.grow(-4.0 + wobble), x, z, 6.0)
				h = lerpf(h, pond_level + 0.35, pm) - 0.92 * inner
			heights[k] = h
	_apply_path(track, track_h, TRACK_HALF, 4.0, pond_rect.grow(2.0))
	_apply_path(road, road_h, ROAD_HALF, 6.0, MOGULS.grow(-0.5))
	_apply_puddles()
	_apply_stream()
	_mog_ready = true


func _mogul_base(x: float) -> float:
	var t := clampf((x - MOGULS.position.x) / MOGULS.size.x, 0.0, 1.0)
	return lerpf(_mog_h0, _mog_h1, smoothstep(0.0, 1.0, t))


## Buckel abwechselnd links und rechts der Mitte: ein Rad steigt, das schräg gegenüber auch –
## die Achsen verschränken sich, bis Räder in der Luft hängen (dann hilft die Sperre).
func _mogul_bumps(x: float, z: float) -> float:
	var h := 0.0
	var cz := MOGULS.get_center().y
	for k in 11:
		var bx := -96.0 + k * 4.0
		var bz := cz + (1.2 if k % 2 == 0 else -1.2)
		var d := Vector2(x - bx, z - bz).length()
		if d < 2.4:
			h += 0.75 * (0.5 + 0.5 * cos(PI * d / 2.4))
	return h


func mogul_height(x: float, z: float) -> float:
	return _mogul_base(x) + _mogul_bumps(x, z)


func _in_moguls(x: float, z: float) -> bool:
	return x >= MOGULS.position.x and x <= MOGULS.end.x and z >= MOGULS.position.y and z <= MOGULS.end.y


## Dreiecke des feinen Buckelnetzes (je Zelle zwei, im Uhrzeigersinn von oben).
func _mogul_quads() -> Array:
	var out := []
	var nx := int(MOGULS.size.x / MOGUL_RES)
	var nz := int(MOGULS.size.y / MOGUL_RES)
	for j in nz:
		for i in nx:
			var x0 := MOGULS.position.x + i * MOGUL_RES
			var z0 := MOGULS.position.y + j * MOGUL_RES
			var p00 := Vector3(x0, mogul_height(x0, z0), z0)
			var p10 := Vector3(x0 + MOGUL_RES, mogul_height(x0 + MOGUL_RES, z0), z0)
			var p01 := Vector3(x0, mogul_height(x0, z0 + MOGUL_RES), z0 + MOGUL_RES)
			var p11 := Vector3(x0 + MOGUL_RES, mogul_height(x0 + MOGUL_RES, z0 + MOGUL_RES), z0 + MOGUL_RES)
			if (i + j) % 2 == 0:
				out.append([p00, p10, p11, p00, p11, p01])
			else:
				out.append([p00, p10, p01, p10, p11, p01])
	return out


## 1 im Rechteck, weich auf 0 abfallend über margin Meter außerhalb.
static func _rect_mask(r: Rect2, x: float, z: float, margin: float) -> float:
	var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
	var d := sqrt(dx * dx + dz * dz)
	return 1.0 - smoothstep(0.0, margin, d)


## Flacht das Gelände entlang eines Wegs auf dessen Höhenverlauf ab (Böschung blend Meter).
func _apply_path(pts: PackedVector2Array, hs: PackedFloat32Array, half: float, blend: float, skip: Rect2) -> void:
	var count := V * V
	var best_d := PackedFloat32Array()
	var best_h := PackedFloat32Array()
	best_d.resize(count)
	best_d.fill(1e9)
	best_h.resize(count)
	var reach := half + blend
	for s in pts.size() - 1:
		var a := pts[s]
		var b := pts[s + 1]
		var ha := hs[s]
		var hb := hs[s + 1]
		var i0 := maxi(0, int(floor((minf(a.x, b.x) - reach + HALF) / CELL)))
		var i1 := mini(V - 1, int(ceil((maxf(a.x, b.x) + reach + HALF) / CELL)))
		var j0 := maxi(0, int(floor((minf(a.y, b.y) - reach + HALF) / CELL)))
		var j1 := mini(V - 1, int(ceil((maxf(a.y, b.y) + reach + HALF) / CELL)))
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 1e-6)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := Vector2(-HALF + i * CELL, -HALF + j * CELL)
				var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
				var d := p.distance_to(a + ab * t)
				var k := j * V + i
				if d < best_d[k]:
					best_d[k] = d
					best_h[k] = lerpf(ha, hb, t)
	for k in count:
		var d := best_d[k]
		if d >= reach:
			continue
		var x := -HALF + (k % V) * CELL
		var z := -HALF + (k / V) * CELL
		if skip.size != Vector2.ZERO and skip.has_point(Vector2(x, z)):
			continue
		var m := 1.0 - smoothstep(half + 0.6, reach, d)
		heights[k] = lerpf(heights[k], best_h[k], m)


func _road_param_point(frac: float) -> Vector2:
	return road[int(frac * road.size()) % road.size()]


## Zwei Schlammpfützen auf dem Feldweg.
func _apply_puddles() -> void:
	puddles.clear()
	for frac in [0.07, 0.69]:
		var c := _road_param_point(frac)
		var r := Rect2(c - Vector2(5.5, 5.5), Vector2(11, 11))
		puddles.append(r)
		for j in V:
			for i in V:
				var x := -HALF + i * CELL
				var z := -HALF + j * CELL
				var d := Vector2(x, z).distance_to(c)
				if d < 5.5:
					heights[j * V + i] -= 0.38 * (0.5 + 0.5 * cos(PI * d / 5.5))


func _build_stream_profile() -> void:
	stream_level = PackedFloat32Array()
	stream_half = PackedFloat32Array()
	stream_depth = PackedFloat32Array()
	var raw := PackedFloat32Array()
	for p in stream:
		raw.append(_base_height(p.x, p.y))
	raw = _smooth(raw, 4, false, 2)
	var level := raw[0] - 0.5
	# Furt: Punkt des Bachs, der dem Feldweg am nächsten ist
	var best := 1e9
	var ford_i := 0
	for i in stream.size():
		for p in road:
			var d := stream[i].distance_squared_to(p)
			if d < best:
				best = d
				ford_i = i
	ford = stream[ford_i]
	for i in stream.size():
		level = minf(level, raw[i] - 0.6)
		var f := 1.0 - smoothstep(4.0, 9.0, float(absi(i - ford_i)) * 2.0)
		stream_level.append(level)
		stream_half.append(lerpf(2.4, 4.2, f))
		stream_depth.append(lerpf(0.85, 0.42, f))
	# Spiegel an der Furt auf Straßenhöhe beziehen: Wasser 0,4 m über dem Grund der Furt
	var road_at_ford := 0.0
	var bd := 1e9
	for k in road.size():
		var d := road[k].distance_squared_to(ford)
		if d < bd:
			bd = d
			road_at_ford = road_h[k]
	var shift := road_at_ford - 0.05 - stream_level[ford_i]
	for i in stream.size():
		var w := 1.0 - smoothstep(6.0, 30.0, float(absi(i - ford_i)) * 2.0)
		stream_level[i] += shift * w
	for i in range(1, stream.size()):
		stream_level[i] = minf(stream_level[i], stream_level[i - 1])


## Bachbett ausheben (nach den Wegen, damit die Furt im Weg liegt).
func _apply_stream() -> void:
	water_grid.resize(N * N)
	water_grid.fill(NO_WATER)
	var reach := 9.0
	for s in stream.size() - 1:
		var a := stream[s]
		var b := stream[s + 1]
		var i0 := maxi(0, int(floor((minf(a.x, b.x) - reach + HALF) / CELL)))
		var i1 := mini(V - 1, int(ceil((maxf(a.x, b.x) + reach + HALF) / CELL)))
		var j0 := maxi(0, int(floor((minf(a.y, b.y) - reach + HALF) / CELL)))
		var j1 := mini(V - 1, int(ceil((maxf(a.y, b.y) + reach + HALF) / CELL)))
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 1e-6)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := Vector2(-HALF + i * CELL, -HALF + j * CELL)
				var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
				var d := p.distance_to(a + ab * t)
				var half := lerpf(stream_half[s], stream_half[s + 1], t)
				var level := lerpf(stream_level[s], stream_level[s + 1], t)
				var depth := lerpf(stream_depth[s], stream_depth[s + 1], t)
				var is_ford := ford.distance_to(p) < 14.0
				var bank := 6.0 if is_ford else 1.8
				if d > half + bank:
					continue
				var k := j * V + i
				var carved: float
				if d <= half:
					carved = level - depth * (1.0 - smoothstep(half * 0.55, half, d))
				else:
					carved = lerpf(heights[k], level, 1.0 - smoothstep(half, half + bank, d))
				heights[k] = minf(heights[k], carved)
	# Wasserspiegel je Zelle (für Physik)
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in stream:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	for j in range(maxi(0, int((lo.y - 8.0 + HALF) / CELL)), mini(N, int((hi.y + 8.0 + HALF) / CELL) + 1)):
		for i in range(maxi(0, int((lo.x - 8.0 + HALF) / CELL)), mini(N, int((hi.x + 8.0 + HALF) / CELL) + 1)):
			var p := Vector2(-HALF + (i + 0.5) * CELL, -HALF + (j + 0.5) * CELL)
			var near := _nearest_stream(p)
			if near[0] < float(near[1]) + 1.0:
				water_grid[j * N + i] = near[2]


## [Abstand, halbe Breite, Wasserspiegel] des nächsten Bachabschnitts.
func _nearest_stream(p: Vector2) -> Array:
	var best := 1e9
	var half := 0.0
	var level := NO_WATER
	for s in stream.size() - 1:
		var a := stream[s]
		var b := stream[s + 1]
		if absf(p.x - a.x) > 14.0 and absf(p.x - b.x) > 14.0:
			continue
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
			half = lerpf(stream_half[s], stream_half[s + 1], t)
			level = lerpf(stream_level[s], stream_level[s + 1], t)
	return [best, half, level]


## Abstand jeder Zellmitte zum Weg (über die Abschnitte gerastert, nur in der Nähe; sonst 99).
## widths: optional halbe Breite je Punkt, wird abgezogen.
func _dist_grid(pts: PackedVector2Array, closed: bool, widths: Variant) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(N * N)
	g.fill(99.0)
	var reach := 14.0
	var n := pts.size()
	var segs := n if closed else n - 1
	var ws: PackedFloat32Array = widths if widths != null else PackedFloat32Array()
	for s in segs:
		var a := pts[s]
		var b := pts[(s + 1) % n]
		var i0 := maxi(0, int(floor((minf(a.x, b.x) - reach + HALF) / CELL - 0.5)))
		var i1 := mini(N - 1, int(ceil((maxf(a.x, b.x) + reach + HALF) / CELL - 0.5)))
		var j0 := maxi(0, int(floor((minf(a.y, b.y) - reach + HALF) / CELL - 0.5)))
		var j1 := mini(N - 1, int(ceil((maxf(a.y, b.y) + reach + HALF) / CELL - 0.5)))
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 1e-6)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := Vector2(-HALF + (i + 0.5) * CELL, -HALF + (j + 0.5) * CELL)
				var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
				var d := p.distance_to(a + ab * t)
				if not ws.is_empty():
					d -= lerpf(ws[s], ws[(s + 1) % n], t)
				var k := j * N + i
				if d < g[k]:
					g[k] = d
	return g


func _grid_value(g: PackedFloat32Array, x: float, z: float) -> float:
	var c := _cell(x, z)
	return 99.0 if c < 0 else g[c]


# --- Oberflächen -------------------------------------------------------------------------

func _build_surfaces() -> void:
	surf.resize(N * N)
	var mog_inner := MOGULS.grow(1.0)
	for j in N:
		for i in N:
			var x := -HALF + (i + 0.5) * CELL
			var z := -HALF + (j + 0.5) * CELL
			var p := Vector2(x, z)
			var s := Surf.GRASS
			var slope := slope_at(x, z)
			if slope > 0.75:
				s = Surf.ROCK
			var fk: Dictionary = HILLS[2]
			var to_rock := p.distance_to(fk["pos"])
			if to_rock < 15.0 and _detail.get_noise_2d(x * 2.0, z * 2.0) > -0.15:
				s = Surf.ROCK
			if mog_inner.has_point(p):
				s = Surf.DIRT
			if track_dist[j * N + i] < TRACK_HALF + 0.4:
				s = Surf.DIRT
			if road_dist[j * N + i] < ROAD_HALF + 0.4:
				s = Surf.ROAD
			if water_grid[j * N + i] > NO_WATER + 1.0:
				s = Surf.RIVERBED
			if pond_rect.grow(4.0).has_point(p) and height_at(x, z) < pond_level - 0.02:
				s = Surf.DIRT
			surf[j * N + i] = s


# --- Schlamm -----------------------------------------------------------------------------

func _build_mud() -> void:
	mud_fields.clear()
	var pond := TRMudField.new()
	pond.setup("Teich", pond_rect.grow(5.0), pond_level, 15000.0, 140000.0, height_at, 31)
	mud_fields.append(pond)
	for i in puddles.size():
		var r: Rect2 = puddles[i]
		var c := r.get_center()
		var level := height_at(c.x, c.y) + 0.3
		var f := TRMudField.new()
		f.setup("Pfütze%d" % (i + 1), r, level, 19000.0, 190000.0, height_at, 40 + i)
		mud_fields.append(f)


# --- Bäume und Felsen --------------------------------------------------------------------

func _place_props() -> void:
	trees.clear()
	rocks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var forest := FastNoiseLite.new()
	forest.seed = 99
	forest.frequency = 0.02
	var step := 5.0
	var y := -HALF + 3.0
	while y < HALF - 3.0:
		var x := -HALF + 3.0
		while x < HALF - 3.0:
			var p := Vector2(x + rng.randf_range(-2.0, 2.0), y + rng.randf_range(-2.0, 2.0))
			x += step
			var edge := maxf(absf(p.x), absf(p.y))
			var density := 0.06 + 0.45 * maxf(0.0, forest.get_noise_2d(p.x, p.y)) + smoothstep(HALF - 30.0, HALF - 14.0, edge) * 0.55
			if rng.randf() > density:
				continue
			if not _tree_ok(p):
				continue
			var kind := 0 if rng.randf() < 0.55 else 1
			if p.distance_to(VALLEY) < 70.0 and rng.randf() < 0.5:
				kind = 2
			trees.append([Vector3(p.x, height_at(p.x, p.y) - 0.1, p.y), kind, rng.randf_range(0.8, 1.45),
				rng.randf_range(0.0, TAU)])
		y += step
	# Felsen: viele auf der Felskuppe, einige verstreut, ein paar im Bach
	var fk: Vector2 = HILLS[2]["pos"]
	var tries := 0
	while rocks.size() < 16 and tries < 400:
		tries += 1
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(2.0, 24.0)
		var p := fk + Vector2(cos(a), sin(a)) * r
		if _near_paths(p, 3.0):
			continue
		var s := rng.randf_range(0.6, 2.2)
		_add_rock(p, Vector3(s * rng.randf_range(0.9, 1.4), s * rng.randf_range(0.6, 1.0), s * rng.randf_range(0.9, 1.3)), rng)
	tries = 0
	var scattered := 0
	while scattered < 22 and tries < 800:
		tries += 1
		var p := Vector2(rng.randf_range(-118.0, 118.0), rng.randf_range(-118.0, 118.0))
		if _near_paths(p, 4.0) or pond_rect.grow(6.0).has_point(p) or MOGULS.grow(5.0).has_point(p) \
				or _in_steep_corridor(p, 10.0):
			continue
		if p.distance_to(Vector2(spawn_area().x, spawn_area().z)) < 18.0:
			continue
		var s := rng.randf_range(0.4, 1.5)
		_add_rock(p, Vector3(s * 1.2, s * 0.75, s), rng)
		scattered += 1
	for k in 5:
		var i := clampi(int(stream.size() * (0.12 + k * 0.17)), 0, stream.size() - 1)
		var p := stream[i] + Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2))
		if p.distance_to(ford) < 10.0:
			continue
		var s := rng.randf_range(0.35, 0.7)
		_add_rock(p, Vector3(s * 1.3, s * 0.7, s), rng)


func spawn_area() -> Vector3:
	return Vector3(road[0].x, 0.0, road[0].y)


func _add_rock(p: Vector2, size: Vector3, rng: RandomNumberGenerator) -> void:
	var h := height_at(p.x, p.y)
	rocks.append([Vector3(p.x, h + size.y * 0.25, p.y), size, rng.randf_range(0.0, TAU), rng.randi() % 5])


func _near_paths(p: Vector2, margin: float) -> bool:
	if _grid_value(road_dist, p.x, p.y) < ROAD_HALF + margin + 1.0:
		return true
	if _grid_value(track_dist, p.x, p.y) < TRACK_HALF + margin + 1.0:
		return true
	if _grid_value(stream_dist, p.x, p.y) < margin + 1.0:
		return true
	return false


func _tree_ok(p: Vector2) -> bool:
	if absf(p.x) > HALF - 3.0 or absf(p.y) > HALF - 3.0:
		return false
	if _near_paths(p, 3.5):
		return false
	if pond_rect.grow(8.0).has_point(p) or MOGULS.grow(5.0).has_point(p):
		return false
	if p.distance_to(Vector2(road[0].x, road[0].y)) < 16.0:
		return false
	for r: Rect2 in puddles:
		if r.grow(3.0).has_point(p):
			return false
	if slope_at(p.x, p.y) > 0.7:
		return false
	var fk: Vector2 = HILLS[2]["pos"]
	if p.distance_to(fk) < 16.0:
		return false
	if _in_steep_corridor(p, 9.0):
		return false
	return true


## Schneise am Steilhang: freie Bahn vom Fuß bis zum Gipfel (keine Bäume, keine Felsen).
func _in_steep_corridor(p: Vector2, margin: float) -> bool:
	var sh: Dictionary = HILLS[1]
	var top: Vector2 = sh["pos"]
	var foot: Vector2 = top + (sh["dir"] as Vector2).normalized() * 52.0
	var ab := foot - top
	var t := clampf((p - top).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(top + ab * t) < margin


# --- Kollision ----------------------------------------------------------------------------

func _build_collision() -> void:
	var faces := PackedVector3Array()
	faces.resize(N * N * 6)
	var t := 0
	for j in N:
		for i in N:
			var q := _quad(i, j)
			# Reihenfolge im Uhrzeigersinn von oben (Vorderseite)
			for idx in [0, 1, 2, 3, 4, 5]:
				faces[t] = q[idx]
				t += 1
	_terrain_body = StaticBody3D.new()
	_terrain_body.name = "Gelaende"
	_terrain_body.collision_layer = LAYER_GROUND
	_terrain_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = false
	cs.shape = shape
	_terrain_body.add_child(cs)
	add_child(_terrain_body)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	_terrain_body.physics_material_override = pm
	var mfaces := PackedVector3Array()
	for q: Array in _mogul_quads():
		for v: Vector3 in q:
			mfaces.append(v)
	var mcs := CollisionShape3D.new()
	var mshape := ConcavePolygonShape3D.new()
	mshape.set_faces(mfaces)
	mcs.shape = mshape
	_terrain_body.add_child(mcs)
	# Felsen (Räder können darauf fahren)
	_rocks_body = StaticBody3D.new()
	_rocks_body.name = "Felsen"
	_rocks_body.collision_layer = LAYER_GROUND
	_rocks_body.collision_mask = 0
	_rocks_body.physics_material_override = pm
	add_child(_rocks_body)
	var variants := _rock_variants()
	for r: Array in rocks:
		var size: Vector3 = r[1]
		var pts: PackedVector3Array = variants[int(r[3])][1]
		var scaled := PackedVector3Array()
		for v in pts:
			scaled.append(Vector3(v.x * size.x, v.y * size.y, v.z * size.z))
		var rcs := CollisionShape3D.new()
		var convex := ConvexPolygonShape3D.new()
		convex.points = scaled
		rcs.shape = convex
		rcs.transform = Transform3D(Basis(Vector3.UP, float(r[2])), r[0])
		_rocks_body.add_child(rcs)
	# Bäume und Rand: ein Körper direkt im Physik-Server (viele Formen, keine Knoten)
	_solid_rid = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(_solid_rid, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(_solid_rid, LAYER_SOLID)
	PhysicsServer3D.body_set_collision_mask(_solid_rid, 0)
	for tr: Array in trees:
		var cyl := PhysicsServer3D.cylinder_shape_create()
		var sc: float = tr[2]
		PhysicsServer3D.shape_set_data(cyl, {"radius": 0.28 * sc, "height": 4.0})
		var pos: Vector3 = tr[0]
		PhysicsServer3D.body_add_shape(_solid_rid, cyl, Transform3D(Basis.IDENTITY, pos + Vector3(0, 2.0, 0)))
	for side in 4:
		var bx := PhysicsServer3D.box_shape_create()
		var horizontal := side < 2
		PhysicsServer3D.shape_set_data(bx, Vector3(1.0, 40.0, SIZE) if horizontal else Vector3(SIZE, 40.0, 1.0))
		var s := -1.0 if side % 2 == 0 else 1.0
		var pos := Vector3(s * (WALL + 1.0), 0.0, 0.0) if horizontal else Vector3(0.0, 0.0, s * (WALL + 1.0))
		PhysicsServer3D.body_add_shape(_solid_rid, bx, Transform3D(Basis.IDENTITY, pos))
	PhysicsServer3D.body_set_space(_solid_rid, get_world_3d().space)


func _exit_tree() -> void:
	if _solid_rid.is_valid():
		var shapes: Array[RID] = []
		for i in PhysicsServer3D.body_get_shape_count(_solid_rid):
			shapes.append(PhysicsServer3D.body_get_shape(_solid_rid, i))
		PhysicsServer3D.free_rid(_solid_rid)
		for sh in shapes:
			PhysicsServer3D.free_rid(sh)
		_solid_rid = RID()


## Die zwei Dreiecke einer Zelle (je drei Punkte, im Uhrzeigersinn von oben).
func _quad(i: int, j: int) -> Array:
	var x0 := -HALF + i * CELL
	var z0 := -HALF + j * CELL
	var p00 := Vector3(x0, heights[j * V + i], z0)
	var p10 := Vector3(x0 + CELL, heights[j * V + i + 1], z0)
	var p01 := Vector3(x0, heights[(j + 1) * V + i], z0 + CELL)
	var p11 := Vector3(x0 + CELL, heights[(j + 1) * V + i + 1], z0 + CELL)
	if (i + j) % 2 == 0:
		return [p00, p10, p11, p00, p11, p01]
	return [p00, p10, p01, p10, p11, p01]


static var _variants_cache: Array = []


static func _rock_variants() -> Array:
	if _variants_cache.is_empty():
		for k in 5:
			_variants_cache.append(TRArt.rock_mesh(300 + k, Vector3.ONE))
	return _variants_cache


# --- Darstellung --------------------------------------------------------------------------

func _build_visuals() -> void:
	_build_terrain_mesh()
	_build_ribbon(road, ROAD_HALF, true, [Color(0.47, 0.4, 0.27), Color(0.4, 0.33, 0.22), Color(0.5, 0.45, 0.3)], 0.045, Rect2())
	_build_ribbon(track, TRACK_HALF, false, [Color(0.38, 0.3, 0.2), Color(0.33, 0.25, 0.17), Color(0.4, 0.33, 0.22)], 0.04, pond_rect.grow(1.0))
	_build_water()
	for m in mud_fields:
		m.build_visual(self, Color(0.36, 0.27, 0.17), Color(0.17, 0.12, 0.07))
	_build_trees()
	_build_rocks()
	_build_backdrop()


func _terrain_color(cx: float, cz: float, s: int, ny: float, h: float) -> Color:
	var jitter := _detail.get_noise_2d(cx * 3.1, cz * 3.1) * 0.035
	var c: Color
	match s:
		Surf.ROAD, Surf.DIRT:
			# liegt unter dem Wegband; nur die Ränder sind zu sehen → grasig-erdig, damit die
			# Zellkanten neben dem glatten Band nicht als Treppe auffallen
			c = Color(0.38, 0.47, 0.23)
		Surf.ROCK:
			c = Color(0.47, 0.46, 0.43)
		Surf.RIVERBED:
			c = Color(0.43, 0.4, 0.33)
		_:
			var lush := clampf(0.5 + _noise.get_noise_2d(cx * 2.0, cz * 2.0), 0.0, 1.0)
			c = Color(0.34, 0.52, 0.2).lerp(Color(0.44, 0.56, 0.24), lush)
			if h > 8.0:
				c = c.lerp(Color(0.5, 0.55, 0.3), clampf((h - 8.0) / 8.0, 0.0, 0.5))
			if ny < 0.82:
				c = c.lerp(Color(0.45, 0.43, 0.36), clampf((0.82 - ny) * 4.0, 0.0, 0.7))
	if pond_rect.grow(6.0).has_point(Vector2(cx, cz)) and h < pond_level + 0.45 and s != Surf.ROAD:
		c = c.lerp(Color(0.36, 0.3, 0.2), clampf(1.0 - (h - pond_level) / 0.45, 0.0, 1.0))
	var wl := water_grid[_cell(cx, cz)] if _cell(cx, cz) >= 0 else NO_WATER
	if wl > NO_WATER + 1.0 and h < wl + 0.5 and s != Surf.ROAD:
		c = Color(0.55, 0.5, 0.38)
	return Color(c.r + jitter, c.g + jitter, c.b + jitter * 0.6)


func _build_moguls_mesh() -> void:
	var m := TRMesh.new()
	for q: Array in _mogul_quads():
		for t in 2:
			var a: Vector3 = q[t * 3]
			var b: Vector3 = q[t * 3 + 1]
			var c: Vector3 = q[t * 3 + 2]
			var cen := (a + b + c) / 3.0
			var bump := cen.y - _mogul_base(cen.x)
			var col := Color(0.42, 0.33, 0.22).lightened(clampf(bump * 0.35, 0.0, 0.3))
			var jitter := _detail.get_noise_2d(cen.x * 3.1, cen.z * 3.1) * 0.03
			m.tri(a, c, b, Color(col.r + jitter, col.g + jitter, col.b + jitter * 0.6))
	var mi := MeshInstance3D.new()
	mi.name = "Buckelpiste"
	mi.mesh = m.commit(null, TRArt.mat_paint())
	add_child(mi)


func _build_terrain_mesh() -> void:
	_build_moguls_mesh()
	var per := N / CHUNKS
	var mat := TRArt.mat_paint()
	for cj in CHUNKS:
		for ci in CHUNKS:
			var m := TRMesh.new()
			for j in range(cj * per, (cj + 1) * per):
				for i in range(ci * per, (ci + 1) * per):
					var q := _quad(i, j)
					var s := surf[j * N + i]
					for t in 2:
						var a: Vector3 = q[t * 3]
						var b: Vector3 = q[t * 3 + 1]
						var c: Vector3 = q[t * 3 + 2]
						var cen := (a + b + c) / 3.0
						var nrm := (c - a).cross(b - a).normalized()
						var col := _terrain_color(cen.x, cen.z, s, nrm.y, cen.y)
						# q ist im Uhrzeigersinn von oben → für tri() (gegen den Uhrzeigersinn) umdrehen
						m.tri(a, c, b, col)
			var mi := MeshInstance3D.new()
			mi.name = "Gelaende_%d_%d" % [ci, cj]
			mi.mesh = m.commit(null, mat)
			add_child(mi)


## Band entlang eines Wegs (leicht über dem Gelände): Rand, Fahrspur, Mitte, Fahrspur, Rand.
func _build_ribbon(pts: PackedVector2Array, half: float, closed: bool, cols: Array, lift: float, skip: Rect2) -> void:
	var m := TRMesh.new()
	var n := pts.size()
	var across := [-1.0, -0.62, -0.28, 0.28, 0.62, 1.0]
	var strip_col := [cols[0], cols[1], cols[2], cols[1], cols[0]]
	var rows: Array = []
	for i in n:
		var a := pts[(i - 1 + n) % n] if closed or i > 0 else pts[i]
		var b := pts[(i + 1) % n] if closed or i < n - 1 else pts[i]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var row := []
		for f: float in across:
			var p := pts[i] + side * f * half
			row.append(Vector3(p.x, height_at(p.x, p.y) + lift, p.y))
		rows.append(row)
	var segs := n if closed else n - 1
	for i in segs:
		var r0: Array = rows[i]
		var r1: Array = rows[(i + 1) % n]
		var mid := (pts[i] + pts[(i + 1) % n]) * 0.5
		if skip.size != Vector2.ZERO and skip.has_point(mid):
			continue
		var shade := 1.0 + _detail.get_noise_2d(mid.x * 4.0, mid.y * 4.0) * 0.06
		for k in 5:
			var c: Color = strip_col[k]
			c = Color(c.r * shade, c.g * shade, c.b * shade)
			m.quad_out(r0[k], r0[k + 1], r1[k + 1], r1[k], c, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.name = "Weg"
	mi.mesh = m.commit(null, TRArt.mat_paint())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;
uniform vec3 deep : source_color = vec3(0.13, 0.33, 0.36);
uniform vec3 shallow : source_color = vec3(0.32, 0.55, 0.52);
varying float v_flow;
varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	VERTEX.y += sin(v_world.x * 0.9 + t * 1.6) * 0.025 + cos(v_world.z * 1.1 - t * 1.3) * 0.02;
	v_flow = UV.x;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(v_world), dFdy(v_world)));
	if (n.y < 0.0) { n = -n; }
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	float ripple = sin(v_flow * 0.9 - TIME * 2.2) * 0.5 + 0.5;
	ALBEDO = mix(deep, shallow, 0.35 + 0.25 * ripple);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALPHA = clamp(0.62 + fres * 0.3, 0.0, 0.92);
}
"""


func _build_water() -> void:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var n := stream.size()
	var across := [-1.0, -0.5, 0.0, 0.5, 1.0]
	var dist := 0.0
	for i in n:
		var a := stream[maxi(i - 1, 0)]
		var b := stream[mini(i + 1, n - 1)]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		if i > 0:
			dist += stream[i].distance_to(stream[i - 1])
		var half := stream_half[i] + 1.4
		for f: float in across:
			var p := stream[i] + side * f * half
			verts.append(Vector3(p.x, stream_level[i], p.y))
			uvs.append(Vector2(dist, f))
	var w := across.size()
	for i in n - 1:
		for k in w - 1:
			var a := i * w + k
			var b := a + 1
			var c := a + w
			var d := c + 1
			idx.append_array([a, c, b, b, c, d])
	# Ausrichtung prüfen: Vorderseite muss nach oben zeigen
	if idx.size() >= 3:
		var p0 := verts[idx[0]]
		var p1 := verts[idx[1]]
		var p2 := verts[idx[2]]
		if (p1 - p0).cross(p2 - p0).y > 0.0:
			for t in range(0, idx.size(), 3):
				var tmp := idx[t + 1]
				idx[t + 1] = idx[t + 2]
				idx[t + 2] = tmp
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.name = "Bach"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Bäume als MultiMesh, aufgeteilt in 4 × 4 Kacheln je Art – so fallen Kacheln außerhalb von Bild
## und Schattenbereich ganz weg.
func _build_trees() -> void:
	var tiles := 4
	var tile := SIZE / tiles
	for kind in 3:
		var buckets := {}
		for t: Array in trees:
			if int(t[1]) != kind:
				continue
			var pos: Vector3 = t[0]
			var key := Vector2i(clampi(int((pos.x + HALF) / tile), 0, tiles - 1), clampi(int((pos.z + HALF) / tile), 0, tiles - 1))
			if not buckets.has(key):
				buckets[key] = []
			buckets[key].append(t)
		var mesh := TRArt.tree_mesh(kind)
		for key: Vector2i in buckets:
			var list: Array = buckets[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				var t: Array = list[i]
				var s: float = t[2]
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(t[3])).scaled(
					Vector3(s, s * (1.0 + 0.06 * sin(float(t[3]) * 3.0)), s)), t[0]))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Baeume%d_%d_%d" % [kind, key.x, key.y]
			mmi.multimesh = mm
			add_child(mmi)


func _build_rocks() -> void:
	var variants := _rock_variants()
	for v in variants.size():
		var list: Array = []
		for r: Array in rocks:
			if int(r[3]) == v:
				list.append(r)
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = variants[v][0]
		mm.instance_count = list.size()
		for i in list.size():
			var r: Array = list[i]
			var size: Vector3 = r[1]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(r[2])).scaled(size), r[0]))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Felsen%d" % v
		mmi.multimesh = mm
		add_child(mmi)


## Kulisse: Wiesenring außerhalb der Karte und ferne Berge (ohne Kollision, verschwinden im Dunst).
func _build_backdrop() -> void:
	var m := TRMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var ring := 48
	for k in ring:
		var a0 := TAU * k / ring
		var a1 := TAU * (k + 1) / ring
		var r0 := 190.0
		var r1 := 520.0
		var p0 := Vector3(cos(a0) * r0, 4.0, sin(a0) * r0)
		var p1 := Vector3(cos(a1) * r0, 4.0, sin(a1) * r0)
		var p2 := Vector3(cos(a1) * r1, 1.0, sin(a1) * r1)
		var p3 := Vector3(cos(a0) * r1, 1.0, sin(a0) * r1)
		m.quad_out(p0, p1, p2, p3, Color(0.33, 0.48, 0.24), Vector3.UP)
	# Übergang vom Kartenrand zum Ring
	for k in ring:
		var a0 := TAU * k / ring
		var a1 := TAU * (k + 1) / ring
		var e0 := _square_edge(a0)
		var e1 := _square_edge(a1)
		var p0 := Vector3(e0.x, height_at(clampf(e0.x, -HALF, HALF), clampf(e0.y, -HALF, HALF)) - 0.3, e0.y)
		var p1 := Vector3(e1.x, height_at(clampf(e1.x, -HALF, HALF), clampf(e1.y, -HALF, HALF)) - 0.3, e1.y)
		var p2 := Vector3(cos(a1) * 190.0, 4.0, sin(a1) * 190.0)
		var p3 := Vector3(cos(a0) * 190.0, 4.0, sin(a0) * 190.0)
		m.quad_out(p0, p1, p2, p3, Color(0.3, 0.45, 0.22), Vector3.UP)
	for k in 30:
		var a := TAU * k / 30.0 + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(330.0, 470.0)
		var base := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var height := rng.randf_range(45.0, 110.0)
		var width := rng.randf_range(70.0, 130.0)
		var col := Color(0.3, 0.4, 0.36).lerp(Color(0.42, 0.5, 0.52), rng.randf())
		m.cone(base, Vector3.UP, width, 0.0, height, 5, col, col, rng.randf_range(0.0, TAU))
	var mi := MeshInstance3D.new()
	mi.name = "Kulisse"
	mi.mesh = m.commit(null, TRArt.mat_paint())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Punkt auf dem Kartenrand (Quadrat) in Richtung a.
func _square_edge(a: float) -> Vector2:
	var d := Vector2(cos(a), sin(a))
	var s := HALF / maxf(absf(d.x), absf(d.y))
	return d * s


## Himmel, Sonne, Dunst.
static func make_environment(parent: Node) -> DirectionalLight3D:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.24, 0.45, 0.76)
	sm.sky_horizon_color = Color(0.66, 0.76, 0.84)
	sm.ground_horizon_color = Color(0.58, 0.64, 0.66)
	sm.ground_bottom_color = Color(0.28, 0.33, 0.28)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.74, 0.8)
	env.fog_density = 0.0024
	env.fog_sky_affect = 0.12
	var we := WorldEnvironment.new()
	we.name = "Umgebung"
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sonne"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.0
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_bias = 0.1
	sun.shadow_normal_bias = 2.0
	parent.add_child(sun)
	return sun
