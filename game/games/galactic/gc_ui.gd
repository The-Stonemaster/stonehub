class_name GCUi
extends RefCounted
## Bausteine für die Oberflächen von Galactic Crystal (Weltraum-Look: dunkle Panels, Kristall-Akzent).

const BG := Color(0.035, 0.07, 0.09, 0.9)
const BG_SOFT := Color(0.035, 0.07, 0.09, 0.72)
const BG_SOLID := Color(0.035, 0.07, 0.09, 0.97)  ## Vollbild-Fenster (Shop, Garage): Welt scheint nicht durch
const LINE := Color(0.47, 0.94, 1.0, 0.35)
const ACCENT := Color8(118, 240, 255)
const TEXT := Color8(232, 244, 248)
const DIM := Color8(138, 166, 176)
const GOOD := Color8(120, 230, 140)
const BAD := Color8(255, 110, 110)
const WARN := Color8(255, 200, 70)
const GOLD := Color8(255, 222, 120)


static func label(text: String, size: int, col := TEXT, outline_size := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline_size > 0:
		l.add_theme_constant_override("outline_size", outline_size)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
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


static func highlight() -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(ACCENT, 0.16)
	sb.border_color = ACCENT
	sb.border_width_left = 4
	sb.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Runde Tasten-Hinweise wie im Hauptmenü: [("A", "Kaufen"), ("B", "Zurück")]
static func hints(items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it in items:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		var icon := Panel.new()
		icon.custom_minimum_size = Vector2(30, 30)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.1)
		sb.border_color = Color(1, 1, 1, 0.4)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(15)
		icon.add_theme_stylebox_override("panel", sb)
		var letter := label(str(it[0]), 15)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.add_child(letter)
		box.add_child(icon)
		var t := label(str(it[1]), 19, DIM)
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(t)
		row.add_child(box)
	return row


## Zahl mit Tausenderpunkten.
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func dim_rect() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.01, 0.03, 0.04, 0.72)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Einfacher Balken (Hintergrund + Füllung).
class Bar extends Control:
	var ratio := 1.0:
		set(v):
			ratio = clampf(v, 0.0, 1.0)
			queue_redraw()
	var color := GCUi.ACCENT

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45), true)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * ratio, size.y)), color, true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.25), false, 1.5)


## Wiederholung beim Halten einer Richtung (wie im Hauptmenü).
class Repeat extends RefCounted:
	const DELAY := 0.32
	const RATE := 0.09
	var _dir := Vector2i.ZERO
	var _t := 0.0
	var _next := 0.0

	## Gibt die Richtung zurück, in die in diesem Bild bewegt werden soll (oder ZERO).
	func _current() -> Vector2i:
		var d := Vector2i.ZERO
		if Input.is_action_pressed("sh_left"):
			d.x -= 1
		if Input.is_action_pressed("sh_right"):
			d.x += 1
		if Input.is_action_pressed("sh_up"):
			d.y -= 1
		if Input.is_action_pressed("sh_down"):
			d.y += 1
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

	## Beim Öffnen: eine bereits gehaltene Richtung löst erst nach der Wartezeit aus.
	func reset() -> void:
		_dir = _current()
		_t = 0.0
		_next = DELAY
