class_name GGModels
extends RefCounted
## Modelle der Fahrzeuge (im Code gebaut): Kettenbagger, Muldenkipper, Radlader, Planierraupe – glatt und glänzend
## lackiert, mit Hydraulikzylindern, Schläuchen, Geländern, Leuchten und detailreichem Führerhaus (GGCab).
## Bewegliche Teile sind eigene Knoten (Oberwagen, Ausleger, Stiel, Löffel, Räder, Mulde, Hubgerüst, Schild); die
## update_*-Funktionen stellen sie je Physiktakt (Godot interpoliert dazwischen). Zylinder werden je Takt zwischen
## ihren Lagerpunkten ausgerichtet.

const STEEL := Color8(150, 154, 158)
const CHROME := Color8(218, 222, 226)
const RUBBER := Color8(28, 28, 30)
const HOSE := Color8(24, 24, 26)
const RIM_DARK := Color8(60, 62, 64)
const GLOW_RED := Color(0.9, 0.12, 0.1, 0.45)
const GLOW_AMBER := Color(1.0, 0.62, 0.1, 0.4)
const GLOW_WHITE := Color(1.0, 0.97, 0.88, 0.12)

static var _tires := {}
static var _rocks := {}


# --- Allgemeine Teile ------------------------------------------------------------------------------------------

static func _node(parent: Node3D, n: String, pos := Vector3.ZERO) -> Node3D:
	var nd := Node3D.new()
	nd.name = n
	nd.position = pos
	parent.add_child(nd)
	return nd


static func _add(parent: Node3D, m: GGMesh, mat: Material, shadow := true, n := "") -> MeshInstance3D:
	var mi := GGArt.instance(m.commit(), mat, shadow)
	if n != "":
		mi.name = n
	parent.add_child(mi)
	return mi


## Reifen mit Stollen (Achse = x), Felge in rim; einmal je Größe gebaut und geteilt.
static func tire_mesh(radius: float, width: float, rim: Color, lugs := true) -> ArrayMesh:
	var key := "%.2f_%.2f_%s_%s" % [radius, width, rim.to_html(), lugs]
	if _tires.has(key):
		return _tires[key]
	var m := GGMesh.new()
	var hw := width * 0.5
	var b := Basis(Vector3.FORWARD, PI * 0.5)   # Drehkörper um x
	var prof := PackedVector2Array([Vector2(radius * 0.55, -hw * 0.98), Vector2(radius * 0.92, -hw), Vector2(radius * 0.99, -hw * 0.8),
		Vector2(radius, -hw * 0.3), Vector2(radius, hw * 0.3), Vector2(radius * 0.99, hw * 0.8), Vector2(radius * 0.92, hw),
		Vector2(radius * 0.55, hw * 0.98)])
	m.lathe(Vector3.ZERO, prof, PackedColorArray([RUBBER]), b, 22, false, false)
	if lugs:
		var n := int(radius * 18.0)
		for i in n:
			var a := TAU * i / n
			var dir := Vector3(0, cos(a), sin(a))
			var t := Vector3(0, -sin(a), cos(a))
			for s: float in [-1.0, 1.0]:
				var c := dir * (radius + 0.025) + Vector3(s * hw * 0.42, 0, 0) + t * s * radius * 0.06
				m.fbox(c, Vector3(hw * 0.62, 0.05 + radius * 0.03, radius * 0.11), Color8(34, 34, 36),
					Basis(Vector3.RIGHT, a) * Basis(Vector3.UP, s * 0.35))
	# Felge
	for s: float in [-1.0, 1.0]:
		m.lathe(Vector3(s * hw * 0.9, 0, 0), PackedVector2Array([Vector2(radius * 0.56, 0.0), Vector2(radius * 0.5, s * -0.03),
			Vector2(radius * 0.22, s * -0.06), Vector2(radius * 0.18, s * -0.02), Vector2(0.0, s * -0.02)]),
			PackedColorArray([rim]), b, 16, false, false)
		for i in 6:
			var a2 := TAU * i / 6.0
			m.fcyl(Vector3(s * (hw * 0.9 + 0.025), cos(a2) * radius * 0.13, sin(a2) * radius * 0.13), Vector3.RIGHT, radius * 0.025, 0.03, 6, CHROME)
	var mesh := m.commit()
	_tires[key] = mesh
	return mesh


## Hydraulikzylinder: zwei Knoten (Rohr, Stange), werden mit place_cyl ausgerichtet.
static func cylinder(parent: Node3D, r: float, len_barrel: float, len_rod: float, col: Color) -> Array:
	var barrel := Node3D.new()
	barrel.name = "Zylinder"
	parent.add_child(barrel)
	var bm := GGMesh.new()
	bm.lathe(Vector3.ZERO, PackedVector2Array([Vector2(r * 1.1, 0.0), Vector2(r * 1.1, r * 0.6), Vector2(r, r * 0.8),
		Vector2(r, len_barrel - r * 0.5), Vector2(r * 1.15, len_barrel - r * 0.4), Vector2(r * 1.15, len_barrel), Vector2(r * 0.6, len_barrel)]),
		PackedColorArray([col]), Basis(Vector3.RIGHT, -PI * 0.5), 12, true, true)
	bm.fcyl(Vector3(0, 0, 0), Vector3.RIGHT, r * 0.7, r * 2.6, 8, STEEL)
	barrel.add_child(GGArt.instance(bm.commit(), GGArt.paint()))
	var rod := Node3D.new()
	rod.name = "Kolbenstange"
	parent.add_child(rod)
	var rm := GGMesh.new()
	rm.lathe(Vector3.ZERO, PackedVector2Array([Vector2(r * 0.55, 0.0), Vector2(r * 0.55, len_rod)]), PackedColorArray([CHROME]),
		Basis(Vector3.RIGHT, -PI * 0.5), 10, false, true)
	rm.fcyl(Vector3(0, 0, 0), Vector3.RIGHT, r * 0.7, r * 2.4, 8, STEEL)
	rod.add_child(GGArt.instance(rm.commit(), GGArt.lit(0.15, 0.85)))
	return [barrel, rod]


## Richtet einen Zylinder zwischen a (Rohrseite) und b (Stangenseite) aus – beide im Raum des Elternknotens.
static func place_cyl(cyl: Array, a: Vector3, b: Vector3) -> void:
	var barrel := cyl[0] as Node3D
	var rod := cyl[1] as Node3D
	var d := b - a
	if d.length_squared() < 1e-6:
		return
	var z := -d.normalized()
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	var bas := Basis(x, y, z)
	barrel.transform = Transform3D(bas, a)
	rod.transform = Transform3D(Basis(-x, y, -z), b)


static func _lights(m: GGMesh, c: Vector3, n: Vector3, size := 0.12, col := GLOW_WHITE) -> void:
	var t := n.cross(Vector3.UP).normalized() if absf(n.y) < 0.9 else Vector3.RIGHT
	var u := t.cross(n)
	m.rounded_box(c - n * 0.03, Vector3(size * 1.3, size, 0.06) if absf(n.z) > 0.5 else Vector3(0.06, size, size * 1.3), 0.015, Color8(30, 30, 32))
	m.fquad_out(c - t * size * 0.5 - u * size * 0.4, c + t * size * 0.5 - u * size * 0.4, c + t * size * 0.5 + u * size * 0.4,
		c - t * size * 0.5 + u * size * 0.4, col, n)


