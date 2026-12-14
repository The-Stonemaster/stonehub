extends SceneTree
## Tests für Stonecart (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_stonecart.gd
## Daten, Strecken (Geometrie, Startaufstellung, Kisten, Lücken auch in 50 ccm schaffbar), Fahrphysik (Gas,
## Münzen, Hüpfer, Drift mit Mini-Turbo, Raketenstart, Fehlstart, Windschatten, Offroad, Bande, Bergung),
## alle Items, Item-Verteilung nach Platz, KI-Rennen auf allen Strecken, Grand-Prix-Wertung, Fortschritt und
## Geister (versionsübergreifend, kaputte Dateien), echte Spielszene mit Tastendrücken, Klänge, Rechenzeit.

const DT := 1.0 / 90.0

var failures := 0
var checks := 0
var tick_us: Array[float] = []


func _initialize() -> void:
	await process_frame
	SKSave.dir = "user://stonecart_test"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SKSave.dir))
	_clean_saves()
	_test_data()
	_test_tracks()
	_test_physics()
	_test_items()
	_test_distribution()
	_test_ai_races()
	_test_gp_rules()
	_test_save()
	_test_ghost()
	await _test_scene()
	_test_sounds()
	_test_speed()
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
	var d := ProjectSettings.globalize_path(SKSave.dir)
	if not DirAccess.dir_exists_absolute(d):
		return
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d + "/" + f)


# --- Hilfen ---------------------------------------------------------------------------------------------

## Rennen ohne Grafik. n Karts, Kart 0 ist der Spieler (ohne KI, Eingaben setzt der Test).
func _race(tid: String, n := 3, mode := "vs", cls := "150", mirror := false) -> SKRace:
	var tr := SKTrack.new()
	tr.build(tid, mirror)
	var race := SKRace.new()
	race.auto_step = false
	root.add_child(race)
	var chars := ["magier", "kim", "bruno", "r7", "kobold", "fee", "baer", "fuchs"]
	var entries: Array = []
	for i in n:
		entries.append({"char": chars[i], "kart": ["renner", "flitzer", "brecher"][i % 3], "player": i == 0})
	race.setup(tr, entries, mode, cls, 7)
	return race


## Countdown überspringen.
func _go(race: SKRace) -> void:
	race.start_countdown()
	race.countdown = 0.005
	race.step(DT)
	race.take_events()


func _steps(race: SKRace, sec: float, collect: Array = []) -> void:
	for i in int(sec * 90.0):
		race.step(DT)
		collect.append_array(race.take_events())


func _types(events: Array) -> Dictionary:
	var out := {}
	for e: Dictionary in events:
		out[str(e["type"])] = int(out.get(str(e["type"]), 0)) + 1
	return out


## Kart auf die Hauptstrecke setzen (Abstand vom Start in m, Querlage d), stehend.
func _put(race: SKRace, k: SKKart, ahead: float, d := 0.0) -> void:
	var m := race.track.main()
	var s := m.wrap_s(race.track.start_s + ahead)
	k.place_at(race.world, 0, s, d)
	k.vel = Vector3.ZERO
	k.speed = 0.0
	k.progress = ahead
	k.main_s = s
	race._rank()


## Einfache Linienverfolgung (Ideallinie, Tempo nach Kurve) für Fahrtests ohne KI.
func _follow(race: SKRace, k: SKKart) -> void:
	var m := race.track.main()
	var s_here := k.hit.s if k.hit.path == 0 else k.safe_s
	var look := 9.0 + maxf(k.speed, 0.0) * 0.45
	var s_t := m.wrap_s(s_here + look)
	var kt := int(s_t / m.step) % m.n
	var target := m.point(s_t, race.track.line[kt])
	var to := target - k.pos
	to -= k.up * to.dot(k.up)
	var side := to.normalized().dot(k.right())
	k.in_steer = clampf(side * 2.2, -1.0, 1.0)
	k.in_gas = true
	k.in_brake = false


