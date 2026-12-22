class_name SLTasks
extends RefCounted
## Aufgaben der Schlidderinsel im Betrieb: Startmarker, Driftzonen, Torläufe, Serienziele, Schliddersteine und
## Garagen. Ohne Grafik; meldet Ereignisse in einer Liste. Aufgabendaten siehe SLIsland.tasks().

const START_R := 5.5

var w: SLWorld
var data := {}
var save: SLSave
var current := {}            ## laufende Aufgabe oder {}
var kind := ""               ## „zone“, „tor“, „serie“
var points := 0.0
var zmult := 1.0             ## eigener Multiplikator der Zone
var gate_i := 0
var hits := 0
var time := 0.0
var progress := 0.0          ## Fortschritt eines Serienziels
var events: Array = []
var garage_here := ""        ## Kennung der Garage, in deren Einfahrt der Wagen steht
var _prev := Vector3.ZERO
var _steps := 0
var _zt := 0.0
var _hint := -1
var _cool := 0.0
var _armed := {}             ## Marker erst wieder auslösen, wenn man sie verlassen hat
var _angle_t := 0.0
var _idle := 0.0
var _switch0 := 0


func setup(world: SLWorld, p_save: SLSave) -> void:
	w = world
	save = p_save
	data = SLIsland.tasks(w)


func all() -> Array:
	return data["zonen"] + data["tore"] + data["serien"]


static func kind_of(id: String) -> String:
	return id.get_slice("_", 0)


func step(dt: float, car: SLCar, score: SLScore, score_events: Array) -> void:
	var p := car.pos
	_cool = maxf(0.0, _cool - dt)
	# Steine
	for s: Dictionary in data["steine"]:
		if save.steine.has(s["id"]):
			continue
		var q: Vector3 = s["p"]
		if absf(q.x - p.x) < 3.0 and absf(q.z - p.z) < 3.0 and absf(q.y - p.y) < 3.0:
			save.steine[s["id"]] = true
			events.append({"type": "stein", "id": s["id"], "p": q, "zahl": save.steine.size()})
	# Garagen
	garage_here = ""
	for g: Dictionary in SLIsland.GARAGES:
		var q: Vector2 = g["p"]
		if Vector2(p.x - q.x, p.z - q.y).length() < 9.0:
			garage_here = g["id"]
			if not save.garagen.has(g["id"]):
				save.garagen[g["id"]] = true
				events.append({"type": "garage", "name": g["name"]})
	if current.is_empty():
		_look_for_start(p, score)
	else:
		time += dt
		match kind:
			"zone":
				_zone(dt, car, score, score_events)
			"tor":
				_gates(dt, car, score)
			"serie":
				_goal(dt, car, score, score_events)
	_prev = p


func _look_for_start(p: Vector3, score: SLScore) -> void:
	for t: Dictionary in all():
		var q: Vector3 = t["p"]
		var near := absf(q.x - p.x) < START_R and absf(q.z - p.z) < START_R and absf(q.y - p.y) < 4.0
		if not near:
			if _armed.has(t["id"]) and (absf(q.x - p.x) > START_R + 4.0 or absf(q.z - p.z) > START_R + 4.0):
				_armed.erase(t["id"])
		elif not _armed.has(t["id"]) and _cool <= 0.0:
			start(t, score)
			return


func start(t: Dictionary, score: SLScore) -> void:
	current = t
	kind = kind_of(t["id"])
	_armed[t["id"]] = true
	points = 0.0
	zmult = 1.0
	_steps = 0
	_zt = 0.0
	gate_i = 0
	hits = 0
	time = 0.0
	progress = 0.0
	_angle_t = 0.0
	_idle = 0.0
	_switch0 = score.switches if score.active else 0
	_hint = int(t["i0"]) if kind == "zone" else -1
	_prev = t["p"]
	events.append({"type": "start", "task": t})


## Startaufstellung für einen neuen Versuch: [Ort, Gierwinkel].
func start_pose() -> Array:
	if current.is_empty():
		return []
	if kind == "zone":
		var path: SLPath = current["path"]
		var i := maxi(0, int(current["i0"]) - 14)
		return [path.P[i], path.yaw(i)]
	var p: Vector3 = current["p"]
	var yaw := 0.0
	if kind == "tor":
		var g: Dictionary = current["gates"][0]
		var q: Vector3 = g["p"]
		if q.distance_to(p) > 12.0:
			yaw = atan2(-(q.x - p.x), -(q.z - p.z))
			return [p - Vector3(q.x - p.x, 0, q.z - p.z).normalized() * 6.0, yaw]
		return [p, float(g["yaw"])]
	return [p, yaw]


func cancel(why: String) -> void:
	if current.is_empty():
		return
	events.append({"type": "abbruch", "task": current, "grund": why})
	_stop()


func _stop() -> void:
	current = {}
	kind = ""
	_cool = 1.5


func _finish(level: int, pts: float) -> void:
	var t := current
	var better := save.submit_task(t["id"], level, pts)
	events.append({"type": "ziel", "task": t, "stufe": level, "punkte": pts, "neu": better})
	_stop()


