extends SceneTree
## Tests für Orbitwerk (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_orbitwerk.gd
## Daten, Zahlenformat, Energie und Produktion, Eingänge und Zustände, Bauen/Ausbauen/Abreißen, Raketen und
## Starts (Sonden, Fracht, Startautomatik, Orbitales Tanken), Asteroiden-Lager und Routen, Replikatoren,
## Dyson-Segmente, Missionen, Prestige und Technologien, Offline-Ertrag, Spielstände (versionsübergreifend),
## echte Spielszene mit Tastendrücken – und ein Bot (tests/ow_bot.gd), der das ganze Spiel durchspielt.

var failures := 0
var checks := 0
var BotScript: Script


func _initialize() -> void:
	await process_frame
	BotScript = load(ProjectSettings.globalize_path("res://") + "../tests/ow_bot.gd")
	OWSave.dir = "user://orbitwerk_test"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OWSave.dir))
	_clean_saves()
	OWDefs.ensure()
	_test_data()
	_test_format()
	_test_economy()
	_test_chains()
	_test_build()
	_test_launches()
	_test_routes()
	_test_replikator()
	_test_dyson()
	_test_missions()
	_test_prestige()
	_test_offline()
	_test_save()
	await _test_scene()
	_test_bot()
	_test_speed()
	_test_sounds()
	_clean_saves()
	print("%d Prüfungen, %d Fehler" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FEHLER ", what)


func near(a: float, b: float, rel := 1e-4) -> bool:
	return absf(a - b) <= maxf(absf(b) * rel, 1e-6)


func _clean_saves() -> void:
	for i in range(1, OWSave.SLOTS + 1):
		OWSave.delete_slot(i)
		for ext in [".kaputt", ".tmp"]:
			var p := ProjectSettings.globalize_path(OWSave.slot_path(i) + ext)
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)


## Ein Spiel, in dem alles erkundet und gebaut werden darf (für Logiktests)
func _open_game() -> OWGame:
	var g := OWGame.create()
	for bd in OWDefs.BODIES:
		g.opened[bd["key"]] = true
	g.stations = {"werft": true, "helios": true}
	g.probes = {"mond": true, "guertel": true, "sonne": true}
	g.mission = OWDefs.MISSIONS.size()
	return g


func _run(g: OWGame, sec: float, dt := 0.1) -> void:
	var t := 0.0
	while t < sec - 1e-9:
		g.econ(dt)
		t += dt


# --- Daten ---------------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	check(OWDefs.BODIES.size() == 8 and OWDefs.BUILDINGS.size() == 16, "8 Himmelskörper, 16 Gebäude")
	var ok := true
	var keys := {}
	for b in OWDefs.BUILDINGS:
		if keys.has(b["key"]):
			ok = false
		keys[b["key"]] = true
		for w in b["wo"]:
			if not OWDefs.BODY_BY_KEY.has(w) or int(OWDefs.BODY_BY_KEY[w]["slots"]) <= 0:
				ok = false
		for r in b["io"]:
			if r != "energie" and not (r in OWDefs.RES):
				ok = false
		for r in b["cost"]:
			if not (r in OWDefs.RES):
				ok = false
	check(ok, "Gebäude: eindeutig, nur auf Körpern mit Plätzen, bekannte Rohstoffe")
	ok = true
	for m in OWDefs.MISSIONS:
		match str(m["typ"]):
			"build", "level":
				ok = ok and OWDefs.B_BY_KEY.has(m["b"])
			"build_on":
				ok = ok and OWDefs.B_BY_KEY.has(m["b"]) and OWDefs.B_BY_KEY.has(m["also"]) and m["on"] in OWDefs.B_BY_KEY[m["b"]]["wo"]
			"launch":
				ok = ok and OWDefs.PROBE_BY_KEY.has(m["b"])
			"station":
				ok = ok and OWDefs.STATION_COST.has(m["b"])
			"stat":
				ok = ok and str(m["b"]) in ["fracht_metall", "all_metall", "all_treibstoff", "route_t", "segmente"]
			"dyson":
				ok = ok and float(m["n"]) > 0.0 and float(m["n"]) <= 1.0
			_:
				ok = false
		for p in m.get("reward", {}):
			ok = ok and (p == "erde" or p == "all")
		ok = ok and str(m.get("tipp", "")) != "" and str(m.get("text", "")) != ""
	check(ok and OWDefs.MISSIONS.size() == 22, "22 Missionen mit gültigen Zielen, Belohnungen und Tipps")
	ok = true
	for p in OWDefs.PROBES:
		for b in p["opens"]:
			ok = ok and OWDefs.BODY_BY_KEY.has(b)
	check(ok, "Sonden öffnen bekannte Körper")
	ok = true
	for t in OWDefs.TECHS:
		ok = ok and (t["price"] as Array).size() == int(t["max"])
	check(ok and OWDefs.TECHS.size() == 10, "10 Technologien, Preis je Stufe")
	check(OWGame.level_mult(1) == 1.0 and OWGame.level_mult(9) == 9.0 and OWGame.level_mult(10) == 20.0 and OWGame.level_mult(25) == 100.0,
		"Meilensteine: Stufe 10 × 2, Stufe 25 × 4")
	check(OWDefs.system_name(1) == "Sol" and OWDefs.system_name(16) == "Sol 2", "Namen der Sonnensysteme")


