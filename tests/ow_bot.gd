extends RefCounted
## Test-Bot für Orbitwerk: spielt über die öffentliche Schnittstelle von OWGame mit echten Kosten.
## Folgt den Missionen (Sonden, Kernmodule), baut freie Plätze nach einem Plan je Körper und wählt danach
## je Lager (Erde / All) das lohnendste Ziel: Nutzen ÷ Kosten in Sekunden Einkommen. Ist das Ziel noch zu
## teuer, spart er darauf (kauft dann nichts anderes aus demselben Lager) – so wie ein Mensch.
## Wird von tests/test_orbitwerk.gd benutzt (Schaffbarkeit, Meilensteine, Spieldauer).

const PLAN := {
	"erde": ["kraftwerk", "mine", "raffinerie", "raketenwerft", "rampe", "mine", "kraftwerk"],
	"mond": ["solar", "bagger", "schmelze", "eisbohrer", "elektrolyse", "bagger"],
	"werft": ["solar", "replikator", "solar", "replikator", "replikator", "solar"],
	"ceres": ["solar", "eisbohrer", "elektrolyse", "dock", "solar"],
	"vesta": ["solar", "drohnen", "erzraffinerie", "dock", "drohnen"],
	"psyche": ["solar", "drohnen", "erzraffinerie", "dock", "erzraffinerie"],
	"helios": ["solar", "segmentfabrik", "katapult", "solar", "segmentfabrik", "segmentfabrik"],
}

var g: OWGame
var log_lines: Array[String] = []
var milestones := {}      ## Name → Spielzeit s
var actions := 0
var target := {}          ## Lager → aktuelles Sparziel (Text)
var _starving := {}


func _init(game: OWGame) -> void:
	g = game


func note(name: String) -> void:
	if not milestones.has(name):
		milestones[name] = g.time_run
		log_lines.append("%s  %s" % [OWDefs.duration(g.time_run), name])


## Spielt sec Sekunden; entscheidet jede Sekunde.
func play(sec: float, stop_at_complete := true) -> void:
	var t := 0.0
	while t < sec:
		g.step(1.0)
		t += 1.0
		decide()
		for e in g.take_events():
			if e["t"] == "mission":
				note("Mission %d: %s" % [int(e["i"]) + 1, OWDefs.MISSIONS[int(e["i"])]["name"]])
		if stop_at_complete and g.segments >= OWDefs.DYSON_TOTAL:
			note("Sphäre fertig")
			return


func decide() -> void:
	# Starts: Startautomatik bis zur Werft, Sonden sobald möglich
	if g.automatik_unlocked and not g.automatik and not g.stations.get("werft", false):
		g.automatik = true
	if g.stations.get("werft", false) and g.automatik:
		g.automatik = false
	for k in ["mond", "guertel", "sonne"]:
		if g.probe_state(k) == "offen" and g.can_launch(k)["ok"]:
			g.launch(k)
	if g.probes.get("mond", false) and not g.automatik_unlocked and float(g.pools["all"]["metall"]) < 400.0:
		if g.can_launch("fracht")["ok"]:
			g.launch("fracht")
	_starving = {}
	for body in g.status:
		for i in g.status[body].size():
			var why := str(g.status[body][i]["why"])
			for r in OWDefs.RES:
				if why == "Wartet auf " + str(OWDefs.RES_NAME[r]):
					_starving[g.pool_of(body) + ":" + r] = true
	for pool in ["erde", "all"]:
		for k in 20:
			if not _act(pool):
				break


## Ein Kauf im Lager pool; false = nichts gekauft (gespart oder nichts zu tun)
func _act(pool: String) -> bool:
	var best := {}
	var best_score := -1.0
	for c in _candidates(pool):
		var secs := _seconds(pool, c["cost"])
		var score := float(c["worth"]) / (secs + 5.0)
		if score > best_score:
			best_score = score
			best = c
	if best.is_empty():
		target.erase(pool)
		return false
	if not g.can_pay(pool, best["cost"]):
		target[pool] = str(best["what"])
		return false
	match str(best["kind"]):
		"build":
			g.build(str(best["body"]), int(best["slot"]), str(best["b"]))
		"upgrade":
			g.upgrade(str(best["body"]), int(best["slot"]))
		"station":
			g.build_station(str(best["body"]))
	actions += 1
	return true


