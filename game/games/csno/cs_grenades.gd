class_name CSGrenades
extends RefCounted
## Granaten im Flug und ihre Wirkung: HE (Schaden), Blendgranate (blenden), Rauch (Sichtschutz).
## Flugbahn wie in CS: verringerte Schwerkraft (0,4 g), Abprallen an Wänden und Boden.

const GRAVITY := 8.13            ## 0,4 × 800 Einheiten/s² in m/s²
const BOUNCE := 0.45
const FRICTION := 0.25
const RADIUS := 0.08
const FUSE := 1.6                ## HE und Blendgranate
const SMOKE_RADIUS := 3.75
const SMOKE_TIME := 18.0
const SMOKE_GROW := 1.0
const SMOKE_FADE := 2.0
const FLASH_MAX := 4.9
const FLASH_RANGE := 30.0

var flying: Array[Dictionary] = []     ## {id, owner, pos, vel, t, rest_t, prev}
var smokes: Array[Dictionary] = []     ## {pos, t, id}
var match_ref: Node
var _next_id := 1


func clear() -> void:
	flying.clear()
	smokes.clear()


func throw(owner: CSAgent, id: String, pos: Vector3, vel: Vector3) -> Dictionary:
	var g := {"id": id, "owner": owner, "pos": pos, "prev": pos, "vel": vel, "t": 0.0, "rest_t": 0.0, "uid": _next_id}
	_next_id += 1
	flying.append(g)
	return g


func tick(dt: float, space: PhysicsDirectSpaceState3D) -> void:
	var done: Array[Dictionary] = []
	for g in flying:
		g["t"] += dt
		g["prev"] = g["pos"]
		_step(g, dt, space)
		var id: String = g["id"]
		if id == "rauch":
			if g["rest_t"] > 0.35 or g["t"] > 6.0:
				done.append(g)
				_pop_smoke(g)
		elif g["t"] >= FUSE:
			done.append(g)
			if id == "he":
				_explode_he(g, space)
			else:
				_explode_flash(g, space)
	for g in done:
		flying.erase(g)
	var gone: Array[Dictionary] = []
	for s in smokes:
		s["t"] += dt
		if s["t"] > SMOKE_TIME + SMOKE_FADE:
			gone.append(s)
	for s in gone:
		smokes.erase(s)


## Ein Flugschritt mit Abprallen (Strahl von der alten zur neuen Position).
func _step(g: Dictionary, dt: float, space: PhysicsDirectSpaceState3D) -> void:
	var vel: Vector3 = g["vel"]
	vel.y -= GRAVITY * dt
	var pos: Vector3 = g["pos"]
	var to := pos + vel * dt
	var hit := {}
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(pos, to + vel.normalized() * RADIUS, 1)
		hit = space.intersect_ray(q)
	if not hit.is_empty():
		var n: Vector3 = hit["normal"]
		var vn := n * vel.dot(n)
		var vt := vel - vn
		vel = vt * (1.0 - FRICTION) - vn * BOUNCE
		pos = hit["position"] + n * (RADIUS + 0.01)
		if vel.length() > 2.0 and match_ref != null:
			match_ref.world_sound("cs_nade_bounce", pos, -6.0, 1.0 + randf() * 0.2)
		# liegt sie auf dem Boden?
		if n.y > 0.7 and vel.length() < 1.2:
			vel = Vector3.ZERO
			g["rest_t"] += dt
	else:
		pos = to
		if vel.length() < 0.05:
			g["rest_t"] += dt
	g["vel"] = vel
	g["pos"] = pos


func _explode_he(g: Dictionary, space: PhysicsDirectSpaceState3D) -> void:
	var p: Vector3 = g["pos"]
	var d := CSWeapons.get_def("he")
	var radius := float(d["radius"])
	var owner: CSAgent = g["owner"]
	if match_ref != null:
		match_ref.on_explosion("he", p)
		for a: CSAgent in match_ref.agents:
			if not a.alive:
				continue
			if owner != null and a.team == owner.team and a != owner:
				continue
			var c := a.global_position + Vector3(0, 1.0, 0)
			var dist := p.distance_to(c)
			if dist > radius:
				continue
			if space != null and not _clear(space, p + Vector3(0, 0.2, 0), c):
				continue
			var dmg := float(d["damage"]) * (1.0 - dist / radius)
			a.take_damage(dmg, owner, "he", CSWeapons.Hit.CHEST, (c - p).normalized(), 0.5)