# --- Daten ------------------------------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	check(SKDefs.CHARS.size() == 8, "8 Fahrer")
	check(SKDefs.KARTS.size() == 3, "3 Karts")
	check(SKDefs.TRACK_ORDER.size() == 4, "4 Strecken")
	check(SKDefs.CLASSES.size() == 4, "4 Klassen (50, 100, 150, Spiegel)")
	var weights := {}
	for c: Dictionary in SKDefs.CHARS:
		weights[c["weight"]] = int(weights.get(c["weight"], 0)) + 1
	check(weights.size() == 3, "alle drei Gewichtsklassen besetzt")
	var crossover := 0
	for c: Dictionary in SKDefs.CHARS:
		if c["from"] != "neu":
			crossover += 1
	check(crossover == 4, "4 Fahrer aus anderen Stonehub-Spielen, 4 neue")
	var ids := SKDefs.item_ids()
	check(ids.size() >= 45, "mindestens 45 Items (%d)" % ids.size())
	var names := {}
	var groups := {}
	for id: String in ids:
		names[SKDefs.item_name(id)] = true
		groups[SKDefs.ITEMS[id]["group"]] = int(groups.get(SKDefs.ITEMS[id]["group"], 0)) + 1
	check(names.size() == ids.size(), "Item-Namen eindeutig")
	check(int(groups.get("eigen", 0)) == 5, "5 eigene Items")
	for own: String in ["funken", "kies", "tausch", "lawine", "sturm"]:
		check(ids.has(own), "eigenes Item %s" % SKDefs.item_name(own))
	var meshes_ok := true
	for id: String in ids:
		var mesh := SKItemArt.mesh(id)
		if mesh == null or mesh.get_surface_count() == 0:
			meshes_ok = false
	check(meshes_ok, "alle Items haben ein Modell")
	check(SKDefs.POINTS == [10, 8, 6, 4, 3, 2, 1, 0], "Punkte 10-8-6-4-3-2-1-0")
	var s_light := SKDefs.stats("fee", "flitzer", "150")
	var s_heavy := SKDefs.stats("baer", "brecher", "150")
	check(s_heavy["vmax"] > s_light["vmax"] and s_light["accel"] > s_heavy["accel"] and s_heavy["mass"] > s_light["mass"],
		"schwer: schneller und schwerer, leicht: beschleunigt besser")
	check(SKDefs.stats("kim", "renner", "50")["vmax"] < SKDefs.stats("kim", "renner", "100")["vmax"], "50 ccm langsamer als 100 ccm")
	for c: Dictionary in SKDefs.CHARS:
		var cd := SKChars.build(str(c["id"]))
		var tris := _tris(cd["body"]) + _tris(cd["head"])
		for e: Dictionary in cd["extras"]:
			tris += _tris(e["mesh"])
		check(tris > 2500, "Fahrer %s mit vielen Details (%d Dreiecke)" % [c["name"], tris])


func _tris(mesh: ArrayMesh) -> int:
	var n := 0
	for i in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(i)
		var idx = arr[Mesh.ARRAY_INDEX]
		n += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


# --- Strecken ----------------------------------------------------------------------------------------------

func _test_tracks() -> void:
	print("Strecken")
	for tid: String in SKDefs.TRACK_ORDER:
		var t0 := Time.get_ticks_msec()
		var tr := SKTrack.new()
		tr.build(tid)
		var ms := Time.get_ticks_msec() - t0
		var m := tr.main()
		check(m.length > 800.0 and m.length < 1400.0, "%s: Länge %.0f m (Aufbau %d ms)" % [tr.def["name"], m.length, ms])
		var min_r := INF
		for k in m.n:
			if absf(m.kappa[k]) > 1e-6:
				min_r = minf(min_r, 1.0 / absf(m.kappa[k]))
		check(min_r >= 17.0, "%s: engste Kurve %.1f m" % [tr.def["name"], min_r])
		var grid_ok := true
		for i in 8:
			var g := tr.grid_slot(i)
			var hit := SKWorld.Hit.new()
			tr.world.query(m.point(g.x, g.y) + Vector3.UP, 0, -1, hit)
			if not hit.ok or not hit.road:
				grid_ok = false
		check(grid_ok, "%s: alle 8 Startplätze auf der Fahrbahn" % tr.def["name"])
		check(tr.box_slots.size() >= 16, "%s: Item-Kisten (%d)" % [tr.def["name"], tr.box_slots.size()])
		check(tr.coin_slots.size() >= 20, "%s: Münzen (%d)" % [tr.def["name"], tr.coin_slots.size()])
		var gaps := 0
		for k in m.n:
			if m.no_floor[k] != 0 and m.no_floor[m._idx(k - 1)] == 0:
				gaps += 1
		check(gaps >= 1, "%s: Sprung über eine Lücke" % tr.def["name"])
		var mirrored := SKTrack.new()
		mirrored.build(tid, true)
		check(absf(mirrored.main().length - m.length) < 1.0 and absf(mirrored.main().pos_at(10.0).x + m.pos_at(10.0).x) < 0.5,
			"%s: Spiegel-Fassung gespiegelt, gleich lang" % tr.def["name"])
	# Lücken sind in jeder Klasse schaffbar, Linienverfolgung ohne Sturz und ohne Bande
	for cls: String in ["50", "150"]:
		for tid: String in SKDefs.TRACK_ORDER:
			var race := _race(tid, 1, "tt", cls)
			race.player.item = ""
			_go(race)
			var falls := 0
			var t := 0.0
			while t < 200.0 and race.player.lap < 3:
				_follow(race, race.player)
				race.step(DT)
				t += DT
				for e in race.take_events():
					if e["type"] == "k_fall":
						falls += 1
			check(race.player.lap >= 3 and falls == 0, "%s ccm %s: drei Runden in %.0f s ohne Sturz" % [cls, race.track.def["name"], t])
			race.free()


