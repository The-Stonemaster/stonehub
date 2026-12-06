class_name SSGen
extends RefCounted
## Endlose Welt aus überfluteten Hallen, Kanälen und Kammern – deterministisch aus der Saat.
##
## Aufbau: Ein unendliches Raster aus Feldern (16 × 16 m). Unregelmäßige Rasterlinien (alle 4–8 Felder)
## teilen es in Blöcke; jeder Block wird nach eigenem Zufall in Räume geteilt:
##   Halle (ganzer Block) · zwei Hallen · Halle(n) mit Kanal hindurch · Kanalkreuz mit vier Bereichen.
## Schmale Reste (1 Feld breit) werden zu Kammern. Raumarten: Säulenhalle, Gartenhalle, Bahnenbecken,
## Kuppelsaal, Kanal, Kammer.
## Zwischen zwei Räumen steht eine Wand aus Bogenfeldern (je Feldkante eines). Ob ein Bogen offen ist,
## hängt nur von der Kante ab (beide Räume sehen dasselbe). Jedes Nachbarpaar hat mindestens einen
## offenen Bogen (in der Mitte der gemeinsamen Wand) – so ist die ganze Welt zusammenhängend.
## Nur im Hauptthread benutzen; die Bau-Threads bekommen fertige Pläne (Room).

const CELL := 16.0
const WALL_T := 1.2
const FLOOR_Y := -1.6
const WALK_Y := 0.3
const WALK_W := 2.6
const BLOCK_STEP := 6

enum T { PILLARS, GARDEN, LANES, DOME, CANAL, CHAMBER }
const TYPE_NAMES := ["Säulenhalle", "Gartenhalle", "Bahnenbecken", "Kuppelsaal", "Kanal", "Kammer"]
const SIDE_DIR := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]  ## N, O, S, W

var seed_v := 1
var _blocks := {}


class Bay extends RefCounted:
	var open := false
	var arch_w := 10.0
	var arch_h := 9.0
	var soffit := false      ## dieser Raum zeichnet Leibung und Gewände des Bogens
	var walk := false        ## Laufsteg vor diesem Bogenfeld
	var other := 0           ## Raumart des Nachbarn
	var vine := false


class Room extends RefCounted:
	var id := 0
	var block := Vector2i.ZERO
	var rect := Rect2i()
	var type := 0
	var seed := 0
	var height := 15.0
	var axis := 0                    ## Kanal: 0 = entlang x, 1 = entlang z
	var flow := Vector2.ZERO         ## Strömung im Kanal (m/s)
	var start := false
	var planned := false
	var sides: Array = []            ## 4 Seiten (N, O, S, W), je Array[Bay]
	var pillars: Array[Vector3] = [] ## x, z, Radius
	var skylights: Array[Vector4] = []  ## x, z, Radius, Wasserfall-Stärke (0 = kein Wasserfall)
	var planters: Array[Rect2] = []
	var walkways: Array[Rect2] = []
	var vines: Array = []            ## [Ankerpunkt (Vector3), Länge, Saat]
	var lamps: Array[Vector3] = []
	var spots: Array[Vector3] = []   ## Kandidaten für Flaschenposten (x, z, Gewicht)
	var bottle := Vector2.INF        ## Flaschenpost in diesem Raum (oder INF)
	var dome := Vector3.ZERO         ## Kuppel: Mitte x, z, Radius
	var island := Vector3.ZERO       ## runde Insel: x, z, Radius (0 = keine)
	var lanes: Array[Rect2] = []     ## Bahnlinien am Boden

	func x0() -> float:
		return rect.position.x * SSGen.CELL

	func z0() -> float:
		return rect.position.y * SSGen.CELL

	func x1() -> float:
		return rect.end.x * SSGen.CELL

	func z1() -> float:
		return rect.end.y * SSGen.CELL

	## Innenraum (Wandflächen innen)
	func inner() -> Rect2:
		var h := SSGen.WALL_T / 2.0
		return Rect2(x0() + h, z0() + h, x1() - x0() - SSGen.WALL_T, z1() - z0() - SSGen.WALL_T)

	func center() -> Vector2:
		return Vector2((x0() + x1()) / 2.0, (z0() + z1()) / 2.0)

	func type_name() -> String:
		return SSGen.TYPE_NAMES[type]


class Block extends RefCounted:
	var key := Vector2i.ZERO
	var rect := Rect2i()
	var rooms: Array[Room] = []


