class_name TRMudField
extends RefCounted
## Verformbares Schlammfeld: rechteckiges Raster (Punkte im Abstand RES) über festem Boden.
##
## Je Rasterpunkt:  fester Boden firm · Schlammdicke d0 (Spiegel − Boden) · Verdichtung z (0 … d0) ·
## Wall b (seitlich verdrängter Schlamm) · kleine Unebenheiten lump.
## Oberfläche = max(firm, Spiegel + lump + b − z).
##
## Ein Rad drückt den Schlamm unter seiner Aufstandsfläche zusammen, bis die Tragfähigkeit
## σ(z) = σ0 + k_c · z dem Reifendruck entspricht (schwere Fahrzeuge sinken tiefer). Dreht das Rad
## durch, gräbt es sich zusätzlich ein – bis auf den festen Boden. Ein Teil des verdrängten
## Schlamms wird als Wall neben der Spur abgelegt. Die Spuren bleiben, solange man im Spiel ist.
##
## Darstellung: ein feines Gitter auf Spiegelhöhe; ein Shader verschiebt die Punkte um den Wert
## aus einer Gleitkomma-Textur (eine Zelle pro Rasterpunkt). Die Textur wird nur hochgeladen,
## wenn sich etwas verändert hat.

const RES := 0.2
const SINK_RATE := 0.6      ## m/s – so schnell gibt der Schlamm unter Last nach
const DIG_RATE := 0.03      ## m je (m/s Schlupf) und Sekunde
const BERM_W := 0.3         ## Breite des Walls neben der Spur
const BERM_SHARE := 0.45    ## Anteil des verdrängten Schlamms, der zum Wall wird
const BERM_MAX := 0.22

var name := ""
var origin := Vector2.ZERO  ## (x, z) des Rasterpunkts (0, 0)
var nx := 0
var nz := 0
var level := 0.0            ## Schlammspiegel
var sigma0 := 16000.0       ## Tragfähigkeit der frischen Oberfläche (Pa)
var k_c := 150000.0         ## Zunahme der Tragfähigkeit je Meter Verdichtung (Pa/m)

var firm := PackedFloat32Array()
var d0 := PackedFloat32Array()
var z := PackedFloat32Array()
var b := PackedFloat32Array()
var lump := PackedFloat32Array()
var s := PackedFloat32Array()     ## Oberfläche (Physik)
var vis := PackedFloat32Array()   ## Verschiebung gegenüber dem Spiegel (Darstellung)

var dirty := false
var image: Image
var texture: ImageTexture
var mesh_instance: MeshInstance3D
var _side := PackedInt32Array()


## rect: x, z, Breite, Tiefe in Metern. firm_height(x, z) liefert die Höhe des festen Bodens.
func setup(field_name: String, rect: Rect2, spiegel: float, soft_sigma0: float, soft_kc: float,
		firm_height: Callable, seed_value: int) -> void:
	name = field_name
	origin = rect.position
	nx = int(ceil(rect.size.x / RES)) + 1
	nz = int(ceil(rect.size.y / RES)) + 1
	level = spiegel
	sigma0 = soft_sigma0
	k_c = soft_kc
	var count := nx * nz
	for arr in [firm, d0, z, b, lump, s, vis]:
		arr.resize(count)
	z.fill(0.0)
	b.fill(0.0)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.45
	for j in nz:
		for i in nx:
			var k := j * nx + i
			var x := origin.x + i * RES
			var zz := origin.y + j * RES
			var f: float = firm_height.call(x, zz)
			firm[k] = f
			d0[k] = maxf(0.0, level - f)
			# kleine Klumpen, zum Rand hin flacher
			lump[k] = noise.get_noise_2d(x, zz) * 0.035 * clampf(d0[k] / 0.25, 0.0, 1.0)
			_refresh(k)


func contains(x: float, zz: float) -> bool:
	return x >= origin.x and zz >= origin.y and x <= origin.x + (nx - 1) * RES and zz <= origin.y + (nz - 1) * RES


## Höhe der Schlammoberfläche (bilinear); NAN außerhalb des Felds.
func surface(x: float, zz: float) -> float:
	return _bilinear(s, x, zz)


## Schlammdicke ursprünglich (bilinear); 0 außerhalb.
func thickness(x: float, zz: float) -> float:
	var t := _bilinear(d0, x, zz)
	return 0.0 if is_nan(t) else t


