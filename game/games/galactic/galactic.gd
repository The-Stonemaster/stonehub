extends Node
## Galactic Crystal – Kristalle farmen, verkaufen, Teile kaufen, das beste Schiff bauen.
## Beschreibung: spezifikation/galactic-crystal.md (Projekt „Vibedeck“).
##
## Ablauf: Startbildschirm (Weiterspielen, Neues Spiel, Laden) → Spawnzone → hinausfliegen → lose Kristalle einsammeln / Vorkommen mit Drohnen abbauen →
## am Brunnen verkaufen → im Shop Teile kaufen → in der Garage umbauen.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_galactic"
const CRYSTAL_VALUE := 1     ## ein eingesammelter Kristall bringt am Brunnen so viele Kristalle
const DRONE_RANGE := 300.0   ## Vorkommen-Rand höchstens so weit vom Schiff entfernt
const DRONE_LEASH := 360.0   ## weiter weg → Drohnen brechen ab
const AUTOSAVE := 20.0
const SCREEN := Vector2(1280, 800)

enum State { TITLE, FLY, SHOP, GARAGE, PAUSE }

var state := State.FLY
var data := {}               ## Spielstand (siehe GCSave)
var world: GCWorld
var ship: GCShip
var drones: Array[GCDrone] = []
var camera: Camera2D
var hud: GCHud
var marker: _Marker
var shop: GCShop
var garage: GCGarage
var pause_menu: GCMenu
var title_menu: GCMenu
var slots: GCSlots
var confirm_menu: GCMenu
var current_slot := 0        ## Slot des laufenden Spielstands (0 = noch keiner, dann kein Autospeichern)
var _slots_mode := ""        ## "new" | "load" | "save"
var _slots_from := ""        ## "title" | "pause"
var _title_items: Array = []
var _imported := 0           ## Slot, in den ein alter Spielstand übernommen wurde
var _menu_root: Control
var _confirm_root: Control
var _drone_layer: Node2D
var _dirty := false
var _autosave_t := 0.0
var _pickup_sound_ms := 0
var _leash_warned := false
var _test_mode := false
var seed_override := -1      ## feste Karte (Tests)


func _ready() -> void:
	OS.low_processor_usage_mode = false  # im Spiel wird jedes Bild gezeichnet (V-Sync begrenzt)
	# Pixel-Snapping (Projekteinstellung, gedacht für Pixelgrafik wie Bodenlos) rundet jedes Teil,
	# das Schiff und die Kamera einzeln auf ganze Pixel: Das Schiff springt dann gegen die Welt um
	# 1 Pixel hin und her, die Welt scrollt ungleichmäßig, und beim Drehen wackeln die Teile
	# gegeneinander. Galactic Crystal ist Vektorgrafik mit Drehung und Zoom → hier aus,
	# beim Verlassen wieder auf den Projektwert (_exit_tree).
	get_viewport().snap_2d_transforms_to_pixel = false
	StonehubInput.ensure_menu_actions()
	setup_input()
	_imported = GCSave.import_legacy()
	data = GCSave.defaults()

	world = GCWorld.new()
	add_child(world)
	world.setup(seed_override if seed_override >= 0 else int(Time.get_unix_time_from_system()), not _test_mode)

	_drone_layer = Node2D.new()
	_drone_layer.z_index = 5
	world.add_child(_drone_layer)
	marker = _Marker.new()
	world.add_child(marker)

	ship = GCShip.new()
	ship.z_index = 4
	world.add_child(ship)
	ship.set_design(GCDesign.from_array(data["ship"]))
	ship.cargo = mini(int(data["cargo"]), ship.cargo_capacity())
	ship.place(GCWorld.SPAWN_POINT)
	_rebuild_drones()

	camera = Camera2D.new()
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(GCWorld.SIZE)
	camera.limit_bottom = int(GCWorld.SIZE)
	add_child(camera)
	_update_camera(true)

	var ui := _layer(5)
	hud = GCHud.new()
	ui.add_child(hud)
	shop = GCShop.new()
	_layer(8).add_child(shop)
	shop.buy_requested.connect(buy)
	shop.closed.connect(_close_shop)
	garage = GCGarage.new()
	_layer(9).add_child(garage)
	garage.finished.connect(_on_garage_finished)
	_menu_root = _layer(10)
	pause_menu = GCMenu.new()
	_menu_root.add_child(pause_menu)
	pause_menu.setup("Pause", " ", ["Weiter", "Speichern", "Laden", "Zurück zum Hauptmenü"])
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(_resume)
	slots = GCSlots.new()
	_layer(11).add_child(slots)
	slots.setup()
	slots.chosen.connect(_on_slot_chosen)
	slots.delete_requested.connect(_on_slot_delete)
	slots.back.connect(_on_slots_back)
	_confirm_root = _layer(12)

	_update_hud()
	if not _test_mode:
		StonehubSound.music(MUSIC)
		open_title()


