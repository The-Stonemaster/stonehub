class_name MWLogo
extends Node2D
## Schriftzug „MONDWERK“ in der Stonehub-Pixelschrift mit Erde über dem Horizont und Untertitel.

var _t := 0.0
var _title: PixelText
var _sub: Label


func _ready() -> void:
	_title = PixelText.new("MONDWERK", 11.0, Color8(236, 232, 214))
	_title.position = Vector2(96, 0)
	add_child(_title)
	_sub = MWUi.label("ISRU-Basis am Mond-Südpol", 24, MWUi.GOLD, 6)
	_sub.position = Vector2(100, 92)
	add_child(_sub)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	# Erde, halb hinter dem Mondhorizont
	var c := Vector2(38, 46)
	draw_circle(c, 32.0, Color(0.16, 0.36, 0.78))
	for k in 5:
		var a := _t * 0.15 + k * 1.3
		var p := c + Vector2(cos(a) * 18.0, sin(k * 2.1) * 14.0)
		if p.x > c.x - 30 and p.x < c.x + 30:
			draw_circle(p, 6.0 + k % 3 * 2.0, Color(0.32, 0.62, 0.36, 0.9))
	draw_circle(c + Vector2(-8, -10), 9.0, Color(1, 1, 1, 0.5))
	draw_arc(c, 32.0, 0, TAU, 48, Color(0.7, 0.85, 1.0, 0.6), 2.0, true)
	# Mondhorizont
	draw_rect(Rect2(0, 60, 82, 26), Color8(10, 12, 18))
	var pts := PackedVector2Array()
	for x in range(0, 84, 6):
		pts.append(Vector2(x, 60 + sin(x * 0.21) * 3.0 + sin(x * 0.07) * 4.0))
	pts.append(Vector2(82, 86))
	pts.append(Vector2(0, 86))
	draw_colored_polygon(pts, Color8(120, 116, 108))
	draw_line(Vector2(96, 84), Vector2(620, 84), Color(StonehubStyle.ACCENT, 0.7), 2.0)