# --- Fahrphysik ------------------------------------------------------------------------------------------

func _test_physics() -> void:
	print("Fahrphysik")
	var race := _race("wiesen", 2)
	var k := race.player
	_go(race)
	_put(race, k, 5.0)
	k.in_gas = true
	var ev: Array = []
	_steps(race, 5.0, ev)
	check(k.speed > k.vmax * 0.93, "Gas: Höchsttempo erreicht (%.1f von %.1f m/s)" % [k.speed, k.vmax])
	var v0 := k.top_speed()
	k.coins = 10
	check(absf(k.top_speed() / v0 - 1.08) < 0.005, "10 Münzen: 8 % schneller")
	k.coins = 0
	# Bremsen
	k.in_gas = false
	k.in_brake = true
	_steps(race, 1.5)
	check(k.speed < 6.0, "Bremsen")
	k.in_brake = false
	race.free()
	# Hüpfer, Drift, Mini-Turbo
	race = _race("wiesen", 1)
	k = race.player
	_go(race)
	_put(race, k, 0.0)
	k.in_gas = true
	_steps(race, 3.0)
	ev.clear()
	k.in_steer = 1.0
	k.in_drift = true
	_steps(race, 0.6, ev)
	check(_types(ev).has("k_hop"), "R1: Hüpfer")
	check(k.drift_dir == 1, "Hüpfer mit Lenken: Drift nach rechts")
	var tt := 0.0
	var blue := false
	while tt < 1.2 and k.sparks < 2:
		k.in_steer = 1.0 if fmod(tt, 0.3) < 0.15 else -0.7
		race.step(DT)
		ev.append_array(race.take_events())
		blue = blue or k.sparks == 1
		tt += DT
	check(blue and k.sparks == 2 and k.drift_dir != 0, "Gegenlenken im Drift: erst blaue, dann rote Funken")
	k.in_drift = false
	ev.clear()
	_steps(race, 0.1, ev)
	check(_types(ev).has("k_boost_mt") and k.boost_t > 0.0, "R1 loslassen bei Rot: Mini-Turbo")
	race.free()
	# ohne Gegenlenken kein Mini-Turbo
	race = _race("wiesen", 1)
	k = race.player
	_go(race)
	_put(race, k, 0.0)
	k.in_gas = true
	_steps(race, 3.0)
	k.in_steer = 1.0
	k.in_drift = true
	_steps(race, 1.5)
	check(k.sparks == 0, "Drift ohne Gegenlenken: keine Funken")
	race.free()
	# Raketenstart und Fehlstart
	race = _race("wiesen", 2)
	race.start_countdown()
	ev.clear()
	while race.phase == SKRace.Phase.COUNTDOWN:
		race.player.in_gas = race.countdown <= 0.9
		race.step(DT)
		ev.append_array(race.take_events())
	check(race.player.boost_kind == "rocket" and race.player.boost_t > 0.0, "Gas beim Verschwinden der 2: Raketenstart")
	race.free()
	race = _race("wiesen", 2)
	race.start_countdown()
	while race.phase == SKRace.Phase.COUNTDOWN:
		race.player.in_gas = race.countdown <= 3.2
		race.step(DT)
	check(race.player.stall_t > 0.0, "zu früh Gas: Motor säuft ab")
	race.free()
	# Windschatten
	race = _race("wiesen", 2)
	_go(race)
	var lead := race.karts[1]
	lead.ai = null
	_put(race, lead, 14.0)
	_put(race, race.player, 6.0)
	ev.clear()
	for i in 90 * 4:
		lead.in_gas = true
		race.player.in_gas = true
		lead.in_steer = 0.0
		race.player.in_steer = 0.0
		race.step(DT)
		ev.append_array(race.take_events())
	check(_types(ev).has("slip"), "Windschatten: Schub nach kurzer Zeit")
	race.free()
	# Offroad bremst
	race = _race("wiesen", 1)
	k = race.player
	_go(race)
	var m := race.track.main()
	_put(race, k, 0.0, m.edge_at(race.track.start_s, 1) + 3.0)
	k.in_gas = true
	var top_off := 0.0
	for i in 90 * 3:
		k.in_steer = 0.0
		race.step(DT)
		if not k.hit.road:
			top_off = maxf(top_off, k.speed)
	check(top_off > 0.0 and top_off < k.vmax * 0.7, "Offroad: langsamer (%.1f m/s)" % top_off)
	race.free()
	# Bande hält das Kart auf der Strecke
	race = _race("wiesen", 1)
	k = race.player
	_go(race)
	_put(race, k, 0.0)
	k.in_gas = true
	_steps(race, 2.0)
	var inside := true
	for i in 90 * 4:
		k.in_steer = 1.0
		race.step(DT)
		if k.hit.ok and k.hit.path == 0 and absf(k.hit.d) > k.hit.edge + 0.3 and k.hit.wall == 1:
			inside = false
	check(inside, "Bande: Kart bleibt innerhalb")
	race.free()
	# Sturz in die Lücke: Bergung setzt hinter der Lücke wieder ab
	race = _race("wiesen", 1)
	k = race.player
	_go(race)
	m = race.track.main()
	var gap_s := -1.0
	for kk in m.n:
		if m.no_floor[kk] != 0:
			gap_s = kk * m.step
			break
	k.place_at(race.world, 0, m.wrap_s(gap_s + 3.0), 0.0)
	k.vel = m.tan_at(gap_s) * 4.0
	ev.clear()
	var t := 0.0
	while t < 8.0:
		k.in_gas = false
		race.step(DT)
		ev.append_array(race.take_events())
		t += DT
	var types := _types(ev)
	check(types.has("k_fall") and types.has("k_respawn_done"), "Sturz in die Lücke: Bergung")
	check(k.on_ground and k.respawn_t <= 0.0 and m.s_delta(gap_s, k.hit.s) > 0.0, "nach der Bergung hinter der Lücke auf der Bahn")
	race.free()
	# Turbo-Schanze gibt Schub
	race = _race("stadt", 1, "tt", "50")
	k = race.player
	_go(race)
	m = race.track.main()
	var ramp: Dictionary = {}
	for f: Dictionary in m.features:
		if f["kind"] == "ramp":
			ramp = f
	k.place_at(race.world, 0, m.wrap_s(float(ramp["s0"]) - 10.0), 0.0)
	k.vel = m.tan_at(float(ramp["s0"])) * 15.0
	ev.clear()
	for i in 90 * 2:
		k.in_gas = true
		k.in_steer = 0.0
		race.step(DT)
		ev.append_array(race.take_events())
	check(_types(ev).has("k_boost_ramp"), "Turbo-Schanze gibt Schub")
	race.free()


