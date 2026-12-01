class_name MWRender
extends Node2D
## Darstellung der Mondbasis.
##   Karte:   ein Sprite (Bild aus MWArt), Shader dunkelt nach Sonnenstand ab
##   Gebäude: EIN MultiMesh (ein Zeichenaufruf); neu aufgebaut nur, wenn sich etwas ändert –
##            je Bild werden nur Leuchten und Animation der Maschinen nachgeführt
##   Teile:   EIN MultiMesh für alles auf Bändern, in Kreuzungen und die Sortierer-Markierung
##            (je Bild nur, was im Bild liegt)
##   Overlay: Leitungen, Rakete, Cursor, Bauvorschau, Versorgungsbereiche, Drohne (_draw)
## Shader: Farbe × Umgebungslicht × Tönung + Leuchten (zweiter Atlas) × Leuchtstärke. Die Region im
## Atlas kommt als INSTANCE_CUSTOM; negative Breite = 4 Animationsbilder nebeneinander (8 Bilder/s).

const T := 16.0
const STRIDE := 16
const SHADE := Color(0.5, 0.55, 0.68)        ## Tönung im ewigen Schatten
const NIGHT := Color(0.30, 0.34, 0.48)
const DAY := Color(1.0, 1.0, 1.0)

const ATLAS_SHADER := """
shader_type canvas_item;
uniform sampler2D emi_tex : filter_nearest;
uniform vec3 ambient = vec3(1.0);
varying vec4 region;
varying vec4 tint;
void vertex() {
	region = INSTANCE_CUSTOM;
	tint = COLOR;
}
void fragment() {
	float w = region.z;
	float u0 = region.x;
	if (w < 0.0) {
		w = -w;
		u0 += floor(mod(TIME * 8.0, 4.0)) * w;
	}
	vec2 auv = vec2(u0 + UV.x * w, region.y + UV.y * region.w);
	vec4 base = texture(TEXTURE, auv);
	vec3 e = texture(emi_tex, auv).rgb;
	COLOR = vec4(base.rgb * ambient * tint.rgb + e * tint.a, base.a);
}
"""

const TERRAIN_SHADER := """
shader_type canvas_item;
uniform vec3 ambient = vec3(1.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.rgb * ambient, c.a);
}
"""

var world: MWWorld
var ambient := Color.WHITE
var view := Rect2()                    ## sichtbarer Bereich in Weltpixeln
var instances_b := 0
var instances_i := 0

# Overlay-Zustand (setzt die Spielszene)
var cursor := Vector2i(-1, -1)
var drone_pos := Vector2.ZERO          ## Weltpixel
var drone_t := 0.0
var ghost_type := ""
var ghost_rot := 0
var ghost_ok := true
var ghost_cells: Array[Vector2i] = []  ## Bandvorschau beim Ziehen
var show_power := false
var demolish_mode := false
var show_cursor := true

var _terrain: Sprite2D
var _terrain_mat: ShaderMaterial
var _bmm: MultiMesh
var _imm: MultiMesh
var _bmat: ShaderMaterial
var _imat: ShaderMaterial
var _bbuf := PackedFloat32Array()
var _ibuf := PackedFloat32Array()
var _bcap := 0
var _icap := 0
var _blist: Array[MWBuilding] = []     ## Gebäude in Pufferreihenfolge
var _dyn: PackedInt32Array = []        ## Index in _blist von Gebäuden mit Leuchten/Animation
var _built_ver := -1
var _overlay: MWOverlay
var _uv := {}                          ## Regionsname → Vector4 (u, v, w, h) normiert


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(w: MWWorld) -> void:
	world = w
	MWArt.ensure()
	for n in MWArt.regions:
		var r: Rect2i = MWArt.regions[n]
		_uv[n] = Vector4(r.position.x / float(MWArt.SIZE), r.position.y / float(MWArt.SIZE),
			r.size.x / float(MWArt.SIZE), r.size.y / float(MWArt.SIZE))
	for c in get_children():
		c.queue_free()
	_terrain = Sprite2D.new()
	_terrain.centered = false
	_terrain.texture = ImageTexture.create_from_image(MWArt.terrain_image(w))
	_terrain_mat = ShaderMaterial.new()
	var ts := Shader.new()
	ts.code = TERRAIN_SHADER
	_terrain_mat.shader = ts
	_terrain.material = _terrain_mat
	_terrain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_terrain)
	var sh := Shader.new()
	sh.code = ATLAS_SHADER
	_bmat = ShaderMaterial.new()
	_bmat.shader = sh
	_bmat.set_shader_parameter("emi_tex", MWArt.emissive)
	_imat = ShaderMaterial.new()
	_imat.shader = sh
	_imat.set_shader_parameter("emi_tex", MWArt.emissive)
	_bmm = _make_mm(_bmat)
	_overlay = MWOverlay.new()
	_overlay.render = self
	_overlay.z_index = 1
	_imm = _make_mm(_imat)
	_imm_node().z_index = 2
	add_child(_overlay)
	_bcap = 0
	_icap = 0
	_built_ver = -1