static func setup_input() -> void:
	var I := StonehubInput
	I.add("gc_left", [I.key(KEY_LEFT), I.key(KEY_A), I.joy_axis(JOY_AXIS_LEFT_X, -1.0), I.joy_button(JOY_BUTTON_DPAD_LEFT)], 0.15)
	I.add("gc_right", [I.key(KEY_RIGHT), I.key(KEY_D), I.joy_axis(JOY_AXIS_LEFT_X, 1.0), I.joy_button(JOY_BUTTON_DPAD_RIGHT)], 0.15)
	I.add("gc_up", [I.key(KEY_UP), I.key(KEY_W), I.joy_axis(JOY_AXIS_LEFT_Y, -1.0), I.joy_button(JOY_BUTTON_DPAD_UP)], 0.15)
	I.add("gc_down", [I.key(KEY_DOWN), I.key(KEY_S), I.joy_axis(JOY_AXIS_LEFT_Y, 1.0), I.joy_button(JOY_BUTTON_DPAD_DOWN)], 0.15)
	I.add("gc_boost", [I.key(KEY_SPACE), I.joy_button(JOY_BUTTON_A)])
	I.add("gc_interact", [I.key(KEY_E), I.joy_button(JOY_BUTTON_X)])
	I.add("gc_recall", [I.key(KEY_Q), I.joy_button(JOY_BUTTON_B)])
	I.add("gc_pause", [I.key(KEY_ESCAPE), I.key(KEY_P), I.joy_button(JOY_BUTTON_START)])
	I.add("gc_rotate", [I.key(KEY_R), I.joy_button(JOY_BUTTON_Y)])
	I.add("gc_store", [I.key(KEY_X), I.key(KEY_DELETE), I.joy_button(JOY_BUTTON_X)])


# --- Ablauf im Flug -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if state == State.PAUSE:
		# Start schließt die Pause wieder – nur im Pause-Menü selbst (nicht in Slot-Liste oder Rückfrage)
		# und nicht im selben Bild, in dem es geöffnet wurde (Esc ist auch „Zurück“)
		if Input.is_action_just_pressed("gc_pause") and pause_menu.active \
				and Engine.get_process_frames() != pause_menu._opened:
			_resume()
		return
	if state != State.FLY:
		return
	var steer := Input.get_vector("gc_left", "gc_right", "gc_up", "gc_down", 0.15)
	step(delta, steer, Input.is_action_pressed("gc_boost"))
	if Input.is_action_just_pressed("gc_pause"):
		_pause()
	elif Input.is_action_just_pressed("gc_interact"):
		interact()
	elif Input.is_action_just_pressed("gc_recall"):
		recall()


## Ein Spielschritt (auch für Tests): Schiff, Einsammeln, Drohnen, Nachwachsen, Anzeige.
func step(delta: float, steer: Vector2, boost: bool) -> void:
	var was_boosting := ship.boosting
	ship.step(delta, steer, boost, world)
	if ship.boosting and not was_boosting and not _test_mode:
		StonehubSound.play("gc_boost", -4.0)
	_pickup()
	_drones_step(delta)
	world.update(delta, view_rect())
	_update_camera(false)
	_update_hud()
	_autosave_t += delta
	if _dirty and _autosave_t >= AUTOSAVE:
		save()


