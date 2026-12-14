class_name SKItemArt
extends RefCounted
## Eigene Modelle aller Items und Strecken-Objekte (glatt, glänzend). Dienen im Rennen und als Symbole.
## Ursprung in der Mitte des Objekts, Größe etwa 1 m.

static var _cache := {}


static func mesh(id: String) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	var m := SKMesh.new()
	var trans := SKMesh.new()
	_build(id, m, trans)
	var mesh := m.commit(null, SKArt.glossy())
	if not trans.is_empty():
		trans.commit(mesh, SKArt.trans(0.45))
	_cache[id] = mesh
	return mesh


static func _build(id: String, m: SKMesh, tr: SKMesh) -> void:
	match id:
		"banane":
			_banana(m, 1.0)
		"banane3", "bananen5":
			_banana(m, 0.8, Vector3(-0.22, 0, 0))
			_banana(m, 0.8, Vector3(0.22, 0, 0.05))
			_banana(m, 0.8, Vector3(0.0, 0.25, -0.05))
		"riesenbanane":
			_banana(m, 1.0)
			m.ellipsoid(Vector3(0.0, -0.32, 0.0), Vector3(0.1, 0.03, 0.1), Color(0.95, 0.85, 0.3), Basis.IDENTITY, 8, 4)
		"gruen", "kreis_gruen":
			_pebble(m, Color(0.24, 0.72, 0.32), Color(0.86, 0.98, 0.84))
		"gruen3":
			_pebble(m, Color(0.24, 0.72, 0.32), Color(0.86, 0.98, 0.84), Vector3(-0.3, 0, 0.1), 0.7)
			_pebble(m, Color(0.24, 0.72, 0.32), Color(0.86, 0.98, 0.84), Vector3(0.3, 0, 0.1), 0.7)
			_pebble(m, Color(0.24, 0.72, 0.32), Color(0.86, 0.98, 0.84), Vector3(0, 0.15, -0.25), 0.7)
		"rot", "kreis_rot":
			_pebble(m, Color(0.86, 0.18, 0.16), Color(1.0, 0.9, 0.85), Vector3.ZERO, 1.0, true)
		"rot3":
			for o: Vector3 in [Vector3(-0.3, 0, 0.1), Vector3(0.3, 0, 0.1), Vector3(0, 0.15, -0.25)]:
				_pebble(m, Color(0.86, 0.18, 0.16), Color(1.0, 0.9, 0.85), o, 0.7, true)
		"stachel":
			_crystal(m, Color(0.25, 0.45, 1.0), 0.55)
			for side: float in [-1.0, 1.0]:
				var poly := PackedVector2Array([Vector2(0, 0), Vector2(0.5, 0.22), Vector2(0.62, 0.05), Vector2(0.42, -0.05)])
				m.extrude(poly, 0.03, Color(0.95, 0.97, 1.0), Transform3D(Basis.from_scale(Vector3(side, 1, 1)), Vector3(side * 0.25, 0.05, 0.1)))
		"falle":
			_box(m, tr, Color(0.95, 0.35, 0.3), true)
		"bombe", "kreis_bombe":
			m.ellipsoid(Vector3(0, 0.05, 0), Vector3(0.38, 0.38, 0.38), Color(0.12, 0.12, 0.15), Basis.IDENTITY, 20, 12)
			m.lathe(Vector3(0, 0.05, 0), PackedVector2Array([Vector2(0.385, -0.06), Vector2(0.39, 0.0), Vector2(0.385, 0.06)]), PackedColorArray([Color(0.95, 0.85, 0.3)]), Basis.IDENTITY, 20, false, false)
			m.capsule(Vector3(0, 0.42, 0), Vector3(0.06, 0.58, 0.0), 0.03, 0.025, Color(0.75, 0.62, 0.4), 6, 2)
			m.ellipsoid(Vector3(0.07, 0.62, 0), Vector3(0.06, 0.06, 0.06), SKMesh.glow(Color(1.0, 0.6, 0.15), 1.0), Basis.IDENTITY, 8, 6)
			for side: float in [-1.0, 1.0]:
				m.ellipsoid(Vector3(side * 0.16, -0.33, -0.05), Vector3(0.1, 0.06, 0.14), Color(0.95, 0.55, 0.15), Basis.IDENTITY, 10, 6)
		"pilz", "pilz3", "kreis_pilz":
			_mushroom(m, Color(0.18, 0.75, 0.78), Color(1.0, 0.92, 0.35))
			if id == "pilz3":
				m.append(_tmp_mushroom(Color(0.18, 0.75, 0.78), Color(1.0, 0.92, 0.35)), Transform3D(Basis.from_scale(Vector3(0.6, 0.6, 0.6)), Vector3(-0.42, -0.15, 0.1)))
				m.append(_tmp_mushroom(Color(0.18, 0.75, 0.78), Color(1.0, 0.92, 0.35)), Transform3D(Basis.from_scale(Vector3(0.6, 0.6, 0.6)), Vector3(0.42, -0.15, 0.1)))
		"goldpilz":
			_mushroom(m, Color(1.0, 0.78, 0.2), Color(1.0, 1.0, 0.85))
		"riesenpilz":
			_mushroom(m, Color(0.95, 0.42, 0.75), Color(1.0, 1.0, 1.0))
			m.rounded_box(Vector3(0, 0.62, 0), Vector3(0.36, 0.08, 0.08), 0.03, Color(1, 1, 1), Basis.IDENTITY, 2)
			m.rounded_box(Vector3(0, 0.62, 0), Vector3(0.08, 0.36, 0.08), 0.03, Color(1, 1, 1), Basis.IDENTITY, 2)
		"stern", "kreis_stern":
			_star(m, Color(1.0, 0.86, 0.22))
		"blitz":
			var bolt := PackedVector2Array([Vector2(0.1, 0.55), Vector2(-0.25, 0.0), Vector2(0.0, 0.0), Vector2(-0.15, -0.55),
				Vector2(0.28, 0.08), Vector2(0.03, 0.08), Vector2(0.25, 0.55)])
			m.extrude(bolt, 0.14, Color(1.0, 0.9, 0.2), Transform3D.IDENTITY, Color(0.95, 0.7, 0.1))
		"kugel":
			var b := Basis(Vector3.RIGHT, PI / 2.0)
			m.lathe(Vector3(0, 0, 0.45), PackedVector2Array([Vector2(0.18, 0.0), Vector2(0.24, 0.15), Vector2(0.24, 0.6), Vector2(0.18, 0.78), Vector2(0.0, 0.9)]),
				PackedColorArray([Color(0.35, 0.40, 0.48)]), Basis(Vector3.RIGHT, -PI / 2.0), 18, true, false)
			for a in 4:
				var ang := TAU * a / 4.0
				var dir := Vector3(cos(ang), sin(ang), 0)
				m.rounded_box(Vector3(0, 0, 0.3) + dir * 0.28, Vector3(0.04, 0.2, 0.2), 0.02, Color(0.9, 0.35, 0.2), Basis(Vector3.BACK, ang + PI / 2.0), 2)
			m.ellipsoid(Vector3(0, 0, 0.5), Vector3(0.14, 0.14, 0.05), SKMesh.glow(Color(1.0, 0.6, 0.2), 1.0), Basis.IDENTITY, 12, 6)
		"tinte", "kreis_tinte":
			m.ellipsoid(Vector3(0, 0.15, 0), Vector3(0.3, 0.36, 0.3), Color(0.42, 0.2, 0.55), Basis.IDENTITY, 18, 12)
			for i in 6:
				var a := TAU * i / 6.0
				var path := PackedVector3Array([Vector3(cos(a) * 0.2, -0.1, sin(a) * 0.2), Vector3(cos(a) * 0.32, -0.3, sin(a) * 0.32), Vector3(cos(a + 0.4) * 0.38, -0.48, sin(a + 0.4) * 0.38)])
				m.tube(path, PackedFloat32Array([0.07, 0.05, 0.015]), PackedColorArray([Color(0.48, 0.25, 0.6)]), 8, false, true)
			for side: float in [-1.0, 1.0]:
				m.ellipsoid(Vector3(side * 0.12, 0.2, -0.26), Vector3(0.07, 0.09, 0.04), Color(1, 1, 1), Basis.IDENTITY, 10, 6)
				m.ellipsoid(Vector3(side * 0.12, 0.19, -0.29), Vector3(0.035, 0.05, 0.02), Color(0.05, 0.05, 0.08), Basis.IDENTITY, 8, 5)
			m.ellipsoid(Vector3(0.3, -0.45, -0.2), Vector3(0.09, 0.12, 0.09), Color(0.08, 0.05, 0.12), Basis.IDENTITY, 10, 6)
		"geist":
			tr.lathe(Vector3(0, -0.5, 0), PackedVector2Array([Vector2(0.0, 1.05), Vector2(0.18, 0.98), Vector2(0.3, 0.75), Vector2(0.34, 0.45), Vector2(0.3, 0.2), Vector2(0.18, 0.0)]),
				PackedColorArray([Color(0.6, 0.95, 0.95, 0.55)]), Basis.IDENTITY, 18, true, false)
			for side: float in [-1.0, 1.0]:
				m.ellipsoid(Vector3(side * 0.1, 0.18, -0.3), Vector3(0.05, 0.08, 0.03), Color(0.1, 0.25, 0.3), Basis.IDENTITY, 8, 5)
			var swirl := PackedVector3Array()
			for i in 8:
				var a := i * 0.7
				swirl.append(Vector3(cos(a) * (0.25 - i * 0.02), -0.5 - i * 0.04, sin(a) * (0.25 - i * 0.02)))
			tr.tube(swirl, PackedFloat32Array([0.08, 0.075, 0.07, 0.06, 0.05, 0.04, 0.03, 0.01]), PackedColorArray([Color(0.6, 0.95, 0.95, 0.5)]), 8, false, true)
		"feder":
			var coil := PackedVector3Array()
			for i in 33:
				var a := i * TAU / 8.0
				coil.append(Vector3(cos(a) * 0.2, -0.45 + i * 0.022, sin(a) * 0.2))
			m.tube(coil, PackedFloat32Array([0.035]), PackedColorArray([Color(0.75, 0.78, 0.82)]), 8, true, true)
			var quill := PackedVector2Array()
			for i in 13:
				var t := float(i) / 12.0
				quill.append(Vector2(sin(t * PI) * 0.16, t * 0.7))
			for i in range(12, -1, -1):
				var t2 := float(i) / 12.0
				quill.append(Vector2(-sin(t2 * PI) * 0.12, t2 * 0.7))
			m.extrude(quill, 0.02, Color(1.0, 0.96, 0.9), Transform3D(Basis(Vector3.BACK, 0.3), Vector3(0, 0.3, 0)))
		"muenze", "kreis_muenze", "muenze_drop", "coin":
			_coin(m)
		"riesenstein", "lawine":
			var rng := RandomNumberGenerator.new()
			rng.seed = 12
			m.fblob(Vector3.ZERO, Vector3(0.95, 0.95, 0.95), Color(0.56, 0.52, 0.48), rng, 0.12, Color(0.42, 0.38, 0.35))
			m.fblob(Vector3(0, 0.2, 0), Vector3(1.0, 0.18, 1.0), Color(0.4, 0.62, 0.28), rng, 0.1, Color(0, 0, 0, 0), false)
		"herz":
			var heart := PackedVector2Array()
			for i in 32:
				var t := TAU * i / 32.0
				var x := 16.0 * pow(sin(t), 3)
				var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
				heart.append(Vector2(x, y) * 0.028)
			m.extrude(heart, 0.22, Color(0.95, 0.22, 0.32), Transform3D.IDENTITY, Color(0.85, 0.15, 0.25), true)
		"schlepp":
			m.rounded_box(Vector3.ZERO, Vector3(0.5, 0.16, 0.5), 0.07, Color(0.95, 0.78, 0.2), Basis.IDENTITY, 3)
			for i in 4:
				var a := TAU * i / 4.0 + PI / 4.0
				var arm := Vector3(cos(a), 0, sin(a))
				m.capsule(arm * 0.2, arm * 0.48, 0.03, 0.03, Color(0.4, 0.42, 0.46), 6, 2)
				m.ellipsoid(arm * 0.5 + Vector3(0, 0.07, 0), Vector3(0.2, 0.012, 0.2), Color(0.85, 0.88, 0.92), Basis.IDENTITY, 14, 4)
			m.ellipsoid(Vector3(0, -0.04, -0.24), Vector3(0.08, 0.05, 0.03), SKMesh.glow(Color(0.4, 0.95, 1.0), 0.9), Basis.IDENTITY, 10, 6)
			m.capsule(Vector3(0, -0.08, 0), Vector3(0, -0.5, 0), 0.015, 0.015, Color(0.3, 0.3, 0.32), 6, 2)
			m.lathe(Vector3(0, -0.55, 0), PackedVector2Array([Vector2(0.05, -0.08), Vector2(0.08, 0.0), Vector2(0.05, 0.05)]), PackedColorArray([Color(0.6, 0.62, 0.66)]), Basis(Vector3.FORWARD, PI / 2), 10, false, false)
		"faecher", "feuer", "glut":
			if id == "glut":
				_flower(m, Color(1.0, 0.45, 0.12), SKMesh.glow(Color(1.0, 0.85, 0.3), 0.9))
			else:
				for o: Vector3 in ([Vector3.ZERO] if id == "feuer" else [Vector3(-0.28, 0, 0.1), Vector3(0.28, 0, 0.1), Vector3(0, 0.18, -0.2)]):
					m.ellipsoid(o, Vector3(0.24, 0.24, 0.24), SKMesh.glow(Color(1.0, 0.45, 0.1), 0.9), Basis.IDENTITY, 14, 8)
					m.ellipsoid(o + Vector3(0, 0.05, -0.05), Vector3(0.14, 0.14, 0.14), SKMesh.glow(Color(1.0, 0.9, 0.4), 1.0), Basis.IDENTITY, 10, 6)
		"ei":
			m.ellipsoid(Vector3.ZERO, Vector3(0.32, 0.42, 0.32), Color(0.92, 0.84, 0.66), Basis.IDENTITY, 18, 12)
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = 3
			for i in 14:
				var a := rng2.randf() * TAU
				var y := rng2.randf_range(-0.3, 0.3)
				var r := 0.32 * sqrt(maxf(0.0, 1.0 - pow(y / 0.42, 2.0)))
				m.ellipsoid(Vector3(cos(a) * r, y, sin(a) * r), Vector3(0.04, 0.04, 0.04), Color(0.55, 0.38, 0.22), Basis.IDENTITY, 6, 4)
			var zig := PackedVector3Array()
			for i in 17:
				var a2 := TAU * i / 16.0
				zig.append(Vector3(cos(a2) * 0.322, 0.05 + (0.04 if i % 2 == 0 else -0.04), sin(a2) * 0.322))
			m.tube(zig, PackedFloat32Array([0.015]), PackedColorArray([Color(0.4, 0.3, 0.2)]), 6, false, false)
		"beben":
			m.rounded_box(Vector3.ZERO, Vector3(0.8, 0.8, 0.8), 0.08, Color(0.58, 0.58, 0.6), Basis.IDENTITY, 2)
			var wave := PackedVector3Array()
			for i in 13:
				wave.append(Vector3(-0.3 + i * 0.05, sin(i * 1.2) * 0.12, -0.41))
			m.tube(wave, PackedFloat32Array([0.035]), PackedColorArray([SKMesh.glow(Color(1.0, 0.55, 0.15), 0.8)]), 6, true, true)
			for x: float in [-0.2, 0.0, 0.2]:
				m.capsule(Vector3(x, 0.4, -0.2), Vector3(x + 0.08, 0.2, -0.41), 0.012, 0.012, Color(0.3, 0.3, 0.32), 6, 2)
		"wolke":
			var rng3 := RandomNumberGenerator.new()
			rng3.seed = 8
			for i in 5:
				m.ellipsoid(Vector3(-0.35 + i * 0.18, 0.1 + sin(i * 1.7) * 0.08, 0), Vector3(0.24, 0.2, 0.22), Color(0.36, 0.38, 0.46), Basis.IDENTITY, 12, 8)
			var bolt2 := PackedVector2Array([Vector2(0.05, 0.0), Vector2(-0.12, -0.25), Vector2(0.0, -0.25), Vector2(-0.08, -0.5), Vector2(0.14, -0.2), Vector2(0.02, -0.2), Vector2(0.12, 0.0)])
			m.extrude(bolt2, 0.06, SKMesh.glow(Color(1.0, 0.9, 0.3), 0.8), Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)))
		"schweif":
			var tail := PackedVector3Array([Vector3(0, -0.45, 0), Vector3(0.1, -0.2, 0), Vector3(0.12, 0.1, 0), Vector3(0.0, 0.35, 0), Vector3(-0.15, 0.45, 0)])
			m.tube(tail, PackedFloat32Array([0.1, 0.2, 0.22, 0.17, 0.04]), PackedColorArray([Color(0.75, 0.5, 0.25), Color(0.75, 0.5, 0.25), Color(0.35, 0.22, 0.12), Color(0.75, 0.5, 0.25), Color(0.98, 0.94, 0.86)]), 12, true, true)
		"sieben", "acht":
			var ring := PackedVector3Array()
			for i in 25:
				var a := TAU * i / 24.0
				ring.append(Vector3(cos(a) * 0.38, sin(a) * 0.38, 0))
			m.tube(ring, PackedFloat32Array([0.06]), PackedColorArray([Color(1.0, 0.8, 0.25)]), 8, false, false)
			var n := 7 if id == "sieben" else 8
			for i in n:
				var a := TAU * i / n
				m.ellipsoid(Vector3(cos(a) * 0.38, sin(a) * 0.38, 0), Vector3(0.07, 0.07, 0.07), Color.from_hsv(float(i) / n, 0.7, 1.0), Basis.IDENTITY, 8, 5)
		"bumerang":
			var poly := PackedVector2Array([Vector2(-0.5, 0.05), Vector2(-0.4, 0.2), Vector2(0.0, -0.08), Vector2(0.4, 0.2), Vector2(0.5, 0.05), Vector2(0.0, -0.3)])
			m.extrude(poly, 0.08, Color(0.72, 0.48, 0.26), Transform3D.IDENTITY, Color(0.55, 0.35, 0.18), true)
			m.rounded_box(Vector3(-0.3, 0.06, 0.045), Vector3(0.18, 0.04, 0.01), 0.01, Color(0.95, 0.3, 0.25), Basis(Vector3.BACK, 0.6), 1)
			m.rounded_box(Vector3(0.3, 0.06, 0.045), Vector3(0.18, 0.04, 0.01), 0.01, Color(0.95, 0.3, 0.25), Basis(Vector3.BACK, -0.6), 1)
		"schnapp":
			m.lathe(Vector3(0, -0.5, 0), PackedVector2Array([Vector2(0.18, 0.0), Vector2(0.24, 0.25), Vector2(0.27, 0.3)]), PackedColorArray([Color(0.78, 0.42, 0.28)]), Basis.IDENTITY, 16, true, true)
			m.capsule(Vector3(0, -0.2, 0), Vector3(0, 0.05, 0), 0.05, 0.05, Color(0.3, 0.6, 0.25), 8, 2)
			for side: float in [-1.0, 1.0]:
				m.ellipsoid(Vector3(0, 0.2 + side * 0.08, -0.05), Vector3(0.28, 0.1, 0.2), Color(0.35, 0.68, 0.28) if side > 0 else Color(0.62, 0.22, 0.42), Basis(Vector3.RIGHT, side * 0.4), 14, 8)
				for i in 5:
					var x := -0.2 + i * 0.1
					m.fcone(Vector3(x, 0.2 + side * 0.02, -0.18), Vector3(0, -side, 0), 0.025, 0.0, 0.06, 4, Color(1, 1, 1))
		"horn":
			var brass := Color(0.95, 0.74, 0.26)
			var hp := PackedVector3Array([Vector3(-0.36, -0.26, 0.08), Vector3(-0.18, -0.12, 0.02), Vector3(0.02, 0.04, -0.04), Vector3(0.22, 0.2, -0.1)])
			m.tube(hp, PackedFloat32Array([0.05, 0.065, 0.11, 0.24]), PackedColorArray([brass]), 18, true, false)
			var bd := (hp[3] - hp[2]).normalized()
			m.ellipsoid(hp[3] + bd * 0.01, Vector3(0.27, 0.035, 0.27), SKMesh.shade(brass, 1.1), _basis_up(bd), 20, 6)
			m.ellipsoid(hp[3] + bd * 0.03, Vector3(0.21, 0.02, 0.21), Color(0.22, 0.14, 0.08), _basis_up(bd), 16, 4)
			m.ellipsoid(Vector3(-0.42, -0.3, 0.11), Vector3(0.12, 0.12, 0.12), Color(0.88, 0.2, 0.2), Basis.IDENTITY, 12, 8)
		"muenzstein":
			_pebble(m, Color(0.95, 0.75, 0.2), Color(1.0, 0.95, 0.7))
		"frost", "eis":
			if id == "frost":
				_flower(m, Color(0.55, 0.85, 1.0), SKMesh.glow(Color(0.85, 0.98, 1.0), 0.8))
			else:
				_crystal(m, Color(0.6, 0.9, 1.0), 0.3)
		"hammer":
			m.capsule(Vector3(0, -0.45, 0), Vector3(0, 0.2, 0), 0.05, 0.05, Color(0.62, 0.42, 0.24), 8, 2)
			m.rounded_box(Vector3(0, 0.3, 0), Vector3(0.52, 0.26, 0.26), 0.06, Color(0.55, 0.55, 0.58), Basis.IDENTITY, 3)
			m.rounded_box(Vector3(0.27, 0.3, 0), Vector3(0.04, 0.28, 0.28), 0.02, Color(0.4, 0.4, 0.42), Basis.IDENTITY, 2)
		"besen":
			m.capsule(Vector3(0, -0.1, 0.4), Vector3(0, 0.0, -0.4), 0.03, 0.03, Color(0.55, 0.38, 0.22), 8, 2)
			m.lathe(Vector3(0, -0.12, 0.38), PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.14, 0.15), Vector2(0.17, 0.3)]), PackedColorArray([Color(0.88, 0.72, 0.36)]), Basis(Vector3.RIGHT, PI / 2.0 - 0.1), 12, false, true)
			m.lathe(Vector3(0, 0.05, -0.1), PackedVector2Array([Vector2(0.28, 0.0), Vector2(0.12, 0.05), Vector2(0.08, 0.3), Vector2(0.0, 0.48)]), PackedColorArray([Color(0.45, 0.22, 0.62)]), Basis(Vector3.FORWARD, 0.25), 14, true, false)
			m.ellipsoid(Vector3(0.08, 0.32, -0.1), Vector3(0.04, 0.04, 0.04), SKMesh.glow(Color(1.0, 0.9, 0.4), 1.0), Basis.IDENTITY, 8, 5)
		"funken":
			_pebble(m, Color(0.5, 0.5, 0.56), Color(0.8, 0.8, 0.85))
			for i in 6:
				var a := TAU * i / 6.0
				var d := Vector3(cos(a), 0.4 + sin(a) * 0.5, sin(a) * 0.3).normalized()
				m.fcone(d * 0.35, d, 0.05, 0.0, 0.3, 4, SKMesh.glow(Color(1.0, 0.35, 0.2) if i % 2 == 0 else Color(0.3, 0.55, 1.0), 1.0))
		"kies":
			var rng4 := RandomNumberGenerator.new()
			rng4.seed = 21
			m.ellipsoid(Vector3(0, -0.15, 0), Vector3(0.36, 0.3, 0.3), Color(0.62, 0.46, 0.3), Basis.IDENTITY, 14, 8)
			for i in 12:
				m.fblob(Vector3(rng4.randf_range(-0.25, 0.25), 0.1 + rng4.randf() * 0.15, rng4.randf_range(-0.2, 0.2)), Vector3(0.08, 0.07, 0.08),
					Color(0.7, 0.68, 0.62).lerp(Color(0.5, 0.48, 0.45), rng4.randf()), rng4, 0.2, Color(0, 0, 0, 0), false)
		"kies_spur":
			var rng5 := RandomNumberGenerator.new()
			rng5.seed = 22
			for i in 22:
				var a := rng5.randf() * TAU
				var r := sqrt(rng5.randf()) * 1.9
				m.fblob(Vector3(cos(a) * r, 0.05, sin(a) * r), Vector3(0.16, 0.1, 0.14), Color(0.72, 0.7, 0.64).lerp(Color(0.5, 0.48, 0.45), rng5.randf()),
					rng5, 0.25, Color(0, 0, 0, 0), false)
		"tausch":
			m.rounded_box(Vector3.ZERO, Vector3(0.5, 0.7, 0.18), 0.12, Color(0.45, 0.42, 0.52), Basis.IDENTITY, 3)
			for side: float in [-1.0, 1.0]:
				var arc := PackedVector3Array()
				for i in 9:
					var a := PI * i / 8.0
					arc.append(Vector3(side * cos(a) * 0.15, side * (sin(a) * 0.15) + side * 0.05, -0.1))
				m.tube(arc, PackedFloat32Array([0.03]), PackedColorArray([SKMesh.glow(Color(0.85, 0.45, 1.0), 0.9)]), 6, true, true)
		"sturm":
			_pebble(m, Color(0.3, 0.42, 0.66), Color(0.7, 0.85, 1.0))
			var sw := PackedVector3Array()
			for i in 12:
				var a := i * 0.6
				sw.append(Vector3(cos(a) * (0.05 + i * 0.022), 0.25, sin(a) * (0.05 + i * 0.022)))
			m.tube(sw, PackedFloat32Array([0.03]), PackedColorArray([SKMesh.glow(Color(0.6, 0.85, 1.0), 0.8)]), 6, true, true)
			for i in 3:
				m.ellipsoid(Vector3(-0.2 + i * 0.2, -0.45, 0.0), Vector3(0.04, 0.07, 0.04), SKMesh.glow(Color(0.5, 0.75, 1.0), 0.6), Basis.IDENTITY, 8, 5)
		"box":
			_box(m, tr, Color(1, 1, 1), false)
		"pokal_gold", "pokal_silber", "pokal_bronze":
			var pc: Color = {"pokal_gold": Color(1.0, 0.8, 0.25), "pokal_silber": Color(0.82, 0.85, 0.9),
				"pokal_bronze": Color(0.85, 0.52, 0.28)}[id]
			m.lathe(Vector3(0, -0.5, 0), PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.3, 0.08), Vector2(0.22, 0.12), Vector2(0.08, 0.2),
				Vector2(0.06, 0.42), Vector2(0.12, 0.5), Vector2(0.3, 0.62), Vector2(0.36, 0.85), Vector2(0.38, 1.0)]), PackedColorArray([pc]),
				Basis.IDENTITY, 24, true, false)
			m.ellipsoid(Vector3(0, 0.46, 0), Vector3(0.34, 0.03, 0.34), SKMesh.shade(pc, 0.6), Basis.IDENTITY, 20, 4)
			for side: float in [-1.0, 1.0]:
				var hp := PackedVector3Array()
				for i in 9:
					var a := PI * i / 8.0
					hp.append(Vector3(side * (0.34 + sin(a) * 0.17), 0.38 - cos(a) * 0.14 + 0.02, 0))
				m.tube(hp, PackedFloat32Array([0.035]), PackedColorArray([pc]), 8, true, true)
			m.rounded_box(Vector3(0, -0.56, 0), Vector3(0.5, 0.14, 0.5), 0.03, Color(0.25, 0.16, 0.1), Basis.IDENTITY, 2)
			m.ellipsoid(Vector3(0, 0.12, -0.33), Vector3(0.09, 0.09, 0.02), Color(0.9, 0.25, 0.2), Basis.IDENTITY, 10, 4)
		"hindernis":
			m.rounded_box(Vector3.ZERO, Vector3(1.6, 1.2, 1.6), 0.12, Color(0.45, 0.4, 0.52), Basis.IDENTITY, 2)
			m.ellipsoid(Vector3(0, 0.1, -0.81), Vector3(0.3, 0.3, 0.02), SKMesh.glow(Color(0.8, 0.4, 1.0), 0.9), Basis.IDENTITY, 12, 6)
		_:
			m.ellipsoid(Vector3.ZERO, Vector3(0.3, 0.3, 0.3), Color(1, 0, 1), Basis.IDENTITY, 8, 6)


