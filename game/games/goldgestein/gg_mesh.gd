class_name GGMesh
extends RefCounted
## Mesh-Baukasten für Goldgestein (übernommen aus Stonecart): glatte, weich schattierte Formen (Führerhäuser,
## Fahrzeuge) und facettierte Low-Poly-Formen (Steinbruch, Anlage) in einem indizierten Mesh.
##
## Farben sind Eckpunktfarben in sRGB; Alpha < 1 heißt „leuchtet“ (siehe GGArt). Flächen werden von außen
## gegen den Uhrzeigersinn angegeben; für Godot (Vorderseite im Uhrzeigersinn) wird intern umgedreht.
## Läuft ohne Szenenknoten.

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var idx := PackedInt32Array()


func vcount() -> int:
	return verts.size()


func is_empty() -> bool:
	return idx.is_empty()


func triangle_count() -> int:
	return idx.size() / 3


func vert(p: Vector3, n: Vector3, c: Color, uv := Vector2.ZERO) -> int:
	verts.append(p)
	norms.append(n)
	cols.append(c)
	uvs.append(uv)
	return verts.size() - 1


## Dreieck aus vorhandenen Ecken, a-b-c von außen gegen den Uhrzeigersinn.
func tri_i(a: int, b: int, c: int) -> void:
	idx.append(a)
	idx.append(c)
	idx.append(b)


# --- Facettiert (Steinbruch, Anlage) ---------------------------------------------------------------------

func ftri(a: Vector3, b: Vector3, c: Vector3, col: Color, uv := Vector2.ZERO) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	var i := verts.size()
	vert(a, n, col, uv)
	vert(b, n, col, uv)
	vert(c, n, col, uv)
	tri_i(i, i + 1, i + 2)


func ftri3(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	n = n.normalized()
	var i := verts.size()
	vert(a, n, ca)
	vert(b, n, cb)
	vert(c, n, cc)
	tri_i(i, i + 1, i + 2)


func fquad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, uv := Vector2.ZERO) -> void:
	ftri(a, b, c, col, uv)
	ftri(a, c, d, col, uv)


func fquad4(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	ftri3(a, b, c, ca, cb, cc)
	ftri3(a, c, d, ca, cc, cd)


## Viereck, das nach `out` zeigt (Umlaufsinn egal).
func fquad_out(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, out: Vector3) -> void:
	var n := (b - a).cross(c - a) + (c - a).cross(d - a)
	if n.dot(out) < 0.0:
		fquad(a, d, c, b, col)
	else:
		fquad(a, b, c, d, col)


func ftri_out(a: Vector3, b: Vector3, c: Vector3, col: Color, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) < 0.0:
		ftri(a, c, b, col)
	else:
		ftri(a, b, c, col)


## Beidseitiges Dreieck (Blätter, Fahnen, Bleche).
func ftri2(a: Vector3, b: Vector3, c: Vector3, col: Color, col_back: Color = Color(0, 0, 0, 0)) -> void:
	ftri(a, b, c, col)
	ftri(a, c, b, col if col_back.a <= 0.0 else col_back)


## Körper aus 8 Ecken: unten 0 (−x −z), 1 (+x −z), 2 (+x +z), 3 (−x +z), oben 4–7 genauso.
func fhexa(p: Array, col: Color, col_top: Color = Color(0, 0, 0, 0), skip_bottom := true) -> void:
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
		var cf := col_top if (fi == 1 and col_top.a > 0.0) else col
		if fi >= 2:
			cf = GGMesh.shade(cf, 0.92 if fi % 2 == 0 else 0.84)
		fquad_out(a, b, c, d, cf, (a + b + c + d) / 4.0 - center)


func fbox(center: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY, col_top: Color = Color(0, 0, 0, 0),
		skip_bottom := true) -> void:
	var h := size / 2.0
	var p := []
	for c in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1),
			Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		p.append(center + basis * (c * h))
	fhexa(p, col, col_top, skip_bottom)


func faabb(mn: Vector3, mx: Vector3, col: Color, col_top: Color = Color(0, 0, 0, 0), skip_bottom := true) -> void:
	fbox((mn + mx) / 2.0, mx - mn, col, Basis.IDENTITY, col_top, skip_bottom)


