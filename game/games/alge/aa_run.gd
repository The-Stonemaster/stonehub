class_name AARun
extends RefCounted
## Ein Spielstand von Alge Alge Alge: Münzen, Tickets, Einsatz, Glücksbringer (Plätze und Ablage),
## Preistheke, laufende Runde, Statistik und Rekorde. Alle Spielregeln außer der Rechnung des Automaten
## (AAMachine). Kein Verlieren: Wer sich keine Runde mehr leisten kann, bekommt eine Freirunde.
##
## Ablauf: zwischen den Runden kaufen, verkaufen, ausrüsten, Einsatz wählen → Runde starten (7 Spins,
## kostet 10 × Einsatz) → Spins (aktive Glücksbringer dürfen aktiviert werden) → Rundenende: Tickets,
## Zinsen, aktive Glücksbringer laden auf, die Preistheke bekommt neue Ware.

const START_MUENZEN := 50
const START_TICKETS := 3
const SPINS_JE_RUNDE := 7
const RUNDENPREIS := 10      ## eine Runde kostet 10 × Einsatz
const PLAETZE_START := 4
const PLAETZE_MAX := 8
const PLATZ_PREISE := [250, 2_500, 25_000, 250_000]   ## 5. bis 8. Platz, in Münzen
const ABLAGE := 8
const THEKE := 4
const NEU_BESTUECKEN := 10   ## Münzen; verdoppelt sich mit jedem Mal bis zum nächsten Rundenende
const EINSATZ_MAX := 1_000_000_000_000

var muenzen := START_MUENZEN
var tickets := START_TICKETS
var einsatz := 1
var plaetze := PLAETZE_START
var ausgeruestet: Array = []   ## PLAETZE_MAX Einträge: null oder {"id", "ladungen", "takt"}
var ablage: Array = []         ## ABLAGE Einträge
var theke: Array = []          ## THEKE IDs ("" = leer, schon gekauft)
var neu_bestueckt := 0         ## Anzahl seit dem letzten Rundenende
var in_runde := false
var spins_uebrig := 0
var spins_runde := 0           ## Spins dieser Runde insgesamt (für die Anzeige)
var runde := 0                 ## abgeschlossene Runden
var rundengewinn := 0
var rundeneinsatz := 1
var vorgemerkt := {}           ## Wirkungen für den nächsten Spin: glueck, mal, ohne
var statistik := {}
var rekorde := {}              ## bleibt bei „Neues Spiel“ erhalten
var rng := RandomNumberGenerator.new()
var extra := {}                ## Unbekanntes aus neueren Versionen (wird zurückgeschrieben)
var _mods := {}
var _mods_dirty := true


func _init() -> void:
	rng.randomize()
	rekorde = default_records()
	reset()


static func default_stats() -> Dictionary:
	return {"spins": 0, "runden": 0, "jackpots": 0, "gewonnen": 0, "freirunden": 0, "gekauft": 0,
		"verkauft": 0, "aktiviert": 0}


static func default_records() -> Dictionary:
	return {"kontostand": START_MUENZEN, "gewinn": 0, "muster": 0, "jackpots": 0, "einsatz": 1, "runden": 0}


## Neues Spiel: alles zurück auf Anfang, Rekorde bleiben.
func reset() -> void:
	muenzen = START_MUENZEN
	tickets = START_TICKETS
	einsatz = 1
	plaetze = PLAETZE_START
	ausgeruestet = []
	ausgeruestet.resize(PLAETZE_MAX)
	ablage = []
	ablage.resize(ABLAGE)
	theke = []
	theke.resize(THEKE)
	theke.fill("")
	neu_bestueckt = 0
	in_runde = false
	spins_uebrig = 0
	spins_runde = 0
	runde = 0
	rundengewinn = 0
	rundeneinsatz = 1
	vorgemerkt = {}
	statistik = default_stats()
	extra = {}
	_mods_dirty = true
	restock()


