extends SceneTree
## Tests für Kehrwerk (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_kehrwerk.gd
## Daten, Viertel, Arbeit der Roboter, Akku, Verschleiß und Pannen, Lager, Markt, Aufträge, Projekte, Tageswechsel,
## Spielstände (versionsübergreifend, kaputte Dateien), echte Spielszene mit Tastendrücken, Klänge, Rechenzeit –
## und ein Bot (tests/kw_bot.gd), der bis zum Hafenfest spielt.

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	KWSave.dir = "user://kehrwerk_test"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(KWSave.dir))
	_clean()
	_test_data()
	_test_towns()
	_test_work()
	_test_battery_and_breakdown()
	_test_storage_and_market()
	_test_team()
	_test_contracts()
	_test_projects()
	_test_night()
	_test_save()
	await _test_scene()
	_test_sounds()
	_test_bot()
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
	for i in range(1, KWSave.SLOTS + 1):
		for ext: String in ["", ".tmp", ".kaputt"]:
			var p := ProjectSettings.globalize_path(KWSave.slot_path(i) + ext)
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)


func _run(g: KWGame, seconds: float, dt := 0.05) -> void:
	for i in int(seconds / dt):
		g.step(dt)


# --- Daten und Viertel ---------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	check(KWDefs.PROJECTS.size() == 20 and range(5).all(func(i: int) -> bool: return KWDefs.district_projects(i).size() == 4), "20 Projekte, vier je Viertel")
	check(KWDefs.DISTRICTS.all(func(d: Dictionary) -> bool: return absf(d["mix"].values().reduce(func(a: float, b: float) -> float: return a + b) - 1.0) < 0.001), "Schrottmischung je Viertel ergibt 100 %")
	for m in 5:
		check(KWDefs.MODEL_ORDER.any(func(k: String) -> bool: return float(KWDefs.MODELS[k]["kann"][KWDefs.MATS[m]]) >= 1.0), "Ein Modell ist gut in %s" % KWDefs.MATS[m])
	check(KWDefs.money(1234567.0) == "1.234.567 T" and KWDefs.money(-50.0) == "−50 T" and KWDefs.comma(2.35).contains(","), "Zahlen auf Deutsch")
	check(KWDefs.clock(6.0) == "06:00" and KWDefs.clock(13.76) == "13:40", "Uhrzeit in Zehnminuten")


func _test_towns() -> void:
	print("Viertel")
	for i in 5:
		var t := KWTown.create(i)
		var u := KWTown.create(i)
		var nm := str(KWDefs.DISTRICTS[i]["key"])
		check(t.mat == u.mat and t.solid == u.solid, "%s: jedes Mal gleich" % nm)
		check(absf(t.total - float(KWDefs.DISTRICTS[i]["menge"])) < float(KWDefs.DISTRICTS[i]["menge"]) * 0.08, "%s: Schrottmenge %d" % [nm, int(t.total)])
		var sum := 0.0
		var lost := 0
		for c in KWTown.N:
			sum += t.amount[c]
			if t.mat[c] != 0:
				var m := t.mat[c] - 1
				if not KWDefs.MODEL_ORDER.any(func(k: String) -> bool: return float(KWDefs.MODELS[k]["kann"][KWDefs.MATS[m]]) > 0.0 and t.reach[str(KWDefs.MODELS[k]["weg"])][c] != 0 and t.solid[c] == 0):
					lost += 1
		check(absf(sum - t.total) < 0.01, "%s: Summe der Felder stimmt" % nm)
		check(lost == 0, "%s: jeder Schrott ist für ein Modell erreichbar" % nm)
		var arts := t.objects.map(func(o: Dictionary) -> String: return str(o["art"]))
		check(KWDefs.district_projects(i).all(func(k: String) -> bool: return arts.has("projekt:" + k)) and arts.has("depot"), "%s: Werkhof und alle Projekte haben einen Platz" % nm)
		check(t.solid[t.idx(t.door)] == 0 and t.shore.size() > 5, "%s: Tor frei, Ufer vorhanden" % nm)


# --- Arbeit --------------------------------------------------------------------------------------

