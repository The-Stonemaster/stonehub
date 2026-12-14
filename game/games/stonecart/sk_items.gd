class_name SKItems
extends RefCounted
## Alle Items: Verteilung nach Platz, Benutzen (antippen, halten und hinterherziehen, Wurfrichtung mit dem
## Stick), Objekte auf der Strecke (Geschosse, Fallen, Kreisende, Fliegende) und ihre Wirkung.
## Namen und Optik sind eigene (siehe SKDefs.ITEMS); Wirkung angelehnt an die Items der Kart-Reihe.

const HOLDABLE := ["banane", "gruen", "rot", "falle", "bombe", "ei", "muenzstein", "riesenbanane"]
const TRAIL := {"banane3": 3, "bananen5": 5}
const ORBIT := {"gruen3": "gruen", "rot3": "rot"}
const TIMED := {"goldpilz": 7.5, "glut": 6.0, "schweif": 10.0, "schnapp": 8.0, "kies": 5.0, "sieben": 24.0, "acht": 24.0,
	"frost": 12.0, "hammer": 12.0, "bumerang": 14.0}
const TIMED_USES := {"goldpilz": 99, "glut": 10, "schweif": 99, "schnapp": 0, "kies": 0, "sieben": 7, "acht": 8,
	"frost": 3, "hammer": 3, "bumerang": 3}
const SEVEN := ["pilz", "gruen", "rot", "banane", "bombe", "tinte", "stern"]
const EIGHT := ["pilz", "gruen", "rot", "banane", "bombe", "tinte", "stern", "muenze"]
## Was die Objekte bewirken
const TRAPS := ["banane", "riesenbanane", "falle", "kies", "hindernis", "muenze_drop"]
const SHOTS := ["gruen", "rot", "ei", "muenzstein", "feuer", "eis", "hammer", "bumerang", "riesenstein"]


class Obj extends RefCounted:
	var kind := ""
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var owner: SKKart
	var target: SKKart
	var life := 10.0
	var age := 0.0
	var state := "free"
	var radius := 0.55
	var hit := SKWorld.Hit.new()
	var hint_path := 0
	var hint_k := 0
	var bounces := 0
	var prog := 0.0
	var d := 0.0
	var slot := 0
	var alive := true
	var spin := 0.0
	var data := {}


# --- Verteilung ----------------------------------------------------------------------------------

static func roll(race: SKRace, k: SKKart) -> String:
	var n := race.karts.size()
	var p := 0.0 if n <= 1 else float(k.place - 1) / (n - 1)
	# weit hinter dem Ersten: stärkere Items
	var gap := race.leader().progress - k.progress
	p = clampf(p + clampf((gap - 80.0) / 600.0, 0.0, 0.3), 0.0, 1.0)
	var weights := {}
	var total := 0.0
	for id: String in SKDefs.ITEMS:
		var d: Dictionary = SKDefs.ITEMS[id]
		if k.place <= 2 and SKDefs.FRONT_FORBIDDEN.has(id):
			continue
		if SKDefs.UNIQUE_ACTIVE.has(id) and _active(race, id):
			continue
		var w := float(d["g"]) * maxf(0.0, 1.0 - absf(p - float(d["c"])) / float(d["w"]))
		if w > 0.0:
			weights[id] = w
			total += w
	if total <= 0.0:
		return "banane"
	var r := race.rng.randf() * total
	for id: String in weights:
		r -= float(weights[id])
		if r <= 0.0:
			return id
	return "banane"


static func _active(race: SKRace, id: String) -> bool:
	match id:
		"blitz":
			for kk in race.karts:
				if kk.shrink_t > 1.0:
					return true
			return false
		"beben":
			return race.quake_t > 0.0
		"sturm":
			return race.rain_t > 0.0
	for o in race.objs:
		if o.alive and ((id == "stachel" and o.kind == "stachel") or (id == "lawine" and o.kind == "lawine")
				or (id == "besen" and o.kind == "besen")):
			return true
	return false


# --- Je Kart und Takt -----------------------------------------------------------------------------

static func kart_tick(race: SKRace, k: SKKart, dt: float) -> void:
	k.throw_cd = maxf(0.0, k.throw_cd - dt)
	k.tail_t = maxf(0.0, k.tail_t - dt)
	# Rad dreht sich
	if k.roulette_t > 0.0:
		k.roulette_t -= dt
		if k.roulette_t <= 0.0:
			k.roulette_t = 0.0
			k.item = k.roulette_item
			k.item_count = int(TRAIL.get(k.item, 3 if k.item == "pilz3" else 1))
			race.events.append({"type": "item_ready", "kart": k, "item": k.item})
	# Gewitterwolke schlägt zu
	if k.cloud_t > 0.0:
		k.cloud_t -= dt
		if k.cloud_t <= 0.0:
			k.cloud_t = 0.0
			k.shrink_t = 4.0
			k.apply_hit(SKKart.St.SPIN)
			race.events.append({"type": "thunder", "kart": k, "pos": k.pos})
	# zeitlich wirkende Items
	if k.active_item != "":
		k.active_t -= dt
		_active_tick(race, k, dt)
		if k.active_t <= 0.0 or (TIMED_USES.get(k.active_item, 0) > 0 and k.active_uses <= 0):
			_end_active(race, k)
	_held_tick(race, k, dt)
	# Taste
	var press := k.in_item and not k.item_was
	var release := not k.in_item and k.item_was
	k.item_was = k.in_item
	if k.stunned() or k.respawn_t > 0.0:
		if release and k.holding:
			_throw_held(race, k)
		return
	if press:
		_on_press(race, k)
	elif release and k.holding:
		_throw_held(race, k)


