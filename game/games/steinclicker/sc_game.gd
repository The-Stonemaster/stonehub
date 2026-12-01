class_name SCGame
extends RefCounted
## Steinclicker – Spiellogik ohne Darstellung: Steine, Gebäude, Upgrades, Goldsteine mit Effekten, Erfolge,
## Urgestein (neues Zeitalter) und Offline-Ertrag. Läuft im festen Takt (step); die Darstellung liest den Zustand
## und holt sich Ereignisse mit take_events().

const ACH_CHECK := 0.5     ## Erfolge und neue Upgrades zweimal je Sekunde prüfen

# Zeitalter (wird beim neuen Zeitalter zurückgesetzt)
var stones := 0.0
var era_earned := 0.0
var hand_era := 0.0
var clicks_era := 0
var gold_era := 0
var time_era := 0.0
var owned := PackedInt32Array()
var bought := {}              ## Upgrade-Schlüssel → true
var buffs: Array[Dictionary] = []   ## {"typ": "goldader"|"hammerrausch", "rest": s, "dauer": s}
var revealed := 2             ## so viele Gebäude sind in der Liste sichtbar (danach ein „???“)

# Dauerhaft
var all_time := 0.0
var hand_total := 0.0
var clicks_total := 0
var gold_total := 0
var time_total := 0.0
var offline_total := 0.0
var eras := 0                 ## begonnene neue Zeitalter
var prestige := 0             ## Urgestein-Stufe (bringt +1 % Steine/s je Stufe)
var urgestein := 0            ## ausgebbares Urgestein
var erbe := {}
var achievements := {}

# Goldstein
var gold_wait := 0.0          ## Sekunden bis zum nächsten Goldstein
var gold_active := false
var gold_life := 0.0          ## Restzeit des sichtbaren Goldsteins
var gold_pos := Vector2(0.5, 0.5)   ## 0..1, die Darstellung legt den Bereich fest
var buy_amount := 1

# Abgeleitet
var cps := 0.0                ## Steine/s mit Goldader
var cps_base := 0.0           ## Steine/s ohne Effekte der Goldsteine
var global_mult := 1.0
var building_cps := PackedFloat64Array()   ## je Gebäude (ohne globale Faktoren)
var meissel_each := 0.0
var click_base := 1.0
var click_pct := 0.0

var rng := RandomNumberGenerator.new()
var events: Array[Dictionary] = []
var clock := 0.0
var _check_t := 0.0
var _click_times: Array[float] = []
var _available: Array[Dictionary] = []
var _available_keys := ""


static func create(seed_v: int = 0) -> SCGame:
	SCDefs.ensure()
	var g := SCGame.new()
	if seed_v != 0:
		g.rng.seed = seed_v
	else:
		g.rng.randomize()
	g.owned.resize(SCDefs.building_count())
	g.building_cps.resize(SCDefs.building_count())
	g.gold_wait = g._next_gold_wait()
	g.recalc()
	g._refresh_available()
	return g


# --- Produktion ----------------------------------------------------------------------------

func recalc() -> void:
	var m2 := 1.0
	var plus := 0.0
	var plus_mul := 1.0
	var bmul := PackedFloat64Array()
	bmul.resize(owned.size())
	bmul.fill(1.0)
	var sorte := 1.0
	click_pct = 0.0
	for k in bought:
		var u: Dictionary = SCDefs.UP_BY_KEY.get(k, {})
		if u.is_empty():
			continue
		match str(u["kind"]):
			"x2":
				m2 *= float(u["value"])
			"plus":
				plus = float(u["value"])
			"plusmul":
				plus_mul *= float(u["value"])
			"geb":
				bmul[int(u["b"])] *= float(u["value"])
			"hammer":
				click_pct += float(u["value"])
			"sorte":
				sorte *= 1.0 + float(u["value"])
	if erbe.has("e_hammer"):
		click_pct += 0.01
	var others := 0
	for b in range(1, owned.size()):
		others += owned[b]
	var per_building := plus * plus_mul
	meissel_each = 0.1 * m2 + per_building * others
	click_base = 1.0 * m2 + per_building * others
	var raw := 0.0
	for b in owned.size():
		var v := 0.0
		if b == 0:
			v = owned[0] * meissel_each
		else:
			v = owned[b] * float(SCDefs.BUILDINGS[b]["cps"]) * bmul[b]
		building_cps[b] = v
		raw += v
	var ach_rate := SCDefs.ACH_BONUS * (2.0 if erbe.has("e_ruhm") else 1.0)
	global_mult = sorte * (1.0 + SCDefs.PRESTIGE_BONUS * prestige) * (1.0 + ach_rate * achievements.size())
	cps_base = raw * global_mult
	cps = cps_base * (SCDefs.FRENZY_MULT if has_buff("goldader") else 1.0)


