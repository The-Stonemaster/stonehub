extends SceneTree
## Tests für Goldgestein (ohne Bildschirm, ein Physikschritt je Bild):
##   godot --headless --fixed-fps 90 --path game --script ../tests/test_goldgestein.gd
##   (dahinter wahlweise „-- bagger anlage …“: nur diese Teile, siehe PARTS)
## Daten, Karte (Bühne, Bunker, Felder, Stellplätze), Bibliothek (Quellstand), Gelände (Graben, Ablegen, Rutschen, Mengen-
## und Goldbilanz, Speichern), Bagger in drei Größen (Arbeits-Bot: graben, schwenken, in den Muldenkipper laden – Maschine bleibt
## stehen), Fels und fremde Schürffelder, Muldenkipper (Anfahren, Bremsen, Ladung, Kippen in den Aufgabebunker),
## Anschlagkante vor den Trichtern (alle Maschinen, Vollgas), Radlader (füllt am Haufen), Raupe (schiebt, rutscht am Haufen), Waschanlage (Ausbeute, Rinne voll, Halde,
## Automatik, Vorratsbunker, Reinigung), Goldkurs und Handel, Spielstände (versionsübergreifend, kaputte Dateien),
## echte Spielszene mit Tastendrücken, Klänge, Rechenzeit.

const DT := 1.0 / 90.0

var failures := 0
var checks := 0


const PARTS := ["daten", "karte", "gelaende", "bagger", "fels", "kipper", "lader", "kante", "anlage", "handel", "stand", "szene", "klang", "zeit"]


func _initialize() -> void:
	await process_frame
	seed(20261207)
	var only := OS.get_cmdline_user_args()
	GGSave.dir = "user://goldgestein_test" + "_".join(only)
	_clean_saves()
	for part: String in PARTS:
		if not only.is_empty() and not only.has(part):
			continue
		match part:
			"daten":
				_test_data()
			"karte":
				_test_map()
			"gelaende":
				_test_terrain()
			"bagger":
				await _test_excavators()
			"fels":
				await _test_rock_and_claims()
			"kipper":
				await _test_trucks()
			"lader":
				await _test_loader_dozer()
			"kante":
				await _test_stop_edge()
			"anlage":
				await _test_plant()
			"handel":
				_test_economy()
			"stand":
				_test_save()
			"szene":
				await _test_scene()
			"klang":
				_test_sounds()
			"zeit":
				await _test_speed()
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
	for s in range(1, GGSave.SLOTS + 1):
		var d := ProjectSettings.globalize_path(GGSave.slot_dir(s))
		if DirAccess.dir_exists_absolute(d):
			for f in DirAccess.get_files_at(d):
				DirAccess.remove_absolute(d + "/" + f)


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


## Welt ohne Grafik (eigene Instanz je Test)
func _world() -> GGWorld:
	var w := GGWorld.new()
	root.add_child(w)
	w.build(false)
	return w


func _free(w: GGWorld) -> void:
	for v in w.vehicles.duplicate():
		w.remove_vehicle(v)
	w.queue_free()


static func _tilt(v: GGVehicle) -> float:
	return rad_to_deg(acos(clampf(v.global_transform.basis.y.dot(Vector3.UP), -1.0, 1.0)))


# --- Daten ----------------------------------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	check(GGDefs.VEHICLE_ORDER.size() == 12 and GGDefs.VEHICLES.size() == 12, "12 Fahrzeuge")
	var per_type := {}
	var keys_ok := true
	for id: String in GGDefs.VEHICLE_ORDER:
		var d := GGDefs.vehicle(id)
		per_type[str(d["type"])] = int(per_type.get(str(d["type"]), 0)) + 1
		for k: String in ["name", "price", "info", "type"]:
			if not d.has(k):
				keys_ok = false
		if float(d["price"]) <= 0.0:
			keys_ok = false
	check(keys_ok, "jedes Fahrzeug mit Name, Preis (> 0) und Beschreibung")
	check(per_type == {"bagger": 3, "kipper": 3, "lader": 3, "raupe": 3}, "vier Arten mit je drei Größen")
	var start_ok := true
	for id in GGDefs.START_VEHICLES:
		if GGDefs.vehicle(str(id)).is_empty():
			start_ok = false
	check(start_ok and GGDefs.START_VEHICLES.size() == 2, "Startfahrzeuge vorhanden")
	check(GGDefs.CLAIMS.size() == 5 and float(GGDefs.claim(1)["price"]) == 0.0, "5 Schürffelder, Feld 1 geschenkt")
	var richer := true
	for i in range(1, GGDefs.CLAIMS.size()):
		var a: Dictionary = GGDefs.CLAIMS[i - 1]
		var b: Dictionary = GGDefs.CLAIMS[i]
		if not (float(b["grade"]) > float(a["grade"]) and float(b["price"]) > float(a["price"]) and float(b["k"]) > float(a["k"])):
			richer = false
	check(richer, "spätere Felder reicher, teurer und härter")
	var up_ok := true
	for u: Dictionary in GGDefs.UPGRADES:
		if str(u["req"]) != "" and GGDefs.upgrade(str(u["req"])).is_empty():
			up_ok = false
	check(up_ok and GGDefs.UPGRADES.size() == 9, "9 Ausbauten, Voraussetzungen existieren")
	var pl_ok := true
	for i in range(1, GGDefs.PLANTS.size()):
		if float(GGDefs.PLANTS[i]["rate"]) <= float(GGDefs.PLANTS[i - 1]["rate"]):
			pl_ok = false
	check(pl_ok and GGDefs.PLANTS.size() == 4, "4 Anlagenstufen mit steigendem Durchsatz")
	check(GGDefs.money(1234567.0) == "1.234.567 €" and GGDefs.grams(1234.56) == "1.234,5 g" and GGDefs.grams(12500.0) == "12,50 kg",
		"Zahlenformat (%s, %s, %s)" % [GGDefs.money(1234567.0), GGDefs.grams(1234.56), GGDefs.grams(12500.0)])


# --- Karte ----------------------------------------------------------------------------------------------------

