class_name SKRace
extends Node
## Ein Rennen (Logik ohne Grafik): 8 Karts (oder 1 im Zeitfahren), Countdown mit Raketenstart und
## Fehlstart, Runden, Platzierung, Windschatten, Stöße nach Gewicht, Item-Kisten und Münzen, Items und
## ihre Objekte (SKItems), Gefahren der Strecke (SKHazards), Ziel. Läuft im festen Takt (90 Hz).
## auto_step = false: Tests rufen step() selbst auf.

signal finished_race
signal kart_finished(kart: SKKart)

enum Phase { INTRO, COUNTDOWN, RACE, DONE }

const COUNTDOWN := 4.0          ## „3“ ab 3,0 s, „2“ ab 2,0, „1“ ab 1,0, LOS bei 0
const ROCKET_LO := 0.55         ## Gas zum ersten Mal zwischen diesen Restzeiten → Raketenstart
const ROCKET_HI := 1.15
const STALL_BEFORE := 1.9       ## Gas schon vorher gedrückt (und gehalten) → Motor säuft ab
const BOX_RESPAWN := 2.4
const COIN_RESPAWN := 14.0
const ROULETTE := 2.1
const SLIP_DIST := 14.0
const SLIP_TIME := 1.5

var track: SKTrack
var world: SKWorld
var karts: Array[SKKart] = []
var order: Array[SKKart] = []         ## nach Platz sortiert
var objs: Array[SKItems.Obj] = []
var boxes: Array[Dictionary] = []     ## {pos, t (Rest bis wieder da), temp}
var coins: Array[Dictionary] = []     ## {pos, t}
var hazards: SKHazards
var mode := "vs"                      ## gp, vs, tt
var class_id := "150"
var laps := SKDefs.LAPS
var phase := Phase.INTRO
var countdown := COUNTDOWN
var time := 0.0
var player: SKKart
var auto_step := true
var events: Array[Dictionary] = []    ## für Ton und Effekte: {"type", "pos", "kart"}
var rng := RandomNumberGenerator.new()
var rain_t := 0.0                     ## Sturmstein: Regen sichtbar
var quake_t := 0.0                    ## Bebenblock: Countdown
var quake_owner: SKKart
var finish_count := 0
var tick := 0
var tick_us: Array[int] = []
var ghost_rec: SKGhost                ## Zeitfahren: Aufnahme
var ghost_play: SKGhost               ## Zeitfahren: bester Lauf


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _exit_tree() -> void:
	cleanup()


## Löst die gegenseitigen Verweise (Kart ↔ KI, Kart ↔ gehaltene Objekte), damit nach dem Rennen
## nichts im Speicher bleibt.
func cleanup() -> void:
	for k in karts:
		k.ai = null
		k.held.clear()
	for o in objs:
		o.owner = null
		o.target = null
		o.data.clear()
	objs.clear()
	events.clear()
	if hazards != null:
		hazards.race = null


## Startaufstellung. entries: Array von {"char", "kart", "player": bool}; Reihenfolge = Startplatz (0 vorn).
func setup(t: SKTrack, entries: Array, p_mode: String, p_class: String, seed_v := 1) -> void:
	track = t
	world = t.world
	mode = p_mode
	class_id = p_class
	rng.seed = seed_v
	karts.clear()
	for i in entries.size():
		var e: Dictionary = entries[i]
		var k := SKKart.new()
		k.setup(i, str(e["char"]), str(e["kart"]), class_id)
		k.is_player = bool(e.get("player", false))
		var g := t.grid_slot(i)
		k.place_at(world, 0, g.x, g.y)
		k.progress = t.main().s_delta(t.start_s, g.x)
		k.main_s = g.x
		if k.is_player:
			player = k
		else:
			k.ai = SKAI.new(k, self, float(SKDefs.class_def(class_id)["ai"]), i)
		karts.append(k)
	order = karts.duplicate()
	_rank()
	if mode != "tt":
		var m := t.main()
		for b in t.box_slots:
			boxes.append({"pos": m.point(b.x, b.y, 1.0), "t": 0.0, "temp": false, "spin": rng.randf() * TAU})
		for c in t.coin_slots:
			coins.append({"pos": m.point(c.x, c.y, 0.75), "t": 0.0})
	hazards = SKHazards.new()
	hazards.setup(self)
	if mode == "tt" and player != null:
		player.item = "pilz3"
		player.item_count = 3
		ghost_rec = SKGhost.new()
	phase = Phase.INTRO


