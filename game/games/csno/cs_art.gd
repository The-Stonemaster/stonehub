class_name CSArt
extends RefCounted
## Low-Poly-Modelle für CS:NO, komplett im Code erzeugt: Waffen, Granaten, Bombe, Körperteile
## der Figuren (T: sandfarbene Jacke, Sturmhaube · CT: dunkelblaue Uniform, Helm mit Brille).
## Waffen: Ursprung am Griff, Lauf nach −z, oben = +y.

const METAL := Color8(38, 38, 40)
const METAL_LIGHT := Color8(150, 150, 156)
const WOOD := Color8(122, 74, 38)
const WOOD_DARK := Color8(88, 52, 28)
const OLIVE := Color8(84, 96, 62)

const T_COLORS := {"jacket": Color8(176, 140, 88), "pants": Color8(92, 80, 62), "boots": Color8(52, 44, 36),
	"head": Color8(44, 40, 36), "band": Color8(158, 52, 40), "gloves": Color8(46, 40, 34), "rig": Color8(96, 90, 62),
	"skin": Color8(196, 150, 112)}
const CT_COLORS := {"jacket": Color8(50, 66, 92), "pants": Color8(44, 54, 72), "boots": Color8(28, 28, 30),
	"head": Color8(58, 66, 54), "band": Color8(34, 34, 38), "gloves": Color8(30, 30, 32), "rig": Color8(62, 70, 60),
	"skin": Color8(214, 172, 140)}

static var _cache := {}


static func colors(team: int) -> Dictionary:
	return T_COLORS if team == CSTeam.T else CT_COLORS


## Quader zwischen zwei Punkten (für Arme und Beine).
static func beam(m: CSMesh, a: Vector3, b: Vector3, thick: Vector2, col: Color) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.001:
		return
	var z := d / len
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	m.box((a + b) / 2.0, Vector3(thick.x, thick.y, len), col, Basis(x, y, z))


# --- Waffen -----------------------------------------------------------------------------------

static func weapon_mesh(id: String) -> ArrayMesh:
	var key := "w_" + id
	if _cache.has(key):
		return _cache[key]
	var m := CSMesh.new()
	match id:
		"wolf": _rifle_wolf(m)
		"luchs": _rifle_luchs(m)
		"adler": _sniper(m)
		"wiesel": _smg(m)
		"keiler": _shotgun(m)
		"marder": _pistol(m, METAL, METAL, 0.17, 0.038)
		"falke": _pistol(m, Color8(120, 122, 126), METAL, 0.2, 0.036)
		"kobra": _pistol(m, Color8(176, 176, 182), Color8(40, 36, 32), 0.25, 0.05)
		"messer": _knife(m)
		"he", "blend", "rauch": _nade(m, id)
		"bombe": _bomb(m)
		"kit": _kit(m)
		_: m.box(Vector3(0, 0.03, -0.1), Vector3(0.04, 0.06, 0.25), METAL)
	var mesh := m.commit(null, CSMesh.mat_paint())
	_cache[key] = mesh
	return mesh


static func _rifle_wolf(m: CSMesh) -> void:
	var orange := Color8(150, 78, 30)
	m.box(Vector3(0, 0.05, -0.13), Vector3(0.055, 0.085, 0.36), METAL)           # Gehäuse
	m.box(Vector3(0, 0.1, -0.12), Vector3(0.05, 0.02, 0.3), Color8(52, 52, 54))  # Deckel
	m.box(Vector3(0, 0.045, -0.4), Vector3(0.06, 0.07, 0.2), WOOD)               # Handschutz
	m.box(Vector3(0, 0.085, -0.4), Vector3(0.04, 0.03, 0.18), WOOD_DARK)
	m.box(Vector3(0, 0.07, -0.62), Vector3(0.022, 0.022, 0.3), METAL)            # Lauf
	m.box(Vector3(0, 0.05, -0.6), Vector3(0.018, 0.018, 0.22), METAL)            # Gasrohr
	m.box(Vector3(0, 0.1, -0.72), Vector3(0.012, 0.04, 0.02), METAL)             # Korn
	m.box(Vector3(0, 0.0, 0.18), Vector3(0.045, 0.08, 0.3), WOOD, Basis(Vector3.RIGHT, -0.12))   # Schaft
	m.box(Vector3(0, -0.01, 0.34), Vector3(0.05, 0.12, 0.03), WOOD_DARK)
	m.box(Vector3(0, -0.05, 0.0), Vector3(0.035, 0.1, 0.05), WOOD_DARK, Basis(Vector3.RIGHT, 0.3))  # Griff
	m.box(Vector3(0, -0.04, -0.2), Vector3(0.04, 0.1, 0.07), orange, Basis(Vector3.RIGHT, -0.18))   # Magazin
	m.box(Vector3(0, -0.12, -0.23), Vector3(0.038, 0.09, 0.065), orange, Basis(Vector3.RIGHT, -0.42))


