extends SceneTree
## Tests für Poly-evolve (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_polyevolve.gd
## 1. Panzerbaum: 48 Klassen, Stufen und Level wie im Vorbild, alles von „Tank“ aus erreichbar
## 2. Level, Punkte, Skillpunkte (33 bei Level 45), Level nach dem Tod
## 3. Werte: Grenzen (7, Smasher 10), Wirkung auf Nachladen, Tempo, Leben
## 4. Kampfregeln: Kugel gegen Quadrat, Punkte, Rückstoß, Teams, Schutz, Belohnung für Abschüsse
## 5. Waffen: jede Klasse feuert, Drohnen-Grenzen, Necromancer, Factory, Fallen, Autotürme, Raketen,
##    Skimmer, Unsichtbarkeit
## 6. Modi: Aufbau aller sieben Modi, Basen, Dominatoren erobern, Mutterschiff zerstören, Labyrinth, Bosse
## 7. Bots im Dauerlauf und Rechenzeit
## 8. Ablauf der echten Szene: Titel, Start, Takt, Pause, Steuerung, Tod, Weiter, Sandbox, Moduswahl
## 9. Klänge und Musik

const DT := 1.0 / 90.0

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	_test_tree()
	_test_levels()
	_test_stats()
	_test_combat()
	_test_weapons()
	_test_modes()
	_test_bots()
	await _test_flow()
	_test_sounds()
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


# --- Hilfen -----------------------------------------------------------------------------

## Leere Sandbox-Arena ohne Formen und Bots.
func _empty(seed := 5) -> PEWorld:
	var w := PEWorld.new()
	w.setup(PEWorld.Mode.SANDBOX, seed, false)
	w.clear_shapes()
	return w


func _tank(w: PEWorld, team: int, p: Vector2, cls := "tank", lv := 1) -> PEObj:
	var t := w.spawn_tank(team, PEObj.R.PLAYER if w.player == null else PEObj.R.BOT, "T%d" % team)
	t.role = PEObj.R.PLAYER  # keine KI
	t.pos = p
	t.prev_pos = p
	t.shield = 0.0
	if lv > 1:
		w.set_level(t, lv)
	if cls != "tank":
		w.set_class(t, cls)
	t.hp = t.max_hp
	return t


func _shape(w: PEWorld, sub: int, p: Vector2) -> PEObj:
	var o := w.spawn_shape(sub, 0, true)
	w._wake(o)
	o.pos = p
	o.prev_pos = p
	o.vel = Vector2.ZERO
	return o


func _run(w: PEWorld, seconds: float) -> void:
	for i in int(seconds * 90.0):
		w.step(DT)
	w.events.clear()


func _count(w: PEWorld, kind: int, owner: PEObj = null) -> int:
	var n := 0
	for o in w.objs:
		if o.kind == kind and o.alive and (owner == null or o.owner == owner):
			n += 1
	return n


# --- 1. Panzerbaum ------------------------------------------------------------------------

func _test_tree() -> void:
	print("Panzerbaum")
	var tree := PETanks.tree_classes()
	check(tree.size() == 48, "48 Klassen im Baum (%d)" % tree.size())
	var per_tier := [0, 0, 0, 0, 0]
	for c in tree:
		per_tier[int(PETanks.info(c)["tier"])] += 1
	check(per_tier[1] == 1 and per_tier[2] == 4 and per_tier[3] == 12 and per_tier[4] == 31,
		"Stufen 1/4/12/31 (%s)" % str(per_tier))
	var ok_from := true
	var ok_level := true
	for c in tree:
		var d := PETanks.info(c)
		for p: String in d["from"]:
			if not PETanks.CLASSES.has(p):
				ok_from = false
			var lv := int(d["level"])
			var pt := int(PETanks.info(p)["tier"])
			if lv != [0, 1, 15, 30, 45][int(d["tier"])] or pt >= int(d["tier"]):
				ok_level = false
	check(ok_from, "alle Vorgänger existieren")
	check(ok_level, "Level je Stufe: 15 / 30 / 45, Vorgänger immer niedrigere Stufe")
	check(PETanks.upgrades("tank", 15) == ["twin", "sniper", "machine_gun", "flank_guard"], "Level 15: Twin, Sniper, Machine Gun, Flank Guard")
	check(PETanks.upgrades("tank", 30).has("smasher") and not PETanks.upgrades("tank", 29).has("smasher"),
		"Smasher direkt vom Tank ab Level 30")
	check(PETanks.upgrades("machine_gun", 30) == ["destroyer", "gunner"] and PETanks.upgrades("machine_gun", 45).has("sprayer"),
		"Machine Gun: Destroyer, Gunner; Sprayer erst ab 45")
	check(PETanks.upgrades("overseer", 45).size() == 6, "Overseer → 6 Klassen (Overlord, Necromancer, Manager, Overtrapper, Battleship, Factory)")
	check(PETanks.upgrades("auto_3", 45) == ["auto_5", "auto_gunner"], "Auto 3 → Auto 5, Auto Gunner")
	check(PETanks.upgrades("twin", 29).is_empty(), "vor Level 30 keine Stufe 3")
	# Erreichbarkeit
	var seen := {"tank": true}
	var queue := ["tank"]
	while not queue.is_empty():
		var c: String = queue.pop_front()
		for k: String in PETanks.children(c):
			if not seen.has(k):
				seen[k] = true
				queue.append(k)
	check(seen.size() == 48, "alle 48 Klassen von „Tank“ aus erreichbar")
	var bad := []
	for c in tree:
		for b: Dictionary in PETanks.info(c)["barrels"]:
			if not str(b["k"]) in ["bullet", "drone", "auto_drone", "necro", "unit", "auto_unit", "trap", "minion", "rocket", "skimmer"]:
				bad.append(c)
	check(bad.is_empty(), "nur bekannte Laufarten")
	check(PETanks.stat_labels("overseer")[3] == "Drohnentempo" and PETanks.stat_labels("necromancer")[6] == "Drohnenanzahl",
		"Wertnamen für Drohnen-Panzer")
	check(PETanks.stat_max("smasher", 2) == 10 and PETanks.stat_max("smasher", 5) == 0 and PETanks.stat_max("tank", 5) == 7,
		"Höchstwerte: 7, Smasher 10 auf Körperwerte und keine Kugelwerte")


# --- 2. Level -------------------------------------------------------------------------------

func _test_levels() -> void:
	print("Level und Punkte")
	var mono := true
	for i in range(1, PETanks.LEVEL_SCORE.size()):
		if PETanks.LEVEL_SCORE[i] <= PETanks.LEVEL_SCORE[i - 1]:
			mono = false
	check(PETanks.LEVEL_SCORE.size() == 45 and mono, "45 Level, Punkte steigen")
	check(PETanks.level_for_score(0) == 1 and PETanks.level_for_score(787) == 15 and PETanks.level_for_score(786) == 14,
		"Level 15 ab 787 Punkten")
	check(PETanks.level_for_score(23536) == 45 and PETanks.level_for_score(1e7) == 45, "Level 45 ab 23.536, nicht darüber")
	check(PETanks.points_for_level(28) == 27 and PETanks.points_for_level(29) == 27 and PETanks.points_for_level(30) == 28,
		"Skillpunkte: Level 2–28 je einer, 29 keiner, 30 einer")
	check(PETanks.points_for_level(45) == 33, "33 Skillpunkte bei Level 45")
	check(PEWorld.respawn_level(45) == 22 and PEWorld.respawn_level(30) == 15 and PEWorld.respawn_level(1) == 1,
		"Level nach dem Tod: Hälfte, höchstens 22")
	var w := _empty()
	var t := _tank(w, 1, Vector2(500, 500))
	w.add_score(t, 800)
	check(t.level == 15 and t.points == 14, "800 Punkte → Level 15 mit 14 Skillpunkten")
	var r15 := t.radius
	w.add_score(t, 30000)
	check(t.level == 45 and t.points == 33 and t.radius > r15, "Level 45: 33 Punkte, Panzer größer")
	w.dispose()


# --- 3. Werte -------------------------------------------------------------------------------

