class_name CSEffects
extends Node3D
## Sichtbare Effekte: Leuchtspuren, Einschläge (Staub, Einschusslöcher), Treffer, Granaten im Flug,
## Rauchwolken aus Low-Poly-Kugeln, Explosionen, abgeworfene Waffen und die Bombe.
## Partikel, Spuren und Einschusslöcher laufen über je ein MultiMesh (ein Zeichenaufruf).

const MAX_PARTS := 360
const MAX_TRACERS := 40
const MAX_DECALS := 64

var match_ref: CSMatch
var viewer: CSAgent                    ## eigene Figur (Leuchtspur ab der Waffe in der Ich-Ansicht)
var camera: Camera3D

var _parts_mm: MultiMeshInstance3D
var _glow_mm: MultiMeshInstance3D
var _parts: Array[Dictionary] = []
var _tracer_mm: MultiMeshInstance3D
var _tracers: Array[Dictionary] = []
var _decal_mm: MultiMeshInstance3D
var _decal_i := 0
var _decal_n := 0
var _smokes := {}                      ## uid → MeshInstance3D
var _nades := {}                       ## uid → MeshInstance3D
var _pickups := {}                     ## uid → MeshInstance3D
var _balls: Array[Dictionary] = []     ## Feuerbälle {node, t, dur, r0, r1}
var _bomb: MeshInstance3D
var _bomb_light: MeshInstance3D
var _light_t := 0.0
var _rng := RandomNumberGenerator.new()
var shake := 0.0


func setup(m: CSMatch) -> void:
	match_ref = m
	name = "Effekte"
	_rng.seed = 99
	_parts_mm = _make_mm(_unit_cube(), CSMesh.mat_paint(), MAX_PARTS)
	_glow_mm = _make_mm(_unit_cube(), CSMesh.mat_glow(), MAX_PARTS)
	_tracer_mm = _make_mm(_unit_cube(), CSMesh.mat_additive(), MAX_TRACERS)
	_decal_mm = _make_mm(_unit_quad(), CSMesh.mat_paint(), MAX_DECALS)
	_decal_mm.multimesh.visible_instance_count = 0
	_bomb = MeshInstance3D.new()
	_bomb.mesh = CSArt.weapon_mesh("bombe")
	_bomb.scale = Vector3.ONE * 1.6
	_bomb.visible = false
	add_child(_bomb)
	_bomb_light = MeshInstance3D.new()
	var lm := CSMesh.new()
	lm.box(Vector3(0, 0.12, -0.02), Vector3(0.03, 0.03, 0.03), Color(1, 0.15, 0.1))
	_bomb_light.mesh = lm.commit(null, CSMesh.mat_glow())
	_bomb_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bomb.add_child(_bomb_light)
	m.event.connect(_on_event)


func _make_mm(mesh: Mesh, mat: Material, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Partikel fliegen überall herum: nicht wegschneiden
	mi.custom_aabb = AABB(Vector3(-20, -10, -20), Vector3(100, 60, 130))
	add_child(mi)
	return mi


static func _unit_cube() -> ArrayMesh:
	var m := CSMesh.new()
	m.box(Vector3.ZERO, Vector3.ONE, Color.WHITE)
	return m.commit()


static func _unit_quad() -> ArrayMesh:
	var m := CSMesh.new()
	m.quad(Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0), Color.WHITE)
	return m.commit()


func clear() -> void:
	_parts.clear()
	_tracers.clear()
	for k in _smokes:
		_smokes[k].queue_free()
	_smokes.clear()
	for k in _nades:
		_nades[k].queue_free()
	_nades.clear()
	for k in _pickups:
		_pickups[k].queue_free()
	_pickups.clear()
	for b in _balls:
		b["node"].queue_free()
	_balls.clear()
	_decal_n = 0
	_decal_mm.multimesh.visible_instance_count = 0


# --- Ereignisse -----------------------------------------------------------------------------

func _on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"round_start":
			clear()
		"shot":
			var a: CSAgent = d["agent"]
			var start := _muzzle_world(a, d["id"])
			var k := 0
			for r: Dictionary in d["results"]:
				var end: Vector3 = r["end"]
				if k < 3:
					tracer(start, end)
				k += 1
				if r["agent"] != null:
					_blood(end, r["dir"])
				elif r["world"]:
					_impact(end, r["normal"])
		"explosion":
			_explosion(d["kind"], d["pos"])
		"beep":
			_light_t = 0.12


