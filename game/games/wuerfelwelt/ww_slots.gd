class_name WWSlots
extends Control
## Liste der drei Welten (Neue Welt, Laden). A = Welt wählen, X = Welt löschen, B = Zurück.

signal chosen(slot: int)
signal delete_requested(slot: int)
signal back

const ROW_H := 108.0
const W := 760.0

var index := 0
var active := false
var infos: Array = []
var current_slot := 0
var _title: Label
var _sub: Label
var _hl: Panel
var _rows: Array = []
var _hints: Control
var _panel: Panel
var _top := 0.0
var _repeat := WWUi.Repeat.new()
var _opened := -1


func setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(WWUi.dim_rect(0.5))
	var h := 150.0 + WWSave.SLOTS * ROW_H + 74.0
	_panel = WWUi.panel()
	var pos := Vector2((1280 - W) / 2.0, (800 - h) / 2.0).round()
	WWUi.place(self, _panel, pos, Vector2(W, h))
	_title = WWUi.label("", 40)
	WWUi.place(self, _title, pos + Vector2(36, 24))
	_sub = WWUi.label("", 20, WWUi.DIM)
	WWUi.place(self, _sub, pos + Vector2(38, 82), Vector2(W - 76, 30))
	_top = pos.y + 128.0
	_hl = StonehubStyle.make_highlight()
	WWUi.place(self, _hl, Vector2(pos.x + 24, _top), Vector2(W - 48, ROW_H - 8))
	for i in WWSave.SLOTS:
		var y := _top + i * ROW_H
		var row := {}
		row["slot"] = WWUi.label("Welt %d" % (i + 1), 19, WWUi.DIM)
		WWUi.place(self, row["slot"], Vector2(pos.x + 48, y + 10))
		row["tag"] = WWUi.label("", 18, WWUi.ACCENT)
		row["tag"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		WWUi.place(self, row["tag"], Vector2(pos.x + W - 300, y + 10), Vector2(250, 26))
		row["name"] = WWUi.label("", 30)
		WWUi.place(self, row["name"], Vector2(pos.x + 48, y + 32))
		row["detail"] = WWUi.label("", 18, WWUi.DIM)
		WWUi.place(self, row["detail"], Vector2(pos.x + 48, y + 70))
		_rows.append(row)
	visible = false


## mode: "load" | "new"
func open(mode: String, p_infos: Array, p_current := 0) -> void:
	infos = p_infos
	current_slot = p_current
	if mode == "load":
		_title.text = "Welt laden"
		_sub.text = "Welt wählen"
		_set_hints("Spielen")
		index = maxi(0, WWSave.latest_slot() - 1)
	else:
		_title.text = "Neue Welt"
		_sub.text = "Platz für die neue Welt wählen – eine belegte Welt wird ersetzt"
		_set_hints("Hier anlegen")
		index = 0
		for i in infos.size():
			if infos[i]["state"] == "leer":
				index = i
				break
	_fill()
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_update()


func refresh(p_infos: Array) -> void:
	infos = p_infos
	_fill()
	_update()


func resume() -> void:
	active = true
	_opened = Engine.get_process_frames()
	_repeat.reset()


func close() -> void:
	active = false
	visible = false


func selected_info() -> Dictionary:
	return infos[index] if index < infos.size() else {}


func _set_hints(accept: String) -> void:
	if _hints:
		_hints.queue_free()
	_hints = WWUi.hints([["A", accept], ["X", "Löschen"], ["B", "Zurück"]])
	WWUi.place(self, _hints, _panel.position + Vector2(36, _panel.size.y - 56))


static func mode_name(m: String) -> String:
	return "Kreativ" if m == "kreativ" else "Überleben"


func _fill() -> void:
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var info: Dictionary = infos[i] if i < infos.size() else {"state": "leer"}
		match info["state"]:
			"ok":
				row["name"].text = info["name"]
				var ver := str(info["spielversion"])
				row["detail"].text = "%s  ·  Tag %d%s" % [mode_name(info["modus"]), int(info["tag"]),
					"" if ver == "" else "  ·  gespeichert mit Stonehub " + ver]
			"kaputt":
				row["name"].text = "Unlesbar"
				row["detail"].text = "Kann ersetzt oder gelöscht werden"
			_:
				row["name"].text = "Leer"
				row["detail"].text = ""
		row["tag"].text = "zuletzt gespielt" if i + 1 == WWSave.latest_slot() and info["state"] == "ok" else ""


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d.y != 0:
		var n := clampi(index + d.y, 0, _rows.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("ww_menu_move", -4.0)
			_update()
	if Input.is_action_just_pressed("sh_accept"):
		chosen.emit(index + 1)
	elif Input.is_action_just_pressed("ww_ui_half"):
		delete_requested.emit(index + 1)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("ww_menu_back", -3.0)
		back.emit()


func _update() -> void:
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		var info: Dictionary = infos[i] if i < infos.size() else {"state": "leer"}
		var sel := i == index
		var col := WWUi.TEXT if sel else WWUi.DIM
		if info["state"] == "kaputt":
			col = WWUi.BAD
		elif info["state"] == "leer":
			col = WWUi.DIM if sel else Color(WWUi.DIM, 0.6)
		_rows[i]["name"].add_theme_color_override("font_color", col)
		_rows[i]["slot"].add_theme_color_override("font_color", WWUi.ACCENT if sel else WWUi.DIM)
