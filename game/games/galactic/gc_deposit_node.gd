class_name GCDepositNode
extends Node2D
## Zeichnet ein Vorkommen (Baum oder Felsen) samt Lebensbalken; wackelt bei Treffern.

var dep: Dictionary
var _shake := 0.0


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # liegt still


func _draw() -> void:
	var r: float = dep["radius"]
	if dep["kind"] == "tree":
		GCArt.draw_tree(self, r, dep["seed"])
	else:
		GCArt.draw_rock(self, r, dep["seed"])
	if dep["hp"] < dep["max_hp"]:
		GCArt.draw_hp(self, r, dep["hp"] / dep["max_hp"])


## Treffer durch eine Drohne: Balken aktualisieren, kurz wackeln.
func hit() -> void:
	queue_redraw()
	if _shake <= 0.0:
		_shake = 0.12
		set_process(true)


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_shake -= delta
	if _shake <= 0.0:
		position = dep["pos"]
		set_process(false)
		return
	position = dep["pos"] + Vector2(randf_range(-2, 2), randf_range(-2, 2))


## Zerstört: kurz aufblähen und ausblenden.
func shatter() -> void:
	set_process(false)
	position = dep["pos"]
	var t := create_tween().set_parallel()
	t.tween_property(self, "scale", Vector2(1.25, 1.25), 0.18)
	t.tween_property(self, "modulate:a", 0.0, 0.18)
	t.chain().tween_callback(queue_free)
