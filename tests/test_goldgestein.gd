extends SceneTree
## Tests für Goldgestein (ohne Bildschirm, ein Physikschritt je Bild):
##   godot --headless --fixed-fps 90 --path game --script ../tests/test_goldgestein.gd
## Daten, Karte (Bühne, Bunker, Felder, Stellplätze), Gelände (Graben, Ablegen, Rutschen, Mengen- und Goldbilanz,
## Speichern), Bagger in drei Größen (Arbeits-Bot: graben, schwenken, in den Muldenkipper laden – Maschine bleibt
## stehen), Fels und fremde Schürffelder, Muldenkipper (Anfahren, Bremsen, Ladung, Kippen in den Aufgabebunker),
## Anschlagkante vor den Trichtern (alle Maschinen, Vollgas), Radlader (füllt am Haufen), Raupe (schiebt, rutscht am Haufen), Waschanlage (Ausbeute, Rinne voll, Halde,
## Automatik, Vorratsbunker, Reinigung), Goldkurs und Handel, Spielstände (versionsübergreifend, kaputte Dateien),
## echte Spielszene mit Tastendrücken, Klänge, Rechenzeit.

const DT := 1.0 / 90.0

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	seed(20261207)
	GGSave.dir = "user://goldgestein_test"
	_clean_saves()
	_test_data()
	_test_map()
	_test_terrain()
	await _test_excavators()
	await _test_rock_and_claims()
	await _test_trucks()
	await _test_loader_dozer()
	await _test_stop_edge()
	await _test_plant()
	_test_economy()
	_test_save()
	await _test_scene()
	_test_sounds()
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
		if t.claim[k] != int(c["id"]) or t.grade_at(k, t.pay[k] - 0.1) <= 0.0:
			claims_ok = false
	check(claims_ok, "Schürffelder liegen im Gelände (Nummer und Gehalt in der Mitte)")
	var park_ok := true
	for p: Vector3 in GGMap.PARKING:
		if absf(t.height_at(p.x, p.z)) > 0.15:
			park_ok = false
	check(park_ok and GGMap.PARKING.size() >= 10, "%d ebene Stellplätze" % GGMap.PARKING.size())
	check(t.owned[1] == 1 and t.owned[2] == 0, "zu Beginn gehört nur Feld 1 dir")


# --- Gelände ------------------------------------------------------------------------------------------------

func _test_terrain() -> void:
	print("Gelände")
	var map := GGMap.new()
	var t := map.generate()
	var c1: Vector2 = GGDefs.claim(1)["c"]
	var r := Rect2(c1.x - 14, c1.y - 14, 28, 28)
	var gold0 := t.native_gold(r)
	# 8 × 8 Punkte 1 m tief abtragen (bis in den Kies), dann an einem Punkt ablegen
	var got_v := 0.0
	var got_g := 0.0
	t.begin_take()
	for i in 8:
		for j in 8:
			var k := t.index_at(c1.x - 2 + i * 0.5, c1.y - 2 + j * 0.5)
			t.take(k, t.h[k] - 1.0)
	got_v = t.out_vol
	got_g = t.out_gold
	check(got_v > 10.0 and got_g > 0.0, "Abtragen: %.2f m³ mit %.1f g" % [got_v, got_g])
	t.deposit_at(c1.x + 8, c1.y, got_v, got_g, GGDefs.Kind.KIES)
	t.settle()
	var loose := t.loose_sum(r)
	var dug := t.dug_sum(r)
	check(absf(loose.x - dug) < 0.02, "Mengenbilanz: lose %.3f m³ = abgetragen und nachgebrochen %.3f m³" % [loose.x, dug])
	check(absf(t.native_gold(r) + loose.y - gold0) < 0.05, "Goldbilanz: gewachsen + lose = vorher (%.2f g)" % gold0)
	var steep := 0.0
	var b := _slope_max(t, Rect2(c1.x + 4, c1.y - 4, 8, 8))
	steep = b
	check(steep < 0.8, "Böschung nach dem Rutschen ≤ Ruhewinkel (größte Neigung %.2f)" % steep)
	# Speichern und Laden des Geländes
	var bytes := t.to_bytes()
	var map2 := GGMap.new()
	var t2 := map2.generate()
	check(t2.from_bytes(bytes), "Gelände geladen (%d kB)" % (bytes.size() / 1024))
	var same := true
	for k in range(0, t.h.size(), 97):
		if absf(t.h[k] - t2.h[k]) > 1e-4 or absf(t.lgold[k] - t2.lgold[k]) > 1e-4:
			same = false
	check(same, "geladenes Gelände gleich (Höhen und Gold)")
	check(not t2.from_bytes(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9])), "kaputte Geländedaten werden abgelehnt")
	t2.reset()
	check(absf(t2.h[t.index_at(c1.x, c1.y)] - t2.nat0[t.index_at(c1.x, c1.y)]) < 1e-5 and t2.loose_sum(r).x == 0.0, "Zurücksetzen: unberührtes Gelände")


