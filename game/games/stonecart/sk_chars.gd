class_name SKChars
extends RefCounted
## Die acht Fahrer als glatte, detaillierte Modelle. Je Figur: Körper (fest im Sitz), Kopf (dreht und neigt
## sich), Ober- und Unterarm mit Hand (Zwei-Gelenk-IK zum Lenkrad) und Anhängsel, die mitschwingen (Haare,
## Ohren, Schweife, Flügel, Antenne).
## Koordinaten: Sitzpunkt = Ursprung, vorne = −z, oben = +y. Arme sind entlang +y modelliert (Schulter bei 0).
##
## Crossover-Figuren nach ihren Vorbildern in Stonehub: Steinmagier (Athena: blaue Kapuze und Robe, Kristall-
## Amulett), Kim (Jumpocalypse: lange schwarze Haare, weißes Shirt, Jeansshorts), Bruno (Jumpocalypse: brauner
## Hund mit rotem Halstuch), R-7 (Jumpocalypse: Wartungsroboter, grau-blauer Kopf, türkises Visier, orange).
## Neu: Kiesel-Kobold, Kristallfee, Basalt-Bär, Bernstein-Fuchs.

const SKIN := Color(0.98, 0.80, 0.64)
const WHITE := Color(0.98, 0.98, 0.98)
const BLACK := Color(0.06, 0.06, 0.08)

static var _cache := {}


static func build(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var d: Dictionary
	match id:
		"kim":
			d = _kim()
		"bruno":
			d = _bruno()
		"r7":
			d = _r7()
		"kobold":
			d = _kobold()
		"fee":
			d = _fee()
		"baer":
			d = _baer()
		"fuchs":
			d = _fuchs()
		_:
			d = _magier()
	# in Meshes umwandeln
	var out := {}
	for key: String in d:
		var v = d[key]
		if v is SKMesh:
			out[key] = (v as SKMesh).commit(null, SKArt.glossy())
		else:
			out[key] = v
	var extras: Array = []
	for e: Dictionary in d.get("extras", []):
		var e2 := e.duplicate()
		var mat: Material = SKArt.trans(0.4) if e.get("trans", false) else SKArt.glossy()
		e2["mesh"] = (e["mesh"] as SKMesh).commit(null, mat)
		extras.append(e2)
	out["extras"] = extras
	_cache[id] = out
	return out


# --- Bausteine -----------------------------------------------------------------------------------

## Punkt auf der Oberfläche eines Ellipsoids (Mitte c, Radien r) in Richtung yaw/pitch (0/0 = nach vorn −z).
static func _surf(c: Vector3, r: Vector3, yaw: float, pitch: float, out := 0.0) -> Vector3:
	var d := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var p := c + d * r
	var n := Vector3(d.x / r.x, d.y / r.y, d.z / r.z).normalized()
	return p + n * out


static func _normal(r: Vector3, yaw: float, pitch: float) -> Vector3:
	var d := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	return Vector3(d.x / r.x, d.y / r.y, d.z / r.z).normalized()


## Basis, deren z-Achse entlang n zeigt (für flache Teile auf einer Oberfläche).
static func _onto(n: Vector3) -> Basis:
	var z := n.normalized()
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 1e-6:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)


## Auge: Augapfel, Iris, Pupille, Glanzpunkt. size = Radius des Augapfels.
static func _eye(m: SKMesh, hc: Vector3, hr: Vector3, yaw: float, pitch: float, size: float, iris: Color, tall := 1.25) -> void:
	var n := _normal(hr, yaw, pitch)
	var b := _onto(n)
	var p := _surf(hc, hr, yaw, pitch, -size * 0.35)
	m.ellipsoid(p, Vector3(size, size * tall, size * 0.7), WHITE, b, 14, 8)
	var ip := p + n * size * 0.52
	m.ellipsoid(ip + b.y * size * 0.08, Vector3(size * 0.62, size * 0.75 * tall, size * 0.25), iris, b, 12, 6)
	m.ellipsoid(ip + n * size * 0.14 + b.y * size * 0.08, Vector3(size * 0.32, size * 0.42 * tall, size * 0.15), BLACK, b, 10, 6)
	m.ellipsoid(ip + n * size * 0.24 + b.y * size * 0.38 + b.x * size * 0.22, Vector3(size * 0.14, size * 0.14, size * 0.06),
		WHITE, b, 8, 4)


static func _brow(m: SKMesh, hc: Vector3, hr: Vector3, yaw: float, pitch: float, w: float, col: Color, tilt := 0.0) -> void:
	var n := _normal(hr, yaw, pitch)
	var b := _onto(n)
	var p := _surf(hc, hr, yaw, pitch, 0.004)
	var dx := b.x * w * cos(tilt) + b.y * w * sin(tilt)
	m.capsule(p - dx, p + dx, 0.011, 0.011, col, 8, 2)


## Lächeln als gebogene Röhre.
static func _smile(m: SKMesh, hc: Vector3, hr: Vector3, pitch: float, w: float, col: Color, depth := 0.6) -> void:
	var path := PackedVector3Array()
	for i in 7:
		var t := (float(i) / 6.0 - 0.5)
		var yaw := t * w
		var pp := pitch - (1.0 - 4.0 * t * t) * 0.07 * depth
		path.append(_surf(hc, hr, yaw, pp, 0.002))
	m.tube(path, PackedFloat32Array([0.011]), PackedColorArray([col]), 6, true, true)


## Rumpf als Drehkörper: Profil (Radius x, Höhe y) mit Tiefenfaktor (flacher von vorn nach hinten).
static func _torso(m: SKMesh, base: Vector3, prof: PackedVector2Array, col: Color, depth := 0.8, lean := 0.12,
		colors := PackedColorArray()) -> void:
	var cols := colors if colors.size() == prof.size() else PackedColorArray([col])
	var b := Basis(Vector3.RIGHT, -lean) * Basis.from_scale(Vector3(1.0, 1.0, depth))
	m.lathe(base, prof, cols, b, 22, true, true)


