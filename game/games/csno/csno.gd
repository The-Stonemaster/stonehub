extends Node3D
## CS:NO – taktischer Low-Poly-Teamshooter: 3 gegen 3 (du + 2 Bots gegen 3 Bots), Bombe legen
## und entschärfen, Kaufmenü mit Geld, Granaten, einstellbare Schwierigkeit und Zielhilfe.
## Beschreibung: spezifikation/cs-no.md (Projekt „Vibedeck“).
##
## Ablauf: Startbildschirm (Kamera fliegt über die Karte) → Match einrichten → Match (16 Runden,
## Seitenwechsel nach 8) → Matchende. Pause (Start): Weiter, Einstellungen, Steuerung, Aufgeben, Hauptmenü.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_csno"
const START_ITEMS := ["Match starten", "Steuerung", "Zurück zum Hauptmenü"]
const SETUP_ITEMS := ["Schwierigkeit", "Seite", "Zielhilfe", "Empfindlichkeit", "Match starten"]
const PAUSE_ITEMS := ["Weiter", "Einstellungen", "Steuerung", "Match aufgeben", "Zurück zum Hauptmenü"]
const OPTION_ITEMS := ["Zielhilfe", "Empfindlichkeit"]
const END_ITEMS := ["Neues Match", "Punktetabelle", "Startbildschirm", "Zurück zum Hauptmenü"]
const FOV := 70.0
const LOOK_SPEED := 3.1             ## rad/s bei vollem Stick und Empfindlichkeit 5
const MOUSE_SPEED := 0.0022
## Zielhilfe je Stufe: [Abbremsen über Gegnern, Mitziehen]
const ASSIST := [[0.0, 0.0], [0.25, 0.14], [0.42, 0.28], [0.58, 0.42]]

enum State { LOADING, START, SETUP, PLAY, PAUSE, OPTIONS, HELP, END, SCORES_END }

var state := State.LOADING
var map: CSMap
var match_node: CSMatch
var player: CSAgent
var models: Array[CSModel] = []
var viewmodel: CSViewModel
var cam: Camera3D
var fx: CSEffects
var sfx: CSAudio
var hud: CSHud
var buy: CSBuy
var score: CSScore
var help: CSHelp
var start_menu: CSMenu
var setup_menu: CSMenu
var pause_menu: CSMenu
var options_menu: CSMenu
var end_menu: CSMenu
var _ui: Control
var _logo: Control
var _loading: Control
var _test_mode := false
var player_input := true            ## Tests steuern die Figur selbst
var help_return := State.START

var _mouse := Vector2.ZERO
var _look_delta := Vector2.ZERO
var _stick_hold := 0.0
var _last_input_mouse := false
var _assist_target: CSAgent
var _assist_prev := Vector2.INF
var _fly_t := 0.0
var _spectate: CSAgent
var _death_t := 0.0
var _cam_yaw := 0.0
var _cam_pitch := 0.0
var _scores_held := false


func _ready() -> void:
	OS.low_processor_usage_mode = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().msaa_3d = Viewport.MSAA_4X
	StonehubInput.ensure_menu_actions()
	setup_input()
	CSSettings.load_settings()
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(_ui)
	_loading = _make_loading()
	_ui.add_child(_loading)
	if not _test_mode:
		StonehubSound.music(MUSIC, 1.0)
		StonehubSound.dim_music(false)
		await get_tree().process_frame
		await get_tree().process_frame
	_build()