static func _on_press(race: SKRace, k: SKKart) -> void:
	# zuerst zeitlich wirkende Items bedienen
	if k.active_item != "" and _active_press(race, k):
		return
	# kreisende Geschosse abfeuern / hängende Bananen ablegen
	if not k.held.is_empty() and not k.holding:
		_release_one(race, k)
		return
	var it := k.item
	if it == "":
		return
	if HOLDABLE.has(it):
		var o := spawn(race, it, k.pos - k.fwd * 1.6, k)
		o.state = "held"
		k.held = [o]
		k.holding = true
		_consume(k)
		race.events.append({"type": "hold", "kart": k, "pos": k.pos})
		return
	if TRAIL.has(it):
		var cnt := int(TRAIL[it])
		k.held.clear()
		for i in cnt:
			var o := spawn(race, "banane", k.pos - k.fwd * (1.6 + i * 1.1), k)
			o.state = "trail"
			o.slot = i
			k.held.append(o)
		k.item = ""
		k.item_count = 0
		race.events.append({"type": "hold", "kart": k, "pos": k.pos})
		return
	if ORBIT.has(it):
		k.held.clear()
		for i in 3:
			var o := spawn(race, str(ORBIT[it]), k.pos, k)
			o.state = "orbit"
			o.slot = i
			k.held.append(o)
		k.item = ""
		k.item_count = 0
		race.events.append({"type": "orbit", "kart": k, "pos": k.pos})
		return
	if TIMED.has(it):
		k.active_item = it
		k.active_t = float(TIMED[it])
		k.active_uses = int(TIMED_USES.get(it, 0))
		k.item = ""
		k.item_count = 0
		if it == "sieben" or it == "acht":
			var list: Array = SEVEN if it == "sieben" else EIGHT
			k.held.clear()
			for i in list.size():
				var o := spawn(race, "kreis_" + str(list[i]), k.pos, k)
				o.state = "orbit"
				o.slot = i
				o.data["item"] = list[i]
				k.held.append(o)
		race.events.append({"type": "active_" + it, "kart": k, "pos": k.pos})
		_active_press(race, k)
		return
	# erst verbrauchen, dann wirken (der Klau-Geist legt das geklaute Item ins Fach)
	_consume(k)
	use_now(race, k, it)


static func _consume(k: SKKart) -> void:
	k.item_count -= 1
	if k.item_count <= 0:
		k.item = ""
		k.item_count = 0


## Wurfrichtung: Stick nach oben = nach vorn, nach unten = nach hinten, sonst Standard des Items.
static func _dir_forward(k: SKKart, kind: String) -> bool:
	if k.in_dir > 0:
		return true
	if k.in_dir < 0:
		return false
	return not (kind == "banane" or kind == "riesenbanane" or kind == "falle" or kind == "kies")


static func _throw_held(race: SKRace, k: SKKart) -> void:
	k.holding = false
	if k.held.is_empty():
		return
	var o: Obj = k.held[0]
	k.held.clear()
	if not o.alive:
		return
	_launch(race, k, o, _dir_forward(k, o.kind))


static func _release_one(race: SKRace, k: SKKart) -> void:
	var o: Obj = k.held.pop_front()
	while o != null and not o.alive and not k.held.is_empty():
		o = k.held.pop_front()
	if o == null or not o.alive:
		return
	if o.kind.begins_with("kreis_"):
		var it := str(o.data["item"])
		o.alive = false
		k.active_uses -= 1
		if HOLDABLE.has(it):
			var p := spawn(race, it, k.pos - k.fwd * 1.6, k)
			_launch(race, k, p, _dir_forward(k, it))
		else:
			use_now(race, k, it)
		return
	_launch(race, k, o, _dir_forward(k, o.kind))


