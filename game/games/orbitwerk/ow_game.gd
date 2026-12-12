class_name OWGame
extends RefCounted
## Spiellogik von Orbitwerk – ohne Grafik, damit Tests und Bot sie direkt nutzen können.
##
## Wirtschaft in festen Schritten (ECON_DT): erst die Energienetze (Erde / All), dann alle Gebäude in einer
## festen Reihenfolge (Energie → Abbau → Wandler → Fertigung → Transport). Jedes Gebäude läuft anteilig:
## Energie-Deckung des Netzes × Verfügbarkeit seiner Eingänge. Dazu Raketenbau, Starts und Flüge, Routen,
## Replikator-Wachstum, Dyson-Segmente, Missionen, Prestige („Neues Sonnensystem“) und Offline-Ertrag.

const ECON_DT := 0.1

var econ_dt := ECON_DT                ## Tests und Bot dürfen gröber rechnen

var system_no := 1
var sternkarten := 0
var sternkarten_total := 0
var techs := {}                       ## Schlüssel → Stufe (bleibt beim Prestige)

var pools := {}                       ## "erde", "all", "ceres", "vesta", "psyche" → {Rohstoff: t}
var opened := {}                      ## erkundete Körper
var stations := {}                    ## gebaute Kernmodule ("werft", "helios")
var slots := {}                       ## Körper → Array[{b, lvl, p}]
var probes := {}                      ## gestartete (angekommene) Sonden
var rockets := 0
var rocket_p := 0.0
var rocket_paid := false
var launch_cd := 0.0
var flights: Array[Dictionary] = []   ## {typ: "fracht"/"sonde", ziel, t, dauer, menge}
var automatik_unlocked := false
var automatik := false
var tanken := false
var mission := 0
var stats := {}
var segments := 0
var seg_stock := 0.0
var time_run := 0.0
var time_total := 0.0
var offline_total := 0.0
var clock := 0.0

## pro Wirtschaftsschritt berechnet (für Anzeige)
var grid := {"erde": {"prod": 0.0, "need": 0.0, "s": 1.0}, "all": {"prod": 0.0, "need": 0.0, "s": 1.0}}
var status := {}                      ## Körper → Array[{f, why}]
var rates := {}                       ## Lager → {Rohstoff: t/s}
var _acc := {}
var _acc_t := 0.0
var _econ_t := 0.0
var _order: Array = []                ## [[Körper, Platz]] in Verarbeitungsreihenfolge
var _order_dirty := true
var events: Array[Dictionary] = []
var quiet := false                    ## keine Ereignisse (Offline-Rechnung)


static func create(sys := 1, tech := {}, karten := 0, karten_total := 0) -> OWGame:
	OWDefs.ensure()
	var g := OWGame.new()
	g.system_no = sys
	g.techs = tech.duplicate()
	g.sternkarten = karten
	g.sternkarten_total = karten_total
	g._reset_system()
	return g


func _reset_system() -> void:
	pools = {"erde": {"metall": 0.0, "treibstoff": 0.0}}
	for p in ["all"] + OWDefs.ASTEROIDS:
		pools[p] = {"regolith": 0.0, "metall": 0.0, "treibstoff": 0.0, "eis": 0.0}
	var k := tech("kapital")
	pools["erde"]["metall"] = 80.0 + 500.0 * k
	pools["erde"]["treibstoff"] = 500.0 * k
	opened = {"erde": true, "sonne": true, "werft": true}
	probes = {}
	if tech("karten") > 0:
		opened["mond"] = true
		probes["mond"] = true
	stations = {}
	slots = {}
	status = {}
	for bd in OWDefs.BODIES:
		var arr: Array = []
		var st: Array = []
		for i in int(bd["slots"]):
			arr.append({"b": "", "lvl": 0, "p": 0.0})
			st.append({"f": 0.0, "why": ""})
		slots[bd["key"]] = arr
		status[bd["key"]] = st
	slots["erde"][0] = {"b": "kraftwerk", "lvl": 1, "p": 0.0}
	slots["erde"][1] = {"b": "mine", "lvl": 1, "p": 0.0}
	rockets = 0
	rocket_p = 0.0
	rocket_paid = false
	launch_cd = 0.0
	flights.clear()
	automatik_unlocked = tech("automatik") > 0
	automatik = false
	tanken = false
	mission = 0
	stats = {"fracht_metall": 0.0, "all_metall": 0.0, "all_treibstoff": 0.0, "route_t": 0.0, "segmente": 0.0,
		"starts": 0.0, "sonden": 0.0}
	segments = 0
	seg_stock = 0.0
	time_run = 0.0
	rates = {}
	_acc = {}
	for p in pools:
		rates[p] = {}
		_acc[p] = {}
		for r in pools[p]:
			rates[p][r] = 0.0
			_acc[p][r] = 0.0
	_order_dirty = true
	if mission < OWDefs.MISSIONS.size():
		_check_missions()


