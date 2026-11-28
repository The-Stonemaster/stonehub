extends Node3D
## Tractioneer – Low-Poly-Offroad-Simulation mit LKW (angelehnt an bekannte Offroad-Simulationen).
## Beschreibung: spezifikation/tractioneer.md (Projekt „Vibedeck“).
##
## Ablauf: Karte erzeugen → Fahrzeugwahl (Kamera kreist um den LKW am Startplatz) → Fahren.
## Pause (Start): Weiter, LKW aufrichten, Zurück zum Start, Fahrzeug wechseln, Steuerung, Hauptmenü.
## Vorerst gibt es keine Aufgaben – nur Fahren. Missionen kommen später.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_tractioneer"
const PAUSE_ITEMS := ["Weiter", "LKW aufrichten", "Zurück zum Start", "Fahrzeug wechseln", "Steuerung",
	"Zurück zum Hauptmenü"]

enum State { LOADING, SELECT, DRIVE, PAUSE, HELP }

var state := State.LOADING
var loaded := false
var world: TRWorld
var truck: TRVehicle
var truck_index := 0
var trucks: Array[Dictionary] = []
var cam: TRCamera
var hud: TRHud
var select: TRSelect
var pause_menu: TRMenu
var help: TRHelp
var sound: TRAudio
var _ui: Control
var _loading: Control
var _test_mode := false
var player_input := true     ## Tests setzen das auf false und steuern den LKW selbst
var _hb_hint_t := 0.0
var _bump_t := 0.0
var _engine_on := false


func _ready() -> void:
	OS.low_processor_usage_mode = false  # im Spiel wird jedes Bild gezeichnet (V-Sync begrenzt)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().msaa_3d = Viewport.MSAA_4X
	StonehubInput.ensure_menu_actions()
	setup_input()
	trucks = TRTrucks.all()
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
		# Ladebildschirm erst zeichnen, dann die Karte erzeugen
		await get_tree().process_frame
		await get_tree().process_frame
	await _build()