func _test_work() -> void:
	print("Arbeit")
	var g := KWGame.create(3)
	var before := g.towns[0].left
	_run(g, 60.0)
	var held := 0.0
	for r in g.robots:
		held += r.carried()
	var got := before - g.towns[0].left
	check(got > 20.0, "Zwei Murmeln räumen in 60 s %d Einheiten" % int(got))
	check(absf(got - held - g.stored()) < 0.1, "Nichts geht verloren: Feld = Ladung + Lager")
	check(g.goods[0] > 0.0 and float(g.book.get("praemie", 0.0)) > 0.0, "Sortierte Ware und Prämie für saubere Felder")
	var targets := {}
	for r in g.robots:
		if r.target >= 0:
			targets[r.target] = true
	check(targets.size() == g.robots.filter(func(r: KWRobot) -> bool: return r.target >= 0).size(), "Zwei Roboter steuern nie dasselbe Feld an")
	# Aufgabe und Fähigkeiten
	var r := g.robots[0]
	g.set_task(r, 1)
	r.job = KWRobot.Job.IDLE
	var f := g.find_target(r)
	check(f >= 0 and g.towns[0].mat[f] == 2, "Aufgabe „Nur Metall“ wählt Metall")
	g.set_task(r, 3)
	check(g.find_target(r) < 0, "Murmel sucht keinen Ölschlick")
	g.set_task(r, -1)
	# Fähnchen
	var far := -1
	for c in KWTown.N:
		if g.towns[0].mat[c] == 1 and g.towns[0].reach["land"][c] != 0 and g.towns[0].reserved[c] == 0:
			far = c
	check(g.towns[0].toggle_flag(Vector2i(far % KWTown.W, far / KWTown.W)) and g.find_target(r) == far, "Markiertes Feld kommt zuerst")
	check(not g.towns[0].toggle_flag(g.towns[0].door), "Saubere Felder lassen sich nicht markieren")
	# Wasser
	var h := KWGame.create(4)
	var st := h.make_robot("stelzer")
	h._place(st, 0)
	var wet := -1
	for c in KWTown.N:
		if h.towns[0].is_water(c) and h.towns[0].mat[c] != 0:
			wet = c
	h.towns[0].toggle_flag(Vector2i(wet % KWTown.W, wet / KWTown.W))
	check(h.find_target(st) == wet and h.find_target(h.robots[0]) != wet, "Ins Wasser gehen nur Stelzer (und Funkel)")


func _test_battery_and_breakdown() -> void:
	print("Akku, Verschleiß, Panne")
	var g := KWGame.create(6)
	var charged := false
	var low := 1.0
	for i in 2400:
		g.step(0.05)
		for r in g.robots:
			charged = charged or r.job == KWRobot.Job.CHARGE
			low = minf(low, r.battery)
	check(charged and low > 0.0, "Roboter laden rechtzeitig (tiefster Stand %d %%)" % int(low * 100))
	check(float(g.book.get("strom", 0.0)) < 0.0, "Strom kostet")
	check(g.robots.all(func(r: KWRobot) -> bool: return r.health < 1.0), "Arbeit verschleißt")
	var r := g.robots[0]
	r.health = 0.0001
	r.job = KWRobot.Job.IDLE
	_run(g, 5.0)
	check(r.job == KWRobot.Job.BROKEN and int(g.stats["pannen"]) == 1, "Ohne Wartung kommt die Panne")
	check(g.take_events().any(func(e: Dictionary) -> bool: return e["t"] == "panne"), "Panne wird gemeldet")
	var cash := g.money
	var cost := g.fix_price(r)
	check(g.repair(r) and absf(cash - g.money - cost) < 0.01 and r.health == 1.0 and r.job == KWRobot.Job.IDLE, "Reparatur im Feld kostet %d Taler" % cost)
	check(not g.repair(r), "Heile Roboter werden nicht repariert")
	g.yard["werkstatt"] = 1
	r.health = 0.2
	r.pos = Vector2(g.towns[0].door)
	r.job = KWRobot.Job.IDLE
	r.battery = 1.0
	g.hour = 9.0
	for m in 5:
		r.load_by[m] = 0.0
	g.step(0.05)
	check(r.job == KWRobot.Job.SERVICE, "Mit Werkstatt fährt er selbst zur Wartung")
	_run(g, 10.0)
	check(r.health > 0.9, "… und kommt heil zurück")


