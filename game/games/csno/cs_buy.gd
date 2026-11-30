class_name CSBuy
extends Control
## Kaufmenü (Steuerkreuz hoch / Taste B): Reiter mit L1/R1 oder links/rechts, Auswahl hoch/runter,
## A kauft, B schließt. Zeigt Geld, Restzeit zum Kaufen, Preis, Beschreibung und Werte.

signal closed

const W := 900.0
const H := 600.0
const ROW_H := 50.0

var match_ref: CSMatch
var agent: CSAgent
var tab := 0
var index := 0
var active := false
var _tabs: Array[Label] = []
var _tab_x: Array[float] = []
var _ul: ColorRect
var _rows: Array[Label] = []
var _prices: Array[Label] = []
var _hl: Panel
var _money: Label
var _time: Label
var _info_title: Label
var _info: Label
var _stats: Label
var _msg: Label
var _msg_t := 0.0
var _repeat := CSUi.Repeat.new()
var _hrepeat := CSUi.Repeat.new("sh_left", "sh_right")
var _opened := -1
var _pos := Vector2.ZERO
var _items: Array = []
var _class_line: Label
var _n_rows := 3


func setup(m: CSMatch, a: CSAgent) -> void:
	match_ref = m
	agent = a
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pos = Vector2((1280.0 - W) / 2.0, (800.0 - H) / 2.0).round()
	CSUi.place(self, CSUi.panel(), _pos, Vector2(W, H))
	CSUi.place(self, CSUi.label("Kaufmenü", 36), _pos + Vector2(32, 18))
	_money = CSUi.label("", 30, CSUi.MONEY)
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	CSUi.place(self, _money, _pos + Vector2(W - 332, 16), Vector2(300, 40))
	_time = CSUi.label("", 18, CSUi.DIM)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	CSUi.place(self, _time, _pos + Vector2(W - 332, 56), Vector2(300, 26))
	# Reiterleiste: Abstand so, dass alle Reiter in die Breite passen
	var widths: Array[float] = []
	var total := 0.0
	for i in CSWeapons.SHOP_TABS.size():
		var l := CSUi.label(CSWeapons.SHOP_TABS[i], 21)
		_tabs.append(l)
		widths.append(l.get_minimum_size().x)
		total += widths[i]
	var gap := minf(34.0, (W - 64.0 - total) / maxf(1.0, CSWeapons.SHOP_TABS.size() - 1.0))
	var x := _pos.x + 32.0
	for i in _tabs.size():
		CSUi.place(self, _tabs[i], Vector2(x, _pos.y + 92))
		_tab_x.append(x)
		x += widths[i] + gap
	# so viele Zeilen wie der längste Reiter (für beide Seiten)
	for t in CSWeapons.SHOP_TABS.size():
		for team in [CSTeam.T, CSTeam.CT]:
			_n_rows = maxi(_n_rows, CSWeapons.shop_items(t, team).size())
	_ul = ColorRect.new()
	_ul.color = CSUi.ACCENT
	CSUi.place(self, _ul, Vector2(_tab_x[0], _pos.y + 124), Vector2(60, 3))
	_hl = StonehubStyle.make_highlight()
	CSUi.place(self, _hl, Vector2(_pos.x + 22, _pos.y + 146), Vector2(430, ROW_H - 6))
	for i in _n_rows:
		var l := CSUi.label("", 24)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		CSUi.place(self, l, Vector2(_pos.x + 44, _pos.y + 146 + i * ROW_H), Vector2(280, ROW_H - 6))
		_rows.append(l)
		var p := CSUi.label("", 22)
		p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		CSUi.place(self, p, Vector2(_pos.x + 300, _pos.y + 146 + i * ROW_H), Vector2(136, ROW_H - 6))
		_prices.append(p)
	var info_x := _pos.x + 480.0
	# Höhe so, dass Art, Beschreibung (bis 4 Zeilen) und alle 5 Wertezeilen hineinpassen
	CSUi.place(self, CSUi.panel(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.08), 10), Vector2(info_x, _pos.y + 146), Vector2(390, 376))
	_info_title = CSUi.label("", 26)
	CSUi.place(self, _info_title, Vector2(info_x + 20, _pos.y + 160))
	_info = CSUi.label("", 19, CSUi.TEXT)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	CSUi.place(self, _info, Vector2(info_x + 20, _pos.y + 226), Vector2(350, 110))
	_class_line = CSUi.label("", 18, CSUi.ACCENT)
	_class_line.clip_text = true
	CSUi.place(self, _class_line, Vector2(info_x + 20, _pos.y + 196), Vector2(350, 26))
	_stats = CSUi.label("", 18, CSUi.DIM)
	CSUi.place(self, _stats, Vector2(info_x + 20, _pos.y + 346), Vector2(350, 150))
	_msg = CSUi.label("", 20, CSUi.RED)
	CSUi.place(self, _msg, Vector2(_pos.x + 44, _pos.y + 162 + _n_rows * ROW_H), Vector2(400, 30))
	CSUi.place(self, CSUi.hints([["A", "Kaufen"], ["B", "Schließen"], ["LB/RB", "Reiter"]]), Vector2(_pos.x + 32, _pos.y + H - 52))
	visible = false


