extends Node3D
## Alge Alge Alge – Spielautomaten-Simulation in einer Low-Poly-Spielhalle der 2000er.
##
## Man sitzt vor dem Automaten „ALGE ALGE ALGE“ (5 × 3 Walzen). Zwischen den Runden: Einsatz wählen,
## an der Preistheke (LB) Glücksbringer mit Tickets kaufen, im Setzkasten (RB) ausrüsten, ablegen und
## verkaufen. In der Runde: Hebel ziehen (A), aktive Glücksbringer aktivieren (X). Endlos und entspannt:
## Wer pleite ist, bekommt eine Freirunde. Spielregeln in AARun/AAMachine, hier Ablauf, Eingaben,
## Darstellung und Ton.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_alge"
const START_ITEMS_SAVE := ["Weiterspielen", "Neues Spiel", "Rekorde", "Steuerung", "Zurück zum Hauptmenü"]
const START_ITEMS_NEW := ["Spiel starten", "Rekorde", "Steuerung", "Zurück zum Hauptmenü"]
const PAUSE_ITEMS := ["Weiter", "Gewinntabelle", "Rekorde", "Steuerung", "Zurück zum Hauptmenü"]
const CAM_TIME := 0.55
const SUMMARY_TIME := 4.5

enum State { LOADING, START, IDLE, SPIN, SCORE, ROUND_END, SHOP, BOARD, MOVE, PAUSE, TABLE, HELP, RECORDS, CONFIRM }

var state := State.LOADING
var station := "start"
var run := AARun.new()
var meta := {}
var has_game := false
var loaded := false
var player_input := true
var _test_mode := false

var world: Node3D
var reels: AAReels
var mach := {}
var counter := {}
var kasten := {}
var props := {}
var cam: Camera3D
var hud: AAHud
var info: AAInfo
var table: AATable
var help: AAHelp
var records: AARecords
var start_menu: AAMenu
var pause_menu: AAMenu
var confirm: AAMenu
var logo: Control
var reel_player: AudioStreamPlayer

var shop_sel := 0
var board_cur := Vector2i.ZERO
var held := {}                 ## {"area", "i"} – angehobener Glücksbringer im Setzkasten
var active_sel := -1           ## markierter aktiver Glücksbringer (Platz)
var last_result := {}
var last_summary := {}

var _repeat := AAUi.Repeat.new()
var _back_state := State.IDLE
var _overlay_back := State.START
var _confirm_action := ""
var _confirm_data := {}
var _score_queue: Array = []
var _score_t := 0.0
var _score_step := 0.3
var _score_hits := 0
var _score_done_t := -1.0
var _summary_t := 0.0
var _coins_before := 0
var _cam_from := [Vector3.ZERO, Vector3.ZERO]
var _cam_to := [Vector3.ZERO, Vector3.ZERO]
var _cam_t := 1.0
var _cam_target_state := State.IDLE
var _cam_target_station := "automat"
var _bulb_mode := "idle"
var _bulb_t := 0.0
var _bulb_phase := 0
var _bulb_mode_t := 0.0
var _bob_t := 0.0
var _lever_tw: Tween


func _ready() -> void:
	OS.low_processor_usage_mode = false  # im Spiel wird jedes Bild gezeichnet (V-Sync begrenzt)
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Kamera, Walzen, Hebel und Oberfläche bewegen sich pro Bild (_process), Physik gibt es keine →
	# ohne Physik-Interpolation, sonst würde das Bild zwischen Physiktakten nachhinken und ruckeln.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	StonehubInput.ensure_menu_actions()
	setup_input()
	_build_world()
	_build_ui()
	_load()
	_show_start()
	if not _test_mode:
		StonehubSound.music(MUSIC, 1.0)
	loaded = true


static func setup_input() -> void:
	var I := StonehubInput
	I.add("aa_activate", [I.key(KEY_F), I.joy_button(JOY_BUTTON_X)])
	I.add("aa_table", [I.key(KEY_T), I.key(KEY_TAB), I.joy_button(JOY_BUTTON_Y)])
	I.add("aa_pause", [I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# --- Aufbau ---------------------------------------------------------------------------------------

func _build_world() -> void:
	world = Node3D.new()
	world.name = "Welt"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	AAArt.build_environment(world)
	AAArt.build_lights(world)
	AAArt.build_room(world)
	mach = AAArt.build_machine(world, Vector3.ZERO, AAArt.RED, AAArt.SIGN_TEXT, AAArt.NEON_GREEN, true)
	reels = AAReels.new()
	reels.name = "Walzen"
	world.add_child(reels)
	reels.setup()
	reels.reel_stopped.connect(_on_reel_stopped)
	reels.all_stopped.connect(_on_reels_stopped)
	counter = AAArt.build_counter(world)
	kasten = AAArt.build_setzkasten(world)
	props = AAArt.build_props(world)
	for side in ["left", "right"]:
		var mm: MultiMesh = props[side]["bulbs"].multimesh
		for i in mm.instance_count:
			mm.set_instance_color(i, Color(0.7, 0.55, 0.3) if i % 2 == 0 else Color(0.35, 0.28, 0.18))
	cam = Camera3D.new()
	cam.name = "Kamera"
	cam.fov = 55.0
	cam.near = 0.05
	cam.far = 40.0
	world.add_child(cam)
	cam.make_current()
	_place_camera("start")
	reel_player = AudioStreamPlayer.new()
	reel_player.bus = "Effekte"
	reel_player.volume_db = -9.0
	reel_player.stream = loop_stream("aa_reels")
	add_child(reel_player)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(ui)
	hud = AAHud.new()
	ui.add_child(hud)
	hud.setup(run)
	info = AAInfo.new()
	ui.add_child(info)
	info.setup()
	info.visible = false
	logo = _make_logo()
	ui.add_child(logo)
	start_menu = AAMenu.new()
	ui.add_child(start_menu)
	start_menu.setup("Spielhalle", "Endlos spielen, Glücksbringer sammeln, Rekorde jagen.", START_ITEMS_NEW,
		"Hauptmenü", 520.0, 0.18, 120.0)
	start_menu.chosen.connect(_on_start_chosen)
	start_menu.back.connect(func() -> void: _on_start_chosen(start_menu.items.size() - 1))
	pause_menu = AAMenu.new()
	ui.add_child(pause_menu)
	pause_menu.setup("Pause", "Das Spiel wird beim Verlassen gespeichert.", PAUSE_ITEMS, "Weiter", 520.0)
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(resume)
	confirm = AAMenu.new()
	ui.add_child(confirm)
	confirm.setup("Sicher?", "", ["Nein", "Ja"], "Abbrechen", 560.0, 0.55)
	confirm.chosen.connect(_on_confirm_chosen)
	confirm.back.connect(func() -> void: _on_confirm_chosen(0))
	table = AATable.new()
	ui.add_child(table)
	table.setup(run)
	help = AAHelp.new()
	ui.add_child(help)
	help.setup()
	records = AARecords.new()
	ui.add_child(records)
	records.setup(run)


func _make_logo() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.01, 0.0, 0.03, 0.92))
	grad.set_color(1, Color(0.01, 0.0, 0.03, 0.0))
	grad.add_point(0.6, Color(0.01, 0.0, 0.03, 0.8))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	AAUi.place(c, shade, Vector2.ZERO, Vector2(1280, 290))
	var words := ["ALGE", "ALGE", "ALGE"]
	var cols := [AAUi.NEON[0], AAUi.NEON[1], AAUi.NEON[2]]
	for i in 3:
		var l := AAUi.label(words[i], 92, cols[i].lerp(Color.WHITE, 0.45))
		l.add_theme_constant_override("outline_size", 22)
		l.add_theme_color_override("font_outline_color", Color(cols[i], 0.85))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 0)
		l.add_theme_constant_override("shadow_outline_size", 36)
		l.add_theme_color_override("font_shadow_color", Color(cols[i], 0.35))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		AAUi.place(c, l, Vector2(80 + i * 380, 44), Vector2(360, 120))
	var sub := AAUi.label("Spielhalle · Glücksbringer · Jackpot", 22, Color8(255, 236, 190), 6)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	AAUi.place(c, sub, Vector2(0, 166), Vector2(1280, 32))
	return c


