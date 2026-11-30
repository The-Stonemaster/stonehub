extends Node
## Poly-evolve – Panzer-Arena nach dem Vorbild bekannter Browser-Arenaspiele, offline mit Bots wie auf einem vollen Server.
## Beschreibung: spezifikation/poly-evolve.md (Projekt „Vibedeck“).
##
## Sieben Modi (FFA, 2 Teams, 4 Teams, Domination, Mothership, Maze, Sandbox), kompletter
## Panzerbaum bis Level 45, Formen, Nest, Bosse. Simulation: PEWorld (90 Hz), Darstellung: PERender.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_polyevolve"
const DEATH_DELAY := 1.3
const RESULT_DELAY := 8.0

enum State { TITLE, PLAY, PAUSE, HELP, DEAD, RESULT, PICK }

var state := State.TITLE
var mode := PEWorld.Mode.FFA
var world: PEWorld
var render: PERender
var hud: PEHud
var title_menu: PEMenu
var pause_menu: PEMenu
var death_menu: PEMenu
var result_menu: PEMenu
var help: PEHelp
var picker: PEPicker
var player_input := true        ## Tests schalten das ab und setzen die Eingaben selbst
var auto_step := true           ## Tests rufen tick() selbst auf, wenn false
var ticks := 0                  ## gezählte Spieltakte (Prüfung: genau einer je Physiktakt)

var _ui: Control
var _desc_title: Label
var _desc_text: Label
var _desc_info: Label
var _killer_icon: PETankIcon
var _death_stats: Label
var _help_from := State.TITLE
var _dead_t := 0.0
var _result_t := 0.0
var _mouse_aim := false
var _cursor_dist := 320.0
var _zoom := 0.8
var _shots_frame := 0
var _hurt_t := 0.0
var _last_hp := 0.0
var _seed := 0


func _ready() -> void:
	OS.low_processor_usage_mode = false
	StonehubInput.ensure_menu_actions()
	setup_input()
	_seed = int(Time.get_unix_time_from_system())
	render = PERender.new()
	add_child(render)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)
	hud = PEHud.new()
	_ui.add_child(hud)
	_build_menus()
	open_title()


