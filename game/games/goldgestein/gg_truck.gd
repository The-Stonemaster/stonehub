class_name GGTruck
extends GGVehicle
## Muldenkipper (Dumper D3 als Vorderkipper, Knicklenker K25, starrer Muldenkipper M60).
## Steuerung: linker Stick lenken, R2 Gas, L2 Bremse (im Stand gehalten: rückwärts), rechter Stick hoch/runter:
## Mulde kippen/senken. Die Mulde fängt fallendes Schüttgut (Haufen mit Böschungswinkel), die Ladung ändert
## Masse und Schwerpunkt. Beim Kippen rutscht der Haufen zum offenen Ende und fällt als Schüttgut heraus.

var heap: GGHeap
var bed_angle := 0.0
var bed_def: Dictionary = {}
var cap := 3.0
var tip_dir := 1                 ## +1 Hinterkipper, −1 Vorderkipper
var hinge := Vector3.ZERO        ## Drehpunkt der Mulde (lokal, am Fahrgestell bzw. Vorderwagen)
var bed_center := Vector3.ZERO   ## Mitte des Muldenbodens bei geschlossener Mulde (lokal)
var dumped := 0.0                ## Statistik: insgesamt ausgekippt (m³)
var art: Dictionary = {}         ## Knoten der Darstellung (siehe GGModels)
var _com_t := 0.0
var _mesh_t := 0.0
var _bed_on_front := false


func setup(vid: String, t: GGTerrain, w: Node, with_art := true) -> void:
	setup_body(vid, t, w)
	var d := def
	cap = float(d["cap"])
	bed_def = d["bed"]
	tip_dir = 1 if str(bed_def["tip"]) == "hinten" else -1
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
	var steer_front := 1.0
	for a in axles.size():
		var z := float(axles[a])
		var steers := 1.0 if a == 0 else 0.0
		for s: float in [-1.0, 1.0]:
			add_wheel(Vector3(s * float(d["track"]) * 0.5, 0.0, z), a, s, r, float(d["wheel_w"]), steers * steer_front,
				int(d["drive"][a]) == 1, load, r * 0.32, r * 0.2)
	setup_drive(d["engine"], d["gears"], float(d["top_kmh"]), r, cap * GGDefs.RHO)
	# Kollision: Fahrgestell, Führerhaus, Mulde
	var cab: Vector3 = d["cab"]
	var cz := float(d["cab_z"])
	var chassis := [Vector3(0, r * 0.9, (float(axles[0]) + float(axles[axles.size() - 1])) * 0.5),
		Vector3(float(d["track"]) * 0.75, r * 0.9, wb_len + r * 1.6)]
	var cab_box := [Vector3(0, r * 1.35 + cab.y * 0.5, cz), cab]
	var bs: Vector3 = bed_def["size"]
	var bed_box := [bed_center + Vector3(0, bs.y * 0.5, 0), bs + Vector3(0.2, 0.0, 0.2)]
	add_boxes([chassis, cab_box, bed_box])
	heap = GGHeap.new()
	heap.setup(bs, float(bed_def["cell"]), tip_dir, cap)
	if with_art:
		art = GGModels.build_truck(self)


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
	# Haufen: rutschen, überquellen, beim Kippen ausfließen
	heap.slump()
	if not heap.spill.is_empty():
		for sp: Array in heap.spill:
			var lp: Vector3 = sp[0]
			var wp := _bed_to_world(lp)
			var out := (_bed_to_world(lp + Vector3(signf(lp.x) * 0.3, 0, signf(lp.z) * 0.3)) - wp).normalized()
			world.flow.emit(wp + out * 0.15, linear_velocity + out * 0.8, sp[1], sp[2], sp[3])
		heap.spill.clear()
	if bed_angle > GGHeap.SLIDE_ANGLE and heap.vol > 1e-4:
		var res := heap.tip_flow(bed_angle, dt)
		var v := float(res[0])
		if v > 0.0:
			dumped += v
			var lip := Vector3(0, 0.05, heap.l * 0.5 * tip_dir)
			var c := _bed_to_world(lip)
			var side := (_bed_to_world(lip + Vector3(1, 0, 0)) - c).normalized()
			var down_dir := (_bed_to_world(lip + Vector3(0, 0, tip_dir)) - c).normalized()
			world.flow.emit_spread(c + down_dir * 0.2, side, heap.w * 0.42, linear_velocity + down_dir * 1.6, v,
				float(res[1]), int(res[2]), 0.03 + cap * 0.0012)
	# Ladung → Masse und Schwerpunkt (nicht in jedem Takt)
	_com_t -= dt
	if _com_t <= 0.0 or heap.busy():
		_com_t = 0.25
		heap.update_com()
		var com_body := _bed_to_body(heap.com)
		set_payload(heap.vol * GGDefs.RHO, com_body)
	if art.size() > 0:
		_mesh_t -= dt
		GGModels.update_truck(self, dt, _mesh_t <= 0.0 and heap.dirty)
		if _mesh_t <= 0.0 and heap.dirty:
			_mesh_t = 0.09
			heap.dirty = false


func is_idle() -> bool:
	return absf(in_ry) < 0.15 and not heap.busy() and bed_angle <= 0.0


## Transform des Muldenbodens relativ zum Fahrgestell (mit Kippwinkel und ggf. Knickgelenk).
func bed_transform() -> Transform3D:
	var rot := Basis(Vector3.RIGHT, bed_angle * float(tip_dir))
	var xf := Transform3D(Basis.IDENTITY, hinge) * Transform3D(rot, Vector3.ZERO) * Transform3D(Basis.IDENTITY, bed_center - hinge)
	if _bed_on_front:
		var hz := float(def.get("hinge_z", 0.0))
		xf = Transform3D(Basis(Vector3.UP, steer_angle), Vector3(0, 0, hz)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -hz)) * xf
	return xf


func _bed_to_body(lp: Vector3) -> Vector3:
	return bed_transform() * lp


func _bed_to_world(lp: Vector3) -> Vector3:
	return global_transform * (bed_transform() * lp)


# --- Behälter für fallendes Schüttgut --------------------------------------------------------------------

func world_aabb() -> AABB:
	var c := _bed_to_world(Vector3.ZERO)
	var r := maxf(heap.w, heap.l) * 0.62 + 0.3
	return AABB(c - Vector3(r, 1.0, r), Vector3(r * 2.0, 4.0 + heap.wall, r * 2.0))


func catch_particle(p: Vector3, _v: Vector3, volume: float, g: float, kind: int) -> bool:
	var lp := (global_transform * bed_transform()).affine_inverse() * p
	if not heap.contains_xz(lp):
		return false
	if lp.y < -0.4 or lp.y > heap.surface_at(lp) + 0.12:
		return false
	heap.add(lp, volume, g, kind)
	wake()
	return true


func load_fill() -> float:
	return clampf(heap.vol / cap, 0.0, 1.5)