## Einsatzstufen 1, 2, 5, 10, 20, 50 … bis EINSATZ_MAX.
static func stake_levels() -> Array:
	var out := []
	var base := 1
	while base <= EINSATZ_MAX:
		for m in [1, 2, 5]:
			if base * m <= EINSATZ_MAX:
				out.append(base * m)
		base *= 10
	return out


# --- Glücksbringer ---------------------------------------------------------------------------------

static func make_entry(id: String) -> Dictionary:
	return {"id": id, "ladungen": AACharms.max_charges(id), "takt": 0}


func equipped_ids() -> Array:
	var out := []
	for i in plaetze:
		var e = ausgeruestet[i]
		if e != null:
			out.append(str(e["id"]))
	return out


func owned_ids() -> Array:
	var out := equipped_ids()
	for i in range(plaetze, PLAETZE_MAX):
		if ausgeruestet[i] != null:
			out.append(str(ausgeruestet[i]["id"]))
	for e in ablage:
		if e != null:
			out.append(str(e["id"]))
	return out


func mods() -> Dictionary:
	if _mods_dirty:
		_mods = AACharms.build_mods(equipped_ids())
		_mods_dirty = false
	return _mods


func mark_dirty() -> void:
	_mods_dirty = true


func get_entry(area: String, i: int) -> Variant:
	var arr: Variant = _area(area)
	if arr == null or i < 0 or i >= arr.size():
		return null
	return arr[i]


func _area(area: String) -> Variant:
	if area == "platz":
		return ausgeruestet
	if area == "ablage":
		return ablage
	return null


func slot_usable(area: String, i: int) -> bool:
	if area == "platz":
		return i >= 0 and i < plaetze
	return area == "ablage" and i >= 0 and i < ABLAGE


## Tauscht zwei Felder (Platz/Ablage). Nur zwischen den Runden und nur auf freigeschalteten Plätzen.
func move_entry(a_area: String, a_i: int, b_area: String, b_i: int) -> bool:
	if in_runde or not slot_usable(a_area, a_i) or not slot_usable(b_area, b_i):
		return false
	var a: Array = _area(a_area)
	var b: Array = _area(b_area)
	var tmp = a[a_i]
	a[a_i] = b[b_i]
	b[b_i] = tmp
	_mods_dirty = true
	return true


func free_index(area: String) -> int:
	var arr: Array = _area(area)
	var n := plaetze if area == "platz" else ABLAGE
	for i in n:
		if arr[i] == null:
			return i
	return -1


## Verkaufen gegen den halben Preis in Tickets. Nur zwischen den Runden.
func sell(area: String, i: int) -> Dictionary:
	if in_runde:
		return {"ok": false, "grund": "Erst nach der Runde"}
	var e = get_entry(area, i)
	if e == null:
		return {"ok": false, "grund": "Hier liegt nichts"}
	var id := str(e["id"])
	var refund := AACharms.sell_price(id)
	_area(area)[i] = null
	tickets = AAMachine.add_sat(tickets, refund)
	statistik["verkauft"] += 1
	_mods_dirty = true
	return {"ok": true, "id": id, "tickets": refund}


## Aktiviert den aktiven Glücksbringer auf Platz i (nur während einer Runde mit Spins übrig).
func activate(i: int) -> Dictionary:
	if not in_runde or spins_uebrig <= 0:
		return {"ok": false, "grund": "Nur während einer Runde"}
	if i < 0 or i >= plaetze or ausgeruestet[i] == null:
		return {"ok": false, "grund": "Kein Glücksbringer"}
	var e: Dictionary = ausgeruestet[i]
	var id := str(e["id"])
	if not AACharms.is_active(id):
		return {"ok": false, "grund": "Nicht aktivierbar"}
	if int(e["ladungen"]) <= 0:
		return {"ok": false, "grund": "Keine Ladung – lädt am Rundenende"}
	e["ladungen"] = int(e["ladungen"]) - 1
	var d := AACharms.def(id)
	var use: Dictionary = d.get("use", {})
	for k: String in use:
		match k:
			"glueck":
				vorgemerkt["glueck"] = int(vorgemerkt.get("glueck", 0)) + int(use[k])
			"mal":
				vorgemerkt["mal"] = AAMachine.mul_sat(int(vorgemerkt.get("mal", 1)), int(use[k]))
			"ohne":
				var list: Array = vorgemerkt.get("ohne", [])
				for s in use[k]:
					if not list.has(s):
						list.append(s)
				vorgemerkt["ohne"] = list
			"spins":
				spins_uebrig += int(use[k])
				spins_runde += int(use[k])
	var consumed := bool(d.get("einmalig", false))
	if consumed:
		ausgeruestet[i] = null
		_mods_dirty = true
	statistik["aktiviert"] += 1
	return {"ok": true, "id": id, "verbraucht": consumed}


