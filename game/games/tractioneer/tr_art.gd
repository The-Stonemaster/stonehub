class_name TRArt
extends RefCounted
## Low-Poly-Modelle für Tractioneer, komplett im Code erzeugt (keine fremden Assets):
## LKW Bison 6×6 und Dachs 4×4, Räder mit Stollen, Querlenker, Partikel; Bäume und Felsen.

const RUBBER := Color(0.11, 0.11, 0.1)
const BLACK := Color(0.12, 0.12, 0.11)
const GLASS_TINT := Color(0.13, 0.17, 0.2)

static var _mats := {}


static func mat_paint() -> StandardMaterial3D:
	if not _mats.has("paint"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.78
		_mats["paint"] = m
	return _mats["paint"]


static func mat_glass() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = GLASS_TINT
		m.roughness = 0.1
		m.metallic = 0.35
		m.metallic_specular = 0.8
		_mats["glass"] = m
	return _mats["glass"]


## Leuchten: unbeleuchtet, Farbe aus den Eckpunkten (wirkt hell wie eingeschaltet).
static func mat_lamp() -> StandardMaterial3D:
	if not _mats.has("lamp"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats["lamp"] = m
	return _mats["lamp"]


# --- Teile eines Fahrzeugs ---------------------------------------------------------------

class Parts extends RefCounted:
	var body: MeshInstance3D
	var wheel_nodes: Array[Node3D] = []
	var arms: Array = []           ## je Rad [oberer Lenker, unterer Lenker, Federbein]
	var smoke: CPUParticles3D
	var smoke_heavy: CPUParticles3D
	var spray: Array[CPUParticles3D] = []
	var splash: Array[CPUParticles3D] = []
	var pivot_x := 0.45
	var frame_y := 0.15

	func update(vh: TRVehicle, _dt: float) -> void:
		for i in vh.wheels.size():
			var w: TRVehicle.Wheel = vh.wheels[i]
			var cy := w.pos.y - w.down + clampf(w.x, 0.0, w.up + w.down)
			var hub := Vector3(w.pos.x, cy, w.pos.z)
			wheel_nodes[i].transform = Transform3D(Basis(Vector3.UP, w.steer) * Basis(Vector3.RIGHT, -w.spin), hub)
			var a: Array = arms[i]
			var sx := signf(w.pos.x)
			var outer := absf(w.pos.x) - w.width * 0.5 - 0.06
			TRArt.place_beam(a[0], Vector3(sx * pivot_x, frame_y + 0.22, w.pos.z - 0.12),
				Vector3(sx * outer, cy + 0.13, w.pos.z - 0.05), 0.07)
			TRArt.place_beam(a[1], Vector3(sx * pivot_x, frame_y - 0.12, w.pos.z + 0.12),
				Vector3(sx * outer, cy - 0.13, w.pos.z + 0.05), 0.08)
			TRArt.place_beam(a[2], Vector3(sx * (pivot_x + 0.12), frame_y + 0.45, w.pos.z),
				Vector3(sx * (outer - 0.18), cy - 0.06, w.pos.z), 0.1)
			# Schlammspritzer und Wasser hinter dem Rad
			var spin_dir := 1.0 if vh.drive.q[i] >= 0.0 else -1.0
			var sp := spray[i]
			sp.position = hub + Vector3(0.0, -w.radius * 0.55, spin_dir * w.radius * 0.75)
			sp.direction = Vector3(0.0, 0.9, spin_dir)
			var slip := absf(w.slip_long)
			var want := w.contact and w.mud != null and slip > 1.2
			if sp.emitting != want:
				sp.emitting = want
			if want:
				sp.initial_velocity_min = 1.5 + minf(slip, 8.0) * 0.3
				sp.initial_velocity_max = 2.5 + minf(slip, 8.0) * 0.55
			var spl := splash[i]
			var vlong := absf(vh.speed_long)
			var wet := w.contact and w.water > 0.08 and vlong > 1.2
			spl.position = hub + Vector3(0.0, -w.radius * 0.3, 0.0)
			if spl.emitting != wet:
				spl.emitting = wet
		var load := vh.throttle_eff * clampf(vh.drive.rpm() / vh.drive.max_rpm, 0.2, 1.0)
		var heavy := load > 0.45 and vh.drive.clutch > 0.5
		if smoke_heavy.emitting != heavy:
			smoke_heavy.emitting = heavy


static func place_beam(mi: MeshInstance3D, a: Vector3, b: Vector3, thick: float) -> void:
	var d := b - a
	var length := d.length()
	if length < 1e-4:
		return
	var x := d / length
	var z := Vector3.BACK
	var y := z.cross(x).normalized()
	z = x.cross(y).normalized()
	mi.transform = Transform3D(Basis(x * length, y * thick, z * thick), (a + b) * 0.5)


static func build_vehicle(vh: TRVehicle, def: Dictionary) -> Parts:
	var p := Parts.new()
	p.body = MeshInstance3D.new()
	p.body.name = "Aufbau"
	p.body.mesh = bison_body() if def["id"] == "bison" else dachs_body()
	vh.add_child(p.body)
	p.pivot_x = 0.42 if def["id"] == "bison" else 0.36
	p.frame_y = 0.12 if def["id"] == "bison" else 0.07
	var wm := wheel_mesh(def)
	var beam := _unit_box(Color(0.16, 0.16, 0.15))
	var strut := _unit_box(Color(0.55, 0.15, 0.1))
	for w: TRVehicle.Wheel in vh.wheels:
		var node := Node3D.new()
		node.name = "Rad%d" % w.idx
		var mi := MeshInstance3D.new()
		mi.mesh = wm
		if w.side < 0.0:
			mi.rotation.y = PI
		node.add_child(mi)
		vh.add_child(node)
		p.wheel_nodes.append(node)
		var parts := []
		for k in 3:
			var bm := MeshInstance3D.new()
			bm.mesh = strut if k == 2 else beam
			bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vh.add_child(bm)
			parts.append(bm)
		p.arms.append(parts)
		p.spray.append(_spray_particles(Color(0.27, 0.19, 0.11)))
		vh.add_child(p.spray[-1])
		p.splash.append(_splash_particles())
		vh.add_child(p.splash[-1])
	p.smoke = _smoke_particles(false)
	p.smoke.position = def["exhaust"]
	vh.add_child(p.smoke)
	p.smoke_heavy = _smoke_particles(true)
	p.smoke_heavy.position = def["exhaust"]
	vh.add_child(p.smoke_heavy)
	p.update(vh, 0.0)
	return p


static func _unit_box(col: Color) -> ArrayMesh:
	var m := TRMesh.new()
	m.box(Vector3.ZERO, Vector3.ONE, col)
	return m.commit(null, mat_paint())


# --- Räder -------------------------------------------------------------------------------

## Rad entlang der x-Achse (Felge zeigt nach +x). Linke Räder werden um 180° gedreht.
static func wheel_mesh(def: Dictionary) -> ArrayMesh:
	var r := float(def["wheel_radius"])
	var w := float(def["wheel_width"])
	var rim_col: Color = Color(0.3, 0.34, 0.19) if def["id"] == "bison" else Color(0.86, 0.86, 0.82)
	var m := TRMesh.new()
	m.cylinder(Vector3.ZERO, Vector3.RIGHT, r - 0.035, w, 18, RUBBER, Color(0.08, 0.08, 0.08))
	var lugs := 18
	for s in lugs:
		var t := TAU * (s + 0.5) / lugs
		var dir := Vector3(0.0, cos(t), sin(t))
		var tan := Vector3(0.0, -sin(t), cos(t))
		var b := Basis(Vector3.RIGHT, dir, tan)
		for half: float in [-1.0, 1.0]:
			var stagger := 0.03 * half * (1.0 if s % 2 == 0 else -1.0)
			var c := dir * (r - 0.02) + Vector3(half * w * 0.24, 0.0, 0.0) + tan * stagger
			m.box(c, Vector3(w * 0.4, 0.07, 0.12), Color(0.13, 0.13, 0.12), b)
	m.cylinder(Vector3(w * 0.5 - 0.005, 0.0, 0.0), Vector3.RIGHT, r * 0.6, 0.04, 12, rim_col)
	m.cylinder(Vector3(w * 0.5 + 0.035, 0.0, 0.0), Vector3.RIGHT, r * 0.22, 0.07, 8, rim_col.darkened(0.35))
	for k in 6:
		var t := TAU * k / 6.0
		m.box(Vector3(w * 0.5 + 0.02, cos(t) * r * 0.37, sin(t) * r * 0.37), Vector3(0.04, 0.05, 0.05), BLACK)
	m.cylinder(Vector3(-w * 0.5 + 0.005, 0.0, 0.0), Vector3.RIGHT, r * 0.55, 0.03, 10, Color(0.16, 0.16, 0.15))
	return m.commit(null, mat_paint())


# --- Bison 6×6 ----------------------------------------------------------------------------

static func bison_body() -> ArrayMesh:
	var m := TRMesh.new()
	var g := TRMesh.new()
	var lamp := TRMesh.new()
	var ol := Color(0.37, 0.41, 0.23)
	var old := Color(0.29, 0.32, 0.18)
	var wood := Color(0.53, 0.42, 0.27)
	var woodd := Color(0.42, 0.33, 0.21)
	# Rahmen
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(sx * 0.42, 0.12, -0.05), Vector3(0.14, 0.26, 7.0), BLACK)
	m.box(Vector3(0.0, 0.12, -1.0), Vector3(0.84, 0.12, 0.14), BLACK)
	m.box(Vector3(0.0, 0.12, 2.0), Vector3(0.84, 0.12, 0.14), BLACK)
	# Stoßstange, Haken
	m.box(Vector3(0.0, 0.22, -3.62), Vector3(2.3, 0.26, 0.2), BLACK)
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(sx * 0.62, 0.17, -3.77), Vector3(0.09, 0.12, 0.12), Color(0.62, 0.12, 0.08))
	# Motorhaube (vorne flacher) und Kühlergrill
	m.wedge(0.4, 1.38, -3.5, -1.95, -3.32, -1.95, 0.78, 0.68, ol, 0.0, old)
	m.box(Vector3(0.0, 0.86, -3.5), Vector3(1.08, 0.72, 0.05), BLACK)
	for k in 5:
		m.box(Vector3(0.0, 0.6 + k * 0.13, -3.54), Vector3(1.1, 0.04, 0.03), old)
	# Vordere Kotflügel als Bogen aus drei Platten, Scheinwerfer
	for sx: float in [-1.0, 1.0]:
		var x0 := sx * 0.78
		var x1 := sx * 1.28
		m.box(Vector3(sx * 1.03, 0.99, -2.3), Vector3(0.5, 0.06, 1.06), ol)
		m.hexa([Vector3(x0, 0.5, -3.2), Vector3(x1, 0.5, -3.2), Vector3(x1, 0.96, -2.83), Vector3(x0, 0.96, -2.83),
			Vector3(x0, 0.56, -3.24), Vector3(x1, 0.56, -3.24), Vector3(x1, 1.02, -2.83), Vector3(x0, 1.02, -2.83)], ol)
		m.hexa([Vector3(x0, 0.96, -1.77), Vector3(x1, 0.96, -1.77), Vector3(x1, 0.55, -1.42), Vector3(x0, 0.55, -1.42),
			Vector3(x0, 1.02, -1.77), Vector3(x1, 1.02, -1.77), Vector3(x1, 0.61, -1.38), Vector3(x0, 0.61, -1.38)], ol)
		m.cylinder(Vector3(sx * 0.98, 1.12, -2.68), Vector3.FORWARD, 0.15, 0.16, 10, BLACK)
		lamp.cylinder(Vector3(sx * 0.98, 1.12, -2.77), Vector3.FORWARD, 0.115, 0.03, 10, Color(1.0, 0.96, 0.78))
		# Trittbrett
		m.box(Vector3(sx * 1.08, 0.55, -1.05), Vector3(0.28, 0.05, 0.75), BLACK)
	# Fahrerhaus: unten Blech, oben Fensterrahmen, Dach
	m.box(Vector3(0.0, 1.28, -1.1), Vector3(2.3, 0.86, 1.7), ol)
	var y0 := 1.71
	var y1 := 2.52
	m.wedge(y0, y1, -1.95, -0.25, -1.72, -0.25, 1.15, 1.1, ol, 0.0, old)
	m.box(Vector3(0.0, 2.56, -0.99), Vector3(2.26, 0.08, 1.56), old)
	# Scheiben
	var fz0 := -1.955
	var fz1 := -1.725
	for sx: float in [-1.0, 1.0]:
		var xa := sx * 0.08
		var xb := sx * 1.0
		g.quad_out(Vector3(xa, y0 + 0.08, fz0 - 0.006 + 0.02), Vector3(xb, y0 + 0.08, fz0 - 0.006 + 0.02),
			Vector3(xb * 0.98, y1 - 0.08, fz1 - 0.006 - 0.02), Vector3(xa, y1 - 0.08, fz1 - 0.006 - 0.02),
			Color.WHITE, Vector3(0.0, 0.3, -1.0))
		var xs := sx * 1.158
		g.quad_out(Vector3(xs, y0 + 0.1, -1.55), Vector3(xs, y0 + 0.1, -0.75), Vector3(xs, y1 - 0.1, -0.75),
			Vector3(xs, y1 - 0.1, -1.45), Color.WHITE, Vector3(sx, 0.0, 0.0))
	g.quad_out(Vector3(-0.6, y0 + 0.15, -0.243), Vector3(0.6, y0 + 0.15, -0.243), Vector3(0.6, y1 - 0.12, -0.243),
		Vector3(-0.6, y1 - 0.12, -0.243), Color.WHITE, Vector3.BACK)
	# Spiegel, Auspuff, Tank, Batteriekasten
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(sx * 1.37, 2.02, -1.83), Vector3(0.05, 0.32, 0.18), BLACK)
		m.box(Vector3(sx * 1.25, 1.9, -1.83), Vector3(0.22, 0.03, 0.03), BLACK)
	m.cylinder(Vector3(-1.22, 1.95, -1.95), Vector3.UP, 0.07, 1.6, 8, BLACK)
	m.cylinder(Vector3(-1.22, 2.76, -1.95), Vector3.UP, 0.085, 0.05, 8, Color(0.2, 0.2, 0.19))
	m.box(Vector3(1.0, 0.42, -0.08), Vector3(0.42, 0.46, 0.85), old)
	m.box(Vector3(-0.95, 0.4, -0.08), Vector3(0.4, 0.4, 0.6), BLACK)
	# Pritsche
	m.box(Vector3(0.0, 0.6, 1.75), Vector3(1.2, 0.5, 3.6), BLACK)
	m.box(Vector3(0.0, 0.95, 1.75), Vector3(2.44, 0.12, 3.62), wood)
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(sx * 1.19, 1.33, 1.75), Vector3(0.06, 0.64, 3.62), wood)
		for k in 2:
			m.box(Vector3(sx * 1.225, 1.16 + k * 0.3, 1.75), Vector3(0.02, 0.05, 3.62), woodd)
		for k in 3:
			m.box(Vector3(sx * 1.23, 1.33, 0.3 + k * 1.45), Vector3(0.04, 0.66, 0.08), old)
		m.box(Vector3(sx * 1.0, 0.22, 3.3), Vector3(0.45, 0.52, 0.03), BLACK)
		lamp.box(Vector3(sx * 1.02, 0.72, 3.59), Vector3(0.16, 0.08, 0.03), Color(0.9, 0.12, 0.08))
	m.box(Vector3(0.0, 1.33, -0.03), Vector3(2.44, 0.64, 0.06), wood)
	m.box(Vector3(0.0, 1.33, 3.53), Vector3(2.44, 0.64, 0.06), wood)
	m.box(Vector3(0.0, 1.16, 3.565), Vector3(2.44, 0.05, 0.02), woodd)
	m.box(Vector3(0.0, 1.46, 3.565), Vector3(2.44, 0.05, 0.02), woodd)
	var mesh := m.commit(null, mat_paint())
	g.commit(mesh, mat_glass())
	lamp.commit(mesh, mat_lamp())
	return mesh


