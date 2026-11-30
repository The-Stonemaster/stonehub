class_name CSBot
extends RefCounted
## Bot für CS:NO. Wahrnehmung (Sichtfeld, Wände, Rauch, Blendung, Gehör, Wissen des Teams),
## Entscheidungen (Kaufen, Route, Halten, Kampf, Legen, Entschärfen, Retten) und Ausführung
## (Laufen entlang der Navigation, Zielen mit Reaktionszeit, Drehtempo und Zielfehler, Feuerstöße,
## Rückstoßausgleich, Granaten mit vorausberechneter Flugbahn).
## Die Schwierigkeit verändert nur Fähigkeiten (Reaktion, Zielen, Taktik), nie die Regeln.

## Schwierigkeitsstufen (wie übliche Bot-Stufen in Taktik-Shootern)
const LEVELS := [
	{"name": "Leicht", "reaction": 0.72, "turn": 3.6, "aim_err": 6.0, "settle": 0.95, "tremor": 0.55,
		"head": 0.04, "comp": 0.2, "tol": 2.6, "stop": 0.25, "strafe": 0.0, "nades": 0.0, "hear": 0.55,
		"burst_far": 3, "pistol_rate": 0.42, "walk": 0.0, "patience": 0.2},
	{"name": "Normal", "reaction": 0.46, "turn": 5.5, "aim_err": 4.0, "settle": 0.6, "tremor": 0.35,
		"head": 0.14, "comp": 0.55, "tol": 1.9, "stop": 0.65, "strafe": 0.25, "nades": 0.45, "hear": 0.8,
		"burst_far": 2, "pistol_rate": 0.3, "walk": 0.3, "patience": 0.5},
	{"name": "Schwer", "reaction": 0.3, "turn": 8.0, "aim_err": 2.6, "settle": 0.38, "tremor": 0.22,
		"head": 0.28, "comp": 0.78, "tol": 1.35, "stop": 0.95, "strafe": 0.6, "nades": 0.85, "hear": 1.0,
		"burst_far": 2, "pistol_rate": 0.24, "walk": 0.6, "patience": 0.8},
	{"name": "Experte", "reaction": 0.19, "turn": 12.0, "aim_err": 1.6, "settle": 0.24, "tremor": 0.12,
		"head": 0.46, "comp": 0.92, "tol": 1.0, "stop": 1.0, "strafe": 0.85, "nades": 1.0, "hear": 1.2,
		"burst_far": 1, "pistol_rate": 0.19, "walk": 0.85, "patience": 1.0},
]

const ROUTES := {
	"gasse": ["t_ost", "gasse_s", "gasse_hof", "gassentor", "gasse_m", "gasse_n", "ecke", "site_ost"],
	"tunnel": ["t_west", "tunnel_s", "tunnel_k", "tunnel_n", "hof", "treppe_u", "treppe_o"],
	"mitte": ["t_ost", "gasse_s", "gasse_hof", "gassentor", "gasse_m", "mitte_o", "mitte_tuer", "mitte_w", "hof", "treppe_u", "treppe_o"],
}
## Sammelpunkt je Route (dort warten die T kurz aufeinander und werfen Granaten)
const STAGING := {"gasse": "gasse_n", "tunnel": "treppe_u", "mitte": "treppe_u"}
## Ausgangsposition je Route: dort warten die T zu Beginn (Standard-Aufstellung), bis angegriffen wird
const DEFAULT_SPOT := {"gasse": "gasse_hof", "tunnel": "tunnel_k", "mitte": "gasse_hof"}
## Granaten vor dem Angriff: [Granate, Ziel (x, y, z)]
const EXECUTE_NADES := {
	"gasse": [["rauch", Vector3(39.5, 1.2, 11.5)], ["blend", Vector3(42.5, 3.4, 16.5)], ["he", Vector3(46.5, 1.2, 10.5)]],
	"tunnel": [["rauch", Vector3(25.0, 1.2, 20.5)], ["blend", Vector3(20.0, 3.6, 24.5)], ["he", Vector3(24.5, 1.2, 22.5)]],
	"mitte": [["rauch", Vector3(25.0, 1.2, 20.5)], ["blend", Vector3(20.0, 3.6, 24.5)], ["he", Vector3(24.5, 1.2, 22.5)]],
}
const CT_ROLES := ["hold_ecke", "hold_gasse", "hold_treppe", "hold_hof", "hold_site", "hold_bogen"]
const PLANT_SPOTS := ["plant_1", "plant_2", "plant_3"]
const POSTPLANT := ["pp_kisten", "pp_ecke", "pp_treppe", "pp_mitte"]
## Zonen → Halteposten der CT, auf die man bei Gegnern dort dreht
const ROTATE := {"Gasse": "hold_gasse", "Rampe": "hold_gasse", "Ecke": "hold_gasse", "Hof": "hold_treppe",
	"Tunnel": "hold_treppe", "Treppe": "hold_treppe", "Mitte": "hold_treppe"}

var me: CSAgent
var m: CSMatch
var level := 1
var L: Dictionary
var rng := RandomNumberGenerator.new()

var mode := "idle"
var route_name := ""
var route: Array = []
var route_i := 0
var goal := Vector3.INF
var goal_key := ""
var goal_look := Vector3.INF
var path := PackedVector3Array()
var path_i := 0
var repath_t := 0.0
var stuck_t := 0.0
var stuck_pos := Vector3.ZERO
var wait_t := 0.0
var role := ""

