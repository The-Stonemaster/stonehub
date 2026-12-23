class_name KWGame
extends RefCounted
## Spiellogik von Kehrwerk (ohne Grafik): Arbeitstag, Roboter, Werkhof, Markt, Aufträge, Projekte, Wetter,
## Briefe und Tagesabrechnung. Ereignisse sammelt take_events() für Anzeige und Ton.

const STEP_MAX := 0.12

var money := 400.0
var rep := 0
var day := 1
var hour := KWDefs.DAY_START
var towns: Array[KWTown] = []
var open_towns: Array[bool] = [true, false, false, false, false]
var robots: Array[KWRobot] = []
var next_id := 1
var raw := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var goods := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var price := PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0])     ## Faktor auf den Grundpreis
var auto_sell: Array[bool] = [false, false, false, false, false]
var keep := 40.0                                                ## bleibt beim Selbstverkauf im Lager
var yard := {"halle": 0, "sortier": 0, "lager": 0, "laden": 0, "werkstatt": 0, "solar": 0}
var built := {}                                                 ## Projekt → true
var finds := {}                                                 ## Fundstück-Index → Anzahl
var weather := "sonne"
var forecast := "wolken"
var offers: Array[Dictionary] = []
var contracts: Array[Dictionary] = []
var applicants: Array[KWRobot] = []
var letter := 0
var stats := {"gesammelt": 0.0, "umsatz": 0.0, "auftraege": 0, "felder": 0, "pannen": 0, "module": 0}
var book := {}                                                  ## Einnahmen/Ausgaben des laufenden Tages
var history: Array[Dictionary] = []                             ## Abrechnungen der letzten 30 Tage
var finished := false
var night := false                                              ## Tag ist abgerechnet, wartet auf next_day()
var rng := RandomNumberGenerator.new()
var _events: Array[Dictionary] = []
var _grow_i := 0
var _grow_t := 0.0
var _kumpel: Array[int] = [0, 0, 0, 0, 0]


static func create(saat := 0) -> KWGame:
	var g := KWGame.new()
	if saat == 0:
		g.rng.randomize()
	else:
		g.rng.seed = saat
	for i in KWDefs.DISTRICTS.size():
		g.towns.append(KWTown.create(i))
	for i in 2:
		var r := g.make_robot("murmel")
		r.trait_key = ["gruendlich", "spuernase"][i]
		g._place(r, 0)
		g.robots.append(r)
	g._new_applicants()
	g._new_offers()
	g._recount()
	return g


func take_events() -> Array[Dictionary]:
	var e := _events
	_events = []
	return e


func _ev(t: String, d := {}) -> void:
	d["t"] = t
	_events.append(d)


func _book(key: String, v: float) -> void:
	book[key] = float(book.get(key, 0.0)) + v
	money += v


func add_rep(n: int) -> void:
	rep = maxi(0, rep + n)


# --- Kennzahlen --------------------------------------------------------------------------------

func has_bonus(b: String) -> bool:
	for k: String in built:
		if KWDefs.PROJECTS.has(k) and str(KWDefs.PROJECTS[k].get("bonus", "")) == b:
			return true
	return false


func max_robots() -> int:
	return 4 + 2 * int(yard["halle"])


func storage_max() -> float:
	return 160.0 + 160.0 * float(yard["lager"])


func stored() -> float:
	var s := 0.0
	for i in 5:
		s += raw[i] + goods[i]
	return s


func sort_rate() -> float:
	return 1.1 * (1.0 + 0.55 * float(yard["sortier"]))


func chargers() -> int:
	return 2 + int(yard["laden"])


func work_end() -> float:
	return KWDefs.WORK_END + (1.0 if has_bonus("licht") else 0.0)


func day_end() -> float:
	return work_end() + 1.0


func mat_price(m: int) -> float:
	return float(KWDefs.MAT_PRICE[KWDefs.MATS[m]]) * price[m] * (1.12 if has_bonus("kran") else 1.0)


func repair_price(r: KWRobot) -> int:
	return maxi(1, roundi((1.0 - r.health) * r.price() * 0.16 * (1.0 - 0.12 * float(yard["werkstatt"]))))


