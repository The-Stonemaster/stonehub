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
## Liste: feste Zeilenhöhe und Schriftgröße, höchstens MENU_ROWS Zeilen sichtbar; bei mehr Einträgen
##   blättert sie mit der Auswahl und blendet oben/unten weich aus, wo weitere Einträge folgen.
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
const MENU_FONT := 34
const MENU_ROWS := 7          ## sichtbare Zeilen: 7 × 66 px, endet bei y = 702 über der Tastenzeile
const MENU_MARGIN := 2        ## so viele Einträge bleiben beim Blättern über/unter der Auswahl sichtbar
const MENU_FADE := 120.0      ## Länge der Ausblendung oben/unten in px, wo weitere Einträge folgen
const FOOTER_Y := 712.0
const ROW_W := 560.0

## Blendet die Liste oben und unten weich aus (Bildschirm-y im 1280×800-Raster, Länge 0 = keine Ausblendung).
const FADE_SHADER := """
shader_type canvas_item;

uniform float top_edge = 240.0;
uniform float bottom_edge = 702.0;
uniform float fade_top = 0.0;
uniform float fade_bottom = 0.0;

varying float screen_y;

void vertex() {
	screen_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	float a = 1.0;
	if (fade_top > 0.0) {
		a *= smoothstep(top_edge, top_edge + fade_top, screen_y);
	}
	if (fade_bottom > 0.0) {
		a *= 1.0 - smoothstep(bottom_edge - fade_bottom, bottom_edge, screen_y);
	}
	COLOR.a *= a;
}
"""

const UPDATE_TEXT := "Jetzt nach Updates suchen"
const TABS := ["Info", "Ton"]
const VOLUME_ROWS := [["musik", "Musik"], ["effekte", "Effekte"]]
const MUSIC := "music_hub"

## Eigene Spiele, Reihenfolge = Menüreihenfolge: das neueste Spiel steht oben, neue Spiele also vorn einfügen.
## Eintrag: {"name": "...", "scene": "res://..."}
var games: Array[Dictionary] = [
	{"name": "Kehrwerk", "scene": "res://games/kehrwerk/kehrwerk.tscn"},
	{"name": "Schlidderstein", "scene": "res://games/schlidderstein/schlidderstein.tscn"},
	{"name": "Steingott", "scene": "res://games/steingott/steingott.tscn"},
	{"name": "Goldgestein", "scene": "res://games/goldgestein/goldgestein.tscn"},
	{"name": "Stonecart", "scene": "res://games/stonecart/stonecart.tscn"},
	{"name": "Orbitwerk", "scene": "res://games/orbitwerk/orbitwerk.tscn"},
	{"name": "Pokestein", "scene": "res://games/pokestein/pokestein.tscn"},
	{"name": "Athena", "scene": "res://games/athena/athena.tscn"},
	{"name": "Schwimmstein", "scene": "res://games/schwimmstein/schwimmstein.tscn"},
	{"name": "Jumpocalypse", "scene": "res://games/jumpocalypse/jumpocalypse.tscn"},
	{"name": "Steinclicker", "scene": "res://games/steinclicker/steinclicker.tscn"},
	{"name": "Mondwerk", "scene": "res://games/mondwerk/mondwerk.tscn"},
	{"name": "CS:NO", "scene": "res://games/csno/csno.tscn"},
	{"name": "Poly-evolve", "scene": "res://games/polyevolve/polyevolve.tscn"},
	{"name": "Steinfall", "scene": "res://games/steinfall/steinfall.tscn"},
	{"name": "Alge Alge Alge", "scene": "res://games/alge/alge.tscn"},
	{"name": "Würfelwelt", "scene": "res://games/wuerfelwelt/wuerfelwelt.tscn"},
	{"name": "Tractioneer", "scene": "res://games/tractioneer/tractioneer.tscn"},
	{"name": "Galactic Crystal", "scene": "res://games/galactic/galactic.tscn"},
	{"name": "Bodenlos", "scene": "res://games/bodenlos/bodenlos.tscn"},
]

var version := ""
var screen := ""

var menu_root: Control
var menu_items: Array[String] = []
var menu_labels: Array[Label] = []
var menu_index := 0
var menu_highlight: Panel
var menu_list: Control         ## Einträge und Auswahlbalken; wird zum Blättern verschoben
var menu_fade: ShaderMaterial  ## Ausblendung oben/unten, gilt für alles in menu_list
var menu_first := 0            ## oberster sichtbarer Eintrag (Ziel beim Blättern)
var menu_scroll := 0.0         ## aktuelle Verschiebung der Liste in px (während der Animation zwischen den Zielen)