## Beine sitzend: Oberschenkel nach vorn, Unterschenkel nach unten-vorn, Schuh.
static func _legs(m: SKMesh, thigh_col: Color, shin_col: Color, shoe_col: Color, r := 0.065, spread := 0.11,
		knee_col: Color = Color(0, 0, 0, 0)) -> void:
	for side: float in [-1.0, 1.0]:
		var hip := Vector3(side * spread, 0.06, 0.0)
		var knee := Vector3(side * (spread + 0.02), 0.2, -0.34)
		var foot := Vector3(side * (spread + 0.02), 0.02, -0.6)
		m.capsule(hip, knee, r * 1.1, r, thigh_col, 12, 3, knee_col if knee_col.a > 0.0 else thigh_col)
		m.capsule(knee, foot + Vector3(0, 0.05, 0.02), r * 0.92, r * 0.8, shin_col, 12, 3)
		m.ellipsoid(foot + Vector3(0, 0.02, -0.04), Vector3(r * 1.05, r * 0.85, r * 1.7), shoe_col, Basis.IDENTITY, 14, 8)


## Arm-Teile: Oberarm (Kapsel entlang +y) und Unterarm mit Hand.
static func _arm(upper_len: float, fore_len: float, r: float, upper_col: Color, fore_col: Color, hand_col: Color,
		cuff: Color = Color(0, 0, 0, 0), mitten := true, hand_r := 1.0) -> Array:
	var up := SKMesh.new()
	up.capsule(Vector3.ZERO, Vector3(0, upper_len, 0), r * 1.1, r * 0.95, upper_col, 12, 3)
	var fo := SKMesh.new()
	fo.capsule(Vector3.ZERO, Vector3(0, fore_len, 0), r * 0.95, r * 0.85, fore_col, 12, 3)
	if cuff.a > 0.0:
		var pr := PackedVector2Array([Vector2(r * 0.9, fore_len * 0.62), Vector2(r * 1.35, fore_len * 0.8), Vector2(r * 1.25, fore_len * 0.95), Vector2(r * 0.9, fore_len * 0.97)])
		fo.lathe(Vector3.ZERO, pr, PackedColorArray([cuff]), Basis.IDENTITY, 14, false, false)
	var hr := r * 1.15 * hand_r
	if mitten:
		fo.ellipsoid(Vector3(0, fore_len + hr * 0.75, 0), Vector3(hr, hr * 1.15, hr * 0.8), hand_col, Basis.IDENTITY, 12, 8)
		fo.ellipsoid(Vector3(hr * 0.7, fore_len + hr * 0.5, -hr * 0.3), Vector3(hr * 0.38, hr * 0.6, hr * 0.38), hand_col,
			Basis(Vector3.FORWARD, 0.6), 8, 5)
	return [up, fo]


# --- Steinmagier (Athena) ---------------------------------------------------------------------------

static func _magier() -> Dictionary:
	var robe := Color(0.33, 0.43, 0.68)
	var robe_d := Color(0.22, 0.29, 0.50)
	var hood := Color(0.40, 0.50, 0.72)
	var trim := Color(0.95, 0.80, 0.32)
	var crystal := SKMesh.glow(Color(0.47, 0.92, 0.84), 0.7)
	var body := SKMesh.new()
	_legs(body, robe_d, robe_d, Color(0.48, 0.31, 0.18), 0.07)
	_torso(body, Vector3(0, 0.02, 0.02), PackedVector2Array([Vector2(0.18, 0.0), Vector2(0.2, 0.1), Vector2(0.17, 0.26),
		Vector2(0.16, 0.36), Vector2(0.12, 0.44), Vector2(0.06, 0.48)]), robe, 0.78)
	# Gürtel mit goldener Schnalle
	var belt := PackedVector2Array([Vector2(0.192, 0.12), Vector2(0.196, 0.14), Vector2(0.192, 0.16)])
	body.lathe(Vector3(0, 0.02, 0.02), belt, PackedColorArray([Color(0.45, 0.28, 0.16)]), Basis(Vector3.RIGHT, -0.12) * Basis.from_scale(Vector3(1, 1, 0.8)), 22, false, false)
	body.rounded_box(Vector3(0, 0.155, -0.14), Vector3(0.07, 0.05, 0.02), 0.01, trim, Basis(Vector3.RIGHT, -0.12), 2)
	# Kragen und Amulett
	body.ellipsoid(Vector3(0, 0.46, 0.0), Vector3(0.15, 0.05, 0.12), hood, Basis.IDENTITY, 16, 8)
	body.ellipsoid(Vector3(0, 0.33, -0.13), Vector3(0.035, 0.05, 0.02), crystal, Basis(Vector3.RIGHT, 0.2), 8, 6)
	body.capsule(Vector3(-0.06, 0.45, -0.1), Vector3(0, 0.37, -0.13), 0.006, 0.006, trim, 6, 2)
	body.capsule(Vector3(0.06, 0.45, -0.1), Vector3(0, 0.37, -0.13), 0.006, 0.006, trim, 6, 2)
	# Stab auf dem Rücken
	body.capsule(Vector3(-0.22, 0.0, 0.2), Vector3(0.18, 0.78, 0.2), 0.018, 0.018, Color(0.45, 0.30, 0.18), 8, 2)
	body.ellipsoid(Vector3(0.2, 0.83, 0.2), Vector3(0.04, 0.07, 0.04), crystal, Basis(Vector3.FORWARD, -0.5), 8, 6)
	# Kopf
	var head := SKMesh.new()
	var hc := Vector3.ZERO
	var hr := Vector3(0.17, 0.18, 0.17)
	head.ellipsoid(hc, hr, SKIN, Basis.IDENTITY, 22, 14)
	_eye(head, hc, hr, -0.36, 0.08, 0.04, Color(0.22, 0.32, 0.62))
	_eye(head, hc, hr, 0.36, 0.08, 0.04, Color(0.22, 0.32, 0.62))
	_brow(head, hc, hr, -0.38, 0.35, 0.03, Color(0.38, 0.24, 0.14), 0.1)
	_brow(head, hc, hr, 0.38, 0.35, 0.03, Color(0.38, 0.24, 0.14), -0.1)
	head.ellipsoid(_surf(hc, hr, 0.0, -0.12, 0.01), Vector3(0.025, 0.022, 0.025), SKMesh.shade(SKIN, 0.92), Basis.IDENTITY, 8, 6)
	_smile(head, hc, hr, -0.42, 0.5, Color(0.55, 0.25, 0.22))
	# Haarsträhnen unter der Kapuze
	for i in 5:
		var yaw := -0.5 + i * 0.25
		head.ellipsoid(_surf(hc, hr, yaw, 0.62, -0.01), Vector3(0.05, 0.03, 0.04), Color(0.42, 0.27, 0.15), _onto(_normal(hr, yaw, 0.62)), 10, 6)
	# Kapuze: Schale hinter und über dem Gesicht, Saum, Zipfel
	head.ellipsoid(hc + Vector3(0, 0.05, 0.05), Vector3(0.215, 0.23, 0.2), hood, Basis.IDENTITY, 22, 14)
	var rim := PackedVector3Array()
	for i in 17:
		var a := PI * (0.12 + 0.76 * i / 16.0)
		rim.append(hc + Vector3(cos(a) * -0.19 * -1.0, -0.17 + sin(a) * 0.36, -0.12 - sin(a) * 0.03))
	head.tube(rim, PackedFloat32Array([0.028]), PackedColorArray([robe_d]), 8, true, true)
	var tip := PackedVector3Array([hc + Vector3(0, 0.2, 0.15), hc + Vector3(0, 0.25, 0.27), hc + Vector3(0, 0.22, 0.38), hc + Vector3(0, 0.14, 0.45)])
	head.tube(tip, PackedFloat32Array([0.09, 0.06, 0.035, 0.012]), PackedColorArray([hood]), 10, false, true)
	var arm := _arm(0.2, 0.21, 0.052, robe, robe, SKIN, robe_d)
	return {"body": body, "head": head, "head_pivot": Vector3(0, 0.66, 0.0), "shoulder": Vector3(0.17, 0.42, 0.0),
		"upper": 0.2, "fore": 0.23, "upper_mesh": arm[0], "fore_mesh": arm[1], "scale": 1.0, "extras": []}