func _test_storage_and_market() -> void:
	print("Lager und Markt")
	var g := KWGame.create(7)
	g.goods[0] = g.storage_max()
	_run(g, 70.0)
	check(g.robots.any(func(r: KWRobot) -> bool: return r.job == KWRobot.Job.WAIT), "Bei vollem Lager warten die Roboter")
	check(g.stored() <= g.storage_max() + 0.01, "Das Lager läuft nicht über")
	var p := g.mat_price(0)
	var got := g.sell(0, 100.0)
	check(got > 0.0 and got <= 100.0 * p + 1.0 and g.mat_price(0) < p, "Verkauf bringt %d Taler und drückt den Preis" % int(got))
	_run(g, 3.0)
	check(not g.robots.any(func(r: KWRobot) -> bool: return r.job == KWRobot.Job.WAIT), "Danach wird wieder abgeladen")
	check(g.sell(3, 50.0) == 0.0, "Was nicht da ist, wird nicht verkauft")
	g.money = 1000.0
	var had := g.goods[2]
	check(g.buy(2, 10.0) and g.goods[2] == had + 10.0 and g.money < 1000.0, "Zukauf beim Großhändler")
	check(g.buy_price(2) > float(KWDefs.MAT_PRICE["elektro"]) * 1.6 * 1.12, "Zukaufen und Verkaufen lohnt nie")
	g.money = 0.0
	check(not g.buy(2, 10.0) and not g.buy_yard("lager"), "Ohne Taler kein Kauf")


func _test_team() -> void:
	print("Team")
	var g := KWGame.create(8)
	g.money = 99999.0
	check(g.hire(0, 0) and g.hire(0, 0) and g.robots.size() == 4, "Einstellen")
	check(not g.hire(0, 0), "Volle Halle: niemand passt mehr hinein")
	g.buy_yard("halle")
	check(g.max_robots() == 6 and g.hire(0, 0), "Nach dem Ausbau der Halle schon")
	var r := g.robots[0]
	var cap := r.capacity()
	check(g.buy_module(r, "last") and r.capacity() > cap, "Behälter erhöht die Traglast")
	g.buy_module(r, "last")
	g.buy_module(r, "last")
	check(not g.buy_module(r, "last"), "Höchstens drei Stufen je Modul")
	check(not g.assign(r, 1), "Gesperrte Viertel lassen sich nicht zuweisen")
	g.open_towns[1] = true
	r.load_by[0] = 5.0
	var raw := g.raw[0]
	check(g.assign(r, 1) and r.town == 1 and g.raw[0] == raw + 5.0, "Umzug: Ladung kommt in den Werkhof")
	r.xp = r.xp_need() - 0.5
	g._gain_xp(r, 5.0)
	check(r.level == 2, "Erfahrung hebt die Stufe")
	var n := g.robots.size()
	check(g.dismiss(r) and g.robots.size() == n - 1, "Verabschieden")
	while g.robots.size() > 1:
		g.dismiss(g.robots[0])
	check(not g.dismiss(g.robots[0]), "Der letzte Roboter bleibt")
	var fast := g.make_robot("murmel")
	fast.trait_key = "raser"
	var calm := g.make_robot("murmel")
	calm.trait_key = "gemuetlich"
	check(g.speed_of(fast) > g.speed_of(calm), "Eigenheiten wirken auf das Tempo")


func _test_contracts() -> void:
	print("Aufträge")
	var g := KWGame.create(9)
	check(g.offers.size() == 3, "Drei Angebote am Morgen")
	g.offers = [{"art": "liefern", "tage": 1, "stand": 0.0, "was": 1, "ziel": 20.0, "geld": 100, "rep": 2},
		{"art": "raeumen", "tage": 2, "stand": 0.0, "was": 0, "ziel": 2.0, "geld": 50, "rep": 1},
		{"art": "sammeln", "tage": 1, "stand": 0.0, "was": 0, "ziel": 9999.0, "geld": 50, "rep": 1}]
	check(g.accept_offer(0) and g.accept_offer(0) and g.accept_offer(0) and g.offers.is_empty(), "Drei Aufträge annehmen")
	check(not g.deliver(0), "Liefern ohne Ware geht nicht")
	g.goods[1] = 25.0
	var cash := g.money
	check(g.deliver(0) and g.goods[1] == 5.0 and g.money == cash + 100.0, "Liefern gibt Ware ab und bringt Lohn")
	_run(g, 60.0)
	check(int(g.stats["auftraege"]) == 2, "„Felder räumen“ zählt von selbst mit")
	while not g.night:
		g.step(0.1)
	check(g.contracts.is_empty() and g.take_events().any(func(e: Dictionary) -> bool: return e["t"] == "auftrag_weg"), "Verpasste Aufträge verfallen")


