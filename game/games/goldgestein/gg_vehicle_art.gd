class_name GGVehicleArt
extends Node3D
## Sichtbare Kipper, Radlader und Planierraupen. Die Modelle baut tools/modelle/fahrzeuge.py (models/<id>.glb), jedes
## bewegliche Teil liegt dort mit seinem Drehpunkt. Hier: Zusammensetzen, Gelenke, Zylinder, Räder und Ketten je Takt
## (Godot zeichnet sie weich), dazu Anzeigen im Führerhaus, Arbeitslicht und Abgas. Der Bagger hat GGExcavatorArt.

const INTERIOR_RANGE := 40.0     ## weiter weg ist der Innenraum durch die Scheiben nicht zu erkennen
const LOGO := "res://games/goldgestein/tex/steinwerk.png"

var v: GGVehicle
var p := {}                      ## Teile des Modells (Name → Knoten)
var cab: Node3D
var eye := Vector3.ZERO
var front: Node3D                ## Vorderwagen bei Knicklenkung, sonst this
var heap: MeshInstance3D
var _mat: ShaderMaterial
var _lit: ShaderMaterial
var _is_lit := false
var _wheels: Array[Node3D] = []
var _shoes: Array[MultiMesh] = []
var _shoe_pos := PackedFloat64Array([INF, INF])
var _spots: Array[SpotLight3D] = []
var _smoke: GPUParticles3D
var _vp: SubViewport
var _panel: Panel2D
var _heap_tex: ImageTexture
var _s := 1.0                    ## Maßstab der Kleinteile (wie im Modellbauer)


static func build(vehicle: GGVehicle) -> GGVehicleArt:
	var a := GGVehicleArt.new()
	a.name = "Modell"
	a.v = vehicle
	vehicle.add_child(a)
	a._build()
	return a


func _build() -> void:
	var paint: Color = GGDefs.PAINT[v.vtype]
	_mat = GGMats.machine(paint)
	_lit = GGMats.machine(paint, true)
	var s: Node = (load("res://games/goldgestein/models/%s.glb" % v.id) as PackedScene).instantiate()
	for n: Node in s.get_children():
		s.remove_child(n)
		n.owner = null
		p[str(n.name)] = n
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_override = GGMats.get_mat("Glass") if str(n.name) == "Glas" else _mat
	s.free()
	front = self
	if str(v.def.get("steer_mode", "")) == "knick":
		front = Node3D.new()
		front.name = "Vorderwagen"
		add_child(front)
	var used := _wheel_parts()
	match v.vtype:
		"kipper":
			_build_truck()
		"lader":
			_build_loader()
		"raupe":
			_build_dozer()
	_build_cab()
	for n: String in p:
		var nd: Node = p[n]
		if nd.get_parent() == null and not n in used:
			add_child(nd)
	pose()


func _take(parent: Node3D, names: Array) -> void:
	for n: String in names:
		if p.has(n):
			_put(p[n], parent)


## Teil an einen Elternknoten hängen; die Lage in der Datei gilt gegenüber dem Fahrzeug
func _put(n: Node3D, parent: Node3D) -> void:
	if parent != self and parent != front:
		var o := Vector3.ZERO
		var q := parent
		while q != self and q != front:
			o += q.position
			q = q.get_parent()
		n.position -= o
	parent.add_child(n)


func _build_cab() -> void:
	cab = p["Kabine"]
	if cab.get_parent() == null:
		add_child(cab)
	_take(cab, ["Innen", "Glas", "Lenkrad", "JoyL", "JoyR", "TafelA", "TafelB", "Auge"])
	eye = (p["Auge"] as Node3D).position
	for n: String in ["Innen", "Lenkrad", "JoyL", "JoyR", "TafelA", "TafelB"]:
		if p.has(n):
			var m := p[n] as MeshInstance3D
			m.visibility_range_end = INTERIOR_RANGE
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(p["Glas"] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Schriftzug (Bild) oder Typ (Text) auf ein Teil setzen; Lage und Höhe kommen vom leeren Knoten im Modell
func _sign(parent: Node3D, at: Vector3, h: float, yaw: float, roll: float, logo: bool, col := Color(0.05, 0.05, 0.055)) -> void:
	var n: GeometryInstance3D
	if logo:
		var t := load(LOGO) as Texture2D
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.45
		m.albedo_color = col
		m.albedo_texture = t
		var q := QuadMesh.new()
		q.size = Vector2(h * t.get_width() / t.get_height(), h)
		q.material = m
		n = MeshInstance3D.new()
		(n as MeshInstance3D).mesh = q
	else:
		var l := Label3D.new()
		l.text = str(v.def["name"]).get_slice(" ", 1)
		l.font = SystemFont.new()
		(l.font as SystemFont).font_weight = 800
		l.font_size = 96
		l.outline_size = 0
		l.pixel_size = h / 70.0
		l.double_sided = false
		l.modulate = col
		l.shaded = true
		n = l
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 70.0
	n.position = at
	n.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll)
	parent.add_child(n)


