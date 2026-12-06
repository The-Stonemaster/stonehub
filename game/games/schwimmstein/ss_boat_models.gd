class_name SSBoatModels
extends RefCounted
## Low-Poly-Modelle der acht Boote, komplett im Code: Rumpf aus den Spanten (SSBoats), dazu Sitze, Motor,
## Schwan, Segel … Bewegliche Teile (Paddel, Riemen, Pinne, Steuerrad, Lenker, Propeller, Großbaum,
## Ruder) hängen an eigenen Drehpunkten, die Figur und Boot in jedem Bild stellen.
## Offene Boote bekommen eine unsichtbare Abdeckung in Deckshöhe, damit im Boot kein Wasser erscheint.

class Parts extends RefCounted:
	var nodes := {}               ## Name → Node3D (Drehpunkt)
	var sail_mi: MeshInstance3D   ## Segel (wird je Bild neu geformt)
	var sail_pts: Array[Vector3] = []


const WHITE := Color(0.95, 0.96, 0.96)
const BLACK := Color(0.12, 0.12, 0.13)
const WOOD := Color(0.78, 0.60, 0.40)
const WOOD_DARK := Color(0.45, 0.30, 0.18)
const ALU := Color(0.78, 0.80, 0.83)


## Punkte für die Kollisionsform (konvexe Hülle des Rumpfs).
static func hull_points(def: Dictionary) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var offs: Array = def.get("pontoons", [0.0])
	var min_y := 0.32 if def["kind"] == "hover" else -INF
	for off: float in offs:
		for s: Array in def["stations"]:
			var z := float(s[0])
			for side in [-1.0, 1.0]:
				pts.append(Vector3(off + side * float(s[2]), maxf(float(s[4]), min_y), z))
				pts.append(Vector3(off + side * float(s[1]), maxf(float(s[5]), min_y + 0.1), z))
			pts.append(Vector3(off, maxf(float(s[3]), min_y), z))
	if def["id"] == "tretboot":
		for x in [-0.9, 0.9]:
			for z in [-1.3, 1.3]:
				pts.append(Vector3(x, 0.3, z))
	return pts


static func build(boat: Node3D, def: Dictionary) -> Parts:
	var parts := Parts.new()
	var hull := SSMesh.new()
	var glass := SSMesh.new()
	var mask := SSMesh.new()
	match str(def["id"]):
		"kajak":
			_kajak(boat, def, hull, mask, parts)
		"ruderboot":
			_ruderboot(boat, def, hull, mask, parts)
		"tretboot":
			_tretboot(boat, def, hull, parts)
		"schlauchboot":
			_schlauchboot(boat, def, hull, mask, parts)
		"sportboot":
			_sportboot(boat, def, hull, glass, mask, parts)
		"jetski":
			_jetski(boat, def, hull, parts)
		"luftkissen":
			_luftkissen(boat, def, hull, glass, parts)
		"segeljolle":
			_segeljolle(boat, def, hull, mask, parts)
	_mesh_node(boat, "Rumpf", hull, SSArt.world())
	if not glass.is_empty():
		_mesh_node(boat, "Scheibe", glass, SSArt.glass())
	if not mask.is_empty():
		var mi := _mesh_node(boat, "Wasserabdeckung", mask, SSArt.water_mask())
		mi.layers = SSWater.LAYER_MASK
	return parts