func click_value() -> float:
	var v := click_base + cps * click_pct
	if has_buff("hammerrausch"):
		v *= SCDefs.CLICK_MULT
	return v


func has_buff(typ: String) -> bool:
	for b in buffs:
		if b["typ"] == typ:
			return true
	return false


func buff_rest(typ: String) -> float:
	for b in buffs:
		if b["typ"] == typ:
			return float(b["rest"])
	return 0.0


func _gain(v: float) -> void:
	stones += v
	era_earned += v
	all_time += v


## Ein fester Takt (1/90 s im Spiel). timers = false: Goldsteine und ihre Effekte ruhen (Pause).
func step(dt: float, timers := true) -> void:
	clock += dt
	time_era += dt
	time_total += dt
	if cps > 0.0:
		_gain(cps * dt)
	if not timers:
		_check_t -= dt
		if _check_t <= 0.0:
			_check_t = ACH_CHECK
			check_progress()
		return
	# Effekte der Goldsteine
	if not buffs.is_empty():
		var changed := false
		for i in range(buffs.size() - 1, -1, -1):
			buffs[i]["rest"] = float(buffs[i]["rest"]) - dt
			if float(buffs[i]["rest"]) <= 0.0:
				events.append({"t": "buff_end", "typ": buffs[i]["typ"]})
				buffs.remove_at(i)
				changed = true
		if changed:
			recalc()
	# Goldstein
	if gold_active:
		gold_life -= dt
		if gold_life <= 0.0:
			gold_active = false
			gold_wait = _next_gold_wait()
			events.append({"t": "gold_miss"})
	else:
		gold_wait -= dt
		if gold_wait <= 0.0:
			spawn_gold()
	_check_t -= dt
	if _check_t <= 0.0:
		_check_t = ACH_CHECK
		check_progress()


## Erfolge, sichtbare Gebäude und neue Upgrades prüfen (zweimal je Sekunde und nach jedem Kauf).
func check_progress() -> void:
	while revealed < owned.size():
		var cost: float = SCDefs.BUILDINGS[revealed]["cost"]
		if owned[revealed] > 0 or era_earned >= cost * 0.25 or owned[revealed - 1] > 0 and stones >= cost * 0.5:
			revealed += 1
			events.append({"t": "reveal"})
		else:
			break
	var before := achievements.size()
	for a in SCDefs.ACHIEVEMENTS:
		if achievements.has(a["key"]):
			continue
		if _ach_done(a):
			achievements[a["key"]] = true
			events.append({"t": "ach", "key": a["key"]})
	if achievements.size() != before:
		recalc()
	_refresh_available()


func _ach_done(a: Dictionary) -> bool:
	var v: float = a["value"]
	match str(a["kind"]):
		"aera":
			return era_earned >= v
		"cps":
			return cps >= v
		"klicks":
			return clicks_total >= v
		"hand":
			return hand_total >= v
		"gold":
			return gold_total >= v
		"upgrades":
			return bought.size() >= v
		"zeitalter":
			return eras >= v
		"geb":
			return owned[int(a["b"])] >= v
		"alle":
			for n in owned:
				if n < v:
					return false
			return true
		"ohneklick":
			return clicks_era == 0 and era_earned >= v
		"schnell":
			return _clicks_last_second() >= v
	return false


func _clicks_last_second() -> int:
	var n := 0
	for t in _click_times:
		if t >= clock - 1.0:
			n += 1
	return n


# --- Klicken -------------------------------------------------------------------------------

