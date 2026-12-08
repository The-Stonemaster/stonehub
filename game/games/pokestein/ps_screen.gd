class_name PSScreen
extends Node2D
## Grundlage aller Bildschirme und Menüs von Pokestein (im 320 × 200-Bild). Eingaben werden je Bild abgefragt;
## im Bild des Öffnens wird nichts ausgewertet (sonst löst derselbe Tastendruck gleich wieder etwas aus).

signal closed(result: Variant)

var active := false
var game: PSGame
var _lock_frame := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not active:
		visible = false


func open_screen() -> void:
	active = true
	visible = true
	_lock_frame = Engine.get_process_frames()
	queue_redraw()


func close_screen(result: Variant = null) -> void:
	active = false
	visible = false
	closed.emit(result)


## Für Rückfragen: Eingaben ruhen lassen und später wieder aufnehmen
func pause_input() -> void:
	active = false


func resume_input() -> void:
	active = true
	_lock_frame = Engine.get_process_frames()


func pressed(action: String) -> bool:
	if not active or Engine.get_process_frames() == _lock_frame:
		return false
	return Input.is_action_just_pressed(action)


## Hoch/runter/links/rechts mit Wiederholung beim Halten
var _rep := {}


func nav(action: String, delta: float) -> bool:
	if not active or Engine.get_process_frames() == _lock_frame:
		return false
	if Input.is_action_just_pressed(action):
		_rep[action] = 0.32
		return true
	if Input.is_action_pressed(action):
		_rep[action] = float(_rep.get(action, 0.32)) - delta
		if float(_rep[action]) <= 0.0:
			_rep[action] = 0.075
			return true
	return false


static func snd(name: String) -> void:
	StonehubSound.play(name)