## Schilder an beiden Seiten und hinten: leere Knoten „Logo“, „Typ“ (rechte Seite) und „TypHeck“ im Modell
func _signs(side_parent: Node3D, rear_parent: Node3D) -> void:
	for n: String in ["Logo", "Typ"]:
		if not p.has(n):
			continue
		var e := p[n] as Node3D
		_put(e, side_parent)
		for sx: float in [-1.0, 1.0]:
			_sign(side_parent, Vector3(sx * e.position.x, e.position.y, e.position.z), e.scale.x, sx * PI * 0.5, sx * e.rotation.x, n == "Logo")
	if p.has("TypHeck"):
		var e := p["TypHeck"] as Node3D
		_put(e, rear_parent)
		_sign(rear_parent, e.position, e.scale.x, 0.0, 0.0, false)


# --- Aufbau je Art --------------------------------------------------------------------------------------------

func _wheel_parts() -> Array:
	for wh in v.wheels:
		var src: MeshInstance3D = p["RadHinten"] if p.has("RadHinten") and wh.axle > 0 else p["Rad"]
		var pivot := Node3D.new()
		pivot.name = "Rad%d" % _wheels.size()
		(front if wh.steer_sign > 0.0 and front != self else self).add_child(pivot)
		var spin := Node3D.new()
		pivot.add_child(spin)
		var m := MeshInstance3D.new()
		m.mesh = src.mesh
		m.material_override = _mat
		m.rotation.y = PI if wh.pos0.x < 0.0 else 0.0
		spin.add_child(m)
		_wheels.append(pivot)
	for n: String in ["Rad", "RadHinten"]:
		if p.has(n):
			(p[n] as Node).free()
			p.erase(n)
	return []


## Zylinder: Rohr und Stangen (n + „Rohr“, „Stange1“ …) i-mal an parent hängen
func _cylinder(n: String, parent: Node3D, count := 1) -> Array:
	var out := []
	for i in count:
		var c := []
		for part: String in ["Rohr", "Stange1", "Stange2"]:
			if p.has(n + part):
				var m := (p[n + part] as MeshInstance3D).duplicate() as MeshInstance3D
				parent.add_child(m)
				c.append(m)
		var box := (c[0] as MeshInstance3D).get_aabb()
		out.append({"t": c, "len": -box.position.z})
	for part: String in ["Rohr", "Stange1", "Stange2"]:
		if p.has(n + part):
			(p[n + part] as Node).free()
			p.erase(n + part)
	return out


var _cyl_a: Array = []
var _cyl_b: Array = []
var _cyl_c: Array = []