func _test_map() -> void:
	print("Karte")
	var t0 := Time.get_ticks_msec()
	var map := GGMap.new()
	var t := map.generate()
	var ms := Time.get_ticks_msec() - t0
	check(ms < 3000, "Karte in %d ms erzeugt" % ms)
	var pf := GGMap.PLATFORM
	var flat := true
	for x in range(int(pf.position.x) + 1, int(pf.end.x)):
		for z in range(int(pf.position.y) + 1, int(pf.end.y)):
			if absf(t.height_at(x, z) - GGMap.PLATFORM_Y) > 0.05:
				flat = false
	check(flat, "Kipp-Bühne eben auf %.1f m" % GGMap.PLATFORM_Y)
	var foot := t.height_at(GGMap.RAMP_FOOT.x, GGMap.RAMP_FOOT.y)
	var mid := t.height_at((GGMap.RAMP_FOOT.x + GGMap.RAMP_TOP.x) * 0.5, GGMap.RAMP_FOOT.y)
	check(absf(foot) < 0.1 and absf(mid - GGMap.PLATFORM_Y * 0.5) < 0.15, "Rampe steigt gleichmäßig (Fuß %.2f, Mitte %.2f)" % [foot, mid])
	var hp := GGMap.HOPPER_POS
	check(absf(t.height_at(hp.x, hp.z)) < 0.1, "Aufgabebunker steht auf dem Platz")
	var claims_ok := true
	for c: Dictionary in GGDefs.CLAIMS:
		var cen: Vector2 = c["c"]
		var k := t.index_at(cen.x, cen.y)
		if t.claim[k] != int(c["id"]) or t.grade[k] <= 0.0:
			claims_ok = false
	check(claims_ok, "Schürffelder liegen im Gelände (Nummer und Gehalt in der Mitte)")
	var park_ok := true
	for p: Vector3 in GGMap.PARKING:
		if absf(t.height_at(p.x, p.z)) > 0.15:
			park_ok = false
	check(park_ok and GGMap.PARKING.size() >= 10, "%d ebene Stellplätze" % GGMap.PARKING.size())
	var c1: Vector2 = GGDefs.claim(1)["c"]
	var c2: Vector2 = GGDefs.claim(2)["c"]
	check(t.soil.carve(c1.x, c1.y, 0.5, t.height_at(c1.x, c1.y) - 0.3).x > 0.0 and t.soil.carve(c2.x, c2.y, 0.5, t.height_at(c2.x, c2.y) - 0.3).x == 0.0,
		"zu Beginn gehört nur Feld 1 dir")


# --- Gelände ------------------------------------------------------------------------------------------------

func _test_terrain() -> void:
	print("Bibliothek und Gelände")
	var src := ProjectSettings.globalize_path("res://").path_join("../native/goldgestein/build.sh")
	var out: Array = []
	OS.execute("sh", [src, "summe"], out)
	var built := FileAccess.get_file_as_string("res://bin/libgoldgestein.quelle.txt").strip_edges()
	check(built != "" and str(out[0]).strip_edges() == built, "Bibliothek passt zu den Quellen in native/goldgestein")
	var map := GGMap.new()
	var t := map.generate()
	var c1: Vector2 = GGDefs.claim(1)["c"]
	var r := Rect2(c1.x - 14, c1.y - 14, 28, 28)
	var gold0 := t.native_gold(r)
	var tot0 := t.soil.total()
	# Grube bis in den Kies abtragen, daneben ablegen
	var got := t.soil.carve(c1.x, c1.y, 2.5, t.height_at(c1.x, c1.y) - 1.2)
	check(got.x > 10.0 and got.y > 0.0, "Abtragen: %.2f m³ mit %.1f g" % [got.x, got.y])
	t.deposit_at(c1.x + 8, c1.y, got.x, got.y, GGDefs.Kind.KIES)
	t.settle(900)
	var tot := t.soil.total()
	check(absf(tot[0] - tot0[0]) < 0.05 and absf(tot[1] - tot0[1]) < 0.5, "Bilanz über alles: %.3f m³ und %.3f g Abweichung" % [tot[0] - tot0[0], tot[1] - tot0[1]])
	var loose := t.loose_sum(r)
	check(absf(t.native_gold(r) + loose.y - gold0) < gold0 * 0.001, "Goldbilanz: gewachsen + lose = vorher (%.1f g)" % gold0)
	check(t.surface_kind_at(c1.x + 8, c1.y) == GGTerrain.VK.KIES_LOSE, "abgelegter Goldkies liegt lose")
	var steep := 0.0
	for i in 32:
		for j in 32:
			var x := c1.x + 4 + i * 0.25
			var z := c1.y - 4 + j * 0.25
			if t.soil.loose_at(x, z) > 0.05 and t.soil.loose_at(x + 0.25, z) > 0.05:
				steep = maxf(steep, absf(t.height_at(x + 0.25, z) - t.height_at(x, z)) / 0.25)
	check(steep < 0.95, "Böschung nach dem Rutschen (größte Neigung %.2f)" % steep)
	# Speichern und Laden des Geländes
	var bytes := t.to_bytes()
	var t2 := GGMap.new().generate()
	check(t2.from_bytes(bytes), "Gelände geladen (%d kB)" % (bytes.size() / 1024))
	var worst := 0.0
	for i in 400:
		var p := Vector2(randf_range(-20, 20), randf_range(0, 40))
		worst = maxf(worst, absf(t.height_at(p.x, p.y) - t2.height_at(p.x, p.y)))
	var l2 := t2.loose_sum(r)
	check(worst < 0.003 and absf(l2.x - loose.x) < 0.05 and absf(l2.y - loose.y) < 0.5, "geladenes Gelände gleich (Höhe auf %.1f mm, Gold %.2f / %.2f g)" % [worst * 1000.0, l2.y, loose.y])
	check(not t2.from_bytes(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9])), "kaputte Geländedaten werden abgelehnt")
	var broken := bytes.slice(0, bytes.size() / 2)
	check(not t2.from_bytes(broken) and t2.loose_sum(r).x == 0.0, "abgeschnittene Geländedaten: unberührtes Gelände")
	t2.reset()
	check(absf(t2.height_at(c1.x, c1.y) - t2.nat0[t2.index_at(c1.x, c1.y)]) < 0.02 and t2.loose_sum(r).x == 0.0, "Zurücksetzen: unberührtes Gelände")


# --- Bagger ----------------------------------------------------------------------------------------------------

## Höhe des Auslegerlagers über dem Bagger
static func _pivot_y(ex: GGExcavator) -> float:
	return ex.global_position.y + (GGExcavator.SWING_Y + GGExcavator.FOOT.y) * ex.sc


