extends SceneTree
## Tests für Jumpocalypse (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_jumpocalypse.gd
## Daten und Sprungwerte, Weltgenerator (Hauptweg immer erreichbar, gleiche Saat = gleiche Welt),
## Plattformarten, Gegner, Herzen und Absturz, Nebel, Gegenstände, Figuren, Ereignisse, Punkte,
## Kletter-Bot (Schaffbarkeit, Rechenzeit) und die echte Spielszene mit Tastendrücken.

const D = preload("res://games/jumpocalypse/jp_defs.gd")
const DT := 1.0 / 90.0
const SAVE := "user://jumpocalypse_test.cfg"

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	_test_data()
	_test_jump_heights()
	_test_generator()
	_test_platforms()
	_test_foes()
	_test_hearts()
	_test_fog()
	_test_items_and_characters()
	_test_events()
	_test_score()
	_test_bot()
	await _test_scene()
	_test_code()
	_test_sounds()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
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


func _new_run(id: String = "kim", seed_v: int = 1) -> JPRun:
	var r := JPRun.new()
	r.setup(id, seed_v)
	return r


## Leere Testwelt: nur die Straße, keine erzeugten Reihen.
func _empty_run(id: String = "kim") -> JPRun:
	var r := _new_run(id, 1)
	var ground: Dictionary = r.platforms[0]
	r.platforms = [ground]
	r.foes.clear()
	r.pickups.clear()
	r.crates.clear()
	r.springs.clear()
	r.gen.gen_y = -1.0e9   # nichts mehr erzeugen
	r.ev_cool = 1.0e9
	r.crow_cool = 1.0e9
	return r


func _steps(r: JPRun, n: int) -> void:
	for i in n:
		r.step(DT)


# --- Daten ---------------------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	check(D.CHARACTERS.size() == 6, "sechs Figuren")
	var ok := true
	for i in range(1, D.CHARACTERS.size()):
		if int(D.CHARACTERS[i]["unlock"]) <= int(D.CHARACTERS[i - 1]["unlock"]):
			ok = false
	check(ok and int(D.CHARACTERS[0]["unlock"]) == 0, "Freischalt-Höhen steigen, Kim von Anfang an")
	check(int(D.character("rocco")["hearts"]) == 4 and int(D.character("mila")["hearts"]) == 2, "Rocco 4 Herzen, Mila 2")
	var z_ok := true
	for i in range(1, D.ZONES.size()):
		if int(D.ZONES[i]["from"]) <= int(D.ZONES[i - 1]["from"]):
			z_ok = false
	check(z_ok and D.zone_index(0) == 0 and D.zone_index(130) == 1 and D.zone_index(5000) == D.ZONES.size() - 1, "Zonen nach Höhe")
	check(D.fmt(1234567) == "1.234.567", "Zahlenformat mit Punkten")
	JPArt.ensure()
	var missing := []
	for c: Dictionary in D.CHARACTERS:
		for f: String in JPArt.CHAR_FRAMES:
			if not JPArt.has_region("%s_%s" % [c["id"], f]):
				missing.append("%s_%s" % [c["id"], f])
	for n in ["steel_l", "balcony_m", "crumble_r", "scaffold_m", "hook_m", "lift_m", "vine_m", "rescue_m", "crate_0", "crate_1",
			"mutant_0", "thorn_0", "crow_0", "cap_0", "item_can", "item_boots", "item_rocket", "item_mask", "item_lid", "heart_1", "debris_0", "warn"]:
		if not JPArt.has_region(n):
			missing.append(n)
	check(missing.is_empty(), "alle Bilder im Atlas %s" % str(missing))
	check(JPArt.atlas.get_width() == 512, "ein Atlas 512 × 512")
	var fits := true
	for k: String in JPArt.regions:
		var rg: Rect2 = JPArt.regions[k]
		if rg.end.x > 512 or rg.end.y > 512:
			fits = false
	check(fits and JPArt.has_region("laundry_jeans"), "alle Bilder passen in den Atlas (auch die Wäsche)")
	check(JPArt.skyline != null and JPArt.clouds.get_width() == 512, "Skyline und Quellwolken vorhanden")


func _jump_height(held: bool, run_up: bool, id: String = "kim") -> float:
	var r := _empty_run(id)
	r.fog_y = 1.0e6
	r.time = -1.0e6
	if run_up:
		r.in_x = 1.0
		r.in_run = true
		r.pos.x = D.PLAY_L + 10.0
		_steps(r, 45)
	r.in_jump_pressed = true
	r.in_jump_held = held
	var top := 0.0
	for i in 120:
		r.step(DT)
		r.in_jump_pressed = false
		top = minf(top, r.pos.y)
	return -top


func _test_jump_heights() -> void:
	print("Sprung")
	var walk := _jump_height(true, false)
	var hop := _jump_height(false, false)
	var runj := _jump_height(true, true)
	check(walk > 58.0 and walk < 64.0, "Sprung gehalten ca. 60 px (%.1f)" % walk)
	check(hop < 40.0, "kurz getippt nur ein Hüpfer (%.1f)" % hop)
	check(runj > walk + 10.0, "mit Anlauf höher (%.1f)" % runj)
	check(_jump_height(true, false, "mila") > walk, "Mila springt höher")
	check(_jump_height(true, false, "rocco") < walk, "Rocco springt niedriger")


# --- Generator -----------------------------------------------------------------------------------

