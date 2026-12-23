extends Node
## Kehrwerk – Manager-Spiel: Du leitest einen Reinigungsbetrieb in einer Küstenstadt, die unter angespültem
## Schrott liegt. Kehrroboter räumen selbstständig; du stellst sie ein, teilst Viertel und Aufgaben zu, hältst
## sie in Schuss, verkaufst Rohstoffe, erfüllst Aufträge und baust die Stadt Projekt für Projekt wieder auf.
##
## Aufbau: kw_game.gd Spiellogik · kw_robot.gd Roboter · kw_town.gd Viertel · kw_defs.gd Daten · kw_save.gd
##         Spielstände · kw_view.gd Karte · kw_art.gd / kw_finds.gd Zeichnungen · kw_hud.gd Anzeige · kw_book.gd
##         Betriebsbuch · kw_report.gd Feierabend · kw_title.gd / kw_help.gd / kw_menu.gd / kw_ui.gd Oberfläche
## Spiellogik im festen Takt (90 Hz, _physics_process), Darstellung je Bild.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_kehrwerk"
const MUSIC_EVENING := "music_kehrwerk_abend"
const AUTOSAVE := 60.0
const TEMPI: Array[int] = [1, 2, 4]
const INPUT_BLOCK := 0.12

enum State { TITLE, SLOTS, HELP, PLAY, PAUSE, BOOK, REPORT, CONFIRM }

var state := State.TITLE
var game: KWGame
var slot := 0
var meta := {}
var tempo := 1
var stopped := false                 ## Zeit angehalten (Select)
var auto_step := true                ## Tests rufen den Takt selbst auf

var ui: CanvasLayer
var view: KWView
var hud: KWHud
var book: KWBook
var report: KWReport
var help: KWHelp
var title: KWTitle
var title_menu: KWMenu
var slots_menu: KWMenu
var pause_menu: KWMenu
var confirm_menu: KWMenu
var slots_mode := ""
var confirm_action := ""
var confirm_slot := 0
var help_from := State.TITLE
var demo: KWGame
var _block := 0.0
var _autosave := AUTOSAVE
var _last_touch := -1000
var _field_sound := 0.0
var _evening := false
var _snap := true