var target: CSAgent
var target_point := Vector3.INF
var target_visible := false
var reaction_left := 0.0
var lost_t := 0.0
var aim_err := Vector2.ZERO        ## Zielfehler (Bogenmaß)
var seen := {}                     ## Gegner-Index → Zeitpunkt zuletzt gesehen
var heard_pos := Vector3.INF
var heard_t := -10.0
var burst_left := 0
var burst_pause := 0.0
var strafe_t := 0.0
var strafe_dir := 1.0
var tap_wait := 0.0
var fire_hold := false
var think_t := 0.0
var buy_t := 0.0
var bought := false
var nade_plan: Array = []          ## [Granate, Ziel]
var nade_aim := Vector2.INF        ## yaw, pitch für den Wurf
var nade_short := false
var nade_t := 0.0
var nade_count := 0
var stop_t := 0.0
var stop_now := true
var strafe_on := false
var aim_head := false
var head_t := 0.0
var look_scan_t := 0.0
var look_offset := 0.0
var _last_sound_time := 0.0
var passive := false               ## Tests: Bot tut nichts
var near_goal_t := 0.0


func setup(agent: CSAgent, mt: CSMatch, lvl: int) -> void:
	me = agent
	m = mt
	level = clampi(lvl, 0, LEVELS.size() - 1)
	L = LEVELS[level]
	rng.seed = agent.rng.seed * 7 + 13


# --- Runde ----------------------------------------------------------------------------------

func on_round_start() -> void:
	mode = "buy"
	target = null
	target_visible = false
	seen.clear()
	heard_pos = Vector3.INF
	path = PackedVector3Array()
	goal = Vector3.INF
	goal_key = ""
	route = []
	route_i = 0
	wait_t = 0.0
	bought = false
	buy_t = rng.randf_range(0.3, 2.2)
	nade_plan = []
	nade_aim = Vector2.INF
	think_t = rng.randf() * 0.1
	role = ""
	fire_hold = false
	me.clear_inputs()


## Pläne gelten für die ganze Seite (in m.team_plan gemerkt).
func _plan() -> Dictionary:
	var key := me.team
	if not m.team_plans.has(key):
		var p := {}
		if me.team == CSTeam.T:
			var r := rng.randf()
			if r < 0.36:
				p["main"] = "gasse"
			elif r < 0.72:
				p["main"] = "tunnel"
			else:
				p["main"] = "mitte"
			p["split"] = rng.randf() < 0.3
			p["arrived"] = {}
			p["go"] = false
			p["go_time"] = -1.0
			# wann von der Ausgangsposition aus angegriffen wird (Rundenzeit)
			p["exec_time"] = rng.randf_range(10.0, 26.0) if rng.randf() < 0.8 else 0.0
		else:
			var setups := [["hold_ecke", "hold_treppe", "hold_site"], ["hold_gasse", "hold_treppe", "hold_site"],
				["hold_ecke", "hold_bogen", "hold_site"], ["hold_gasse", "hold_bogen", "hold_treppe"],
				["hold_ecke", "hold_hof", "hold_site"]]
			p["roles"] = setups[rng.randi() % setups.size()]
			p["taken"] = {}
		m.team_plans[key] = p
	return m.team_plans[key]


# --- Hauptschleife ----------------------------------------------------------------------------

func think(dt: float) -> void:
	if not me.alive or passive:
		return
	me.clear_inputs()
	if m.phase == CSMatch.Phase.FREEZE:
		_buy(dt)
		return
	if m.phase == CSMatch.Phase.ROUND_END or m.phase == CSMatch.Phase.MATCH_END:
		_idle_look(dt)
		return
	think_t -= dt
	if think_t <= 0.0:
		think_t = 0.1
		_perceive()
		_decide()
	_act(dt)


# --- Kaufen ---------------------------------------------------------------------------------

func _buy(dt: float) -> void:
	if bought:
		return
	buy_t -= dt
	if buy_t > 0.0:
		return
	bought = true
	var t := me.team
	var rifle := "wolf" if t == CSTeam.T else "luchs"
	var pistol_round := m.history.size() == 0 or m.history.size() == CSMatch.HALF
	var avg := 0.0
	for a in m.team_agents(t):
		avg += a.money
	avg /= 3.0
	var last_round := m.is_last_round_of_half()
	var mid_pistol := "hornisse" if t == CSTeam.T else "otter"
	if pistol_round:
		var r := rng.randf()
		if r < 0.45:
			_try_buy("weste")
		elif r < 0.75:
			_try_buy("kobra" if rng.randf() < 0.5 else mid_pistol)
			_try_buy("blend")
		else:
			_try_buy("blend")
			_try_buy("he" if t == CSTeam.T else "kit")
			_try_buy("blend")
		return
	var full := int(CSWeapons.get_def(rifle)["price"]) + 1000
	if me.primary != "" and CSWeapons.weapon_class(me.primary) in ["rifle", "mg", "sniper"]:
		# hat schon ein Gewehr (überlebt): nur Ausrüstung
		_try_buy("helm")
		_buy_nades()
		if t == CSTeam.CT:
			_try_buy("kit")
		return
	var awp_taken := false
	for a in m.team_agents(t):
		if a != me and CSWeapons.weapon_class(a.primary) == "sniper":
			awp_taken = true
	if me.money >= full or (last_round and me.money >= 2700):
		_try_buy(_pick_primary(rifle, awp_taken))
		if me.primary == "":
			_try_buy(_pick_cheap(["smg"]))
		_try_buy("helm")
		if me.armor <= 0.0:
			_try_buy("weste")
		_buy_nades()
		if t == CSTeam.CT:
			_try_buy("kit")
	elif avg >= 2600 or last_round or me.money >= 2600:
		# halber Kauf: MP oder Schrotflinte, manchmal ein günstiges Gewehr
		var cheap_rifle: String = CSWeapons.class_items("rifle", t)[0]
		if me.money >= int(CSWeapons.get_def(cheap_rifle)["price"]) + 650 and rng.randf() < 0.35:
			_try_buy(cheap_rifle)
		else:
			_try_buy(_pick_cheap(["smg", "smg", "shotgun"]))
		_try_buy("weste")
		_try_buy("blend")
	else:
		# sparen (Eco) – höchstens eine bessere Pistole
		if me.money >= 1600 and rng.randf() < 0.4:
			_try_buy("kobra" if rng.randf() < 0.6 else mid_pistol)