func charge_price(r: KWRobot) -> float:
	return (2.0 + r.price() * 0.0035) * maxf(0.1, 1.0 - 0.18 * float(yard["solar"]))


func yard_price(k: String) -> int:
	return roundi(float(KWDefs.YARD[k][2]) * pow(1.75, int(yard[k])) / 10.0) * 10


func rent() -> int:
	var s := 0
	for k: String in built:
		if KWDefs.PROJECTS.has(k):
			s += int(KWDefs.PROJECTS[k]["pacht"])
	return s


func speed_of(r: KWRobot) -> float:
	var v := float(r.def()["tempo"]) * (1.0 + 0.12 * float(r.modules["motor"])) * (1.0 + 0.02 * (r.level - 1))
	v *= float(KWDefs.TAKT_TEMPO[r.takt]) * r.mood_factor()
	var wet := weather == "regen" or weather == "sturm"
	if r.trait_key == "regen" and wet:
		v *= 1.3
	elif wet:
		v *= 0.9 if weather == "regen" else 0.85
	return v * _trait_time(r) * float({"raser": 1.25, "gruendlich": 0.9, "gemuetlich": 0.92}.get(r.trait_key, 1.0))


func pick_rate(r: KWRobot, m: int) -> float:
	var v := r.eff(m) * (1.0 + 0.18 * float(r.modules["greifer"])) * (1.0 + 0.05 * (r.level - 1))
	v *= float(KWDefs.TAKT_TEMPO[r.takt]) * r.mood_factor() * _trait_time(r)
	if r.trait_key == "gruendlich":
		v *= 1.3
	if _kumpel[r.town] > (1 if r.trait_key == "kumpel" else 0):
		v *= 1.06
	return v


func _trait_time(r: KWRobot) -> float:
	if r.trait_key == "frueh":
		return 1.25 if hour < 12.0 else (0.9 if hour >= 16.0 else 1.0)
	if r.trait_key == "abend":
		return 1.3 if hour >= 15.0 else (0.9 if hour < 12.0 else 1.0)
	return 1.0


func _recount() -> void:
	_kumpel = [0, 0, 0, 0, 0]
	for r in robots:
		if r.trait_key == "kumpel":
			_kumpel[r.town] += 1


# --- Takt --------------------------------------------------------------------------------------

## Rechnet dt Sekunden weiter (bei hohem Tempo in Teilschritten).
func step(dt: float) -> void:
	while dt > 0.0 and not night:
		var d := minf(dt, STEP_MAX)
		dt -= d
		_step(d)


func _step(dt: float) -> void:
	hour += dt / KWDefs.HOUR
	for r in robots:
		step_robot(r, dt)
	_sort(dt)
	# Je Schritt höchstens ein Viertel wachsen lassen
	_grow_t += dt
	if _grow_t >= 0.25:
		towns[_grow_i].grow(_grow_t * towns.size())
		_grow_t = 0.0
		_grow_i = (_grow_i + 1) % towns.size()
	if hour >= day_end():
		_close_day()
	_check_letter()


func _sort(dt: float) -> void:
	var left := sort_rate() * dt
	for i in 5:
		var n := minf(left, raw[i])
		raw[i] -= n
		goods[i] += n
		left -= n
		if left <= 0.0:
			return


