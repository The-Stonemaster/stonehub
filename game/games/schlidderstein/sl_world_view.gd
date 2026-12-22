class_name SLWorldView
extends Node3D
## Sichtbare Welt: Geländekacheln in zwei Detailstufen, Markierungen und Randsteine, zusammengefasste Bauten,
## Bewuchs als MultiMesh je Kachel, Meer, Laternenlicht. prepare() rechnet im Hintergrundfaden (nur Daten),
## attach() hängt danach stückweise ein.

const TILE := 32            ## Zellen je Kachel
const FAR_LOD := 300.0
const PROP_RANGE := {"gras": 90.0, "busch": 230.0, "fels": 300.0, "kegel": 160.0, "laterne": 420.0, "pfeil_l": 260.0, "pfeil_r": 260.0, "fahne": 300.0}
const NAT_COL := {4: Color(0.5, 0.39, 0.28), 5: Color(0.36, 0.5, 0.2), 6: Color(0.86, 0.77, 0.56)}

var w: SLWorld
var mood := "tag"
var env := {}
var _near: Array = []
var _far: Array = []
var _solids := {}
var _marks: Array = []
var _queue: Array = []
var _tm: ShaderMaterial
var tri_count := 0


func prepare(world: SLWorld) -> void:
	w = world
	mood = "nacht" if w.night else ("insel" if w.id == "insel" else ("abend" if w.id == "hafenbecken" else "tag"))
	_terrain()
	_build_marks()
	# Bauten in großen Feldern zusammenfassen
	var fs := 160.0
	for s: Dictionary in w.solids:
		var c: Vector3 = s["c"] if s.has("c") else (s["pts"] as PackedVector3Array)[0]
		if s["kind"] == "wall" and (s["pts"] as PackedVector3Array).size() > 24:
			# lange Wände teilen, damit Unsichtbares wegfällt
			var pts: PackedVector3Array = s["pts"]
			var k := 0
			while k < pts.size() - 1:
				var part := pts.slice(k, k + 21)
				_solid_in({"kind": "wall", "pts": part, "art": s["art"], "h": s["h"]}, part[0], fs)
				k += 20
			continue
		_solid_in(s, c, fs)


func _solid_in(s: Dictionary, c: Vector3, fs: float) -> void:
	var key := Vector2i(floori(c.x / fs), floori(c.z / fs))
	if not _solids.has(key):
		_solids[key] = SLMesh.new()
	SLProps.solid(_solids[key], s, w)


func _terrain() -> void:
	var n := w.n
	var o := w.size / 2.0
	# Normalen und Farben einmal für das ganze Raster
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	nrm.resize(n * n)
	col.resize(n * n)
	var nz := SLTracks._noise(3, 0.02)
	var H := w.heights
	var inv := 1.0 / (2.0 * w.cell)
	for z in n:
		for x in n:
			var k := z * n + x
			var gx := (H[k + (1 if x < n - 1 else 0)] - H[k - (1 if x > 0 else 0)]) * inv
			var gz := (H[k + (n if z < n - 1 else 0)] - H[k - (n if z > 0 else 0)]) * inv
			var nn := Vector3(-gx, 1.0, -gz).normalized()
			nrm[k] = nn
			var c: Color = NAT_COL[w.nat[k]]
			var v := nz.get_noise_2d(x * w.cell, z * w.cell)
			if w.nat[k] == SLWorld.Surf.GRASS:
				c = c.lerp(Color(0.56, 0.55, 0.26), clampf(v * 1.6 + 0.15, 0.0, 0.7))
			else:
				c = c.lightened(clampf(v * 0.25, 0.0, 0.2)).darkened(clampf(-v * 0.3, 0.0, 0.2))
			# Steilhänge zeigen Fels
			c = c.lerp(Color(0.46, 0.41, 0.36), smoothstep(0.86, 0.72, nn.y))
			col[k] = c
	var tiles := ceili(float(n - 1) / TILE)
	for tz in tiles:
		for tx in tiles:
			var x0 := tx * TILE
			var z0 := tz * TILE
			var x1 := mini(x0 + TILE, n - 1)
			var z1 := mini(z0 + TILE, n - 1)
			# ganz unter Wasser: weglassen
			var top := -INF
			for z in range(z0, z1 + 1, 2):
				for x in range(x0, x1 + 1, 2):
					top = maxf(top, H[z * n + x])
			if top < w.sea - 3.0:
				continue
			var c := Vector3((x0 + x1) * 0.5 * w.cell - o, 0, (z0 + z1) * 0.5 * w.cell - o)
			_near.append([_tile(x0, z0, x1, z1, 1, nrm, col, c), c])
			_far.append([_tile(x0, z0, x1, z1, 4, nrm, col, c), c])


