class_name SGLogo
extends Node2D
## Schriftzug „STEINGOTT“ in der Stonehub-Pixelschrift mit kreisendem Steinauge und Untertitel.

var _t := 0.0
var _title: PixelText
var _sub: Label


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_title = PixelText.new("STEINGOTT", 11.0, Color8(244, 232, 200))
	_title.position = Vector2(104, 2)
	add_child(_title)
	_sub = SGUi.label("Forme die Welt – und sieh ihre Völker ringen", 22, SGHud.GOLD, 6)
	_sub.position = Vector2(108, 94)
	add_child(_sub)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	# Ein Stein mit Facetten, darin ein leuchtendes Auge (der Blick des Gottes)
	var c := Vector2(44, 48)
	var pts := PackedVector2Array()
	for i in 7:
		var a := i * TAU / 7.0 + 0.3
		pts.append(c + Vector2(cos(a), sin(a)) * (38.0 if i % 2 == 0 else 33.0))
	draw_colored_polygon(pts, Color8(110, 104, 98))
	draw_colored_polygon(PackedVector2Array([pts[4], pts[5], pts[6], c]), Color8(150, 142, 132))
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c]), Color8(84, 78, 74))
	pts.append(pts[0])
	draw_polyline(pts, Color8(30, 26, 24), 3.0, true)
	var glow := 0.75 + 0.25 * sin(_t * 2.0)
	draw_circle(c, 15.0, Color(1.0, 0.85, 0.4, 0.25 * glow))
	draw_circle(c, 10.0, Color8(250, 226, 140))
	var look := Vector2(cos(_t * 0.7), sin(_t * 0.9) * 0.6) * 3.5
	draw_circle(c + look, 4.5, Color8(40, 30, 20))
	draw_line(Vector2(104, 86), Vector2(640, 86), Color(SGHud.GOLD, 0.7), 2.0)