var options_root: Control
var update_label: Label
var options_tab := 0     ## 0 = Info, 1 = Ton
var options_focus := 1   ## 0 = Reiterleiste, ab 1 = Zeilen des Reiters
var tab_labels: Array[Label] = []
var tab_x: Array[float] = []
var tab_underline: ColorRect
var tab_highlight: Panel
var row_highlight: Panel
var info_page: Control
var sound_page: Control
var volume_widgets: Array[Dictionary] = []
var options_tween: Tween
var hold_h := 0
var hold_h_time := 0.0
var hold_h_next := 0.0
var about_root: Control

var hint_accept: Control
var hint_back: Control

var hold_dir := 0
var hold_time := 0.0
var hold_next := 0.0
var tween: Tween
var leaving := false


func _ready() -> void:
	# Spiele schalten den Stromsparmodus ab; zurück im Menü gilt er wieder.
	OS.low_processor_usage_mode = true
	StonehubSound.music(MUSIC, 1.5)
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
	StonehubInput.ensure_menu_actions()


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

	# Waagerecht (Reiter, Lautstärke) – nur in den Optionen, ebenfalls mit Wiederholung
	var hdir := 0
	if screen == "options":
		var l := Input.is_action_pressed("sh_left")
		var r := Input.is_action_pressed("sh_right")
		if l != r:
			hdir = -1 if l else 1
	if hdir != hold_h:
		hold_h = hdir
		hold_h_time = 0.0
		hold_h_next = REPEAT_DELAY
		if hdir != 0:
			_option_horizontal(hdir)
	elif hdir != 0:
		hold_h_time += delta
		while hold_h_time >= hold_h_next:
			_option_horizontal(hdir)
			hold_h_next += REPEAT_RATE
	if screen == "options":
		if Input.is_action_just_pressed("sh_tab_prev"):
			_option_set_tab(options_tab - 1, true)
		elif Input.is_action_just_pressed("sh_tab_next"):
			_option_set_tab(options_tab + 1, true)

	if Input.is_action_just_pressed("sh_accept"):
		_accept()
	elif Input.is_action_just_pressed("sh_back"):
		_back()


func _move(dir: int) -> void:
	if screen == "options":
		_option_move(dir)
		return
	if screen != "menu":
		return
	var new_index := clampi(menu_index + dir, 0, menu_items.size() - 1)
	if new_index != menu_index:
		menu_index = new_index
		StonehubSound.play("hub_move")
		_update_menu(true)


func _accept() -> void:
	match screen:
		"menu":
			StonehubSound.play("hub_accept")
			var item := menu_items[menu_index]
			if item == "Optionen":
				_show("options")
			elif item == "Über Stonehub":
				_show("about")
			elif menu_index < games.size():
				get_tree().change_scene_to_file(games[menu_index]["scene"])
		"options":
			if options_tab == 0 and options_focus == 1:
				StonehubSound.play("hub_accept")
				_request_update_check()
			elif options_focus == 0:
				options_focus = 1  # A auf der Reiterleiste: in den Reiter hinein
				StonehubSound.play("hub_move")
				_update_options(true)


func _back() -> void:
	if screen != "menu":
		StonehubSound.play("hub_back")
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
		options_tab = 0
		options_focus = 1
		_refresh_volume()
		_update_options(false)