static func _mesh_node(parent: Node3D, n: String, m: SSMesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = m.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = SSArt.LAYER_BOAT
	parent.add_child(mi)
	return mi


## Beweglicher Teil: Drehpunkt-Knoten mit Modell (in Drehpunkt-Koordinaten).
static func _part(boat: Node3D, parts: Parts, n: String, m: SSMesh, at: Transform3D, parent: Node3D = null,
		mat: Material = null) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = n
	pivot.transform = at
	pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	(parent if parent != null else boat).add_child(pivot)
	if not m.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "Modell"
		mi.mesh = m.commit()
		mi.material_override = mat if mat != null else SSArt.world()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = SSArt.LAYER_BOAT
		pivot.add_child(mi)
	parts.nodes[n] = pivot
	return pivot


# --- Rumpf aus Spanten ------------------------------------------------------------------

## Rumpf: Boden (Kiel–Kimm), Seiten (Kimm–Streifen–Deck), wahlweise geschlossenes Deck oder offener
## Innenraum mit Boden. Spiegel am Heck, Bug spitz.
static func loft(m: SSMesh, st: Array, x_off: float, c_bottom: Color, c_side: Color, c_top: Color,
		deck: Color, closed: bool, floor_y := 0.0, c_inner: Color = WOOD, stripe := 0.62, crown := 0.04) -> void:
	m.set_tiles(0.0)
	var n := st.size()
	var K: Array[Vector3] = []
	var C: Array[Vector3] = []
	var M: Array[Vector3] = []
	var S: Array[Vector3] = []
	for s: Array in st:
		var z := float(s[0])
		var c := Vector3(x_off + float(s[2]), float(s[4]), z)
		var sh := Vector3(x_off + float(s[1]), float(s[5]), z)
		K.append(Vector3(x_off, float(s[3]), z))
		C.append(c)
		S.append(sh)
		M.append(c.lerp(sh, stripe))
	for i in n - 1:
		for side in [1.0, -1.0]:
			var k0 := K[i]
			var k1 := K[i + 1]
			var c0: Vector3 = C[i] if side > 0.0 else _mir(C[i], x_off)
			var c1: Vector3 = C[i + 1] if side > 0.0 else _mir(C[i + 1], x_off)
			var m0: Vector3 = M[i] if side > 0.0 else _mir(M[i], x_off)
			var m1: Vector3 = M[i + 1] if side > 0.0 else _mir(M[i + 1], x_off)
			var s0: Vector3 = S[i] if side > 0.0 else _mir(S[i], x_off)
			var s1: Vector3 = S[i + 1] if side > 0.0 else _mir(S[i + 1], x_off)
			m.quad_out(k0, k1, c1, c0, c_bottom, Vector3(side, -1.0, 0.0))
			m.quad_out(c0, c1, m1, m0, c_side, Vector3(side, 0.0, 0.0))
			m.quad_out(m0, m1, s1, s0, c_top, Vector3(side, 0.15, 0.0))
			if closed:
				var d0 := Vector3(x_off, S[i].y + crown, S[i].z)
				var d1 := Vector3(x_off, S[i + 1].y + crown, S[i + 1].z)
				m.quad_out(s0, s1, d1, d0, deck, Vector3(side * 0.2, 1.0, 0.0))
			else:
				var in0 := s0 - Vector3(side * 0.05, 0, 0)
				var in1 := s1 - Vector3(side * 0.05, 0, 0)
				var f0 := Vector3(x_off + side * _half_at(st[i], floor_y) * 0.92, floor_y, S[i].z)
				var f1 := Vector3(x_off + side * _half_at(st[i + 1], floor_y) * 0.92, floor_y, S[i + 1].z)
				m.quad_out(in0, in1, f1, f0, c_inner, Vector3(-side, 0.2, 0.0))
				m.quad_out(s0, s1, in1, in0, WOOD_DARK if c_inner == WOOD else SSArt.shade(c_top, 0.9), Vector3.UP)
		if not closed:
			var fr0 := Vector3(x_off + _half_at(st[i], floor_y) * 0.92, floor_y, S[i].z)
			var fr1 := Vector3(x_off + _half_at(st[i + 1], floor_y) * 0.92, floor_y, S[i + 1].z)
			m.quad_out(fr0, fr1, _mir(fr1, x_off), _mir(fr0, x_off), SSArt.shade(c_inner, 0.85), Vector3.UP)
	# Heckspiegel
	if float(st[0][1]) > 0.05:
		var pts: Array[Vector3] = [K[0], C[0], S[0], _mir(S[0], x_off), _mir(C[0], x_off)]
		var top := Vector3(x_off, S[0].y + (crown if closed else 0.0), S[0].z)
		for j in pts.size():
			var a := pts[j]
			var b := pts[(j + 1) % pts.size()]
			m.tri_out(top.lerp(K[0], 0.5), a, b, c_side, Vector3(0, 0, 1))
	# Bugspitze schließen
	var l := n - 1
	m.tri_out(K[l], C[l], _mir(C[l], x_off), c_bottom, Vector3(0, 0, -1))
	m.quad_out(C[l], S[l], _mir(S[l], x_off), _mir(C[l], x_off), c_side, Vector3(0, 0, -1))


static func _mir(p: Vector3, x_off: float) -> Vector3:
	return Vector3(2.0 * x_off - p.x, p.y, p.z)


static func _half_at(s: Array, y: float) -> float:
	var hb := float(s[1])
	var hc := float(s[2])
	var yk := float(s[3])
	var yc := float(s[4])
	var yd := float(s[5])
	if y >= yc:
		return hc + (hb - hc) * clampf((y - yc) / maxf(0.01, yd - yc), 0.0, 1.0)
	return hc * clampf((y - yk) / maxf(0.01, yc - yk), 0.0, 1.0)


## Unsichtbare Abdeckung in Deckshöhe über dem ganzen Rumpf.
static func deck_mask(m: SSMesh, st: Array, x_off := 0.0, lift := 0.02) -> void:
	m.set_tiles(0.0)
	for i in st.size() - 1:
		var a: Array = st[i]
		var b: Array = st[i + 1]
		var p0 := Vector3(x_off + float(a[1]), float(a[5]) + lift, float(a[0]))
		var p1 := Vector3(x_off + float(b[1]), float(b[5]) + lift, float(b[0]))
		var q0 := Vector3(x_off - float(a[1]), float(a[5]) + lift, float(a[0]))
		var q1 := Vector3(x_off - float(b[1]), float(b[5]) + lift, float(b[0]))
		m.quad_out(p0, p1, q1, q0, Color.WHITE, Vector3.UP)


# --- Kajak ------------------------------------------------------------------------------

static func _kajak(boat: Node3D, def: Dictionary, m: SSMesh, mask: SSMesh, parts: Parts) -> void:
	var st: Array = def["stations"]
	var yel: Color = def["color"]
	loft(m, st, 0.0, Color(0.96, 0.95, 0.90), Color(0.96, 0.95, 0.90), SSArt.shade(yel, 0.9), yel, true, 0.0, WOOD, 0.55, 0.06)
	# Süllrand (Cockpit) und Sitz
	var seg := 16
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(cos(a0) * 0.27, 0.27, 0.22 + sin(a0) * 0.42)
		var p1 := Vector3(cos(a1) * 0.27, 0.27, 0.22 + sin(a1) * 0.42)
		m.quad_out(p0, p1, p1 + Vector3(0, 0.05, 0) + (p1 - Vector3(0, 0.27, 0.22)).normalized() * 0.05,
			p0 + Vector3(0, 0.05, 0) + (p0 - Vector3(0, 0.27, 0.22)).normalized() * 0.05, BLACK, Vector3.UP)
		m.tri_out(Vector3(0, 0.255, 0.22), p1 - Vector3(0, 0.005, 0), p0 - Vector3(0, 0.005, 0), Color(0.16, 0.16, 0.18), Vector3.UP)
	# Decksleinen und Griffe
	for z in [-1.2, -0.75, 1.0, 1.45]:
		var hw: float = 0.22 if absf(z) < 1.1 else 0.15
		m.box(Vector3(0, 0.25 + 0.01, z), Vector3(hw * 2.0, 0.015, 0.03), BLACK)
	for z in [-2.05, 2.05]:
		m.box(Vector3(0, 0.2, z), Vector3(0.05, 0.06, 0.18), BLACK)
	deck_mask(mask, st)
	# Doppelpaddel (entlang x), Drehpunkt vor der Brust
	var p := SSMesh.new()
	p.cylinder(Vector3.ZERO, Vector3.RIGHT, 0.017, 2.2, 6, BLACK)
	for side in [-1.0, 1.0]:
		var c := Vector3(side * 1.02, 0, 0)
		var blade := Color(0.95, 0.30, 0.20)
		p.box(c, Vector3(0.42, 0.015, 0.16), blade, Basis(Vector3.RIGHT, side * 0.25))
		p.box(c + Vector3(side * 0.12, 0, 0), Vector3(0.18, 0.02, 0.19), SSArt.shade(blade, 0.9), Basis(Vector3.RIGHT, side * 0.25))
	_part(boat, parts, "Paddel", p, Transform3D(Basis.IDENTITY, Vector3(0, 0.4, -0.17)))


# --- Ruderboot --------------------------------------------------------------------------

static func _ruderboot(boat: Node3D, def: Dictionary, m: SSMesh, mask: SSMesh, parts: Parts) -> void:
	var st: Array = def["stations"]
	var wood: Color = def["color"]
	loft(m, st, 0.0, Color(0.32, 0.45, 0.56), wood, SSArt.shade(wood, 1.12), WOOD, false, 0.0, Color(0.82, 0.66, 0.46), 0.5)
	# Plankengänge (Klinker): dunkle Leisten entlang der Seite
	for f in [0.25, 0.5, 0.75]:
		for i in st.size() - 1:
			for side in [-1.0, 1.0]:
				var a := _side_pt(st[i], f, side)
				var b := _side_pt(st[i + 1], f, side)
				m.quad_out(a, b, b + Vector3(side * 0.012, 0.03, 0), a + Vector3(side * 0.012, 0.03, 0), WOOD_DARK, Vector3(side, 0.3, 0))
	# Ducht (Sitzbretter) und Heckbank
	m.box(Vector3(0, 0.12, 0.05), Vector3(1.28, 0.05, 0.3), Color(0.72, 0.55, 0.35))
	m.box(Vector3(0, 0.18, 1.35), Vector3(0.95, 0.05, 0.45), Color(0.72, 0.55, 0.35))
	m.box(Vector3(0, 0.22, -1.25), Vector3(0.75, 0.05, 0.3), Color(0.72, 0.55, 0.35))
	m.box(Vector3(0, 0.05, 0.6), Vector3(0.6, 0.06, 0.08), WOOD_DARK)   # Stemmbrett
	var lock: Vector3 = def["oarlock"]
	for side in [-1.0, 1.0]:
		m.cylinder(Vector3(side * lock.x, lock.y + 0.05, lock.z), Vector3.UP, 0.025, 0.12, 6, Color(0.70, 0.62, 0.40))
	deck_mask(mask, st, 0.0, 0.02)
	# Riemen: Drehpunkt in der Dolle, Riemen entlang +x (außen) bzw. −x
	for side in [-1.0, 1.0]:
		var o := SSMesh.new()
		o.cylinder(Vector3(side * 0.35, 0, 0), Vector3.RIGHT, 0.024, 2.3, 6, WOOD)
		o.cylinder(Vector3(side * -0.72, 0, 0), Vector3.RIGHT, 0.03, 0.22, 6, WOOD_DARK)
		o.box(Vector3(side * 1.3, 0, 0), Vector3(0.55, 0.13, 0.025), Color(0.94, 0.93, 0.88))
		o.box(Vector3(side * 1.52, 0, 0), Vector3(0.1, 0.135, 0.03), Color(0.85, 0.22, 0.2))
		_part(boat, parts, "Riemen_L" if side < 0.0 else "Riemen_R", o,
			Transform3D(Basis.IDENTITY, Vector3(side * lock.x, lock.y + 0.08, lock.z)))


static func _side_pt(s: Array, f: float, side: float) -> Vector3:
	var c := Vector3(side * float(s[2]), float(s[4]), float(s[0]))
	var sh := Vector3(side * float(s[1]), float(s[5]), float(s[0]))
	return c.lerp(sh, f)


# --- Tretboot (Schwan) ------------------------------------------------------------------

static func _tretboot(boat: Node3D, def: Dictionary, m: SSMesh, parts: Parts) -> void:
	var st: Array = def["stations"]
	for off: float in def["pontoons"]:
		loft(m, st, off, Color(0.88, 0.90, 0.92), WHITE, WHITE, WHITE, true, 0.0, WOOD, 0.6, 0.03)
	var blue := Color(0.55, 0.78, 0.92)
	m.aabb(Vector3(-0.9, 0.17, -1.2), Vector3(0.9, 0.27, 1.35), blue)
	# Sitzbank für zwei mit Lehne
	var seat := Color(0.97, 0.84, 0.36)
	m.aabb(Vector3(-0.78, 0.27, 0.05), Vector3(0.78, 0.45, 0.5), seat)
	m.aabb(Vector3(-0.78, 0.45, 0.42), Vector3(0.78, 0.95, 0.52), seat)
	# Schwan: Körper vorne, Flügel an den Seiten, Hals und Kopf
	m.blob(Vector3(0, 0.62, -0.75), Vector3(0.85, 0.42, 0.62), WHITE)
	for side in [-1.0, 1.0]:
		var base := Vector3(side * 0.82, 0.55, 0.2)
		var pts := [base + Vector3(0, 0, -0.9), base + Vector3(0, 0.25, -0.4), base + Vector3(side * 0.06, 0.55, 0.3),
			base + Vector3(0, 0.15, 0.8), base + Vector3(0, -0.15, 0.6), base + Vector3(0, -0.2, -0.6)]
		for j in range(1, pts.size() - 1):
			m.tri2(pts[0], pts[j], pts[j + 1], Color(0.97, 0.97, 0.99), Color(0.88, 0.89, 0.92))
		for k in 4:
			var fz := 0.1 + k * 0.18
			m.tri2(base + Vector3(side * 0.03, 0.42 - k * 0.07, fz), base + Vector3(side * 0.03, 0.6 - k * 0.08, fz + 0.32),
				base + Vector3(side * 0.03, 0.3 - k * 0.07, fz + 0.28), Color(0.92, 0.93, 0.96))
	var neck := [Vector3(0, 0.75, -1.1), Vector3(0, 1.1, -1.25), Vector3(0, 1.5, -1.25), Vector3(0, 1.85, -1.1), Vector3(0, 2.05, -0.95)]
	for i in neck.size() - 1:
		var a: Vector3 = neck[i]
		var b: Vector3 = neck[i + 1]
		m.cone(a, (b - a).normalized(), 0.17 - i * 0.02, 0.15 - i * 0.02, a.distance_to(b) + 0.05, 8, WHITE, Color(0, 0, 0, 0), 0.0, false)
	var head := Vector3(0, 2.1, -1.02)
	m.blob(head, Vector3(0.16, 0.14, 0.24), WHITE)
	m.cone(head + Vector3(0, -0.03, -0.18), Vector3(0, -0.25, -1).normalized(), 0.07, 0.01, 0.22, 6, Color(0.98, 0.55, 0.15))
	for side in [-1.0, 1.0]:
		m.blob(head + Vector3(side * 0.12, 0.03, -0.06), Vector3(0.03, 0.03, 0.03), BLACK)
	# Radkasten hinten
	m.aabb(Vector3(-0.3, 0.2, 1.05), Vector3(0.3, 0.62, 1.6), WHITE)
	m.box(Vector3(0, 0.25, 1.55), Vector3(0.05, 0.4, 0.3), Color(0.4, 0.5, 0.6))
	# Steuerhebel (Mitte) und Pedale
	var lever := SSMesh.new()
	lever.cylinder(Vector3(0, 0.22, 0), Vector3.UP, 0.025, 0.45, 6, Color(0.3, 0.3, 0.32))
	lever.blob(Vector3(0, 0.46, 0), Vector3.ONE * 0.05, BLACK)
	_part(boat, parts, "Hebel", lever, Transform3D(Basis.IDENTITY, Vector3(0, 0.27, -0.35)))
	var crank := SSMesh.new()
	crank.cylinder(Vector3.ZERO, Vector3.RIGHT, 0.02, 0.5, 6, ALU)
	for side in [-1.0, 1.0]:
		crank.box(Vector3(side * 0.12, 0.08 * side, 0), Vector3(0.03, 0.18, 0.03), ALU)
		crank.box(Vector3(side * 0.16, 0.17 * side, 0), Vector3(0.1, 0.03, 0.12), BLACK)
	_part(boat, parts, "Pedale", crank, Transform3D(Basis.IDENTITY, Vector3(-0.38, 0.38, -0.55)))
	var wheel := SSMesh.new()
	for k in 6:
		var a := TAU * k / 6.0
		wheel.box(Vector3(0, sin(a) * 0.22, cos(a) * 0.22), Vector3(0.36, 0.2, 0.03), Color(0.25, 0.5, 0.8), Basis(Vector3.RIGHT, -a))
	wheel.cylinder(Vector3.ZERO, Vector3.RIGHT, 0.05, 0.4, 8, ALU)
	_part(boat, parts, "Rad", wheel, Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 1.32)))
	var rud := SSMesh.new()
	rud.box(Vector3(0, -0.12, 0.12), Vector3(0.03, 0.28, 0.24), WHITE)
	_part(boat, parts, "Ruder", rud, Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 1.6)))


