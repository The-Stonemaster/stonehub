class_name GCMenu
extends Control
## Kleine Auswahlliste über dem Spiel (Pause, Rückfragen). A = Auswählen, B = Zurück.

signal chosen(index: int)
signal back

const ROW_H := 54.0
const W := 560.0

var index := 0
var active := false
var _rows: Array[Label] = []
var _text: Label
var _hl: Panel
var _repeat := GCUi.Repeat.new()
var _top := 0.0
var _opened := -1


func setup(title: String, text: String, items: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(GCUi.dim_rect())
	var text_h := 0.0 if text == "" else 70.0
	var h := 120.0 + text_h + items.size() * ROW_H + 70.0
	var p := GCUi.panel()
	GCUi.place(self, p, Vector2((1280 - W) / 2.0, (800 - h) / 2.0).round(), Vector2(W, h))
	var t := GCUi.label(title, 40, GCUi.TEXT)
	GCUi.place(self, t, p.position + Vector2(36, 26))
	if text != "":
		_text = GCUi.label(text, 20, GCUi.DIM)
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		GCUi.place(self, _text, p.position + Vector2(38, 90), Vector2(W - 76, text_h))
	_top = p.position.y + 100.0 + text_h
	_hl = GCUi.highlight()
	GCUi.place(self, _hl, Vector2(p.position.x + 24, _top), Vector2(W - 48, ROW_H - 6))
	for i in items.size():
		var l := GCUi.label(str(items[i]), 26)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		GCUi.place(self, l, Vector2(p.position.x + 48, _top + i * ROW_H), Vector2(W - 96, ROW_H - 6))
		_rows.append(l)
	var hints := GCUi.hints([["A", "Auswählen"], ["B", "Zurück"]])
	GCUi.place(self, hints, Vector2(p.position.x + 36, p.position.y + h - 52))
	visible = false


func set_text(t: String) -> void:
	if _text:
		_text.text = t


func open(start := 0) -> void:
	index = start
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_update()


func close() -> void:
	active = false
	visible = false


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d.y != 0:
		var n := clampi(index + d.y, 0, _rows.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("gc_menu_move", -4.0)
			_update()
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("gc_menu_accept", -3.0)
		chosen.emit(index)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("gc_menu_back", -3.0)
		back.emit()


func _update() -> void:
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		_rows[i].add_theme_color_override("font_color", GCUi.TEXT if i == index else GCUi.DIM)