func _slope_max(t: GGTerrain, r: Rect2) -> float:
	var m := 0.0
	var x := r.position.x
	while x < r.end.x:
		var z := r.position.y
		while z < r.end.y:
			var k := t.index_at(x, z)
			var k2 := t.index_at(x + 0.5, z)
			if t.loose[k] > 0.05 and t.loose[k2] > 0.05:
				m = maxf(m, absf(t.h[k2] - t.h[k]) / 0.5)
			z += 0.5
		x += 0.5
	return m


# --- Bagger ----------------------------------------------------------------------------------------------------

## Fährt die Zahnspitze mit dem P-Regler an (f, Höhe über NN, Löffelwinkel), höchstens sec Sekunden.
func _go(ex: GGExcavator, f: float, u_abs: float, a3: float, sw: float, sec: float) -> bool:
	var piv_y := (ex.global_transform * (ex.house_xf() * ex.boom_pivot)).y
	var tq := ex.ik_limited(f, u_abs - piv_y, a3)
	if tq.is_empty():
		return false
	for t in int(sec * 90.0):
		var err := ex.steer_to(tq, sw)
		await physics_frame
		if err < 0.04:
			break
	ex.in_lx = 0.0
	ex.in_ly = 0.0
	ex.in_rx = 0.0
	ex.in_ry = 0.0
	return true


func _find_dump(ex: GGExcavator, fd: float, bed_top: float) -> Vector3:
	var piv_y := (ex.global_transform * (ex.house_xf() * ex.boom_pivot)).y
	for a3: float in [-0.3, -0.5, -0.7, -0.9, -1.1]:
		for df: float in [0.0, 0.5, 1.0, 1.5, 2.0, -0.5, -1.0]:
			for du: float in [0.5, 0.8, 0.3, 1.1, 1.4]:
				var qq := ex.ik(fd + df, bed_top + du - piv_y, a3)
				if qq.is_empty():
					continue
				var ok := true
				for j in 3:
					if qq[j] < float(GGExcavator.LIM[j][0]) or qq[j] > float(GGExcavator.LIM[j][1]):
						ok = false
				if ok:
					return Vector3(fd + df, bed_top + du, a3)
	return Vector3(fd, bed_top + 1.0, -0.4)


