class_name KWUi
extends RefCounted
## Gemeinsames Aussehen der Oberfläche von Kehrwerk: Emaille-Schilder in Petrol und Creme mit Koralle als Akzent,
## dazu Zeichenhilfen für Tafeln, Text, Balken, Tasten und Symbole.

const INK := Color8(22, 52, 62)
const DEEP := Color8(17, 42, 52)
const TEAL := Color8(34, 84, 94)
const TEAL_L := Color8(58, 124, 130)
const CREAM := Color8(255, 244, 220)
const SAND := Color8(238, 218, 180)
const CORAL := Color8(255, 118, 92)
const GOLD := Color8(255, 202, 92)
const MINT := Color8(134, 220, 178)
const DIM := Color8(160, 190, 190)
const BAD := Color8(255, 128, 116)

static var _boxes := {}


static func font() -> Font:
	return ThemeDB.fallback_font


static func text(ci: CanvasItem, p: Vector2, s: String, size := 18, col := CREAM, align := HORIZONTAL_ALIGNMENT_LEFT,
		width := -1.0) -> void:
	ci.draw_string(font(), p, s, align, width, size, col)


static func text_w(s: String, size: int) -> float:
	return font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func para(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, width: float) -> float:
	ci.draw_multiline_string(font(), p, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, -1, col)
	return font().get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, width, size).y


static func box(ci: CanvasItem, r: Rect2, bg: Color, border := Color.TRANSPARENT, radius := 12, width := 2) -> void:
	var key := "%s|%s|%d|%d" % [bg.to_html(), border.to_html(), radius, width]
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(width if border.a > 0.0 else 0)
		sb.set_corner_radius_all(radius)
		if _boxes.size() > 200:
			_boxes.clear()
		_boxes[key] = sb
	ci.draw_style_box(sb, r)


## Emaille-Tafel: dunkler Rand, heller Innenstrich
static func plate(ci: CanvasItem, r: Rect2, bg := TEAL, radius := 14) -> void:
	box(ci, Rect2(r.position + Vector2(0, 5), r.size), Color(0, 0, 0, 0.28), Color.TRANSPARENT, radius)
	box(ci, r, bg, INK, radius, 3)
	box(ci, r.grow(-5), Color.TRANSPARENT, Color(CREAM, 0.22), radius - 4, 1)


static func bar(ci: CanvasItem, r: Rect2, v: float, col: Color) -> void:
	box(ci, r, Color(0, 0, 0, 0.35), Color.TRANSPARENT, int(r.size.y / 2.0))
	if v > 0.01:
		box(ci, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * clampf(v, 0.0, 1.0)), r.size.y)), col,
			Color.TRANSPARENT, int(r.size.y / 2.0))


## Tastenhinweise nebeneinander ab p (linke Mitte); liefert die Breite.
static func keys(ci: CanvasItem, p: Vector2, items: Array, size := 16, col := CREAM) -> float:
	var x := p.x
	for it: Array in items:
		var k := str(it[0])
		var w := maxf(26.0, text_w(k, size - 2) + 14.0)
		box(ci, Rect2(x, p.y - 13, w, 26), CREAM, INK, 13, 2)
		text(ci, Vector2(x, p.y + 5), k, size - 2, INK, HORIZONTAL_ALIGNMENT_CENTER, w)
		x += w + 7
		text(ci, Vector2(x, p.y + 6), str(it[1]), size, col)
		x += text_w(str(it[1]), size) + 20
	return x - p.x


static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI / 2 + i * PI / 5) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, col)


static func coin(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r, Color8(196, 134, 40))
	ci.draw_circle(c, r * 0.8, GOLD)
	ci.draw_rect(Rect2(c.x - r * 0.4, c.y - r * 0.42, r * 0.8, r * 0.22), Color8(196, 134, 40))
	ci.draw_rect(Rect2(c.x - r * 0.12, c.y - r * 0.42, r * 0.24, r * 0.95), Color8(196, 134, 40))


## Symbol eines Rohstoffs
static func mat_icon(ci: CanvasItem, c: Vector2, m: int, s := 9.0) -> void:
	var col: Color = KWDefs.MAT_COL[KWDefs.MATS[m]]
	var d := col.darkened(0.35)
	match m:
		0:
			ci.draw_rect(Rect2(c.x - s * 0.5, c.y - s * 0.5, s, s * 1.5), col)
			ci.draw_rect(Rect2(c.x - s * 0.25, c.y - s, s * 0.5, s * 0.5), d)
		1:
			ci.draw_circle(c, s, col)
			for i in 6:
				ci.draw_circle(c + Vector2.from_angle(i * TAU / 6) * s, s * 0.3, col)
			ci.draw_circle(c, s * 0.4, d)
		2:
			ci.draw_rect(Rect2(c.x - s * 0.7, c.y - s * 0.7, s * 1.4, s * 1.4), col)
			for i in 3:
				var o := (i - 1) * s * 0.5
				ci.draw_line(c + Vector2(o, -s), c + Vector2(o, s), d, 1.5)
			ci.draw_rect(Rect2(c.x - s * 0.35, c.y - s * 0.35, s * 0.7, s * 0.7), d)
		3:
			ci.draw_circle(c + Vector2(0, s * 0.3), s * 0.7, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.6, 0), c + Vector2(0, -s), c + Vector2(s * 0.6, 0)]), col)
			ci.draw_circle(c + Vector2(-s * 0.2, s * 0.3), s * 0.2, col.lightened(0.5))
		4:
			ci.draw_rect(Rect2(c.x - s * 0.9, c.y - s * 0.7, s * 1.8, s * 0.8), col)
			ci.draw_rect(Rect2(c.x - s, c.y - s * 0.1, s * 2, s * 0.6), d)
			ci.draw_rect(Rect2(c.x - s * 0.8, c.y + s * 0.5, s * 0.3, s * 0.4), d)
			ci.draw_rect(Rect2(c.x + s * 0.5, c.y + s * 0.5, s * 0.3, s * 0.4), d)


static func weather_icon(ci: CanvasItem, c: Vector2, w: String, s := 11.0) -> void:
	if w == "sonne" or w == "hitze":
		var col := GOLD if w == "sonne" else CORAL
		for i in 8:
			var v := Vector2.from_angle(i * TAU / 8)
			ci.draw_line(c + v * s * 0.8, c + v * s * 1.25, col, 2.5)
		ci.draw_circle(c, s * 0.6, col)
		return
	var g := Color8(214, 228, 232) if w == "wolken" else Color8(150, 176, 190)
	ci.draw_circle(c + Vector2(-s * 0.5, 0), s * 0.45, g)
	ci.draw_circle(c + Vector2(0, -s * 0.3), s * 0.6, g)
	ci.draw_circle(c + Vector2(s * 0.55, 0), s * 0.45, g)
	ci.draw_rect(Rect2(c.x - s * 0.5, c.y - s * 0.1, s, s * 0.55), g)
	if w == "regen":
		for i in 3:
			ci.draw_line(c + Vector2((i - 1) * s * 0.5, s * 0.65), c + Vector2((i - 1) * s * 0.5 - 3, s * 1.2), Color8(120, 190, 255), 2.0)
	elif w == "sturm":
		ci.draw_polyline(PackedVector2Array([c + Vector2(2, s * 0.3), c + Vector2(-3, s * 0.8), c + Vector2(3, s * 0.8), c + Vector2(-2, s * 1.4)]), GOLD, 2.5)