func _pickup() -> void:
	var cells := ship.cell_positions()
	var got := 0
	for p in cells:
		var free := ship.cargo_free() - got
		if free <= 0:
			break
		got += world.take_crystals(p, GCShip.CELL_RADIUS, free)
	if got > 0:
		ship.cargo += got
		data["stats"]["gesammelt"] += got
		_dirty = true
		var now := Time.get_ticks_msec()
		if now - _pickup_sound_ms > 60 and not _test_mode:
			_pickup_sound_ms = now
			StonehubSound.play("gc_pickup", -6.0, randf_range(0.95, 1.1))
	# Voll und es liegen noch Kristalle unter dem Schiff → Hinweis (HUD drosselt Wiederholungen)
	if ship.cargo_free() <= 0:
		for p in cells:
			if world.crystals_near(p, GCShip.CELL_RADIUS) > 0:
				hud.toast("Laderaum voll – am Brunnen verkaufen", GCUi.WARN)
				break


func _drones_step(delta: float) -> void:
	var homes := ship.bay_positions()
	var leash_hit := false
	for d in drones:
		if not d.target.is_empty() and d.target["alive"]:
			var dist: float = ship.global_position.distance_to(d.target["pos"]) - d.target["radius"]
			if dist > DRONE_LEASH:
				d.recall()
				leash_hit = true
		var home: Vector2 = homes[d.bay_index] if d.bay_index < homes.size() else ship.global_position
		if d.step(delta, home, world):
			data["stats"]["abgebaut"] += 1
			_dirty = true
			if not _test_mode:
				StonehubSound.play("gc_break")
		ship.set_bay_docked(d.bay_index, d.state == GCDrone.State.DOCKED)
	if leash_hit and not _leash_warned:
		hud.toast("Zu weit weg – Drohnen kehren zurück", GCUi.WARN)
		_leash_warned = true
	elif not leash_hit:
		_leash_warned = false
	marker.target = _drone_target() if free_drones() > 0 else {}


func _drone_target() -> Dictionary:
	return world.nearest_deposit(ship.global_position, DRONE_RANGE)


func free_drones() -> int:
	var n := 0
	for d in drones:
		if d.is_free():
			n += 1
	return n


## X: am Gebäude interagieren, sonst eine Drohne zum nächsten Vorkommen schicken.
func interact() -> void:
	var b := world.building_near(ship.global_position)
	if not b.is_empty():
		match b["kind"]:
			"fountain":
				sell()
			"shop":
				_open_shop()
			"garage":
				_open_garage()
			"site":
				hud.toast("Baustelle – hier entsteht bald etwas", GCUi.DIM)
		return
	send_drones()


## Schickt EINE freie Drohne zum nächsten Vorkommen in Reichweite (markiert). Gibt 1 oder 0 zurück.
## Mehrmals X drücken schickt weitere Drohnen – zum selben Vorkommen oder, nachdem man sich einem
## anderen genähert hat, dorthin. So lassen sich mehrere Quellen gleichzeitig abbauen.
func send_drones() -> int:
	if drones.is_empty():
		hud.toast("Für den Abbau brauchst du eine Drone Bay (Shop)", GCUi.WARN)
		_sfx("gc_error")
		return 0
	var dep := _drone_target()
	if dep.is_empty():
		hud.toast("Kein Fels oder Baum in Reichweite", GCUi.DIM)
		_sfx("gc_error")
		return 0
	var homes := ship.bay_positions()
	for d in drones:
		if d.is_free():
			d.send(dep, homes[d.bay_index] if d.bay_index < homes.size() else ship.global_position)
			_sfx("gc_drone")
			return 1
	hud.toast("Alle Drohnen sind beschäftigt", GCUi.DIM)
	_sfx("gc_error")
	return 0


