class_name PEBot
extends RefCounted
## Computergesteuerte Panzer: Bots (gemischte Stärke wie auf einem vollen Server), Bosse,
## Dominatoren, Mutterschiffe und Arena-Schließer.
##
## Bots denken in Abständen (stärkere öfter) und steuern dazwischen gleichmäßig weiter:
## Farmen (beste Form in Sicht), Angreifen (Lieblingsabstand je Stil, seitlich ausweichen),
## Fliehen (wenig Leben oder viel stärkerer Gegner), Kugeln ausweichen (nur geschickte Bots).

const STYLE_WEIGHTS := {"bullet": 40, "sniper": 14, "drone": 18, "trap": 10, "smasher": 8, "rammer": 10}
const PATHS := {
	"bullet": [["twin", "triple_shot", "triplet"], ["twin", "triple_shot", "penta_shot"],
		["twin", "triple_shot", "spread_shot"], ["twin", "quad_tank", "octo_tank"], ["twin", "twin_flank", "triple_twin"],
		["machine_gun", "gunner", "streamliner"], ["machine_gun", "gunner", "auto_gunner"],
		["machine_gun", "destroyer", "annihilator"], ["machine_gun", "destroyer", "hybrid"],
		["machine_gun", "destroyer", "skimmer"], ["machine_gun", "destroyer", "rocketeer"], ["machine_gun", "sprayer"],
		["flank_guard", "quad_tank", "auto_5"], ["flank_guard", "auto_3", "auto_5"], ["flank_guard", "auto_3", "auto_gunner"]],
	"sniper": [["sniper", "assassin", "ranger"], ["sniper", "assassin", "stalker"], ["sniper", "hunter", "predator"],
		["sniper", "hunter", "streamliner"]],
	"drone": [["sniper", "overseer", "overlord"], ["sniper", "overseer", "necromancer"], ["sniper", "overseer", "manager"],
		["sniper", "overseer", "factory"], ["sniper", "overseer", "battleship"], ["twin", "twin_flank", "battleship"]],
	"trap": [["sniper", "trapper", "tri_trapper"], ["sniper", "trapper", "mega_trapper"],
		["sniper", "trapper", "auto_trapper"], ["sniper", "trapper", "gunner_trapper"], ["sniper", "trapper", "overtrapper"]],
	"smasher": [["smasher", "spike"], ["smasher", "landmine"], ["smasher", "auto_smasher"]],
	"rammer": [["flank_guard", "tri_angle", "booster"], ["flank_guard", "tri_angle", "fighter"]],
}
## Wertziele je Stil: [Wert, Punkte], Summe 33
const BUILDS := {
	"bullet": [[4, 7], [5, 7], [6, 7], [3, 5], [7, 3], [1, 3], [0, 1]],
	"sniper": [[3, 7], [4, 7], [5, 7], [6, 7], [7, 5]],
	"drone": [[3, 7], [4, 7], [5, 7], [6, 6], [7, 4], [1, 2]],
	"trap": [[4, 7], [5, 7], [6, 7], [1, 5], [0, 3], [3, 3], [7, 1]],
	"smasher": [[2, 10], [1, 10], [0, 10], [7, 3]],
	"rammer": [[2, 7], [1, 7], [0, 7], [7, 7], [6, 5]],
}

static var _buf: Array[PEObj] = []
static var _route_tick := -1
static var _routes_left := 0


# --- Neuer Bot -------------------------------------------------------------------------------

static func init_bot(w: PEWorld, t: PEObj, initial: bool) -> void:
	var r := w.rng.randf()
	if r < 0.35:
		t.skill = w.rng.randf_range(0.15, 0.4)
	elif r < 0.8:
		t.skill = w.rng.randf_range(0.4, 0.75)
	else:
		t.skill = w.rng.randf_range(0.75, 1.0)
	t.aggro = w.rng.randf_range(0.15, 1.0)
	t.style = _pick_style(w)
	var options: Array = PATHS[t.style]
	t.path.clear()
	for c: String in options[w.rng.randi_range(0, options.size() - 1)]:
		t.path.append(c)
	t.build = _make_build(w, t.style, t.skill)
	t.strafe = 1.0 if w.rng.randf() < 0.5 else -1.0
	t.think_t = w.rng.randf() * 0.3
	t.target = null
	t.flee = false
	t.route = PackedVector2Array()
	t.goal = t.pos
	t.duty = 0
	if w.mode == PEWorld.Mode.DOMINATION:
		t.duty = 1 if w.rng.randf() < 0.55 else 0
	elif w.mode == PEWorld.Mode.MOTHERSHIP:
		var d := w.rng.randf()
		t.duty = 1 if d < 0.4 else (2 if d < 0.75 else 0)
	if initial:
		var q := w.rng.randf()
		var lv := 1
		if q < 0.3:
			lv = w.rng.randi_range(1, 14)
		elif q < 0.65:
			lv = w.rng.randi_range(15, 29)
		else:
			lv = w.rng.randi_range(30, 45)
		w.set_level(t, lv)
		if lv < PETanks.MAX_LEVEL:
			var gap := PETanks.score_for_level(lv + 1) - PETanks.score_for_level(lv)
			t.score = PETanks.score_for_level(lv) + w.rng.randf() * gap * 0.9
		t.hp = t.max_hp
	for i in 3:
		_evolve(w, t)
	_spend(w, t)