## Arbeits-Bot: n Spiele graben → schwenken → in die Mulde kippen. Rückgabe: Kennzahlen.
func _dig_cycles(w: GGWorld, vid: String, tid: String, n: int) -> Dictionary:
	var ex: GGExcavator = w.spawn(vid, Vector3(1, 0, 24), 0.0)
	ex.controlled = true
	await _ticks(30)
	var gy := w.terrain.height_at(1, 18)
	var reach := ex.l1 + ex.l2 + ex.l3
	var depth := ex.l3 * 0.45
	var house: Vector3 = ex.def["house"]
	var tw := float(GGDefs.vehicle(tid)["track"]) * 0.5 + 0.6
	var R := maxf(reach * 0.62, house.z * 0.62 + tw + 0.8)
	var bedz := float(GGDefs.vehicle(tid)["bed"]["pos"].z)
	var tr: GGTruck = w.spawn(tid, Vector3(1 + R, 0, 24 + float(ex.boom_pivot.x) - bedz), 0.0)
	await _ticks(60)
	var start := ex.global_position
	var out := {"fill": 0.0, "tilt": 0.0, "moved": 0.0, "gold": 0.0}
	var max_tilt := 0.0
	var fill_sum := 0.0
	for c in n:
		var f0 := reach * 0.78
		var f1 := reach * 0.38
		await _go(ex, f0, gy + 0.4, -1.9, 0.0, 4.0)
		await _go(ex, f0 - 0.2, gy - depth - 0.15 * c, -2.0, 0.0, 3.0)
		for s in 6:
			var k := (s + 1) / 6.0
			await _go(ex, lerpf(f0, f1, k), gy - depth - 0.15 * c, lerpf(-2.0, -2.7, k), 0.0, 1.5)
			max_tilt = maxf(max_tilt, _tilt(ex))
		await _go(ex, f1, gy + 2.2, -3.4, 0.0, 3.0)
		fill_sum += ex.bucket_vol / ex.cap
		var bed_top := tr.global_position.y + float(tr.bed_def["pos"].y) + float(tr.bed_def["size"].y)
		var fd := R - absf(ex.boom_pivot.z)
		var dp := _find_dump(ex, fd, bed_top)
		await _go(ex, dp.x, dp.y + 0.4, -3.0, -PI * 0.5, 5.0)
		await _go(ex, dp.x, dp.y, dp.z, -PI * 0.5, 6.0)
		await _ticks(60)
		max_tilt = maxf(max_tilt, _tilt(ex))
		await _go(ex, fd, bed_top + 1.5, -2.6, -PI * 0.5, 3.0)
		await _go(ex, fd, bed_top + 1.5, -2.6, 0.0, 5.0)
	await _ticks(90)
	out["fill"] = fill_sum / n
	out["tilt"] = max_tilt
	out["moved"] = Vector2(ex.global_position.x - start.x, ex.global_position.z - start.z).length()
	out["truck"] = tr.heap.vol
	out["spilled"] = ex.spilled
	out["dug"] = ex.dug_total
	out["gold"] = tr.heap.gold
	w.remove_vehicle(tr)
	w.remove_vehicle(ex)
	await _ticks(3)
	return out


