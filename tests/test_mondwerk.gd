extends SceneTree
## Tests für Mondwerk (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_mondwerk.gd
## Daten, Karte, Bauregeln, Bänder, Kreuzung/Verteiler/Sortierer, Maschinen, Strom (Sonne, Akkus,
## Mangel), Missionen, Rakete, Spielstände (versionsübergreifend), echte Spielszene (genau ein Takt je
## Physiktakt, Bänder ziehen per Eingabe), Klänge – und ein Bot, der vom Start bis zum ersten
## Raketenstart spielt (mit echten Kosten und Strom) und dabei die Rechenzeit misst.

var failures := 0
var checks := 0
var w: MWWorld
var t_sim := 0.0
var tick_us := PackedInt64Array()
var measure := false


func _initialize() -> void:
	await process_frame
	MWSave.dir = "user://mondwerk_test"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MWSave.dir))
	_clean_saves()
	_test_data()
	_test_map()
	_test_building()
	_test_belts()
	_test_logistics()
	_test_machines()
	_test_power()
	_test_missions_and_rocket()
	_test_save()
	await _test_scene()
	await _test_confirm_keys()
	_test_bot()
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


func _clean_saves() -> void:
	for i in range(1, MWSave.SLOTS + 1):
		MWSave.delete_slot(i)
		for ext in [".kaputt", ".tmp"]:
			var p := ProjectSettings.globalize_path(MWSave.slot_path(i) + ext)
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)


## Leere Testwelt: alles freigeschaltet, volles Lager, Gebäude vom Landemodul fern
func fresh(seed_v := 4242) -> MWWorld:
	var x := MWWorld.create(seed_v)
	for t in MWDefs.BUILD_ORDER:
		x.unlocked[t] = true
	for i in range(1, MWDefs.ITEM_COUNT):
		x.lager[i] = 5000
	return x


## Ebene Fläche (Regolith) für Tests: überschreibt das Gelände in einem Rechteck
func flatten(x: MWWorld, x0: int, y0: int, wdt: int, hgt: int, t := MWDefs.T_REGOLITH) -> void:
	for yy in range(y0, y0 + hgt):
		for xx in range(x0, x0 + wdt):
			x.terrain[yy * MWWorld.W + xx] = t


func steps(x: MWWorld, sec: float) -> void:
	for i in int(sec * 90.0):
		x.step(1.0 / 90.0)


## v0.19.0: Rückfragen mit echtem A bestätigen – vorher öffnete derselbe Druck die Rückfrage über die
## Slot-Liste darunter sofort wieder („Ja“ sprang zurück auf „Nein“)
func _test_confirm_keys() -> void:
	print("Rückfragen mit echten Tasten")
	_clean_saves()
	var sc: Node = load("res://games/mondwerk/mondwerk.tscn").instantiate()
	root.add_child(sc)
	await process_frame
	sc.auto_step = false
	sc._new_game(1)
	var old_seed: int = sc.world.seed_value
	sc._save()
	sc._show_title()
	sc._open_slots("neu")
	await process_frame
	sc.slots_menu.index = 0
	await _tap("sh_accept")
	check(sc.state == sc.State.CONFIRM and sc.confirm_menu.active and not sc.slots_menu.active, "A auf belegtem Slot: Rückfrage, Liste ruht")
	await _tap("sh_down")
	await _tap("sh_accept")
	check(sc.state == sc.State.PLAY and sc.slot == 1 and sc.world.seed_value != old_seed, "A auf „Ja“: Slot 1 überschrieben, neues Spiel")
	sc._save()
	sc._show_title()
	sc._open_slots("laden")
	await process_frame
	sc.slots_menu.index = 0
	await _tap("mw_demolish")
	check(sc.state == sc.State.CONFIRM, "X: Rückfrage zum Löschen")
	await _tap("sh_accept")
	check(sc.state == sc.State.SLOTS and MWSave.exists(1) and sc.slots_menu.active, "A auf „Nein“: nichts gelöscht, Liste wieder aktiv")
	await _tap("mw_demolish")
	await _tap("sh_down")
	await _tap("sh_accept")
	check(sc.state == sc.State.SLOTS and not MWSave.exists(1), "A auf „Ja“: Slot gelöscht")
	sc.queue_free()
	await process_frame
	_clean_saves()


func _tap(action: String) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	await process_frame
	await process_frame


# --- Daten -------------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	MWArt.ensure()
	var all_ok := true
	for t in MWDefs.BUILD_ORDER:
		if not MWDefs.B.has(t) or not MWArt.has_region(t):
			all_ok = false
			print("    fehlt: ", t)
	check(all_ok, "jedes Gebäude der Bauleiste hat Daten und Grafik")
	check(MWDefs.BUILD_ORDER.size() == MWDefs.B.size() - 1, "Bauleiste enthält alle Gebäude außer dem Landemodul")
	var unlock := {}
	for t in MWDefs.START_UNLOCKED:
		unlock[t] = true
	var bad_unlock := false
	for m in MWDefs.MISSIONS:
		for t in m["unlock"]:
			if not MWDefs.B.has(t):
				bad_unlock = true
			unlock[t] = true
	check(not bad_unlock and unlock.size() == MWDefs.BUILD_ORDER.size(), "jedes Gebäude wird beim Start oder durch eine Mission freigeschaltet")
	var items_ok := true
	for t in MWDefs.B:
		var d: Dictionary = MWDefs.B[t]
		for item in d["cost"]:
			items_ok = items_ok and int(item) > 0 and int(item) < MWDefs.ITEM_COUNT
		if d.has("recipe"):
			for item in d["recipe"]["in"]:
				items_ok = items_ok and int(item) > 0 and int(item) < MWDefs.ITEM_COUNT
			for item in d["recipe"]["out"]:
				items_ok = items_ok and int(item) > 0 and int(item) < MWDefs.ITEM_COUNT
	check(items_ok, "Kosten und Rezepte nennen nur gültige Rohstoffe")
	var icons := true
	for i in range(1, MWDefs.ITEM_COUNT):
		icons = icons and MWArt.has_region("item_%d" % i)
	check(icons, "jeder Rohstoff hat ein Symbol")
	# Mission vor der Freischaltung: was eine Mission verlangt, muss vorher herstellbar sein
	var avail := {}
	for t in MWDefs.START_UNLOCKED:
		avail[t] = true
	var producible_ok := true
	for m in MWDefs.MISSIONS:
		for k in m["goal"]:
			if typeof(k) == TYPE_STRING:
				producible_ok = producible_ok and avail.has("rampe")
				continue
			var can := false
			for t in avail:
				var d: Dictionary = MWDefs.B[t]
				if d.has("recipe") and d["recipe"]["out"].has(int(k)):
					can = true
				if t == "bohrer" and (int(k) == MWDefs.REGOLITH or int(k) == MWDefs.ILMENIT):
					can = true
				if t == "eisbohrer" and int(k) == MWDefs.EIS:
					can = true
			if not can:
				producible_ok = false
				print("    nicht herstellbar: ", MWDefs.ITEM_NAMES[int(k)], " in ", m["title"])
		for t in m["unlock"]:
			avail[t] = true
	check(producible_ok, "jedes Missionsziel ist mit den bis dahin freigeschalteten Gebäuden herstellbar")
	check(is_equal_approx(MWDefs.sun_at(100.0), MWDefs.sun_at(100.0 + MWDefs.SUN_CYCLE)) and MWDefs.sun_at(320.0) == 0.0
		and MWDefs.sun_at(50.0) > 0.8, "Sonne: Umlauf 6 min, Mondnacht dunkel, am Tag hell")
	var lit := 0
	for i in 360:
		if MWDefs.sun_at(float(i)) > 0.0:
			lit += 1
	check(lit >= 290 and lit <= 320, "Kraterrand ist ca. 80–90 %% der Zeit beleuchtet (%d %%)" % roundi(lit / 3.6))


