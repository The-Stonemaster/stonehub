class_name ATMenu
extends Control
## Athena – Auswahlliste im Stonehub-Stil mit Pixelschrift (Titel, Pause, Spielstände, Laden, Rückfragen).
## Steuerung wie im Hauptmenü: Steuerkreuz/Stick (gehalten = Wiederholung), A = Auswählen, B = Zurück.

signal chosen(index: int)
signal back

const REPEAT_DELAY := 0.35
const REPEAT_RATE := 0.11
const ANIM_TIME := 0.12
const ROW_H := 60.0

var index := 0
var active := false
var allow_back := true
var panel: Panel

var _items: Array[PixelText] = []
var _details: Array[PixelText] = []
var _highlight: Panel
var _top := 0.0
var _left := 0.0
var _width := 0.0
var _hold_dir := 0
var _hold_time := 0.0
var _hold_next := 0.0
var _tween: Tween
var _hint_back: Node2D
var _opened_frame := -1


## rect: Lage des Panels (leer = mittig); dim: Hintergrund abdunkeln
func setup(title: String, subtitle: String, items: Array, details: Array = [], back_text: String = "Zurück",
		rect: Rect2 = Rect2(), dim: bool = true) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if dim:
		var d := ColorRect.new()
		d.color = Color(0.03, 0.04, 0.05, 0.62)
		d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(d)
	var head := 0.0 if title == "" else (140.0 if subtitle != "" else 110.0)
	if rect.size == Vector2.ZERO:
		var h := head + items.size() * ROW_H + 40.0
		rect = Rect2((1280.0 - 760.0) / 2.0, (800.0 - h) / 2.0 - 20.0, 760.0, h)
	_width = rect.size.x
	panel = ATMenu.make_panel()
	panel.position = rect.position
	panel.size = rect.size
	add_child(panel)
	_left = rect.position.x + 40.0
	if title != "":
		var t := PixelText.new(title, 7.0, StonehubStyle.TEXT)
		t.position = Vector2(_left, rect.position.y + 30.0)
		add_child(t)
	if subtitle != "":
		var st := PixelText.new(subtitle, 3.0, StonehubStyle.TEXT_DIM)
		st.position = Vector2(_left + 3.0, rect.position.y + 94.0)
		add_child(st)
	_top = rect.position.y + (head if title != "" else 24.0)
	_highlight = StonehubStyle.make_highlight()
	_highlight.size = Vector2(_width - 48.0, ROW_H - 8.0)
	add_child(_highlight)
	for i in items.size():
		var l := PixelText.new(items[i], 4.0, StonehubStyle.TEXT_DIM)
		l.position = Vector2(_left + 8.0, _top + i * ROW_H + 12.0)
		add_child(l)
		_items.append(l)
		var dt := PixelText.new(details[i] if i < details.size() else "", 3.0, StonehubStyle.TEXT_DIM, PixelText.Align.RIGHT)
		dt.position = Vector2(rect.position.x + _width - 48.0, _top + i * ROW_H + 16.0)
		add_child(dt)
		_details.append(dt)
	var footer := Node2D.new()
	footer.position = Vector2(120, 732)
	add_child(footer)
	footer.add_child(button_hint("A", "Auswählen", 0.0))
	_hint_back = button_hint("B", back_text, 260.0)
	footer.add_child(_hint_back)
	_update(false)


static func make_panel() -> Panel:
	var p := StonehubStyle.make_panel()
	var sb := p.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	sb.bg_color = Color(0.07, 0.10, 0.09, 0.93)
	sb.border_color = Color(StonehubStyle.ACCENT, 0.35)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	return p


func set_item(i: int, text: String) -> void:
	_items[i].text = text


func set_detail(i: int, text: String) -> void:
	_details[i].text = text


func set_allow_back(v: bool) -> void:
	allow_back = v
	_hint_back.visible = v


func open(start_index: int = 0) -> void:
	index = clampi(start_index, 0, _items.size() - 1)
	_update(false)
	visible = true
	active = true
	_opened_frame = Engine.get_process_frames()
	_hold_dir = (-1 if Input.is_action_pressed("sh_up") else 0) + (1 if Input.is_action_pressed("sh_down") else 0)
	_hold_time = 0.0
	_hold_next = REPEAT_DELAY


func close() -> void:
	visible = false
	active = false


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened_frame:
		return
	var up := Input.is_action_pressed("sh_up")
	var down := Input.is_action_pressed("sh_down")
	var dir := 0
	if up != down:
		dir = -1 if up else 1
	if dir != _hold_dir:
		_hold_dir = dir
		_hold_time = 0.0
		_hold_next = REPEAT_DELAY
		if dir != 0:
			_move(dir)
	elif dir != 0:
		_hold_time += delta
		while _hold_time >= _hold_next:
			_move(dir)
			_hold_next += REPEAT_RATE
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("at_menu_accept")
		chosen.emit(index)
	elif allow_back and Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("at_menu_back")
		back.emit()


func _move(dir: int) -> void:
	var n := clampi(index + dir, 0, _items.size() - 1)
	if n != index:
		index = n
		StonehubSound.play("at_menu_move")
		_update(true)


func _update(animate: bool) -> void:
	var target := Vector2(_left - 16.0, _top + index * ROW_H)
	if _tween:
		_tween.kill()
	if animate:
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_highlight, "position", target, ANIM_TIME)
	else:
		_highlight.position = target
	for i in _items.size():
		var sel := i == index
		_items[i].color = StonehubStyle.TEXT if sel else StonehubStyle.TEXT_DIM
		_details[i].color = StonehubStyle.ACCENT if sel else StonehubStyle.TEXT_DIM
		var x := _left + (16.0 if sel else 8.0)
		if animate:
			_tween.tween_property(_items[i], "position:x", x, ANIM_TIME)
		else:
			_items[i].position.x = x


static func button_hint(button: String, text: String, x: float) -> Node2D:
	var n := Node2D.new()
	n.position = Vector2(x, 0)
	var icon := Panel.new()
	icon.size = Vector2(34, 34)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.10)
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(17)
	icon.add_theme_stylebox_override("panel", sb)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_child(icon)
	var letter := PixelText.new(button, 3.0, StonehubStyle.TEXT, PixelText.Align.CENTER)
	letter.shadow = false
	letter.position = Vector2(18, 7)
	n.add_child(letter)
	var l := PixelText.new(text, 3.0, StonehubStyle.TEXT_DIM)
	l.position = Vector2(46, 7)
	n.add_child(l)
	return n
