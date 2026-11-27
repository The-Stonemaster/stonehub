extends SceneTree
## Tests für Galactic Crystal (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_galactic.gd
## Teile und Bauregeln, Karte, Flug (Drehen + Nachgleiten, Boost, Kollision), Einsammeln,
## Drohnen (Abbau, Reichweite, Rückruf), Nachwachsen, Brunnen/Shop, Garage, Speicherslots
## (Format, Übernahme, Versionen), Startbildschirm und Pause-Menü, Klänge.

const DT := 1.0 / 90.0

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	GCSave.dir = "user://test_galactic"
	GCSave.legacy_path = "user://test_galactic_alt.json"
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
	await _test_menus()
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
	var files := []
	for i in range(1, GCSave.SLOTS + 1):
		files.append(GCSave.slot_path(i))
	files.append(GCSave.legacy_path)
	files.append(GCSave.legacy_path + ".uebernommen")
	for f in files.duplicate():
		files.append(f + ".tmp")
		files.append(f + ".kaputt")
	for f in files:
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
	g.current_slot = 1  # wie nach „Neues Spiel“ in Slot 1 (Testmodus überspringt den Startbildschirm)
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
	var project_snap: bool = ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel")
	var g := await _make_game()
	var s: GCShip = g.ship
	check(not root.snap_2d_transforms_to_pixel, "kein Pixel-Snapping im Spiel (Schiff und Welt würden um 1 Pixel springen)")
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
	check(root.snap_2d_transforms_to_pixel == project_snap, "Pixel-Snapping nach dem Verlassen wieder wie im Projekt (Bodenlos)")


# --- Drohnen ------------------------------------------------------------------------

func _test_drones() -> void:
	print("Drohnen")
	var g := await _make_game()
	var s: GCShip = g.ship
	var spot := GCWorld.CENTER + Vector2(1500, -200)
	g.world.clear_area(spot, 900.0)
	check(g.drones.size() == 1 and int(s.st["drones"]) == 1, "neuer Spielstand: Startschiff mit einfacher Drone Bay")
	check(GCSave.defaults()["kristalle"] == 50, "neuer Spielstand: 50 Kristalle")
	g.apply_design(GCDesign.default_design(), {})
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
	_run(g, 4.0)

	# Drohnen einzeln: jedes X schickt genau eine; mehrere Quellen gleichzeitig
	g.apply_design(_design_with([["bay_2", 0, 1, 0], ["bay", 0, 2, 0]]), {})
	var spot2 := spot + Vector2(0, 1600)
	g.world.clear_area(spot2, 900.0)
	s.place(spot2)
	check(g.drones.size() == 3 and g.free_drones() == 3, "drei Drohnen bereit")
	var ta: Dictionary = g.world.spawn_deposit_at("tree", spot2 + Vector2(160, 0))
	var tb: Dictionary = g.world.spawn_deposit_at("rock", spot2 + Vector2(-200, 0))
	g.step(DT, Vector2.ZERO, false)
	check(g.marker.target == ta, "nächstes Vorkommen markiert")
	check(g.send_drones() == 1 and g.free_drones() == 2 and g.drones_at(ta) == 1, "X schickt genau eine Drohne")
	g._update_hud()
	check(g.hud._prompt.text.contains("2 frei") and g.hud._prompt.text.contains("1 baut hier ab"),
		"Hinweis zeigt freie Drohnen und wie viele hier abbauen")
	s.position = spot2 + Vector2(-60, 0)  # näher an den Felsen
	g.step(DT, Vector2.ZERO, false)
	check(g.marker.target == tb, "anderes Vorkommen markiert")
	check(g.send_drones() == 1 and g.drones_at(tb) == 1 and g.drones_at(ta) == 1, "zweite Drohne an eine zweite Quelle")
	check(g.send_drones() == 1 and g.drones_at(tb) == 2 and g.free_drones() == 0, "dritte Drohne zur selben Quelle")
	check(g.send_drones() == 0 and g.hud.toast_text().contains("beschäftigt"), "keine freie Drohne mehr → Hinweis")
	var t2 := 0.0
	while (ta["alive"] or tb["alive"]) and t2 < 30.0:
		g.step(DT, Vector2.ZERO, false)
		t2 += DT
	check(not ta["alive"] and not tb["alive"], "beide Quellen gleichzeitig abgebaut (%.1f s)" % t2)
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
	check(g.data["kristalle"] == 50, "Start mit 50 Kristallen")
	check(g.hud._kristalle.text == "50 Kristalle", "Anzeige: Währung Kristalle")
	check(GCParts.info("block")["price"] == 2 and GCParts.info("thr_l")["price"] == 65, "Preise in Kristallen (ein Zehntel)")
	g.data["kristalle"] = 0
	check(g.sell() == 0, "nichts geladen → nichts verkauft")
	s.cargo = 7
	g._update_hud()
	check(g.hud._prompt.text.contains("7 Kristalle verkaufen (+7)"), "Hinweis am Brunnen: 7 Kristalle verkaufen (+7)")
	g.interact()
	check(g.data["kristalle"] == 7 and s.cargo == 0, "X am Brunnen verkauft (7 eingesammelte = 7 Kristalle)")
	check(GCSave.load_slot(1)["kristalle"] == 7, "Verkauf wird gespeichert")
	check(not g.buy("cargo"), "zu wenig Kristalle → kein Kauf")
	check(not g.buy("core") and not g.buy("cockpit"), "Kern/Cockpit nicht kaufbar")
	g.data["kristalle"] = 1000
	check(g.buy("cargo") and g.data["kristalle"] == 991 and g.data["lager"]["cargo"] == 1, "Kauf landet im Lager")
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
	g.apply_design(GCDesign.default_design(), {})  # Garage-Regeln am Schiff ohne Drone Bay prüfen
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
	check(GCDesign.from_array(GCSave.load_slot(1)["ship"]).stats()["cargo"] == 35, "Umbau gespeichert")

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

