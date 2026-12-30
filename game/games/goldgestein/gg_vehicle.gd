class_name GGVehicle
extends RigidBody3D
## Fahrzeug von Goldgestein: Fahrgestell als Starrkörper (Jolt), der Bodenkontakt wird selbst gegen das
## verformbare Gelände gerechnet (es ist kein Jolt-Körper – Graben ändert es ständig). Jolt übernimmt
## nur Stöße zwischen Fahrzeugen und mit Bauwerken.
##
## Bodenkontakt:
##   Räder   Einzelaufhängung mit Feder, Dämpfer (Druck/Zug), Anschlag und Stabilisator; drei Proben je Rad auf
##           dem Reifenumfang. Reifen: Längs- und Querbedingung mit Reibungsellipse μ·N (weich bei Fahrt wie ein
##           Reifen, starr im Stand), Raddrehung als eigener Freiheitsgrad, Bremse, Sperre je Achse (begrenzt).
##   Ketten  Laufrollen als steife Federn; die Kette je Seite ist ein Freiheitsgrad, den ein Hydromotor mit
##           begrenzter Kraft auf die Sollgeschwindigkeit zieht. Lenken über unterschiedliche Kettengeschwindigkeit.
##   Rumpf   Punkte an den Ecken des Aufbaus: Aufsetzen, Umkippen, Liegen (Normal- und Reibungsbedingung).
##   Anschlag  Räder und Ketten an der Anschlagkante der Kipp-Bühne (Stop): senkrechte Wand, kein Überklettern.
##   Werkzeug  Löffel, Schaufel, Schild im Boden (ToolPt): starr-plastisch – bis zur Grenze hält der Boden das
##           Werkzeug fest (das Fahrzeug stützt sich ab oder wird geschoben), darüber gibt er nach (Schneiden).
##           Die Grenzen setzt das Werkzeug je Takt aus Eindringtiefe, Härte und der Kraft seiner Hydraulik.
## Alle Bedingungen werden gemeinsam gelöst (projiziertes Gauß-Seidel, 8 Durchläufe, Warmstart).
##
## Antrieb (Räder): Diesel mit Drehmomentkurve, hydrodynamischer Wandler (Momentüberhöhung beim Anfahren),
## Automatik, Rückwärts durch Halten der Bremse im Stand. Ladung ändert Masse, Schwerpunkt und Trägheit.
## Externe Kräfte (Gewicht von Ausleger und Löffel) setzen die Werkzeuge mit add_ext().

const G := 9.81
const ITER := 8
const C_LONG := 9.0
const C_LAT := 7.0
const MU_HULL := 0.55

signal impact(strength: float)

var id := ""
var uid := 0
var def: Dictionary = {}
var vtype := ""
var terrain: GGTerrain
var world: Node
var controlled := false

# Eingaben −1 … 1 bzw. 0 … 1 (Spiel oder Bot)
var in_lx := 0.0
var in_ly := 0.0
var in_rx := 0.0
var in_ry := 0.0
var in_gas := 0.0
var in_brake := 0.0
var in_turn := 0.0
var in_rev_l := false
var in_rev_r := false
var in_fine := false
var in_horn := false
var light_on := false               ## Arbeitslicht
var in_track_l := 0.0                ## Bagger: Kettenhebel einzeln
var in_track_r := 0.0
var in_fast := true                  ## Bagger: Fahrstufe Hase / Schildkröte

# Zustand (Anzeige, Ton)
var speed := 0.0
var speed_long := 0.0
var engine_rpm := 800.0
var engine_load := 0.0
var gear := 1
var direction := 1
var pressure := 0.0
var payload_kg := 0.0
var last_step_us := 0
var tool_us := 0                    ## Rechenzeit von vehicle_step (Werkzeug, Antrieb) im letzten Takt
var slip := 0.0
var water := 0.0
var contacts := 0

# Kontakte
var wheels: Array[Wheel] = []
var pads: Array[Pad] = []
var hulls: Array[Hull] = []
var tools: Array[ToolPt] = []
var stops: Array[Stop] = []         ## je Rad bzw. Endrolle der Kette
var _stops_near := false
var belt := PackedFloat64Array([0.0, 0.0])
var belt_cmd := PackedFloat64Array([0.0, 0.0])
var belt_force := 0.0
var belt_inv_m := 0.0
var _lam_motor := PackedFloat64Array([0.0, 0.0])
var track_spin := PackedFloat64Array([0.0, 0.0])   ## Weg der Kette (Darstellung)

# Antrieb (Räder)
var gears := PackedFloat64Array()
var final_ratio := 20.0
var torque_max := 1000.0
var idle_w := 80.0
var max_w := 230.0
var engine_w := 80.0
var _shift_t := 0.0
var _rev_hold := 0.0
var holding := false
var throttle_eff := 0.0
var brake_eff := 0.0
var _conv_c := 0.0
var brake_torque := 0.0             ## Bremsmoment je Rad (Nm), auch Haltebremse

# Masse
var base_mass := 1000.0
var base_com := Vector3.ZERO
var base_inertia := Vector3.ONE
var _pay_mass := 0.0
var _pay_com := Vector3.ZERO
var _mass_dirty_t := 0.0

var _ext_f := PackedVector3Array()
var _ext_p := PackedVector3Array()
var _sleep_t := 0.0
var _hit_prev := Vector3.ZERO
var _boxes: Array = []              ## Quader [Mitte, Größe] für die Erdphysik
var _press_i := 0
var _tread_way := PackedFloat64Array([0.0, 0.0])


