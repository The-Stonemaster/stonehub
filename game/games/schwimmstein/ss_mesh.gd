class_name SSMesh
extends RefCounted
## Baukasten für Low-Poly-Modelle mit flacher Schattierung (wie TRMesh), zusätzlich mit Fliesen-Angabe je
## Fläche: tile = Kantenlänge der Fliesen in Metern (0 = keine Fliesen), grout = Stärke der Fugen.
## Punkte gegen den Uhrzeigersinn von außen angeben; intern wird für Godot umgedreht.
## Läuft auch in Hintergrund-Threads (nur Arrays, keine Szenenknoten).

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var tile := 0.0
var grout := 0.0


func set_tiles(size: float, grout_strength := 0.5) -> void:
	tile = size
	grout = grout_strength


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
	var uv := Vector2(tile, grout)
	uvs.append(uv)
	uvs.append(uv)
	uvs.append(uv)


## Dreieck mit Farbe je Ecke (weiche Verläufe, z. B. Licht an der Decke).
func tri3(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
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
	cols.append(ca)
	cols.append(cc)
	cols.append(cb)
	var uv := Vector2(tile, grout)
	uvs.append(uv)
	uvs.append(uv)
	uvs.append(uv)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(a, b, c, col)
	tri(a, c, d, col)


func quad4(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	tri3(a, b, c, ca, cb, cc)
	tri3(a, c, d, ca, cc, cd)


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


## Beidseitiges Dreieck (Blätter, Segel).
func tri2(a: Vector3, b: Vector3, c: Vector3, col: Color, col_back: Color = Color(0, 0, 0, 0)) -> void:
	tri(a, b, c, col)
	tri(a, c, b, col if col_back.a <= 0.0 else col_back)


## Körper aus 8 Ecken: unten 0 (−x −z), 1 (+x −z), 2 (+x +z), 3 (−x +z), oben 4–7 genauso.
func hexa(p: Array, col: Color, col_top: Color = Color(0, 0, 0, 0), skip_bottom := false) -> void:
	var center := Vector3.ZERO
	for v: Vector3 in p:
		center += v
	center /= 8.0
	var faces := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	for fi in faces.size():
		if fi == 0 and skip_bottom:
			continue
		var f: Array = faces[fi]
		var a: Vector3 = p[f[0]]
		var b: Vector3 = p[f[1]]
		var c: Vector3 = p[f[2]]
		var d: Vector3 = p[f[3]]
		var c_face := col
		if fi == 1 and col_top.a > 0.0:
			c_face = col_top
		quad_out(a, b, c, d, c_face, (a + b + c + d) / 4.0 - center)


func box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY, col_top: Color = Color(0, 0, 0, 0),
		skip_bottom := false) -> void:
	var h := size / 2.0
	var p := []
	for c in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1),
			Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		p.append(center + basis * (c * h))
	hexa(p, col, col_top, skip_bottom)


## Kasten mit schräger Front: unten von z0 bis z1, oben von z0t bis z1t (Breite unten/oben getrennt).
func wedge(y0: float, y1: float, z0: float, z1: float, z0t: float, z1t: float, hw: float, hwt: float,
		col: Color, cx := 0.0, col_top: Color = Color(0, 0, 0, 0)) -> void:
	hexa([Vector3(cx - hw, y0, z0), Vector3(cx + hw, y0, z0), Vector3(cx + hw, y0, z1), Vector3(cx - hw, y0, z1),
		Vector3(cx - hwt, y1, z0t), Vector3(cx + hwt, y1, z0t), Vector3(cx + hwt, y1, z1t), Vector3(cx - hwt, y1, z1t)],
		col, col_top)


## Kasten von min bis max (achsparallel).
func aabb(mn: Vector3, mx: Vector3, col: Color, col_top: Color = Color(0, 0, 0, 0), skip_bottom := false) -> void:
	box((mn + mx) / 2.0, mx - mn, col, Basis.IDENTITY, col_top, skip_bottom)


## Zylinder entlang axis mit Mantel und Deckeln.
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


## Kegelstumpf entlang axis von r0 (unten) zu r1 (oben); r1 = 0 ergibt einen Kegel.
func cone(base: Vector3, axis: Vector3, r0: float, r1: float, height: float, segments: int, col: Color,
		col_cap: Color = Color(0, 0, 0, 0), phase := 0.0, caps := true) -> void:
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
			if caps:
				tri_out(top, top + e0 * r1, top + e1 * r1, cc, axis)
		else:
			tri_out(base + e0 * r0, base + e1 * r0, top, col, e0 + e1 + axis * 0.3)
		if caps:
			tri_out(base, base + e1 * r0, base + e0 * r0, cc, -axis)


