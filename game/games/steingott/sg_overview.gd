class_name SGOverview
extends Control
## Übersicht aller Völker (Select): Art, Zeitalter, Städte, Bevölkerung, Heer, Gold, Kriege.
## Hoch/runter wählt, A springt zur größten Stadt des Volkes, B oder Select schließt.

signal jump(fac: int)
signal closed

const ROW_H := 44.0
const COLS: Array = [["Volk", 104], ["Art", 414], ["Zeitalter", 530], ["Städte", 744], ["Einwohner", 808],
	["Land · See · Luft", 916], ["Gold", 1064], ["Lage", 1138]]
const WIDTH: Array[float] = [302.0, 110.0, 206.0, 58.0, 100.0, 140.0, 68.0, 92.0]

var world: SGWorld
var active := false
var index := 0
var _order: Array[int] = []
var _rows: Array = []          ## je Zeile 8 Labels und ein Farbfeld
var _hl: Panel
var _detail: Label
var _opened := -1
var _refresh := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func setup() -> void:
	add_child(SGUi.dim_rect(0.6))
	SGUi.place(self, SGUi.panel(SGHud.GOLD), Vector2(40, 56), Vector2(1200, 660))
	SGUi.place(self, SGUi.label("Völker der Welt", 34), Vector2(70, 70))
	for c: Array in COLS:
		SGUi.place(self, SGUi.label(str(c[0]), 16, SGHud.GOLD), Vector2(float(c[1]), 124))
	_hl = StonehubStyle.make_highlight()
	add_child(_hl)
	for i in SGDefs.MAX_FACTIONS + 2:
		var row: Array = []
		for k in COLS.size():
			var l := SGUi.label("", 18)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.clip_text = true
			SGUi.place(self, l, Vector2(float(COLS[k][1]), 150 + i * ROW_H), Vector2(WIDTH[k], ROW_H - 6))
			row.append(l)
		var sw := ColorRect.new()
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		SGUi.place(self, sw, Vector2(72, 160 + i * ROW_H), Vector2(22, 22))
		row.append(sw)
		_rows.append(row)
	_detail = SGUi.label("", 16, SGUi.DIM)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SGUi.place(self, _detail, Vector2(70, 600), Vector2(1140, 72))
	SGUi.place(self, SGUi.hints([["A", "Hinfliegen"], ["B", "Schließen"]], 16), Vector2(70, 680))


func open(w: SGWorld) -> void:
	world = w
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_fill()
	index = clampi(index, 0, maxi(0, _order.size() - 1))
	_update_hl()


func close() -> void:
	active = false
	visible = false


func _fill() -> void:
	_order.clear()
	for f in world.factions:
		if f.alive:
			_order.append(f.id)
	for f in world.factions:
		if not f.alive and _order.size() < _rows.size():
			_order.append(f.id)
	for i in _rows.size():
		var row: Array = _rows[i]
		var show := i < _order.size()
		for item: Control in row:
			item.visible = show
		if not show:
			continue
		var f := world.factions[_order[i]]
		var foes := world.enemies_of(f.id)
		var texts: Array[String] = [f.name, SGDefs.KIND_SHORT[f.kind], "untergegangen", "–", "–", "–", "–", "–"]
		if f.alive:
			texts[2] = SGDefs.STAGE_NAMES[f.kind][f.stage]
			texts[3] = str(f.n_cities)
			texts[4] = SGUi.fmt(int(f.pop))
			texts[5] = "%d / %d / %d" % [world.total_units_of(f.id, SGDefs.D_LAND), world.total_units_of(f.id, SGDefs.D_SEA),
				world.total_units_of(f.id, SGDefs.D_AIR)]
			texts[6] = SGUi.fmt(int(f.gold))
			var state := "Frieden"
			if foes.size() == 1:
				state = "Krieg"
			elif foes.size() > 1:
				state = "%d Kriege" % foes.size()
			if f.bless_t > 0.0:
				state = "Segen"
			if f.curse_t > 0.0:
				state = "Seuche"
			texts[7] = state
		for k in COLS.size():
			var l: Label = row[k]
			l.text = texts[k]
			var col := SGUi.TEXT if f.alive else SGUi.DIM
			if k == 7 and f.alive and (not foes.is_empty() or f.curse_t > 0.0):
				col = SGHud.BAD
			elif k == 7 and f.bless_t > 0.0:
				col = SGHud.GOLD
			l.add_theme_color_override("font_color", col)
		(row[COLS.size()] as ColorRect).color = f.color if f.alive else f.color.darkened(0.6)
	_detail_text()


func _detail_text() -> void:
	if _order.is_empty():
		_detail.text = "Noch keine Völker. Mit dem Werkzeug „Volk setzen“ ein Volk in die Welt setzen."
		return
	var f := world.factions[_order[clampi(index, 0, _order.size() - 1)]]
	var t := "%s – %s " % [SGDefs.KIND_NAMES[f.kind], SGDefs.KIND_DESC[f.kind]]
	if f.alive:
		t += "Siege %d, Verluste %d, eroberte Städte %d." % [f.kills, f.losses, f.captured]
		var foes := world.war_names(f)
		if foes != "":
			t += " Krieg mit: " + foes + "."
	_detail.text = t


func _update_hl() -> void:
	_hl.visible = not _order.is_empty()
	_hl.position = Vector2(58, 150 + index * ROW_H)
	_hl.size = Vector2(1164, ROW_H - 6)
	_detail_text()


func _process(delta: float) -> void:
	if not active:
		return
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.5
		_fill()
	if Engine.get_process_frames() == _opened:
		return
	if Input.is_action_just_pressed("sh_up") and index > 0:
		index -= 1
		StonehubSound.play("sg_menu_move", -3.0)
		_update_hl()
	elif Input.is_action_just_pressed("sh_down") and index < _order.size() - 1:
		index += 1
		StonehubSound.play("sg_menu_move", -3.0)
		_update_hl()
	if Input.is_action_just_pressed("sh_accept") and not _order.is_empty():
		StonehubSound.play("sg_menu_accept", -2.0)
		jump.emit(_order[index])
	elif Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sg_overview"):
		StonehubSound.play("sg_menu_back", -2.0)
		closed.emit()
