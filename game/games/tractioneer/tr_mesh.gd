class_name TRMesh
extends RefCounted
## Kleiner Baukasten für Low-Poly-Modelle mit flacher Schattierung: Jedes Dreieck bekommt eine
## eigene Farbe und Flächennormale. Punkte werden gegen den Uhrzeigersinn von außen angegeben;
## intern wird für Godot (Vorderseite im Uhrzeigersinn) umgedreht.

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	verts.append(a)
	verts.append(c)
	verts.append(b)
	norms.append(n)
	norms.append(n)
	norms.append(n)
	cols.append(col)
	cols.append(col)
	cols.append(col)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(a, b, c, col)
	tri(a, c, d, col)


## Viereck, das nach `out` zeigt (Reihenfolge der Punkte egal, solange sie umlaufen).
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


## Körper aus 8 Ecken: unten 0 (−x −z), 1 (+x −z), 2 (+x +z), 3 (−x +z), oben 4–7 genauso.
## Flächen zeigen automatisch nach außen. col_top färbt die Oberseite.
func hexa(p: Array, col: Color, col_top: Color = Color(0, 0, 0, 0)) -> void:
	var center := Vector3.ZERO
	for v: Vector3 in p:
		center += v
	center /= 8.0
	var faces := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	for fi in faces.size():
		var f: Array = faces[fi]
		var a: Vector3 = p[f[0]]
		var b: Vector3 = p[f[1]]
		var c: Vector3 = p[f[2]]
		var d: Vector3 = p[f[3]]
		var c_face := col
		if fi == 1 and col_top.a > 0.0:
			c_face = col_top
		quad_out(a, b, c, d, c_face, (a + b + c + d) / 4.0 - center)


func box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY, col_top: Color = Color(0, 0, 0, 0)) -> void:
	var h := size / 2.0
	var p := []
	for c in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1),
			Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		p.append(center + basis * (c * h))
	hexa(p, col, col_top)


## Kasten mit schräger Front: unten von z0 bis z1, oben von z0t bis z1t (Breite unten/oben getrennt).
func wedge(y0: float, y1: float, z0: float, z1: float, z0t: float, z1t: float, hw: float, hwt: float,
		col: Color, cx := 0.0, col_top: Color = Color(0, 0, 0, 0)) -> void:
	hexa([Vector3(cx - hw, y0, z0), Vector3(cx + hw, y0, z0), Vector3(cx + hw, y0, z1), Vector3(cx - hw, y0, z1),
		Vector3(cx - hwt, y1, z0t), Vector3(cx + hwt, y1, z0t), Vector3(cx + hwt, y1, z1t), Vector3(cx - hwt, y1, z1t)],
		col, col_top)


## Zylinder entlang axis (Einheitsvektor) mit Mantel und Deckeln.
func cylinder(center: Vector3, axis: Vector3, radius: float, length: float, segments: int, col: Color,
		col_cap: Color = Color(0, 0, 0, 0), caps := true, phase := 0.0) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	var a0 := center - axis * length / 2.0
	var a1 := center + axis * length / 2.0
	var cc := col if col_cap.a <= 0.0 else col_cap
	for s in segments:
		var t0 := TAU * s / segments + phase
		var t1 := TAU * (s + 1) / segments + phase
		var d0 := (u * cos(t0) + v * sin(t0)) * radius
		var d1 := (u * cos(t1) + v * sin(t1)) * radius
		quad_out(a0 + d0, a0 + d1, a1 + d1, a1 + d0, col, d0 + d1)
		if caps:
			tri_out(a0, a0 + d1, a0 + d0, cc, -axis)
			tri_out(a1, a1 + d0, a1 + d1, cc, axis)


## Kegel / Kegelstumpf entlang axis von r0 (unten) zu r1 (oben).
func cone(base: Vector3, axis: Vector3, r0: float, r1: float, height: float, segments: int, col: Color,
		col_cap: Color = Color(0, 0, 0, 0), phase := 0.0) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	var top := base + axis * height
	var cc := col if col_cap.a <= 0.0 else col_cap
	for s in segments:
		var t0 := TAU * s / segments + phase
		var t1 := TAU * (s + 1) / segments + phase
		var e0 := u * cos(t0) + v * sin(t0)
		var e1 := u * cos(t1) + v * sin(t1)
		if r1 > 0.001:
			quad_out(base + e0 * r0, base + e1 * r0, top + e1 * r1, top + e0 * r1, col, e0 + e1)
			tri_out(top, top + e0 * r1, top + e1 * r1, cc, axis)
		else:
			tri_out(base + e0 * r0, base + e1 * r0, top, col, e0 + e1 + axis * 0.3)
		tri_out(base, base + e1 * r0, base + e0 * r0, cc, -axis)


func is_empty() -> bool:
	return verts.is_empty()


## Hängt die Dreiecke als Fläche an mesh an (neu, falls null).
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
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material != null:
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh
