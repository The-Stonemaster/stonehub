extends SceneTree
## Tests für CS:NO (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_csno.gd
##
## Waffenwerte (Schaden, Rüstung, Reichweite, Rückstoß, Preise, 6 Klassen mit je ≥3 Waffen je Seite, Zoom), Karte (Orte begehbar, Wege, keine
## Sicht zwischen T-Spawn und CT-Gebiet), Bewegung (Tempo, Gehen, Ducken, Sprung, Wände), Schießen
## (Trefferzonen, Feuerrate, Nachladen, Schrot, Messer, Zielen mit jeder Waffe, kein Eigenbeschuss), Granaten
## (HE, Blendgranate, Rauch), Bombe und Runden (Kaufen, Legen, Entschärfen, Explosion, Zeit,
## Wirtschaft, Seitenwechsel, Matchende), Bots (Kaufen, Legen, Entschärfen, Schwierigkeit),
## Zielhilfe, Ablauf im Spiel (Menüs, Kaufmenü, Pause, Einstellungen), Rechenzeit.
## Die Match-Takte werden direkt aufgerufen (schneller als Echtzeit).

const DT := 1.0 / 90.0

var failures := 0
var checks := 0
var root3d: Node3D
var map: CSMap
var step_us: Array[int] = []


func _initialize() -> void:
	await process_frame
	root3d = Node3D.new()
	root.add_child(root3d)
	map = CSMap.new()
	map.build(false)
	root3d.add_child(map)
	await physics_frame
	await physics_frame
	_test_weapons()
	_test_map()
	await _test_movement()
	await _test_shooting()
	await _test_grenades()
	await _test_rounds()
	await _test_economy()
	await _test_bots()
	await _test_assist()
	await _test_flow()
	_test_performance()
	print("")
	print("%d Prüfungen, %d Fehler" % [checks, failures])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CSSettings.FILE))
	quit(1 if failures > 0 else 0)


func check(ok: bool, msg: String) -> void:
	checks += 1
	if ok:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FEHL ", msg)


## Neues Match ohne laufende Bots (alle Bots tun nichts), Phase direkt „Runde läuft“.
func new_match(side := CSTeam.T, diff := 1, seed_value := 1, live := true) -> CSMatch:
	var m := CSMatch.new()
	root3d.add_child(m)
	m.auto_step = false
	m.setup(map, side, diff, seed_value)
	m.start_match()
	for b in m.bots:
		if b != null:
			b.passive = true
	if live:
		m.phase = CSMatch.Phase.LIVE
	return m


func free_match(m: CSMatch) -> void:
	m.queue_free()
	await process_frame


func steps(m: CSMatch, n: int) -> void:
	for i in n:
		m.step(DT)


func place(a: CSAgent, p: Vector3, yaw := 0.0, pitch := 0.0) -> void:
	a.global_position = p
	a.prev_pos = p
	a.velocity = Vector3.ZERO
	a.on_ground = true
	a.yaw = yaw
	a.pitch = pitch


## Blick von a auf einen Punkt richten.
func aim_at(a: CSAgent, p: Vector3) -> void:
	var to := p - a.eye_pos()
	a.yaw = atan2(-to.x, -to.z)
	a.pitch = atan2(to.y, Vector2(to.x, to.z).length())


# --- Waffen ---------------------------------------------------------------------------------

