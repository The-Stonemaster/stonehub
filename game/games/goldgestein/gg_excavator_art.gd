class_name GGExcavatorArt
extends Node3D
## Sichtbarer Bagger: setzt die Gelenkwinkel aus der Erdphysik um (Zylinder, Umlenkhebel, Kettenglieder), dazu Kabine mit
## Bildschirm und Scheibenwischer, Arbeitslicht, Staub und Abgas. Modell und Bewegungen stammen aus dem Bagger
## Simulator. Maße bei Maßstab 1; der ganze Knoten ist skaliert. Lagen je Takt, Godot zeichnet sie weich.

const PIN := 0.378
const SHOES := 49
const SEAT := Vector3(-0.87, 1.50, -0.48)
const WIPE := 1.50               ## Wischwinkel (rad)
const WIPE_T := 0.85             ## Sekunden je Zug

var v: GGExcavator
var p := {}                      ## Teile des Modells
var house := Node3D.new()
var boom := Node3D.new()
var stick := Node3D.new()
var bucket := Node3D.new()
var wiping := false              ## Wischer läuft (Ton)
var _shoes: Array[MultiMesh] = []
var _shoe_pos := PackedFloat64Array([INF, INF])
var _lights: Array[SpotLight3D] = []
var _lamp: StandardMaterial3D
var _glass: ShaderMaterial
var _screen_vp: SubViewport
var _screen: Screen
var _dust: GPUParticles3D
var _smoke: GPUParticles3D
var _mud := 0.0                  ## Schmutz neben dem Wischfeld
var _mud_in := 0.0               ## Schmutz im Wischfeld
var _wipe_t := -1.0
var _wipe_n := 0


func build(ex: GGExcavator) -> void:
	v = ex
	scale = Vector3.ONE * ex.sc
	p = GGMats.parts("res://games/goldgestein/models/bagger.glb")
	add_child(p.Under)
	add_child(house)
	for n: String in ["House", "Glass", "Screen", "Wiper", "JoyL", "JoyR"]:
		house.add_child(p[n])
	house.position.y = GGExcavator.SWING_Y
	house.add_child(boom)
	boom.add_child(p.Boom)
	boom.add_child(stick)
	stick.add_child(p.Stick)
	stick.add_child(bucket)
	bucket.add_child(p.Bucket)
	boom.position = Vector3(0, GGExcavator.FOOT.y, -GGExcavator.FOOT.x)
	stick.position = Vector3(0, 0, -GGExcavator.L_BOOM)
	bucket.position = Vector3(0, 0, -GGExcavator.L_STICK)
	p.JoyL.position = Vector3(-1.205, 0.95, -0.36)
	p.JoyR.position = Vector3(-0.535, 0.95, -0.36)
	p.Wiper.position = Vector3(-1.30, 1.06, -1.0765)
	for n: String in ["CylStickBarrel", "CylStickRod"]:
		boom.add_child(p[n])
	for n: String in ["CylBucketBarrel", "CylBucketRod", "LinkA", "LinkB"]:
		stick.add_child(p[n])
	for n: String in ["CylBoomBarrel", "CylBoomRod"]:
		for i in 2:
			var m: MeshInstance3D = p[n] if i == 0 else p[n].duplicate()
			house.add_child(m)
			p[n + str(i)] = m
	_glass = GGMats.get_mat("Glass").duplicate()
	p.Glass.set_surface_override_material(0, _glass)
	_lamp = GGMats.get_mat("Lamp").duplicate()
	for n: String in ["House", "Boom"]:
		var m: MeshInstance3D = p[n]
		for i in m.mesh.get_surface_count():
			if m.get_surface_override_material(i) == GGMats.get_mat("Lamp"):
				m.set_surface_override_material(i, _lamp)
	_build_tracks()
	_build_lights()
	_build_screen()
	_build_particles()
	_build_plates()
	_wipe_pose()
	pose()


