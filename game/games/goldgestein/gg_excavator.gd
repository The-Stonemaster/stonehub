class_name GGExcavator
extends GGVehicle
## Kettenbagger mit ISO-Steuerung:
##   linker Stick ↔ Oberwagen schwenken, ↕ Stiel aus/ein · rechter Stick ↕ Ausleger senken/heben, ↔ Löffel ankippen
##   (links) / auskippen (rechts) · L2/R2 linke/rechte Kette vorwärts, L1/R1 rückwärts · Steuerkreuz fahren und drehen ·
##   L3 Fahrstufe · X Arbeitslicht.
##
## Gerechnet wird der ganze Bagger in der C++-Bibliothek (native/goldgestein/bagger.hpp, Vorbild: Bagger Simulator):
## Fahrwerk auf der verformbaren Erde, Hydraulik mit Kraftgrenzen und geteiltem Pumpenstrom, Löffel mit einzelnen Körnern,
## Kippen und Rutschen. Der Starrkörper wird nur mitgeführt, damit andere Fahrzeuge anstoßen. Alle drei Größen sind
## maßstäblich: Kräfte und Löffelinhalt wachsen mit der dritten Potenz.

## Maße in Metern bei Maßstab 1 (wie Bau in bagger.hpp)
const SWING_Y := 1.02
const FOOT := Vector2(0.35, 0.95)     ## Auslegerlager vor / über der Drehkranzmitte
const L_BOOM := 5.70
const L_STICK := 2.92
const L_BUCKET := 1.50
const LIM := [[-0.95, 1.10], [-2.62, -0.55], [-2.45, 0.62]]   ## Ausleger, Stiel (zum Ausleger), Löffel (zum Stiel)

var sc := 1.0                    ## Größe gegenüber dem 22-t-Bagger
var nr := -1                     ## Nummer in der Erdphysik
var s := PackedFloat32Array()    ## Zustand, Reihenfolge siehe bind.cpp (digger)
var swing := 0.0
var q := PackedFloat64Array([0.62, -1.95, -1.1])
var bucket_vol := 0.0
var bucket_gold := 0.0
var bucket_kind := 0
var cap := 1.2
var dug_total := 0.0
var dig_force := 0.0
var rock_hit := false
var blocked_claim := 0
var cutting := 0.0               ## Schaben 0 … 1 (Ton)
var pour := 0.0                  ## Schütten 0 … 1 (Ton)
var impact_hit := 0.0            ## Anschlag an Blech oder Boden (Ton)
var tip := Vector3.ZERO          ## Zahnspitze (Welt)
var light_on := false
var art: Dictionary = {}
var view: GGExcavatorArt
var _asleep := false


func setup(vid: String, t: GGTerrain, w: Node, with_art := true) -> void:
	setup_body(vid, t, w)
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	sc = float(def["sc"])
	mass = 21500.0 * sc * sc * sc
	nr = t.soil.add_digger(uid, sc, 0.0, 0.0, 0.0)
	add_boxes([
		[Vector3(0, 0.45, 0) * sc, Vector3(2.98, 0.86, 4.2) * sc],
		[Vector3(0, 1.75, 0.55) * sc, Vector3(2.7, 1.3, 3.7) * sc],
	])
	_read()
	cap = s[47]
	if with_art:
		view = GGExcavatorArt.new()
		view.name = "Modell"
		add_child(view)
		view.build(self)
		art = {"cab": {"root": view.house, "eye": GGExcavatorArt.SEAT}}


func release() -> void:
	terrain.soil.free_digger(nr)
	nr = -1


func place(p: Vector3, yaw: float) -> void:
	terrain.soil.place_digger(nr, p.x, p.z, yaw)
	_read()
	reset_physics_interpolation()
	if view != null:
		view.pose()
		view.reset_physics_interpolation()


func put_boxes(soil: GGSoil) -> void:
	soil.add_box(uid, global_transform * Transform3D(Basis.IDENTITY, _boxes[0][0]), _boxes[0][1] * 0.5)
	soil.add_box(uid, global_transform * Transform3D(Basis(Vector3.UP, swing), Vector3.ZERO) * Transform3D(Basis.IDENTITY, _boxes[1][0]), _boxes[1][1] * 0.5)


func fill() -> float:
	return clampf(bucket_vol / cap, 0.0, 1.5)


# --- Takt --------------------------------------------------------------------------------------------------