func _write_json(path: String, content) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(content if typeof(content) == TYPE_STRING else JSON.stringify(content))
	f.close()


func _read_json(path: String) -> Dictionary:
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if typeof(v) == TYPE_DICTIONARY else {}


func _test_save() -> void:
	print("Speicherslots")
	_remove_save()
	var d := GCSave.defaults()
	check(d["kristalle"] == 50 and d["version"] == GCSave.VERSION, "neuer Spielstand: 50 Kristalle, aktuelle Formatversion")
	check(GCSave.latest_slot() == 0 and not GCSave.has_any(), "ohne Spielstände: kein neuester Slot")
	for i in range(1, 4):
		if GCSave.slot_info(i)["state"] != "leer":
			check(false, "Slot %d sollte leer sein" % i)
	d["kristalle"] = 1234
	d["lager"] = {"wing_m": 2, "core": 5}
	d["ship"] = _design_with([["tank", 0, 1, 0]]).to_array()
	check(GCSave.save_slot(2, d), "Speichern in Slot 2 klappt")
	check(not GCSave.save_slot(0, d) and not GCSave.save_slot(4, d), "nur Slots 1 bis 3")
	var info := GCSave.slot_info(2)
	var name_ok := RegEx.create_from_string("^\\d\\d\\.\\d\\d\\.\\d{4} \\d\\d:\\d\\d$").search(str(info["name"])) != null
	check(info["state"] == "ok" and name_ok, "Slot benannt nach Datum und Uhrzeit (%s)" % info["name"])
	var now := Time.get_datetime_dict_from_system()
	check(str(info["name"]).begins_with("%02d.%02d.%04d" % [now["day"], now["month"], now["year"]]), "Datum ist heute (Ortszeit)")
	check(info["kristalle"] == 1234 and info["spielversion"] == GCSave.game_version(), "Slot-Info: Kristalle und Spielversion")
	var l := GCSave.load_slot(2)
	check(l["kristalle"] == 1234 and l["lager"] == {"wing_m": 2}, "Laden: Kristalle und gültiges Lager (Kern entfernt)")
	check(is_equal_approx(GCDesign.from_array(l["ship"]).stats()["boost_time"], 3.0), "Laden: Schiff mit Boost-Tank")
	check(GCSave.load_slot(1).is_empty() and GCSave.load_slot(3).is_empty(), "leere Slots laden nichts")
	check(GCSave.latest_slot() == 2, "neuester Slot: 2")
	# Älterer Stand in Slot 3
	var older := GCSave.to_file(GCSave.defaults())
	older["gespeichert_unix"] = 1000
	older["gespeichert"] = "2026-01-05T08:03:00"
	_write_json(GCSave.slot_path(3), older)
	check(GCSave.slot_info(3)["name"] == "05.01.2026 08:03", "Anzeigename „05.01.2026 08:03“")
	check(GCSave.latest_slot() == 2, "neuester Slot nach Zeitstempel, nicht nach Nummer")
	check(GCSave.delete_slot(2) and GCSave.slot_info(2)["state"] == "leer", "Slot löschen")
	check(not FileAccess.file_exists(GCSave.slot_path(2)), "gelöschter Slot: Datei weg")
	check(not GCSave.delete_slot(2), "leeren Slot löschen: nichts passiert")
	check(GCSave.latest_slot() == 3, "nach dem Löschen ist Slot 3 der neueste")

	# Unlesbar
	_write_json(GCSave.slot_path(1), "{kaputt")
	check(GCSave.slot_info(1)["state"] == "kaputt", "unlesbarer Slot wird erkannt")
	check(GCSave.load_slot(1).is_empty(), "unlesbarer Slot lädt nicht (kein Absturz)")
	check(GCSave.save_slot(1, GCSave.defaults()) and GCSave.slot_info(1)["state"] == "ok", "unlesbaren Slot überschreiben")
	check(FileAccess.file_exists(GCSave.slot_path(1) + ".kaputt"), "unlesbarer Stand bleibt als Kopie erhalten")
	_write_json(GCSave.slot_path(1), {"version": 2, "kristalle": [1, 2], "cargo": "12",
		"lager": {"cargo": {"x": 1}, "block": -3, "tank": 2.0}, "stats": "nein", "ship": {"kaputt": true}})
	var odd := GCSave.load_slot(1)
	check(odd["kristalle"] == 0 and odd["cargo"] == 12 and odd["lager"] == {"tank": 2}
		and odd["stats"]["gesammelt"] == 0 and GCDesign.from_array(odd["ship"]).problems().is_empty(),
		"falsche Datentypen im Spielstand werden abgefangen")

	print("Spielstand aus älteren Versionen")
	_remove_save()
	var old_ship := _design_with([["cargo", 0, 1, 0]]).to_array()
	_write_json(GCSave.legacy_path, {"version": 1, "credits": 1234, "cargo": 3, "lager": {"bay": 1},
		"ship": old_ship, "stats": {"verdient": 5000, "kristalle": 42, "abgebaut": 3}})
	check(GCSave.import_legacy() == 1, "alter Spielstand (0.5/0.6) wird in Slot 1 übernommen")
	var mig := GCSave.load_slot(1)
	check(mig["kristalle"] == 123, "Credits → Kristalle (÷ 10, gleicher Wert bei Preisen ÷ 10)")
	check(mig["cargo"] == 3 and mig["lager"] == {"bay": 1} and GCDesign.from_array(mig["ship"]).stats()["cargo"] == 35,
		"Ladung, Lager und Schiff übernommen")
	check(mig["stats"]["verdient"] == 500 and mig["stats"]["gesammelt"] == 42 and mig["stats"]["abgebaut"] == 3
		and not mig["stats"].has("kristalle"), "Statistik übernommen")
	check(_read_json(GCSave.slot_path(1))["version"] == GCSave.VERSION and not _read_json(GCSave.slot_path(1)).has("credits"),
		"Slot im aktuellen Format gespeichert")
	check(GCSave.slot_info(1)["name"] != "Ohne Datum", "übernommener Stand hat Datum und Uhrzeit")
	check(not FileAccess.file_exists(GCSave.legacy_path) and FileAccess.file_exists(GCSave.legacy_path + ".uebernommen"),
		"alte Datei bleibt als .uebernommen erhalten")
	_write_json(GCSave.legacy_path, {"version": 1, "credits": 50})
	check(GCSave.import_legacy() == 0 and GCSave.load_slot(1)["kristalle"] == 123,
		"keine Übernahme, wenn schon ein Slot belegt ist")
	# Format-1-Inhalt direkt in einem Slot (z. B. von Hand kopiert) wird ebenfalls umgewandelt
	_write_json(GCSave.slot_path(2), {"version": 1, "credits": 990})
	check(GCSave.load_slot(2)["kristalle"] == 99, "Format 1 in einem Slot wird beim Laden umgewandelt")
	_write_json(GCSave.slot_path(2), {"credits": 80})
	check(GCSave.load_slot(2)["kristalle"] == 8, "ohne Versionsangabe gilt Format 1")

	print("Spielstand aus neueren Versionen")
	var ship_new := GCDesign.default_design().to_array()
	ship_new.append({"id": "zukunftsteil", "x": 0, "y": 2, "rot": 0})
	_write_json(GCSave.slot_path(3), {"version": 99, "kristalle": 77, "lager": {"block": 1, "zukunftsteil": 2},
		"ship": ship_new, "stats": {"gesammelt": 5, "neue_statistik": 9}, "neues_feld": {"a": 1}})
	var fut := GCSave.load_slot(3)
	check(fut["kristalle"] == 77 and fut["lager"] == {"block": 1}, "neuere Version: Bekanntes wird geladen")
	check(GCDesign.from_array(fut["ship"]).problems().is_empty(), "neuere Version: Schiff ohne unbekannte Teile spielbar")
	fut["kristalle"] = 80
	GCSave.save_slot(3, fut)
	var raw := _read_json(GCSave.slot_path(3))
	check(int(raw["version"]) == 99, "neuere Version behält ihre Versionsnummer")
	check(raw.has("neues_feld") and int(raw["lager"].get("zukunftsteil", 0)) == 2 and int(raw["kristalle"]) == 80,
		"unbekannte Felder und Teile im Lager bleiben erhalten")
	var kept := false
	for e in raw["ship"]:
		if typeof(e) == TYPE_DICTIONARY and e.get("id", "") == "zukunftsteil":
			kept = true
	check(kept and int(raw["stats"].get("neue_statistik", 0)) == 9, "unbekannte Schiffsteile und Statistiken bleiben erhalten")
	check(not raw.has("_extra") and not raw.has("_lager_extra") and not raw.has("_version"), "keine internen Felder in der Datei")
	_remove_save()