func _test_projects() -> void:
	print("Projekte und Viertel")
	var g := KWGame.create(10)
	g.money = 5000.0
	g.goods[0] = 100.0
	check(g.project_block("eisdiele").contains("Sauberkeit") and not g.build_project("eisdiele"), "Projekt braucht Sauberkeit")
	var t := g.towns[0]
	for c in KWTown.N:
		if t.mat[c] != 0:
			t.take(c, 999.0)
	check(t.clean() > 0.999, "Geräumt heißt 100 % sauber")
	check(g.build_project("eisdiele") and g.goods[0] == 70.0 and g.rent() == 45, "Eisdiele gebaut: Rohstoffe weg, Pacht da")
	check(not g.build_project("eisdiele"), "Nicht zweimal")
	check(not g.open_town(1), "Neues Viertel braucht Ansehen")
	g.rep = 50
	check(g.open_town(1) and g.open_towns[1] and not g.can_open(3), "Viertel öffnen der Reihe nach")
	for k: String in ["laternen", "kran", "labor", "wetterwarte", "schule", "pavillon", "teehaus"]:
		check(str(KWDefs.PROJECTS[k].get("bonus", "")) != "" and not g.has_bonus(str(KWDefs.PROJECTS[k]["bonus"])), "%s hat eine Sonderwirkung" % k)
	g.built["laternen"] = true
	check(g.work_end() == KWDefs.WORK_END + 1.0, "Laternen verlängern den Arbeitstag")
	for i in 400:
		t.grow(0.5)
	check(t.bloom[t.idx(t.door)] > 0.99, "Saubere Felder blühen auf")


func _test_night() -> void:
	print("Tageswechsel")
	var g := KWGame.create(12)
	while not g.night:
		g.step(0.1)
	check(g.history.size() == 1 and g.robots.all(func(r: KWRobot) -> bool: return r.battery == 1.0 and r.carried() == 0.0), "Feierabend: abgerechnet, geladen, abgeladen")
	check(g.robots.all(func(r: KWRobot) -> bool: return r.job == KWRobot.Job.OFF and r.pos.distance_to(Vector2(g.towns[0].door)) < 1.5), "Alle sind heimgekommen")
	var h := g.hour
	g.step(5.0)
	check(g.hour == h, "Die Zeit wartet auf den nächsten Tag")
	var left := g.towns[0].left
	for t in g.towns:
		t.left = minf(t.left, t.total * 0.5)
	left = g.towns[0].left
	g.weather = "sturm"
	g.next_day()
	check(g.day == 2 and g.hour == KWDefs.DAY_START and not g.night and g.book.is_empty(), "Neuer Tag beginnt um sechs")
	check(g.towns[0].left > left + 20.0, "Nach der Sturmflut liegt neuer Schrott am Ufer")
	check(g.towns[1].left <= g.towns[1].total * 0.5, "Gesperrte Viertel bleiben, wie sie sind")
	g.goods[0] = 100.0
	g.auto_sell[0] = true
	while not g.night:
		g.step(0.1)
	check(g.goods[0] <= g.keep + 60.0 and float(g.book.get("verkauf", 0.0)) > 0.0, "Selbstverkauf nach Feierabend")


# --- Spielstand ----------------------------------------------------------------------------------

