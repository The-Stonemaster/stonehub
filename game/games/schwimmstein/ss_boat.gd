class_name SSBoat
extends RigidBody3D
## Ein Boot in Schwimmstein: Starrkörper (Jolt) mit eigener Wasserphysik.
##
## In jedem Physikschritt für jede Auftriebssäule des Rumpfs:
## - Auftrieb ρ·g·Fläche·Eintauchtiefe – die Tiefe folgt der echten Wasseroberfläche (Wellen, Kielwasser,
##   Wasserfall-Wellen), daher Krängen, Stampfen und Schaukeln von selbst
## - Wasserwiderstand relativ zur Strömung: längs wenig (Reibung der benetzten Fläche), quer viel
##   (Seitenfläche, Kiel/Schwert), senkrecht gedämpft; Gleitboote bekommen dynamischen Auftrieb (∝ v²)
## - im Wasserfall-Vorhang drückt fallendes Wasser von oben und bremst
## Dazu Wellenwiderstand (steigt nahe der Rumpfgeschwindigkeit steil an; Gleiter überwinden den Buckel),
## mitbewegte Wassermasse (Trägheit quer und senkrecht größer als längs) und der Antrieb der Bootsart.

const RHO := 1000.0
const G := 9.81
const FALL_P := 650.0          ## Druck des fallenden Wassers (N/m²)
const STROKE_TIME := 0.66      ## Paddelschlag gesamt (s)
const STROKE_POWER := 0.44     ## davon mit Kraft im Wasser
const OAR_CYCLE := 1.7         ## Ruderschlag (s)
const OAR_DRIVE := 0.55        ## Anteil Durchzug

var def: Dictionary
var water: SSWater
var kind := ""
var samples: Array = []
var hull_r := 3.0
var art: SSBoatModels.Parts
var girl: SSGirl
var visual: Node3D           ## Optik (Modell, Teile, Figur): folgt in jedem Bild der interpolierten Lage

# Eingaben (vom Spiel gesetzt)
var in_left := 0.0       ## LT: links paddeln/ziehen · Rückwärts · Schot fieren
var in_right := 0.0      ## RT: rechts paddeln/ziehen · Gas · Schot dicht
var in_back_l := 0.0     ## LB: Rückwärtsschlag links
var in_back_r := 0.0     ## RB: Rückwärtsschlag rechts
var in_steer := 0.0      ## Stick quer (−1 links … +1 rechts)
var in_fwd := 0.0        ## Stick vor (Muskelkraft: abwechselnd paddeln/ziehen)
var in_rev := 0.0        ## Stick zurück (rückwärts paddeln)

# Zustand (Anzeige, Ton, Figur)
var speed := 0.0
var speed_fwd := 0.0
var throttle := 0.0
var steer := 0.0
var paddle_side := 0     ## −1 links, +1 rechts, 0 ruht
var paddle_t := 1.0      ## Zeit im aktuellen Schlag
var paddle_dir := 1
var paddle_pow := 0.0
var last_side := 1
var oar_t := 1.0         ## Phase des Ruderschlags 0 … 1 (≥ 1 = ruht)
var oar_l := 0.0
var oar_r := 0.0
var cadence := 0.0
var pedal_angle := 0.0
var sheet := 0.45        ## 0 = dicht, 1 = ganz offen
var boom := 0.0
var luff := 0.0
var sail_load := 0.0
var wind_local := Vector2.ZERO
var hike := 0.0
var lean := 0.0
var prop_spin := 0.0
var heel := 0.0
var capsized := false
var _capsize_t := 0.0
var wet := 0.0
var in_fall := 0.0
var bump := 0.0
var slam := 0.0
var spray := 0.0
var on_ground := false
var anchored := false        ## Bootswahl: Boot bleibt am Platz (Segel offen, sanft gehalten)
var anchor := Vector3.ZERO
var last_step_usec := 0
var events: Array[String] = []
var _wake_t := 0.0
var _wake_alt := false
var _prev_vy := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func setup(boat: Dictionary, water_ref: SSWater, with_art := true) -> void:
	def = boat
	water = water_ref
	kind = str(def["kind"])
	name = "Boot_" + str(def["id"])
	mass = float(def["mass"])
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = def["com"]
	inertia = def["inertia"]
	gravity_scale = 0.0
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.0
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	collision_layer = 2
	collision_mask = 1
	var pm := PhysicsMaterial.new()
	pm.friction = 0.25
	pm.bounce = 0.3
	physics_material_override = pm
	samples = SSBoats.samples(def)
	var st: Array = def["stations"]
	hull_r = absf(float(st[0][0]) - float(st[st.size() - 1][0])) * 0.55 + 0.6
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = SSBoatModels.hull_points(def)
	cs.shape = shape
	add_child(cs)
	_ray.collision_mask = 1
	if kind == "sail":
		sheet = 0.45
	if with_art:
		visual = Node3D.new()
		visual.name = "Optik"
		visual.top_level = true
		visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(visual)
		art = SSBoatModels.build(visual, def)
		girl = SSGirl.new()
		visual.add_child(girl)
		girl.setup(self)