func start_countdown() -> void:
	phase = Phase.COUNTDOWN
	countdown = COUNTDOWN
	for k in karts:
		k.start_gas_t = -1.0
	events.append({"type": "countdown_start"})


func _physics_process(delta: float) -> void:
	if auto_step and not get_tree().paused:
		step(delta)


func step(dt: float) -> void:
	tick += 1
	var t0 := Time.get_ticks_usec()
	match phase:
		Phase.INTRO:
			return
		Phase.COUNTDOWN:
			_countdown(dt)
			return
	time += dt
	# Eingaben der KI
	for k in karts:
		if k.ai != null and not k.finished:
			(k.ai as SKAI).think(dt)
		elif k.finished and k.ai == null:
			# Spieler nach dem Ziel: KI übernimmt
			k.ai = SKAI.new(k, self, 0.95, k.id)
	# Bewegung
	for k in karts:
		var was_ground := k.on_ground
		k.rubber = (k.ai as SKAI).rubber if k.ai != null and not k.is_player and not k.finished else 1.0
		k.step(dt, world)
		if k.bullet_t > 0.0 or k.tow_t > 0.0:
			SKItems.autopilot(self, k, dt)
		if k.respawn_t <= 0.0 and track.is_water(k.hit.s) and k.events.has("fall"):
			k.splash = true
		SKItems.kart_tick(self, k, dt)
	_collide_karts()
	SKItems.update_objs(self, dt)
	_boxes_coins(dt)
	hazards.step(dt)
	_quake(dt)
	rain_t = maxf(0.0, rain_t - dt)
	_progress()
	_slipstream(dt)
	_collect_events()
	if ghost_rec != null and player != null:
		ghost_rec.record(player, time)
	if tick_us.size() < 30000:
		tick_us.append(Time.get_ticks_usec() - t0)


func _countdown(dt: float) -> void:
	var before := countdown
	countdown -= dt
	for k in karts:
		if k.ai != null:
			(k.ai as SKAI).think_countdown(countdown)
		if k.in_gas and k.start_gas_t < 0.0:
			k.start_gas_t = countdown
		if not k.in_gas:
			k.start_gas_t = -1.0
		# Motor heult im Stand
		k.prev_pos = k.pos
		k.prev_fwd = k.fwd
		k.prev_up = k.up
	for mark in [3.0, 2.0, 1.0]:
		if before > mark and countdown <= mark:
			events.append({"type": "count", "n": int(mark)})
	if countdown <= 0.0:
		phase = Phase.RACE
		events.append({"type": "go"})
		for k in karts:
			k.started = true
			k.lap_start = 0.0
			if k.in_gas and k.start_gas_t >= 0.0:
				if k.start_gas_t >= ROCKET_LO and k.start_gas_t <= ROCKET_HI:
					k.give_boost("rocket", 1.25, 1.32)
					events.append({"type": "rocket", "kart": k, "pos": k.pos})
				elif k.start_gas_t > STALL_BEFORE:
					k.stall_t = 0.9
					events.append({"type": "stall", "kart": k, "pos": k.pos})


func _progress() -> void:
	var L := track.length()
	for k in karts:
		if k.respawn_t > 0.0 or not k.hit.ok:
			continue
		var ms := world.main_s(k.hit.path, k.hit.s)
		var d := track.main().s_delta(k.main_s, ms)
		if absf(d) < 40.0:
			k.progress += d
		k.main_s = ms
		var new_lap := int(floorf(k.progress / L))
		if new_lap > k.lap and not k.finished:
			# Runde geschafft
			k.lap_times.append(time - k.lap_start)
			k.lap_start = time
			k.lap = new_lap
			if k.lap >= laps:
				_finish(k)
			else:
				events.append({"type": "lap", "kart": k, "lap": k.lap})
				if k.lap == laps - 1:
					events.append({"type": "final_lap", "kart": k})
	_rank()


func _finish(k: SKKart) -> void:
	k.finished = true
	k.finish_time = time
	finish_count += 1
	events.append({"type": "finish", "kart": k, "place": k.place})
	kart_finished.emit(k)
	if k.is_player or finish_count >= karts.size():
		if phase != Phase.DONE and (k.is_player or player == null):
			phase = Phase.DONE
			finished_race.emit()