## Wie viele Drohnen gerade an einem Vorkommen arbeiten oder dorthin fliegen.
func drones_at(dep: Dictionary) -> int:
	var n := 0
	for d in drones:
		if is_same(d.target, dep):
			n += 1
	return n


func recall() -> void:
	var any := false
	for d in drones:
		if not d.is_free():
			d.recall()
			any = true
	if any:
		hud.toast("Drohnen kehren zurück", GCUi.DIM)
		_sfx("gc_menu_back")


func _rebuild_drones() -> void:
	for d in drones:
		d.queue_free()
	drones.clear()
	var homes := ship.bay_positions()
	for i in int(ship.st["drones"]):
		var d := GCDrone.new()
		d.bay_index = mini(i, maxi(0, homes.size() - 1))
		_drone_layer.add_child(d)
		drones.append(d)


func _dock_all_drones() -> void:
	for d in drones:
		d.recall()
		d.state = GCDrone.State.DOCKED
		d.target = {}
		d.visible = false


# --- Brunnen, Shop, Garage ----------------------------------------------------------

## Verkauft die ganze Ladung. Gibt die erhaltenen Kristalle zurück.
func sell() -> int:
	if ship.cargo <= 0:
		hud.toast("Keine Kristalle geladen", GCUi.DIM)
		_sfx("gc_error")
		return 0
	var n := ship.cargo
	var earned := n * CRYSTAL_VALUE
	data["kristalle"] += earned
	data["stats"]["verdient"] += earned
	ship.cargo = 0
	hud.toast("%d Kristall%s verkauft: +%s" % [n, "e" if n > 1 else "", GCUi.fmt(earned)], GCUi.GOLD)
	_sfx("gc_sell")
	save()
	_update_hud()
	return earned


func _open_shop() -> void:
	state = State.SHOP
	_dock_all_drones()
	ship.velocity = Vector2.ZERO
	hud.visible = false
	_sfx("gc_menu_accept")
	shop.open(data["kristalle"], data["lager"])


func _close_shop() -> void:
	shop.close()
	state = State.FLY
	hud.visible = true


## Kauft ein Teil ins Lager. Gibt true zurück, wenn es geklappt hat.
func buy(id: String) -> bool:
	var info := GCParts.info(id)
	var price := int(info.get("price", 0))
	if not info.get("buy", false):
		return false
	if data["kristalle"] < price:
		_sfx("gc_error")
		return false
	data["kristalle"] -= price
	data["lager"][id] = int(data["lager"].get(id, 0)) + 1
	_sfx("gc_buy")
	save()
	shop.refresh(data["kristalle"], data["lager"])
	return true


func _open_garage() -> void:
	state = State.GARAGE
	_dock_all_drones()
	ship.velocity = Vector2.ZERO
	hud.visible = false
	_sfx("gc_menu_accept")
	garage.open(ship.design, data["lager"], ship.cargo)


func _on_garage_finished(d: GCDesign, lager: Dictionary) -> void:
	apply_design(d, lager)
	state = State.FLY
	hud.visible = true


func apply_design(d: GCDesign, lager: Dictionary) -> void:
	var g := world.building("garage")
	ship.set_design(d)
	ship.place(g["interact"] + Vector2(ship.reach(), 0))
	data["lager"] = lager
	_rebuild_drones()
	save()
	_update_hud()


# --- Startbildschirm ------------------------------------------------------------------

## Startbildschirm über der Spawnzone: Weiterspielen (neuester Stand), Neues Spiel, Laden, Zurück.
func open_title() -> void:
	state = State.TITLE
	_close_slots()
	pause_menu.close()
	hud.visible = false
	ship.velocity = Vector2.ZERO
	if title_menu:
		title_menu.queue_free()
	var latest := GCSave.latest_slot()
	var text := ""
	_title_items = []
	if latest > 0:
		_title_items.append("Weiterspielen")
		var info := GCSave.slot_info(latest)
		text = "Weiterspielen: Slot %d, %s" % [latest, info["name"]]
		if _imported > 0:
			text = "Dein bisheriger Spielstand liegt jetzt in Slot %d." % _imported
	_title_items.append("Neues Spiel")
	if latest > 0:
		_title_items.append("Laden")
	_title_items.append("Zurück zum Hauptmenü")
	title_menu = GCMenu.new()
	_menu_root.add_child(title_menu)
	title_menu.setup("Galactic Crystal", text, _title_items)
	title_menu.chosen.connect(_on_title_chosen)
	title_menu.back.connect(to_main_menu)
	title_menu.open(0)