static func _rifle_luchs(m: CSMesh) -> void:
	var dark := Color8(30, 30, 32)
	m.box(Vector3(0, 0.055, -0.1), Vector3(0.06, 0.09, 0.32), METAL)
	m.box(Vector3(0, 0.12, -0.1), Vector3(0.025, 0.035, 0.2), dark)              # Tragegriff/Visier
	m.box(Vector3(0, 0.055, -0.36), Vector3(0.068, 0.068, 0.22), dark)           # Handschutz
	m.box(Vector3(0, 0.06, -0.56), Vector3(0.02, 0.02, 0.22), METAL)
	m.box(Vector3(0, 0.1, -0.44), Vector3(0.012, 0.05, 0.02), dark)              # Korn
	m.box(Vector3(0, 0.04, 0.17), Vector3(0.045, 0.07, 0.24), dark)              # Schaft
	m.box(Vector3(0, 0.03, 0.3), Vector3(0.05, 0.11, 0.03), dark)
	m.box(Vector3(0, -0.05, 0.0), Vector3(0.034, 0.1, 0.05), dark, Basis(Vector3.RIGHT, 0.3))
	m.box(Vector3(0, -0.06, -0.16), Vector3(0.034, 0.15, 0.065), METAL, Basis(Vector3.RIGHT, -0.06))


static func _sniper(m: CSMesh) -> void:
	var green := Color8(78, 98, 62)
	m.box(Vector3(0, 0.05, -0.12), Vector3(0.07, 0.1, 0.5), green)
	m.box(Vector3(0, 0.065, -0.62), Vector3(0.03, 0.03, 0.56), METAL)
	m.cylinder(Vector3(0, 0.15, -0.12), Vector3(0, 0, 1), 0.034, 0.34, 8, METAL)
	m.cylinder(Vector3(0, 0.15, -0.3), Vector3(0, 0, 1), 0.042, 0.06, 8, METAL)
	m.box(Vector3(0, 0.15, 0.06), Vector3(0.06, 0.06, 0.02), Color8(60, 120, 150))
	m.box(Vector3(0, 0.11, -0.12), Vector3(0.02, 0.03, 0.08), METAL)
	m.box(Vector3(0, 0.03, 0.26), Vector3(0.06, 0.12, 0.3), green)
	m.box(Vector3(0, -0.04, 0.12), Vector3(0.05, 0.04, 0.12), green)
	m.box(Vector3(0, -0.05, -0.02), Vector3(0.035, 0.09, 0.05), green, Basis(Vector3.RIGHT, 0.3))
	m.box(Vector3(0, -0.03, -0.18), Vector3(0.04, 0.06, 0.08), METAL)


static func _smg(m: CSMesh) -> void:
	m.box(Vector3(0, 0.05, -0.08), Vector3(0.05, 0.085, 0.26), METAL)
	m.box(Vector3(0, 0.06, -0.26), Vector3(0.02, 0.02, 0.1), METAL)
	m.box(Vector3(0, 0.1, -0.08), Vector3(0.02, 0.02, 0.16), Color8(30, 30, 32))
	m.box(Vector3(0, -0.06, 0.0), Vector3(0.035, 0.15, 0.05), Color8(30, 30, 32), Basis(Vector3.RIGHT, 0.15))
	m.box(Vector3(0, -0.02, -0.18), Vector3(0.03, 0.06, 0.04), Color8(30, 30, 32))
	m.box(Vector3(0, 0.05, 0.14), Vector3(0.02, 0.02, 0.16), METAL)
	m.box(Vector3(0, 0.02, 0.22), Vector3(0.03, 0.08, 0.02), METAL)