static func _banana(m: SKMesh, sc: float, off := Vector3.ZERO) -> void:
	var y := Color(0.98, 0.86, 0.22)
	var path := PackedVector3Array()
	for i in 9:
		var t := float(i) / 8.0
		path.append(off + Vector3(0.0, -0.3 + t * 0.62, sin(t * PI) * -0.16 + t * 0.1) * sc)
	m.tube(path, PackedFloat32Array([0.05 * sc, 0.1 * sc, 0.12 * sc, 0.13 * sc, 0.13 * sc, 0.12 * sc, 0.1 * sc, 0.07 * sc, 0.03 * sc]), PackedColorArray([y]), 10, true, true)
	m.ellipsoid(off + Vector3(0, 0.33, 0.11) * sc, Vector3(0.035, 0.05, 0.035) * sc, Color(0.38, 0.26, 0.14), Basis.IDENTITY, 6, 4)
	# drei Schalenlappen unten
	for i in 3:
		var a := TAU * i / 3.0
		var dir := Vector3(cos(a), 0, sin(a))
		var flap := PackedVector3Array([off + Vector3(0, -0.28, 0) * sc, off + (dir * 0.18 + Vector3(0, -0.36, 0)) * sc, off + (dir * 0.32 + Vector3(0, -0.4, 0)) * sc])
		m.tube(flap, PackedFloat32Array([0.07 * sc, 0.06 * sc, 0.02 * sc]), PackedColorArray([y]), 8, false, true, 0.4)