## Unverformte Oberfläche (frischer Schlamm) an dieser Stelle.
func fresh(x: float, zz: float) -> float:
	var f := _bilinear(firm, x, zz)
	var d := _bilinear(d0, x, zz)
	if is_nan(f):
		return NAN
	return f + d


## Wie tief die Oberfläche hier gegenüber frischem Schlamm eingedrückt ist (für Tests und Anzeige).
func rut_depth(x: float, zz: float) -> float:
	var zz_v := _bilinear(z, x, zz)
	return 0.0 if is_nan(zz_v) else zz_v


func normal(x: float, zz: float) -> Vector3:
	var e := 0.25
	var hx0 := surface(x - e, zz)
	var hx1 := surface(x + e, zz)
	var hz0 := surface(x, zz - e)
	var hz1 := surface(x, zz + e)
	if is_nan(hx0) or is_nan(hx1) or is_nan(hz0) or is_nan(hz1):
		return Vector3.UP
	return Vector3((hx0 - hx1) / (2.0 * e), 1.0, (hz0 - hz1) / (2.0 * e)).normalized()


func _bilinear(arr: PackedFloat32Array, x: float, zz: float) -> float:
	var fx := (x - origin.x) / RES
	var fz := (zz - origin.y) / RES
	if fx < 0.0 or fz < 0.0 or fx > nx - 1 or fz > nz - 1:
		return NAN
	var i := mini(int(fx), nx - 2)
	var j := mini(int(fz), nz - 2)
	var tx := fx - i
	var tz := fz - j
	var k := j * nx + i
	var a := lerpf(arr[k], arr[k + 1], tx)
	var c := lerpf(arr[k + nx], arr[k + nx + 1], tx)
	return lerpf(a, c, tz)


func _refresh(k: int) -> void:
	var top := level + lump[k] + b[k] - z[k]
	s[k] = maxf(firm[k], top)
	if d0[k] > 0.0:
		vis[k] = maxf(top - level, firm[k] - level + 0.02)
	else:
		vis[k] = lump[k] - 0.05


## Ein Rad (oder etwas anderes) drückt auf den Schlamm.
## (cx, cz) Mitte der Aufstandsfläche, (fx, fz) Rollrichtung (Einheitsvektor), Halbbreite / Halblänge,
## pressure Flächenpressung in Pa, slip Schlupfgeschwindigkeit in m/s.
## bottom: Höhe der Reifenunterkante – Schlamm unter der Aufstandsfläche, der höher liegt, wird
## bis dorthin weggedrückt (die Spur folgt dem Rad).
func press(cx: float, cz: float, fx: float, fz: float, half_w: float, half_l: float,
		pressure: float, slip: float, dt: float, bottom := INF) -> void:
	var zeq := maxf(0.0, (pressure - sigma0) / k_c)
	var sink := SINK_RATE * dt
	var plow := SINK_RATE * 3.0 * dt
	var dig := DIG_RATE * maxf(0.0, slip - 0.6) * dt
	if zeq <= 0.0 and dig <= 0.0 and bottom == INF:
		return
	var rx := -fz
	var rz := fx
	var ext_x := absf(fx) * half_l + absf(rx) * (half_w + BERM_W)
	var ext_z := absf(fz) * half_l + absf(rz) * (half_w + BERM_W)
	var i0 := maxi(0, int(floor((cx - ext_x - origin.x) / RES)))
	var i1 := mini(nx - 1, int(ceil((cx + ext_x - origin.x) / RES)))
	var j0 := maxi(0, int(floor((cz - ext_z - origin.y) / RES)))
	var j1 := mini(nz - 1, int(ceil((cz + ext_z - origin.y) / RES)))
	if i0 > i1 or j0 > j1:
		return
	var removed := 0.0
	_side.clear()
	for j in range(j0, j1 + 1):
		var pz := origin.y + j * RES - cz
		for i in range(i0, i1 + 1):
			var px := origin.x + i * RES - cx
			var u := px * fx + pz * fz
			if absf(u) > half_l:
				continue
			var k := j * nx + i
			if d0[k] <= 0.0:
				continue
			var aw := absf(px * rx + pz * rz)
			if aw <= half_w:
				var zo := z[k]
				var bo := b[k]
				var zn := zo
				if zo < zeq:
					zn = minf(zeq, zo + sink)
				# höher als die Reifenunterkante → wegdrücken
				var above := (level + lump[k] + bo - zn) - bottom
				if above > 0.0:
					zn += minf(above, plow)
				zn = minf(d0[k], zn + dig)
				var bn := maxf(0.0, bo - sink) if zeq > 0.0 else bo
				if zn != zo or bn != bo:
					removed += (zn - zo) + (bo - bn)
					z[k] = zn
					b[k] = bn
					_refresh(k)
			elif aw <= half_w + BERM_W:
				_side.append(k)
	if removed > 0.0:
		dirty = true
		if not _side.is_empty():
			var add := removed * BERM_SHARE / _side.size()
			for k in _side:
				b[k] = minf(b[k] + add, BERM_MAX)
				_refresh(k)


