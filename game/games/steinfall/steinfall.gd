extends Node
## Steinfall – fallende Edelsteine nach den modernen Standardregeln für
## Fallblock-Spiele: 7er-Beutel, Halten, Geisterstein, Hard Drop, SRS, T-Spins.
##
## Ablauf: Titelbild (Modus, Startlevel, Rekorde) → „Bereit – Los!“ → Spielen → Ergebnis
##         (Nochmal / Moduswahl / Hauptmenü). Pause mit Start: Weiter, Neu starten, Steuerung,
##         Moduswahl, Hauptmenü.
## Modi: Marathon (150 Reihen, Level 1–15), Endlos, Sprint (40 Reihen auf Zeit), Ultra (2 Minuten).
##
## Aufbau: sf_game.gd Regeln · sf_pieces.gd Steine/SRS · sf_controls.gd Verschieben (DAS/ARR) ·
##         sf_board.gd Spielfeld und Effekte · sf_background.gd Hintergrund · sf_art.gd Grafik ·
##         sf_piece_view.gd Vorschau · sf_logo.gd Schriftzug · sf_menu.gd Menüs · sf_ui.gd Bausteine
## Spiellogik im festen Takt (90 Hz, _physics_process), Darstellung je Bild.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_steinfall"
const SAVE_FILE := "user://steinfall.cfg"

const BOARD_POS := Vector2(470, 80)
const LEFT_EDGE := 442.0          ## rechte Kante der linken Spalte
const RIGHT_X := 838.0            ## linke Kante der rechten Spalte
const INPUT_BLOCK := 0.2          ## nach Start/Weiter kurz keine Tasten-Anschläge (A aus dem Menü)
const OVER_TIME := 1.5
const HINT_TIME := 12.0

const MODES := ["marathon", "endlos", "sprint", "ultra"]
const MODE_NAMES := {"marathon": "Marathon", "endlos": "Endlos", "sprint": "Sprint", "ultra": "Ultra"}
const MODE_INFO := {
	"marathon": "15 Level – alle 10 Reihen fallen die Steine schneller. Geschafft nach 150 Reihen.",
	"endlos": "Wie Marathon, aber ohne Ziel: Es geht weiter, bis die Steine oben anstoßen.",
	"sprint": "40 Reihen so schnell wie möglich. Die Fallgeschwindigkeit bleibt gleich.",
	"ultra": "2 Minuten Zeit für möglichst viele Punkte. Vierer, T-Spins und Kombos lohnen sich.",
	"hilfe": "Alle Tasten auf einen Blick – am Steam Deck und an der Tastatur.",
}
const CLEAR_WORDS := ["", "Einzel", "Doppel", "Dreifach", "Vierer"]
const HELP_ROWS := [
	["Verschieben", "Steuerkreuz / linker Stick", "Pfeil links / rechts"],
	["Soft Drop – schneller fallen", "Steuerkreuz / Stick runter", "Pfeil runter"],
	["Hard Drop – sofort ablegen", "Steuerkreuz / Stick hoch", "Leertaste"],
	["Drehen im Uhrzeigersinn", "A", "Pfeil hoch / X"],
	["Drehen gegen den Uhrzeigersinn", "B", "Y / Strg"],
	["Halten", "L1 / R1", "C / Shift"],
	["Pause", "Start", "Esc / P"],
]
const PAUSE_ITEMS := ["Weiter", "Neu starten", "Steuerung", "Moduswahl", "Zurück zum Hauptmenü"]
const RESULT_ITEMS := ["Nochmal", "Moduswahl", "Zurück zum Hauptmenü"]

enum State { TITLE, HELP, PLAY, PAUSE, OVER, RESULT }

var state := State.TITLE
var game := SFGame.new()
var controls := SFControls.new()
var mode := "marathon"
var start_levels := {"marathon": 1, "endlos": 1}
var records := {}
var new_record := false

# Oberfläche
var bg: SFBackground
var game_root: Control
var board: SFBoard
var hold_view: SFPieceView
var next_views: Array[SFPieceView] = []
var hud := {}                     ## Name → Label
var goal_bar: ProgressBar
var hint_box: Control
var countdown: Label
var banner: Label
var popups: Control

var title_root: Control
var logo: SFLogo
var title_menu: SFMenu
var info_title: Label
var info_text: Label
var info_level: Label
var info_record: Label
var info_record2: Label

var overlay_root: Control
var pause_menu: SFMenu
var help_root: Control
var help_from := State.TITLE
var result_root: Control
var result_menu: SFMenu
var result_labels := {}

# Ablauf
var input_block := 0.0
var _prev_stick := 0
var _pause_frame := -1
var _over_t := 0.0
var _end_kind := ""               ## "over" (Spielende) oder "finish" (Ziel/Zeit)
var _ready_stage := 0
var _hint_t := 0.0
var _last_tick := -1
var _result_t := 0.0
var _intro_played := false


