extends Node3D
## Goldgestein – Goldschürf-Simulation in einem Low-Poly-Steinbruch: an verschiedenen Stellen goldreichen Kies
## fördern, in der Waschanlage waschen (lässt sich nach und nach automatisieren), Gold verkaufen, größere
## Maschinen, Schürffelder und Anlagen kaufen. Echte Physik: Schüttgut, verformbarer Boden, Fahrzeugphysik,
## Hydraulik und Grabkraft. Detailreiche Führerhäuser (innen und außen).
## Beschreibung: spezifikation/goldgestein.md (Projekt „Vibedeck“).
##
## Ablauf: Titelbild (Rundflug über den Steinbruch) → Spielstand 1–3 (neu / weiter) → Spiel.
## Im Spiel: Select Tablet · B Fahrzeug wechseln · Y Kamera · Start Pause (Weiter, Bergen, Steuerung, Speichern,
## Speichern und zum Titel, Speichern und zum Hauptmenü). Automatisches Speichern alle 3 Minuten.
## Aufbau: gg_world.gd Welt · gg_terrain*.gd Gelände (Erdphysik in C++: native/goldgestein) · gg_vehicle.gd + gg_excavator.gd,
##         gg_truck.gd, gg_loader.gd, gg_dozer.gd Fahrzeuge · gg_plant.gd Anlage ·
##         gg_state.gd / gg_save.gd Spielstand · gg_models.gd / gg_cab.gd / gg_excavator_art.gd / gg_site_art.gd Grafik ·
##         gg_hud.gd / gg_tablet.gd / gg_menu.gd / gg_help.gd Oberfläche · gg_camera.gd · gg_audio.gd
## Simulation im festen Takt (90 Hz); Darstellung je Bild.

const MAIN_MENU := "res://main.tscn"
const MUSIC_TITLE := "music_goldgestein_titel"
const MUSIC_GAME := "music_goldgestein"
const AUTOSAVE := 180.0

enum State { LOADING, TITLE, PLAY, PAUSE, TABLET, SWITCH, HELP }

var state := State.LOADING
var slot := 1
var gs: GGState
var world: GGWorld
var plant: GGPlant
var site: GGSiteArt
var cam: GGCamera
var audio: GGAudio
var hud: GGHud
var ui: Control
var loading: Control
var title_root: Control
var title_menu: GGMenu
var slot_menu: GGMenu
var pause_menu: GGMenu
var switch_menu: GGMenu
var tablet: GGTablet
var help: GGHelp
var current: GGVehicle
var save_extra := {}
var player_input := true          ## Tests setzen das auf false und steuern die Fahrzeuge selbst
var look_on := false               ## Umsehen eingerastet (R3)
var _test_mode := false
var _autosave_t := 0.0
var _warn_t := {}
var _help_from := State.TITLE
var _switch_list: Array[GGVehicle] = []
var _confirm_new := false
var _sold_flash := 0.0
var _gpu_ms := 0.0                 ## geglättete Rechenzeit der Grafik je Bild
var _scale_t := 0.0


func _ready() -> void:
	OS.low_processor_usage_mode = false  # im Spiel wird jedes Bild gezeichnet (V-Sync begrenzt)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().msaa_3d = Viewport.MSAA_2X
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	StonehubInput.ensure_menu_actions()
	setup_input()
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	loading = _make_loading()
	ui.add_child(loading)
	if not _test_mode:
		StonehubSound.music(MUSIC_TITLE, 1.0)
		await get_tree().process_frame
		await get_tree().process_frame
	_build_world()
	_build_ui()
	_show_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state in [State.PLAY, State.PAUSE, State.TABLET, State.SWITCH]:
		save_game()