static func setup_input() -> void:
	var I := StonehubInput
	I.add("cs_left", [I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.14)
	I.add("cs_right", [I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.14)
	I.add("cs_fwd", [I.key(KEY_W), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.14)
	I.add("cs_back", [I.key(KEY_S), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.14)
	I.add("cs_look_left", [I.key(KEY_LEFT), I.joy_axis(JOY_AXIS_RIGHT_X, -1.0)], 0.1)
	I.add("cs_look_right", [I.key(KEY_RIGHT), I.joy_axis(JOY_AXIS_RIGHT_X, 1.0)], 0.1)
	I.add("cs_look_up", [I.key(KEY_UP), I.joy_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.1)
	I.add("cs_look_down", [I.key(KEY_DOWN), I.joy_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.1)
	I.add("cs_fire", [_mouse_btn(MOUSE_BUTTON_LEFT), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.3)
	I.add("cs_fire2", [_mouse_btn(MOUSE_BUTTON_RIGHT), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.3)
	I.add("cs_jump", [I.key(KEY_SPACE), I.joy_button(JOY_BUTTON_A)])
	I.add("cs_crouch", [I.key(KEY_CTRL), I.joy_button(JOY_BUTTON_B)])
	I.add("cs_walk", [I.key(KEY_SHIFT)])
	I.add("cs_use", [I.key(KEY_E), I.joy_button(JOY_BUTTON_X)])
	I.add("cs_reload", [I.key(KEY_R)])
	I.add("cs_swap", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_Y), _mouse_btn(MOUSE_BUTTON_WHEEL_UP)])
	I.add("cs_slot1", [I.key(KEY_1)])
	I.add("cs_slot2", [I.key(KEY_2)])
	I.add("cs_knife", [I.key(KEY_3), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("cs_grenade", [I.key(KEY_4), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER), _mouse_btn(MOUSE_BUTTON_WHEEL_DOWN)])
	I.add("cs_buy", [I.key(KEY_B), I.joy_button(JOY_BUTTON_DPAD_UP)])
	I.add("cs_drop", [I.key(KEY_G), I.joy_button(JOY_BUTTON_DPAD_DOWN)])
	I.add("cs_drop_bomb", [I.key(KEY_H), I.joy_button(JOY_BUTTON_DPAD_RIGHT)])
	I.add("cs_scores", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_BACK)])
	I.add("cs_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


static func _mouse_btn(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	return e


func _make_loading() -> Control:
	var root := ColorRect.new()
	root.color = StonehubStyle.BG_TOP
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := PixelText.new("CS:NO", 12.0, CSUi.AMBER, PixelText.Align.CENTER)
	t.position = Vector2(640, 300)
	root.add_child(t)
	var s := CSUi.label("Karte wird gebaut …", 22, CSUi.DIM)
	CSUi.place(root, s, Vector2(0, 420), Vector2(1280, 40))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return root


func _build() -> void:
	map = CSMap.new()
	map.process_mode = Node.PROCESS_MODE_PAUSABLE
	map.build(true)
	add_child(map)
	CSMap.make_environment(self)
	cam = Camera3D.new()
	cam.name = "Kamera"
	cam.fov = FOV
	cam.near = 0.03
	cam.far = 260.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	# Oberfläche
	start_menu = _menu("Start", "3 gegen 3 · Bombe legen und entschärfen", START_ITEMS, "Hauptmenü", 520.0, Vector2(80, 240))
	start_menu.chosen.connect(_on_start_chosen)
	start_menu.back.connect(to_main_menu)
	setup_menu = _menu("Match einrichten", "Links/rechts ändert die Werte", SETUP_ITEMS, "Zurück", 640.0, Vector2(80, 180))
	setup_menu.set_values(0, CSSettings.DIFFICULTY, CSSettings.difficulty)
	setup_menu.set_values(1, CSSettings.SIDES, CSSettings.side)
	setup_menu.set_values(2, CSSettings.ASSIST, CSSettings.assist)
	setup_menu.set_values(3, range(CSSettings.SENS_MIN, CSSettings.SENS_MAX + 1).map(func(v): return str(v)), CSSettings.sensitivity - CSSettings.SENS_MIN)
	setup_menu.chosen.connect(_on_setup_chosen)
	setup_menu.changed.connect(_on_setup_changed)
	setup_menu.back.connect(open_start)
	help = CSHelp.new()
	_ui.add_child(help)
	help.setup()
	help.back.connect(_close_help)
	_logo = _make_logo()
	_ui.add_child(_logo)
	_ui.move_child(_logo, 0)
	_loading.queue_free()
	_loading = null
	open_start()


func _menu(title: String, sub: String, items: Array, back_hint: String, width: float, pos := Vector2(-1, -1), dim := false) -> CSMenu:
	var m := CSMenu.new()
	_ui.add_child(m)
	m.setup(title, sub, items, back_hint, width, pos, dim)
	return m


func _make_logo() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := PixelText.new("CS:NO", 14.0, CSUi.AMBER, PixelText.Align.LEFT)
	t.position = Vector2(84, 70)
	root.add_child(t)
	var s := CSUi.label("Low-Poly-Shooter · Karte „Oase“", 22, CSUi.TEXT, 6)
	CSUi.place(root, s, Vector2(88, 180))
	return root


# --- Startbildschirm und Einrichten -------------------------------------------------------------

func open_start() -> void:
	state = State.START
	_end_match()
	setup_menu.close()
	_logo.visible = true
	start_menu.open(0)
	_capture_mouse(false)
	if not _test_mode:
		StonehubSound.music(MUSIC, 0.8)
		StonehubSound.dim_music(false)


func _on_start_chosen(i: int) -> void:
	match i:
		0:
			start_menu.close()
			state = State.SETUP
			setup_menu.open(SETUP_ITEMS.size() - 1)
		1:
			start_menu.close()
			help_return = State.START
			state = State.HELP
			help.open()
		_:
			to_main_menu()


func _on_setup_changed(row: int, v: int) -> void:
	match row:
		0: CSSettings.difficulty = v
		1: CSSettings.side = v
		2: CSSettings.assist = v
		3: CSSettings.sensitivity = v + CSSettings.SENS_MIN
	CSSettings.save_settings()


func _on_setup_chosen(i: int) -> void:
	if i == SETUP_ITEMS.size() - 1:
		start_match()


func _close_help() -> void:
	help.close()
	if help_return == State.PAUSE:
		state = State.PAUSE
		pause_menu.open(2)
	else:
		open_start()
		start_menu.open(1)


# --- Match ------------------------------------------------------------------------------------

## Neues Match mit den gewählten Einstellungen.
func start_match(seed_value := -1) -> void:
	_end_match()
	setup_menu.close()
	start_menu.close()
	_logo.visible = false
	var side := CSSettings.side
	if side == 2:
		side = randi() % 2
	if seed_value < 0:
		seed_value = randi()
	match_node = CSMatch.new()
	match_node.name = "Match"
	match_node.process_mode = Node.PROCESS_MODE_PAUSABLE
	match_node.auto_step = false
	add_child(match_node)
	match_node.setup(map, side, CSSettings.difficulty, seed_value)
	player = match_node.player
	for a in match_node.agents:
		var mdl := CSModel.new()
		mdl.name = "Modell_" + a.display_name
		add_child(mdl)
		mdl.setup(a)
		models.append(mdl)
	viewmodel = CSViewModel.new()
	cam.add_child(viewmodel)
	viewmodel.setup(player)
	fx = CSEffects.new()
	add_child(fx)
	fx.setup(match_node)
	fx.viewer = player
	fx.camera = cam
	sfx = CSAudio.new()
	add_child(sfx)
	sfx.setup(match_node)
	sfx.viewer = player
	sfx.enabled = not _test_mode
	hud = CSHud.new()
	_ui.add_child(hud)
	_ui.move_child(hud, 0)
	hud.setup(match_node, player)
	hud.fov = FOV
	hud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	buy = CSBuy.new()
	_ui.add_child(buy)
	buy.setup(match_node, player)
	buy.closed.connect(_on_buy_closed)
	score = CSScore.new()
	_ui.add_child(score)
	score.setup(match_node, player)
	pause_menu = _menu("Pause", "", PAUSE_ITEMS, "Weiter", 560.0, Vector2(-1, -1), true)
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(resume)
	options_menu = _menu("Einstellungen", "Links/rechts ändert die Werte", OPTION_ITEMS, "Zurück", 600.0, Vector2(-1, -1), true)
	options_menu.set_values(0, CSSettings.ASSIST, CSSettings.assist)
	options_menu.set_values(1, range(CSSettings.SENS_MIN, CSSettings.SENS_MAX + 1).map(func(v): return str(v)), CSSettings.sensitivity - CSSettings.SENS_MIN)
	options_menu.changed.connect(_on_options_changed)
	options_menu.back.connect(_close_options)
	end_menu = _menu("Matchende", "", END_ITEMS, "Startbildschirm", 560.0, Vector2(-1, -1), true)
	end_menu.chosen.connect(_on_end_chosen)
	end_menu.back.connect(open_start)
	# Menüs über der Anzeige, Steuerung ganz oben
	_ui.move_child(help, _ui.get_child_count() - 1)
	match_node.event.connect(_on_match_event)
	state = State.PLAY
	_spectate = null
	_capture_mouse(true)
	if not _test_mode:
		StonehubSound.stop_music(1.0)
	match_node.start_match()


func _end_match() -> void:
	get_tree().paused = false
	if match_node == null:
		return
	for n: Node in [match_node, viewmodel, fx, sfx, hud, buy, score, pause_menu, options_menu, end_menu]:
		if n != null and is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.queue_free()
	for mdl in models:
		mdl.queue_free()
	models.clear()
	match_node = null
	player = null
	viewmodel = null
	fx = null
	sfx = null
	hud = null
	buy = null
	score = null
	pause_menu = null
	options_menu = null
	end_menu = null
	cam.fov = FOV


func _on_match_event(kind: String, d: Dictionary) -> void:
	match kind:
		"round_start":
			_spectate = null
			_death_t = 0.0
			if match_node.is_last_round_of_half():
				hud.toast("Letzte Runde der Halbzeit", CSUi.AMBER, 3.0)
			elif match_node.is_match_point(0) or match_node.is_match_point(1):
				hud.toast("Matchpunkt", CSUi.AMBER, 3.0)
			if not _test_mode:
				StonehubSound.play("cs_round_start", -4.0)
		"round_end":
			var side: int = d["winner_side"]
			var title := "TERRORISTEN GEWINNEN" if side == CSTeam.T else "ANTI-TERROR GEWINNT"
			var reasons := {"elimination": "Alle Gegner ausgeschaltet", "bomb": "Die Bombe ist explodiert",
				"defuse": "Die Bombe wurde entschärft", "time": "Die Zeit ist abgelaufen"}
			hud.big_message(title, reasons.get(d["reason"], ""), CSTeam.color(side), 4.5)
			if buy.active:
				buy.close()
			if not _test_mode:
				StonehubSound.play("cs_win" if d["winner_squad"] == 0 else "cs_lose", -2.0)
		"planted":
			hud.big_message("BOMBE GELEGT", "40 Sekunden bis zur Explosion", CSUi.RED, 2.5)
		"halftime":
			hud.big_message("SEITENWECHSEL", "Du spielst jetzt als " + CSTeam.NAMES[player.team], StonehubStyle.ACCENT, 4.0)
		"match_end":
			_open_end(int(d["winner"]))
		"kill":
			if d["victim"] == player:
				_death_t = 0.0
				if buy.active:
					buy.close()


# --- Eingaben im Spiel --------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse += (event as InputEventMouseMotion).relative
		_last_input_mouse = true
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if (jm.axis == JOY_AXIS_RIGHT_X or jm.axis == JOY_AXIS_RIGHT_Y) and absf(jm.axis_value) > 0.2:
			_last_input_mouse = false
	# Start schließt die Pause wieder (nicht im Bild, in dem sie geöffnet wurde)
	if state == State.PAUSE and pause_menu != null and pause_menu.active and not pause_menu.just_opened() \
			and event.is_action_pressed("cs_pause") and not event.is_action_pressed("sh_back"):
		resume()
		get_viewport().set_input_as_handled()


func _physics_process(dt: float) -> void:
	if match_node == null or get_tree().paused:
		return
	if state == State.PLAY and player_input:
		_player_actions()
	match_node.step(dt)


func _player_actions() -> void:
	var p := player
	if buy.active or not p.alive:
		p.clear_inputs()
		if not p.alive:
			_spectate_input()
		return
	p.in_move = Input.get_vector("cs_left", "cs_right", "cs_back", "cs_fwd")
	p.in_walk = Input.is_action_pressed("cs_walk")
	p.in_crouch = Input.is_action_pressed("cs_crouch")
	p.in_jump = Input.is_action_just_pressed("cs_jump")
	p.in_fire = Input.is_action_pressed("cs_fire")
	p.in_fire2 = Input.is_action_pressed("cs_fire2")
	p.in_reload = Input.is_action_just_pressed("cs_reload")
	p.in_use = Input.is_action_pressed("cs_use")
	if Input.is_action_just_pressed("cs_swap"):
		p.swap_gun()
	if Input.is_action_just_pressed("cs_slot1"):
		p.switch_to("primary")
	if Input.is_action_just_pressed("cs_slot2"):
		p.switch_to("secondary")
	if Input.is_action_just_pressed("cs_knife"):
		p.switch_to("knife")
	if Input.is_action_just_pressed("cs_grenade"):
		if p.grenades.is_empty():
			hud.toast("Keine Granaten", CSUi.DIM, 1.2)
		else:
			p.switch_to("grenade")
	if Input.is_action_just_pressed("cs_drop"):
		p.drop_active()
	if Input.is_action_just_pressed("cs_drop_bomb"):
		p.drop_bomb()
	if Input.is_action_just_pressed("cs_buy"):
		open_buy()
	if Input.is_action_just_pressed("cs_pause"):
		pause()


func open_buy() -> void:
	if match_node.can_buy(player):
		buy.open()
		_capture_mouse(false)
	elif match_node.buy_time_left() <= 0.0:
		hud.toast("Die Kaufzeit ist vorbei", CSUi.DIM, 1.5)
	else:
		hud.toast("Kaufen nur in der Kaufzone (Spawn)", CSUi.DIM, 1.5)


func _on_buy_closed() -> void:
	if state == State.PLAY:
		_capture_mouse(true)


func _spectate_input() -> void:
	if Input.is_action_just_pressed("cs_knife") or Input.is_action_just_pressed("sh_tab_prev"):
		_cycle_spectate(-1)
	elif Input.is_action_just_pressed("cs_grenade") or Input.is_action_just_pressed("sh_tab_next") or Input.is_action_just_pressed("cs_jump"):
		_cycle_spectate(1)
	if Input.is_action_just_pressed("cs_pause"):
		pause()


func _cycle_spectate(dir: int) -> void:
	var list := _spectate_list()
	if list.is_empty():
		_spectate = null
		return
	var i := list.find(_spectate)
	_spectate = list[posmod(i + dir, list.size())]


func _spectate_list() -> Array[CSAgent]:
	var out: Array[CSAgent] = []
	for a in match_node.agents:
		if a.alive and a.team == player.team and a != player:
			out.append(a)
	if out.is_empty():
		for a in match_node.agents:
			if a.alive and a != player:
				out.append(a)
	return out


# --- Jedes Bild ---------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if map == null or cam == null:
		return
	if match_node == null or state == State.START or state == State.SETUP or (state == State.HELP and help_return == State.START):
		_fly_camera(dt)
		return
	if get_tree().paused:
		return
	_scores_held = state == State.PLAY and Input.is_action_pressed("cs_scores") and not buy.active
	score.visible = _scores_held or state == State.SCORES_END
	if state == State.PLAY:
		_look(dt)
	_update_camera(dt)
	var frac := Engine.get_physics_interpolation_fraction()
	for mdl in models:
		# Markierung über Teamkameraden (nicht direkt vor der Nase)
		mdl.show_marker = mdl.agent.team == player.team and mdl.agent != player \
			and cam.global_position.distance_to(mdl.agent.global_position) > 3.5
		mdl.visible = mdl.agent != player or not player.alive
		mdl.update_from(frac, dt)
	viewmodel.update_view(dt, _look_delta)
	viewmodel.visible = viewmodel.visible and player.alive
	fx.update(dt)
	_update_hud_hint()


func _look(dt: float) -> void:
	var p := player
	_look_delta = Vector2.ZERO
	if not p.alive or buy.active:
		_mouse = Vector2.ZERO
		return
	var sens := lerpf(0.45, 1.9, float(CSSettings.sensitivity - CSSettings.SENS_MIN) / float(CSSettings.SENS_MAX - CSSettings.SENS_MIN))
	# beim Zielen langsamer umsehen – im Verhältnis des Sichtfelds
	var zoom := _view_fov(p) / FOV
	var stick := Input.get_vector("cs_look_left", "cs_look_right", "cs_look_up", "cs_look_down", 0.1)
	var mag := stick.length()
	var curved := Vector2.ZERO
	if mag > 0.0:
		curved = stick / mag * pow(mag, 1.9)
		_last_input_mouse = false
	# Beschleunigung, wenn der Stick am Anschlag gehalten wird (schnelle Drehungen)
	if mag > 0.92 and absf(stick.x) > 0.7:
		_stick_hold += dt
	else:
		_stick_hold = 0.0
	var boost := 1.0 + clampf((_stick_hold - 0.18) / 0.35, 0.0, 1.0) * 0.7
	var rate := Vector2(curved.x * boost, curved.y * 0.72) * LOOK_SPEED * sens * zoom
	# Zielhilfe (nur Stick)
	var assist := _aim_assist(dt, stick)
	rate *= 1.0 - assist.x
	var dyaw := -rate.x * dt - _mouse.x * MOUSE_SPEED * sens * zoom
	var dpitch := -rate.y * dt - _mouse.y * MOUSE_SPEED * sens * zoom
	dyaw += assist.y
	_mouse = Vector2.ZERO
	p.yaw = wrapf(p.yaw + dyaw, -PI, PI)
	p.pitch = clampf(p.pitch + dpitch, -1.5, 1.5)
	_look_delta = Vector2(dyaw, dpitch)


## Sichtfeld der Ich-Ansicht: beim Zielen weich auf die Vergrößerung der Waffe (Pistole 1,25 … Scharfschützengewehr 4).
func _view_fov(p: CSAgent) -> float:
	var z := lerpf(1.0, CSWeapons.zoom(p.weapon_id()), clampf(p.aim_amt, 0.0, 1.0))
	return CSWeapons.zoomed_fov(FOV, z)


## Zielhilfe: Vector2(Abbremsen 0..1, zusätzliche Drehung in Bogenmaß zum Mitziehen).
func _aim_assist(dt: float, stick: Vector2) -> Vector2:
	var lvl := CSSettings.assist
	if lvl <= 0 or _last_input_mouse or player.is_blind():
		_assist_target = null
		_assist_prev = Vector2.INF
		return Vector2.ZERO
	var p := player
	var eye := p.eye_pos()
	var best: CSAgent = null
	var best_f := 0.0
	var best_ang := Vector2.ZERO
	for o in match_node.agents:
		if o.team == p.team or not o.alive:
			continue
		var tp := o.aim_point(false) + Vector3(0, 0.15, 0)
		var to := tp - eye
		var dist := to.length()
		if dist > 45.0 or dist < 0.5:
			continue
		var ang := Vector2(wrapf(atan2(-to.x, -to.z) - p.yaw, -PI, PI), atan2(to.y, Vector2(to.x, to.z).length()) - p.pitch)
		var inner := atan2(0.3, dist)
		var outer := atan2(1.0, dist) + deg_to_rad(2.5)
		var a := ang.length()
		if a > outer:
			continue
		if not match_node.line_of_sight(eye, tp):
			continue
		var f := 1.0 - clampf((a - inner) / (outer - inner), 0.0, 1.0)
		if f > best_f:
			best_f = f
			best = o
			best_ang = ang
	if best == null:
		_assist_target = null
		_assist_prev = Vector2.INF
		return Vector2.ZERO
	var slow: float = ASSIST[lvl][0] * best_f
	var follow := 0.0
	# Mitziehen: Winkeländerung zum Ziel ausgleichen (nur wenn man sich bewegt oder umsieht)
	var target_abs := Vector2(p.yaw + best_ang.x, p.pitch + best_ang.y)
	if best == _assist_target and _assist_prev != Vector2.INF:
		var dang := wrapf(target_abs.x - _assist_prev.x, -PI, PI)
		var moving := p.in_move.length() > 0.2 or stick.length() > 0.15 or best.horizontal_speed() > 0.5
		if moving and absf(dang) < 0.2:
			follow = dang * float(ASSIST[lvl][1]) * best_f
	_assist_target = best
	_assist_prev = target_abs
	return Vector2(slow, follow)


func _update_camera(dt: float) -> void:
	var frac := Engine.get_physics_interpolation_fraction()
	var p := player
	hud.spectating = false
	hud.shown = p
	if p.alive:
		var pos := p.prev_pos.lerp(p.global_position, frac) + Vector3(0, p.eye_height(), 0)
		var shake := Vector3.ZERO
		if fx.shake > 0.0:
			shake = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * fx.shake * 0.04
		cam.global_position = pos + shake
		var py := p.pitch + deg_to_rad(p.punch.y)
		var yy := p.yaw - deg_to_rad(p.punch.x)
		cam.global_transform.basis = Basis.from_euler(Vector3(py, yy, 0), EULER_ORDER_YXZ)
		cam.fov = _view_fov(p)
		hud.fov = cam.fov
		_cam_yaw = yy
		_cam_pitch = py
		return
	cam.fov = FOV
	hud.fov = FOV
	_death_t += dt
	if _death_t < 1.8:
		# Blick zum Gegner, der einen ausgeschaltet hat
		var killer: CSAgent = match_node.agents[p.killed_by] if p.killed_by >= 0 else null
		var eye := p.global_position + Vector3(0, 1.0 + (1.0 - minf(_death_t / 0.5, 1.0)) * 0.6, 0)
		cam.global_position = eye
		if killer != null:
			var to := killer.eye_pos() - eye
			var wy := atan2(-to.x, -to.z)
			var wp := atan2(to.y, Vector2(to.x, to.z).length())
			_cam_yaw = lerp_angle(_cam_yaw, wy, 1.0 - exp(-4.0 * dt))
			_cam_pitch = lerpf(_cam_pitch, wp, 1.0 - exp(-4.0 * dt))
		cam.global_transform.basis = Basis.from_euler(Vector3(_cam_pitch, _cam_yaw, 0), EULER_ORDER_YXZ)
		return
	# Zuschauen (Schulterblick hinter einem Teamkameraden)
	if _spectate == null or not _spectate.alive:
		var list := _spectate_list()
		_spectate = list[0] if not list.is_empty() else null
	hud.spectating = true
	if _spectate == null:
		return
	hud.shown = _spectate
	var t := _spectate
	var tpos := t.prev_pos.lerp(t.global_position, frac) + Vector3(0, t.eye_height() + 0.25, 0)
	var back := Basis.from_euler(Vector3(t.pitch * 0.6 - 0.18, t.yaw, 0), EULER_ORDER_YXZ)
	var want := tpos + back * Vector3(0.45, 0.1, 2.4)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(tpos, want, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		want = tpos.lerp(hit["position"], 0.85)
	cam.global_position = cam.global_position.lerp(want, 1.0 - exp(-12.0 * dt)) if cam.global_position.distance_to(want) < 6.0 else want
	cam.global_transform.basis = back


## Startbildschirm: langsamer Flug über die Karte.
func _fly_camera(dt: float) -> void:
	_fly_t += dt * 0.06
	var c := Vector3(30, 0, 30)
	var r := 34.0
	var pos := c + Vector3(cos(_fly_t) * r, 17.0 + sin(_fly_t * 1.7) * 3.0, sin(_fly_t) * r * 1.2)
	cam.fov = FOV
	cam.look_at_from_position(pos, Vector3(30, 0, 24), Vector3.UP)


func _update_hud_hint() -> void:
	var p := player
	var m := match_node
	var t := ""
	if p.alive and not buy.active and not p.busy():
		var target := m.use_target(p)
		if target == "plant":
			t = "X halten: Bombe legen"
		elif target == "defuse":
			t = "X halten: Bombe entschärfen" + ("" if p.has_kit else " (10 s, mit Entschärfer 5 s)")
		elif m.can_buy(p):
			t = "↑ Steuerkreuz: Kaufmenü"
		elif p.has_bomb and m.phase == CSMatch.Phase.LIVE and m.round_elapsed < 6.0:
			t = "Du hast die Bombe – bring sie zum Bombenplatz A"
	hud.hint_text = t


# --- Pause, Ende --------------------------------------------------------------------------------

func pause() -> void:
	if state != State.PLAY:
		return
	state = State.PAUSE
	player.clear_inputs()
	if buy.active:
		buy.close()
	get_tree().paused = true
	pause_menu.set_subtitle("Runde %d · %d : %d · %s" % [match_node.round_no, match_node.score[0], match_node.score[1],
		CSBot.LEVELS[match_node.difficulty]["name"]])
	pause_menu.open(0)
	_capture_mouse(false)
	if not _test_mode:
		StonehubSound.music(MUSIC, 0.6)
		StonehubSound.dim_music(true)


func resume() -> void:
	pause_menu.close()
	options_menu.close()
	help.close()
	get_tree().paused = false
	state = State.PLAY
	_capture_mouse(true)
	if not _test_mode:
		StonehubSound.stop_music(0.4)


func _on_pause_chosen(i: int) -> void:
	match i:
		0:
			resume()
		1:
			pause_menu.close()
			options_menu.set_values(0, CSSettings.ASSIST, CSSettings.assist)
			options_menu.set_values(1, options_menu.values[1][0], CSSettings.sensitivity - CSSettings.SENS_MIN)
			options_menu.open(0)
			state = State.OPTIONS
		2:
			pause_menu.close()
			help_return = State.PAUSE
			state = State.HELP
			help.open()
		3:
			open_start()
		_:
			to_main_menu()


func _on_options_changed(row: int, v: int) -> void:
	if row == 0:
		CSSettings.assist = v
	else:
		CSSettings.sensitivity = v + CSSettings.SENS_MIN
	CSSettings.save_settings()


func _close_options() -> void:
	options_menu.close()
	state = State.PAUSE
	pause_menu.open(1)


func _open_end(winner: int) -> void:
	state = State.END
	_capture_mouse(false)
	var title := "Unentschieden"
	if winner == 0:
		title = "Sieg!"
	elif winner == 1:
		title = "Niederlage"
	end_menu.set_title(title)
	end_menu.set_subtitle("Endstand %d : %d · %s" % [match_node.score[0], match_node.score[1], CSBot.LEVELS[match_node.difficulty]["name"]])
	score.title = title
	end_menu.open(0)
	if not _test_mode:
		StonehubSound.music(MUSIC, 1.0)
		StonehubSound.dim_music(false)


func _on_end_chosen(i: int) -> void:
	match i:
		0:
			start_match()
		1:
			end_menu.close()
			state = State.SCORES_END
		2:
			open_start()
		_:
			to_main_menu()


func _input(event: InputEvent) -> void:
	# Punktetabelle am Matchende: beliebige Bestätigung/Zurück führt ins Endmenü
	if state == State.SCORES_END and (event.is_action_pressed("sh_back") or event.is_action_pressed("sh_accept")):
		state = State.END
		score.visible = false
		end_menu.open(1)
		get_viewport().set_input_as_handled()


func _capture_mouse(on: bool) -> void:
	if _test_mode or DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func to_main_menu() -> void:
	get_tree().paused = false
	set_physics_process(false)
	set_process(false)
	_capture_mouse(false)
	StonehubSound.dim_music(false)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_tree().change_scene_to_file(MAIN_MENU)


func _exit_tree() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if get_tree() != null:
		get_tree().paused = false
