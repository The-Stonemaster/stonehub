extends Node
## Athena – Pixelabenteuer: Der Steinmagier rettet die KI Athena aus ihrem Turm.
## Oberwelt (Tal Kieselgrund) mit Dorf, Wald, Fluss, Steinkreis und Ruinenfeld, zwei Dungeons
## (Wurzeltempel, Athenas Turm) mit Rätseln und Bossen. Schwert, Bogen und vier Steinzauber
## (Steingeschoss, Steinblock, Steinhaut, Beben). Drei Spielstände mit Autospeichern.
##
## Ablauf: Titelbild → Spielstand wählen (neu/laden) → Spiel → Pause (Ziel, Karte, Gegenstände) /
## Laden (Tilda) / Gefallen → Abspann → weiter im Tal.
## Aufbau: at_game.gd Spiellogik · at_world.gd Räume · at_story.gd Geschichte · at_defs.gd Daten ·
##         at_view.gd Darstellung · at_art.gd Pixelgrafik · at_hud.gd Anzeige und Textfenster ·
##         at_menu.gd Menüs · at_save.gd Spielstände
## Spiellogik im festen Takt 90 Hz (_physics_process, genau ein Takt je Physiktakt), Darstellung je Bild.

const MAIN_MENU := "res://main.tscn"
const INPUT_BLOCK := 0.2

enum State { TITLE, SLOTS, CONFIRM, HELP, PLAY, PAUSE, SHOP, DEAD, CREDITS }

var state := State.TITLE
var auto_step := true            ## Tests rufen den Takt selbst auf
var game: ATGame
var demo: ATGame
var slot := 0
var save_extra := {}
var input_block := 0.0
var _save_cool := 0.0
var _music := ""
var _music_override := ""
var _dead_t := 0.0
var _credits_t := 0.0
var _slot_mode := "neu"          ## neu / laden
var _confirm_action := ""
var _help_from := State.TITLE
var _pause_frame := -1
var _help_frame := -1

var view: ATView
var hud: ATHud
var ui: CanvasLayer
var title_root: Control
var title_menu: ATMenu
var _title_items: Array = []
var slot_menu: ATMenu
var confirm_menu: ATMenu
var pause_menu: ATMenu
var pause_info: Control
var shop_menu: ATMenu
var shop_note: Label
var dead_menu: ATMenu
var help_root: Control
var credits_root: Control
var credits_label: Label
var logo: Control


func _ready() -> void:
	OS.low_processor_usage_mode = false
	StonehubInput.ensure_menu_actions()
	_setup_input()
	ATArt.ensure()
	game = ATGame.new()
	demo = ATGame.new()
	demo.warp("ow_2_2", 6, 4)
	view = ATView.new()
	add_child(view)
	view.set_game(demo)
	view.show_player = false
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 3
	add_child(hud_layer)
	hud = ATHud.new()
	hud_layer.add_child(hud)
	hud.set_game(game)
	hud.visible = false
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	_build_title()
	_build_slots()
	_build_confirm()
	_build_help()
	_build_pause()
	_build_shop()
	_build_dead()
	_build_credits()
	_show_title()
	StonehubSound.music("music_athena_finale")
	_music = "music_athena_finale"