static func setup_input() -> void:
	var I := StonehubInput
	I.add("gg_lx_neg", [I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.08)
	I.add("gg_lx_pos", [I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.08)
	I.add("gg_ly_neg", [I.key(KEY_W), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.08)
	I.add("gg_ly_pos", [I.key(KEY_S), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.08)
	I.add("gg_rx_neg", [I.key(KEY_LEFT), I.joy_axis(JOY_AXIS_RIGHT_X, -1.0)], 0.08)
	I.add("gg_rx_pos", [I.key(KEY_RIGHT), I.joy_axis(JOY_AXIS_RIGHT_X, 1.0)], 0.08)
	I.add("gg_ry_neg", [I.key(KEY_UP), I.joy_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.08)
	I.add("gg_ry_pos", [I.key(KEY_DOWN), I.joy_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.08)
	I.add("gg_gas", [I.key(KEY_E), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.05)
	I.add("gg_brake", [I.key(KEY_Q), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.05)
	I.add("gg_turn_l", [I.key(KEY_Z), I.joy_button(JOY_BUTTON_DPAD_LEFT)])
	I.add("gg_turn_r", [I.key(KEY_X), I.joy_button(JOY_BUTTON_DPAD_RIGHT)])
	I.add("gg_zoom_in", [I.key(KEY_PAGEUP), I.joy_button(JOY_BUTTON_DPAD_UP)])
	I.add("gg_zoom_out", [I.key(KEY_PAGEDOWN), I.joy_button(JOY_BUTTON_DPAD_DOWN)])
	I.add("gg_fine", [I.key(KEY_SHIFT), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("gg_look", [I.key(KEY_ALT), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("gg_look_on", [I.key(KEY_CTRL), I.joy_button(JOY_BUTTON_RIGHT_STICK)])
	I.add("gg_speed", [I.key(KEY_G), I.joy_button(JOY_BUTTON_LEFT_STICK)])
	I.add("gg_light", [I.key(KEY_L), I.joy_button(JOY_BUTTON_X)])
	I.add("gg_cam", [I.key(KEY_C), I.joy_button(JOY_BUTTON_Y)])
	I.add("gg_switch", [I.key(KEY_V), I.joy_button(JOY_BUTTON_B)])
	I.add("gg_horn", [I.key(KEY_H), I.joy_button(JOY_BUTTON_A)])
	I.add("gg_tablet", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_BACK)])
	I.add("gg_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# --- Aufbau -----------------------------------------------------------------------------------------------------

func _make_loading() -> Control:
	var root := ColorRect.new()
	root.color = Color(0.06, 0.055, 0.045)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_logo(Vector2(640, 300), 10.0, true))
	var s := GGUi.label("Steinbruch wird vermessen …", 22, GGUi.DIM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.name = "Text"
	GGUi.place(root, s, Vector2(0, 430), Vector2(1280, 40))
	return root


## Schriftzug: Pixelschrift in Gold mit dunklem Schatten und Warnstreifen darunter.
func _logo(center: Vector2, px: float, centered: bool) -> Node2D:
	var n := Node2D.new()
	n.position = center
	var w := PixelFont.text_width("GOLDGESTEIN") * px
	var x0 := -w / 2.0 if centered else 0.0
	var band := _LogoBand.new()
	band.rect = Rect2(x0 - px * 2.0, px * 8.5, w + px * 4.0, px * 1.4)
	n.add_child(band)
	var back := GGUi.pixel("GOLDGESTEIN", px, Color(0.32, 0.2, 0.05))
	back.position = Vector2(x0 + px * 0.8, px * 0.8)
	back.shadow = false
	n.add_child(back)
	var front := GGUi.pixel("GOLDGESTEIN", px, GGUi.ACCENT)
	front.position = Vector2(x0, 0)
	front.shadow = false
	n.add_child(front)
	var hi := GGUi.pixel("GOLDGESTEIN", px, Color(1.0, 0.95, 0.7, 0.8))
	hi.position = Vector2(x0, 0)
	hi.shadow = false
	hi.scale = Vector2(1.0, 0.4)
	n.add_child(hi)
	return n


class _LogoBand extends Node2D:
	var rect := Rect2()

	func _draw() -> void:
		GGUi.draw_stripes(self, rect, rect.size.y * 0.9)


func _build_world() -> void:
	world = GGWorld.new()
	world.name = "Welt"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build(true)
	plant = GGPlant.new()
	plant.setup(world.terrain)
	world.plant = plant
	plant.cleaned.connect(_on_cleaned)
	plant.state_changed.connect(_on_plant_changed)
	site = GGSiteArt.new()
	site.name = "Bauten"
	add_child(site)
	site.outer = world.view.outer_height
	site.build(plant, world.terrain, world.map)
	cam = GGCamera.new()
	cam.terrain = world.terrain
	add_child(cam)
	cam.make_current()
	audio = GGAudio.new()
	add_child(audio)
	audio.setup(cam, GGMap.PLANT_POS)
	gs = GGState.new()


func _build_ui() -> void:
	hud = GGHud.new()
	ui.add_child(hud)
	hud.setup()
	hud.visible = false
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title_root)
	title_root.add_child(_logo(Vector2(70, 70), 9.0, false))
	GGUi.place(title_root, GGUi.label("Goldschürfen im Steinbruch · 12 Maschinen · 5 Schürffelder", 22, GGUi.TEXT, 5), Vector2(76, 178))
	title_menu = GGMenu.new()
	ui.add_child(title_menu)
	title_menu.chosen.connect(_on_title)
	title_menu.back.connect(to_main_menu)
	slot_menu = GGMenu.new()
	ui.add_child(slot_menu)
	slot_menu.chosen.connect(_on_slot_menu)
	slot_menu.back.connect(_show_title)
	pause_menu = GGMenu.new()
	ui.add_child(pause_menu)
	pause_menu.setup("Pause", "", ["Weiter", "Fahrzeug bergen", "Steuerung", "Speichern", "Speichern und zum Titel",
		"Speichern und zum Hauptmenü"], "Weiter")
	pause_menu.chosen.connect(_on_pause)
	pause_menu.back.connect(resume)
	switch_menu = GGMenu.new()
	ui.add_child(switch_menu)
	switch_menu.chosen.connect(_on_switch)
	switch_menu.back.connect(_close_overlay)
	tablet = GGTablet.new()
	ui.add_child(tablet)
	tablet.setup()
	tablet.action.connect(_on_tablet)
	tablet.closed.connect(_close_overlay)
	help = GGHelp.new()
	ui.add_child(help)
	help.setup()
	help.back.connect(_close_help)
	ui.move_child(loading, ui.get_child_count() - 1)


func _hide_all() -> void:
	title_root.visible = false
	for m: GGMenu in [title_menu, slot_menu, pause_menu, switch_menu]:
		m.close()
	tablet.close()
	help.close()


# --- Titel ----------------------------------------------------------------------------------------------------------

func _show_title() -> void:
	_hide_all()
	get_tree().paused = false
	state = State.TITLE
	loading.visible = false
	title_root.visible = true
	hud.visible = false
	cam.mode = GGCamera.Mode.FLY
	_clear_vehicles()
	var entries: Array = []
	for i in GGSave.SLOTS:
		var sm := GGSave.summary(i + 1)
		var right := "Neues Spiel"
		var info := "Leerer Platz – ein neuer Steinbruch mit Kompaktbagger und Dumper."
		if sm.get("kaputt", false):
			right = "unlesbar"
			info = "Der Spielstand ist beschädigt (als .kaputt aufbewahrt). Neu beginnen überschreibt ihn."
		elif sm.get("alt", false):
			right = "frühere Version"
			info = "Goldgestein wurde neu gebaut, dieser Stand passt nicht mehr. Neu beginnen – der alte Stand bleibt als Datei erhalten."
		elif not sm.is_empty():
			right = GGDefs.money(float(sm["geld"]))
			info = "%s gespielt · %d %s · Tresor %s · gespeichert %s" % [GGUi.fmt_play(float(sm["zeit"])), int(sm["felder"]),
				"Schürffeld" if int(sm["felder"]) == 1 else "Schürffelder", GGDefs.grams(float(sm["gold"])), str(sm["gespeichert"]).replace("T", " ")]
		entries.append({"text": "Spielstand %d" % (i + 1), "right": right, "info": info})
	entries.append({"text": "Steuerung", "info": "Tasten für alle Maschinen und Tipps zum Ablauf."})
	entries.append({"text": "Zurück zum Hauptmenü", "info": ""})
	title_menu.setup("Steinbruch", "", entries, "Hauptmenü", "links", 600.0)
	title_menu.open(clampi(slot - 1, 0, GGSave.SLOTS - 1))
	StonehubSound.music(MUSIC_TITLE, 0.6)


func _on_title(i: int) -> void:
	if i < GGSave.SLOTS:
		slot = i + 1
		var sm := GGSave.summary(slot)
		if sm.is_empty():
			_start_game(true)
			return
		_confirm_new = false
		title_menu.close()
		slot_menu.setup("Spielstand %d" % slot, "", _slot_entries(sm), "Zurück", "links", 600.0)
		slot_menu.open(0)
		return
	if i == GGSave.SLOTS:
		_help_from = State.TITLE
		title_menu.close()
		state = State.HELP
		help.open(0)
		return
	to_main_menu()


func _slot_entries(sm: Dictionary) -> Array:
	if _confirm_new:
		return [{"text": "Ja, neu beginnen", "info": "Der bisherige Spielstand %d wird überschrieben." % slot},
			{"text": "Abbrechen", "info": ""}]
	var e: Array = []
	if not sm.get("kaputt", false) and not sm.get("alt", false):
		e.append({"text": "Weiterspielen", "info": "Dort weitermachen, wo du aufgehört hast."})
	e.append({"text": "Neu beginnen", "info": "Neuer Steinbruch auf diesem Platz (fragt noch einmal nach)."})
	e.append({"text": "Zurück", "info": ""})
	return e


func _on_slot_menu(i: int) -> void:
	var sm := GGSave.summary(slot)
	var entries := _slot_entries(sm)
	var text := str(entries[i]["text"])
	match text:
		"Weiterspielen":
			_start_game(false)
		"Neu beginnen":
			_confirm_new = true
			slot_menu.refresh(_slot_entries(sm))
			slot_menu.open(1)
		"Ja, neu beginnen":
			_start_game(true)
		"Abbrechen":
			_confirm_new = false
			slot_menu.refresh(_slot_entries(sm))
			slot_menu.open(0)
		_:
			_show_title()


# --- Spielstart --------------------------------------------------------------------------------------------------

func _show_loading(text: String) -> void:
	(loading.get_node("Text") as Label).text = text
	loading.visible = true
	ui.move_child(loading, ui.get_child_count() - 1)


func _start_game(fresh: bool) -> void:
	_hide_all()
	_show_loading("Steinbruch wird geladen …" if not fresh else "Neuer Steinbruch wird vermessen …")
	if not _test_mode:
		await get_tree().process_frame
		await get_tree().process_frame
	_clear_vehicles()
	world.reset_terrain()
	gs = GGState.new()
	plant.from_dict({})
	save_extra = {}
	var loaded := false
	if not fresh:
		var res := GGSave.load_slot(slot, gs, plant, world.terrain)
		loaded = bool(res["ok"])
		save_extra = res["extra"]
		if not loaded:
			world.reset_terrain()
			gs = GGState.new()
			plant.from_dict({})
	_sync_claims()
	if not loaded:
		for i in GGDefs.START_VEHICLES.size():
			_deliver(str(GGDefs.START_VEHICLES[i]))
		gs.current = 0
	else:
		for vd: Dictionary in gs.vehicles:
			_spawn_saved(vd)
	site.rebuild_plant()
	_take_control(clampi(gs.current, 0, world.vehicles.size() - 1))
	_autosave_t = AUTOSAVE
	state = State.PLAY
	loading.visible = false
	hud.visible = true
	StonehubSound.music(MUSIC_GAME, 1.5)
	if not loaded:
		hud.message("Willkommen im Steinbruch! Select: Tablet · Start: Pause und Steuerung")
	if not fresh and not loaded:
		hud.message("Spielstand %d war nicht lesbar – neuer Steinbruch." % slot)


func _clear_vehicles() -> void:
	for v in world.vehicles.duplicate():
		world.remove_vehicle(v)
	current = null


func _sync_claims() -> void:
	world.terrain.own(gs.claims.keys())
	site.update_claims(gs.claims)


## Neues Fahrzeug auf den ersten freien Stellplatz
func _deliver(id: String) -> GGVehicle:
	var spot := world.free_parking()
	var v := world.spawn(id, Vector3(spot.x, 0, spot.y), GGMap.PARKING_YAW)
	gs.vehicles.append({"id": id, "uid": v.uid})
	return v


func _spawn_saved(vd: Dictionary) -> void:
	var p = vd.get("pos", [])
	var p0: Vector3 = GGMap.PARKING[0]
	var pos := p0
	if p is Array and p.size() == 3:
		pos = Vector3(float(p[0]), float(p[1]), float(p[2]))
		if not is_finite(pos.x) or absf(pos.x) > 125.0 or absf(pos.z) > 125.0:
			pos = p0
	var v := world.spawn(str(vd["id"]), pos, float(vd.get("yaw", 0.0)))
	var inh = vd.get("inhalt", {})
	if inh is Dictionary:
		_restore_contents(v, inh)


func _restore_contents(v: GGVehicle, d: Dictionary) -> void:
	var vol := maxf(0.0, float(d.get("vol", 0.0)))
	var g := maxf(0.0, float(d.get("gold", 0.0)))
	var k := clampi(int(d.get("art", 0)), 0, 2)
	if vol <= 0.0:
		return
	if v is GGExcavator:
		(v as GGExcavator).set_bucket(minf(vol, (v as GGExcavator).cap * 1.15), g, k)
	elif v is GGLoader:
		(v as GGLoader).set_bucket(minf(vol, (v as GGLoader).cap * 1.2), g, k)
	elif v is GGTruck:
		(v as GGTruck).set_load(vol, g, k)


func _contents(v: GGVehicle) -> Dictionary:
	if v is GGExcavator:
		var e := v as GGExcavator
		return {"vol": e.bucket_vol, "gold": e.bucket_gold, "art": e.main_kind()}
	if v is GGLoader:
		var l := v as GGLoader
		return {"vol": l.bucket_vol, "gold": l.bucket_gold, "art": l.main_kind()}
	if v is GGTruck:
		var t := v as GGTruck
		return {"vol": t.load_vol, "gold": t.load_gold, "art": t.load_kind}
	return {}


func _store_vehicles() -> void:
	gs.vehicles.clear()
	for i in world.vehicles.size():
		var v := world.vehicles[i]
		var p := v.global_position
		var f := -v.global_transform.basis.z
		gs.vehicles.append({"id": v.id, "uid": v.uid, "pos": [p.x, p.y, p.z], "yaw": atan2(-f.x, -f.z), "inhalt": _contents(v)})
		if v == current:
			gs.current = i


func save_game() -> bool:
	if world == null or gs == null:
		return false
	_store_vehicles()
	var ok := GGSave.save(slot, gs, plant, world.terrain, save_extra)
	if hud != null:
		hud.message("Gespeichert." if ok else "Speichern fehlgeschlagen!")
	return ok


# --- Steuerung des Fahrzeugs -------------------------------------------------------------------------------------

func _take_control(i: int) -> void:
	if world.vehicles.is_empty():
		return
	for v in world.vehicles:
		v.controlled = false
		_zero_input(v)
	current = world.vehicles[clampi(i, 0, world.vehicles.size() - 1)]
	current.controlled = true
	current.wake()
	gs.current = world.vehicles.find(current)
	look_on = false
	var keep_cab := cam.mode == GGCamera.Mode.CAB
	cam.set_target(current, GGCamera.Mode.CAB if keep_cab else GGCamera.Mode.CHASE)


static func _zero_input(v: GGVehicle) -> void:
	v.in_lx = 0.0
	v.in_ly = 0.0
	v.in_rx = 0.0
	v.in_ry = 0.0
	v.in_gas = 0.0
	v.in_brake = 0.0
	v.in_turn = 0.0
	v.in_fine = false
	v.in_horn = false
	v.in_track_l = 0.0
	v.in_track_r = 0.0


func _apply_input() -> void:
	if current == null or not player_input:
		return
	var look := looking()
	current.in_lx = Input.get_axis("gg_lx_neg", "gg_lx_pos")
	current.in_ly = Input.get_axis("gg_ly_neg", "gg_ly_pos")
	current.in_rx = 0.0 if look else Input.get_axis("gg_rx_neg", "gg_rx_pos")
	current.in_ry = 0.0 if look else Input.get_axis("gg_ry_neg", "gg_ry_pos")
	current.in_turn = Input.get_axis("gg_turn_l", "gg_turn_r")
	if current is GGExcavator:                      # Schultertasten: je Kette ein Hebel, vorwärts und rückwärts
		current.in_track_l = Input.get_action_strength("gg_brake") - Input.get_action_strength("gg_look")
		current.in_track_r = Input.get_action_strength("gg_gas") - Input.get_action_strength("gg_fine")
		current.in_gas = 0.0 if look else Input.get_action_strength("gg_zoom_in")
		current.in_brake = 0.0 if look else Input.get_action_strength("gg_zoom_out")
		return
	current.in_gas = Input.get_action_strength("gg_gas")
	current.in_brake = Input.get_action_strength("gg_brake")
	current.in_fine = Input.is_action_pressed("gg_fine")


## Bewegt der rechte Stick gerade die Kamera? (R3 schaltet um; außer im Bagger auch L1 halten)
func looking() -> bool:
	return look_on or (not current is GGExcavator and Input.is_action_pressed("gg_look"))


func _physics_process(dt: float) -> void:
	if state != State.PLAY and state != State.TABLET and state != State.SWITCH or gs == null:
		return
	if state == State.PLAY:
		_apply_input()
	elif current != null:
		_zero_input(current)
	gs.step(dt)
	_autosave_t -= dt
	if _autosave_t <= 0.0 and state == State.PLAY:
		_autosave_t = AUTOSAVE
		save_game()
	_check_warnings(dt)


func _check_warnings(dt: float) -> void:
	for k in _warn_t.keys():
		_warn_t[k] = float(_warn_t[k]) - dt
	if current == null:
		return
	var blocked := int(current.get("blocked_claim")) if current.get("blocked_claim") != null else 0
	if blocked > 0 and float(_warn_t.get("feld", 0.0)) <= 0.0:
		_warn_t["feld"] = 6.0
		var c := GGDefs.claim(blocked)
		hud.message("Schürffeld %d „%s“ gehört dir nicht – im Tablet (Karte) kaufen." % [blocked, c.get("name", "")])
	var rock := bool(current.get("rock_hit")) if current.get("rock_hit") != null else false
	if rock and float(_warn_t.get("fels", 0.0)) <= 0.0:
		_warn_t["fels"] = 5.0
		hud.message("Fels – hier geht es nicht tiefer.")
		audio.event("fels")


func _process(delta: float) -> void:
	if state == State.LOADING or cam == null:
		return
	_adapt_resolution(delta)
	match state:
		State.PLAY:
			if Input.is_action_just_pressed("gg_pause"):
				pause()
				return
			if Input.is_action_just_pressed("gg_tablet"):
				_open_tablet()
				return
			if Input.is_action_just_pressed("gg_switch"):
				_open_switch()
				return
			if Input.is_action_just_pressed("gg_cam"):
				cam.toggle_cab()
			if Input.is_action_just_pressed("gg_horn"):
				audio.event("hupe")
			if Input.is_action_just_pressed("gg_look_on"):
				look_on = not look_on
				hud.message("Umsehen: rechter Stick bewegt die Kamera." if look_on else "Umsehen aus.")
			if current is GGExcavator:
				if Input.is_action_just_pressed("gg_light"):
					(current as GGExcavator).light_on = not (current as GGExcavator).light_on
				if Input.is_action_just_pressed("gg_speed"):
					current.in_fast = not current.in_fast
					hud.message("Fahrstufe: schnell" if current.in_fast else "Fahrstufe: langsam")
		State.PAUSE:
			if Input.is_action_just_pressed("gg_pause") and not pause_menu.just_opened():
				resume()
				return
	var look := looking() and state == State.PLAY
	var lx := Input.get_axis("gg_rx_neg", "gg_rx_pos") if look else 0.0
	var ly := Input.get_axis("gg_ry_neg", "gg_ry_pos") if look else 0.0
	var zoom := (Input.get_action_strength("gg_zoom_in") - Input.get_action_strength("gg_zoom_out")) if state == State.PLAY and (look or not current is GGExcavator) else 0.0
	if state != State.PAUSE:
		cam.update_cam(delta, lx, ly, zoom)
		world.cam_pos = cam.global_position
		site.update(delta)
	var playing := state in [State.PLAY, State.TABLET, State.SWITCH]
	audio.update(delta, current, plant, world.vehicles, playing)
	if playing:
		hud.update_hud(delta, gs, plant, current)
		if state == State.TABLET:
			_sold_flash -= delta
			if _sold_flash <= 0.0:
				_sold_flash = 1.0
				tablet.refresh()


# --- Pause, Tablet, Fahrzeugwahl ----------------------------------------------------------------------------------

func pause() -> void:
	state = State.PAUSE
	get_tree().paused = true
	pause_menu.set_subtitle("Spielstand %d · %s" % [slot, GGUi.fmt_play(gs.play_time)])
	pause_menu.open(0)
	StonehubSound.dim_music(true)


func resume() -> void:
	pause_menu.close()
	state = State.PLAY
	get_tree().paused = false
	StonehubSound.dim_music(false)


func _on_pause(i: int) -> void:
	match i:
		0:
			resume()
		1:
			if current != null:
				current.upright()
				hud.message("%s geborgen." % str(current.def["name"]))
			resume()
		2:
			_help_from = State.PAUSE
			pause_menu.close()
			state = State.HELP
			var page := 0
			if current is GGExcavator:
				page = 1
			elif current is GGTruck:
				page = 2
			elif current is GGLoader:
				page = 3
			elif current is GGDozer:
				page = 4
			help.open(page)
		3:
			save_game()
		4:
			save_game()
			get_tree().paused = false
			StonehubSound.dim_music(false)
			_show_title()
		5:
			save_game()
			to_main_menu()


func _close_help() -> void:
	help.close()
	if _help_from == State.PAUSE:
		state = State.PAUSE
		pause_menu.open(2)
	else:
		_show_title()


func _open_tablet() -> void:
	state = State.TABLET
	tablet.open(gs, plant, world)


func _close_overlay() -> void:
	tablet.close()
	switch_menu.close()
	state = State.PLAY


func _open_switch() -> void:
	state = State.SWITCH
	_switch_list.clear()
	var entries: Array = []
	var here := current.global_position if current != null else Vector3.ZERO
	for v in world.vehicles:
		_switch_list.append(v)
		var dist := here.distance_to(v.global_position)
		var info := ""
		if v is GGTruck:
			info = "Mulde %s / %s m³" % [GGDefs.num1((v as GGTruck).load_vol), GGDefs.num1(float(v.def["cap"]))]
		elif v is GGExcavator:
			info = "Löffel %s m³" % GGDefs.num1((v as GGExcavator).bucket_vol)
		elif v is GGLoader:
			info = "Schaufel %s m³" % GGDefs.num1((v as GGLoader).bucket_vol)
		if v.is_flipped():
			info += " · umgekippt (Pause → Bergen)"
		entries.append({"text": str(v.def["name"]) + ("  ◄" if v == current else ""), "right": "%d m" % int(dist), "info": info})
	switch_menu.setup("Fahrzeug wählen", "%d Fahrzeuge" % world.vehicles.size(), entries, "Zurück", "mitte", 620.0)
	switch_menu.open(maxi(0, _switch_list.find(current)))


func _on_switch(i: int) -> void:
	if i >= 0 and i < _switch_list.size():
		_take_control(world.vehicles.find(_switch_list[i]))
	_close_overlay()


func _on_tablet(kind: String, arg: String) -> void:
	match kind:
		"feld":
			var id := int(arg)
			var c := GGDefs.claim(id)
			if not c.is_empty() and not gs.owns_claim(id) and gs.pay(float(c["price"])):
				gs.claims[id] = true
				_sync_claims()
				audio.event("kauf")
				hud.message("Schürffeld „%s“ gekauft." % c["name"])
				tablet._render_map()
		"schalter":
			plant.switch_on = not plant.switch_on
		"automatik":
			plant.auto = not plant.auto
		"rinne":
			if plant.start_clean():
				hud.message("Rinne wird geleert …")
		"stufe":
			if plant.level < GGDefs.PLANTS.size():
				var nx := GGDefs.plant(plant.level + 1)
				if gs.pay(float(nx["price"])):
					plant.set_level(plant.level + 1)
					site.rebuild_plant()
					audio.event("kauf")
					hud.message("Neue Anlage: %s." % nx["name"])
		"ausbau":
			var u := GGDefs.upgrade(arg)
			if not u.is_empty() and not plant.has(arg) and gs.pay(float(u["price"])):
				plant.add_upgrade(arg)
				site.rebuild_plant()
				audio.event("kauf")
				hud.message("%s gebaut." % u["name"])
		"fahrzeug":
			var d := GGDefs.vehicle(arg)
			if not d.is_empty() and world.free_parking_count() > 0 and gs.pay(float(d["price"])):
				_deliver(arg)
				audio.event("kauf")
				hud.message("%s steht auf dem Betriebshof." % d["name"])
		"verkauf":
			var g := gs.gold_safe
			var amount := g * float(arg) if float(arg) <= 1.0 else minf(g, float(arg))
			var income := gs.sell_gold(amount)
			if income > 0.0:
				audio.event("kasse")
				hud.message("%s Gold verkauft: +%s" % [GGDefs.grams(amount), GGDefs.money(income)])
	tablet.refresh()


func _on_cleaned(grams: float) -> void:
	gs.gold_safe += grams
	if grams > 0.05:
		audio.event("gold")
		hud.message("Rinne geleert: %s Gold in den Tresor." % GGDefs.grams(grams))


func _on_plant_changed() -> void:
	if state == State.LOADING or state == State.TITLE:
		return
	if plant.blocked and float(_warn_t.get("halde", 0.0)) <= 0.0:
		_warn_t["halde"] = 20.0
		hud.message("Die Halde reicht bis an den Abwurf – Anlage steht. Mit Lader oder Raupe abtragen!")
		audio.event("alarm")
	if plant.sluice_full and float(_warn_t.get("rinne", 0.0)) <= 0.0:
		_warn_t["rinne"] = 30.0
		hud.message("Die Rinne ist voll – Gold geht in die Waschberge! Im Tablet leeren.")
		audio.event("alarm")


## Auflösung der 3D-Ansicht: Braucht die Grafik zu lange für 90 Bilder/s, wird sie in kleinen Schritten gesenkt und
## später wieder angehoben. Anzeigen und Menüs bleiben scharf.
func _adapt_resolution(delta: float) -> void:
	var vp := get_viewport()
	_gpu_ms = lerpf(_gpu_ms, RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()), 0.05)
	_scale_t += delta
	if _scale_t < 1.0 or _gpu_ms <= 0.0:
		return
	_scale_t = 0.0
	if _gpu_ms > 10.2:
		vp.scaling_3d_scale = maxf(0.65, vp.scaling_3d_scale - 0.05)
	elif _gpu_ms < 7.8 and vp.scaling_3d_scale < 1.0:
		vp.scaling_3d_scale = minf(1.0, vp.scaling_3d_scale + 0.05)


func _reset_viewport() -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.scaling_3d_scale = 1.0
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), false)


func to_main_menu() -> void:
	get_tree().paused = false
	_reset_viewport()
	get_tree().change_scene_to_file(MAIN_MENU)


func _exit_tree() -> void:
	get_tree().paused = false
	_reset_viewport()
