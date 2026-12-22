extends SceneTree
## Tests für Schlidderstein (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_schlidderstein.gd
## Wertung, Fahrphysik (Ruhelage, Kupplung, Abwürgen, Schalten, Automatik, Handbremse, Kupplungskick, Nachlauf,
## Hindernisse), Drift-Bot mit jedem Auto, Strecken und Insel, Kamera, Aufgaben, Freischalten, Spielstand,
## echte Spielszene mit Tastendrücken, Klänge, Rechenzeit.

const DT := SLCar.TICK

var failures := 0
var checks := 0
var worlds := {}
var step_us := 0.0


func _initialize() -> void:
	await process_frame
	SLSave.dir = "user://schlidderstein_test"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SLSave.dir))
	_clean()
	_test_data()
	_test_score()
	_test_physics()
	_test_bots()
	_test_worlds()
	_test_tracks_driven()
	_test_camera()
	_test_tasks()
	_test_save()
	_test_sounds()
	await _test_scene()
	_clean()
	print("%d Prüfungen, %d Fehler" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FEHLER ", what)


func _clean() -> void:
	var d := ProjectSettings.globalize_path(SLSave.dir)
	if DirAccess.dir_exists_absolute(d):
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d + "/" + f)


func _world(id: String) -> SLWorld:
	if not worlds.has(id):
		worlds[id] = SLIsland.build() if id == "insel" else SLTracks.build(id)
	return worlds[id]


func _car(id := "kiesel", w: SLWorld = null, auto := true, p := Vector3.ZERO, yaw := 0.0) -> SLCar:
	var c := SLCar.new()
	c.world = w if w != null else SLWorld.flat_world(3000.0)
	c.setup(id)
	c.automatic = auto
	c.place(p, yaw)
	return c


func _run(c: SLCar, secs: float, each := Callable()) -> void:
	for i in int(secs * 90.0):
		c.step()
		if each.is_valid():
			each.call()


# --- Daten ------------------------------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	check(SLCars.ORDER.size() == 8 and SLCars.CARS.size() == 8, "acht Autos")
	var ok := true
	for id in SLCars.ORDER:
		var d := SLCars.get_car(id)
		ok = ok and (d["gears"] as Array).size() in [5, 6] and (d["werte"] as Array).size() == 6 and float(d["lock"]) >= 35.0 and float(d["lock"]) <= 62.0
	check(ok, "Getriebe, Wertebalken und Lenkwinkel vollständig")
	var free := SLCars.ORDER.filter(func(id: String) -> bool: return int(SLCars.get_car(id)["frei"]) == 0)
	check(free == ["kiesel", "feldspat", "transporter"], "drei Autos von Beginn an")
	ok = true
	for id in SLCars.ORDER:
		var t: int = SLCarModel.build(id)["tris"]
		ok = ok and t >= 1500 and t <= 3000
	check(ok, "Automodelle mit 1.500 bis 3.000 Dreiecken")


# --- Wertung ----------------------------------------------------------------------------------------------

func _score(s: SLScore, secs: float, beta: float, kmh := 80.0, off := false) -> Array:
	var ev := []
	for i in int(round(secs * 90.0)):
		s.step(DT, beta, kmh, 4, 0.0, false, off)
		ev.append_array(s.take_events())
	return ev


func _has(ev: Array, type: String) -> bool:
	return ev.any(func(e: Dictionary) -> bool: return e["type"] == type)


