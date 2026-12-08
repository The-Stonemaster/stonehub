extends Node
## Pokestein – Wesen-Abenteuer in Felsmark (Pixelgrafik im DS-Stil, 320 × 200 ×4).
## Ein uralter Stein mit Ritzungen von Trainern aus der Steinzeit: Als Assistent von Prof. Feldspat suchst du
## die acht Tafelstücke in Fundstätten über und unter der Erde, bannst Wesen, trittst gegen Trainer, deinen
## Rivalen und die Geister der Steinzeit an und lüftest das Geheimnis des Ursteins.
##
## Aufbau: SubViewport 320 × 200 (Welt, Kampf, Oberfläche) → TextureRect ×4. Oberwelt und Menüs laufen pro Bild
## mit der Bildzeit (Bewegung im Raster ohne Physik); Kampf und Skripte sind ereignisgesteuert.

const MAIN_MENU := "res://main.tscn"
const W := 320
const H := 200

var vp: SubViewport
var display: TextureRect
var world_root: Node2D
var view: PSWorldView
var lights: PSLightView
var darkness: PSLightView
var ui: CanvasLayer
var hud: PSHud
var dialog: PSDialog
var battle_view: PSBattleView
var team_screen: PSTeamScreen
var bag_screen: PSBagScreen
var menu_screen: PSStartMenu
var chronik_screen: PSChronikScreen
var tafel_screen: PSTafelScreen
var shop_screen: PSShopScreen
var title_screen: PSTitleScreen
var special_screen: PSSpecialScreen
var fade_rect: ColorRect

var game: PSGame
var world: PSWorld
var events: PSEvents
var slot := 1
var state := "boot"
var music_cur := ""
var busy := false
var vis_timer := 0.0
var last_phase := ""
var last_area := ""
var auto_start := true            ## Tests schalten das Titelbild ab
var test_inputs := {}             ## Tests: {"dir": "n", "a": true}


func _ready() -> void:
	OS.low_processor_usage_mode = false
	StonehubInput.ensure_menu_actions()
	_setup_input()
	PSFont.ensure()
	PSArtTiles.ensure()
	PSArtChars.ensure()
	_build()
	if auto_start:
		_title_flow()


func _setup_input() -> void:
	var I := StonehubInput
	I.add("ps_menu", [I.key(KEY_TAB), I.key(KEY_M), I.joy_button(JOY_BUTTON_X), I.joy_button(JOY_BUTTON_START)])
	I.add("ps_x", [I.key(KEY_X), I.joy_button(JOY_BUTTON_X)])
	I.add("ps_start", [I.key(KEY_TAB), I.joy_button(JOY_BUTTON_START)])
	I.add("ps_run", [I.key(KEY_SHIFT), I.joy_button(JOY_BUTTON_B)])