## Facettierter Zylinder entlang axis.
func fcyl(center: Vector3, axis: Vector3, radius: float, length: float, segments: int, col: Color,
		col_cap: Color = Color(0, 0, 0, 0), caps := true, phase := 0.0) -> void:
	axis = axis.normalized()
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
		fquad_out(a0 + d0, a0 + d1, a1 + d1, a1 + d0, col, d0 + d1)
		if caps:
			ftri_out(a0, a0 + d1, a0 + d0, cc, -axis)
			ftri_out(a1, a1 + d0, a1 + d1, cc, axis)


## Facettierter Kegel(stumpf) von base entlang axis; r1 = 0 ergibt eine Spitze.
func fcone(base: Vector3, axis: Vector3, r0: float, r1: float, height: float, segments: int, col: Color,
		col_top: Color = Color(0, 0, 0, 0), phase := 0.0, bottom := false) -> void:
	axis = axis.normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	var top := base + axis * height
	var ct := col if col_top.a <= 0.0 else col_top
	for s in segments:
		var t0 := TAU * s / segments + phase
		var t1 := TAU * (s + 1) / segments + phase
		var e0 := u * cos(t0) + v * sin(t0)
		var e1 := u * cos(t1) + v * sin(t1)
		if r1 > 0.001:
			fquad_out(base + e0 * r0, base + e1 * r0, top + e1 * r1, top + e0 * r1, col, e0 + e1)
			ftri_out(top, top + e0 * r1, top + e1 * r1, ct, axis)
		else:
			ftri_out(base + e0 * r0, base + e1 * r0, top, col, e0 + e1 + axis * 0.3)
		if bottom:
			ftri_out(base, base + e1 * r0, base + e0 * r0, col, -axis)


## Facettierte Kugel (Ikosaeder; fine = einmal unterteilt, 80 Flächen), verzerrt mit scale, verbeult mit jitter.
func fblob(center: Vector3, scale: Vector3, col: Color, rng: RandomNumberGenerator = null, jitter := 0.0,
		col2: Color = Color(0, 0, 0, 0), fine := true, basis := Basis.IDENTITY) -> void:
	var tris := GGMesh.ico_tris() if fine else GGMesh.ico20()
	var cache := {}
	for tri_n in tris.size() / 3:
		var pts: Array[Vector3] = []
		for k in 3:
			var p: Vector3 = tris[tri_n * 3 + k]
			var key := Vector3i(roundi(p.x * 1000.0), roundi(p.y * 1000.0), roundi(p.z * 1000.0))
			if not cache.has(key):
				var j := 1.0
				if rng != null and jitter > 0.0:
					j = 1.0 + rng.randf_range(-jitter, jitter)
				cache[key] = p * j
			var q: Vector3 = cache[key]
			pts.append(center + basis * (q * scale))
		var c := col
		if col2.a > 0.0:
			var up := ((pts[0] + pts[1] + pts[2]) / 3.0 - center).normalized().y
			c = col2.lerp(col, clampf(up * 0.5 + 0.5, 0.0, 1.0))
		ftri_out(pts[0], pts[1], pts[2], c, (pts[0] + pts[1] + pts[2]) / 3.0 - center)


static var _ico: PackedVector3Array = PackedVector3Array()
static var _ico20: PackedVector3Array = PackedVector3Array()


static func ico20() -> PackedVector3Array:
	if not _ico20.is_empty():
		return _ico20
	var fine := ico_tris()
	var out := PackedVector3Array()
	for t in fine.size() / 12:
		var j := t * 12
		out.append_array([fine[j], fine[j + 3], fine[j + 6]])
	_ico20 = out
	return out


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


# --- Glatt (Führerhäuser, Fahrzeuge) ------------------------------------------------------------

