extends Node
## Orbitwerk – Aufbauspiel vom ersten Sondenstart bis zur Dyson-Sphäre. Kernprinzip ISRU: Rohstoffe werden
## vor Ort abgebaut und verarbeitet, statt teuer von der Erde gestartet zu werden – jede Stufe macht das
## Spiel schneller. Prestige: „Neues Sonnensystem“ mit dauerhaften Technologien. Drei Spielstände mit
## Offline-Ertrag.
##
## Ablauf: Titelbild (Weiterspielen, Neues Spiel, Laden, Steuerung, Hauptmenü) → Spielstand → Karte.
## Karte: LB/RB wechselt den Himmelskörper, Steuerkreuz/Stick wählt den Bauplatz, A baut / öffnet das
## Gebäudemenü (Ausbauen, Starten, Abreißen), X reißt ab, Y schaltet die Systemansicht, Select öffnet die
## Übersicht (Missionen, Technologien, Statistik), Start die Pause.
## Aufbau: ow_game.gd Spiellogik · ow_defs.gd Daten · ow_save.gd Spielstände · ow_map.gd Karte ·
##         ow_panel.gd Infotafel · ow_hud.gd Leiste, Mission, Einblendungen · ow_overview.gd Übersicht ·
##         ow_help.gd Steuerung · ow_menu.gd / ow_ui.gd Menüs · ow_logo.gd Schriftzug
## Spiellogik im festen Takt (90 Hz, _physics_process – genau ein Takt je Physiktakt), Darstellung je Bild.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_orbitwerk"
const AUTOSAVE := 30.0
const INPUT_BLOCK := 0.2
const REPEAT_DELAY := 0.32
const REPEAT_RATE := 0.1
const HOLD_DELAY := 0.4
const HOLD_RATE := 0.11
const SLEEP_GAP := 5.0            ## Lücke der Uhr (Ruhezustand), ab der Offline-Ertrag angerechnet wird
const MENU_RECT := Rect2(896, 400, 368, 290)
const BODY_ORDER: Array[String] = ["erde", "mond", "werft", "ceres", "vesta", "psyche", "helios", "sonne"]

enum State { TITLE, SLOTS, HELP, PLAY, PAUSE, OVERVIEW, CONFIRM, BUILD, ACTIONS }

var state := State.TITLE
var game: OWGame
var slot := 0
var meta := {}
var auto_step := true             ## Tests rufen den Takt selbst auf

var ui: CanvasLayer
var map: OWMap
var play_root: Control
var panel: OWPanel
var hud: OWHud
var footer: Control
var title_root: Control
var title_map: OWMap
var title_menu: OWMenu
var title_info: Label
var title_info_panel: Panel
var slots_menu: OWMenu
var slots_mode := ""
var pause_menu: OWMenu
var confirm_menu: OWMenu
var build_menu: OWMenu
var action_menu: OWMenu
var overview: OWOverview
var help: OWHelp
var confirm_action := ""
var confirm_slot := 0
var confirm_from := State.SLOTS
var help_from := State.TITLE

var build_keys: Array[String] = []
var action_keys: Array[String] = []
var last_slot := {}
var autosave_t := 0.0
var input_block := 0.0
var _last_unix := 0.0
var _dir := Vector2i.ZERO
var _dir_t := 0.0
var _dir_next := 0.0
var _hold := 0.0
var _hold_next := 0.0
var _footer_key := ""
var _pause_frame := -1
var _seg_sound_t := 0.0
var _last_touch_ms := -1000


func _ready() -> void:
	OS.low_processor_usage_mode = false
	StonehubInput.ensure_menu_actions()
	_setup_input()
	OWDefs.ensure()
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	map = OWMap.new()
	ui.add_child(map)
	_build_play()
	_build_title()
	_build_menus()
	overview = OWOverview.new()
	ui.add_child(overview)
	overview.closed.connect(_close_overview)
	overview.prestige_requested.connect(_ask_prestige)
	overview.tech_bought.connect(_on_tech)
	help = OWHelp.new()
	help.setup()
	ui.add_child(help)
	ui.add_child(confirm_menu)  # über der Übersicht
	_show_title()
	StonehubSound.music(MUSIC)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()