func _build_tracks() -> void:
	var src: MeshInstance3D = p.Shoe
	var mesh: Mesh = src.mesh.duplicate()
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, src.get_surface_override_material(i))
	src.free()
	p.erase("Shoe")
	for t in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = SHOES
		_shoes.append(mm)
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.custom_aabb = AABB(Vector3(-1.6, -0.1, -2.4), Vector3(3.2, 1.1, 4.8))
		add_child(n)


func _build_lights() -> void:
	for l: Array in [[house, Vector3(-1.18, 2.13, -1.05), -0.42], [house, Vector3(-0.56, 2.13, -1.05), -0.42], [boom, Vector3(0.23, 1.22, -3.12), -0.95]]:
		var n := SpotLight3D.new()
		(l[0] as Node3D).add_child(n)
		n.position = l[1]
		n.rotation.x = l[2]
		n.spot_range = 26.0
		n.spot_angle = 42.0
		n.light_energy = 5.0
		n.light_color = Color(1, 0.95, 0.84)
		n.visible = false
		_lights.append(n)


func _build_screen() -> void:
	_screen_vp = SubViewport.new()
	_screen_vp.size = Vector2i(256, 192)
	_screen_vp.disable_3d = true
	_screen_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen_vp)
	_screen = Screen.new()
	_screen.v = v
	_screen.size = Vector2(256, 192)
	_screen_vp.add_child(_screen)
	var q := QuadMesh.new()
	q.size = Vector2(0.17, 0.13)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _screen_vp.get_texture()
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.position = Vector3(-0.53, 1.12, -0.592)
	n.rotation.x = -0.18
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	house.add_child(n)
	p.Screen.visible = false


func _build_plates() -> void:
	var l := Label3D.new()
	l.text = str(v.def["name"]).get_slice(" ", 1)
	l.font = SystemFont.new()
	(l.font as SystemFont).font_weight = 800
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = 0.0052
	l.modulate = Color(0.05, 0.05, 0.055)
	l.shaded = true
	l.position = Vector3(0, 0.86, 2.735)
	house.add_child(l)
	var t := load("res://games/goldgestein/tex/steinwerk.png") as Texture2D
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.45
	m.albedo_color = Color(0.05, 0.05, 0.055)
	m.albedo_texture = t
	var q := QuadMesh.new()
	q.size = Vector2(0.22 * t.get_width() / t.get_height(), 0.22)
	q.material = m
	for sx: float in [-1.0, 1.0]:
		var n := MeshInstance3D.new()
		n.mesh = q
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.position = Vector3(0.1935 * sx, 0.735, -3.93)
		n.basis = Basis(Vector3.UP, PI / 2 * sx) * Basis(Vector3.BACK, -0.355 * sx)
		boom.add_child(n)


func _build_particles() -> void:
	_dust = _puff(30, 1.7, 0.5, 60.0, Vector2(0.2, 0.8), Vector2(1.6, 3.2) * v.sc, Color(0.62, 0.52, 0.40, 0.075))
	add_child(_dust)
	_dust.top_level = true
	_smoke = _puff(20, 1.3, 0.03, 12.0, Vector2(1.0, 1.8), Vector2(0.3, 0.45) * v.sc, Color(0.18, 0.18, 0.19, 0.06))
	house.add_child(_smoke)
	_smoke.position = Vector3(0.85, 1.95, 1.72)


static func _puff(amount: int, life: float, radius: float, spread: float, vel: Vector2, size: Vector2, col: Color) -> GPUParticles3D:
	var n := GPUParticles3D.new()
	n.amount = amount
	n.lifetime = life
	n.local_coords = false
	n.emitting = false
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius
	pm.direction = Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = vel.x
	pm.initial_velocity_max = vel.y
	pm.gravity = Vector3(0.25, 0.1, 0.1)
	pm.damping_min = 0.4
	pm.damping_max = 0.8
	pm.scale_min = size.x
	pm.scale_max = size.y
	var cv := Curve.new()
	cv.max_value = 2.0
	cv.add_point(Vector2(0, 0.4))
	cv.add_point(Vector2(1, 1.7))
	var ct := CurveTexture.new()
	ct.curve = cv
	pm.scale_curve = ct
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(col, 0), col, Color(col, 0)])
	g.offsets = PackedFloat32Array([0, 0.2, 1])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	n.process_material = pm
	var soft := Gradient.new()
	soft.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var st := GradientTexture2D.new()
	st.gradient = soft
	st.fill = GradientTexture2D.FILL_RADIAL
	st.fill_from = Vector2(0.5, 0.5)
	st.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = st
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.material = m
	n.draw_pass_1 = q
	return n