static func _shotgun(m: CSMesh) -> void:
	m.box(Vector3(0, 0.05, -0.1), Vector3(0.06, 0.08, 0.3), Color8(44, 44, 46))
	m.box(Vector3(0, 0.075, -0.52), Vector3(0.034, 0.034, 0.58), METAL)
	m.box(Vector3(0, 0.035, -0.5), Vector3(0.028, 0.028, 0.5), METAL)
	m.box(Vector3(0, 0.035, -0.44), Vector3(0.06, 0.05, 0.18), WOOD)
	m.box(Vector3(0, 0.02, 0.2), Vector3(0.05, 0.09, 0.3), WOOD, Basis(Vector3.RIGHT, -0.1))
	m.box(Vector3(0, -0.05, 0.0), Vector3(0.035, 0.1, 0.05), WOOD_DARK, Basis(Vector3.RIGHT, 0.3))


static func _pistol(m: CSMesh, slide: Color, frame: Color, length: float, h: float) -> void:
	m.box(Vector3(0, 0.055, -length * 0.42), Vector3(0.034, h, length), slide)
	m.box(Vector3(0, 0.02, -length * 0.3), Vector3(0.03, 0.03, length * 0.7), frame)
	m.box(Vector3(0, -0.035, 0.0), Vector3(0.03, 0.11, 0.05), frame, Basis(Vector3.RIGHT, 0.28))
	m.box(Vector3(0, 0.055 + h * 0.5 + 0.006, -length * 0.85), Vector3(0.008, 0.012, 0.01), frame)


static func _knife(m: CSMesh) -> void:
	m.box(Vector3(0, 0.0, 0.03), Vector3(0.028, 0.034, 0.11), Color8(30, 30, 30))
	m.box(Vector3(0, 0.0, -0.03), Vector3(0.05, 0.012, 0.012), METAL)
	var steel := Color8(190, 194, 200)
	var a := Vector3(0, 0.016, -0.035)
	var b := Vector3(0, -0.014, -0.035)
	var tip := Vector3(0, 0.006, -0.21)
	m.tri_out(a + Vector3(0.003, 0, 0), b + Vector3(0.003, 0, 0), tip, steel, Vector3(1, 0, 0))
	m.tri_out(a - Vector3(0.003, 0, 0), b - Vector3(0.003, 0, 0), tip, steel.darkened(0.2), Vector3(-1, 0, 0))
	m.tri_out(a + Vector3(0.003, 0, 0), a - Vector3(0.003, 0, 0), tip, steel.lightened(0.1), Vector3(0, 1, 0))


static func _nade(m: CSMesh, id: String) -> void:
	match id:
		"he":
			m.ball(Vector3(0, 0.04, -0.02), 0.042, OLIVE, 1)
			m.box(Vector3(0, 0.09, -0.02), Vector3(0.02, 0.02, 0.02), METAL)
			m.box(Vector3(0.012, 0.06, 0.0), Vector3(0.01, 0.05, 0.016), METAL_LIGHT)
		"blend":
			m.cylinder(Vector3(0, 0.05, -0.02), Vector3.UP, 0.028, 0.1, 8, Color8(150, 154, 160))
			m.cylinder(Vector3(0, 0.07, -0.02), Vector3.UP, 0.029, 0.018, 8, Color8(230, 230, 230))
			m.box(Vector3(0, 0.11, -0.02), Vector3(0.016, 0.02, 0.016), METAL)
		"rauch":
			m.cylinder(Vector3(0, 0.05, -0.02), Vector3.UP, 0.033, 0.11, 8, Color8(96, 104, 98))
			m.cylinder(Vector3(0, 0.08, -0.02), Vector3.UP, 0.034, 0.02, 8, Color8(140, 170, 120))
			m.box(Vector3(0, 0.115, -0.02), Vector3(0.016, 0.02, 0.016), METAL)