func _setup_input() -> void:
	var I := StonehubInput
	I.add("at_left", [I.key(KEY_LEFT), I.key(KEY_A), I.joy_button(JOY_BUTTON_DPAD_LEFT), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.25)
	I.add("at_right", [I.key(KEY_RIGHT), I.key(KEY_D), I.joy_button(JOY_BUTTON_DPAD_RIGHT), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.25)
	I.add("at_up", [I.key(KEY_UP), I.key(KEY_W), I.joy_button(JOY_BUTTON_DPAD_UP), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.25)
	I.add("at_down", [I.key(KEY_DOWN), I.key(KEY_S), I.joy_button(JOY_BUTTON_DPAD_DOWN), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.25)
	I.add("at_a", [I.key(KEY_SPACE), I.key(KEY_J), I.key(KEY_ENTER), I.joy_button(JOY_BUTTON_A)])
	I.add("at_b", [I.key(KEY_BACKSPACE), I.joy_button(JOY_BUTTON_B)])
	I.add("at_x", [I.key(KEY_K), I.joy_button(JOY_BUTTON_X)])
	I.add("at_y", [I.key(KEY_L), I.joy_button(JOY_BUTTON_Y)])
	I.add("at_prev", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("at_next", [I.key(KEY_E), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("at_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# =================================================================== Takt =====================

func _physics_process(_delta: float) -> void:
	if auto_step:
		tick()


func tick() -> void:
	if state != State.PLAY:
		return
	if game.mode == "play" and Input.is_action_just_pressed("at_pause") and input_block <= 0.0:
		_pause()
		return
	input_block = maxf(input_block - ATDefs.DT, 0.0)
	_read_input()
	game.step()
	_handle_events()
	_after_step()


func _read_input() -> void:
	var blocked := input_block > 0.0
	game.in_move = Input.get_vector("at_left", "at_right", "at_up", "at_down") if not blocked else Vector2.ZERO
	game.in_a = Input.is_action_just_pressed("at_a") and not blocked
	game.in_x = Input.is_action_just_pressed("at_x") and not blocked
	game.in_y = Input.is_action_just_pressed("at_y") and not blocked
	game.in_prev = Input.is_action_just_pressed("at_prev") and not blocked
	game.in_next = Input.is_action_just_pressed("at_next") and not blocked
	game.in_advance = false
	if game.mode == "script" and not blocked:
		if Input.is_action_just_pressed("at_a") or Input.is_action_just_pressed("at_b"):
			if hud.reveal():
				game.in_advance = true


func _handle_events() -> void:
	for e: Dictionary in game.events:
		match String(e["t"]):
			"sfx":
				StonehubSound.play(String(e["n"]))
			"music":
				_music_override = String(e["n"])
			"fx":
				view.on_event(e)
			"dead":
				_dead_t = 0.0


func _after_step() -> void:
	# Musik
	var want := _music_override
	if game.mode != "script" and game.crawl == "" and not game.black:
		if _music_override != "" and game.flags.has("intro"):
			_music_override = ""
		want = _room_music()
	if want == "":
		want = _room_music()
	if want != _music:
		_music = want
		StonehubSound.music(want, 0.6)
	# Speichern
	_save_cool = maxf(_save_cool - ATDefs.DT, 0.0)
	if game.save_requested and game.mode == "play" and _save_cool <= 0.0:
		_save()
	# Laden, Gefallen, Abspann
	if game.shop_open and state == State.PLAY:
		_open_shop()
	if game.mode == "dead":
		_dead_t += ATDefs.DT
		if _dead_t > 1.4 and state == State.PLAY:
			_show_dead()
	if game.ending and state == State.PLAY:
		_show_credits()


func _room_music() -> String:
	var m: String = game.meta.get("music", "music_athena")
	if game.meta.has("boss") and game.flags.has(String(game.meta.get("boss_flag", ""))):
		m = "music_athena_tempel" if ATWorld.area_of(game.room_id) == "t" else "music_athena_turm"
	return m


func _save() -> void:
	if slot <= 0:
		return
	game.save_requested = false
	_save_cool = 0.8
	ATSave.save_game(slot, game, save_extra)


func _process(delta: float) -> void:
	match state:
		State.PAUSE:
			if Input.is_action_just_pressed("at_pause") and Engine.get_process_frames() != _pause_frame:
				_resume()
			pause_info.queue_redraw()
		State.HELP:
			if (Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept")) \
					and Engine.get_process_frames() != _help_frame:
				StonehubSound.play("at_menu_back")
				_close_help()
		State.CREDITS:
			_credits_t += delta
			credits_label.position.y = 820.0 - _credits_t * 46.0
			var done := credits_label.position.y + credits_label.size.y < 380.0
			if done or (_credits_t > 3.0 and (Input.is_action_just_pressed("sh_accept") or Input.is_action_just_pressed("at_pause"))):
				_end_credits()
		State.TITLE:
			logo.queue_redraw()
		State.SLOTS:
			_process_slot_delete()


# =================================================================== Titelbild ================

func _build_title() -> void:
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(dim)
	logo = _Logo.new()
	title_root.add_child(logo)
	_title_items = []


func _show_title() -> void:
	state = State.TITLE
	view.set_game(demo)
	view.show_player = false
	hud.visible = false
	title_root.visible = true
	view.y_offset = 48.0
	logo.visible = true
	var has_save := ATSave.newest_slot() > 0
	_title_items = ["Weiterspielen", "Neues Spiel", "Laden", "Steuerung", "Hauptmenü"] if has_save \
		else ["Neues Spiel", "Laden", "Steuerung", "Hauptmenü"]
	if title_menu:
		title_menu.queue_free()
	title_menu = ATMenu.new()
	title_root.add_child(title_menu)
	var h := 40.0 + _title_items.size() * ATMenu.ROW_H
	title_menu.setup("", "", _title_items, [], "Hauptmenü", Rect2(340, 400, 600, h), false)
	title_menu.chosen.connect(_on_title)
	title_menu.back.connect(_to_main_menu)
	title_menu.open(0)
	slot_menu.close()
	if _music != "music_athena_finale":
		_music = "music_athena_finale"
		StonehubSound.music(_music, 0.6)


func _on_title(i: int) -> void:
	match String(_title_items[i]):
		"Weiterspielen":
			var s := ATSave.newest_slot()
			if s > 0:
				_load_slot(s)
			else:
				StonehubSound.play("at_error")
		"Neues Spiel":
			_open_slots("neu")
		"Laden":
			_open_slots("laden")
		"Steuerung":
			_open_help(State.TITLE)
		"Hauptmenü":
			_to_main_menu()


func _to_main_menu() -> void:
	if state == State.PLAY or state == State.PAUSE:
		_save()
	get_tree().change_scene_to_file(MAIN_MENU)


# =================================================================== Spielstände ==============

func _build_slots() -> void:
	slot_menu = ATMenu.new()
	ui.add_child(slot_menu)
	slot_menu.setup("SPIELSTAND", "WÄHLE EINEN PLATZ · X LÖSCHT", ["", "", ""], ["", "", ""], "Zurück",
		Rect2(120, 220, 1040, 360))
	slot_menu.chosen.connect(_on_slot)
	slot_menu.back.connect(func() -> void:
		slot_menu.close()
		_show_title())
	slot_menu.close()


func _open_slots(mode: String) -> void:
	_slot_mode = mode
	state = State.SLOTS
	title_menu.close()
	logo.visible = false
	_refresh_slots()
	slot_menu.open(0)


func _refresh_slots() -> void:
	for e in ATSave.list_slots():
		var i := int(e["slot"]) - 1
		var name := "PLATZ %d" % (i + 1)
		var det := String(e["name"]).to_upper()
		if e["ok"]:
			det = "%s · %d HERZEN · %s%s" % [String(e["name"]), int(e["herzen"]), ATSave.time_text(float(e["zeit"])),
				" · FERTIG" if e["fertig"] else ""]
		slot_menu.set_item(i, name)
		slot_menu.set_detail(i, det)


func _process_slot_delete() -> void:
	if state == State.SLOTS and slot_menu.active and Input.is_action_just_pressed("at_x"):
		var s := slot_menu.index + 1
		if ATSave.exists(s):
			_ask("Platz %d löschen?" % s, "loeschen_%d" % s)


func _on_slot(i: int) -> void:
	var s := i + 1
	var info: Dictionary = ATSave.list_slots()[i]
	if _slot_mode == "neu":
		if info["exists"]:
			_ask("Platz %d überschreiben?" % s, "neu_%d" % s)
		else:
			_new_game(s)
	else:
		if info["ok"]:
			_load_slot(s)
		else:
			StonehubSound.play("at_error")


func _build_confirm() -> void:
	confirm_menu = ATMenu.new()
	ui.add_child(confirm_menu)
	confirm_menu.setup("", "", ["Nein", "Ja"], [], "Zurück", Rect2(390, 300, 500, 200))
	confirm_menu.chosen.connect(_on_confirm)
	confirm_menu.back.connect(func() -> void: _on_confirm(0))
	confirm_menu.close()
	var t := PixelText.new("", 4.0, StonehubStyle.TEXT)
	t.name = "Frage"
	t.position = Vector2(430, 250)
	confirm_menu.add_child(t)


func _ask(question: String, action: String) -> void:
	_confirm_action = action
	(confirm_menu.get_node("Frage") as PixelText).text = question.to_upper()
	slot_menu.active = false
	state = State.CONFIRM
	confirm_menu.open(0)


func _on_confirm(i: int) -> void:
	confirm_menu.close()
	var a := _confirm_action
	state = State.SLOTS
	if i == 1:
		var parts := a.split("_")
		var s := parts[1].to_int()
		if parts[0] == "neu":
			_new_game(s)
			return
		if parts[0] == "loeschen":
			ATSave.delete_slot(s)
			StonehubSound.play("at_menu_back")
	_refresh_slots()
	slot_menu.open(slot_menu.index)


func _new_game(s: int) -> void:
	slot = s
	save_extra = {}
	game = ATGame.new()
	game.new_game()
	_start_play()
	_save()


func _load_slot(s: int) -> void:
	game = ATGame.new()
	var ex := ATSave.load_game(s, game)
	if ex.is_empty():
		StonehubSound.play("at_error")
		_refresh_slots()
		return
	slot = s
	save_extra = ex
	_start_play()


func _start_play() -> void:
	slot_menu.close()
	title_menu.close()
	title_root.visible = false
	view.set_game(game)
	view.show_player = true
	view.y_offset = ATDefs.HUD_H * ATDefs.SCALE
	hud.set_game(game)
	hud.visible = true
	state = State.PLAY
	input_block = INPUT_BLOCK
	_music_override = ""
	_music = ""


# =================================================================== Steuerung ================

func _build_help() -> void:
	help_root = Control.new()
	help_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(help_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.06, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_root.add_child(dim)
	var p := ATMenu.make_panel()
	p.position = Vector2(170, 90)
	p.size = Vector2(940, 600)
	help_root.add_child(p)
	var t := PixelText.new("STEUERUNG", 7.0, StonehubStyle.TEXT)
	t.position = Vector2(210, 120)
	help_root.add_child(t)
	var rows := [
		["Steuerkreuz / linker Stick", "Gehen"],
		["A", "Schwert · Sprechen · Untersuchen · Truhe öffnen"],
		["X", "Bogen (Steinaugen reagieren nur auf Pfeile)"],
		["Y", "Gewählten Zauber wirken"],
		["LB / RB", "Zauber wählen"],
		["A / B", "Text weiter"],
		["Start", "Pause mit Ziel, Karte und Gegenständen"],
		["", ""],
		["Steingeschoss", "Kurzer Steinwurf, betäubt Gegner · 1 Magie"],
		["Steinblock", "Block vor dir: Platten, Gruben, Laser · 4 Magie"],
		["Steinhaut", "Halber Schaden, schützt vor Strom · 6 Magie"],
		["Beben", "Betäubt Gegner, bricht rissige Wände · 8 Magie"],
	]
	for i in rows.size():
		var a := Label.new()
		a.text = rows[i][0]
		a.add_theme_font_size_override("font_size", 24)
		a.add_theme_color_override("font_color", StonehubStyle.ACCENT)
		a.position = Vector2(210, 210 + i * 36)
		help_root.add_child(a)
		var b := Label.new()
		b.text = rows[i][1]
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_color_override("font_color", StonehubStyle.TEXT)
		b.position = Vector2(560, 210 + i * 36)
		help_root.add_child(b)
	var f := Node2D.new()
	f.position = Vector2(210, 732)
	help_root.add_child(f)
	f.add_child(ATMenu.button_hint("B", "Zurück", 0.0))
	help_root.visible = false


func _open_help(from: State) -> void:
	_help_from = from
	state = State.HELP
	title_menu.close()
	pause_menu.close()
	help_root.visible = true
	_help_frame = Engine.get_process_frames()


func _close_help() -> void:
	help_root.visible = false
	if _help_from == State.PAUSE:
		state = State.PAUSE
		pause_menu.open(1)
		pause_info.visible = true
	else:
		_show_title()


# =================================================================== Pause ====================

func _build_pause() -> void:
	pause_menu = ATMenu.new()
	ui.add_child(pause_menu)
	pause_menu.setup("PAUSE", "", ["Weiter", "Steuerung", "Hauptmenü"], [], "Weiter", Rect2(60, 140, 420, 360))
	pause_menu.chosen.connect(_on_pause)
	pause_menu.back.connect(_resume)
	pause_menu.close()
	pause_info = _PauseInfo.new()
	pause_info.main = self
	ui.add_child(pause_info)
	pause_info.visible = false


func _pause() -> void:
	state = State.PAUSE
	_pause_frame = Engine.get_process_frames()
	pause_menu.open(0)
	pause_info.visible = true
	StonehubSound.dim_music(true)
	StonehubSound.play("at_menu_accept")


func _resume() -> void:
	pause_menu.close()
	pause_info.visible = false
	state = State.PLAY
	input_block = INPUT_BLOCK
	StonehubSound.dim_music(false)


func _on_pause(i: int) -> void:
	match i:
		0:
			_resume()
		1:
			pause_info.visible = false
			_open_help(State.PAUSE)
		2:
			StonehubSound.dim_music(false)
			_to_main_menu()


# =================================================================== Laden (Tilda) ============

func _build_shop() -> void:
	shop_menu = ATMenu.new()
	ui.add_child(shop_menu)
	var names: Array = []
	var prices: Array = []
	for it: Dictionary in ATGame.SHOP:
		names.append(String(it["name"]))
		prices.append("%d KIESEL" % int(it["preis"]))
	names.append("Nichts, danke")
	prices.append("")
	shop_menu.setup("TILDAS LADEN", "", names, prices, "Fertig", Rect2(250, 150, 780, 420))
	shop_menu.chosen.connect(_on_shop)
	shop_menu.back.connect(_close_shop)
	shop_menu.close()
	shop_note = Label.new()
	shop_note.add_theme_font_size_override("font_size", 24)
	shop_note.add_theme_color_override("font_color", Color8(255, 230, 160))
	shop_note.position = Vector2(290, 520)
	shop_menu.add_child(shop_note)


func _open_shop() -> void:
	state = State.SHOP
	shop_note.text = "Du hast %d Kiesel." % game.kiesel
	shop_menu.open(0)


func _on_shop(i: int) -> void:
	if i >= ATGame.SHOP.size():
		_close_shop()
		return
	var why := game.shop_reason(i)
	if why != "":
		shop_note.text = why
		StonehubSound.play("at_error")
		return
	game.shop_buy(i)
	_handle_events()
	shop_note.text = "Danke! Du hast noch %d Kiesel." % game.kiesel
	game.save_requested = true


func _close_shop() -> void:
	shop_menu.close()
	game.shop_done()
	state = State.PLAY
	input_block = INPUT_BLOCK


# =================================================================== Gefallen =================

func _build_dead() -> void:
	dead_menu = ATMenu.new()
	ui.add_child(dead_menu)
	dead_menu.setup("GEFALLEN", "DER STEINMAGIER STEHT WIEDER AUF ...", ["Weiter", "Hauptmenü"], [], "Weiter")
	dead_menu.chosen.connect(_on_dead)
	dead_menu.back.connect(func() -> void: _on_dead(0))
	dead_menu.close()


func _show_dead() -> void:
	state = State.DEAD
	dead_menu.open(0)


func _on_dead(i: int) -> void:
	dead_menu.close()
	game.continue_after_death()
	state = State.PLAY
	input_block = INPUT_BLOCK
	_save()
	if i == 1:
		_to_main_menu()


# =================================================================== Abspann ==================

func _build_credits() -> void:
	credits_root = Control.new()
	credits_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	credits_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(credits_root)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	credits_root.add_child(bg)
	credits_label = Label.new()
	credits_label.add_theme_font_size_override("font_size", 30)
	credits_label.add_theme_color_override("font_color", Color8(220, 236, 255))
	credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits_label.size = Vector2(1280, 100)
	credits_root.add_child(credits_label)
	credits_root.visible = false


func _show_credits() -> void:
	state = State.CREDITS
	_credits_t = 0.0
	var lines := [
		"ATHENA", "", "Die Rettung der Wächterin", "", "", "",
		"Athena wacht wieder über das Tal Kieselgrund.",
		"Der Regen kommt, wenn er gebraucht wird.",
		"Und nachts leuchtet der Turm wieder blau.", "", "", "",
		"Ein Abenteuer für Stonehub", "", "",
		"Spielzeit  %s" % ATSave.time_text(game.play_time),
		"Bezwungene Gegner  %d" % game.kills,
		"Gefallen  %d-mal" % game.deaths,
		"Herzen  %d" % (game.max_hp / 4), "", "", "",
		"Danke fürs Spielen!", "", "",
		"(Du kannst das Tal weiter erkunden.)",
	]
	credits_label.text = "\n".join(lines)
	credits_label.size = Vector2(1280, lines.size() * 42)
	credits_label.position = Vector2(0, 820)
	credits_root.visible = true
	_music = "music_athena_finale"
	StonehubSound.music(_music, 1.0)


func _end_credits() -> void:
	credits_root.visible = false
	game.finish_ending()
	state = State.PLAY
	input_block = INPUT_BLOCK
	_save()


# =================================================================== Innere Klassen ===========

## Schriftzug auf dem Titelbild
class _Logo:
	extends Control
	var _t := 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta

	func _draw() -> void:
		var text := "ATHENA"
		var px := 18.0
		var img := PixelFont.make_image(text)
		var w := img.get_width() * px
		var x0 := 640.0 - w * 0.5
		var y0 := 110.0 + sin(_t * 1.2) * 4.0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a < 0.5:
					continue
				var p := Vector2(x0 + x * px, y0 + y * px)
				draw_rect(Rect2(p + Vector2(6, 8), Vector2(px, px)), Color(0, 0, 0, 0.5))
				draw_rect(Rect2(p - Vector2(4, 4), Vector2(px + 8, px + 8)), Color8(20, 40, 90))
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a < 0.5:
					continue
				var p2 := Vector2(x0 + x * px, y0 + y * px)
				var k := float(y) / img.get_height()
				var c := Color8(140, 230, 255).lerp(Color8(60, 120, 220), k)
				draw_rect(Rect2(p2, Vector2(px, px)), c)
				if y == 0 or img.get_pixel(x, y - 1).a < 0.5:
					draw_rect(Rect2(p2, Vector2(px, 4)), Color8(230, 250, 255))
		var sub := PixelFont.make_image("DIE RETTUNG DER WÄCHTERIN")
		var sp := 4.0
		var sx := 640.0 - sub.get_width() * sp * 0.5
		for y in sub.get_height():
			for x in sub.get_width():
				if sub.get_pixel(x, y).a > 0.5:
					draw_rect(Rect2(Vector2(sx + x * sp, 260 + y * sp) + Vector2(3, 3), Vector2(sp, sp)), Color(0, 0, 0, 0.6))
					draw_rect(Rect2(Vector2(sx + x * sp, 260 + y * sp), Vector2(sp, sp)), Color8(255, 220, 130))
		var a := 0.5 + 0.5 * sin(_t * 2.0)
		draw_circle(Vector2(x0 - 40, y0 + 60), 6 + a * 3, Color(0.5, 0.9, 1.0, 0.5 + 0.4 * a))
		draw_circle(Vector2(x0 + w + 40, y0 + 60), 6 + a * 3, Color(0.5, 0.9, 1.0, 0.5 + 0.4 * a))


## Pause: Ziel, Gegenstände und Karte des Gebiets
class _PauseInfo:
	extends Control
	var main

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var g: ATGame = main.game
		var p := Rect2(510, 60, 720, 660)
		draw_rect(p.grow(2), Color(StonehubStyle.ACCENT, 0.35))
		draw_rect(p, Color(0.07, 0.10, 0.09, 0.95))
		var font := ThemeDB.fallback_font
		draw_string(font, p.position + Vector2(30, 46), "Ziel", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, StonehubStyle.ACCENT)
		draw_multiline_string(font, p.position + Vector2(30, 84), g.objective(), HORIZONTAL_ALIGNMENT_LEFT, 660, 24, 3,
			StonehubStyle.TEXT)
		# Gegenstände
		draw_string(font, p.position + Vector2(30, 176), "Ausrüstung", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, StonehubStyle.ACCENT)
		var items := ["schwert", "bogen", "steingeschoss", "steinblock", "steinhaut", "beben", "kern"]
		for i in items.size():
			var id: String = items[i]
			var have := g.flags.has(id)
			var r := ATArt.r("item/" + id)
			var at := p.position + Vector2(30 + i * 94, 196)
			draw_rect(Rect2(at, Vector2(80, 80)), Color(1, 1, 1, 0.06))
			if have:
				draw_texture_rect_region(ATArt.tex, Rect2(at + Vector2(8, 8), Vector2(64, 64)), r)
		var info := "Herzen %d   ·   Kiesel %d   ·   Pfeile %d   ·   Spielzeit %s" % [g.max_hp / 4, g.kiesel, g.arrows,
			ATSave.time_text(g.play_time)]
		draw_string(font, p.position + Vector2(30, 310), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, StonehubStyle.TEXT_DIM)
		# Karte
		var area := ATWorld.area_of(g.room_id)
		if area == "in":
			area = "ow"
		draw_string(font, p.position + Vector2(30, 362), "Karte · " + String(ATWorld.AREA_NAMES.get(area, "")),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 26, StonehubStyle.ACCENT)
		var cells := {}
		var maxv := Vector2i(0, 0)
		for id2: String in ATWorld.ROOMS:
			if ATWorld.area_of(id2) != area:
				continue
			var gp := ATWorld.grid_pos(id2)
			if gp.x < 0:
				continue
			cells[gp] = id2
			maxv = Vector2i(maxi(maxv.x, gp.x), maxi(maxv.y, gp.y))
		var cw := 92.0
		var ch := 52.0
		var origin := p.position + Vector2(30, 384)
		var cur := g.room_id
		if ATWorld.area_of(cur) == "in":
			cur = String(ATWorld.room(cur).get("exits", {}).get("S", {}).get("to", "ow_2_2"))
		for gp2: Vector2i in cells:
			var id3: String = cells[gp2]
			var rr := Rect2(origin + Vector2(gp2.x * (cw + 6), gp2.y * (ch + 6)), Vector2(cw, ch))
			var seen := g.visited.has(id3)
			draw_rect(rr, Color8(60, 120, 80) if seen else Color(1, 1, 1, 0.06))
			if id3 == cur and int(Time.get_ticks_msec() / 300) % 2 == 0:
				draw_rect(rr.grow(-14), Color8(255, 230, 120))
			if ATWorld.room(id3).has("boss") and seen:
				draw_circle(rr.get_center() + Vector2(30, -14), 6, Color8(220, 70, 70))

