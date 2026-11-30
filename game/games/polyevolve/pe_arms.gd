class_name PEArms
extends RefCounted
## Waffen von Poly-evolve: Läufe (Kugeln, Fallen, Einheiten, Raketen, Skimmer), Drohnen-Werfer,
## Minion-Fabrik, Autotürme sowie die Steuerung von Drohnen, Minions und Schutzdrohnen.

const RECOIL := 18.0
const BASE_SPREAD := 2.0          ## Grad, leichte Streuung jeder Kugel
const SPAWN_CYCLE := 2.5          ## Drohnen: Nachladezeit × Faktor je Werfer
const MINION_CYCLE := 4.0
const DRONE_SPEED := 265.0
const TURRET_TURN := 9.0
const SOUND_RANGE := 1100.0

static var _buf: Array[PEObj] = []


## Läufe und Türme eines Panzers für einen Takt.
static func update_tank(w: PEWorld, t: PEObj, dt: float) -> void:
	var barrels: Array = t.cdef["barrels"]
	var rt := w.reload_time(t)
	var want := (t.firing or t.auto_fire) and w.winner == 0 or (t.role == PEObj.R.CLOSER and t.firing)
	var started := want and not t.was_firing
	t.was_firing = want
	for i in barrels.size():
		var b: Dictionary = barrels[i]
		if b["deco"]:
			continue
		var kind: String = b["k"]
		var cycle := rt * float(b["rl"])
		match kind:
			"drone", "auto_drone", "minion", "crasher", "summon":
				t.reload[i] -= dt
				if t.reload[i] <= 0.0:
					if t.drones < w.drone_limit(t):
						_spawn_from(w, t, b, kind)
						t.reload[i] = cycle * (MINION_CYCLE if kind == "minion" else SPAWN_CYCLE)
					else:
						t.reload[i] = 0.15
			"necro":
				pass
			_:
				if started:
					t.reload[i] = maxf(t.reload[i], cycle * float(b["d"]))
				if want:
					t.reload[i] -= dt
					var guard := 0
					while t.reload[i] <= 0.0 and guard < 4:
						_fire(w, t, b, kind)
						t.reload[i] += cycle
						guard += 1
				else:
					t.reload[i] = maxf(t.reload[i] - dt, 0.0)
	if t.turret_angle.size() > 0:
		_turrets(w, t, dt)


static func _muzzle(t: PEObj, b: Dictionary, extra := 0.0) -> Vector2:
	var ang := t.angle + float(b["a"])
	var dir := Vector2.from_angle(ang)
	var side := Vector2(-dir.y, dir.x)
	return t.pos + dir * ((float(b["l"]) + extra) * t.radius) + side * (float(b["y"]) * t.radius)


static func _fire(w: PEWorld, t: PEObj, b: Dictionary, kind: String) -> void:
	var R := t.radius
	var ang := t.angle + float(b["a"])
	var dir := Vector2.from_angle(ang)
	var spread := deg_to_rad(float(b["spr"]) + BASE_SPREAD)
	var sdir := Vector2.from_angle(ang + w.rng.randf_range(-0.5, 0.5) * spread)
	var r := float(b["w"]) * R * 0.5 * float(b["sz"])
	var spd := w.bullet_speed(t) * float(b["spd"])
	var hp := w.bullet_hp(t) * float(b["pen"])
	var dmg := w.bullet_dmg(t) * float(b["dmg"])
	match kind:
		"bullet":
			w.spawn_bullet(t, _muzzle(t, b), sdir, r, spd, hp, dmg, PEWorld.BULLET_LIFE * float(b["life"]))
		"trap":
			var tr := w.spawn_trap(t, _muzzle(t, b, 0.38), sdir, r * 1.15, spd * 0.85, hp * 2.0, dmg)
			tr.spin = w.rng.randf_range(-1.0, 1.0)
		"unit", "auto_unit":
			var d := w.spawn_drone(t, _muzzle(t, b), PEObj.D.UNIT if kind == "unit" else PEObj.D.AUTO_UNIT)
			setup_drone(w, t, d)
			d.vel = sdir * d.speed
			d.angle = sdir.angle()
		"rocket":
			var rk := w.spawn_bullet(t, _muzzle(t, b), sdir, r, spd, hp, dmg, PEWorld.BULLET_LIFE * 1.3, PEObj.B.ROCKET)
			rk.barrel = b
		"skimmer":
			var sk := w.spawn_bullet(t, _muzzle(t, b), sdir, r, spd, hp, dmg, PEWorld.BULLET_LIFE * 1.2, PEObj.B.SKIMMER)
			sk.barrel = b
			sk.spin = 7.0 if w.rng.randf() < 0.5 else -7.0
	if t.role != PEObj.R.DOMINATOR:
		t.vel -= dir * RECOIL * float(b["rec"]) * (r / 10.5 if kind == "bullet" else 1.0) * 0.6
	_sound(w, t, "shot_big" if r > 16.0 else "shot", r)


