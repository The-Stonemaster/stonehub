class_name GGSiteArt
extends Node3D
## Bauten und Umgebung des Steinbruchs: Waschanlage je Stufe (Aufgabebunker mit Rost, Rinnen, Sieb, Trommeln,
## Haldenband, Schwenkband, Vorratsbunker mit Zuteilband, Goldraum, Pumpe und Leitungen), Betriebshof (Büro,
## Werkstatt, Tank, Stellplätze), Pfähle und Fahnen der Schürffelder, Bäume und Felsen (MultiMesh), Himmel,
## Sonne und Dunst. Bewegte Teile (Bänder, Trommeln, Wasser, Rundumleuchte, Füllung) stellt update() je Bild.

const STEEL := Color8(126, 132, 138)
const STEEL_D := Color8(70, 74, 80)
const PAINT := Color8(52, 120, 168)          ## Anlage: blau lackiert
const PAINT_2 := Color8(236, 176, 40)        ## Geländer, Warnfarbe
const CONCRETE := Color8(168, 164, 156)
const RUST := Color8(150, 90, 52)
const WOOD := Color8(150, 112, 70)

var plant: GGPlant
var terrain: GGTerrain
var _plant_root: Node3D
var _built_key := ""
var _belts: Array[ShaderMaterial] = []      ## [Material, Geschwindigkeitsfaktor] paarweise in _belt_speed
var _belt_speed: Array[float] = []
var _belt_kind: Array[int] = []             ## 0 Anlage, 1 Zuteilband
var _waters: Array[ShaderMaterial] = []
var _trommels: Array[Node3D] = []
var _fill_hopper: Node3D
var _fill_bunker: Node3D
var _stacker: Node3D
var _lamp: MeshInstance3D
var _lamp_meshes := {}
var _belt_off := 0.0
var _flow := 0.0
var _feed_off := 0.0
var _t := 0.0
var _claim_root: Node3D
var _claims_key := ""
var outer: Callable                          ## Höhe des Landes ringsum (x, z)


func build(p_plant: GGPlant, t: GGTerrain, map: GGMap) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # bewegte Teile werden je Bild gestellt
	plant = p_plant
	terrain = t
	_build_env()
	_build_yard(map)
	_build_nature(map)
	rebuild_plant()


# --- Himmel, Licht -------------------------------------------------------------------------------------------

func _build_env() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sonne"
	sun.rotation_degrees = Vector3(-46, 38, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 2.2
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_max_distance = 75.0
	sun.directional_shadow_fade_start = 0.85
	add_child(sun)
	var sm := GGTerrainView.shader_mat("sky")
	sm.set_shader_parameter("noise_tex", GGTerrainView.tex("noise"))
	sm.set_shader_parameter("top", Color(0.14, 0.32, 0.64))
	sm.set_shader_parameter("horizon", Color(0.62, 0.74, 0.86))
	sm.set_shader_parameter("sun_col", sun.light_color)
	sm.set_shader_parameter("cover", 0.50)
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = Color(0.62, 0.60, 0.56)
	e.ambient_light_sky_contribution = 0.55
	e.ambient_light_energy = 1.35
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 6.0
	e.fog_enabled = true
	e.fog_light_color = Color(0.62, 0.74, 0.86)
	e.fog_light_energy = 0.9
	e.fog_density = 0.0011
	e.fog_aerial_perspective = 0.6
	e.fog_sky_affect = 0.0
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.06
	e.adjustment_contrast = 1.03
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)


# --- Waschanlage -------------------------------------------------------------------------------------------------

func _plant_key() -> String:
	var ups := plant.upgrades.keys()
	ups.sort()
	return "%d_%s" % [plant.level, ",".join(ups)]