func _test_score() -> void:
	print("Wertung")
	var s := SLScore.new()
	_score(s, 2.0, 11.0)
	check(not s.active, "unter 12° kein Drift")
	_score(s, 2.0, 40.0, 25.0)
	check(not s.active, "unter 30 km/h kein Drift")
	_score(s, 1.0, 30.0)
	check(s.active and absf(s.open_points - 100.0) < 3.0, "30° bei 80 km/h: 100 Punkte je Sekunde (%.1f)" % s.open_points)
	var ev := _score(s, 3.9, 0.0)
	check(s.active and not _has(ev, "gut"), "3,9 s Pause: Serie läuft noch")
	_score(s, 0.5, 30.0)
	ev = _score(s, 3.9, 0.0)
	check(s.active, "neuer Drift setzt die Pause zurück")
	ev = _score(s, 0.2, 0.0)
	check(not s.active and _has(ev, "gut"), "nach 4 s ohne Drift gutgeschrieben")
	s = SLScore.new()
	_score(s, 10.05, 45.0)
	check(absf(s.mult - 1.5) < 0.001, "+0,1 je 2 s Drift (×%.1f nach 10 s)" % s.mult)
	_score(s, 0.5, 0.0)
	ev = _score(s, 0.2, -45.0)
	check(_has(ev, "wechsel") and absf(s.mult - 2.0) < 0.001, "Richtungswechsel innerhalb 1 s: +0,5")
	_score(s, 1.2, 0.0)
	ev = _score(s, 0.2, 45.0)
	check(not _has(ev, "wechsel"), "nach mehr als 1 s Pause kein Richtungswechsel")
	for k in 40:
		_score(s, 0.1, 40.0 if k % 2 == 0 else -40.0)
	check(absf(s.mult - 10.0) < 0.001, "Multiplikator höchstens ×10")
	s.hit(2.0)
	check(s.active and absf(s.mult - 5.0) < 0.001, "leichter Kontakt halbiert den Multiplikator")
	s.hit(5.0)
	ev = s.take_events()
	check(not s.active and _has(ev, "verloren") and ev[-1]["grund"] == "Wand", "harter Aufprall: Serie verloren")
	_score(s, 1.0, 40.0)
	ev = _score(s, 0.1, 115.0)
	check(_has(ev, "verloren") and ev[0]["grund"] == "Dreher", "über 110°: Dreher")
	_score(s, 1.0, 40.0)
	ev = _score(s, 0.9, 40.0, 80.0, true)
	check(s.active, "kurz neben der Fahrbahn: Serie läuft")
	ev = _score(s, 0.3, 40.0, 80.0, true)
	check(_has(ev, "verloren") and ev[0]["grund"] == "Fahrbahn verlassen", "länger als 1 s neben der Fahrbahn: verloren")
	check(is_equal_approx(SLScore.angle_factor(12.0), 0.3) and is_equal_approx(SLScore.angle_factor(30.0), 1.0) and is_equal_approx(SLScore.angle_factor(45.0), 1.4)
		and is_equal_approx(SLScore.angle_factor(75.0), 1.6) and is_equal_approx(SLScore.angle_factor(110.0), 1.0), "Winkelfaktor laut Tabelle")
	check(is_equal_approx(SLScore.speed_factor(400.0), 2.0), "Tempofaktor höchstens 2")


# --- Physik -----------------------------------------------------------------------------------------------