func _test_format() -> void:
	print("Zahlenformat")
	check(OWDefs.fmt(1234.0) == "1.234" and OWDefs.fmt(999999.0) == "999.999", "Tausenderpunkte")
	check(OWDefs.fmt(1.5e6) == "1,50 Mio." and OWDefs.fmt(25.3e9) == "25,3 Mrd." and OWDefs.fmt(999.999e6) == "999 Mio.", "Mio./Mrd. mit Komma, abgerundet")
	check(OWDefs.fmt(7.25, 1) == "7,2" and OWDefs.t(3.0) == "3 t" and OWDefs.t(12.6) == "12 t", "Kommazahlen und Tonnen")
	check(OWDefs.rate(2.5) == "+2,5/s" and OWDefs.rate(-0.5) == "−0,5/s" and OWDefs.rate(0.01) == "±0/s", "Raten mit Vorzeichen")
	check(OWDefs.power(850.0) == "850 MW" and OWDefs.power(12500.0) == "12,5 GW" and OWDefs.power(2.0e6) == "2 TW", "Energie in MW/GW/TW")
	check(OWDefs.pct(0.075) == "7,5 %" and OWDefs.pct(0.25) == "25 %" and OWDefs.pct(1.0) == "100 %", "Prozent")
	check(OWDefs.cost_text({"metall": 120.0, "treibstoff": 60.0}) == "120 t Metall · 60 t Treibstoff", "Kosten als Text")
	check(OWDefs.duration(3725.0) == "1 h 2 min" and OWDefs.duration(75.0) == "1 min 15 s", "Dauer")


# --- Wirtschaft ----------------------------------------------------------------------------

func _test_economy() -> void:
	print("Energie und Produktion")
	var g := OWGame.create()
	check(g.slots["erde"][0]["b"] == "kraftwerk" and g.slots["erde"][1]["b"] == "mine", "Start: Kraftwerk und Bergwerk auf der Erde")
	check(near(float(g.pools["erde"]["metall"]), 80.0) and g.mission == 0 and not g.usable("mond"), "Start: 80 t Metall, Mond unerforscht")
	var m0 := float(g.pools["erde"]["metall"])
	_run(g, 10.0)
	check(near(float(g.pools["erde"]["metall"]) - m0, 12.0, 0.01), "Bergwerk Stufe 1: 1,2 t/s (%.2f in 10 s)" % (float(g.pools["erde"]["metall"]) - m0))
	check(near(float(g.grid["erde"]["prod"]), 8.0) and near(float(g.grid["erde"]["need"]), 3.0) and g.grid["erde"]["s"] == 1.0, "Netz Erde 8 MW / 3 MW")
	check(near(float(g.rates["erde"]["metall"]), 1.2, 0.05), "Rate in der Anzeige 1,2/s")
	# Energiemangel: anteilig langsamer
	g.slots["erde"][2] = {"b": "mine", "lvl": 4, "p": 0.0}
	g._order_dirty = true
	_run(g, 1.0)
	var s := float(g.grid["erde"]["s"])
	check(near(s, 8.0 / 15.0, 0.01), "Bedarf 15 MW bei 8 MW: Deckung 53 %")
	check(str(g.status["erde"][1]["why"]).begins_with("Zu wenig Energie"), "Zustand: Zu wenig Energie")
	m0 = float(g.pools["erde"]["metall"])
	_run(g, 10.0)
	check(near(float(g.pools["erde"]["metall"]) - m0, 1.2 * 5.0 * s * 10.0, 0.01), "Produktion × Deckung")


func _test_chains() -> void:
	print("Eingänge, Wandler, Zustände")
	var g := _open_game()
	g.slots["mond"][0] = {"b": "solar", "lvl": 5, "p": 0.0}
	g.slots["mond"][1] = {"b": "schmelze", "lvl": 1, "p": 0.0}
	g._order_dirty = true
	_run(g, 1.0)
	check(str(g.status["mond"][1]["why"]) == "Wartet auf Regolith" and float(g.status["mond"][1]["f"]) == 0.0, "Schmelze ohne Regolith: wartet")
	g.slots["mond"][2] = {"b": "bagger", "lvl": 1, "p": 0.0}
	g._order_dirty = true
	_run(g, 1.0)
	var m0 := float(g.pools["all"]["metall"])
	var t0 := float(g.pools["all"]["treibstoff"])
	_run(g, 10.0)
	check(near(float(g.pools["all"]["metall"]) - m0, 10.0, 0.02) and near(float(g.pools["all"]["treibstoff"]) - t0, 6.0, 0.02),
		"Bagger 3 t/s → Schmelze: 1 t/s Metall, 0,6 t/s Treibstoff")
	check(float(g.pools["all"]["regolith"]) < 0.01 and str(g.status["mond"][1]["why"]) == "", "Regolith wird ganz verbraucht, Schmelze läuft")
	check(float(g.stats["all_metall"]) > 9.0 and float(g.stats["all_treibstoff"]) > 5.0, "Statistik zählt Metall und Treibstoff im All")
	# Ortsboni
	check(near(g.out_bonus("solar", "helios"), 5.0) and near(g.out_bonus("solar", "ceres"), 0.5) and near(g.out_bonus("eisbohrer", "ceres"), 3.0)
		and near(g.out_bonus("drohnen", "vesta"), 1.5) and near(g.out_bonus("erzraffinerie", "psyche"), 2.0), "Ortsboni (Helios, Gürtel, Ceres, Vesta, Psyche)")
	g.techs["bohrer"] = 2
	g.techs["solar"] = 1
	check(near(g.out_bonus("bagger", "mond"), 1.5) and near(g.out_bonus("solar", "mond"), 1.2) and near(g.out_bonus("schmelze", "mond"), 1.0),
		"Technologien: Bohrer + 50 %, Solar + 20 %, Wandler unverändert")


