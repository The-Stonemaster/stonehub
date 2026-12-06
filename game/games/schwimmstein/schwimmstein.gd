extends Node3D
## Schwimmstein – Boot-Simulator in endlosen, überfluteten Fliesenhallen (nach Leons Vorlagebild).
## Beschreibung: spezifikation/schwimmstein.md (Projekt „Vibedeck“).
##
## Ablauf: neue Welt erzeugen (jede Fahrt anders) → Bootswahl (Kamera kreist um das Boot am Startplatz)
## → Fahren und Flaschenposten sammeln. Pause (Start): Weiter, Aufrichten, Boot wechseln, Neue Welt,
## Flaschenposten, Steuerung, Spiegelungen an/aus, Hauptmenü.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_schwimmstein"
const PAUSE_ITEMS := ["Weiter", "Aufrichten", "Boot wechseln", "Neue Welt", "Flaschenposten", "Steuerung",
	"Spiegelungen: An", "Zurück zum Hauptmenü"]

enum State { LOADING, SELECT, PLAY, PAUSE, HELP, ALBUM, READ }

var state := State.LOADING
var loaded := false
var seed_v := 0
var world: SSWorld
var water: SSWater
var boat: SSBoat
var boat_index := 0
var boats: Array[Dictionary] = []
var cam: SSCamera
var hud: SSHud
var select: SSScreens.Select
var pause_menu: SSMenu
var help: SSScreens.Help
var album: SSScreens.Album
var reader: SSScreens.Reader
var bottles: SSBottles
var sound: SSAudio
var msgs := SSMessages.new()
var start_pos := Vector3.ZERO
var start_yaw := 0.0
var player_input := true     ## Tests setzen das auf false und steuern das Boot selbst
var _ui: Control
var _loading: Control
var _test_mode := false
var _album_from := State.PLAY
var _upright_cd := 0.0
var _save_t := 0.0
var process_us: Array[int] = []    ## Rechenzeit je Bild ohne Zeichnen (für Tests und Messungen)


func _ready() -> void:
	OS.low_processor_usage_mode = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().msaa_3d = Viewport.MSAA_2X
	StonehubInput.ensure_menu_actions()
	setup_input()
	boats = SSBoats.all()
	if not _test_mode:
		msgs.load_file()
	boat_index = msgs.boat
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(_ui)
	_loading = _make_loading("Hallen werden geflutet …")
	_ui.add_child(_loading)
	if not _test_mode:
		StonehubSound.music(MUSIC, 1.0)
		await get_tree().process_frame
		await get_tree().process_frame
	await _build()


