class_name SLMenu
extends Control
## Auswahlliste von Schlidderstein (Titel mit Reifenspur-Band, schräger Auswahlbalken, Hinweis zum markierten
## Eintrag). A = Auswählen, B = Zurück. Läuft auch bei angehaltenem Spiel.
## Einträge: Texte oder {"id", "text", "info", "disabled", "value"}. Gesperrte Einträge lassen sich nicht wählen,
## Einträge mit „value“ stellt man auch mit links/rechts um (Signal adjusted).

signal chosen(index: int)
signal back
signal moved(index: int)
signal adjusted(index: int, dir: int)

const ROW_H := 47.0

var index := 0
var active := false
var entries: Array = []
var allow_back := true
var _rows: Array[Label] = []
var _hl: Panel
var _info: Label
var _sub: Label
var _values: Array[Label] = []
var _repeat := SLUi.Repeat.new()
var _side := SLUi.Repeat.new("sh_left", "sh_right")
var _top := 0.0
var _left := 0.0
var _w := 0.0
var _opened := -1


## where: "mitte" (über dem Spiel, abgedunkelt), "links" (Titelbild, Strecke im Hintergrund sichtbar) oder
## "rechts" (neben der Ergebnisliste)
func setup(title: String, subtitle: String, p_entries: Array, back_hint := "Zurück", where := "mitte", width := 560.0) -> void:
	for c in get_children():
		c.queue_free()
	_rows.clear()
	_values.clear()
	entries = p_entries
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_w = width
	var h := 150.0 + entries.size() * ROW_H + 96.0
	var pos := Vector2((1280.0 - _w) / 2.0, (800.0 - h) / 2.0).round()
	if where == "mitte":
		add_child(SLUi.dim_rect(0.5))
	elif where == "rechts":
		pos = Vector2(1280.0 - _w - 36.0, maxf(110.0, 800.0 - h - 36.0))
	else:
		pos = Vector2(70, maxf(250.0, 800.0 - h - 40.0))
	_left = pos.x
	var bg := SLUi.panel()
	SLUi.place(self, bg, pos, Vector2(_w, h))
	var band := _Tread.new()
	SLUi.place(self, band, pos + Vector2(14, 12), Vector2(_w - 28, 12))
	SLUi.place(self, SLUi.label(title, 36, SLUi.TEXT, 6), pos + Vector2(30, 30))
	_sub = SLUi.label(subtitle, 18, SLUi.DIM)
	SLUi.place(self, _sub, pos + Vector2(32, 80), Vector2(_w - 64, 26))
	_top = pos.y + 118.0
	_hl = SLUi.highlight()
	SLUi.place(self, _hl, Vector2(pos.x + 20, _top), Vector2(_w - 40, ROW_H - 6))
	for i in entries.size():
		var l := SLUi.label(entry_text(i), 25, SLUi.TEXT, 3)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		SLUi.place(self, l, Vector2(pos.x + 44, _top + i * ROW_H), Vector2(_w - 88, ROW_H - 6))
		_rows.append(l)
		var v := SLUi.label("", 22, SLUi.ACCENT, 3)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		SLUi.place(self, v, Vector2(pos.x + 44, _top + i * ROW_H), Vector2(_w - 88, ROW_H - 6))
		_values.append(v)
	_info = SLUi.label("", 17, SLUi.DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SLUi.place(self, _info, Vector2(pos.x + 32, _top + entries.size() * ROW_H + 4), Vector2(_w - 64, 44))
	var hint_items := [["A", "Auswählen"]]
	if back_hint != "":
		hint_items.append(["B", back_hint])
	allow_back = back_hint != ""
	SLUi.place(self, SLUi.hints(hint_items), Vector2(pos.x + 30, pos.y + h - 46))
	visible = false


func entry_text(i: int) -> String:
	var e = entries[i]
	return str(e["text"]) if e is Dictionary else str(e)


func is_disabled(i: int) -> bool:
	var e = entries[i]
	return e is Dictionary and bool(e.get("disabled", false))


func entry_id(i: int) -> String:
	var e = entries[i]
	return str(e.get("id", "")) if e is Dictionary else ""


func _has_value(i: int) -> bool:
	var e = entries[i]
	return e is Dictionary and e.has("value")


## Wert eines Eintrags ändern (Text rechts in der Zeile).
func set_value(i: int, text: String) -> void:
	entries[i]["value"] = text
	_values[i].text = "<  %s  >" % text


func set_subtitle(t: String) -> void:
	_sub.text = t


func open(start := 0) -> void:
	index = clampi(start, 0, maxi(0, _rows.size() - 1))
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_side.reset()
	_update()


func close() -> void:
	active = false
	visible = false


func just_opened() -> bool:
	return Engine.get_process_frames() == _opened


func _process(delta: float) -> void:
	if not active or just_opened() or _rows.is_empty():
		return
	var d := _repeat.poll(delta)
	if d != 0:
		var n := clampi(index + d, 0, _rows.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("sl_menu_move", -4.0)
			_update()
			moved.emit(index)
	var sd := _side.poll(delta)
	if sd != 0 and _has_value(index):
		StonehubSound.play("sl_menu_move", -4.0)
		adjusted.emit(index, sd)
		return
	if Input.is_action_just_pressed("sh_accept"):
		if _has_value(index):
			StonehubSound.play("sl_menu_ok", -3.0)
			adjusted.emit(index, 1)
		elif is_disabled(index):
			StonehubSound.play("sl_menu_back", -6.0)
		else:
			StonehubSound.play("sl_menu_ok", -3.0)
			chosen.emit(index)
	elif allow_back and Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("sl_menu_back", -3.0)
		back.emit()


func _update() -> void:
	if _rows.is_empty():
		return
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		var c := SLUi.TEXT if i == index else SLUi.DIM
		if is_disabled(i):
			c = Color(SLUi.DIM, 0.45)
		_rows[i].add_theme_color_override("font_color", c)
		_values[i].text = "<  %s  >" % entries[i]["value"] if _has_value(i) else ""
	var e = entries[index]
	_info.text = str(e.get("info", "")) if e is Dictionary else ""


## Schmales Reifenspur-Band als Zierleiste.
class _Tread extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		SLUi.draw_tread(self, Rect2(Vector2.ZERO, size), Color(SLUi.ACCENT, 0.7))
