extends Node
## Galactic Crystal – Kristalle farmen, verkaufen, Teile kaufen, das beste Schiff bauen.
## Beschreibung: spezifikation/galactic-crystal.md (Projekt „Vibedeck“).
##
## Ablauf: Spawnzone → hinausfliegen → lose Kristalle einsammeln / Vorkommen mit Drohnen abbauen →
## am Brunnen verkaufen → im Shop Teile kaufen → in der Garage umbauen.

const MAIN_MENU := "res://main.tscn"
const MUSIC := "music_galactic"
const CRYSTAL_VALUE := 10
const DRONE_RANGE := 300.0   ## Vorkommen-Rand höchstens so weit vom Schiff entfernt
const DRONE_LEASH := 360.0   ## weiter weg → Drohnen brechen ab
const AUTOSAVE := 20.0
const SCREEN := Vector2(1280, 800)

enum State { FLY, SHOP, GARAGE, PAUSE }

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
var _drone_layer: Node2D
var _dirty := false
var _autosave_t := 0.0
var _pickup_sound_ms := 0
var _leash_warned := false
var _test_mode := false
var seed_override := -1      ## feste Karte (Tests)


func _ready() -> void:
	OS.low_processor_usage_mode = false  # im Spiel wird jedes Bild gezeichnet (V-Sync begrenzt)
	StonehubInput.ensure_menu_actions()
	setup_input()
	data = GCSave.load_game()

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
	pause_menu = GCMenu.new()
	_layer(10).add_child(pause_menu)
	pause_menu.setup("Pause", "", ["Weiter", "Zurück zum Hauptmenü"])
	pause_menu.chosen.connect(_on_pause_chosen)
	pause_menu.back.connect(_resume)

	_update_hud()
	if not _test_mode:
		StonehubSound.music(MUSIC)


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
		if Input.is_action_just_pressed("gc_pause"):  # Start schließt die Pause wieder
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
		data["stats"]["kristalle"] += got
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


## X: am Gebäude interagieren, sonst Drohnen zum nächsten Vorkommen schicken.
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


## Schickt alle freien Drohnen zum nächsten Vorkommen in Reichweite. Gibt die Anzahl zurück.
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
	var n := 0
	for d in drones:
		if d.is_free():
			d.send(dep, homes[d.bay_index] if d.bay_index < homes.size() else ship.global_position)
			n += 1
	if n == 0:
		hud.toast("Alle Drohnen sind beschäftigt", GCUi.DIM)
		_sfx("gc_error")
	else:
		_sfx("gc_drone")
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

## Verkauft die ganze Ladung. Gibt die Credits zurück.
func sell() -> int:
	if ship.cargo <= 0:
		hud.toast("Keine Kristalle geladen", GCUi.DIM)
		_sfx("gc_error")
		return 0
	var n := ship.cargo
	var earned := n * CRYSTAL_VALUE
	data["credits"] += earned
	data["stats"]["verdient"] += earned
	ship.cargo = 0
	hud.toast("%d Kristalle verkauft: +%s Credits" % [n, GCUi.fmt(earned)], GCUi.GOLD)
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
	shop.open(data["credits"], data["lager"])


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
	if data["credits"] < price:
		_sfx("gc_error")
		return false
	data["credits"] -= price
	data["lager"][id] = int(data["lager"].get(id, 0)) + 1
	_sfx("gc_buy")
	save()
	shop.refresh(data["credits"], data["lager"])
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


# --- Pause / Hauptmenü ----------------------------------------------------------------

func _pause() -> void:
	state = State.PAUSE
	StonehubSound.dim_music(true)
	pause_menu.open(0)


func _resume() -> void:
	pause_menu.close()
	StonehubSound.dim_music(false)
	state = State.FLY


func _on_pause_chosen(i: int) -> void:
	if i == 0:
		_resume()
	else:
		to_main_menu()


func to_main_menu() -> void:
	save()
	set_physics_process(false)
	StonehubSound.dim_music(false)
	get_tree().change_scene_to_file(MAIN_MENU)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


# --- Speichern ----------------------------------------------------------------------

func save() -> void:
	data["cargo"] = ship.cargo
	data["ship"] = ship.design.to_array()
	GCSave.save_game(data)
	_dirty = false
	_autosave_t = 0.0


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
	hud.set_values(data["credits"], ship.cargo, ship.cargo_capacity(), ship.boost_fuel, ship.st["boost_time"],
		free_drones(), drones.size())
	var b := world.building_near(ship.global_position)
	if not b.is_empty():
		match b["kind"]:
			"fountain":
				if ship.cargo > 0:
					hud.set_prompt("%d Kristall%s verkaufen (+%s Credits)" % [ship.cargo, "e" if ship.cargo > 1 else "",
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
		hud.set_prompt("Abbauen mit %d Drohne%s" % [free_drones(), "n" if free_drones() > 1 else ""])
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