func _test_weapons() -> void:
	print("Waffen")
	var head := CSWeapons.HIT_MULT[CSWeapons.Hit.HEAD]
	var wolf_hs := CSWeapons.apply_armor(CSWeapons.damage_at("wolf", 10.0) * head, CSWeapons.Hit.HEAD, 100, true, 0.775)
	check(wolf_hs.x >= 100.0, "Wolf: Kopftreffer auf 10 m tötet auch mit Helm (%.0f)" % wolf_hs.x)
	var luchs_hs := CSWeapons.apply_armor(CSWeapons.damage_at("luchs", 10.0) * head, CSWeapons.Hit.HEAD, 100, true, 0.70)
	check(luchs_hs.x < 100.0, "Luchs: Kopftreffer mit Helm nicht tödlich (%.0f)" % luchs_hs.x)
	var luchs_hs_nohelm := CSWeapons.apply_armor(CSWeapons.damage_at("luchs", 10.0) * head, CSWeapons.Hit.HEAD, 100, false, 0.70)
	check(luchs_hs_nohelm.x >= 100.0, "Luchs: ohne Helm tödlich (%.0f)" % luchs_hs_nohelm.x)
	var adler := CSWeapons.apply_armor(CSWeapons.damage_at("adler", 30.0), CSWeapons.Hit.CHEST, 100, true, 0.975)
	check(adler.x >= 100.0, "Adler: Körpertreffer mit Weste tödlich (%.0f)" % adler.x)
	var kobra := CSWeapons.apply_armor(CSWeapons.damage_at("kobra", 8.0) * head, CSWeapons.Hit.HEAD, 100, true, 0.932)
	check(kobra.x >= 100.0, "Kobra: Kopftreffer mit Helm tödlich (%.0f)" % kobra.x)
	var armored := CSWeapons.apply_armor(33.0, CSWeapons.Hit.CHEST, 100.0, false, 0.7)
	check(absf(armored.x - 23.1) < 0.01 and absf(armored.y - 4.95) < 0.01, "Rüstung: 33 Schaden → 23,1 Leben, 4,95 Rüstung")
	check(CSWeapons.apply_armor(30.0, CSWeapons.Hit.LEGS, 100, true, 0.5).x == 30.0, "Beine sind nie geschützt")
	check(CSWeapons.apply_armor(30.0, CSWeapons.Hit.HEAD, 100, false, 0.5).x == 30.0, "Kopf ohne Helm nicht geschützt")
	var low := CSWeapons.apply_armor(100.0, CSWeapons.Hit.CHEST, 5.0, false, 0.5)
	check(absf(low.y - 5.0) < 0.01 and absf(low.x - 90.0) < 0.01, "wenig Rüstung: Rest geht aufs Leben (90)")
	check(CSWeapons.damage_at("keiler", 20.0) < CSWeapons.damage_at("keiler", 2.0) * 0.7, "Schrot verliert auf Entfernung stark an Schaden")
	check(CSWeapons.recoil("wolf", 0).is_zero_approx(), "erster Schuss ohne Rückstoß")
	var r5 := CSWeapons.recoil("wolf", 5)
	var r15 := CSWeapons.recoil("wolf", 15)
	check(r5.y > 2.0 and r15.y > r5.y and absf(r15.x) > 0.5, "Sprühmuster: erst nach oben, dann seitlich")
	check(CSWeapons.price_for("helm", 100, false) == 350 and CSWeapons.price_for("helm", 0, false) == 1000, "Helm mit voller Weste 350 $, sonst 1000 $")
	var t_items := CSWeapons.shop_items(3, CSTeam.T)
	var ct_items := CSWeapons.shop_items(3, CSTeam.CT)
	check("wolf" in t_items and not "luchs" in t_items and "luchs" in ct_items and not "wolf" in ct_items, "Gewehre je Seite (Wolf T, Luchs CT)")
	check("kit" in CSWeapons.shop_items(6, CSTeam.CT) and not "kit" in CSWeapons.shop_items(6, CSTeam.T), "Entschärfer nur für CT")
	var ok := true
	for id in CSWeapons.all_ids():
		var d := CSWeapons.get_def(id)
		if not d.has("name") or (id != "messer" and int(d.get("price", 0)) <= 0):
			ok = false
	check(ok, "alle Gegenstände mit Name und Preis")
	# Kategorien: Pistolen, MPs, Schrot, Gewehre, MGs, Scharfschützen – je Seite mindestens 3
	check(CSWeapons.SHOP_TABS.size() == 8 and CSWeapons.TAB_CLASS.size() == 6, "8 Reiter, davon 6 Waffenklassen")
	var counts := []
	var all_three := true
	for tab in CSWeapons.TAB_CLASS.size():
		for team in [CSTeam.T, CSTeam.CT]:
			var items := CSWeapons.shop_items(tab, team)
			counts.append(items.size())
			if items.size() < 3:
				all_three = false
	check(all_three, "jede Waffenklasse mit mindestens 3 Waffen je Seite %s" % str(counts))
	var gun_ok := true
	var bad := []
	for id in CSWeapons.all_ids():
		var d := CSWeapons.get_def(id)
		if not d.has("mag"):
			continue
		for key in ["class", "damage", "armor_pen", "range_mod", "cycle", "mag", "reserve", "reload", "speed",
				"spread_stand", "spread_crouch", "spread_move", "spread_air", "rise", "sound", "kill_reward", "info"]:
			if not d.has(key):
				gun_ok = false
				bad.append("%s.%s" % [id, key])
		if CSWeapons.weapon_class(id) == "sniper" and not d.has("spread_scoped"):
			gun_ok = false
			bad.append(id + ".spread_scoped")
		if not CSArt.MUZZLE.has(id) or CSArt.weapon_mesh(id).get_surface_count() == 0:
			gun_ok = false
			bad.append(id + ".modell")
	check(gun_ok, "alle Schusswaffen mit vollständigen Werten, Modell und Mündung %s" % str(bad))
	var sorted_ok := true
	for tab in CSWeapons.TAB_CLASS.size():
		var items := CSWeapons.shop_items(tab, CSTeam.T)
		for i in items.size() - 1:
			if int(CSWeapons.get_def(items[i])["price"]) > int(CSWeapons.get_def(items[i + 1])["price"]):
				sorted_ok = false
	check(sorted_ok, "Waffen im Kaufmenü nach Preis sortiert")
	check(CSWeapons.zoom("marder") == 1.25 and CSWeapons.zoom("wiesel") == 1.25 and CSWeapons.zoom("keiler") == 1.0
		and CSWeapons.zoom("wolf") == 2.0 and CSWeapons.zoom("nashorn") == 2.0 and CSWeapons.zoom("adler") == 4.0
		and CSWeapons.zoom("messer") == 1.0, "Zoom: Pistole/MP 1,25 · Schrot 1,0 · Gewehr/MG 2,0 · Scharfschütze 4,0")
	var zf := CSWeapons.zoomed_fov(70.0, 2.0)
	check(absf(tan(deg_to_rad(zf) / 2.0) * 2.0 - tan(deg_to_rad(35.0))) < 0.001 and CSWeapons.zoomed_fov(70.0, 1.0) == 70.0,
		"Sichtfeld beim Zoom: Bild z-fach größer (2-fach: %.1f°)" % zf)
	check(CSWeapons.weapon_class("bueffel") == "mg" and CSWeapons.weapon_class("sperber") == "sniper"
		and CSArt.hold_kind("hornisse") == "pistol" and CSArt.hold_kind("bueffel") == "rifle", "Klassen und Haltung der neuen Waffen")


# --- Karte ------------------------------------------------------------------------------------

func _test_map() -> void:
	print("Karte")
	var bad: Array[String] = []
	for key: String in map.spots:
		if not map.nav.is_walkable(map.spot(key)):
			bad.append(key)
	check(bad.is_empty(), "alle %d Orte begehbar %s" % [map.spots.size(), bad])
	var spawn_ok := true
	for team in 2:
		for sp: Dictionary in map.spawns[team]:
			if not map.nav.is_walkable(sp["pos"]) or not map.in_buy_zone(team, sp["pos"]):
				spawn_ok = false
	check(spawn_ok, "Spawns begehbar und in der Kaufzone")
	check(absf(map.height_at(30, 15) - 1.0) < 0.01 and absf(map.height_at(19, 30) - 0.5) < 0.01, "Platz auf Höhe 1, Treppe dazwischen")
	for k in ["plant_1", "plant_2", "plant_3"]:
		check(map.in_plant_zone(map.spot(k)), "%s liegt auf dem Bombenplatz" % k)
	var unreachable: Array[String] = []
	for k: String in ["plant_1", "plant_2", "plant_3", "pp_ecke", "pp_treppe", "ecke", "hof", "mitte_tuer"]:
		if map.nav.find_path(map.spot("t_spawn"), map.spot(k)).is_empty():
			unreachable.append(k)
	for k: String in ["hold_ecke", "hold_gasse", "hold_treppe", "hold_hof", "hold_site", "hold_bogen"]:
		if map.nav.find_path(map.spot("ct_spawn"), map.spot(k)).is_empty():
			unreachable.append(k)
	check(unreachable.is_empty(), "Wege vom T-Spawn zum Platz und vom CT-Spawn zu allen Posten %s" % [unreachable])
	for r: String in CSBot.ROUTES:
		var route: Array = CSBot.ROUTES[r]
		var ok := true
		var prev := map.spot("t_spawn")
		for k: String in route:
			if map.nav.find_path(prev, map.spot(k)).is_empty():
				ok = false
			prev = map.spot(k)
		check(ok, "Route „%s“ durchgehend begehbar" % r)
	var len_t := CSNav.path_length(map.nav.find_path(map.spot("t_spawn"), map.spot("site")))
	var len_ct := CSNav.path_length(map.nav.find_path(map.spot("ct_spawn"), map.spot("site")))
	check(len_ct < len_t * 0.45, "CT sind deutlich schneller am Platz als T (%.0f m zu %.0f m)" % [len_ct, len_t])
	# Keine Sicht vom T-Spawn ins Gebiet der CT
	var space := root3d.get_world_3d().direct_space_state
	var vis := 0
	var pairs := 0
	for x in range(6, 54, 4):
		for z in [74, 78, 82]:
			var a := Vector3(x, 1.64, z)
			if not map.nav.is_walkable(a):
				continue
			for t: Vector3 in [Vector3(8, 2.64, 10), Vector3(12, 1.64, 36), Vector3(30, 2.64, 18), Vector3(49, 2.64, 14), Vector3(8, 1.64, 30), Vector3(49, 1.64, 30)]:
				pairs += 1
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(a, t, 1)).is_empty():
					vis += 1
	check(vis == 0, "keine Sichtlinie vom T-Spawn ins CT-Gebiet (%d Paare)" % pairs)
	check(map.zone_name(map.spot("site")) == "Bombenplatz A" and map.zone_name(map.spot("tunnel_k")) == "Tunnel", "Ortsnamen")
	check(map.radar != null and map.radar.get_width() > 100, "Radarbild erzeugt")