# --- Karte -------------------------------------------------------------------------------

func _test_map() -> void:
	print("Karte")
	for s in [1, 777, 20261201, 99999]:
		var g := MWGen.generate(s)
		var core_c := Vector2(MWGen.CORE_X + 1.5, MWGen.CORE_Y + 1.5)
		var ilm_near := 0
		var ice := 0
		var core_free := true
		for y in MWGen.H:
			for x in MWGen.W:
				var t := g.terrain[y * MWGen.W + x]
				var d := Vector2(x + 0.5, y + 0.5).distance_to(core_c)
				if t == MWDefs.T_ILMENIT and d <= 16.0:
					ilm_near += 1
				if t == MWDefs.T_EIS:
					ice += 1
				if d < 6.0 and t != MWDefs.T_REGOLITH:
					core_free = false
		check(ilm_near >= 20 and ice >= 25 and core_free, "Seed %d: Ilmenit in Startnähe (%d Felder), Eis im Krater (%d), Landeplatz frei" % [s, ilm_near, ice])
	var a := MWGen.generate(55)
	var b := MWGen.generate(55)
	var c := MWGen.generate(56)
	check(a.terrain == b.terrain and a.terrain != c.terrain, "gleicher Zufallswert → gleiche Karte, anderer → andere")
	var x := MWWorld.create(55)
	check(x.core != null and x.core.size == 3 and x.lager[MWDefs.EISEN] == 80 and x.is_unlocked("band") and not x.is_unlocked("sinter"),
		"neues Spiel: Landemodul, 80 Eisen, Start-Gebäude freigeschaltet")


# --- Bauen -------------------------------------------------------------------------------

func _test_building() -> void:
	print("Bauen")
	var x := fresh()
	flatten(x, 2, 2, 12, 12)
	x.terrain[5 * MWWorld.W + 5] = MWDefs.T_FELS
	check(x.can_place("band", 5, 5, 0) != "", "auf Felsbrocken nicht baubar")
	x.terrain[6 * MWWorld.W + 6] = MWDefs.T_HANG
	check(x.can_place("band", 6, 6, 0) == "" and x.can_place("mast", 6, 6, 0) == "", "am Hang: Band und Mast erlaubt")
	check(x.can_place("bohrer", 6, 6, 0).begins_with("Am Kraterhang"), "am Hang: Bohrer verboten")
	x.terrain[10 * MWWorld.W + 10] = MWDefs.T_EIS
	check(x.can_place("bohrer", 10, 10, 0).begins_with("Für Eis"), "Bohrer nicht auf Eis")
	check(x.can_place("eisbohrer", 10, 10, 0) == "" and x.can_place("eisbohrer", 2, 2, 0) != "", "Eisbohrer nur auf Eis")
	check(x.can_place("band", -1, 3, 0) != "" and x.can_place("bohrer", MWWorld.W - 1, 3, 0) != "", "außerhalb der Karte nicht baubar")
	var before := x.lager[MWDefs.EISEN]
	var bo := x.place("bohrer", 2, 2, 0)
	check(bo != null and x.lager[MWDefs.EISEN] == before - 8, "Bauen kostet (Bohrer 8 Eisen)")
	check(x.can_place("band", 3, 3, 0) == "Hier steht schon etwas", "belegtes Feld")
	var band := x.place("band", 4, 2, 0)
	var e0 := x.lager[MWDefs.EISEN]
	var again := x.place("band", 4, 2, 1)
	check(again == band and band.rot == 1 and x.lager[MWDefs.EISEN] == e0, "gleiches Band an gleicher Stelle: nur drehen, kostenlos")
	var so := x.place("sortierer", 4, 2, 0)
	check(so != null and so.type == "sortierer" and x.building_at(4, 2) == so, "Band durch Sortierer ersetzt")
	check(x.lager[MWDefs.EISEN] == e0 + 1 - 2 and x.lager[MWDefs.GLAS] == 5000 - 1, "Ersetzen: altes Band erstattet, Sortierer bezahlt")
	band = x.place("band", 4, 2, 0)
	band.items.append(MWDefs.EISEN)
	band.pos.append(0.5)
	bo.inbuf[MWDefs.REGOLITH] = 0
	bo.outq.append(MWDefs.REGOLITH)
	var reg := x.lager[MWDefs.REGOLITH]
	var fe := x.lager[MWDefs.EISEN]
	check(x.demolish(2, 2) and x.lager[MWDefs.EISEN] == fe + 8 and x.lager[MWDefs.REGOLITH] == reg + 1 and x.building_at(3, 3) == null,
		"Abreißen gibt Kosten und Inhalt zurück")
	check(x.demolish(4, 2) and x.lager[MWDefs.EISEN] == fe + 8 + 1 + 1, "Abreißen eines Bands: Teile ins Lager")
	check(not x.demolish(x.core.x, x.core.y), "Landemodul lässt sich nicht abreißen")
	var poor := MWWorld.create(1)
	poor.lager[MWDefs.EISEN] = 3
	check(poor.can_place("bohrer", 2, 2, 0).begins_with("Zu wenig"), "zu wenig im Lager")
	check(poor.can_place("sinter", 2, 2, 0) == "Noch nicht freigeschaltet", "noch nicht freigeschaltet")
	flatten(x, 30, 2, 12, 6)
	check(x.place("rampe", 30, 2, 0) != null and x.can_place("rampe", 35, 2, 0) == "Es gibt nur eine Startrampe", "nur eine Startrampe")
	x.rotate_at(31, 3)
	check(x.pad.rot == 0, "Startrampe dreht sich nicht")
	var dr := x.place("bohrer", 36, 2, 0)
	x.terrain[2 * MWWorld.W + 39] = MWDefs.T_ILMENIT
	var di := x.place("bohrer", 38, 2, 0)
	check(dr.drill_item == MWDefs.REGOLITH and di.drill_item == MWDefs.ILMENIT and is_equal_approx(di.drill_time, MWDefs.DRILL_ILMENIT * 4.0),
		"Bohrer: Regolith, auf Ilmenit Ilmenit (Tempo nach Anteil)")


# --- Bänder ------------------------------------------------------------------------------