# --- Dachs 4×4 ----------------------------------------------------------------------------

static func dachs_body() -> ArrayMesh:
	var m := TRMesh.new()
	var g := TRMesh.new()
	var lamp := TRMesh.new()
	var orange := Color(0.93, 0.5, 0.1)
	var orange_d := Color(0.78, 0.4, 0.07)
	var white := Color(0.9, 0.9, 0.87)
	var grey := Color(0.5, 0.52, 0.51)
	var grey_d := Color(0.38, 0.4, 0.39)
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(sx * 0.36, 0.07, 0.0), Vector3(0.12, 0.24, 5.0), BLACK)
	m.box(Vector3(0.0, 0.07, 0.0), Vector3(0.72, 0.1, 0.12), BLACK)
	# Stoßstange mit Anbauplatte
	m.box(Vector3(0.0, 0.2, -2.62), Vector3(2.05, 0.3, 0.22), BLACK)
	m.box(Vector3(0.0, 0.22, -2.75), Vector3(1.3, 0.38, 0.05), orange_d)
	# Haube und Grill
	m.wedge(0.36, 1.2, -2.6, -2.0, -2.48, -2.0, 0.72, 0.64, orange, 0.0, orange)
	m.box(Vector3(0.0, 0.78, -2.6), Vector3(0.9, 0.42, 0.05), BLACK)
	for k in 4:
		m.box(Vector3(0.0, 0.62 + k * 0.1, -2.63), Vector3(0.92, 0.03, 0.03), orange_d)
	for sx: float in [-1.0, 1.0]:
		m.cylinder(Vector3(sx * 0.82, 0.62, -2.6), Vector3.FORWARD, 0.12, 0.12, 10, BLACK)
		lamp.cylinder(Vector3(sx * 0.82, 0.62, -2.67), Vector3.FORWARD, 0.09, 0.03, 10, Color(1.0, 0.96, 0.78))
	# Große schwarze Kotflügel an beiden Achsen
	for z: float in [-1.55, 1.55]:
		for sx: float in [-1.0, 1.0]:
			var x0 := sx * 0.66
			var x1 := sx * 1.13
			m.box(Vector3(sx * 0.895, 0.87, z), Vector3(0.47, 0.06, 0.96), BLACK)
			m.hexa([Vector3(x0, 0.42, z - 0.82), Vector3(x1, 0.42, z - 0.82), Vector3(x1, 0.84, z - 0.48),
				Vector3(x0, 0.84, z - 0.48), Vector3(x0, 0.48, z - 0.86), Vector3(x1, 0.48, z - 0.86),
				Vector3(x1, 0.9, z - 0.48), Vector3(x0, 0.9, z - 0.48)], BLACK)
			m.hexa([Vector3(x0, 0.84, z + 0.48), Vector3(x1, 0.84, z + 0.48), Vector3(x1, 0.42, z + 0.82),
				Vector3(x0, 0.42, z + 0.82), Vector3(x0, 0.9, z + 0.48), Vector3(x1, 0.9, z + 0.48),
				Vector3(x1, 0.48, z + 0.86), Vector3(x0, 0.48, z + 0.86)], BLACK)
	# Fahrerhaus
	m.box(Vector3(0.0, 1.05, -1.3), Vector3(2.0, 0.7, 1.5), orange)
	var y0 := 1.4
	var y1 := 2.22
	m.wedge(y0, y1, -2.05, -0.55, -1.85, -0.55, 1.0, 0.95, orange, 0.0, orange)
	m.box(Vector3(0.0, 2.26, -1.22), Vector3(1.98, 0.08, 1.4), white)
	m.box(Vector3(0.0, 0.62, -0.52), Vector3(2.0, 0.12, 0.08), orange_d)
	for sx: float in [-1.0, 1.0]:
		var xa := sx * 0.06
		var xb := sx * 0.88
		g.quad_out(Vector3(xa, y0 + 0.07, -2.035), Vector3(xb, y0 + 0.07, -2.035), Vector3(xb * 0.97, y1 - 0.07, -1.875),
			Vector3(xa, y1 - 0.07, -1.875), Color.WHITE, Vector3(0.0, 0.3, -1.0))
		var xs := sx * 1.008
		g.quad_out(Vector3(xs, y0 + 0.08, -1.7), Vector3(xs, y0 + 0.08, -0.85), Vector3(xs, y1 - 0.08, -0.85),
			Vector3(xs, y1 - 0.08, -1.6), Color.WHITE, Vector3(sx, 0.0, 0.0))
		m.box(Vector3(sx * 1.2, 1.78, -1.95), Vector3(0.05, 0.28, 0.16), BLACK)
		m.box(Vector3(sx * 1.1, 1.68, -1.95), Vector3(0.2, 0.03, 0.03), BLACK)
		m.box(Vector3(sx * 0.95, 0.42, -1.25), Vector3(0.24, 0.05, 0.5), BLACK)
	g.quad_out(Vector3(-0.55, y0 + 0.12, -0.543), Vector3(0.55, y0 + 0.12, -0.543), Vector3(0.55, y1 - 0.1, -0.543),
		Vector3(-0.55, y1 - 0.1, -0.543), Color.WHITE, Vector3.BACK)
	# Rundumleuchte und Auspuff
	m.cylinder(Vector3(0.0, 2.33, -1.0), Vector3.UP, 0.1, 0.06, 8, BLACK)
	lamp.cylinder(Vector3(0.0, 2.42, -1.0), Vector3.UP, 0.075, 0.12, 8, Color(1.0, 0.62, 0.1))
	m.cylinder(Vector3(1.08, 1.68, -1.95), Vector3.UP, 0.06, 1.55, 8, BLACK)
	m.cylinder(Vector3(1.08, 2.46, -1.95), Vector3.UP, 0.075, 0.05, 8, Color(0.2, 0.2, 0.19))
	# Pritsche
	m.box(Vector3(0.0, 0.42, 1.05), Vector3(0.96, 0.34, 3.0), BLACK)
	m.box(Vector3(0.0, 0.66, 1.05), Vector3(2.12, 0.1, 3.0), grey)
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(sx * 1.035, 0.89, 1.05), Vector3(0.05, 0.36, 3.0), grey)
		m.box(Vector3(sx * 1.065, 0.89, 1.05), Vector3(0.02, 0.05, 3.0), grey_d)
		lamp.box(Vector3(sx * 0.88, 0.5, 2.565), Vector3(0.16, 0.08, 0.03), Color(0.9, 0.12, 0.08))
	m.box(Vector3(0.0, 0.89, 2.53), Vector3(2.12, 0.36, 0.05), grey)
	m.box(Vector3(0.0, 1.12, -0.42), Vector3(2.12, 0.82, 0.06), grey)
	for k in 4:
		m.box(Vector3(-0.75 + k * 0.5, 1.6, -0.42), Vector3(0.05, 0.16, 0.05), grey_d)
	m.box(Vector3(0.0, 1.68, -0.42), Vector3(2.12, 0.05, 0.06), grey_d)
	var mesh := m.commit(null, mat_paint())
	g.commit(mesh, mat_glass())
	lamp.commit(mesh, mat_lamp())
	return mesh


