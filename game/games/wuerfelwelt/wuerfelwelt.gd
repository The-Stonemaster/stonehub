extends Node3D
## Würfelwelt – Würfel-Sandbox wie eine frühe Version des großen Vorbilds, mit eigenen Texturen.
## Beschreibung: spezifikation/wuerfelwelt.md (Projekt „Vibedeck“).
##
## Endlose Welt (nur Oberwelt), abbauen und setzen, Rezeptliste mit Werkbank und Ofen, Truhen,
## Farmen (Weizen, Karotten), freundliche Tiere (keine Monster), Überleben (Leben + Hunger) oder
## Kreativ – umschaltbar im Pause-Menü. Drei Welten (Slots), versionsübergreifende Spielstände.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_wuerfelwelt"
const REACH := 4.5
const REACH_CREATIVE := 5.5
const AUTOSAVE := 60.0
const B := preload("ww_blocks.gd")

enum State { START, SLOTS, MODE, CONFIRM, LOADING, PLAY, PAUSE, INVENTORY, CRAFT, HELP, DEAD }

var state := State.START
var slot := 0
var meta := {}
var world: WWWorld
var sky: WWSky
var mobs: WWMobs
var drops: WWDrops
var particles: WWParticles
var player: WWPlayer
var inv := WWItems.Inv.new(36)
var sel := 0
var creative := false
var cam: Camera3D
var hud: WWHud
var hud_flags := 0
var invscreen: WWInvScreen
var craft: WWCraft
var start_menu: WWMenu
var pause_menu: WWMenu
var mode_menu: WWMenu
var confirm_menu: WWMenu
var death_menu: WWMenu
var slots_ui: WWSlots
var help: WWHelp
var loading: Control
var backdrop: WWLogo
var _loading_bar: ProgressBar
var _loading_text: Label
var _ui: Control
var _test_mode := false
var player_input := true       ## Tests setzen das auf false und steuern selbst
var test_input := {}           ## Eingaben für Tests: move, jump, sneak, sprint, mine, use
var rng := RandomNumberGenerator.new()

# Zielen und Wechselwirkung
var target := {}               ## Block im Blick (WWWorld.raycast)
var target_animal = null
var mine_progress := 0.0
var mine_pos := Vector3i(0, -1, 0)
var _mine_cd := 0.0
var _use_cd := 0.0
var _hit_cd := 0.0
var _dig_snd_t := 0.0
var eat_t := 0.0
var _was_use := false
var _was_mine := false
var _sprint_toggle := false
var _autosave_t := 0.0
var _music_t := 60.0
var _ambient_t := 20.0
var _confirm_action := ""
var _pending_slot := 0
var _swing := 0.0
var _bob := 0.0
var _mouse_look := Vector2.ZERO

var highlight: MeshInstance3D
var crack: MeshInstance3D
var _crack_mat: ShaderMaterial
var hand_root: Node3D
var hand: MeshInstance3D
var _hand_id := "-"
var _hand_mat_block: ShaderMaterial
var _hand_mat_sprite: ShaderMaterial


func _ready() -> void:
	OS.low_processor_usage_mode = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	StonehubInput.ensure_menu_actions()
	setup_input()
	WWBlocks.init()
	WWItems.init()
	WWRecipes.init()
	WWTex.build()
	WWIcons.build()
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(_ui)
	_build_ui()
	if not _test_mode:
		StonehubSound.music(MUSIC, 1.0)
		StonehubSound.dim_music(false)
	open_start()


