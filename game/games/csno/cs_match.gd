class_name CSMatch
extends Node3D
## Ein Match 3 gegen 3 (Spieler + 2 Bots gegen 3 Bots) im Bombenmodus klassischer Taktik-Shooter (kompaktes Turnierformat):
## 16 Runden, Seitenwechsel nach 8, Sieg mit 9 Runden (8:8 = Unentschieden).
##
## Rundenablauf: Kaufphase (eingefroren, 6 s) → Runde (1:30) → Bombe gelegt (40 s) → Ende (5 s).
## Wirtschaft wie in klassischen Taktik-Shootern: Start 800 $, Sieg 3250/3500 $, Niederlagenbonus 1400–3400 $,
## Abschussprämie je Waffe, Legen/Entschärfen 300 $, gelegt aber verloren: +800 $ für alle T.
## Kein Eigenbeschuss (Kugeln, HE und Blendgranaten treffen nur Gegner – und Blendgranaten den Werfer).

signal event(kind: String, data: Dictionary)   ## für Anzeige, Ton und Effekte

enum Phase { NONE, FREEZE, LIVE, PLANTED, ROUND_END, MATCH_END }

const FREEZE_TIME := 6.0
const BUY_TIME := 20.0           ## ab Rundenbeginn (inklusive Kaufphase)
const ROUND_TIME := 90.0
const BOMB_TIME := 40.0
const ROUND_END_TIME := 5.0
const HALF := 8
const MAX_ROUNDS := 16
const WIN_ROUNDS := 9
const WIN_REWARD := {"elimination": 3250, "time": 3250, "bomb": 3500, "defuse": 3500}
const LOSS_BONUS := [1400, 1900, 2400, 2900, 3400]
const PLANT_LOSS_BONUS := 800
const OBJECTIVE_REWARD := 300
const BOMB_DAMAGE := 500.0
const BOMB_SIGMA := 12.0
const PICKUP_RANGE := 1.0
const NAMES := [["Du", "Knut", "Ronja"], ["Bodo", "Frieda", "Ede"]]

var map: CSMap
var agents: Array[CSAgent] = []
var bots: Array = []             ## CSBot je Bot (Index wie agents, Spieler: null)
var player: CSAgent
var difficulty := 1              ## 0 Leicht, 1 Normal, 2 Schwer, 3 Experte
var nades := CSGrenades.new()
var pickups: Array[Dictionary] = []   ## {id, ammo, pos, vel, rest, t, dropper, uid}

var phase := Phase.NONE
var phase_t := 0.0               ## verbleibende Zeit der Phase
var round_time_left := ROUND_TIME
var round_no := 0
var round_elapsed := 0.0
var score := [0, 0]              ## je Trupp (0 = Spielertrupp)
var side := [CSTeam.T, CSTeam.CT]   ## Seite je Trupp
var loss_streak := [0, 0]        ## je Trupp
var history: Array = []          ## je Runde: {winner (Trupp), reason}
var last_winner_squad := -1
var last_reason := ""
var match_winner := -2           ## −2 läuft, −1 unentschieden, sonst Trupp

## Bombe
var bomb_state := "none"         ## none, carried, dropped, planted, defused, exploded
var bomb_carrier: CSAgent
var bomb_pos := Vector3.ZERO
var bomb_vel := Vector3.ZERO
var bomb_t := 0.0                ## Restzeit nach dem Legen
var bomb_planter: CSAgent
var bomb_beep_t := 0.0
var defuser: CSAgent

## Geräusche für das Gehör der Bots: {pos, kind, team, agent, time}
var sounds: Array[Dictionary] = []
var killfeed: Array[Dictionary] = []
var time := 0.0
var rng := RandomNumberGenerator.new()
var paused_logic := false        ## Tests: Runden nicht automatisch weiterschalten
## Selbst im Physik-Takt laufen. Das Spiel schaltet das ab und ruft step() selbst auf (nach den
## Eingaben des Spielers). Nicht über set_physics_process lösen: Godot schaltet das beim Einhängen
## wieder ein, dann liefe alles doppelt so schnell.
var auto_step := true
var team_plans := {}             ## Pläne der Bots je Seite (für eine Runde)
var knowledge := [{}, {}]        ## je Seite: Gegner-Index → {pos, time, seen}
var _spot_t := 0.0
var round_started_hook: Callable   ## Tests
var _uid := 1


