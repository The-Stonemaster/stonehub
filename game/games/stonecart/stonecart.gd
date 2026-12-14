extends Node3D
## Stonecart – Kart-Rennspiel im Stil der Handheld-Kartrennen der 2000er: 8 Fahrer, 3 Karts, 4 Strecken,
## über 40 Items. Detaillierte Low-Poly-Umgebung, glatte Fahrbahn, detailreiche Fahrer.
## Beschreibung: spezifikation/stonecart.md (Projekt „Vibedeck“).
##
## Ablauf: Titelbild (Strecke im Vorbeiflug) → Spielmodus (Grand Prix, Einzelrennen, Zeitfahren, Rekorde,
## Steuerung, Hauptmenü) → Klasse → Fahrer → Kart → Strecke bzw. Pokal → Rennen → Ergebnis.
## Grand Prix: vier Rennen, Punkte 10-8-6-4-3-2-1-0, danach Podest mit Pokal und Wertung.
## Pause (Start): Weiter, Neu starten, Steuerung, Aufgeben.
## Aufbau: sk_race.gd Rennen · sk_kart.gd Fahrphysik · sk_items.gd Items · sk_ai.gd Gegner ·
##         sk_track*.gd / sk_path.gd / sk_world.gd Strecken · sk_*_view.gd / sk_scenery.gd / sk_props.gd Grafik ·
##         sk_hud.gd Anzeige · sk_menu.gd / sk_select.gd / sk_track_select.gd / sk_results.gd Menüs ·
##         sk_save.gd Fortschritt und Geister · sk_audio.gd Ton
## Rennlogik im festen Takt (90 Hz, _physics_process), Darstellung je Bild (weich dazwischen).

const MAIN_MENU := "res://main.tscn"
const MUSIC_TITLE := "music_stonecart_titel"
const FINISH_WAIT := 3.6
const TITLE_ENTRIES := [
	{"text": "Grand Prix", "info": "Vier Rennen um den Kiesel-Cup gegen sieben Gegner. Punkte für jeden Platz."},
	{"text": "Einzelrennen", "info": "Eine Strecke nach Wahl gegen sieben Gegner."},
	{"text": "Zeitfahren", "info": "Allein gegen die Uhr und den eigenen Geist. Drei Turbopilze."},
	{"text": "Rekorde", "info": "Bestzeiten und Pokale."},
	{"text": "Steuerung", "info": "Tasten und Fahrtechniken."},
	{"text": "Zurück zum Hauptmenü", "info": ""},
]

enum State { LOADING, TITLE, CLASS, SELECT, TRACK, RACE, PAUSE, HELP, RESULT, STANDINGS, PODIUM, RECORDS, AFTER }

var state := State.LOADING
var save: SKSave
var mode := "gp"                  ## gp, vs, tt
var class_id := "100"
var char_id := "magier"
var kart_id := "renner"
var track_id := "wiesen"
var cup_index := 0
var gp_points := {}               ## Kart-ID → Punkte
var gp_lineup: Array = []         ## feste Fahrer/Karts im Grand Prix
var last_gained := {}

var world_root: Node3D
var track: SKTrack
var track_view: SKTrackView
var built_key := ""
var race: SKRace
var race_view: SKRaceView
var cam: SKCamera
var fx: SKFx
var hud: SKHud
var audio: SKAudio
var finish_t := -1.0
var anim_t := 0.0

var ui: Control
var loading: Control
var title_root: Control
var title_menu: SKMenu
var class_menu: SKMenu
var pause_menu: SKMenu
var after_menu: SKMenu
var select: SKSelect
var track_select: SKTrackSelect
var results: SKResults
var help: SKHelp
var records: SKRecords
var podium: SKShowroom
var podium_root: Control
var help_from := State.TITLE
var _test_mode := false
var player_input := true          ## Tests setzen das auf false und steuern das Kart selbst
var auto_step := true             ## Tests rufen step_race() selbst auf
var _old_ghost: SKGhost


