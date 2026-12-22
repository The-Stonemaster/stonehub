extends Node
## Steingott – Gott-Simulation in einer Pixelwelt: Völker wachsen, forschen, bauen Bahnen, Seewege und
## Flugrouten, handeln und führen Kriege zu Land, zu Wasser, in der Luft und unter Wasser. Der Spieler
## steuert keine Einheiten: Er formt die Welt, setzt Völker aus und greift mit Segen und Katastrophen ein.
##
## Ablauf: Titelbild (Weiterspielen, Neue Welt, Laden, Steuerung, Hauptmenü; dahinter läuft eine
##         Vorführwelt) → Platz wählen → Spiel. Pause mit Start: Weiter, Speichern, Völker, Steuerung,
##         Titelbild, Hauptmenü.
## Aufbau: sg_world.gd Simulation · sg_defs.gd Daten · sg_gen.gd Welterzeugung · sg_nav.gd Wegsuche ·
##         sg_save.gd Spielstände · sg_art.gd Pixelgrafik · sg_map.gd Gelände und Gebiete ·
##         sg_view.gd Städte, Strecken, Einheiten, Effekte · sg_hud.gd Anzeige · sg_overview.gd Völker ·
##         sg_help.gd Steuerung · sg_menu.gd / sg_ui.gd Menüs · sg_logo.gd Schriftzug
## Simulation im festen Takt (_physics_process, genau ein Aufruf je Physiktakt; im Inneren feste Raten,
## siehe SGWorld); Kamera, Zeiger und Anzeige je Bild. Welten werden in einem Hintergrundfaden erzeugt
## oder geladen (die Vorführwelt läuft dort auch vor); solange zeigt ein Ladebild, was gerade entsteht.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_steingott"
const T := SGMap.T
const ZOOM_MIN := 0.25             ## ganze Welt im Bild
const ZOOM_MAX := 6.0
const ZOOM_START := 2.0
const DEMO_RUN := 120.0            ## Sekunden, die die Vorführwelt vorläuft
const AUTOSAVE := 180.0
const CURSOR_SPEED := 560.0        ## Bildpunkte je Sekunde
const PAN_SPEED := 900.0
const PAINT_RATE := 0.08
const DEMO_SEED := 20261221
const SPEEDS: Array[int] = [1, 2, 4, 0]

enum State { TITLE, SLOTS, CONFIRM, HELP, PLAY, PAUSE, OVERVIEW }

var state := State.TITLE
var world: SGWorld
var slot := 0
var auto_step := true                 ## Tests rufen den Takt selbst auf
var speed_i := 0

var map: SGMap
var view: SGView
var cam: Camera2D
var ui: CanvasLayer
var labels: Control
var hud: SGHud
var overview: SGOverview
var help: SGHelp
var title_root: Control
var title_menu: SGMenu
var slots_menu: SGMenu
var slots_mode := ""
var pause_menu: SGMenu
var confirm_menu: SGMenu
var confirm_slot := 0
var help_from := State.TITLE
var gen_label: Label
var load_root: Control
var flash_rect: ColorRect
var threaded := true                  ## Welten im Hintergrundfaden bauen (Tests können abschalten)
var _job := -1
var _job_kind := ""
var _job_arg := 0
var _job_seed := 0
var _job_out: Variant = null
var _job_art := {}                    ## im Faden vorgebackene Atlasbilder: Farbe → bake_image()
var _queued: Array = []               ## [Art, Platz, Keim] für den nächsten Auftrag
var _load_t := 0.0

# Spielzustand
var cursor := Vector2(SGDefs.W * 0.5, SGDefs.H * 0.5)   ## in Feldern
var tool := SGDefs.TOOL_LOOK
var variant := {SGDefs.TOOL_TERRAIN: 0, SGDefs.TOOL_FACTION: 0}
var size := {SGDefs.TOOL_TERRAIN: 3, SGDefs.TOOL_QUAKE: 3}
var pick_fac := -1                    ## erstes gewähltes Volk (Krieg/Frieden)
var autosave_t := 0.0
var input_block := 0.0
var _cool := 0.0
var _paint_t := 0.0
var _pause_frame := -1
var _title_t := 0.0
var _snd_t := {}
var _mouse_apply := false
var _mouse_pan := false
var _mouse_last := Vector2.ZERO
var _info_t := 0.0


func _ready() -> void:
	OS.low_processor_usage_mode = false
	get_viewport().snap_2d_transforms_to_pixel = false
	StonehubInput.ensure_menu_actions()
	_setup_input()
	SGArt.ensure()
	SGDefs.unit_id("miliz")          # Nachschlagetabelle füllen, bevor ein Hintergrundfaden sie liest
	map = SGMap.new()
	add_child(map)
	view = SGView.new()
	add_child(view)
	cam = Camera2D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	labels = Control.new()
	labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.draw.connect(_draw_labels)
	ui.add_child(labels)
	hud = SGHud.new()
	hud.setup()
	ui.add_child(hud)
	overview = SGOverview.new()
	overview.setup()
	overview.jump.connect(_on_overview_jump)
	overview.closed.connect(_close_overview)
	ui.add_child(overview)
	help = SGHelp.new()
	help.setup()
	ui.add_child(help)
	_build_title()
	_build_menus()
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1.0, 0.95, 0.85, 0.0)
	ui.add_child(flash_rect)
	ui.move_child(flash_rect, 0)
	_build_loading()
	_show_title()
	StonehubSound.music(MUSIC)