func step_robot(r: KWRobot, dt: float) -> void:
	r.prev = r.pos
	var t := towns[r.town]
	if r.active():
		var drain := dt / (float(r.def()["akku"]) * (1.0 + 0.22 * float(r.modules["akku"])))
		if r.trait_key == "sparsam":
			drain /= 1.35
		if weather == "hitze":
			drain *= 1.25
		r.battery = maxf(0.0, r.battery - drain * (1.25 if r.takt == 2 else 1.0))
		var wear := dt * 0.0011 * float(KWDefs.TAKT_WEAR[r.takt])
		wear *= float({"raser": 1.4, "gemuetlich": 0.5}.get(r.trait_key, 1.0))
		r.health = maxf(0.0, r.health - wear)
		r.mood = maxf(0.0, r.mood - dt * 0.0013 * float(KWDefs.TAKT_MOOD[r.takt]) * (0.5 if has_bonus("ruhe") else 1.0))
		if r.health <= 0.0:
			_break_down(r, t)
			return
	match r.job:
		KWRobot.Job.IDLE:
			_decide(r, t, dt)
		KWRobot.Job.GO:
			if r.target < 0 or t.mat[r.target] == 0:
				_release(r, t)
				r.job = KWRobot.Job.IDLE
			elif _move(r, dt):
				r.job = KWRobot.Job.PICK
		KWRobot.Job.PICK:
			_pick(r, t, dt)
		KWRobot.Job.HOME:
			if _move(r, dt):
				r.job = KWRobot.Job.UNLOAD
				r.timer = 0.8
		KWRobot.Job.UNLOAD:
			r.timer -= dt
			if r.timer <= 0.0:
				_unload(r)
		KWRobot.Job.WAIT:
			if stored() + r.carried() <= storage_max():
				_unload(r)
			elif hour >= work_end():
				r.job = KWRobot.Job.OFF
		KWRobot.Job.CHARGE:
			if r.timer <= 0.0 and _charging(r.town) < chargers():
				r.timer = 1.0        # Säule belegt
			if r.timer > 0.0:
				r.battery += dt / 12.0 * (1.0 + 0.2 * float(yard["laden"]))
				if r.battery >= 1.0:
					r.battery = 1.0
					r.timer = 0.0
					_book("strom", -charge_price(r))
					r.job = KWRobot.Job.IDLE
		KWRobot.Job.SERVICE:
			r.timer -= dt
			if r.timer <= 0.0:
				_book("wartung", -float(repair_price(r)))
				r.health = 1.0
				r.job = KWRobot.Job.IDLE
				_ev("gewartet", {"id": r.id})
		KWRobot.Job.OFF:
			pass


func _charging(town: int) -> int:
	var n := 0
	for r in robots:
		if r.town == town and r.job == KWRobot.Job.CHARGE and r.timer > 0.0:
			n += 1
	return n


func _break_down(r: KWRobot, t: KWTown) -> void:
	_release(r, t)
	r.job = KWRobot.Job.BROKEN
	r.mood = maxf(0.1, r.mood - 0.2)
	stats["pannen"] = int(stats["pannen"]) + 1
	_ev("panne", {"id": r.id, "name": r.title, "town": r.town})


func _release(r: KWRobot, t: KWTown) -> void:
	if r.target >= 0 and t.reserved[r.target] == r.id:
		t.reserved[r.target] = 0
	r.target = -1
	r.clear_path()


func at_door(r: KWRobot) -> bool:
	return r.pos.distance_to(Vector2(towns[r.town].door)) < 1.2


func _decide(r: KWRobot, t: KWTown, dt: float) -> void:
	if at_door(r):
		if r.carried() > 0.0:
			r.job = KWRobot.Job.UNLOAD
			r.timer = 0.8
			return
		if hour >= work_end():
			r.job = KWRobot.Job.OFF
			return
		if r.health < 0.3 and int(yard["werkstatt"]) > 0 and money >= repair_price(r):
			r.job = KWRobot.Job.SERVICE
			r.timer = 9.0
			return
		if r.battery < 0.45:
			r.job = KWRobot.Job.CHARGE
			r.timer = 0.0
			return
	var home := r.pos.distance_to(Vector2(t.door)) / speed_of(r)
	var secs := r.battery * float(r.def()["akku"])
	if hour >= work_end() or r.carried() >= r.capacity() - 0.01 or secs < home * 1.6 + 9.0:
		go_home(r)
		return
	r.timer -= dt
	if r.timer > 0.0:
		return
	var goal := find_target(r)
	if goal < 0:
		if r.carried() > 0.0:
			go_home(r)
		else:
			r.timer = 1.0        # nichts zu tun: kurz warten
		return
	r.timer = 0.0
	r.path = t.path(r.cell(), Vector2i(goal % KWTown.W, goal / KWTown.W), r.way())
	r.path_i = 0
	if r.path.is_empty():
		r.timer = 1.0
		return
	r.target = goal
	t.reserved[goal] = r.id
	r.job = KWRobot.Job.GO


