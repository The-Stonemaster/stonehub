class_name PSTitleScreen
extends PSScreen
## Titelbild von Pokestein: Schriftzug aus Stein, Wesen ziehen vorbei. Menü: Weiterspielen, Neues Spiel, Laden,
## Steuerung, Hauptmenü. Spielstand-Liste (3 Plätze, X löscht), Rückfragen mit ruhender Liste.
## Danach für ein neues Spiel: Begrüßung, Figur wählen, Namen eingeben.
## Ergebnis: {"action": "continue"/"new"/"load"/"help"/"quit", "slot": n, "name": s, "figure": i}

const LETTERS := [
	"ABCDEFGHIJKLM", "NOPQRSTUVWXYZ", "abcdefghijklm", "nopqrstuvwxyz", "ÄÖÜäöüß-'. ",
]
const MAX_NAME := 10

var state := "menu"
var items: Array[String] = []
var sel := 0
var slots: Array[Dictionary] = []
var slot_mode := "new"
var slot_sel := 0
var confirm := ""
var confirm_sel := 1
var name_text := ""
var grid := Vector2i.ZERO
var figure := 0
var t := 0.0
var intro_lines: Array[String] = []
var intro_i := 0
var parade: Array = []
static var _logo: ImageTexture


func open_title() -> void:
	state = "menu"
	slots = PSSave.list_slots()
	items.clear()
	if PSSave.newest_slot() > 0:
		items.append("Weiterspielen")
	items.append_array(["Neues Spiel", "Laden", "Steuerung", "Hauptmenü"])
	sel = 0
	confirm = ""
	_make_parade()
	open_screen()


func _make_parade() -> void:
	parade.clear()
	var pool := ["moosruessel", "glimmigel", "bibbel", "spaetzle", "murmli", "menhirchen", "funkhoernchen", "quarzkitz", "flint", "wollni", "irrlicht", "knipser"]
	for k in 5:
		parade.append({"sp": pool[(k * 5 + int(Time.get_unix_time_from_system()) / 60) % pool.size()], "x": 340.0 + k * 78.0, "ph": k * 1.3})


static func logo() -> ImageTexture:
	if _logo != null:
		return _logo
	PSFont.ensure()
	var text := "POKESTEIN"
	var sc := 3
	var w := (PSFont.width(text) + 4) * sc + 8
	var h := 9 * sc + 10
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var atlas := PSFont.atlas.get_image()
	var x0 := 4
	for ch in text:
		var r := PSFont.region(ch)
		for gy in int(r.size.y):
			for gx in int(r.size.x):
				if atlas.get_pixel(int(r.position.x) + gx, int(r.position.y) + gy).a > 0.0:
					for yy in sc:
						for xx in sc:
							var py := 4 + gy * sc + yy
							var shade := 1.0 - float(gy * sc + yy) / (7.0 * sc) * 0.45
							var c := Color8(214, 196, 160) * shade
							if PSArtTiles.hsh(x0 + gx * sc + xx, py, 5) > 0.86:
								c = c.darkened(0.12)
							c.a = 1.0
							img.set_pixel(x0 + gx * sc + xx, py, c)
		x0 += (int(r.size.x) + 1) * sc
	var out := img.duplicate() as Image
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.0:
				continue
			var near := false
			for k in 8:
				var dx: int = [1, -1, 0, 0, 1, 1, -1, -1][k]
				var dy: int = [0, 0, 1, -1, 1, -1, 1, -1][k]
				var xx2 := x + dx
				var yy2 := y + dy
				if xx2 >= 0 and yy2 >= 0 and xx2 < w and yy2 < h and img.get_pixel(xx2, yy2).a > 0.0:
					near = true
					break
			if near:
				out.set_pixel(x, y, Color8(54, 40, 32))
	for y in h:
		for x in w:
			if out.get_pixel(x, y).a == 0.0 and y > 0 and x > 0 and out.get_pixel(x - 1, y - 1).a > 0.0 and img.get_pixel(x - 1, y - 1).a > 0.0:
				out.set_pixel(x, y, Color8(110, 60, 40))
	_logo = ImageTexture.create_from_image(out)
	return _logo


func _process(delta: float) -> void:
	t += delta
	for p: Dictionary in parade:
		p["x"] = float(p["x"]) - delta * 18.0
		if float(p["x"]) < -60.0:
			p["x"] = float(p["x"]) + 5 * 78.0
	queue_redraw()
	if not active:
		return
	match state:
		"menu":
			_input_menu(delta)
		"slots":
			_input_slots(delta)
		"intro":
			if pressed("sh_accept") or pressed("sh_back"):
				snd("ps_text")
				intro_i += 1
				if intro_i >= intro_lines.size():
					state = "figure"
		"figure":
			if nav("sh_left", delta) or nav("sh_right", delta):
				figure = 1 - figure
				snd("ps_menu_move")
			elif pressed("sh_accept"):
				snd("ps_menu_accept")
				state = "name"
				name_text = ""
				grid = Vector2i.ZERO
		"name":
			_input_name(delta)