static func _sound(w: PEWorld, t: PEObj, what: String, extra = null) -> void:
	if w.player == null:
		return
	if t == w.player or (w.player.alive and t.pos.distance_squared_to(w.player.pos) < SOUND_RANGE * SOUND_RANGE):
		w.events.append([what, t, extra])


static func _spawn_from(w: PEWorld, t: PEObj, b: Dictionary, kind: String) -> void:
	var p := _muzzle(t, b, -0.2)
	if kind == "minion":
		var m := w.spawn_minion(t, p)
		var dir := Vector2.from_angle(t.angle + float(b["a"]))
		m.vel = dir * 220.0
		_setup_minion(w, t, m)
		_sound(w, t, "drone")
		return
	var sub := PEObj.D.DRONE
	match kind:
		"auto_drone":
			sub = PEObj.D.AUTO
		"crasher":
			sub = PEObj.D.CRASHER
		"summon":
			sub = PEObj.D.SUMMON
	var d := w.spawn_drone(t, p, sub)
	setup_drone(w, t, d)
	d.vel = Vector2.from_angle(t.angle + float(b["a"])) * d.speed * 0.6
	d.drone_slot = t.drones
	_sound(w, t, "drone")


## Werte einer neuen Drohne nach den Werten des Besitzers.
static func setup_drone(w: PEWorld, t: PEObj, d: PEObj) -> void:
	var R := t.radius if t.role <= PEObj.R.BOT else PEWorld.TANK_R * 1.5
	var spd_f := 1.0 + 0.1 * t.stats[3]
	d.speed = DRONE_SPEED * spd_f
	d.hp = (8.0 + 6.0 * t.stats[4]) * 1.4
	d.dmg = (7.0 + 3.0 * t.stats[5]) * 0.75
	d.radius = R * 0.42
	d.mass = 0.8
	d.life = -1.0
	match d.sub:
		PEObj.D.NECRO:
			d.radius = R * 0.4
			d.hp *= 0.75
			d.speed *= 0.85
		PEObj.D.UNIT, PEObj.D.AUTO_UNIT:
			d.radius = R * 0.3
			d.hp *= 0.45
			d.dmg *= 0.55
			d.speed *= 1.15
			d.life = PEWorld.UNIT_LIFE
		PEObj.D.CRASHER:
			d.radius = 17.0
			d.hp = 30.0
			d.dmg = 9.0
			d.speed = 300.0
			d.color = Color8(240, 120, 220)
		PEObj.D.SUMMON:
			d.radius = 21.0
			d.hp = 30.0
			d.dmg = 8.0
			d.speed = 230.0
			d.color = Color8(255, 228, 107)
	if t.role == PEObj.R.MOTHERSHIP:
		d.radius = 18.0
		d.hp = 40.0
		d.dmg = 12.0
		d.speed = 290.0
	elif t.role == PEObj.R.BOSS and t.cls == "fallen_overlord":
		d.radius = 22.0
		d.hp = 60.0
		d.dmg = 14.0
		d.speed = 300.0
	d.max_hp = d.hp


static func _setup_minion(w: PEWorld, t: PEObj, m: PEObj) -> void:
	m.radius = t.radius * 0.55
	m.hp = (8.0 + 6.0 * t.stats[4]) * 3.0
	m.max_hp = m.hp
	m.dmg = (7.0 + 3.0 * t.stats[5]) * 0.6
	m.speed = DRONE_SPEED * (1.0 + 0.1 * t.stats[3]) * 0.75
	m.reload = PackedFloat32Array([0.4])


# --- Drohnen ----------------------------------------------------------------------------