## Neu bauen, wenn sich Stufe oder Ausbauten geändert haben.
func rebuild_plant() -> void:
	var key := _plant_key()
	if key == _built_key and _plant_root != null:
		return
	_built_key = key
	if _plant_root != null:
		_plant_root.queue_free()
	_belts.clear()
	_belt_speed.clear()
	_belt_kind.clear()
	_waters.clear()
	_trommels.clear()
	_stacker = null
	_fill_bunker = null
	_plant_root = Node3D.new()
	_plant_root.name = "Waschanlage"
	add_child(_plant_root)
	var m := GGMesh.new()
	var lv := plant.level
	var hp := GGMap.HOPPER_POS
	var py := GGMap.PLATFORM_Y
	# Stützmauer der Kipp-Bühne mit Anschlagkante
	var pf := GGMap.PLATFORM
	m.faabb(Vector3(pf.end.x - 0.1, -0.5, pf.position.y), Vector3(pf.end.x + 0.5, py + 0.05, pf.end.y), CONCRETE)
	var sw := pf.end.x - GGMap.STOP_X
	var sx0 := GGMap.STOP_X + sw * 0.5
	m.fbox(Vector3(sx0, py + GGMap.STOP_H * 0.5, pf.get_center().y), Vector3(sw, GGMap.STOP_H, pf.size.y), CONCRETE)
	var ns := int(pf.size.y / 1.5)
	for i in ns:
		m.fbox(Vector3(sx0, py + GGMap.STOP_H * 0.5 + 0.02, pf.position.y + (i + 0.5) * pf.size.y / ns),
			Vector3(sw + 0.04, GGMap.STOP_H, 0.75), PAINT_2)
	# Aufgabebunker: Trichter auf Stützen, Rost oben
	var hh := plant.hopper_half()
	var hw := hh.x
	var hd := hh.y
	var top := py + 0.2
	var bot := 0.9
	var hx0 := hp.x
	var corners := [Vector3(-hw, top, -hd), Vector3(hw, top, -hd), Vector3(hw, top, hd), Vector3(-hw, top, hd)]
	var low := [Vector3(-0.5, bot, -0.7), Vector3(0.5, bot, -0.7), Vector3(0.5, bot, 0.7), Vector3(-0.5, bot, 0.7)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var c: Vector3 = low[(i + 1) % 4]
		var d: Vector3 = low[i]
		var o := Vector3(hx0, 0, hp.z)
		var mid := (a + b + c + d) * 0.25
		m.fquad_out(o + a, o + b, o + c, o + d, PAINT, Vector3(mid.x, 0.0, mid.z).normalized())
		m.fquad_out(o + d, o + c, o + b, o + a, STEEL_D, -Vector3(mid.x, 0.0, mid.z).normalized())
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			m.fbox(Vector3(hx0 + sx * (hw - 0.15), top * 0.5, hp.z + sz * (hd - 0.15)), Vector3(0.22, top, 0.22), STEEL_D)
	m.fbox(Vector3(hx0, top + 0.06, hp.z), Vector3(hw * 2.0 + 0.2, 0.12, 0.14), STEEL)
	var nbar := int(hd * 2.0 / 0.32)
	for i in nbar:
		m.fbox(Vector3(hx0, top + 0.02, hp.z - hd + 0.16 + i * 0.32), Vector3(hw * 2.0, 0.06, 0.06), STEEL)
	_rail_line(m, [Vector3(hx0 + hw, top, hp.z - hd), Vector3(hx0 + hw, top, hp.z + hd)], 1.0)
	_chute(m, hp, hh)
	# Zuteilrinne vom Trichter zur Wäsche
	m.fbox(Vector3(hx0 + 1.6, 0.85, hp.z), Vector3(2.2, 0.35, 1.0), PAINT, Basis(Vector3.BACK, 0.06))
	var px := GGMap.PLANT_POS.x
	var pz := GGMap.PLANT_POS.z
	# Wascheinheit je Stufe
	match lv:
		1:
			_sluices(m, 1, Vector3(px - 2.6, 2.3, pz), Vector3(GGMap.TAILS_SHORT.x, GGMap.TAILS_SHORT.y + 0.5, pz))
			m.fbox(Vector3(px - 2.8, 1.6, pz), Vector3(1.6, 1.2, 1.4), PAINT)
			m.fbox(Vector3(px - 2.8, 2.25, pz), Vector3(1.7, 0.12, 1.5), STEEL)
		2:
			_frame(m, Vector3(px - 1.5, 0, pz), Vector3(3.6, 3.4, 2.6))
			m.fbox(Vector3(px - 1.5, 3.6, pz), Vector3(3.8, 0.35, 2.2), PAINT, Basis(Vector3.BACK, -0.2))
			for i in 4:
				m.fbox(Vector3(px - 3.0 + i * 1.0, 3.85 - i * 0.2, pz), Vector3(0.9, 0.05, 2.0), STEEL_D, Basis(Vector3.BACK, -0.2))
			_sluices(m, 2, Vector3(px + 0.6, 2.6, pz), Vector3(GGMap.TAILS_SHORT.x, GGMap.TAILS_SHORT.y + 0.5, pz))
		3:
			_frame(m, Vector3(px - 1.0, 0, pz), Vector3(7.0, 2.4, 3.0))
			_trommel(Vector3(px - 1.0, 3.5, pz), 1.1, 6.5)
			_sluices(m, 3, Vector3(px + 2.4, 2.4, pz), Vector3(GGMap.TAILS_SHORT.x, GGMap.TAILS_SHORT.y + 0.5, pz))
		_:
			_frame(m, Vector3(px - 1.0, 0, pz - 1.6), Vector3(7.5, 2.6, 2.6))
			_frame(m, Vector3(px - 1.0, 0, pz + 1.6), Vector3(7.5, 2.6, 2.6))
			_trommel(Vector3(px - 1.0, 3.8, pz - 1.6), 1.25, 7.2)
			_trommel(Vector3(px - 1.0, 3.8, pz + 1.6), 1.25, 7.2)
			_sluices(m, 5, Vector3(px + 2.8, 2.6, pz), Vector3(GGMap.TAILS_SHORT.x, GGMap.TAILS_SHORT.y + 0.5, pz))
	# Wasser: Tank, Leitung vom Teich, Pumpe
	var tank := Vector3(px + 3.0, 0.0, pz - 7.5)
	m.fcyl(tank + Vector3(0, 2.2, 0), Vector3.UP, 1.7, 4.4, 18, Color8(184, 190, 196))
	m.fcone(tank + Vector3(0, 4.4, 0), Vector3.UP, 1.75, 0.2, 0.6, 18, Color8(160, 166, 172))
	for i in 9:
		m.fbox(tank + Vector3(1.68, 0.3 + i * 0.45, 0), Vector3(0.05, 0.03, 0.4), STEEL_D)
	var pond := Vector3(GGMap.POND_C.x + 7.0, 0.0, GGMap.POND_C.y + 6.0)
	pond.y = terrain.height_at(pond.x, pond.z)
	m.fbox(pond + Vector3(0, 0.45, 0), Vector3(1.2, 0.9, 0.9), Color8(60, 140, 80))
	m.fcyl(pond + Vector3(0.9, 0.5, 0), Vector3.RIGHT, 0.3, 0.6, 10, STEEL)
	m.tube(PackedVector3Array([pond + Vector3(0.6, 0.6, 0.3), pond + Vector3(4, 0.4, 3), tank + Vector3(-1.0, 0.3, -1.4), tank + Vector3(-1.7, 0.4, 0)]),
		PackedFloat32Array([0.12]), PackedColorArray([Color8(40, 40, 44)]), 8, true, true)
	m.tube(PackedVector3Array([tank + Vector3(-1.2, 3.8, 0.8), Vector3(px - 2.0, 4.6, pz - 1.0), Vector3(px - 2.6, 4.2, pz - 0.2)]),
		PackedFloat32Array([0.1]), PackedColorArray([Color8(40, 40, 44)]), 8, true, true)
	# Schaltschrank mit Rundumleuchte
	var cab := Vector3(px - 4.5, 0.0, pz + 3.6)
	m.fbox(cab + Vector3(0, 1.0, 0), Vector3(1.3, 2.0, 0.6), Color8(200, 202, 200))
	m.fbox(cab + Vector3(0, 1.0, -0.31), Vector3(1.1, 1.8, 0.02), Color8(170, 172, 170))
	m.fcyl(cab + Vector3(0, 2.05, 0), Vector3.UP, 0.06, 0.1, 8, STEEL_D)
	_lamp = MeshInstance3D.new()
	var lm := GGMesh.new()
	lm.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.11, 0.12), Vector2(0.06, 0.22), Vector2(0.0, 0.24)]),
		PackedColorArray([Color(1, 1, 1, 0.3)]), Basis.IDENTITY, 12)
	_lamp.mesh = lm.commit()
	_lamp.material_override = GGArt.lit(0.3, 0.5)
	_lamp.position = cab + Vector3(0, 2.1, 0)
	_plant_root.add_child(_lamp)
	# Haldenband / Schwenkband
	if plant.has("haldenband2") or plant.has("schwenkband"):
		var piv := GGMap.STACKER_PIVOT
		var tip := GGMap.TAILS_LONG
		var stk := Node3D.new()
		stk.name = "Haldenband"
		stk.position = Vector3(piv.x, 0, piv.z)
		_plant_root.add_child(stk)
		var lt := Vector3(tip.x - piv.x, tip.y, tip.z - piv.z)
		_conveyor(stk, Vector3(0.6, 1.0, 0.0), lt, 0.8, 0)
		var sm2 := GGMesh.new()
		sm2.fcyl(Vector3(0, 0.4, 0), Vector3.UP, 0.7, 0.8, 14, STEEL_D)
		var mid := lt * 0.6
		for sz: float in [-0.5, 0.5]:
			var foot := Vector3(mid.x, 0.0, mid.z) + Vector3(-lt.z, 0, lt.x).normalized() * sz * 1.2
			foot.y = terrain.height_at(piv.x + foot.x, piv.z + foot.z) - 0.1
			sm2.capsule(foot, Vector3(mid.x, mid.y - 0.2, mid.z), 0.08, 0.08, STEEL_D, 6, 1)
		if plant.has("schwenkband"):
			var wheel := Vector3(mid.x, 0, mid.z)
			wheel.y = terrain.height_at(piv.x + wheel.x, piv.z + wheel.z) + 0.35
			sm2.fcyl(wheel, Vector3(-lt.z, 0, lt.x).normalized(), 0.35, 0.3, 10, Color8(30, 30, 32))
		stk.add_child(GGArt.instance(sm2.commit(), GGArt.paint()))
		_stacker = stk
	# Vorratsbunker neben dem Aufgabebunker, Zuteilband darunter zur Zuteilrinne
	if plant.has("vorrat"):
		var b := GGMap.BUNKER_POS
		var half := plant.bunker_half()
		var btop := py + 0.2
		var bbot := 0.5
		var bc := [Vector3(-half.x, btop, -half.y), Vector3(half.x, btop, -half.y), Vector3(half.x, btop, half.y), Vector3(-half.x, btop, half.y)]
		var bl := [Vector3(-0.6, bbot, -half.y + 0.4), Vector3(0.6, bbot, -half.y + 0.4), Vector3(0.6, bbot, half.y - 0.6), Vector3(-0.6, bbot, half.y - 0.6)]
		var o2 := Vector3(b.x, 0, b.z)
		for i in 4:
			var a: Vector3 = bc[i]
			var bb: Vector3 = bc[(i + 1) % 4]
			var c: Vector3 = bl[(i + 1) % 4]
			var d: Vector3 = bl[i]
			var mid := (a + bb + c + d) * 0.25
			m.fquad_out(o2 + a, o2 + bb, o2 + c, o2 + d, PAINT_2, Vector3(mid.x, 0.0, mid.z).normalized())
			m.fquad_out(o2 + d, o2 + c, o2 + bb, o2 + a, STEEL_D, -Vector3(mid.x, 0.0, mid.z).normalized())
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 0.0, 1.0]:
				m.fbox(o2 + Vector3(sx * (half.x - 0.2), btop * 0.5, sz * (half.y - 0.2)), Vector3(0.25, btop, 0.25), STEEL_D)
		m.fbox(o2 + Vector3(0, btop + 0.06, -half.y), Vector3(half.x * 2.0 + 0.2, 0.12, 0.14), STEEL)
		m.fbox(o2 + Vector3(half.x, btop + 0.06, 0), Vector3(0.14, 0.12, half.y * 2.0), STEEL)
		_rail_line(m, [o2 + Vector3(half.x, btop, -half.y), o2 + Vector3(half.x, btop, half.y)], 1.0)
		_chute(m, b, half)
		_fill_bunker = Node3D.new()
		_fill_bunker.position = o2 + Vector3(0, bbot + 0.2, 0)
		var fm := GGMesh.new()
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = 4
		fm.fblob(Vector3(0, 0, 0), Vector3(half.x * 0.95, 0.6, half.y * 0.95), Color8(150, 120, 80), rng2, 0.15, Color(0, 0, 0, 0), true)
		_fill_bunker.add_child(GGArt.instance(fm.commit(), GGArt.lit(0.95, 0.1, true), false))
		_plant_root.add_child(_fill_bunker)
		_conveyor(_plant_root, Vector3(b.x, 0.45, b.z - half.y + 0.6), Vector3(hx0 + 1.2, 0.75, hp.z + 0.8), 0.7, 1)
	# Goldraum
	if plant.has("goldraum"):
		var gr := Vector3(px + 4.5, 0.0, pz + 7.0)
		gr.y = terrain.height_at(gr.x, gr.z)
		m.fbox(gr + Vector3(0, 1.4, 0), Vector3(4.0, 2.8, 3.0), Color8(196, 190, 176))
		m.fbox(gr + Vector3(0, 2.9, 0), Vector3(4.4, 0.2, 3.4), Color8(120, 60, 40))
		m.fbox(gr + Vector3(-0.8, 1.0, -1.52), Vector3(0.9, 2.0, 0.04), STEEL_D)
		m.fbox(gr + Vector3(0.9, 1.6, -1.52), Vector3(1.0, 0.7, 0.04), Color(1.0, 0.85, 0.4, 0.6))
		m.fbox(gr + Vector3(0, 3.3, 0), Vector3(1.2, 0.6, 0.8), STEEL)
	_plant_root.add_child(GGArt.instance(m.commit(), GGArt.paint()))
	# Füllung des Aufgabebunkers
	_fill_hopper = Node3D.new()
	_fill_hopper.position = Vector3(hx0, bot, hp.z)
	var hf := GGMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	hf.fblob(Vector3(0, 0.0, 0), Vector3(hw * 0.95, 0.6, hd * 0.95), Color8(150, 120, 80), rng, 0.15, Color(0, 0, 0, 0), true)
	_fill_hopper.add_child(GGArt.instance(hf.commit(), GGArt.lit(0.95, 0.1, true), false))
	_plant_root.add_child(_fill_hopper)


