class_name GGLoader
extends GGVehicle
## Radlader mit Knicklenkung: linker Stick lenken, R2 Gas, L2 Bremse (im Stand gehalten: rückwärts),
## rechter Stick ↕ Hubgerüst senken/heben, ↔ Schaufel ankippen (links) / auskippen (rechts).
## Die Schaufel füllt sich, wenn man mit flacher Schaufel in einen Haufen fährt; der Haufen bremst das
## Fahrzeug (Reifen drehen durch, wenn die Zugkraft nicht reicht). Hubkraft und Reißkraft sind begrenzt.
## Die Ladung in der Schaufel ändert Masse und Schwerpunkt (bei vollem Löffel hoch oben kippelig).

const ARM_MAX := 0.82
const TILT_LIM := [-1.05, 0.72]

var arm := -0.62
var tilt := 0.0                  ## Schaufelboden gegenüber dem Vorderwagen (0 = waagerecht, + = angekippt)
var bucket_vol := 0.0
var bucket_gold := 0.0
var bucket_kind := 0
var cap := 1.0
var bucket_w := 1.8
var bucket_d := 0.85
var arm_pivot := Vector3.ZERO
var arm_len := 2.0
var arm_min := -0.8              ## Hubgerüst ganz unten: Schaufelboden knapp unter der Aufstandsfläche der Räder
var dug_total := 0.0
var dig_force := 0.0
var rock_hit := false
var blocked_claim := 0
var cutting := 0.0               ## Schaben 0 … 1 (Ton)
var art: Dictionary = {}         ## Führerhaus und Augpunkt für die Kamera
var view: GGVehicleArt
var pour := 0.0                  ## Schüttstrom aus der Schaufel (m³/s, Ton)
var impact_hit := 0.0            ## Anschlag an Blech (Ton)
var nr := -1                     ## Nummer der Schaufel in der Erdphysik
var _lip_l_prev := Vector3.ZERO
var _com_t := 0.0
var _lip_pt: ToolPt


func setup(vid: String, t: GGTerrain, w: Node, with_art := true) -> void:
	setup_body(vid, t, w)
	var d := def
	cap = float(d["bucket_cap"])
	bucket_w = float(d["bucket_w"])
	bucket_d = float(d["bucket_d"])
	arm_pivot = d["arm_pivot"]
	arm_len = float(d["arm_len"])
	var r := float(d["wheel_r"])
	arm_min = -asin(clampf((arm_pivot.y + r - 0.15 * bucket_d + 0.02) / arm_len, 0.0, 0.95))
	arm = arm_min + 0.1
	var m := float(d["mass"])
	var axles: Array = d["axles"]
	var wb := absf(float(axles[1]) - float(axles[0]))
	set_base_mass(m, Vector3(0, r * 0.9, wb * 0.12), Vector3(float(d["track"]) + 0.4, r * 2.2, wb + r * 2.0))
	var load := (m + cap * GGDefs.RHO * 0.4) * G / 4.0
	for a in 2:
		for s: float in [-1.0, 1.0]:
			add_wheel(Vector3(s * float(d["track"]) * 0.5, 0.0, float(axles[a])), a, s, r, float(d["wheel_w"]),
				1.0 if a == 0 else 0.0, true, load, r * 0.12, r * 0.08, 0.6)
	setup_drive(d["engine"], d["gears"], float(d["top_kmh"]), r, cap * GGDefs.RHO)
	var cab: Vector3 = d["cab"]
	add_boxes([
		[Vector3(0, r * 1.05, wb * 0.15), Vector3(float(d["track"]) * 0.8, r * 1.3, wb + r * 1.4)],
		[d["cab_at"] + Vector3(0, cab.y * 0.5, 0), cab],
	])
	_lip_pt = add_tool()
	nr = t.soil.add_shovel(uid, bucket_w * 0.96, bucket_d, cap)
	if with_art:
		view = GGVehicleArt.build(self)
		art = {"cab": {"root": view.cab, "eye": view.eye}}


func release() -> void:
	terrain.soil.free_shovel(nr)
	nr = -1


# --- Kinematik (Vorderwagen-Ebene: f nach vorne, u nach oben) -----------------------------------------------

## Transform des Vorderwagens relativ zum Fahrgestell (Knickgelenk).
func front_xf() -> Transform3D:
	var hz := float(def.get("hinge_z", 0.0))
	return Transform3D(Basis(Vector3.UP, steer_angle), Vector3(0, 0, hz)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -hz))


## Schaufelgelenk und Schneide (lokal am Vorderwagen)
func pivot_local() -> Vector3:
	return arm_pivot + Vector3(0, sin(arm), -cos(arm)) * arm_len


func floor_dir_local() -> Vector3:
	return Vector3(0, sin(tilt), -cos(tilt))    # Parallelführung gleicht den Hub aus


func to_world(lp: Vector3) -> Vector3:
	return global_transform * (front_xf() * lp)


func fill() -> float:
	return clampf(bucket_vol / cap, 0.0, 1.5)