func _test_generator() -> void:
	print("Weltgenerator")
	var bad := []
	var overlaps := 0
	var walls := 0
	var types := {}
	for s in 20:
		var r := _new_run("kim", 100 + s)
		r.gen.generate_until(-1500.0 * 16.0)
		var mains: Array[Dictionary] = []
		for p: Dictionary in r.platforms:
			types[int(p["type"])] = true
			if p["x"] < D.PLAY_L - 0.01 or p["x"] + p["w"] > D.PLAY_R + 0.01:
				walls += 1
			if p["main"]:
				mains.append(p)
		# Hauptweg: von der letzten festen Hauptplattform (Anker) aus erreichbar
		var anchor: Dictionary = mains[0]
		for i in range(1, mains.size()):
			var p: Dictionary = mains[i]
			var rise: float = anchor["base_y"] - p["base_y"]
			var gap: float = maxf(0.0, maxf(p["base_x"] - (anchor["base_x"] + anchor["w"]), anchor["base_x"] - (p["base_x"] + p["w"])))
			var allow := clampf(40.0 + (52.0 - rise), 30.0, 64.0) + 1.0
			if rise > 52.0:
				allow = 41.0   # Sprintsprung
			if anchor["type"] == D.Plat.GROUND:
				allow = 1000.0
			if rise > 58.0 or rise <= 0.0 or (gap > allow and p["type"] != D.Plat.HOOK and anchor["type"] != D.Plat.HOOK):
				bad.append("Saat %d Reihe %d: Steigung %.0f Lücke %.0f" % [100 + s, i, rise, gap])
			if p["type"] != D.Plat.CRUMBLE:
				anchor = p
		# Kisten verdecken keine Plattform
		for c: Dictionary in r.crates:
			var cr := Rect2(c["x"], c["y"], 16, 16)
			for p: Dictionary in r.platforms:
				var ext: float = p["range"] if p["type"] == D.Plat.HOOK else 0.0
				var ext_y: float = p["range"] if p["type"] == D.Plat.LIFT else 0.0
				if Rect2(p["base_x"] - ext, p["base_y"] - 2.0 - ext_y, p["w"] + ext * 2.0, 6.0 + ext_y * 2.0).intersects(cr):
					overlaps += 1
	check(bad.is_empty(), "Hauptweg in 20 Welten bis 1500 m immer erreichbar %s" % str(bad.slice(0, 3)))
	check(walls == 0, "alle Plattformen zwischen den Fassaden")
	check(overlaps == 0, "Kisten überdecken keine Plattform")
	check(types.size() >= 8, "alle Plattformarten kommen vor (%d)" % types.size())
	# gleiche Saat = gleiche Welt, egal wie gespielt wird
	var a := _new_run("kim", 4242)
	a.gen.generate_until(-200.0 * 16.0)
	var b := _new_run("mila", 4242)
	var bot := JPBot.new()
	var seen := {}
	for i in 90 * 30:
		bot.drive(b)
		b.step(DT)
		b.hearts = b.max_hearts
		for q: Dictionary in b.platforms:
			if q["type"] != D.Plat.RESCUE:
				seen["%d_%d_%d_%d" % [int(q["type"]), int(q["base_x"]), int(q["base_y"]), int(q["w"])]] = true
	var same := 0
	var compared := 0
	for p: Dictionary in a.platforms:
		if p["y"] < -40.0 * 16.0 or p["y"] > -10.0 * 16.0:
			continue
		compared += 1
		if seen.has("%d_%d_%d_%d" % [int(p["type"]), int(p["base_x"]), int(p["base_y"]), int(p["w"])]):
			same += 1
	check(compared > 10 and same == compared, "gleiche Saat ergibt die gleiche Welt (%d/%d Plattformen)" % [same, compared])


# --- Plattformen ----------------------------------------------------------------------------------

func _place(r: JPRun, type: int, x: float, y: float, w: float = 64.0) -> Dictionary:
	return r.add_platform(type, x, y, w, true)


func _land_on(r: JPRun, p: Dictionary) -> void:
	r.pos = Vector2(p["x"] + p["w"] * 0.5, p["y"] - 20.0)
	r.prev_pos = r.pos
	r.vel = Vector2.ZERO
	r.on_ground = false
	for i in 40:
		r.step(DT)
		if r.on_ground:
			break