static func setup_input() -> void:
	var I := StonehubInput
	I.add("tr_steer_left", [I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0), I.joy_button(JOY_BUTTON_DPAD_LEFT)], 0.12)
	I.add("tr_steer_right", [I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0), I.joy_button(JOY_BUTTON_DPAD_RIGHT)], 0.12)
	I.add("tr_gas", [I.key(KEY_W), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.04)
	I.add("tr_brake", [I.key(KEY_S), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.04)
	I.add("tr_cam_left", [I.key(KEY_LEFT), I.joy_axis(JOY_AXIS_RIGHT_X, -1.0)], 0.12)
	I.add("tr_cam_right", [I.key(KEY_RIGHT), I.joy_axis(JOY_AXIS_RIGHT_X, 1.0)], 0.12)
	I.add("tr_cam_up", [I.key(KEY_UP), I.joy_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.12)
	I.add("tr_cam_down", [I.key(KEY_DOWN), I.joy_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.12)
	I.add("tr_camera", [I.key(KEY_C), I.joy_button(JOY_BUTTON_RIGHT_STICK)])
	I.add("tr_awd", [I.key(KEY_E), I.joy_button(JOY_BUTTON_X)])
	I.add("tr_diff", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_Y)])
	I.add("tr_low", [I.key(KEY_L), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("tr_handbrake", [I.key(KEY_SPACE), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("tr_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


func _make_loading() -> Control:
	var root := ColorRect.new()
	root.color = StonehubStyle.BG_TOP
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := TRUi.label("TRACTIONEER", 52)
	TRUi.place(root, t, Vector2(0, 330), Vector2(1280, 70))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := TRUi.label("Karte wird erzeugt …", 22, TRUi.DIM)
	TRUi.place(root, s, Vector2(0, 410), Vector2(1280, 40))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return root


func _build() -> void:
	world = TRWorld.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build(true)
	TRWorld.make_environment(world)
	cam = TRCamera.new()
	cam.process_mode = Node.PROCESS_MODE_PAUSABLE
	cam.world = world
	add_child(cam)
	cam.make_current()
	sound = TRAudio.new()
	sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sound)
	sound.setup()
	hud = TRHud.new()
	_ui.add_child(hud)
	hud.setup()
	hud.visible = false
	select = TRSelect.new()
	_ui.add_child(select)
	select.setup(trucks)
	select.changed.connect(_on_select_changed)
	select.chosen.connect(_on_select_chosen)
	select.back.connect(to_main_menu)
	pause_menu = TRMenu.new()
	_ui.add_child(pause_menu)
	pause_menu.setup("Pause", "", PAUSE_ITEMS, "Weiter")
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(resume)
	help = TRHelp.new()
	_ui.add_child(help)
	help.setup()
	help.back.connect(_close_help)
	_loading.queue_free()
	_loading = null
	# Das Gelände muss im Physikraum sein, bevor der LKW darauf gestellt wird
	await get_tree().physics_frame
	spawn_truck(truck_index)
	loaded = true
	open_select()


# --- Fahrzeug -------------------------------------------------------------------------

func spawn_truck(i: int) -> void:
	truck_index = clampi(i, 0, trucks.size() - 1)
	if truck != null:
		remove_child(truck)
		truck.queue_free()
	truck = TRVehicle.new()
	truck.process_mode = Node.PROCESS_MODE_PAUSABLE
	truck.setup(trucks[truck_index], world, true)
	add_child(truck)
	place_at_start()
	cam.truck = truck
	hud.truck = truck
	sound.truck = truck
	cam.snap_behind()


func place_at_start() -> void:
	var r := float(trucks[truck_index]["wheel_radius"])
	truck.place(world.spawn_pos + Vector3(0.0, r - 0.05, 0.0), world.spawn_yaw)
	truck.handbrake = false


# --- Fahrzeugwahl -------------------------------------------------------------------------

func open_select() -> void:
	state = State.SELECT
	hud.visible = false
	cam.showroom = true
	_clear_inputs()
	select.open(truck_index)
	if not _test_mode:
		StonehubSound.music(MUSIC, 0.8)
		StonehubSound.dim_music(false)


func _on_select_changed(i: int) -> void:
	spawn_truck(i)
	cam.showroom = true


func _on_select_chosen(i: int) -> void:
	if i != truck_index:
		spawn_truck(i)
	start_drive()


func start_drive() -> void:
	select.close()
	state = State.DRIVE
	hud.visible = true
	hud.show_hint(10.0)
	cam.showroom = false
	cam.snap_behind()
	if not _test_mode:
		StonehubSound.stop_music(1.2)
		if not _engine_on:
			StonehubSound.play("tr_start", -2.0)
			get_tree().create_timer(0.7).timeout.connect(_engine_start)
		else:
			sound.start()


func _engine_start() -> void:
	_engine_on = true
	if is_instance_valid(sound):
		sound.start()


# --- Fahren ---------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if state != State.DRIVE or truck == null:
		return
	if player_input:
		truck.input_steer = Input.get_axis("tr_steer_left", "tr_steer_right")
		truck.input_gas = Input.get_action_strength("tr_gas")
		truck.input_brake = Input.get_action_strength("tr_brake")
	if Input.is_action_just_pressed("tr_awd"):
		toggle_awd()
	if Input.is_action_just_pressed("tr_diff"):
		toggle_diff()
	if Input.is_action_just_pressed("tr_low"):
		toggle_low()
	if Input.is_action_just_pressed("tr_handbrake"):
		toggle_handbrake()
	if Input.is_action_just_pressed("tr_pause"):
		pause()
	# Hinweis: Gas bei angezogener Handbremse
	_hb_hint_t = maxf(0.0, _hb_hint_t - _delta)
	if truck.handbrake and truck.input_gas > 0.3 and _hb_hint_t <= 0.0:
		hud.toast("Handbremse lösen: RB", TRUi.WARN, 2.0)
		_hb_hint_t = 4.0
	# Harter Schlag in die Federung (Anschlag)
	_bump_t = maxf(0.0, _bump_t - _delta)
	if truck.max_bump > 0.9 and _bump_t <= 0.0:
		_sfx("tr_bump", clampf(-12.0 + truck.max_bump * 4.0, -12.0, 0.0))
		_bump_t = 0.35
	# Sicherheitsnetz: aus der Welt gefallen → zurück zum Start
	if truck.global_position.y < -40.0:
		place_at_start()
		cam.snap_behind()


func toggle_awd() -> void:
	truck.set_awd(not truck.drive.awd)
	_sfx("tr_toggle_on" if truck.drive.awd else "tr_toggle_off")
	hud.toast("Allrad an" if truck.drive.awd else "Allrad aus", TRUi.LAMP_AWD if truck.drive.awd else TRUi.DIM)


func toggle_diff() -> void:
	truck.set_diff_lock(not truck.drive.diff_lock)
	_sfx("tr_toggle_on" if truck.drive.diff_lock else "tr_toggle_off")
	hud.toast("Differentialsperre an" if truck.drive.diff_lock else "Differentialsperre aus",
		TRUi.LAMP_DIFF if truck.drive.diff_lock else TRUi.DIM)


func toggle_low() -> void:
	truck.set_low(not truck.is_low())
	_sfx("tr_shift")
	hud.toast("Untersetzung (L)" if truck.is_low() else "Automatik (A)", TRUi.LAMP_AWD if truck.is_low() else TRUi.DIM)


func toggle_handbrake() -> void:
	truck.handbrake = not truck.handbrake
	_sfx("tr_handbrake")
	hud.toast("Handbremse angezogen" if truck.handbrake else "Handbremse gelöst",
		TRUi.LAMP_BRAKE if truck.handbrake else TRUi.DIM)


func _clear_inputs() -> void:
	if truck != null:
		truck.input_steer = 0.0
		truck.input_gas = 0.0
		truck.input_brake = 0.0


func _process(delta: float) -> void:
	if not loaded:
		return
	if state == State.DRIVE or state == State.SELECT:
		var look := Vector2.ZERO
		if state == State.DRIVE:
			look = Input.get_vector("tr_cam_left", "tr_cam_right", "tr_cam_up", "tr_cam_down", 0.12)
			if Input.is_action_just_pressed("tr_camera"):
				cam.zoom_far = not cam.zoom_far
		cam.update_view(delta, look)
		sound.update(delta)


func _sfx(sound_name: String, db := -3.0) -> void:
	if not _test_mode:
		StonehubSound.play(sound_name, db)


# --- Pause ----------------------------------------------------------------------------

func pause() -> void:
	state = State.PAUSE
	_clear_inputs()
	get_tree().paused = true
	pause_menu.set_subtitle(str(trucks[truck_index]["name"]))
	pause_menu.open(0)
	if not _test_mode:
		StonehubSound.music(MUSIC, 0.6)
		StonehubSound.dim_music(true)


func resume() -> void:
	pause_menu.close()
	help.close()
	get_tree().paused = false
	state = State.DRIVE
	if not _test_mode:
		StonehubSound.stop_music(0.4)


func _on_pause_chosen(i: int) -> void:
	match i:
		0:
			resume()
		1:
			truck.upright()
			resume()
			cam.snap_behind()
		2:
			place_at_start()
			resume()
			cam.snap_behind()
		3:
			pause_menu.close()
			get_tree().paused = false
			open_select()
		4:
			pause_menu.close()
			help.open()
			state = State.HELP
		_:
			to_main_menu()


func _close_help() -> void:
	help.close()
	pause_menu.open(4)
	state = State.PAUSE


## Start schließt die Pause wieder (nur im Pause-Menü selbst, nicht im Bild, in dem es geöffnet wurde).
func _unhandled_input(event: InputEvent) -> void:
	if state == State.PAUSE and pause_menu.active and not pause_menu.just_opened() \
			and event.is_action_pressed("tr_pause") and not event.is_action_pressed("sh_back"):
		resume()
		get_viewport().set_input_as_handled()


func to_main_menu() -> void:
	get_tree().paused = false
	set_physics_process(false)
	set_process(false)
	StonehubSound.dim_music(false)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_tree().change_scene_to_file(MAIN_MENU)


func _exit_tree() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if get_tree() != null:
		get_tree().paused = false
