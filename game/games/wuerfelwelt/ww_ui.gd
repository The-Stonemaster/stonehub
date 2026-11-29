class_name WWUi
extends RefCounted
## Oberflächen-Bausteine für Würfelwelt im Stonehub-Stil (Waldgrün, dunkle Panels).

const BG := Color(0.04, 0.09, 0.06, 0.9)
const BG_SOFT := Color(0.04, 0.09, 0.06, 0.66)
const LINE := Color(StonehubStyle.ACCENT, 0.4)
const ACCENT := StonehubStyle.ACCENT
const TEXT := StonehubStyle.TEXT
const DIM := StonehubStyle.TEXT_DIM
const BAD := Color8(255, 110, 96)
const WARN := Color8(255, 200, 90)
const SLOT := 54.0


static func label(text: String, size: int, col := TEXT, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel(bg := BG, border := LINE, radius := 12) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", box(bg, border, radius))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func box(bg: Color, border: Color, radius := 12, width := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	return sb


static func place(parent: Control, node: Control, pos: Vector2, size := Vector2.ZERO) -> Control:
	parent.add_child(node)
	node.position = pos
	if size != Vector2.ZERO:
		node.size = size
	return node


static func dim_rect(alpha := 0.6) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.01, 0.03, 0.02, alpha)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Runde Tasten-Hinweise: [["A", "Auswählen"], ["B", "Zurück"]]
static func hints(items: Array, size := 18) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it: Array in items:
		var b := HBoxContainer.new()
		b.add_theme_constant_override("separation", 8)
		b.add_child(key_icon(str(it[0])))
		var t := label(str(it[1]), size, DIM)
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(t)
		row.add_child(b)
	return row


static func key_icon(text: String) -> Panel:
	var icon := Panel.new()
	var w := 30.0 if text.length() <= 1 else 14.0 + text.length() * 10.0
	icon.custom_minimum_size = Vector2(w, 30)
	icon.add_theme_stylebox_override("panel", box(Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.45), 15))
	var letter := label(text, 15)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.add_child(letter)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## Zeichnet einen Inventarplatz mit Symbol, Anzahl und Abnutzungsbalken.
static func draw_slot(ci: CanvasItem, r: Rect2, id: String, count: int, wear: int, selected := false,
		font: Font = null) -> void:
	ci.draw_style_box(box(Color(0.0, 0.0, 0.0, 0.42), Color(1, 1, 1, 0.16) if not selected else ACCENT,
		6, 2 if not selected else 3), r)
	if id == "" or count <= 0:
		return
	var inner := r.grow(-7)
	WWIcons.draw(ci, id, inner)
	var f := font if font else ThemeDB.fallback_font
	if count > 1:
		var t := str(count)
		var pos := r.position + Vector2(r.size.x - 6, r.size.y - 6)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		ci.draw_string_outline(f, pos - Vector2(w, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 4, Color(0, 0, 0, 0.9))
		ci.draw_string(f, pos - Vector2(w, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, TEXT)
	var dur := int(WWItems.def(id).get("dur", 0))
	if dur > 0 and wear > 0:
		var frac := clampf(1.0 - float(wear) / dur, 0.0, 1.0)
		var bar := Rect2(r.position + Vector2(7, r.size.y - 9), Vector2(r.size.x - 14, 4))
		ci.draw_rect(bar, Color(0, 0, 0, 0.8))
		ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, 4)), Color(1.0 - frac, frac, 0.2))


static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## Wiederholung beim Halten einer Richtung (beide Achsen)
class Repeat extends RefCounted:
	const DELAY := 0.3
	const RATE := 0.09
	var _dir := Vector2i.ZERO
	var _t := 0.0
	var _next := 0.0

	func _current() -> Vector2i:
		var d := Vector2i.ZERO
		if Input.is_action_pressed("sh_up"):
			d.y -= 1
		if Input.is_action_pressed("sh_down"):
			d.y += 1
		if Input.is_action_pressed("sh_left"):
			d.x -= 1
		if Input.is_action_pressed("sh_right"):
			d.x += 1
		return d

	func poll(delta: float) -> Vector2i:
		var d := _current()
		if d != _dir:
			_dir = d
			_t = 0.0
			_next = DELAY
			return d
		if d == Vector2i.ZERO:
			return d
		_t += delta
		if _t >= _next:
			_next += RATE
			return d
		return Vector2i.ZERO

	func reset() -> void:
		_dir = _current()
		_t = 0.0
		_next = DELAY
