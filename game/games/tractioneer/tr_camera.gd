class_name TRCamera
extends Camera3D
## Kamera hinter dem LKW (3rd Person wie in gängigen Offroad-Simulationen): Der rechte Stick dreht sie um den LKW; nach
## kurzer Zeit ohne Eingabe schwenkt sie bei Fahrt langsam wieder hinter das Fahrzeug. R3 = nah/fern.
## In der Fahrzeugwahl kreist sie langsam um den LKW (Schaufenster).
## Folgt der interpolierten Lage des LKW in jedem Bild (nicht im Physiktakt) → ruckelfrei auch bei
## begrenzter Bildrate.

const YAW_RATE := 2.3
const PITCH_RATE := 1.5
const PITCH_MIN := -0.05
const PITCH_MAX := 1.15

var truck: TRVehicle
var world: TRWorld
var yaw := 0.0
var pitch := 0.3
var zoom_far := false
var showroom := false
var _idle := 10.0
var _dist := 10.0
var _center := Vector3.ZERO


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = 62.0
	near = 0.1
	far = 1200.0


func truck_yaw() -> float:
	var fwd := -truck.get_global_transform_interpolated().basis.z
	return atan2(-fwd.x, -fwd.z)


func target_distance() -> float:
	var d: Array = truck.def["camera_dist"]
	return float(d[1]) if zoom_far else float(d[0])


## Sofort hinter den LKW (nach Start, Zurücksetzen, Fahrzeugwechsel).
func snap_behind() -> void:
	if truck == null:
		return
	yaw = truck_yaw()
	pitch = 0.3
	_dist = target_distance()
	_center = _focus()
	_idle = 10.0
	update_view(0.0, Vector2.ZERO)


func _focus() -> Vector3:
	return truck.get_global_transform_interpolated().origin + Vector3(0.0, 1.5, 0.0)


func update_view(delta: float, look: Vector2) -> void:
	if truck == null:
		return
	var target_d := target_distance()
	if showroom:
		yaw += delta * 0.22
		pitch = lerpf(pitch, 0.17, 1.0 - exp(-2.0 * delta))
		target_d *= 0.92
	else:
		if look.length() > 0.12:
			yaw -= look.x * YAW_RATE * delta
			pitch = clampf(pitch + look.y * PITCH_RATE * delta, PITCH_MIN, PITCH_MAX)
			_idle = 0.0
		else:
			_idle += delta
		if _idle > 1.6 and truck.speed > 1.2:
			yaw = lerp_angle(yaw, truck_yaw(), 1.0 - exp(-1.4 * delta))
	_dist = lerpf(_dist, target_d, 1.0 - exp(-4.0 * delta)) if delta > 0.0 else target_d
	var focus := _focus()
	_center = _center.lerp(focus, 1.0 - exp(-20.0 * delta)) if delta > 0.0 else focus
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * _dist
	var pos := _center + off
	if world != null:
		pos.y = maxf(pos.y, world.height_at(pos.x, pos.z) + 0.7)
	global_position = pos
	if pos.distance_squared_to(_center) > 0.01:
		look_at(_center, Vector3.UP)
		if showroom:
			rotate_object_local(Vector3.UP, 0.3)  # LKW rechts neben der Auswahlliste zeigen