func _init(s := 1) -> void:
	seed_v = s


# --- Zufall -----------------------------------------------------------------------------

static func _mix(a: int) -> int:
	a = (a ^ (a >> 16)) * 0x45d9f3b
	a = (a ^ (a >> 16)) * 0x45d9f3b
	a = a ^ (a >> 16)
	return a & 0x7fffffff


func _h(a: int, b: int, c := 0, d := 0) -> int:
	var x := _mix(seed_v * 7919 + 13)
	x = _mix(x ^ (a * 73856093))
	x = _mix(x ^ (b * 19349663))
	x = _mix(x ^ (c * 83492791))
	x = _mix(x ^ (d * 2654435))
	return x


func _h01(a: int, b: int, c := 0, d := 0) -> float:
	return float(_h(a, b, c, d) % 100000) / 100000.0


# --- Blöcke und Räume -------------------------------------------------------------------

func line_x(k: int) -> int:
	return k * BLOCK_STEP + (_h(k, 101) % 3) - 1


func line_z(k: int) -> int:
	return k * BLOCK_STEP + (_h(k, 202) % 3) - 1


func block_key_of(cell: Vector2i) -> Vector2i:
	var kx := floori(float(cell.x) / BLOCK_STEP)
	while line_x(kx) > cell.x:
		kx -= 1
	while line_x(kx + 1) <= cell.x:
		kx += 1
	var kz := floori(float(cell.y) / BLOCK_STEP)
	while line_z(kz) > cell.y:
		kz -= 1
	while line_z(kz + 1) <= cell.y:
		kz += 1
	return Vector2i(kx, kz)


func block(key: Vector2i) -> Block:
	if _blocks.has(key):
		return _blocks[key]
	var b := Block.new()
	b.key = key
	var x0 := line_x(key.x)
	var z0 := line_z(key.y)
	b.rect = Rect2i(x0, z0, line_x(key.x + 1) - x0, line_z(key.y + 1) - z0)
	var rng := RandomNumberGenerator.new()
	rng.seed = _h(key.x, key.y, 5)
	_make_rooms(b, rng)
	_blocks[key] = b
	return b


func room_at_cell(cell: Vector2i) -> Room:
	var b := block(block_key_of(cell))
	for r in b.rooms:
		if r.rect.has_point(cell):
			return r
	return b.rooms[0]


func room_at(x: float, z: float) -> Room:
	return room_at_cell(Vector2i(floori(x / CELL), floori(z / CELL)))


static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


## Alle Räume, die einen Kreis um center berühren.
func rooms_near(center: Vector2, radius: float) -> Array[Room]:
	var out: Array[Room] = []
	var seen := {}
	var c0 := cell_of(center.x - radius, center.y - radius)
	var c1 := cell_of(center.x + radius, center.y + radius)
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var cell_c := Vector2((cx + 0.5) * CELL, (cz + 0.5) * CELL)
			if cell_c.distance_to(center) > radius + CELL * 0.71:
				continue
			var r := room_at_cell(Vector2i(cx, cz))
			if not seen.has(r.id):
				seen[r.id] = true
				out.append(r)
	return out


## Vergisst zwischengespeicherte Blöcke fern von center (sie entstehen bei Bedarf identisch neu).
func prune(center: Vector2, keep_radius: float) -> void:
	var drop: Array = []
	for key: Vector2i in _blocks:
		var b: Block = _blocks[key]
		var bc := Vector2((b.rect.position.x + b.rect.size.x * 0.5) * CELL, (b.rect.position.y + b.rect.size.y * 0.5) * CELL)
		if bc.distance_to(center) > keep_radius:
			drop.append(key)
	for key: Vector2i in drop:
		_blocks.erase(key)