## Bewegt die Zahnspitze (f vor dem Auslegerlager, u Höhe über NN, Löffelwinkel a3 absolut) für höchstens sec Sekunden.
func _go(ex: GGExcavator, f: float, u: float, a3: float, sw: float, sec: float) -> bool:
	var tq := ex.ik_limited(f, u - _pivot_y(ex), a3)
	if tq.is_empty():
		return false
	await _steer(ex, tq, sw, sec)
	return true


func _steer(ex: GGExcavator, tq: PackedFloat64Array, sw: float, sec: float) -> void:
	for t in int(sec * 90.0):
		var err := ex.steer_to(tq, sw)
		await physics_frame
		if err < 0.06:
			break
	ex.in_lx = 0.0
	ex.in_ly = 0.0
	ex.in_rx = 0.0
	ex.in_ry = 0.0


## Einmal graben: ansetzen, zur Maschine ziehen, ankippen, heben. d = Tiefe unter gy
func _dig(ex: GGExcavator, gy: float, d: float, sw := 0.0) -> void:
	var a := ex.sc
	await _go(ex, 6.6 * a, gy + 0.6 * a, -1.5, sw, 4.0)
	await _go(ex, 6.2 * a, gy - d, -1.8, sw, 2.5)
	for k in 4:
		await _go(ex, (5.6 - k * 0.8) * a, gy - d, -2.0 - k * 0.3, sw, 1.6)
	await _go(ex, 3.6 * a, gy + 1.5 * a, -3.4, sw, 3.0)


## Arbeits-Bot: n Spiele graben → schwenken → in die Mulde kippen. Rückgabe: Kennzahlen.
func _dig_cycles(w: GGWorld, vid: String, tid: String, n: int) -> Dictionary:
	var ex: GGExcavator = w.spawn(vid, Vector3(1, 0, 24), 0.0)
	ex.controlled = true
	var a := ex.sc
	await _ticks(60)
	var gy := w.terrain.height_at(1, 18)
	var bed: Dictionary = GGDefs.vehicle(tid)["bed"]
	var reach := maxf(5.8 * a, 2.2 * a + float(GGDefs.vehicle(tid)["track"]) * 0.5 + 1.0)
	var tr: GGTruck = w.spawn(tid, Vector3(1 + reach + 0.9 * a, 0, 24 - float(bed["pos"].z)), 0.0)
	await _ticks(60)
	var start := ex.global_position
	var max_tilt := 0.0
	var fill_sum := 0.0
	var top := tr.global_position.y + float(bed["pos"].y) + float(bed["size"].y)
	for c in n:
		await _dig(ex, gy, (0.45 + 0.35 * c) * a)
		max_tilt = maxf(max_tilt, _tilt(ex))
		fill_sum += ex.bucket_vol / ex.cap
		# Auskipphaltung über der Mulde suchen, mit eingezogenem Löffel hinschwenken, dann nur noch den Löffel öffnen
		var over := ex.ik_limited(reach + 0.4 * a, top + 1.0 * a - _pivot_y(ex), -1.5)
		var carry := over.duplicate()
		carry[0] = minf(carry[0] + 0.12, GGExcavator.LIM[0][1])
		carry[2] = GGExcavator.LIM[2][0]
		await _steer(ex, carry, 0.0, 4.0)
		await _steer(ex, carry, -PI * 0.5, 4.0)
		over[2] = minf(over[2] + 0.5, GGExcavator.LIM[2][1])
		await _steer(ex, over, -PI * 0.5, 3.0)
		await _ticks(60)
		max_tilt = maxf(max_tilt, _tilt(ex))
		await _steer(ex, carry, -PI * 0.5, 2.0)
		await _steer(ex, carry, 0.0, 4.0)
	await _ticks(90)
	var out := {"fill": fill_sum / n, "tilt": max_tilt, "moved": Vector2(ex.global_position.x - start.x, ex.global_position.z - start.z).length(),
		"truck": tr.load_vol, "lifted": fill_sum * ex.cap, "gold": tr.load_gold}
	w.remove_vehicle(tr)
	w.remove_vehicle(ex)
	await _ticks(3)
	return out


func _test_excavators() -> void:
	print("Bagger")
	for spec: Array in [["b5", "d3", 2], ["b22", "k25", 3], ["b60", "m60", 2]]:
		var w := _world()
		await physics_frame
		var r: Dictionary = await _dig_cycles(w, spec[0], spec[1], spec[2])
		check(float(r["fill"]) > 0.7, "%s: Löffel im Mittel zu %d %% gefüllt" % [spec[0], int(float(r["fill"]) * 100)])
		check(float(r["tilt"]) < 12.0 and float(r["moved"]) < 0.3, "%s: Maschine bleibt stehen (Neigung höchstens %.1f°, verschoben %.2f m)" % [spec[0], r["tilt"], r["moved"]])
		check(float(r["truck"]) > float(r["lifted"]) * 0.7, "%s: Mulde beladen (%.2f m³ von %.2f m³ gehoben)" % [spec[0], r["truck"], r["lifted"]])
		if spec[0] != "b5":
			check(float(r["gold"]) > 0.0, "%s: Gold in der Ladung (%.1f g)" % [spec[0], r["gold"]])
		_free(w)
		await _ticks(2)