func _tile(x0: int, z0: int, x1: int, z1: int, st: int, nrm: PackedVector3Array, col: PackedColorArray, c: Vector3) -> Array:
	var n := w.n
	var o := w.size / 2.0
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var ix := PackedInt32Array()
	var xs := PackedInt32Array()
	var zs := PackedInt32Array()
	for x in range(x0, x1, st):
		xs.append(x)
	xs.append(x1)
	for z in range(z0, z1, st):
		zs.append(z)
	zs.append(z1)
	for z in zs:
		for x in xs:
			var k := z * n + x
			v.append(Vector3(x * w.cell - o - c.x, w.heights[k], z * w.cell - o - c.z))
			nn.append(nrm[k])
			cc.append(col[k])
	var nx := xs.size()
	for z in zs.size() - 1:
		for x in nx - 1:
			var a := z * nx + x
			ix.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
	if st > 1:
		# Schürze gegen Spalten zwischen den Detailstufen
		var ring := PackedInt32Array()
		for x in nx:
			ring.append(x)
		for z in range(1, zs.size()):
			ring.append(z * nx + nx - 1)
		for x in range(nx - 2, -1, -1):
			ring.append((zs.size() - 1) * nx + x)
		for z in range(zs.size() - 2, -1, -1):
			ring.append(z * nx)
		var base := v.size()
		for r in ring:
			v.append(v[r] - Vector3(0, 5, 0))
			nn.append(nn[r])
			cc.append(cc[r])
		for r in ring.size() - 1:
			ix.append_array([ring[r], base + r, ring[r + 1], ring[r + 1], base + r, base + r + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cc
	arr[Mesh.ARRAY_INDEX] = ix
	return arr


# --- Markierungen ------------------------------------------------------------------------------------

func _strip(m: SLMesh, p: SLPath, i: int, j: int, d0: float, d1: float, col: Color, lift := 0.03) -> void:
	var a := p.P[p._i(i)]
	var b := p.P[p._i(j)]
	var ra := p.R[p._i(i)]
	var rb := p.R[p._i(j)]
	var q: Array[Vector3] = [a + ra * d0, a + ra * d1, b + rb * d1, b + rb * d0]
	for k in 4:
		q[k].y = w.terrain_h(q[k].x, q[k].z) + lift
	m.fquad_out(q[0], q[1], q[2], q[3], col, Vector3.UP)


func _build_marks() -> void:
	for p in w.paths:
		if p.marks == "keine":
			continue
		var m := SLMesh.new()
		var last := p.size() if p.closed else p.size() - 1
		var i := 0
		while i < last:
			if m.vcount() > 6000:
				_marks.append(m)
				m = SLMesh.new()
			if p.marks != "strecke":
				# Leitlinie: 4 m Strich, 6 m Lücke – nicht auf Kreuzungen
				if i % 5 < 2 and not (not p.closed and (i < 6 or i > last - 6)):
					_strip(m, p, i, i + 1, -0.07, 0.07, Color(0.86, 0.85, 0.78, 0.8) if not w.night else Color(0.95, 0.8, 0.35, 0.9))
			else:
				# Randsteine rot-weiß innen und am Kurvenausgang
				var c := p.C[p._i(i)]
				var near := maxf(absf(c), maxf(absf(p.C[p._i(i - 4)]), absf(p.C[p._i(i + 4)])))
				if near > 0.012:
					var cc := Color(0.86, 0.14, 0.12) if (i / 1) % 2 == 0 else Color(0.94, 0.94, 0.92)
					for sd: float in [-1.0, 1.0]:
						if absf(c) < 0.05 or signf(c) != sd or p.hw < 0.8 / absf(c):
							_strip(m, p, i, i + 1, sd * (p.hw - 0.15), sd * (p.hw + 0.6), cc, 0.035)
			i += 1
		if p == w.main_path and w.needs_track:
			# Zielflaggen-Karos am Startbogen
			for k in int(p.hw * 2.0):
				for r in 3:
					var a := p.P[p._i(27)] + p.R[p._i(27)] * (k - p.hw + 0.5) + p.dir(27) * (r - 1.0)
					a.y = w.terrain_h(a.x, a.z) + 0.04
					var bs := Basis(p.R[p._i(27)], Vector3.UP, -p.dir(27)) * 0.5
					m.fquad_out(a + bs * Vector3(-1, 0, -1), a + bs * Vector3(1, 0, -1), a + bs * Vector3(1, 0, 1), a + bs * Vector3(-1, 0, 1),
						Color(0.93, 0.93, 0.93) if (k + r) % 2 == 0 else Color(0.06, 0.06, 0.07), Vector3.UP)
		_marks.append(m)
	if w.id == "insel":
		# Landebahn: Mittelstriche und Schwellen
		var m := SLMesh.new()
		var fl := func(x0: float, x1: float, z0: float, z1: float) -> void:
			var y := w.terrain_h((x0 + x1) / 2.0, (z0 + z1) / 2.0) + 0.03
			m.fquad_out(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Color(0.88, 0.88, 0.84, 0.85), Vector3.UP)
		for k in 14:
			fl.call(66.0 + k * 30.0, 82.0 + k * 30.0, -330.4, -329.6)
		for k in 10:
			for x: float in [30.0, 492.0]:
				fl.call(x, x + 16.0, -347.0 + k * 3.6, -345.4 + k * 3.6)
		_marks.append(m)


# --- Einhängen ---------------------------------------------------------------------------------------

## Reiht alle Teile auf; attach_some() hängt sie nach und nach ein. Rückgabe: Zahl der Teile.
func begin_attach() -> int:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	env = SLArt.environment(self, mood)
	_tm = SLArt.terrain(w)
	for e: Array in _near:
		_queue.append(func() -> void: _add_tile(e, 0.0, FAR_LOD))
	for e: Array in _far:
		_queue.append(func() -> void: _add_tile(e, FAR_LOD, 900.0))
	for m: SLMesh in _marks:
		if not m.is_empty():
			_queue.append(func() -> void: _add_mesh(m, SLArt.decal(), 260.0, false))
	for key: Vector2i in _solids:
		_queue.append(func() -> void: _add_mesh(_solids[key], SLArt.lit(), 700.0, true))
	_queue_props()
	if w.sea > -1e8:
		_queue.append(_add_sea)
	if w.night or mood == "abend":
		_queue.append(_add_lamp_glow)
	_queue.append(_add_sky_extras)
	return _queue.size()


## Hängt höchstens `ms` Millisekunden lang Teile ein. Rückgabe: wie viele noch fehlen.
func attach_some(ms := 8.0) -> int:
	var t0 := Time.get_ticks_usec()
	while not _queue.is_empty() and Time.get_ticks_usec() - t0 < ms * 1000.0:
		(_queue.pop_front() as Callable).call()
	if _queue.is_empty():
		_near.clear()
		_far.clear()
		_marks.clear()
		_solids.clear()
	return _queue.size()


func _add_tile(e: Array, r0: float, r1: float) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _tm
	mi.position = e[1]
	mi.visibility_range_begin = r0
	mi.visibility_range_end = r1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _add_mesh(m: SLMesh, mat: Material, reach: float, shadow: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m.commit()
	mi.material_override = mat
	var box := mi.mesh.get_aabb()
	mi.visibility_range_end = reach + box.size.length() * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	tri_count += m.triangle_count()


func _queue_props() -> void:
	var groups := {}
	var fs := 110.0
	for p: Dictionary in w.props:
		var q: Vector3 = p["p"]
		var key := "%s|%d|%d" % [p["kind"], floori(q.x / fs), floori(q.z / fs)]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(p)
	for key: String in groups:
		var list: Array = groups[key]
		_queue.append(func() -> void: _add_props(key.get_slice("|", 0), list))


func _add_props(kind: String, list: Array) -> void:
	var c := Vector3.ZERO
	for p: Dictionary in list:
		c += p["p"]
	c /= list.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = SLProps.mesh_for(kind)
	mm.instance_count = list.size()
	for i in list.size():
		var p: Dictionary = list[i]
		var s: float = p["s"]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p["yaw"]).scaled(Vector3(s, s, s)), (p["p"] as Vector3) - c))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = c
	mi.material_override = SLArt.leaf() if kind.begins_with("baum") or kind in ["busch", "gras", "palme"] else SLArt.lit()
	var reach: float = PROP_RANGE.get(kind, 440.0)
	mi.visibility_range_end = reach + 60.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind == "gras" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