func _make_rooms(b: Block, rng: RandomNumberGenerator) -> void:
	var r := b.rect
	var w := r.size.x
	var h := r.size.y
	var start := b.key == Vector2i.ZERO
	var p := rng.randf()
	if start or p < 0.33:
		var t := T.PILLARS if start else _hall_type(rng, w, h)
		var room := _add_room(b, r, t)
		room.start = start
	elif p < 0.55:
		if w >= h:
			var c := rng.randi_range(2, w - 2)
			_add_room(b, Rect2i(r.position.x, r.position.y, c, h), _hall_type(rng, c, h))
			_add_room(b, Rect2i(r.position.x + c, r.position.y, w - c, h), _hall_type(rng, w - c, h))
		else:
			var c := rng.randi_range(2, h - 2)
			_add_room(b, Rect2i(r.position.x, r.position.y, w, c), _hall_type(rng, w, c))
			_add_room(b, Rect2i(r.position.x, r.position.y + c, w, h - c), _hall_type(rng, w, h - c))
	elif p < 0.85:
		if w >= h:
			var o := rng.randi_range(1, h - 2)
			_add_canal(b, Rect2i(r.position.x, r.position.y + o, w, 1), 0, rng)
			_fill(b, Rect2i(r.position.x, r.position.y, w, o), rng)
			_fill(b, Rect2i(r.position.x, r.position.y + o + 1, w, h - o - 1), rng)
		else:
			var o := rng.randi_range(1, w - 2)
			_add_canal(b, Rect2i(r.position.x + o, r.position.y, 1, h), 1, rng)
			_fill(b, Rect2i(r.position.x, r.position.y, o, h), rng)
			_fill(b, Rect2i(r.position.x + o + 1, r.position.y, w - o - 1, h), rng)
	else:
		var ox := rng.randi_range(1, w - 2)
		var oz := rng.randi_range(1, h - 2)
		_add_canal(b, Rect2i(r.position.x, r.position.y + oz, w, 1), 0, rng)
		_add_canal(b, Rect2i(r.position.x + ox, r.position.y, 1, oz), 1, rng)
		_add_canal(b, Rect2i(r.position.x + ox, r.position.y + oz + 1, 1, h - oz - 1), 1, rng)
		_fill(b, Rect2i(r.position.x, r.position.y, ox, oz), rng)
		_fill(b, Rect2i(r.position.x + ox + 1, r.position.y, w - ox - 1, oz), rng)
		_fill(b, Rect2i(r.position.x, r.position.y + oz + 1, ox, h - oz - 1), rng)
		_fill(b, Rect2i(r.position.x + ox + 1, r.position.y + oz + 1, w - ox - 1, h - oz - 1), rng)


func _fill(b: Block, r: Rect2i, rng: RandomNumberGenerator) -> void:
	if r.size.x <= 0 or r.size.y <= 0:
		return
	if mini(r.size.x, r.size.y) == 1:
		# schmaler Rest → Kammern (1 × 1 bis 1 × 3)
		var along_x := r.size.x >= r.size.y
		var n := r.size.x if along_x else r.size.y
		var i := 0
		while i < n:
			var l := mini(rng.randi_range(1, 3), n - i)
			if along_x:
				_add_room(b, Rect2i(r.position.x + i, r.position.y, l, 1), T.CHAMBER)
			else:
				_add_room(b, Rect2i(r.position.x, r.position.y + i, 1, l), T.CHAMBER)
			i += l
		return
	if maxi(r.size.x, r.size.y) >= 6 and rng.randf() < 0.35:
		if r.size.x >= r.size.y:
			var c := rng.randi_range(2, r.size.x - 2)
			_add_room(b, Rect2i(r.position.x, r.position.y, c, r.size.y), _hall_type(rng, c, r.size.y))
			_add_room(b, Rect2i(r.position.x + c, r.position.y, r.size.x - c, r.size.y), _hall_type(rng, r.size.x - c, r.size.y))
		else:
			var c := rng.randi_range(2, r.size.y - 2)
			_add_room(b, Rect2i(r.position.x, r.position.y, r.size.x, c), _hall_type(rng, r.size.x, c))
			_add_room(b, Rect2i(r.position.x, r.position.y + c, r.size.x, r.size.y - c), _hall_type(rng, r.size.x, r.size.y - c))
		return
	_add_room(b, r, _hall_type(rng, r.size.x, r.size.y))


func _hall_type(rng: RandomNumberGenerator, w: int, h: int) -> int:
	if w >= 5 and h >= 5 and absi(w - h) <= 1 and rng.randf() < 0.32:
		return T.DOME
	var p := rng.randf()
	if mini(w, h) >= 3 and maxi(w, h) >= 4 and p < 0.18:
		return T.LANES
	if p < 0.6:
		return T.PILLARS
	return T.GARDEN