func _build() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	vp.snap_2d_vertices_to_pixel = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.physics_object_picking = false
	add_child(vp)
	var layer := CanvasLayer.new()
	add_child(layer)
	display = TextureRect.new()
	display.texture = vp.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color8(8, 8, 10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	layer.add_child(display)

	world_root = Node2D.new()
	world_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.add_child(world_root)
	view = PSWorldView.new()
	world_root.add_child(view)
	lights = PSLightView.new()
	world_root.add_child(lights)
	darkness = PSLightView.new()
	darkness.dark_mode = true
	world_root.add_child(darkness)

	ui = CanvasLayer.new()
	ui.layer = 5
	vp.add_child(ui)
	hud = PSHud.new()
	ui.add_child(hud)
	battle_view = PSBattleView.new()
	ui.add_child(battle_view)
	menu_screen = PSStartMenu.new()
	ui.add_child(menu_screen)
	chronik_screen = PSChronikScreen.new()
	ui.add_child(chronik_screen)
	tafel_screen = PSTafelScreen.new()
	ui.add_child(tafel_screen)
	shop_screen = PSShopScreen.new()
	ui.add_child(shop_screen)
	bag_screen = PSBagScreen.new()
	ui.add_child(bag_screen)
	team_screen = PSTeamScreen.new()
	ui.add_child(team_screen)
	special_screen = PSSpecialScreen.new()
	ui.add_child(special_screen)
	title_screen = PSTitleScreen.new()
	ui.add_child(title_screen)
	dialog = PSDialog.new()
	ui.add_child(dialog)
	bag_screen.team_screen = team_screen
	battle_view.team_screen = team_screen
	battle_view.bag_screen = bag_screen
	var top := CanvasLayer.new()
	top.layer = 20
	vp.add_child(top)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.size = Vector2(W, H)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(fade_rect)
	world_root.visible = false


func _set_game(g: PSGame) -> void:
	game = g
	for s: PSScreen in [battle_view, team_screen, bag_screen, menu_screen, chronik_screen, tafel_screen, shop_screen, title_screen, special_screen]:
		s.game = g
	world = PSWorld.new()
	world.setup(g)
	view.world = world
	lights.world = world
	lights.view = view
	darkness.world = world
	darkness.view = view
	hud.world = world
	events = PSEvents.new()
	events.setup(self, g, world, dialog)


# --- Titel und Spielstart ----------------------------------------------------------------------------------

func _title_flow() -> void:
	state = "title"
	world_root.visible = false
	hud.visible = false
	set_music("titel")
	if game == null:
		_set_game(PSGame.new())
	while true:
		title_screen.open_title()
		var r: Dictionary = await title_screen.closed
		match String(r.get("action", "")):
			"quit":
				get_tree().change_scene_to_file(MAIN_MENU)
				return
			"help":
				menu_screen.open_help()
				await menu_screen.closed
			"continue", "load":
				var res := PSSave.load_game(int(r["slot"]))
				if res["ok"]:
					slot = int(r["slot"])
					await _start(res["game"], false)
					return
			"new":
				var g := PSGame.new()
				g.player_name = String(r["name"])
				g.figure = int(r["figure"])
				g.map_id = "spieler_zimmer"
				g.pos = Vector2i(3, 4)
				slot = int(r["slot"])
				PSSave.save_game(slot, g)
				await _start(g, true)
				return


func _start(g: PSGame, is_new: bool) -> void:
	_set_game(g)
	await fade(true, 0.3)
	world_root.visible = true
	hud.visible = true
	if PSMaps.get_map(g.map_id).get("kind", "") != "inside":
		g.interior_inst = ""
	world.enter(g.map_id, g.pos.x, g.pos.y, g.facing)
	_area_changed(true)
	state = "world"
	last_phase = PSDefs.phase(game.minute)
	await fade(false, 0.4)
	_run_enter_scripts()
	if is_new:
		autosave()


## Für Tests: Spiel ohne Titelbild starten
func start_direct(g: PSGame, s: int = 1) -> void:
	slot = s
	_set_game(g)
	world_root.visible = true
	hud.visible = true
	world.enter(g.map_id, g.pos.x, g.pos.y, g.facing)
	_area_changed(true)
	state = "world"


# --- Oberwelt --------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if game == null or state == "boot" or state == "title":
		return
	game.playtime += delta
	if state != "world":
		return
	var inp := _read_input()
	if busy:
		inp = {}
	if not events.running and not busy and not world.moving and world.player_path == "" and dialog.active == false:
		if _pressed("ps_menu"):
			_open_menu()
			return
	world.tick(delta, inp if not events.running else {})
	_handle_requests()
	events.update(delta)
	if not events.running and not dialog.active:
		game.advance_clock(delta)
	vis_timer -= delta
	if vis_timer <= 0.0:
		vis_timer = 1.0
		world.refresh_visibility()
		var ph := PSDefs.phase(game.minute)
		if ph != last_phase:
			last_phase = ph
			if world.map.outdoors:
				hud.notify(_phase_text(ph))
				_update_music()
	view.modulate = PSWorldView.tint_for(game.minute, world.map.outdoors)


func _phase_text(ph: String) -> String:
	match ph:
		"morgen":
			return "Der Morgen dämmert"
		"tag":
			return "Es ist Tag"
		"abend":
			return "Die Sonne geht unter"
	return "Die Nacht bricht herein"


func _pressed(action: String) -> bool:
	if test_inputs.has(action):
		return bool(test_inputs[action])
	return Input.is_action_just_pressed(action)


func _read_input() -> Dictionary:
	if not test_inputs.is_empty():
		return test_inputs.duplicate()
	var d := ""
	var v := Input.get_vector("sh_left", "sh_right", "sh_up", "sh_down", 0.4)
	if v.length() > 0.4:
		if absf(v.x) > absf(v.y):
			d = "e" if v.x > 0 else "w"
		else:
			d = "s" if v.y > 0 else "n"
	return {"dir": d, "run": Input.is_action_pressed("ps_run") or Input.is_action_pressed("sh_back"), "a": Input.is_action_just_pressed("sh_accept")}


func _handle_requests() -> void:
	while not world.requests.is_empty():
		var r: Dictionary = world.requests.pop_front()
		match String(r["t"]):
			"sound":
				StonehubSound.play(String(r["s"]))
			"hint":
				if not events.running:
					events.run([["say", String(r["s"])]])
			"field_hint":
				if not events.running:
					_field_hint(String(r["s"]))
			"field":
				if not events.running:
					_field_use(String(r["power"]), int(r["x"]), int(r["y"]))
			"talk":
				if not events.running:
					_talk(r["npc"])
			"object":
				if not events.running:
					_object(r["obj"])
			"warp_obj":
				_warp_obj(r["obj"])
				world.requests.clear()
				return
			"warp":
				do_warp(String(r["map"]), int(r["x"]), int(r["y"]), String(r.get("dir", "")))
				world.requests.clear()
				return
			"script":
				var o: Dictionary = r.get("obj", {})
				if o.has("once"):
					game.set_flag(String(o["once"]))
				events.run(r["script"])
			"encounter":
				if not events.running and not busy:
					_wild_encounter(String(r["sp"]), int(r["level"]))
					world.requests.clear()
					return
			"trainer":
				if not events.running and not busy:
					_trainer_spotted(r["npc"])
					world.requests.clear()
					return


func _field_hint(kind: String) -> void:
	var t := ""
	match kind:
		"riss":
			t = "Ein rissiger Felsen. Drücke A, damit {wesen} ihn zerschlägt." if game.powers.has("zerschlagen") else "Ein rissiger Felsen. Mit der richtigen Technik ließe er sich zerschlagen."
		"erde":
			t = "Lockere Erde. Drücke A, um zu graben." if game.powers.has("graben") else "Lockere Erde. Hier könnte man graben, wenn man wüsste, wie."
		"wasser":
			t = "Das Wasser ist tief. Ohne die Feldkraft „Schwimmen“ kommst du nicht hinüber."
		"stemmen":
			t = "Ein schwerer Felsblock. Er bewegt sich keinen Millimeter."
		"klettern":
			t = "Eine steile Wand mit Griffen. Ohne die Feldkraft „Klettern“ geht es hier nicht weiter."
	if t != "":
		events.run([["say", t]])


func _field_use(power: String, x: int, y: int) -> void:
	if not game.powers.has(power):
		_field_hint("riss" if power == "zerschlagen" else "erde")
		return
	var cmds: Array = []
	if power == "zerschlagen":
		cmds = [["say", "{wesen} setzt Zerschlagen ein!"], ["sound", "ps_smash"]]
	else:
		cmds = [["say", "{wesen} gräbt die lockere Erde auf …"], ["sound", "ps_dig"]]
	events.run(cmds)
	world.clear_field(x, y)
	if power == "graben":
		for o in world.map.objects:
			if int(o["x"]) == x and int(o["y"]) == y and o.has("dig"):
				var d: Array = o["dig"]
				var fl := "dig:%s:%d:%d" % [world.map.id, x, y]
				if not game.flag(fl):
					game.set_flag(fl)
					events.stack.append([[["give", String(d[0]), int(d[1]) if d.size() > 1 else 1]], 0])
				if o.has("dig_script"):
					events.stack.append([PSEvents.resolve(o["dig_script"]), 0])


func _talk(n: Dictionary) -> void:
	var o: Dictionary = n["obj"]
	if o.has("trainer"):
		var tid := String(o["trainer"])
		var td: Dictionary = PSStory.trainers().get(tid, {})
		if game.flag("tr_" + tid):
			events.run([["say", String(td.get("post", "…")), String(td.get("name", ""))]], n)
		else:
			events.run(_trainer_script(tid, n, false), n)
		return
	if o.has("talk"):
		events.run(o["talk"], n)


func _object(o: Dictionary) -> void:
	if o.has("item"):
		var fl := world.item_flag(o)
		if game.flag(fl):
			return
		game.set_flag(fl)
		var n := int(o.get("n", 1))
		events.run([["sound", "ps_item"], ["say", "{name} findet %s!" % (PSItems.item_name(String(o["item"])) if n == 1 else "%d × %s" % [n, PSItems.item_name(String(o["item"]))])]])
		game.add_item(String(o["item"]), n)
		return
	if o.has("sign"):
		events.run([["say", String(o["sign"])]])
		return
	if o.has("kschalter"):
		world.barrier_red = not world.barrier_red
		StonehubSound.play("ps_switch")
		events.run([["say", "Der Kristall flackert – die %s Sperren senken sich." % ("blauen" if world.barrier_red else "roten")]])
		return
	if o.has("glyph"):
		_glyph(o)
		return
	if o.has("heal"):
		events.run("quellbecken")
		return
	if o.has("pc"):
		events.run([["say", "Das Gehege-Terminal summt leise."], ["pc"]])
		return
	if o.has("talk"):
		events.run(o["talk"])


## Zeichenstein: in der Reihenfolge der Karte (glyph_order) berühren; falsch → alle erlöschen
func _glyph(o: Dictionary) -> void:
	var order: Array = world.map.def.get("glyph_order", [])
	var lab := String(o.get("label", "?"))
	if game.flag(String(o["on_flag"])):
		events.run([["say", "Das Zeichen „%s“ leuchtet sanft." % lab]])
		return
	if world.map.def.has("glyph_done") and game.flag(String(world.map.def["glyph_done"])):
		events.run([["say", "In den Stein ist das Zeichen „%s“ geritzt." % lab]])
		return
	var want := ""
	for g: String in order:
		var fl := ""
		for oo in world.map.objects:
			if String(oo.get("glyph", "")) == g:
				fl = String(oo["on_flag"])
		if not game.flag(fl):
			want = g
			break
	var cmds: Array = [["ask", "In den Stein ist das Zeichen „%s“ geritzt. Berühren?" % lab, ["Ja", "Nein"]]]
	var right: Array = [["flag", String(o["on_flag"])], ["sound", "ps_glyph"]]
	if String(o["glyph"]) == String(order[order.size() - 1]) and world.map.def.has("glyph_done"):
		right.append(["flag", String(world.map.def["glyph_done"])])
		right.append(["call", String(world.map.def["glyph_done"])])
	else:
		right.append(["say", "Das Zeichen beginnt zu leuchten!"])
	var wrong: Array = [["sound", "ps_bump"], ["say", "Das Zeichen flackert kurz … und alle Zeichen erlöschen wieder."]]
	for oo in world.map.objects:
		if oo.has("glyph"):
			wrong.append(["unflag", String(oo["on_flag"])])
	cmds.append(["if", "antwort=0", right if String(o["glyph"]) == want else wrong])
	events.run(cmds)


# --- Warps -------------------------------------------------------------------------------------------------------

func _warp_obj(o: Dictionary) -> void:
	var w = o["warp"]
	if typeof(w) == TYPE_STRING and String(w) == "zurueck":
		var ret: Dictionary = game.interior_return
		if ret.is_empty():
			ret = {"map": "kieselbach", "x": 15, "y": 9}
		game.interior_inst = ""
		do_warp(String(ret["map"]), int(ret["x"]), int(ret["y"]), "s")
		return
	var arr: Array = w
	if o.get("door", false):
		game.interior_return = {"map": world.map.id, "x": int(o["x"]), "y": int(o["y"]) + 1}
		game.interior_inst = String(o.get("inst", ""))
		StonehubSound.play("ps_door")
	elif String(o.get("look", "")) != "":
		StonehubSound.play("ps_stairs")
	if o.has("cond") and not game.check(String(o["cond"]), world.map.outdoors):
		events.run(o.get("deny", "Hier geht es nicht weiter."))
		world.player_path = PSWorld.OPP[world.dir]
		return
	do_warp(String(arr[0]), int(arr[1]), int(arr[2]), String(arr[3]) if arr.size() > 3 else "")


func do_warp(map: String, x: int, y: int, d: String = "") -> void:
	busy = true
	world.locked = true
	await fade(true, 0.18)
	if PSMaps.get_map(map).get("kind", "") != "inside":
		game.interior_inst = ""
	world.enter(map, x, y, d if d != "" else world.dir)
	_area_changed(false)
	await fade(false, 0.22)
	busy = false
	world.locked = events.running
	autosave()
	_run_enter_scripts()


func event_warp(map: String, x: int, y: int, d: String) -> void:
	await do_warp(map, x, y, d)
	world.locked = true
	events.resume()


func _run_enter_scripts() -> void:
	if events.running:
		return
	for e: Dictionary in world.map.def.get("enter", []):
		if game.check(String(e.get("cond", "")), world.map.outdoors):
			events.run(e["script"])
			return


func _area_changed(first: bool) -> void:
	var name := String(world.map.def.get("name", ""))
	var kind := String(world.map.def.get("kind", ""))
	if kind != "inside" and (name != last_area or first):
		hud.banner(name)
	if kind != "inside":
		last_area = name
	_update_music()
	view.modulate = PSWorldView.tint_for(game.minute, world.map.outdoors)


func _update_music() -> void:
	var m := String(world.map.def.get("music", "route"))
	if world.map.outdoors and PSDefs.phase(game.minute) == "nacht" and (m == "ort" or m == "route"):
		m = "nacht"
	set_music(m)


## Räume ohne eigenes Stück teilen sich eins
const MUSIC_ALIAS := {"labor": "ort", "laden": "rast", "rivale": "trainer"}


func set_music(id: String) -> void:
	if id == music_cur:
		return
	music_cur = id
	id = String(MUSIC_ALIAS.get(id, id))
	if id == "":
		StonehubSound.stop_music(0.3)
		return
	StonehubSound.music("music_pokestein_" + id, 0.6)


func fade(out: bool, time: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0 if out else 0.0, time)
	await tw.finished


func event_fade(out: bool) -> void:
	await fade(out, 0.35)
	events.resume()


func event_shake() -> void:
	view.shake = 0.6
	StonehubSound.play("ps_rumble")


func event_heal_flash() -> void:
	var tw := create_tween()
	fade_rect.color = Color(1, 1, 1, 0)
	tw.tween_property(fade_rect, "color:a", 0.7, 0.25)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.35)
	await tw.finished
	fade_rect.color = Color(0, 0, 0, 0)
	events.resume()