class Wheel extends RefCounted:
	var pos := Vector3.ZERO         ## Radmitte in Ruhe (lokal), bei Knicklenkung mitgedreht
	var pos0 := Vector3.ZERO        ## Radmitte bei geradem Knickgelenk
	var axle := 0
	var side := 1.0
	var steer_sign := 0.0           ## +1 lenkt mit, −1 lenkt gegen (Knicklenkung hinten), 0 fest
	var f_max := 1.0e6
	var driven := true
	var radius := 0.5
	var width := 0.4
	var up := 0.15
	var down := 0.12
	var k := 1.0e5
	var c_bump := 1.0e4
	var c_reb := 1.0e4
	var k_arb := 0.0
	var inv_i := 1.0
	var steer := 0.0
	var x := 0.0
	var x_prev := 0.0
	var contact := false
	var had_contact := false
	var force := 0.0
	var point := Vector3.ZERO
	var normal := Vector3.UP
	var mu := 0.7
	var roll := 0.03
	var q := 0.0                    ## Drehzahl (rad/s)
	var angle := 0.0                ## Drehwinkel (Darstellung)
	var drive_t := 0.0              ## Antriebsmoment in diesem Schritt
	var r := Vector3.ZERO
	var f := Vector3.FORWARD
	var l := Vector3.RIGHT
	var iaf := Vector3.ZERO
	var ial := Vector3.ZERO
	var kf := 1.0
	var kl := 1.0
	var gam_f := 0.0
	var gam_l := 0.0
	var mf := 0.0
	var ml := 0.0
	var tb := 0.0
	var lam_f := 0.0
	var lam_l := 0.0
	var lam_b := 0.0
	var slip_long := 0.0
	var slip_lat := 0.0


class Pad extends RefCounted:
	var pos := Vector3.ZERO         ## Unterkante der Kette an der Laufrolle (lokal)
	var track := 0                  ## 0 links, 1 rechts
	var k := 1.0e5
	var c := 1.0e4
	var f_max := 1.0e6               ## Obergrenze der Federkraft (gegen Hochschleudern, wenn Material darunter fällt)
	var contact := false
	var had_contact := false
	var x := 0.0
	var x_prev := 0.0
	var force := 0.0
	var point := Vector3.ZERO
	var normal := Vector3.UP
	var mu := 0.7
	var r := Vector3.ZERO
	var f := Vector3.FORWARD
	var l := Vector3.RIGHT
	var iaf := Vector3.ZERO
	var ial := Vector3.ZERO
	var kf := 1.0
	var kl := 1.0
	var mf := 0.0
	var ml := 0.0
	var lam_f := 0.0
	var lam_l := 0.0


class Hull extends RefCounted:
	var pos := Vector3.ZERO
	var active := false
	var r := Vector3.ZERO
	var n := Vector3.UP
	var t1 := Vector3.RIGHT
	var t2 := Vector3.FORWARD
	var i_n := Vector3.ZERO
	var i_1 := Vector3.ZERO
	var i_2 := Vector3.ZERO
	var k_n := 1.0
	var k_1 := 1.0
	var k_2 := 1.0
	var bias := 0.0
	var lam_n := 0.0
	var lam_1 := 0.0
	var lam_2 := 0.0


## Rad oder Kettenende an der Anschlagkante: Die Vorderkante darf nicht weiter nach Osten als GGMap.STOP_X.
class Stop extends RefCounted:
	var wheel: Wheel = null
	var pad: Pad = null
	var active := false
	var r := Vector3.ZERO
	var i_n := Vector3.ZERO
	var k_n := 1.0
	var v_max := 0.0                ## erlaubte Geschwindigkeit nach Osten (negativ: zurückschieben)
	var lam := 0.0


## Werkzeugpunkt im Boden. Die Kraft des Bodens auf das Werkzeug: nach oben höchstens lim_up (Eindrücken,
## Aufliegen; nach unten zieht der Boden nie), waagerecht höchstens lim_h. Mit push_dir (waagerecht, Einheit) wirkt
## der waagerechte Widerstand nur gegen die Bewegung nach vorne (Schaufel, Schild), quer höchstens lim_lat.
## mu > 0: waagerecht außerdem höchstens mu × Kraft nach oben (Reibung des Rückens).
class ToolPt extends RefCounted:
	var active := false
	var was_active := false
	var point := Vector3.ZERO        ## Welt
	var v_drive := Vector3.ZERO      ## Geschwindigkeit durch Gelenke/Hydraulik (Welt), ohne Fahrzeugbewegung
	var lim_up := 0.0
	var lim_h := 0.0
	var lim_lat := 1.0e12
	var lat := Vector3.ZERO          ## Querrichtung (waagerecht, Einheit) für lim_lat
	var push_dir := Vector3.ZERO
	var mu := 0.0
	var r := Vector3.ZERO
	var ix := Vector3.ZERO
	var iy := Vector3.ZERO
	var iz := Vector3.ZERO
	var k := Vector3.ONE
	var lam := Vector3.ZERO          ## Impuls (Welt) im laufenden Schritt
	var force := Vector3.ZERO        ## Ergebnis: Kraft des Bodens auf das Werkzeug (N)


## Aufbau je Fahrzeugart (überschrieben). uid muss vorher gesetzt sein – die Erdphysik erkennt daran eigene Bleche.
func setup(_vid: String, _t: GGTerrain, _w: Node, _with_art := true) -> void:
	pass


## Bleche, an denen Löffel, Schaufeln und fallende Körner anstoßen (vor jedem Takt der Erdphysik).
func put_boxes(soil: GGSoil) -> void:
	var xf := global_transform
	for b in _boxes:
		soil.add_box(uid, xf * Transform3D(Basis.IDENTITY, b[0]), b[1] * 0.5)


## Platz in der Erdphysik freigeben (Fahrzeug verschwindet).
func release() -> void:
	pass