## Hauptwaffe beim vollen Kauf: meist das Standardgewehr der Seite, manchmal das teure oder günstige,
## ein Scharfschützengewehr (wenn im Team noch keins ist) oder ein Maschinengewehr – nur wenn danach
## noch Geld für Helm und Granaten bleibt.
func _pick_primary(rifle: String, awp_taken: bool) -> String:
	var t := me.team
	var budget := me.money - 1000
	var r := rng.randf()
	if not awp_taken and r < 0.3:
		var sn := "adler" if budget >= 4750 else ("sperber" if budget >= 1700 else "")
		if sn != "":
			return sn
	if r > 0.92:
		var mgs: Array = CSWeapons.class_items("mg", t).filter(func(id: String) -> bool:
			return int(CSWeapons.get_def(id)["price"]) <= budget)
		if not mgs.is_empty():
			return mgs[rng.randi() % mgs.size()]
	var rifles: Array = CSWeapons.class_items("rifle", t)   # nach Preis: günstig, Standard, teuer
	var best: String = rifles[rifles.size() - 1]
	if r > 0.7 and int(CSWeapons.get_def(best)["price"]) <= budget:
		return best
	if r < 0.45 or int(CSWeapons.get_def(rifle)["price"]) > me.money:
		var cheap: String = rifles[0]
		if r < 0.12 or int(CSWeapons.get_def(rifle)["price"]) > me.money:
			return cheap
	return rifle


## Günstige Hauptwaffe aus einer der Klassen (zufällig, nur was bezahlbar ist).
func _pick_cheap(classes: Array) -> String:
	var cls: String = classes[rng.randi() % classes.size()]
	var items: Array = CSWeapons.class_items(cls, me.team).filter(func(id: String) -> bool:
		return int(CSWeapons.get_def(id)["price"]) <= me.money)
	if items.is_empty():
		return ""
	return items[rng.randi() % items.size()]


func _buy_nades() -> void:
	var order := ["rauch", "blend", "he", "blend"]
	for id in order:
		if me.money >= 600 or (me.money >= 300 and id != "he"):
			_try_buy(id)


func _try_buy(id: String) -> bool:
	if id == "":
		return false
	return m.buy(me, id) == ""


# --- Wahrnehmung ----------------------------------------------------------------------------

func _perceive() -> void:
	var best: CSAgent = null
	var best_score := INF
	var best_pt := Vector3.INF
	var fov_cos := 0.34
	var eye := me.eye_pos()
	for o in m.agents:
		if o.team == me.team or not o.alive:
			continue
		var pt := m.visible_point(me, o, fov_cos)
		if pt == Vector3.INF:
			continue
		seen[o.index] = m.time
		m.report_enemy(me.team, o)
		var d := eye.distance_to(pt)
		var score := d * (1.0 + (1.0 - me.view_dir().dot((pt - eye).normalized())) * 2.0)
		if o == target:
			score *= 0.6  # beim Ziel bleiben
		if score < best_score:
			best_score = score
			best = o
			best_pt = pt
	if best != null:
		if best != target or not target_visible:
			# neues Ziel: Reaktionszeit (seitlich gesehen länger, schon bekannt kürzer)
			var to := (best_pt - eye).normalized()
			var side := clampf(1.0 - me.view_dir().dot(to), 0.0, 1.5)
			var react := float(L["reaction"]) * rng.randf_range(0.8, 1.3) * (1.0 + side * 1.2)
			var recently := best == target and m.time - lost_t < 1.5
			if recently:
				react *= 0.35
			if best != target:
				reaction_left = react
				aim_head = rng.randf() < float(L["head"])
				head_t = 1.5
				var e := deg_to_rad(float(L["aim_err"])) * rng.randf_range(0.6, 1.2)
				var a := rng.randf() * TAU
				aim_err = Vector2(cos(a), sin(a) * 0.6) * e
			elif not recently:
				reaction_left = react
		target = best
		target_point = best_pt
		target_visible = true
	else:
		if target_visible:
			lost_t = m.time
		target_visible = false
		if target != null and not target.alive:
			target = null
	# Gehör
	var hear := float(L["hear"])
	for s: Dictionary in m.sounds:
		if float(s["time"]) <= _last_sound_time:
			continue
		var a: CSAgent = s["agent"]
		if a != null and a.team == me.team:
			continue
		var r := float(s["radius"]) * hear
		var p: Vector3 = s["pos"]
		if p.distance_to(me.global_position) < r:
			heard_pos = p
			heard_t = m.time
			if a != null:
				m.report_enemy_pos(me.team, a, p)
	if not m.sounds.is_empty():
		_last_sound_time = float(m.sounds[m.sounds.size() - 1]["time"])