# --- Kämpfe ------------------------------------------------------------------------------------------------------

func _wild_encounter(sp: String, level: int) -> void:
	var m := PSMon.create(sp, level)
	var ph := game.phase_for(world.map.outdoors)
	var rh := m.rhythm()
	if world.map.outdoors and ((rh == "nacht" and ph == "tag") or (rh == "tag" and ph == "nacht")) and randf() < 0.5:
		m.status = "schlaf"
		m.sleep_turns = randi_range(2, 4)
	world.locked = true
	busy = true
	await _encounter_flash()
	var r := await start_battle("wild", [m], {}, "")
	busy = false
	world.locked = events.running
	await _after_battle(r, "", {})


func _encounter_flash() -> void:
	StonehubSound.play("ps_encounter")
	for k in 3:
		var tw := create_tween()
		fade_rect.color = Color(1, 1, 1, 0)
		tw.tween_property(fade_rect, "color:a", 0.8, 0.07)
		tw.tween_property(fade_rect, "color:a", 0.0, 0.07)
		await tw.finished
	fade_rect.color = Color(0, 0, 0, 0)


## Startet einen Kampf und wartet auf das Ergebnis. kind: "wild", "trainer", "rival", "guardian", "legend"
func start_battle(kind: String, enemy: Array, ctx: Dictionary, trainer_name: String) -> String:
	for m: PSMon in enemy:
		game.mark_seen(m.sp)
	var b := PSBattle.new()
	var c := ctx.duplicate()
	c["phase"] = game.phase_for(world.map.outdoors)
	c["outdoors"] = world.map.outdoors
	c["inv"] = game.bag
	c["trainer"] = trainer_name
	c["caught"] = game.caught
	b.setup(game.team, enemy, kind, c)
	var bg := String(world.map.def.get("bg", "wiese"))
	if world.swimming:
		bg = "wasser"
	var music := "kampf"
	match kind:
		"trainer":
			music = "trainer"
		"rival":
			music = "trainer"
		"guardian", "legend":
			music = "waechter"
	var prev_music := music_cur
	set_music(music)
	state = "battle"
	hud.visible = false
	battle_view.begin(b, bg, c["phase"] == "nacht")
	var r: String = await battle_view.finished
	state = "world"
	hud.visible = true
	if r == "win" and kind != "wild":
		StonehubSound.play("ps_sieg")
	if r == "caught":
		_caught(b.caught_mon)
	music_cur = prev_music
	_update_music()
	_last_battle = b
	return r


var _last_battle: PSBattle


func _caught(m: PSMon) -> void:
	m.status = m.status if m.status != "" else ""
	m.met = String(world.map.def.get("name", ""))
	var first := not game.caught.has(m.sp)
	var where := game.give_mon(m)
	var lines: Array = []
	if first:
		lines.append(["say", "%s wurde neu in die Chronik eingetragen!" % m.name()])
	if where == "gehege":
		lines.append(["say", "Dein Team ist voll. %s wurde ins Gehege geschickt." % m.name()])
	if not lines.is_empty():
		_pending_lines.append_array(lines)


var _pending_lines: Array = []


## Nach jedem Kampf: Niederlage, Entwicklungen, ausstehende Texte
func _after_battle(result: String, trainer_id: String, td: Dictionary) -> bool:
	if result == "lose":
		if td.get("lose_ok", false):
			game.heal_team()
			return true
		await _blackout()
		return false
	await _evolutions()
	if not _pending_lines.is_empty():
		var lines := _pending_lines.duplicate()
		_pending_lines.clear()
		if events.running:
			events.stack.append([lines, 0])
		else:
			events.run(lines)
	autosave()
	if trainer_id != "":
		world.refresh_visibility()
	return true


func _evolutions() -> void:
	if _last_battle == null:
		return
	var ph := game.phase_for(world.map.outdoors)
	for m in game.team:
		if not _last_battle.leveled.has(m.uid) or m.fainted():
			continue
		var to := m.evolution_target(ph)
		if to == "":
			continue
		special_screen.open_evolve(m.sp, to, m.name())
		set_music("")
		var ok: bool = await special_screen.closed
		if ok:
			m.evolve(to)
			game.mark_caught(to)
			for mv in PSSpecies.moves_at(to, m.level):
				if m.moves.has(mv):
					continue
				if not m.learn(mv):
					await _ask_learn(m, mv)
				else:
					_pending_lines.append(["say", "%s lernt %s!" % [m.name(), PSMoves.move_name(mv)]])
	_update_music()
	_last_battle.leveled.clear()