func _test_platforms() -> void:
	print("Plattformen")
	var r := _empty_run()
	r.fog_y = 1.0e6
	r.time = -1.0e6
	var p := _place(r, D.Plat.STEEL, 180, -40)
	r.pos = Vector2(212, 0)
	r.in_jump_pressed = true
	r.in_jump_held = true
	var through := false
	for i in 90:
		r.step(DT)
		r.in_jump_pressed = false
		if r.pos.y < -40.0 and r.vel.y < 0.0:
			through = true
	check(through and r.on_ground and r.ground_id == p["id"] and is_equal_approx(r.pos.y, -40.0), "von unten durchspringen, oben landen")
	# Durchfallen mit Runter + A
	r.in_down = true
	r.in_jump_pressed = true
	r.step(DT)
	r.in_down = false
	r.in_jump_pressed = false
	_steps(r, 40)
	check(r.ground_id == r.platforms[0]["id"] and is_equal_approx(r.pos.y, 0.0), "Runter + A fällt durch die Plattform auf die Straße")
	# Straße: kein Durchfallen
	r.in_down = true
	r.in_jump_pressed = true
	r.step(DT)
	r.in_down = false
	r.in_jump_pressed = false
	check(r.vel.y < 0.0, "auf der Straße springt Runter + A normal")
	_steps(r, 60)

	# Bröckelbalkon
	var r2 := _empty_run()
	r2.fog_y = 1.0e6
	r2.time = -1.0e6
	var c := _place(r2, D.Plat.CRUMBLE, 180, -40)
	_land_on(r2, c)
	check(c["state"] == 1, "Bröckelbalkon beginnt beim Betreten zu wackeln")
	_steps(r2, int(D.CRUMBLE_DELAY * 90.0) + 3)
	check(c["state"] == 2 and not c["solid"], "nach %.2f s stürzt er ein" % D.CRUMBLE_DELAY)
	_steps(r2, 5)
	check(not r2.on_ground or r2.ground_id != c["id"], "die Figur fällt mit")

	# Rostgerüst sinkt
	var r3 := _empty_run()
	r3.fog_y = 1.0e6
	r3.time = -1.0e6
	var g := _place(r3, D.Plat.SCAFFOLD, 180, -80)
	_land_on(r3, g)
	_steps(r3, 90)
	check(g["sink"] > 20.0 and r3.on_ground and absf(r3.pos.y - g["y"]) < 0.01, "Rostgerüst sinkt unter der Figur (%.0f px), sie bleibt darauf" % g["sink"])
	r3.pos = Vector2(60, 0)      # Figur woanders hin
	r3.prev_pos = r3.pos
	r3.ground_id = r3.platforms[0]["id"]
	_steps(r3, 200)
	check(g["sink"] < 1.0, "ohne Last fährt es wieder hoch")

	# Rankenbrücke
	var r4 := _empty_run()
	r4.fog_y = 1.0e6
	r4.time = 0.0
	var v := _place(r4, D.Plat.VINE, 180, -40)
	v["phase"] = 0.0
	_land_on(r4, v)
	check(r4.ground_id == v["id"], "auf der Ranke landen")
	_steps(r4, int((D.VINE_ON + D.VINE_WARN + 0.2) * 90.0))
	check(not v["solid"] and r4.ground_id != v["id"], "Ranke zieht sich zurück, die Figur fällt")
	# Botanikerin: bleibt stehen
	var r5 := _empty_run("ada")
	r5.fog_y = 1.0e6
	var v2 := _place(r5, D.Plat.VINE, 180, -40)
	v2["phase"] = 0.0
	r5.time = 0.0
	_land_on(r5, v2)
	_steps(r5, int((D.VINE_ON + D.VINE_WARN + 1.0) * 90.0))
	check(v2["solid"] and r5.ground_id == v2["id"], "unter Ada bleibt die Ranke stehen")

	# Kranhaken trägt die Figur
	var r6 := _empty_run()
	r6.fog_y = 1.0e6
	var h := _place(r6, D.Plat.HOOK, 180, -40, 48.0)
	h["range"] = 50.0
	h["speed"] = 1.0
	h["phase"] = 0.0
	r6.time = 0.0
	_land_on(r6, h)
	var off: float = r6.pos.x - h["x"]
	_steps(r6, 60)
	check(r6.on_ground and r6.ground_id == h["id"] and absf((r6.pos.x - h["x"]) - off) < 0.5 and absf(h["x"] - h["base_x"]) > 10.0, "Kranhaken fährt mit der Figur")
	# Lastenkorb
	var lf := _place(r6, D.Plat.LIFT, 80, -120, 48.0)
	lf["range"] = 30.0
	lf["speed"] = 2.0
	_land_on(r6, lf)
	var y0: float = lf["y"]
	_steps(r6, 40)
	check(r6.ground_id == lf["id"] and absf(r6.pos.y - lf["y"]) < 0.01 and absf(lf["y"] - y0) > 3.0, "Lastenkorb fährt auf und ab mit der Figur")

	# Kiste von unten anstoßen
	var r7 := _empty_run()
	r7.fog_y = 1.0e6
	r7.time = -1.0e6
	var crate := r7.add_crate(200, -44, D.Item.BOOTS)
	r7.pos = Vector2(208, 0)
	r7.in_jump_pressed = true
	r7.in_jump_held = true
	var bumped_y := 0.0
	for i in 60:
		r7.step(DT)
		r7.in_jump_pressed = false
		bumped_y = minf(bumped_y, r7.pos.y)
	check(crate["used"] and bumped_y > -30.0 - 0.1 - 1.0, "Kiste stoppt den Sprung (Kopf an der Unterkante) und öffnet sich")
	var found := false
	for it: Dictionary in r7.pickups:
		if it["kind"] == D.Item.BOOTS:
			found = true
	check(found, "aus der Kiste kommen die Sprungstiefel")
	# auf der Kiste stehen
	r7.pos = Vector2(208, -80)
	r7.prev_pos = r7.pos
	r7.vel = Vector2.ZERO
	_steps(r7, 60)
	check(r7.on_ground and r7.ground_id == -2 and is_equal_approx(r7.pos.y, -44.0), "man kann auf einer Kiste stehen")
	# Wand
	r7.pos = Vector2(D.PLAY_L + 20.0, 0)
	r7.in_x = -1.0
	_steps(r7, 60)
	r7.in_x = 0.0
	check(is_equal_approx(r7.pos.x, D.PLAY_L + r7.half_w), "Fassade hält die Figur im Spielfeld")
	# Matratze
	var r8 := _empty_run()
	r8.fog_y = 1.0e6
	r8.time = -1.0e6
	var mp := _place(r8, D.Plat.STEEL, 160, -40, 64.0)
	r8.add_spring(mp, 20.0)
	r8.pos = Vector2(188, -80)
	r8.prev_pos = r8.pos
	var top := 0.0
	r8.in_jump_held = true
	for i in 120:
		r8.step(DT)
		top = minf(top, r8.pos.y)
	check(top < -150.0, "Matratze schleudert hoch (%.0f px)" % (-top))


