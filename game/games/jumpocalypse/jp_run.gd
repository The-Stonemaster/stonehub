class_name JPRun
extends RefCounted
## Ein Lauf in Jumpocalypse – komplette Spiellogik ohne Darstellung (fester Takt 90 Hz, `step()`).
## Die Darstellung liest die Felder; Klänge und Einblendungen kommen über die Ereignisliste `events`.
##
## Regeln (Entscheidungen Leon, 02.12.2026):
##   - Manueller Sprung: A springt, gehalten höher (geringere Schwerkraft beim Steigen), mit Anlauf höher.
##     Sprinten mit X/RB/RT. Plattformen sind von unten durchspringbar, Runter + A lässt durchfallen.
##   - 3 Herzen (je nach Figur 2–4). Gegner, Dornen, Trümmer und Nebel kosten ein Herz.
##     Ein Absturz (unter den Bildrand fallen) kostet ein Herz; danach geht es auf einer sicheren
##     Plattform im Bild weiter. Ohne Herzen ist der Lauf vorbei.
##   - Erschwernisse: steigender Giftnebel, Mutanten und Krähen, tückische Plattformen
##     (Bröckelbalkon, Rostgerüst, Kranhaken, Lastenkorb, Rankenbrücke), Wetter und Ereignisse
##     (Sturmböen, Trümmerregen, Stromausfall).
## Die Kamera fährt nur nach oben.

const D = preload("res://games/jumpocalypse/jp_defs.gd")
const T := 16

var gen := JPGen.new()
var ev_rng := RandomNumberGenerator.new()
var seed_value := 0
var chara: Dictionary = {}
var time := 0.0
var over := false
var death_t := 0.0
var events: Array[Dictionary] = []
var snap_view := false        ## Figur wurde versetzt – Darstellung nicht zwischen alt und neu interpolieren

# --- Figur ------------------------------------------------------------------------------
var pos := Vector2.ZERO       ## Mitte der Füße
var prev_pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := 1
var on_ground := true
var ground_id := 0            ## Plattform unter den Füßen (-2 = Kiste, 0 = keine)
var hearts := 3
var max_hearts := 3
var invuln := 0.0
var shield := false
var boots_t := 0.0
var rocket_t := 0.0
var mask_t := 0.0
var half_w := D.HALF_W
var height := D.HEIGHT
var skidding := false
var hovering := false
var _coyote := 0.0
var _buffer := 0.0
var _drop_t := 0.0
var _drop_id := -1
var _double_used := false
var _hover_left := 0.0
var _fog_in := 0.0
var stomp_chain := 0
var best_chain := 0
var air_time := 0.0

# --- Eingaben (pro Takt vom Spiel bzw. vom Bot gesetzt) ----------------------------------
var in_x := 0.0
var in_run := false
var in_jump_pressed := false
var in_jump_held := false
var in_down := false

# --- Kamera, Nebel, Fortschritt ---------------------------------------------------------
var cam_top := 0.0
var prev_cam_top := 0.0
var fog_y := D.FOG_START_Y
var prev_fog_y := D.FOG_START_Y
var fog_active := false
var max_m := 0
var caps := 0
var kills := 0
var kill_pts := 0
var bonus_pts := 0
var falls := 0
var hits := 0
var next_milestone := 100
var zone := 0

# --- Welt -------------------------------------------------------------------------------
var platforms: Array[Dictionary] = []
var foes: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var crates: Array[Dictionary] = []
var springs: Array[Dictionary] = []
var debris: Array[Dictionary] = []
var _next_id := 1

# --- Ereignisse ---------------------------------------------------------------------------
var ev := D.Ev.NONE
var ev_phase := 0             ## 0 nichts, 1 Warnung, 2 läuft
var ev_t := 0.0
var ev_dir := 1
var ev_cool := 14.0
var last_ev := D.Ev.NONE
var crow_cool := 8.0
var dark := 0.0               ## Stromausfall 0..1
var flash := 0.0              ## Blitz (Restzeit)
var _flash_cool := 2.0


func setup(char_id: String, seed_in: int) -> void:
	seed_value = seed_in
	chara = D.character(char_id)
	ev_rng.seed = seed_in * 7919 + 17
	max_hearts = int(chara["hearts"])
	hearts = max_hearts
	if chara.get("small", false):
		half_w = 4.5
		height = 10.0
	pos = Vector2(D.WORLD_W * 0.5, 0.0)
	prev_pos = pos
	cam_top = -D.VIEW_H * 0.85
	prev_cam_top = cam_top
	add_platform(D.Plat.GROUND, D.PLAY_L, 0.0, float(D.PLAY_R - D.PLAY_L), true)
	ground_id = platforms[0]["id"]
	gen.setup(self, seed_in)
	gen.generate_until(cam_top - D.VIEW_H * 1.5)
	_hover_left = D.HOVER_TIME


func height_m() -> int:
	return maxi(0, floori(-pos.y / T))


