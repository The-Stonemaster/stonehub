class_name SSMenu
extends Control
## Auswahlliste über dem Spiel (Pause). A = Auswählen, B = Zurück. Läuft auch bei angehaltenem Spiel.

signal chosen(index: int)
signal back

const ROW_H := 52.0
const W := 540.0

var index := 0
var active := false
var items: Array = []
var _rows: Array[Label] = []
var _hl: Panel
var _sub: Label
var _repeat := SSUi.Repeat.new()
var _top := 0.0
var _opened := -1


func setup(title: String, subtitle: String, entries: Array, back_hint := "Zurück") -> void:
	items = entries.duplicate()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(SSUi.dim_rect(0.5))
	var h := 128.0 + entries.size() * ROW_H + 72.0
	var pos := Vector2((1280.0 - W) / 2.0, (800.0 - h) / 2.0).round()
	SSUi.place(self, SSUi.panel(), pos, Vector2(W, h))
	SSUi.place(self, SSUi.label(title, 40), pos + Vector2(36, 22))
	_sub = SSUi.label(subtitle, 19, SSUi.DIM)
	SSUi.place(self, _sub, pos + Vector2(38, 74), Vector2(W - 76, 28))
	_top = pos.y + 114.0
	_hl = SSUi.highlight()
	SSUi.place(self, _hl, Vector2(pos.x + 22, _top), Vector2(W - 44, ROW_H - 6))
	for i in entries.size():
		var l := SSUi.label(str(entries[i]), 26)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		SSUi.place(self, l, Vector2(pos.x + 46, _top + i * ROW_H), Vector2(W - 92, ROW_H - 6))
		_rows.append(l)
	SSUi.place(self, SSUi.hints([["A", "Auswählen"], ["B", back_hint]]), Vector2(pos.x + 36, pos.y + h - 52))
	visible = false


func set_subtitle(t: String) -> void:
	_sub.text = t


func set_item(i: int, t: String) -> void:
	items[i] = t
	_rows[i].text = t


func open(start := 0) -> void:
	index = clampi(start, 0, _rows.size() - 1)
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_update()


func close() -> void:
	active = false
	visible = false


## Gerade erst geöffnet (im selben Bild) – dann keine Eingaben auswerten.
func just_opened() -> bool:
	return Engine.get_process_frames() == _opened


func _process(delta: float) -> void:
	if not active or just_opened():
		return
	var d := _repeat.poll(delta)
	if d != 0:
		var n := clampi(index + d, 0, _rows.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("ss_menu_move", -4.0)
			_update()
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("ss_menu_accept", -3.0)
		chosen.emit(index)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("ss_menu_back", -3.0)
		back.emit()


func _update() -> void:
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		_rows[i].add_theme_color_override("font_color", SSUi.TEXT if i == index else SSUi.DIM)
