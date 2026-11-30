class_name CSAgent
extends CharacterBody3D
## Spielfigur (Spieler oder Bot): Bewegung wie in klassischen PC-Shootern (Beschleunigung, Reibung, Luftsteuerung),
## Leben und Rüstung, Inventar, Schießen (Trefferzonen, Streuung, Rückstoß), Granaten werfen,
## Bombe legen und entschärfen. Eingaben (in_*) setzt der Spieler-Regler oder der Bot jeden Takt.
## Läuft im festen Takt (90 Hz), aufgerufen von CSMatch in fester Reihenfolge.

const RADIUS := 0.4
const HEIGHT := 1.83
const CROUCH_HEIGHT := 1.32
const EYE := 1.64
const EYE_CROUCH := 1.14
const GRAVITY := 20.3
const JUMP_V := 6.5
const ACCEL := 5.5
const AIR_ACCEL := 12.0
const AIR_CAP := 0.76
const FRICTION := 5.2
const STOP_SPEED := 2.0
const WALK_FACTOR := 0.52
const CROUCH_FACTOR := 0.34
const DUCK_TIME := 0.2
const USE_GRACE := 0.25          ## X/E so lange halten, bevor Legen/Entschärfen beginnt (kurz = Nachladen)
const PLANT_TIME := 3.2
const DEFUSE_TIME := 10.0
const DEFUSE_TIME_KIT := 5.0
const DEFUSE_RANGE := 1.7
const BULLET_RANGE := 160.0
const PIN_TIME := 0.22           ## Stift ziehen, bevor die Granate fliegt
const MAX_GRENADES := 4

var match_ref: Node              ## CSMatch (ohne Typ, damit kein Kreisbezug beim Laden entsteht)
var team := CSTeam.T
var is_bot := false
var display_name := ""
var index := 0

var alive := true
var health := 100.0
var armor := 0.0
var helmet := false
var has_kit := false
var has_bomb := false
var money := CSWeapons.START_MONEY

## Inventar
var primary := ""
var secondary := ""
var grenades: Array[String] = []
var ammo := {}                   ## Waffen-ID → Vector2i(Magazin, Reserve)
var active := "secondary"        ## "primary", "secondary", "knife", "grenade"
var active_grenade := ""
var last_gun := "secondary"

## Blickrichtung (Bogenmaß). yaw 0 = Norden (−z), positiv nach links drehen.
var yaw := 0.0
var pitch := 0.0

## Eingaben je Takt
var in_move := Vector2.ZERO      ## x = rechts, y = vorwärts (je −1..1, Länge ≤ 1 = Analogtempo)
var in_walk := false
var in_crouch := false
var in_jump := false
var in_fire := false
var in_fire2 := false
var in_reload := false
var in_use := false

## Zustand der Waffe
var fire_cd := 0.0
var reload_t := 0.0
var reload_total := 0.0
var draw_t := 0.0
var draw_total := 0.0
var shots := 0.0                 ## Schussnummer im Rückstoßverlauf
var since_shot := 10.0
var spread_fire := 0.0
var punch := Vector2.ZERO        ## sichtbarer Rückstoß der Ansicht (Grad)
var scoped := false               ## zielt (LT gehalten und angelegt) – mit jeder Schusswaffe
var scope_t := 0.0
var aim_amt := 0.0                 ## 0..1 weicher Übergang beim Anlegen (für Zoom und Ansicht)
var unscope_until := 0.0
var _fire_was := false
var _fire2_was := false
var pin_t := -1.0                ## > 0: Granate wird geworfen
var pin_short := false
var knife_t := 0.0

## Bewegung
var crouch_amt := 0.0
var on_ground := true
var air_time := 0.0
var land_t := 0.0
var step_dist := 0.0
var tag_t := 0.0                 ## kurz langsamer nach einem Treffer (wie in CS)

## Legen / Entschärfen
var use_hold := 0.0
var plant_t := 0.0
var defuse_t := 0.0
var planting := false
var defusing := false

## Blendung
var flash_t := 0.0
var flash_total := 0.0

## Statistik
var kills := 0
var deaths := 0
var assists := 0
var round_kills := 0
var damage_by := {}              ## Angreifer-Index → Schaden in dieser Runde
var last_attacker: CSAgent
var last_hit_dir := Vector3.ZERO
var last_hit_time := -10.0
var death_time := 0.0
var killed_by := -1

