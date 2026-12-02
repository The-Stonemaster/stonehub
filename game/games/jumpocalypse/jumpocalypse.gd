extends Node
## Jumpocalypse – endloser Kletter-Plattformer an überwucherten Wolkenkratzern einer verlassenen Großstadt.
## Manueller Sprung mit Schwung (gehalten höher, mit Anlauf höher), Plattformen von unten durchspringbar.
## 3 Herzen, ein Absturz kostet ein Herz. Erschwernisse: steigender Giftnebel, Mutanten und Krähen,
## tückische Plattformen, Sturmböen, Trümmerregen und Stromausfall. Sechs Figuren, freigeschaltet über die
## erreichte Höhe.
##
## Ablauf: Titelbild (Vorführung eines Bots im Hintergrund) → Spielen / Figur wählen / Steuerung /
## Hauptmenü → Lauf → Ergebnis (Nochmal, Figur wählen, Titelbild, Hauptmenü). Pause mit Start.
## Aufbau: jp_run.gd Spiellogik · jp_gen.gd Weltgenerator · jp_defs.gd Daten · jp_view.gd Darstellung ·
##         jp_art.gd Pixelgrafik · jp_hud.gd Anzeige · jp_menu.gd Menüs · jp_select.gd Figurenwahl ·
##         jp_logo.gd Schriftzug · jp_bot.gd Kletter-Bot (Vorführung und Tests)
## Spiellogik im festen Takt 90 Hz (_physics_process, genau ein Takt je Physiktakt), Darstellung je Bild.

const D = preload("res://games/jumpocalypse/jp_defs.gd")
const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_jumpocalypse"
const INPUT_BLOCK := 0.2
const DEMO_SEED := 7

enum State { TITLE, SELECT, HELP, PLAY, PAUSE, DYING, RESULT }

var state := State.TITLE
var save_path := "user://jumpocalypse.cfg"
var auto_step := true          ## Tests rufen den Takt selbst auf
var autoplay := false          ## Tests/Screenshots: der Bot steuert statt der Eingaben
var run: JPRun
var demo: JPRun
var bot := JPBot.new()
var char_id := "kim"
var best_m := 0
var best_score := 0
var records := {}              ## Figur → [Höhe, Punkte]
var stats := {"laeufe": 0, "kronkorken": 0, "gegner": 0, "meter": 0}
var input_block := 0.0
var new_record := false
var unlocked_now: Array[String] = []
var _warn_sound_ms := 0
var _cap_sound_ms := 0

var view: JPView
var ui: CanvasLayer
var hud: JPHud
var title_root: Control
var title_menu: JPMenu
var title_info: PixelText
var title_info2: PixelText
var logo: JPLogo
var select: JPSelect
var help_root: Control
var pause_menu: JPMenu
var result_root: Control
var result_menu: JPMenu
var result_rows := {}
var result_title: PixelText
var result_note: PixelText
var help_from := State.TITLE


func _ready() -> void:
	OS.low_processor_usage_mode = false
	StonehubInput.ensure_menu_actions()
	_setup_input()
	JPArt.ensure()
	_load()
	view = JPView.new()
	add_child(view)
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	hud = JPHud.new()
	ui.add_child(hud)
	hud.visible = false
	_build_title()
	select = JPSelect.new()
	ui.add_child(select)
	select.chosen.connect(_on_char_chosen)
	select.back.connect(_show_title)
	_build_help()
	_build_pause()
	_build_result()
	_new_demo()
	_show_title()
	StonehubSound.music(MUSIC)