# --- Entscheidungen ---------------------------------------------------------------------------

func _decide() -> void:
	# Gegner im Blick → Kampf (außer beim Entschärfen in der letzten Sekunde)
	if target_visible and target != null and target.alive:
		if mode == "defuse" and me.defusing and m.bomb_t < me.defuse_time() - me.defuse_t + 0.6 and m.bomb_t > me.defuse_time() - me.defuse_t:
			pass  # weiter entschärfen, es reicht knapp
		elif mode == "plant" and me.planting and me.plant_t > CSAgent.PLANT_TIME - 0.7:
			pass
		else:
			if mode != "engage":
				_set_mode("engage")
			return
	if mode == "engage":
		# Ziel verloren: kurz zur letzten Position schauen, dann weiter wie vorher
		if m.time - lost_t > 1.6 or target == null or not target.alive:
			target = null
			_set_mode("auto")
	if mode == "engage":
		return
	if m.phase == CSMatch.Phase.PLANTED:
		_decide_planted()
		return
	if me.team == CSTeam.T:
		_decide_t()
	else:
		_decide_ct()


func _set_mode(nm: String) -> void:
	if nm == "auto":
		mode = "auto"
		goal_key = ""
		return
	mode = nm


func _decide_t() -> void:
	var plan := _plan()
	# Bombe liegt herum → der nächste T holt sie
	if m.bomb_state == "dropped" and _closest_t_to(m.bomb_pos) == me:
		_go_to_point(m.bomb_pos, "bomb")
		mode = "fetch"
		return
	if mode == "fetch":
		mode = "route"
		goal_key = ""
	if me.has_bomb:
		if m.map.in_plant_zone(me.global_position) or (route_i >= route.size() and not route.is_empty()):
			mode = "plant"
			if goal_key == "" or not goal_key.begins_with("plant"):
				_go_to(_best_plant_spot())
			return
	# Route wählen
	if route.is_empty():
		var main: String = plan["main"]
		route_name = main
		if plan["split"] and me.index % 2 == 1 and not me.has_bomb:
			route_name = "gasse" if main != "gasse" else "tunnel"
		route = ROUTES[route_name]
		route_i = 0
		mode = "route"
	if mode != "plant":
		mode = "route"
	# Nachzügler ohne Bombe am Platz: Positionen um den Platz halten
	if mode == "route":
		var staging: String = STAGING[route_name]
		if route_i < route.size():
			var key: String = route[route_i]
			if goal_key != key:
				_go_to(key)
			var last := route_i == route.size() - 1
			if _arrived(1.2 if last else 1.8):
				if key == staging and not plan["go"]:
					plan["arrived"][me.index] = true
					_staging_wait(plan)
					return
				# Ausgangsposition: bis zum Angriffszeitpunkt halten
				if key == DEFAULT_SPOT.get(route_name, "") and m.round_elapsed < float(plan["exec_time"]) \
						and m.round_time_left > 45.0:
					return
				route_i += 1
		else:
			# am Ende der Route: zum Platz (Träger legt, andere sichern)
			if not me.has_bomb:
				var pp: String = POSTPLANT[me.index % POSTPLANT.size()]
				if goal_key != pp:
					_go_to(pp)
				mode = "route"


## Am Sammelpunkt warten, bis alle da sind (höchstens einige Sekunden), dabei Granaten werfen.
func _staging_wait(plan: Dictionary) -> void:
	wait_t += 0.1
	var ts := 0
	var arrived := 0
	for a in m.team_agents(CSTeam.T):
		if a.alive and a.is_bot:
			ts += 1
			if plan["arrived"].has(a.index):
				arrived += 1
	var late := m.round_time_left < 40.0
	if (arrived >= ts and wait_t > 1.5) or wait_t > 7.0 or late:
		plan["go"] = true
		plan["go_time"] = m.time
	# Granaten vor dem Angriff
	if nade_plan.is_empty() and rng.randf() < float(L["nades"]):
		for n: Array in EXECUTE_NADES.get(route_name, []):
			if me.grenades.has(n[0]) and not plan.has("nade_" + str(n[0])):
				plan["nade_" + str(n[0])] = true
				nade_plan = n
				_prepare_nade()
				break