func _setup_input() -> void:
	var I := StonehubInput
	I.add("ow_a", [I.key(KEY_SPACE), I.key(KEY_ENTER), I.key(KEY_KP_ENTER), I.joy_button(JOY_BUTTON_A)])
	I.add("ow_b", [I.key(KEY_BACKSPACE), I.joy_button(JOY_BUTTON_B)])
	I.add("ow_x", [I.key(KEY_X), I.joy_button(JOY_BUTTON_X)])
	I.add("ow_y", [I.key(KEY_G), I.joy_button(JOY_BUTTON_Y)])
	I.add("ow_lb", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("ow_rb", [I.key(KEY_E), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("ow_select", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_BACK)])
	I.add("ow_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# --- Aufbau --------------------------------------------------------------------------------

func _build_play() -> void:
	play_root = Control.new()
	play_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(play_root)
	panel = OWPanel.new()
	play_root.add_child(panel)
	hud = OWHud.new()
	play_root.add_child(hud)
	footer = Control.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.position = Vector2(24, 748)
	play_root.add_child(footer)


func _build_title() -> void:
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title_root)
	title_map = OWMap.new()
	title_map.demo = true
	title_map.center = Vector2(930, 330)
	title_map.game = _demo_game()
	title_root.add_child(title_map)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.position = Vector2(0, 0)
	shade.size = Vector2(640, 800)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(shade)
	var logo := OWLogo.new()
	logo.position = Vector2(80, 70)
	title_root.add_child(logo)
	var sub := OWUi.label("Vom ersten Sondenstart zur Dyson-Sphäre", 20, OWUi.DIM)
	OWUi.place(title_root, sub, Vector2(82, 186))
	title_menu = OWMenu.new()
	title_root.add_child(title_menu)
	title_menu.setup("", "", ["Neues Spiel"], [["A", "Auswählen"], ["B", "Hauptmenü"]], Rect2(80, 250, 500, 380), 0.0)
	title_menu.chosen.connect(_on_title_chosen)
	title_menu.back.connect(_to_main_menu)
	title_menu.moved.connect(func(_i): _update_title_info())
	title_info_panel = OWUi.panel()
	OWUi.place(title_root, title_info_panel, Vector2(680, 560), Vector2(540, 170))
	title_info = OWUi.label("", 18)
	title_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	OWUi.place(title_root, title_info, Vector2(704, 576), Vector2(492, 140))


## Ein ausgebautes System als Kulisse für das Titelbild
func _demo_game() -> OWGame:
	var g := OWGame.create()
	for bd in OWDefs.BODIES:
		g.opened[bd["key"]] = true
	g.stations = {"werft": true, "helios": true}
	for k in OWDefs.ASTEROIDS:
		g.slots[k][0] = {"b": "dock", "lvl": 3, "p": 0.0}
		g.status[k][0] = {"f": 1.0, "why": ""}
	g.segments = 760
	g.flights.append({"typ": "sonde", "ziel": "guertel", "t": 9.0, "dauer": 22.0, "menge": 0.0})
	g.flights.append({"typ": "fracht", "ziel": "fracht", "t": 3.0, "dauer": 7.0, "menge": 60.0})
	return g


func _build_menus() -> void:
	slots_menu = OWMenu.new()
	ui.add_child(slots_menu)
	slots_menu.setup("Spielstand", "", ["Slot 1", "Slot 2", "Slot 3"], [["A", "Auswählen"], ["X", "Löschen"], ["B", "Zurück"]],
		Rect2(220, 200, 840, 420))
	slots_menu.chosen.connect(_on_slot_chosen)
	slots_menu.back.connect(_on_slots_back)
	pause_menu = OWMenu.new()
	ui.add_child(pause_menu)
	pause_menu.setup("Pause", "", ["Weiter", "Übersicht", "Steuerung", "Zurück zum Titelbild", "Zurück zum Hauptmenü"],
		[["A", "Auswählen"], ["B", "Weiter"]])
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(_resume)
	confirm_menu = OWMenu.new()
	confirm_menu.setup("Sicher?", "", ["Nein", "Ja"], [["A", "Auswählen"], ["B", "Abbrechen"]], Rect2(290, 250, 700, 330))
	confirm_menu.chosen.connect(_on_confirm)
	confirm_menu.back.connect(func(): _on_confirm(0))
	build_menu = OWMenu.new()
	build_menu.row_h = 42.0
	build_menu.font_size = 20
	build_menu.value_size = 16
	play_root.add_child(build_menu)
	build_menu.setup("", "", [""], [], MENU_RECT, 0.0)
	build_menu.chosen.connect(_on_build_chosen)
	build_menu.back.connect(_close_submenu)
	build_menu.moved.connect(func(_i): _build_preview())
	action_menu = OWMenu.new()
	action_menu.row_h = 42.0
	action_menu.font_size = 20
	action_menu.value_size = 16
	play_root.add_child(action_menu)
	action_menu.setup("", "", [""], [], MENU_RECT, 0.0)
	action_menu.chosen.connect(_on_action_chosen)
	action_menu.back.connect(_close_submenu)


# --- Titelbild -----------------------------------------------------------------------------

func _title_entries() -> Array:
	var e := []
	if OWSave.newest_slot() > 0:
		e.append("Weiterspielen")
	e.append("Neues Spiel")
	for s in OWSave.list_slots():
		if s["exists"]:
			e.append("Laden")
			break
	e.append("Steuerung")
	e.append("Zurück zum Hauptmenü")
	return e


func _show_title() -> void:
	state = State.TITLE
	_close_overlays()
	play_root.visible = false
	map.visible = false
	title_root.visible = true
	title_info_panel.visible = true
	title_info.visible = true
	title_menu.set_items(_title_entries())
	title_menu.open(0)
	_update_title_info()


func _update_title_info() -> void:
	var item := str(title_menu.items[title_menu.index]) if title_menu.items.size() > 0 else ""
	match item:
		"Weiterspielen":
			var s := OWSave.newest_slot()
			var e: Dictionary = OWSave.list_slots()[s - 1]
			title_info.text = "Slot %d · %s\n%s\n\nGespeichert mit Stonehub %s" % [s, e["name"], _slot_progress(e), e["spielversion"]]
		"Neues Spiel":
			title_info.text = "Raketen von der Erde sind teuer. Baue auf dem Mond, im Asteroidengürtel und im All selbst ab – jede Stufe macht dich schneller. Am Ende: eine Sphäre um die Sonne."
		"Laden":
			title_info.text = "Einen der drei Spielstände laden. Was im All läuft, arbeitet auch weiter, wenn das Spiel ruht."
		"Steuerung":
			title_info.text = "Alle Tasten auf einen Blick – am Steam Deck, am Touchscreen und an der Tastatur."
		_:
			title_info.text = "Zurück ins Stonehub-Hauptmenü."


func _slot_progress(e: Dictionary) -> String:
	var t := "System %d (%s) · " % [int(e["system"]), OWDefs.system_name(int(e["system"]))]
	var m := int(e["mission"])
	if m >= OWDefs.MISSIONS.size():
		t += "alle Missionen erfüllt"
	else:
		t += "Mission %d: %s" % [m + 1, OWDefs.MISSIONS[m]["name"]]
	if float(e["dyson"]) > 0.0:
		t += " · Sphäre %s" % OWDefs.pct(float(e["dyson"]))
	return t


func _on_title_chosen(i: int) -> void:
	match str(title_menu.items[i]):
		"Weiterspielen":
			_load_slot(OWSave.newest_slot())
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
	if mode == "neu":
		for e in OWSave.list_slots():
			if not e["exists"]:
				start = int(e["slot"]) - 1
				break
	else:
		start = maxi(0, OWSave.newest_slot() - 1)
	slots_menu.open(start)


func _refresh_slots() -> void:
	var names := []
	var vals := []
	for e in OWSave.list_slots():
		names.append("Slot %d  ·  %s" % [e["slot"], e["name"]])
		var v := ""
		if e["ok"]:
			v = "System %d · M%d" % [int(e["system"]), mini(int(e["mission"]) + 1, OWDefs.MISSIONS.size())]
			if float(e["dyson"]) > 0.0:
				v += " · %s" % OWDefs.pct(float(e["dyson"]))
		vals.append(v)
	slots_menu.set_items(names, vals)
	slots_menu.set_title("Neues Spiel" if slots_mode == "neu" else "Laden",
		"Wähle einen Platz für das neue Programm" if slots_mode == "neu" else "Welcher Spielstand?")


func _on_slot_chosen(i: int) -> void:
	var s := i + 1
	var e: Dictionary = OWSave.list_slots()[i]
	if slots_mode == "neu":
		if e["exists"]:
			_confirm("ueberschreiben", s, "Slot %d überschreiben?" % s, "Der Spielstand vom %s wird endgültig ersetzt." % e["name"])
		else:
			slots_menu.close()
			_new_game(s)
	else:
		if e["ok"]:
			slots_menu.close()
			_load_slot(s)
		else:
			StonehubSound.play("ow_error", -4.0)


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
	confirm_from = state
	# derselbe Tastendruck soll nicht auch die Liste darunter bedienen
	for m in [slots_menu, action_menu, build_menu]:
		m.active = false
	overview.active = false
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
				OWSave.delete_slot(confirm_slot)
				StonehubSound.play("ow_demolish", -6.0)
				_refresh_slots()
			slots_menu.open(slots_menu.index)
		"abreissen":
			state = confirm_from
			if yes:
				demolish(map.selected, map.slot)
			if confirm_from == State.ACTIONS:
				if game.slots[map.selected][map.slot]["b"] == "":
					_close_submenu()
				else:
					_refresh_actions()
					action_menu.open(action_menu.index)
			else:
				state = State.PLAY
				input_block = INPUT_BLOCK
		"station":
			state = State.PLAY
			input_block = INPUT_BLOCK
			if yes:
				build_station(map.selected)
		"prestige":
			state = State.OVERVIEW
			overview.open(1)
			if yes:
				_new_system()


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
	for m in [title_menu, slots_menu, pause_menu, confirm_menu, build_menu, action_menu]:
		m.close()
	overview.close()
	help.visible = false


# --- Spiel starten / speichern ------------------------------------------------------------

func _new_game(s: int) -> void:
	start_game(OWGame.create(), s, {})
	_save()
	hud.toast("Programm gestartet", "Baue eine Raffinerie: freien Platz wählen und A drücken.", "info", 5.0)


func _load_slot(s: int) -> void:
	var r := OWSave.load_game(s)
	if not r["ok"]:
		StonehubSound.play("ow_error", -4.0)
		_show_title()
		return
	start_game(r["game"], s, r["meta"])
	_welcome(Time.get_unix_time_from_system() - float(r["unix"]))


## Offline-Ertrag nachrechnen und Willkommen einblenden
func _welcome(away: float) -> void:
	var res := game.apply_offline(away)
	if float(res.get("zeit", 0.0)) <= 0.0:
		return
	var txt := "In %s lief alles mit %s weiter" % [OWDefs.duration(minf(away, OWDefs.OFFLINE_MAX)), OWDefs.pct(game.offline_rate())]
	if int(res.get("segmente", 0)) > 0:
		txt += " · +%s Segmente" % OWDefs.fmt(float(res["segmente"]))
	elif float(res.get("metall", 0.0)) > 0.0:
		txt += " · +%s Metall" % OWDefs.t(float(res["metall"]))
	hud.toast("Willkommen zurück!", txt, "gold", 5.5)
	StonehubSound.play("ow_welcome", -2.0)
	_handle_events()


## Startet das Spiel mit einem Stand (auch für Tests).
func start_game(g: OWGame, s: int, m: Dictionary) -> void:
	game = g
	slot = s
	meta = m
	_close_overlays()
	title_root.visible = false
	play_root.visible = true
	map.visible = true
	map.game = game
	panel.game = game
	hud.game = game
	overview.game = game
	hud.clear_toasts()
	last_slot = {}
	map.view = "body"
	select_body("erde", false)
	map.snap_camera()
	autosave_t = AUTOSAVE
	input_block = INPUT_BLOCK
	_last_unix = Time.get_unix_time_from_system()
	state = State.PLAY
	game.take_events()
	_update_footer()


func _save() -> bool:
	if game == null or slot <= 0 or state == State.TITLE or state == State.SLOTS:
		return false
	return OWSave.save_game(slot, game, meta)


func _to_main_menu() -> void:
	_save()
	StonehubSound.stop_music(0.3)
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Pause und Übersicht ---------------------------------------------------------------------

func _pause() -> void:
	state = State.PAUSE
	pause_menu.set_title("Pause", "Slot %d · im All läuft alles weiter" % slot)
	pause_menu.open(0)
	StonehubSound.dim_music(true)
	_pause_frame = Engine.get_process_frames()
	_save()


func _resume() -> void:
	pause_menu.close()
	state = State.PLAY
	input_block = INPUT_BLOCK
	StonehubSound.dim_music(false)
	_update_footer()


func _on_pause_chosen(i: int) -> void:
	match i:
		0:
			_resume()
		1:
			pause_menu.close()
			StonehubSound.dim_music(false)
			_open_overview(0)
		2:
			_open_help(State.PAUSE)
		3:
			_save()
			StonehubSound.dim_music(false)
			game = null
			_show_title()
		4:
			_to_main_menu()


func _open_overview(t: int) -> void:
	overview.open(t)
	state = State.OVERVIEW


func _close_overview() -> void:
	overview.close()
	state = State.PLAY
	input_block = INPUT_BLOCK
	_update_footer()


func _ask_prestige() -> void:
	var gain := game.prestige_gain()
	_confirm("prestige", 0, "Neues Sonnensystem beginnen?",
		"Alles in diesem System bleibt zurück. Du erhältst %d Sternkarten für dauerhafte Technologien." % gain)


func _new_system() -> void:
	var gain := game.start_new_system()
	if gain <= 0:
		return
	StonehubSound.play("ow_prestige", -1.0)
	game.take_events()
	_close_overview()
	map.view = "body"
	select_body("erde", false)
	map.snap_camera()
	hud.toast("System %d: %s" % [game.system_no, OWDefs.system_name(game.system_no)], "+%d Sternkarten – gib sie in der Übersicht für Technologien aus." % gain, "gold", 5.0)
	_save()


func _on_tech(key: String) -> void:
	hud.toast("Technologie: " + str(OWDefs.TECH_BY_KEY[key]["name"]), "Stufe %d" % game.tech(key), "gold", 3.0)
	game.take_events()
	_save()


# --- Takt ----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not auto_step or game == null:
		return
	if state == State.TITLE or state == State.SLOTS:
		return
	tick(delta)


## Ein Spieltakt samt Ereignissen (auch für Tests). Das All läuft auch in Pause und Menüs weiter.
func tick(delta: float) -> void:
	game.step(delta)
	if auto_step:
		var now := Time.get_unix_time_from_system()
		if _last_unix > 0.0 and now - _last_unix > SLEEP_GAP:
			_welcome(now - _last_unix)
		_last_unix = now
	_handle_events()
	autosave_t -= delta
	if autosave_t <= 0.0:
		autosave_t = AUTOSAVE
		_save()


func _handle_events() -> void:
	for e in game.take_events():
		match str(e["t"]):
			"mission":
				var m: Dictionary = OWDefs.MISSIONS[int(e["i"])]
				var extra := ""
				match str(m.get("unlock", "")):
					"automatik":
						extra = " · Startautomatik frei (an der Startrampe)"
					"tanken":
						extra = " · Orbitales Tanken"
				hud.toast("Mission erfüllt: " + str(m["name"]), _reward_text(m) + extra, "gold", 4.5)
				StonehubSound.play("ow_mission", -2.0)
			"arrive":
				if e["typ"] == "sonde":
					var names: Array[String] = []
					for b in OWDefs.PROBE_BY_KEY[str(e["ziel"])]["opens"]:
						names.append(str(OWDefs.body(b)["name"]))
					hud.toast("Sonde angekommen", " · ".join(names) + " erkundet – mit LB/RB hinwechseln.", "info", 4.5)
					StonehubSound.play("ow_probe", -2.0)
				else:
					StonehubSound.play("ow_cargo", -10.0)
			"launch":
				StonehubSound.play("ow_launch", -4.0 if e["typ"] == "sonde" else -9.0)
			"station":
				hud.toast(str(OWDefs.body(str(e["body"]))["name"]) + " in Betrieb", "Neue Bauplätze im All.", "info", 4.0)
				StonehubSound.play("ow_station", -2.0)
			"segment":
				map.spawn_shots(int(e["n"]))
				if _seg_sound_t <= 0.0:
					StonehubSound.play("ow_segment", -9.0, randf_range(0.95, 1.08))
					_seg_sound_t = 0.25
			"dyson_complete":
				hud.toast("Die Sphäre ist geschlossen!", "Die ganze Sonne arbeitet für dich. Ein neues Sonnensystem wartet (Select).", "gold", 7.0)
				StonehubSound.play("ow_dyson", 0.0)
			"upgrade":
				if bool(e.get("meilenstein", false)):
					hud.toast("Stufe %d erreicht" % int(e["lvl"]), str(OWDefs.building(str(game.slots[str(e["body"])][int(e["slot"])]["b"])).get("name", "")) + ": Leistung × 2", "info", 3.0)
					StonehubSound.play("ow_milestone", -3.0)


func _reward_text(m: Dictionary) -> String:
	var rw: Dictionary = m.get("reward", {})
	var parts: Array[String] = []
	for p in rw:
		for r in rw[p]:
			parts.append("+%s %s" % [OWDefs.t(float(rw[p][r])), OWDefs.RES_NAME[r]])
	return ", ".join(parts) if not parts.is_empty() else "Geschafft!"


# --- je Bild -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	input_block = maxf(0.0, input_block - delta)
	_seg_sound_t = maxf(0.0, _seg_sound_t - delta)
	match state:
		State.HELP:
			if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept"):
				StonehubSound.play("ow_menu_back", -2.0)
				_close_help()
		State.SLOTS:
			if Input.is_action_just_pressed("ow_x") and slots_menu.active:
				var e: Dictionary = OWSave.list_slots()[slots_menu.index]
				if e["exists"]:
					_confirm("loeschen", int(e["slot"]), "Slot %d löschen?" % int(e["slot"]), "Der Spielstand vom %s ist danach weg." % e["name"])
		State.PAUSE:
			if Input.is_action_just_pressed("ow_pause") and Engine.get_process_frames() != _pause_frame:
				_resume()
		State.PLAY:
			_play_input(delta)
		State.BUILD, State.ACTIONS:
			_submenu_input(delta)
	if game != null and (state == State.ACTIONS or state == State.BUILD):
		_refresh_t -= delta
		if _refresh_t <= 0.0:
			_refresh_t = 0.25
			if state == State.ACTIONS:
				_refresh_actions()
			else:
				_refresh_build()
	if game != null and state == State.PLAY:
		_update_footer()


var _refresh_t := 0.0


func _play_input(delta: float) -> void:
	if input_block > 0.0:
		_dir = _current_dir()
		return
	if Input.is_action_just_pressed("ow_pause"):
		_pause()
		return
	if Input.is_action_just_pressed("ow_select"):
		StonehubSound.play("ow_menu_accept", -3.0)
		_open_overview(0)
		return
	var d := _poll_dir(delta)
	if d != Vector2i.ZERO:
		_navigate(d)
	if Input.is_action_just_pressed("ow_lb"):
		cycle_body(-1)
	elif Input.is_action_just_pressed("ow_rb"):
		cycle_body(1)
	if Input.is_action_just_pressed("ow_y"):
		toggle_system()
	if Input.is_action_just_pressed("ow_b") and map.view == "system":
		toggle_system()
	if Input.is_action_just_pressed("ow_a"):
		press_a()
	if Input.is_action_just_pressed("ow_x"):
		press_x()


func _submenu_input(delta: float) -> void:
	# A gehalten auf „Ausbauen“: wiederholt ausbauen
	if state == State.ACTIONS and action_menu.active and Input.is_action_pressed("ow_a") \
			and action_menu.index < action_keys.size() and action_keys[action_menu.index] == "ausbau":
		_hold += delta
		if _hold >= HOLD_DELAY and _hold >= _hold_next:
			_hold_next = _hold + HOLD_RATE
			_do_action("ausbau", true)
	else:
		_hold = 0.0
		_hold_next = HOLD_DELAY
	if Input.is_action_just_pressed("ow_x") and state == State.ACTIONS:
		press_x()


func _current_dir() -> Vector2i:
	var d := Vector2i.ZERO
	if Input.is_action_pressed("sh_up"):
		d.y -= 1
	if Input.is_action_pressed("sh_down"):
		d.y += 1
	if Input.is_action_pressed("sh_left"):
		d.x -= 1
	if Input.is_action_pressed("sh_right"):
		d.x += 1
	return d


func _poll_dir(delta: float) -> Vector2i:
	var d := _current_dir()
	if d != _dir:
		_dir = d
		_dir_t = 0.0
		_dir_next = REPEAT_DELAY
		return d
	if d == Vector2i.ZERO:
		return d
	_dir_t += delta
	if _dir_t >= _dir_next:
		_dir_next += REPEAT_RATE
		return d
	return Vector2i.ZERO


func _navigate(d: Vector2i) -> void:
	if map.view == "system" or map.slot_count() == 0 or not game.usable(map.selected):
		cycle_body(1 if d.x + d.y > 0 else -1)
		return
	var n := map.slot_in_dir(map.slot, Vector2(d))
	if n < 0:
		var cnt := map.slot_count()
		n = posmod(map.slot + (1 if d.x + d.y > 0 else -1), cnt)
	select_slot(n)


# --- Aktionen (auch für Tests) ---------------------------------------------------------------

func select_body(key: String, sound := true) -> void:
	last_slot[map.selected] = map.slot
	map.selected = key
	map.slot = clampi(int(last_slot.get(key, 0)), 0, maxi(map.slot_count() - 1, 0))
	panel.body = key
	panel.slot = map.slot
	panel.mode = "slot" if map.slot_count() > 0 else "body"
	panel.show_now()
	if sound:
		StonehubSound.play("ow_body", -5.0)
	_update_footer()


func select_slot(i: int) -> void:
	if i == map.slot:
		return
	map.slot = i
	panel.slot = i
	panel.show_now()
	StonehubSound.play("ow_menu_move", -5.0)
	_update_footer()


func cycle_body(dir: int) -> void:
	var i := BODY_ORDER.find(map.selected)
	select_body(BODY_ORDER[posmod(i + dir, BODY_ORDER.size())])


func toggle_system() -> void:
	map.view = "body" if map.view == "system" else "system"
	StonehubSound.play("ow_zoom", -5.0)
	_update_footer()


func press_a() -> void:
	var k := map.selected
	if map.view == "system":
		toggle_system()
		return
	if k == "sonne":
		StonehubSound.play("ow_menu_accept", -3.0)
		_open_overview(1 if game.can_prestige() else 0)
		return
	if not game.opened.get(k, false):
		StonehubSound.play("ow_error", -6.0)
		hud.toast("Unerforscht", "Erst eine Sonde schicken (Startrampe auf der Erde).", "info", 3.0)
		return
	if (k == "werft" or k == "helios") and not game.stations.get(k, false):
		var r := game.can_build_station(k)
		if r["ok"]:
			_confirm("station", 0, "Kernmodul bauen?", "%s für %s." % [OWDefs.body(k)["name"], OWDefs.cost_text(game.station_cost(k))])
		else:
			StonehubSound.play("ow_error", -6.0)
			hud.toast("Kernmodul: " + OWDefs.cost_text(game.station_cost(k)), str(r["why"]), "info", 3.0)
		return
	var s: Dictionary = game.slots[k][map.slot]
	if s["b"] == "":
		_open_build()
	else:
		_open_actions()


func press_x() -> void:
	if map.view == "system" or map.slot_count() == 0 or not game.usable(map.selected):
		return
	var s: Dictionary = game.slots[map.selected][map.slot]
	if s["b"] == "":
		return
	var back := game.refund(map.selected, map.slot)
	_confirm("abreissen", 0, "%s abreißen?" % OWDefs.building(str(s["b"]))["name"],
		"Stufe %d · du bekommst %s zurück." % [int(s["lvl"]), OWDefs.cost_text(back)])


func build(body: String, i: int, b: String) -> bool:
	if game.build(body, i, b):
		StonehubSound.play("ow_build", -2.0)
		_handle_events()
		return true
	StonehubSound.play("ow_error", -6.0)
	return false


func upgrade(body: String, i: int) -> bool:
	if game.upgrade(body, i):
		StonehubSound.play("ow_upgrade", -4.0, randf_range(0.97, 1.04))
		_handle_events()
		return true
	StonehubSound.play("ow_error", -8.0)
	return false


func demolish(body: String, i: int) -> bool:
	if game.demolish(body, i):
		StonehubSound.play("ow_demolish", -3.0)
		panel.show_now()
		return true
	return false


func build_station(body: String) -> bool:
	if game.build_station(body):
		_handle_events()
		select_body(body, false)
		return true
	StonehubSound.play("ow_error", -6.0)
	return false


func launch(key: String) -> bool:
	if game.launch(key):
		_handle_events()
		return true
	StonehubSound.play("ow_error", -6.0)
	return false


# --- Bauliste und Gebäudemenü ------------------------------------------------------------------

func _open_build() -> void:
	build_keys = game.buildable(map.selected)
	if build_keys.is_empty():
		StonehubSound.play("ow_error", -6.0)
		return
	state = State.BUILD
	_refresh_build()
	build_menu.open(0)
	panel.set_height(312.0)
	panel.mode = "build"
	_build_preview()
	_update_footer()


func _refresh_build() -> void:
	var names := []
	var vals := []
	var off := []
	var pool := game.cost_pool(map.selected)
	for b in build_keys:
		names.append(str(OWDefs.building(b)["name"]))
		var c := game.build_cost(b, 0)
		vals.append(_short_cost(c))
		off.append(not game.can_pay(pool, c))
	build_menu.refresh(names, vals, off)


func _build_preview() -> void:
	if build_menu.index < build_keys.size():
		panel.build_key = build_keys[build_menu.index]
		panel.show_now()


func _on_build_chosen(i: int) -> void:
	if i >= build_keys.size():
		return
	var b := build_keys[i]
	if build(map.selected, map.slot, b):
		_close_submenu()
	else:
		var r := game.can_build(map.selected, map.slot, b)
		hud.toast(str(OWDefs.building(b)["name"]), str(r["why"]), "info", 2.5)


func _open_actions() -> void:
	state = State.ACTIONS
	_refresh_actions()
	action_menu.open(0)
	panel.set_height(312.0)
	panel.mode = "slot"
	panel.show_now()
	_update_footer()


func _refresh_actions() -> void:
	action_keys.clear()
	var names := []
	var vals := []
	var off := []
	var k := map.selected
	var s: Dictionary = game.slots[k][map.slot]
	if s["b"] == "":
		return
	var pool := game.cost_pool(k)
	if s["b"] != "replikator":
		var c := game.upgrade_cost(k, map.slot)
		action_keys.append("ausbau")
		names.append("Ausbauen auf %d" % (int(s["lvl"]) + 1))
		vals.append(_short_cost(c))
		off.append(not game.can_pay(pool, c))
	if s["b"] == "rampe":
		for o in game.launch_options():
			action_keys.append("start:" + str(o["key"]))
			names.append(str(o["name"]).replace("Frachtrakete", "Fracht"))
			var oc: Dictionary = o["cost"]
			var fuel := float(oc.get("erde_t", 0.0)) + float(oc.get("all_t", 0.0))
			vals.append(OWDefs.fmt(fuel) + " T" if o["ok"] else str(o["why"]).replace("Zu wenig ", "").replace(" auf der Erde", " (Erde)").replace(" im All", " (All)"))
			off.append(not bool(o["ok"]))
		if game.automatik_unlocked:
			action_keys.append("automatik")
			names.append("Startautomatik")
			vals.append("An" if game.automatik else "Aus")
			off.append(false)
	action_keys.append("abriss")
	names.append("Abreißen")
	vals.append("X")
	off.append(false)
	action_menu.refresh(names, vals, off)


static func _short_cost(c: Dictionary) -> String:
	var parts: Array[String] = []
	if float(c.get("metall", 0.0)) > 0.0:
		parts.append(OWDefs.fmt(float(c["metall"])) + " M")
	if float(c.get("treibstoff", 0.0)) > 0.0:
		parts.append(OWDefs.fmt(float(c["treibstoff"])) + " T")
	return " · ".join(parts)


func _on_action_chosen(i: int) -> void:
	if i < action_keys.size():
		_do_action(action_keys[i], false)


func _do_action(key: String, repeat: bool) -> void:
	var k := map.selected
	if key == "ausbau":
		if not upgrade(k, map.slot) and repeat:
			_hold_next = _hold + 0.5
	elif key.begins_with("start:"):
		launch(key.substr(6))
	elif key == "automatik":
		game.automatik = not game.automatik
		StonehubSound.play("ow_menu_accept", -3.0)
	elif key == "abriss":
		press_x()
		return
	_refresh_actions()
	panel.show_now()


func _close_submenu() -> void:
	build_menu.close()
	action_menu.close()
	panel.set_height(OWPanel.RECT.size.y)
	panel.mode = "slot"
	panel.show_now()
	state = State.PLAY
	input_block = 0.1
	_update_footer()


func _update_footer() -> void:
	if game == null:
		return
	var items := []
	match state:
		State.BUILD:
			items = [["A", "Bauen"], ["B", "Zurück"]]
		State.ACTIONS:
			items = [["A", "Auswählen (halten: mehrfach)"], ["X", "Abreißen"], ["B", "Zurück"]]
		_:
			if map.view == "system":
				items = [["A", "Hinfliegen"], ["LB/RB", "Körper"], ["Y/B", "Zurück"]]
			else:
				var a := "Bauen"
				var k := map.selected
				if k == "sonne":
					a = "Übersicht"
				elif not game.usable(k):
					a = "Kernmodul" if game.opened.get(k, false) and k in ["werft", "helios"] else ""
				elif map.slot_count() > 0 and game.slots[k][map.slot]["b"] != "":
					a = "Gebäude"
				items = []
				if a != "":
					items.append(["A", a])
				if map.slot_count() > 0 and game.usable(k) and game.slots[k][map.slot]["b"] != "":
					items.append(["X", "Abreißen"])
				items.append_array([["LB/RB", "Körper"], ["Y", "System"], ["Select", "Übersicht"], ["Start", "Pause"]])
	var key := str(items)
	if key == _footer_key:
		return
	_footer_key = key
	for c in footer.get_children():
		c.queue_free()
	footer.add_child(OWUi.hints(items, 16))


# --- Touchscreen und Maus --------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_last_touch_ms = Time.get_ticks_msec()
		if event.pressed:
			tap(event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if Time.get_ticks_msec() - _last_touch_ms < 120:
			return  # dieselbe Berührung noch einmal als Maus – nicht doppelt zählen
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			tap(event.position)


## Antippen (Finger oder Maus)
func tap(p: Vector2) -> void:
	match state:
		State.PLAY:
			var i := map.slot_at(p)
			if i >= 0:
				if i == map.slot:
					press_a()
				else:
					select_slot(i)
				return
			if p.x < OWPanel.RECT.position.x and p.y > OWHud.BAR_H and p.y < OWHud.MISSION_RECT.position.y:
				var b := map.body_at(p)
				if b != "" and b != map.selected:
					select_body(b)
		State.BUILD:
			build_menu.tap(p)
		State.ACTIONS:
			action_menu.tap(p)
		State.TITLE:
			title_menu.tap(p)
		State.SLOTS:
			slots_menu.tap(p)
		State.PAUSE:
			pause_menu.tap(p)
		State.CONFIRM:
			confirm_menu.tap(p)
		State.OVERVIEW:
			overview.tap(p)
		State.HELP:
			_close_help()