static func _pebble(m: SKMesh, c: Color, band: Color, off := Vector3.ZERO, sc := 1.0, eye := false) -> void:
	m.ellipsoid(off, Vector3(0.42, 0.3, 0.42) * sc, c, Basis.IDENTITY, 20, 12)
	m.lathe(off, PackedVector2Array([Vector2(0.4, -0.05) * sc, Vector2(0.43, 0.0) * sc, Vector2(0.4, 0.05) * sc]), PackedColorArray([band]), Basis.IDENTITY, 20, false, false)
	m.ellipsoid(off + Vector3(0, 0.26, 0) * sc, Vector3(0.18, 0.05, 0.18) * sc, SKMesh.shade(c, 1.25), Basis.IDENTITY, 12, 6)
	if eye:
		m.ellipsoid(off + Vector3(0, 0.05, -0.41) * sc, Vector3(0.1, 0.07, 0.03) * sc, Color(1, 1, 1), Basis.IDENTITY, 10, 6)
		m.ellipsoid(off + Vector3(0, 0.05, -0.43) * sc, Vector3(0.045, 0.045, 0.02) * sc, Color(0.1, 0.05, 0.05), Basis.IDENTITY, 8, 5)


static func _crystal(m: SKMesh, c: Color, r: float) -> void:
	var top := Vector3(0, r * 1.5, 0)
	var bot := Vector3(0, -r * 1.2, 0)
	var ring: Array[Vector3] = []
	for i in 6:
		var a := TAU * i / 6.0
		ring.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	for i in 6:
		var a0 := ring[i]
		var a1 := ring[(i + 1) % 6]
		m.ftri_out(a0, a1, top, SKMesh.glow(SKMesh.shade(c, 1.1 if i % 2 == 0 else 0.9), 0.35), a0 + a1 + top)
		m.ftri_out(a0, a1, bot, SKMesh.glow(SKMesh.shade(c, 0.8 if i % 2 == 0 else 0.7), 0.35), a0 + a1 + bot)