func _test_build() -> void:
	print("Bauen, Ausbauen, Abreißen")
	var g := OWGame.create()
	check(not g.can_build("mond", 0, "solar")["ok"] and g.can_build("mond", 0, "solar")["why"] == "Noch nicht erreichbar", "Mond vor der Sonde gesperrt")
	check(g.can_build("erde", 2, "raffinerie")["ok"], "Raffinerie baubar (40 t)")
	check(not g.can_build("erde", 0, "raffinerie")["ok"], "belegter Platz")
	check(not ("solar" in g.buildable("erde")) and not ("replikator" in g.buildable("werft")), "Solarfeld nicht auf der Erde, Replikator erst mit Werft")
	g.pools["erde"]["metall"] = 1000.0
	g.pools["erde"]["treibstoff"] = 1000.0
	check(g.build("erde", 2, "raketenwerft") and not ("raketenwerft" in g.buildable("erde")), "Raketenwerft nur einmal")
	var c1 := g.upgrade_cost("erde", 1)
	check(near(float(c1["metall"]), ceilf(30.0 * 1.26)), "Ausbaukosten Bergwerk Stufe 2: 30 × 1,26")
	var before := float(g.pools["erde"]["metall"])
	check(g.upgrade("erde", 1) and g.slots["erde"][1]["lvl"] == 2 and near(before - float(g.pools["erde"]["metall"]), float(c1["metall"])), "Ausbau bezahlt")
	var c3 := g.upgrade_cost("erde", 1)
	check(near(float(c3["metall"]), ceilf(30.0 * pow(1.26, 2))), "Kosten wachsen je Stufe")
	g.techs["werkzeug"] = 1
	check(near(float(g.build_cost("mine", 0)["metall"]), 27.0), "Werkzeugbau: −10 %")
	g.techs["werkzeug"] = 0
	var back := g.refund("erde", 1)
	check(near(float(back["metall"]), floorf(30.0 * (1.0 + 1.26) * 0.5)), "Abriss erstattet die Hälfte aller Stufen")
	before = float(g.pools["erde"]["metall"])
	check(g.demolish("erde", 1) and g.slots["erde"][1]["b"] == "" and near(float(g.pools["erde"]["metall"]) - before, float(back["metall"])), "Abreißen gibt den Platz frei")
	check(g.take_events().size() >= 3, "Ereignisse für Bauen, Ausbau, Abriss")
	# Stationen
	check(not g.can_build_station("werft")["ok"] and g.can_build_station("werft")["why"] == "Zu wenig im All-Lager", "Kernmodul ohne Lager: zu teuer")
	check(not g.can_build_station("helios")["ok"] and g.can_build_station("helios")["why"] == "Erst eine Sonde schicken", "Helios erst nach der Sonde")
	g.pools["all"]["metall"] = 20000.0
	g.pools["all"]["treibstoff"] = 6000.0
	check(g.build_station("werft") and g.usable("werft") and "replikator" in g.buildable("werft"), "Kernmodul der Werft: Plätze und Replikator frei")


func _test_launches() -> void:
	print("Raketen und Starts")
	var g := OWGame.create()
	g.pools["erde"]["metall"] = 2000.0
	g.pools["erde"]["treibstoff"] = 5000.0
	g.build("erde", 2, "raffinerie")
	g.build("erde", 3, "raketenwerft")
	g.slots["erde"][0]["lvl"] = 5   # genug Strom für Raffinerie und Werft
	check(g.can_launch("mond")["why"] == "Keine Startrampe", "ohne Rampe kein Start")
	g.build("erde", 4, "rampe")
	check(g.can_launch("mond")["why"] == "Keine Rakete bereit", "ohne Rakete kein Start")
	check(g.rocket_cap() == 3 and near(g.rocket_time(), 18.0), "Werft Stufe 1: 3 Raketen Lager, 18 s je Rakete")
	var m0 := float(g.pools["erde"]["metall"])
	_run(g, 18.2)
	check(g.rockets == 1, "nach 18 s eine Rakete")
	check(float(g.pools["erde"]["metall"]) < m0, "Rakete kostet Erd-Metall")
	var opts := g.launch_options()
	check(opts.size() == 1 and opts[0]["key"] == "mond", "Startliste am Anfang: nur die Mondsonde")
	var t0 := float(g.pools["erde"]["treibstoff"])
	check(g.launch("mond") and g.rockets == 0 and near(t0 - float(g.pools["erde"]["treibstoff"]), 150.0), "Mondsonde: Rakete + 150 t Treibstoff")
	check(g.probe_state("mond") == "unterwegs" and g.launch_cd > 0.0, "Sonde unterwegs, Rampe pausiert")
	_run(g, 9.2)
	check(g.probes.get("mond", false) and g.usable("mond"), "Sonde angekommen: Mond erkundet")
	var ev := g.take_events()
	check(ev.any(func(e): return e["t"] == "arrive" and e["typ"] == "sonde"), "Ereignis: Sonde angekommen")
	# Fracht
	_run(g, 20.0)
	var fc := g.fracht_cost()
	check(near(float(fc["metall"]), 60.0) and near(float(fc["erde_t"]), 180.0) and float(fc["all_t"]) == 0.0, "Fracht: 60 t Metall, 180 t Treibstoff von der Erde")
	var all0 := float(g.pools["all"]["metall"])
	check(g.launch("fracht"), "Frachtrakete gestartet")
	_run(g, 7.2)
	check(near(float(g.pools["all"]["metall"]) - all0, 60.0) and near(float(g.stats["fracht_metall"]), 60.0), "Fracht angekommen: 60 t im All-Lager")
	# Stufen der Rampe
	g.slots["erde"][4]["lvl"] = 3
	check(near(g.payload(), 120.0) and near(g.launch_pause(), 5.0 / 1.5), "Rampe Stufe 3: doppelte Nutzlast, kürzere Pause")
	g.slots["erde"][4]["lvl"] = 1
	# Orbitales Tanken
	g.tanken = true
	g.pools["all"]["treibstoff"] = 1000.0
	fc = g.fracht_cost()
	check(near(float(fc["erde_t"]), 72.0) and near(float(fc["all_t"]), 108.0), "Orbitales Tanken: 40 % Erde, 60 % aus dem All")
	g.pools["all"]["treibstoff"] = 10.0
	check(near(float(g.fracht_cost()["erde_t"]), 180.0), "ohne Treibstoff im All: alles von der Erde")
	g.techs["triebwerke"] = 2
	check(near(float(g.fracht_cost()["erde_t"]), 180.0 * 0.7), "Effiziente Triebwerke Stufe 2: −30 %")
	g.techs["triebwerke"] = 0
	g.tanken = false
	# Startautomatik: lässt eine Rakete für die offene Gürtelsonde übrig
	g.automatik_unlocked = true
	g.automatik = true
	g.rockets = 2
	g.launch_cd = 0.0
	g.pools["erde"]["treibstoff"] = 100000.0
	var starts := float(g.stats["starts"])
	_run(g, 0.2)
	check(float(g.stats["starts"]) == starts + 1.0 and g.rockets == 1, "Automatik startet Fracht")
	g.launch_cd = 0.0
	_run(g, 0.2)
	check(g.rockets >= 1 and float(g.stats["starts"]) == starts + 1.0, "Automatik lässt eine Rakete für die Gürtelsonde übrig")
	check(g.can_launch("guertel")["ok"] or g.launch_cd > 0.0, "Gürtelsonde möglich")
	g.launch_cd = 0.0
	check(g.launch("guertel"), "Gürtelsonde gestartet")
	_run(g, 22.2)
	check(g.usable("ceres") and g.usable("vesta") and g.usable("psyche"), "Gürtel erkundet: Ceres, Vesta, Psyche")
	check(g.can_launch("sonne")["why"] == "Braucht die Orbitalwerft", "Sonnensonde braucht die Werft")


