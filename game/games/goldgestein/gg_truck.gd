class_name GGTruck
extends GGVehicle
## Muldenkipper (Dumper D3 als Vorderkipper, Knicklenker K25, starrer Muldenkipper M60).
## Steuerung: linker Stick lenken, R2 Gas, L2 Bremse (im Stand gehalten: rückwärts), rechter Stick hoch/runter:
## Mulde kippen/senken. Die Mulde ist ein eigener kleiner Haufen in der Erdphysik: Sie fängt fallende Körner, die
## Ladung ändert Masse und Schwerpunkt, beim Kippen rutscht sie zum offenen Ende und fällt als Körner heraus.

const SLIDE_ANGLE := 0.36        ## ab ca. 21° rutscht Kies auf Stahl

var load_vol := 0.0              ## Ladung (m³), Gold darin (g) und überwiegende Art
var load_gold := 0.0
var load_kind := 0
var load_busy := false
var bed_angle := 0.0
var bed_def: Dictionary = {}
var cap := 3.0
var tip_dir := 1                 ## +1 Hinterkipper, −1 Vorderkipper
var hinge := Vector3.ZERO        ## Drehpunkt der Mulde (lokal, am Fahrgestell bzw. Vorderwagen)
var bed_center := Vector3.ZERO   ## Mitte des Muldenbodens bei geschlossener Mulde (lokal)
var tail_h := 0.4                 ## Höhe der Bordwand am Kippende
var dumped := 0.0                ## Statistik: insgesamt ausgekippt (m³)
var pour := 0.0                  ## Schüttstrom aus der Mulde (m³/s, Ton)
var filling := 0.0               ## Schüttstrom in die Mulde (m³/s, Ton)
var art: Dictionary = {}         ## Führerhaus und Augpunkt für die Kamera
var view: GGVehicleArt
var nr := -1                     ## Nummer der Mulde in der Erdphysik
var _com := Vector3.ZERO
var _bed_on_front := false
var _heap_dirty := true
var _bed_boxes: Array = []


func setup(vid: String, t: GGTerrain, w: Node, with_art := true) -> void:
	setup_body(vid, t, w)
	var d := def
	cap = float(d["cap"])
	bed_def = d["bed"]
	tip_dir = 1 if str(bed_def["tip"]) == "hinten" else -1
	tail_h = bed_def["size"].y * (0.55 if tip_dir > 0 else 1.0)
	hinge = bed_def["hinge"]
	bed_center = bed_def["pos"]
	_bed_on_front = str(d["steer_mode"]) == "knick" and tip_dir < 0
	var r := float(d["wheel_r"])
	var m := float(d["mass"])
	var axles: Array = d["axles"]
	var wb_len := absf(float(axles[axles.size() - 1]) - float(axles[0]))
	var size := Vector3(float(d["track"]) + 0.4, r * 1.6, wb_len + r * 2.4)
	set_base_mass(m, Vector3(0, r * 0.65, (float(axles[0]) + float(axles[axles.size() - 1])) * 0.5 * 0.2), size)
	# Räder: Last je Rad für halbe Nutzlast ausgelegt
	var load := (m + cap * GGDefs.RHO * 0.5) * G / float(axles.size() * 2)
	for a in axles.size():
		var z := float(axles[a])
		for s: float in [-1.0, 1.0]:
			add_wheel(Vector3(s * float(d["track"]) * 0.5, 0.0, z), a, s, r, float(d["wheel_w"]), 1.0 if a == 0 else 0.0,
				int(d["drive"][a]) == 1, load, r * 0.32, r * 0.2)
	setup_drive(d["engine"], d["gears"], float(d["top_kmh"]), r, cap * GGDefs.RHO)
	# Kollision: Fahrgestell, Führerhaus, Mulde
	var cab: Vector3 = d["cab"]
	var z0 := float(d["nose"])
	var z1 := float(axles[axles.size() - 1]) + r * 0.8
	var chassis := [Vector3(0, r * 0.9, (z0 + z1) * 0.5), Vector3(float(d["track"]) * 0.75, r * 0.9, z1 - z0)]
	var cab_box := [d["cab_at"] + Vector3(0, cab.y * 0.5, 0), cab]
	var bs: Vector3 = bed_def["size"]
	var bed_box := [bed_center + Vector3(0, bs.y * 0.5, 0), bs + Vector3(0.2, 0.0, 0.2)]
	add_boxes([chassis, cab_box, bed_box])
	_boxes = [chassis, cab_box]            # die Mulde ist oben offen und bekommt eigene Bleche
	_bed_boxes = [
		[Vector3(0, -0.12, 0), Vector3(bs.x + 0.14, 0.2, bs.z)],
		[Vector3(-bs.x * 0.5 - 0.06, bs.y * 0.5, 0), Vector3(0.12, bs.y, bs.z)],
		[Vector3(bs.x * 0.5 + 0.06, bs.y * 0.5, 0), Vector3(0.12, bs.y, bs.z)],
		[Vector3(0, bs.y * 0.62, (-bs.z * 0.5 - 0.06) * tip_dir), Vector3(bs.x + 0.14, bs.y * 1.25, 0.12)]]
	nr = t.soil.add_bed(uid, bs, tail_h, tip_dir, 0.002 + cap * 0.0008)
	if with_art:
		view = GGVehicleArt.build(self)
		art = {"cab": {"root": view.cab, "eye": view.eye}}