func _test_stats() -> void:
	print("Werte")
	var w := _empty()
	var t := _tank(w, 1, Vector2(500, 500), "tank", 45)
	var rt0 := w.reload_time(t)
	var sp0 := w.speed_of(t)
	var hp0 := t.max_hp
	for i in 7:
		w.add_stat(t, 6)
	check(t.stats[6] == 7 and not w.add_stat(t, 6), "Nachladen höchstens 7")
	check(w.reload_time(t) < rt0 * 0.6, "7 Punkte Nachladen: deutlich schneller (%.2f → %.2f s)" % [rt0, w.reload_time(t)])
	w.add_stat(t, 7)
	w.add_stat(t, 1)
	check(w.speed_of(t) > sp0 and t.max_hp == hp0 + 20.0, "Bewegungstempo und Max. Leben (+20) wirken")
	w.add_stat(t, 5)
	w.add_stat(t, 4)
	var spent := t.points
	w.upgrade(t, "machine_gun")
	w.set_class(t, "smasher")
	check(t.stats[5] == 0 and t.stats[4] == 0 and t.stats[6] == 0 and t.points == spent + 9,
		"Smasher: Kugelwerte werden zurückgegeben")
	for i in 12:
		w.add_stat(t, 2)
	check(t.stats[2] == 10, "Smasher: Körperschaden bis 10")
	var w2 := _empty()
	var a := _tank(w2, 1, Vector2(500, 500))
	check(not w2.add_stat(a, 0), "ohne Skillpunkte geht nichts")
	check(not w2.upgrade(a, "twin"), "Twin erst ab Level 15")
	w2.set_level(a, 15)
	check(w2.upgrade(a, "twin") and a.cls == "twin" and a.reload.size() == 2, "Upgrade zu Twin mit zwei Läufen")
	check(not w2.upgrade(a, "assassin"), "Assassin nicht von Twin aus")
	w.dispose()
	w2.dispose()


# --- 4. Kampf -------------------------------------------------------------------------------

func _test_combat() -> void:
	print("Kampfregeln")
	var w := _empty()
	var t := _tank(w, 1, Vector2(500, 500))
	var sq := _shape(w, PEObj.S.SQUARE, Vector2(700, 500))
	t.aim = Vector2.RIGHT
	t.angle = 0.0
	t.firing = true
	var shots := 0
	for i in 200:
		w.step(DT)
		for e: Array in w.events:
			if e[0] == "shot":
				shots += 1
		w.events.clear()
		if not sq.alive:
			break
	check(not sq.alive, "Basis-Panzer zerstört ein Quadrat")
	check(shots == 2, "Quadrat braucht zwei Kugeln (%d)" % shots)
	check(t.score == 10, "Quadrat gibt 10 Punkte")
	# Pentagon mit 100 Leben hält viele Kugeln aus und wird weggeschoben
	var pe := _shape(w, PEObj.S.PENTAGON, Vector2(800, 500))
	var p0 := pe.pos
	_run(w, 1.5)
	check(pe.alive and pe.hp < pe.max_hp, "Fünfeck nimmt Schaden, lebt noch")
	check(pe.pos.x > p0.x + 5.0, "Kugeln schieben das Fünfeck weg")
	t.firing = false
	# Gleiches Team: keine Wirkung
	var w2 := _empty()
	var a := _tank(w2, 1, Vector2(500, 500))
	var b := _tank(w2, 1, Vector2(650, 500))
	a.aim = Vector2.RIGHT
	a.angle = 0.0
	a.firing = true
	_run(w2, 1.0)
	check(b.hp == b.max_hp, "Kugeln treffen das eigene Team nicht")
	b.team = 2
	b.shield = 3.0
	_run(w2, 0.6)
	check(b.hp == b.max_hp, "Schutz nach dem Erscheinen")
	b.shield = 0.0
	_run(w2, 1.0)
	check(b.hp < b.max_hp, "feindlicher Panzer nimmt Schaden")
	# Belohnung: Punkte des Opfers, höchstens 23.536
	var w3 := _empty()
	var k := _tank(w3, 1, Vector2(500, 500))
	var v := _tank(w3, 2, Vector2(560, 500), "tank", 45)
	v.score = 50000.0
	v.hp = 0.5
	v.last_hit = k
	w3.step(DT)
	check(not v.alive and k.score == 23536.0 and k.level == 45 and k.kills == 1, "Abschuss gibt Punkte des Opfers (höchstens 23.536)")
	var died := false
	for e: Array in w3.events:
		if e[0] == "death" and e[1] == v and e[2] == k:
			died = true
	check(died, "Ereignis „death“ mit Täter")
	# Rammen: zwei Panzer berühren sich → beide verlieren Leben und stoßen sich ab
	var w4 := _empty()
	var r1 := _tank(w4, 1, Vector2(500, 500))
	var r2 := _tank(w4, 2, Vector2(530, 500))
	w4.step(DT)
	check(r1.hp < r1.max_hp and r2.hp < r2.max_hp and r1.vel.x < 0.0 and r2.vel.x > 0.0, "Rammen: Schaden und Abstoßen")
	for x in [w, w2, w3, w4]:
		x.dispose()


