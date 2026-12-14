class_name SKKartView
extends Node3D
## Grafik eines Karts samt Fahrer. Liest den Zustand von SKKart und stellt ihn jedes Bild zwischen den
## Physiktakten weich dar (eigene Interpolation, Godots Physik-Interpolation ist für diese Knoten aus).
## Räder drehen und lenken, das Lenkrad dreht sich, die Hände greifen es per Zwei-Gelenk-IK, der Kopf schaut
## in die Kurve (oder nach hinten), Haare, Ohren, Schweife und Flügel schwingen. Dazu Driftfunken,
## Auspuffflammen beim Schub, Schatten.

var kart: SKKart
var layout := {}
var cdef := {}
var body_mi: MeshInstance3D
var wheels: Array[Node3D] = []       ## 0 vorne links, 1 vorne rechts, 2 hinten links, 3 hinten rechts
var wheel_spin: Array[Node3D] = []
var steer_node: Node3D
var char_root: Node3D
var head_node: Node3D
var arms: Array[Node3D] = []         ## Oberarm L, Unterarm L, Oberarm R, Unterarm R
var extras: Array[Node3D] = []
var extra_defs: Array = []
var shadow: MeshInstance3D
var sparks: Array[MeshInstance3D] = []
var flames: Array[MeshInstance3D] = []
var aura: MeshInstance3D
var aura_mat: StandardMaterial3D
var steer_vis := 0.0
var lean := 0.0
var t := 0.0
var bounce := 0.0
var bounce_v := 0.0
var _hair_a: Array[float] = [0.0, 0.0, 0.0]
var _ear_a := 0.0
var _ear_v := 0.0
var _prev_vel := Vector3.ZERO
var lod_far := false
var celebrate := false
var throw_t := 0.0
var look_back := false
var hide_for_ghost := false


func setup(k: SKKart) -> void:
	kart = k
	name = "Kart_%d" % k.id
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ch := SKDefs.char_def(k.char_id)
	var c1: Color = ch["c1"]
	var c2: Color = ch["c2"]
	layout = SKKartModel.layout(k.kart_id)
	body_mi = _mi(SKKartModel.body_mesh(k.kart_id, c1, c2), self, "Kart")
	# Räder
	var heavy: bool = k.kart_id == "brecher"
	for i in 4:
		var front := i < 2
		var side := -1.0 if i % 2 == 0 else 1.0
		var r := float(layout["r_f"] if front else layout["r_r"])
		var w := float(layout["w_f"] if front else layout["w_r"])
		var pivot := Node3D.new()
		pivot.name = "Rad_%d" % i
		pivot.position = Vector3(side * float(layout["track_f"] if front else layout["track_r"]), r,
			float(layout["front_z"] if front else layout["rear_z"]))
		add_child(pivot)
		var spin := Node3D.new()
		pivot.add_child(spin)
		_mi(SKKartModel.wheel_mesh(r, w, c2, heavy), spin, "Reifen")
		if side < 0.0:
			spin.scale = Vector3(-1, 1, 1)
		wheels.append(pivot)
		wheel_spin.append(spin)
	# Lenkrad
	steer_node = Node3D.new()
	steer_node.position = layout["wheel"]
	add_child(steer_node)
	_mi(SKKartModel.steering_mesh(c2), steer_node, "Lenkrad")
	# Fahrer
	cdef = SKChars.build(k.char_id)
	char_root = Node3D.new()
	char_root.name = "Fahrer"
	char_root.position = layout["seat"]
	var sc := float(cdef["scale"])
	char_root.scale = Vector3(sc, sc, sc)
	add_child(char_root)
	_mi(cdef["body"], char_root, "Koerper")
	head_node = Node3D.new()
	head_node.position = cdef["head_pivot"]
	char_root.add_child(head_node)
	_mi(cdef["head"], head_node, "Kopf")
	for side in 2:
		var up := Node3D.new()
		char_root.add_child(up)
		_mi(cdef["upper_mesh"], up, "Oberarm")
		var fo := Node3D.new()
		char_root.add_child(fo)
		_mi(cdef["fore_mesh"], fo, "Unterarm")
		arms.append(up)
		arms.append(fo)
	for e: Dictionary in cdef["extras"]:
		var n := Node3D.new()
		var parent: Node3D = head_node if str(e.get("parent", "")) == "head" else char_root
		if parent == head_node:
			n.position = (e["pivot"] as Vector3) - (cdef["head_pivot"] as Vector3)
		else:
			n.position = e["pivot"]
		parent.add_child(n)
		_mi(e["mesh"], n, "Anhang")
		extras.append(n)
		extra_defs.append(e)
	# Schatten
	shadow = MeshInstance3D.new()
	shadow.mesh = SKProps.get_mesh("schatten")
	shadow.top_level = true
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(shadow)
	# Funken an den Hinterrädern und Flammen am Auspuff
	for i in 2:
		var sp := MeshInstance3D.new()
		sp.mesh = SKFx.spark_mesh()
		sp.material_override = SKArt.additive()
		sp.visible = false
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.position = Vector3((-1.0 if i == 0 else 1.0) * float(layout["track_r"]), 0.05, float(layout["rear_z"]) + 0.2)
		add_child(sp)
		sparks.append(sp)
	for e: Vector3 in layout["exhaust"]:
		var fl := MeshInstance3D.new()
		fl.mesh = SKFx.flame_mesh()
		fl.material_override = SKArt.additive()
		fl.visible = false
		fl.position = e
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fl)
		flames.append(fl)
	aura = MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = 1.25
	am.height = 1.7
	am.radial_segments = 16
	am.rings = 8
	aura.mesh = am
	aura_mat = StandardMaterial3D.new()
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura_mat.no_depth_test = false
	aura.material_override = aura_mat
	aura.position = Vector3(0, 0.6, 0)
	aura.visible = false
	add_child(aura)