## enemy_diff ≥ 0: andere Stufe für den gegnerischen Trupp (nur für Tests).
func setup(m: CSMap, player_side: int, diff: int, seed_value: int, with_player := true, enemy_diff := -1) -> void:
	map = m
	difficulty = diff
	rng.seed = seed_value
	nades.match_ref = self
	side = [player_side, CSTeam.other(player_side)]
	for squad in 2:
		for k in 3:
			var a := CSAgent.new()
			var is_player := with_player and squad == 0 and k == 0
			a.name = "Agent%d" % agents.size()
			a.setup(self, side[squad], not is_player, NAMES[squad][k], agents.size(), seed_value * 31 + agents.size())
			add_child(a)
			agents.append(a)
			if is_player:
				player = a
	for a in agents:
		if a.is_bot:
			var b := CSBot.new()
			b.setup(a, self, enemy_diff if enemy_diff >= 0 and squad_of(a) == 1 else difficulty)
			bots.append(b)
		else:
			bots.append(null)


func squad_of(a: CSAgent) -> int:
	return 0 if a.index < 3 else 1


func team_agents(team: int) -> Array[CSAgent]:
	var out: Array[CSAgent] = []
	for a in agents:
		if a.team == team:
			out.append(a)
	return out


func alive_count(team: int) -> int:
	var n := 0
	for a in agents:
		if a.team == team and a.alive:
			n += 1
	return n


func squad_side(squad: int) -> int:
	return side[squad]


# --- Ablauf ---------------------------------------------------------------------------------

func start_match() -> void:
	score = [0, 0]
	loss_streak = [0, 0]
	history.clear()
	round_no = 0
	match_winner = -2
	for a in agents:
		a.money = CSWeapons.START_MONEY
		a.kills = 0
		a.deaths = 0
		a.assists = 0
		a.alive = false   # alle bekommen die Startausrüstung
	start_round()


func start_round() -> void:
	round_no += 1
	phase = Phase.FREEZE
	phase_t = FREEZE_TIME
	round_time_left = ROUND_TIME
	round_elapsed = 0.0
	nades.clear()
	pickups.clear()
	sounds.clear()
	killfeed.clear()
	bomb_state = "none"
	bomb_carrier = null
	bomb_planter = null
	defuser = null
	team_plans.clear()
	knowledge = [{}, {}]
	var counters := [0, 0]
	for a in agents:
		var sp := map.spawn_point(a.team, counters[a.team])
		counters[a.team] += 1
		a.respawn(sp["pos"], sp["yaw"], true)
	# Bombe an einen zufälligen T
	var ts := team_agents(CSTeam.T)
	if not ts.is_empty():
		var carrier: CSAgent = ts[rng.randi() % ts.size()]
		carrier.has_bomb = true
		bomb_carrier = carrier
		bomb_state = "carried"
	for b in bots:
		if b != null:
			b.on_round_start()
	if round_started_hook.is_valid():
		round_started_hook.call()
	_emit("round_start", {"round": round_no})


func frozen() -> bool:
	return phase == Phase.FREEZE or phase == Phase.MATCH_END


func live() -> bool:
	return phase == Phase.LIVE or phase == Phase.PLANTED


func buy_time_left() -> float:
	if phase == Phase.FREEZE:
		return BUY_TIME - (FREEZE_TIME - phase_t)
	if phase == Phase.LIVE:
		return BUY_TIME - FREEZE_TIME - round_elapsed
	return 0.0


func can_buy(a: CSAgent) -> bool:
	return a.alive and buy_time_left() > 0.0 and map.in_buy_zone(a.team, a.global_position)


## Kaufen. Gibt "" zurück oder den Grund, warum es nicht geht.
func buy(a: CSAgent, id: String) -> String:
	if not can_buy(a):
		return "Kaufzeit vorbei" if buy_time_left() <= 0.0 else "Nur in der Kaufzone"
	var d := CSWeapons.get_def(id)
	var t := str(d.get("team", ""))
	if t != "" and t != CSTeam.SHORT[a.team]:
		return "Nicht für diese Seite"
	var price := CSWeapons.price_for(id, a.armor, a.helmet)
	var slot := str(d.get("slot", ""))
	match slot:
		"primary":
			if a.primary == id:
				return "Schon vorhanden"
		"secondary":
			if a.secondary == id:
				return "Schon vorhanden"
		"grenade":
			if not a.can_carry_grenade(id):
				return "Nicht mehr Platz"
		"gear":
			if id == "weste" and a.armor >= 100.0:
				return "Schon vorhanden"
			if id == "helm" and a.helmet and a.armor >= 100.0:
				return "Schon vorhanden"
			if id == "kit" and a.has_kit:
				return "Schon vorhanden"
	if a.money < price:
		return "Zu wenig Geld"
	a.money -= price
	# alte Waffe im selben Platz fallen lassen
	if slot == "primary" and a.primary != "":
		drop_weapon(a.primary, a.ammo.get(a.primary, Vector2i.ZERO), a.global_position + Vector3(0, 0.6, 0), Vector3(0, 1, 0), a)
		a.ammo.erase(a.primary)
	elif slot == "secondary" and a.secondary != "":
		drop_weapon(a.secondary, a.ammo.get(a.secondary, Vector2i.ZERO), a.global_position + Vector3(0, 0.6, 0), Vector3(0, 1, 0), a)
		a.ammo.erase(a.secondary)
	a.give(id)
	if slot == "primary" or slot == "secondary":
		a.active = ""
		a.switch_to(slot)
	_emit("buy", {"agent": a, "id": id, "price": price})
	return ""