## Räder und Ketten verdichten die Erde und hinterlassen Spuren – je Takt ein Auflagepunkt, das genügt.
func _press_ground() -> void:
	var n := wheels.size() + pads.size()
	if speed < 0.05 or n == 0:
		return
	_press_i = (_press_i + 1) % n
	var f := -global_transform.basis.z
	if _press_i < wheels.size():
		var wh := wheels[_press_i]
		if wh.contact:
			var side := wh.l * (randf() - 0.5) * wh.width
			terrain.soil.press(wh.point + side, 0.8, minf(speed * 0.02 * n, 0.3))
		return
	var pd := pads[_press_i - wheels.size()]
	var tw := float(def["track_w"])
	if pd.contact:
		terrain.soil.press(pd.point + pd.l * (randf() - 0.5) * tw, 0.8, minf(speed * 0.02 * n, 0.3))
	var half := pads.size() / 2
	for t in 2:
		_tread_way[t] += absf(belt[t]) / 90.0
		var last := pads[t * half + (half - 1 if belt[t] > 0.0 else 0)]
		if _tread_way[t] > 0.19 and last.contact:
			_tread_way[t] = 0.0
			terrain.soil.tread(last.point, f, tw)


func add_tool() -> ToolPt:
	var t := ToolPt.new()
	tools.append(t)
	return t


## Summe der Werkzeugkräfte aus dem letzten Schritt (Welt)
func tool_force() -> Vector3:
	var f := Vector3.ZERO
	for t in tools:
		f += t.force
	return f


# --- Aufbau ------------------------------------------------------------------------------------------------

func setup_body(vid: String, t: GGTerrain, w: Node) -> void:
	id = vid
	def = GGDefs.vehicle(vid)
	vtype = str(def["type"])
	terrain = t
	world = w
	gravity_scale = 0.0
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.05
	can_sleep = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	collision_layer = 4
	collision_mask = 4 | 2
	contact_monitor = true
	max_contacts_reported = 4
	var pm := PhysicsMaterial.new()
	pm.friction = 0.5
	pm.bounce = 0.0
	physics_material_override = pm
	body_entered.connect(_on_body_entered)


## Kollisionskörper aus Quadern [Mitte, Größe] und Rumpfpunkte an ihren Ecken.
func add_boxes(boxes: Array, hull_boxes: Array = []) -> void:
	_boxes = boxes
	for bx: Array in boxes:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bx[1]
		cs.shape = sh
		cs.position = bx[0]
		add_child(cs)
	for bx: Array in (hull_boxes if not hull_boxes.is_empty() else boxes):
		var c: Vector3 = bx[0]
		var s: Vector3 = bx[1] * 0.5
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var hu := Hull.new()
					hu.pos = c + Vector3(s.x * sx, s.y * sy, s.z * sz)
					hulls.append(hu)


func set_base_mass(m: float, com: Vector3, size: Vector3) -> void:
	base_mass = m
	base_com = com
	base_inertia = Vector3(
		m * (size.y * size.y + size.z * size.z) / 12.0,
		m * (size.x * size.x + size.z * size.z) / 12.0,
		m * (size.x * size.x + size.y * size.y) / 12.0)
	_apply_mass()


## Ladung (kg) mit Schwerpunkt (lokal). Masse, Schwerpunkt und Trägheit werden höchstens zehnmal je Sekunde
## neu gesetzt (Jolt rechnet dann die Massenträgheit neu).
func set_payload(kg: float, com_local: Vector3) -> void:
	payload_kg = kg
	if absf(kg - _pay_mass) < maxf(base_mass * 0.004, 5.0) and com_local.distance_to(_pay_com) < 0.05:
		return
	_pay_mass = kg
	_pay_com = com_local
	_mass_dirty_t = 0.1
	sleeping = false


func _apply_mass() -> void:
	var m := base_mass + _pay_mass
	var com := (base_com * base_mass + _pay_com * _pay_mass) / m
	var d0 := base_com - com
	var d1 := _pay_com - com
	var inert := base_inertia
	inert += base_mass * Vector3(d0.y * d0.y + d0.z * d0.z, d0.x * d0.x + d0.z * d0.z, d0.x * d0.x + d0.y * d0.y)
	inert += _pay_mass * Vector3(d1.y * d1.y + d1.z * d1.z + 0.6, d1.x * d1.x + d1.z * d1.z + 1.2, d1.x * d1.x + d1.y * d1.y + 0.6)
	mass = m
	center_of_mass = com
	inertia = inert


func add_wheel(p: Vector3, axle: int, side: float, radius: float, width: float, steer_sign: float, driven: bool,
		load: float, travel_up: float, travel_down: float, zeta: float = 0.45) -> Wheel:
	var w := Wheel.new()
	w.f_max = load * 5.0
	w.pos = p
	w.pos0 = p
	w.axle = axle
	w.side = side
	w.radius = radius
	w.width = width
	w.steer_sign = steer_sign
	w.driven = driven
	w.up = travel_up
	w.down = travel_down
	w.k = load / travel_down
	var c_crit := 2.0 * sqrt(w.k * load / G)
	w.c_bump = c_crit * zeta
	w.c_reb = c_crit * zeta * 1.3
	w.k_arb = w.k * 0.4
	var i_wheel := 0.5 * (load / G) * 0.05 * radius * radius + 8.0 * radius * radius * radius
	w.inv_i = 1.0 / i_wheel
	w.x = travel_down
	w.x_prev = travel_down
	wheels.append(w)
	return w


func add_track(gauge: float, length: float, bottom_y: float, n: int, load_per_side: float) -> void:
	for side in 2:
		var x := (-0.5 if side == 0 else 0.5) * gauge
		for i in n:
			var p := Pad.new()
			var s := float(i) / float(n - 1)
			var z := lerpf(-length * 0.5, length * 0.5, s)
			var lift := 0.0
			if i == 0 or i == n - 1:
				lift = 0.07     # Leit- und Antriebsrad stehen etwas höher (Kette klettert über Kanten)
			p.pos = Vector3(x, bottom_y + lift, z)
			p.track = side
			var ld := load_per_side / float(n - 2) if (i > 0 and i < n - 1) else load_per_side * 0.3
			p.k = ld / 0.035
			p.c = 2.0 * sqrt(p.k * ld / G) * 0.6
			p.f_max = ld * 4.0
			pads.append(p)


