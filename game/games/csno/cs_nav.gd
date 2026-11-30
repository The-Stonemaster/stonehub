class_name CSNav
extends RefCounted
## Navigation für die Bots: Raster (0,5 m) aus den Kartendaten, Wege mit Godots AStarGrid2D,
## danach geglättet (Punkte überspringen, solange der direkte Weg frei ist).
## Gesperrt sind Zellen in Hindernissen (mit Abstand für die Spielfigur) und an Kanten (Höhensprung).

const CLEARANCE := 0.42     ## Abstand zu Hindernissen (Radius der Spielfigur)
const MAX_STEP := 0.32      ## größter Höhenunterschied zwischen Nachbarzellen

var w := 0
var h := 0
var heights := PackedFloat32Array()
var blocked := PackedByteArray()     ## 1 = nicht begehbar
var raw_free := PackedByteArray()    ## 1 = frei von Hindernissen (vor dem Sperren von Kanten)
var astar: AStarGrid2D
var map: CSMap


func build(m: CSMap) -> void:
	map = m
	w = int(CSMap.SIZE.x / CSMap.CELL)
	h = int(CSMap.SIZE.y / CSMap.CELL)
	heights.resize(w * h)
	blocked.resize(w * h)
	raw_free.resize(w * h)
	for j in h:
		for i in w:
			var p := cell_center(Vector2i(i, j))
			heights[j * w + i] = m.height_at(p.x, p.z)
			blocked[j * w + i] = 0
	# Hindernisse ins Raster eintragen (mit Abstand)
	for s: Dictionary in m.solids:
		if not s["nav"]:
			continue
		var lo: Vector3 = s["lo"]
		var hi: Vector3 = s["hi"]
		var c0 := cell_of(Vector3(lo.x - CLEARANCE, 0, lo.z - CLEARANCE))
		var c1 := cell_of(Vector3(hi.x + CLEARANCE, 0, hi.z + CLEARANCE))
		for j in range(maxi(c0.y, 0), mini(c1.y, h - 1) + 1):
			for i in range(maxi(c0.x, 0), mini(c1.x, w - 1) + 1):
				var p := cell_center(Vector2i(i, j))
				if p.x < lo.x - CLEARANCE or p.x > hi.x + CLEARANCE or p.z < lo.z - CLEARANCE or p.z > hi.z + CLEARANCE:
					continue
				var y := heights[j * w + i]
				# blockiert, wenn das Hindernis den Körper (0,25–1,8 m über dem Boden) schneidet
				if hi.y > y + 0.25 and lo.y < y + 1.8:
					blocked[j * w + i] = 1
	for k in w * h:
		raw_free[k] = 1 - blocked[k]
	# Kanten sperren (beide Seiten eines Höhensprungs)
	var edge := PackedByteArray()
	edge.resize(w * h)
	for j in h:
		for i in w:
			var y := heights[j * w + i]
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ni: int = i + d.x
				var nj: int = j + d.y
				if ni < 0 or nj < 0 or ni >= w or nj >= h:
					continue
				if absf(heights[nj * w + ni] - y) > MAX_STEP:
					edge[j * w + i] = 1
	for k in w * h:
		if edge[k] == 1:
			blocked[k] = 1
	# Rand des Rasters sperren
	for i in w:
		blocked[i] = 1
		blocked[(h - 1) * w + i] = 1
	for j in h:
		blocked[j * w] = 1
		blocked[j * w + w - 1] = 1
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, w, h)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for j in h:
		for i in w:
			if blocked[j * w + i] == 1:
				astar.set_point_solid(Vector2i(i, j), true)
			elif _near_blocked(i, j):
				# etwas Abstand zu Wänden bevorzugen
				astar.set_point_weight_scale(Vector2i(i, j), 1.6)


func _near_blocked(i: int, j: int) -> bool:
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var ni := i + di
			var nj := j + dj
			if ni >= 0 and nj >= 0 and ni < w and nj < h and blocked[nj * w + ni] == 1:
				return true
	return false


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x - CSMap.MIN.x) / CSMap.CELL)), int(floor((p.z - CSMap.MIN.y) / CSMap.CELL)))