func _add_sea() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	pm.subdivide_width = 8
	pm.subdivide_depth = 8
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position.y = w.sea - 0.05
	mi.material_override = SLArt.water()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Lichtschein der Laternen: Lichtfleck auf der Straße und Schein um die Lampe (additiv, ohne echte Lichter).
func _add_lamp_glow() -> void:
	var pos: Array[Transform3D] = []
	for p: Dictionary in w.props:
		if p["kind"] == "laterne":
			pos.append(Transform3D(Basis(Vector3.UP, p["yaw"]), p["p"]))
	if pos.is_empty():
		return
	var m := SLMesh.new()
	for xf in pos:
		var head := xf * Vector3(1.6, 6.05, 0)
		var g := Vector3(head.x, 0, head.z) + xf.basis.x * 1.2
		var last := 14
		for i in last:
			var a0 := TAU * i / last
			var a1 := TAU * (i + 1) / last
			var rr := 7.5
			var p0 := g + Vector3(cos(a0), 0, sin(a0)) * rr
			var p1 := g + Vector3(cos(a1), 0, sin(a1)) * rr
			var h0 := g + Vector3(cos(a0), 0, sin(a0)) * rr * 0.45
			var h1 := g + Vector3(cos(a1), 0, sin(a1)) * rr * 0.45
			var c := g
			c.y = w.terrain_h(c.x, c.z) + 0.05
			p0.y = w.terrain_h(p0.x, p0.z) + 0.05
			p1.y = w.terrain_h(p1.x, p1.z) + 0.05
			h0.y = w.terrain_h(h0.x, h0.z) + 0.05
			h1.y = w.terrain_h(h1.x, h1.z) + 0.05
			var warm := Color(1.0, 0.72, 0.4)
			m.ftri3(c, h1, h0, Color(warm, 0.3), Color(warm, 0.17), Color(warm, 0.17))
			m.ftri3(h0, h1, p1, Color(warm, 0.17), Color(warm, 0.17), Color(warm, 0.0))
			m.ftri3(h0, p1, p0, Color(warm, 0.17), Color(warm, 0.0), Color(warm, 0.0))
	var mi := MeshInstance3D.new()
	mi.mesh = m.commit()
	var mat := SLArt.glow().duplicate() as ShaderMaterial
	mat.set_shader_parameter("power", 1.7 if w.night else 0.35)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Mond, Sterne und ferne Stadtlichter (Mondpass), sonst Wolken.
