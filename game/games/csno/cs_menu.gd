class_name CSMenu
extends Control
## Auswahlliste (Pause, Startbildschirm, Matchende). A = Auswählen, B = Zurück.
## Läuft auch bei angehaltenem Spiel. Optional mit Einstellungszeilen (links/rechts ändert Werte).

signal chosen(index: int)
signal back
signal changed(index: int, value: int)

const ROW_H := 52.0

var index := 0
var active := false
var items: Array = []
var values := {}                   ## Zeile → [Werte (Texte), aktueller Index]
var w := 560.0
var _rows: Array[Label] = []
var _vals := {}
var _hl: Panel
var _sub: Label
var _title: Label
var _repeat := CSUi.Repeat.new()
var _hrepeat := CSUi.Repeat.new("sh_left", "sh_right")
var _top := 0.0
var _opened := -1
var _x := 0.0
var _dim: ColorRect


func setup(title: String, subtitle: String, entries: Array, back_hint := "Zurück", width := 560.0,
		pos := Vector2(-1, -1), dim := true) -> void:
	items = entries
	w = width
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if dim:
		_dim = CSUi.dim_rect(0.5)
		add_child(_dim)
	var h := 128.0 + entries.size() * ROW_H + 72.0
	var p := pos
	if p.x < 0.0:
		p = Vector2((1280.0 - w) / 2.0, (800.0 - h) / 2.0).round()
	_x = p.x
	CSUi.place(self, CSUi.panel(), p, Vector2(w, h))
	_title = CSUi.label(title, 40)
	CSUi.place(self, _title, p + Vector2(36, 22))
	_sub = CSUi.label(subtitle, 19, CSUi.DIM)
	CSUi.place(self, _sub, p + Vector2(38, 74), Vector2(w - 76, 28))
	_top = p.y + 114.0
	_hl = StonehubStyle.make_highlight()
	CSUi.place(self, _hl, Vector2(p.x + 22, _top), Vector2(w - 44, ROW_H - 6))
	for i in entries.size():
		var l := CSUi.label(str(entries[i]), 26)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		CSUi.place(self, l, Vector2(p.x + 46, _top + i * ROW_H), Vector2(w - 92, ROW_H - 6))
		_rows.append(l)
	CSUi.place(self, CSUi.hints([["A", "Auswählen"], ["B", back_hint]]), Vector2(p.x + 36, p.y + h - 52))
	visible = false


## Einstellungszeile: Wert rechts, links/rechts ändert ihn.
func set_values(row: int, options: Array, current: int) -> void:
	values[row] = [options, clampi(current, 0, options.size() - 1)]
	if not _vals.has(row):
		var v := CSUi.label("", 26)
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		CSUi.place(self, v, Vector2(_x + w - 300, _top + row * ROW_H), Vector2(254, ROW_H - 6))
		_vals[row] = v
	_update()


func value(row: int) -> int:
	return values[row][1] if values.has(row) else 0


func set_title(t: String) -> void:
	_title.text = t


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
	_hrepeat.reset()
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
	if d != 0:
		var n := clampi(index + d, 0, _rows.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("cs_menu_move", -4.0)
			_update()
	var hd := _hrepeat.poll(delta)
	if hd != 0 and values.has(index):
		change_value(index, hd)
	if Input.is_action_just_pressed("sh_accept"):
		if values.has(index):
			change_value(index, 1, true)
		else:
			StonehubSound.play("cs_menu_accept", -3.0)
			chosen.emit(index)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("cs_menu_back", -3.0)
		back.emit()


## Wert einer Zeile ändern (wrap: am Ende wieder vorne anfangen, z. B. mit A).
func change_value(row: int, dir: int, wrap := false) -> void:
	var opts: Array = values[row][0]
	var cur: int = values[row][1]
	var n := cur + dir
	if wrap:
		n = posmod(n, opts.size())
	else:
		n = clampi(n, 0, opts.size() - 1)
	if n == cur:
		return
	values[row][1] = n
	StonehubSound.play("cs_menu_move", -4.0)
	_update()
	changed.emit(row, n)


func _update() -> void:
	_hl.position.y = _top + index * ROW_H
	for i in _rows.size():
		_rows[i].add_theme_color_override("font_color", CSUi.TEXT if i == index else CSUi.DIM)
	for row in _vals:
		var opts: Array = values[row][0]
		var cur: int = values[row][1]
		var l: Label = _vals[row]
		var left := "‹ " if cur > 0 else "  "
		var right := " ›" if cur < opts.size() - 1 else "  "
		l.text = left + str(opts[cur]) + right
		l.add_theme_color_override("font_color", CSUi.ACCENT if row == index else CSUi.TEXT)
