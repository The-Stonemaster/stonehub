class_name GCCrystalNode
extends Node2D
## Ein loser Kristall auf dem Boden.

const SIZE := 10.0

var angle := 0.0
var pop := false  ## aus einem Vorkommen gefallen: mit kleinem Sprung erscheinen


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # liegt still


func _ready() -> void:
	if pop:
		scale = Vector2(0.2, 0.2)
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	GCArt.draw_crystal_item(self, SIZE, angle)


## Eingesammelt: schrumpfen und verschwinden.
func collect() -> void:
	var t := create_tween().set_parallel()
	t.tween_property(self, "scale", Vector2(0.1, 0.1), 0.12)
	t.tween_property(self, "modulate:a", 0.0, 0.12)
	t.chain().tween_callback(queue_free)