static func _pick_style(w: PEWorld) -> String:
	var total := 0
	for k: String in STYLE_WEIGHTS:
		total += int(STYLE_WEIGHTS[k])
	var x := w.rng.randi_range(0, total - 1)
	for k: String in STYLE_WEIGHTS:
		x -= int(STYLE_WEIGHTS[k])
		if x < 0:
			return k
	return "bullet"


static func _make_build(w: PEWorld, style: String, skill: float) -> PackedInt32Array:
	var targets: Array = BUILDS[style]
	var have := [0, 0, 0, 0, 0, 0, 0, 0]
	var out := PackedInt32Array()
	for k in 33:
		var best := -1
		var best_r := 9.0
		for e: Array in targets:
			var s: int = e[0]
			var n: int = e[1]
			if have[s] >= n:
				continue
			var ratio := float(have[s]) / n + w.rng.randf() * 0.2
			if ratio < best_r:
				best_r = ratio
				best = s
		if best < 0 or w.rng.randf() > 0.25 + skill * 0.8:
			best = w.rng.randi_range(0, 7)
		have[best] += 1
		out.append(best)
	return out


static func _spend(w: PEWorld, t: PEObj) -> void:
	var guard := 0
	while t.points > 0 and guard < 40:
		guard += 1
		var spent := 0
		for v in t.stats:
			spent += v
		var done := false
		for i in range(mini(spent, t.build.size() - 1), t.build.size()):
			if w.add_stat(t, t.build[i]):
				done = true
				break
		if not done:
			for i in t.build.size():
				if w.add_stat(t, t.build[i]):
					done = true
					break
		if not done:
			for s in PETanks.STAT_COUNT:
				if w.add_stat(t, s):
					done = true
					break
		if not done:
			break


static func _evolve(w: PEWorld, t: PEObj) -> void:
	var opts := PETanks.upgrades(t.cls, t.level)
	if opts.is_empty():
		return
	var idx := t.path.find(t.cls)
	var next := t.path[idx + 1] if idx + 1 < t.path.size() else ""
	if next != "" and next in opts:
		w.upgrade(t, next)
	elif next != "" and next in PETanks.children(t.cls):
		return  # wartet auf das nötige Level (Smasher ab 30, Sprayer ab 45)
	else:
		w.upgrade(t, str(opts[w.rng.randi_range(0, opts.size() - 1)]))


# --- Steuerung ---------------------------------------------------------------------------

static func control(w: PEWorld, t: PEObj, dt: float) -> void:
	match t.role:
		PEObj.R.BOT:
			_bot(w, t, dt)
		PEObj.R.BOSS:
			_boss(w, t, dt)
		PEObj.R.DOMINATOR:
			_dominator(w, t, dt)
		PEObj.R.MOTHERSHIP:
			_mothership(w, t, dt)
		PEObj.R.CLOSER:
			_closer(w, t, dt)


static func archetype(t: PEObj) -> String:
	if PETanks.is_smasher(t.cls):
		return "smasher"
	var d: Dictionary = t.cdef
	if int(d.get("drones", 0)) > 0 and str(d.get("labels", "")) != "trap" and t.cls != "hybrid":
		return "drone"
	if t.cls == "battleship":
		return "drone"
	if str(d.get("labels", "")) == "trap":
		return "trap"
	if float(d.get("fov", 1.0)) >= 1.2 or t.cls == "sniper":
		return "sniper"
	return "bullet"