static func _tmp_mushroom(cap: Color, spot: Color) -> SKMesh:
	var m := SKMesh.new()
	_mushroom(m, cap, spot)
	return m


static func _mushroom(m: SKMesh, cap: Color, spot: Color) -> void:
	m.lathe(Vector3(0, -0.45, 0), PackedVector2Array([Vector2(0.16, 0.0), Vector2(0.2, 0.12), Vector2(0.17, 0.4), Vector2(0.15, 0.48)]), PackedColorArray([Color(0.98, 0.95, 0.88)]), Basis.IDENTITY, 16, true, true)
	m.lathe(Vector3(0, -0.02, 0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.36, 0.0), Vector2(0.42, 0.08), Vector2(0.38, 0.22), Vector2(0.25, 0.38), Vector2(0.0, 0.45)]), PackedColorArray([cap]), Basis.IDENTITY, 20, false, false)
	for i in 5:
		var a := TAU * i / 5.0
		m.ellipsoid(Vector3(cos(a) * 0.27, 0.22, sin(a) * 0.27), Vector3(0.09, 0.05, 0.09), spot, _basis_up(Vector3(cos(a) * 0.6, 1.0, sin(a) * 0.6)), 10, 5)
	m.ellipsoid(Vector3(0, 0.42, 0), Vector3(0.1, 0.04, 0.1), spot, Basis.IDENTITY, 10, 5)
	for side: float in [-1.0, 1.0]:
		m.ellipsoid(Vector3(side * 0.07, -0.2, -0.165), Vector3(0.028, 0.05, 0.02), Color(0.1, 0.1, 0.12), Basis.IDENTITY, 8, 5)