func go_home(r: KWRobot) -> void:
	var t := towns[r.town]
	_release(r, t)
	r.path = t.path(r.cell(), t.door, r.way())
	r.path_i = 0
	r.job = KWRobot.Job.HOME


## Bestes Schrottfeld: viel und leicht zu räumen, nah, markierte Felder zuerst.
func find_target(r: KWRobot) -> int:
	var t := towns[r.town]
	var seen: PackedByteArray = t.reach[r.way()]
	var eff := PackedFloat32Array()
	for m in 5:
		eff.append(r.eff(m) if r.task < 0 or r.task == m else 0.0)
	var best := -1
	var best_v := 0.0
	var space := maxf(1.0, r.capacity() - r.carried())
	for i in KWTown.N:
		var m := t.mat[i]
		if m == 0 or eff[m - 1] <= 0.0 or seen[i] == 0 or (t.reserved[i] != 0 and t.reserved[i] != r.id):
			continue
		if t.solid[i] != 0:
			continue
		var d := absf(i % KWTown.W - r.pos.x) + absf(i / KWTown.W - r.pos.y)
		var v := minf(t.amount[i], space) * eff[m - 1] / (3.0 + d)
		if not t.flags.is_empty() and t.flags.has(Vector2i(i % KWTown.W, i / KWTown.W)):
			v = v * 20.0 + 50.0
		if v > best_v:
			best_v = v
			best = i
	return best


## Bewegt den Roboter entlang seines Wegs; true = angekommen.
func _move(r: KWRobot, dt: float) -> bool:
	var step_len := speed_of(r) * dt
	while step_len > 0.0:
		if r.path_i >= r.path.size():
			return true
		var goal := Vector2(r.path[r.path_i])
		var d := goal - r.pos
		var l := d.length()
		if absf(d.x - d.y) > 0.01:
			r.face = 1.0 if d.x - d.y > 0.0 else -1.0
		if l <= step_len:
			r.pos = goal
			r.path_i += 1
			step_len -= l
		else:
			r.pos += d / l * step_len
			return false
	return r.path_i >= r.path.size()


func _pick(r: KWRobot, t: KWTown, dt: float) -> void:
	if r.target < 0 or t.mat[r.target] == 0:
		_release(r, t)
		r.job = KWRobot.Job.IDLE
		return
	var m := t.mat[r.target] - 1
	var n := minf(pick_rate(r, m) * dt, r.capacity() - r.carried())
	var got := t.take(r.target, n)
	r.load_by[m] += got
	r.total += got
	r.today += got
	stats["gesammelt"] = float(stats["gesammelt"]) + got
	_progress("sammeln", m, got)
	_gain_xp(r, got)
	if t.mat[r.target] == 0:
		var i := r.target
		_release(r, t)
		stats["felder"] = int(stats["felder"]) + 1
		_book("praemie", 2.0 + r.town)
		_progress("raeumen", r.town, 1.0)
		_ev("feld", {"town": r.town, "cell": i, "mat": m})
		if rng.randf() < 0.012 * (3.0 if r.trait_key == "spuernase" else 1.0):
			_find(r)
		r.job = KWRobot.Job.IDLE
	elif r.carried() >= r.capacity() - 0.01 or r.battery < 0.06 or hour >= work_end():
		go_home(r)


func _gain_xp(r: KWRobot, n: float) -> void:
	if r.level >= KWDefs.LEVEL_MAX:
		return
	r.xp += n * (1.6 if r.trait_key == "lehrling" else 1.0) * (1.5 if has_bonus("schule") else 1.0)
	if r.xp >= r.xp_need():
		r.xp -= r.xp_need()
		r.level += 1
		r.mood = minf(1.0, r.mood + 0.15)
		_ev("stufe", {"id": r.id, "name": r.title, "lvl": r.level})


func _find(r: KWRobot) -> void:
	var i := rng.randi() % KWDefs.FINDS.size()
	var fresh := not finds.has(i)
	finds[i] = int(finds.get(i, 0)) + 1
	if fresh:
		add_rep(1)
	else:
		_book("funde", 60.0)
	_ev("fund", {"i": i, "neu": fresh, "name": r.title})


