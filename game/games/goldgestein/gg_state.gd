class_name GGState
extends RefCounted
## Spielstand von Goldgestein ohne Gelände: Geld, Gold im Tresor, Goldkurs, Schürffelder, Fahrzeuge, Statistik.
## Das Gelände (Höhenfeld mit Schichten und Gold) speichert GGSave getrennt als Binärdatei.
##
## Goldkurs: Grundpreis GGDefs.GOLD_PRICE, wandert jede Kurs-Minute (60 s Spielzeit) zufällig, bleibt aber
## zwischen 85 % und 115 % (mit leichtem Zug zur Mitte). Verlauf der letzten 48 Werte für die Kurve.

const PRICE_STEP := 60.0
const HISTORY := 48

var money := float(GGDefs.START_MONEY)
var gold_safe := 0.0              ## Gold im Tresor (g), verkaufbar
var claims := {1: true}           ## eigene Schürffelder
var vehicles: Array = []          ## [{"id", "uid", "pos": [x, y, z], "yaw", "inhalt": {…}}]
var current := 0                  ## Index des gesteuerten Fahrzeugs
var price := GGDefs.GOLD_PRICE
var price_hist: Array = []
var price_t := 0.0
var play_time := 0.0              ## gespielte Zeit (s)
var rng_state := 0
# Statistik
var gold_sold := 0.0
var earned := 0.0
var spent := 0.0
var dug_total := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 20261207
	rng_state = _rng.state
	for i in HISTORY:
		price_hist.append(price)


func step(dt: float) -> void:
	play_time += dt
	price_t += dt
	while price_t >= PRICE_STEP:
		price_t -= PRICE_STEP
		_next_price()


func _next_price() -> void:
	_rng.state = rng_state
	var base := GGDefs.GOLD_PRICE
	var rel := price / base - 1.0
	rel += _rng.randf_range(-0.025, 0.025) - rel * 0.08
	rel = clampf(rel, -0.15, 0.15)
	price = base * (1.0 + rel)
	rng_state = _rng.state
	price_hist.append(price)
	while price_hist.size() > HISTORY:
		price_hist.pop_front()


func can_pay(amount: float) -> bool:
	return money >= amount - 0.001


func pay(amount: float) -> bool:
	if not can_pay(amount):
		return false
	money -= amount
	spent += amount
	return true


## Verkauft Gold aus dem Tresor zum aktuellen Kurs. Rückgabe: Erlös.
func sell_gold(grams: float) -> float:
	var g := clampf(grams, 0.0, gold_safe)
	if g <= 0.0:
		return 0.0
	var income := g * price
	gold_safe -= g
	gold_sold += g
	money += income
	earned += income
	return income


func owns_claim(id: int) -> bool:
	return claims.has(id)


func to_dict() -> Dictionary:
	var cl: Array = []
	for k in claims:
		cl.append(int(k))
	cl.sort()
	return {
		"geld": money, "tresor": gold_safe, "felder": cl, "fahrzeuge": vehicles.duplicate(true), "aktuell": current,
		"kurs": price, "kursverlauf": price_hist.duplicate(), "kurszeit": price_t, "zufall": str(rng_state),
		"spielzeit": play_time,
		"statistik": {"verkauft": gold_sold, "erloes": earned, "ausgaben": spent, "gegraben": dug_total},
	}


func from_dict(d: Dictionary) -> void:
	money = _num(d.get("geld", GGDefs.START_MONEY), -1e12, 1e12)
	gold_safe = _num(d.get("tresor", 0.0), 0.0, 1e12)
	claims = {1: true}
	var cl = d.get("felder", [])
	if cl is Array:
		for c in cl:
			var id := int(c) if (c is int or c is float) else 0
			if not GGDefs.claim(id).is_empty():
				claims[id] = true
	vehicles.clear()
	var vs = d.get("fahrzeuge", [])
	if vs is Array:
		for v in vs:
			if v is Dictionary and not GGDefs.vehicle(str(v.get("id", ""))).is_empty():
				vehicles.append(v.duplicate(true))
	current = clampi(int(_num(d.get("aktuell", 0), 0, 1e6)), 0, maxi(0, vehicles.size() - 1))
	price = _num(d.get("kurs", GGDefs.GOLD_PRICE), GGDefs.GOLD_PRICE * 0.85, GGDefs.GOLD_PRICE * 1.15)
	price_hist.clear()
	var ph = d.get("kursverlauf", [])
	if ph is Array:
		for p in ph:
			if p is int or p is float:
				price_hist.append(clampf(float(p), GGDefs.GOLD_PRICE * 0.85, GGDefs.GOLD_PRICE * 1.15))
	while price_hist.size() < HISTORY:
		price_hist.push_front(price)
	while price_hist.size() > HISTORY:
		price_hist.pop_front()
	price_t = _num(d.get("kurszeit", 0.0), 0.0, PRICE_STEP)
	var rs := str(d.get("zufall", ""))
	if rs.is_valid_int():
		rng_state = rs.to_int()
	play_time = _num(d.get("spielzeit", 0.0), 0.0, 1e9)
	var st = d.get("statistik", {})
	if st is Dictionary:
		gold_sold = _num(st.get("verkauft", 0.0), 0.0, 1e12)
		earned = _num(st.get("erloes", 0.0), 0.0, 1e15)
		spent = _num(st.get("ausgaben", 0.0), 0.0, 1e15)
		dug_total = _num(st.get("gegraben", 0.0), 0.0, 1e12)


static func _num(v, lo: float, hi: float) -> float:
	if v is int or v is float:
		var f := float(v)
		if is_finite(f):
			return clampf(f, lo, hi)
	return clampf(0.0, lo, hi)
