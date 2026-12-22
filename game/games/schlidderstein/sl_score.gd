class_name SLScore
extends RefCounted
## Drift-Wertung: Drifts sammeln offene Punkte einer Serie, der Multiplikator wächst mit der Driftzeit und bei
## Richtungswechseln. Nach 4 s ohne Drift wird gutgeschrieben, ein Wandtreffer, Dreher, Zurücksetzen oder (auf
## Strecken) das Verlassen der Fahrbahn verwirft die Serie. Ohne Grafik; meldet Ereignisse in einer Liste.

const MIN_ANGLE := 12.0
const MAX_ANGLE := 110.0
const MIN_KMH := 30.0
const PAUSE_MAX := 4.0
const SWITCH_MAX := 1.0
const M_MAX := 10.0
const HARD_HIT := 15.0 / 3.6

var active := false          ## Serie läuft
var drifting := false
var open_points := 0.0
var mult := 1.0
var pause := 0.0             ## Zeit seit dem letzten Drift
var series_time := 0.0
var drift_time := 0.0        ## Dauer des laufenden Drifts
var drift_points := 0.0
var drift_total := 0.0       ## Driftzeit der Serie (für +0,1 je 2 s)
var angle := 0.0
var side := 0                ## Seite des laufenden/letzten Drifts
var switches := 0
var peak_mult := 1.0
var gained := 0.0            ## Punkte dieses Takts (für Zonen)
var best_drift := 0.0        ## höchster Einzeldrift der Serie
var events: Array = []
var _steps := 0
var _off_t := 0.0
var _soft_cool := 0.0


static func angle_factor(deg: float) -> float:
	if deg < 12.0:
		return 0.0
	if deg < 30.0:
		return remap(deg, 12.0, 30.0, 0.3, 1.0)
	if deg < 45.0:
		return remap(deg, 30.0, 45.0, 1.0, 1.4)
	if deg < 60.0:
		return remap(deg, 45.0, 60.0, 1.4, 1.6)
	if deg <= 90.0:
		return 1.6
	return remap(minf(deg, 110.0), 90.0, 110.0, 1.6, 1.0)


static func speed_factor(kmh: float) -> float:
	return minf(kmh / 80.0, 2.0)


## Ein Takt. beta in Grad (mit Vorzeichen), contacts = Räder am Boden, off_track = alle Räder neben der Bahn.
func step(dt: float, beta: float, kmh: float, contacts: int, air: float, backwards: bool, off_track := false) -> void:
	gained = 0.0
	angle = absf(beta)
	_soft_cool = maxf(0.0, _soft_cool - dt)
	if active and ((angle > MAX_ANGLE and kmh > 5.0) or (backwards and kmh > 5.0)):
		lose("Dreher")
		return
	if active and off_track:
		_off_t += dt
		if _off_t > 1.0:
			lose("Fahrbahn verlassen")
			return
	else:
		_off_t = 0.0
	var ok := angle >= MIN_ANGLE and angle <= MAX_ANGLE and kmh >= MIN_KMH and (contacts >= 2 or (drifting and air < 1.0)) and not off_track
	if ok:
		var s := 1 if beta > 0.0 else -1
		if not active:
			_begin()
		if not drifting:
			drifting = true
			drift_time = 0.0
			drift_points = 0.0
			if side == 0:
				events.append({"type": "drift"})
		if side != 0 and s != side and pause <= SWITCH_MAX:
			mult = minf(M_MAX, mult + 0.5)
			switches += 1
			events.append({"type": "wechsel"})
			drift_time = 0.0
			drift_points = 0.0
		side = s
		pause = 0.0
		drift_time += dt
		drift_total += dt
		var n := int(drift_total / 2.0)
		if n > _steps:
			_steps = n
			var m0 := int(mult)
			mult = minf(M_MAX, mult + 0.1)
			if int(mult + 0.001) > m0:
				events.append({"type": "stufe", "mult": mult})
		peak_mult = maxf(peak_mult, mult)
		gained = 100.0 * angle_factor(angle) * speed_factor(kmh) * mult * dt
		open_points += gained
		drift_points += gained
		best_drift = maxf(best_drift, drift_points)
	else:
		drifting = false
	if active:
		series_time += dt
		if not ok:
			pause += dt
			if pause >= PAUSE_MAX:
				_bank()


func _begin() -> void:
	active = true
	open_points = 0.0
	mult = 1.0
	peak_mult = 1.0
	pause = 0.0
	series_time = 0.0
	drift_total = 0.0
	drift_time = 0.0
	drift_points = 0.0
	best_drift = 0.0
	switches = 0
	side = 0
	_steps = 0
	_off_t = 0.0


func _bank() -> void:
	var p := roundf(open_points)
	events.append({"type": "gut", "punkte": p, "zeit": series_time, "mult": peak_mult, "drift": roundf(best_drift)})
	_end()


func lose(why: String) -> void:
	if not active:
		return
	events.append({"type": "verloren", "grund": why, "punkte": roundf(open_points)})
	_end()


func _end() -> void:
	active = false
	drifting = false
	open_points = 0.0
	mult = 1.0
	pause = 0.0
	side = 0


## Berührung mit Geschwindigkeitsänderung dv (m/s): hart = Serie weg, leicht = Multiplikator halbiert.
func hit(dv: float) -> void:
	if not active:
		return
	if dv > HARD_HIT:
		lose("Wand")
	elif _soft_cool <= 0.0:
		_soft_cool = 0.8
		mult = maxf(1.0, mult * 0.5)
		events.append({"type": "kontakt"})


func time_left() -> float:
	return clampf(PAUSE_MAX - pause, 0.0, PAUSE_MAX) if active else 0.0


func take_events() -> Array:
	var e := events
	events = []
	return e
