extends Node
## Bodenlos – 2D-Jump-&-Run ohne Gegner. Ziel: möglichst viele Aktionen in der Luft aneinanderreihen.
##
## Punkte (Kombo + Zeitbonus):
##   Jede Luftaktion gibt Grundpunkte und erhöht die Kombo um 1. Bei der Landung werden
##   Grundpunkte × Kombo gutgeschrieben. Fällt man in einen Abgrund, ist die offene Kombo weg.
##   Dieselbe Wand oder Feder zählt erst wieder, nachdem eine andere Wand/Feder dazwischen lag.
##   Im Ziel: Zeitbonus = 100 Punkte je Sekunde unter der Zielzeit des Levels.
## Ablauf: Levelauswahl → Spielen → Ziel-Feier → Figur geht ins Haus →
##   Nächstes Level (vorausgewählt, fehlt nach dem letzten Level) / Nochmal spielen / Hauptmenü.
## Klettern an Baumstämmen ist punktneutral: die Kombo bleibt offen, gibt aber keine Punkte.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_bodenlos"
const HINT := "A Springen · X Dash · Start Pause"
const HINT_TREES := "A Springen · X Dash · Hoch Klettern · Start Pause"
const SAVE_FILE := "user://bodenlos.cfg"

const POINTS := {"double": 100, "wall": 150, "dash": 100, "spring": 150, "coin": 50}
const ACTION_NAMES := {"double": "Doppelsprung", "wall": "Wandsprung", "dash": "Dash", "spring": "Feder", "coin": "Münze"}
const TIME_BONUS_PER_SECOND := 100
const ZOOM := 4.0
const COUNT_UP_TIME := 1.6

enum State { SELECT, PLAY, PAUSE, GOAL, WALK, END }

var state := State.SELECT
var level_index := 0
var level: Dictionary
var records := {}  ## Level-Index → bester Gesamtpunktestand

var world: BodenlosWorld
var player: BodenlosPlayer
var camera: Camera2D
var fx: Node2D  ## Effekte in der Welt (Punkte-Popups)

# Spielstand
var score := 0
var combo_count := 0
var combo_points := 0
var best_combo := 0
var last_source := ""
var coins_got := 0
var time := 0.0
var timer_running := false
var input_block := 0.0
var safe_pos := Vector2.ZERO
var time_bonus := 0
var total := 0
var new_record := false

# Oberfläche
var hud: Control
var hud_score: PixelText
var hud_time: PixelText
var hud_par: PixelText
var hud_coins: PixelText
var hud_combo: PixelText
var hud_pending: PixelText
var hud_double: PixelText
var hud_dash: PixelText
var hud_intro: PixelText
var hud_hint: PixelText
var hud_bank: PixelText
var bank_tween: Tween

var menu_select: BodenlosMenu
var menu_pause: BodenlosMenu
var menu_end: BodenlosMenu
var menu_root: Control
var end_actions: Array[String] = []  ## Aktion je Eintrag im Endmenü: "next", "again", "main"
var goal_layer: Control
var goal_rows := {}
var goal_record: PixelText
var goal_hint: Node2D
var confetti: Node2D
var confetti_parts: Array = []
var goal_time := 0.0
var walk_time := 0.0
var walk_phase := 0
var fresh_level := -1  ## Level frisch geladen und noch unberührt
var pause_frame := -1
var popup_stack := 0
var popup_last_ms := 0


func _ready() -> void:
	OS.low_processor_usage_mode = false  # im Spiel wird jedes Bild gezeichnet (V-Sync begrenzt)
	StonehubInput.ensure_menu_actions()
	_setup_input()
	_load_records()
	BodenlosArt.ensure()

	camera = Camera2D.new()
	camera.zoom = Vector2(ZOOM, ZOOM)
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	add_child(camera)

	_build_hud()
	_build_menus()
	_build_goal_screen()

	_load_level(0)
	_show_select()
	StonehubSound.music(MUSIC)