func _setup_input() -> void:
	var I := StonehubInput
	I.add("jp_left", [I.key(KEY_LEFT), I.key(KEY_A), I.joy_button(JOY_BUTTON_DPAD_LEFT), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.3)
	I.add("jp_right", [I.key(KEY_RIGHT), I.key(KEY_D), I.joy_button(JOY_BUTTON_DPAD_RIGHT), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.3)
	I.add("jp_down", [I.key(KEY_DOWN), I.key(KEY_S), I.joy_button(JOY_BUTTON_DPAD_DOWN), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.6)
	I.add("jp_jump", [I.key(KEY_SPACE), I.key(KEY_K), I.joy_button(JOY_BUTTON_A)])
	I.add("jp_run", [I.key(KEY_SHIFT), I.key(KEY_J), I.joy_button(JOY_BUTTON_X), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.3)
	I.add("jp_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# --- Takt ------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if auto_step:
		tick()


## Genau ein Spieltakt (auch von Tests aufgerufen).
func tick() -> void:
	var dt := D.DT
	match state:
		State.TITLE, State.SELECT, State.HELP:
			if demo:
				bot.drive(demo)
				demo.step(dt)
				demo.events.clear()
				demo.hearts = demo.max_hearts
				if demo.max_m > 400 or demo.time > 150.0:
					_new_demo()
		State.PLAY:
			if Input.is_action_just_pressed("jp_pause"):
				_pause()
				return
			input_block = maxf(input_block - dt, 0.0)
			if autoplay:
				bot.drive(run)
			else:
				_read_input()
			run.step(dt)
			_handle_events()
			_check_unlocks()
			if run.over:
				state = State.DYING
		State.DYING:
			run.step(dt)
			_handle_events()
			if run.death_t > 1.5:
				_finish()


func _read_input() -> void:
	var x := Input.get_axis("jp_left", "jp_right")
	run.in_x = signf(x) if absf(x) > 0.3 else 0.0
	run.in_run = Input.is_action_pressed("jp_run")
	var blocked := input_block > 0.0
	run.in_jump_pressed = Input.is_action_just_pressed("jp_jump") and not blocked
	run.in_jump_held = Input.is_action_pressed("jp_jump") and not blocked
	var y := Input.get_action_strength("jp_down")
	run.in_down = y > 0.6 and absf(x) < y


func _process(_delta: float) -> void:
	if state == State.PAUSE and Input.is_action_just_pressed("jp_pause") and Engine.get_process_frames() != _pause_frame:
		_resume()
	elif state == State.HELP and (Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept")):
		if Engine.get_process_frames() != _help_frame:
			StonehubSound.play("jp_menu_back")
			_close_help()


# --- Ereignisse → Klang, Bild, Anzeige ----------------------------------------------------------

func _handle_events() -> void:
	for e: Dictionary in run.events:
		view.on_event(e)
		match String(e["t"]):
			"jump":
				StonehubSound.play("jp_jump", -2.0, randf_range(0.97, 1.03))
			"double":
				StonehubSound.play("jp_double")
			"land":
				StonehubSound.play("jp_land", -4.0)
			"drop":
				StonehubSound.play("jp_land", -10.0, 1.3)
			"stomp":
				StonehubSound.play("jp_stomp", 0.0, 1.0 + 0.08 * (int(e["chain"]) - 1))
			"hurt":
				StonehubSound.play("jp_hurt")
			"fog_hurt":
				StonehubSound.play("jp_fog")
			"fall":
				StonehubSound.play("jp_fall")
			"respawn":
				StonehubSound.play("jp_respawn", -3.0)
			"shield":
				StonehubSound.play("jp_shield")
			"pickup":
				var k: int = e["item"]
				if k == D.Item.CAP:
					var now := Time.get_ticks_msec()
					if now - _cap_sound_ms > 40:
						_cap_sound_ms = now
						StonehubSound.play("jp_cap", -4.0, randf_range(0.98, 1.06))
				elif k == D.Item.ROCKET:
					StonehubSound.play("jp_rocket")
				else:
					StonehubSound.play("jp_item")
			"crate_caps", "crate_item":
				StonehubSound.play("jp_crate")
			"bump":
				StonehubSound.play("jp_bump", -4.0)
			"spring":
				StonehubSound.play("jp_spring")
			"crumble_start":
				StonehubSound.play("jp_crack", -2.0)
			"crumble":
				StonehubSound.play("jp_crumble", -3.0)
			"vine_off":
				if absf(float(e["y"]) - run.pos.y) < 140.0:
					StonehubSound.play("jp_vine", -8.0)
			"creak":
				StonehubSound.play("jp_creak", -5.0)
			"caw":
				StonehubSound.play("jp_caw", -2.0)
			"debris_warn":
				var now2 := Time.get_ticks_msec()
				if now2 - _warn_sound_ms > 250:
					_warn_sound_ms = now2
					StonehubSound.play("jp_warn", -6.0)
			"debris_fall":
				StonehubSound.play("jp_debris", -6.0, randf_range(0.9, 1.1))
			"ev_warn":
				match int(e["ev"]):
					D.Ev.GUST:
						StonehubSound.play("jp_gust")
					D.Ev.BLACKOUT:
						StonehubSound.play("jp_blackout")
					D.Ev.DEBRIS:
						StonehubSound.play("jp_warn", -2.0)
			"thunder":
				StonehubSound.play("jp_thunder", -2.0)
			"milestone":
				StonehubSound.play("jp_milestone")
			"zone":
				var z: Dictionary = D.ZONES[int(e["zone"])]
				hud.show_banner("%d M" % int(z["from"]), z["name"], 2.8, StonehubStyle.ACCENT)
			"death":
				StonehubSound.play("jp_death")
				StonehubSound.stop_music(0.8)
	run.events.clear()


## Neue Figur sofort freischalten und speichern (bleibt auch, wenn das Spiel mitten im Lauf beendet wird).
func _check_unlocks() -> void:
	for c: Dictionary in D.CHARACTERS:
		var need: int = c["unlock"]
		if need > best_m and run.max_m >= need:
			best_m = run.max_m
			unlocked_now.append(c["name"])
			hud.show_banner("Neue Figur: %s!" % c["name"], "%s · freigeschaltet bei %d M" % [c["title"], need], 3.2, Color8(255, 220, 110))
			StonehubSound.play("jp_unlock")
			_save()


# --- Ablauf ---------------------------------------------------------------------------------------

func _new_demo() -> void:
	demo = JPRun.new()
	demo.setup("kim", DEMO_SEED + randi() % 1000)
	bot.reset()
	view.set_run(demo)


func start_run(seed_value: int = -1) -> void:
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) % 1000000 + randi() % 1000
	run = JPRun.new()
	run.setup(char_id, seed_value)
	bot.reset()
	view.set_run(run)
	new_record = false
	_start_best = best_m
	_start_score = best_score
	unlocked_now.clear()
	input_block = INPUT_BLOCK
	_hide_all()
	hud.visible = true
	hud.start(run, best_m)
	state = State.PLAY
	StonehubSound.music(MUSIC)


func _finish() -> void:
	state = State.RESULT
	var sc := run.score()
	var prev_best := best_m
	new_record = run.max_m > _start_best or sc > _start_score
	best_m = maxi(prev_best, run.max_m)
	best_score = maxi(best_score, sc)
	var rec: Array = records.get(char_id, [0, 0])
	records[char_id] = [maxi(int(rec[0]), run.max_m), maxi(int(rec[1]), sc)]
	stats["laeufe"] = int(stats["laeufe"]) + 1
	stats["kronkorken"] = int(stats["kronkorken"]) + run.caps
	stats["gegner"] = int(stats["gegner"]) + run.kills
	stats["meter"] = int(stats["meter"]) + run.max_m
	_save()
	_show_result()


func _hide_all() -> void:
	title_root.visible = false
	title_menu.close()
	select.close()
	help_root.visible = false
	pause_menu.close()
	result_root.visible = false
	result_menu.close()


func _show_title() -> void:
	_hide_all()
	hud.visible = false
	if demo == null or state == State.RESULT or state == State.PAUSE:
		_new_demo()
	view.set_run(demo)
	state = State.TITLE
	help_from = State.TITLE
	title_root.visible = true
	_refresh_title()
	title_menu.open(0)
	StonehubSound.music(MUSIC)


func _refresh_title() -> void:
	var c := D.character(char_id)
	title_menu.set_detail(0, c["name"])
	var n := 0
	for ch: Dictionary in D.CHARACTERS:
		if best_m >= int(ch["unlock"]):
			n += 1
	title_menu.set_detail(1, "%d / %d" % [n, D.CHARACTERS.size()])
	title_info.text = "Rekord %d M · %s Punkte" % [best_m, D.fmt(best_score)]
	title_info2.text = "%d Läufe · %s Kronkorken · %d Gegner" % [int(stats["laeufe"]), D.fmt(int(stats["kronkorken"])), int(stats["gegner"])]


func _on_title(i: int) -> void:
	match i:
		0:
			start_run()
		1:
			_hide_all()
			state = State.SELECT
			select.open(char_id, best_m, records)
		2:
			_open_help(State.TITLE)
		_:
			_to_main_menu()


func _on_char_chosen(id: String) -> void:
	char_id = id
	_save()
	if help_from == State.RESULT:
		help_from = State.TITLE
		start_run()
	else:
		_show_title()


var _pause_frame := -1
var _help_frame := -1


func _pause() -> void:
	state = State.PAUSE
	_pause_frame = Engine.get_process_frames()
	hud.visible = false
	StonehubSound.dim_music(true)
	pause_menu.set_detail(0, "%d M" % run.height_m())
	pause_menu.open(0)


func _resume() -> void:
	pause_menu.close()
	hud.visible = true
	StonehubSound.dim_music(false)
	state = State.PLAY
	input_block = 0.15


func _on_pause(i: int) -> void:
	match i:
		0:
			_resume()
		1:
			StonehubSound.dim_music(false)
			start_run()
		2:
			pause_menu.close()
			_open_help(State.PAUSE)
		3:
			StonehubSound.dim_music(false)
			_show_title()
		_:
			_to_main_menu()


func _open_help(from: State) -> void:
	help_from = from
	title_root.visible = false
	title_menu.close()
	help_root.visible = true
	state = State.HELP
	_help_frame = Engine.get_process_frames()


func _close_help() -> void:
	help_root.visible = false
	if help_from == State.PAUSE:
		state = State.PAUSE
		_pause_frame = Engine.get_process_frames()
		pause_menu.open(2)
	else:
		_show_title()


func _show_result() -> void:
	hud.visible = false
	result_root.visible = true
	var c := D.character(char_id)
	result_title.text = "Neuer Rekord!" if new_record else "Lauf vorbei"
	result_title.color = Color8(255, 220, 110) if new_record else StonehubStyle.TEXT
	result_rows["hoehe"].text = "%d M" % run.max_m
	result_rows["punkte"].text = D.fmt(run.score())
	result_rows["caps"].text = "%d" % run.caps
	result_rows["gegner"].text = "%d" % run.kills + (" (beste Serie ×%d)" % run.best_chain if run.best_chain > 1 else "")
	result_rows["zeit"].text = "%d:%02d" % [int(run.time) / 60, int(run.time) % 60]
	result_rows["figur"].text = "%s · Bestes %d M" % [c["name"], int(records[char_id][0])]
	var notes: Array[String] = []
	if unlocked_now.size() > 0:
		notes.append("Freigeschaltet: " + ", ".join(unlocked_now))
	else:
		for ch: Dictionary in D.CHARACTERS:
			if best_m < int(ch["unlock"]):
				notes.append("Nächste Figur bei %d M" % int(ch["unlock"]))
				break
	result_note.text = " · ".join(notes)
	result_menu.open(0)
	StonehubSound.music(MUSIC, 1.0)
	if new_record:
		StonehubSound.play("jp_record")


func _on_result(i: int) -> void:
	match i:
		0:
			start_run()
		1:
			_hide_all()
			help_from = State.RESULT
			state = State.SELECT
			select.open(char_id, best_m, records)
		2:
			_show_title()
		_:
			_to_main_menu()


func _to_main_menu() -> void:
	set_physics_process(false)
	set_process(false)
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Oberfläche ------------------------------------------------------------------------------------

func _layer_root(n: int) -> Control:
	var cl := CanvasLayer.new()
	cl.layer = n
	add_child(cl)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cl.add_child(root)
	return root


func _build_title() -> void:
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.05, 0.12, 0.22)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(shade)
	logo = JPLogo.new()
	logo.position = Vector2(640, 64)
	title_root.add_child(logo)
	var sub := PixelText.new("Klettere aus der Stadt, bevor der Nebel dich holt", 3.0, Color8(255, 255, 255), PixelText.Align.CENTER)
	sub.shadow_color = Color(0.06, 0.14, 0.36, 0.9)
	sub.position = Vector2(640, 196)
	title_root.add_child(sub)
	title_menu = JPMenu.new()
	title_root.add_child(title_menu)
	title_menu.setup("", "", ["Spielen", "Figur wählen", "Steuerung", "Zurück zum Hauptmenü"], ["", "", "", ""], "Hauptmenü",
		Rect2(340, 270, 600, 4 * JPMenu.ROW_H + 48.0), false)
	title_menu.chosen.connect(_on_title)
	title_menu.back.connect(_to_main_menu)
	var info := JPMenu.make_panel()
	info.position = Vector2(340, 580)
	info.size = Vector2(600, 104)
	title_root.add_child(info)
	title_info = PixelText.new("", 3.5, StonehubStyle.TEXT, PixelText.Align.CENTER)
	title_info.position = Vector2(640, 600)
	title_root.add_child(title_info)
	title_info2 = PixelText.new("", 2.5, StonehubStyle.TEXT_DIM, PixelText.Align.CENTER)
	title_info2.position = Vector2(640, 646)
	title_root.add_child(title_info2)


func _build_help() -> void:
	help_root = Control.new()
	help_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(help_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.05, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_root.add_child(dim)
	var panel := JPMenu.make_panel()
	panel.position = Vector2(150, 60)
	panel.size = Vector2(980, 640)
	help_root.add_child(panel)
	var t := PixelText.new("Steuerung", 7.0, StonehubStyle.TEXT)
	t.position = Vector2(190, 90)
	help_root.add_child(t)
	var rows := [
		["Laufen", "Linker Stick / Steuerkreuz"],
		["Springen (gehalten höher)", "A"],
		["Sprinten (Anlauf = höher)", "X, RB oder RT halten"],
		["Durch Plattform fallen", "Runter + A"],
		["Pause", "Start"],
	]
	var y := 180.0
	for r: Array in rows:
		var a := PixelText.new(r[0], 3.0, StonehubStyle.TEXT_DIM)
		a.position = Vector2(200, y)
		help_root.add_child(a)
		var b := PixelText.new(r[1], 3.0, StonehubStyle.TEXT, PixelText.Align.RIGHT)
		b.position = Vector2(1080, y)
		help_root.add_child(b)
		y += 40.0
	var tips := StonehubStyle.make_label("Gegner besiegst du durch Draufspringen (mehrere ohne Landung zählen mehr). Dornen nie berühren. "
		+ "Versorgungskisten von unten anstoßen. Der Giftnebel steigt immer weiter – nicht trödeln! "
		+ "Ein Absturz kostet ein Herz, danach geht es auf einer sicheren Plattform weiter. "
		+ "Bröckelbalkone stürzen kurz nach dem Betreten ein, Rostgerüste sinken, Ranken ziehen sich zurück. "
		+ "Ab 120 m fallen Trümmer, ab 200 m kommen Böen, ab 500 m fällt der Strom aus.", 24, StonehubStyle.TEXT)
	tips.position = Vector2(200, 400)
	tips.size = Vector2(880, 260)
	tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_root.add_child(tips)
	var footer := Node2D.new()
	footer.position = Vector2(120, 732)
	help_root.add_child(footer)
	footer.add_child(JPMenu.button_hint("B", "Zurück", 0.0))
	help_root.visible = false


func _build_pause() -> void:
	var root := _layer_root(10)
	pause_menu = JPMenu.new()
	root.add_child(pause_menu)
	pause_menu.setup("Pause", "", ["Weiter", "Neu starten", "Steuerung", "Zum Titelbild", "Zurück zum Hauptmenü"], [], "Weiter")
	pause_menu.chosen.connect(_on_pause)
	pause_menu.back.connect(_resume)
	pause_menu.close()


func _build_result() -> void:
	result_root = _layer_root(9)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.05, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_root.add_child(dim)
	var panel := JPMenu.make_panel()
	panel.position = Vector2(110, 60)
	panel.size = Vector2(560, 560)
	result_root.add_child(panel)
	result_title = PixelText.new("Lauf vorbei", 7.0, StonehubStyle.TEXT)
	result_title.position = Vector2(150, 90)
	result_root.add_child(result_title)
	var rows := [["hoehe", "Höhe"], ["punkte", "Punkte"], ["caps", "Kronkorken"], ["gegner", "Gegner"], ["zeit", "Zeit"], ["figur", "Figur"]]
	var y := 190.0
	for r: Array in rows:
		var l := PixelText.new(r[1], 3.0, StonehubStyle.TEXT_DIM)
		l.position = Vector2(150, y)
		result_root.add_child(l)
		var v := PixelText.new("", 3.5 if r[0] != "figur" else 2.5, StonehubStyle.TEXT, PixelText.Align.RIGHT)
		v.position = Vector2(630, y - 2.0)
		result_root.add_child(v)
		result_rows[r[0]] = v
		y += 56.0
	result_note = PixelText.new("", 2.5, Color8(255, 220, 110))
	result_note.position = Vector2(150, 560)
	result_root.add_child(result_note)
	result_menu = JPMenu.new()
	result_root.add_child(result_menu)
	result_menu.setup("", "", ["Nochmal", "Figur wählen", "Zum Titelbild", "Hauptmenü"], [], "Titelbild",
		Rect2(700, 260, 470, 4 * JPMenu.ROW_H + 48.0), false)
	result_menu.chosen.connect(_on_result)
	result_menu.back.connect(_show_title)
	result_root.visible = false
	result_menu.close()


# --- Rekorde und Figuren ------------------------------------------------------------------------------

var _saved_best := 0
var _start_best := 0
var _start_score := 0


func _load() -> void:
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(save_path) or cfg.load(save_path) != OK:
		return
	best_m = int(cfg.get_value("rekorde", "hoehe", 0))
	best_score = int(cfg.get_value("rekorde", "punkte", 0))
	_saved_best = best_m
	for c: Dictionary in D.CHARACTERS:
		var id: String = c["id"]
		records[id] = [int(cfg.get_value("figuren", "hoehe_" + id, 0)), int(cfg.get_value("figuren", "punkte_" + id, 0))]
	for k: String in stats.keys():
		stats[k] = int(cfg.get_value("statistik", k, 0))
	var sel := String(cfg.get_value("figuren", "auswahl", "kim"))
	if best_m >= int(D.character(sel)["unlock"]):
		char_id = D.character(sel)["id"]


func _save() -> void:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(save_path):
		cfg.load(save_path)   # Unbekanntes aus neueren Versionen bleibt erhalten
	cfg.set_value("rekorde", "hoehe", best_m)
	cfg.set_value("rekorde", "punkte", best_score)
	for id: String in records:
		cfg.set_value("figuren", "hoehe_" + id, int(records[id][0]))
		cfg.set_value("figuren", "punkte_" + id, int(records[id][1]))
	cfg.set_value("figuren", "auswahl", char_id)
	for k: String in stats.keys():
		cfg.set_value("statistik", k, int(stats[k]))
	cfg.save(save_path)
	_saved_best = best_m


## Für Tests: Spielstand-Datei umstellen und neu laden.
func use_save(path: String) -> void:
	save_path = path
	best_m = 0
	best_score = 0
	_saved_best = 0
	records = {}
	char_id = "kim"
	for k: String in stats.keys():
		stats[k] = 0
	_load()
	_refresh_title()