# --- Schlauchboot -----------------------------------------------------------------------

static func _schlauchboot(boat: Node3D, def: Dictionary, m: SSMesh, mask: SSMesh, parts: Parts) -> void:
	var orange: Color = def["color"]
	var grey := Color(0.36, 0.38, 0.42)
	# Boden (flach, leichtes V) als Rumpf ohne Seiten
	var st: Array = def["stations"]
	loft(m, st, 0.0, grey, grey, grey, grey, false, -0.02, Color(0.55, 0.57, 0.6), 0.5)
	# Schläuche: Ring aus Zylinderstücken entlang eines U
	var path: Array[Vector3] = []
	for i in 7:
		var z := 1.95 - i * 0.5
		path.append(Vector3(0.62, 0.12, z))
	for i in 7:
		var a := PI * (i + 1) / 8.0
		path.append(Vector3(cos(a) * 0.62, 0.12 + sin(a) * 0.12, -1.05 - sin(a) * 0.95))
	for i in 7:
		path.append(Vector3(-0.62, 0.12, -1.05 + i * 0.5))
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var r := 0.23
		m.cylinder((a + b) / 2.0, (b - a).normalized(), r, a.distance_to(b) + 0.04, 10, orange if i % 6 != 3 else SSArt.shade(orange, 0.9),
			Color(0, 0, 0, 0), false)
	for side in [-1.0, 1.0]:
		m.cylinder(Vector3(side * 0.62, 0.12, 2.02), Vector3(0, 0, 1), 0.2, 0.12, 10, grey)
		m.box(Vector3(side * 0.62, 0.36, 0.3), Vector3(0.04, 0.03, 2.4), BLACK)   # Haltegriffleine
	# Spiegel aus Holz, Sitzbank, Tank
	m.aabb(Vector3(-0.55, -0.05, 1.9), Vector3(0.55, 0.42, 1.98), Color(0.55, 0.38, 0.24))
	m.aabb(Vector3(-0.42, 0.15, -0.1), Vector3(0.42, 0.2, 0.25), WOOD)
	m.aabb(Vector3(-0.2, -0.02, 1.4), Vector3(0.12, 0.2, 1.75), Color(0.85, 0.2, 0.18))
	deck_mask(mask, st, 0.0, 0.32)
	# Außenborder: Drehpunkt am Spiegel, Pinne nach vorn
	var mo := SSMesh.new()
	mo.box(Vector3(0, 0.35, 0.1), Vector3(0.3, 0.32, 0.42), WHITE, Basis.IDENTITY, Color(0.9, 0.9, 0.88))
	mo.box(Vector3(0, 0.22, 0.1), Vector3(0.31, 0.06, 0.43), BLACK)
	mo.box(Vector3(0.155, 0.38, 0.1), Vector3(0.01, 0.06, 0.25), Color(0.85, 0.2, 0.18))
	mo.box(Vector3(0, -0.12, 0.12), Vector3(0.1, 0.62, 0.14), Color(0.32, 0.33, 0.35))
	mo.box(Vector3(0, -0.43, 0.14), Vector3(0.14, 0.1, 0.3), Color(0.32, 0.33, 0.35))
	mo.box(Vector3(0, 0.32, -0.32), Vector3(0.05, 0.05, 0.55), BLACK, Basis(Vector3.RIGHT, -0.12))
	var motor := _part(boat, parts, "Motor", mo, Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 2.0)))
	var pr := SSMesh.new()
	for k in 3:
		pr.box(Vector3(0, 0, 0), Vector3(0.03, 0.26, 0.06), BLACK, Basis(Vector3.BACK, TAU * k / 3.0) * Basis(Vector3.UP, 0.5))
	_part(boat, parts, "Propeller", pr, Transform3D(Basis.IDENTITY, Vector3(0, -0.43, 0.32)), motor)


