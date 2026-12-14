class_name SKFx
extends Node3D
## Effekte mit wenigen Zeichenaufrufen: Teilchen-Pools als MultiMesh (Rauch, Staub, Funken, Trümmer,
## Konfetti, Ringe), je Bild bewegt und zur Kamera gedreht.

const KINDS := {
	"puff": {"max": 180, "add": false},
	"spark": {"max": 220, "add": true},
	"debris": {"max": 90, "add": false},
	"confetti": {"max": 160, "add": false},
	"ring": {"max": 16, "add": true},
}

var pools := {}
var cam: Camera3D
static var _spark: ArrayMesh
static var _flame: ArrayMesh


class Pool extends RefCounted:
	var mmi: MultiMeshInstance3D
	var mm: MultiMesh
	var pos: PackedVector3Array = PackedVector3Array()
	var vel: PackedVector3Array = PackedVector3Array()
	var life: PackedFloat32Array = PackedFloat32Array()
	var max_life: PackedFloat32Array = PackedFloat32Array()
	var size: PackedFloat32Array = PackedFloat32Array()
	var grow: PackedFloat32Array = PackedFloat32Array()
	var col: PackedColorArray = PackedColorArray()
	var grav: PackedFloat32Array = PackedFloat32Array()
	var spin: PackedFloat32Array = PackedFloat32Array()
	var count := 0
	var cap := 0
	var add := false
	var flat := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for k: String in KINDS:
		var d: Dictionary = KINDS[k]
		var p := Pool.new()
		p.cap = int(d["max"])
		p.add = bool(d["add"])
		p.flat = k == "ring"
		p.mm = MultiMesh.new()
		p.mm.transform_format = MultiMesh.TRANSFORM_3D
		p.mm.use_colors = true
		p.mm.mesh = _mesh_for(k)
		p.mm.instance_count = p.cap
		p.mm.visible_instance_count = 0
		p.mmi = MultiMeshInstance3D.new()
		p.mmi.multimesh = p.mm
		p.mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		p.mmi.extra_cull_margin = 4000.0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if k != "debris" else BaseMaterial3D.SHADING_MODE_PER_VERTEX
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if k != "debris" and k != "confetti":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		if p.add:
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		p.mmi.material_override = mat
		for arr in [p.pos, p.vel]:
			arr.resize(p.cap)
		p.pos.resize(p.cap)
		p.vel.resize(p.cap)
		p.life.resize(p.cap)
		p.max_life.resize(p.cap)
		p.size.resize(p.cap)
		p.grow.resize(p.cap)
		p.col.resize(p.cap)
		p.grav.resize(p.cap)
		p.spin.resize(p.cap)
		add_child(p.mmi)
		pools[k] = p


static func _mesh_for(kind: String) -> Mesh:
	var m := SKMesh.new()
	match kind:
		"puff":
			# weicher Kreis (Mitte hell, Rand durchsichtig)
			for i in 10:
				var a0 := TAU * i / 10.0
				var a1 := TAU * (i + 1) / 10.0
				m.ftri3(Vector3.ZERO, Vector3(cos(a1), sin(a1), 0) * 0.5, Vector3(cos(a0), sin(a0), 0) * 0.5,
					Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0))
		"spark":
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				var d := Vector3(cos(a), sin(a), 0)
				var n := Vector3(-d.y, d.x, 0) * 0.07
				m.ftri3(n, -n, d * 0.5, Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0))
		"debris":
			m.fbox(Vector3.ZERO, Vector3(0.3, 0.3, 0.3), Color(1, 1, 1), Basis.IDENTITY, Color(0, 0, 0, 0), false)
		"confetti":
			m.fquad(Vector3(-0.1, -0.06, 0), Vector3(0.1, -0.06, 0), Vector3(0.1, 0.06, 0), Vector3(-0.1, 0.06, 0), Color(1, 1, 1))
		"ring":
			for i in 24:
				var a0 := TAU * i / 24.0
				var a1 := TAU * (i + 1) / 24.0
				var o0 := Vector3(cos(a0), 0, sin(a0))
				var o1 := Vector3(cos(a1), 0, sin(a1))
				m.ftri3(o0 * 0.8, o1 * 0.8, o1, Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1))
				m.ftri3(o0 * 0.8, o1, o0, Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1))
	return m.commit()


static func spark_mesh() -> ArrayMesh:
	if _spark == null:
		var m := SKMesh.new()
		for i in 6:
			var a := TAU * i / 6.0
			var d := Vector3(cos(a), sin(a) * 0.6 + 0.3, 0.4)
			var n := Vector3(-d.y, d.x, 0).normalized() * 0.03
			m.ftri3(n, -n, d * 0.32, Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0))
		_spark = m.commit()
	return _spark


