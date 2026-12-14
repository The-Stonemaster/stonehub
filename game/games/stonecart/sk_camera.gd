class_name SKCamera
extends Camera3D
## Verfolgerkamera hinter dem eigenen Kart: folgt weich (beim Driften sieht man den Schwung), weitet bei
## Schub das Bild, schaut mit Y nach hinten, wackelt bei Treffern. Dazu Einflug vor dem Start, Kreisen im
## Ziel und Kamerafahrten für das Titelbild. Wird jedes Bild gestellt (nicht im Physiktakt).

enum Mode { CHASE, INTRO, FINISH, ORBIT, FLY }

var mode := Mode.CHASE
var view: SKKartView
var track: SKTrack
var dist := 5.2
var height := 2.0
var shake := 0.0
var t := 0.0
var _yaw_dir := Vector3.FORWARD
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _fov := 70.0
var _fly_s := 0.0
var look_back := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = 70.0
	near = 0.12
	far = 1600.0


func snap() -> void:
	if view == null:
		return
	var k := view.kart
	_yaw_dir = Vector3(k.fwd.x, 0.0, k.fwd.z).normalized()
	_pos = k.pos - _yaw_dir * dist + Vector3.UP * height
	_look = k.pos + Vector3.UP * 1.0 + _yaw_dir * 3.0
	global_position = _pos
	look_at(_look, Vector3.UP)


func update_view(dt: float) -> void:
	t += dt
	match mode:
		Mode.CHASE:
			_chase(dt)
		Mode.INTRO:
			_intro(dt)
		Mode.FINISH, Mode.ORBIT:
			_orbit(dt)
		Mode.FLY:
			_fly(dt)
	if shake > 0.0:
		shake = maxf(0.0, shake - dt * 2.5)
		global_position += Vector3(sin(t * 61.0), sin(t * 47.0 + 1.0), cos(t * 53.0)) * shake * 0.25
	fov = lerpf(fov, _fov, clampf(dt * 4.0, 0.0, 1.0))


func _chase(dt: float) -> void:
	if view == null:
		return
	var k := view.kart
	var pos := view.global_position
	var fwd := Vector3(k.fwd.x, 0.0, k.fwd.z)
	if k.respawn_t > 0.0 and k.respawn_t > 1.6:
		# beim Sturz stehen bleiben und hinterherschauen
		_look = _look.lerp(pos + Vector3.UP * 0.5, clampf(dt * 4.0, 0.0, 1.0))
		look_at(_look, Vector3.UP)
		return
	if fwd.length_squared() > 0.01:
		fwd = fwd.normalized()
		# Drift: Kamera folgt der Fahrtrichtung, nicht der Schräglage des Karts
		var vh := Vector3(k.vel.x, 0.0, k.vel.z)
		if vh.length() > 4.0 and k.state == SKKart.St.NONE:
			fwd = fwd.lerp(vh.normalized(), 0.35).normalized()
		_yaw_dir = _yaw_dir.lerp(fwd, clampf(dt * 5.0, 0.0, 1.0)).normalized()
	var sc := k.scale
	var d := dist * lerpf(1.0, sc, 0.6)
	var h := height * lerpf(1.0, sc, 0.6)
	var back := -1.0 if look_back else 1.0
	var target := pos - _yaw_dir * d * back + Vector3.UP * h
	if look_back:
		target = pos + _yaw_dir * 3.0 + Vector3.UP * 1.6
	_pos = _pos.lerp(target, clampf(dt * (10.0 if look_back else 7.5), 0.0, 1.0))
	var look := pos + Vector3.UP * (1.0 * sc) + _yaw_dir * 3.0 * back
	_look = _look.lerp(look, clampf(dt * 12.0, 0.0, 1.0))
	# nicht unter die Fahrbahn
	if k.hit.ok:
		var g := k.hit.pos
		if _pos.y < g.y + 0.8:
			_pos.y = g.y + 0.8
	global_position = _pos
	if _pos.distance_squared_to(_look) > 0.01:
		look_at(_look, Vector3.UP)
	var boost := k.boost_t > 0.0 or k.bullet_t > 0.0
	_fov = 70.0 + (9.0 if boost else 0.0) + clampf((k.speed - 20.0) * 0.25, 0.0, 4.0)


## Einflug: von vorn oben über das Feld hinter den Spieler.
func _intro(dt: float) -> void:
	if view == null:
		return
	var k := view.kart
	var f := clampf(t / 3.2, 0.0, 1.0)
	var e := f * f * (3.0 - 2.0 * f)
	var fwd := Vector3(k.fwd.x, 0.0, k.fwd.z).normalized()
	var right := fwd.cross(Vector3.UP)
	var a := k.pos + fwd * 26.0 + Vector3.UP * 14.0 + right * 10.0
	var b := k.pos - fwd * dist + Vector3.UP * height
	var p := a.lerp(b, e)
	p += right * sin(e * PI) * 12.0
	global_position = p
	var look := (k.pos + Vector3.UP).lerp(k.pos + Vector3.UP * 1.0 + fwd * 3.0, e)
	look_at(look, Vector3.UP)
	_pos = p
	_look = look
	_yaw_dir = fwd
	_fov = 70.0


func intro_done() -> bool:
	return t >= 3.2


func _orbit(dt: float) -> void:
	if view == null:
		return
	var c := view.global_position + Vector3.UP * 0.9
	var a := t * 0.45
	var r := 6.0 if mode == Mode.FINISH else 7.5
	var p := c + Vector3(cos(a) * r, 2.2, sin(a) * r)
	_pos = _pos.lerp(p, clampf(dt * 3.0, 0.0, 1.0))
	global_position = _pos
	look_at(c, Vector3.UP)
	_fov = 62.0


## Titelbild: langsame Fahrt entlang der Strecke, seitlich versetzt und erhöht.
func _fly(dt: float) -> void:
	if track == null:
		return
	var m := track.main()
	_fly_s = m.wrap_s(_fly_s + dt * 9.0)
	var p := m.point(_fly_s, -m.hw_at(_fly_s) * 0.6, 4.5 + sin(t * 0.2) * 1.5)
	var look := m.point(m.wrap_s(_fly_s + 22.0), 2.0, 1.2)
	global_position = global_position.lerp(p, clampf(dt * 2.0, 0.0, 1.0)) if t > 0.1 else p
	look_at(look, Vector3.UP)
	_fov = 64.0