func _test_physics() -> void:
	print("Fahrphysik")
	var flat := SLWorld.flat_world(3000.0)
	var ok := true
	for id in SLCars.ORDER:
		var c := _car(id, flat, false)
		_run(c, 4.0)
		ok = ok and c.speed < 0.02 and absf(c.pos.y - float(c.d["h"])) < 0.03 and c.basis.y.y > 0.999 and not c.stalled and c.pos.length() < 1.0
	check(ok, "Ruhelage: alle Autos stehen still, Motor läuft im Leerlauf")
	# von Hand anfahren
	var c := _car("kiesel", flat, false)
	c.in_clutch = true
	c.in_gas = 0.6
	_run(c, 0.4)
	c.shift_up()
	_run(c, 0.4)
	check(c.gear == 1 and c.speed < 0.2, "erster Gang bei getretener Kupplung: Wagen steht")
	c.in_clutch = false
	_run(c, 2.0)
	check(c.kmh() > 12.0 and not c.stalled, "mit Gas die Kupplung kommen lassen: fährt an (%d km/h)" % c.kmh())
	c.in_gas = 1.0
	_run(c, 1.4)
	var r0 := c.rpm
	c.shift_up()
	_run(c, 0.5)
	check(c.gear == 2 and c.rpm < r0, "Hochschalten ohne Kupplung senkt die Drehzahl")
	c.shift_down()
	_run(c, 0.3)
	check(c.gear == 1 and c.rpm > r0 * 0.75, "Runterschalten hebt die Drehzahl")
	# Abwürgen und Neustart
	c = _car("kiesel", flat, false)
	c.in_clutch = true
	_run(c, 0.3)
	c.shift_up()
	_run(c, 0.3)
	c.in_clutch = false
	c.in_brake = 1.0
	_run(c, 1.5)
	check(c.stalled and _has(c.take_events(), "abgewuergt"), "Kupplung ohne Gas bei getretener Bremse: abgewürgt")
	c.in_clutch = true
	_run(c, 1.2)
	check(not c.stalled and c.rpm > 500.0, "Kupplung treten startet den Motor neu")
	c.in_clutch = false
	# Rückwärts
	c = _car("kiesel", flat, false)
	c.in_clutch = true
	_run(c, 0.2)
	c.shift_up()
	_run(c, 0.2)
	c.shift_down()
	_run(c, 0.2)
	c.in_gas = 0.6
	c.in_clutch = false
	_run(c, 2.0)
	check(c.gear == -1 and c.vel.dot(c.forward()) < -2.0, "aus dem ersten Gang im Stand runter: Rückwärtsgang")
	# Automatik
	c = _car("feldspat", flat)
	c.in_gas = 1.0
	_run(c, 9.0)
	check(c.gear >= 3 and c.kmh() > 100.0, "Schaltautomatik fährt an und schaltet hoch (Gang %d, %d km/h)" % [c.gear, c.kmh()])
	var v0 := c.speed
	var p0 := c.pos
	c.in_gas = 0.0
	c.in_brake = 1.0
	_run(c, 7.0)
	check(c.speed < 1.5 or c.gear == -1, "Bremse hält den Wagen an")
	check(v0 > 20.0 and c.pos.distance_to(p0) < 130.0, "Bremsweg glaubhaft")
	# Höchstgeschwindigkeit und Beschleunigung staffeln sich
	var a := _car("kei", flat)
	var b := _car("obsidian", flat)
	a.in_gas = 1.0
	b.in_gas = 1.0
	_run(a, 10.0)
	_run(b, 10.0)
	check(b.kmh() > a.kmh() + 30.0, "Obsidian R deutlich schneller als der Kiesflitzer")
	# Handbremse blockiert nur hinten
	c = _car("feldspat", flat)
	c.in_gas = 1.0
	_run(c, 5.0)
	c.in_gas = 0.0
	c.in_hand = 1.0
	_run(c, 0.5)
	check(absf(c.spin[2]) < 1.0 and absf(c.spin[3]) < 1.0 and c.spin[0] > 20.0, "Handbremse blockiert die Hinterräder, vorn rollen sie")
	c.in_steer = 1.0
	_run(c, 0.9)
	check(rad_to_deg(absf(c.beta)) > 20.0, "Handbremse und Einlenken bringt das Heck herum (%d°)" % rad_to_deg(absf(c.beta)))
	# Kupplungskick gegen gleichmäßiges Gas
	var betas := []
	for kick: bool in [false, true]:
		c = _car("kiesel", flat, false)
		c.vel = Vector3(0, 0, -13.0)
		for i in 4:
			c.spin[i] = 13.0 / c.radius
		c.gear = 2
		c.we = c.spin[2] * c.ratio()
		c.clutch = 1.0
		c.in_steer = 0.35
		c.in_gas = 0.5
		_run(c, 0.8)
		if kick:
			c.in_clutch = true
			c.in_gas = 1.0
			_run(c, 0.3)
			c.in_clutch = false
		var m := 0.0
		for i in 60:
			c.step()
			m = maxf(m, c.rear_slip())
		betas.append(m)
	check(betas[1] > betas[0] + 2.0, "Kupplungskick lässt die Hinterräder durchdrehen (Schlupf %.1f statt %.1f m/s)" % [betas[1], betas[0]])
	# Hände locker: im Drift stellen sich die Räder in Fahrtrichtung
	c = _car("feldspat", flat)
	c.vel = Vector3(0, 0, -18.0)
	c.basis = Basis(Vector3.UP, 0.5)
	for i in 4:
		c.spin[i] = 17.0 / c.radius
	c.gear = 2
	_run(c, 0.25)
	check(c.steer > 0.1, "losgelassener Stick lenkt durch Nachlauf gegen (%.0f°)" % rad_to_deg(c.steer))
	# Untergründe
	var way := []
	for ch: int in [SLWorld.Ch.ASPHALT, SLWorld.Ch.GRAVEL]:
		c = _car("kiesel", SLWorld.flat_world(3000.0, ch))
		c.vel = Vector3(0, 0, -20.0)
		for i in 4:
			c.spin[i] = 20.0 / c.radius
		c.in_brake = 1.0
		_run(c, 3.6)
		way.append(c.pos.length())
	check(way[1] > way[0] * 1.2, "auf Schotter längerer Bremsweg")
	# Hindernis
	var w := SLWorld.flat_world(400.0)
	w.add_rail(Vector3(-60, 0, -40), Vector3(60, 0, -40), 0.9)
	c = _car("basalt", w)
	c.in_gas = 1.0
	var far := [0.0]
	_run(c, 8.0, func() -> void: far[0] = minf(far[0], c.pos.z))
	check(far[0] > -40.0 and _has(c.take_events(), "aufprall"), "Leitplanke hält auf und meldet den Aufprall")
	check(c.pos.is_finite() and c.basis.y.y > 0.7, "Wagen bleibt nach dem Aufprall auf den Rädern")
	# Abstimmung wirkt
	var t := SLCars.default_tune()
	t["lock"] = 5
	t["final"] = -5
	var x := SLCar.new()
	x.world = flat
	x.setup("kiesel", t)
	c = _car("kiesel", flat)
	check(x.lock > c.lock and x.final < c.final, "Abstimmung verändert Lenkwinkel und Achsübersetzung")


func _test_bots() -> void:
	print("Drift-Bot")
	var flat := SLWorld.flat_world(600.0)
	var t0 := Time.get_ticks_usec()
	var n := 0
	for id in SLCars.ORDER:
		var c := _car(id, flat)
		var bot := SLBot.new(c)
		bot.circle(Vector3.ZERO, 20.0, 1.0)
		var s := SLScore.new()
		var spins := 0
		var drift := 0
		for i in 60 * 90:
			bot.drive()
			c.step()
			n += 1
			s.step(DT, rad_to_deg(c.beta), c.kmh(), 4, 0.0, c.vel.dot(c.forward()) < -1.0)
			for e: Dictionary in s.take_events():
				if e["type"] == "verloren":
					spins += 1
			if i > 6 * 90 and s.drifting:
				drift += 1
		check(spins == 0 and drift > 54 * 90 * 0.8, "%s: 60 s Kreisdrift ohne Dreher (%d %% im Drift, ×%.1f)" % [c.d["name"], drift * 100 / (54 * 90), s.mult])
	step_us = float(Time.get_ticks_usec() - t0) / n
	check(step_us < 600.0, "Physik mit Bot und Wertung %d µs je Takt (Budget 600)" % step_us)