# --- Gegner ------------------------------------------------------------------------------------

func _test_foes() -> void:
	print("Gegner")
	var r := _empty_run()
	r.fog_y = 1.0e6
	r.time = -1.0e6
	var p := _place(r, D.Plat.STEEL, 150, -40, 96.0)
	var m := r.add_foe(D.Foe.MUTANT, 190, -40, p)
	r.pos = Vector2(m["x"] + 6.0, -100)
	r.prev_pos = r.pos
	var hearts := r.hearts
	for i in 60:
		r.step(DT)
		if m["dead"]:
			break
	check(m["dead"] and r.hearts == hearts and r.vel.y < 0.0, "Draufspringen besiegt den Mutanten und federt")
	check(r.kill_pts == D.PTS_MUTANT, "100 Punkte")
	# zweiter Gegner ohne Landung: Serie × 2
	var m2 := r.add_foe(D.Foe.MUTANT, 0.0, -40, p)
	m2["offx"] = -1000.0
	for i in 120:
		r.step(DT)
		if r.vel.y > 60.0:
			break
	m2["offx"] = r.pos.x - 6.0 - p["x"]
	for i in 120:
		r.step(DT)
		if m2["dead"]:
			break
	check(m2["dead"] and r.kill_pts == D.PTS_MUTANT * 3, "zweiter ohne Landung zählt doppelt (Serie)")
	# seitlich: Schaden
	var r2 := _empty_run()
	r2.fog_y = 1.0e6
	r2.time = -1.0e6
	var p2 := _place(r2, D.Plat.STEEL, 150, -40, 96.0)
	_land_on(r2, p2)
	var m3 := r2.add_foe(D.Foe.MUTANT, 200, -40, p2)
	m3["offx"] = 50.0
	m3["dir"] = -1
	r2.pos.x = 170.0
	r2.in_x = 1.0
	for i in 90:
		r2.step(DT)
		if r2.hearts < 3:
			break
	r2.in_x = 0.0
	check(r2.hearts == 2 and not m3["dead"] and r2.invuln > 1.0, "seitlich berührt kostet ein Herz, danach kurz unverwundbar")
	var h2 := r2.hearts
	_steps(r2, 30)
	check(r2.hearts == h2, "während der Unverwundbarkeit kein weiterer Schaden")
	# Dornen
	var r3 := _empty_run()
	r3.fog_y = 1.0e6
	r3.time = -1.0e6
	var p3 := _place(r3, D.Plat.STEEL, 150, -40, 96.0)
	var t := r3.add_foe(D.Foe.THORN, 160, -40, p3)
	r3.pos = Vector2(166, -90)
	r3.prev_pos = r3.pos
	_steps(r3, 60)
	check(r3.hearts == 2 and not t["dead"], "Dornen kann man nicht zertreten – Schaden")
	var r4 := _empty_run("ada")
	r4.fog_y = 1.0e6
	r4.time = -1.0e6
	var p4 := _place(r4, D.Plat.STEEL, 150, -40, 96.0)
	r4.add_foe(D.Foe.THORN, 160, -40, p4)
	r4.pos = Vector2(166, -90)
	r4.prev_pos = r4.pos
	_steps(r4, 60)
	check(r4.hearts == r4.max_hearts, "Ada: Dornen harmlos")
	# Krähe stößt herab
	var r5 := _empty_run()
	r5.fog_y = 1.0e6
	r5.time = -1.0e6
	r5.max_m = 100
	var crow := r5.add_foe(D.Foe.CROW, 140, r5.pos.y - 70.0, {})
	crow["dir"] = 1
	var dived := false
	for i in 300:
		r5.step(DT)
		if crow["state"] == 1:
			dived = true
		if r5.hearts < 3:
			break
	check(dived, "Krähe stößt auf die Figur herab")
	check(r5.hearts == 2, "Krähe trifft")


# --- Herzen, Absturz, Ende ------------------------------------------------------------------------