func _test_save() -> void:
	print("Spielstand")
	var g := KWGame.create(13)
	g.money = 4321.0
	g.hire(0, 0)
	g.hire(0, 0)
	g.buy_yard("lager")
	g.open_towns[1] = true
	g.assign(g.robots[2], 1)
	g.robots[1].takt = 2
	g.robots[1].task = 0
	g.accept_offer(1)
	g.built["eisdiele"] = true
	g.finds[4] = 2
	_run(g, 90.0)
	g.robots[0].job = KWRobot.Job.BROKEN
	for c in KWTown.N:
		if g.towns[0].mat[c] != 0 and g.towns[0].flags.size() < 2:
			g.towns[0].toggle_flag(Vector2i(c % KWTown.W, c / KWTown.W))
	check(KWSave.save_game(1, g), "Speichern")
	var res := KWSave.load_game(1)
	check(res["ok"], "Laden")
	var l: KWGame = res["game"]
	check(is_equal_approx(l.money, g.money) and l.day == g.day and is_equal_approx(l.hour, g.hour) and l.rep == g.rep, "Taler, Tag, Uhr, Ansehen")
	check(l.robots.size() == 4 and l.robots[2].town == 1 and l.robots[1].takt == 2 and l.robots[1].task == 0 and l.robots[0].job == KWRobot.Job.BROKEN, "Team mit Viertel, Aufgabe, Tempo, Panne")
	check(l.robots.all(func(r: KWRobot) -> bool: return r.title == g.robots[l.robots.find(r)].title and r.trait_key == g.robots[l.robots.find(r)].trait_key), "Namen und Eigenheiten")
	check(l.towns[0].mat == g.towns[0].mat and absf(l.towns[0].left - g.towns[0].left) < 1.0 and l.towns[0].flags == g.towns[0].flags, "Schrott und Fähnchen")
	check(absf(l.stored() - g.stored()) < 0.1 and int(l.yard["lager"]) == 1 and l.built.has("eisdiele") and l.finds[4] == 2, "Lager, Werkhof, Projekte, Funde")
	check(l.contracts.size() == 1 and l.offers.size() == 2 and l.applicants.size() == g.applicants.size(), "Aufträge und Bewerber")
	_run(l, 40.0)
	check(l.towns[0].left < g.towns[0].left, "Nach dem Laden wird weitergearbeitet")
	# Neuere Version: Unbekanntes bleibt erhalten
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KWSave.slot_path(1)))
	d["version"] = 7
	d["neu_oben"] = "x"
	d["spiel"]["neu_innen"] = [1, 2]
	d["spiel"]["roboter"].append({"modell": "zukunft"})
	_write(1, JSON.stringify(d))
	res = KWSave.load_game(1)
	check(res["ok"] and res["game"].robots.size() == 4, "Stand aus einer neueren Version lädt")
	KWSave.save_game(1, res["game"], res["meta"])
	d = JSON.parse_string(FileAccess.get_file_as_string(KWSave.slot_path(1)))
	check(int(d["version"]) == 7 and d["neu_oben"] == "x" and d["spiel"].has("neu_innen"), "Unbekannte Felder werden zurückgeschrieben")
	# Unsinn und kaputte Dateien
	_write(2, JSON.stringify({"spiel": {"geld": "viel", "tag": -4, "roboter": 5, "viertel": [{"art": "abc", "menge": 3}], "ware": ["x"], "wetter": 9, "auftraege": [7]}}))
	res = KWSave.load_game(2)
	check(res["ok"] and res["game"].robots.size() == 1 and res["game"].day == 1, "Unsinnige Werte werden aufgefangen")
	_run(res["game"], 10.0)
	_write(3, "{ kaputt")
	check(not KWSave.load_game(3)["ok"] and FileAccess.file_exists(KWSave.slot_path(3) + ".kaputt"), "Kaputte Datei bleibt als .kaputt erhalten")
	check(KWSave.list_slots()[2]["name"] == "Unlesbar" and KWSave.newest_slot() == 1, "Übersicht der Plätze")
	_clean()


func _write(slot: int, s: String) -> void:
	var f := FileAccess.open(KWSave.slot_path(slot), FileAccess.WRITE)
	f.store_string(s)
	f.close()


# --- Echte Spielszene ------------------------------------------------------------------------------

func _press(action: String) -> void:
	for i in 3:
		await process_frame
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)
	await process_frame


