class_name GCShip
extends Node2D
## Das modulare Raumschiff im Flug.
##
## Steuerung „Drehen + Nachgleiten“: Das Schiff dreht sich mit seiner Wendigkeit zur Stick-Richtung
## und fliegt nach vorne (Richtung des Cockpits); das Tempo folgt dem Stick-Ausschlag.
## Die Geschwindigkeit nähert sich dem Ziel mit der „Haftung“ – dadurch gleitet es leicht nach.
## Boost (A): volles Tempo nach vorne, solange Boost-Vorrat da ist; lädt sich nach kurzer Pause auf.
## Kollision: jedes Rasterfeld ist ein Kreis; Hindernisse drücken das Schiff heraus, es rutscht ab.

signal design_changed

const CELL := 32.0
const CELL_RADIUS := CELL * 0.47
const STEER_DEADZONE := 0.18
const BOOST_REGEN_DELAY := 0.8
const BOOST_REFILL_TIME := 4.0
const BOUNCE := 0.15

var design: GCDesign
var st := {}
var heading := -PI / 2.0     ## Flugrichtung (Welt-Winkel von „vorne“)
var velocity := Vector2.ZERO
var boost_fuel := 0.0
var boosting := false
var throttle := 0.0
var cargo := 0

var _parts_root: Node2D
var _part_nodes: Array = []  ## [{node, part}]
var _cells_local: Array[Vector2] = []
var _bay_local: Array[Vector2] = []
var _bay_slots: Array = []   ## je Drohnenplatz: [GCPartNode, Platz im Teil] – gleiche Reihenfolge wie _bay_local


func _ready() -> void:
	if _parts_root == null:
		_parts_root = Node2D.new()
		add_child(_parts_root)


func set_design(d: GCDesign) -> void:
	design = d
	st = design.stats()
	boost_fuel = st["boost_time"]
	_rebuild_visuals()
	design_changed.emit()


func _rebuild_visuals() -> void:
	if _parts_root == null:
		_parts_root = Node2D.new()
		add_child(_parts_root)
	for e in _part_nodes:
		e["node"].queue_free()
	_part_nodes.clear()
	_cells_local.clear()
	_bay_local.clear()
	_bay_slots.clear()
	# Nur verbundene Teile fliegen mit (zeichnen, Kollision, Einsammeln, Drohnenplätze)
	var conn := design.connected_indices()
	for i in design.parts.size():
		if not conn.has(i):
			continue
		var p: Dictionary = design.parts[i]
		for c in GCDesign.part_cells(p):
			_cells_local.append(Vector2(c) * CELL)
		var n := GCPartNode.new()
		n.id = p["id"]
		n.cell = CELL
		var r := int(p["rot"])
		var s := GCParts.size(p["id"], r)
		n.position = (Vector2(int(p["x"]), int(p["y"])) + Vector2(s) / 2.0 - Vector2(0.5, 0.5)) * CELL
		n.rotation = r * PI / 2.0
		_parts_root.add_child(n)
		_part_nodes.append({"node": n, "part": p, "thruster": design.thruster_effective(p)})
		if p["id"] == "bay" or p["id"] == "bay_2":
			var w: int = GCParts.size(p["id"], 0).x
			for k in w:
				_bay_local.append(n.position + Vector2((k + 0.5 - w / 2.0) * CELL, 0).rotated(n.rotation))
				_bay_slots.append([n, k])
	_parts_root.rotation = local_rotation()


## Drehung der Teile, damit „vorne“ (Rasterrichtung des Cockpits) zur Flugrichtung zeigt.
func local_rotation() -> float:
	return heading - Vector2(design.forward()).angle()


func to_world(local: Vector2) -> Vector2:
	return global_position + local.rotated(local_rotation())


func cell_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var rot := local_rotation()
	for c in _cells_local:
		out.append(global_position + c.rotated(rot))
	return out


func bay_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var rot := local_rotation()
	for c in _bay_local:
		out.append(global_position + c.rotated(rot))
	return out


## Zeigt im Drone-Bay-Teil, ob die Drohne dieses Platzes angedockt ist (sonst leerer Platz).
func set_bay_docked(slot: int, docked: bool) -> void:
	if slot < 0 or slot >= _bay_slots.size():
		return
	var n: GCPartNode = _bay_slots[slot][0]
	var bit := 1 << int(_bay_slots[slot][1])
	n.bay_empty = (n.bay_empty & ~bit) if docked else (n.bay_empty | bit)


func forward_vector() -> Vector2:
	return Vector2.from_angle(heading)


## Ein Physikschritt. steer: Stick-Vektor (Länge 0..1), boost_held: A gedrückt.
func step(delta: float, steer: Vector2, boost_held: bool, world: GCWorld) -> void:
	throttle = clampf(steer.length(), 0.0, 1.0)
	if throttle > STEER_DEADZONE:
		var diff := wrapf(steer.angle() - heading, -PI, PI)
		var max_turn := deg_to_rad(st["turn"]) * delta
		heading = wrapf(heading + clampf(diff, -max_turn, max_turn), -PI, PI)
	else:
		throttle = 0.0

	var can_boost: bool = boost_held and boost_fuel > 0.0 and st["boost_time"] > 0.0
	if can_boost:
		boost_fuel = maxf(0.0, boost_fuel - delta)
		_regen_wait = BOOST_REGEN_DELAY
	elif _regen_wait > 0.0:
		_regen_wait -= delta
	else:
		boost_fuel = minf(st["boost_time"], boost_fuel + st["boost_time"] / BOOST_REFILL_TIME * delta)
	boosting = can_boost

	var speed: float = st["boost_speed"] if boosting else st["cruise"] * throttle
	var desired := forward_vector() * speed
	velocity = velocity.lerp(desired, 1.0 - exp(-st["grip"] * delta))
	position += velocity * delta
	_parts_root.rotation = local_rotation()
	_resolve(world)
	_update_flames()


var _regen_wait := 0.0


func _resolve(world: GCWorld) -> void:
	if world == null:
		return
	for iteration in 3:
		var best := Vector2.ZERO
		for p in cell_positions():
			var push := world.collide_circle(p, CELL_RADIUS)
			if push.length_squared() > best.length_squared():
				best = push
		if best == Vector2.ZERO:
			return
		position += best
		var n := best.normalized()
		var vn := velocity.dot(n)
		if vn < 0.0:
			velocity -= n * vn * (1.0 + BOUNCE)


func _update_flames() -> void:
	var f := 0.0
	if boosting:
		f = randf_range(0.85, 1.0)
	elif throttle > 0.0:
		f = 0.25 + 0.15 * throttle
	for e in _part_nodes:
		if e["thruster"]:
			e["node"].flame = f


## Schiff an einen Ort setzen (Spawn), Blick nach oben, Stillstand.
func place(pos: Vector2) -> void:
	position = pos
	heading = -PI / 2.0
	velocity = Vector2.ZERO
	if _parts_root:
		_parts_root.rotation = local_rotation()
	reset_physics_interpolation()


func cargo_capacity() -> int:
	return int(st.get("cargo", 0))


func cargo_free() -> int:
	return maxi(0, cargo_capacity() - cargo)


## Größter Abstand eines Feldes vom Kern (für Kamera und Abstände).
func reach() -> float:
	var m := 0.0
	for c in _cells_local:
		m = maxf(m, c.length())
	return m + CELL * 0.5