func _test_hearts() -> void:
	print("Herzen und Absturz")
	var r := _new_run("kim", 77)
	var bot := JPBot.new()
	for i in 90 * 20:
		bot.drive(r)
		r.step(DT)
		r.hearts = r.max_hearts
	check(r.max_m > 20, "Bot ist geklettert (%d m)" % r.max_m)
	r.events.clear()
	r.hearts = 3
	r.invuln = 0.0
	r.pos = Vector2(D.WORLD_W * 0.5, r.cam_top + D.VIEW_H + 40.0)
	r.prev_pos = r.pos
	r.on_ground = false
	r.step(DT)
	var fell := false
	var resp := false
	for e: Dictionary in r.events:
		if e["t"] == "fall":
			fell = true
		if e["t"] == "respawn":
			resp = true
	check(fell and resp and r.hearts == 2, "Absturz kostet ein Herz und es geht weiter")
	var gp := r.platform_by_id(r.ground_id)
	check(r.on_ground and not gp.is_empty() and gp["main"] and r.pos.y > r.cam_top and r.pos.y < r.cam_top + D.VIEW_H, "weiter auf einer Hauptplattform im Bild")
	check(r.invuln >= 1.9 and r.fog_y >= r.pos.y + D.FOG_RESPAWN_GAP - 0.1, "danach unverwundbar, Nebel mit Abstand darunter")
	check(r.snap_view, "Darstellung springt (keine Interpolation über den Versatz)")
	# Rettungsbrett, wenn nichts passt
	var r2 := _empty_run()
	r2.cam_top = -1000.0
	r2.fog_y = 0.0
	r2.pos = Vector2(200, r2.cam_top + D.VIEW_H + 40.0)
	r2.step(DT)
	var gp2 := r2.platform_by_id(r2.ground_id)
	check(not gp2.is_empty() and gp2["type"] == D.Plat.RESCUE, "ohne passende Plattform: Rettungsbrett")
	_steps(r2, int((D.RESCUE_LIFE + 1.0) * 90.0))
	check(gp2["state"] == 2, "das Rettungsbrett zerbricht nach %d s" % int(D.RESCUE_LIFE))
	# Deckel, Dose, Ende
	var r3 := _empty_run()
	r3.fog_y = 1.0e6
	r3.shield = true
	r3.hurt(r3.pos.x + 5.0, "test")
	check(r3.hearts == 3 and not r3.shield, "Mülltonnendeckel fängt einen Treffer ab")
	r3.invuln = 0.0
	r3.hurt(r3.pos.x + 5.0, "test")
	check(r3.hearts == 2, "danach wieder Schaden")
	r3.add_pickup(D.Item.CAN, r3.pos.x, r3.pos.y - 6.0)
	r3.step(DT)
	check(r3.hearts == 3, "Konservendose gibt ein Herz zurück")
	r3.add_pickup(D.Item.CAN, r3.pos.x, r3.pos.y - 6.0)
	r3.step(DT)
	check(r3.hearts == 3 and r3.bonus_pts == D.PTS_FULL_CAN, "volle Herzen: Dose gibt Punkte")
	r3.invuln = 0.0
	r3.hearts = 1
	r3.hurt(r3.pos.x + 5.0, "test")
	check(r3.over and r3.hearts == 0, "ohne Herzen ist der Lauf vorbei")
	var y0 := r3.pos.y
	_steps(r3, 90)
	check(r3.pos.y > y0, "Figur fällt aus dem Bild")


# --- Nebel ----------------------------------------------------------------------------------------

func _test_fog() -> void:
	print("Giftnebel")
	var r := _empty_run()
	_steps(r, int((D.FOG_DELAY - 0.5) * 90.0))
	check(not r.fog_active, "ruht die ersten %d s" % int(D.FOG_DELAY))
	_steps(r, 90)
	check(r.fog_active and r.fog_y < D.FOG_START_Y, "steigt danach")
	check(r.fog_y <= r.cam_top + D.VIEW_H + D.FOG_BAND + 0.01, "bleibt höchstens %d px unter dem Bildrand" % int(D.FOG_BAND))
	var hits := 0
	for i in 90 * 30:
		r.step(DT)
		for e: Dictionary in r.events:
			if e["t"] == "fog_hurt":
				hits += 1
		r.events.clear()
		if r.over:
			break
	check(hits >= 1, "wer stehen bleibt, wird vom Nebel erwischt")
	check(r.over, "Nebel kann den Lauf beenden")
	check(_new_run().fog_speed() < D.FOG_SPEED + 0.01, "am Anfang %.0f px/s" % D.FOG_SPEED)
	var hi := _new_run()
	hi.max_m = 1000
	check(hi.fog_speed() > D.FOG_SPEED * 2.0, "in 1000 m mehr als doppelt so schnell (%.0f px/s)" % hi.fog_speed())
	# Gasmaske
	var m := _empty_run()
	m.mask_t = 5.0
	m.fog_y = -100.0
	m.time = -1.0e6
	_steps(m, 90 * 3)
	check(m.hearts == 3, "Gasmaske schützt")
	# Botanikerin: verzögert
	var a := _empty_run("ada")
	a.fog_y = -100.0
	a.fog_active = true
	_steps(a, 90)
	var h1 := a.hearts
	_steps(a, 90)
	check(h1 == 3 and a.hearts < 3, "Ada: Nebel wirkt erst nach %.1f s" % D.BOTANIST_FOG_DELAY)


# --- Gegenstände und Figuren -----------------------------------------------------------------------

func _test_items_and_characters() -> void:
	print("Gegenstände und Figuren")
	var r := _empty_run()
	r.fog_y = 1.0e6
	r.time = -1.0e6
	r.boots_t = 10.0
	r.in_jump_pressed = true
	r.in_jump_held = true
	var top := 0.0
	for i in 120:
		r.step(DT)
		r.in_jump_pressed = false
		top = minf(top, r.pos.y)
	check(-top > 85.0, "Sprungstiefel: deutlich höher (%.0f px)" % (-top))
	# Raketenrucksack
	var k := _empty_run()
	k.fog_y = 1.0e6
	k.time = -1.0e6
	k.add_pickup(D.Item.ROCKET, k.pos.x, k.pos.y - 6.0)
	var p := _place(k, D.Plat.STEEL, 150, -400, 96.0)
	var foe := k.add_foe(D.Foe.THORN, k.pos.x - 6.0, -400, p)
	_steps(k, int(D.ROCKET_TIME * 90.0) - 5)
	check(k.pos.y < -800.0 and k.hearts == 3, "Raketenrucksack fliegt weit hoch (%.0f m)" % (-k.pos.y / 16.0))
	check(foe["dead"], "und räumt Gegner im Weg ab")
	# Kronkorken
	var c := _empty_run()
	c.add_pickup(D.Item.CAP, c.pos.x, c.pos.y - 6.0)
	c.step(DT)
	check(c.caps == 1 and c.score() == D.PTS_CAP, "Kronkorken: +1, 25 Punkte")
	# R-7: Magnet und Gleiten
	var rob := _empty_run("r7")
	rob.add_pickup(D.Item.CAP, rob.pos.x + 40.0, rob.pos.y - 6.0)
	_steps(rob, 60)
	check(rob.caps == 1, "R-7 zieht Kronkorken an")
	var g := _empty_run("r7")
	g.fog_y = 1.0e6
	g.time = -1.0e6
	g.pos = Vector2(200, -200)
	g.on_ground = false
	g.in_jump_held = true
	_steps(g, 60)
	check(g.vel.y <= D.HOVER_FALL + 0.1 and g.hovering, "R-7 gleitet mit gehaltenem A")
	# Bruno: Doppelsprung, klein
	var b := _empty_run("bruno")
	b.fog_y = 1.0e6
	b.time = -1.0e6
	check(b.height < D.HEIGHT, "Bruno ist kleiner")
	b.in_jump_pressed = true
	b.in_jump_held = true
	b.step(DT)
	b.in_jump_pressed = false
	_steps(b, 25)
	b.in_jump_pressed = true
	b.step(DT)
	b.in_jump_pressed = false
	check(b.vel.y < -250.0, "Bruno springt in der Luft ein zweites Mal")
	var kim := _empty_run()
	kim.in_jump_pressed = true
	kim.step(DT)
	kim.in_jump_pressed = false
	_steps(kim, 25)
	var vy := kim.vel.y
	kim.in_jump_pressed = true
	kim.step(DT)
	check(kim.vel.y > vy, "Kim hat keinen Doppelsprung")
	check(_new_run("rocco").hearts == 4 and _new_run("mila").hearts == 2, "Herzen je Figur")