func _test_belts() -> void:
	print("Bänder")
	var x := fresh()
	flatten(x, 2, 2, 30, 20)
	# 10 Felder gerade, Ende in einen Sinterofen? – nein: offenes Ende, zuerst Tempo messen
	for i in 10:
		x.place("band", 3 + i, 3, 0)
	var first := x.building_at(3, 3)
	x._rebuild_belts()
	x._belt_insert(first, MWDefs.EISEN, 0)
	var t := 0.0
	var last := x.building_at(12, 3)
	while last.items.is_empty() and t < 10.0:
		x.step(1.0 / 90.0)
		t += 1.0 / 90.0
	check(absf(t - 4.5) < 0.2, "Band: 2 Felder pro Sekunde (9 Felder in %.2f s)" % t)
	# Stau: höchstens 4 Teile je Feld, Abstand immer ≥ 0,25
	for k in 200:
		x._belt_insert(first, MWDefs.EISEN, 0)
		x.step(1.0 / 90.0)
	var max_n := 0
	var spacing_ok := true
	for i in 10:
		var b := x.building_at(3 + i, 3)
		max_n = maxi(max_n, b.items.size())
		for j in range(1, b.items.size()):
			if b.pos[j - 1] - b.pos[j] < MWDefs.BELT_SPACING - 0.001:
				spacing_ok = false
	check(max_n == 4 and spacing_ok, "Stau: höchstens 4 Teile je Feld, Abstand eingehalten")
	# ins Landemodul
	var y := fresh()
	var cx := y.core.x
	var cy := y.core.y
	flatten(y, cx - 8, cy - 2, 8, 6)
	for i in 5:
		y.place("band", cx - 5 + i, cy, 0)
	y._rebuild_belts()
	var start := y.building_at(cx - 5, cy)
	y._belt_insert(start, MWDefs.ZIEGEL, 0)
	var z0 := y.lager[MWDefs.ZIEGEL]
	steps(y, 3.0)
	check(y.lager[MWDefs.ZIEGEL] == z0 + 1 and y.delivered[MWDefs.ZIEGEL] == 1, "Band liefert ins Landemodul (zählt als geliefert)")
	# Kurve und seitliches Einfädeln
	var k := fresh()
	flatten(k, 2, 2, 20, 20)
	k.place("band", 5, 5, 1)    # nach Süden
	k.place("band", 5, 6, 0)    # biegt nach Osten
	k.place("band", 6, 6, 0)
	k._rebuild_belts()
	check(k.building_at(5, 6).curve == 1 and k.building_at(6, 6).curve == 0, "Kurve erkannt (Zubringer von links)")
	# Einfädeln von der Seite in eine gerade Strecke
	for i in 6:
		k.place("band", 10 + i, 10, 0)
	k.place("band", 12, 9, 1)
	k.place("band", 9, 10, 0)
	k._rebuild_belts()
	check(k.building_at(12, 10).curve == 0, "gerades Band mit Zubringer von hinten bleibt gerade")
	k._belt_insert(k.building_at(12, 9), MWDefs.GLAS, 1)
	k._belt_insert(k.building_at(9, 10), MWDefs.EISEN, 0)
	steps(k, 1.2)
	var seen := {}
	for i in 6:
		for it in k.building_at(10 + i, 10).items:
			seen[it] = true
	check(seen.has(MWDefs.GLAS) and seen.has(MWDefs.EISEN), "seitlich eingefädelte Teile laufen mit")
	# Gegeneinander zeigende Bänder geben nichts ab, Kreis läuft ohne Absturz
	var c := fresh()
	flatten(c, 2, 2, 10, 10)
	var a1 := c.place("band", 3, 3, 0)
	c.place("band", 4, 3, 2)
	c._rebuild_belts()
	c._belt_insert(a1, MWDefs.EISEN, 0)
	steps(c, 2.0)
	check(a1.items.size() == 1 and a1.pos[0] > 0.99, "Band gibt nicht in ein entgegenkommendes Band ab")
	for p in [[6, 6, 0], [7, 6, 1], [7, 7, 2], [6, 7, 3]]:
		c.place("band", p[0], p[1], p[2])
	c._rebuild_belts()
	c._belt_insert(c.building_at(6, 6), MWDefs.EISEN, 0)
	steps(c, 3.0)
	var n := 0
	for p in [[6, 6], [7, 6], [7, 7], [6, 7]]:
		n += c.building_at(p[0], p[1]).items.size()
	check(n == 1, "Bandkreis: Teil läuft im Kreis, nichts geht verloren")


# --- Kreuzung, Verteiler, Sortierer ---------------------------------------------------------

func _test_logistics() -> void:
	print("Kreuzung, Verteiler, Sortierer")
	var x := fresh()
	flatten(x, 2, 2, 20, 20)
	# Kreuzung bei (6,6): waagerecht West→Ost, senkrecht Nord→Süd
	x.place("band", 5, 6, 0)
	x.place("kreuzung", 6, 6, 0)
	x.place("band", 7, 6, 0)
	x.place("band", 6, 5, 1)
	x.place("band", 6, 7, 1)
	x._rebuild_belts()
	x._belt_insert(x.building_at(5, 6), MWDefs.EISEN, 0)
	x._belt_insert(x.building_at(6, 5), MWDefs.GLAS, 1)
	steps(x, 1.5)
	check(x.building_at(7, 6).items.has(MWDefs.EISEN) and x.building_at(6, 7).items.has(MWDefs.GLAS)
		and not x.building_at(7, 6).items.has(MWDefs.GLAS), "Kreuzung: beide Richtungen laufen getrennt durch")
	# Verteiler bei (12,6), Eingang von Westen, Ausgänge N, O, S
	x.place("band", 11, 6, 0)
	x.place("verteiler", 12, 6, 0)
	x.place("band", 13, 6, 0)
	x.place("band", 12, 5, 3)
	x.place("band", 12, 7, 1)
	x._rebuild_belts()
	for i in 6:
		x._belt_insert(x.building_at(11, 6), MWDefs.ZIEGEL, 0)
		steps(x, 0.3)
	steps(x, 1.0)
	var nn := x.building_at(12, 5).items.size()
	var ee := x.building_at(13, 6).items.size()
	var ss := x.building_at(12, 7).items.size()
	check(nn == 2 and ee == 2 and ss == 2, "Verteiler: reihum auf drei Seiten (%d/%d/%d)" % [nn, ee, ss])
	# Sortierer bei (6,12) Richtung Osten, Filter Eisen
	x.place("band", 5, 12, 0)
	var so := x.place("sortierer", 6, 12, 0)
	x.place("band", 7, 12, 0)
	x.place("band", 6, 11, 3)
	x.place("band", 6, 13, 1)
	x.set_filter(so, MWDefs.EISEN)
	x._rebuild_belts()
	for it in [MWDefs.EISEN, MWDefs.GLAS, MWDefs.EISEN, MWDefs.ZIEGEL, MWDefs.GLAS]:
		x._belt_insert(x.building_at(5, 12), it, 0)
		steps(x, 0.4)
	steps(x, 1.0)
	var straight := x.building_at(7, 12).items
	var side := Array(x.building_at(6, 11).items) + Array(x.building_at(6, 13).items)
	check(straight.size() == 2 and not straight.has(MWDefs.GLAS) and side.size() == 3 and not side.has(MWDefs.EISEN),
		"Sortierer: Eisen geradeaus, alles andere zur Seite")
	check(x.building_at(6, 11).items.size() >= 1 and x.building_at(6, 13).items.size() >= 1, "Sortierer: zur Seite abwechselnd links und rechts")
	# Sortierer nimmt nur von hinten
	check(not x._accept(so, MWDefs.EISEN, 1), "Sortierer nimmt nicht von der Seite")


# --- Maschinen ----------------------------------------------------------------------------