static func _pref_range(t: PEObj, tgt: PEObj) -> float:
	if tgt.kind == PEObj.K.SHAPE:
		match t.arch:
			"smasher":
				return 0.0
			"drone":
				return 300.0
		return 260.0 + t.radius
	match t.arch:
		"smasher":
			return 0.0
		"sniper":
			return 720.0
		"drone":
			return 480.0
		"trap":
			return 330.0
	return 430.0 + t.radius


static func _bot(w: PEWorld, t: PEObj, dt: float) -> void:
	if t.points > 0:
		_spend(w, t)
	if (w.tick + t.id) % 45 == 0:
		_evolve(w, t)
	t.think_t -= dt
	if t.think_t <= 0.0:
		t.think_t = 0.12 + (1.0 - t.skill) * 0.28 + w.rng.randf() * 0.05
		t.arch = archetype(t)
		_think(w, t)
	# Lenken mit halbem Takt (45 Hz), gestaffelt
	if (w.tick + t.id) % 2 == 0:
		_steer(w, t, dt * 2.0)


static func _think(w: PEWorld, t: PEObj) -> void:
	var view := w.view_width(t) * 0.55
	var hp_ratio := t.hp / t.max_hp
	var enemy: PEObj = null
	var enemy_d := 1e9
	var threat: PEObj = null
	var threat_v := -1e9
	for o in w.tanks:
		if not o.alive or o.team == t.team or o.alpha < 0.3:
			continue
		var d := o.pos.distance_to(t.pos)
		if d > view:
			continue
		if o.role == PEObj.R.CLOSER:
			threat = o
			threat_v = 99.0
			continue
		var lvl := float(o.level)
		if o.role == PEObj.R.BOSS:
			lvl += 25.0
		elif o.role == PEObj.R.DOMINATOR or o.role == PEObj.R.MOTHERSHIP:
			if t.duty == 0 and d > 700.0:
				continue
			lvl += 10.0
		var danger := (lvl - t.level) * 0.06 + (o.hp / o.max_hp - hp_ratio) * 0.6 - d / view * 0.3
		if danger > threat_v:
			threat_v = danger
			threat = o
		if d < enemy_d and o.shield <= 0.0:
			enemy_d = d
			enemy = o
	var flee := hp_ratio < 0.28 + 0.1 * t.skill and enemy != null and enemy_d < view * 0.8
	if threat and threat_v > 1.0 - 0.35 * t.skill and threat.pos.distance_to(t.pos) < view * 0.7:
		flee = true
	if threat and threat.role == PEObj.R.CLOSER:
		flee = true
	t.flee = flee
	if flee:
		var from := threat if threat else enemy
		t.target = from
		var away := (t.pos - from.pos).normalized()
		var home := _home(w, t)
		if home != Vector2.INF:
			away = (away + (home - t.pos).normalized() * 0.8).normalized()
		t.goal = t.pos + away * 700.0
	elif enemy and _wants_fight(t, enemy, enemy_d):
		t.target = enemy
		t.goal = enemy.pos
	else:
		t.target = _objective(w, t)
		if t.target == null:
			t.target = _best_shape(w, t, minf(view, 900.0))
		if t.target:
			t.goal = t.target.pos
		else:
			t.wander_t -= 1.0
			if t.wander_t <= 0.0 or t.pos.distance_to(t.goal) < 220.0:
				t.wander_t = 12.0
				t.goal = _wander_point(w, t)
	_dodge(w, t)
	t.aim_err = w.rng.randf_range(-1.0, 1.0) * (1.0 - t.skill) * 0.22


## Angreifen oder lieber weiter farmen? Nahe Gegner immer, sonst nach Angriffslust und Stärke.
static func _wants_fight(t: PEObj, e: PEObj, d: float) -> bool:
	if e.role > PEObj.R.BOT:
		return t.duty != 0 or d < 400.0
	if d < 260.0 + t.radius:
		return true
	if e.level > t.level + 6 and t.skill < 0.6:
		return false
	# Kleine Panzer sind kaum Beute: nur angriffslustige Bots jagen sie gezielt
	var chase := t.aggro
	if e.level < 15:
		chase *= 0.45
	return chase > 0.5 or (chase > 0.3 and d < 600.0)


static func _home(w: PEWorld, t: PEObj) -> Vector2:
	for b in w.bases:
		if int(b["team"]) == t.team:
			return (b["rect"] as Rect2).get_center()
	for m in w.motherships:
		if m.team == t.team and m.alive:
			return m.pos
	return Vector2.INF