static func level_for(t: Dictionary, v: float) -> int:
	var z: Array = t["ziele"]
	var l := 0
	for k in 3:
		if v >= float(z[k]):
			l = k + 1
	return l


func _zone(dt: float, car: SLCar, score: SLScore, ev: Array) -> void:
	for e: Dictionary in ev:
		if e["type"] == "verloren":
			cancel(str(e["grund"]))
			return
		if e["type"] == "wechsel":
			zmult = minf(SLScore.M_MAX, zmult + 0.5)
		elif e["type"] == "kontakt":
			zmult = maxf(1.0, zmult * 0.5)
	if score.drifting:
		_zt += dt
		if int(_zt / 2.0) > _steps:
			_steps += 1
			zmult = minf(SLScore.M_MAX, zmult + 0.1)
		points += 100.0 * SLScore.angle_factor(score.angle) * SLScore.speed_factor(car.kmh()) * zmult * dt
	var path: SLPath = current["path"]
	_hint = path.nearest(car.pos, _hint, 16)
	var d := Vector2(path.P[_hint].x - car.pos.x, path.P[_hint].z - car.pos.z).length()
	if d > 32.0 or _hint < int(current["i0"]) - 24:
		cancel("Zone verlassen")
		return
	if _hint >= int(current["i1"]):
		_finish(level_for(current, points), roundf(points))
		return
	_idle = _idle + dt if car.speed < 1.0 else 0.0
	if _idle > 12.0:
		cancel("Zeit")


## Durchfährt der Wagen das Tor? heck = das Heck muss im Drift zuerst zur Torlinie zeigen (großer Winkel).
func _gates(dt: float, car: SLCar, score: SLScore) -> void:
	var list: Array = current["gates"]
	var hit_i := -1
	for k in range(gate_i, mini(gate_i + 2, list.size())):
		var g: Dictionary = list[k]
		if _crosses(g, _prev, car.pos):
			hit_i = k
			break
	if hit_i >= 0:
		var g: Dictionary = list[hit_i]
		var ok := score.drifting and (not bool(g["heck"]) or score.angle >= 30.0)
		if ok:
			hits += 1
			points += 250.0 * score.mult
		events.append({"type": "tor", "ok": ok, "p": g["p"], "nr": hit_i + 1, "heck": g["heck"]})
		gate_i = hit_i + 1
		if gate_i >= list.size():
			_finish(level_for(current, hits), float(hits))
			return
	var next: Vector3 = list[gate_i]["p"]
	if next.distance_to(car.pos) > 150.0:
		cancel("Strecke verlassen")
		return
	_idle = _idle + dt if car.speed < 1.0 else 0.0
	if _idle > 12.0:
		cancel("Zeit")


const GATE_HALF := 4.2

static func _crosses(g: Dictionary, a: Vector3, b: Vector3) -> bool:
	var p: Vector3 = g["p"]
	if absf(p.x - b.x) > 8.0 or absf(p.z - b.z) > 8.0 or absf(p.y - b.y) > 4.0:
		return false
	var yaw: float = g["yaw"]
	var f := Vector2(-sin(yaw), -cos(yaw))
	var r := Vector2(-f.y, f.x)
	var qa := Vector2(a.x - p.x, a.z - p.z)
	var qb := Vector2(b.x - p.x, b.z - p.z)
	return qa.dot(f) * qb.dot(f) <= 0.0 and qa != qb and absf(qb.dot(r)) < GATE_HALF


func _goal(dt: float, car: SLCar, score: SLScore, ev: Array) -> void:
	var t := current
	var area := str(t["gebiet"])
	var here := area == "" or SLIsland.area_name(car.pos) == area
	var goal := float(t["wert"])
	for e: Dictionary in ev:
		if e["type"] == "verloren":
			cancel(str(e["grund"]))
			return
	var v := 0.0
	match str(t["art"]):
		"zeit":
			v = score.series_time if score.active else 0.0
		"mult":
			v = score.mult if score.active else 0.0
		"punkte":
			if here and score.active:
				points += score.gained
			v = points if score.active else 0.0
		"wechsel":
			for e: Dictionary in ev:
				if e["type"] == "wechsel" and here:
					hits += 1
			if not score.active:
				hits = 0
			v = hits
		"winkel":
			_angle_t = _angle_t + dt if score.drifting and score.angle >= goal else 0.0
			v = goal * minf(_angle_t / 2.0, 1.0)
		"tempo":
			v = car.kmh() if score.drifting else 0.0
		"einzel":
			v = score.drift_time if score.drifting else 0.0
	progress = v
	if v >= goal:
		_finish(3, v)
		return
	for e: Dictionary in ev:
		if e["type"] == "gut" and str(t["art"]) != "tempo":
			points = 0.0
			hits = 0
	var p: Vector3 = t["p"]
	if time > 240.0 or (not here and area != "" and time > 40.0 and p.distance_to(car.pos) > 320.0):
		cancel("Zeit")


func take_events() -> Array:
	var e := events
	events = []
	return e