func _decide_ct() -> void:
	var plan := _plan()
	if role == "":
		var roles: Array = plan["roles"]
		var taken: Dictionary = plan["taken"]
		for r in roles:
			if not taken.has(r):
				role = r
				taken[r] = me.index
				break
		if role == "":
			role = "hold_site"
	# Auf Meldungen hin drehen (Gegner in einer Zone gesehen/gehört)
	var hot := m.hot_zone(me.team)
	var target_role := role
	if hot != "" and ROTATE.has(hot) and m.round_elapsed > 8.0 and role != "hold_site":
		target_role = ROTATE[hot]
		if role in ["hold_ecke"] and hot in ["Gasse", "Rampe", "Ecke"]:
			target_role = role  # der Wächter an der Gasse bleibt
		if role in ["hold_hof"] and hot in ["Tunnel", "Hof"]:
			target_role = role
	# allein gegen mehrere: zurückziehen und auf das Zurückerobern spielen (wie CS-Bots)
	var ct_alive := m.alive_count(CSTeam.CT)
	var t_alive := m.alive_count(CSTeam.T)
	if ct_alive == 1 and t_alive >= 2 and m.round_elapsed > 6.0:
		var known := m.nearest_known_enemy(me.team, me.global_position, 8.0)
		var a := m.map.spot("ct_spawn")
		var b := m.map.spot("hold_ecke")
		if known != Vector3.INF:
			target_role = "ct_spawn" if known.distance_to(a) > known.distance_to(b) else "hold_ecke"
		else:
			target_role = "ct_spawn" if me.global_position.distance_to(a) < me.global_position.distance_to(b) else "hold_ecke"
	if goal_key != target_role:
		_go_to(target_role)
	mode = "hold" if _arrived() else "move"


func _decide_planted() -> void:
	if me.team == CSTeam.T:
		# kurz vor der Explosion weglaufen
		if m.bomb_t < 7.0 and me.global_position.distance_to(m.bomb_pos) < 30.0:
			if goal_key != "flee":
				var a := m.map.spot("hof")
				var b := m.map.spot("gasse_m")
				_go_to_point(a if me.global_position.distance_to(a) < me.global_position.distance_to(b) else b, "flee")
			mode = "save"
			return
		# Bombe bewachen
		var pp: String = POSTPLANT[me.index % POSTPLANT.size()]
		# jemand entschärft? → hin zur Bombe
		if m.defuser != null and m.defuser.defusing:
			_go_to_point(m.bomb_pos, "bomb")
		elif goal_key != pp:
			_go_to(pp)
		mode = "guard"
		return
	# CT: zurückerobern und entschärfen – oder retten, wenn es nicht mehr reicht
	var need := me.defuse_time() + me.global_position.distance_to(m.bomb_pos) / 5.0
	if m.bomb_t < need - 0.4 and not me.defusing:
		mode = "save"
		if goal_key != "save":
			var far := m.map.spot("ct_gang_u") if me.global_position.x < 30.0 else m.map.spot("gasse_m")
			_go_to_point(far, "save")
		return
	var d := me.global_position.distance_to(m.bomb_pos)
	if d < CSAgent.DEFUSE_RANGE - 0.3:
		mode = "defuse"
		return
	_go_to_point(m.bomb_pos, "bomb")
	mode = "retake"


func _closest_t_to(p: Vector3) -> CSAgent:
	var best: CSAgent = null
	var bd := INF
	for a in m.team_agents(CSTeam.T):
		if a.alive and a.is_bot:
			var d := a.global_position.distance_to(p)
			if d < bd:
				bd = d
				best = a
	return best


func _best_plant_spot() -> String:
	# den Platz nehmen, der am wenigsten von bekannten Gegnern einsehbar ist (einfach: der nächste)
	var best := PLANT_SPOTS[0]
	var bd := INF
	for k: String in PLANT_SPOTS:
		var d := me.global_position.distance_to(m.map.spot(k)) + rng.randf() * 4.0
		if d < bd:
			bd = d
			best = k
	return best


# --- Ausführung -----------------------------------------------------------------------------

func _act(dt: float) -> void:
	_check_stuck(dt)
	if not nade_plan.is_empty() and mode != "engage":
		_act_nade(dt)
		return
	match mode:
		"engage":
			_act_engage(dt)
		"plant":
			if _arrived() or m.map.in_plant_zone(me.global_position) and _dist_goal() < 1.0:
				_stop()
				_look_at_point(_threat_look(), dt, 0.5)
				me.in_use = true
				me.in_crouch = false
			else:
				_follow(dt)
		"defuse":
			_stop()
			_look_at_point(m.bomb_pos, dt, 0.6)
			me.in_use = true
		"hold", "guard":
			if _arrived():
				_hold(dt)
			else:
				_follow(dt)
		_:
			if goal != Vector3.INF and not _arrived():
				_follow(dt)
			else:
				_hold(dt)
	# Nachladen in ruhigen Momenten
	if mode != "engage" and me.mag() < _mag_size() * 0.5 and me.reserve() > 0 and not target_visible:
		me.in_reload = true
	# Waffe: Gewehr bevorzugen
	if mode != "engage" and me.active != "primary" and me.primary != "" and me.draw_t <= 0.0 and nade_plan.is_empty() and me.pin_t < 0.0:
		me.switch_to("primary")
	elif mode != "engage" and (me.active == "knife" or (me.active == "grenade" and me.pin_t < 0.0 and nade_plan.is_empty())) and me.draw_t <= 0.0:
		me.switch_to("secondary")


func _mag_size() -> int:
	return int(CSWeapons.get_def(me.weapon_id()).get("mag", 1))


func _go_to(key: String) -> void:
	near_goal_t = 0.0
	goal_key = key
	goal = m.map.spot(key)
	goal_look = m.map.spot_look(key)
	_repath()


func _go_to_point(p: Vector3, key: String) -> void:
	if goal_key == key and goal.distance_to(p) < 0.5:
		return
	near_goal_t = 0.0
	goal_key = key
	goal = p
	goal_look = Vector3.INF
	_repath()


