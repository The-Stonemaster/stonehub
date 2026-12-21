class_name GGUi
extends RefCounted
## Bausteine der Oberflächen von Goldgestein: dunkle Panels im Stil der Handheld- und Konsolenmenüs der
## 2000er/2010er mit Goldakzent – Warnstreifen-Bänder (Baustelle), schräge Auswahlbalken, Tasten-Hinweise, Balken
## und Wiederholung beim Halten.

const BG := Color(0.07, 0.065, 0.05, 0.92)
const BG_SOFT := Color(0.07, 0.065, 0.05, 0.74)
const ACCENT := Color8(244, 192, 56)        ## Auswahl, Rahmen, Balken (Gold)
const GOLD := Color8(255, 208, 64)
const SILVER := Color8(205, 214, 228)
const BRONZE := Color8(222, 142, 82)
const RED := Color8(236, 72, 60)
const BLUE := Color8(92, 172, 255)
const GREEN := Color8(110, 220, 120)
const TEXT := StonehubStyle.TEXT
const DIM := StonehubStyle.TEXT_DIM
const LINE := Color(0.96, 0.76, 0.25, 0.45)
const AMBER := Color8(255, 150, 40)


static func label(text: String, size: int, col := TEXT, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.02, 0.9))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Pixelschrift (Großbuchstaben) als Node2D – für Platz, Runden, Countdown und Banner.
static func pixel(text: String, px: float, col := TEXT, align := PixelText.Align.LEFT) -> PixelText:
	var p := PixelText.new(text, px, col, align)
	p.shadow_color = Color(0.01, 0.03, 0.02, 0.8)
	return p


static func panel(bg := BG, border := LINE, radius := 10, border_w := 2, shadow := true) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	if shadow:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func place(parent: Control, node: Control, pos: Vector2, size := Vector2.ZERO) -> Control:
	parent.add_child(node)
	node.position = pos
	if size != Vector2.ZERO:
		node.size = size
	return node


## Rechtsbündig einhängen: rechte Kante bei right_x (Koordinaten des Elternknotens). Wird der Inhalt breiter,
## wächst der Knoten nach links – so ragen Tastenhinweise nie über den Rand.
static func place_right(parent: Control, node: Control, right_x: float, y: float) -> Control:
	node.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	parent.add_child(node)
	var ms := node.get_combined_minimum_size()
	node.position = Vector2(right_x - ms.x, y)
	node.size = ms
	return node


## Auswahlbalken: schräg angeschnittener orangener Balken mit hellem Rand.
static func highlight() -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(ACCENT, 0.22)
	sb.border_color = ACCENT
	sb.border_width_left = 6
	sb.border_width_bottom = 2
	sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_left = 4
	sb.shadow_color = Color(ACCENT, 0.22)
	sb.shadow_size = 10
	sb.skew = Vector2(0.18, 0)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func dim_rect(alpha := 0.6) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.01, 0.03, 0.02, alpha)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Tasten-Hinweise: [["A", "Auswählen"], ["B", "Zurück"]]
static func hints(items: Array, size := 18) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it: Array in items:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		box.add_child(key_icon(str(it[0])))
		var t := label(str(it[1]), size, DIM, 4)   # dunkle Kontur: lesbar auch direkt über der 3D-Szene
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(t)
		row.add_child(box)
	return row


## Tastensymbol (rund für einzelne Buchstaben, sonst Pille). Farben wie auf dem Pad (A grün, B rot …).
static func key_icon(text: String) -> Panel:
	var icon := Panel.new()
	var w := 30.0 if text.length() <= 1 else 14.0 + text.length() * 10.0
	icon.custom_minimum_size = Vector2(w, 30)
	var sb := StyleBoxFlat.new()
	var tint := {"A": GREEN, "B": RED, "X": BLUE, "Y": GOLD}.get(text, Color(1, 1, 1)) as Color
	sb.bg_color = Color(tint, 0.18)
	sb.border_color = Color(tint, 0.75)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(15)
	icon.add_theme_stylebox_override("panel", sb)
	var letter := label(text, 15)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.add_child(letter)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## Warnstreifen (gelb/schwarz, schräg) in ein Rechteck zeichnen.
static func draw_stripes(ci: CanvasItem, r: Rect2, w: float, c1 := Color(0.96, 0.76, 0.2, 0.9), c2 := Color(0.06, 0.06, 0.06, 0.9)) -> void:
	ci.draw_rect(r, c2)
	var x := r.position.x - r.size.y
	var i := 0
	while x < r.end.x:
		var pts := PackedVector2Array([Vector2(x, r.end.y), Vector2(x + w, r.end.y), Vector2(x + w + r.size.y, r.position.y),
			Vector2(x + r.size.y, r.position.y)])
		var clipped := Geometry2D.intersect_polygons(pts, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
			Vector2(r.position.x, r.end.y)]))
		for poly in clipped:
			ci.draw_colored_polygon(poly, c1)
		x += w * 2.0
		i += 1


## Spielzeit: 4523 s → "1:15 h", unter einer Stunde "42 min"
static func fmt_play(sec: float) -> String:
	var m := int(sec / 60.0)
	if m < 60:
		return "%d min" % m
	return "%d:%02d h" % [m / 60, m % 60]


## Leiste mit Wertebalken (0..1) für die Fahrwerte.
static func stat_bar(name: String, v: float, width := 240.0) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(width + 150.0, 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(name, 17, DIM)
	place(row, l, Vector2(0, 0), Vector2(146, 26))
	var bg := panel(Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.12), 4, 1)
	place(row, bg, Vector2(150, 5), Vector2(width, 16))
	var fill := panel(ACCENT, Color(1, 1, 1, 0.35), 4, 1)
	fill.name = "Fuellung"
	place(row, fill, Vector2(150, 5), Vector2(maxf(8.0, width * clampf(v, 0.0, 1.0)), 16))
	return row


static func set_stat(row: Control, v: float, width := 240.0) -> void:
	var fill := row.get_node_or_null("Fuellung") as Control
	if fill != null:
		fill.size.x = maxf(8.0, width * clampf(v, 0.0, 1.0))


## Wiederholung beim Halten einer Richtung (senkrecht oder waagerecht).
class Repeat extends RefCounted:
	const DELAY := 0.32
	const RATE := 0.1
	var neg := "sh_up"
	var pos := "sh_down"
	var _dir := 0
	var _t := 0.0
	var _next := 0.0

	func _init(a_neg := "sh_up", a_pos := "sh_down") -> void:
		neg = a_neg
		pos = a_pos

	func _current() -> int:
		var d := 0
		if Input.is_action_pressed(neg):
			d -= 1
		if Input.is_action_pressed(pos):
			d += 1
		return d

	func poll(delta: float) -> int:
		var d := _current()
		if d != _dir:
			_dir = d
			_t = 0.0
			_next = DELAY
			return d
		if d == 0:
			return 0
		_t += delta
		if _t >= _next:
			_next += RATE
			return d
		return 0

	func reset() -> void:
		_dir = _current()
		_t = 0.0
		_next = DELAY