## Gitter aus nu × nv Punkten (Zeilen nacheinander, je Zeile nu Punkte). wrap_u schließt jede Zeile zum Ring.
## Normalen: übergeben (gleiche Länge) oder aus den Flächen gemittelt. flip dreht die Außenseite um.
func grid(pos: PackedVector3Array, colors: PackedColorArray, nu: int, nv: int, wrap_u: bool,
		normals := PackedVector3Array(), flip := false, uv_arr := PackedVector2Array()) -> void:
	var base := verts.size()
	var has_n := normals.size() == pos.size()
	for k in pos.size():
		var uv := uv_arr[k] if uv_arr.size() == pos.size() else Vector2.ZERO
		vert(pos[k], normals[k] if has_n else Vector3.ZERO, colors[k] if colors.size() == pos.size() else colors[0], uv)
	var i0 := idx.size()
	var cols_u := nu if wrap_u else nu - 1
	for v in nv - 1:
		for u in cols_u:
			var u1 := (u + 1) % nu
			var a := base + v * nu + u
			var b := base + v * nu + u1
			var c := base + (v + 1) * nu + u1
			var d := base + (v + 1) * nu + u
			if flip:
				tri_i(a, c, b)
				tri_i(a, d, c)
			else:
				tri_i(a, b, c)
				tri_i(a, c, d)
	if not has_n:
		_accumulate_normals(base, i0)


## Normalen der Ecken ab `base` aus den Dreiecken ab Index `i0` mitteln.
func _accumulate_normals(base: int, i0: int) -> void:
	var n := verts.size() - base
	var acc := PackedVector3Array()
	acc.resize(n)
	var k := i0
	while k < idx.size():
		# gespeichert als a, c, b (umgedreht) → Außennormale = (b − a) × (c − a)
		var a := idx[k]
		var c := idx[k + 1]
		var b := idx[k + 2]
		var fn := (verts[b] - verts[a]).cross(verts[c] - verts[a])
		if a >= base:
			acc[a - base] += fn
		if b >= base:
			acc[b - base] += fn
		if c >= base:
			acc[c - base] += fn
		k += 3
	for j in n:
		var v := acc[j]
		norms[base + j] = v.normalized() if v.length_squared() > 1e-20 else Vector3.UP


## Glattes Ellipsoid (Radien r, gedreht mit basis). colfn(p_lokal_normiert) → Farbe, optional.
func ellipsoid(center: Vector3, r: Vector3, col: Color, basis := Basis.IDENTITY, nu := 20, nv := 12,
		colfn := Callable()) -> void:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cl := PackedColorArray()
	for v in nv + 1:
		var lat := -PI / 2.0 + PI * v / nv
		for u in nu:
			var lon := TAU * u / nu
			var d := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			pos.append(center + basis * (d * r))
			nrm.append((basis * Vector3(d.x / maxf(r.x, 1e-5), d.y / maxf(r.y, 1e-5), d.z / maxf(r.z, 1e-5))).normalized())
			cl.append(colfn.call(d) if colfn.is_valid() else col)
	grid(pos, cl, nu, nv + 1, true, nrm, true)


## Drehkörper: Profil (r, y) von unten nach oben um die y-Achse von basis. colors: je Profilpunkt oder eine.
## Ist r am Anfang/Ende > 0, wird mit einem Deckel geschlossen (cap_bottom/cap_top).
func lathe(origin: Vector3, profile: PackedVector2Array, colors: PackedColorArray, basis := Basis.IDENTITY,
		nu := 20, cap_bottom := true, cap_top := true, phase := 0.0) -> void:
	var np := profile.size()
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cl := PackedColorArray()
	for k in np:
		var p := profile[k]
		var prev := profile[maxi(k - 1, 0)]
		var nxt := profile[mini(k + 1, np - 1)]
		var t := (nxt - prev)
		var n2 := Vector2(t.y, -t.x).normalized()   # nach außen, wenn das Profil nach oben läuft
		if t.length_squared() < 1e-12:
			n2 = Vector2(1, 0)
		var c := colors[k] if colors.size() == np else colors[0]
		for u in nu:
			var a := TAU * u / nu + phase
			var ca := cos(a)
			var sa := sin(a)
			pos.append(origin + basis * Vector3(p.x * ca, p.y, p.x * sa))
			nrm.append((basis * Vector3(n2.x * ca, n2.y, n2.x * sa)).normalized())
			cl.append(c)
	grid(pos, cl, nu, np, true, nrm, true)
	var up := (basis * Vector3.UP).normalized()
	if cap_bottom and profile[0].x > 0.0005:
		_disk(origin + basis * Vector3(0, profile[0].y, 0), profile[0].x, basis, -up, colors[0], nu, phase)
	if cap_top and profile[np - 1].x > 0.0005:
		_disk(origin + basis * Vector3(0, profile[np - 1].y, 0), profile[np - 1].x, basis, up,
			colors[colors.size() - 1], nu, phase)