## Für die Darstellung (Interpolation zwischen den Takten)
var prev_pos := Vector3.ZERO
var prev_yaw := 0.0
var muzzle_t := 0.0
var shot_seq := 0
var model: Node3D                ## CSModel

var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _stand_shape: CapsuleShape3D
var rng := RandomNumberGenerator.new()
var time := 0.0


func _init() -> void:
	collision_layer = 2
	collision_mask = 1 | 2
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.35
	safe_margin = 0.01
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_capsule = CapsuleShape3D.new()
	_capsule.radius = RADIUS
	_capsule.height = HEIGHT
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = HEIGHT / 2.0
	add_child(_shape)


func setup(m: Node, t: int, bot: bool, nm: String, idx: int, seed_value: int) -> void:
	match_ref = m
	team = t
	is_bot = bot
	display_name = nm
	index = idx
	rng.seed = seed_value


# --- Runden ---------------------------------------------------------------------------------

## Zu Rundenbeginn an den Spawn stellen. Überlebende behalten ihre Ausrüstung.
func respawn(pos: Vector3, look_yaw: float, keep_gear: bool) -> void:
	if not alive or not keep_gear:
		primary = ""
		secondary = CSWeapons.default_pistol(team)
		grenades.clear()
		armor = 0.0
		helmet = false
		has_kit = false
		ammo.clear()
		_refill(secondary)
	else:
		# Überlebende: Munition bleibt wie sie ist (wie in CS)
		pass
	alive = true
	health = 100.0
	has_bomb = false
	visible = true
	collision_layer = 2
	global_position = pos
	prev_pos = pos
	yaw = look_yaw
	prev_yaw = look_yaw
	pitch = 0.0
	velocity = Vector3.ZERO
	on_ground = true
	crouch_amt = 0.0
	_set_crouch_shape(0.0)
	active = "primary" if primary != "" else "secondary"
	last_gun = active
	fire_cd = 0.0
	reload_t = 0.0
	draw_t = 0.0
	shots = 0.0
	spread_fire = 0.0
	punch = Vector2.ZERO
	scoped = false
	scope_t = 0.0
	aim_amt = 0.0
	pin_t = -1.0
	use_hold = 0.0
	plant_t = 0.0
	defuse_t = 0.0
	planting = false
	defusing = false
	flash_t = 0.0
	tag_t = 0.0
	round_kills = 0
	damage_by.clear()
	last_attacker = null
	killed_by = -1
	clear_inputs()


func clear_inputs() -> void:
	in_move = Vector2.ZERO
	in_walk = false
	in_crouch = false
	in_jump = false
	in_fire = false
	in_fire2 = false
	in_reload = false
	in_use = false


func give(id: String) -> void:
	var d := CSWeapons.get_def(id)
	match str(d.get("slot", "")):
		"primary":
			primary = id
			_refill(id)
		"secondary":
			secondary = id
			_refill(id)
		"grenade":
			grenades.append(id)
		"gear":
			if id == "weste":
				armor = 100.0
			elif id == "helm":
				armor = 100.0
				helmet = true
			elif id == "kit":
				has_kit = true


func _refill(id: String) -> void:
	var d := CSWeapons.get_def(id)
	if d.has("mag"):
		ammo[id] = Vector2i(int(d["mag"]), int(d["reserve"]))


func grenade_count(id: String) -> int:
	return grenades.count(id)


## Darf diese Granate noch gekauft werden?
func can_carry_grenade(id: String) -> bool:
	if grenades.size() >= MAX_GRENADES:
		return false
	return grenade_count(id) < int(CSWeapons.get_def(id).get("max", 1))


# --- Abfragen -------------------------------------------------------------------------------

func weapon_id() -> String:
	match active:
		"primary": return primary
		"secondary": return secondary
		"knife": return "messer"
		"grenade": return active_grenade
	return ""


func eye_height() -> float:
	return lerpf(EYE, EYE_CROUCH, crouch_amt)


func eye_pos() -> Vector3:
	return global_position + Vector3(0, eye_height(), 0)


static func dir_from(y: float, p: float) -> Vector3:
	return Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p))


func view_dir() -> Vector3:
	return dir_from(yaw, pitch)


func forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func max_speed() -> float:
	var s := CSWeapons.move_speed(weapon_id(), scoped)
	if active == "knife":
		s = 6.35
	return s


func is_moving_fast() -> bool:
	return horizontal_speed() > max_speed() * WALK_FACTOR + 0.15 and on_ground