# --- Ereignisse ------------------------------------------------------------------------------------

func _test_events() -> void:
	print("Ereignisse")
	var r := _empty_run()
	r.ev_cool = 0.0
	r.crow_cool = 0.0
	r.fog_y = 1.0e6
	r.time = -1.0e6
	_steps(r, 10)
	check(r.ev == D.Ev.NONE and r.foes.is_empty(), "unten in der Stadt noch keine Ereignisse und Krähen")
	r.max_m = 100
	r.crow_cool = 0.0
	_steps(r, 2)
	var crows := 0
	for f: Dictionary in r.foes:
		if f["kind"] == D.Foe.CROW:
			crows += 1
	check(crows == 1, "ab %d m kommen Krähen" % D.CROWS_FROM)
	# Böe
	var g := _empty_run()
	g.fog_y = 1.0e6
	g.time = -1.0e6
	g.max_m = 250
	g.ev = D.Ev.GUST
	g.ev_phase = 2
	g.ev_dir = 1
	g.ev_t = 0.0
	var x0 := g.pos.x
	_steps(g, 90)
	check(g.pos.x > x0 + 20.0, "Böe schiebt die Figur (%.0f px)" % (g.pos.x - x0))
	var rg := _empty_run("rocco")
	rg.fog_y = 1.0e6
	rg.time = -1.0e6
	rg.ev = D.Ev.GUST
	rg.ev_phase = 2
	rg.ev_dir = 1
	var rx0 := rg.pos.x
	_steps(rg, 90)
	check(rg.pos.x - rx0 < (g.pos.x - x0) * 0.75, "Rocco wird weniger geschoben")
	# Trümmer
	var d := _empty_run()
	d.fog_y = 1.0e6
	d.time = -1.0e6
	d.max_m = 150
	d.ev_cool = 0.0
	d.ev_rng.seed = 3
	while d.ev != D.Ev.DEBRIS:
		d.ev = D.Ev.NONE
		d.ev_phase = 0
		d.ev_cool = 0.0
		d.debris.clear()
		d.step(DT)
	check(d.debris.size() >= 3, "Trümmerregen: mehrere Brocken mit Warnung (%d)" % d.debris.size())
	for b: Dictionary in d.debris:
		b["x"] = d.pos.x
		b["delay"] = 0.0
	var hurt := false
	for i in 90 * 4:
		d.step(DT)
		if d.hearts < 3:
			hurt = true
			break
	check(hurt, "ein Brocken trifft die Figur")
	# Stromausfall
	var bo := _empty_run()
	bo.fog_y = 1.0e6
	bo.time = -1.0e6
	bo.ev = D.Ev.BLACKOUT
	bo.ev_phase = 2
	_steps(bo, 90)
	check(bo.dark > 0.99, "Stromausfall: es wird dunkel")
	_steps(bo, int(D.BLACKOUT_TIME * 90.0) + 120)
	check(bo.ev == D.Ev.NONE and bo.dark < 0.01, "danach wieder hell")
	# Häufigkeit: in 5 Minuten bei 600 m mehrere Ereignisse aller Arten
	var e := _empty_run()
	e.fog_y = 1.0e6
	e.time = -1.0e6
	e.max_m = 600
	e.ev_cool = 2.0
	var seen := {}
	for i in 90 * 300:
		e.step(DT)
		for ev: Dictionary in e.events:
			if ev["t"] == "ev_warn":
				seen[int(ev["ev"])] = int(seen.get(int(ev["ev"]), 0)) + 1
		e.events.clear()
		e.max_m = 600
		e.hearts = 3
	check(seen.size() == 3, "bei 600 m kommen Böen, Trümmer und Stromausfall vor %s" % str(seen))


# --- Punkte -----------------------------------------------------------------------------------------

