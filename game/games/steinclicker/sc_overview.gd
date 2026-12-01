class_name SCOverview
extends Control
## Übersicht (Select): Reiter „Erfolge“ (Raster aller Erfolge mit Beschreibung), „Statistik“ und „Urgestein“
## (neues Zeitalter beginnen, Erbe kaufen). LB/RB wechseln den Reiter, B schließt.

signal closed
signal new_era_requested

const TABS := ["Erfolge", "Statistik", "Urgestein"]
const PANEL := Rect2(56, 34, 1168, 732)
const GRID_POS := Vector2(176, 150)
const COLS := 16
const CELL := 58.0
const LIST_POS := Vector2(120, 330)
const ROW_H := 38.0
const REPEAT_DELAY := 0.3
const REPEAT_RATE := 0.08

var game: SCGame
var tab := 0
var ach_index := 0
var era_index := 0
var active := false
var font: Font
var hints: HBoxContainer
var _dir := Vector2i.ZERO
var _t := 0.0
var _next := 0.0
var _opened := -1


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font
	visible = false
	hints = SCUi.hints([["LB/RB", "Reiter"], ["A", "Auswählen"], ["B", "Zurück"]], 16)
	SCUi.place(self, hints, Vector2(PANEL.position.x + 36, PANEL.end.y - 48))


func open(start_tab := 0) -> void:
	tab = start_tab
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_dir = _current_dir()
	queue_redraw()


func close() -> void:
	active = false
	visible = false


func _current_dir() -> Vector2i:
	var d := Vector2i.ZERO
	if Input.is_action_pressed("sh_up"):
		d.y -= 1
	if Input.is_action_pressed("sh_down"):
		d.y += 1
	if Input.is_action_pressed("sh_left"):
		d.x -= 1
	if Input.is_action_pressed("sh_right"):
		d.x += 1
	return d


func _poll(delta: float) -> Vector2i:
	var d := _current_dir()
	if d != _dir:
		_dir = d
		_t = 0.0
		_next = REPEAT_DELAY
		return d
	if d == Vector2i.ZERO:
		return d
	_t += delta
	if _t >= _next:
		_next += REPEAT_RATE
		return d
	return Vector2i.ZERO


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var d := _poll(delta)
	if d != Vector2i.ZERO:
		_move(d)
	if Input.is_action_just_pressed("sh_tab_prev"):
		set_tab(tab - 1)
	elif Input.is_action_just_pressed("sh_tab_next"):
		set_tab(tab + 1)
	elif Input.is_action_just_pressed("sh_accept"):
		_accept()
	elif Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sc_select"):
		StonehubSound.play("sc_menu_back", -2.0)
		closed.emit()


func set_tab(t: int) -> void:
	var n := posmod(t, TABS.size())
	if n != tab:
		tab = n
		StonehubSound.play("sc_menu_move", -3.0)
		queue_redraw()


func _move(d: Vector2i) -> void:
	match tab:
		0:
			var n := SCDefs.ACHIEVEMENTS.size()
			var i := ach_index
			if d.x != 0:
				i = clampi(i + d.x, 0, n - 1)
			if d.y != 0:
				var j := i + d.y * COLS
				if j >= 0 and j < n:
					i = j
			if i != ach_index:
				ach_index = i
				StonehubSound.play("sc_menu_move", -4.0)
		2:
			var j := clampi(era_index + d.y, 0, SCDefs.ERBE.size())
			if j != era_index:
				era_index = j
				StonehubSound.play("sc_menu_move", -4.0)
		1:
			if d.x != 0:
				set_tab(tab + d.x)
	queue_redraw()


func _accept() -> void:
	if tab != 2:
		return
	if era_index == 0:
		StonehubSound.play("sc_menu_accept", -2.0)
		new_era_requested.emit()
		return
	var key: String = SCDefs.ERBE[era_index - 1][0]
	if game.buy_erbe(key):
		StonehubSound.play("sc_prestige_buy", -2.0)
	else:
		StonehubSound.play("sc_error", -4.0)
	queue_redraw()


## Antippen / Mausklick in der Übersicht
func tap(p: Vector2) -> void:
	for i in TABS.size():
		if _tab_rect(i).has_point(p):
			set_tab(i)
			return
	if not PANEL.has_point(p):
		closed.emit()
		return
	match tab:
		0:
			var c := int((p.x - GRID_POS.x) / CELL)
			var r := int((p.y - GRID_POS.y) / CELL)
			if p.x >= GRID_POS.x and p.y >= GRID_POS.y and c < COLS:
				var i := r * COLS + c
				if i < SCDefs.ACHIEVEMENTS.size():
					ach_index = i
					StonehubSound.play("sc_menu_move", -4.0)
		2:
			var r := int(floorf((p.y - LIST_POS.y) / ROW_H))
			if p.y >= LIST_POS.y and r >= 0 and r <= SCDefs.ERBE.size() and p.x >= LIST_POS.x and p.x <= PANEL.end.x - 60:
				if r == era_index:
					_accept()
				else:
					era_index = r
					StonehubSound.play("sc_menu_move", -4.0)
	queue_redraw()


