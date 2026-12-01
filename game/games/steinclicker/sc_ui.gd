class_name SCUi
extends RefCounted
## Oberflächen-Bausteine für Steinclicker im Stonehub-Stil (dunkle Glas-Panels, Akzentlinie).

const BG := Color(0.02, 0.05, 0.04, 0.92)
const TEXT := StonehubStyle.TEXT
const DIM := StonehubStyle.TEXT_DIM
const GOLD := Color8(255, 220, 120)
const BAD := Color8(255, 120, 110)


static func label(text: String, size: int, col := TEXT, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func box(bg: Color, border: Color, radius := 12, width := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	return sb


static func panel(accent: Color = StonehubStyle.ACCENT, bg := BG) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", box(bg, Color(accent, 0.35)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func place(parent: Node, node: Control, pos: Vector2, size := Vector2.ZERO) -> Control:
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
	row.add_theme_constant_override("separation", 22)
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
	var w := 30.0 if text.length() <= 1 else 16.0 + text.length() * 9.0
	icon.custom_minimum_size = Vector2(w, 30)
	icon.add_theme_stylebox_override("panel", box(Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.45), 15))
	var letter := label(text, 15)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.add_child(letter)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## 12345 → "12.345"
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## 83.456 → "1:23.45"
static func fmt_time(t: float) -> String:
	var cs := int(floorf(maxf(t, 0.0) * 100.0 + 0.0001))
	return "%d:%02d.%02d" % [cs / 6000, (cs / 100) % 60, cs % 100]


## 83.4 → "1:24" (aufgerundet, für Restzeit)
static func fmt_clock(t: float) -> String:
	var s := int(ceilf(maxf(t, 0.0) - 0.0001))
	return "%d:%02d" % [s / 60, s % 60]