func _test_routes() -> void:
	print("Asteroiden-Lager und Routen")
	var g := _open_game()
	g.slots["ceres"][0] = {"b": "solar", "lvl": 10, "p": 0.0}
	g.slots["vesta"][0] = {"b": "drohnen", "lvl": 1, "p": 0.0}
	g._order_dirty = true
	_run(g, 10.0)
	check(near(float(g.pools["vesta"]["regolith"]), 90.0, 0.02) and float(g.pools["all"]["regolith"]) == 0.0, "Drohnen auf Vesta füllen nur das Lager von Vesta (9 t/s)")
	g.slots["vesta"][1] = {"b": "dock", "lvl": 1, "p": 0.0}
	g._order_dirty = true
	_run(g, 1.0)
	check(str(g.status["vesta"][1]["why"]) == "Zu wenig Treibstoff für Frachter", "Dock ohne Treibstoff steht")
	g.pools["all"]["treibstoff"] = 100.0
	var before := float(g.pools["all"]["regolith"])
	_run(g, 10.0)
	var moved := float(g.pools["all"]["regolith"]) - before
	check(near(moved, 40.0, 0.03), "Dock Stufe 1: 4 t/s ins All-Lager (%.1f)" % moved)
	check(near(100.0 - float(g.pools["all"]["treibstoff"]), moved * OWDefs.DOCK_FUEL, 0.03), "Frachter verbrauchen 0,03 t Treibstoff je t")
	check(near(float(g.stats["route_t"]), moved + 1.0 * 4.0 * 0.0, 0.05), "Statistik zählt Routen-Tonnen")
	g.techs["frachter"] = 1
	check(near(g.dock_cap(1), 5.2), "Große Frachter: +30 %")


func _test_replikator() -> void:
	print("Replikatoren")
	var g := _open_game()
	g.slots["werft"][0] = {"b": "solar", "lvl": 30, "p": 0.0}
	g.slots["werft"][1] = {"b": "replikator", "lvl": 1, "p": 0.0}
	g._order_dirty = true
	g.pools["all"]["metall"] = 100000.0
	g.pools["all"]["regolith"] = 100000.0
	check(g.upgrade_cost("werft", 1).is_empty(), "Replikator wird nicht gekauft, er wächst")
	_run(g, 60.0)
	var l1 := int(g.slots["werft"][1]["lvl"])
	check(l1 >= 2 and l1 <= 4, "wächst langsam am Anfang (Stufe %d nach 60 s)" % l1)
	_run(g, 600.0, 0.5)
	var l2 := int(g.slots["werft"][1]["lvl"])
	check(l2 > 30, "und immer schneller (Stufe %d nach 11 min)" % l2)
	var r0 := float(g.pools["all"]["regolith"])
	var m0 := float(g.pools["all"]["metall"])
	_run(g, 1.0)
	check(float(g.pools["all"]["regolith"]) < r0, "verbraucht Regolith")
	g.pools["all"]["metall"] = 0.0
	g.pools["all"]["regolith"] = 0.0   # sonst macht er sich das Metall selbst
	g.slots["werft"][1]["p"] = 0.99
	_run(g, 2.0)
	check(str(g.status["werft"][1]["why"]).begins_with("Wächst, sobald"), "ohne Metall kein Wachstum")
	g.slots["werft"][1]["lvl"] = OWDefs.REP_MAX
	g.pools["all"]["metall"] = 1.0e6
	_run(g, 30.0)
	check(int(g.slots["werft"][1]["lvl"]) == OWDefs.REP_MAX, "höchstens Stufe 300")


func _test_dyson() -> void:
	print("Dyson-Sphäre")
	var g := _open_game()
	g.slots["helios"][0] = {"b": "solar", "lvl": 30, "p": 0.0}
	g.slots["helios"][1] = {"b": "segmentfabrik", "lvl": 1, "p": 0.0}
	g._order_dirty = true
	g.pools["all"]["metall"] = 1.0e6
	g.pools["all"]["treibstoff"] = 1.0e6
	_run(g, 100.0)
	check(near(g.seg_stock, 5.0, 0.02) and g.segments == 0, "Segmentfabrik Stufe 1: ein Segment je 20 s (800 t)")
	g.slots["helios"][2] = {"b": "katapult", "lvl": 1, "p": 0.0}
	g._order_dirty = true
	_run(g, 10.0)
	check(g.segments >= 1 and g.segments <= 2, "Katapult setzt Segmente (%d)" % g.segments)
	var e0 := float(g.grid["all"]["prod"])
	var s0 := g.segments
	g.segments += 10
	_run(g, 0.1)
	check(near(float(g.grid["all"]["prod"]) - e0, 10.0 * OWDefs.SEGMENT_POWER, 0.01), "jedes Segment liefert 40 MW")
	check(g.take_events().any(func(e): return e["t"] == "segment"), "Ereignis: Segment gesetzt")
	g.segments = OWDefs.DYSON_TOTAL - 1
	g.seg_stock = 5.0
	_run(g, 20.0)
	check(g.segments == OWDefs.DYSON_TOTAL and near(g.dyson_frac(), 1.0), "Sphäre vollständig: 2.000 Segmente")
	check(g.take_events().any(func(e): return e["t"] == "dyson_complete"), "Ereignis: Sphäre geschlossen")
	_run(g, 5.0)
	check(g.segments == OWDefs.DYSON_TOTAL and str(g.status["helios"][2]["why"]) == "Die Sphäre ist vollständig", "nicht mehr als 2.000")
	check(s0 > 0, "")