func _test_rock_and_claims() -> void:
	print("Fels und Schürffelder")
	var w := _world()
	var t := w.terrain
	await physics_frame
	# Fremdes Feld: Graben gesperrt (Feld 2 gehört noch niemandem)
	var c2: Vector2 = GGDefs.claim(2)["c"]
	var ex: GGExcavator = w.spawn("b22", Vector3(c2.x, 0, c2.y + 5.0), 0.0)
	ex.controlled = true
	await _ticks(60)
	var gy := t.height_at(c2.x, c2.y)
	var blocked := [0]
	var on_blocked := func() -> void: blocked[0] = maxi(blocked[0], ex.blocked_claim)
	physics_frame.connect(on_blocked)
	await _dig(ex, gy, 0.6)
	physics_frame.disconnect(on_blocked)
	check(ex.dug_total < 0.05 and blocked[0] == 2, "fremdes Schürffeld: kein Abtrag, Hinweis auf Feld 2 (%.3f m³)" % ex.dug_total)
	check(_tilt(ex) < 12.0, "Bagger bleibt dabei ruhig (%.1f°)" % _tilt(ex))
	w.remove_vehicle(ex)
	# Fels: im eigenen Feld; er liegt hier nur 0,6 m tief – tiefer geht es nicht
	for dx in range(-24, 25):
		for dz in range(-40, 20):
			var kk := t.index_at(c2.x + dx * 0.5, c2.y + dz * 0.5)
			t.base[kk] = t.nat0[kk] - 0.6
			t.pay[kk] = clampf(t.pay[kk], t.base[kk], t.nat0[kk])
	t.finish_generation()
	t.own([1, 2])
	ex = w.spawn("b22", Vector3(c2.x, 0, c2.y + 5.0), 0.0)
	ex.controlled = true
	await _ticks(60)
	var seen := [false]
	var on_rock := func() -> void: seen[0] = seen[0] or ex.rock_hit
	physics_frame.connect(on_rock)
	for i in 3:
		await _dig(ex, gy, 1.6)
		ex.set_bucket(0.0, 0.0, 0)
	physics_frame.disconnect(on_rock)
	var deepest := 1e9
	for dx in range(-24, 25):
		for dz in range(-40, 20):
			var x := c2.x + dx * 0.25
			var z := c2.y + dz * 0.25
			deepest = minf(deepest, t.height_at(x, z) - t.soil.base_height(x, z))
	check(ex.dug_total > 1.0, "eigenes Feld: Abtrag %.2f m³" % ex.dug_total)
	check(seen[0] and deepest >= -0.01 and deepest < 0.15, "bis auf den Fels gegraben, nie darunter (kleinster Abstand %.3f m)" % deepest)
	check(_tilt(ex) < 15.0, "Bagger kippt am Fels nicht (%.1f°)" % _tilt(ex))
	_free(w)
	await _ticks(2)


# --- Muldenkipper --------------------------------------------------------------------------------------------------

func _test_trucks() -> void:
	print("Muldenkipper")
	var w := _world()
	await physics_frame
	for id: String in ["d3", "k25", "m60"]:
		var tr: GGTruck = w.spawn(id, Vector3(-20, 0, 30), PI * 0.5)
		tr.controlled = true
		await _ticks(60)
		var p0 := tr.global_position
		var drift := 0.0
		await _ticks(90)
		drift = tr.global_position.distance_to(p0)
		tr.in_gas = 1.0
		await _ticks(450)
		var v_empty := tr.speed_long
		tr.in_gas = 0.0
		tr.in_brake = 1.0
		var t := 0
		while tr.speed_long > 0.2 and t < 900:
			await physics_frame
			t += 1
		tr.in_brake = 0.0
		check(drift < 0.03 and v_empty > 3.0 and t < 300, "%s: steht still (%.3f m), %.1f km/h nach 5 s, steht nach %.1f s" % [id, drift, v_empty * 3.6, t / 90.0])
		w.remove_vehicle(tr)
		await _ticks(3)
		var tr2: GGTruck = w.spawn(id, Vector3(-20, 0, 30), PI * 0.5)
		tr2.controlled = true
		await _ticks(30)
		tr2.set_load(float(tr2.def["cap"]) * 0.9, 1.0, GGDefs.Kind.KIES)
		await _ticks(30)
		tr2.in_gas = 1.0
		await _ticks(450)
		check(tr2.speed_long < v_empty and tr2.payload_kg > float(tr2.def["cap"]) * 0.8 * GGDefs.RHO, "%s: beladen langsamer (%.1f km/h, %d kg)" % [id, tr2.speed_long * 3.6, int(tr2.payload_kg)])
		w.remove_vehicle(tr2)
		await _ticks(3)
	_free(w)
	await _ticks(2)


# --- Radlader, Raupe --------------------------------------------------------------------------------------------

func _pile(w: GGWorld, c: Vector3, vol: float) -> void:
	for i in 40:
		var a := TAU * i / 40.0
		for rr: float in [0.0, 1.0, 2.0]:
			w.terrain.deposit_at(c.x + cos(a) * rr, c.z + sin(a) * rr, vol / 120.0, vol / 120.0 * 2.0, GGDefs.Kind.KIES)
	w.terrain.settle(600)


func _test_loader_dozer() -> void:
	print("Radlader und Raupe")
	var w := _world()
	await physics_frame
	var c := Vector3(-20, 0, 12)
	_pile(w, c, 40.0)
	var l: GGLoader = w.spawn("l4", Vector3(c.x, 0, c.z + 14), 0.0)
	l.controlled = true
	await _ticks(60)
	for i in 120:
		l.in_ry = 1.0
		await physics_frame
	l.in_ry = 0.0
	var slip := false
	for i in 900:
		l.in_gas = 0.8
		await physics_frame
		if l.slip > 0.6:
			slip = true
		if l.bucket_vol >= l.cap:
			break
	l.in_gas = 0.0
	for i in 150:
		l.in_rx = -1.0
		l.in_ry = -1.0 if i > 40 else 0.0
		l.in_brake = 0.5
		await physics_frame
	l.in_rx = 0.0
	l.in_ry = 0.0
	l.in_brake = 0.0
	check(l.bucket_vol > l.cap * 0.8, "Radlader füllt die Schaufel am Haufen (%.2f von %.2f m³)" % [l.bucket_vol, l.cap])
	check(_tilt(l) < 10.0, "Radlader bleibt auf den Rädern (%.1f°)" % _tilt(l))
	w.remove_vehicle(l)
	await _ticks(3)
	var z: GGDozer = w.spawn("r18", Vector3(c.x, 0, c.z + 14), 0.0)
	z.controlled = true
	await _ticks(60)
	for i in 60:
		z.in_ry = 1.0
		await physics_frame
	z.in_ry = 0.0
	var z0 := z.global_position.z
	var max_push := 0.0
	for i in 1080:
		z.in_gas = 1.0
		await physics_frame
		max_push = maxf(max_push, z.push_force)
	z.in_gas = 0.0
	check(z.moved_total > 5.0, "Raupe schiebt Material (%.1f m³ bewegt)" % z.moved_total)
	check(z.global_position.z > c.z - 2.0 and max_push > 60000.0, "Raupe bleibt am großen Haufen hängen (Schub bis %d kN)" % int(max_push / 1000.0))
	check(_tilt(z) < 15.0, "Raupe kippt nicht (%.1f°)" % _tilt(z))
	_free(w)
	await _ticks(2)


# --- Anschlagkante vor den Trichtern -----------------------------------------------------------------------------

## Vollgas über die Rampe bzw. die Bühne auf den Trichter zu, vorwärts, rückwärts und schräg: Der Schwerpunkt bleibt
## auf der Bühne und die Maschine auf den Rädern.
func _test_stop_edge() -> void:
	print("Anschlagkante")
	for id: String in GGDefs.VEHICLE_ORDER:
		var w := _world()
		await physics_frame
		var far := -INF
		var tilt := 0.0
		for run: Array in [[-90.0, -6.0, 18.0], [90.0, 2.6, 21.5], [-70.0, 2.6, 21.5]]:
			var v: GGVehicle = w.spawn(id, Vector3(float(run[2]), 0, float(run[1])), deg_to_rad(float(run[0])))
			v.controlled = true
			if v is GGTruck:
				(v as GGTruck).set_load(float(v.def["cap"]) * 0.9, 1.0, GGDefs.Kind.KIES)
			await _ticks(30)
			for i in 450:
				v.in_gas = 1.0 if float(run[0]) < 0.0 else 0.0
				v.in_brake = 1.0 - v.in_gas
				await physics_frame
				far = maxf(far, (v.global_transform * v.center_of_mass).x)
				tilt = maxf(tilt, _tilt(v))
			if v is GGTruck:
				(v as GGTruck).set_load(0.0, 0.0, 0)       # sonst bliebe die Ladung für die nächste Fahrt liegen
			w.remove_vehicle(v)
			await _ticks(3)
		check(far > 24.0 and far < GGMap.STOP_X - 0.3 and tilt < 25.0, "%s hält an der Kante (Schwerpunkt bis x = %.2f, Neigung bis %.1f°)" % [id, far, tilt])
		_free(w)
		await _ticks(2)
	# Von der Kante aus landet die Ladung im Trichter
	for id: String in ["d3", "k25", "m60"]:
		var w := _world()
		var plant := GGPlant.new()
		plant.setup(w.terrain)
		w.plant = plant
		plant.hopper.cap = 100.0
		await physics_frame
		var tr: GGTruck = w.spawn(id, Vector3(22.5, 0, -6.0), PI * (-0.5 if id == "d3" else 0.5))
		tr.controlled = true
		var vol := float(tr.def["cap"]) * 0.9
		tr.set_load(vol, 1.0, GGDefs.Kind.KIES)
		for i in 3000:
			tr.in_gas = 0.4 if id == "d3" and i < 500 else 0.0
			tr.in_brake = 0.4 if id != "d3" and i < 500 else 0.0
			tr.in_ry = -1.0 if i > 520 else 0.0
			await physics_frame
			if i > 600 and tr.load_vol < 0.005 and w.terrain.soil.loose_grains() == 0:
				break
		check(plant.hopper.caught > vol * 0.95, "%s kippt an der Kante in den Trichter (%.2f von %.2f m³)" % [id, plant.hopper.caught, vol])
		_free(w)
		await _ticks(2)


# --- Waschanlage -------------------------------------------------------------------------------------------------

func _test_plant() -> void:
	print("Waschanlage")
	var w := _world()
	var plant := GGPlant.new()
	plant.setup(w.terrain)
	w.plant = plant
	await physics_frame
	# Vorderkipper kippt auf der Bühne in den Aufgabebunker
	var tr: GGTruck = w.spawn("d3", Vector3(27.3, 0, -6.0), -PI * 0.5)
	tr.controlled = true
	await _ticks(60)
	tr.set_load(2.6, 31.2, GGDefs.Kind.KIES)
	var g_total := 31.2
	for i in 1000:
		tr.in_ry = -1.0
		await physics_frame
		if tr.load_vol < 0.005 and w.terrain.soil.loose_grains() == 0:
			break
	tr.in_ry = 0.0
	check(plant.hopper.vol > 2.5 and absf(plant.hopper.gold - g_total) < g_total * 0.02, "Dumper kippt in den Aufgabebunker (%.2f m³, %.2f g)" % [plant.hopper.vol, plant.hopper.gold])
	g_total = plant.hopper.gold                       # ein paar Körner fallen daneben
	w.remove_vehicle(tr)
	# Ohne Schalter läuft nichts
	await _ticks(90)
	check(not plant.running and plant.washed_total == 0.0, "Anlage aus: nichts gewaschen")
	plant.switch_on = true
	var t := 0
	while plant.hopper.vol > 0.0 and t < 90 * 600:
		await physics_frame
		t += 1
	var rate := plant.washed_total / (t / 90.0) * 3600.0
	check(absf(rate - plant.rate_m3h()) < plant.rate_m3h() * 0.05, "Durchsatz %.1f m³/h (Stufe 1: %d)" % [rate, int(plant.rate_m3h())])
	check(absf(plant.gold_recovered_total / plant.gold_in_total - plant.recovery()) < 0.005, "Ausbeute %.1f %%" % (plant.gold_recovered_total / plant.gold_in_total * 100.0))
	var tails := w.terrain.loose_sum(Rect2(40, -14, 20, 16))
	check(absf(plant.sluice_gold + tails.y + plant._tails_gold - g_total) < 0.1, "Goldbilanz: Rinne + Waschberge = aufgegeben (%.2f + %.2f g)" % [plant.sluice_gold, tails.y + plant._tails_gold])
	check(absf(tails.x + plant._tails_vol - plant.washed_total * (1.0 - GGPlant.FINES)) < 0.02, "Waschberge auf der Halde (%.2f m³)" % tails.x)
	# Reinigung: Gold in den Tresor
	var got := [0.0]
	plant.cleaned.connect(func(g: float) -> void: got[0] += g)
	var sg := plant.sluice_gold
	check(plant.start_clean(), "Rinne leeren gestartet")
	await _ticks(int(GGPlant.CLEAN_TIME * 90.0) + 10)
	check(absf(got[0] - sg) < 0.01 and plant.sluice_gold == 0.0, "Rinne geleert: %.2f g" % got[0])
	# Rinne voll: Gold geht in die Waschberge
	plant.sluice_gold = plant.sluice_cap() - 1.0
	plant.hopper.add(1.0, 200.0, GGDefs.Kind.KIES)
	await _ticks(90 * 200)
	check(plant.sluice_full and plant.sluice_gold <= plant.sluice_cap() + 1e-3, "Rinne voll: hält nicht mehr fest")
	plant.sluice_gold = 0.0
	plant.sluice_full = false
	# Halde zu hoch: Anlage steht
	var dp := plant.discharge_point()
	w.terrain.deposit_at(dp.x, dp.z, 60.0, 0.0, GGDefs.Kind.WASCH)
	w.terrain.settle(900)
	plant.hopper.add(2.0, 10.0, GGDefs.Kind.KIES)
	await _ticks(30)
	check(plant.blocked and not plant.running, "Halde bis zum Abwurf: Anlage steht (%s)" % plant.status_text())
	# Abtragen löst den Stau
	w.terrain.soil.carve(dp.x, dp.z, 9.0, -50.0)
	await _ticks(30)
	check(not plant.blocked and plant.running, "Halde abgetragen: Anlage läuft wieder")
	# Automatik
	plant.add_upgrade("fuellstand")
	plant.switch_on = false
	plant.hopper.take(100.0)
	await _ticks(10)
	check(not plant.running, "Füllstandsautomatik: leer → steht")
	plant.hopper.add(1.0, 5.0, GGDefs.Kind.KIES)
	await _ticks(10)
	check(plant.running, "Füllstandsautomatik: Material → läuft")
	plant.add_upgrade("rinnenauto")
	plant.sluice_gold = plant.sluice_cap() * 0.9
	var got2: float = got[0]
	await _ticks(int(GGPlant.AUTO_CLEAN_TIME * 90.0) + 30)
	check(got[0] > got2 and plant.sluice_gold < plant.sluice_cap() * 0.2, "Rinnen-Automatik leert selbst")
	plant.add_upgrade("vorrat")
	check(plant.bunker != null and plant.bunker.cap == GGPlant.BUNKER_CAP, "Vorratsbunker gebaut (%d m³)" % int(plant.bunker.cap))
	plant.hopper.take(100.0)
	plant.bunker.add(10.0, 50.0, GGDefs.Kind.KIES)
	await _ticks(90 * 30)
	check(plant.bunker.vol < 10.0 and plant.washed_total > 0.0, "Zuteilband füttert die Anlage (Vorrat %.2f m³)" % plant.bunker.vol)
	plant.add_upgrade("matten")
	check(absf(plant.recovery() - (float(GGDefs.plant(1)["recovery"]) + 0.05)) < 1e-6, "Rinnenmatten: Ausbeute +5 %")
	plant.set_level(3)
	check(plant.hopper.cap == float(GGDefs.plant(3)["hopper"]) and plant.rate_m3h() == float(GGDefs.plant(3)["rate"]), "Stufe 3: größerer Bunker, mehr Durchsatz")
	_free(w)
	await _ticks(2)


