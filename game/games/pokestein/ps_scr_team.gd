class_name PSTeamScreen
extends PSScreen
## Team: sechs Plätze (zwei Spalten), Untermenü je Wesen, Tauschen, Bericht (Werte, Fähigkeit, Rhythmus, Attacken).
## Modi: "view" (Menü), "battle" (Einwechseln), "forced" (nach einer Niederlage, kein Abbrechen),
## "item" (Ziel für einen Gegenstand). Ergebnis: Index oder null.

var mode := "view"
var battle: PSBattle
var sel := 0
var sub := -1
var sub_items: Array[String] = []
var swap_from := -1
var summary := false
var sum_page := 0
var sum_move := 0
var note := ""
var item_hint := ""


func open_team(m: String, b: PSBattle = null, hint: String = "") -> void:
	mode = m
	battle = b
	sel = b.active[0] if b and m != "forced" else 0
	if m == "forced":
		sel = maxi(0, game.first_alive())
	sub = -1
	swap_from = -1
	summary = false
	note = ""
	item_hint = hint
	open_screen()


func _team() -> Array[PSMon]:
	return game.team


func _process(delta: float) -> void:
	if not active:
		return
	var team := _team()
	if team.is_empty():
		close_screen(null)
		return
	if summary:
		_input_summary(delta)
		return
	if sub >= 0:
		_input_sub(delta)
		return
	var n := team.size()
	if nav("sh_up", delta):
		sel = (sel - 2 + n) % n if n > 1 else 0
		snd("ps_menu_move")
	elif nav("sh_down", delta):
		sel = (sel + 2) % n if sel + 2 < n else sel % 2
		if sel >= n:
			sel = n - 1
		snd("ps_menu_move")
	elif nav("sh_left", delta) or nav("sh_right", delta):
		var ns := sel ^ 1
		if ns < n:
			sel = ns
			snd("ps_menu_move")
	elif pressed("sh_back"):
		if swap_from >= 0:
			swap_from = -1
			snd("ps_menu_back")
		elif mode != "forced":
			snd("ps_menu_back")
			close_screen(null)
	elif pressed("sh_accept"):
		snd("ps_menu_accept")
		if swap_from >= 0:
			if swap_from != sel:
				var tmp := team[sel]
				team[sel] = team[swap_from]
				team[swap_from] = tmp
				note = "Getauscht."
			swap_from = -1
			queue_redraw()
			return
		if mode == "item":
			close_screen(sel)
			return
		sub_items.clear()
		match mode:
			"view":
				sub_items.assign(["Bericht", "Tauschen", "Zurück"])
			"battle", "forced":
				sub_items.assign(["Einwechseln", "Bericht"] + ([] if mode == "forced" else ["Zurück"]))
		sub = 0
	queue_redraw()


func _input_sub(delta: float) -> void:
	if nav("sh_up", delta):
		sub = (sub - 1 + sub_items.size()) % sub_items.size()
		snd("ps_menu_move")
	elif nav("sh_down", delta):
		sub = (sub + 1) % sub_items.size()
		snd("ps_menu_move")
	elif pressed("sh_back"):
		sub = -1
		snd("ps_menu_back")
	elif pressed("sh_accept"):
		var it := sub_items[sub]
		sub = -1
		match it:
			"Bericht":
				snd("ps_menu_accept")
				summary = true
				sum_page = 0
				sum_move = 0
			"Tauschen":
				snd("ps_menu_accept")
				swap_from = sel
				note = "Mit welchem Wesen tauschen?"
			"Einwechseln":
				var m := game.team[sel]
				if m.fainted():
					snd("ps_bump")
					note = "%s kann nicht mehr kämpfen!" % m.name()
				elif battle and sel == battle.active[0] and not battle.mon(0).fainted():
					snd("ps_bump")
					note = "%s kämpft bereits!" % m.name()
				else:
					snd("ps_menu_accept")
					close_screen(sel)
					return
			_:
				snd("ps_menu_back")
	queue_redraw()


func _input_summary(delta: float) -> void:
	var team := _team()
	if pressed("sh_back"):
		summary = false
		snd("ps_menu_back")
	elif nav("sh_left", delta) or nav("sh_right", delta) or pressed("sh_tab_prev") or pressed("sh_tab_next"):
		sum_page = 1 - sum_page
		snd("ps_menu_move")
	elif sum_page == 0 and nav("sh_up", delta):
		sel = (sel - 1 + team.size()) % team.size()
		snd("ps_menu_move")
	elif sum_page == 0 and nav("sh_down", delta):
		sel = (sel + 1) % team.size()
		snd("ps_menu_move")
	elif sum_page == 1 and nav("sh_up", delta):
		sum_move = (sum_move - 1 + team[sel].moves.size()) % team[sel].moves.size()
		snd("ps_menu_move")
	elif sum_page == 1 and nav("sh_down", delta):
		sum_move = (sum_move + 1) % team[sel].moves.size()
		snd("ps_menu_move")
	queue_redraw()