func _build_truck() -> void:
	var t := v as GGTruck
	_s = float(v.def["wheel_r"]) / 0.8
	var bed_parent := front if front != self and t.tip_dir < 0 else self
	if front != self and t.tip_dir > 0:
		_take(front, ["Vorn", "Kabine", "PAuspuff"])
	else:
		_take(front, ["Vorn"])
	_take(bed_parent, ["Mulde"])
	if p.has("Klappe"):
		_put(p["Klappe"], p["Mulde"])
	_cyl_a = _cylinder("Kipp", bed_parent, 2 if (t.bed_def["cyl"][0] as Vector3).x > 0.0 else 1)
	if p.has("LenkRohr"):
		_cyl_c = _cylinder("Lenk", self, 2)
	_signs(p["Mulde"], p.get("Klappe", p["Mulde"]) if t.tip_dir > 0 else self)
	# Ladung: feines Gitter, die Höhen kommen als kleine Textur aus der Erdphysik
	var bs: Vector3 = t.bed_def["size"]
	var hm := PlaneMesh.new()
	hm.size = Vector2(bs.x, bs.z)
	hm.subdivide_width = 18
	hm.subdivide_depth = 30
	heap = MeshInstance3D.new()
	heap.name = "Ladung"
	heap.mesh = hm
	var hmat := GGTerrainView.shader_mat("bed")
	hmat.set_shader_parameter("soil_tex", GGTerrainView.tex("soil"))
	# Eingezogene Kanten des Blechs wie form() im Modellbauer: dort endet die sichtbare Ladung
	hmat.set_shader_parameter("belly", Vector2(minf(0.17 * bs.x, 0.55 * _s), 0.36 * bs.y))
	hmat.set_shader_parameter("head", Vector2(0.11 * bs.z, 1.12 * bs.y))
	hmat.set_shader_parameter("rear", Vector2(0.17 * bs.z, 0.10 * bs.y))
	hmat.set_shader_parameter("tail", float(t.tip_dir))
	heap.material_override = hmat
	heap.position = t.bed_center - t.hinge
	heap.custom_aabb = AABB(Vector3(-bs.x * 0.5, -0.1, -bs.z * 0.5), Vector3(bs.x, bs.y * 2.5, bs.z))
	heap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heap.visible = false
	(p["Mulde"] as Node3D).add_child(heap)


func _build_loader() -> void:
	_s = float(v.def["wheel_r"]) / 0.78
	_take(front, ["Vorn", "Arm"])
	_take(p["Arm"], ["Umlenk", "Lenker", "Schaufel"])
	_cyl_a = _cylinder("Hub", front, 2)
	_cyl_b = _cylinder("Kipp", p["Arm"])
	_cyl_c = _cylinder("Lenk", self, 2)
	_signs(p["Arm"], self)


func _build_dozer() -> void:
	_s = float(v.def["blade_w"]) / 3.6
	_cyl_a = _cylinder("Hub", self, 2)
	_cyl_b = _cylinder("Strebe", self, 2)
	_take(self, ["Schild", "Schubarm", "Rumpf"])
	var a2 := (p["Schubarm"] as Node3D).duplicate()
	add_child(a2)
	p["Schubarm1"] = a2
	_signs(p["Rumpf"], self)
	# Kettenglieder
	var g := p["Glied"] as MeshInstance3D
	var th := float(v.def["track_h"])
	var total := 2.0 * (float(v.def["track_len"]) - th + PI * (th * 0.5 - 0.075 * th / 0.85))
	var mesh := g.mesh
	g.free()
	p.erase("Glied")
	for t in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = roundi(total / (0.185 * th / 0.85))
		_shoes.append(mm)
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = _mat
		n.custom_aabb = AABB(Vector3(-float(v.def["track_gauge"]), -0.1, -float(v.def["track_len"]) * 0.6), Vector3(float(v.def["track_gauge"]) * 2.0, th + 0.2, float(v.def["track_len"]) * 1.2))
		add_child(n)


# --- Je Takt --------------------------------------------------------------------------------------------------

static func _aim(n: Node3D, from: Vector3, to: Vector3) -> void:
	var z := (from - to).normalized()
	var x := (Vector3.UP if absf(z.y) < 0.95 else Vector3.BACK).cross(z).normalized()
	if absf(z.x) < 0.7:
		x = (Vector3.RIGHT - z * z.x).normalized()
	n.transform = Transform3D(Basis(x, z.cross(x), z), from)


## Zylinder zwischen den Lagern a (Rohr) und b (Stange); bei zwei Stufen fährt die erste halb mit aus
static func _cyl(c: Dictionary, a: Vector3, b: Vector3) -> void:
	var t: Array = c["t"]
	var dir := (b - a).normalized()
	var d := a.distance_to(b)
	_aim(t[0], a, b)
	for i in range(1, t.size()):
		_aim(t[i], a, b)
		(t[i] as Node3D).position = b if i == t.size() - 1 else a + dir * (float(c["len"]) + maxf(0.02, d - float(c["len"])) * 0.5)


func pose() -> void:
	match v.vtype:
		"kipper":
			_pose_truck(v as GGTruck)
		"lader":
			_pose_loader(v as GGLoader)
		"raupe":
			_pose_dozer(v as GGDozer)


