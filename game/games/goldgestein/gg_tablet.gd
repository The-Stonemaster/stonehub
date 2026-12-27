class_name GGTablet
extends Control
## Das Tablet (Select): fünf Reiter – Karte (Schürffelder kaufen), Anlage (Schalter, Rinne leeren, Ausbau,
## Automatik), Händler (Fahrzeuge kaufen), Gold (verkaufen, Kursverlauf), Statistik.
## L1/R1 wechselt den Reiter, ↑/↓ wählt, A führt aus, B oder Select schließt.
## Aktionen meldet das Tablet über das Signal action(kind, arg); das Spiel führt sie aus und ruft refresh().

signal action(kind: String, arg: String)
signal closed

const TABS := ["Karte", "Anlage", "Händler", "Gold", "Statistik"]
const ROW_H := 44.0
const VISIBLE := 9
const W := 1160.0
const TAB_STEP := 196.0
const MAP_MIN := Vector2(-100, -100)        ## Kartenausschnitt (Welt x, z)
const MAP_SIZE := 200.0
const H := 712.0

var tab := 0
var index := 0
var scroll := 0
var active := false
var state: GGState
var plant: GGPlant
var world: GGWorld
var rows: Array = []              ## [{"text", "right", "info", "kind", "arg", "disabled"}]
var _frame: Panel
var _tab_labels: Array[Label] = []
var _tab_hl: Panel
var _row_labels: Array[Label] = []
var _row_rights: Array[Label] = []
var _hl: Panel
var _info: Label
var _side: Control
var _map: TextureRect
var _map_overlay: _MapOverlay
var _chart: _Chart
var _side_text: Label
var _repeat := GGUi.Repeat.new()
var _opened := -1
var _list_pos := Vector2.ZERO
var _list_w := 0.0


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(GGUi.dim_rect(0.55))
	var pos := Vector2((1280.0 - W) / 2.0, (800.0 - H) / 2.0)
	# Gehäuse: dunkler Rahmen, Bildschirm, Kamera-Punkt
	var bezel := GGUi.panel(Color(0.05, 0.05, 0.05, 0.98), Color(0.3, 0.3, 0.3, 0.9), 28, 3)
	GGUi.place(self, bezel, pos - Vector2(18, 18), Vector2(W + 36, H + 36))
	_frame = GGUi.panel(GGUi.BG, GGUi.LINE, 12, 2, false)
	GGUi.place(self, _frame, pos, Vector2(W, H))
	var band := _Stripes.new()
	GGUi.place(_frame, band, Vector2(14, 10), Vector2(W - 28, 10))
	# Reiter
	_tab_hl = GGUi.highlight()
	GGUi.place(_frame, _tab_hl, Vector2(20, 28), Vector2(186, 42))
	for i in TABS.size():
		var l := GGUi.label(TABS[i], 24, GGUi.DIM, 3)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		GGUi.place(_frame, l, Vector2(20 + i * TAB_STEP, 28), Vector2(186, 42))
		_tab_labels.append(l)
	GGUi.place_right(_frame, GGUi.hints([["L1", ""], ["R1", "Reiter"]], 15), W - 26.0, 36.0)
	# Liste rechts, Seitenfeld links
	_list_pos = Vector2(W - 560, 92)
	_list_w = 536.0
	_hl = GGUi.highlight()
	GGUi.place(_frame, _hl, _list_pos, Vector2(_list_w, ROW_H - 4))
	for i in VISIBLE:
		var l := GGUi.label("", 21, GGUi.TEXT, 3)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		GGUi.place(_frame, l, _list_pos + Vector2(18, i * ROW_H), Vector2(_list_w - 160, ROW_H - 4))
		_row_labels.append(l)
		var r := GGUi.label("", 19, GGUi.DIM, 3)
		r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		GGUi.place(_frame, r, _list_pos + Vector2(_list_w - 220, i * ROW_H), Vector2(200, ROW_H - 4))
		_row_rights.append(r)
	_info = GGUi.label("", 17, GGUi.DIM, 2)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GGUi.place(_frame, _info, _list_pos + Vector2(6, VISIBLE * ROW_H + 10), Vector2(_list_w - 12, 120))
	_side = Control.new()
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GGUi.place(_frame, _side, Vector2(24, 92), Vector2(W - 620, H - 160))
	_map = TextureRect.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_SCALE
	GGUi.place(_side, _map, Vector2(0, 0), Vector2(520, 520))
	_map_overlay = _MapOverlay.new()
	GGUi.place(_side, _map_overlay, Vector2(0, 0), Vector2(520, 520))
	_chart = _Chart.new()
	GGUi.place(_side, _chart, Vector2(0, 150), Vector2(520, 260))
	_side_text = GGUi.label("", 20, GGUi.TEXT, 3)
	_side_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GGUi.place(_side, _side_text, Vector2(0, 0), Vector2(520, 540))
	GGUi.place(_frame, GGUi.hints([["A", "Ausführen"], ["B", "Schließen"]], 16), Vector2(24, H - 46))
	visible = false