static func _bomb(m: CSMesh) -> void:
	for i in 3:
		m.box(Vector3(-0.07 + i * 0.07, 0.03, 0.02), Vector3(0.065, 0.06, 0.14), Color8(150, 74, 52))
	m.box(Vector3(0, 0.07, -0.02), Vector3(0.12, 0.03, 0.08), Color8(70, 72, 74))
	m.box(Vector3(0, 0.088, -0.035), Vector3(0.08, 0.006, 0.03), Color8(70, 190, 90))
	m.box(Vector3(0, 0.07, 0.07), Vector3(0.2, 0.01, 0.01), Color8(200, 40, 30))


static func _kit(m: CSMesh) -> void:
	m.box(Vector3(0, 0.03, 0), Vector3(0.12, 0.05, 0.08), Color8(40, 40, 42))
	m.box(Vector3(0, 0.06, 0), Vector3(0.08, 0.01, 0.05), Color8(220, 190, 60))


## Länge vom Griff bis zur Mündung (für Mündungsfeuer).
static func muzzle_z(id: String) -> float:
	match id:
		"wolf": return -0.78
		"luchs": return -0.68
		"adler": return -0.9
		"wiesel": return -0.32
		"keiler": return -0.82
		"marder": return -0.16
		"falke": return -0.19
		"kobra": return -0.24
	return -0.2


static func muzzle_y(id: String) -> float:
	match id:
		"wolf": return 0.07
		"luchs", "adler", "wiesel": return 0.06
		"keiler": return 0.075
	return 0.055


## Art des Haltens: "rifle", "pistol", "knife", "nade".
static func hold_kind(id: String) -> String:
	match id:
		"wolf", "luchs", "adler", "wiesel", "keiler": return "rifle"
		"marder", "falke", "kobra": return "pistol"
		"messer": return "knife"
	return "nade"


# --- Körperteile ------------------------------------------------------------------------------

static func part_mesh(team: int, part: String) -> ArrayMesh:
	var key := "p_%d_%s" % [team, part]
	if _cache.has(key):
		return _cache[key]
	var c := colors(team)
	var m := CSMesh.new()
	match part:
		"thigh":
			m.box(Vector3(0, -0.22, 0), Vector3(0.155, 0.46, 0.17), c["pants"])
		"shin":
			m.box(Vector3(0, -0.19, 0), Vector3(0.13, 0.4, 0.15), c["pants"])
			m.box(Vector3(0, -0.4, -0.05), Vector3(0.14, 0.1, 0.25), c["boots"])
			m.box(Vector3(0, -0.31, 0), Vector3(0.14, 0.08, 0.16), c["boots"])
		"torso":
			m.box(Vector3(0, 0.27, 0), Vector3(0.42, 0.54, 0.23), c["jacket"])
			m.box(Vector3(0, 0.34, 0), Vector3(0.44, 0.32, 0.27), c["rig"])
			m.box(Vector3(0, 0.03, 0), Vector3(0.43, 0.07, 0.25), Color8(40, 34, 28))   # Gürtel
			if team == CSTeam.T:
				m.box(Vector3(-0.1, 0.36, -0.14), Vector3(0.08, 0.1, 0.03), c["rig"].darkened(0.25))
				m.box(Vector3(0.1, 0.36, -0.14), Vector3(0.08, 0.1, 0.03), c["rig"].darkened(0.25))
			else:
				m.box(Vector3(0, 0.38, -0.145), Vector3(0.3, 0.16, 0.025), c["rig"].darkened(0.2))
				m.box(Vector3(0, 0.45, 0.14), Vector3(0.2, 0.08, 0.02), Color8(200, 200, 190))   # Aufnäher
		"head":
			if team == CSTeam.T:
				m.box(Vector3(0, 0.13, 0), Vector3(0.22, 0.26, 0.24), c["head"])
				m.box(Vector3(0, 0.16, -0.122), Vector3(0.16, 0.05, 0.01), c["skin"])        # Augenschlitz
				m.box(Vector3(-0.04, 0.165, -0.128), Vector3(0.03, 0.02, 0.008), Color8(20, 20, 20))
				m.box(Vector3(0.04, 0.165, -0.128), Vector3(0.03, 0.02, 0.008), Color8(20, 20, 20))
				m.box(Vector3(0, 0.22, 0), Vector3(0.235, 0.05, 0.25), c["band"])          # Stirnband
				m.box(Vector3(0, 0.0, 0), Vector3(0.14, 0.06, 0.14), c["head"])             # Hals
			else:
				m.box(Vector3(0, 0.12, 0), Vector3(0.2, 0.24, 0.22), c["skin"])
				m.box(Vector3(0, 0.035, -0.02), Vector3(0.205, 0.07, 0.2), Color8(30, 30, 30))  # Halstuch
				m.box(Vector3(0, 0.25, 0.01), Vector3(0.25, 0.12, 0.27), c["head"])             # Helm
				m.box(Vector3(0, 0.205, 0.01), Vector3(0.27, 0.03, 0.29), c["head"].darkened(0.15))
				m.box(Vector3(0, 0.16, -0.115), Vector3(0.18, 0.05, 0.02), Color8(26, 26, 28))  # Brille
				m.box(Vector3(-0.045, 0.16, -0.127), Vector3(0.06, 0.035, 0.01), Color8(90, 150, 170))
				m.box(Vector3(0.045, 0.16, -0.127), Vector3(0.06, 0.035, 0.01), Color8(90, 150, 170))
				m.box(Vector3(0, 0.0, 0), Vector3(0.13, 0.05, 0.13), c["skin"])
	var mesh := m.commit(null, CSMesh.mat_paint())
	_cache[key] = mesh
	return mesh