## Niedrigpolige Kugel (Ikosaeder, einmal unterteilt = 80 Flächen, fine = false: 20 Flächen), verzerrt mit
## scale. jitter verbeult sie (Büsche).
func blob(center: Vector3, scale: Vector3, col: Color, rng: RandomNumberGenerator = null, jitter := 0.0,
		col2: Color = Color(0, 0, 0, 0), fine := true) -> void:
	var tris := SSMesh.ico_tris() if fine else SSMesh.ico20()
	var cache := {}
	for tri_i in tris.size() / 3:
		var pts: Array[Vector3] = []
		for k in 3:
			var p: Vector3 = tris[tri_i * 3 + k]
			var key := Vector3i(roundi(p.x * 1000.0), roundi(p.y * 1000.0), roundi(p.z * 1000.0))
			if not cache.has(key):
				var j := 1.0
				if rng != null and jitter > 0.0:
					j = 1.0 + rng.randf_range(-jitter, jitter)
				cache[key] = p * j
			var q: Vector3 = cache[key]
			pts.append(center + q * scale)
		var c := col
		if col2.a > 0.0:
			var up := ((pts[0] + pts[1] + pts[2]) / 3.0 - center).normalized().y
			c = col2.lerp(col, clampf(up * 0.5 + 0.5, 0.0, 1.0))
		tri_out(pts[0], pts[1], pts[2], c, (pts[0] + pts[1] + pts[2]) / 3.0 - center)


static var _ico: PackedVector3Array = PackedVector3Array()
static var _ico20: PackedVector3Array = PackedVector3Array()


## Dreiecke des einfachen Ikosaeders (20 Flächen) – für kleine Büsche und Grün in der Ferne.
static func ico20() -> PackedVector3Array:
	if not _ico20.is_empty():
		return _ico20
	var fine := ico_tris()
	var out := PackedVector3Array()
	# Aus jeder Vierergruppe der Unterteilung die Ecken des Ausgangsdreiecks zurückgewinnen
	for t in fine.size() / 12:
		var j := t * 12
		out.append_array([fine[j], fine[j + 3], fine[j + 6]])
	_ico20 = out
	return out


## Dreiecke einer einmal unterteilten Ikosaeder-Kugel (Radius 1), 80 Flächen.
static func ico_tris() -> PackedVector3Array:
	if not _ico.is_empty():
		return _ico
	var phi := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [Vector3(-1, phi, 0), Vector3(1, phi, 0), Vector3(-1, -phi, 0), Vector3(1, -phi, 0),
		Vector3(0, -1, phi), Vector3(0, 1, phi), Vector3(0, -1, -phi), Vector3(0, 1, -phi),
		Vector3(phi, 0, -1), Vector3(phi, 0, 1), Vector3(-phi, 0, -1), Vector3(-phi, 0, 1)]
	for i in v.size():
		v[i] = v[i].normalized()
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2],
		[10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11],
		[6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var out := PackedVector3Array()
	for t: Array in f:
		var a: Vector3 = v[t[0]]
		var b: Vector3 = v[t[1]]
		var c: Vector3 = v[t[2]]
		var ab := ((a + b) / 2.0).normalized()
		var bc := ((b + c) / 2.0).normalized()
		var ca := ((c + a) / 2.0).normalized()
		out.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
	_ico = out
	return out


## Fügt ein anderes Modell an (optional verschoben/gedreht).
func append(o: SSMesh, xf := Transform3D.IDENTITY) -> void:
	var bs := xf.basis
	for i in o.verts.size():
		verts.append(xf * o.verts[i])
		norms.append((bs * o.norms[i]).normalized())
	cols.append_array(o.cols)
	uvs.append_array(o.uvs)


func is_empty() -> bool:
	return verts.is_empty()


func triangle_count() -> int:
	return verts.size() / 3


func arrays() -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	return arr


## Hängt die Dreiecke als Fläche an mesh an (neu, falls null).
func commit(mesh: ArrayMesh = null, material: Material = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if verts.is_empty():
		return mesh
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	if material != null:
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh
