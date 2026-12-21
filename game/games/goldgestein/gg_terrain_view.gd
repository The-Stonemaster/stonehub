class_name GGTerrainView
extends Node3D
## Darstellung des verformbaren Geländes: 8 × 8 Kacheln zu je 32 m (64 × 64 Felder), vier Detailstufen
## (0,5 / 1 / 2 / 4 m) nach Abstand zur Kamera, dazu Schürzen an den Rändern gegen Spalten zwischen den Stufen.
## Alle Kacheln teilen sich dieselben Gitter; ein Shader setzt die Höhe aus einer Gleitkomma-Textur je Kachel
## (65 × 65) und die Farbe aus einer Art-Textur. Facetten (Low Poly): Normale je Dreieck aus den Ableitungen,
## Farbe je Dreieck („flat“), Ecken leicht versetzt. Nur geänderte Kacheln werden neu hochgeladen.

const LOD_STEPS := [1, 2, 4, 8]
const LOD_DIST := [46.0, 98.0, 170.0]
const SKIRT := 1.6
const UPLOADS_PER_FRAME := 6

const SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D h_tex : filter_nearest, repeat_disable;
uniform sampler2D k_tex : filter_nearest, repeat_disable;
uniform vec2 tile_idx;
uniform float res = 0.5;
uniform float skirt = 1.6;
uniform float water_y = -0.45;
uniform vec3 palette[16];
varying flat vec3 v_col;
varying float v_wet;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	ivec2 ij = ivec2(UV + 0.5);
	float h = texelFetch(h_tex, ij, 0).r;
	int kd = int(texelFetch(k_tex, ij, 0).r * 255.0 + 0.5);
	vec2 g = tile_idx + vec2(ij);
	float h1 = hash(g);
	float h2 = hash(g + vec2(31.7, 11.3));
	VERTEX.xz += (vec2(h1, h2) - 0.5) * 0.22 * res;
	VERTEX.y = h - COLOR.r * skirt;
	vec3 c = palette[clamp(kd, 0, 15)];
	c *= 0.88 + 0.24 * hash(g + vec2(7.1, 3.3));
	v_col = c;
	v_wet = clamp((water_y + 0.25 - h) * 3.0, 0.0, 1.0);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	ALBEDO = v_col * (1.0 - v_wet * 0.35);
	ROUGHNESS = mix(0.95, 0.5, v_wet);
	SPECULAR = 0.25;
}
"""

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

## sRGB-Farben je sichtbarer Art (Reihenfolge wie GGTerrain.VK)
const COLORS := [
	Color8(98, 130, 60),    # Gras
	Color8(80, 98, 54),     # Waldboden
	Color8(124, 114, 98),   # Weg
	Color8(170, 154, 128),  # Sohle/Berme (heller Kies)
	Color8(140, 130, 118),  # Fels
	Color8(120, 96, 70),    # Abraum gewachsen
	Color8(188, 152, 92),   # Goldkies gewachsen
	Color8(106, 86, 64),    # Abraum lose
	Color8(178, 142, 80),   # Goldkies lose
	Color8(178, 174, 162),  # Waschberge
	Color8(200, 182, 134),  # Sand
	Color8(90, 80, 64),     # Schlamm
	Color8(152, 152, 148),  # Beton
	Color8(168, 160, 148),  # Fels frisch
]

var terrain: GGTerrain
var tiles: Array[MeshInstance3D] = []
var lods: Array[ArrayMesh] = []
var tile_lod := PackedInt32Array()
var mats: Array[ShaderMaterial] = []
var h_img: Array[Image] = []
var k_img: Array[Image] = []
var h_tex: Array[ImageTexture] = []
var k_tex: Array[ImageTexture] = []
var water: MeshInstance3D
var uploads := 0                     ## Statistik
var _shader: Shader
var _palette := PackedVector3Array()


func build(t: GGTerrain) -> void:
	terrain = t
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shader = Shader.new()
	_shader.code = SHADER
	for c: Color in COLORS:
		var l := c.srgb_to_linear()
		_palette.append(Vector3(l.r, l.g, l.b))
	while _palette.size() < 16:
		_palette.append(Vector3(1, 0, 1))
	for s: int in LOD_STEPS:
		lods.append(_grid_mesh(s))
	var n := GGTerrain.TILES
	tile_lod.resize(n * n)
	for tj in n:
		for ti in n:
			var mi := MeshInstance3D.new()
			mi.name = "Kachel_%d_%d" % [ti, tj]
			mi.position = Vector3(GGTerrain.X0 + ti * GGTerrain.TILE * GGTerrain.RES, 0.0,
				GGTerrain.Z0 + tj * GGTerrain.TILE * GGTerrain.RES)
			mi.mesh = lods[3]
			var mat := ShaderMaterial.new()
			mat.shader = _shader
			mat.set_shader_parameter("tile_idx", Vector2(ti * GGTerrain.TILE, tj * GGTerrain.TILE))
			mat.set_shader_parameter("res", GGTerrain.RES)
			mat.set_shader_parameter("skirt", SKIRT)
			mat.set_shader_parameter("water_y", t.water_y)
			mat.set_shader_parameter("palette", _palette)
			var hi := Image.create(GGTerrain.TILE + 1, GGTerrain.TILE + 1, false, Image.FORMAT_RF)
			var ki := Image.create(GGTerrain.TILE + 1, GGTerrain.TILE + 1, false, Image.FORMAT_R8)
			var ht := ImageTexture.create_from_image(hi)
			var kt := ImageTexture.create_from_image(ki)
			mat.set_shader_parameter("h_tex", ht)
			mat.set_shader_parameter("k_tex", kt)
			mi.material_override = mat
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(mi)
			tiles.append(mi)
			mats.append(mat)
			h_img.append(hi)
			k_img.append(ki)
			h_tex.append(ht)
			k_tex.append(kt)
			tile_lod[tj * n + ti] = 3
	for i in tiles.size():
		_upload(i)
	t.tile_dirty.fill(0)
	t.dirty_count = 0
	_build_water()


## Gitter für eine Detailstufe (step Felder je Kante), Ecken: UV = Index des Punkts in der Kachel.
func _grid_mesh(step: int) -> ArrayMesh:
	var m := GGTerrain.TILE / step
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var r := GGTerrain.RES
	for j in m + 1:
		for i in m + 1:
			verts.append(Vector3(i * step * r, 0.0, j * step * r))
			uvs.append(Vector2(i * step, j * step))
			cols.append(Color(0, 0, 0))
	for j in m:
		for i in m:
			var a := j * (m + 1) + i
			# abwechselnde Diagonale – unregelmäßigere Facetten
			if (i + j) % 2 == 0:
				idx.append_array([a, a + 1, a + m + 1, a + 1, a + m + 2, a + m + 1])
			else:
				idx.append_array([a, a + 1, a + m + 2, a, a + m + 2, a + m + 1])
	# Schürzen: Randpunkte doppelt, nach unten versetzt (COLOR.r = 1)
	var edges := [[], [], [], []]
	for s in m + 1:
		edges[0].append(s)                         # oben (j = 0), i steigt
		edges[1].append(s * (m + 1) + m)           # rechts (i = m), j steigt
		edges[2].append(m * (m + 1) + (m - s))     # unten (j = m), i fällt
		edges[3].append((m - s) * (m + 1))         # links (i = 0), j fällt
	for e: Array in edges:
		var first := verts.size()
		for v: int in e:
			verts.append(verts[v])
			uvs.append(uvs[v])
			cols.append(Color(1, 0, 0))
		for s in e.size() - 1:
			var a: int = e[s]
			var b: int = e[s + 1]
			var a2 := first + s
			var b2 := first + s + 1
			# Umlauf außen herum im Uhrzeigersinn von oben → Schürze zeigt nach außen
			idx.append_array([a, a2, b, b, a2, b2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	var nrm := PackedVector3Array()
	nrm.resize(verts.size())
	nrm.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var size := GGTerrain.TILE * r
	mesh.custom_aabb = AABB(Vector3(-0.5, -6.0, -0.5), Vector3(size + 1.0, 30.0, size + 1.0))
	return mesh


func _upload(ti: int) -> void:
	var t := terrain
	var n := GGTerrain.TILES
	var tx := ti % n
	var tz := ti / n
	var w := GGTerrain.TILE + 1
	var i0 := tx * GGTerrain.TILE
	var j0 := tz * GGTerrain.TILE
	var hf := PackedFloat32Array()
	var kb := PackedByteArray()
	for j in w:
		var k0 := (j0 + j) * GGTerrain.NP + i0
		hf.append_array(t.h.slice(k0, k0 + w))
		kb.append_array(t.vk.slice(k0, k0 + w))
	h_img[ti].set_data(w, w, false, Image.FORMAT_RF, hf.to_byte_array())
	k_img[ti].set_data(w, w, false, Image.FORMAT_R8, kb)
	h_tex[ti].update(h_img[ti])
	k_tex[ti].update(k_img[ti])
	uploads += 1


func _build_water() -> void:
	var t := terrain
	var r := t.water_rect
	var pm := PlaneMesh.new()
	pm.size = r.size
	pm.subdivide_width = 4
	pm.subdivide_depth = 4
	water = MeshInstance3D.new()
	water.name = "Teich"
	water.mesh = pm
	water.position = Vector3(r.get_center().x, t.water_y, r.get_center().y)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	mat.shader = sh
	water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(water)


## Je Bild: geänderte Kacheln hochladen, Detailstufen nach Kameraabstand wählen.
func update_view(cam_pos: Vector3) -> void:
	var t := terrain
	if t.dirty_count > 0:
		var done := 0
		for i in tiles.size():
			if t.tile_dirty[i] == 0:
				continue
			# nahe Kacheln zuerst – ferne dürfen ein paar Bilder warten
			if done >= UPLOADS_PER_FRAME:
				break
			t.tile_dirty[i] = 0
			t.dirty_count -= 1
			_upload(i)
			done += 1
	var n := GGTerrain.TILES
	var size := GGTerrain.TILE * GGTerrain.RES
	for i in tiles.size():
		var x0 := GGTerrain.X0 + (i % n) * size
		var z0 := GGTerrain.Z0 + (i / n) * size
		var dx := maxf(0.0, maxf(x0 - cam_pos.x, cam_pos.x - (x0 + size)))
		var dz := maxf(0.0, maxf(z0 - cam_pos.z, cam_pos.z - (z0 + size)))
		var d := sqrt(dx * dx + dz * dz) + maxf(0.0, cam_pos.y - 25.0) * 0.6
		var cur := tile_lod[i]
		var want := 3
		for l in LOD_DIST.size():
			if d < float(LOD_DIST[l]) + (4.0 if l >= cur else -4.0):
				want = l
				break
		if want != cur:
			tile_lod[i] = want
			tiles[i].mesh = lods[want]


## Dreiecke der gerade gewählten Detailstufen (Statistik, Tests).
func triangle_count() -> int:
	var tri := 0
	for i in tiles.size():
		var m := GGTerrain.TILE / int(LOD_STEPS[tile_lod[i]])
		tri += m * m * 2 + 8 * m
	return tri
