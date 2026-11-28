class_name TRVehicle
extends RigidBody3D
## Ein LKW in Tractioneer.
##
## Aufbau: Fahrgestell als Starrkörper (Jolt), Räder ohne eigenen Körper. Jedes Rad hat eine eigene
## Aufhängung (Einzelradaufhängung): drei Strahlen entlang der Federachse (Mitte, vorne, hinten auf
## dem Reifenumfang) finden den Boden; Feder, Dämpfer, Anschlag und Stabilisator ergeben die
## Radlast. Im Schlamm stützt sich das Rad auf die verformbare Schlammoberfläche.
##
## Reifenkräfte, Bremsen und Antriebsstrang werden gemeinsam gelöst (projiziertes Gauß-Seidel, wie
## bei Reibung in Physik-Engines): je Rad eine Längs- und eine Querbedingung mit Reibungsellipse
## μ·N, weich bei Fahrt (Schräglauf/Schlupf wie ein Reifen), starr im Stand (kein Wegrutschen am
## Hang). Die Raddrehungen hängen über TRDrivetrain.W zusammen – so entstehen durchdrehende Räder
## beim offenen Differential, die Wirkung der Sperre und das Durchziehen im kleinen Gang.

const GRAVITY := 9.81
const ITERATIONS := 8
const RAY_OFFSETS := [-0.65, 0.0, 0.65]   ## Strahlen entlang der Rollrichtung, × Radius
const C_LONG := 9.0         ## Längssteifigkeit (Kraft je Schlupf, × Radlast)
const C_LAT := 7.0          ## Seitensteifigkeit (Kraft je rad Schräglauf, × Radlast)
const K_BELLY := 360000.0   ## Unterboden im Schlamm: Federsteifigkeit je Punkt
const MU_BELLY := 0.45

var def: Dictionary
var ground: TRGround
var drive: TRDrivetrain
var wheels: Array[Wheel] = []

# Eingaben (vom Spiel gesetzt)
var input_steer := 0.0      ## −1 links … +1 rechts
var input_gas := 0.0        ## 0 … 1 (RT)
var input_brake := 0.0      ## 0 … 1 (LT): Bremse, im Stand rückwärts
var handbrake := false

# Zustand für Anzeige und Ton
var direction := 1          ## +1 vorwärts, −1 rückwärts
var throttle_eff := 0.0
var brake_eff := 0.0
var holding := false
var speed := 0.0            ## m/s (Betrag)
var speed_long := 0.0       ## m/s in Fahrzeugrichtung
var mud_slip := 0.0         ## für Spritzer und Ton: wie stark Räder im Schlamm durchdrehen
var water_splash := 0.0     ## Tempo im Wasser
var max_bump := 0.0         ## stärkster Anschlag in diesem Schritt (Ton)
var last_step_usec := 0
var belly_load := 0.0       ## Kraft, mit der der Unterboden im Schlamm aufsitzt

var art: TRArt.Parts
var _ray := PhysicsRayQueryParameters3D.new()
var _rev_hold := 0.0
var _steer := 0.0
var _rear_ref := 0.0
var _belly: Array[Belly] = []


class Wheel extends RefCounted:
	var idx := 0
	var axle := 0
	var side := 1.0
	var steers := false
	var pos := Vector3.ZERO
	var radius := 0.6
	var width := 0.4
	var up := 0.24
	var down := 0.22
	var k := 1.0e5
	var c_bump := 1.0e4
	var c_reb := 1.0e4
	var k_arb := 0.0
	# Zustand
	var contact := false
	var had_contact := false
	var x := 0.0
	var x_prev := 0.0
	var force := 0.0
	var point := Vector3.ZERO
	var normal := Vector3.UP
	var surface := 0
	var mu_scale := 1.0
	var mud: TRMudField = null
	var sink := 0.0
	var water := 0.0
	var steer := 0.0
	var spin := 0.0
	var slip_long := 0.0
	var slip_lat := 0.0
	var lam_f := 0.0
	var lam_l := 0.0
	var lam_b := 0.0
	var lam_d := 0.0
	# Löser (je Schritt)
	var r := Vector3.ZERO
	var f := Vector3.FORWARD
	var l := Vector3.RIGHT
	var iaf := Vector3.ZERO
	var ial := Vector3.ZERO
	var kf := 1.0
	var kl := 1.0
	var weff := 1.0
	var gam_f := 0.0
	var gam_l := 0.0
	var mf := 0.0
	var ml := 0.0
	var tb := 0.0
	var bull := 0.0


