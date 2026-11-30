class_name AAMenu
extends Control
## Auswahlliste im Stonehub-Stil (Startbildschirm, Pause, Rückfragen). A = Auswählen, B = Zurück.
## Läuft auch bei angehaltenem Spiel.

signal chosen(index: int)
signal back

const ROW_H := 54.0

var index := 0
var active := false
var items: Array = []
var width := 560.0
var y_offset := 0.0
var _rows: Array[Label] = []
var _hl: Panel
var _title: Label
var _sub: Label
var _panel: Panel
var _hints: HBoxContainer
var _repeat := AAUi.Repeat.new()
var _top := 0.0
var _opened := -1
var _dim: ColorRect


func setup(title: String, subtitle: String, entries: Array, back_hint := "Zurück", p_width := 560.0,
		dim_alpha := 0.5, p_y_offset := 0.0) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	width = p_width
	y_offset = p_y_offset
	_dim = AAUi.dim_rect(dim_alpha)
	add_child(_dim)
	_panel = AAUi.panel()
	add_child(_panel)
	_title = AAUi.label(title, 38)
	add_child(_title)
	_sub = AAUi.label(subtitle, 19, AAUi.DIM)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_sub)
	_hl = StonehubStyle.make_highlight()
	add_child(_hl)
	_hints = AAUi.hints([["A", "Auswählen"], ["B", back_hint]])
	add_child(_hints)
	set_items(entries)
	visible = false


func set_items(entries: Array) -> void:
	items = entries
	for l in _rows:
		l.queue_free()
	_rows.clear()
	var sub_h := 30.0 if _sub.text.length() < 48 else 56.0
	var h := 100.0 + sub_h + entries.size() * ROW_H + 72.0
	var pos := Vector2((1280.0 - width) / 2.0, (800.0 - h) / 2.0 + y_offset).round()
	_panel.position = pos
	_panel.size = Vector2(width, h)
	_title.position = pos + Vector2(36, 20)
	_sub.position = pos + Vector2(38, 72)
	_sub.size = Vector2(width - 76, sub_h)
	_top = pos.y + 84.0 + sub_h
	_hl.position = Vector2(pos.x + 22, _top)
	_hl.size = Vector2(width - 44, ROW_H - 6)
	for i in entries.size():
		var l := AAUi.label(str(entries[i]), 26)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		AAUi.place(self, l, Vector2(pos.x + 46, _top + i * ROW_H), Vector2(width - 92, ROW_H - 6))
		_rows.append(l)
	_hints.position = Vector2(pos.x + 36, pos.y + h - 52)
	index = clampi(index, 0, maxi(0, entries.size() - 1))
	_update()


func set_title(t: String) -> void:
	_title.text = t


func set_subtitle(t: String) -> void:
	_sub.text = t
	set_items(items)


func open(start := 0) -> void:
	index = clampi(start, 0, maxi(0, _rows.size() - 1))
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_update()


func close() -> void:
	active = false
	visible = false


func just_opened() -> bool:
	return Engine.get_process_frames() == _opened


func _process(delta: float) -> void:
	if not active or just_opened():
		return
	var d := _repeat.poll(delta).y
	if d != 0:
		var n := clampi(index + d, 0, _rows.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("aa_menu_move", -4.0)
			_update()
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("aa_menu_accept", -3.0)
		chosen.emit(index)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("aa_menu_back", -3.0)
		back.emit()


func _update() -> void:
	if _hl == null:
		return
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		_rows[i].add_theme_color_override("font_color", AAUi.TEXT if i == index else AAUi.DIM)