func _make_mm(mat: ShaderMaterial) -> MultiMesh:
	var mesh := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	var mmi := MultiMeshInstance2D.new()
	mmi.multimesh = mm
	mmi.texture = MWArt.atlas
	mmi.material = mat
	mmi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)
	return mm


func _imm_node() -> MultiMeshInstance2D:
	for c in get_children():
		if c is MultiMeshInstance2D and (c as MultiMeshInstance2D).multimesh == _imm:
			return c
	return null


static func _grow(mm: MultiMesh, buf: PackedFloat32Array, n: int) -> int:
	var cap := maxi(256, nexti_pow2(n))
	mm.instance_count = cap
	buf.resize(cap * STRIDE)
	RenderingServer.multimesh_set_custom_aabb(mm.get_rid(), AABB(Vector3(-1e5, -1e5, -1), Vector3(2e5, 2e5, 2)))
	return cap


static func nexti_pow2(n: int) -> int:
	var c := 1
	while c < n:
		c <<= 1
	return c


## Schreibt eine Instanz: Mittelpunkt, Größe in Pixeln, Drehung (0–3), Region, Tönung, Leuchten
static func _put(buf: PackedFloat32Array, i: int, c: Vector2, sx: float, sy: float, rot: int, uv: Vector4,
		frames: bool, tint: Color, glow_v: float) -> void:
	var o := i * STRIDE
	var cs := 1.0
	var sn := 0.0
	match rot:
		1:
			cs = 0.0
			sn = 1.0
		2:
			cs = -1.0
		3:
			cs = 0.0
			sn = -1.0
	buf[o] = cs * sx
	buf[o + 1] = -sn * sy
	buf[o + 2] = 0.0
	buf[o + 3] = c.x
	buf[o + 4] = sn * sx
	buf[o + 5] = cs * sy
	buf[o + 6] = 0.0
	buf[o + 7] = c.y
	buf[o + 8] = tint.r
	buf[o + 9] = tint.g
	buf[o + 10] = tint.b
	buf[o + 11] = glow_v
	if frames:
		var fw := uv.z * 0.25
		buf[o + 12] = uv.x
		buf[o + 13] = uv.y
		buf[o + 14] = -fw
		buf[o + 15] = uv.w
	else:
		buf[o + 12] = uv.x
		buf[o + 13] = uv.y
		buf[o + 14] = uv.z
		buf[o + 15] = uv.w


## Standbild (erstes Bild einer Animation)
func _uv_still(name: String) -> Vector4:
	var uv: Vector4 = _uv.get(name, Vector4.ZERO)
	if MWArt.animated(name):
		uv.z *= 0.25
	return uv


func set_ambient(sun: float) -> void:
	var k := clampf(sun / 0.6, 0.0, 1.0)
	ambient = NIGHT.lerp(DAY, k)
	var v := Vector3(ambient.r, ambient.g, ambient.b)
	_terrain_mat.set_shader_parameter("ambient", v)
	_bmat.set_shader_parameter("ambient", v)
	_imat.set_shader_parameter("ambient", v)


func refresh(cam_view: Rect2) -> void:
	view = cam_view
	if world.struct_version != _built_ver:
		_rebuild_buildings()
	_update_dynamic()
	_update_items()
	_overlay.queue_redraw()


func _shade_of(b: MWBuilding) -> Color:
	var t := world.terrain_at(b.x, b.y)
	return SHADE if t == MWDefs.T_SCHATTEN or t == MWDefs.T_EIS or (t == MWDefs.T_HANG and b.size == 1 and _inner_slope(b)) else Color.WHITE


func _inner_slope(b: MWBuilding) -> bool:
	return Vector2(b.x + 0.5, b.y + 0.5).distance_to(MWGen.CRATER) < (MWGen.CRATER_FLOOR + MWGen.CRATER_RIM) * 0.5


func _rebuild_buildings() -> void:
	_built_ver = world.struct_version
	_blist.clear()
	_dyn = PackedInt32Array()
	# Bänder zuerst (darunter), dann der Rest
	var rest: Array[MWBuilding] = []
	for b: MWBuilding in world.buildings.values():
		if b.kind == MWDefs.K_BELT:
			_blist.append(b)
		else:
			rest.append(b)
	_blist.append_array(rest)
	var n := _blist.size()
	if n > _bcap:
		_bcap = _grow(_bmm, _bbuf, n)
	for i in n:
		var b := _blist[i]
		var name := MWArt.building_region(b)
		var s := b.size * T
		var rot := b.rot if _directional(b) else 0
		var anim := b.kind == MWDefs.K_BELT
		_put(_bbuf, i, b.center() * T, s, s, rot, _uv.get(name, Vector4.ZERO), anim, _shade_of(b), 1.0)
		if not anim and (b.kind == MWDefs.K_MACHINE or b.kind == MWDefs.K_DRILL or b.kind == MWDefs.K_BATTERY
				or b.kind == MWDefs.K_POLE or b.kind == MWDefs.K_PAD or b.kind == MWDefs.K_CORE):
			_dyn.append(i)
		if b.kind == MWDefs.K_DRILL or b.type == "elektrolyse" or b.type == "reduktion":
			# Standbild, bis die Maschine arbeitet
			var uv := _uv_still(name)
			var o := i * STRIDE
			_bbuf[o + 14] = uv.z
	for i in range(n, _bcap):
		var o := i * STRIDE
		for k in STRIDE:
			_bbuf[o + k] = 0.0
	_bmm.visible_instance_count = n
	instances_b = n
	_update_dynamic()