func _add_canal(b: Block, r: Rect2i, axis: int, rng: RandomNumberGenerator) -> void:
	if r.size.x <= 0 or r.size.y <= 0:
		return
	var room := _add_room(b, r, T.CANAL)
	room.axis = axis
	var len_cells := r.size.x if axis == 0 else r.size.y
	if len_cells >= 3 and rng.randf() < 0.35:
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		var spd := rng.randf_range(0.55, 0.95)
		room.flow = Vector2(dir * spd, 0.0) if axis == 0 else Vector2(0.0, dir * spd)


func _add_room(b: Block, r: Rect2i, t: int) -> Room:
	var room := Room.new()
	room.block = b.key
	room.rect = r
	room.type = t
	var idx := b.rooms.size()
	room.id = (((b.key.x + 32768) & 0xFFFF) << 24) | (((b.key.y + 32768) & 0xFFFF) << 8) | (idx & 0xFF)
	room.seed = _h(b.key.x, b.key.y, idx, 9)
	var v := float(room.seed % 1000) / 1000.0
	match t:
		T.PILLARS:
			room.height = 14.5 + v * 2.0
		T.GARDEN:
			room.height = 13.5 + v * 1.5
		T.LANES:
			room.height = 12.5 + v
		T.DOME:
			room.height = 12.0
		T.CANAL:
			room.height = 9.5
		T.CHAMBER:
			room.height = 7.5
	b.rooms.append(room)
	return room


# --- Wände und Bögen ----------------------------------------------------------------------

static func side_cell(r: Room, s: int, k: int) -> Vector2i:
	match s:
		0:
			return Vector2i(r.rect.position.x + k, r.rect.position.y)
		1:
			return Vector2i(r.rect.end.x - 1, r.rect.position.y + k)
		2:
			return Vector2i(r.rect.position.x + k, r.rect.end.y - 1)
		_:
			return Vector2i(r.rect.position.x, r.rect.position.y + k)


static func side_bays(r: Room, s: int) -> int:
	return r.rect.size.x if s % 2 == 0 else r.rect.size.y


func edge_open(ra: Room, rb: Room, a: Vector2i, b: Vector2i) -> bool:
	if ra.id == rb.id:
		return true
	var lo := a
	var hi := b
	if b.x < a.x or (b.x == a.x and b.y < a.y):
		lo = b
		hi = a
	if _h01(lo.x, lo.y, hi.x * 3 + 1, hi.y * 5 + 2) < _open_prob(ra.type, rb.type):
		return true
	return _anchor(ra, rb) == Vector4i(lo.x, lo.y, hi.x, hi.y)


## Die Kante in der Mitte der gemeinsamen Wand zweier Räume (immer offen).
func _anchor(ra: Room, rb: Room) -> Vector4i:
	var a := ra.rect
	var b := rb.rect
	if a.end.x == b.position.x or b.end.x == a.position.x:
		var x := a.end.x if a.end.x == b.position.x else a.position.x
		var z0 := maxi(a.position.y, b.position.y)
		var z1 := mini(a.end.y, b.end.y)
		if z1 > z0:
			var zm := (z0 + z1 - 1) / 2
			return Vector4i(x - 1, zm, x, zm)
	if a.end.y == b.position.y or b.end.y == a.position.y:
		var z := a.end.y if a.end.y == b.position.y else a.position.y
		var x0 := maxi(a.position.x, b.position.x)
		var x1 := mini(a.end.x, b.end.x)
		if x1 > x0:
			var xm := (x0 + x1 - 1) / 2
			return Vector4i(xm, z - 1, xm, z)
	return Vector4i(-999999, 0, 0, 0)


static func _open_prob(ta: int, tb: int) -> float:
	if ta == T.CHAMBER or tb == T.CHAMBER:
		return 0.12
	if ta == T.CANAL and tb == T.CANAL:
		return 1.0
	if ta == T.CANAL or tb == T.CANAL:
		return 0.35
	return 0.62


static func _arch_h(t: int) -> float:
	match t:
		T.CANAL:
			return 7.5
		T.CHAMBER:
			return 6.5
	return 9.0


static func _arch_w(t: int) -> float:
	match t:
		T.CANAL:
			return 9.0
		T.CHAMBER:
			return 7.0
	return 10.0


# --- Inhalt eines Raums -------------------------------------------------------------------