## Geländer aus Rohren entlang von Punkten (Pfosten an jedem Punkt).
static func _rail(m: GGMesh, pts: Array, h: float, col := Color8(232, 200, 40)) -> void:
	var top := PackedVector3Array()
	for p: Vector3 in pts:
		top.append(p + Vector3(0, h, 0))
		m.capsule(p, p + Vector3(0, h, 0), 0.02, 0.02, col, 6, 1)
	m.tube(top, PackedFloat32Array([0.022]), PackedColorArray([col]), 6, true, true)


## Kettenlaufwerk (eine Seite): Rahmen, Rollen, Leitrad, Turas, Kette als umlaufendes Band (Schader-Streifen).
static func track_side(parent: Node3D, x: float, length: float, height: float, width: float, dark: Color, paint: Color) -> ShaderMaterial:
	var m := GGMesh.new()
	var r_end := height * 0.46
	var zf := -length * 0.5
	var zr := length * 0.5
	# Rahmen
	m.rounded_box(Vector3(x, height * 0.52, 0), Vector3(width * 0.55, height * 0.42, length * 0.86), 0.05, dark)
	# Laufrollen unten, Stützrollen oben
	var n := maxi(4, int(length / 0.55))
	for i in n:
		var z := lerpf(zf + r_end * 1.2, zr - r_end * 1.2, float(i) / float(n - 1))
		m.fcyl(Vector3(x, height * 0.17, z), Vector3.RIGHT, height * 0.13, width * 0.7, 10, STEEL)
	for i in 2:
		m.fcyl(Vector3(x, height * 0.86, lerpf(zf, zr, 0.33 + i * 0.34)), Vector3.RIGHT, height * 0.08, width * 0.45, 8, STEEL)
	# Leitrad vorne, Turas hinten mit Zähnen
	m.fcyl(Vector3(x, height * 0.5, zf + r_end), Vector3.RIGHT, r_end * 0.85, width * 0.72, 14, STEEL)
	m.fcyl(Vector3(x, height * 0.5, zr - r_end), Vector3.RIGHT, r_end * 0.82, width * 0.72, 14, dark)
	for i in 10:
		var a := TAU * i / 10.0
		m.fbox(Vector3(x, height * 0.5 + cos(a) * r_end * 0.9, zr - r_end + sin(a) * r_end * 0.9), Vector3(width * 0.3, 0.06, 0.06), STEEL,
			Basis(Vector3.RIGHT, a))
	m.fcyl(Vector3(x + signf(x) * width * 0.38, height * 0.5, zr - r_end), Vector3.RIGHT, r_end * 0.35, 0.08, 8, paint)
	_add(parent, m, GGArt.paint())
	# Kette: Band entlang der Umlaufbahn, UV.y = Weg in Metern
	var path := PackedVector3Array()
	var seg := 10
	path.append(Vector3(x, 0.0, zr - r_end))
	path.append(Vector3(x, 0.0, zf + r_end))
	for i in seg + 1:
		var a := PI * 0.5 + PI * float(i) / float(seg)
		path.append(Vector3(x, height * 0.5 - sin(a) * r_end * 1.08 + r_end * 0.0, zf + r_end + cos(a) * r_end * 1.08))
	path.append(Vector3(x, height * 0.98, zr - r_end))
	for i in seg + 1:
		var a := -PI * 0.5 + PI * float(i) / float(seg)
		path.append(Vector3(x, height * 0.5 - sin(a) * r_end * 1.08, zr - r_end + cos(a) * r_end * 1.08))
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	var acc := 0.0
	var c := Vector3(x, height * 0.5, 0)
	for i in path.size():
		if i > 0:
			acc += path[i].distance_to(path[i - 1])
		var out_dir := (path[i] - c)
		out_dir.x = 0.0
		out_dir = out_dir.normalized()
		for s: float in [-1.0, 1.0]:
			verts.append(path[i] + Vector3(s * width * 0.5, 0, 0) + out_dir * 0.035)
			uvs.append(Vector2((s + 1.0) * 0.5, acc))
			nrm.append(out_dir)
	for i in path.size() - 1:
		var a := i * 2
		idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var bm := ArrayMesh.new()
	bm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := GGArt.belt()
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.name = "Kette"
	parent.add_child(mi)
	# Seitenflächen der Kette (dunkel)
	var sm := GGMesh.new()
	for s: float in [-1.0, 1.0]:
		var xs := x + s * width * 0.5
		sm.fquad_out(Vector3(xs, 0.0, zf + r_end), Vector3(xs, 0.0, zr - r_end), Vector3(xs, 0.12, zr - r_end), Vector3(xs, 0.12, zf + r_end), Color8(26, 26, 28), Vector3(s, 0, 0))
	_add(parent, sm, GGArt.matte())
	return mat


# --- Kettenbagger ---------------------------------------------------------------------------------------------