func _test_machines() -> void:
	print("Maschinen")
	var x := fresh()
	var cx := x.core.x
	var cy := x.core.y
	flatten(x, cx - 12, cy - 6, 12, 14)
	# Sinterofen direkt vor dem Landemodul (vom Landemodul versorgt), Regolith hinein
	var s := x.place("sinter", cx - 2, cy, 0)
	s.inbuf[MWDefs.REGOLITH] = 4
	var z0 := x.lager[MWDefs.ZIEGEL]
	steps(x, 6.4)
	check(x.lager[MWDefs.ZIEGEL] == z0 + 2 and s.inbuf[MWDefs.REGOLITH] == 0, "Sinterofen: 2 Regolith → 1 Ziegel in 3 s, Ausgabe ins Landemodul")
	check(x._accept(s, MWDefs.REGOLITH, 0) and not x._accept(s, MWDefs.EISEN, 0), "Maschine nimmt nur, was das Rezept braucht")
	s.inbuf[MWDefs.REGOLITH] = 6
	check(not x._accept(s, MWDefs.REGOLITH, 0), "Vorrat begrenzt (2 × Bedarf + 2)")
	# Elektrolyse: Reihenfolge der Ausgabe, Stillstand bei voller Ausgabe
	var y := fresh()
	flatten(y, 2, 2, 20, 20)
	var core_like := y.place("elektrolyse", y.core.x - 2, y.core.y + 3, 2)  # Ausgabe nach Westen ins Leere
	core_like.inbuf[MWDefs.WASSER] = 6
	steps(y, 11.0)   # 30 kW Bedarf, das Landemodul liefert 12 → ein Durchgang dauert 10 s
	check(core_like.outq.size() == 3 and core_like.outq[0] == MWDefs.WASSERSTOFF and core_like.outq[1] == MWDefs.SAUERSTOFF,
		"Elektrolyse: 2 Wasser → Wasserstoff, Sauerstoff, Wasserstoff")
	steps(y, 6.0)
	check(core_like.outq.size() == 3 and not core_like.crafting and y.status(core_like)[0].begins_with("Ausgabe voll"),
		"volle Ausgabe: Maschine wartet")
	# Maschine gibt direkt an die nächste Maschine weiter
	var z := fresh()
	var zx := z.core.x
	var zy := z.core.y
	flatten(z, zx - 8, zy - 1, 8, 4)
	var m1 := z.place("schmelze", zx - 4, zy, 0)
	z.place("elektrolyse", zx - 2, zy, 0)
	m1.inbuf[MWDefs.EIS] = 3
	var h0 := z.lager[MWDefs.WASSERSTOFF]
	steps(z, 30.0)   # nur das Landemodul (12 kW) für 36 kW Bedarf
	check(z.lager[MWDefs.WASSERSTOFF] >= h0 + 2 and z.delivered[MWDefs.SAUERSTOFF] >= 1, "Eisschmelze → Elektrolyseur → Landemodul ohne Band")
	# Bohrer
	var d := fresh()
	var dx := d.core.x
	flatten(d, dx - 6, d.core.y - 2, 6, 6)
	var dr := d.place("bohrer", dx - 2, d.core.y, 0)
	steps(d, 3.1)
	check(d.delivered[MWDefs.REGOLITH] == 2 and dr.produced == 2, "Bohrer: Regolith alle 1,5 s")
	check(d.status(dr)[0] == "Arbeitet", "Zustand „Arbeitet“")


# --- Strom -------------------------------------------------------------------------------

func _test_power() -> void:
	print("Strom")
	var x := fresh()
	flatten(x, 2, 2, 30, 20)
	var m := x.place("sinter", 10, 10, 0)
	m.inbuf[MWDefs.REGOLITH] = 2
	steps(x, 4.0)
	check(m.net < 0 and m.outq.is_empty() and x.status(m)[0].begins_with("Kein Strom"), "ohne Strommast: kein Strom, keine Arbeit")
	x.place("mast", 12, 12, 0)
	x.place("solar", 14, 9, 0)
	steps(x, 0.1)
	check(m.net >= 0 and x.building_at(14, 9).net == m.net, "Strommast verbindet Maschine und Solarmodul")
	x.sun_t = 50.0
	steps(x, 3.2)
	check(m.produced == 1, "mit Solarstrom arbeitet die Maschine")
	# Mangel: Solar 10 kW, Bedarf 8 + 10 → anteilig
	var g := x.place("glasofen", 10, 13, 0)
	g.inbuf[MWDefs.REGOLITH] = 4
	m.inbuf[MWDefs.REGOLITH] = 4
	steps(x, 0.5)
	var info := x.net_info(m.net)
	check(float(info["sat"]) < 0.65 and float(info["sat"]) > 0.4 and x.status(m)[0].begins_with("Zu wenig Strom"),
		"Strommangel: alle Maschinen anteilig langsamer (%d %%)" % roundi(float(info["sat"]) * 100.0))
	# Leitungen: Masten bis 9 Felder verbinden sich, weiter nicht
	var y := fresh()
	flatten(y, 2, 30, 40, 6)
	y.place("mast", 3, 32, 0)
	y.place("mast", 12, 32, 0)
	y.place("mast", 25, 32, 0)
	y._rebuild_power()
	check(y.building_at(3, 32).net == y.building_at(12, 32).net and y.building_at(12, 32).net != y.building_at(25, 32).net,
		"Masten verbinden sich bis 9 Felder")
	# Nacht und Akku
	var z := fresh()
	flatten(z, 2, 40, 20, 12)
	z.place("mast", 8, 44, 0)
	var sol := z.place("solar", 5, 42, 0)
	var ak := z.place("akku", 10, 44, 0)
	var dm := z.place("magnet", 9, 46, 0)
	z.sun_t = 10.0
	steps(z, 60.0)
	check(ak.charge > 500.0, "Akku lädt am Tag mit Überschuss (%d kJ)" % roundi(ak.charge))
	z.sun_t = MWDefs.SUN_NIGHT + 1.0
	steps(z, 0.2)
	var before := ak.charge
	dm.inbuf[MWDefs.REGOLITH] = 8
	steps(z, 3.2)
	check(z.sun == 0.0 and ak.charge < before and dm.produced >= 1, "Mondnacht: Solar liefert nichts, der Akku übernimmt")
	check(z.status(sol)[0].begins_with("Liefert") and not z.status(sol)[1], "Solarmodul nachts: liefert nichts")
	var sh := fresh()
	flatten(sh, 2, 2, 6, 6, MWDefs.T_SCHATTEN)
	var ss := sh.place("solar", 3, 3, 0)
	check(ss.sun_factor == 0.0, "Solarmodul im Kraterschatten liefert nie etwas")
	# Landemodul liefert dauerhaft
	var c := fresh()
	var cx := c.core.x
	flatten(c, cx - 6, c.core.y - 2, 6, 6)
	var cm := c.place("magnet", cx - 2, c.core.y, 0)
	c.sun_t = MWDefs.SUN_NIGHT + 2.0
	cm.inbuf[MWDefs.REGOLITH] = 3
	steps(c, 3.2)
	check(cm.produced == 1, "Landemodul versorgt seine Umgebung auch nachts (12 kW)")


# --- Missionen und Rakete ------------------------------------------------------------------

func _test_missions_and_rocket() -> void:
	print("Missionen und Rakete")
	var x := MWWorld.create(5)
	var fe := x.lager[MWDefs.EISEN]
	for i in 30:
		x._deliver(MWDefs.REGOLITH)
	var ev := x.take_events()
	check(x.mission == 1 and x.is_unlocked("sinter") and x.is_unlocked("glasofen") and x.lager[MWDefs.EISEN] == fe + 20,
		"Mission 1 erfüllt: Sinterofen und Glasofen frei, Nachschub 20 Eisen")
	check(ev.any(func(e): return e["type"] == "mission" and e["index"] == 0), "Ereignis „Mission erfüllt“")
	for i in 25:
		x._deliver(MWDefs.EISEN)
	check(x.mission == 2 and x.is_unlocked("akku"), "Mission 2 erfüllt")
	var prog := x.mission_progress()
	check(prog.size() == 2 and prog[0][0] == "Ziegel" and prog[0][2] == 30, "Fortschritt der Mission 3: Ziegel und Glas")
	# alle Missionen bis zum Heimflug
	var y := fresh()
	y.mission = 0
	y.unlocked.clear()
	for t in MWDefs.START_UNLOCKED:
		y.unlocked[t] = true
	for i in MWDefs.MISSIONS.size() - 1:
		for k in MWDefs.MISSIONS[i]["goal"]:
			for n in int(MWDefs.MISSIONS[i]["goal"][k]):
				y._deliver(int(k))
	check(y.mission == MWDefs.MISSIONS.size() - 1 and y.is_unlocked("rampe") and y.is_unlocked("verfluessiger"),
		"Missionen 1–7 nacheinander, Startrampe frei")
	# Rakete
	var cx := y.core.x
	flatten(y, cx - 6, y.core.y - 6, 6, 4)
	var pad := y.place("rampe", cx - 4, y.core.y - 5, 0)
	check(y._accept(pad, MWDefs.TREIBSTOFF, 0) and not y._accept(pad, MWDefs.WASSER, 0), "Startrampe nimmt nur Treibstoff")
	pad.fuel = MWDefs.ROCKET_FIRST
	y.take_events()
	steps(y, 0.1)
	check(pad.pad_state == 1 and not y._accept(pad, MWDefs.TREIBSTOFF, 0), "voll: Countdown, nimmt nichts mehr")
	steps(y, MWDefs.COUNTDOWN + 0.2)
	var ev2 := y.take_events()
	check(y.launches == 1 and y.mission_done() and ev2.any(func(e): return e["type"] == "launch")
		and ev2.any(func(e): return e["type"] == "complete"), "Start nach dem Countdown: Heimflug erfüllt")
	check(y.rocket_target() == MWDefs.ROCKET_FIRST + MWDefs.ROCKET_STEP, "nächste Rakete braucht mehr Treibstoff")
	steps(y, MWDefs.LAUNCH_TIME + MWDefs.RELOAD_TIME + 0.2)
	check(pad.pad_state == 0 and pad.fuel == 0 and y.take_events().any(func(e): return e["type"] == "rocket_ready"),
		"neue Rakete steht bereit")