func _input_menu(delta: float) -> void:
	if confirm != "":
		return
	if nav("sh_up", delta):
		sel = (sel - 1 + items.size()) % items.size()
		snd("ps_menu_move")
	elif nav("sh_down", delta):
		sel = (sel + 1) % items.size()
		snd("ps_menu_move")
	elif pressed("sh_back"):
		snd("ps_menu_back")
		close_screen({"action": "quit"})
	elif pressed("sh_accept"):
		snd("ps_menu_accept")
		match items[sel]:
			"Weiterspielen":
				close_screen({"action": "continue", "slot": PSSave.newest_slot()})
			"Neues Spiel":
				slot_mode = "new"
				_open_slots()
			"Laden":
				slot_mode = "load"
				_open_slots()
			"Steuerung":
				close_screen({"action": "help"})
			"Hauptmenü":
				close_screen({"action": "quit"})


func _open_slots() -> void:
	slots = PSSave.list_slots()
	state = "slots"
	slot_sel = 0
	confirm = ""
	if slot_mode == "new":
		for i in slots.size():
			if not slots[i]["exists"]:
				slot_sel = i
				break


func _input_slots(delta: float) -> void:
	if confirm != "":
		if nav("sh_up", delta) or nav("sh_down", delta):
			confirm_sel = 1 - confirm_sel
			snd("ps_menu_move")
		elif pressed("sh_back"):
			confirm = ""
			snd("ps_menu_back")
		elif pressed("sh_accept"):
			snd("ps_menu_accept")
			var c := confirm
			confirm = ""
			if confirm_sel == 0:
				if c == "delete":
					PSSave.delete_slot(slot_sel + 1)
					slots = PSSave.list_slots()
				elif c == "overwrite":
					_start_new()
		return
	if nav("sh_up", delta):
		slot_sel = (slot_sel + 2) % 3
		snd("ps_menu_move")
	elif nav("sh_down", delta):
		slot_sel = (slot_sel + 1) % 3
		snd("ps_menu_move")
	elif pressed("sh_back"):
		snd("ps_menu_back")
		state = "menu"
	elif pressed("ps_x") and slots[slot_sel]["exists"]:
		snd("ps_menu_accept")
		confirm = "delete"
		confirm_sel = 1
	elif pressed("sh_accept"):
		var e: Dictionary = slots[slot_sel]
		if slot_mode == "load":
			if e["ok"]:
				snd("ps_menu_accept")
				close_screen({"action": "load", "slot": slot_sel + 1})
			else:
				snd("ps_bump")
		else:
			snd("ps_menu_accept")
			if e["exists"]:
				confirm = "overwrite"
				confirm_sel = 1
			else:
				_start_new()


func _start_new() -> void:
	state = "intro"
	intro_i = 0
	intro_lines.assign([
		"Willkommen in Felsmark! Ich bin Ilse Feldspat, Professorin für Urgeschichte.",
		"In unserer Welt leben Menschen und Wesen Seite an Seite. Wie lange schon, das weiß niemand genau.",
		"Doch vor drei Wochen haben wir einen Stein gefunden, der alles verändern könnte …",
		"Aber genug von mir. Erzähl mir von dir!",
	])
	figure = 0


func _input_name(delta: float) -> void:
	var rows := LETTERS.size() + 1
	if nav("sh_up", delta):
		grid.y = (grid.y - 1 + rows) % rows
		snd("ps_menu_move")
	elif nav("sh_down", delta):
		grid.y = (grid.y + 1) % rows
		snd("ps_menu_move")
	elif nav("sh_left", delta):
		grid.x = (grid.x - 1 + _row_len(grid.y)) % _row_len(grid.y)
		snd("ps_menu_move")
	elif nav("sh_right", delta):
		grid.x = (grid.x + 1) % _row_len(grid.y)
		snd("ps_menu_move")
	elif pressed("sh_back"):
		if name_text.length() > 0:
			name_text = name_text.substr(0, name_text.length() - 1)
			snd("ps_menu_back")
		else:
			state = "figure"
			snd("ps_menu_back")
	elif pressed("ps_start"):
		_finish_name()
	elif pressed("sh_accept"):
		if grid.y == LETTERS.size():
			if grid.x == 0:
				if name_text.length() > 0:
					name_text = name_text.substr(0, name_text.length() - 1)
				snd("ps_menu_back")
			else:
				_finish_name()
		elif name_text.length() < MAX_NAME:
			var row: String = LETTERS[grid.y]
			name_text += row[grid.x]
			snd("ps_menu_move")
		else:
			snd("ps_bump")
	grid.x = clampi(grid.x, 0, _row_len(grid.y) - 1)


