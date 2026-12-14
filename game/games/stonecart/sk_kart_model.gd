class_name SKKartModel
extends RefCounted
## Die drei Karts als glatte, detaillierte Modelle (Farben je Fahrer). Kart-Koordinaten: Ursprung am Boden
## zwischen den Rädern, vorne = −z, oben = +y, rechts = +x.
## Räder sind eigene Meshes (drehen sich, vorne lenken sie).

const DARK := Color(0.12, 0.12, 0.14)
const FRAME := Color(0.22, 0.22, 0.25)
const CHROME := Color(0.82, 0.84, 0.88)
const TIRE := Color(0.10, 0.10, 0.11)
const SEAT := Color(0.16, 0.16, 0.19)

static var _cache := {}


## Abmessungen je Kart: Radstand, Spur, Radradien, Sitz, Lenkrad.
static func layout(kart_id: String) -> Dictionary:
	match kart_id:
		"flitzer":
			return {"front_z": -0.62, "rear_z": 0.55, "track_f": 0.52, "track_r": 0.56, "r_f": 0.19, "r_r": 0.23,
				"w_f": 0.16, "w_r": 0.22, "seat": Vector3(0, 0.27, 0.16), "wheel": Vector3(0, 0.6, -0.27), "wheel_tilt": 32.0,
				"exhaust": [Vector3(0.22, 0.42, 0.78)], "length": 1.7}
		"brecher":
			return {"front_z": -0.72, "rear_z": 0.66, "track_f": 0.66, "track_r": 0.70, "r_f": 0.29, "r_r": 0.35,
				"w_f": 0.24, "w_r": 0.32, "seat": Vector3(0, 0.42, 0.18), "wheel": Vector3(0, 0.76, -0.26), "wheel_tilt": 30.0,
				"exhaust": [Vector3(-0.28, 0.82, 0.86), Vector3(0.28, 0.82, 0.86)], "length": 2.0}
	return {"front_z": -0.66, "rear_z": 0.6, "track_f": 0.56, "track_r": 0.6, "r_f": 0.22, "r_r": 0.27,
		"w_f": 0.18, "w_r": 0.25, "seat": Vector3(0, 0.33, 0.17), "wheel": Vector3(0, 0.66, -0.26), "wheel_tilt": 30.0,
		"exhaust": [Vector3(-0.16, 0.5, 0.9), Vector3(0.16, 0.5, 0.9)], "length": 1.85}


static func body_mesh(kart_id: String, c1: Color, c2: Color) -> ArrayMesh:
	var key := "%s_%s_%s" % [kart_id, c1.to_html(), c2.to_html()]
	if _cache.has(key):
		return _cache[key]
	var m := SKMesh.new()
	match kart_id:
		"flitzer":
			_flitzer(m, c1, c2)
		"brecher":
			_brecher(m, c1, c2)
		_:
			_renner(m, c1, c2)
	var mesh := m.commit(null, SKArt.glossy())
	_cache[key] = mesh
	return mesh


static func wheel_mesh(radius: float, width: float, hub: Color, heavy := false) -> ArrayMesh:
	var key := "rad_%.2f_%.2f_%s_%s" % [radius, width, hub.to_html(), heavy]
	if _cache.has(key):
		return _cache[key]
	var m := SKMesh.new()
	# Reifen: Drehkörper um die x-Achse
	var basis := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))
	var rin := radius * 0.62
	var hw := width / 2.0
	var prof := PackedVector2Array([
		Vector2(rin, -hw), Vector2(radius - 0.04, -hw), Vector2(radius - 0.01, -hw * 0.75), Vector2(radius, -hw * 0.3),
		Vector2(radius, hw * 0.3), Vector2(radius - 0.01, hw * 0.75), Vector2(radius - 0.04, hw), Vector2(rin, hw)])
	var cols := PackedColorArray([TIRE])
	m.lathe(Vector3.ZERO, prof, cols, basis, 20, false, false)
	# Profilblöcke
	var blocks := 16 if not heavy else 14
	for i in blocks:
		var a := TAU * i / blocks
		var dir := Vector3(0, cos(a), sin(a))
		var tang := Vector3(0, -sin(a), cos(a))
		m.fbox(dir * (radius + 0.008), Vector3(width * 0.8, 0.025 if not heavy else 0.04, radius * 0.18), Color(0.13, 0.13, 0.14),
			Basis(Vector3.RIGHT, dir, tang))
	# Felge außen und innen
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * hw * 0.55, 0, 0)
		var dp := PackedVector2Array([Vector2(rin + 0.005, 0.0), Vector2(rin * 0.9, side * 0.015), Vector2(rin * 0.45, side * 0.03), Vector2(0.0, side * 0.05)])
		if side < 0.0:
			dp = PackedVector2Array([Vector2(0.0, side * 0.05), Vector2(rin * 0.45, side * 0.03), Vector2(rin * 0.9, side * 0.015), Vector2(rin + 0.005, 0.0)])
		m.lathe(c, dp, PackedColorArray([CHROME]), Basis(Vector3(0, 1, 0), Vector3(side, 0, 0), Vector3(0, 0, -side)), 18, false, false)
		# Speichen
		for k in 5:
			var a := TAU * k / 5.0
			var dir := Vector3(0, cos(a), sin(a))
			m.fbox(c + Vector3(side * 0.035, 0, 0) + dir * rin * 0.5, Vector3(0.02, rin * 0.85, rin * 0.16), SKMesh.shade(CHROME, 0.85),
				Basis(Vector3.RIGHT, dir, Vector3(0, -sin(a), cos(a))))
		m.ellipsoid(c + Vector3(side * 0.05, 0, 0), Vector3(0.03, rin * 0.25, rin * 0.25), hub, Basis.IDENTITY, 10, 6)
	var mesh := m.commit(null, SKArt.glossy())
	_cache[key] = mesh
	return mesh