func cell_center(c: Vector2i) -> Vector3:
	var x := CSMap.MIN.x + (c.x + 0.5) * CSMap.CELL
	var z := CSMap.MIN.y + (c.y + 0.5) * CSMap.CELL
	var y := 0.0
	if c.x >= 0 and c.y >= 0 and c.x < w and c.y < h and not heights.is_empty():
		y = heights[c.y * w + c.x]
	return Vector3(x, y, z)


func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h


func is_walkable_cell(c: Vector2i) -> bool:
	return in_grid(c) and blocked[c.y * w + c.x] == 0


func is_walkable_raw(c: Vector2i) -> bool:
	return in_grid(c) and raw_free[c.y * w + c.x] == 1


func is_walkable(p: Vector3) -> bool:
	return is_walkable_cell(cell_of(p))


## Nächste begehbare Zelle (Spiralsuche).
func nearest_walkable(p: Vector3, max_r := 8) -> Vector2i:
	var c := cell_of(p)
	if is_walkable_cell(c):
		return c
	for r in range(1, max_r + 1):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if absi(di) != r and absi(dj) != r:
					continue
				var n := Vector2i(c.x + di, c.y + dj)
				if is_walkable_cell(n):
					var d := cell_center(n).distance_squared_to(p)
					if d < best_d:
						best_d = d
						best = n
		if best.x >= 0:
			return best
	return c


## Weg als Punktfolge (Bodenhöhe), geglättet. Leer, wenn es keinen Weg gibt.
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := nearest_walkable(from)
	var b := nearest_walkable(to)
	var out := PackedVector3Array()
	if not is_walkable_cell(a) or not is_walkable_cell(b):
		return out
	var ids := astar.get_id_path(a, b)
	if ids.is_empty():
		return out
	# Glätten: von jedem Punkt aus so weit springen, wie der direkte Weg frei ist
	var i := 0
	out.append(cell_center(ids[0]))
	while i < ids.size() - 1:
		var j := ids.size() - 1
		while j > i + 1 and not clear_line(ids[i], ids[j]):
			j -= 1
		out.append(cell_center(ids[j]))
		i = j
	# letzter Punkt: genaues Ziel, wenn es begehbar ist
	if is_walkable(to) and out.size() > 0:
		out[out.size() - 1] = Vector3(to.x, heights[b.y * w + b.x], to.z)
	return out


## Ist die gerade Linie zwischen zwei Zellen begehbar (keine gesperrte Zelle, keine Stufe)?
func clear_line(a: Vector2i, b: Vector2i) -> bool:
	var dx := absi(b.x - a.x)
	var dy := absi(b.y - a.y)
	var n := maxi(dx, dy)
	if n == 0:
		return true
	var last_y := heights[a.y * w + a.x]
	# doppelt so fein abtasten, damit diagonale Ecken nicht übersprungen werden
	var steps := n * 2
	for k in range(1, steps + 1):
		var t := float(k) / steps
		var fx := lerpf(a.x + 0.5, b.x + 0.5, t)
		var fy := lerpf(a.y + 0.5, b.y + 0.5, t)
		var c := Vector2i(int(fx), int(fy))
		if not is_walkable_cell(c):
			return false
		var y := heights[c.y * w + c.x]
		if absf(y - last_y) > MAX_STEP:
			return false
		last_y = y
	return true


static func path_length(path: PackedVector3Array) -> float:
	var d := 0.0
	for i in range(1, path.size()):
		d += path[i - 1].distance_to(path[i])
	return d


## Zufällige begehbare Stelle in der Nähe (für kleine Ausweichbewegungen).
func random_near(p: Vector3, r: float, rng: RandomNumberGenerator) -> Vector3:
	for _t in 12:
		var q := p + Vector3(rng.randf_range(-r, r), 0, rng.randf_range(-r, r))
		var c := cell_of(q)
		if is_walkable_cell(c) and clear_line(cell_of(p), c):
			return Vector3(q.x, heights[c.y * w + c.x], q.z)
	return p


func height_at_cell(p: Vector3) -> float:
	var c := cell_of(p)
	if not in_grid(c):
		return 0.0
	return heights[c.y * w + c.x]