func _draw() -> void:
	if not active and not visible:
		return
	draw_rect(Rect2(0, 0, 320, 200), Color8(14, 26, 20))
	for k in 6:
		draw_line(Vector2(0, 40 + k * 30), Vector2(320, 30 + k * 30 + sin(k) * 6.0), Color(1, 1, 1, 0.03), 1.0)
	if summary:
		_draw_summary()
		return
	var title := "Team"
	match mode:
		"battle":
			title = "Wesen einwechseln"
		"forced":
			title = "Welches Wesen soll kämpfen?"
		"item":
			title = item_hint if item_hint != "" else "Für welches Wesen?"
	PSUI.text(self, Vector2(10, 6), title, PSUI.ACCENT)
	var team := _team()
	for i in 6:
		var r := Rect2(6 + (i % 2) * 156, 22 + (i / 2) * 52, 152, 48)
		if i >= team.size():
			PSUI.panel(self, r, Color(0.05, 0.08, 0.06, 0.6), Color(1, 1, 1, 0.08))
			continue
		var m := team[i]
		var fill := PSUI.PANEL_LIGHT if i == sel else PSUI.PANEL
		var border := PSUI.ACCENT if i == sel else PSUI.BORDER
		if i == swap_from:
			border = PSUI.GOLD
		if m.fainted():
			fill = Color(0.18, 0.07, 0.06, 0.94)
		PSUI.panel(self, r, fill, border)
		draw_texture(PSArtMons.icon(m.sp), r.position + Vector2(2, 6))
		PSUI.text(self, r.position + Vector2(38, 5), m.name(), PSUI.TEXT)
		PSUI.text(self, r.position + Vector2(r.size.x - 6, 5), "Lv.%d" % m.level, PSUI.DIM, PSText.Align.RIGHT)
		PSUI.hp_bar(self, r.position + Vector2(38, 21), 82, float(m.hp) / maxf(m.max_hp(), 1.0))
		PSUI.text(self, r.position + Vector2(r.size.x - 6, 30), "%d/%d" % [m.hp, m.max_hp()], PSUI.TEXT, PSText.Align.RIGHT)
		PSUI.status_badge(self, r.position + Vector2(38, 32), m.status)
		if battle and i == battle.active[0] and mode != "forced":
			PSUI.text(self, r.position + Vector2(62, 31), "im Kampf", PSUI.GOLD)
	var hint := note
	if hint == "":
		hint = "A: Auswählen   B: Zurück" if mode != "forced" else "A: Auswählen"
	PSUI.panel(self, Rect2(4, 180, 312, 17))
	PSUI.text(self, Vector2(10, 184), hint, PSUI.DIM)
	if sub >= 0:
		var w := 70
		var r2 := Rect2(240, 178 - sub_items.size() * 13 - 8, w, sub_items.size() * 13 + 8)
		PSUI.panel(self, r2, PSUI.PANEL_LIGHT, PSUI.ACCENT)
		for i in sub_items.size():
			var p := r2.position + Vector2(14, 5 + i * 13)
			if i == sub:
				PSUI.highlight(self, Rect2(r2.position.x + 3, p.y - 1, w - 6, 12))
				PSUI.text_plain(self, p - Vector2(9, 0), "▶", PSUI.ACCENT)
			PSUI.text(self, p, sub_items[i], PSUI.TEXT if i == sub else PSUI.DIM)


