class_name CSScore
extends Control
## Punktetabelle (Ansicht-Taste / Tab halten, und am Matchende): beide Teams mit Abschüssen,
## Vorlagen, Toden, Geld (nur eigenes Team) und der Verlauf der Runden.

const W := 860.0

var match_ref: CSMatch
var viewer: CSAgent
var title := ""
var _font: Font


func setup(m: CSMatch, v: CSAgent) -> void:
	match_ref = m
	viewer = v
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visible = false


func _process(_d: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var m := match_ref
	var x := (size.x - W) / 2.0
	var y := 96.0
	var h := 560.0
	_panel(Rect2(x, y, W, h), Color(0.03, 0.06, 0.04, 0.9), Color(StonehubStyle.ACCENT, 0.4))
	var my := viewer.team
	var head := title if title != "" else "Punktetabelle"
	draw_string(_font, Vector2(x + 30, y + 46), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, CSUi.TEXT)
	var sc := "%d : %d" % [m.score[0], m.score[1]]
	draw_string(_font, Vector2(x + W - 220, y + 46), sc, HORIZONTAL_ALIGNMENT_RIGHT, 190, 32, CSUi.TEXT)
	draw_string(_font, Vector2(x + 30, y + 74), "Runde %d von höchstens %d · Sieg mit %d Runden · Schwierigkeit %s" % [
		mini(m.round_no, CSMatch.MAX_ROUNDS), CSMatch.MAX_ROUNDS, CSMatch.WIN_ROUNDS, CSBot.LEVELS[m.difficulty]["name"]],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CSUi.DIM)
	var yy := y + 100.0
	for squad in [0, 1]:
		var side: int = m.side[squad]
		var col := CSTeam.color(side)
		draw_rect(Rect2(x + 24, yy, W - 48, 30), Color(col.darkened(0.55), 0.85))
		draw_string(_font, Vector2(x + 36, yy + 22), "%s  (%s)" % [CSTeam.NAMES[side], "dein Team" if squad == 0 else "Gegner"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 19, col.lightened(0.25))
		var cols := ["Geld", "K", "A", "T"]
		var cx := [x + W - 330, x + W - 200, x + W - 140, x + W - 80]
		for k in cols.size():
			draw_string(_font, Vector2(cx[k], yy + 22), cols[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.7))
		yy += 38.0
		for a in m.agents:
			if m.squad_of(a) != squad:
				continue
			var tc := CSUi.TEXT if a.alive else CSUi.DIM
			if a == viewer:
				draw_rect(Rect2(x + 24, yy - 4, W - 48, 34), Color(1, 1, 1, 0.06))
			var nm := a.display_name + ("  (Bot)" if a.is_bot else "")
			draw_string(_font, Vector2(x + 40, yy + 21), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, tc)
			var tags := ""
			if not a.alive:
				tags = "†"
			elif a.has_bomb and squad == 0:
				tags = "Bombe"
			elif a.has_kit and squad == 0:
				tags = "Entschärfer"
			draw_string(_font, Vector2(x + 300, yy + 21), tags, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CSUi.RED if tags == "Bombe" else CSUi.DIM)
			if squad == 0:
				draw_string(_font, Vector2(cx[0], yy + 21), CSUi.money_text(a.money), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, CSUi.MONEY)
			draw_string(_font, Vector2(cx[1], yy + 21), str(a.kills), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, tc)
			draw_string(_font, Vector2(cx[2], yy + 21), str(a.assists), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, tc)
			draw_string(_font, Vector2(cx[3], yy + 21), str(a.deaths), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, tc)
			yy += 36.0
		yy += 14.0
	# Rundenverlauf
	draw_string(_font, Vector2(x + 30, y + h - 54), "Runden", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CSUi.DIM)
	var bx := x + 110.0
	for i in CSMatch.MAX_ROUNDS:
		var r := Rect2(bx + i * 44.0 + (14.0 if i >= CSMatch.HALF else 0.0), y + h - 74, 36, 30)
		if i < m.history.size():
			var hst: Dictionary = m.history[i]
			var col := CSTeam.color(hst["side"])
			var mine: bool = hst["winner"] == 0
			_panel(r, Color(col.darkened(0.3 if mine else 0.65), 0.95), Color(col, 0.8))
			var sym := "✓" if mine else "✗"
			match str(hst["reason"]):
				"bomb": sym = "B"
				"defuse": sym = "E"
				"time": sym = "Z"
			draw_string(_font, Vector2(r.position.x + 11, r.position.y + 22), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
		else:
			_panel(r, Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.12))
	draw_string(_font, Vector2(x + 30, y + h - 18), "B = Bombe explodiert · E = entschärft · Z = Zeit abgelaufen · ✓/✗ = ausgeschaltet (dein Team gewinnt/verliert)",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CSUi.DIM)


func _panel(r: Rect2, bg: Color, border: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	draw_style_box(sb, r)