## Kosten in Sekunden Einkommen (Metall und Treibstoff des Lagers)
func _seconds(pool: String, cost: Dictionary) -> float:
	var s := 0.0
	for r in cost:
		var need := float(cost[r])
		var rate := maxf(float(g.rates[pool].get(r, 0.0)), 0.5)
		s += need / rate
	return s


func _candidates(pool: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if pool == "all":
		for st in ["werft", "helios"]:
			if g.opened.get(st, false) and not g.stations.get(st, false):
				if st == "werft" and g.mission < 12:
					continue
				out.append({"kind": "station", "body": st, "cost": g.station_cost(st), "worth": 40.0, "what": "Kernmodul " + st})
	for body in g.slots:
		if g.cost_pool(body) != pool or not g.usable(body):
			continue
		var plan: Array = PLAN.get(body, [])
		for i in g.slots[body].size():
			var s: Dictionary = g.slots[body][i]
			if s["b"] == "":
				if i < plan.size() and str(plan[i]) in g.buildable(body):
					var b := str(plan[i])
					out.append({"kind": "build", "body": body, "slot": i, "b": b, "cost": g.build_cost(b, 0),
						"worth": _build_worth(b), "what": "Bau %s/%s" % [body, b]})
				continue
			var w := _worth(body, i)
			if w <= 0.0:
				continue
			var c := g.upgrade_cost(body, i)
			if c.is_empty():
				continue
			out.append({"kind": "upgrade", "body": body, "slot": i, "cost": c, "worth": w,
				"what": "Ausbau %s/%s" % [body, s["b"]]})
	return out


func _build_worth(b: String) -> float:
	match b:
		"replikator":
			return 30.0
		"segmentfabrik", "katapult":
			return 40.0
		"raketenwerft", "rampe", "dock":
			return 20.0
	return 8.0


## Wie lohnend ist der Ausbau dieses Gebäudes gerade? 0 = nicht.
func _worth(body: String, i: int) -> float:
	var s: Dictionary = g.slots[body][i]
	var b := str(s["b"])
	if b == "replikator" or b == "rampe":
		return 0.0
	var gk := g.grid_of(body)
	var gs := float(g.grid[gk]["s"])
	var head := float(g.grid[gk]["prod"]) - float(g.grid[gk]["need"])
	var d := OWDefs.building(b)
	var art := str(d["art"])
	var lvl := int(s["lvl"])
	# Meilensteine verdoppeln: kurz davor lohnt sich der Ausbau doppelt
	var near_ms := 1.0
	for m in OWDefs.MILESTONES:
		if lvl + 1 == m:
			near_ms = 2.0
	if art == "energie":
		if gs < 0.999:
			return 6.0
		return 1.5 if head < float(g.grid[gk]["need"]) * 0.2 else 0.0
	if gs < 0.98:
		return 0.0
	var st: Dictionary = g.status[body][i]
	if str(st["why"]).begins_with("Wartet") or str(st["why"]).begins_with("Lager leer"):
		return 0.0
	var w := 1.0 / float(lvl)
	for r in d["io"]:
		if r != "energie" and float(d["io"][r]) > 0.0 and _starving.has(g.pool_of(body) + ":" + str(r)):
			w *= 3.0
	match b:
		"raketenwerft":
			return 0.4 / float(lvl) if not g.stations.get("werft", false) else 0.0
		"mine", "raffinerie":
			return w if not g.stations.get("werft", false) else 0.0
		"dock":
			var buf := 0.0
			for r in g.pools[body]:
				buf += float(g.pools[body][r])
			return 3.0 / float(lvl) if buf > 500.0 else 0.0
		"katapult":
			return 3.0 if g.seg_stock > 5.0 else 0.0
		"segmentfabrik":
			return 4.0 / float(lvl) * near_ms
	return w * near_ms
