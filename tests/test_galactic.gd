extends SceneTree
## Tests für Galactic Crystal (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_galactic.gd
## Teile und Bauregeln, Karte, Flug (Drehen + Nachgleiten, Boost, Kollision), Einsammeln,
## Drohnen (Abbau, Reichweite, Rückruf), Nachwachsen, Brunnen/Shop, Garage, Spielstand, Klänge.

const DT := 1.0 / 90.0

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	GCSave.path = "user://test_galactic.json"
	_remove_save()
	_test_parts()
	_test_design()
	_test_world()
	await _test_flight()
	await _test_drones()
	await _test_regrow()
	await _test_economy()
	await _test_garage()
	await _test_home_arrow()
	_test_save()
	_test_sounds()
	_remove_save()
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


func _remove_save() -> void:
	for f in [GCSave.path, GCSave.path + ".tmp", GCSave.path + ".kaputt"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _make_game() -> Node:
	_remove_save()  # jeder Testabschnitt startet mit frischem Spielstand
	var g: Node = load("res://games/galactic/galactic.tscn").instantiate()
	g._test_mode = true
	g.seed_override = 42
	root.add_child(g)
	await process_frame
	g.set_physics_process(false)  # Tests steuern selbst
	return g


func _free_game(g: Node) -> void:
	g.queue_free()
	await process_frame


func _run(g: Node, seconds: float, steer := Vector2.ZERO, boost := false) -> void:
	for i in int(seconds / DT):
		g.step(DT, steer, boost)


func _bay_node(s: GCShip) -> GCPartNode:
	for e in s._part_nodes:
		if str(e["part"]["id"]).begins_with("bay"):
			return e["node"]
	return null


func _design_with(extra: Array) -> GCDesign:
	var d := GCDesign.default_design()
	for e in extra:
		d.place(e[0], e[1], e[2], e[3])
	return d


# --- Teile und Bauregeln ----------------------------------------------------------------

func _test_parts() -> void:
	print("Teile")
	var ok := true
	for id in GCParts.CATALOG.keys():
		var d := GCParts.info(id)
		for r in 4:
			var s := GCParts.size(id, r)
			var expect := Vector2i(d["h"], d["w"]) if r % 2 == 1 else Vector2i(d["w"], d["h"])
			if s != expect or GCParts.cells(id, r).size() != d["w"] * d["h"]:
				ok = false
	check(ok, "Größe und Felder aller Teile in allen 4 Drehungen")
	var buyable := 0
	for id in GCParts.ORDER:
		if GCParts.info(id).get("buy", false):
			buyable += 1
	check(buyable == 13, "13 kaufbare Teile im Katalog (%d)" % buyable)
	check(not GCParts.info("core")["buy"] and not GCParts.info("cockpit")["buy"], "Kern und Cockpit nicht kaufbar")
	check(GCParts.size("wing_l", 0) == Vector2i(3, 1) and GCParts.size("thr", 0) == Vector2i(1, 2)
		and GCParts.size("thr_w", 0) == Vector2i(2, 1) and GCParts.size("thr_l", 0) == Vector2i(2, 2),
		"Flügel 1×3, Triebwerke 1×2 / 2×1 / 2×2")


func _test_design() -> void:
	print("Bauplan")
	var d := GCDesign.default_design()
	check(d.problems().is_empty(), "Startschiff (Kern, Cockpit, 2 Mini-Flügel) ist flugfähig")
	var st := d.stats()
	check(st["cruise"] == 170.0 and st["turn"] == 200.0 and st["cargo"] == 10 and st["drones"] == 0
		and is_equal_approx(st["boost_time"], 1.5), "Startwerte: Tempo 170, Wendigkeit 200, Laderaum 10, Boost 1,5 s")
	check(d.place("wing_m", 2, 0, 0), "mittleren Flügel an den Mini-Flügel anbauen")
	check(not d.place("block", 1, 0, 0), "belegtes Feld wird abgelehnt")
	check(not d.place("wing_m", 6, 0, 0), "über den Rasterrand wird abgelehnt")
	check(d.remove_at(Vector2i.ZERO).is_empty(), "Kern lässt sich nicht entfernen")

	var t := _design_with([["thr", 0, 1, 0]])
	var ts := t.stats()
	check(ts["thrusters_ok"] == 1 and ts["cruise"] == 182.0 and ts["boost_speed"] == 375.0,
		"Triebwerk nach hinten: Schub zählt (Tempo 182, Boost 375)")
	t.parts[-1]["rot"] = 2
	check(t.stats()["thrusters_ok"] == 0 and not t.warnings().is_empty(), "Triebwerk falsch herum: wirkungslos + Warnung")
	t.parts[-1]["rot"] = 0
	t.cockpit()["rot"] = 1
	check(t.forward() == Vector2i(1, 0), "Cockpit gedreht → vorne ist rechts")
	check(t.stats()["thrusters_ok"] == 0, "nach Cockpit-Drehung zeigt das Triebwerk nicht mehr nach hinten")
	t.parts[-1]["rot"] = 1
	check(t.stats()["thrusters_ok"] == 1, "gleich gedreht wie das Cockpit → wirksam")

	var loose := _design_with([["cargo", 4, 4, 0]])
	check(loose.disconnected_indices().size() == 1 and not loose.problems().is_empty(),
		"Teil ohne Verbindung wird erkannt")
	check(loose.stats()["cargo"] == 10, "unverbundener Cargo-Behälter zählt nicht")
	var nc := GCDesign.default_design()
	nc.remove_at(Vector2i(0, -1))
	check(nc.problems().has("Kein Cockpit eingebaut"), "ohne Cockpit nicht flugfähig")

	var r := _design_with([["wing_l", -4, 0, 0]])
	check(r.place("block", 0, 1, 0), "Block unter dem Kern")
	check(r.place("block", -4, 1, 0), "Block unter dem großen Flügel")
	check(r.rotate_at(Vector2i(-3, 0)) == false, "großer Flügel: Drehen ohne Platz wird abgelehnt")
	var round_trip := GCDesign.from_array(r.to_array())
	check(JSON.stringify(round_trip.to_array()) == JSON.stringify(r.to_array()), "Bauplan speichern/laden unverändert")
	r.remove_at(Vector2i(-4, 1))
	check(r.rotate_at(Vector2i(-3, 0)) and r.index_at(Vector2i(-4, 2)) == r.index_at(Vector2i(-4, 0))
		and r.index_at(Vector2i(-3, 0)) < 0, "großer Flügel: mit Platz wird gedreht (jetzt senkrecht)")
	check(GCDesign.from_array("Müll").problems().is_empty(), "kaputter Bauplan → Startschiff")


# --- Karte -------------------------------------------------------------------------

func _test_world() -> void:
	print("Karte")
	var w := GCWorld.new()
	root.add_child(w)
	w.setup(42, false)
	var ok_counts := true
	for ring in 3:
		for kind in ["tree", "rock"]:
			if w.count(kind, ring) < int(GCWorld.QUOTA[ring][kind] * 0.9):
				ok_counts = false
	check(ok_counts, "Vorkommen je Ring vorhanden (Bäume %d, Felsen %d)" % [w.count("tree"), w.count("rock")])
	var spawn_free := true
	var ring_ok := true
	for dep in w.deposits:
		if dep["pos"].distance_to(GCWorld.CENTER) < GCWorld.SPAWN_RADIUS + dep["radius"]:
			spawn_free = false
		if w.ring_of(dep["pos"]) != dep["ring"]:
			ring_ok = false
	for c in w.crystals:
		if c["pos"].distance_to(GCWorld.CENTER) < GCWorld.SPAWN_RADIUS:
			spawn_free = false
	check(spawn_free, "Spawnzone frei von Ressourcen")
	check(ring_ok, "Ring jedes Vorkommens stimmt")
	check(w.crystals.size() > 300, "lose Kristallgruppen liegen herum (%d Kristalle)" % w.crystals.size())
	var outer := 0.0
	var inner := 0.0
	for dep in w.deposits:
		if dep["kind"] == "rock" and dep["ring"] == 2:
			outer = maxf(outer, dep["crystals"])
		elif dep["kind"] == "rock" and dep["ring"] == 0:
			inner = maxf(inner, dep["crystals"])
	check(outer > inner * 1.8, "außen wertvollere Vorkommen (Felsen bis %d statt %d Kristalle)" % [outer, inner])
	var g: Dictionary = w.building("garage")
	check(w.collide_circle(g["rect"].get_center(), 15.0) != Vector2.ZERO, "Gebäude haben Kollision")
	check(w.collide_circle(Vector2(5, 3000), 15.0).x > 0.0, "Kartenrand hat Kollision")
	check(w.building_near(w.building("fountain")["interact"])["kind"] == "fountain", "Brunnen erkennbar")
	check(w.building_near(w.building("shop")["interact"])["kind"] == "shop", "Shop-Eingang erkennbar")
	w.queue_free()


# --- Flug ---------------------------------------------------------------------------

func _test_flight() -> void:
	print("Flug")
	var g := await _make_game()
	var s: GCShip = g.ship
	check(s.global_position == GCWorld.SPAWN_POINT and is_equal_approx(s.heading, -PI / 2), "Start in der Spawnzone, Blick nach oben")
	s.set_design(_design_with([["cargo", 4, 4, 0]]))
	check(s.cell_positions().size() == 4, "unverbundene Teile fliegen nicht mit (keine Kollision, kein Einsammeln)")
	s.set_design(GCDesign.default_design())
	var start: Vector2 = s.global_position
	_run(g, 1.0, Vector2(1, 0))
	check(absf(s.heading) < 0.05, "dreht sich zur Stick-Richtung (rechts)")
	check(s.global_position.x > start.x + 60.0, "fliegt nach vorne")
	var v_before := s.velocity.length()
	_run(g, 0.1)
	check(s.velocity.length() > v_before * 0.5, "gleitet nach dem Loslassen kurz nach")
	_run(g, 3.0)
	check(s.velocity.length() < 3.0, "kommt danach zum Stehen")

	s.place(GCWorld.SPAWN_POINT)
	_run(g, 0.5, Vector2(0, -1), true)
	check(s.boosting and s.velocity.length() > s.st["cruise"] + 30.0, "Boost: schneller als Reisetempo")
	check(absf(s.boost_fuel - 1.0) < 0.05, "Boost verbraucht Vorrat (%.2f s übrig)" % s.boost_fuel)
	_run(g, 1.2, Vector2(0, -1), true)
	check(s.boost_fuel == 0.0 and not s.boosting, "Boost endet, wenn der Vorrat leer ist")
	_run(g, 5.0)
	check(is_equal_approx(s.boost_fuel, s.st["boost_time"]), "Boost lädt sich wieder auf")

	var gar: Dictionary = g.world.building("garage")
	var rect: Rect2 = gar["rect"]
	s.place(Vector2(rect.end.x + 70, rect.get_center().y))
	var inside := false
	for i in int(2.5 / DT):
		g.step(DT, Vector2(-1, 0), true)
		for p in s.cell_positions():
			if rect.grow(-3).has_point(p):
				inside = true
	check(not inside, "kein Durchfliegen der Garage (Kollision)")
	check(s.global_position.x > rect.end.x, "Schiff bleibt vor der Garage")

	# Einsammeln
	var spot := GCWorld.CENTER + Vector2(1500, 300)
	g.world.clear_area(spot, 400.0)
	s.place(spot)
	for i in 5:
		g.world.add_crystal_at(spot + Vector2(i * 4 - 8, 0))
	g.step(DT, Vector2.ZERO, false)
	check(s.cargo == 5, "Drüberfliegen sammelt Kristalle ein (%d)" % s.cargo)
	for i in 20:
		g.world.add_crystal_at(spot + Vector2(0, 6))
	g.step(DT, Vector2.ZERO, false)
	check(s.cargo == 10 and g.world.crystals_near(spot, 30.0) == 15, "Laderaum voll: Rest bleibt liegen")
	check(g.hud.toast_text().begins_with("Laderaum voll"), "Hinweis „Laderaum voll“")
	await _free_game(g)


# --- Drohnen ------------------------------------------------------------------------

func _test_drones() -> void:
	print("Drohnen")
	var g := await _make_game()
	var s: GCShip = g.ship
	var spot := GCWorld.CENTER + Vector2(1500, -200)
	g.world.clear_area(spot, 900.0)
	s.place(spot)
	check(g.send_drones() == 0 and g.hud.toast_text().contains("Drone Bay"), "ohne Drone Bay kein Abbau (Hinweis)")

	g.apply_design(_design_with([["bay", 0, 1, 0], ["cargo", 1, 1, 0]]), {})
	s.place(spot)
	check(g.drones.size() == 1 and g.free_drones() == 1, "Drone Bay bringt eine Drohne")
	check(g.send_drones() == 0, "kein Vorkommen in Reichweite → nichts passiert")
	var tree: Dictionary = g.world.spawn_deposit_at("tree", spot + Vector2(200, 0))
	g.step(DT, Vector2.ZERO, false)
	check(g.marker.target == tree, "Vorkommen in Reichweite wird markiert")
	check(g.send_drones() == 1 and g.drones[0].state == GCDrone.State.OUT, "X schickt die Drohne los")
	g.step(DT, Vector2.ZERO, false)
	check(_bay_node(s).bay_empty == 1, "Drone Bay zeigt leeren Platz, solange die Drohne unterwegs ist")
	var t := 0.0
	while tree["alive"] and t < 15.0:
		g.step(DT, Vector2.ZERO, false)
		t += DT
	check(not tree["alive"], "Drohne zerstört den Baum (%.1f s)" % t)
	var dropped: int = g.world.crystals_near(tree["pos"], 80.0)
	check(dropped == tree["crystals"], "Kristalle fallen heraus (%d)" % dropped)
	_run(g, 2.0)
	check(g.drones[0].state == GCDrone.State.DOCKED, "Drohne kehrt in die Drone Bay zurück")
	check(_bay_node(s).bay_empty == 0, "angedockte Drohne wird wieder in der Bay gezeigt")
	s.place(tree["pos"])
	g.step(DT, Vector2.ZERO, false)
	for i in 30:
		s.position = tree["pos"] + Vector2.from_angle(i * 0.6) * (i * 2.0)
		g.step(DT, Vector2.ZERO, false)
	check(s.cargo == dropped, "herausgefallene Kristalle eingesammelt (%d)" % s.cargo)

	# Reichweite: Schiff fliegt weg → Drohne bricht ab, Fortschritt bleibt
	s.place(spot)
	var rock: Dictionary = g.world.spawn_deposit_at("rock", spot + Vector2(0, 220))
	g.send_drones()
	_run(g, 2.5)
	var hp: float = rock["hp"]
	check(hp < rock["max_hp"], "Felsen wird abgebaut")
	s.place(spot + Vector2(0, -700))
	g.step(DT, Vector2.ZERO, false)
	check(g.drones[0].state == GCDrone.State.RETURN, "zu weit weg → Drohne kehrt zurück")
	_run(g, 4.0)
	check(rock["alive"] and is_equal_approx(rock["hp"], hp), "Abbau-Fortschritt bleibt erhalten")
	check(g.drones[0].state == GCDrone.State.DOCKED, "Drohne wieder in der Bay")

	s.place(spot)
	g.send_drones()
	_run(g, 0.3)
	g.recall()
	check(g.drones[0].state == GCDrone.State.RETURN, "B ruft die Drohnen zurück")
	check(GCDrone.efficiency("neutral", "neutral")["speed"] == 1.0, "Elemente vorbereitet (neutral = 1,0)")
	await _free_game(g)


func _test_regrow() -> void:
	print("Nachwachsen")
	var w := GCWorld.new()
	root.add_child(w)
	w.setup(7, false)
	var before := w.count("rock", 1)
	var dep: Dictionary = {}
	for d in w.deposits:
		if d["kind"] == "rock" and d["ring"] == 1:
			dep = d
			break
	var view := Rect2(dep["pos"] - Vector2(640, 400), Vector2(1280, 800))
	w.damage(dep, 99999.0)
	check(w.count("rock", 1) == before - 1 and w.regrow.size() == 1, "zerstörter Felsen wird zum Nachwachsen vorgemerkt")
	w.update(30.0, view)
	check(w.count("rock", 1) == before - 1, "nach 30 s noch nicht nachgewachsen")
	w.update(70.0, view)
	check(w.count("rock", 1) == before, "nach spätestens 90 s nachgewachsen (im selben Ring)")
	var newest: Dictionary = w.deposits[-1]
	check(not view.grow(200).has_point(newest["pos"]), "nicht im sichtbaren Bereich nachgewachsen")
	w.queue_free()
	await process_frame


# --- Brunnen, Shop ------------------------------------------------------------------

func _test_economy() -> void:
	print("Brunnen und Shop")
	var g := await _make_game()
	var s: GCShip = g.ship
	s.place(g.world.building("fountain")["interact"] + Vector2(0, 120))
	check(g.sell() == 0, "nichts geladen → nichts verkauft")
	s.cargo = 7
	g.interact()
	check(g.data["credits"] == 70 and s.cargo == 0, "X am Brunnen verkauft (7 Kristalle = 70 Credits)")
	check(GCSave.load_game()["credits"] == 70, "Verkauf wird gespeichert")
	check(not g.buy("cargo"), "zu wenig Credits → kein Kauf")
	check(not g.buy("core") and not g.buy("cockpit"), "Kern/Cockpit nicht kaufbar")
	g.data["credits"] = 1000
	check(g.buy("cargo") and g.data["credits"] == 910 and g.data["lager"]["cargo"] == 1, "Kauf landet im Lager")
	s.place(g.world.building("shop")["interact"])
	g.interact()
	check(g.state == g.State.SHOP and g.shop.visible, "X am Shop öffnet den Katalog")
	g.shop.closed.emit()
	check(g.state == g.State.FLY and not g.shop.visible, "B schließt den Shop")
	await _free_game(g)


# --- Garage -------------------------------------------------------------------------

func _test_garage() -> void:
	print("Garage")
	var g := await _make_game()
	g.data["lager"] = {"cargo": 1, "thr": 1, "block": 1}
	g.ship.place(g.world.building("garage")["interact"])
	g.interact()
	var ga: GCGarage = g.garage
	check(g.state == g.State.GARAGE and ga.active, "X an der Garage öffnet den Umbau")

	# Vorschau: was ändert das Teil am Cursor beim Einbauen?
	ga.cursor = Vector2i(0, 1)
	ga.sel = ga.lager_ids().find("cargo")
	ga._refresh()
	check(ga.preview_delta == {"cargo": 25.0} and ga._stat_deltas["cargo"].text == "+25"
		and ga._stat_deltas["turn"].text == "", "Vorschau: Cargo-Behälter zeigt +25 beim Laderaum")
	ga.cursor = Vector2i(5, 5)
	ga._refresh()
	check(ga.preview_delta.is_empty() and ga._preview.text.contains("Verbindung"), "Vorschau: ohne Verbindung keine Wirkung")
	ga.cursor = Vector2i(0, 1)
	ga.sel = ga.lager_ids().find("thr")
	ga.place_rot = 0
	ga._refresh()
	check(ga.preview_delta == {"cruise": 12.0, "boost_speed": 55.0, "thrusters_ok": 1.0}
		and ga._stat_deltas["boost_speed"].text == "+55", "Vorschau: Triebwerk nach hinten +12 Tempo, +55 Boost-Tempo")
	ga.place_rot = 2
	ga._refresh()
	check(ga.preview_delta.is_empty() and ga._preview.text.contains("nicht nach hinten"), "Vorschau: falsch gedrehtes Triebwerk ohne Schub")
	ga.place_rot = 0
	ga.cursor = Vector2i(1, -1)
	ga._refresh()
	check(ga._preview.text.contains("passt hier nicht"), "Vorschau: Teil passt nicht")
	ga.sel = ga.lager_ids().find("block")
	ga.cursor = Vector2i(0, 1)
	ga._refresh()
	check(ga.preview_delta.is_empty() and ga._preview.text.contains("ändert keine Werte"), "Vorschau: Block ändert keine Werte")
	ga.cursor = Vector2i(0, -1)
	ga._refresh()
	check(ga._preview.text == "" and ga.preview_delta.is_empty(), "Cursor auf einem Teil: keine Vorschau")

	ga.cursor = Vector2i(0, 1)
	ga.sel = ga.lager_ids().find("cargo")
	ga.accept_action()
	check(ga.design.index_at(Vector2i(0, 1)) >= 0 and not ga.lager.has("cargo"), "Cargo aus dem Lager eingebaut")
	ga.cursor = Vector2i(0, 2)
	ga.sel = ga.lager_ids().find("thr")
	ga.accept_action()
	check(ga.design.stats()["thrusters_ok"] == 1, "Triebwerk nach hinten eingebaut")
	ga.cursor = Vector2i(0, -1)
	ga.accept_action()
	check(not ga.held.is_empty() and ga.held["id"] == "cockpit", "Cockpit aufgenommen")
	ga.back_action()
	check(ga.held.is_empty() and int(ga.lager.get("cockpit", 0)) == 1, "B legt das gehaltene Teil ins Lager")
	check(not ga.try_leave() and ga.active, "ohne Cockpit kein Verlassen")
	ga.sel = ga.lager_ids().find("cockpit")
	ga.place_rot = 0
	ga.accept_action()
	check(ga.design.count("cockpit") == 1, "Cockpit wieder eingebaut")
	ga.cursor = Vector2i(5, 5)
	ga.sel = ga.lager_ids().find("block")
	ga.accept_action()
	check(ga.design.disconnected_indices().size() == 1, "unverbundener Block erkannt")
	check(not ga.try_leave() and ga._dialog.active, "Rückfrage vor dem Verlassen")
	ga._on_dialog(0)
	check(g.state == g.State.FLY and not ga.active, "nach Bestätigung zurück im Flug")
	check(g.ship.st["cargo"] == 35 and g.ship.st["thrusters_ok"] == 1, "neues Schiff: Laderaum 35, Triebwerk wirksam")
	check(int(g.data["lager"].get("block", 0)) == 1, "Block liegt wieder im Lager")
	check(GCDesign.from_array(GCSave.load_game()["ship"]).stats()["cargo"] == 35, "Umbau gespeichert")

	g.ship.cargo = 30
	g.interact()
	ga.cursor = Vector2i(0, 1)
	ga.store_action()
	check(not ga.try_leave() and ga.active, "Laderaum kleiner als Ladung → Verlassen verweigert")
	ga.sel = ga.lager_ids().find("cargo")
	ga.place_rot = 0
	ga.accept_action()
	check(ga.try_leave(), "Cargo wieder eingebaut → Verlassen möglich")
	await _free_game(g)


# --- Pfeil zur Spawnzone --------------------------------------------------------------

func _test_home_arrow() -> void:
	print("Pfeil zur Spawnzone")
	var g := await _make_game()
	var s: GCShip = g.ship
	g.step(DT, Vector2.ZERO, false)
	check(not g.hud.home_arrow_visible(), "in der Spawnzone kein Pfeil")
	var far := GCWorld.CENTER + Vector2(2000, 0)
	g.world.clear_area(far, 400.0)
	s.place(far)
	g.step(DT, Vector2.ZERO, false)
	check(g.hud.home_arrow_visible(), "außerhalb der Spawnzone: Pfeil sichtbar")
	check(absf(wrapf(g.hud.home_arrow_angle() - PI, -PI, PI)) < 0.05 and g.hud.home_arrow_pos().x < 80.0,
		"Pfeil sitzt am linken Rand und zeigt zur Spawnzone")
	var diag := GCWorld.CENTER + Vector2(1500, 1500)
	g.world.clear_area(diag, 400.0)
	s.place(diag)
	g.step(DT, Vector2.ZERO, false)
	var p: Vector2 = g.hud.home_arrow_pos()
	check(g.hud.home_arrow_visible() and not GCHud.HUD_BOX.has_point(p) and GCHud.ARROW_AREA.grow(1.0).has_point(p),
		"Pfeil oben links rückt neben die Anzeige")
	var corner := Vector2(GCWorld.SIZE - 250, GCWorld.SIZE - 250)
	g.world.clear_area(corner, 300.0)
	s.place(corner)
	g.step(DT, Vector2.ZERO, false)
	var want := (GCWorld.CENTER - corner).angle()
	check(g.hud.home_arrow_visible() and absf(wrapf(g.hud.home_arrow_angle() - want, -PI, PI)) < 0.05
		and g.to_screen(s.global_position).x > 700.0, "am Kartenrand (Kamera begrenzt) zeigt der Pfeil weiter richtig")
	s.place(GCWorld.CENTER + Vector2(700, 0))
	g.step(DT, Vector2.ZERO, false)
	check(not g.hud.home_arrow_visible(), "zurück in der Spawnzone: Pfeil weg")
	await _free_game(g)


# --- Spielstand, Klänge ----------------------------------------------------------------

func _test_save() -> void:
	print("Spielstand")
	var d := GCSave.defaults()
	d["credits"] = 1234
	d["lager"] = {"wing_m": 2, "core": 5, "quatsch": 1}
	d["ship"] = _design_with([["tank", 0, 1, 0]]).to_array()
	check(GCSave.save_game(d), "Speichern klappt")
	var l := GCSave.load_game()
	check(l["credits"] == 1234 and l["lager"] == {"wing_m": 2}, "Laden: Credits und gültiges Lager (Kern/Unbekanntes entfernt)")
	check(is_equal_approx(GCDesign.from_array(l["ship"]).stats()["boost_time"], 3.0), "Laden: Schiff mit Boost-Tank")
	var f := FileAccess.open(GCSave.path, FileAccess.WRITE)
	f.store_string("{kaputt")
	f.close()
	check(GCSave.load_game()["credits"] == 0, "kaputter Spielstand → Neustart statt Absturz")
	check(FileAccess.file_exists(GCSave.path + ".kaputt"), "kaputter Spielstand bleibt als Kopie erhalten")
	f = FileAccess.open(GCSave.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"credits": [1, 2], "cargo": "12", "lager": {"cargo": {"x": 1}, "block": -3, "tank": 2.0},
		"stats": "nein", "ship": {"kaputt": true}}))
	f.close()
	var odd := GCSave.load_game()
	check(odd["credits"] == 0 and odd["cargo"] == 12 and odd["lager"] == {"tank": 2}
		and odd["stats"]["kristalle"] == 0 and GCDesign.from_array(odd["ship"]).problems().is_empty(),
		"falsche Datentypen im Spielstand werden abgefangen")


func _test_sounds() -> void:
	print("Klänge")
	var missing := []
	for n in ["gc_menu_move", "gc_menu_accept", "gc_menu_back", "gc_pickup", "gc_boost", "gc_drone", "gc_break",
			"gc_sell", "gc_buy", "gc_place", "gc_rotate", "gc_remove", "gc_error", "music_galactic"]:
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(missing.is_empty(), "alle Klangdateien vorhanden %s" % str(missing))
