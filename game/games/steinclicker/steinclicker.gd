extends Node
## Steinclicker – ein Klickspiel im Stil klassischer Idle-Spiele: auf einen großen Stein klopfen, Gebäude
## kaufen, die von selbst Steine sammeln, Upgrades, Goldsteine mit Effekten, Erfolge und ein neues Zeitalter
## gegen Urgestein. Drei Spielstände, Offline-Ertrag (auch wenn das Deck schläft).
##
## Ablauf: Titelbild (Weiterspielen, Neues Spiel, Laden, Steuerung, Hauptmenü) → Spielstand wählen → Spiel.
## Pause mit Start: Weiter, Übersicht, Steuerung, Titelbild, Hauptmenü. Select: Übersicht (Erfolge,
## Statistik, Urgestein).
## Aufbau: sc_game.gd Spiellogik · sc_defs.gd Daten · sc_save.gd Spielstände · sc_art.gd Grafik ·
##         sc_stone.gd Stein · sc_shop.gd Gebäude · sc_upgrades.gd Upgrades · sc_info.gd Infotafel ·
##         sc_hud.gd Zähler, Nachrichtenband, Einblendungen · sc_gold.gd Goldstein · sc_overview.gd Übersicht ·
##         sc_help.gd Steuerung · sc_menu.gd / sc_ui.gd Menüs · sc_logo.gd Schriftzug · sc_background.gd
## Spiellogik im festen Takt (90 Hz, _physics_process – genau ein Takt je Physiktakt), Darstellung je Bild.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_steinclicker"
const AUTOSAVE := 30.0
const INPUT_BLOCK := 0.2
const REPEAT_DELAY := 0.32
const REPEAT_RATE := 0.09
const BUY_DELAY := 0.4
const BUY_RATE := 0.08
const SLEEP_GAP := 5.0          ## Lücke der Uhr (Ruhezustand), ab der Offline-Ertrag angerechnet wird
const TAP_SLOP := 14.0
const ZONE_STONE := 0
const ZONE_UPGRADES := 1
const ZONE_SHOP := 2

enum State { TITLE, SLOTS, HELP, PLAY, PAUSE, OVERVIEW, CONFIRM }

var state := State.TITLE
var game: SCGame
var slot := 0
var meta := {}
var auto_step := true             ## Tests rufen den Takt selbst auf
var zone := ZONE_STONE

var ui: CanvasLayer
var play_root: Control
var background: SCBackground
var stone: SCStone
var hud: SCHud
var upgrades: SCUpgrades
var shop: SCShop
var info: SCInfo
var gold: SCGold
var footer: Control
var overview: SCOverview
var help: SCHelp
var title_root: Control
var title_stone: SCStone
var title_menu: SCMenu
var title_info: Label
var title_info_panel: Panel
var slots_menu: SCMenu
var slots_mode := ""
var pause_menu: SCMenu
var confirm_menu: SCMenu
var confirm_action := ""
var confirm_slot := 0
var help_from := State.TITLE
var confirm_from := State.SLOTS

var autosave_t := 0.0
var input_block := 0.0
var _last_unix := 0.0
var _dir := Vector2i.ZERO
var _dir_t := 0.0
var _dir_next := 0.0
var _a_held := 0.0
var _a_next := 0.0
var _footer_key := ""
var _press := {}                  ## laufende Berührung: {p, id, moved, list}
var _last_touch_ms := -1000
var _pause_frame := -1


