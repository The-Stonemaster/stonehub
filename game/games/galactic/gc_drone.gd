class_name GCDrone
extends Node2D
## Abbau-Drohne. Wohnt in einer Drone Bay des Schiffs.
##
## Ablauf: DOCKED → (X) OUT zum Vorkommen → MINING (Schaden pro Sekunde) → Vorkommen zerstört oder
## Abbruch → RETURN zur Bay → DOCKED. Bricht ab, wenn das Schiff zu weit vom Vorkommen entfernt ist.
## Vorbereitet für Elemente: "element" der Drohne und des Vorkommens bestimmen über
## EFFICIENCY Abbautempo und Ertrag (derzeit alles neutral = 1,0).

enum State { DOCKED, OUT, MINING, RETURN }

const SPEED := 330.0
const DPS := 8.0
const HOVER := 16.0
const RADIUS := 8.0
## [Drohnen-Element][Vorkommen-Element] → {speed, yield}
const EFFICIENCY := {"neutral": {"neutral": {"speed": 1.0, "yield": 1.0}}}

var state := State.DOCKED
var target: Dictionary = {}
var element := "neutral"
var bay_index := 0
var _orbit := 0.0
var _beam_on := false


func _init() -> void:
	visible = false


static func efficiency(drone_element: String, deposit_element: String) -> Dictionary:
	var row: Dictionary = EFFICIENCY.get(drone_element, {})
	return row.get(deposit_element, {"speed": 1.0, "yield": 1.0})


func is_free() -> bool:
	return state == State.DOCKED


func send(dep: Dictionary, from: Vector2) -> void:
	target = dep
	state = State.OUT
	global_position = from
	_orbit = randf() * TAU
	visible = true
	reset_physics_interpolation()


func recall() -> void:
	if state == State.OUT or state == State.MINING:
		state = State.RETURN
		target = {}
		_set_beam(false)


## Ein Physikschritt. home = Welt-Position der eigenen Bay. Gibt true zurück, wenn diese Drohne
## das Vorkommen gerade zerstört hat.
func step(delta: float, home: Vector2, world: GCWorld) -> bool:
	match state:
		State.DOCKED:
			global_position = home
			return false
		State.OUT, State.MINING:
			if target.is_empty() or not target["alive"]:
				recall()
				return false
			var spot: Vector2 = target["pos"] + Vector2.from_angle(_orbit) * (target["radius"] + HOVER)
			if state == State.OUT:
				if _fly(spot, delta):
					state = State.MINING
			else:
				_orbit += delta * 0.8
				global_position = global_position.move_toward(spot, SPEED * delta)
				var eff := efficiency(element, target["element"])
				_set_beam(true)
				if world.damage(target, DPS * eff["speed"] * delta):
					target = {}
					state = State.RETURN
					_set_beam(false)
					return true
		State.RETURN:
			if _fly(home, delta):
				state = State.DOCKED
				visible = false
	return false


## Fliegt Richtung Ziel; true, wenn angekommen.
func _fly(to: Vector2, delta: float) -> bool:
	var d := global_position.distance_to(to)
	var stepv := SPEED * delta
	if d <= stepv + 1.0:
		global_position = to
		return true
	global_position = global_position.move_toward(to, stepv)
	rotation = (to - global_position).angle()
	return false


func _set_beam(on: bool) -> void:
	if on != _beam_on:
		_beam_on = on
	queue_redraw()


func _draw() -> void:
	if _beam_on and not target.is_empty():
		var to: Vector2 = (target["pos"] - global_position).rotated(-rotation)
		var flick := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.03)
		draw_line(Vector2.ZERO, to, Color(GCArt.CRYSTAL, 0.35 * flick), 7.0, true)
		draw_line(Vector2.ZERO, to, Color(1, 1, 1, 0.85 * flick), 2.0, true)
	GCArt.draw_drone(self, RADIUS)
