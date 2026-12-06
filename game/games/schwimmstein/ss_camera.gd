class_name SSCamera
extends Camera3D
## Kamera hinter dem Boot: rechter Stick dreht, R3 wechselt nah/fern, nach kurzer Zeit ohne Eingabe
## schwenkt sie bei Fahrt wieder hinter das Boot. Weicht Wänden und Säulen aus (Strahl zur Kamera) und
## bleibt über dem Wasser. In der Bootswahl kreist sie langsam (Schaufenster).
## Folgt der interpolierten Lage des Boots in jedem Bild.

const YAW_RATE := 2.2
const PITCH_RATE := 1.4
const PITCH_MIN := 0.02
const PITCH_MAX := 1.2

var boat: SSBoat
var yaw := 0.0
var pitch := 0.28
var zoom_far := false
var showroom := false
var _idle := 10.0
var _dist := 8.0
var _center := Vector3.ZERO
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = 64.0
	near = 0.08
	far = 400.0
	_ray.collision_mask = 1


func boat_yaw() -> float:
	var fwd := -boat.get_global_transform_interpolated().basis.z
	return atan2(-fwd.x, -fwd.z)


func target_distance() -> float:
	var d: Array = boat.def["cam"]
	return float(d[1]) if zoom_far else float(d[0])


func snap_behind() -> void:
	if boat == null:
		return
	yaw = boat_yaw()
	pitch = 0.28
	_dist = target_distance()
	_center = _focus()
	_idle = 10.0
	update_view(0.0, Vector2.ZERO)


func _focus() -> Vector3:
	var xf := boat.get_global_transform_interpolated()
	return Vector3(xf.origin.x, maxf(xf.origin.y, -0.2), xf.origin.z) + Vector3(0.0, float(boat.def["cam_h"]), 0.0)


func update_view(delta: float, look: Vector2) -> void:
	if boat == null:
		return
	var target_d := target_distance()
	if showroom:
		yaw += delta * 0.2
		pitch = lerpf(pitch, 0.16, 1.0 - exp(-2.0 * delta))
		target_d *= 0.95
	else:
		if look.length() > 0.12:
			yaw -= look.x * YAW_RATE * delta
			pitch = clampf(pitch + look.y * PITCH_RATE * delta, PITCH_MIN, PITCH_MAX)
			_idle = 0.0
		else:
			_idle += delta
		if _idle > 1.6 and absf(boat.speed_fwd) > 1.0:
			yaw = lerp_angle(yaw, boat_yaw(), 1.0 - exp(-1.3 * delta))
	_dist = lerpf(_dist, target_d, 1.0 - exp(-4.0 * delta)) if delta > 0.0 else target_d
	var focus := _focus()
	_center = _center.lerp(focus, 1.0 - exp(-18.0 * delta)) if delta > 0.0 else focus
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var d := _dist
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		_ray.from = _center
		_ray.to = _center + off * (_dist + 0.4)
		_ray.exclude = [boat.get_rid()]
		var hit := space.intersect_ray(_ray)
		if not hit.is_empty():
			d = maxf(1.2, _center.distance_to(hit["position"]) - 0.4)
	var pos := _center + off * d
	pos.y = maxf(pos.y, 0.45)
	global_position = pos
	if pos.distance_squared_to(_center) > 0.01:
		look_at(_center, Vector3.UP)
		if showroom:
			rotate_object_local(Vector3.UP, 0.32)   # Boot rechts neben der Auswahlliste
