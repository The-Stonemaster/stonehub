class_name MWHud
extends Control
## Anzeige im Spiel:
##   oben links   Lager (alle Rohstoffe, leere abgeblendet), darunter das Feld unter dem Cursor
##   oben rechts  Sonnenuhr (Umlauf mit Mondnacht), Strom des Netzes unter dem Cursor (sonst Landemodul),
##                Akkus; darunter die aktuelle Mission
##   unten        Bauleiste (LB/RB) mit Name, Kosten und Beschreibung, darunter die Tastenzeile
##   Mitte oben   Meldungen; Mitte groß: Einblendungen (Mission erfüllt, Countdown, Start)

const PANEL_BG := Color(0.03, 0.05, 0.07, 0.82)
const SLOT := 50.0
const BAR_Y := 694.0

var world: MWWorld
var _stock_labels: Array[Label] = []
var _stock_icons: Array[TextureRect] = []
var _cursor_title: Label
var _cursor_text: Label
var _cursor_panel: Panel
var _sun_label: Label
var _night_label: Label
var _power_label: Label
var _power_bar: ProgressBar
var _bat_label: Label
var _bat_bar: ProgressBar
var _net_label: Label
var _dial: MWSunDial
var _mission_title: Label
var _mission_lines: Array[Label] = []
var _mission_panel: Panel
var _bar_root: Control
var _bar_slots: Array[Panel] = []
var _bar_types: Array[String] = []
var _bar_hl: Panel
var _sel_name: Label
var _sel_cost: Label
var _sel_desc: Label
var _hints: Control
var _hint_key := ""
var _msg: Label
var _msg_panel: Panel
var _msg_t := 0.0
var _banner: Label
var _banner_sub: Label
var _banner_t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func setup(w: MWWorld) -> void:
	world = w
	for c in get_children():
		c.queue_free()
	_stock_labels.clear()
	_stock_icons.clear()
	_mission_lines.clear()
	_bar_slots.clear()
	_bar_types.clear()
	_hint_key = ""
	_build_stock()
	_build_power()
	_build_mission()
	_build_bar()
	_build_messages()


static func box(bg := PANEL_BG, accent := StonehubStyle.ACCENT) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", MWUi.box(bg, Color(accent, 0.28), 10, 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func icon_rect(tex: Texture2D, s: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(s, s)
	r.size = Vector2(s, s)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# --- Lager ---------------------------------------------------------------------------------

func _build_stock() -> void:
	var p := box()
	MWUi.place(self, p, Vector2(14, 12), Vector2(318, 112))
	var t := MWUi.label("LAGER", 14, MWUi.DIM)
	MWUi.place(self, t, Vector2(28, 16))
	for i in range(1, MWDefs.ITEM_COUNT):
		var col := (i - 1) % 4
		var row := (i - 1) / 4
		var pos := Vector2(26 + col * 76, 38 + row * 27)
		var ic := icon_rect(MWArt.item_icon(i), 24)
		MWUi.place(self, ic, pos)
		var l := MWUi.label("0", 18)
		MWUi.place(self, l, pos + Vector2(28, 0), Vector2(46, 24))
		_stock_icons.append(ic)
		_stock_labels.append(l)
	_cursor_panel = box()
	MWUi.place(self, _cursor_panel, Vector2(14, 132), Vector2(318, 82))
	_cursor_title = MWUi.label("", 18)
	MWUi.place(self, _cursor_title, Vector2(28, 138), Vector2(296, 26))
	_cursor_text = MWUi.label("", 14, MWUi.DIM)
	_cursor_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(self, _cursor_text, Vector2(28, 164), Vector2(296, 46))


# --- Sonne und Strom -----------------------------------------------------------------------