func _disk(center: Vector3, radius: float, basis: Basis, nrm: Vector3, col: Color, nu: int, phase := 0.0) -> void:
	var c := vert(center, nrm, col)
	var first := verts.size()
	for u in nu:
		var a := TAU * u / nu + phase
		vert(center + basis * Vector3(radius * cos(a), 0, radius * sin(a)), nrm, col)
	for u in nu:
		var a0 := first + u
		var a1 := first + (u + 1) % nu
		# Außenseite nach nrm
		var p := (verts[a1] - verts[c]).cross(verts[a0] - verts[c])
		if p.dot(nrm) > 0.0:
			tri_i(c, a1, a0)
		else:
			tri_i(c, a0, a1)


## Röhre entlang eines Pfads mit Radius je Punkt (parallel transportierter Rahmen).
func tube(path: PackedVector3Array, radii: PackedFloat32Array, colors: PackedColorArray, nu := 10,
		cap_start := true, cap_end := true, flat_ratio := 1.0) -> void:
	var n := path.size()
	if n < 2:
		return
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cl := PackedColorArray()
	var t0 := (path[1] - path[0]).normalized()
	var ref := Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT
	var nn := t0.cross(ref).normalized()
	var prev_t := t0
	var frames_u: Array[Vector3] = []
	var frames_v: Array[Vector3] = []
	for k in n:
		var t: Vector3
		if k == 0:
			t = path[1] - path[0]
		elif k == n - 1:
			t = path[k] - path[k - 1]
		else:
			t = path[k + 1] - path[k - 1]
		t = t.normalized()
		# Rahmen parallel transportieren
		var axis := prev_t.cross(t)
		if axis.length_squared() > 1e-10:
			var ang := prev_t.angle_to(t)
			nn = nn.rotated(axis.normalized(), ang)
		prev_t = t
		var bb := t.cross(nn).normalized()
		frames_u.append(nn)
		frames_v.append(bb)
		var r := radii[k] if radii.size() == n else radii[0]
		var c := colors[k] if colors.size() == n else colors[0]
		for u in nu:
			var a := TAU * u / nu
			var d := nn * cos(a) + bb * sin(a) * flat_ratio
			pos.append(path[k] + d * r)
			nrm.append((nn * cos(a) + bb * sin(a) / maxf(flat_ratio, 0.05)).normalized())
			cl.append(c)
	grid(pos, cl, nu, n, true, nrm, false)
	if cap_start and radii[0] > 0.0005:
		_cap_ring(path[0], frames_u[0], frames_v[0], radii[0], -(path[1] - path[0]).normalized(),
			colors[0], nu, flat_ratio)
	var rl := radii[n - 1] if radii.size() == n else radii[0]
	if cap_end and rl > 0.0005:
		_cap_ring(path[n - 1], frames_u[n - 1], frames_v[n - 1], rl, (path[n - 1] - path[n - 2]).normalized(),
			colors[colors.size() - 1], nu, flat_ratio)


func _cap_ring(center: Vector3, u: Vector3, v: Vector3, r: float, nrm: Vector3, col: Color, nu: int, flat := 1.0) -> void:
	var c := vert(center, nrm, col)
	var first := verts.size()
	for k in nu:
		var a := TAU * k / nu
		vert(center + (u * cos(a) + v * sin(a) * flat) * r, nrm, col)
	for k in nu:
		var a0 := first + k
		var a1 := first + (k + 1) % nu
		var p := (verts[a1] - verts[c]).cross(verts[a0] - verts[c])
		if p.dot(nrm) > 0.0:
			tri_i(c, a1, a0)
		else:
			tri_i(c, a0, a1)