static func _wander_point(w: PEWorld, t: PEObj) -> Vector2:
	for attempt in 10:
		var p := Vector2(w.rng.randf_range(300, w.size.x - 300), w.rng.randf_range(300, w.size.y - 300))
		var base := w.team_of_point(p)
		if base != 0 and base != t.team:
			continue
		if w.has_nest and t.level < 25 and w.nest.grow(200).has_point(p):
			continue
		if w.maze and w.maze.blocked_circle(p, 80):
			continue
		return p
	return w.size / 2.0


## Modusziele: Dominatoren erobern, Mutterschiff angreifen oder verteidigen.
static func _objective(w: PEWorld, t: PEObj) -> PEObj:
	if t.duty == 0 or t.level < 15:
		return null
	if w.mode == PEWorld.Mode.DOMINATION:
		var best: PEObj = null
		var bd := 1e18
		for d in w.dominators:
			if d.alive and d.team != t.team:
				var d2 := d.pos.distance_squared_to(t.pos)
				if d2 < bd:
					bd = d2
					best = d
		return best
	if w.mode == PEWorld.Mode.MOTHERSHIP:
		for m in w.motherships:
			if not m.alive:
				continue
			if t.duty == 1 and m.team != t.team:
				return m
			if t.duty == 2 and m.team == t.team:
				var e := w.nearest_enemy_tank(m.pos, t.team, 1100.0, false)
				if e:
					return e
				t.goal = m.pos + Vector2.from_angle(t.id) * 450.0
				return null
	return null


static func _best_shape(w: PEWorld, t: PEObj, r: float) -> PEObj:
	w.query(t.pos, r, _buf)
	var best: PEObj = null
	var best_s := 0.0
	var necro := t.cls == "necromancer"
	for o in _buf:
		if o.kind != PEObj.K.SHAPE or not o.alive:
			continue
		var xp := float(o.xp_value)
		match o.sub:
			PEObj.S.ALPHA:
				if t.level < 33 or t.skill < 0.45:
					continue
				xp *= 0.25
			PEObj.S.CRASHER_S, PEObj.S.CRASHER_L:
				xp = 60.0
			PEObj.S.SQUARE:
				if necro:
					xp = 80.0
		if o.region == 1 and t.level < 25 and o.sub < PEObj.S.CRASHER_S:
			continue
		var s := xp / (o.pos.distance_to(t.pos) + 250.0)
		if s > best_s:
			best_s = s
			best = o
	return best


## Geschickte Bots weichen Kugeln aus, die auf sie zufliegen.
static func _dodge(w: PEWorld, t: PEObj) -> void:
	t.dodge = Vector2.ZERO
	if t.skill < 0.45:
		return
	w.query(t.pos, 330.0, _buf)
	for o in _buf:
		if o.kind != PEObj.K.BULLET or o.team == t.team:
			continue
		var rel := t.pos - o.pos
		var v := o.vel
		var vv := v.length_squared()
		if vv < 1.0 or rel.dot(v) <= 0.0:
			continue
		var along := rel.dot(v) / vv
		var closest := rel - v * along
		var miss := closest.length()
		if miss < t.radius + o.radius + 30.0 and along < 0.8:
			var side := closest.normalized() if miss > 0.1 else Vector2(-v.y, v.x).normalized()
			t.dodge += side * (1.0 - miss / (t.radius + o.radius + 30.0) + 0.3)
	t.dodge = t.dodge.limit_length(1.0) * t.skill


