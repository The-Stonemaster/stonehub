extends SceneTree
## Tests für Steingott (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_steingott.gd
## Daten, Meldungen und Bilder (mit Animationsbildern), Weltgenerator (640 × 400 Felder), Wegsuche im
## Hintergrund und Zusammenhang (Läufe), Wachstum und Zeitalter, Wahrzeichen,
## Ausbreitung, Bahnen/Seewege/Flugrouten mit Fahrzeugen und Handel, Diplomatie, Kriege mit Eroberung
## und Untergang, Sonderregeln (Unterwasserstädte, Panzerzug, Truppentransport, Tarnung), alle
## Götterwerkzeuge, Spielstände (versionsübergreifend, Weltgröße), Geländeshader und Kartentexturen,
## echte Spielszene mit Laden im Hintergrund, Zoom zum Zeiger und Tastendrücken, Klänge und die
## Rechenzeit eines Weltkriegs.

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	SGSave.dir = "user://steingott_test"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SGSave.dir))
	_clean_saves()
	_test_data()
	_test_art()
	_test_gen()
	_test_nav()
	_test_economy()
	_test_routes()
	_test_war()
	_test_special_units()
	_test_tools()
	_test_save()
	await _test_scene()
	_test_sounds()
	_test_performance()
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
	for i in range(1, SGSave.SLOTS + 1):
		SGSave.delete_slot(i)
		for ext in [".kaputt", ".tmp"]:
			var p := ProjectSettings.globalize_path(SGSave.slot_path(i) + ext)
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)


func run(w: SGWorld, sec: float) -> void:
	for i in int(sec * 90.0):
		w.step(1.0 / 90.0)
	w.sfx.clear()


## Leere Welt ohne Völker, Wegsuche sofort (deterministisch)
func blank(seed_v := 777) -> SGWorld:
	var w := SGWorld.create(seed_v, false)
	w.nav.sync = true
	w.nav.finish()
	return w


## Ebene Wiese in einem Rechteck (Höhe 120), Rand bleibt wie er ist
func flatten(w: SGWorld, r: Rect2i, h := 120) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			w.heights[y * SGDefs.W + x] = h
			w.forest[y * SGDefs.W + x] = 0
			w.moist[y * SGDefs.W + x] = 160
	w._terrain_changed(r)


## Meldungen einer Art (Schlüssel aus SGDefs.EV) oder mit einem Textstück
func count_events(w: SGWorld, needle: String) -> int:
	var n := 0
	var key := SGDefs.EV.has(needle)
	for e in w.events:
		if (key and str(e.get("k", "")) == needle) or (not key and str(e["text"]).contains(needle)):
			n += 1
	return n


func wait_until(cond: Callable, max_ms := 30000) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > max_ms:
			return false
		await process_frame
	return true


# --- Daten ---------------------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	var keys := {}
	var ok := true
	for i in SGDefs.unit_count():
		var k := SGDefs.u_key(i)
		if keys.has(k) or SGDefs.UNITS[i].size() != SGDefs.UNIT_FIELDS.size():
			ok = false
		keys[k] = true
		if SGDefs.u_hp(i) <= 0.0 or SGDefs.u_speed(i) <= 0.0 or SGDefs.u_cost(i) <= 0:
			ok = false
		if SGDefs.u_carry(i) > 0 and SGDefs.u_carry_type(i) < 0:
			ok = false
	check(ok, "Einheiten: eindeutige Namen, vollständige Werte, Ladung verweist auf eine Einheit")
	for k in SGDefs.KIND_COUNT:
		var first := SGDefs.units_for(k, 0)
		check(not first.is_empty(), "%s hat von Anfang an eine Einheit" % SGDefs.KIND_NAMES[k])
		var all := SGDefs.units_for(k, 4)
		check(all.size() >= 5, "%s hat mindestens fünf Einheiten (%d)" % [SGDefs.KIND_NAMES[k], all.size()])
		check(SGDefs.STAGE_NAMES[k].size() == SGDefs.STAGES, "%s: fünf Zeitalter benannt" % SGDefs.KIND_NAMES[k])
	var water_land := 0
	var water_air := 0
	for i in SGDefs.units_for(SGDefs.K_WATER, 4):
		if SGDefs.u_domain(i) == SGDefs.D_LAND:
			water_land += 1
		if SGDefs.u_domain(i) == SGDefs.D_AIR:
			water_air += 1
	check(water_land == 0 and water_air == 0, "Tiefenreich: nur Meerestiere (an Land schwach)")
	var kraken := SGDefs.unit_id("kraken")
	check(kraken >= 0 and SGDefs.u_siege(kraken) >= 2.5 and (SGDefs.u_hits(kraken) & SGDefs.HIT_L) != 0, "Kraken belagert Küsten")
	var domains := {}
	for i in SGDefs.units_for(SGDefs.K_MODERN, 4):
		domains[SGDefs.u_domain(i)] = true
	check(domains.size() == 4, "Moderne Nation: Land, See, Luft und Unterwasser")
	var steam_air := 0
	for i in SGDefs.units_for(SGDefs.K_STEAM, 4):
		if SGDefs.u_domain(i) == SGDefs.D_AIR:
			steam_air += 1
	check(steam_air >= 3, "Messingbund: Luftschiffe als Rückgrat (%d Arten)" % steam_air)
	check(SGDefs.unit_id("panzerzug") >= 0 and (SGDefs.u_flags(SGDefs.unit_id("panzerzug")) & SGDefs.F_RAIL) != 0, "Panzerzug fährt auf Schienen")
	var inc := true
	for i in range(1, SGDefs.STAGES):
		if SGDefs.STAGE_COST[i] <= SGDefs.STAGE_COST[i - 1]:
			inc = false
	check(inc, "Kosten der Zeitalter steigen")
	check(SGDefs.TOOL_NAMES.size() == SGDefs.TOOL_COUNT and SGDefs.TOOL_HELP.size() == SGDefs.TOOL_COUNT, "11 Werkzeuge mit Namen und Hilfe")
	# Meldungen: jede angeforderte Art gibt es, jede Abwandlung setzt ihre Platzhalter ein
	var src := FileAccess.get_file_as_string("res://games/steingott/sg_world.gd")
	var rx := RegEx.new()
	rx.compile("(?:say|ev)\\(\"([a-z_]+)\"")
	var unknown: Array[String] = []
	for m in rx.search_all(src):
		if not SGDefs.EV.has(m.get_string(1)):
			unknown.append(m.get_string(1))
	rx.compile("destroy_city\\([a-z]+, \"([a-z_]+)\"(?: if [a-z]+ else \"([a-z_]+)\")?")
	for m in rx.search_all(src):
		for g in [1, 2]:
			var k := m.get_string(g)
			if k != "" and not SGDefs.EV.has(k):
				unknown.append(k)
	check(unknown.is_empty(), "alle Meldungsarten vorhanden %s" % str(unknown))
	var filled := true
	var variants := 0
	for k: String in SGDefs.EV:
		var list: Array = SGDefs.EV[k]
		if list.is_empty():
			filled = false
		for v: String in list:
			variants += 1
			var t := v.format({"a": "Reich A", "b": "Reich B", "c": "Stadt", "s": "Zeitalter", "n": 3})
			if t.contains("{") or t.contains("}"):
				filled = false
	check(filled and variants >= 60, "Meldungen mit Abwandlungen, alle Platzhalter gefüllt (%d)" % variants)
	var names_ok := true
	for k in SGDefs.KIND_COUNT:
		for pat: String in SGDefs.FACTION_NAMES[k]:
			if not pat.contains("%s"):
				names_ok = false
		if SGDefs.KIND_DESC[k].length() < 80 or SGDefs.WONDER_NAMES[k] == "":
			names_ok = false
	check(names_ok, "Reichsnamen mit Hauptstadt, ausführliche Beschreibungen, Wahrzeichen je Art")
	check(SGDefs.terrain_of(50, 100, 0.2, false) == SGDefs.T_DEEP and SGDefs.terrain_of(200, 100, 0.2, false) == SGDefs.T_MOUNTAIN
		and SGDefs.terrain_of(120, 100, 0.2, true) == SGDefs.T_FOREST and SGDefs.terrain_of(120, 30, 0.2, false) == SGDefs.T_DESERT,
		"Geländeart aus Höhe, Feuchte und Wald")