func score() -> int:
	return max_m * D.PTS_PER_M + caps * D.PTS_CAP + kill_pts + bonus_pts


func difficulty() -> float:
	return D.difficulty(float(max_m))


# --- Aufbau (vom Generator genutzt) --------------------------------------------------------

func add_platform(type: int, x: float, y: float, w: float, main: bool) -> Dictionary:
	var p := {"id": _next_id, "type": type, "x": x, "y": y, "w": w, "main": main,
		"base_x": x, "base_y": y, "px": x, "py": y, "dx": 0.0, "dy": 0.0,
		"state": 0, "t": 0.0, "fall_v": 0.0, "sink": 0.0, "range": 0.0, "speed": 0.0, "phase": 0.0,
		"solid": true, "life": D.RESCUE_LIFE}
	_next_id += 1
	platforms.append(p)
	return p


func add_foe(kind: int, x: float, y: float, plat: Dictionary) -> Dictionary:
	# Richtung und Animationsphase aus der Lage (nicht aus einem Zufall, der von der Spielweise abhängt)
	var f := {"kind": kind, "x": x, "y": y, "px": x, "py": y, "vx": 0.0, "vy": 0.0, "dir": 1 if int(absf(x + y)) % 2 == 0 else -1,
		"plat": plat, "offx": x - (plat["x"] if not plat.is_empty() else 0.0), "dead": false, "dead_t": 0.0,
		"state": 0, "t": 0.0, "anim": fposmod(x * 0.37 - y * 0.11, 10.0)}
	foes.append(f)
	return f


func add_pickup(kind: int, x: float, y: float) -> Dictionary:
	var it := {"kind": kind, "x": x, "y": y, "px": x, "py": y, "base_y": y, "pop": 0.0, "t": fposmod(x * 0.29 - y * 0.13, 6.0)}
	pickups.append(it)
	return it


func add_crate(x: float, y: float, item: int) -> Dictionary:
	var c := {"x": x, "y": y, "item": item, "used": false, "bump": 0.0}
	crates.append(c)
	return c


func add_spring(plat: Dictionary, offx: float) -> Dictionary:
	var s := {"plat": plat, "offx": offx, "squash": 0.0}
	springs.append(s)
	return s


func _emit(t: String, data: Dictionary = {}) -> void:
	data["t"] = t
	events.append(data)


# --- Takt ----------------------------------------------------------------------------------

func step(dt: float) -> void:
	time += dt
	prev_pos = pos
	prev_cam_top = cam_top
	prev_fog_y = fog_y
	snap_view = false
	if over:
		death_t += dt
		vel.y = minf(vel.y + D.GRAV * 0.55 * dt, D.MAX_FALL)
		pos += vel * dt
		_update_platforms(dt)
		_update_foes(dt)
		return
	_update_platforms(dt)
	_player_step(dt)
	_update_foes(dt)
	_update_pickups(dt)
	_update_debris(dt)
	_update_events(dt)
	_update_fog(dt)
	_update_camera(dt)
	_progress()
	if not over and pos.y - height > cam_top + D.VIEW_H + 8.0:
		_fall_out()
	gen.generate_until(cam_top - D.VIEW_H * 1.2)
	_cleanup()


# --- Plattformen ---------------------------------------------------------------------------

func is_solid(p: Dictionary) -> bool:
	return p["solid"]


func vine_cycle() -> float:
	return D.VINE_ON + D.VINE_WARN + D.VINE_OFF + D.VINE_GROW


func _update_platforms(dt: float) -> void:
	for p: Dictionary in platforms:
		p["px"] = p["x"]
		p["py"] = p["y"]
		match int(p["type"]):
			D.Plat.HOOK:
				p["x"] = p["base_x"] + sin(time * p["speed"] + p["phase"]) * p["range"]
			D.Plat.LIFT:
				p["y"] = p["base_y"] + sin(time * p["speed"] + p["phase"]) * p["range"]
			D.Plat.CRUMBLE, D.Plat.RESCUE:
				if p["type"] == D.Plat.RESCUE and p["state"] == 0:
					p["life"] -= dt
					if p["life"] <= 0.0:
						p["state"] = 1
						p["t"] = D.CRUMBLE_DELAY * 0.5
				if p["state"] == 1:
					p["t"] += dt
					if p["t"] >= D.CRUMBLE_DELAY:
						p["state"] = 2
						p["solid"] = false
						_emit("crumble", {"x": p["x"] + p["w"] * 0.5, "y": p["y"]})
				elif p["state"] == 2:
					p["fall_v"] = minf(p["fall_v"] + 700.0 * dt, 420.0)
					p["y"] += p["fall_v"] * dt
			D.Plat.SCAFFOLD:
				var loaded: bool = on_ground and ground_id == p["id"]
				if loaded:
					p["sink"] = minf(p["sink"] + D.SCAFFOLD_SINK * dt, D.SCAFFOLD_MAX)
				else:
					p["sink"] = maxf(p["sink"] - D.SCAFFOLD_RISE * dt, 0.0)
				p["y"] = p["base_y"] + p["sink"]
			D.Plat.VINE:
				var c := fposmod(time + p["phase"], vine_cycle())
				# Botanikerin: Ranke bleibt unter ihr stehen
				if chara.get("botanist", false) and on_ground and ground_id == p["id"] and c >= D.VINE_ON - 0.05 and c < D.VINE_ON + D.VINE_WARN:
					p["phase"] -= dt
					c = fposmod(time + p["phase"], vine_cycle())
				var was: bool = p["solid"]
				p["solid"] = c < D.VINE_ON + D.VINE_WARN
				p["t"] = c
				if was and not p["solid"]:
					_emit("vine_off", {"x": p["x"] + p["w"] * 0.5, "y": p["y"]})
		p["dx"] = p["x"] - p["px"]
		p["dy"] = p["y"] - p["py"]