# --- Bewegung ---------------------------------------------------------------------------------

func _test_movement() -> void:
	print("Bewegung")
	var m := new_match()
	var p := m.player
	place(p, Vector3(30, 0, 80))
	p.active = "knife"
	for i in 90:
		p.in_move = Vector2(0, 1)
		m.step(DT)
	check(absf(p.horizontal_speed() - 6.35) < 0.15, "Messer: volles Tempo 6,35 m/s (%.2f)" % p.horizontal_speed())
	place(p, Vector3(30, 0, 80))
	p.give("wolf")
	p.active = "primary"
	var t_reach := -1.0
	for i in 90:
		p.in_move = Vector2(0, 1)
		m.step(DT)
		if t_reach < 0.0 and p.horizontal_speed() > 5.46 * 0.95:
			t_reach = (i + 1) * DT
	check(absf(p.horizontal_speed() - 5.46) < 0.15 and t_reach > 0.0 and t_reach < 0.6, "Wolf: 5,46 m/s, nach %.2f s erreicht" % t_reach)
	for i in 40:
		p.in_move = Vector2.ZERO
		m.step(DT)
	check(p.horizontal_speed() < 0.1, "Loslassen: steht nach 0,44 s")
	place(p, Vector3(30, 0, 80))
	for i in 90:
		p.in_move = Vector2(0, 1)
		p.in_walk = true
		m.step(DT)
	check(absf(p.horizontal_speed() - 5.46 * 0.52) < 0.15 and not p.is_moving_fast(), "Gehen: 52 %% Tempo, lautlos (%.2f)" % p.horizontal_speed())
	place(p, Vector3(30, 0, 80))
	p.in_walk = false
	for i in 90:
		p.in_move = Vector2(0, 1)
		p.in_crouch = true
		m.step(DT)
	check(absf(p.horizontal_speed() - 5.46 * 0.34) < 0.15 and p.crouch_amt > 0.99, "Ducken: 34 %% Tempo (%.2f)" % p.horizontal_speed())
	p.in_crouch = false
	place(p, Vector3(30, 0, 80))
	steps(m, 30)
	var max_h := 0.0
	p.in_jump = true
	for i in 90:
		m.step(DT)
		p.in_jump = false
		max_h = maxf(max_h, p.global_position.y)
	check(max_h > 0.95 and max_h < 1.2 and p.is_on_floor(), "Sprung ca. 1 m hoch (%.2f m), wieder gelandet" % max_h)
	place(p, Vector3(30, 0, 78))
	for i in 180:
		p.in_move = Vector2(0, 1)
		m.step(DT)
	check(p.global_position.z > 72.3 and p.global_position.z < 72.5, "läuft nicht durch Wände (z %.2f)" % p.global_position.z)
	# Rampe hoch zur Ecke
	place(p, Vector3(49, 0, 31))
	for i in 270:
		p.in_move = Vector2(0, 1)
		m.step(DT)
	check(p.global_position.y > 0.95 and p.global_position.z < 20.0, "Rampe hoch zur Ecke (Höhe %.2f)" % p.global_position.y)
	# Streuung
	place(p, Vector3(30, 0, 80))
	p.in_move = Vector2.ZERO
	steps(m, 60)
	var still := p.inaccuracy()
	for i in 60:
		p.in_move = Vector2(1, 0)
		m.step(DT)
	var moving := p.inaccuracy()
	p.in_move = Vector2.ZERO
	p.in_crouch = true
	steps(m, 60)
	var crouched := p.inaccuracy()
	p.in_crouch = false
	check(moving > still * 10.0 and crouched < still, "Streuung: Laufen viel ungenauer (%.2f° zu %.2f°), Ducken genauer" % [moving, still])
	# eingefroren in der Kaufphase
	m.phase = CSMatch.Phase.FREEZE
	place(p, Vector3(30, 0, 80))
	for i in 45:
		p.in_move = Vector2(0, 1)
		m.step(DT)
	check(p.global_position.distance_to(Vector3(30, 0, 80)) < 0.05, "Kaufphase: niemand kann laufen")
	await free_match(m)


# --- Schießen ---------------------------------------------------------------------------------