func tech(key: String) -> int:
	return int(techs.get(key, 0))


func take_events() -> Array[Dictionary]:
	var e := events
	events = []
	return e


func _event(d: Dictionary) -> void:
	if not quiet:
		events.append(d)


# --- Abfragen ------------------------------------------------------------------------------------

func pool_of(body: String) -> String:
	return str(OWDefs.body(body).get("pool", "all"))


func cost_pool(body: String) -> String:
	return "erde" if body == "erde" else "all"


func grid_of(body: String) -> String:
	return "erde" if body == "erde" else "all"


func usable(body: String) -> bool:
	if not opened.get(body, false):
		return false
	if body == "werft" or body == "helios":
		return stations.get(body, false)
	return true


func dyson_frac() -> float:
	return float(segments) / float(OWDefs.DYSON_TOTAL)


func slot(body: String, i: int) -> Dictionary:
	return slots[body][i]


## Vervielfacher je Stufe: Stufe × 2 je erreichtem Meilenstein (10, 25, 50, …)
static func level_mult(lvl: int) -> float:
	if lvl <= 0:
		return 0.0
	var m := float(lvl)
	for s in OWDefs.MILESTONES:
		if lvl >= s:
			m *= 2.0
	return m


## Bonus eines Gebäudes auf einem Körper (Technologien, Ort) für seine Erzeugung
func out_bonus(b: String, body: String) -> float:
	var f := 1.0
	var art := str(OWDefs.building(b).get("art", ""))
	if art == "abbau":
		f *= 1.0 + 0.25 * tech("bohrer")
	if art == "energie":
		f *= 1.0 + 0.2 * tech("solar")
	match b:
		"solar":
			if body in OWDefs.ASTEROIDS:
				f *= 0.5
			elif body == "helios":
				f *= 5.0
		"eisbohrer":
			if body == "ceres":
				f *= 3.0
		"drohnen":
			if body == "vesta":
				f *= 1.5
		"erzraffinerie":
			if body == "psyche":
				f *= 2.0
	return f


func build_cost(b: String, lvl: int) -> Dictionary:
	var d := OWDefs.building(b)
	var out := {}
	var mul := pow(float(d["g"]), lvl) * (1.0 - 0.1 * tech("werkzeug"))
	for r in d["cost"]:
		out[r] = ceilf(float(d["cost"][r]) * mul)
	return out


func can_pay(pool: String, cost: Dictionary) -> bool:
	for r in cost:
		if float(pools[pool].get(r, 0.0)) + 1e-6 < float(cost[r]):
			return false
	return true


func _pay(pool: String, cost: Dictionary) -> void:
	for r in cost:
		pools[pool][r] = maxf(0.0, float(pools[pool][r]) - float(cost[r]))


func count_of(b: String, body := "") -> int:
	var n := 0
	for bk in slots:
		if body != "" and bk != body:
			continue
		for s in slots[bk]:
			if s["b"] == b:
				n += 1
	return n


func levels_of(b: String) -> int:
	var n := 0
	for bk in slots:
		for s in slots[bk]:
			if s["b"] == b:
				n += int(s["lvl"])
	return n


## Was darf auf diesen Körper? [Schlüssel …] in Katalog-Reihenfolge
func buildable(body: String) -> Array[String]:
	var out: Array[String] = []
	for d in OWDefs.BUILDINGS:
		if not (body in d["wo"]):
			continue
		if int(d["max"]) > 0 and count_of(str(d["key"]), body) >= int(d["max"]):
			continue
		if str(d["key"]) == "replikator" and not stations.get("werft", false):
			continue
		out.append(str(d["key"]))
	return out


func can_build(body: String, i: int, b: String) -> Dictionary:
	if not usable(body):
		return {"ok": false, "why": "Noch nicht erreichbar"}
	if slots[body][i]["b"] != "":
		return {"ok": false, "why": "Platz belegt"}
	if not (b in buildable(body)):
		return {"ok": false, "why": "Hier nicht möglich"}
	var c := build_cost(b, 0)
	if not can_pay(cost_pool(body), c):
		return {"ok": false, "why": "Zu wenig im Lager"}
	return {"ok": true, "why": ""}


func build(body: String, i: int, b: String) -> bool:
	if not can_build(body, i, b)["ok"]:
		return false
	_pay(cost_pool(body), build_cost(b, 0))
	slots[body][i] = {"b": b, "lvl": 1, "p": 0.0}
	_order_dirty = true
	_event({"t": "build", "body": body, "slot": i, "b": b})
	_check_missions()
	return true