static func _basis_up(up: Vector3) -> Basis:
	var y := up.normalized()
	var x := y.cross(Vector3.FORWARD).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


static func _star(m: SKMesh, c: Color) -> void:
	var poly := PackedVector2Array()
	for i in 10:
		var a := PI / 2.0 + TAU * i / 10.0
		var r := 0.5 if i % 2 == 0 else 0.22
		poly.append(Vector2(cos(a), sin(a)) * r)
	m.extrude(poly, 0.2, c, Transform3D.IDENTITY, SKMesh.shade(c, 0.85), false)
	m.extrude(PackedVector2Array([Vector2(-0.1, 0.0), Vector2(0.0, 0.1), Vector2(0.1, 0.0), Vector2(0.0, -0.1)]), 0.24, Color(1.0, 1.0, 0.9), Transform3D.IDENTITY)


static func _coin(m: SKMesh) -> void:
	var gold := Color(1.0, 0.8, 0.22)
	m.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, -0.06), Vector2(0.3, -0.06), Vector2(0.34, -0.03), Vector2(0.34, 0.03), Vector2(0.3, 0.06), Vector2(0.0, 0.06)]),
		PackedColorArray([gold]), Basis(Vector3.RIGHT, PI / 2.0), 22, false, false)
	m.rounded_box(Vector3(0, 0, -0.065), Vector3(0.14, 0.2, 0.02), 0.03, SKMesh.shade(gold, 0.8), Basis.IDENTITY, 2)
	m.rounded_box(Vector3(0, 0, 0.065), Vector3(0.14, 0.2, 0.02), 0.03, SKMesh.shade(gold, 0.8), Basis.IDENTITY, 2)


