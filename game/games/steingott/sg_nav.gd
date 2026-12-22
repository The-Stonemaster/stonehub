class_name SGNav
extends RefCounted
## Wegsuche für Steingott über Godots AStarGrid2D.
## Vier Raster: normales Land (Gebirge gesperrt), Steinvolk (Gebirge über Tunnel begehbar),
## Hain (Flachwasser über Ranken passierbar) und See (nur Wasser).
##
## Eine Wegsuche über die ganze Karte kostet 2–12 ms – zu viel für den Hauptthread. Darum:
##   * Wege werden im Hintergrund gesucht (WorkerThreadPool, niedrige Priorität, ein Auftrag mit bis
##     zu JOB_MAX Wegen auf einer eigenen Kopie der Raster). request() liefert einen Weg aus dem
##     Speicher oder null; pump() im Takt holt fertige Ergebnisse ab und startet den nächsten Auftrag.
##   * „Erreichbar?“ beantworten Zusammenhangsgebiete (je Raster eine Nummer je Feld), ohne Wegsuche.
##     Nach Geländeänderungen werden sie im Hintergrund neu berechnet.
##   * Geländeänderungen gelten sofort für die Raster des Hauptthreads (passable()); die Kopie für den
##     Hintergrund wird zwischen zwei Aufträgen nachgeführt. Ergebnisse eines Auftrags, während dessen
##     sich das Gelände geändert hat, werden verworfen und neu angefordert.
## Mit sync = true rechnet alles sofort im Hauptthread (für einzelne Tests).

enum { N_LAND, N_STONE, N_GROVE, N_SEA }
const GRIDS := 4
const CACHE_MAX := 900
const JOB_MAX := 10

var grids: Array[AStarGrid2D] = []
var _wgrids: Array[AStarGrid2D] = []
var cache := {}
var version := 0               ## steigt bei jeder Geländeänderung
var sync := false
var comps: Array = []

var _pending_cells := {}       ## Feld → Geländeart, noch nicht in der Kopie
var _queue: Array[String] = []
var _requests := {}            ## Schlüssel → [raster, a, b, teilweise]
var _job := -1
var _job_in: Array = []
var _job_out := {}
var _job_ver := 0
var _comp_job := -1
var _comp_terrain := PackedByteArray()   ## gehört während eines Auftrags dem Hintergrund
var _comp_next := PackedByteArray()
var _comp_out: Array = []
var _comp_dirty := false
var searched := 0              ## Zahl der Wegsuchen (für Tests)


func _init() -> void:
	for g in GRIDS:
		grids.append(_make_grid())
		_wgrids.append(_make_grid())


static func _make_grid() -> AStarGrid2D:
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, SGDefs.W, SGDefs.H)
	a.cell_size = Vector2(1, 1)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	return a


## Kosten eines Feldes je Raster (0 = gesperrt)
static func cost(grid: int, t: int) -> float:
	match grid:
		N_SEA:
			if t == SGDefs.T_SHALLOW:
				return 1.6
			return 1.0 if SGDefs.is_water(t) else 0.0
		N_STONE:
			if SGDefs.is_water(t):
				return 0.0
			if t == SGDefs.T_MOUNTAIN or t == SGDefs.T_HILLS:
				return 1.0
			if t == SGDefs.T_SNOW:
				return 1.6
			return 1.3
		N_GROVE:
			if t == SGDefs.T_SHALLOW:
				return 3.0
			if SGDefs.is_water(t) or t == SGDefs.T_MOUNTAIN or t == SGDefs.T_SNOW:
				return 0.0
			if t == SGDefs.T_FOREST:
				return 0.8
			return 1.2 if t != SGDefs.T_HILLS else 2.0
	# normales Land
	if SGDefs.is_water(t) or t == SGDefs.T_MOUNTAIN or t == SGDefs.T_SNOW:
		return 0.0
	if t == SGDefs.T_HILLS:
		return 2.2
	if t == SGDefs.T_FOREST:
		return 1.5
	if t == SGDefs.T_DESERT:
		return 1.3
	return 1.0