## Ein Klopfen auf den Stein. Gibt die gewonnenen Steine zurück.
func click() -> float:
	var v := click_value()
	_gain(v)
	hand_era += v
	hand_total += v
	clicks_era += 1
	clicks_total += 1
	_click_times.append(clock)
	if _click_times.size() > 40:
		_click_times = _click_times.slice(_click_times.size() - 40)
	if _clicks_last_second() >= 15 and not achievements.has("schnell"):
		check_progress()
	return v


# --- Gebäude -------------------------------------------------------------------------------

func building_discount() -> float:
	return 0.95 if erbe.has("e_haendler") else 1.0


func upgrade_discount() -> float:
	return 0.95 if erbe.has("e_feilschen") else 1.0


func building_price(b: int, n: int = -1) -> float:
	if n < 0:
		n = buy_amount
	return SCDefs.building_price(b, owned[b], n, building_discount())


func can_buy_building(b: int, n: int = -1) -> bool:
	return b < revealed and stones >= building_price(b, n)


func buy_building(b: int, n: int = -1) -> bool:
	if n < 0:
		n = buy_amount
	if b < 0 or b >= owned.size() or not can_buy_building(b, n):
		return false
	stones -= building_price(b, n)
	owned[b] += n
	recalc()
	check_progress()
	return true


## Anteil eines Gebäudes an der Produktion (0..1)
func building_share(b: int) -> float:
	var raw := 0.0
	for v in building_cps:
		raw += v
	return building_cps[b] / raw if raw > 0.0 else 0.0


# --- Upgrades ------------------------------------------------------------------------------

func upgrade_price(u: Dictionary) -> float:
	return ceilf(float(u["price"]) * upgrade_discount())


func upgrade_unlocked(u: Dictionary) -> bool:
	var need: float = u["need"]
	match str(u["need_kind"]):
		"geb":
			return owned[int(u["b"])] >= need
		"hand":
			return hand_total >= need
		"aera":
			return era_earned >= need
		"gold":
			return gold_total >= need
	return false


## Kaufbare Upgrades (freigeschaltet, noch nicht gekauft), nach Preis sortiert.
func available_upgrades() -> Array[Dictionary]:
	return _available


func _refresh_available() -> void:
	var list: Array[Dictionary] = []
	for u in SCDefs.UPGRADES:
		if not bought.has(u["key"]) and upgrade_unlocked(u):
			list.append(u)
	list.sort_custom(func(a, b): return float(a["price"]) < float(b["price"]))
	var keys := ""
	for u in list:
		keys += str(u["key"]) + ","
	if keys != _available_keys:
		var grew := list.size() > _available.size()
		_available = list
		_available_keys = keys
		events.append({"t": "upgrades", "neu": grew})


func can_buy_upgrade(key: String) -> bool:
	var u: Dictionary = SCDefs.UP_BY_KEY.get(key, {})
	return not u.is_empty() and not bought.has(key) and upgrade_unlocked(u) and stones >= upgrade_price(u)


func buy_upgrade(key: String) -> bool:
	if not can_buy_upgrade(key):
		return false
	stones -= upgrade_price(SCDefs.UP_BY_KEY[key])
	bought[key] = true
	recalc()
	check_progress()
	return true


# --- Goldstein -----------------------------------------------------------------------------

func _gold_wait_mult() -> float:
	var m := 1.0
	if bought.has("g_glueck"):
		m *= 0.5
	if bought.has("g_finder"):
		m *= 0.5
	if erbe.has("e_glueck"):
		m *= 0.95
	if erbe.has("e_goldregen"):
		m *= 0.9
	return m


func gold_life_time() -> float:
	var m := 1.0
	if bought.has("g_glueck"):
		m *= 2.0
	if erbe.has("e_glueck"):
		m *= 1.1
	return SCDefs.GOLD_LIFE * m


func effect_time_mult() -> float:
	var m := 1.0
	if bought.has("g_ader"):
		m *= 2.0
	if erbe.has("e_goldregen"):
		m *= 1.1
	return m


func _next_gold_wait() -> float:
	return rng.randf_range(SCDefs.GOLD_MIN_WAIT, SCDefs.GOLD_MAX_WAIT) * _gold_wait_mult()


func spawn_gold() -> void:
	gold_active = true
	gold_life = gold_life_time()
	gold_pos = Vector2(rng.randf(), rng.randf())
	events.append({"t": "gold_spawn"})