# --- 5. Waffen ------------------------------------------------------------------------------

func _test_weapons() -> void:
	print("Waffen")
	var silent := []
	for c in PETanks.tree_classes():
		var w := _empty()
		var t := _tank(w, 1, Vector2(1500, 1500), c, 45)
		t.aim = Vector2.RIGHT
		t.firing = true
		t.cursor = Vector2(1900, 1500)
		var made := 0
		var n0 := w.next_id
		_run(w, 3.0)
		made = w.next_id - n0
		var d: Dictionary = PETanks.info(c)
		var expect: bool = not (d["barrels"] as Array).is_empty() or not (d["turrets"] as Array).is_empty()
		if c == "necromancer":
			expect = false
		if expect and made == 0:
			silent.append(c)
		if c == "smasher" and made != 0:
			silent.append("smasher feuert")
		w.dispose()
	check(silent.is_empty(), "jede Klasse mit Läufen feuert, Smasher nicht %s" % str(silent))
	# Overseer: höchstens 8 Drohnen, greifen den Zielpunkt an
	var w := _empty()
	var o := _tank(w, 1, Vector2(1500, 1500), "overseer", 45)
	_run(w, 15.0)
	check(o.drones == 8 and _count(w, PEObj.K.DRONE, o) == 8, "Overseer: 8 Drohnen (%d)" % o.drones)
	o.cursor = Vector2(2200, 1500)
	o.firing = true
	_run(w, 3.0)
	var near := 0
	for d in w.objs:
		if d.owner == o and d.kind == PEObj.K.DRONE and d.pos.distance_to(o.cursor) < 200.0:
			near += 1
	check(near >= 6, "Drohnen fliegen zum Zielpunkt (%d von 8)" % near)
	o.firing = false
	o.special = true
	_run(w, 1.5)
	var far := 0
	for d in w.objs:
		if d.owner == o and d.kind == PEObj.K.DRONE and d.pos.distance_to(o.cursor) > 300.0:
			far += 1
	check(far >= 6, "LT stößt Drohnen vom Zielpunkt ab")
	o.hp = -1.0
	w.step(DT)
	check(_count(w, PEObj.K.DRONE) == 0, "Drohnen vergehen mit ihrem Panzer")
	# Necromancer: keine eigenen Drohnen, aber Quadrate werden zu Drohnen
	var w2 := _empty()
	var nc := _tank(w2, 1, Vector2(1500, 1500), "necromancer", 45)
	_run(w2, 3.0)
	check(nc.drones == 0, "Necromancer erzeugt keine Drohnen von selbst")
	var sq := _shape(w2, PEObj.S.SQUARE, Vector2(1540, 1500))
	sq.hp = 0.1
	sq.last_hit = nc
	w2.step(DT)
	check(nc.drones == 1 and _count(w2, PEObj.K.DRONE, nc) == 1, "Necromancer: zerstörtes Quadrat wird zur Drohne")
	check(w2.drone_limit(nc) == 20 + 2 * nc.stats[6], "Necromancer: Drohnenanzahl wächst mit Nachladen")
	# Factory: höchstens 6 Minions, die schießen
	var w3 := _empty()
	var f := _tank(w3, 1, Vector2(1500, 1500), "factory", 45)
	_run(w3, 30.0)
	check(f.drones == 6 and _count(w3, PEObj.K.MINION, f) == 6, "Factory: 6 Minions (%d)" % f.drones)
	var enemy := _tank(w3, 2, Vector2(1800, 1500))
	enemy.invuln = true
	var b0 := _count(w3, PEObj.K.BULLET)
	_run(w3, 1.0)
	check(_count(w3, PEObj.K.BULLET) > b0, "Minions schießen auf Gegner in der Nähe")
	# Trapper: Fallen bremsen ab und vergehen nach ihrer Lebenszeit
	var w4 := _empty()
	var tr := _tank(w4, 1, Vector2(1500, 1500), "trapper", 45)
	tr.firing = true
	w4.step(DT)
	_run(w4, 0.1)
	tr.firing = false
	_run(w4, 2.0)
	var trap: PEObj = null
	for x in w4.objs:
		if x.kind == PEObj.K.TRAP:
			trap = x
	check(trap != null and trap.vel.length() < 15.0, "Falle kommt zum Stehen")
	_run(w4, PEWorld.TRAP_LIFE)
	check(_count(w4, PEObj.K.TRAP) == 0, "Falle vergeht nach %d s" % int(PEWorld.TRAP_LIFE))
	# Autotürme zielen selbst
	var w5 := _empty()
	var a3 := _tank(w5, 1, Vector2(1500, 1500), "auto_3", 45)
	var tgt := _tank(w5, 2, Vector2(1500, 1850))
	tgt.invuln = true
	_run(w5, 2.0)
	var aimed := 0
	for i in 3:
		if absf(angle_difference(a3.turret_angle[i], (tgt.pos - PEArms.turret_pos(a3, i)).angle())) < 0.3:
			aimed += 1
	check(aimed == 3 and _count(w5, PEObj.K.BULLET, a3) > 0, "Auto 3: alle Türme zielen auf den Gegner und feuern")
	# Rakete beschleunigt, Skimmer schießt zur Seite
	var w6 := _empty()
	var rk := _tank(w6, 1, Vector2(1000, 1500), "rocketeer", 45)
	rk.firing = true
	w6.step(DT)
	rk.firing = false
	var rocket: PEObj = null
	for x in w6.objs:
		if x.kind == PEObj.K.BULLET and x.sub == PEObj.B.ROCKET:
			rocket = x
	var v0 := rocket.vel.length() if rocket else 0.0
	_run(w6, 0.5)
	check(rocket != null and rocket.vel.length() > v0 * 1.5 and _count(w6, PEObj.K.BULLET, rk) > 2, "Rakete beschleunigt und stößt Kugeln aus")
	var w7 := _empty()
	var sk := _tank(w7, 1, Vector2(1000, 1500), "skimmer", 45)
	sk.firing = true
	w7.step(DT)
	sk.firing = false
	_run(w7, 0.6)
	check(_count(w7, PEObj.K.BULLET, sk) > 3, "Skimmer schießt im Flug zur Seite")
	# Stalker wird unsichtbar, wenn er stillsteht
	var w8 := _empty()
	var st := _tank(w8, 1, Vector2(1000, 1500), "stalker", 45)
	_run(w8, 3.0)
	check(st.alpha < 0.05, "Stalker unsichtbar nach Stillstand")
	st.move = Vector2.RIGHT
	_run(w8, 0.4)
	check(st.alpha > 0.9, "Stalker wieder sichtbar beim Fahren")
	# Destroyer: kräftiger Rückstoß
	var w9 := _empty()
	var de := _tank(w9, 1, Vector2(1500, 1500), "destroyer", 45)
	de.aim = Vector2.RIGHT
	de.angle = 0.0
	de.firing = true
	w9.step(DT)
	check(de.vel.x < -40.0, "Destroyer: Rückstoß nach hinten (%.0f)" % de.vel.x)
	for x in [w, w2, w3, w4, w5, w6, w7, w8, w9]:
		x.dispose()