func _test_missions() -> void:
	print("Missionen")
	var g := OWGame.create()
	check(g.mission == 0 and near(g.mission_progress(0), 0.0), "Mission 1 offen")
	g.build("erde", 2, "raffinerie")
	check(g.mission == 1, "Raffinerie gebaut: Mission 1 erfüllt")
	check(near(float(g.pools["erde"]["metall"]), 80.0 - 40.0 + 40.0), "Belohnung 40 t Metall")
	check(g.take_events().any(func(e): return e["t"] == "mission" and e["i"] == 0), "Ereignis Mission")
	# Statistik-Mission mit Wertetext
	g.mission = 4
	g.stats["fracht_metall"] = 120.0
	check(near(g.mission_progress(4), 0.3) and g.mission_value_text(4) == "120 / 400", "Fortschritt 120 / 400")
	# Freischaltungen
	g.mission = 6
	g.stats["all_metall"] = 1000.0
	g._check_missions()
	check(g.automatik_unlocked and g.mission == 7, "Mission 7 schaltet die Startautomatik frei")
	g.stats["all_treibstoff"] = 2000.0
	g._check_missions()
	check(g.tanken and g.mission == 8, "Mission 8 schaltet Orbitales Tanken frei")
	g.mission = 18
	g.segments = 200
	g._check_missions()
	check(g.mission == 19, "10 %% der Sphäre: Mission 19 erfüllt")
	g.segments = OWDefs.DYSON_TOTAL
	g._check_missions()
	check(g.mission == OWDefs.MISSIONS.size() and near(g.mission_progress(g.mission), 1.0), "alle Missionen erfüllt")


func _test_prestige() -> void:
	print("Neues Sonnensystem und Technologien")
	var g := _open_game()
	g.segments = 150
	check(not g.can_prestige() and g.prestige_gain() == 0 and g.start_new_system() == 0, "unter 10 % kein neues System")
	g.segments = 500
	check(g.can_prestige() and g.prestige_gain() == 5, "25 %: 5 Sternkarten")
	g.segments = OWDefs.DYSON_TOTAL
	check(g.prestige_gain() == 30, "vollständig: 20 + 10 Sternkarten")
	g.techs["solar"] = 1
	var gain := g.start_new_system()
	check(gain == 30 and g.sternkarten == 30 and g.sternkarten_total == 30 and g.system_no == 2, "neues System 2 mit 30 Sternkarten")
	check(g.segments == 0 and not g.usable("mond") and g.slots["erde"][0]["b"] == "kraftwerk" and g.tech("solar") == 1 and g.mission == 0,
		"alles zurückgesetzt außer Technologien")
	check(g.buy_tech("kapital") and g.sternkarten == 28 and g.tech("kapital") == 1, "Startkapital gekauft (2 SK)")
	check(g.buy_tech("karten") and g.buy_tech("automatik") and g.automatik_unlocked, "Kartiertes System und Startautomatik gekauft")
	check(g.tech_price("karten") == -1 and not g.buy_tech("karten"), "einstufige Technologie nicht doppelt")
	g.segments = 400
	g.start_new_system()
	check(g.usable("mond") and g.probes.get("mond", false) and g.automatik_unlocked and near(float(g.pools["erde"]["metall"]), 580.0)
		and near(float(g.pools["erde"]["treibstoff"]), 500.0), "neues System mit Mond, Automatik und Startkapital")
	g.sternkarten = 0
	check(not g.buy_tech("bohrer"), "ohne Sternkarten kein Kauf")


func _test_offline() -> void:
	print("Offline-Ertrag")
	var g := OWGame.create()
	var m0 := float(g.pools["erde"]["metall"])
	var r := g.apply_offline(400.0)
	check(near(float(r["zeit"]), 100.0) and near(float(g.pools["erde"]["metall"]) - m0, 120.0, 0.02), "400 s weg: 25 % = 100 s Produktion")
	check(near(g.offline_total, 100.0) and near(g.time_total, 100.0), "Offline-Zeit gezählt")
	check(g.apply_offline(0.5)["zeit"] == 0.0, "keine Rechnung für Sekundenbruchteile")
	g.techs["offline"] = 2
	check(near(g.offline_rate(), 0.75), "Fernsteuerung Stufe 2: 75 %")
	var g2 := OWGame.create()
	var t0 := Time.get_ticks_msec()
	r = g2.apply_offline(30.0 * 86400.0)
	var ms := Time.get_ticks_msec() - t0
	check(near(float(r["zeit"]), OWDefs.OFFLINE_MAX * 0.25), "höchstens 7 Tage angerechnet")
	check(ms < 3000, "lange Abwesenheit in %d ms berechnet" % ms)


# --- Spielstände ---------------------------------------------------------------------------

