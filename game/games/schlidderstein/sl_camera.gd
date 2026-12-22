class_name SLCamera
extends Camera3D
## Fahrkamera. Ohne Eingabe blickt sie dorthin, wo der Wagen hindriftet: aus Bewegungsrichtung und Kurvenrate wird
## der Punkt vorausgerechnet, an dem er gleich ist. Der rechte Stick schwenkt frei, losgelassen kehrt der Blick zurück.

const NAMES := ["Verfolger nah", "Verfolger fern", "Motorhaube", "Stoßstange"]
const AHEAD := 0.75          ## so weit (s) blickt die Kamera voraus
const DIST := [6.2, 8.8]
const HIGH := [2.1, 3.2]

var mode := 0
var look := Vector2.ZERO     ## rechter Stick
var yaw := 0.0               ## Blickrichtung (Gierwinkel, 0 = −Z)
var _off := 0.0
var _pitch := 0.0
var _y := 0.0
var _shake := 0.0
var _t := 0.0
var _dist := 6.2


func _init() -> void:
	fov = 66.0
	near = 0.12
	far = 1000.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func yaw_of(v: Vector3) -> float:
	return atan2(-v.x, -v.z)


## Gierwinkel, in den der Wagen gerade driftet.
static func target_yaw(car: SLCar) -> float:
	var f := car.forward()
	var heading := yaw_of(f)
	var v := Vector3(car.vel.x, 0, car.vel.z)
	var s := v.length()
	if s < 1.0 or (v.dot(f) < 0.0 and (car.gear < 0 or s < 6.0)):
		return heading
	var move := yaw_of(v) + clampf(car.curve_rate * AHEAD * 0.5, -0.6, 0.6)
	return lerp_angle(heading, move, smoothstep(1.5, 7.0, s))


func snap(car: SLCar) -> void:
	yaw = target_yaw(car)
	_off = 0.0
	_pitch = 0.0
	_y = car.pos.y
	_dist = DIST[mini(mode, 1)]


func bump(dv: float) -> void:
	_shake = minf(1.0, _shake + dv * 0.09)


func update(dt: float, car: SLCar, pose: Transform3D) -> void:
	_t += dt
	var d := minf(dt, 0.05)
	var s := car.speed
	yaw = lerp_angle(yaw, target_yaw(car), 1.0 - exp(-d * (6.5 if absf(look.x) < 0.1 else 3.0)))
	_off = lerpf(_off, look.x * 2.7, 1.0 - exp(-d * (9.0 if look.length() > 0.1 else 6.0)))
	_pitch = lerpf(_pitch, look.y * 0.55, 1.0 - exp(-d * 8.0))
	_shake = maxf(0.0, _shake - d * 2.6)
	var rough := 0.0
	for i in 4:
		if car.grounded[i] and car.surf[i] in [SLWorld.Surf.COBBLE, SLWorld.Surf.GRASS, SLWorld.Surf.DIRT, SLWorld.Surf.GRAVEL]:
			rough += 0.25
	var amp := _shake * 0.12 + rough * clampf(s / 30.0, 0.0, 1.0) * 0.014 + clampf(s / 60.0, 0.0, 1.0) * 0.004
	var jit := Vector3(sin(_t * 47.0) + sin(_t * 31.0), sin(_t * 53.0) + cos(_t * 37.0), 0) * amp * 0.5
	fov = lerpf(fov, 64.0 + clampf(s / 55.0, 0.0, 1.0) * 15.0, 1.0 - exp(-d * 4.0))
	var a := yaw - _off
	var dir := Vector3(-sin(a), 0, -cos(a))
	if mode >= 2:
		var z := -car.half.z * (0.3 if mode == 2 else 1.02)
		var y := 0.72 if mode == 2 else 0.12
		if mode == 2:
			y = maxf(y, float(car.d["wid"]) * 0.36)
		var from := pose * Vector3(0, y, z)
		# Innen bleibt der Blick an der Karosserie, schaut aber ein Stück in die Kurve
		var hy := yaw_of(-pose.basis.z)
		var turn := clampf(wrapf(yaw - hy, -PI, PI), -0.75, 0.75) - _off
		var bs := pose.basis * Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -0.04 - _pitch * 0.6)
		global_transform = Transform3D(bs.orthonormalized(), from + bs * jit * 0.5)
		return
	var want: float = DIST[mode] + clampf(s / 60.0, 0.0, 1.0) * 0.9 + maxf(0.0, car.half.z - 2.1) * 1.3
	var high: float = HIGH[mode] + maxf(0.0, float(car.d["h"]) - 0.55) * 0.9
	var p := pose.origin
	_y = lerpf(_y, p.y, 1.0 - exp(-d * 14.0))
	if absf(_y - p.y) > 1.2:
		_y = p.y + signf(_y - p.y) * 1.2
	var at := Vector3(p.x, _y, p.z)
	if car.world != null and not car.world.decks.is_empty() and mode == 1 and car.surf[2] == SLWorld.Surf.CONCRETE:
		var g := car.world.ground(p.x, p.z, p.y + 9.0)
		if g.x > p.y + 1.0:
			high = minf(high, 2.0)
	var up_a := clampf(_pitch, -0.35, 0.55)
	var arm := (-dir * cos(up_a) + Vector3.UP * sin(up_a))
	var free := _free_dist(car.world, at + Vector3(0, 1.0, 0), arm, want)
	_dist = lerpf(_dist, free, 1.0 - exp(-d * (20.0 if free < _dist else 3.0)))
	var pos := at + arm * _dist + Vector3.UP * high
	if car.world != null:
		var g := car.world.ground(pos.x, pos.z, maxf(p.y, pos.y) + 0.8).x
		pos.y = maxf(pos.y, g + 0.6)
	var aim := at + dir * 4.5 + Vector3.UP * 0.75
	global_position = pos
	look_at(aim + jit * 3.0, Vector3.UP)


## Abstand, bis zu dem zwischen Wagen und Kamera keine Wand steht.
static func _free_dist(w: SLWorld, from: Vector3, arm: Vector3, want: float) -> float:
	if w == null:
		return want
	var k := 2.8
	while k <= want + 0.3:
		var q := from + arm * k + Vector3.UP * 0.7
		for h: Array in w.hits(q, Basis.IDENTITY, Vector3(0.25, 0.2, 0.25)):
			if h[3] != "planke":
				return maxf(2.4, k - 0.7)
		k += 0.7
	return want
