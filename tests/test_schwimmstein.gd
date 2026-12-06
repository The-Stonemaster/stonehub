extends SceneTree
## Tests für Schwimmstein (ohne Bildschirm):
##   godot --headless --fixed-fps 90 --path game --script ../tests/test_schwimmstein.gd
## (--fixed-fps 90: ein Physikschritt pro Bild, läuft so schnell wie möglich statt in Echtzeit)
##
## Wasser (Formel, Ringwellen, Strömung, Wasserfall-Druck, Luftzug), Welt (deterministisch, lückenlos,
## zusammenhängend, alle Raumarten, freie Startplätze und Flaschenplätze, Bau jeder Raumart mit Kollision),
## Boote (Schwimmlage, Tempo, Trägheit, Kurven, Kentern und Aufrichten, Gleiten, Segeln und Wind,
## Luftkissen über Stegen, Wasserfall, Kielwasser, Anstoßen), Figur (IK), Flaschenposten und Spielstand,
## Ablauf in der echten Spielszene mit Tastendrücken, Physik-Interpolation, Klänge, Rechenzeit.

const DT := 1.0 / 90.0

var failures := 0
var checks := 0
var step_times: Array[int] = []
var water: SSWater
var stage: Node3D
var frame_stats: Array = []


func _initialize() -> void:
	await process_frame
	stage = Node3D.new()
	root.add_child(stage)
	water = SSWater.new()
	stage.add_child(water)
	water.reset(7)
	_test_water()
	_test_generator()
	_test_builder()
	await _test_boats()
	await _test_special()
	_test_girl()
	_test_messages()
	_test_sounds()
	stage.queue_free()
	await process_frame
	await _test_flow()
	_test_performance()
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


func frames(n: int) -> void:
	for i in n:
		await physics_frame
		water.step(DT)


# --- Wasser -----------------------------------------------------------------------------

func _test_water() -> void:
	print("Wasser")
	var h1 := water.height_at(3.0, 4.0)
	var h2 := water.height_at(3.0, 4.0)
	check(h1 == h2 and absf(h1) < 0.06, "ruhiges Wasser: wenige Zentimeter Wellen, gleiche Höhe bei gleicher Abfrage")
	var mx := 0.0
	for i in 200:
		mx = maxf(mx, absf(water.height_at(i * 0.73, i * 1.31)))
	check(mx < 0.06 and mx > 0.005, "Grundwellen zwischen 0,5 und 6 cm (%.3f m)" % mx)
	water.emit_ring(0.0, 0.0, 0.1)
	check(water.active_rings() == 1, "Ringwelle ausgesendet")
	var t0 := water.time
	water.time = t0 + 1.0
	var front := SSWater.WAKE_C * 1.0
	var at_front := absf(water.height_at(front, 0.0) - water.height_at(front + 20.0, 0.0))
	var far_in := absf(water.height_at(front + 6.0, 0.0) - water.height_at(front + 20.0, 0.0))
	check(at_front > 0.01 and far_in < at_front, "Ringwelle läuft nach außen (nach 1 s bei %.1f m)" % front)
	var h_with := water.height_at(front, 0.0)
	var h_excl := water.height_at(front, 0.0, 2.0)
	var saved := water.wakes.duplicate()
	water.wakes.fill(0.0)
	var h_none := water.height_at(front, 0.0)
	water.wakes = saved
	check(is_equal_approx(h_excl, h_none) and absf(h_with - h_none) > 0.01, "junge Ringe lassen sich für die Physik ausblenden")
	water.time = t0 + SSWater.WAKE_LIFE + 0.5
	check(water.active_rings() == 0, "Ringwelle klingt nach %.0f s ab" % SSWater.WAKE_LIFE)
	water.time = t0
	water.wakes.fill(0.0)
	for i in SSWater.N_WAKE + 5:
		water.emit_ring(float(i), 0.0, 0.05)
	check(water.active_rings() == SSWater.N_WAKE, "Ringpuffer fasst %d Quellen (älteste werden überschrieben)" % SSWater.N_WAKE)
	water.wakes.fill(0.0)
	# Wasserfall: Wellen, Strömung nach außen, Druck im Vorhang
	water.falls = [Vector4(50.0, 50.0, 4.0, 1.0)]
	water.prepare(Vector2(50, 50), 12.0)
	var c_out := water.current_q(58.0, 50.0)
	var c_in := water.current_q(51.5, 50.0)
	check(c_out.x > 0.2 and c_in.x < -0.05, "Strömung zeigt vom Wasserfall-Vorhang weg (außen %.2f, innen %.2f m/s)" % [c_out.x, c_in.x])
	check(water.fall_load_q(54.0, 50.0) > 0.9 and water.fall_load_q(56.0, 50.0) < 0.05 and water.fall_load_q(50.0, 50.0) < 0.05,
		"fallendes Wasser drückt nur im Vorhang")
	var amp_near := 0.0
	var amp_far := 0.0
	for k in 40:
		water.time = t0 + k * 0.05
		water.prepare(Vector2(50, 50), 30.0)
		amp_near = maxf(amp_near, absf(water.height_q(56.0, 50.0)))
		amp_far = maxf(amp_far, absf(water.height_q(80.0, 50.0) - water.height_at(80.0, 50.0) * 0.0))
	check(amp_near > 0.03, "Wasserfall schlägt Wellen (%.3f m in 2 m Abstand)" % amp_near)
	water.time = t0
	water.falls.clear()
	var w := water.wind_at(10.0, 20.0)
	check(w.length() > 2.5 and w.length() < 9.0, "Luftzug in den Hallen: %.1f m/s" % w.length())
	var code := SSWater.shader_code()
	check(code.find("$") < 0 and code.find(str(SSWater.WAKE_C)) >= 0, "Shader bekommt dieselben Konstanten wie die Physik")