func _ready() -> void:
	OS.low_processor_usage_mode = false  # im Spiel wird jedes Bild gezeichnet (V-Sync begrenzt)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().msaa_3d = Viewport.MSAA_2X
	StonehubInput.ensure_menu_actions()
	setup_input()
	save = SKSave.load_progress()
	char_id = str(save.auswahl.get("fahrer", "magier"))
	kart_id = str(save.auswahl.get("kart", "renner"))
	class_id = str(save.auswahl.get("klasse", "100"))
	if SKDefs.char_def(char_id)["id"] != char_id:
		char_id = "magier"
	if SKDefs.kart_def(kart_id)["id"] != kart_id:
		kart_id = "renner"
	if class_id == "spiegel" and not save.mirror_unlocked() or SKDefs.class_def(class_id)["id"] != class_id:
		class_id = "100"
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	_build_ui()
	loading = _make_loading()
	ui.add_child(loading)
	if not _test_mode:
		StonehubSound.music(MUSIC_TITLE, 1.0)
		await get_tree().process_frame
		await get_tree().process_frame
		await SKIcons.render_all(self)
	_build_world("wiesen", false)
	_show_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_store_selection()


static func setup_input() -> void:
	var I := StonehubInput
	I.add("sk_gas", [I.key(KEY_W), I.joy_button(JOY_BUTTON_A), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.3)
	I.add("sk_brake", [I.key(KEY_S), I.joy_button(JOY_BUTTON_B), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.3)
	I.add("sk_left", [I.key(KEY_A), I.key(KEY_LEFT), I.joy_axis(JOY_AXIS_LEFT_X, -1.0), I.joy_button(JOY_BUTTON_DPAD_LEFT)], 0.15)
	I.add("sk_right", [I.key(KEY_D), I.key(KEY_RIGHT), I.joy_axis(JOY_AXIS_LEFT_X, 1.0), I.joy_button(JOY_BUTTON_DPAD_RIGHT)], 0.15)
	I.add("sk_up", [I.key(KEY_UP), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0), I.joy_button(JOY_BUTTON_DPAD_UP)], 0.5)
	I.add("sk_down", [I.key(KEY_DOWN), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0), I.joy_button(JOY_BUTTON_DPAD_DOWN)], 0.5)
	I.add("sk_drift", [I.key(KEY_SPACE), I.key(KEY_SHIFT), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("sk_item", [I.key(KEY_E), I.key(KEY_CTRL), I.joy_button(JOY_BUTTON_LEFT_SHOULDER), I.joy_button(JOY_BUTTON_X)])
	I.add("sk_look", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_Y)])
	I.add("sk_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# --- Oberfläche --------------------------------------------------------------------------------------------

func _make_loading() -> Control:
	var root := ColorRect.new()
	root.color = StonehubStyle.BG_TOP
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var logo := _logo(Vector2(640, 300), 10.0, true)
	root.add_child(logo)
	var s := SKUi.label("Strecke wird aufgebaut …", 22, SKUi.DIM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SKUi.place(root, s, Vector2(0, 420), Vector2(1280, 40))
	s.name = "Text"
	return root


func _show_loading(text: String) -> void:
	(loading.get_node("Text") as Label).text = text
	loading.visible = true
	ui.move_child(loading, ui.get_child_count() - 1)


## Schriftzug: schräge Pixelschrift mit Schatten und Zielflaggen-Band.
func _logo(center: Vector2, px: float, centered: bool) -> Node2D:
	var n := Node2D.new()
	n.position = center
	var w := PixelFont.text_width("STONECART") * px
	var x0 := -w / 2.0 if centered else 0.0
	var band := _LogoBand.new()
	band.rect = Rect2(x0 - px * 2.0, px * 8.5, w + px * 4.0, px * 1.6)
	n.add_child(band)
	var back := SKUi.pixel("STONECART", px, Color(0.55, 0.16, 0.06))
	back.position = Vector2(x0 + px * 0.8, px * 0.8)
	back.skew = -0.22
	back.shadow = false
	n.add_child(back)
	var front := SKUi.pixel("STONECART", px, SKUi.ACCENT)
	front.position = Vector2(x0, 0)
	front.skew = -0.22
	front.shadow = false
	n.add_child(front)
	var hi := SKUi.pixel("STONECART", px, Color(1.0, 0.92, 0.55, 0.85))
	hi.position = Vector2(x0, 0)
	hi.skew = -0.22
	hi.shadow = false
	hi.scale = Vector2(1.0, 0.45)
	n.add_child(hi)
	return n


class _LogoBand extends Node2D:
	var rect := Rect2()

	func _draw() -> void:
		SKUi.draw_checker(self, rect, rect.size.y / 2.0, Color(1, 1, 1, 0.92), Color(0.05, 0.05, 0.1, 0.92))


func _build_ui() -> void:
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title_root)
	title_root.add_child(_logo(Vector2(70, 70), 11.0, false))
	var sub := SKUi.label("%s · 8 Fahrer · 4 Strecken" % SKDefs.CUP_NAME, 22, SKUi.TEXT, 5)
	SKUi.place(title_root, sub, Vector2(76, 196))
	title_menu = SKMenu.new()
	ui.add_child(title_menu)
	title_menu.setup("Spielmodus", "", TITLE_ENTRIES, "Hauptmenü", "links", 520.0)
	title_menu.chosen.connect(_on_title)
	title_menu.back.connect(to_main_menu)
	class_menu = SKMenu.new()
	ui.add_child(class_menu)
	class_menu.chosen.connect(_on_class)
	class_menu.back.connect(_show_title)
	select = SKSelect.new()
	ui.add_child(select)
	select.setup()
	select.chosen.connect(_on_select)
	select.back.connect(_on_select_back)
	track_select = SKTrackSelect.new()
	ui.add_child(track_select)
	track_select.setup()
	track_select.chosen.connect(_on_track)
	track_select.back.connect(_on_track_back)
	results = SKResults.new()
	ui.add_child(results)
	results.visible = false
	after_menu = SKMenu.new()
	ui.add_child(after_menu)
	after_menu.chosen.connect(_on_after)
	podium_root = Control.new()
	podium_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	podium_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	podium_root.visible = false
	ui.add_child(podium_root)
	pause_menu = SKMenu.new()
	ui.add_child(pause_menu)
	pause_menu.setup("Pause", "", ["Weiter", "Neu starten", "Steuerung", "Aufgeben"], "Weiter")
	pause_menu.chosen.connect(_on_pause)
	pause_menu.back.connect(resume)
	help = SKHelp.new()
	ui.add_child(help)
	help.setup()
	help.back.connect(_close_help)
	records = SKRecords.new()
	ui.add_child(records)
	records.setup()
	records.back.connect(_close_records)


func _hide_all() -> void:
	title_root.visible = false
	for m: SKMenu in [title_menu, class_menu, pause_menu, after_menu]:
		m.close()
	select.close()
	track_select.close()
	help.close()
	records.close()
	results.visible = false
	podium_root.visible = false


# --- Welt ----------------------------------------------------------------------------------------------------

## Baut Strecke, Umgebung und Licht (wiederverwendet, wenn schon gebaut).
func _build_world(tid: String, mirror: bool) -> void:
	var key := "%s_%s" % [tid, mirror]
	_clear_race()
	if key == built_key and world_root != null:
		return
	if world_root != null:
		world_root.queue_free()
	world_root = Node3D.new()
	world_root.name = "Welt"
	add_child(world_root)
	track = SKTrack.new()
	track.build(tid, mirror)
	track_view = SKTrackView.new()
	world_root.add_child(track_view)
	track_view.build(track)
	SKEnv.make(world_root, track_view.theme, track.def["sun"])
	built_key = key
	if cam == null:
		cam = SKCamera.new()
		add_child(cam)
	cam.track = track
	cam.make_current()
	if fx == null:
		fx = SKFx.new()
		add_child(fx)
	fx.cam = cam


func _clear_race() -> void:
	if race != null:
		race.queue_free()
		race = null
	if race_view != null:
		race_view.queue_free()
		race_view = null
	if hud != null:
		hud.queue_free()
		hud = null
	if audio != null:
		audio.stop()
		audio.queue_free()
		audio = null
	if cam != null:
		cam.view = null
		cam.mode = SKCamera.Mode.FLY


# --- Titel und Menüs -----------------------------------------------------------------------------------------

func _show_title() -> void:
	_clear_race()
	_hide_all()
	state = State.TITLE
	loading.visible = false
	title_root.visible = true
	cam.mode = SKCamera.Mode.FLY
	cam.t = 0.0
	cam.make_current()
	title_menu.open(_title_index())
	StonehubSound.music(MUSIC_TITLE, 0.6)


func _title_index() -> int:
	return {"gp": 0, "vs": 1, "tt": 2}.get(mode, 0)


func _on_title(i: int) -> void:
	match i:
		0, 1:
			mode = "gp" if i == 0 else "vs"
			_open_class()
		2:
			mode = "tt"
			_open_select("fahrer")
		3:
			_hide_all()
			state = State.RECORDS
			records.open(save)
		4:
			_open_help(State.TITLE)
		5:
			to_main_menu()


func _open_class() -> void:
	_hide_all()
	state = State.CLASS
	var entries: Array = []
	var start := 1
	for i in SKDefs.CLASSES.size():
		var c: Dictionary = SKDefs.CLASSES[i]
		var e := {"text": str(c["name"]), "info": ""}
		match str(c["id"]):
			"50":
				e["info"] = "Gemütlich – zum Kennenlernen der Strecken."
			"100":
				e["info"] = "Flott – die Gegner fahren ernsthaft."
			"150":
				e["info"] = "Volles Tempo – Gegner ohne Gnade."
			"spiegel":
				e["info"] = "150 ccm auf gespiegelten Strecken."
				if not save.mirror_unlocked():
					e["text"] = "Spiegel (gesperrt)"
					e["info"] = "Gold im 150-ccm-Pokal schaltet die Spiegel-Klasse frei."
					e["disabled"] = true
		var p: Dictionary = save.pokale.get(str(c["id"]), {})
		if mode == "gp" and not p.is_empty():
			e["text"] = "%s   ·   %s" % [e["text"], str(p["pokal"]).capitalize()]
		entries.append(e)
		if c["id"] == class_id:
			start = i
	class_menu.setup("Klasse", "Grand Prix · %s" % SKDefs.CUP_NAME if mode == "gp" else "Einzelrennen", entries, "Zurück")
	class_menu.open(start)


func _on_class(i: int) -> void:
	class_id = str(SKDefs.CLASSES[i]["id"])
	_open_select("fahrer")


func _mode_name() -> String:
	return {"gp": "Grand Prix", "vs": "Einzelrennen", "tt": "Zeitfahren"}[mode]


func _open_select(what: String) -> void:
	_hide_all()
	state = State.SELECT
	var sub := _mode_name()
	if mode != "tt":
		sub += " · " + str(SKDefs.class_def(class_id)["name"])
	select.open(what, sub, char_id, kart_id)


func _on_select(id: String) -> void:
	if select.mode == "fahrer":
		char_id = id
		_open_select("kart")
	else:
		kart_id = id
		_store_selection()
		if mode == "gp":
			_hide_all()
			state = State.TRACK
			track_select.open("pokal", SKDefs.CUP_NAME, "Grand Prix · %s · vier Rennen" % SKDefs.class_def(class_id)["name"], save)
		else:
			_open_track_select()


func _open_track_select() -> void:
	_hide_all()
	state = State.TRACK
	var sub := _mode_name() + ("" if mode == "tt" else " · " + str(SKDefs.class_def(class_id)["name"]))
	track_select.open("wahl", "Strecke wählen", sub, save if mode == "tt" else null, track_id)


func _on_select_back() -> void:
	if select.mode == "kart":
		_open_select("fahrer")
	elif mode == "tt":
		_show_title()
	else:
		_open_class()


func _on_track(tid: String) -> void:
	if mode == "gp":
		_start_gp()
	else:
		track_id = tid
		start_race()


func _on_track_back() -> void:
	_open_select("kart")


func _open_help(from: State) -> void:
	help_from = from
	_hide_all()
	state = State.HELP
	help.open()


func _close_help() -> void:
	help.close()
	if help_from == State.PAUSE:
		state = State.PAUSE
		pause_menu.open(2)
	else:
		_show_title()


func _close_records() -> void:
	records.close()
	_show_title()


func _store_selection() -> void:
	save.auswahl["fahrer"] = char_id
	save.auswahl["kart"] = kart_id
	save.auswahl["klasse"] = class_id
	save.save()


# --- Rennen ----------------------------------------------------------------------------------------------

func _start_gp() -> void:
	cup_index = 0
	gp_points.clear()
	gp_lineup = _lineup(17)
	for i in gp_lineup.size():
		gp_points[i] = 0
	track_id = SKDefs.TRACK_ORDER[0]
	start_race()


## Spieler und sieben Gegner (alle anderen Fahrer, Karts gemischt). Kart-ID = Index in dieser Liste.
func _lineup(seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + hash(char_id)
	var out: Array = [{"char": char_id, "kart": kart_id, "player": true}]
	for c: Dictionary in SKDefs.CHARS:
		if c["id"] == char_id:
			continue
		var w := str(c["weight"])
		var k := "renner"
		var r := rng.randf()
		if w == "leicht":
			k = "flitzer" if r < 0.6 else "renner"
		elif w == "schwer":
			k = "brecher" if r < 0.6 else "renner"
		else:
			k = ["flitzer", "renner", "brecher"][rng.randi() % 3]
		out.append({"char": str(c["id"]), "kart": k, "player": false})
	return out


## Startaufstellung als Liste von Einträgen (Index 0 = vorn).
func _grid() -> Array:
	if mode == "tt":
		return [{"char": char_id, "kart": kart_id, "player": true}]
	var base: Array = gp_lineup if mode == "gp" else _lineup(int(Time.get_ticks_msec()))
	var order: Array = []
	if mode == "gp" and cup_index > 0:
		# nach Gesamtwertung: Führender vorn
		var ids: Array = range(base.size())
		ids.sort_custom(func(a: int, b: int) -> bool:
			return int(gp_points[a]) > int(gp_points[b]) if int(gp_points[a]) != int(gp_points[b]) else a < b)
		for i in ids:
			order.append(base[i])
	else:
		# erstes Rennen: Spieler hinten
		for i in range(1, base.size()):
			order.append(base[i])
		order.append(base[0])
	return order


func start_race() -> void:
	_hide_all()
	finish_t = -1.0
	var mirror := class_id == "spiegel" and mode != "tt"
	if "%s_%s" % [track_id, mirror] != built_key:
		_show_loading("Strecke wird aufgebaut …")
		if not _test_mode:
			await get_tree().process_frame
			await get_tree().process_frame
	_build_world(track_id, mirror)
	loading.visible = false
	race = SKRace.new()
	race.auto_step = false
	add_child(race)
	var entries := _grid()
	race.setup(track, entries, mode, "150" if mode == "tt" else class_id, int(Time.get_ticks_usec() % 100000))
	if mode == "tt":
		_old_ghost = SKSave.load_ghost(track_id)
		race.ghost_play = _old_ghost
		race.ghost_rec.char_id = char_id
		race.ghost_rec.kart_id = kart_id
	race_view = SKRaceView.new()
	add_child(race_view)
	race_view.setup(race, cam, fx)
	race_view.event_sink = _on_event
	cam.view = race_view.player_view
	cam.mode = SKCamera.Mode.INTRO
	cam.t = 0.0
	hud = SKHud.new()
	ui.add_child(hud)
	ui.move_child(hud, 0)
	hud.setup(race)
	if mode == "tt":
		var r := save.record(track_id)
		hud.record_text = "Bestzeit %s" % SKUi.fmt_time(float(r.get("zeit", 0.0))) if not r.is_empty() else ""
	audio = SKAudio.new()
	add_child(audio)
	audio.setup(race, cam, str(track.def["music"]))
	audio.start()
	audio.music_track()
	state = State.RACE


func _gp_kart_index(k: SKKart) -> int:
	for i in gp_lineup.size():
		if gp_lineup[i]["char"] == k.char_id:
			return i
	return 0


func _physics_process(delta: float) -> void:
	if auto_step and race != null and state in [State.RACE, State.RESULT, State.STANDINGS, State.AFTER]:
		step_race(delta)


## Ein Takt des Rennens (Eingaben des Spielers übernehmen, Logik weiter).
func step_race(dt: float) -> void:
	var k := race.player
	if player_input and k != null and not k.finished:
		k.in_steer = Input.get_axis("sk_left", "sk_right")
		k.in_gas = Input.is_action_pressed("sk_gas")
		k.in_brake = Input.is_action_pressed("sk_brake")
		k.in_drift = Input.is_action_pressed("sk_drift")
		k.in_item = Input.is_action_pressed("sk_item")
		k.in_back = Input.is_action_pressed("sk_look")
		k.in_dir = 0
		if Input.is_action_pressed("sk_up"):
			k.in_dir = 1
		elif Input.is_action_pressed("sk_down"):
			k.in_dir = -1
	if race.phase == SKRace.Phase.INTRO:
		if cam.intro_done() or _test_mode:
			race.start_countdown()
			cam.mode = SKCamera.Mode.CHASE
			cam.snap()
		return
	race.step(dt)
	if finish_t >= 0.0:
		finish_t += dt
		if finish_t >= FINISH_WAIT:
			finish_t = -1.0
			_race_over()


func _process(delta: float) -> void:
	anim_t += delta
	if track_view != null:
		SKScenery.animate(track_view, anim_t)
	if state == State.RACE and Input.is_action_just_pressed("sk_pause") and race != null and race.phase != SKRace.Phase.INTRO \
			and finish_t < 0.0:
		pause()
		return
	if state == State.PAUSE and Input.is_action_just_pressed("sk_pause") and not pause_menu.just_opened():
		resume()
		return
	if cam != null:
		if race_view != null and state in [State.RACE, State.PAUSE, State.RESULT, State.STANDINGS, State.AFTER]:
			var frac := Engine.get_physics_interpolation_fraction() if state == State.RACE else 1.0
			if state != State.PAUSE:
				race_view.update(frac, delta)
				cam.look_back = race.player != null and race.player.in_back and not race.player.finished
				cam.update_view(delta)
		elif state != State.PAUSE:
			cam.update_view(delta)
	if hud != null and state == State.RACE:
		hud.update_hud(delta)
	if audio != null:
		if state == State.RACE:
			audio.update(delta)


func _on_event(e: Dictionary) -> void:
	if audio != null:
		audio.event(e)
	if hud == null or race == null:
		return
	var k: SKKart = e.get("kart", null)
	var mine := k != null and k == race.player
	match str(e["type"]):
		"item_ready":
			if mine:
				hud.item_ready(str(e["item"]))
		"lap":
			if mine:
				hud.show_lap(k.lap, k.lap_times[-1])
		"final_lap":
			if mine:
				hud.banner("LETZTE RUNDE!", SKUi.GOLD)
		"rocket":
			if mine:
				hud.note("Raketenstart!", SKUi.GREEN)
		"stall":
			if mine:
				hud.note("Abgesoffen!", SKUi.RED)
		"lightning":
			hud.flash()
		"steal":
			if mine:
				hud.note("Item geklaut!", SKUi.GOLD)
		"swap":
			if mine or e.get("other", null) == race.player:
				hud.note("Platztausch!", SKUi.BLUE)
		"finish":
			if mine:
				_player_finished()


func _player_finished() -> void:
	var k := race.player
	if k.lap_times.size() >= race.laps:
		hud.show_lap(race.laps, k.lap_times[-1])
	hud.banner("ZIEL!", SKUi.place_color(k.place) if mode != "tt" else SKUi.GOLD)
	cam.mode = SKCamera.Mode.FINISH
	cam.t = 0.0
	race_view.player_view.celebrate = k.place <= 3 or mode == "tt"
	finish_t = 0.0
	StonehubSound.stop_music(1.2)


func pause() -> void:
	state = State.PAUSE
	pause_menu.set_subtitle("%s · %s" % [_mode_name(), track.def["name"]])
	pause_menu.open(0)
	StonehubSound.dim_music(true)
	if audio != null:
		audio.stop()


func resume() -> void:
	pause_menu.close()
	state = State.RACE
	StonehubSound.dim_music(false)
	if audio != null:
		audio.start()


func _on_pause(i: int) -> void:
	match i:
		0:
			resume()
		1:
			pause_menu.close()
			StonehubSound.dim_music(false)
			start_race()
		2:
			pause_menu.close()
			_open_help(State.PAUSE)
		3:
			pause_menu.close()
			StonehubSound.dim_music(false)
			_show_title()


# --- Nach dem Rennen -------------------------------------------------------------------------------------

func _race_over() -> void:
	race.estimate_rest()
	if audio != null:
		audio.stop()
	if hud != null:
		hud.visible = false
	cam.mode = SKCamera.Mode.ORBIT
	StonehubSound.music("music_stonecart_ziel", 0.4)
	_hide_all()
	match mode:
		"tt":
			_tt_result()
		"vs":
			state = State.RESULT
			results.show_race(race, "Ergebnis", "Einzelrennen · %s · %s" % [track.def["name"], SKDefs.class_def(class_id)["name"]])
			results.visible = true
			_open_after(["Nochmal", "Andere Strecke", "Fahrer wechseln", "Zum Spielmenü"])
		"gp":
			last_gained.clear()
			for k in race.order:
				last_gained[k.id] = SKDefs.POINTS[k.place - 1]
			state = State.RESULT
			results.show_race(race, "Rennen %d von 4" % (cup_index + 1), "%s · %s · %s" % [SKDefs.CUP_NAME, track.def["name"],
				SKDefs.class_def(class_id)["name"]], last_gained)
			results.visible = true
			_open_after(["Weiter"], "")


func _tt_result() -> void:
	var k := race.player
	var best_lap := INF
	for lt in k.lap_times:
		best_lap = minf(best_lap, lt)
	var old := float(save.record(track_id).get("zeit", 0.0))
	var rec := save.submit_time(track_id, k.finish_time, best_lap if is_finite(best_lap) else 0.0, char_id, kart_id)
	save.save()
	if bool(rec["zeit"]) and race.ghost_rec != null:
		race.ghost_rec.total = k.finish_time
		SKSave.save_ghost(track_id, race.ghost_rec)
	state = State.RESULT
	results.show_time_trial(race, "Zeitfahren", rec, old)
	results.visible = true
	_open_after(["Nochmal", "Andere Strecke", "Fahrer wechseln", "Zum Spielmenü"])


func _open_after(items: Array, back_hint := "") -> void:
	after_menu.setup("Wie weiter?", "", items, back_hint, "rechts", 420.0)
	after_menu.open(0)
	if state == State.RESULT and mode != "gp":
		state = State.AFTER


func _on_after(i: int) -> void:
	if mode == "gp":
		_gp_next()
		return
	match i:
		0:
			start_race()
		1:
			_open_track_select()
		2:
			_open_select("fahrer")
		3:
			_show_title()


## Grand Prix: Ergebnis → Gesamtwertung → nächstes Rennen bzw. Podest.
func _gp_next() -> void:
	if state == State.RESULT:
		var before := {}
		var after := {}
		for k in race.karts:
			var gi := _gp_kart_index(k)
			before[k.id] = int(gp_points[gi])
			gp_points[gi] = int(gp_points[gi]) + int(last_gained.get(k.id, 0))
			after[k.id] = int(gp_points[gi])
		_hide_all()
		state = State.STANDINGS
		results.show_standings(race, "Gesamtwertung", "%s · nach Rennen %d von 4" % [SKDefs.CUP_NAME, cup_index + 1], before, after)
		results.visible = true
		after_menu.setup("Wie weiter?", "", ["Nächstes Rennen" if cup_index < 3 else "Siegerehrung"], "", "rechts", 420.0)
		after_menu.open(0)
	elif state == State.STANDINGS:
		if cup_index < 3:
			cup_index += 1
			track_id = SKDefs.TRACK_ORDER[cup_index]
			start_race()
		else:
			_podium()
	elif state == State.PODIUM:
		_show_title()


func gp_place_of_player() -> int:
	var mine := int(gp_points[0])
	var place := 1
	for i in gp_points:
		if i != 0 and int(gp_points[i]) > mine:
			place += 1
	return place


func _podium() -> void:
	_hide_all()
	_clear_race()
	state = State.PODIUM
	var ids: Array = gp_points.keys()
	ids.sort_custom(func(a: int, b: int) -> bool:
		return int(gp_points[a]) > int(gp_points[b]) if int(gp_points[a]) != int(gp_points[b]) else a < b)
	var place := gp_place_of_player()
	var trophy := SKSave.trophy_for(place)
	var points := int(gp_points[0])
	var rank := SKSave.rank_for(points)
	if trophy != "":
		save.submit_cup(class_id, trophy, rank, points)
		save.save()
	for c in podium_root.get_children():
		c.queue_free()
	podium_root.add_child(SKUi.dim_rect(0.55))
	podium = SKShowroom.new()
	podium.setup(Vector2i(1280, 640))
	SKUi.place(podium_root, podium, Vector2(0, 40), Vector2(1280, 640))
	var top: Array = []
	for i in mini(3, ids.size()):
		var e: Dictionary = gp_lineup[ids[i]]
		top.append([e["char"], e["kart"]])
	podium.show_podium(top, ("pokal_" + trophy) if trophy != "" else "")
	var title := "%s · %s" % [SKDefs.CUP_NAME, SKDefs.class_def(class_id)["name"]]
	SKUi.place(podium_root, SKUi.label(title, 30, SKUi.TEXT, 6), Vector2(44, 24))
	var line := "Platz %d mit %d Punkten" % [place, points]
	if trophy != "":
		line += "  ·  Pokal: %s  ·  Wertung: %s" % [trophy.capitalize(), rank]
	else:
		line += "  ·  diesmal kein Pokal"
	var res := SKUi.label(line, 24, SKUi.place_color(place), 5)
	SKUi.place(podium_root, res, Vector2(44, 70))
	if trophy == "gold" and class_id == "150":
		SKUi.place(podium_root, SKUi.label("Die Spiegel-Klasse ist frei!", 24, SKUi.GREEN, 5), Vector2(44, 108))
	podium_root.visible = true
	StonehubSound.music("music_stonecart_pokal", 0.4)
	after_menu.setup("Geschafft!", "", ["Zum Spielmenü"], "", "rechts", 380.0)
	ui.move_child(after_menu, ui.get_child_count() - 1)
	after_menu.open(0)


func to_main_menu() -> void:
	_store_selection()
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_tree().change_scene_to_file(MAIN_MENU)


func _exit_tree() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