static func build_excavator(v: GGExcavator) -> Dictionary:
	var d := v.def
	var paint: Color = GGDefs.PAINT["bagger"][0]
	var dark: Color = GGDefs.PAINT["bagger"][1]
	var root := _node(v, "Modell")
	var out := {"root": root}
	var gauge := float(d["track_gauge"])
	var tl := float(d["track_len"])
	var tw := float(d["track_w"])
	var th := float(d["track_h"])
	var s := float(d["l1"]) / 5.7                 # Größenmaßstab gegenüber dem 22-t-Bagger
	# Unterwagen
	var under := _node(root, "Unterwagen")
	var belts := []
	for side: float in [-1.0, 1.0]:
		belts.append(track_side(under, side * gauge * 0.5, tl, th, tw, dark, paint))
	out["belts"] = belts
	var um := GGMesh.new()
	um.rounded_box(Vector3(0, th * 0.7, 0), Vector3(gauge - tw * 0.3, th * 0.45, tl * 0.38), 0.08, dark)
	um.fcyl(Vector3(0, v.house_y - 0.08, 0), Vector3.UP, minf(gauge, tl) * 0.32, 0.16, 18, STEEL)
	if v.id == "b5":
		# Planierschild des Kompaktbaggers
		um.rounded_box(Vector3(0, 0.25, -tl * 0.5 - 0.25), Vector3(gauge + tw, 0.42, 0.12), 0.03, paint)
		for sx: float in [-1.0, 1.0]:
			um.capsule(Vector3(sx * gauge * 0.3, 0.28, -tl * 0.5 - 0.2), Vector3(sx * gauge * 0.2, th * 0.6, -tl * 0.3), 0.05, 0.05, dark, 6, 1)
	_add(under, um, GGArt.paint())
	# Oberwagen
	var house := _node(root, "Oberwagen", Vector3(0, v.house_y, 0))
	out["house"] = house
	var hs: Vector3 = d["house"]
	var hm := GGMesh.new()
	var hx := hs.x * 0.5
	var hz := hs.z * 0.5
	hm.rounded_box(Vector3(0, 0.08, 0), Vector3(hs.x, 0.16, hs.z), 0.04, dark)
	# Gegengewicht hinten (abgerundet), Motorhaube rechts hinten, Werkzeugkasten rechts vorne
	var cw_d := hs.z * 0.28
	hm.rounded_box(Vector3(0, hs.y * 0.42, hz - cw_d * 0.5), Vector3(hs.x, hs.y * 0.7, cw_d), cw_d * 0.45, paint)
	hm.rounded_box(Vector3(0, hs.y * 0.42, hz - cw_d * 0.12), Vector3(hs.x * 0.86, hs.y * 0.12, cw_d * 0.4), 0.03, dark)
	hm.rounded_box(Vector3(hx * 0.32, hs.y * 0.55, hz * 0.18), Vector3(hs.x * 0.62, hs.y * 0.62, hs.z * 0.36), 0.08, paint)
	for i in 6:
		hm.fbox(Vector3(hx * 0.32 - hs.x * 0.22 + i * hs.x * 0.088, hs.y * 0.87, hz * 0.18), Vector3(hs.x * 0.05, 0.02, hs.z * 0.26), dark)
	var cab: Vector3 = d["cab"]
	var cab_x := -hx + cab.x * 0.5 + 0.04
	var cab_z := -hz + cab.z * 0.5 + 0.06
	hm.rounded_box(Vector3(hx * 0.55, hs.y * 0.3, -hz * 0.45), Vector3(hs.x * 0.36, hs.y * 0.45, hs.z * 0.38), 0.05, paint)
	hm.rounded_box(Vector3(hx * 0.55, hs.y * 0.3, -hz * 0.45 - hs.z * 0.191), Vector3(hs.x * 0.3, hs.y * 0.3, 0.02), 0.01, dark)
	# Auspuff, Geländer, Leuchten
	hm.fcyl(Vector3(hx * 0.6, hs.y * 0.95, hz * 0.3), Vector3.UP, 0.05 * maxf(s, 0.6), 0.35 * maxf(s, 0.6), 10, Color8(60, 60, 60))
	_rail(hm, [Vector3(hx * 0.05, hs.y * 0.86, -hz * 0.05), Vector3(hx * 0.6, hs.y * 0.86, -hz * 0.05), Vector3(hx * 0.92, hs.y * 0.86, hz * 0.35)], 0.5 * maxf(s, 0.7))
	_lights(hm, Vector3(hx * 0.55, hs.y * 0.62, -hz * 0.64), Vector3(0, 0, -1), 0.12 * maxf(s, 0.7))
	_lights(hm, Vector3(0, hs.y * 0.6, hz + 0.02), Vector3(0, 0, 1), 0.09, GLOW_RED)
	# Lagerbock des Auslegers
	var bp: Vector3 = v.boom_pivot
	hm.rounded_box(Vector3(bp.x, bp.y * 0.55, bp.z + 0.15 * s), Vector3(0.55 * s, bp.y * 1.1, 0.75 * s), 0.06, dark)
	_add(house, hm, GGArt.paint())
	out["cab"] = GGCab.build(_node(house, "Kabine", Vector3(cab_x, 0.16, cab_z)), cab, "bagger", paint)
	# Ausleger (Bananenform), Stiel, Löffel
	var l1 := v.l1
	var l2 := v.l2
	var l3 := v.l3
	var boom := _node(house, "Ausleger", bp)
	out["boom"] = boom
	var bw := 0.42 * s + 0.08
	var bm := GGMesh.new()
	var prof := PackedVector2Array([Vector2(-0.12, -0.12), Vector2(0.45, 0.06), Vector2(1.04, -0.04), Vector2(1.04, 0.06), Vector2(0.45, 0.26), Vector2(-0.12, 0.11)])
	var poly := PackedVector2Array()
	for p in prof:
		poly.append(Vector2(p.x * l1, p.y * l1 * 0.62))
	bm.extrude(poly, bw, paint, Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3.ZERO), paint, true)
	bm.fcyl(Vector3.ZERO, Vector3.RIGHT, bw * 0.45, bw * 1.25, 12, STEEL)
	bm.fcyl(Vector3(0, 0, -l1), Vector3.RIGHT, bw * 0.4, bw * 1.15, 12, STEEL)
	# Schläuche auf dem Ausleger
	var hose := PackedVector3Array([Vector3(0.0, 0.14 * l1 * 0.62, 0.0), Vector3(0.0, 0.27 * l1 * 0.62, -0.45 * l1), Vector3(0.0, 0.1 * l1 * 0.62, -0.98 * l1)])
	for hx2: float in [-0.06, 0.06]:
		var hp := PackedVector3Array()
		for p in hose:
			hp.append(p + Vector3(hx2 * s, 0.02, 0))
		bm.tube(hp, PackedFloat32Array([0.025 * maxf(s, 0.7)]), PackedColorArray([HOSE]), 6, true, true)
	_lights(bm, Vector3(-bw * 0.6, 0.18 * l1 * 0.62, -0.42 * l1), Vector3(0, 0.3, -1).normalized(), 0.1 * maxf(s, 0.7))
	_add(boom, bm, GGArt.paint())
	var stick := _node(boom, "Stiel", Vector3(0, 0, -l1))
	out["stick"] = stick
	var sm := GGMesh.new()
	var sw := bw * 0.82
	var sp := PackedVector2Array([Vector2(-0.3 * l2, -0.06 * l2), Vector2(1.0 * l2, -0.07 * l2), Vector2(1.03 * l2, 0.05 * l2),
		Vector2(0.2 * l2, 0.13 * l2), Vector2(-0.32 * l2, 0.2 * l2)])
	sm.extrude(sp, sw, paint, Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3.ZERO), paint, true)
	sm.fcyl(Vector3(0, 0, -l2), Vector3.RIGHT, sw * 0.42, sw * 1.2, 12, STEEL)
	_add(stick, sm, GGArt.paint())
	var bucket := _node(stick, "Loeffel", Vector3(0, 0, -l2))
	out["bucket"] = bucket
	var buck := GGMesh.new()
	var bwid := v.bucket_w
	# Schale: Profil in der Ebene (−z entlang zur Spitze, +y Rücken), Öffnung nach −y
	var shell := PackedVector2Array([Vector2(0.02, 0.06), Vector2(0.16, 0.38), Vector2(0.42, 0.56), Vector2(0.72, 0.5), Vector2(0.92, 0.26), Vector2(1.0, 0.0),
		Vector2(0.93, -0.02), Vector2(0.84, 0.18), Vector2(0.66, 0.37), Vector2(0.42, 0.42), Vector2(0.2, 0.28), Vector2(0.1, 0.04)])
	var shp := PackedVector2Array()
	for p in shell:
		shp.append(Vector2(p.x * l3, p.y * l3))
	buck.extrude(shp, bwid * 0.98, Color8(64, 62, 58), Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3.ZERO), dark, true)
	# Seitenbleche
	for sx: float in [-1.0, 1.0]:
		var side_poly := PackedVector2Array()
		for p in [Vector2(0.0, 0.0), Vector2(0.16, 0.4), Vector2(0.42, 0.58), Vector2(0.74, 0.52), Vector2(0.95, 0.27), Vector2(1.0, 0.0), Vector2(0.5, -0.12)]:
			side_poly.append(Vector2(p.x * l3, p.y * l3))
		buck.extrude(side_poly, 0.03, paint, Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(sx * bwid * 0.5, 0, 0)), paint)
	# Zähne
	var nt := maxi(3, int(bwid / 0.25))
	for i in nt:
		var xx := lerpf(-bwid * 0.42, bwid * 0.42, float(i) / float(nt - 1))
		buck.fcone(Vector3(xx, -0.01 * l3, -0.97 * l3), Vector3(0, -0.15, -1).normalized(), 0.05 * l3, 0.01, 0.2 * l3, 5, STEEL)
	buck.fcyl(Vector3.ZERO, Vector3.RIGHT, 0.07 * l3, bwid * 0.6, 10, STEEL)
	# Gestänge (H-/I-Lasche) angedeutet
	for sx: float in [-1.0, 1.0]:
		buck.capsule(Vector3(sx * bwid * 0.25, 0.02, 0.0), Vector3(sx * bwid * 0.25, 0.35 * l3, 0.06 * l3), 0.035 * l3 + 0.01, 0.035 * l3 + 0.01, dark, 6, 1)
	_add(bucket, buck, GGArt.paint())
	# Inhalt des Löffels (Haufen in der Öffnung, wird mit der Füllung skaliert)
	var fill_node := _node(bucket, "Inhalt", Vector3(0, -0.05 * l3, -0.5 * l3))
	var fm := GGMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	fm.fblob(Vector3.ZERO, Vector3(bwid * 0.46, 0.3 * l3, 0.36 * l3), Color8(180, 145, 85), rng, 0.18, Color(0, 0, 0, 0), true)
	var fmi := _add(fill_node, fm, GGArt.lit(0.95, 0.1, true), false)
	out["fill"] = fill_node
	out["fill_mi"] = fmi
	fill_node.visible = false
	# Zylinder: Ausleger (zwei), Stiel, Löffel
	var cr := 0.09 * s + 0.02
	out["cyl_boom"] = [cylinder(house, cr, l1 * 0.36, l1 * 0.34, paint), cylinder(house, cr, l1 * 0.36, l1 * 0.34, paint)]
	out["cyl_stick"] = cylinder(boom, cr, l1 * 0.33, l1 * 0.3, paint)
	out["cyl_bucket"] = cylinder(stick, cr * 0.85, l2 * 0.5, l2 * 0.45, paint)
	update_excavator(v, 0.0)
	return out