# --- 6. Modi --------------------------------------------------------------------------------

func _test_modes() -> void:
	print("Modi")
	var expect_bots := [35, 35, 35, 35, 35, 30, 0]
	for m in 7:
		var w := PEWorld.new()
		w.setup(m, 11)
		var bots := 0
		for t in w.tanks:
			if t.role == PEObj.R.BOT:
				bots += 1
		var shapes := w.sleepers.size()
		for o in w.objs:
			if o.kind == PEObj.K.SHAPE:
				shapes += 1
		check(bots == expect_bots[m] and shapes > 40, "%s: %d Bots, %d Formen" % [PEWorld.MODE_NAMES[m], bots, shapes])
		w.dispose()
	# 2 Teams: Teams ausgeglichen, Basis schützt
	var w := PEWorld.new()
	w.setup(PEWorld.Mode.TEAMS2, 3)
	var p := w.spawn_tank(1, PEObj.R.PLAYER, "Du")
	var blue := 1
	var red := 0
	for t in w.tanks:
		if t.role == PEObj.R.BOT:
			if t.team == 1:
				blue += 1
			else:
				red += 1
	check(blue == 18 and red == 18, "2 Teams: 18 gegen 18 mit Spieler")
	check(w.bases.size() == 2 and (w.bases[0]["rect"] as Rect2).has_point(p.pos), "Spieler erscheint in der blauen Basis")
	var intruder: PEObj = null
	for t in w.tanks:
		if t.team == 2 and t.role == PEObj.R.BOT:
			intruder = t
			break
	intruder.role = PEObj.R.PLAYER
	intruder.pos = (w.bases[0]["rect"] as Rect2).get_center()
	intruder.shield = 0.0
	intruder.move = Vector2.ZERO
	var hp0 := intruder.hp
	_run(w, 4.0)
	check(not intruder.alive or intruder.hp < hp0 * 0.5, "Schutzdrohnen der Basis greifen Eindringlinge an")
	w.dispose()
	# 4 Teams
	var w4 := PEWorld.new()
	w4.setup(PEWorld.Mode.TEAMS4, 3)
	var counts := {}
	for t in w4.tanks:
		counts[t.team] = int(counts.get(t.team, 0)) + 1
	check(w4.bases.size() == 4 and counts.get(1, 0) == 8 and counts.get(2, 0) == 9 and counts.get(3, 0) == 9, "4 Teams: 4 Basen, 9 je Team (Blau 8 + Spieler)")
	w4.dispose()
	# Domination: alle vier Dominatoren erobern → Sieg, Arena-Schließer kommen
	var wd := PEWorld.new()
	wd.setup(PEWorld.Mode.DOMINATION, 4)
	var hero := wd.spawn_tank(1, PEObj.R.PLAYER, "Du")
	check(wd.dominators.size() == 4, "Domination: 4 Dominatoren")
	for i in 4:
		var d: PEObj = wd.dominators[i]
		d.hp = -1.0
		d.last_hit = hero
		wd.step(DT)
	var all_blue := true
	for d in wd.dominators:
		if d.team != 1 or not d.alive:
			all_blue = false
	check(all_blue, "zerstörte Dominatoren gehören dem Team des Täters")
	check(wd.winner == 1, "alle vier erobert → Team Blau gewinnt")
	var closers := 0
	for t in wd.tanks:
		if t.role == PEObj.R.CLOSER:
			closers += 1
	check(closers > 0, "Arena-Schließer erscheinen")
	_run(wd, 3.0)
	wd.dispose()
	# Mothership
	var wm := PEWorld.new()
	wm.setup(PEWorld.Mode.MOTHERSHIP, 5)
	wm.spawn_tank(1, PEObj.R.PLAYER, "Du")
	check(wm.motherships.size() == 2, "Mothership: zwei Mutterschiffe")
	_run(wm, 5.0)
	var drones := 0
	for o in wm.objs:
		if o.kind == PEObj.K.DRONE and o.owner and o.owner.role == PEObj.R.MOTHERSHIP:
			drones += 1
	check(drones > 10, "Mutterschiffe setzen Drohnen ein (%d)" % drones)
	wm.motherships[1].hp = -1.0
	wm.step(DT)
	check(wm.winner == 1, "rotes Mutterschiff zerstört → Team Blau gewinnt")
	wm.dispose()
	# Maze: Mauern, niemand steckt darin, Kugeln enden an Mauern
	var wz := PEWorld.new()
	wz.setup(PEWorld.Mode.MAZE, 6)
	check(wz.maze != null and wz.maze.wall_count() > 80, "Maze: Mauern (%d Blöcke)" % wz.maze.wall_count())
	_run(wz, 20.0)
	var inside := 0
	for t in wz.tanks:
		if wz.maze.blocked_point(t.pos):
			inside += 1
	for o in wz.sleepers:
		if wz.maze.blocked_circle(o.pos, o.radius * 0.5):
			inside += 1
	check(inside == 0, "kein Panzer und keine Form in einer Mauer")
	var route := wz.maze.route(Vector2(150, 150), wz.size - Vector2(150, 150))
	check(route.size() > 10, "Wegsuche durch das Labyrinth (%d Wegpunkte)" % route.size())
	wz.dispose()
	# Boss
	var wb := _empty()
	wb.with_bots = true
	var killer := _tank(wb, 1, Vector2(500, 500))
	var boss := wb.spawn_boss("guardian")
	check(wb.events.size() > 0 and wb.events[-1][0] == "boss", "Boss erscheint mit Meldung")
	boss.hp = -1.0
	boss.last_hit = killer
	wb.step(DT)
	check(killer.score == PEWorld.BOSS_SCORE and wb.boss == null, "Boss besiegt: 30.000 Punkte")
	wb.dispose()


