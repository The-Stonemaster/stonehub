class_name SKSelect
extends Control
## Auswahl von Fahrer und Kart. Links die Karten (Fahrer 4×2 bzw. drei Karts), rechts die Drehscheibe mit
## dem gewählten Fahrer im Kart, darunter Name, Herkunft, Gewichtsklasse und die Fahrwerte.
## A = Auswählen (der Fahrer jubelt), B = Zurück.

signal chosen(id: String)
signal back

var mode := "fahrer"              ## "fahrer" oder "kart"
var active := false
var char_id := "magier"
var kart_id := "renner"
var index := 0
var showroom: SKShowroom
var _title: Label
var _sub: Label
var _cards: Array[Panel] = []
var _card_hl: Panel
var _cards_root: Control
var _name: Label
var _from: Label
var _desc: Label
var _bars: Array[Control] = []
var _rep_v := SKUi.Repeat.new("sh_up", "sh_down")
var _rep_h := SKUi.Repeat.new("sh_left", "sh_right")
var _opened := -1
var _wait := 0.0


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(SKUi.dim_rect(0.35))
	var head := SKUi.panel(SKUi.BG, SKUi.LINE, 0, 0)
	SKUi.place(self, head, Vector2(0, 0), Vector2(1280, 96))
	var band := SKMenu._Checker.new()
	SKUi.place(self, band, Vector2(0, 90), Vector2(1280, 10))
	_title = SKUi.label("", 38, SKUi.TEXT, 6)
	SKUi.place(self, _title, Vector2(44, 16))
	_sub = SKUi.label("", 19, SKUi.GOLD)
	SKUi.place(self, _sub, Vector2(48, 62), Vector2(700, 26))
	_cards_root = Control.new()
	_cards_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SKUi.place(self, _cards_root, Vector2.ZERO, Vector2(1280, 800))
	# rechte Seite
	var right := SKUi.panel(SKUi.BG_SOFT, SKUi.LINE, 14, 2)
	SKUi.place(self, right, Vector2(668, 116), Vector2(580, 630))
	showroom = SKShowroom.new()
	showroom.setup(Vector2i(560, 360))
	SKUi.place(self, showroom, Vector2(678, 122), Vector2(560, 360))
	_name = SKUi.label("", 32, SKUi.TEXT, 5)
	SKUi.place(self, _name, Vector2(694, 470), Vector2(540, 40))
	_from = SKUi.label("", 18, SKUi.GOLD)
	SKUi.place(self, _from, Vector2(696, 510), Vector2(540, 26))
	_desc = SKUi.label("", 17, SKUi.DIM)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SKUi.place(self, _desc, Vector2(696, 534), Vector2(540, 24))
	var labels := SKDefs.display_stats("magier", "renner")
	for i in labels.size():
		var bar := SKUi.stat_bar(str(labels[i][0]), 0.5, 260.0)
		SKUi.place(self, bar, Vector2(696, 566 + i * 28))
		_bars.append(bar)
	SKUi.place(self, SKUi.hints([["A", "Auswählen"], ["B", "Zurück"]]), Vector2(44, 754))
	visible = false