## Antrieb für Räder. Die Achsübersetzung folgt aus der Höchstgeschwindigkeit im größten Gang.
func setup_drive(engine: Dictionary, p_gears: Array, top_kmh: float, radius: float, cap_kg: float) -> void:
	gears = PackedFloat64Array(p_gears)
	torque_max = float(engine["nm"])
	idle_w = float(engine["idle"]) * TAU / 60.0
	max_w = float(engine["max"]) * TAU / 60.0
	final_ratio = max_w * radius / (top_kmh / 3.6) / gears[gears.size() - 1] * 0.95
	engine_w = idle_w
	brake_torque = 0.5 * (base_mass + cap_kg) * G * radius / maxf(wheels.size(), 1)
	# Wandler: nimmt bei Stillstand der Turbine und ca. 80 % Nenndrehzahl das volle Moment auf
	var w_stall := max_w * 0.78
	_conv_c = torque_max / (w_stall * w_stall)


func add_ext(force: Vector3, at_world: Vector3) -> void:
	_ext_f.append(force)
	_ext_p.append(at_world)


## Setzt das Fahrzeug an eine Stelle (Blickrichtung yaw, 0 = nach −z) auf den Boden.
func place(p: Vector3, yaw: float) -> void:
	var gy := terrain.height_at(p.x, p.z)
	var lift := _rest_height()
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, gy + lift, p.z))
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	for wh in wheels:
		wh.q = 0.0
		wh.contact = false
		wh.had_contact = false
		wh.lam_f = 0.0
		wh.lam_l = 0.0
		wh.lam_b = 0.0
		wh.x = wh.down
		wh.x_prev = wh.down
	for pd in pads:
		pd.contact = false
		pd.had_contact = false
		pd.lam_f = 0.0
		pd.lam_l = 0.0
	belt[0] = 0.0
	belt[1] = 0.0
	engine_w = idle_w
	gear = 1
	direction = 1
	reset_physics_interpolation()


## Höhe des Ursprungs über dem Boden in Ruhe (für place()).
func _rest_height() -> float:
	if not pads.is_empty():
		return -pads[1].pos.y + 0.03
	if not wheels.is_empty():
		var w := wheels[0]
		return -w.pos.y + w.radius
	return 1.0


## Aufrichten (nach dem Umkippen): gleiche Stelle, aufrecht, Blickrichtung bleibt.
func upright() -> void:
	var fwd := -global_transform.basis.z
	var yaw := atan2(-fwd.x, -fwd.z)
	place(global_position + Vector3(0, 0.6, 0), yaw)


func is_flipped() -> bool:
	return global_transform.basis.y.y < 0.35


func wake() -> void:
	sleeping = false
	_sleep_t = 0.0


func _on_body_entered(_b: Node) -> void:
	wake()


# --- Physikschritt -------------------------------------------------------------------------------------------

## Vor dem Physikschritt (vom Fahrzeug selbst in _physics_process): Werkzeuge, Eingaben.
func _physics_process(dt: float) -> void:
	if _mass_dirty_t > 0.0:
		_mass_dirty_t -= dt
		if _mass_dirty_t <= 0.0:
			_apply_mass()
	if controlled:
		_sleep_t = 0.0
		if sleeping:
			sleeping = false
	var t0 := Time.get_ticks_usec()
	vehicle_step(dt)
	if not sleeping:
		_press_ground()
	tool_us = Time.get_ticks_usec() - t0
	# Schlafen, wenn nichts passiert (spart Rechenzeit für abgestellte Fahrzeuge)
	if not controlled and not sleeping:
		if linear_velocity.length() < 0.04 and angular_velocity.length() < 0.04 and is_idle():
			_sleep_t += dt
			if _sleep_t > 1.5:
				sleeping = true
		else:
			_sleep_t = 0.0


## Von den Fahrzeugarten überschrieben: Werkzeuge und Antrieb je Takt.
func vehicle_step(_dt: float) -> void:
	pass


## Darf schlafen? (z. B. nicht, solange die Mulde kippt)
func is_idle() -> bool:
	return true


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
	v.y -= G * dt
	var fwd := -bs.z
	speed_long = v.dot(fwd)
	speed = v.length()
	# Externe Kräfte
	for i in _ext_f.size():
		var j := _ext_f[i] * dt
		v += j * inv_m
		w += inv_i * (_ext_p[i] - com).cross(j)
	_ext_f.clear()
	_ext_p.clear()
	# Wasser bremst
	water = terrain.water_depth(com.x, com.z)
	if water > 0.1:
		v -= v * minf(0.9 * water * dt, 0.5)
		w -= w * minf(1.5 * water * dt, 0.5)
	# Räder: Aufhängung
	contacts = 0
	for wh in wheels:
		_wheel_contact(wh, xf, bs, dt)
	_anti_roll()
	for wh in wheels:
		if wh.contact and wh.force > 0.0:
			var j := wh.normal * (wh.force * dt)
			v += j * inv_m
			w += inv_i * (wh.point - com).cross(j)
			contacts += 1
	# Ketten: Laufrollen
	for pd in pads:
		_pad_contact(pd, xf, bs, dt)
		if pd.contact and pd.force > 0.0:
			var j := pd.normal * (pd.force * dt)
			v += j * inv_m
			w += inv_i * (pd.point - com).cross(j)
			contacts += 1
	# Rumpf
	for hu in hulls:
		_hull_contact(hu, xf, com, inv_m, inv_i, v, w, dt)
	_prepare_tools(inv_m, inv_i, com)
	_prepare_stops(xf, bs, com, inv_m, inv_i, dt)
	# Antrieb und Reibung gemeinsam lösen
	_prepare_wheels(v_prev, w_prev, inv_m, inv_i, com, bs, dt)
	_prepare_pads(inv_m, inv_i, com, bs, dt)
	_warm(v, w, inv_m)
	for it in ITER:
		var res := _iterate(v, w, inv_m, dt)
		v = res[0]
		w = res[1]
	# Ergebnis
	for t in tools:
		t.force = t.lam / dt if t.active else Vector3.ZERO
	slip = 0.0
	for wh in wheels:
		if wh.contact:
			var vr := v + w.cross(wh.r)
			wh.slip_long = vr.dot(wh.f) - wh.radius * wh.q
			wh.slip_lat = vr.dot(wh.l)
			slip = maxf(slip, absf(wh.slip_long))
		wh.angle = fmod(wh.angle + wh.q * dt, TAU)
	for s in 2:
		track_spin[s] = fmod(track_spin[s] + belt[s] * dt, 1000.0)
	# Stoß (Ton): große Geschwindigkeitsänderung
	var dv := (v - _hit_prev).length()
	if dv > 2.2 and speed > 1.0:
		impact.emit(dv)
	_hit_prev = v
	st.linear_velocity = v
	st.angular_velocity = w
	last_step_us = Time.get_ticks_usec() - t0