# --- Startbildschirm, Pause-Menü --------------------------------------------------------

func _test_menus() -> void:
	print("Startbildschirm und Pause-Menü")
	var g := await _make_game()
	g.current_slot = 0
	g.open_title()
	check(g.state == g.State.TITLE and not g.hud.visible and g.title_menu.visible, "Startbildschirm über der Spawnzone")
	check(g._title_items == ["Neues Spiel", "Zurück zum Hauptmenü"], "ohne Spielstand: Neues Spiel, Zurück")
	g._on_title_chosen(0)
	check(g.slots.visible and g._slots_mode == "new" and not g.title_menu.visible, "Neues Spiel öffnet die Slot-Liste")
	check(g.slots.index == 0, "Auswahl auf dem ersten freien Slot")
	g._on_slots_back()
	check(g.title_menu.visible and not g.slots.visible, "B in der Slot-Liste: zurück zum Startbildschirm")
	g._on_title_chosen(0)
	g._on_slot_chosen(2)
	check(g.state == g.State.FLY and g.current_slot == 2 and g.hud.visible and not g.slots.visible,
		"neues Spiel in Slot 2 startet den Flug")
	check(GCSave.slot_info(2)["state"] == "ok" and GCSave.load_slot(2)["kristalle"] == 50,
		"neues Spiel sofort gespeichert (50 Kristalle)")

	g.data["kristalle"] = 600
	g._dirty = true
	g._autosave_t = g.AUTOSAVE
	g.step(DT, Vector2.ZERO, false)
	check(GCSave.load_slot(2)["kristalle"] == 600, "Autospeichern in den aktuellen Slot")

	g._pause()
	check(g.pause_menu._text.text.begins_with("Slot 2, zuletzt gespeichert"), "Pause zeigt den aktuellen Slot")
	g._on_pause_chosen(1)
	check(g.slots.visible and g._slots_mode == "save" and not g.pause_menu.visible, "Speichern öffnet die Slot-Liste")
	check(g.slots.index == 1 and g.slots._rows[1]["tag"].text != "", "aktueller Slot ist vorausgewählt und markiert")
	g._on_slot_chosen(1)
	check(g.current_slot == 1 and GCSave.load_slot(1)["kristalle"] == 600, "Speichern in freien Slot 1")
	check(g.pause_menu.active and g.pause_menu._text.text.begins_with("Gespeichert in Slot 1"),
		"zurück im Pause-Menü mit Bestätigung")
	g.data["kristalle"] = 650
	g._on_pause_chosen(1)
	g._on_slot_chosen(2)
	check(g.confirm_menu != null and g.confirm_menu.visible and not g.slots.active, "belegten Slot überschreiben: Rückfrage")
	check(g.confirm_menu.index == 0, "Rückfrage: „Nein“ vorausgewählt")
	g.confirm_menu.chosen.emit(0)
	check(GCSave.load_slot(2)["kristalle"] == 600 and g.slots.active and g.confirm_menu == null, "Nein: nichts überschrieben")
	g._on_slot_chosen(2)
	g.confirm_menu.chosen.emit(1)
	check(GCSave.load_slot(2)["kristalle"] == 650 and g.current_slot == 2, "Ja: Slot 2 überschrieben und aktuell")

	g._on_pause_chosen(2)
	check(g._slots_mode == "load" and g.slots.visible, "Laden öffnet die Slot-Liste")
	g._on_slot_chosen(3)
	check(g.slots.visible and g.state == g.State.PAUSE, "leeren Slot laden: nichts passiert")
	g.data["kristalle"] = 1
	g._dirty = true
	g.ship.place(GCWorld.SPAWN_POINT + Vector2(3000, 0))
	g._on_slot_chosen(1)
	check(g.state == g.State.FLY and g.current_slot == 1 and g.data["kristalle"] == 600, "Slot 1 geladen")
	check(g.ship.global_position.distance_to(GCWorld.SPAWN_POINT) < 1.0, "nach dem Laden in der Spawnzone")
	check(GCSave.load_slot(2)["kristalle"] == 1, "vorher wurde das laufende Spiel in seinen Slot gesichert")

	g._pause()
	g._on_pause_chosen(2)
	g._on_slot_delete(3)
	check(g.confirm_menu == null, "leeren Slot löschen: keine Rückfrage")
	g._on_slot_delete(1)
	check(g.confirm_menu != null and g.confirm_menu._rows[1].text == "Ja, löschen", "Löschen fragt nach")
	g.confirm_menu.chosen.emit(1)
	check(GCSave.slot_info(1)["state"] == "leer" and g.current_slot == 0, "aktuellen Slot gelöscht")
	check(g.slots.visible and g.slots._rows[0]["name"].text == "Leer", "Slot-Liste zeigt „Leer“")
	g._on_slots_back()
	g._pause()
	check(g.pause_menu._text.text == "Noch nicht gespeichert", "ohne Slot: „Noch nicht gespeichert“")
	check(not g.save(), "ohne Slot kein Autospeichern")
	g._on_pause_chosen(2)
	g._on_slot_chosen(2)
	check(g.confirm_menu != null and g.state == g.State.PAUSE, "Laden ohne gesicherten Stand fragt nach")
	g.confirm_menu.chosen.emit(1)
	check(g.state == g.State.FLY and g.current_slot == 2, "nach Ja geladen")

	g.open_title()
	check(g._title_items == ["Weiterspielen", "Neues Spiel", "Laden", "Zurück zum Hauptmenü"],
		"mit Spielstand: Weiterspielen, Neues Spiel, Laden, Zurück")
	check(g.title_menu._text.text.begins_with("Weiterspielen: Slot 2"), "Startbildschirm nennt den neuesten Slot")
	g.data["kristalle"] = 5
	g._on_title_chosen(0)
	check(g.state == g.State.FLY and g.current_slot == 2 and g.data["kristalle"] == 1, "Weiterspielen lädt den neuesten Stand")
	g.open_title()
	g._on_title_chosen(1)
	g._on_slot_chosen(2)
	check(g.confirm_menu != null, "neues Spiel in belegtem Slot: Rückfrage")
	g.confirm_menu.chosen.emit(1)
	check(g.data["kristalle"] == 50 and GCSave.load_slot(2)["kristalle"] == 50 and g.state == g.State.FLY,
		"nach Ja: neues Spiel ersetzt Slot 2")
	await _free_game(g)

	# Alter Spielstand beim Start übernommen
	_remove_save()
	_write_json(GCSave.legacy_path, {"version": 1, "credits": 300})
	var g2: Node = load("res://games/galactic/galactic.tscn").instantiate()
	g2._test_mode = true
	g2.seed_override = 42
	root.add_child(g2)
	await process_frame
	g2.set_physics_process(false)
	g2.open_title()
	check(g2._imported == 1 and g2.title_menu._text.text.contains("Slot 1"), "Startbildschirm meldet den übernommenen Stand")
	g2._on_title_chosen(0)
	check(g2.data["kristalle"] == 30 and g2.current_slot == 1, "übernommener Stand spielbar (300 Credits = 30 Kristalle)")
	await _free_game(g2)
	_remove_save()


func _test_sounds() -> void:
	print("Klänge")
	var missing := []
	for n in ["gc_menu_move", "gc_menu_accept", "gc_menu_back", "gc_pickup", "gc_boost", "gc_drone", "gc_break",
			"gc_sell", "gc_buy", "gc_place", "gc_rotate", "gc_remove", "gc_error", "music_galactic"]:
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(missing.is_empty(), "alle Klangdateien vorhanden %s" % str(missing))