static func flame_mesh() -> ArrayMesh:
	if _flame == null:
		var m := SKMesh.new()
		for i in 8:
			var a0 := TAU * i / 8.0
			var a1 := TAU * (i + 1) / 8.0
			var p0 := Vector3(cos(a0) * 0.07, sin(a0) * 0.07, 0)
			var p1 := Vector3(cos(a1) * 0.07, sin(a1) * 0.07, 0)
			m.ftri3(p0, p1, Vector3(0, 0, 0.55), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0))
		_flame = m.commit()
	return _flame


func emit(kind: String, at: Vector3, v: Vector3, c: Color, life: float, size: float, grow := 0.0, grav := 0.0) -> void:
	var p: Pool = pools[kind]
	var i: int
	if p.count < p.cap:
		i = p.count
		p.count += 1
	else:
		# ältestes ersetzen (kleinste Restzeit)
		i = 0
		var lo := INF
		for j in p.cap:
			if p.life[j] < lo:
				lo = p.life[j]
				i = j
	p.pos[i] = at
	p.vel[i] = v
	p.life[i] = life
	p.max_life[i] = life
	p.size[i] = size
	p.grow[i] = grow
	p.col[i] = c
	p.grav[i] = grav
	p.spin[i] = randf() * TAU


## Kleine Explosion aus Funken, Rauch und Trümmern.
func burst(at: Vector3, c: Color, n_spark := 18, n_puff := 8, n_debris := 0, speed := 8.0) -> void:
	for i in n_spark:
		var d := Vector3(randf_range(-1, 1), randf_range(0.2, 1.2), randf_range(-1, 1)).normalized()
		emit("spark", at, d * speed * randf_range(0.5, 1.2), c, randf_range(0.3, 0.6), randf_range(0.5, 0.9), -0.6, 9.0)
	for i in n_puff:
		var d := Vector3(randf_range(-1, 1), randf_range(0.0, 0.8), randf_range(-1, 1))
		emit("puff", at + d * 0.5, d * 2.0, Color(0.9, 0.9, 0.9, 0.7), randf_range(0.6, 1.1), randf_range(1.0, 1.8), 1.6, -1.0)
	for i in n_debris:
		var d := Vector3(randf_range(-1, 1), randf_range(0.5, 1.5), randf_range(-1, 1))
		emit("debris", at, d * speed * 0.7, c, randf_range(0.7, 1.2), randf_range(0.4, 0.8), 0.0, 22.0)


func ring(at: Vector3, c: Color, radius: float, life := 0.5) -> void:
	emit("ring", at, Vector3.ZERO, c, life, 0.5, radius / life * 1.2, 0.0)


func update(dt: float) -> void:
	var cb := Basis.IDENTITY
	if cam != null:
		cb = cam.global_transform.basis
	for k: String in pools:
		var p: Pool = pools[k]
		var i := 0
		while i < p.count:
			p.life[i] -= dt
			if p.life[i] <= 0.0:
				# letztes Element hierher
				var last := p.count - 1
				p.pos[i] = p.pos[last]
				p.vel[i] = p.vel[last]
				p.life[i] = p.life[last]
				p.max_life[i] = p.max_life[last]
				p.size[i] = p.size[last]
				p.grow[i] = p.grow[last]
				p.col[i] = p.col[last]
				p.grav[i] = p.grav[last]
				p.spin[i] = p.spin[last]
				p.count -= 1
				continue
			p.vel[i] += Vector3.DOWN * p.grav[i] * dt
			p.vel[i] *= 1.0 - minf(dt * 1.5, 0.5)
			p.pos[i] += p.vel[i] * dt
			p.size[i] = maxf(0.01, p.size[i] + p.grow[i] * dt)
			p.spin[i] += dt * 3.0
			i += 1
		p.mm.visible_instance_count = p.count
		for j in p.count:
			var f := p.life[j] / maxf(p.max_life[j], 0.001)
			var s := p.size[j]
			var b: Basis
			if p.flat:
				b = Basis.from_scale(Vector3(s, s, s))
			elif k == "debris" or k == "confetti":
				b = Basis(Vector3(0.3, 1.0, 0.2).normalized(), p.spin[j] * 2.0).scaled(Vector3(s, s, s))
			else:
				b = (cb * Basis(Vector3.BACK, p.spin[j])).scaled(Vector3(s, s, s))
			p.mm.set_instance_transform(j, Transform3D(b, p.pos[j]))
			var c := p.col[j]
			if k != "debris" and k != "confetti":
				c.a *= clampf(f * 1.6, 0.0, 1.0)
			p.mm.set_instance_color(j, c)