## Rutschblech von der Anschlagkante in den Trichter p (halbe Öffnung half)
func _chute(m: GGMesh, p: Vector3, half: Vector2) -> void:
	var x0 := GGMap.PLATFORM.end.x - 0.05
	var x1 := p.x - half.x + 0.12
	if x1 <= x0:
		return
	var y0 := GGMap.PLATFORM_Y + 0.42
	var y1 := GGMap.PLATFORM_Y + 0.24
	m.fquad_out(Vector3(x0, y0, p.z - half.y), Vector3(x1, y1, p.z - half.y), Vector3(x1, y1, p.z + half.y),
		Vector3(x0, y0, p.z + half.y), STEEL, Vector3.UP)


## Rinnen (n nebeneinander) von a nach b, mit Wasser-Material.
func _sluices(m: GGMesh, n: int, a: Vector3, b: Vector3) -> void:
	var w := 0.9
	var gap := 0.25
	var total := n * w + (n - 1) * gap
	var dir := (b - a)
	var len := Vector2(dir.x, dir.z).length()
	var yaw_d := Vector3(dir.x, 0, dir.z).normalized()
	var side := Vector3(-yaw_d.z, 0, yaw_d.x)
	for i in n:
		var off := side * (-total * 0.5 + w * 0.5 + i * (w + gap))
		var p0 := a + off
		var p1 := b + off
		# Kasten
		for sx: float in [-1.0, 1.0]:
			var e0 := p0 + side * sx * w * 0.5
			var e1 := p1 + side * sx * w * 0.5
			m.fquad_out(e0, e1, e1 + Vector3(0, 0.35, 0), e0 + Vector3(0, 0.35, 0), STEEL, side * sx)
			m.fquad_out(e0 + Vector3(0, 0.35, 0), e1 + Vector3(0, 0.35, 0), e1, e0, STEEL_D, -side * sx)
		m.fquad_out(p0 - side * w * 0.5, p0 + side * w * 0.5, p1 + side * w * 0.5, p1 - side * w * 0.5, STEEL_D, Vector3.UP)
		m.fquad_out(p1 - side * w * 0.5, p1 + side * w * 0.5, p0 + side * w * 0.5, p0 - side * w * 0.5, STEEL, Vector3.DOWN)
		# Riffel
		var nr := int(len / 0.35)
		for r in nr:
			var t := (r + 0.5) / nr
			var c := p0.lerp(p1, t) + Vector3(0, 0.04, 0)
			m.fbox(c, Vector3(0.05, 0.06, w * 0.92), RUST, Basis(Vector3.UP, atan2(-yaw_d.z, yaw_d.x)))
		# Stützen
		for t2: float in [0.15, 0.5, 0.85]:
			var c2 := p0.lerp(p1, t2)
			var gy := terrain.height_at(c2.x, c2.z)
			m.fbox(Vector3(c2.x, (gy + c2.y) * 0.5, c2.z), Vector3(0.12, c2.y - gy, 0.12), STEEL_D)
		# Wasser
		var verts := [p0 + Vector3(0, 0.1, 0) - side * w * 0.45, p0 + Vector3(0, 0.1, 0) + side * w * 0.45,
			p1 + Vector3(0, 0.1, 0) + side * w * 0.45, p1 + Vector3(0, 0.1, 0) - side * w * 0.45]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, len), Vector2(0, len)]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[idx])
			st.add_vertex(verts[idx])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var mat := GGArt.sluice_water()
		mat.set_shader_parameter("flow", 0.0)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_plant_root.add_child(mi)
		_waters.append(mat)