# --- 7. Bots ------------------------------------------------------------------------------

func _test_bots() -> void:
	print("Bots und Rechenzeit")
	var w := PEWorld.new()
	w.setup(PEWorld.Mode.FFA, 21)
	var p := w.spawn_tank(1, PEObj.R.PLAYER, "Du")
	p.invuln = true
	var levels := {}
	for t in w.tanks:
		levels[t] = t.score
	var kills := 0
	var pops := 0
	var times := PackedInt32Array()
	for i in 90 * 60:
		w.step(DT)
		times.append(w.perf_step_us)
		for e: Array in w.events:
			if e[0] == "death" and (e[1] as PEObj).role == PEObj.R.BOT:
				kills += 1
		w.events.clear()
	var gained := 0
	for t: PEObj in levels:
		if t.role == PEObj.R.BOT and t.score > float(levels[t]) + 50.0:
			gained += 1
	check(gained >= 10, "Bots sammeln Punkte (%d von 35)" % gained)
	check(kills >= 2, "Bots zerstören einander (%d in 60 s)" % kills)
	var classes := {}
	var arch := {}
	for t in w.tanks:
		if t.role == PEObj.R.BOT:
			classes[t.cls] = true
			arch[t.style] = true
	check(classes.size() >= 10 and arch.size() >= 5, "gemischte Klassen (%d) und Spielweisen (%s)" % [classes.size(), str(arch.keys())])
	var stuck := 0
	for t in w.tanks:
		if t.role == PEObj.R.BOT and (t.pos.x < 0 or t.pos.y < 0 or t.pos.x > w.size.x or t.pos.y > w.size.y):
			stuck += 1
	check(stuck == 0, "kein Bot außerhalb der Arena")
	var sorted := times.duplicate()
	sorted.sort()
	var sum := 0
	for x in sorted:
		sum += x
	var avg := sum / float(sorted.size()) / 1000.0
	var p99 := sorted[int(sorted.size() * 0.99)] / 1000.0
	print("       Rechenzeit FFA: Ø %.2f ms, 99. Perzentil %.2f ms, %d Objekte" % [avg, p99, w.objs.size() + w.sleepers.size()])
	check(avg < 6.0 and p99 < 12.0, "Rechenzeit je Takt im Rahmen (Ø %.2f ms, 99 %% %.2f ms)" % [avg, p99])
	w.dispose()