class Belly extends RefCounted:
	var local := Vector3.ZERO
	var active := false
	var r := Vector3.ZERO
	var t1 := Vector3.RIGHT
	var t2 := Vector3.FORWARD
	var i1 := Vector3.ZERO
	var i2 := Vector3.ZERO
	var k1 := 1.0
	var k2 := 1.0
	var bound := 0.0
	var lam1 := 0.0
	var lam2 := 0.0


func setup(truck: Dictionary, ground_ref: TRGround, with_art := true) -> void:
	def = truck
	ground = ground_ref
	name = "LKW_" + str(def["id"])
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
	collision_layer = TRGround.LAYER_VEHICLE
	collision_mask = TRGround.LAYER_GROUND | TRGround.LAYER_SOLID
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.0
	physics_material_override = pm
	for bx: Array in def["boxes"]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bx[1]
		cs.shape = sh
		cs.position = bx[0]
		add_child(cs)
	_setup_wheels()
	for p: Vector3 in def["belly"]:
		var bl := Belly.new()
		bl.local = p
		_belly.append(bl)
	drive = TRDrivetrain.new()
	drive.setup(def)
	_ray.collision_mask = TRGround.LAYER_GROUND
	_ray.hit_back_faces = false
	if with_art:
		art = TRArt.build_vehicle(self, def)


func _ready() -> void:
	_ray.exclude = [get_rid()]


func _setup_wheels() -> void:
	wheels.clear()
	var axles: Array = def["axles"]
	var radius := float(def["wheel_radius"])
	var track := float(def["track"])
	var m := float(def["mass"])
	var com: Vector3 = def["com"]
	# Statische Lastverteilung: Vorderachse gegen Mitte der übrigen Achsen (Hebelgesetz)
	var zf := 0.0
	var zr := 0.0
	var n_rear := 0
	for a in axles.size():
		var ax: Dictionary = axles[a]
		if a == 0:
			zf = float(ax["z"])
		else:
			zr += float(ax["z"])
			n_rear += 1
	zr /= maxf(n_rear, 1)
	_rear_ref = zr
	var front_share := clampf((zr - com.z) / (zr - zf), 0.2, 0.8)
	for a in axles.size():
		var ax: Dictionary = axles[a]
		var load := m * GRAVITY * (front_share / 2.0 if a == 0 else (1.0 - front_share) / (2.0 * n_rear))
		for s in [-1.0, 1.0]:
			var w := Wheel.new()
			w.idx = wheels.size()
			w.axle = a
			w.side = s
			w.steers = bool(ax["steer"])
			w.radius = radius
			w.width = float(def["wheel_width"])
			w.pos = Vector3(s * track / 2.0, 0.0, float(ax["z"]))
			w.up = float(def["travel_up"])
			w.down = float(def["travel_down"])
			# Feder so, dass das Rad in Ruhe genau um travel_down eingefedert ist
			w.k = load / w.down
			var m_corner := load / GRAVITY
			var c_crit := 2.0 * sqrt(w.k * m_corner)
			w.c_bump = c_crit * float(def["zeta_bump"])
			w.c_reb = c_crit * float(def["zeta_rebound"])
			w.k_arb = w.k * float(def["anti_roll"])
			w.x = w.down
			w.x_prev = w.down
			wheels.append(w)