func _test_save() -> void:
	print("Spielstände")
	_clean_saves()
	var g := _open_game()
	g.system_no = 3
	g.sternkarten = 7
	g.sternkarten_total = 40
	g.techs = {"bohrer": 2, "offline": 1}
	g.slots["mond"][2] = {"b": "bagger", "lvl": 17, "p": 0.0}
	g.slots["werft"][1] = {"b": "replikator", "lvl": 45, "p": 0.5}
	g.pools["ceres"]["eis"] = 123.5
	g.rockets = 2
	g.flights.append({"typ": "fracht", "ziel": "fracht", "t": 2.0, "dauer": 7.0, "menge": 60.0})
	g.automatik_unlocked = true
	g.automatik = true
	g.tanken = true
	g.segments = 321
	g.seg_stock = 4.5
	g.stats["route_t"] = 999.0
	g.time_run = 1234.5
	check(OWSave.save_game(1, g, {}, 1700000000) and OWSave.exists(1), "gespeichert")
	var r := OWSave.load_game(1)
	check(r["ok"] and r["unix"] == 1700000000, "geladen")
	var h: OWGame = r["game"]
	check(h.system_no == 3 and h.sternkarten == 7 and h.sternkarten_total == 40 and h.tech("bohrer") == 2 and h.tech("offline") == 1, "System, Sternkarten, Technologien")
	check(h.slots["mond"][2]["b"] == "bagger" and h.slots["mond"][2]["lvl"] == 17 and h.slots["werft"][1]["lvl"] == 45 and near(float(h.slots["werft"][1]["p"]), 0.5), "Gebäude und Stufen")
	check(near(float(h.pools["ceres"]["eis"]), 123.5) and h.rockets == 2 and h.flights.size() == 1 and h.automatik and h.tanken, "Lager, Raketen, Flüge, Automatik, Tanken")
	check(h.segments == 321 and near(h.seg_stock, 4.5) and near(float(h.stats["route_t"]), 999.0) and near(h.time_run, 1234.5), "Sphäre, Statistik, Zeit")
	check(h.usable("helios") and h.probes.get("sonne", false) and h.mission == OWDefs.MISSIONS.size(), "Erkundung, Stationen, Missionen")
	var lst := OWSave.list_slots()
	check(lst[0]["ok"] and int(lst[0]["system"]) == 3 and near(float(lst[0]["dyson"]), 321.0 / 2000.0) and not lst[1]["exists"], "Übersicht der Plätze")
	check(OWSave.newest_slot() == 1, "neuester Platz")
	# versionsübergreifend: Unbekanntes bleibt erhalten
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OWSave.slot_path(1)))
	raw["version"] = 7
	raw["zukunft"] = {"x": 1}
	raw["spiel"]["neues_feld"] = [1, 2, 3]
	raw["spiel"]["technologien"]["warpantrieb"] = 2
	raw["spiel"]["plaetze"]["mond"][4] = {"b": "teleporter", "stufe": 3}
	raw["spiel"]["plaetze"]["titan"] = [{"b": "x", "stufe": 1}]
	raw["spiel"]["erkundet"].append("titan")
	_write_raw(2, raw)
	r = OWSave.load_game(2)
	check(r["ok"] and r["game"].slots["mond"][4]["b"] == "", "Stand aus neuerer Version lesbar, unbekanntes Gebäude als leerer Platz")
	check(OWSave.save_game(2, r["game"], r["meta"]), "zurückgeschrieben")
	var back: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OWSave.slot_path(2)))
	check(int(back["version"]) == 7 and back.has("zukunft") and back["spiel"].has("neues_feld"), "neuere Version und unbekannte Felder bleiben")
	check(int(back["spiel"]["technologien"]["warpantrieb"]) == 2 and back["spiel"]["erkundet"].has("titan"), "unbekannte Technologie und Körper bleiben")
	check(back["spiel"]["plaetze"]["mond"][4]["b"] == "teleporter" and back["spiel"]["plaetze"].has("titan"), "unbekanntes Gebäude und Körper werden zurückgeschrieben")
	# falsche Werte
	raw = JSON.parse_string(FileAccess.get_file_as_string(OWSave.slot_path(1)))
	raw["spiel"]["raketen"] = "viele"
	raw["spiel"]["segmente"] = 99999
	raw["spiel"]["lager"]["all"]["metall"] = -50
	raw["spiel"]["plaetze"]["erde"][0] = {"b": "replikator", "stufe": 5}
	raw["spiel"]["plaetze"]["werft"][1]["stufe"] = 5000
	raw["spiel"]["technologien"]["bohrer"] = 99
	_write_raw(3, raw)
	r = OWSave.load_game(3)
	var k: OWGame = r["game"]
	check(r["ok"] and k.rockets == 0 and k.segments == OWDefs.DYSON_TOTAL and float(k.pools["all"]["metall"]) == 0.0, "falsche Werte abgefangen")
	check(k.slots["erde"][0]["b"] == "" and k.slots["werft"][1]["lvl"] == OWDefs.REP_MAX and k.tech("bohrer") == 5, "Gebäude am falschen Ort, Stufen und Technologien begrenzt")
	# unlesbar
	var f := FileAccess.open(OWSave.slot_path(3), FileAccess.WRITE)
	f.store_string("{kaputt")
	f.close()
	r = OWSave.load_game(3)
	check(not r["ok"] and r["kaputt"] and FileAccess.file_exists(OWSave.slot_path(3) + ".kaputt"), "unlesbarer Stand: .kaputt-Kopie")
	check(OWSave.list_slots()[2]["name"] == "Unlesbar", "als unlesbar angezeigt")
	OWSave.delete_slot(2)
	check(not OWSave.exists(2), "Platz gelöscht")
	_clean_saves()