func _wheel_contact(wh: Wheel, xf: Transform3D, bs: Basis, dt: float) -> void:
	wh.had_contact = wh.contact
	wh.x_prev = wh.x
	var travel := wh.up + wh.down
	var axis := -bs.y
	var top := xf * (wh.pos + Vector3(0.0, wh.up, 0.0))
	var sb := bs * Basis(Vector3.UP, wh.steer)
	var roll := -sb.z
	roll = (roll - axis * roll.dot(axis)).normalized()
	var r := wh.radius
	var best_c := INF
	var ay := maxf(-axis.y, 0.25)
	for o: float in [-0.62, 0.0, 0.62]:
		var off := o * r
		var s := top + roll * off
		var gh := terrain.height_at(s.x, s.z)
		var c := (s.y - gh - sqrt(r * r - off * off)) / ay
		if c < best_c:
			best_c = c
	if best_c > travel:
		wh.contact = false
		wh.x = 0.0
		wh.force = 0.0
		return
	wh.contact = true
	wh.x = travel - best_c
	var center := top + axis * best_c
	var gp := Vector3(center.x, terrain.height_at(center.x, center.z), center.z)
	wh.point = gp
	wh.normal = terrain.normal_at(center.x, center.z)
	var kd := terrain.surface_kind_at(center.x, center.z)
	wh.mu = float(GGTerrain.MU[kd])
	wh.roll = float(GGTerrain.ROLL[kd])
	var xd := (wh.x - wh.x_prev) / dt if wh.had_contact else 0.0
	var force := wh.k * wh.x + (wh.c_bump if xd > 0.0 else wh.c_reb) * xd
	var stop := travel - 0.04
	if wh.x > stop:
		force += wh.k * 10.0 * (wh.x - stop) + wh.c_bump * 1.5 * maxf(xd, 0.0)
	wh.force = clampf(force, 0.0, wh.f_max)


func _anti_roll() -> void:
	var n := wheels.size()
	var i := 0
	while i + 1 < n:
		var wl := wheels[i]
		var wr := wheels[i + 1]
		if wl.axle == wr.axle and wl.contact and wr.contact:
			var d := (wl.x - wr.x) * wl.k_arb
			wl.force = maxf(0.0, wl.force + d)
			wr.force = maxf(0.0, wr.force - d)
		i += 2


func _pad_contact(pd: Pad, xf: Transform3D, bs: Basis, dt: float) -> void:
	pd.had_contact = pd.contact
	pd.x_prev = pd.x
	var p := xf * pd.pos
	var gh := terrain.height_at(p.x, p.z)
	var up := bs.y
	var d := (gh - p.y) * maxf(up.y, 0.3)
	if d <= -0.005:
		pd.contact = false
		pd.x = 0.0
		pd.force = 0.0
		return
	pd.contact = true
	pd.x = maxf(d, 0.0)
	pd.point = Vector3(p.x, gh, p.z)
	pd.normal = terrain.normal_at(p.x, p.z)
	var kd := terrain.surface_kind_at(p.x, p.z)
	pd.mu = float(GGTerrain.MU[kd]) * 1.15
	var xd := (pd.x - pd.x_prev) / dt if pd.had_contact else 0.0
	var force := pd.k * pd.x + pd.c * xd
	if pd.x > 0.12:
		force += pd.k * 3.0 * (pd.x - 0.12)
	pd.force = clampf(force, 0.0, pd.f_max)


func _hull_contact(hu: Hull, xf: Transform3D, com: Vector3, inv_m: float, inv_i: Basis, v: Vector3, w: Vector3, dt: float) -> void:
	var p := xf * hu.pos
	var gh := terrain.height_at(p.x, p.z)
	var pen := gh - p.y
	if pen < -0.01:
		hu.active = false
		hu.lam_n = 0.0
		hu.lam_1 = 0.0
		hu.lam_2 = 0.0
		return
	hu.active = true
	hu.r = p - com
	hu.n = terrain.normal_at(p.x, p.z)
	hu.t1 = hu.n.cross(Vector3.FORWARD if absf(hu.n.z) < 0.9 else Vector3.RIGHT).normalized()
	hu.t2 = hu.n.cross(hu.t1)
	var an := hu.r.cross(hu.n)
	var a1 := hu.r.cross(hu.t1)
	var a2 := hu.r.cross(hu.t2)
	hu.i_n = inv_i * an
	hu.i_1 = inv_i * a1
	hu.i_2 = inv_i * a2
	hu.k_n = inv_m + an.dot(hu.i_n)
	hu.k_1 = inv_m + a1.dot(hu.i_1)
	hu.k_2 = inv_m + a2.dot(hu.i_2)
	hu.bias = clampf(maxf(pen, 0.0) * 0.25 / dt, 0.0, 3.0)