# --- Welt -------------------------------------------------------------------------------

func _test_generator() -> void:
	print("Welt")
	var g1 := SSGen.new(1234)
	var g2 := SSGen.new(1234)
	var g3 := SSGen.new(99)
	var same := true
	var differ := false
	for i in 40:
		var c := Vector2i(i * 3 - 60, i * 2 - 40)
		var a := g1.room_at_cell(c)
		var b := g2.room_at_cell(c)
		same = same and a.id == b.id and a.type == b.type and a.rect == b.rect
		differ = differ or g3.room_at_cell(c).rect != a.rect or g3.room_at_cell(c).type != a.type
	check(same, "gleiche Saat → gleiche Welt")
	check(differ, "andere Saat → andere Welt")
	# Jedes Feld gehört zu genau einem Raum, Räume liegen im Block
	var ok_cover := true
	for z in range(-30, 30, 3):
		for x in range(-30, 30, 3):
			var cell := Vector2i(x, z)
			var b := g1.block(g1.block_key_of(cell))
			var n := 0
			for r in b.rooms:
				if r.rect.has_point(cell):
					n += 1
				ok_cover = ok_cover and b.rect.encloses(r.rect)
			ok_cover = ok_cover and n == 1
	check(ok_cover, "jedes Feld gehört zu genau einem Raum (lückenlos, ohne Überlappung)")
	# Alle Raumarten kommen vor
	var types := {}
	var rooms := g1.rooms_near(Vector2.ZERO, 700.0)
	for r in rooms:
		types[r.type] = int(types.get(r.type, 0)) + 1
	check(types.size() == SSGen.T.size(), "alle %d Raumarten kommen vor (%s)" % [SSGen.T.size(), str(types)])
	# Nachbarn haben immer mindestens einen offenen Bogen, Bögen sind für beide gleich
	var pairs_ok := true
	var symmetric := true
	var walk_clear := true
	for r in g1.rooms_near(Vector2.ZERO, 300.0):
		g1.plan(r)
		var open_to := {}
		var any_to := {}
		for s in 4:
			var bays: Array = r.sides[s]
			for k in bays.size():
				var bay: SSGen.Bay = bays[k]
				var a := SSGen.side_cell(r, s, k)
				var nb := g1.room_at_cell(a + SSGen.SIDE_DIR[s])
				any_to[nb.id] = true
				if bay.open:
					open_to[nb.id] = true
					walk_clear = walk_clear and not bay.walk
				symmetric = symmetric and g1.edge_open(nb, r, a + SSGen.SIDE_DIR[s], a) == bay.open
		for id: int in any_to:
			pairs_ok = pairs_ok and open_to.has(id)
	check(pairs_ok, "jedes Nachbarpaar hat mindestens einen offenen Bogen")
	check(symmetric, "beide Räume sehen denselben Bogen offen bzw. zu")
	check(walk_clear, "vor offenen Bögen liegt kein Laufsteg (Durchfahrt frei)")
	# Zusammenhang: Breitensuche über offene Bögen erreicht alle Räume im Umkreis
	var start := g1.room_at_cell(Vector2i(g1.line_x(0), g1.line_z(0)))
	var seen := {start.id: true}
	var queue: Array[SSGen.Room] = [start]
	var limit := g1.rooms_near(Vector2.ZERO, 250.0)
	var ids := {}
	for r in limit:
		ids[r.id] = true
	while not queue.is_empty():
		var r: SSGen.Room = queue.pop_front()
		g1.plan(r)
		for s in 4:
			var bays: Array = r.sides[s]
			for k in bays.size():
				if not (bays[k] as SSGen.Bay).open:
					continue
				var nb := g1.room_at_cell(SSGen.side_cell(r, s, k) + SSGen.SIDE_DIR[s])
				if not seen.has(nb.id) and r.center().distance_to(Vector2.ZERO) < 450.0:
					seen[nb.id] = true
					queue.append(nb)
	var reached := 0
	for id: int in ids:
		if seen.has(id):
			reached += 1
	check(reached == ids.size(), "vom Start aus sind alle %d Räume im Umkreis von 250 m erreichbar" % ids.size())
	# Startplatz und Flaschenplätze frei
	var all_clear := true
	for sd in [1, 2, 3, 42, 777, 2026, 31337, 5]:
		var g := SSGen.new(sd)
		var sp := g.start_pose()
		var r: SSGen.Room = sp["room"]
		var p: Vector3 = sp["pos"]
		all_clear = all_clear and g.is_clear(r, Vector2(p.x, p.z), 2.9) and r.type == SSGen.T.PILLARS
		var falls := 0
		for sk in r.skylights:
			if sk.w > 0.0:
				falls += 1
		all_clear = all_clear and falls >= 3
	check(all_clear, "Startplatz: Säulenhalle mit mindestens 3 Wasserfällen, freies Wasser (8 Welten)")
	var n_bottles := 0
	var bottles_ok := true
	for r in g1.rooms_near(Vector2.ZERO, 400.0):
		g1.plan(r)
		if r.bottle != Vector2.INF:
			n_bottles += 1
			bottles_ok = bottles_ok and g1.is_clear(r, r.bottle, 1.3)
	check(bottles_ok and n_bottles >= 8, "Flaschenposten liegen im offenen Wasser (%d im Umkreis von 400 m)" % n_bottles)
	var flow_ok := false
	for r in rooms:
		if r.type == SSGen.T.CANAL and r.flow != Vector2.ZERO:
			flow_ok = true
	check(flow_ok, "es gibt Kanäle mit Strömung")