func mag() -> int:
	var id := weapon_id()
	return ammo[id].x if ammo.has(id) else 0


func reserve() -> int:
	var id := weapon_id()
	return ammo[id].y if ammo.has(id) else 0


func busy() -> bool:
	return planting or defusing


## Aktuelle Ungenauigkeit in Grad (für Schüsse und das Fadenkreuz).
func inaccuracy() -> float:
	var id := weapon_id()
	var d := CSWeapons.get_def(id)
	if not d.has("spread_stand"):
		return 0.0
	var base := lerpf(float(d["spread_stand"]), float(d["spread_crouch"]), crouch_amt)
	var move_pen := float(d["spread_move"])
	var aim_f := 1.0
	if scoped:
		if d.has("spread_scoped"):
			base = float(d["spread_scoped"])
			move_pen = float(d["spread_scoped_move"])
		else:
			aim_f = float(CSWeapons.aim(id).get("spread", 1.0))
	var v := horizontal_speed()
	var ms := maxf(CSWeapons.move_speed(id), 0.1)
	# Bis gut ein Drittel des Tempos bleibt man genau (Gehen, Ducken)
	var mv := clampf((v - ms * 0.34) / (ms * 0.66), 0.0, 1.0)
	var acc := (base + move_pen * mv * mv + spread_fire) * aim_f
	if not on_ground:
		acc += float(d["spread_air"])
	return acc


## Faktor auf den Rückstoß (beim Zielen kleiner, je nach Klasse).
func _aim_recoil() -> float:
	return float(CSWeapons.aim(weapon_id()).get("recoil", 1.0)) if scoped else 1.0


func can_buy() -> bool:
	return alive and match_ref != null and match_ref.can_buy(self)


# --- Takt -----------------------------------------------------------------------------------

func tick(dt: float) -> void:
	time += dt
	prev_pos = global_position
	prev_yaw = yaw
	if not alive:
		return
	if flash_t > 0.0:
		flash_t = maxf(0.0, flash_t - dt)
	tag_t = maxf(0.0, tag_t - dt)
	muzzle_t = maxf(0.0, muzzle_t - dt)
	land_t = maxf(0.0, land_t - dt)
	_tick_use(dt)
	_tick_move(dt)
	_tick_weapon(dt)


func _tick_move(dt: float) -> void:
	var frozen: bool = match_ref != null and match_ref.frozen()
	# Ducken
	var want := 1.0 if (in_crouch or defusing) else 0.0
	if want < crouch_amt and not _can_stand():
		want = crouch_amt
	crouch_amt = move_toward(crouch_amt, want, dt / DUCK_TIME)
	_set_crouch_shape(crouch_amt)
	# Wunschrichtung
	var fwd := forward_flat()
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var mv := in_move.limit_length(1.0)
	if frozen or busy():
		mv = Vector2.ZERO
	var wish := right * mv.x + fwd * mv.y
	var wlen := wish.length()
	if wlen > 0.001:
		wish /= wlen
	var speed_cap := max_speed()
	if crouch_amt > 0.5:
		speed_cap *= CROUCH_FACTOR
	elif in_walk:
		speed_cap *= WALK_FACTOR
	if tag_t > 0.0:
		speed_cap *= 0.55
	var wish_speed := speed_cap * minf(wlen, 1.0)
	var vh := Vector3(velocity.x, 0, velocity.z)
	var was_ground := on_ground
	on_ground = is_on_floor()
	if on_ground:
		# Reibung
		var sp := vh.length()
		if sp > 0.0:
			var control := maxf(sp, STOP_SPEED)
			var drop := control * FRICTION * dt
			vh *= maxf(sp - drop, 0.0) / sp
		vh = _accelerate(vh, wish, wish_speed, ACCEL, dt)
		velocity.y = minf(velocity.y, 0.0)
		if in_jump and not frozen and not busy() and crouch_amt < 0.9:
			velocity.y = JUMP_V
			on_ground = false
			if match_ref != null:
				match_ref.agent_sound(self, "jump")
	else:
		vh = _accelerate(vh, wish, minf(wish_speed, AIR_CAP), AIR_ACCEL * speed_cap, dt, true)
		velocity.y -= GRAVITY * dt
	velocity.x = vh.x
	velocity.z = vh.z
	var vy_before := velocity.y
	# move_and_slide rechnet mit der Zeit des laufenden Takts bzw. Bildes – auf dt umrechnen, damit
	# die Bewegung auch stimmt, wenn der Match-Takt von außerhalb aufgerufen wird (Tests, Vorspulen)
	var engine_dt := get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time()
	var k := dt / engine_dt if engine_dt > 0.0 else 1.0
	velocity *= k
	move_and_slide()
	velocity /= k
	if is_on_floor():
		if not was_ground and air_time > 0.25 and match_ref != null:
			land_t = 0.25
			match_ref.agent_sound(self, "land")
			# Fallschaden ab gut 3 m Fallhöhe
			if vy_before < -11.0:
				var dmg := (absf(vy_before) - 11.0) * 9.0
				take_damage(dmg, null, "fall", CSWeapons.Hit.LEGS, Vector3.DOWN, 1.0)
		air_time = 0.0
	else:
		air_time += dt
	# Schritte (nur beim Laufen hörbar)
	if on_ground and is_moving_fast():
		step_dist += horizontal_speed() * dt
		if step_dist > 1.9:
			step_dist = 0.0
			if match_ref != null:
				match_ref.agent_sound(self, "step")
	# Sicherheitsnetz
	if global_position.y < -20.0 and match_ref != null:
		take_damage(1000.0, null, "fall", CSWeapons.Hit.CHEST, Vector3.DOWN, 1.0)