func plan(r: Room) -> void:
	if r.planned:
		return
	r.planned = true
	var rng := RandomNumberGenerator.new()
	rng.seed = r.seed
	_plan_sides(r, rng)
	_plan_walkways(r, rng)
	match r.type:
		T.PILLARS, T.GARDEN:
			_plan_hall(r, rng)
		T.LANES:
			_plan_lanes(r, rng)
		T.DOME:
			_plan_dome(r, rng)
		T.CANAL:
			_plan_canal(r, rng)
		T.CHAMBER:
			_plan_chamber(r, rng)
	_plan_wall_vines(r, rng)
	_plan_bottle(r, rng)


func _plan_sides(r: Room, rng: RandomNumberGenerator) -> void:
	r.sides.clear()
	for s in 4:
		var bays: Array[Bay] = []
		for k in side_bays(r, s):
			var a := side_cell(r, s, k)
			var b: Vector2i = a + SIDE_DIR[s]
			var nb := room_at_cell(b)
			var bay := Bay.new()
			bay.open = edge_open(r, nb, a, b)
			bay.arch_w = minf(_arch_w(r.type), _arch_w(nb.type))
			bay.arch_h = minf(minf(_arch_h(r.type), _arch_h(nb.type)), minf(r.height, nb.height) - 1.5)
			bay.soffit = bay.open and r.id < nb.id
			bay.other = nb.type
			bays.append(bay)
		r.sides.append(bays)


func _plan_walkways(r: Room, rng: RandomNumberGenerator) -> void:
	var walk_side: Array[bool] = [false, false, false, false]
	match r.type:
		T.CANAL:
			if r.axis == 0:
				walk_side = [true, false, true, false]
			else:
				walk_side = [false, true, false, true]
		T.PILLARS, T.GARDEN:
			for s in 4:
				walk_side[s] = rng.randf() < 0.45
			if r.start:
				walk_side = [false, false, true, false]
		T.LANES:
			if r.rect.size.x >= r.rect.size.y:
				walk_side = [false, true, false, true]
			else:
				walk_side = [true, false, true, false]
		T.CHAMBER:
			for s in 4:
				var any_open := false
				for bay: Bay in r.sides[s]:
					any_open = any_open or bay.open
				if not any_open and rng.randf() < 0.6:
					walk_side[s] = true
					break
	for s in 4:
		for bay: Bay in r.sides[s]:
			bay.walk = walk_side[s] and not bay.open
	# Rechtecke: Nord/Süd besitzen die Ecken, Ost/West werden dort gekürzt
	var inn := r.inner()
	for s in 4:
		var bays: Array = r.sides[s]
		var k := 0
		while k < bays.size():
			if not (bays[k] as Bay).walk:
				k += 1
				continue
			var k2 := k
			while k2 + 1 < bays.size() and (bays[k2 + 1] as Bay).walk:
				k2 += 1
			var a0 := float(k) * CELL
			var a1 := float(k2 + 1) * CELL
			var rect := Rect2()
			if s == 0 or s == 2:
				var x_a := maxf(r.x0() + a0, inn.position.x)
				var x_b := minf(r.x0() + a1, inn.end.x)
				var zz := inn.position.y if s == 0 else inn.end.y - WALK_W
				rect = Rect2(x_a, zz, x_b - x_a, WALK_W)
			else:
				var z_a := maxf(r.z0() + a0, inn.position.y)
				var z_b := minf(r.z0() + a1, inn.end.y)
				if k == 0 and _walk_at_corner(r, 0, s):
					z_a += WALK_W
				if k2 == bays.size() - 1 and _walk_at_corner(r, 2, s):
					z_b -= WALK_W
				var xx := inn.end.x - WALK_W if s == 1 else inn.position.x
				rect = Rect2(xx, z_a, WALK_W, z_b - z_a)
			if rect.size.x > 0.5 and rect.size.y > 0.5:
				r.walkways.append(rect)
			k = k2 + 1


## Hat Seite ns (0 = Nord, 2 = Süd) an der Ecke zur Seite ew einen Laufsteg?
func _walk_at_corner(r: Room, ns: int, ew: int) -> bool:
	var bays: Array = r.sides[ns]
	var bay: Bay = bays[bays.size() - 1] if ew == 1 else bays[0]
	return bay.walk


