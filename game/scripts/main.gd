extends Control
## Stonehub – Hauptmenü, Optionen und „Über Stonehub“.
##
## Menüregeln (Projektbeschreibung):
##   - Liste, mit linkem Stick und Steuerkreuz hoch/runter
##   - letzter Eintrag immer „Über Stonehub“, vorletzter „Optionen“, darüber die Spiele
##   - Optionen: erster Reiter „Info“ mit installierter Version
## Energie (spezifikation/stonehub-technik.md):
##   - Low-Processor-Mode: ohne Eingabe wird nichts neu gezeichnet
##   - Animationen nur bei Eingaben
## Starter-Schnittstelle (spezifikation/starter.md):
##   - STONEHUB_VERSION / STONEHUB_HOME kommen vom Starter
##   - sobald das Menü gezeichnet ist: Datei $STONEHUB_HOME/tmp/ready (Inhalt: Version)
##   - „Jetzt nach Updates suchen“: Beenden mit Exit-Code 10

const EXIT_CHECK_UPDATES := 10

const REPEAT_DELAY := 0.35
const REPEAT_RATE := 0.11
const ANIM_TIME := 0.12

const LEFT := 120.0
const MENU_TOP := 240.0
const ROW_H := 66.0
const ROW_W := 560.0

const UPDATE_TEXT := "Jetzt nach Updates suchen"

## Eigene Spiele, Reihenfolge = Menüreihenfolge. Eintrag: {"name": "...", "scene": "res://..."}
var games: Array[Dictionary] = []

var version := ""
var screen := ""

var menu_root: Control
var menu_items: Array[String] = []
var menu_labels: Array[Label] = []
var menu_index := 0
var menu_highlight: Panel

var options_root: Control
var update_label: Label
var about_root: Control

var hint_accept: Control
var hint_back: Control

var hold_dir := 0
var hold_time := 0.0
var hold_next := 0.0
var tween: Tween
var leaving := false


func _ready() -> void:
	_setup_input()
	version = _detect_version()
	_build_menu()
	_build_options()
	_build_about()
	_build_footer()
	_show("menu")
	_update_menu(false)
	# Erst wenn das Menü wirklich gezeichnet wurde, gilt die Version als funktionsfähig.
	await _await_drawn()
	_signal_ready()


func _draw() -> void:
	StonehubStyle.draw_background(self, size)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


# --- Eingabe ---------------------------------------------------------------
# Abgefragt in _process statt über Ereignisse: Ein gehaltener Stick schickt laufend neue
# Ereignisse, die jedes Mal als „gedrückt“ gelten würden. Der Aktionszustand ändert sich
# dagegen nur beim Überschreiten der Totzone. _process zeichnet nichts neu.

func _setup_input() -> void:
	_add_action("sh_up", [_key(KEY_UP), _key(KEY_W), _joy_button(JOY_BUTTON_DPAD_UP), _joy_axis(JOY_AXIS_LEFT_Y, -1.0)])
	_add_action("sh_down", [_key(KEY_DOWN), _key(KEY_S), _joy_button(JOY_BUTTON_DPAD_DOWN), _joy_axis(JOY_AXIS_LEFT_Y, 1.0)])
	_add_action("sh_accept", [_key(KEY_ENTER), _key(KEY_KP_ENTER), _key(KEY_SPACE), _joy_button(JOY_BUTTON_A)])
	_add_action("sh_back", [_key(KEY_ESCAPE), _key(KEY_BACKSPACE), _joy_button(JOY_BUTTON_B)])


func _add_action(action: String, events: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.5)
	for e: InputEvent in events:
		InputMap.action_add_event(action, e)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _joy_button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = button
	return e


func _joy_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = value
	return e