## Arme samt Haltung für eine Waffenart (im Zielrahmen: Ursprung zwischen den Schultern, Blick −z).
## Gibt [Mesh, Lage der Waffe] zurück.
static func arms_mesh(team: int, kind: String) -> Array:
	var key := "arms_%d_%s" % [team, kind]
	if _cache.has(key):
		return _cache[key]
	var c := colors(team)
	var m := CSMesh.new()
	var th := Vector2(0.1, 0.1)
	var tf := Vector2(0.085, 0.085)
	var sl := Vector3(-0.2, 0.0, 0.0)
	var sr := Vector3(0.2, 0.0, 0.0)
	var weapon := Transform3D.IDENTITY
	match kind:
		"rifle":
			var hr := Vector3(0.09, -0.17, -0.3)
			var hl := Vector3(0.08, -0.12, -0.66)
			var er := Vector3(0.25, -0.3, -0.1)
			var el := Vector3(-0.1, -0.3, -0.4)
			beam(m, sr, er, th, c["jacket"])
			beam(m, er, hr, tf, c["jacket"])
			beam(m, sl, el, th, c["jacket"])
			beam(m, el, hl, tf, c["jacket"])
			m.box(hr, Vector3(0.08, 0.09, 0.1), c["gloves"])
			m.box(hl, Vector3(0.08, 0.08, 0.1), c["gloves"])
			weapon = Transform3D(Basis.IDENTITY, Vector3(0.09, -0.15, -0.3))
		"pistol":
			var hr := Vector3(0.05, -0.12, -0.5)
			var hl := Vector3(0.0, -0.15, -0.47)
			var er := Vector3(0.2, -0.2, -0.24)
			var el := Vector3(-0.15, -0.23, -0.24)
			beam(m, sr, er, th, c["jacket"])
			beam(m, er, hr, tf, c["jacket"])
			beam(m, sl, el, th, c["jacket"])
			beam(m, el, hl, tf, c["jacket"])
			m.box(hr, Vector3(0.08, 0.09, 0.09), c["gloves"])
			m.box(hl, Vector3(0.08, 0.08, 0.09), c["gloves"])
			weapon = Transform3D(Basis.IDENTITY, Vector3(0.04, -0.1, -0.5))
		_:
			var hr := Vector3(0.18, -0.26, -0.34)
			var er := Vector3(0.26, -0.3, -0.08)
			var hl := Vector3(-0.24, -0.5, -0.05)
			var el := Vector3(-0.25, -0.27, 0.0)
			beam(m, sr, er, th, c["jacket"])
			beam(m, er, hr, tf, c["jacket"])
			beam(m, sl, el, th, c["jacket"])
			beam(m, el, hl, tf, c["jacket"])
			m.box(hr, Vector3(0.08, 0.09, 0.09), c["gloves"])
			m.box(hl, Vector3(0.08, 0.09, 0.09), c["gloves"])
			weapon = Transform3D(Basis.IDENTITY, Vector3(0.18, -0.24, -0.36))
	var out := [m.commit(null, CSMesh.mat_paint()), weapon]
	_cache[key] = out
	return out


