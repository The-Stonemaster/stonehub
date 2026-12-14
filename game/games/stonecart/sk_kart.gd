class_name SKKart
extends RefCounted
## Ein Kart in der Simulation (ohne Grafik): Fahren, Lenken, Hüpfen und Driften mit Mini-Turbo durch
## Gegenlenken, Schub (Pilze, Turbofelder, Raketenstart, Windschatten), Offroad, Sprünge, Banden,
## Treffer-Zustände, Bergung nach einem Absturz. Läuft im festen Takt (90 Hz) in SKRace.
##
## Koordinaten: pos = Aufstandspunkt (Boden unter der Kartmitte), fwd = Fahrtrichtung entlang des Bodens,
## up = Bodennormale (geglättet). Die Grafik (SKKartView) liest den Zustand und interpoliert zwischen Takten.

const RADIUS := 0.85          ## für Kart–Kart-Stöße
const WALL_R := 0.8           ## Abstand zur Bande
const HOP_V := 3.4
const DRIFT_MIN_V := 7.0
const MT_TIME := 0.9
const RESPAWN_TIME := 2.4

enum St { NONE, SPIN, TUMBLE, LAUNCH, FLAT, FREEZE }

var id := 0
var char_id := "magier"
var kart_id := "renner"
var is_player := false
var st := {}                  ## Fahrwerte (SKDefs.stats)
var vmax := 25.0
var mass := 1.3

# Lage und Bewegung
var pos := Vector3.ZERO
var prev_pos := Vector3.ZERO
var vel := Vector3.ZERO
var fwd := Vector3.FORWARD
var prev_fwd := Vector3.FORWARD
var up := Vector3.UP
var prev_up := Vector3.UP
var on_ground := true
var air_t := 0.0
var fall_t := 0.0
var hit := SKWorld.Hit.new()
var hint_path := 0
var hint_k := 0
var speed := 0.0              ## Tempo entlang fwd
var yaw_rate := 0.0
var visual_yaw := 0.0         ## Drift-Schräglage der Grafik (Bogenmaß)
var visual_spin := 0.0        ## Drehung bei Treffern
var visual_flip := 0.0        ## Überschlag
var scale := 1.0

# Eingaben (Spieler oder KI)
var in_steer := 0.0
var in_gas := false
var in_brake := false
var in_drift := false
var in_item := false
var in_dir := 0               ## −1 hinten, 0 neutral, +1 vorne (Wurfrichtung)
var in_back := false          ## zurückschauen
var _drift_was := false

# Drift
var hopping := false
var hop_drift_t := 0.0        ## Zeitfenster für den Driftbeginn nach dem Hüpfer
var drift_dir := 0
var drift_t := 0.0
var drift_zone := 0           ## 1 = in die Kurve, −1 = gegen (Gegenlenken)
var drift_changes := 0
var sparks := 0               ## 0 keine, 1 blau, 2 rot (Mini-Turbo bereit)
var spark_primed_t := 0.0     ## Funkenstein: nächster Drift startet rot

# Schub
var boost_t := 0.0
var boost_mult := 1.0
var boost_kind := ""
var slip_t := 0.0             ## Windschatten sammeln
var stall_t := 0.0            ## Motor abgesoffen (Fehlstart)
var coins := 0

# Zustände
var state := St.NONE
var state_t := 0.0
var state_len := 0.0
var invul_t := 0.0
var star_t := 0.0
var mega_t := 0.0
var shrink_t := 0.0
var ghost_t := 0.0
var bullet_t := 0.0
var tow_t := 0.0
var ink_t := 0.0
var wet_t := 0.0
var gravel_t := 0.0
var feather_t := 0.0
var cloud_t := 0.0
var squish_t := 0.0
var frozen := false

# Bergung nach Absturz
var respawn_t := 0.0
var respawn_pos := Vector3.ZERO
var respawn_fwd := Vector3.FORWARD
var respawn_path := 0
var respawn_k := 0
var safe_path := 0
var safe_s := 0.0
var safe_d := 0.0
var safe_ok := false
var splash := false

# Rennen
var progress := 0.0           ## Weg auf der Hauptstrecke, über Runden fortlaufend
var main_s := 0.0
var lap := 0
var finished := false
var finish_time := 0.0
var place := 1
var lap_times: Array[float] = []
var lap_start := 0.0
var started := false

