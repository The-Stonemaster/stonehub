class_name GCShop
extends Control
## Shop: Katalog aller kaufbaren Teile. Gekaufte Teile landen im Lager der Garage.
## Steuerung: hoch/runter wählen, A kaufen, B zurück.

signal buy_requested(id: String)
signal closed

const ROW_H := 40.0
const LIST_X := 130.0
const LIST_Y := 170.0

var active := false
var index := 0
var items: Array[String] = []
var kristalle := 0
var lager := {}

var _rows: Array = []  ## [{name, size, price}]
var _hl: Panel
var _kristalle: Label
var _preview_holder: Control
var _preview: GCPartNode
var _d_name: Label
var _d_size: Label
var _d_desc: Label
var _d_effect: Label
var _d_owned: Label
var _d_price: Label
var _d_action: Label
var _repeat := GCUi.Repeat.new()
var _opened := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(GCUi.dim_rect())
	for id in GCParts.ORDER:
		if GCParts.info(id).get("buy", false):
			items.append(id)
	var p := GCUi.panel(GCUi.BG_SOLID)
	GCUi.place(self, p, Vector2(90, 60), Vector2(1100, 680))
	GCUi.place(self, GCUi.label("SHOP", 46, GCUi.TEXT), Vector2(130, 82))
	GCUi.place(self, GCUi.label("Teilekatalog – gekaufte Teile kommen ins Lager der Garage", 19, GCUi.DIM), Vector2(132, 136))
	_kristalle = GCUi.label("", 28, GCUi.GOLD)
	_kristalle.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	GCUi.place(self, _kristalle, Vector2(760, 90), Vector2(390, 40))

	_hl = GCUi.highlight()
	GCUi.place(self, _hl, Vector2(LIST_X - 12, LIST_Y), Vector2(520, ROW_H - 4))
	for i in items.size():
		var id := items[i]
		var y := LIST_Y + i * ROW_H
		var n := GCUi.label(GCParts.display_name(id), 21)
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		GCUi.place(self, n, Vector2(LIST_X, y), Vector2(280, ROW_H - 4))
		var s := GCUi.label(GCParts.size_text(id), 18, GCUi.DIM)
		s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		GCUi.place(self, s, Vector2(LIST_X + 290, y), Vector2(60, ROW_H - 4))
		var pr := GCUi.label("", 19, GCUi.GOLD)
		pr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		GCUi.place(self, pr, Vector2(LIST_X + 350, y), Vector2(150, ROW_H - 4))
		_rows.append({"name": n, "size": s, "price": pr})

	var dp := GCUi.panel(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.1))
	GCUi.place(self, dp, Vector2(670, 160), Vector2(490, 500))
	_preview_holder = Control.new()
	GCUi.place(self, _preview_holder, Vector2(915, 285))
	_d_name = GCUi.label("", 30)
	GCUi.place(self, _d_name, Vector2(700, 410))
	_d_size = GCUi.label("", 18, GCUi.DIM)
	GCUi.place(self, _d_size, Vector2(702, 450))
	_d_desc = GCUi.label("", 19)
	_d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GCUi.place(self, _d_desc, Vector2(702, 480), Vector2(430, 60))
	_d_effect = GCUi.label("", 19, GCUi.ACCENT)
	GCUi.place(self, _d_effect, Vector2(702, 548))
	_d_owned = GCUi.label("", 18, GCUi.DIM)
	GCUi.place(self, _d_owned, Vector2(702, 578))
	_d_price = GCUi.label("", 24, GCUi.GOLD)
	GCUi.place(self, _d_price, Vector2(702, 612))
	_d_action = GCUi.label("", 19)
	_d_action.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	GCUi.place(self, _d_action, Vector2(900, 616), Vector2(230, 30))

	GCUi.place(self, GCUi.hints([["A", "Kaufen"], ["B", "Zurück"]]), Vector2(130, 690))
	visible = false


func open(p_kristalle: int, p_lager: Dictionary) -> void:
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	refresh(p_kristalle, p_lager)


func refresh(p_kristalle: int, p_lager: Dictionary) -> void:
	kristalle = p_kristalle
	lager = p_lager
	_kristalle.text = "%s Kristalle" % GCUi.fmt(kristalle)
	for i in items.size():
		var price := int(GCParts.info(items[i])["price"])
		_rows[i]["price"].text = "%s Kr" % GCUi.fmt(price)
		_rows[i]["price"].add_theme_color_override("font_color", GCUi.GOLD if kristalle >= price else GCUi.BAD)
	_update()


func close() -> void:
	active = false
	visible = false


func selected() -> String:
	return items[index]


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d.y != 0:
		var n := clampi(index + d.y, 0, items.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("gc_menu_move", -4.0)
			_update()
	if Input.is_action_just_pressed("sh_accept"):
		buy_requested.emit(selected())
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("gc_menu_back", -3.0)
		closed.emit()


func _update() -> void:
	_hl.position.y = LIST_Y + index * ROW_H
	for i in _rows.size():
		_rows[i]["name"].add_theme_color_override("font_color", GCUi.TEXT if i == index else GCUi.DIM)
	var id := selected()
	var d := GCParts.info(id)
	if _preview:
		_preview.queue_free()
	_preview = GCPartNode.new()
	_preview.id = id
	var s := GCParts.size(id, 0)
	_preview.cell = minf(96.0, 210.0 / maxf(s.x, s.y))
	_preview_holder.add_child(_preview)
	_d_name.text = d["name"]
	_d_size.text = "Größe %s · drehbar" % GCParts.size_text(id)
	_d_desc.text = d["desc"]
	_d_effect.text = GCParts.effect_text(id)
	_d_owned.text = "Im Lager: %d" % int(lager.get(id, 0))
	var price := int(d["price"])
	_d_price.text = "%s Kristalle" % GCUi.fmt(price)
	if kristalle >= price:
		_d_action.text = "A  Kaufen"
		_d_action.add_theme_color_override("font_color", GCUi.GOOD)
	else:
		_d_action.text = "Zu wenig Kristalle"
		_d_action.add_theme_color_override("font_color", GCUi.BAD)