## Rang: Ziel zuerst (nach Zeit), dann nach Fortschritt.
func _rank() -> void:
	order.sort_custom(func(a: SKKart, b: SKKart) -> bool:
		if a.finished and b.finished:
			return a.finish_time < b.finish_time
		if a.finished != b.finished:
			return a.finished
		return a.progress > b.progress)
	for i in order.size():
		order[i].place = i + 1


## Nach dem Ziel des Spielers: Restliche Zeiten hochrechnen (für die Ergebnisliste).
func estimate_rest() -> void:
	var L := track.length()
	for k in karts:
		if k.finished:
			continue
		var left := laps * L - k.progress
		var v := maxf(absf(k.speed), k.vmax * 0.85)
		k.finish_time = time + left / maxf(v, 5.0)
		k.finished = true
	_rank()


# --- Stöße -------------------------------------------------------------------------------------

func _collide_karts() -> void:
	for i in karts.size():
		var a := karts[i]
		if a.respawn_t > 0.0 or a.ghost_t > 0.0:
			continue
		for j in range(i + 1, karts.size()):
			var b := karts[j]
			if b.respawn_t > 0.0 or b.ghost_t > 0.0:
				continue
			var ra := SKKart.RADIUS * a.scale
			var rb := SKKart.RADIUS * b.scale
			var d := b.pos - a.pos
			var dist := d.length()
			if dist > ra + rb or dist < 0.0001:
				continue
			_bump(a, b, d / dist, ra + rb - dist)


func _bump(a: SKKart, b: SKKart, n: Vector3, overlap: float) -> void:
	# Unbesiegbar oder riesig gegen normal: der andere fliegt
	var a_strong := a.star_t > 0.0 or a.bullet_t > 0.0 or a.tow_t > 0.0 or a.mega_t > 0.0
	var b_strong := b.star_t > 0.0 or b.bullet_t > 0.0 or b.tow_t > 0.0 or b.mega_t > 0.0
	if a_strong and not b_strong:
		if b.apply_hit(SKKart.St.FLAT if a.mega_t > 0.0 else SKKart.St.TUMBLE):
			SKItems.drop_item(self, b)
			events.append({"type": "smash", "kart": b, "pos": b.pos})
		return
	if b_strong and not a_strong:
		if a.apply_hit(SKKart.St.FLAT if b.mega_t > 0.0 else SKKart.St.TUMBLE):
			SKItems.drop_item(self, a)
			events.append({"type": "smash", "kart": a, "pos": a.pos})
		return
	if a.small() != b.small():
		var tiny := a if a.small() else b
		if tiny.apply_hit(SKKart.St.FLAT):
			events.append({"type": "smash", "kart": tiny, "pos": tiny.pos})
		return
	# Gewitterwolke wandert weiter
	if a.cloud_t > 0.0 and b.cloud_t <= 0.0:
		b.cloud_t = a.cloud_t
		a.cloud_t = 0.0
		events.append({"type": "cloud_pass", "kart": b, "pos": b.pos})
	elif b.cloud_t > 0.0 and a.cloud_t <= 0.0:
		a.cloud_t = b.cloud_t
		b.cloud_t = 0.0
		events.append({"type": "cloud_pass", "kart": a, "pos": a.pos})
	var ma := a.mass * a.scale
	var mb := b.mass * b.scale
	var tot := ma + mb
	var nh := Vector3(n.x, 0.0, n.z)
	if nh.length_squared() < 1e-6:
		nh = a.right()
	nh = nh.normalized()
	a.pos -= nh * overlap * (mb / tot)
	b.pos += nh * overlap * (ma / tot)
	var rel := (b.vel - a.vel).dot(nh)
	if rel < 0.0:
		var j := -(1.0 + 0.55) * rel / (1.0 / ma + 1.0 / mb)
		a.vel -= nh * (j / ma)
		b.vel += nh * (j / mb)
		# kleiner seitlicher Schubser
		a.vel -= nh * (2.2 * mb / tot)
		b.vel += nh * (2.2 * ma / tot)
		if -rel > 3.0:
			events.append({"type": "bump", "kart": a, "pos": (a.pos + b.pos) / 2.0, "strength": -rel})