# Items (Logik in SKItems)
var item := ""                ## Item im Fach ("" = keins)
var item_count := 0           ## verbleibende Nutzungen (Dreierpacks …)
var roulette_t := 0.0         ## > 0: Rad dreht sich
var roulette_item := ""
var holding := false          ## Item wird hinterhergezogen (Taste gehalten)
var held: Array = []          ## hängende/kreisende Objekte (SKItems.Obj)
var active_item := ""         ## zeitlich wirkende Items (Goldpilz, Glutblüte, Wedelschweif …)
var active_t := 0.0
var active_uses := 0
var hearts := 0
var tail_t := 0.0
var bite_t := 0.0
var item_was := false
var item_down_t := 0.0
var throw_cd := 0.0
var start_gas_t := -1.0
var _pad_was := false
var _ramp_was := false
var stolen_t := 0.0

# Ereignisse für Ton und Effekte (werden von SKRace eingesammelt)
var events: Array[String] = []

# KI-Hilfen
var ai: RefCounted = null
var rubber := 1.0             ## Gummiband-Faktor auf das Höchsttempo


func setup(p_id: int, cid: String, kid: String, class_id: String) -> void:
	id = p_id
	char_id = cid
	kart_id = kid
	st = SKDefs.stats(cid, kid, class_id)
	vmax = float(st["vmax"])
	mass = float(st["mass"])


func place_at(world: SKWorld, path: int, s: float, d: float) -> void:
	var p := world.paths[path]
	pos = p.point(s, d)
	fwd = p.tan_at(s)
	up = p.up_at(s)
	vel = Vector3.ZERO
	prev_pos = pos
	prev_fwd = fwd
	prev_up = up
	on_ground = true
	hint_path = path
	hint_k = int(s / p.step)
	world.query(pos, hint_path, hint_k, hit)
	hint_path = hit.path
	hint_k = hit.k
	safe_path = path
	safe_s = s
	safe_d = d
	safe_ok = true


func stunned() -> bool:
	return state != St.NONE or respawn_t > 0.0


func controllable() -> bool:
	return not stunned() and bullet_t <= 0.0 and tow_t <= 0.0 and not frozen


func invincible() -> bool:
	return star_t > 0.0 or bullet_t > 0.0 or mega_t > 0.0 or ghost_t > 0.0 or respawn_t > 0.0


func small() -> bool:
	return shrink_t > 0.0 and mega_t <= 0.0


func right() -> Vector3:
	return fwd.cross(up).normalized()


## Höchsttempo mit allen Einflüssen (ohne Schub).
func top_speed() -> float:
	var v := vmax * rubber
	v *= 1.0 + 0.008 * coins
	if small():
		v *= 0.78
	if state == St.FLAT or squish_t > 0.0:
		v *= 0.45
	if star_t > 0.0:
		v *= 1.18
	if mega_t > 0.0:
		v *= 1.12
	if cloud_t > 0.0:
		v *= 1.08
	if gravel_t > 0.0:
		v *= 0.72
	return v


func give_boost(kind: String, t: float, mult: float) -> void:
	if boost_t > 0.0 and boost_mult > mult and boost_t > t * 0.5:
		boost_t = maxf(boost_t, t * 0.6)
		return
	boost_t = maxf(boost_t, t)
	boost_mult = mult
	boost_kind = kind
	events.append("boost_" + kind)


## Ein Takt. race kann null sein (Tests).
func step(dt: float, world: SKWorld) -> void:
	prev_pos = pos
	prev_fwd = fwd
	prev_up = up
	_timers(dt)
	if respawn_t > 0.0:
		_respawn_step(dt, world)
		return
	if state != St.NONE:
		_state_step(dt)
	var ground_n := hit.n if on_ground else Vector3.UP
	if on_ground:
		_drive(dt, world, ground_n)
	else:
		_fly(dt, world)
	pos += vel * dt
	_resolve_ground(dt, world)
	_track_safe(world)
	_drift_was = in_drift