func _test_art() -> void:
	print("Bilder")
	SGArt.ensure()
	var missing: Array[String] = []
	for i in SGDefs.unit_count():
		if not SGArt.SPR.has(SGArt.unit_sprite(i)):
			missing.append(SGDefs.u_key(i))
	for k in SGDefs.KIND_COUNT:
		for r in 3:
			if str(SGDefs.VEHICLES[k][r][0]) != "" and not SGArt.SPR.has(SGArt.vehicle_sprite(k, r)):
				missing.append("fahrzeug %d/%d" % [k, r])
		for b in ["haus_%d", "turm_%d", "fabrik_%d", "wunder_%d"]:
			if not SGArt.SPR.has(b % k):
				missing.append(b % k)
	check(missing.is_empty(), "jede Einheit, jedes Fahrzeug, jedes Gebäude hat ein Bild %s" % str(missing))
	var t0 := Time.get_ticks_usec()
	var at := SGArt.bake(Color8(10, 200, 90))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var tex: Texture2D = at["tex"]
	check(tex != null and tex.get_width() > 200, "Atlas gebacken (%d × %d, %.1f ms)" % [tex.get_width(), tex.get_height(), ms])
	var img := tex.get_image()
	var r: Rect2 = at["rects"]["panzer"][0]
	var corner := img.get_pixel(int(r.position.x), int(r.position.y))
	var edge := false
	for x in range(int(r.position.x), int(r.end.x)):
		for y in range(int(r.position.y), int(r.end.y)):
			if img.get_pixel(x, y).is_equal_approx(SGArt.OUTLINE):
				edge = true
	check(corner.a == 0.0 and edge, "Bilder haben einen Rand und einen Umriss")
	var same := SGArt.bake(Color8(10, 200, 90))
	check(same["tex"] == at["tex"], "gleiche Farbe: Atlas aus dem Zwischenspeicher")
	# zwei Animationsbilder: Propeller, Beine, Flügel, Ketten unterscheiden sich, Gebäude nicht
	var moving := 0
	for n: String in ["jaeger", "dampflaeufer", "drache", "panzer", "rochen", "kraken", "titan", "fahne"]:
		var rr: Array = at["rects"][n]
		if img.get_region(Rect2i(rr[0])).get_data() != img.get_region(Rect2i(rr[1])).get_data():
			moving += 1
	check(moving == 8, "Animationsbilder unterscheiden sich (%d von 8)" % moving)
	var hr: Array = at["rects"]["haus_2"]
	check(img.get_region(Rect2i(hr[0])).get_data() == img.get_region(Rect2i(hr[1])).get_data(), "ruhende Bilder bleiben gleich")
	# Licht von oben links: oberste Reihe eines Bildes heller als die unterste
	var lit := SGArt.bake_image(Color8(120, 120, 120))
	var limg: Image = lit["img"]
	var pr: Rect2 = lit["rects"]["panzerwagen"][0]
	var top_c := limg.get_pixel(int(pr.position.x) + 5, int(pr.position.y) + 1)
	var bot_c := limg.get_pixel(int(pr.position.x) + 5, int(pr.end.y) - 2)
	check(top_c.v > bot_c.v, "Kanten oben hell, unten dunkel (%.2f / %.2f)" % [top_c.v, bot_c.v])
	check(SGArt.wagon_sprite(SGDefs.K_STEAM) != "" and SGArt.SPR.has(SGArt.wagon_sprite(SGDefs.K_STEAM)), "Züge haben Wagen")


# --- Welt ----------------------------------------------------------------------------------------

func _test_gen() -> void:
	print("Weltgenerator")
	for s in [1, 42, 9001, 123456]:
		var w := SGWorld.create(s)
		w.nav.finish()
		var land := 0
		var mount := 0
		var forest := 0
		var snow := 0
		for t in w.terrain:
			if not SGDefs.is_water(t):
				land += 1
			if t == SGDefs.T_MOUNTAIN:
				mount += 1
			if t == SGDefs.T_FOREST:
				forest += 1
			if t == SGDefs.T_SNOW:
				snow += 1
		var share := float(land) / w.terrain.size()
		check(share > 0.3 and share < 0.58, "Welt %d: Landanteil %.0f %%" % [s, share * 100.0])
		check(mount > 200 and forest > 1000 and snow > 50, "Welt %d: Gebirge, Wald und Schnee (%d/%d/%d)" % [s, mount, forest, snow])
		var edge_water := true
		for x in SGDefs.W:
			if not SGDefs.is_water(w.t_at(x, 0)) or not SGDefs.is_water(w.t_at(x, SGDefs.H - 1)):
				edge_water = false
		check(edge_water, "Welt %d: am Kartenrand Meer" % s)
		check(w.factions.size() == SGDefs.KIND_COUNT + SGWorld.START_EXTRA, "Welt %d: %d Völker gesetzt" % [s, w.factions.size()])
		var good := true
		var far := true
		for c: SGWorld.City in w.cities.values():
			var f := w.factions[c.fac]
			if w.home_score(f.kind, c.x, c.y) <= 0:
				good = false
			if (f.kind == SGDefs.K_WATER) != c.water:
				good = false
			for d: SGWorld.City in w.cities.values():
				if d != c and d.center().distance_to(c.center()) < 30.0:
					far = false
		check(good, "Welt %d: Hauptstädte auf passendem Grund (Tiefenreich unter Wasser)" % s)
		check(far, "Welt %d: Hauptstädte weit auseinander" % s)
		w.release()
	check(SGDefs.W == 640 and SGDefs.H == 400, "Welt 640 × 400 Felder")
	var a := SGWorld.create(555, false)
	var b := SGWorld.create(555, false)
	check(a.heights == b.heights and a.forest == b.forest, "gleicher Zufallswert, gleiche Welt")