func _write_raw(slot: int, d: Dictionary) -> void:
	var f := FileAccess.open(OWSave.slot_path(slot), FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


# --- Echte Spielszene ----------------------------------------------------------------------------

func _test_scene() -> void:
	print("Spielszene")
	_clean_saves()
	change_scene_to_file("res://games/orbitwerk/orbitwerk.tscn")
	for i in 5:
		await process_frame
	var sc = current_scene
	check(sc != null and sc.state == sc.State.TITLE, "Titelbild")
	check(sc.title_menu.items == ["Neues Spiel", "Steuerung", "Zurück zum Hauptmenü"], "ohne Spielstand: Neues Spiel, Steuerung, Hauptmenü")
	sc._open_slots("neu")
	sc._on_slot_chosen(0)
	await process_frame
	check(sc.state == sc.State.PLAY and sc.game != null and OWSave.exists(1), "neues Spiel in Slot 1 (gleich gespeichert)")
	check(sc.map.selected == "erde" and sc.map.view == "body", "Kamera auf der Erde")
	var interp_ok := true
	for n in [sc.map, sc.hud, sc.panel, sc.build_menu, sc.action_menu, sc.overview]:
		if n.is_physics_interpolated():
			interp_ok = false
	check(interp_ok, "Karte und Oberfläche ohne Physik-Interpolation (werden je Bild bewegt)")
	# genau ein Takt je Physiktakt
	await physics_frame
	var c0: float = sc.game.clock
	for i in 45:
		await physics_frame
	var ticks: float = (sc.game.clock - c0) * 90.0
	check(absf(ticks - 45.0) <= 1.01, "genau ein Takt je Physiktakt (%.1f bei 45)" % ticks)
	sc.auto_step = false
	for i in 3:
		await process_frame
	sc.input_block = 0.0
	# Steuerkreuz: Bauplatz wählen
	check(sc.map.slot == 0, "Bauplatz 1 gewählt")
	await _press_dir(JOY_BUTTON_DPAD_RIGHT)
	check(sc.map.slot != 0, "Steuerkreuz rechts: anderer Bauplatz (%d)" % sc.map.slot)
	sc.select_slot(2)
	# A auf freiem Platz: Bauliste; A baut
	sc.game.pools["erde"]["metall"] = 500.0
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.BUILD and sc.build_menu.active, "A auf freiem Platz: Bauliste")
	check(sc.build_keys.size() == 5 and sc.build_keys[0] == "kraftwerk", "Bauliste der Erde: 5 Gebäude")
	sc.build_menu.index = sc.build_keys.find("raffinerie")
	await _press(JOY_BUTTON_A)
	check(sc.game.slots["erde"][2]["b"] == "raffinerie" and sc.state == sc.State.PLAY, "Raffinerie gebaut, Liste geschlossen")
	check(sc.game.mission == 1, "Mission 1 erfüllt")
	sc.input_block = 0.0
	# A auf Gebäude: Gebäudemenü, gehaltenes A baut mehrfach aus
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.ACTIONS and sc.action_keys[0] == "ausbau", "A auf Gebäude: Gebäudemenü mit Ausbau")
	sc.game.pools["erde"]["metall"] = 100000.0
	var l0: int = sc.game.slots["erde"][2]["lvl"]
	_joy(JOY_BUTTON_A, true)
	for i in 70:
		await process_frame
		sc._submenu_input(1.0 / 60.0)
	_joy(JOY_BUTTON_A, false)
	await process_frame
	var l1: int = sc.game.slots["erde"][2]["lvl"]
	check(l1 >= l0 + 3, "A gehalten: mehrfach ausgebaut (Stufe %d → %d)" % [l0, l1])
	# X: Abreißen mit Rückfrage – A auf „Ja“ (Liste darunter ruht)
	await _press(JOY_BUTTON_X)
	check(sc.state == sc.State.CONFIRM and not sc.action_menu.active, "X: Rückfrage, Gebäudemenü ruht")
	sc.confirm_menu.index = 1
	await _press(JOY_BUTTON_A)
	check(sc.game.slots["erde"][2]["b"] == "" and sc.state == sc.State.PLAY, "A auf Ja: abgerissen, zurück zur Karte")
	# LB/RB wechselt den Körper, Y die Systemansicht
	for i in 3:
		await process_frame
	sc.input_block = 0.0
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	check(sc.map.selected == "mond" and sc.panel.body == "mond", "RB: Mond")
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.PLAY, "A auf unerforschtem Mond: nur Hinweis")
	await _press(JOY_BUTTON_LEFT_SHOULDER)
	check(sc.map.selected == "erde", "LB: zurück zur Erde")
	await _press(JOY_BUTTON_Y)
	check(sc.map.view == "system", "Y: Systemansicht")
	await _press(JOY_BUTTON_B)
	check(sc.map.view == "body", "B: zurück zur Nahansicht")
	# Startrampe: Startliste
	sc.game.pools["erde"]["metall"] = 5000.0
	sc.game.pools["erde"]["treibstoff"] = 5000.0
	sc.build("erde", 3, "raketenwerft")
	sc.build("erde", 4, "rampe")
	sc.game.rockets = 1
	sc.select_slot(4)
	sc.input_block = 0.0
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.ACTIONS and sc.action_keys.has("start:mond"), "Startrampe: Mondsonde in der Liste")
	sc.action_menu.index = sc.action_keys.find("start:mond")
	await _press(JOY_BUTTON_A)
	check(sc.game.probe_state("mond") == "unterwegs", "Mondsonde gestartet")
	await _press(JOY_BUTTON_B)
	check(sc.state == sc.State.PLAY, "B schließt das Gebäudemenü")
	sc.tick(10.0)
	check(sc.game.usable("mond"), "Sonde angekommen")
	# Kernmodul der Werft: Rückfrage
	sc.game.pools["all"]["metall"] = 20000.0
	sc.game.pools["all"]["treibstoff"] = 10000.0
	sc.select_body("werft", false)
	sc.input_block = 0.0
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.CONFIRM, "A auf der Werft: Rückfrage Kernmodul")
	sc.confirm_menu.index = 1
	await _press(JOY_BUTTON_A)
	check(sc.game.stations.get("werft", false), "Kernmodul gebaut")
	# Antippen
	sc.select_body("erde", false)
	for i in 3:
		await process_frame
	var sp: Vector2 = sc.map.slot_pos(5)
	var touch := InputEventScreenTouch.new()
	touch.position = sp
	touch.pressed = true
	sc._input(touch)
	check(sc.map.slot == 5, "Bauplatz angetippt")
	var emu := InputEventMouseButton.new()
	emu.device = InputEvent.DEVICE_ID_EMULATION
	emu.button_index = MOUSE_BUTTON_LEFT
	emu.pressed = true
	emu.position = sp
	sc._input(emu)
	check(sc.state == sc.State.PLAY, "nachgebildeter Mausklick zählt nicht doppelt")
	sc._input(touch)
	check(sc.state == sc.State.BUILD, "zweites Antippen: Bauliste")
	await _press(JOY_BUTTON_B)
	# Übersicht und Pause
	for i in 3:
		await process_frame
	sc.input_block = 0.0
	await _press(JOY_BUTTON_BACK)
	check(sc.state == sc.State.OVERVIEW and sc.overview.visible, "Select: Übersicht")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	check(sc.overview.tab == 1, "RB: Reiter Technologien")
	await _press(JOY_BUTTON_B)
	check(sc.state == sc.State.PLAY, "B schließt die Übersicht")
	for i in 3:
		await process_frame
	sc.input_block = 0.0
	await _press(JOY_BUTTON_START)
	check(sc.state == sc.State.PAUSE, "Start: Pause")
	await _press(JOY_BUTTON_START)
	check(sc.state == sc.State.PLAY, "Start: weiter")
	# Ereignisse → Einblendungen
	sc.game.mission = 4
	sc.game.stats["fracht_metall"] = 500.0
	sc.game._check_missions()
	sc._handle_events()
	check(sc.hud._toasts.size() >= 1, "Mission erfüllt: Einblendung")
	# Spielstand: Weiterspielen mit Offline-Ertrag
	check(sc._save(), "gespeichert")
	var e := OWSave.list_slots()[0]
	check(e["ok"] and int(e["mission"]) == sc.game.mission, "Stand im Slot")
	sc.game = null
	sc._show_title()
	check(sc.title_menu.items[0] == "Weiterspielen", "Titelbild: Weiterspielen")
	sc._load_slot(1)
	check(sc.state == sc.State.PLAY and sc.game.stations.get("werft", false), "Weiterspielen lädt den Stand")
	sc._to_main_menu()
	for i in 5:
		await process_frame
	check(current_scene != null and current_scene.scene_file_path == "res://main.tscn", "zurück ins Hauptmenü")
	_clean_saves()