func _ready() -> void:
	OS.low_processor_usage_mode = false  # im Spiel wird jedes Bild gezeichnet (V-Sync begrenzt)
	StonehubInput.ensure_menu_actions()
	_setup_input()
	_load_records()
	_build_background()
	_build_game_ui()
	_build_title()
	_build_overlays()
	_show_title()
	StonehubSound.music(MUSIC)


func _setup_input() -> void:
	var I := StonehubInput
	I.add("sf_left", [I.key(KEY_LEFT), I.joy_button(JOY_BUTTON_DPAD_LEFT)])
	I.add("sf_right", [I.key(KEY_RIGHT), I.joy_button(JOY_BUTTON_DPAD_RIGHT)])
	I.add("sf_soft", [I.key(KEY_DOWN), I.joy_button(JOY_BUTTON_DPAD_DOWN)])
	I.add("sf_hard", [I.key(KEY_SPACE), I.joy_button(JOY_BUTTON_DPAD_UP)])
	I.add("sf_cw", [I.key(KEY_UP), I.key(KEY_X), I.joy_button(JOY_BUTTON_A)])
	I.add("sf_ccw", [I.key(KEY_Z), I.key(KEY_Y), I.key(KEY_CTRL), I.joy_button(JOY_BUTTON_B)])
	I.add("sf_hold", [I.key(KEY_C), I.key(KEY_SHIFT), I.joy_button(JOY_BUTTON_LEFT_SHOULDER),
		I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("sf_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])
	# Linker Stick getrennt ausgewertet: Hard Drop nur bei deutlich senkrechtem Stick
	I.add("sf_stick_left", [I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.2)
	I.add("sf_stick_right", [I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.2)
	I.add("sf_stick_up", [I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.2)
	I.add("sf_stick_down", [I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.2)


## Richtung des linken Sticks: 0 keine, 1 links, 2 rechts, 3 runter, 4 hoch.
## Waagerecht und runter je 90°-Sektor; hoch (Hard Drop) nur in einem schmalen Sektor und weit
## ausgelenkt, damit beim schrägen Schieben nicht aus Versehen abgelegt wird.
static func stick_dir(v: Vector2) -> int:
	if v.length() < 0.5:
		return 0
	if absf(v.x) >= absf(v.y):
		return 1 if v.x < 0.0 else 2
	if v.y > 0.0:
		return 3
	return 4 if -v.y > absf(v.x) * 2.0 and v.length() > 0.8 else 0


# --- Spielschleife (fester Takt) ----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if state != State.PLAY:
		return
	input_block = maxf(input_block - delta, 0.0)
	var blocked := input_block > 0.0
	if not blocked and Input.is_action_just_pressed("sf_pause") and Engine.get_process_frames() != _pause_frame:
		_pause()
		return
	var sd := stick_dir(Input.get_vector("sf_stick_left", "sf_stick_right", "sf_stick_up", "sf_stick_down"))
	var left := Input.is_action_pressed("sf_left") or sd == 1
	var right := Input.is_action_pressed("sf_right") or sd == 2
	var soft := Input.is_action_pressed("sf_soft") or sd == 3
	var stick_hard := sd == 4 and _prev_stick != 4
	_prev_stick = sd
	if not blocked:
		if Input.is_action_just_pressed("sf_hold"):
			game.hold()
		if Input.is_action_just_pressed("sf_cw"):
			game.rotate(1)
		if Input.is_action_just_pressed("sf_ccw"):
			game.rotate(-1)
	var shift := controls.update_shift(left, right, delta)
	for i in absi(shift):
		if not game.move(signi(shift)):
			break
	game.soft_drop = soft and not blocked
	if not blocked and (Input.is_action_just_pressed("sf_hard") or stick_hard):
		game.hard_drop()
	game.step(delta)
	_handle_events()
	if game.ended() and state == State.PLAY:
		_begin_end()


func _handle_events() -> void:
	for e: Dictionary in game.take_events():
		match e["type"]:
			"move":
				StonehubSound.play("sf_move", -9.0)
			"rotate":
				StonehubSound.play("sf_rotate", -5.0)
			"hold":
				StonehubSound.play("sf_hold", -3.0)
			"hold_denied":
				StonehubSound.play("sf_nope", -8.0)
			"hard_drop":
				board.on_hard_drop(e["cells"], e["rows"], e["piece"])
				StonehubSound.play("sf_harddrop", -2.0)
			"lock":
				board.on_lock(e["cells"])
				if not e["hard"]:
					StonehubSound.play("sf_lock", -4.0)
			"clear":
				_on_clear(e)
			"level_up":
				_on_level_up(e["level"])
			"game_over":
				StonehubSound.stop_music(0.2)
				StonehubSound.play("sf_gameover")
			"finish":
				StonehubSound.stop_music(0.3)
				StonehubSound.play("sf_finish")
	hold_view.show_piece(game.hold_type, game.hold_used)
	for i in next_views.size():
		next_views[i].show_piece(game.queue[i] if i < game.queue.size() else 0)


func _on_clear(e: Dictionary) -> void:
	var n: int = e["lines"]
	var spin: int = e["spin"]
	var big: bool = n == 4 or spin != SFGame.Spin.NONE or e["all_clear"]
	var main := ""
	var col := SFUi.TEXT
	if spin == SFGame.Spin.FULL:
		main = "T-Spin" + (" " + CLEAR_WORDS[n] if n > 0 else "")
		col = SFArt.color(SFPieces.T).lerp(Color.WHITE, 0.25)
	elif spin == SFGame.Spin.MINI:
		main = "T-Spin Mini" + (" " + CLEAR_WORDS[n] if n > 0 else "")
		col = SFArt.color(SFPieces.T).lerp(Color.WHITE, 0.35)
	else:
		main = CLEAR_WORDS[n] + ("!" if n == 4 else "")
		if n == 4:
			col = SFArt.color(SFPieces.I).lerp(Color.WHITE, 0.2)
	var subs: Array = []
	if e["b2b"]:
		subs.append(["Back-to-Back", SFUi.GOLD])
	if e["combo"] >= 1:
		subs.append(["Kombo %d" % e["combo"], StonehubStyle.ACCENT])
	if e["all_clear"]:
		subs.append(["Feld leer!", SFUi.GOLD])
	_popup(main, col, subs, e["points"], big)
	if n > 0:
		board.on_clear(e["rows"], big, Color.WHITE if not e["all_clear"] else SFUi.GOLD)
		StonehubSound.play("sf_clear%d" % n, -1.0 if n == 4 else -2.0)
	if spin != SFGame.Spin.NONE:
		StonehubSound.play("sf_tspin", -2.0)
	if e["b2b"]:
		StonehubSound.play("sf_b2b", -3.0)
	if e["combo"] >= 1:
		StonehubSound.play("sf_combo", -4.0, 1.0 + 0.07 * mini(e["combo"], 12))
	if e["all_clear"]:
		StonehubSound.play("sf_allclear")


func _on_level_up(lv: int) -> void:
	bg.set_theme(SFArt.theme(lv))
	board.glow(SFArt.theme(lv)["accent"], 0.22)
	StonehubSound.play("sf_levelup", -2.0)
	banner.text = "Level %d" % lv
	banner.add_theme_color_override("font_color", SFArt.theme(lv)["accent"].lerp(Color.WHITE, 0.35))
	banner.modulate.a = 1.0
	banner.scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(banner, "modulate:a", 0.0, 0.4)


# --- Darstellung je Bild ------------------------------------------------------------------

func _process(delta: float) -> void:
	board.set_accent(bg.accent())
	match state:
		State.PLAY:
			_update_hud()
			_update_countdown()
			_hint_t += delta
			if _hint_t > HINT_TIME:
				hint_box.modulate.a = maxf(0.0, 1.0 - (_hint_t - HINT_TIME) / 0.8)
		State.PAUSE:
			if Input.is_action_just_pressed("sf_pause") and Engine.get_process_frames() != _pause_frame \
					and not pause_menu.just_opened():
				_resume()
		State.OVER:
			_over_t += delta
			if _end_kind == "over":
				board.curtain = _over_t / 0.9 * (SFBoard.ROWS + SFBoard.ABOVE)
				if _over_t >= OVER_TIME:
					_show_result()
			else:
				if (board.burst_done() and _over_t > 1.0) or _over_t > 2.5:
					_show_result()
			_update_hud()
		State.HELP:
			if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept"):
				StonehubSound.play("sf_menu_back", -2.0)
				_close_help()
		State.RESULT:
			_result_t += delta
			if new_record:
				result_labels["record"].modulate.a = 1.0 if int(_result_t * 3.0) % 2 == 0 else 0.45


func _update_countdown() -> void:
	if game.phase == SFGame.Phase.READY:
		var stage := 1 if game.phase_time < SFGame.GO_AT else 2
		if stage != _ready_stage:
			_ready_stage = stage
			countdown.visible = true
			countdown.text = "Bereit" if stage == 1 else "Los!"
			countdown.add_theme_color_override("font_color", SFUi.TEXT if stage == 1 else StonehubStyle.ACCENT)
			countdown.scale = Vector2(0.7, 0.7)
			countdown.modulate.a = 1.0
			create_tween().tween_property(countdown, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			StonehubSound.play("sf_ready" if stage == 1 else "sf_go", -2.0)
	elif _ready_stage != 3:
		_ready_stage = 3
		var tw := create_tween()
		tw.tween_property(countdown, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func(): countdown.visible = false)
	# Ultra: letzte 10 Sekunden ticken
	if mode == "ultra" and game.playing():
		var left := SFGame.ULTRA_TIME - game.time
		var sec := int(ceilf(left))
		if sec <= 10 and sec != _last_tick and sec > 0:
			_last_tick = sec
			StonehubSound.play("sf_tick", -4.0)


func _set_hud(key: String, text: String) -> void:
	var l: Label = hud[key]
	if l.text != text:
		l.text = text


func _update_hud() -> void:
	_set_hud("score", SFUi.fmt(game.score))
	_set_hud("level", str(game.level))
	var goal := game.lines_goal()
	_set_hud("lines", "%d / %d" % [mini(game.lines, goal), goal] if goal > 0 else str(game.lines))
	_set_hud("time", SFUi.fmt_time(game.time))
	match mode:
		"marathon", "endlos":
			if mode == "marathon" and game.level >= SFGame.MARATHON_MAX_LEVEL:
				_set_hud("goal_head", "BIS ZUM ZIEL")
				_set_hud("goal_value", str(maxi(0, SFGame.MARATHON_LINES - game.lines)))
				goal_bar.value = clampf(float(game.lines) / SFGame.MARATHON_LINES, 0.0, 1.0)
			else:
				var into := game.lines % SFGame.LINES_PER_LEVEL
				_set_hud("goal_head", "NÄCHSTES LEVEL")
				_set_hud("goal_value", str(SFGame.LINES_PER_LEVEL - into))
				goal_bar.value = float(into) / SFGame.LINES_PER_LEVEL
			_set_hud("goal_unit", "Reihen")
		"sprint":
			_set_hud("goal_head", "NOCH")
			_set_hud("goal_value", str(maxi(0, SFGame.SPRINT_LINES - game.lines)))
			_set_hud("goal_unit", "Reihen")
			goal_bar.value = clampf(float(game.lines) / SFGame.SPRINT_LINES, 0.0, 1.0)
		"ultra":
			var left := SFGame.ULTRA_TIME - game.time
			_set_hud("goal_head", "RESTZEIT")
			_set_hud("goal_value", SFUi.fmt_clock(left))
			_set_hud("goal_unit", "")
			goal_bar.value = clampf(left / SFGame.ULTRA_TIME, 0.0, 1.0)
			var warn := left <= 10.0 and game.playing()
			hud["goal_value"].add_theme_color_override("font_color",
				SFUi.BAD if warn and int(left * 4.0) % 2 == 0 else SFUi.TEXT)


## Text-Einblendung links neben dem Feld (T-Spin, Vierer, Back-to-Back, Kombo, Punkte).
func _popup(main: String, col: Color, subs: Array, points: int, big: bool) -> void:
	for c in popups.get_children():
		c.queue_free()
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 2)
	box.position = Vector2(0, 0)
	box.size = popups.size
	popups.add_child(box)
	var lines: Array = []
	if main != "":
		lines.append([main, col, 34 if big else 28])
	for s: Array in subs:
		lines.append([s[0], s[1], 22])
	if points > 0:
		lines.append(["+" + SFUi.fmt(points), SFUi.DIM, 20])
	for ln: Array in lines:
		var l := SFUi.label(ln[0], ln[2], ln[1], 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.custom_minimum_size = Vector2(popups.size.x, 0)
		box.add_child(l)
	box.pivot_offset = Vector2(popups.size.x, popups.size.y)
	box.scale = Vector2(0.85, 0.85)
	var tw := box.create_tween()
	tw.tween_property(box, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.3)
	tw.tween_property(box, "modulate:a", 0.0, 0.45)
	tw.tween_callback(box.queue_free)


# --- Ablauf -------------------------------------------------------------------------------

func _start_game(m: String) -> void:
	mode = m
	var lv: int = start_levels.get(m, 1)
	game.start(m, lv)
	controls.reset()
	board.reset_effects()
	bg.set_theme(SFArt.theme(game.level))
	for c in popups.get_children():
		c.queue_free()
	hud["mode"].text = MODE_NAMES[m].to_upper() + (" · START LEVEL %d" % lv if lv > 1 else "")
	hold_view.show_piece(0)
	for i in next_views.size():
		next_views[i].show_piece(game.queue[i])
	banner.modulate.a = 0.0
	countdown.visible = false
	hint_box.modulate.a = 1.0
	_hint_t = 0.0
	_ready_stage = 0
	_last_tick = -1
	_prev_stick = 0
	_end_kind = ""
	title_root.visible = false
	game_root.visible = true
	_close_overlays()
	state = State.PLAY
	input_block = INPUT_BLOCK
	_update_hud()
	StonehubSound.music(MUSIC)


func _pause() -> void:
	state = State.PAUSE
	_pause_frame = Engine.get_process_frames()
	StonehubSound.dim_music(true)
	game.soft_drop = false
	board.visible = false   # Feld in der Pause verdeckt (wie im Original)
	pause_menu.set_title("Pause", hud["mode"].text.capitalize())
	pause_menu.open(0)


func _resume() -> void:
	pause_menu.close()
	board.visible = true
	StonehubSound.dim_music(false)
	state = State.PLAY
	input_block = INPUT_BLOCK
	controls.reset()
	_pause_frame = Engine.get_process_frames()


func _on_pause_chosen(i: int) -> void:
	match PAUSE_ITEMS[i]:
		"Weiter":
			_resume()
		"Neu starten":
			pause_menu.close()
			board.visible = true
			StonehubSound.dim_music(false)
			_start_game(mode)
		"Steuerung":
			pause_menu.close()
			_open_help(State.PAUSE)
		"Moduswahl":
			pause_menu.close()
			board.visible = true
			StonehubSound.dim_music(false)
			_show_title()
		_:
			_to_main_menu()


func _begin_end() -> void:
	state = State.OVER
	_over_t = 0.0
	_end_kind = "over" if game.phase == SFGame.Phase.OVER else "finish"
	game.soft_drop = false
	if _end_kind == "finish":
		board.start_burst()
		board.glow(SFUi.GOLD, 0.35)


func _show_result() -> void:
	state = State.RESULT
	_result_t = 0.0
	new_record = _check_record()
	var title := "Game Over"
	var sub: String = MODE_NAMES[mode]
	if game.end_reason == "goal":
		title = "Geschafft!"
		sub += " · %d Reihen" % game.lines_goal()
	elif game.end_reason == "time":
		title = "Zeit um!"
		sub += " · 2 Minuten"
	elif game.start_level > 1:
		sub += " · Start Level %d" % game.start_level
	result_labels["title"].text = title
	result_labels["sub"].text = sub
	var sprint := mode == "sprint"
	result_labels["main_head"].text = "ZEIT" if sprint else "PUNKTE"
	result_labels["main"].text = SFUi.fmt_time(game.time) if sprint else SFUi.fmt(game.score)
	var rows := [
		["Reihen", str(game.lines)],
		["Level", str(game.level)],
		["Punkte" if sprint else "Zeit", SFUi.fmt(game.score) if sprint else SFUi.fmt_time(game.time)],
		["Steine", str(game.stats["pieces"])],
		["Vierer", str(game.stats["quads"])],
		["T-Spins", str(game.stats["tspins"])],
		["Beste Kombo", str(maxi(0, game.stats["max_combo"]))],
	]
	for i in rows.size():
		result_labels["row_%d" % i][0].text = rows[i][0]
		result_labels["row_%d" % i][1].text = rows[i][1]
	var rec := _record_text(mode)
	var rl: Label = result_labels["record"]
	if new_record:
		rl.text = "Neue Bestzeit!" if sprint else "Neuer Rekord!"
		rl.add_theme_color_override("font_color", SFUi.GOLD)
		StonehubSound.play("sf_record")
	elif sprint and game.end_reason != "goal":
		rl.text = "Nicht geschafft – " + (rec if rec != "" else "noch keine Bestzeit")
		rl.add_theme_color_override("font_color", SFUi.DIM)
	else:
		rl.text = rec if rec != "" else ""
		rl.add_theme_color_override("font_color", SFUi.DIM)
	rl.modulate.a = 1.0
	result_root.visible = true
	result_menu.open(0)
	StonehubSound.music(MUSIC, 2.0)


func _on_result_chosen(i: int) -> void:
	match RESULT_ITEMS[i]:
		"Nochmal":
			_start_game(mode)
		"Moduswahl":
			_show_title()
		_:
			_to_main_menu()


func _show_title() -> void:
	state = State.TITLE
	_close_overlays()
	game_root.visible = false
	title_root.visible = true
	bg.set_theme(SFArt.THEMES[0])
	var idx := MODES.find(mode)
	title_menu.open(idx if idx >= 0 else 0)
	_refresh_title()
	if not _intro_played:
		_intro_played = true
		logo.play_intro()


func _refresh_title() -> void:
	for i in 2:
		var m: String = MODES[i]
		title_menu.set_value(i, "Level %d" % start_levels[m])
	var i := title_menu.index
	var key: String = MODES[i] if i < MODES.size() else "hilfe"
	info_title.text = MODE_NAMES.get(key, "Steuerung")
	info_text.text = MODE_INFO[key]
	info_level.visible = key in ["marathon", "endlos"]
	if info_level.visible:
		info_level.text = "Startlevel %d  –  mit links/rechts ändern" % start_levels[key]
	if key == "hilfe":
		info_record.text = ""
		info_record2.text = ""
		return
	var r: Dictionary = records.get(key, {})
	if r.is_empty():
		info_record.text = "Noch keine Bestzeit" if key == "sprint" else "Noch kein Rekord"
		info_record2.text = ""
	elif key == "sprint":
		info_record.text = "Bestzeit " + SFUi.fmt_time(r["zeit"])
		info_record2.text = "%s Steine · %s" % [str(r.get("steine", 0)), r.get("datum", "")]
	else:
		info_record.text = "Rekord " + SFUi.fmt(r["punkte"])
		info_record2.text = "%d Reihen · Level %d · %s" % [r.get("reihen", 0), r.get("level", 1), r.get("datum", "")]


func _on_title_chosen(i: int) -> void:
	if i < MODES.size():
		_start_game(MODES[i])
	else:
		_open_help(State.TITLE)


func _on_title_changed(i: int, dir: int) -> void:
	if i >= 2:
		return
	var m: String = MODES[i]
	start_levels[m] = clampi(start_levels[m] + dir, 1, SFGame.MAX_START_LEVEL)
	_save_settings()
	_refresh_title()


func _open_help(from: int) -> void:
	help_from = from
	state = State.HELP
	title_menu.close()
	help_root.visible = true


func _close_help() -> void:
	help_root.visible = false
	if help_from == State.PAUSE:
		state = State.PAUSE
		_pause_frame = Engine.get_process_frames()
		pause_menu.open(PAUSE_ITEMS.find("Steuerung"))
	else:
		state = State.TITLE
		title_menu.open(MODES.size())
		_refresh_title()


func _close_overlays() -> void:
	pause_menu.close()
	result_menu.close()
	result_root.visible = false
	help_root.visible = false
	title_menu.close()
	board.visible = true


func _to_main_menu() -> void:
	set_physics_process(false)
	set_process(false)
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Rekorde ----------------------------------------------------------------------------

func _check_record() -> bool:
	var r: Dictionary = records.get(mode, {})
	var today := Time.get_date_string_from_system()
	if mode == "sprint":
		if game.end_reason != "goal":
			return false
		if r.is_empty() or game.time < float(r["zeit"]):
			records[mode] = {"zeit": game.time, "steine": game.stats["pieces"], "datum": _date_de(today)}
			_save_records()
			return true
		return false
	if game.score <= 0:
		return false
	if r.is_empty() or game.score > int(r["punkte"]):
		records[mode] = {"punkte": game.score, "reihen": game.lines, "level": game.level, "datum": _date_de(today)}
		_save_records()
		return true
	return false


func _record_text(m: String) -> String:
	var r: Dictionary = records.get(m, {})
	if r.is_empty():
		return ""
	if m == "sprint":
		return "Bestzeit " + SFUi.fmt_time(r["zeit"])
	return "Rekord " + SFUi.fmt(r["punkte"])


static func _date_de(iso: String) -> String:
	var p := iso.split("-")
	return "%s.%s.%s" % [p[2], p[1], p[0]] if p.size() == 3 else iso


func _load_records() -> void:
	records.clear()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_FILE) != OK:
		return
	for m: String in MODES:
		if not cfg.has_section(m):
			continue
		var r := {}
		for k in cfg.get_section_keys(m):
			r[k] = cfg.get_value(m, k)
		if (m == "sprint" and r.has("zeit")) or (m != "sprint" and r.has("punkte")):
			records[m] = r
	for m: String in start_levels:
		start_levels[m] = clampi(int(cfg.get_value("einstellungen", "startlevel_" + m, 1)), 1, SFGame.MAX_START_LEVEL)


func _save_records() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_FILE)  # Unbekanntes (z. B. aus neueren Versionen) bleibt erhalten
	for m: String in records:
		for k: String in records[m]:
			cfg.set_value(m, k, records[m][k])
	cfg.save(SAVE_FILE)


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_FILE)
	for m: String in start_levels:
		cfg.set_value("einstellungen", "startlevel_" + m, start_levels[m])
	cfg.save(SAVE_FILE)


# --- Aufbau ----------------------------------------------------------------------------------

func _layer(n: int) -> Control:
	var cl := CanvasLayer.new()
	cl.layer = n
	add_child(cl)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cl.add_child(root)
	return root


func _build_background() -> void:
	var cl := CanvasLayer.new()
	cl.layer = -1
	add_child(cl)
	bg = SFBackground.new()
	cl.add_child(bg)


func _hud_panel(parent: Control, rect: Rect2) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", SFUi.box(Color(0.015, 0.03, 0.025, 0.7), Color(1, 1, 1, 0.13), 10, 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SFUi.place(parent, p, rect.position, rect.size)
	return p


func _hud_label(parent: Control, key: String, text: String, size: int, pos: Vector2, w: float,
		col := SFUi.TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := SFUi.label(text, size, col, 4 if size >= 24 else 0)
	l.horizontal_alignment = align
	SFUi.place(parent, l, pos, Vector2(w, size + 10))
	if key != "":
		hud[key] = l
	return l


func _build_game_ui() -> void:
	game_root = _layer(1)
	board = SFBoard.new()
	board.game = game
	game_root.add_child(board)
	board.set_base(BOARD_POS)

	# Halten (links oben)
	_hud_panel(game_root, Rect2(292, 72, 150, 130))
	_hud_label(game_root, "", "HALTEN", 17, Vector2(292, 80), 150, SFUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	hold_view = SFPieceView.new(Vector2(150, 92), 24)
	hold_view.position = Vector2(292, 106)
	game_root.add_child(hold_view)

	# Werte (links)
	_hud_panel(game_root, Rect2(242, 222, 200, 360))
	_hud_label(game_root, "mode", "MARATHON", 16, Vector2(252, 232), 180, StonehubStyle.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 268.0
	for item: Array in [["score", "PUNKTE"], ["level", "LEVEL"], ["lines", "REIHEN"], ["time", "ZEIT"]]:
		_hud_label(game_root, "", item[1], 16, Vector2(252, y), 180, SFUi.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		_hud_label(game_root, item[0], "0", 32, Vector2(232, y + 20), 200, SFUi.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 76.0

	# Einblendungen (links unten)
	popups = Control.new()
	popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SFUi.place(game_root, popups, Vector2(92, 590), Vector2(LEFT_EDGE - 92, 170))

	# Vorschau (rechts oben)
	_hud_panel(game_root, Rect2(RIGHT_X, 72, 150, 412))
	_hud_label(game_root, "", "NÄCHSTE", 17, Vector2(RIGHT_X, 80), 150, SFUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for i in SFGame.PREVIEW:
		var v := SFPieceView.new(Vector2(150, 92) if i == 0 else Vector2(150, 66), 24 if i == 0 else 18)
		v.position = Vector2(RIGHT_X, 106 if i == 0 else 206 + (i - 1) * 68)
		game_root.add_child(v)
		next_views.append(v)

	# Ziel (rechts darunter)
	_hud_panel(game_root, Rect2(RIGHT_X, 498, 150, 130))
	_hud_label(game_root, "goal_head", "NÄCHSTES LEVEL", 14, Vector2(RIGHT_X, 508), 150, SFUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_hud_label(game_root, "goal_value", "10", 36, Vector2(RIGHT_X, 530), 150, SFUi.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_hud_label(game_root, "goal_unit", "Reihen", 15, Vector2(RIGHT_X, 576), 150, SFUi.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	goal_bar = StonehubStyle.make_progress_bar()
	SFUi.place(game_root, goal_bar, Vector2(RIGHT_X + 18, 604), Vector2(114, 8))

	# Tasten-Hinweise (rechts unten, verblassen nach einigen Sekunden)
	hint_box = Control.new()
	hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SFUi.place(game_root, hint_box, Vector2(RIGHT_X, 646), Vector2(420, 120))
	var hints := [["Kreuz", "Verschieben"], ["Runter", "Soft Drop"], ["Hoch", "Hard Drop"], ["A/B", "Drehen"], ["L1/R1", "Halten"], ["Start", "Pause"]]
	for i in hints.size():
		var row := SFUi.hints([hints[i]], 15)
		row.position = Vector2((i % 2) * 210, (i / 2) * 38)
		hint_box.add_child(row)

	# Bereit / Los! und Level-Banner (über dem Feld)
	var center := BOARD_POS + SFBoard.size_px() * 0.5
	countdown = SFUi.label("Bereit", 64, SFUi.TEXT, 8)
	countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	SFUi.place(game_root, countdown, center - Vector2(200, 60), Vector2(400, 120))
	countdown.pivot_offset = Vector2(200, 60)
	countdown.visible = false
	banner = SFUi.label("Level 2", 48, SFUi.TEXT, 8)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	SFUi.place(game_root, banner, center - Vector2(200, 130), Vector2(400, 100))
	banner.pivot_offset = Vector2(200, 50)
	banner.modulate.a = 0.0
	game_root.visible = false


func _build_title() -> void:
	title_root = _layer(5)
	logo = SFLogo.new()
	logo.position = Vector2(roundf((1280.0 - SFLogo.width()) * 0.5), 62)
	title_root.add_child(logo)
	var tag := SFUi.label("Edelsteine stapeln, Reihen füllen", 20, SFUi.DIM, 3)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SFUi.place(title_root, tag, Vector2(0, 178), Vector2(1280, 30))

	title_menu = SFMenu.new()
	title_root.add_child(title_menu)
	var items: Array = []
	for m: String in MODES:
		items.append(MODE_NAMES[m])
	items.append("Steuerung")
	title_menu.setup("", "", items, [["A", "Starten"], ["B", "Hauptmenü"]], Rect2(140, 236, 480, 398), 0.0)
	title_menu.chosen.connect(_on_title_chosen)
	title_menu.changed.connect(_on_title_changed)
	title_menu.moved.connect(func(_i): _refresh_title())
	title_menu.back.connect(_to_main_menu)

	var info := SFUi.panel()
	SFUi.place(title_root, info, Vector2(660, 236), Vector2(480, 398))
	info_title = SFUi.label("Marathon", 36)
	SFUi.place(title_root, info_title, Vector2(692, 258))
	info_text = SFUi.label("", 21, SFUi.TEXT)
	info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SFUi.place(title_root, info_text, Vector2(694, 316), Vector2(420, 110))
	info_level = SFUi.label("", 19, StonehubStyle.ACCENT)
	SFUi.place(title_root, info_level, Vector2(694, 432), Vector2(420, 28))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.12)
	SFUi.place(title_root, line, Vector2(692, 478), Vector2(416, 2))
	info_record = SFUi.label("", 30, SFUi.GOLD)
	SFUi.place(title_root, info_record, Vector2(694, 500), Vector2(420, 40))
	info_record2 = SFUi.label("", 18, SFUi.DIM)
	SFUi.place(title_root, info_record2, Vector2(694, 548), Vector2(420, 26))


func _build_overlays() -> void:
	overlay_root = _layer(8)
	pause_menu = SFMenu.new()
	overlay_root.add_child(pause_menu)
	pause_menu.setup("Pause", "Marathon", PAUSE_ITEMS, [["A", "Auswählen"], ["B", "Weiter"]])
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(_resume)

	# Steuerung
	help_root = Control.new()
	help_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.add_child(help_root)
	help_root.add_child(SFUi.dim_rect(0.72))
	var p := SFUi.panel()
	SFUi.place(help_root, p, Vector2(150, 96), Vector2(980, 620))
	SFUi.place(help_root, SFUi.label("Steuerung", 40), Vector2(186, 116))
	var cols := [186.0, 560.0, 860.0]
	var heads := ["", "Steam Deck", "Tastatur"]
	for c in 3:
		SFUi.place(help_root, SFUi.label(heads[c], 18, StonehubStyle.ACCENT), Vector2(cols[c], 186))
	for r in HELP_ROWS.size():
		var y := 222.0 + r * 50.0
		for c in 3:
			var l := SFUi.label(HELP_ROWS[r][c], 21 if c == 0 else 20, SFUi.TEXT if c == 0 else SFUi.DIM)
			SFUi.place(help_root, l, Vector2(cols[c], y))
	var note := SFUi.label("Hard Drop mit dem Stick nur bei deutlich nach oben gedrücktem Stick – " +
		"so wird beim schrägen Schieben nichts aus Versehen abgelegt.", 17, SFUi.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SFUi.place(help_root, note, Vector2(186, 582), Vector2(900, 50))
	var hb := SFUi.hints([["B", "Zurück"]])
	SFUi.place(help_root, hb, Vector2(186, 656))
	help_root.visible = false

	# Ergebnis
	result_root = Control.new()
	result_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.add_child(result_root)
	result_root.add_child(SFUi.dim_rect(0.55))
	SFUi.place(result_root, SFUi.panel(), Vector2(340, 26), Vector2(600, 478))
	var t := SFUi.label("Geschafft!", 46, SFUi.TEXT, 6)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SFUi.place(result_root, t, Vector2(340, 40), Vector2(600, 60))
	result_labels["title"] = t
	var s := SFUi.label("", 19, SFUi.DIM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SFUi.place(result_root, s, Vector2(340, 100), Vector2(600, 28))
	result_labels["sub"] = s
	var mh := SFUi.label("PUNKTE", 15, SFUi.DIM)
	mh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SFUi.place(result_root, mh, Vector2(340, 136), Vector2(600, 22))
	result_labels["main_head"] = mh
	var mv := SFUi.label("0", 50, SFUi.GOLD, 6)
	mv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SFUi.place(result_root, mv, Vector2(340, 154), Vector2(600, 64))
	result_labels["main"] = mv
	for i in 7:
		var y := 226.0 + i * 33.0
		var a := SFUi.label("", 20, SFUi.DIM)
		SFUi.place(result_root, a, Vector2(400, y), Vector2(240, 30))
		var b := SFUi.label("", 20, SFUi.TEXT)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		SFUi.place(result_root, b, Vector2(640, y), Vector2(240, 30))
		result_labels["row_%d" % i] = [a, b]
	var rec := SFUi.label("", 24, SFUi.GOLD, 4)
	rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SFUi.place(result_root, rec, Vector2(340, 460), Vector2(600, 34))
	result_labels["record"] = rec
	result_menu = SFMenu.new()
	result_root.add_child(result_menu)
	result_menu.setup("", "", RESULT_ITEMS, [["A", "Auswählen"]], Rect2(340, 516, 600, 258), 0.0)
	result_menu.allow_back = false
	result_menu.chosen.connect(_on_result_chosen)
	result_root.visible = false