static func setup_input() -> void:
	var I := StonehubInput
	I.add("pe_left", [I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.2)
	I.add("pe_right", [I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.2)
	I.add("pe_up", [I.key(KEY_W), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.2)
	I.add("pe_down", [I.key(KEY_S), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.2)
	I.add("pe_aim_left", [I.joy_axis(JOY_AXIS_RIGHT_X, -1.0)], 0.2)
	I.add("pe_aim_right", [I.joy_axis(JOY_AXIS_RIGHT_X, 1.0)], 0.2)
	I.add("pe_aim_up", [I.joy_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.2)
	I.add("pe_aim_down", [I.joy_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.2)
	I.add("pe_fire", [_mouse(MOUSE_BUTTON_LEFT), I.key(KEY_SPACE), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.3)
	I.add("pe_special", [_mouse(MOUSE_BUTTON_RIGHT), I.key(KEY_SHIFT), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.3)
	I.add("pe_autofire", [I.key(KEY_E), I.joy_button(JOY_BUTTON_X)])
	I.add("pe_autospin", [I.key(KEY_C), I.joy_button(JOY_BUTTON_B)])
	I.add("pe_stat_up", [I.key(KEY_UP), I.joy_button(JOY_BUTTON_DPAD_UP)])
	I.add("pe_stat_down", [I.key(KEY_DOWN), I.joy_button(JOY_BUTTON_DPAD_DOWN)])
	I.add("pe_stat_add", [I.key(KEY_RIGHT), I.joy_button(JOY_BUTTON_DPAD_RIGHT)])
	I.add("pe_card_prev", [I.key(KEY_Z), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("pe_card_next", [I.key(KEY_V), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("pe_evolve", [I.key(KEY_F), I.joy_button(JOY_BUTTON_Y)])
	I.add("pe_levelup", [I.key(KEY_K), I.joy_button(JOY_BUTTON_BACK)])
	I.add("pe_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])
	for i in 8:
		I.add("pe_stat_%d" % (i + 1), [I.key(KEY_1 + i)])


static func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


func _build_menus() -> void:
	var names := []
	for m in PEWorld.MODE_NAMES:
		names.append(m)
	names.append("Steuerung")
	names.append("Zurück zum Hauptmenü")
	title_menu = PEMenu.new()
	_ui.add_child(title_menu)
	title_menu.setup("Poly-evolve", "Modus wählen", names, [["A", "Starten"], ["B", "Hauptmenü"]],
		Rect2(70, 50, 500, 112 + names.size() * PEMenu.ROW_H + 96), 0.35)
	title_menu.chosen.connect(_on_title)
	title_menu.back.connect(_to_main_menu)
	title_menu.moved.connect(func(_i: int) -> void: _update_desc())
	var desc := PEUi.panel()
	PEUi.place(title_menu, desc, Vector2(610, 162), Vector2(600, 270))
	_desc_title = PEUi.label("", 34)
	PEUi.place(title_menu, _desc_title, Vector2(640, 182))
	_desc_text = PEUi.label("", 21)
	_desc_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PEUi.place(title_menu, _desc_text, Vector2(642, 240), Vector2(540, 120))
	_desc_info = PEUi.label("", 18, PEUi.DIM)
	_desc_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	PEUi.place(title_menu, _desc_info, Vector2(642, 370), Vector2(540, 40))

	pause_menu = PEMenu.new()
	_ui.add_child(pause_menu)
	pause_menu.setup("Pause", "", ["Weiter"], [["A", "Auswählen"], ["B", "Weiter"]])
	pause_menu.chosen.connect(_on_pause)
	pause_menu.back.connect(_resume)

	death_menu = PEMenu.new()
	_ui.add_child(death_menu)
	death_menu.setup("Zerstört", "", ["Weiter", "Modus wechseln", "Zurück zum Hauptmenü"], [["A", "Auswählen"]],
		Rect2(330, 210, 620, 112 + 3 * PEMenu.ROW_H + 96), 0.45)
	death_menu.allow_back = false
	death_menu.chosen.connect(_on_death)
	_death_stats = PEUi.label("", 17, PEUi.DIM)
	_death_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	PEUi.place(death_menu, _death_stats, Vector2(560, 210 + 112 + 3 * PEMenu.ROW_H + 96 - 50), Vector2(360, 30))
	_killer_icon = PETankIcon.new()
	_killer_icon.setup("tank", PEWorld.ENEMY_RED, Vector2(110, 110))
	PEUi.place(death_menu, _killer_icon, Vector2(820, 228))

	result_menu = PEMenu.new()
	_ui.add_child(result_menu)
	result_menu.setup("", "", ["Neue Runde", "Modus wechseln", "Zurück zum Hauptmenü"], [["A", "Auswählen"]])
	result_menu.allow_back = false
	result_menu.chosen.connect(_on_result)

	help = PEHelp.new()
	_ui.add_child(help)
	help.setup()
	help.back.connect(_close_help)

	picker = PEPicker.new()
	_ui.add_child(picker)
	picker.setup(PEWorld.TEAM_COLORS[1])
	picker.picked.connect(_on_pick)
	picker.back.connect(func() -> void:
		picker.close()
		_open_pause())


# --- Ablauf ----------------------------------------------------------------------------------

func open_title() -> void:
	state = State.TITLE
	_close_all()
	# Hintergrund: Arena des gewählten Modus ohne Bots
	_new_world(mode, false)
	render.follow = null
	render.cam = world.size * 0.5 + Vector2(-900, 650)
	render.zoom = 0.75
	hud.visible = false
	title_menu.open(int(mode))
	_update_desc()
	if player_input:
		StonehubSound.music(MUSIC, 1.0)
		StonehubSound.dim_music(false)


func _update_desc() -> void:
	var i := title_menu.index
	if i < PEWorld.MODE_NAMES.size():
		_desc_title.text = PEWorld.MODE_NAMES[i]
		_desc_text.text = PEWorld.MODE_TEXT[i]
		var info := ["35 Bots · Bosse · Nest", "35 Bots · Bosse · Nest", "35 Bots · Bosse · Nest",
			"35 Bots · 4 Dominatoren", "35 Bots · 2 Mutterschiffe", "30 Bots · Bosse", "keine Bots · kleine Arena"]
		_desc_info.text = info[i]
	elif i == PEWorld.MODE_NAMES.size():
		_desc_title.text = "Steuerung"
		_desc_text.text = "Alle Tasten auf einen Blick."
		_desc_info.text = ""
	else:
		_desc_title.text = "Hauptmenü"
		_desc_text.text = "Zurück zu Stonehub."
		_desc_info.text = ""


func _new_world(m: int, bots: bool) -> void:
	if world:
		world.dispose()
	_seed += 1
	world = PEWorld.new()
	world.setup(m, _seed, bots)
	render.set_world(world)
	hud.setup(world)


func _on_title(i: int) -> void:
	if i < PEWorld.MODE_NAMES.size():
		start_game(i)
	elif i == PEWorld.MODE_NAMES.size():
		_open_help(State.TITLE)
	else:
		_to_main_menu()


func start_game(m: int) -> void:
	mode = m as PEWorld.Mode
	_close_all()
	_new_world(mode, true)
	var p := world.spawn_tank(1, PEObj.R.PLAYER, "Du")
	p.color = world.team_color(1)
	hud.player = p
	hud.visible = true
	render.follow = p
	_zoom = 1280.0 / world.view_width(p)
	render.zoom = _zoom
	_last_hp = p.hp
	state = State.PLAY
	if player_input:
		StonehubSound.stop_music(0.8)


func _close_all() -> void:
	title_menu.close()
	pause_menu.close()
	death_menu.close()
	result_menu.close()
	help.close()
	picker.close()


func _open_pause() -> void:
	state = State.PAUSE
	var entries := ["Weiter"]
	if mode == PEWorld.Mode.SANDBOX:
		entries.append("Panzer wählen")
	entries.append_array(["Steuerung", "Modus wechseln", "Zurück zum Hauptmenü"])
	pause_menu.set_items(entries)
	pause_menu.set_title("Pause", PEWorld.MODE_NAMES[mode])
	pause_menu.open(0)
	if player_input:
		StonehubSound.music(MUSIC, 0.6)
		StonehubSound.dim_music(true)


func _resume() -> void:
	pause_menu.close()
	state = State.PLAY
	if player_input:
		StonehubSound.stop_music(0.4)


func _on_pause(i: int) -> void:
	var e := str(pause_menu.items[i])
	match e:
		"Weiter":
			_resume()
		"Panzer wählen":
			pause_menu.close()
			state = State.PICK
			picker.open(world.player.cls)
		"Steuerung":
			pause_menu.close()
			_open_help(State.PAUSE)
		"Modus wechseln":
			open_title()
		_:
			_to_main_menu()


func _on_pick(cls: String) -> void:
	var p := world.player
	world.set_level(p, PETanks.MAX_LEVEL)
	world.set_class(p, cls)
	picker.close()
	_resume()


func _open_help(from: int) -> void:
	_help_from = from as State
	title_menu.close()
	state = State.HELP
	help.open()


func _close_help() -> void:
	help.close()
	if _help_from == State.PAUSE:
		_open_pause()
	else:
		state = State.TITLE
		title_menu.open(PEWorld.MODE_NAMES.size())
		_update_desc()


func _on_death(i: int) -> void:
	match i:
		0:
			death_menu.close()
			world.respawn_tank(world.player)
			_last_hp = world.player.hp
			hud.hint_t = 0.0
			state = State.PLAY
			if player_input:
				StonehubSound.stop_music(0.6)
		1:
			open_title()
		_:
			_to_main_menu()


func _on_result(i: int) -> void:
	match i:
		0:
			start_game(mode)
		1:
			open_title()
		_:
			_to_main_menu()


func _to_main_menu() -> void:
	_close_all()
	if world:
		world.dispose()
	if player_input:
		StonehubSound.stop_music(0.3)
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Takt ------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


## Ein Spieltakt (90 Hz). In Pause und Menüs steht die Arena.
func tick(delta: float) -> void:
	if world == null or not (state in [State.PLAY, State.DEAD, State.RESULT]):
		return
	ticks += 1
	if player_input and state == State.PLAY:
		_read_player()
	world.step(delta)
	_handle_events()
	var p := world.player
	if state == State.PLAY and p and not p.alive:
		state = State.DEAD
		_dead_t = DEATH_DELAY
	if state == State.DEAD and death_menu.visible == false:
		_dead_t -= delta
		if _dead_t <= 0.0:
			_open_death()
	if world.winner != 0 and state != State.RESULT and world.closing_t > RESULT_DELAY:
		_open_result()


func _read_player() -> void:
	var p := world.player
	if p == null or not p.alive:
		return
	p.move = Input.get_vector("pe_left", "pe_right", "pe_up", "pe_down")
	var a := Input.get_vector("pe_aim_left", "pe_aim_right", "pe_aim_up", "pe_aim_down")
	var view := world.view_width(p)
	if a.length() > 0.25:
		_mouse_aim = false
		p.aim = a.normalized()
		_cursor_dist = lerpf(140.0, view * 0.42, clampf((a.length() - 0.25) / 0.7, 0.0, 1.0))
		p.cursor = p.pos + p.aim * _cursor_dist
	elif _mouse_aim:
		var mp := get_viewport().get_mouse_position()
		var wp := render.cam + (mp - render.screen * 0.5) / render.zoom
		if wp.distance_squared_to(p.pos) > 4.0:
			p.aim = (wp - p.pos).normalized()
		p.cursor = wp
	else:
		p.cursor = p.pos + p.aim * _cursor_dist
	p.firing = Input.is_action_pressed("pe_fire")
	p.special = Input.is_action_pressed("pe_special")


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and state == State.PLAY:
		_mouse_aim = true


func _process(delta: float) -> void:
	_shots_frame = 0
	if state == State.PLAY and player_input:
		_ui_input()
	var p := world.player if world else null
	if p and p.alive and state != State.TITLE:
		var target := render.screen.x / world.view_width(p)
		_zoom = lerpf(_zoom, target, 1.0 - exp(-3.0 * delta))
		render.zoom = _zoom
		var look := Vector2.ZERO
		if p.special and p.cdef.get("zoom", false):
			look = p.aim * world.view_width(p) * 0.35
		render.look = render.look.lerp(look, 1.0 - exp(-4.0 * delta))
	elif p and not p.alive and render.follow:
		render.cam = render.follow.pos + render.look
		render.follow = null
	var f := Engine.get_physics_interpolation_fraction() if state in [State.PLAY, State.DEAD, State.RESULT] else 1.0
	render.draw_world(f)
	if hud.visible:
		hud.update_hud(delta)


func _ui_input() -> void:
	var p := world.player
	if Input.is_action_just_pressed("pe_pause"):
		_open_pause()
		return
	if p == null or not p.alive:
		return
	if Input.is_action_just_pressed("pe_autofire"):
		p.auto_fire = not p.auto_fire
		hud.notify("Auto-Feuer " + ("an" if p.auto_fire else "aus"), Color.WHITE, 1.6)
	if Input.is_action_just_pressed("pe_autospin"):
		p.auto_spin = not p.auto_spin
		hud.notify("Auto-Drehen " + ("an" if p.auto_spin else "aus"), Color.WHITE, 1.6)
	# Werte
	if Input.is_action_just_pressed("pe_stat_up"):
		_move_stat(-1)
	if Input.is_action_just_pressed("pe_stat_down"):
		_move_stat(1)
	if Input.is_action_just_pressed("pe_stat_add"):
		hud.stat_show_t = 3.0
		_add_stat(hud.stat_cursor)
	for i in 8:
		if Input.is_action_just_pressed("pe_stat_%d" % (i + 1)):
			hud.stat_cursor = i
			_add_stat(i)
	# Panzer-Upgrade
	if not hud.cards.is_empty():
		if Input.is_action_just_pressed("pe_card_prev"):
			hud.card_sel = (hud.card_sel - 1 + hud.cards.size()) % hud.cards.size()
			StonehubSound.play("pe_menu_move", -6.0)
		if Input.is_action_just_pressed("pe_card_next"):
			hud.card_sel = (hud.card_sel + 1) % hud.cards.size()
			StonehubSound.play("pe_menu_move", -6.0)
		if Input.is_action_just_pressed("pe_evolve"):
			world.upgrade(p, str(hud.cards[hud.card_sel]))
	if mode == PEWorld.Mode.SANDBOX and Input.is_action_just_pressed("pe_levelup"):
		if p.level < PETanks.MAX_LEVEL:
			world.add_score(p, PETanks.score_for_level(p.level + 1) - p.score)


func _move_stat(d: int) -> void:
	var p := world.player
	hud.stat_show_t = 3.0
	for k in PETanks.STAT_COUNT:
		hud.stat_cursor = (hud.stat_cursor + d + PETanks.STAT_COUNT) % PETanks.STAT_COUNT
		if PETanks.stat_max(p.cls, hud.stat_cursor) > 0:
			break
	StonehubSound.play("pe_menu_move", -8.0)


func _add_stat(i: int) -> void:
	if world.add_stat(world.player, i):
		StonehubSound.play("pe_stat", -4.0)
	else:
		StonehubSound.play("pe_menu_back", -8.0)


# --- Ereignisse: Klänge und Meldungen --------------------------------------------------

func _handle_events() -> void:
	var p := world.player
	for e: Array in world.events:
		var what: String = e[0]
		match what:
			"shot", "shot_big":
				var t: PEObj = e[1]
				if _shots_frame >= 4:
					continue
				_shots_frame += 1
				var vol := -7.0
				if t != p and p:
					vol = -13.0 - t.pos.distance_to(p.pos) / 110.0
				var r := float(e[2]) if e[2] != null else 10.0
				_snd(what if what == "shot" else "pe_shot_big", vol, clampf(1.25 - r / 60.0, 0.7, 1.3))
			"drone":
				if e[1] == p:
					_snd("pe_drone", -12.0, 1.0)
			"levelup":
				if e[1] == p:
					_snd("pe_levelup", -6.0, 1.0)
			"evolve":
				if e[1] == p:
					_snd("pe_evolve", -4.0, 1.0)
					hud.card_sel = 0
			"pop":
				var o: PEObj = e[1]
				_snd("pe_pop", -8.0, [1.15, 1.0, 0.8, 0.6, 1.2, 1.1][o.sub])
			"death":
				var t: PEObj = e[1]
				var killer: PEObj = e[2]
				if t == p:
					_snd("pe_death", -2.0, 1.0)
				elif killer == p and t.role <= PEObj.R.BOT:
					hud.notify("Du hast %s zerstört" % t.name)
					_snd("pe_kill", -4.0, 1.0)
				elif killer == p and t.role == PEObj.R.BOSS:
					hud.notify("Du hast %s besiegt!" % t.name, PEUi.GOLD)
					_snd("pe_kill", -2.0, 0.8)
				elif t.role == PEObj.R.BOSS:
					hud.notify("%s wurde besiegt" % t.name)
			"boss":
				var b: PEObj = e[1]
				hud.notify("%s ist erschienen!" % b.name, PEUi.GOLD, 4.5)
				_snd("pe_boss", -3.0, 1.0)
			"capture":
				var team: int = e[2]
				if team != 0:
					hud.notify("Team %s hat einen Dominator erobert" % PEWorld.TEAM_NAMES.get(team, "?"),
						world.team_color(team))
					_snd("pe_capture", -5.0, 1.0)
			"win":
				var team: int = e[1]
				hud.notify("Team %s gewinnt!" % PEWorld.TEAM_NAMES.get(team, "?"), world.team_color(team), 6.0)
				_snd("pe_win" if team == 1 else "pe_lose", -2.0, 1.0)
	world.events.clear()
	# Treffer am eigenen Panzer
	if p and p.alive:
		_hurt_t -= 1.0 / 90.0
		if p.hp < _last_hp - 0.5 and _hurt_t <= 0.0:
			_hurt_t = 0.25
			_snd("pe_hurt", -10.0, 1.0)
		_last_hp = p.hp


func _snd(name: String, vol: float, pitch: float) -> void:
	if not player_input:
		return
	if name == "shot":
		name = "pe_shot"
	StonehubSound.play(name, vol, pitch)


func _open_death() -> void:
	var p := world.player
	var killer := p.last_hit
	var by := "Unbekannt"
	if killer:
		if killer.kind == PEObj.K.TANK:
			by = "%s (%s)" % [killer.name, PETanks.display_name(killer.cls)] if killer.role <= PEObj.R.BOT else killer.name
		elif killer.kind == PEObj.K.SHAPE:
			by = ["einem Quadrat", "einem Dreieck", "einem Fünfeck", "einem Alpha-Fünfeck", "einem Crasher",
				"einem Crasher"][killer.sub]
		elif killer.kind == PEObj.K.DRONE and killer.sub == PEObj.D.PROTECTOR:
			by = "der Basis"
	_killer_icon.visible = killer != null and killer.kind == PEObj.K.TANK
	if _killer_icon.visible:
		_killer_icon.set_class(killer.cls, killer.color)
	var alive_t := world.time - p.born
	death_menu.set_title("Zerstört", "von %s" % by)
	var lv := PEWorld.respawn_level(p.level)
	death_menu.set_items(["Weiter (ab Level %d)" % lv, "Modus wechseln", "Zurück zum Hauptmenü"])
	death_menu.set_value(0, "")
	_death_stats.text = "%s Punkte · Level %d · %s · %d Abschüsse" % [PEUi.fmt(int(p.score)), p.level,
		PEUi.fmt_clock(alive_t), p.kills]
	death_menu.open(0)
	if player_input:
		StonehubSound.music(MUSIC, 1.0)
		StonehubSound.dim_music(true)


func _open_result() -> void:
	state = State.RESULT
	death_menu.close()
	var won := world.winner == 1
	result_menu.set_title("Sieg!" if won else "Niederlage", "Team %s hat die Runde gewonnen" %
		PEWorld.TEAM_NAMES.get(world.winner, "?"))
	result_menu.open(0)
	if player_input:
		StonehubSound.music(MUSIC, 1.0)
		StonehubSound.dim_music(false)


func _exit_tree() -> void:
	if world:
		world.dispose()