func _accelerate(vh: Vector3, wish: Vector3, wish_speed: float, accel: float, dt: float, air := false) -> Vector3:
	if wish_speed <= 0.0 or wish.length_squared() < 0.0001:
		return vh
	var current := vh.dot(wish)
	var add := wish_speed - current
	if add <= 0.0:
		return vh
	var acc_speed := accel * dt * (wish_speed if not air else 1.0)
	if not air:
		acc_speed = accel * dt * maxf(wish_speed, max_speed() * 0.5)
	return vh + wish * minf(acc_speed, add)


func _set_crouch_shape(amt: float) -> void:
	var h := lerpf(HEIGHT, CROUCH_HEIGHT, amt)
	if absf(_capsule.height - h) > 0.001:
		_capsule.height = h
		_shape.position.y = h / 2.0


func _can_stand() -> bool:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	if _stand_shape == null:
		_stand_shape = CapsuleShape3D.new()
		_stand_shape.radius = RADIUS - 0.05
		_stand_shape.height = HEIGHT
	q.shape = _stand_shape
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, HEIGHT / 2.0 + 0.05, 0))
	q.collision_mask = 1
	return space.intersect_shape(q, 1).is_empty()


# --- Waffen ---------------------------------------------------------------------------------

func _tick_weapon(dt: float) -> void:
	var id := weapon_id()
	var d := CSWeapons.get_def(id)
	fire_cd = maxf(0.0, fire_cd - dt)
	knife_t = maxf(0.0, knife_t - dt)
	since_shot += dt
	if draw_t > 0.0:
		draw_t = maxf(0.0, draw_t - dt)
	# Streuung und Rückstoß klingen ab
	var rec := float(d.get("spread_recover", 0.35))
	spread_fire *= exp(-dt / maxf(rec, 0.05))
	var cycle := float(d.get("cycle", 0.1))
	if since_shot > cycle * 1.2:
		shots = maxf(0.0, shots - dt / maxf(cycle * 1.3, 0.08))
	var target_punch := CSWeapons.recoil(id, shots) * float(d.get("punch", 0.5)) * _aim_recoil() if shots > 0.0 else Vector2.ZERO
	punch = punch.lerp(target_punch, 1.0 - exp(-18.0 * dt))
	# Nachladen
	if reload_t > 0.0:
		reload_t -= dt
		if d.has("shell_reload"):
			# Schrot: eine Patrone nach der anderen; Feuern unterbricht
			if reload_t <= 0.0:
				var a: Vector2i = ammo[id]
				if a.y > 0 and a.x < int(d["mag"]):
					ammo[id] = Vector2i(a.x + 1, a.y - 1)
					if match_ref != null:
						match_ref.agent_sound(self, "shell")
				a = ammo[id]
				if a.y > 0 and a.x < int(d["mag"]) and not in_fire:
					reload_t = float(d["shell_reload"])
				else:
					reload_t = 0.0
		elif reload_t <= 0.0:
			reload_t = 0.0
			var a: Vector2i = ammo[id]
			var need := int(d["mag"]) - a.x
			var take := mini(need, a.y)
			ammo[id] = Vector2i(a.x + take, a.y - take)
	# Zielen (LT halten) – mit jeder Schusswaffe; Scharfschützengewehre mit Zielfernrohr
	var aim_def := CSWeapons.aim(id)
	var can_scope := not aim_def.is_empty() and reload_t <= 0.0 and draw_t <= 0.0 and time >= unscope_until
	if in_fire2 and can_scope:
		scope_t += dt
		var aim_time := float(aim_def["time"])
		scoped = scope_t >= aim_time
		aim_amt = maxf(aim_amt, clampf(scope_t / aim_time, 0.0, 1.0))
	else:
		scope_t = 0.0
		scoped = false
		aim_amt = maxf(0.0, aim_amt - dt * 8.0)
	# Eingaben
	var fire_pressed := in_fire and not _fire_was
	var fire2_pressed := in_fire2 and not _fire2_was
	_fire_was = in_fire
	_fire2_was = in_fire2
	if busy():
		return
	if match_ref != null and match_ref.frozen():
		return
	if active == "grenade":
		_tick_grenade(dt, fire_pressed, fire2_pressed)
		return
	if active == "knife":
		if in_fire and knife_t <= 0.0 and draw_t <= 0.0:
			_knife_attack()
		return
	if in_reload and reload_t <= 0.0:
		start_reload()
	if draw_t > 0.0:
		return
	var auto := bool(d.get("auto", false))
	var want_fire := in_fire if auto else fire_pressed
	if want_fire and fire_cd <= 0.0:
		if d.has("shell_reload") and reload_t > 0.0:
			reload_t = 0.0  # Schrot: Nachladen unterbrechen
		if reload_t > 0.0:
			return
		if mag() <= 0:
			if fire_pressed or not auto:
				if match_ref != null:
					match_ref.agent_sound(self, "dry")
				fire_cd = 0.25
			start_reload()
			return
		_fire(id, d)