## Lenkrad (dreht sich): Kranz, Speichen, Nabe. Lokal: Mitte im Ursprung, Kranz in der x/y-Ebene.
static func steering_mesh(c2: Color) -> ArrayMesh:
	var key := "lenkrad_" + c2.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := SKMesh.new()
	var ring := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 25:
		var a := TAU * i / 24.0
		ring.append(Vector3(cos(a) * 0.17, sin(a) * 0.15, 0))
		radii.append(0.022)
	m.tube(ring, radii, PackedColorArray([DARK]), 8, false, false)
	for a: float in [0.0, PI, -PI / 2.0]:
		var d := Vector3(cos(a) * 0.16, sin(a) * 0.14, 0)
		m.capsule(Vector3.ZERO, d, 0.014, 0.014, SKMesh.shade(CHROME, 0.8), 6, 2)
	m.ellipsoid(Vector3(0, 0, -0.01), Vector3(0.05, 0.05, 0.025), c2, Basis.IDENTITY, 12, 6)
	var mesh := m.commit(null, SKArt.glossy())
	_cache[key] = mesh
	return mesh


# --- Granitrenner (mittel) ---------------------------------------------------------------------

static func _renner(m: SKMesh, c1: Color, c2: Color) -> void:
	var L := layout("renner")
	# Bodenwanne
	m.rounded_box(Vector3(0, 0.17, -0.02), Vector3(0.78, 0.09, 1.62), 0.04, FRAME, Basis.IDENTITY, 2)
	# Wanne / Karosserie vorne
	m.rounded_box(Vector3(0, 0.3, -0.42), Vector3(0.74, 0.24, 0.82), 0.1, c1, Basis(Vector3.RIGHT, 0.06), 3)
	m.ellipsoid(Vector3(0, 0.28, -0.86), Vector3(0.36, 0.15, 0.26), c1, Basis.IDENTITY, 20, 10)
	# Streifen auf der Nase
	m.rounded_box(Vector3(0, 0.43, -0.6), Vector3(0.16, 0.03, 0.62), 0.012, c2, Basis(Vector3.RIGHT, 0.1), 2)
	# Startnummer-Schild
	m.rounded_box(Vector3(0, 0.37, -1.04), Vector3(0.36, 0.16, 0.04), 0.02, Color(0.96, 0.96, 0.94), Basis(Vector3.RIGHT, -0.5), 2)
	m.ellipsoid(Vector3(0, 0.37, -1.07), Vector3(0.07, 0.06, 0.01), c2, Basis(Vector3.RIGHT, -0.5), 10, 6)
	# Seitenkästen
	for side: float in [-1.0, 1.0]:
		m.rounded_box(Vector3(side * 0.42, 0.27, 0.12), Vector3(0.26, 0.2, 0.86), 0.08, c1, Basis.IDENTITY, 3)
		m.rounded_box(Vector3(side * 0.45, 0.32, 0.12), Vector3(0.24, 0.05, 0.7), 0.02, c2, Basis.IDENTITY, 2)
		# Lufteinlass
		m.rounded_box(Vector3(side * 0.42, 0.27, -0.3), Vector3(0.2, 0.12, 0.04), 0.02, DARK, Basis.IDENTITY, 2)
	# Stoßstange vorne (Rohr)
	var bump := PackedVector3Array([Vector3(-0.52, 0.18, -0.9), Vector3(-0.48, 0.17, -1.12), Vector3(0, 0.16, -1.2),
		Vector3(0.48, 0.17, -1.12), Vector3(0.52, 0.18, -0.9)])
	m.tube(bump, PackedFloat32Array([0.035]), PackedColorArray([CHROME]), 8, true, true)
	# Sitz
	_seat(m, L["seat"], 0.42, 0.5)
	# Lenksäule
	var wc: Vector3 = L["wheel"]
	m.capsule(Vector3(0, 0.3, -0.62), wc + Vector3(0, -0.02, 0.05), 0.025, 0.025, FRAME, 8, 2)
	# Motor hinten
	m.rounded_box(Vector3(0, 0.42, 0.74), Vector3(0.5, 0.3, 0.32), 0.07, Color(0.32, 0.32, 0.36), Basis.IDENTITY, 3)
	for i in 4:
		m.rounded_box(Vector3(0, 0.6, 0.66 + i * 0.06), Vector3(0.44, 0.03, 0.02), 0.01, CHROME, Basis.IDENTITY, 1)
	for e: Vector3 in L["exhaust"]:
		m.capsule(e + Vector3(0, -0.05, -0.2), e, 0.045, 0.05, CHROME, 10, 2)
		m.ellipsoid(e + Vector3(0, 0, 0.03), Vector3(0.035, 0.035, 0.01), DARK, Basis.IDENTITY, 10, 4)
	# Heckstoßstange
	var rb := PackedVector3Array([Vector3(-0.62, 0.2, 0.82), Vector3(-0.55, 0.19, 0.98), Vector3(0.55, 0.19, 0.98), Vector3(0.62, 0.2, 0.82)])
	m.tube(rb, PackedFloat32Array([0.03]), PackedColorArray([FRAME]), 8, true, true)
	_axles(m, L)