func _pose_wheels() -> void:
	var hz := float(v.def.get("hinge_z", 0.0))
	if front != self:
		front.transform = Transform3D(Basis(Vector3.UP, v.steer_angle), Vector3(0, 0, hz)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -hz))
	for i in _wheels.size():
		var wh := v.wheels[i]
		var on_front := front != self and wh.steer_sign > 0.0
		_wheels[i].position = (wh.pos0 if on_front else wh.pos) + Vector3(0, (wh.x - wh.down) if wh.contact else -wh.down * 0.4, 0)
		_wheels[i].rotation = Vector3(0, 0.0 if front != self else wh.steer, 0)
		(_wheels[i].get_child(0) as Node3D).rotation = Vector3(-wh.angle, 0, 0)
	for i in _cyl_c.size():                         # Lenkzylinder am Knickgelenk
		var sx := (-1.0 if i == 0 else 1.0) * 0.30 * _s
		_cyl(_cyl_c[i], Vector3(sx, 0.02 * _s, hz + 0.55 * _s), front.transform * Vector3(sx, 0.02 * _s, hz - 0.32 * _s))


func _pose_truck(t: GGTruck) -> void:
	_pose_wheels()
	var bed := p["Mulde"] as Node3D
	bed.rotation = Vector3(t.bed_angle * float(t.tip_dir), 0, 0)
	var c: Array = t.bed_def["cyl"]
	for i in _cyl_a.size():
		var sx := Vector3(-1 if i == 0 else 1, 1, 1)
		_cyl(_cyl_a[i], c[0] * sx, bed.transform * (c[1] * sx - t.hinge))
	if p.has("Klappe"):                             # Heckklappe schwenkt an ihren Armen auf
		(p["Klappe"] as Node3D).rotation.x = -clampf((t.bed_angle - 0.10) * 1.4, 0.0, 1.05)


func _pose_loader(l: GGLoader) -> void:
	_pose_wheels()
	var arm := p["Arm"] as Node3D
	var ap := l.arm_pivot
	var al := l.arm_len
	var bd := l.bucket_d
	arm.rotation.x = l.arm
	(p["Schaufel"] as Node3D).rotation.x = l.tilt - l.arm
	var ax := minf(float(v.def["track"]) * 0.5 - float(v.def["wheel_w"]) * 0.5 - 0.10 * _s, 0.56 * _s)
	for i in 2:
		var sx := -ax if i == 0 else ax
		_cyl(_cyl_a[i], Vector3(sx, 0.16 * _s, -0.20 * _s), arm.transform * Vector3(sx, -0.005 * al, -0.47 * al))
	# Umlenkhebel: Schnittpunkt zweier Kreise um sein Lager und die Lasche der Schaufel (wie lader_z im Modellbauer);
	# Rechnung in der Ebene des Hubgerüsts (vorn, oben)
	var lug := Vector2(-0.06, 0.42) * bd
	var c := Vector2(0.56, 0.095) * al
	var dc := (Vector2(al, 0) - c).length()
	var hi := 1.03 * (dc + lug.length())
	var lo := 0.93 * (dc - lug.length())
	var rb := (hi - lo) * 0.5
	var ll := (hi + lo) * 0.5
	var g := Vector2(al, 0) + lug.rotated(l.tilt - l.arm)
	var d := c.distance_to(g)
	var u := (g - c) / d
	var k := (rb * rb - ll * ll + d * d) / (2.0 * d)
	var j := c + u * k + Vector2(u.y, -u.x) * sqrt(maxf(0.0, rb * rb - k * k))
	var top := c - (j - c) * 0.62
	var crank := p["Umlenk"] as Node3D
	crank.position = Vector3(0, c.y, -c.x)
	crank.rotation.x = (c - j).angle() - PI * 0.5
	_aim(p["Lenker"], Vector3(0, j.y, -j.x), Vector3(0, g.y, -g.x))
	var f := Vector2(-0.02, 0.10).rotated(-l.arm) * _s
	_cyl(_cyl_b[0], Vector3(0, f.y, -f.x), Vector3(0, top.y, -top.x))