## Stahlgerüst mit Bühne und Geländer
func _frame(m: GGMesh, base: Vector3, size: Vector3) -> void:
	var gy := terrain.height_at(base.x, base.z)
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			var c := base + Vector3(sx * size.x, 0, sz * size.z)
			m.fbox(Vector3(c.x, gy + size.y * 0.5, c.z), Vector3(0.2, size.y, 0.2), STEEL_D)
	m.fbox(Vector3(base.x, gy + size.y, base.z), Vector3(size.x + 0.4, 0.15, size.z + 0.4), STEEL)
	_rail_line(m, [Vector3(base.x - size.x * 0.5, gy + size.y, base.z - size.z * 0.5 - 0.2),
		Vector3(base.x + size.x * 0.5, gy + size.y, base.z - size.z * 0.5 - 0.2)], 1.0)
	for i in int(size.y / 0.35):
		m.fbox(Vector3(base.x + size.x * 0.5 + 0.45, gy + 0.2 + i * 0.35, base.z + size.z * 0.5 - 0.5 - i * 0.25),
			Vector3(0.8, 0.05, 0.25), STEEL)


func _trommel(c: Vector3, r: float, len: float) -> void:
	var node := Node3D.new()
	node.position = c
	node.rotation = Vector3(0, 0, -0.06)
	_plant_root.add_child(node)
	var tm := GGMesh.new()
	tm.lathe(Vector3.ZERO, PackedVector2Array([Vector2(r * 0.7, -len * 0.5), Vector2(r, -len * 0.45), Vector2(r, len * 0.45),
		Vector2(r * 0.85, len * 0.5)]), PackedColorArray([PAINT]), Basis(Vector3.BACK, PI * 0.5), 20, false, false)
	for i in 6:
		var x := -len * 0.42 + i * len * 0.168
		tm.fcyl(Vector3(x, 0, 0), Vector3.RIGHT, r + 0.06, 0.18, 20, STEEL_D)
	for i in 8:
		var a := TAU * i / 8.0
		tm.fbox(Vector3(0, cos(a) * (r + 0.03), sin(a) * (r + 0.03)), Vector3(len * 0.9, 0.06, 0.08), STEEL, Basis(Vector3.RIGHT, a))
	var spin := Node3D.new()
	node.add_child(spin)
	spin.add_child(GGArt.instance(tm.commit(), GGArt.paint()))
	_trommels.append(spin)
	var fm := GGMesh.new()
	for sx: float in [-0.35, 0.35]:
		fm.fcyl(Vector3(sx * len, -r - 0.15, 0), Vector3.BACK, 0.25, r * 1.6, 12, STEEL_D)
	node.add_child(GGArt.instance(fm.commit(), GGArt.paint()))