func _timers(dt: float) -> void:
	invul_t = maxf(0.0, invul_t - dt)
	boost_t = maxf(0.0, boost_t - dt)
	if boost_t <= 0.0:
		boost_kind = ""
		boost_mult = 1.0
	star_t = maxf(0.0, star_t - dt)
	mega_t = maxf(0.0, mega_t - dt)
	shrink_t = maxf(0.0, shrink_t - dt)
	ghost_t = maxf(0.0, ghost_t - dt)
	ink_t = maxf(0.0, ink_t - dt)
	wet_t = maxf(0.0, wet_t - dt)
	gravel_t = maxf(0.0, gravel_t - dt)
	stall_t = maxf(0.0, stall_t - dt)
	squish_t = maxf(0.0, squish_t - dt)
	spark_primed_t = maxf(0.0, spark_primed_t - dt)
	var target_scale := 1.0
	if mega_t > 0.0:
		target_scale = 1.9
	elif small():
		target_scale = 0.55
	scale = move_toward(scale, target_scale, dt * 3.0)


# --- Am Boden ------------------------------------------------------------------------------------

func _drive(dt: float, world: SKWorld, n: Vector3) -> void:
	up = up.lerp(n, clampf(dt * 14.0, 0.0, 1.0)).normalized()
	fwd = (fwd - n * fwd.dot(n)).normalized()
	var r := fwd.cross(n).normalized()
	var vf := vel.dot(fwd)
	var vl := vel.dot(r)
	var ctrl := controllable()
	var steer := in_steer if ctrl else 0.0
	# --- Hüpfen und Driften
	var drift_pressed := in_drift and not _drift_was and ctrl
	if drift_pressed and not hopping:
		vel += n * HOP_V
		on_ground = false
		hopping = true
		hop_drift_t = 0.3
		events.append("hop")
		return
	hop_drift_t = maxf(0.0, hop_drift_t - dt)
	if drift_dir == 0 and in_drift and ctrl and hop_drift_t > 0.0 and absf(steer) > 0.3 and vf > DRIFT_MIN_V:
		_start_drift(1 if steer > 0.0 else -1)
	if drift_dir != 0:
		if not in_drift or vf < DRIFT_MIN_V * 0.8 or not ctrl:
			_end_drift(ctrl and in_drift == false)
	# --- Lenken
	var turn_rate := float(st["turn"])
	var vabs := absf(vf)
	var low := clampf(vabs / 5.0, 0.0, 1.0)
	var hi := 1.12 - 0.32 * clampf(vabs / maxf(vmax, 1.0), 0.0, 1.3)
	var target_w := 0.0
	if drift_dir != 0:
		var rel := steer * drift_dir
		target_w = drift_dir * turn_rate * float(st["drift"]) * clampf(0.68 + 0.42 * rel, 0.3, 1.2) * 1.05
		_drift_charge(rel, dt)
	else:
		target_w = steer * turn_rate * low * hi
		if vf < -0.5:
			target_w = -target_w
	if wet_t > 0.0:
		target_w *= 0.6
	if gravel_t > 0.0:
		target_w += sin(gravel_t * 31.0 + id) * 0.25
	if bullet_t > 0.0 or tow_t > 0.0:
		target_w = yaw_rate
	yaw_rate = lerpf(yaw_rate, target_w, clampf(dt * 12.0, 0.0, 1.0))
	if absf(yaw_rate) > 1e-5:
		fwd = fwd.rotated(n, -yaw_rate * dt).normalized()
		r = fwd.cross(n).normalized()
	# Geschwindigkeit im neuen Rahmen
	vf = vel.dot(fwd)
	vl = vel.dot(r)
	# --- Antrieb
	var top := top_speed()
	var offroad := not hit.road and hit.ok
	var ignores_off := boost_t > 0.0 or star_t > 0.0 or mega_t > 0.0 or bullet_t > 0.0 or tow_t > 0.0 or cloud_t > 0.0
	if offroad and not ignores_off:
		top *= float(st["offroad"])
	var accel := float(st["accel"])
	if boost_t > 0.0:
		var bt := top * boost_mult
		if vf < bt:
			vf = minf(bt, vf + (42.0 + accel) * dt)
		top = bt
	elif stall_t > 0.0:
		vf = move_toward(vf, 0.0, 4.0 * dt)
	elif in_gas and ctrl:
		if vf < 0.0:
			vf += 30.0 * dt
		elif vf < top:
			var x := vf / top
			vf = minf(top, vf + accel * maxf(0.06, 1.0 - x * x) * dt)
	elif in_brake and ctrl:
		if vf > 0.5:
			vf -= 24.0 * dt
		else:
			vf = maxf(-top * 0.35, vf - 9.0 * dt)
	else:
		vf = move_toward(vf, 0.0, 4.5 * dt)
	if vf > top:
		var dec := 20.0 if (offroad and not ignores_off) else 7.0
		vf = maxf(top, vf - dec * dt)
	if state != St.NONE:
		vf = move_toward(vf, 0.0, (34.0 if state == St.TUMBLE else 22.0) * dt)
	# Steigung: bergauf langsamer, bergab schneller
	vf -= world.gravity * fwd.y * 0.45 * dt
	# --- Haftung quer
	var grip := 16.0
	if drift_dir != 0:
		grip = 7.0
	if wet_t > 0.0:
		grip = 2.4
	if frozen or state == St.FREEZE:
		grip = 0.6
	vl *= exp(-grip * dt)
	vel = fwd * vf + r * vl
	speed = vf
	# Schräglage der Grafik beim Driften
	var target_vy := 0.0
	if drift_dir != 0:
		target_vy = -drift_dir * deg_to_rad(24.0 + 8.0 * absf(steer))
	visual_yaw = lerpf(visual_yaw, target_vy, clampf(dt * 8.0, 0.0, 1.0))