# --- Welten -----------------------------------------------------------------------------------------------

func _test_worlds() -> void:
	print("Strecken und Insel")
	for id: String in SLTracks.ORDER + ["insel"]:
		var t0 := Time.get_ticks_msec()
		var w := _world(id)
		var ms := Time.get_ticks_msec() - t0
		var off := 0
		var blocked := 0
		var steep := 0.0
		for p in w.paths:
			for i in p.size():
				var q := p.P[i]
				# Mitte der beiden Kreisverkehre ist bepflanzt
				if id == "insel" and minf(q.distance_to(SLIsland.HUB), q.distance_to(Vector3(-375, 5, 270))) < 14.0:
					continue
				if not SLWorld.is_paved(w.surface(q.x, q.z, w.terrain_h(q.x, q.z))) and p.marks != "keine":
					off += 1
				if i > 6 and i < p.size() - 6 and i % 3 == 0 and not w.is_free(q, 1.2):
					blocked += 1
				if i > 0:
					steep = maxf(steep, absf(q.y - p.P[i - 1].y) / SLPath.STEP)
		check(off == 0, "%s: Fahrbahn durchgehend befestigt" % id)
		check(blocked == 0, "%s: Fahrbahn frei von Hindernissen (%d)" % [id, blocked])
		check(steep < 0.32, "%s: größte Steigung %d %%" % [id, steep * 100.0])
		check(ms < 6000, "%s: in %d ms gebaut" % [id, ms])
	for id in SLTracks.ORDER:
		var p := _world(id).main_path
		check(p.length > 1000.0 and p.closed, "%s: %d m Rundkurs" % [id, p.length])
	var w := _world("insel")
	check(w.size >= 1590.0, "Insel 1,6 km breit")
	var c := Vector3(-408, 5, 98)
	var y := 5.0
	var jump := 0.0
	for k in 1440:
		var a := TAU * k / 720.0
		var g := w.ground(c.x + cos(a) * 8.6, c.z + sin(a) * 8.6, y + 0.8).x
		jump = maxf(jump, absf(g - y))
		y = g
	check(absf(y - 5.0 - 2.0 * SLIsland.PARK_LEVEL) < 0.05 and jump < 0.05, "Parkhaus: Wendel führt stufenlos auf das Dach")
	check(w.ground(-370, 98, 5.5).x < 5.2 and absf(w.ground(-370, 98, 9.4).x - 8.6) < 0.05, "Parkhaus: unter dem Deck bleibt man unten")
	var car := _car("kiesel", w, true, Vector3(-360, 5.0 + SLIsland.PARK_LEVEL * 2.0, 98))
	_run(car, 2.0)
	check(absf(car.pos.y - 12.2 - float(car.d["h"])) < 0.08, "Wagen steht auf dem Parkdeck")


func _test_tracks_driven() -> void:
	print("Strecken im Drift")
	for id in SLTracks.ORDER:
		var w := _world(id)
		var c := _car("kiesel", w)
		var bot := SLBot.new(c)
		bot.follow(w.main_path, 4)
		var s := SLScore.new()
		var last := 4
		var way := 0
		var drift := 0.0
		var bad := false
		var still := 0.0
		for i in 240 * 90:
			bot.drive()
			c.step()
			c.take_events()
			s.step(DT, rad_to_deg(c.beta), c.kmh(), 4, 0.0, false)
			s.take_events()
			drift += DT if s.drifting else 0.0
			bad = bad or not c.pos.is_finite() or c.pos.y < w.terrain_h(c.pos.x, c.pos.z) - 1.0
			var h := w.main_path.nearest(c.pos, last, 30)
			var d := wrapi(h - last, -w.main_path.size() / 2, w.main_path.size() / 2)
			way += d
			last = h
			# hängt der Bot fest, setzt er wie der Spieler zurück
			still = still + DT if c.speed < 1.0 else 0.0
			if still > 6.0:
				still = 0.0
				c.place(w.main_path.P[h], w.main_path.yaw(h))
			if way >= w.main_path.size():
				break
		check(way >= w.main_path.size() and not bad, "%s: ganze Runde gefahren" % id)
		if id == "kieselring":
			check(drift > 6.0, "Kieselring im Drift gefahren (%.0f s Drift)" % drift)