func _mi(mesh: Mesh, parent: Node3D, nm: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(mi)
	return mi


## Pose für dieses Bild (frac = Anteil zwischen den letzten beiden Physiktakten).
func update(frac: float, dt: float, cam_pos: Vector3) -> void:
	t += dt
	var k := kart
	var pos := k.prev_pos.lerp(k.pos, frac)
	var fwd := k.prev_fwd.lerp(k.fwd, frac).normalized()
	var up := k.prev_up.lerp(k.up, frac).normalized()
	if fwd.length_squared() < 0.5:
		fwd = Vector3.FORWARD
	var right := fwd.cross(up).normalized()
	fwd = up.cross(right).normalized()
	# Federung: kleines Nachwippen bei Landungen und Bodenwellen
	var acc := (k.vel - _prev_vel) / maxf(dt, 0.001)
	_prev_vel = k.vel
	bounce_v += (-bounce * 180.0 - bounce_v * 14.0) * dt
	if k.events.has("land"):
		bounce_v -= 2.5
	bounce += bounce_v * dt
	var b := Basis(right, up, -fwd)
	# Drift-Schräglage, Treffer-Drehung, Überschlag
	var yaw_extra := k.visual_yaw + k.visual_spin
	b = b * Basis(Vector3.UP, yaw_extra)
	if absf(k.visual_flip) > 0.001:
		b = b * Basis(Vector3.RIGHT, -k.visual_flip)
	# in Kurven leicht nach außen legen
	var lat := acc.dot(right)
	lean = lerpf(lean, clampf(-lat * 0.012, -0.12, 0.12), clampf(dt * 6.0, 0.0, 1.0))
	b = b * Basis(Vector3.BACK, lean)
	var sc := k.scale
	var squash := 1.0
	if k.squish_t > 0.0:
		squash = 0.3
	b = b.scaled_local(Vector3(sc, sc * squash, sc))
	transform = Transform3D(b, pos + up * (bounce * 0.12))
	# Räder
	steer_vis = lerpf(steer_vis, k.in_steer if k.controllable() else 0.0, clampf(dt * 10.0, 0.0, 1.0))
	for i in 4:
		var front := i < 2
		var r := float(layout["r_f"] if front else layout["r_r"])
		var ang := wheel_spin[i].rotation.x - k.speed * dt / r * 0.5
		wheel_spin[i].rotation.x = fmod(ang, TAU)
		if front:
			wheels[i].rotation.y = -steer_vis * 0.45
	# Lenkrad
	var tilt := deg_to_rad(float(layout["wheel_tilt"]))
	var steer_ang := steer_vis * 1.25
	steer_node.basis = Basis(Vector3.RIGHT, tilt) * Basis(Vector3.FORWARD, -steer_ang)
	_animate_driver(dt, steer_ang, tilt)
	_effects(dt, pos, up)
	visible = not hide_for_ghost
	if k.ghost_t > 0.0:
		# Geist: flimmert
		visible = fmod(t * 12.0, 1.0) > 0.35 or not hide_for_ghost


func _animate_driver(dt: float, steer_ang: float, tilt: float) -> void:
	var sc := float(cdef["scale"])
	var seat: Vector3 = layout["seat"]
	var wc: Vector3 = layout["wheel"]
	var wb := Basis(Vector3.RIGHT, tilt) * Basis(Vector3.FORWARD, -steer_ang)
	var L1 := float(cdef["upper"])
	var L2 := float(cdef["fore"])
	var sh: Vector3 = cdef["shoulder"]
	var cheer := celebrate or kart.state == SKKart.St.LAUNCH or kart.state == SKKart.St.TUMBLE
	throw_t = maxf(0.0, throw_t - dt)
	for side in 2:
		var sgn := -1.0 if side == 0 else 1.0
		var shoulder := Vector3(sh.x * sgn, sh.y, sh.z)
		var grip_k := wc + wb * Vector3(sgn * 0.15, -0.015, 0.0)
		var target := (grip_k - seat) / sc
		if cheer:
			target = shoulder + Vector3(sgn * 0.12, 0.34 + sin(t * 14.0 + side) * 0.04, -0.05)
		elif throw_t > 0.0 and side == 0:
			target = shoulder + Vector3(-0.05, 0.3, 0.05)
		var pole := Vector3(sgn * 0.9, -0.7, 0.4).normalized()
		var res := _ik(shoulder, target, L1, L2, pole)
		var elbow: Vector3 = res[0]
		var wrist: Vector3 = res[1]
		_orient(arms[side * 2], shoulder, elbow)
		_orient(arms[side * 2 + 1], elbow, wrist)
	# Kopf: in die Kurve schauen, beim Zurückschauen umdrehen, bei Treffern wackeln
	var yaw := -steer_vis * 0.32
	if look_back:
		yaw = PI * 0.75
	var tilt_h := 0.0
	if kart.state != SKKart.St.NONE:
		tilt_h = sin(t * 20.0) * 0.25
	if celebrate:
		tilt_h = sin(t * 9.0) * 0.12
	var hb := head_node.basis.get_euler()
	head_node.basis = Basis.from_euler(Vector3(lerpf(hb.x, -0.05 + bounce * 0.4, dt * 8.0), lerp_angle(hb.y, yaw, clampf(dt * 7.0, 0.0, 1.0)), tilt_h))
	# Anhängsel
	var spd := absf(kart.speed)
	for i in extras.size():
		var e: Dictionary = extra_defs[i]
		var n := extras[i]
		match str(e["kind"]):
			"hair":
				var j := int(e["seg"])
				var target_a := clampf(0.15 + spd * 0.035, 0.0, 1.1) + sin(t * 9.0 + j * 0.8) * 0.06 * (1.0 + spd * 0.05)
				_hair_a[j] = lerpf(_hair_a[j], target_a, clampf(dt * (6.0 - j), 0.0, 1.0))
				# Glieder aneinanderhängen
				var p0: Vector3 = (extra_defs[0]["pivot"] as Vector3)
				var p := p0
				for q in j:
					p += Vector3(0, -cos(_hair_a[q]), sin(_hair_a[q])) * 0.13
				n.position = p
				n.basis = Basis(Vector3.RIGHT, _hair_a[j]) * Basis(Vector3.FORWARD, -steer_vis * 0.15 * (j + 1))
			"ear":
				_ear_v += (-_ear_a * 60.0 - _ear_v * 5.0 + bounce_v * 3.0) * dt
				_ear_a += _ear_v * dt
				var side := float(e.get("side", 1.0))
				n.basis = Basis(Vector3.RIGHT, clampf(spd * 0.03, 0.0, 0.9)) * Basis(Vector3.FORWARD, side * (0.2 + _ear_a))
			"ear_up":
				var side2 := float(e.get("side", 1.0))
				n.basis = Basis(Vector3.FORWARD, side2 * (sin(t * 3.0 + side2) * 0.05)) * Basis(Vector3.RIGHT, clampf(spd * 0.01, 0.0, 0.25))
			"tail":
				n.basis = Basis(Vector3.UP, sin(t * (10.0 if spd < 20.0 else 16.0)) * 0.6) * Basis(Vector3.RIGHT, -0.4)
			"tail_big":
				n.basis = Basis(Vector3.UP, sin(t * 2.4) * 0.25 - steer_vis * 0.3) * Basis(Vector3.RIGHT, clampf(spd * 0.012, 0.0, 0.35))
			"wing":
				var side3 := float(e.get("side", 1.0))
				n.basis = Basis(Vector3.UP, side3 * (0.3 + sin(t * 22.0) * 0.45))
			"antenna":
				n.basis = Basis(Vector3.FORWARD, sin(t * 7.0) * 0.08 - steer_vis * 0.2) * Basis(Vector3.RIGHT, -bounce * 2.0 + clampf(spd * 0.01, 0.0, 0.3))


## Zwei-Gelenk-IK: Ellenbogen und Handgelenk für Schulter s und Ziel g.
func _ik(s: Vector3, g: Vector3, a: float, b: float, pole: Vector3) -> Array:
	var d := g - s
	var dist := clampf(d.length(), absf(a - b) + 0.01, a + b - 0.002)
	var dir := d.normalized() if d.length_squared() > 1e-8 else Vector3.FORWARD
	var x := (a * a - b * b + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(a * a - x * x, 0.0))
	var perp := (pole - dir * pole.dot(dir))
	if perp.length_squared() < 1e-6:
		perp = Vector3.DOWN
	perp = perp.normalized()
	var elbow := s + dir * x + perp * h
	var wrist := s + dir * dist
	return [elbow, wrist]


## Knoten so drehen, dass seine y-Achse von a nach b zeigt (Ursprung in a).
func _orient(n: Node3D, a: Vector3, b: Vector3) -> void:
	var y := (b - a).normalized()
	if y.length_squared() < 0.5:
		y = Vector3.UP
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y).normalized()
	n.transform = Transform3D(Basis(x, y, z), a)