## Mündung einer Waffe in Weltkoordinaten (ungefähr; für die eigene Waffe rechts unten im Bild).
func _muzzle_world(a: CSAgent, id: String) -> Vector3:
	if a == viewer and camera != null and a.alive:
		var b := camera.global_transform.basis
		return camera.global_position + b * Vector3(0.09, -0.08, -0.45)
	var eye := a.eye_pos()
	var right := Vector3(cos(a.yaw), 0, -sin(a.yaw))
	return eye + right * 0.12 + Vector3(0, -0.15, 0) + a.view_dir() * absf(CSArt.muzzle_z(id) - 0.3)


func tracer(a: Vector3, b: Vector3) -> void:
	if _tracers.size() >= MAX_TRACERS:
		_tracers.pop_front()
	_tracers.append({"a": a, "b": b, "t": 0.0, "life": 0.06})


func _impact(p: Vector3, n: Vector3) -> void:
	for i in 4:
		var v := (n * _rng.randf_range(1.0, 2.5) + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1.2), _rng.randf_range(-1, 1)))
		_spawn(p + n * 0.03, v, Color8(150, 128, 98), _rng.randf_range(0.03, 0.06), 0.45, 9.0, false)
	_decal(p, n)


func _blood(p: Vector3, dir: Vector3) -> void:
	for i in 3:
		var v := dir * _rng.randf_range(0.5, 1.5) + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.2, 1.0), _rng.randf_range(-0.6, 0.6))
		_spawn(p, v, Color8(130, 20, 18), _rng.randf_range(0.03, 0.05), 0.35, 9.0, false)


func _decal(p: Vector3, n: Vector3) -> void:
	var mm := _decal_mm.multimesh
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	var basis := Basis.looking_at(-n, up).scaled(Vector3.ONE * _rng.randf_range(0.05, 0.08))
	mm.set_instance_transform(_decal_i, Transform3D(basis, p + n * 0.012))
	mm.set_instance_color(_decal_i, Color8(40, 34, 28))
	_decal_i = (_decal_i + 1) % MAX_DECALS
	_decal_n = mini(_decal_n + 1, MAX_DECALS)
	mm.visible_instance_count = _decal_n


func _explosion(kind: String, p: Vector3) -> void:
	match kind:
		"he":
			_fireball(p, 0.3, 2.6, 0.28, Color8(240, 120, 40))
			_fireball(p + Vector3(0, 0.2, 0), 0.2, 1.7, 0.2, Color8(255, 226, 140))
			for i in 6:
				var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.6, 1.4), _rng.randf_range(-1, 1)) * 1.5
				_spawn(p + Vector3(0, 0.4, 0), v, Color8(80, 74, 68), _rng.randf_range(0.35, 0.6), 1.4, 0.5, false)
			for i in 26:
				var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.2, 1.4), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(4, 10)
				_spawn(p, v, Color8(255, 200, 90), _rng.randf_range(0.04, 0.08), 0.5, 14.0, true)
			for i in 12:
				var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.5, 1.5), _rng.randf_range(-1, 1)) * _rng.randf_range(2, 5)
				_spawn(p, v, Color8(70, 62, 52), _rng.randf_range(0.08, 0.16), 0.9, 10.0, false)
			shake = maxf(shake, 0.5)
		"blend":
			_fireball(p, 0.2, 1.6, 0.14, Color8(255, 255, 240))
			for i in 10:
				var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.5, 1), _rng.randf_range(-1, 1)) * 5.0
				_spawn(p, v, Color8(255, 255, 220), 0.04, 0.3, 4.0, true)
		"rauch":
			for i in 8:
				var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.2, 1), _rng.randf_range(-1, 1)) * 2.0
				_spawn(p, v, Color8(180, 180, 176), 0.12, 0.6, 2.0, false)
		"bomb":
			_fireball(p, 1.0, 11.0, 0.6, Color8(255, 150, 50))
			_fireball(p + Vector3(0, 2, 0), 0.5, 7.0, 0.8, Color8(255, 210, 120))
			for i in 80:
				var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.1, 1.5), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(6, 18)
				_spawn(p + Vector3(0, 0.5, 0), v, Color8(255, 190, 80), _rng.randf_range(0.06, 0.14), 1.0, 12.0, true)
			for i in 40:
				var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.5, 2), _rng.randf_range(-1, 1)) * _rng.randf_range(3, 9)
				_spawn(p, v, Color8(60, 54, 46), _rng.randf_range(0.15, 0.35), 1.6, 9.0, false)
			shake = 1.4


