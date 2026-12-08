class_name PSStartMenu
extends PSScreen
## Menü in der Oberwelt (X oder Start): Chronik, Team, Beutel, Tafel, Feldkräfte, Speichern, Steuerung, Hauptmenü.
## Rechts daneben: Spieler, Muscheln, Spielzeit, Uhrzeit. Ergebnis: Name des Eintrags oder null.
## Enthält auch die Steuerungsübersicht (Modus "help").

const ITEMS := ["Chronik", "Team", "Beutel", "Tafel", "Feldkräfte", "Speichern", "Steuerung", "Hauptmenü"]

var sel := 0
var mode := "menu"
var outdoors := true


func open_menu() -> void:
	mode = "menu"
	open_screen()


func open_help() -> void:
	mode = "help"
	open_screen()


func open_powers() -> void:
	mode = "powers"
	open_screen()


func _process(delta: float) -> void:
	if not active:
		return
	if mode != "menu":
		if pressed("sh_back") or pressed("sh_accept") or pressed("ps_menu"):
			snd("ps_menu_back")
			close_screen(null)
		return
	if nav("sh_up", delta):
		sel = (sel - 1 + ITEMS.size()) % ITEMS.size()
		snd("ps_menu_move")
	elif nav("sh_down", delta):
		sel = (sel + 1) % ITEMS.size()
		snd("ps_menu_move")
	elif pressed("sh_back") or pressed("ps_menu"):
		snd("ps_menu_back")
		close_screen(null)
		return
	elif pressed("sh_accept"):
		snd("ps_menu_accept")
		close_screen(ITEMS[sel])
		return
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	match mode:
		"help":
			_draw_help()
			return
		"powers":
			_draw_powers()
			return
	draw_rect(Rect2(0, 0, 320, 200), Color(0, 0, 0, 0.35))
	var r := Rect2(212, 6, 102, ITEMS.size() * 14 + 10)
	PSUI.panel(self, r)
	for i in ITEMS.size():
		var p := r.position + Vector2(16, 6 + i * 14)
		var dim := false
		if ITEMS[i] == "Chronik" and not game.flag("prof_auftrag"):
			dim = true
		if ITEMS[i] == "Team" and game.team.is_empty():
			dim = true
		if i == sel:
			PSUI.highlight(self, Rect2(r.position.x + 3, p.y - 2, r.size.x - 6, 13))
			PSUI.text_plain(self, p - Vector2(10, 0), "▶", PSUI.ACCENT)
		PSUI.text(self, p, ITEMS[i], PSUI.DIM if dim else (PSUI.TEXT if i == sel else PSUI.DIM.lightened(0.2)))
	var ir := Rect2(6, 6, 150, 66)
	PSUI.panel(self, ir)
	PSUI.text(self, ir.position + Vector2(8, 5), game.player_name, PSUI.ACCENT)
	PSUI.text(self, ir.position + Vector2(8, 18), "Muscheln: %d" % game.money, PSUI.TEXT)
	PSUI.text(self, ir.position + Vector2(8, 30), "Chronik: %d gesehen, %d gebannt" % [game.seen.size(), game.caught.size()], PSUI.TEXT)
	PSUI.text(self, ir.position + Vector2(8, 42), "Tafelstücke: %d / 8" % game.fragments.size(), PSUI.TEXT)
	PSUI.text(self, ir.position + Vector2(8, 54), "Spielzeit: %s" % PSSave.play_time_text(game.playtime), PSUI.DIM)
	var cr := Rect2(6, 76, 92, 18)
	PSUI.panel(self, cr)
	var ph := game.phase_for(outdoors)
	PSUI.phase_icon(self, cr.position + Vector2(6, 5), ph)
	PSUI.text(self, cr.position + Vector2(18, 4), PSDefs.clock_text(game.minute) + "  " + String(PSDefs.PHASE_NAMES[ph]), PSUI.TEXT)


func _draw_powers() -> void:
	draw_rect(Rect2(0, 0, 320, 200), Color8(14, 26, 20))
	PSUI.text(self, Vector2(10, 6), "Feldkräfte", PSUI.ACCENT)
	PSUI.text(self, Vector2(310, 6), "Gelernt von den Steinzeit-Geistern", PSUI.DIM, PSText.Align.RIGHT)
	var y := 24.0
	for p: String in PSGame.FIELD_POWERS:
		var has := game.powers.has(p)
		var r := Rect2(6, y, 308, 26)
		PSUI.panel(self, r, PSUI.PANEL_LIGHT if has else PSUI.PANEL)
		PSUI.text(self, r.position + Vector2(8, 4), String(PSGame.POWER_NAMES[p]) if has else "???", PSUI.ACCENT if has else PSUI.DIM)
		PSUI.text(self, r.position + Vector2(8, 14), String(PSGame.POWER_TEXT[p]) if has else "Noch nicht gelernt.", PSUI.TEXT if has else PSUI.DIM)
		y += 28
	PSUI.text(self, Vector2(310, 190), "B: Zurück", PSUI.DIM, PSText.Align.RIGHT)


func _draw_help() -> void:
	draw_rect(Rect2(0, 0, 320, 200), Color8(14, 26, 20))
	PSUI.text(self, Vector2(10, 6), "Steuerung", PSUI.ACCENT)
	var rows := [
		["Steuerkreuz / L-Stick", "Gehen, in Menüs wählen"],
		["B halten", "Rennen"],
		["A", "Ansprechen, untersuchen, bestätigen"],
		["B", "Zurück, Text weiter"],
		["X / Start", "Menü"],
		["L1 / R1", "Reiter wechseln (Beutel, Bericht)"],
		["Wasser, Felsen, Wände", "Mit Feldkräften einfach hineingehen bzw. A"],
		["Tastatur", "Pfeile, Enter = A, Esc = B, Tab = Menü"],
	]
	for i in rows.size():
		var y := 24 + i * 19
		PSUI.panel(self, Rect2(6, y, 308, 17))
		PSUI.text(self, Vector2(12, y + 4), String(rows[i][0]), PSUI.GOLD)
		PSUI.text(self, Vector2(118, y + 4), String(rows[i][1]), PSUI.TEXT)
	PSUI.text(self, Vector2(310, 188), "B: Zurück", PSUI.DIM, PSText.Align.RIGHT)