func start_reload() -> void:
	var id := weapon_id()
	var d := CSWeapons.get_def(id)
	if not d.has("mag") or reload_t > 0.0 or draw_t > 0.0:
		return
	var a: Vector2i = ammo.get(id, Vector2i.ZERO)
	if a.x >= int(d["mag"]) or a.y <= 0:
		return
	reload_total = float(d.get("shell_reload", d["reload"]))
	reload_t = float(d["reload"]) if not d.has("shell_reload") else float(d["reload"]) + float(d["shell_reload"])
	reload_total = reload_t
	scoped = false
	scope_t = 0.0
	if match_ref != null:
		match_ref.agent_sound(self, "reload")


func _fire(id: String, d: Dictionary) -> void:
	var a: Vector2i = ammo[id]
	ammo[id] = Vector2i(a.x - 1, a.y)
	fire_cd = float(d["cycle"])
	muzzle_t = 0.06
	shot_seq += 1
	var acc := inaccuracy()
	var rec := CSWeapons.recoil(id, shots) * _aim_recoil()
	var from := eye_pos()
	var pellets := int(d.get("pellets", 1))
	var results: Array = []
	for i in pellets:
		var yaw_off := deg_to_rad(rec.x)
		var pitch_off := deg_to_rad(rec.y)
		var cone := acc
		if pellets > 1:
			cone = float(d["pellet_spread"]) * (float(CSWeapons.aim(id).get("spread", 1.0)) if scoped else 1.0) + acc * 0.5
		var r := rng.randf() * deg_to_rad(cone)
		var ang := rng.randf() * TAU
		yaw_off += cos(ang) * r
		pitch_off += sin(ang) * r
		var dir := dir_from(yaw - yaw_off, pitch + pitch_off)
		results.append(_trace_and_hit(from, dir, id, d))
	shots += 1.0
	since_shot = 0.0
	spread_fire += float(d.get("spread_fire", 0.0))
	if bool(d.get("bolt", false)):
		# Repetierer: nach dem Schuss raus aus dem Zielfernrohr, bis nachgezogen ist
		unscope_until = time + float(d["cycle"]) * 0.85
		scoped = false
		scope_t = 0.0
	if match_ref != null:
		match_ref.on_shot(self, id, from, results)


