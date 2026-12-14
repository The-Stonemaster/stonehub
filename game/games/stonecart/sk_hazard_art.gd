class_name SKHazardArt
extends RefCounted
## Modelle der Streckengefahren: Wollschaf, Staubteufel, Asteroid, Trümmerbrocken.

static var _cache := {}


static func sheep() -> ArrayMesh:
	if _cache.has("schaf"):
		return _cache["schaf"]
	var m := SKMesh.new()
	var wool := Color(0.96, 0.95, 0.92)
	var face := Color(0.25, 0.22, 0.22)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	# wolliger Körper aus vielen Kugeln
	for i in 11:
		var p := Vector3(rng.randf_range(-0.35, 0.35), 0.75 + rng.randf_range(-0.12, 0.15), rng.randf_range(-0.55, 0.5))
		m.ellipsoid(p, Vector3(0.36, 0.32, 0.36), wool, Basis.IDENTITY, 12, 8)
	m.ellipsoid(Vector3(0, 0.95, -0.72), Vector3(0.2, 0.24, 0.26), face, Basis(Vector3.RIGHT, 0.3), 14, 10)
	m.ellipsoid(Vector3(0, 1.15, -0.7), Vector3(0.2, 0.12, 0.18), wool, Basis.IDENTITY, 12, 6)
	for side: float in [-1.0, 1.0]:
		m.ellipsoid(Vector3(side * 0.2, 1.0, -0.66), Vector3(0.1, 0.04, 0.06), face, Basis(Vector3.FORWARD, side * 0.5), 8, 5)
		m.ellipsoid(Vector3(side * 0.09, 1.0, -0.94), Vector3(0.04, 0.04, 0.02), Color(1, 1, 1), Basis.IDENTITY, 8, 5)
		m.ellipsoid(Vector3(side * 0.09, 1.0, -0.955), Vector3(0.02, 0.02, 0.01), Color(0.05, 0.05, 0.05), Basis.IDENTITY, 6, 4)
		for z: float in [-0.35, 0.35]:
			m.capsule(Vector3(side * 0.2, 0.45, z), Vector3(side * 0.2, 0.02, z), 0.06, 0.06, face, 8, 2)
	var mesh := m.commit(null, SKArt.lit(0.8, 0.15, 0.2))
	_cache["schaf"] = mesh
	return mesh


static func dust_devil() -> ArrayMesh:
	if _cache.has("staub"):
		return _cache["staub"]
	var m := SKMesh.new()
	var prof := PackedVector2Array([Vector2(0.4, 0.0), Vector2(0.7, 1.5), Vector2(1.3, 3.5), Vector2(2.2, 6.0), Vector2(2.8, 7.5)])
	m.lathe(Vector3.ZERO, prof, PackedColorArray([Color(0.88, 0.68, 0.48, 0.35)]), Basis.IDENTITY, 14, false, false)
	m.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.25, 0.0), Vector2(0.45, 2.0), Vector2(0.9, 4.5), Vector2(1.4, 6.5)]), PackedColorArray([Color(0.78, 0.58, 0.40, 0.45)]),
		Basis(Vector3.UP, 0.7), 10, false, false)
	var mesh := m.commit(null, SKArt.trans(0.1))
	_cache["staub"] = mesh
	return mesh


static func asteroid() -> ArrayMesh:
	if _cache.has("asteroid"):
		return _cache["asteroid"]
	var m := SKMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	m.fblob(Vector3.ZERO, Vector3(1.0, 0.85, 0.95), Color(0.42, 0.40, 0.46), rng, 0.25, Color(0.26, 0.25, 0.3))
	for i in 5:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		m.ellipsoid(d * 0.85, Vector3(0.18, 0.18, 0.05), SKMesh.glow(Color(0.3, 0.9, 1.0), 0.6), _onto(d), 8, 4)
	var mesh := m.commit(null, SKArt.lit(0.9, 0.2))
	_cache["asteroid"] = mesh
	return mesh


static func debris() -> ArrayMesh:
	if _cache.has("truemmer"):
		return _cache["truemmer"]
	var m := SKMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	m.fbox(Vector3.ZERO, Vector3(1.2, 0.8, 1.0), Color(0.72, 0.70, 0.66), Basis(Vector3(0.2, 1, 0.3).normalized(), 0.4), Color(0, 0, 0, 0), false)
	m.fblob(Vector3(0.3, 0.3, 0.2), Vector3(0.5, 0.35, 0.4), Color(0.42, 0.62, 0.30), rng, 0.2)
	for i in 3:
		m.fcyl(Vector3(-0.4 + i * 0.3, 0.2, 0.0), Vector3(0.2, 1, 0.1).normalized(), 0.03, 1.0, 4, Color(0.7, 0.38, 0.2))
	var mesh := m.commit(null, SKArt.lit(0.9, 0.1))
	_cache["truemmer"] = mesh
	return mesh


static func _onto(n: Vector3) -> Basis:
	var z := n.normalized()
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 1e-6:
		x = Vector3.RIGHT
	x = x.normalized()
	return Basis(x, z.cross(x).normalized(), z)