static func setup_input() -> void:
	var I := StonehubInput
	I.add("ww_left", [I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0)], 0.15)
	I.add("ww_right", [I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0)], 0.15)
	I.add("ww_fwd", [I.key(KEY_W), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.15)
	I.add("ww_back", [I.key(KEY_S), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.15)
	I.add("ww_look_left", [I.key(KEY_LEFT), I.joy_axis(JOY_AXIS_RIGHT_X, -1.0)], 0.1)
	I.add("ww_look_right", [I.key(KEY_RIGHT), I.joy_axis(JOY_AXIS_RIGHT_X, 1.0)], 0.1)
	I.add("ww_look_up", [I.key(KEY_UP), I.joy_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.1)
	I.add("ww_look_down", [I.key(KEY_DOWN), I.joy_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.1)
	I.add("ww_jump", [I.key(KEY_SPACE), I.joy_button(JOY_BUTTON_A)])
	I.add("ww_sneak", [I.key(KEY_SHIFT), I.joy_button(JOY_BUTTON_B)])
	I.add("ww_sprint", [I.key(KEY_CTRL), I.joy_button(JOY_BUTTON_LEFT_STICK)])
	I.add("ww_mine", [_mouse(MOUSE_BUTTON_LEFT), I.joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.3)
	I.add("ww_use", [_mouse(MOUSE_BUTTON_RIGHT), I.joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.3)
	I.add("ww_prev", [_mouse(MOUSE_BUTTON_WHEEL_UP), I.joy_button(JOY_BUTTON_LEFT_SHOULDER), I.joy_button(JOY_BUTTON_DPAD_LEFT)])
	I.add("ww_next", [_mouse(MOUSE_BUTTON_WHEEL_DOWN), I.joy_button(JOY_BUTTON_RIGHT_SHOULDER), I.joy_button(JOY_BUTTON_DPAD_RIGHT)])
	I.add("ww_inventory", [I.key(KEY_E), I.joy_button(JOY_BUTTON_Y)])
	I.add("ww_craft", [I.key(KEY_C), I.joy_button(JOY_BUTTON_X)])
	I.add("ww_drop", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_DPAD_DOWN)])
	I.add("ww_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])
	I.add("ww_ui_half", [I.key(KEY_X), I.joy_button(JOY_BUTTON_X)])
	I.add("ww_ui_quick", [I.key(KEY_TAB), I.key(KEY_Y), I.joy_button(JOY_BUTTON_Y)])


static func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


# --- Oberfläche --------------------------------------------------------------------------------

func _build_ui() -> void:
	backdrop = WWLogo.new()
	_ui.add_child(backdrop)
	backdrop.setup()
	loading = ColorRect.new()
	(loading as ColorRect).color = StonehubStyle.BG_TOP
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := WWUi.label("WÜRFELWELT", 56)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	WWUi.place(loading, t, Vector2(0, 300), Vector2(1280, 70))
	_loading_text = WWUi.label("Welt wird erzeugt …", 22, WWUi.DIM)
	_loading_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	WWUi.place(loading, _loading_text, Vector2(0, 390), Vector2(1280, 40))
	_loading_bar = StonehubStyle.make_progress_bar()
	WWUi.place(loading, _loading_bar, Vector2(440, 450), Vector2(400, 14))
	loading.visible = false
	_ui.add_child(loading)
	hud = WWHud.new()
	_ui.add_child(hud)
	hud.visible = false
	invscreen = WWInvScreen.new()
	_ui.add_child(invscreen)
	invscreen.setup(self)
	invscreen.closed.connect(_on_screen_closed)
	invscreen.changed.connect(_on_box_changed)
	craft = WWCraft.new()
	_ui.add_child(craft)
	craft.setup(self)
	craft.closed.connect(_on_screen_closed)
	craft.crafted.connect(func(_id: String, _n: int) -> void: _stat("hergestellt"))
	start_menu = WWMenu.new()
	_ui.add_child(start_menu)
	start_menu.setup("Start", "", [], "Hauptmenü", 640.0, 0.0)
	start_menu.y_offset = 110.0
	start_menu.chosen.connect(_on_start_chosen)
	start_menu.back.connect(to_main_menu)
	slots_ui = WWSlots.new()
	_ui.add_child(slots_ui)
	slots_ui.setup()
	slots_ui.chosen.connect(_on_slot_chosen)
	slots_ui.delete_requested.connect(_on_slot_delete)
	slots_ui.back.connect(open_start)
	mode_menu = WWMenu.new()
	_ui.add_child(mode_menu)
	mode_menu.setup("Spielmodus", "Lässt sich jederzeit im Pause-Menü wechseln", ["Überleben", "Kreativ"])
	mode_menu.chosen.connect(_on_mode_chosen)
	mode_menu.back.connect(_on_mode_back)
	confirm_menu = WWMenu.new()
	_ui.add_child(confirm_menu)
	confirm_menu.setup("", "", ["Nein", "Ja"], "Abbrechen", 640.0)
	confirm_menu.chosen.connect(_on_confirm)
	confirm_menu.back.connect(func() -> void: _on_confirm(0))
	pause_menu = WWMenu.new()
	_ui.add_child(pause_menu)
	pause_menu.setup("Pause", "", ["Weiter", "Spielmodus", "Speichern", "Steuerung", "Zurück zum Hauptmenü"], "Weiter")
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.toggled.connect(_on_pause_toggled)
	pause_menu.back.connect(resume)
	death_menu = WWMenu.new()
	_ui.add_child(death_menu)
	death_menu.setup("Du bist gestorben", "Dein Inventar bleibt erhalten", ["Wiederbeleben", "Zurück zum Hauptmenü"], "Wiederbeleben", 560.0, 0.35)
	death_menu.chosen.connect(_on_death_chosen)
	death_menu.back.connect(func() -> void: _on_death_chosen(0))
	help = WWHelp.new()
	_ui.add_child(help)
	help.setup()
	help.back.connect(_close_help)


var slots_ui_mode := "new"
var _box_pos := Vector3i.ZERO


func _on_mode_back() -> void:
	mode_menu.close()
	_open_slots(slots_ui_mode)


# --- Startbildschirm ----------------------------------------------------------------------------

func open_start() -> void:
	state = State.START
	backdrop.visible = true
	slots_ui.close()
	mode_menu.close()
	confirm_menu.close()
	var items := []
	var latest := WWSave.latest_slot()
	if latest > 0:
		items.append("Weiterspielen")
	items.append("Neue Welt")
	if latest > 0:
		items.append("Welt laden")
	items.append("Zurück zum Hauptmenü")
	start_menu.set_items(items)
	if latest > 0:
		var info := WWSave.slot_info(latest)
		start_menu.set_subtitle("Weiterspielen: Welt %d, %s, %s" % [latest, WWSlots.mode_name(info["modus"]), info["name"]])
	else:
		start_menu.set_subtitle("Eine endlose Welt aus Würfeln – ganz ohne Monster")
	start_menu.open(0)


func _on_start_chosen(i: int) -> void:
	var item := str(start_menu.items[i])
	match item:
		"Weiterspielen":
			start_menu.close()
			load_world(WWSave.latest_slot())
		"Neue Welt":
			start_menu.close()
			_open_slots("new")
		"Welt laden":
			start_menu.close()
			_open_slots("load")
		_:
			to_main_menu()


func _open_slots(mode: String) -> void:
	slots_ui_mode = mode
	state = State.SLOTS
	slots_ui.open(mode, WWSave.all_infos())


func _on_slot_chosen(s: int) -> void:
	var info := WWSave.slot_info(s)
	if slots_ui_mode == "load":
		if info["state"] != "ok":
			StonehubSound.play("ww_nope", -4.0)
			return
		slots_ui.close()
		load_world(s)
		return
	_pending_slot = s
	if info["state"] != "leer":
		_ask("replace", "Welt %d ersetzen?" % s, "Die bisherige Welt wird endgültig gelöscht.")
	else:
		_ask_mode()


func _ask_mode() -> void:
	slots_ui.close()
	state = State.MODE
	mode_menu.open(0)


func _on_mode_chosen(i: int) -> void:
	mode_menu.close()
	var mode := "kreativ" if i == 1 else "ueberleben"
	var seed_v := rng.randi_range(1, 2_000_000_000)
	WWSave.new_world(_pending_slot, mode, seed_v)
	load_world(_pending_slot)


func _on_slot_delete(s: int) -> void:
	if WWSave.slot_info(s)["state"] == "leer":
		return
	_pending_slot = s
	_ask("delete", "Welt %d löschen?" % s, "Die Welt wird endgültig gelöscht.")


func _ask(action: String, title: String, sub: String) -> void:
	_confirm_action = action
	slots_ui.active = false
	confirm_menu.set_title(title)
	confirm_menu.set_subtitle(sub)
	state = State.CONFIRM
	confirm_menu.open(0)


func _on_confirm(i: int) -> void:
	confirm_menu.close()
	if i == 1 and _confirm_action == "replace":
		_ask_mode()
		return
	if i == 1 and _confirm_action == "delete":
		WWSave.delete_slot(_pending_slot)
		if not WWSave.has_any():
			slots_ui.close()
			open_start()
			return
	state = State.SLOTS
	slots_ui.refresh(WWSave.all_infos())
	slots_ui.resume()


# --- Welt laden ---------------------------------------------------------------------------------

func load_world(s: int) -> void:
	slot = s
	meta = WWSave.load_meta(s)
	if meta.is_empty():
		open_start()
		return
	_start(int(meta["seed"]), WWSave.world_dir(s))


## Startet eine Welt (auch für Tests ohne Spielstand: save_dir = "").
func _start(seed_v: int, save_dir: String) -> void:
	state = State.LOADING
	start_menu.close()
	backdrop.visible = false
	loading.visible = true
	_loading_bar.value = 0.0
	world = WWWorld.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.setup(seed_v, save_dir)
	world.drop_handler = spawn_drop
	add_child(world)
	sky = WWSky.new()
	sky.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sky)
	sky.setup(world)
	sky.fog_far = world.view_radius * 16.0 - 8.0
	drops = WWDrops.new()
	drops.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(drops)
	drops.setup(world)
	particles = WWParticles.new()
	particles.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(particles)
	particles.setup()
	mobs = WWMobs.new()
	mobs.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(mobs)
	mobs.setup(world, self)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	cam.far = 500.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	_build_view_helpers()
	player = WWPlayer.new(world)
	creative = meta.get("modus", "ueberleben") == "kreativ"
	player.creative = creative
	inv.clear()
	var pdata: Dictionary = meta.get("spieler", {})
	if pdata.has("pos"):
		player.from_dict(pdata)
		inv.from_array(meta.get("inventar", []))
		sel = int(meta.get("auswahl", 0))
	else:
		var g := WWGen.new(seed_v)
		var sp := g.find_spawn()
		player.spawn = Vector3(sp.x + 0.5, sp.y + 0.05, sp.z + 0.5)
		player.place_at(player.spawn)
		player.yaw = PI * 0.25
		sel = 0
	sky.time = float(meta.get("zeit", 0.08))
	sky.day = int(meta.get("tag", 1))
	world.set_center_pos(player.pos)
	hud.setup(self)
	if not _test_mode:
		for i in 300:
			await get_tree().process_frame
			_loading_bar.value = world.area_progress(3)
			if world.area_ready(3):
				break
	_begin_play()


func _begin_play() -> void:
	loading.visible = false
	hud.visible = true
	state = State.PLAY
	hud.show_hint(10.0)
	if creative:
		hud.toast("Kreativ-Modus: zweimal A zum Fliegen", WWUi.ACCENT, 3.0)
	if not _test_mode:
		StonehubSound.stop_music(2.0)
		_music_t = rng.randf_range(90.0, 180.0)
	_capture_mouse(true)


func _build_view_helpers() -> void:
	# Auswahlrahmen (12 Kanten)
	var lines := PackedVector3Array()
	var e := 0.002
	var c := [Vector3(-e, -e, -e), Vector3(1 + e, -e, -e), Vector3(1 + e, -e, 1 + e), Vector3(-e, -e, 1 + e),
		Vector3(-e, 1 + e, -e), Vector3(1 + e, 1 + e, -e), Vector3(1 + e, 1 + e, 1 + e), Vector3(-e, 1 + e, 1 + e)]
	for pair in [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
		lines.append(c[pair[0]])
		lines.append(c[pair[1]])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = lines
	var lm := ArrayMesh.new()
	lm.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0, 0, 0, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	highlight = MeshInstance3D.new()
	highlight.mesh = lm
	highlight.material_override = mat
	highlight.visible = false
	highlight.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(highlight)
	# Risse beim Abbauen
	_crack_mat = ShaderMaterial.new()
	_crack_mat.shader = Shader.new()
	_crack_mat.shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform sampler2DArray atlas : source_color, filter_nearest;
uniform float layer = 0.0;
void fragment() {
	vec4 t = texture(atlas, vec3(UV, layer));
	ALBEDO = t.rgb;
	ALPHA = t.a;
}
"""
	_crack_mat.set_shader_parameter("atlas", WWTex.array)
	crack = MeshInstance3D.new()
	crack.mesh = WWWorld.cube_mesh(B.STONE, 1.006, Vector3(-0.003, -0.003, -0.003))
	crack.material_override = _crack_mat
	crack.visible = false
	crack.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(crack)
	# Hand mit Gegenstand (immer sichtbar, nie in Wänden)
	hand_root = Node3D.new()
	cam.add_child(hand_root)
	hand = MeshInstance3D.new()
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand_root.add_child(hand)
	_hand_mat_block = ShaderMaterial.new()
	_hand_mat_block.shader = Shader.new()
	_hand_mat_block.shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_back;
uniform sampler2DArray atlas : source_color, filter_nearest;
uniform float light = 1.0;
void fragment() {
	vec4 t = texture(atlas, vec3(UV, UV2.x));
	if (t.a < 0.5) discard;
	ALBEDO = t.rgb * light * COLOR.a;
	ALPHA = 1.0;
}
"""
	_hand_mat_block.set_shader_parameter("atlas", WWTex.array)
	_hand_mat_block.render_priority = 100
	_hand_mat_sprite = ShaderMaterial.new()
	_hand_mat_sprite.shader = Shader.new()
	_hand_mat_sprite.shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled;
uniform sampler2D tex : source_color, filter_nearest;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float light = 1.0;
uniform vec4 tint = vec4(1.0);
uniform bool use_tex = true;
void fragment() {
	vec4 c = use_tex ? texture(tex, region.xy + UV * region.zw) : tint;
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb * light * (use_tex ? 1.0 : (0.75 + 0.25 * UV.y));
	ALPHA = 1.0;
}
"""
	_hand_mat_sprite.set_shader_parameter("tex", WWIcons.atlas)
	_hand_mat_sprite.render_priority = 100


# --- Takt -----------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if world == null or state == State.LOADING or state == State.START or state == State.SLOTS \
			or state == State.MODE or state == State.CONFIRM:
		return
	if state == State.PAUSE or state == State.HELP:
		return
	var playing := state == State.PLAY
	var inp := _gather_input(playing)
	player.creative = creative
	player.step(dt, inp)
	world.set_center_pos(player.pos)
	sky.advance(dt)
	mobs.step(dt, player, held_id())
	var picked := drops.step(dt, player, inv)
	if not picked.is_empty():
		_sfx("ww_pickup", -6.0, rng.randf_range(0.9, 1.3))
	particles.step(dt)
	for ev in player.events:
		match ev:
			"aua":
				_sfx("ww_hurt", -2.0)
			"platsch":
				_sfx("ww_splash", -4.0)
			"schritt":
				_step_sound()
	if player.dead and state != State.DEAD:
		_on_death()
		return
	if playing:
		_interact(dt, inp)
		_timers(dt)


func _gather_input(playing: bool) -> Dictionary:
	if not player_input:
		return test_input
	if not playing:
		return {}
	var move := Input.get_vector("ww_left", "ww_right", "ww_back", "ww_fwd", 0.15)
	if Input.is_action_just_pressed("ww_sprint"):
		_sprint_toggle = true
	if move.length() < 0.2:
		_sprint_toggle = false
	return {
		"move": move,
		"jump": Input.is_action_pressed("ww_jump"),
		"sneak": Input.is_action_pressed("ww_sneak"),
		"sprint": _sprint_toggle or Input.is_action_pressed("ww_sprint"),
		"mine": Input.is_action_pressed("ww_mine"),
		"use": Input.is_action_pressed("ww_use"),
	}


func _timers(dt: float) -> void:
	_autosave_t += dt
	if _autosave_t >= AUTOSAVE:
		_autosave_t = 0.0
		save_game()
	_ambient_t -= dt
	if _ambient_t <= 0.0:
		_ambient_t = rng.randf_range(12.0, 30.0)
		if not _test_mode:
			mobs.ambient(player.pos)
	# Musik ab und zu einmal durchspielen (wie beim Vorbild), sonst Stille
	if not _test_mode:
		_music_t -= dt
		if _music_t <= 0.0:
			StonehubSound.music(MUSIC, 3.0)
			get_tree().create_timer(70.0).timeout.connect(_music_end)
			_music_t = rng.randf_range(240.0, 420.0)


func _music_end() -> void:
	if state == State.PLAY:
		StonehubSound.stop_music(4.0)


# --- Abbauen, Setzen, Benutzen --------------------------------------------------------------------

func held_id() -> String:
	return inv.ids[sel] if not inv.is_empty(sel) else ""


func reach() -> float:
	return REACH_CREATIVE if creative else REACH


func _interact(dt: float, inp: Dictionary) -> void:
	_mine_cd = maxf(0.0, _mine_cd - dt)
	_use_cd = maxf(0.0, _use_cd - dt)
	_hit_cd = maxf(0.0, _hit_cd - dt)
	_swing = maxf(0.0, _swing - dt * 3.0)
	# Schnellleiste
	if player_input:
		if Input.is_action_just_pressed("ww_prev"):
			select_slot(posmod(sel - 1, 9))
		elif Input.is_action_just_pressed("ww_next"):
			select_slot(posmod(sel + 1, 9))
		for k in 9:
			if Input.is_physical_key_pressed(KEY_1 + k):
				if sel != k:
					select_slot(k)
		if Input.is_action_just_pressed("ww_drop"):
			drop_held(Input.is_action_pressed("ww_sneak"))
		if Input.is_action_just_pressed("ww_inventory"):
			open_inventory()
			return
		if Input.is_action_just_pressed("ww_craft"):
			open_craft(_workbench_near())
			return
		if Input.is_action_just_pressed("ww_pause"):
			pause()
			return
	var eye := player.eye_pos()
	var dir := player.look_dir()
	target = world.raycast(eye, dir, reach())
	var ah := mobs.raycast(eye, dir, reach())
	target_animal = null
	if not ah.is_empty() and (target.is_empty() or float(ah[1]) < float(target["dist"])):
		target_animal = ah[0]
		target = {}
	var mine: bool = inp.get("mine", false)
	var use: bool = inp.get("use", false)
	var mine_pressed := mine and not _was_mine
	var use_pressed := use and not _was_use
	_was_mine = mine
	_was_use = use
	# Abbauen / Schlagen
	if mine and target_animal != null:
		if mine_pressed or _hit_cd <= 0.0:
			if _hit_cd <= 0.0:
				_hit_cd = 0.45
				_swing = 1.0
				mobs.hit(target_animal, _hit_damage(), player.pos)
				_wear_held(1)
		mine_progress = 0.0
	elif mine and not target.is_empty():
		_mine(dt, target["pos"], target["block"])
	else:
		mine_progress = 0.0
		mine_pos = Vector3i(0, -1, 0)
	# Benutzen / Setzen / Essen
	if use:
		if not _try_eat(dt, use_pressed):
			eat_t = 0.0
			if use_pressed or _use_cd <= 0.0:
				if use_action(use_pressed):
					_use_cd = 0.22
					_swing = 1.0
				elif use_pressed:
					_use_cd = 0.22
	else:
		eat_t = 0.0
		_use_cd = 0.0


func select_slot(k: int) -> void:
	sel = clampi(k, 0, 8)
	eat_t = 0.0
	_sfx("ww_menu_move", -10.0)


func _hit_damage() -> int:
	var id := held_id()
	if id == "":
		return 1
	return int(WWItems.def(id).get("dmg", 1))


func _mine(dt: float, p: Vector3i, b: int) -> void:
	if p != mine_pos:
		mine_pos = p
		mine_progress = 0.0
	if not B.breakable(b, creative):
		return
	_swing = maxf(_swing, 0.6)
	if creative:
		if _mine_cd <= 0.0:
			_mine_cd = 0.22
			break_block(p, b)
		return
	var t := WWItems.break_time(b, held_id())
	if t < 0.0:
		return
	mine_progress += dt / maxf(t, 0.05)
	_dig_snd_t -= dt
	if _dig_snd_t <= 0.0:
		_dig_snd_t = 0.24
		_dig_sound(b, -12.0, 0.75)
	if mine_progress >= 1.0:
		mine_progress = 0.0
		break_block(p, b)


## Block abbauen: Ertrag fällt heraus (Überleben), Werkzeug nutzt sich ab.
func break_block(p: Vector3i, b: int) -> void:
	var tool := held_id()
	world.set_blockv(p, B.AIR)
	_stat("abgebaut")
	var center := Vector3(p) + Vector3(0.5, 0.5, 0.5)
	particles.burst(center, B.TEX[b * 6 + 2], world.brightness_at(center + Vector3(0, 0.6, 0)))
	_dig_sound(b, -3.0, 1.0)
	if creative:
		return
	for d in WWItems.drops(b, tool, rng):
		if int(d[1]) > 0:
			spawn_drop(center, d[0], d[1], 0)
	player.exhaustion += 0.025
	if B.HARDNESS[b] > 0.0 and WWItems.is_tool_item(tool):
		_wear_held(1)


func _wear_held(n: int) -> void:
	if creative:
		return
	var id := held_id()
	var dur := int(WWItems.def(id).get("dur", 0))
	if dur <= 0:
		return
	inv.wear[sel] += n
	if inv.wear[sel] >= dur:
		inv.set_slot(sel, "", 0)
		_sfx("ww_tool_break", -3.0)
		hud.toast(WWItems.name_of(id) + " ist zerbrochen", WWUi.WARN)


func _workbench_near() -> bool:
	var p := Vector3i(floori(player.pos.x), floori(player.pos.y), floori(player.pos.z))
	for dx in range(-3, 4):
		for dy in range(-2, 3):
			for dz in range(-3, 4):
				if world.get_block(p.x + dx, p.y + dy, p.z + dz) == B.CRAFTING:
					return true
	return false


## Essen (LT halten). Gibt true zurück, solange gegessen wird.
func _try_eat(dt: float, pressed: bool) -> bool:
	var id := held_id()
	var d := WWItems.def(id)
	if int(d.get("food", 0)) <= 0 or not player.can_eat():
		return false
	# Säen hat Vorrang (Karotten auf Acker)
	if int(d.get("plant", -1)) >= 0 and not target.is_empty() and B.is_farmland(target["block"]) \
			and target["normal"] == Vector3i(0, 1, 0):
		return false
	if not target.is_empty() and pressed and _is_usable_block(target["block"]):
		return false
	eat_t += dt
	if int(eat_t / 0.25) != int((eat_t - dt) / 0.25):
		_sfx("ww_drink" if d.get("drink", false) else "ww_eat", -6.0, rng.randf_range(0.9, 1.1))
	_swing = 0.3 + 0.2 * sin(eat_t * 20.0)
	if eat_t >= 1.6:
		eat_t = 0.0
		player.eat(int(d["food"]), float(d["sat"]))
		if d.get("drink", false):
			inv.set_slot(sel, "eimer", 1)
		else:
			inv.take_one(sel)
		_sfx("ww_burp", -8.0)
	return true


func _is_usable_block(b: int) -> bool:
	return b == B.CRAFTING or B.is_furnace(b) or B.is_chest(b)


## LT: Blöcke benutzen, Tiere füttern/scheren/melken, hacken, säen, Eimer, setzen.
func use_action(pressed: bool) -> bool:
	var id := held_id()
	var d := WWItems.def(id) if id != "" else {}
	var sneaking := player.sneaking
	# Tiere
	if target_animal != null:
		if not pressed:
			return false
		var act := mobs.use(target_animal, id)
		match act:
			"fuettern":
				if not creative:
					inv.take_one(sel)
				return true
			"scheren":
				_wear_held(1)
				return true
			"melken":
				_give_replacing("milcheimer")
				return true
		return false
	# Eimer schöpft Wasser (Wasser ist sonst nicht anvisierbar)
	if id == "eimer" and pressed:
		var wt := world.raycast(player.eye_pos(), player.look_dir(), reach(), true)
		if not wt.is_empty() and wt["block"] == B.WATER:
			world.set_blockv(wt["pos"], B.AIR)
			_give_replacing("wassereimer")
			_sfx("ww_bucket_fill", -4.0)
			return true
		return false
	if target.is_empty():
		return false
	var p: Vector3i = target["pos"]
	var n: Vector3i = target["normal"]
	var b: int = target["block"]
	# Werkbank, Ofen, Truhe
	if pressed and not sneaking and _is_usable_block(b):
		if b == B.CRAFTING:
			open_craft(true)
		elif B.is_furnace(b):
			var be := world.get_be(p)
			if be.is_empty():
				be = WWRecipes.new_furnace()
				world.set_be(p, be)
			_box_pos = p
			_open_box("furnace", be)
		else:
			var be := world.get_be(p)
			if be.is_empty():
				be = {"art": "truhe", "inv": []}
				world.set_be(p, be)
			_box_pos = p
			_open_box("chest", be)
			_sfx("ww_chest_open", -4.0)
		return true
	# Hacke: Gras/Erde → Acker
	if int(d.get("tool", 0)) == B.Tool.HOE and n == Vector3i(0, 1, 0) and (b == B.GRASS or b == B.DIRT):
		if world.get_block(p.x, p.y + 1, p.z) == B.AIR:
			world.set_blockv(p, B.FARMLAND)
			_sfx("ww_hoe", -4.0)
			_wear_held(1)
			return true
	# Säen
	var plant := int(d.get("plant", -1))
	if plant >= 0 and n == Vector3i(0, 1, 0) and B.is_farmland(b) and world.get_block(p.x, p.y + 1, p.z) == B.AIR:
		world.set_block(p.x, p.y + 1, p.z, plant)
		if not creative:
			inv.take_one(sel)
		_sfx("ww_place_soft", -6.0)
		return true
	if id == "wassereimer" and pressed:
		var q := p if B.REPLACEABLE[b] == 1 and not B.is_water(b) else p + n
		var qb := world.get_blockv(q, B.STONE)
		if B.REPLACEABLE[qb] == 1 or B.SOLID[qb] == 0 and B.RENDER[qb] == B.Render.CROSS:
			world.set_blockv(q, B.WATER)
			world.queue_water(q)
			if not creative:
				inv.set_slot(sel, "eimer", 1)
			_sfx("ww_bucket_empty", -4.0)
			return true
		return false
	# Setzen
	var bid := int(d.get("block", -1))
	if bid < 0:
		return false
	return place_block(p, n, b, bid)


func _give_replacing(new_id: String) -> void:
	if creative:
		inv.add(new_id, 1)
		return
	if inv.counts[sel] <= 1:
		inv.set_slot(sel, new_id, 1)
	else:
		inv.take_one(sel)
		var left := inv.add(new_id, 1)
		if left > 0:
			drop_from_player(new_id, left, 0)


## Setzt den gehaltenen Block an die Fläche n des Blocks p. Gibt true bei Erfolg zurück.
func place_block(p: Vector3i, n: Vector3i, b: int, bid: int) -> bool:
	var q := p if B.REPLACEABLE[b] == 1 and not B.is_water(b) else p + n
	if q.y < 1 or q.y >= B.H:
		return false
	var cur := world.get_blockv(q, B.STONE)
	if B.REPLACEABLE[cur] == 0:
		return false
	var place := bid
	# Fackeln: Boden oder Wand, nicht an die Decke
	if bid == B.TORCH:
		var below := world.get_block(q.x, q.y - 1, q.z, B.AIR)
		if n == Vector3i(0, 1, 0) or (n == Vector3i.ZERO and B.SOLID[below] == 1):
			if B.SOLID[below] == 0:
				return false
			place = B.TORCH
		elif n.y == 0 and n != Vector3i.ZERO:
			if B.SOLID[b] == 0:
				return false
			var support := -n  # Richtung zum Stützblock
			for dd in 4:
				if B.DIR_X[dd] == support.x and B.DIR_Z[dd] == support.z:
					place = B.TORCH_WALL + dd
		else:
			return false
	# Pflanzen brauchen Erde/Gras
	if B.needs_soil(bid) and not B.is_soil(world.get_block(q.x, q.y - 1, q.z, B.AIR)):
		return false
	if bid == B.DEAD_BUSH and world.get_block(q.x, q.y - 1, q.z) != B.SAND:
		return false
	# Ofen und Truhe: Front zum Spieler
	if bid == B.FURNACE or bid == B.CHEST:
		var look := player.look_dir()
		var d := 0
		if absf(look.x) > absf(look.z):
			d = 3 if look.x > 0.0 else 1
		else:
			d = 0 if look.z > 0.0 else 2
		place = bid + d
	# nicht in den Spieler oder ein Tier
	if B.SOLID[place] == 1:
		var aabb_hit := _intersects_player(q)
		if aabb_hit:
			return false
		for a in mobs.animals:
			var t: Dictionary = WWMobs.TYPES[a.kind]
			if _box_overlap(a.pos, float(t["hw"]), float(t["h"]), q):
				return false
	if B.is_water(cur):
		world.set_blockv(q, B.AIR, false)
	world.set_blockv(q, place)
	if B.is_furnace(place):
		world.set_be(q, WWRecipes.new_furnace())
	elif B.is_chest(place):
		world.set_be(q, {"art": "truhe", "inv": []})
	if not creative:
		inv.take_one(sel)
	_stat("gesetzt")
	_dig_sound(place, -4.0, 1.15)
	return true


func _intersects_player(q: Vector3i) -> bool:
	return _box_overlap(player.pos, WWPlayer.HW, WWPlayer.HEIGHT, q)


static func _box_overlap(p: Vector3, hw: float, h: float, q: Vector3i) -> bool:
	return p.x + hw > q.x and p.x - hw < q.x + 1 and p.z + hw > q.z and p.z - hw < q.z + 1 \
		and p.y + h > q.y and p.y < q.y + 1


# --- Gegenstände ---------------------------------------------------------------------------------

func spawn_drop(p: Vector3, id: String, n: int, w: int) -> void:
	if drops != null:
		drops.spawn(p, id, n, w)


func drop_from_player(id: String, n: int, w: int) -> void:
	var dir := player.look_dir()
	drops.spawn(player.eye_pos() - Vector3(0, 0.3, 0) + dir * 0.4, id, n, w, dir * 5.0 + Vector3(0, 1.5, 0), 1.6)


func drop_held(all: bool) -> void:
	if inv.is_empty(sel):
		return
	var id := inv.ids[sel]
	var n := inv.counts[sel] if all else 1
	var w := inv.wear[sel]
	inv.counts[sel] -= n
	if inv.counts[sel] <= 0:
		inv.set_slot(sel, "", 0)
	drop_from_player(id, n, w)


# --- Bildschirme ---------------------------------------------------------------------------------

func open_inventory() -> void:
	state = State.INVENTORY
	_capture_mouse(false)
	hud_flags = 1
	invscreen.open("creative" if creative else "inv")


func _open_box(mode: String, be: Dictionary) -> void:
	state = State.INVENTORY
	_capture_mouse(false)
	hud_flags = 1
	invscreen.open(mode, be)


func open_craft(workbench: bool) -> void:
	state = State.CRAFT
	_capture_mouse(false)
	hud_flags = 1
	craft.open(workbench)


func _on_screen_closed() -> void:
	if invscreen.mode == "chest":
		_sfx("ww_chest_close", -4.0)
	hud_flags = 0
	if state == State.INVENTORY or state == State.CRAFT:
		state = State.PLAY
		_was_use = true
		_was_mine = true
		_capture_mouse(true)


func _on_box_changed() -> void:
	var c := world.chunk_at(_box_pos.x, _box_pos.z)
	if c != null:
		c.modified = true


# --- Pause, Tod -----------------------------------------------------------------------------------

func pause() -> void:
	state = State.PAUSE
	_capture_mouse(false)
	get_tree().paused = true
	hud_flags = 1
	pause_menu.set_value(1, "Kreativ" if creative else "Überleben")
	pause_menu.set_subtitle("Welt %d  ·  Tag %d  ·  %s Uhr" % [slot, sky.day, sky.clock()])
	pause_menu.open(0)
	if not _test_mode:
		StonehubSound.dim_music(true)


func resume() -> void:
	pause_menu.close()
	help.close()
	get_tree().paused = false
	state = State.PLAY
	hud_flags = 0
	_was_use = true
	_was_mine = true
	_capture_mouse(true)
	if not _test_mode:
		StonehubSound.dim_music(false)


func _on_pause_chosen(i: int) -> void:
	match i:
		0:
			resume()
		2:
			if save_game():
				pause_menu.set_subtitle("Gespeichert (%s)" % Time.get_time_string_from_system().substr(0, 5))
			else:
				pause_menu.set_subtitle("Ohne Spielstand – nichts gespeichert")
		3:
			pause_menu.close()
			help.open()
			state = State.HELP
		4:
			to_main_menu()


func _on_pause_toggled(i: int, _dir: int) -> void:
	if i == 1:
		set_creative(not creative)
		pause_menu.set_value(1, "Kreativ" if creative else "Überleben")


## Spielmodus wechseln (Pause-Menü). Beim Wechsel ins Überleben endet das Fliegen; der erste
## Aufprall danach zählt nicht als Fallschaden.
func set_creative(on: bool) -> void:
	creative = on
	player.creative = on
	if not on:
		player.flying = false
		player.no_fall_once = true
		player.fall_start = player.pos.y
	meta["modus"] = "kreativ" if on else "ueberleben"


func _close_help() -> void:
	help.close()
	state = State.PAUSE
	pause_menu.open(3)


func _on_death() -> void:
	state = State.DEAD
	_capture_mouse(false)
	hud_flags = 1
	death_menu.open(0)


func _on_death_chosen(i: int) -> void:
	death_menu.close()
	if i == 1:
		to_main_menu()
		return
	player.respawn()
	world.set_center_pos(player.pos)
	state = State.PLAY
	hud_flags = 0
	_capture_mouse(true)


## Start schließt die Pause wieder (nur im Pause-Menü selbst, nicht im Bild, in dem es geöffnet wurde).
func _unhandled_input(event: InputEvent) -> void:
	if state == State.PAUSE and pause_menu.active and not pause_menu.just_opened() \
			and event.is_action_pressed("ww_pause") and not event.is_action_pressed("sh_back"):
		resume()
		get_viewport().set_input_as_handled()
	elif state == State.PLAY and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_look += (event as InputEventMouseMotion).relative


func _capture_mouse(on: bool) -> void:
	if _test_mode or DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


# --- Speichern ------------------------------------------------------------------------------------

func save_game() -> bool:
	if world == null or slot <= 0:
		return false
	world.save_all()
	meta["modus"] = "kreativ" if creative else "ueberleben"
	meta["zeit"] = sky.time
	meta["tag"] = sky.day
	meta["spieler"] = player.to_dict()
	meta["inventar"] = inv.to_array()
	meta["auswahl"] = sel
	return WWSave.save_meta(slot, meta)


func _stat(key: String) -> void:
	if not meta.has("statistik"):
		meta["statistik"] = {}
	meta["statistik"][key] = int(meta["statistik"].get(key, 0)) + 1


func to_main_menu() -> void:
	if world != null:
		save_game()
		world.shutdown()
	get_tree().paused = false
	set_physics_process(false)
	set_process(false)
	_capture_mouse(false)
	StonehubSound.dim_music(false)
	get_tree().change_scene_to_file(MAIN_MENU)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and world != null and state != State.LOADING:
		save_game()


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false


# --- Darstellung (jedes Bild) ---------------------------------------------------------------------

func _process(delta: float) -> void:
	if world == null or cam == null or player == null:
		return
	if state == State.LOADING:
		return
	var playing := state == State.PLAY
	if playing and player_input:
		var look := Input.get_vector("ww_look_left", "ww_look_right", "ww_look_up", "ww_look_down", 0.1)
		var curve := look * look.length()  # feiner um die Mitte, schnell am Rand
		player.yaw -= curve.x * 3.4 * delta + _mouse_look.x * 0.0028
		player.pitch = clampf(player.pitch - curve.y * 2.6 * delta - _mouse_look.y * 0.0028, -1.55, 1.55)
	_mouse_look = Vector2.ZERO
	var f := Engine.get_physics_interpolation_fraction()
	var eye := player.render_eye(f)
	var speed := Vector2(player.vel.x, player.vel.z).length()
	if player.on_ground and speed > 0.5:
		_bob += delta * speed * 2.2
	else:
		_bob = lerpf(_bob, round(_bob / PI) * PI, 1.0 - exp(-8.0 * delta))
	var bob := Vector3(0, absf(sin(_bob)) * 0.05, 0)
	cam.global_position = eye + bob
	cam.rotation = Vector3(player.pitch, player.yaw, sin(_bob) * 0.006)
	cam.fov = lerpf(cam.fov, 70.0 * (1.08 if player.sprinting else 1.0), 1.0 - exp(-8.0 * delta))
	sky.under_water = player.head_in_water
	sky.update_view(cam.global_position, delta)
	var fog_near := sky.fog_far * 0.62 if not player.head_in_water else 0.0
	var fog_far := sky.fog_far if not player.head_in_water else 18.0
	var fog_col: Color = Color(0.12, 0.26, 0.55) if player.head_in_water else world.mat_op.get_shader_parameter("fog_color")
	mobs.set_fog(fog_col, fog_near, fog_far)
	mobs.update_view(f, cam.global_position)
	drops.update_view(f, cam.global_position)
	_update_target_view()
	_update_hand(delta)


func _update_target_view() -> void:
	var show := state == State.PLAY and not target.is_empty()
	highlight.visible = show
	crack.visible = show and mine_progress > 0.0 and not creative
	if show:
		var p: Vector3i = target["pos"]
		highlight.global_position = Vector3(p)
		if crack.visible:
			crack.global_position = Vector3(p)
			_crack_mat.set_shader_parameter("layer", float(WWTex.crack_layer(int(mine_progress * 10.0))))


func _update_hand(delta: float) -> void:
	var id := held_id()
	if id != _hand_id:
		_hand_id = id
		_set_hand_mesh(id)
	var light := world.brightness_at(player.eye_pos())
	_hand_mat_block.set_shader_parameter("light", light)
	_hand_mat_sprite.set_shader_parameter("light", light)
	var s := sin(_swing * PI)
	var bob := Vector3(sin(_bob) * 0.012, -absf(cos(_bob)) * 0.012, 0)
	hand_root.position = Vector3(0.46, -0.4, -0.72) + Vector3(-0.12 * s, 0.08 * s, -0.1 * s) + bob
	hand_root.rotation = Vector3(-0.5 * s, 0.0, 0.0)
	hand_root.visible = state == State.PLAY


func _set_hand_mesh(id: String) -> void:
	var bid := int(WWItems.def(id).get("block", -1)) if id != "" else -1
	if bid >= 0 and (B.RENDER[bid] == B.Render.CUBE or B.RENDER[bid] == B.Render.CUTOUT):
		hand.mesh = WWWorld.cube_mesh(bid, 0.22, Vector3(-0.11, -0.11, -0.11))
		hand.material_override = _hand_mat_block
		hand.rotation = Vector3(0.1, 0.7, 0.0)
		hand.position = Vector3.ZERO
	elif id != "":
		var q := QuadMesh.new()
		q.size = Vector2(0.26, 0.26)
		hand.mesh = q
		hand.material_override = _hand_mat_sprite
		var r := WWIcons.rect(id)
		var sz := WWIcons.atlas.get_size()
		_hand_mat_sprite.set_shader_parameter("use_tex", true)
		_hand_mat_sprite.set_shader_parameter("region", Vector4(r.position.x / sz.x, r.position.y / sz.y, r.size.x / sz.x, r.size.y / sz.y))
		hand.rotation = Vector3(0.0, -0.45, 0.15)
		hand.position = Vector3(0.06, -0.02, 0.0)
	else:
		# leere Hand: einfacher Arm
		var bx := BoxMesh.new()
		bx.size = Vector3(0.11, 0.11, 0.42)
		hand.mesh = bx
		hand.material_override = _hand_mat_sprite
		_hand_mat_sprite.set_shader_parameter("use_tex", false)
		_hand_mat_sprite.set_shader_parameter("tint", Color8(224, 176, 140))
		hand.rotation = Vector3(0.35, 0.25, 0.0)
		hand.position = Vector3(0.06, -0.06, 0.08)


# --- Klänge ---------------------------------------------------------------------------------------

func _sfx(name: String, db := -3.0, pitch := 1.0) -> void:
	if not _test_mode:
		StonehubSound.play(name, db, pitch)


## Klang an einer Position (leiser mit Entfernung)
func sfx_at(name: String, p: Vector3, pitch := 1.0) -> void:
	if _test_mode or player == null:
		return
	var d := p.distance_to(player.pos)
	if d > 24.0:
		return
	StonehubSound.play(name, -2.0 - d * 0.7, pitch * rng.randf_range(0.92, 1.08))


const SND_NAMES := ["stone", "wood", "gravel", "sand", "grass", "glass", "wool", "snow"]


func _dig_sound(b: int, db: float, pitch: float) -> void:
	var group: String = SND_NAMES[B.SOUND[b]]
	if group == "glass" and db > -6.0:
		_sfx("ww_glass", db, pitch)
		return
	_sfx("ww_dig_" + group, db, pitch * rng.randf_range(0.9, 1.1))


func _step_sound() -> void:
	var b := world.get_block(floori(player.pos.x), floori(player.pos.y - 0.2), floori(player.pos.z))
	if b == B.AIR:
		return
	_dig_sound(b, -16.0, 1.25)