## Raster für Landeinheiten bzw. Bahnen einer Fraktionsart
static func land_grid(kind: int) -> int:
	if kind == SGDefs.K_STONE:
		return N_STONE
	if kind == SGDefs.K_GROVE:
		return N_GROVE
	return N_LAND


static func _apply(list: Array[AStarGrid2D], p: Vector2i, t: int) -> void:
	for g in GRIDS:
		var c := cost(g, t)
		if c <= 0.0:
			list[g].set_point_solid(p, true)
		else:
			list[g].set_point_solid(p, false)
			list[g].set_point_weight_scale(p, c)


func set_cell(x: int, y: int, t: int) -> void:
	var p := Vector2i(x, y)
	_apply(grids, p, t)
	_pending_cells[p] = t


func build(terrain: PackedByteArray) -> void:
	finish()
	fill_grids(grids, terrain)
	fill_grids(_wgrids, terrain)
	_pending_cells.clear()
	if sync:
		comps = compute_components(terrain)
		_comp_dirty = false
	else:
		# im Hintergrund; bis dahin gilt nichts als verbunden (Ausbreitung und Krieg warten kurz)
		comps = []
		_comp_next = terrain.duplicate()
		_comp_dirty = true
	invalidate()


## Füllt die Raster zeilenweise in Läufen gleicher Kosten (viel schneller als Feld für Feld)
static func fill_grids(list: Array[AStarGrid2D], terrain: PackedByteArray) -> void:
	var w := SGDefs.W
	for g in GRIDS:
		var table := PackedFloat32Array()
		table.resize(256)
		for t in SGDefs.T_COUNT:
			table[t] = cost(g, t)
		var a := list[g]
		a.fill_solid_region(a.region, false)
		a.fill_weight_scale_region(a.region, 1.0)
		for y in SGDefs.H:
			var off := y * w
			var x := 0
			while x < w:
				var c := table[terrain[off + x]]
				var x0 := x
				x += 1
				while x < w and table[terrain[off + x]] == c:
					x += 1
				if c <= 0.0:
					a.fill_solid_region(Rect2i(x0, y, x - x0, 1), true)
				elif c != 1.0:
					a.fill_weight_scale_region(Rect2i(x0, y, x - x0, 1), c)


## Zusammenhang sofort im aufrufenden Faden berechnen (Ladefaden, bevor die Welt im Spiel ist)
func compute_now() -> void:
	if _comp_dirty:
		comps = compute_components(_comp_next)
		_comp_dirty = false


## Geländeänderung: Wegspeicher leeren, Zusammenhang neu berechnen lassen
func invalidate() -> void:
	cache.clear()
	version += 1


func terrain_changed(terrain: PackedByteArray) -> void:
	invalidate()
	_comp_next = terrain.duplicate()
	_comp_dirty = true