func _ask_learn(m: PSMon, mv: String) -> void:
	dialog.say("%s möchte %s lernen, kennt aber schon vier Attacken. Eine vergessen?" % [m.name(), PSMoves.move_name(mv)], "", ["Ja", "Nein"])
	var c: int = await dialog.finished
	if c != 0:
		_pending_lines.append(["say", "%s hat %s nicht gelernt." % [m.name(), PSMoves.move_name(mv)]])
		return
	var opts: Array = []
	for x in m.moves:
		opts.append(PSMoves.move_name(x))
	opts.append("Nicht lernen")
	dialog.say("Welche Attacke soll %s vergessen?" % m.name(), "", opts)
	var s: int = await dialog.finished
	if s < 0 or s >= 4:
		_pending_lines.append(["say", "%s hat %s nicht gelernt." % [m.name(), PSMoves.move_name(mv)]])
		return
	var old := PSMoves.move_name(m.moves[s])
	m.learn(mv, s)
	_pending_lines.append(["say", "1, 2 und … schwupp! %s hat %s vergessen und %s gelernt!" % [m.name(), old, PSMoves.move_name(mv)]])


func _blackout() -> void:
	events.abort()
	var lost := game.money / 4
	game.money -= lost
	dialog.say("Du hast keine kampffähigen Wesen mehr … Dir wird schwarz vor Augen." + (" Du verlierst %d Muscheln." % lost if lost > 0 else ""))
	await dialog.finished
	await fade(true, 0.6)
	game.heal_team()
	var hs: Dictionary = game.heal_spot
	game.interior_inst = String(hs.get("inst", ""))
	if hs.has("ret"):
		game.interior_return = (hs["ret"] as Dictionary).duplicate()
	world.enter(String(hs["map"]), int(hs["x"]), int(hs["y"]), "n")
	_area_changed(true)
	await fade(false, 0.6)
	events.run([["say", "Deine Wesen haben sich erholt. Pass nächstes Mal besser auf!"]])
	autosave()