## Anschlagkante: gilt für jede Maschine, deren Schwerpunkt noch auf der Bühne liegt. Die Wand wirkt nur waagerecht
## und unabhängig von der Höhe – auch über Haufen vor der Kante klettert nichts hinüber.
func _prepare_stops(xf: Transform3D, bs: Basis, com: Vector3, inv_m: float, inv_i: Basis, dt: float) -> void:
	var pf := GGMap.PLATFORM
	_stops_near = com.x > GGMap.STOP_X - 14.0 and com.x < GGMap.STOP_X and com.y > GGMap.PLATFORM_Y \
		and com.z > pf.position.y - 1.0 and com.z < pf.end.y + 1.0
	if not _stops_near:
		return
	if stops.is_empty():
		for wh in wheels:
			var s := Stop.new()
			s.wheel = wh
			stops.append(s)
		for i in pads.size():
			if i == 0 or i == pads.size() - 1 or pads[i].track != pads[i - 1].track or pads[i].track != pads[i + 1].track:
				var s := Stop.new()
				s.pad = pads[i]
				stops.append(s)
	for s in stops:
		var c: Vector3
		var reach: float
		if s.wheel != null:
			var wh := s.wheel
			c = xf * wh.pos
			var wb := bs * Basis(Vector3.UP, wh.steer)
			reach = wh.radius * Vector2(wb.z.x, wb.y.x).length() + wh.width * 0.5 * absf(wb.x.x)
		else:
			c = xf * s.pad.pos
			reach = float(def["track_h"]) * 0.5 * absf(bs.z.x) + float(def["track_w"]) * 0.5 * absf(bs.x.x)
		var gap := GGMap.STOP_X - c.x - reach
		s.lam = 0.0
		s.active = c.z > pf.position.y - 0.5 and c.z < pf.end.y + 0.5 and gap < 1.5
		if not s.active:
			continue
		# Kraft in Höhe des Schwerpunkts: Auch mit Schwung und Ladung überschlägt sich nichts über die Kante
		s.r = Vector3(GGMap.STOP_X - com.x, 0.0, c.z - com.z)
		var a := s.r.cross(Vector3.LEFT)
		s.i_n = inv_i * a
		s.k_n = inv_m + a.dot(s.i_n)
		s.v_max = gap / dt if gap > 0.0 else maxf(gap * 0.2 / dt, -1.5)


func _prepare_wheels(v: Vector3, w: Vector3, inv_m: float, inv_i: Basis, com: Vector3, bs: Basis, dt: float) -> void:
	var brake_t := brake_eff * brake_torque
	if holding:
		brake_t = brake_torque
	for wh in wheels:
		wh.lam_b = 0.0
		if not wh.contact:
			wh.tb = brake_t * dt
			wh.mf = 0.0
			continue
		wh.r = wh.point - com
		var fw := -(bs * Basis(Vector3.UP, wh.steer)).z
		var n := wh.normal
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
		var vref := maxf(maxf(absf(vlong), absf(wh.q * wh.radius)), 0.002)
		if load > 1.0:
			wh.gam_f = vref / (C_LONG * load * dt)
			wh.gam_l = maxf(absf(vlong), 0.002) / (C_LAT * load * dt)
		var sl := sqrt(wh.slip_long * wh.slip_long + wh.slip_lat * wh.slip_lat)
		var mu := wh.mu * lerpf(1.0, 0.8, smoothstep(0.5, 3.0, sl))
		wh.mf = mu * load * dt
		wh.ml = mu * load * dt
		wh.tb = (brake_t + wh.roll * load * wh.radius) * dt


func _prepare_pads(inv_m: float, inv_i: Basis, com: Vector3, bs: Basis, dt: float) -> void:
	var fw := -bs.z
	for pd in pads:
		if not pd.contact:
			pd.mf = 0.0
			continue
		pd.r = pd.point - com
		var n := pd.normal
		var f := fw - n * fw.dot(n)
		if f.length_squared() < 1e-6:
			f = fw
		f = f.normalized()
		pd.f = f
		pd.l = f.cross(n).normalized()
		var af := pd.r.cross(f)
		var al := pd.r.cross(pd.l)
		pd.iaf = inv_i * af
		pd.ial = inv_i * al
		pd.kf = inv_m + af.dot(pd.iaf)
		pd.kl = inv_m + al.dot(pd.ial)
		pd.mf = pd.mu * maxf(pd.force, 0.0) * dt
		pd.ml = pd.mu * 0.85 * maxf(pd.force, 0.0) * dt


func _prepare_tools(inv_m: float, inv_i: Basis, com: Vector3) -> void:
	for t in tools:
		if not t.active:
			t.lam = Vector3.ZERO
			t.was_active = false
			continue
		t.r = t.point - com
		var ax := t.r.cross(Vector3.RIGHT)
		var ay := t.r.cross(Vector3.UP)
		var az := t.r.cross(Vector3.BACK)
		t.ix = inv_i * ax
		t.iy = inv_i * ay
		t.iz = inv_i * az
		t.k = Vector3(inv_m + ax.dot(t.ix), inv_m + ay.dot(t.iy), inv_m + az.dot(t.iz))
		if not t.was_active:
			t.lam = Vector3.ZERO
		t.was_active = true


## Impuls des Werkzeugpunkts auf die Grenzen beschränken (dt: Schrittweite).
static func _clamp_tool(t: ToolPt, l: Vector3, dt: float) -> Vector3:
	l.y = clampf(l.y, 0.0, t.lim_up * dt)
	var hb := t.lim_h * dt
	if t.mu > 0.0:
		hb = minf(hb, t.mu * l.y)
	var h := Vector3(l.x, 0.0, l.z)
	if t.push_dir != Vector3.ZERO:
		var a := minf(h.dot(t.push_dir), 0.0)        # nur gegen die Bewegung nach vorne
		var q := h - t.push_dir * h.dot(t.push_dir)
		a = maxf(a, -hb)
		var ql := q.length()
		var qb := minf(t.lim_lat * dt, maxf(hb, 0.0))
		if ql > qb:
			q *= qb / ql
		h = t.push_dir * a + q
	else:
		var hl := h.length()
		if hl > hb:
			h *= hb / maxf(hl, 1e-9)
		if t.lat != Vector3.ZERO:
			var c := h.dot(t.lat)
			var cb := t.lim_lat * dt
			if absf(c) > cb:
				h -= t.lat * (c - signf(c) * cb)
	return Vector3(h.x, l.y, h.z)