func platform_by_id(id: int) -> Dictionary:
	for p: Dictionary in platforms:
		if p["id"] == id:
			return p
	return {}


func vine_state(p: Dictionary) -> int:
	## 0 fest, 1 welkt (fest), 2 eingezogen, 3 wächst
	var c: float = p["t"]
	if c < D.VINE_ON:
		return 0
	if c < D.VINE_ON + D.VINE_WARN:
		return 1
	if c < D.VINE_ON + D.VINE_WARN + D.VINE_OFF:
		return 2
	return 3


# --- Figur ---------------------------------------------------------------------------------

func body_rect(p: Vector2 = pos) -> Rect2:
	return Rect2(p.x - half_w, p.y - height, half_w * 2.0, height)


func _player_step(dt: float) -> void:
	invuln = maxf(invuln - dt, 0.0)
	boots_t = maxf(boots_t - dt, 0.0)
	mask_t = maxf(mask_t - dt, 0.0)
	_coyote = maxf(_coyote - dt, 0.0)
	_buffer = maxf(_buffer - dt, 0.0)
	_drop_t = maxf(_drop_t - dt, 0.0)
	var rocket_before := rocket_t
	rocket_t = maxf(rocket_t - dt, 0.0)
	if rocket_before > 0.0 and rocket_t <= 0.0:
		invuln = maxf(invuln, 0.6)
		_emit("rocket_end")

	# Mitfahren auf beweglichen Plattformen
	if on_ground and ground_id > 0:
		var gp := platform_by_id(ground_id)
		if not gp.is_empty() and gp["solid"]:
			pos += Vector2(gp["dx"], gp["dy"])

	var ix := in_x
	if absf(ix) > 0.1:
		facing = 1 if ix > 0.0 else -1

	# --- waagerecht
	var vmax: float = (D.RUN if in_run else D.WALK) * chara["run"]
	var target := ix * vmax
	skidding = false
	if on_ground:
		if absf(ix) < 0.1:
			vel.x = move_toward(vel.x, 0.0, D.DECEL * dt)
		elif signf(ix) != signf(vel.x) and absf(vel.x) > 20.0:
			vel.x = move_toward(vel.x, target, D.SKID * dt)
			skidding = true
		else:
			vel.x = move_toward(vel.x, target, D.ACC_GROUND * dt)
	elif absf(ix) > 0.1:
		vel.x = move_toward(vel.x, target, D.ACC_AIR * float(chara["air"]) * dt)
	var gust_drift := 0.0
	if ev == D.Ev.GUST and ev_phase == 2:
		if on_ground:
			gust_drift = ev_dir * D.GUST_GROUND * float(chara["gust"])   # am Boden: gleichmäßiges Schieben
		else:
			vel.x += ev_dir * D.GUST_FORCE * float(chara["gust"]) * dt

	# --- Sprung
	if in_jump_pressed:
		_buffer = D.JUMP_BUFFER
	if _buffer > 0.0 and rocket_t <= 0.0:
		if on_ground or _coyote > 0.0:
			var gp2 := platform_by_id(ground_id) if on_ground and ground_id > 0 else {}
			if in_down and on_ground and not gp2.is_empty() and gp2["type"] != D.Plat.GROUND:
				_drop_id = ground_id
				_drop_t = D.DROP_TIME
				on_ground = false
				_buffer = 0.0
				pos.y += 1.0
				_emit("drop")
			else:
				_jump(1.0)
				_emit("jump")
		elif chara.get("double", false) and not _double_used and in_jump_pressed:
			_double_used = true
			_jump(0.9)
			_emit("double")

	# --- senkrecht
	hovering = false
	if rocket_t > 0.0:
		vel.y = -D.ROCKET_V
	else:
		var g := D.GRAV_HOLD if (vel.y < 0.0 and in_jump_held) else D.GRAV
		vel.y = minf(vel.y + g * dt, D.MAX_FALL)
		if chara.get("hover", false) and not on_ground and in_jump_held and vel.y > D.HOVER_FALL and _hover_left > 0.0:
			vel.y = D.HOVER_FALL
			_hover_left -= dt
			hovering = true

	var was_ground := on_ground
	var fall_speed := vel.y
	_move_x((vel.x + gust_drift) * dt)
	_move_y(vel.y * dt)

	if was_ground and not on_ground and vel.y >= 0.0:
		_coyote = D.COYOTE
	if on_ground and not was_ground:
		stomp_chain = 0
		_double_used = false
		_hover_left = D.HOVER_TIME
		if fall_speed > 150.0:
			_emit("land", {"x": pos.x, "y": pos.y})
		var gp3 := platform_by_id(ground_id) if ground_id > 0 else {}
		if not gp3.is_empty() and (gp3["type"] == D.Plat.CRUMBLE) and gp3["state"] == 0:
			gp3["state"] = 1
			gp3["t"] = 0.0
			_emit("crumble_start", {"x": gp3["x"] + gp3["w"] * 0.5, "y": gp3["y"]})
		elif not gp3.is_empty() and gp3["type"] == D.Plat.SCAFFOLD:
			_emit("creak")
	air_time = 0.0 if on_ground else air_time + dt