func _fireball(p: Vector3, r0: float, r1: float, dur: float, col: Color) -> void:
	var m := CSMesh.new()
	m.ball(Vector3.ZERO, 1.0, col, 1)
	var mi := MeshInstance3D.new()
	mi.mesh = m.commit(null, CSMesh.mat_glow())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	mi.global_position = p
	mi.scale = Vector3.ONE * r0
	_balls.append({"node": mi, "t": 0.0, "dur": dur, "r0": r0, "r1": r1})


func _spawn(p: Vector3, v: Vector3, col: Color, size: float, life: float, gravity: float, glow: bool) -> void:
	if _parts.size() >= MAX_PARTS:
		_parts.pop_front()
	_parts.append({"p": p, "v": v, "c": col, "s": size, "t": 0.0, "life": life, "g": gravity, "glow": glow,
		"rot": Basis(Vector3(_rng.randf(), _rng.randf(), _rng.randf()).normalized(), _rng.randf() * TAU)})


# --- Jedes Bild -----------------------------------------------------------------------------

func update(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 1.8)
	_update_parts(dt)
	_update_tracers(dt)
	_update_balls(dt)
	if match_ref == null:
		return
	_update_smokes()
	_update_nades(dt)
	_update_pickups()
	_update_bomb(dt)


func _update_parts(dt: float) -> void:
	var mm := _parts_mm.multimesh
	var gm := _glow_mm.multimesh
	var n := 0
	var ng := 0
	var keep: Array[Dictionary] = []
	for p in _parts:
		p["t"] += dt
		if p["t"] >= p["life"]:
			continue
		var v: Vector3 = p["v"]
		v.y -= float(p["g"]) * dt
		v *= 1.0 - 1.5 * dt
		p["v"] = v
		var pos: Vector3 = p["p"] + v * dt
		if pos.y < 0.02 and v.y < 0.0:
			pos.y = 0.02
			p["v"] = Vector3(v.x * 0.5, -v.y * 0.2, v.z * 0.5)
		p["p"] = pos
		keep.append(p)
		var k := 1.0 - float(p["t"]) / float(p["life"])
		var s := float(p["s"]) * (0.4 + 0.6 * k)
		var tr := Transform3D(p["rot"].scaled(Vector3.ONE * s), pos)
		if p["glow"]:
			gm.set_instance_transform(ng, tr)
			gm.set_instance_color(ng, p["c"])
			ng += 1
		else:
			mm.set_instance_transform(n, tr)
			mm.set_instance_color(n, p["c"])
			n += 1
	_parts = keep
	mm.visible_instance_count = n
	gm.visible_instance_count = ng


func _update_tracers(dt: float) -> void:
	var mm := _tracer_mm.multimesh
	var n := 0
	var keep: Array[Dictionary] = []
	for t in _tracers:
		t["t"] += dt
		if t["t"] >= t["life"]:
			continue
		keep.append(t)
		var a: Vector3 = t["a"]
		var b: Vector3 = t["b"]
		var d := b - a
		var length := d.length()
		if length < 0.2:
			continue
		var z := d / length
		var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
		var x := up.cross(z).normalized()
		var y := z.cross(x)
		var w := 0.012
		var basis := Basis(x * w, y * w, z * length)
		mm.set_instance_transform(n, Transform3D(basis, (a + b) / 2.0))
		var k := 1.0 - float(t["t"]) / float(t["life"])
		mm.set_instance_color(n, Color(1.0, 0.85, 0.5, 0.75 * k))
		n += 1
	_tracers = keep
	mm.visible_instance_count = n