func _row_len(r: int) -> int:
	return 2 if r == LETTERS.size() else String(LETTERS[r]).length()


func _finish_name() -> void:
	var n := name_text.strip_edges()
	if n == "":
		n = "Mika" if figure == 0 else "Rike"
	snd("ps_menu_accept")
	close_screen({"action": "new", "slot": slot_sel + 1, "name": n, "figure": figure})


# --- Zeichnen ------------------------------------------------------------------------------------------------

func _draw() -> void:
	if not visible:
		return
	var top := Color8(28, 44, 70)
	var bot := Color8(196, 170, 120)
	for y in 25:
		draw_rect(Rect2(0, y * 6, 320, 6), top.lerp(Color8(236, 170, 110), float(y) / 25.0))
	draw_rect(Rect2(0, 150, 320, 50), bot.darkened(0.25))
	for x in 64:
		var hgt := 10.0 + sin(x * 0.35) * 5.0 + sin(x * 0.11) * 8.0
		draw_rect(Rect2(x * 5, 150 - hgt, 5, hgt), Color8(110, 92, 74))
	for k in 5:
		var mx := 30.0 + k * 64.0
		draw_rect(Rect2(mx, 118, 9, 34), Color8(150, 136, 116))
		draw_rect(Rect2(mx + 1, 116, 7, 3), Color8(170, 156, 134))
		draw_rect(Rect2(mx + 6, 120, 3, 30), Color8(120, 106, 90))
	for p: Dictionary in parade:
		var bob := roundf(absf(sin(t * 4.0 + float(p["ph"]))) * 2.0)
		draw_texture(PSArtMons.sprite(String(p["sp"])), Vector2(roundf(float(p["x"])), 102 - bob))
	var lg := logo()
	draw_texture(lg, Vector2(160 - lg.get_width() / 2, 14))
	PSUI.text(self, Vector2(160, 52), "Die Spur der ersten Trainer", PSUI.GOLD, PSText.Align.CENTER)
	match state:
		"menu":
			_draw_menu()
		"slots":
			_draw_slots()
		"intro":
			_draw_intro()
		"figure":
			_draw_figure()
		"name":
			_draw_name()


func _draw_menu() -> void:
	var r := Rect2(108, 70, 104, items.size() * 14 + 10)
	PSUI.panel(self, r)
	for i in items.size():
		var p := r.position + Vector2(18, 6 + i * 14)
		if i == sel:
			PSUI.highlight(self, Rect2(r.position.x + 3, p.y - 2, r.size.x - 6, 13))
			PSUI.text_plain(self, p - Vector2(11, 0), "▶", PSUI.ACCENT)
		PSUI.text(self, p, items[i], PSUI.TEXT if i == sel else PSUI.DIM)
	PSUI.text(self, Vector2(316, 190), "v" + GCSave.game_version(), Color(1, 1, 1, 0.35), PSText.Align.RIGHT)


func _draw_slots() -> void:
	var r := Rect2(30, 66, 260, 112)
	PSUI.panel(self, r)
	PSUI.text(self, r.position + Vector2(8, 5), "Neues Spiel – Platz wählen" if slot_mode == "new" else "Spielstand laden", PSUI.ACCENT)
	for i in 3:
		var e: Dictionary = slots[i]
		var y := r.position.y + 20 + i * 28
		var sr := Rect2(r.position.x + 6, y, r.size.x - 12, 26)
		if i == slot_sel:
			PSUI.highlight(self, sr)
		PSUI.text(self, sr.position + Vector2(8, 3), "Platz %d" % (i + 1), PSUI.GOLD)
		if e["ok"]:
			PSUI.text(self, sr.position + Vector2(56, 3), "%s · %s" % [e["spieler"], e["name"]], PSUI.TEXT)
			PSUI.text(self, sr.position + Vector2(56, 14), "%s · Tafel %d/8 · Chronik %d · %s" % [e["ort"], e["tafel"], e["chronik"], PSSave.play_time_text(float(e["zeit"]))], PSUI.DIM)
		else:
			PSUI.text(self, sr.position + Vector2(56, 8), String(e["name"]), PSUI.DIM)
	PSUI.text(self, r.position + Vector2(r.size.x - 8, r.size.y - 12), "X: Löschen  B: Zurück", PSUI.DIM, PSText.Align.RIGHT)
	if confirm != "":
		var cr := Rect2(90, 120, 140, 50)
		PSUI.panel(self, cr, PSUI.PANEL_LIGHT, PSUI.ACCENT)
		PSUI.text(self, cr.position + Vector2(70, 5), "Platz %d %s?" % [slot_sel + 1, "löschen" if confirm == "delete" else "überschreiben"], PSUI.TEXT, PSText.Align.CENTER)
		for i in 2:
			var p := cr.position + Vector2(56, 19 + i * 13)
			if confirm_sel == i:
				PSUI.highlight(self, Rect2(cr.position.x + 40, p.y - 2, 60, 12))
				PSUI.text_plain(self, p - Vector2(10, 0), "▶", PSUI.ACCENT)
			PSUI.text(self, p, ["Ja", "Nein"][i], PSUI.TEXT if confirm_sel == i else PSUI.DIM)


