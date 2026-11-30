class_name PEMaze
extends RefCounted
## Labyrinth für den Modus „Maze“: Mauern aus quadratischen Blöcken auf einem 30 × 30-Raster.
## Aufbau: 10 × 10 Räume (je 2 × 2 Blöcke), dazwischen Mauerlinien (1 Block dick). Ein zufälliges
## Labyrinth öffnet die Wege, dazu werden weitere Mauern entfernt (Schleifen statt Sackgassen).
## Wegsuche der Bots über AStarGrid2D.

const N := 30
const ROOMS := 10

var block := 266.67
var blocked := PackedByteArray()
var astar := AStarGrid2D.new()


func generate(arena: Vector2, rng: RandomNumberGenerator) -> void:
	block = arena.x / N
	blocked.resize(N * N)
	blocked.fill(0)
	# Mauerlinien zwischen den Räumen (Linie 0 = Rand → offen)
	var wall_h := {}   # Mauer zwischen Raum (x, y) und (x, y+1)
	var wall_v := {}   # Mauer zwischen Raum (x, y) und (x+1, y)
	for y in ROOMS:
		for x in ROOMS:
			if x < ROOMS - 1:
				wall_v[Vector2i(x, y)] = true
			if y < ROOMS - 1:
				wall_h[Vector2i(x, y)] = true
	# Zufälliges Labyrinth (Tiefensuche)
	var seen := {}
	var stack: Array[Vector2i] = [Vector2i(rng.randi_range(0, ROOMS - 1), rng.randi_range(0, ROOMS - 1))]
	seen[stack[0]] = true
	while not stack.is_empty():
		var c: Vector2i = stack[-1]
		var opts: Array[Vector2i] = []
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var nb: Vector2i = c + d
			if nb.x >= 0 and nb.y >= 0 and nb.x < ROOMS and nb.y < ROOMS and not seen.has(nb):
				opts.append(nb)
		if opts.is_empty():
			stack.pop_back()
			continue
		var nb := opts[rng.randi_range(0, opts.size() - 1)]
		_open(wall_h, wall_v, c, nb)
		seen[nb] = true
		stack.append(nb)
	# Schleifen: weitere Mauern öffnen
	for key: Vector2i in wall_h.keys():
		if wall_h[key] and rng.randf() < 0.4:
			wall_h[key] = false
	for key: Vector2i in wall_v.keys():
		if wall_v[key] and rng.randf() < 0.4:
			wall_v[key] = false
	# Blöcke setzen: Raum (x, y) belegt Blöcke 3x+1..3x+2, Mauerlinie bei 3x+3
	for key: Vector2i in wall_v.keys():
		if wall_v[key]:
			var bx := key.x * 3 + 3
			for k in 2:
				_mark(bx, key.y * 3 + 1 + k)
	for key: Vector2i in wall_h.keys():
		if wall_h[key]:
			var by := key.y * 3 + 3
			for k in 2:
				_mark(key.x * 3 + 1 + k, by)
	# Pfeiler an Kreuzungen, wenn eine angrenzende Mauer steht
	for py in range(3, N, 3):
		for px in range(3, N, 3):
			if _solid(px - 1, py) or _solid(px + 1, py) or _solid(px, py - 1) or _solid(px, py + 1):
				_mark(px, py)
	astar.region = Rect2i(0, 0, N, N)
	astar.cell_size = Vector2(block, block)
	astar.offset = Vector2(block, block) * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in N:
		for x in N:
			if _solid(x, y):
				astar.set_point_solid(Vector2i(x, y), true)


func _open(wall_h: Dictionary, wall_v: Dictionary, a: Vector2i, b: Vector2i) -> void:
	if a.x != b.x:
		wall_v[Vector2i(mini(a.x, b.x), a.y)] = false
	else:
		wall_h[Vector2i(a.x, mini(a.y, b.y))] = false


func _mark(x: int, y: int) -> void:
	if x >= 0 and y >= 0 and x < N and y < N:
		blocked[y * N + x] = 1


func _solid(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < N and y < N and blocked[y * N + x] == 1


func blocked_point(p: Vector2) -> bool:
	return _solid(int(p.x / block), int(p.y / block))


func blocked_circle(p: Vector2, r: float) -> bool:
	var x0 := int((p.x - r) / block)
	var x1 := int((p.x + r) / block)
	var y0 := int((p.y - r) / block)
	var y1 := int((p.y + r) / block)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if _solid(x, y):
				var cp := Vector2(clampf(p.x, x * block, (x + 1) * block), clampf(p.y, y * block, (y + 1) * block))
				if cp.distance_squared_to(p) < r * r:
					return true
	return false


## Schiebt ein Objekt aus den Mauern heraus und nimmt die Geschwindigkeit in die Mauer weg.
func resolve(o: PEObj) -> void:
	var r := o.radius
	var p := o.pos
	var x0 := int((p.x - r) / block)
	var x1 := int((p.x + r) / block)
	var y0 := int((p.y - r) / block)
	var y1 := int((p.y + r) / block)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if not _solid(x, y):
				continue
			var cp := Vector2(clampf(o.pos.x, x * block, (x + 1) * block), clampf(o.pos.y, y * block, (y + 1) * block))
			var d := o.pos - cp
			var d2 := d.length_squared()
			if d2 >= r * r:
				continue
			var n: Vector2
			if d2 < 0.0001:
				# Mittelpunkt in der Mauer: zur nächsten Kante hinaus
				var c := Vector2((x + 0.5) * block, (y + 0.5) * block)
				var rel := o.pos - c
				n = Vector2(signf(rel.x), 0.0) if absf(rel.x) > absf(rel.y) else Vector2(0.0, signf(rel.y))
				if n == Vector2.ZERO:
					n = Vector2.RIGHT
				o.pos = c + n * (block * 0.5 + r)
			else:
				var dist := sqrt(d2)
				n = d / dist
				o.pos += n * (r - dist)
			var vn := o.vel.dot(n)
			if vn < 0.0:
				o.vel -= n * vn


func block_rect(x: int, y: int) -> Rect2:
	return Rect2(x * block, y * block, block, block)


## Weg von a nach b (Wegpunkte in Weltkoordinaten), leer wenn keiner gefunden wurde.
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ca := Vector2i(clampi(int(a.x / block), 0, N - 1), clampi(int(a.y / block), 0, N - 1))
	var cb := Vector2i(clampi(int(b.x / block), 0, N - 1), clampi(int(b.y / block), 0, N - 1))
	if astar.is_point_solid(cb):
		cb = _nearest_free(cb)
	if astar.is_point_solid(ca):
		ca = _nearest_free(ca)
	return astar.get_point_path(ca, cb)


func _nearest_free(c: Vector2i) -> Vector2i:
	for r in range(1, 4):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if n.x >= 0 and n.y >= 0 and n.x < N and n.y < N and not astar.is_point_solid(n):
					return n
	return c


func wall_count() -> int:
	var n := 0
	for v in blocked:
		n += v
	return n
