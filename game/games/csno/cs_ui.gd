class_name CSUi
extends RefCounted
## Bausteine für die Oberflächen von CS:NO. Menüs im Stonehub-Stil (Waldgrün, dunkle Panels),
## die Anzeige im Spiel mit kräftigen Pixelzahlen in Bernstein (an Shooter der frühen 2000er angelehnt).

const BG := Color(0.04, 0.09, 0.06, 0.9)
const BG_SOFT := Color(0.03, 0.05, 0.04, 0.62)
const LINE := Color(StonehubStyle.ACCENT, 0.4)
const ACCENT := StonehubStyle.ACCENT
const TEXT := StonehubStyle.TEXT
const DIM := StonehubStyle.TEXT_DIM
const AMBER := Color8(255, 186, 72)
const RED := Color8(240, 80, 64)
const MONEY := Color8(126, 214, 120)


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


static func panel(bg := BG, border := LINE, radius := 12) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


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
static func hints(items: Array, size := 19) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it: Array in items:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		box.add_child(key_icon(str(it[0])))
		var t := label(str(it[1]), size, DIM)
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(t)
		row.add_child(box)
	return row


static func key_icon(text: String) -> Panel:
	var icon := Panel.new()
	var w := 30.0 if text.length() <= 1 else 14.0 + text.length() * 10.0
	icon.custom_minimum_size = Vector2(w, 30)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.1)
	sb.border_color = Color(1, 1, 1, 0.45)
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


## Zahl mit deutschem Komma, ohne überflüssige Nullen (1,25 · 2,0 · 4,0).
static func num_text(v: float) -> String:
	var t := ("%.2f" % v).rstrip("0")
	if t.ends_with("."):
		t += "0"
	return t.replace(".", ",")


static func money_text(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out + " $"


## Wiederholung beim Halten einer Richtung (hoch/runter oder links/rechts).
class Repeat extends RefCounted:
	const DELAY := 0.32
	const RATE := 0.1
	var neg := "sh_up"
	var pos := "sh_down"
	var _dir := 0
	var _t := 0.0
	var _next := 0.0

	func _init(n := "sh_up", p := "sh_down") -> void:
		neg = n
		pos = p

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