static func update_excavator(v: GGExcavator, dt: float) -> void:
	var a := v.art
	if a.is_empty():
		return
	(a["house"] as Node3D).rotation = Vector3(0, v.swing, 0)
	(a["boom"] as Node3D).rotation = Vector3(v.q[0], 0, 0)
	(a["stick"] as Node3D).rotation = Vector3(v.q[1], 0, 0)
	(a["bucket"] as Node3D).rotation = Vector3(v.q[2], 0, 0)
	var l1 := v.l1
	var l2 := v.l2
	var l3 := v.l3
	var bp: Vector3 = v.boom_pivot
	var s := l1 / 5.7
	# Auslegerzylinder: Rohr am Oberwagen unter dem Lager, Stange am Ausleger unten
	var boom_xf := Transform3D(Basis(Vector3.RIGHT, v.q[0]), bp)
	var cb: Array = a["cyl_boom"]
	for i in 2:
		var sx := (-0.22 if i == 0 else 0.22) * s
		var base := bp + Vector3(sx, -0.62 * s - 0.1, -0.42 * s - 0.05)
		var tip := boom_xf * Vector3(sx, -0.02 * l1, -0.46 * l1)
		place_cyl(cb[i], base, tip)
	# Stielzylinder: auf dem Ausleger oben, zum Hebel des Stiels hinter dem Lager
	var stick_xf := Transform3D(Basis.IDENTITY, Vector3(0, 0, -l1)) * Transform3D(Basis(Vector3.RIGHT, v.q[1]), Vector3.ZERO)
	place_cyl(a["cyl_stick"], Vector3(0, 0.25 * l1 * 0.62, -0.45 * l1), stick_xf * Vector3(0, 0.19 * l2, 0.3 * l2))
	# Löffelzylinder: am Stiel oben, zum Gestänge am Löffel
	var buck_xf := Transform3D(Basis.IDENTITY, Vector3(0, 0, -l2)) * Transform3D(Basis(Vector3.RIGHT, v.q[2]), Vector3.ZERO)
	place_cyl(a["cyl_bucket"], Vector3(0, 0.16 * l2, 0.1 * l2), buck_xf * Vector3(0, 0.33 * l3, 0.08 * l3))
	# Inhalt
	var f := v.fill()
	var fn := a["fill"] as Node3D
	fn.visible = f > 0.03
	if fn.visible:
		var sc := clampf(pow(f, 0.6), 0.15, 1.15)
		fn.scale = Vector3(1.0, sc, maxf(sc, 0.5))
	# Kette, Führerhaus
	var belts: Array = a["belts"]
	for i in 2:
		(belts[i] as ShaderMaterial).set_shader_parameter("offset", v.track_spin[i])
	GGCab.animate(a["cab"], v.in_lx, v.in_ly, v.in_rx, v.in_ry, 0.0, v.engine_rpm / 2400.0, v.pressure,
		v.belt_cmd[0] / float(v.def["track_speed"]), v.belt_cmd[1] / float(v.def["track_speed"]), Time.get_ticks_msec() * 0.001)


# --- Muldenkipper -----------------------------------------------------------------------------------------------

