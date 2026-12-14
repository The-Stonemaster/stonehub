class_name SKAI
extends RefCounted
## KI-Fahrer: folgt der Ideallinie mit eigener Spur, bremst vor engen Kurven, driftet in langen Kurven und
## lädt den Mini-Turbo durch Gegenlenken, weicht Fallen und der Felslawine aus, nutzt Items nach Lage,
## macht Raketenstarts. Gummiband: holt auf, wenn der Spieler weit vorn ist (je Klasse stärker).

var k: SKKart
var race: SKRace
var skill := 1.0
var lane := 0.0
var rubber := 1.0
var mt_skill := 0.5
var aggr := 0.5
var rocket := 0.5
var _item_t := 0.0
var _item_wait := 1.0
var _hold := false
var _drift_hold := 0.0
var _wiggle := 0.0
var _avoid := 0.0
var _stuck := 0.0
var _reverse := 0.0
var _noise := 0.0
var _rng := RandomNumberGenerator.new()


func _init(kart: SKKart, r: SKRace, class_skill: float, seed_v: int) -> void:
	k = kart
	race = r
	skill = class_skill
	_rng.seed = 7919 * (seed_v + 1) + r.rng.seed
	lane = _rng.randf_range(-2.2, 2.2)
	mt_skill = clampf(_rng.randf_range(0.25, 0.85) * (0.6 + 0.4 * class_skill), 0.0, 1.0)
	aggr = _rng.randf_range(0.3, 0.9)
	rocket = _rng.randf_range(0.2, 0.8) * class_skill
	_item_wait = _rng.randf_range(0.6, 2.5)


func think_countdown(cd: float) -> void:
	# Raketenstart-Versuch: Gas genau im Fenster, sonst kurz vor LOS
	var press_at := 0.85 if rocket >= 0.45 else 0.25
	k.in_gas = cd <= press_at
	k.in_steer = 0.0


func think(dt: float) -> void:
	var m := race.track.main()
	var tr := race.track
	_rubber_band()
	if k.respawn_t > 0.0 or k.bullet_t > 0.0 or k.tow_t > 0.0:
		k.in_drift = false
		k.in_gas = true
		return
	var s := k.main_s
	var spd := maxf(k.speed, 0.0)
	# Spurwahl: Ideallinie + eigene Spur + Ausweichen
	_avoid_tick(dt, m, s)
	var look := 7.0 + spd * 0.42
	var s_t := m.wrap_s(s + look)
	var kt := int(s_t / m.step) % m.n
	var hw := m.hw[kt]
	# offene Ränder (Absturz): mehr Abstand halten
	var lo := -m.edge_l[kt] + (3.4 if m.wall_l[kt] == 0 else 1.4)
	var hi := m.edge_r[kt] - (3.4 if m.wall_r[kt] == 0 else 1.4)
	var lane_k := 0.45 if (m.wall_l[kt] != 0 and m.wall_r[kt] != 0) else 0.2
	var line_d := clampf(tr.line[kt] * 0.9 + lane * lane_k + _avoid, maxf(lo, -hw * 0.85), minf(hi, hw * 0.85))
	var target := m.point(s_t, line_d)
	var to := target - k.pos
	var r := k.right()
	var ang := atan2(to.dot(r), to.dot(k.fwd))
	if k.ink_t > 0.0:
		_noise = lerpf(_noise, _rng.randf_range(-0.6, 0.6), dt * 3.0)
		ang += _noise * 0.4
	var steer := clampf(ang * 2.4, -1.0, 1.0)
	# Tempo: Kurvengrenze der Strecke
	var kk := int(m.wrap_s(s) / m.step) % m.n
	var lim := tr.line_speed[kk] * (1.05 + 0.15 * skill)
	k.in_gas = spd < lim
	k.in_brake = spd > lim * 1.35 and spd > 14.0
	# festgefahren?
	if spd < 2.0 and k.state == SKKart.St.NONE and race.time > 3.0:
		_stuck += dt
	else:
		_stuck = maxf(0.0, _stuck - dt)
	if _stuck > 1.6:
		_reverse = 1.0
		_stuck = 0.0
	if _reverse > 0.0:
		_reverse -= dt
		k.in_gas = false
		k.in_brake = true
		steer = -steer
	_drift(dt, m, s, steer, spd)
	# Notbremse am offenen Rand: Drift lösen, zur Mitte lenken
	if k.hit.ok and k.hit.path == 0 and k.hit.wall == 0:
		var margin := k.hit.edge - absf(k.hit.d)
		if margin < 2.6:
			k.in_drift = false
			k.in_steer = clampf(k.in_steer - signf(k.hit.d) * (2.6 - margin) * 0.9, -1.0, 1.0)
			if margin < 1.4:
				k.in_gas = false
	_items(dt, m)