## Schuss verfolgen: Welt (Physik-Strahl) und Trefferzonen der Gegner. Gibt das Ergebnis zurück.
func _trace_and_hit(from: Vector3, dir: Vector3, id: String, d: Dictionary) -> Dictionary:
	var to := from + dir * BULLET_RANGE
	var res := {"from": from, "dir": dir, "end": to, "agent": null, "hit": -1, "normal": Vector3.ZERO, "world": false}
	var max_t := BULLET_RANGE
	if is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		var w := get_world_3d().direct_space_state.intersect_ray(q)
		if not w.is_empty():
			max_t = from.distance_to(w["position"])
			res["end"] = w["position"]
			res["normal"] = w["normal"]
			res["world"] = true
	var best_t := max_t
	var best: CSAgent = null
	var best_hit := -1
	if match_ref != null:
		for o: CSAgent in match_ref.agents:
			if o == self or not o.alive or o.team == team:
				continue
			var hr := o.ray_hit(from, dir, best_t)
			if hr.x >= 0.0 and hr.x < best_t:
				best_t = hr.x
				best = o
				best_hit = int(hr.y)
	if best != null:
		res["agent"] = best
		res["hit"] = best_hit
		res["end"] = from + dir * best_t
		res["world"] = false
		var dmg: float = CSWeapons.damage_at(id, best_t) * CSWeapons.HIT_MULT[best_hit]
		best.take_damage(dmg, self, id, best_hit, dir, float(d.get("armor_pen", 0.5)))
	return res


func _knife_attack() -> void:
	knife_t = 0.45
	muzzle_t = 0.0
	shot_seq += 1
	var d := CSWeapons.get_def("messer")
	var from := eye_pos()
	var dir := view_dir()
	var best: CSAgent = null
	var best_t := float(d["reach"])
	var best_hit := -1
	if match_ref != null:
		for o: CSAgent in match_ref.agents:
			if o == self or not o.alive or o.team == team:
				continue
			var hr := o.ray_hit(from, dir, best_t)
			if hr.x < 0.0:
				# etwas großzügiger: auf Brusthöhe nachsehen
				hr = o.ray_hit(from + Vector3(0, -0.25, 0), dir, best_t)
			if hr.x >= 0.0 and hr.x <= best_t:
				best_t = hr.x
				best = o
				best_hit = int(hr.y)
	if best != null:
		var behind := best.forward_flat().dot(forward_flat()) > 0.5
		var dmg := float(d["back_damage"]) if behind else float(d["damage"])
		best.take_damage(dmg, self, "messer", CSWeapons.Hit.CHEST if best_hit != CSWeapons.Hit.HEAD else best_hit, dir, float(d["armor_pen"]))
	if match_ref != null:
		match_ref.agent_sound(self, "knife_hit" if best != null else "knife")


func _tick_grenade(dt: float, fire_pressed: bool, fire2_pressed: bool) -> void:
	if draw_t > 0.0:
		return
	if pin_t < 0.0:
		if fire_pressed or fire2_pressed:
			pin_t = PIN_TIME
			pin_short = fire2_pressed and not fire_pressed
			if match_ref != null:
				match_ref.agent_sound(self, "pin")
		return
	pin_t -= dt
	if pin_t > 0.0:
		return
	pin_t = -1.0
	throw_grenade(pin_short)


## Granate werfen (CS: Wurf nach oben geneigt, Eigengeschwindigkeit kommt dazu).
func throw_grenade(short := false) -> void:
	var id := active_grenade
	var i := grenades.find(id)
	if i < 0:
		return
	grenades.remove_at(i)
	var dir := grenade_dir(pitch)
	var speed := 7.5 if short else 16.5
	var vel := dir * speed + velocity * 1.0
	var from := eye_pos() + forward_flat() * 0.3 + Vector3(0, -0.1, 0)
	if match_ref != null:
		match_ref.throw_grenade(self, id, from, vel)
	# zurück zur letzten Waffe (oder nächste Granate gleicher Art)
	if grenades.has(id):
		draw_t = 0.5
	else:
		switch_to(last_gun if (last_gun != "primary" or primary != "") else "secondary")


## Wurfrichtung: wie in CS etwas steiler als der Blick.
func grenade_dir(p: float) -> Vector3:
	var pd := rad_to_deg(p)
	var adj := pd + (90.0 - absf(pd)) * 10.0 / 90.0
	return dir_from(yaw, deg_to_rad(adj))