func _tab_rect(i: int) -> Rect2:
	return Rect2(PANEL.position.x + 36 + i * 190, PANEL.position.y + 22, 176, 46)


func _draw() -> void:
	if game == null:
		return
	draw_rect(Rect2(0, 0, 1280, 800), Color(0.01, 0.02, 0.03, 0.7))
	draw_style_box(SCArt.box(Color(0.03, 0.05, 0.08, 0.97), Color(StonehubStyle.ACCENT, 0.35), 14, 2), PANEL)
	for i in TABS.size():
		var r := _tab_rect(i)
		var on := i == tab
		if on:
			draw_style_box(SCArt.box(Color(StonehubStyle.ACCENT, 0.16), StonehubStyle.ACCENT, 10, 2), r)
		draw_string(font, r.position + Vector2(0, 32), TABS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24,
			StonehubStyle.TEXT if on else StonehubStyle.TEXT_DIM)
	draw_line(Vector2(PANEL.position.x + 30, PANEL.position.y + 80), Vector2(PANEL.end.x - 30, PANEL.position.y + 80), Color(1, 1, 1, 0.1), 1.0)
	match tab:
		0:
			_draw_achievements()
		1:
			_draw_stats()
		2:
			_draw_prestige()


func _ach_icon(a: Dictionary) -> String:
	match str(a["kind"]):
		"geb":
			return str(SCDefs.BUILDINGS[int(a["b"])]["key"])
		"gold":
			return "gold"
		"klicks", "hand", "schnell", "ohneklick":
			return "hammer"
		"zeitalter", "alle":
			return "urgestein"
		"upgrades":
			return "meissel"
	return "sorte"


