class_name SLCarView
extends Node3D
## Darstellung eines Autos: Modell, lenkende und federnde Räder, Bremslicht, Scheinwerfer, Auspuffflammen,
## glühende Bremsscheiben, Schattenscheibe. Wird je Bild zwischen zwei Takten gemischt gestellt.

var car: SLCar
var body: Node3D
var wheels: Array[Node3D] = []
var spin_nodes: Array[Node3D] = []
var steer_node: Node3D
var tail_mat: StandardMaterial3D
var heat_mat: StandardMaterial3D
var flames: Array[MeshInstance3D] = []
var spots: Array[SpotLight3D] = []
var flame_t := 0.0
var pose := Transform3D.IDENTITY
var _paint: MeshInstance3D
var _comp := PackedFloat32Array([0, 0, 0, 0])
var _shadow: MeshInstance3D
var _shadow_scale := Vector3.ONE


func setup(p_car: SLCar, lack := 0, night := false) -> void:
	car = p_car
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for c in get_children():
		c.queue_free()
	wheels.clear()
	spin_nodes.clear()
	flames.clear()
	spots.clear()
	var m := SLCarModel.build(car.id)
	body = Node3D.new()
	add_child(body)
	var z0 := (car.att[0].z + car.att[2].z) * 0.5
	var root := Node3D.new()
	root.position = Vector3(0, -float(car.d["h"]), z0)
	body.add_child(root)
	_paint = _mi(root, m["paint"], SLArt.paint(car.id, lack))
	_mi(root, m["parts"], SLArt.glossy())
	_mi(root, m["glass"], SLArt.glass()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi(root, m["head"], SLArt.lit())
	tail_mat = StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.5, 0.02, 0.02)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.06, 0.03)
	tail_mat.emission_energy_multiplier = 0.4
	_mi(root, m["tail"], tail_mat)
	steer_node = Node3D.new()
	steer_node.position = m["steer_pos"]
	steer_node.rotation.x = -0.35
	root.add_child(steer_node)
	_mi(steer_node, m["steer"], SLArt.lit())
	for e: Vector3 in m["exhaust"]:
		var f := _mi(root, _flame_mesh(), SLArt.glow())
		f.position = e
		f.visible = false
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flames.append(f)
	heat_mat = StandardMaterial3D.new()
	heat_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	heat_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	heat_mat.albedo_color = Color.BLACK
	for i in 4:
		var hub := Node3D.new()
		body.add_child(hub)
		var sp := Node3D.new()
		hub.add_child(sp)
		var w := _mi(sp, m["wheel"], SLArt.glossy())
		if i % 2 == 0:
			w.rotation.y = PI
		wheels.append(hub)
		spin_nodes.append(sp)
		if i < 2:
			var disc := CylinderMesh.new()
			disc.top_radius = car.radius * 0.42
			disc.bottom_radius = disc.top_radius
			disc.height = 0.012
			disc.radial_segments = 16
			var dm := _mi(hub, disc, heat_mat)
			dm.rotation.z = PI / 2.0
			dm.position.x = 0.03 * (1.0 if i == 1 else -1.0)
			dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if night:
		for h: Vector3 in m["headlights"]:
			var s := SpotLight3D.new()
			s.position = h + Vector3(0, 0.05, -0.15)
			s.rotation_degrees = Vector3(-7.0, 0, 0)
			s.spot_range = 62.0
			s.spot_angle = 34.0
			s.spot_attenuation = 0.55
			s.light_energy = 24.0
			s.light_color = Color(1.0, 0.95, 0.82)
			s.shadow_enabled = false
			root.add_child(s)
			spots.append(s)
	# weicher dunkler Fleck unter dem Wagen (Schatten in der Nacht und jenseits der Schattenweite)
	_shadow = MeshInstance3D.new()
	_shadow.mesh = _blob_mesh()
	_shadow.material_override = SLArt.decal()
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_scale = Vector3(car.half.x * 1.5, 1, car.half.z * 1.3)
	add_child(_shadow)
	update_view(0.0, 1.0)


func _mi(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = mat
	parent.add_child(i)
	return i


func set_paint(lack: int) -> void:
	_paint.material_override = SLArt.paint(car.id, lack)


static var _flame: ArrayMesh
static var _blob: ArrayMesh


static func _flame_mesh() -> ArrayMesh:
	if _flame == null:
		var m := SLMesh.new()
		for i in 8:
			var a0 := TAU * i / 8.0
			var a1 := TAU * (i + 1) / 8.0
			var p0 := Vector3(cos(a0) * 0.05, sin(a0) * 0.05, 0)
			var p1 := Vector3(cos(a1) * 0.05, sin(a1) * 0.05, 0)
			m.ftri3(p0, p1, Vector3(0, 0, 0.5), Color(0.5, 0.65, 1.0, 1), Color(0.5, 0.65, 1.0, 1), Color(1.0, 0.5, 0.1, 0.1))
		_flame = m.commit()
	return _flame


static func _blob_mesh() -> ArrayMesh:
	if _blob == null:
		var m := SLMesh.new()
		for i in 16:
			var a0 := TAU * i / 16.0
			var a1 := TAU * (i + 1) / 16.0
			m.ftri3(Vector3.ZERO, Vector3(cos(a1), 0, sin(a1)), Vector3(cos(a0), 0, sin(a0)), Color(0, 0, 0, 0.75), Color(0, 0, 0, 0), Color(0, 0, 0, 0))
		_blob = m.commit()
	return _blob


## f = Anteil zwischen letztem und aktuellem Takt.
func update_view(dt: float, f: float) -> void:
	if car == null:
		return
	var q := car.prev_basis.get_rotation_quaternion().slerp(car.basis.get_rotation_quaternion(), f)
	pose = Transform3D(Basis(q), car.prev_pos.lerp(car.pos, f))
	body.global_transform = pose
	var up := pose.basis.y
	for i in 4:
		_comp[i] = lerpf(_comp[i], car.comp[i], clampf(dt * 40.0, 0.0, 1.0) if dt > 0.0 else 1.0)
		var a := car.att[i]
		wheels[i].position = Vector3(a.x, a.y - (car.rest - _comp[i]), a.z)
		wheels[i].rotation.y = -car.steer if i < 2 else 0.0
		spin_nodes[i].rotation.x = -car.rot[i]
	steer_node.rotation.z = -car.steer * 5.0
	tail_mat.emission_energy_multiplier = 3.2 if car.brake > 0.05 else 0.35
	var ht := maxf(0.0, car.brake_heat - 0.35) * 1.5
	heat_mat.albedo_color = Color(ht, ht * 0.28, ht * 0.05)
	flame_t = maxf(0.0, flame_t - dt)
	for fl in flames:
		fl.visible = flame_t > 0.0
		if flame_t > 0.0:
			fl.scale = Vector3(1, 1, 1) * randf_range(0.7, 1.5)
	var gy := (car.contact[0].y + car.contact[1].y + car.contact[2].y + car.contact[3].y) * 0.25
	_shadow.global_position = Vector3(pose.origin.x, gy + 0.03, pose.origin.z)
	_shadow.global_basis = Basis(Vector3.UP, pose.basis.get_euler().y).scaled(_shadow_scale)
	_shadow.visible = up.y > 0.3 and car.air_time < 0.4


func backfire() -> void:
	flame_t = 0.09