static func build_truck(v: GGTruck) -> Dictionary:
	var d := v.def
	var paint: Color = GGDefs.PAINT["kipper"][0]
	var dark: Color = GGDefs.PAINT["kipper"][1]
	var root := _node(v, "Modell")
	var out := {"root": root}
	var r := float(d["wheel_r"])
	var tw := float(d["track"])
	var axles: Array = d["axles"]
	var knick := str(d["steer_mode"]) == "knick"
	var hz := float(d.get("hinge_z", 0.0))
	var front := _node(root, "Vorderwagen")
	out["front"] = front
	var rear := root
	var bed_def: Dictionary = d["bed"]
	var bs: Vector3 = bed_def["size"]
	var bc: Vector3 = bed_def["pos"]
	var cab: Vector3 = d["cab"]
	var cz := float(d["cab_z"])
	var front_parent := front if knick else root
	# Fahrgestell
	var fm := GGMesh.new()
	var rm := GGMesh.new()
	var z0 := float(axles[0])
	var z1 := float(axles[axles.size() - 1])
	if v.id == "d3":
		# Hinterwagen: Motor, Fahrerplatz; Vorderwagen: Mulde
		rm.rounded_box(Vector3(0, r * 0.95, (hz + z1) * 0.5 + 0.2), Vector3(tw * 0.62, r * 0.75, z1 - hz + 0.9), 0.08, paint)
		rm.rounded_box(Vector3(0, r * 1.45, z1 + 0.25), Vector3(tw * 0.55, r * 0.55, 0.9), 0.1, paint)
		for i in 5:
			rm.fbox(Vector3(0, r * 1.73, z1 - 0.05 + i * 0.13), Vector3(tw * 0.42, 0.015, 0.06), dark)
		fm.rounded_box(Vector3(0, r * 0.8, (z0 + hz) * 0.5), Vector3(tw * 0.55, r * 0.55, hz - z0 + 0.6), 0.06, dark)
	elif v.id == "k25":
		# Vorderwagen: Motorhaube, Kühlergrill, Führerhaus; Hinterwagen: Rahmen und Tandemachse
		fm.rounded_box(Vector3(0, r * 1.25, z0 - 0.7), Vector3(tw * 0.95, r * 1.05, 2.0), 0.12, paint)
		fm.rounded_box(Vector3(0, r * 1.25, z0 - 1.71), Vector3(tw * 0.7, r * 0.75, 0.04), 0.02, dark)
		for i in 6:
			fm.fbox(Vector3(0, r * 0.95 + i * r * 0.11, z0 - 1.74), Vector3(tw * 0.62, 0.025, 0.02), Color8(80, 80, 80))
		fm.rounded_box(Vector3(0, r * 0.75, (z0 + hz) * 0.5), Vector3(tw * 0.5, r * 0.5, hz - z0 + 0.8), 0.05, dark)
		_lights(fm, Vector3(-tw * 0.36, r * 1.45, z0 - 1.73), Vector3(0, 0, -1), 0.16)
		_lights(fm, Vector3(tw * 0.36, r * 1.45, z0 - 1.73), Vector3(0, 0, -1), 0.16)
		rm.rounded_box(Vector3(0, r * 0.8, (hz + z1) * 0.5 + 0.2), Vector3(tw * 0.5, r * 0.55, z1 - hz + 1.0), 0.05, dark)
		for zz: float in [float(axles[1]), z1]:
			rm.rounded_box(Vector3(0, r * 0.62, zz), Vector3(tw * 0.85, r * 0.3, 0.35), 0.04, dark)
		rm.capsule(Vector3(0, r * 0.75, float(axles[1])), Vector3(0, r * 0.75, z1), 0.12, 0.12, STEEL, 8, 1)
	else:
		# Starrer Kipper: Rahmen, Kühler vorne, Oberdeck mit Führerhaus links, Leiter
		rm.rounded_box(Vector3(0, r * 0.95, (z0 + z1) * 0.5), Vector3(tw * 0.45, r * 0.6, z1 - z0 + 2.2), 0.06, dark)
		rm.rounded_box(Vector3(0, r * 1.5, z0 - 0.55), Vector3(tw * 0.62, r * 1.25, 1.6), 0.1, paint)
		rm.rounded_box(Vector3(0, r * 1.45, z0 - 1.36), Vector3(tw * 0.5, r * 1.0, 0.04), 0.02, dark)
		for i in 8:
			rm.fbox(Vector3(0, r * 1.0 + i * r * 0.13, z0 - 1.39), Vector3(tw * 0.44, 0.03, 0.02), Color8(90, 90, 90))
		rm.rounded_box(Vector3(0, r * 2.08, z0 - 0.5), Vector3(tw + 1.0, 0.1, 2.2), 0.03, Color8(70, 70, 72))
		_rail(rm, [Vector3(-tw * 0.5 - 0.45, r * 2.12, z0 - 1.55), Vector3(tw * 0.5 + 0.45, r * 2.12, z0 - 1.55)], 0.9)
		for i in 6:
			rm.fbox(Vector3(tw * 0.15 + i * 0.12, r * 2.0 - i * 0.28, z0 - 1.55), Vector3(0.5, 0.03, 0.18), STEEL)
		_lights(rm, Vector3(-tw * 0.3, r * 1.95, z0 - 1.58), Vector3(0, 0, -1), 0.2)
		_lights(rm, Vector3(tw * 0.3, r * 1.95, z0 - 1.58), Vector3(0, 0, -1), 0.2)
	_lights(rm, Vector3(-tw * 0.35, r * 1.2, z1 + r * 0.9), Vector3(0, 0, 1), 0.12, GLOW_RED)
	_lights(rm, Vector3(tw * 0.35, r * 1.2, z1 + r * 0.9), Vector3(0, 0, 1), 0.12, GLOW_RED)
	_add(rear, rm, GGArt.paint())
	_add(front_parent, fm, GGArt.paint())
	# Führerhaus
	var cab_parent := front_parent if v.id == "k25" else rear
	var cab_x := -tw * 0.5 + cab.x * 0.5 + 0.15 if v.id == "m60" else 0.0
	var cab_y := r * 1.35 if v.id != "m60" else r * 2.12
	if v.id == "k25":
		cab_y = r * 1.8
	out["cab"] = GGCab.build(_node(cab_parent, "Kabine", Vector3(cab_x, cab_y, cz)), cab, "kipper", paint)
	# Mulde (Drehpunkt am Scharnier)
	var hinge: Vector3 = bed_def["hinge"]
	var bed_parent := front if (knick and v.tip_dir < 0) else root
	var bed := _node(bed_parent, "Mulde", hinge)
	out["bed"] = bed
	var bm := GGMesh.new()
	var lc := bc - hinge
	var bw := bs.x
	var bl := bs.z
	var bh := bs.y
	var th := 0.07
	var floor_y := lc.y
	# Boden, Seiten (nach außen leicht geneigt), Stirnwand (mit Schutzdach beim starren Kipper)
	bm.rounded_box(lc + Vector3(0, -th * 0.5, 0), Vector3(bw + th * 2, th, bl + th), 0.02, paint)
	for sx: float in [-1.0, 1.0]:
		bm.rounded_box(lc + Vector3(sx * (bw * 0.5 + th * 0.5), bh * 0.5, 0), Vector3(th, bh, bl), 0.02, paint)
		for i in 4:
			bm.fbox(lc + Vector3(sx * (bw * 0.5 + th + 0.03), bh * 0.5, -bl * 0.375 + i * bl * 0.25), Vector3(0.06, bh * 0.95, 0.1), GGMesh.shade(paint, 0.85))
		bm.capsule(lc + Vector3(sx * (bw * 0.5 + th), bh, -bl * 0.5), lc + Vector3(sx * (bw * 0.5 + th), bh, bl * 0.5), 0.05, 0.05, GGMesh.shade(paint, 0.9), 6, 1)
	var front_wall_z := lc.z - bl * 0.5 * v.tip_dir
	bm.rounded_box(Vector3(lc.x, floor_y + bh * 0.62, front_wall_z - th * 0.5 * v.tip_dir), Vector3(bw + th * 2, bh * 1.25, th), 0.02, paint)
	var tail_z := lc.z + bl * 0.5 * v.tip_dir
	bm.rounded_box(Vector3(lc.x, floor_y + bh * 0.2, tail_z), Vector3(bw + th * 2, bh * 0.4, th), 0.02, paint)
	if v.id == "m60":
		bm.rounded_box(Vector3(lc.x, floor_y + bh * 1.3, front_wall_z - 1.2), Vector3(bw + 0.3, 0.12, 2.6), 0.03, paint)
	if v.id == "d3":
		bm.rounded_box(Vector3(lc.x, floor_y + bh * 0.95, front_wall_z), Vector3(bw * 0.9, 0.08, 0.06), 0.02, dark)
	_add(bed, bm, GGArt.paint())
	var heap_mi := MeshInstance3D.new()
	heap_mi.name = "Ladung"
	heap_mi.mesh = ArrayMesh.new()
	heap_mi.material_override = GGArt.lit(0.95, 0.12, true)
	heap_mi.position = lc
	heap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bed.add_child(heap_mi)
	out["heap"] = heap_mi
	# Kippzylinder
	var cyl_parent := bed_parent
	out["cyl_bed"] = cylinder(cyl_parent, 0.09 * r + 0.03, absf(lc.z) * 0.4 + 0.6, absf(lc.z) * 0.38 + 0.6, paint)
	# Räder
	var wheels := []
	for wh in v.wheels:
		var on_front := knick and wh.steer_sign > 0.0
		var pivot := _node(front if on_front else root, "Rad")
		var spin := _node(pivot, "Drehung")
		var mi := MeshInstance3D.new()
		mi.mesh = tire_mesh(wh.radius, wh.width, paint if v.id != "m60" else RIM_DARK)
		mi.material_override = GGArt.lit(0.85, 0.2)
		spin.add_child(mi)
		wheels.append(pivot)
	out["wheels"] = wheels
	update_truck(v, 0.0, true)
	return out


static func update_truck(v: GGTruck, _dt: float, mesh: bool) -> void:
	var a := v.art
	if a.is_empty():
		return
	var d := v.def
	var knick := str(d["steer_mode"]) == "knick"
	var hz := float(d.get("hinge_z", 0.0))
	var front := a["front"] as Node3D
	if knick:
		front.transform = Transform3D(Basis(Vector3.UP, v.steer_angle), Vector3(0, 0, hz)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -hz))
	var wheels: Array = a["wheels"]
	for i in wheels.size():
		var wh := v.wheels[i]
		var pv := wheels[i] as Node3D
		var on_front := knick and wh.steer_sign > 0.0
		var p := wh.pos0 if on_front else wh.pos
		pv.position = p + Vector3(0, (wh.x - wh.down) if wh.contact else -wh.down * 0.4, 0)
		pv.rotation = Vector3(0, 0 if on_front or knick else wh.steer, 0)
		(pv.get_child(0) as Node3D).rotation = Vector3(-wh.angle, 0, 0)
	var bed := a["bed"] as Node3D
	bed.rotation = Vector3(v.bed_angle * float(v.tip_dir), 0, 0)
	# Kippzylinder: vom Rahmen unter der Mulde zum Muldenboden vorne
	var bd: Dictionary = d["bed"]
	var hinge: Vector3 = bd["hinge"]
	var bc: Vector3 = bd["pos"]
	var lc := bc - hinge
	var bed_xf := Transform3D(Basis(Vector3.RIGHT, v.bed_angle * float(v.tip_dir)), hinge)
	var base := Vector3(0, hinge.y - 0.45, hinge.z - lc.z * 0.15 * -1.0 + (lc.z * 0.55))
	place_cyl(a["cyl_bed"], base, bed_xf * Vector3(0, lc.y - 0.1, lc.z * 0.85))
	if mesh:
		v.heap.build_mesh((a["heap"] as MeshInstance3D).mesh)
	GGCab.animate(a["cab"], 0, 0, 0, 0, v.steer_angle, v.engine_rpm / float(d["engine"]["max"]), absf(v.speed_long) / (float(d["top_kmh"]) / 3.6),
		0, 0, Time.get_ticks_msec() * 0.001)


# --- Radlader ------------------------------------------------------------------------------------------------------

static func build_loader(v: GGLoader) -> Dictionary:
	var d := v.def
	var paint: Color = GGDefs.PAINT["lader"][0]
	var dark: Color = GGDefs.PAINT["lader"][1]
	var root := _node(v, "Modell")
	var out := {"root": root}
	var r := float(d["wheel_r"])
	var tw := float(d["track"])
	var axles: Array = d["axles"]
	var s := r / 0.78
	var front := _node(root, "Vorderwagen")
	out["front"] = front
	# Hinterwagen: Motorhaube, Gegengewicht, Kotflügel
	var rm := GGMesh.new()
	var z1 := float(axles[1])
	rm.rounded_box(Vector3(0, r * 1.05, z1 * 0.45), Vector3(tw * 0.6, r * 0.8, z1 + r * 1.2), 0.06, dark)
	rm.rounded_box(Vector3(0, r * 1.55, z1 + r * 0.3), Vector3(tw * 0.78, r * 0.85, r * 2.1), 0.15 * s, paint)
	for i in 7:
		rm.fbox(Vector3(0, r * 1.99, z1 - r * 0.5 + i * r * 0.22), Vector3(tw * 0.55, 0.02, r * 0.11), dark)
	rm.rounded_box(Vector3(0, r * 1.05, z1 + r * 1.35), Vector3(tw * 0.85, r * 0.9, r * 0.5), 0.12 * s, paint)
	rm.fcyl(Vector3(tw * 0.25, r * 2.05, z1 + r * 0.2), Vector3.UP, 0.05 * s, 0.4 * s, 10, Color8(60, 60, 60))
	for sx: float in [-1.0, 1.0]:
		rm.rounded_box(Vector3(sx * tw * 0.5, r * 1.45, z1), Vector3(float(d["wheel_w"]) + 0.15, 0.06, r * 1.4), 0.03, dark)
	_lights(rm, Vector3(-tw * 0.32, r * 1.05, z1 + r * 1.61), Vector3(0, 0, 1), 0.1, GLOW_RED)
	_lights(rm, Vector3(tw * 0.32, r * 1.05, z1 + r * 1.61), Vector3(0, 0, 1), 0.1, GLOW_RED)
	_add(root, rm, GGArt.paint())
	var cab: Vector3 = d["cab"]
	out["cab"] = GGCab.build(_node(root, "Kabine", Vector3(0, r * 1.45, float(d["cab_z"]))), cab, "lader", paint)
	# Vorderwagen: Rahmen, Kotflügel, Lagerbock
	var fm := GGMesh.new()
	var z0 := float(axles[0])
	fm.rounded_box(Vector3(0, r * 1.0, z0 * 0.55), Vector3(tw * 0.55, r * 0.8, absf(z0) + r * 0.8), 0.06, dark)
	for sx: float in [-1.0, 1.0]:
		fm.rounded_box(Vector3(sx * tw * 0.5, r * 1.45, z0), Vector3(float(d["wheel_w"]) + 0.15, 0.06, r * 1.3), 0.03, dark)
	var ap: Vector3 = v.arm_pivot
	fm.rounded_box(Vector3(0, ap.y * 0.75, ap.z), Vector3(tw * 0.5, ap.y * 0.8, 0.5 * s), 0.05, paint)
	_lights(fm, Vector3(-tw * 0.32, r * 1.75, ap.z - 0.28), Vector3(0, 0, -1), 0.12)
	_lights(fm, Vector3(tw * 0.32, r * 1.75, ap.z - 0.28), Vector3(0, 0, -1), 0.12)
	_add(front, fm, GGArt.paint())
	# Hubgerüst
	var arm := _node(front, "Hubgeruest", ap)
	out["arm"] = arm
	var am := GGMesh.new()
	var al := v.arm_len
	for sx: float in [-1.0, 1.0]:
		var poly := PackedVector2Array([Vector2(-0.12 * al, -0.07 * al), Vector2(0.55 * al, -0.12 * al), Vector2(1.03 * al, -0.03 * al),
			Vector2(1.03 * al, 0.06 * al), Vector2(0.5 * al, 0.02 * al), Vector2(-0.12 * al, 0.08 * al)])
		am.extrude(poly, 0.14 * s + 0.04, paint, Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(sx * tw * 0.36, 0, 0)), paint, true)
	am.capsule(Vector3(-tw * 0.36, -0.06 * al, -0.6 * al), Vector3(tw * 0.36, -0.06 * al, -0.6 * al), 0.08 * s, 0.08 * s, paint, 8, 1)
	am.fcyl(Vector3.ZERO, Vector3.RIGHT, 0.08 * s, tw * 0.85, 10, STEEL)
	_add(arm, am, GGArt.paint())
	var bucket := _node(arm, "Schaufel", Vector3(0, 0, -al))
	out["bucket"] = bucket
	var bk := GGMesh.new()
	var bw := v.bucket_w
	var bd := v.bucket_d
	# Profil: Boden nach vorne (−z), Rücken nach oben gebogen
	var prof := PackedVector2Array([Vector2(-0.15 * bd, 0.05 * bd), Vector2(-0.05 * bd, -0.18 * bd), Vector2(0.4 * bd, -0.22 * bd), Vector2(1.0 * bd, -0.2 * bd),
		Vector2(1.02 * bd, -0.14 * bd), Vector2(0.45 * bd, -0.15 * bd), Vector2(0.05 * bd, -0.08 * bd), Vector2(-0.05 * bd, 0.55 * bd), Vector2(0.05 * bd, 0.95 * bd),
		Vector2(-0.08 * bd, 0.98 * bd), Vector2(-0.18 * bd, 0.55 * bd)])
	bk.extrude(prof, bw, Color8(70, 68, 64), Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3.ZERO), paint, true)
	for sx: float in [-1.0, 1.0]:
		var sp := PackedVector2Array([Vector2(-0.15 * bd, -0.2 * bd), Vector2(1.0 * bd, -0.2 * bd), Vector2(0.55 * bd, 0.4 * bd), Vector2(0.0, 0.95 * bd), Vector2(-0.15 * bd, 0.9 * bd)])
		bk.extrude(sp, 0.04, paint, Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(sx * bw * 0.5, 0, 0)), paint)
	bk.rounded_box(Vector3(0, -0.2 * bd, -1.0 * bd), Vector3(bw * 1.01, 0.04, 0.1), 0.01, STEEL)
	_add(bucket, bk, GGArt.paint())
	var fill_node := _node(bucket, "Inhalt", Vector3(0, -0.05 * bd, -0.5 * bd))
	var fl := GGMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	fl.fblob(Vector3.ZERO, Vector3(bw * 0.47, 0.32 * bd, 0.45 * bd), Color8(180, 145, 85), rng, 0.15, Color(0, 0, 0, 0), true)
	_add(fill_node, fl, GGArt.lit(0.95, 0.1, true), false)
	fill_node.visible = false
	out["fill"] = fill_node
	out["cyl_lift"] = [cylinder(front, 0.08 * s + 0.02, al * 0.4, al * 0.38, paint), cylinder(front, 0.08 * s + 0.02, al * 0.4, al * 0.38, paint)]
	out["cyl_tilt"] = cylinder(front, 0.09 * s + 0.02, al * 0.45, al * 0.42, paint)
	var wheels := []
	for wh in v.wheels:
		var on_front := wh.steer_sign > 0.0
		var pivot := _node(front if on_front else root, "Rad")
		var spin := _node(pivot, "Drehung")
		var mi := MeshInstance3D.new()
		mi.mesh = tire_mesh(wh.radius, wh.width, paint)
		mi.material_override = GGArt.lit(0.85, 0.2)
		spin.add_child(mi)
		wheels.append(pivot)
	out["wheels"] = wheels
	update_loader(v, 0.0)
	return out


static func update_loader(v: GGLoader, _dt: float) -> void:
	var a := v.art
	if a.is_empty():
		return
	(a["front"] as Node3D).transform = v.front_xf()
	(a["arm"] as Node3D).rotation = Vector3(v.arm, 0, 0)
	var fa := v.tilt - v.arm * 0.15
	(a["bucket"] as Node3D).rotation = Vector3(fa - v.arm, 0, 0)
	var ap: Vector3 = v.arm_pivot
	var al := v.arm_len
	var arm_xf := Transform3D(Basis(Vector3.RIGHT, v.arm), ap)
	var tw := float(v.def["track"])
	var cl: Array = a["cyl_lift"]
	for i in 2:
		var sx := (-0.3 if i == 0 else 0.3) * tw
		place_cyl(cl[i], Vector3(sx, ap.y * 0.45, ap.z + 0.2), arm_xf * Vector3(sx, -0.1 * al, -0.42 * al))
	var bk_xf := arm_xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, -al)) * Transform3D(Basis(Vector3.RIGHT, fa - v.arm), Vector3.ZERO)
	place_cyl(a["cyl_tilt"], Vector3(0, ap.y * 1.18, ap.z - 0.05), bk_xf * Vector3(0, 0.6 * v.bucket_d, 0.05))
	var f := v.fill()
	var fn := a["fill"] as Node3D
	fn.visible = f > 0.03
	if fn.visible:
		var sc := clampf(pow(f, 0.6), 0.15, 1.15)
		fn.scale = Vector3(1.0, sc, maxf(sc, 0.5))
	var wheels: Array = a["wheels"]
	for i in wheels.size():
		var wh := v.wheels[i]
		var pv := wheels[i] as Node3D
		pv.position = (wh.pos0 if wh.steer_sign > 0.0 else wh.pos) + Vector3(0, (wh.x - wh.down) if wh.contact else -wh.down * 0.4, 0)
		(pv.get_child(0) as Node3D).rotation = Vector3(-wh.angle, 0, 0)
	GGCab.animate(a["cab"], 0, 0, v.in_rx, v.in_ry, v.steer_angle, v.engine_rpm / float(v.def["engine"]["max"]), v.pressure,
		0, 0, Time.get_ticks_msec() * 0.001)


# --- Planierraupe ----------------------------------------------------------------------------------------------------