func _jump(k: float) -> void:
	var v := (D.JUMP_V + D.JUMP_RUN_BONUS * absf(vel.x)) * float(chara["jump"]) * k
	if boots_t > 0.0:
		v *= D.BOOTS_JUMP
	vel.y = -v
	on_ground = false
	_coyote = 0.0
	_buffer = 0.0


func _move_x(dx: float) -> void:
	pos.x += dx
	if pos.x - half_w < D.PLAY_L:
		pos.x = D.PLAY_L + half_w
		vel.x = maxf(vel.x, 0.0)
	elif pos.x + half_w > D.PLAY_R:
		pos.x = D.PLAY_R - half_w
		vel.x = minf(vel.x, 0.0)
	if rocket_t > 0.0:
		return
	var r := body_rect()
	for c: Dictionary in crates:
		var cr := Rect2(c["x"], c["y"], T, T)
		if r.intersects(cr):
			if dx > 0.0 or (dx == 0.0 and pos.x < cr.get_center().x):
				pos.x = cr.position.x - half_w - 0.01
				vel.x = minf(vel.x, 0.0)
			else:
				pos.x = cr.end.x + half_w + 0.01
				vel.x = maxf(vel.x, 0.0)
			r = body_rect()


func _move_y(dy: float) -> void:
	var feet_before := pos.y
	pos.y += dy
	on_ground = false
	if dy < 0.0:
		# Kopf an einer Kiste
		var r := body_rect()
		for c: Dictionary in crates:
			var cr := Rect2(c["x"], c["y"], T, T)
			if r.intersects(cr) and feet_before - height >= cr.end.y - 1.0:
				_bump_crate(c)
				if rocket_t <= 0.0:
					pos.y = cr.end.y + height + 0.01
					vel.y = 0.0
				break
		return
	if rocket_t > 0.0:
		return
	# Matratze vor der Plattform darunter
	for s: Dictionary in springs:
		var sp: Dictionary = s["plat"]
		if not sp["solid"]:
			continue
		var sx: float = sp["x"] + s["offx"]
		var top: float = sp["y"] - 6.0
		if feet_before <= top + 0.5 + maxf(sp["dy"], 0.0) and pos.y >= top and pos.x + half_w > sx and pos.x - half_w < sx + 16.0:
			pos.y = top
			vel.y = -D.SPRING_V
			s["squash"] = 0.25
			stomp_chain = 0
			_double_used = false
			_hover_left = D.HOVER_TIME
			_emit("spring", {"x": sx + 8.0, "y": top})
			return
	# Plattformen (von oben fest) und Kisten (oben)
	var best_top := INF
	var best_id := 0
	for p: Dictionary in platforms:
		if not p["solid"]:
			continue
		if _drop_t > 0.0 and p["id"] == _drop_id:
			continue
		var top2: float = p["y"]
		var old_top: float = p["py"]
		if feet_before <= maxf(top2, old_top) + 0.5 and pos.y >= top2 and pos.x + half_w > p["x"] and pos.x - half_w < p["x"] + p["w"]:
			if top2 < best_top:
				best_top = top2
				best_id = p["id"]
	for c: Dictionary in crates:
		var ct: float = c["y"]
		if feet_before <= ct + 0.5 and pos.y >= ct and pos.x + half_w > c["x"] and pos.x - half_w < c["x"] + T:
			if ct < best_top:
				best_top = ct
				best_id = -2
	if best_id != 0:
		pos.y = best_top
		vel.y = 0.0
		on_ground = true
		ground_id = best_id