## Lädt ausgerüstete aktive Glücksbringer am Rundenende auf. Ergebnis: IDs, die eine Ladung bekamen.
func _recharge() -> Array:
	var out := []
	for i in plaetze:
		var e = ausgeruestet[i]
		if e == null or not AACharms.is_active(str(e["id"])):
			continue
		var d := AACharms.def(str(e["id"]))
		var mx := int(d.get("ladungen", 0))
		var amount := int(d.get("laden", 0))
		if amount <= 0 or int(e["ladungen"]) >= mx:
			e["takt"] = 0
			continue
		e["takt"] = int(e.get("takt", 0)) + 1
		if int(e["takt"]) >= maxi(1, int(d.get("alle", 1))):
			e["takt"] = 0
			e["ladungen"] = mini(mx, int(e["ladungen"]) + amount)
			out.append(str(e["id"]))
	return out


func _recharge_full() -> int:
	var n := 0
	for i in plaetze:
		var e = ausgeruestet[i]
		if e != null and AACharms.is_active(str(e["id"])):
			var mx := AACharms.max_charges(str(e["id"]))
			if int(e["ladungen"]) < mx:
				e["ladungen"] = mx
				n += 1
	return n


func _needs_recharge() -> bool:
	for i in plaetze:
		var e = ausgeruestet[i]
		if e != null and AACharms.is_active(str(e["id"])) and int(e["ladungen"]) < AACharms.max_charges(str(e["id"])):
			return true
	return false


func _has_rechargeable() -> bool:
	for i in plaetze:
		var e = ausgeruestet[i]
		if e != null and AACharms.is_active(str(e["id"])) and not bool(AACharms.def(str(e["id"])).get("einmalig", false)):
			return true
	return false


# --- Preistheke -----------------------------------------------------------------------------------

## Neue Ware: 4 Glücksbringer, die man noch nicht besitzt (gewichtet nach Seltenheit).
func restock() -> void:
	var owned := owned_ids()
	var pool := []
	var pool_w := PackedInt32Array()
	for d: Dictionary in AACharms.LIST:
		var id: String = d["id"]
		if owned.has(id):
			continue
		if str(d["art"]) == "sofort" and not _has_rechargeable():
			continue
		pool.append(id)
		pool_w.append(int(AACharms.RARITY_WEIGHT[int(d["rar"])]))
	for i in THEKE:
		var k := AASym.pick_weighted(rng, pool_w)
		if k < 0:
			theke[i] = ""
			continue
		theke[i] = pool[k]
		pool_w[k] = 0


func reroll_cost() -> int:
	return AAMachine.mul_sat(NEU_BESTUECKEN, 1 << mini(neu_bestueckt, 40))


func reroll() -> Dictionary:
	if in_runde:
		return {"ok": false, "grund": "Erst nach der Runde"}
	var cost := reroll_cost()
	if muenzen < cost:
		return {"ok": false, "grund": "Zu wenig Münzen"}
	muenzen -= cost
	neu_bestueckt += 1
	restock()
	return {"ok": true, "kosten": cost}