# --- Sportboot --------------------------------------------------------------------------

static func _sportboot(boat: Node3D, def: Dictionary, m: SSMesh, glass: SSMesh, mask: SSMesh, parts: Parts) -> void:
	var st: Array = def["stations"]
	var blue := Color(0.14, 0.34, 0.70)
	loft(m, st, 0.0, Color(0.13, 0.20, 0.34), WHITE, blue, WHITE, false, 0.18, Color(0.93, 0.92, 0.88), 0.55)
	# Vordeck geschlossen
	for i in range(3, st.size() - 1):
		var a: Array = st[i]
		var b: Array = st[i + 1]
		var p0 := Vector3(float(a[1]), float(a[5]) + 0.01, float(a[0]))
		var p1 := Vector3(float(b[1]), float(b[5]) + 0.01, float(b[0]))
		var c0 := Vector3(0, float(a[5]) + 0.08, float(a[0]))
		var c1 := Vector3(0, float(b[5]) + 0.08, float(b[0]))
		m.quad_out(p0, p1, c1, c0, WHITE, Vector3.UP)
		m.quad_out(Vector3(-p0.x, p0.y, p0.z), Vector3(-p1.x, p1.y, p1.z), c1, c0, WHITE, Vector3.UP)
	# Sitze, Konsole, Heckbank
	var cream := Color(0.93, 0.87, 0.74)
	for x in [-0.5, 0.5]:
		m.aabb(Vector3(x - 0.3, 0.18, 0.1), Vector3(x + 0.3, 0.5, 0.6), cream)
		m.aabb(Vector3(x - 0.3, 0.5, 0.52), Vector3(x + 0.3, 1.05, 0.64), cream)
	m.aabb(Vector3(-1.0, 0.18, 1.7), Vector3(1.0, 0.55, 2.4), cream)
	m.aabb(Vector3(-1.0, 0.55, 2.3), Vector3(1.0, 0.9, 2.45), cream)
	m.aabb(Vector3(0.15, 0.18, -0.55), Vector3(0.85, 0.95, -0.2), Color(0.88, 0.89, 0.9))
	m.aabb(Vector3(-0.85, 0.18, -0.55), Vector3(-0.15, 0.95, -0.2), Color(0.88, 0.89, 0.9))
	m.box(Vector3(0.5, 0.98, -0.4), Vector3(0.6, 0.06, 0.28), BLACK, Basis(Vector3.RIGHT, 0.35))
	# Reling
	for side in [-1.0, 1.0]:
		m.cylinder(Vector3(side * 0.95, 0.98, -1.6), Vector3(0, 0, 1), 0.02, 1.6, 6, ALU)
	# Windschutzscheibe (zwei schräge Flächen)
	var wy := 0.95
	glass.set_tiles(0.0)
	var gcol := Color(0.25, 0.35, 0.40, 0.32)
	for side in [-1.0, 1.0]:
		glass.quad_out(Vector3(side * 0.05, wy, -0.62), Vector3(side * 1.0, wy, -0.5), Vector3(side * 0.95, wy + 0.42, -0.32),
			Vector3(side * 0.05, wy + 0.45, -0.42), gcol, Vector3(0, 0.5, -1))
		glass.quad_out(Vector3(side * 0.05, wy, -0.62), Vector3(side * 1.0, wy, -0.5), Vector3(side * 0.95, wy + 0.42, -0.32),
			Vector3(side * 0.05, wy + 0.45, -0.42), gcol, Vector3(0, -0.5, 1))
	deck_mask(mask, st, 0.0, 0.03)
	# Steuerrad (Drehpunkt: Nabe, Achse schräg)
	var wh := SSMesh.new()
	for k in 12:
		var a0 := TAU * k / 12.0
		var a1 := TAU * (k + 1) / 12.0
		var p0 := Vector3(cos(a0) * 0.19, sin(a0) * 0.19, 0)
		var p1 := Vector3(cos(a1) * 0.19, sin(a1) * 0.19, 0)
		wh.cylinder((p0 + p1) / 2.0, (p1 - p0).normalized(), 0.018, p0.distance_to(p1) + 0.01, 5, BLACK, Color(0, 0, 0, 0), false)
	for k in 3:
		var a := TAU * k / 3.0 + PI / 2.0
		wh.cylinder(Vector3(cos(a), sin(a), 0) * 0.095, Vector3(cos(a), sin(a), 0), 0.012, 0.19, 4, ALU)
	_part(boat, parts, "Steuerrad", wh, Transform3D(Basis(Vector3.RIGHT, -0.55), Vector3(0.5, 1.12, -0.22)))
	var dr := SSMesh.new()
	dr.box(Vector3(0, -0.25, 0.08), Vector3(0.12, 0.55, 0.22), Color(0.28, 0.29, 0.31))
	dr.box(Vector3(0, -0.5, 0.12), Vector3(0.16, 0.08, 0.36), Color(0.28, 0.29, 0.31))
	var drive := _part(boat, parts, "Antrieb", dr, Transform3D(Basis.IDENTITY, Vector3(0, -0.1, 2.82)))
	var pr := SSMesh.new()
	for k in 3:
		pr.box(Vector3.ZERO, Vector3(0.04, 0.34, 0.07), BLACK, Basis(Vector3.BACK, TAU * k / 3.0) * Basis(Vector3.UP, 0.5))
	_part(boat, parts, "Propeller", pr, Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0.32)), drive)