# --- 8. Ablauf ------------------------------------------------------------------------------

func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _test_flow() -> void:
	print("Ablauf")
	var g: Node = load("res://games/polyevolve/polyevolve.tscn").instantiate()
	g.player_input = false
	root.add_child(g)
	await _frames(3)
	check(not OS.low_processor_usage_mode, "im Spiel Stromsparmodus aus")
	check(g.state == g.State.TITLE and g.title_menu.visible and g.title_menu.active, "Titel: Modusauswahl offen")
	check(g.title_menu.items.size() == 9 and g.title_menu.items[0] == "FFA" and g.title_menu.items[6] == "Sandbox"
		and g.title_menu.items[8] == "Zurück zum Hauptmenü", "7 Modi, Steuerung, Zurück")
	check(not g.hud.visible, "Anzeige im Titel ausgeblendet")
	check(not g.render.is_physics_interpolated() and not g.render._root.is_physics_interpolated(),
		"Darstellung von Godots Interpolation ausgenommen (interpoliert selbst)")
	g.title_menu.move_by(3)
	check(g._desc_title.text == "Domination", "Beschreibung folgt der Auswahl")
	g._on_title(7)
	check(g.state == g.State.HELP and g.help.visible, "Steuerung aus dem Titel")
	g._close_help()
	check(g.state == g.State.TITLE and g.title_menu.active, "zurück zum Titel")
	# Start FFA
	g._on_title(0)
	check(g.state == g.State.PLAY and g.world.mode == PEWorld.Mode.FFA and g.world.player != null and g.hud.visible, "FFA startet")
	var t0: int = g.ticks
	await _frames(45)
	check(g.ticks - t0 == 45, "genau ein Spieltakt je Physiktakt (%d in 45)" % (g.ticks - t0))
	var p: PEObj = g.world.player
	check(p.alive and p.shield > 0.0, "Spieler erscheint mit Schutz")
	# Pause
	g._open_pause()
	var tm: float = g.world.time
	await _frames(20)
	check(g.state == g.State.PAUSE and g.world.time == tm, "Pause hält die Arena an")
	check(g.pause_menu.items.size() == 4, "Pause: Weiter, Steuerung, Modus wechseln, Hauptmenü")
	g._on_pause(1)
	check(g.state == g.State.HELP, "Steuerung aus der Pause")
	g._close_help()
	check(g.state == g.State.PAUSE and g.pause_menu.active, "zurück in die Pause")
	g._on_pause(0)
	check(g.state == g.State.PLAY, "Weiter")
	# Werte und Upgrade über die Anzeige
	g.world.set_level(p, 15)
	await _frames(2)
	await process_frame
	check(g.hud.cards.size() == 4, "Level 15: vier Upgrade-Karten")
	g.world.upgrade(p, str(g.hud.cards[1]))
	check(p.cls == "sniper", "Upgrade gewählt (Sniper)")
	g._add_stat(6)
	check(p.stats[6] == 1, "Punkt in Nachladen")
	# Tod und Weiter
	g.world.set_level(p, 30)
	p.shield = 0.0
	p.hp = -1.0
	await _frames(3)
	check(g.state == g.State.DEAD and not g.death_menu.visible, "Tod: kurz die Arena, dann das Menü")
	await _frames(int(g.DEATH_DELAY * 90) + 5)
	check(g.death_menu.visible and str(g.death_menu.items[0]).contains("Level 15"), "Todesbildschirm: Weiter ab Level 15")
	g._on_death(0)
	check(g.state == g.State.PLAY and p.alive and p.level == 15 and p.cls == "tank", "Weiter: wieder da mit Level 15 als Tank")
	# Sandbox
	g.start_game(PEWorld.Mode.SANDBOX)
	var sp: PEObj = g.world.player
	check(g.world.tanks.size() == 1, "Sandbox ohne Bots")
	g._open_pause()
	check(g.pause_menu.items.has("Panzer wählen"), "Sandbox: Panzer wählen in der Pause")
	g._on_pause(g.pause_menu.items.find("Panzer wählen"))
	check(g.state == g.State.PICK and g.picker.visible and g.picker.classes.size() == 48, "Panzerauswahl mit 48 Panzern")
	g._on_pick("annihilator")
	check(sp.cls == "annihilator" and sp.level == 45 and g.state == g.State.PLAY, "Annihilator gewählt (Level 45)")
	# Modus wechseln
	g._open_pause()
	g._on_pause(g.pause_menu.items.find("Modus wechseln"))
	check(g.state == g.State.TITLE and g.title_menu.active, "Modus wechseln → Titel")
	# Alle Modi einmal in der echten Szene
	for m in 7:
		g.start_game(m)
		await _frames(30)
		check(g.state == g.State.PLAY and g.world.player.alive, "%s läuft in der Szene" % PEWorld.MODE_NAMES[m])
	g.queue_free()
	await process_frame


# --- 9. Klänge ------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var names := {"pe_shot": true, "music_polyevolve": true}
	var re := RegEx.create_from_string("\"((?:pe|music)_[a-z0-9_]+)\"")
	for f in DirAccess.get_files_at("res://games/polyevolve"):
		if not f.ends_with(".gd"):
			continue
		var text := FileAccess.get_file_as_string("res://games/polyevolve/" + f)
		for m in re.search_all(text):
			var n := m.get_string(1)
			if n.begins_with("pe_") and (n.ends_with("_") or n in ["pe_left", "pe_right", "pe_up", "pe_down", "pe_fire",
					"pe_special", "pe_autofire", "pe_autospin", "pe_stat_up", "pe_stat_down", "pe_stat_add", "pe_card_prev",
					"pe_card_next", "pe_evolve", "pe_levelup", "pe_pause", "pe_aim_left", "pe_aim_right", "pe_aim_up", "pe_aim_down"]):
				if n != "pe_evolve" and n != "pe_levelup":
					continue
			names[n] = true
	var missing := []
	for n: String in names:
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(missing.is_empty(), "alle %d Klänge vorhanden %s" % [names.size(), str(missing)])