func _drift(dt: float, m: SKPath, s: float, steer: float, spd: float) -> void:
	# Krümmung in den nächsten 8–35 m
	var kap := 0.0
	for o in [8.0, 16.0, 24.0, 32.0]:
		kap += m.kappa_at(m.wrap_s(s + o))
	kap /= 4.0
	var radius := 1.0 / maxf(absf(kap), 0.0001)
	var dir := 1 if kap > 0.0 else -1
	if k.drift_dir == 0:
		k.in_steer = steer
		var kt := int(m.wrap_s(s + 12.0) / m.step) % m.n
		var outer_open := (m.wall_r[kt] == 0) if dir > 0 else (m.wall_l[kt] == 0)
		var want := radius < 55.0 and radius > 12.0 and spd > 15.0 and k.on_ground and k.controllable() and absf(steer) > 0.15 \
			and (not outer_open or skill > 0.95 and mt_skill > 0.6)
		if want and _drift_hold <= 0.0 and _rng.randf() < 0.08 + 0.25 * skill:
			k.in_drift = true
			k.in_steer = float(dir)
			_drift_hold = 0.6
			_wiggle = 0.0
		else:
			k.in_drift = false
		_drift_hold = maxf(0.0, _drift_hold - dt)
		return
	# im Drift: Linie halten (nötige Drehrate in Gegenlenk-Anteil umrechnen), zum Laden gegenlenken
	_drift_hold += dt
	var turn := float(k.st["turn"])
	var hi_f := 1.12 - 0.32 * clampf(spd / maxf(k.vmax, 1.0), 0.0, 1.3)
	var w_need := steer * turn * hi_f * float(k.drift_dir)
	var base_w := turn * float(k.st["drift"]) * 1.05
	var rel := clampf((w_need / maxf(base_w, 0.01) - 0.68) / 0.42, -1.0, 1.0)
	var open_edge := k.hit.wall == 0 and (k.hit.edge - absf(k.hit.d)) < 5.0
	if mt_skill > 0.35 and k.sparks < 2 and not open_edge:
		# Gegenlenken: abwechselnd sicher über beide Schwellen (in die Kurve > 0,35, gegen < −0,2)
		_wiggle += dt
		var phase := fmod(_wiggle, 0.34) < 0.17
		rel = maxf(rel + 0.5, 0.45) if phase else minf(rel - 0.5, -0.3)
		rel = clampf(rel, -1.0, 1.0)
	k.in_steer = rel * k.drift_dir
	var ending := radius > 70.0 or signf(kap) != float(k.drift_dir)
	if (ending and _drift_hold > 0.5) or _drift_hold > 3.2 or (k.sparks >= 2 and radius > 45.0):
		k.in_drift = false
		_drift_hold = 0.0


func _avoid_tick(dt: float, m: SKPath, s: float) -> void:
	var want := 0.0
	for o in race.objs:
		if not o.alive or o.owner == k and o.state != "drop":
			continue
		if o.kind == "lawine":
			var d_ahead := o.prog - k.progress
			if d_ahead > 0.0 and d_ahead < 90.0:
				want = -signf(o.d) * 5.0
			continue
		if not (SKItems.TRAPS.has(o.kind) or o.kind == "bombe") or o.state == "held" or o.state == "trail":
			continue
		var rel := o.pos - k.pos
		var along := rel.dot(k.fwd)
		if along < 2.0 or along > 26.0:
			continue
		var lat := rel.dot(k.right())
		if absf(lat) < 2.4:
			want = -signf(lat) * 3.2 if absf(lat) > 0.2 else 3.2
	_avoid = lerpf(_avoid, want, clampf(dt * 3.0, 0.0, 1.0))


func _rubber_band() -> void:
	var cd := SKDefs.class_def(race.class_id)
	var base := float(cd["ai"])
	var p := race.player
	if p == null or p.finished:
		rubber = base
		return
	var diff := p.progress - k.progress
	var strength := float(cd["rubber"])
	var up := clampf((diff - 20.0) / 350.0, 0.0, 0.08) * strength
	var down := clampf((-diff - 60.0) / 500.0, 0.0, 0.06)
	rubber = base * (1.0 + up - down)


# --- Items -------------------------------------------------------------------------------------