# --- Kim (Jumpocalypse) -----------------------------------------------------------------------------

static func _kim() -> Dictionary:
	var shirt := Color(0.97, 0.97, 0.98)
	var jeans := Color(0.30, 0.46, 0.72)
	var hair := Color(0.10, 0.10, 0.16)
	var red := Color(0.86, 0.22, 0.20)
	var body := SKMesh.new()
	_legs(body, jeans, SKIN, Color(0.96, 0.96, 0.97), 0.06, 0.1, SKIN)
	# Shorts über den Oberschenkeln
	for side: float in [-1.0, 1.0]:
		body.capsule(Vector3(side * 0.1, 0.07, 0.0), Vector3(side * 0.11, 0.13, -0.17), 0.075, 0.07, jeans, 12, 3)
	_torso(body, Vector3(0, 0.02, 0.02), PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.16, 0.08), Vector2(0.135, 0.2),
		Vector2(0.15, 0.32), Vector2(0.13, 0.42), Vector2(0.05, 0.47)]), shirt, 0.72,
		0.12, PackedColorArray([jeans, jeans, shirt, shirt, shirt, shirt]))
	body.capsule(Vector3(0, 0.44, 0.0), Vector3(0, 0.5, 0.0), 0.04, 0.04, SKIN, 10, 2)
	# rote Akzentnaht am Shirt
	body.rounded_box(Vector3(0, 0.3, -0.115), Vector3(0.16, 0.02, 0.01), 0.005, red, Basis(Vector3.RIGHT, -0.12), 1)
	var head := SKMesh.new()
	var hc := Vector3.ZERO
	var hr := Vector3(0.155, 0.17, 0.155)
	head.ellipsoid(hc, hr, SKIN, Basis.IDENTITY, 22, 14)
	_eye(head, hc, hr, -0.36, 0.02, 0.042, Color(0.25, 0.18, 0.15), 1.35)
	_eye(head, hc, hr, 0.36, 0.02, 0.042, Color(0.25, 0.18, 0.15), 1.35)
	_brow(head, hc, hr, -0.36, 0.33, 0.028, hair, 0.08)
	_brow(head, hc, hr, 0.36, 0.33, 0.028, hair, -0.08)
	_smile(head, hc, hr, -0.4, 0.42, Color(0.7, 0.3, 0.3))
	head.ellipsoid(_surf(hc, hr, -0.62, -0.25, 0.003), Vector3(0.03, 0.018, 0.01), Color(1.0, 0.62, 0.6), _onto(_normal(hr, -0.62, -0.25)), 8, 4)
	head.ellipsoid(_surf(hc, hr, 0.62, -0.25, 0.003), Vector3(0.03, 0.018, 0.01), Color(1.0, 0.62, 0.6), _onto(_normal(hr, 0.62, -0.25)), 8, 4)
	# Haare: Kappe, Pony, Seitensträhnen
	head.ellipsoid(hc + Vector3(0, 0.035, 0.02), Vector3(0.168, 0.168, 0.168), hair, Basis.IDENTITY, 22, 14)
	for i in 6:
		var yaw := -0.55 + i * 0.22
		head.ellipsoid(_surf(hc, hr, yaw, 0.5, 0.0), Vector3(0.045, 0.06, 0.03), hair, _onto(_normal(hr, yaw, 0.5)) * Basis(Vector3.FORWARD, yaw * 0.6), 10, 6)
	for side: float in [-1.0, 1.0]:
		var strand := PackedVector3Array([hc + Vector3(side * 0.15, 0.06, -0.02), hc + Vector3(side * 0.16, -0.06, -0.01), hc + Vector3(side * 0.15, -0.18, 0.02)])
		head.tube(strand, PackedFloat32Array([0.04, 0.035, 0.015]), PackedColorArray([hair]), 8, false, true)
	# rotes Haarband
	var band := PackedVector3Array()
	for i in 13:
		var a := PI * (0.05 + 0.9 * i / 12.0)
		band.append(hc + Vector3(-cos(a) * 0.17, 0.1 + sin(a) * 0.075, 0.02 + sin(a) * 0.02))
	head.tube(band, PackedFloat32Array([0.013]), PackedColorArray([red]), 6, true, true)
	# lange Haare hinten (schwingen): drei Glieder
	var extras: Array = []
	for j in 3:
		var hm := SKMesh.new()
		var w := 0.15 - j * 0.03
		hm.ellipsoid(Vector3(0, -0.08, 0.0), Vector3(w, 0.11, 0.05), hair, Basis.IDENTITY, 14, 8)
		extras.append({"mesh": hm, "pivot": Vector3(0, 0.66 - 0.02 - j * 0.14, 0.1 + j * 0.03), "kind": "hair", "seg": j})
	var arm := _arm(0.19, 0.21, 0.042, shirt, SKIN, SKIN)
	return {"body": body, "head": head, "head_pivot": Vector3(0, 0.66, 0.0), "shoulder": Vector3(0.16, 0.42, 0.0),
		"upper": 0.19, "fore": 0.23, "upper_mesh": arm[0], "fore_mesh": arm[1], "scale": 1.0, "extras": extras}


