class_name GGWorld
extends Node3D
## Die Spielwelt: Gelände (Daten und Darstellung), Schüttgut im Flug, Fahrzeuge, Waschanlage.
## Im festen Takt: Teilchen, Rutschen, Anlage; je Bild: Darstellung.

var map: GGMap
var terrain: GGTerrain
var view: GGTerrainView
var flow: GGFlow
var plant: GGPlant                 ## optional: wird im Takt mitgerechnet
var vehicles: Array[GGVehicle] = []
var with_art := true
var slump_us := 0
var flow_us := 0
var plant_us := 0
var cam_pos := Vector3(0, 30, 60)
var auto_step := true
var _next_uid := 1


func build(p_with_art := true) -> void:
	with_art = p_with_art
	map = GGMap.new()
	terrain = map.generate()
	flow = GGFlow.new()
	flow.name = "Schuettgut"
	add_child(flow)
	flow.setup(terrain)
	if with_art:
		view = GGTerrainView.new()
		view.name = "Gelaende"
		view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(view)
		view.build(terrain)


func spawn(vid: String, pos: Vector3, yaw: float) -> GGVehicle:
	var d := GGDefs.vehicle(vid)
	var v: GGVehicle
	match str(d["type"]):
		"bagger":
			var e := GGExcavator.new()
			e.setup(vid, terrain, self, with_art)
			v = e
		"kipper":
			var t := GGTruck.new()
			t.setup(vid, terrain, self, with_art)
			v = t
			flow.sinks.append(t)
		"lader":
			var l := GGLoader.new()
			l.setup(vid, terrain, self, with_art)
			v = l
		_:
			var z := GGDozer.new()
			z.setup(vid, terrain, self, with_art)
			v = z
	v.uid = _next_uid
	_next_uid += 1
	v.name = "%s_%d" % [vid, v.uid]
	add_child(v)
	v.place(pos, yaw)
	vehicles.append(v)
	return v


func remove_vehicle(v: GGVehicle) -> void:
	vehicles.erase(v)
	flow.sinks.erase(v)
	v.queue_free()


func _physics_process(dt: float) -> void:
	if auto_step:
		step(dt)


func step(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	flow.step(dt)
	var t1 := Time.get_ticks_usec()
	terrain.slump_step()
	var t2 := Time.get_ticks_usec()
	flow_us = t1 - t0
	slump_us = t2 - t1
	if plant != null:
		plant.step(dt)
	plant_us = Time.get_ticks_usec() - t2


func reset_terrain() -> void:
	terrain.reset()
	flow.count = 0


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
	flow.update_visual()