func release() -> void:
	terrain.soil.free_bed(nr)
	nr = -1


func put_boxes(soil: GGSoil) -> void:
	super(soil)
	var xf := global_transform * bed_transform()
	for b in _bed_boxes:
		soil.add_box(uid, xf * Transform3D(Basis.IDENTITY, b[0]), b[1] * 0.5)


## Ladung setzen (Spielstand, Tests)
func set_load(vol: float, gold: float, kind: int) -> void:
	terrain.soil.fill_bed(nr, maxf(0.0, vol), maxf(0.0, gold), kind)
	_read_bed(0.0)
	wake()


# --- Takt ------------------------------------------------------------------------------------------------

func vehicle_step(dt: float) -> void:
	steer_wheels(dt, -clampf(in_lx, -1.0, 1.0) * float(def["max_steer"]) * lerpf(1.0, 0.55, clampf(absf(speed_long) / 12.0, 0.0, 1.0)))
	drive_wheels(dt)
	# Mulde: rechter Stick hoch = kippen, runter = senken
	var rate := float(bed_def["rate"])
	var cmd := -clampf(in_ry, -1.0, 1.0)
	if absf(cmd) > 0.15:
		bed_angle = clampf(bed_angle + cmd * rate * dt * (1.6 if cmd < 0.0 else 1.0), 0.0, float(bed_def["max_angle"]))
		wake()
	pressure = clampf(payload_kg / (cap * GGDefs.RHO) * 0.8, 0.0, 1.0) if absf(cmd) > 0.15 and bed_angle > 0.0 else 0.0
	terrain.soil.set_bed(nr, global_transform * bed_transform(), bed_angle, linear_velocity)
	_read_bed(dt)
	set_payload(load_vol * GGDefs.RHO, _bed_to_body(_com))
	if view != null:
		view.pose()


func _read_bed(dt: float) -> void:
	var b := terrain.soil.bed(nr)
	var before := load_vol
	var out := b[6] - dumped
	load_vol = b[0]
	load_gold = b[1]
	load_kind = int(b[2])
	_com = Vector3(b[3], b[4], b[5])
	dumped = b[6]
	load_busy = b[7] > 0.5
	_heap_dirty = _heap_dirty or b[8] > 0.5
	if dt > 0.0:
		pour = lerpf(pour, out / dt, minf(1.0, dt * 8.0))
		filling = lerpf(filling, maxf(0.0, load_vol - before + out) / dt, minf(1.0, dt * 8.0))
	if load_vol > before + 0.001:
		wake()


func _process(_dt: float) -> void:
	if _heap_dirty and view != null:
		_heap_dirty = false
		view.update_heap(self)


func is_idle() -> bool:
	return absf(in_ry) < 0.15 and not load_busy and bed_angle <= 0.0


## Transform des Muldenbodens relativ zum Fahrgestell (mit Kippwinkel und ggf. Knickgelenk).
func bed_transform() -> Transform3D:
	var rot := Basis(Vector3.RIGHT, bed_angle * float(tip_dir))
	var xf := Transform3D(rot, hinge) * Transform3D(Basis.IDENTITY, bed_center - hinge)
	if _bed_on_front:
		var hz := float(def.get("hinge_z", 0.0))
		xf = Transform3D(Basis(Vector3.UP, steer_angle), Vector3(0, 0, hz)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -hz)) * xf
	return xf


func _bed_to_body(lp: Vector3) -> Vector3:
	return bed_transform() * lp


func load_fill() -> float:
	return clampf(load_vol / cap, 0.0, 1.5)
