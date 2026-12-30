class_name GGCamera
extends Camera3D
## Kamera von Goldgestein:
##   Verfolger  schräg hinter dem Fahrzeug (beim Bagger hinter dem Oberwagen), folgt weich; Umsehen (R3) mit dem
##              rechten Stick dreht um das Fahrzeug, Steuerkreuz ↑/↓ zoomt. Bleibt über dem Gelände.
##   Kabine     Augpunkt des Fahrers im Führerhaus, umsehen wie oben. Im Bagger folgt der Blick dem Löffel.
##   Flug       langsamer Rundflug über den Steinbruch (Titelbild).
## Folgt den weich gezeichneten (interpolierten) Fahrzeuglagen.

enum Mode { CHASE, CAB, FLY }

var mode := Mode.FLY
var target: GGVehicle
var terrain: GGTerrain
var look_yaw := 0.0                ## Umsehen (rad), zusätzlich zur Fahrzeugrichtung
var look_pitch := 0.0
var zoom := 1.0
var fly_t := 0.0
var _yaw := 0.0
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _snap := true
var _aim := Vector2.ZERO            ## Blick im Führerhaus (Gieren, Nicken), folgt dem Löffel


func _ready() -> void:
	fov = 62.0
	near = 0.06
	far = 1100.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func set_target(v: GGVehicle, m := Mode.CHASE) -> void:
	target = v
	mode = m
	look_yaw = 0.0
	look_pitch = 0.0
	_snap = true


func toggle_cab() -> void:
	if target == null:
		return
	mode = Mode.CAB if mode == Mode.CHASE else Mode.CHASE
	look_yaw = 0.0
	look_pitch = 0.0
	_snap = true


## Größe des Fahrzeugs (für Abstand der Verfolgerkamera)
static func vehicle_size(v: GGVehicle) -> float:
	var d := v.def
	match str(d["type"]):
		"bagger":
			return 7.4 * float(d["sc"])
		"raupe":
			return float(d["track_len"]) * 1.4
	var axles: Array = d["axles"]
	return absf(float(axles[axles.size() - 1]) - float(axles[0])) * 1.25 + float(d["wheel_r"]) * 3.0


## Richtung, in die die Verfolgerkamera schaut (Bagger: Oberwagen)
func _heading(xf: Transform3D) -> float:
	var f := -xf.basis.z
	var yaw := atan2(-f.x, -f.z)
	if target is GGExcavator:
		yaw += (target as GGExcavator).swing
	return yaw


func update_cam(dt: float, look_x: float, look_y: float, zoom_in: float) -> void:
	if mode == Mode.FLY or target == null or not is_instance_valid(target):
		_fly(dt)
		return
	look_yaw = wrapf(look_yaw - look_x * 2.2 * dt, -PI, PI)
	if mode == Mode.CAB:
		look_pitch = clampf(look_pitch - look_y * 1.6 * dt, -1.0, 0.9)
		look_yaw = clampf(look_yaw, -2.6, 2.6)
		_cab(dt)
		return
	look_pitch = clampf(look_pitch + look_y * 1.2 * dt, -0.35, 0.9)
	zoom = clampf(zoom - zoom_in * 1.2 * dt, 0.45, 2.2)
	var xf := target.get_global_transform_interpolated()
	var size := vehicle_size(target)
	var want_yaw := _heading(xf) + look_yaw
	if _snap:
		_yaw = want_yaw
	else:
		_yaw = lerp_angle(_yaw, want_yaw, minf(1.0, dt * 2.6))
	var dist := (5.5 + size * 0.95) * zoom
	var pitch := 0.32 + look_pitch
	var c := xf.origin + Vector3(0, size * 0.32 + 1.0, 0)
	var off := Vector3(sin(_yaw), 0, cos(_yaw)) * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0)
	var p := c + off
	if terrain != null:
		var gh := terrain.height_at(p.x, p.z)
		p.y = maxf(p.y, gh + 1.2)
		# zwischen Fahrzeug und Kamera nicht unter den Boden tauchen
		var mid := c.lerp(p, 0.5)
		var gm := terrain.height_at(mid.x, mid.z)
		if gm + 1.0 > mid.y:
			p.y += (gm + 1.0 - mid.y) * 2.0
	if _snap:
		_pos = p
		_look = c
		_snap = false
	else:
		var k := minf(1.0, dt * 7.0)
		_pos = _pos.lerp(p, k)
		_look = _look.lerp(c, minf(1.0, dt * 10.0))
	global_position = _pos
	if _pos.distance_to(_look) > 0.01:
		look_at(_look, Vector3.UP)


func _cab(dt: float) -> void:
	var cab: Dictionary = target.get("art").get("cab", {}) if target.get("art") is Dictionary else {}
	if cab.is_empty():
		mode = Mode.CHASE
		return
	var root := cab["root"] as Node3D
	var eye: Vector3 = cab["eye"]
	var xf := root.get_global_transform_interpolated() if root.is_inside_tree() else root.global_transform
	var aim := Vector2(0.0, -0.29)               # Straße und oberer Teil der Instrumente im Bild
	if target is GGExcavator:                       # Blick folgt dem Löffel
		var l := xf.affine_inverse() * (target as GGExcavator).tip - eye
		aim = Vector2(clampf(-atan2(l.x, -l.z) * 0.45, -0.25, 0.25), clampf(atan2(l.y, Vector2(l.x, l.z).length()) * 0.55 - 0.10, -0.80, 0.22))
	_aim = aim if _snap else _aim.lerp(aim, minf(1.0, dt * 4.0))
	_snap = false
	var b := xf.basis.orthonormalized() * Basis(Vector3.UP, look_yaw + _aim.x) * Basis(Vector3.RIGHT, _aim.y + look_pitch)
	global_transform = Transform3D(b, xf * (eye + Vector3(0, 0, -0.05)))
	fov = 75.0


func _fly(dt: float) -> void:
	fly_t += dt
	fov = 62.0
	var a := fly_t * 0.045
	var c := Vector3(10, 0, 0)
	var p := c + Vector3(cos(a) * 75.0, 38.0 + sin(fly_t * 0.11) * 6.0, sin(a) * 75.0)
	global_position = p
	look_at(c + Vector3(0, -4, 0), Vector3.UP)


func _process(_dt: float) -> void:
	if mode != Mode.CAB:
		fov = lerpf(fov, 62.0, 0.2)