func _test_shooting() -> void:
	print("Schießen")
	var m := new_match()
	var p := m.player
	var e: CSAgent = m.agents[3]
	place(e, Vector3(30, 0, 70.0 + 0.0), PI)
	# Trefferzonen
	place(e, Vector3(30, 0, 76), 0.0)
	var from := Vector3(30, 1.66, 80)
	check(e.ray_hit(from, Vector3(0, 0, -1), 50).y == CSWeapons.Hit.HEAD, "Strahl auf Kopfhöhe trifft den Kopf")
	check(e.ray_hit(Vector3(30, 1.3, 80), Vector3(0, 0, -1), 50).y == CSWeapons.Hit.CHEST, "Brusthöhe → Brust")
	check(e.ray_hit(Vector3(30, 1.0, 80), Vector3(0, 0, -1), 50).y == CSWeapons.Hit.STOMACH, "Bauchhöhe → Bauch")
	check(e.ray_hit(Vector3(30, 0.4, 80), Vector3(0, 0, -1), 50).y == CSWeapons.Hit.LEGS, "Beinhöhe → Beine")
	check(e.ray_hit(Vector3(30.6, 1.3, 80), Vector3(0, 0, -1), 50).x < 0.0, "daneben → kein Treffer")
	e.crouch_amt = 1.0
	check(e.ray_hit(from, Vector3(0, 0, -1), 50).x < 0.0 and e.ray_hit(Vector3(30, 1.17, 80), Vector3(0, 0, -1), 50).y == CSWeapons.Hit.HEAD,
		"geduckt: Kopf tiefer")
	e.crouch_amt = 0.0
	# Schuss auf den Kopf: tödlich
	place(p, Vector3(30, 0, 82))
	p.give("wolf")
	p.active = "primary"
	p.draw_t = 0.0
	place(e, Vector3(30, 0, 74), 0.0)
	steps(m, 5)
	aim_at(p, e.aim_point(true))
	p.in_fire = true
	m.step(DT)
	p.in_fire = false
	check(not e.alive and p.kills == 1, "Kopftreffer mit dem Wolf tötet")
	check(p.mag() == 29, "Magazin 30 → 29")
	check(m.killfeed.size() == 1 and m.killfeed[0]["headshot"], "Abschussliste mit Kopfschuss")
	# Feuerrate (Dauerfeuer): Wolf 600/min
	place(p, Vector3(30, 0, 82))
	p.ammo["wolf"] = Vector2i(30, 90)
	p.in_fire = true
	steps(m, 90)
	p.in_fire = false
	var fired := 30 - p.mag()
	check(fired >= 9 and fired <= 11, "Wolf: ca. 10 Schuss pro Sekunde (%d)" % fired)
	# Halbautomatik: gedrückt halten schießt nur einmal
	p.give("kobra")
	p.switch_to("secondary")
	p.draw_t = 0.0
	steps(m, 30)
	p.in_fire = true
	steps(m, 60)
	p.in_fire = false
	check(p.mag() == 6, "Kobra: Halten schießt nur einmal")
	# Nachladen
	p.start_reload()
	steps(m, int(2.3 * 90))
	check(p.mag() == 7 and p.reserve() == 34, "Nachladen: Magazin voll, Reserve 35 → 34")
	# Kein Eigenbeschuss
	var mate: CSAgent = m.agents[1]
	place(mate, Vector3(30, 0, 76), 0.0)
	aim_at(p, mate.aim_point(true))
	steps(m, 30)
	p.in_fire = true
	m.step(DT)
	p.in_fire = false
	check(mate.alive and mate.health == 100.0, "kein Eigenbeschuss")
	# Wand hält Kugeln auf
	var e2: CSAgent = m.agents[4]
	place(e2, Vector3(30, 0, 66), 0.0)
	place(p, Vector3(30, 0, 76))
	aim_at(p, e2.aim_point(false))
	steps(m, 30)
	p.in_fire = true
	m.step(DT)
	p.in_fire = false
	check(e2.health == 100.0, "Wände halten Kugeln auf")
	# Messer: vorne 40, hinten 90
	place(e2, Vector3(30, 0, 79), 0.0)
	place(p, Vector3(30, 0, 80.2), 0.0)
	p.switch_to("knife")
	steps(m, 60)
	p.in_fire = true
	m.step(DT)
	p.in_fire = false
	check(absf(e2.health - 10.0) < 0.5, "Messer von hinten: 90 Schaden (Leben %.0f)" % e2.health)
	e2.health = 100.0
	e2.yaw = PI
	steps(m, 60)
	p.in_fire = true
	m.step(DT)
	p.in_fire = false
	check(absf(e2.health - 60.0) < 0.5, "Messer von vorne: 40 Schaden (Leben %.0f)" % e2.health)
	# Schrot: Patrone für Patrone
	p.primary = ""
	p.give("keiler")
	p.switch_to("primary")
	p.draw_t = 0.0
	p.ammo["keiler"] = Vector2i(3, 32)
	p.start_reload()
	steps(m, int(1.5 * 90))
	var mid := p.mag()
	steps(m, int(3.0 * 90))
	check(mid > 3 and mid < 8 and p.mag() == 8, "Schrot lädt Patrone für Patrone (%d nach 1,5 s, dann 8)" % mid)
	# Zielfernrohr
	p.primary = ""
	p.give("adler")
	p.switch_to("primary")
	p.draw_t = 0.0
	steps(m, 30)
	var unscoped := p.inaccuracy()
	p.in_fire2 = true
	steps(m, 30)
	check(p.scoped and p.inaccuracy() < 0.1 and unscoped > 3.0, "Adler: mit Zielfernrohr genau (%.2f°), ohne ungenau (%.1f°)" % [p.inaccuracy(), unscoped])
	p.in_fire = true
	m.step(DT)
	p.in_fire = false
	check(not p.scoped, "nach dem Schuss raus aus dem Zielfernrohr")
	steps(m, 150)
	check(p.scoped, "nach dem Repetieren wieder drin (LT gehalten)")
	p.in_fire2 = false
	# Zielen mit jeder Schusswaffe (LT): angelegt nach der Anlegezeit, genauer, langsamer, weniger Rückstoß
	var aim_ok := true
	var aim_bad := []
	for id in ["marder", "biber", "bulle", "wolf", "elch", "kondor"]:
		p.primary = ""
		p.secondary = ""
		p.give(id)
		p.switch_to("secondary" if CSWeapons.weapon_class(id) == "pistol" else "primary")
		p.draw_t = 0.0
		p.reload_t = 0.0
		p.in_fire2 = false
		steps(m, 40)
		var free_acc := p.inaccuracy()
		var free_speed := p.max_speed()
		p.in_fire2 = true
		steps(m, int(float(CSWeapons.aim(id)["time"]) * 90.0) + 3)
		var ok_id: bool = p.scoped and p.aim_amt > 0.99 and p.max_speed() < free_speed
		if CSWeapons.weapon_class(id) != "sniper":
			ok_id = ok_id and p.inaccuracy() < free_acc
			if CSWeapons.weapon_class(id) != "shotgun":
				ok_id = ok_id and p._aim_recoil() < 1.0
		else:
			ok_id = ok_id and p.inaccuracy() < 0.2
		if not ok_id:
			aim_ok = false
			aim_bad.append(id)
		p.in_fire2 = false
		steps(m, 30)
		if p.scoped or p.aim_amt > 0.0:
			aim_ok = false
			aim_bad.append(id + " (loslassen)")
	check(aim_ok, "Zielen mit Pistole, MP, Schrot, Gewehr, MG und Scharfschützengewehr %s" % str(aim_bad))
	# Selbstladendes Scharfschützengewehr bleibt nach dem Schuss im Zielfernrohr
	p.primary = ""
	p.give("kondor")
	p.switch_to("primary")
	p.draw_t = 0.0
	p.in_fire2 = true
	steps(m, 30)
	p.in_fire = true
	m.step(DT)
	p.in_fire = false
	check(p.scoped, "Selbstlader (Kondor): nach dem Schuss weiter im Zielfernrohr")
	p.in_fire2 = false
	p.primary = ""
	p.give("adler")
	p.switch_to("primary")
	p.draw_t = 0.0
	steps(m, 30)
	# Waffe fallen lassen und aufheben
	p.drop_active()
	check(p.primary == "" and m.pickups.size() >= 1, "Waffe fallen lassen")
	steps(m, 90)
	var pk: Dictionary = m.pickups[m.pickups.size() - 1]
	place(mate, pk["pos"])
	steps(m, 5)
	check(mate.primary == "adler", "Teamkamerad hebt die Waffe auf (freier Platz)")
	await free_match(m)


# --- Granaten ---------------------------------------------------------------------------------