func passable(grid: int, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= SGDefs.W or y >= SGDefs.H:
		return false
	return not grids[grid].is_point_solid(Vector2i(x, y))


## Gleiches Zusammenhangsgebiet (ohne Wegsuche). Gesperrte Felder haben keins.
func connected(grid: int, a: Vector2i, b: Vector2i) -> bool:
	if sync and _comp_dirty:
		_comp_dirty = false
		comps = compute_components(_comp_next)
	var ca := comp_of(grid, a)
	return ca >= 0 and ca == comp_of(grid, b)


static func _key(grid: int, a: Vector2i, b: Vector2i, partial: bool) -> String:
	return "%d:%d,%d:%d,%d:%d" % [grid, a.x, a.y, b.x, b.y, 1 if partial else 0]


## Weg als Feldmitten aus dem Speicher, sonst null (der Weg wird angefordert).
## Teilweise Wege (so nah wie möglich) sind erlaubt; ein leerer Weg heißt „kein Weg“.
func request(grid: int, a: Vector2i, b: Vector2i, partial := true) -> Variant:
	var key := _key(grid, a, b, partial)
	if cache.has(key):
		return cache[key]
	if sync:
		var p := _search(grids, grid, a, b, partial)
		_store(key, p)
		return p
	if not _requests.has(key):
		_requests[key] = [grid, a, b, partial]
		_queue.append(key)
	return null


## Sofort im Hauptthread (nur für Fälle, in denen der Weg kurz ist und gleich gebraucht wird)
func path_now(grid: int, a: Vector2i, b: Vector2i, partial := true) -> PackedVector2Array:
	var key := _key(grid, a, b, partial)
	if cache.has(key):
		return cache[key]
	var p := _search(grids, grid, a, b, partial)
	_store(key, p)
	return p


func _store(key: String, p: PackedVector2Array) -> void:
	if cache.size() >= CACHE_MAX:
		cache.clear()
	cache[key] = p


func _search(list: Array[AStarGrid2D], grid: int, a: Vector2i, b: Vector2i, partial: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var g := list[grid]
	searched += 1
	if g.is_in_boundsv(a) and g.is_in_boundsv(b) and not g.is_point_solid(a):
		var ids := g.get_id_path(a, b, partial)
		for p in ids:
			out.append(Vector2(p.x + 0.5, p.y + 0.5))
	return out


func pending() -> int:
	return _queue.size() + (_job_in.size() if _job >= 0 else 0)


## Im Takt aufrufen: fertige Wege übernehmen, Kopie nachführen, nächsten Auftrag starten
func pump() -> void:
	if sync:
		return
	if _comp_job >= 0 and WorkerThreadPool.is_task_completed(_comp_job):
		WorkerThreadPool.wait_for_task_completion(_comp_job)
		_comp_job = -1
		comps = _comp_out
	if _comp_dirty and _comp_job < 0:
		_comp_dirty = false
		_comp_terrain = _comp_next
		_comp_job = WorkerThreadPool.add_task(_comp_task, false, "Steingott Zusammenhang")
	if _job >= 0:
		if not WorkerThreadPool.is_task_completed(_job):
			return
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		for e: Array in _job_in:
			var key: String = e[0]
			if _job_ver == version and _job_out.has(key):
				_store(key, _job_out[key])
				_requests.erase(key)
			else:
				_queue.append(key)
		_job_in = []
		_job_out = {}
	for p: Vector2i in _pending_cells:
		_apply(_wgrids, p, int(_pending_cells[p]))
	_pending_cells.clear()
	if _queue.is_empty():
		return
	_job_in = []
	while not _queue.is_empty() and _job_in.size() < JOB_MAX:
		var key: String = _queue.pop_front()
		if not _requests.has(key) or cache.has(key):
			_requests.erase(key)
			continue
		var r: Array = _requests[key]
		_job_in.append([key, r[0], r[1], r[2], r[3]])
	if _job_in.is_empty():
		return
	_job_ver = version
	_job_out = {}
	_job = WorkerThreadPool.add_task(_job_task, false, "Steingott Wege")


func _job_task() -> void:
	for e: Array in _job_in:
		_job_out[e[0]] = _search(_wgrids, int(e[1]), e[2], e[3], bool(e[4]))


func _comp_task() -> void:
	_comp_out = compute_components(_comp_terrain)


## Vor dem Verlassen oder Neuaufbau: laufende Aufträge abwarten (jede Task-ID genau einmal)
func finish() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		for e: Array in _job_in:
			_queue.append(str(e[0]))
		_job_in = []
		_job_out = {}
	if _comp_job >= 0:
		WorkerThreadPool.wait_for_task_completion(_comp_job)
		_comp_job = -1
		comps = _comp_out
	if _comp_dirty:
		_comp_dirty = false
		comps = compute_components(_comp_next)


## Zusammenhangsgebiete je Raster. Mit der Diagonalregel der Wegsuche (diagonal nur, wenn beide Nachbarn
## frei sind) ist der Zusammenhang derselbe wie über vier Nachbarn. Darum: freie Läufe je Zeile sammeln,
## Läufe benachbarter Zeilen, die sich überlappen, vereinigen (Union-Find). Ergebnis je Raster:
## {row: Beginn der Läufe je Zeile, s/e: erstes/letztes Feld, l: Gebiet} – Abfrage per Binärsuche.
static func compute_components(terrain: PackedByteArray) -> Array:
	var out: Array = []
	var w := SGDefs.W
	var h := SGDefs.H
	for g in GRIDS:
		var table := PackedByteArray()
		table.resize(256)
		for t in SGDefs.T_COUNT:
			table[t] = 1 if cost(g, t) > 0.0 else 0
		var row := PackedInt32Array()
		row.resize(h + 1)
		var rs := PackedInt32Array()
		var re := PackedInt32Array()
		var parent := PackedInt32Array()
		var prev0 := 0
		var prev1 := 0
		for y in h:
			row[y] = rs.size()
			var off := y * w
			var x := 0
			var p := prev0
			while x < w:
				if table[terrain[off + x]] == 0:
					x += 1
					continue
				var x0 := x
				while x < w and table[terrain[off + x]] == 1:
					x += 1
				var id := rs.size()
				rs.append(x0)
				re.append(x - 1)
				parent.append(id)
				# überlappende Läufe der Zeile darüber (beide nach x sortiert)
				while p < prev1 and re[p] < x0:
					p += 1
				var q := p
				while q < prev1 and rs[q] <= x - 1:
					_union(parent, q, id)
					q += 1
			prev0 = row[y]
			prev1 = rs.size()
		row[h] = rs.size()
		var lab := PackedInt32Array()
		lab.resize(rs.size())
		var map := {}
		for i in rs.size():
			var r := _find(parent, i)
			if not map.has(r):
				map[r] = map.size()
			lab[i] = int(map[r])
		out.append({"row": row, "s": rs, "e": re, "l": lab})
	return out


static func _find(parent: PackedInt32Array, i: int) -> int:
	var r := i
	while parent[r] != r:
		r = parent[r]
	while parent[i] != r:
		var nx := parent[i]
		parent[i] = r
		i = nx
	return r


static func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[maxi(ra, rb)] = mini(ra, rb)


## Gebiet eines Feldes (-1 = gesperrt oder noch nicht berechnet)
func comp_of(grid: int, c: Vector2i) -> int:
	if comps.size() <= grid or c.x < 0 or c.y < 0 or c.x >= SGDefs.W or c.y >= SGDefs.H:
		return -1
	var d: Dictionary = comps[grid]
	var row: PackedInt32Array = d["row"]
	var rs: PackedInt32Array = d["s"]
	var re: PackedInt32Array = d["e"]
	var lo := row[c.y]
	var hi := row[c.y + 1] - 1
	while lo <= hi:
		var mid := (lo + hi) >> 1
		if re[mid] < c.x:
			lo = mid + 1
		elif rs[mid] > c.x:
			hi = mid - 1
		else:
			var lab: PackedInt32Array = d["l"]
			return lab[mid]
	return -1


static func reaches(p: PackedVector2Array, b: Vector2i, tol := 1.5) -> bool:
	if p.is_empty():
		return false
	return p[p.size() - 1].distance_to(Vector2(b.x + 0.5, b.y + 0.5)) <= tol


## Nächstes passierbares Feld im Umkreis r, sonst (-1, -1)
func nearest_passable(grid: int, c: Vector2i, r: int) -> Vector2i:
	if passable(grid, c.x, c.y):
		return c
	var best := Vector2i(-1, -1)
	var bd := 1e9
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var d := dx * dx + dy * dy
			if d < bd and d <= r * r and passable(grid, c.x + dx, c.y + dy):
				bd = d
				best = Vector2i(c.x + dx, c.y + dy)
	return best