func _physics_process(dt: float) -> void:
	if auto_step:
		step(dt)


## Ein Takt des ganzen Matches (auch von Tests direkt aufrufbar).
func step(dt: float) -> void:
	if phase == Phase.NONE:
		return
	time += dt
	# Bots denken, dann bewegen sich alle
	for i in agents.size():
		var b = bots[i]
		if b != null and agents[i].alive:
			b.think(dt)
	for a in agents:
		a.tick(dt)
	_spot_for_player(dt)
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	nades.tick(dt, space)
	_tick_pickups(dt, space)
	_tick_bomb(dt, space)
	_tick_phase(dt)
	# alte Geräusche vergessen
	while not sounds.is_empty() and time - float(sounds[0]["time"]) > 4.0:
		sounds.pop_front()


func _tick_phase(dt: float) -> void:
	match phase:
		Phase.FREEZE:
			phase_t -= dt
			if phase_t <= 0.0:
				phase = Phase.LIVE
				_emit("live", {})
		Phase.LIVE:
			round_elapsed += dt
			round_time_left -= dt
			if alive_count(CSTeam.T) == 0:
				_end_round(CSTeam.CT, "elimination")
			elif alive_count(CSTeam.CT) == 0:
				_end_round(CSTeam.T, "elimination")
			elif round_time_left <= 0.0:
				round_time_left = 0.0
				_end_round(CSTeam.CT, "time")
		Phase.PLANTED:
			round_elapsed += dt
			if alive_count(CSTeam.CT) == 0:
				_end_round(CSTeam.T, "elimination")
		Phase.ROUND_END:
			phase_t -= dt
			if phase_t <= 0.0 and not paused_logic:
				_next_round()


func _end_round(winner_side: int, reason: String) -> void:
	if phase == Phase.ROUND_END or phase == Phase.MATCH_END:
		return
	phase = Phase.ROUND_END
	phase_t = ROUND_END_TIME
	var win_squad := 0 if side[0] == winner_side else 1
	var lose_squad := 1 - win_squad
	score[win_squad] += 1
	last_winner_squad = win_squad
	last_reason = reason
	history.append({"winner": win_squad, "reason": reason, "side": winner_side})
	# Geld
	var win_money: int = WIN_REWARD[reason]
	loss_streak[lose_squad] = mini(loss_streak[lose_squad] + 1, LOSS_BONUS.size())
	loss_streak[win_squad] = maxi(loss_streak[win_squad] - 1, 0)
	var loss_money: int = LOSS_BONUS[loss_streak[lose_squad] - 1]
	var planted := bomb_planter != null
	for a in agents:
		var sq := squad_of(a)
		if sq == win_squad:
			_add_money(a, win_money, "Rundensieg")
		else:
			var amount := loss_money
			# T, die bei abgelaufener Zeit überleben, bekommen nichts (wie in CS)
			if reason == "time" and a.team == CSTeam.T and a.alive:
				amount = 0
			if a.team == CSTeam.T and planted:
				amount += PLANT_LOSS_BONUS
			if amount > 0:
				_add_money(a, amount, "Niederlage")
	_emit("round_end", {"winner_side": winner_side, "winner_squad": win_squad, "reason": reason})


func _next_round() -> void:
	# Matchende?
	var played := history.size()
	if score[0] >= WIN_ROUNDS or score[1] >= WIN_ROUNDS or played >= MAX_ROUNDS:
		phase = Phase.MATCH_END
		if score[0] == score[1]:
			match_winner = -1
		else:
			match_winner = 0 if score[0] > score[1] else 1
		_emit("match_end", {"winner": match_winner})
		return
	if played == HALF:
		_halftime()
	start_round()