# --- Darstellung ----------------------------------------------------------------------

const SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D offset_tex : filter_linear, repeat_disable;
uniform vec2 texel;
uniform float res;
uniform vec3 mud_light : source_color;
uniform vec3 mud_dark : source_color;
varying float v_off;

void vertex() {
	float o = texture(offset_tex, UV).r;
	float ox0 = texture(offset_tex, UV - vec2(texel.x, 0.0)).r;
	float ox1 = texture(offset_tex, UV + vec2(texel.x, 0.0)).r;
	float oz0 = texture(offset_tex, UV - vec2(0.0, texel.y)).r;
	float oz1 = texture(offset_tex, UV + vec2(0.0, texel.y)).r;
	VERTEX.y += o;
	NORMAL = normalize(vec3((ox0 - ox1) / (2.0 * res), 1.0, (oz0 - oz1) / (2.0 * res)));
	v_off = o;
}

void fragment() {
	float wet = clamp(-v_off * 3.5, 0.0, 1.0);
	float berm = clamp(v_off * 6.0, 0.0, 1.0);
	ALBEDO = mix(mix(mud_light, mud_dark, wet), mud_light * 1.12, berm);
	ROUGHNESS = mix(0.8, 0.32, wet);
	SPECULAR = mix(0.35, 0.6, wet);
}
"""


func build_visual(parent: Node3D, light: Color, dark: Color) -> void:
	image = Image.create_from_data(nx, nz, false, Image.FORMAT_RF, vis.to_byte_array())
	texture = ImageTexture.create_from_image(image)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.resize(nx * nz)
	uvs.resize(nx * nz)
	for j in nz:
		for i in nx:
			var k := j * nx + i
			verts[k] = Vector3(origin.x + i * RES, level, origin.y + j * RES)
			uvs[k] = Vector2((i + 0.5) / nx, (j + 0.5) / nz)
	idx.resize((nx - 1) * (nz - 1) * 6)
	var t := 0
	for j in nz - 1:
		for i in nx - 1:
			var k := j * nx + i
			# nur Zellen mit Schlamm (oder direkt daneben) – der Rest läge ohnehin unter dem Gelände
			if not _near_mud(i, j):
				continue
			# im Uhrzeigersinn von oben gesehen (Vorderseite in Godot)
			idx[t] = k
			idx[t + 1] = k + 1
			idx[t + 2] = k + nx
			idx[t + 3] = k + 1
			idx[t + 4] = k + nx + 1
			idx[t + 5] = k + nx
			t += 6
	idx.resize(t)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Verschiebung nach oben/unten berücksichtigen, sonst wird das Gitter zu früh ausgeblendet
	mesh.custom_aabb = AABB(Vector3(origin.x, level - 1.5, origin.y),
		Vector3((nx - 1) * RES, 2.0, (nz - 1) * RES))
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	mat.set_shader_parameter("offset_tex", texture)
	mat.set_shader_parameter("texel", Vector2(1.0 / nx, 1.0 / nz))
	mat.set_shader_parameter("res", RES)
	mat.set_shader_parameter("mud_light", light)
	mat.set_shader_parameter("mud_dark", dark)
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "Schlamm_" + name
	mesh_instance.mesh = mesh
	mesh_instance.material_override = mat
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_instance)


func _near_mud(i: int, j: int) -> bool:
	for dj in range(-2, 4):
		for di in range(-2, 4):
			var ii := clampi(i + di, 0, nx - 1)
			var jj := clampi(j + dj, 0, nz - 1)
			if d0[jj * nx + ii] > 0.0:
				return true
	return false


## Lädt die Verformung in die Textur hoch (höchstens einmal pro Bild, nur bei Änderung).
func update_texture() -> void:
	if not dirty or image == null:
		return
	dirty = false
	image.set_data(nx, nz, false, Image.FORMAT_RF, vis.to_byte_array())
	texture.update(image)