func _test_builder() -> void:
	print("Bau der Räume")
	var g := SSGen.new(4242)
	var seen := {}
	var all_ok := true
	var max_us := 0
	var sum_us := 0
	var n := 0
	var max_tris := 0
	for r in g.rooms_near(Vector2.ZERO, 600.0):
		if seen.has(r.type) and seen[r.type] >= 2:
			continue
		g.plan(r)
		var t0 := Time.get_ticks_usec()
		var res := SSRoomBuilder.build(r)
		var us := Time.get_ticks_usec() - t0
		max_us = maxi(max_us, us)
		sum_us += us
		n += 1
		seen[r.type] = int(seen.get(r.type, 0)) + 1
		var nverts := 0
		var chunk_ok := true
		for arr: Array in res["chunks"]:
			var cv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			nverts += cv.size()
			chunk_ok = chunk_ok and cv.size() % 3 == 0 and cv.size() <= SSRoomBuilder.CHUNK_TRIS * 3 \
				and (arr[Mesh.ARRAY_COLOR] as PackedColorArray).size() == cv.size()
		var shapes: Array = res["shapes"]
		max_tris = maxi(max_tris, int(res["tris"]))
		var ok := nverts > 900 and chunk_ok and shapes.size() >= 5
		var nfall := 0
		for sk in r.skylights:
			if sk.w > 0.0:
				nfall += 1
		ok = ok and (res["falls"] as Array).size() == nfall
		if not ok:
			print("    Raum %s %s: %d Ecken, %d Formen" % [r.type_name(), str(r.rect), nverts, shapes.size()])
		all_ok = all_ok and ok
	check(seen.size() == SSGen.T.size(), "jede Raumart gebaut (%d Räume)" % n)
	check(all_ok, "Geometrie, Kollisionsformen und Wasserfälle vollständig")
	print("    Bauzeit je Raum Ø %d µs, höchstens %d µs (im Hintergrund-Thread); bis %d Dreiecke" % [sum_us / maxi(n, 1), max_us, max_tris])
	check(max_tris < 50000, "kein Raum über 50 000 Dreiecke")
	# Größter möglicher Raum: 8 × 8 Felder, Gartenhalle (viele Pflanzen)
	var big := SSGen.Room.new()
	big.rect = Rect2i(0, 0, 8, 8)
	big.type = SSGen.T.GARDEN
	big.height = 15.0
	big.seed = 77
	var gb := SSGen.new(5)
	var orig := gb.room_at_cell(Vector2i(0, 0))
	big.id = orig.id
	big.block = orig.block
	gb.plan(big)
	var bres := SSRoomBuilder.build(big)
	check(int(bres["tris"]) < 60000 and (bres["chunks"] as Array).size() >= 2,
		"größte Gartenhalle (8 × 8 Felder): %d Dreiecke in %d Stücken" % [int(bres["tris"]), (bres["chunks"] as Array).size()])


# --- Boote --------------------------------------------------------------------------------

func _spawn(def: Dictionary, pos := Vector3.ZERO, yaw := 0.0, art := false) -> SSBoat:
	var b := SSBoat.new()
	b.setup(def, water, art)
	stage.add_child(b)
	await physics_frame
	b.place(pos, yaw)
	return b