func _process(delta: float) -> void:
	if leaving:
		return
	var up := Input.is_action_pressed("sh_up")
	var down := Input.is_action_pressed("sh_down")
	var dir := 0
	if up != down:
		dir = -1 if up else 1
	if dir != hold_dir:
		hold_dir = dir
		hold_time = 0.0
		hold_next = REPEAT_DELAY
		if dir != 0:
			_move(dir)
	elif dir != 0:
		hold_time += delta
		while hold_time >= hold_next:
			_move(dir)
			hold_next += REPEAT_RATE

	if Input.is_action_just_pressed("sh_accept"):
		_accept()
	elif Input.is_action_just_pressed("sh_back"):
		_back()


func _move(dir: int) -> void:
	if screen != "menu":
		return
	var new_index := clampi(menu_index + dir, 0, menu_items.size() - 1)
	if new_index != menu_index:
		menu_index = new_index
		_update_menu(true)


func _accept() -> void:
	match screen:
		"menu":
			var item := menu_items[menu_index]
			if item == "Optionen":
				_show("options")
			elif item == "Über Stonehub":
				_show("about")
			elif menu_index < games.size():
				get_tree().change_scene_to_file(games[menu_index]["scene"])
		"options":
			_request_update_check()


func _back() -> void:
	if screen != "menu":
		_show("menu")


# --- Bildschirme -----------------------------------------------------------

func _show(name: String) -> void:
	screen = name
	menu_root.visible = name == "menu"
	options_root.visible = name == "options"
	about_root.visible = name == "about"
	hint_accept.visible = name != "about"
	hint_back.visible = name != "menu"
	if name == "options":
		update_label.text = UPDATE_TEXT


func _full_rect() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _place(parent: Control, node: Control, pos: Vector2, node_size: Vector2 = Vector2.ZERO) -> void:
	parent.add_child(node)
	node.position = pos
	if node_size != Vector2.ZERO:
		node.size = node_size


func _build_header(parent: Control, title: String, subtitle: String) -> void:
	_place(parent, StonehubStyle.make_title(title, 56), Vector2(LEFT, 70))
	_place(parent, StonehubStyle.make_label(subtitle, 22, StonehubStyle.TEXT_DIM), Vector2(LEFT + 4, 146))


func _build_menu() -> void:
	menu_root = _full_rect()
	_build_header(menu_root, "STONEHUB", "Spielesammlung")

	menu_highlight = StonehubStyle.make_highlight()
	_place(menu_root, menu_highlight, Vector2(LEFT, MENU_TOP), Vector2(ROW_W, ROW_H))

	menu_items.clear()
	for g in games:
		menu_items.append(g["name"])
	menu_items.append("Optionen")
	menu_items.append("Über Stonehub")

	for i in menu_items.size():
		var l := StonehubStyle.make_label(menu_items[i], 34)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_place(menu_root, l, Vector2(LEFT + 28, MENU_TOP + i * ROW_H), Vector2(ROW_W - 40, ROW_H))
		menu_labels.append(l)


func _update_menu(animate: bool) -> void:
	var target := Vector2(LEFT, MENU_TOP + menu_index * ROW_H)
	if tween:
		tween.kill()
	if animate:
		tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(menu_highlight, "position", target, ANIM_TIME)
	else:
		menu_highlight.position = target
	for i in menu_labels.size():
		var l := menu_labels[i]
		var selected := i == menu_index
		l.add_theme_color_override("font_color", StonehubStyle.TEXT if selected else StonehubStyle.TEXT_DIM)
		var x := LEFT + (36.0 if selected else 28.0)
		if animate:
			tween.tween_property(l, "position:x", x, ANIM_TIME)
		else:
			l.position.x = x