# --- Items -----------------------------------------------------------------------------------------------

func _item_race() -> SKRace:
	var race := _race("wiesen", 4)
	_go(race)
	for i in race.karts.size():
		race.karts[i].ai = null
	_put(race, race.karts[2], 60.0)
	_put(race, race.karts[1], 40.0)
	_put(race, race.player, 20.0)
	_put(race, race.karts[3], 5.0)
	return race


func _use(race: SKRace, k: SKKart, id: String, dir := 0, hold := 0.0) -> Array:
	k.item = id
	k.item_count = int(SKItems.TRAIL.get(id, 3 if id == "pilz3" else 1))
	k.in_dir = dir
	k.in_item = true
	var ev: Array = []
	_steps(race, maxf(DT, hold), ev)
	k.in_item = false
	_steps(race, 0.6, ev)
	k.in_dir = 0
	return ev


func _test_items() -> void:
	print("Items")
	var all_ok := true
	var bad: Array = []
	for id: String in SKDefs.item_ids():
		var race := _item_race()
		var k := race.player
		race.karts[1].item = "banane"
		var ev := _use(race, k, id)
		var ty := _types(ev)
		var used := ty.has("use") or ty.has("throw") or ty.has("hold") or ty.has("orbit")
		for key: String in ty:
			if key.begins_with("active_"):
				used = true
		var consumed := k.item == "" or k.item != id or k.item_count < int(SKItems.TRAIL.get(id, 3 if id == "pilz3" else 1))
		if not used or not consumed:
			all_ok = false
			bad.append(id)
		race.free()
	check(all_ok, "jedes Item lässt sich benutzen (%d)%s" % [SKDefs.item_ids().size(), "" if bad.is_empty() else " – nicht: %s" % str(bad)])
	# Wirkungen im Einzelnen
	var r := _item_race()
	_use(r, r.player, "pilz")
	check(r.player.boost_kind == "pilz", "Turbopilz: Schub")
	r.free()
	r = _item_race()
	_use(r, r.player, "stern")
	check(r.player.star_t > 0.0 and r.player.invincible(), "Glitzerstern: unbesiegbar")
	r.free()
	r = _item_race()
	_use(r, r.player, "blitz")
	check(r.karts[1].shrink_t > 0.0 and r.karts[2].shrink_t > 0.0 and r.player.shrink_t <= 0.0, "Schrumpfblitz: alle anderen schrumpfen")
	r.free()
	r = _item_race()
	var p0 := r.player.progress
	_use(r, r.player, "kugel")
	_steps(r, 2.0)
	check(r.player.bullet_t > 0.0 and r.player.progress - p0 > 60.0, "Torpedo: fährt von selbst schnell voraus")
	r.free()
	r = _item_race()
	_use(r, r.player, "tinte")
	check(r.karts[1].ink_t > 0.0 and r.karts[2].ink_t > 0.0 and r.karts[3].ink_t <= 0.0, "Tintenkrake: nur die Vorderen sehen schwarz")
	r.free()
	r = _item_race()
	r.karts[1].item = "stern"
	_use(r, r.player, "geist")
	check(r.player.ghost_t > 0.0 and r.player.item == "stern" and r.karts[1].item == "", "Klau-Geist: unsichtbar, klaut ein Item")
	r.free()
	r = _item_race()
	_use(r, r.player, "muenze")
	check(r.player.coins == 3, "Münzen: drei Münzen")
	r.free()
	r = _item_race()
	_use(r, r.player, "sturm")
	check(r.karts[1].wet_t > 0.0 and r.rain_t > 0.0 and r.player.wet_t <= 0.0, "Sturmstein: Regen, die anderen rutschen")
	r.free()
	r = _item_race()
	_use(r, r.player, "funken")
	check(r.player.spark_primed_t > 0.0 or r.player.sparks >= 2, "Funkenstein: nächster Drift startet mit roten Funken")
	r.free()
	r = _item_race()
	var ahead := r.kart_ahead(r.player)
	var before_pos := ahead.progress
	_use(r, r.player, "tausch")
	check(absf(r.player.progress - before_pos) < 8.0, "Platztausch-Rune: Platz mit dem Vordermann getauscht")
	r.free()
	# Banane hinten: der Hintermann dreht sich
	r = _item_race()
	var ev := _use(r, r.player, "banane", -1)
	var back := r.karts[3]
	for i in 90 * 4:
		back.in_gas = true
		back.in_steer = 0.0
		r.step(DT)
		ev.append_array(r.take_events())
	check(back.state == SKKart.St.SPIN or _types(ev).has("hit"), "Bananenschale hinten: Hintermann dreht sich")
	r.free()
	# Schutzherz fängt einen Treffer
	r = _item_race()
	_use(r, r.player, "herz")
	var obj := SKItems.spawn(r, "banane", r.player.pos + r.player.fwd * 4.0, r.karts[1])
	obj.state = "drop"
	ev = []
	for i in 90 * 2:
		r.player.in_gas = true
		r.step(DT)
		ev.append_array(r.take_events())
	check(_types(ev).has("heart_catch") and r.player.state == SKKart.St.NONE, "Schutzherz fängt die Banane")
	r.free()
	# Jagdkristall trifft den Ersten
	r = _item_race()
	ev = _use(r, r.karts[3], "stachel")
	var first := r.leader()
	for i in 90 * 12:
		r.step(DT)
		ev.append_array(r.take_events())
		if first.state != SKKart.St.NONE:
			break
	check(first.state == SKKart.St.LAUNCH and _types(ev).has("explode"), "Jagdkristall erwischt den Ersten (Explosion)")
	r.free()


