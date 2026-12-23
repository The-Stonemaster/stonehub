class_name KWRepeat
extends RefCounted
## Richtungseingabe mit Wiederholung bei gehaltenem Steuerkreuz oder Stick.

const DELAY := 0.32
const RATE := 0.09

var _dir := Vector2i.ZERO
var _t := 0.0
var _next := DELAY


static func current() -> Vector2i:
	var d := Vector2i.ZERO
	d.y = int(Input.is_action_pressed("sh_down")) - int(Input.is_action_pressed("sh_up"))
	d.x = int(Input.is_action_pressed("sh_right")) - int(Input.is_action_pressed("sh_left"))
	return d


## Gehaltene Richtung beim Öffnen nicht sofort werten
func hold() -> void:
	_dir = current()
	_t = 0.0
	_next = DELAY


func poll(delta: float) -> Vector2i:
	var d := current()
	if d != _dir:
		_dir = d
		_t = 0.0
		_next = DELAY
		return d
	if d == Vector2i.ZERO:
		return d
	_t += delta
	if _t >= _next:
		_next += RATE
		return d
	return Vector2i.ZERO