## Laufenden Hintergrundauftrag abwarten und sein Ergebnis wegwerfen
func _drop_job() -> void:
	_queued = []
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		if _job_out is SGWorld:
			(_job_out as SGWorld).release()
		elif _job_out is Dictionary and (_job_out as Dictionary).has("world"):
			((_job_out as Dictionary)["world"] as SGWorld).release()
		_job_out = null


func _exit_tree() -> void:
	_drop_job()
	get_viewport().snap_2d_transforms_to_pixel = ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel", true)
	if world != null:
		world.release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()


func _setup_input() -> void:
	var I := StonehubInput
	I.add("sg_cur_left", [I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.15)
	I.add("sg_cur_right", [I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.15)
	I.add("sg_cur_up", [I.key(KEY_W), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.15)
	I.add("sg_cur_down", [I.key(KEY_S), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.15)
	I.add("sg_pan_left", [I.key(KEY_J), I.joy_axis(JOY_AXIS_RIGHT_X, -1.0)], 0.18)
	I.add("sg_pan_right", [I.key(KEY_L), I.joy_axis(JOY_AXIS_RIGHT_X, 1.0)], 0.18)
	I.add("sg_pan_up", [I.key(KEY_I), I.joy_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.18)
	I.add("sg_pan_down", [I.key(KEY_K), I.joy_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.18)
	I.add("sg_zoom_in", [I.key(KEY_EQUAL), I.key(KEY_KP_ADD), I.key(KEY_PLUS), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.2)
	I.add("sg_zoom_out", [I.key(KEY_MINUS), I.key(KEY_KP_SUBTRACT), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.2)
	I.add("sg_tool_prev", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_LEFT_SHOULDER)])
	I.add("sg_tool_next", [I.key(KEY_E), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER)])
	I.add("sg_apply", [I.key(KEY_SPACE), I.key(KEY_ENTER), I.joy_button(JOY_BUTTON_A)])
	I.add("sg_cancel", [I.key(KEY_BACKSPACE), I.joy_button(JOY_BUTTON_B)])
	I.add("sg_var_up", [I.key(KEY_1), I.joy_button(JOY_BUTTON_DPAD_UP)])
	I.add("sg_var_down", [I.key(KEY_2), I.joy_button(JOY_BUTTON_DPAD_DOWN)])
	I.add("sg_size_down", [I.key(KEY_3), I.joy_button(JOY_BUTTON_DPAD_LEFT)])
	I.add("sg_size_up", [I.key(KEY_4), I.joy_button(JOY_BUTTON_DPAD_RIGHT)])
	I.add("sg_speed", [I.key(KEY_T), I.joy_button(JOY_BUTTON_X)])
	I.add("sg_territory", [I.key(KEY_G), I.joy_button(JOY_BUTTON_Y)])
	I.add("sg_overview", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_BACK)])
	I.add("sg_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])


# --- Welt wechseln -------------------------------------------------------------------------------

func _set_world(w: SGWorld) -> void:
	if world != null and world != w:
		world.release()
	world = w
	map.setup(w)
	view.setup(w, cam)
	hud.skip_old_events(w)


## Vorführwelt für das Titelbild (im Hintergrund, läuft dort schon vor)
func _start_demo() -> void:
	_request("demo", 0, DEMO_SEED)


func new_world(s: int, seed_v := -1) -> void:
	var sv := seed_v if seed_v >= 0 else int(Time.get_unix_time_from_system()) % 1000000 + randi() % 1000
	_request("neu", s, sv)


func load_world(s: int) -> void:
	_request("laden", s, 0)


## Auftrag an den Hintergrundfaden; läuft schon einer, wartet der neue (eine Vorführwelt wird dann verworfen)
func _request(kind: String, s: int, seed_v: int) -> void:
	if kind != "demo":
		_show_loading(kind)
	if _job >= 0:
		_queued = [kind, s, seed_v]
		return
	_job_kind = kind
	_job_arg = s
	_job_seed = seed_v
	_job_out = null
	if threaded:
		_job = WorkerThreadPool.add_task(_job_task.bind(kind, s, seed_v), false, "Steingott: Welt")
	else:
		_job_task(kind, s, seed_v)
		_finish_job()


## Läuft im Hintergrundfaden: berührt nichts außerhalb der neuen Welt
func _job_task(kind: String, s: int, seed_v: int) -> void:
	match kind:
		"demo":
			var w := SGWorld.create(seed_v)
			w.nav.sync = true
			for i in int(DEMO_RUN * 90.0):
				w.step(1.0 / 90.0)
				w.sfx.clear()
			w.nav.sync = false
			_prebake(w)
			_job_out = w
		"neu":
			var w := SGWorld.create(seed_v)
			w.nav.compute_now()
			_prebake(w)
			_job_out = w
		"laden":
			var d := SGSave.load_slot(s)
			if not d.is_empty():
				var w: SGWorld = d["world"]
				w.nav.compute_now()
				_prebake(w)
			_job_out = d


## Atlasbilder der Völker schon im Faden backen (sonst stockt das erste Bild der neuen Welt)
func _prebake(w: SGWorld) -> void:
	var art := {}
	for f in w.factions:
		if not art.has(f.color):
			art[f.color] = SGArt.bake_image(f.color)
	_job_art = art


func _poll_job() -> void:
	if _job < 0 or not WorkerThreadPool.is_task_completed(_job):
		return
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	_finish_job()


func _finish_job() -> void:
	var kind := _job_kind
	var out: Variant = _job_out
	_job_out = null
	for col: Color in _job_art:
		SGArt.adopt(col, _job_art[col])
	_job_art = {}
	if not _queued.is_empty():
		var q: Array = _queued
		_queued = []
		if kind == "demo":
			if out is SGWorld:
				(out as SGWorld).release()
			_request(str(q[0]), int(q[1]), int(q[2]))
			return
		_request(str(q[0]), int(q[1]), int(q[2]))
	match kind:
		"demo":
			var w: SGWorld = out
			if slot == 0 and _in_title():
				_set_world(w)
				var c := w.biggest_city(0)
				cam.position = (c.center() if c != null else Vector2(SGDefs.W * 0.5, SGDefs.H * 0.5)) * T
				cam.zoom = Vector2(1.2, 1.2)
			else:
				w.release()
		"neu":
			_hide_loading()
			var w: SGWorld = out
			slot = _job_arg
			_set_world(w)
			speed_i = 0
			tool = SGDefs.TOOL_LOOK
			pick_fac = -1
			var c := w.biggest_city(0)
			cursor = c.center() if c != null else Vector2(SGDefs.W * 0.5, SGDefs.H * 0.5)
			cam.position = cursor * T
			cam.zoom = Vector2(ZOOM_START, ZOOM_START)
			autosave_t = 0.0
			_save()
			_start_play()
		"laden":
			_hide_loading()
			var d: Dictionary = out
			if d.is_empty():
				hud.banner("Spielstand unlesbar", 3.0, true)
				_show_title()
				return
			slot = _job_arg
			var w: SGWorld = d["world"]
			_set_world(w)
			var v: Dictionary = d["view"]
			cursor = Vector2(SGSave.num(v.get("x", SGDefs.W * 0.5)), SGSave.num(v.get("y", SGDefs.H * 0.5)))
			cursor = cursor.clamp(Vector2.ZERO, Vector2(SGDefs.W - 0.01, SGDefs.H - 0.01))
			cam.position = cursor * T
			var z := clampf(SGSave.num(v.get("zoom", ZOOM_START), ZOOM_START), ZOOM_MIN, ZOOM_MAX)
			cam.zoom = Vector2(z, z)
			tool = clampi(SGSave.count(v.get("werkzeug", 0)), 0, SGDefs.TOOL_COUNT - 1)
			speed_i = clampi(SGSave.count(v.get("tempo", 0)), 0, SPEEDS.size() - 1)
			pick_fac = -1
			autosave_t = 0.0
			_start_play()


func _in_title() -> bool:
	return state == State.TITLE or state == State.SLOTS or state == State.CONFIRM or (state == State.HELP and help_from == State.TITLE)


## Wird gerade eine Welt gebaut oder geladen (nicht die Vorführwelt)?
func loading() -> bool:
	return load_root.visible


# --- Ladebild ------------------------------------------------------------------------------------

const LOAD_LINES: Array[String] = ["Kontinente steigen aus dem Urmeer", "Gebirge falten sich zum Himmel",
	"Wälder breiten sich aus", "Meere füllen die Tiefen", "Erste Feuer brennen in den Tälern", "Völker erwachen"]


func _build_loading() -> void:
	load_root = Control.new()
	load_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_root.visible = false
	ui.add_child(load_root)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.03, 0.05, 0.92)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_root.add_child(shade)
	var orb := Control.new()
	orb.position = Vector2(640, 330)
	orb.draw.connect(_draw_load_orb.bind(orb))
	orb.name = "Orb"
	load_root.add_child(orb)
	gen_label = SGUi.label("Die Welt entsteht", 30, SGHud.GOLD, 6)
	gen_label.size = Vector2(1280, 40)
	gen_label.position = Vector2(0, 430)
	gen_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	load_root.add_child(gen_label)
	var sub := SGUi.label("", 18, Color8(200, 196, 186), 4)
	sub.name = "Sub"
	sub.size = Vector2(1280, 30)
	sub.position = Vector2(0, 478)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	load_root.add_child(sub)


func _show_loading(kind: String) -> void:
	_hide_all()
	gen_label.text = "Die Welt wird geladen" if kind == "laden" else "Die Welt entsteht"
	_load_t = 0.0
	load_root.visible = true
	_update_loading(0.0)


func _hide_loading() -> void:
	load_root.visible = false


func _update_loading(delta: float) -> void:
	_load_t += delta
	var sub: Label = load_root.get_node("Sub")
	sub.text = LOAD_LINES[int(_load_t / 0.9) % LOAD_LINES.size()] + " …"
	load_root.get_node("Orb").queue_redraw()


## Ein Steinauge mit kreisenden Lichtern
func _draw_load_orb(c: Control) -> void:
	var t := _load_t
	for i in 12:
		var a := t * 1.6 + i * TAU / 12.0
		var r := 46.0 + sin(t * 3.0 + i) * 4.0
		var al := 0.25 + 0.75 * fmod(float(i) / 12.0 + t * 0.4, 1.0)
		c.draw_rect(Rect2(Vector2(cos(a), sin(a)) * r - Vector2(3, 3), Vector2(6, 6)), Color(SGHud.GOLD, al))
	c.draw_circle(Vector2.ZERO, 26.0, Color8(70, 66, 62))
	c.draw_circle(Vector2.ZERO, 22.0, Color8(112, 106, 98))
	c.draw_circle(Vector2(-6, -6), 9.0, Color8(150, 144, 134))
	c.draw_circle(Vector2.ZERO, 10.0, Color8(30, 26, 24))
	c.draw_circle(Vector2.ZERO, 6.0 + sin(t * 4.0) * 1.5, Color(SGHud.GOLD, 0.95))


func _save() -> void:
	if world == null or slot <= 0:
		return
	SGSave.save_world(slot, world, {"x": snappedf(cursor.x, 0.01), "y": snappedf(cursor.y, 0.01),
		"zoom": snappedf(cam.zoom.x, 0.01), "werkzeug": tool, "tempo": speed_i})


# --- Titel und Menüs -----------------------------------------------------------------------------

func _build_title() -> void:
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title_root)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.03, 0.02, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SGUi.place(title_root, shade, Vector2.ZERO, Vector2(560, 800))
	var logo := SGLogo.new()
	logo.position = Vector2(44, 70)
	title_root.add_child(logo)
	title_menu = SGMenu.new()
	title_menu.setup("", "", ["Weiterspielen", "Neue Welt", "Laden", "Steuerung", "Hauptmenü"],
		[["A", "Auswählen"], ["B", "Hauptmenü"]], Rect2(60, 300, 440, 420), 0.0)
	title_menu.chosen.connect(_on_title)
	title_menu.back.connect(_to_main)
	title_root.add_child(title_menu)


func _build_menus() -> void:
	slots_menu = SGMenu.new()
	slots_menu.setup("Platz wählen", "", ["", "", ""], [["A", "Auswählen"], ["B", "Zurück"]], Rect2(290, 210, 700, 380))
	slots_menu.chosen.connect(_on_slot)
	slots_menu.back.connect(_slots_back)
	ui.add_child(slots_menu)
	pause_menu = SGMenu.new()
	pause_menu.setup("Pause", "", ["Weiter", "Speichern", "Völker", "Steuerung", "Titelbild", "Hauptmenü"],
		[["A", "Auswählen"], ["B", "Weiter"]])
	pause_menu.chosen.connect(_on_pause)
	pause_menu.back.connect(_resume)
	ui.add_child(pause_menu)
	confirm_menu = SGMenu.new()
	confirm_menu.setup("Platz überschreiben?", "Die Welt auf diesem Platz geht verloren.", ["Nein", "Ja"],
		[["A", "Auswählen"], ["B", "Zurück"]])
	confirm_menu.chosen.connect(_on_confirm)
	confirm_menu.back.connect(func(): _open_slots(slots_mode))
	ui.add_child(confirm_menu)


func _hide_all() -> void:
	title_root.visible = false
	title_menu.close()
	slots_menu.close()
	pause_menu.close()
	confirm_menu.close()
	help.visible = false
	overview.close()
	_set_hud_visible(false)


func _set_hud_visible(v: bool) -> void:
	hud.visible = v
	labels.visible = v or state == State.TITLE


func _show_title() -> void:
	if world == null or slot > 0:
		slot = 0
		if _job < 0 or _job_kind != "demo":
			_start_demo()
	_hide_all()
	state = State.TITLE
	title_root.visible = true
	var has := SGSave.newest_slot() > 0
	title_menu.set_items(["Weiterspielen" if has else "Weiterspielen (kein Spielstand)", "Neue Welt", "Laden", "Steuerung", "Hauptmenü"])
	title_menu.open(0 if has else 1)
	view.cursor = Vector2i(-1, -1)
	labels.visible = true


func _on_title(i: int) -> void:
	match i:
		0:
			var s := SGSave.newest_slot()
			if s > 0:
				_load_from_title(s)
			else:
				_open_slots("neu")
		1:
			_open_slots("neu")
		2:
			_open_slots("laden")
		3:
			_open_help(State.TITLE)
		4:
			_to_main()


func _load_from_title(s: int) -> void:
	load_world(s)


func _open_slots(mode: String) -> void:
	_hide_all()
	if state == State.TITLE or state == State.SLOTS or state == State.CONFIRM:
		title_root.visible = true
	state = State.SLOTS
	slots_mode = mode
	var items: Array = []
	for e in SGSave.list_slots():
		if not e["exists"]:
			items.append("Platz %d · leer" % e["slot"])
		elif not e["ok"]:
			items.append("Platz %d · unlesbar" % e["slot"])
		else:
			items.append("Platz %d · %s · Jahr %d · %d Völker" % [e["slot"], e["name"], e["jahr"], e["voelker"]])
	slots_menu.set_title("Neue Welt – Platz wählen" if mode == "neu" else "Laden – Platz wählen")
	slots_menu.set_items(items)
	slots_menu.open(0)


func _slots_back() -> void:
	_show_title()


func _on_slot(i: int) -> void:
	var s := i + 1
	if slots_mode == "neu":
		if SGSave.exists(s):
			confirm_slot = s
			slots_menu.active = false
			state = State.CONFIRM
			confirm_menu.open(0)
			return
		_new_from_menu(s)
	else:
		if not SGSave.exists(s):
			hud.banner("Platz %d ist leer" % s, 2.0, true)
			return
		_load_from_title(s)


func _on_confirm(i: int) -> void:
	confirm_menu.close()
	if i == 1:
		_new_from_menu(confirm_slot)
	else:
		_open_slots(slots_mode)


func _new_from_menu(s: int) -> void:
	new_world(s)


func _open_help(from: State) -> void:
	help_from = from
	_hide_all()
	if from == State.TITLE:
		title_root.visible = true
	state = State.HELP
	help.visible = true


func _close_help() -> void:
	help.visible = false
	if help_from == State.PAUSE:
		_open_pause()
	else:
		_show_title()


func _start_play() -> void:
	_hide_all()
	state = State.PLAY
	_set_hud_visible(true)
	input_block = 0.2
	_update_hud_tool()
	hud.show_zoom(cam.zoom.x)


func _open_pause() -> void:
	_hide_all()
	_set_hud_visible(true)
	state = State.PAUSE
	pause_menu.open(0)
	_pause_frame = Engine.get_process_frames()
	StonehubSound.dim_music(true)


func _resume() -> void:
	pause_menu.close()
	StonehubSound.dim_music(false)
	_start_play()


func _on_pause(i: int) -> void:
	match i:
		0:
			_resume()
		1:
			_save()
			hud.banner("Gespeichert auf Platz %d" % slot, 2.0)
			StonehubSound.play("sg_place", -4.0)
		2:
			pause_menu.close()
			StonehubSound.dim_music(false)
			_open_overview()
		3:
			_open_help(State.PAUSE)
		4:
			StonehubSound.dim_music(false)
			_save()
			_show_title()
		5:
			StonehubSound.dim_music(false)
			_save()
			_to_main()


func _open_overview() -> void:
	_hide_all()
	_set_hud_visible(true)
	state = State.OVERVIEW
	overview.open(world)


func _close_overview() -> void:
	overview.close()
	_start_play()


func _on_overview_jump(fac: int) -> void:
	var c := world.biggest_city(fac)
	if c != null:
		cursor = c.center()
		cam.position = cursor * T
	_close_overview()


func _to_main() -> void:
	_drop_job()
	if world != null:
		world.release()
	StonehubSound.stop_music()
	get_tree().change_scene_to_file(MAIN_MENU)


# --- Takt ----------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


func step(delta: float) -> void:
	if world == null:
		return
	if loading():
		return
	if _in_title():
		if slot == 0:
			world.step(delta * 2.0)
		world.sfx.clear()
		return
	var sp := SPEEDS[speed_i]
	if state == State.PAUSE or state == State.HELP:
		sp = 0
	if sp > 0:
		world.step(delta * sp)
		autosave_t += delta
		if autosave_t >= AUTOSAVE:
			autosave_t = 0.0
			_save()


func _process(delta: float) -> void:
	_poll_job()
	if load_root.visible:
		_update_loading(delta)
	if world == null:
		return
	map.zoom = cam.zoom.x
	flash_rect.color.a = clampf(world.flash, 0.0, 1.0) * 0.75 if state == State.PLAY or state == State.OVERVIEW else 0.0
	input_block = maxf(0.0, input_block - delta)
	_cool = maxf(0.0, _cool - delta)
	match state:
		State.TITLE, State.SLOTS, State.CONFIRM:
			_title_cam(delta)
		State.HELP:
			if Input.is_action_just_pressed("sh_back"):
				StonehubSound.play("sg_menu_back", -2.0)
				_close_help()
			if help_from == State.TITLE:
				_title_cam(delta)
		State.PLAY:
			if not loading():
				_play_input(delta)
		State.PAUSE:
			if Engine.get_process_frames() != _pause_frame and Input.is_action_just_pressed("sg_pause") \
					and not Input.is_action_just_pressed("sh_back"):
				_resume()
	_camera_shake(delta)
	_play_sounds()
	hud.update_events(world, delta)
	if hud.visible:
		hud.set_status(world, SPEEDS[speed_i] if state == State.PLAY or state == State.OVERVIEW else 0)
		_info_t -= delta
		if _info_t <= 0.0:
			_info_t = 0.15
			hud.set_info(_hover_info())
	labels.queue_redraw()


## Titelbild: die Kamera gleitet langsam von Stadt zu Stadt der Vorführwelt (rechts neben dem Menü)
func _title_cam(delta: float) -> void:
	_title_t += delta
	var target := Vector2(SGDefs.W * 0.5, SGDefs.H * 0.5) * T
	var ids: Array = world.cities.keys()
	if not ids.is_empty():
		ids.sort()
		var c: SGWorld.City = world.cities[ids[int(_title_t / 16.0) % ids.size()]]
		target = c.center() * T - Vector2(220, 0) / cam.zoom.x
	cam.position = cam.position.lerp(target, clampf(delta * 0.35, 0.0, 1.0))
	cam.zoom = Vector2(1.7, 1.7)
	_clamp_cam()


func _camera_shake(delta: float) -> void:
	if world.shake > 0.0 and state == State.PLAY:
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * world.shake * 6.0 / cam.zoom.x
	else:
		cam.offset = Vector2.ZERO


## Kamera in der Karte halten; oben und unten etwas Spielraum, damit nichts unter Anzeige und Leiste liegt
func _clamp_cam() -> void:
	var z := cam.zoom.x
	var vs := get_viewport().get_visible_rect().size / z
	var ms := Vector2(SGDefs.W, SGDefs.H) * T
	var lo := Vector2(vs.x * 0.5, vs.y * 0.5 - 130.0 / z)
	var hi := Vector2(ms.x - vs.x * 0.5, ms.y - vs.y * 0.5 + 170.0 / z)
	for a in 2:
		if lo[a] >= hi[a]:
			cam.position[a] = ms[a] * 0.5 + (20.0 / z if a == 1 else 0.0)
		else:
			cam.position[a] = clampf(cam.position[a], lo[a], hi[a])


func _axis(neg: String, pos: String) -> float:
	return Input.get_action_strength(pos) - Input.get_action_strength(neg)


func _play_input(delta: float) -> void:
	if input_block > 0.0:
		return
	if Input.is_action_just_pressed("sg_pause"):
		_open_pause()
		return
	if Input.is_action_just_pressed("sg_overview"):
		_open_overview()
		return
	# Zoom (zum Zeiger hin)
	var zi := _axis("sg_zoom_out", "sg_zoom_in")
	if absf(zi) > 0.05:
		_zoom_by(exp(zi * 2.2 * delta), cursor * T)
	# Karte verschieben
	var pan := Vector2(_axis("sg_pan_left", "sg_pan_right"), _axis("sg_pan_up", "sg_pan_down"))
	if pan.length() > 0.05:
		cam.position += pan * PAN_SPEED * delta / cam.zoom.x
		cursor += pan * PAN_SPEED * delta / cam.zoom.x / T
	# Zeiger
	var mv := Vector2(_axis("sg_cur_left", "sg_cur_right"), _axis("sg_cur_up", "sg_cur_down"))
	if mv.length() > 1.0:
		mv = mv.normalized()
	if mv.length() > 0.02:
		var boost := 1.0 + mv.length() * 0.6
		cursor += mv * CURSOR_SPEED * boost * delta / cam.zoom.x / T
	cursor.x = clampf(cursor.x, 0.0, SGDefs.W - 0.01)
	cursor.y = clampf(cursor.y, 0.0, SGDefs.H - 0.01)
	_follow_cursor()
	_clamp_cam()
	# Werkzeuge
	if Input.is_action_just_pressed("sg_tool_next"):
		_set_tool((tool + 1) % SGDefs.TOOL_COUNT)
	elif Input.is_action_just_pressed("sg_tool_prev"):
		_set_tool((tool + SGDefs.TOOL_COUNT - 1) % SGDefs.TOOL_COUNT)
	if Input.is_action_just_pressed("sg_var_up"):
		_change_variant(-1)
	elif Input.is_action_just_pressed("sg_var_down"):
		_change_variant(1)
	if Input.is_action_just_pressed("sg_size_up"):
		_change_size(1)
	elif Input.is_action_just_pressed("sg_size_down"):
		_change_size(-1)
	if Input.is_action_just_pressed("sg_speed"):
		speed_i = (speed_i + 1) % SPEEDS.size()
		StonehubSound.play("sg_menu_move", -3.0)
		hud.banner("Pause" if SPEEDS[speed_i] == 0 else "Tempo %d×" % SPEEDS[speed_i], 1.2)
	if Input.is_action_just_pressed("sg_territory"):
		map.show_territory = not map.show_territory
		map.queue_redraw()
		hud.banner("Gebiete " + ("an" if map.show_territory else "aus"), 1.2)
	if Input.is_action_just_pressed("sg_cancel"):
		if pick_fac >= 0:
			pick_fac = -1
			StonehubSound.play("sg_menu_back", -3.0)
			_update_hud_tool()
	var held := Input.is_action_pressed("sg_apply") or _mouse_apply
	var pressed := Input.is_action_just_pressed("sg_apply")
	if tool == SGDefs.TOOL_TERRAIN:
		_paint_t -= delta
		if held and _paint_t <= 0.0:
			_paint_t = PAINT_RATE
			apply_tool()
	elif pressed:
		apply_tool()
	_update_view_cursor()


func _follow_cursor() -> void:
	var vs := get_viewport().get_visible_rect().size / cam.zoom.x
	var margin := vs * 0.18
	var p := cursor * T
	var lo := cam.position - vs * 0.5 + margin
	var hi := cam.position + vs * 0.5 - margin
	for a in 2:
		if p[a] < lo[a]:
			cam.position[a] -= lo[a] - p[a]
		elif p[a] > hi[a]:
			cam.position[a] += p[a] - hi[a]


## Zoomen; der Punkt at (Weltpixel) bleibt dabei an seiner Stelle im Bild
func _zoom_by(f: float, at: Vector2) -> void:
	var z0 := cam.zoom.x
	var z := clampf(z0 * f, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(z, z0):
		return
	var off := (at - cam.position) * z0
	cam.zoom = Vector2(z, z)
	cam.position = at - off / z
	_clamp_cam()
	hud.show_zoom(z)


func _update_view_cursor() -> void:
	view.cursor = Vector2i(int(cursor.x), int(cursor.y))
	view.brush = 0
	view.cursor_col = Color.WHITE
	if tool == SGDefs.TOOL_TERRAIN:
		view.brush = int(size[SGDefs.TOOL_TERRAIN])
		view.cursor_col = Color8(255, 236, 160)
	elif tool == SGDefs.TOOL_QUAKE:
		view.brush = int(_quake_radius())
		view.cursor_col = Color8(255, 190, 120)
	elif tool == SGDefs.TOOL_STORM:
		view.brush = 7
		view.cursor_col = Color8(170, 190, 255)
	elif tool == SGDefs.TOOL_METEOR:
		view.brush = 5
		view.cursor_col = Color8(255, 150, 90)
	elif tool == SGDefs.TOOL_WAR or tool == SGDefs.TOOL_PEACE or tool == SGDefs.TOOL_BLESS or tool == SGDefs.TOOL_CURSE:
		var f := world.faction_at(view.cursor)
		view.cursor_col = f.color if f != null else Color(1, 1, 1, 0.6)
	view.highlight_fac = pick_fac


func _quake_radius() -> float:
	return 4.0 + int(size[SGDefs.TOOL_QUAKE]) * 2.0


func _set_tool(t: int) -> void:
	tool = t
	pick_fac = -1
	StonehubSound.play("sg_menu_move", -3.0)
	_update_hud_tool()


func _change_variant(d: int) -> void:
	if tool == SGDefs.TOOL_TERRAIN:
		variant[tool] = (int(variant[tool]) + d + SGDefs.TERRAIN_BRUSHES.size()) % SGDefs.TERRAIN_BRUSHES.size()
	elif tool == SGDefs.TOOL_FACTION:
		variant[tool] = (int(variant[tool]) + d + SGDefs.KIND_COUNT) % SGDefs.KIND_COUNT
	else:
		return
	StonehubSound.play("sg_menu_move", -3.0)
	_update_hud_tool()


func _change_size(d: int) -> void:
	if tool == SGDefs.TOOL_TERRAIN:
		size[tool] = clampi(int(size[tool]) + d, 1, 8)
	elif tool == SGDefs.TOOL_QUAKE:
		size[tool] = clampi(int(size[tool]) + d, 1, 5)
	else:
		return
	StonehubSound.play("sg_menu_move", -3.0)
	_update_hud_tool()


func _update_hud_tool() -> void:
	var sub := ""
	match tool:
		SGDefs.TOOL_TERRAIN:
			sub = "%s · Pinsel %d" % [SGDefs.TERRAIN_BRUSHES[int(variant[tool])], int(size[tool])]
		SGDefs.TOOL_FACTION:
			sub = SGDefs.KIND_NAMES[int(variant[tool])]
		SGDefs.TOOL_QUAKE:
			sub = "Stärke %d" % int(size[tool])
		SGDefs.TOOL_WAR, SGDefs.TOOL_PEACE:
			if pick_fac >= 0:
				sub = "Zweites Volk für %s" % world.factions[pick_fac].name
			else:
				sub = "Erstes Volk wählen"
	hud.set_tool(tool, sub)


## Wendet das aktuelle Werkzeug am Zeiger an (öffentlich für Tests)
func apply_tool() -> void:
	var c := Vector2i(int(cursor.x), int(cursor.y))
	var p := Vector2(c.x + 0.5, c.y + 0.5)
	match tool:
		SGDefs.TOOL_LOOK:
			var city := world.nearest_city(p, 3.0)
			if city != null:
				var f := world.factions[city.fac]
				hud.banner("%s · %s · %s Einwohner" % [city.name, f.name, SGUi.fmt(int(city.pop))], 3.0)
			else:
				var f2 := world.faction_at(c)
				hud.banner(f2.name if f2 != null else SGDefs.T_NAMES[world.t_at(c.x, c.y)], 2.0)
		SGDefs.TOOL_TERRAIN:
			world.paint(c, int(variant[tool]), int(size[tool]), 0.5)
			if randf() < 0.35:
				StonehubSound.play("sg_paint", -10.0)
		SGDefs.TOOL_FACTION:
			var kind := int(variant[tool])
			var why := world.can_place_faction(kind, c)
			if why != "":
				hud.banner(why, 2.5, true)
				StonehubSound.play("sg_error", -4.0)
			else:
				world.place_faction(kind, c)
		SGDefs.TOOL_CITY:
			var r := world.can_found_city(c)
			if r[0] == null:
				hud.banner(str(r[1]), 2.5, true)
				StonehubSound.play("sg_error", -4.0)
			else:
				world.found_city_at(c)
		SGDefs.TOOL_STORM:
			if _cool <= 0.0:
				_cool = 0.6
				world.storm_at(p)
		SGDefs.TOOL_QUAKE:
			if _cool <= 0.0:
				_cool = 1.0
				world.quake_at(p, _quake_radius())
		SGDefs.TOOL_METEOR:
			if _cool <= 0.0:
				_cool = 0.8
				world.meteor_at(p)
		SGDefs.TOOL_BLESS, SGDefs.TOOL_CURSE:
			var f := world.faction_at(c)
			if f == null:
				hud.banner("Hier lebt kein Volk", 2.0, true)
				StonehubSound.play("sg_error", -4.0)
			elif tool == SGDefs.TOOL_BLESS:
				world.bless(f)
			else:
				world.curse(f)
		SGDefs.TOOL_WAR, SGDefs.TOOL_PEACE:
			var f := world.faction_at(c)
			if f == null:
				hud.banner("Hier lebt kein Volk", 2.0, true)
				StonehubSound.play("sg_error", -4.0)
			elif pick_fac < 0:
				pick_fac = f.id
				StonehubSound.play("sg_menu_accept", -3.0)
			elif f.id == pick_fac:
				hud.banner("Ein anderes Volk wählen", 2.0, true)
			else:
				if tool == SGDefs.TOOL_WAR:
					if world.at_war(pick_fac, f.id):
						hud.banner("Sie sind schon im Krieg", 2.0, true)
					else:
						world.declare_war(pick_fac, f.id, true)
				else:
					world.make_peace(pick_fac, f.id, true)
				pick_fac = -1
			_update_hud_tool()


func _hover_info() -> String:
	if state != State.PLAY and state != State.PAUSE:
		return ""
	var c := Vector2i(int(cursor.x), int(cursor.y))
	var t := SGDefs.T_NAMES[world.t_at(c.x, c.y)]
	var city := world.nearest_city(Vector2(c.x + 0.5, c.y + 0.5), 2.5)
	if city != null:
		var f := world.factions[city.fac]
		var parts: Array[String] = []
		if city.has_port:
			parts.append(SGDefs.PORT_NAMES[f.kind])
		if city.has_air:
			parts.append(SGDefs.AIR_NAMES[f.kind])
		var lv: Array[String] = ["", "Dorf", "Stadt", "Großstadt", "Metropole"]
		var s := "%s · %s · %s · %s Einwohner" % [city.name, f.name, lv[city.level], SGUi.fmt(int(city.pop))]
		if not parts.is_empty():
			s += " · " + ", ".join(parts)
		return s
	var f2 := world.faction_at(c) if world.owner_at(c.x, c.y) != SGWorld.NONE else null
	if f2 != null:
		return "%s · Gebiet von %s · %s" % [t, f2.name, SGDefs.STAGE_NAMES[f2.kind][f2.stage]]
	return t


# --- Beschriftungen (Bildschirmraum, scharf in jeder Zoomstufe) ----------------------------------

func _draw_labels() -> void:
	if world == null:
		return
	var t_prof := Time.get_ticks_usec()
	_draw_label_list()
	view.prof["namen"] = Time.get_ticks_usec() - t_prof


func _draw_label_list() -> void:
	var font := ThemeDB.fallback_font
	var xf := get_viewport().get_canvas_transform()
	var vs := get_viewport().get_visible_rect().size
	var z := cam.zoom.x
	if z < 0.85:
		# weit weg: nur die Völker an ihrer größten Stadt
		for f in world.factions:
			if not f.alive:
				continue
			var c := world.biggest_city(f.id)
			if c == null:
				continue
			var sp := xf * (c.center() * T)
			_label(font, sp + Vector2(0, -22), f.name, 16, f.color.lerp(Color.WHITE, 0.4))
		return
	# größere Städte zuerst; ein Name, der einen schon gezeichneten überdecken würde, entfällt
	var list: Array = []
	for c: SGWorld.City in world.cities.values():
		var sp := xf * (c.center() * T)
		if sp.x < -100 or sp.y < -40 or sp.x > vs.x + 100 or sp.y > vs.y + 40:
			continue
		if z < 1.7 and c.level < 2:
			continue
		list.append([c, sp])
	list.sort_custom(func(a, b): return a[0].level > b[0].level or (a[0].level == b[0].level and a[0].pop > b[0].pop))
	var taken: Array[Rect2] = []
	for e: Array in list:
		var c: SGWorld.City = e[0]
		var f := world.factions[c.fac]
		var fs := 13 if c.level < 3 else 15
		var at: Vector2 = e[1] + Vector2(0, -(view._city_radius(c) * 0.7 + 16.0) * z - 6.0)
		var w := font.get_string_size(c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box := Rect2(at - Vector2(w * 0.5 + 4, fs + 2), Vector2(w + 8, fs + 6))
		var free := true
		for r in taken:
			if r.intersects(box):
				free = false
				break
		if not free:
			continue
		taken.append(box)
		_label(font, at, c.name, fs, f.color.lerp(Color.WHITE, 0.55))


func _label(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at - Vector2(w * 0.5, 0)
	labels.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.75))
	labels.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


# --- Maus und Touchscreen (Trackpad des Decks) ---------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if state != State.PLAY or world == null:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _mouse_pan:
			cam.position -= mm.relative / cam.zoom.x
			_clamp_cam()
		cursor = (get_viewport().get_canvas_transform().affine_inverse() * mm.position) / T
		cursor.x = clampf(cursor.x, 0.0, SGDefs.W - 0.01)
		cursor.y = clampf(cursor.y, 0.0, SGDefs.H - 0.01)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_mouse_apply = mb.pressed
				if mb.pressed and tool != SGDefs.TOOL_TERRAIN:
					apply_tool()
			MOUSE_BUTTON_RIGHT:
				_mouse_pan = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_zoom_by(1.15, get_viewport().get_canvas_transform().affine_inverse() * mb.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_zoom_by(1.0 / 1.15, get_viewport().get_canvas_transform().affine_inverse() * mb.position)


# --- Klänge --------------------------------------------------------------------------------------

const SND_GAP := {"sg_shot_0": 0.07, "sg_shot_1": 0.12, "sg_shot_2": 0.15, "sg_shot_3": 0.12, "sg_boom": 0.12,
	"sg_thunder": 0.35, "sg_unload": 0.3}


func _play_sounds() -> void:
	if world.sfx.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var vr := view.visible_rect()
	for e: Array in world.sfx:
		var name: String = e[0]
		var pos: Vector2 = e[1]
		if pos.x >= 0.0 and not vr.has_point(pos * T):
			continue
		var gap := float(SND_GAP.get(name, 0.25))
		if now - float(_snd_t.get(name, -10.0)) < gap:
			continue
		_snd_t[name] = now
		var db := -2.0
		if name.begins_with("sg_shot"):
			db = -11.0 + minf(cam.zoom.x, 2.0) * 2.0
		elif name == "sg_boom":
			db = -8.0 + minf(cam.zoom.x, 2.0) * 1.5
		StonehubSound.play(name, db)
	world.sfx.clear()