func _test_distribution() -> void:
	print("Item-Verteilung")
	var race := _race("wiesen", 8)
	_go(race)
	var first := race.order[0]
	var last := race.order[7]
	var strong := ["pilz3", "goldpilz", "stern", "kugel", "blitz", "schlepp", "riesenpilz"]
	var n_first := 0
	var n_last := 0
	var forbidden := 0
	for i in 2000:
		var a := SKItems.roll(race, first)
		var b := SKItems.roll(race, last)
		if strong.has(a):
			n_first += 1
		if strong.has(b):
			n_last += 1
		if SKDefs.FRONT_FORBIDDEN.has(a):
			forbidden += 1
	check(forbidden == 0, "Erster bekommt nie Aufhol-Items")
	check(n_last > n_first * 4 and n_last > 400, "Letzter bekommt viel öfter starke Items (%d gegen %d)" % [n_last, n_first])
	var seen := {}
	for i in 6000:
		seen[SKItems.roll(race, race.order[i % 8])] = true
	check(seen.size() >= SKDefs.item_ids().size() - 2, "fast alle Items kommen vor (%d)" % seen.size())
	race.free()


# --- KI-Rennen ---------------------------------------------------------------------------------------------

func _test_ai_races() -> void:
	print("KI-Rennen")
	for tid: String in SKDefs.TRACK_ORDER:
		var race := _race(tid, 8, "vs", "150")
		race.player.ai = SKAI.new(race.player, race, 1.0, 0)
		race.start_countdown()
		var falls := 0
		var mts := 0
		var used := 0
		var t := 0.0
		while t < 260.0 and race.finish_count < 8:
			race.step(DT)
			t += DT
			for e in race.take_events():
				var tp := str(e["type"])
				match tp:
					"k_fall":
						falls += 1
					"k_boost_mt":
						mts += 1
					"use", "throw", "hold", "orbit":
						used += 1
					_:
						if tp.begins_with("active_"):
							used += 1
		tick_us.append(race.avg_tick_us())
		check(race.finish_count == 8, "%s: alle 8 im Ziel (%.0f s)" % [race.track.def["name"], t])
		check(falls <= 6, "%s: wenige Stürze (%d)" % [race.track.def["name"], falls])
		check(mts >= 20 and used >= 12, "%s: KI driftet mit Mini-Turbo (%d) und nutzt Items (%d)" % [race.track.def["name"], mts, used])
		race.free()
	var mir := _race("schlucht", 8, "vs", "spiegel", true)
	mir.player.ai = SKAI.new(mir.player, mir, 1.0, 0)
	mir.start_countdown()
	var tm := 0.0
	while tm < 260.0 and mir.finish_count < 8:
		mir.step(DT)
		mir.take_events()
		tm += DT
	check(mir.finish_count == 8, "Spiegel-Klasse: alle im Ziel")
	mir.free()