func _draw_summary() -> void:
	var m := _team()[sel]
	var sp := m.data()
	PSUI.panel(self, Rect2(4, 4, 312, 192))
	PSUI.panel(self, Rect2(10, 10, 92, 92), Color(0.12, 0.2, 0.16, 0.9))
	draw_texture(PSArtMons.sprite(m.sp), Vector2(24, 22))
	PSUI.text(self, Vector2(110, 10), "Nr. %03d  %s" % [PSSpecies.number(m.sp), m.name()], PSUI.TEXT)
	PSUI.text(self, Vector2(306, 10), "Lv.%d" % m.level, PSUI.ACCENT, PSText.Align.RIGHT)
	var tx := 110.0
	for t: String in m.types():
		PSUI.type_badge(self, Vector2(tx, 24), t, 44)
		tx += 48
	PSUI.text(self, Vector2(306, 25), String(sp["art"]), PSUI.DIM, PSText.Align.RIGHT)
	var tabs := ["Werte", "Attacken"]
	for i in 2:
		var p := Vector2(110 + i * 60, 40)
		if i == sum_page:
			PSUI.highlight(self, Rect2(p.x - 4, p.y - 2, 56, 13))
		PSUI.text(self, p, tabs[i], PSUI.TEXT if i == sum_page else PSUI.DIM)
	PSUI.text(self, Vector2(10, 106), "LP %d/%d" % [m.hp, m.max_hp()], PSUI.TEXT)
	PSUI.bar(self, Rect2(10, 118, 92, 4), float(m.hp) / maxf(m.max_hp(), 1.0), PSUI.hp_color(float(m.hp) / maxf(m.max_hp(), 1.0)))
	PSUI.text(self, Vector2(10, 126), "EP bis Lv.%d" % (m.level + 1) if m.level < PSDefs.MAX_LEVEL else "Höchste Stufe", PSUI.DIM)
	PSUI.text(self, Vector2(10, 137), str(maxi(0, m.exp_next() - m.exp)) if m.level < PSDefs.MAX_LEVEL else "–", PSUI.TEXT)
	PSUI.bar(self, Rect2(10, 149, 92, 4), m.exp_ratio(), Color8(110, 170, 250))
	PSUI.status_badge(self, Vector2(10, 158), m.status)
	if m.met != "":
		PSUI.text(self, Vector2(10, 172), "Fundort:", PSUI.DIM)
		PSUI.text(self, Vector2(10, 182), m.met, PSUI.TEXT)
	if sum_page == 0:
		var keys := ["kraft", "haerte", "essenz", "wille", "tempo"]
		for i in 5:
			var y := 58 + i * 12
			PSUI.text(self, Vector2(112, y), String(PSDefs.STAT_NAMES[keys[i]]), PSUI.DIM)
			PSUI.text(self, Vector2(198, y), str(int(m.stats[keys[i]])), PSUI.TEXT, PSText.Align.RIGHT)
			var base := int((sp["b"] as Array)[i + 1])
			PSUI.bar(self, Rect2(206, y + 2, 100, 4), base / 140.0, PSUI.ACCENT.darkened(0.2))
		PSUI.text(self, Vector2(112, 122), "Fähigkeit: " + PSDefs.ability_name(m.ability()), PSUI.ACCENT)
		var al := PSFont.wrap(PSDefs.ability_text(m.ability()), 192)
		for i in mini(al.size(), 2):
			PSUI.text(self, Vector2(112, 134 + i * 11), al[i], PSUI.TEXT)
		var rh := m.rhythm()
		var rt := "Rhythmus: keiner – Tag und Nacht sind ihm gleich."
		if rh == "tag":
			rt = "Rhythmus: Tag – bei Tag stärker, nachts schwächer."
		elif rh == "nacht":
			rt = "Rhythmus: Nacht – nachts stärker, bei Tag schwächer."
		PSUI.phase_icon(self, Vector2(112, 160), rh if rh != "" else "morgen")
		var rl := PSFont.wrap(rt, 184)
		for i in mini(rl.size(), 2):
			PSUI.text(self, Vector2(124, 159 + i * 11), rl[i], PSUI.TEXT)
		PSUI.text(self, Vector2(306, 184), "Hoch/Runter: Wesen   Links/Rechts: Seite", PSUI.DIM, PSText.Align.RIGHT)
	else:
		for i in m.moves.size():
			var md := PSMoves.get_move(m.moves[i])
			var y2 := 58 + i * 17
			if i == sum_move:
				PSUI.highlight(self, Rect2(108, y2 - 3, 202, 15))
			PSUI.type_badge(self, Vector2(112, y2 - 1), String(md["t"]), 40)
			PSUI.text(self, Vector2(158, y2), String(md["n"]), PSUI.TEXT if i == sum_move else PSUI.DIM)
			PSUI.text(self, Vector2(306, y2), "%d/%d" % [m.pp[i], m.max_pp(i)], PSUI.TEXT, PSText.Align.RIGHT)
		if sum_move < m.moves.size():
			var md2 := PSMoves.get_move(m.moves[sum_move])
			var cat: String = {"K": "Körper", "E": "Element", "S": "Status"}[String(md2["c"])]
			var pw := "–" if int(md2["p"]) <= 1 else str(int(md2["p"]))
			var ac := "–" if int(md2["a"]) <= 0 else "%d %%" % int(md2["a"])
			PSUI.text(self, Vector2(112, 130), "%s · Stärke %s · Genauigkeit %s" % [cat, pw, ac], PSUI.ACCENT)
			var dl := PSFont.wrap(String(md2.get("d", "")), 196)
			for i in mini(dl.size(), 3):
				PSUI.text(self, Vector2(112, 143 + i * 11), dl[i], PSUI.TEXT)