func _ready() -> void:
	_ray.exclude = [get_rid()]
	sync_visual()


func _process(_delta: float) -> void:
	sync_visual()


## Optik auf die interpolierte Lage setzen (ruckelfrei auch bei begrenzter Bildrate).
func sync_visual() -> void:
	if visual != null and is_inside_tree():
		visual.global_transform = get_global_transform_interpolated()


## Setzt das Boot an eine Stelle (Blickrichtung yaw, 0 = nach −z), ruhig im Wasser.
func place(pos: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	throttle = 0.0
	cadence = 0.0
	anchor = pos
	paddle_side = 0
	paddle_t = STROKE_TIME
	oar_t = 1.0
	capsized = false
	_capsize_t = 0.0
	reset_physics_interpolation()
	sync_visual()


## Aufrichten (nach Kentern): gleiche Stelle, aufrecht, etwas angehoben, Blickrichtung bleibt.
func upright() -> void:
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		fwd = global_transform.basis.y
		fwd.y = 0.0
	var yaw := atan2(-fwd.x, -fwd.z)
	var p := global_position
	place(Vector3(p.x, 0.15, p.z), yaw)
	events.append("upright")


func yaw_angle() -> float:
	var fwd := -global_transform.basis.z
	return atan2(-fwd.x, -fwd.z)


# --- Physikschritt -----------------------------------------------------------------------

func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	var t0 := Time.get_ticks_usec()
	var dt := st.step
	var xf := st.transform
	var bs := xf.basis.orthonormalized()
	xf.basis = bs
	var v := st.linear_velocity
	var w := st.angular_velocity
	var com := xf.origin + st.center_of_mass
	var fwd := -bs.z
	var right := bs.x
	var up := bs.y
	speed_fwd = v.dot(fwd)
	speed = v.length()
	var force := Vector3(0.0, -G * mass, 0.0)
	var torque := Vector3.ZERO
	water.prepare(Vector2(com.x, com.z), hull_r, 1.2, 0.03)

	# --- Rumpf im Wasser
	var cf := float(def["cf"])
	var c_lat := float(def["c_lat"])
	var c_vert := float(def["c_vert"])
	var lin_vert := float(def["lin_vert"])
	var plane_k := float(def["plane_k"])
	var n := samples.size()
	var m_s := mass / float(n)
	var wet_n := 0
	var fall_max := 0.0
	for s: Array in samples:
		var p: Vector3 = xf * (s[0] as Vector3)
		var area: float = s[1]
		var hs: float = s[2]
		var fl := water.fall_load_q(p.x, p.z)
		if fl > 0.01:
			var fd := Vector3(0.0, -FALL_P * area * fl, 0.0)
			force += fd
			torque += (p - com).cross(fd)
			fall_max = maxf(fall_max, fl)
		var d := water.height_q(p.x, p.z) - p.y
		if d <= 0.0:
			continue
		wet_n += 1
		var sub := minf(d, hs)
		var f := sub / hs
		var fb := Vector3(0.0, RHO * G * area * sub, 0.0)
		force += fb
		torque += (p + Vector3(0.0, sub * 0.5, 0.0) - com).cross(fb)
		var cur := water.current_q(p.x, p.z)
		var vp := v + w.cross(p - com)
		var rel := vp - Vector3(cur.x, 0.0, cur.y)
		var lx := rel.dot(right)
		var ly := rel.dot(up)
		var lz := rel.dot(-fwd)
		var fz := -0.5 * RHO * cf * area * (1.0 + 1.5 * f) * absf(lz) * lz
		var side_a := sub * float(s[3]) / float(def["n_lat"])
		var fx := -0.5 * RHO * c_lat * side_a * absf(lx) * lx - 40.0 * side_a * lx
		var fy := -0.5 * RHO * c_vert * area * absf(ly) * ly - lin_vert * area * ly
		if plane_k > 0.0 and speed_fwd > 0.5:
			fy += plane_k * area * clampf(sub / 0.08, 0.0, 1.0) * speed_fwd * speed_fwd
		if fl > 0.01:
			fx -= 120.0 * area * fl * lx
			fz -= 120.0 * area * fl * lz
		# keine Umkehr der Relativgeschwindigkeit in einem Schritt (stabil bei großen Kräften)
		var lim := m_s / dt
		fx = clampf(fx, -absf(lx) * lim * 1.5, absf(lx) * lim * 1.5)
		fz = clampf(fz, -absf(lz) * lim, absf(lz) * lim)
		var flc := up * fy - fwd * fz
		force += flc
		torque += (p - com).cross(flc)
		# Querkraft auf Höhe des Schwerpunkts: sonst kippt jedes schnelle Boot in Kurven nach außen
		var fq := right * fx
		var pq := p + up * (com - p).dot(up)
		force += fq
		torque += (pq - com).cross(fq)
	wet = float(wet_n) / float(n)
	in_fall = fall_max

	# --- Wellenwiderstand (am Schwerpunkt)
	var wave: Array = def["wave"]
	var cw := float(wave[0])
	if cw > 0.0 and wet > 0.05:
		var r := absf(speed_fwd) / float(wave[1])
		var wd := 0.0
		if bool(wave[2]):
			var r4 := r * r * r * r
			wd = cw * r4 / (1.0 + r4) / (1.0 + 0.22 * maxf(0.0, r - 1.6) * maxf(0.0, r - 1.6))
		else:
			wd = cw * r * r * r * r
		force += -fwd * signf(speed_fwd) * wd * mass * G * minf(1.0, wet * 1.6)
	# Buckel beim Angleiten: Bug hebt sich
	if bool(wave[2]) and speed_fwd > 0.5:
		var r := speed_fwd / float(wave[1])
		var hump := exp(-pow((r - 1.35) / 0.55, 2.0))
		torque += right * hump * mass * G * 0.045 * absf(float(def["stations"][0][0])) * throttle

	# --- Antrieb je Bootsart
	match kind:
		"paddle":
			_paddle(dt, xf, com, force, torque)
		"oars":
			_oars(dt, xf, com, force, torque)
		"pedal":
			_pedal(dt, xf, com, force, torque)
		"outboard", "sterndrive", "jet":
			_motor(dt, xf, com, force, torque)
		"hover":
			_hover(dt, xf, com, v, w, st, force, torque)
		"sail":
			_sail(dt, xf, com, v, w, force, torque)
	force = _force_acc
	torque = _torque_acc
	_force_acc = Vector3.ZERO
	_torque_acc = Vector3.ZERO

	# --- Bootswahl: sanft am Platz halten
	if anchored:
		var off := Vector3(anchor.x - com.x, 0.0, anchor.z - com.z)
		force += off * mass * 1.5 - Vector3(v.x, 0.0, v.z) * mass * 2.0
		torque += -up * w.dot(up) * float((def["inertia"] as Vector3).y) * 3.0
	# --- mitbewegte Wassermasse: Trägheit je Richtung
	var am: Vector3 = def["added"]
	var fl_loc := Vector3(force.dot(right) / (1.0 + am.x * wet), force.dot(up) / (1.0 + am.y * wet),
		force.dot(-fwd) / (1.0 + am.z * wet))
	var f_eff := right * fl_loc.x + up * fl_loc.y - fwd * fl_loc.z
	v += f_eff * (dt / mass)
	# Gleitrümpfe legen sich in die Kurve (der äußere Knick trägt) – sonst würden sie nach außen kippen
	var bank := float(def.get("bank", 0.0))
	if bank > 0.0 and wet > 0.1:
		torque += fwd * (-w.dot(up)) * maxf(speed_fwd, 0.0) * mass * bank
	# Dämpfung von Rollen, Stampfen und Gieren durch das Wasser (Rumpfform, Kiel)
	var ine: Vector3 = def["inertia"]
	var wl := Vector3(w.dot(right), w.dot(up), w.dot(fwd))
	var wd_k := minf(1.0, wet * 1.5)
	torque -= right * wl.x * ine.x * 1.4 * wd_k
	torque -= fwd * wl.z * ine.z * float(def.get("roll_damp", 1.6)) * wd_k
	torque -= up * wl.y * ine.y * (0.5 + 0.3 * minf(speed, 12.0)) * float(def.get("yaw_damp", 1.0)) * wd_k
	var inv_i: Basis = st.inverse_inertia_tensor
	w += (inv_i * torque) * (dt / (1.0 + float(def["added_rot"]) * wet))
	# leichte Luftdämpfung gegen ewiges Kreiseln
	w *= 1.0 - 0.15 * dt
	st.linear_velocity = v
	st.angular_velocity = w

	# --- Kontakte (Anstoßen), Aufklatschen, Kentern
	bump = 0.0
	for i in st.get_contact_count():
		bump = maxf(bump, st.get_contact_impulse(i).length() / mass)
	if bump > 0.6:
		events.append("bump")
	slam = maxf(0.0, -_prev_vy - 1.2) if wet > 0.2 and v.y > _prev_vy + 0.5 else 0.0
	if slam > 0.0:
		events.append("splash")
	_prev_vy = v.y
	heel = asin(clampf(right.y, -1.0, 1.0))
	if up.y < 0.25:
		_capsize_t += dt
		if _capsize_t > 1.2 and not capsized:
			capsized = true
			events.append("capsize")
	else:
		_capsize_t = 0.0
		capsized = false
	spray = clampf((absf(speed_fwd) - 3.0) / 10.0, 0.0, 1.0) * wet
	_emit_wake(dt, xf)
	last_step_usec = Time.get_ticks_usec() - t0


var _force_acc := Vector3.ZERO
var _torque_acc := Vector3.ZERO


## Die Antriebsfunktionen addieren über _add() zu den Summen des Schritts.
func _add(f: Vector3, at: Vector3, com: Vector3) -> void:
	_force_acc += f
	_torque_acc += (at - com).cross(f)


func _add_torque(t: Vector3) -> void:
	_torque_acc += t


func _paddle(dt: float, xf: Transform3D, com: Vector3, force: Vector3, torque: Vector3) -> void:
	_force_acc = force
	_torque_acc = torque
	var fwd := -xf.basis.z
	var right := xf.basis.x
	paddle_t += dt
	if paddle_t >= STROKE_TIME:
		# nächster Schlag nach Eingabe: LT/RT einzeln, Stick vor = abwechselnd, Stick quer = Bogenschlag
		var l := in_left
		var r := in_right
		var bl := in_back_l
		var br := in_back_r
		if in_fwd > 0.2 and l < 0.1 and r < 0.1:
			if in_steer > 0.3:
				l = in_fwd
			elif in_steer < -0.3:
				r = in_fwd
			elif last_side > 0:
				l = in_fwd
			else:
				r = in_fwd
		elif in_rev > 0.2 and bl < 0.1 and br < 0.1:
			if last_side > 0:
				bl = in_rev
			else:
				br = in_rev
		elif absf(in_steer) > 0.4 and l < 0.1 and r < 0.1 and bl < 0.1 and br < 0.1:
			if in_steer > 0.0:
				l = absf(in_steer) * 0.8
			else:
				r = absf(in_steer) * 0.8
		var side := 0
		var pw := 0.0
		var dir := 1
		if l > 0.1 and (r <= 0.1 or last_side > 0):
			side = -1
			pw = l
		elif r > 0.1:
			side = 1
			pw = r
		elif bl > 0.1:
			side = -1
			pw = bl
			dir = -1
		elif br > 0.1:
			side = 1
			pw = br
			dir = -1
		if side != 0:
			paddle_side = side
			paddle_dir = dir
			paddle_pow = pw
			paddle_t = 0.0
			last_side = side
			var blade := xf * Vector3(side * 0.95, 0.0, -0.45 if dir > 0 else 0.6)
			water.emit_ring(blade.x, blade.z, 0.022 * pw)
			events.append("paddle")
		else:
			paddle_side = 0
	if paddle_side != 0 and paddle_t < STROKE_POWER:
		var prof := sin(PI * paddle_t / STROKE_POWER)
		prof *= prof
		var mag := float(def["thrust"]) * paddle_pow * prof * paddle_dir
		var at := xf * Vector3(paddle_side * 0.85, -0.05, 0.1)
		_add(fwd * mag, at, com)
		# Bogenschlag beim Lenken: zusätzliches Drehmoment
		if absf(in_steer) > 0.3 and signf(in_steer) == -float(paddle_side) * paddle_dir:
			_add_torque(Vector3.UP * (-in_steer) * 55.0 * prof * paddle_pow)
	throttle = paddle_pow if paddle_side != 0 else 0.0


func _oars(dt: float, xf: Transform3D, com: Vector3, force: Vector3, torque: Vector3) -> void:
	_force_acc = force
	_torque_acc = torque
	var fwd := -xf.basis.z
	if oar_t >= 1.0:
		var l := maxf(in_left, in_fwd) - maxf(in_back_l, in_rev)
		var r := maxf(in_right, in_fwd) - maxf(in_back_r, in_rev)
		# Stick quer: links stärker ziehen dreht nach rechts (und umgekehrt), im Stand gegenläufig
		if absf(in_steer) > 0.25:
			l += in_steer * 0.9
			r -= in_steer * 0.9
		l = clampf(l, -1.0, 1.0)
		r = clampf(r, -1.0, 1.0)
		if absf(l) > 0.1 or absf(r) > 0.1:
			oar_l = l
			oar_r = r
			oar_t = 0.0
			for side in [-1.0, 1.0]:
				var b := xf * Vector3(side * 2.0, 0.0, -0.5)
				water.emit_ring(b.x, b.z, 0.025)
			events.append("oar")
	if oar_t < 1.0:
		oar_t += dt / OAR_CYCLE
		if oar_t < OAR_DRIVE:
			var prof := sin(PI * oar_t / OAR_DRIVE)
			var th := float(def["thrust"]) * prof
			var lock: Vector3 = def["oarlock"]
			_add(fwd * th * oar_l, xf * Vector3(-lock.x, 0.0, lock.z), com)
			_add(fwd * th * oar_r, xf * Vector3(lock.x, 0.0, lock.z), com)
	throttle = maxf(absf(oar_l), absf(oar_r)) if oar_t < 1.0 else 0.0


func _pedal(dt: float, xf: Transform3D, com: Vector3, force: Vector3, torque: Vector3) -> void:
	_force_acc = force
	_torque_acc = torque
	var fwd := -xf.basis.z
	var right := xf.basis.x
	var tgt := clampf(in_right + in_fwd - in_left - in_rev, -1.0, 1.0)
	cadence = lerpf(cadence, tgt, 1.0 - exp(-dt / 0.7))
	pedal_angle = wrapf(pedal_angle + cadence * 7.0 * dt, 0.0, TAU)
	var eff := 1.0 if cadence > 0.0 else 0.6
	_add(fwd * float(def["thrust"]) * cadence * eff * minf(1.0, wet * 2.0), xf * Vector3(0, -0.1, 1.3), com)
	steer = move_toward(steer, in_steer, dt * 2.0)
	_rudder(xf, com, float(def["rudder_k"]))
	throttle = absf(cadence)


func _rudder(xf: Transform3D, com: Vector3, k: float) -> void:
	var rp: Vector3 = def["rudder"]
	var at := xf * rp
	if water.height_q(at.x, at.z) - at.y < -0.05:
		return
	var right := xf.basis.x
	var f := -steer * float(def["steer_max"]) * k * speed_fwd * absf(speed_fwd)
	_add(right * f, at, com)


func _motor(dt: float, xf: Transform3D, com: Vector3, force: Vector3, torque: Vector3) -> void:
	_force_acc = force
	_torque_acc = torque
	var fwd := -xf.basis.z
	var up := xf.basis.y
	var tgt := clampf(in_right, 0.0, 1.0) - clampf(in_left, 0.0, 1.0) * float(def["reverse"])
	throttle = move_toward(throttle, tgt, dt / float(def["spool"]))
	steer = move_toward(steer, in_steer, dt * 2.6)
	var ang := steer * float(def["steer_max"]) / (1.0 + maxf(0.0, speed_fwd - 6.0) * 0.05)
	var dir := fwd.rotated(up, ang)
	var pp := xf * (def["prop"] as Vector3)
	var depth := water.height_q(pp.x, pp.z) - pp.y
	var eff := clampf(0.3 + depth / 0.1, 0.1, 1.0)
	var vr := maxf(0.0, speed_fwd) / float(def.get("prop_v", 20.0))
	var falloff := clampf(1.0 - 0.6 * vr * vr, 0.25, 1.0) if throttle > 0.0 else 1.0
	_add(dir * float(def["thrust"]) * throttle * eff * falloff, pp, com)
	prop_spin = wrapf(prop_spin + throttle * 60.0 * dt, 0.0, TAU)
	if kind == "jet":
		# ohne Gas lenkt der Jetski kaum: nur eine kleine Hilfe beim Ausrollen
		if absf(throttle) < 0.15:
			_add_torque(up * (-steer) * 260.0 * clampf(speed / 4.0, 0.0, 1.0))
		lean = lerpf(lean, -steer * clampf(speed / 8.0, 0.0, 1.0), 1.0 - exp(-dt * 4.0))
		_add_torque(fwd * (-lean) * 40.0)


func _hover(dt: float, xf: Transform3D, com: Vector3, v: Vector3, w: Vector3, st: PhysicsDirectBodyState3D,
		force: Vector3, torque: Vector3) -> void:
	_force_acc = force
	_torque_acc = torque
	var fwd := -xf.basis.z
	var up := xf.basis.y
	var right := xf.basis.x
	var space := st.get_space_state()
	var gap0 := float(def["hover_gap"])
	var k := float(def["cushion_k"])
	var dmp := float(def["cushion_d"])
	var contact := 0
	on_ground = false
	if up.y > 0.4:
		for cp: Vector3 in def["cushion"]:
			var p := xf * cp
			var surf := water.height_q(p.x, p.z)
			_ray.from = p + up * 0.8
			_ray.to = p - up * 1.2
			var hit := space.intersect_ray(_ray)
			var ground := false
			if not hit.is_empty() and (hit["position"] as Vector3).y > surf:
				surf = (hit["position"] as Vector3).y
				ground = true
			var gap := p.y - surf
			if gap < gap0 * 2.5:
				contact += 1
				on_ground = on_ground or ground
				var vp := v + w.cross(p - com)
				var fc := maxf(0.0, k * minf(gap0 + 0.03 - gap, 0.5)) - dmp * vp.dot(up)
				_add(up * maxf(fc, 0.0), p, com)
	# kaum Reibung: Schürze auf dem Wasser bzw. auf den Fliesen, dazu Luftwiderstand
	var vh := Vector3(v.x, 0.0, v.z)
	var cf_h := (110.0 if on_ground else 55.0) * float(contact) / 6.0
	_add(-vh * cf_h, com, com)
	_add(-v * v.length() * 0.5 * 1.2 * 5.5, com + up * 0.4, com)
	var wind := water.wind_at(com.x, com.z)
	var rel_w := Vector3(wind.x, 0.0, wind.y) - vh
	_add(rel_w * rel_w.length() * 0.5 * 1.2 * 1.6, com + up * 0.5, com)
	_add_torque(Vector3.UP * (-w.y) * 1100.0)
	# Propeller mit Ruderklappen im Luftstrom
	var tgt := clampf(in_right, 0.0, 1.0) - clampf(in_left, 0.0, 1.0) * float(def["reverse"])
	throttle = move_toward(throttle, tgt, dt / float(def["spool"]))
	steer = move_toward(steer, in_steer, dt * 2.4)
	var pp := xf * (def["prop"] as Vector3)
	var vr := maxf(0.0, speed_fwd) / float(def.get("prop_v", 22.0))
	var th := float(def["thrust"]) * throttle * clampf(1.0 - 0.6 * vr * vr, 0.3, 1.0)
	_add(fwd * th, pp, com)
	var yaw_k := absf(th) * 0.55 + 90.0 * clampf(speed, 0.0, 6.0)
	_add_torque(Vector3.UP * (-steer) * yaw_k * float(def["steer_max"]))
	prop_spin = wrapf(prop_spin + (0.35 + absf(throttle)) * 40.0 * dt, 0.0, TAU)
	wet = maxf(wet, float(contact) / 6.0 * 0.5)


func _sail(dt: float, xf: Transform3D, com: Vector3, v: Vector3, w: Vector3, force: Vector3, torque: Vector3) -> void:
	_force_acc = force
	_torque_acc = torque
	var fwd := -xf.basis.z
	var right := xf.basis.x
	var up := xf.basis.y
	var back := xf.basis.z
	sheet = clampf(sheet + (in_left - in_right) * dt * 0.55, 0.0, 1.0)
	if anchored:
		sheet = 1.0
	var wind := water.wind_at(com.x, com.z)
	var va := Vector3(wind.x, 0.0, wind.y) - Vector3(v.x, 0.0, v.z)
	var vl := Vector2(va.dot(right), va.dot(back))
	wind_local = vl
	var spd := vl.length()
	var max_boom := lerpf(0.08, 1.45, sheet)
	var free := atan2(vl.x, vl.y)       # 0: Strömung nach achtern (Wind von vorn)
	var target := clampf(free, -max_boom, max_boom)
	var old := boom
	boom = lerp_angle(boom, target, 1.0 - exp(-dt * 3.5))
	if signf(old) != signf(boom) and absf(old) > 0.3:
		events.append("tack")
	var alpha := wrapf(free - boom, -PI, PI)
	var a := absf(alpha)
	luff = clampf(1.0 - a / 0.12, 0.0, 1.0) if spd > 0.5 else 1.0
	var cn := 3.2 * sin(a) if a < 0.36 else 1.12 + 0.28 * sin(a)
	var q := 0.5 * 1.2 * float(def["sail_area"]) * spd * spd
	var chord := Vector2(sin(boom), cos(boom))
	var nrm := Vector2(chord.y, -chord.x)
	if nrm.dot(vl) < 0.0:
		nrm = -nrm
	var f2 := nrm * q * cn + chord * q * 0.05 * signf(chord.dot(vl))
	var fs := right * f2.x + back * f2.y
	sail_load = clampf(q * cn / 260.0, 0.0, 1.0)
	var mast := xf * (def["mast"] as Vector3)
	var ce := mast + up * float(def["ce_h"]) + (right * chord.x + back * chord.y) * float(def["boom_len"]) * 0.25
	_add(fs, ce, com)
	# Schwert: großer Querwiderstand
	var bp := xf * (def["board"] as Vector3)
	var vb := v + w.cross(bp - com)
	var lat := vb.dot(right)
	var fb := -right * float(def["board_k"]) * lat * absf(lat) - right * 90.0 * lat
	if water.height_q(bp.x, bp.z) > bp.y:
		_add(fb, bp, com)
	steer = move_toward(steer, in_steer, dt * 2.2)
	_rudder(xf, com, float(def["rudder_k"]))
	# Ausreiten: die Fahrerin lehnt sich gegen die Krängung (bis 0,7 m) – verschiebt ihr Gewicht
	var h := asin(clampf(right.y, -1.0, 1.0))
	hike = lerpf(hike, clampf(h * 3.0, -1.0, 1.0), 1.0 - exp(-dt * 2.5))
	_add_torque(fwd * hike * 60.0 * G * 0.7)
	throttle = sail_load


func _emit_wake(dt: float, xf: Transform3D) -> void:
	_wake_t -= dt
	if _wake_t > 0.0 or speed < 0.5 or wet < 0.15:
		return
	_wake_t = 0.12
	_wake_alt = not _wake_alt
	var p := xf * (def["bow"] as Vector3) if not _wake_alt else xf * (def["stern"] as Vector3)
	var amp := float(def["wake_size"]) * clampf(speed / 6.0, 0.0, 1.0) * 0.1 * (1.0 if not _wake_alt else 0.6)
	water.emit_ring(p.x, p.z, amp)


## Tiefgang an der Mitte (für Tests): Abstand Wasserlinie – tiefster Punkt.
func draft() -> float:
	var lowest := INF
	for s: Array in samples:
		var p: Vector3 = global_transform * (s[0] as Vector3)
		lowest = minf(lowest, p.y)
	return -lowest
