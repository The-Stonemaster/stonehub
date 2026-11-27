class_name GCWorld
extends Node2D
## Karte von Galactic Crystal: fester Rand, Spawnzone in der Mitte, Vorkommen in drei Ringen.
##
## Vorkommen (Felsen, Bäume) müssen von Drohnen zerstört werden, dann fallen Kristalle heraus.
## Lose Kristallsplitter liegen in Gruppen herum und werden durch Drüberfliegen eingesammelt.
## Abgebaute Vorkommen und leer gesammelte Gruppen wachsen nach einiger Zeit an anderer Stelle
## im selben Ring nach (außerhalb des Bildschirms).
## Vorbereitet für Elemente: jedes Vorkommen hat ein Feld "element" (derzeit "neutral").

const SIZE := 9600.0
const CENTER := Vector2(4800, 4800)
const SPAWN_RADIUS := 900.0
const SPAWN_POINT := Vector2(4800, 4880)
const RING_EDGES := [2400.0, 3800.0]
const RING_YIELD := [1.0, 1.6, 2.5]
const RING_HP := [1.0, 1.5, 2.2]
const EDGE_MARGIN := 140.0
const BUCKET := 256.0
const REGROW_MIN := 45.0
const REGROW_MAX := 90.0
const CRYSTAL_RADIUS := 9.0

const KINDS := {
	"tree": {"radius": 30.0, "hp": 30.0, "crystals": 6, "spread": 1},
	"rock": {"radius": 36.0, "hp": 60.0, "crystals": 12, "spread": 2},
}
## Anzahl je Ring: Bäume, Felsen, Kristallgruppen.
const QUOTA := [
	{"tree": 70, "rock": 40, "group": 55},
	{"tree": 45, "rock": 45, "group": 32},
	{"tree": 32, "rock": 46, "group": 22},
]

var rng := RandomNumberGenerator.new()
var deposits: Array = []   ## {kind, pos, radius, hp, max_hp, crystals, ring, element, alive, seed, node}
var crystals: Array = []   ## {pos, alive, group, node}
var buildings: Array = []  ## {kind, shape ("rect"/"circle"), rect, center, radius, interact, interact_radius, name}
var regrow: Array = []     ## {time, kind, ring}
var group_left := {}       ## Gruppen-ID → noch liegende Kristalle
var group_ring := {}
var visual := true

var _dep_hash := {}
var _cry_hash := {}
var _next_group := 0
var _layer_ground: Node2D
var _layer_static: Node2D
var _layer_objects: Node2D


func setup(seed_value: int, with_visuals := true) -> void:
	rng.seed = seed_value
	visual = with_visuals
	_build_buildings()
	if visual:
		_build_layers()
	for ring in 3:
		var q: Dictionary = QUOTA[ring]
		for kind in ["rock", "tree"]:
			for i in q[kind]:
				_spawn_deposit(kind, ring, Rect2())
		for i in q["group"]:
			_spawn_group(ring, Rect2())


# --- Aufbau ------------------------------------------------------------------------

func _build_buildings() -> void:
	buildings.clear()
	buildings.append({"kind": "fountain", "name": "Brunnen", "shape": "circle", "center": CENTER + Vector2(0, -300),
		"radius": 78.0, "interact": CENTER + Vector2(0, -300), "interact_radius": 200.0})
	var garage := Rect2(CENTER + Vector2(-470 - 140, 40 - 100), Vector2(280, 200))
	buildings.append({"kind": "garage", "name": "Garage", "shape": "rect", "rect": garage,
		"interact": Vector2(garage.end.x + 46, garage.get_center().y), "interact_radius": 130.0})
	var shop := Rect2(CENTER + Vector2(470 - 125, 40 - 95), Vector2(250, 190))
	buildings.append({"kind": "shop", "name": "Shop", "shape": "rect", "rect": shop,
		"interact": Vector2(shop.position.x - 46, shop.get_center().y), "interact_radius": 130.0})
	var site := Rect2(CENTER + Vector2(-150, 430 - 100), Vector2(300, 200))
	buildings.append({"kind": "site", "name": "Baustelle", "shape": "rect", "rect": site,
		"interact": Vector2(site.get_center().x, site.position.y - 50), "interact_radius": 120.0})


