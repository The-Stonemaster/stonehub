class_name MWSunDial
extends Control
## Kleine Sonnenuhr: Ring = ein Umlauf der Sonne am Horizont, dunkler Bogen = Mondnacht,
## Punkt = jetzt. Die Sonne wandert im Uhrzeigersinn, oben beginnt der Umlauf.

var sun_t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 4.0
	var cyc := MWDefs.SUN_CYCLE
	draw_arc(c, r, 0.0, TAU, 48, Color(1.0, 0.85, 0.4, 0.55), 3.0, true)
	var a0 := -PI * 0.5 + MWDefs.SUN_DUSK / cyc * TAU
	var a1 := -PI * 0.5 + MWDefs.SUN_NIGHT / cyc * TAU
	var a2 := -PI * 0.5 + MWDefs.SUN_DAWN / cyc * TAU
	var a3 := -PI * 0.5 + TAU
	draw_arc(c, r, a0, a1, 12, Color(0.6, 0.45, 0.4, 0.9), 3.0, true)
	draw_arc(c, r, a1, a2, 16, Color(0.12, 0.14, 0.25, 1.0), 4.0, true)
	draw_arc(c, r, a2, a3, 12, Color(0.6, 0.45, 0.4, 0.9), 3.0, true)
	var a := -PI * 0.5 + fposmod(sun_t, cyc) / cyc * TAU
	var p := c + Vector2(cos(a), sin(a)) * r
	var night := sun_t >= MWDefs.SUN_NIGHT and sun_t < MWDefs.SUN_DAWN
	draw_circle(p, 5.0, Color(0.7, 0.75, 0.9) if night else Color(1.0, 0.9, 0.45))
	draw_circle(p, 5.0, Color(0, 0, 0, 0.6), false, 1.0)
	# Erde in der Mitte (vom Südpol aus steht sie tief am Horizont)
	draw_circle(c, 6.0, Color(0.2, 0.45, 0.85))
	draw_circle(c + Vector2(-1.5, -1.0), 2.5, Color(0.35, 0.7, 0.4))
	draw_arc(c, 6.0, 0, TAU, 16, Color(0.8, 0.9, 1.0, 0.6), 1.0, true)