func upgrade_cost(body: String, i: int) -> Dictionary:
	var s: Dictionary = slots[body][i]
	if s["b"] == "" or s["b"] == "replikator":
		return {}
	return build_cost(str(s["b"]), int(s["lvl"]))


func can_upgrade(body: String, i: int) -> bool:
	var c := upgrade_cost(body, i)
	return not c.is_empty() and can_pay(cost_pool(body), c)


func upgrade(body: String, i: int) -> bool:
	if not can_upgrade(body, i):
		return false
	_pay(cost_pool(body), upgrade_cost(body, i))
	slots[body][i]["lvl"] = int(slots[body][i]["lvl"]) + 1
	var lvl := int(slots[body][i]["lvl"])
	_event({"t": "upgrade", "body": body, "slot": i, "lvl": lvl, "meilenstein": lvl in OWDefs.MILESTONES})
	_check_missions()
	return true


## Rückerstattung beim Abreißen: die Hälfte aller bezahlten Stufen
func refund(body: String, i: int) -> Dictionary:
	var s: Dictionary = slots[body][i]
	if s["b"] == "":
		return {}
	var d := OWDefs.building(str(s["b"]))
	var g := float(d["g"])
	var lv := 1 if s["b"] == "replikator" else int(s["lvl"])
	var mul := float(lv) if is_equal_approx(g, 1.0) else (pow(g, lv) - 1.0) / (g - 1.0)
	mul *= (1.0 - 0.1 * tech("werkzeug")) * 0.5
	var out := {}
	for r in d["cost"]:
		out[r] = floorf(float(d["cost"][r]) * mul)
	return out


func demolish(body: String, i: int) -> bool:
	var s: Dictionary = slots[body][i]
	if s["b"] == "":
		return false
	var back := refund(body, i)
	for r in back:
		pools[cost_pool(body)][r] = float(pools[cost_pool(body)][r]) + float(back[r])
	if s["b"] == "raketenwerft":
		rocket_p = 0.0
		if rocket_paid:
			pools["erde"]["metall"] = float(pools["erde"]["metall"]) + OWDefs.ROCKET_COST
		rocket_paid = false
	slots[body][i] = {"b": "", "lvl": 0, "p": 0.0}
	status[body][i] = {"f": 0.0, "why": ""}
	_order_dirty = true
	_event({"t": "demolish", "body": body, "slot": i})
	return true


## Kernmodul einer Station
func station_cost(body: String) -> Dictionary:
	var c: Dictionary = OWDefs.STATION_COST.get(body, {})
	var out := {}
	for r in c:
		out[r] = ceilf(float(c[r]) * (1.0 - 0.1 * tech("werkzeug")))
	return out


func can_build_station(body: String) -> Dictionary:
	if not OWDefs.STATION_COST.has(body) or stations.get(body, false):
		return {"ok": false, "why": ""}
	if not opened.get(body, false):
		return {"ok": false, "why": "Erst eine Sonde schicken"}
	if not can_pay("all", station_cost(body)):
		return {"ok": false, "why": "Zu wenig im All-Lager"}
	return {"ok": true, "why": ""}


func build_station(body: String) -> bool:
	if not can_build_station(body)["ok"]:
		return false
	_pay("all", station_cost(body))
	stations[body] = true
	_event({"t": "station", "body": body})
	_check_missions()
	return true


# --- Raketen und Starts --------------------------------------------------------------------------

func werft_level() -> int:
	for s in slots["erde"]:
		if s["b"] == "raketenwerft":
			return int(s["lvl"])
	return 0


func rampe_level() -> int:
	for s in slots["erde"]:
		if s["b"] == "rampe":
			return int(s["lvl"])
	return 0


func rocket_cap() -> int:
	var l := werft_level()
	return 0 if l == 0 else OWDefs.ROCKET_CAP + l


func rocket_time() -> float:
	return OWDefs.ROCKET_TIME / (1.0 + 0.5 * float(maxi(werft_level(), 1) - 1))


func payload() -> float:
	return OWDefs.PAYLOAD * (1.0 + 0.5 * float(maxi(rampe_level(), 1) - 1))


func launch_pause() -> float:
	return OWDefs.LAUNCH_PAUSE / (1.0 + 0.25 * float(maxi(rampe_level(), 1) - 1))


## Treibstoff eines Erdstarts: {"erde": t, "all": t} (Orbitales Tanken teilt auf, wenn im All genug da ist)
func launch_fuel(total: float) -> Dictionary:
	total *= 1.0 - 0.15 * tech("triebwerke")
	if tanken:
		var sky := total * (1.0 - OWDefs.TANKEN_EARTH)
		if float(pools["all"]["treibstoff"]) >= sky:
			return {"erde": total * OWDefs.TANKEN_EARTH, "all": sky}
	return {"erde": total, "all": 0.0}


func fracht_cost() -> Dictionary:
	var f := launch_fuel(payload() * OWDefs.FUEL_PER_T)
	return {"metall": payload(), "erde_t": float(f["erde"]), "all_t": float(f["all"])}


func probe_cost(key: String) -> Dictionary:
	var p: Dictionary = OWDefs.PROBE_BY_KEY[key]
	if str(p["from"]) == "all":
		return {"erde_t": 0.0, "all_t": float(p["fuel"]) * (1.0 - 0.15 * tech("triebwerke"))}
	var f := launch_fuel(float(p["fuel"]))
	return {"erde_t": float(f["erde"]), "all_t": float(f["all"])}


func probe_state(key: String) -> String:
	if probes.get(key, false):
		return "fertig"
	for f in flights:
		if f["typ"] == "sonde" and f["ziel"] == key:
			return "unterwegs"
	return "offen"


## Startliste der Rampe: [{key, name, ok, why, cost}] – Sonden (noch offen) und Fracht
func launch_options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in OWDefs.PROBES:
		var k := str(p["key"])
		if probe_state(k) == "fertig":
			continue
		if k == "guertel" and not probes.get("mond", false):
			continue
		if k == "sonne" and not stations.get("werft", false):
			continue
		var r := can_launch(k)
		out.append({"key": k, "name": str(p["name"]), "ok": r["ok"], "why": r["why"], "cost": probe_cost(k)})
	if probes.get("mond", false):
		var r := can_launch("fracht")
		out.append({"key": "fracht", "name": "Frachtrakete (%s Metall)" % OWDefs.t(payload()), "ok": r["ok"], "why": r["why"],
			"cost": fracht_cost()})
	return out


func can_launch(key: String) -> Dictionary:
	var from_all := key == "sonne"
	if not from_all:
		if rampe_level() == 0:
			return {"ok": false, "why": "Keine Startrampe"}
		if launch_cd > 0.0:
			return {"ok": false, "why": "Rampe wird vorbereitet"}
		if rockets < 1:
			return {"ok": false, "why": "Keine Rakete bereit"}
	var c: Dictionary
	if key == "fracht":
		if not probes.get("mond", false):
			return {"ok": false, "why": "Erst den Mond erkunden"}
		c = fracht_cost()
		if float(pools["erde"]["metall"]) < float(c["metall"]):
			return {"ok": false, "why": "Zu wenig Metall auf der Erde"}
	else:
		if probe_state(key) != "offen":
			return {"ok": false, "why": "Schon gestartet"}
		if key == "sonne" and not stations.get("werft", false):
			return {"ok": false, "why": "Braucht die Orbitalwerft"}
		c = probe_cost(key)
	if float(pools["erde"]["treibstoff"]) + 1e-6 < float(c["erde_t"]):
		return {"ok": false, "why": "Zu wenig Treibstoff auf der Erde"}
	if float(pools["all"]["treibstoff"]) + 1e-6 < float(c["all_t"]):
		return {"ok": false, "why": "Zu wenig Treibstoff im All"}
	return {"ok": true, "why": ""}


func launch(key: String) -> bool:
	if not can_launch(key)["ok"]:
		return false
	var c: Dictionary
	if key == "fracht":
		c = fracht_cost()
		pools["erde"]["metall"] = float(pools["erde"]["metall"]) - float(c["metall"])
	else:
		c = probe_cost(key)
	pools["erde"]["treibstoff"] = maxf(0.0, float(pools["erde"]["treibstoff"]) - float(c["erde_t"]))
	pools["all"]["treibstoff"] = maxf(0.0, float(pools["all"]["treibstoff"]) - float(c["all_t"]))
	if key != "sonne":
		rockets -= 1
		launch_cd = launch_pause()
	stats["starts"] = float(stats["starts"]) + 1.0
	var dauer: float = OWDefs.FLIGHT["fracht" if key == "fracht" else key]
	var fl := {"typ": "fracht" if key == "fracht" else "sonde", "ziel": key, "t": 0.0, "dauer": dauer,
		"menge": float(c.get("metall", 0.0))}
	flights.append(fl)
	_event({"t": "launch", "typ": fl["typ"], "ziel": key})
	return true


func _arrive(f: Dictionary) -> void:
	if f["typ"] == "fracht":
		pools["all"]["metall"] = float(pools["all"]["metall"]) + float(f["menge"])
		stats["fracht_metall"] = float(stats["fracht_metall"]) + float(f["menge"])
		_event({"t": "arrive", "typ": "fracht", "menge": f["menge"]})
	else:
		var k := str(f["ziel"])
		probes[k] = true
		stats["sonden"] = float(stats["sonden"]) + 1.0
		for b in OWDefs.PROBE_BY_KEY[k]["opens"]:
			opened[b] = true
		_event({"t": "arrive", "typ": "sonde", "ziel": k})
	_check_missions()


# --- Takt ----------------------------------------------------------------------------------------

## Spielzeit weiterrechnen (Wirtschaft in festen Schritten)
func step(delta: float) -> void:
	clock += delta
	time_run += delta
	time_total += delta
	_econ_t += delta
	while _econ_t >= econ_dt - 1e-9:
		_econ_t -= econ_dt
		econ(econ_dt)


func _rebuild_order() -> void:
	_order_dirty = false
	_order.clear()
	for bk in slots:
		for i in slots[bk].size():
			var b := str(slots[bk][i]["b"])
			if b != "":
				_order.append([int(OWDefs.building(b)["stage"]), bk, i])
	_order.sort_custom(func(a, c): return a[0] < c[0] if a[0] != c[0] else (str(a[1]) + str(a[2])) < (str(c[1]) + str(c[2])))


func econ(dt: float) -> void:
	if _order_dirty:
		_rebuild_order()
	_energy()
	var before := _snapshot()
	for o in _order:
		_run(str(o[1]), int(o[2]), dt)
	_rockets(dt)
	_flights(dt)
	_after(before, dt)
	_check_missions()


func _snapshot() -> Dictionary:
	var s := {}
	for p in pools:
		s[p] = (pools[p] as Dictionary).duplicate()
	return s


func _after(before: Dictionary, dt: float) -> void:
	for p in pools:
		for r in pools[p]:
			_acc[p][r] = float(_acc[p][r]) + float(pools[p][r]) - float(before[p][r])
	_acc_t += dt
	if _acc_t >= 1.0:
		for p in pools:
			for r in pools[p]:
				var v := float(_acc[p][r]) / _acc_t
				rates[p][r] = v if absf(float(rates[p][r])) < 1e-9 else lerpf(float(rates[p][r]), v, 0.5)
				_acc[p][r] = 0.0
		_acc_t = 0.0


func _energy() -> void:
	for g in grid:
		grid[g]["prod"] = 0.0
		grid[g]["need"] = 0.0
	grid["all"]["prod"] = float(segments) * OWDefs.SEGMENT_POWER * (1.0 + 0.2 * tech("solar"))
	for bk in slots:
		if not usable(bk):
			continue
		var gk := grid_of(bk)
		for s in slots[bk]:
			if s["b"] == "":
				continue
			var e := float(OWDefs.building(str(s["b"]))["io"].get("energie", 0.0))
			var m := float(s["lvl"]) if s["b"] == "replikator" else level_mult(int(s["lvl"]))
			if e > 0.0:
				grid[gk]["prod"] = float(grid[gk]["prod"]) + e * m * out_bonus(str(s["b"]), bk)
			elif e < 0.0:
				grid[gk]["need"] = float(grid[gk]["need"]) - e * m
	for g in grid:
		var need := float(grid[g]["need"])
		grid[g]["s"] = 1.0 if need <= 0.0 else clampf(float(grid[g]["prod"]) / need, 0.0, 1.0)


func _run(bk: String, i: int, dt: float) -> void:
	var s: Dictionary = slots[bk][i]
	var st: Dictionary = status[bk][i]
	if not usable(bk):
		st["f"] = 0.0
		st["why"] = "Nicht erreichbar"
		return
	var b := str(s["b"])
	var d := OWDefs.building(b)
	var io: Dictionary = d["io"]
	var pool := pool_of(bk)
	var gs := float(grid[grid_of(bk)]["s"])
	var lvl := int(s["lvl"])
	var m := float(lvl) if b == "replikator" else level_mult(lvl)
	var why := ""
	var f := 1.0
	if float(io.get("energie", 0.0)) < 0.0:
		f = gs
		if gs < 0.999:
			why = "Zu wenig Energie (%s)" % OWDefs.pct(gs)
	match b:
		"raketenwerft", "rampe":
			st["f"] = f
			st["why"] = why
			return
		"dock":
			_dock(bk, i, dt)
			return
		"katapult":
			_katapult(bk, i, dt, f, why)
			return
		"segmentfabrik":
			_segmentfabrik(bk, i, dt, f, why, m)
			return
	# Eingänge
	for r in io:
		var v := float(io[r])
		if r == "energie" or v >= 0.0:
			continue
		var need := -v * m * f * dt
		if need <= 0.0:
			continue
		var have := float(pools[pool][r])
		if have < need:
			var frac := have / need
			if frac < 0.999 and (why == "" or frac * f < f):
				why = "Wartet auf %s" % OWDefs.RES_NAME[r]
			f *= frac
	var bonus := out_bonus(b, bk)
	for r in io:
		var v := float(io[r])
		if r == "energie":
			continue
		var amt := v * m * f * dt
		if v > 0.0:
			amt *= bonus
			pools[pool][r] = float(pools[pool][r]) + amt
			if pool != "erde":
				if r == "metall":
					stats["all_metall"] = float(stats["all_metall"]) + amt
				elif r == "treibstoff":
					stats["all_treibstoff"] = float(stats["all_treibstoff"]) + amt
		else:
			pools[pool][r] = maxf(0.0, float(pools[pool][r]) + amt)
	st["f"] = f
	st["why"] = why if f < 0.999 else ""
	if b == "replikator":
		_replicate(bk, i, dt)