## Objekt von k aus werfen (nach vorn oder hinten).
static func _launch(race: SKRace, k: SKKart, o: Obj, forward: bool) -> void:
	o.state = "free"
	o.age = 0.0
	k.throw_cd = 0.25
	var fwd := k.fwd
	var up := k.up
	var spd := maxf(k.speed, 0.0)
	race.events.append({"type": "throw", "kart": k, "pos": k.pos, "kind": o.kind})
	match o.kind:
		"banane", "riesenbanane", "falle":
			if forward:
				o.pos = k.pos + fwd * 2.2 + up * 1.0
				o.vel = fwd * (spd + 14.0) + up * 7.0
				o.state = "arc"
			else:
				o.pos = k.pos - fwd * 1.8 + up * 0.2
				o.vel = Vector3.ZERO
				o.state = "drop"
		"bombe":
			if forward:
				o.pos = k.pos + fwd * 2.2 + up * 1.0
				o.vel = fwd * (spd + 13.0) + up * 7.5
				o.state = "arc"
			else:
				o.pos = k.pos - fwd * 1.8
				o.vel = Vector3.ZERO
				o.state = "drop"
			o.life = 3.0
		"gruen", "muenzstein":
			var dir := fwd if forward else -fwd
			o.pos = k.pos + dir * 2.0 + up * 0.35
			o.vel = dir * (maxf(spd, 0.0) * 0.4 + 36.0)
			o.life = 9.0
		"rot", "ei":
			if forward:
				o.target = race.kart_ahead(k)
			o.pos = k.pos + (fwd if forward else -fwd) * 2.0 + up * 0.35
			o.vel = (fwd if forward else -fwd) * 34.0
			o.life = 12.0
	_init_ground(race, o)


static func _init_ground(race: SKRace, o: Obj) -> void:
	race.world.search(o.pos, o.hit)
	o.hint_path = o.hit.path
	o.hint_k = o.hit.k
	o.prev = o.pos


# --- Sofort wirkende Items -------------------------------------------------------------------------

static func use_now(race: SKRace, k: SKKart, it: String) -> void:
	race.events.append({"type": "use", "kart": k, "pos": k.pos, "item": it})
	k.throw_cd = 0.2
	match it:
		"pilz", "pilz3":
			k.give_boost("pilz", 1.3, 1.36)
		"stern":
			k.star_t = 7.5
			k.give_boost("stern", 0.6, 1.2)
		"blitz":
			_lightning(race, k)
		"kugel":
			k.bullet_t = 6.0
			k.invul_t = 6.5
			_end_drift_safe(k)
		"schlepp":
			k.tow_t = 5.0
			_end_drift_safe(k)
		"tinte":
			for o in race.karts:
				if o != k and o.place < k.place and o.ghost_t <= 0.0:
					o.ink_t = 4.5
			race.events.append({"type": "ink", "kart": k, "pos": k.pos})
		"geist":
			k.ghost_t = 6.0
			_steal(race, k)
		"feder":
			k.vel += k.up * 11.5
			k.on_ground = false
			k.feather_t = 1.2
			k.invul_t = maxf(k.invul_t, 0.6)
		"muenze":
			race.add_coins(k, 3)
		"herz":
			k.hearts = 2
			k.active_item = "herz"
			k.active_t = 14.0
		"riesenpilz":
			k.mega_t = 7.5
			k.give_boost("pilz", 0.8, 1.15)
		"beben":
			race.start_quake(k)
		"wolke":
			k.cloud_t = 8.0
		"horn":
			_shockwave(race, k, 8.0, true)
		"stachel":
			var o := spawn(race, "stachel", k.pos + k.up * 3.0, k)
			o.prog = k.progress
			o.state = "fly"
			o.life = 30.0
		"riesenstein":
			var o2 := spawn(race, "riesenstein", k.pos + k.fwd * 3.0 + k.up * 1.2, k)
			o2.vel = k.fwd * 30.0
			o2.life = 7.0
			o2.radius = 1.7
			_init_ground(race, o2)
		"faecher":
			for i in 5:
				var a := (i - 2) * 0.22
				var dir := k.fwd.rotated(k.up, a)
				var o3 := spawn(race, "feuer", k.pos + dir * 1.8 + k.up * 0.5, k)
				o3.vel = dir * 32.0
				o3.life = 2.6
				_init_ground(race, o3)
		"besen":
			var o4 := spawn(race, "besen", k.pos + k.up * 3.0, k)
			o4.prog = k.progress
			o4.state = "fly"
			o4.life = 12.0
			o4.data["done"] = []
		"funken":
			k.prime_sparks()
		"tausch":
			_swap(race, k)
		"lawine":
			var lead := race.leader()
			var o5 := spawn(race, "lawine", lead.pos, k)
			o5.prog = lead.progress + 30.0
			o5.d = race.track.main().hw_at(lead.main_s) * 0.45 * (1.0 if race.rng.randf() < 0.5 else -1.0)
			o5.state = "roll"
			o5.radius = 2.7
			o5.life = 40.0
			race.events.append({"type": "avalanche", "kart": k, "pos": lead.pos})
		"sturm":
			for o in race.karts:
				if o != k:
					o.wet_t = 10.0
			race.rain_t = 10.0
			race.events.append({"type": "storm", "kart": k, "pos": k.pos})