func _repath() -> void:
	path = m.map.nav.find_path(me.global_position, goal)
	path_i = 1 if path.size() > 1 else 0
	repath_t = 2.0


func _dist_goal() -> float:
	if goal == Vector3.INF:
		return 0.0
	return Vector2(goal.x - me.global_position.x, goal.z - me.global_position.z).length()


func _arrived(radius := 0.8) -> bool:
	if goal == Vector3.INF:
		return false
	var d := _dist_goal()
	# fast da, aber von Teamkameraden blockiert: gilt als angekommen
	return d < radius or (d < 3.0 and near_goal_t > 0.9)


## Entlang des Weges laufen, dabei in sinnvolle Richtungen schauen.
func _follow(dt: float) -> void:
	repath_t -= dt
	if repath_t <= 0.0 and goal != Vector3.INF:
		_repath()
	if path.is_empty():
		_move_toward(goal, dt)
		_look_at_point(goal + Vector3(0, 1.6, 0), dt, 0.4)
		return
	while path_i < path.size() - 1:
		var p := path[path_i]
		if Vector2(p.x - me.global_position.x, p.z - me.global_position.z).length() < 0.7:
			path_i += 1
		else:
			break
	var next := path[mini(path_i, path.size() - 1)]
	_move_toward(next, dt)
	# Leise gehen in der Nähe bekannter Gegner (höhere Stufen)
	var known := m.nearest_known_enemy(me.team, me.global_position, 6.0)
	if known != Vector3.INF and known.distance_to(me.global_position) < 16.0 and rng.randf() < float(L["walk"]):
		me.in_walk = true
	# Blick: bekannte Gegner, Geräusche, sonst Laufrichtung / Blickziel des Ortes
	var look := Vector3.INF
	if known != Vector3.INF and known.distance_to(me.global_position) < 30.0:
		look = known + Vector3(0, 1.4, 0)
	elif m.time - heard_t < 2.5 and heard_pos != Vector3.INF:
		look = heard_pos + Vector3(0, 1.3, 0)
	elif goal_look != Vector3.INF and _dist_goal() < 6.0:
		look = goal_look
	else:
		var ahead := path[mini(path_i + 1, path.size() - 1)]
		var dir := (next - me.global_position)
		dir.y = 0
		if dir.length() < 0.3:
			dir = (ahead - me.global_position)
			dir.y = 0
		look = me.eye_pos() + dir.normalized() * 5.0
	_look_at_point(look, dt, 0.5)


func _move_toward(p: Vector3, _dt: float) -> void:
	var dir := p - me.global_position
	dir.y = 0
	if dir.length() < 0.05:
		me.in_move = Vector2.ZERO
		return
	dir = dir.normalized()
	# Abstand zu Teamkameraden halten
	for a in m.agents:
		if a != me and a.alive and a.team == me.team:
			var off := me.global_position - a.global_position
			off.y = 0
			var dl := off.length()
			if dl < 1.3 and dl > 0.01:
				dir += off / dl * (1.3 - dl) * (0.8 if _dist_goal() > 3.0 else 0.3)
	dir = dir.normalized()
	var fwd := me.forward_flat()
	var right := Vector3(cos(me.yaw), 0, -sin(me.yaw))
	me.in_move = Vector2(dir.dot(right), dir.dot(fwd))


func _stop() -> void:
	me.in_move = Vector2.ZERO


## Am Ziel: auf das Blickziel schauen, kleine Bewegungen.
func _hold(dt: float) -> void:
	_stop()
	var look := goal_look
	var known := m.nearest_known_enemy(me.team, me.global_position, 5.0)
	if known != Vector3.INF and known.distance_to(me.global_position) < 35.0:
		look = known + Vector3(0, 1.4, 0)
	elif m.time - heard_t < 3.0 and heard_pos != Vector3.INF:
		look = heard_pos + Vector3(0, 1.3, 0)
	if look == Vector3.INF:
		look = me.eye_pos() + me.forward_flat() * 5.0
	# ruhiges Umsehen
	look_scan_t -= dt
	if look_scan_t <= 0.0:
		look_scan_t = rng.randf_range(1.5, 3.5)
		look_offset = rng.randf_range(-0.35, 0.35)
	var to := look - me.eye_pos()
	var rot := Basis(Vector3.UP, look_offset)
	_look_at_point(me.eye_pos() + rot * to, dt, 0.35)
	if mode == "hold" and m.phase == CSMatch.Phase.LIVE and level >= 2 and rng.randf() < 0.002:
		me.in_crouch = true


func _threat_look() -> Vector3:
	var known := m.nearest_known_enemy(me.team, me.global_position, 6.0)
	if known != Vector3.INF:
		return known + Vector3(0, 1.4, 0)
	return m.map.spot_look("site")


func _idle_look(dt: float) -> void:
	_look_at_point(me.eye_pos() + me.forward_flat() * 5.0, dt, 0.2)


## Hängt der Bot fest? Dann springen und neuen Weg suchen.
func _check_stuck(dt: float) -> void:
	if goal != Vector3.INF and _dist_goal() < 3.0 and me.horizontal_speed() < 0.6:
		near_goal_t += dt
	else:
		near_goal_t = 0.0
	if me.in_move.length() < 0.2 or me.busy():
		stuck_t = 0.0
		stuck_pos = me.global_position
		return
	stuck_t += dt
	if stuck_t > 0.8:
		if me.global_position.distance_to(stuck_pos) < 0.35:
			me.in_jump = true
			if goal != Vector3.INF:
				_repath()
			if path_i < path.size() - 1:
				path_i += 1
		stuck_t = 0.0
		stuck_pos = me.global_position


# --- Zielen und Schießen ------------------------------------------------------------------

func _look_at_point(p: Vector3, dt: float, speed := 1.0) -> void:
	var to := p - me.eye_pos()
	if to.length() < 0.01:
		return
	var want_yaw := atan2(-to.x, -to.z)
	var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
	_turn(want_yaw, want_pitch, dt, speed)


func _turn(want_yaw: float, want_pitch: float, dt: float, speed: float) -> void:
	var turn := float(L["turn"]) * speed
	var dy := wrapf(want_yaw - me.yaw, -PI, PI)
	var dp := want_pitch - me.pitch
	var k := 1.0 - exp(-dt * 14.0 * maxf(speed, 0.3))
	var sy := clampf(dy * k, -turn * dt, turn * dt)
	var sp := clampf(dp * k, -turn * dt, turn * dt)
	me.yaw = wrapf(me.yaw + sy, -PI, PI)
	me.pitch = clampf(me.pitch + sp, -1.45, 1.45)


func _act_engage(dt: float) -> void:
	if target == null:
		_hold(dt)
		return
	var eye := me.eye_pos()
	if not target_visible:
		# zur letzten bekannten Position schauen und kurz warten
		_stop()
		var last := target.global_position + Vector3(0, 1.5, 0)
		_look_at_point(last, dt, 0.8)
		fire_hold = false
		return
	# Zielpunkt: Kopf oder Brust (aktuell sichtbare Stelle)
	head_t -= dt
	if head_t <= 0.0:
		head_t = 1.5
		aim_head = rng.randf() < float(L["head"])
	var pt := target.aim_point(aim_head)
	if not m.line_of_sight(eye, pt):
		pt = target_point
	var dist := eye.distance_to(pt)
	# Zielfehler klingt beim Verfolgen ab, dazu leichtes Zittern
	aim_err *= exp(-dt / float(L["settle"]))
	var tremor := deg_to_rad(float(L["tremor"])) * 0.5
	var to := pt - eye
	var want_yaw := atan2(-to.x, -to.z) + aim_err.x + rng.randf_range(-tremor, tremor) * 0.3
	var want_pitch := atan2(to.y, Vector2(to.x, to.z).length()) + aim_err.y
	# Rückstoß ausgleichen (Teil des Verlaufs nach unten ziehen)
	var rec := CSWeapons.recoil(me.weapon_id(), me.shots)
	want_pitch -= deg_to_rad(rec.y) * float(L["comp"])
	want_yaw += deg_to_rad(rec.x) * float(L["comp"])
	_turn(want_yaw, want_pitch, dt, 1.6)
	# Bewegung im Kampf
	var weapon := me.weapon_id()
	var d := CSWeapons.get_def(weapon)
	stop_t -= dt
	if stop_t <= 0.0:
		stop_t = rng.randf_range(0.35, 0.8)
		stop_now = rng.randf() < float(L["stop"])
	var stop := stop_now or dist > 14.0
	if reaction_left > 0.0:
		reaction_left -= dt
		# noch nicht reagiert: weiterlaufen
		if goal != Vector3.INF and not _arrived():
			_follow(dt)
			_turn(want_yaw, want_pitch, dt, 0.6)
		return
	if me.active == "grenade" or me.active == "knife":
		if me.primary != "" and me.ammo.get(me.primary, Vector2i.ZERO) != Vector2i.ZERO:
			me.switch_to("primary")
		else:
			me.switch_to("secondary")
		return
	# Magazin leer: nah dran → Pistole, sonst nachladen
	if me.mag() <= 0:
		if me.active == "primary" and dist < 12.0 and me.secondary != "" and level >= 1:
			me.switch_to("secondary")
		else:
			me.in_reload = true
			_strafe(dt, true)
		return
	if burst_pause > 0.0:
		burst_pause -= dt
		_strafe(dt, false)
		fire_hold = false
		return
	if stop:
		_stop()
		if dist > 14.0 and level >= 1 and bool(d.get("auto", false)):
			me.in_crouch = me.crouch_amt > 0.0 or rng.randf() < 0.02
	else:
		_strafe(dt, false)
	# Zielfernrohr
	var cls := CSWeapons.weapon_class(me.weapon_id())
	if cls == "sniper":
		me.in_fire2 = dist > 4.0
		if dist > 4.0 and not me.scoped:
			fire_hold = false
			return
	elif cls == "rifle" or cls == "mg":
		# auf Entfernung zielen (genauer, dafür langsamer)
		me.in_fire2 = dist > 16.0
	# Schießen, wenn das Fadenkreuz nah genug am Ziel ist
	var err := Vector2(wrapf(me.yaw - atan2(-to.x, -to.z), -PI, PI), me.pitch - atan2(to.y, Vector2(to.x, to.z).length()))
	var tol := atan2(0.22, dist) * float(L["tol"])
	var on_target := err.length() < tol + deg_to_rad(0.3)
	# weit weg: auf Genauigkeit warten
	var acc := deg_to_rad(me.inaccuracy())
	if dist > 15.0 and acc > atan2(0.4, dist) * (2.0 - float(L["patience"])):
		on_target = false
	if not on_target:
		fire_hold = false
		return
	var auto := bool(d.get("auto", false))
	if auto:
		if burst_left <= 0:
			var n := 30
			if dist > 22.0:
				n = int(L["burst_far"]) + rng.randi() % 2
			elif dist > 12.0:
				n = 3 + rng.randi() % 3
			burst_left = n
		me.in_fire = true
		if me.fire_cd <= 0.0:
			burst_left -= 1
			if burst_left <= 0:
				burst_pause = rng.randf_range(0.22, 0.45) * (1.4 - float(L["patience"]) * 0.5)
	else:
		# halbautomatisch: Abzug loslassen und wieder drücken
		tap_wait -= dt
		if fire_hold:
			fire_hold = false
		elif tap_wait <= 0.0 and me.fire_cd <= 0.0:
			me.in_fire = true
			fire_hold = true
			var rate := float(L["pistol_rate"])
			tap_wait = maxf(float(d.get("cycle", 0.2)), rate) * (1.0 if dist < 15.0 else 1.5)