# --- Kieselflitzer (leicht) --------------------------------------------------------------------

static func _flitzer(m: SKMesh, c1: Color, c2: Color) -> void:
	var L := layout("flitzer")
	# Rohrrahmen
	var frame := PackedVector3Array([Vector3(-0.32, 0.14, 0.7), Vector3(-0.3, 0.14, -0.55), Vector3(-0.15, 0.15, -0.88),
		Vector3(0.15, 0.15, -0.88), Vector3(0.3, 0.14, -0.55), Vector3(0.32, 0.14, 0.7), Vector3(-0.32, 0.14, 0.7)])
	m.tube(frame, PackedFloat32Array([0.025]), PackedColorArray([c2]), 8, false, false)
	for z: float in [-0.4, 0.1, 0.5]:
		m.capsule(Vector3(-0.31, 0.14, z), Vector3(0.31, 0.14, z), 0.02, 0.02, c2, 8, 2)
	# Bodenplatte
	m.rounded_box(Vector3(0, 0.12, -0.1), Vector3(0.56, 0.02, 1.4), 0.01, FRAME, Basis.IDENTITY, 1)
	# Nasenverkleidung
	m.rounded_box(Vector3(0, 0.22, -0.82), Vector3(0.62, 0.16, 0.3), 0.07, c1, Basis(Vector3.RIGHT, -0.18), 3)
	m.rounded_box(Vector3(0, 0.26, -0.55), Vector3(0.34, 0.12, 0.42), 0.05, c1, Basis(Vector3.RIGHT, 0.12), 3)
	m.rounded_box(Vector3(0, 0.33, -0.58), Vector3(0.1, 0.02, 0.36), 0.008, Color(0.96, 0.96, 0.94), Basis(Vector3.RIGHT, 0.12), 1)
	# kleine Seitenkästen
	for side: float in [-1.0, 1.0]:
		m.rounded_box(Vector3(side * 0.37, 0.22, 0.05), Vector3(0.16, 0.12, 0.6), 0.05, c1, Basis.IDENTITY, 3)
	_seat(m, L["seat"], 0.38, 0.42)
	var wc: Vector3 = L["wheel"]
	m.capsule(Vector3(0, 0.2, -0.66), wc + Vector3(0, -0.02, 0.05), 0.02, 0.02, FRAME, 8, 2)
	# kleiner Motor rechts hinten
	m.rounded_box(Vector3(0.22, 0.3, 0.62), Vector3(0.24, 0.22, 0.24), 0.05, Color(0.3, 0.3, 0.34), Basis.IDENTITY, 3)
	m.rounded_box(Vector3(0.22, 0.43, 0.62), Vector3(0.18, 0.05, 0.18), 0.02, c2, Basis.IDENTITY, 2)
	for e: Vector3 in L["exhaust"]:
		m.capsule(e + Vector3(-0.02, -0.08, -0.14), e, 0.03, 0.035, CHROME, 10, 2)
	m.ellipsoid(Vector3(-0.2, 0.32, 0.6), Vector3(0.11, 0.08, 0.13), c1, Basis.IDENTITY, 14, 8)
	_axles(m, L)


# --- Felsbrecher (schwer) ----------------------------------------------------------------------