func _drive_input(b: SSBoat, on: bool) -> void:
	b.in_left = 0.0
	b.in_right = 0.0
	b.in_fwd = 0.0
	b.in_steer = 0.0
	if not on:
		return
	if b.kind in ["paddle", "oars"]:
		b.in_fwd = 1.0
	elif b.kind != "sail":
		b.in_right = 1.0


func _test_boats() -> void:
	print("Boote")
	water.wakes.fill(0.0)
	water.falls.clear()
	# Ziel-Höchsttempo (km/h) nach 20 s
	var target := {"kajak": [6.0, 10.0], "ruderboot": [5.5, 9.5], "tretboot": [4.5, 8.0], "schlauchboot": [28.0, 45.0],
		"sportboot": [50.0, 72.0], "jetski": [60.0, 85.0], "luftkissen": [40.0, 58.0]}
	for def: Dictionary in SSBoats.all():
		var id := str(def["id"])
		var b := await _spawn(def)
		await frames(300)
		var roll := absf(rad_to_deg(b.heel))
		var y := b.global_position.y
		var max_roll := 25.0 if def["kind"] == "sail" else 4.0
		check(roll < max_roll and absf(y) < 0.35 and not b.capsized and b.wet > 0.2 or def["kind"] == "hover",
			"%s schwimmt ruhig (Krängung %.1f°, Höhe %.2f m)" % [def["name"], roll, y])
		if def["kind"] == "sail":
			b.queue_free()
			continue
		_drive_input(b, true)
		var vmax := 0.0
		for i in 1800:
			await physics_frame
			water.step(DT)
			step_times.append(b.last_step_usec)
			vmax = maxf(vmax, b.speed_fwd)
		var kmh := b.speed_fwd * 3.6
		var t: Array = target[id]
		check(kmh >= float(t[0]) and kmh <= float(t[1]), "%s: Höchsttempo %.0f km/h (Ziel %s–%s)" % [def["name"], kmh, t[0], t[1]])
		_drive_input(b, false)
		var v0 := b.speed_fwd
		await frames(180)
		var keep := b.speed_fwd / maxf(v0, 0.01)
		check(keep > 0.12 and keep < 0.98, "%s rollt aus (nach 2 s noch %d %% – Trägheit)" % [def["name"], int(keep * 100.0)])
		_drive_input(b, true)
		b.in_steer = 1.0
		var yaw0 := b.yaw_angle()
		var turned := 0.0
		var prev := yaw0
		for i in 540:
			await physics_frame
			water.step(DT)
			var yw := b.yaw_angle()
			turned += wrapf(yw - prev, -PI, PI)
			prev = yw
		check(-turned > deg_to_rad(40.0) and not b.capsized, "%s lenkt nach rechts (%.0f° in 6 s), ohne zu kentern" % [def["name"], rad_to_deg(-turned)])
		b.queue_free()
		await physics_frame