func _items(dt: float, m: SKPath) -> void:
	k.in_dir = 0
	if k.active_item != "":
		_use_active(dt)
		return
	if not k.held.is_empty():
		_use_held(dt)
		return
	if k.item == "" or k.roulette_t > 0.0:
		k.in_item = false
		_item_t = 0.0
		return
	_item_t += dt
	var it := k.item
	var press := false
	match it:
		"banane", "falle", "riesenbanane", "bombe", "ei", "gruen", "rot", "muenzstein":
			# als Schild hinterherziehen, werfen wenn sinnvoll
			if not _hold and _item_t > 0.4:
				k.in_item = true
				_hold = true
				return
		"banane3", "bananen5", "gruen3", "rot3":
			press = _item_t > 0.5
		"pilz", "pilz3", "goldpilz":
			press = _item_t > _item_wait and (_straight(m) or not k.hit.road)
		"stern", "kugel", "schlepp", "riesenpilz", "blitz", "tinte", "stachel", "tausch", "lawine", "sturm", "besen", "beben", "wolke":
			press = _item_t > _item_wait * (1.0 if k.place > 1 else 3.0)
		"horn":
			press = _threat_near(8.0) or _item_t > 12.0
		"funken":
			press = k.drift_dir != 0
		"kies":
			press = _kart_behind(30.0) or _item_t > 10.0
		"feder":
			press = _item_t > _item_wait * 2.0
		_:
			press = _item_t > _item_wait
	k.in_item = press and not k.item_was


func _use_held(dt: float) -> void:
	_item_t += dt
	if _hold:
		# Taste gehalten: loslassen = werfen
		var o: SKItems.Obj = k.held[0]
		var fire := false
		match o.kind:
			"gruen", "rot", "ei", "muenzstein":
				fire = _target_ahead(o.kind == "gruen" or o.kind == "muenzstein") or _item_t > 6.0 + aggr * 4.0
				if _kart_behind(9.0) and _item_t > 1.0 and _rng.randf() < 0.01:
					k.in_dir = -1
					fire = true
			"bombe":
				fire = _target_ahead(false) or _item_t > 5.0
			_:
				fire = _kart_behind(7.0) or _item_t > 5.0 + aggr * 6.0
		k.in_item = not fire
		if fire:
			_hold = false
			_item_t = 0.0
		return
	# kreisende oder hängende Objekte einzeln abgeben
	var first: SKItems.Obj = k.held[0]
	var go := false
	if first.state == "orbit":
		go = _target_ahead(first.kind == "gruen") and _item_t > 0.6
	else:
		go = _kart_behind(8.0) and _item_t > 0.8
		if _item_t > 9.0:
			go = true
	k.in_item = go and not k.item_was
	if go:
		_item_t = 0.0


func _use_active(dt: float) -> void:
	_item_t += dt
	var press := false
	match k.active_item:
		"goldpilz":
			press = _item_t > 0.9
		"glut", "frost", "hammer", "bumerang", "sieben", "acht":
			press = _item_t > 0.7 and (_target_ahead(false) or _item_t > 2.5)
		"schweif":
			press = _kart_side(3.0) or _threat_near(4.0)
	k.in_item = press and not k.item_was
	if press:
		_item_t = 0.0


func _straight(m: SKPath) -> bool:
	var s := k.main_s
	for o in [10.0, 25.0, 40.0]:
		if absf(m.kappa_at(m.wrap_s(s + o))) > 1.0 / 90.0:
			return false
	return true


func _target_ahead(narrow: bool) -> bool:
	for o in race.karts:
		if o == k or o.respawn_t > 0.0:
			continue
		var rel := o.pos - k.pos
		var along := rel.dot(k.fwd)
		if along < 3.0 or along > (30.0 if narrow else 90.0):
			continue
		if narrow and absf(rel.dot(k.right())) > 2.5:
			continue
		if not narrow and o.place != k.place - 1:
			continue
		return true
	return false


func _kart_behind(dist: float) -> bool:
	for o in race.karts:
		if o == k:
			continue
		var rel := o.pos - k.pos
		var along := rel.dot(k.fwd)
		if along < -1.0 and along > -dist and absf(rel.dot(k.right())) < 3.0:
			return true
	return false


func _kart_side(dist: float) -> bool:
	for o in race.karts:
		if o != k and o.pos.distance_to(k.pos) < dist:
			return true
	return false


func _threat_near(dist: float) -> bool:
	for o in race.objs:
		if o.alive and o.owner != k and o.pos.distance_to(k.pos) < dist and (o.kind == "stachel" or SKItems.SHOTS.has(o.kind)):
			return true
	return false