# --- Kurs und Handel ----------------------------------------------------------------------------------------------

func _test_economy() -> void:
	print("Goldkurs und Handel")
	var s := GGState.new()
	var lo := 1e9
	var hi := 0.0
	for i in 2000:
		s.step(GGState.PRICE_STEP)
		lo = minf(lo, s.price)
		hi = maxf(hi, s.price)
	check(lo >= GGDefs.GOLD_PRICE * 0.85 - 1e-6 and hi <= GGDefs.GOLD_PRICE * 1.15 + 1e-6 and hi - lo > GGDefs.GOLD_PRICE * 0.05,
		"Kurs schwankt in ±15 %% (%.2f … %.2f)" % [lo, hi])
	check(s.price_hist.size() == GGState.HISTORY, "Kursverlauf mit %d Werten" % GGState.HISTORY)
	var s2 := GGState.new()
	for i in 2000:
		s2.step(GGState.PRICE_STEP)
	check(s2.price == s.price, "Kurs ist reproduzierbar")
	s.gold_safe = 100.0
	var m0 := s.money
	var inc := s.sell_gold(40.0)
	check(absf(inc - 40.0 * s.price) < 1e-6 and absf(s.money - m0 - inc) < 1e-6 and absf(s.gold_safe - 60.0) < 1e-9, "Verkauf: 40 g für %s" % GGDefs.money(inc))
	check(s.sell_gold(500.0) > 0.0 and s.gold_safe == 0.0, "mehr verkaufen als da ist: nur der Rest")
	check(not s.pay(s.money + 1.0) and s.pay(1000.0), "Bezahlen nur mit genug Geld")


# --- Spielstände ----------------------------------------------------------------------------------------------------

