extends Node
## Mondwerk – Automatisierung am Mond-Südpol: Regolith, Ilmenit und Wassereis fördern, Förderbänder
## und Strom legen, Elektrolyse und Wasserstoff-Reduktion aufbauen und Treibstoff für die
## Rückkehrrakete herstellen. Danach Endlosbetrieb.
##
## Ablauf: Titelbild (Weiterspielen, Neues Spiel, Laden, Steuerung, Hauptmenü) → Spielstand wählen →
##         Spiel. Pause mit Start: Weiter, Missionen, Steuerung, Titelbild, Hauptmenü.
## Aufbau: mw_world.gd Simulation · mw_defs.gd Daten · mw_gen.gd Karte · mw_save.gd Spielstände ·
##         mw_art.gd Grafik · mw_render.gd / mw_overlay.gd Darstellung · mw_hud.gd Anzeige ·
##         mw_info.gd Info-Fenster · mw_missions.gd Missionen · mw_help.gd Steuerung ·
##         mw_menu.gd / mw_ui.gd Menüs
## Simulation im festen Takt (90 Hz, _physics_process – genau ein Takt je Physiktakt), Drohne, Kamera
## und Anzeige je Bild.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_mondwerk"
const T := 16.0
const ZOOMS: Array[float] = [2.0, 3.0, 4.0]
const DRONE_SPEED := 9.0            ## Felder je Sekunde
const DRONE_BOOST := 2.2
const AUTOSAVE := 60.0
const NUDGE_DELAY := 0.28
const NUDGE_RATE := 0.07
const INPUT_BLOCK := 0.2

enum State { TITLE, SLOTS, HELP, PLAY, PAUSE, MISSIONS, CONFIRM }

var state := State.TITLE
var world: MWWorld
var slot := 0
var meta := {}
var auto_step := true                ## Tests rufen den Takt selbst auf

var render: MWRender
var cam: Camera2D
var hud: MWHud
var info: MWInfo
var missions: MWMissions
var help: MWHelp
var ui: CanvasLayer
var title_root: Control
var title_menu: MWMenu
var title_info: Label
var title_info_panel: Panel
var slots_menu: MWMenu
var slots_mode := ""                 ## "neu" oder "laden"
var pause_menu: MWMenu
var confirm_menu: MWMenu
var confirm_action := ""
var confirm_slot := 0
var help_from := State.TITLE

# Spielzustand
var drone := Vector2.ZERO            ## Weltpixel
var cursor := Vector2i.ZERO
var bar: Array[String] = []
var sel := -1
var rot := 0
var zoom_i := 1
var dragging := false
var drag_last := Vector2i(-9999, -9999)
var drag_belt: MWBuilding = null
var demolishing := false
var demolish_last := Vector2i(-9999, -9999)
var autosave_t := 0.0
var input_block := 0.0
var shake := 0.0
var _nudge_dir := Vector2i.ZERO
var _nudge_t := 0.0
var _nudge_next := 0.0
var _zoom_held := 0
var _err_t := 0.0
var _build_snd_t := 0.0
var _pause_frame := -1
var _title_t := 0.0
var _cam_target := Vector2.ZERO


func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_viewport().snap_2d_transforms_to_pixel = false
	StonehubInput.ensure_menu_actions()
	_setup_input()
	MWArt.ensure()
	render = MWRender.new()
	add_child(render)
	cam = Camera2D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	hud = MWHud.new()
	ui.add_child(hud)
	info = MWInfo.new()
	ui.add_child(info)
	missions = MWMissions.new()
	ui.add_child(missions)
	help = MWHelp.new()
	help.setup()
	ui.add_child(help)
	_build_title()
	_build_menus()
	_show_title()
	StonehubSound.music(MUSIC)


func _exit_tree() -> void:
	get_viewport().snap_2d_transforms_to_pixel = ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel", true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()