func _test_scene() -> void:
	print("Spielszene")
	var packed: PackedScene = load("res://games/kehrwerk/kehrwerk.tscn")
	var s: Node = packed.instantiate()
	root.add_child(s)
	await process_frame
	var S: Dictionary = s.get_script().get_script_constant_map()["State"]
	check(s.state == S["TITLE"] and s.title_menu.items[0] == "Neues Spiel", "Titelbild, ohne Stand beginnt die Liste mit „Neues Spiel“")
	await _press("sh_accept")
	check(s.state == S["SLOTS"], "A öffnet die Plätze")
	await _press("sh_accept")
	check(s.state == S["PLAY"] and s.game != null and KWSave.exists(1), "Neues Spiel läuft und ist gespeichert")
	s._block = 0.0
	await physics_frame
	var h: float = s.game.hour
	var n0 := Engine.get_physics_frames()
	for i in 20:
		await physics_frame
	var ticks := Engine.get_physics_frames() - n0
	check(absf((s.game.hour - h) * KWDefs.HOUR * 90.0 - ticks) <= 1.5, "Genau ein Takt je Physiktakt")
	await _press("kw_x")
	check(s.tempo == 2, "X schaltet das Tempo")
	await _press("kw_stop")
	h = s.game.hour
	for i in 10:
		await physics_frame
	check(s.stopped and s.game.hour == h, "Select hält die Zeit an")
	await _press("kw_stop")
	await _press("kw_next")
	check(s.view.selected == s.game.robots[0].id, "Steuerkreuz wählt einen Roboter")
	await _press("kw_a")
	check(s.state == S["BOOK"] and s.book.robot == s.game.robots[0], "A öffnet sein Blatt")
	await _press("sh_down")
	await _press("sh_right")
	check(s.game.robots[0].task == 0, "Rechts ändert die Aufgabe")
	await _press("kw_b")
	check(s.state == S["BOOK"] and s.book.robot == null, "B führt zur Teamliste")
	for i in 8:
		await _press("sh_tab_next")
		s.book.queue_redraw()
	check(s.book.tab == 0, "RB blättert durch alle acht Seiten")
	h = s.game.hour
	await _press("sh_tab_next")
	s.game.money = 5000.0
	var team: int = s.game.robots.size()
	await _press("kw_a")
	check(s.game.robots.size() == team + 1, "A stellt den Bewerber ein")
	check(s.game.hour == h, "Im Betriebsbuch steht die Zeit")
	await _press("sh_tab_next")
	await _press("kw_a")
	check(int(s.game.yard["halle"]) == 1, "A baut den Werkhof aus")
	await _press("kw_book")
	check(s.state == S["PLAY"], "Y schließt das Buch")
	s._block = 0.0
	# Verabschieden braucht ein zweites A
	s.open_book(0, s.game.robots[0], "weg")
	team = s.game.robots.size()
	await _press("kw_a")
	check(s.game.robots.size() == team, "Verabschieden fragt nach")
	await _press("kw_a")
	check(s.game.robots.size() == team - 1, "Das zweite A verabschiedet")
	s.book.close()
	s._enter_play()
	s._block = 0.0
	# Karte: Fähnchen und Berührung
	s.view.selected = 0
	var t: KWTown = s.game.towns[0]
	var cell := -1
	for c in KWTown.N:
		if t.mat[c] != 0 and s.view.robot_at(KWView.to_screen(Vector2(c % KWTown.W, c / KWTown.W)), 60.0) == null:
			cell = c
	var at := Vector2(cell % KWTown.W, cell / KWTown.W)
	check(KWView.to_cell(KWView.to_screen(at)).distance_to(at) < 0.001, "Umrechnung Feld ↔ Bild")
	s.tap(KWView.to_screen(at))
	check(s.view.cursor_cell() == Vector2i(at), "Antippen setzt den Zeiger")
	s.tap(KWView.to_screen(at))
	check(t.flags.has(Vector2i(at)), "Noch einmal antippen markiert den Schrott")
	s.view.cursor = Vector2(t.depot)
	await _press("kw_a")
	check(s.state == S["BOOK"] and s.book.tab == 2, "A auf dem Werkhof öffnet seine Seite")
	await _press("kw_b")
	s._block = 0.0
	await _press("kw_pause")
	check(s.state == S["PAUSE"], "Start öffnet die Pause")
	await _press("sh_back")
	check(s.state == S["PLAY"], "B setzt fort")
	# Gezeichnet wird gebündelt und nur, was sich ändert
	var before: int = s.view._signature(cell % KWTown.W + cell / KWTown.W)
	check(s.view._signature(cell % KWTown.W + cell / KWTown.W) == before, "Unveränderte Reihe: gleiche Kennzahl")
	t.take(cell, 999.0)
	check(s.view._signature(cell % KWTown.W + cell / KWTown.W) != before, "Geräumtes Feld: Reihe wird neu gezeichnet")
	var batch := KWBatch.new()
	for m in KWDefs.MODEL_ORDER:
		KWArt.robot(batch, Vector2.ZERO, m, 1.0, 0.5, true, true, 0.1, false, 0.5)
	for m in 5:
		KWArt.trash(batch, Vector2.ZERO, m, 6.0, m, true)
	for o in t.objects:
		KWArt.building(batch, Vector2.ZERO, o, 1.0, true, 1.0)
	check(batch.idx.size() > 3000 and batch.pts.size() == batch.cols.size() and Array(batch.idx).max() < batch.pts.size(), "Alle Zeichnungen lassen sich bündeln")
	# Feierabend
	s.game.hour = s.game.day_end() - 0.002
	for i in 30:
		await physics_frame
	check(s.state == S["REPORT"] and s.game.night, "Nach Feierabend kommt die Abrechnung")
	s.report._t = 1.0
	await _press("kw_a")
	check(s.state == S["PLAY"] and s.game.day == 2, "A beginnt den nächsten Tag")
	check(not s.view.is_physics_interpolated() and not s.hud.is_physics_interpolated(), "Darstellung ist von der Physik-Interpolation ausgenommen")
	s._save()
	s._show_title()
	await process_frame
	check(s.title_menu.items[0] == "Weiterspielen", "Danach steht „Weiterspielen“ oben")
	# Überschreiben fragt nach, derselbe Druck darf nicht durchschlagen
	s.title_menu.index = 1
	await _press("sh_accept")
	s.slots_menu.index = 0
	await _press("sh_accept")
	check(s.state == S["CONFIRM"] and s.confirm_menu.index == 0, "Belegter Platz: Rückfrage, „Nein“ vorgewählt")
	await _press("sh_accept")
	check(s.state == S["SLOTS"] and KWSave.list_slots()[0]["tag"] == 2, "Nein lässt den Stand stehen")
	s.queue_free()
	await process_frame
	await process_frame