func _replicate(bk: String, i: int, dt: float) -> void:
	var s: Dictionary = slots[bk][i]
	var lvl := int(s["lvl"])
	if lvl >= OWDefs.REP_MAX:
		return
	var k := (1.0 + 0.3 * tech("replikator")) / OWDefs.REP_GROW
	s["p"] = float(s["p"]) + dt * k * sqrt(float(lvl)) * float(grid["all"]["s"])
	if float(s["p"]) >= 1.0:
		var cost := rep_grow_cost(lvl)
		if float(pools["all"]["metall"]) >= cost:
			pools["all"]["metall"] = float(pools["all"]["metall"]) - cost
			s["p"] = float(s["p"]) - 1.0
			s["lvl"] = lvl + 1
			if (lvl + 1) % 10 == 0:
				_event({"t": "upgrade", "body": bk, "slot": i, "lvl": lvl + 1, "meilenstein": false})
		else:
			s["p"] = 1.0
			status[bk][i]["why"] = "Wächst, sobald %s Metall da sind" % OWDefs.t(cost)


static func rep_grow_cost(lvl: int) -> float:
	return roundf(OWDefs.REP_GROW_COST * (1.0 + float(lvl) / 50.0))


func _dock(bk: String, i: int, dt: float) -> void:
	var s: Dictionary = slots[bk][i]
	var st: Dictionary = status[bk][i]
	var cap := dock_cap(int(s["lvl"])) * dt
	var buf: Dictionary = pools[bk]
	var moved := 0.0
	var fuel_need := 0.0
	for r in ["metall", "treibstoff", "eis", "regolith"]:
		var left := cap - moved
		if left <= 0.0:
			break
		var take := minf(left, float(buf[r]))
		if take <= 0.0:
			continue
		# Treibstoff für die Frachter: erst aus dem Asteroiden, dann aus dem All-Lager
		var fuel := take * OWDefs.DOCK_FUEL
		var have := float(buf["treibstoff"]) - (take if r == "treibstoff" else 0.0) + float(pools["all"]["treibstoff"])
		if have < fuel_need + fuel:
			take = maxf(0.0, (have - fuel_need) / OWDefs.DOCK_FUEL)
			take = minf(take, float(buf[r]))
			fuel = take * OWDefs.DOCK_FUEL
		buf[r] = float(buf[r]) - take
		pools["all"][r] = float(pools["all"][r]) + take
		moved += take
		fuel_need += fuel
	var from_buf := minf(fuel_need, float(buf["treibstoff"]))
	buf["treibstoff"] = float(buf["treibstoff"]) - from_buf
	pools["all"]["treibstoff"] = maxf(0.0, float(pools["all"]["treibstoff"]) - (fuel_need - from_buf))
	stats["route_t"] = float(stats["route_t"]) + moved
	st["f"] = moved / cap if cap > 0.0 else 0.0
	if moved <= 0.0:
		var empty := true
		for r in buf:
			if float(buf[r]) > 0.01:
				empty = false
		st["why"] = "Lager leer" if empty else "Zu wenig Treibstoff für Frachter"
	else:
		st["why"] = ""


func dock_cap(lvl: int) -> float:
	return OWDefs.DOCK_CAP * level_mult(lvl) * (1.0 + 0.3 * tech("frachter"))


func _segmentfabrik(bk: String, i: int, dt: float, f: float, why: String, m: float) -> void:
	var st: Dictionary = status[bk][i]
	var need := 40.0 * m * f * dt
	var have := float(pools["all"]["metall"])
	if need > 0.0 and have < need:
		f *= have / need
		why = "Wartet auf Metall"
		need = have
	pools["all"]["metall"] = have - need
	seg_stock += need / OWDefs.SEGMENT_METAL
	st["f"] = f
	st["why"] = why if f < 0.999 else ""


