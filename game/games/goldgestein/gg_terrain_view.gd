class_name GGTerrainView
extends Node3D
## Darstellung der Erde: Gelände, Körner und Brocken, Kettenspuren, Gras, Teich und das Land ringsum.
##
## Gelände: 8 × 8 Blöcke zu 32 m im Raster 0,5 m. Blöcke nahe der Kamera werden durch 16 feine Kacheln (8 m, 12,5 cm)
## ersetzt. Höhen und Farben liegen in Texturfeldern, die GGSoil direkt hochlädt (nur Geändertes, Nahes zuerst); die
## Gitter sind gemeinsam, eine Schürze am Rand verdeckt Spalten zwischen den Detailstufen. Körner und Spuren schreibt
## GGSoil in MultiMeshes – liegt alles still, wird nichts hochgeladen.

const DIR := "res://games/goldgestein/"
const BLOCKS := 8
const BLOCK := 32.0
const FINE := 32                  ## feine Kacheln je Seite der Karte
const TILE := 8.0
const NEAR := 26.0                ## Blöcke näher als das werden fein gezeichnet
const UPLOADS := 8

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque;
uniform vec3 deep : source_color = vec3(0.16, 0.32, 0.30);
uniform vec3 shallow : source_color = vec3(0.36, 0.52, 0.44);
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float t = TIME;
	vec2 p = wpos.xz;
	float w1 = sin(p.x * 0.9 + t * 1.1) * cos(p.y * 0.7 - t * 0.8);
	float w2 = sin(p.x * 2.3 - p.y * 1.7 + t * 1.9);
	vec3 n = normalize(vec3(w1 * 0.08 + w2 * 0.03, 1.0, w2 * 0.05 - w1 * 0.04));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, 0.35 + 0.25 * w2);
	ALPHA = clamp(0.72 + fres * 0.25, 0.0, 0.96);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
