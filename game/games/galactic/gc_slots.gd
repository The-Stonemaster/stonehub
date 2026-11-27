class_name GCSlots
extends Control
## Liste der drei Speicherslots (Speichern, Laden, Neues Spiel).
## A = Slot wählen, X = Slot löschen, B = Zurück.

signal chosen(slot: int)
signal delete_requested(slot: int)
signal back

const ROW_H := 108.0
const W := 760.0

var index := 0
var active := false
var infos: Array = []          ## GCSave.slot_info je Slot
var current_slot := 0          ## wird als „aktuell“ markiert
var _title: Label
var _sub: Label
var _hl: Panel
var _rows: Array = []          ## [{slot, name, detail, tag}]
var _hints: Control
var _panel: Panel
var _top := 0.0
var _repeat := GCUi.Repeat.new()
var _opened := -1


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(GCUi.dim_rect())
	var h := 150.0 + GCSave.SLOTS * ROW_H + 74.0
	_panel = GCUi.panel(GCUi.BG_SOLID)
	var pos := Vector2((1280 - W) / 2.0, (800 - h) / 2.0).round()
	GCUi.place(self, _panel, pos, Vector2(W, h))
	_title = GCUi.label("", 40, GCUi.TEXT)
	GCUi.place(self, _title, pos + Vector2(36, 24))
	_sub = GCUi.label("", 20, GCUi.DIM)
	GCUi.place(self, _sub, pos + Vector2(38, 82), Vector2(W - 76, 30))
	_top = pos.y + 128.0
	_hl = GCUi.highlight()
	GCUi.place(self, _hl, Vector2(pos.x + 24, _top), Vector2(W - 48, ROW_H - 8))
	for i in GCSave.SLOTS:
		var y := _top + i * ROW_H
		var row := {}
		row["slot"] = GCUi.label("Slot %d" % (i + 1), 19, GCUi.DIM)
		GCUi.place(self, row["slot"], Vector2(pos.x + 48, y + 10))
		row["tag"] = GCUi.label("", 18, GCUi.ACCENT)
		row["tag"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		GCUi.place(self, row["tag"], Vector2(pos.x + W - 260, y + 10), Vector2(210, 26))
		row["name"] = GCUi.label("", 30)
		GCUi.place(self, row["name"], Vector2(pos.x + 48, y + 32))
		row["detail"] = GCUi.label("", 18, GCUi.DIM)
		GCUi.place(self, row["detail"], Vector2(pos.x + 48, y + 70))
		_rows.append(row)
	visible = false


## mode: "save" | "load" | "new"
func open(mode: String, p_infos: Array, p_current := 0, start := -1) -> void:
	infos = p_infos
	current_slot = p_current
	match mode:
		"save":
			_title.text = "Speichern"
			_sub.text = "Slot wählen – ein belegter Slot wird überschrieben"
			_set_hints("Speichern")
		"load":
			_title.text = "Laden"
			_sub.text = "Spielstand wählen"
			_set_hints("Laden")
		_:
			_title.text = "Neues Spiel"
			_sub.text = "Slot für den neuen Spielstand wählen"
			_set_hints("Hier starten")
	if start < 0:
		start = maxi(0, current_slot - 1)
		if mode == "load" and current_slot == 0:
			start = maxi(0, GCSave.latest_slot() - 1)
		elif mode == "new":
			start = _first_empty()
	index = clampi(start, 0, GCSave.SLOTS - 1)
	_fill()
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_update()


## Nach Löschen/Speichern neu befüllen, Auswahl bleibt.
func refresh(p_infos: Array, p_current := -1) -> void:
	infos = p_infos
	if p_current >= 0:
		current_slot = p_current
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


func _first_empty() -> int:
	for i in infos.size():
		if infos[i]["state"] == "leer":
			return i
	return 0


func _set_hints(accept: String) -> void:
	if _hints:
		_hints.queue_free()
	_hints = GCUi.hints([["A", accept], ["X", "Löschen"], ["B", "Zurück"]])
	GCUi.place(self, _hints, _panel.position + Vector2(36, _panel.size.y - 56))


func _fill() -> void:
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var info: Dictionary = infos[i] if i < infos.size() else {"state": "leer"}
		match info["state"]:
			"ok":
				row["name"].text = info["name"]
				var ver := str(info["spielversion"])
				row["detail"].text = "%s Kristalle%s" % [GCUi.fmt(int(info["kristalle"])),
					"" if ver == "" else "  ·  gespeichert mit Stonehub " + ver]
			"kaputt":
				row["name"].text = "Unlesbar"
				row["detail"].text = "Kann überschrieben oder gelöscht werden"
			_:
				row["name"].text = "Leer"
				row["detail"].text = ""
		row["tag"].text = "aktueller Spielstand" if i + 1 == current_slot and info["state"] == "ok" else ""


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
		chosen.emit(index + 1)
	elif Input.is_action_just_pressed("gc_store"):
		delete_requested.emit(index + 1)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("gc_menu_back", -3.0)
		back.emit()


func _update() -> void:
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		var info: Dictionary = infos[i] if i < infos.size() else {"state": "leer"}
		var sel := i == index
		var col := GCUi.TEXT if sel else GCUi.DIM
		if info["state"] == "kaputt":
			col = GCUi.BAD
		elif info["state"] == "leer":
			col = GCUi.DIM if sel else Color(GCUi.DIM, 0.6)
		_rows[i]["name"].add_theme_color_override("font_color", col)
		_rows[i]["slot"].add_theme_color_override("font_color", GCUi.ACCENT if sel else GCUi.DIM)