func _warm(v: Vector3, w: Vector3, inv_m: float) -> void:
	for wh in wheels:
		if not (wh.contact and wh.had_contact) or wh.mf <= 0.0:
			wh.lam_f = 0.0
			wh.lam_l = 0.0
	for pd in pads:
		if not (pd.contact and pd.had_contact):
			pd.lam_f = 0.0
			pd.lam_l = 0.0
	_lam_motor[0] = 0.0
	_lam_motor[1] = 0.0
	_warm_pending = true


var _warm_pending := false


func _iterate(v: Vector3, w: Vector3, inv_m: float, dt: float) -> Array:
	if _warm_pending:
		_warm_pending = false
		for wh in wheels:
			if wh.lam_f != 0.0 or wh.lam_l != 0.0:
				v += (wh.f * wh.lam_f + wh.l * wh.lam_l) * inv_m
				w += wh.iaf * wh.lam_f + wh.ial * wh.lam_l
				wh.q -= wh.radius * wh.lam_f * wh.inv_i
		for pd in pads:
			if pd.lam_f != 0.0 or pd.lam_l != 0.0:
				v += (pd.f * pd.lam_f + pd.l * pd.lam_l) * inv_m
				w += pd.iaf * pd.lam_f + pd.ial * pd.lam_l
				belt[pd.track] -= pd.lam_f * belt_inv_m
		for t in tools:
			if t.active and t.lam != Vector3.ZERO:
				t.lam = _clamp_tool(t, t.lam, dt)
				v += t.lam * inv_m
				w += t.ix * t.lam.x + t.iy * t.lam.y + t.iz * t.lam.z
	# Kettenantrieb: Hydromotor zieht die Kette auf die Sollgeschwindigkeit (begrenzte Kraft)
	if not pads.is_empty():
		for s in 2:
			var cap := belt_force * dt
			var nl := clampf(_lam_motor[s] - (belt[s] - belt_cmd[s]) / belt_inv_m, -cap, cap)
			belt[s] += (nl - _lam_motor[s]) * belt_inv_m
			_lam_motor[s] = nl
	# Räder
	for wh in wheels:
		if wh.tb > 0.0:
			var nb := clampf(wh.lam_b - wh.q / wh.inv_i, -wh.tb, wh.tb)
			wh.q += (nb - wh.lam_b) * wh.inv_i
			wh.lam_b = nb
		if not wh.contact or wh.mf <= 0.0:
			continue
		var vr := v + w.cross(wh.r)
		var rad := wh.radius
		var vrel := vr.dot(wh.f) - rad * wh.q
		var lf := wh.lam_f - (vrel + wh.gam_f * wh.lam_f) / (wh.kf + rad * rad * wh.inv_i + wh.gam_f)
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
		wh.q -= rad * dlf * wh.inv_i
		wh.lam_f = lf
		wh.lam_l = ll
	# Sperre je Achse: gleicht die Drehzahlen beider Seiten an (begrenzt wie ein Sperrdifferential)
	var i := 0
	while i + 1 < wheels.size():
		var a := wheels[i]
		var b := wheels[i + 1]
		if a.axle == b.axle and a.driven:
			var k := a.inv_i + b.inv_i
			var lam := clampf(-(a.q - b.q) / k, -_lsd_cap(dt), _lsd_cap(dt))
			a.q += lam * a.inv_i
			b.q -= lam * b.inv_i
		i += 2
	# Ketten
	for pd in pads:
		if not pd.contact or pd.mf <= 0.0:
			continue
		var vr := v + w.cross(pd.r)
		var vrel := vr.dot(pd.f) - belt[pd.track]
		var lf := pd.lam_f - vrel / (pd.kf + belt_inv_m)
		var vl := vr.dot(pd.l)
		var ll := pd.lam_l - vl / pd.kl
		var e := (lf / pd.mf) * (lf / pd.mf) + (ll / pd.ml) * (ll / pd.ml)
		if e > 1.0:
			var sc := 1.0 / sqrt(e)
			lf *= sc
			ll *= sc
		var dlf := lf - pd.lam_f
		var dll := ll - pd.lam_l
		v += (pd.f * dlf + pd.l * dll) * inv_m
		w += pd.iaf * dlf + pd.ial * dll
		belt[pd.track] -= dlf * belt_inv_m
		pd.lam_f = lf
		pd.lam_l = ll
	# Rumpf
	for hu in hulls:
		if not hu.active:
			continue
		var vp := v + w.cross(hu.r)
		var vn := vp.dot(hu.n)
		var nn := maxf(0.0, hu.lam_n - (vn - hu.bias) / hu.k_n)
		var dn := nn - hu.lam_n
		v += hu.n * (dn * inv_m)
		w += hu.i_n * dn
		hu.lam_n = nn
		var bound := MU_HULL * nn
		vp = v + w.cross(hu.r)
		var n1 := clampf(hu.lam_1 - vp.dot(hu.t1) / hu.k_1, -bound, bound)
		var n2 := clampf(hu.lam_2 - vp.dot(hu.t2) / hu.k_2, -bound, bound)
		var d1 := n1 - hu.lam_1
		var d2 := n2 - hu.lam_2
		v += (hu.t1 * d1 + hu.t2 * d2) * inv_m
		w += hu.i_1 * d1 + hu.i_2 * d2
		hu.lam_1 = n1
		hu.lam_2 = n2
	# Anschlagkante der Kipp-Bühne
	if _stops_near:
		for s in stops:
			if not s.active:
				continue
			var vx := (v + w.cross(s.r)).x
			var nl := maxf(0.0, s.lam + (vx - s.v_max) / s.k_n)
			var d := nl - s.lam
			v.x -= d * inv_m
			w += s.i_n * d
			s.lam = nl
	# Werkzeuge im Boden
	for t in tools:
		if not t.active:
			continue
		var vt := v + w.cross(t.r) + t.v_drive
		var nl := _clamp_tool(t, t.lam - Vector3(vt.x / t.k.x, vt.y / t.k.y, vt.z / t.k.z), dt)
		var dl := nl - t.lam
		v += dl * inv_m
		w += t.ix * dl.x + t.iy * dl.y + t.iz * dl.z
		t.lam = nl
	return [v, w]