static func _steer(w: PEWorld, t: PEObj, dt: float) -> void:
	var tgt := t.target
	if tgt and not tgt.alive:
		tgt = null
		t.target = null
	var arch := t.arch
	var desired := Vector2.ZERO
	var goal := t.goal
	if tgt and not t.flee:
		goal = tgt.pos
	# Labyrinth: Weg über Wegpunkte, wenn das Ziel nicht in Sicht ist
	var use_route := false
	if w.maze and t.pos.distance_squared_to(goal) > 160000.0 and not _line_free(w, t.pos, goal):
		use_route = true
		_update_route(w, t, goal, dt)
	if use_route and t.route_i < t.route.size():
		desired = (t.route[t.route_i] - t.pos).normalized()
		if t.pos.distance_squared_to(t.route[t.route_i]) < pow(w.maze.block * 0.55, 2):
			t.route_i += 1
	elif t.flee:
		desired = (goal - t.pos).normalized()
	elif tgt:
		var to := tgt.pos - t.pos
		var d := to.length()
		var dirv := to / maxf(d, 1.0)
		var pref := _pref_range(t, tgt) + tgt.radius
		var radial := clampf((d - pref) / 180.0, -1.0, 1.0)
		desired = dirv * radial
		if tgt.kind == PEObj.K.TANK and arch != "smasher":
			desired += Vector2(-dirv.y, dirv.x) * t.strafe * (0.2 + 0.6 * t.skill)
			if w.rng.randf() < dt * 0.4:
				t.strafe = -t.strafe
		elif arch == "smasher":
			desired = dirv
	else:
		var to := goal - t.pos
		if to.length_squared() > 900.0:
			desired = to.normalized() * 0.8
	desired += t.dodge
	# Ränder und feindliche Basen meiden
	var m := 240.0
	if t.pos.x < m:
		desired.x += (m - t.pos.x) / m * 1.5
	elif t.pos.x > w.size.x - m:
		desired.x -= (t.pos.x - w.size.x + m) / m * 1.5
	if t.pos.y < m:
		desired.y += (m - t.pos.y) / m * 1.5
	elif t.pos.y > w.size.y - m:
		desired.y -= (t.pos.y - w.size.y + m) / m * 1.5
	for b in w.bases:
		if int(b["team"]) != t.team:
			var r: Rect2 = (b["rect"] as Rect2).grow(260.0)
			if r.has_point(t.pos):
				desired += (t.pos - r.get_center()).normalized() * 2.0
				if r.size.y > 3000.0:
					desired.y *= 0.2
	if w.has_nest and t.level < 22 and not tgt and w.nest.grow(120).has_point(t.pos):
		desired += (t.pos - w.nest.get_center()).normalized()
	t.move = desired.limit_length(1.0)
	# Zielen und Feuern
	var aim_point := t.pos + Vector2.from_angle(t.aim.angle()) * 200.0
	if tgt:
		aim_point = _lead(w, t, tgt)
	elif t.move.length_squared() > 0.05:
		aim_point = t.pos + t.move * 200.0
	t.cursor = aim_point
	var want := (aim_point - t.pos).angle() + (t.aim_err if tgt else 0.0)
	if not tgt and t.move.length_squared() > 0.05 and (t.cls == "tri_angle" or t.cls == "booster" or t.cls == "fighter"):
		want = t.move.angle()
	var turn := 3.5 + 11.0 * t.skill
	t.aim = Vector2.from_angle(rotate_toward(t.aim.angle(), want, turn * dt))
	var aligned := absf(angle_difference(t.aim.angle(), want)) < 0.4
	var dist := tgt.pos.distance_to(t.pos) if tgt else 1e9
	match arch:
		"smasher":
			t.firing = false
		"drone":
			t.firing = tgt != null and dist < 950.0
			t.special = false
		"trap":
			t.firing = tgt != null and aligned and dist < 650.0
		_:
			t.firing = tgt != null and aligned and dist < w.view_width(t) * 0.55
	if w.maze and tgt and t.firing and arch != "drone" and not _line_free(w, t.pos, tgt.pos):
		t.firing = false


## Vorhalt: Ziel dort treffen, wo es ankommt (mit Fehlern schwächerer Bots).
static func _lead(w: PEWorld, t: PEObj, tgt: PEObj) -> Vector2:
	if t.arch == "drone" or t.arch == "smasher":
		return tgt.pos
	var spd := w.bullet_speed(t)
	var rel := tgt.pos - t.pos
	var tt := rel.length() / maxf(spd, 1.0)
	tt = clampf(tt, 0.0, 1.5) * t.skill
	return tgt.pos + tgt.vel * tt


static func _line_free(w: PEWorld, a: Vector2, b: Vector2) -> bool:
	if w.maze == null:
		return true
	var n := int(a.distance_to(b) / 90.0) + 1
	for i in range(1, n):
		if w.maze.blocked_point(a.lerp(b, float(i) / n)):
			return false
	return true


static func _update_route(w: PEWorld, t: PEObj, goal: Vector2, dt: float) -> void:
	t.route_t -= dt
	var stale := t.route_i >= t.route.size() or t.route_goal.distance_squared_to(goal) > 250000.0
	if t.route_t > 0.0 and not stale:
		return
	if _route_tick != w.tick:
		_route_tick = w.tick
		_routes_left = 2
	if _routes_left <= 0:
		return
	_routes_left -= 1
	t.route = w.maze.route(t.pos, goal)
	t.route_i = 1 if t.route.size() > 1 else 0
	t.route_goal = goal
	t.route_t = 1.5 + w.rng.randf()