# --- Steuerung von außen ---------------------------------------------------------------

func set_awd(on: bool) -> void:
	drive.awd = on


func set_diff_lock(on: bool) -> void:
	drive.diff_lock = on


func set_low(on: bool) -> void:
	drive.mode = TRDrivetrain.Mode.LOW if on else TRDrivetrain.Mode.AUTO


func is_low() -> bool:
	return drive.mode == TRDrivetrain.Mode.LOW


## Setzt den LKW an eine Stelle (Blickrichtung yaw, 0 = nach −z). Räder hängen frei, Antrieb ruht.
func place(pos: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	for i in drive.n + 1:
		drive.q[i] = 0.0
	drive.q[drive.n] = TRDrivetrain.rpm_to_w(drive.idle_rpm)
	drive.clutch = 0.0
	drive.clutch_locked = false
	drive.shift_to(1)
	drive.shift_timer = 0.0
	direction = 1
	for w in wheels:
		w.contact = false
		w.had_contact = false
		w.lam_f = 0.0
		w.lam_l = 0.0
		w.lam_b = 0.0
		w.lam_d = 0.0
		w.x = w.down
		w.x_prev = w.down
	reset_physics_interpolation()


# --- Physikschritt -----------------------------------------------------------------------

func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	var t0 := Time.get_ticks_usec()
	var dt := st.step
	var xf := st.transform
	var bs := xf.basis.orthonormalized()
	var v := st.linear_velocity
	var w := st.angular_velocity
	var v_prev := v
	var w_prev := w
	var inv_m := st.inverse_mass
	var inv_i: Basis = st.inverse_inertia_tensor
	var com := xf.origin + st.center_of_mass
	var space := st.get_space_state()

	v.y -= GRAVITY * dt
	var fwd := -bs.z
	speed_long = v.dot(fwd)
	speed = v.length()

	_driver(dt)
	_steering(dt)

	# --- Radaufhängung
	max_bump = 0.0
	for wh in wheels:
		_contact(wh, xf, bs, space, dt)
	_anti_roll()
	for wh in wheels:
		if wh.contact and wh.force > 0.0:
			var j := wh.normal * (wh.force * dt)
			v += j * inv_m
			w += inv_i * (wh.point - com).cross(j)

	# --- Unterboden im Schlamm, Wasser, Luft
	belly_load = 0.0
	for bl in _belly:
		bl.active = false
		var p := xf * bl.local
		var r := p - com
		var vp := v + w.cross(r)
		var mud := ground.mud_at(p.x, p.z)
		if mud != null and mud.thickness(p.x, p.z) > 0.03:
			var depth := mud.surface(p.x, p.z) - p.y
			if depth > 0.0:
				var fz := maxf(0.0, K_BELLY * depth - 0.5 * 2.0 * sqrt(K_BELLY * mass / _belly.size()) * vp.y)
				var j := Vector3.UP * (fz * dt)
				v += j * inv_m
				w += inv_i * r.cross(j)
				belly_load += fz
				bl.active = true
				bl.r = r
				bl.t1 = bs.x
				bl.t2 = fwd
				bl.i1 = inv_i * r.cross(bl.t1)
				bl.i2 = inv_i * r.cross(bl.t2)
				bl.k1 = inv_m + r.cross(bl.t1).dot(bl.i1)
				bl.k2 = inv_m + r.cross(bl.t2).dot(bl.i2)
				bl.bound = MU_BELLY * fz * dt
		var wd := ground.water_depth(p)
		if wd > 0.0:
			var vh := Vector3(vp.x, 0.0, vp.z)
			var dv := vh * minf(1.0, 650.0 * wd * vh.length() * dt * inv_m * _belly.size())
			v -= dv / _belly.size()
		if not bl.active:
			bl.lam1 = 0.0
			bl.lam2 = 0.0
	var drag := 0.6 * float(def["cd_a"]) * speed * dt * inv_m
	v -= v * minf(drag, 0.5)

	# --- Antrieb, Bremsen, Reifen
	drive.begin_step(dt, throttle_eff)
	_prepare_contacts(v_prev, w_prev, inv_m, inv_i, com, bs, dt)
	_warm_start(v, w, inv_m)
	for it in ITERATIONS:
		var res := _iterate(v, w, inv_m)
		v = res[0]
		w = res[1]
	drive.end_step(dt)

	# --- Ergebnis, Schlupf, Schlamm verformen
	mud_slip = 0.0
	water_splash = 0.0
	var slipping := false
	for wh in wheels:
		if wh.contact:
			var vr := v + w.cross(wh.r)
			wh.slip_long = vr.dot(wh.f) - wh.radius * drive.q[wh.idx]
			wh.slip_lat = vr.dot(wh.l)
			if absf(wh.slip_long) > 2.0:
				slipping = true
			if wh.mud != null:
				var half_l := wh.radius * 0.7
				var area := wh.width * 2.0 * half_l
				var fh := Vector2(wh.f.x, wh.f.z)
				if fh.length_squared() > 1e-6:
					fh = fh.normalized()
					# Unterkante des Reifens = Aufstandspunkt (auf dem Schlamm oder dem festen Grund darunter)
					wh.mud.press(wh.point.x, wh.point.z, fh.x, fh.y, wh.width * 0.5, half_l,
						wh.force / area, absf(wh.slip_long), dt, wh.point.y)
				mud_slip = maxf(mud_slip, absf(wh.slip_long))
			if wh.water > 0.05:
				water_splash = maxf(water_splash, absf(vr.dot(wh.f)))
		else:
			wh.slip_long = 0.0
			wh.slip_lat = 0.0
		wh.spin = fmod(wh.spin + drive.q[wh.idx] * dt, TAU)
	_slipping = slipping

	st.linear_velocity = v
	st.angular_velocity = w
	if art != null:
		art.update(self, dt)
	last_step_usec = Time.get_ticks_usec() - t0


var _slipping := false


## Fahrerlogik wie in gängigen Offroad-Simulationen (Automatik): RT = Gas, LT = Bremse; im Stand schaltet LT nach kurzem
## Halten in den Rückwärtsgang und wird zum Gaspedal (umgekehrt genauso). Ohne Gas hält der LKW im
## Stand mit der Bremse (sonst rollt er am Hang weg).
func _driver(dt: float) -> void:
	var gas := clampf(input_gas, 0.0, 1.0)
	var brk := clampf(input_brake, 0.0, 1.0)
	if direction > 0:
		_rev_hold = _rev_hold + dt if brk > 0.15 and gas < 0.05 and speed_long < 0.4 else 0.0
		if _rev_hold > 0.25:
			direction = -1
			_rev_hold = 0.0
	else:
		_rev_hold = _rev_hold + dt if gas > 0.15 and brk < 0.05 and speed_long > -0.4 else 0.0
		if _rev_hold > 0.25:
			direction = 1
			_rev_hold = 0.0
	throttle_eff = gas if direction > 0 else brk
	brake_eff = brk if direction > 0 else gas
	drive.update_gearbox(dt, direction, throttle_eff, speed_long, _slipping)
	if drive.shift_timer > 0.0:
		throttle_eff = 0.0
	# Haltebremse: greift im Stand ohne Gas und bleibt, bis wieder Gas kommt
	if throttle_eff > 0.03:
		holding = false
	elif absf(speed_long) < 0.3:
		holding = true
	drive.update_clutch(dt, throttle_eff)


func _steering(dt: float) -> void:
	var speed_factor := lerpf(1.0, 0.4, clampf((absf(speed_long) - 4.0) / 16.0, 0.0, 1.0))
	var target := -clampf(input_steer, -1.0, 1.0) * float(def["max_steer"]) * speed_factor
	_steer = move_toward(_steer, target, float(def["steer_rate"]) * dt)
	# Ackermann: das kurveninnere Rad lenkt stärker ein
	var track := float(def["track"])
	for wh in wheels:
		if not wh.steers:
			wh.steer = 0.0
			continue
		if absf(_steer) < 1e-4:
			wh.steer = 0.0
			continue
		var length := _rear_ref - wh.pos.z
		var turn_r := length / tan(absf(_steer))
		var inner := (wh.side < 0.0) == (_steer > 0.0)
		var a := atan(length / maxf(turn_r + (-1.0 if inner else 1.0) * track / 2.0, 0.5))
		wh.steer = a * signf(_steer)


func _contact(wh: Wheel, xf: Transform3D, bs: Basis, space: PhysicsDirectSpaceState3D, dt: float) -> void:
	wh.had_contact = wh.contact
	wh.x_prev = wh.x
	var travel := wh.up + wh.down
	var axis := -bs.y
	var top := xf * (wh.pos + Vector3(0.0, wh.up, 0.0))
	var sb := bs * Basis(Vector3.UP, wh.steer)
	var roll := -sb.z
	roll = (roll - axis * roll.dot(axis)).normalized()
	var radius := wh.radius
	var best_c := INF
	var best_pt := Vector3.ZERO
	var best_n := Vector3.UP
	var best_off := 0.0
	var best_col: Object = null
	var reach := travel + radius
	for o: float in RAY_OFFSETS:
		var off := o * radius
		var start := top + roll * off
		_ray.from = start
		_ray.to = start + axis * reach
		var hit := space.intersect_ray(_ray)
		if hit.is_empty():
			continue
		var hp: Vector3 = hit["position"]
		var c := start.distance_to(hp) - sqrt(radius * radius - off * off)
		if c < best_c:
			best_c = c
			best_pt = hp
			best_n = hit["normal"]
			best_off = off
			best_col = hit["collider"]
	wh.mud = null
	wh.sink = 0.0
	var mud := ground.mud_at(top.x, top.z)
	var on_mud := false
	var mud_thick := 0.0
	if mud != null:
		# Schlamm trägt nur unter der Radmitte: weicher Schlamm wird vor dem Rad weggeschoben
		# (Widerstand über die Bugwelle), statt eine Stufe zu bilden.
		mud_thick = mud.thickness(top.x, top.z)
		var sh := mud.surface(top.x, top.z)
		if mud_thick > 0.02 and not is_nan(sh):
			var c := (top.y - sh) / maxf(-axis.y, 0.3) - radius
			if c < best_c - 0.003:
				best_c = c
				best_pt = Vector3(top.x, sh, top.z)
				best_n = mud.normal(top.x, top.z)
				best_off = 0.0
				on_mud = true
	wh.water = ground.water_depth(top + axis * (minf(best_c, travel) + radius))
	if best_c > travel:
		wh.contact = false
		wh.x = 0.0
		wh.force = 0.0
		wh.surface = TRGround.Surf.GRASS
		return
	wh.contact = true
	wh.x = travel - best_c
	var center := top + axis * best_c
	if best_off != 0.0 or best_n == Vector3.ZERO:
		best_n = (center - best_pt).normalized()
	wh.point = best_pt
	wh.normal = best_n
	if mud != null and mud_thick > 0.02:
		var fresh := mud.fresh(center.x, center.z)
		if not is_nan(fresh):
			wh.sink = maxf(0.0, fresh - (center.y - radius))
		if wh.sink > 0.01:
			wh.mud = mud
	if on_mud:
		wh.surface = TRGround.Surf.MUD
	else:
		wh.surface = ground.surface_at(best_pt, best_col)
	wh.mu_scale = ground.mu_scale_at(best_pt)
	var xd := (wh.x - wh.x_prev) / dt if wh.had_contact else 0.0
	var force := wh.k * wh.x + (wh.c_bump if xd > 0.0 else wh.c_reb) * xd
	var stop := travel - 0.05
	if wh.x > stop:
		force += wh.k * 8.0 * (wh.x - stop) + wh.c_bump * 1.5 * maxf(xd, 0.0)
		max_bump = maxf(max_bump, xd)
	if wh.x > travel:
		force += wh.k * 30.0 * (wh.x - travel)
	wh.force = maxf(force, 0.0)


func _anti_roll() -> void:
	for a in wheels.size() / 2:
		var wl := wheels[a * 2]
		var wr := wheels[a * 2 + 1]
		if not (wl.contact and wr.contact):
			continue
		var d := (wl.x - wr.x) * wl.k_arb
		wl.force = maxf(0.0, wl.force + d)
		wr.force = maxf(0.0, wr.force - d)


func _prepare_contacts(v: Vector3, w: Vector3, inv_m: float, inv_i: Basis, com: Vector3, bs: Basis, dt: float) -> void:
	var brake_t := brake_eff * float(def["brake"])
	if handbrake:
		brake_t = maxf(brake_t, float(def["handbrake"]))
	if holding:
		brake_t = maxf(brake_t, float(def["hold"]))
	for wh in wheels:
		var i := wh.idx
		wh.weff = drive.w_eff(i)
		var n := wh.normal
		var rr := float(TRGround.ROLL[wh.surface])
		if not wh.contact:
			wh.tb = brake_t * dt
			wh.mf = 0.0
			continue
		wh.r = wh.point - com
		var fw := -(bs * Basis(Vector3.UP, wh.steer)).z
		var f := fw - n * fw.dot(n)
		if f.length_squared() < 1e-6:
			f = fw
		f = f.normalized()
		wh.f = f
		wh.l = f.cross(n).normalized()
		var af := wh.r.cross(f)
		var al := wh.r.cross(wh.l)
		wh.iaf = inv_i * af
		wh.ial = inv_i * al
		wh.kf = inv_m + af.dot(wh.iaf)
		wh.kl = inv_m + al.dot(wh.ial)
		var load := maxf(wh.force, 0.0)
		var vr := v + w.cross(wh.r)
		var vlong := vr.dot(f)
		var vref := maxf(maxf(absf(vlong), absf(drive.q[i] * wh.radius)), 0.002)
		if load > 1.0:
			wh.gam_f = vref / (C_LONG * load * dt)
			wh.gam_l = maxf(absf(vlong), 0.002) / (C_LAT * load * dt)
		var slip := sqrt(wh.slip_long * wh.slip_long + wh.slip_lat * wh.slip_lat)
		var mu := lerpf(float(TRGround.MU_PEAK[wh.surface]), float(TRGround.MU_SLIDE[wh.surface]),
			smoothstep(0.5, 3.0, slip))
		mu *= wh.mu_scale
		if wh.water > 0.1:
			mu *= 0.9
		wh.mf = mu * load * dt
		wh.ml = mu * load * dt
		wh.tb = (brake_t + rr * load * wh.radius) * dt
		# Widerstand durch Schlamm vor dem Rad (Bugwelle) und Wasser – wirkt auf das Fahrzeug
		var bull := 0.0
		if wh.mud != null:
			bull = (0.03 + 0.3 * clampf(wh.sink / wh.radius, 0.0, 1.0)) * load
		if wh.water > 0.05:
			bull += 400.0 * wh.width * minf(wh.water, 2.0 * wh.radius) * vlong * vlong
		wh.bull = bull * dt


func _warm_start(v: Vector3, w: Vector3, inv_m: float) -> void:
	for wh in wheels:
		if not (wh.contact and wh.had_contact) or wh.mf <= 0.0:
			wh.lam_f = 0.0
			wh.lam_l = 0.0
			wh.lam_d = 0.0
		else:
			wh.lam_d = 0.0
	# Die Startwerte werden im ersten Durchlauf mit aufgebracht (siehe _iterate)
	_warm_pending = true


var _warm_pending := false


## Ein Durchlauf über alle Bedingungen. Gibt [v, w] zurück.
func _iterate(v: Vector3, w: Vector3, inv_m: float) -> Array:
	if _warm_pending:
		_warm_pending = false
		for wh in wheels:
			if wh.lam_f != 0.0 or wh.lam_l != 0.0:
				v += (wh.f * wh.lam_f + wh.l * wh.lam_l) * inv_m
				w += wh.iaf * wh.lam_f + wh.ial * wh.lam_l
				drive.apply(wh.idx, -wh.radius * wh.lam_f)
			if wh.lam_b != 0.0:
				drive.apply(wh.idx, wh.lam_b)
	for wh in wheels:
		var i := wh.idx
		# Bremse und Rollwiderstand: Raddrehung gegen 0, begrenzt
		if wh.tb > 0.0:
			var nb := clampf(wh.lam_b - drive.q[i] / wh.weff, -wh.tb, wh.tb)
			var db := nb - wh.lam_b
			if db != 0.0:
				drive.apply(i, db)
				wh.lam_b = nb
		if not wh.contact or wh.mf <= 0.0:
			continue
		var vr := v + w.cross(wh.r)
		var rad := wh.radius
		var vrel := vr.dot(wh.f) - rad * drive.q[i]
		var lf := wh.lam_f - (vrel + wh.gam_f * wh.lam_f) / (wh.kf + rad * rad * wh.weff + wh.gam_f)
		var vl := vr.dot(wh.l)
		var ll := wh.lam_l - (vl + wh.gam_l * wh.lam_l) / (wh.kl + wh.gam_l)
		var e := (lf / wh.mf) * (lf / wh.mf) + (ll / wh.ml) * (ll / wh.ml)
		if e > 1.0:
			var sc := 1.0 / sqrt(e)
			lf *= sc
			ll *= sc
		var dlf := lf - wh.lam_f
		var dll := ll - wh.lam_l
		v += (wh.f * dlf + wh.l * dll) * inv_m
		w += wh.iaf * dlf + wh.ial * dll
		drive.apply(i, -rad * dlf)
		wh.lam_f = lf
		wh.lam_l = ll
		# Bugwelle im Schlamm / Wasser: bremst das Fahrzeug in Rollrichtung (nicht das Rad)
		if wh.bull > 0.0:
			var vd := (v + w.cross(wh.r)).dot(wh.f)
			var nd := clampf(wh.lam_d - vd / wh.kf, -wh.bull, wh.bull)
			var dd := nd - wh.lam_d
			if dd != 0.0:
				v += wh.f * (dd * inv_m)
				w += wh.iaf * dd
				wh.lam_d = nd
	for bl in _belly:
		if not bl.active:
			continue
		var vp := v + w.cross(bl.r)
		var n1 := clampf(bl.lam1 - vp.dot(bl.t1) / bl.k1, -bl.bound, bl.bound)
		var n2 := clampf(bl.lam2 - vp.dot(bl.t2) / bl.k2, -bl.bound, bl.bound)
		var d1 := n1 - bl.lam1
		var d2 := n2 - bl.lam2
		v += (bl.t1 * d1 + bl.t2 * d2) * inv_m
		w += bl.i1 * d1 + bl.i2 * d2
		bl.lam1 = n1
		bl.lam2 = n2
	return [v, w]


# --- Hilfen für Spiel und Tests -----------------------------------------------------------

func wheels_in_contact() -> int:
	var c := 0
	for wh in wheels:
		if wh.contact:
			c += 1
	return c


## LKW aufrecht hinstellen (nach Umkippen): gleiche Stelle, etwas höher, Blickrichtung bleibt.
func upright(lift := 1.5) -> void:
	var fwd := -global_transform.basis.z
	var yaw := atan2(-fwd.x, -fwd.z)
	place(global_position + Vector3.UP * lift, yaw)