func _test_camera() -> void:
	print("Kamera")
	var c := _car("kiesel", null, true)
	c.vel = Vector3(0, 0, -20)
	c.speed = 20.0
	c.basis = Basis(Vector3.UP, 0.7)
	check(absf(SLCamera.target_yaw(c)) < 0.01, "im Drift blickt die Kamera in die Bewegungsrichtung, nicht entlang der Nase")
	c.curve_rate = 0.6
	check(SLCamera.target_yaw(c) > 0.15, "in der Kurve blickt sie voraus in die Kurve")
	c.vel = Vector3.ZERO
	c.speed = 0.0
	check(absf(SLCamera.target_yaw(c) - 0.7) < 0.01, "im Stand blickt sie nach vorn")
	var cam := SLCamera.new()
	root.add_child(cam)
	cam.snap(c)
	cam.look = Vector2(1, 0)
	for i in 60:
		cam.update(DT, c, Transform3D(c.basis, c.pos))
	var turned := absf(wrapf(cam.global_basis.get_euler().y - 0.7, -PI, PI))
	cam.look = Vector2.ZERO
	for i in 120:
		cam.update(DT, c, Transform3D(c.basis, c.pos))
	check(turned > 1.5 and absf(wrapf(cam.global_basis.get_euler().y - 0.7, -PI, PI)) < 0.05, "rechter Stick schwenkt frei, losgelassen kehrt der Blick zurück")
	cam.free()


# --- Aufgaben ---------------------------------------------------------------------------------------------

func _test_tasks() -> void:
	print("Aufgaben")
	var w := _world("insel")
	var save := SLSave.new()
	var t := SLTasks.new()
	t.setup(w, save)
	check((t.data["zonen"] as Array).size() == 30 and (t.data["tore"] as Array).size() == 12 and (t.data["serien"] as Array).size() == 10 and (t.data["steine"] as Array).size() == 50,
		"30 Driftzonen, 12 Torläufe, 10 Serienziele, 50 Schliddersteine")
	var ids := {}
	var bad: Array[String] = []
	for e: Dictionary in t.all() + t.data["steine"]:
		ids[e["id"]] = true
		if not w.is_free((e["p"] as Vector3), 0.8) or (e["p"] as Vector3).y < 0.3:
			bad.append(str(e["id"]))
	for e: Dictionary in t.data["tore"]:
		for g: Dictionary in e["gates"]:
			if not w.is_free(g["p"], 1.2):
				bad.append("%s Tor" % e["id"])
	check(ids.size() == 102, "Kennungen eindeutig")
	check(bad.is_empty(), "alle Orte frei und über Wasser %s" % str(bad))
	var gates := (t.data["tore"] as Array).all(func(e: Dictionary) -> bool: return (e["gates"] as Array).size() >= 6 and (e["gates"] as Array).size() <= 15)
	check(gates, "6 bis 15 Tore je Torlauf")
	# Zone: durchfahren mit angenommenem Drift
	var z: Dictionary = t.data["zonen"][0]
	var path: SLPath = z["path"]
	var c := _car("feldspat", w)
	var s := SLScore.new()
	var ev := []
	c.pos = path.P[z["i0"]]
	c.speed = 25.0
	var i := float(z["i0"])
	while i < path.size() - 1 and not _has(ev, "ziel"):
		i += 25.0 * DT / SLPath.STEP
		c.pos = path.P[int(i)] + Vector3(0, 0.4, 0)
		s.step(DT, 50.0, 90.0, 4, 0.0, false)
		t.step(DT, c, s, s.take_events())
		ev.append_array(t.take_events())
	check(_has(ev, "start") and _has(ev, "ziel") and save.medal("zone_01") == 3, "Driftzone: Start, Ziel, Gold bei sauberem Drift")
	# ohne Drift keine Medaille
	z = t.data["zonen"][3]
	path = z["path"]
	s = SLScore.new()
	ev = []
	t._cool = 0.0
	i = float(z["i0"])
	while i < path.size() - 1 and not _has(ev, "ziel"):
		i += 25.0 * DT / SLPath.STEP
		c.pos = path.P[int(i)] + Vector3(0, 0.4, 0)
		s.step(DT, 0.0, 90.0, 4, 0.0, false)
		t.step(DT, c, s, s.take_events())
		ev.append_array(t.take_events())
	check(_has(ev, "ziel") and save.medal(str(z["id"])) == 0, "ohne Drift keine Medaille")
	# Torlauf: alle Tore im Drift
	var g: Dictionary = t.data["tore"][0]
	s = SLScore.new()
	t.start(g, s)
	ev = []
	c.pos = g["p"]
	for q: Dictionary in g["gates"]:
		var f := Vector3(-sin(float(q["yaw"])), 0, -cos(float(q["yaw"])))
		for k: float in [-2.0, 2.0]:
			c.pos = (q["p"] as Vector3) + f * k + Vector3(0, 0.4, 0)
			t._prev = (q["p"] as Vector3) - f * 2.0 if k > 0.0 else c.pos
			s.step(DT, 40.0, 80.0, 4, 0.0, false)
			t.step(DT, c, s, s.take_events())
			ev.append_array(t.take_events())
	check(save.medal(str(g["id"])) == 3, "Torlauf: alle Tore im Drift geben Gold")
	# Serienziel ×6
	var goal: Dictionary = (t.data["serien"] as Array).filter(func(e: Dictionary) -> bool: return e["art"] == "mult")[0]
	s = SLScore.new()
	t.start(goal, s)
	c.pos = goal["p"]
	for k in 1800:
		s.step(DT, 40.0 if (k / 45) % 2 == 0 else -40.0, 80.0, 4, 0.0, false)
		t.step(DT, c, s, s.take_events())
		if t.current.is_empty():
			break
	check(save.medal(str(goal["id"])) == 3, "Serienziel: ×6 erreicht")
	# Abbruch, Stein, Garage
	t.start(t.data["zonen"][5], SLScore.new())
	t.take_events()
	t.cancel("Wand")
	check(_has(t.take_events(), "abbruch") and t.current.is_empty(), "Abbruch beendet den Versuch")
	c.pos = (t.data["steine"][7] as Dictionary)["p"]
	t.step(DT, c, SLScore.new(), [])
	check(save.steine.size() == 1 and _has(t.take_events(), "stein"), "Schlidderstein eingesammelt")
	c.pos = SLIsland.garage_pos(w, "flugplatz")
	t.step(DT, c, SLScore.new(), [])
	check(save.garagen.has("flugplatz") and t.garage_here == "flugplatz", "Garage entdeckt")
	# Startaufstellungen liegen auf freiem Boden
	var free := true
	for e: Dictionary in t.all():
		t.start(e, SLScore.new())
		var pose := t.start_pose()
		free = free and w.is_free(pose[0], 1.2)
		if not w.is_free(pose[0], 1.2):
			print("    belegt: ", e["id"], " ", pose[0])
	check(free, "neuer Versuch stellt den Wagen auf freien Boden")