# --- Bruno (Jumpocalypse) ---------------------------------------------------------------------------

static func _bruno() -> Dictionary:
	var fur := Color(0.69, 0.47, 0.26)
	var light := Color(0.86, 0.68, 0.45)
	var dark := Color(0.43, 0.27, 0.16)
	var scarf := Color(0.84, 0.22, 0.20)
	var body := SKMesh.new()
	_legs(body, fur, fur, light, 0.07, 0.1)
	_torso(body, Vector3(0, 0.02, 0.02), PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.17, 0.1), Vector2(0.15, 0.24),
		Vector2(0.13, 0.36), Vector2(0.08, 0.44), Vector2(0.03, 0.46)]), fur, 0.85, 0.15)
	body.ellipsoid(Vector3(0, 0.24, -0.1), Vector3(0.11, 0.15, 0.06), light, Basis(Vector3.RIGHT, -0.15), 14, 8)
	# Halstuch
	body.ellipsoid(Vector3(0, 0.43, 0.0), Vector3(0.14, 0.05, 0.12), scarf, Basis.IDENTITY, 16, 8)
	body.ellipsoid(Vector3(0, 0.38, -0.12), Vector3(0.06, 0.07, 0.02), scarf, Basis(Vector3.RIGHT, 0.3), 10, 6)
	var head := SKMesh.new()
	var hc := Vector3.ZERO
	var hr := Vector3(0.155, 0.15, 0.16)
	head.ellipsoid(hc, hr, fur, Basis.IDENTITY, 22, 14)
	# Schnauze, Nase, Zunge
	head.ellipsoid(hc + Vector3(0, -0.05, -0.14), Vector3(0.09, 0.07, 0.09), light, Basis.IDENTITY, 16, 10)
	head.ellipsoid(hc + Vector3(0, -0.01, -0.225), Vector3(0.035, 0.025, 0.022), BLACK, Basis.IDENTITY, 10, 6)
	head.ellipsoid(hc + Vector3(0.02, -0.11, -0.17), Vector3(0.03, 0.012, 0.04), Color(0.95, 0.45, 0.5), Basis(Vector3.RIGHT, 0.4), 10, 6)
	_eye(head, hc, hr, -0.4, 0.18, 0.035, Color(0.2, 0.12, 0.08), 1.1)
	_eye(head, hc, hr, 0.4, 0.18, 0.035, Color(0.2, 0.12, 0.08), 1.1)
	_brow(head, hc, hr, -0.4, 0.42, 0.025, dark, 0.15)
	_brow(head, hc, hr, 0.4, 0.42, 0.025, dark, -0.15)
	# Fliegerbrille auf der Stirn
	for side: float in [-1.0, 1.0]:
		var gp := _surf(hc, hr, side * 0.28, 0.62, 0.01)
		var gb := _onto(_normal(hr, side * 0.28, 0.62))
		head.ellipsoid(gp, Vector3(0.042, 0.035, 0.02), Color(0.3, 0.3, 0.32), gb, 12, 6)
		head.ellipsoid(gp + gb.z * 0.012, Vector3(0.032, 0.026, 0.012), SKMesh.glow(Color(0.5, 0.8, 0.95), 0.3), gb, 12, 6)
	var strap := PackedVector3Array()
	for i in 11:
		var a := PI * i / 10.0
		strap.append(hc + Vector3(-cos(a) * 0.158, 0.09 + sin(a) * 0.05, 0.02 + sin(a) * 0.05))
	head.tube(strap, PackedFloat32Array([0.01]), PackedColorArray([Color(0.3, 0.2, 0.12)]), 6, true, true)
	var extras: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := SKMesh.new()
		ear.ellipsoid(Vector3(0, -0.08, 0), Vector3(0.05, 0.1, 0.025), dark, Basis(Vector3.FORWARD, side * 0.15), 12, 8)
		extras.append({"mesh": ear, "pivot": Vector3(side * 0.13, 0.66 + 0.09, 0.03), "kind": "ear", "side": side, "parent": "head"})
	var tail := SKMesh.new()
	tail.capsule(Vector3.ZERO, Vector3(0, 0.0, 0.2), 0.04, 0.025, fur, 10, 3, light)
	extras.append({"mesh": tail, "pivot": Vector3(0, 0.05, 0.15), "kind": "tail"})
	var arm := _arm(0.17, 0.19, 0.05, fur, fur, light)
	return {"body": body, "head": head, "head_pivot": Vector3(0, 0.62, 0.0), "shoulder": Vector3(0.15, 0.39, 0.0),
		"upper": 0.17, "fore": 0.21, "upper_mesh": arm[0], "fore_mesh": arm[1], "scale": 0.92, "extras": extras}


# --- R-7 (Jumpocalypse) -------------------------------------------------------------------------------