## Kapsel von a nach b mit Radien ra/rb (halbkugelige Enden).
func capsule(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, nu := 12, rings := 4, col_b: Color = Color(0, 0, 0, 0)) -> void:
	var axis := b - a
	var length := axis.length()
	if length < 1e-5:
		ellipsoid(a, Vector3(ra, ra, ra), col, Basis.IDENTITY, nu, rings * 2)
		return
	var y := axis / length
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	var basis := Basis(x, y, z)
	var prof := PackedVector2Array()
	var cl := PackedColorArray()
	var cb := col if col_b.a <= 0.0 else col_b
	for k in rings + 1:
		var ang := -PI / 2.0 + (PI / 2.0) * k / rings
		prof.append(Vector2(cos(ang) * ra, sin(ang) * ra))
		cl.append(col)
	for k in rings + 1:
		var ang := (PI / 2.0) * k / rings
		prof.append(Vector2(cos(ang) * rb, length + sin(ang) * rb))
		cl.append(cb)
	lathe(a, prof, cl, basis, nu, false, false)


## Abgerundeter Quader (Kanten mit Radius rad), weich schattiert.
func rounded_box(center: Vector3, size: Vector3, rad: float, col: Color, basis := Basis.IDENTITY, seg := 3,
		colfn := Callable()) -> void:
	var h := size / 2.0
	rad = minf(rad, minf(h.x, minf(h.y, h.z)) * 0.999)
	var inner := h - Vector3(rad, rad, rad)
	# Längen- und Breitengrade je Viertel; die Grenzen doppelt (mit dem Versatz beider Seiten) → ebene Flächen
	var lons: Array[float] = []
	var lon_side: Array[Vector2] = []
	for q in 4:
		for k in seg + 1:
			var a := (q + float(k) / seg) * PI / 2.0
			lons.append(a)
			lon_side.append(Vector2(1.0 if q == 0 or q == 3 else -1.0, 1.0 if q < 2 else -1.0))
	var lats: Array[float] = []
	var lat_side: Array[float] = []
	for k in seg + 1:
		lats.append(-PI / 2.0 + (PI / 2.0) * k / seg)
		lat_side.append(-1.0)
	for k in seg + 1:
		lats.append((PI / 2.0) * k / seg)
		lat_side.append(1.0)
	var nu := lons.size()
	var nv := lats.size()
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cl := PackedColorArray()
	for v in nv:
		for u in nu:
			var lat := lats[v]
			var lon := lons[u]
			var d := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var off := Vector3(inner.x * lon_side[u].x, inner.y * lat_side[v], inner.z * lon_side[u].y)
			var p := off + d * rad
			pos.append(center + basis * p)
			nrm.append((basis * d).normalized())
			cl.append(colfn.call(p, d) if colfn.is_valid() else col)
	grid(pos, cl, nu, nv, true, nrm, true)
	# Deckel oben und unten (die Pole fallen je Viertel auf eine Ecke zusammen)
	for sy: float in [-1.0, 1.0]:
		var yy: float = sy * h.y
		var n := (basis * Vector3(0, sy, 0)).normalized()
		var cc := col
		if colfn.is_valid():
			cc = colfn.call(Vector3(0, yy, 0), Vector3(0, sy, 0))
		var a := vert(center + basis * Vector3(-inner.x, yy, -inner.z), n, cc)
		var b := vert(center + basis * Vector3(inner.x, yy, -inner.z), n, cc)
		var c := vert(center + basis * Vector3(inner.x, yy, inner.z), n, cc)
		var d := vert(center + basis * Vector3(-inner.x, yy, inner.z), n, cc)
		if sy > 0.0:
			tri_i(a, d, c)
			tri_i(a, c, b)
		else:
			tri_i(a, b, c)
			tri_i(a, c, d)