func buy(i: int) -> Dictionary:
	if in_runde:
		return {"ok": false, "grund": "Erst nach der Runde"}
	if i < 0 or i >= THEKE or str(theke[i]) == "":
		return {"ok": false, "grund": "Ausverkauft"}
	var id := str(theke[i])
	var p := AACharms.price(id)
	if tickets < p:
		return {"ok": false, "grund": "Zu wenig Tickets"}
	if AACharms.is_instant(id):
		tickets -= p
		theke[i] = ""
		statistik["gekauft"] += 1
		return {"ok": true, "id": id, "wohin": "sofort", "aufgeladen": _recharge_full()}
	var where := "platz"
	var k := free_index("platz")
	if k < 0:
		where = "ablage"
		k = free_index("ablage")
	if k < 0:
		return {"ok": false, "grund": "Kein Platz frei – erst etwas verkaufen"}
	tickets -= p
	theke[i] = ""
	_area(where)[k] = make_entry(id)
	statistik["gekauft"] += 1
	_mods_dirty = true
	return {"ok": true, "id": id, "wohin": where, "index": k}


## Preis für den nächsten Platz (Münzen), -1 wenn alle Plätze frei sind.
func slot_price() -> int:
	if plaetze >= PLAETZE_MAX:
		return -1
	return int(PLATZ_PREISE[plaetze - PLAETZE_START])


func buy_slot() -> Dictionary:
	if in_runde:
		return {"ok": false, "grund": "Erst nach der Runde"}
	var p := slot_price()
	if p < 0:
		return {"ok": false, "grund": "Alle Plätze frei"}
	if muenzen < p:
		return {"ok": false, "grund": "Zu wenig Münzen"}
	muenzen -= p
	plaetze += 1
	_mods_dirty = true
	return {"ok": true, "kosten": p, "plaetze": plaetze}


# --- Runden ---------------------------------------------------------------------------------------

func round_cost(e := -1) -> int:
	return AAMachine.mul_sat(RUNDENPREIS, einsatz if e < 0 else e)


## Höchste Einsatzstufe, die man sich leisten kann (mindestens 1).
func max_affordable_stake() -> int:
	var best := 1
	for s: int in stake_levels():
		if round_cost(s) <= muenzen:
			best = s
	return best


## Einsatz eine Stufe hoch/runter (nur zwischen den Runden, höchstens so viel, wie man bezahlen kann).
func stake_step(dir: int) -> bool:
	if in_runde:
		return false
	var levels := stake_levels()
	var idx := levels.find(einsatz)
	if idx < 0:
		idx = 0
	var n := clampi(idx + dir, 0, levels.size() - 1)
	if dir > 0 and round_cost(levels[n]) > muenzen:
		return false
	if n == idx:
		return false
	einsatz = levels[n]
	return true


func is_free_round() -> bool:
	return muenzen < round_cost(1)


## Startet eine Runde. Reicht das Geld nicht für den Einsatz, wird er gesenkt; reicht es nicht einmal für
## Einsatz 1, spendiert die Spielhalle eine Freirunde.
func start_round() -> Dictionary:
	if in_runde:
		return {"ok": false, "grund": "Runde läuft schon"}
	var free := is_free_round()
	var lowered := false
	if free:
		einsatz = 1
	elif round_cost() > muenzen:
		einsatz = max_affordable_stake()
		lowered = true
	var cost := 0 if free else round_cost()
	muenzen -= cost
	in_runde = true
	spins_runde = SPINS_JE_RUNDE + int(mods()["spins"])
	spins_uebrig = spins_runde
	rundengewinn = 0
	rundeneinsatz = einsatz
	vorgemerkt = {}
	if free:
		statistik["freirunden"] += 1
	rekorde["einsatz"] = maxi(int(rekorde.get("einsatz", 1)), einsatz)
	return {"ok": true, "frei": free, "kosten": cost, "einsatz": einsatz, "gesenkt": lowered, "spins": spins_uebrig}