## Goldstein fangen. Ergebnis: {"typ": "fund"|"goldader"|"hammerrausch", "steine": float, "dauer": float}
func catch_gold(force := "") -> Dictionary:
	if not gold_active:
		return {}
	gold_active = false
	gold_wait = _next_gold_wait()
	gold_era += 1
	gold_total += 1
	var typ := force
	if typ == "":
		var r := rng.randf()
		typ = "fund" if r < 0.5 else ("goldader" if r < 0.9 else "hammerrausch")
	var res := {"typ": typ, "steine": 0.0, "dauer": 0.0}
	match typ:
		"fund":
			var v := minf(stones * 0.15, cps_base * 900.0) + 13.0
			_gain(v)
			res["steine"] = v
		"goldader":
			res["dauer"] = SCDefs.FRENZY_TIME * effect_time_mult()
			_add_buff("goldader", res["dauer"])
		"hammerrausch":
			res["dauer"] = SCDefs.CLICK_TIME * effect_time_mult()
			_add_buff("hammerrausch", res["dauer"])
	recalc()
	check_progress()
	return res


func _add_buff(typ: String, dauer: float) -> void:
	for b in buffs:
		if b["typ"] == typ:
			b["rest"] = dauer
			b["dauer"] = dauer
			return
	buffs.append({"typ": typ, "rest": dauer, "dauer": dauer})


# --- Urgestein (neues Zeitalter) -------------------------------------------------------------

## Urgestein, das ein neues Zeitalter jetzt einbringen würde
func prestige_gain() -> int:
	return maxi(0, SCDefs.prestige_level(all_time) - prestige)


## Steine (insgesamt), bis die nächste Urgestein-Stufe erreicht ist
func prestige_next_missing() -> float:
	var lvl := SCDefs.prestige_level(all_time)
	return maxf(0.0, SCDefs.prestige_needed(lvl + 1) - all_time)


func start_new_era() -> int:
	var gain := prestige_gain()
	prestige += gain
	urgestein += gain
	eras += 1
	stones = 0.0
	era_earned = 0.0
	hand_era = 0.0
	clicks_era = 0
	gold_era = 0
	time_era = 0.0
	owned.fill(0)
	bought.clear()
	if erbe.has("e_werkzeug"):
		for k in ["m_gehaertet", "m_hartmetall", "m_pressluft"]:
			bought[k] = true
	buffs.clear()
	revealed = 2
	gold_active = false
	gold_wait = _next_gold_wait()
	_available.clear()
	_available_keys = ""
	recalc()
	check_progress()
	return gain


func can_buy_erbe(key: String) -> bool:
	var e: Dictionary = SCDefs.ERBE_BY_KEY.get(key, {})
	if e.is_empty() or erbe.has(key) or urgestein < int(e["price"]):
		return false
	return str(e["need"]) == "" or erbe.has(e["need"])


func buy_erbe(key: String) -> bool:
	if not can_buy_erbe(key):
		return false
	urgestein -= int(SCDefs.ERBE_BY_KEY[key]["price"])
	erbe[key] = true
	if key == "e_werkzeug":
		pass  # wirkt ab dem nächsten Zeitalter
	recalc()
	return true


# --- Offline -------------------------------------------------------------------------------

func offline_rate() -> float:
	var r := SCDefs.OFFLINE_BASE
	if erbe.has("e_nacht"):
		r += 0.25
	if erbe.has("e_muehle"):
		r += 0.25
	return r


## Rechnet Zeit an, in der das Spiel nicht lief (geschlossen oder Deck im Ruhezustand).
## Gibt die gewonnenen Steine zurück.
func apply_offline(seconds: float) -> float:
	var s := clampf(seconds, 0.0, SCDefs.OFFLINE_MAX)
	if s < 1.0 or cps_base <= 0.0:
		return 0.0
	var v := cps_base * s * offline_rate()
	_gain(v)
	offline_total += v
	time_total += s
	if not achievements.has("offline"):
		achievements["offline"] = true
		events.append({"t": "ach", "key": "offline"})
		recalc()
	return v


func take_events() -> Array[Dictionary]:
	var e := events
	events = []
	return e
