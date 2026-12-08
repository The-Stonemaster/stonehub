class_name PSShopScreen
extends PSScreen
## Laden: Kaufen und Verkaufen (Hälfte des Preises). Menge mit Hoch/Runter (±1) und Links/Rechts (±10).
## Auch das Gehege-Terminal (Wesen zwischen Team und Gehege verschieben) wohnt hier (Modus "pc").

const ROWS := 10

var mode := "shop"
var list: Array[String] = []
var tab := 0
var sel := 0
var scroll := 0
var qty := 0
var note := ""
# Gehege
var side := 0
var pc_sel := [0, 0]
var pc_scroll := 0


func open_shop(items: Array) -> void:
	mode = "shop"
	list.clear()
	for i in items:
		list.append(String(i))
	tab = 0
	sel = 0
	scroll = 0
	qty = 0
	note = "Willkommen! Was darf es sein?"
	open_screen()


func open_pc() -> void:
	mode = "pc"
	side = 0
	pc_sel = [0, 0]
	pc_scroll = 0
	note = "A: Wesen verschieben · B: Beenden"
	open_screen()


func _entries() -> Array[String]:
	if tab == 0:
		return list
	var out: Array[String] = []
	for k: String in PSItems.ITEMS:
		var it := PSItems.get_item(k)
		if game.count(k) > 0 and int(it["price"]) > 0:
			out.append(k)
	return out


func _price(item: String) -> int:
	var p := int(PSItems.get_item(item)["price"])
	return p if tab == 0 else p / 2


func _process(delta: float) -> void:
	if not active:
		return
	if mode == "pc":
		_process_pc(delta)
		return
	var e := _entries()
	if qty > 0:
		var item := e[sel]
		var maxq := 99 if tab == 0 else game.count(item)
		if tab == 0:
			maxq = mini(99, game.money / maxi(1, _price(item)))
		if nav("sh_up", delta):
			qty = mini(maxq, qty + 1)
			snd("ps_menu_move")
		elif nav("sh_down", delta):
			qty = maxi(1, qty - 1)
			snd("ps_menu_move")
		elif nav("sh_right", delta):
			qty = mini(maxq, qty + 10)
			snd("ps_menu_move")
		elif nav("sh_left", delta):
			qty = maxi(1, qty - 10)
			snd("ps_menu_move")
		elif pressed("sh_back"):
			qty = 0
			snd("ps_menu_back")
		elif pressed("sh_accept"):
			var total := _price(item) * qty
			if tab == 0:
				game.money -= total
				game.add_item(item, qty)
				note = "%d × %s gekauft. Danke!" % [qty, PSItems.item_name(item)]
			else:
				game.remove_item(item, qty)
				game.money += total
				note = "%d × %s verkauft für %d Muscheln." % [qty, PSItems.item_name(item), total]
			snd("ps_kasse")
			qty = 0
		queue_redraw()
		return
	if pressed("sh_tab_prev") or pressed("sh_tab_next") or nav("sh_left", delta) or nav("sh_right", delta):
		tab = 1 - tab
		sel = 0
		scroll = 0
		note = "Was möchtest du verkaufen?" if tab == 1 else "Was darf es sein?"
		snd("ps_menu_move")
	elif nav("sh_up", delta) and e.size() > 0:
		sel = (sel - 1 + e.size()) % e.size()
		snd("ps_menu_move")
	elif nav("sh_down", delta) and e.size() > 0:
		sel = (sel + 1) % e.size()
		snd("ps_menu_move")
	elif pressed("sh_back"):
		snd("ps_menu_back")
		close_screen(null)
		return
	elif pressed("sh_accept") and e.size() > 0:
		var item2 := e[sel]
		if tab == 0 and game.money < _price(item2):
			note = "Dafür reichen deine Muscheln leider nicht."
			snd("ps_bump")
		else:
			qty = 1
			snd("ps_menu_accept")
	sel = clampi(sel, 0, maxi(0, e.size() - 1))
	if sel < scroll:
		scroll = sel
	if sel >= scroll + ROWS:
		scroll = sel - ROWS + 1
	queue_redraw()