## Prisma aus einem Umriss (lokal x/y, gegen den Uhrzeigersinn) mit Tiefe entlang lokal z.
## smooth_sides: Seitenflächen weich schattiert (runde Umrisse).
func extrude(poly: PackedVector2Array, depth: float, col: Color, xf := Transform3D.IDENTITY,
		col_side: Color = Color(0, 0, 0, 0), smooth_sides := false, front := true, back := true) -> void:
	var n := poly.size()
	if n < 3:
		return
	var cs := col if col_side.a <= 0.0 else col_side
	var tri := Geometry2D.triangulate_polygon(poly)
	var zf := depth / 2.0
	var nz := (xf.basis * Vector3(0, 0, 1)).normalized()
	# Dreiecke der Triangulierung einheitlich gegen den Uhrzeigersinn (von +z gesehen)
	var ccw := PackedInt32Array()
	for k in tri.size() / 3:
		var i0 := tri[k * 3]
		var i1 := tri[k * 3 + 1]
		var i2 := tri[k * 3 + 2]
		var e1 := poly[i1] - poly[i0]
		var e2 := poly[i2] - poly[i0]
		if e1.x * e2.y - e1.y * e2.x < 0.0:
			ccw.append_array([i0, i2, i1])
		else:
			ccw.append_array([i0, i1, i2])
	var mirrored := xf.basis.determinant() < 0.0
	if front:
		var base := verts.size()
		for p in poly:
			vert(xf * Vector3(p.x, p.y, zf), nz, col)
		for k in ccw.size() / 3:
			if mirrored:
				tri_i(base + ccw[k * 3], base + ccw[k * 3 + 2], base + ccw[k * 3 + 1])
			else:
				tri_i(base + ccw[k * 3], base + ccw[k * 3 + 1], base + ccw[k * 3 + 2])
	if back:
		var base2 := verts.size()
		for p in poly:
			vert(xf * Vector3(p.x, p.y, -zf), -nz, col)
		for k in ccw.size() / 3:
			if mirrored:
				tri_i(base2 + ccw[k * 3], base2 + ccw[k * 3 + 1], base2 + ccw[k * 3 + 2])
			else:
				tri_i(base2 + ccw[k * 3], base2 + ccw[k * 3 + 2], base2 + ccw[k * 3 + 1])
	if smooth_sides:
		var pos := PackedVector3Array()
		var cl := PackedColorArray()
		for zz in [-zf, zf]:
			for p in poly:
				pos.append(xf * Vector3(p.x, p.y, zz))
				cl.append(cs)
		grid(pos, cl, n, 2, true, PackedVector3Array(), mirrored)
	else:
		for k in n:
			var a := poly[k]
			var b := poly[(k + 1) % n]
			var out := xf.basis * Vector3(b.y - a.y, -(b.x - a.x), 0.0)
			fquad_out(xf * Vector3(a.x, a.y, -zf), xf * Vector3(b.x, b.y, -zf), xf * Vector3(b.x, b.y, zf),
				xf * Vector3(a.x, a.y, zf), cs, out)


# --- Sonstiges -----------------------------------------------------------------------------------

## Fügt ein anderes Modell an (optional verschoben/gedreht/skaliert).
func append(o: GGMesh, xf := Transform3D.IDENTITY) -> void:
	var base := verts.size()
	var nb := xf.basis.inverse().transposed()
	for i in o.verts.size():
		verts.append(xf * o.verts[i])
		norms.append((nb * o.norms[i]).normalized())
	cols.append_array(o.cols)
	uvs.append_array(o.uvs)
	var flip := xf.basis.determinant() < 0.0
	var k := 0
	while k < o.idx.size():
		if flip:
			idx.append(o.idx[k] + base)
			idx.append(o.idx[k + 2] + base)
			idx.append(o.idx[k + 1] + base)
		else:
			idx.append(o.idx[k] + base)
			idx.append(o.idx[k + 1] + base)
			idx.append(o.idx[k + 2] + base)
		k += 3


## Färbt alle Ecken ab `from` (z. B. einen eben gebauten Teil) mit f(Farbe, Lage) neu.
func recolor(from: int, f: Callable) -> void:
	for i in range(from, cols.size()):
		cols[i] = f.call(cols[i], verts[i])


func arrays() -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## Hängt die Dreiecke als Fläche an mesh an (neu, falls null).
func commit(mesh: ArrayMesh = null, material: Material = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if idx.is_empty():
		return mesh
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	if material != null:
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


static func shade(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0.0, 1.0), clampf(c.g * f, 0.0, 1.0), clampf(c.b * f, 0.0, 1.0), c.a)


## Leuchtende Farbe (Alpha < 1 = Anteil Eigenleuchten im Shader).
static func glow(c: Color, amount := 1.0) -> Color:
	return Color(c.r, c.g, c.b, 1.0 - clampf(amount, 0.0, 1.0) * 0.999)