func _explode_flash(g: Dictionary, space: PhysicsDirectSpaceState3D) -> void:
	var p: Vector3 = g["pos"]
	var owner: CSAgent = g["owner"]
	if match_ref == null:
		return
	match_ref.on_explosion("blend", p)
	for a: CSAgent in match_ref.agents:
		if not a.alive:
			continue
		if owner != null and a.team == owner.team and a != owner:
			continue
		var t := flash_time_for(a.eye_pos(), a.view_dir(), p, space)
		if t > 0.0:
			a.blind(t)
			match_ref.on_flashed(a, owner, t)


## Blendzeit für jemanden an eye mit Blickrichtung look (0 = gar nicht).
static func flash_time_for(eye: Vector3, look: Vector3, p: Vector3, space: PhysicsDirectSpaceState3D) -> float:
	var to := p - eye
	var dist := to.length()
	if dist > FLASH_RANGE:
		return 0.0
	if space != null and not _clear(space, eye, p + to.normalized() * -0.15):
		return 0.0
	var dist_f := clampf(1.0 - (dist - 3.0) / (FLASH_RANGE - 3.0), 0.0, 1.0)
	var dot := look.dot(to / maxf(dist, 0.01))
	var ang_f := 1.0 if dot > 0.6 else (lerpf(0.12, 1.0, clampf((dot + 0.3) / 0.9, 0.0, 1.0)))
	var t := FLASH_MAX * dist_f * ang_f
	return t if t > 0.25 else 0.0


func _pop_smoke(g: Dictionary) -> void:
	var p: Vector3 = g["pos"]
	var s := {"pos": p + Vector3(0, 0.3, 0), "t": 0.0, "uid": g["uid"]}
	smokes.append(s)
	if match_ref != null:
		match_ref.on_explosion("rauch", p)


static func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return space.intersect_ray(q).is_empty()


## Radius einer Rauchwolke zur Zeit t (wächst an, bleibt, schrumpft am Ende).
static func smoke_radius(t: float) -> float:
	if t < SMOKE_GROW:
		return SMOKE_RADIUS * clampf(t / SMOKE_GROW, 0.15, 1.0)
	if t > SMOKE_TIME:
		return SMOKE_RADIUS * clampf(1.0 - (t - SMOKE_TIME) / SMOKE_FADE, 0.0, 1.0)
	return SMOKE_RADIUS


## Versperrt eine Rauchwolke die Sicht zwischen a und b?
func smoke_blocks(a: Vector3, b: Vector3) -> bool:
	for s in smokes:
		var r := smoke_radius(s["t"]) * 0.92
		if r < 0.5:
			continue
		if _seg_sphere(a, b, s["pos"], r):
			return true
	return false


## Ist der Punkt in einer Rauchwolke?
func in_smoke(p: Vector3) -> bool:
	for s in smokes:
		var r := smoke_radius(s["t"])
		if p.distance_to(s["pos"]) < r * 0.85:
			return true
	return false


static func _seg_sphere(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 1e-6:
		return a.distance_to(c) < r
	var t := clampf((c - a).dot(ab) / len2, 0.0, 1.0)
	return (a + ab * t).distance_to(c) < r


## Landepunkt einer Granate vorausberechnen (für Bots): gleiche Physik, ohne Wirkung.
static func simulate(pos: Vector3, vel: Vector3, space: PhysicsDirectSpaceState3D, max_t := 3.0) -> Vector3:
	var g := {"pos": pos, "vel": vel, "rest_t": 0.0}
	var dt := 1.0 / 60.0
	var t := 0.0
	var dummy := CSGrenades.new()
	while t < max_t:
		dummy._step(g, dt, space)
		t += dt
		if g["rest_t"] > 0.1:
			break
	return g["pos"]