# --- Jetski -----------------------------------------------------------------------------

static func _jetski(boat: Node3D, def: Dictionary, m: SSMesh, parts: Parts) -> void:
	var st: Array = def["stations"]
	var teal: Color = def["color"]
	loft(m, st, 0.0, WHITE, WHITE, teal, teal, true, 0.0, WOOD, 0.45, 0.06)
	# Aufbau: Haube vorn, Sitz, Fußrasten
	m.wedge(0.38, 0.62, -1.3, -0.25, -1.0, -0.35, 0.36, 0.28, teal)
	m.wedge(0.62, 0.68, -1.0, -0.35, -0.95, -0.4, 0.28, 0.2, SSArt.shade(teal, 0.85))
	m.box(Vector3(0, 0.66, -0.62), Vector3(0.36, 0.03, 0.24), Color(0.98, 0.8, 0.2), Basis(Vector3.RIGHT, -0.3))
	m.wedge(0.4, 0.62, -0.25, 1.15, -0.2, 1.1, 0.24, 0.2, BLACK)
	m.box(Vector3(0, 0.55, 1.35), Vector3(0.5, 0.1, 0.2), teal)
	for side in [-1.0, 1.0]:
		m.box(Vector3(side * 0.42, 0.3, 0.35), Vector3(0.22, 0.04, 1.0), Color(0.2, 0.2, 0.22))
		m.box(Vector3(side * 0.56, 0.24, -0.1), Vector3(0.03, 0.12, 1.6), Color(0.98, 0.8, 0.2))
	var bars := SSMesh.new()
	bars.cylinder(Vector3(0, 0.1, 0), Vector3.UP, 0.04, 0.2, 6, BLACK)
	bars.cylinder(Vector3(0, 0.2, 0), Vector3.RIGHT, 0.022, 0.72, 6, BLACK)
	for side in [-1.0, 1.0]:
		bars.cylinder(Vector3(side * 0.32, 0.2, 0), Vector3.RIGHT, 0.032, 0.12, 6, Color(0.25, 0.25, 0.27))
	_part(boat, parts, "Lenker", bars, Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.68, -0.38)))
	var nz := SSMesh.new()
	nz.cylinder(Vector3(0, 0, 0.1), Vector3(0, 0, 1), 0.08, 0.2, 8, Color(0.3, 0.3, 0.32))
	_part(boat, parts, "Duese", nz, Transform3D(Basis.IDENTITY, Vector3(0, -0.12, 1.5)))


