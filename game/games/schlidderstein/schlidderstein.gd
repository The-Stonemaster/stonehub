extends Node3D
## Schlidderstein – Low-Poly-Drift-Simulator: acht Hecktriebler, vier Driftstrecken und die freie Schlidderinsel.
## Wer durchgehend driftet, sammelt eine Serie; länger als 4 s ohne Drift beendet sie.
## Beschreibung: spezifikation/schlidderstein.md.
##
## Ablauf: Titelbild (der Drift-Bot dreht seine Runden auf dem Kieselring) → Freie Fahrt, Driftstrecken, Garage,
## Rekorde, Steuerung. Pause (Start): Zurücksetzen, Garage, Karte, Strecke wechseln, Schaltung, Vibration …
## Aufbau: sl_car.gd Fahrphysik · sl_cars.gd Fahrzeugdaten · sl_world.gd / sl_path.gd / sl_build.gd Gelände,
##         Wege, Hindernisse · sl_tracks.gd Strecken · sl_island.gd Insel und Aufgabendaten · sl_score.gd Wertung ·
##         sl_tasks.gd Aufgaben · sl_bot.gd Drift-Bot · sl_*_view.gd / sl_props.gd / sl_art.gd / sl_fx.gd Grafik ·
##         sl_camera.gd Kamera · sl_hud.gd Anzeige · sl_menu.gd / sl_garage.gd / sl_map.gd … Menüs ·
##         sl_save.gd Fortschritt · sl_audio.gd Ton
## Physik, Wertung und Aufgaben im festen Takt (90 Hz, _physics_process), Darstellung je Bild (weich dazwischen).

const MAIN_MENU := "res://main.tscn"
const MUSIC_TITLE := "music_schlidderstein_titel"
const MUSIC_GARAGE := "music_schlidderstein_garage"
const MUSIC_ISLAND := ["music_schlidderstein_insel_1", "music_schlidderstein_insel_2"]
const MUSIC_SWAP := 170.0        ## nach so vielen Sekunden wechselt das Stück der Freien Fahrt
const TITLE_ENTRIES := [
	{"text": "Freie Fahrt", "info": "Die Schlidderinsel: Driftzonen, Torläufe, Serienziele und 50 versteckte Schliddersteine."},
	{"text": "Driftstrecken", "info": "Vier Strecken ohne Zeitlimit. Bestwerte bleiben gespeichert."},
	{"text": "Garage", "info": "Auto, Lackierung und Abstimmung."},
	{"text": "Rekorde", "info": "Beste Serien, Medaillen und Punktekonto."},
	{"text": "Steuerung", "info": "Tasten und Fahrtechnik."},
	{"text": "Zurück zum Hauptmenü", "info": ""},
]

enum State { LOADING, TITLE, TRACKS, GARAGE, RECORDS, HELP, DRIVE, PAUSE, MAP }

var state := State.LOADING
var save: SLSave
var world_id := ""               ## gebaute Welt: Strecke oder „insel“
var world: SLWorld
var view: SLWorldView
var car: SLCar
var car_view: SLCarView
var cam: SLCamera
var fx: SLFx
var score := SLScore.new()
var tasks: SLTasks               ## nur auf der Insel
var task_view: SLTaskView
var bot: SLBot                   ## nur im Titelbild
var audio: SLAudio
var hud: SLHud

var ui: Control
var loading: Control
var title_root: Control
var title_menu: SLMenu
var pause_menu: SLMenu
var track_select: SLTrackSelect
var garage: SLGarage
var records: SLRecords
var help: SLHelp
var map: SLMap
var back_to := State.TITLE        ## wohin Garage/Steuerung/Streckenwahl zurückkehren

var auto_step := true             ## Tests rufen step() selbst auf
var player_input := true          ## Tests setzen das auf false und steuern den Wagen selbst
var quiet := false                ## Tests: ohne Musik
var _task_id := -1
var _build := {}
var _t := 0.0
var _y_t := -1.0
var _water_t := 0.0
var _roof_t := 0.0
var _rumble_t := 0.0
var _swap_t := 0.0
var _swap_i := 0
var _tip_t := 0.0
var _entered := -1
var _area := ""
var _garage_sig := ""