## Förderband von a nach b (im Raum des Elternknotens) mit laufendem Gurt. kind: 0 Anlage, 1 Zuteilband.
func _conveyor(parent: Node3D, a: Vector3, b: Vector3, w: float, kind: int) -> void:
	var m := GGMesh.new()
	var d := b - a
	var L := d.length()
	var f := d / L
	var side := f.cross(Vector3.UP).normalized()
	var up := side.cross(f)
	for sx: float in [-1.0, 1.0]:
		m.capsule(a + side * sx * (w * 0.5 + 0.08), b + side * sx * (w * 0.5 + 0.08), 0.06, 0.06, STEEL_D, 6, 1)
	var n := int(L / 1.6)
	for i in n + 1:
		var p := a.lerp(b, float(i) / maxf(n, 1))
		m.fcyl(p - up * 0.08, side, 0.07, w + 0.1, 8, STEEL)
	m.fcyl(a, side, 0.22, w + 0.2, 12, STEEL_D)
	m.fcyl(b, side, 0.25, w + 0.2, 12, STEEL_D)
	# Abdeckhaube am Kopf
	m.fbox(b - f * 0.3 + up * 0.3, Vector3(w + 0.3, 0.55, 0.8), PAINT, Basis(side, up, -f))
	parent.add_child(GGArt.instance(m.commit(), GGArt.paint()))
	# Gurt
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := [a - side * w * 0.5 + up * 0.03, a + side * w * 0.5 + up * 0.03, b + side * w * 0.5 + up * 0.03, b - side * w * 0.5 + up * 0.03]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, L), Vector2(0, L)]
	for idx: int in [0, 2, 1, 0, 3, 2]:
		st.set_normal(up)
		st.set_uv(uvs[idx])
		st.add_vertex(q[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := GGArt.belt()
	mi.material_override = mat
	parent.add_child(mi)
	_belts.append(mat)
	_belt_speed.append(1.0)
	_belt_kind.append(kind)


static func _rail_line(m: GGMesh, pts: Array, h: float) -> void:
	var top := PackedVector3Array()
	for p: Vector3 in pts:
		top.append(p + Vector3(0, h, 0))
		m.capsule(p, p + Vector3(0, h, 0), 0.025, 0.025, PAINT_2, 6, 1)
	m.tube(top, PackedFloat32Array([0.03]), PackedColorArray([PAINT_2]), 6, true, true)
	var mid := PackedVector3Array()
	for p: Vector3 in pts:
		mid.append(p + Vector3(0, h * 0.5, 0))
	m.tube(mid, PackedFloat32Array([0.022]), PackedColorArray([PAINT_2]), 6, true, true)


# --- Betriebshof ------------------------------------------------------------------------------------------------

func _build_yard(map: GGMap) -> void:
	var m := GGMesh.new()
	var y := GGMap.YARD_RECT
	var gy := terrain.height_at(y.get_center().x, y.get_center().y)
	# Büro-Container (zwei gestapelt) mit Treppe – zwischen Anlage und Stellplätzen
	var o := Vector3(36.0, gy, 11.5)
	for lvl in 2:
		var c := o + Vector3(0, 1.3 + lvl * 2.6, 0)
		m.rounded_box(c, Vector3(6.0, 2.55, 2.45), 0.04, Color8(214, 214, 206) if lvl == 0 else Color8(70, 120, 160))
		for i in 6:
			m.fbox(c + Vector3(-2.75 + i * 1.1, 0, 1.24), Vector3(0.06, 2.4, 0.04), Color8(150, 150, 146))
		m.fbox(c + Vector3(1.2, 0.2, 1.25), Vector3(1.4, 0.9, 0.03), Color(0.75, 0.88, 0.95, 0.75))
		m.fbox(c + Vector3(-1.8, -0.2, 1.25), Vector3(0.9, 2.0, 0.03), STEEL_D)
	for i in 10:
		m.fbox(o + Vector3(3.6 + i * 0.0, 0.2 + i * 0.26, 1.6 - i * 0.28), Vector3(1.0, 0.05, 0.3), STEEL)
	_rail_line(m, [o + Vector3(-3.0, 5.15, 1.3), o + Vector3(3.0, 5.15, 1.3)], 1.0)
	# Werkstatt-Halle (Tor zum Hof)
	var hall := Vector3(47.0, gy, 11.0)
	m.fbox(hall + Vector3(0, 3.0, 0), Vector3(12.0, 6.0, 9.0), Color8(190, 188, 180))
	var roof := PackedVector2Array([Vector2(-6.4, 0), Vector2(6.4, 0), Vector2(0, 1.8)])
	m.extrude(roof, 9.4, Color8(150, 60, 44), Transform3D(Basis.IDENTITY, hall + Vector3(0, 6.0, -4.7)), Color8(150, 60, 44))
	m.fbox(hall + Vector3(-2.5, 2.4, 4.52), Vector3(4.5, 4.8, 0.05), Color8(120, 126, 132))
	for i in 12:
		m.fbox(hall + Vector3(-2.5, 0.2 + i * 0.4, 4.56), Vector3(4.4, 0.04, 0.02), Color8(100, 106, 112))
	m.fbox(hall + Vector3(3.0, 3.6, 4.52), Vector3(3.0, 1.2, 0.05), Color(0.7, 0.85, 0.95, 0.7))
	# Tank
	var tk := Vector3(27.0, gy, 12.0)
	m.fcyl(tk + Vector3(0, 1.3, 0), Vector3.RIGHT, 1.1, 4.0, 16, Color8(210, 60, 40))
	for sx: float in [-1.4, 1.4]:
		m.fbox(tk + Vector3(sx, 0.2, 0), Vector3(0.3, 0.4, 1.8), CONCRETE)
	m.fbox(tk + Vector3(2.8, 0.9, 0), Vector3(0.6, 1.8, 0.5), Color8(60, 60, 64))
	# Stellplätze: weiße Linien
	for p: Vector3 in GGMap.PARKING:
		var py := terrain.height_at(p.x, p.z)
		for sx: float in [-2.6, 2.6]:
			m.fbox(Vector3(p.x + sx, py + 0.02, p.z), Vector3(0.12, 0.03, 8.0), Color8(232, 232, 224))
	# Schild am Hof
	var sg := Vector3(13.0, terrain.height_at(13.0, 13.0), 13.0)
	for sz: float in [-1.6, 1.6]:
		m.fbox(sg + Vector3(0, 1.4, sz), Vector3(0.12, 2.8, 0.12), WOOD)
	m.fbox(sg + Vector3(0, 2.6, 0), Vector3(0.1, 1.0, 3.6), Color8(40, 70, 40))
	m.fbox(sg + Vector3(-0.06, 2.6, 0), Vector3(0.02, 0.8, 3.4), Color8(236, 196, 72))
	add_child(GGArt.instance(m.commit(), GGArt.paint()))


# --- Schürffelder -------------------------------------------------------------------------------------------------

## Pfähle mit Fahnen: grün = gehört dir, orange = zu kaufen.
func update_claims(owned: Dictionary) -> void:
	var key := str(owned.keys())
	if key == _claims_key:
		return
	_claims_key = key
	if _claim_root != null:
		_claim_root.queue_free()
	_claim_root = Node3D.new()
	_claim_root.name = "Schuerffelder"
	add_child(_claim_root)
	var m := GGMesh.new()
	for c: Dictionary in GGDefs.CLAIMS:
		var id := int(c["id"])
		var cen: Vector2 = c["c"]
		var r: Vector2 = c["r"]
		var rot := float(c["rot"])
		var mine := owned.has(id)
		var flag := Color8(80, 200, 90) if mine else Color8(240, 140, 40)
		for i in 10:
			var a := TAU * i / 10.0
			var lp := Vector2(cos(a) * (r.x + 1.5), sin(a) * (r.y + 1.5)).rotated(rot)
			var p := Vector3(cen.x + lp.x, 0, cen.y + lp.y)
			p.y = terrain.height_at(p.x, p.z)
			m.fbox(p + Vector3(0, 0.9, 0), Vector3(0.1, 1.8, 0.1), WOOD)
			m.fquad(p + Vector3(0.05, 1.8, 0), p + Vector3(0.65, 1.62, 0), p + Vector3(0.65, 1.32, 0), p + Vector3(0.05, 1.5, 0), flag)
			m.fquad(p + Vector3(0.05, 1.5, 0), p + Vector3(0.65, 1.32, 0), p + Vector3(0.65, 1.62, 0), p + Vector3(0.05, 1.8, 0), flag)
		# Tafel am Rand
		var bp := Vector3(cen.x + (r.x + 3.0) * cos(rot), 0, cen.y + (r.x + 3.0) * sin(rot))
		bp.y = terrain.height_at(bp.x, bp.z)
		for sz: float in [-0.7, 0.7]:
			m.fbox(bp + Vector3(0, 0.9, sz), Vector3(0.1, 1.8, 0.1), WOOD)
		m.fbox(bp + Vector3(0, 1.6, 0), Vector3(0.08, 0.7, 1.7), flag)
	_claim_root.add_child(GGArt.instance(m.commit(), GGArt.lit(0.8, 0.2), false))


# --- Natur --------------------------------------------------------------------------------------------------------

func _build_nature(map: GGMap) -> void:
	# Bäume: 0 Fichte, 1 Laubbaum. Nah mit vielen Blattkarten, fern mit wenigen; gruppiert in Blöcken zu 48 m.
	var near := [_tree(true, 230, 1.35, 2), _tree(false, 210, 1.5, 1)]
	var far := [_tree(true, 30, 2.7, 4), _tree(false, 34, 3.1, 3)]
	var sets := {}
	var bushes: Array[Transform3D] = []
	for t: Vector4 in map.trees:
		var h := fmod(absf(t.x * 12.9898 + t.z * 78.233), 1.0)
		var s := 0.75 + h * 0.6
		var xf := Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3(s, s * (0.9 + h * 0.3), s)), Vector3(t.x, t.y - 0.1, t.z))
		if int(t.w) == 2:
			bushes.append(xf)
		else:
			_sort_in(sets, int(t.w), xf)
	# Wald auf dem Land ringsum (nur als ferne Bäume)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var fn := FastNoiseLite.new()
	fn.frequency = 0.012
	fn.seed = 5
	var ring := {}
	for i in 5200:
		var a := rng.randf() * TAU
		var d := 134.0 + 390.0 * pow(rng.randf(), 1.5)
		var p := Vector2(cos(a), sin(a)) * d
		if maxf(absf(p.x), absf(p.y)) < 134.0 or fn.get_noise_2d(p.x, p.y) < 0.10 - 0.12 * smoothstep(150.0, 260.0, d):
			continue
		var s := rng.randf_range(0.75, 1.5)
		var pos := Vector3(p.x, outer.call(p.x, p.y) - 0.3, p.y)
		var kind := 0 if fn.get_noise_2d(p.y + 300.0, p.x) > 0.0 else 1
		var key := Vector2i(kind, int(a / TAU * 12.0))
		if not ring.has(key):
			ring[key] = [] as Array[Transform3D]
		ring[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.2), s)), pos))
	for key: Vector3i in sets:
		_multi(near[key.x], sets[key], null, 0.0, 80.0)
		_multi(far[key.x], sets[key], null, 80.0, 0.0)
	for key: Vector2i in ring:
		_multi(far[key.x], ring[key], null, 0.0, 0.0)
	_multi(_bush(), bushes, GGArt.lit(0.9, 0.12, true), 0.0, 150.0)
	var rx: Array[Transform3D] = []
	for r: Vector4 in map.rocks:
		var h2 := fmod(absf(r.x * 3.3 + r.z * 7.7), 1.0)
		rx.append(Transform3D(Basis(Vector3.UP, h2 * TAU).scaled(Vector3(r.w, r.w * (0.6 + h2 * 0.4), r.w * (0.8 + h2 * 0.4))), Vector3(r.x, r.y - r.w * 0.2, r.z)))
	_multi(_rock(), rx, GGArt.lit(0.92, 0.15, true), 0.0, 180.0)