func _test_score() -> void:
	print("Punkte")
	var r := _empty_run()
	r.pos.y = -100.0 * 16.0 - 1.0
	r.step(DT)
	var milestone := false
	for e: Dictionary in r.events:
		if e["t"] == "milestone" and int(e["m"]) == 100:
			milestone = true
	check(milestone and r.max_m >= 100, "Höhenmarke bei 100 m")
	check(r.score() == r.max_m * D.PTS_PER_M + D.PTS_MILESTONE, "Punkte = Höhe × 10 + 500 je 100 m")
	var zone := false
	for e: Dictionary in r.events:
		if e["t"] == "zone":
			zone = true
	r.pos.y = -130.0 * 16.0
	r.events.clear()
	r.step(DT)
	for e: Dictionary in r.events:
		if e["t"] == "zone" and int(e["zone"]) == 1:
			zone = true
	check(zone, "neue Zone ab 120 m")


# --- Bot ---------------------------------------------------------------------------------------------

func _test_bot() -> void:
	print("Bot (Schaffbarkeit und Rechenzeit)")
	var times: Array[int] = []
	var all_ok := true
	var heights := []
	for s in [1, 2, 3, 4]:
		var r := _new_run("kim", s)
		var bot := JPBot.new()
		var best := 0
		var since := 0.0
		var worst_stall := 0.0
		for i in 90 * 200:
			bot.drive(r)
			var t0 := Time.get_ticks_usec()
			r.step(DT)
			times.append(Time.get_ticks_usec() - t0)
			r.events.clear()
			r.hearts = r.max_hearts
			if r.max_m > best:
				best = r.max_m
				since = 0.0
			since += DT
			worst_stall = maxf(worst_stall, since)
		heights.append(r.max_m)
		if r.max_m < 350 or worst_stall > 20.0:
			all_ok = false
		print("    Saat %d: %d m in 200 s, längster Stillstand %.0f s, %d Abstürze, %d Treffer" % [s, r.max_m, worst_stall, r.falls, r.hits])
	check(all_ok, "Bot klettert in jeder Welt stetig (über 350 m in 200 s) %s" % str(heights))
	times.sort()
	var avg := 0.0
	for t: int in times:
		avg += t
	avg /= times.size()
	var p99: int = times[int(times.size() * 0.99)]
	print("    Takt Ø %.0f µs, 99. Perzentil %d µs, höchstens %d µs" % [avg, p99, times[-1]])
	check(avg < 1000.0 and p99 < 3000, "Rechenzeit je Takt klein (Ø %.0f µs, 99 %% %d µs)" % [avg, p99])
	# echte Herzen: wie weit kommt der (Gegnern nicht ausweichende) Bot?
	var real := []
	for s in [21, 22, 23, 24, 25, 26]:
		var r := _new_run("kim", s)
		var bot := JPBot.new()
		for i in 90 * 600:
			bot.drive(r)
			r.step(DT)
			r.events.clear()
			if r.over:
				break
		real.append(r.max_m)
	print("    mit echten Herzen: %s m" % str(real))
	var sum := 0
	for v: int in real:
		sum += v
	check(sum / real.size() >= 60, "mit echten Herzen im Schnitt über 60 m")


# --- Echte Spielszene -----------------------------------------------------------------------------