# --- Partikel ----------------------------------------------------------------------------

static func _spray_particles(col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 18
	p.lifetime = 0.8
	p.local_coords = false
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.06, 0.08)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.5
	bm.material = mat
	p.mesh = bm
	p.direction = Vector3(0, 1, 1)
	p.spread = 28.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	return p


## Weicher runder Fleck (für Rauch und Spritzwasser).
static func soft_dot() -> Texture2D:
	if not _mats.has("dot"):
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_mats["dot"] = t
	return _mats["dot"]


static func _splash_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 20
	p.lifetime = 0.6
	p.local_coords = false
	var qm := QuadMesh.new()
	qm.size = Vector2(0.22, 0.22)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = soft_dot()
	qm.material = mat
	p.mesh = qm
	p.direction = Vector3(0, 1, 0)
	p.spread = 55.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.6
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.6
	var grad := Gradient.new()
	grad.set_color(0, Color(0.85, 0.93, 0.95, 0.8))
	grad.set_color(1, Color(0.85, 0.93, 0.95, 0.0))
	p.color_ramp = grad
	return p


static func _smoke_particles(heavy: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 26 if heavy else 10
	p.lifetime = 1.8 if heavy else 1.4
	p.local_coords = false
	p.emitting = not heavy
	var qm := QuadMesh.new()
	qm.size = Vector2(0.55, 0.55)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = soft_dot()
	qm.material = mat
	p.mesh = qm
	p.direction = Vector3(0, 1, 0)
	p.spread = 14.0
	p.gravity = Vector3(0, 0.8, 0)
	p.initial_velocity_min = 1.4 if heavy else 0.8
	p.initial_velocity_max = 2.4 if heavy else 1.3
	p.damping_min = 0.6
	p.damping_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.5))
	curve.add_point(Vector2(1.0, 2.6 if heavy else 1.8))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	var c0 := Color(0.12, 0.12, 0.12, 0.6) if heavy else Color(0.5, 0.5, 0.5, 0.25)
	grad.set_color(0, c0)
	grad.set_color(1, Color(c0.r + 0.25, c0.g + 0.25, c0.b + 0.25, 0.0))
	p.color_ramp = grad
	return p