func switch_to(slot: String) -> void:
	if slot == "primary" and primary == "":
		return
	if slot == "grenade" and grenades.is_empty():
		return
	if slot == active and slot != "grenade":
		return
	if slot == "grenade":
		# Granaten durchschalten
		if active == "grenade":
			var order := ["he", "blend", "rauch"]
			var start := order.find(active_grenade)
			for k in range(1, 4):
				var cand: String = order[(start + k) % 3]
				if grenades.has(cand):
					if cand == active_grenade:
						return
					active_grenade = cand
					break
		else:
			active_grenade = grenades[0] if not grenades.has(active_grenade) else active_grenade
	if active == "primary" or active == "secondary":
		last_gun = active
	active = slot
	reload_t = 0.0
	scoped = false
	scope_t = 0.0
	pin_t = -1.0
	var d := CSWeapons.get_def(weapon_id())
	draw_t = float(d.get("draw", 0.8))
	draw_total = draw_t
	shots = 0.0
	if match_ref != null:
		match_ref.agent_sound(self, "draw")


## Zwischen Hauptwaffe und Pistole wechseln (Messer/Granate → letzte Waffe).
func swap_gun() -> void:
	if active == "primary":
		switch_to("secondary")
	elif active == "secondary":
		if primary != "":
			switch_to("primary")
	else:
		switch_to(last_gun if (last_gun == "secondary" or primary != "") else "secondary")


## Aktive Waffe fallen lassen (Messer nie).
func drop_active() -> void:
	if active != "primary" and active != "secondary":
		return
	var id := weapon_id()
	if id == "" or match_ref == null:
		return
	match_ref.drop_weapon(id, ammo.get(id, Vector2i.ZERO), eye_pos() + forward_flat() * 0.5, view_dir() * 4.0 + velocity, self)
	ammo.erase(id)
	if active == "primary":
		primary = ""
		switch_to("secondary" if secondary != "" else "knife")
	else:
		secondary = ""
		switch_to("primary" if primary != "" else "knife")


func drop_bomb() -> void:
	if not has_bomb or match_ref == null:
		return
	has_bomb = false
	match_ref.drop_bomb(eye_pos() + forward_flat() * 0.6, forward_flat() * 3.0 + velocity)


## Waffe vom Boden aufnehmen (nur wenn der Platz frei ist).
func pickup(id: String, a: Vector2i) -> bool:
	var d := CSWeapons.get_def(id)
	var slot := str(d.get("slot", ""))
	if slot == "primary" and primary == "":
		primary = id
		ammo[id] = a
		if is_bot or active == "knife":
			switch_to("primary")
		return true
	if slot == "secondary" and secondary == "":
		secondary = id
		ammo[id] = a
		if active == "knife":
			switch_to("secondary")
		return true
	return false


# --- Legen / Entschärfen ------------------------------------------------------------------

func _tick_use(dt: float) -> void:
	if match_ref == null or match_ref.frozen():
		use_hold = 0.0
		return
	var target: String = match_ref.use_target(self)
	if not in_use:
		# kurz gedrückt (an Bombe oder Bombenplatz): Nachladen
		if use_hold > 0.0 and use_hold < USE_GRACE and not planting and not defusing and target != "":
			start_reload()
		use_hold = 0.0
		_cancel_use()
		return
	var just := use_hold <= 0.0
	use_hold += dt
	if target == "":
		# nichts zu benutzen: X lädt sofort nach
		if just and not is_bot:
			start_reload()
		_cancel_use()
		return
	if use_hold < USE_GRACE and not is_bot:
		return
	if target == "plant":
		if not planting:
			planting = true
			plant_t = 0.0
			match_ref.agent_sound(self, "plant_start")
		plant_t += dt
		if plant_t >= PLANT_TIME:
			planting = false
			plant_t = 0.0
			has_bomb = false
			match_ref.bomb_planted(self)
	elif target == "defuse":
		if not defusing:
			defusing = true
			defuse_t = 0.0
			match_ref.agent_sound(self, "defuse_start")
		defuse_t += dt
		if defuse_t >= defuse_time():
			defusing = false
			match_ref.bomb_defused(self)


func defuse_time() -> float:
	return DEFUSE_TIME_KIT if has_kit else DEFUSE_TIME


func _cancel_use() -> void:
	planting = false
	defusing = false
	plant_t = 0.0
	defuse_t = 0.0


# --- Treffer --------------------------------------------------------------------------------