# --- Je Takt --------------------------------------------------------------------------------------------------

static func _v3(a: Vector2, x := 0.0) -> Vector3:
	return Vector3(x, a.y, -a.x)


static func _aim(n: Node3D, from: Vector3, to: Vector3) -> void:
	var z := (from - to).normalized()
	var y := z.cross(Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis(y.cross(z).normalized(), y, z), from)


static func _cyl(bar: Node3D, rod: Node3D, from: Vector3, to: Vector3) -> void:
	_aim(bar, from, to)
	_aim(rod, from, to)
	rod.position = to


func pose() -> void:
	house.rotation.y = v.swing
	boom.rotation.x = v.q[0]
	stick.rotation.x = v.q[1]
	bucket.rotation.x = v.q[2]
	for i in 2:
		var x := -0.40 if i == 0 else 0.40
		var e := Vector2(2.35, 0.97).rotated(v.q[0]) + GGExcavator.FOOT
		_cyl(p["CylBoomBarrel%d" % i], p["CylBoomRod%d" % i], _v3(Vector2(0.90, 0.40), x), _v3(e, x * 0.88))
	_cyl(p.CylStickBarrel, p.CylStickRod, _v3(Vector2(2.55, 1.62)), _v3(Vector2(GGExcavator.L_BOOM, 0) + Vector2(-0.75, 0.30).rotated(v.q[1])))
	# Umlenkhebel des Löffels: Schnittpunkt zweier Kreise um die Lager
	var la := Vector2(2.50, 0.08)
	var lug := Vector2(GGExcavator.L_STICK, 0) + Vector2(-0.05, 0.44).rotated(v.q[2])
	var d := la.distance_to(lug)
	var t := (0.60 * 0.60 - 0.62 * 0.62 + d * d) / (2.0 * d)
	var hh := sqrt(maxf(0.0, 0.60 * 0.60 - t * t))
	var u := (lug - la) / d
	var j := la + u * t + Vector2(-u.y, u.x) * hh
	_aim(p.LinkA, _v3(la), _v3(j))
	_aim(p.LinkB, _v3(lug), _v3(j))
	_cyl(p.CylBucketBarrel, p.CylBucketRod, _v3(Vector2(0.35, 0.50)), _v3(j))
	_pose_tracks()
	for i in 2:
		v.track_spin[i] = v.s[16 + i]


func _pose_tracks() -> void:
	var run := 3.44
	var arc := PI * PIN
	var total := 2.0 * (run + arc)
	for t in 2:
		if absf(v.s[16 + t] - _shoe_pos[t]) < 1e-4:
			continue
		_shoe_pos[t] = v.s[16 + t]
		var x := -1.19 if t == 0 else 1.19
		var off := fposmod(v.s[16 + t] / v.sc, total)
		for i in SHOES:
			var w := fposmod(i * total / SHOES + off, total)
			var pos: Vector2                # (vorn, hoch)
			var ang: float
			if w < run:
				pos = Vector2(-run / 2 + w, 0.45 + PIN)
				ang = PI
			elif w < run + arc:
				var a := (w - run) / PIN
				pos = Vector2(run / 2 + sin(a) * PIN, 0.45 + cos(a) * PIN)
				ang = PI - a
			elif w < 2 * run + arc:
				pos = Vector2(run / 2 - (w - run - arc), 0.45 - PIN)
				ang = 0.0
			else:
				var a := (w - 2 * run - arc) / PIN
				pos = Vector2(-run / 2 - sin(a) * PIN, 0.45 - cos(a) * PIN)
				ang = -a
			_shoes[t].set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, ang), Vector3(x, pos.y, -pos.x)))