# --- Bäume und Felsen -----------------------------------------------------------------------

## kind: 0 Kiefer, 1 Fichte (schlank), 2 Laubbaum
static func tree_mesh(kind: int) -> ArrayMesh:
	var m := TRMesh.new()
	match kind:
		0:
			m.cylinder(Vector3(0, 0.8, 0), Vector3.UP, 0.18, 1.6, 6, Color(0.36, 0.25, 0.16))
			m.cone(Vector3(0, 1.1, 0), Vector3.UP, 1.65, 0.0, 2.2, 7, Color(0.16, 0.36, 0.2), Color(0.12, 0.28, 0.15))
			m.cone(Vector3(0, 2.2, 0), Vector3.UP, 1.3, 0.0, 1.9, 7, Color(0.18, 0.4, 0.22), Color(0.13, 0.3, 0.16), 0.4)
			m.cone(Vector3(0, 3.25, 0), Vector3.UP, 0.9, 0.0, 1.6, 7, Color(0.2, 0.44, 0.24), Color(0.14, 0.32, 0.17), 0.2)
		1:
			m.cylinder(Vector3(0, 0.7, 0), Vector3.UP, 0.16, 1.4, 6, Color(0.32, 0.22, 0.15))
			for k in 4:
				var y := 0.9 + k * 1.15
				m.cone(Vector3(0, y, 0), Vector3.UP, 1.25 - k * 0.24, 0.0, 1.8, 6,
					Color(0.1, 0.28 + k * 0.025, 0.17), Color(0.08, 0.22, 0.13), k * 0.5)
		_:
			m.cylinder(Vector3(0, 1.0, 0), Vector3.UP, 0.19, 2.0, 6, Color(0.42, 0.33, 0.24))
			var leaf := Color(0.36, 0.54, 0.2)
			var leaf_d := Color(0.28, 0.44, 0.15)
			m.cone(Vector3(0, 1.7, 0), Vector3.UP, 0.7, 1.75, 0.9, 7, leaf_d, leaf_d, 0.2)
			m.cone(Vector3(0, 2.6, 0), Vector3.UP, 1.75, 1.45, 1.1, 7, leaf, leaf, 0.2)
			m.cone(Vector3(0, 3.7, 0), Vector3.UP, 1.45, 0.0, 1.15, 7, Color(0.42, 0.6, 0.24), leaf, 0.2)
	return m.commit(null, mat_paint())