func _trainer_team(tid: String) -> Array:
	var td: Dictionary = PSStory.trainers().get(tid, {})
	var out: Array = []
	for e: Array in PSStory.trainer_team(tid, game.starter):
		var m := PSMon.create(String(e[0]), int(e[1]))
		m.ancient = td.get("ancient", false)
		if m.ancient:
			m.recalc()
			m.hp = m.max_hp()
		out.append(m)
	return out


func _trainer_script(tid: String, n: Dictionary, spotted: bool) -> Array:
	var td: Dictionary = PSStory.trainers().get(tid, {})
	var nm := String(td.get("name", ""))
	var cmds: Array = []
	if spotted:
		cmds.append(["emote", "self"])
	if String(td.get("pre", "")) != "":
		cmds.append(["say", String(td["pre"]), nm])
	cmds.append(["battle", tid])
	return cmds


func _trainer_spotted(n: Dictionary) -> void:
	var o: Dictionary = n["obj"]
	var tid := String(o["trainer"])
	n["emote"] = 0.9
	StonehubSound.play("ps_alert")
	world.locked = true
	busy = true
	await get_tree().create_timer(0.6).timeout
	var d: Vector2i = PSWorld.DIRV[n["dir"]]
	var steps := ""
	var p := Vector2i(int(n["x"]), int(n["y"]))
	while p + d != world.pos:
		p += d
		steps += String(n["dir"])
		if steps.length() > 8:
			break
	n["path"] = steps
	while String(n["path"]) != "" or n["moving"]:
		await get_tree().process_frame
	world.dir = PSWorld.OPP[n["dir"]]
	busy = false
	events.run(_trainer_script(tid, n, false), n)


