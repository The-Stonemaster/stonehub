class_name KWTown
extends RefCounted
## Ein Viertel: Boden, Gebäude, Schrott je Feld, Blüte und Wegsuche (Land, Waten, Luft). Der Grundriss entsteht
## aus einer festen Saat, ist also in jedem Spiel gleich; gespeichert wird nur der Schrott.
## Boden: s Sand · p Pflaster · g Wiese · h Holz · k Fels · w Wasser

const W := KWDefs.W
const H := KWDefs.H
const N := W * H

var index := 0
var ground := PackedByteArray()          ## ord() des Bodenzeichens
var solid := PackedByteArray()
var mat := PackedByteArray()             ## 0 = leer, sonst Rohstoff-Index + 1
var amount := PackedFloat32Array()
var bloom := PackedFloat32Array()        ## 0 grau … 1 blühend
var reserved := PackedInt32Array()       ## Roboter-Nummer, die das Feld ansteuert (0 = frei)
var objects: Array[Dictionary] = []      ## {art, x, y, w, h, v}
var depot := Vector2i(12, 5)
var door := Vector2i(12, 7)
var total := 0.0                         ## Schrott zu Beginn
var left := 0.0
var flags: Array[Vector2i] = []
var version := 1                         ## steigt bei jeder sichtbaren Änderung
var shore: Array[int] = []
var reach := {}                          ## weg → PackedByteArray erreichbarer Felder
var _nav := {}


static func create(i: int) -> KWTown:
	var t := KWTown.new()
	t.index = i
	t._build()
	return t


func idx(c: Vector2i) -> int:
	return c.y * W + c.x


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H


func clean() -> float:
	return clampf(1.0 - left / maxf(total, 1.0), 0.0, 1.0)


func is_water(i: int) -> bool:
	return ground[i] == 119


func _g(x: int, y: int, ch: String) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		ground[y * W + x] = ch.unicode_at(0)


func _put(art: String, x: int, y: int, w := 1, h := 1, v := 0) -> bool:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if xx < 0 or yy < 0 or xx >= W or yy >= H or solid[yy * W + xx] != 0 or is_water(yy * W + xx):
				return false
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			solid[yy * W + xx] = 1
	objects.append({"art": art, "x": x, "y": y, "w": w, "h": h, "v": v})
	return true


## Platz rund um ein Gebäude frei halten (kein weiterer Bau)
func _near_solid(x: int, y: int, w: int, h: int) -> bool:
	for yy in range(y - 1, y + h + 1):
		for xx in range(x - 1, x + w + 1):
			if xx >= 0 and yy >= 0 and xx < W and yy < H and solid[yy * W + xx] != 0:
				return true
	return false


func _build() -> void:
	ground.resize(N)
	solid.resize(N)
	mat.resize(N)
	amount.resize(N)
	bloom.resize(N)
	reserved.resize(N)
	var d: Dictionary = KWDefs.DISTRICTS[index]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(d["seed"]) * 7919
	match index:
		0: _ground_beach()
		1: _ground_oldtown()
		2: _ground_harbor()
		3: _ground_park()
		4: _ground_cliff()
	for y in range(depot.y - 1, depot.y + 4):
		for x in range(depot.x - 1, depot.x + 3):
			_g(x, y, "p")
	_put("depot", depot.x, depot.y, 2, 2)
	for k in KWDefs.district_projects(index):
		var p: Vector2i = KWDefs.PROJECTS[k]["pos"]
		for yy in range(p.y - 1, p.y + 3):
			for xx in range(p.x - 1, p.x + 3):
				if inside(Vector2i(xx, yy)) and is_water(yy * W + xx):
					_g(xx, yy, "h")
		_put("projekt:" + k, p.x, p.y, 2, 2)
	solid[idx(door)] = 2     # Vorplatz frei halten, wird unten wieder freigegeben
	solid[idx(door + Vector2i(1, 0))] = 2
	_furnish(rng)
	solid[idx(door)] = 0
	solid[idx(door + Vector2i(1, 0))] = 0
	for i in N:
		if is_water(i):
			continue
		var c := Vector2i(i % W, i / W)
		for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if inside(c + n) and is_water(idx(c + n)):
				shore.append(i)
				break
	_build_nav()
	_spread(d, rng)


