class_name SSWorld
extends Node3D
## Lädt die endlose Welt um das Boot herum nach: Räume im Umkreis von 135 m werden geplant (Hauptthread)
## und in Hintergrund-Threads gebaut, fertige Räume eingehängt (Netze, Kollision, Gischt), ferne Räume
## (über 200 m) wieder entfernt. Der Nebel endet vorher – man sieht nie ins Leere.

signal room_added(room: SSGen.Room)
signal room_removed(room: SSGen.Room)

const BUILD_RADIUS := 135.0
const DROP_RADIUS := 200.0
const MAX_JOBS := 2
const APPLY_BUDGET_USEC := 3500
const MIST_RANGE := 70.0

var gen: SSGen
var water: SSWater
var built := {}          ## Raum-ID → Built
var _jobs: Array[Job] = []
var _queued := {}        ## Raum-ID → true (Auftrag läuft)
var focus := Vector3.ZERO
var _scan_t := 0.0
var _last_scan := Vector3(INF, 0, INF)
var stats := {"rooms": 0, "built": 0, "build_us": 0, "apply_us_max": 0, "tris": 0}


class Job extends RefCounted:
	var room: SSGen.Room
	var task := -1
	var result: Dictionary = {}
	var usec := 0

	func run() -> void:
		var t0 := Time.get_ticks_usec()
		result = SSRoomBuilder.build(room)
		usec = Time.get_ticks_usec() - t0


class Built extends RefCounted:
	var room: SSGen.Room
	var node: Node3D
	var falls: Array[Vector4] = []
	var mist: Array[CPUParticles3D] = []
	var tris := 0
	var pending: Array = []      ## noch nicht eingehängte Geometrie-Stücke (je ein Bild)


func setup(seed_v: int, water_ref: SSWater) -> void:
	name = "Welt"
	gen = SSGen.new(seed_v)
	water = water_ref
	water.flow_provider = self


## Neue Welt (andere Saat): alles entfernen.
func reset(seed_v: int) -> void:
	for j in _jobs:
		WorkerThreadPool.wait_for_task_completion(j.task)
	_jobs.clear()
	_queued.clear()
	for id: int in built.keys():
		_remove(id)
	gen = SSGen.new(seed_v)
	_last_scan = Vector3(INF, 0, INF)


## Alles im Umkreis sofort bauen (beim Laden, mit Ladebildschirm).
func build_all(center: Vector3) -> void:
	focus = center
	for r in gen.rooms_near(Vector2(center.x, center.z), BUILD_RADIUS):
		if built.has(r.id):
			continue
		gen.plan(r)
		var t0 := Time.get_ticks_usec()
		var res := SSRoomBuilder.build(r)
		stats["build_us"] += Time.get_ticks_usec() - t0
		_apply(r, res)
	for id: int in built:
		var b: Built = built[id]
		while not b.pending.is_empty():
			_apply_chunk(b)
	_last_scan = center


func update(center: Vector3, delta: float) -> void:
	focus = center
	_apply_finished()
	_scan_t -= delta
	if _scan_t <= 0.0 or center.distance_to(_last_scan) > 12.0:
		_scan_t = 0.5
		_scan(center)
	_update_mist(center)


func _scan(center: Vector3) -> void:
	_last_scan = center
	var c2 := Vector2(center.x, center.z)
	var want := gen.rooms_near(c2, BUILD_RADIUS)
	want.sort_custom(func(a: SSGen.Room, b: SSGen.Room) -> bool:
		return _room_dist(a, c2) < _room_dist(b, c2))
	for r in want:
		if built.has(r.id) or _queued.has(r.id):
			continue
		if _jobs.size() >= MAX_JOBS:
			break
		gen.plan(r)
		var j := Job.new()
		j.room = r
		# niedrige Priorität: Jolt rechnet seine Physik-Aufgaben im selben Thread-Pool
		j.task = WorkerThreadPool.add_task(j.run, false, "Schwimmstein")
		_jobs.append(j)
		_queued[r.id] = true
	# Ferne Räume entfernen
	var drop: Array[int] = []
	for id: int in built:
		var b: Built = built[id]
		if _room_dist(b.room, c2) > DROP_RADIUS:
			drop.append(id)
	for id in drop:
		_remove(id)
	if randf() < 0.05:
		gen.prune(c2, DROP_RADIUS + 400.0)


static func _room_dist(r: SSGen.Room, p: Vector2) -> float:
	var rect := Rect2(r.x0(), r.z0(), r.x1() - r.x0(), r.z1() - r.z0())
	var q := Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
	return q.distance_to(p)


func _apply_finished() -> void:
	var t0 := Time.get_ticks_usec()
	# zuerst ausstehende Stücke bereits eingehängter Räume (nächste zuerst), mindestens eins je Bild
	var done_one := false
	for id: int in built:
		var b: Built = built[id]
		while not b.pending.is_empty() and (not done_one or Time.get_ticks_usec() - t0 < APPLY_BUDGET_USEC):
			_apply_chunk(b)
			done_one = true
		if Time.get_ticks_usec() - t0 > APPLY_BUDGET_USEC:
			stats["apply_us_max"] = maxi(int(stats["apply_us_max"]), Time.get_ticks_usec() - t0)
			return
	var i := 0
	while i < _jobs.size():
		var j: Job = _jobs[i]
		if not WorkerThreadPool.is_task_completed(j.task):
			i += 1
			continue
		WorkerThreadPool.wait_for_task_completion(j.task)
		_jobs.remove_at(i)
		_queued.erase(j.room.id)
		stats["build_us"] += j.usec
		if not built.has(j.room.id) and _room_dist(j.room, Vector2(focus.x, focus.z)) < DROP_RADIUS:
			_apply(j.room, j.result)
		if Time.get_ticks_usec() - t0 > APPLY_BUDGET_USEC:
			break
	stats["apply_us_max"] = maxi(int(stats["apply_us_max"]), Time.get_ticks_usec() - t0)