func _start_drift(dir: int) -> void:
	drift_dir = dir
	drift_t = 0.0
	drift_zone = 1
	drift_changes = 0
	sparks = 0
	if spark_primed_t > 0.0:
		sparks = 2
		spark_primed_t = 0.0
	events.append("drift_start")


## Mini-Turbo wie in der DS-Fassung: Funken entstehen nur durch Gegenlenken (in die Kurve ↔ gegen die
## Kurve). Nach 2 Wechseln blau, nach 4 rot; Loslassen bei Rot gibt den Mini-Turbo.
func _drift_charge(rel: float, dt: float) -> void:
	drift_t += dt
	var zone := drift_zone
	if rel > 0.35:
		zone = 1
	elif rel < -0.2:
		zone = -1
	if zone != drift_zone:
		drift_zone = zone
		drift_changes += 1
		var old := sparks
		if drift_changes >= 4:
			sparks = 2
		elif drift_changes >= 2:
			sparks = maxi(sparks, 1)
		if sparks != old:
			events.append("spark_%d" % sparks)


func _end_drift(release: bool) -> void:
	if release and sparks >= 2:
		give_boost("mt", MT_TIME * float(st["mt"]), 1.2)
	drift_dir = 0
	drift_changes = 0
	sparks = 0
	events.append("drift_end")


## Funkenstein: aktueller Drift sofort rot, sonst der nächste.
func prime_sparks() -> void:
	if drift_dir != 0:
		sparks = 2
		drift_changes = maxi(drift_changes, 4)
		events.append("spark_2")
	else:
		spark_primed_t = 10.0


# --- In der Luft ---------------------------------------------------------------------------------

func _fly(dt: float, world: SKWorld) -> void:
	air_t += dt
	var g := world.gravity
	if world.is_low_gravity(hint_path, hit.s):
		g *= 0.45
	if feather_t > 0.0:
		feather_t = maxf(0.0, feather_t - dt)
		g *= 0.6
	vel += Vector3.DOWN * g * dt
	# etwas Lenken in der Luft (wie in Kartspielen üblich)
	if controllable():
		var w := in_steer * float(st["turn"]) * 0.55
		if drift_dir != 0:
			w = drift_dir * float(st["turn"]) * 0.6
		fwd = fwd.rotated(Vector3.UP, -w * dt).normalized()
		var hv := Vector3(vel.x, 0.0, vel.z)
		var hspeed := hv.length()
		var fh := Vector3(fwd.x, 0.0, fwd.z).normalized()
		if hspeed > 1.0 and fh.length_squared() > 0.5:
			var nh := hv.normalized().lerp(fh, clampf(dt * 2.5, 0.0, 1.0)).normalized() * hspeed
			vel.x = nh.x
			vel.z = nh.z
	# Hüpfer: Driftrichtung schon in der Luft wählen
	if hopping and in_drift and drift_dir == 0 and absf(in_steer) > 0.3 and vel.dot(fwd) > DRIFT_MIN_V and controllable():
		_start_drift(1 if in_steer > 0.0 else -1)
	up = up.lerp(Vector3.UP, clampf(dt * 2.0, 0.0, 1.0)).normalized()
	if state == St.NONE:
		var t := 0.0
		if drift_dir != 0:
			t = -drift_dir * deg_to_rad(24.0)
		visual_yaw = lerpf(visual_yaw, t, clampf(dt * 8.0, 0.0, 1.0))