## Bildschirmfüllende Fläche, eingehängt in parent (Standard: das Hauptmenü selbst).
func _full_rect(parent: Node = null) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else self).add_child(c)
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

	menu_items.clear()
	for g in games:
		menu_items.append(g["name"])
	menu_items.append("Optionen")
	menu_items.append("Über Stonehub")

	# Alle Zeilen hängen in menu_list; das Material der Liste (Ausblendung) gilt für jede Zeile.
	var shader := Shader.new()
	shader.code = FADE_SHADER
	menu_fade = ShaderMaterial.new()
	menu_fade.shader = shader
	menu_fade.set_shader_parameter("top_edge", MENU_TOP)
	menu_fade.set_shader_parameter("bottom_edge", list_bottom())
	menu_list = Control.new()
	menu_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_list.material = menu_fade
	_place(menu_root, menu_list, Vector2(0, MENU_TOP))

	menu_highlight = StonehubStyle.make_highlight()
	menu_highlight.use_parent_material = true
	_place(menu_list, menu_highlight, Vector2(LEFT, 0), Vector2(ROW_W, ROW_H))

	for i in menu_items.size():
		var l := StonehubStyle.make_label(menu_items[i], MENU_FONT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.use_parent_material = true
		_place(menu_list, l, Vector2(LEFT + 28, i * ROW_H), Vector2(ROW_W - 40, ROW_H))
		menu_labels.append(l)


## Untere Kante des sichtbaren Listenbereichs (Bildschirm-y).
func list_bottom() -> float:
	return MENU_TOP + MENU_ROWS * ROW_H


## Größte Verschiebung der Liste: letzter Eintrag an der unteren Kante.
func max_scroll() -> float:
	return maxf(0.0, (menu_items.size() - MENU_ROWS) * ROW_H)


## Oberkante eines Eintrags auf dem Bildschirm, wenn das Blättern am Ziel ist.
func row_top_on_screen(i: int) -> float:
	return MENU_TOP + i * ROW_H - menu_first * ROW_H


## Blättert so weit, dass über und unter der Auswahl MENU_MARGIN Einträge zu sehen sind (soweit vorhanden).
func _follow_selection() -> void:
	if menu_index - MENU_MARGIN < menu_first:
		menu_first = menu_index - MENU_MARGIN
	elif menu_index + MENU_MARGIN > menu_first + MENU_ROWS - 1:
		menu_first = menu_index + MENU_MARGIN - (MENU_ROWS - 1)
	menu_first = clampi(menu_first, 0, maxi(0, menu_items.size() - MENU_ROWS))


## Verschiebt die Liste; die Ausblendung wächst mit dem, was oben bzw. unten verborgen ist (bis MENU_FADE).
func _set_menu_scroll(v: float) -> void:
	menu_scroll = v
	menu_list.position.y = MENU_TOP - v
	menu_fade.set_shader_parameter("fade_top", clampf(v, 0.0, MENU_FADE))
	menu_fade.set_shader_parameter("fade_bottom", clampf(max_scroll() - v, 0.0, MENU_FADE))


func _update_menu(animate: bool) -> void:
	_follow_selection()
	var target := Vector2(LEFT, menu_index * ROW_H)
	var scroll_target := menu_first * ROW_H
	if tween:
		tween.kill()
	if animate:
		tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(menu_highlight, "position", target, ANIM_TIME)
		if not is_equal_approx(menu_scroll, scroll_target):
			tween.tween_method(_set_menu_scroll, menu_scroll, scroll_target, ANIM_TIME)
	else:
		menu_highlight.position = target
		_set_menu_scroll(scroll_target)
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

	# Reiter – „Info“ ist immer der erste. Wechsel mit L1/R1 oder links/rechts auf der Reiterleiste.
	tab_highlight = StonehubStyle.make_highlight()
	_place(options_root, tab_highlight, Vector2(LEFT - 12, 190), Vector2(100, 46))
	var x := LEFT
	for i in TABS.size():
		var l := StonehubStyle.make_label(TABS[i], 28)
		_place(options_root, l, Vector2(x, 196))
		tab_labels.append(l)
		tab_x.append(x)
		x += l.get_minimum_size().x + 48.0
	tab_underline = ColorRect.new()
	tab_underline.color = StonehubStyle.ACCENT
	_place(options_root, tab_underline, Vector2(LEFT, 238), Vector2(56, 3))

	var panel := StonehubStyle.make_panel()
	_place(options_root, panel, Vector2(LEFT, 262), Vector2(1040, 330))

	row_highlight = StonehubStyle.make_highlight()
	_place(options_root, row_highlight, Vector2(LEFT + 20, 500), Vector2(640, ROW_H - 6))

	# Reiter „Info“
	info_page = _full_rect(options_root)
	var rows := [
		["Installierte Version", version],
		["Engine", "Godot " + Engine.get_version_info()["string"]],
		["Spielstände", OS.get_user_data_dir()],
	]
	for i in rows.size():
		var y := 290.0 + i * 52.0
		_place(info_page, StonehubStyle.make_label(rows[i][0], 24, StonehubStyle.TEXT_DIM), Vector2(LEFT + 32, y))
		var value := StonehubStyle.make_label(rows[i][1], 24)
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_place(info_page, value, Vector2(LEFT + 330, y), Vector2(690, 34))
	update_label = StonehubStyle.make_label(UPDATE_TEXT, 28)
	update_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(info_page, update_label, Vector2(LEFT + 52, 500), Vector2(600, ROW_H - 6))

	# Reiter „Ton“
	sound_page = _full_rect(options_root)
	for i in VOLUME_ROWS.size():
		var y := 300.0 + i * 76.0
		var name_l := StonehubStyle.make_label(VOLUME_ROWS[i][1], 28)
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_place(sound_page, name_l, Vector2(LEFT + 52, y), Vector2(240, ROW_H - 6))
		var bar := StonehubStyle.make_progress_bar()
		_place(sound_page, bar, Vector2(LEFT + 330, y + 22), Vector2(520, 16))
		var value_l := StonehubStyle.make_label("", 28)
		value_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(sound_page, value_l, Vector2(LEFT + 870, y), Vector2(80, ROW_H - 6))
		volume_widgets.append({"key": VOLUME_ROWS[i][0], "name": name_l, "bar": bar, "value": value_l})
	_place(sound_page, StonehubStyle.make_label("Links/rechts: Lautstärke ändern  ·  L1/R1: Reiter wechseln", 20, StonehubStyle.TEXT_DIM),
		Vector2(LEFT + 52, 540))
	_refresh_volume()


## Zeilen des aktuellen Reiters (ohne die Reiterleiste).
func _option_rows() -> int:
	return 1 if options_tab == 0 else VOLUME_ROWS.size()


func _option_row_y(row: int) -> float:
	return 500.0 if options_tab == 0 else 300.0 + (row - 1) * 76.0


func _option_move(dir: int) -> void:
	var n := clampi(options_focus + dir, 0, _option_rows())
	if n != options_focus:
		options_focus = n
		StonehubSound.play("hub_move")
		_update_options(true)


func _option_horizontal(dir: int) -> void:
	if options_focus == 0:
		_option_set_tab(options_tab + dir, false)
	elif options_tab == 1:
		var key: String = VOLUME_ROWS[options_focus - 1][0]
		var old := StonehubSound.get_volume(key)
		var level := clampi(old + dir, 0, StonehubSound.VOLUME_STEPS)
		if level != old:
			StonehubSound.set_volume(key, level)
			_refresh_volume()
			StonehubSound.play("hub_move")  # hörbare Vorschau (Effekte-Lautstärke)


func _option_set_tab(tab: int, keep_row: bool) -> void:
	tab = clampi(tab, 0, TABS.size() - 1)
	if tab == options_tab:
		return
	options_tab = tab
	if keep_row:
		options_focus = mini(maxi(options_focus, 1), _option_rows())
	StonehubSound.play("hub_move")
	_update_options(true)


func _update_options(animate: bool) -> void:
	info_page.visible = options_tab == 0
	sound_page.visible = options_tab == 1
	for i in tab_labels.size():
		tab_labels[i].add_theme_color_override("font_color", StonehubStyle.TEXT if i == options_tab else StonehubStyle.TEXT_DIM)
	var ul_pos := Vector2(tab_x[options_tab], 238)
	var ul_size := Vector2(tab_labels[options_tab].get_minimum_size().x, 3)
	tab_highlight.visible = options_focus == 0
	tab_highlight.position = Vector2(tab_x[options_tab] - 16, 190)
	tab_highlight.size = Vector2(ul_size.x + 32, 46)
	row_highlight.visible = options_focus > 0
	var row_w := 640.0 if options_tab == 0 else 940.0
	var row_pos := Vector2(LEFT + 20, _option_row_y(maxi(options_focus, 1)))
	for w: Dictionary in volume_widgets:
		var sel := options_tab == 1 and options_focus - 1 == volume_widgets.find(w)
		w["name"].add_theme_color_override("font_color", StonehubStyle.TEXT if sel else StonehubStyle.TEXT_DIM)
		w["value"].add_theme_color_override("font_color", StonehubStyle.TEXT if sel else StonehubStyle.TEXT_DIM)
	if options_tween:
		options_tween.kill()
	if animate:
		options_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		options_tween.tween_property(tab_underline, "position", ul_pos, ANIM_TIME)
		options_tween.tween_property(tab_underline, "size", ul_size, ANIM_TIME)
		options_tween.tween_property(row_highlight, "position", row_pos, ANIM_TIME)
		options_tween.tween_property(row_highlight, "size", Vector2(row_w, ROW_H - 6), ANIM_TIME)
	else:
		tab_underline.position = ul_pos
		tab_underline.size = ul_size
		row_highlight.position = row_pos
		row_highlight.size = Vector2(row_w, ROW_H - 6)


func _refresh_volume() -> void:
	for w: Dictionary in volume_widgets:
		var level := StonehubSound.get_volume(w["key"])
		w["bar"].value = float(level) / StonehubSound.VOLUME_STEPS
		w["value"].text = "Aus" if level == 0 else str(level)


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
	footer.position = Vector2(LEFT, FOOTER_Y)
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