func _unload(r: KWRobot) -> void:
	var n := r.carried()
	if n > 0.0 and stored() + n > storage_max():
		if r.job != KWRobot.Job.WAIT:
			_ev("voll")
		r.job = KWRobot.Job.WAIT
		return
	for m in 5:
		raw[m] += r.load_by[m]
		r.load_by[m] = 0.0
	if n > 0.0:
		_ev("abgeladen", {"town": r.town, "n": n})
	r.job = KWRobot.Job.IDLE
	r.timer = 0.0


# --- Tageswechsel ------------------------------------------------------------------------------

func _close_day() -> void:
	night = true
	for r in robots:
		var t := towns[r.town]
		_release(r, t)
		if r.job != KWRobot.Job.BROKEN:
			for m in 5:           # was noch auf der Ladefläche liegt, wird abends abgeladen
				raw[m] += r.load_by[m]
				r.load_by[m] = 0.0
			if r.battery < 0.95:
				_book("strom", -charge_price(r) * (1.0 - r.battery))
			r.battery = 1.0
			r.job = KWRobot.Job.OFF
		r.mood = 1.0 if has_bonus("laune") else minf(1.0, r.mood + 0.3)
	for m in 5:
		if auto_sell[m] and goods[m] > keep:
			sell(m, goods[m] - keep, 0.92)
	if rent() > 0:
		_book("pacht", float(rent()))
	_book("betrieb", -(10.0 + 8.0 * robots.size()))
	for c in contracts.duplicate():
		c["tage"] = int(c["tage"]) - 1
		if int(c["tage"]) <= 0:
			contracts.erase(c)
			add_rep(-1)
			_ev("auftrag_weg", {"text": contract_text(c)})
	# Eine saubere Stadt spricht sich herum
	var c_all := _clean_all()
	if c_all >= 0.8:
		add_rep(2 if c_all >= 0.95 else 1)
	var b := book.duplicate()
	b["tag"] = day
	b["geld"] = money
	b["sauber"] = c_all
	history.append(b)
	if history.size() > 30:
		history.pop_front()
	_ev("feierabend")


func _clean_all() -> float:
	var s := 0.0
	var n := 0
	for i in towns.size():
		if open_towns[i]:
			s += towns[i].clean()
			n += 1
	return s / maxi(n, 1)


## Beginnt den nächsten Tag (nach der Abrechnung).
func next_day() -> void:
	if not night:
		return
	_wash_up()
	day += 1
	hour = KWDefs.DAY_START
	night = false
	book = {}
	weather = forecast
	forecast = _roll_weather()
	for m in 5:
		price[m] = clampf(price[m] + (1.0 - price[m]) * 0.35 + rng.randf_range(-0.16, 0.16), 0.55, 1.6)
	for r in robots:
		r.today = 0.0
		if r.job != KWRobot.Job.BROKEN:
			r.pos = Vector2(towns[r.town].door)
			r.prev = r.pos
			r.job = KWRobot.Job.IDLE
			r.timer = rng.randf() * 2.5
	_new_applicants()
	_new_offers()
	_ev("morgen")


func _roll_weather() -> String:
	var x := rng.randf()
	if day < 3:
		return "sonne" if x < 0.6 else "wolken"
	if x < 0.36:
		return "sonne"
	if x < 0.62:
		return "wolken"
	if x < 0.8:
		return "regen"
	return "hitze" if x < 0.91 else "sturm"


## Nachts spült das Meer neuen Schrott an, nach einer Sturmflut deutlich mehr.
func _wash_up() -> void:
	for i in towns.size():
		var t := towns[i]
		if not open_towns[i] or t.shore.is_empty():
			continue
		var n := 5 + i * 2
		if weather == "sturm":
			n += (16 if has_bonus("wetter") else 32)
		if has_bonus("labor"):
			n = n / 2
		if t.left + n * 3.0 > t.total:
			continue
		for k in n:
			var m := t._pick(KWDefs.DISTRICTS[i]["mix"], rng.randf())
			t.drop(t.shore[rng.randi() % t.shore.size()], m, float(rng.randi_range(1, 4)))
		if weather == "regen":
			for k in 4:
				t.drop(rng.randi() % KWTown.N, 3, 2.0) if float(KWDefs.DISTRICTS[i]["mix"].get("schlick", 0.0)) > 0.0 else false