func _bump_crate(c: Dictionary) -> void:
	c["bump"] = 0.18
	if c["used"]:
		_emit("bump")
		return
	c["used"] = true
	var cx: float = c["x"] + T * 0.5
	if c["item"] == D.Item.CAP:
		caps += 5
		_emit("crate_caps", {"x": cx, "y": c["y"]})
	else:
		var it := add_pickup(c["item"], cx, c["y"] - 10.0)
		it["pop"] = 0.3
		_emit("crate_item", {"x": cx, "y": c["y"], "item": c["item"]})


# --- Schaden, Absturz, Neustart ------------------------------------------------------------

func hurt(from_x: float, source: String) -> void:
	if over or invuln > 0.0 or rocket_t > 0.0:
		return
	if shield:
		shield = false
		invuln = 1.0
		_emit("shield", {"x": pos.x, "y": pos.y})
		return
	hearts -= 1
	hits += 1
	invuln = D.HURT_INVULN
	var dir := -1.0 if from_x > pos.x else 1.0
	vel = Vector2(dir * D.HURT_KNOCK.x, D.HURT_KNOCK.y)
	on_ground = false
	_emit("hurt", {"x": pos.x, "y": pos.y, "src": source})
	if hearts <= 0:
		_die()


func _fall_out() -> void:
	hearts -= 1
	falls += 1
	_emit("fall", {"x": pos.x})
	if hearts <= 0:
		pos.y = cam_top + D.VIEW_H + 20.0
		_die()
		return
	_respawn()


func _die() -> void:
	hearts = 0
	over = true
	death_t = 0.0
	vel = Vector2(0.0, -240.0)
	rocket_t = 0.0
	_emit("death", {"x": pos.x, "y": pos.y})


## Auf einer sicheren Plattform im Bild weitermachen: bevorzugt fester Hauptweg ohne Gegner, über dem Nebel.
## Gibt es keine, erscheint ein Rettungsbrett knapp unter der nächsten Hauptplattform (hält 6 s).
func _respawn() -> void:
	var want := cam_top + D.VIEW_H * D.PLAYER_SCREEN
	var best: Dictionary = {}
	for pass_i in 3:
		var best_d := INF
		for p: Dictionary in platforms:
			var t: int = p["type"]
			if t != D.Plat.STEEL and t != D.Plat.BALCONY and t != D.Plat.GROUND:
				continue
			if pass_i < 2 and not p["main"]:
				continue
			var y: float = p["y"]
			if y < cam_top + 60.0 or y > cam_top + D.VIEW_H - 24.0 or y > fog_y - D.FOG_RESPAWN_GAP:
				continue
			if pass_i == 0 and _has_foe(p):
				continue
			var dd := absf(y - want)
			if dd < best_d:
				best_d = dd
				best = p
		if not best.is_empty():
			break
	if best.is_empty():
		# Rettungsbrett unter der untersten Hauptplattform im oberen Bildteil
		var ref: Dictionary = {}
		for p: Dictionary in platforms:
			if p["main"] and p["y"] > cam_top + 30.0 and p["y"] < want:
				if ref.is_empty() or p["y"] > ref["y"]:
					ref = p
		var ry := roundf(want)
		var rx := D.WORLD_W * 0.5 - 32.0
		if not ref.is_empty():
			ry = minf(ry, ref["y"] + 36.0)
			rx = clampf(ref["x"] + ref["w"] * 0.5 - 32.0, D.PLAY_L, D.PLAY_R - 64.0)
		best = add_platform(D.Plat.RESCUE, rx, ry, 64.0, false)
		_emit("rescue")
	var x: float = best["x"] + best["w"] * 0.5
	if best["type"] == D.Plat.GROUND:
		x = D.WORLD_W * 0.5
	pos = Vector2(x, best["y"])
	vel = Vector2.ZERO
	on_ground = true
	ground_id = best["id"]
	invuln = D.RESPAWN_INVULN
	stomp_chain = 0
	_double_used = false
	_hover_left = D.HOVER_TIME
	fog_y = maxf(fog_y, pos.y + D.FOG_RESPAWN_GAP)
	snap_view = true
	prev_pos = pos
	_emit("respawn", {"x": pos.x, "y": pos.y})


func _has_foe(p: Dictionary) -> bool:
	for f: Dictionary in foes:
		if not f["dead"] and f["kind"] != D.Foe.CROW and f["plat"].get("id", -1) == p["id"]:
			return true
	return false


# --- Gegner --------------------------------------------------------------------------------

func foe_rect(f: Dictionary) -> Rect2:
	match int(f["kind"]):
		D.Foe.MUTANT:
			return Rect2(f["x"], f["y"] - 12.0, 12.0, 12.0)
		D.Foe.THORN:
			return Rect2(f["x"], f["y"] - 10.0, 12.0, 10.0)
		_:
			return Rect2(f["x"] - 7.0, f["y"] - 5.0, 14.0, 10.0)