## Kampf aus einem Skript (Trainer, Rivale, Wächter)
func event_battle(tid: String, n: Dictionary) -> void:
	var td: Dictionary = PSStory.trainers().get(tid, {})
	if td.is_empty():
		push_warning("Pokestein: Trainer fehlt: " + tid)
		events.resume()
		return
	var nm := String(td.get("name", "")).replace("{rivale}", game.rival_name)
	var kind := String(td.get("kind", "trainer"))
	var team := _trainer_team(tid)
	var r := await start_battle(kind, team, {"items": td.get("items", [])}, nm)
	if r == "win":
		game.set_flag("tr_" + tid)
		var top := 1
		for m: PSMon in team:
			top = maxi(top, m.level)
		var money := int(td.get("money", 20)) * top
		game.money += money
		var lines: Array = []
		if String(td.get("win", "")) != "":
			lines.append(["say", String(td["win"]), nm])
		if money > 0:
			lines.append(["say", "{name} erhält %d Muscheln." % money])
		_pending_lines = lines + _pending_lines
	elif r == "lose" and td.get("lose_ok", false):
		game.set_flag("tr_" + tid)
		if String(td.get("lose", "")) != "":
			_pending_lines.append(["say", String(td["lose"]), nm])
	var ok := await _after_battle(r, tid, td)
	if ok:
		world.locked = true
		events.resume()


## Wildes Wesen aus einem Skript (z. B. Lithara)
func event_wild(sp: String, level: int, kind: String) -> void:
	var m := PSMon.create(sp, level)
	var r := await start_battle(kind if kind != "" else "wild", [m], {}, "")
	game.set_flag("kampf_%s_%s" % [sp, r])
	var ok := await _after_battle(r, "", {})
	if ok:
		world.locked = true
		events.resume()


# --- Menüs aus Skripten -----------------------------------------------------------------------------------------

func event_menu(op: String, args: Array) -> void:
	match op:
		"starter":
			special_screen.open_starter()
			var sp = await special_screen.closed
			if sp != null:
				game.starter = String(sp)
				var m := PSMon.create(String(sp), 5)
				m.met = "Forschungsstation"
				game.give_mon(m)
				game.set_flag("got_starter")
				world.refresh_visibility()
				dialog.say("{name} erhält %s!".replace("{name}", game.player_name) % m.name())
				await dialog.finished
		"shop":
			var id := String(args[0]) if args.size() > 0 else "auto"
			if id == "auto":
				id = String(PSStory.instances().get(game.interior_inst, {}).get("shop", "torfmoor"))
			shop_screen.open_shop(PSStory.SHOPS.get(id, PSStory.SHOPS["torfmoor"]))
			await shop_screen.closed
		"pc":
			shop_screen.open_pc()
			await shop_screen.closed
		"rest":
			dialog.say("Bis wann möchtest du rasten?", "Quellhüterin", ["Morgen", "Mittag", "Abend", "Nacht", "Doch nicht"])
			var c: int = await dialog.finished
			var targets := [6 * 60, 12 * 60, 19 * 60 + 30, 22 * 60]
			if c >= 0 and c < 4:
				await fade(true, 0.5)
				game.minute = targets[c]
				game.heal_team()
				world.refresh_visibility()
				view.modulate = PSWorldView.tint_for(game.minute, world.map.outdoors)
				last_phase = PSDefs.phase(game.minute)
				await fade(false, 0.5)
				dialog.say("Gut geschlafen? Es ist jetzt %s Uhr. Deine Wesen sind ausgeruht." % PSDefs.clock_text(game.minute), "Quellhüterin")
				await dialog.finished
		"fossil":
			await _fossil_menu()
		"credits":
			set_music("titel")
			special_screen.open_credits()
			await special_screen.closed
			_update_music()
		"chronik":
			chronik_screen.open_chronik()
			await chronik_screen.closed
		"name":
			pass
	world.locked = true
	events.resume()