func segment_rate_cap(lvl: int) -> float:
	return OWDefs.KATAPULT_RATE * level_mult(lvl)


func _katapult(bk: String, i: int, dt: float, f: float, why: String) -> void:
	var st: Dictionary = status[bk][i]
	var s: Dictionary = slots[bk][i]
	if segments >= OWDefs.DYSON_TOTAL:
		st["f"] = 0.0
		st["why"] = "Die Sphäre ist vollständig"
		return
	var add := segment_rate_cap(int(s["lvl"])) * f * dt
	s["p"] = minf(float(s["p"]) + add, 4.0 + add)
	var placed := 0
	while float(s["p"]) >= 1.0 and seg_stock >= 1.0 and segments < OWDefs.DYSON_TOTAL:
		if float(pools["all"]["treibstoff"]) < OWDefs.SEGMENT_FUEL:
			why = "Wartet auf Treibstoff"
			break
		pools["all"]["treibstoff"] = float(pools["all"]["treibstoff"]) - OWDefs.SEGMENT_FUEL
		seg_stock -= 1.0
		s["p"] = float(s["p"]) - 1.0
		segments += 1
		placed += 1
	if placed > 0:
		stats["segmente"] = float(segments)
		_event({"t": "segment", "n": placed, "segments": segments})
		if segments >= OWDefs.DYSON_TOTAL:
			_event({"t": "dyson_complete"})
	if seg_stock < 1.0 and float(s["p"]) >= 1.0 and why == "":
		why = "Wartet auf Segmente"
	st["f"] = f if why == "" else 0.0
	st["why"] = why


func _rockets(dt: float) -> void:
	var cap := rocket_cap()
	if cap > 0 and rockets < cap:
		if not rocket_paid:
			if float(pools["erde"]["metall"]) >= OWDefs.ROCKET_COST:
				pools["erde"]["metall"] = float(pools["erde"]["metall"]) - OWDefs.ROCKET_COST
				rocket_paid = true
		if rocket_paid:
			rocket_p += dt * float(grid["erde"]["s"]) / rocket_time()
			# bei großen Schritten (Offline) mehrere Raketen je Schritt
			while rocket_p >= 1.0 and rocket_paid:
				rocket_p -= 1.0
				rocket_paid = false
				rockets += 1
				_event({"t": "rocket"})
				if rockets < cap and float(pools["erde"]["metall"]) >= OWDefs.ROCKET_COST:
					pools["erde"]["metall"] = float(pools["erde"]["metall"]) - OWDefs.ROCKET_COST
					rocket_paid = true
			if not rocket_paid:
				rocket_p = 0.0
	launch_cd = maxf(0.0, launch_cd - dt)
	# Die Automatik lässt eine Rakete für Sonden übrig, solange noch eine Erd-Sonde offen ist
	if automatik and automatik_unlocked and launch_cd <= 0.0 and rockets > (1 if _earth_probe_open() else 0):
		if can_launch("fracht")["ok"]:
			launch("fracht")
	# Zustand der Werft und Rampe für die Anzeige
	for i in slots["erde"].size():
		var s: Dictionary = slots["erde"][i]
		if s["b"] == "raketenwerft":
			var w := ""
			if rockets >= cap:
				w = "Lager voll (%d Raketen)" % rockets
			elif not rocket_paid:
				w = "Wartet auf %s Metall" % OWDefs.t(OWDefs.ROCKET_COST)
			status["erde"][i]["why"] = w
			status["erde"][i]["f"] = 0.0 if w != "" else float(grid["erde"]["s"])
		elif s["b"] == "rampe":
			status["erde"][i]["f"] = 1.0 if rockets > 0 else 0.0
			status["erde"][i]["why"] = "" if rockets > 0 else "Wartet auf eine Rakete"


func _earth_probe_open() -> bool:
	for p in OWDefs.PROBES:
		if str(p["from"]) == "erde" and probe_state(str(p["key"])) == "offen":
			return true
	return false


func _flights(dt: float) -> void:
	var i := 0
	while i < flights.size():
		var f: Dictionary = flights[i]
		f["t"] = float(f["t"]) + dt
		if float(f["t"]) >= float(f["dauer"]):
			flights.remove_at(i)
			_arrive(f)
		else:
			i += 1


# --- Missionen -----------------------------------------------------------------------------------