# --- Boden finden, landen, Banden ----------------------------------------------------------------

func _resolve_ground(dt: float, world: SKWorld) -> void:
	var found := world.query(pos, hint_path, hint_k, hit)
	if found:
		hint_path = hit.path
		hint_k = hit.k
		var vn := vel.dot(hit.n)
		if on_ground:
			if hit.h < 0.6 and hit.h > -2.0 and vn < 2.2:
				_snap()
				return
			# Boden fällt weg (Rampe, Kuppe) → in die Luft
			on_ground = false
			air_t = 0.0
			return
		# in der Luft: landen?
		if hit.h <= 0.05:
			_land(vn)
			return
		fall_t = 0.0
		return
	# kein Boden unter uns
	if hit.h < 1000.0:
		var p := world.paths[hit.path]
		var outside := absf(hit.d) > hit.edge
		if outside and hit.wall != 0:
			_wall(world, p)
			return
	if on_ground:
		on_ground = false
		air_t = 0.0
	fall_t += dt
	var deep := pos.y < world.fall_y
	if not deep and hit.h < 1000.0:
		# unter der Fahrbahnhöhe der nächsten Stelle → abgestürzt
		deep = hit.h < -6.0
	if deep or fall_t > 2.2:
		start_respawn(world)


func _snap() -> void:
	pos -= hit.n * hit.h
	var vn := vel.dot(hit.n)
	vel -= hit.n * vn
	on_ground = true
	fall_t = 0.0
	_surface_boosts()


## Turbofelder und Turbo-Schanzen geben beim Auffahren einmal Schub (Schanze: genug Tempo für die Lücke
## dahinter, auch in 50 ccm).
func _surface_boosts() -> void:
	if hit.boost and not _pad_was:
		give_boost("pad", 1.05, 1.32)
	if hit.ramp and not _ramp_was:
		give_boost("ramp", 0.9, 1.32)
	_pad_was = hit.boost
	_ramp_was = hit.ramp


func _land(vn: float) -> void:
	pos -= hit.n * hit.h
	vel -= hit.n * vn
	on_ground = true
	var was_hop := hopping
	hopping = false
	fall_t = 0.0
	if air_t > 0.35 or vn < -8.0:
		events.append("land")
	air_t = 0.0
	# Hüpfer gelandet: Drift beginnt, wenn gelenkt wird
	if was_hop and in_drift and drift_dir == 0 and absf(in_steer) > 0.3 and vel.dot(fwd) > DRIFT_MIN_V and controllable():
		_start_drift(1 if in_steer > 0.0 else -1)
	_surface_boosts()


func _wall(world: SKWorld, p: SKPath) -> void:
	var side := hit.side
	var lim := hit.edge - WALL_R
	var over := absf(hit.d) - lim
	if over > 0.0:
		pos -= hit.r * side * over
	var wn := -hit.r * side
	wn.y = 0.0
	wn = wn.normalized()
	var vin := vel.dot(wn)
	if vin < 0.0:
		var sp := vel.length()
		var impact := clampf(-vin / maxf(sp, 0.1), 0.0, 1.0)
		vel -= wn * vin * 1.35
		vel *= 1.0 - 0.45 * impact
		if impact > 0.35:
			events.append("wall")
			if drift_dir != 0 and impact > 0.6:
				_end_drift(false)
		# Fahrtrichtung von der Bande weg drehen
		var fd := fwd.dot(wn)
		if fd < 0.0:
			fwd = (fwd - wn * fd * 1.1).normalized()
	# danach Boden wieder suchen
	if world.query(pos, hint_path, hint_k, hit):
		hint_path = hit.path
		hint_k = hit.k
		if on_ground and hit.h < 0.8 and hit.h > -2.0:
			_snap()


func _track_safe(world: SKWorld) -> void:
	if not on_ground or not hit.ok or respawn_t > 0.0:
		return
	var p := world.paths[hit.path]
	var k := int(p._at(hit.s).x)
	if p.no_floor[k] != 0:
		return
	safe_path = hit.path
	safe_s = hit.s
	safe_d = clampf(hit.d, -p.hw_at(hit.s) * 0.6, p.hw_at(hit.s) * 0.6)
	safe_ok = true


