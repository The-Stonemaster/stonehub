class_name PETankIcon
extends Control
## Kleines Bild eines Panzers (Läufe, Sockel, Körper, Türme) für Karten und Menüs.

var cls := "tank"
var color := Color8(20, 172, 224)
var angle := -0.6
var scale_r := 0.28          ## Körperradius relativ zur kleineren Seite


func setup(c: String, col: Color, size_px: Vector2) -> PETankIcon:
	cls = c
	color = col
	custom_minimum_size = size_px
	size = size_px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self


func set_class(c: String, col := Color(-1, 0, 0)) -> void:
	cls = c
	if col.r >= 0.0:
		color = col
	queue_redraw()


func _draw() -> void:
	var d := PETanks.info(cls)
	var R := minf(size.x, size.y) * scale_r
	var p := size * 0.5
	var gray := PEWorld.BARREL
	var spikes: String = d.get("spikes", "")
	var dark := Color8(85, 85, 85)
	match spikes:
		"hex", "land":
			_poly(p, R * 1.25, 6, 0.0, dark)
		"spike":
			_star(p, R * 1.32, 6, dark)
		"dom":
			_poly(p, R * 1.5, 6, 0.0, PEWorld.DOM_BASE)
	for b: Dictionary in d["barrels"]:
		var ba := angle + float(b["a"])
		var dir := Vector2.from_angle(ba)
		var side := Vector2(-dir.y, dir.x)
		var x0 := float(b["x"]) * R
		var x1 := float(b["l"]) * R
		var hw := float(b["w"]) * R * 0.5
		var tw := float(b["tw"])
		var y := float(b["y"]) * R
		var h0 := hw if tw >= 1.0 else hw
		var h1 := hw * tw
		var pts := PackedVector2Array([p + dir * x0 + side * (y - h0), p + dir * x1 + side * (y - h1),
			p + dir * x1 + side * (y + h1), p + dir * x0 + side * (y + h0)])
		_fill(pts, gray)
		if b["trap"]:
			var t0 := p + dir * x1
			var t1 := p + dir * (x1 + 0.38 * R)
			_fill(PackedVector2Array([t0 + side * (y - hw), t1 + side * (y - hw * 1.45),
				t1 + side * (y + hw * 1.45), t0 + side * (y + hw)]), gray)
	match str(d.get("body", "circle")):
		"square":
			_poly(p, R * 1.12, 4, angle + PI * 0.25, color)
		"triangle":
			_poly(p, R * 1.25, 3, angle, color)
		_:
			draw_circle(p, R, color)
			draw_arc(p, R - 1.0, 0, TAU, 40, color * Color(0.75, 0.75, 0.75), 2.0, true)
	for td: Dictionary in d["turrets"]:
		var tp := p
		if float(td["r"]) > 0.0:
			tp = p + Vector2.from_angle(angle + float(td["a"])) * float(td["r"]) * R
		var dir := Vector2.from_angle(angle)
		var side := Vector2(-dir.y, dir.x)
		var hw := float(td["w"]) * R * 0.5
		var tl := float(td["l"]) * R
		_fill(PackedVector2Array([tp + side * -hw, tp + dir * tl + side * -hw, tp + dir * tl + side * hw, tp + side * hw]), gray)
		draw_circle(tp, float(td["s"]) * R, gray)
		draw_arc(tp, float(td["s"]) * R - 0.5, 0, TAU, 20, gray * Color(0.75, 0.75, 0.75), 1.5, true)


func _fill(pts: PackedVector2Array, c: Color) -> void:
	draw_colored_polygon(pts, c)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, c * Color(0.75, 0.75, 0.75), 2.0, true)


func _poly(p: Vector2, r: float, n: int, rot: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(p + Vector2.from_angle(rot + TAU * i / n) * r)
	_fill(pts, c)


func _star(p: Vector2, r: float, n: int, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in n * 2:
		pts.append(p + Vector2.from_angle(TAU * i / (n * 2)) * (r if i % 2 == 0 else r * 0.72))
	_fill(pts, c)