func _draw_achievements() -> void:
	var n := SCDefs.ACHIEVEMENTS.size()
	var got := game.achievements.size()
	var rate := SCDefs.ACH_BONUS * (2.0 if game.erbe.has("e_ruhm") else 1.0)
	draw_string(font, Vector2(GRID_POS.x, 132), "%d von %d Erfolgen · +%s Steine/s" % [got, n, SCDefs.fmt_pct(rate * got)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 19, StonehubStyle.TEXT_DIM)
	for i in n:
		var a: Dictionary = SCDefs.ACHIEVEMENTS[i]
		var r := Rect2(GRID_POS + Vector2((i % COLS) * CELL, (i / COLS) * CELL), Vector2(CELL - 6, CELL - 6))
		var done := game.achievements.has(a["key"])
		draw_style_box(SCArt.box(Color(0.06, 0.08, 0.11, 0.95), Color(SCUi.GOLD, 0.8) if done else Color(1, 1, 1, 0.08), 8, 2 if done else 1), r)
		if done:
			SCArt.draw_icon(self, _ach_icon(a), r.grow(-5), Color8(150, 160, 175))
		else:
			draw_string(font, r.position + Vector2(0, 36), "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color(1, 1, 1, 0.18))
		if i == ach_index:
			draw_style_box(SCArt.box(Color(0, 0, 0, 0), StonehubStyle.ACCENT, 10, 3), r.grow(3))
	var a: Dictionary = SCDefs.ACHIEVEMENTS[ach_index]
	var done := game.achievements.has(a["key"])
	var y := GRID_POS.y + ceilf(n / float(COLS)) * CELL + 34
	draw_string(font, Vector2(GRID_POS.x, y), str(a["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, SCUi.GOLD if done else StonehubStyle.TEXT)
	draw_string(font, Vector2(GRID_POS.x, y + 32), str(a["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 900, 19, StonehubStyle.TEXT)
	draw_string(font, Vector2(GRID_POS.x, y + 60), "Erreicht" if done else "Noch offen", HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
		StonehubStyle.ACCENT if done else StonehubStyle.TEXT_DIM)


func _draw_stats() -> void:
	var g := game
	var left := [
		["Steine", SCDefs.fmt(g.stones)],
		["Gesammelt in diesem Zeitalter", SCDefs.fmt(g.era_earned)],
		["Gesammelt insgesamt", SCDefs.fmt(g.all_time)],
		["Steine je Sekunde", SCDefs.fmt(g.cps, 1)],
		["Ein Klopfer bringt", SCDefs.fmt(g.click_value(), 1)],
		["Gebäude", SCDefs.fmt(_sum(g.owned))],
		["Upgrades", "%d von %d" % [g.bought.size(), SCDefs.UPGRADES.size()]],
		["Faktor aller Boni", "× " + SCDefs.fmt(g.global_mult, 2) if g.global_mult < 1000 else SCDefs.fmt(g.global_mult)],
	]
	var right := [
		["Geklopft (Zeitalter / insgesamt)", "%s / %s" % [SCDefs.fmt(g.clicks_era), SCDefs.fmt(g.clicks_total)]],
		["Von Hand (Zeitalter / insgesamt)", "%s / %s" % [SCDefs.fmt(g.hand_era), SCDefs.fmt(g.hand_total)]],
		["Goldsteine (Zeitalter / insgesamt)", "%d / %d" % [g.gold_era, g.gold_total]],
		["Offline-Ertrag insgesamt", SCDefs.fmt(g.offline_total)],
		["Offline-Ertrag", SCDefs.fmt_pct(g.offline_rate()) + " der Steine/s"],
		["Spielzeit (Zeitalter)", SCDefs.fmt_duration(g.time_era)],
		["Spielzeit insgesamt", SCDefs.fmt_duration(g.time_total)],
		["Neue Zeitalter", str(g.eras)],
	]
	for i in left.size():
		var y := 150 + i * 62
		draw_string(font, Vector2(120, y), left[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, StonehubStyle.TEXT_DIM)
		draw_string(font, Vector2(120, y + 28), left[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, StonehubStyle.TEXT)
	for i in right.size():
		var y := 150 + i * 62
		draw_string(font, Vector2(660, y), right[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, StonehubStyle.TEXT_DIM)
		draw_string(font, Vector2(660, y + 28), right[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, StonehubStyle.TEXT)


func _sum(a: PackedInt32Array) -> float:
	var s := 0
	for v in a:
		s += v
	return float(s)


func _draw_prestige() -> void:
	var g := game
	SCArt.draw_icon(self, "urgestein", Rect2(120, 128, 72, 72))
	draw_string(font, Vector2(214, 160), "%s Urgestein" % SCDefs.fmt(g.urgestein), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color8(200, 170, 255))
	draw_string(font, Vector2(214, 192), "Stufe %s · +%s Steine/s" % [SCDefs.fmt(g.prestige), SCDefs.fmt_pct(SCDefs.PRESTIGE_BONUS * g.prestige)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 19, StonehubStyle.TEXT_DIM)
	var gain := g.prestige_gain()
	draw_string(font, Vector2(660, 160), "Neues Zeitalter jetzt: +%s Urgestein" % SCDefs.fmt(gain), HORIZONTAL_ALIGNMENT_LEFT, -1, 21,
		SCUi.GOLD if gain > 0 else StonehubStyle.TEXT_DIM)
	draw_string(font, Vector2(660, 190), "Nächste Stufe in %s Steinen" % SCDefs.fmt(g.prestige_next_missing()), HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
		StonehubStyle.TEXT_DIM)
	draw_multiline_string(font, Vector2(120, 236), "Ein neues Zeitalter setzt Steine, Gebäude und Upgrades zurück. Dafür gibt es Urgestein: jede Stufe bringt dauerhaft +1 % Steine/s, und mit Urgestein kaufst du Erbe, das in jedem Zeitalter bleibt. Erfolge bleiben erhalten.",
		HORIZONTAL_ALIGNMENT_LEFT, 1040, 17, 3, StonehubStyle.TEXT_DIM)
	for i in SCDefs.ERBE.size() + 1:
		var r := Rect2(LIST_POS + Vector2(0, i * ROW_H), Vector2(PANEL.end.x - 60 - LIST_POS.x, ROW_H - 4))
		if i == era_index:
			draw_style_box(SCArt.box(Color(StonehubStyle.ACCENT, 0.16), StonehubStyle.ACCENT, 8, 2), r)
		if i == 0:
			draw_string(font, r.position + Vector2(14, 25), "Neues Zeitalter beginnen", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, SCUi.GOLD)
			draw_string(font, r.position + Vector2(0, 25), "+%s Urgestein" % SCDefs.fmt(gain), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14, 18,
				SCUi.GOLD if gain > 0 else StonehubStyle.TEXT_DIM)
			continue
		var e: Array = SCDefs.ERBE[i - 1]
		var have: bool = g.erbe.has(e[0])
		var need_ok: bool = str(e[3]) == "" or g.erbe.has(e[3])
		var col := StonehubStyle.TEXT if not have else StonehubStyle.ACCENT
		draw_string(font, r.position + Vector2(14, 25), str(e[1]), HORIZONTAL_ALIGNMENT_LEFT, 220, 19, col)
		draw_string(font, r.position + Vector2(240, 25), str(e[4]), HORIZONTAL_ALIGNMENT_LEFT, 640, 16, StonehubStyle.TEXT_DIM)
		var right := ""
		var rcol := StonehubStyle.TEXT_DIM
		if have:
			right = "gekauft"
			rcol = StonehubStyle.ACCENT
		elif not need_ok:
			right = "erst „%s“" % SCDefs.ERBE_BY_KEY[e[3]]["name"]
		else:
			right = "%d Urgestein" % int(e[2])
			rcol = Color8(200, 170, 255) if g.urgestein >= int(e[2]) else SCShop.BAD_COL
		draw_string(font, r.position + Vector2(0, 25), right, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14, 17, rcol)