# --- Luftkissenboot -----------------------------------------------------------------------

static func _luftkissen(boat: Node3D, def: Dictionary, m: SSMesh, glass: SSMesh, parts: Parts) -> void:
	var st: Array = def["stations"]
	var orange: Color = def["color"]
	loft(m, st, 0.0, Color(0.3, 0.3, 0.32), WHITE, orange, orange, true, 0.0, WOOD, 0.5, 0.02)
	# Schürze: schwarzer Wulst unter dem Rumpf
	var seg := 24
	var skirt: Array[Vector3] = []
	for i in seg:
		var a := TAU * i / seg
		skirt.append(Vector3(cos(a) * 1.18, 0.1, sin(a) * 2.15))
	for i in seg:
		var a := skirt[i]
		var b := skirt[(i + 1) % seg]
		var mid := (a + b) / 2.0
		m.cylinder(mid, (b - a).normalized(), 0.13, a.distance_to(b) + 0.05, 8, BLACK, Color(0, 0, 0, 0), false)
	m.aabb(Vector3(-1.0, 0.0, -1.9), Vector3(1.0, 0.1, 1.9), Color(0.16, 0.16, 0.17), Color(0, 0, 0, 0))
	# Cockpit: zwei Sitze, Armaturen, Reling
	for x in [-0.42, 0.42]:
		m.aabb(Vector3(x - 0.24, 0.64, -0.45), Vector3(x + 0.24, 0.82, 0.0), BLACK)
		m.aabb(Vector3(x - 0.24, 0.82, -0.06), Vector3(x + 0.24, 1.25, 0.04), BLACK)
	m.wedge(0.64, 1.0, -1.25, -0.9, -1.15, -0.95, 0.8, 0.7, WHITE)
	glass.set_tiles(0.0)
	glass.quad_out(Vector3(-0.75, 1.0, -1.15), Vector3(0.75, 1.0, -1.15), Vector3(0.7, 1.35, -0.95), Vector3(-0.7, 1.35, -0.95),
		Color(0.25, 0.35, 0.4, 0.3), Vector3(0, 0.5, -1))
	# Luftschraube im Ring hinten
	var ring_c := Vector3(0, 1.35, 1.75)
	var rseg := 18
	for i in rseg:
		var a0 := TAU * i / rseg
		var a1 := TAU * (i + 1) / rseg
		var p0 := ring_c + Vector3(cos(a0), sin(a0), 0) * 0.85
		var p1 := ring_c + Vector3(cos(a1), sin(a1), 0) * 0.85
		m.quad_out(p0 + Vector3(0, 0, -0.2), p1 + Vector3(0, 0, -0.2), p1 + Vector3(0, 0, 0.2), p0 + Vector3(0, 0, 0.2), WHITE,
			-(p0 + p1 - ring_c * 2.0))
		var q0 := ring_c + Vector3(cos(a0), sin(a0), 0) * 0.95
		var q1 := ring_c + Vector3(cos(a1), sin(a1), 0) * 0.95
		m.quad_out(q0 + Vector3(0, 0, -0.2), q1 + Vector3(0, 0, -0.2), q1 + Vector3(0, 0, 0.2), q0 + Vector3(0, 0, 0.2), orange,
			q0 + q1 - ring_c * 2.0)
		m.quad_out(p0 + Vector3(0, 0, -0.2), p1 + Vector3(0, 0, -0.2), q1 + Vector3(0, 0, -0.2), q0 + Vector3(0, 0, -0.2), orange,
			Vector3(0, 0, -1))
		m.quad_out(p0 + Vector3(0, 0, 0.2), p1 + Vector3(0, 0, 0.2), q1 + Vector3(0, 0, 0.2), q0 + Vector3(0, 0, 0.2), orange,
			Vector3(0, 0, 1))
	m.box(Vector3(0, 0.95, 1.75), Vector3(0.12, 0.6, 0.12), Color(0.3, 0.3, 0.32))
	m.box(Vector3(-0.42, 0.85, -0.78), Vector3(0.06, 0.3, 0.06), Color(0.3, 0.3, 0.32))
	var yoke := SSMesh.new()
	yoke.cylinder(Vector3.ZERO, Vector3.RIGHT, 0.02, 0.46, 6, BLACK)
	for side in [-1.0, 1.0]:
		yoke.cylinder(Vector3(side * 0.2, 0, 0), Vector3.RIGHT, 0.03, 0.1, 6, Color(0.25, 0.25, 0.27))
	_part(boat, parts, "Lenker", yoke, Transform3D(Basis.IDENTITY, Vector3(-0.42, 1.02, -0.78)))
	var fan := SSMesh.new()
	for k in 4:
		fan.box(Vector3.ZERO, Vector3(0.05, 1.5, 0.12), Color(0.18, 0.18, 0.2), Basis(Vector3.BACK, TAU * k / 8.0) * Basis(Vector3.UP, 0.35))
	fan.cylinder(Vector3.ZERO, Vector3(0, 0, 1), 0.1, 0.2, 8, ALU)
	_part(boat, parts, "Luftschraube", fan, Transform3D(Basis.IDENTITY, ring_c))
	for x in [-0.35, 0.35]:
		var vane := SSMesh.new()
		vane.box(Vector3(0, 0, 0.18), Vector3(0.04, 1.4, 0.36), orange)
		_part(boat, parts, "Klappe_%d" % int(signf(x)), vane, Transform3D(Basis.IDENTITY, ring_c + Vector3(x, 0, 0.22)))