func _test_nav() -> void:
	print("Wegsuche")
	var w := SGWorld.create(4242, false)
	w.nav.finish()
	check(w.nav.comps.size() == SGNav.GRIDS, "Zusammenhangsgebiete für alle vier Raster")
	var tc := Time.get_ticks_usec()
	var cmp := SGNav.compute_components(w.terrain)
	var cms := (Time.get_ticks_usec() - tc) / 1000.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var agree := 0
	var tried := 0
	for g in [SGNav.N_LAND, SGNav.N_SEA, SGNav.N_GROVE]:
		var n := 0
		while n < 25:
			var pa := Vector2i(rng.randi_range(0, SGDefs.W - 1), rng.randi_range(0, SGDefs.H - 1))
			var pb := pa + Vector2i(rng.randi_range(-60, 60), rng.randi_range(-60, 60))
			pb = pb.clamp(Vector2i.ZERO, Vector2i(SGDefs.W - 1, SGDefs.H - 1))
			if not w.nav.passable(g, pa.x, pa.y) or not w.nav.passable(g, pb.x, pb.y):
				continue
			n += 1
			tried += 1
			var path := w.nav.path_now(g, pa, pb, false)
			if w.nav.connected(g, pa, pb) == SGNav.reaches(path, pb):
				agree += 1
	check(agree == tried, "Zusammenhang stimmt mit der Wegsuche überein (%d/%d, %.0f ms für alle Raster)" % [agree, tried, cms])
	check(cmp.size() == SGNav.GRIDS, "Zusammenhang aus Läufen für alle Raster")
	# zwei Landfelder im selben Gebiet: Weg im Hintergrund
	var a := Vector2i(-1, -1)
	var b := Vector2i(-1, -1)
	for y in range(40, SGDefs.H - 40, 9):
		for x in range(40, SGDefs.W - 40, 9):
			if not w.nav.passable(SGNav.N_LAND, x, y):
				continue
			for o: Vector2i in [Vector2i(30, 0), Vector2i(0, 30), Vector2i(-30, 0), Vector2i(0, -30), Vector2i(24, 24), Vector2i(-24, 24)]:
				var q := Vector2i(x, y) + o
				if w.nav.passable(SGNav.N_LAND, q.x, q.y) and w.nav.connected(SGNav.N_LAND, Vector2i(x, y), q):
					a = Vector2i(x, y)
					b = q
					break
			if b.x >= 0:
				break
		if b.x >= 0:
			break
	check(b.x >= 0, "zwei verbundene Landfelder gefunden")
	var first = w.nav.request(SGNav.N_LAND, a, b, false)
	check(first == null, "Weg wird im Hintergrund gesucht")
	var tries := 0
	var p = null
	while p == null and tries < 200:
		w.nav.pump()
		OS.delay_msec(2)
		p = w.nav.request(SGNav.N_LAND, a, b, false)
		tries += 1
	var pv: PackedVector2Array = p if p != null else PackedVector2Array()
	check(SGNav.reaches(pv, b), "Weg aus dem Hintergrund erreicht das Ziel (%d Punkte)" % pv.size())
	var on_land := true
	for q in pv:
		if not w.nav.passable(SGNav.N_LAND, int(q.x), int(q.y)):
			on_land = false
	check(on_land, "Weg nur über begehbares Land")
	# Meer zwischen Landfeld und Wasser: nicht verbunden
	var sea := w.nav.nearest_passable(SGNav.N_SEA, a, 60)
	check(not w.nav.connected(SGNav.N_LAND, a, sea), "Wasser gehört nicht zum Landgebiet")
	# Geländeänderung leert den Speicher, der Zusammenhang wird neu berechnet
	var v := w.nav.version
	w.paint(a, 1, 2, 1.0)
	check(w.nav.version > v and w.nav.cache.is_empty(), "Malen leert den Wegspeicher")
	w.nav.finish()
	check(not w.nav.passable(SGNav.N_LAND, a.x, a.y) and w.nav.passable(SGNav.N_SEA, a.x, a.y), "gemaltes Meer: nur noch für Schiffe")
	check(not w.nav.connected(SGNav.N_LAND, a, b), "Zusammenhang nach dem Malen neu berechnet")
	# Gebirge: nur das Steinvolk kommt durch
	var m := Vector2i(-1, -1)
	for i in w.terrain.size():
		if w.terrain[i] == SGDefs.T_MOUNTAIN:
			m = Vector2i(i % SGDefs.W, i / SGDefs.W)
			break
	check(m.x >= 0 and not w.nav.passable(SGNav.N_LAND, m.x, m.y) and w.nav.passable(SGNav.N_STONE, m.x, m.y), "Gebirge: gesperrt, außer für Tunnel des Steinvolks")
	w.release()


# --- Wirtschaft ----------------------------------------------------------------------------------

func _test_economy() -> void:
	print("Wachstum, Zeitalter, Ausbreitung")
	var w := SGWorld.create(31337)
	w.nav.finish()
	var start_pop := 0.0
	for c: SGWorld.City in w.cities.values():
		start_pop += c.pop
	run(w, 150.0)
	var pop := 0.0
	for c: SGWorld.City in w.cities.values():
		pop += c.pop
	check(pop > start_pop * 5.0, "Bevölkerung wächst (%.0f → %.0f)" % [start_pop, pop])
	check(w.cities.size() >= 20, "Völker gründen Städte (%d nach 150 s)" % w.cities.size())
	var levels := {}
	for c: SGWorld.City in w.cities.values():
		levels[c.level] = true
	check(levels.has(2), "Städte wachsen eine Stufe")
	var placed_ok := true
	for c: SGWorld.City in w.cities.values():
		if w.home_score(w.factions[c.fac].kind, c.x, c.y) <= 0:
			placed_ok = false
	check(placed_ok, "neue Städte auf passendem Grund")
	var t_more := 0
	while t_more < 600 and not w.cities.values().any(func(c): return c.wonder):
		run(w, 10.0)
		t_more += 10
	var wonders := 0
	for c: SGWorld.City in w.cities.values():
		if c.wonder:
			wonders += 1
			if not c.capital:
				wonders = -99
	check(wonders > 0 and count_events(w, "wunder") >= wonders, "Hauptstädte errichten Wahrzeichen (%d, nach %d s mehr)" % [wonders, t_more])
	run(w, 210.0)
	var stages := 0
	for f in w.factions:
		stages = maxi(stages, f.stage)
	check(stages >= 2, "Zeitalter: bis Stufe %d nach 6 Minuten" % stages)
	check(count_events(w, "zeitalter") > 0, "Meldung beim neuen Zeitalter")
	var gold := true
	for f in w.factions:
		if f.alive and f.gold <= 0.0:
			gold = false
	check(gold, "Völker verdienen Gold")
	# Segen beschleunigt, Fluch hält auf
	var f0 := w.factions[0]
	var r0 := f0.research
	w.bless(f0)
	check(f0.research > r0 + 100.0 and f0.bless_t > 0.0, "Segen gibt Forschung und Wachstum")
	var f1 := w.factions[1]
	w.curse(f1)
	var r1 := f1.research
	var p1 := f1.pop
	run(w, 10.0)
	check(f1.research == r1 and f1.pop < p1, "Fluch: keine Forschung, Bevölkerung schrumpft")
	w.release()