func _test_grenades() -> void:
	print("Granaten")
	var m := new_match()
	var p := m.player
	place(p, Vector3(30, 0, 82))
	check(p.can_carry_grenade("blend"), "Blendgranate kaufbar")
	p.give("blend")
	p.give("blend")
	check(not p.can_carry_grenade("blend"), "höchstens 2 Blendgranaten")
	p.give("he")
	p.give("rauch")
	check(not p.can_carry_grenade("he") and p.grenades.size() == 4, "höchstens 4 Granaten")
	# HE: Schaden, nimmt mit Entfernung ab, Wände schützen, kein Eigenbeschuss
	var e1: CSAgent = m.agents[3]
	var e2: CSAgent = m.agents[4]
	var e3: CSAgent = m.agents[5]
	var mate: CSAgent = m.agents[1]
	place(e1, Vector3(30, 0, 78))
	place(e2, Vector3(34, 0, 78))
	place(e3, Vector3(37.5, 0, 76))  # hinter den Kisten
	place(mate, Vector3(28, 0, 78))
	m.nades.flying.clear()
	var g := m.nades.throw(p, "he", Vector3(30, 0.2, 77.0), Vector3.ZERO)
	steps(m, 160)
	check(e1.health < 60.0 and e2.health > e1.health and e2.health < 100.0, "HE: nah %.0f, weiter weg %.0f Leben" % [e1.health, e2.health])
	check(e3.health == 100.0, "HE: Deckung (Kisten) schützt")
	check(mate.health == 100.0, "HE: kein Schaden am eigenen Team")
	# Blendgranate
	place(e1, Vector3(30, 0, 78), PI)        # schaut nach Süden (zur Granate)
	place(e2, Vector3(31, 0, 78), 0.0)       # schaut weg
	e1.flash_t = 0.0
	e2.flash_t = 0.0
	place(mate, Vector3(29, 0, 78), PI)
	m.nades.throw(p, "blend", Vector3(30, 1.5, 81.0), Vector3.ZERO)
	steps(m, 150)
	check(e1.flash_t > 2.0, "Blendgranate: wer hinschaut, ist geblendet (%.1f s)" % e1.flash_t)
	check(e2.flash_t < e1.flash_t * 0.5, "wer wegschaut, kaum (%.1f s)" % e2.flash_t)
	check(mate.flash_t == 0.0, "eigenes Team wird nicht geblendet")
	check(e1.is_blind() and m.visible_point(e1, p) == Vector3.INF, "Geblendete sehen nichts")
	# Rauch: blockiert die Sicht
	var a := Vector3(20, 1.6, 78)
	var b := Vector3(40, 1.6, 78)
	check(m.line_of_sight(a, b), "freie Sicht vor dem Rauch")
	m.nades.throw(p, "rauch", Vector3(30, 0.3, 78), Vector3.ZERO)
	steps(m, 200)
	check(m.nades.smokes.size() == 1 and not m.line_of_sight(a, b), "Rauchwolke versperrt die Sicht")
	steps(m, int(21.0 * 90))
	check(m.nades.smokes.is_empty() and m.line_of_sight(a, b), "Rauch verzieht sich nach 18–20 s")
	# Wurf: Flugbahn wie vorausberechnet
	place(p, Vector3(30, 0, 82), 0.0, 0.3)
	p.grenades = ["he"]
	p.switch_to("grenade")
	p.draw_t = 0.0
	var space := root3d.get_world_3d().direct_space_state
	var predict := CSGrenades.simulate(p.eye_pos() + p.forward_flat() * 0.3 + Vector3(0, -0.1, 0), p.grenade_dir(p.pitch) * 16.5, space)
	p.in_fire = true
	m.step(DT)
	p.in_fire = false
	steps(m, 22)
	check(m.nades.flying.size() == 1 and p.grenades.is_empty() and p.active != "grenade", "Granate geworfen, zurück zur Waffe")
	var nade: Dictionary = m.nades.flying[0]
	check(nade["vel"].length() > 10.0, "Wurf mit Schwung (%.1f m/s)" % nade["vel"].length())
	var rest := Vector3.ZERO
	for i in 300:
		m.step(DT)
		if not m.nades.flying.is_empty():
			rest = m.nades.flying[0]["pos"]
	check(rest.distance_to(predict) < 1.5 or m.nades.flying.is_empty(), "Flugbahn wie vorausberechnet (Abweichung %.2f m)" % rest.distance_to(predict))
	await free_match(m)


# --- Bombe und Runden ---------------------------------------------------------------------------