# --- Grand Prix --------------------------------------------------------------------------------------------

func _test_gp_rules() -> void:
	print("Grand Prix")
	check(SKSave.trophy_for(1) == "gold" and SKSave.trophy_for(3) == "bronze" and SKSave.trophy_for(4) == "", "Pokale für Platz 1–3")
	check(SKSave.rank_for(40) == "3 Sterne" and SKSave.rank_for(34) == "1 Stern" and SKSave.rank_for(10) == "D", "Wertung nach Punkten")
	var s := SKSave.new()
	check(not s.mirror_unlocked(), "Spiegel anfangs gesperrt")
	check(s.submit_cup("150", "silber", "A", 31), "Silber 150 ccm eingetragen")
	check(not s.mirror_unlocked(), "Silber schaltet Spiegel nicht frei")
	check(s.submit_cup("150", "gold", "1 Stern", 35), "Gold verbessert")
	check(s.mirror_unlocked(), "Gold 150 ccm schaltet Spiegel frei")
	check(not s.submit_cup("150", "bronze", "D", 10) and s.pokale["150"]["pokal"] == "gold", "schlechterer Pokal überschreibt nicht")


# --- Fortschritt und Geister ------------------------------------------------------------------------------

func _test_save() -> void:
	print("Fortschritt")
	_clean_saves()
	var s := SKSave.load_progress()
	check(s.rekorde.is_empty() and not s.kaputt, "ohne Datei: leerer Fortschritt")
	var r := s.submit_time("wiesen", 101.5, 33.2, "kim", "flitzer")
	check(r["zeit"] and r["runde"], "erste Zeit ist Bestzeit")
	r = s.submit_time("wiesen", 105.0, 32.9, "kim", "flitzer")
	check(not r["zeit"] and r["runde"], "langsamer, aber bessere Runde")
	s.submit_cup("100", "gold", "2 Sterne", 38)
	s.auswahl["fahrer"] = "fuchs"
	check(s.save(), "gespeichert")
	var s2 := SKSave.load_progress()
	check(absf(float(s2.record("wiesen")["zeit"]) - 101.5) < 1e-6 and absf(float(s2.record("wiesen")["runde"]) - 32.9) < 1e-6, "Rekorde gelesen")
	check(s2.pokale["100"]["pokal"] == "gold" and s2.auswahl["fahrer"] == "fuchs", "Pokal und Auswahl gelesen")
	# neuere Version: Unbekanntes bleibt erhalten
	var d := s2.to_dict()
	d["version"] = 7
	d["zukunft"] = {"x": 1}
	d["rekorde"]["mondstrecke"] = {"zeit": 88.0, "runde": 29.0, "fahrer": "neuling", "kart": "neu", "extra": true}
	var f := FileAccess.open(SKSave.progress_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	var s3 := SKSave.load_progress()
	s3.save()
	var s4 := SKSave.load_progress()
	check(s4.file_version == 7 and s4.extra.has("zukunft") and s4.rekorde.has("mondstrecke") and bool(s4.rekorde["mondstrecke"].get("extra", false)),
		"neuere Version: Unbekanntes bleibt erhalten")
	# kaputte Datei
	f = FileAccess.open(SKSave.progress_path(), FileAccess.WRITE)
	f.store_string("{kaputt")
	f.close()
	var s5 := SKSave.load_progress()
	check(s5.kaputt and s5.rekorde.is_empty() and FileAccess.file_exists(SKSave.progress_path() + ".kaputt"), "kaputte Datei: leer weiter, Kopie .kaputt")
	# falsche Werte werden übergangen
	f = FileAccess.open(SKSave.progress_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "rekorde": {"wiesen": {"zeit": -5}, "stadt": "x"}, "pokale": {"50": {"pokal": "platin"}}}))
	f.close()
	var s6 := SKSave.load_progress()
	check(s6.rekorde.is_empty() and s6.pokale.is_empty(), "unsinnige Werte übergangen")
	_clean_saves()