static func _r7() -> Dictionary:
	var grey := Color(0.56, 0.62, 0.70)
	var grey_d := Color(0.40, 0.45, 0.53)
	var orange := Color(0.93, 0.66, 0.20)
	var orange_l := Color(1.0, 0.82, 0.40)
	var cyan := SKMesh.glow(Color(0.35, 0.94, 0.86), 0.85)
	var body := SKMesh.new()
	for side: float in [-1.0, 1.0]:
		var hip := Vector3(side * 0.12, 0.06, 0.0)
		var knee := Vector3(side * 0.13, 0.2, -0.34)
		var foot := Vector3(side * 0.13, 0.03, -0.58)
		body.capsule(hip, knee, 0.06, 0.055, grey_d, 12, 3)
		body.ellipsoid(knee, Vector3(0.06, 0.06, 0.06), grey, Basis.IDENTITY, 12, 8)
		body.capsule(knee, foot + Vector3(0, 0.05, 0), 0.055, 0.05, grey_d, 12, 3)
		body.rounded_box(foot + Vector3(0, 0.02, -0.03), Vector3(0.12, 0.08, 0.2), 0.03, grey, Basis.IDENTITY, 2)
	body.rounded_box(Vector3(0, 0.08, 0.02), Vector3(0.3, 0.12, 0.24), 0.05, grey_d, Basis.IDENTITY, 3)
	body.rounded_box(Vector3(0, 0.28, 0.02), Vector3(0.36, 0.32, 0.26), 0.07, orange, Basis(Vector3.RIGHT, -0.1), 3)
	body.rounded_box(Vector3(0, 0.3, -0.105), Vector3(0.22, 0.18, 0.04), 0.03, orange_l, Basis(Vector3.RIGHT, -0.1), 2)
	body.ellipsoid(Vector3(0, 0.3, -0.13), Vector3(0.045, 0.045, 0.02), cyan, Basis(Vector3.RIGHT, -0.1), 12, 6)
	for i in 3:
		body.rounded_box(Vector3(0, 0.17 + i * 0.03, -0.12), Vector3(0.16, 0.012, 0.01), 0.004, grey_d, Basis(Vector3.RIGHT, -0.1), 1)
	# Schulterkugeln, Hals
	for side: float in [-1.0, 1.0]:
		body.ellipsoid(Vector3(side * 0.2, 0.42, 0.0), Vector3(0.07, 0.07, 0.07), grey, Basis.IDENTITY, 14, 8)
	body.capsule(Vector3(0, 0.44, 0.0), Vector3(0, 0.52, 0.0), 0.035, 0.035, grey_d, 10, 2)
	# Werkzeugtasche
	body.rounded_box(Vector3(0.19, 0.12, 0.05), Vector3(0.05, 0.12, 0.12), 0.02, Color(0.35, 0.28, 0.22), Basis.IDENTITY, 2)
	var head := SKMesh.new()
	head.rounded_box(Vector3.ZERO, Vector3(0.32, 0.25, 0.27), 0.08, grey, Basis.IDENTITY, 3)
	head.rounded_box(Vector3(0, 0.02, -0.12), Vector3(0.25, 0.09, 0.06), 0.035, Color(0.08, 0.1, 0.12), Basis.IDENTITY, 2)
	head.rounded_box(Vector3(0, 0.02, -0.145), Vector3(0.22, 0.06, 0.02), 0.02, cyan, Basis.IDENTITY, 2)
	for side: float in [-1.0, 1.0]:
		head.ellipsoid(Vector3(side * 0.165, 0.0, 0.0), Vector3(0.02, 0.06, 0.06), grey_d, Basis.IDENTITY, 12, 8)
		head.ellipsoid(Vector3(side * 0.18, 0.0, 0.0), Vector3(0.012, 0.03, 0.03), orange, Basis.IDENTITY, 10, 6)
	head.rounded_box(Vector3(0, -0.08, -0.13), Vector3(0.12, 0.02, 0.02), 0.008, grey_d, Basis.IDENTITY, 1)
	var extras: Array = []
	var ant := SKMesh.new()
	ant.capsule(Vector3.ZERO, Vector3(0, 0.14, 0), 0.008, 0.008, grey_d, 6, 2)
	ant.ellipsoid(Vector3(0, 0.16, 0), Vector3(0.025, 0.025, 0.025), SKMesh.glow(Color(1.0, 0.75, 0.25), 0.9), Basis.IDENTITY, 10, 6)
	extras.append({"mesh": ant, "pivot": Vector3(-0.07, 0.66 + 0.12, 0.02), "kind": "antenna", "parent": "head"})
	var up := SKMesh.new()
	up.capsule(Vector3.ZERO, Vector3(0, 0.2, 0), 0.04, 0.04, grey_d, 10, 2)
	up.ellipsoid(Vector3(0, 0.2, 0), Vector3(0.05, 0.05, 0.05), grey, Basis.IDENTITY, 12, 6)
	var fo := SKMesh.new()
	fo.capsule(Vector3.ZERO, Vector3(0, 0.2, 0), 0.045, 0.04, orange, 10, 2)
	fo.rounded_box(Vector3(0, 0.22, 0), Vector3(0.08, 0.05, 0.07), 0.02, grey, Basis.IDENTITY, 2)
	for k in 3:
		var a := TAU * k / 3.0
		fo.capsule(Vector3(cos(a) * 0.025, 0.24, sin(a) * 0.025), Vector3(cos(a) * 0.03, 0.29, sin(a) * 0.03), 0.012, 0.01, grey_d, 6, 2)
	return {"body": body, "head": head, "head_pivot": Vector3(0, 0.66, 0.0), "shoulder": Vector3(0.2, 0.42, 0.0),
		"upper": 0.2, "fore": 0.25, "upper_mesh": up, "fore_mesh": fo, "scale": 1.1, "extras": extras}


# --- Kiesel-Kobold (neu) ------------------------------------------------------------------------------

