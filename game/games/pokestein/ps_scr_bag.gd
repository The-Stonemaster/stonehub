class_name PSBagScreen
extends PSScreen
## Beutel mit vier Taschen (Heilung, Fangsteine, Ausrüstung, Wichtiges). Links/Rechts oder L1/R1 wechselt die Tasche.
## Modus "world": Heilgegenstände auf ein Wesen anwenden, Duftrauch, Höhlenseil. Ergebnis: null oder {"escape": true}
## Modus "battle": Ergebnis {"item", "target"} oder null.

var mode := "world"
var battle: PSBattle
var team_screen: PSTeamScreen
var tab := 0
var sel := 0
var scroll := 0
var note := ""
var can_escape := false
var busy := false

const ROWS := 9


func open_bag(m: String, b: PSBattle = null) -> void:
	mode = m
	battle = b
	note = ""
	busy = false
	if mode == "battle" and tab == 3:
		tab = 0
	_clamp()
	open_screen()


func _items() -> Array[String]:
	return game.items_in(PSItems.CATS[tab])


func _clamp() -> void:
	var n := _items().size()
	sel = clampi(sel, 0, maxi(0, n - 1))
	if sel < scroll:
		scroll = sel
	if sel >= scroll + ROWS:
		scroll = sel - ROWS + 1
	scroll = clampi(scroll, 0, maxi(0, n - ROWS))


func _process(delta: float) -> void:
	if not active or busy:
		return
	var items := _items()
	if nav("sh_left", delta) or pressed("sh_tab_prev"):
		tab = (tab + 3) % 4
		sel = 0
		scroll = 0
		note = ""
		snd("ps_menu_move")
	elif nav("sh_right", delta) or pressed("sh_tab_next"):
		tab = (tab + 1) % 4
		sel = 0
		scroll = 0
		note = ""
		snd("ps_menu_move")
	elif nav("sh_up", delta) and items.size() > 0:
		sel = (sel - 1 + items.size()) % items.size()
		snd("ps_menu_move")
	elif nav("sh_down", delta) and items.size() > 0:
		sel = (sel + 1) % items.size()
		snd("ps_menu_move")
	elif pressed("sh_back"):
		snd("ps_menu_back")
		close_screen(null)
		return
	elif pressed("sh_accept") and items.size() > 0:
		_use(items[sel])
	_clamp()
	queue_redraw()


func _use(item: String) -> void:
	var it := PSItems.get_item(item)
	var cat := String(it["cat"])
	if mode == "battle":
		if cat == "fang":
			snd("ps_menu_accept")
			close_screen({"item": item})
			return
		if cat != "heil" or it.has("level"):
			snd("ps_bump")
			note = "Das kann man im Kampf nicht benutzen."
			return
		snd("ps_menu_accept")
		var target = await _pick_target("%s für welches Wesen?" % String(it["n"]))
		if target == null:
			return
		var m: PSMon = game.team[int(target)]
		if not _would_help(m, item):
			note = "Das würde %s nichts nützen." % m.name()
			snd("ps_bump")
			return
		close_screen({"item": item, "target": int(target)})
		return
	# Oberwelt
	match cat:
		"heil":
			snd("ps_menu_accept")
			var target2 = await _pick_target("%s für welches Wesen?" % String(it["n"]))
			if target2 == null:
				return
			var m2: PSMon = game.team[int(target2)]
			if it.has("level"):
				if m2.level >= PSDefs.MAX_LEVEL:
					note = "%s hat schon die höchste Stufe." % m2.name()
					snd("ps_bump")
					return
				game.remove_item(item)
				var up := m2.level_up()
				for mv: String in up["learn"]:
					if not m2.moves.has(mv) and m2.learn(mv):
						note = "%s ist jetzt Stufe %d und lernt %s!" % [m2.name(), m2.level, PSMoves.move_name(mv)]
				if note == "":
					note = "%s ist jetzt Stufe %d!" % [m2.name(), m2.level]
				snd("ps_levelup")
				return
			if not _would_help(m2, item):
				note = "Das würde %s nichts nützen." % m2.name()
				snd("ps_bump")
				return
			game.remove_item(item)
			PSBattle.apply_item(m2, item)
			snd("ps_heal_short")
			note = PSBattle.item_result_text(m2, item)
		"feld":
			if it.has("repel"):
				game.repel = int(it["repel"])
				game.remove_item(item)
				snd("ps_menu_accept")
				note = "Ein süßlicher Duft breitet sich aus. Wilde Wesen halten Abstand."
			elif it.has("escape"):
				if not can_escape:
					snd("ps_bump")
					note = "Das Seil hilft nur in Höhlen und Fundstätten."
					return
				game.remove_item(item)
				snd("ps_menu_accept")
				close_screen({"escape": true})
		"fang":
			snd("ps_bump")
			note = "Fangsteine wirft man im Kampf gegen wilde Wesen."
		_:
			snd("ps_bump")
			note = String(it["d"])