func _update_foes(dt: float) -> void:
	var d := difficulty()
	for f: Dictionary in foes:
		f["px"] = f["x"]
		f["py"] = f["y"]
		f["anim"] += dt
		if f["dead"]:
			f["dead_t"] += dt
			f["vy"] = minf(f["vy"] + 900.0 * dt, 400.0)
			f["y"] += f["vy"] * dt
			continue
		var plat: Dictionary = f["plat"]
		match int(f["kind"]):
			D.Foe.MUTANT:
				if plat["solid"]:
					var sp := D.MUTANT_SPEED + float(max_m) * D.MUTANT_SPEED_PER_M
					sp = minf(sp, 48.0)
					f["offx"] += f["dir"] * sp * dt
					if f["offx"] < 1.0:
						f["offx"] = 1.0
						f["dir"] = 1
					elif f["offx"] > plat["w"] - 13.0:
						f["offx"] = plat["w"] - 13.0
						f["dir"] = -1
					f["x"] = plat["x"] + f["offx"]
					f["y"] = plat["y"]
				else:
					f["vy"] = minf(f["vy"] + 900.0 * dt, 400.0)
					f["y"] += f["vy"] * dt
			D.Foe.THORN:
				f["x"] = plat["x"] + f["offx"]
				f["y"] = plat["y"]
			D.Foe.CROW:
				_crow_step(f, dt, d)
	if over:
		return
	var body := body_rect()
	var prev_feet := prev_pos.y
	for f: Dictionary in foes:
		if f["dead"]:
			continue
		var r := foe_rect(f)
		if not body.intersects(r):
			continue
		if rocket_t > 0.0:
			_kill(f, false)
		elif f["kind"] == D.Foe.THORN:
			if not chara.get("botanist", false):
				hurt(r.get_center().x, "thorn")
		elif vel.y > 0.0 and prev_feet <= r.position.y + 5.0:
			_kill(f, true)
		else:
			hurt(r.get_center().x, "crow" if f["kind"] == D.Foe.CROW else "mutant")
		body = body_rect()


func _crow_step(f: Dictionary, dt: float, d: float) -> void:
	f["t"] += dt
	match int(f["state"]):
		0:  # fliegen
			f["x"] += f["dir"] * (D.CROW_SPEED + d * 24.0) * dt
			f["y"] += sin(f["anim"] * 5.0) * 10.0 * dt
			var dx: float = pos.x - f["x"]
			if f["t"] > 0.6 and absf(dx) < 80.0 and pos.y > f["y"] + 8.0 and signf(dx) == f["dir"] and not over:
				f["state"] = 1
				f["t"] = 0.0
				var to := (pos - Vector2(0.0, height * 0.5) - Vector2(f["x"], f["y"])).normalized()
				f["vx"] = to.x * (D.CROW_DIVE + d * 30.0)
				f["vy"] = to.y * (D.CROW_DIVE + d * 30.0)
				_emit("caw", {"x": f["x"], "y": f["y"]})
		1:  # Sturzflug
			f["x"] += f["vx"] * dt
			f["y"] += f["vy"] * dt
			if f["t"] > D.CROW_DIVE_TIME:
				f["state"] = 2
				f["t"] = 0.0
		2:  # wieder hoch und weiter
			f["x"] += f["dir"] * (D.CROW_SPEED + d * 24.0) * dt
			f["y"] -= 50.0 * dt
			if f["t"] > 1.2:
				f["state"] = 3
		_:
			f["x"] += f["dir"] * (D.CROW_SPEED + d * 24.0) * dt


func _kill(f: Dictionary, stomped: bool) -> void:
	f["dead"] = true
	f["dead_t"] = 0.0
	f["vy"] = -120.0
	kills += 1
	var base := D.PTS_CROW if f["kind"] == D.Foe.CROW else D.PTS_MUTANT
	if stomped:
		stomp_chain += 1
		best_chain = maxi(best_chain, stomp_chain)
		vel.y = -(D.STOMP_BOUNCE_HOLD if in_jump_held else D.STOMP_BOUNCE)
		on_ground = false
		_double_used = false
		_hover_left = D.HOVER_TIME
	var pts := base * maxi(stomp_chain, 1)
	kill_pts += pts
	_emit("stomp", {"x": f["x"], "y": f["y"], "pts": pts, "chain": stomp_chain, "kind": f["kind"]})


# --- Gegenstände ---------------------------------------------------------------------------

