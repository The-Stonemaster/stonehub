class_name AAMesh
extends RefCounted
## Baukasten für Low-Poly-Modelle mit flacher Schattierung (eine Farbe und Normale je Fläche), optional mit
## Texturkoordinaten. Punkte gegen den Uhrzeigersinn von außen angeben; intern wird für Godot gedreht.

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var use_uv := false


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	verts.append_array([a, c, b])
	norms.append_array([n, n, n])
	cols.append_array([col, col, col])
	uvs.append_array([ua, uc, ub])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(a, b, c, col)
	tri(a, c, d, col)


## Viereck mit Texturkoordinaten (a unten links, b unten rechts, c oben rechts, d oben links).
func quad_uv(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, r: Rect2) -> void:
	use_uv = true
	var ua := Vector2(r.position.x, r.end.y)
	var ub := Vector2(r.end.x, r.end.y)
	var uc := Vector2(r.end.x, r.position.y)
	var ud := Vector2(r.position.x, r.position.y)
	tri(a, b, c, col, ua, ub, uc)
	tri(a, c, d, col, ua, uc, ud)


func quad_out(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, out: Vector3) -> void:
	var n := (b - a).cross(c - a) + (c - a).cross(d - a)
	if n.dot(out) < 0.0:
		quad(a, d, c, b, col)
	else:
		quad(a, b, c, d, col)


func tri_out(a: Vector3, b: Vector3, c: Vector3, col: Color, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) < 0.0:
		tri(a, c, b, col)
	else:
		tri(a, b, c, col)


## Körper aus 8 Ecken: unten 0 (−x −z), 1 (+x −z), 2 (+x +z), 3 (−x +z), oben 4–7. col_front färbt +z.
func hexa(p: Array, col: Color, col_top: Color = Color(0, 0, 0, 0), col_front: Color = Color(0, 0, 0, 0),
		skip_bottom := false) -> void:
	var center := Vector3.ZERO
	for v: Vector3 in p:
		center += v
	center /= 8.0
	var faces := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	for fi in faces.size():
		if fi == 0 and skip_bottom:
			continue
		var f: Array = faces[fi]
		var c_face := col
		if fi == 1 and col_top.a > 0.0:
			c_face = col_top
		elif fi == 4 and col_front.a > 0.0:
			c_face = col_front
		var a: Vector3 = p[f[0]]
		var b: Vector3 = p[f[1]]
		var c: Vector3 = p[f[2]]
		var d: Vector3 = p[f[3]]
		quad_out(a, b, c, d, c_face, (a + b + c + d) / 4.0 - center)


func box(center: Vector3, size: Vector3, col: Color, col_top: Color = Color(0, 0, 0, 0),
		col_front: Color = Color(0, 0, 0, 0), basis := Basis.IDENTITY) -> void:
	var h := size / 2.0
	var p := []
	for c in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1),
			Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		p.append(center + basis * (c * h))
	hexa(p, col, col_top, col_front)


## Kasten von min bis max (achsenparallel).
func box_mm(mn: Vector3, mx: Vector3, col: Color, col_top: Color = Color(0, 0, 0, 0), col_front: Color = Color(0, 0, 0, 0)) -> void:
	box((mn + mx) * 0.5, mx - mn, col, col_top, col_front)


func cylinder(center: Vector3, axis: Vector3, radius: float, length: float, segments: int, col: Color,
		col_cap: Color = Color(0, 0, 0, 0), caps := true) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	var a0 := center - axis * length / 2.0
	var a1 := center + axis * length / 2.0
	var cc := col if col_cap.a <= 0.0 else col_cap
	for s in segments:
		var t0 := TAU * s / segments
		var t1 := TAU * (s + 1) / segments
		var d0 := (u * cos(t0) + v * sin(t0)) * radius
		var d1 := (u * cos(t1) + v * sin(t1)) * radius
		quad_out(a0 + d0, a0 + d1, a1 + d1, a1 + d0, col, d0 + d1)
		if caps:
			tri_out(a0, a0 + d1, a0 + d0, cc, -axis)
			tri_out(a1, a1 + d0, a1 + d1, cc, axis)


## Kugel als niedrig aufgelöstes Polyeder (rings × segs).
func sphere(center: Vector3, radius: float, rings: int, segs: int, col: Color) -> void:
	for r in rings:
		var p0 := PI * r / rings - PI / 2.0
		var p1 := PI * (r + 1) / rings - PI / 2.0
		for s in segs:
			var t0 := TAU * s / segs
			var t1 := TAU * (s + 1) / segs
			var a := center + Vector3(cos(p0) * cos(t0), sin(p0), cos(p0) * sin(t0)) * radius
			var b := center + Vector3(cos(p0) * cos(t1), sin(p0), cos(p0) * sin(t1)) * radius
			var c := center + Vector3(cos(p1) * cos(t1), sin(p1), cos(p1) * sin(t1)) * radius
			var d := center + Vector3(cos(p1) * cos(t0), sin(p1), cos(p1) * sin(t0)) * radius
			var mid := (a + b + c + d) / 4.0 - center
			if r == 0:
				tri_out(a, c, d, col, mid)
			elif r == rings - 1:
				tri_out(a, b, c, col, mid)
			else:
				quad_out(a, b, c, d, col, mid)


## Rahmen (4 Leisten) in der Ebene senkrecht zu +z, Mitte center, Außenmaß size, Leistenbreite w, Tiefe d.
func frame(center: Vector3, size: Vector2, w: float, d: float, col: Color) -> void:
	var hx := size.x / 2.0
	var hy := size.y / 2.0
	box(center + Vector3(0, hy - w / 2.0, 0), Vector3(size.x, w, d), col)
	box(center + Vector3(0, -hy + w / 2.0, 0), Vector3(size.x, w, d), col)
	box(center + Vector3(-hx + w / 2.0, 0, 0), Vector3(w, size.y - 2 * w, d), col)
	box(center + Vector3(hx - w / 2.0, 0, 0), Vector3(w, size.y - 2 * w, d), col)


func is_empty() -> bool:
	return verts.is_empty()


func commit(mesh: ArrayMesh = null, material: Material = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	if use_uv:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material != null:
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


func instance(material: Material, parent: Node = null, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = commit(null, material)
	if name != "":
		mi.name = name
	if parent != null:
		parent.add_child(mi)
	return mi