func _halftime() -> void:
	side = [side[1], side[0]]
	loss_streak = [0, 0]
	for a in agents:
		a.team = side[squad_of(a)]
		a.money = CSWeapons.START_MONEY
		a.alive = false  # alles neu (Ausrüstung weg)
	_emit("halftime", {})


func is_last_round_of_half() -> bool:
	return history.size() == HALF - 1 or history.size() == MAX_ROUNDS - 1


func is_match_point(squad: int) -> bool:
	return score[squad] == WIN_ROUNDS - 1


func _add_money(a: CSAgent, amount: int, reason: String) -> void:
	var before := a.money
	a.money = clampi(a.money + amount, 0, CSWeapons.MAX_MONEY)
	if a.money != before:
		_emit("money", {"agent": a, "delta": a.money - before, "reason": reason})


# --- Ereignisse von Spielfiguren -----------------------------------------------------------

func on_shot(a: CSAgent, id: String, from: Vector3, results: Array) -> void:
	var d := CSWeapons.get_def(id)
	_hear(a.global_position, "shot", a, 60.0)
	_emit("shot", {"agent": a, "id": id, "from": from, "results": results, "sound": d.get("sound", ""), "pitch": d.get("pitch", 1.0)})


func on_damage(victim: CSAgent, attacker: CSAgent, amount: float, hit: int, weapon: String, armor_hit: bool) -> void:
	_emit("damage", {"victim": victim, "attacker": attacker, "amount": amount, "hit": hit, "weapon": weapon, "armor": armor_hit})


func on_kill(victim: CSAgent, attacker: CSAgent, weapon: String, headshot: bool) -> void:
	var entry := {"victim": victim, "attacker": attacker, "weapon": weapon, "headshot": headshot, "time": time}
	killfeed.append(entry)
	if attacker != null and attacker != victim and attacker.team != victim.team:
		attacker.kills += 1
		attacker.round_kills += 1
		var reward := int(CSWeapons.get_def(weapon).get("kill_reward", 300))
		_add_money(attacker, reward, "Abschuss")
	# Vorlage: ≥ 41 Schaden von jemand anderem (wie in klassischen Taktik-Shootern)
	for idx in victim.damage_by:
		var helper: CSAgent = agents[idx]
		if helper != attacker and helper.team != victim.team and float(victim.damage_by[idx]) >= 41.0:
			helper.assists += 1
	_emit("kill", entry)


func on_flashed(a: CSAgent, by: CSAgent, seconds: float) -> void:
	_emit("flashed", {"agent": a, "by": by, "seconds": seconds})


func on_explosion(kind: String, p: Vector3) -> void:
	_hear(p, "explosion", null, 50.0)
	_emit("explosion", {"kind": kind, "pos": p})


## Geräusch einer Spielfigur (Schritte, Nachladen …) – für Ton und Gehör der Bots.
func agent_sound(a: CSAgent, kind: String) -> void:
	var r := 0.0
	match kind:
		"step": r = 17.0
		"land", "jump": r = 12.0
		"reload", "draw", "pin": r = 7.0
		"plant_start", "defuse_start": r = 14.0
		"knife", "knife_hit": r = 6.0
	if r > 0.0:
		_hear(a.global_position, kind, a, r)
	_emit("agent_sound", {"agent": a, "kind": kind})


