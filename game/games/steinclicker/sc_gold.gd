class_name SCGold
extends Control
## Goldstein über allem: blendet ein, schwebt leicht, blendet vor dem Verschwinden aus. Daneben die Taste „Y“.
## Fangen mit Y oder per Antippen.

const AREA := Rect2(70, 110, 1140, 540)
const R := 34.0

var game: SCGame
var font: Font
var _t := 0.0
var _age := 0.0
var _was := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font


func center() -> Vector2:
	var base := AREA.position + AREA.size * game.gold_pos
	return base + Vector2(0, sin(_t * 1.7) * 6.0)


func hit(p: Vector2) -> bool:
	return game != null and game.gold_active and p.distance_to(center()) <= R * 1.9


func _process(delta: float) -> void:
	if game == null or not is_visible_in_tree():
		return
	_t += delta
	if game.gold_active:
		if not _was:
			_age = 0.0
		_age += delta
		queue_redraw()
	elif _was:
		queue_redraw()
	_was = game.gold_active


func _draw() -> void:
	if game == null or not game.gold_active:
		return
	var a := minf(1.0, _age * 2.5) * clampf(game.gold_life / 1.5, 0.0, 1.0)
	var c := center()
	SCArt.draw_gold(self, c, R, _t, a)
	var k := c + Vector2(R * 1.3, -R * 1.2)
	draw_circle(k, 15.0, Color(0.05, 0.05, 0.05, 0.75 * a))
	draw_arc(k, 15.0, 0, TAU, 24, Color(1.0, 0.85, 0.4, a), 2.0, true)
	draw_string(font, k + Vector2(-15, 6), "Y", HORIZONTAL_ALIGNMENT_CENTER, 30, 17, Color(1, 1, 1, a))