func _build_options() -> void:
	options_root = _full_rect()
	_build_header(options_root, "Optionen", "Einstellungen und Informationen")

	# Reiter – „Info“ ist immer der erste.
	_place(options_root, StonehubStyle.make_label("Info", 28), Vector2(LEFT, 196))
	var underline := ColorRect.new()
	underline.color = StonehubStyle.ACCENT
	_place(options_root, underline, Vector2(LEFT, 238), Vector2(56, 3))

	var panel := StonehubStyle.make_panel()
	_place(options_root, panel, Vector2(LEFT, 262), Vector2(1040, 330))

	var rows := [
		["Installierte Version", version],
		["Engine", "Godot " + Engine.get_version_info()["string"]],
		["Spielstände", OS.get_user_data_dir()],
	]
	for i in rows.size():
		var y := 290.0 + i * 52.0
		_place(options_root, StonehubStyle.make_label(rows[i][0], 24, StonehubStyle.TEXT_DIM), Vector2(LEFT + 32, y))
		var value := StonehubStyle.make_label(rows[i][1], 24)
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_place(options_root, value, Vector2(LEFT + 330, y), Vector2(690, 34))

	var hl := StonehubStyle.make_highlight()
	_place(options_root, hl, Vector2(LEFT + 20, 500), Vector2(640, ROW_H - 6))
	update_label = StonehubStyle.make_label(UPDATE_TEXT, 28)
	update_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(options_root, update_label, Vector2(LEFT + 52, 500), Vector2(600, ROW_H - 6))


func _build_about() -> void:
	about_root = _full_rect()
	_build_header(about_root, "Über Stonehub", "Version " + version)

	var panel := StonehubStyle.make_panel()
	_place(about_root, panel, Vector2(LEFT, 210), Vector2(1040, 300))

	var text := StonehubStyle.make_label(
		"Stonehub ist eine Sammlung kleiner Spiele für das Steam Deck.\n\n"
		+ "Erstellt mit der Godot Engine (godotengine.org).\n"
		+ "Godot Engine: © 2014-present Godot Engine contributors,\n"
		+ "© 2007-2014 Juan Linietsky, Ariel Manzur. MIT-Lizenz –\n"
		+ "der vollständige Lizenztext liegt als LICENSE-GODOT.txt bei.", 24)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(about_root, text, Vector2(LEFT + 32, 240), Vector2(980, 250))


func _build_footer() -> void:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 28)
	add_child(footer)
	footer.position = Vector2(LEFT, 712)
	hint_accept = _hint("A", "Auswählen")
	hint_back = _hint("B", "Zurück")
	footer.add_child(hint_accept)
	footer.add_child(hint_back)


func _hint(button: String, text: String) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var icon := Panel.new()
	icon.custom_minimum_size = Vector2(34, 34)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.10)
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(17)
	icon.add_theme_stylebox_override("panel", sb)
	var letter := StonehubStyle.make_label(button, 18)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.add_child(letter)
	box.add_child(icon)
	var l := StonehubStyle.make_label(text, 22, StonehubStyle.TEXT_DIM)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(l)
	return box


# --- Starter-Schnittstelle -------------------------------------------------

func _detect_version() -> String:
	var v := OS.get_environment("STONEHUB_VERSION").strip_edges()
	if v != "":
		return v
	var file := OS.get_executable_path().get_base_dir().path_join("VERSION")
	if FileAccess.file_exists(file):
		return FileAccess.get_file_as_string(file).strip_edges()
	return str(ProjectSettings.get_setting("application/config/version", "dev"))


func _signal_ready() -> void:
	var home := OS.get_environment("STONEHUB_HOME")
	if home == "":
		return  # ohne Starter gestartet (z. B. im Editor)
	var dir := home.path_join("tmp")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("ready"), FileAccess.WRITE)
	if f:
		f.store_string(version)
		f.close()


func _request_update_check() -> void:
	if OS.get_environment("STONEHUB_HOME") == "":
		update_label.text = "Nur über den Starter möglich"
		return
	leaving = true
	update_label.text = "Starte Update-Suche…"
	await _await_drawn()
	get_tree().quit(EXIT_CHECK_UPDATES)


## Wartet, bis das aktuelle Bild sicher gezeichnet ist (funktioniert auch ohne Bildschirm).
func _await_drawn() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