func _test_sounds() -> void:
	print("Klänge")
	var names := {}
	var re := RegEx.create_from_string("\"((?:kw|music_kehrwerk)[a-z_]*)\"")
	var skip := ["kw_a", "kw_b", "kw_x"]
	for f in DirAccess.get_files_at("res://games/kehrwerk"):
		if f.ends_with(".gd"):
			for m in re.search_all(FileAccess.get_file_as_string("res://games/kehrwerk/" + f)):
				if not InputMap.has_action(m.get_string(1)) and not skip.has(m.get_string(1)):
					names[m.get_string(1)] = true
	var missing := names.keys().filter(func(n: String) -> bool: return not ResourceLoader.exists("res://audio/%s.wav" % n))
	check(names.size() >= 24 and missing.is_empty(), "Alle %d Klänge vorhanden %s" % [names.size(), missing])


# --- Bot und Rechenzeit ------------------------------------------------------------------------------

func _test_bot() -> void:
	print("Bot bis zum Hafenfest")
	var script: Script = load(ProjectSettings.globalize_path("res://") + "../tests/kw_bot.gd")
	var bot: RefCounted = script.new()
	var g := KWGame.create(3)
	bot.g = g
	var second := 0
	while not g.finished and g.day < 90:
		bot.day(0.12)
		if second == 0 and g.open_towns[1]:
			second = g.day
	check(second > 1 and second < 15, "Zweites Viertel ab Tag %d" % second)
	check(g.finished and g.built.size() == 20, "Hafenfest an Tag %d" % g.day)
	check(g.day > 25, "… aber nicht zu schnell")
	# Rechenzeit mit vollem Betrieb bei vierfachem Tempo
	for t in g.towns:
		var fresh := KWTown.create(t.index)
		g.towns[t.index] = fresh
	g.money = 1e6
	while g.robots.size() < g.max_robots():
		var r := g.make_robot(KWDefs.MODEL_ORDER[g.robots.size() % 6])
		g._place(r, g.robots.size() % 5)
		g.robots.append(r)
	var times := PackedInt64Array()
	for i in 4000:
		if g.night:
			g.next_day()
		var t0 := Time.get_ticks_usec()
		g.step(4.0 / 90.0)
		times.append(Time.get_ticks_usec() - t0)
	times.sort()
	var sum := 0
	for v in times:
		sum += v
	print("  Takt mit %d Robotern: Ø %d µs, 99. Perzentil %d µs, höchstens %d µs" % [g.robots.size(), sum / times.size(), times[times.size() * 99 / 100], times[-1]])
	check(sum / times.size() < 1500 and times[times.size() * 99 / 100] < 5500, "Rechenzeit je Takt im Budget")