## Ein Spin (Ergebnis siehe AAMachine.spin). Münzen und Tickets werden sofort gutgeschrieben.
func spin() -> Dictionary:
	if not in_runde or spins_uebrig <= 0:
		return {}
	var pending := vorgemerkt
	var res := AAMachine.spin(rng, mods(), pending, rundeneinsatz)
	res["vorgemerkt"] = pending
	vorgemerkt = {}
	spins_uebrig -= 1
	var won: int = res["total"]
	muenzen = AAMachine.add_sat(muenzen, won)
	tickets = AAMachine.add_sat(tickets, int(res["tickets"]))
	rundengewinn = AAMachine.add_sat(rundengewinn, won)
	statistik["spins"] += 1
	statistik["gewonnen"] = AAMachine.add_sat(int(statistik["gewonnen"]), won)
	if res["jackpot"]:
		statistik["jackpots"] += 1
		rekorde["jackpots"] = int(rekorde.get("jackpots", 0)) + 1
	var new_records := []
	if won > int(rekorde.get("gewinn", 0)):
		rekorde["gewinn"] = won
		new_records.append("gewinn")
	if res["patterns"].size() > int(rekorde.get("muster", 0)):
		rekorde["muster"] = res["patterns"].size()
		new_records.append("muster")
	if _update_balance_record():
		new_records.append("kontostand")
	res["rekorde"] = new_records
	res["runde_fertig"] = spins_uebrig <= 0
	return res


func _update_balance_record() -> bool:
	if muenzen > int(rekorde.get("kontostand", 0)):
		rekorde["kontostand"] = muenzen
		return true
	return false


## Tickets am Rundenende: 1 + √(Rundengewinn / 10 Einsätze), abgerundet.
static func round_tickets(win: int, stake: int) -> int:
	return 1 + int(floor(sqrt(float(win) / (10.0 * float(maxi(1, stake))))))


## Rundenende: Tickets, Zinsen, Aufladen, neue Ware. Ergebnis für die Anzeige.
func end_round() -> Dictionary:
	if not in_runde:
		return {}
	var t := round_tickets(rundengewinn, rundeneinsatz)
	tickets = AAMachine.add_sat(tickets, t)
	var pct := int(mods()["zinsen"])
	var interest := 0
	if pct > 0:
		interest = AAMachine.mul_sat(muenzen, pct) / 100
		muenzen = AAMachine.add_sat(muenzen, interest)
	var charged := _recharge()
	in_runde = false
	spins_uebrig = 0
	vorgemerkt = {}
	runde += 1
	statistik["runden"] += 1
	rekorde["runden"] = maxi(int(rekorde.get("runden", 0)), runde)
	var rec := _update_balance_record()
	neu_bestueckt = 0
	restock()
	if einsatz > max_affordable_stake():
		einsatz = max_affordable_stake()
	return {"gewinn": rundengewinn, "einsatz": rundeneinsatz, "tickets": t, "zinsen": interest,
		"aufgeladen": charged, "rekord": rec, "runde": runde}


# --- Speichern ------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var out := {}
	for k in extra:
		out[k] = extra[k]
	out["muenzen"] = muenzen
	out["tickets"] = tickets
	out["einsatz"] = einsatz
	out["plaetze"] = plaetze
	out["ausgeruestet"] = ausgeruestet.duplicate(true)
	out["ablage"] = ablage.duplicate(true)
	out["theke"] = theke.duplicate()
	out["neu_bestueckt"] = neu_bestueckt
	out["in_runde"] = in_runde
	out["spins_uebrig"] = spins_uebrig
	out["spins_runde"] = spins_runde
	out["runde"] = runde
	out["rundengewinn"] = rundengewinn
	out["rundeneinsatz"] = rundeneinsatz
	out["vorgemerkt"] = vorgemerkt.duplicate(true)
	out["statistik"] = statistik.duplicate()
	return out


const KNOWN := ["muenzen", "tickets", "einsatz", "plaetze", "ausgeruestet", "ablage", "theke", "neu_bestueckt",
	"in_runde", "spins_uebrig", "spins_runde", "runde", "rundengewinn", "rundeneinsatz", "vorgemerkt", "statistik"]