func _fossil_menu() -> void:
	var fossils: Array = []
	for k: String in ["baerenschaedel", "saebelkiefer", "riesengeweih"]:
		if game.count(k) > 0:
			fossils.append(k)
	if fossils.is_empty():
		dialog.say("Bring mir Fossilien aus den Fundstätten, dann erwecke ich die Wesen der Urzeit wieder zum Leben!", "Direktorin Marn")
		await dialog.finished
		return
	var opts: Array = []
	for f: String in fossils:
		opts.append(PSItems.item_name(f))
	opts.append("Nichts")
	dialog.say("Oh! Welches Fossil soll ich untersuchen?", "Direktorin Marn", opts)
	var c: int = await dialog.finished
	if c < 0 or c >= fossils.size():
		return
	var f2: String = fossils[c]
	var sp := String(PSItems.get_item(f2)["fossil"])
	game.remove_item(f2)
	dialog.say("Die Maschine summt und blinkt … Es funktioniert!", "Direktorin Marn")
	await dialog.finished
	var m := PSMon.create(sp, 30)
	m.met = "Museum Muschelhafen"
	var where := game.give_mon(m)
	StonehubSound.play("ps_fanfare")
	dialog.say("{name} erhält %s!".replace("{name}", game.player_name) % m.name() + ("" if where == "team" else " Es wird ins Gehege geschickt."))
	await dialog.finished


func event_fragment(n: int) -> void:
	tafel_screen.open_reveal(n)
	await tafel_screen.closed
	events.resume()


# --- Menü in der Oberwelt ----------------------------------------------------------------------------------------

func _open_menu() -> void:
	state = "menu"
	hud.visible = false
	world.locked = true
	menu_screen.outdoors = world.map.outdoors
	while true:
		menu_screen.open_menu()
		var r = await menu_screen.closed
		if r == null:
			break
		match String(r):
			"Chronik":
				if not game.flag("prof_auftrag"):
					continue
				chronik_screen.open_chronik()
				await chronik_screen.closed
			"Team":
				if game.team.is_empty():
					continue
				team_screen.open_team("view")
				await team_screen.closed
			"Beutel":
				bag_screen.can_escape = String(world.map.def.get("kind", "")) in ["cave", "site"] and world.map.def.has("escape")
				bag_screen.open_bag("world")
				var br = await bag_screen.closed
				if typeof(br) == TYPE_DICTIONARY and br.get("escape", false):
					var e: Array = world.map.def["escape"]
					state = "world"
					hud.visible = true
					do_warp(String(e[0]), int(e[1]), int(e[2]), "s")
					return
			"Tafel":
				tafel_screen.open_tafel()
				await tafel_screen.closed
			"Feldkräfte":
				menu_screen.open_powers()
				await menu_screen.closed
			"Speichern":
				var ok := autosave()
				dialog.say("Spielstand in Platz %d gespeichert!" % slot if ok else "Speichern fehlgeschlagen!")
				await dialog.finished
				break
			"Steuerung":
				menu_screen.open_help()
				await menu_screen.closed
			"Hauptmenü":
				autosave()
				await fade(true, 0.3)
				get_tree().change_scene_to_file(MAIN_MENU)
				return
	state = "world"
	hud.visible = true
	world.locked = events.running


func autosave() -> bool:
	if game == null or state == "title":
		return false
	game.map_id = world.map.id
	game.pos = world.pos
	game.facing = world.dir
	return PSSave.save_game(slot, game)