static func update_drone(w: PEWorld, d: PEObj, dt: float) -> void:
	if d.sub == PEObj.D.PROTECTOR:
		_protector(w, d, dt)
		return
	var o := d.owner
	if o == null or not o.alive:
		d.alive = false
		return
	var mode := 0
	var target_pos := Vector2.ZERO
	var controlled := d.sub == PEObj.D.DRONE or d.sub == PEObj.D.NECRO or d.sub == PEObj.D.UNIT
	if controlled and o.role <= PEObj.R.BOT:
		if (o.firing or o.auto_fire) and w.winner == 0:
			mode = 1
			target_pos = o.cursor
		elif o.special:
			mode = 2
			target_pos = o.cursor
		elif d.sub == PEObj.D.UNIT:
			mode = 3
	else:
		d.seek_t -= dt
		var reach := 750.0 if o.role != PEObj.R.MOTHERSHIP else 1100.0
		if d.seek_t <= 0.0:
			d.seek_t = w.rng.randf_range(0.25, 0.4)
			if o.role == PEObj.R.MOTHERSHIP and d.sub == PEObj.D.DRONE:
				d.target = w.nearest_enemy_tank(o.cursor, d.team, 500.0) if o.firing else null
			else:
				d.target = w.nearest_target(d.pos if d.sub == PEObj.D.AUTO_UNIT else o.pos, d.team, reach, _buf)
		if d.target and d.target.alive and d.target.pos.distance_squared_to(o.pos) < reach * reach * 1.7:
			mode = 1
			target_pos = d.target.pos
		elif d.sub == PEObj.D.AUTO_UNIT:
			mode = 3
		elif o.role == PEObj.R.MOTHERSHIP and o.firing:
			mode = 1
			target_pos = o.cursor
	var desired := Vector2.ZERO
	match mode:
		0:
			var n := maxi(1, o.drones)
			var ang := w.time * 1.1 + TAU * float(d.drone_slot % n) / n
			var ring := o.radius * 2.4 + 18.0
			var spot := o.pos + Vector2.from_angle(ang) * ring
			desired = ((spot - d.pos) * 3.0).limit_length(d.speed * 0.75)
		1:
			desired = (target_pos - d.pos).normalized() * d.speed
		2:
			desired = (d.pos - target_pos).normalized() * d.speed
		3:
			desired = d.vel.normalized() * d.speed
	d.vel = d.vel.lerp(desired, 1.0 - exp(-5.0 * dt))
	if d.vel.length_squared() > 100.0:
		d.angle = d.vel.angle()


static func _protector(w: PEWorld, d: PEObj, dt: float) -> void:
	if d.zone < 0 or d.zone >= w.bases.size():
		d.alive = false
		return
	var area: Rect2 = (w.bases[d.zone]["rect"] as Rect2).grow(120.0)
	d.seek_t -= dt
	if d.seek_t <= 0.0:
		d.seek_t = 0.2
		d.target = null
		var bd := 1e18
		for t in w.tanks:
			if t.alive and t.team != d.team and area.has_point(t.pos) and t.role != PEObj.R.CLOSER:
				var d2 := t.pos.distance_squared_to(d.pos)
				if d2 < bd:
					bd = d2
					d.target = t
		if d.target == null:
			var near := w.nearest_target(d.pos, d.team, 500.0, _buf)
			if near and near.kind != PEObj.K.SHAPE and area.has_point(near.pos):
				d.target = near
	var desired: Vector2
	if d.target and d.target.alive and area.has_point(d.target.pos):
		desired = (d.target.pos - d.pos).normalized() * d.speed
	else:
		var ang := w.time * 0.8 + d.id
		var spot := d.home + Vector2.from_angle(ang) * 160.0
		desired = ((spot - d.pos) * 2.0).limit_length(d.speed * 0.5)
	d.vel = d.vel.lerp(desired, 1.0 - exp(-6.0 * dt))
	if d.vel.length_squared() > 100.0:
		d.angle = d.vel.angle()


# --- Minions (Factory) -----------------------------------------------------------------

static func update_minion(w: PEWorld, m: PEObj, dt: float) -> void:
	var o := m.owner
	if o == null or not o.alive:
		m.alive = false
		return
	var attack := (o.firing or o.auto_fire) and w.winner == 0
	var goal := o.cursor if attack else o.pos
	var to := goal - m.pos
	var dist := to.length()
	var keep := 90.0 if attack else o.radius * 3.0
	var desired := Vector2.ZERO
	if dist > 1.0:
		desired = to / dist * m.speed * clampf((dist - keep) / 160.0, -0.6, 1.0)
	if o.special:
		desired = (m.pos - o.cursor).normalized() * m.speed
	m.vel = m.vel.lerp(desired, 1.0 - exp(-4.0 * dt))
	m.seek_t -= dt
	if m.seek_t <= 0.0:
		m.seek_t = w.rng.randf_range(0.25, 0.4)
		m.target = w.nearest_target(m.pos, m.team, 520.0, _buf)
	var aim_dir := m.vel.normalized() if m.vel.length_squared() > 100.0 else Vector2.from_angle(m.angle)
	var has_target := m.target != null and m.target.alive
	if has_target:
		aim_dir = (m.target.pos - m.pos).normalized()
	m.angle = lerp_angle(m.angle, aim_dir.angle(), 1.0 - exp(-10.0 * dt))
	m.reload[0] -= dt
	if has_target and m.reload[0] <= 0.0:
		m.reload[0] = w.reload_time(o) * 1.4
		var dir := Vector2.from_angle(m.angle)
		var r := m.radius * 0.84 * 0.5
		w.spawn_bullet(o, m.pos + dir * m.radius * 1.7, dir, r, w.bullet_speed(o) * 0.9,
			w.bullet_hp(o) * 0.6, w.bullet_dmg(o) * 0.55, PEWorld.BULLET_LIFE * 0.8)
		m.vel -= dir * 20.0


