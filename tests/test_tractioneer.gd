extends SceneTree
## Tests für Tractioneer (ohne Bildschirm):
##   godot --headless --fixed-fps 90 --path game --script ../tests/test_tractioneer.gd
## (--fixed-fps 90: ein Physikschritt pro Bild, läuft so schnell wie möglich statt in Echtzeit)
##
## Antriebsstrang (offenes/gesperrtes Differential, Allrad, Übersetzung), Fahrwerk (Ruhelage, Hang
## ohne Wegrutschen), Fahren (Gas, Bremse, rückwärts, Lenken), Traktion (Steigung nur mit Allrad,
## Rad ohne Grip nur mit Sperre), Schlamm (Einsinken, Graben, Wall), Karte (Wege, Furt, Teich,
## Buckelpiste, Bäume nicht im Weg), Fahrten auf der Karte (Rundkurs, Teich, Buckelpiste,
## Steilhang), Ablauf (Fahrzeugwahl, Schalter, Pause, Steuerung, Hauptmenü), Klänge, Rechenzeit.

const DT := 1.0 / 90.0

var failures := 0
var checks := 0
var step_times: Array[int] = []


class TestGround extends TRGround:
	var no_grip_left := false
	var mu := 1.0

	func mu_scale_at(p: Vector3) -> float:
		if no_grip_left and p.x < 0.0:
			return 0.0
		return mu