func _process_pc(delta: float) -> void:
	var lists := [game.team, game.box]
	if nav("sh_left", delta) or nav("sh_right", delta) or pressed("sh_tab_prev") or pressed("sh_tab_next"):
		side = 1 - side
		snd("ps_menu_move")
	elif nav("sh_up", delta) and (lists[side] as Array).size() > 0:
		pc_sel[side] = (int(pc_sel[side]) - 1 + (lists[side] as Array).size()) % (lists[side] as Array).size()
		snd("ps_menu_move")
	elif nav("sh_down", delta) and (lists[side] as Array).size() > 0:
		pc_sel[side] = (int(pc_sel[side]) + 1) % (lists[side] as Array).size()
		snd("ps_menu_move")
	elif pressed("sh_back"):
		snd("ps_menu_back")
		close_screen(null)
		return
	elif pressed("sh_accept"):
		var i := int(pc_sel[side])
		if side == 0:
			if game.team.size() <= 1:
				note = "Ein Wesen muss im Team bleiben."
				snd("ps_bump")
			elif i < game.team.size():
				var m: PSMon = game.team[i]
				game.team.remove_at(i)
				game.box.append(m)
				note = "%s ruht jetzt im Gehege." % m.name()
				snd("ps_menu_accept")
		else:
			if game.team.size() >= PSDefs.TEAM_MAX:
				note = "Dein Team ist voll (6 Wesen)."
				snd("ps_bump")
			elif i < game.box.size():
				var m2: PSMon = game.box[i]
				game.box.remove_at(i)
				game.team.append(m2)
				note = "%s kommt ins Team." % m2.name()
				snd("ps_menu_accept")
	for s in 2:
		pc_sel[s] = clampi(int(pc_sel[s]), 0, maxi(0, (lists[s] as Array).size() - 1))
	if int(pc_sel[1]) < pc_scroll:
		pc_scroll = int(pc_sel[1])
	if int(pc_sel[1]) >= pc_scroll + 9:
		pc_scroll = int(pc_sel[1]) - 8
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	draw_rect(Rect2(0, 0, 320, 200), Color8(14, 26, 20))
	if mode == "pc":
		_draw_pc()
		return
	PSUI.text(self, Vector2(10, 6), "Laden", PSUI.ACCENT)
	PSUI.text(self, Vector2(310, 6), "%d Muscheln" % game.money, PSUI.GOLD, PSText.Align.RIGHT)
	for i in 2:
		var r := Rect2(6 + i * 80, 20, 76, 15)
		PSUI.panel(self, r, PSUI.PANEL_LIGHT if i == tab else PSUI.PANEL, PSUI.ACCENT if i == tab else PSUI.BORDER)
		PSUI.text(self, r.position + Vector2(38, 3), ["Kaufen", "Verkaufen"][i], PSUI.TEXT if i == tab else PSUI.DIM, PSText.Align.CENTER)
	var lr := Rect2(6, 38, 308, ROWS * 12 + 8)
	PSUI.panel(self, lr)
	var e := _entries()
	if e.is_empty():
		PSUI.text(self, lr.position + Vector2(12, 6), "Du hast nichts, was sich verkaufen ließe.", PSUI.DIM)
	for k in mini(ROWS, e.size() - scroll):
		var i := scroll + k
		var p := lr.position + Vector2(16, 5 + k * 12)
		if i == sel:
			PSUI.highlight(self, Rect2(lr.position.x + 3, p.y - 1, lr.size.x - 6, 12))
		PSUI.text(self, p, PSItems.item_name(e[i]), PSUI.TEXT if i == sel else PSUI.DIM)
		if tab == 1:
			PSUI.text(self, p + Vector2(190, 0), "×%d" % game.count(e[i]), PSUI.DIM, PSText.Align.RIGHT)
		PSUI.text(self, p + Vector2(lr.size.x - 26, 0), "%d M" % _price(e[i]), PSUI.GOLD, PSText.Align.RIGHT)
	var dr := Rect2(6, 166, 308, 30)
	PSUI.panel(self, dr)
	var txt := note
	if e.size() > 0 and qty == 0 and note.begins_with("Was"):
		txt = String(PSItems.get_item(e[sel])["d"])
	var lines := PSFont.wrap(txt, 292)
	for i in mini(lines.size(), 2):
		PSUI.text(self, dr.position + Vector2(8, 4 + i * 11), lines[i])
	if qty > 0:
		var qr := Rect2(196, 124, 118, 38)
		PSUI.panel(self, qr, PSUI.PANEL_LIGHT, PSUI.ACCENT)
		PSUI.text(self, qr.position + Vector2(8, 5), "Menge: ×%d" % qty, PSUI.TEXT)
		PSUI.text(self, qr.position + Vector2(8, 19), "%s %d M" % ["Preis" if tab == 0 else "Erlös", _price(e[sel]) * qty], PSUI.GOLD)


func _draw_pc() -> void:
	PSUI.text(self, Vector2(10, 6), "Gehege-Terminal", PSUI.ACCENT)
	var titles := ["Team (%d/6)" % game.team.size(), "Gehege (%d)" % game.box.size()]
	var lists := [game.team, game.box]
	for s in 2:
		var r := Rect2(6 + s * 156, 20, 152, 150)
		PSUI.panel(self, r, PSUI.PANEL_LIGHT if s == side else PSUI.PANEL, PSUI.ACCENT if s == side else PSUI.BORDER)
		PSUI.text(self, r.position + Vector2(8, 4), titles[s], PSUI.GOLD)
		var arr: Array = lists[s]
		var start := 0 if s == 0 else pc_scroll
		for k in mini(9 if s == 1 else 6, arr.size() - start):
			var i := start + k
			var m: PSMon = arr[i]
			var p := r.position + Vector2(8, 18 + k * 14)
			if i == int(pc_sel[s]) and s == side:
				PSUI.highlight(self, Rect2(r.position.x + 3, p.y - 2, r.size.x - 6, 14))
			PSUI.text(self, p, m.name(), PSUI.TEXT if s == side and i == int(pc_sel[s]) else PSUI.DIM)
			PSUI.text(self, p + Vector2(r.size.x - 16, 0), "Lv.%d" % m.level, PSUI.DIM, PSText.Align.RIGHT)
	var lists2: Array = lists[side]
	if lists2.size() > 0:
		var m2: PSMon = lists2[int(pc_sel[side])]
		draw_texture(PSArtMons.icon(m2.sp), Vector2(8, 166))
	PSUI.panel(self, Rect2(44, 172, 270, 24))
	PSUI.text(self, Vector2(52, 179), note, PSUI.TEXT)
