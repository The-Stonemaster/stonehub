class_name SCLogo
extends Control
## Schriftzug „STEINCLICKER“ fürs Titelbild: „STEIN“ in Schiefergrau, „CLICKER“ in Bernstein, mit Schatten,
## Kontur und einer helleren oberen Hälfte (Glanz) – die obere Hälfte liegt in einem beschnittenen Kind-Control.

const SIZE := 88
const TEXT_A := "STEIN"
const TEXT_B := "CLICKER"

var font: Font
var gloss: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font
	size = Vector2(760, 130)
	gloss = Control.new()
	gloss.position = Vector2.ZERO
	gloss.size = Vector2(760, 62)
	gloss.clip_contents = true
	gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gloss.draw.connect(_draw_gloss)
	add_child(gloss)


func _width_a() -> float:
	return font.get_string_size(TEXT_A, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x


func _draw() -> void:
	var base := Vector2(6, 92)
	var wa := _width_a()
	draw_string(font, base + Vector2(5, 6), TEXT_A + TEXT_B, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(0, 0, 0, 0.5))
	draw_string_outline(font, base, TEXT_A, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 10, Color8(14, 18, 26))
	draw_string_outline(font, base + Vector2(wa, 0), TEXT_B, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 10, Color8(40, 22, 6))
	draw_string(font, base, TEXT_A, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color8(150, 160, 176))
	draw_string(font, base + Vector2(wa, 0), TEXT_B, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color8(240, 170, 60))
	draw_string(font, Vector2(10, 124), "Ein Stein. Ein Klopfer. Unendlich viele Steine.", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, StonehubStyle.TEXT_DIM)


func _draw_gloss() -> void:
	var base := Vector2(6, 92)
	var wa := _width_a()
	gloss.draw_string(font, base, TEXT_A, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color8(205, 212, 224))
	gloss.draw_string(font, base + Vector2(wa, 0), TEXT_B, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color8(255, 214, 120))