## Fels aus einem verbeulten Oktaeder (einmal unterteilt). Gibt [Mesh, Punkte für die Kollision] zurück.
static func rock_mesh(seed_value: int, size: Vector3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var base := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var faces := [[0, 2, 4], [4, 2, 1], [1, 2, 5], [5, 2, 0], [4, 3, 0], [1, 3, 4], [5, 3, 1], [0, 3, 5]]
	var pts: Array[Vector3] = []
	for v: Vector3 in base:
		pts.append(v)
	var tris: Array = []
	var mid := {}
	for f: Array in faces:
		var a: int = f[0]
		var b: int = f[1]
		var c: int = f[2]
		var ab := _mid(pts, mid, a, b)
		var bc := _mid(pts, mid, b, c)
		var ca := _mid(pts, mid, c, a)
		tris.append([a, ab, ca])
		tris.append([ab, b, bc])
		tris.append([ca, bc, c])
		tris.append([ab, bc, ca])
	var out := PackedVector3Array()
	for i in pts.size():
		var p := pts[i].normalized() * rng.randf_range(0.78, 1.12)
		p = Vector3(p.x * size.x, p.y * size.y, p.z * size.z)
		if p.y < -size.y * 0.35:
			p.y = -size.y * 0.35
		pts[i] = p
		out.append(p)
	var m := TRMesh.new()
	for t: Array in tris:
		var a: Vector3 = pts[t[0]]
		var b: Vector3 = pts[t[1]]
		var c: Vector3 = pts[t[2]]
		var shade := rng.randf_range(0.42, 0.56)
		var col := Color(shade, shade * 0.99, shade * 0.95)
		m.tri_out(a, b, c, col, (a + b + c) / 3.0)
	return [m.commit(null, mat_paint()), out]


static func _mid(pts: Array[Vector3], cache: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if cache.has(key):
		return cache[key]
	pts.append((pts[a] + pts[b]).normalized())
	cache[key] = pts.size() - 1
	return pts.size() - 1