func _lsd_cap(dt: float) -> float:
	return torque_max * 2.5 * dt


# --- Antrieb (Räder) ---------------------------------------------------------------------------------------

## Fahrerlogik: RT = Gas, LT = Bremse; im Stand schaltet LT nach kurzem Halten in den Rückwärtsgang und wird
## zum Gaspedal (umgekehrt genauso). Ohne Gas hält das Fahrzeug im Stand mit der Bremse.
func drive_wheels(dt: float) -> void:
	var gas := clampf(in_gas, 0.0, 1.0)
	var brk := clampf(in_brake, 0.0, 1.0)
	if direction > 0:
		_rev_hold = _rev_hold + dt if brk > 0.15 and gas < 0.05 and speed_long < 0.4 else 0.0
		if _rev_hold > 0.3:
			direction = -1
			_rev_hold = 0.0
	else:
		_rev_hold = _rev_hold + dt if gas > 0.15 and brk < 0.05 and speed_long > -0.4 else 0.0
		if _rev_hold > 0.3:
			direction = 1
			_rev_hold = 0.0
	throttle_eff = gas if direction > 0 else brk
	brake_eff = brk if direction > 0 else gas
	if throttle_eff > 0.03:
		holding = false
	elif absf(speed_long) < 0.25:
		holding = true
	# Automatik nach Raddrehzahl
	var wq := 0.0
	var nd := 0
	for wh in wheels:
		if wh.driven:
			wq += wh.q
			nd += 1
	wq /= maxf(nd, 1)
	_shift_t = maxf(0.0, _shift_t - dt)
	if direction < 0:
		gear = -1
	else:
		if gear < 1:
			gear = 1
		var ratio_now := gears[gear - 1] * final_ratio
		var w_t := absf(wq) * ratio_now
		if _shift_t <= 0.0:
			if gear < gears.size() and w_t > max_w * 0.86 and throttle_eff > 0.1:
				gear += 1
				_shift_t = 0.9
			elif gear > 1 and w_t < max_w * 0.38:
				gear -= 1
				_shift_t = 0.7
	var ratio := (gears[0] * 1.15 if gear < 0 else gears[gear - 1]) * final_ratio
	var sign := -1.0 if gear < 0 else 1.0
	# Wandler: Turbine dreht mit den Rädern. Pumpe schneller → Moment mit Überhöhung (bis 2,4×),
	# Turbine schneller (Schieben) → Motorbremse
	var w_turb := maxf(0.0, wq * sign) * ratio
	var t_pump := 0.0
	var t_turb := 0.0
	if w_turb <= engine_w:
		var sr := clampf(w_turb / maxf(engine_w, 1.0), 0.0, 1.0)
		t_pump = _conv_c * engine_w * engine_w * (1.0 - sr * sr * sr)
		t_turb = t_pump * lerpf(2.4, 1.0, clampf(sr / 0.86, 0.0, 1.0))
	else:
		var sr2 := engine_w / w_turb
		t_pump = -_conv_c * w_turb * w_turb * (1.0 - sr2 * sr2 * sr2) * 0.7
		t_turb = t_pump
	# Motor: Drehmomentkurve (flach), Leerlaufregler, Abregelung
	var t_eng := throttle_eff * torque_max * (0.82 + 0.18 * clampf(1.0 - absf(engine_w - max_w * 0.6) / max_w, 0.0, 1.0))
	if _shift_t > 0.6:
		t_eng *= 0.3
	if engine_w < idle_w:
		t_eng = maxf(t_eng, torque_max * 0.5 * clampf((idle_w - engine_w) / 10.0, 0.0, 1.0))
	if engine_w > max_w:
		t_eng = minf(t_eng, 0.0)
	var drag := torque_max * 0.04 * engine_w / max_w
	var i_eng := 0.6 + torque_max * 0.0015
	engine_w += (t_eng - t_pump - drag) / i_eng * dt
	engine_w = clampf(engine_w, idle_w * 0.6, max_w * 1.05)
	engine_rpm = engine_w * 60.0 / TAU
	engine_load = clampf(t_pump / torque_max, 0.0, 1.0) * maxf(throttle_eff, 0.15)
	# Moment an die Räder (offene Achsdifferentiale, Sperre im Löser)
	var t_wheels := t_turb * ratio * 0.88 * sign
	for wh in wheels:
		if wh.driven:
			wh.q += t_wheels / float(nd) * wh.inv_i * dt


## Lenkwinkel setzen (Vorderachse oder Knicklenkung); wird je Takt aufgerufen.
var steer_angle := 0.0


func steer_wheels(dt: float, target: float) -> void:
	steer_angle = move_toward(steer_angle, target, float(def.get("steer_rate", 0.8)) * dt)
	var mode := str(def.get("steer_mode", "vorne"))
	var hinge_z := float(def.get("hinge_z", 0.0))
	for wh in wheels:
		if wh.steer_sign == 0.0:
			wh.steer = 0.0
			continue
		if mode == "knick":
			# Vorderwagen dreht um das Knickgelenk: Radlage und Radrichtung drehen mit
			wh.steer = steer_angle * wh.steer_sign
			var rel := wh.pos0 - Vector3(0, 0, hinge_z)
			wh.pos = Vector3(0, 0, hinge_z) + rel.rotated(Vector3.UP, wh.steer)
		else:
			wh.steer = steer_angle * wh.steer_sign


func gear_text() -> String:
	if gear < 0:
		return "R"
	if absf(speed_long) < 0.2 and throttle_eff < 0.05:
		return "N"
	return str(gear)


## Totzone und Kennlinie der Steuerhebel
static func _dz(v: float) -> float:
	var a := absf(v)
	if a < 0.12:
		return 0.0
	return signf(v) * pow(minf((a - 0.12) / 0.85, 1.0), 1.5)