func open(p_mode: String, subtitle: String, p_char: String, p_kart: String) -> void:
	mode = p_mode
	char_id = p_char
	kart_id = p_kart
	_sub.text = subtitle
	for c in _cards_root.get_children():
		c.queue_free()
	_cards.clear()
	if mode == "fahrer":
		_title.text = "Fahrer wählen"
		for i in SKDefs.CHARS.size():
			var c: Dictionary = SKDefs.CHARS[i]
			var pos := Vector2(40 + (i % 4) * 154, 128 + (i / 4) * 300)
			var card := _card(pos, Vector2(144, 286))
			var tr := TextureRect.new()
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.texture = SKIcons.portrait(str(c["id"]))
			var swatch := ColorRect.new()
			swatch.color = c["c1"]
			SKUi.place(card, swatch, Vector2(8, 8), Vector2(128, 150))
			SKUi.place(card, tr, Vector2(8, 8), Vector2(128, 150))
			var nm := SKUi.label(str(c["name"]), 19, SKUi.TEXT, 3)
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			SKUi.place(card, nm, Vector2(4, 166), Vector2(136, 54))
			var wc := SKUi.label(str(SKDefs.WEIGHT_CLASS[c["weight"]]["name"]), 16, SKUi.DIM)
			wc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			SKUi.place(card, wc, Vector2(4, 226), Vector2(136, 24))
			var dots := SKUi.label(_weight_dots(str(c["weight"])), 16, SKUi.GOLD)
			dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			SKUi.place(card, dots, Vector2(4, 250), Vector2(136, 24))
			if c["id"] == char_id:
				index = i
	else:
		_title.text = "Kart wählen"
		for i in SKDefs.KARTS.size():
			var kd: Dictionary = SKDefs.KARTS[i]
			var card := _card(Vector2(40, 136 + i * 198), Vector2(604, 184))
			var nm := SKUi.label(str(kd["name"]), 28, SKUi.TEXT, 4)
			SKUi.place(card, nm, Vector2(24, 18))
			var ds := SKUi.label(_cap(str(kd["desc"])), 18, SKUi.DIM)
			ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			SKUi.place(card, ds, Vector2(26, 62), Vector2(560, 50))
			var extra := "Gewicht +" if float(kd["mass"]) > 0.0 else ("Gewicht −" if float(kd["mass"]) < 0.0 else "Gewicht ±0")
			var tags := SKUi.label("%s   ·   Drift %s   ·   Mini-Turbo %s" % [extra, _grade(float(kd["drift"])), _grade(float(kd["mt"]))], 17, SKUi.GOLD)
			SKUi.place(card, tags, Vector2(26, 124), Vector2(560, 30))
			if kd["id"] == kart_id:
				index = i
	_card_hl = SKUi.panel(Color(0, 0, 0, 0), SKUi.ACCENT, 12, 4, false)
	_cards_root.add_child(_card_hl)
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_rep_v.reset()
	_rep_h.reset()
	_wait = 0.0
	_refresh()


func close() -> void:
	active = false
	visible = false


static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) + "."


static func _grade(v: float) -> String:
	if v > 1.03:
		return "stark"
	if v < 0.97:
		return "schwach"
	return "normal"


static func _weight_dots(w: String) -> String:
	match w:
		"leicht":
			return "●○○"
		"mittel":
			return "●●○"
	return "●●●"


func _card(pos: Vector2, size_v: Vector2) -> Panel:
	var p := SKUi.panel(Color(0.07, 0.14, 0.1, 0.88), Color(1, 1, 1, 0.14), 12, 2)
	SKUi.place(_cards_root, p, pos, size_v)
	_cards.append(p)
	return p


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			chosen.emit(char_id if mode == "fahrer" else kart_id)
		return
	var n := _cards.size()
	var old := index
	var dv := _rep_v.poll(delta)
	var dh := _rep_h.poll(delta)
	if mode == "fahrer":
		if dh != 0:
			index = clampi(index + dh, 0, n - 1)
		if dv != 0 and index + dv * 4 >= 0 and index + dv * 4 < n:
			index += dv * 4
	else:
		var d := dv if dv != 0 else dh
		if d != 0:
			index = clampi(index + d, 0, n - 1)
	if index != old:
		StonehubSound.play("sk_menu_move", -4.0)
		_refresh()
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("sk_menu_ok", -3.0)
		var voice := float(SKDefs.char_def(char_id)["voice"])
		StonehubSound.play("sk_voice_yes", -2.0, voice)
		showroom.cheer()
		_wait = 0.55
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("sk_menu_back", -3.0)
		back.emit()


func _refresh() -> void:
	if mode == "fahrer":
		char_id = str(SKDefs.CHARS[index]["id"])
	else:
		kart_id = str(SKDefs.KARTS[index]["id"])
	var card := _cards[index]
	_card_hl.position = card.position - Vector2(4, 4)
	_card_hl.size = card.size + Vector2(8, 8)
	var c := SKDefs.char_def(char_id)
	var kd := SKDefs.kart_def(kart_id)
	if mode == "fahrer":
		_name.text = str(c["name"])
		_from.text = ("aus " + str(c["from"])) if str(c["from"]) != "neu" else "Neu in Stonehub"
		_desc.text = "Gewichtsklasse: %s   ·   Kart: %s" % [SKDefs.WEIGHT_CLASS[c["weight"]]["name"], kd["name"]]
	else:
		_name.text = str(kd["name"])
		_from.text = "gefahren von %s" % c["name"]
		_desc.text = _cap(str(kd["desc"]))
	var st := SKDefs.display_stats(char_id, kart_id)
	for i in _bars.size():
		SKUi.set_stat(_bars[i], float(st[i][1]), 260.0)
	showroom.show_single(char_id, kart_id)