## Liest einen Lauf aus dem Spielstand – alles wird geprüft, Falsches wird ersetzt, Unbekanntes bleibt.
func load_dict(d: Dictionary) -> void:
	reset()
	muenzen = mini(AAMachine.CAP, AASave.count(d.get("muenzen", START_MUENZEN)))
	tickets = mini(AAMachine.CAP, AASave.count(d.get("tickets", START_TICKETS)))
	var e := AASave.count(d.get("einsatz", 1))
	einsatz = e if stake_levels().has(e) else 1
	plaetze = clampi(AASave.count(d.get("plaetze", PLAETZE_START)), PLAETZE_START, PLAETZE_MAX)
	ausgeruestet = _load_entries(d.get("ausgeruestet"), PLAETZE_MAX)
	ablage = _load_entries(d.get("ablage"), ABLAGE)
	if typeof(d.get("theke")) == TYPE_ARRAY:
		for i in THEKE:
			var v = d["theke"][i] if i < d["theke"].size() else ""
			theke[i] = str(v) if typeof(v) == TYPE_STRING and (v == "" or AACharms.has(v)) else ""
	neu_bestueckt = mini(40, AASave.count(d.get("neu_bestueckt", 0)))
	in_runde = d.get("in_runde", false) == true
	spins_uebrig = mini(1000, AASave.count(d.get("spins_uebrig", 0)))
	spins_runde = maxi(spins_uebrig, mini(1000, AASave.count(d.get("spins_runde", spins_uebrig))))
	runde = AASave.count(d.get("runde", 0))
	rundengewinn = mini(AAMachine.CAP, AASave.count(d.get("rundengewinn", 0)))
	var re := AASave.count(d.get("rundeneinsatz", einsatz))
	rundeneinsatz = re if stake_levels().has(re) else einsatz
	if not in_runde:
		spins_uebrig = 0
	if typeof(d.get("vorgemerkt")) == TYPE_DICTIONARY:
		var v: Dictionary = d["vorgemerkt"]
		if v.has("glueck"):
			vorgemerkt["glueck"] = mini(100, AASave.count(v["glueck"]))
		if v.has("mal"):
			vorgemerkt["mal"] = clampi(AASave.count(v["mal"]), 1, 1000)
		if typeof(v.get("ohne")) == TYPE_ARRAY:
			var list := []
			for s in v["ohne"]:
				if typeof(s) == TYPE_STRING and AASym.index_of(s) >= 0:
					list.append(s)
			vorgemerkt["ohne"] = list
	if typeof(d.get("statistik")) == TYPE_DICTIONARY:
		for k in d["statistik"]:
			statistik[str(k)] = AASave.count(d["statistik"][k])
	extra = {}
	for k in d:
		if not KNOWN.has(str(k)):
			extra[str(k)] = d[k]
	# Ware ergänzen, falls die Theke im Spielstand fehlte
	var empty := true
	for t in theke:
		if str(t) != "":
			empty = false
	if empty and typeof(d.get("theke")) != TYPE_ARRAY:
		restock()
	_mods_dirty = true


## Einträge prüfen: {"id": Text, "ladungen": Zahl, "takt": Zahl}; unbekannte IDs (neuere Version) bleiben.
static func _load_entries(raw, n: int) -> Array:
	var out := []
	out.resize(n)
	if typeof(raw) != TYPE_ARRAY:
		return out
	for i in mini(n, raw.size()):
		var v = raw[i]
		if typeof(v) != TYPE_DICTIONARY or typeof(v.get("id")) != TYPE_STRING or str(v["id"]) == "":
			continue
		var e: Dictionary = v.duplicate(true)
		var id := str(e["id"])
		var mx := AACharms.max_charges(id) if AACharms.has(id) else 1000
		e["ladungen"] = mini(mx, AASave.count(e.get("ladungen", 0)))
		e["takt"] = mini(100, AASave.count(e.get("takt", 0)))
		out[i] = e
	return out


func load_records(d) -> void:
	rekorde = default_records()
	if typeof(d) != TYPE_DICTIONARY:
		return
	for k in d:
		rekorde[str(k)] = mini(AAMachine.CAP, AASave.count(d[k]))