static func _end_drift_safe(k: SKKart) -> void:
	k.drift_dir = 0
	k.sparks = 0


static func _lightning(race: SKRace, k: SKKart) -> void:
	var n := race.karts.size()
	for o in race.karts:
		if o == k or o.invincible():
			continue
		var rel := 1.0 - float(o.place - 1) / maxf(n - 1, 1)
		o.shrink_t = lerpf(3.5, 7.0, rel)
		drop_item(race, o)
		o.apply_hit(SKKart.St.SPIN)
	race.events.append({"type": "lightning", "kart": k, "pos": k.pos})


static func _steal(race: SKRace, k: SKKart) -> void:
	var best: SKKart = null
	for o in race.order:
		if o == k or o.item == "":
			continue
		if best == null or (o.place < k.place and best.place > k.place):
			best = o
	if best == null:
		return
	k.item = best.item
	k.item_count = best.item_count
	best.item = ""
	best.item_count = 0
	best.stolen_t = 1.5
	race.events.append({"type": "steal", "kart": k, "victim": best, "pos": best.pos})


static func _swap(race: SKRace, k: SKKart) -> void:
	var o := race.kart_ahead(k)
	if o == null or o.finished or o.respawn_t > 0.0:
		return
	var props := ["pos", "prev_pos", "vel", "fwd", "prev_fwd", "up", "prev_up", "on_ground", "hint_path", "hint_k",
		"progress", "main_s", "lap", "safe_path", "safe_s", "safe_d", "speed"]
	for p: String in props:
		var tmp = k.get(p)
		k.set(p, o.get(p))
		o.set(p, tmp)
	var h := SKWorld.Hit.new()
	h.copy_from(k.hit)
	k.hit.copy_from(o.hit)
	o.hit.copy_from(h)
	k.prev_pos = k.pos
	o.prev_pos = o.pos
	k.invul_t = maxf(k.invul_t, 0.8)
	o.invul_t = maxf(o.invul_t, 0.8)
	race.events.append({"type": "swap", "kart": k, "other": o, "pos": k.pos})
	race._rank()


## Druckwelle um k (Druckhorn): Karts drehen sich, Objekte verschwinden (auch der Jagdkristall).
static func _shockwave(race: SKRace, k: SKKart, radius: float, objects: bool) -> void:
	race.events.append({"type": "horn", "kart": k, "pos": k.pos})
	for o in race.karts:
		if o == k:
			continue
		if o.pos.distance_to(k.pos) < radius:
			if o.apply_hit(SKKart.St.SPIN):
				drop_item(race, o)
	if objects:
		for ob in race.objs:
			if ob.alive and ob.owner != k and ob.state != "held" and ob.pos.distance_to(k.pos) < radius + 2.0:
				_destroy(race, ob)


# --- Zeitlich wirkende Items ---------------------------------------------------------------------------

static func _active_press(race: SKRace, k: SKKart) -> bool:
	match k.active_item:
		"goldpilz":
			k.give_boost("pilz", 1.0, 1.34)
			race.events.append({"type": "use", "kart": k, "pos": k.pos, "item": "pilz"})
			return true
		"glut", "frost", "hammer", "bumerang":
			if k.throw_cd > 0.0:
				return true
			if k.active_item == "bumerang" and _boomerang_out(race, k):
				return true
			k.active_uses -= 1
			var fwd := _dir_forward(k, "gruen")
			var dir := k.fwd if fwd else -k.fwd
			var kinds := {"glut": "feuer", "frost": "eis", "hammer": "hammer", "bumerang": "bumerang"}
			var kind: String = kinds[k.active_item]
			var o := spawn(race, kind, k.pos + dir * 1.8 + k.up * 0.6, k)
			match kind:
				"hammer":
					o.vel = dir * (maxf(k.speed, 0.0) + 16.0) + k.up * 9.0
					o.state = "arc"
					o.life = 4.0
				"bumerang":
					o.vel = dir * 38.0
					o.life = 3.2
					o.data["dir"] = dir
				_:
					o.vel = dir * 34.0
					o.life = 2.8
			_init_ground(race, o)
			k.throw_cd = 0.3
			race.events.append({"type": "throw", "kart": k, "pos": k.pos, "kind": kind})
			return true
		"schweif":
			if k.tail_t <= 0.0:
				k.tail_t = 0.4
				race.events.append({"type": "tail", "kart": k, "pos": k.pos})
				for o in race.karts:
					if o != k and o.pos.distance_to(k.pos) < 2.8:
						if o.apply_hit(SKKart.St.SPIN):
							drop_item(race, o)
				for ob in race.objs:
					if ob.alive and ob.owner != k and ob.pos.distance_to(k.pos) < 2.8 and ob.state != "fly" and ob.state != "roll":
						_destroy(race, ob)
			return true
		"sieben", "acht":
			if k.throw_cd <= 0.0:
				_release_one(race, k)
			return true
	return false