# --- Je Bild --------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	for l in _lights:
		l.visible = v.light_on
	_lamp.emission_energy_multiplier = 6.0 if v.light_on else 0.25
	_dust.emitting = v.controlled and (v.pour > 0.12 or v.cutting > 0.45)
	_smoke.emitting = v.controlled
	if not v.controlled:
		return
	_dust.global_position = v.tip
	_smoke.amount_ratio = clampf(0.3 + v.engine_load * 0.7, 0.0, 1.0)
	var k := minf(1.0, dt * 14.0)
	p.JoyL.rotation = p.JoyL.rotation.lerp(Vector3(v.in_ly * 0.28, 0, -v.in_lx * 0.28), k)
	p.JoyR.rotation = p.JoyR.rotation.lerp(Vector3(v.in_ry * 0.28, 0, -v.in_rx * 0.28), k)
	_wiper(dt)
	if Engine.get_process_frames() % 9 == 0:
		_screen.queue_redraw()
		_screen_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## Beim Graben staubt die Scheibe langsam ein; ab gut der Hälfte wischt der Wischer zweimal hin und her.
func _wiper(dt: float) -> void:
	var add := (v.cutting + v.pour * 0.5 + (absf(v.belt[0]) + absf(v.belt[1])) * 0.03) * 0.06 * dt
	_mud = minf(0.35, _mud + add)
	_mud_in = minf(0.8, _mud_in + add)
	if _wipe_t >= 0.0:
		var k := int(_wipe_t / WIPE_T)
		_wipe_t += dt
		if int(_wipe_t / WIPE_T) > k:
			if k % 2 == 0:
				_mud_in = 0.0
			if k + 1 >= _wipe_n:
				_wipe_t = -1.0
	elif _mud_in > 0.55:
		_wipe_t = 0.0
		_wipe_n = 4
	wiping = _wipe_t >= 0.0
	_wipe_pose()


func _wipe_pose() -> void:
	var a := WIPE * (0.5 - 0.5 * cos(PI * _wipe_t / WIPE_T)) if _wipe_t >= 0.0 else 0.0
	(p.Wiper as Node3D).basis = Basis(Vector3.RIGHT, 0.222) * Basis(Vector3.BACK, -a)
	_glass.set_shader_parameter("mud", _mud)
	_glass.set_shader_parameter("mud_in", _mud_in)
	_glass.set_shader_parameter("wiped", a if int(_wipe_t / WIPE_T) % 2 == 0 else 0.0)


## Bildschirm im Führerhaus
class Screen extends Control:
	const DIM := Color(0.45, 0.52, 0.57)
	const TEXT := Color(0.85, 0.9, 0.93)
	const BACK := Color(0.1, 0.14, 0.17)
	var v: GGExcavator

	func _row(y: float, name: String, value: String) -> void:
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(14, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, DIM)
		draw_string(f, Vector2(120, y + 2), value.replace(".", ","), HORIZONTAL_ALIGNMENT_RIGHT, 122, 25, TEXT)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.035, 0.05))
		if v.s.is_empty():
			return
		_row(28, "LÖFFEL", "%.2f m³" % v.bucket_vol)
		draw_rect(Rect2(14, 42, 228, 16), BACK)
		draw_rect(Rect2(14, 42, 228 * clampf(v.fill(), 0, 1), 16), Color(1, 0.72, 0.15))
		_row(90, "TIEFE", "%.2f m" % maxf(v.s[44], 0.0))
		_row(128, "DRUCK", "")
		draw_rect(Rect2(100, 114, 142, 14), BACK)
		draw_rect(Rect2(100, 114, 142 * v.pressure, 14), Color(0.3, 0.75, 0.6) if v.pressure < 0.75 else Color(0.95, 0.35, 0.2))
		_row(168, "GEBAGGERT", "%.0f m³" % v.dug_total)