func _on_title_chosen(i: int) -> void:
	match str(_title_items[i]):
		"Weiterspielen":
			load_slot(GCSave.latest_slot())
		"Neues Spiel":
			_open_slots("new", "title")
		"Laden":
			_open_slots("load", "title")
		_:
			to_main_menu()


# --- Speicherslots ------------------------------------------------------------------

func _open_slots(mode: String, from: String) -> void:
	_slots_mode = mode
	_slots_from = from
	if from == "title":
		title_menu.close()
	else:
		pause_menu.close()
	slots.open(mode, GCSave.all_infos(), current_slot)


func _close_slots() -> void:
	slots.close()
	if confirm_menu:
		confirm_menu.queue_free()
		confirm_menu = null


func _on_slots_back() -> void:
	_close_slots()
	if _slots_from == "title":
		open_title()
	else:
		pause_menu.open(1 if _slots_mode == "save" else 2)


func _on_slot_chosen(slot: int) -> void:
	var info := GCSave.slot_info(slot)
	match _slots_mode:
		"new":
			if info["state"] == "leer":
				start_new_game(slot)
			else:
				_ask("Slot %d überschreiben?" % slot, _replace_text(info, "ein neues Spiel"), "Ja, neu starten",
					start_new_game.bind(slot))
		"load":
			if info["state"] != "ok":
				_sfx("gc_error")
				return
			if current_slot == 0 and _slots_from == "pause":
				_ask("Spielstand laden?", "Dein aktuelles Spiel ist noch nicht gespeichert und geht verloren.",
					"Ja, laden", load_slot.bind(slot))
			else:
				load_slot(slot)
		"save":
			if info["state"] == "leer" or slot == current_slot:
				save_to_slot(slot)
			else:
				_ask("Slot %d überschreiben?" % slot, _replace_text(info, "den aktuellen Stand"), "Ja, überschreiben",
					save_to_slot.bind(slot))


func _replace_text(info: Dictionary, by: String) -> String:
	if info["state"] == "kaputt":
		return "Der unlesbare Spielstand wird durch %s ersetzt." % by
	return "Der Spielstand vom %s wird durch %s ersetzt." % [info["name"], by]


func _on_slot_delete(slot: int) -> void:
	var info := GCSave.slot_info(slot)
	if info["state"] == "leer":
		_sfx("gc_error")
		return
	var what := "Der unlesbare Spielstand" if info["state"] == "kaputt" else "Der Spielstand vom %s" % info["name"]
	_ask("Slot %d löschen?" % slot, "%s wird endgültig gelöscht." % what, "Ja, löschen", delete_slot.bind(slot))


## Rückfrage über der Slot-Liste: „Nein“ ist vorausgewählt.
func _ask(title: String, text: String, yes: String, on_yes: Callable) -> void:
	slots.active = false
	if confirm_menu:
		confirm_menu.queue_free()
	var m := GCMenu.new()
	confirm_menu = m
	_confirm_root.add_child(m)
	m.setup(title, text, ["Nein", yes])
	m.chosen.connect(func(i: int) -> void:
		_end_ask(m)
		if i == 1:
			on_yes.call()
		else:
			slots.resume())
	m.back.connect(func() -> void:
		_end_ask(m)
		slots.resume())
	m.open(0)


func _end_ask(m: GCMenu) -> void:
	m.close()
	m.queue_free()
	if confirm_menu == m:
		confirm_menu = null