func _pose_dozer(z: GGDozer) -> void:
	var b := p["Schild"] as Node3D
	b.position = Vector3(0, z.blade_y, z.blade_z)
	b.rotation = Vector3(0, 0, z.blade_tilt)
	var d := v.def
	var th := float(d["track_h"])
	var xa := float(d["track_gauge"]) * 0.5 + float(d["track_w"]) * 0.5 + 0.10 * _s
	var hub := (p["PHub"] as Node3D).position
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var arm := p["Schubarm"] if i == 0 else p["Schubarm1"] as Node3D
		var from := Vector3(sx * xa, th * 0.5, 0.06 * float(d["track_len"]))
		var to := b.transform * Vector3(sx * xa, 0.25 * z.blade_h, 0.44 * z.blade_h)
		_aim(arm, from, to)
		var len0 := Vector2(-z.blade_z - 0.44 * z.blade_h + 0.06 * float(d["track_len"]), 0.2 + 0.25 * z.blade_h - th * 0.5).length()
		arm.basis = arm.basis * Basis.from_scale(Vector3(1, 1, from.distance_to(to) / len0))
		_cyl(_cyl_a[i], Vector3(sx * hub.x, hub.y, hub.z), b.transform * Vector3(sx * hub.x, 0.55 * z.blade_h, 0.40 * z.blade_h))
		_cyl(_cyl_b[i], arm.transform * Vector3(0, 0.10 * _s, -len0 * 0.56), b.transform * Vector3(sx * xa, 0.77 * z.blade_h, 0.37 * z.blade_h))
	_pose_tracks()


func _pose_tracks() -> void:
	var th := float(v.def["track_h"])
	var k := th / 0.85
	var r := th * 0.5 - 0.075 * k
	var run := float(v.def["track_len"]) - th
	var arc := PI * r
	var total := 2.0 * (run + arc)
	for t in 2:
		if absf(v.track_spin[t] - _shoe_pos[t]) < 1e-4:
			continue
		_shoe_pos[t] = v.track_spin[t]
		var mm := _shoes[t]
		var x := float(v.def["track_gauge"]) * (-0.5 if t == 0 else 0.5)
		var n := mm.instance_count
		var fit := Basis.from_scale(Vector3(1, 1, total / n / (0.185 * k)))
		var off := fposmod(v.track_spin[t], total)
		for i in n:
			var w := fposmod(i * total / n + off, total)
			var pos: Vector2                        # (vorn, hoch)
			var ang: float
			if w < run:
				pos = Vector2(-run / 2 + w, th / 2 + r)
				ang = PI
			elif w < run + arc:
				var a := (w - run) / r
				pos = Vector2(run / 2 + sin(a) * r, th / 2 + cos(a) * r)
				ang = PI - a
			elif w < 2 * run + arc:
				pos = Vector2(run / 2 - (w - run - arc), th / 2 - r)
				ang = 0.0
			else:
				var a := (w - 2 * run - arc) / r
				pos = Vector2(-run / 2 - sin(a) * r, th / 2 - cos(a) * r)
				ang = -a
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, ang) * fit, Vector3(x, pos.y, -pos.x)))


# --- Je Bild --------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if v.light_on != _is_lit:
		_set_light(v.light_on)
	if _smoke != null:
		_smoke.emitting = v.controlled
	if not v.controlled:
		return
	if _vp == null:
		_build_live()
	_smoke.amount_ratio = clampf(0.3 + v.engine_load * 0.7, 0.0, 1.0)
	var k := minf(1.0, dt * 14.0)
	if p.has("Lenkrad"):
		(p["Lenkrad"] as Node3D).basis = Basis(Vector3.RIGHT, 0.62) * Basis(Vector3.UP, _steer_view() * 4.0)
	if p.has("JoyL"):
		(p["JoyL"] as Node3D).rotation = (p["JoyL"] as Node3D).rotation.lerp(Vector3(v.in_ly * 0.28, 0, -v.in_lx * 0.28), k)
	if p.has("JoyR"):
		(p["JoyR"] as Node3D).rotation = (p["JoyR"] as Node3D).rotation.lerp(Vector3(v.in_ry * 0.28, 0, -v.in_rx * 0.28), k)
	if Engine.get_process_frames() % 9 == 0:
		_panel.queue_redraw()
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _steer_view() -> float:
	return v.steer_angle if front != self or v.wheels.is_empty() else v.wheels[0].steer