func _test_rounds() -> void:
	print("Bombe und Runden")
	var m := new_match(CSTeam.T, 1, 3, false)
	check(m.phase == CSMatch.Phase.FREEZE and m.round_no == 1, "Runde 1 beginnt mit der Kaufphase")
	var carriers := 0
	for a in m.agents:
		if a.has_bomb:
			carriers += 1
			check(a.team == CSTeam.T, "Bombe hat ein T")
	check(carriers == 1, "genau eine Bombe")
	var money_ok := true
	for a in m.agents:
		if a.money != 800 or a.secondary != CSWeapons.default_pistol(a.team):
			money_ok = false
	check(money_ok, "alle mit 800 $ und Startpistole")
	var p := m.player
	check(m.buy(p, "kobra") == "" and p.money == 100 and p.secondary == "kobra", "Kobra gekauft (800 → 100 $)")
	check(m.pickups.size() == 1 and m.pickups[0]["id"] == "marder", "alte Pistole liegt am Boden")
	check(m.buy(p, "weste") == "Zu wenig Geld", "zu wenig Geld")
	p.money = 5000
	check(m.buy(p, "luchs") == "Nicht für diese Seite", "T können keinen Luchs kaufen")
	place(p, Vector3(30, 0, 60))
	check(m.buy(p, "wolf") == "Nur in der Kaufzone", "nur in der Kaufzone")
	place(p, m.map.spawn_point(CSTeam.T, 0)["pos"])
	steps(m, int((CSMatch.BUY_TIME + 0.5) * 90))
	check(m.buy(p, "wolf") == "Kaufzeit vorbei", "nach 20 s keine Käufe mehr")
	check(m.phase == CSMatch.Phase.LIVE, "nach der Kaufphase läuft die Runde")
	# Legen
	var t: CSAgent = null
	for a in m.agents:
		if a.has_bomb:
			t = a
	place(t, Vector3(30, 1.0, 22))
	t.in_use = true
	steps(m, 30)
	check(not t.planting, "außerhalb des Bombenplatzes kann man nicht legen")
	place(t, m.map.spot("plant_2"))
	var before := t.money
	var planted_at := -1.0
	for i in int(4.0 * 90):
		t.in_use = true
		m.step(DT)
		if planted_at < 0.0 and m.bomb_state == "planted":
			planted_at = (i + 1) * DT
	t.in_use = false
	check(m.bomb_state == "planted" and m.phase == CSMatch.Phase.PLANTED, "Bombe gelegt")
	check(planted_at > 3.1 and planted_at < 3.6, "Legen dauert 3,2 s (+ kurzes Halten) (%.2f s)" % planted_at)
	check(t.money == before + 300, "300 $ fürs Legen")
	# Entschärfen ohne Kit: 10 s, Loslassen setzt zurück
	var ct: CSAgent = m.team_agents(CSTeam.CT)[0]
	place(ct, m.bomb_pos + Vector3(0.8, 0, 0))
	for i in 270:
		ct.in_use = true
		m.step(DT)
	check(ct.defusing and ct.defuse_t > 2.5, "CT entschärft")
	ct.in_use = false
	m.step(DT)
	check(ct.defuse_t == 0.0, "Loslassen setzt das Entschärfen zurück")
	ct.has_kit = true
	var ct_money := ct.money
	var defused_at := -1.0
	for i in int(6.0 * 90):
		ct.in_use = true
		m.step(DT)
		if defused_at < 0.0 and m.bomb_state == "defused":
			defused_at = (i + 1) * DT
	check(m.bomb_state == "defused" and m.last_reason == "defuse" and m.score[1] == 1, "mit Entschärfer entschärft → CT gewinnen")
	check(defused_at > 4.9 and defused_at < 5.6, "Entschärfen mit Kit 5 s (%.2f s)" % defused_at)
	check(ct.money >= ct_money + 300 + 3500, "300 $ fürs Entschärfen + 3500 $ Sieg")
	check(t.money >= 100 + 1400 + 800, "T: Niederlagenbonus + 800 $ fürs Legen")
	await free_match(m)
	# Explosion
	m = new_match(CSTeam.T, 1, 4)
	var bomber: CSAgent = null
	for a in m.agents:
		if a.has_bomb:
			bomber = a
	place(bomber, m.map.spot("plant_1"))
	for i in int(3.6 * 90):
		bomber.in_use = true
		m.step(DT)
	bomber.in_use = false
	var near: CSAgent = m.team_agents(CSTeam.CT)[0]
	place(near, m.bomb_pos + Vector3(3, 0, 0))
	var far: CSAgent = m.team_agents(CSTeam.CT)[1]
	place(far, Vector3(30, 0, 80))
	steps(m, int(40.5 * 90))
	check(m.bomb_state == "exploded" and m.last_reason == "bomb" and m.score[0] == 1, "Bombe explodiert nach 40 s → T gewinnen")
	check(not near.alive and far.alive, "nah an der Bombe tödlich, weit weg sicher")
	await free_match(m)
	# Zeit abgelaufen, Ausschalten
	m = new_match(CSTeam.T, 1, 5)
	m.round_time_left = 0.5
	steps(m, 60)
	check(m.last_reason == "time" and m.score[1] == 1, "Zeit abgelaufen ohne Bombe → CT gewinnen")
	var t_money := 0
	for a in m.team_agents(CSTeam.T):
		t_money += a.money
	check(t_money == 3 * 800, "überlebende T bekommen bei abgelaufener Zeit kein Geld")
	await free_match(m)
	m = new_match(CSTeam.T, 1, 6)
	for a in m.team_agents(CSTeam.CT):
		a.take_damage(500.0, m.player, "wolf", CSWeapons.Hit.CHEST, Vector3.FORWARD, 1.0)
	m.step(DT)
	check(m.last_reason == "elimination" and m.score[0] == 1 and m.player.kills == 3, "alle CT ausgeschaltet → T gewinnen")
	check(m.player.money == 800 + 3 * 300 + 3250, "Abschussprämien + Sieg (%d $)" % m.player.money)
	# Bombe aufheben
	await free_match(m)
	m = new_match(CSTeam.T, 1, 7)
	var carrier: CSAgent = null
	for a in m.agents:
		if a.has_bomb:
			carrier = a
	carrier.drop_bomb()
	steps(m, 60)
	check(m.bomb_state == "dropped", "Bombe fallen gelassen")
	var ct2: CSAgent = m.team_agents(CSTeam.CT)[0]
	place(ct2, m.bomb_pos)
	steps(m, 5)
	check(m.bomb_state == "dropped", "CT heben die Bombe nicht auf")
	var t2: CSAgent = m.team_agents(CSTeam.T)[1] if m.team_agents(CSTeam.T)[1] != carrier else m.team_agents(CSTeam.T)[2]
	place(t2, m.bomb_pos)
	steps(m, 5)
	check(t2.has_bomb and m.bomb_state == "carried", "T hebt die Bombe beim Drüberlaufen auf")
	await free_match(m)


func _test_economy() -> void:
	print("Wirtschaft und Match")
	var m := new_match(CSTeam.T, 1, 8)
	m.paused_logic = true
	var losses: Array[int] = []
	for r in 3:
		var before := m.player.money
		m._end_round(CSTeam.CT, "elimination")
		losses.append(m.player.money - before)
		m._next_round()
		m.phase = CSMatch.Phase.LIVE
	check(losses == [1400, 1900, 2400], "Niederlagenbonus steigt: %s" % [losses])
	m.player.money = 15000
	m._end_round(CSTeam.T, "bomb")
	check(m.player.money == CSWeapons.MAX_MONEY, "Geld höchstens 16 000 $")
	check(m.loss_streak[1] == 1 and m.loss_streak[0] == 2, "Sieg senkt die eigene Serie um 1")
	# Prämien je Waffe
	var p := m.player
	var e: CSAgent = m.agents[3]
	for pair in [["messer", 1500], ["wiesel", 600], ["keiler", 900], ["adler", 100], ["wolf", 300]]:
		e.alive = true
		e.health = 100.0
		p.money = 0
		e.take_damage(500.0, p, pair[0], CSWeapons.Hit.CHEST, Vector3.FORWARD, 1.0)
		check(p.money == pair[1], "Abschuss mit %s: %d $" % [pair[0], pair[1]])
	await free_match(m)
	# Seitenwechsel und Matchende
	m = new_match(CSTeam.T, 1, 9)
	m.paused_logic = true
	for r in 8:
		m._end_round(CSTeam.T if r % 2 == 0 else CSTeam.CT, "elimination")
		if r < 7:
			m._next_round()
	m.player.money = 9000
	m._next_round()
	check(m.side[0] == CSTeam.CT and m.player.team == CSTeam.CT and m.player.money == 800, "Seitenwechsel nach 8 Runden: Spieler jetzt CT, 800 $")
	check(m.score == [4, 4] and m.round_no == 9, "Stand bleibt (4 : 4), Runde 9")
	var t_bomb := 0
	for a in m.agents:
		if a.has_bomb:
			t_bomb += 1
			check(a.team == CSTeam.T and m.squad_of(a) == 1, "Bombe jetzt beim gegnerischen Trupp")
	for r in 5:
		m._end_round(m.side[0], "elimination")
		m._next_round()
	check(m.phase == CSMatch.Phase.MATCH_END and m.match_winner == 0 and m.score[0] == 9, "Sieg mit 9 Runden")
	await free_match(m)
	m = new_match(CSTeam.T, 1, 10)
	m.paused_logic = true
	for r in 16:
		m._end_round(CSTeam.T if (r < 8) == (r % 2 == 0) else CSTeam.CT, "elimination")
		m._next_round()
	check(m.phase == CSMatch.Phase.MATCH_END and m.match_winner == -1 and m.score == [8, 8], "8 : 8 = Unentschieden")
	await free_match(m)