# --- Spielstand -------------------------------------------------------------------------------------------

func _write(text: String) -> void:
	var f := FileAccess.open(SLSave.path(), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _test_save() -> void:
	print("Freischalten und Spielstand")
	var s := SLSave.load_progress()
	check(s.konto == 0.0 and s.car_unlocked("kiesel") and not s.car_unlocked("kei") and s.track_unlocked("mondpass") and not s.track_unlocked("hafenbecken"), "Beginn: drei Autos, zwei Strecken")
	check(not bool(s.einstellungen["automatik"]), "Schaltautomatik ist wählbar und zu Beginn aus")
	s.submit_series(120000.0, 9000.0, "kieselring", "kiesel")
	check(s.car_unlocked("kei") and s.news().size() == 1 and s.news().is_empty(), "100.000 Punkte: Kiesflitzer Kei, einmal gemeldet")
	s.submit_series(1400000.0, 9000.0, "insel", "kiesel")
	check(SLCars.ORDER.all(func(id: String) -> bool: return s.car_unlocked(id)) and s.track_unlocked("steinbruch"), "1.500.000 Punkte: alles frei")
	for i in 20:
		s.steine["stein_%02d" % i] = true
	for i in 10:
		s.submit_task("zone_%02d" % (i + 1), 3, 5000.0)
	check(s.paints_unlocked() == 3, "20 Steine und 10 Gold: drei Lackierungen")
	check(not s.submit_task("zone_01", 1, 100.0) and s.medal("zone_01") == 3, "schlechterer Versuch senkt die Medaille nicht")
	s.car_data("kiesel")["tune"]["lock"] = 4
	s.auto = "obsidian"
	check(s.save(), "gespeichert")
	var l := SLSave.load_progress()
	check(l.konto == 1520000.0 and l.auto == "obsidian" and int(l.car_data("kiesel")["tune"]["lock"]) == 4 and l.steine.size() == 20 and float(l.rekorde["auto:kiesel"]["serie"]) == 1400000.0, "alles wieder geladen")
	# neuere Version: Unbekanntes bleibt
	var d := l.to_dict()
	d["version"] = 7
	d["neues_feld"] = {"a": [1, 2]}
	d["medaillen"]["zone_99"] = {"stufe": 2, "punkte": 5.0, "zeit": 12.0}
	_write(JSON.stringify(d))
	l = SLSave.load_progress()
	l.save()
	var again: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SLSave.path()))
	check(int(again["version"]) == 7 and again.has("neues_feld") and again["medaillen"]["zone_99"].has("zeit"), "Unbekanntes aus neueren Versionen bleibt erhalten")
	_write("{kaputt")
	l = SLSave.load_progress()
	check(l.kaputt and l.konto == 0.0 and FileAccess.file_exists(SLSave.path() + ".kaputt"), "unlesbare Datei: Kopie behalten, neuer Beginn")
	_write(JSON.stringify({"version": 1, "konto": -5, "auto": 12, "medaillen": [1], "autos": {"kiesel": {"lack": 99, "tune": {"lock": "x", "arb": 50}}}, "einstellungen": {"kamera": "x", "automatik": 3}}))
	l = SLSave.load_progress()
	check(l.konto == 0.0 and l.auto == "kiesel" and int(l.car_data("kiesel")["lack"]) == 5 and int(l.car_data("kiesel")["tune"]["arb"]) == 5 and l.einstellungen["automatik"] == false, "unsinnige Werte werden begrenzt")
	_clean()