func _add_sky_extras() -> void:
	var m := SLMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	if w.night:
		for k in 420:
			var a := rng.randf() * TAU
			var e := rng.randf_range(0.08, 1.45)
			var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * 850.0
			var s := rng.randf_range(1.0, 3.0)
			_quad(m, d, s, Color(0.8, 0.86, 1.0, rng.randf_range(0.3, 1.0)))
		for k in 380:
			var a := rng.randfn(1.2, 0.5)
			var d := Vector3(cos(a), rng.randf_range(-0.075, -0.015), sin(a)) * 800.0
			_quad(m, d, rng.randf_range(1.0, 2.4), Color(1.0, rng.randf_range(0.6, 0.9), 0.45, rng.randf_range(0.4, 1.0)))
		var md := Vector3(0.5, 0.55, -0.67).normalized() * 800.0
		var rt := md.cross(Vector3.UP).normalized()
		var up := rt.cross(md).normalized()
		for i in 28:
			var a0 := TAU * i / 28.0
			var a1 := TAU * (i + 1) / 28.0
			var p0 := md + (rt * cos(a0) + up * sin(a0)) * 38.0
			var p1 := md + (rt * cos(a1) + up * sin(a1)) * 38.0
			m.ftri3(md, p0, p1, Color(1, 0.97, 0.86, 1), Color(0.95, 0.92, 0.8, 1), Color(0.95, 0.92, 0.8, 1))
			m.ftri3(p0, md + (p0 - md) * 2.6, p1, Color(0.6, 0.65, 0.9, 0.35), Color(0, 0, 0, 0), Color(0.6, 0.65, 0.9, 0.35))
			m.ftri3(p1, md + (p0 - md) * 2.6, md + (p1 - md) * 2.6, Color(0.6, 0.65, 0.9, 0.35), Color(0, 0, 0, 0), Color(0, 0, 0, 0))
	else:
		for k in 22:
			var a := rng.randf() * TAU
			var c := Vector3(cos(a) * 780.0, rng.randf_range(110.0, 260.0), sin(a) * 780.0)
			var warm := Color(1.0, 0.98, 0.95) if mood == "tag" else Color(1.0, 0.86, 0.74)
			for q in 5:
				m.fblob(c + Vector3(-sin(a), 0, cos(a)) * (q - 2) * 30.0 + Vector3(0, rng.randf_range(-5, 9), 0), Vector3(36, 13, 36) * rng.randf_range(0.6, 1.2), warm, rng, 0.12, warm.darkened(0.2), false)
	var mi := MeshInstance3D.new()
	mi.name = "Himmelsdeko"
	mi.mesh = m.commit()
	if w.night:
		mi.material_override = SLArt._make("sky_glow", SLArt.GLOW.replace("unshaded;", "unshaded, fog_disabled;"))
	else:
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.vertex_color_use_as_albedo = true
		sm.vertex_color_is_srgb = true
		sm.disable_fog = true
		mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2000.0
	add_child(mi)
	sky_deco = mi


var sky_deco: MeshInstance3D


func _quad(m: SLMesh, d: Vector3, s: float, c: Color) -> void:
	var rt := d.cross(Vector3.UP).normalized() * s
	var up := rt.cross(d).normalized() * s
	m.ftri3(d - rt - up, d + rt - up, d + rt + up, c, c, c)
	m.ftri3(d - rt - up, d + rt + up, d - rt + up, c, c, c)


func update_view(now: float, cam_pos: Vector3) -> void:
	SLArt.leaf().set_shader_parameter("now", now)
	SLArt.water().set_shader_parameter("now", now)
	if sky_deco != null:
		sky_deco.position = Vector3(cam_pos.x, 0, cam_pos.z)