static func _boomerang_out(race: SKRace, k: SKKart) -> bool:
	for o in race.objs:
		if o.alive and o.kind == "bumerang" and o.owner == k:
			return true
	return false


static func _active_tick(race: SKRace, k: SKKart, dt: float) -> void:
	match k.active_item:
		"schnapp":
			k.bite_t -= dt
			if k.bite_t <= 0.0:
				k.bite_t = 0.75
				var bit := false
				for o in race.karts:
					if o == k or o.respawn_t > 0.0:
						continue
					var d := o.pos - k.pos
					if d.length() < 4.8 and d.dot(k.fwd) > -1.0:
						if o.apply_hit(SKKart.St.SPIN):
							drop_item(race, o)
						bit = true
						break
				if not bit:
					for ob in race.objs:
						if ob.alive and ob.owner != k and ob.pos.distance_to(k.pos + k.fwd * 2.0) < 3.5:
							_destroy(race, ob)
							bit = true
							break
				if bit:
					k.give_boost("schnapp", 0.4, 1.14)
					race.events.append({"type": "bite", "kart": k, "pos": k.pos})
		"kies":
			k.bite_t -= dt
			if k.bite_t <= 0.0:
				k.bite_t = 0.28
				var o := spawn(race, "kies", k.pos - k.fwd * 1.8, k)
				o.state = "drop"
				o.life = 12.0
				o.radius = 2.1
				_init_ground(race, o)
		"herz":
			if k.hearts <= 0:
				k.active_t = 0.0


static func _end_active(race: SKRace, k: SKKart) -> void:
	if k.active_item == "sieben" or k.active_item == "acht":
		for o: Obj in k.held:
			o.alive = false
		k.held.clear()
	if k.active_item == "herz":
		k.hearts = 0
	k.active_item = ""
	k.active_t = 0.0
	k.active_uses = 0


## Hängende, nachgezogene und kreisende Objekte mitführen.
static func _held_tick(race: SKRace, k: SKKart, dt: float) -> void:
	if k.held.is_empty():
		return
	var alive: Array = []
	for o: Obj in k.held:
		if o.alive:
			alive.append(o)
	k.held = alive
	var t := race.time
	var n := k.held.size()
	for i in n:
		var o: Obj = k.held[i]
		o.prev = o.pos
		match o.state:
			"held":
				o.pos = k.pos - k.fwd * 1.7 + k.up * 0.3
			"trail":
				o.pos = k.pos - k.fwd * (1.7 + i * 1.15) + k.up * 0.3
			"orbit":
				var a := t * 4.2 + TAU * i / maxf(n, 1)
				var r := 1.55 * k.scale
				o.pos = k.pos + (k.fwd * cos(a) + k.right() * sin(a)) * r + k.up * 0.5
	if k.held.is_empty():
		k.holding = false


## Item aus dem Fach und hängende Objekte verlieren (Treffer, Blitz).
static func drop_item(race: SKRace, k: SKKart) -> void:
	k.roulette_t = 0.0
	if k.holding or not k.held.is_empty():
		for o: Obj in k.held:
			if not o.alive:
				continue
			if o.kind.begins_with("kreis_"):
				o.alive = false
			else:
				o.state = "drop"
				o.age = 0.0
				_init_ground(race, o)
		k.held.clear()
		k.holding = false
	if k.active_item == "sieben" or k.active_item == "acht":
		_end_active(race, k)


# --- Objekte ----------------------------------------------------------------------------------------

static func spawn(race: SKRace, kind: String, pos: Vector3, owner: SKKart) -> Obj:
	var o := Obj.new()
	o.kind = kind
	o.pos = pos
	o.prev = pos
	o.owner = owner
	match kind:
		"riesenbanane":
			o.radius = 1.3
		"falle":
			o.radius = 0.8
		"bombe":
			o.radius = 0.6
		"hindernis":
			o.radius = 1.1
		"lawine":
			o.radius = 2.7
	o.spin = race.rng.randf() * TAU
	race.objs.append(o)
	return o