func _joy(button: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.device = 0
	Input.parse_input_event(ev)


func _press(button: JoyButton) -> void:
	for i in 2:
		await process_frame
	_joy(button, true)
	await process_frame
	await process_frame
	_joy(button, false)
	await process_frame


func _press_dir(button: JoyButton) -> void:
	await _press(button)


# --- Bot ---------------------------------------------------------------------------------------

## Spielt das ganze Spiel (bis zur geschlossenen Sphäre) über die öffentliche Schnittstelle.
func _test_bot() -> void:
	print("Bot (ganzes Spiel)")
	var g := OWGame.create()
	g.econ_dt = 0.5
	var bot = BotScript.new(g)
	var t0 := Time.get_ticks_msec()
	bot.play(5.0 * 3600.0)
	for l in bot.log_lines:
		print("     ", l)
	var ms: Dictionary = bot.milestones
	check(g.segments >= OWDefs.DYSON_TOTAL, "Bot schließt die Sphäre (%s)" % OWDefs.duration(g.time_run))
	check(ms.has("Mission 4: Erster Start") and float(ms["Mission 4: Erster Start"]) < 600.0, "Mondsonde in den ersten 10 Minuten")
	check(ms.has("Mission 13: Werft im All") and float(ms["Mission 13: Werft im All"]) > 1800.0 and float(ms["Mission 13: Werft im All"]) < 5400.0, "Werft nach 30–90 Minuten")
	check(ms.has("Mission 17: Helios") and float(ms["Mission 17: Helios"]) < 2.5 * 3600.0, "Helios-Station vor 2,5 Stunden")
	check(g.time_run > 2.0 * 3600.0 and g.time_run < 3.75 * 3600.0, "Sphäre nach 2–3,75 Stunden Bot-Zeit (Mensch geschätzt 3–5 h)")
	print("     Rechenzeit Bot: %d ms" % (Time.get_ticks_msec() - t0))
	# Zweites System mit Technologien geht schneller
	var g2 := OWGame.create(2, {"bohrer": 2, "solar": 2, "karten": 1, "automatik": 1, "kapital": 1})
	g2.econ_dt = 0.5
	var bot2 = BotScript.new(g2)
	bot2.play(5.0 * 3600.0)
	check(g2.segments >= OWDefs.DYSON_TOTAL and g2.time_run < g.time_run * 0.9, "System 2 mit Technologien schneller (%s)" % OWDefs.duration(g2.time_run))


# --- Rechenzeit ----------------------------------------------------------------------------------

func _test_speed() -> void:
	print("Rechenzeit")
	var g := OWGame.create()
	g.econ_dt = 0.5
	var bot = BotScript.new(g)
	bot.play(2.4 * 3600.0, false)
	g.econ_dt = OWGame.ECON_DT
	var times: Array[float] = []
	for i in 900:
		var t0 := Time.get_ticks_usec()
		g.step(1.0 / 90.0)
		times.append(float(Time.get_ticks_usec() - t0))
	times.sort()
	var avg := 0.0
	for t in times:
		avg += t
	avg /= float(times.size())
	var p99 := times[int(times.size() * 0.99)]
	print("     Takt Ø %.0f µs, 99. Perzentil %.0f µs, höchstens %.0f µs (Spätspiel, %d Gebäude)" % [avg, p99, times[-1], g._order.size()])
	check(p99 < 2500.0, "99. Perzentil unter 2,5 ms")


# --- Klänge ------------------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var src := ""
	for f in DirAccess.get_files_at("res://games/orbitwerk"):
		if f.ends_with(".gd"):
			src += FileAccess.get_file_as_string("res://games/orbitwerk/" + f)
	var rx := RegEx.new()
	rx.compile("\"(ow_[a-z_]+|music_orbitwerk)\"")
	var names := {}
	for m in rx.search_all(src):
		names[m.get_string(1)] = true
	var missing := []
	for n in names:
		if InputMap.has_action(n):
			continue
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(names.size() >= 15 and missing.is_empty(), "alle Klänge vorhanden (%d, fehlen: %s)" % [names.size(), str(missing)])