# --- Segeljolle ---------------------------------------------------------------------------

static func _segeljolle(boat: Node3D, def: Dictionary, m: SSMesh, mask: SSMesh, parts: Parts) -> void:
	var st: Array = def["stations"]
	var red := Color(0.85, 0.22, 0.20)
	loft(m, st, 0.0, Color(0.18, 0.28, 0.42), WHITE, red, WOOD, false, 0.05, Color(0.85, 0.72, 0.52), 0.72)
	# Vordeck, Seitendecks, Schwertkasten
	for i in range(3, st.size() - 1):
		var a: Array = st[i]
		var b: Array = st[i + 1]
		var p0 := Vector3(float(a[1]), float(a[5]) + 0.01, float(a[0]))
		var p1 := Vector3(float(b[1]), float(b[5]) + 0.01, float(b[0]))
		m.quad_out(p0, p1, Vector3(-p1.x, p1.y, p1.z), Vector3(-p0.x, p0.y, p0.z), WOOD, Vector3.UP)
	m.aabb(Vector3(-0.06, 0.05, -0.5), Vector3(0.06, 0.32, 0.1), WOOD_DARK)
	m.box(Vector3(0, -0.6, -0.2), Vector3(0.03, 0.8, 0.36), Color(0.85, 0.85, 0.86))
	deck_mask(mask, st, 0.0, 0.02)
	# Mast
	var mast: Vector3 = def["mast"]
	var mh := float(def["mast_h"])
	m.cylinder(mast + Vector3.UP * mh / 2.0, Vector3.UP, 0.045, mh, 8, ALU)
	m.cylinder(mast + Vector3.UP * (mh + 0.1), Vector3.UP, 0.01, 0.25, 4, BLACK)
	# Wanten
	for side in [-1.0, 1.0]:
		var top := mast + Vector3.UP * (mh * 0.82)
		var foot := Vector3(side * 0.74, 0.34, mast.z + 0.25)
		m.cylinder((top + foot) / 2.0, (top - foot).normalized(), 0.006, top.distance_to(foot), 3, Color(0.6, 0.6, 0.62))
	var fore := Vector3(0, 0.42, -2.0)
	var top2 := mast + Vector3.UP * (mh * 0.82)
	m.cylinder((top2 + fore) / 2.0, (top2 - fore).normalized(), 0.006, top2.distance_to(fore), 3, Color(0.6, 0.6, 0.62))
	# Großbaum (Drehpunkt am Mast, Baum entlang +z), Segel wird je Bild geformt
	var bl := float(def["boom_len"])
	var bm := SSMesh.new()
	bm.cylinder(Vector3(0, 0, bl / 2.0), Vector3(0, 0, 1), 0.035, bl, 6, ALU)
	_part(boat, parts, "Baum", bm, Transform3D(Basis.IDENTITY, mast + Vector3.UP * 0.75))
	var sail := MeshInstance3D.new()
	sail.name = "Segel"
	sail.material_override = SSArt.world_2s()
	sail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sail.layers = SSArt.LAYER_BOAT
	sail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	boat.add_child(sail)
	parts.sail_mi = sail
	# Ruder mit Pinne
	var rd := SSMesh.new()
	rd.box(Vector3(0, -0.35, 0.12), Vector3(0.03, 0.7, 0.26), WHITE)
	rd.box(Vector3(0, 0.25, 0.0), Vector3(0.05, 0.3, 0.08), WOOD_DARK)
	rd.box(Vector3(0, 0.38, -0.55), Vector3(0.04, 0.04, 1.1), WOOD)
	rd.cylinder(Vector3(0, 0.38, -1.2), Vector3(0, 0.2, -1).normalized(), 0.012, 0.5, 4, BLACK)
	_part(boat, parts, "Ruder", rd, Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 2.12)))