static func _brecher(m: SKMesh, c1: Color, c2: Color) -> void:
	var L := layout("brecher")
	var stone := Color(0.56, 0.55, 0.53)
	m.rounded_box(Vector3(0, 0.3, 0.0), Vector3(0.92, 0.16, 1.8), 0.06, FRAME, Basis.IDENTITY, 2)
	m.rounded_box(Vector3(0, 0.5, -0.42), Vector3(0.96, 0.34, 0.92), 0.14, c1, Basis(Vector3.RIGHT, 0.05), 3)
	m.rounded_box(Vector3(0, 0.46, -0.95), Vector3(0.9, 0.26, 0.3), 0.1, c1, Basis(Vector3.RIGHT, -0.25), 3)
	# Steinpanzer (facettiert) auf Nase und Seiten
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	m.fblob(Vector3(0, 0.7, -0.55), Vector3(0.36, 0.08, 0.3), stone, rng, 0.15, SKMesh.shade(stone, 0.75), false)
	for side: float in [-1.0, 1.0]:
		m.rounded_box(Vector3(side * 0.56, 0.45, 0.15), Vector3(0.3, 0.3, 1.0), 0.1, c1, Basis.IDENTITY, 3)
		for i in 3:
			m.fblob(Vector3(side * 0.72, 0.48, -0.2 + i * 0.32), Vector3(0.07, 0.13, 0.15), SKMesh.shade(stone, 0.9 + i * 0.06),
				rng, 0.2, SKMesh.shade(stone, 0.7), false)
		m.rounded_box(Vector3(side * 0.56, 0.62, 0.15), Vector3(0.28, 0.04, 0.9), 0.015, c2, Basis.IDENTITY, 2)
	# Rammbügel
	var bar := PackedVector3Array([Vector3(-0.5, 0.25, -1.05), Vector3(-0.5, 0.55, -1.18), Vector3(0.5, 0.55, -1.18), Vector3(0.5, 0.25, -1.05)])
	m.tube(bar, PackedFloat32Array([0.045]), PackedColorArray([Color(0.3, 0.3, 0.33)]), 8, true, true)
	for x: float in [-0.25, 0.0, 0.25]:
		m.capsule(Vector3(x, 0.27, -1.1), Vector3(x, 0.55, -1.18), 0.03, 0.03, Color(0.3, 0.3, 0.33), 8, 2)
	_seat(m, L["seat"], 0.48, 0.58)
	# Überrollbügel
	var seat: Vector3 = L["seat"]
	var roll := PackedVector3Array([seat + Vector3(-0.34, 0.0, 0.32), seat + Vector3(-0.32, 0.62, 0.34), seat + Vector3(0, 0.74, 0.36),
		seat + Vector3(0.32, 0.62, 0.34), seat + Vector3(0.34, 0.0, 0.32)])
	m.tube(roll, PackedFloat32Array([0.04]), PackedColorArray([c2]), 10, true, true)
	var wc: Vector3 = L["wheel"]
	m.capsule(Vector3(0, 0.5, -0.7), wc + Vector3(0, -0.02, 0.05), 0.03, 0.03, FRAME, 8, 2)
	m.rounded_box(Vector3(0, 0.62, 0.78), Vector3(0.66, 0.36, 0.42), 0.09, Color(0.28, 0.28, 0.32), Basis.IDENTITY, 3)
	for e: Vector3 in L["exhaust"]:
		m.capsule(e + Vector3(0, -0.3, -0.06), e, 0.07, 0.08, CHROME, 12, 2)
		m.ellipsoid(e + Vector3(0, 0.04, 0), Vector3(0.06, 0.012, 0.06), DARK, Basis.IDENTITY, 10, 4)
	_axles(m, L)


static func _seat(m: SKMesh, seat: Vector3, width: float, back_h: float) -> void:
	m.rounded_box(seat + Vector3(0, -0.04, 0.02), Vector3(width, 0.08, 0.36), 0.035, SEAT, Basis.IDENTITY, 2)
	m.rounded_box(seat + Vector3(0, back_h * 0.5, 0.2), Vector3(width, back_h, 0.07), 0.035, SEAT, Basis(Vector3.RIGHT, 0.22), 2)
	m.rounded_box(seat + Vector3(0, back_h * 0.78, 0.25), Vector3(width * 0.6, back_h * 0.25, 0.05), 0.02, Color(0.24, 0.24, 0.28),
		Basis(Vector3.RIGHT, 0.22), 2)


static func _axles(m: SKMesh, L: Dictionary) -> void:
	var fz := float(L["front_z"])
	var rz := float(L["rear_z"])
	m.capsule(Vector3(-float(L["track_f"]), float(L["r_f"]), fz), Vector3(float(L["track_f"]), float(L["r_f"]), fz), 0.025, 0.025, FRAME, 6, 2)
	m.capsule(Vector3(-float(L["track_r"]), float(L["r_r"]), rz), Vector3(float(L["track_r"]), float(L["r_r"]), rz), 0.03, 0.03, FRAME, 6, 2)
