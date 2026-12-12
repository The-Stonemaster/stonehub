class_name OWLogo
extends Control
## Schriftzug „ORBITWERK“ aus leuchtenden Vektorstrichen (eigene Strichschrift), mit wandernder Lichtkante.

const LETTERS := {
	"O": [[Vector2(0, 0), Vector2(4, 0), Vector2(4, 6), Vector2(0, 6), Vector2(0, 0)]],
	"R": [[Vector2(0, 6), Vector2(0, 0), Vector2(3.4, 0), Vector2(4, 0.6), Vector2(4, 2.4), Vector2(3.4, 3), Vector2(0, 3)],
		[Vector2(1.8, 3), Vector2(4, 6)]],
	"B": [[Vector2(0, 0), Vector2(3.2, 0), Vector2(3.8, 0.6), Vector2(3.8, 2.4), Vector2(3.2, 3), Vector2(0, 3)],
		[Vector2(3.2, 3), Vector2(4, 3.7), Vector2(4, 5.3), Vector2(3.3, 6), Vector2(0, 6), Vector2(0, 0)]],
	"I": [[Vector2(2, 0), Vector2(2, 6)], [Vector2(0.8, 0), Vector2(3.2, 0)], [Vector2(0.8, 6), Vector2(3.2, 6)]],
	"T": [[Vector2(0, 0), Vector2(4, 0)], [Vector2(2, 0), Vector2(2, 6)]],
	"W": [[Vector2(0, 0), Vector2(0.8, 6), Vector2(2, 2.6), Vector2(3.2, 6), Vector2(4, 0)]],
	"E": [[Vector2(4, 0), Vector2(0, 0), Vector2(0, 6), Vector2(4, 6)], [Vector2(0, 3), Vector2(3, 3)]],
	"K": [[Vector2(0, 0), Vector2(0, 6)], [Vector2(4, 0), Vector2(0.4, 3.2)], [Vector2(1.6, 2.2), Vector2(4, 6)]],
}

var text := "ORBITWERK"
var scale_px := 11.0
var col := Color8(120, 220, 255)
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var x := 0.0
	var adv := 5.6 * scale_px
	var sweep := fmod(_t * 0.35, 1.6) - 0.3
	for i in text.length():
		var ch := text[i]
		var strokes: Array = LETTERS.get(ch, [])
		var lp := float(i) / float(maxi(text.length() - 1, 1))
		var lit := clampf(1.0 - absf(lp - sweep) * 4.0, 0.0, 1.0)
		var c := col.lerp(Color(1, 1, 1), lit * 0.7)
		for st in strokes:
			var pts := PackedVector2Array()
			for p in st:
				pts.append(Vector2(x, 0) + (p as Vector2) * scale_px)
			draw_polyline(pts, Color(c, 0.12 + 0.1 * lit), 12.0, true)
			draw_polyline(pts, Color(c, 0.3), 6.0, true)
			draw_polyline(pts, c, 2.4, true)
		x += adv
	# Unterstrich mit Bahn
	var w := x - 1.6 * scale_px
	var y := 6.0 * scale_px + 18.0
	draw_line(Vector2(0, y), Vector2(w, y), Color(col, 0.35), 1.5, true)
	var dot := fmod(_t * 0.25, 1.0)
	draw_circle(Vector2(w * dot, y), 3.0, Color(1.0, 0.85, 0.4))