func vehicle_step(dt: float) -> void:
	var drive := in_gas - in_brake
	var turn := in_turn * (0.6 if absf(drive) > 0.1 else 0.8)
	var tl := clampf(in_track_l + drive + turn, -1.0, 1.0)
	var tr := clampf(in_track_r + drive - turn, -1.0, 1.0)
	terrain.soil.drive_digger(nr, PackedFloat32Array([-_dz(in_lx), _dz(in_ry), -_dz(in_ly), _dz(in_rx), tl, tr, 1.0 if in_fast else 0.0, 1.0]))
	var slept := _asleep
	_read()
	if _asleep and slept:
		return
	rock_hit = s[34] > 0.5
	blocked_claim = int(s[35])
	cutting = s[24]
	pour = s[25]
	impact_hit = s[27]
	dig_force = s[28]
	var work := absf(in_lx) + absf(in_ly) + absf(in_rx) + absf(in_ry)
	var trav := (absf(belt[0]) + absf(belt[1])) * 0.25
	pressure = clampf(s[23], 0.0, 1.0) if work + trav > 0.1 or s[23] > 0.4 else 0.0
	engine_load = clampf(s[23] * 0.75 + minf(work, 1.5) * 0.25 + trav * 0.3, 0.0, 1.0)
	engine_rpm = lerpf(engine_rpm, 1800.0 - 160.0 * engine_load if controlled else 900.0, minf(1.0, dt * 3.0))
	if view != null:
		view.pose()


## Zustand aus der Erdphysik übernehmen; der Starrkörper folgt.
func _read() -> void:
	s = terrain.soil.digger(nr)
	var asleep := s[45] > 0.5
	if asleep and _asleep:
		return
	_asleep = asleep
	global_transform = Transform3D(Basis(Vector3(s[3], s[4], s[5]), Vector3(s[6], s[7], s[8]), Vector3(s[9], s[10], s[11])), Vector3(s[0], s[1], s[2]))
	swing = s[12]
	q[0] = s[13]
	q[1] = s[14]
	q[2] = s[15]
	bucket_vol = s[18]
	bucket_gold = s[22]
	bucket_kind = int(s[46])
	dug_total = s[36]
	tip = Vector3(s[41], s[42], s[43])
	belt[0] = s[31]
	belt[1] = s[32]
	speed = Vector3(s[38], s[39], s[40]).length()
	speed_long = (s[31] + s[32]) * 0.5


func is_flipped() -> bool:
	return s[30] > 0.5 or super()


func main_kind() -> int:
	return bucket_kind


## Löffel leeren/füllen (Spielstand)
func set_bucket(v: float, g: float, kind: int) -> void:
	terrain.soil.fill_digger(nr, maxf(0.0, v), maxf(0.0, g), kind)
	_asleep = false
	_read()


func set_pose(sw: float, boom: float, stick: float, bucket: float) -> void:
	terrain.soil.pose_digger(nr, sw, boom, stick, bucket)
	_asleep = false
	_read()


# --- Geometrie (für den Test-Bot) ----------------------------------------------------------------------------

## Gelenkwinkel für die Zahnspitze bei (f vor, u über) dem Auslegerlager mit Löffelwinkel a3 (absolut); leer, wenn unerreichbar
func ik(f: float, u: float, a3: float) -> PackedFloat64Array:
	var a := L_BOOM * sc
	var b := L_STICK * sc
	var wrist := Vector2(f, u) - Vector2(cos(a3), sin(a3)) * L_BUCKET * sc
	var d := wrist.length()
	if d > a + b - 0.01 or d < absf(a - b) + 0.01:
		return PackedFloat64Array()
	var q2 := -acos(clampf((d * d - a * a - b * b) / (2.0 * a * b), -1.0, 1.0))
	var q1 := atan2(wrist.y, wrist.x) - atan2(b * sin(q2), a + b * cos(q2))
	return PackedFloat64Array([q1, q2, wrapf(a3 - q1 - q2, -PI * 1.5, PI * 0.5)])


## Wie ik(), aber nur innerhalb der Gelenkanschläge; probiert Löffelwinkel um a3 herum (±0,8 rad).
func ik_limited(f: float, u: float, a3: float) -> PackedFloat64Array:
	for k in 17:
		var t := ik(f, u, a3 + 0.1 * ((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0))
		if t.is_empty():
			continue
		if range(3).all(func(j: int) -> bool: return t[j] >= LIM[j][0] and t[j] <= LIM[j][1]):
			return t
	return PackedFloat64Array()


## Stick-Eingaben, die die Gelenke Richtung Ziel bewegen. Rückgabe: Restfehler (rad)
func steer_to(target: PackedFloat64Array, swing_target: float, gain := 3.0) -> float:
	var e := [target[0] - q[0], target[1] - q[1], target[2] - q[2], wrapf(swing_target - swing, -PI, PI)]
	var vs := float(s[33]) if s.size() > 33 else 0.0
	var u := []
	for v: float in e:
		if u.size() == 3:
			v -= vs * 0.4                              # das Drehwerk braucht Bremsweg
		u.append(clampf(v * gain + signf(v) * 0.2, -1.0, 1.0) if absf(v) > 0.015 else 0.0)
	in_ry = u[0]
	in_ly = -u[1]
	in_rx = u[2]
	in_lx = -u[3]
	return absf(e[0]) + absf(e[1]) + absf(e[2]) + absf(e[3]) + absf(vs) * 0.1