func open(p_state: GGState, p_plant: GGPlant, p_world: GGWorld, start_tab := -1) -> void:
	state = p_state
	plant = p_plant
	world = p_world
	if start_tab >= 0:
		tab = start_tab
	index = 0
	scroll = 0
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	if tab == 0:
		_render_map()
	refresh()


func close() -> void:
	active = false
	visible = false


func just_opened() -> bool:
	return Engine.get_process_frames() == _opened


func _process(delta: float) -> void:
	if not active or just_opened():
		return
	if Input.is_action_just_pressed("sh_tab_prev") or Input.is_action_just_pressed("sh_tab_next"):
		tab = wrapi(tab + (1 if Input.is_action_just_pressed("sh_tab_next") else -1), 0, TABS.size())
		index = 0
		scroll = 0
		StonehubSound.play("gg_menu_move", -4.0)
		if tab == 0:
			_render_map()
		refresh()
		return
	var d := _repeat.poll(delta)
	if d != 0 and not rows.is_empty():
		var n := clampi(index + d, 0, rows.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("gg_menu_move", -4.0)
			_update_rows()
	if Input.is_action_just_pressed("sh_accept") and not rows.is_empty():
		var r: Dictionary = rows[index]
		if bool(r.get("disabled", false)) or str(r.get("kind", "")) == "":
			StonehubSound.play("gg_menu_back", -6.0)
		else:
			StonehubSound.play("gg_menu_ok", -3.0)
			action.emit(str(r["kind"]), str(r.get("arg", "")))
	elif Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("gg_tablet"):
		StonehubSound.play("gg_menu_back", -3.0)
		close()
		closed.emit()


## Inhalte des aktuellen Reiters neu aufbauen (nach Aktionen oder je Sekunde).
func refresh() -> void:
	if state == null:
		return
	for i in _tab_labels.size():
		_tab_labels[i].add_theme_color_override("font_color", GGUi.TEXT if i == tab else GGUi.DIM)
	_tab_hl.position.x = 20 + tab * TAB_STEP
	_map.visible = tab == 0
	_map_overlay.visible = tab == 0
	_chart.visible = tab == 3
	_side_text.visible = tab != 0
	_side_text.position.y = 0
	rows = []
	match tab:
		0:
			_rows_map()
		1:
			_rows_plant()
		2:
			_rows_dealer()
		3:
			_rows_gold()
		_:
			_rows_stats()
	index = clampi(index, 0, maxi(0, rows.size() - 1))
	_update_rows()


func _update_rows() -> void:
	if index < scroll:
		scroll = index
	elif index >= scroll + VISIBLE:
		scroll = index - VISIBLE + 1
	for i in VISIBLE:
		var k := scroll + i
		if k < rows.size():
			var r: Dictionary = rows[k]
			_row_labels[i].text = str(r.get("text", ""))
			_row_rights[i].text = str(r.get("right", ""))
			var dis := bool(r.get("disabled", false))
			var c := GGUi.TEXT if k == index else GGUi.DIM
			if dis:
				c = Color(GGUi.DIM, 0.5)
			_row_labels[i].add_theme_color_override("font_color", c)
			_row_rights[i].add_theme_color_override("font_color", GGUi.ACCENT if k == index and not dis else c)
		else:
			_row_labels[i].text = ""
			_row_rights[i].text = ""
	_hl.visible = not rows.is_empty()
	_hl.position.y = _list_pos.y + (index - scroll) * ROW_H
	_info.text = str(rows[index].get("info", "")) if not rows.is_empty() else ""
	if tab == 0 and not rows.is_empty():
		_map_overlay.hl_claim = int(str(rows[index].get("arg", "0"))) if str(rows[index].get("arg", "")).is_valid_int() else 0
		_map_overlay.queue_redraw()


# --- Reiter ------------------------------------------------------------------------------------------------------

func _rows_map() -> void:
	for c: Dictionary in GGDefs.CLAIMS:
		var id := int(c["id"])
		var mine := state.owns_claim(id)
		var price := float(c["price"])
		rows.append({
			"text": "%d  %s" % [id, c["name"]],
			"right": "Deins" if mine else GGDefs.money(price),
			"info": "%s\nAbraum ≈ %s m, Goldkies ≈ %s m, Gehalt ≈ %d g/m³ (zum Fels hin reicher)." % [c["info"],
				GGDefs.num1(float(c["abraum"])), GGDefs.num1(float(c["kies"])), int(c["grade"])],
			"kind": "" if mine else "feld", "arg": str(id), "disabled": not mine and not state.can_pay(price)})
	_map_overlay.state = state
	_map_overlay.world = world
	_map_overlay.queue_redraw()


func _rows_plant() -> void:
	var d := plant.def()
	var lines := "%s – Stufe %d\n%s\n\nZustand: %s\nDurchsatz bis %d m³/h · Ausbeute %d %%\nAufgabebunker %s / %s m³\nRinne %s / %s" % [
		d["name"], plant.level, d["info"], plant.status_text(), int(plant.rate_m3h()), int(roundf(plant.recovery() * 100.0)),
		GGDefs.num1(plant.hopper.vol), GGDefs.num1(plant.hopper.cap), GGDefs.grams(plant.sluice_gold), GGDefs.grams(plant.sluice_cap())]
	if plant.bunker != null:
		lines += "\nVorratsbunker %s / %s m³" % [GGDefs.num1(plant.bunker.vol), GGDefs.num1(plant.bunker.cap)]
	lines += "\n\nGewaschen insgesamt %s m³ · Gold festgehalten %s" % [GGDefs.num1(plant.washed_total), GGDefs.grams(plant.gold_recovered_total)]
	_side_text.text = lines
	if plant.has("fuellstand"):
		rows.append({"text": "Automatik: %s" % ("an" if plant.auto else "aus"), "right": "umschalten",
			"info": "Mit Automatik läuft die Anlage, sobald Material im Bunker liegt.", "kind": "automatik"})
		if not plant.auto:
			rows.append({"text": "Anlage %s" % ("ausschalten" if plant.switch_on else "einschalten"), "right": "",
				"info": "Schalter der Anlage (bei ausgeschalteter Automatik).", "kind": "schalter"})
	else:
		rows.append({"text": "Anlage %s" % ("ausschalten" if plant.switch_on else "einschalten"), "right": "",
			"info": "Läuft sie ohne Material, passiert nichts – ist der Bunker leer, steht sie.", "kind": "schalter"})
	rows.append({"text": "Rinne leeren", "right": GGDefs.grams(plant.sluice_gold),
		"info": "Die Anlage steht %d s, das Gold aus den Rinnen kommt in den Tresor." % int(GGPlant.CLEAN_TIME),
		"kind": "rinne", "disabled": plant.sluice_gold < 0.5 or plant.cleaning > 0.0})
	if plant.level < GGDefs.PLANTS.size():
		var nx := GGDefs.plant(plant.level + 1)
		rows.append({"text": "Ausbau: %s" % nx["name"], "right": GGDefs.money(float(nx["price"])),
			"info": "%s Durchsatz %d m³/h, Bunker %d m³, Rinne %s." % [nx["info"], int(nx["rate"]), int(nx["hopper"]),
				GGDefs.grams(float(nx["sluice"]))],
			"kind": "stufe", "disabled": not state.can_pay(float(nx["price"]))})
	for u: Dictionary in GGDefs.UPGRADES:
		var id := str(u["id"])
		var have := plant.has(id)
		var req_ok := plant.level >= int(u["req_level"]) and (str(u["req"]) == "" or plant.has(str(u["req"])))
		var right := "Gebaut" if have else GGDefs.money(float(u["price"]))
		var info := str(u["info"])
		if not have and not req_ok:
			var need: Array[String] = []
			if plant.level < int(u["req_level"]):
				need.append("Anlagenstufe %d" % int(u["req_level"]))
			if str(u["req"]) != "" and not plant.has(str(u["req"])):
				need.append(str(GGDefs.upgrade(str(u["req"]))["name"]))
			info += "\nBenötigt: %s" % ", ".join(need)
		rows.append({"text": str(u["name"]), "right": right, "info": info, "kind": "" if have else "ausbau", "arg": id,
			"disabled": not have and (not req_ok or not state.can_pay(float(u["price"])))})


func _rows_dealer() -> void:
	var counts := {}
	for v: Dictionary in state.vehicles:
		counts[str(v["id"])] = int(counts.get(str(v["id"]), 0)) + 1
	var free := world.free_parking_count() if world != null else 1
	for id: String in GGDefs.VEHICLE_ORDER:
		var d := GGDefs.vehicle(id)
		var n := int(counts.get(id, 0))
		var price := float(d["price"])
		rows.append({"text": str(d["name"]) + ("  (%d×)" % n if n > 0 else ""), "right": GGDefs.money(price),
			"info": "%s%s" % [d["info"], "" if free > 0 else "\nKein freier Stellplatz auf dem Hof."],
			"kind": "fahrzeug", "arg": id, "disabled": not state.can_pay(price) or free <= 0})
	_side_text.text = "Händler für Baumaschinen\n\nGekaufte Fahrzeuge stehen auf dem Betriebshof bereit.\n\nBagger graben, Muldenkipper fahren das Material zur Anlage, Radlader füttern den Bunker vom Haufen, Raupen schieben Abraum und tragen die Halde ab."


func _rows_gold() -> void:
	var g := state.gold_safe
	var p := state.price
	_side_text.text = "Tresor: %s\nKurs: %s €/g\nWert: %s\n\nVerkauft insgesamt %s für %s" % [GGDefs.grams(g),
		("%.2f" % p).replace(".", ","), GGDefs.money(g * p), GGDefs.grams(state.gold_sold), GGDefs.money(state.earned)]
	_chart.values = state.price_hist
	_chart.queue_redraw()
	rows.append({"text": "Alles verkaufen", "right": "+" + GGDefs.money(g * p), "kind": "verkauf", "arg": "1.0",
		"info": "Der Kurs ändert sich jede Minute ein wenig.", "disabled": g < 0.05})
	rows.append({"text": "Hälfte verkaufen", "right": "+" + GGDefs.money(g * p * 0.5), "kind": "verkauf", "arg": "0.5",
		"info": "Den Rest behalten – vielleicht steigt der Kurs.", "disabled": g < 0.1})
	rows.append({"text": "100 g verkaufen", "right": "+" + GGDefs.money(minf(g, 100.0) * p), "kind": "verkauf", "arg": "100",
		"info": "", "disabled": g < 100.0})


func _rows_stats() -> void:
	var dug := 0.0
	for v in world.vehicles if world != null else []:
		if v is GGExcavator:
			dug += (v as GGExcavator).dug_total
	_side_text.text = "Spielzeit %s\n\nGeld %s\nAusgegeben %s\nGold verkauft %s für %s\nGold im Tresor %s\n\nGewaschen %s m³\nGold im Material %s\nGold festgehalten %s (%d %%)\nWaschberge %s m³\n\nSchürffelder %d von %d\nFahrzeuge %d" % [
		GGUi.fmt_play(state.play_time), GGDefs.money(state.money), GGDefs.money(state.spent), GGDefs.grams(state.gold_sold),
		GGDefs.money(state.earned), GGDefs.grams(state.gold_safe), GGDefs.num1(plant.washed_total), GGDefs.grams(plant.gold_in_total),
		GGDefs.grams(plant.gold_recovered_total), int(roundf(100.0 * plant.gold_recovered_total / maxf(plant.gold_in_total, 0.001))),
		GGDefs.num1(plant.tails_total), state.claims.size(), GGDefs.CLAIMS.size(), state.vehicles.size()]
	rows.append({"text": "Statistik", "right": "", "info": ""})


# --- Karte -----------------------------------------------------------------------------------------------------

## Höhenkarte mit Schummerung und Schürffeldern: Ausschnitt um den Steinbruch, 256 × 256 Punkte.
func _render_map() -> void:
	if world == null:
		return
	var t := world.terrain
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var px := MAP_SIZE / n
	for j in n:
		var z := MAP_MIN.y + (j + 0.5) * px
		for i in n:
			var x := MAP_MIN.x + (i + 0.5) * px
			var k := t.index_at(x, z)
			var h := t.height_at(x, z)
			var hx := t.height_at(x + px, z) - h
			var hz := t.height_at(x, z + px) - h
			var shade := clampf(0.8 - hx * 0.9 + hz * 0.6, 0.35, 1.15)
			var col := Color(0.62, 0.56, 0.44)
			if h > GGMap.RIM_Y - 1.0:
				col = Color(0.42, 0.55, 0.3)
			elif h > 2.5:
				col = Color(0.56, 0.52, 0.46)
			var vk := t.surface_kind_at(x, z)
			if vk == GGTerrain.VK.KIES or vk == GGTerrain.VK.KIES_LOSE:
				col = Color(0.8, 0.64, 0.36)
			elif vk == GGTerrain.VK.ABRAUM or vk == GGTerrain.VK.ABRAUM_LOSE:
				col = Color(0.5, 0.4, 0.3)
			elif vk == GGTerrain.VK.WASCH:
				col = Color(0.72, 0.72, 0.68)
			elif vk == GGTerrain.VK.BETON or vk == GGTerrain.VK.WEG:
				col = Color(0.66, 0.65, 0.62)
			if t.water_depth(x, z) > 0.05:
				col = Color(0.3, 0.52, 0.66)
				shade = 1.0
			var c := t.claim[k]
			if c > 0:
				col = col.lerp(Color(0.3, 0.85, 0.35) if state.owns_claim(c) else Color(1.0, 0.55, 0.15), 0.25)
			img.set_pixel(i, j, Color(col.r * shade, col.g * shade, col.b * shade))
	_map.texture = ImageTexture.create_from_image(img)


class _MapOverlay extends Control:
	var state: GGState
	var world: GGWorld
	var hl_claim := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _to_px(x: float, z: float) -> Vector2:
		return Vector2((x - GGTablet.MAP_MIN.x) / GGTablet.MAP_SIZE * size.x, (z - GGTablet.MAP_MIN.y) / GGTablet.MAP_SIZE * size.y)

	func _draw() -> void:
		if world == null or state == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.96, 0.76, 0.25, 0.6), false, 2.0)
		for c: Dictionary in GGDefs.CLAIMS:
			var id := int(c["id"])
			var cen: Vector2 = c["c"]
			var r: Vector2 = c["r"]
			var rot := float(c["rot"])
			var pts := PackedVector2Array()
			for i in 33:
				var a := TAU * i / 32.0
				var lp := Vector2(cos(a) * r.x, sin(a) * r.y).rotated(rot)
				pts.append(_to_px(cen.x + lp.x, cen.y + lp.y))
			var col := Color(0.3, 0.9, 0.35) if state.owns_claim(id) else Color(1.0, 0.6, 0.2)
			draw_polyline(pts, col, 4.0 if id == hl_claim else 2.0, true)
			draw_string(ThemeDB.fallback_font, _to_px(cen.x, cen.y) + Vector2(-6, 8), str(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1))
		var pp := GGMap.PLANT_POS
		draw_rect(Rect2(_to_px(pp.x, pp.z) - Vector2(9, 6), Vector2(18, 12)), Color(0.35, 0.6, 0.95))
		for v in world.vehicles:
			var p := v.global_position
			var col2 := Color(1.0, 0.85, 0.2) if v.controlled else Color(1, 1, 1)
			draw_circle(_to_px(p.x, p.z), 5.0 if v.controlled else 3.5, col2)


class _Chart extends Control:
	var values: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.05))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.96, 0.76, 0.25, 0.35), false, 1.0)
		if values.size() < 2:
			return
		var lo := GGDefs.GOLD_PRICE * 0.85
		var hi := GGDefs.GOLD_PRICE * 1.15
		var y_mid := size.y * (1.0 - (GGDefs.GOLD_PRICE - lo) / (hi - lo))
		draw_line(Vector2(0, y_mid), Vector2(size.x, y_mid), Color(1, 1, 1, 0.18), 1.0)
		var pts := PackedVector2Array()
		for i in values.size():
			var v := float(values[i])
			pts.append(Vector2(size.x * i / float(values.size() - 1), size.y * (1.0 - (v - lo) / (hi - lo))))
		draw_polyline(pts, GGUi.ACCENT, 3.0, true)
		draw_string(ThemeDB.fallback_font, Vector2(6, 18), "Kurs der letzten %d Minuten" % values.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GGUi.DIM)


class _Stripes extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		GGUi.draw_stripes(self, Rect2(Vector2.ZERO, size), 10.0)