func _plan_hall(r: Room, rng: RandomNumberGenerator) -> void:
	var garden := r.type == T.GARDEN
	var w := r.rect.size.x
	var h := r.rect.size.y
	var forced: Array[Vector2i] = []
	if r.start:
		var cx := w / 2
		var cz := h / 2
		forced = [Vector2i(cx - 1, cz - 1), Vector2i(cx + 1, cz - 1), Vector2i(cx, cz + 1)]
	for j in range(1, h):
		for i in range(1, w):
			if garden and rng.randf() < 0.2:
				continue
			r.pillars.append(Vector3(r.x0() + i * CELL, r.z0() + j * CELL, 0.8 if garden else 1.1))
	var p_sky := 0.55 if garden else 0.38
	var p_fall := 0.25 if garden else 0.55
	for j in h:
		for i in w:
			var c := Vector2(r.x0() + (i + 0.5) * CELL, r.z0() + (j + 0.5) * CELL)
			var is_forced := forced.has(Vector2i(i, j))
			if is_forced or rng.randf() < p_sky:
				var rad := rng.randf_range(4.0, 5.6)
				var fall := 0.0
				if is_forced or rng.randf() < p_fall:
					fall = rng.randf_range(0.75, 1.0)
				r.skylights.append(Vector4(c.x, c.y, rad, fall))
				if fall > 0.0:
					r.spots.append(Vector3(c.x, c.y, 3.0))
				if rng.randf() < 0.6:
					var n := rng.randi_range(3, 5)
					for k in n:
						var a := rng.randf() * TAU
						r.vines.append([Vector3(c.x + cos(a) * (rad + 0.3), r.height, c.y + sin(a) * (rad + 0.3)),
							rng.randf_range(2.0, 6.0), rng.randi()])
				continue
			var interior := i > 0 and j > 0 and i < w - 1 and j < h - 1
			if interior and rng.randf() < (0.45 if garden else 0.12):
				var sx := rng.randf_range(5.0, 8.0)
				var sz := rng.randf_range(5.0, 8.0)
				r.planters.append(Rect2(c.x - sx / 2.0, c.y - sz / 2.0, sx, sz))
				var off := Vector2(signf(rng.randf() - 0.5) * (sx / 2.0 + 2.2), 0.0) if rng.randf() < 0.5 \
					else Vector2(0.0, signf(rng.randf() - 0.5) * (sz / 2.0 + 2.2))
				r.spots.append(Vector3(c.x + off.x, c.y + off.y, 1.0))
	for pl in r.pillars:
		if rng.randf() < (0.5 if garden else 0.35):
			var n := rng.randi_range(2, 3)
			for k in n:
				var a := rng.randf() * TAU
				r.vines.append([Vector3(pl.x + cos(a) * (pl.z + 0.25), r.height - 1.0, pl.y + sin(a) * (pl.z + 0.25)),
					rng.randf_range(3.0, 9.0), rng.randi()])
	var inn := r.inner()
	for corner in [inn.position, Vector2(inn.end.x, inn.position.y), inn.end, Vector2(inn.position.x, inn.end.y)]:
		var cc: Vector2 = corner
		r.spots.append(Vector3(lerpf(cc.x, inn.get_center().x, 0.0) + signf(inn.get_center().x - cc.x) * 4.5,
			cc.y + signf(inn.get_center().y - cc.y) * 4.5, 1.0))


func _plan_lanes(r: Room, rng: RandomNumberGenerator) -> void:
	var along_x := r.rect.size.x >= r.rect.size.y
	var inn := r.inner()
	var n := r.rect.size.x if along_x else r.rect.size.y
	for k in n:
		if k % 2 == 1 or n <= 2:
			var c := r.center()
			if along_x:
				c.x = r.x0() + (k + 0.5) * CELL
			else:
				c.y = r.z0() + (k + 0.5) * CELL
			r.skylights.append(Vector4(c.x, c.y, 3.6, 0.0))
	# Bahnlinien entlang der langen Seite, alle 2,5 m
	var across0 := inn.position.y if along_x else inn.position.x
	var across1 := inn.end.y if along_x else inn.end.x
	var lane_w := 2.5
	var count := int((across1 - across0) / lane_w)
	var first := (across0 + across1) / 2.0 - (count - 1) * lane_w / 2.0
	for i in count:
		var a := first + i * lane_w
		if along_x:
			r.lanes.append(Rect2(inn.position.x + 4.0, a - 0.12, inn.size.x - 8.0, 0.24))
		else:
			r.lanes.append(Rect2(a - 0.12, inn.position.y + 4.0, 0.24, inn.size.y - 8.0))
	r.spots.append(Vector3(inn.position.x + 4.5, inn.position.y + 4.5, 1.0))
	r.spots.append(Vector3(inn.end.x - 4.5, inn.end.y - 4.5, 1.0))