# --- Autotürme ---------------------------------------------------------------------------

static func turret_pos(t: PEObj, i: int) -> Vector2:
	var td: Dictionary = t.cdef["turrets"][i]
	if float(td["r"]) <= 0.0:
		return t.pos
	return t.pos + Vector2.from_angle(t.angle + float(td["a"])) * float(td["r"]) * t.radius


static func _turrets(w: PEWorld, t: PEObj, dt: float) -> void:
	var tds: Array = t.cdef["turrets"]
	t.seek_t -= dt
	if t.seek_t <= 0.0:
		t.seek_t = w.rng.randf_range(0.18, 0.28)
		t.target = w.nearest_target(t.pos, t.team, float(tds[0]["range"]), _buf) if w.winner == 0 else null
	var manual := t.role == PEObj.R.PLAYER and t.firing
	var tgt := t.target
	var rt := w.reload_time(t)
	for i in tds.size():
		var td: Dictionary = tds[i]
		var p := turret_pos(t, i)
		var want := t.turret_angle[i]
		var active := false
		if manual:
			want = (t.cursor - p).angle()
			active = true
		elif tgt and tgt.alive:
			var lead := tgt.pos + tgt.vel * clampf(p.distance_to(tgt.pos) / (w.bullet_speed(t) * float(td["spd"])), 0.0, 1.2)
			want = (lead - p).angle()
			active = true
		else:
			want = t.angle + float(td["a"])
		t.turret_angle[i] = rotate_toward(t.turret_angle[i], want, TURRET_TURN * dt)
		t.turret_reload[i] -= dt
		if active and t.turret_reload[i] <= 0.0 and absf(angle_difference(t.turret_angle[i], want)) < 0.25:
			t.turret_reload[i] = rt * float(td["rl"])
			var dir := Vector2.from_angle(t.turret_angle[i])
			var R := t.radius
			var r := float(td["w"]) * R * 0.5
			w.spawn_bullet(t, p + dir * float(td["l"]) * R, dir, r, w.bullet_speed(t) * float(td["spd"]),
				w.bullet_hp(t) * float(td["pen"]), w.bullet_dmg(t) * float(td["dmg"]), PEWorld.BULLET_LIFE)
			_sound(w, t, "shot", r)


# --- Raketen und Skimmer -----------------------------------------------------------------

static func update_special_bullet(w: PEWorld, o: PEObj, dt: float) -> void:
	var t := o.owner
	if t == null:
		return
	var dir := o.vel.normalized()
	o.sub_t -= dt
	if o.sub == PEObj.B.ROCKET:
		# Beschleunigt und stößt hinten kleine Kugeln aus
		var top := w.bullet_speed(t) * 1.7
		o.speed = minf(top, o.speed + top * 1.4 * dt)
		o.vel = dir * o.speed
		o.angle = dir.angle()
		if o.sub_t <= 0.0:
			o.sub_t = 0.07
			var back := -dir.rotated(w.rng.randf_range(-0.35, 0.35))
			w.spawn_bullet(t, o.pos + back * o.radius, back, o.radius * 0.38, w.bullet_speed(t) * 0.6,
				w.bullet_hp(t) * 0.3, w.bullet_dmg(t) * 0.25, 0.45)
	else:
		# Skimmer: dreht sich und schießt zu beiden Seiten
		o.angle += o.spin * dt
		if o.sub_t <= 0.0:
			o.sub_t = 0.16
			for s in [1.0, -1.0]:
				var side := Vector2.from_angle(o.angle + PI * 0.5 * s)
				w.spawn_bullet(t, o.pos + side * o.radius, side, o.radius * 0.42, w.bullet_speed(t) * 0.8,
					w.bullet_hp(t) * 0.45, w.bullet_dmg(t) * 0.35, 0.9)