# --- Spielstände ---------------------------------------------------------------------------

func _test_save() -> void:
	print("Spielstände")
	_clean_saves()
	var x := fresh(31337)
	var cx := x.core.x
	var cy := x.core.y
	# nur Felder im garantiert freien Umkreis des Landemoduls (Karte wird beim Laden neu erzeugt)
	x.place("bohrer", cx - 4, cy, 0)
	for i in 2:
		x.place("band", cx - 2 + i, cy, 0)
	var so := x.place("sortierer", cx - 3, cy + 3, 1)
	x.set_filter(so, MWDefs.GLAS)
	x.place("mast", cx - 1, cy + 3, 0)
	var ak := x.place("akku", cx + 4, cy + 1, 0)
	ak.charge = 333.0
	x.mission = 3
	x.launches = 2
	steps(x, 5.0)
	check(x.buildings.size() == 7, "Testbasis gebaut (%d Gebäude)" % x.buildings.size())
	var items_before := x.items_on_belts()
	check(MWSave.save_world(2, x, {"drohne": [100.0, 200.0], "zoom": 2, "auswahl": "band"}), "Speichern in Slot 2")
	var slots := MWSave.list_slots()
	check(not slots[0]["exists"] and slots[1]["ok"] and slots[1]["mission"] == 3 and slots[1]["name"].length() == 16,
		"Slot-Liste: Name = Datum und Uhrzeit, Mission")
	check(MWSave.newest_slot() == 2, "neuester Slot")
	var r := MWSave.load_world(2)
	var y: MWWorld = r["world"]
	check(r["ok"] and y.seed_value == 31337 and y.terrain == x.terrain, "Laden: gleiche Karte aus dem Zufallswert")
	check(y.buildings.size() == x.buildings.size() and y.items_on_belts() == items_before and y.mission == 3 and y.launches == 2,
		"Laden: Gebäude, Teile auf Bändern, Mission, Starts")
	var y_so := y.building_at(cx - 3, cy + 3)
	check(y_so.filter == MWDefs.GLAS and y_so.rot == 1 and absf(y.building_at(cx + 4, cy + 1).charge - ak.charge) < 0.06,
		"Laden: Sortierer-Filter, Drehung, Akkuladung")
	check(y.lager == x.lager and y.delivered == x.delivered and y.unlocked.size() == x.unlocked.size(), "Laden: Lager, Geliefert, Freischaltungen")
	check(r["ui"]["zoom"] == 2 and r["ui"]["auswahl"] == "band", "Laden: Drohne, Zoom, Auswahl")
	# Weiter laufen lassen: gleiches Verhalten
	steps(x, 3.0)
	steps(y, 3.0)
	check(x.items_on_belts() == y.items_on_belts() and x.delivered == y.delivered, "geladener Stand läuft genauso weiter")
	# Unbekanntes aus neueren Versionen bleibt erhalten
	var raw := JSON.parse_string(FileAccess.get_file_as_string(MWSave.slot_path(2))) as Dictionary
	raw["version"] = 7
	raw["zukunft"] = {"a": 1}
	raw["welt"]["wetter"] = "klar"
	raw["welt"]["lager"]["titan"] = 12
	raw["welt"]["gebaeude"].append({"typ": "teleporter", "x": 1, "y": 1, "r": 0})
	raw["welt"]["frei"].append("teleporter")
	var f := FileAccess.open(MWSave.slot_path(2), FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var r2 := MWSave.load_world(2)
	check(r2["ok"], "Stand aus neuerer Version lesbar")
	MWSave.save_world(2, r2["world"], r2["ui"], r2["meta"])
	var raw2 := JSON.parse_string(FileAccess.get_file_as_string(MWSave.slot_path(2))) as Dictionary
	check(int(raw2["version"]) == 7 and raw2.has("zukunft") and raw2["welt"]["wetter"] == "klar" and int(raw2["welt"]["lager"]["titan"]) == 12,
		"Unbekanntes bleibt erhalten, neuere Version bleibt stehen")
	check(raw2["welt"]["gebaeude"].any(func(e): return e["typ"] == "teleporter") and raw2["welt"]["frei"].has("teleporter"),
		"unbekannte Gebäude und Freischaltungen bleiben erhalten")
	# Kaputte Datei
	var fb := FileAccess.open(MWSave.slot_path(3), FileAccess.WRITE)
	fb.store_string("{kaputt")
	fb.close()
	var r3 := MWSave.load_world(3)
	check(not r3["ok"] and r3["kaputt"] and FileAccess.file_exists(MWSave.slot_path(3) + ".kaputt") and MWSave.list_slots()[2]["name"] == "Unlesbar",
		"unlesbarer Stand: leise übergangen, Kopie .kaputt, „Unlesbar“")
	# Falsche Datentypen
	var bad := {"version": 1, "welt": {"seed": "x", "mission": -5, "lager": {"eisen": "viel"}, "gebaeude": [{"typ": "band", "x": 9999, "y": 0}, 5]}}
	var fw := FileAccess.open(MWSave.slot_path(1), FileAccess.WRITE)
	fw.store_string(JSON.stringify(bad))
	fw.close()
	var r4 := MWSave.load_world(1)
	var bw: MWWorld = r4["world"]
	check(r4["ok"] and bw.mission == 0 and bw.lager[MWDefs.EISEN] == 0 and bw.buildings.size() == 1, "falsche Datentypen werden abgefangen")
	MWSave.delete_slot(1)
	check(not MWSave.exists(1), "Slot löschen")
	_clean_saves()


# --- Echte Spielszene ------------------------------------------------------------------------

func _test_scene() -> void:
	print("Spielszene")
	_clean_saves()
	var sc: Node = load("res://games/mondwerk/mondwerk.tscn").instantiate()
	root.add_child(sc)
	await process_frame
	await process_frame
	check(sc.state == sc.State.TITLE and sc.title_menu.items.has("Neues Spiel") and not sc.title_menu.items.has("Weiterspielen"),
		"Titelbild ohne Spielstand: kein „Weiterspielen“")
	sc._new_game(1)
	await process_frame
	check(sc.state == sc.State.PLAY and MWSave.exists(1) and sc.hud.visible, "Neues Spiel: sofort in Slot 1 gespeichert")
	var w0: MWWorld = sc.world
	await physics_frame
	var t0 := w0.tick
	for i in 10:
		await physics_frame
	check(w0.tick - t0 == 10, "genau ein Takt je Physiktakt (%d in 10)" % (w0.tick - t0))
	check(not sc.render.is_physics_interpolated() and not sc.cam.is_physics_interpolated(), "Darstellung und Kamera ohne Physik-Interpolation")
	# v0.18.1: auf dem Deck blieben Gebäude aus einem 2D-MultiMesh mit eigenem Shader unsichtbar →
	# die Darstellung nutzt nur normales Canvas-Zeichnen
	var risky := 0
	var stack: Array[Node] = [sc.render]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd is MultiMeshInstance2D or (nd is CanvasItem and (nd as CanvasItem).material is ShaderMaterial):
			risky += 1
		stack.append_array(nd.get_children())
	check(risky == 0, "Darstellung ohne MultiMesh und ohne eigene Shader")
	# Bänder ziehen per Eingabe: Band wählen, A halten, Drohne bewegen
	sc.auto_step = false
	var cx: int = w0.core.x
	var cy: int = w0.core.y
	# nur Felder im garantiert freien Umkreis des Landemoduls (die Karte entsteht beim Laden neu)
	sc.input_block = 0.0
	sc.sel = sc.bar.find("band")
	sc.rot = 0
	sc.drone = Vector2(cx - 4 + 0.5, cy + 0.5) * 16.0
	Input.action_press("mw_build")
	await process_frame
	await process_frame
	for i in 3:
		sc.drone += Vector2(16.0, 0.0)
		await process_frame
	Input.action_release("mw_build")
	await process_frame
	var all_east := true
	for i in 4:
		var b: MWBuilding = w0.building_at(cx - 4 + i, cy)
		if b == null or b.type != "band" or b.rot != 0:
			all_east = false
	check(all_east, "A gehalten und fliegen: Bandstrecke in Flugrichtung")
	await process_frame
	check(sc.render._chunks.any(func(c): return not c._list.is_empty()) or sc.render._anim_chunks.any(func(c): return not c._list.is_empty()),
		"gebaute Bänder liegen in den Zeichenabschnitten")
	sc.sel = sc.bar.find("bohrer")
	sc.rot = 1
	await process_frame
	check(sc.hud._sel_name.text.contains("Ausgabe nach unten"), "Bauleiste nennt die Ausgaberichtung („%s“)" % sc.hud._sel_name.text)
	sc.sel = sc.bar.find("band")
	sc.rot = 0
	await process_frame
	check(sc.hud._sel_name.text.contains("läuft nach rechts"), "Bauleiste nennt die Laufrichtung des Bands")
	# Abreißen per X
	Input.action_press("mw_demolish")
	await process_frame
	Input.action_release("mw_demolish")
	await process_frame
	check(w0.building_at(cx - 1, cy) == null, "X reißt ab")
	# Info-Fenster
	sc.sel = -1
	sc.drone = Vector2(cx - 3 + 0.5, cy + 0.5) * 16.0
	Input.action_press("mw_build")
	await process_frame
	Input.action_release("mw_build")
	await process_frame
	check(sc.info.visible and sc.info.building != null and sc.info.building.type == "band", "A ohne Auswahl: Info-Fenster")
	Input.action_press("mw_clear")
	await process_frame
	Input.action_release("mw_clear")
	await process_frame
	check(not sc.info.visible, "B schließt das Info-Fenster")
	# Pause und Missionen
	sc._pause()
	await process_frame
	check(sc.state == sc.State.PAUSE and sc.pause_menu.visible, "Pause")
	sc._on_pause_chosen(1)
	await process_frame
	check(sc.state == sc.State.MISSIONS and sc.missions.visible, "Missionen aus der Pause")
	sc.missions.close()
	sc.state = sc.State.PLAY
	# Zurück zum Titel speichert, Titel zeigt „Weiterspielen“
	sc._on_pause_chosen(3)
	await process_frame
	check(sc.state == sc.State.TITLE and sc.title_menu.items[0] == "Weiterspielen", "Zurück zum Titelbild: gespeichert, „Weiterspielen“")
	sc._load_slot(1)
	await process_frame
	check(sc.state == sc.State.PLAY and sc.world.building_at(cx - 4, cy) != null, "Weiterspielen lädt den Stand mit der Bandstrecke")
	# Ein paar Bilder mit allen Fenstern ohne Fehler
	sc.auto_step = true
	sc.missions.open()
	sc.state = sc.State.MISSIONS
	for i in 3:
		await process_frame
	sc.missions.close()
	sc.state = sc.State.PLAY
	sc.queue_free()
	await process_frame
	_clean_saves()


# --- Bot: vom Start bis zum Raketenstart -------------------------------------------------------

func _test_bot() -> void:
	print("Bot spielt bis zum ersten Raketenstart")
	var bot := MWBotRun.new()
	var res := bot.play(98765)
	print("    ", res["text"])
	check(res["ok"], "Bot schafft alle Missionen bis zum Start mit echten Kosten und Strom")
	check(float(res["time"]) < 75.0 * 60.0, "Spielzeit des Bots bis zum Start unter 75 min (%s)" % MWBotRun.fmt(float(res["time"])))
	var ticks: PackedInt64Array = res["ticks"]
	if ticks.size() > 100:
		var arr := Array(ticks)
		arr.sort()
		var avg := 0.0
		for v in arr:
			avg += v
		avg /= arr.size()
		var p99: int = arr[int(arr.size() * 0.99)]
		print("    Rechenzeit je Takt am Ende (%d Gebäude, %d Teile auf Bändern): Ø %.0f µs, 99. Perzentil %d µs" % [
			bot.w.buildings.size(), bot.w.items_on_belts(), avg, p99])
		check(avg < 2500.0, "Rechenzeit je Takt mit großer Basis Ø unter 2,5 ms")


# --- Klänge ----------------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var names := ["mw_menu_move", "mw_menu_accept", "mw_menu_back", "mw_build", "mw_demolish", "mw_rotate", "mw_error",
		"mw_mission", "mw_countdown", "mw_launch", "mw_night", "mw_day", "music_mondwerk"]
	var ok := true
	for n in names:
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			ok = false
			print("    fehlt: ", n)
	check(ok, "alle Klänge und die Musik vorhanden")
	var src := FileAccess.get_file_as_string("res://games/mondwerk/mondwerk.gd")
	var used := RegEx.create_from_string("\"(mw_[a-z_]+)\"").search_all(src)
	var all_used := true
	for m in used:
		var n := m.get_string(1)
		if n.begins_with("mw_") and not InputMap.has_action(n) and not names.has(n) and not n.begins_with("mw_nudge"):
			if not ResourceLoader.exists("res://audio/%s.wav" % n):
				all_used = false
				print("    Klang fehlt: ", n)
	check(all_used, "jeder im Spiel benutzte Klang existiert")