static func _kobold() -> Dictionary:
	var stone := Color(0.66, 0.66, 0.62)
	var stone_d := Color(0.52, 0.52, 0.50)
	var moss := Color(0.44, 0.64, 0.28)
	var speck := func(d: Vector3) -> Color:
		var h := fposmod(sin(d.x * 41.0 + d.y * 17.0 + d.z * 29.0) * 43758.5, 1.0)
		return stone if h > 0.18 else stone_d
	var body := SKMesh.new()
	_legs(body, stone_d, stone_d, Color(0.40, 0.30, 0.22), 0.055, 0.09)
	body.ellipsoid(Vector3(0, 0.2, 0.0), Vector3(0.16, 0.2, 0.14), stone, Basis(Vector3.RIGHT, -0.1), 20, 12, speck)
	# Kieselkette
	for i in 7:
		var a := PI * (0.15 + 0.7 * i / 6.0)
		body.ellipsoid(Vector3(-cos(a) * 0.12, 0.34 - sin(a) * 0.06, -0.1 - sin(a) * 0.04), Vector3(0.02, 0.02, 0.018),
			[Color(0.9, 0.5, 0.4), Color(0.5, 0.7, 0.9), Color(0.95, 0.85, 0.5)][i % 3], Basis.IDENTITY, 8, 5)
	# Moosgürtel
	body.ellipsoid(Vector3(0, 0.1, 0.0), Vector3(0.165, 0.035, 0.145), moss, Basis.IDENTITY, 18, 6)
	var head := SKMesh.new()
	var hc := Vector3.ZERO
	var hr := Vector3(0.17, 0.15, 0.16)
	head.ellipsoid(hc, hr, stone, Basis.IDENTITY, 22, 14, speck)
	_eye(head, hc, hr, -0.38, 0.12, 0.05, Color(0.62, 0.78, 0.2), 1.15)
	_eye(head, hc, hr, 0.38, 0.12, 0.05, Color(0.62, 0.78, 0.2), 1.15)
	_brow(head, hc, hr, -0.4, 0.46, 0.035, stone_d, 0.3)
	_brow(head, hc, hr, 0.4, 0.46, 0.035, stone_d, -0.3)
	head.ellipsoid(_surf(hc, hr, 0.0, -0.08, 0.02), Vector3(0.04, 0.035, 0.04), stone_d, Basis.IDENTITY, 10, 6)
	# breites Grinsen mit Zähnen
	_smile(head, hc, hr, -0.48, 0.9, Color(0.25, 0.15, 0.12), 1.0)
	for i in 4:
		var yaw := -0.18 + i * 0.12
		head.rounded_box(_surf(hc, hr, yaw, -0.47, 0.004), Vector3(0.02, 0.022, 0.01), 0.004, WHITE, _onto(_normal(hr, yaw, -0.47)), 1)
	# Moosbüschel auf dem Kopf
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var a := TAU * i / 7.0
		head.ellipsoid(hc + Vector3(cos(a) * 0.05, 0.14 + rng.randf() * 0.02, sin(a) * 0.05), Vector3(0.05, 0.04, 0.05),
			SKMesh.shade(moss, 0.9 + rng.randf() * 0.2), Basis.IDENTITY, 10, 6)
	head.ellipsoid(hc + Vector3(0, 0.18, 0), Vector3(0.04, 0.04, 0.04), SKMesh.shade(moss, 1.1), Basis.IDENTITY, 10, 6)
	head.ellipsoid(hc + Vector3(0.02, 0.22, 0.0), Vector3(0.02, 0.02, 0.02), Color(0.98, 0.95, 0.5), Basis.IDENTITY, 8, 5)
	var extras: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := SKMesh.new()
		var path := PackedVector3Array([Vector3.ZERO, Vector3(side * 0.08, 0.03, 0.01), Vector3(side * 0.16, 0.07, 0.03), Vector3(side * 0.22, 0.12, 0.05)])
		ear.tube(path, PackedFloat32Array([0.05, 0.045, 0.03, 0.006]), PackedColorArray([stone]), 10, true, true, 0.45)
		extras.append({"mesh": ear, "pivot": Vector3(side * 0.15, 0.6 + 0.02, 0.0), "kind": "ear_up", "side": side, "parent": "head"})
	var arm := _arm(0.16, 0.18, 0.04, stone, stone, stone_d)
	return {"body": body, "head": head, "head_pivot": Vector3(0, 0.6, 0.0), "shoulder": Vector3(0.14, 0.34, 0.0),
		"upper": 0.17, "fore": 0.2, "upper_mesh": arm[0], "fore_mesh": arm[1], "scale": 0.9, "extras": extras}


# --- Kristallfee (neu) ----------------------------------------------------------------------------------

