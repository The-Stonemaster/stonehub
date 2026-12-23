extends RefCounted
## Spielt Kehrwerk über die Spiellogik (für test_kehrwerk und zum Abstimmen der Zahlen): stellt ein, verteilt
## Roboter, verkauft, baut aus, übernimmt Viertel und errichtet Projekte – vernünftig, aber nicht perfekt.

var g: KWGame


## Ein ganzer Arbeitstag; alle zwei Stunden wird verwaltet.
func day(dt := 0.1) -> void:
	if g.night:
		g.next_day()
	var due := g.hour
	while not g.night:
		if g.hour >= due:
			manage()
			due += 2.0
		g.step(dt)
	manage()
	g.next_day()


func manage() -> void:
	for r in g.robots:
		if r.job == KWRobot.Job.BROKEN or (r.health < 0.35 and int(g.yard["werkstatt"]) == 0):
			g.repair(r)
	for i in range(g.contracts.size() - 1, -1, -1):
		g.deliver(i)
	for i in range(g.offers.size() - 1, -1, -1):
		if _doable(g.offers[i]):
			g.accept_offer(i)
	for i in range(1, 5):
		g.open_town(i)
	var need := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var next := ""
	for k: String in KWDefs.PROJECTS:
		if g.build_project(k):
			continue
		var p: Dictionary = KWDefs.PROJECTS[k]
		if next == "" and not g.built.has(k) and g.open_towns[int(p["ort"])]:
			next = k
			for m: String in p["mat"]:
				need[KWDefs.MATS.find(m)] = float(p["mat"][m]) + 5.0
	var room := g.storage_max() - g.stored()
	for m in 5:
		if g.goods[m] > need[m] and (g.goods[m] > 25.0 or room < 60.0):
			g.sell(m, g.goods[m] - need[m])
	var reserve := 60.0
	if next != "" and g.towns[int(KWDefs.PROJECTS[next]["ort"])].clean() >= float(KWDefs.PROJECTS[next]["sauber"]):
		reserve = float(KWDefs.PROJECTS[next]["geld"])
	if next != "" and reserve > 60.0:
		for m in 5:      # fehlende Rohstoffe zukaufen, wenn das Geld reicht
			var miss := need[m] - g.goods[m] - g.raw[m]
			if miss > 0.0 and g.money > reserve + miss * g.buy_price(m):
				g.buy(m, miss)
	_replace()
	if g.robots.size() < 4 + g.open_towns.count(true) * 3:
		_hire()
	if g.money > reserve + 100.0:
		for k in KWDefs.YARD_ORDER:
			var want := g.open_towns.count(true) + (1 if k in ["halle", "lager", "sortier"] else 0)
			if int(g.yard[k]) < want and g.money - g.yard_price(k) > reserve * 0.6:
				g.buy_yard(k)
		for r in g.robots:
			for k in KWDefs.MODULE_ORDER:
				if int(r.modules[k]) < g.open_towns.count(true) - 1 or (g.day > 6 and int(r.modules[k]) == 0):
					if g.money - KWRobot.module_price(k, int(r.modules[k])) > reserve:
						g.buy_module(r, k)
	_spread()


## Fehlt ein Modell für Schlick oder Sperrgut und die Halle ist voll, geht die älteste Murmel.
func _replace() -> void:
	if g.robots.size() < g.max_robots() or g.applicants.is_empty():
		return
	var new := g.applicants[0]
	if new.model in ["schluerf", "wuchter"] and _count(new.model) == 0 and g.money > g.hire_price(new) + 50.0:
		for r in g.robots:
			if r.model == "murmel":
				g.dismiss(r)
				g.hire(0, _dirtiest())
				return


## Schafft der Betrieb das? Grob: genug davon im Lager oder im Dreck der offenen Viertel.
func _doable(c: Dictionary) -> bool:
	var need := float(c["ziel"])
	if str(c["art"]) == "raeumen":
		return g.towns[int(c["was"])].left > need * 9.0
	var there := g.goods[int(c["was"])] * (1.0 if str(c["art"]) == "liefern" else 0.0)
	for t in g.towns:
		if g.open_towns[t.index]:
			for i in KWTown.N:
				if t.mat[i] == int(c["was"]) + 1:
					there += t.amount[i] * 0.4
	return there > need


func _hire() -> void:
	var best := -1
	var best_v := 0.0
	for i in g.applicants.size():
		var r := g.applicants[i]
		if g.hire_price(r) > g.money - 40.0:
			continue
		var v := _use(r, _dirtiest()) / (1.0 + 0.7 * _count(r.model))
		if v > best_v:
			best_v = v
			best = i
	if best >= 0:
		g.hire(best, _dirtiest())


func _count(model: String) -> int:
	var n := 0
	for r in g.robots:
		n += 1 if r.model == model else 0
	return n


func _dirtiest() -> int:
	var best := 0
	for i in 5:
		if g.open_towns[i] and g.towns[i].left > g.towns[best].left:
			best = i
	return best


## Wie viel Schrott im Viertel kann dieser Roboter räumen?
func _use(r: KWRobot, town: int) -> float:
	var t := g.towns[town]
	var seen: PackedByteArray = t.reach[r.way()]
	var s := 0.0
	for i in KWTown.N:
		if t.mat[i] != 0 and seen[i] != 0:
			s += t.amount[i] * r.eff(t.mat[i] - 1)
	return s


func _spread() -> void:
	for r in g.robots:
		if r.job in [KWRobot.Job.IDLE, KWRobot.Job.OFF]:
			var best := r.town
			var best_v := _use(r, r.town) * 1.3
			for i in 5:
				if g.open_towns[i]:
					var here := 0
					for o in g.robots:
						here += 1 if o.town == i else 0
					var v := _use(r, i) / (1.0 + 0.15 * here)
					if v > best_v:
						best_v = v
						best = i
			g.assign(r, best)