func _would_help(m: PSMon, item: String) -> bool:
	var copy := PSMon.from_dict(m.to_dict())
	return PSBattle.apply_item(copy, item)


func _pick_target(hint: String) -> Variant:
	busy = true
	pause_input()
	team_screen.open_team("item", battle, hint)
	var r = await team_screen.closed
	resume_input()
	busy = false
	queue_redraw()
	return r


func _draw() -> void:
	if not visible:
		return
	draw_rect(Rect2(0, 0, 320, 200), Color8(14, 26, 20))
	PSUI.text(self, Vector2(10, 6), "Beutel", PSUI.ACCENT)
	PSUI.text(self, Vector2(310, 6), "%d Muscheln" % game.money, PSUI.GOLD, PSText.Align.RIGHT)
	for i in 4:
		var r := Rect2(6 + i * 78, 20, 74, 15)
		PSUI.panel(self, r, PSUI.PANEL_LIGHT if i == tab else PSUI.PANEL, PSUI.ACCENT if i == tab else PSUI.BORDER)
		PSUI.text(self, r.position + Vector2(37, 3), String(PSItems.CAT_NAMES[PSItems.CATS[i]]), PSUI.TEXT if i == tab else PSUI.DIM, PSText.Align.CENTER)
	var lr := Rect2(6, 38, 308, ROWS * 12 + 8)
	PSUI.panel(self, lr)
	var items := _items()
	if items.is_empty():
		PSUI.text(self, lr.position + Vector2(12, 8), "Diese Tasche ist leer.", PSUI.DIM)
	for k in mini(ROWS, items.size() - scroll):
		var i := scroll + k
		var p := lr.position + Vector2(16, 5 + k * 12)
		if i == sel:
			PSUI.highlight(self, Rect2(lr.position.x + 3, p.y - 1, lr.size.x - 6, 12))
			PSUI.text_plain(self, p - Vector2(10, 0), "▶", PSUI.ACCENT)
		PSUI.text(self, p, PSItems.item_name(items[i]), PSUI.TEXT if i == sel else PSUI.DIM)
		if PSItems.get_item(items[i])["cat"] != "schluessel":
			PSUI.text(self, p + Vector2(lr.size.x - 28, 0), "×%d" % game.count(items[i]), PSUI.TEXT, PSText.Align.RIGHT)
	if scroll > 0:
		PSUI.text_plain(self, lr.position + Vector2(lr.size.x - 12, 2), "▲", PSUI.ACCENT)
	if scroll + ROWS < items.size():
		PSUI.text_plain(self, lr.position + Vector2(lr.size.x - 12, lr.size.y - 10), "▼", PSUI.ACCENT)
	var dr := Rect2(6, 156, 308, 40)
	PSUI.panel(self, dr)
	var txt := note
	if txt == "" and items.size() > 0:
		txt = String(PSItems.get_item(items[sel])["d"])
	var lines := PSFont.wrap(txt, 292)
	for i in mini(lines.size(), 3):
		PSUI.text(self, dr.position + Vector2(8, 4 + i * 11), lines[i])