# --- Bosse, Dominatoren, Mutterschiff, Arena-Schließer ---------------------------------

static func _boss(w: PEWorld, t: PEObj, dt: float) -> void:
	t.think_t -= dt
	if t.think_t <= 0.0:
		t.think_t = 0.4
		t.target = w.nearest_enemy_tank(t.pos, t.team, 1500.0, false)
	var tgt := t.target if t.target and t.target.alive else null
	if tgt:
		var to := tgt.pos - t.pos
		var d := to.length()
		var pref := 0.0 if t.cls == "fallen_booster" else 380.0
		t.move = to / maxf(d, 1.0) * clampf((d - pref) / 300.0, -0.5, 1.0)
		t.cursor = tgt.pos
		if not t.cls in ["defender", "summoner", "fallen_overlord"]:
			t.aim = Vector2.from_angle(rotate_toward(t.aim.angle(), to.angle(), 2.5 * dt))
		t.firing = true
	else:
		var to := t.home - t.pos
		t.move = to.normalized() * 0.3 if to.length() > 300.0 else Vector2.ZERO
		t.aim = t.aim.rotated(0.3 * dt)
		t.firing = false
	if t.cls == "defender" or t.cls == "summoner" or t.cls == "fallen_overlord":
		t.aim = t.aim.rotated(0.35 * dt)


static func _dominator(w: PEWorld, t: PEObj, dt: float) -> void:
	t.move = Vector2.ZERO
	t.think_t -= dt
	if t.think_t <= 0.0:
		t.think_t = 0.25
		t.target = w.nearest_enemy_tank(t.pos, t.team, 950.0)
		if t.target and t.target.role == PEObj.R.DOMINATOR:
			t.target = null
	var tgt := t.target if t.target and t.target.alive else null
	if tgt:
		var spd := w.bullet_speed(t) * 0.8
		var lead := tgt.pos + tgt.vel * clampf(t.pos.distance_to(tgt.pos) / spd, 0.0, 1.5) * 0.7
		var want := (lead - t.pos).angle()
		t.aim = Vector2.from_angle(rotate_toward(t.aim.angle(), want, 2.2 * dt))
		t.firing = absf(angle_difference(t.aim.angle(), want)) < 0.3
	else:
		t.aim = t.aim.rotated(0.2 * dt)
		t.firing = false


static func _mothership(w: PEWorld, t: PEObj, dt: float) -> void:
	t.think_t -= dt
	if t.think_t <= 0.0:
		t.think_t = 0.5
		t.target = w.nearest_enemy_tank(t.pos, t.team, 1300.0)
	var tgt := t.target if t.target and t.target.alive else null
	if tgt:
		t.cursor = tgt.pos
		t.firing = true
		var to := tgt.pos - t.pos
		t.move = to.normalized() * 0.4 if to.length() > 500.0 and t.pos.distance_to(t.home) < 1200.0 else Vector2.ZERO
	else:
		t.firing = false
		var patrol := t.home + Vector2(cos(w.time * 0.05 + t.team), sin(w.time * 0.07 + t.team)) * 500.0
		t.move = (patrol - t.pos).normalized() * 0.3
	t.aim = t.aim.rotated(0.15 * dt)


static func _closer(w: PEWorld, t: PEObj, dt: float) -> void:
	t.think_t -= dt
	if t.think_t <= 0.0:
		t.think_t = 0.2
		t.target = null
		var bd := 1e18
		for o in w.tanks:
			if o.alive and o.team != t.team and o.role != PEObj.R.CLOSER and o.team != w.winner:
				var d2 := o.pos.distance_squared_to(t.pos)
				if d2 < bd:
					bd = d2
					t.target = o
	var tgt := t.target if t.target and t.target.alive else null
	if tgt:
		var to := tgt.pos - t.pos
		t.move = to.normalized()
		var spd := w.bullet_speed(t) * 1.6
		var lead := tgt.pos + tgt.vel * clampf(to.length() / spd, 0.0, 1.0)
		t.aim = Vector2.from_angle(rotate_toward(t.aim.angle(), (lead - t.pos).angle(), 6.0 * dt))
		t.firing = to.length() < 1100.0
	else:
		t.move = Vector2.ZERO
		t.firing = false