func _build_layers() -> void:
	_layer_ground = Node2D.new()
	add_child(_layer_ground)
	var tex: Array = GCArt.ground_textures()
	for t in tex:
		var s := Sprite2D.new()
		s.texture = t
		s.centered = false
		s.region_enabled = true
		s.region_rect = Rect2(Vector2.ZERO, Vector2(SIZE, SIZE))
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_layer_ground.add_child(s)
	_layer_static = _StaticLayer.new()
	_layer_static.world = self
	add_child(_layer_static)
	_layer_objects = Node2D.new()
	add_child(_layer_objects)


# --- Ringe und Plätze ---------------------------------------------------------------

func ring_of(pos: Vector2) -> int:
	var d := pos.distance_to(CENTER)
	if d < RING_EDGES[0]:
		return 0
	if d < RING_EDGES[1]:
		return 1
	return 2


func in_spawn(pos: Vector2, extra := 0.0) -> bool:
	return pos.distance_to(CENTER) < SPAWN_RADIUS + extra


## Zufälliger freier Platz im Ring, außerhalb von avoid (z. B. sichtbarer Bereich).
func _random_spot(ring: int, radius: float, avoid: Rect2) -> Vector2:
	for attempt in 400:
		var p := Vector2(rng.randf_range(EDGE_MARGIN, SIZE - EDGE_MARGIN), rng.randf_range(EDGE_MARGIN, SIZE - EDGE_MARGIN))
		if ring_of(p) != ring or in_spawn(p, 140.0 + radius):
			continue
		if avoid.has_area() and avoid.grow(radius + 200.0).has_point(p):
			continue
		if not deposits_near(p, radius + 90.0).is_empty():
			continue
		if not _crystals_in(p, radius + 50.0).is_empty():
			continue
		return p
	return Vector2.INF


func _spawn_deposit(kind: String, ring: int, avoid: Rect2) -> Dictionary:
	var k: Dictionary = KINDS[kind]
	var pos := _random_spot(ring, k["radius"], avoid)
	if pos == Vector2.INF:
		return {}
	var spread: int = k["spread"]
	var base_c := int(round((k["crystals"] + rng.randi_range(-spread, spread)) * RING_YIELD[ring]))
	var hp: float = k["hp"] * RING_HP[ring]
	var dep := {"kind": kind, "pos": pos, "radius": k["radius"], "hp": hp, "max_hp": hp, "crystals": base_c,
		"ring": ring, "element": "neutral", "alive": true, "seed": rng.randi(), "node": null}
	deposits.append(dep)
	_hash_add(_dep_hash, pos, dep)
	if visual:
		var n := GCDepositNode.new()
		n.dep = dep
		n.position = pos
		_layer_objects.add_child(n)
		dep["node"] = n
	return dep


func _spawn_group(ring: int, avoid: Rect2) -> void:
	var pos := _random_spot(ring, 40.0, avoid)
	if pos == Vector2.INF:
		return
	var gid := _next_group
	_next_group += 1
	var n := int(round(rng.randi_range(3, 6) * RING_YIELD[ring]))
	group_left[gid] = n
	group_ring[gid] = ring
	for i in n:
		var p := pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 34.0 + n * 2.0)
		_add_crystal(p, gid, false)


func _add_crystal(pos: Vector2, group: int, pop: bool) -> Dictionary:
	pos = pos.clamp(Vector2(EDGE_MARGIN, EDGE_MARGIN), Vector2(SIZE - EDGE_MARGIN, SIZE - EDGE_MARGIN))
	var c := {"pos": pos, "alive": true, "group": group, "node": null}
	crystals.append(c)
	_hash_add(_cry_hash, pos, c)
	if visual:
		var n := GCCrystalNode.new()
		n.position = pos
		n.angle = rng.randf_range(-0.6, 0.6)
		n.pop = pop
		_layer_objects.add_child(n)
		c["node"] = n
	return c


# --- Abfragen ----------------------------------------------------------------------

func _bucket(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / BUCKET)), int(floor(p.y / BUCKET)))


func _hash_add(h: Dictionary, p: Vector2, obj: Dictionary) -> void:
	var b := _bucket(p)
	if not h.has(b):
		h[b] = []
	h[b].append(obj)


func _hash_remove(h: Dictionary, p: Vector2, obj: Dictionary) -> void:
	var b := _bucket(p)
	if h.has(b):
		h[b].erase(obj)


func _query(h: Dictionary, p: Vector2, r: float) -> Array:
	var out := []
	var lo := _bucket(p - Vector2(r, r))
	var hi := _bucket(p + Vector2(r, r))
	for by in range(lo.y, hi.y + 1):
		for bx in range(lo.x, hi.x + 1):
			var arr = h.get(Vector2i(bx, by))
			if arr:
				out.append_array(arr)
	return out