# --- Aufträge ----------------------------------------------------------------------------------

func _new_offers() -> void:
	offers.clear()
	for i in 3:
		offers.append(_make_offer(i))


func _make_offer(k: int) -> Dictionary:
	var towns_open: Array[int] = []
	for i in towns.size():
		if open_towns[i]:
			towns_open.append(i)
	var town: int = towns_open[rng.randi() % towns_open.size()]
	var size := 0.7 + 0.18 * robots.size() + rng.randf() * 0.8
	var days := rng.randi_range(1, 3)
	var kinds: Array[String] = ["sammeln", "liefern", "raeumen"]
	var art := kinds[k % 3]
	var c := {"art": art, "tage": days, "stand": 0.0, "was": 0, "ziel": 0.0, "geld": 0, "rep": 1 + days / 2 + int(size / 2.0)}
	if art == "raeumen" and towns[town].left / towns[town].total < 0.12:
		art = "sammeln"
		c["art"] = art
	if art == "raeumen":
		c["was"] = town
		c["ziel"] = float(maxi(4, roundi(6.0 * size * days)))
		c["geld"] = roundi(float(c["ziel"]) * (6.0 + 1.5 * town) / 5.0) * 5
	else:
		var m := towns[town]._pick(KWDefs.DISTRICTS[town]["mix"], rng.randf())
		c["was"] = m
		c["ziel"] = float(maxi(10, roundi(22.0 * size * days * (0.5 if m > 1 else 1.0) / 5.0) * 5))
		c["geld"] = roundi(float(c["ziel"]) * float(KWDefs.MAT_PRICE[KWDefs.MATS[m]]) * (0.6 if art == "sammeln" else 1.6) / 5.0) * 5 + 20
	return c


static func contract_text(c: Dictionary) -> String:
	match str(c["art"]):
		"sammeln":
			return "%d %s einsammeln" % [int(c["ziel"]), KWDefs.MAT_NAME[KWDefs.MATS[int(c["was"])]]]
		"liefern":
			return "%d %s liefern" % [int(c["ziel"]), KWDefs.MAT_NAME[KWDefs.MATS[int(c["was"])]]]
	return "%d Felder räumen: %s" % [int(c["ziel"]), KWDefs.DISTRICTS[int(c["was"])]["name"]]


func accept_offer(i: int) -> bool:
	if i < 0 or i >= offers.size() or contracts.size() >= 3:
		return false
	contracts.append(offers[i])
	offers.remove_at(i)
	return true


func can_deliver(c: Dictionary) -> bool:
	return str(c["art"]) == "liefern" and goods[int(c["was"])] >= float(c["ziel"])


func deliver(i: int) -> bool:
	if i < 0 or i >= contracts.size() or not can_deliver(contracts[i]):
		return false
	var c := contracts[i]
	goods[int(c["was"])] -= float(c["ziel"])
	_fulfil(c)
	return true


func _progress(art: String, was: int, n: float) -> void:
	for c in contracts:
		if str(c["art"]) == art and int(c["was"]) == was:
			c["stand"] = float(c["stand"]) + n
			if float(c["stand"]) >= float(c["ziel"]) - 0.001:
				_fulfil(c)
				return


func _fulfil(c: Dictionary) -> void:
	contracts.erase(c)
	_book("auftraege", float(c["geld"]))
	add_rep(int(c["rep"]))
	stats["auftraege"] = int(stats["auftraege"]) + 1
	_ev("auftrag", {"text": contract_text(c), "geld": int(c["geld"]), "rep": int(c["rep"])})


# --- Roboter -----------------------------------------------------------------------------------

