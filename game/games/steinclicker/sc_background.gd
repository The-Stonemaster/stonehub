class_name SCBackground
extends Control
## Hintergrund von Steinclicker: Schiefer-Verlauf mit ruhigen Wellenlinien (Handheld-Menü der 2000er), einem
## weichen Lichtkegel hinter dem Stein und angedeuteten Felsschichten unten. Statisch – wird nur bei
## Größenänderung neu gezeichnet.

const TOP := Color8(16, 22, 34)
const BOTTOM := Color8(38, 46, 62)
const WAVE := Color8(255, 196, 110)

var stone_center := Vector2(220, 420)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _draw() -> void:
	var s := Vector2(1280, 800)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
		PackedColorArray([TOP, TOP, BOTTOM, BOTTOM]))
	# Lichtkegel hinter dem Stein
	for i in 8:
		var r := 330.0 - i * 36.0
		draw_circle(stone_center, r, Color(1.0, 0.86, 0.6, 0.012 + i * 0.006))
	# Felsschichten unten
	var layers := [[690.0, Color8(30, 36, 50)], [720.0, Color8(26, 31, 44)], [752.0, Color8(21, 26, 37)]]
	for k in layers.size():
		var base: float = layers[k][0]
		var pts := PackedVector2Array()
		pts.append(Vector2(0, s.y))
		for x in range(0, 1281, 40):
			pts.append(Vector2(x, base + sin(x * 0.011 + k * 1.9) * 10.0 + sin(x * 0.037 + k) * 4.0))
		pts.append(Vector2(s.x, s.y))
		draw_colored_polygon(pts, layers[k][1])
	# Wellen (XMB-Anklang)
	for i in 3:
		var line := PackedVector2Array()
		var base := s.y * (0.30 + i * 0.09)
		var amp := 24.0 - i * 6.0
		for x in range(0, int(s.x) + 17, 16):
			line.append(Vector2(x, base + sin(x / s.x * TAU * 1.1 + i * 1.7) * amp))
		draw_polyline(line, Color(WAVE, 0.07 - i * 0.018), 2.0 - i * 0.4, true)
	# feine Trennlinien der drei Spalten
	draw_line(Vector2(444, 20), Vector2(444, 700), Color(1, 1, 1, 0.05), 1.0)
	draw_line(Vector2(858, 20), Vector2(858, 700), Color(1, 1, 1, 0.05), 1.0)