# --- Grundrisse --------------------------------------------------------------------------------

func _ground_beach() -> void:
	for y in H:
		for x in W:
			var sea := 16.6 + sin(x * 0.55) * 1.1
			_g(x, y, "w" if y > sea else ("s" if y > 9 else ("h" if y > 7 else ("p" if y > 3 else "g"))))


func _ground_oldtown() -> void:
	for y in H:
		for x in W:
			_g(x, y, "g" if (x < 1 or y < 1) else "p")
	for y in H:
		if y != 6 and y != 7 and y != 15:
			_g(22, y, "w")
			_g(23, y, "w")
		else:
			_g(22, y, "h")
			_g(23, y, "h")


func _ground_harbor() -> void:
	for y in H:
		for x in W:
			var sea := x > 21 or (x > 7 and x < 15 and y > 12)
			_g(x, y, "w" if sea else ("h" if (x > 19 or y > 16 or (y > 10 and x > 5 and x < 17)) else "p"))
	for x in range(20, 26):
		_g(x, 8, "h")
		_g(x, 9, "h")


func _ground_park() -> void:
	for y in H:
		for x in W:
			var pond := pow((x - 12.0) / 3.6, 2) + pow((y - 13.5) / 2.6, 2) < 1.0
			_g(x, y, "w" if pond else ("p" if (y == 8 or x == 9 or x == 15 or y == 17) else "g"))


func _ground_cliff() -> void:
	for y in H:
		for x in W:
			var sea := x + y * 0.8 > 34.0 + sin(x * 0.7) * 1.5 or y > 17.5 + sin(x * 0.5)
			_g(x, y, "w" if sea else ("p" if (y == 8 or x == 10) else ("g" if (x * 3 + y * 5) % 7 < 4 else "k")))


func _furnish(rng: RandomNumberGenerator) -> void:
	match index:
		0:
			for x in range(1, W - 2, 3):
				if not _near_solid(x, 2, 2, 2):
					_put("haus", x, 2, 2, 2, rng.randi() % 6)
			for i in 9:
				_put("palme", rng.randi() % W, 10 + rng.randi() % 5)
			for x in range(2, W, 5):
				_put("laterne", x, 8)
			_scatter(rng, "fels", 4, 12, 16)
		1:
			for y in range(1, H - 1, 4):
				for x in range(1, 21, 4):
					if not _near_solid(x, y, 2, 2):
						_put("haus", x, y, 2, 2, rng.randi() % 6)
			for i in 10:
				_put("laterne" if i % 2 == 0 else "baum", 3 + (i % 5) * 4, 4 + (i / 5) * 8)
			for i in 6:
				_put("baum", 24, 1 + i * 3)
		2:
			for i in 34:
				var x := rng.randi() % 20
				var y := rng.randi() % 17
				var w := 2 if rng.randf() < 0.5 else 1
				if not _near_solid(x, y, w, 3 - w):
					_put("container", x, y, w, 3 - w, rng.randi() % 4)
			for y in range(1, H, 5):
				_put("poller", 20, y)
		3:
			for p: Vector2i in [Vector2i(2, 1), Vector2i(21, 2), Vector2i(21, 10), Vector2i(2, 10), Vector2i(20, 14)]:
				if not _near_solid(p.x, p.y, 2, 2):
					_put("glashaus", p.x, p.y, 2, 2)
			_scatter(rng, "baum", 30, 0, H)
			_scatter(rng, "busch", 14, 0, H)
		4:
			_scatter(rng, "fels", 24, 0, H)
			_scatter(rng, "tanne", 24, 0, H)


func _scatter(rng: RandomNumberGenerator, art: String, n: int, y0: int, y1: int) -> void:
	for i in n:
		var x := rng.randi() % W
		var y := rng.randi_range(y0, y1 - 1)
		if ground[y * W + x] != 112 and not _near_solid(x, y, 1, 1):
			_put(art, x, y, 1, 1, rng.randi() % 3)


# --- Wege --------------------------------------------------------------------------------------

func passable(i: int, way: String) -> bool:
	if way == "luft":
		return true
	if solid[i] != 0:
		return false
	return way == "waten" or not is_water(i)