func _test_save() -> void:
	print("Spielstände")
	_clean_saves()
	var map := GGMap.new()
	var t := map.generate()
	var plant := GGPlant.new()
	plant.setup(t)
	var s := GGState.new()
	s.money = 123456.5
	s.gold_safe = 77.7
	s.claims[3] = true
	s.vehicles = [{"id": "b22", "uid": 1, "pos": [1.0, 0.5, 2.0], "yaw": 0.3, "inhalt": {"vol": 0.5, "gold": 2.0, "art": 1}}]
	plant.set_level(2)
	plant.add_upgrade("fuellstand")
	plant.sluice_gold = 321.0
	plant.hopper.add(3.0, 30.0, 1)
	t.soil.carve(1, 19, 1.5, t.height_at(1, 19) - 0.8)
	check(GGSave.save(1, s, plant, t, {"zukunft": {"x": 1}}), "Spielstand 1 gespeichert")
	check(GGSave.exists(1) and not GGSave.exists(2), "Platz 1 belegt, Platz 2 leer")
	var sm := GGSave.summary(1)
	check(absf(float(sm.get("geld", 0)) - 123456.5) < 0.01 and int(sm.get("felder", 0)) == 2, "Kurzinfo im Titelmenü")
	var map2 := GGMap.new()
	var t2 := map2.generate()
	var p2 := GGPlant.new()
	p2.setup(t2)
	var s2 := GGState.new()
	var res := GGSave.load_slot(1, s2, p2, t2)
	check(bool(res["ok"]), "Spielstand geladen")
	check(absf(s2.money - 123456.5) < 0.01 and absf(s2.gold_safe - 77.7) < 1e-6 and s2.owns_claim(3) and s2.vehicles.size() == 1,
		"Geld, Tresor, Felder, Fahrzeuge")
	check(p2.level == 2 and p2.has("fuellstand") and absf(p2.sluice_gold - 321.0) < 1e-6 and absf(p2.hopper.vol - 3.0) < 1e-6, "Anlage mit Stufe, Ausbau, Rinne, Bunker")
	check(absf(t2.height_at(1, 19) - t.height_at(1, 19)) < 0.003 and t2.height_at(1, 19) < t2.nat0[t2.index_at(1, 19)] - 0.6, "Gelände mit Grube")
	check(res["extra"].has("zukunft"), "unbekannte Felder aus neueren Versionen bleiben erhalten")
	# Ältere Version (ohne Statistik, ohne Anlage) lädt mit Vorgaben
	var f := FileAccess.open(GGSave.stand_path(1), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "stand": {"geld": 500, "felder": [1, 2, 99]}}))
	f.close()
	var s3 := GGState.new()
	var p3 := GGPlant.new()
	p3.setup(t2)
	var r3 := GGSave.load_slot(1, s3, p3, t2)
	check(bool(r3["ok"]) and s3.money == 500.0 and s3.owns_claim(2) and not s3.owns_claim(99) and p3.level == 1, "lückenhafter Stand: Vorgaben, unbekanntes Feld 99 verworfen")
	# Stand aus dem Goldgestein bis 0.29 (altes Gelände): lässt sich nicht laden, bleibt beim neuen Spiel als Datei erhalten
	f = FileAccess.open(GGSave.stand_path(2), FileAccess.WRITE) if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GGSave.slot_dir(2))) == OK else null
	f.store_string(JSON.stringify({"version": 1, "stand": {"geld": 4711}}))
	f.close()
	f = FileAccess.open(GGSave.terrain_path(2), FileAccess.WRITE)
	f.store_string("GGT1alt")
	f.close()
	check(GGSave.summary(2).get("alt", false) and not bool(GGSave.load_slot(2, GGState.new(), p3, t2)["ok"]), "Stand einer früheren Version wird erkannt, nicht geladen")
	check(GGSave.save(2, s, plant, t) and GGSave.exists(2) and FileAccess.get_file_as_string(GGSave.stand_path(2) + ".v1").contains("4711")
		and FileAccess.file_exists(GGSave.terrain_path(2) + ".v1"), "neues Spiel auf dem Platz: alter Stand liegt als .v1 daneben")
	# Kaputte Datei
	f = FileAccess.open(GGSave.stand_path(1), FileAccess.WRITE)
	f.store_string("{kaputt")
	f.close()
	var r4 := GGSave.load_slot(1, GGState.new(), GGPlant.new(), t2)
	check(not bool(r4["ok"]) and bool(r4["kaputt"]) and FileAccess.file_exists(GGSave.stand_path(1) + ".kaputt"), "kaputte Datei: nicht geladen, als .kaputt aufbewahrt")
	check(GGSave.summary(1).get("kaputt", false), "Titelmenü erkennt den kaputten Stand")
	_clean_saves()


# --- Spielszene --------------------------------------------------------------------------------------------------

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