## Wartet auf alle laufenden Aufträge und hängt die Räume ein (Tests).
func finish_jobs() -> void:
	var list := _jobs.duplicate()
	_jobs.clear()
	for j: Job in list:
		WorkerThreadPool.wait_for_task_completion(j.task)
		_queued.erase(j.room.id)
		stats["build_us"] += j.usec
		if not built.has(j.room.id):
			_apply(j.room, j.result)


func _apply(r: SSGen.Room, res: Dictionary) -> void:
	var b := Built.new()
	b.room = r
	var node := Node3D.new()
	node.name = "Raum_%d" % r.id
	add_child(node)
	b.node = node
	b.tris = int(res["tris"])
	b.pending = (res["chunks"] as Array).duplicate()
	var fall_arr: Array = res["fall"]
	if not fall_arr.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "Wasserfaelle"
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fall_arr)
		mi.mesh = am
		mi.material_override = SSArt.waterfall()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = SSArt.LAYER_WORLD
		node.add_child(mi)
	var shaft_arr: Array = res["shaft"]
	if not shaft_arr.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "Lichtkegel"
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shaft_arr)
		mi.mesh = am
		mi.material_override = SSArt.shaft()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = SSArt.LAYER_FX
		node.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Kollision"
	body.collision_layer = 1
	body.collision_mask = 0
	for s: Dictionary in res["shapes"]:
		var cs := CollisionShape3D.new()
		if str(s["k"]) == "box":
			var bs := BoxShape3D.new()
			bs.size = s["s"]
			cs.shape = bs
		else:
			var cy := CylinderShape3D.new()
			cy.radius = float(s["r"])
			cy.height = float(s["h"])
			cs.shape = cy
		cs.position = s["c"]
		body.add_child(cs)
	node.add_child(body)
	for f: Vector4 in res["falls"]:
		b.falls.append(f)
		water.falls.append(f)
		b.mist.append(_make_mist(node, f))
	built[r.id] = b
	stats["rooms"] = built.size()
	stats["built"] += 1
	stats["tris"] += b.tris
	room_added.emit(r)


## Hängt das nächste Geometrie-Stück eines Raums ein.
func _apply_chunk(b: Built) -> void:
	var arr: Array = b.pending.pop_front()
	if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "Halle"
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	mi.material_override = SSArt.world()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = SSArt.LAYER_WORLD
	b.node.add_child(mi)


func _remove(id: int) -> void:
	var b: Built = built[id]
	for f in b.falls:
		water.falls.erase(f)
	stats["tris"] -= b.tris
	built.erase(id)
	room_removed.emit(b.room)
	b.node.queue_free()
	stats["rooms"] = built.size()


func _make_mist(parent: Node3D, f: Vector4) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Gischt"
	p.position = Vector3(f.x, 0.05, f.y)
	p.amount = 26
	p.lifetime = 1.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = f.z + 0.15
	p.emission_ring_inner_radius = f.z - 0.25
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, -0.9, 0)
	p.damping_min = 0.6
	p.damping_max = 1.2
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.8
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.5))
	sc.add_point(Vector2(1.0, 1.4))
	p.scale_amount_curve = sc
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.15, Color(0.95, 0.98, 1.0, 0.42 * f.w))
	grad.add_point(0.6, Color(0.95, 0.98, 1.0, 0.22 * f.w))
	p.color_ramp = grad
	var qm := QuadMesh.new()
	qm.size = Vector2(1.1, 1.1)
	qm.material = SSArt.mist()
	p.mesh = qm
	p.layers = SSArt.LAYER_FX
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.local_coords = false
	parent.add_child(p)
	return p


func _update_mist(center: Vector3) -> void:
	for id: int in built:
		var b: Built = built[id]
		for i in b.mist.size():
			var f := b.falls[i]
			var on := Vector2(f.x - center.x, f.y - center.z).length() < MIST_RANGE
			var p := b.mist[i]
			if p.emitting != on:
				p.emitting = on
				p.visible = on


# --- Abfragen ---------------------------------------------------------------------------

## Strömung in Kanälen (für SSWater.current_q): nur auf dem Wasser zwischen den Stegen, an den Enden weich auslaufend.
func flow_at(x: float, z: float) -> Vector2:
	var r := gen.room_at(x, z)
	if r.type != SSGen.T.CANAL or r.flow == Vector2.ZERO:
		return Vector2.ZERO
	var inn := r.inner()
	var along := 0.0
	var a0 := 0.0
	var a1 := 0.0
	if r.axis == 0:
		along = x
		a0 = inn.position.x
		a1 = inn.end.x
	else:
		along = z
		a0 = inn.position.y
		a1 = inn.end.y
	var taper := clampf((along - a0) / 8.0, 0.0, 1.0) * clampf((a1 - along) / 8.0, 0.0, 1.0)
	return r.flow * taper


func room_at(x: float, z: float) -> SSGen.Room:
	return gen.room_at(x, z)


func triangle_count() -> int:
	return int(stats["tris"])


func _exit_tree() -> void:
	for j in _jobs:
		WorkerThreadPool.wait_for_task_completion(j.task)
	_jobs.clear()
