class_name CSModel
extends Node3D
## Darstellung einer Spielfigur von außen: Körper aus Einzelteilen, prozedural animiert
## (Laufen, Ducken, Zielen nach oben/unten, Nachladen, Mündungsfeuer, Umfallen).
## Wird jedes Bild aus dem Zustand der Figur gesetzt und zwischen den Takten interpoliert.

var agent: CSAgent
var team := -1
var body_root: Node3D
var hips: Node3D
var torso: MeshInstance3D
var head: MeshInstance3D
var aim: Node3D
var arms: MeshInstance3D
var weapon: MeshInstance3D
var muzzle: MeshInstance3D
var thigh: Array[MeshInstance3D] = []
var shin: Array[MeshInstance3D] = []
var marker: MeshInstance3D
var bomb_back: MeshInstance3D
var show_marker := false

var _weapon_id := ""
var _kind := ""
var _phase := 0.0
var _speed := 0.0
var _death_t := 0.0
var _death_axis := Vector3.RIGHT
var _was_alive := true
var _last_shot_seq := 0
var _kick := 0.0


func setup(a: CSAgent) -> void:
	agent = a
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	body_root = Node3D.new()
	add_child(body_root)
	hips = Node3D.new()
	body_root.add_child(hips)
	for side in [-1.0, 1.0]:
		var th := MeshInstance3D.new()
		th.position = Vector3(side * 0.1, 0.0, 0.0)
		hips.add_child(th)
		var sh := MeshInstance3D.new()
		sh.position = Vector3(0, -0.45, 0)
		th.add_child(sh)
		thigh.append(th)
		shin.append(sh)
	torso = MeshInstance3D.new()
	hips.add_child(torso)
	head = MeshInstance3D.new()
	head.position = Vector3(0, 0.54, 0)
	torso.add_child(head)
	aim = Node3D.new()
	aim.position = Vector3(0, 0.47, 0)
	torso.add_child(aim)
	arms = MeshInstance3D.new()
	aim.add_child(arms)
	weapon = MeshInstance3D.new()
	aim.add_child(weapon)
	muzzle = MeshInstance3D.new()
	muzzle.mesh = CSArt.muzzle_mesh()
	muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.visible = false
	weapon.add_child(muzzle)
	bomb_back = MeshInstance3D.new()
	bomb_back.mesh = CSArt.weapon_mesh("bombe")
	bomb_back.position = Vector3(0, 0.3, 0.16)
	bomb_back.rotation = Vector3(PI * 0.5, 0, 0)
	torso.add_child(bomb_back)
	marker = MeshInstance3D.new()
	marker.position = Vector3(0, 2.15, 0)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	_apply_team()


func _apply_team() -> void:
	team = agent.team
	for th in thigh:
		th.mesh = CSArt.part_mesh(team, "thigh")
	for sh in shin:
		sh.mesh = CSArt.part_mesh(team, "shin")
	torso.mesh = CSArt.part_mesh(team, "torso")
	head.mesh = CSArt.part_mesh(team, "head")
	marker.mesh = CSArt.marker_mesh(team)
	_kind = ""
	_weapon_id = "?"


## Jedes Bild: Lage aus den beiden letzten Takten mischen, dann animieren.
func update_from(frac: float, dt: float) -> void:
	if agent.team != team:
		_apply_team()
	var a := agent
	var pos := a.prev_pos.lerp(a.global_position, frac)
	var yaw := lerp_angle(a.prev_yaw, a.yaw, frac)
	global_position = pos
	rotation = Vector3(0, yaw, 0)
	marker.visible = show_marker and a.alive
	if a.alive:
		if not _was_alive:
			body_root.transform = Transform3D.IDENTITY
		_was_alive = true
		_animate_alive(dt)
	else:
		if _was_alive:
			_was_alive = false
			_death_t = 0.0
			var hit := a.last_hit_dir
			var local := Basis(Vector3.UP, -yaw) * Vector3(hit.x, 0, hit.z)
			if local.length() < 0.1:
				local = Vector3(0, 0, 1)
			_death_axis = Vector3.UP.cross(local.normalized()).normalized()
			muzzle.visible = false
		_death_t = minf(_death_t + dt, 0.55)
		var t := ease(_death_t / 0.55, 0.4)
		body_root.transform = Transform3D(Basis(_death_axis, t * PI * 0.48), Vector3(0, 0.12 * t, 0))
		# Beine strecken
		for i in 2:
			thigh[i].rotation.x = lerpf(thigh[i].rotation.x, 0.15, t)
			shin[i].rotation.x = lerpf(shin[i].rotation.x, -0.1, t)
		hips.position.y = lerpf(hips.position.y, 0.95, t)


func _animate_alive(dt: float) -> void:
	var a := agent
	# Waffe tauschen
	var id := a.weapon_id()
	if a.planting:
		id = "bombe"
	elif a.defusing:
		id = "kit"
	if id != _weapon_id:
		_weapon_id = id
		var kind := CSArt.hold_kind(id)
		var am: Array = CSArt.arms_mesh(a.team, kind)
		arms.mesh = am[0]
		weapon.transform = am[1]
		weapon.mesh = CSArt.weapon_mesh(id) if id != "" else null
		muzzle.position = Vector3(0, CSArt.muzzle_y(id), CSArt.muzzle_z(id))
		_kind = kind
	bomb_back.visible = a.has_bomb and not a.planting
	# Laufen
	var v := Vector2(a.velocity.x, a.velocity.z).length()
	_speed = lerpf(_speed, v, 1.0 - exp(-10.0 * dt))
	_phase += _speed / 1.5 * TAU * dt
	var amp := clampf(_speed / 6.0, 0.0, 1.0) * 0.62
	var crouch := a.crouch_amt
	var air := not a.on_ground
	var s := sin(_phase)
	var bend_thigh := crouch * 1.35
	var bend_knee := crouch * 2.0
	for i in 2:
		var sign_i := 1.0 if i == 0 else -1.0
		var swing := s * amp * sign_i * (1.0 - crouch * 0.6)
		var th_x := bend_thigh + swing + (0.35 if air else 0.0)
		var kn_x := -bend_knee - maxf(0.0, -s * sign_i) * amp * 1.3 - (0.6 if air else 0.0)
		thigh[i].rotation.x = th_x
		shin[i].rotation.x = kn_x
	hips.position.y = lerpf(0.95, 0.5, crouch) + absf(cos(_phase)) * 0.025 * amp / 0.62
	# Oberkörper und Zielen
	var pitch := a.pitch
	if a.planting or a.defusing:
		pitch = -0.9
	var lean := -crouch * 0.26
	torso.rotation.x = lean + pitch * 0.3
	head.rotation.x = pitch * 0.45
	var aim_x := pitch - torso.rotation.x
	# Rückstoß und Nachladen
	if a.shot_seq != _last_shot_seq:
		_last_shot_seq = a.shot_seq
		_kick = 1.0
	_kick = maxf(0.0, _kick - dt * 9.0)
	var reload := 0.0
	if a.reload_t > 0.0 and a.reload_total > 0.0:
		reload = sin(clampf(1.0 - a.reload_t / a.reload_total, 0.0, 1.0) * PI)
	aim.rotation = Vector3(aim_x - reload * 0.5 + _kick * 0.08, 0, reload * 0.6)
	aim.position = Vector3(0, 0.47, _kick * 0.04)
	muzzle.visible = a.muzzle_t > 0.0 and _kind in ["rifle", "pistol"]
	if muzzle.visible:
		muzzle.rotation.z = randf() * TAU