func _press(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await physics_frame


func _test_scene() -> void:
	print("Spielszene")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var g: Node = load("res://games/jumpocalypse/jumpocalypse.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.use_save(SAVE)
	check(g.state == g.State.TITLE and g.title_root.visible and g.title_menu.active, "startet mit dem Titelbild")
	check(g.demo != null and g.view.run == g.demo, "Vorführung läuft im Hintergrund")
	var t0: float = g.demo.time
	for i in 20:
		await physics_frame
	check(absf(g.demo.time - t0 - 20.0 * DT) < 2.5 * DT, "Vorführung: genau ein Takt je Physiktakt")
	# Figurenwahl: gesperrte Figuren lassen sich nicht wählen
	g._on_title(1)
	await process_frame
	check(g.state == g.State.SELECT and g.select.visible, "Figurenwahl öffnet")
	await _press("sh_right")
	check(g.select.index == 1, "rechts wählt Rocco")
	await _press("sh_accept")
	check(g.state == g.State.SELECT and g.char_id == "kim", "gesperrter Rocco lässt sich nicht wählen")
	await _press("sh_back")
	check(g.state == g.State.TITLE, "B zurück zum Titelbild")
	# Spielen mit A
	await _press("sh_accept")
	check(g.state == g.State.PLAY and g.run != null and g.hud.visible and not g.title_root.visible, "Spielen startet einen Lauf")
	for i in 30:
		await physics_frame
	var rt: float = g.run.time
	for i in 30:
		await physics_frame
	check(absf(g.run.time - rt - 30.0 * DT) < 2.5 * DT, "im Spiel genau ein Takt je Physiktakt")
	Input.action_press("jp_jump")
	await physics_frame
	await physics_frame
	var vy: float = g.run.vel.y
	Input.action_release("jp_jump")
	check(vy < -200.0, "A springt")
	for i in 60:
		await physics_frame
	Input.action_press("jp_right")
	for i in 30:
		await physics_frame
	Input.action_release("jp_right")
	check(g.run.vel.x > 50.0 or g.run.pos.x > D.WORLD_W * 0.5 + 20.0, "Steuerkreuz rechts läuft nach rechts")
	# Pause
	await _press("jp_pause")
	check(g.state == g.State.PAUSE and g.pause_menu.active, "Start pausiert")
	var pt: float = g.run.time
	for i in 20:
		await physics_frame
	check(is_equal_approx(g.run.time, pt), "in der Pause steht der Lauf")
	await _press("sh_accept")
	check(g.state == g.State.PLAY, "Weiter")
	# Freischalten während des Laufs
	g.run.pos.y = -151.0 * 16.0
	g.run.prev_pos = g.run.pos
	g.run.cam_top = g.run.pos.y - 160.0
	g.run.fog_y = g.run.pos.y + 200.0
	await physics_frame
	await physics_frame
	check(g.best_m >= 150 and g.unlocked_now.has("Rocco"), "bei 150 m wird Rocco freigeschaltet")
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	check(int(cfg.get_value("rekorde", "hoehe", 0)) >= 150, "Freischaltung sofort gespeichert")
	# Ende des Laufs
	g.run.invuln = 0.0
	g.run.shield = false
	g.run.hearts = 1
	g.run.hurt(g.run.pos.x + 4.0, "test")
	for i in 160:
		await physics_frame
	check(g.state == g.State.RESULT and g.result_root.visible and g.result_menu.active, "ohne Herzen: Ergebnis")
	check(g.new_record and g.result_title.text == "Neuer Rekord!", "neuer Rekord angezeigt")
	cfg = ConfigFile.new()
	cfg.load(SAVE)
	check(int(cfg.get_value("statistik", "laeufe", 0)) == 1 and int(cfg.get_value("figuren", "hoehe_kim", 0)) >= 150, "Lauf und Rekord der Figur gespeichert")
	# Figur wählen aus dem Ergebnis → startet mit Rocco
	await _press("sh_down")
	await _press("sh_accept")
	check(g.state == g.State.SELECT, "Ergebnis: Figur wählen")
	await _press("sh_right")
	await _press("sh_accept")
	check(g.state == g.State.PLAY and g.run.chara["id"] == "rocco" and g.run.hearts == 4, "Rocco ist wählbar und startet mit 4 Herzen")
	# Neu starten aus der Pause, dann zum Titelbild
	await _press("jp_pause")
	g.pause_menu.index = 3
	await _press("sh_accept")
	check(g.state == g.State.TITLE and g.view.run == g.demo, "Pause → Titelbild")
	cfg = ConfigFile.new()
	cfg.load(SAVE)
	check(String(cfg.get_value("figuren", "auswahl", "")) == "rocco", "gewählte Figur wird gespeichert")
	# Steuerung
	g._on_title(2)
	await process_frame
	check(g.state == g.State.HELP and g.help_root.visible, "Steuerung öffnet")
	await process_frame
	await _press("sh_back")
	check(g.state == g.State.TITLE and not g.help_root.visible, "Steuerung schließt mit B")
	# Physik-Interpolation: alles, was pro Bild bewegt wird, ist ausgenommen
	check(not g.view.is_physics_interpolated() and not g.view.world.is_physics_interpolated() and not g.view.fx_root.is_physics_interpolated(), "Darstellung ohne Godots Physik-Interpolation (eigene)")
	check(not g.hud.is_physics_interpolated(), "Anzeige ohne Physik-Interpolation")
	# neue Instanz liest den Stand
	var g2: Node = load("res://games/jumpocalypse/jumpocalypse.tscn").instantiate()
	root.add_child(g2)
	await process_frame
	g2.use_save(SAVE)
	check(g2.best_m >= 150 and g2.char_id == "rocco", "Rekord und Figur bleiben beim nächsten Start")
	g2.queue_free()
	g.queue_free()
	await process_frame


# --- Code ----------------------------------------------------------------------------------------------

func _test_code() -> void:
	print("Code")
	var dir := DirAccess.open("res://games/jumpocalypse")
	var names_found := []
	var multimesh := false
	for f in dir.get_files():
		if not f.ends_with(".gd"):
			continue
		var src := FileAccess.get_file_as_string("res://games/jumpocalypse/" + f).to_lower()
		for n in ["doodle", "mario", "fallout", "nintendo", "icy tower"]:
			if src.contains(n):
				names_found.append("%s in %s" % [n, f])
		if src.contains("multimeshinstance") or src.contains("shadermaterial") or src.contains("shader_type"):
			multimesh = true
	check(names_found.is_empty(), "keine Namen fremder Spiele im Code %s" % str(names_found))
	check(not multimesh, "normales Canvas-Zeichnen (kein MultiMesh, keine eigenen Shader)")


func _test_sounds() -> void:
	print("Klänge")
	var names := ["jp_menu_move", "jp_menu_accept", "jp_menu_back", "jp_locked", "jp_jump", "jp_double", "jp_land", "jp_stomp", "jp_spring",
		"jp_hurt", "jp_fog", "jp_fall", "jp_respawn", "jp_shield", "jp_death", "jp_cap", "jp_item", "jp_rocket", "jp_crate", "jp_bump",
		"jp_crack", "jp_crumble", "jp_vine", "jp_creak", "jp_caw", "jp_warn", "jp_debris", "jp_gust", "jp_blackout", "jp_thunder",
		"jp_milestone", "jp_unlock", "jp_record", "music_jumpocalypse"]
	var missing := []
	for n: String in names:
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(missing.is_empty(), "alle %d Klänge vorhanden %s" % [names.size(), str(missing)])
	var src := FileAccess.get_file_as_string("res://games/jumpocalypse/jumpocalypse.gd") + FileAccess.get_file_as_string("res://games/jumpocalypse/jp_menu.gd") + FileAccess.get_file_as_string("res://games/jumpocalypse/jp_select.gd")
	var unused := []
	for n: String in names:
		if not src.contains("\"%s\"" % n) and n != "music_jumpocalypse":
			unused.append(n)
	check(unused.is_empty(), "jeder Klang wird benutzt %s" % str(unused))
	var m: AudioStreamWAV = load("res://audio/music_jumpocalypse.wav")
	check(m != null and m.get_length() > 20.0, "Musik ca. 25 s")