func _test_special() -> void:
	print("Physik im Einzelnen")
	water.wakes.fill(0.0)
	# Gleiten: Sportboot hebt sich bei Tempo aus dem Wasser
	var sp := await _spawn(SSBoats.sportboot())
	await frames(200)
	var d0 := sp.draft()
	_drive_input(sp, true)
	await frames(1200)
	check(sp.draft() < d0 - 0.08, "Sportboot gleitet: Tiefgang %.2f → %.2f m" % [d0, sp.draft()])
	sp.queue_free()
	await physics_frame
	# Kajak: kentert bei starker Schräglage, Aufrichten stellt es hin
	var k := await _spawn(SSBoats.kajak())
	await frames(60)
	k.angular_velocity = Vector3.ZERO
	k.global_transform = Transform3D(Basis(Vector3.BACK, 2.6), k.global_position)
	await frames(240)
	check(k.capsized, "Kajak bleibt kopfüber liegen (gekentert erkannt)")
	k.upright()
	await frames(180)
	check(not k.capsized and k.global_transform.basis.y.y > 0.9, "Aufrichten: wieder aufrecht")
	# Paddeln nur links dreht nach rechts
	k.in_left = 1.0
	var y0 := k.yaw_angle()
	await frames(400)
	k.in_left = 0.0
	check(wrapf(k.yaw_angle() - y0, -PI, PI) < -0.3, "Kajak: nur links paddeln dreht nach rechts")
	k.queue_free()
	await physics_frame
	# Ruderboot dreht auf der Stelle (Riemen gegenläufig)
	var rb := await _spawn(SSBoats.ruderboot())
	await frames(30)
	rb.in_steer = 1.0
	var ry0 := rb.yaw_angle()
	await frames(500)
	var moved := Vector2(rb.global_position.x, rb.global_position.z).length()
	check(wrapf(rb.yaw_angle() - ry0, -PI, PI) < -0.5 and moved < 3.0, "Ruderboot dreht auf der Stelle (%.1f m Versatz)" % moved)
	rb.queue_free()
	await physics_frame
	# Tretboot lenkt im Stand nicht (Ruder braucht Fahrt)
	var tb := await _spawn(SSBoats.tretboot())
	await frames(30)
	tb.in_steer = 1.0
	var ty0 := tb.yaw_angle()
	await frames(200)
	check(absf(wrapf(tb.yaw_angle() - ty0, -PI, PI)) < 0.08, "Tretboot: Ruder wirkt im Stand nicht")
	tb.queue_free()
	await physics_frame
	# Jetski lenkt ohne Gas kaum
	var js := await _spawn(SSBoats.jetski())
	await frames(30)
	js.in_steer = 1.0
	var jy0 := js.yaw_angle()
	await frames(180)
	var no_gas := absf(wrapf(js.yaw_angle() - jy0, -PI, PI))
	js.in_right = 1.0
	jy0 = js.yaw_angle()
	await frames(180)
	var gas := absf(wrapf(js.yaw_angle() - jy0, -PI, PI))
	check(no_gas < 0.15 and gas > 0.8, "Jetski lenkt nur mit Schub (ohne %.2f rad, mit %.2f rad)" % [no_gas, gas])
	js.queue_free()
	await physics_frame
	# Segeljolle: halber Wind fährt, genau gegen den Wind nicht
	var wv := water.wind_at(0.0, 0.0)
	var side := Vector2(-wv.y, wv.x).normalized()
	var sj := await _spawn(SSBoats.segeljolle(), Vector3.ZERO, atan2(-side.x, -side.y))
	sj.sheet = 0.5
	var vmax := 0.0
	for i in 900:
		await physics_frame
		water.step(DT)
		sj.in_steer = clampf(-wrapf(sj.yaw_angle() - atan2(-side.x, -side.y), -PI, PI) * 2.0, -1.0, 1.0) * -1.0
		vmax = maxf(vmax, sj.speed_fwd)
	check(vmax > 1.4, "Segeljolle segelt bei halbem Wind (%.1f km/h)" % (vmax * 3.6))
	sj.queue_free()
	await physics_frame
	var up := -wv.normalized()
	var sj2 := await _spawn(SSBoats.segeljolle(), Vector3(40, 0, 0), atan2(-up.x, -up.y))
	sj2.sheet = 0.1
	var vm2 := 0.0
	for i in 600:
		await physics_frame
		water.step(DT)
		sj2.in_steer = clampf(wrapf(sj2.yaw_angle() - atan2(-up.x, -up.y), -PI, PI) * 3.0, -1.0, 1.0)
		vm2 = maxf(vm2, sj2.speed_fwd)
	check(vm2 < 0.8 and sj2.luff > 0.3, "genau gegen den Wind: Segel killt, kaum Fahrt (%.1f km/h)" % (vm2 * 3.6))
	sj2.queue_free()
	await physics_frame
	# Luftkissenboot fährt über einen Steg (0,3 m hoch)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(20, 2.0, 30)
	cs.shape = bs
	body.add_child(cs)
	stage.add_child(body)
	body.global_position = Vector3(100, SSGen.WALK_Y - 1.0, -30)
	var hv := await _spawn(SSBoats.luftkissen(), Vector3(100, 0, 6), 0.0)
	await frames(60)
	hv.in_right = 1.0
	var on_land := false
	for i in 600:
		await physics_frame
		water.step(DT)
		if hv.global_position.z < -20.0 and hv.on_ground and hv.global_position.y > SSGen.WALK_Y:
			on_land = true
	check(on_land, "Luftkissenboot fährt auf den Steg und schwebt darüber")
	hv.queue_free()
	body.queue_free()
	await physics_frame
	# Wasserfall drückt das Boot nach unten und schaukelt es
	water.falls = [Vector4(200, 0, 3.0, 1.0)]
	var rb2 := await _spawn(SSBoats.ruderboot(), Vector3(200 + 3.0, 0, 0), 0.0)
	await frames(30)
	var ymin := 0.0
	var roll_max := 0.0
	for i in 120:
		await physics_frame
		water.step(DT)
		ymin = minf(ymin, rb2.global_position.y)
		roll_max = maxf(roll_max, absf(rad_to_deg(rb2.heel)))
	check(rb2.in_fall > 0.3 and ymin < -0.03, "im Wasserfall: fallendes Wasser drückt das Boot hinunter (%.2f m)" % ymin)
	rb2.queue_free()
	water.falls.clear()
	await physics_frame
	# Kielwasser: eine alte Ringwelle schaukelt ein ruhendes Boot
	var kb := await _spawn(SSBoats.kajak(), Vector3(300, 0, 0), 0.0)
	await frames(120)
	var base_y := kb.global_position.y
	for i in 6:
		water.emit_ring(300.0 + 4.0, 0.0 + i * 0.2, 0.12)
	var dev := 0.0
	for i in 200:
		await physics_frame
		water.step(DT)
		dev = maxf(dev, absf(kb.global_position.y - base_y))
	check(dev > 0.02, "Kielwasser eines anderen Boots hebt und senkt das Kajak (%.3f m)" % dev)
	kb.queue_free()
	await physics_frame
	# Anstoßen an eine Wand
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wcs := CollisionShape3D.new()
	var wbs := BoxShape3D.new()
	wbs.size = Vector3(20, 10, 1)
	wcs.shape = wbs
	wall.add_child(wcs)
	stage.add_child(wall)
	wall.global_position = Vector3(400, 0, -14)
	var jb := await _spawn(SSBoats.schlauchboot(), Vector3(400, 0, 0), 0.0)
	jb.in_right = 1.0
	var bumped := false
	for i in 400:
		await physics_frame
		water.step(DT)
		bumped = bumped or jb.events.has("bump")
		jb.events.clear()
	check(bumped and jb.global_position.z > -14.5, "Anstoßen an die Wand: Boot prallt ab, Stoß wird gemeldet")
	jb.queue_free()
	wall.queue_free()
	await physics_frame


