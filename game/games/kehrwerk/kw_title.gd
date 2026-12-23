class_name KWTitle
extends Control
## Titelbild-Schriftzug „KEHRWERK“ als Emaille-Buchstaben auf Schildern, dazu die Roboterparade.

const WORD := "KEHRWERK"
var _t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	KWArt.poly(self, [Vector2(0, 0), Vector2(620, 0), Vector2(540, 800), Vector2(0, 800)], Color(KWUi.DEEP, 0.86))
	draw_line(Vector2(620, 0), Vector2(540, 800), KWUi.CORAL, 6.0)
	for i in WORD.length():
		var y := 72.0 + sin(_t * 1.6 + i * 0.7) * 3.0
		var r := Rect2(48 + i * 62, y, 56, 78)
		KWUi.box(self, Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.35), Color.TRANSPARENT, 10)
		KWUi.box(self, r, KWUi.CORAL if i < 4 else KWUi.CREAM, KWUi.INK, 10, 3)
		KWUi.text(self, r.position + Vector2(0, 58), WORD[i], 54, KWUi.CREAM if i < 4 else KWUi.INK, HORIZONTAL_ALIGNMENT_CENTER, 56)
		draw_circle(r.position + Vector2(28, 7), 2.2, KWUi.INK)
	KWUi.text(self, Vector2(52, 190), "Eine Stadt, viel Schrott und deine Kolonne", 20, KWUi.GOLD)
	for i in KWDefs.MODEL_ORDER.size():
		var x := 640.0 + fposmod(_t * 42.0 + i * 122.0, 740.0)
		KWArt.robot(self, Vector2(x, 744), KWDefs.MODEL_ORDER[i], 1.0, _t + i, true, false, 1.0, false, 0.5, 1.7)