# --- Bergung -------------------------------------------------------------------------------------

func start_respawn(world: SKWorld) -> void:
	if respawn_t > 0.0:
		return
	respawn_t = RESPAWN_TIME
	splash = pos.y < world.fall_y + 25.0
	events.append("fall")
	coins = maxi(0, coins - 2)
	_end_drift(false)
	state = St.NONE
	visual_spin = 0.0
	visual_flip = 0.0
	# Ziel: letzte sichere Stelle; liegt kurz davor eine Lücke, hinter die Lücke
	var p := world.paths[safe_path]
	var s := safe_s
	var gap_end := -1.0
	var k0 := int(s / p.step)
	for o in range(0, 70):
		var k := p._idx(k0 + o)
		if p.no_floor[k] != 0:
			var e := k
			while p.no_floor[p._idx(e + 1)] != 0 and e - k0 < 200:
				e += 1
			gap_end = (e + 1) * p.step
			break
	if gap_end > 0.0:
		s = p.wrap_s(gap_end + 10.0)
	respawn_path = safe_path
	respawn_pos = p.point(s, safe_d * 0.5)
	respawn_fwd = p.tan_at(s)
	respawn_k = int(p.wrap_s(s) / p.step)
	vel = Vector3.ZERO


func _respawn_step(dt: float, world: SKWorld) -> void:
	respawn_t -= dt
	var lift := clampf((respawn_t - 0.2) / 1.4, 0.0, 1.0)
	if respawn_t > 1.6:
		# noch beim Absturzort (fällt weiter, Drohne kommt)
		vel += Vector3.DOWN * world.gravity * 0.5 * dt
		vel *= 0.96
		pos += vel * dt
		return
	pos = respawn_pos + Vector3.UP * (3.0 * lift)
	fwd = respawn_fwd
	up = world.paths[respawn_path].up_at(respawn_k * world.paths[respawn_path].step)
	vel = Vector3.ZERO
	if respawn_t <= 0.0:
		respawn_t = 0.0
		pos = respawn_pos
		hint_path = respawn_path
		hint_k = respawn_k
		world.query(pos, hint_path, hint_k, hit)
		on_ground = true
		invul_t = 1.2
		fall_t = 0.0
		events.append("respawn_done")


## Für die Grafik: ist das Kart gerade in der Bergung „am Haken“?
func in_respawn_lift() -> bool:
	return respawn_t > 0.0 and respawn_t <= 1.6


# --- Treffer ---------------------------------------------------------------------------------------

## Trifft das Kart mit einer Wirkung. Rückgabe: true, wenn es wirkt. Während einer Wirkung und kurz danach
## wirkt nichts Neues (sonst träfe z. B. dasselbe Schaf in jedem Takt erneut).
func apply_hit(kind: int, strength := 1.0) -> bool:
	if invincible() or invul_t > 0.0 or respawn_t > 0.0 or state != St.NONE:
		return false
	_end_drift(false)
	state = kind
	state_t = 0.0
	match kind:
		St.SPIN:
			state_len = 0.95
			events.append("spin")
		St.TUMBLE:
			state_len = 1.15
			vel += up * 4.0
			on_ground = false
			events.append("tumble")
		St.LAUNCH:
			state_len = 1.7
			vel = Vector3(vel.x * 0.2, 9.5 * strength, vel.z * 0.2)
			on_ground = false
			events.append("launch")
		St.FLAT:
			state_len = 1.4
			squish_t = 1.4
			events.append("flat")
		St.FREEZE:
			state_len = 1.25
			frozen = true
			events.append("freeze")
	coins = maxi(0, coins - (3 if kind != St.SPIN else 2))
	return true


func _state_step(dt: float) -> void:
	state_t += dt
	var f := state_t / maxf(state_len, 0.01)
	match state:
		St.SPIN:
			visual_spin = f * TAU * 2.0
		St.TUMBLE:
			visual_flip = f * TAU
		St.LAUNCH:
			visual_spin = f * TAU * 1.5
			visual_flip = sin(f * PI) * 0.6
	if state_t >= state_len:
		state = St.NONE
		visual_spin = 0.0
		visual_flip = 0.0
		frozen = false
		invul_t = maxf(invul_t, 0.9)
