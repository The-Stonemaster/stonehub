class_name GGMenu
extends Control
## Auswahlliste im Stil von Goldgestein (Titel mit Warnstreifen-Band, schräger Auswahlbalken, Hinweis zum
## markierten Eintrag). A = Auswählen, B = Zurück. Läuft auch bei angehaltenem Spiel.
## Einträge: Texte oder {"text", "info", "disabled", "right"}. Gesperrte Einträge lassen sich nicht wählen;
## "right" steht rechtsbündig in der Zeile (Preis, Zustand).

signal chosen(index: int)
signal back
signal moved(index: int)

const ROW_H := 50.0

var index := 0
var active := false
var entries: Array = []
var allow_back := true
var _rows: Array[Label] = []
var _rights: Array[Label] = []
var _title := ""
var _back_hint := ""
var _where := ""
var _hl: Panel
var _info: Label
var _sub: Label
var _repeat := GGUi.Repeat.new()
var _top := 0.0
var _left := 0.0
var _w := 0.0
var _opened := -1


## where: "mitte" (über dem Spiel, abgedunkelt), "links" (Titelbild, Steinbruch im Hintergrund sichtbar) oder
## "rechts"
func setup(title: String, subtitle: String, p_entries: Array, back_hint := "Zurück", where := "mitte", width := 560.0) -> void:
	for c in get_children():
		c.queue_free()
	_rows.clear()
	_rights.clear()
	entries = p_entries
	_title = title
	_back_hint = back_hint
	_where = where
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_w = width
	var h := 150.0 + entries.size() * ROW_H + 96.0
	var pos := Vector2((1280.0 - _w) / 2.0, (800.0 - h) / 2.0).round()
	if where == "mitte":
		add_child(GGUi.dim_rect(0.5))
	elif where == "rechts":
		pos = Vector2(1280.0 - _w - 36.0, maxf(110.0, 800.0 - h - 36.0))
	else:
		pos = Vector2(70, maxf(250.0, 800.0 - h - 40.0))
	_left = pos.x
	var bg := GGUi.panel()
	GGUi.place(self, bg, pos, Vector2(_w, h))
	var band := _Stripes.new()
	GGUi.place(self, band, pos + Vector2(14, 12), Vector2(_w - 28, 12))
	GGUi.place(self, GGUi.label(title, 36, GGUi.TEXT, 6), pos + Vector2(30, 30))
	_sub = GGUi.label(subtitle, 18, GGUi.DIM)
	GGUi.place(self, _sub, pos + Vector2(32, 80), Vector2(_w - 64, 26))
	_top = pos.y + 118.0
	_hl = GGUi.highlight()
	GGUi.place(self, _hl, Vector2(pos.x + 20, _top), Vector2(_w - 40, ROW_H - 6))
	for i in entries.size():
		var l := GGUi.label(entry_text(i), 25, GGUi.TEXT, 3)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		GGUi.place(self, l, Vector2(pos.x + 44, _top + i * ROW_H), Vector2(_w - 88, ROW_H - 6))
		_rows.append(l)
		var r := GGUi.label(entry_right(i), 21, GGUi.DIM, 3)
		r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		GGUi.place(self, r, Vector2(pos.x + 44, _top + i * ROW_H), Vector2(_w - 88, ROW_H - 6))
		_rights.append(r)
	_info = GGUi.label("", 17, GGUi.DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GGUi.place(self, _info, Vector2(pos.x + 32, _top + entries.size() * ROW_H + 4), Vector2(_w - 64, 44))
	var hint_items := [["A", "Auswählen"]]
	if back_hint != "":
		hint_items.append(["B", back_hint])
	allow_back = back_hint != ""
	GGUi.place(self, GGUi.hints(hint_items), Vector2(pos.x + 30, pos.y + h - 46))
	visible = false


func entry_text(i: int) -> String:
	var e = entries[i]
	return str(e["text"]) if e is Dictionary else str(e)


func entry_right(i: int) -> String:
	var e = entries[i]
	return str(e.get("right", "")) if e is Dictionary else ""


## Einträge neu setzen (gleicher Titel, Auswahl bleibt) – für Listen, deren Texte sich ändern.
func refresh(p_entries: Array, subtitle := "") -> void:
	var keep := index
	var was_active := active
	setup(_title, subtitle if subtitle != "" else _sub.text, p_entries, _back_hint, _where, _w)
	if was_active:
		open(keep)


func is_disabled(i: int) -> bool:
	var e = entries[i]
	return e is Dictionary and bool(e.get("disabled", false))


func set_subtitle(t: String) -> void:
	_sub.text = t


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
	if not active or just_opened() or _rows.is_empty():
		return
	var d := _repeat.poll(delta)
	if d != 0:
		var n := clampi(index + d, 0, _rows.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("gg_menu_move", -4.0)
			_update()
			moved.emit(index)
	if Input.is_action_just_pressed("sh_accept"):
		if is_disabled(index):
			StonehubSound.play("gg_menu_back", -6.0)
		else:
			StonehubSound.play("gg_menu_ok", -3.0)
			chosen.emit(index)
	elif allow_back and Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("gg_menu_back", -3.0)
		back.emit()


func _update() -> void:
	if _rows.is_empty():
		return
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		var c := GGUi.TEXT if i == index else GGUi.DIM
		if is_disabled(i):
			c = Color(GGUi.DIM, 0.45)
		_rows[i].add_theme_color_override("font_color", c)
		_rights[i].add_theme_color_override("font_color", GGUi.ACCENT if i == index and not is_disabled(i) else c)
	var e = entries[index]
	_info.text = str(e.get("info", "")) if e is Dictionary else ""


## Schmales Warnstreifen-Band als Zierleiste.
class _Stripes extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		GGUi.draw_stripes(self, Rect2(Vector2.ZERO, size), 10.0)