## Strahl gegen die Trefferzonen: Vector2(Entfernung, Zone) oder (−1, −1).
func ray_hit(from: Vector3, dir: Vector3, max_t: float) -> Vector2:
	var local_from := from - global_position
	var rot := Basis(Vector3.UP, -yaw)
	var o := rot * local_from
	var d := rot * dir
	# grobe Vorprüfung: Abstand zur Körperachse
	var c := Vector3(0, 0.9, 0)
	var t_c := (c - o).dot(d)
	if t_c < -1.5 or t_c > max_t + 1.5:
		return Vector2(-1, -1)
	if (o + d * t_c - c).length_squared() > 1.6:
		return Vector2(-1, -1)
	var best := Vector2(-1, -1)
	for hb: Array in hitboxes():
		var t := _ray_box(o, d, hb[0] - hb[1], hb[0] + hb[1])
		if t >= 0.0 and t <= max_t and (best.x < 0.0 or t < best.x):
			best = Vector2(t, hb[2])
	return best


## Trefferzonen im lokalen Raum (Blick nach −z): [Mitte, halbe Größe, Zone].
func hitboxes() -> Array:
	var k := crouch_amt
	return [
		[Vector3(0, lerpf(1.66, 1.17, k), lerpf(-0.02, -0.12, k)), Vector3(0.12, 0.13, 0.13), CSWeapons.Hit.HEAD],
		[Vector3(0, lerpf(1.33, 0.92, k), lerpf(0.0, -0.06, k)), Vector3(0.26, 0.2, 0.16), CSWeapons.Hit.CHEST],
		[Vector3(0, lerpf(1.03, 0.66, k), 0.0), Vector3(0.2, 0.11, 0.14), CSWeapons.Hit.STOMACH],
		[Vector3(0, lerpf(0.46, 0.28, k), lerpf(0.0, -0.08, k)), Vector3(0.22, lerpf(0.46, 0.28, k), lerpf(0.13, 0.26, k)), CSWeapons.Hit.LEGS],
	]


static func _ray_box(o: Vector3, d: Vector3, lo: Vector3, hi: Vector3) -> float:
	var tmin := -INF
	var tmax := INF
	for a in 3:
		var oa := o[a]
		var da := d[a]
		if absf(da) < 1e-8:
			if oa < lo[a] or oa > hi[a]:
				return -1.0
		else:
			var t1 := (lo[a] - oa) / da
			var t2 := (hi[a] - oa) / da
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return -1.0
	if tmax < 0.0:
		return -1.0
	return maxf(tmin, 0.0)


## Punkt, auf den ein Gegner zielt (Kopf oder Brust), in Weltkoordinaten.
func aim_point(head: bool) -> Vector3:
	var k := crouch_amt
	var y := lerpf(1.66, 1.17, k) if head else lerpf(1.2, 0.84, k)
	return global_position + Vector3(0, y, 0)


func take_damage(dmg: float, attacker: CSAgent, weapon: String, hit: int, dir: Vector3, armor_pen: float) -> void:
	if not alive or dmg <= 0.0:
		return
	var r := CSWeapons.apply_armor(dmg, hit, armor, helmet, armor_pen)
	var hp_loss := minf(r.x, health)
	health -= r.x
	armor = maxf(0.0, armor - r.y)
	last_hit_dir = dir
	last_hit_time = time
	tag_t = 0.35
	if attacker != null:
		last_attacker = attacker
		damage_by[attacker.index] = float(damage_by.get(attacker.index, 0.0)) + hp_loss
	if match_ref != null:
		match_ref.on_damage(self, attacker, hp_loss, hit, weapon, r.y > 0.0)
	if health <= 0.0:
		health = 0.0
		die(attacker, weapon, hit == CSWeapons.Hit.HEAD)


func die(attacker: CSAgent, weapon: String, headshot: bool) -> void:
	if not alive:
		return
	alive = false
	deaths += 1
	death_time = time
	killed_by = attacker.index if attacker != null else -1
	_cancel_use()
	velocity = Vector3.ZERO
	collision_layer = 0
	scoped = false
	if match_ref != null:
		# beste Waffe fallen lassen, Bombe fallen lassen
		var drop := primary if primary != "" else secondary
		if drop != "":
			match_ref.drop_weapon(drop, ammo.get(drop, Vector2i.ZERO), global_position + Vector3(0, 0.8, 0),
				Vector3(rng.randf_range(-1, 1), 1.5, rng.randf_range(-1, 1)), self)
		if has_bomb:
			has_bomb = false
			match_ref.drop_bomb(global_position + Vector3(0, 0.5, 0), Vector3(0, 1, 0))
		match_ref.on_kill(self, attacker, weapon, headshot)
	primary = ""
	grenades.clear()


func blind(seconds: float) -> void:
	if seconds > flash_t:
		flash_t = seconds
		flash_total = seconds


func is_blind() -> bool:
	return flash_t > 0.6