func _update_pickups(dt: float) -> void:
	var body := body_rect()
	var magnet: bool = chara.get("magnet", false)
	var center := pos - Vector2(0.0, height * 0.5)
	for it: Dictionary in pickups:
		it["px"] = it["x"]
		it["py"] = it["y"]
		it["t"] += dt
		if it["pop"] > 0.0:
			it["pop"] = maxf(it["pop"] - dt, 0.0)
			it["y"] -= 40.0 * dt
			it["base_y"] = it["y"]
		elif magnet and it["kind"] == D.Item.CAP and not over:
			var to: Vector2 = center - Vector2(it["x"], it["y"])
			if to.length() < D.MAGNET_R:
				var step_v := to.normalized() * minf(to.length(), 160.0 * dt)
				it["x"] += step_v.x
				it["y"] += step_v.y
				it["base_y"] = it["y"]
	if over:
		return
	var keep: Array[Dictionary] = []
	for it: Dictionary in pickups:
		if it["pop"] <= 0.0 and body.intersects(Rect2(it["x"] - 6.0, it["y"] - 6.0, 12.0, 12.0)):
			_collect(it)
		else:
			keep.append(it)
	pickups = keep


func _collect(it: Dictionary) -> void:
	var k: int = it["kind"]
	match k:
		D.Item.CAP:
			caps += 1
		D.Item.CAN:
			if hearts < max_hearts:
				hearts += 1
			else:
				bonus_pts += D.PTS_FULL_CAN
		D.Item.BOOTS:
			boots_t = D.BOOTS_TIME
		D.Item.ROCKET:
			rocket_t = D.ROCKET_TIME
			on_ground = false
		D.Item.MASK:
			mask_t = D.MASK_TIME
		D.Item.LID:
			shield = true
	_emit("pickup", {"x": it["x"], "y": it["y"], "item": k})


# --- Trümmer -------------------------------------------------------------------------------

func _update_debris(dt: float) -> void:
	var body := body_rect()
	var keep: Array[Dictionary] = []
	for b: Dictionary in debris:
		b["px"] = b["x"]
		b["py"] = b["y"]
		b["t"] += dt
		match int(b["state"]):
			0:
				if b["t"] >= b["delay"]:
					b["state"] = 1
					b["t"] = 0.0
					_emit("debris_warn", {"x": b["x"]})
			1:
				if b["t"] >= D.DEBRIS_WARN:
					b["state"] = 2
					b["y"] = cam_top - 20.0
					b["py"] = b["y"]
					b["vy"] = 90.0
					_emit("debris_fall", {"x": b["x"]})
			2:
				b["vy"] = minf(b["vy"] + 650.0 * dt, 360.0)
				b["y"] += b["vy"] * dt
				b["rot"] += dt * 6.0 * b["spin"]
				if not over and body.intersects(Rect2(b["x"] - 6.0, b["y"] - 6.0, 12.0, 12.0)):
					hurt(b["x"], "debris")
		if b["state"] < 2 or b["y"] < cam_top + D.VIEW_H + 40.0:
			keep.append(b)
	debris = keep


# --- Ereignisse ----------------------------------------------------------------------------

func _update_events(dt: float) -> void:
	var d := difficulty()
	# Krähen
	if max_m >= D.CROWS_FROM:
		crow_cool -= dt
		if crow_cool <= 0.0:
			_spawn_crow()
			crow_cool = lerpf(16.0, 6.0, d) * ev_rng.randf_range(0.7, 1.3)
	# Wetter
	match ev_phase:
		0:
			ev_cool -= dt
			if ev_cool <= 0.0:
				_start_event()
		1:
			ev_t += dt
			var warn := {D.Ev.GUST: D.GUST_WARN, D.Ev.DEBRIS: 0.0, D.Ev.BLACKOUT: D.BLACKOUT_WARN}
			if ev_t >= float(warn.get(ev, 0.0)):
				ev_phase = 2
				ev_t = 0.0
				_emit("ev_start", {"ev": ev, "dir": ev_dir})
		2:
			ev_t += dt
			var dur := {D.Ev.GUST: D.GUST_TIME, D.Ev.DEBRIS: D.DEBRIS_TIME, D.Ev.BLACKOUT: D.BLACKOUT_TIME}
			if ev == D.Ev.BLACKOUT:
				_flash_cool -= dt
				if _flash_cool <= 0.0:
					flash = 0.18
					_flash_cool = ev_rng.randf_range(2.2, 3.8)
					_emit("thunder")
			if ev_t >= float(dur.get(ev, 1.0)):
				_emit("ev_end", {"ev": ev})
				last_ev = ev
				ev = D.Ev.NONE
				ev_phase = 0
				ev_cool = lerpf(15.0, 7.0, d) * ev_rng.randf_range(0.8, 1.25)
	flash = maxf(flash - dt, 0.0)
	var want_dark := 1.0 if (ev == D.Ev.BLACKOUT and ev_phase == 2) else 0.0
	dark = move_toward(dark, want_dark, dt * (2.5 if want_dark > dark else 1.5))