static func _flower(m: SKMesh, petal: Color, core: Color) -> void:
	m.capsule(Vector3(0, -0.5, 0), Vector3(0, -0.05, 0), 0.04, 0.04, Color(0.3, 0.6, 0.25), 8, 2)
	for side: float in [-1.0, 1.0]:
		m.ellipsoid(Vector3(side * 0.12, -0.3, 0), Vector3(0.12, 0.04, 0.06), Color(0.35, 0.65, 0.28), Basis(Vector3.BACK, side * 0.4), 10, 5)
	for i in 6:
		var a := TAU * i / 6.0
		m.ellipsoid(Vector3(cos(a) * 0.2, 0.05 + sin(a) * 0.2, 0), Vector3(0.14, 0.14, 0.05), petal, Basis(Vector3.BACK, a), 12, 6)
	m.ellipsoid(Vector3(0, 0.05, -0.03), Vector3(0.13, 0.13, 0.08), core, Basis.IDENTITY, 12, 8)


## Item-Kiste: durchscheinender Würfel mit Regenbogen-Kanten und leuchtendem Kern.
static func _box(m: SKMesh, tr: SKMesh, tint: Color, fake: bool) -> void:
	var colfn := func(p: Vector3, d: Vector3) -> Color:
		var h := fposmod(atan2(p.z, p.x) / TAU + p.y * 0.4, 1.0)
		var c := Color.from_hsv(h, 0.55, 1.0) * tint
		c.a = 0.42
		return c
	tr.rounded_box(Vector3.ZERO, Vector3(0.9, 0.9, 0.9), 0.12, Color(1, 1, 1, 0.4), Basis.IDENTITY, 2, colfn)
	var core := Color(1.0, 0.95, 0.6) if not fake else Color(1.0, 0.5, 0.4)
	_crystal(m, core, 0.18)
	if fake:
		m.ellipsoid(Vector3(0, -0.05, 0), Vector3(0.05, 0.25, 0.05), SKMesh.glow(Color(1.0, 0.3, 0.2), 0.7), Basis(Vector3.BACK, PI), 8, 6)