func _plan_dome(r: Room, rng: RandomNumberGenerator) -> void:
	var c := r.center()
	var rad := minf(r.inner().size.x, r.inner().size.y) / 2.0 - 0.5
	r.dome = Vector3(c.x, c.y, rad)
	var ocu := rng.randf_range(6.0, 7.5)
	if rng.randf() < 0.6:
		r.skylights.append(Vector4(c.x, c.y, ocu, 1.0))
		r.spots.append(Vector3(c.x, c.y, 3.0))
	else:
		r.skylights.append(Vector4(c.x, c.y, ocu, 0.0))
		r.island = Vector3(c.x, c.y, rng.randf_range(4.0, 5.5))
		var a := rng.randf() * TAU
		r.spots.append(Vector3(c.x + cos(a) * (r.island.z + 2.4), c.y + sin(a) * (r.island.z + 2.4), 2.0))
	var n := 8
	for k in n:
		var a := TAU * k / n + PI / n
		r.pillars.append(Vector3(c.x + cos(a) * rad * 0.66, c.y + sin(a) * rad * 0.66, 0.9))
	for k in rng.randi_range(4, 8):
		var a := rng.randf() * TAU
		r.vines.append([Vector3(c.x + cos(a) * (ocu + 0.3), r.height + rad * 0.55, c.y + sin(a) * (ocu + 0.3)),
			rng.randf_range(3.0, 8.0), rng.randi()])


func _plan_canal(r: Room, rng: RandomNumberGenerator) -> void:
	var n := r.rect.size.x if r.axis == 0 else r.rect.size.y
	var inn := r.inner()
	for k in n:
		var c := r.center()
		if r.axis == 0:
			c.x = r.x0() + (k + 0.5) * CELL
		else:
			c.y = r.z0() + (k + 0.5) * CELL
		if rng.randf() < 0.45:
			var fall := rng.randf_range(0.6, 0.9) if rng.randf() < 0.3 else 0.0
			r.skylights.append(Vector4(c.x, c.y, 2.8, fall))
			if fall > 0.0:
				r.spots.append(Vector3(c.x, c.y, 2.0))
		# Lampen an beiden Längswänden
		for side in [-1.0, 1.0]:
			if r.axis == 0:
				r.lamps.append(Vector3(c.x, 3.6, inn.get_center().y + side * (inn.size.y / 2.0 - 0.15)))
			else:
				r.lamps.append(Vector3(inn.get_center().x + side * (inn.size.x / 2.0 - 0.15), 3.6, c.y))
	# Ende einer Sackgasse: Kandidat für Flaschenposten
	for s in ([1, 3] if r.axis == 0 else [0, 2]):
		var closed := true
		for bay: Bay in r.sides[s]:
			closed = closed and not bay.open
		if closed:
			var c := r.center()
			if r.axis == 0:
				c.x = inn.end.x - 3.0 if s == 1 else inn.position.x + 3.0
			else:
				c.y = inn.end.y - 3.0 if s == 2 else inn.position.y + 3.0
			r.spots.append(Vector3(c.x, c.y, 2.0))


func _plan_chamber(r: Room, rng: RandomNumberGenerator) -> void:
	var c := r.center()
	if rng.randf() < 0.6:
		var fall := rng.randf_range(0.5, 0.8) if rng.randf() < 0.4 else 0.0
		r.skylights.append(Vector4(c.x, c.y, 2.5, fall))
	var inn := r.inner()
	r.lamps.append(Vector3(inn.position.x + 0.15, 3.2, c.y))
	r.lamps.append(Vector3(inn.end.x - 0.15, 3.2, c.y))
	r.spots.append(Vector3(c.x, c.y, 3.0))
	r.spots.append(Vector3(inn.position.x + 3.2, inn.position.y + 3.2, 2.0))
	r.spots.append(Vector3(inn.end.x - 3.2, inn.end.y - 3.2, 2.0))