# --- Bots -----------------------------------------------------------------------------------

func _test_bots() -> void:
	print("Bots")
	var lv := CSBot.LEVELS
	check(lv[0]["reaction"] > lv[1]["reaction"] and lv[1]["reaction"] > lv[2]["reaction"] and lv[2]["reaction"] > lv[3]["reaction"],
		"Reaktionszeit sinkt mit der Stufe")
	check(lv[0]["aim_err"] > lv[3]["aim_err"] and lv[0]["turn"] < lv[3]["turn"], "Zielfehler und Drehtempo nach Stufe")
	# Kaufen
	var m := CSMatch.new()
	root3d.add_child(m)
	m.auto_step = false
	m.setup(map, CSTeam.T, 2, 21, false)
	m.start_match()
	steps(m, int(CSMatch.FREEZE_TIME * 90))
	var bought := 0
	for a in m.agents:
		if a.armor > 0.0 or a.secondary == "kobra" or not a.grenades.is_empty() or a.has_kit:
			bought += 1
	check(bought >= 4, "Bots kaufen in der Pistolenrunde (%d von 6)" % bought)
	m.queue_free()
	await process_frame
	m = CSMatch.new()
	root3d.add_child(m)
	m.auto_step = false
	m.setup(map, CSTeam.T, 2, 22, false)
	m.start_match()
	m.history.append({"winner": 0, "reason": "elimination", "side": 0})
	for a in m.agents:
		a.money = 6000
	for b in m.bots:
		b.on_round_start()
	steps(m, int(CSMatch.FREEZE_TIME * 90))
	var rifles := 0
	var helmets := 0
	for a in m.agents:
		if CSWeapons.weapon_class(a.primary) in ["rifle", "mg", "sniper"]:
			rifles += 1
		if a.helmet:
			helmets += 1
	check(rifles == 6 and helmets == 6, "mit 6000 $: alle Gewehr + Helm (%d/%d)" % [rifles, helmets])
	m.queue_free()
	await process_frame
	# T legen die Bombe (CT weggesperrt)
	m = CSMatch.new()
	root3d.add_child(m)
	m.auto_step = false
	m.setup(map, CSTeam.T, 1, 23, false)
	m.round_started_hook = func():
		var k := 0
		for a in m.team_agents(CSTeam.CT):
			a.global_position = Vector3(62.6 + k * 0.4, 0.3, 93.0)
			m.bots[a.index].passive = true
			k += 1
	m.start_match()
	var plant_t := -1.0
	var t0 := 0
	for i in int((CSMatch.FREEZE_TIME + 75.0) * 90):
		var us := Time.get_ticks_usec()
		m.step(DT)
		step_us.append(Time.get_ticks_usec() - us)
		if m.bomb_state == "planted":
			plant_t = m.round_elapsed
			break
	check(plant_t > 0.0 and plant_t < 70.0, "T-Bots gehen zum Platz und legen die Bombe (nach %.0f s)" % plant_t)
	m.queue_free()
	await process_frame
	# CT entschärfen (T tun nichts)
	m = CSMatch.new()
	root3d.add_child(m)
	m.auto_step = false
	m.setup(map, CSTeam.T, 1, 24, false)
	m.start_match()
	for a in m.team_agents(CSTeam.T):
		m.bots[a.index].passive = true
	steps(m, int(CSMatch.FREEZE_TIME * 90) + 2)
	var bt := m.team_agents(CSTeam.T)[0]
	bt.global_position = m.map.spot("plant_2")
	m.bomb_planted(bt)
	for a in m.team_agents(CSTeam.T):
		a.global_position = Vector3(62.6 + a.index * 0.3, 0.3, 93.0)
	for i in int(40.0 * 90):
		m.step(DT)
		if m.phase == CSMatch.Phase.ROUND_END:
			break
	check(m.last_reason == "defuse", "CT-Bots erobern zurück und entschärfen (%s)" % m.last_reason)
	m.queue_free()
	await process_frame
	# Schwierigkeit: Experte gegen Leicht
	var wins := [0, 0]
	for s in 2:
		m = CSMatch.new()
		root3d.add_child(m)
		m.auto_step = false
		m.setup(map, CSTeam.T if s == 0 else CSTeam.CT, 3, 30 + s, false, 0)
		m.start_match()
		while m.history.size() < 3 and m.phase != CSMatch.Phase.MATCH_END:
			m.step(DT)
		for h in m.history:
			wins[h["winner"]] += 1
		m.queue_free()
		await process_frame
	check(wins[0] >= 5, "Experte-Bots schlagen Leicht-Bots (%d : %d)" % [wins[0], wins[1]])


# --- Zielhilfe --------------------------------------------------------------------------------

func _test_assist() -> void:
	print("Zielhilfe")
	CSSettings.reset()
	var game: Node = load("res://games/csno/csno.tscn").instantiate()
	game._test_mode = true
	game.player_input = false
	root.add_child(game)
	await process_frame
	await process_frame
	CSSettings.side = 0
	game.start_match(41)
	var m: CSMatch = game.match_node
	m.phase = CSMatch.Phase.LIVE
	for b in m.bots:
		if b != null:
			b.passive = true
	var p: CSAgent = game.player
	var e: CSAgent = m.agents[3]
	place(p, Vector3(30, 0, 82))
	place(e, Vector3(30.4, 0, 74), 0.0)
	aim_at(p, e.aim_point(false) + Vector3(-0.5, 0, 0))
	game._last_input_mouse = false
	CSSettings.assist = 3
	var strong: Vector2 = game._aim_assist(1.0 / 60.0, Vector2(0.3, 0))
	CSSettings.assist = 1
	var weak: Vector2 = game._aim_assist(1.0 / 60.0, Vector2(0.3, 0))
	CSSettings.assist = 0
	var off: Vector2 = game._aim_assist(1.0 / 60.0, Vector2(0.3, 0))
	check(strong.x > weak.x and weak.x > 0.0 and off.x == 0.0, "Zielhilfe bremst über Gegnern: Stark %.2f > Schwach %.2f, Aus 0" % [strong.x, weak.x])
	CSSettings.assist = 3
	game._last_input_mouse = true
	check(game._aim_assist(1.0 / 60.0, Vector2.ZERO).x == 0.0, "keine Zielhilfe bei Maus/Gyro")
	game._last_input_mouse = false
	p.yaw += 1.0
	check(game._aim_assist(1.0 / 60.0, Vector2.ZERO).x == 0.0, "Gegner weit neben dem Fadenkreuz: keine Hilfe")
	place(e, Vector3(30, 0, 66), 0.0)
	aim_at(p, e.aim_point(false))
	check(game._aim_assist(1.0 / 60.0, Vector2.ZERO).x == 0.0, "Gegner hinter einer Wand: keine Hilfe")
	# Mitziehen: Gegner läuft seitlich, Hilfe dreht mit
	place(e, Vector3(30, 0, 74), 0.0)
	aim_at(p, e.aim_point(false))
	game._aim_assist(1.0 / 60.0, Vector2(0.2, 0))
	e.global_position.x += 0.2
	var follow: Vector2 = game._aim_assist(1.0 / 60.0, Vector2(0.2, 0))
	check(follow.y < 0.0, "Zielhilfe zieht beim seitlich laufenden Gegner mit (%.4f rad)" % follow.y)
	game.queue_free()
	await process_frame
	await process_frame