func _build_power() -> void:
	var x := 1280.0 - 14.0 - 330.0
	var p := box()
	MWUi.place(self, p, Vector2(x, 12), Vector2(330, 132))
	_dial = MWSunDial.new()
	MWUi.place(self, _dial, Vector2(x + 14, 20), Vector2(44, 44))
	_sun_label = MWUi.label("", 18)
	MWUi.place(self, _sun_label, Vector2(x + 68, 18), Vector2(250, 24))
	_night_label = MWUi.label("", 14, MWUi.DIM)
	MWUi.place(self, _night_label, Vector2(x + 68, 42), Vector2(250, 20))
	_net_label = MWUi.label("", 13, MWUi.DIM)
	MWUi.place(self, _net_label, Vector2(x + 14, 68), Vector2(300, 18))
	var l1 := MWUi.label("Strom", 15, MWUi.DIM)
	MWUi.place(self, l1, Vector2(x + 14, 88), Vector2(60, 20))
	_power_bar = StonehubStyle.make_progress_bar()
	MWUi.place(self, _power_bar, Vector2(x + 76, 93), Vector2(120, 10))
	_power_label = MWUi.label("", 15)
	MWUi.place(self, _power_label, Vector2(x + 204, 86), Vector2(118, 22))
	var l2 := MWUi.label("Akku", 15, MWUi.DIM)
	MWUi.place(self, l2, Vector2(x + 14, 110), Vector2(60, 20))
	_bat_bar = StonehubStyle.make_progress_bar()
	MWUi.place(self, _bat_bar, Vector2(x + 76, 115), Vector2(120, 10))
	_bat_label = MWUi.label("", 15)
	MWUi.place(self, _bat_label, Vector2(x + 204, 108), Vector2(118, 22))


func _build_mission() -> void:
	var x := 1280.0 - 14.0 - 330.0
	_mission_panel = box(PANEL_BG, MWUi.GOLD)
	MWUi.place(self, _mission_panel, Vector2(x, 152), Vector2(330, 110))
	_mission_title = MWUi.label("", 17, MWUi.GOLD)
	_mission_title.clip_text = true
	MWUi.place(self, _mission_title, Vector2(x + 14, 158), Vector2(306, 24))
	for i in 3:
		var l := MWUi.label("", 16)
		MWUi.place(self, l, Vector2(x + 14, 186 + i * 23), Vector2(306, 22))
		_mission_lines.append(l)


# --- Bauleiste -----------------------------------------------------------------------------

func _build_bar() -> void:
	_bar_root = Control.new()
	_bar_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_root)
	var info := box()
	MWUi.place(self, info, Vector2(340, 612), Vector2(600, 74))
	_sel_name = MWUi.label("", 19)
	MWUi.place(self, _sel_name, Vector2(354, 616), Vector2(320, 26))
	_sel_cost = MWUi.label("", 16, MWUi.GOLD)
	_sel_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	MWUi.place(self, _sel_cost, Vector2(600, 618), Vector2(326, 24))
	_sel_desc = MWUi.label("", 14, MWUi.DIM)
	_sel_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(self, _sel_desc, Vector2(354, 642), Vector2(572, 42))


func set_bar(types: Array[String]) -> void:
	_bar_types = types.duplicate()
	for c in _bar_root.get_children():
		c.queue_free()
	_bar_slots.clear()
	var n := types.size()
	var w := n * (SLOT + 4) + 8
	var x0 := (1280.0 - w) * 0.5
	var bg := box()
	MWUi.place(_bar_root, bg, Vector2(x0, BAR_Y), Vector2(w, SLOT + 10))
	_bar_hl = Panel.new()
	_bar_hl.add_theme_stylebox_override("panel", MWUi.box(Color(StonehubStyle.ACCENT, 0.22), StonehubStyle.ACCENT, 8, 2))
	_bar_hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_hl.size = Vector2(SLOT, SLOT)
	_bar_hl.visible = false
	_bar_root.add_child(_bar_hl)
	for i in n:
		var slot := Panel.new()
		slot.add_theme_stylebox_override("panel", MWUi.box(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.08), 8, 1))
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MWUi.place(_bar_root, slot, Vector2(x0 + 8 + i * (SLOT + 4), BAR_Y + 5), Vector2(SLOT, SLOT))
		var ic := icon_rect(MWArt.icon(types[i]), 36)
		MWUi.place(slot, ic, Vector2(7, 7))
		_bar_slots.append(slot)


const DIR_WORDS: Array[String] = ["nach rechts", "nach unten", "nach links", "nach oben"]
var ghost_rot := 0