func _ready() -> void:
	OS.low_processor_usage_mode = false
	StonehubInput.ensure_menu_actions()
	var I := StonehubInput
	I.add("kw_a", [I.key(KEY_SPACE), I.key(KEY_ENTER), I.key(KEY_KP_ENTER), I.joy_button(JOY_BUTTON_A)])
	I.add("kw_b", [I.key(KEY_BACKSPACE), I.key(KEY_ESCAPE), I.joy_button(JOY_BUTTON_B)])
	I.add("kw_x", [I.key(KEY_X), I.joy_button(JOY_BUTTON_X)])
	I.add("kw_book", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_Y)])
	I.add("kw_stop", [I.key(KEY_H), I.joy_button(JOY_BUTTON_BACK)])
	I.add("kw_pause", [I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])
	I.add("kw_prev", [I.key(KEY_J), I.joy_button(JOY_BUTTON_DPAD_LEFT)])
	I.add("kw_next", [I.key(KEY_K), I.joy_button(JOY_BUTTON_DPAD_RIGHT)])
	I.add("kw_fast", [I.key(KEY_PERIOD), I.joy_button(JOY_BUTTON_DPAD_UP)])
	I.add("kw_slow", [I.key(KEY_COMMA), I.joy_button(JOY_BUTTON_DPAD_DOWN)])
	I.add("kw_left", [I.key(KEY_LEFT), I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.2)
	I.add("kw_right", [I.key(KEY_RIGHT), I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.2)
	I.add("kw_up", [I.key(KEY_UP), I.key(KEY_W), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.2)
	I.add("kw_down", [I.key(KEY_DOWN), I.key(KEY_S), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.2)
	# Kleine Figuren und Häuser sollen nicht auf ganze Punkte springen
	_snap = get_viewport().snap_2d_transforms_to_pixel
	get_viewport().snap_2d_transforms_to_pixel = false
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	view = KWView.new()
	hud = KWHud.new()
	hud.view = view
	title = KWTitle.new()
	title_menu = KWMenu.new()
	title_menu.dim = 0.0
	book = KWBook.new()
	report = KWReport.new()
	pause_menu = KWMenu.new()
	slots_menu = KWMenu.new()
	slots_menu.dim = 0.35
	confirm_menu = KWMenu.new()
	help = KWHelp.new()
	for c: Control in [view, hud, title, title_menu, book, report, pause_menu, slots_menu, help, confirm_menu]:
		ui.add_child(c)
	title_menu.chosen.connect(_on_title)
	title_menu.back.connect(_to_main_menu)
	slots_menu.chosen.connect(_on_slot)
	slots_menu.back.connect(_show_title)
	slots_menu.hints = [["A", "Auswählen"], ["X", "Löschen"], ["B", "Zurück"]]
	pause_menu.chosen.connect(_on_pause)
	pause_menu.back.connect(_resume)
	confirm_menu.chosen.connect(_on_confirm)
	confirm_menu.back.connect(_on_confirm.bind(0))
	book.closed.connect(_resume)
	book.bought.connect(func(_k: String) -> void: view.refresh())
	report.done.connect(_on_report)
	demo = _demo_game()
	_show_title()


func _exit_tree() -> void:
	get_viewport().snap_2d_transforms_to_pixel = _snap


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()


# --- Titelbild und Spielstände -------------------------------------------------------------------

## Halb aufgeräumter Strand mit sechs verschiedenen Robotern hinter dem Titel
func _demo_game() -> KWGame:
	var g := KWGame.create(5)
	g.robots.clear()
	g.weather = "sonne"
	for m in KWDefs.MODEL_ORDER:
		var r := g.make_robot(m)
		g._place(r, 0)
		g.robots.append(r)
	for k in ["eisdiele", "pavillon", "koerbe"]:
		g.built[k] = true
	var t := g.towns[0]
	for i in KWTown.N:
		if i % KWTown.W > 9 and i % 5 != 0 and t.mat[i] != 0:
			t.take(i, 999.0)
		if t.mat[i] == 0:
			t.bloom[i] = 1.0
	g.hour = 11.0
	g.take_events()
	return g


func _show_title() -> void:
	state = State.TITLE
	game = null
	for m: KWMenu in [slots_menu, pause_menu, confirm_menu]:
		m.close()
	book.close()
	report.close()
	help.visible = false
	hud.visible = false
	title.visible = true
	view.game = demo
	view.town = 0
	view.selected = 0
	view.show_cursor = false
	view.paused = false
	view.refresh()
	var e: Array[String] = []
	var v: Array[String] = []
	var newest := KWSave.newest_slot()
	if newest > 0:
		e.append("Weiterspielen")
		v.append("Tag %d" % int(KWSave.list_slots()[newest - 1]["tag"]))
	e.append("Neues Spiel")
	if newest > 0:
		e.append("Laden")
	e.append_array(["Steuerung", "Zurück zum Hauptmenü"])
	v.resize(e.size())
	title_menu.hints = [["A", "Auswählen"], ["B", "Hauptmenü"]]
	title_menu.setup("", "", e, v, 440.0, Vector2(52, 250))
	title_menu.open(0)
	StonehubSound.dim_music(false)
	StonehubSound.music(MUSIC)
	_evening = false


func _on_title(i: int) -> void:
	match title_menu.items[i]:
		"Weiterspielen":
			_load(KWSave.newest_slot())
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
	_fill_slots()
	var start := maxi(0, KWSave.newest_slot() - 1)
	if mode == "neu":
		for e in KWSave.list_slots():
			if not e["exists"]:
				start = int(e["slot"]) - 1
				break
	slots_menu.open(start)


func _fill_slots() -> void:
	var e: Array[String] = []
	var v: Array[String] = []
	for s in KWSave.list_slots():
		e.append("Slot %d  ·  %s" % [s["slot"], s["name"]])
		v.append("Tag %d · %d Projekte" % [s["tag"], s["projekte"]] if s["ok"] else "")
	slots_menu.setup("Neues Spiel" if slots_mode == "neu" else "Laden", "Welcher Platz?", e, v, 760.0)


func _on_slot(i: int) -> void:
	var e := KWSave.list_slots()[i]
	if slots_mode == "neu":
		if e["exists"]:
			_confirm("neu", i + 1, "Slot %d überschreiben?" % (i + 1), "Der Stand „%s“ wird ersetzt." % e["name"])
		else:
			new_game(i + 1)
	elif e["ok"]:
		_load(i + 1)
	else:
		StonehubSound.play("kw_error", -4.0)


func _confirm(action: String, s: int, head: String, sub: String) -> void:
	confirm_action = action
	confirm_slot = s
	slots_menu.active = false       # derselbe Druck soll nicht auch die Liste darunter bedienen
	state = State.CONFIRM
	confirm_menu.setup(head, sub, ["Nein", "Ja"], [], 640.0)
	confirm_menu.open(0)


func _on_confirm(i: int) -> void:
	confirm_menu.close()
	state = State.SLOTS
	if i == 1:
		KWSave.delete_slot(confirm_slot)
		if confirm_action == "neu":
			new_game(confirm_slot)
			return
		StonehubSound.play("kw_error", -6.0)
		_fill_slots()
	slots_menu.open(slots_menu.index)


func new_game(s: int, saat := 0) -> void:
	start(KWGame.create(saat), s, {})
	_save()
	hud.toast("Willkommen im Kehrwerk", "Deine zwei Murmeln legen los. Mit Y öffnest du das Betriebsbuch.")


func _load(s: int) -> void:
	var r := KWSave.load_game(s)
	if not r["ok"]:
		StonehubSound.play("kw_error", -4.0)
		_show_title()
		return
	start(r["game"], s, r["meta"])


## Beginnt mit einem Stand (auch für Tests).
func start(g: KWGame, s: int, m: Dictionary) -> void:
	game = g
	slot = s
	meta = m
	title.visible = false
	title_menu.close()
	slots_menu.close()
	view.game = g
	hud.game = g
	book.game = g
	report.game = g
	book.tab = 0
	hud.visible = true
	hud.toasts.clear()
	hud.snap_money()
	view.town = 0
	view.selected = 0
	view.cursor = Vector2(12, 9)
	view.refresh()
	tempo = 1
	stopped = false
	_autosave = AUTOSAVE
	_enter_play()
	if g.night:
		_open_report()


func _save() -> bool:
	return game != null and slot > 0 and KWSave.save_game(slot, game, meta)


func _to_main_menu() -> void:
	_save()
	StonehubSound.stop_music(0.3)
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Zustände im Spiel ---------------------------------------------------------------------------

func _enter_play() -> void:
	state = State.PLAY
	view.show_cursor = true
	_block = INPUT_BLOCK
	_update_footer()


func _resume() -> void:
	pause_menu.close()
	StonehubSound.dim_music(false)
	view.refresh()
	_enter_play()


func _pause() -> void:
	state = State.PAUSE
	pause_menu.setup("Pause", "Slot %d · Tag %d" % [slot, game.day], ["Weiter", "Betriebsbuch", "Steuerung", "Zurück zum Titelbild", "Zurück zum Hauptmenü"])
	pause_menu.open(0)
	StonehubSound.dim_music(true)
	_save()


func _on_pause(i: int) -> void:
	match i:
		0:
			_resume()
		1:
			pause_menu.close()
			StonehubSound.dim_music(false)
			open_book()
		2:
			_open_help(State.PAUSE)
		3:
			_save()
			_show_title()
		4:
			_to_main_menu()


func open_book(tab := -1, r: KWRobot = null, key := "") -> void:
	state = State.BOOK
	book.town = view.town
	StonehubSound.play("kw_page", -4.0)
	book.open(tab, r, key)


func _open_help(from: State) -> void:
	help_from = from
	title_menu.close()
	pause_menu.close()
	help.visible = true
	state = State.HELP
	_block = INPUT_BLOCK


func _close_help() -> void:
	help.visible = false
	StonehubSound.play("kw_back", -4.0)
	state = help_from
	if help_from == State.PAUSE:
		pause_menu.open(2)
	else:
		title_menu.open(title_menu.index)


func _open_report(fest := false) -> void:
	state = State.REPORT
	report.open(fest)
	StonehubSound.play("kw_party" if fest else "kw_evening", -2.0)


func _on_report() -> void:
	if game.night:
		game.next_day()
		_save()
		_handle_events()
	_enter_play()


# --- Takt ----------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


## Ein Takt; die Zeit läuft nur im Spiel selbst (und in der Kulisse des Titelbilds).
func tick(delta: float) -> void:
	if state == State.PLAY and not stopped:
		game.step(delta * tempo)
		_handle_events()
		_autosave -= delta
		if _autosave <= 0.0:
			_autosave = AUTOSAVE
			_save()
	elif game == null and state in [State.TITLE, State.SLOTS, State.HELP, State.CONFIRM]:
		if demo.hour > 16.0:
			demo.hour = 11.0
		demo.step(delta)
		demo.take_events()


func _handle_events() -> void:
	for e in game.take_events():
		match str(e["t"]):
			"feld":
				if int(e["town"]) == view.town:
					var c := Vector2(int(e["cell"]) % KWTown.W, int(e["cell"]) / KWTown.W)
					view.puff(c, KWDefs.MAT_COL[KWDefs.MATS[int(e["mat"])]].lightened(0.3))
					if _field_sound <= 0.0:
						_field_sound = 0.18
						StonehubSound.play("kw_clean", -11.0, randf_range(0.9, 1.2))
			"abgeladen":
				if int(e["town"]) == view.town:
					view.puff(Vector2(game.towns[view.town].door), KWUi.GOLD, "+%d" % int(e["n"]))
					StonehubSound.play("kw_unload", -12.0, randf_range(0.92, 1.08))
			"panne":
				hud.toast("Panne: %s" % e["name"], "%s · mit A auf dem Roboter reparieren" % KWDefs.DISTRICTS[int(e["town"])]["name"], KWUi.BAD)
				StonehubSound.play("kw_breakdown", -3.0)
			"voll":
				hud.toast("Das Lager ist voll", "Verkaufen (Y → Markt) oder das Lager ausbauen.", KWUi.BAD)
				StonehubSound.play("kw_error", -5.0)
			"stufe":
				hud.toast("%s erreicht Stufe %d" % [e["name"], int(e["lvl"])], "Räumt schneller und fährt flotter.", KWUi.MINT)
				StonehubSound.play("kw_level", -5.0)
			"fund":
				var f: Array = KWDefs.FINDS[int(e["i"])]
				hud.toast("%s findet: %s" % [e["name"], f[0]], str(f[1]) if e["neu"] else "Haben wir schon: +60 T vom Sammler.")
				StonehubSound.play("kw_find", -4.0)
			"auftrag":
				hud.toast("Auftrag erfüllt", "%s: +%s, +%d Ansehen" % [e["text"], KWDefs.money(float(e["geld"])), int(e["rep"])], KWUi.MINT)
				StonehubSound.play("kw_contract", -4.0)
			"auftrag_weg":
				hud.toast("Auftrag verpasst", "%s: −1 Ansehen" % e["text"], KWUi.BAD)
			"brief":
				var l: Dictionary = KWDefs.LETTERS[int(e["i"])]
				hud.toast("Geschafft: %s" % l["titel"], "+%s, +%d Ansehen" % [KWDefs.money(float(l["geld"])), int(l["rep"])])
				StonehubSound.play("kw_letter", -3.0)
			"viertel":
				select_town(int(e["i"]))
			"morgen":
				StonehubSound.play("kw_morning", -4.0)
				var w: Array = KWDefs.WEATHER[game.weather]
				hud.toast("Tag %d · %s" % [game.day, w[0]], str(w[1]))
				view.refresh()
			"feierabend":
				_open_report()
			"hafenfest":
				_open_report(true)


# --- je Bild -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_block = maxf(0.0, _block - delta)
	_field_sound = maxf(0.0, _field_sound - delta)
	view.frac = Engine.get_physics_interpolation_fraction() if auto_step else 1.0
	view.paused = game != null and (state != State.PLAY or stopped)
	if game != null:
		hud.tempo = 0 if stopped else tempo
		var ev := game.hour >= 17.5
		if ev != _evening:
			_evening = ev
			StonehubSound.music(MUSIC_EVENING if ev else MUSIC, 1.5)
	match state:
		State.HELP:
			if _block <= 0.0 and (Input.is_action_just_pressed("kw_a") or Input.is_action_just_pressed("kw_b")):
				_close_help()
		State.SLOTS:
			if slots_menu.active and Input.is_action_just_pressed("kw_x") and KWSave.exists(slots_menu.index + 1):
				var e := KWSave.list_slots()[slots_menu.index]
				_confirm("weg", slots_menu.index + 1, "Slot %d löschen?" % (slots_menu.index + 1), "Der Stand „%s“ ist dann weg." % e["name"])
		State.PLAY:
			_play_input(delta)


func _play_input(delta: float) -> void:
	var v := Input.get_vector("kw_left", "kw_right", "kw_up", "kw_down", 0.2)
	if v != Vector2.ZERO:
		var p := KWView.to_screen(view.cursor) + v * delta * 430.0
		var c := KWView.to_cell(p)
		view.cursor = Vector2(clampf(c.x, 0.0, KWTown.W - 1.0), clampf(c.y, 0.0, KWTown.H - 1.0))
		if view.selected != 0:
			view.selected = 0
			_update_footer()
	if _block > 0.0:
		return
	if Input.is_action_just_pressed("kw_pause"):
		_pause()
	elif Input.is_action_just_pressed("kw_book"):
		open_book()
	elif Input.is_action_just_pressed("kw_a"):
		press()
	elif Input.is_action_just_pressed("kw_b"):
		view.selected = 0
		_update_footer()
	elif Input.is_action_just_pressed("kw_x"):
		set_tempo(TEMPI[(TEMPI.find(tempo) + 1) % 3] if not stopped else tempo)
	elif Input.is_action_just_pressed("kw_fast"):
		set_tempo(TEMPI[mini(TEMPI.find(tempo) + 1, 2)] if not stopped else tempo)
	elif Input.is_action_just_pressed("kw_slow"):
		set_tempo(TEMPI[maxi(TEMPI.find(tempo) - 1, 0)])
	elif Input.is_action_just_pressed("kw_stop"):
		stopped = not stopped
		StonehubSound.play("kw_move", -4.0)
	elif Input.is_action_just_pressed("sh_tab_prev"):
		cycle_town(-1)
	elif Input.is_action_just_pressed("sh_tab_next"):
		cycle_town(1)
	elif Input.is_action_just_pressed("kw_prev"):
		cycle_robot(-1)
	elif Input.is_action_just_pressed("kw_next"):
		cycle_robot(1)


func set_tempo(t: int) -> void:
	stopped = false
	tempo = t
	StonehubSound.play("kw_move", -4.0, 1.0 + 0.12 * TEMPI.find(t))


func select_town(i: int) -> void:
	view.town = i
	view.selected = 0
	view.cursor = Vector2(game.towns[i].door) + Vector2(0, 2)
	view.refresh()
	_update_footer()


func cycle_town(dir: int) -> void:
	for k in range(1, 5):
		var t := posmod(view.town + dir * k, 5)
		if game.open_towns[t]:
			StonehubSound.play("kw_page", -5.0)
			select_town(t)
			return


func cycle_robot(dir: int) -> void:
	var here: Array[KWRobot] = []
	var at := -1
	for r in game.robots:
		if r.town == view.town:
			if r.id == view.selected:
				at = here.size()
			here.append(r)
	if here.is_empty():
		return
	at = posmod(at + dir, here.size()) if at >= 0 else (0 if dir > 0 else here.size() - 1)
	view.selected = here[at].id
	StonehubSound.play("kw_move", -5.0)
	_update_footer()


## A: gewählten Roboter, Roboter am Zeiger, Werkhof, Ruine öffnen oder Schrott markieren
func press() -> void:
	var r: KWRobot = null
	for o in game.robots:
		if o.id == view.selected and o.town == view.town:
			r = o
	if r == null:
		r = view.robot_at(KWView.to_screen(view.cursor) + Vector2(0, -8), 20.0)
	if r != null:
		view.selected = r.id
		open_book(0, r, "reparieren" if r.job == KWRobot.Job.BROKEN else "")
		return
	var c := view.cursor_cell()
	var t := game.towns[view.town]
	if t.solid[t.idx(c)] == 1:
		for o in t.objects:
			if Rect2i(int(o["x"]), int(o["y"]), int(o["w"]), int(o["h"])).has_point(c):
				var art := str(o["art"])
				if art == "depot":
					open_book(2)
				elif art.begins_with("projekt:"):
					open_book(5, null, "p:" + art.substr(8))
		return
	if t.toggle_flag(c):
		StonehubSound.play("kw_flag", -3.0)
	elif t.mat[t.idx(c)] != 0:
		hud.toast("Nur drei Fähnchen je Viertel", "Nimm eines mit A wieder weg.", KWUi.BAD)
		StonehubSound.play("kw_error", -6.0)


func _update_footer() -> void:
	hud.footer = [["A", "Roboter öffnen" if view.selected != 0 else "Öffnen / Markieren"], ["Y", "Betriebsbuch"], ["X", "Tempo"], ["◂ ▸", "Roboter"],
		["LB/RB", "Viertel"], ["Select", "Zeit anhalten"], ["Start", "Pause"]]


# --- Touchscreen und Maus --------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_last_touch = Time.get_ticks_msec()
		if event.pressed:
			tap(event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and Time.get_ticks_msec() - _last_touch > 120:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			tap(event.position)


func tap(p: Vector2) -> void:
	match state:
		State.TITLE: title_menu.tap(p)
		State.SLOTS: slots_menu.tap(p)
		State.PAUSE: pause_menu.tap(p)
		State.CONFIRM: confirm_menu.tap(p)
		State.BOOK: book.tap(p)
		State.REPORT: report.finish()
		State.HELP: _close_help()
		State.PLAY:
			var r := view.robot_at(p)
			if r != null:
				if r.id == view.selected:
					press()
				else:
					view.selected = r.id
					_update_footer()
				return
			var c := KWView.to_cell(p)
			if c.x < -0.5 or c.y < -0.5 or c.x > KWTown.W - 0.5 or c.y > KWTown.H - 0.5:
				return
			var same := view.selected == 0 and Vector2i(roundi(c.x), roundi(c.y)) == view.cursor_cell()
			view.selected = 0
			view.cursor = c.clamp(Vector2.ZERO, Vector2(KWTown.W - 1, KWTown.H - 1))
			_update_footer()
			if same:
				press()