# --- Figur --------------------------------------------------------------------------------

func _test_girl() -> void:
	print("Figur")
	var root_p := Vector3(0, 1, 0)
	var target := Vector3(0.3, 0.7, -0.25)
	var el := SSGirl.two_bone(root_p, target, SSGirl.UPPER_ARM, SSGirl.FOREARM, Vector3(1, 1, 1))
	check(absf(el.distance_to(root_p) - SSGirl.UPPER_ARM) < 0.001 and absf(el.distance_to(target) - SSGirl.FOREARM) < 0.002,
		"IK: Ellbogen so, dass Ober- und Unterarm genau passen")
	var far := SSGirl.two_bone(root_p, Vector3(3, 0, 0), SSGirl.UPPER_ARM, SSGirl.FOREARM, Vector3.UP)
	check(far.is_finite() and absf(far.distance_to(root_p) - SSGirl.UPPER_ARM) < 0.001, "IK: unerreichbares Ziel ergibt gestreckten Arm")
	var xf := SSGirl.aim(Vector3.ZERO, Vector3(0, -1, 0), Vector3.FORWARD)
	check(xf.basis.y.is_equal_approx(Vector3.UP), "Glied zeigt mit −y zum Ziel")


# --- Flaschenposten -------------------------------------------------------------------------

func _test_messages() -> void:
	print("Flaschenposten")
	check(SSMessages.count() == 40, "40 Botschaften")
	var long_ok := true
	for i in SSMessages.count():
		long_ok = long_ok and SSMessages.text(i).length() <= 190 and SSMessages.sender(i) != ""
	check(long_ok, "jede Botschaft passt auf die Karte (höchstens 190 Zeichen) und hat einen Absender")
	var m := SSMessages.new()
	var a := m.take_next()
	var b := m.take_next()
	check(a == 0 and b == 1 and m.bottles == 2, "Botschaften kommen der Reihe nach")
	for i in 40:
		m.take_next()
	check(m.found.size() == 40 and m.take_next() == -1 and m.bottles == 43, "nach allen 40: leere Flaschen, weiter gezählt")
	var path := "user://test_schwimmstein.cfg"
	m.distance = 1234.5
	m.boat = 5
	m.reflections = false
	m.save_file(path)
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value("zukunft", "neues_feld", 7)
	cf.save(path)
	var m2 := SSMessages.new()
	m2.load_file(path)
	check(m2.found.size() == 40 and m2.bottles == 43 and m2.boat == 5 and not m2.reflections and absf(m2.distance - 1234.5) < 0.2,
		"Spielstand: Sammlung, Zahl der Flaschen, Boot, Spiegelungen und Strecke gespeichert")
	m2.save_file(path)
	var cf2 := ConfigFile.new()
	cf2.load(path)
	check(int(cf2.get_value("zukunft", "neues_feld", 0)) == 7, "Unbekanntes aus neueren Versionen bleibt erhalten")
	var bad := FileAccess.open(path, FileAccess.WRITE)
	bad.store_string("[sammlung]\ngefunden=[3, 3, 99, -1, \"x\"]\nflaschen=-5\n")
	bad.close()
	var m3 := SSMessages.new()
	m3.load_file(path)
	check(m3.found.size() == 1 and m3.found[0] == 3 and m3.bottles >= 1, "kaputte Einträge werden aussortiert")
	m3.load_file("user://gibt_es_nicht.cfg")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_sounds() -> void:
	print("Klänge")
	var names := ["ss_menu_move", "ss_menu_accept", "ss_menu_back", "ss_paddle", "ss_oar", "ss_splash", "ss_bump",
		"ss_capsize", "ss_upright", "ss_tack", "ss_bottle", "ss_paper", "ss_chime", "ss_water_loop", "ss_rush_loop",
		"ss_outboard_loop", "ss_inboard_loop", "ss_jet_loop", "ss_fan_loop", "ss_pedal_loop", "ss_wind_loop",
		"ss_waterfall_loop", "ss_ambient", "music_schwimmstein"]
	var ok := true
	for n in names:
		ok = ok and ResourceLoader.exists("res://audio/%s.wav" % n)
	check(ok, "alle %d Klänge und die Musik vorhanden" % names.size())
	check(SSAudio.loop_stream("ss_rush_loop") != null and SSAudio.loop_stream("ss_rush_loop").loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"Schleifen laufen nahtlos im Kreis")