## Bildschirme und Abgas gibt es erst, wenn jemand einsteigt (spart Speicher bei vielen abgestellten Maschinen)
func _build_live() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(576, 192)
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_panel = Panel2D.new()
	_panel.v = v
	_panel.size = Vector2(576, 192)
	_vp.add_child(_panel)
	for i in 2:
		var m := p["TafelA" if i == 0 else "TafelB"] as MeshInstance3D
		var box := m.get_aabb()
		var mat := GGTerrainView.shader_mat("anzeige")
		mat.set_shader_parameter("bild", _vp.get_texture())
		mat.set_shader_parameter("feld", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
		mat.set_shader_parameter("teil", Vector4(0, 0, 320.0 / 576.0, 112.0 / 192.0) if i == 0 else Vector4(320.0 / 576.0, 0, 256.0 / 576.0, 176.0 / 192.0))
		m.material_override = mat
	var e := p["PAuspuff"] as Node3D
	_smoke = GGExcavatorArt._puff(20, 1.3, 0.03, 12.0, Vector2(1.0, 1.8), Vector2(0.3, 0.45) * _s, Color(0.18, 0.18, 0.19, 0.06))
	e.add_child(_smoke)


func _set_light(on: bool) -> void:
	_is_lit = on
	if on and _spots.is_empty():
		var size: Vector3 = v.def["cab"]
		for sx: float in [-1.0, 1.0]:
			var n := SpotLight3D.new()
			n.position = Vector3(sx * size.x * 0.36, size.y + 0.12, -size.z * 0.5 - 0.05)
			n.rotation = Vector3(-0.30, -sx * 0.12, 0)
			n.spot_range = 28.0
			n.spot_angle = 44.0
			n.light_energy = 5.0
			n.light_color = Color(1, 0.95, 0.84)
			cab.add_child(n)
			_spots.append(n)
	for n in _spots:
		n.visible = on
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if m.material_override == (_mat if on else _lit):
			m.material_override = _lit if on else _mat


## Haufen in der Mulde: Höhen in die Textur des Gitters schreiben (nur wenn sich die Ladung bewegt hat).
func update_heap(t: GGTruck) -> void:
	heap.visible = t.load_vol > 0.002
	if not heap.visible:
		return
	var h := t.terrain.soil.bed_heights(t.nr)
	var nx := int(h[0])
	var nz := int(h[1])
	var img := Image.create_from_data(nx, nz, false, Image.FORMAT_RF, h.slice(5, 5 + nx * nz).to_byte_array())
	var mat := heap.material_override as ShaderMaterial
	if _heap_tex == null:
		_heap_tex = ImageTexture.create_from_image(img)
		mat.set_shader_parameter("hts", _heap_tex)
		mat.set_shader_parameter("size", (heap.mesh as PlaneMesh).size)
	else:
		_heap_tex.update(img)
	mat.set_shader_parameter("color", Color(h[2], h[3], h[4]))


## Livebild der Anzeigen: links Instrumente (Drehzahl, Tempo, Gang), rechts Bildschirm mit der Arbeit der Maschine
class Panel2D extends Control:
	const DIM := Color(0.45, 0.52, 0.57)
	const TEXT := Color(0.85, 0.9, 0.93)
	const BACK := Color(0.1, 0.14, 0.17)
	const WARM := Color(1, 0.72, 0.15)
	var v: GGVehicle

	func _put(at: Vector2, t: String, sz: int, col: Color, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		draw_string(ThemeDB.fallback_font, at, t.replace(".", ","), al, w, sz, col)

	func _gauge(c: Vector2, k: float, txt: String, unit: String) -> void:
		draw_circle(c, 48, Color(0.035, 0.05, 0.065))
		draw_arc(c, 45, PI * 0.75, PI * 2.25, 28, BACK, 5.0)
		draw_arc(c, 45, PI * 2.0, PI * 2.25, 8, Color(0.75, 0.16, 0.12), 5.0)
		for i in 7:
			var d := Vector2.from_angle(PI * (0.75 + 0.25 * i))
			draw_line(c + d * 33, c + d * 41, TEXT, 2.0)
		var q := Vector2.from_angle(PI * (0.75 + 1.5 * clampf(k, 0, 1)))
		draw_line(c - q * 6, c + q * 38, Color(1, 0.38, 0.12), 3.5)
		draw_circle(c, 6, DIM)
		_put(c + Vector2(-40, 34), txt, 19, TEXT, 80, HORIZONTAL_ALIGNMENT_CENTER)
		_put(c + Vector2(-40, 46), unit, 10, DIM, 80, HORIZONTAL_ALIGNMENT_CENTER)

	func _row(y: float, n: String, val: String) -> void:
		_put(Vector2(334, y), n, 17, DIM)
		_put(Vector2(440, y + 2), val, 25, TEXT, 122, HORIZONTAL_ALIGNMENT_RIGHT)

	func _bar(y: float, k: float, col: Color) -> void:
		draw_rect(Rect2(334, y, 228, 14), BACK)
		draw_rect(Rect2(334, y, 228 * clampf(k, 0, 1), 14), col)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.035, 0.05))
		var d := v.def
		var top := 2400.0 if v.vtype == "raupe" else float(d["engine"]["max"])
		var vmax := 12.0 if v.vtype == "raupe" else float(d["top_kmh"])
		_gauge(Vector2(58, 56), v.engine_rpm / top, "%.1f" % (v.engine_rpm / 1000.0), "1000/min")
		_gauge(Vector2(262, 56), v.speed / (vmax / 3.6), "%d" % roundi(v.speed * 3.6), "km/h")
		_put(Vector2(120, 62), ("R" if v.direction < 0 else str(v.gear)) if v.vtype != "raupe" else ("R" if v.speed_long < -0.1 else "V"), 44, TEXT, 80, HORIZONTAL_ALIGNMENT_CENTER)
		draw_circle(Vector2(142, 88), 6, Color(0.2, 0.9, 0.35) if v.light_on else BACK)
		draw_circle(Vector2(160, 88), 6, Color(0.95, 0.35, 0.2) if v.brake_eff > 0.05 or v.holding else BACK)
		draw_circle(Vector2(178, 88), 6, WARM if v.slip > 0.5 else BACK)
		if v is GGTruck:
			var t := v as GGTruck
			_row(28, "LADUNG", "%.1f m³" % t.load_vol)
			_bar(40, t.load_vol / t.cap, WARM if t.load_vol <= t.cap else Color(0.95, 0.35, 0.2))
			_row(82, "MULDE", "%d°" % roundi(rad_to_deg(t.bed_angle)))
			# Kipper von der Seite mit der Mulde in ihrem Winkel
			draw_line(Vector2(350, 158), Vector2(470, 158), DIM, 5.0)
			for x: float in [368.0, 432.0, 456.0]:
				draw_circle(Vector2(x, 164), 8, DIM)
			var a := -t.bed_angle * float(t.tip_dir)
			var hx := 466.0 if t.tip_dir > 0 else 354.0
			var pts := PackedVector2Array()
			for q: Vector2 in [Vector2(0, 0), Vector2(-86, 0), Vector2(-92, -30), Vector2(6, -22)]:
				pts.append(Vector2(hx, 152) + Vector2(q.x * t.tip_dir, q.y).rotated(-a))
			draw_colored_polygon(pts, WARM)
			_put(Vector2(486, 166), "%.1f t" % (t.load_vol * GGDefs.RHO / 1000.0), 20, TEXT, 76, HORIZONTAL_ALIGNMENT_RIGHT)
		elif v is GGLoader:
			var l := v as GGLoader
			_row(28, "SCHAUFEL", "%.1f m³" % l.bucket_vol)
			_bar(40, l.fill(), WARM)
			_row(82, "HÖHE", "%.1f m" % maxf(0.0, l.pivot_local().y + float(d["wheel_r"]) - 0.15 * l.bucket_d))
			_row(116, "NEIGUNG", "%d°" % roundi(rad_to_deg(l.tilt)))
			_put(Vector2(334, 150), "DRUCK", 17, DIM)
			draw_rect(Rect2(420, 137, 142, 14), BACK)
			draw_rect(Rect2(420, 137, 142 * v.pressure, 14), Color(0.3, 0.75, 0.6) if v.pressure < 0.75 else Color(0.95, 0.35, 0.2))
		elif v is GGDozer:
			var z := v as GGDozer
			_row(28, "SCHILD", "%+.2f m" % z.blade_y)
			_row(62, "NEIGUNG", "%+d°" % roundi(rad_to_deg(z.blade_tilt)))
			_row(96, "SCHIEBT", "%.1f m³" % z.pushed)
			_put(Vector2(334, 132), "KRAFT", 17, DIM)
			_bar(142, v.pressure, Color(0.3, 0.75, 0.6) if v.pressure < 0.75 else Color(0.95, 0.35, 0.2))