## WAV als nahtlose Schleife (null, wenn die Datei fehlt).
static func loop_stream(sound: String) -> AudioStreamWAV:
	var path := "res://audio/%s.wav" % sound
	if not ResourceLoader.exists(path):
		return null
	var st := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(round(st.get_length() * st.mix_rate))
	return st


# --- Spielstand -----------------------------------------------------------------------------------

func _load() -> void:
	meta = AASave.load_file()
	run.load_records(meta.get("rekorde", {}))
	if typeof(meta.get("lauf")) == TYPE_DICTIONARY:
		run.load_dict(meta["lauf"])
		has_game = true
		if run.in_runde and run.spins_uebrig <= 0:
			last_summary = run.end_round()
	if meta.get("kaputt", false):
		hud.toast("Spielstand war unlesbar – Kopie als .kaputt behalten", AAUi.BAD, 4.0)
	_after_change(true)


func save() -> void:
	AASave.save_file(run.to_dict() if has_game else null, run.rekorde, meta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and loaded:
		save()


# --- Startbildschirm ------------------------------------------------------------------------------

func _show_start() -> void:
	state = State.START
	station = "start"
	_place_camera("start")
	start_menu.set_items(START_ITEMS_SAVE if has_game else START_ITEMS_NEW)
	start_menu.open(0)
	logo.visible = true
	hud.visible = false
	info.visible = false
	_set_bulbs("idle")


func _on_start_chosen(i: int) -> void:
	if state != State.START:
		return
	var item: String = start_menu.items[i]
	match item:
		"Weiterspielen":
			_enter_game()
		"Spiel starten":
			_new_game()
		"Neues Spiel":
			_ask("neu", "Neues Spiel beginnen?", "Münzen, Tickets und Glücksbringer gehen verloren. Rekorde bleiben.")
		"Rekorde":
			_open_overlay(records, State.RECORDS)
		"Steuerung":
			_open_overlay(help, State.HELP)
		"Zurück zum Hauptmenü":
			_to_main_menu()


func _new_game() -> void:
	run.reset()
	has_game = true
	last_result = {}
	save()
	_enter_game()
	hud.toast("Willkommen in der Spielhalle!", AAUi.TEXT, 4.0)


func _enter_game() -> void:
	start_menu.close()
	logo.visible = false
	hud.visible = true
	_after_change(true)
	_move_camera("automat", State.IDLE)
	if not last_summary.is_empty():
		hud.toast("Die letzte Runde wurde beim Laden abgeschlossen.", AAUi.DIM, 3.0)
		last_summary = {}


func _to_main_menu() -> void:
	if has_game:
		save()
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Kamera ---------------------------------------------------------------------------------------

func _place_camera(name: String) -> void:
	var spec: Array = AAArt.CAM[name]
	cam.position = spec[0]
	if cam.is_inside_tree():
		cam.look_at(spec[1])
	else:
		cam.transform = Transform3D(Basis.looking_at(spec[1] - spec[0]), spec[0])
	_cam_t = 1.0
	station = name


func _move_camera(to: String, then_state: State) -> void:
	var spec: Array = AAArt.CAM[to]
	var fwd := -cam.global_transform.basis.z
	_cam_from = [cam.position, cam.position + fwd * spec[0].distance_to(spec[1])]
	_cam_to = [spec[0], spec[1]]
	_cam_target_state = then_state
	_cam_target_station = to
	if _test_mode:
		_place_camera(to)
		_arrive(then_state)
		return
	_cam_t = 0.0
	state = State.MOVE
	hud.set_prompt([])
	if station != "start":
		StonehubSound.play("aa_turn", -6.0)


func _update_camera(delta: float) -> void:
	if _cam_t >= 1.0:
		return
	_cam_t = minf(1.0, _cam_t + delta / CAM_TIME)
	var k := smoothstep(0.0, 1.0, _cam_t)
	var p: Vector3 = _cam_from[0].lerp(_cam_to[0], k)
	var t: Vector3 = _cam_from[1].lerp(_cam_to[1], k)
	cam.look_at_from_position(p, t)
	if _cam_t >= 1.0:
		station = _cam_target_station
		_arrive(_cam_target_state)


func _arrive(s: State) -> void:
	station = _cam_target_station
	state = s
	info.visible = s == State.SHOP or s == State.BOARD
	hud.show_bar = s != State.SHOP and s != State.BOARD
	match s:
		State.SHOP:
			_update_shop()
		State.BOARD:
			_update_board()
		_:
			counter["cursor"].visible = false
			kasten["cursor"].visible = false
	_update_prompt()
	hud.redraw()


func go_station(to: String) -> void:
	if state != State.IDLE and state != State.SHOP and state != State.BOARD:
		return
	if run.in_runde and to != "automat":
		hud.toast("Erst nach der Runde", AAUi.BAD)
		StonehubSound.play("aa_empty", -6.0)
		return
	if held.size() > 0:
		held = {}
		_update_board()
	match to:
		"theke":
			_move_camera("theke", State.SHOP)
		"brett":
			_move_camera("brett", State.BOARD)
		_:
			_move_camera("automat", State.IDLE)


# --- Eingaben -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_update_camera(delta)
	_update_bulbs(delta)
	_update_bob(delta)
	if state == State.SCORE:
		_step_scoring(delta)
	elif state == State.ROUND_END:
		_summary_t -= delta
		if _summary_t <= 0.0:
			close_summary()
	if not player_input or not loaded:
		return
	match state:
		State.IDLE:
			_input_idle(delta)
		State.SPIN:
			if Input.is_action_just_pressed("sh_accept"):
				reels.hurry()
			elif Input.is_action_just_pressed("aa_pause"):
				pause()
		State.SCORE:
			if Input.is_action_just_pressed("sh_accept"):
				skip_scoring()
		State.ROUND_END:
			if Input.is_action_just_pressed("sh_accept") or Input.is_action_just_pressed("sh_back"):
				close_summary()
		State.SHOP:
			_input_shop(delta)
		State.BOARD:
			_input_board(delta)
		State.TABLE:
			if table.wants_close():
				close_table()
		State.HELP, State.RECORDS:
			var ov: Control = help if state == State.HELP else records
			if ov.wants_close():
				_close_overlay()


func _input_idle(delta: float) -> void:
	if Input.is_action_just_pressed("aa_pause") or Input.is_action_just_pressed("sh_back"):
		pause()
		return
	if Input.is_action_just_pressed("aa_table"):
		open_table()
		return
	if Input.is_action_just_pressed("sh_tab_prev"):
		go_station("theke")
		return
	if Input.is_action_just_pressed("sh_tab_next"):
		go_station("brett")
		return
	var d := _repeat.poll(delta)
	if run.in_runde:
		if Input.is_action_just_pressed("sh_accept"):
			pull_lever()
		elif Input.is_action_just_pressed("aa_activate"):
			activate()
		elif d.x != 0:
			select_active(d.x)
	else:
		if Input.is_action_just_pressed("sh_accept"):
			start_round()
		elif d.y != 0:
			stake_step(-d.y)


func _input_shop(delta: float) -> void:
	if Input.is_action_just_pressed("aa_pause"):
		pause()
		return
	if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_tab_next"):
		go_station("automat")
		return
	if Input.is_action_just_pressed("aa_table"):
		open_table()
		return
	var d := _repeat.poll(delta)
	if d.x != 0:
		shop_select(shop_sel + d.x)
	if Input.is_action_just_pressed("sh_accept"):
		shop_buy()
	elif Input.is_action_just_pressed("aa_activate"):
		shop_reroll()


func _input_board(delta: float) -> void:
	if Input.is_action_just_pressed("aa_pause"):
		pause()
		return
	if Input.is_action_just_pressed("sh_back"):
		if held.size() > 0:
			held = {}
			StonehubSound.play("aa_menu_back", -6.0)
			_update_board()
		else:
			go_station("automat")
		return
	if Input.is_action_just_pressed("sh_tab_prev"):
		go_station("automat")
		return
	if Input.is_action_just_pressed("aa_table"):
		open_table()
		return
	var d := _repeat.poll(delta)
	if d != Vector2i.ZERO:
		board_move(d)
	if Input.is_action_just_pressed("sh_accept"):
		board_accept()
	elif Input.is_action_just_pressed("aa_activate"):
		board_sell()


# --- Runde und Spin -------------------------------------------------------------------------------

func stake_step(dir: int) -> void:
	if state != State.IDLE or run.in_runde:
		return
	if run.stake_step(dir):
		StonehubSound.play("aa_menu_move", -4.0, 1.0 + 0.06 * dir)
	elif dir > 0:
		hud.toast("Höherer Einsatz: zu wenig Münzen für eine Runde", AAUi.BAD)
		StonehubSound.play("aa_empty", -6.0)
	_after_change()


func start_round() -> void:
	if state != State.IDLE or run.in_runde:
		return
	var r := run.start_round()
	if not r.get("ok", false):
		return
	if r["frei"]:
		hud.toast("Freirunde! Die Spielhalle spendiert dir %d Spins." % int(r["spins"]), AAUi.GOOD, 3.0)
	elif r["gesenkt"]:
		hud.toast("Einsatz auf %s gesenkt – mehr reicht gerade nicht" % AAUi.fmt(run.einsatz), AAUi.TICKET, 3.0)
	StonehubSound.play("aa_coin_insert", -3.0)
	active_sel = _first_active(-1, 1)
	save()
	_after_change()


func pull_lever() -> void:
	if state != State.IDLE or not run.in_runde or run.spins_uebrig <= 0:
		return
	_coins_before = run.muenzen
	var res := run.spin()
	if res.is_empty():
		return
	last_result = res
	save()
	hud.hide_big()
	hud.caption("")
	hud.refresh(false)
	hud.hold_coins(_coins_before)   # Münzen zählen erst bei der Wertung hoch
	StonehubSound.play("aa_lever", -2.0)
	_animate_lever()
	reels.spin_to(res["grid"], res["stickers"])
	if reel_player.stream != null and not _test_mode:
		reel_player.play()
	state = State.SPIN
	_set_bulbs("spin")
	if res["sparks"]:
		hud.toast("Funkenflug!", AAUi.NEON[3], 1.4)
		StonehubSound.play("aa_sparks", -6.0)
	_update_prompt()


func _animate_lever() -> void:
	var lever: Node3D = mach.get("lever")
	if lever == null:
		return
	if _lever_tw != null and _lever_tw.is_valid():
		_lever_tw.kill()
	_lever_tw = lever.create_tween()
	_lever_tw.tween_property(lever, "rotation:x", 1.05, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_lever_tw.tween_property(lever, "rotation:x", 0.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_reel_stopped(i: int) -> void:
	StonehubSound.play("aa_reel_stop", -4.0, 1.0 + i * 0.04)
	if i == AASym.COLS - 1:
		reel_player.stop()


func _on_reels_stopped() -> void:
	reel_player.stop()
	if state == State.SPIN or (state == State.PAUSE and _back_state == State.SPIN):
		_begin_scoring()


func _begin_scoring() -> void:
	var res := last_result
	_score_queue = []
	if res["luck_cells"].size() > 0:
		_score_queue.append({"kind": "glueck"})
	var pats: Array = res["patterns"].duplicate()
	pats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["pay"]) < int(b["pay"]))
	for p in pats:
		_score_queue.append({"kind": "muster", "p": p})
	if int(res["mult"]) > 1 and not pats.is_empty():
		_score_queue.append({"kind": "mal"})
	_score_queue.append({"kind": "summe"})
	_score_step = clampf(2.4 / maxf(1.0, pats.size()), 0.13, 0.34)
	_score_t = 0.0
	_score_hits = 0
	_score_done_t = -1.0
	if state == State.PAUSE:
		_back_state = State.SCORE
	else:
		state = State.SCORE
	_set_bulbs("idle")
	_update_prompt()


func _step_scoring(delta: float) -> void:
	if _score_done_t >= 0.0:
		_score_done_t -= delta
		if _score_done_t <= 0.0:
			_finish_spin()
		return
	_score_t -= delta
	while _score_t <= 0.0 and not _score_queue.is_empty():
		var step: Dictionary = _score_queue.pop_front()
		_show_score_step(step)
		_score_t += _score_step if step["kind"] == "muster" else 0.35
	if _score_queue.is_empty() and _score_t <= 0.0 and _score_done_t < 0.0:
		_score_done_t = 0.55


func _show_score_step(step: Dictionary) -> void:
	var res := last_result
	match step["kind"]:
		"glueck":
			reels.highlight(res["luck_cells"], Color8(255, 214, 90))
			hud.caption("Glück %d!" % int(res["luck"]), AAUi.NEON[3])
			StonehubSound.play("aa_luck", -4.0)
		"muster":
			var p: Dictionary = step["p"]
			var col: Color = AAUi.NEON[_score_hits % AAUi.NEON.size()]
			if _score_hits == 0:
				reels.clear_highlights()
			reels.highlight(p["cells"], col)
			var txt := "%s · %s  %d × %d" % [AASym.pattern_name(p["id"]), AASym.NAMES[int(p["sym"])], int(p["value"]),
				int(p["factor"])]
			if int(p["gold"]) > 0:
				txt += " × %d Gold" % (1 << int(p["gold"]))
			if run.rundeneinsatz > 1:
				txt += " × %s" % AAUi.fmt(run.rundeneinsatz)
			hud.caption(txt, col)
			hud.popup("+" + AAUi.fmt(int(p["pay"])), _pattern_screen_pos(p["cells"]), col)
			StonehubSound.play("aa_hit", -5.0, minf(2.2, 1.0 + _score_hits * 0.09))
			_score_hits += 1
		"mal":
			var names := []
			for vm: Array in run.mods()["viele_muster"]:
				if res["patterns"].size() >= int(vm[0]):
					names.append("Winkekatze")
			if int(res.get("vorgemerkt", {}).get("mal", 1)) > 1:
				names.append("Taschenrechner")
			hud.caption("× %s  %s" % [AAUi.fmt(int(res["mult"])), " · ".join(names)], AAUi.NEON[1])
			StonehubSound.play("aa_mult", -4.0)
		"summe":
			var total := int(res["total"])
			hud.refresh()
			_update_leds(total)
			if res["jackpot"]:
				hud.big("JACKPOT!  +" + AAUi.fmt(total), AAUi.NEON[3], 2.6)
				StonehubSound.play("aa_jackpot", -1.0)
				_set_bulbs("jackpot")
			elif total > 0:
				hud.big("+" + AAUi.fmt(total), AAUi.COIN, 1.3)
				var big := total >= 20 * run.rundeneinsatz
				StonehubSound.play("aa_win_big" if big else "aa_win_small", -3.0)
				_set_bulbs("win")
			else:
				hud.caption("Kein Muster", AAUi.DIM)
				StonehubSound.play("aa_none", -8.0)
			if res["trost"]:
				hud.caption("Trostpreis (Glückspilz)", AAUi.GOOD)
			if int(res["tickets"]) > 0:
				hud.popup("+" + AAUi.tickets_text(int(res["tickets"])), Vector2(250, 150), AAUi.TICKET, 24)
				StonehubSound.play("aa_ticket", -6.0)
			var recs: Array = res.get("rekorde", [])
			if recs.has("gewinn") and total > 0 and run.statistik["spins"] > 1:
				hud.toast("Neuer Rekord: größter Gewinn!", AAUi.GOOD, 2.5)


func _pattern_screen_pos(cells: PackedInt32Array) -> Vector2:
	var sum := Vector3.ZERO
	for c in cells:
		sum += reels.cell_world(c)
	var wp := sum / maxf(1.0, cells.size())
	if not cam.is_inside_tree():
		return Vector2(640, 420)
	return cam.unproject_position(wp + Vector3(0, 0.05, 0.05))


## A während der Wertung: alles auf einmal zeigen.
func skip_scoring() -> void:
	if state != State.SCORE:
		return
	var any := false
	while not _score_queue.is_empty():
		var step: Dictionary = _score_queue.pop_front()
		if step["kind"] == "muster":
			var p: Dictionary = step["p"]
			if not any:
				reels.clear_highlights()
				any = true
			reels.highlight(p["cells"], AAUi.NEON[_score_hits % AAUi.NEON.size()])
			_score_hits += 1
		elif step["kind"] == "summe":
			_show_score_step(step)
	if _score_done_t < 0.0 or _score_done_t > 0.15:
		_score_done_t = 0.15
	else:
		_finish_spin()


func _finish_spin() -> void:
	_score_done_t = -1.0
	hud.refresh()
	if last_result.get("runde_fertig", false):
		_finish_round()
	else:
		state = State.IDLE
		_after_change()


func _finish_round() -> void:
	last_summary = run.end_round()
	save()
	hud.show_summary(last_summary)
	state = State.ROUND_END
	_summary_t = SUMMARY_TIME if not _test_mode else 1e9
	active_sel = -1
	StonehubSound.play("aa_round_end", -4.0)
	_after_change()


func close_summary() -> void:
	if state != State.ROUND_END:
		return
	hud.hide_summary()
	state = State.IDLE
	hud.caption("")
	_after_change()


# --- Aktive Glücksbringer -------------------------------------------------------------------------

func _first_active(from: int, dir: int) -> int:
	for k in range(1, AARun.PLAETZE_MAX + 1):
		var i := posmod(from + dir * k, AARun.PLAETZE_MAX)
		if i < run.plaetze and run.ausgeruestet[i] != null and AACharms.is_active(str(run.ausgeruestet[i]["id"])):
			return i
	return -1


func select_active(dir: int) -> void:
	var n := _first_active(active_sel, dir)
	if n >= 0 and n != active_sel:
		active_sel = n
		StonehubSound.play("aa_menu_move", -6.0)
	_after_change()


func activate() -> void:
	if state != State.IDLE or not run.in_runde:
		return
	if active_sel < 0:
		active_sel = _first_active(-1, 1)
	if active_sel < 0:
		hud.toast("Kein aktiver Glücksbringer ausgerüstet", AAUi.DIM)
		return
	var r := run.activate(active_sel)
	if not r.get("ok", false):
		hud.toast(str(r.get("grund", "Geht nicht")), AAUi.BAD)
		StonehubSound.play("aa_empty", -6.0)
		return
	StonehubSound.play("aa_activate", -3.0)
	var id := str(r["id"])
	hud.toast("%s aktiviert%s" % [AACharms.display_name(id), " und verbraucht" if r["verbraucht"] else ""],
		AAUi.NEON[2], 2.4)
	if r["verbraucht"]:
		active_sel = _first_active(-1, 1)
	save()
	_after_change()


func _pending_text() -> String:
	var v := run.vorgemerkt
	var parts := []
	if int(v.get("glueck", 0)) > 0:
		parts.append("+%d Glück" % int(v["glueck"]))
	if int(v.get("mal", 1)) > 1:
		parts.append("zahlt × %d" % int(v["mal"]))
	if v.get("ohne", []).size() > 0:
		var names := []
		for s in v["ohne"]:
			names.append(AASym.PLURAL[AASym.index_of(str(s))])
		parts.append("ohne " + " und ".join(names))
	return ("Nächster Spin: " + " · ".join(parts)) if not parts.is_empty() else ""


# --- Preistheke -----------------------------------------------------------------------------------

## Fünf Sockel: 4 Glücksbringer + neuer Platz. {"kind": "charm"/"platz"/"leer", "id"}
func shop_items() -> Array:
	var out := []
	for i in AARun.THEKE:
		var id := str(run.theke[i])
		out.append({"kind": "charm" if id != "" else "leer", "id": id})
	out.append({"kind": "platz" if run.slot_price() > 0 else "leer", "id": "platz"})
	return out


func shop_select(i: int) -> void:
	var n := clampi(i, 0, AAArt.THEKE_Z.size() - 1)
	if n != shop_sel:
		shop_sel = n
		StonehubSound.play("aa_menu_move", -6.0)
	_update_shop()


func shop_buy() -> void:
	if state != State.SHOP:
		return
	var it: Dictionary = shop_items()[shop_sel]
	var r := {}
	match it["kind"]:
		"charm":
			r = run.buy(shop_sel)
		"platz":
			r = run.buy_slot()
		_:
			hud.toast("Ausverkauft – neue Ware nach der nächsten Runde", AAUi.DIM)
			StonehubSound.play("aa_empty", -6.0)
			return
	if not r.get("ok", false):
		hud.toast(str(r.get("grund", "Geht nicht")), AAUi.BAD)
		StonehubSound.play("aa_empty", -6.0)
		return
	if it["kind"] == "platz":
		StonehubSound.play("aa_unlock", -3.0)
		hud.toast("Platz %d freigeschaltet" % int(r["plaetze"]), AAUi.GOOD, 2.5)
	else:
		StonehubSound.play("aa_buy", -3.0)
		var id := str(r["id"])
		match str(r["wohin"]):
			"platz":
				hud.toast("%s ausgerüstet (Platz %d)" % [AACharms.display_name(id), int(r["index"]) + 1], AAUi.GOOD, 2.5)
			"ablage":
				hud.toast("%s liegt in der Ablage – im Setzkasten ausrüsten (RB)" % AACharms.display_name(id), AAUi.TICKET, 3.0)
			"sofort":
				hud.toast("%s: %d Glücksbringer aufgeladen" % [AACharms.display_name(id), int(r["aufgeladen"])], AAUi.GOOD, 2.5)
	save()
	_after_change()
	_update_shop()


func shop_reroll() -> void:
	if state != State.SHOP:
		return
	var r := run.reroll()
	if not r.get("ok", false):
		hud.toast(str(r.get("grund", "Geht nicht")), AAUi.BAD)
		StonehubSound.play("aa_empty", -6.0)
		return
	StonehubSound.play("aa_reroll", -3.0)
	hud.toast("Neu bestückt (−%s)" % AAUi.coins_text(int(r["kosten"])), AAUi.TEXT)
	save()
	_after_change()
	_update_shop()


func _update_shop() -> void:
	var items := shop_items()
	for i in items.size():
		var it: Dictionary = items[i]
		var spr: Sprite3D = counter["sprites"][i]
		var tag: Label3D = counter["tags"][i]
		match it["kind"]:
			"charm":
				spr.texture = AATex.icon_texture(it["id"])
				spr.visible = true
				tag.text = AAUi.tickets_text(AACharms.price(it["id"]))
				tag.modulate = AAUi.TICKET if run.tickets >= AACharms.price(it["id"]) else AAUi.BAD
			"platz":
				spr.texture = AATex.icon_texture("platz")
				spr.visible = true
				tag.text = AAUi.coins_text(run.slot_price())
				tag.modulate = AAUi.COIN if run.muenzen >= run.slot_price() else AAUi.BAD
			_:
				spr.visible = false
				tag.text = "ausverkauft" if i < AARun.THEKE else "alle Plätze frei"
				tag.modulate = AAUi.DIM
	var cur: Node3D = counter["cursor"]
	cur.visible = state == State.SHOP
	cur.position = Vector3(AAArt.THEKE_X, AAArt.THEKE_Y + 0.005, AAArt.THEKE_Z[shop_sel])
	if state != State.SHOP:
		return
	var sel: Dictionary = items[shop_sel]
	var hints := [["◀▶", "Wählen"], ["A", "Kaufen"], ["X", "Neu bestücken (%s)" % AAUi.coins_text(run.reroll_cost())],
		["B", "Zurück"]]
	match sel["kind"]:
		"charm":
			var id: String = sel["id"]
			var d := AACharms.def(id)
			var p := AACharms.price(id)
			var status := ""
			var scol := AAUi.DIM
			if run.tickets < p:
				status = "Es fehlen %s" % AAUi.tickets_text(p - run.tickets)
				scol = AAUi.BAD
			elif AACharms.is_instant(id):
				status = "Wirkt sofort, braucht keinen Platz"
				scol = AAUi.GOOD
			elif run.free_index("platz") >= 0:
				status = "Kommt auf Platz %d" % (run.free_index("platz") + 1)
				scol = AAUi.GOOD
			elif run.free_index("ablage") >= 0:
				status = "Plätze voll – kommt in die Ablage"
				scol = AAUi.TICKET
			else:
				status = "Kein Platz frei – erst verkaufen"
				scol = AAUi.BAD
			var kind := "%s · %s" % [AACharms.kind_label(id), AACharms.RARITY_NAMES[int(d["rar"])]]
			if AACharms.is_active(id):
				kind += " · %d Ladung%s" % [AACharms.max_charges(id), "" if AACharms.max_charges(id) == 1 else "en"]
			info.show_item("PREISTHEKE · %s" % AAUi.tickets_text(run.tickets), id, AACharms.display_name(id), kind,
				AACharms.text(id), "PREIS", AAUi.tickets_text(p), AAUi.TICKET, status, scol, hints,
				AACharms.RARITY_COLORS[int(d["rar"])])
		"platz":
			var price := run.slot_price()
			var ok := run.muenzen >= price
			info.show_item("PREISTHEKE · %s" % AAUi.coins_text(run.muenzen), "platz", "Neuer Platz",
				"Erweiterung · Platz %d von %d" % [run.plaetze + 1, AARun.PLAETZE_MAX],
				"Schaltet einen weiteren Platz im Setzkasten frei – dort wirken Glücksbringer.",
				"PREIS", AAUi.coins_text(price), AAUi.COIN, "" if ok else "Es fehlen %s" % AAUi.coins_text(price - run.muenzen),
				AAUi.BAD, hints)
		_:
			info.show_item("PREISTHEKE", "", "Ausverkauft" if shop_sel < AARun.THEKE else "Alle Plätze frei",
				"", "Neue Ware gibt es nach jeder Runde – oder sofort mit „Neu bestücken“." if shop_sel < AARun.THEKE
				else "Mehr Plätze gibt es nicht.", "", "", AAUi.DIM, "", AAUi.DIM, hints)


# --- Setzkasten -----------------------------------------------------------------------------------

static func board_slot(cur: Vector2i) -> Dictionary:
	if cur.y < 2:
		return {"area": "platz", "i": cur.y * AAArt.KASTEN_COLS + cur.x}
	return {"area": "ablage", "i": (cur.y - 2) * AAArt.KASTEN_COLS + cur.x}


func board_move(d: Vector2i) -> void:
	var n := Vector2i(clampi(board_cur.x + d.x, 0, AAArt.KASTEN_COLS - 1), clampi(board_cur.y + d.y, 0, AAArt.KASTEN_ROWS - 1))
	if n != board_cur:
		board_cur = n
		StonehubSound.play("aa_menu_move", -7.0)
	_update_board()


func board_accept() -> void:
	if state != State.BOARD:
		return
	var s := board_slot(board_cur)
	if not run.slot_usable(s["area"], s["i"]):
		hud.toast("Gesperrter Platz – an der Preistheke freischalten", AAUi.BAD)
		StonehubSound.play("aa_empty", -6.0)
		return
	if held.is_empty():
		if run.get_entry(s["area"], s["i"]) == null:
			StonehubSound.play("aa_empty", -8.0)
			return
		held = s.duplicate()
		StonehubSound.play("aa_pickup", -4.0)
	else:
		if held["area"] != s["area"] or held["i"] != s["i"]:
			run.move_entry(held["area"], held["i"], s["area"], s["i"])
			StonehubSound.play("aa_equip" if s["area"] == "platz" else "aa_pickup", -3.0)
			save()
		else:
			StonehubSound.play("aa_pickup", -6.0)
		held = {}
	_after_change()
	_update_board()


func board_sell() -> void:
	if state != State.BOARD:
		return
	var s: Dictionary = held if not held.is_empty() else board_slot(board_cur)
	var e = run.get_entry(s["area"], s["i"])
	if e == null:
		StonehubSound.play("aa_empty", -8.0)
		return
	var id := str(e["id"])
	_ask("verkaufen", "%s verkaufen?" % AACharms.display_name(id),
		"Du bekommst %s zurück." % AAUi.tickets_text(AACharms.sell_price(id)), s)


func _update_board() -> void:
	var sprites: Array = kasten["sprites"]
	var locks: Array = kasten["locks"]
	for row in AAArt.KASTEN_ROWS:
		for col in AAArt.KASTEN_COLS:
			var k := row * AAArt.KASTEN_COLS + col
			var s := board_slot(Vector2i(col, row))
			var spr: Sprite3D = sprites[k]
			var e = run.get_entry(s["area"], s["i"])
			var is_held: bool = not held.is_empty() and held["area"] == s["area"] and held["i"] == s["i"]
			spr.visible = e != null and not is_held
			if e != null:
				var id := str(e["id"])
				spr.texture = AATex.icon_texture(id if AACharms.has(id) else "unbekannt")
				var dim := AACharms.is_active(id) and int(e["ladungen"]) <= 0
				spr.modulate = Color(1, 1, 1, 0.5) if dim else Color.WHITE
			if row < 2:
				var lk: Sprite3D = locks[k]
				lk.visible = not run.slot_usable("platz", s["i"])
	var cur: Node3D = kasten["cursor"]
	cur.visible = state == State.BOARD
	cur.position = AAArt.kasten_pos(board_cur.x, board_cur.y) + Vector3(-0.055, 0, 0)
	var hs: Sprite3D = kasten["held"]
	hs.visible = not held.is_empty()
	if not held.is_empty():
		var he = run.get_entry(held["area"], held["i"])
		if he != null:
			hs.texture = AATex.icon_texture(str(he["id"]) if AACharms.has(str(he["id"])) else "unbekannt")
		hs.position = AAArt.kasten_pos(board_cur.x, board_cur.y) + Vector3(-0.12, 0.05, 0)
	if state != State.BOARD:
		return
	var s := board_slot(board_cur)
	var e = run.get_entry(s["area"], s["i"])
	var where := ("Platz %d" % (s["i"] + 1)) if s["area"] == "platz" else ("Ablage %d" % (s["i"] + 1))
	var title := "SETZKASTEN · %s · %d von %d Plätzen freigeschaltet" % [where, run.plaetze, AARun.PLAETZE_MAX]
	var hints: Array
	if not held.is_empty():
		var he = run.get_entry(held["area"], held["i"])
		var hid := str(he["id"]) if he != null else ""
		hints = [["Steuerkreuz", "Fach"], ["A", "Hier ablegen"], ["X", "Verkaufen"], ["B", "Abbrechen"]]
		var target := "Tauscht mit %s" % AACharms.display_name(str(e["id"])) if e != null and not (held["area"] == s["area"] and held["i"] == s["i"]) else ""
		var wirkt := "Wirkt auf einem Platz" if s["area"] == "platz" else "Ruht in der Ablage (ohne Wirkung)"
		info.show_item(title, hid, AACharms.display_name(hid), "Angehoben · " + AACharms.kind_label(hid),
			AACharms.text(hid), "", "", AAUi.DIM, target if target != "" else wirkt,
			AAUi.TICKET if target != "" else (AAUi.GOOD if s["area"] == "platz" else AAUi.DIM), hints)
		return
	hints = [["Steuerkreuz", "Fach"], ["A", "Nehmen"], ["X", "Verkaufen"], ["B", "Zurück"]]
	if not run.slot_usable(s["area"], s["i"]):
		info.show_item(title, "schloss", "Gesperrter Platz", "Platz %d" % (s["i"] + 1),
			"An der Preistheke (LB) lässt sich der nächste Platz für Münzen freischalten.", "", "", AAUi.DIM,
			"nächster: %s" % AAUi.coins_text(run.slot_price()) if run.slot_price() > 0 else "", AAUi.DIM,
			[["Steuerkreuz", "Fach"], ["B", "Zurück"]])
	elif e == null:
		info.show_item(title, "", "Leeres Fach", "Platz – hier wirken Glücksbringer" if s["area"] == "platz"
			else "Ablage – hier ruhen Glücksbringer ohne Wirkung", "Glücksbringer gibt es an der Preistheke (LB).",
			"", "", AAUi.DIM, "", AAUi.DIM, [["Steuerkreuz", "Fach"], ["B", "Zurück"]])
	else:
		var id := str(e["id"])
		var known := AACharms.has(id)
		var kind := AACharms.kind_label(id)
		if known:
			kind += " · " + AACharms.RARITY_NAMES[int(AACharms.def(id)["rar"])]
		if AACharms.is_active(id):
			kind += " · Ladungen %d / %d" % [int(e["ladungen"]), AACharms.max_charges(id)]
		var status := "Wirkt" if s["area"] == "platz" else "In der Ablage: ohne Wirkung"
		info.show_item(title, id if known else "unbekannt", AACharms.display_name(id), kind, AACharms.text(id),
			"VERKAUFSWERT", AAUi.tickets_text(AACharms.sell_price(id)), AAUi.TICKET, status,
			AAUi.GOOD if s["area"] == "platz" else AAUi.DIM, hints,
			AACharms.RARITY_COLORS[int(AACharms.def(id)["rar"])] if known else AAUi.DIM)


# --- Rückfragen, Pause, Tafeln --------------------------------------------------------------------

func _ask(action: String, title: String, sub: String, data: Dictionary = {}) -> void:
	_confirm_action = action
	_confirm_data = data
	_back_state = state
	confirm.set_title(title)
	confirm.set_subtitle(sub)
	confirm.open(0)
	if state == State.START:
		start_menu.close()
	state = State.CONFIRM


func _on_confirm_chosen(i: int) -> void:
	if state != State.CONFIRM:
		return
	confirm.close()
	var yes := i == 1
	match _confirm_action:
		"neu":
			if yes:
				state = State.START
				logo.visible = false
				_new_game()
			else:
				_show_start()
		"verkaufen":
			state = _back_state
			if yes:
				var r := run.sell(_confirm_data["area"], _confirm_data["i"])
				if r.get("ok", false):
					StonehubSound.play("aa_sell", -3.0)
					hud.toast("%s verkauft (+%s)" % [AACharms.display_name(str(r["id"])), AAUi.tickets_text(int(r["tickets"]))],
						AAUi.TICKET, 2.5)
					held = {}
					save()
			_after_change()
			_update_board()


func pause() -> void:
	if state in [State.PAUSE, State.START, State.LOADING, State.CONFIRM, State.MOVE, State.TABLE, State.HELP, State.RECORDS]:
		return
	_back_state = state
	state = State.PAUSE
	get_tree().paused = true
	pause_menu.open(0)
	StonehubSound.dim_music(true)
	reel_player.stream_paused = true


func resume() -> void:
	if state != State.PAUSE:
		return
	pause_menu.close()
	get_tree().paused = false
	state = _back_state
	StonehubSound.dim_music(false)
	reel_player.stream_paused = false
	if state == State.SPIN and not reels.is_spinning():
		_begin_scoring()
	_update_prompt()


func _on_pause_chosen(i: int) -> void:
	if state != State.PAUSE:
		return
	match PAUSE_ITEMS[i]:
		"Weiter":
			resume()
		"Gewinntabelle":
			pause_menu.close()
			_overlay_back = State.PAUSE
			table.open()
			state = State.TABLE
		"Rekorde":
			pause_menu.close()
			_open_overlay(records, State.RECORDS)
		"Steuerung":
			pause_menu.close()
			_open_overlay(help, State.HELP)
		"Zurück zum Hauptmenü":
			_to_main_menu()


func _open_overlay(ov: Control, s: State) -> void:
	_overlay_back = state
	if state == State.START:
		start_menu.close()
	ov.call("open")
	state = s


func _close_overlay() -> void:
	help.close()
	records.close()
	state = _overlay_back
	if state == State.PAUSE:
		pause_menu.open(pause_menu.index)
	elif state == State.START:
		start_menu.open(start_menu.index)


func open_table() -> void:
	if state not in [State.IDLE, State.SHOP, State.BOARD]:
		return
	_overlay_back = state
	table.open()
	state = State.TABLE
	StonehubSound.play("aa_menu_accept", -6.0)


func close_table() -> void:
	table.close()
	state = _overlay_back
	if state == State.PAUSE:
		pause_menu.open(pause_menu.index)
	StonehubSound.play("aa_menu_back", -6.0)


# --- Anzeige --------------------------------------------------------------------------------------

func _after_change(snap := false) -> void:
	if active_sel >= 0 and (active_sel >= run.plaetze or run.ausgeruestet[active_sel] == null
			or not AACharms.is_active(str(run.ausgeruestet[active_sel]["id"]))):
		active_sel = _first_active(-1, 1)
	hud.selected_slot = active_sel if run.in_runde else -1
	hud.refresh(snap)
	if not counter.is_empty():
		_update_shop()
		_update_board()
	_update_leds(int(last_result.get("total", 0)))
	_update_prompt()
	if state == State.IDLE and run.in_runde:
		hud.caption(_pending_text(), AAUi.NEON[3])


func _update_leds(win: int) -> void:
	if mach.is_empty():
		return
	mach["led_kredit"].text = "KREDIT " + AAUi.fmt(run.muenzen)
	mach["led_einsatz"].text = "EINSATZ " + AAUi.fmt(run.rundeneinsatz if run.in_runde else run.einsatz)
	mach["led_gewinn"].text = "GEWINN " + AAUi.fmt(win)


func _update_prompt() -> void:
	if hud == null:
		return
	match state:
		State.IDLE:
			if run.in_runde:
				var items := [["A", "Hebel ziehen (%d übrig)" % run.spins_uebrig]]
				if _first_active(-1, 1) >= 0:
					items.append(["◀▶", "Glücksbringer"])
					items.append(["X", "Aktivieren"])
				items.append(["Y", "Tabelle"])
				hud.set_prompt(items)
			else:
				var start_txt := "Freirunde starten" if run.is_free_round() else "Runde starten (%s)" % AAUi.coins_text(run.round_cost())
				hud.set_prompt([["A", start_txt], ["▲▼", "Einsatz %s" % AAUi.fmt(run.einsatz)], ["LB", "Preistheke"],
					["RB", "Glücksbringer"], ["Y", "Tabelle"]])
		State.SPIN:
			hud.set_prompt([["A", "Anhalten"]])
		State.SCORE:
			hud.set_prompt([["A", "Weiter"]])
		_:
			hud.set_prompt([])


func _set_bulbs(mode: String) -> void:
	_bulb_mode = mode
	_bulb_mode_t = 0.0
	_bulb_t = 0.0
	_paint_bulbs()


func _update_bulbs(delta: float) -> void:
	if mach.is_empty():
		return
	_bulb_t += delta
	_bulb_mode_t += delta
	var rate := {"idle": 0.28, "spin": 0.06, "win": 0.14, "jackpot": 0.08}.get(_bulb_mode, 0.3) as float
	if _bulb_mode in ["win", "jackpot"] and _bulb_mode_t > (1.6 if _bulb_mode == "win" else 3.2):
		_set_bulbs("idle")
		return
	if _bulb_t >= rate:
		_bulb_t = 0.0
		_bulb_phase += 1
		_paint_bulbs()


func _paint_bulbs() -> void:
	var mm: MultiMesh = mach["bulbs"].multimesh
	var on := Color(1.0, 0.86, 0.42)
	var off := Color(0.32, 0.24, 0.12)
	for i in mm.instance_count:
		var c := off
		match _bulb_mode:
			"idle":
				c = on if (i + _bulb_phase) % 3 == 0 else off
			"spin":
				c = on if (i + _bulb_phase) % 4 < 2 else off
			"win":
				c = on if _bulb_phase % 2 == 0 else off
			"jackpot":
				c = Color.from_hsv(fposmod((i * 0.06) + _bulb_phase * 0.07, 1.0), 0.75, 1.0)
		mm.set_instance_color(i, c)


func _update_bob(delta: float) -> void:
	if state != State.SHOP and state != State.MOVE:
		return
	_bob_t += delta
	for i in counter["sprites"].size():
		var s: Sprite3D = counter["sprites"][i]
		var sel: bool = i == shop_sel and state == State.SHOP
		s.position.y = AAArt.THEKE_Y + 0.115 + (sin(_bob_t * 3.0) * 0.012 + 0.02 if sel else 0.0)
		s.scale = Vector3.ONE * (1.15 if sel else 1.0)