## Unterarme mit Handschuhen für die Ansicht der eigenen Waffe (Ursprung am Griff der Waffe).
static func view_arms_mesh(team: int, kind: String) -> ArrayMesh:
	var key := "varms_%d_%s" % [team, kind]
	if _cache.has(key):
		return _cache[key]
	var c := colors(team)
	var m := CSMesh.new()
	var sleeve: Color = c["jacket"]
	var glove: Color = c["gloves"]
	match kind:
		"rifle":
			beam(m, Vector3(0.0, -0.05, 0.02), Vector3(0.1, -0.22, 0.42), Vector2(0.075, 0.075), sleeve)
			m.box(Vector3(0.0, -0.035, 0.0), Vector3(0.07, 0.08, 0.09), glove)
			beam(m, Vector3(-0.02, 0.0, -0.38), Vector3(-0.2, -0.22, -0.02), Vector2(0.075, 0.075), sleeve)
			m.box(Vector3(-0.01, 0.01, -0.39), Vector3(0.08, 0.06, 0.1), glove)
		"pistol":
			beam(m, Vector3(0.0, -0.05, 0.02), Vector3(0.12, -0.22, 0.42), Vector2(0.07, 0.07), sleeve)
			m.box(Vector3(0.0, -0.03, 0.0), Vector3(0.07, 0.08, 0.08), glove)
			beam(m, Vector3(-0.04, -0.05, 0.01), Vector3(-0.2, -0.22, 0.38), Vector2(0.07, 0.07), sleeve)
			m.box(Vector3(-0.035, -0.04, 0.0), Vector3(0.06, 0.07, 0.08), glove)
		_:
			beam(m, Vector3(0.0, -0.02, 0.02), Vector3(0.1, -0.2, 0.42), Vector2(0.07, 0.07), sleeve)
			m.box(Vector3(0.0, -0.01, 0.01), Vector3(0.07, 0.08, 0.08), glove)
	var mesh := m.commit(null, CSMesh.mat_paint())
	_cache[key] = mesh
	return mesh


# --- Effekte ----------------------------------------------------------------------------------

## Mündungsfeuer: Stern aus Dreiecken (additiv).
static func muzzle_mesh() -> ArrayMesh:
	if _cache.has("muzzle"):
		return _cache["muzzle"]
	var m := CSMesh.new()
	var c := Color(1.0, 0.82, 0.4, 0.95)
	for k in 5:
		var a := TAU * k / 5.0
		var d := Vector3(cos(a), sin(a), 0) * 0.07
		var side := Vector3(-sin(a), cos(a), 0) * 0.025
		m.tri(Vector3(0, 0, 0), d + side, d - side, c)
		m.tri(Vector3(0, 0, 0), d - side, d + side, c)
	m.tri(Vector3(-0.03, 0, 0), Vector3(0.03, 0, 0), Vector3(0, 0, -0.16), c)
	m.tri(Vector3(0, -0.03, 0), Vector3(0, 0.03, 0), Vector3(0, 0, -0.16), c)
	m.tri(Vector3(0.03, 0, 0), Vector3(-0.03, 0, 0), Vector3(0, 0, -0.16), c)
	m.tri(Vector3(0, 0.03, 0), Vector3(0, -0.03, 0), Vector3(0, 0, -0.16), c)
	var mesh := m.commit(null, CSMesh.mat_additive())
	_cache["muzzle"] = mesh
	return mesh


## Kleiner Diamant über den Köpfen der Teamkameraden.
static func marker_mesh(team: int) -> ArrayMesh:
	var key := "marker_%d" % team
	if _cache.has(key):
		return _cache[key]
	var m := CSMesh.new()
	var c := CSTeam.color(team)
	m.cone(Vector3(0, 0, 0), Vector3.DOWN, 0.07, 0.0, 0.11, 4, c, c)
	m.cone(Vector3(0, 0, 0), Vector3.UP, 0.07, 0.0, 0.05, 4, c.lightened(0.3), c)
	var mesh := m.commit(null, CSMesh.mat_glow())
	_cache[key] = mesh
	return mesh