func _plan_wall_vines(r: Room, rng: RandomNumberGenerator) -> void:
	var p := 0.5 if r.type == T.GARDEN else 0.3
	if r.type == T.CHAMBER:
		p = 0.4
	var inn := r.inner()
	for s in 4:
		var bays: Array = r.sides[s]
		for k in bays.size():
			var bay: Bay = bays[k]
			if rng.randf() >= p:
				continue
			bay.vine = true
			var n := rng.randi_range(3, 6)
			for v in n:
				var f := rng.randf_range(0.08, 0.92)
				if bay.open and absf(f - 0.5) * CELL < bay.arch_w / 2.0 + 0.5:
					continue
				var along := float(k) * CELL + f * CELL
				var p3 := Vector3.ZERO
				match s:
					0:
						p3 = Vector3(r.x0() + along, r.height - 0.3, inn.position.y + 0.12)
					1:
						p3 = Vector3(inn.end.x - 0.12, r.height - 0.3, r.z0() + along)
					2:
						p3 = Vector3(r.x0() + along, r.height - 0.3, inn.end.y - 0.12)
					_:
						p3 = Vector3(inn.position.x + 0.12, r.height - 0.3, r.z0() + along)
				r.vines.append([p3, rng.randf_range(2.0, minf(9.0, r.height - 2.0)), rng.randi()])


# --- Flaschenposten -------------------------------------------------------------------------

func _plan_bottle(r: Room, rng: RandomNumberGenerator) -> void:
	var p := 0.3
	match r.type:
		T.CHAMBER:
			p = 0.5
		T.DOME:
			p = 0.45
		T.GARDEN:
			p = 0.35
		T.LANES:
			p = 0.22
		T.CANAL:
			p = 0.26
	if r.start or rng.randf() >= p:
		return
	var valid: Array[Vector3] = []
	var total := 0.0
	for s in r.spots:
		if is_clear(r, Vector2(s.x, s.y), 1.4):
			valid.append(s)
			total += s.z
	if valid.is_empty():
		return
	var pick := rng.randf() * total
	for s in valid:
		pick -= s.z
		if pick <= 0.0:
			r.bottle = Vector2(s.x, s.y)
			return
	r.bottle = Vector2(valid[0].x, valid[0].y)


## Liegt p im offenen Wasser des Raums, mit Abstand clearance zu Wänden, Stegen, Säulen und Beeten?
func is_clear(r: Room, p: Vector2, clearance: float) -> bool:
	var inn := r.inner().grow(-clearance)
	if not inn.has_point(p):
		return false
	for wk in r.walkways:
		if wk.grow(clearance).has_point(p):
			return false
	for pl in r.planters:
		if pl.grow(clearance).has_point(p):
			return false
	for pi in r.pillars:
		if Vector2(pi.x, pi.y).distance_to(p) < pi.z + clearance:
			return false
	if r.island.z > 0.0 and Vector2(r.island.x, r.island.y).distance_to(p) < r.island.z + clearance:
		return false
	return true


## Startplatz: offenes Wasser nahe der Mitte des Startraums, Blick zu einem Wasserfall.
func start_pose() -> Dictionary:
	var r := room_at_cell(Vector2i(line_x(0), line_z(0)))
	plan(r)
	var best := r.center()
	var best_d := INF
	for j in r.rect.size.y:
		for i in r.rect.size.x:
			var c := Vector2(r.x0() + (i + 0.5) * CELL, r.z0() + (j + 0.5) * CELL)
			var blocked := false
			for sk in r.skylights:
				if Vector2(sk.x, sk.y).distance_to(c) < sk.z + 2.0 and sk.w > 0.0:
					blocked = true
			if blocked or not is_clear(r, c, 3.0):
				continue
			var d := c.distance_to(r.center())
			if d < best_d:
				best_d = d
				best = c
	# Blickrichtung: die freieste der 16 Richtungen (Wasserfälle im Blick zählen etwas mehr)
	var yaw := 0.0
	var best_score := -1.0
	for k in 16:
		var a := TAU * k / 16.0
		var dir := Vector2(-sin(a), -cos(a))
		var free := 0.0
		while free < 40.0 and is_clear(r, best + dir * (free + 1.0), 1.8):
			free += 1.0
		var score := free
		for sk in r.skylights:
			if sk.w > 0.0:
				var to := Vector2(sk.x, sk.y) - best
				if to.normalized().dot(dir) > 0.85:
					score += 4.0
		if score > best_score:
			best_score = score
			yaw = a
	return {"pos": Vector3(best.x, 0.0, best.y), "yaw": yaw, "room": r}