func _setup_input() -> void:
	var I := StonehubInput
	I.add("bl_left", [I.key(KEY_LEFT), I.key(KEY_A), I.joy_button(JOY_BUTTON_DPAD_LEFT), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.35)
	I.add("bl_right", [I.key(KEY_RIGHT), I.key(KEY_D), I.joy_button(JOY_BUTTON_DPAD_RIGHT), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.35)
	I.add("bl_jump", [I.key(KEY_SPACE), I.joy_button(JOY_BUTTON_A)])
	I.add("bl_up", [I.key(KEY_UP), I.key(KEY_W), I.joy_button(JOY_BUTTON_DPAD_UP), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.35)
	I.add("bl_down", [I.key(KEY_DOWN), I.key(KEY_S), I.joy_button(JOY_BUTTON_DPAD_DOWN), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.35)
	I.add("bl_dash", [I.key(KEY_SHIFT), I.key(KEY_J), I.joy_button(JOY_BUTTON_X), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("bl_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# --- Level ------------------------------------------------------------------------

func _load_level(i: int) -> void:
	level_index = i
	fresh_level = i
	level = BodenlosLevels.get_level(i)
	if world:
		world.queue_free()
		remove_child(world)
	world = BodenlosWorld.new()
	add_child(world)
	move_child(world, 0)
	world.setup(level)

	fx = Node2D.new()
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # Popups werden per Tween bewegt
	player = BodenlosPlayer.new()
	player.world = world
	world.add_child(player)
	world.add_child(fx)
	player.action.connect(_on_action)
	player.landed.connect(_on_landed)
	player.coins_collected.connect(_on_coins)
	player.fell.connect(_on_fell)
	player.sound.connect(func(n: String): StonehubSound.play(n))

	var start: Vector2i = level["start"]
	safe_pos = Vector2(start.x * 16 + 8, (start.y + 1) * 16)
	player.place(safe_pos)

	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(world.pixel_width())
	camera.limit_bottom = int(world.pixel_height())
	camera.position = _camera_target()
	camera.reset_physics_interpolation()

	score = 0
	combo_count = 0
	combo_points = 0
	best_combo = 0
	last_source = ""
	coins_got = 0
	time = 0.0
	timer_running = false
	input_block = 0.25
	hud_par.text = "Zielzeit " + _fmt_time(level["par"])
	_update_hud()


func _start_level(i: int) -> void:
	if fresh_level != i:
		_load_level(i)
	fresh_level = -1
	menu_select.close()
	menu_end.close()
	goal_layer.visible = false
	hud.visible = true
	state = State.PLAY
	StonehubSound.music(MUSIC)
	hud_intro.text = "Level %d · %s" % [i + 1, level["name"]]
	hud_hint.text = HINT_TREES if _has_trees() else HINT
	hud_intro.modulate.a = 1.0
	hud_hint.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(hud_intro, "modulate:a", 0.0, 0.5)
	var tw2 := create_tween()
	tw2.tween_interval(5.0)
	tw2.tween_property(hud_hint, "modulate:a", 0.0, 0.6)


# --- Spielschleife (fester Takt) -----------------------------------------------------

func _physics_process(delta: float) -> void:
	if state == State.PAUSE or state == State.SELECT or state == State.END:
		return
	if state == State.PLAY and Input.is_action_just_pressed("bl_pause"):
		_pause()
		return

	input_block = maxf(input_block - delta, 0.0)
	var x := Input.get_axis("bl_left", "bl_right")
	player.input_x = signf(x) if absf(x) > 0.3 else 0.0
	# hoch/runter (Klettern) nur, wenn der Stick deutlicher senkrecht als waagerecht steht –
	# so greift man beim schrägen Laufen/Springen nicht aus Versehen einen Stamm
	var y := Input.get_axis("bl_up", "bl_down")
	player.input_y = signf(y) if absf(y) > 0.6 and absf(y) >= absf(x) * 0.8 else 0.0
	player.input_jump_pressed = Input.is_action_just_pressed("bl_jump") and input_block <= 0.0
	player.input_jump_held = Input.is_action_pressed("bl_jump")
	player.input_dash_pressed = Input.is_action_just_pressed("bl_dash") and input_block <= 0.0

	if state == State.PLAY and not timer_running and input_block <= 0.0:
		if player.input_x != 0.0 or player.input_y != 0.0 or player.input_jump_pressed or player.input_dash_pressed:
			timer_running = true
	if timer_running and state == State.PLAY:
		time += delta

	player.step(delta)
	world.advance(delta)

	if state == State.PLAY:
		_remember_safe_spot()
		if player.position.x >= world.goal_x():
			_finish()
	elif state == State.WALK:
		_walk_step(delta)

	camera.position = camera.position.lerp(_camera_target(), 1.0 - exp(-7.0 * delta))
	_update_hud()


func _camera_target() -> Vector2:
	var look := player.facing * 28.0
	if state == State.WALK or state == State.GOAL:
		look = 0.0
	return player.position + Vector2(look, -24.0)


func _remember_safe_spot() -> void:
	if not player.on_ground:
		return
	var cx := floori(player.position.x / 16.0)
	var cy := floori((player.position.y + 1.0) / 16.0)
	var stand := world.is_solid(cx, cy) or world.is_oneway_top(cx, cy)
	if stand and not world.is_solid(cx, cy - 1):
		safe_pos = Vector2(cx * 16 + 8, cy * 16)


func _has_trees() -> bool:
	for row: String in level["rows"]:
		if row.contains("T"):
			return true
	return false


# --- Punkte ---------------------------------------------------------------------------

func _on_action(kind: String, source: String) -> void:
	if state != State.PLAY:
		return
	if source != "" and source == last_source:
		StonehubSound.play("bl_nope", -6.0)
		_popup("Zählt nicht doppelt", StonehubStyle.TEXT_DIM)
		return
	if source != "":
		last_source = source
	_add_combo(kind, POINTS[kind])


func _on_coins(count: int) -> void:
	coins_got += count
	StonehubSound.play("bl_coin", -3.0)
	if state != State.PLAY:
		return
	if player.on_ground:
		score += POINTS["coin"] * count
		_popup("+%d" % (POINTS["coin"] * count), Color8(255, 226, 120))
	else:
		for i in count:
			_add_combo("coin", POINTS["coin"])


func _add_combo(kind: String, pts: int) -> void:
	combo_count += 1
	combo_points += pts
	_popup("%s +%d" % [ACTION_NAMES[kind], pts], Color8(255, 226, 120) if kind == "coin" else StonehubStyle.ACCENT)
	hud_combo.scale = Vector2(1.25, 1.25)
	create_tween().tween_property(hud_combo, "scale", Vector2.ONE, 0.15)


func _on_landed() -> void:
	_bank()


## Offene Kombo gutschreiben.
func _bank() -> void:
	last_source = ""
	if combo_count == 0:
		return
	var gained := combo_points * combo_count
	score += gained
	best_combo = maxi(best_combo, combo_count)
	StonehubSound.play("bl_bank")
	_show_bank("+%s" % _fmt(gained), combo_count)
	combo_count = 0
	combo_points = 0


func _on_fell() -> void:
	if state != State.PLAY and state != State.GOAL and state != State.WALK:
		return
	StonehubSound.play("bl_lost")
	if combo_count > 0:
		_popup("Kombo verloren", Color8(255, 140, 130))
	combo_count = 0
	combo_points = 0
	last_source = ""
	player.place(safe_pos)
	camera.reset_physics_interpolation()


# --- Ziel, Feier, Haus --------------------------------------------------------------------

func _finish() -> void:
	_bank()
	state = State.GOAL
	timer_running = false
	player.controlled = false
	player.auto_x = 0.0
	time_bonus = int(maxf(0.0, level["par"] - time) * TIME_BONUS_PER_SECOND)
	total = score + time_bonus
	var old: int = records.get(level_index, 0)
	new_record = total > old
	if new_record:
		records[level_index] = total
		_save_records()
	StonehubSound.stop_music(0.1)
	StonehubSound.play("bl_goal")
	_open_goal_screen()


func _open_goal_screen() -> void:
	hud.visible = false
	goal_layer.visible = true
	goal_time = 0.0
	goal_rows["time"][1].text = "%s / %s" % [_fmt_time(time), _fmt_time(level["par"])]
	goal_rows["coins"][1].text = "%d / %d" % [coins_got, world.coin_total]
	goal_rows["combo"][1].text = "×%d" % best_combo
	goal_record.text = "Neuer Rekord!" if new_record else "Rekord " + _fmt(records.get(level_index, 0))
	goal_record.color = StonehubStyle.ACCENT if new_record else StonehubStyle.TEXT_DIM
	goal_hint.visible = false
	_set_goal_counts(0.0)
	confetti_parts.clear()
	for i in 90:
		confetti_parts.append({
			"p": Vector2(randf_range(80, 1200), randf_range(-400, -20)),
			"v": Vector2(randf_range(-60, 60), randf_range(140, 300)),
			"c": [StonehubStyle.ACCENT, Color8(255, 226, 120), Color8(255, 140, 130), Color8(140, 200, 255), Color.WHITE][i % 5],
			"s": randf_range(0.0, TAU),
		})


func _set_goal_counts(t: float) -> void:
	var k := clampf(t, 0.0, 1.0)
	goal_rows["score"][1].text = _fmt(int(score * k))
	goal_rows["bonus"][1].text = "+" + _fmt(int(time_bonus * k))
	goal_rows["total"][1].text = _fmt(int(total * k))
	goal_record.visible = k >= 1.0


func _process(delta: float) -> void:
	match state:
		State.GOAL:
			_goal_process(delta)
		State.PAUSE:
			if Input.is_action_just_pressed("bl_pause") and Engine.get_process_frames() != pause_frame:
				_resume()


func _goal_process(delta: float) -> void:
	var before := goal_time / COUNT_UP_TIME
	goal_time += delta
	var k := goal_time / COUNT_UP_TIME
	_set_goal_counts(k)
	# Zähl-Ticks während des Hochzählens, am Ende ggf. Rekord-Klang
	if k < 1.0 and int(goal_time / 0.06) != int((goal_time - delta) / 0.06):
		StonehubSound.play("bl_tick", -8.0)
	if before < 1.0 and k >= 1.0 and new_record:
		StonehubSound.play("bl_record")
	if k >= 1.0:
		goal_hint.visible = true
		if new_record:
			goal_record.modulate.a = 1.0 if int(goal_time * 3.0) % 2 == 0 else 0.35
	for c: Dictionary in confetti_parts:
		c["p"] += c["v"] * delta
		c["s"] += delta * 6.0
		if c["p"].y > 820.0:
			c["p"].y -= 860.0
	confetti.queue_redraw()
	if Input.is_action_just_pressed("sh_accept") and goal_time > 0.25:
		if k < 1.0:
			goal_time = COUNT_UP_TIME
		else:
			_start_walk()


func _draw_confetti() -> void:
	for c: Dictionary in confetti_parts:
		var w := 10.0 * absf(cos(c["s"])) + 2.0
		confetti.draw_rect(Rect2(c["p"] - Vector2(w / 2.0, 5.0), Vector2(w, 10.0)), c["c"])


func _start_walk() -> void:
	goal_layer.visible = false
	state = State.WALK
	walk_phase = 0
	walk_time = 0.0


## Figur läuft zur Tür, geht hinein, Tür schließt sich, dann Endmenü.
func _walk_step(delta: float) -> void:
	walk_time += delta
	var dx := world.house_door_x - player.position.x
	match walk_phase:
		0:
			if not player.on_ground:
				player.auto_x = 0.0
				return
			if absf(dx) > 2.0:
				player.auto_x = signf(dx)
			else:
				player.auto_x = 0.0
				player.vel.x = 0.0
				player.position.x = world.house_door_x
				world.house_open = true
				StonehubSound.play("bl_door", -4.0)
				walk_phase = 1
				walk_time = 0.0
		1:
			player.set_alpha(clampf(1.0 - (walk_time - 0.15) / 0.35, 0.0, 1.0))
			if walk_time > 0.6:
				player.visible_player = false
				world.house_open = false
				StonehubSound.play("bl_door")
				walk_phase = 2
				walk_time = 0.0
		2:
			if walk_time > 0.45:
				_show_end()


# --- Menüs -------------------------------------------------------------------------------

func _show_select() -> void:
	state = State.SELECT
	hud.visible = false
	goal_layer.visible = false
	for i in BodenlosLevels.count():
		var r: int = records.get(i, 0)
		menu_select.set_detail(i, "Rekord " + _fmt(r) if r > 0 else "Noch kein Rekord")
	menu_select.open(level_index)


func _on_select_chosen(i: int) -> void:
	_start_level(i)


func _pause() -> void:
	state = State.PAUSE
	pause_frame = Engine.get_process_frames()
	hud.visible = false
	StonehubSound.dim_music(true)
	menu_pause.open(0)


func _resume() -> void:
	menu_pause.close()
	hud.visible = true
	StonehubSound.dim_music(false)
	state = State.PLAY
	input_block = 0.15


func _on_pause_chosen(i: int) -> void:
	match i:
		0:
			_resume()
		1:
			menu_pause.close()
			_start_level(level_index)
		2:
			_to_main_menu()


func _show_end() -> void:
	state = State.END
	StonehubSound.music(MUSIC, 1.0)
	_build_end_menu()
	menu_end.open(0)  # erster Eintrag vorausgewählt: „Nächstes Level“, falls vorhanden


func _on_end_chosen(i: int) -> void:
	match end_actions[i]:
		"next":
			_start_level(level_index + 1)
		"again":
			_start_level(level_index)
		_:
			_to_main_menu()


## Endmenü passend zum Level: nach dem letzten Level gibt es kein „Nächstes Level“.
func _build_end_menu() -> void:
	if menu_end:
		menu_end.queue_free()
	var items: Array = []
	var details: Array = []
	end_actions.clear()
	if level_index + 1 < BodenlosLevels.count():
		items.append("Nächstes Level")
		details.append("%d · %s" % [level_index + 2, BodenlosLevels.NAMES[level_index + 1]])
		end_actions.append("next")
	items.append("Nochmal spielen")
	details.append("")
	end_actions.append("again")
	items.append("Zurück zum Hauptmenü")
	details.append("")
	end_actions.append("main")
	menu_end = BodenlosMenu.new()
	menu_root.add_child(menu_end)
	menu_end.setup("Geschafft!", "Wie geht es weiter?", items, details)
	menu_end.set_allow_back(false)
	menu_end.chosen.connect(_on_end_chosen)


func _to_main_menu() -> void:
	set_physics_process(false)
	set_process(false)
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Aufbau der Oberfläche ----------------------------------------------------------------

func _layer(n: int) -> Control:
	var cl := CanvasLayer.new()
	cl.layer = n
	add_child(cl)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # Oberfläche bewegt sich pro Bild
	cl.add_child(root)
	return root


func _text(parent: Node, t: String, pos: Vector2, size_px: float, c: Color, a := PixelText.Align.LEFT) -> PixelText:
	var p := PixelText.new(t, size_px, c, a)
	p.position = pos
	parent.add_child(p)
	return p


func _build_hud() -> void:
	hud = _layer(5)
	var gold := Color8(255, 226, 120)
	_text(hud, "Punkte", Vector2(40, 28), 3.0, StonehubStyle.TEXT_DIM)
	hud_score = _text(hud, "0", Vector2(40, 56), 5.0, StonehubStyle.TEXT)
	hud_time = _text(hud, "0:00.0", Vector2(640, 28), 5.0, StonehubStyle.TEXT, PixelText.Align.CENTER)
	hud_par = _text(hud, "", Vector2(640, 72), 3.0, StonehubStyle.TEXT_DIM, PixelText.Align.CENTER)
	hud_coins = _text(hud, "● 0/0", Vector2(1240, 28), 5.0, gold, PixelText.Align.RIGHT)
	hud_combo = _text(hud, "", Vector2(640, 120), 6.0, StonehubStyle.ACCENT, PixelText.Align.CENTER)
	hud_pending = _text(hud, "", Vector2(640, 172), 4.0, StonehubStyle.TEXT, PixelText.Align.CENTER)
	hud_bank = _text(hud, "", Vector2(640, 220), 7.0, gold, PixelText.Align.CENTER)
	hud_double = _text(hud, "", Vector2(40, 752), 3.0, StonehubStyle.TEXT)
	hud_dash = _text(hud, "", Vector2(350, 752), 3.0, StonehubStyle.TEXT)
	hud_intro = _text(hud, "", Vector2(640, 330), 7.0, StonehubStyle.TEXT, PixelText.Align.CENTER)
	hud_hint = _text(hud, "A Springen · X Dash · Start Pause", Vector2(640, 690), 3.0, StonehubStyle.TEXT, PixelText.Align.CENTER)


func _update_hud() -> void:
	hud_score.text = _fmt(score)
	hud_time.text = _fmt_time(time)
	hud_time.color = StonehubStyle.TEXT if time <= level["par"] else Color8(255, 160, 140)
	hud_coins.text = "● %d/%d" % [coins_got, world.coin_total]
	if combo_count > 0:
		hud_combo.text = "Kombo ×%d" % combo_count
		hud_pending.text = "%d × %d = %s" % [combo_points, combo_count, _fmt(combo_points * combo_count)]
	else:
		hud_combo.text = ""
		hud_pending.text = ""
	hud_double.text = "Doppelsprung " + ("●" if player.can_double else "○")
	hud_double.color = StonehubStyle.TEXT if player.can_double else StonehubStyle.TEXT_DIM
	hud_dash.text = "Dash " + ("●" if player.can_dash else "○")
	hud_dash.color = StonehubStyle.TEXT if player.can_dash else StonehubStyle.TEXT_DIM


func _show_bank(text: String, combo: int) -> void:
	hud_bank.text = text + ("  (×%d)" % combo if combo > 1 else "")
	hud_bank.modulate.a = 1.0
	hud_bank.position.y = 236.0
	hud_bank.scale = Vector2(0.6, 0.6)
	if bank_tween:
		bank_tween.kill()
	bank_tween = create_tween()
	bank_tween.set_parallel()
	bank_tween.tween_property(hud_bank, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bank_tween.tween_property(hud_bank, "position:y", 206.0, 1.0)
	bank_tween.chain().tween_property(hud_bank, "modulate:a", 0.0, 0.35)


## Kleiner Text über der Figur, steigt auf und verblasst.
func _popup(t: String, c: Color) -> void:
	# Mehrere Aktionen kurz hintereinander stapeln sich übereinander statt sich zu überdecken
	var now := Time.get_ticks_msec()
	popup_stack = popup_stack + 1 if now - popup_last_ms < 350 else 0
	popup_last_ms = now
	var p := PixelText.new(t, 0.75, c, PixelText.Align.CENTER)
	p.shadow_color = Color(0, 0, 0, 0.6)
	p.position = player.position + Vector2(0, -24.0 - (popup_stack % 4) * 7.0)
	fx.add_child(p)
	var tw := p.create_tween()
	tw.set_parallel()
	tw.tween_property(p, "position:y", p.position.y - 14.0, 0.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.3).set_delay(0.5)
	tw.chain().tween_callback(p.queue_free)


func _build_menus() -> void:
	var root := _layer(10)
	menu_root = root
	menu_select = BodenlosMenu.new()
	root.add_child(menu_select)
	var names: Array = []
	for i in BodenlosLevels.count():
		names.append("%d  %s" % [i + 1, BodenlosLevels.NAMES[i]])
	menu_select.setup("Bodenlos", "Möglichst lange in der Luft bleiben!", names, [], "Hauptmenü")
	menu_select.chosen.connect(_on_select_chosen)
	menu_select.back.connect(_to_main_menu)
	menu_select.close()

	menu_pause = BodenlosMenu.new()
	root.add_child(menu_pause)
	menu_pause.setup("Pause", "", ["Weiter", "Neu starten", "Zurück zum Hauptmenü"], [], "Weiter")
	menu_pause.chosen.connect(_on_pause_chosen)
	menu_pause.back.connect(_resume)
	menu_pause.close()

	_build_end_menu()
	menu_end.close()


func _build_goal_screen() -> void:
	goal_layer = _layer(9)
	var dim := ColorRect.new()
	dim.color = Color(StonehubStyle.BG_TOP, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_layer.add_child(dim)

	confetti = Node2D.new()
	confetti.draw.connect(_draw_confetti)
	goal_layer.add_child(confetti)

	var panel := StonehubStyle.make_panel()
	var sb := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	sb.bg_color = Color(StonehubStyle.BG_BOTTOM, 0.9)
	sb.border_color = Color(StonehubStyle.ACCENT, 0.4)
	sb.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(300, 190)
	panel.size = Vector2(680, 420)
	goal_layer.add_child(panel)

	_text(goal_layer, "Ziel!", Vector2(640, 70), 14.0, Color8(255, 226, 120), PixelText.Align.CENTER)
	var rows := [
		["score", "Punkte", 4.0],
		["time", "Zeit", 4.0],
		["bonus", "Zeitbonus", 4.0],
		["coins", "Münzen", 4.0],
		["combo", "Beste Kombo", 4.0],
		["total", "Gesamt", 6.0],
	]
	var y := 222.0
	for r: Array in rows:
		if r[0] == "total":
			var line := ColorRect.new()
			line.color = Color(StonehubStyle.ACCENT, 0.5)
			line.position = Vector2(340, y + 2)
			line.size = Vector2(600, 3)
			goal_layer.add_child(line)
			y += 22.0
		var c := StonehubStyle.TEXT if r[0] == "total" else StonehubStyle.TEXT_DIM
		var l := _text(goal_layer, r[1], Vector2(340, y), r[2], c)
		var v := _text(goal_layer, "", Vector2(940, y), r[2], StonehubStyle.TEXT, PixelText.Align.RIGHT)
		goal_rows[r[0]] = [l, v]
		y += 50.0
	goal_record = _text(goal_layer, "", Vector2(640, 630), 5.0, StonehubStyle.ACCENT, PixelText.Align.CENTER)
	goal_hint = BodenlosMenu._button_hint("A", "Weiter", 0.0)
	goal_hint.position = Vector2(120, 716)
	goal_layer.add_child(goal_hint)
	goal_layer.visible = false


# --- Rekorde ----------------------------------------------------------------------------

func _load_records() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_FILE) != OK:
		return
	for i in BodenlosLevels.count():
		records[i] = int(cfg.get_value("rekorde", "level_%d" % (i + 1), 0))


func _save_records() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_FILE)
	for i: int in records:
		cfg.set_value("rekorde", "level_%d" % (i + 1), records[i])
	cfg.save(SAVE_FILE)


# --- Formatierung -------------------------------------------------------------------------

## 12345 → "12.345"
static func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func _fmt_time(t: float) -> String:
	var m := int(t) / 60
	var sec := t - m * 60
	return "%d:%04.1f" % [m, sec]
