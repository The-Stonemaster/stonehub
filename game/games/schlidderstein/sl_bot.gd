class_name SLBot
extends RefCounted
## Drift-Bot: fährt Kreis- und Achterdrift oder eine Strecke im Drift – nur über die normalen Eingaben des Autos.
## Für das Titelbild und als Beleg in den Tests, dass jedes Auto mit dieser Physik driftbar ist.

var car: SLCar
var center := Vector3.ZERO
var radius := 15.0
var side := 1.0              ## +1 = Rechtskreis
var want := 0.6              ## Wunschwinkel in rad
var path: SLPath
var hint := -1
var mode := "kreis"          ## „kreis“, „acht“, „strecke“
var _t := 0.0
var _slow := 0.0
var _back := 0.0


func _init(p_car: SLCar) -> void:
	car = p_car
	car.automatic = true


func circle(c: Vector3, r: float, p_side := 1.0) -> void:
	mode = "kreis"
	center = c
	radius = r
	side = p_side
	var y := car.world.ground(c.x, c.z, INF).x if car.world != null else 0.0
	# tangential auf dem Kreis: Rechtskreis heißt, die Mitte liegt rechts
	car.place(Vector3(c.x - side * r, y, c.z), 0.0)
	_t = 0.0


func follow(p: SLPath, start := 0) -> void:
	mode = "strecke"
	path = p
	hint = start
	car.place(p.P[start], p.yaw(start))
	_t = 0.0


func drive(dt := SLCar.TICK) -> void:
	_t += dt
	if mode == "strecke":
		_drive_path()
		return
	var flat := Vector3(car.pos.x - center.x, 0, car.pos.z - center.z)
	var r := flat.length()
	var v := Vector3(car.vel.x, 0, car.vel.z)
	# Kurs: tangential, bei Abweichung zur Wunschbahn hin
	var out := flat / maxf(r, 0.1)
	var tang := Vector3(-out.z, 0, out.x) * side
	var err := clampf((r - radius) / 24.0, -0.9, 0.9)
	var course := (tang - out * err).normalized()
	_drift(course, v, side, 1.0 / radius)


## Hält einen Drift in Fahrtrichtung `course` mit der Nase zur Kurveninnenseite s.
func _drift(course: Vector3, v: Vector3, s: float, curv: float) -> void:
	var sp := v.length()
	var mu := car.mu[2] * SLWorld.SURF_MU[car.surf[2]]
	var v_target := sqrt(clampf(mu * SLCar.G / maxf(curv, 0.01), 20.0, 900.0)) * 0.93
	v_target = maxf(v_target, 9.2)
	var b := car.beta * s           # > 0: Nase zeigt nach innen
	var yaw_rate := -car.ang.y * s   # > 0: dreht nach innen
	# Bahnfehler: > 0 heißt, wir müssen weiter nach innen
	var dirv := v / maxf(sp, 0.1)
	var turn := -dirv.signed_angle_to(course, Vector3.UP) * s if sp > 1.0 else 0.0
	var goal := clampf(want + turn * 0.6, 0.35, minf(0.85, car.lock * 0.95))
	var free := car.caster_angle() * s
	var ang: float
	if b < 0.15 and sp < 7.5:
		# Anfahren und mit Gas ausbrechen lassen
		ang = 0.2 + clampf(turn, -0.15, 0.4)
		car.in_gas = 0.8
	else:
		ang = free + (goal - b) * 1.3 - (yaw_rate - sp * curv) * 0.28
		# Gas so dosieren, dass die Hinterräder etwas schneller drehen als die Straße
		var wheel := (car.spin[2] + car.spin[3]) * 0.5 * car.radius
		var aim := v.dot(car.forward()) + 3.4 + clampf(v_target - sp, -3.0, 3.0) * 1.5 + (goal - b) * 6.0
		car.in_gas = clampf(0.35 + (aim - wheel) * 0.12, 0.0, 1.0)
	car.in_hand = 1.0 if (b < 0.12 and sp > v_target * 0.9 and _t > 2.0) else 0.0
	car.in_brake = clampf((sp - v_target * 1.12) * 0.12, 0.0, 0.6)
	_steer(clampf(ang, -car.lock, car.lock) * s)


## Lenkwinkel in Stickweg umrechnen (Umkehrung der Kennlinie im Auto).
func _steer(a: float) -> void:
	var x := pow(clampf(absf(a) / car.lock, 0.0, 1.0), 1.0 / 1.25)
	car.in_steer = signf(a) * maxf(x, 0.17)


func _drive_path() -> void:
	hint = path.nearest(car.pos, hint, 14)
	var v := Vector3(car.vel.x, 0, car.vel.z)
	var sp := v.length()
	# Kurve voraus und schärfste Stelle auf dem Bremsweg
	var ahead := int((5.0 + sp * 0.55) / SLPath.STEP)
	var grip := car.mu[2] * minf(SLWorld.SURF_MU[car.surf[2]], SLWorld.SURF_MU[car.surf[0]])
	var vmax := 27.0 * sqrt(grip)
	var away := Vector2(path.P[hint].x - car.pos.x, path.P[hint].z - car.pos.z).length()
	for k in range(0, int((14.0 + sp * sp / 9.0) / SLPath.STEP)):
		var i := path._i(hint + k)
		var c := absf(path.C[i])
		if c > 0.004:
			vmax = minf(vmax, sqrt(grip * 0.66 * SLCar.G / c + 2.0 * 4.4 * grip * maxf(0.0, (k - 4) * SLPath.STEP)))
	var i_t := path._i(hint + ahead)
	var course := path.P[i_t] - car.pos
	course.y = 0
	course = course.normalized()
	var cs := 0.0
	for k in 7:
		cs += path.C[path._i(hint + 2 + k)] / 7.0
	if absf(cs) > 0.012 and sp > 6.0 and away < 5.0:
		var s := signf(cs)
		want = clampf(0.3 + absf(cs) * 6.0, 0.3, 0.7)
		_drift(course, v, s, absf(cs))
		car.in_hand = 1.0 if (car.beta * s < 0.16 and sp > 9.0) else 0.0
		if sp > vmax * 1.05:
			car.in_brake = maxf(car.in_brake, clampf((sp - vmax) * 0.15, 0.0, 0.7))
			car.in_gas *= 0.4
		return
	var f := car.forward()
	f.y = 0
	var e := f.normalized().signed_angle_to(course, Vector3.UP)
	# festgefahren: kurz zurücksetzen
	_slow = _slow + SLCar.TICK if sp < 1.2 and _t > 3.0 else maxf(0.0, _slow - SLCar.TICK * 0.5)
	if _slow > 1.5 or _back > 0.0:
		_back = 1.6 if _slow > 1.5 else _back - SLCar.TICK
		_slow = 0.0
		car.in_gas = 0.0
		car.in_brake = 0.7
		car.in_hand = 0.0
		_steer(e * 0.8)
		return
	var ang := -e * 1.1 + car.ang.y * 0.18
	if absf(car.beta) > 0.2:
		ang = car.caster_angle() - e * 0.5 + car.ang.y * 0.3
	_steer(clampf(ang, -car.lock, car.lock))
	car.in_hand = 0.0
	car.in_gas = clampf((vmax - sp) * 0.25, 0.0, 0.8 if absf(car.beta) < 0.3 else 0.3)
	car.in_brake = clampf((sp - vmax) * 0.18, 0.0, 0.9)