static func _sort_in(sets: Dictionary, kind: int, xf: Transform3D) -> void:
	var key := Vector3i(kind, floori(xf.origin.x / 48.0), floori(xf.origin.z / 48.0))
	if not sets.has(key):
		sets[key] = [] as Array[Transform3D]
	sets[key].append(xf)


## Viele gleiche Netze; sichtbar von from bis to Metern (0 = immer). Der Knoten sitzt in der Mitte der Gruppe.
func _multi(mesh: ArrayMesh, xfs: Array[Transform3D], mat: Material, from: float, to: float) -> void:
	if xfs.is_empty():
		return
	var c := Vector3.ZERO
	for xf in xfs:
		c += xf.origin / xfs.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i].translated(-c))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	mi.position = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Baum aus Stamm und Blattkarten (cards Stück der Größe size)
static func _tree(conifer: bool, cards: int, size: float, seed_: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var height := 9.0 if conifer else 7.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7 if cards > 100 else 4
	var top := Vector3.UP * height * (0.9 if conifer else 0.62)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a), 0, sin(a))
		var d1 := Vector3(cos(b), 0, sin(b))
		for q: Array in [[d0 * 0.20, d0], [top + d0 * 0.05, d0], [d1 * 0.20, d1], [d1 * 0.20, d1], [top + d0 * 0.05, d0], [top + d1 * 0.05, d1]]:
			st.set_normal(q[1])
			st.add_vertex(q[0])
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.20, 0.15, 0.11)
	bark.roughness = 1.0
	st.set_material(bark)
	var m := st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs: Array = []
	if not conifer:
		for i in 7:
			blobs.append([Vector3(r.randf_range(-1.5, 1.5), r.randf_range(3.6, 6.6), r.randf_range(-1.5, 1.5)), r.randf_range(1.3, 2.0)])
	for c in cards:
		var p: Vector3
		var n: Vector3
		var s := size * r.randf_range(0.75, 1.25)
		var shade: float
		if conifer:
			var y := pow(r.randf(), 1.25)
			var a := r.randf() * TAU
			var rad := (1.0 - y) * 2.1 * r.randf_range(0.45, 1.0) + 0.1
			p = Vector3(cos(a) * rad, 1.1 + y * (height - 1.0), sin(a) * rad)
			n = Vector3(cos(a), 0.55, sin(a)).normalized()
			shade = 0.5 + 0.5 * rad / ((1.0 - y) * 2.1 + 0.1)
			s *= 1.0 - y * 0.45
		else:
			var bl: Array = blobs[r.randi() % blobs.size()]
			var d := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
			p = bl[0] + d * bl[1] * r.randf_range(0.65, 1.0)
			n = (d + (p - Vector3(0, 4.6, 0)).normalized()).normalized()
			shade = 0.45 + 0.55 * clampf((p.y - 2.4) / 4.8, 0.0, 1.0)
		var f := (n + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.45).normalized()
		var u := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized().rotated(f, r.randf_range(-0.5, 0.5) if conifer else r.randf() * TAU)
		var w := f.cross(u)
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(q)
			st.set_normal(n)
			st.set_color(Color(shade, shade, shade))
			st.add_vertex(p + (u * (q.x - 0.5) + w * (q.y - 0.5)) * s)
	var lm := GGTerrainView.shader_mat("leaf")
	lm.set_shader_parameter("tex", GGTerrainView.tex("needle" if conifer else "leaf"))
	st.set_material(lm)
	return st.commit(m)