static func _fee() -> Dictionary:
	var crystal := Color(0.70, 0.42, 0.90)
	var crystal_l := Color(0.95, 0.70, 0.96)
	var skin := Color(0.96, 0.86, 0.96)
	var body := SKMesh.new()
	_legs(body, crystal, skin, crystal_l, 0.05, 0.09)
	# Kristallkleid: facettierte Prismen
	var seg := 8
	var rows := [Vector2(0.17, 0.0), Vector2(0.19, 0.1), Vector2(0.12, 0.24), Vector2(0.14, 0.34), Vector2(0.06, 0.44)]
	for r in rows.size() - 1:
		var a0: Vector2 = rows[r]
		var a1: Vector2 = rows[r + 1]
		for i in seg:
			var t0 := TAU * i / seg + r * 0.2
			var t1 := TAU * (i + 1) / seg + r * 0.2
			var p00 := Vector3(cos(t0) * a0.x, a0.y + 0.02, sin(t0) * a0.x * 0.8)
			var p01 := Vector3(cos(t1) * a0.x, a0.y + 0.02, sin(t1) * a0.x * 0.8)
			var p10 := Vector3(cos(t0) * a1.x, a1.y + 0.02, sin(t0) * a1.x * 0.8)
			var p11 := Vector3(cos(t1) * a1.x, a1.y + 0.02, sin(t1) * a1.x * 0.8)
			var c := crystal.lerp(crystal_l, float((i + r) % 3) / 3.0)
			body.fquad_out(p00, p01, p11, p10, SKMesh.glow(c, 0.12), p00 + p01)
	body.ellipsoid(Vector3(0, 0.3, -0.1), Vector3(0.04, 0.05, 0.02), SKMesh.glow(Color(1.0, 0.85, 1.0), 0.9), Basis.IDENTITY, 10, 6)
	body.capsule(Vector3(0, 0.42, 0.0), Vector3(0, 0.5, 0.0), 0.035, 0.035, skin, 10, 2)
	var head := SKMesh.new()
	var hc := Vector3.ZERO
	var hr := Vector3(0.15, 0.165, 0.15)
	head.ellipsoid(hc, hr, skin, Basis.IDENTITY, 22, 14)
	_eye(head, hc, hr, -0.36, 0.04, 0.043, Color(0.55, 0.25, 0.75), 1.35)
	_eye(head, hc, hr, 0.36, 0.04, 0.043, Color(0.55, 0.25, 0.75), 1.35)
	_brow(head, hc, hr, -0.36, 0.36, 0.025, Color(0.6, 0.35, 0.7), 0.05)
	_brow(head, hc, hr, 0.36, 0.36, 0.025, Color(0.6, 0.35, 0.7), -0.05)
	_smile(head, hc, hr, -0.4, 0.36, Color(0.8, 0.35, 0.55))
	# Kristallhaar: Splitter
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	head.ellipsoid(hc + Vector3(0, 0.03, 0.02), Vector3(0.16, 0.16, 0.162), crystal_l, Basis.IDENTITY, 20, 12)
	for i in 11:
		var yaw := rng.randf_range(-2.4, 2.4)
		var pitch := rng.randf_range(0.2, 1.2)
		var base := _surf(hc, hr, yaw, pitch, -0.01)
		var n := _normal(hr, yaw, pitch)
		head.fcone(base, (n + Vector3(0, 0.6, 0.3)).normalized(), 0.035, 0.0,
			rng.randf_range(0.08, 0.15), 5, SKMesh.glow(crystal.lerp(crystal_l, rng.randf()), 0.3))
	# Krone
	for i in 5:
		var a := -0.6 + i * 0.3
		head.fcone(_surf(hc, hr, a, 0.75, 0.0), Vector3(sin(a) * 0.2, 1, -0.2).normalized(), 0.02, 0.0, 0.06 + (0.04 if i == 2 else 0.0), 4,
			SKMesh.glow(Color(1.0, 0.92, 0.55), 0.6))
	var extras: Array = []
	for side: float in [-1.0, 1.0]:
		for up_wing: bool in [true, false]:
			var w := SKMesh.new()
			var span := 0.32 if up_wing else 0.22
			var lift := 0.18 if up_wing else -0.06
			var poly := PackedVector2Array()
			for i in 12:
				var a := PI * i / 11.0
				poly.append(Vector2(cos(a) * span * 0.5 + span * 0.5, sin(a) * 0.09 + lift * (cos(a) * 0.5 + 0.5)))
			w.extrude(poly, 0.006, Color(0.85, 0.75, 1.0, 0.35), Transform3D(Basis(Vector3.UP, -PI / 2.0 if side > 0 else PI / 2.0) * Basis.from_scale(Vector3(side, 1, 1)), Vector3.ZERO))
			extras.append({"mesh": w, "pivot": Vector3(side * 0.05, 0.38 if up_wing else 0.3, 0.12), "kind": "wing", "side": side, "trans": true})
	var arm := _arm(0.17, 0.19, 0.036, crystal, skin, skin)
	return {"body": body, "head": head, "head_pivot": Vector3(0, 0.64, 0.0), "shoulder": Vector3(0.14, 0.4, 0.0),
		"upper": 0.18, "fore": 0.22, "upper_mesh": arm[0], "fore_mesh": arm[1], "scale": 0.9, "extras": extras}


# --- Basalt-Bär (neu) -----------------------------------------------------------------------------------

static func _baer() -> Dictionary:
	var basalt := Color(0.40, 0.40, 0.44)
	var basalt_l := Color(0.58, 0.57, 0.58)
	var lava := SKMesh.glow(Color(1.0, 0.48, 0.12), 0.95)
	var body := SKMesh.new()
	_legs(body, basalt, basalt, basalt_l, 0.085, 0.12)
	_torso(body, Vector3(0, 0.02, 0.03), PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.24, 0.12), Vector2(0.23, 0.28),
		Vector2(0.2, 0.4), Vector2(0.12, 0.48), Vector2(0.04, 0.5)]), basalt, 0.85, 0.15)
	body.ellipsoid(Vector3(0, 0.22, -0.15), Vector3(0.14, 0.16, 0.06), basalt_l, Basis(Vector3.RIGHT, -0.15), 14, 8)
	# Basaltsäulen auf dem Rücken (Sechskant-Prismen) und Lavarisse
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 9:
		var x := -0.16 + (i % 3) * 0.16
		var y := 0.18 + (i / 3) * 0.1
		body.fcyl(Vector3(x, y, 0.2), Vector3(0, 0.2, 1).normalized(), 0.06, 0.08 + rng.randf() * 0.06, 6, SKMesh.shade(basalt_l, 0.8 + rng.randf() * 0.3),
			SKMesh.shade(basalt_l, 1.15))
	for c in [[Vector3(-0.15, 0.1, -0.16), Vector3(-0.08, 0.3, -0.18), Vector3(-0.12, 0.42, -0.14)],
			[Vector3(0.18, 0.15, -0.14), Vector3(0.12, 0.28, -0.18)], [Vector3(0.21, 0.3, 0.05), Vector3(0.19, 0.12, 0.12)]]:
		var pts := PackedVector3Array()
		for q: Vector3 in c:
			pts.append(q)
		body.tube(pts, PackedFloat32Array([0.018]), PackedColorArray([lava]), 6, true, true)
	var head := SKMesh.new()
	var hc := Vector3.ZERO
	var hr := Vector3(0.19, 0.17, 0.18)
	head.ellipsoid(hc, hr, basalt, Basis.IDENTITY, 22, 14)
	head.ellipsoid(hc + Vector3(0, -0.05, -0.15), Vector3(0.1, 0.075, 0.08), basalt_l, Basis.IDENTITY, 16, 10)
	head.ellipsoid(hc + Vector3(0, -0.01, -0.225), Vector3(0.04, 0.028, 0.025), BLACK, Basis.IDENTITY, 10, 6)
	_eye(head, hc, hr, -0.36, 0.18, 0.032, Color(0.95, 0.5, 0.12), 1.0)
	_eye(head, hc, hr, 0.36, 0.18, 0.032, Color(0.95, 0.5, 0.12), 1.0)
	_brow(head, hc, hr, -0.36, 0.42, 0.035, BLACK, 0.25)
	_brow(head, hc, hr, 0.36, 0.42, 0.035, BLACK, -0.25)
	_smile(head, hc + Vector3(0, -0.02, -0.04), hr * 0.95, -0.55, 0.4, BLACK, 0.5)
	for side: float in [-1.0, 1.0]:
		head.ellipsoid(hc + Vector3(side * 0.14, 0.14, 0.02), Vector3(0.06, 0.06, 0.035), basalt, Basis.IDENTITY, 12, 8)
		head.ellipsoid(hc + Vector3(side * 0.14, 0.14, -0.005), Vector3(0.035, 0.035, 0.02), lava, Basis.IDENTITY, 10, 6)
	head.tube(PackedVector3Array([hc + Vector3(-0.05, 0.16, -0.05), hc + Vector3(0.0, 0.12, -0.1), hc + Vector3(0.06, 0.15, -0.07)]),
		PackedFloat32Array([0.013]), PackedColorArray([lava]), 6, true, true)
	head.tube(PackedVector3Array([hc + Vector3(-0.17, 0.02, -0.06), hc + Vector3(-0.18, -0.06, -0.02), hc + Vector3(-0.16, -0.1, 0.04)]),
		PackedFloat32Array([0.011]), PackedColorArray([lava]), 6, true, true)
	var arm := _arm(0.22, 0.23, 0.07, basalt, basalt, basalt_l, Color(0, 0, 0, 0), true, 1.1)
	return {"body": body, "head": head, "head_pivot": Vector3(0, 0.72, 0.02), "shoulder": Vector3(0.22, 0.44, 0.02),
		"upper": 0.22, "fore": 0.26, "upper_mesh": arm[0], "fore_mesh": arm[1], "scale": 1.15, "extras": []}