func make_robot(model: String) -> KWRobot:
	var r := KWRobot.new()
	r.id = next_id
	next_id += 1
	r.model = model
	var used := {}
	for o in robots:
		used[o.title] = true
	for o in applicants:
		used[o.title] = true
	for k in 40:
		r.title = KWDefs.NAMES[rng.randi() % KWDefs.NAMES.size()]
		if not used.has(r.title):
			break
	var keys := KWDefs.TRAITS.keys()
	r.trait_key = str(keys[rng.randi() % keys.size()])
	return r


func _new_applicants() -> void:
	applicants.clear()
	var pool: Array[String] = []
	for m in KWDefs.MODEL_ORDER:
		if rep >= int(KWDefs.MODEL_REP[m]):
			pool.append(m)
	# der erste Platz zeigt ein Modell, das im Betrieb noch fehlt (das neueste zuerst)
	var first: String = pool[pool.size() - 1]
	for i in range(pool.size() - 1, -1, -1):
		var have := false
		for r in robots:
			have = have or r.model == pool[i]
		if not have:
			first = pool[i]
			break
	for i in 4:
		var m: String = first if i == 0 else ("murmel" if i == 1 else pool[rng.randi() % pool.size()])
		var r := make_robot(m)
		r.level = 1 + (rng.randi() % 3 if rep > 20 else 0)
		applicants.append(r)


func hire_price(r: KWRobot) -> int:
	return roundi(r.price() * (1.0 + 0.12 * (r.level - 1)))


func _place(r: KWRobot, town: int) -> void:
	r.town = town
	r.pos = Vector2(towns[town].door)
	r.prev = r.pos
	r.job = KWRobot.Job.IDLE
	r.timer = rng.randf() * 1.5


func hire(i: int, town: int) -> bool:
	if i < 0 or i >= applicants.size() or robots.size() >= max_robots() or money < hire_price(applicants[i]):
		return false
	var r := applicants[i]
	_book("roboter", -float(hire_price(r)))
	applicants.remove_at(i)
	_place(r, town if open_towns[town] else 0)
	robots.append(r)
	_recount()
	return true


func dismiss(r: KWRobot) -> bool:
	if robots.size() <= 1 or not robots.has(r):
		return false
	_release(r, towns[r.town])
	_book("roboter", float(r.resale()))
	robots.erase(r)
	_recount()
	return true


func assign(r: KWRobot, town: int) -> bool:
	if town == r.town or not open_towns[town] or r.job == KWRobot.Job.BROKEN:
		return false
	_release(r, towns[r.town])
	for m in 5:       # die Ladung fährt mit dem Transporter in den Werkhof
		raw[m] += r.load_by[m]
		r.load_by[m] = 0.0
	_place(r, town)
	if night or hour >= work_end():
		r.job = KWRobot.Job.OFF
	_recount()
	return true


func set_task(r: KWRobot, m: int) -> void:
	r.task = m
	if r.job == KWRobot.Job.GO:
		_release(r, towns[r.town])
		r.job = KWRobot.Job.IDLE


## Sofort reparieren: kostet im Feld die Hälfte mehr als im Werkhof.
func repair(r: KWRobot) -> bool:
	var c := roundi(repair_price(r) * (1.5 if r.job == KWRobot.Job.BROKEN else 1.0))
	if r.health > 0.97 or money < c:
		return false
	_book("wartung", -float(c))
	r.health = 1.0
	if r.job == KWRobot.Job.BROKEN:
		r.battery = maxf(r.battery, 0.3)
		r.job = KWRobot.Job.OFF if night else KWRobot.Job.IDLE
	return true


func fix_price(r: KWRobot) -> int:
	return roundi(repair_price(r) * (1.5 if r.job == KWRobot.Job.BROKEN else 1.0))


func buy_module(r: KWRobot, k: String) -> bool:
	var at := int(r.modules[k])
	if at >= KWDefs.MODULE_MAX or money < KWRobot.module_price(k, at):
		return false
	_book("ausbau", -float(KWRobot.module_price(k, at)))
	r.modules[k] = at + 1
	r.mood = minf(1.0, r.mood + 0.1)
	stats["module"] = int(stats["module"]) + 1
	return true


# --- Werkhof, Markt, Viertel ---------------------------------------------------------------------