func _setup_input() -> void:
	var I := StonehubInput
	I.add("mw_left", [I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.18)
	I.add("mw_right", [I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.18)
	I.add("mw_up", [I.key(KEY_W), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.18)
	I.add("mw_down", [I.key(KEY_S), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.18)
	I.add("mw_nudge_left", [I.key(KEY_LEFT), I.joy_button(JOY_BUTTON_DPAD_LEFT)])
	I.add("mw_nudge_right", [I.key(KEY_RIGHT), I.joy_button(JOY_BUTTON_DPAD_RIGHT)])
	I.add("mw_nudge_up", [I.key(KEY_UP), I.joy_button(JOY_BUTTON_DPAD_UP)])
	I.add("mw_nudge_down", [I.key(KEY_DOWN), I.joy_button(JOY_BUTTON_DPAD_DOWN)])
	I.add("mw_build", [I.key(KEY_SPACE), I.key(KEY_ENTER), I.key(KEY_KP_ENTER), I.joy_button(JOY_BUTTON_A)])
	I.add("mw_demolish", [I.key(KEY_X), I.key(KEY_DELETE), I.joy_button(JOY_BUTTON_X)])
	I.add("mw_rotate", [I.key(KEY_R), I.joy_button(JOY_BUTTON_Y)])
	I.add("mw_clear", [I.key(KEY_BACKSPACE), I.joy_button(JOY_BUTTON_B)])
	I.add("mw_prev", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("mw_next", [I.key(KEY_E), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("mw_pipette", [I.key(KEY_F), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.5)
	I.add("mw_boost", [I.key(KEY_SHIFT), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.3)
	I.add("mw_zoom_in", [I.key(KEY_EQUAL), I.key(KEY_KP_ADD), I.key(KEY_PAGEUP), I.joy_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.6)
	I.add("mw_zoom_out", [I.key(KEY_MINUS), I.key(KEY_KP_SUBTRACT), I.key(KEY_PAGEDOWN), I.joy_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.6)
	I.add("mw_missions", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_BACK)])
	I.add("mw_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# --- Titelbild und Menüs -------------------------------------------------------------------

func _build_title() -> void:
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title_root)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.04, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(shade)
	var logo := MWLogo.new()
	logo.position = Vector2(80, 70)
	title_root.add_child(logo)
	title_menu = MWMenu.new()
	title_root.add_child(title_menu)
	title_menu.setup("", "", ["Neues Spiel"], [["A", "Auswählen"], ["B", "Hauptmenü"]], Rect2(80, 300, 520, 372), 0.0)
	title_menu.chosen.connect(_on_title_chosen)
	title_menu.back.connect(_to_main_menu)
	title_menu.moved.connect(func(_i): _update_title_info())
	var ip := MWHud.box()
	title_info_panel = ip
	MWUi.place(title_root, ip, Vector2(640, 300), Vector2(560, 210))
	title_info = MWUi.label("", 18)
	title_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(title_root, title_info, Vector2(664, 318), Vector2(512, 180))


func _build_menus() -> void:
	slots_menu = MWMenu.new()
	ui.add_child(slots_menu)
	slots_menu.setup("Spielstand", "", ["Slot 1", "Slot 2", "Slot 3"], [["A", "Auswählen"], ["X", "Löschen"], ["B", "Zurück"]],
		Rect2(240, 200, 800, 420))
	slots_menu.chosen.connect(_on_slot_chosen)
	slots_menu.back.connect(_on_slots_back)
	pause_menu = MWMenu.new()
	ui.add_child(pause_menu)
	pause_menu.setup("Pause", "", ["Weiter", "Missionen", "Steuerung", "Zurück zum Titelbild", "Zurück zum Hauptmenü"],
		[["A", "Auswählen"], ["B", "Weiter"]])
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(_resume)
	confirm_menu = MWMenu.new()
	ui.add_child(confirm_menu)
	confirm_menu.setup("Sicher?", "", ["Nein", "Ja"], [["A", "Auswählen"], ["B", "Abbrechen"]])
	confirm_menu.chosen.connect(_on_confirm)
	confirm_menu.back.connect(func(): _on_confirm(0))


func _title_entries() -> Array:
	var e := []
	if MWSave.newest_slot() > 0:
		e.append("Weiterspielen")
	e.append("Neues Spiel")
	for s in MWSave.list_slots():
		if s["exists"]:
			e.append("Laden")
			break
	e.append("Steuerung")
	e.append("Zurück zum Hauptmenü")
	return e


func _show_title() -> void:
	state = State.TITLE
	_close_overlays()
	hud.visible = false
	title_root.visible = true
	title_info_panel.visible = true
	title_info.visible = true
	render.show_cursor = false
	# Hintergrund: der neueste Spielstand, sonst eine frische Karte
	var newest := MWSave.newest_slot()
	var bg_world: MWWorld = null
	if newest > 0:
		var r := MWSave.load_world(newest)
		if r["ok"]:
			bg_world = r["world"]
	if bg_world == null:
		bg_world = MWWorld.create(20261201)
	world = bg_world
	render.setup(world)
	world.step(1.0 / 90.0)
	_cam_target = world.core.center() * T
	cam.zoom = Vector2(2, 2)
	cam.position = _cam_target
	_title_t = 0.0
	title_menu.set_items(_title_entries())
	title_menu.open(0)
	_update_title_info()


func _update_title_info() -> void:
	var item := str(title_menu.items[title_menu.index]) if title_menu.items.size() > 0 else ""
	match item:
		"Weiterspielen":
			var s := MWSave.newest_slot()
			var e: Dictionary = MWSave.list_slots()[s - 1]
			title_info.text = "Slot %d · %s\n%s\n\nGespeichert mit Stonehub %s" % [s, e["name"], _slot_progress(e), e["spielversion"]]
		"Neues Spiel":
			title_info.text = "Ein Landemodul setzt am Rand des Shackleton-Kraters auf. Baue eine Anlage, die aus Mondgestein und Eis Treibstoff für die Rückkehrrakete macht.\n\nJede neue Basis bekommt eine eigene Karte."
		"Laden":
			title_info.text = "Einen der drei Spielstände laden."
		"Steuerung":
			title_info.text = "Alle Tasten auf einen Blick – am Steam Deck und an der Tastatur."
		_:
			title_info.text = "Zurück ins Stonehub-Hauptmenü."


func _slot_progress(e: Dictionary) -> String:
	var m := int(e["mission"])
	if m >= MWDefs.MISSIONS.size():
		var n := int(e["starts"])
		return "Endlosbetrieb · %d %s gestartet" % [n, "Rakete" if n == 1 else "Raketen"]
	return "Mission %d/%d · %s" % [m + 1, MWDefs.MISSIONS.size(), MWDefs.MISSIONS[m]["title"]]


func _on_title_chosen(i: int) -> void:
	match str(title_menu.items[i]):
		"Weiterspielen":
			_load_slot(MWSave.newest_slot())
		"Neues Spiel":
			_open_slots("neu")
		"Laden":
			_open_slots("laden")
		"Steuerung":
			_open_help(State.TITLE)
		_:
			_to_main_menu()


func _open_slots(mode: String) -> void:
	slots_mode = mode
	state = State.SLOTS
	title_menu.close()
	title_info_panel.visible = false
	title_info.visible = false
	_refresh_slots()
	var start := 0
	var list := MWSave.list_slots()
	if mode == "neu":
		for e in list:
			if not e["exists"]:
				start = int(e["slot"]) - 1
				break
	else:
		start = maxi(0, MWSave.newest_slot() - 1)
	slots_menu.open(start)


func _refresh_slots() -> void:
	var names := []
	var vals := []
	for e in MWSave.list_slots():
		names.append("Slot %d  ·  %s" % [e["slot"], e["name"]])
		vals.append(_slot_progress(e).split(" · ")[0] if e["ok"] else "")
	slots_menu.set_items(names, vals)
	slots_menu.set_title("Neues Spiel" if slots_mode == "neu" else "Laden", "Wähle einen Platz für die neue Basis" if slots_mode == "neu" else "Welche Basis?")


func _on_slot_chosen(i: int) -> void:
	var s := i + 1
	var e: Dictionary = MWSave.list_slots()[i]
	if slots_mode == "neu":
		if e["exists"]:
			_confirm("ueberschreiben", s, "Slot %d überschreiben?" % s, "Die Basis vom %s wird endgültig ersetzt." % e["name"])
		else:
			_new_game(s)
	else:
		if e["ok"]:
			_load_slot(s)
		else:
			StonehubSound.play("mw_error", -4.0)


func _on_slots_back() -> void:
	slots_menu.close()
	title_info_panel.visible = true
	title_info.visible = true
	state = State.TITLE
	title_menu.set_items(_title_entries())
	title_menu.open(0)
	_update_title_info()


func _confirm(action: String, s: int, title: String, sub: String) -> void:
	confirm_action = action
	confirm_slot = s
	slots_menu.active = false  # derselbe Tastendruck soll nicht auch die Liste darunter bedienen
	confirm_menu.set_title(title, sub)
	confirm_menu.open(0)
	state = State.CONFIRM


func _on_confirm(i: int) -> void:
	confirm_menu.close()
	var yes := i == 1
	match confirm_action:
		"ueberschreiben":
			state = State.SLOTS
			if yes:
				slots_menu.close()
				_new_game(confirm_slot)
			else:
				slots_menu.open(slots_menu.index)
		"loeschen":
			state = State.SLOTS
			if yes:
				MWSave.delete_slot(confirm_slot)
				StonehubSound.play("mw_demolish", -3.0)
				_refresh_slots()
			slots_menu.open(slots_menu.index)


func _open_help(from: State) -> void:
	help_from = from
	title_menu.close()
	pause_menu.close()
	help.visible = true
	state = State.HELP


func _close_help() -> void:
	help.visible = false
	if help_from == State.PAUSE:
		state = State.PAUSE
		pause_menu.open(2)
	else:
		state = State.TITLE
		title_menu.open(title_menu.index)


func _close_overlays() -> void:
	for m in [title_menu, slots_menu, pause_menu, confirm_menu]:
		m.close()
	info.close()
	missions.close()
	help.visible = false


# --- Spiel starten / speichern --------------------------------------------------------------

func _new_game(s: int) -> void:
	var seed_v := int(Time.get_unix_time_from_system()) ^ (Time.get_ticks_usec() & 0xffff)
	start_world(MWWorld.create(seed_v), s, {}, {})
	_save()
	var m: Dictionary = MWDefs.MISSIONS[0]
	hud.banner("Mission 1 · %s" % m["title"], str(m["text"]), 7.0)


func _load_slot(s: int) -> void:
	var r := MWSave.load_world(s)
	if not r["ok"]:
		StonehubSound.play("mw_error", -4.0)
		hud.message("Spielstand unlesbar", true)
		return
	start_world(r["world"], s, r["meta"], r["ui"])


## Startet das Spiel mit einer Welt (auch für Tests).
func start_world(w: MWWorld, s: int, m: Dictionary, uistate: Dictionary) -> void:
	world = w
	slot = s
	meta = m
	_close_overlays()
	title_root.visible = false
	render.setup(world)
	render.show_cursor = true
	hud.setup(world)
	hud.visible = true
	info.setup(world)
	missions.setup(world)
	drone = world.core.center() * T + Vector2(0, 3 * T)
	zoom_i = 1
	var dp = uistate.get("drohne")
	if typeof(dp) == TYPE_ARRAY and dp.size() >= 2:
		drone = Vector2(clampf(MWSave.num(dp[0]), 0, MWWorld.W * T), clampf(MWSave.num(dp[1]), 0, MWWorld.H * T))
	zoom_i = clampi(MWSave.count(uistate.get("zoom", 1)), 0, ZOOMS.size() - 1)
	_refresh_bar()
	sel = -1
	var want := str(uistate.get("auswahl", ""))
	if bar.has(want):
		sel = bar.find(want)
	rot = 0
	cam.zoom = Vector2(ZOOMS[zoom_i], ZOOMS[zoom_i])
	cam.position = drone
	autosave_t = AUTOSAVE
	input_block = INPUT_BLOCK
	state = State.PLAY
	world.step(1.0 / 90.0)
	world.take_events()
	render.set_ambient(world.sun)


func _save() -> bool:
	if world == null or slot <= 0 or state == State.TITLE or state == State.SLOTS:
		return false
	var uistate := {"drohne": [snappedf(drone.x, 0.1), snappedf(drone.y, 0.1)], "zoom": zoom_i,
		"auswahl": bar[sel] if sel >= 0 and sel < bar.size() else ""}
	return MWSave.save_world(slot, world, uistate, meta)


func _to_main_menu() -> void:
	_save()
	StonehubSound.stop_music(0.3)
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Pause ---------------------------------------------------------------------------------

func _pause() -> void:
	state = State.PAUSE
	_end_actions()
	info.close()
	pause_menu.set_title("Pause", "Slot %d · %s" % [slot, _slot_progress({"mission": world.mission, "starts": world.launches})])
	pause_menu.open(0)
	StonehubSound.dim_music(true)
	_pause_frame = Engine.get_process_frames()


func _resume() -> void:
	pause_menu.close()
	state = State.PLAY
	input_block = INPUT_BLOCK
	StonehubSound.dim_music(false)


func _on_pause_chosen(i: int) -> void:
	match i:
		0:
			_resume()
		1:
			pause_menu.close()
			missions.open()
			state = State.MISSIONS
		2:
			_open_help(State.PAUSE)
		3:
			_save()
			StonehubSound.dim_music(false)
			_show_title()
		4:
			_to_main_menu()


# --- Takt ----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not auto_step or world == null:
		return
	if state == State.PLAY or state == State.MISSIONS:
		world.step(delta)
		_handle_events()
	elif state == State.TITLE or state == State.SLOTS or state == State.CONFIRM or (state == State.HELP and help_from == State.TITLE):
		world.step(delta)
		world.take_events()


func _handle_events() -> void:
	for e in world.take_events():
		match str(e["type"]):
			"error":
				if _err_t <= 0.0:
					hud.message(str(e["text"]), true)
					StonehubSound.play("mw_error", -6.0)
					_err_t = 0.35
			"build":
				if _build_snd_t <= 0.0:
					StonehubSound.play("mw_build", -4.0 if not dragging else -9.0, randf_range(0.95, 1.05))
					_build_snd_t = 0.06
			"demolish":
				StonehubSound.play("mw_demolish", -5.0)
			"rotate":
				StonehubSound.play("mw_rotate", -6.0)
			"mission":
				var idx := int(e["index"])
				var m: Dictionary = MWDefs.MISSIONS[idx]
				var names: Array[String] = []
				for t: String in e["unlock"]:
					names.append(str(MWDefs.B[t]["name"]))
				var sub := ("Neu: " + ", ".join(names)) if not names.is_empty() else ""
				var gift: Dictionary = e["gift"]
				if not gift.is_empty():
					sub += ("  ·  " if sub != "" else "") + "Nachschub: " + MWDefs.cost_text(gift)
				if world.mission_done():
					hud.banner("Heimflug geglückt!", "Die Rakete ist unterwegs zur Erde. Die Basis läuft weiter – jede Rakete braucht mehr Treibstoff.", 7.0)
				else:
					hud.banner("Mission erfüllt: %s" % m["title"], sub, 5.5)
				StonehubSound.play("mw_mission", -2.0)
				_refresh_bar()
				_save()
			"countdown":
				hud.banner("Countdown", "Die Rakete ist betankt – Start in 10 Sekunden.", 3.0, MWUi.TEXT)
				StonehubSound.play("mw_countdown", -3.0)
			"launch":
				if world.mission_done() and int(e["n"]) > 1:
					hud.banner("Start!", "Rakete %d ist unterwegs." % int(e["n"]), 4.0)
				StonehubSound.play("mw_launch", 0.0)
				shake = 1.4
			"rocket_ready":
				hud.message("Neue Rakete bereit – sie braucht %d Treibstoff" % int(e["target"]))
			"night":
				hud.message("Mondnacht – die Solarmodule ruhen")
				StonehubSound.play("mw_night", -6.0)
			"day":
				hud.message("Die Sonne geht wieder auf")
				StonehubSound.play("mw_day", -6.0)


func _refresh_bar() -> void:
	var keep := bar[sel] if sel >= 0 and sel < bar.size() else ""
	bar = world.unlocked_list()
	hud.set_bar(bar)
	sel = bar.find(keep) if keep != "" else -1


# --- je Bild -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if world == null:
		return
	_err_t -= delta
	_build_snd_t -= delta
	render.drone_t += delta
	match state:
		State.TITLE, State.SLOTS, State.CONFIRM:
			_title_camera(delta)
			if state == State.SLOTS and Input.is_action_just_pressed("mw_demolish") and not slots_menu.just_opened():
				var s := slots_menu.index + 1
				var e: Dictionary = MWSave.list_slots()[slots_menu.index]
				if e["exists"]:
					_confirm("loeschen", s, "Slot %d löschen?" % s, "Die Basis vom %s wird endgültig gelöscht." % e["name"])
		State.HELP:
			if help_from == State.TITLE:
				_title_camera(delta)
			if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept"):
				StonehubSound.play("mw_menu_back", -2.0)
				_close_help()
		State.MISSIONS:
			_play_frame(delta, false)
			if Input.is_action_just_pressed("sh_up"):
				missions.move(-1)
			elif Input.is_action_just_pressed("sh_down"):
				missions.move(1)
			if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("mw_missions"):
				StonehubSound.play("mw_menu_back", -2.0)
				missions.close()
				state = State.PLAY
				input_block = INPUT_BLOCK
		State.PLAY:
			_play_frame(delta, true)
		State.PAUSE:
			_play_frame(delta, false)
			if Input.is_action_just_pressed("mw_pause") and Engine.get_process_frames() != _pause_frame:
				_resume()


func _title_camera(delta: float) -> void:
	_title_t += delta
	var c := world.core.center() * T + Vector2(cos(_title_t * 0.05) * 140.0, sin(_title_t * 0.07) * 70.0)
	cam.position = c
	cam.zoom = Vector2(2, 2)
	render.set_ambient(world.sun)
	render.refresh(_view_rect(), delta)


func _view_rect() -> Rect2:
	var z := cam.zoom.x
	var s := Vector2(1280, 800) / z
	return Rect2(cam.get_screen_center_position() - s * 0.5, s)


func _play_frame(delta: float, active: bool) -> void:
	if active:
		input_block = maxf(input_block - delta, 0.0)
		_play_input(delta)
	# Kamera: folgt der Drohne, auf ganze Bildschirmpixel gerundet (Pixelgrafik bleibt scharf)
	var z := ZOOMS[zoom_i]
	cam.zoom = cam.zoom.lerp(Vector2(z, z), minf(1.0, delta * 12.0))
	if absf(cam.zoom.x - z) < 0.01:
		cam.zoom = Vector2(z, z)
	var target := drone
	var half := Vector2(640, 400) / cam.zoom.x
	var lo := half - Vector2(3, 3) * T
	var hi := Vector2(MWWorld.W, MWWorld.H) * T - half + Vector2(3, 3) * T
	target = Vector2(clampf(target.x, lo.x, maxf(lo.x, hi.x)), clampf(target.y, lo.y, maxf(lo.y, hi.y)))
	var p := cam.position.lerp(target, minf(1.0, delta * 10.0))
	if shake > 0.0:
		shake = maxf(shake - delta, 0.0)
		p += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 2.5
	cam.position = (p * cam.zoom.x).round() / cam.zoom.x
	render.drone_pos = drone
	render.cursor = _ghost_origin()
	render.ghost_type = bar[sel] if sel >= 0 and sel < bar.size() else ""
	render.ghost_rot = rot
	render.demolish_mode = demolishing
	render.ghost_ok = render.ghost_type == "" or world.can_place(render.ghost_type, render.cursor.x, render.cursor.y, rot) == ""
	var gt := render.ghost_type
	render.show_power = gt != "" and (gt == "mast" or MWWorld._uses_power(_dummy(gt)))
	render.set_ambient(world.sun)
	render.refresh(_view_rect(), delta)
	hud.ghost_rot = rot
	hud.refresh(cursor)
	hud.update_bar(sel, func(t): return world.can_afford(MWDefs.cost_of(t)))
	if info.visible:
		info.refresh()
	_update_hints()


var _dummies := {}
func _dummy(type: String) -> MWBuilding:
	if not _dummies.has(type):
		var b := MWBuilding.new()
		b.type = type
		b.kind = int(MWDefs.B[type]["kind"])
		_dummies[type] = b
	return _dummies[type]


## Linke obere Ecke des Gebäudes, das gebaut würde (Drohne möglichst in der Mitte)
func _ghost_origin() -> Vector2i:
	var s := MWDefs.size_of(bar[sel]) if sel >= 0 and sel < bar.size() else 1
	var o := (s - 1) * 0.5
	return Vector2i(floori(drone.x / T - o), floori(drone.y / T - o))


func _update_hints() -> void:
	if state != State.PLAY:
		hud.set_hints("", [])
		return
	if info.visible:
		if info.building != null and info.building.kind == MWDefs.K_SORTER:
			hud.set_hints("info_s", [["Links/Rechts", "Rohstoff"], ["B", "Schließen"], ["Start", "Pause"]])
		else:
			hud.set_hints("info", [["B", "Schließen"], ["X", "Abreißen"], ["Y", "Drehen"], ["Start", "Pause"]])
	elif sel >= 0:
		hud.set_hints("build", [["A", "Bauen (halten: ziehen)"], ["Y", "Drehen"], ["X", "Abreißen"], ["B", "Abwählen"],
			["LB/RB", "Gebäude"], ["LT", "Pipette"], ["Select", "Missionen"], ["Start", "Pause"]])
	else:
		hud.set_hints("look", [["A", "Info"], ["Y", "Drehen"], ["X", "Abreißen"], ["LB/RB", "Gebäude wählen"], ["LT", "Pipette"],
			["RS", "Zoom"], ["Select", "Missionen"], ["Start", "Pause"]])


func _play_input(delta: float) -> void:
	var blocked := input_block > 0.0
	if not blocked and Input.is_action_just_pressed("mw_pause") and not info.visible:
		_pause()
		return
	# Fliegen
	var mv := Input.get_vector("mw_left", "mw_right", "mw_up", "mw_down")
	if mv.length() > 0.0:
		var sp := DRONE_SPEED * T * (DRONE_BOOST if Input.is_action_pressed("mw_boost") else 1.0)
		# feine Kontrolle bei kleinem Ausschlag
		drone += mv * mv.length() * sp * delta
	_nudge(delta)
	drone = Vector2(clampf(drone.x, 1.0, MWWorld.W * T - 1.0), clampf(drone.y, 1.0, MWWorld.H * T - 1.0))
	cursor = Vector2i(floori(drone.x / T), floori(drone.y / T))
	if blocked:
		return
	# Info-Fenster
	if info.visible:
		if Input.is_action_just_pressed("mw_clear") or Input.is_action_just_pressed("mw_pause") or Input.is_action_just_pressed("mw_build"):
			StonehubSound.play("mw_menu_back", -3.0)
			info.close()
			input_block = 0.1
			return
		if info.building != null and info.building.kind == MWDefs.K_SORTER:
			if Input.is_action_just_pressed("mw_nudge_left"):
				info.cycle_filter(-1)
				StonehubSound.play("mw_menu_move", -3.0)
			elif Input.is_action_just_pressed("mw_nudge_right"):
				info.cycle_filter(1)
				StonehubSound.play("mw_menu_move", -3.0)
		if info.building != null and world.building_at(cursor.x, cursor.y) != info.building:
			info.close()
	# Auswahl
	if Input.is_action_just_pressed("mw_prev"):
		_select(sel - 1 if sel > -1 else bar.size() - 1)
	elif Input.is_action_just_pressed("mw_next"):
		_select(sel + 1 if sel < bar.size() - 1 else -1)
	if Input.is_action_just_pressed("mw_clear") and sel >= 0:
		_select(-1)
	if Input.is_action_just_pressed("mw_pipette"):
		var b := world.building_at(cursor.x, cursor.y)
		if b != null and bar.has(b.type):
			_select(bar.find(b.type))
			rot = b.rot
	if Input.is_action_just_pressed("mw_missions"):
		_end_actions()
		info.close()
		missions.open()
		state = State.MISSIONS
		StonehubSound.play("mw_menu_accept", -3.0)
		return
	# Zoom (Stick: einmal je Auslenkung)
	var zd := 0
	if Input.is_action_pressed("mw_zoom_in"):
		zd = 1
	elif Input.is_action_pressed("mw_zoom_out"):
		zd = -1
	if zd != _zoom_held:
		_zoom_held = zd
		if zd != 0:
			zoom_i = clampi(zoom_i + zd, 0, ZOOMS.size() - 1)
	# Drehen
	if Input.is_action_just_pressed("mw_rotate"):
		if sel >= 0:
			rot = (rot + 1) % 4
			StonehubSound.play("mw_rotate", -7.0)
		else:
			world.rotate_at(cursor.x, cursor.y)
	# Bauen / Info
	if Input.is_action_just_pressed("mw_build"):
		if sel >= 0:
			dragging = true
			drag_last = Vector2i(-9999, -9999)
			drag_belt = null
		else:
			var b2 := world.building_at(cursor.x, cursor.y)
			if b2 != null:
				info.open(b2)
				StonehubSound.play("mw_menu_accept", -4.0)
	if dragging:
		if not Input.is_action_pressed("mw_build") or sel < 0:
			dragging = false
			drag_belt = null
		else:
			_drag_build()
	# Abreißen
	if Input.is_action_just_pressed("mw_demolish"):
		demolishing = true
		demolish_last = Vector2i(-9999, -9999)
	if demolishing:
		if not Input.is_action_pressed("mw_demolish"):
			demolishing = false
		elif cursor != demolish_last:
			demolish_last = cursor
			var b3 := world.building_at(cursor.x, cursor.y)
			if b3 != null and b3.kind != MWDefs.K_CORE:
				world.demolish(cursor.x, cursor.y)
				if info.building == b3:
					info.close()


func _end_actions() -> void:
	dragging = false
	demolishing = false
	drag_belt = null


func _select(i: int) -> void:
	sel = clampi(i, -1, bar.size() - 1)
	info.close()
	StonehubSound.play("mw_menu_move", -4.0)


## Steuerkreuz: ein Feld weiter (gehalten mit Wiederholung), Drohne rastet auf der Feldmitte ein
func _nudge(delta: float) -> void:
	if info.visible and info.building != null and info.building.kind == MWDefs.K_SORTER:
		return
	var d := Vector2i.ZERO
	if Input.is_action_pressed("mw_nudge_left"):
		d.x -= 1
	if Input.is_action_pressed("mw_nudge_right"):
		d.x += 1
	if Input.is_action_pressed("mw_nudge_up"):
		d.y -= 1
	if Input.is_action_pressed("mw_nudge_down"):
		d.y += 1
	var step := false
	if d != _nudge_dir:
		_nudge_dir = d
		_nudge_t = 0.0
		_nudge_next = NUDGE_DELAY
		step = d != Vector2i.ZERO
	elif d != Vector2i.ZERO:
		_nudge_t += delta
		if _nudge_t >= _nudge_next:
			_nudge_next += NUDGE_RATE
			step = true
	if step:
		var s := MWDefs.size_of(bar[sel]) if sel >= 0 and sel < bar.size() else 1
		var base := Vector2(floorf(drone.x / T), floorf(drone.y / T))
		var c := (base + Vector2(d) + Vector2(0.5, 0.5)) * T
		if s % 2 == 0:
			c = (Vector2(roundf(drone.x / T), roundf(drone.y / T)) + Vector2(d)) * T
		drone = c


## A gehalten: Bänder folgen der Flugrichtung, andere Gebäude werden an jeder freien Stelle gebaut.
func _drag_build() -> void:
	var type := bar[sel]
	var o := _ghost_origin()
	if o == drag_last:
		return
	if MWDefs.def(type)["kind"] == MWDefs.K_BELT:
		if drag_last.x < -999:
			drag_belt = world.place(type, o.x, o.y, rot)
			drag_last = o
			return
		# Weg Feld für Feld (erst waagerecht, dann senkrecht)
		var cur := drag_last
		var guard := 0
		while cur != o and guard < 64:
			guard += 1
			var step := Vector2i(signi(o.x - cur.x), 0) if cur.x != o.x else Vector2i(0, signi(o.y - cur.y))
			var dir := MWDefs.DIRS.find(step)
			rot = dir
			if drag_belt != null and world.buildings.has(drag_belt.id) and drag_belt.x == cur.x and drag_belt.y == cur.y and drag_belt.rot != dir:
				world.place(type, cur.x, cur.y, dir)
			cur += step
			var nb := world.place(type, cur.x, cur.y, dir)
			drag_belt = nb
		drag_last = o
	else:
		var first := drag_last.x < -999
		drag_last = o
		# beim Drücken immer (zeigt den Grund, falls es nicht geht), danach nur an freien Stellen
		if first or world.can_place(type, o.x, o.y, rot) == "":
			world.place(type, o.x, o.y, rot)