# --- Kisten und Münzen -------------------------------------------------------------------------

func _boxes_coins(dt: float) -> void:
	for b in boxes:
		if float(b["t"]) > 0.0:
			b["t"] = float(b["t"]) - dt
			continue
		var bp: Vector3 = b["pos"]
		for k in karts:
			if k.respawn_t > 0.0:
				continue
			if (k.pos + k.up * 0.6).distance_squared_to(bp) < 2.0 * 2.0 * k.scale:
				b["t"] = BOX_RESPAWN if not bool(b["temp"]) else 1e9
				events.append({"type": "box", "kart": k, "pos": bp})
				give_roulette(k)
				break
	for c in coins:
		if float(c["t"]) > 0.0:
			c["t"] = float(c["t"]) - dt
			continue
		var cp: Vector3 = c["pos"]
		for k in karts:
			if k.respawn_t > 0.0:
				continue
			if (k.pos + k.up * 0.5).distance_squared_to(cp) < 1.6 * 1.6:
				c["t"] = COIN_RESPAWN
				add_coins(k, 1)
				break


func add_coins(k: SKKart, n: int) -> void:
	var before := k.coins
	k.coins = clampi(k.coins + n, 0, 10)
	if n > 0:
		k.give_boost("coin", 0.25, 1.06)
		events.append({"type": "coin", "kart": k, "pos": k.pos, "full": before == 10})


## Item-Kiste: Rad dreht sich, Ergebnis nach Platz.
func give_roulette(k: SKKart) -> void:
	if k.item != "" or k.roulette_t > 0.0 or mode == "tt":
		return
	k.roulette_t = ROULETTE
	k.roulette_item = SKItems.roll(self, k)
	events.append({"type": "roulette", "kart": k})


func place_box(pos: Vector3) -> void:
	boxes.append({"pos": pos, "t": 0.0, "temp": true, "spin": 0.0})


# --- Windschatten ----------------------------------------------------------------------------------

func _slipstream(dt: float) -> void:
	for k in karts:
		if k.respawn_t > 0.0 or not k.on_ground or k.speed < 15.0 or k.boost_t > 0.0:
			k.slip_t = maxf(0.0, k.slip_t - dt * 2.0)
			continue
		var found := false
		for o in karts:
			if o == k or o.respawn_t > 0.0:
				continue
			var d := o.pos - k.pos
			var along := d.dot(k.fwd)
			if along < 2.0 or along > SLIP_DIST:
				continue
			var lat := absf(d.dot(k.right()))
			if lat < 1.7 and o.fwd.dot(k.fwd) > 0.85:
				found = true
				break
		if found:
			k.slip_t += dt
			if k.slip_t >= SLIP_TIME:
				k.slip_t = 0.0
				k.give_boost("slip", 1.3, 1.16)
				events.append({"type": "slip", "kart": k, "pos": k.pos})
		else:
			k.slip_t = maxf(0.0, k.slip_t - dt)


# --- Bebenblock ------------------------------------------------------------------------------------

func start_quake(owner: SKKart) -> void:
	quake_t = 1.2
	quake_owner = owner
	events.append({"type": "quake_warn", "kart": owner, "pos": owner.pos})


func _quake(dt: float) -> void:
	if quake_t <= 0.0:
		return
	quake_t -= dt
	if quake_t > 0.0:
		return
	events.append({"type": "quake", "pos": quake_owner.pos})
	for k in karts:
		if k == quake_owner or k.place > quake_owner.place or not k.on_ground:
			continue
		if k.apply_hit(SKKart.St.SPIN):
			SKItems.drop_item(self, k)


# --- Ereignisse ---------------------------------------------------------------------------------

func _collect_events() -> void:
	for k in karts:
		for e in k.events:
			events.append({"type": "k_" + e, "kart": k, "pos": k.pos})
		k.events.clear()


func take_events() -> Array[Dictionary]:
	var e := events
	events = []
	return e


## Kart direkt vor k (nach Platz) oder null.
func kart_ahead(k: SKKart) -> SKKart:
	var i := order.find(k)
	if i <= 0:
		return null
	return order[i - 1]


func leader() -> SKKart:
	return order[0]


func avg_tick_us() -> float:
	if tick_us.is_empty():
		return 0.0
	var s := 0
	for v in tick_us:
		s += v
	return float(s) / tick_us.size()