func _start_event() -> void:
	var opts: Array[int] = []
	if max_m >= D.DEBRIS_FROM:
		opts.append(D.Ev.DEBRIS)
	if max_m >= D.GUST_FROM:
		opts.append(D.Ev.GUST)
	if max_m >= D.BLACKOUT_FROM:
		opts.append(D.Ev.BLACKOUT)
	if opts.is_empty():
		ev_cool = 3.0
		return
	var pick: int = opts[ev_rng.randi_range(0, opts.size() - 1)]
	if pick == last_ev and opts.size() > 1:
		pick = opts[ev_rng.randi_range(0, opts.size() - 1)]
	ev = pick
	ev_phase = 1
	ev_t = 0.0
	ev_dir = 1 if ev_rng.randf() < 0.5 else -1
	if ev == D.Ev.DEBRIS:
		var n := 3 + int(roundf(difficulty() * 3.0))
		for i in n:
			var x := ev_rng.randf_range(D.PLAY_L + 10.0, D.PLAY_R - 10.0)
			debris.append({"x": x, "y": cam_top - 20.0, "px": x, "py": cam_top - 20.0, "vy": 0.0, "t": 0.0,
				"delay": ev_rng.randf_range(0.0, 1.8), "state": 0, "rot": 0.0, "spin": ev_rng.randf_range(-1.0, 1.0),
				"shape": ev_rng.randi_range(0, 2)})
	_emit("ev_warn", {"ev": ev, "dir": ev_dir})


func _spawn_crow() -> void:
	var dir := 1 if ev_rng.randf() < 0.5 else -1
	var x := -12.0 if dir > 0 else D.WORLD_W + 12.0
	var y := cam_top + ev_rng.randf_range(24.0, 110.0)
	var f := add_foe(D.Foe.CROW, x, y, {})
	f["dir"] = dir
	_emit("crow", {"dir": dir})


# --- Nebel, Kamera, Fortschritt ------------------------------------------------------------

func fog_speed() -> float:
	return D.FOG_SPEED + minf(float(max_m), D.FOG_MAX_M) * D.FOG_SPEED_PER_M


func _update_fog(dt: float) -> void:
	if not fog_active and (time >= D.FOG_DELAY or max_m >= 10):
		fog_active = true
		_emit("fog_start")
	if fog_active:
		fog_y -= fog_speed() * dt
		fog_y = minf(fog_y, cam_top + D.VIEW_H + D.FOG_BAND)
	if over:
		return
	if pos.y > fog_y + 4.0 and rocket_t <= 0.0:
		_fog_in += dt
		var delay := D.BOTANIST_FOG_DELAY if chara.get("botanist", false) else 0.0
		if mask_t <= 0.0 and _fog_in >= delay and invuln <= 0.0:
			hearts -= 1
			hits += 1
			invuln = D.FOG_TICK
			if vel.y > -150.0:
				vel.y = -170.0
				on_ground = false
			_emit("fog_hurt", {"x": pos.x, "y": pos.y})
			if hearts <= 0:
				_die()
	else:
		_fog_in = 0.0


func in_fog() -> bool:
	return pos.y > fog_y + 4.0


func _update_camera(dt: float) -> void:
	var target := pos.y - D.VIEW_H * D.PLAYER_SCREEN
	if target < cam_top:
		var rate := 10.0 if rocket_t > 0.0 else 6.0
		cam_top += (target - cam_top) * (1.0 - exp(-rate * dt))


func _progress() -> void:
	var m := height_m()
	if m > max_m:
		max_m = m
	while max_m >= next_milestone:
		bonus_pts += D.PTS_MILESTONE
		_emit("milestone", {"m": next_milestone})
		next_milestone += 100
	var z := D.zone_index(float(max_m))
	if z != zone:
		zone = z
		_emit("zone", {"zone": z})


func _cleanup() -> void:
	var limit := cam_top + D.VIEW_H + 140.0
	var keep_p: Array[Dictionary] = []
	for p: Dictionary in platforms:
		if p["y"] < limit or p["id"] == ground_id and on_ground:
			keep_p.append(p)
	platforms = keep_p
	var keep_f: Array[Dictionary] = []
	for f: Dictionary in foes:
		var gone: bool = f["y"] > limit or (f["dead"] and f["dead_t"] > 1.5)
		if f["kind"] == D.Foe.CROW and (f["x"] < -40.0 or f["x"] > D.WORLD_W + 40.0) and f["t"] > 1.0:
			gone = true
		if not gone:
			keep_f.append(f)
	foes = keep_f
	var keep_i: Array[Dictionary] = []
	for it: Dictionary in pickups:
		if it["y"] < limit:
			keep_i.append(it)
	pickups = keep_i
	var keep_c: Array[Dictionary] = []
	for c: Dictionary in crates:
		c["bump"] = maxf(c["bump"] - D.DT, 0.0)
		if c["y"] < limit:
			keep_c.append(c)
	crates = keep_c
	var alive := {}
	for p: Dictionary in platforms:
		alive[p["id"]] = true
	var keep_s: Array[Dictionary] = []
	for s: Dictionary in springs:
		s["squash"] = maxf(s["squash"] - D.DT, 0.0)
		if alive.has(s["plat"]["id"]):
			keep_s.append(s)
	springs = keep_s
