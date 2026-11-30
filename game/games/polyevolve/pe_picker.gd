class_name PEPicker
extends Control
## Sandbox: jeden Panzer des Baums direkt wählen (8 × 6 Karten). Steuerkreuz/Stick, A = wählen, B = zurück.

signal picked(cls: String)
signal back

const COLS := 8
const CW := 132.0
const CH := 104.0

var active := false
var index := 0
var classes: Array[String] = []
var _cards: Array[Panel] = []
var _name: Label
var _opened := -1
var _origin := Vector2.ZERO
var _dir := Vector2i.ZERO
var _t := 0.0


func setup(color: Color) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(PEUi.dim_rect(0.62))
	classes = PETanks.tree_classes()
	var rows := int(ceil(classes.size() / float(COLS)))
	var w := COLS * CW + 48.0
	var h := rows * CH + 130.0
	var pos := ((Vector2(1280, 800) - Vector2(w, h)) * 0.5).round()
	PEUi.place(self, PEUi.panel(), pos, Vector2(w, h))
	PEUi.place(self, PEUi.label("Panzer wählen", 30), pos + Vector2(26, 12))
	_name = PEUi.label("", 22, StonehubStyle.ACCENT)
	PEUi.place(self, _name, pos + Vector2(300, 18))
	_origin = pos + Vector2(24, 62)
	for i in classes.size():
		var card := Panel.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		PEUi.place(self, card, _origin + Vector2((i % COLS) * CW, (i / COLS) * CH), Vector2(CW - 8, CH - 8))
		var ic := PETankIcon.new()
		ic.setup(classes[i], color, Vector2(CW - 8, CH - 8))
		ic.scale_r = 0.22
		card.add_child(ic)
		_cards.append(card)
	PEUi.place(self, PEUi.hints([["A", "Wählen"], ["B", "Zurück"]]), Vector2(pos.x + 26, pos.y + h - 50))
	visible = false


func open(current: String) -> void:
	index = maxi(0, classes.find(current))
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_dir = Vector2i.ZERO
	_refresh()


func close() -> void:
	active = false
	visible = false


func _refresh() -> void:
	for i in _cards.size():
		var sel := i == index
		_cards[i].add_theme_stylebox_override("panel", PEUi.box(Color(1, 1, 1, 0.16 if sel else 0.05),
			StonehubStyle.ACCENT if sel else Color(1, 1, 1, 0.12), 8, 3 if sel else 1))
	_name.text = PETanks.display_name(classes[index])


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var d := Vector2i.ZERO
	if Input.is_action_pressed("sh_left"):
		d.x -= 1
	if Input.is_action_pressed("sh_right"):
		d.x += 1
	if Input.is_action_pressed("sh_up"):
		d.y -= 1
	if Input.is_action_pressed("sh_down"):
		d.y += 1
	var step := Vector2i.ZERO
	if d != _dir:
		_dir = d
		_t = 0.3
		step = d
	elif d != Vector2i.ZERO:
		_t -= delta
		if _t <= 0.0:
			_t = 0.09
			step = d
	if step != Vector2i.ZERO:
		var col := index % COLS + step.x
		var row := index / COLS + step.y
		var n := row * COLS + col
		if col >= 0 and col < COLS and row >= 0 and n < classes.size():
			index = n
			StonehubSound.play("pe_menu_move", -3.0)
			_refresh()
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("pe_menu_accept", -2.0)
		picked.emit(classes[index])
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("pe_menu_back", -2.0)
		back.emit()
