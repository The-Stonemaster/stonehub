class_name TRSelect
extends Control
## Fahrzeugwahl vor der Fahrt: Liste links, Daten des gewählten LKW, die Kamera kreist dahinter um
## das Fahrzeug am Startplatz. Hoch/runter wechselt den LKW sofort, A fährt los, B → Hauptmenü.

signal changed(index: int)
signal chosen(index: int)
signal back

const X := 56.0
const Y := 56.0
const W := 500.0
const H := 688.0
const ROW_H := 60.0

var index := 0
var active := false
var trucks: Array[Dictionary] = []
var _rows: Array[Label] = []
var _tags: Array[Label] = []
var _hl: Panel
var _info: Label
var _stats: Array[Label] = []
var _repeat := TRUi.Repeat.new()
var _top := 0.0
var _opened := -1


func setup(list: Array[Dictionary]) -> void:
	trucks = list
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	TRUi.place(self, TRUi.panel(TRUi.BG, TRUi.LINE, 14), Vector2(X, Y), Vector2(W, H))
	TRUi.place(self, TRUi.label("TRACTIONEER", 46, TRUi.TEXT), Vector2(X + 34, Y + 24))
	var line := ColorRect.new()
	line.color = TRUi.ACCENT
	TRUi.place(self, line, Vector2(X + 36, Y + 88), Vector2(150, 3))
	TRUi.place(self, TRUi.label("Fahrzeug wählen", 22, TRUi.DIM), Vector2(X + 36, Y + 100))
	_top = Y + 148.0
	_hl = TRUi.highlight()
	TRUi.place(self, _hl, Vector2(X + 22, _top), Vector2(W - 44, ROW_H - 8))
	for i in trucks.size():
		var t: Dictionary = trucks[i]
		var l := TRUi.label(str(t["name"]).split(" ")[0], 30)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		TRUi.place(self, l, Vector2(X + 48, _top + i * ROW_H), Vector2(260, ROW_H - 8))
		_rows.append(l)
		var tag := TRUi.label(str(t["drive_label"]), 24, TRUi.DIM)
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		TRUi.place(self, tag, Vector2(X + W - 150, _top + i * ROW_H), Vector2(110, ROW_H - 8))
		_tags.append(tag)
	var info_y := _top + trucks.size() * ROW_H + 18.0
	_info = TRUi.label("", 19, TRUi.TEXT)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	TRUi.place(self, _info, Vector2(X + 38, info_y), Vector2(W - 76, 92))
	var keys := ["Antrieb", "Motor", "Gewicht", "Getriebe", "Federweg"]
	for k in keys.size():
		var y := info_y + 108.0 + k * 34.0
		TRUi.place(self, TRUi.label(str(keys[k]), 19, TRUi.DIM), Vector2(X + 38, y))
		var v := TRUi.label("", 19, TRUi.TEXT)
		TRUi.place(self, v, Vector2(X + 170, y), Vector2(W - 210, 30))
		_stats.append(v)
	TRUi.place(self, TRUi.hints([["A", "Losfahren"], ["B", "Hauptmenü"]]), Vector2(X + 36, Y + H - 54))
	visible = false


func open(start: int) -> void:
	index = clampi(start, 0, trucks.size() - 1)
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
	if d != 0:
		var n := clampi(index + d, 0, trucks.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("tr_menu_move", -4.0)
			_update()
			changed.emit(index)
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("tr_menu_accept", -3.0)
		chosen.emit(index)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("tr_menu_back", -3.0)
		back.emit()


func _update() -> void:
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		_rows[i].add_theme_color_override("font_color", TRUi.TEXT if i == index else TRUi.DIM)
	var t: Dictionary = trucks[index]
	_info.text = str(t["info"])
	var eng: Dictionary = t["engine"]
	var gears: Array = t["gears"]
	var axles: Array = t["axles"]
	_stats[0].text = "%s · Allrad zuschaltbar, Sperre" % t["drive_label"]
	_stats[1].text = str(eng["power_label"])
	_stats[2].text = "%s t · %d Achsen" % [String.num(float(t["mass"]) / 1000.0, 1).replace(".", ","), axles.size()]
	_stats[3].text = "Automatik, %d Gänge + Low" % gears.size()
	_stats[4].text = "%d cm, Einzelradaufhängung" % int(round((float(t["travel_up"]) + float(t["travel_down"])) * 100.0))