func vehicle_step(dt: float) -> void:
	steer_wheels(dt, -clampf(in_lx, -1.0, 1.0) * float(def["max_steer"]))
	drive_wheels(dt)
	# Hubgerüst und Schaufel
	var u_arm := -_dz(in_ry)
	var u_tilt := -_dz(in_rx)
	var m_b := bucket_vol * GGDefs.RHO + float(def["mass"]) * 0.05
	var lift_load := m_b * G / float(def["lift_force"])
	var r_arm := clampf(1.0 - pow(minf(lift_load + dig_force / float(def["lift_force"]) * 0.5, 1.2), 4.0), 0.0, 1.0) if u_arm > 0.0 else 1.0
	var r_tilt := clampf(1.0 - pow(minf(dig_force / float(def["breakout"]), 1.2), 4.0), 0.0, 1.0) if u_tilt > 0.0 else 1.0
	pressure = clampf(maxf(lift_load * absf(u_arm), dig_force / float(def["breakout"])), 0.0, 1.0)
	# Schwimmstellung: Liegt die Schaufel auf, senkt das Hubgerüst nicht weiter – sonst hebt sich die Vorderachse aus
	var rest := _lip_pt.active and tool_force().y > float(def["mass"]) * G * 0.06
	if rest and u_arm <= 0.0 and tilt > -0.3:
		u_arm = 0.25
	arm = clampf(arm + u_arm * float(def["arm_rate"]) * r_arm * dt, arm_min, ARM_MAX)
	tilt = clampf(tilt + u_tilt * float(def["tilt_rate"]) * r_tilt * dt, TILT_LIM[0], TILT_LIM[1])
	engine_load = maxf(engine_load, clampf(absf(u_arm) * 0.6 + absf(u_tilt) * 0.4, 0.0, 1.0) * 0.8)
	if not sleeping:
		_bucket(dt, u_arm, u_tilt)
	_com_t -= dt
	if _com_t <= 0.0:
		_com_t = 0.12
		set_payload(bucket_vol * GGDefs.RHO, front_xf() * (pivot_local() + floor_dir_local() * bucket_d * 0.45))
	if view != null:
		view.pose()


func is_idle() -> bool:
	return absf(in_rx) + absf(in_ry) < 0.1


## Schaufel in der Erdphysik: Sie schneidet und füllt sich; der Boden hält das Fahrzeug über _lip_pt im Löser auf.
func _bucket(dt: float, u_arm: float, u_tilt: float) -> void:
	var fx := global_transform * front_xf()
	var floor_l := floor_dir_local()
	var up_l := Vector3(0, -floor_l.z, floor_l.y)
	var side := fx.basis.x.normalized()
	var up := (fx.basis * up_l).normalized()
	var at := fx * (pivot_local() + up_l * (-0.15 * bucket_d))
	var lip := at + (fx.basis * floor_l) * bucket_d
	var lip_l := global_transform.affine_inverse() * lip
	var v_drive := global_transform.basis * ((lip_l - _lip_l_prev) / dt) if _lip_l_prev != Vector3.ZERO else Vector3.ZERO
	_lip_l_prev = lip_l
	var v_up := v_drive.y + linear_velocity.y
	var before := bucket_vol
	var r := terrain.soil.shovel(nr, at, Basis(side, up, side.cross(up)), clampf(maxf(u_arm, u_tilt), 0.0, 1.0), maxf(v_up, 0.0), dt)
	bucket_vol = r[0]
	bucket_gold = r[1]
	bucket_kind = int(r[2])
	rock_hit = r[5] > 0.5
	blocked_claim = int(r[6])
	cutting = r[7]
	impact_hit = r[8]
	pour = lerpf(pour, maxf(0.0, before - bucket_vol) / dt, minf(1.0, dt * 8.0))
	dug_total = r[16]
	# Haufen vor der Schneide bremst die Fahrt nach vorne (bis die Reifen durchdrehen), der Boden trägt die Schaufel,
	# wenn sie aufliegt. Grenzen: Boden, Hubkraft, Reißkraft.
	var fwd := -fx.basis.z
	var fh := Vector3(fwd.x, 0.0, fwd.z).normalized()
	_lip_pt.active = r[3] > 1.0 or r[4] > 1.0
	_lip_pt.point = lip
	_lip_pt.v_drive = v_drive
	_lip_pt.push_dir = fh
	_lip_pt.lim_h = minf(r[3], float(def["breakout"]) * 1.5)
	_lip_pt.lim_lat = _lip_pt.lim_h * 0.5 + 2000.0
	_lip_pt.lim_up = minf(r[4], float(def["lift_force"]) * 1.2)
	dig_force = tool_force().length()
	var wall := Vector3(r[9], r[10], r[11])          # Bleche anderer Maschinen drücken zurück
	if wall != Vector3.ZERO:
		add_ext(wall.limit_length(float(def["breakout"])), lip)


func main_kind() -> int:
	return bucket_kind


func set_bucket(v: float, g: float, kind: int) -> void:
	terrain.soil.fill_shovel(nr, maxf(0.0, v), maxf(0.0, g), kind)
	bucket_vol = maxf(0.0, v)
	bucket_gold = maxf(0.0, g)
	bucket_kind = kind