func _ready() -> void:
	OS.low_processor_usage_mode = false
	StonehubInput.ensure_menu_actions()
	_setup_input()
	SCDefs.ensure()
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	background = SCBackground.new()
	ui.add_child(background)
	_build_play()
	_build_title()
	_build_menus()
	overview = SCOverview.new()
	ui.add_child(overview)
	overview.closed.connect(_close_overview)
	overview.new_era_requested.connect(_ask_new_era)
	help = SCHelp.new()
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
	I.add("sc_a", [I.key(KEY_SPACE), I.key(KEY_ENTER), I.key(KEY_KP_ENTER), I.joy_button(JOY_BUTTON_A)])
	I.add("sc_b", [I.key(KEY_BACKSPACE), I.joy_button(JOY_BUTTON_B)])
	I.add("sc_x", [I.key(KEY_X), I.joy_button(JOY_BUTTON_X)])
	I.add("sc_y", [I.key(KEY_G), I.joy_button(JOY_BUTTON_Y)])
	I.add("sc_lb", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("sc_rb", [I.key(KEY_E), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("sc_select", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_BACK)])
	I.add("sc_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# --- Aufbau --------------------------------------------------------------------------------

func _build_play() -> void:
	play_root = Control.new()
	play_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(play_root)
	stone = SCStone.new()
	play_root.add_child(stone)
	upgrades = SCUpgrades.new()
	play_root.add_child(upgrades)
	shop = SCShop.new()
	play_root.add_child(shop)
	info = SCInfo.new()
	play_root.add_child(info)
	hud = SCHud.new()
	play_root.add_child(hud)
	footer = Control.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.position = Vector2(24, 744)
	play_root.add_child(footer)
	gold = SCGold.new()
	play_root.add_child(gold)


func _build_title() -> void:
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title_root)
	title_stone = SCStone.new()
	title_stone.center = Vector2(1000, 610)
	title_stone.radius = 120.0
	title_root.add_child(title_stone)
	var logo := SCLogo.new()
	logo.position = Vector2(74, 56)
	title_root.add_child(logo)
	title_menu = SCMenu.new()
	title_root.add_child(title_menu)
	title_menu.setup("", "", ["Neues Spiel"], [["A", "Auswählen"], ["B", "Hauptmenü"]], Rect2(80, 260, 520, 372), 0.0)
	title_menu.chosen.connect(_on_title_chosen)
	title_menu.back.connect(_to_main_menu)
	title_menu.moved.connect(func(_i): _update_title_info())
	title_info_panel = SCUi.panel()
	SCUi.place(title_root, title_info_panel, Vector2(660, 260), Vector2(540, 190))
	title_info = SCUi.label("", 18)
	title_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SCUi.place(title_root, title_info, Vector2(684, 278), Vector2(492, 160))


func _build_menus() -> void:
	slots_menu = SCMenu.new()
	ui.add_child(slots_menu)
	slots_menu.setup("Spielstand", "", ["Slot 1", "Slot 2", "Slot 3"], [["A", "Auswählen"], ["X", "Löschen"], ["B", "Zurück"]],
		Rect2(220, 200, 840, 420))
	slots_menu.chosen.connect(_on_slot_chosen)
	slots_menu.back.connect(_on_slots_back)
	pause_menu = SCMenu.new()
	ui.add_child(pause_menu)
	pause_menu.setup("Pause", "", ["Weiter", "Übersicht", "Steuerung", "Zurück zum Titelbild", "Zurück zum Hauptmenü"],
		[["A", "Auswählen"], ["B", "Weiter"]])
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(_resume)
	confirm_menu = SCMenu.new()
	confirm_menu.setup("Sicher?", "", ["Nein", "Ja"], [["A", "Auswählen"], ["B", "Abbrechen"]], Rect2(290, 250, 700, 330))
	confirm_menu.chosen.connect(_on_confirm)
	confirm_menu.back.connect(func(): _on_confirm(0))


# --- Titelbild -----------------------------------------------------------------------------

func _title_entries() -> Array:
	var e := []
	if SCSave.newest_slot() > 0:
		e.append("Weiterspielen")
	e.append("Neues Spiel")
	for s in SCSave.list_slots():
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
			var s := SCSave.newest_slot()
			var e: Dictionary = SCSave.list_slots()[s - 1]
			title_info.text = "Slot %d · %s\n%s\n\nGespeichert mit Stonehub %s" % [s, e["name"], _slot_progress(e), e["spielversion"]]
		"Neues Spiel":
			title_info.text = "Ein großer Stein liegt vor dir. Klopf drauf! Kaufe Meißel, Steinmetze und Steinbrüche – bis ganze Galaxien aus Stein entstehen.\n\nDie Gebäude arbeiten auch weiter, wenn das Spiel ruht."
		"Laden":
			title_info.text = "Einen der drei Spielstände laden."
		"Steuerung":
			title_info.text = "Alle Tasten auf einen Blick – am Steam Deck, am Touchscreen und an der Tastatur."
		_:
			title_info.text = "Zurück ins Stonehub-Hauptmenü."


func _slot_progress(e: Dictionary) -> String:
	var t := "%s Steine" % SCDefs.fmt(float(e["steine"]))
	if int(e["prestige"]) > 0:
		t += " · Urgestein-Stufe %d" % int(e["prestige"])
	return t


func _on_title_chosen(i: int) -> void:
	match str(title_menu.items[i]):
		"Weiterspielen":
			_load_slot(SCSave.newest_slot())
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
		for e in SCSave.list_slots():
			if not e["exists"]:
				start = int(e["slot"]) - 1
				break
	else:
		start = maxi(0, SCSave.newest_slot() - 1)
	slots_menu.open(start)


func _refresh_slots() -> void:
	var names := []
	var vals := []
	for e in SCSave.list_slots():
		names.append("Slot %d  ·  %s" % [e["slot"], e["name"]])
		vals.append(SCDefs.fmt(float(e["steine"])) + " Steine" if e["ok"] else "")
	slots_menu.set_items(names, vals)
	slots_menu.set_title("Neues Spiel" if slots_mode == "neu" else "Laden",
		"Wähle einen Platz für den neuen Stein" if slots_mode == "neu" else "Welcher Spielstand?")


func _on_slot_chosen(i: int) -> void:
	var s := i + 1
	var e: Dictionary = SCSave.list_slots()[i]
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
			StonehubSound.play("sc_error", -4.0)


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
				SCSave.delete_slot(confirm_slot)
				StonehubSound.play("sc_error", -6.0)
				_refresh_slots()
			slots_menu.open(slots_menu.index)
		"zeitalter":
			state = State.OVERVIEW
			overview.open(overview.tab)
			if yes:
				_new_era()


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
	overview.close()
	help.visible = false


# --- Spiel starten / speichern ------------------------------------------------------------

func _new_game(s: int) -> void:
	start_game(SCGame.create(), s, {})
	_save()
	hud.toast("Ein neuer Stein", "Klopf drauf – mit A oder durch Antippen!", "info", 4.0)


func _load_slot(s: int) -> void:
	var r := SCSave.load_game(s)
	if not r["ok"]:
		StonehubSound.play("sc_error", -4.0)
		_show_title()
		return
	start_game(r["game"], s, r["meta"])
	var away := Time.get_unix_time_from_system() - float(r["unix"])
	_welcome(away)


## Offline-Ertrag gutschreiben und Willkommen einblenden
func _welcome(away: float) -> void:
	var gained := game.apply_offline(away)
	if gained > 0.0:
		hud.toast("Willkommen zurück!", "In %s: +%s Steine (%s der Steine/s)" % [SCDefs.fmt_duration(minf(away, SCDefs.OFFLINE_MAX)),
			SCDefs.fmt(gained), SCDefs.fmt_pct(game.offline_rate())], "gold", 5.5)
		stone.burst(24, SCArt.STONE.lightened(0.3))
		StonehubSound.play("sc_welcome", -2.0)


## Startet das Spiel mit einem Stand (auch für Tests).
func start_game(g: SCGame, s: int, m: Dictionary) -> void:
	game = g
	slot = s
	meta = m
	_close_overlays()
	title_root.visible = false
	play_root.visible = true
	for n in [stone, hud, upgrades, shop, info, gold]:
		n.set("game", game)
	overview.game = game
	stone.clear_effects()
	hud.clear_toasts()
	hud.reset_ticker()
	shop.select(0, false)
	upgrades.select(0)
	_set_zone(ZONE_STONE)
	autosave_t = AUTOSAVE
	input_block = INPUT_BLOCK
	_last_unix = Time.get_unix_time_from_system()
	state = State.PLAY
	game.take_events()


func _save() -> bool:
	if game == null or slot <= 0 or state == State.TITLE or state == State.SLOTS:
		return false
	return SCSave.save_game(slot, game, meta)


func _to_main_menu() -> void:
	_save()
	StonehubSound.stop_music(0.3)
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Pause und Übersicht ---------------------------------------------------------------------

func _pause() -> void:
	state = State.PAUSE
	pause_menu.set_title("Pause", "Slot %d · die Gebäude arbeiten weiter" % slot)
	pause_menu.open(0)
	StonehubSound.dim_music(true)
	_pause_frame = Engine.get_process_frames()
	_save()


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


func _ask_new_era() -> void:
	var gain := game.prestige_gain()
	overview.active = false
	_confirm("zeitalter", 0, "Neues Zeitalter beginnen?",
		"Steine, Gebäude und Upgrades gehen verloren. Du erhältst %s Urgestein (+%s Steine/s)." % [SCDefs.fmt(gain), SCDefs.fmt_pct(SCDefs.PRESTIGE_BONUS * gain)])


func _new_era() -> void:
	var gain := game.start_new_era()
	StonehubSound.play("sc_prestige", -1.0)
	stone.clear_effects()
	stone.burst(60, Color8(190, 160, 255))
	shop.select(0, false)
	upgrades.select(0)
	_close_overview()
	_set_zone(ZONE_STONE)
	hud.toast("Ein neues Zeitalter beginnt", "+%s Urgestein · Stufe %s" % [SCDefs.fmt(gain), SCDefs.fmt(game.prestige)], "info", 4.5)
	_save()


# --- Takt ----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not auto_step or game == null:
		return
	if state == State.TITLE or state == State.SLOTS:
		return
	tick(delta)


## Ein Spieltakt samt Ereignissen (auch für Tests).
func tick(delta: float) -> void:
	# Pause, Steuerung, Rückfrage: die Gebäude arbeiten weiter, Goldsteine und Effekte ruhen
	game.step(delta, state == State.PLAY or state == State.OVERVIEW)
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
			"ach":
				var a: Dictionary = SCDefs.ACH_BY_KEY.get(e["key"], {})
				if not a.is_empty():
					hud.toast("Erfolg: " + str(a["name"]), str(a["desc"]), "erfolg")
					StonehubSound.play("sc_achievement", -3.0)
			"gold_spawn":
				StonehubSound.play("sc_gold_appear", -3.0)
				_update_footer()
			"gold_miss":
				_update_footer()
			"buff_end":
				StonehubSound.play("sc_buff_end", -5.0)
			"upgrades":
				var cur := upgrades.current()
				upgrades.list_changed(str(cur.get("key", "")), bool(e["neu"]))
				if bool(e["neu"]):
					StonehubSound.play("sc_unlock", -7.0)
				if upgrades.count() == 0 and zone == ZONE_UPGRADES:
					_set_zone(ZONE_STONE)
				elif zone == ZONE_UPGRADES:
					info.show_upgrade(upgrades.current())
			"reveal":
				shop.refresh()


# --- je Bild -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	input_block = maxf(0.0, input_block - delta)
	match state:
		State.HELP:
			if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept"):
				StonehubSound.play("sc_menu_back", -2.0)
				_close_help()
		State.SLOTS:
			if Input.is_action_just_pressed("sc_x") and slots_menu.active:
				var e: Dictionary = SCSave.list_slots()[slots_menu.index]
				if e["exists"]:
					_confirm("loeschen", int(e["slot"]), "Slot %d löschen?" % int(e["slot"]), "Der Spielstand vom %s ist danach weg." % e["name"])
		State.PAUSE:
			if Input.is_action_just_pressed("sc_pause") and Engine.get_process_frames() != _pause_frame:
				_resume()
		State.PLAY:
			_play_input(delta)


func _play_input(delta: float) -> void:
	if input_block > 0.0:
		_dir = _current_dir()
		return
	if Input.is_action_just_pressed("sc_pause"):
		_pause()
		return
	if Input.is_action_just_pressed("sc_select"):
		StonehubSound.play("sc_menu_accept", -3.0)
		_open_overview(0)
		return
	var d := _poll_dir(delta)
	if d != Vector2i.ZERO:
		_navigate(d)
	if Input.is_action_just_pressed("sc_lb"):
		_cycle_zone(-1)
	elif Input.is_action_just_pressed("sc_rb"):
		_cycle_zone(1)
	if Input.is_action_just_pressed("sc_b") and zone != ZONE_STONE:
		StonehubSound.play("sc_menu_back", -4.0)
		_set_zone(ZONE_STONE)
	if Input.is_action_just_pressed("sc_x"):
		var i := SCDefs.BUY_AMOUNTS.find(game.buy_amount)
		game.buy_amount = SCDefs.BUY_AMOUNTS[(i + 1) % SCDefs.BUY_AMOUNTS.size()]
		StonehubSound.play("sc_menu_move", -3.0)
		shop.refresh()
		info.queue_redraw()
		_update_footer()
	if Input.is_action_just_pressed("sc_y"):
		_catch_gold()
	# Kaufen mit gehaltenem A (nur Gebäude)
	if zone == ZONE_SHOP and Input.is_action_pressed("sc_a"):
		_a_held += delta
		if _a_held >= BUY_DELAY and _a_held >= _a_next:
			_a_next = _a_held + BUY_RATE
			buy_building(shop.index)
	else:
		_a_held = 0.0
		_a_next = BUY_DELAY


## A-Drücke einzeln aus den Ereignissen (kein Druck geht verloren, auch bei schnellem Hämmern)
func _unhandled_input(event: InputEvent) -> void:
	if state != State.PLAY or input_block > 0.0 or game == null:
		return
	if event.is_action_pressed("sc_a") and not event.is_echo():
		match zone:
			ZONE_STONE:
				click_stone()
			ZONE_UPGRADES:
				var u := upgrades.current()
				if not u.is_empty():
					buy_upgrade(str(u["key"]))
			ZONE_SHOP:
				buy_building(shop.index)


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
	match zone:
		ZONE_STONE:
			if d.x > 0:
				_set_zone(ZONE_UPGRADES if upgrades.count() > 0 else ZONE_SHOP)
				StonehubSound.play("sc_menu_move", -4.0)
		ZONE_UPGRADES:
			if d.y != 0:
				if upgrades.move(0, d.y):
					StonehubSound.play("sc_menu_move", -4.0)
					info.show_upgrade(upgrades.current())
				elif d.y > 0:
					pass
			elif d.x != 0:
				if upgrades.move(d.x, 0):
					StonehubSound.play("sc_menu_move", -4.0)
					info.show_upgrade(upgrades.current())
				else:
					_set_zone(ZONE_STONE if d.x < 0 else ZONE_SHOP)
					StonehubSound.play("sc_menu_move", -4.0)
		ZONE_SHOP:
			if d.y != 0:
				var n := clampi(shop.index + d.y, 0, game.revealed - 1)
				if n != shop.index:
					shop.select(n)
					info.show_building(n)
					StonehubSound.play("sc_menu_move", -4.0)
			elif d.x < 0:
				_set_zone(ZONE_UPGRADES if upgrades.count() > 0 else ZONE_STONE)
				StonehubSound.play("sc_menu_move", -4.0)


func _cycle_zone(dir: int) -> void:
	var order := [ZONE_STONE]
	if upgrades.count() > 0:
		order.append(ZONE_UPGRADES)
	order.append(ZONE_SHOP)
	var i := order.find(zone)
	_set_zone(order[posmod(i + dir, order.size())])
	StonehubSound.play("sc_menu_move", -4.0)


func _set_zone(z: int) -> void:
	zone = z
	stone.focused = z == ZONE_STONE
	upgrades.focused = z == ZONE_UPGRADES
	shop.focused = z == ZONE_SHOP
	match z:
		ZONE_UPGRADES:
			upgrades.select(upgrades.index)
			info.show_upgrade(upgrades.current())
		ZONE_SHOP:
			shop.select(shop.index)
			info.show_building(shop.index)
		_:
			info.show_stone()
	upgrades.refresh()
	shop.refresh()
	_update_footer()


func _update_footer() -> void:
	if game == null:
		return
	var a := "Klopfen"
	if zone == ZONE_UPGRADES:
		a = "Upgrade kaufen"
	elif zone == ZONE_SHOP:
		a = "Kaufen"
	var items := [["A", a], ["X", "Menge ×%d" % game.buy_amount]]
	if game.gold_active:
		items.append(["Y", "Goldstein!"])
	items.append_array([["LB/RB", "Bereich"], ["Select", "Übersicht"], ["Start", "Pause"]])
	var key := str(items)
	if key == _footer_key:
		return
	_footer_key = key
	for c in footer.get_children():
		c.queue_free()
	footer.add_child(SCUi.hints(items, 17))


# --- Aktionen (auch für Tests) ---------------------------------------------------------------

func click_stone(at := Vector2.INF) -> void:
	var v := game.click()
	var hammer := game.has_buff("hammerrausch")
	stone.knock(v, at, hammer)
	StonehubSound.play("sc_click_gold" if hammer else "sc_click", -4.0, randf_range(0.92, 1.08))


func buy_building(b: int) -> bool:
	if game.buy_building(b):
		StonehubSound.play("sc_buy", -3.0, randf_range(0.97, 1.03))
		shop.refresh()
		info.queue_redraw()
		return true
	StonehubSound.play("sc_error", -8.0)
	_a_next = _a_held + 0.35
	return false


func buy_upgrade(key: String) -> bool:
	if game.buy_upgrade(key):
		StonehubSound.play("sc_upgrade", -3.0)
		upgrades.list_changed("", false)
		if upgrades.count() == 0:
			_set_zone(ZONE_STONE)
		else:
			info.show_upgrade(upgrades.current())
		return true
	StonehubSound.play("sc_error", -6.0)
	return false


func _catch_gold() -> void:
	if not game.gold_active:
		return
	var res := game.catch_gold()
	StonehubSound.play("sc_gold", -1.0)
	match str(res["typ"]):
		"fund":
			hud.toast("Glücksfund!", "+%s Steine" % SCDefs.fmt(res["steine"]), "gold")
			stone.burst(30)
		"goldader":
			hud.toast("Goldader!", "Steine/s × 7 für %d Sekunden" % int(res["dauer"]), "gold")
			stone.burst(16)
		"hammerrausch":
			hud.toast("Hammerrausch!", "Jeder Klopfer × 777 für %d Sekunden" % int(res["dauer"]), "gold")
			stone.burst(16, Color8(255, 150, 110))
	_update_footer()


# --- Touchscreen und Maus --------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_last_touch_ms = Time.get_ticks_msec()
		if event.pressed:
			_pointer_down(event.position, event.index)
		else:
			_pointer_up(event.position, event.index)
	elif event is InputEventScreenDrag:
		_pointer_drag(event.position, event.relative, event.index)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if Time.get_ticks_msec() - _last_touch_ms < 120:
			return  # dieselbe Berührung noch einmal als Maus – nicht doppelt zählen
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_pointer_down(event.position, -1)
				else:
					_pointer_up(event.position, -1)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed and state == State.PLAY:
					_wheel(event.position, -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT and Time.get_ticks_msec() - _last_touch_ms >= 120:
			_pointer_drag(event.position, event.relative, -1)


func _pointer_down(p: Vector2, id: int) -> void:
	if state == State.PLAY and game != null:
		if gold.hit(p):
			_catch_gold()
			return
		if stone.hit(p):
			click_stone(p)
			if zone != ZONE_STONE:
				_set_zone(ZONE_STONE)
			return
	_press = {"p": p, "id": id, "moved": 0.0, "list": ""}
	if state == State.PLAY:
		if SCShop.LIST.has_point(p):
			_press["list"] = "shop"
		elif SCUpgrades.GRID.has_point(p):
			_press["list"] = "upgrades"


func _pointer_drag(_p: Vector2, rel: Vector2, id: int) -> void:
	if _press.is_empty() or int(_press["id"]) != id:
		return
	_press["moved"] = float(_press["moved"]) + rel.length()
	if float(_press["moved"]) < TAP_SLOP:
		return
	match str(_press["list"]):
		"shop":
			shop.scroll_by(-rel.y / SCShop.ROW_H)
			shop.scroll = shop._target
		"upgrades":
			upgrades.scroll_by(-rel.y / SCUpgrades.CELL)
			upgrades.scroll = upgrades._target


func _pointer_up(p: Vector2, id: int) -> void:
	if _press.is_empty() or int(_press["id"]) != id:
		return
	var moved := float(_press["moved"])
	_press = {}
	if moved < TAP_SLOP:
		tap(p)


func _wheel(p: Vector2, dir: int) -> void:
	if SCShop.LIST.has_point(p):
		shop.scroll_by(dir)
	elif SCUpgrades.GRID.has_point(p):
		upgrades.scroll_by(dir)


## Antippen (Finger oder Maus), außer auf dem Stein und dem Goldstein (die reagieren schon beim Berühren).
func tap(p: Vector2) -> void:
	match state:
		State.PLAY:
			var amt := shop.amount_at(p)
			if amt >= 0:
				game.buy_amount = SCDefs.BUY_AMOUNTS[amt]
				StonehubSound.play("sc_menu_move", -3.0)
				shop.refresh()
				_update_footer()
				return
			var row := shop.row_at(p)
			if row >= 0 and row < game.revealed:
				shop.select(row)
				_set_zone(ZONE_SHOP)
				buy_building(row)
				return
			var cell := upgrades.cell_at(p)
			if cell >= 0:
				if zone == ZONE_UPGRADES and cell == upgrades.index:
					buy_upgrade(str(upgrades.current()["key"]))
				else:
					upgrades.select(cell)
					_set_zone(ZONE_UPGRADES)
					StonehubSound.play("sc_menu_move", -4.0)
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