func buy_yard(k: String) -> bool:
	if int(yard[k]) >= int(KWDefs.YARD[k][3]) or money < yard_price(k):
		return false
	_book("ausbau", -float(yard_price(k)))
	yard[k] = int(yard[k]) + 1
	return true


## Verkauft n Einheiten; große Mengen drücken den Preis. Liefert den Erlös.
func sell(m: int, n: float, rate := 1.0) -> float:
	n = floorf(minf(n, goods[m]))
	if n <= 0.0:
		return 0.0
	var before := mat_price(m)
	price[m] = maxf(0.4, price[m] * pow(0.9994, n))
	var got := roundf(n * (before + mat_price(m)) * 0.5 * rate)
	goods[m] -= n
	_book("verkauf", got)
	stats["umsatz"] = float(stats["umsatz"]) + got
	return got


## Zukauf beim Großhändler, falls einem Projekt Rohstoffe fehlen: teuer, aber immer möglich.
func buy_price(m: int) -> float:
	return float(KWDefs.MAT_PRICE[KWDefs.MATS[m]]) * 2.4


func buy(m: int, n: float) -> bool:
	n = ceilf(n)
	if n <= 0.0 or money < n * buy_price(m) or stored() + n > storage_max():
		return false
	_book("zukauf", -roundf(n * buy_price(m)))
	goods[m] += n
	return true


func can_open(i: int) -> bool:
	return not open_towns[i] and open_towns[i - 1] and rep >= int(KWDefs.DISTRICTS[i]["rep"]) and money >= int(KWDefs.DISTRICTS[i]["preis"])


func open_town(i: int) -> bool:
	if i <= 0 or not can_open(i):
		return false
	_book("viertel", -float(KWDefs.DISTRICTS[i]["preis"]))
	open_towns[i] = true
	_ev("viertel", {"i": i})
	return true


## Leer, wenn das Projekt gebaut werden kann, sonst der Grund.
func project_block(k: String) -> String:
	var p: Dictionary = KWDefs.PROJECTS[k]
	if built.has(k):
		return "Fertig"
	if not open_towns[int(p["ort"])]:
		return "Viertel noch nicht übernommen"
	if towns[int(p["ort"])].clean() < float(p["sauber"]):
		return "Erst ab %d %% Sauberkeit" % roundi(float(p["sauber"]) * 100.0)
	if money < float(p["geld"]):
		return "Zu wenig Taler"
	for m: String in p["mat"]:
		if goods[KWDefs.MATS.find(m)] < float(p["mat"][m]):
			return "Es fehlt %s" % KWDefs.MAT_NAME[m]
	return ""


func build_project(k: String) -> bool:
	if project_block(k) != "":
		return false
	var p: Dictionary = KWDefs.PROJECTS[k]
	_book("projekte", -float(p["geld"]))
	for m: String in p["mat"]:
		goods[KWDefs.MATS.find(m)] -= float(p["mat"][m])
	built[k] = true
	add_rep(int(p["rep"]))
	towns[int(p["ort"])].version += 1
	_ev("projekt", {"k": k})
	return true


# --- Briefe ------------------------------------------------------------------------------------

func letter_value(key: String) -> float:
	match key:
		"sammeln":
			return float(stats["gesammelt"])
		"verkauf":
			return float(stats["umsatz"])
		"roboter":
			return float(robots.size())
		"projekte":
			return float(built.size())
		"auftraege":
			return float(stats["auftraege"])
		"werkstatt":
			return float(yard["werkstatt"])
		"viertel":
			return float(open_towns.count(true))
		"module":
			return float(stats["module"])
		"sauber0":
			return towns[0].clean() * 100.0
	return 0.0


func _check_letter() -> void:
	if letter >= KWDefs.LETTERS.size():
		return
	var l: Dictionary = KWDefs.LETTERS[letter]
	if letter_value(str(l["key"])) < float(l["wert"]):
		return
	letter += 1
	_book("briefe", float(l["geld"]))
	add_rep(int(l["rep"]))
	_ev("brief", {"i": letter - 1})
	if letter >= KWDefs.LETTERS.size() and not finished:
		finished = true
		_ev("hafenfest")