func mission_progress(i: int) -> float:
	if i >= OWDefs.MISSIONS.size():
		return 1.0
	var m: Dictionary = OWDefs.MISSIONS[i]
	match str(m["typ"]):
		"build":
			return clampf(float(count_of(str(m["b"]))) / float(m["n"]), 0.0, 1.0)
		"build_on":
			var a := 1.0 if count_of(str(m["b"]), str(m["on"])) >= int(m["n"]) else 0.0
			var b := 1.0 if count_of(str(m["also"]), str(m["on"])) >= 1 else 0.0
			return (a + b) * 0.5
		"level":
			return clampf(float(levels_of(str(m["b"]))) / float(m["n"]), 0.0, 1.0)
		"launch":
			return 1.0 if probes.get(str(m["b"]), false) else (0.5 if probe_state(str(m["b"])) == "unterwegs" else 0.0)
		"stat":
			return clampf(float(stats.get(str(m["b"]), 0.0)) / float(m["n"]), 0.0, 1.0)
		"station":
			return 1.0 if stations.get(str(m["b"]), false) else 0.0
		"dyson":
			return clampf(dyson_frac() / float(m["n"]), 0.0, 1.0)
	return 0.0


func mission_value_text(i: int) -> String:
	if i >= OWDefs.MISSIONS.size():
		return ""
	var m: Dictionary = OWDefs.MISSIONS[i]
	match str(m["typ"]):
		"stat":
			return "%s / %s" % [OWDefs.fmt(float(stats.get(str(m["b"]), 0.0))), OWDefs.fmt(float(m["n"]))]
		"level":
			return "Stufe %d / %d" % [levels_of(str(m["b"])), int(m["n"])]
		"dyson":
			return "%s / %s" % [OWDefs.pct(dyson_frac()), OWDefs.pct(float(m["n"]))]
	return OWDefs.pct(mission_progress(i))


func _check_missions() -> void:
	while mission < OWDefs.MISSIONS.size() and mission_progress(mission) >= 1.0:
		var m: Dictionary = OWDefs.MISSIONS[mission]
		var rw: Dictionary = m.get("reward", {})
		for p in rw:
			for r in rw[p]:
				pools[p][r] = float(pools[p][r]) + float(rw[p][r])
		match str(m.get("unlock", "")):
			"automatik":
				automatik_unlocked = true
			"tanken":
				tanken = true
		_event({"t": "mission", "i": mission})
		mission += 1


# --- Prestige ------------------------------------------------------------------------------------

func can_prestige() -> bool:
	return dyson_frac() >= OWDefs.PRESTIGE_MIN


func prestige_gain() -> int:
	var f := dyson_frac()
	if f < OWDefs.PRESTIGE_MIN:
		return 0
	return int(floorf(f * 20.0 + 1e-6)) + (10 if segments >= OWDefs.DYSON_TOTAL else 0)


func start_new_system() -> int:
	var gain := prestige_gain()
	if gain <= 0:
		return 0
	sternkarten += gain
	sternkarten_total += gain
	system_no += 1
	_reset_system()
	_event({"t": "prestige", "gain": gain})
	return gain


func tech_price(key: String) -> int:
	var t: Dictionary = OWDefs.TECH_BY_KEY[key]
	var lv := tech(key)
	if lv >= int(t["max"]):
		return -1
	return int(t["price"][lv])


func buy_tech(key: String) -> bool:
	var p := tech_price(key)
	if p < 0 or sternkarten < p:
		return false
	sternkarten -= p
	techs[key] = tech(key) + 1
	# sofort wirksame Technologien
	if key == "automatik":
		automatik_unlocked = true
	_event({"t": "tech", "key": key})
	return true


# --- Offline -------------------------------------------------------------------------------------

func offline_rate() -> float:
	return OWDefs.OFFLINE_RATE[clampi(tech("offline"), 0, OWDefs.OFFLINE_RATE.size() - 1)]


## Rechnet abwesende Zeit nach (mit dem Offline-Anteil). Ergebnis: {"zeit": s, "metall": t, "segmente": n}
func apply_offline(away: float) -> Dictionary:
	if away <= 1.0:
		return {"zeit": 0.0}
	var eff := minf(away, OWDefs.OFFLINE_MAX) * offline_rate()
	var m0 := float(pools["all"]["metall"]) + float(pools["erde"]["metall"])
	var s0 := segments
	var mis0 := mission
	var n := clampi(int(ceilf(eff / 2.0)), 1, 2000)
	var dt := eff / float(n)
	quiet = true
	for k in n:
		econ(dt)
	quiet = false
	offline_total += eff
	time_total += eff
	time_run += eff
	for k in range(mis0, mission):
		_event({"t": "mission", "i": k})
	return {"zeit": eff, "metall": float(pools["all"]["metall"]) + float(pools["erde"]["metall"]) - m0,
		"segmente": segments - s0}