func _axis(axis: JoyAxis, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = v
	ev.device = 0
	Input.parse_input_event(ev)


func _test_scene() -> void:
	print("Spielszene")
	_clean_saves()
	change_scene_to_file("res://games/goldgestein/goldgestein.tscn")
	var t0 := Time.get_ticks_msec()
	await process_frame
	while current_scene == null and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	var sc = current_scene
	while sc.state != sc.State.TITLE and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(sc.state == sc.State.TITLE and sc.title_menu.active, "Titelbild mit Spielständen (%d ms)" % (Time.get_ticks_msec() - t0))
	var texts: Array = []
	for i in sc.title_menu.entries.size():
		texts.append(sc.title_menu.entry_text(i))
	check(texts == ["Spielstand 1", "Spielstand 2", "Spielstand 3", "Steuerung", "Zurück zum Hauptmenü"], "Einträge des Titelmenüs")
	await _press(JOY_BUTTON_A)
	t0 = Time.get_ticks_msec()
	while sc.state != sc.State.PLAY and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(sc.state == sc.State.PLAY and sc.world.vehicles.size() == 2, "A: neues Spiel mit zwei Fahrzeugen (%d ms)" % (Time.get_ticks_msec() - t0))
	check(sc.current is GGExcavator and sc.current.controlled, "der Kompaktbagger wird gesteuert")
	check(not sc.cam.is_physics_interpolated() and sc.world.vehicles[0].is_physics_interpolated(), "Fahrzeuge interpoliert, Kamera folgt je Bild")
	# Schwenken mit dem linken Stick
	var sw0: float = sc.current.swing
	_axis(JOY_AXIS_LEFT_X, 1.0)
	await _ticks(60)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await _ticks(5)
	check(absf(sc.current.swing - sw0) > 0.3, "linker Stick: Oberwagen schwenkt (%.2f rad)" % (sc.current.swing - sw0))
	# Ketten, Fahrstufe, Umsehen
	var p0: Vector3 = sc.current.global_position
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _ticks(120)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _ticks(20)
	check((sc.current.global_position - p0).z < -1.0, "L2 + R2: beide Ketten vorwärts (%.2f m)" % (p0 - sc.current.global_position).z)
	await _ticks(90)                                 # ausrollen
	p0 = sc.current.global_position
	_joy(JOY_BUTTON_LEFT_SHOULDER, true)
	_joy(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _ticks(120)
	_joy(JOY_BUTTON_LEFT_SHOULDER, false)
	_joy(JOY_BUTTON_RIGHT_SHOULDER, false)
	await _ticks(20)
	check((sc.current.global_position - p0).z > 0.7, "L1 + R1: beide Ketten rückwärts (%.2f m)" % (sc.current.global_position - p0).z)
	await _press(JOY_BUTTON_LEFT_STICK)
	await _press(JOY_BUTTON_X)
	check(not sc.current.in_fast and sc.current.light_on, "L3: langsame Fahrstufe, X: Arbeitslicht")
	await _press(JOY_BUTTON_RIGHT_STICK)
	var boom0: float = sc.current.q[0]
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _ticks(30)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _ticks(3)
	check(sc.look_on and absf(sc.cam.look_yaw) > 0.3 and absf(sc.current.q[0] - boom0) < 0.05, "R3: rechter Stick bewegt nur die Kamera")
	await _press(JOY_BUTTON_RIGHT_STICK)
	# Tablet
	await _press(JOY_BUTTON_BACK)
	check(sc.state == sc.State.TABLET and sc.tablet.active and sc.tablet.tab == 0, "Select: Tablet (Karte)")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	check(sc.tablet.tab == 2, "R1: Reiter Händler")
	sc.gs.money = 100000.0
	var money0: float = sc.gs.money
	sc.tablet.refresh()
	sc.tablet.index = GGDefs.VEHICLE_ORDER.find("l1")
	sc.tablet._update_rows()
	await _press(JOY_BUTTON_A)
	check(sc.world.vehicles.size() == 3 and sc.gs.money == money0 - float(GGDefs.vehicle("l1")["price"]), "A: Kompaktlader gekauft, steht auf dem Hof")
	await _press(JOY_BUTTON_B)
	check(sc.state == sc.State.PLAY and not sc.tablet.active, "B: Tablet zu")
	# Fahrzeug wechseln
	await _press(JOY_BUTTON_B)
	check(sc.state == sc.State.SWITCH and sc.switch_menu.active and sc.switch_menu.entries.size() == 3, "B: Fahrzeugliste")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.PLAY and sc.current is GGTruck, "Dumper gewählt")
	await _press(JOY_BUTTON_Y)
	check(sc.cam.mode == GGCamera.Mode.CAB, "Y: Führerhaus")
	await _press(JOY_BUTTON_Y)
	check(sc.cam.mode == GGCamera.Mode.CHASE, "Y: wieder Verfolger")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ticks(180)
	check(sc.current.speed_long > 2.0, "R2: Gas (%.1f km/h)" % (sc.current.speed_long * 3.6))
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	# Pause hält die Welt an
	await _press(JOY_BUTTON_START)
	check(sc.state == sc.State.PAUSE and sc.pause_menu.active and sc.get_tree().paused, "Start: Pause")
	var pt: float = sc.gs.play_time
	var pos: Vector3 = sc.current.global_position
	await _ticks(30)
	check(sc.gs.play_time == pt and sc.current.global_position == pos, "Pause hält die Welt an")
	await _press(JOY_BUTTON_START)
	check(sc.state == sc.State.PLAY and not sc.get_tree().paused, "Start: weiter")
	# Speichern und zum Titel
	await _press(JOY_BUTTON_START)
	sc.pause_menu.index = 4
	sc.pause_menu._update()
	await _press(JOY_BUTTON_A)
	check(sc.state == sc.State.TITLE and GGSave.exists(1), "Speichern und zum Titel")
	check(sc.title_menu.entry_right(0) != "Neues Spiel", "Titelmenü zeigt den Spielstand (%s)" % sc.title_menu.entry_right(0))
	# Weiterspielen
	await _press(JOY_BUTTON_A)
	check(sc.slot_menu.active and sc.slot_menu.entry_text(0) == "Weiterspielen", "Spielstand: Weiterspielen")
	await _press(JOY_BUTTON_A)
	t0 = Time.get_ticks_msec()
	while sc.state != sc.State.PLAY and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(sc.state == sc.State.PLAY and sc.world.vehicles.size() == 3 and sc.current is GGTruck, "geladen: drei Fahrzeuge, Dumper gesteuert")
	check(absf(sc.gs.money - (money0 - float(GGDefs.vehicle("l1")["price"]))) < 0.01, "geladen: Geld stimmt")
	sc.to_main_menu()
	await process_frame
	await process_frame
	check(current_scene == null or current_scene.scene_file_path == "res://main.tscn", "zurück zum Hauptmenü")
	_clean_saves()


# --- Klänge --------------------------------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var names := ["gg_menu_move", "gg_menu_ok", "gg_menu_back",
		"gg_anlage", "gg_piep", "gg_hupe", "gg_kasse", "gg_kauf", "gg_alarm", "gg_fels", "gg_gold",
		"music_goldgestein_titel", "music_goldgestein"]
	var ok := true
	for n: String in names:
		var p := "res://audio/%s.wav" % n
		if not ResourceLoader.exists(p) or not (load(p) is AudioStreamWAV):
			ok = false
			print("    fehlt: ", n)
	check(ok, "%d Klänge vorhanden" % names.size())
	var own := GGAudio.LOOPS.filter(func(n: String) -> bool: return n != "engine") + ["motor_idle", "motor_mid", "motor_high", "motor_load", "truck_idle",
		"truck_load", "wiper", "thud", "clang", "valve0", "valve1", "stone0", "link0"]
	check(own.all(func(n: String) -> bool: return ResourceLoader.exists(GGAudio.DIR + n + ".wav")), "%d Klänge der Maschinen vorhanden" % own.size())
	var loop := GGAudio.looped("motor_idle")
	check(loop != null and loop.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Schleifen laufen nahtlos")


# --- Rechenzeit --------------------------------------------------------------------------------------------------

func _test_speed() -> void:
	print("Rechenzeit")
	var w := _world()
	var plant := GGPlant.new()
	plant.setup(w.terrain)
	plant.switch_on = true
	plant.hopper.add(5.0, 50.0, 1)
	w.plant = plant
	await physics_frame
	var ex: GGExcavator = w.spawn("b22", Vector3(1, 0, 24), 0.0)
	ex.controlled = true
	var trs: Array[GGVehicle] = []
	for i in 4:
		trs.append(w.spawn(["k25", "d3", "l4", "r18"][i], Vector3(-30 + i * 9, 0, 36), 0.0))
	await _ticks(60)
	var gy := w.terrain.height_at(1, 18)
	var tick_us: Array[float] = []
	var t_end := 90 * 12
	var target := PackedFloat64Array()
	for t in t_end:
		if t % 270 == 0:
			target = ex.ik_limited(6.4 if (t / 270) % 2 == 0 else 3.6, gy - (0.6 if (t / 270) % 2 == 0 else -1.0) - _pivot_y(ex), -1.8 if (t / 270) % 2 == 0 else -3.0)
		if not target.is_empty():
			ex.steer_to(target, 0.0)
		for v in trs:
			v.in_gas = 0.6
			v.in_lx = 0.3
		var t0 := Time.get_ticks_usec()
		await physics_frame
		tick_us.append(float(Time.get_ticks_usec() - t0))
	tick_us.sort()
	var avg := 0.0
	for v in tick_us:
		avg += v
	avg /= tick_us.size()
	var p99 := tick_us[int(tick_us.size() * 0.99)]
	print("    Takt Ø %.2f ms, 99 %% unter %.2f ms (Bagger gräbt, vier Fahrzeuge fahren, Anlage läuft)" % [avg / 1000.0, p99 / 1000.0])
	check(avg < 4000.0, "Takt im Mittel %.2f ms (Ziel 90 Bilder/s: Physik deutlich unter 11 ms)" % (avg / 1000.0))
	check(p99 < 8000.0, "99 %% der Takte unter %.2f ms" % (p99 / 1000.0))
	_free(w)
	await _ticks(2)