func _effects(dt: float, pos: Vector3, up: Vector3) -> void:
	var k := kart
	# Schatten auf dem Boden
	if k.hit.ok and k.respawn_t <= 0.0:
		var ground := k.hit.pos
		var hgt := (pos - ground).dot(k.hit.n)
		var r := 1.2 * k.scale * clampf(1.0 - hgt * 0.08, 0.4, 1.0)
		var sb := Basis(k.hit.r, k.hit.n, -k.hit.t).scaled_local(Vector3(r, 1.0, r * 1.25))
		shadow.global_transform = Transform3D(sb, ground + k.hit.n * 0.04)
		shadow.visible = true
	else:
		shadow.visible = false
	# Driftfunken
	var spark_col := Color(0, 0, 0)
	if k.drift_dir != 0:
		if k.sparks == 1:
			spark_col = Color(0.35, 0.6, 1.0)
		elif k.sparks == 2:
			spark_col = Color(1.0, 0.35, 0.18)
		else:
			spark_col = Color(1.0, 0.85, 0.5) * 0.35
	for i in sparks.size():
		var sp := sparks[i]
		sp.visible = spark_col != Color(0, 0, 0) and k.on_ground
		if sp.visible:
			var f := 0.6 + 0.5 * absf(sin(t * 47.0 + i * 2.0))
			sp.scale = Vector3(f, f, f) * (1.0 if k.sparks > 0 else 0.6)
			sp.rotation.z = t * 9.0 + i
			_set_tint(sp, spark_col)
	# Auspuffflammen bei Schub
	var boosting := k.boost_t > 0.0
	for fl in flames:
		fl.visible = boosting
		if boosting:
			var big := 1.0 if k.boost_kind != "mt" else 0.7
			var f2 := (0.8 + 0.4 * absf(sin(t * 53.0))) * big
			fl.scale = Vector3(f2, f2, f2 * 1.4)
			_set_tint(fl, Color(1.0, 0.55, 0.15) if k.boost_kind != "mt" else Color(0.4, 0.6, 1.0))
	# Stern: Regenbogen-Schimmer
	aura.visible = k.star_t > 0.0
	if k.star_t > 0.0:
		aura_mat.albedo_color = Color.from_hsv(fmod(t * 1.5, 1.0), 0.8, 1.0, 0.35)


## Farbe der additiven Effekte (Material je Knoten, einmal angelegt).
func _set_tint(mi: MeshInstance3D, c: Color) -> void:
	var mat: StandardMaterial3D = mi.get_meta("mat") if mi.has_meta("mat") else null
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		mi.material_override = mat
		mi.set_meta("mat", mat)
	mat.albedo_color = c