static func update_objs(race: SKRace, dt: float) -> void:
	for o in race.objs:
		if not o.alive:
			continue
		o.age += dt
		o.prev = o.pos
		if o.state == "held" or o.state == "trail" or o.state == "orbit":
			_collide(race, o)
			continue
		o.life -= dt
		if o.life <= 0.0:
			if o.kind == "bombe":
				_explode(race, o, 6.0)
			else:
				o.alive = false
			continue
		match o.state:
			"arc":
				o.vel += Vector3.DOWN * race.world.gravity * 0.8 * dt
				o.pos += o.vel * dt
				if race.world.query(o.pos, o.hint_path, o.hint_k, o.hit, 6.0) and o.hit.h <= 0.1 and o.vel.y < 0.0:
					o.hint_path = o.hit.path
					o.hint_k = o.hit.k
					o.pos = o.hit.pos + o.hit.n * 0.2
					if o.kind == "hammer":
						o.vel = Vector3(o.vel.x, 5.0, o.vel.z) * 0.7
						o.bounces += 1
						if o.bounces > 2:
							o.alive = false
					else:
						o.vel = Vector3.ZERO
						o.state = "drop"
				elif o.pos.y < race.world.fall_y:
					o.alive = false
			"drop":
				if not o.hit.ok:
					_init_ground(race, o)
				if race.world.query(o.pos, o.hint_path, o.hint_k, o.hit):
					o.hint_path = o.hit.path
					o.hint_k = o.hit.k
					o.pos = o.hit.pos + o.hit.n * (0.05 if o.kind == "kies" else 0.2)
				else:
					o.pos += Vector3.DOWN * 8.0 * dt
					if o.pos.y < race.world.fall_y:
						o.alive = false
			"fly":
				_fly(race, o, dt)
			"dive":
				_dive(race, o, dt)
			"roll":
				_roll_back(race, o, dt)
			_:
				_move_shot(race, o, dt)
		if o.alive:
			_collide(race, o)
	# Aufräumen
	var keep: Array[Obj] = []
	for o in race.objs:
		if o.alive:
			keep.append(o)
	race.objs = keep


## Bodenfolgende Geschosse: geradeaus mit Abprallen an Banden, Suchen zum Ziel, Bumerang-Bogen.
static func _move_shot(race: SKRace, o: Obj, dt: float) -> void:
	var w := race.world
	var m := race.track.main()
	match o.kind:
		"rot", "ei":
			var tgt := o.target
			var sp := o.vel.length()
			var desired := o.vel
			if tgt != null and tgt.respawn_t <= 0.0:
				var to := tgt.pos - o.pos
				if to.length() < 16.0:
					desired = to
				else:
					var s_here := o.hit.s if o.hit.path == 0 else w.main_s(o.hit.path, o.hit.s)
					var dl := lerpf(o.hit.d, tgt.hit.d, 0.35)
					desired = m.point(m.wrap_s(s_here + 12.0), dl) - o.pos
			else:
				var s2 := o.hit.s if o.hit.path == 0 else w.main_s(o.hit.path, o.hit.s)
				desired = m.point(m.wrap_s(s2 + 12.0), o.hit.d * 0.8) - o.pos
			desired.y = 0.0
			var cur := Vector3(o.vel.x, 0.0, o.vel.z)
			if desired.length_squared() > 0.01 and cur.length_squared() > 0.01:
				var ang := cur.signed_angle_to(desired, Vector3.UP)
				var maxr := 5.5 * dt
				cur = cur.rotated(Vector3.UP, clampf(ang, -maxr, maxr))
			o.vel = cur.normalized() * maxf(sp, 30.0)
		"bumerang":
			var dir: Vector3 = o.data.get("dir", Vector3.FORWARD)
			var side := dir.cross(Vector3.UP).normalized()
			if o.age < 0.9:
				o.vel = (dir * 38.0 + side * sin(o.age * 3.0) * 10.0)
			else:
				var back := o.owner.pos + o.owner.up * 0.8 - o.pos
				if back.length() < 2.0:
					o.alive = false
					return
				o.vel = back.normalized() * 42.0
			o.pos += o.vel * dt
			o.spin += dt * 25.0
			return
		"muenzstein":
			o.data["drop"] = float(o.data.get("drop", 0.0)) + o.vel.length() * dt
			if float(o.data["drop"]) > 6.0:
				o.data["drop"] = 0.0
				var c := spawn(race, "muenze_drop", o.pos, o.owner)
				c.state = "drop"
				c.life = 10.0
				c.radius = 0.7
				_init_ground(race, c)
	o.spin += dt * 12.0
	o.pos += o.vel * dt
	var found := w.query(o.pos, o.hint_path, o.hint_k, o.hit)
	if found:
		o.hint_path = o.hit.path
		o.hint_k = o.hit.k
		var lift := 0.35 if o.kind != "riesenstein" else o.radius
		if o.kind == "feuer" or o.kind == "eis":
			lift = 0.3 + absf(sin(o.age * 9.0)) * 0.8
		o.pos = o.hit.pos + o.hit.n * lift
		var vn := o.vel.dot(o.hit.n)
		o.vel -= o.hit.n * vn
		return
	if o.hit.h < 1000.0 and absf(o.hit.d) > o.hit.edge and o.hit.wall != 0:
		# Bande: abprallen
		var wn := -o.hit.r * o.hit.side
		wn.y = 0.0
		wn = wn.normalized()
		var vin := o.vel.dot(wn)
		if vin < 0.0:
			o.vel -= wn * vin * 2.0
		o.pos += wn * (absf(o.hit.d) - o.hit.edge + 0.3)
		o.bounces += 1
		race.events.append({"type": "bounce", "pos": o.pos})
		if o.bounces > 6 and o.kind != "riesenstein":
			o.alive = false
		return
	# kein Boden: fällt
	o.vel += Vector3.DOWN * race.world.gravity * dt
	if o.pos.y < race.world.fall_y or (o.hit.h < 1000.0 and o.hit.h < -8.0):
		o.alive = false