# --- Bernstein-Fuchs (neu) ------------------------------------------------------------------------------

static func _fuchs() -> Dictionary:
	var fur := Color(0.94, 0.52, 0.14)
	var cream := Color(0.99, 0.94, 0.84)
	var dark := Color(0.22, 0.14, 0.10)
	var amber := SKMesh.glow(Color(1.0, 0.70, 0.18), 0.5)
	var body := SKMesh.new()
	_legs(body, fur, dark, dark, 0.06, 0.1)
	_torso(body, Vector3(0, 0.02, 0.02), PackedVector2Array([Vector2(0.14, 0.0), Vector2(0.16, 0.1), Vector2(0.14, 0.24),
		Vector2(0.13, 0.36), Vector2(0.08, 0.44), Vector2(0.03, 0.47)]), fur, 0.82, 0.14)
	body.ellipsoid(Vector3(0, 0.3, -0.1), Vector3(0.1, 0.13, 0.05), cream, Basis(Vector3.RIGHT, -0.15), 14, 8)
	body.ellipsoid(Vector3(0, 0.42, -0.04), Vector3(0.12, 0.06, 0.1), cream, Basis.IDENTITY, 14, 8)
	var head := SKMesh.new()
	var hc := Vector3.ZERO
	var hr := Vector3(0.15, 0.14, 0.15)
	head.ellipsoid(hc, hr, fur, Basis.IDENTITY, 22, 14)
	# spitze Schnauze, Wangen
	head.capsule(hc + Vector3(0, -0.03, -0.08), hc + Vector3(0, -0.05, -0.24), 0.07, 0.025, cream, 14, 4)
	head.ellipsoid(hc + Vector3(0, -0.04, -0.26), Vector3(0.03, 0.022, 0.022), BLACK, Basis.IDENTITY, 10, 6)
	for side: float in [-1.0, 1.0]:
		head.ellipsoid(hc + Vector3(side * 0.1, -0.06, -0.08), Vector3(0.06, 0.05, 0.05), cream, Basis.IDENTITY, 12, 8)
	_eye(head, hc, hr, -0.42, 0.16, 0.036, Color(0.45, 0.75, 0.25), 1.2)
	_eye(head, hc, hr, 0.42, 0.16, 0.036, Color(0.45, 0.75, 0.25), 1.2)
	_brow(head, hc, hr, -0.42, 0.45, 0.025, dark, 0.2)
	_brow(head, hc, hr, 0.42, 0.45, 0.025, dark, -0.2)
	# Bernstein auf der Stirn
	head.ellipsoid(_surf(hc, hr, 0.0, 0.42, 0.005), Vector3(0.028, 0.034, 0.016), amber, _onto(_normal(hr, 0.0, 0.42)), 10, 6)
	var extras: Array = []
	for side: float in [-1.0, 1.0]:
		var ear := SKMesh.new()
		ear.fcone(Vector3.ZERO, Vector3(side * 0.25, 1, 0.1).normalized(), 0.055, 0.0, 0.16, 8, fur)
		ear.fcone(Vector3(0, 0.0, -0.012), Vector3(side * 0.25, 1, 0.1).normalized(), 0.035, 0.0, 0.12, 6, cream)
		ear.fcone(Vector3(side * 0.025, 0.1, 0.01), Vector3(side * 0.25, 1, 0.1).normalized(), 0.022, 0.0, 0.07, 6, dark)
		extras.append({"mesh": ear, "pivot": Vector3(side * 0.09, 0.62 + 0.11, 0.0), "kind": "ear_up", "side": side, "parent": "head"})
	# großer Bernstein-Schweif (durchscheinend) mit Blatt-Einschluss
	var tail := SKMesh.new()
	var path := PackedVector3Array([Vector3.ZERO, Vector3(0, 0.05, 0.12), Vector3(0, 0.14, 0.26), Vector3(0, 0.28, 0.33), Vector3(0, 0.42, 0.3)])
	tail.tube(path, PackedFloat32Array([0.05, 0.1, 0.12, 0.1, 0.02]), PackedColorArray([Color(1.0, 0.62, 0.14, 0.55)]), 14, true, true)
	extras.append({"mesh": tail, "pivot": Vector3(0, 0.05, 0.16), "kind": "tail_big", "trans": true})
	var leaf := SKMesh.new()
	leaf.ellipsoid(Vector3(0, 0.2, 0.28), Vector3(0.035, 0.05, 0.008), Color(0.25, 0.42, 0.18), Basis(Vector3.FORWARD, 0.5), 8, 5)
	tail.append(leaf)
	var arm := _arm(0.18, 0.2, 0.042, fur, fur, dark)
	return {"body": body, "head": head, "head_pivot": Vector3(0, 0.62, 0.0), "shoulder": Vector3(0.15, 0.4, 0.0),
		"upper": 0.18, "fore": 0.22, "upper_mesh": arm[0], "fore_mesh": arm[1], "scale": 1.0, "extras": extras}