static func _directional(b: MWBuilding) -> bool:
	return b.kind == MWDefs.K_BELT or b.kind == MWDefs.K_MACHINE or b.kind == MWDefs.K_DRILL or b.kind == MWDefs.K_SORTER


## Leuchten und Animation der Maschinen (je Bild, nur die betroffenen Gebäude)
func _update_dynamic() -> void:
	for idx in _dyn:
		var b := _blist[idx]
		var o := idx * STRIDE
		var g := 0.0
		match b.kind:
			MWDefs.K_MACHINE, MWDefs.K_DRILL:
				g = (0.35 + 0.65 * b.power_ok) if b.crafting else 0.12
				var name := b.type
				if MWArt.animated(name):
					var uv: Vector4 = _uv[name]
					var fw := uv.z * 0.25
					_bbuf[o + 14] = -fw if b.crafting and b.power_ok > 0.0 else fw
			MWDefs.K_BATTERY:
				g = clampf(b.charge / float(MWDefs.B[b.type]["cap"]), 0.0, 1.0) * 0.9 + 0.05
			MWDefs.K_POLE:
				g = 0.9 if b.net >= 0 else 0.15
			MWDefs.K_PAD:
				g = 1.0 if b.pad_state == 1 else 0.5
			MWDefs.K_CORE:
				g = 0.9
		_bbuf[o + 11] = g
	RenderingServer.multimesh_set_buffer(_bmm.get_rid(), _bbuf)


func _update_items() -> void:
	var n := 0
	var vx0 := view.position.x - T
	var vy0 := view.position.y - T
	var vx1 := view.end.x + T
	var vy1 := view.end.y + T
	var s := 8.0
	var white := Color(1, 1, 1)
	for b: MWBuilding in world.buildings.values():
		var cx := (b.x + 0.5) * T
		var cy := (b.y + 0.5) * T
		if cx < vx0 or cx > vx1 or cy < vy0 or cy > vy1:
			continue
		var k := b.kind
		if k == MWDefs.K_BELT:
			var cnt := b.items.size()
			if cnt == 0:
				continue
			if n + cnt + 4 > _icap:
				_icap = _grow(_imm, _ibuf, n + cnt + 256)
			var tint := _shade_of(b)
			for j in cnt:
				var p := _belt_point(b, b.pos[j])
				_put(_ibuf, n, Vector2(cx, cy) + p * T, s, s, 0, _uv["item_%d" % b.items[j]], false, tint, 0.0)
				n += 1
		elif k == MWDefs.K_CROSS or k == MWDefs.K_SPLIT or k == MWDefs.K_SORTER:
			if n + 4 > _icap:
				_icap = _grow(_imm, _ibuf, n + 256)
			for j in b.pass_items.size():
				var item := b.pass_items[j]
				if item != 0:
					var d := MWDefs.DIRS[b.pass_from[j]]
					var f := clampf(b.pass_t[j] / MWDefs.PASS_TIME, 0.0, 1.0)
					var p := Vector2(d) * (0.5 - f) * 0.5
					_put(_ibuf, n, Vector2(cx, cy) + p * T, s, s, 0, _uv["item_%d" % item], false, _shade_of(b), 0.0)
					n += 1
			if k == MWDefs.K_SORTER and b.filter != 0:
				var d2 := MWDefs.DIRS[b.rot]
				var p2 := Vector2(-d2.x, -d2.y) * 0.18
				_put(_ibuf, n, Vector2(cx, cy) + p2 * T, 6.0, 6.0, 0, _uv["item_%d" % b.filter], false, white, 0.25)
				n += 1
	if n > _icap:
		_icap = _grow(_imm, _ibuf, n)
	_imm.visible_instance_count = n
	instances_i = n
	if n > 0:
		RenderingServer.multimesh_set_buffer(_imm.get_rid(), _ibuf)


## Lage eines Teils auf dem Band relativ zur Feldmitte (in Feldern)
static func _belt_point(b: MWBuilding, p: float) -> Vector2:
	var local: Vector2
	if b.curve == 0:
		local = Vector2(p - 0.5, 0.0)
	else:
		var th := PI - p * PI * 0.5
		local = Vector2(0.5 + cos(th) * 0.5, -0.5 + sin(th) * 0.5)
		if b.curve == -1:
			local.y = -local.y
	match b.rot:
		1:
			return Vector2(-local.y, local.x)
		2:
			return Vector2(-local.x, -local.y)
		3:
			return Vector2(local.y, -local.x)
	return local


func uv_of(name: String) -> Vector4:
	return _uv.get(name, Vector4.ZERO)