func _test_routes() -> void:
	print("Verkehr und Handel")
	var w := SGWorld.create(31337)
	w.nav.finish()
	run(w, 330.0)
	var kinds := {}
	for r: SGWorld.Route in w.routes.values():
		kinds[r.kind] = int(kinds.get(r.kind, 0)) + 1
	check(int(kinds.get(SGDefs.R_RAIL, 0)) > 3, "Bahnen gebaut (%d)" % int(kinds.get(SGDefs.R_RAIL, 0)))
	check(int(kinds.get(SGDefs.R_SEA, 0)) > 3, "Seewege gebaut (%d)" % int(kinds.get(SGDefs.R_SEA, 0)))
	check(int(kinds.get(SGDefs.R_AIR, 0)) > 0, "Flugrouten gebaut (%d)" % int(kinds.get(SGDefs.R_AIR, 0)))
	check(w.vehicles.size() > 10, "Fahrzeuge unterwegs (%d)" % w.vehicles.size())
	# Bahnen und Seewege liegen auf passendem Grund
	var ok := true
	for r: SGWorld.Route in w.routes.values():
		var ca: SGWorld.City = w.cities[r.a]
		var grid := SGNav.N_SEA if r.kind == SGDefs.R_SEA else SGNav.land_grid(w.factions[ca.fac].kind)
		if r.kind == SGDefs.R_AIR:
			continue
		var from := 1 if r.kind == SGDefs.R_RAIL else 0
		var to := r.pts.size() - (1 if r.kind == SGDefs.R_RAIL else 0)
		for i in range(from, to):
			if not w.nav.passable(grid, int(r.pts[i].x), int(r.pts[i].y)):
				ok = false
	check(ok, "Strecken nur über passenden Grund (Tunnel nur beim Steinvolk)")
	var stone_tunnel := false
	for r: SGWorld.Route in w.routes.values():
		var ca: SGWorld.City = w.cities[r.a]
		if r.kind == SGDefs.R_RAIL and w.factions[ca.fac].kind == SGDefs.K_STONE:
			for q in r.pts:
				if w.t_at(int(q.x), int(q.y)) == SGDefs.T_MOUNTAIN or w.t_at(int(q.x), int(q.y)) == SGDefs.T_HILLS:
					stone_tunnel = true
	check(stone_tunnel, "Tunnelbahn des Steinvolks durch Hügel oder Gebirge")
	var water_rail := false
	for r: SGWorld.Route in w.routes.values():
		var ca: SGWorld.City = w.cities[r.a]
		if r.kind == SGDefs.R_RAIL and w.factions[ca.fac].kind == SGDefs.K_WATER:
			water_rail = true
	check(not water_rail, "Tiefenreich baut keine Bahnen")
	# Ankunft bringt beiden Seiten Gold
	var v: SGWorld.Vehicle = w.vehicles[0]
	var r: SGWorld.Route = w.routes[v.route]
	var ca2: SGWorld.City = w.cities[r.a]
	var cb2: SGWorld.City = w.cities[r.b]
	var ga := w.factions[ca2.fac].gold
	v.s = r.length - 0.01 if v.dir > 0 else 0.01
	w._vehicle_step(v, 0.2)
	check(w.factions[ca2.fac].gold > ga, "Ankunft eines Fahrzeugs bringt Gold")
	check(v.dir != 0, "Fahrzeug kehrt um und fährt zurück")
	# Krieg trennt Handelswege zwischen den Völkern
	var cross: SGWorld.Route = null
	for rr: SGWorld.Route in w.routes.values():
		if w.cities[rr.a].fac != w.cities[rr.b].fac:
			cross = rr
			break
	if cross != null:
		var fa: int = w.cities[cross.a].fac
		var fb: int = w.cities[cross.b].fac
		w.declare_war(fa, fb)
		check(not w.routes.has(cross.id), "Krieg kappt den Handelsweg zwischen den Völkern")
	else:
		check(true, "(kein Handelsweg zwischen Völkern in dieser Welt)")
	w.release()


# --- Krieg ---------------------------------------------------------------------------------------

## Zwei Landvölker auf einer ebenen Fläche nah beieinander
func duel(kind_a: int, kind_b: int) -> SGWorld:
	var w := blank(2024)
	flatten(w, Rect2i(100, 70, 90, 50))
	var a := w.place_faction(kind_a, Vector2i(115, 95))
	var b := w.place_faction(kind_b, Vector2i(150, 95))
	a.stage = 2
	b.stage = 1
	a.research = SGDefs.STAGE_COST[2]
	b.research = SGDefs.STAGE_COST[1]
	a.gold = 2000.0
	b.gold = 300.0
	return w


func _test_war() -> void:
	print("Krieg")
	var w := duel(SGDefs.K_MODERN, SGDefs.K_GROVE)
	var a := w.factions[0]
	var b := w.factions[1]
	var target: SGWorld.City = w.cities_of(b.id)[0]
	check(w.declare_war(a.id, b.id), "Krieg erklärt")
	check(w.at_war(a.id, b.id) and w.at_war(b.id, a.id), "Krieg gilt für beide Seiten")
	check(count_events(w, "krieg") + count_events(w, "krieg_gott") == 1, "Meldung zur Kriegserklärung")
	run(w, 4.0)
	check(w.total_units_of(a.id, -1) > 0, "Angreifer stellt ein Heer auf (%d)" % w.total_units_of(a.id, -1))
	var captured := false
	var t := 0.0
	while t < 240.0 and not captured:
		run(w, 5.0)
		t += 5.0
		var c: SGWorld.City = w.cities.get(target.id)
		captured = c == null or c.fac == a.id
	check(captured, "Stadt erobert (nach %.0f s)" % t)
	check(count_events(w, "erobert") > 0 or count_events(w, "ausgeloescht") > 0, "Meldung zur Eroberung")
	check(a.kills > 0 and b.losses > 0, "Siege und Verluste gezählt (%d/%d)" % [a.kills, b.losses])
	check(not b.alive and count_events(w, "untergang") == 1, "Volk ohne Städte geht unter")
	check(w.total_units_of(b.id, -1) == 0, "Einheiten des untergegangenen Volkes verschwinden")
	check(not w.at_war(a.id, b.id), "kein Krieg mit einem untergegangenen Volk")
	w.release()
	# Frieden nach langem Krieg möglich, erzwungener Frieden hält eine Waffenruhe
	var w2 := duel(SGDefs.K_STEAM, SGDefs.K_STONE)
	w2.declare_war(0, 1)
	run(w2, 3.0)
	w2.make_peace(0, 1, true)
	check(not w2.at_war(0, 1) and float(w2.rel(0, 1)["truce"]) > 100.0, "erzwungener Frieden mit Waffenruhe")
	var going_home := true
	for u in w2.units:
		if u.alive and u.goal >= 0:
			going_home = false
	check(going_home, "Heere ziehen nach dem Frieden heim")
	w2.rel(0, 1)["mood"] = -100.0
	run(w2, 20.0)
	check(not w2.at_war(0, 1), "während der Waffenruhe kein neuer Krieg")
	w2.release()