# =============================================================================================
# Bot
# =============================================================================================

class MWBotRun:
	extends RefCounted
	var w: MWWorld
	var t_sim := 0.0
	var ticks := PackedInt64Array()
	var measure := false

	static func fmt(t: float) -> String:
		return "%d:%02d" % [int(t) / 60, int(t) % 60]

	func play(seed_v: int) -> Dictionary:
		w = MWWorld.create(seed_v)
		var times: Array[String] = []
		var core := w.core
		var ok := false
		var text := ""
		# Mission 1
		var d1 := place_near("bohrer", Vector2i(core.x - 5, core.y), 0)
		route_into(d1, core)
		ensure_power(d1)
		if not run_until(func(): return w.mission >= 1, 300):
			return _res(false, "M1 nicht geschafft", times)
		times.append("M1 %s" % fmt(t_sim))
		# Mission 2
		var m := place_near("magnet", Vector2i(core.x - 1, core.y + 5), 0)
		ensure_power(m)
		route_into(m, core)
		for i in 2:
			var d := place_near("bohrer", Vector2i(m.x - 4, m.y - 1 + i * 3), 0)
			ensure_power(d)
			route_into(d, m)
		solars(Vector2i(core.x + 2, core.y - 6), 2)
		if not run_until(func(): return w.mission >= 2, 900):
			return _res(false, "M2 nicht geschafft", times)
		times.append("M2 %s" % fmt(t_sim))
		# Mission 3
		for type in ["sinter", "glasofen"]:
			var o := place_near(type, Vector2i(core.x + 6, core.y + (-1 if type == "sinter" else 4)), 2)
			ensure_power(o)
			route_into(o, core)
			var d := place_near("bohrer", Vector2i(o.x + 4, o.y), 2)
			ensure_power(d)
			route_into(d, o)
		solars(Vector2i(core.x + 2, core.y - 6), 3)
		akkus(Vector2i(core.x - 3, core.y - 4), 2)
		if not run_until(func(): return w.mission >= 3, 1200):
			return _res(false, "M3 nicht geschafft", times)
		times.append("M3 %s" % fmt(t_sim))
		# Mission 4
		var di := ilmenite_drill(core)
		if di == null:
			return _res(false, "kein Platz für den Ilmenit-Bohrer", times)
		ensure_power(di)
		solars(Vector2i(core.x - 6, core.y - 8), 2)
		if not run_until(func(): return w.mission >= 4, 1200):
			return _res(false, "M4 nicht geschafft", times)
		times.append("M4 %s" % fmt(t_sim))
		# Mission 5
		var rim := Vector2i(int(MWGen.CRATER.x - MWGen.CRATER_RIM - 3), int(MWGen.CRATER.y))
		solars(rim + Vector2i(-2, -6), 4)
		akkus(rim + Vector2i(-3, 3), 3)
		var chain_a := ice_chain(["schmelze"], 4)
		if chain_a.is_empty():
			return _res(false, "kein Platz für Eiskette A", times)
		route_into(chain_a[-1], core)
		if not run_until(func(): return w.mission >= 5, 1500):
			return _res(false, "M5 nicht geschafft", times)
		times.append("M5 %s" % fmt(t_sim))
		# Mission 6
		solars(rim + Vector2i(-2, -12), 4)
		akkus(rim + Vector2i(-3, 6), 2)
		var chain_b := ice_chain(["schmelze", "elektrolyse"], 6)
		if chain_b.is_empty():
			return _res(false, "kein Platz für Eiskette B", times)
		route_into(chain_b[-1], core)
		if not run_until(func(): return w.mission >= 6, 1500):
			return _res(false, "M6 nicht geschafft", times)
		times.append("M6 %s" % fmt(t_sim))
		# Mission 7
		var m2 := place_near("magnet", Vector2i(core.x - 10, core.y + 8), 0)
		ensure_power(m2)
		route_into(m2, core)
		for i in 2:
			var d := place_near("bohrer", Vector2i(m2.x - 4, m2.y - 1 + i * 3), 0)
			ensure_power(d)
			route_into(d, m2)
		var ws := place_near("werkstatt", Vector2i(core.x - 2, core.y - 9), 0)
		ensure_power(ws)
		route_into(ws, core)
		var m3 := place_near("magnet", Vector2i(ws.x - 6, ws.y - 1), 0)
		ensure_power(m3)
		route_into(m3, ws)
		for i in 2:
			var d := place_near("bohrer", Vector2i(m3.x - 4, m3.y - 2 + i * 3), 0)
			ensure_power(d)
			route_into(d, m3)
		var go := place_near("glasofen", Vector2i(ws.x, ws.y - 7), 1)
		ensure_power(go)
		route_into(go, ws)
		var dg := place_near("bohrer", Vector2i(go.x, go.y - 4), 1)
		ensure_power(dg)
		route_into(dg, go)
		solars(Vector2i(core.x + 8, core.y - 12), 6)
		akkus(Vector2i(core.x + 8, core.y - 3), 3)
		if not run_until(func(): return w.mission >= 7, 2400):
			return _res(false, "M7 nicht geschafft", times)
		times.append("M7 %s" % fmt(t_sim))
		# Mission 8
		solars(rim + Vector2i(-2, 10), 6)
		akkus(rim + Vector2i(-6, 0), 4)
		var chain_c := ice_chain(["schmelze", "elektrolyse", "verfluessiger", "rampe"], 12)
		if chain_c.is_empty():
			return _res(false, "kein Platz für Treibstoffkette", times)
		if not run_until(func(): return w.launches >= 1, 2400):
			return _res(false, "M8 nicht geschafft", times)
		times.append("Start %s" % fmt(t_sim))
		# Rechenzeit mit der fertigen Basis messen
		measure = true
		run(30.0)
		measure = false
		return _res(true, "", times)

	func _res(ok: bool, text: String, times: Array[String]) -> Dictionary:
		return {"ok": ok, "text": (text + " – " if text != "" else "") + ", ".join(times), "time": t_sim, "ticks": ticks}

	func run(sec: float) -> void:
		var n := int(sec * 90.0)
		for i in n:
			if measure:
				var t0 := Time.get_ticks_usec()
				w.step(1.0 / 90.0)
				ticks.append(Time.get_ticks_usec() - t0)
			else:
				w.step(1.0 / 90.0)
		t_sim += n / 90.0
		w.take_events()

	func run_until(pred: Callable, max_sec: float) -> bool:
		var t0 := t_sim
		while t_sim - t0 < max_sec:
			if pred.call():
				return true
			run(1.0)
		return pred.call()

	func place_wait(type: String, x: int, y: int, r: int) -> MWBuilding:
		for i in 600:
			var err := w.can_place(type, x, y, r)
			if err == "":
				return w.place(type, x, y, r)
			if not err.begins_with("Zu wenig"):
				return null
			run(1.0)
		return null

	func is_free(x: int, y: int, s: int, allow_hang := false) -> bool:
		for yy in range(y, y + s):
			for xx in range(x, x + s):
				if not w.in_map(xx, yy) or w.occ[yy * MWWorld.W + xx] != 0:
					return false
				var t := w.terrain_at(xx, yy)
				if t == MWDefs.T_FELS or (t == MWDefs.T_HANG and not allow_hang):
					return false
		return true

	func count_t(x: int, y: int, s: int, t: int) -> int:
		var n := 0
		for yy in range(y, y + s):
			for xx in range(x, x + s):
				if w.terrain_at(xx, yy) == t:
					n += 1
		return n

	func place_near(type: String, p: Vector2i, r: int) -> MWBuilding:
		var s := MWDefs.size_of(type)
		for rad in 22:
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					if maxi(absi(dx), absi(dy)) != rad:
						continue
					var x := p.x + dx
					var y := p.y + dy
					if not is_free(x - 1, y - 1, s + 2):
						continue
					if count_t(x, y, s, MWDefs.T_EIS) > 0 or count_t(x, y, s, MWDefs.T_ILMENIT) > 0:
						continue
					var b := place_wait(type, x, y, r)
					if b != null:
						return b
		return null

	## Bohrer auf Ilmenit, dessen Ausgang sich bis zum Landemodul führen lässt (sonst nächster Platz)
	func ilmenite_drill(core: MWBuilding) -> MWBuilding:
		var cands: Array = []
		var near := core.center()
		for y in range(int(near.y) - 30, int(near.y) + 30):
			for x in range(int(near.x) - 30, int(near.x) + 30):
				if not is_free(x, y, 2):
					continue
				var n := count_t(x, y, 2, MWDefs.T_ILMENIT)
				if n > 0:
					cands.append([n * 10.0 - Vector2(x, y).distance_to(near) * 0.1, Vector2i(x, y)])
		cands.sort_custom(func(a, b): return a[0] > b[0])
		for c in cands.slice(0, 12):
			var p: Vector2i = c[1]
			var first := dir_toward(p, near)
			for k in 4:
				var r := (first + k) % 4
				var b := place_wait("bohrer", p.x, p.y, r)
				if b == null:
					break
				if route_into(b, core):
					return b
				w.demolish(p.x, p.y)
		return null

	func best_ilmenite(near: Vector2, maxr: int) -> Vector2i:
		var best := Vector2i(-1, -1)
		var bs := -1.0
		for y in range(int(near.y) - maxr, int(near.y) + maxr):
			for x in range(int(near.x) - maxr, int(near.x) + maxr):
				if not is_free(x, y, 2):
					continue
				var n := count_t(x, y, 2, MWDefs.T_ILMENIT)
				var sc := n * 10.0 - Vector2(x, y).distance_to(near) * 0.1
				if n > 0 and sc > bs:
					bs = sc
					best = Vector2i(x, y)
		return best

	func dir_toward(p: Vector2i, target: Vector2) -> int:
		var d := target - Vector2(p)
		if absf(d.x) > absf(d.y):
			return 0 if d.x > 0 else 2
		return 1 if d.y > 0 else 3

	func route_into(src: MWBuilding, dst: MWBuilding) -> bool:
		if src == null or dst == null:
			return false
		for k in src.size:
			var ft := w._front_tile(src, k)
			if dst.contains(ft.x, ft.y):
				return true
		var prev := {}
		var q: Array[Vector2i] = []
		for k in src.size:
			var ft := w._front_tile(src, k)
			if is_free(ft.x, ft.y, 1, true):
				prev[ft] = ft
				q.append(ft)
		var goal := Vector2i(-1, -1)
		var goal_dir := 0
		var qi := 0
		while qi < q.size() and goal.x < 0:
			var c := q[qi]
			qi += 1
			for di in 4:
				var n := c + MWDefs.DIRS[di]
				if dst.contains(n.x, n.y):
					goal = c
					goal_dir = di
					break
			if goal.x >= 0:
				break
			for di in 4:
				var n := c + MWDefs.DIRS[di]
				if prev.has(n) or not is_free(n.x, n.y, 1, true):
					continue
				prev[n] = c
				q.append(n)
		if goal.x < 0:
			return false
		var path: Array[Vector2i] = [goal]
		while prev[path[0]] != path[0]:
			path.insert(0, prev[path[0]])
		for i in path.size():
			var r := goal_dir if i == path.size() - 1 else MWDefs.DIRS.find(path[i + 1] - path[i])
			place_wait("band", path[i].x, path[i].y, r)
		return true

	func covers(mx: int, my: int, b: MWBuilding) -> bool:
		var a := MWDefs.POLE_AREA
		return b.x <= mx + a and b.x + b.size - 1 >= mx - a and b.y <= my + a and b.y + b.size - 1 >= my - a

	func ensure_power(b: MWBuilding) -> void:
		if b == null:
			return
		w._rebuild_power()
		if b.net >= 0:
			return
		var best: MWBuilding = null
		var bd := INF
		for n: MWBuilding in w.buildings.values():
			if n.kind == MWDefs.K_POLE or n.kind == MWDefs.K_CORE:
				var d := n.center().distance_to(b.center())
				if d < bd:
					bd = d
					best = n
		var cur := best.center()
		var cur_core := best.kind == MWDefs.K_CORE
		for guard in 30:
			var fin := Vector2i(-1, -1)
			var fd := INF
			for y in range(b.y - 3, b.y + b.size + 3):
				for x in range(b.x - 3, b.x + b.size + 3):
					if not is_free(x, y, 1, true) or not covers(x, y, b):
						continue
					var c := Vector2(x + 0.5, y + 0.5)
					var lim := MWDefs.POLE_LINK + (1.0 if cur_core else 0.0)
					var dd := c.distance_to(cur)
					if dd <= lim - 0.01 and dd < fd:
						fd = dd
						fin = Vector2i(x, y)
			if fin.x >= 0:
				place_wait("mast", fin.x, fin.y, 0)
				w._rebuild_power()
				return
			var target := cur + (b.center() - cur).normalized() * 8.0
			var placed := false
			for rad in 3:
				for dy in range(-rad, rad + 1):
					for dx in range(-rad, rad + 1):
						var x := int(target.x) + dx
						var y := int(target.y) + dy
						if placed or not is_free(x, y, 1, true):
							continue
						if Vector2(x + 0.5, y + 0.5).distance_to(cur) <= MWDefs.POLE_LINK - 0.01:
							place_wait("mast", x, y, 0)
							cur = Vector2(x + 0.5, y + 0.5)
							cur_core = false
							placed = true
			if not placed:
				return

	func solars(anchor: Vector2i, n: int) -> void:
		var done := 0
		for rad in 16:
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					if done >= n or maxi(absi(dx), absi(dy)) != rad:
						continue
					var x := anchor.x + dx
					var y := anchor.y + dy
					if not is_free(x, y, 2) or count_t(x, y, 2, MWDefs.T_SCHATTEN) + count_t(x, y, 2, MWDefs.T_EIS) > 0:
						continue
					if not is_free(x - 1, y - 1, 4, true):
						continue
					var b := place_wait("solar", x, y, 0)
					if b != null:
						ensure_power(b)
						done += 1

	func akkus(anchor: Vector2i, n: int) -> void:
		var done := 0
		for rad in 12:
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					if done >= n or maxi(absi(dx), absi(dy)) != rad:
						continue
					var x := anchor.x + dx
					var y := anchor.y + dy
					if not is_free(x - 1, y - 1, 3):
						continue
					var b := place_wait("akku", x, y, 0)
					if b != null:
						ensure_power(b)
						done += 1

	func ice_chain(types: Array, min_ice: int) -> Array[MWBuilding]:
		var c := MWGen.CRATER
		var cands: Array = []
		for y in range(int(c.y - MWGen.CRATER_FLOOR), int(c.y + MWGen.CRATER_FLOOR)):
			for x in range(int(c.x - MWGen.CRATER_FLOOR), int(c.x + MWGen.CRATER_FLOOR)):
				var ice := count_t(x, y, 2, MWDefs.T_EIS)
				if ice * 4 < min_ice:
					continue
				var ok := is_free(x, y, 2)
				var cx := x + 2
				for t in types:
					var s := MWDefs.size_of(t)
					var oy := y - (1 if s == 3 else 0)
					if not is_free(cx, oy, s):
						ok = false
						break
					cx += s
				if not ok or not is_free(cx, y, 1, true):
					continue
				cands.append([ice, Vector2i(x, y)])
		if cands.is_empty():
			return []
		cands.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1].x < b[1].x))
		var p: Vector2i = cands[0][1]
		var out: Array[MWBuilding] = []
		var d := place_wait("eisbohrer", p.x, p.y, 0)
		if d == null:
			return []
		ensure_power(d)
		out.append(d)
		var cx2 := p.x + 2
		for t in types:
			var s := MWDefs.size_of(t)
			var oy := p.y - (1 if s == 3 else 0)
			var b := place_wait(t, cx2, oy, 0)
			if b == null:
				return []
			if b.kind != MWDefs.K_PAD:
				ensure_power(b)
			out.append(b)
			cx2 += s
		return out