static func setup_input() -> void:
	var I := StonehubInput
	I.add("ss_steer_left", [I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0), I.joy_button(JOY_BUTTON_DPAD_LEFT)], 0.15)
	I.add("ss_steer_right", [I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0), I.joy_button(JOY_BUTTON_DPAD_RIGHT)], 0.15)
	I.add("ss_fwd", [I.key(KEY_W), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0), I.joy_button(JOY_BUTTON_DPAD_UP)], 0.2)
	I.add("ss_rev", [I.key(KEY_S), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0), I.joy_button(JOY_BUTTON_DPAD_DOWN)], 0.2)
	I.add("ss_left", [I.key(KEY_Q), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.05)
	I.add("ss_right", [I.key(KEY_E), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.05)
	I.add("ss_back_l", [I.key(KEY_Z), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("ss_back_r", [I.key(KEY_C), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("ss_cam_left", [I.key(KEY_LEFT), I.joy_axis(JOY_AXIS_RIGHT_X, -1.0)], 0.12)
	I.add("ss_cam_right", [I.key(KEY_RIGHT), I.joy_axis(JOY_AXIS_RIGHT_X, 1.0)], 0.12)
	I.add("ss_cam_up", [I.key(KEY_UP), I.joy_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.12)
	I.add("ss_cam_down", [I.key(KEY_DOWN), I.joy_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.12)
	I.add("ss_camera", [I.key(KEY_V), I.joy_button(JOY_BUTTON_RIGHT_STICK)])
	I.add("ss_upright", [I.key(KEY_R), I.joy_button(JOY_BUTTON_Y)])
	I.add("ss_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])
	I.add("ss_album", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_BACK)])
	I.add("ss_album_menu", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_X)])


func _make_loading(text: String) -> Control:
	var root := ColorRect.new()
	root.color = StonehubStyle.BG_TOP
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := SSUi.label("SCHWIMMSTEIN", 52)
	SSUi.place(root, t, Vector2(0, 330), Vector2(1280, 70))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := SSUi.label(text, 22, SSUi.DIM)
	SSUi.place(root, s, Vector2(0, 410), Vector2(1280, 40))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return root


func _build() -> void:
	SSArt.prepare()
	make_environment(self)
	water = SSWater.new()
	water.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(water)
	if not _test_mode or DisplayServer.get_name() != "headless":
		water.build_visual()
		water.set_reflections(msgs.reflections)
	world = SSWorld.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	bottles = SSBottles.new()
	bottles.process_mode = Node.PROCESS_MODE_PAUSABLE
	bottles.test_mode = _test_mode
	add_child(bottles)
	seed_v = randi() if seed_v == 0 else seed_v
	world.setup(seed_v, water)
	bottles.setup(world, water)
	bottles.collected.connect(_on_bottle)
	_new_world(seed_v)
	cam = SSCamera.new()
	cam.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(cam)
	cam.make_current()
	sound = SSAudio.new()
	sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sound)
	sound.setup()
	hud = SSHud.new()
	_ui.add_child(hud)
	hud.setup(msgs)
	hud.visible = false
	select = SSScreens.Select.new()
	_ui.add_child(select)
	select.setup(boats)
	select.changed.connect(_on_select_changed)
	select.chosen.connect(_on_select_chosen)
	select.back.connect(to_main_menu)
	select.album.connect(func() -> void: open_album(State.SELECT))
	pause_menu = SSMenu.new()
	_ui.add_child(pause_menu)
	pause_menu.setup("Pause", "", PAUSE_ITEMS, "Weiter")
	pause_menu.set_item(6, _refl_label())
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(resume)
	help = SSScreens.Help.new()
	_ui.add_child(help)
	help.setup()
	help.back.connect(_close_help)
	album = SSScreens.Album.new()
	_ui.add_child(album)
	album.setup(msgs)
	album.back.connect(_close_album)
	reader = SSScreens.Reader.new()
	_ui.add_child(reader)
	reader.setup()
	reader.closed.connect(_close_reader)
	_loading.queue_free()
	_loading = null
	await get_tree().physics_frame
	spawn_boat(boat_index)
	loaded = true
	open_select()


static func make_environment(parent: Node) -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.52, 0.92)
	sm.sky_horizon_color = Color(0.72, 0.86, 0.98)
	sm.ground_horizon_color = Color(0.72, 0.86, 0.98)
	sm.ground_bottom_color = Color(0.5, 0.7, 0.8)
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.85, 0.92)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.86, 0.93, 0.97)
	env.fog_depth_begin = 30.0
	env.fog_depth_end = 128.0
	env.fog_depth_curve = 1.5
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.name = "Umgebung"
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Licht"
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.light_energy = 0.75
	sun.rotation_degrees = Vector3(-62.0, -30.0, 0.0)
	sun.shadow_enabled = false
	parent.add_child(sun)


## Neue Welt mit Saat s: alles neu erzeugen, Startplatz bestimmen.
func _new_world(s: int) -> void:
	seed_v = s
	water.reset(s)
	bottles.reset()
	world.reset(s)
	var sp := world.gen.start_pose()
	start_pos = sp["pos"]
	start_yaw = float(sp["yaw"])
	world.build_all(start_pos)


# --- Boot -------------------------------------------------------------------------------

## Neues Boot am Startplatz (Bootswahl) bzw. an der Stelle des bisherigen Boots (at_start = false).
func spawn_boat(i: int, at_start := true) -> void:
	boat_index = clampi(i, 0, boats.size() - 1)
	var keep := Transform3D(Basis(Vector3.UP, start_yaw), start_pos)
	if boat != null:
		if not at_start:
			keep = Transform3D(Basis(Vector3.UP, boat.yaw_angle()), Vector3(boat.global_position.x, 0, boat.global_position.z))
		remove_child(boat)
		boat.queue_free()
	boat = SSBoat.new()
	boat.process_mode = Node.PROCESS_MODE_PAUSABLE
	boat.setup(boats[boat_index], water, true)
	add_child(boat)
	boat.place(keep.origin, atan2(-(-keep.basis.z).x, -(-keep.basis.z).z))
	boat.anchored = state == State.SELECT or state == State.LOADING
	cam.boat = boat
	hud.set_boat(boat)
	sound.set_boat(boat)
	cam.snap_behind()
	msgs.boat = boat_index


# --- Bootswahl --------------------------------------------------------------------------

func open_select() -> void:
	state = State.SELECT
	if boat != null:
		boat.anchored = true
	hud.visible = false
	cam.showroom = true
	_clear_inputs()
	select.open(boat_index, "%d / %d Flaschenposten" % [msgs.found.size(), SSMessages.count()])
	sound.stop()
	if not _test_mode:
		StonehubSound.music(MUSIC, 0.8)
		StonehubSound.dim_music(false)


func _on_select_changed(i: int) -> void:
	spawn_boat(i)
	cam.showroom = true


func _on_select_chosen(i: int) -> void:
	if i != boat_index:
		spawn_boat(i)
	start_play()


func start_play() -> void:
	select.close()
	state = State.PLAY
	boat.anchored = false
	if boat.kind == "sail":
		boat.sheet = 0.45
	hud.visible = true
	hud.show_hints(10.0)
	cam.showroom = false
	cam.snap_behind()
	sound.start()
	if not _test_mode:
		msgs.save_file()


# --- Fahren ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not loaded or get_tree().paused:
		return
	water.step(delta)
	if state == State.PLAY and boat != null:
		if player_input:
			boat.in_steer = Input.get_axis("ss_steer_left", "ss_steer_right")
			boat.in_fwd = Input.get_action_strength("ss_fwd")
			boat.in_rev = Input.get_action_strength("ss_rev")
			boat.in_left = Input.get_action_strength("ss_left")
			boat.in_right = Input.get_action_strength("ss_right")
			boat.in_back_l = Input.get_action_strength("ss_back_l")
			boat.in_back_r = Input.get_action_strength("ss_back_r")
		msgs.distance += boat.speed * delta
		_upright_cd = maxf(0.0, _upright_cd - delta)
		if Input.is_action_just_pressed("ss_upright") and _upright_cd <= 0.0:
			upright()
		if Input.is_action_just_pressed("ss_pause"):
			pause()
		elif Input.is_action_just_pressed("ss_album"):
			open_album(State.PLAY)
		# Sicherheitsnetz: aus der Welt gefallen → zurück zum Start
		if boat.global_position.y < -6.0:
			boat.place(start_pos, start_yaw)
			cam.snap_behind()
	elif state == State.SELECT and boat != null:
		_clear_inputs()


func upright() -> void:
	_upright_cd = 1.0
	boat.upright()
	water.emit_ring(boat.global_position.x, boat.global_position.z, 0.06)
	cam.snap_behind()


func _clear_inputs() -> void:
	if boat != null:
		boat.in_steer = 0.0
		boat.in_fwd = 0.0
		boat.in_rev = 0.0
		boat.in_left = 0.0
		boat.in_right = 0.0
		boat.in_back_l = 0.0
		boat.in_back_r = 0.0


func _process(delta: float) -> void:
	if not loaded:
		return
	# Start schließt die Pause wieder (nur im Pause-Menü selbst, nicht im Bild, in dem es geöffnet wurde)
	if state == State.PAUSE and pause_menu.active and not pause_menu.just_opened() \
			and Input.is_action_just_pressed("ss_pause") and not Input.is_action_just_pressed("sh_back"):
		resume()
		return
	if get_tree().paused:
		return
	var t0 := Time.get_ticks_usec()
	var focus := boat.get_global_transform_interpolated().origin if boat != null else start_pos
	world.update(focus, delta)
	var look := Vector2.ZERO
	if state == State.PLAY:
		look = Input.get_vector("ss_cam_left", "ss_cam_right", "ss_cam_up", "ss_cam_down", 0.12)
		if Input.is_action_just_pressed("ss_camera"):
			cam.zoom_far = not cam.zoom_far
	cam.update_view(delta, look)
	var frac := Engine.get_physics_interpolation_fraction()
	water.update_visual(cam, focus, frac)
	SSArt.set_time(water.time + frac / float(Engine.physics_ticks_per_second))
	bottles.update(delta, boat if state == State.PLAY else null)
	sound.update(delta, water, cam.global_position)
	sound.play_events(_test_mode)
	_save_t += delta
	if _save_t > 30.0 and not _test_mode:
		_save_t = 0.0
		msgs.save_file()
	if process_us.size() < 20000:
		process_us.append(Time.get_ticks_usec() - t0)


# --- Flaschenposten ---------------------------------------------------------------------

func _on_bottle(_room_id: int) -> void:
	var msg := msgs.take_next()
	if not _test_mode:
		msgs.save_file()
		StonehubSound.play("ss_bottle", -2.0)
		StonehubSound.play("ss_paper", -6.0)
	state = State.READ
	_clear_inputs()
	get_tree().paused = true
	reader.open(msg, msgs.found.size())
	hud.toast("Flaschenpost gefunden!", SSUi.GOLD, 3.0)


func _close_reader() -> void:
	reader.close()
	get_tree().paused = false
	state = State.PLAY


func open_album(from: int) -> void:
	_album_from = from
	if from == State.SELECT:
		select.close()
	elif from == State.PAUSE:
		pause_menu.close()
	else:
		get_tree().paused = true
		_clear_inputs()
		if not _test_mode:
			StonehubSound.play("ss_menu_accept", -3.0)
	state = State.ALBUM
	album.open()


func _close_album() -> void:
	album.close()
	match _album_from:
		State.SELECT:
			state = State.SELECT
			select.open(boat_index, "%d / %d Flaschenposten" % [msgs.found.size(), SSMessages.count()])
		State.PAUSE:
			state = State.PAUSE
			pause_menu.open(4)
		_:
			get_tree().paused = false
			state = State.PLAY


# --- Pause ----------------------------------------------------------------------------

func pause() -> void:
	state = State.PAUSE
	_clear_inputs()
	get_tree().paused = true
	pause_menu.set_subtitle("%s · %d / %d Flaschenposten" % [boats[boat_index]["name"], msgs.found.size(), SSMessages.count()])
	pause_menu.open(0)
	if not _test_mode:
		StonehubSound.dim_music(true)


func resume() -> void:
	pause_menu.close()
	help.close()
	get_tree().paused = false
	state = State.PLAY
	if not _test_mode:
		StonehubSound.dim_music(false)


func _refl_label() -> String:
	return "Spiegelungen: An" if msgs.reflections else "Spiegelungen: Aus"


func _on_pause_chosen(i: int) -> void:
	match i:
		0:
			resume()
		1:
			resume()
			upright()
		2:
			pause_menu.close()
			get_tree().paused = false
			open_select()
		3:
			pause_menu.close()
			get_tree().paused = false
			_loading = _make_loading("Neue Hallen werden geflutet …")
			_ui.add_child(_loading)
			await get_tree().process_frame
			await get_tree().process_frame
			_new_world(randi())
			boat.place(start_pos, start_yaw)
			cam.snap_behind()
			_loading.queue_free()
			_loading = null
			state = State.PLAY
			hud.toast("Neue Hallen", SSUi.WATER, 2.5)
		4:
			open_album(State.PAUSE)
		5:
			pause_menu.close()
			help.open(boat.kind)
			state = State.HELP
		6:
			msgs.reflections = not msgs.reflections
			water.set_reflections(msgs.reflections)
			pause_menu.set_item(6, _refl_label())
			if not _test_mode:
				msgs.save_file()
		_:
			to_main_menu()


func _close_help() -> void:
	help.close()
	pause_menu.open(5)
	state = State.PAUSE


func to_main_menu() -> void:
	if not _test_mode:
		msgs.save_file()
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