func _test_special_units() -> void:
	print("Sonderregeln")
	# Kraken kann eine Landstadt verwüsten, aber nicht erobern
	var w := blank(2025)
	flatten(w, Rect2i(100, 70, 40, 40))
	for y in range(70, 110):
		for x in range(140, 180):
			w.heights[y * SGDefs.W + x] = 80
	w._terrain_changed(Rect2i(140, 70, 40, 40))
	var land := w.place_faction(SGDefs.K_MODERN, Vector2i(136, 90))
	var sea := w.place_faction(SGDefs.K_WATER, Vector2i(165, 90))
	check(land != null and sea != null, "Landvolk an der Küste, Tiefenreich im Meer")
	var city: SGWorld.City = w.cities_of(land.id)[0]
	city.pop = 1000.0
	w.declare_war(sea.id, land.id)
	var k := w.spawn_unit(SGDefs.unit_id("kraken"), sea.id, null, Vector2(140.5, 90.5))
	check(k != null and w.nav.passable(SGNav.N_SEA, 140, 90), "Kraken im Wasser vor der Stadt")
	k.goal = city.id
	city.hp = 1.0
	k.cd = 0.0
	w._siege(k, city)
	check(w.cities.has(city.id) and city.fac == land.id, "Kraken erobert keine Landstadt")
	check(city.pop < 1000.0 and count_events(w, "verwuestet") == 1, "… aber verwüstet sie")
	# Unterwasserstadt: nur das Tiefenreich erobert sie, Schiffe anderer verwüsten
	var wcity: SGWorld.City = w.cities_of(sea.id)[0]
	check(wcity.water and wcity.has_port, "Unterwasserstadt ist zugleich Hafen")
	var boat := w.spawn_unit(SGDefs.unit_id("kanonenboot"), land.id, null, Vector2(163.5, 90.5))
	wcity.hp = 1.0
	wcity.pop = 900.0
	boat.cd = 0.0
	w._siege(boat, wcity)
	check(w.cities.has(wcity.id) and wcity.fac == sea.id, "Kanonenboot erobert keine Unterwasserstadt")
	w.release()
	# Tiefenreich gegen ein Binnenvolk: kein Angriff möglich, aber eine Wache für die eigenen Städte
	var wg := blank(2027)
	flatten(wg, Rect2i(100, 60, 60, 60))
	for y in range(60, 120):
		for x in range(160, 200):
			wg.heights[y * SGDefs.W + x] = 80
	wg._terrain_changed(Rect2i(160, 60, 40, 60))
	var inland := wg.place_faction(SGDefs.K_MODERN, Vector2i(110, 90))
	var deep := wg.place_faction(SGDefs.K_WATER, Vector2i(182, 90))
	deep.gold = 800.0
	wg.declare_war(deep.id, inland.id)
	run(wg, 12.0)
	check(deep.sea_target < 0, "Binnenstadt ist vom Wasser aus nicht angreifbar")
	var guards := 0
	var idle := true
	for u in wg.units:
		if u.alive and u.fac == deep.id:
			guards += 1
			if u.goal >= 0:
				idle = false
	check(guards > 0 and guards <= wg.unit_cap(deep) / 3 + 1, "Tiefenreich stellt trotzdem eine Wache auf (%d)" % guards)
	check(idle, "die Wache bleibt daheim")
	wg.release()
	# Panzerzug bleibt auf seiner Strecke
	var w2 := blank(2026)
	flatten(w2, Rect2i(100, 70, 80, 40))
	var st := w2.place_faction(SGDefs.K_STEAM, Vector2i(110, 90))
	var c1: SGWorld.City = w2.cities_of(st.id)[0]
	var c2 := w2._new_city(st, Vector2i(130, 90), 500.0)
	st.stage = 3
	st.gold = 500.0
	check(w2._try_route(st, SGDefs.R_RAIL, c1, c2, SGNav.N_LAND), "Dampfbahn gebaut")
	var train := w2.spawn_unit(SGDefs.unit_id("panzerzug"), st.id, c1)
	check(train != null and train.rail >= 0, "Panzerzug steht auf der Strecke")
	var route: SGWorld.Route = w2.routes[train.rail]
	var on_rail := true
	for i in 400:
		w2._unit_step(train, SGWorld.MOVE_DT)
		var best := 1e9
		for j in range(1, route.pts.size()):
			best = minf(best, _seg_dist(train.pos, route.pts[j - 1], route.pts[j]))
		if best > 0.05:
			on_rail = false
	check(on_rail, "Panzerzug fährt nur auf den Schienen hin und her")
	# Truppentransport lädt vor der Zielstadt aus
	var fo := w2.place_faction(SGDefs.K_MODERN, Vector2i(160, 90))
	var goal: SGWorld.City = w2.cities_of(fo.id)[0]
	w2.declare_war(st.id, fo.id)
	var carrier := w2.spawn_unit(SGDefs.unit_id("truppenluftschiff"), st.id, null, goal.center() + Vector2(1.5, 0.5))
	carrier.goal = goal.id
	var before := w2.total_units_of(st.id, SGDefs.D_LAND)
	w2._unit_step(carrier, SGWorld.MOVE_DT)
	check(not carrier.alive and w2.total_units_of(st.id, SGDefs.D_LAND) == before + 3, "Truppenluftschiff setzt drei Dampfläufer ab")
	# Getarnte Einheiten sieht man erst aus der Nähe
	var sub := w2.spawn_unit(SGDefs.unit_id("dampflaeufer"), st.id, null, Vector2(150.5, 80.5))
	var hunter := w2.spawn_unit(SGDefs.unit_id("infanterie"), fo.id, null, Vector2(154.0, 80.5))
	w2._build_grid()
	check(w2._find_target(hunter, 6.0) == sub, "normale Einheit wird auf Abstand erkannt")
	sub.stealth = true
	check(w2._find_target(hunter, 6.0) == null, "getarnte Einheit auf 3,5 Felder Abstand unsichtbar")
	hunter.pos = Vector2(152.0, 80.5)
	check(w2._find_target(hunter, 6.0) == sub, "aus der Nähe sichtbar")
	w2.release()


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var d := b - a
	var t := clampf((p - a).dot(d) / maxf(d.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + d * t)


# --- Götterwerkzeuge -----------------------------------------------------------------------------

func _test_tools() -> void:
	print("Götterwerkzeuge")
	var w := blank(3030)
	flatten(w, Rect2i(100, 60, 80, 60))
	# Volk setzen: nur auf passendem Grund, nicht zu nah
	check(w.can_place_faction(SGDefs.K_WATER, Vector2i(130, 90)) != "", "Tiefenreich nicht an Land")
	var f := w.place_faction(SGDefs.K_MODERN, Vector2i(130, 90))
	check(f != null and f.alive and w.cities.size() == 1, "Volk gesetzt")
	check(w.can_place_faction(SGDefs.K_STEAM, Vector2i(133, 90)) != "", "nicht direkt neben einer Stadt")
	# Stadt gründen
	var r := w.can_found_city(Vector2i(145, 90))
	check(r[0] == f, "Stadt gründen: für das nächste Volk")
	var c2 := w.found_city_at(Vector2i(145, 90))
	check(c2 != null and c2.fac == f.id, "Stadt gegründet")
	check(w.can_found_city(Vector2i(250, 20))[0] == null, "fernab jedes Volkes keine Stadt")
	# Gelände malen
	var cell := Vector2i(160, 100)
	w.paint(cell, 1, 2, 1.0)
	w.paint(cell, 1, 2, 1.0)
	w.paint(cell, 1, 2, 1.0)
	check(SGDefs.is_water(w.t_at(cell.x, cell.y)), "Meer malen")
	check(not w.dirty_rects.is_empty(), "Darstellung erfährt die Änderung")
	for i in 4:
		w.paint(cell, 2, 1, 1.0)
	check(w.t_at(cell.x, cell.y) == SGDefs.T_MOUNTAIN or w.t_at(cell.x, cell.y) == SGDefs.T_SNOW, "Berge malen")
	for i in 4:
		w.paint(Vector2i(170, 70), 3, 2, 1.0)
	check(w.t_at(170, 70) == SGDefs.T_FOREST, "Wald malen")
	for i in 4:
		w.paint(Vector2i(170, 70), 4, 2, 1.0)
	check(w.t_at(170, 70) == SGDefs.T_DESERT or w.t_at(170, 70) == SGDefs.T_STEPPE, "Wüste malen")
	# Meer über einer Stadt: sie versinkt; Meer über einer Bahn: sie bricht
	f.stage = 1
	f.gold = 500.0
	var c1: SGWorld.City = w.cities_of(f.id)[0]
	check(w._try_route(f, SGDefs.R_RAIL, c1, c2, SGNav.N_LAND), "Bahn zwischen beiden Städten")
	var mid := c1.center().lerp(c2.center(), 0.5)
	for i in 4:
		w.paint(Vector2i(int(mid.x), int(mid.y)), 1, 1, 1.0)
	check(w.routes.is_empty(), "Meer über der Bahn unterbricht sie")
	for i in 4:
		w.paint(c2.cell(), 1, 1, 1.0)
	check(not w.cities.has(c2.id) and count_events(w, "versinkt") == 1, "Stadt im Meer versinkt")
	# Unwetter: trifft Flieger
	var jet := w.spawn_unit(SGDefs.unit_id("jaeger"), f.id, null, Vector2(120.5, 70.5))
	var hp := jet.hp
	w.storm_at(Vector2(120.5, 70.5))
	run(w, 3.0)
	check(not jet.alive or jet.hp < hp, "Unwetter schadet Fliegern")
	check(w.storms.size() == 1, "Unwetter zieht weiter")
	run(w, 20.0)
	check(w.storms.is_empty(), "Unwetter endet")
	# Erdbeben
	var c3 := w.found_city_at(Vector2i(115, 100))
	c3.pop = 2000.0
	c3.level = 3
	c3.hp = c3.max_hp()
	var hp3 := c3.hp
	w.quake_at(c3.center(), 8.0)
	check(c3.hp < hp3 and c3.pop < 2000.0, "Erdbeben beschädigt Städte")
	check(w.shake > 0.0, "Erdbeben bebt")
	# Meteor: Krater mit Wasser, Stadt ausgelöscht
	var c4 := w.found_city_at(Vector2i(120, 110))
	check(c4 != null, "Stadt für den Meteor")
	w.meteor_at(c4.center())
	run(w, 2.0)
	check(not w.cities.has(c4.id), "Meteor löscht die Stadt aus")
	check(SGDefs.is_water(w.t_at(c4.x, c4.y)), "Krater füllt sich mit Wasser")
	# Krieg und Frieden erzwingen
	var g := w.place_faction(SGDefs.K_STEAM, Vector2i(170, 105))
	check(w.declare_war(f.id, g.id, true) and w.at_war(f.id, g.id), "Krieg erzwingen")
	check(not w.declare_war(f.id, g.id, true), "kein zweiter Krieg zwischen denselben Völkern")
	w.make_peace(f.id, g.id, true)
	check(not w.at_war(f.id, g.id), "Frieden erzwingen")
	# Volk am Feld: Gebiet zählt
	run(w, 2.0)
	check(w.faction_at(c1.cell()) == f, "Volk am Feld wird erkannt")
	check(w.owner_at(c1.x, c1.y) == f.id, "Gebiet um die Stadt gehört dem Volk")
	w.release()


# --- Spielstände ---------------------------------------------------------------------------------

func _test_save() -> void:
	print("Spielstände")
	var w := SGWorld.create(8080)
	w.nav.finish()
	run(w, 250.0)
	w.declare_war(0, 1)
	run(w, 20.0)
	w.extra["zukunft"] = {"neu": 1}
	w.extra["_welt"] = {"wetter": "Regen"}
	w.factions[0].extra["orden"] = 3
	var any_city: SGWorld.City = w.cities.values()[0]
	any_city.extra["denkmal"] = true
	check(SGSave.save_world(1, w, {"x": 12.5, "y": 30.0, "zoom": 2.0, "werkzeug": 3}), "Speichern")
	var info := SGSave.list_slots()
	check(info[0]["ok"] and int(info[0]["voelker"]) == w.alive_factions().size() and int(info[0]["jahr"]) == w.year(), "Übersicht: Jahr und Völker")
	check(SGSave.newest_slot() == 1, "neuester Platz")
	var d := SGSave.load_slot(1)
	check(not d.is_empty(), "Laden")
	var w2: SGWorld = d["world"]
	w2.nav.finish()
	check(w2.heights == w.heights and w2.forest == w.forest and w2.terrain == w.terrain, "Gelände gleich")
	check(w2.cities.size() == w.cities.size() and w2.routes.size() == w.routes.size(), "Städte und Strecken gleich (%d/%d)" % [w2.cities.size(), w2.routes.size()])
	var alive := 0
	for u in w.units:
		if u.alive:
			alive += 1
	check(w2.units.size() == alive, "Einheiten gleich (%d)" % alive)
	var same := true
	for i in w.factions.size():
		var a := w.factions[i]
		var b := w2.factions[i]
		if a.name != b.name or a.stage != b.stage or a.alive != b.alive or a.color.to_html() != b.color.to_html() or absf(a.gold - b.gold) > 0.02:
			same = false
	check(same, "Völker gleich (Name, Farbe, Zeitalter, Gold)")
	check(w2.at_war(0, 1), "Krieg bleibt bestehen")
	check(absf(w2.time - w.time) < 0.02 and w2.year() == w.year(), "Zeit gleich")
	var view: Dictionary = d["view"]
	check(absf(SGSave.num(view.get("zoom", 0.0)) - 2.0) < 0.001, "Ansicht gespeichert")
	run(w2, 30.0)
	check(w2.time > w.time + 29.0, "geladene Welt läuft weiter")
	# Unbekanntes bleibt erhalten
	check(w2.extra.has("zukunft") and typeof(w2.extra["_welt"]) == TYPE_DICTIONARY and w2.extra["_welt"].has("wetter"), "unbekannte Felder (oben, Welt) bleiben erhalten")
	check(w2.factions[0].extra.has("orden"), "unbekannte Felder eines Volkes bleiben erhalten")
	var cc: SGWorld.City = w2.cities.get(any_city.id)
	check(cc != null and cc.extra.has("denkmal"), "unbekannte Felder einer Stadt bleiben erhalten")
	SGSave.save_world(2, w2)
	var raw = SGSave._read(SGSave.slot_path(2))
	check(raw["zukunft"]["neu"] == 1 and raw["welt"]["wetter"] == "Regen", "… und werden wieder geschrieben")
	# neuere Formatversion bleibt stehen
	raw["version"] = 9
	var f := FileAccess.open(SGSave.slot_path(2), FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var d2 := SGSave.load_slot(2)
	SGSave.save_world(2, d2["world"])
	var raw2 = SGSave._read(SGSave.slot_path(2))
	check(int(raw2["version"]) == 9, "neuere Formatversion bleibt stehen")
	# Kaputte Datei
	var f2 := FileAccess.open(SGSave.slot_path(3), FileAccess.WRITE)
	f2.store_string("{kaputt")
	f2.close()
	check(SGSave.load_slot(3).is_empty(), "kaputter Stand wird nicht geladen")
	check(FileAccess.file_exists(SGSave.slot_path(3) + ".kaputt"), "… und als .kaputt aufbewahrt")
	check(SGSave.list_slots()[2]["name"] == "Unlesbar", "Übersicht zeigt „Unlesbar“")
	# Falsche Werte
	var bad := SGSave.world_to_dict(w)
	bad["voelker"] = [{"art": 99, "name": 5, "farbe": "kein", "stufe": -3}, "Unsinn"]
	bad["staedte"] = [{"id": 1, "volk": 7}, {"id": 2, "volk": 0, "x": 9999, "y": -5, "einwohner": "viel"}]
	bad["einheiten"] = [{"typ": "gibtsnicht", "volk": 0}, {"typ": "panzer", "volk": 0, "x": "a"}]
	bad["routen"] = [{"id": 1, "a": 99, "b": 2, "punkte": [1, 2]}]
	var w3 := SGSave.dict_to_world(bad)
	check(w3 != null and w3.factions.size() == 1 and w3.factions[0].kind == SGDefs.KIND_COUNT - 1 and w3.cities.size() == 1,
		"falsche Werte werden abgefangen")
	var c: SGWorld.City = w3.cities[2]
	check(c.x == SGDefs.W - 1 and c.y == 0 and c.pop >= 5.0, "Lage und Einwohner auf gültige Werte begrenzt")
	var sized := SGSave.world_to_dict(w)
	check(int(sized["breite"]) == SGDefs.W and int(sized["hoehe"]) == SGDefs.H, "Weltgröße wird gespeichert")
	sized["breite"] = 320
	sized["hoehe"] = 200
	check(SGSave.dict_to_world(sized) == null, "Stand einer anderen Weltgröße wird abgelehnt")
	w.release()
	w2.release()
	if w3 != null:
		w3.release()
	_clean_saves()


# --- Echte Spielszene ----------------------------------------------------------------------------

func _press(action: String, frames := 3) -> void:
	for i in 3:
		await process_frame
	Input.action_press(action)
	for i in frames:
		await process_frame
	Input.action_release(action)
	await process_frame


func _test_scene() -> void:
	print("Spielszene")
	var sc: Node = load("res://games/steingott/steingott.tscn").instantiate()
	root.add_child(sc)
	await process_frame
	await process_frame
	check(sc.state == sc.State.TITLE and sc.title_menu.active, "Titelbild mit Menü (sofort, die Vorführwelt entsteht im Hintergrund)")
	var tw := Time.get_ticks_msec()
	var got: bool = await wait_until(func(): return sc.world != null)
	check(got and sc.world.factions.size() >= SGDefs.KIND_COUNT and sc.world.time >= sc.DEMO_RUN - 0.1,
		"Vorführwelt im Hintergrund erzeugt und vorgelaufen (%d ms)" % (Time.get_ticks_msec() - tw))
	var t0: float = sc.world.time
	for i in 30:
		await physics_frame
	check(sc.world.time > t0, "Vorführwelt bewegt sich")
	sc.new_world(1, 4711)
	await process_frame
	check(sc.loading() and sc.load_root.visible, "neue Welt: Ladebild")
	tw = Time.get_ticks_msec()
	got = await wait_until(func(): return sc.state == sc.State.PLAY and not sc.loading())
	check(got and sc.hud.visible and sc.world.seed_value == 4711, "neue Welt im Hintergrund erzeugt, Spiel läuft (%d ms)" % (Time.get_ticks_msec() - tw))
	check(sc.map._h_tex.get_width() == SGDefs.W and sc.map._terr_tex.get_width() == SGWorld.CW, "Karte: Feldtexturen und grobe Gebiete")
	var sh: Shader = (sc.map.material as ShaderMaterial).shader
	check(sh != null and sh.code.contains("void fragment()") and sh.code.contains("anim_time"), "Gelände kommt aus dem Shader")
	# Zoom zum Zeiger: der Punkt unter dem Zeiger bleibt stehen
	sc.cam.position = Vector2(SGDefs.W, SGDefs.H) * 0.5 * SGMap.T
	var probe: Vector2 = sc.cam.position + Vector2(120, -60)
	var before: Vector2 = (probe - sc.cam.position) * sc.cam.zoom.x
	sc._zoom_by(1.5, probe)
	var after: Vector2 = (probe - sc.cam.position) * sc.cam.zoom.x
	check(before.distance_to(after) < 0.5, "Zoom hält den Punkt unter dem Zeiger fest")
	sc._zoom_by(100.0, probe)
	check(is_equal_approx(sc.cam.zoom.x, sc.ZOOM_MAX), "Zoom bis %.0f×" % sc.ZOOM_MAX)
	sc._zoom_by(0.0001, probe)
	check(is_equal_approx(sc.cam.zoom.x, sc.ZOOM_MIN), "Zoom zurück bis %.2f× (ganze Welt)" % sc.ZOOM_MIN)
	check(sc.view.far(), "weiter Blick: Einheiten als Punkte, Städte als Zeichen")
	sc.cam.zoom = Vector2(sc.ZOOM_START, sc.ZOOM_START)
	var k1: float = sc.view.unit_scale() * sc.cam.zoom.x
	check(absf(k1 - roundf(k1)) < 0.001 and k1 >= 1.0, "Einheiten in ganzen Bildschirmpixeln (%.2f)" % k1)
	check(SGSave.exists(1), "neue Welt sofort gespeichert")
	# genau ein Weltschritt je Physiktakt (Tempo 1)
	await physics_frame
	var ts: float = sc.world.time
	for i in 45:
		await physics_frame
	var adv: float = sc.world.time - ts
	check(absf(adv - 0.5) < 0.03, "Tempo 1: eine halbe Sekunde in 45 Physiktakten (%.3f)" % adv)
	sc.input_block = 0.0
	await _press("sg_speed")
	check(sc.SPEEDS[sc.speed_i] == 2, "X: Tempo 2×")
	ts = sc.world.time
	for i in 45:
		await physics_frame
	adv = sc.world.time - ts
	check(absf(adv - 1.0) < 0.06, "Tempo 2: doppelt so schnell (%.3f)" % adv)
	await _press("sg_speed")
	await _press("sg_speed")
	check(sc.SPEEDS[sc.speed_i] == 0, "Pause über das Tempo")
	ts = sc.world.time
	for i in 20:
		await physics_frame
	check(sc.world.time == ts, "angehaltene Welt steht")
	await _press("sg_speed")
	# Werkzeuge wechseln und Gelände malen
	await _press("sg_tool_next")
	check(sc.tool == SGDefs.TOOL_TERRAIN, "RB: nächstes Werkzeug")
	await _press("sg_var_down")
	check(int(sc.variant[SGDefs.TOOL_TERRAIN]) == 1, "Steuerkreuz runter: Geländeart Meer")
	await _press("sg_size_up")
	check(int(sc.size[SGDefs.TOOL_TERRAIN]) == 4, "Steuerkreuz rechts: Pinsel größer")
	var land := Vector2i(-1, -1)
	for c: SGWorld.City in sc.world.cities.values():
		if not c.water:
			land = c.cell() + Vector2i(12, 0)
			break
	sc.cursor = Vector2(land) + Vector2(0.5, 0.5)
	var h0: int = sc.world.heights[land.y * SGDefs.W + land.x]
	await _press("sg_apply", 30)
	var h1: int = sc.world.heights[land.y * SGDefs.W + land.x]
	check(h1 < h0 or h0 < 85, "A gehalten: Meer gemalt (Höhe %d → %d)" % [h0, h1])
	for i in 5:
		await process_frame
	check(sc.world.dirty_rects.is_empty(), "Karte hat die Änderung übernommen")
	# Volk setzen per Taste
	sc._set_tool(SGDefs.TOOL_FACTION)
	sc.variant[SGDefs.TOOL_FACTION] = SGDefs.K_STONE
	var spot: Vector2i = sc.world.find_home(SGDefs.K_STONE, 2000)
	var nf: int = sc.world.factions.size()
	if spot.x >= 0:
		sc.cursor = Vector2(spot) + Vector2(0.5, 0.5)
		await _press("sg_apply")
		check(sc.world.factions.size() == nf + 1, "A: neues Volk gesetzt")
	else:
		check(true, "(kein Platz für ein weiteres Steinvolk)")
	# Krieg erzwingen in zwei Schritten, B bricht ab
	sc._set_tool(SGDefs.TOOL_WAR)
	var ca: SGWorld.City = sc.world.biggest_city(0)
	var cb: SGWorld.City = sc.world.biggest_city(1)
	sc.cursor = ca.center()
	await _press("sg_apply")
	check(sc.pick_fac == 0, "Krieg: erstes Volk gewählt")
	await _press("sg_cancel")
	check(sc.pick_fac == -1, "B bricht die Wahl ab")
	await _press("sg_apply")
	sc.cursor = cb.center()
	await _press("sg_apply")
	check(sc.world.at_war(0, 1), "Krieg erzwungen")
	# Übersicht, Pause, Hilfe
	await _press("sg_overview")
	check(sc.state == sc.State.OVERVIEW and sc.overview.visible, "Select: Völker-Übersicht")
	await _press("sh_down")
	await _press("sh_accept")
	check(sc.state == sc.State.PLAY, "A in der Übersicht: zum Volk und zurück ins Spiel")
	sc.input_block = 0.0     # ohne Bildschirm sind Bilder sehr kurz – die Sperre nach dem Schließen gilt sonst lange
	await _press("sg_pause")
	check(sc.state == sc.State.PAUSE and sc.pause_menu.active, "Start: Pause")
	ts = sc.world.time
	for i in 20:
		await physics_frame
	check(sc.world.time == ts, "in der Pause steht die Welt")
	await _press("sh_down")
	await _press("sh_accept")
	check(SGSave.exists(1) and sc.state == sc.State.PAUSE, "Pause: Speichern")
	await _press("sh_back")
	check(sc.state == sc.State.PLAY, "B: weiter")
	# Laden über das Titelbild
	sc._open_pause()
	await process_frame
	sc._on_pause(4)
	await process_frame
	check(sc.state == sc.State.TITLE and sc.slot == 0, "Pause: zum Titelbild")
	sc._on_title(0)
	got = await wait_until(func(): return sc.state == sc.State.PLAY and not sc.loading())
	check(got and sc.slot == 1 and sc.world.at_war(0, 1), "Weiterspielen lädt den Stand (im Hintergrund)")
	sc.world.release()
	sc.queue_free()
	await process_frame
	await process_frame
	_clean_saves()


# --- Klänge --------------------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var names := ["sg_menu_move", "sg_menu_accept", "sg_menu_back", "sg_error", "sg_paint", "sg_place", "sg_city", "sg_tech",
		"sg_war", "sg_peace", "sg_capture", "sg_fall", "sg_boom", "sg_shot_0", "sg_shot_1", "sg_shot_2", "sg_shot_3",
		"sg_unload", "sg_thunder", "sg_quake", "sg_meteor_fall", "sg_meteor_hit", "sg_bless", "sg_curse", "music_steingott"]
	var missing: Array[String] = []
	for n: String in names:
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(missing.is_empty(), "alle %d Klänge vorhanden %s" % [names.size(), str(missing)])
	# jeder Klang, den die Welt anfordert, steht in der Liste
	var src := FileAccess.get_file_as_string("res://games/steingott/sg_world.gd") + FileAccess.get_file_as_string("res://games/steingott/steingott.gd")
	var rx := RegEx.new()
	rx.compile("\"(sg_[a-z_]+)\"")
	var unknown: Array[String] = []
	for m in rx.search_all(src):
		var n := m.get_string(1)
		if n == "sg_shot" or n.begins_with("sg_shot_") or n.begins_with("sg_cur") or n.begins_with("sg_pan") or n.begins_with("sg_zoom") \
				or n.begins_with("sg_tool") or n.begins_with("sg_var") or n.begins_with("sg_size") or n in ["sg_apply", "sg_cancel", "sg_speed", "sg_territory", "sg_overview", "sg_pause"]:
			continue
		if not names.has(n) and not unknown.has(n):
			unknown.append(n)
	check(unknown.is_empty(), "keine Klänge angefordert, die es nicht gibt %s" % str(unknown))


# --- Rechenzeit ----------------------------------------------------------------------------------

func _test_performance() -> void:
	print("Rechenzeit")
	var w := SGWorld.create(12345)
	w.nav.finish()
	run(w, 240.0)
	# Weltkrieg: jedes Volk gegen seinen Nachbarn
	var alive := w.alive_factions()
	for i in alive.size():
		w.declare_war(alive[i].id, alive[(i + 1) % alive.size()].id)
	var ticks := PackedInt64Array()
	var max_units := 0
	for i in 90 * 150:
		var t0 := Time.get_ticks_usec()
		w.step(1.0 / 90.0)
		ticks.append(Time.get_ticks_usec() - t0)
		if i % 90 == 0:
			max_units = maxi(max_units, w.units.size())
			w.sfx.clear()
	ticks.sort()
	var tot := 0
	for v in ticks:
		tot += v
	var avg := float(tot) / ticks.size() / 1000.0
	var p99 := ticks[int(ticks.size() * 0.99)] / 1000.0
	print("    Takt Ø %.2f ms, 99. Perzentil %.2f ms, höchstens %.2f ms, bis %d Einheiten; Abschnitte: %s" % [avg, p99, ticks[ticks.size() - 1] / 1000.0, max_units, str(w.prof)])
	check(max_units > 150, "Krieg mit vielen Einheiten (%d)" % max_units)
	check(max_units <= SGWorld.MAX_UNITS, "Obergrenze der Einheiten eingehalten")
	check(w.vehicles.size() <= SGWorld.MAX_VEHICLES and w.fx.size() <= SGWorld.MAX_FX, "Obergrenzen für Fahrzeuge und Geschosse")
	check(avg < 3.0, "Takt im Mittel deutlich unter dem Budget von 11 ms (%.2f ms)" % avg)
	check(p99 < 9.0, "99. Perzentil unter 9 ms (%.2f ms)" % p99)
	w.release()