func _test_ghost() -> void:
	print("Geister")
	var race := _race("wiesen", 1, "tt")
	_go(race)
	var k := race.player
	for i in 90 * 20:
		_follow(race, k)
		race.step(DT)
		race.take_events()
	var g := race.ghost_rec
	g.total = race.time
	g.char_id = "fee"
	check(g.data.size() > 6 * 400, "Geist aufgenommen (%d Proben)" % (g.data.size() / 6))
	var smp := g.sample(10.0)
	check(not smp.is_empty() and (smp[0] as Vector3).distance_to(k.pos) > 10.0, "Geist liefert Lage zur Zeit")
	check(SKSave.save_ghost("wiesen", g), "Geist gespeichert")
	var g2 := SKSave.load_ghost("wiesen")
	check(g2 != null and g2.data.size() == g.data.size() and g2.char_id == "fee" and absf(g2.total - g.total) < 1e-4, "Geist gelesen")
	var a: Array = g.sample(12.3)
	var b: Array = g2.sample(12.3)
	check((a[0] as Vector3).distance_to(b[0]) < 0.01, "Geist gleich wiedergegeben")
	var f := FileAccess.open(SKSave.ghost_path("wiesen"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "daten": "AAAA"}))
	f.close()
	check(SKSave.load_ghost("wiesen") == null and FileAccess.file_exists(SKSave.ghost_path("wiesen") + ".kaputt"), "kaputter Geist: übergangen, Kopie .kaputt")
	check(SKSave.load_ghost("stadt") == null, "ohne Geist: null")
	race.free()
	_clean_saves()


# --- Spielszene ---------------------------------------------------------------------------------------------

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


func _wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await process_frame