"""

## Farbe der unberührten Oberfläche je Art (Reihenfolge wie GGTerrain.VK)
const COLORS := [
	Color8(84, 98, 50),    # Gras
	Color8(68, 60, 42),     # Waldboden
	Color8(114, 104, 88),  # Weg
	Color8(122, 107, 84),  # Sohle/Berme (heller Kies)
	Color8(112, 105, 96),  # Fels
	Color8(116, 88, 60),    # Abraum gewachsen
	Color8(168, 128, 66),   # Goldkies gewachsen
	Color8(104, 82, 58),    # Abraum lose
	Color8(168, 128, 66),   # Goldkies lose
	Color8(140, 134, 124),  # Waschberge
	Color8(142, 124, 90),  # Sand
	Color8(78, 66, 50),     # Schlamm
	Color8(122, 120, 115),  # Beton
	Color8(110, 107, 103),  # Fels frisch
]
## Farben der Schichten – dieselben wie in erde.hpp
const C_TOP := Color(0.335, 0.250, 0.170)
const C_LEHM := Color(0.455, 0.345, 0.235)
const C_KIES := Color(0.690, 0.525, 0.270)
const C_FELS := Color(0.43, 0.42, 0.405)

var terrain: GGTerrain
var soil: GGSoil
var near_mat: ShaderMaterial
var far_mat: ShaderMaterial
var blocks: Array[MeshInstance3D] = []
var fine := {}                    ## Nummer der feinen Kachel → MeshInstance3D (entsteht beim ersten Gebrauch)
var water: MeshInstance3D
var grass: MultiMeshInstance3D
var uploads := 0                  ## Statistik
var lod_scale := 1.0
var _near_lods: Array[ArrayMesh] = []
var _far_lods: Array[ArrayMesh] = []
var _fine_lod := {}
var _block_near := PackedByteArray()
var _rids: Array[RID] = []
var _grains: Array[MultiMeshInstance3D] = []
var _meadow := PackedByteArray()  ## je 16-m-Feld: Wiese in der Nähe
var _tick := 0
var _hills := FastNoiseLite.new()


static func tex(n: String) -> Texture2D:
	return load(DIR + "tex/%s.png" % n)


static func shader_mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "shaders/%s.gdshader" % n)
	return m


func build(t: GGTerrain) -> void:
	terrain = t
	soil = t.soil
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_textures()
	_tiles()
	_build_grains()
	_build_grass()
	_build_water()
	_build_surroundings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if soil != null:
			soil.set_textures(RID(), RID(), RID(), RID())
			soil.set_meshes(RID(), RID(), RID())
		for r in _rids:
			RenderingServer.free_rid(r)
		_rids.clear()


# --- Gelände --------------------------------------------------------------------------------------------------

func _textures() -> void:
	var maps := _map_textures()
	near_mat = shader_mat("boden_nah")
	far_mat = shader_mat("boden_fern")
	for far in 2:
		for color in 2:
			_rids.append(RenderingServer.texture_2d_layered_create(soil.create_images(color == 1, far == 1), RenderingServer.TEXTURE_LAYERED_2D_ARRAY))
	soil.set_textures(_rids[0], _rids[1], _rids[2], _rids[3])
	var wr := terrain.water_rect
	for i in 2:
		var m: ShaderMaterial = [near_mat, far_mat][i]
		RenderingServer.material_set_param(m.get_rid(), "hmap", _rids[i * 2])
		RenderingServer.material_set_param(m.get_rid(), "cmap", _rids[i * 2 + 1])
		for n: String in ["soil", "cut", "grass", "noise"]:
			m.set_shader_parameter(n + "_tex", tex(n))
		for k: String in maps:
			m.set_shader_parameter(k, maps[k])
		m.set_shader_parameter("c_top", C_TOP)
		m.set_shader_parameter("c_lehm", C_LEHM)
		m.set_shader_parameter("c_kies", C_KIES)
		m.set_shader_parameter("c_fels", C_FELS)
		m.set_shader_parameter("water_y", terrain.water_y)
		m.set_shader_parameter("water_rect", Vector4(wr.position.x, wr.position.y, wr.end.x, wr.end.y))


## Karte der unberührten Oberfläche: Farbe, Anteile (Wiese, Beton, Fels, Waldboden) und Tiefe der Schichten
func _map_textures() -> Dictionary:
	var t := terrain
	var np := GGTerrain.NP
	var count := np * np
	var col := PackedByteArray()
	var art := PackedByteArray()
	var tief := PackedFloat32Array()
	col.resize(count * 4)
	art.resize(count * 4)
	tief.resize(count * 2)
	_meadow.resize(256)
	for k in count:
		var kd := t.skind[k]
		var c: Color = COLORS[kd]
		col[k * 4] = c.r8
		col[k * 4 + 1] = c.g8
		col[k * 4 + 2] = c.b8
		col[k * 4 + 3] = 255
		art[k * 4] = 255 if kd == GGTerrain.VK.GRAS else 0
		art[k * 4 + 1] = 255 if kd == GGTerrain.VK.BETON else 0
		art[k * 4 + 2] = 255 if kd == GGTerrain.VK.FELS else 0
		art[k * 4 + 3] = 255 if kd == GGTerrain.VK.WALDBODEN else 0
		tief[k * 2] = t.nat0[k] - t.pay[k]
		tief[k * 2 + 1] = t.nat0[k] - t.base[k]
		if kd == GGTerrain.VK.GRAS:
			_meadow[mini(k / np / 32, 15) * 16 + mini(k % np / 32, 15)] = 1
	var ci := Image.create_from_data(np, np, false, Image.FORMAT_RGBA8, col)
	var ai := Image.create_from_data(np, np, false, Image.FORMAT_RGBA8, art)
	ci.generate_mipmaps()
	ai.generate_mipmaps()
	var ti := Image.create_from_data(np, np, false, Image.FORMAT_RGF, tief.to_byte_array())
	return {"karte": ImageTexture.create_from_image(ci), "art": ImageTexture.create_from_image(ai), "schicht": ImageTexture.create_from_image(ti)}


## Gitter mit nach unten gezogener Schürze. VERTEX.y = Tiefe der Schürze
func _grid(step: int, cell: float, mat: Material) -> ArrayMesh:
	var n := 64 / step
	var w := n + 3
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in range(-1, n + 2):
		for i in range(-1, n + 2):
			var sk := i < 0 or j < 0 or i > n or j > n
			v.append(Vector3(clampi(i, 0, n) * step * cell, (-0.6 - 1.2 * step * cell) if sk else 0.0, clampi(j, 0, n) * step * cell))
	for j in w - 1:
		for i in w - 1:
			var a := j * w + i
			if (i + j) & 1:
				idx.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
			else:
				idx.append_array([a, a + 1, a + w + 1, a, a + w + 1, a + w])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	return m


func _tiles() -> void:
	for s: int in [1, 2, 4]:
		_near_lods.append(_grid(s, TILE / 64.0, near_mat))
		_far_lods.append(_grid(s, BLOCK / 64.0, far_mat))
	_block_near.resize(BLOCKS * BLOCKS)
	for b in BLOCKS * BLOCKS:
		var mi := MeshInstance3D.new()
		mi.mesh = _far_lods[1]
		mi.position = Vector3(GGTerrain.X0 + (b % BLOCKS) * BLOCK, 0, GGTerrain.Z0 + (b / BLOCKS) * BLOCK)
		add_child(mi)
		blocks.append(mi)
		_bounds(-1 - b)


func _bounds(t: int) -> void:
	var far := t < 0
	var mi: MeshInstance3D = blocks[-1 - t] if far else fine.get(t)
	if mi == null:
		return
	var b: Vector2 = soil.far_bounds(-1 - t) if far else soil.tile_bounds(t)
	var s := BLOCK if far else TILE
	mi.custom_aabb = AABB(Vector3(0, b.x - 1.2, 0), Vector3(s, b.y - b.x + 1.5, s))


func _fine_tile(t: int) -> MeshInstance3D:
	if fine.has(t):
		return fine[t]
	var mi := MeshInstance3D.new()
	mi.mesh = _near_lods[2]
	mi.position = Vector3(GGTerrain.X0 + (t % FINE) * TILE, 0, GGTerrain.Z0 + (t / FINE) * TILE)
	add_child(mi)
	fine[t] = mi
	_fine_lod[t] = 2
	_bounds(t)
	return mi


static func _dist(cam: Vector3, p: Vector3, size: float) -> float:
	var h := size * 0.5
	var dx := maxf(absf(cam.x - p.x - h) - h, 0.0)
	var dz := maxf(absf(cam.z - p.z - h) - h, 0.0)
	return sqrt(dx * dx + dz * dz)


func _choose_lods(cam: Vector3) -> void:
	var lift := maxf(0.0, cam.y - 30.0) * 0.8       # aus der Höhe genügt das grobe Raster
	for b in blocks.size():
		var mi := blocks[b]
		var d := (_dist(cam, mi.position, BLOCK) + lift) / lod_scale
		var near := d < NEAR + (4.0 if _block_near[b] else 0.0)
		if near != (_block_near[b] == 1):
			_block_near[b] = 1 if near else 0
			mi.visible = not near
			for q in 16:
				_fine_tile((b / BLOCKS * 4 + q / 4) * FINE + b % BLOCKS * 4 + q % 4).visible = near
		if near:
			for q in 16:
				var t := (b / BLOCKS * 4 + q / 4) * FINE + b % BLOCKS * 4 + q % 4
				var f: MeshInstance3D = fine[t]
				var df := (_dist(cam, f.position, TILE) + lift) / lod_scale
				var l := 0 if df < 10.0 else (1 if df < 22.0 else 2)
				if l != int(_fine_lod[t]):
					_fine_lod[t] = l
					f.mesh = _near_lods[l]
		else:
			mi.mesh = _far_lods[0 if d < 55.0 else (1 if d < 140.0 else 2)]


# --- Körner, Brocken, Spuren ----------------------------------------------------------------------------------

## Erdklumpen mit Radius 1: Kugel aus Dreiecken, mit Rauschen verbeult
static func lump_mesh(smooth: bool, bump: float, seed_: int) -> ArrayMesh:
	var g := (1.0 + sqrt(5.0)) * 0.5
	var o := PackedVector3Array()
	var tri: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for q: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g),
			Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]:
		o.append(q.normalized())
	if smooth:
		var mid := {}
		var out := []
		for t: Array in tri:
			var m := []
			for e in 3:
				var a: int = t[e]
				var b: int = t[(e + 1) % 3]
				var key := mini(a, b) * 1000 + maxi(a, b)
				if not mid.has(key):
					mid[key] = o.size()
					o.append((o[a] + o[b]).normalized())
				m.append(mid[key])
			out.append_array([[t[0], m[0], m[2]], [t[1], m[1], m[0]], [t[2], m[2], m[1]], [m[0], m[1], m[2]]])
		tri = out
	var fn := FastNoiseLite.new()
	fn.seed = seed_
	fn.frequency = 1.1
	fn.fractal_octaves = 2
	for i in o.size():
		o[i] *= 1.0 + bump * clampf(fn.get_noise_3dv(o[i]) * 2.4, -1, 1)
	var nor := PackedVector3Array()
	nor.resize(o.size())
	var idx := PackedInt32Array()
	for t: Array in tri:
		var n := (o[t[1]] - o[t[0]]).cross(o[t[2]] - o[t[0]])
		for i: int in t:
			nor[i] += n
		idx.append_array([t[0], t[2], t[1]])
	for i in o.size():
		nor[i] = (nor[i].normalized() + o[i].normalized() * 0.3).normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


func _multi(mesh: Mesh, room: int, colors: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = room
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.custom_aabb = AABB(Vector3(-130, -20, -130), Vector3(260, 60, 260))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


func _build_grains() -> void:
	var mat := shader_mat("grain")
	mat.set_shader_parameter("soil_tex", tex("soil"))
	var room := soil.grain_room()
	for i in 2:
		var m := lump_mesh(i == 0, 0.24, 3 + i)
		m.surface_set_material(0, mat)
		var n := _multi(m, room[i], true)
		n.multimesh.visible_instance_count = 0
		if i == 0:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_grains.append(n)
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.03, 0.20)                   # die Breite der Kette steckt im Maßstab der Spur
	var mm := shader_mat("mark")
	mm.render_priority = -2
	pm.material = mm
	var marks := _multi(pm, soil.mark_room(), false)
	var z := PackedFloat32Array()
	z.resize(soil.mark_room() * 12)
	marks.multimesh.buffer = z
	soil.set_meshes(_grains[0].multimesh.get_rid(), _grains[1].multimesh.get_rid(), marks.multimesh.get_rid())


# --- Gras, Teich, Umland --------------------------------------------------------------------------------------

func _build_grass() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for b in 6:
		var a := r.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * r.randf_range(0.010, 0.017)
		var o := d * r.randf_range(0.0, 0.11)
		var h := r.randf_range(0.16, 0.34)
		var ln := r.randf_range(0.04, 0.16)
		var p0 := o - s
		var p1 := o + s
		var m0 := o + d * ln * 0.35 - s * 0.7 + Vector3.UP * h * 0.6
		var m1 := m0 + s * 1.4
		var t := o + d * ln + Vector3.UP * h
		for q: Array in [[p0, 0.0], [p1, 0.0], [m1, 0.6], [p0, 0.0], [m1, 0.6], [m0, 0.6], [m0, 0.6], [m1, 0.6], [t, 1.0]]:
			st.set_uv(Vector2(0, q[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(q[0])
	var mat := shader_mat("gras")
	mat.set_shader_parameter("noise_tex", tex("noise"))
	mat.set_shader_parameter("art", near_mat.get_shader_parameter("art"))
	RenderingServer.material_set_param(mat.get_rid(), "hmap", _rids[2])
	var n := 84
	grass = _multi(st.commit(), n * n, false)
	grass.material_override = mat
	grass.custom_aabb = AABB(Vector3(-200, -60, -200), Vector3(400, 160, 400))
	grass.visible = false
	for k in n * n:
		var p := Vector3((k % n + r.randf()) * 36.0 / n - 18.0, 0, (k / n + r.randf()) * 36.0 / n - 18.0)
		grass.multimesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.7, 1.25)), p))


func _near_meadow(cam: Vector3) -> bool:
	for dz: float in [-16.0, 0.0, 16.0]:
		for dx: float in [-16.0, 0.0, 16.0]:
			var i := int(floorf((cam.x + dx + 128.0) / 16.0))
			var j := int(floorf((cam.z + dz + 128.0) / 16.0))
			if i >= 0 and j >= 0 and i < 16 and j < 16 and _meadow[j * 16 + i]:
				return true
	return false


func _build_water() -> void:
	var r := terrain.water_rect
	var pm := PlaneMesh.new()
	pm.size = r.size
	water = MeshInstance3D.new()
	water.name = "Teich"
	water.mesh = pm
	water.position = Vector3(r.get_center().x, terrain.water_y, r.get_center().y)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = WATER_SHADER
	water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## Höhe des Landes außerhalb der Karte: schließt am Rand an und läuft in sanfte Hügel aus
func outer_height(x: float, z: float) -> float:
	var h := terrain.nat0
	var i := clampi(int(roundf((x - GGTerrain.X0) / GGTerrain.RES)), 0, GGTerrain.N)
	var j := clampi(int(roundf((z - GGTerrain.Z0) / GGTerrain.RES)), 0, GGTerrain.N)
	var d := maxf(absf(x), absf(z)) - 128.0
	return lerpf(h[j * GGTerrain.NP + i], 15.0 + _hills.get_noise_2d(x, z) * minf(26.0, d * 0.12), smoothstep(0.0, 60.0, d))


func _build_surroundings() -> void:
	_hills.seed = 5
	_hills.frequency = 0.006
	var mat := shader_mat("umland")
	mat.set_shader_parameter("grass_tex", tex("grass"))
	mat.set_shader_parameter("noise_tex", tex("noise"))
	for ring: Array in [[128.0, 192.0, 4.0], [192.0, 832.0, 32.0]]:
		var inner: float = ring[0]
		var outer: float = ring[1]
		var step: float = ring[2]
		var n := int(outer * 2.0 / step)
		var w := n + 1
		var hh := PackedFloat32Array()
		for j in w:
			for i in w:
				hh.append(outer_height(i * step - outer, j * step - outer))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in w:
			for i in w:
				var hx := hh[j * w + mini(i + 1, n)] - hh[j * w + maxi(i - 1, 0)]
				var hz := hh[mini(j + 1, n) * w + i] - hh[maxi(j - 1, 0) * w + i]
				st.set_normal(Vector3(-hx, 2.0 * step, -hz).normalized())
				st.add_vertex(Vector3(i * step - outer, hh[j * w + i], j * step - outer))
		for j in n:
			for i in n:
				if maxf(absf((i + 0.5) * step - outer), absf((j + 0.5) * step - outer)) < inner:
					continue
				var a := j * w + i
				for q: int in [a, a + 1, a + w, a + 1, a + w + 1, a + w]:
					st.add_index(q)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if inner > 128.0:
			mi.position.y = -0.4
		add_child(mi)


# --- Je Bild --------------------------------------------------------------------------------------------------

func update_view(cam: Vector3) -> void:
	for t in soil.upload(cam, UPLOADS):
		_bounds(t)
		uploads += 1
	var shown: Vector2i = soil.draw(Engine.get_physics_interpolation_fraction(), cam)
	_grains[0].visible = shown.x > 0
	_grains[1].visible = shown.y > 0
	if _tick % 8 == 0:
		_choose_lods(cam)
		grass.visible = _near_meadow(cam) and cam.y < 45.0
	_tick += 1
	if grass.visible:
		(grass.material_override as ShaderMaterial).set_shader_parameter("center", cam)


## Alles neu hochladen (nach dem Laden oder Zurücksetzen).
func refresh_all(cam: Vector3) -> void:
	soil.redraw()
	for t in soil.upload(cam, 99999):
		_bounds(t)
	_tick = 0
