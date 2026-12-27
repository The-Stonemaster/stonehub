class_name GGWorld
extends Node3D
## Die Spielwelt: Gelände (Physik in GGTerrain/GGSoil, Bild in GGTerrainView), Fahrzeuge, Waschanlage.
## Im festen Takt (vor den Fahrzeugen): Bleche der Fahrzeuge anmelden, Erde rechnen, Anlage; je Bild: Darstellung.

var map: GGMap
var terrain: GGTerrain
var view: GGTerrainView
var plant: GGPlant                 ## optional: wird im Takt mitgerechnet
var vehicles: Array[GGVehicle] = []
var with_art := true
var soil_us := 0
var plant_us := 0
var cam_pos := Vector3(0, 30, 60)
var auto_step := true
var _next_uid := 1


func build(p_with_art := true) -> void:
	with_art = p_with_art
	map = GGMap.new()
	terrain = map.generate()
	if with_art:
		view = GGTerrainView.new()
		view.name = "Gelaende"
		add_child(view)
		view.build(terrain)


func spawn(vid: String, pos: Vector3, yaw: float) -> GGVehicle:
	var v: GGVehicle
	match str(GGDefs.vehicle(vid)["type"]):
		"bagger":
			v = GGExcavator.new()
		"kipper":
			v = GGTruck.new()
		"lader":
			v = GGLoader.new()
		_:
			v = GGDozer.new()
	v.uid = _next_uid
	_next_uid += 1
	v.name = "%s_%d" % [vid, v.uid]
	v.setup(vid, terrain, self, with_art)
	add_child(v)
	v.place(pos, yaw)
	vehicles.append(v)
	return v


func remove_vehicle(v: GGVehicle) -> void:
	vehicles.erase(v)
	v.set_physics_process(false)
	v.release()
	v.queue_free()


func _physics_process(dt: float) -> void:
	if auto_step:
		step(dt)


func step(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var soil := terrain.soil
	soil.clear_boxes()
	for v in vehicles:
		v.put_boxes(soil)
	if plant != null:
		plant.open_bins()
	soil.tick(dt)
	var t1 := Time.get_ticks_usec()
	soil_us = t1 - t0
	if plant != null:
		plant.collect()
		plant.step(dt)
	plant_us = Time.get_ticks_usec() - t1


func reset_terrain() -> void:
	terrain.reset()
	if view != null:
		view.refresh_all(cam_pos)


## Erster freier Stellplatz auf dem Hof (x, z); sind alle belegt, der Platz am Rand.
func free_parking() -> Vector2:
	for p3: Vector3 in GGMap.PARKING:
		var p := Vector2(p3.x, p3.z)
		if _parking_free(p):
			return p
	return Vector2(GGMap.YARD_RECT.get_center().x, GGMap.YARD_RECT.end.y - 3.0)


func free_parking_count() -> int:
	var n := 0
	for p3: Vector3 in GGMap.PARKING:
		if _parking_free(Vector2(p3.x, p3.z)):
			n += 1
	return n


func _parking_free(p: Vector2) -> bool:
	for v in vehicles:
		var q := v.global_position
		if Vector2(q.x, q.z).distance_to(p) < 3.5:
			return false
	return true


func _process(_dt: float) -> void:
	if view != null:
		view.update_view(cam_pos)