# --- Ablauf in der echten Spielszene ---------------------------------------------------------

## Echter Tastendruck: erst ein paar Bilder warten (Menüs sperren das Bild, in dem sie aufgehen).
func _press(action: String) -> void:
	for i in 3:
		await process_frame
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	ev.strength = 1.0
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


func _test_flow() -> void:
	print("Ablauf")
	var scene: PackedScene = load("res://games/schwimmstein/schwimmstein.tscn")
	var game: Node = scene.instantiate()
	game.set("_test_mode", true)
	game.set("seed_v", 2026)
	root.add_child(game)
	var t := 0
	while not game.get("loaded") and t < 2000:
		await process_frame
		t += 1
	check(game.get("loaded") and game.get("state") == game.State.SELECT, "Spiel lädt und zeigt die Bootswahl")
	var w: SSWorld = game.get("world")
	check(w.built.size() >= 6, "Welt um den Startplatz gebaut (%d Räume, %d Dreiecke)" % [w.built.size(), w.triangle_count()])
	var b: SSBoat = game.get("boat")
	check(b != null and b.visual != null and not b.visual.is_physics_interpolated() and not b.girl.is_physics_interpolated(),
		"Bootsoptik und Figur folgen der interpolierten Lage selbst (Interpolation aus)")
	check((game.get("cam") as Node).is_physics_interpolated() == false, "Kamera ohne Physik-Interpolation (wird je Bild gestellt)")
	await _press("sh_down")
	await process_frame
	check(int(game.get("boat_index")) == 1 and (game.get("boat") as SSBoat).def["id"] == "ruderboot", "Bootswahl: runter wechselt sofort das Boot")
	await _press("sh_accept")
	await process_frame
	check(game.get("state") == game.State.PLAY, "A legt ab")
	b = game.get("boat")
	Input.action_press("ss_fwd")
	for i in 240:
		await physics_frame
	Input.action_release("ss_fwd")
	check(b.speed > 0.5, "Stick hoch rudert (%.1f m/s)" % b.speed)
	# Pause mit echtem Tastendruck, Menüpunkte
	await _press("ss_pause")
	check(game.get("state") == game.State.PAUSE and paused, "Start öffnet die Pause (Spiel angehalten)")
	var pm: SSMenu = game.get("pause_menu")
	game.call("_on_pause_chosen", 6)
	check(pm.items[6] == "Spiegelungen: Aus" and not (game.get("msgs") as SSMessages).reflections, "Spiegelungen lassen sich abschalten")
	game.call("_on_pause_chosen", 6)
	game.call("_on_pause_chosen", 5)
	check(game.get("state") == game.State.HELP, "Steuerung öffnet sich")
	await _press("sh_back")
	check(game.get("state") == game.State.PAUSE, "B führt zurück in die Pause")
	game.call("_on_pause_chosen", 4)
	check(game.get("state") == game.State.ALBUM, "Flaschenposten-Album aus der Pause")
	await _press("sh_back")
	check(game.get("state") == game.State.PAUSE, "zurück in die Pause")
	await _press("ss_pause")
	check(game.get("state") == game.State.PLAY and not paused, "Start schließt die Pause")
	# Flaschenpost einsammeln: Boot zur nächsten Flasche setzen
	var bs: SSBottles = game.get("bottles")
	var near := bs.nearest(b.global_position)
	if near < 0:
		w.update(b.global_position, 0.6)
		w.finish_jobs()
		near = bs.nearest(b.global_position)
	check(near >= 0, "in der Nähe treibt mindestens eine Flaschenpost")
	if near >= 0:
		var bp: Vector3 = (bs.bottles[near] as Node3D).position
		b.place(Vector3(bp.x + 0.3, 0.0, bp.z), 0.0)
		for i in 10:
			await process_frame
		check(game.get("state") == game.State.READ and paused and (game.get("msgs") as SSMessages).found.size() == 1,
			"Boot an der Flasche: eingesammelt, Karte mit der ersten Botschaft, Spiel angehalten")
		check(not bs.bottles.has(near) and bs.taken.has(near), "eingesammelte Flasche ist fort")
		for i in 22:
			await process_frame
		await _press("sh_accept")
		check(game.get("state") == game.State.PLAY and not paused, "A schließt die Karte, weiter geht's")
		# Raum entfernen und neu laden: Flasche bleibt fort
		var rid := near
		var room: SSGen.Room = (w.built[rid] as SSWorld.Built).room if w.built.has(rid) else null
		if room != null:
			w._remove(rid)
			w._apply(room, SSRoomBuilder.build(room))
			check(not bs.bottles.has(rid), "nach Neuladen des Raums taucht die Flasche nicht wieder auf")
	await _press("ss_album")
	check(game.get("state") == game.State.ALBUM and paused, "Select öffnet das Album während der Fahrt")
	await _press("sh_back")
	check(game.get("state") == game.State.PLAY and not paused, "B schließt das Album")
	# Aufrichten mit Y
	b.global_transform = Transform3D(Basis(Vector3.BACK, 3.0), b.global_position)
	for i in 160:
		await physics_frame
	check(b.capsized, "gekentertes Boot erkannt")
	await _press("ss_upright")
	for i in 30:
		await physics_frame
	check(not b.capsized and b.global_transform.basis.y.y > 0.85, "Y richtet auf")
	# Neue Welt
	var old_seed := int(game.get("seed_v"))
	game.call("pause")
	game.call("_on_pause_chosen", 3)
	for i in 8:
		await process_frame
	check(int(game.get("seed_v")) != old_seed and game.get("state") == game.State.PLAY and w.built.size() >= 6,
		"Neue Welt: andere Saat, frisch gebaut, Fahrt geht weiter")
	# Nachladen beim Fahren: weit weg setzen, Räume entstehen dort
	var far := (game.get("start_pos") as Vector3) + Vector3(400, 0, 0)
	w.update(far, 0.6)
	w.finish_jobs()
	for i in 6:
		w.update(far, 0.6)
		w.finish_jobs()
	var near_far := 0
	for id: int in w.built:
		var r: SSGen.Room = (w.built[id] as SSWorld.Built).room
		if SSWorld._room_dist(r, Vector2(far.x, far.z)) < 60.0:
			near_far += 1
	check(near_far >= 2 and w.built.size() < 120, "Nachladen: Räume am neuen Ort, ferne Räume entfernt (%d geladen)" % w.built.size())
	# Rechenzeit je Bild beim Fahren durch die Welt (Jetski, Nachladen im Hintergrund)
	game.call("pause")
	game.call("_on_pause_chosen", 2)
	game.call("_on_select_chosen", 5)
	var pu: Array[int] = game.get("process_us")
	pu.clear()
	w.stats["apply_us_max"] = 0
	var jb: SSBoat = game.get("boat")
	game.set("player_input", false)
	jb.in_right = 1.0
	for i in 900:
		jb.in_steer = sin(i * 0.01) * 0.6
		await process_frame
	jb.in_right = 0.0
	game.set("player_input", true)
	pu.sort()
	var pavg := 0
	for v in pu:
		pavg += v
	pavg /= maxi(pu.size(), 1)
	var p99 := pu[int(pu.size() * 0.99)] if pu.size() > 0 else 0
	frame_stats = [pavg, p99, int(w.stats["apply_us_max"]), jb.global_position.distance_to(game.get("start_pos"))]
	check(pavg < 3000, "Rechenzeit je Bild beim Fahren Ø %d µs, 99. Perzentil %d µs, Einhängen eines Raums höchstens %d µs" % [pavg, p99, int(w.stats["apply_us_max"])])
	# Boot wechseln, Hauptmenü
	game.call("pause")
	game.call("_on_pause_chosen", 2)
	check(game.get("state") == game.State.SELECT and not paused, "Boot wechseln → Bootswahl")
	game.call("_on_select_chosen", 7)
	check((game.get("boat") as SSBoat).def["id"] == "segeljolle" and game.get("state") == game.State.PLAY, "Segeljolle gewählt")
	game.call("pause")
	game.call("_on_pause_chosen", 7)
	await process_frame
	await process_frame
	check(not paused and current_scene != null and current_scene.name == "Main", "Zurück zum Hauptmenü (Spiel nicht mehr angehalten)")


# --- Rechenzeit -----------------------------------------------------------------------

func _test_performance() -> void:
	print("Rechenzeit")
	step_times.sort()
	var sum := 0
	for v in step_times:
		sum += v
	var avg := sum / maxi(step_times.size(), 1)
	var p99 := step_times[int(step_times.size() * 0.99)] if step_times.size() > 0 else 0
	print("  Bootsphysik je Schritt: Ø %d µs, 99. Perzentil %d µs (%d Schritte; Budget bei 90 FPS: 11 111 µs)" % [avg, p99, step_times.size()])
	check(avg < 1500 and p99 < 4000, "Bootsphysik bleibt deutlich unter dem Bildbudget")
	if frame_stats.size() == 4:
		print("  Spiel je Bild (ohne Zeichnen): Ø %d µs, 99. Perzentil %d µs; Raum einhängen höchstens %d µs; %.0f m gefahren" % frame_stats)