func _test_scene() -> void:
	print("Spielszene")
	_clean_saves()
	change_scene_to_file("res://games/stonecart/stonecart.tscn")
	var t0 := Time.get_ticks_msec()
	await process_frame
	var sc = current_scene
	while sc.state != sc.State.TITLE and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(sc.state == sc.State.TITLE and sc.title_menu.active, "Titelbild mit Spielmodus (%d ms)" % (Time.get_ticks_msec() - t0))
	var texts: Array = []
	for i in sc.title_menu.entries.size():
		texts.append(sc.title_menu.entry_text(i))
	check(texts == ["Grand Prix", "Einzelrennen", "Zeitfahren", "Rekorde", "Steuerung", "Zurück zum Hauptmenü"], "Einträge des Spielmodus")
	# Einzelrennen über Tasten
	await _press(JOY_BUTTON_DPAD_DOWN)
	check(sc.title_menu.index == 1, "Steuerkreuz runter: Einzelrennen")
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.CLASS and sc.class_menu.active, "A: Klassenwahl")
	check(sc.class_menu.is_disabled(3), "Spiegel ohne Gold gesperrt")
	sc.class_menu.index = 3
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.CLASS, "gesperrte Klasse lässt sich nicht wählen")
	sc.class_menu.index = 2
	sc.class_menu._update()
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.SELECT and sc.select.mode == "fahrer" and sc.class_id == "150", "150 ccm: Fahrerwahl")
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_DPAD_DOWN)
	check(sc.select.char_id == "fee", "Steuerkreuz: Kristallfee gewählt (%s)" % sc.select.char_id)
	await _press(JOY_BUTTON_A)
	await _wait(0.8)
	check(sc.char_id == "fee" and sc.select.mode == "kart", "A: Kartwahl")
	await _press(JOY_BUTTON_DPAD_UP)
	await _press(JOY_BUTTON_A)
	await _wait(0.8)
	check(sc.kart_id == "flitzer" and sc.state == sc.State.TRACK, "Kieselflitzer gewählt, Streckenwahl")
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_A)
	t0 = Time.get_ticks_msec()
	while sc.race == null and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(sc.race != null and sc.state == sc.State.RACE and sc.track_id == "schlucht", "Rennen auf der Rotfels-Schlucht gestartet")
	check(sc.race.karts.size() == 8 and sc.race.player.char_id == "fee" and sc.race.player.kart_id == "flitzer", "8 Karts, Spieler als Kristallfee im Kieselflitzer")
	check(sc.race.order[7] == sc.race.player, "Spieler startet hinten")
	var interp_ok: bool = not sc.cam.is_physics_interpolated() and not sc.race_view.is_physics_interpolated()
	for v in sc.race_view.views:
		if v.is_physics_interpolated():
			interp_ok = false
	check(interp_ok, "Kamera und Karts ohne Physik-Interpolation (eigene Glättung)")
	t0 = Time.get_ticks_msec()
	while sc.race.phase != SKRace.Phase.RACE and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	check(sc.race.phase == SKRace.Phase.RACE, "Einflug und Countdown vorbei")
	_joy(JOY_BUTTON_A, true)
	await _wait(2.0)
	check(sc.race.player.speed > 8.0, "A: Gas (%.1f m/s)" % sc.race.player.speed)
	_joy(JOY_BUTTON_A, false)
	await _press(JOY_BUTTON_START)
	check(sc.state == sc.State.PAUSE and sc.pause_menu.active, "Start: Pause")
	var tp: float = sc.race.time
	await _wait(0.3)
	check(sc.race.time == tp, "Pause hält das Rennen an")
	await _press(JOY_BUTTON_START)
	check(sc.state == sc.State.RACE, "Start: weiter")
	# Ziel erzwingen
	var p: SKKart = sc.race.player
	p.lap = 2
	p.progress = sc.race.track.length() * 3.0 - 3.0
	t0 = Time.get_ticks_msec()
	while sc.state == sc.State.RACE and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	check(sc.state == sc.State.AFTER and sc.results.visible and sc.after_menu.active, "Ziel: Ergebnisliste und Auswahl")
	sc.after_menu.index = 3
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.TITLE, "Zum Spielmenü")
	# Zeitfahren mit Rekord und Geist
	sc.mode = "tt"
	sc.track_id = "wiesen"
	sc.start_race()
	while sc.race == null:
		await process_frame
	check(sc.race.karts.size() == 1 and sc.race.player.item == "pilz3", "Zeitfahren: allein mit drei Turbopilzen")
	sc._test_mode = true
	p = sc.race.player
	while sc.race.phase != SKRace.Phase.RACE:
		await process_frame
	sc.player_input = false
	p.lap_times = [31.0, 30.5]
	p.lap = 2
	p.progress = sc.race.track.length() * 3.0 - 2.0
	p.in_gas = true
	t0 = Time.get_ticks_msec()
	while sc.state == sc.State.RACE and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	check(sc.state == sc.State.AFTER and not sc.save.record("wiesen").is_empty(), "Zeitfahren: Bestzeit eingetragen")
	check(FileAccess.file_exists(SKSave.ghost_path("wiesen")), "Zeitfahren: Geist gespeichert")
	sc.player_input = true
	sc._show_title()
	# Rekorde und Steuerung
	sc._on_title(3)
	check(sc.state == sc.State.RECORDS and sc.records.visible, "Rekorde")
	await _press(JOY_BUTTON_B)
	check(sc.state == sc.State.TITLE, "B: zurück")
	sc._on_title(4)
	check(sc.state == sc.State.HELP and sc.help.visible, "Steuerung")
	await _press(JOY_BUTTON_B)
	check(sc.state == sc.State.TITLE, "B: zurück")
	check(FileAccess.file_exists(SKSave.progress_path()), "Fortschritt gespeichert")
	sc.title_menu.index = 5
	await _press(JOY_BUTTON_A)
	for i in 8:
		await process_frame
	check(current_scene != null and current_scene.scene_file_path == "res://main.tscn", "zurück ins Hauptmenü")
	check(root.get_viewport().msaa_3d == Viewport.MSAA_DISABLED, "Kantenglättung zurückgesetzt")
	_clean_saves()


# --- Klänge und Rechenzeit -----------------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var src := ""
	for f in DirAccess.get_files_at("res://games/stonecart"):
		if f.ends_with(".gd"):
			src += FileAccess.get_file_as_string("res://games/stonecart/" + f)
	var rx := RegEx.new()
	rx.compile("\"(sk_[a-z_0-9]+|music_stonecart_[a-z]+)\"")
	var names := {}
	for m in rx.search_all(src):
		names[m.get_string(1)] = true
	var missing := []
	for n: String in names:
		if InputMap.has_action(n):
			continue
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(names.size() >= 40 and missing.is_empty(), "alle Klänge vorhanden (%d, fehlen: %s)" % [names.size(), str(missing)])
	for tid: String in SKDefs.TRACK_ORDER:
		var mu := str(SKTracks.get_def(tid)["music"])
		check(ResourceLoader.exists("res://audio/%s.wav" % mu), "Musik %s" % mu)


func _test_speed() -> void:
	print("Rechenzeit")
	var worst := 0.0
	for v in tick_us:
		worst = maxf(worst, v)
	check(not tick_us.is_empty() and worst < 1500.0, "Rennen mit 8 Karts: Takt Ø höchstens %.0f µs (90 Takte = %.1f %% eines Bildes)" % [worst, worst * 90.0 / 10000.0])
	var t0 := Time.get_ticks_msec()
	var tr := SKTrack.new()
	tr.build("stadt")
	var v := SKTrackView.new()
	root.add_child(v)
	v.build(tr)
	var ms := Time.get_ticks_msec() - t0
	check(ms < 6000, "Strecke mit Umgebung in %d ms gebaut" % ms)
	v.free()
