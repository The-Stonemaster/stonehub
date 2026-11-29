class_name WWMenu
extends Control
## Auswahlliste im Stonehub-Stil (Startbildschirm, Pause, Rückfragen, Spielmodus).
## A = Auswählen, B = Zurück. Einträge können rechts einen Wert zeigen (z. B. „Überleben“), den
## links/rechts oder A umschaltet (Signal toggled). Läuft auch bei angehaltenem Spiel.

signal chosen(index: int)
signal toggled(index: int, dir: int)
signal back

const ROW_H := 54.0

var index := 0
var active := false
var items: Array = []
var values: Array = []         ## Text rechts je Eintrag ("" = keiner)
var width := 560.0
var y_offset := 0.0            ## nach unten verschieben (Platz für ein Logo)
var _rows: Array[Label] = []
var _vals: Array[Label] = []
var _hl: Panel
var _title: Label
var _sub: Label
var _panel: Panel
var _hints: Control
var _repeat := WWUi.Repeat.new()
var _top := 0.0
var _opened := -1
var _dim: ColorRect


func setup(title: String, subtitle: String, entries: Array, back_hint := "Zurück", p_width := 560.0,
		dim_alpha := 0.5) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	width = p_width
	_dim = WWUi.dim_rect(dim_alpha)
	add_child(_dim)
	_panel = WWUi.panel()
	add_child(_panel)
	_title = WWUi.label(title, 40)
	add_child(_title)
	_sub = WWUi.label(subtitle, 19, WWUi.DIM)
	add_child(_sub)
	_hl = StonehubStyle.make_highlight()
	add_child(_hl)
	_hints = WWUi.hints([["A", "Auswählen"], ["B", back_hint]])
	add_child(_hints)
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
	var h := 128.0 + entries.size() * ROW_H + 72.0
	var pos := Vector2((1280.0 - width) / 2.0, (800.0 - h) / 2.0 + y_offset).round()
	_panel.position = pos
	_panel.size = Vector2(width, h)
	_title.position = pos + Vector2(36, 22)
	_sub.position = pos + Vector2(38, 74)
	_sub.size = Vector2(width - 76, 28)
	_top = pos.y + 114.0
	_hl.position = Vector2(pos.x + 22, _top)
	_hl.size = Vector2(width - 44, ROW_H - 6)
	for i in entries.size():
		var l := WWUi.label(str(entries[i]), 26)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		WWUi.place(self, l, Vector2(pos.x + 46, _top + i * ROW_H), Vector2(width - 92, ROW_H - 6))
		_rows.append(l)
		var v := WWUi.label(str(values[i]), 24, WWUi.ACCENT)
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		WWUi.place(self, v, Vector2(pos.x + 46, _top + i * ROW_H), Vector2(width - 92, ROW_H - 6))
		_vals.append(v)
	_hints.position = Vector2(pos.x + 36, pos.y + h - 52)
	index = clampi(index, 0, maxi(0, entries.size() - 1))
	_update()


func set_value(i: int, v: String) -> void:
	values[i] = v
	_vals[i].text = v


func set_title(t: String) -> void:
	_title.text = t


func set_subtitle(t: String) -> void:
	_sub.text = t


func open(start := 0) -> void:
	if y_offset != 0.0:
		set_items(items, values)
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
	var d := _repeat.poll(delta)
	if d.y != 0:
		var n := clampi(index + d.y, 0, _rows.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("ww_menu_move", -4.0)
			_update()
	if d.x != 0 and str(values[index]) != "":
		StonehubSound.play("ww_menu_move", -4.0)
		toggled.emit(index, d.x)
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("ww_menu_accept", -3.0)
		if str(values[index]) != "":
			toggled.emit(index, 1)
		else:
			chosen.emit(index)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("ww_menu_back", -3.0)
		back.emit()


func _update() -> void:
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		_rows[i].add_theme_color_override("font_color", WWUi.TEXT if i == index else WWUi.DIM)