## Lebende Vorkommen, deren Rand höchstens r von p entfernt ist.
func deposits_near(p: Vector2, r: float) -> Array:
	var out := []
	for d in _query(_dep_hash, p, r + 60.0):
		if d["alive"] and p.distance_to(d["pos"]) - d["radius"] <= r:
			out.append(d)
	return out


## Nächstes lebendes Vorkommen in Reichweite (Abstand zum Rand), sonst {}.
func nearest_deposit(p: Vector2, max_dist: float) -> Dictionary:
	var best := {}
	var best_d := INF
	for d in deposits_near(p, max_dist):
		var dist: float = p.distance_to(d["pos"]) - d["radius"]
		if dist < best_d:
			best_d = dist
			best = d
	return best


func _crystals_in(p: Vector2, r: float) -> Array:
	var out := []
	for c in _query(_cry_hash, p, r):
		if c["alive"] and p.distance_to(c["pos"]) <= r:
			out.append(c)
	return out


## Sammelt bis zu max_take Kristalle im Umkreis ein. Gibt die Anzahl zurück.
func take_crystals(p: Vector2, r: float, max_take: int) -> int:
	if max_take <= 0:
		return 0
	var got := 0
	for c in _crystals_in(p, r + CRYSTAL_RADIUS):
		if got >= max_take:
			break
		_remove_crystal(c, true)
		got += 1
	return got


func crystals_near(p: Vector2, r: float) -> int:
	return _crystals_in(p, r + CRYSTAL_RADIUS).size()


func _remove_crystal(c: Dictionary, collected: bool) -> void:
	c["alive"] = false
	_hash_remove(_cry_hash, c["pos"], c)
	crystals.erase(c)
	if c["node"]:
		if collected:
			c["node"].collect()
		else:
			c["node"].queue_free()
	var g: int = c["group"]
	if g >= 0 and group_left.has(g):
		group_left[g] -= 1
		if group_left[g] <= 0:
			regrow.append({"time": rng.randf_range(REGROW_MIN, REGROW_MAX), "kind": "group", "ring": group_ring[g]})
			group_left.erase(g)
			group_ring.erase(g)


func building_near(p: Vector2) -> Dictionary:
	for b in buildings:
		if p.distance_to(b["interact"]) <= b["interact_radius"]:
			return b
	return {}


func building(kind: String) -> Dictionary:
	for b in buildings:
		if b["kind"] == kind:
			return b
	return {}


# --- Kollision ---------------------------------------------------------------------

## Verschiebung, die einen Kreis aus allen Hindernissen herausdrückt (Rand, Gebäude, Vorkommen).
func collide_circle(p: Vector2, r: float) -> Vector2:
	var push := Vector2.ZERO
	# Kartenrand
	if p.x - r < 0.0:
		push.x += r - p.x
	if p.y - r < 0.0:
		push.y += r - p.y
	if p.x + r > SIZE:
		push.x -= p.x + r - SIZE
	if p.y + r > SIZE:
		push.y -= p.y + r - SIZE
	# Gebäude (nur in der Spawnzone)
	if in_spawn(p, r + 60.0):
		for b in buildings:
			var q := p + push
			if b["shape"] == "circle":
				push += _push_circle(q, r, b["center"], b["radius"])
			else:
				push += _push_rect(q, r, b["rect"])
	# Vorkommen
	for d in _query(_dep_hash, p, r + 60.0):
		if d["alive"]:
			push += _push_circle(p + push, r, d["pos"], d["radius"] * 0.86)
	return push


static func _push_circle(p: Vector2, r: float, c: Vector2, cr: float) -> Vector2:
	var dv := p - c
	var dist := dv.length()
	var min_d := r + cr
	if dist >= min_d:
		return Vector2.ZERO
	if dist < 0.001:
		return Vector2(0, -min_d)
	return dv / dist * (min_d - dist)


static func _push_rect(p: Vector2, r: float, rect: Rect2) -> Vector2:
	var closest := Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
	var dv := p - closest
	var dist := dv.length()
	if dist > 0.001:
		return Vector2.ZERO if dist >= r else dv / dist * (r - dist)
	# Mittelpunkt im Rechteck: zur nächsten Kante hinaus
	var left := p.x - rect.position.x
	var right := rect.end.x - p.x
	var top := p.y - rect.position.y
	var bottom := rect.end.y - p.y
	var m := minf(minf(left, right), minf(top, bottom))
	if m == left:
		return Vector2(-(left + r), 0)
	if m == right:
		return Vector2(right + r, 0)
	if m == top:
		return Vector2(0, -(top + r))
	return Vector2(0, bottom + r)


