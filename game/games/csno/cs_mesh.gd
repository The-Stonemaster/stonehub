class_name CSMesh
extends RefCounted
## Baukasten für Low-Poly-Modelle mit flacher Schattierung (jede Fläche eine Normale).
## Punkte gegen den Uhrzeigersinn von außen angeben; intern wird für Godot umgedreht.
## Farben je Eckpunkt möglich (z. B. dunklere Unterkante als einfache Umgebungsverdeckung).

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()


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


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	tri3(a, b, c, col, col, col)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri3(a, b, c, col, col, col)
	tri3(a, c, d, col, col, col)


func quad4(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	tri3(a, b, c, ca, cb, cc)
	tri3(a, c, d, ca, cc, cd)


## Viereck, das nach `out` zeigt (Reihenfolge egal, solange die Punkte umlaufen).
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


## Achsenparalleler Quader von lo bis hi. ao: Abdunklung der Seitenflächen nach unten (0..1),
## bottom: Unterseite mitzeichnen (für schwebende Teile).
func aabb(lo: Vector3, hi: Vector3, col: Color, col_top: Color = Color(0, 0, 0, 0), ao := 0.0, bottom := false) -> void:
	var ct := col_top if col_top.a > 0.0 else col
	var cdark := col.darkened(ao)
	var x0 := lo.x
	var x1 := hi.x
	var y0 := lo.y
	var y1 := hi.y
	var z0 := lo.z
	var z1 := hi.z
	# oben
	quad(Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), ct)
	# Seiten: unten dunkler (cdark), oben col
	quad4(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), cdark, cdark, col, col)  # +z
	quad4(Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), cdark, cdark, col, col)  # -z
	quad4(Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), cdark, cdark, col, col)  # +x
	quad4(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), cdark, cdark, col, col)  # -x
	if bottom:
		quad(Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), col.darkened(0.15))


## Quader mit Mittelpunkt, Größe und Drehung (für Modelle).
func box(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY, col_top: Color = Color(0, 0, 0, 0)) -> void:
	var h := size / 2.0
	var p: Array[Vector3] = []
	for c in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1),
			Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		p.append(center + basis * (c * h))
	hexa(p, col, col_top)


## Körper aus 8 Ecken: unten 0 (−x −z), 1 (+x −z), 2 (+x +z), 3 (−x +z), oben 4–7 genauso.
func hexa(p: Array[Vector3], col: Color, col_top: Color = Color(0, 0, 0, 0)) -> void:
	var center := Vector3.ZERO
	for v in p:
		center += v
	center /= 8.0
	var faces := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	for fi in faces.size():
		var f: Array = faces[fi]
		var a: Vector3 = p[f[0]]
		var b: Vector3 = p[f[1]]
		var c: Vector3 = p[f[2]]
		var d: Vector3 = p[f[3]]
		var cf := col
		if fi == 1 and col_top.a > 0.0:
			cf = col_top
		quad_out(a, b, c, d, cf, (a + b + c + d) / 4.0 - center)


## Zylinder entlang axis.
func cylinder(center: Vector3, axis: Vector3, radius: float, length: float, segments: int, col: Color,
		col_cap: Color = Color(0, 0, 0, 0), caps := true, phase := 0.0) -> void:
	cone(center - axis * length / 2.0, axis, radius, radius, length, segments, col, col_cap, phase, caps)


## Kegelstumpf entlang axis von r0 (unten) zu r1 (oben); r1 = 0 ergibt eine Spitze.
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


## Niedrige Kugel (Ikosaeder, einmal unterteilt) – für Rauch und Steine.
func ball(center: Vector3, radius: float, col: Color, subdiv := 1) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var pts: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in pts.size():
		pts[i] = pts[i].normalized()
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2],
		[10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11],
		[6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for _s in subdiv:
		var nf := []
		var cache := {}
		for f: Array in faces:
			var a := _mid(pts, cache, f[0], f[1])
			var b := _mid(pts, cache, f[1], f[2])
			var c := _mid(pts, cache, f[2], f[0])
			nf.append([f[0], a, c])
			nf.append([f[1], b, a])
			nf.append([f[2], c, b])
			nf.append([a, b, c])
		faces = nf
	for f: Array in faces:
		var a := center + pts[f[0]] * radius
		var b := center + pts[f[1]] * radius
		var c := center + pts[f[2]] * radius
		tri_out(a, b, c, col, (a + b + c) / 3.0 - center)


static func _mid(pts: Array[Vector3], cache: Dictionary, a: int, b: int) -> int:
	var key := mini(a, b) * 1000 + maxi(a, b)
	if cache.has(key):
		return cache[key]
	pts.append(((pts[a] + pts[b]) * 0.5).normalized())
	cache[key] = pts.size() - 1
	return pts.size() - 1


func is_empty() -> bool:
	return verts.is_empty()


func triangle_count() -> int:
	return verts.size() / 3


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


# --- Materialien ------------------------------------------------------------------------

static var _mats := {}


## Matte Farbe aus den Eckpunkten (sRGB, sonst wirken die Farben ausgewaschen).
static func mat_paint() -> StandardMaterial3D:
	if not _mats.has("paint"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.9
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_mats["paint"] = m
	return _mats["paint"]


## Unbeleuchtet (Lampen, Leuchtanzeigen, Mündungsfeuer).
static func mat_glow() -> StandardMaterial3D:
	if not _mats.has("glow"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats["glow"] = m
	return _mats["glow"]


## Halbtransparent, unbeleuchtet, additiv (Mündungsfeuer, Funken).
static func mat_additive() -> StandardMaterial3D:
	if not _mats.has("add"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		_mats["add"] = m
	return _mats["add"]


## Halbtransparent mit Eckpunktfarbe (Leuchtspuren, Staub).
static func mat_alpha() -> StandardMaterial3D:
	if not _mats.has("alpha"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["alpha"] = m
	return _mats["alpha"]