func update_bar(sel: int, affordable: Callable) -> void:
	if sel < 0 or sel >= _bar_types.size():
		_bar_hl.visible = false
		_sel_name.text = "Nichts gewählt"
		_sel_cost.text = ""
		_sel_desc.text = "LB / RB wählt ein Gebäude. A auf einem Gebäude zeigt, was es gerade tut."
	else:
		_bar_hl.visible = true
		_bar_hl.position = _bar_slots[sel].position
		var t := _bar_types[sel]
		var d := MWDefs.def(t)
		var k := int(d["kind"])
		if k == MWDefs.K_BELT:
			_sel_name.text = "%s  ·  läuft %s" % [d["name"], DIR_WORDS[ghost_rot]]
		elif k == MWDefs.K_MACHINE or k == MWDefs.K_DRILL or k == MWDefs.K_SORTER:
			_sel_name.text = "%s  ·  Ausgabe %s" % [d["name"], DIR_WORDS[ghost_rot]]
		else:
			_sel_name.text = str(d["name"])
		var ok: bool = affordable.call(t)
		_sel_cost.text = MWDefs.cost_text(d["cost"])
		_sel_cost.add_theme_color_override("font_color", MWUi.GOLD if ok else MWUi.BAD)
		var rt := MWDefs.recipe_text(t)
		var pw := ""
		if d.has("power"):
			pw = "  ·  %s kW" % str(d["power"]).replace(".0", "")
		_sel_desc.text = (rt + pw + "\n" if rt != "" else (pw.substr(5) + " – " if pw != "" else "")) + str(d["desc"])
	for i in _bar_slots.size():
		var ok2: bool = affordable.call(_bar_types[i])
		_bar_slots[i].modulate = Color(1, 1, 1) if ok2 else Color(1, 0.55, 0.55, 0.75)


# --- Meldungen -----------------------------------------------------------------------------

func _build_messages() -> void:
	_msg_panel = box(Color(0.03, 0.05, 0.07, 0.9))
	_msg_panel.visible = false
	add_child(_msg_panel)
	_msg = MWUi.label("", 18)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.visible = false
	add_child(_msg)
	_banner = MWUi.label("", 46, MWUi.GOLD, 10)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MWUi.place(self, _banner, Vector2(0, 270), Vector2(1280, 60))
	_banner_sub = MWUi.label("", 20, MWUi.TEXT, 6)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(self, _banner_sub, Vector2(240, 334), Vector2(800, 60))
	_banner.visible = false
	_banner_sub.visible = false
	var band := ColorRect.new()
	band.color = Color(0.02, 0.03, 0.05, 0.72)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MWUi.place(self, band, Vector2(0, 756), Vector2(1280, 44))
	_hints = Control.new()
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hints)


func message(text: String, bad := false, time := 2.6) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", MWUi.BAD if bad else MWUi.TEXT)
	var w := _msg.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 40.0
	_msg_panel.position = Vector2((1280.0 - w) * 0.5, 12)
	_msg_panel.size = Vector2(w, 36)
	_msg.position = Vector2((1280.0 - w) * 0.5, 17)
	_msg.size = Vector2(w, 26)
	_msg.visible = true
	_msg_panel.visible = true
	_msg_t = time


func banner(title: String, sub := "", time := 4.0, col := MWUi.GOLD) -> void:
	_banner.text = title
	_banner.add_theme_color_override("font_color", col)
	_banner_sub.text = sub
	_banner.visible = true
	_banner_sub.visible = sub != ""
	_banner_t = time


func set_hints(key: String, items: Array) -> void:
	if key == _hint_key:
		return
	_hint_key = key
	for c in _hints.get_children():
		c.queue_free()
	var row := MWUi.hints(items, 15)
	MWUi.place(_hints, row, Vector2(16, 762))


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		var a := clampf(_msg_t / 0.4, 0.0, 1.0)
		_msg.modulate.a = a
		_msg_panel.modulate.a = a
		if _msg_t <= 0.0:
			_msg.visible = false
			_msg_panel.visible = false
	if _banner_t > 0.0:
		_banner_t -= delta
		var a2 := clampf(_banner_t / 0.6, 0.0, 1.0)
		_banner.modulate.a = a2
		_banner_sub.modulate.a = a2
		if _banner_t <= 0.0:
			_banner.visible = false
			_banner_sub.visible = false


# --- je Bild --------------------------------------------------------------------------------

func refresh(cursor: Vector2i) -> void:
	var w := world
	for i in range(1, MWDefs.ITEM_COUNT):
		var n := w.lager[i]
		var l := _stock_labels[i - 1]
		l.text = MWUi.fmt(n)
		var dim := n == 0
		l.modulate = Color(1, 1, 1, 0.35 if dim else 1.0)
		_stock_icons[i - 1].modulate = Color(1, 1, 1, 0.3 if dim else 1.0)
	# Feld unter dem Cursor
	var b := w.building_at(cursor.x, cursor.y)
	if b != null:
		_cursor_title.text = str(MWDefs.B[b.type]["name"])
		var st: Array = w.status(b)
		_cursor_text.text = str(st[0])
		_cursor_text.add_theme_color_override("font_color", MWUi.DIM if st[1] else MWUi.BAD)
	elif w.in_map(cursor.x, cursor.y):
		_cursor_title.text = MWDefs.TERRAIN_NAMES[w.terrain_at(cursor.x, cursor.y)]
		_cursor_text.text = _terrain_hint(w.terrain_at(cursor.x, cursor.y))
		_cursor_text.add_theme_color_override("font_color", MWUi.DIM)
	else:
		_cursor_title.text = ""
		_cursor_text.text = ""
	# Sonne
	_dial.sun_t = w.sun_t
	_dial.queue_redraw()
	if w.is_night():
		_sun_label.text = "Mondnacht"
		_night_label.text = "Sonne kommt in %s" % MWUi.fmt_clock(w.time_to_night())
	else:
		_sun_label.text = "Sonne %d %%" % roundi(w.sun * 100.0)
		_night_label.text = "Mondnacht in %s" % MWUi.fmt_clock(w.time_to_night())
	# Strom: Netz unter dem Cursor, sonst das des Landemoduls
	var net := -1
	if b != null and b.net >= 0:
		net = b.net
		_net_label.text = "Netz unter dem Cursor"
	elif w.core != null:
		net = w.core.net
		_net_label.text = "Netz des Landemoduls"
	var info := w.net_info(net)
	if info.is_empty():
		_power_bar.value = 0.0
		_power_label.text = "–"
		_bat_bar.value = 0.0
		_bat_label.text = "–"
	else:
		var gen := float(info["gen"]) + float(info.get("bat", 0.0))
		var dem := float(info["demand"])
		_power_bar.value = clampf(dem / maxf(gen, 0.001), 0.0, 1.0) if gen > 0.0 else (1.0 if dem > 0.0 else 0.0)
		_power_label.text = "%s / %s kW" % [_kw(dem), _kw(gen)]
		var low := float(info["sat"]) < 0.999
		_power_label.add_theme_color_override("font_color", MWUi.BAD if low else MWUi.TEXT)
		var cap := float(info["cap"])
		_bat_bar.value = float(info["stored"]) / cap if cap > 0.0 else 0.0
		_bat_label.text = "%s / %s MJ" % [_mj(float(info["stored"])), _mj(cap)] if cap > 0.0 else "keine"
	# Mission
	if w.mission_done():
		_mission_title.text = "Endlosbetrieb – Rakete %d" % (w.launches + 1)
	else:
		_mission_title.text = "Mission %d/%d · %s" % [w.mission + 1, MWDefs.MISSIONS.size(), MWDefs.MISSIONS[w.mission]["title"]]
	var prog := w.mission_progress()
	for i in _mission_lines.size():
		var l := _mission_lines[i]
		if i < prog.size():
			var e: Array = prog[i]
			var done := int(e[1]) >= int(e[2])
			l.text = "%s  %s / %s" % [e[0], MWUi.fmt(mini(int(e[1]), int(e[2]))), MWUi.fmt(int(e[2]))]
			l.add_theme_color_override("font_color", StonehubStyle.ACCENT if done else MWUi.TEXT)
		elif i == prog.size() and w.pad != null and (w.mission_done() or w.mission == MWDefs.MISSIONS.size() - 1):
			l.text = "Treibstoff in der Rakete  %d / %d" % [w.pad.fuel, w.rocket_target()]
			l.add_theme_color_override("font_color", MWUi.DIM)
		else:
			l.text = ""
	_mission_panel.size.y = 40.0 + maxi(1, _visible_lines()) * 23.0


func _visible_lines() -> int:
	var n := 0
	for l in _mission_lines:
		if l.text != "":
			n += 1
	return n


static func _kw(v: float) -> String:
	return str(roundi(v)) if v >= 10.0 else ("%.1f" % v).replace(".", ",")


static func _mj(kj: float) -> String:
	return ("%.1f" % (kj / 1000.0)).replace(".", ",")


static func _terrain_hint(t: int) -> String:
	match t:
		MWDefs.T_REGOLITH:
			return "Mondboden – überall bebaubar, Bohrer fördern Regolith"
		MWDefs.T_ILMENIT:
			return "Bohrer hier fördern Ilmenit"
		MWDefs.T_FELS:
			return "Nicht bebaubar"
		MWDefs.T_HANG:
			return "Nur Bänder, Kreuzungen, Verteiler, Sortierer und Masten"
		MWDefs.T_SCHATTEN:
			return "Bebaubar, aber Solarmodule liefern hier nichts"
		MWDefs.T_EIS:
			return "Eisbohrer fördern hier Eis – Solarmodule liefern nichts"
	return ""