func _test_sounds() -> void:
	print("Klänge")
	var missing: Array[String] = []
	var re := RegEx.create_from_string("\"((?:sl|music_schlidderstein)_[a-z0-9_]+)\"")
	var names := {}
	for f in ["schlidderstein.gd", "sl_audio.gd", "sl_menu.gd", "sl_garage.gd", "sl_map.gd", "sl_tracks.gd"]:
		for m in re.search_all(FileAccess.get_file_as_string("res://games/schlidderstein/" + f)):
			names[m.get_string(1)] = true
	for a in ["sl_left", "sl_right", "sl_gas", "sl_brake", "sl_hand", "sl_clutch", "sl_up", "sl_down", "sl_look_left", "sl_look_right", "sl_look_up", "sl_look_down", "sl_cam", "sl_map", "sl_pause"]:
		names.erase(a)
	for id in SLCars.ORDER:
		for k in ["tief", "hoch"]:
			names["sl_motor_%s_%s" % [SLCars.get_car(id)["ton"], k]] = true
	for k in 3:
		names["sl_medaille_%d" % (k + 1)] = true
	for n: String in names:
		if not n.ends_with("_") and not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(names.size() >= 50 and missing.is_empty(), "%d Klänge und Musikstücke vorhanden %s" % [names.size(), str(missing)])


# --- Spielszene -------------------------------------------------------------------------------------------

func _tap(action: String) -> void:
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)
	await process_frame


func _wait(cond: Callable, frames := 3000) -> bool:
	for i in frames:
		if cond.call():
			return true
		await process_frame
	return false