func _ready() -> void:
	OS.low_processor_usage_mode = false  # im Spiel wird jedes Bild gezeichnet (V-Sync begrenzt)
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_viewport().msaa_3d = Viewport.MSAA_2X
	StonehubInput.ensure_menu_actions()
	setup_input()
	save = SLSave.load_progress()
	cam = SLCamera.new()
	add_child(cam)
	cam.mode = int(save.einstellungen["kamera"])
	audio = SLAudio.new()
	add_child(audio)
	audio.setup()
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	_build_ui()
	_music(MUSIC_TITLE)
	await _load_world("kieselring", "Driftpark wird aufgebaut …")
	_show_title()


static func setup_input() -> void:
	var I := StonehubInput
	I.add("sl_left", [I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.08)
	I.add("sl_right", [I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.08)
	I.add("sl_gas", [I.key(KEY_W), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.04)
	I.add("sl_brake", [I.key(KEY_S), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.04)
	I.add("sl_hand", [I.key(KEY_SPACE), I.joy_button(JOY_BUTTON_X)])
	I.add("sl_clutch", [I.key(KEY_SHIFT), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("sl_up", [I.key(KEY_E), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("sl_down", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_A)])
	I.add("sl_look_left", [I.key(KEY_LEFT), I.joy_axis(JOY_AXIS_RIGHT_X, -1.0)], 0.15)
	I.add("sl_look_right", [I.key(KEY_RIGHT), I.joy_axis(JOY_AXIS_RIGHT_X, 1.0)], 0.15)
	I.add("sl_look_up", [I.key(KEY_UP), I.joy_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.15)
	I.add("sl_look_down", [I.key(KEY_DOWN), I.joy_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.15)
	I.add("sl_cam", [I.key(KEY_C), I.joy_button(JOY_BUTTON_Y)])
	I.add("sl_map", [I.key(KEY_M), I.joy_button(JOY_BUTTON_BACK)])
	I.add("sl_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and save != null:
		save.save()


func _music(track: String) -> void:
	if not quiet:
		StonehubSound.music(track, 0.8)


# --- Oberfläche --------------------------------------------------------------------------------------------

func _build_ui() -> void:
	hud = SLHud.new()
	ui.add_child(hud)
	hud.setup(save)
	hud.visible = false
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.visible = false
	ui.add_child(title_root)
	title_root.add_child(_logo(Vector2(70, 66), 9.0))
	SLUi.place(title_root, SLUi.label("Drift-Simulator · 8 Autos · 4 Strecken · 1 Insel", 21, SLUi.TEXT, 6), Vector2(76, 172))
	title_menu = SLMenu.new()
	ui.add_child(title_menu)
	title_menu.setup("Schlidderstein", "", TITLE_ENTRIES, "Hauptmenü", "links", 520.0)
	title_menu.chosen.connect(_on_title)
	title_menu.back.connect(to_main_menu)
	pause_menu = SLMenu.new()
	ui.add_child(pause_menu)
	pause_menu.chosen.connect(func(i: int) -> void: _on_pause(pause_menu.entry_id(i)))
	pause_menu.adjusted.connect(_on_adjust)
	pause_menu.back.connect(_resume)
	track_select = SLTrackSelect.new()
	ui.add_child(track_select)
	track_select.setup(save)
	track_select.chosen.connect(_on_track)
	track_select.back.connect(_leave_sub)
	garage = SLGarage.new()
	ui.add_child(garage)
	garage.setup(save)
	garage.closed.connect(func(_id: String) -> void: _leave_garage())
	records = SLRecords.new()
	ui.add_child(records)
	records.setup(save)
	records.back.connect(_leave_sub)
	help = SLHelp.new()
	ui.add_child(help)
	help.setup()
	help.back.connect(_leave_sub)
	map = SLMap.new()
	ui.add_child(map)
	map.setup(save)
	map.back.connect(_leave_sub)
	map.travel.connect(_on_travel)
	loading = _make_loading()
	ui.add_child(loading)


func _make_loading() -> Control:
	var root := _LoadBack.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_logo(Vector2(640 - PixelFont.text_width("SCHLIDDERSTEIN") * 5.0, 290), 10.0))
	var s := SLUi.label("", 22, SLUi.DIM)
	s.name = "Text"
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SLUi.place(root, s, Vector2(0, 430), Vector2(1280, 40))
	return root


class _LoadBack extends Control:
	func _draw() -> void:
		StonehubStyle.draw_background(self, size)


## Schriftzug: schräge Pixelschrift, durch die sich eine Reifenspur zieht.
func _logo(at: Vector2, px: float) -> Node2D:
	var n := Node2D.new()
	n.position = at
	const NAME := "SCHLIDDERSTEIN"
	for e: Array in [[Vector2(px * 0.7, px * 0.7), Color(0.3, 0.1, 0.02), 1.0], [Vector2.ZERO, SLUi.ACCENT, 1.0], [Vector2.ZERO, Color(1.0, 0.86, 0.6, 0.9), 0.42]]:
		var t := SLUi.pixel(NAME, px, e[1])
		t.position = e[0]
		t.skew = -0.24
		t.shadow = false
		t.scale = Vector2(1.0, e[2])
		n.add_child(t)
	var tr := _Trail.new()
	tr.w = PixelFont.text_width(NAME) * px
	tr.px = px
	n.add_child(tr)
	return n


class _Trail extends Node2D:
	var w := 100.0
	var px := 8.0

	func _draw() -> void:
		for k in 2:
			for i in 90:
				var u := i / 90.0
				var a := _at(u, k)
				var b := _at(u + 0.007, k)
				draw_line(a, b, Color(0.03, 0.03, 0.035, 0.9 * clampf(u * 5.0, 0.0, 1.0) * clampf((1.0 - u) * 8.0, 0.0, 1.0)), px * 0.62)

	func _at(u: float, k: int) -> Vector2:
		return Vector2(-px * 3.0 + u * (w + px * 7.0), px * (4.4 + 2.9 * sin(u * 5.2 + 0.5)) + k * px * 1.5)


# --- Welt laden --------------------------------------------------------------------------------------------

## Baut eine Welt im Hintergrund und hängt sie ein. Der Ladebildschirm bleibt solange stehen.
func _load_world(id: String, text: String) -> void:
	state = State.LOADING
	audio.stop()
	hud.visible = false
	if world_id == id:
		return
	(loading.get_node("Text") as Label).text = text
	loading.visible = true
	ui.move_child(loading, ui.get_child_count() - 1)
	_drop_world()
	await get_tree().process_frame
	_build = {}
	var out := _build
	_task_id = WorkerThreadPool.add_task(func() -> void: _build_world(id, out), false, "Schlidderstein Welt")
	while not WorkerThreadPool.is_task_completed(_task_id):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(_task_id)
	_task_id = -1
	world = out["world"]
	view = out["view"]
	add_child(view)
	view.begin_attach()
	while view.attach_some(24.0) > 0:
		await get_tree().process_frame
	fx = SLFx.new()
	add_child(fx)
	fx.setup(view.mood)
	if id == "insel":
		tasks = SLTasks.new()
		tasks.setup(world, save)
		task_view = SLTaskView.new()
		add_child(task_view)
		task_view.setup(tasks, save)
		map.tasks = tasks
		map.world = world
		map.texture = ImageTexture.create_from_image(out["karte"])
		map.marked = {}
	world_id = id
	loading.visible = false


static func _build_world(id: String, out: Dictionary) -> void:
	var w := SLIsland.build() if id == "insel" else SLTracks.build(id)
	var v := SLWorldView.new()
	v.prepare(w)
	if id == "insel":
		out["karte"] = SLMap.render(w)
	out["view"] = v
	out["world"] = w


func _drop_world() -> void:
	for n: Node in [view, fx, task_view, car_view]:
		if n != null:
			n.queue_free()
	view = null
	fx = null
	task_view = null
	car_view = null
	car = null
	world = null
	tasks = null
	bot = null
	world_id = ""


## Stellt das gewählte Auto in die Welt.
func _make_car(id: String) -> void:
	if car_view != null:
		car_view.queue_free()
	car = SLCar.new()
	car.world = world
	var d := save.car_data(id)
	car.setup(id, d["tune"])
	car.automatic = bool(save.einstellungen["automatik"])
	car_view = SLCarView.new()
	add_child(car_view)
	car_view.setup(car, int(d["lack"]), world.night)
	audio.attach(car)
	_garage_sig = _signature(id)


func _signature(id: String) -> String:
	return "%s %s" % [id, JSON.stringify(save.car_data(id))]


func _place(p: Vector3, yaw: float) -> void:
	car.place(p, yaw)
	car.prev_pos = car.pos
	car.prev_basis = car.basis
	fx.cut()
	car_view.update_view(0.0, 1.0)
	cam.snap(car)
	_water_t = 0.0
	_roof_t = 0.0


# --- Titelbild --------------------------------------------------------------------------------------------

func _show_title() -> void:
	if world_id != "kieselring":
		await _load_world("kieselring", "Driftpark wird aufgebaut …")
	state = State.TITLE
	get_tree().paused = false
	score = SLScore.new()
	_make_car(save.auto)
	bot = SLBot.new(car)
	bot.circle(Vector3(-178, 0, 4), 17.0, 1.0)
	fx.cut()
	audio.stop()
	hud.visible = false
	title_root.visible = true
	title_menu.open(title_menu.index)
	_music(MUSIC_TITLE)


func _hide_title() -> void:
	title_root.visible = false
	title_menu.close()


func _on_title(i: int) -> void:
	match i:
		0:
			_hide_title()
			start_island()
		1:
			_hide_title()
			back_to = State.TITLE
			state = State.TRACKS
			track_select.open()
		2:
			_hide_title()
			_open_garage(State.TITLE)
		3:
			_hide_title()
			back_to = State.TITLE
			state = State.RECORDS
			records.open()
		4:
			_hide_title()
			back_to = State.TITLE
			state = State.HELP
			help.open()
		5:
			to_main_menu()


## B in Streckenwahl, Rekorden, Steuerung, Karte.
func _leave_sub() -> void:
	track_select.close()
	records.close()
	help.close()
	map.close()
	match back_to:
		State.TITLE:
			_show_title_again()
		State.PAUSE:
			_open_pause()
		_:
			_resume()


func _show_title_again() -> void:
	state = State.TITLE
	title_root.visible = true
	title_menu.open(title_menu.index)


func _open_garage(from: State) -> void:
	back_to = from
	state = State.GARAGE
	if fx != null:
		fx.visible = false
	hud.visible = false
	garage.open()
	_music(MUSIC_GARAGE)


func _leave_garage() -> void:
	garage.close()
	fx.visible = true
	save.save()
	if back_to == State.TITLE:
		_show_title()
		return
	if _signature(save.auto) != _garage_sig:
		# neues Auto oder neue Abstimmung: an derselben Stelle weiterfahren
		var p := car.pos - Vector3(0, float(car.d["h"]), 0)
		var yaw := car.basis.get_euler().y
		_drop_series("Garage")
		_make_car(save.auto)
		hud.attach(car, score, tasks)
		_place(p, yaw)
	hud.visible = true
	_drive_music()
	_resume()


# --- Fahren ------------------------------------------------------------------------------------------------

func start_island() -> void:
	await _load_world("insel", "Schlidderinsel wird aufgebaut …")
	var g: Dictionary = SLIsland.GARAGES[0]
	for e: Dictionary in SLIsland.GARAGES:
		if e["id"] == save.letzte_garage:
			g = e
	_begin(SLIsland.garage_pos(world, g["id"]), float(g["yaw"]))


func start_track(id: String) -> void:
	await _load_world(id, "%s wird aufgebaut …" % SLTracks.INFO[id]["name"])
	_begin(world.spawn, world.spawn_yaw)


func _on_track(id: String) -> void:
	track_select.close()
	start_track(id)


func _begin(p: Vector3, yaw: float) -> void:
	bot = null
	score = SLScore.new()
	_make_car(save.auto)
	_place(p, yaw)
	hud.attach(car, score, tasks)
	hud.visible = true
	hud.compass = NAN
	_area = ""
	_tip_t = 0.0
	_swap_t = 0.0
	_drive_music()
	_enter_drive()
	if car.automatic:
		hud.hint("Schaltautomatik an. R2 gibt Gas, X zieht die Handbremse.", 6.0)


func _drive_music() -> void:
	_music(MUSIC_ISLAND[_swap_i] if world_id == "insel" else str(SLTracks.INFO[world_id]["music"]))


func _enter_drive() -> void:
	state = State.DRIVE
	_entered = Engine.get_process_frames()
	_y_t = -1.0
	audio.start()
	StonehubSound.dim_music(false)


func _resume() -> void:
	pause_menu.close()
	map.close()
	_enter_drive()


func _open_pause(entry := "") -> void:
	state = State.PAUSE
	audio.stop()
	_stop_rumble()
	StonehubSound.dim_music(true)
	var list := [{"id": "weiter", "text": "Weiter"},
		{"id": "reset", "text": "Zurücksetzen", "info": "Zurück auf die Fahrbahn. Eine laufende Serie geht verloren."},
		{"id": "garage", "text": "Garage", "info": "Auto, Lackierung und Abstimmung wechseln."}]
	if world_id == "insel":
		list.append({"id": "karte", "text": "Karte", "info": "Aufgaben, Garagen und Schnellreise."})
	else:
		list.append({"id": "strecke", "text": "Strecke wechseln", "info": ""})
	list.append_array([
		{"id": "schaltung", "text": "Schaltung", "value": "Automatik" if save.einstellungen["automatik"] else "Manuell", "info": "Automatik kuppelt und schaltet selbst. Alles andere bleibt gleich."},
		{"id": "vibration", "text": "Vibration", "value": "An" if save.einstellungen["vibration"] else "Aus", "info": "Hinterräder, Begrenzer und Aufprall spüren."},
		{"id": "steuerung", "text": "Steuerung", "info": "Tasten und Fahrtechnik."},
		{"id": "titel", "text": "Zurück zum Titelbild", "info": "Eine laufende Serie geht verloren."},
		{"id": "haupt", "text": "Zurück zum Hauptmenü", "info": "Eine laufende Serie geht verloren."}])
	var sub := "Freie Fahrt" if world_id == "insel" else str(SLTracks.INFO[world_id]["name"])
	pause_menu.setup("Pause", "%s · %s" % [sub, car.d["name"]], list, "Weiter")
	var at := 0
	for i in list.size():
		if list[i]["id"] == entry:
			at = i
	pause_menu.open(at)
	save.save()


func _on_pause(id: String) -> void:
	match id:
		"weiter":
			_resume()
		"reset":
			reset_car("Zurückgesetzt")
			_resume()
		"garage":
			pause_menu.close()
			_open_garage(State.DRIVE)
		"karte":
			pause_menu.close()
			_open_map(State.PAUSE)
		"strecke":
			pause_menu.close()
			_drop_series("Strecke gewechselt")
			back_to = State.PAUSE
			state = State.TRACKS
			track_select.open(world_id)
		"steuerung":
			pause_menu.close()
			back_to = State.PAUSE
			state = State.HELP
			help.open()
		"titel":
			pause_menu.close()
			_drop_series("Beendet")
			hud.visible = false
			_show_title()
		"haupt":
			to_main_menu()


func _on_adjust(i: int, _dir: int) -> void:
	var id := pause_menu.entry_id(i)
	if id == "schaltung":
		var on := not bool(save.einstellungen["automatik"])
		save.einstellungen["automatik"] = on
		car.automatic = on
		pause_menu.set_value(i, "Automatik" if on else "Manuell")
	elif id == "vibration":
		var on := not bool(save.einstellungen["vibration"])
		save.einstellungen["vibration"] = on
		pause_menu.set_value(i, "An" if on else "Aus")
		if on:
			Input.start_joy_vibration(0, 0.4, 0.4, 0.2)


func _open_map(from: State) -> void:
	back_to = from
	state = State.MAP
	audio.stop()
	_stop_rumble()
	StonehubSound.dim_music(true)
	map.open(car.pos, car.basis.get_euler().y)


func _on_travel(id: String) -> void:
	map.close()
	_drop_series("Schnellreise")
	for g: Dictionary in SLIsland.GARAGES:
		if g["id"] == id:
			_place(SLIsland.garage_pos(world, id), float(g["yaw"]))
	save.letzte_garage = id
	_resume()


func _drop_series(why: String) -> void:
	score.lose(why)
	if tasks != null:
		tasks.cancel(why)
		tasks.take_events()
	score.take_events()


## Zurück auf die nächste Fahrbahn, Blick in Fahrtrichtung.
func reset_car(why: String) -> void:
	score.lose(why)
	if tasks != null:
		tasks.cancel(why)
	var best := INF
	var at := world.spawn
	var yaw := world.spawn_yaw
	var f := car.forward()
	for p in world.paths:
		var i := p.nearest(car.pos, -1, 0)
		# nicht in ein Hindernis auf der Straßenachse (Brunnen im Kreisverkehr) stellen
		for k in 12:
			if world.is_free(p.P[i], 1.4):
				break
			i = p._i(i + 2)
		var d := p.P[i].distance_squared_to(car.pos)
		if d < best:
			best = d
			at = p.P[i]
			yaw = p.yaw(i)
			# Strecken haben eine feste Richtung, auf der Insel zählt die Blickrichtung
			if not world.needs_track and p.dir(i).dot(f) < 0.0:
				yaw += PI
	_place(at, yaw)


func _retry_task() -> void:
	var t := tasks.current
	var pose := tasks.start_pose()
	score.lose("Neuer Versuch")
	score.take_events()
	_place(pose[0], pose[1])
	tasks.start(t, score)
	tasks.take_events()
	hud.big("NEUER VERSUCH", str(t["name"]), SLUi.SMOKE, 1.0)


# --- Takt --------------------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if auto_step:
		step()


## Ein Takt (1/90 s): Eingaben, Physik, Wertung, Aufgaben.
func step() -> void:
	if car == null:
		return
	if bot != null:
		if state != State.LOADING and state != State.GARAGE:
			bot.drive()
			car.step()
		return
	if state != State.DRIVE:
		return
	if player_input:
		car.in_steer = Input.get_axis("sl_left", "sl_right")
		car.in_gas = Input.get_action_strength("sl_gas")
		car.in_brake = Input.get_action_strength("sl_brake")
		car.in_hand = 1.0 if Input.is_action_pressed("sl_hand") else 0.0
		car.in_clutch = Input.is_action_pressed("sl_clutch")
	car.step()
	save.gefahren_s += SLCar.TICK
	for e: Dictionary in car.take_events():
		_car_event(e)
	# Wertung
	var on := 0
	var off := 0
	for i in 4:
		if car.grounded[i]:
			on += 1
			if not SLWorld.is_paved(car.surf[i]):
				off += 1
	var back := car.vel.dot(car.forward()) < -1.0 and absf(car.beta) > deg_to_rad(SLScore.MAX_ANGLE)
	score.step(SLCar.TICK, rad_to_deg(car.beta), car.kmh(), on, car.air_time, back, world.needs_track and on > 0 and off == on)
	var ev := score.take_events()
	for e: Dictionary in ev:
		_score_event(e)
	if tasks != null:
		tasks.step(SLCar.TICK, car, score, ev)
		for e: Dictionary in tasks.take_events():
			_task_event(e)
	_rescue()


## Bergung aus dem Wasser, vom Dach und unterhalb der Welt.
func _rescue() -> void:
	var wet := car.pos.y < world.sea + 0.1
	_water_t = _water_t + SLCar.TICK if wet else 0.0
	if _water_t > 0.7 or car.pos.y < -60.0:
		StonehubSound.play("sl_wasser", -2.0)
		hud.big("BERGUNG", "", SLUi.BLUE, 1.2)
		reset_car("Wasser")
		return
	_roof_t = _roof_t + SLCar.TICK if car.upside_down() and car.speed < 4.0 else 0.0
	if _roof_t > 1.5:
		reset_car("Überschlag")


func _car_event(e: Dictionary) -> void:
	audio.event(e)
	match str(e["type"]):
		"aufprall":
			var dv: float = e["dv"]
			score.hit(dv)
			cam.bump(dv)
			fx.impact(e["pos"], e["n"], dv, str(e["art"]))
			_rumble(clampf(dv * 0.12, 0.2, 1.0), clampf(dv * 0.16, 0.2, 1.0), 0.18)
		"schleifen":
			if car.speed > 4.0 and randf() < 0.4:
				fx.impact(e["pos"], e["n"], 0.0, str(e["art"]))
		"begrenzer":
			_rumble(0.3, 0.0, 0.06)


func _score_event(e: Dictionary) -> void:
	match str(e["type"]):
		"drift":
			hud.big("DRIFT!", "", SLUi.SMOKE, 0.7)
			StonehubSound.play("sl_drift", -7.0)
		"wechsel":
			hud.big("RICHTUNGSWECHSEL", "+0,5", SLUi.ACCENT, 0.9)
			StonehubSound.play("sl_wechsel", -4.0, 1.0 + minf(score.mult, 10.0) * 0.03)
		"stufe":
			StonehubSound.play("sl_stufe", -4.0, 0.9 + float(e["mult"]) * 0.05)
		"kontakt":
			hud.big("KONTAKT", "Multiplikator halbiert", SLUi.RED, 0.9)
		"gut":
			var pts: float = e["punkte"]
			hud.big("GUTGESCHRIEBEN", "+" + SLUi.fmt_num(pts), SLUi.GOLD, 1.8)
			StonehubSound.play("sl_gut", -3.0)
			var better := save.submit_series(pts, float(e["drift"]), world_id, car.id)
			if better.has("strecke:" + world_id):
				hud.note("Neue beste Serie: %s" % SLUi.fmt_num(pts), SLUi.ACCENT)
			_news()
			save.save()
		"verloren":
			hud.big("SERIE VERLOREN", str(e["grund"]), SLUi.RED, 1.6)
			StonehubSound.play("sl_verloren", -4.0)


func _news() -> void:
	for t in save.news():
		hud.note(t, SLUi.GREEN)
		StonehubSound.play("sl_neu", -4.0)


func _task_event(e: Dictionary) -> void:
	match str(e["type"]):
		"start":
			var t: Dictionary = e["task"]
			if map.marked == t:
				map.marked = {}
			hud.big(str(t["name"]).to_upper(), {"zone": "DRIFTZONE", "tor": "TORLAUF", "serie": "SERIENZIEL"}[tasks.kind], SLUi.ACCENT, 1.5)
			hud.hint("Y eine Sekunde halten: neu versuchen", 4.0)
			StonehubSound.play("sl_start", -4.0)
		"tor":
			StonehubSound.play("sl_tor" if e["ok"] else "sl_tor_fehl", -4.0, 1.0 + 0.03 * int(e["nr"]))
			if not e["ok"]:
				hud.big("OHNE DRIFT" if not e["heck"] else "ZU WENIG HECK", "Tor zählt nicht", SLUi.RED, 0.8)
		"ziel":
			var lv: int = e["stufe"]
			var pts: float = e["punkte"]
			var txt := SLUi.fmt_num(pts) if tasks.kind_of(e["task"]["id"]) != "tor" else "%d Tore" % int(pts)
			if SLTasks.kind_of(e["task"]["id"]) == "serie":
				txt = str(e["task"]["name"])
			hud.big("KEINE MEDAILLE" if lv == 0 else SLUi.medal_name(lv).to_upper(), txt, SLUi.medal_color(lv) if lv > 0 else SLUi.DIM, 2.4)
			StonehubSound.play("sl_medaille_%d" % lv if lv > 0 else "sl_abbruch", -3.0)
			task_view.refresh()
			_news()
			save.save()
		"abbruch":
			hud.note("%s abgebrochen: %s" % [e["task"]["name"], e["grund"]], SLUi.RED)
			StonehubSound.play("sl_abbruch", -7.0)
		"stein":
			hud.note("Schlidderstein %d von 50" % int(e["zahl"]), SLUi.GREEN)
			StonehubSound.play("sl_stein", -3.0)
			task_view.take_stone(str(e["id"]))
			_news()
			save.save()
		"garage":
			hud.note("%s entdeckt" % e["name"], SLUi.BLUE)
			StonehubSound.play("sl_neu", -4.0)
			save.save()


# --- Bild --------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if state == State.DRIVE and Engine.get_process_frames() > _entered:
		_drive_keys(delta)
	elif state == State.PAUSE and pause_menu.active and not pause_menu.just_opened() and Input.is_action_just_pressed("sl_pause") and not Input.is_action_just_pressed("sh_back"):
		_resume()
	if car == null or state == State.LOADING or state == State.GARAGE:
		return
	var moving := state == State.DRIVE or bot != null
	var dt := delta if moving else 0.0
	_t += dt
	car_view.update_view(dt, Engine.get_physics_interpolation_fraction() if moving and auto_step else 1.0)
	fx.update(dt, car)
	if bot != null:
		_title_camera()
	elif state == State.DRIVE:
		cam.look = Input.get_vector("sl_look_left", "sl_look_right", "sl_look_up", "sl_look_down") if player_input else Vector2.ZERO
		cam.update(delta, car, car_view.pose)
		if audio.update(delta):
			car_view.backfire()
		_update_hud(delta)
		_vibrate(delta)
	view.update_view(_t, cam.global_position)
	if task_view != null:
		task_view.update(dt, cam.global_position)


func _title_camera() -> void:
	var a := _t * 0.06 + 0.9
	var c := bot.center
	c.y = world.terrain_h(c.x, c.z)
	var p := c + Vector3(cos(a) * 31.0, 5.4, sin(a) * 31.0)
	p.y = maxf(p.y, world.terrain_h(p.x, p.z) + 2.0)
	# Wagen rechts im Bild, links steht das Menü
	var look := c.lerp(car_view.pose.origin, 0.55) + Vector3(0, 0.6, 0)
	var side := (look - p).cross(Vector3.UP).normalized()
	cam.fov = 50.0
	cam.look_at_from_position(p, look - side * 6.0, Vector3.UP)


func _drive_keys(delta: float) -> void:
	if not player_input:
		return
	if Input.is_action_just_pressed("sl_pause"):
		_open_pause()
		return
	if Input.is_action_just_pressed("sl_map") and tasks != null:
		_open_map(State.DRIVE)
		return
	if not car.automatic:
		if Input.is_action_just_pressed("sl_up"):
			car.shift_up()
		if Input.is_action_just_pressed("sl_down"):
			car.shift_down()
	if Input.is_action_just_pressed("sl_cam"):
		_y_t = 0.0
	if _y_t >= 0.0:
		if Input.is_action_pressed("sl_cam"):
			_y_t += delta
			if _y_t >= 1.0 and tasks != null and not tasks.current.is_empty():
				_y_t = -1.0
				_retry_task()
		else:
			if _y_t < 0.5:
				cam.mode = (cam.mode + 1) % SLCamera.NAMES.size()
				save.einstellungen["kamera"] = cam.mode
				cam.snap(car)
				hud.hint("Kamera: %s" % SLCamera.NAMES[cam.mode], 1.4)
			_y_t = -1.0
	hud.hold = clampf(_y_t, 0.0, 1.0)


func _update_hud(delta: float) -> void:
	if tasks != null:
		var a := SLIsland.area_name(car.pos)
		if a != _area:
			_area = a
			hud.place_name = a
		if not map.marked.is_empty() and tasks.current.is_empty():
			var q: Vector3 = map.marked["p"]
			var v := q - car.pos
			var yaw := cam.global_basis.get_euler().y
			hud.compass = wrapf(yaw - atan2(-v.x, -v.z), -PI, PI)
			hud.compass_text = "%s\n%d m" % [map.marked["name"], int(Vector2(v.x, v.z).length())]
		else:
			hud.compass = NAN
		if tasks.garage_here != "":
			save.letzte_garage = tasks.garage_here
			if car.speed < 1.5:
				hud.hint("Pause öffnen, um in die Garage zu fahren", 0.6)
		_swap_t += delta
		if _swap_t > MUSIC_SWAP:
			_swap_t = 0.0
			_swap_i = 1 - _swap_i
			_drive_music()
	else:
		hud.place_name = str(SLTracks.INFO[world_id]["name"])
	# Anfahrhilfe in Worten, solange der Wagen ausgekuppelt herumsteht
	if car.speed < 1.0 and not car.automatic:
		_tip_t += delta
		if _tip_t > 1.2:
			if car.stalled:
				hud.hint("Abgewürgt: L1 (Kupplung) halten, bis der Motor läuft", 0.6)
			elif car.gear == 0:
				hud.hint("L1 (Kupplung) halten, R1 für den ersten Gang, Gas geben, L1 loslassen", 0.6)
	else:
		_tip_t = 0.0
	hud.update(delta)


# --- Vibration --------------------------------------------------------------------------------------------

func _rumble(weak: float, strong: float, time: float) -> void:
	if save.einstellungen["vibration"] and player_input:
		_rumble_t = time
		Input.start_joy_vibration(0, weak, strong, time)


func _vibrate(delta: float) -> void:
	_rumble_t -= delta
	if _rumble_t > 0.0 or not save.einstellungen["vibration"] or not player_input:
		return
	var s := clampf((car.rear_slip() - 2.5) / 12.0, 0.0, 1.0)
	if s > 0.02:
		_rumble_t = 0.08
		Input.start_joy_vibration(0, 0.08 + s * 0.3, s * 0.22, 0.12)


func _stop_rumble() -> void:
	Input.stop_joy_vibration(0)


# --- Ende --------------------------------------------------------------------------------------------------

func to_main_menu() -> void:
	save.save()
	_stop_rumble()
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_tree().change_scene_to_file(MAIN_MENU)


func _exit_tree() -> void:
	if _task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_task_id = -1
		if _build.has("view"):
			(_build["view"] as Node).free()
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