## Jagdkristall: über der Strecke zum Führenden, dann Sturzflug.
static func _fly(race: SKRace, o: Obj, dt: float) -> void:
	var m := race.track.main()
	if o.kind == "stachel":
		var lead := race.leader()
		o.prog += 58.0 * dt
		var s := m.wrap_s(race.track.start_s + o.prog)
		o.pos = m.point(s, 0.0, 5.0)
		o.spin += dt * 8.0
		if o.prog >= lead.progress - 12.0 or o.pos.distance_to(lead.pos) < 18.0:
			o.state = "dive"
			o.target = lead
			o.life = 2.0
			race.events.append({"type": "crystal_dive", "pos": o.pos, "kart": lead})
		return
	if o.kind == "besen":
		o.prog += 52.0 * dt
		var s2 := m.wrap_s(race.track.start_s + o.prog)
		o.pos = m.point(s2, sin(o.age * 2.0) * 4.0, 3.5)
		var done: Array = o.data["done"]
		for k in race.karts:
			if k == o.owner or done.has(k.id) or done.size() >= 4:
				continue
			if k.progress < o.prog and k.progress > o.prog - 6.0 and k.progress > o.owner.progress:
				done.append(k.id)
				if k.item != "" and k.item != "banane":
					k.item = "banane"
					k.item_count = 1
				var ob := spawn(race, "hindernis", m.point(m.wrap_s(race.track.start_s + k.progress + 20.0), k.hit.d, 0.6), o.owner)
				ob.state = "drop"
				ob.life = 10.0
				_init_ground(race, ob)
				race.events.append({"type": "hex", "kart": k, "pos": k.pos})
		if o.prog > o.owner.progress + 320.0 or done.size() >= 4:
			o.alive = false


static func _dive(race: SKRace, o: Obj, dt: float) -> void:
	var tgt := o.target
	if tgt == null:
		_explode(race, o, 5.0)
		return
	var to := tgt.pos + tgt.up * 0.6 - o.pos
	if to.length() < 1.2:
		_explode(race, o, 5.0)
		return
	o.pos += to.normalized() * minf(42.0 * dt, to.length())
	o.spin += dt * 14.0


## Felslawine: rollt vom Ersten aus die Strecke rückwärts bis zum Werfer.
static func _roll_back(race: SKRace, o: Obj, dt: float) -> void:
	var m := race.track.main()
	o.prog -= 30.0 * dt
	o.spin -= dt * 30.0 / o.radius
	var s := m.wrap_s(race.track.start_s + o.prog)
	o.pos = m.point(s, o.d, o.radius)
	if o.prog <= o.owner.progress + 4.0:
		o.alive = false
		race.events.append({"type": "crumble", "pos": o.pos})
		return
	for k in race.karts:
		if k == o.owner or k.respawn_t > 0.0:
			continue
		var d := k.pos + k.up * 0.6 - o.pos
		if Vector2(d.x, d.z).length() < o.radius + 0.9 and absf(d.y) < o.radius + 1.0:
			if k.apply_hit(SKKart.St.FLAT):
				drop_item(race, k)
				race.events.append({"type": "squash", "kart": k, "pos": k.pos})
	for ob in race.objs:
		if ob != o and ob.alive and ob.state != "held" and ob.state != "orbit" and ob.pos.distance_to(o.pos) < o.radius + 0.6:
			_destroy(race, ob)


static func _explode(race: SKRace, o: Obj, radius: float) -> void:
	o.alive = false
	race.events.append({"type": "explode", "pos": o.pos, "radius": radius, "kind": o.kind})
	for k in race.karts:
		if k.respawn_t > 0.0 or k.ghost_t > 0.0:
			continue
		if k.pos.distance_to(o.pos) < radius:
			if k.apply_hit(SKKart.St.LAUNCH):
				drop_item(race, k)
	for ob in race.objs:
		if ob != o and ob.alive and ob.state != "held" and ob.state != "orbit" and ob.pos.distance_to(o.pos) < radius:
			_destroy(race, ob)


static func _destroy(race: SKRace, o: Obj) -> void:
	if not o.alive:
		return
	if o.kind == "bombe":
		_explode(race, o, 6.0)
		return
	if o.kind == "lawine" or o.kind == "stachel" and o.state == "dive":
		return
	o.alive = false
	race.events.append({"type": "pop", "pos": o.pos, "kind": o.kind})