## Neues Spiel in einem Slot: Start mit 500 Kristallen und dem Startschiff, sofort gespeichert.
func start_new_game(slot: int) -> void:
	data = GCSave.defaults()
	current_slot = slot
	_apply_data()
	save()
	_sfx("gc_menu_accept")
	_play()


## Lädt einen Slot und spielt in der Spawnzone weiter. Gibt false zurück, wenn er leer/unlesbar ist.
func load_slot(slot: int) -> bool:
	var d := GCSave.load_slot(slot)
	if d.is_empty():
		_sfx("gc_error")
		return false
	if _dirty and current_slot > 0 and current_slot != slot:
		save()  # laufendes Spiel sichern wie beim Autospeichern
	data = d
	current_slot = slot
	_apply_data()
	_sfx("gc_menu_accept")
	_play()
	return true


## Speichert den laufenden Stand in einen Slot; dieser wird zum aktuellen (Autospeichern dorthin).
func save_to_slot(slot: int) -> bool:
	current_slot = slot
	var ok := save()
	_close_slots()
	if ok:
		_sfx("gc_buy")
		pause_menu.open(1)
		pause_menu.set_text("Gespeichert in Slot %d (%s)" % [slot, GCSave.display_name(str(data.get("gespeichert", "")))])
	else:
		_sfx("gc_error")
		pause_menu.open(1)
		pause_menu.set_text("Speichern fehlgeschlagen")
	return ok


func delete_slot(slot: int) -> void:
	GCSave.delete_slot(slot)
	if slot == current_slot:
		current_slot = 0
	_sfx("gc_menu_back")
	slots.refresh(GCSave.all_infos(), current_slot)
	slots.resume()


## Spielstand (data) auf Schiff und Drohnen übertragen; man startet in der Spawnzone.
func _apply_data() -> void:
	_dock_all_drones()
	ship.set_design(GCDesign.from_array(data["ship"]))
	ship.cargo = mini(int(data["cargo"]), ship.cargo_capacity())
	ship.place(GCWorld.SPAWN_POINT)
	ship.reset_physics_interpolation()
	_rebuild_drones()
	_dirty = false
	_autosave_t = 0.0
	_update_camera(true)
	_update_hud()


func _play() -> void:
	_close_slots()
	if title_menu:
		title_menu.close()
	pause_menu.close()
	StonehubSound.dim_music(false)
	hud.visible = true
	state = State.FLY


# --- Pause / Hauptmenü ----------------------------------------------------------------

func _pause() -> void:
	state = State.PAUSE
	StonehubSound.dim_music(true)
	pause_menu.open(0)
	pause_menu.set_text(_slot_status())


func _slot_status() -> String:
	if current_slot == 0:
		return "Noch nicht gespeichert"
	var info := GCSave.slot_info(current_slot)
	if info["state"] != "ok":
		return "Noch nicht gespeichert"
	return "Slot %d, zuletzt gespeichert %s" % [current_slot, info["name"]]


func _resume() -> void:
	pause_menu.close()
	StonehubSound.dim_music(false)
	state = State.FLY


func _on_pause_chosen(i: int) -> void:
	match i:
		0:
			_resume()
		1:
			_open_slots("save", "pause")
		2:
			_open_slots("load", "pause")
		_:
			to_main_menu()


func to_main_menu() -> void:
	if state != State.TITLE:
		save()
	set_physics_process(false)
	StonehubSound.dim_music(false)
	get_tree().change_scene_to_file(MAIN_MENU)


