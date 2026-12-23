class_name KWBatch
extends RefCounted
## Sammelt viele kleine Formen zu einem einzigen Zeichenaufruf. Jede Form, die Godot einzeln zeichnet, kostet
## einen eigenen Aufruf an die Grafikkarte; ein volles Viertel käme so auf mehrere Tausend je Bild.
## Die Methoden heißen wie bei CanvasItem, darum nimmt KWArt beides entgegen. Am Ende: flush(ci).

var pts := PackedVector2Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()
var xf := Transform2D.IDENTITY
var _moved := false


func flush(ci: CanvasItem) -> void:
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)
	pts.clear()
	cols.clear()
	idx.clear()


func draw_set_transform_matrix(t: Transform2D) -> void:
	xf = t
	_moved = t != Transform2D.IDENTITY


## Vielecke ab acht Ecken sind hier immer rund (Ellipsen) und werden als Fächer zerlegt, der Rest darf
## einspringende Ecken haben.
func draw_colored_polygon(p: PackedVector2Array, col: Color) -> void:
	var n := p.size()
	if n > 3 and n < 8:
		var tri := Geometry2D.triangulate_polygon(p)
		if not tri.is_empty():
			var b := pts.size()
			_points(p, col)
			for i in tri:
				idx.append(b + i)
			return
	_fan(p, col)


func _points(p: PackedVector2Array, col: Color) -> void:
	pts.append_array(xf * p if _moved else p)
	for i in p.size():
		cols.append(col)


func _fan(p: PackedVector2Array, col: Color) -> void:
	var b := pts.size()
	_points(p, col)
	for i in range(1, p.size() - 1):
		idx.append(b)
		idx.append(b + i)
		idx.append(b + i + 1)


func draw_circle(c: Vector2, r: float, col: Color) -> void:
	var n := clampi(int(r * 1.6) + 6, 8, 40)
	var p := PackedVector2Array()
	for i in n:
		p.append(c + Vector2.from_angle(i * TAU / n) * r)
	_fan(p, col)


func draw_rect(r: Rect2, col: Color) -> void:
	_fan(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), col)


func draw_line(a: Vector2, b: Vector2, col: Color, width := 1.0) -> void:
	var o := (b - a).orthogonal().normalized() * width * 0.5
	_fan(PackedVector2Array([a + o, b + o, b - o, a - o]), col)


## Linienzug aus einem Band: an den Ecken teilen sich die Stücke ihre Punkte, darum gibt es weder Lücken noch
## doppelt gedeckte Stellen.
func draw_polyline(p: PackedVector2Array, col: Color, width := 1.0) -> void:
	var n := p.size()
	var b := pts.size()
	var band := PackedVector2Array()
	for i in n:
		var d0 := (p[i] - p[maxi(i - 1, 0)]).normalized()
		var d1 := (p[mini(i + 1, n - 1)] - p[i]).normalized()
		var o := (d0 + d1).normalized().orthogonal()
		var edge := (d1 if i == 0 else d0).orthogonal()
		o *= width * 0.5 / maxf(o.dot(edge), 0.5)
		band.append(p[i] + o)
		band.append(p[i] - o)
	_points(band, col)
	for i in n - 1:
		var k := b + i * 2
		for j: int in [k, k + 1, k + 2, k + 2, k + 1, k + 3]:
			idx.append(j)


func draw_arc(c: Vector2, r: float, from: float, to: float, n: int, col: Color, width := 1.0) -> void:
	var p := PackedVector2Array()
	for i in n:
		p.append(c + Vector2.from_angle(lerpf(from, to, float(i) / (n - 1))) * r)
	draw_polyline(p, col, width)