## Treffer zwischen Objekt und Karts bzw. anderen Objekten.
static func _collide(race: SKRace, o: Obj) -> void:
	if o.kind == "lawine" or o.state == "fly" or o.state == "dive":
		return   # Jagdkristall im Sturzflug explodiert selbst (_dive)
	for k in race.karts:
		if not o.alive:
			return
		if k.respawn_t > 0.0:
			continue
		if k == o.owner and (o.age < 0.6 or o.state == "held" or o.state == "trail" or o.state == "orbit"):
			continue
		var r := o.radius + SKKart.RADIUS * 0.85 * k.scale
		if (k.pos + k.up * 0.45).distance_squared_to(o.pos) > r * r:
			continue
		_hit_kart(race, o, k)
	if not o.alive:
		return
	# Objekt gegen Objekt: Geschosse zerstören Fallen und andere Geschosse
	if SHOTS.has(o.kind) or o.state == "held" or o.state == "trail" or o.state == "orbit":
		for ob in race.objs:
			if ob == o or not ob.alive or ob.owner == o.owner and (ob.state == "held" or ob.state == "orbit" or ob.state == "trail"):
				continue
			if ob.kind == "lawine" or ob.state == "fly" or ob.kind == "kies" or ob.kind == "muenze_drop":
				continue
			if ob.pos.distance_squared_to(o.pos) < pow(o.radius + ob.radius, 2):
				if o.kind == "riesenstein":
					_destroy(race, ob)
					continue
				_destroy(race, ob)
				_destroy(race, o)
				return


static func _hit_kart(race: SKRace, o: Obj, k: SKKart) -> void:
	match o.kind:
		"kies":
			k.gravel_t = 0.2
			return
		"muenze_drop":
			o.alive = false
			race.add_coins(k, 1)
			return
	if k.ghost_t > 0.0:
		return
	# Schutzherz fängt Items
	if k.hearts > 0 and o.kind != "riesenstein":
		k.hearts -= 1
		o.alive = false
		if k.item == "" and k.roulette_t <= 0.0:
			var give := o.kind
			if give == "feuer" or give == "eis" or give == "hindernis":
				give = "gruen"
			if SKDefs.ITEMS.has(give):
				k.item = give
				k.item_count = 1
		race.events.append({"type": "heart_catch", "kart": k, "pos": k.pos})
		return
	if k.invincible():
		if o.kind != "riesenstein":
			_destroy(race, o)
		return
	var effect := SKKart.St.TUMBLE
	match o.kind:
		"banane", "riesenbanane":
			effect = SKKart.St.SPIN
		"feuer", "bumerang":
			effect = SKKart.St.SPIN
		"eis":
			effect = SKKart.St.FREEZE
		"bombe":
			_explode(race, o, 6.0)
			return
		"kreis_pilz", "kreis_stern", "kreis_tinte", "kreis_muenze":
			return
	if k.apply_hit(effect):
		drop_item(race, k)
		race.events.append({"type": "hit", "kart": k, "pos": k.pos, "kind": o.kind})
		if o.kind == "muenzstein":
			k.coins = maxi(0, k.coins - 3)
		if o.kind == "ei":
			for i in 3:
				var a := TAU * i / 3.0
				race.place_box(k.pos + Vector3(cos(a) * 2.5, 1.0, sin(a) * 2.5))
	if o.kind == "riesenbanane":
		# zerfällt in drei kleine
		for i in 3:
			var a := TAU * i / 3.0
			var b := spawn(race, "banane", o.pos + Vector3(cos(a) * 1.8, 0.0, sin(a) * 1.8), o.owner)
			b.state = "drop"
			b.life = 60.0
			_init_ground(race, b)
	if o.kind != "riesenstein" and o.kind != "bumerang":
		o.alive = false


# --- Torpedo und Schleppdrohne: fahren selbst die Ideallinie ---------------------------------------------

static func autopilot(race: SKRace, k: SKKart, dt: float) -> void:
	var m := race.track.main()
	var bullet := k.bullet_t > 0.0
	if bullet:
		k.bullet_t -= dt
	else:
		k.tow_t -= dt
	var v := 44.0 if bullet else 35.0
	var s := k.main_s
	var kk := int(m.wrap_s(s + 14.0) / m.step) % m.n
	var target := m.point(m.wrap_s(s + v * dt), lerpf(k.hit.d if k.hit.path == 0 else 0.0, race.track.line[kk], 0.06))
	var t := m.tan_at(m.wrap_s(s + 6.0))
	k.fwd = t
	k.vel = t * v
	k.pos = target + (Vector3.UP * 0.6 if bullet else Vector3.ZERO)
	k.speed = v
	k.on_ground = not bullet
	k.up = m.up_at(m.wrap_s(s))
	race.world.query(k.pos, 0, int(m.wrap_s(s) / m.step), k.hit, 4.0)
	k.hint_path = 0
	k.hint_k = k.hit.k
	if (bullet and k.bullet_t <= 0.0) or (not bullet and k.tow_t <= 0.0):
		k.bullet_t = 0.0
		k.tow_t = 0.0
		k.on_ground = false
		k.give_boost("pilz", 0.8, 1.2)
		k.invul_t = 1.0