func _exit_tree() -> void:
	get_viewport().snap_2d_transforms_to_pixel = ProjectSettings.get_setting(
		"rendering/2d/snap/snap_2d_transforms_to_pixel", true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state != State.TITLE:
		save()


# --- Speichern ----------------------------------------------------------------------

## Speichert in den aktuellen Slot (ohne Slot nichts – dann gibt es auch kein Autospeichern).
func save() -> bool:
	data["cargo"] = ship.cargo
	data["ship"] = ship.design.to_array()
	_autosave_t = 0.0
	if current_slot == 0:
		return false
	var ok := GCSave.save_slot(current_slot, data)
	if ok:
		_dirty = false
	return ok


# --- Kamera, Anzeige ------------------------------------------------------------------

func _update_camera(snap: bool) -> void:
	var z := clampf(1.0 - maxf(0.0, ship.design.extent() - 4) * 0.05, 0.65, 1.0)
	camera.zoom = camera.zoom.lerp(Vector2(z, z), 1.0 if snap else 0.05)
	camera.position = ship.global_position + ship.velocity * 0.18
	if snap:
		camera.reset_physics_interpolation()


## Mitte des sichtbaren Ausschnitts: Kameraposition, am Kartenrand begrenzt (wie die Camera2D-Grenzen).
func view_center() -> Vector2:
	var half := SCREEN / 2.0 / camera.zoom
	return Vector2(clampf(camera.position.x, half.x, GCWorld.SIZE - half.x),
		clampf(camera.position.y, half.y, GCWorld.SIZE - half.y))


## Sichtbarer Weltausschnitt (dort wächst nichts nach).
func view_rect() -> Rect2:
	var vs := SCREEN / camera.zoom
	return Rect2(view_center() - vs / 2.0, vs)


## Bildschirmposition eines Weltpunkts.
func to_screen(world_pos: Vector2) -> Vector2:
	return (world_pos - view_center()) * camera.zoom + SCREEN / 2.0


func _update_hud() -> void:
	hud.set_values(data["kristalle"], ship.cargo, ship.cargo_capacity(), ship.boost_fuel, ship.st["boost_time"],
		free_drones(), drones.size())
	var b := world.building_near(ship.global_position)
	if not b.is_empty():
		match b["kind"]:
			"fountain":
				if ship.cargo > 0:
					hud.set_prompt("%d Kristall%s verkaufen (+%s)" % [ship.cargo, "e" if ship.cargo > 1 else "",
						GCUi.fmt(ship.cargo * CRYSTAL_VALUE)])
				else:
					hud.set_prompt("Kristalle verkaufen")
			"shop":
				hud.set_prompt("Shop betreten")
			"garage":
				hud.set_prompt("Garage betreten")
			"site":
				hud.set_prompt("Baustelle ansehen")
	elif not marker.target.is_empty():
		var busy := drones_at(marker.target)
		hud.set_prompt("Drohne losschicken (%d frei)%s" % [free_drones(),
			"" if busy == 0 else ", %d baut hier ab" % busy])
	else:
		hud.set_prompt("")
	# Pfeil zur Spawnzone: nur draußen und wenn ihre Mitte nicht im Bild ist
	var home := to_screen(GCWorld.CENTER)
	var outside := ship.global_position.distance_to(GCWorld.CENTER) > GCWorld.SPAWN_RADIUS
	hud.set_home_arrow(outside and not GCHud.ARROW_AREA.has_point(home), home, to_screen(ship.global_position))


func _layer(n: int) -> Control:
	var cl := CanvasLayer.new()
	cl.layer = n
	add_child(cl)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cl.add_child(root)
	return root


func _sfx(n: String) -> void:
	if not _test_mode:
		StonehubSound.play(n)


## Markierung um das Vorkommen, das die Drohnen mit X abbauen würden.
class _Marker extends Node2D:
	var target := {}:
		set(v):
			if v != target:
				target = v
				visible = not target.is_empty()
				if visible:
					position = target["pos"]
				queue_redraw()

	func _init() -> void:
		z_index = 3
		visible = false
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func _draw() -> void:
		if target.is_empty():
			return
		var r: float = target["radius"] + 12.0
		var seg := 16
		for i in seg:
			if i % 2 == 0:
				var a0 := TAU * i / seg
				var a1 := TAU * (i + 1) / seg
				draw_arc(Vector2.ZERO, r, a0, a1, 6, Color(GCArt.CRYSTAL, 0.85), 3.0, true)