func open() -> void:
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_hrepeat.reset()
	_msg.text = ""
	_load_tab()


func close() -> void:
	if not active:
		return
	active = false
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not active:
		return
	_msg_t = maxf(0.0, _msg_t - delta)
	if _msg_t <= 0.0:
		_msg.text = ""
	_refresh_header()
	if not match_ref.can_buy(agent):
		close()
		return
	if Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d != 0:
		var n := clampi(index + d, 0, _items.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("cs_menu_move", -4.0)
			_update()
	var hd := _hrepeat.poll(delta)
	if hd != 0:
		set_tab(tab + hd)
	if Input.is_action_just_pressed("sh_tab_prev"):
		set_tab(tab - 1)
	elif Input.is_action_just_pressed("sh_tab_next"):
		set_tab(tab + 1)
	if Input.is_action_just_pressed("sh_accept"):
		buy_selected()
	elif Input.is_action_just_pressed("sh_back") or (Input.is_physical_key_pressed(KEY_B) and Input.is_action_just_pressed("cs_buy")):
		# Schließen mit B am Deck; auf der Tastatur auch nochmal „B“ (Steuerkreuz hoch blättert nur)
		StonehubSound.play("cs_menu_back", -3.0)
		close()


func set_tab(t: int) -> void:
	t = clampi(t, 0, CSWeapons.SHOP_TABS.size() - 1)
	if t == tab:
		return
	tab = t
	index = 0
	StonehubSound.play("cs_menu_move", -4.0)
	_load_tab()


func buy_selected() -> String:
	if _items.is_empty():
		return "leer"
	var id: String = _items[index]
	var err := match_ref.buy(agent, id)
	if err != "":
		_msg.text = err
		_msg_t = 1.6
		StonehubSound.play("cs_menu_back", -2.0)
	_update()
	return err


func _load_tab() -> void:
	_items = CSWeapons.shop_items(tab, agent.team)
	index = clampi(index, 0, maxi(_items.size() - 1, 0))
	for i in _tabs.size():
		_tabs[i].add_theme_color_override("font_color", CSUi.TEXT if i == tab else CSUi.DIM)
	_ul.position.x = _tab_x[tab]
	_ul.size.x = _tabs[tab].get_minimum_size().x
	_update()


func _refresh_header() -> void:
	_money.text = CSUi.money_text(agent.money)
	_time.text = "Kaufzeit: %d s" % int(ceil(match_ref.buy_time_left()))


func _owned(id: String) -> bool:
	var d := CSWeapons.get_def(id)
	match str(d.get("slot", "")):
		"primary": return agent.primary == id
		"secondary": return agent.secondary == id
		"grenade": return not agent.can_carry_grenade(id)
		"gear":
			if id == "weste": return agent.armor >= 100.0
			if id == "helm": return agent.helmet and agent.armor >= 100.0
			if id == "kit": return agent.has_kit
	return false


func _update() -> void:
	_refresh_header()
	for i in _n_rows:
		if i < _items.size():
			var id: String = _items[i]
			var price := CSWeapons.price_for(id, agent.armor, agent.helmet)
			var owned := _owned(id)
			_rows[i].text = CSWeapons.display_name(id)
			_rows[i].add_theme_color_override("font_color", CSUi.TEXT if i == index else CSUi.DIM)
			_prices[i].text = "✓" if owned else CSUi.money_text(price)
			_prices[i].add_theme_color_override("font_color", CSUi.ACCENT if owned else (CSUi.MONEY if agent.money >= price else CSUi.RED))
			_rows[i].visible = true
			_prices[i].visible = true
		else:
			_rows[i].visible = false
			_prices[i].visible = false
	_hl.position.y = _pos.y + 146 + index * ROW_H
	_hl.visible = not _items.is_empty()
	if _items.is_empty():
		_info_title.text = ""
		_class_line.text = ""
		_info.text = ""
		_stats.text = ""
		return
	var id: String = _items[index]
	var d := CSWeapons.get_def(id)
	_info_title.text = CSWeapons.display_name(id)
	_info.text = str(d.get("info", ""))
	var cls := CSWeapons.weapon_class(id)
	if cls != "":
		var z := CSWeapons.zoom(id)
		var zt := "Zielen ohne Zoom" if z <= 1.0 else ("Zoom %s×" % CSUi.num_text(z))
		_class_line.text = "%s · %s" % [CSWeapons.CLASS_NAMES.get(cls, ""), zt]
	else:
		_class_line.text = ""
	var lines: Array[String] = []
	if d.has("mag"):
		var dmg := float(d["damage"])
		lines.append("Schaden: %d%s" % [int(dmg), " × %d" % int(d["pellets"]) if d.has("pellets") else ""])
		lines.append("Magazin: %d / %d" % [int(d["mag"]), int(d["reserve"])])
		lines.append("Schüsse/min: %d" % int(round(60.0 / float(d["cycle"]))))
		lines.append("Durchschlag Rüstung: %d %%" % int(round(float(d["armor_pen"]) * 100.0)))
		lines.append("Prämie je Abschuss: %s" % CSUi.money_text(int(d["kill_reward"])))
	_stats.text = "\n".join(lines)