static func build_dozer(v: GGDozer) -> Dictionary:
	var d := v.def
	var paint: Color = GGDefs.PAINT["raupe"][0]
	var dark: Color = GGDefs.PAINT["raupe"][1]
	var root := _node(v, "Modell")
	var out := {"root": root}
	var gauge := float(d["track_gauge"])
	var tl := float(d["track_len"])
	var tw := float(d["track_w"])
	var th := float(d["track_h"])
	var s := float(d["blade_w"]) / 3.6
	var belts := []
	for side: float in [-1.0, 1.0]:
		belts.append(track_side(root, side * gauge * 0.5, tl, th, tw, dark, paint))
	out["belts"] = belts
	var body: Vector3 = d["body"]
	var by := float(d["body_y"])
	var bm := GGMesh.new()
	bm.rounded_box(Vector3(0, by * 0.85, 0), Vector3(gauge - tw * 0.4, by * 0.6, tl * 0.75), 0.06, dark)
	# Motorhaube vorne, Kühlergrill, Rumpf hinten
	bm.rounded_box(Vector3(0, by + body.y * 0.45, -body.z * 0.18), Vector3(body.x * 0.8, body.y * 0.9, body.z * 0.62), 0.1 * s, paint)
	for i in 6:
		bm.fbox(Vector3(0, by + body.y * 0.91, -body.z * 0.42 + i * body.z * 0.09), Vector3(body.x * 0.6, 0.02, body.z * 0.04), dark)
	bm.rounded_box(Vector3(0, by + body.y * 0.42, -body.z * 0.49), Vector3(body.x * 0.66, body.y * 0.7, 0.04), 0.02, dark)
	for i in 6:
		bm.fbox(Vector3(0, by + body.y * 0.15 + i * body.y * 0.1, -body.z * 0.5), Vector3(body.x * 0.6, 0.02, 0.03), Color8(80, 80, 80))
	bm.rounded_box(Vector3(0, by + body.y * 0.5, body.z * 0.34), Vector3(body.x, body.y, body.z * 0.32), 0.1 * s, paint)
	bm.fcyl(Vector3(body.x * 0.25, by + body.y * 1.05, -body.z * 0.25), Vector3.UP, 0.06 * s + 0.02, 0.5 * s, 10, Color8(60, 60, 60))
	_lights(bm, Vector3(-body.x * 0.3, by + body.y * 0.85, -body.z * 0.5), Vector3(0, 0, -1), 0.12)
	_lights(bm, Vector3(body.x * 0.3, by + body.y * 0.85, -body.z * 0.5), Vector3(0, 0, -1), 0.12)
	if v.id == "r45":
		# Aufreißer hinten
		bm.rounded_box(Vector3(0, th * 0.9, tl * 0.5 + 0.5), Vector3(gauge * 0.7, 0.3, 0.4), 0.05, dark)
		bm.capsule(Vector3(0, th * 1.0, tl * 0.5 + 0.7), Vector3(0, -0.2, tl * 0.5 + 0.95), 0.12, 0.08, dark, 8, 1)
	_add(root, bm, GGArt.paint())
	var cab: Vector3 = d["cab"]
	out["cab"] = GGCab.build(_node(root, "Kabine", Vector3(0, by + body.y, float(d["cab_z"]))), cab, "raupe", paint)
	# Schild mit Schubrahmen
	var blade := _node(root, "Schild", Vector3(0, v.blade_y, v.blade_z))
	out["blade"] = blade
	var sm := GGMesh.new()
	var bw := v.blade_w
	var bh := v.blade_h
	var arc := PackedVector2Array()
	for i in 9:
		var a := PI * 0.05 + PI * 0.6 * float(i) / 8.0
		arc.append(Vector2(-cos(a) * bh * 0.55 + bh * 0.1, sin(a) * bh * 0.55 + bh * 0.42 - bh * 0.42 * (1.0 - float(i) / 8.0) * 0.6))
	var prof := PackedVector2Array()
	prof.append(Vector2(-0.05, 0.0))
	prof.append(Vector2(0.06, 0.0))
	for p in arc:
		prof.append(Vector2(p.x + 0.06, p.y))
	prof.append(Vector2(0.1, bh))
	prof.append(Vector2(0.18, bh * 0.98))
	prof.append(Vector2(0.15, bh * 0.4))
	prof.append(Vector2(0.05, 0.05))
	var poly := PackedVector2Array()
	for p in prof:
		poly.append(Vector2(-p.x, p.y))
	sm.extrude(poly, bw, paint, Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3.ZERO), paint, false)
	sm.rounded_box(Vector3(0, 0.04, -0.02), Vector3(bw * 1.01, 0.08, 0.06), 0.01, STEEL)
	for sx: float in [-1.0, 1.0]:
		sm.rounded_box(Vector3(sx * bw * 0.5, bh * 0.45, 0.0), Vector3(0.05, bh * 0.9, 0.35), 0.02, dark)
	for i in 5:
		sm.fbox(Vector3(-bw * 0.4 + i * bw * 0.2, bh * 0.5, 0.17), Vector3(0.05, bh * 0.8, 0.1), GGMesh.shade(paint, 0.85))
	_add(blade, sm, GGArt.paint())
	out["arms"] = [cylinder(root, 0.1 * s, absf(v.blade_z) * 0.8, absf(v.blade_z) * 0.7, dark), cylinder(root, 0.1 * s, absf(v.blade_z) * 0.8, absf(v.blade_z) * 0.7, dark)]
	out["cyl_lift"] = [cylinder(root, 0.07 * s + 0.02, 0.9 * s, 0.8 * s, paint), cylinder(root, 0.07 * s + 0.02, 0.9 * s, 0.8 * s, paint)]
	update_dozer(v, 0.0)
	return out


static func update_dozer(v: GGDozer, _dt: float) -> void:
	var a := v.art
	if a.is_empty():
		return
	var blade := a["blade"] as Node3D
	blade.position = Vector3(0, v.blade_y, v.blade_z)
	blade.rotation = Vector3(0, 0, v.blade_tilt)
	var gauge := float(v.def["track_gauge"])
	var th := float(v.def["track_h"])
	var body: Vector3 = v.def["body"]
	var by := float(v.def["body_y"])
	var arms: Array = a["arms"]
	var cl: Array = a["cyl_lift"]
	for i in 2:
		var sx := (-0.5 if i == 0 else 0.5) * gauge
		place_cyl(arms[i], Vector3(sx, th * 0.5, 0.2), blade.transform * Vector3(sx * 0.9, v.blade_h * 0.25, 0.2))
		place_cyl(cl[i], Vector3(sx * 0.7, by + body.y * 0.75, -body.z * 0.45), blade.transform * Vector3(sx * 0.7, v.blade_h * 0.8, 0.15))
	var belts: Array = a["belts"]
	for i in 2:
		(belts[i] as ShaderMaterial).set_shader_parameter("offset", v.track_spin[i])
	GGCab.animate(a["cab"], v.in_lx, 0, v.in_rx, v.in_ry, 0, v.engine_rpm / 2400.0, v.pressure, 0, 0, Time.get_ticks_msec() * 0.001)