func _draw_intro() -> void:
	draw_rect(Rect2(0, 0, 320, 200), Color(0, 0, 0, 0.55))
	var rg := PSArtChars.region("prof", "s", 0)
	draw_texture_rect_region(PSArtChars.atlas, Rect2(144, 50, 32, 48), rg)
	var line := intro_lines[mini(intro_i, intro_lines.size() - 1)]
	PSUI.panel(self, Rect2(4, 148, 312, 48))
	var lines := PSFont.wrap(line, 296)
	for i in mini(lines.size(), 3):
		PSUI.text(self, Vector2(12, 154 + i * 13), lines[i])
	PSUI.text_plain(self, Vector2(304, 184), "▼", PSUI.ACCENT)


func _draw_figure() -> void:
	draw_rect(Rect2(0, 0, 320, 200), Color(0, 0, 0, 0.55))
	PSUI.panel(self, Rect2(60, 62, 200, 112))
	PSUI.text(self, Vector2(160, 68), "Wie siehst du aus?", PSUI.ACCENT, PSText.Align.CENTER)
	for i in 2:
		var x := 100 + i * 90
		var rg := PSArtChars.region(["held_a", "held_b"][i], "s", int(t * 3.0) % 3 if i == figure else 0)
		if i == figure:
			PSUI.highlight(self, Rect2(x - 12, 84, 56, 76))
		draw_texture_rect_region(PSArtChars.atlas, Rect2(x, 88, 32, 48), rg)
	PSUI.text(self, Vector2(160, 162), "Links/Rechts wählen · A: Weiter", PSUI.DIM, PSText.Align.CENTER)


func _draw_name() -> void:
	draw_rect(Rect2(0, 0, 320, 200), Color(0, 0, 0, 0.6))
	PSUI.panel(self, Rect2(20, 62, 280, 132))
	PSUI.text(self, Vector2(30, 68), "Und wie heißt du?", PSUI.ACCENT)
	var rg := PSArtChars.region(["held_a", "held_b"][figure], "s", 0)
	draw_texture_rect_region(PSArtChars.atlas, Rect2(30, 80, 16, 24), rg)
	PSUI.panel(self, Rect2(52, 82, 140, 16), PSUI.PANEL_LIGHT)
	var shown := name_text + ("_" if fmod(t, 0.8) < 0.5 and name_text.length() < MAX_NAME else "")
	PSUI.text(self, Vector2(58, 86), shown, PSUI.TEXT)
	PSUI.text(self, Vector2(290, 86), "%d/%d" % [name_text.length(), MAX_NAME], PSUI.DIM, PSText.Align.RIGHT)
	for r in LETTERS.size():
		var row: String = LETTERS[r]
		for c in row.length():
			var p := Vector2(40 + c * 18, 106 + r * 13)
			if grid == Vector2i(c, r):
				PSUI.highlight(self, Rect2(p.x - 4, p.y - 2, 15, 12))
			var chs := row[c] if row[c] != " " else "␣"
			if chs == "␣":
				PSUI.text(self, p, "_", PSUI.DIM)
			else:
				PSUI.text(self, p, chs, PSUI.TEXT if grid == Vector2i(c, r) else PSUI.DIM.lightened(0.2))
	var br := LETTERS.size()
	for c in 2:
		var p2 := Vector2(60 + c * 120, 106 + br * 13 + 2)
		if grid == Vector2i(c, br):
			PSUI.highlight(self, Rect2(p2.x - 6, p2.y - 2, 76, 12))
		PSUI.text(self, p2, ["Löschen", "Fertig"][c], PSUI.GOLD if grid == Vector2i(c, br) else PSUI.DIM)
	PSUI.text(self, Vector2(290, 182), "B: Löschen · Start: Fertig", PSUI.DIM, PSText.Align.RIGHT)
