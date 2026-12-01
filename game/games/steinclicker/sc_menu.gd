class_name SCMenu
extends Control
## Auswahlliste im Stonehub-Stil für Steinclicker (Titel, Pause, Spielstände).
## Steuerkreuz/Stick hoch/runter (gehalten = Wiederholung), A = Auswählen, B = Zurück.
## Einträge können rechts einen Wert zeigen (z. B. „Level 1“), den links/rechts ändert (Signal changed).

signal chosen(index: int)
signal changed(index: int, dir: int)
signal moved(index: int)
signal back

const ROW_H := 54.0
const REPEAT_DELAY := 0.3
const REPEAT_RATE := 0.09
const ANIM_TIME := 0.12

var index := 0
var active := false
var allow_back := true
var items: Array = []
var values: Array = []

var _rows: Array[Label] = []
var _vals: Array[Label] = []
var _hl: Panel
var _panel: Panel
var _title: Label
var _sub: Label
var _hints: HBoxContainer
var _top := 0.0
var _left := 0.0
var _width := 0.0
var _opened := -1
var _dir := Vector2i.ZERO
var _t := 0.0
var _next := 0.0
var _tween: Tween


## rect = Lage des Panels (leer → mittig, Höhe nach Einträgen); dim_alpha 0 = ohne Abdunklung.
## Ohne Titel beginnen die Einträge direkt oben im Panel.
func setup(title: String, subtitle: String, entries: Array, hint_items: Array, rect := Rect2(),
		dim_alpha := 0.62) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if dim_alpha > 0.0:
		add_child(SCUi.dim_rect(dim_alpha))
	var head := 0.0 if title == "" else (112.0 if subtitle != "" else 84.0)
	if rect.size == Vector2.ZERO:
		var w := 620.0
		var h := head + entries.size() * ROW_H + 96.0
		rect = Rect2(((Vector2(1280, 800) - Vector2(w, h)) * 0.5).round(), Vector2(w, h))
	_panel = SCUi.panel()
	SCUi.place(self, _panel, rect.position, rect.size)
	_title = SCUi.label(title, 40)
	SCUi.place(self, _title, rect.position + Vector2(36, 20))
	_sub = SCUi.label(subtitle, 19, SCUi.DIM)
	SCUi.place(self, _sub, rect.position + Vector2(38, 72), Vector2(rect.size.x - 76, 28))
	_left = rect.position.x
	_width = rect.size.x
	_top = rect.position.y + head + 24.0
	_hl = StonehubStyle.make_highlight()
	add_child(_hl)
	_hints = SCUi.hints(hint_items)
	SCUi.place(self, _hints, Vector2(rect.position.x + 36, rect.end.y - 54))
	set_items(entries)
	visible = false


func set_items(entries: Array, vals: Array = []) -> void:
	items = entries
	values = vals.duplicate()
	values.resize(entries.size())
	for i in values.size():
		if values[i] == null:
			values[i] = ""
	for l in _rows:
		l.queue_free()
	for l in _vals:
		l.queue_free()
	_rows.clear()
	_vals.clear()
	for i in entries.size():
		var l := SCUi.label(str(entries[i]), 28)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		SCUi.place(self, l, Vector2(_left + 46, _top + i * ROW_H), Vector2(_width - 92, ROW_H - 6))
		_rows.append(l)
		var v := SCUi.label(str(values[i]), 24, StonehubStyle.ACCENT)
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		SCUi.place(self, v, Vector2(_left + 46, _top + i * ROW_H), Vector2(_width - 92, ROW_H - 6))
		_vals.append(v)
	index = clampi(index, 0, maxi(0, entries.size() - 1))
	_update(false)


func set_value(i: int, v: String) -> void:
	values[i] = v
	_vals[i].text = v


func set_title(t: String, subtitle := "") -> void:
	_title.text = t
	_sub.text = subtitle


func open(start := 0) -> void:
	index = clampi(start, 0, maxi(0, _rows.size() - 1))
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_dir = _current_dir()  # gehaltene Richtung beim Öffnen nicht sofort als Bewegung werten
	_t = 0.0
	_next = REPEAT_DELAY
	_update(false)


func close() -> void:
	active = false
	visible = false


func just_opened() -> bool:
	return Engine.get_process_frames() == _opened


func _current_dir() -> Vector2i:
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


func _poll(delta: float) -> Vector2i:
	var d := _current_dir()
	if d != _dir:
		_dir = d
		_t = 0.0
		_next = REPEAT_DELAY
		return d
	if d == Vector2i.ZERO:
		return d
	_t += delta
	if _t >= _next:
		_next += REPEAT_RATE
		return d
	return Vector2i.ZERO


func _process(delta: float) -> void:
	if not active or just_opened():
		return
	var d := _poll(delta)
	if d.y != 0:
		move_by(d.y)
	elif d.x != 0 and str(values[index]) != "":
		StonehubSound.play("sc_menu_move", -3.0)
		changed.emit(index, d.x)
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("sc_menu_accept", -2.0)
		chosen.emit(index)
	elif allow_back and Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("sc_menu_back", -2.0)
		back.emit()


## Antippen / Mausklick: wählt den Eintrag unter dem Punkt sofort aus.
func tap(p: Vector2) -> bool:
	if not active or just_opened():
		return false
	for i in _rows.size():
		var r := Rect2(_left + 22, _top + i * ROW_H, _width - 44, ROW_H - 6)
		if r.has_point(p):
			index = i
			_update(false)
			StonehubSound.play("sc_menu_accept", -2.0)
			chosen.emit(i)
			return true
	return false


func move_by(dir: int) -> void:
	var n := clampi(index + dir, 0, _rows.size() - 1)
	if n != index:
		index = n
		StonehubSound.play("sc_menu_move", -3.0)
		_update(true)
		moved.emit(index)


func _update(animate: bool) -> void:
	var target := Vector2(_left + 22, _top + index * ROW_H)
	_hl.size = Vector2(_width - 44, ROW_H - 6)
	if _tween:
		_tween.kill()
	if animate:
		_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_hl, "position", target, ANIM_TIME)
	else:
		_hl.position = target
	for i in _rows.size():
		var sel := i == index
		_rows[i].add_theme_color_override("font_color", SCUi.TEXT if sel else SCUi.DIM)
		_vals[i].add_theme_color_override("font_color", StonehubStyle.ACCENT if sel else SCUi.DIM)