## Segel neu formen: Dreieck Mast–Topp–Baumnock, Bauch je nach Last, Flattern beim Killen.
static func update_sail(parts: Parts, def: Dictionary, boom: float, load: float, luff: float, t: float) -> void:
	if parts.sail_mi == null:
		return
	var mast: Vector3 = def["mast"]
	var mh := float(def["mast_h"])
	var bl := float(def["boom_len"])
	var base := mast + Vector3.UP * 0.78
	var head := mast + Vector3.UP * (mh - 0.1)
	var clew := base + Vector3(sin(boom), 0, cos(boom)) * (bl - 0.1)
	var m := SSMesh.new()
	m.set_tiles(0.0)
	var rows := 6
	var cols := 4
	var side := Vector3(cos(boom), 0, -sin(boom))
	var belly := (0.12 + 0.28 * load) * (-signf(boom) if absf(boom) > 0.02 else 1.0)
	var grid := []
	for j in rows + 1:
		var fj := float(j) / rows
		var row := []
		var luff_pt := base.lerp(head, fj)
		var leech_pt := clew.lerp(head, fj)
		for i in cols + 1:
			var fi := float(i) / cols
			var p := luff_pt.lerp(leech_pt, fi)
			var depth := sin(fi * PI) * (1.0 - fj * 0.85) * belly
			depth += luff * sin(t * 18.0 + fi * 6.0 + fj * 4.0) * 0.08 * fi * (1.0 - fj)
			row.append(p + side * depth)
		grid.append(row)
	for j in rows:
		for i in cols:
			var c := Color(0.97, 0.97, 0.95) if j != 1 else Color(0.2, 0.42, 0.78)
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][i + 1]
			var cc: Vector3 = grid[j + 1][i + 1]
			var d: Vector3 = grid[j + 1][i]
			m.tri(a, b, cc, c)
			m.tri(a, cc, d, c)
	parts.sail_mi.mesh = m.commit()