## Seitwärts pendeln (zwischen Feuerstößen, höhere Stufen).
func _strafe(dt: float, always: bool) -> void:
	strafe_t -= dt
	if strafe_t <= 0.0:
		strafe_t = rng.randf_range(0.25, 0.6)
		strafe_dir = -strafe_dir
		strafe_on = rng.randf() < float(L["strafe"])
	if not always and not strafe_on:
		_stop()
		return
	var right := Vector3(cos(me.yaw), 0, -sin(me.yaw))
	var p := me.global_position + right * strafe_dir
	if m.map.nav.is_walkable(p):
		me.in_move = Vector2(strafe_dir, 0)
	else:
		strafe_dir = -strafe_dir
		me.in_move = Vector2.ZERO


# --- Granaten -------------------------------------------------------------------------------

## Wurf vorbereiten: Blickwinkel suchen, bei dem die Granate am Ziel ankommt (gleiche Physik).
func _prepare_nade() -> void:
	var id: String = nade_plan[0]
	var tgt: Vector3 = nade_plan[1]
	var space := m.get_world_3d().direct_space_state if m.is_inside_tree() else null
	if space == null:
		nade_plan = []
		return
	var eye := me.eye_pos()
	var to := tgt - eye
	var yaw := atan2(-to.x, -to.z)
	var best := INF
	var best_p := 0.0
	var best_short := false
	for short in [false, true]:
		for k in 15:
			var p := deg_to_rad(-15.0 + k * 5.0)
			var land := _sim_nade(id, eye, yaw, p, short, space)
			var e := land.distance_to(tgt)
			if e < best:
				best = e
				best_p = p
				best_short = short
	# verfeinern
	var step := deg_to_rad(2.5)
	for _i in 6:
		for s in [-1.0, 1.0]:
			var p: float = best_p + step * s
			var e := _sim_nade(id, eye, yaw, p, best_short, space).distance_to(tgt)
			if e < best:
				best = e
				best_p = p
		step *= 0.5
	if best > 3.0:
		nade_plan = []  # kein guter Wurf möglich
		return
	nade_aim = Vector2(yaw, best_p)
	nade_short = best_short
	nade_t = 0.0
	nade_count = me.grenade_count(id)


func _sim_nade(id: String, eye: Vector3, yaw: float, p: float, short: bool, space: PhysicsDirectSpaceState3D) -> Vector3:
	var dir := _grenade_dir(yaw, p)
	var vel := dir * (7.5 if short else 16.5)
	var from := eye + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.3 + Vector3(0, -0.1, 0)
	if id == "rauch":
		return CSGrenades.simulate(from, vel, space, 4.0)
	# HE und Blendgranate: Ort nach 1,6 s
	var g := {"pos": from, "vel": vel, "rest_t": 0.0}
	var sim := CSGrenades.new()
	var t := 0.0
	var dt := 1.0 / 60.0
	while t < CSGrenades.FUSE:
		sim._step(g, dt, space)
		t += dt
	return g["pos"]


static func _grenade_dir(yaw: float, p: float) -> Vector3:
	var pd := rad_to_deg(p)
	var adj := pd + (90.0 - absf(pd)) * 10.0 / 90.0
	return CSAgent.dir_from(yaw, deg_to_rad(adj))


func _act_nade(dt: float) -> void:
	_stop()
	if nade_aim == Vector2.INF:
		nade_plan = []
		return
	nade_t += dt
	var id: String = nade_plan[0]
	if me.grenade_count(id) < nade_count or nade_t > 5.0:
		nade_plan = []
		nade_aim = Vector2.INF
		return
	if me.pin_t >= 0.0:
		_turn(nade_aim.x, nade_aim.y, dt, 1.2)
		return
	if me.active != "grenade" or me.active_grenade != id:
		me.active_grenade = id
		if me.active != "grenade":
			me.switch_to("grenade")
			me.active_grenade = id
		return
	_turn(nade_aim.x, nade_aim.y, dt, 1.2)
	var err := absf(wrapf(me.yaw - nade_aim.x, -PI, PI)) + absf(me.pitch - nade_aim.y)
	if err < 0.02 and me.draw_t <= 0.0 and me.pin_t < 0.0:
		if nade_short:
			me.in_fire2 = true
		else:
			me.in_fire = true