func world_sound(sound: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	_emit("world_sound", {"sound": sound, "pos": pos, "db": db, "pitch": pitch})


func _hear(p: Vector3, kind: String, a: CSAgent, radius: float) -> void:
	sounds.append({"pos": p, "kind": kind, "agent": a, "team": a.team if a != null else -1, "time": time, "radius": radius})


func throw_grenade(a: CSAgent, id: String, from: Vector3, vel: Vector3) -> void:
	var g := nades.throw(a, id, from, vel)
	_emit("throw", {"agent": a, "id": id, "nade": g})


func drop_weapon(id: String, a: Vector2i, pos: Vector3, vel: Vector3, dropper: CSAgent) -> void:
	var p := {"id": id, "ammo": a, "pos": pos, "vel": vel, "rest": false, "t": 0.0, "dropper": dropper,
		"uid": _uid, "yaw": rng.randf() * TAU}
	_uid += 1
	pickups.append(p)
	_emit("drop", {"pickup": p})


func drop_bomb(pos: Vector3, vel: Vector3) -> void:
	bomb_state = "dropped"
	bomb_carrier = null
	bomb_pos = pos
	bomb_vel = vel
	_emit("bomb_dropped", {"pos": pos})


func _tick_pickups(dt: float, space: PhysicsDirectSpaceState3D) -> void:
	var taken: Array[Dictionary] = []
	for p in pickups:
		p["t"] += dt
		if not p["rest"]:
			_fall(p, dt, space)
		if p["t"] < 0.6:
			continue
		for a in agents:
			if not a.alive:
				continue
			if p["dropper"] == a and p["t"] < 1.5:
				continue
			var pos: Vector3 = p["pos"]
			if Vector2(a.global_position.x - pos.x, a.global_position.z - pos.z).length() < PICKUP_RANGE \
					and absf(a.global_position.y - pos.y) < 1.2:
				if a.pickup(p["id"], p["ammo"]):
					taken.append(p)
					_emit("pickup", {"agent": a, "id": p["id"], "uid": p["uid"]})
					break
	for p in taken:
		pickups.erase(p)


## Gegenstand fällt zu Boden (einfach: Strahl nach unten, dann liegen bleiben).
func _fall(p: Dictionary, dt: float, space: PhysicsDirectSpaceState3D) -> void:
	var vel: Vector3 = p["vel"]
	var pos: Vector3 = p["pos"]
	vel.y -= 20.0 * dt
	var to := pos + vel * dt
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(pos, to + Vector3(0, -0.06, 0), 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var n: Vector3 = hit["normal"]
			if n.y > 0.6:
				p["pos"] = hit["position"] + Vector3(0, 0.05, 0)
				p["rest"] = true
				p["vel"] = Vector3.ZERO
				return
			vel = vel - n * vel.dot(n) * 1.3
			to = hit["position"] + n * 0.05
	elif to.y < map.height_at(to.x, to.z):
		to.y = map.height_at(to.x, to.z) + 0.05
		p["rest"] = true
		vel = Vector3.ZERO
	p["pos"] = to
	p["vel"] = vel * 0.99


# --- Bombe ----------------------------------------------------------------------------------

func use_target(a: CSAgent) -> String:
	if not a.alive:
		return ""
	if a.team == CSTeam.T and a.has_bomb and phase == Phase.LIVE and a.on_ground and map.in_plant_zone(a.global_position):
		return "plant"
	if a.team == CSTeam.CT and phase == Phase.PLANTED and bomb_state == "planted":
		if a.global_position.distance_to(bomb_pos) <= CSAgent.DEFUSE_RANGE and (defuser == null or defuser == a or not defuser.defusing):
			return "defuse"
	return ""


func bomb_planted(a: CSAgent) -> void:
	bomb_state = "planted"
	bomb_carrier = null
	bomb_planter = a
	bomb_pos = a.global_position + a.forward_flat() * 0.3
	bomb_pos.y = a.global_position.y + 0.02
	bomb_t = BOMB_TIME
	bomb_beep_t = 0.0
	phase = Phase.PLANTED
	_add_money(a, OBJECTIVE_REWARD, "Bombe gelegt")
	_hear(bomb_pos, "planted", a, 999.0)
	_emit("planted", {"agent": a, "pos": bomb_pos})


func bomb_defused(a: CSAgent) -> void:
	if bomb_state != "planted":
		return
	bomb_state = "defused"
	_add_money(a, OBJECTIVE_REWARD, "Bombe entschärft")
	_emit("defused", {"agent": a})
	_end_round(CSTeam.CT, "defuse")


func _tick_bomb(dt: float, space: PhysicsDirectSpaceState3D) -> void:
	match bomb_state:
		"carried":
			if bomb_carrier != null:
				bomb_pos = bomb_carrier.global_position
		"dropped":
			var p := {"pos": bomb_pos, "vel": bomb_vel, "rest": false}
			if bomb_vel != Vector3.ZERO:
				_fall(p, dt, space)
				bomb_pos = p["pos"]
				bomb_vel = p["vel"]
			if not live():
				return
			for a in agents:
				if a.alive and a.team == CSTeam.T:
					if Vector2(a.global_position.x - bomb_pos.x, a.global_position.z - bomb_pos.z).length() < PICKUP_RANGE \
							and absf(a.global_position.y - bomb_pos.y) < 1.2:
						a.has_bomb = true
						bomb_carrier = a
						bomb_state = "carried"
						_emit("bomb_pickup", {"agent": a})
						break
		"planted":
			if phase == Phase.ROUND_END:
				return
			bomb_t -= dt
			# Entschärfer merken
			defuser = null
			for a in agents:
				if a.alive and a.defusing:
					defuser = a
			bomb_beep_t -= dt
			if bomb_beep_t <= 0.0:
				bomb_beep_t = clampf(bomb_t / BOMB_TIME, 0.08, 1.0) * 1.0 + 0.05
				_emit("beep", {"pos": bomb_pos, "left": bomb_t})
			if bomb_t <= 0.0:
				_explode_bomb()


func _explode_bomb() -> void:
	bomb_state = "exploded"
	_emit("explosion", {"kind": "bomb", "pos": bomb_pos})
	for a in agents:
		if not a.alive:
			continue
		var d := a.global_position.distance_to(bomb_pos)
		var dmg := BOMB_DAMAGE * exp(-(d * d) / (2.0 * BOMB_SIGMA * BOMB_SIGMA))
		if dmg > 1.0:
			a.take_damage(dmg, null, "bombe", CSWeapons.Hit.CHEST, (a.global_position - bomb_pos).normalized(), 0.5)
	_end_round(CSTeam.T, "bomb")


# --- Sicht ------------------------------------------------------------------------------------

## Freie Sicht zwischen zwei Punkten (Wände und Rauch blockieren).
func line_of_sight(a: Vector3, b: Vector3) -> bool:
	if nades.smoke_blocks(a, b):
		return false
	if not is_inside_tree():
		return true
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Kann a den Gegner o sehen (Sichtfeld, Wände, Rauch, Blendung)? Gibt den sichtbaren Punkt zurück
## (Kopf bevorzugt) oder Vector3.INF.
func visible_point(a: CSAgent, o: CSAgent, fov_cos := -2.0) -> Vector3:
	if not o.alive or a.is_blind():
		return Vector3.INF
	var eye := a.eye_pos()
	var head := o.aim_point(true)
	if fov_cos > -1.5:
		var to := (head - eye).normalized()
		if a.view_dir().dot(to) < fov_cos:
			return Vector3.INF
	if line_of_sight(eye, head):
		return head
	var chest := o.aim_point(false)
	if line_of_sight(eye, chest):
		return chest
	var legs := o.global_position + Vector3(0, 0.5, 0)
	if line_of_sight(eye, legs):
		return legs
	return Vector3.INF


# --- Wissen über Gegner (Team) -----------------------------------------------------------------

func report_enemy(team: int, o: CSAgent) -> void:
	knowledge[team][o.index] = {"pos": o.global_position, "time": time, "seen": true}


func report_enemy_pos(team: int, o: CSAgent, p: Vector3) -> void:
	var k: Dictionary = knowledge[team].get(o.index, {})
	if not k.is_empty() and k["seen"] and time - float(k["time"]) < 1.0:
		return
	knowledge[team][o.index] = {"pos": p, "time": time, "seen": false}


## Gerade gesehen (für das Radar): innerhalb der letzten Sekunde von jemandem aus dem Team.
func spotted(team: int, o: CSAgent) -> bool:
	var k: Dictionary = knowledge[team].get(o.index, {})
	return o.alive and not k.is_empty() and k["seen"] and time - float(k["time"]) < 1.0


func nearest_known_enemy(team: int, from: Vector3, max_age: float) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for idx in knowledge[team]:
		var k: Dictionary = knowledge[team][idx]
		if time - float(k["time"]) > max_age or not agents[idx].alive:
			continue
		var d := from.distance_to(k["pos"])
		if d < bd:
			bd = d
			best = k["pos"]
	return best


## Zone, in der zuletzt Gegner gesehen/gehört wurden (für das Drehen der CT).
func hot_zone(team: int) -> String:
	var best := ""
	var bt := -1.0
	for idx in knowledge[team]:
		var k: Dictionary = knowledge[team][idx]
		if time - float(k["time"]) > 6.0 or not agents[idx].alive:
			continue
		if float(k["time"]) > bt:
			bt = float(k["time"])
			best = map.zone_name(k["pos"])
	return best


## Was der Spieler sieht, kommt aufs Radar seines Teams.
func _spot_for_player(dt: float) -> void:
	_spot_t -= dt
	if _spot_t > 0.0 or player == null or not player.alive:
		return
	_spot_t = 0.1
	for o in agents:
		if o.team != player.team and o.alive and visible_point(player, o, 0.45) != Vector3.INF:
			report_enemy(player.team, o)


func _emit(kind: String, data: Dictionary) -> void:
	event.emit(kind, data)