func _update_balls(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for b in _balls:
		b["t"] += dt
		var k := float(b["t"]) / float(b["dur"])
		var node: MeshInstance3D = b["node"]
		if k >= 1.0:
			node.queue_free()
			continue
		var r := lerpf(b["r0"], b["r1"], ease(k, 0.3))
		# am Ende schrumpfen statt ausblenden (deckende Kugeln)
		if k > 0.6:
			r *= 1.0 - (k - 0.6) / 0.4
		node.scale = Vector3.ONE * maxf(r, 0.01)
		keep.append(b)
	_balls = keep


func _update_smokes() -> void:
	var alive := {}
	for s: Dictionary in match_ref.nades.smokes:
		var uid: int = s["uid"]
		alive[uid] = true
		if not _smokes.has(uid):
			var mi := MeshInstance3D.new()
			mi.mesh = _smoke_mesh(uid)
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(mi)
			mi.global_position = s["pos"]
			_smokes[uid] = mi
		var node: MeshInstance3D = _smokes[uid]
		var r := CSGrenades.smoke_radius(s["t"]) / CSGrenades.SMOKE_RADIUS
		node.scale = Vector3(r, r * 0.8, r)
		node.rotation.y = float(s["t"]) * 0.05
	for uid in _smokes.keys():
		if not alive.has(uid):
			_smokes[uid].queue_free()
			_smokes.erase(uid)


var _smoke_cache: ArrayMesh

func _smoke_mesh(_uid: int) -> ArrayMesh:
	if _smoke_cache != null:
		return _smoke_cache
	var m := CSMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var R := CSGrenades.SMOKE_RADIUS
	for i in 18:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1.0), rng.randf_range(-1, 1)).normalized()
		var dist := rng.randf_range(0.0, 0.62) * R
		var c := dir * dist
		c.y = maxf(c.y, -0.1) + R * 0.35
		var g := rng.randf_range(0.5, 0.64)
		m.ball(c, rng.randf_range(0.36, 0.55) * R, Color(g, g * 1.01, g * 1.04), 1)
	_smoke_cache = m.commit(null, CSMesh.mat_paint())
	return _smoke_cache


func _update_nades(dt: float) -> void:
	var alive := {}
	for g: Dictionary in match_ref.nades.flying:
		var uid: int = g["uid"]
		alive[uid] = true
		if not _nades.has(uid):
			var mi := MeshInstance3D.new()
			mi.mesh = CSArt.weapon_mesh(g["id"])
			mi.scale = Vector3.ONE * 1.5
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(mi)
			_nades[uid] = mi
		var node: MeshInstance3D = _nades[uid]
		var f := Engine.get_physics_interpolation_fraction()
		node.global_position = (g["prev"] as Vector3).lerp(g["pos"], f)
		var v: Vector3 = g["vel"]
		node.rotation += Vector3(v.length() * dt * 2.0, v.length() * dt, 0)
	for uid in _nades.keys():
		if not alive.has(uid):
			_nades[uid].queue_free()
			_nades.erase(uid)


func _update_pickups() -> void:
	var alive := {}
	for p: Dictionary in match_ref.pickups:
		var uid: int = p["uid"]
		alive[uid] = true
		if not _pickups.has(uid):
			var mi := MeshInstance3D.new()
			mi.mesh = CSArt.weapon_mesh(p["id"])
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(mi)
			_pickups[uid] = mi
		var node: MeshInstance3D = _pickups[uid]
		node.global_position = p["pos"] + Vector3(0, 0.03, 0)
		node.rotation = Vector3(0, p["yaw"], PI * 0.5) if p["rest"] else Vector3(float(p["t"]) * 6.0, p["yaw"], 0)
	for uid in _pickups.keys():
		if not alive.has(uid):
			_pickups[uid].queue_free()
			_pickups.erase(uid)


func _update_bomb(dt: float) -> void:
	var st := match_ref.bomb_state
	_bomb.visible = st == "dropped" or st == "planted" or st == "defused"
	if _bomb.visible:
		_bomb.global_position = match_ref.bomb_pos + Vector3(0, 0.02, 0)
	_light_t = maxf(0.0, _light_t - dt)
	_bomb_light.visible = st == "planted" and _light_t > 0.0