func _test_scene() -> void:
	print("Spielszene")
	var sc: Node = load("res://games/schlidderstein/schlidderstein.tscn").instantiate()
	root.add_child(sc)
	var S: Dictionary = sc.State
	check(await _wait(func() -> bool: return sc.state == S["TITLE"]), "Titelbild erreicht")
	sc.auto_step = false
	for i in 300:
		sc.step()
	await process_frame
	check(sc.bot != null and sc.car.speed > 3.0, "Drift-Bot fährt im Titelbild")
	check(InputMap.action_get_events("sl_hand").any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_X), "Handbremse liegt auf X")
	# Untermenüs
	for e: Array in [[1, "TRACKS"], [2, "GARAGE"], [3, "RECORDS"], [4, "HELP"]]:
		sc._on_title(e[0])
		await process_frame
		await process_frame
		var ok: bool = sc.state == S[e[1]]
		await _tap("sh_back")
		check(ok and await _wait(func() -> bool: return sc.state == S["TITLE"]), "%s öffnen und mit B zurück" % e[1])
	# Garage: gesperrtes Auto lässt sich nicht wählen, freies schon
	sc._on_title(2)
	await process_frame
	await process_frame
	await _tap("sh_right")
	await _tap("sh_accept")
	check(sc.save.auto == "feldspat", "Garage: Feldspat S gewählt")
	await _tap("sh_down")
	await _tap("sh_accept")
	check(sc.save.auto == "feldspat" and sc.garage.car_id == "kei", "Garage: gesperrter Wagen bleibt gesperrt")
	await _tap("sh_tab_next")
	await _tap("sh_tab_next")
	await _tap("sh_right")
	check(int(sc.save.car_data("feldspat")["tune"]["lock"]) == 1, "Abstimmung: Lenkwinkel +1")
	await _tap("sl_hand")
	check(int(sc.save.car_data("feldspat")["tune"]["lock"]) == 0, "X stellt die Werkseinstellung her")
	await _tap("sh_back")
	# Strecke fahren: Tasten, Kupplung, Gang
	sc._hide_title()
	sc.start_track("kieselring")
	check(await _wait(func() -> bool: return sc.state == S["DRIVE"]), "Kieselring gestartet")
	await process_frame
	Input.action_press("sl_clutch")
	Input.action_press("sl_gas", 0.6)
	for i in 30:
		sc.step()
	await _tap("sl_up")
	for i in 30:
		sc.step()
	Input.action_release("sl_clutch")
	for i in 180:
		sc.step()
	check(sc.car.gear == 1 and sc.car.kmh() > 8.0, "von Hand angefahren (%d km/h)" % sc.car.kmh())
	Input.action_release("sl_gas")
	await _tap("sl_cam")
	check(sc.cam.mode == 1, "Y wechselt die Kamera")
	# Pause: Automatik
	await _tap("sl_pause")
	check(sc.state == S["PAUSE"], "Start öffnet die Pause")
	var row := -1
	for i in sc.pause_menu.entries.size():
		if sc.pause_menu.entry_id(i) == "schaltung":
			row = i
	for i in row:
		await _tap("sh_down")
	await _tap("sh_right")
	check(sc.car.automatic and sc.save.einstellungen["automatik"], "Schaltautomatik in der Pause eingeschaltet")
	await _tap("sh_back")
	check(sc.state == S["DRIVE"], "B setzt fort")
	# Drift gutschreiben
	sc.player_input = false
	var bot := SLBot.new(sc.car)
	bot.circle(Vector3(-178, 0, 4), 18.0, 1.0)
	for i in 20 * 90:
		bot.drive()
		sc.step()
		if i % 200 == 0:
			await process_frame
	check(sc.score.active and sc.score.open_points > 300.0, "Serie läuft beim Kreisdrift (%d Punkte)" % sc.score.open_points)
	for i in 90:
		bot.drive()
		sc.step()
		await process_frame
	sc._place(sc.world.spawn, sc.world.spawn_yaw)
	sc.car.in_gas = 0.0
	sc.car.in_brake = 0.0
	for i in 5 * 90:
		sc.step()
	check(not sc.score.active and sc.save.konto > 300.0 and sc.save.rekorde.has("strecke:kieselring"), "Serie gutgeschrieben, Rekord eingetragen")
	check(sc.fx.marks_used > 15, "Reifenspuren liegen auf der Bahn")
	# Zurücksetzen
	sc.car.place(sc.world.main_path.P[100] + Vector3(14, 3, 9), 1.0)
	sc.reset_car("Zurückgesetzt")
	var near: int = sc.world.main_path.nearest(sc.car.pos)
	check(sc.world.main_path.P[near].distance_to(sc.car.pos) < 1.5, "Zurücksetzen stellt auf die Fahrbahn")
	# Insel
	sc.start_island()
	check(await _wait(func() -> bool: return sc.state == S["DRIVE"] and sc.world_id == "insel"), "Schlidderinsel geladen")
	sc.player_input = true
	await process_frame
	await process_frame
	await _tap("sl_map")
	check(sc.state == S["MAP"], "Select öffnet die Karte")
	sc.map.cursor = SLMap._at(sc.tasks.data["zonen"][4])
	sc.map._find()
	await _tap("sh_accept")
	check(sc.map.marked == sc.tasks.data["zonen"][4], "Aufgabe auf der Karte markiert")
	await _tap("sh_back")
	await process_frame
	check(sc.state == S["DRIVE"] and not is_nan(sc.hud.compass), "Richtungspfeil zeigt zur markierten Aufgabe")
	# Aufgabe starten und neu versuchen
	sc._place(sc.tasks.data["zonen"][4]["p"], 0.0)
	sc.step()
	check(sc.tasks.kind == "zone", "Startmarker löst die Driftzone aus")
	Input.action_press("sl_cam")
	await _wait(func() -> bool: return sc._y_t < 0.0 and sc.tasks.time == 0.0 and sc.tasks.points == 0.0 and sc.car.pos.distance_to(sc.tasks.data["zonen"][4]["p"]) > 10.0, 400)
	Input.action_release("sl_cam")
	check(sc.car.pos.distance_to(sc.tasks.data["zonen"][4]["p"]) > 10.0 and sc.tasks.kind == "zone", "Y halten: neuer Versuch")
	# Wasser
	sc._place(Vector3(700, 0, 700), 0.0)
	sc.car.pos.y = -1.0
	for i in 120:
		sc.step()
	check(sc.car.pos.y > 1.0, "Bergung aus dem Meer")
	# Schnellreise
	sc.save.garagen["kieselberg"] = true
	sc._on_travel("kieselberg")
	check(sc.car.pos.distance_to(SLIsland.garage_pos(sc.world, "kieselberg")) < 2.0 and sc.save.letzte_garage == "kieselberg", "Schnellreise zur Garage")
	var most := 0.0
	var sum := 0.0
	sc.car.in_gas = 1.0
	sc.player_input = false
	for i in 900:
		var t0 := Time.get_ticks_usec()
		sc.step()
		var us := float(Time.get_ticks_usec() - t0)
		sum += us
		most = maxf(most, us)
	check(sum / 900.0 < 800.0, "ganzer Takt auf der Insel %d µs im Mittel (größter %d)" % [sum / 900.0, most])
	var file := SLSave.load_progress()
	check(file.konto > 300.0, "Fortschritt liegt auf der Platte")
	sc.save.save()
	sc.queue_free()
	await process_frame
	await process_frame
	check(root.msaa_3d == Viewport.MSAA_DISABLED, "Bildeinstellungen nach dem Verlassen zurückgesetzt")
	StonehubSound.stop_music(0.0)