# --- Abbau -------------------------------------------------------------------------

## Schaden an einem Vorkommen. Gibt true zurück, wenn es dabei zerstört wurde.
func damage(dep: Dictionary, amount: float) -> bool:
	if not dep["alive"]:
		return false
	dep["hp"] = maxf(0.0, dep["hp"] - amount)
	if dep["node"]:
		dep["node"].hit()
	if dep["hp"] > 0.0:
		return false
	_destroy(dep)
	return true


func _destroy(dep: Dictionary) -> void:
	dep["alive"] = false
	_hash_remove(_dep_hash, dep["pos"], dep)
	deposits.erase(dep)
	if dep["node"]:
		dep["node"].shatter()
	var n: int = dep["crystals"]
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.3, 0.3)
		var d: float = dep["radius"] * rng.randf_range(0.3, 1.25)
		_add_crystal(dep["pos"] + Vector2.from_angle(a) * d, -1, true)
	regrow.append({"time": rng.randf_range(REGROW_MIN, REGROW_MAX), "kind": dep["kind"], "ring": dep["ring"]})


## Nachwachsen; view = sichtbarer Bereich der Welt (dort wächst nichts).
func update(delta: float, view: Rect2) -> void:
	for i in range(regrow.size() - 1, -1, -1):
		var e: Dictionary = regrow[i]
		e["time"] -= delta
		if e["time"] > 0.0:
			continue
		regrow.remove_at(i)
		if e["kind"] == "group":
			_spawn_group(e["ring"], view)
		else:
			_spawn_deposit(e["kind"], e["ring"], view)


## Legt ein Vorkommen an einer festen Stelle an (für Tests).
func spawn_deposit_at(kind: String, pos: Vector2) -> Dictionary:
	var k: Dictionary = KINDS[kind]
	var ring := ring_of(pos)
	var hp: float = k["hp"] * RING_HP[ring]
	var dep := {"kind": kind, "pos": pos, "radius": k["radius"], "hp": hp, "max_hp": hp,
		"crystals": int(round(k["crystals"] * RING_YIELD[ring])), "ring": ring, "element": "neutral",
		"alive": true, "seed": rng.randi(), "node": null}
	deposits.append(dep)
	_hash_add(_dep_hash, pos, dep)
	return dep


## Legt einen losen Kristall an (für Tests).
func add_crystal_at(pos: Vector2) -> void:
	_add_crystal(pos, -1, false)


## Entfernt Vorkommen und Kristalle im Umkreis ohne Beute und ohne Nachwachsen (für Tests).
func clear_area(pos: Vector2, r: float) -> void:
	for d in deposits_near(pos, r):
		d["alive"] = false
		_hash_remove(_dep_hash, d["pos"], d)
		deposits.erase(d)
		if d["node"]:
			d["node"].queue_free()
	for c in _crystals_in(pos, r):
		c["group"] = -1
		_remove_crystal(c, false)


## Zählt lebende Vorkommen je Ring und Art (für Tests und Anzeige).
func count(kind: String, ring := -1) -> int:
	var n := 0
	for d in deposits:
		if d["alive"] and d["kind"] == kind and (ring < 0 or d["ring"] == ring):
			n += 1
	return n


# --- Zeichnen der festen Teile ---------------------------------------------------------

class _StaticLayer extends Node2D:
	var world: GCWorld

	func _draw() -> void:
		var size := Vector2(GCWorld.SIZE, GCWorld.SIZE)
		GCArt.outline(self, PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
			Color(GCArt.CRYSTAL, 0.35), 10.0)
		GCArt.draw_platform(self, GCWorld.CENTER, GCWorld.SPAWN_RADIUS * 0.72)
		for b in world.buildings:
			match b["kind"]:
				"fountain":
					GCArt.draw_fountain(self, b["center"], b["radius"])
					GCArt.label(self, b["center"] + Vector2(0, b["radius"] + 28), "BRUNNEN", 22)
				"garage":
					GCArt.draw_garage(self, b["rect"], true)
				"shop":
					GCArt.draw_shop(self, b["rect"], false)
				"site":
					GCArt.draw_site(self, b["rect"])