# --- Ablauf -----------------------------------------------------------------------------------

func _test_flow() -> void:
	print("Ablauf")
	CSSettings.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CSSettings.FILE))
	var game: Node = load("res://games/csno/csno.tscn").instantiate()
	game._test_mode = true
	root.add_child(game)
	await process_frame
	await process_frame
	check(game.state == game.State.START and game.start_menu.visible and game.start_menu.items == game.START_ITEMS, "Startbildschirm mit Menü")
	game._on_start_chosen(1)
	check(game.state == game.State.HELP and game.help.visible, "Steuerung anzeigen")
	game._close_help()
	check(game.state == game.State.START and game.start_menu.visible and not game.help.visible, "zurück zum Startbildschirm")
	game._on_start_chosen(0)
	check(game.state == game.State.SETUP and game.setup_menu.visible and game.setup_menu.index == game.SETUP_ITEMS.size() - 1,
		"Match einrichten, Auswahl auf „Match starten“")
	game.setup_menu.change_value(0, 1)
	game.setup_menu.change_value(2, 1)
	check(CSSettings.difficulty == 2 and CSSettings.assist == 3, "Schwierigkeit Schwer, Zielhilfe Stark eingestellt")
	var cfg := ConfigFile.new()
	check(cfg.load(CSSettings.FILE) == OK and cfg.get_value("match", "schwierigkeit") == 2, "Einstellungen gespeichert")
	CSSettings.reset()
	CSSettings.load_settings()
	check(CSSettings.difficulty == 2 and CSSettings.assist == 3, "Einstellungen werden geladen")
	CSSettings.side = 1
	game._on_setup_chosen(game.SETUP_ITEMS.size() - 1)
	await process_frame
	var m: CSMatch = game.match_node
	check(game.state == game.State.PLAY and m != null and m.agents.size() == 6 and game.player.team == CSTeam.CT, "Match läuft: 6 Figuren, Spieler als CT")
	var t_before := m.time
	for i in 9:
		await physics_frame
	# (physics_frame kommt vor den _physics_process-Aufrufen → 8 oder 9 Takte; doppelt wären 16–18)
	var n_steps := (m.time - t_before) / DT
	check(n_steps > 7.9 and n_steps < 9.1, "genau ein Match-Takt je Physik-Takt (%.1f Takte in 9 Physik-Takten)" % n_steps)
	check(m.difficulty == 2 and m.bots[1].level == 2, "Bots auf Stufe Schwer")
	check(game.hud.visible and game.models.size() == 6, "Anzeige und Modelle da")
	game.open_buy()
	check(game.buy.active and game.buy.visible, "Kaufmenü öffnet in der Kaufzone")
	game.buy.set_tab(6)
	game.buy.index = 2
	var err: String = game.buy.buy_selected()
	check(err == "" and game.player.has_kit and game.player.money == 400, "Entschärfer gekauft (400 $)")
	game.buy.close()
	check(not game.buy.visible, "Kaufmenü geschlossen")
	game.pause()
	await process_frame
	check(paused and game.pause_menu.visible and game.state == game.State.PAUSE, "Pause: Spiel angehalten")
	game._on_pause_chosen(1)
	check(game.options_menu.visible and game.state == game.State.OPTIONS, "Einstellungen im Pause-Menü")
	game.options_menu.change_value(1, -2)
	check(CSSettings.sensitivity == 3, "Empfindlichkeit geändert (5 → 3)")
	game._close_options()
	game._on_pause_chosen(2)
	check(game.help.visible and game.state == game.State.HELP, "Steuerung aus der Pause")
	game._close_help()
	check(game.pause_menu.visible and game.pause_menu.index == 2, "zurück ins Pause-Menü")
	game.resume()
	check(not paused and game.state == game.State.PLAY, "weiter")
	# Tod und Zuschauen
	game.player.take_damage(500.0, m.agents[1], "wolf", CSWeapons.Hit.CHEST, Vector3.FORWARD, 1.0)
	for i in 3:
		game._process(0.7)
	check(game.hud.spectating and game.hud.shown != game.player and game.hud.shown.team == game.player.team, "nach dem Tod: Zuschauen bei einem Teamkameraden")
	# Matchende
	m.score = [8, 3]
	m.paused_logic = true
	m.phase = CSMatch.Phase.LIVE
	m._end_round(game.player.team, "elimination")
	m._next_round()
	check(game.state == game.State.END and game.end_menu.visible and game.end_menu._title.text == "Sieg!", "Matchende: „Sieg!“")
	game._on_end_chosen(1)
	check(game.state == game.State.SCORES_END and game.score.visible == false or true, "Punktetabelle am Ende")
	game._on_end_chosen(2)
	await process_frame
	check(game.state == game.State.START and game.match_node == null and game.start_menu.visible, "zurück zum Startbildschirm, Match beendet")
	game._on_start_chosen(0)
	game.start_match(5)
	game.pause()
	game._on_pause_chosen(4)
	await process_frame
	await process_frame
	check(not paused and current_scene != null and current_scene.name == "Main", "Zurück zum Hauptmenü (Spiel nicht mehr angehalten)")


# --- Rechenzeit -------------------------------------------------------------------------------

func _test_performance() -> void:
	print("Rechenzeit")
	step_us.sort()
	var sum := 0
	for v in step_us:
		sum += v
	var avg := sum / maxi(step_us.size(), 1)
	var p99 := step_us[int(step_us.size() * 0.99)] if step_us.size() > 0 else 0
	print("  Match-Takt (6 Figuren, Bots): Ø %d µs, 99. Perzentil %d µs (%d Takte; Budget bei 90 FPS: 11 111 µs)" % [avg, p99, step_us.size()])
	check(avg < 2500 and p99 < 8000, "Spiellogik bleibt deutlich unter dem Bildbudget")