func _initialize() -> void:
	await process_frame
	_test_drivetrain()
	_test_mud_field()
	await _test_flat()
	await _test_slope_and_traction()
	_test_sounds()
	await _test_map_and_drives()
	await _test_flow()
	_test_performance()
	print("")
	print("%d Prüfungen, %d Fehler" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(ok: bool, msg: String) -> void:
	checks += 1
	if ok:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FEHL ", msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


# --- Antriebsstrang -------------------------------------------------------------------

func _test_drivetrain() -> void:
	print("Antriebsstrang")
	var d := TRDrivetrain.new()
	d.setup(TRTrucks.dachs())
	d.clutch = 1.0
	d.clutch_locked = true
	d.ensure_topology()
	var n := d.dof
	check(d.W[0 * n + 2] == 0.0 and d.W[1 * n + 2] == 0.0, "ohne Allrad: Vorderräder hängen nicht am Antrieb")
	check(d.W[3 * n + 2] < 0.0, "offenes Differential: bremst man links, dreht rechts schneller")
	d.awd = true
	d.ensure_topology()
	check(absf(d.W[0 * n + 2]) > 1e-6, "Allrad an: Vorderachse gekoppelt")
	d.diff_lock = true
	d.ensure_topology()
	check(d.W[3 * n + 2] > 0.0, "Sperre: beide Räder einer Achse drehen gemeinsam")
	d.apply(2, -20.0)
	check(absf(d.q[2] - d.q[3]) < 1e-6 and absf(d.q[0] - d.q[2]) < 1e-6, "Sperre + Allrad: alle Räder gleich schnell")
	var expect := d.ratio() * d.final_drive * d.q[2]
	check(absf(d.q[d.n] - expect) < 1e-6, "Motordrehzahl = Übersetzung × Raddrehzahl (%.1f)" % d.q[d.n])
	check(d.gear_label() == "A1", "Ganganzeige A1")
	d.mode = TRDrivetrain.Mode.LOW
	check(d.gear_label() == "L" and absf(d.ratio() - 6.0 * 2.0) < 1e-9, "Untersetzung L: 1. Gang × 2,0")
	d.gear = -1
	check(d.gear_label() == "R" and d.ratio() < 0.0, "Rückwärtsgang R")
	# Offenes Differential mit einem freien Rad: das freie Rad dreht durch, das andere steht
	var o := TRDrivetrain.new()
	o.setup(TRTrucks.dachs())
	o.clutch = 1.0
	o.clutch_locked = true
	o.ensure_topology()
	for i in 90:
		o.apply(o.n, 200.0 * DT)
		o.apply(3, clampf(-o.q[3] / o.w_eff(3), -1e6, 1e6))  # rechtes Rad festgehalten
	check(o.q[2] > 1.0 and absf(o.q[3]) < 1e-6, "offen: freies Rad dreht (%.1f rad/s), gehaltenes steht" % o.q[2])
	check(o.engine_torque(1.0) > o.engine_torque(0.0), "Gas erhöht das Motormoment")
	o.q[o.n] = TRDrivetrain.rpm_to_w(o.max_rpm + 100.0)
	check(o.engine_torque(1.0) < 0.0, "Begrenzer über Höchstdrehzahl")


# --- Schlamm --------------------------------------------------------------------------

func _test_mud_field() -> void:
	print("Schlamm")
	var m := TRMudField.new()
	m.setup("Test", Rect2(0, 0, 4, 4), 1.0, 15000.0, 140000.0, func(_x: float, _z: float) -> float: return 0.4, 1)
	check(absf(m.thickness(2, 2) - 0.6) < 1e-4, "Schlammdicke = Spiegel − Boden (0,6 m)")
	var s0 := m.surface(2, 2)
	for i in 90:
		m.press(2.0, 2.0, 0.0, 1.0, 0.2, 0.4, 45000.0, 0.0, DT)
	var zeq := (45000.0 - 15000.0) / 140000.0
	check(absf(m.rut_depth(2, 2) - zeq) < 0.01, "Rad sinkt bis zur Tragfähigkeit ein (%.2f m)" % m.rut_depth(2, 2))
	check(m.surface(2, 2) < s0 - 0.15, "Oberfläche unter dem Rad tiefer")
	check(m.surface(2.0 + 0.35, 2.0) > m.surface(2.0 + 0.6, 2.0), "Wall neben der Spur")
	for i in 300:
		m.press(2.0, 2.0, 0.0, 1.0, 0.2, 0.4, 45000.0, 6.0, DT)
	check(absf(m.rut_depth(2, 2) - 0.6) < 1e-4, "durchdrehendes Rad gräbt bis auf festen Boden")
	check(m.surface(2, 2) >= 0.4 - 1e-4, "nie tiefer als der feste Boden")
	check(m.dirty, "Verformung markiert die Darstellung zum Hochladen")
	var light := TRMudField.new()
	light.setup("Leicht", Rect2(0, 0, 4, 4), 1.0, 15000.0, 140000.0, func(_x: float, _z: float) -> float: return 0.4, 1)
	for i in 90:
		light.press(2.0, 2.0, 0.0, 1.0, 0.2, 0.4, 25000.0, 0.0, DT)
	check(light.rut_depth(2, 2) < m.rut_depth(2, 2) and light.rut_depth(2, 2) > 0.0, "leichtere Last sinkt weniger tief ein")


# --- Ebene Fläche ---------------------------------------------------------------------

func _make_ground(angle_deg: float, mu := 1.0, no_grip_left := false) -> TestGround:
	var g := TestGround.new()
	g.mu = mu
	g.no_grip_left = no_grip_left
	root.add_child(g)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(80, 2, 600)
	cs.shape = bs
	cs.position = Vector3(0, -1, 0)
	body.add_child(cs)
	body.rotation.x = deg_to_rad(angle_deg)
	g.add_child(body)
	return g


func _spawn(g: TRGround, id: String, angle_deg := 0.0) -> TRVehicle:
	var v := TRVehicle.new()
	v.setup(TRTrucks.by_id(id), g, false)
	g.add_child(v)
	var a := deg_to_rad(angle_deg)
	v.place(Vector3(0, 1.0, 0), 0.0)
	v.rotation.x = a
	v.global_position = Vector3(0, float(v.def["wheel_radius"]) / cos(a) + 0.05, 0)
	return v


func _free_ground(g: TRGround) -> void:
	g.queue_free()
	await physics_frame


func _test_flat() -> void:
	print("Fahren auf ebener Fläche")
	for id in ["bison", "dachs"]:
		var g := _make_ground(0.0)
		await physics_frame
		var v := _spawn(g, id)
		await frames(180)
		var rest_ok := true
		for w in v.wheels:
			if not w.contact or absf(w.x - w.down) > 0.03:
				rest_ok = false
		check(rest_ok and v.linear_velocity.length() < 0.05, "%s: steht ruhig, alle Räder in Ruhelage" % id)
		v.input_gas = 1.0
		for i in 90 * 8:
			await physics_frame
			step_times.append(v.last_step_usec)
		check(v.speed_long * 3.6 > 25.0 and v.drive.gear >= 3, "%s: Vollgas 8 s → %.0f km/h im Gang %s" % [id, v.speed_long * 3.6, v.drive.gear_label()])
		v.input_gas = 0.0
		v.input_brake = 1.0
		var t := 0
		while v.speed_long > 0.2 and t < 90 * 8:
			await physics_frame
			t += 1
		check(t < 90 * 6, "%s: Bremsen bis zum Stand in %.1f s" % [id, t / 90.0])
		await frames(90)
		check(v.direction == -1 and v.drive.gear_label() == "R", "%s: LT im Stand halten → Rückwärtsgang" % id)
		await frames(180)
		check(v.speed_long < -1.0, "%s: fährt rückwärts (%.1f km/h)" % [id, v.speed_long * 3.6])
		v.input_brake = 0.0
		v.input_gas = 1.0
		await frames(180)
		check(v.direction == 1, "%s: RT schaltet zurück auf vorwärts" % id)
		v.input_gas = 0.5
		v.input_steer = -1.0
		var yaw0 := v.rotation.y
		await frames(270)
		check(wrapf(v.rotation.y - yaw0, -PI, PI) > 0.2, "%s: Stick links → LKW fährt nach links" % id)
		await _free_ground(g)


func _test_slope_and_traction() -> void:
	print("Hang und Traktion")
	for id in ["bison", "dachs"]:
		# Am 25°-Hang stehen bleiben (Haltebremse ohne Gas)
		var g := _make_ground(25.0)
		await physics_frame
		var v := _spawn(g, id, 25.0)
		await frames(180)
		var p0 := v.global_position
		await frames(450)
		check((v.global_position - p0).length() < 0.02, "%s: 25°-Hang: rutscht nicht weg (%.1f mm in 5 s)" % [id, (v.global_position - p0).length() * 1000.0])
		await _free_ground(g)
		# Steigung 18° bei wenig Grip: nur mit Allrad
		var climbed := []
		for awd in [false, true]:
			g = _make_ground(18.0, 0.6)
			await physics_frame
			v = _spawn(g, id, 18.0)
			await frames(120)
			v.set_low(true)
			v.set_awd(awd)
			var start := v.global_position
			v.input_gas = 1.0
			await frames(540)
			climbed.append((v.global_position - start).dot(-v.global_transform.basis.z))
			await _free_ground(g)
		check(climbed[0] < 2.0 and climbed[1] > 4.0, "%s: 18° rutschig: ohne Allrad %.1f m, mit Allrad %.1f m bergauf" % [id, climbed[0], climbed[1]])
		# Linke Räder ohne Grip: offenes Differential bleibt stehen, Sperre fährt
		var moved := []
		for lock in [false, true]:
			g = _make_ground(3.0, 1.0, true)
			await physics_frame
			v = _spawn(g, id, 3.0)
			await frames(90)
			v.set_low(true)
			v.set_awd(true)
			v.set_diff_lock(lock)
			var s0 := v.global_position
			v.input_gas = 1.0
			await frames(360)
			moved.append((v.global_position - s0).dot(-v.global_transform.basis.z))
			await _free_ground(g)
		check(moved[0] < 0.5 and moved[1] > 2.0, "%s: links kein Grip, 3° bergauf: offen %.2f m, gesperrt %.1f m" % [id, moved[0], moved[1]])


# --- Klänge ---------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var missing := []
	for s in ["tr_menu_move", "tr_menu_accept", "tr_menu_back", "tr_toggle_on", "tr_toggle_off", "tr_shift",
			"tr_handbrake", "tr_start", "tr_engine_low", "tr_engine_high", "tr_mud_loop", "tr_water_loop",
			"tr_bump", "tr_ambient", "music_tractioneer"]:
		if not ResourceLoader.exists("res://audio/%s.wav" % s):
			missing.append(s)
	check(missing.is_empty(), "alle Klänge vorhanden %s" % ("" if missing.is_empty() else str(missing)))
	var st := TRAudio.loop_stream("tr_engine_low")
	check(st != null and st.loop_mode == AudioStreamWAV.LOOP_FORWARD and st.loop_end > 20000, "Motorgeräusch als Schleife")


# --- Karte und Fahrten ------------------------------------------------------------------

func _test_map_and_drives() -> void:
	print("Karte")
	var game: Node = load("res://games/tractioneer/tractioneer.tscn").instantiate()
	game._test_mode = true
	game.player_input = false
	root.add_child(game)
	while not game.loaded:
		await process_frame
	var w: TRWorld = game.world
	check(w.surface_at(Vector3(w.spawn_pos.x, 0, w.spawn_pos.z), null) == TRGround.Surf.ROAD, "Start liegt auf dem Feldweg")
	var inside := true
	for p in w.road:
		if absf(p.x) > TRWorld.WALL - 4.0 or absf(p.y) > TRWorld.WALL - 4.0:
			inside = false
	check(inside and w.road[0].distance_to(w.road[w.road.size() - 1]) < 4.0, "Rundkurs geschlossen und innerhalb des Rands")
	var ford_depth := w.water_depth(Vector3(w.ford.x, w.height_at(w.ford.x, w.ford.y), w.ford.y))
	check(ford_depth > 0.3 and ford_depth < 0.55, "Furt %.2f m tief" % ford_depth)
	var mid := w.stream[int(w.stream.size() * 0.25)]
	var deep := w.water_depth(Vector3(mid.x, w.height_at(mid.x, mid.y), mid.y))
	check(deep > 0.6, "Bach abseits der Furt tiefer (%.2f m)" % deep)
	var pond: TRMudField = w.mud_fields[0]
	var dmax := 0.0
	for d in pond.d0:
		dmax = maxf(dmax, d)
	check(dmax > 0.4 and dmax < 0.7, "Matschteich bis %.2f m tief" % dmax)
	check(w.mud_fields.size() == 3, "Teich und zwei Pfützen auf dem Feldweg")
	var bad_trees := 0
	for t: Array in w.trees:
		var tp: Vector3 = t[0]
		var p := Vector2(tp.x, tp.z)
		if w._near_paths(p, 2.0) or w.pond_rect.has_point(p) or TRWorld.MOGULS.has_point(p):
			bad_trees += 1
	check(bad_trees == 0 and w.trees.size() > 200, "%d Bäume, keiner auf Wegen, Teich oder Buckelpiste" % w.trees.size())
	var cz := TRWorld.MOGULS.get_center().y
	var bump := w.height_at(-96.0, cz + 1.2) - w._mogul_base(-96.0)
	check(bump > 0.65 and bump < 0.85, "Buckel %.2f m hoch" % bump)
	var hill: Dictionary = TRWorld.HILLS[1]
	var top: Vector2 = hill["pos"]
	var max_slope := 0.0
	for k in range(4, 40):
		var p: Vector2 = top + (hill["dir"] as Vector2).normalized() * k
		max_slope = maxf(max_slope, w.slope_at(p.x, p.y))
	check(max_slope > 0.55 and max_slope < 0.7, "Steilhang bis %.0f° steil" % rad_to_deg(atan(max_slope)))

	print("Fahrten auf der Karte")
	game.start_drive()
	var t0: TRVehicle = game.truck
	var r := await _follow(game, w.road, 1, 120, 40.0, 40.0, true)
	check(r["reached"] >= 120 and r["tilt"] < 25.0, "Bison: Feldweg 240 m bei 40 km/h, max. Neigung %.0f°" % r["tilt"])
	# Teich: Bison ohne Allrad bleibt stecken, mit Allrad kommt er durch
	var pond_res := []
	for mode in ["2WD", "AWD"]:
		_reset_mud(w)
		await _teleport(game, Vector2(-6.5, -18.0), PI)
		t0 = game.truck
		t0.set_awd(mode == "AWD")
		t0.set_diff_lock(false)
		t0.set_low(true)
		var path := PackedVector2Array()
		for k in 25:
			path.append(Vector2(-6.0, -16.0 + k * 1.6))
		var pr := await _follow(game, path, 0, 24, 7.0, 40.0, false, 0.7)
		pond_res.append(pr["reached"])
	var ruts := 0.0
	for z in pond.z:
		ruts = maxf(ruts, z)
	check(pond_res[0] < 20 and pond_res[1] >= 24, "Teich (Bison): ohne Allrad stecken (%d/24), mit Allrad durch (%d/24)" % pond_res)
	check(ruts > 0.2, "Spuren im Teich (%.2f m tief)" % ruts)
	# Dachs: Buckelpiste nur mit Sperre, Teich mit Allrad + Sperre
	game.spawn_truck(1)
	var mog := []
	for lock in [false, true]:
		await _teleport(game, Vector2(-108.0, cz), -PI / 2.0)
		var t1: TRVehicle = game.truck
		t1.set_awd(true)
		t1.set_low(true)
		t1.set_diff_lock(lock)
		var path := PackedVector2Array()
		for k in 30:
			path.append(Vector2(-106.0 + k * 2.0, cz))
		var mr := await _follow(game, path, 0, 28, 6.0, 30.0, false)
		mog.append(mr["reached"])
	check(mog[0] < 15 and mog[1] >= 22, "Buckelpiste (Dachs): offen stecken (%d/28), mit Sperre durch (%d/28)" % mog)
	_reset_mud(w)
	await _teleport(game, Vector2(-6.5, -18.0), PI)
	var t2: TRVehicle = game.truck
	t2.set_awd(true)
	t2.set_diff_lock(true)
	t2.set_low(true)
	var path2 := PackedVector2Array()
	for k in 25:
		path2.append(Vector2(-6.0, -16.0 + k * 1.6))
	var dr := await _follow(game, path2, 0, 24, 7.0, 40.0, false, 0.7)
	check(dr["reached"] >= 24, "Teich (Dachs): mit Allrad und Sperre durch (%d/24)" % dr["reached"])
	# Steilhang: Dachs nur mit Allrad
	var top_h := w.height_at(top.x, top.y)
	var foot: Vector2 = top + (hill["dir"] as Vector2).normalized() * 44.0
	var gains := []
	for awd in [false, true]:
		await _teleport(game, foot, atan2((hill["dir"] as Vector2).x, (hill["dir"] as Vector2).y))
		var t3: TRVehicle = game.truck
		t3.set_awd(awd)
		t3.set_diff_lock(false)
		t3.set_low(true)
		var h0 := t3.global_position.y
		await _follow(game, PackedVector2Array([top]), 0, 1, 10.0, 25.0, false)
		gains.append(t3.global_position.y - h0)
	check(gains[0] < 5.0 and gains[1] > 9.0, "Steilhang (Dachs): ohne Allrad %.1f m, mit Allrad %.1f m (Gipfel +%.0f m)" % [gains[0], gains[1], top_h - w.spawn_pos.y])
	game.queue_free()
	await process_frame


func _reset_mud(w: TRWorld) -> void:
	for m in w.mud_fields:
		m.z.fill(0.0)
		m.b.fill(0.0)
		for k in m.z.size():
			m._refresh(k)


func _teleport(game: Node, p: Vector2, yaw: float) -> void:
	var w: TRWorld = game.world
	var t: TRVehicle = game.truck
	t.place(Vector3(p.x, w.height_at(p.x, p.y) + float(t.def["wheel_radius"]) + 0.1, p.y), yaw)
	t.input_gas = 0.0
	t.input_brake = 0.0
	t.input_steer = 0.0
	await frames(60)


## Einfacher Fahrer: lenkt zum nächsten Wegpunkt, hält das Tempo. Gibt erreichte Punkte zurück.
func _follow(game: Node, path: PackedVector2Array, start_i: int, count: int, kmh: float, max_t: float,
		closed: bool, max_gas := 1.0) -> Dictionary:
	var t: TRVehicle = game.truck
	var i := start_i
	var reached := 0
	var time := 0.0
	var tilt := 0.0
	while time < max_t and reached < count:
		var p := Vector2(t.global_position.x, t.global_position.z)
		while reached < count and p.distance_to(path[i % path.size()]) < 7.0:
			i += 1
			reached += 1
			if not closed and i >= path.size():
				reached = count
		var target := path[i % path.size()] if closed else path[mini(i, path.size() - 1)]
		var f3 := -t.global_transform.basis.z
		var err := Vector2(f3.x, f3.z).normalized().angle_to((target - p).normalized())
		t.input_steer = clampf(err * 2.5, -1.0, 1.0)
		var v := t.speed_long * 3.6
		t.input_gas = clampf((kmh - v) * 0.15, 0.0, max_gas)
		t.input_brake = clampf((v - kmh - 4.0) * 0.1, 0.0, 1.0)
		await physics_frame
		step_times.append(t.last_step_usec)
		time += DT
		tilt = maxf(tilt, rad_to_deg(acos(clampf(t.global_transform.basis.y.dot(Vector3.UP), -1.0, 1.0))))
	t.input_gas = 0.0
	t.input_steer = 0.0
	return {"reached": reached, "time": time, "tilt": tilt}


# --- Ablauf ---------------------------------------------------------------------------

func _test_flow() -> void:
	print("Ablauf")
	var game: Node = load("res://games/tractioneer/tractioneer.tscn").instantiate()
	game._test_mode = true
	game.player_input = false
	root.add_child(game)
	while not game.loaded:
		await process_frame
	check(game.state == game.State.SELECT and game.select.visible and not game.hud.visible, "Start: Fahrzeugwahl sichtbar, Anzeige aus")
	check(game.truck.def["id"] == "bison", "erster LKW: Bison 6×6")
	game._on_select_changed(1)
	await frames(5)
	check(game.truck.def["id"] == "dachs" and game.truck_index == 1, "Auswahl wechselt den LKW sofort (Dachs 4×4)")
	game._on_select_chosen(1)
	check(game.state == game.State.DRIVE and game.hud.visible and not game.select.visible, "A: losfahren, Anzeige sichtbar")
	var t: TRVehicle = game.truck
	game.toggle_awd()
	game.toggle_diff()
	game.toggle_low()
	game.toggle_handbrake()
	check(t.drive.awd and t.drive.diff_lock and t.is_low() and t.handbrake, "Schalter: Allrad, Sperre, Low, Handbremse an")
	game.toggle_awd()
	game.toggle_diff()
	game.toggle_low()
	game.toggle_handbrake()
	check(not t.drive.awd and not t.drive.diff_lock and not t.is_low() and not t.handbrake, "Schalter wieder aus")
	game.pause()
	await process_frame
	check(paused and game.pause_menu.visible and game.state == game.State.PAUSE, "Pause: Spiel angehalten, Menü offen")
	check(game.pause_menu.items == game.PAUSE_ITEMS and game.PAUSE_ITEMS[-1] == "Zurück zum Hauptmenü", "Pause-Menü mit sechs Einträgen")
	game._on_pause_chosen(4)
	check(game.help.visible and not game.pause_menu.visible and game.state == game.State.HELP, "Steuerung anzeigen")
	game._close_help()
	check(game.pause_menu.visible and game.pause_menu.index == 4, "zurück ins Pause-Menü")
	# LKW umwerfen, dann aufrichten
	game.resume()
	t.global_transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), t.global_position + Vector3(0, 1.5, 0))
	await frames(60)
	game.pause()
	game._on_pause_chosen(1)
	await frames(90)
	check(t.global_transform.basis.y.dot(Vector3.UP) > 0.9 and not paused, "LKW aufrichten: steht wieder auf den Rädern")
	t.global_position += Vector3(30, 0, 0)
	game.pause()
	game._on_pause_chosen(2)
	await frames(30)
	var sp: Vector3 = game.world.spawn_pos
	check(Vector2(t.global_position.x, t.global_position.z).distance_to(Vector2(sp.x, sp.z)) < 2.0, "Zurück zum Start")
	game.pause()
	game._on_pause_chosen(3)
	check(game.state == game.State.SELECT and game.select.visible and not paused, "Fahrzeug wechseln → Fahrzeugwahl")
	game._on_select_chosen(0)
	game.pause()
	game._on_pause_chosen(5)
	await process_frame
	await process_frame
	check(not paused and current_scene != null and current_scene.name == "Main", "Zurück zum Hauptmenü (Spiel nicht mehr angehalten)")


# --- Rechenzeit -----------------------------------------------------------------------

func _test_performance() -> void:
	print("Rechenzeit")
	step_times.sort()
	var sum := 0
	for v in step_times:
		sum += v
	var avg := sum / maxi(step_times.size(), 1)
	var p99 := step_times[int(step_times.size() * 0.99)] if step_times.size() > 0 else 0
	print("  Fahrphysik je Schritt: Ø %d µs, 99. Perzentil %d µs (%d Schritte; Budget bei 90 FPS: 11 111 µs)" % [avg, p99, step_times.size()])
	check(avg < 2500 and p99 < 6000, "Fahrphysik bleibt deutlich unter dem Bildbudget")