func _test_excavators() -> void:
	print("Bagger")
	for spec: Array in [["b5", "d3", 2], ["b22", "k25", 3], ["b60", "m60", 2]]:
		var w := _world()
		w.terrain.owned[1] = 1
		await physics_frame
		var r: Dictionary = await _dig_cycles(w, spec[0], spec[1], spec[2])
		check(float(r["fill"]) > 0.85, "%s: Löffel im Mittel zu %d %% gefüllt" % [spec[0], int(float(r["fill"]) * 100)])
		check(float(r["tilt"]) < 12.0 and float(r["moved"]) < 0.3, "%s: Maschine bleibt stehen (Neigung höchstens %.1f°, verschoben %.2f m)" % [spec[0], r["tilt"], r["moved"]])
		check(float(r["truck"]) > float(r["spilled"]) * 0.8 and float(r["truck"]) > 0.1, "%s: Mulde beladen (%.2f m³ von %.2f m³ ausgekippt)" % [spec[0], r["truck"], r["spilled"]])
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
	var ex: GGExcavator = w.spawn("b22", Vector3(c2.x, 0, c2.y + 8.0), 0.0)
	ex.controlled = true
	await _ticks(40)
	var gy := t.height_at(c2.x, c2.y)
	var reach := ex.l1 + ex.l2 + ex.l3
	await _go(ex, reach * 0.7, gy + 0.3, -1.9, 0.0, 4.0)
	await _go(ex, reach * 0.7 - 0.2, gy - 0.6, -2.0, 0.0, 3.0)
	for s in 4:
		await _go(ex, reach * (0.7 - 0.07 * (s + 1)), gy - 0.6, -2.2 - s * 0.1, 0.0, 1.5)
	check(ex.dug_total < 0.05 and ex.blocked_claim == 2, "fremdes Schürffeld: kein Abtrag, Hinweis auf Feld 2 (%.3f m³)" % ex.dug_total)
	check(_tilt(ex) < 12.0, "Bagger bleibt dabei ruhig (%.1f°)" % _tilt(ex))
	# Fels: im eigenen Feld; unter der Grube liegt der Fels hier nur 0,6 m tief – tiefer geht es nicht
	t.owned[2] = 1
	for dx in range(-24, 25):
		for dz in range(-40, 8):
			var kk := t.index_at(c2.x + dx * 0.5, c2.y + dz * 0.5)
			t.base[kk] = t.nat0[kk] - 0.6
			t.pay[kk] = minf(t.pay[kk], t.nat0[kk])
			t.pay[kk] = maxf(t.pay[kk], t.base[kk])
	var rock_seen := false
	for i in 3:
		await _go(ex, reach * 0.7, gy + 0.5, -1.9, 0.0, 4.0)
		for s in 4:
			await _go(ex, reach * (0.7 - 0.07 * s), gy - 1.5, -2.0 - s * 0.15, 0.0, 2.0)
			rock_seen = rock_seen or ex.rock_hit
		await _go(ex, reach * 0.45, gy + 2.5, -3.4, 0.0, 3.0)
		ex.set_bucket(0.0, 0.0, 0)
	var deepest := 1e9
	for dx in range(-12, 13):
		for dz in range(-20, 4):
			var kk2 := t.index_at(c2.x + dx * 0.5, c2.y + dz * 0.5)
			deepest = minf(deepest, t.nat[kk2] - t.base[kk2])
	check(ex.dug_total > 1.0, "eigenes Feld: Abtrag %.2f m³" % ex.dug_total)
	check(rock_seen and deepest >= -0.001 and deepest < 0.15, "bis auf den Fels gegraben, nie darunter (kleinster Abstand %.3f m)" % deepest)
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
		tr2.heap.add_spread(float(tr2.def["cap"]) * 0.9, 1.0, GGDefs.Kind.KIES)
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
	w.terrain.settle()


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
	check(_tilt(z) < 12.0, "Raupe bleibt eben (%.1f°)" % _tilt(z))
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
				(v as GGTruck).heap.add_spread(float(v.def["cap"]) * 0.9, 1.0, GGDefs.Kind.KIES)
			await _ticks(30)
			for i in 450:
				v.in_gas = 1.0 if float(run[0]) < 0.0 else 0.0
				v.in_brake = 1.0 - v.in_gas
				await physics_frame
				far = maxf(far, (v.global_transform * v.center_of_mass).x)
				tilt = maxf(tilt, _tilt(v))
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
		w.flow.sinks.append_array(plant.sinks())
		plant.hopper.cap = 100.0
		await physics_frame
		var tr: GGTruck = w.spawn(id, Vector3(22.5, 0, -6.0), PI * (-0.5 if id == "d3" else 0.5))
		tr.controlled = true
		var vol := float(tr.def["cap"]) * 0.9
		tr.heap.add_spread(vol, 1.0, GGDefs.Kind.KIES)
		for i in 3000:
			tr.in_gas = 0.4 if id == "d3" and i < 500 else 0.0
			tr.in_brake = 0.4 if id != "d3" and i < 500 else 0.0
			tr.in_ry = -1.0 if i > 520 else 0.0
			await physics_frame
			if i > 600 and tr.heap.vol < 0.005 and w.flow.count == 0:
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
	w.flow.sinks.append_array(plant.sinks())
	await physics_frame
	# Vorderkipper kippt auf der Bühne in den Aufgabebunker
	var tr: GGTruck = w.spawn("d3", Vector3(27.3, 0, -6.0), -PI * 0.5)
	tr.controlled = true
	await _ticks(60)
	tr.heap.add_spread(2.6, 31.2, GGDefs.Kind.KIES)
	var g_total := 31.2
	for i in 1000:
		tr.in_ry = -1.0
		await physics_frame
		if tr.heap.vol < 0.005 and w.flow.count == 0:
			break
	tr.in_ry = 0.0
	check(plant.hopper.vol > 2.5 and absf(plant.hopper.gold - g_total) < 0.05, "Dumper kippt in den Aufgabebunker (%.2f m³, %.2f g)" % [plant.hopper.vol, plant.hopper.gold])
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
	w.terrain.settle()
	plant.hopper.add(2.0, 10.0, GGDefs.Kind.KIES)
	await _ticks(30)
	check(plant.blocked and not plant.running, "Halde bis zum Abwurf: Anlage steht (%s)" % plant.status_text())
	# Abtragen löst den Stau
	var k := w.terrain.index_at(dp.x, dp.z)
	w.terrain.begin_take()
	for dx in range(-14, 15):
		for dz in range(-14, 15):
			var kk := w.terrain.index_at(dp.x + dx * 0.5, dp.z + dz * 0.5)
			w.terrain.take(kk, w.terrain.nat[kk])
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
	w.flow.sinks = plant.sinks()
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
	var k := t.index_at(1, 19)
	t.begin_take()
	t.take(k, t.h[k] - 0.8)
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
	check(absf(t2.h[k] - t.h[k]) < 1e-4, "Gelände mit Grube")
	check(res["extra"].has("zukunft"), "unbekannte Felder aus neueren Versionen bleiben erhalten")
	# Ältere Version (ohne Statistik, ohne Anlage) lädt mit Vorgaben
	var f := FileAccess.open(GGSave.stand_path(1), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "stand": {"geld": 500, "felder": [1, 2, 99]}}))
	f.close()
	var s3 := GGState.new()
	var p3 := GGPlant.new()
	p3.setup(t2)
	var r3 := GGSave.load_slot(1, s3, p3, t2)
	check(bool(r3["ok"]) and s3.money == 500.0 and s3.owns_claim(2) and not s3.owns_claim(99) and p3.level == 1, "lückenhafter Stand: Vorgaben, unbekanntes Feld 99 verworfen")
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
	var names := ["gg_menu_move", "gg_menu_ok", "gg_menu_back", "gg_diesel", "gg_hydraulik", "gg_kette", "gg_schaben",
		"gg_schuett", "gg_anlage", "gg_piep", "gg_hupe", "gg_kasse", "gg_kauf", "gg_alarm", "gg_stoss", "gg_fels", "gg_gold",
		"music_goldgestein_titel", "music_goldgestein"]
	var ok := true
	for n: String in names:
		var p := "res://audio/%s.wav" % n
		if not ResourceLoader.exists(p) or not (load(p) is AudioStreamWAV):
			ok = false
			print("    fehlt: ", n)
	check(ok, "%d Klänge vorhanden" % names.size())
	var loop := GGAudio.loop_stream("gg_diesel")
	check(loop != null and loop.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Schleifen laufen nahtlos")


# --- Rechenzeit --------------------------------------------------------------------------------------------------

func _test_speed() -> void:
	print("Rechenzeit")
	var w := _world()
	w.terrain.owned[1] = 1
	var plant := GGPlant.new()
	plant.setup(w.terrain)
	plant.switch_on = true
	plant.hopper.add(5.0, 50.0, 1)
	w.plant = plant
	w.flow.sinks.append_array(plant.sinks())
	await physics_frame
	var ex: GGExcavator = w.spawn("b22", Vector3(1, 0, 24), 0.0)
	ex.controlled = true
	var trs: Array[GGVehicle] = []
	for i in 4:
		trs.append(w.spawn(["k25", "d3", "l4", "r18"][i], Vector3(-30 + i * 9, 0, 36), 0.0))
	await _ticks(60)
	var gy := w.terrain.height_at(1, 18)
	var reach := ex.l1 + ex.l2 + ex.l3
	var tick_us: Array[float] = []
	var t_end := 90 * 12
	var target := ex.ik_limited(reach * 0.7, gy - 0.6 - 2.65, -2.2)
	for t in t_end:
		if t % 270 == 0:
			target = ex.ik_limited(reach * (0.75 if (t / 270) % 2 == 0 else 0.4), gy - (0.6 if (t / 270) % 2 == 0 else -2.0) - 2.65, -2.2)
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