static func _bush() -> ArrayMesh:
	var m := GGMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	m.fblob(Vector3(0, 0.5, 0), Vector3(1.0, 0.7, 1.0), Color8(74, 120, 58), rng, 0.3, Color(0, 0, 0, 0), true)
	m.fblob(Vector3(0.5, 0.4, 0.3), Vector3(0.6, 0.5, 0.6), Color8(86, 132, 62), rng, 0.3, Color(0, 0, 0, 0), true)
	return m.commit()


static func _rock() -> ArrayMesh:
	var m := GGMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	m.fblob(Vector3.ZERO, Vector3(1.0, 0.8, 0.9), Color8(128, 124, 118), rng, 0.3, Color(0, 0, 0, 0), true)
	return m.commit()


# --- Bewegung -----------------------------------------------------------------------------------------------------

func update(dt: float) -> void:
	_t += dt
	var run := plant.running
	if run:
		_belt_off += dt * 1.2
	if plant.bunker_feed_now > 0.0:
		_feed_off += dt * 0.9
	for i in _belts.size():
		_belts[i].set_shader_parameter("offset", _belt_off if _belt_kind[i] == 0 else _feed_off)
	_flow = lerpf(_flow, 1.0 if run else 0.0, minf(1.0, dt * 1.5))
	for w in _waters:
		w.set_shader_parameter("flow", _flow)
	for tr in _trommels:
		if run:
			tr.rotation.x += dt * 1.6
	if _stacker != null:
		_stacker.rotation.y = -plant.stacker_angle
	if _fill_hopper != null:
		var f := plant.hopper.fill()
		_fill_hopper.visible = f > 0.01
		_fill_hopper.scale = Vector3(1, maxf(0.05, f) * 2.2, 1)
	if _fill_bunker != null and plant.bunker != null:
		var fb := plant.bunker.fill()
		_fill_bunker.visible = fb > 0.01
		_fill_bunker.scale = Vector3(1, maxf(0.05, fb) * 1.5, 1)
	if _lamp != null:
		var col := Color(0.2, 1.0, 0.3, 0.15)
		if plant.blocked or plant.sluice_full:
			col = Color(1.0, 0.15, 0.1, 0.1 if fmod(_t, 0.8) < 0.4 else 0.85)
		elif plant.cleaning > 0.0:
			col = Color(1.0, 0.7, 0.1, 0.15 if fmod(_t, 0.6) < 0.3 else 0.7)
		elif not run:
			col = Color(0.5, 0.5, 0.5, 0.9)
		_set_lamp(col)


## Leuchte umfärben (Netze je Farbe werden einmal gebaut und wiederverwendet).
func _set_lamp(col: Color) -> void:
	var key := col.to_html()
	if _lamp.has_meta("col") and str(_lamp.get_meta("col")) == key:
		return
	_lamp.set_meta("col", key)
	if not _lamp_meshes.has(key):
		var lm := GGMesh.new()
		lm.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.11, 0.12), Vector2(0.06, 0.22), Vector2(0.0, 0.24)]),
			PackedColorArray([col]), Basis.IDENTITY, 12)
		_lamp_meshes[key] = lm.commit()
	_lamp.mesh = _lamp_meshes[key]