func _build_nav() -> void:
	for way: String in ["land", "waten", "luft"]:
		var a := AStarGrid2D.new()
		a.region = Rect2i(0, 0, W, H)
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		a.update()
		var seen := PackedByteArray()
		seen.resize(N)
		for i in N:
			if not passable(i, way):
				a.set_point_solid(Vector2i(i % W, i / W))
			elif way == "waten" and is_water(i):
				a.set_point_weight_scale(Vector2i(i % W, i / W), 1.5)
		var stack: Array[Vector2i] = [door]
		seen[idx(door)] = 1
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := c + n
				if inside(q) and seen[idx(q)] == 0 and passable(idx(q), way):
					seen[idx(q)] = 1
					stack.append(q)
		_nav[way] = a
		reach[way] = seen


func path(from: Vector2i, to: Vector2i, way: String) -> Array[Vector2i]:
	var a: AStarGrid2D = _nav[way]
	return a.get_id_path(from, to)


# --- Schrott -----------------------------------------------------------------------------------

func _spread(d: Dictionary, rng: RandomNumberGenerator) -> void:
	var cells: Array[int] = []
	var wade: PackedByteArray = reach["waten"]
	for i in N:
		var c := Vector2i(i % W, i / W)
		if wade[i] == 0 or solid[i] != 0 or absi(c.x - door.x) + absi(c.y - door.y) < 3:
			continue
		if is_water(i) and rng.randf() < 0.6:
			continue
		if rng.randf() < 0.82:
			cells.append(i)
	var mix: Dictionary = d["mix"]
	var weight := PackedFloat32Array()
	weight.resize(N)
	var sum := 0.0
	for i in cells:
		var m := _pick(mix, rng.randf())
		if is_water(i) and (m == 3 or m == 4):
			m = 0
		if reach["land"][i] == 0 and m > 2:
			m = 0
		mat[i] = m + 1
		weight[i] = rng.randf_range(0.5, 1.5) * (1.7 if m == 4 else 1.0)
		sum += weight[i]
	for i in cells:
		amount[i] = maxf(1.0, roundf(weight[i] / sum * float(d["menge"])))
		total += amount[i]
	left = total


func _pick(mix: Dictionary, r: float) -> int:
	for k: String in mix:
		r -= float(mix[k])
		if r <= 0.0:
			return KWDefs.MATS.find(k)
	return 0


## Nimmt bis zu n Einheiten vom Feld; liefert die Menge.
func take(i: int, n: float) -> float:
	var got := minf(n, amount[i])
	amount[i] -= got
	left = maxf(0.0, left - got)
	if amount[i] <= 0.001:
		left = maxf(0.0, left - amount[i])
		amount[i] = 0.0
		mat[i] = 0
		reserved[i] = 0
		flags.erase(Vector2i(i % W, i / W))
		version += 1
	return got


## Legt neuen Schrott ab (Flut, Regen). Liefert false, wenn das Feld nicht passt.
func drop(i: int, m: int, n: float) -> bool:
	if solid[i] != 0 or reach["land"][i] == 0 or (mat[i] != 0 and mat[i] != m + 1) or amount[i] > 26.0:
		return false
	var c := Vector2i(i % W, i / W)
	if absi(c.x - door.x) + absi(c.y - door.y) < 3:
		return false
	mat[i] = m + 1
	amount[i] += n
	left += n
	version += 1
	return true


func toggle_flag(c: Vector2i) -> bool:
	if flags.has(c):
		flags.erase(c)
		return true
	if not inside(c) or mat[idx(c)] == 0 or flags.size() >= 3:
		return false
	flags.append(c)
	return true


## Saubere Felder blühen langsam auf, verschmutzte verblassen.
func grow(dt: float) -> void:
	var changed := false
	for i in N:
		var goal := 1.0 if mat[i] == 0 else 0.0
		if bloom[i] == goal:
			continue
		var before := int(bloom[i] * 4.0)
		bloom[i] = move_toward(bloom[i], goal, dt * (0.05 if goal > 0.0 else 0.2))
		if int(bloom[i] * 4.0) != before:
			changed = true
	if changed:
		version += 1
