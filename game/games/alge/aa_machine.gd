class_name AAMachine
extends RefCounted
## Der Spielautomat als reine Rechnung: Feld würfeln, Glück anwenden, Muster werten, Gewinn berechnen.
## Kein Zustand – AARun hält Münzen, Glücksbringer usw. und ruft spin() auf.
##
## Gewinn je Muster = (Symbolwert + Boni) × (Musterfaktor + Boni) × 2^(goldene Felder im Muster) × Einsatz.
## Spin gesamt = Summe der Muster × Mehrfach-Boni (Winkekatze, Taschenrechner). Ohne Muster: Trostpreis.
## Glück: ab 3 erzwingt der Automat eine Form mit einem Symbol (siehe AASym.luck_shapes). Dazu kommt bei
## jedem Spin mit 8 % Chance „Funkenflug“: +3 oder +4 Glück.

const CAP := 999_999_999_999_999          ## Höchststand für Münzen und Gewinne (15 Stellen)
const SPARK_PCT := 8.0
const SPARK_MIN := 3
const SPARK_MAX := 4
const JACKPOT_TICKETS := 5


static func mul_sat(a: int, b: int) -> int:
	if a <= 0 or b <= 0:
		return 0
	if a > CAP / b:
		return CAP
	return mini(CAP, a * b)


static func add_sat(a: int, b: int) -> int:
	return mini(CAP, maxi(0, a) + maxi(0, b))


## Wirksame Häufigkeiten: Grundwerte + Glücksbringer, „ohne“-Symbole auf 0.
static func weights(mods: Dictionary, without: Array = []) -> PackedInt32Array:
	var w := PackedInt32Array()
	w.resize(AASym.COUNT)
	for i in AASym.COUNT:
		w[i] = maxi(0, int(AASym.WEIGHT[i]) + int(mods["gewicht"][i]))
	for s in without:
		var si := int(s) if typeof(s) == TYPE_INT else AASym.index_of(str(s))
		if si >= 0 and si < AASym.COUNT:
			w[si] = 0
	var total := 0
	for v in w:
		total += v
	if total <= 0:  # Sicherheitsnetz: nie ein leerer Automat
		for i in AASym.COUNT:
			w[i] = int(AASym.WEIGHT[i])
	return w


static func symbol_value(mods: Dictionary, s: int) -> int:
	return maxi(0, int(AASym.VALUE[s]) + int(mods["wert"][s]))


static func pattern_factor(mods: Dictionary, pid: String) -> int:
	return maxi(0, AASym.base_factor(pid) + int(mods["faktor"].get(pid, 0)))


static func sticker_pct(mods: Dictionary, kind: int) -> float:
	if kind == AASym.MOD_GOLD:
		return minf(AASym.STICKER_MAX_PCT, AASym.GOLD_PCT * float(mods["gold"]))
	return minf(AASym.STICKER_MAX_PCT, AASym.TICKET_PCT * float(mods["ticket"]))


## Ein kompletter Spin. pending: einmalige Wirkungen aus aktivierten Glücksbringern
## {"glueck": n, "mal": n, "ohne": [Symbole]}. Ergebnis:
##   grid, stickers (PackedInt32Array je Feld), luck (Gesamtglück), luck_cells (erzwungene Felder),
##   luck_sym, sparks (Funkenflug), patterns [{id, sym, cells, value, factor, gold, pay}], total,
##   tickets (aus Ticket-Symbolen und Jackpots), jackpot (bool), mult (Mehrfach-Faktor), trost (bool)
static func spin(rng: RandomNumberGenerator, mods: Dictionary, pending: Dictionary, stake: int) -> Dictionary:
	var w := weights(mods, pending.get("ohne", []))
	var grid := PackedInt32Array()
	var stickers := PackedInt32Array()
	grid.resize(AASym.CELLS)
	stickers.resize(AASym.CELLS)
	var gold_pct := sticker_pct(mods, AASym.MOD_GOLD)
	var ticket_pct := sticker_pct(mods, AASym.MOD_TICKET)
	for i in AASym.CELLS:
		grid[i] = AASym.pick_weighted(rng, w)
		var r := rng.randf() * 100.0
		if r < gold_pct:
			stickers[i] = AASym.MOD_GOLD
		elif r < gold_pct + ticket_pct:
			stickers[i] = AASym.MOD_TICKET
		else:
			stickers[i] = AASym.MOD_NONE
	# Glück
	var luck := int(mods["glueck"]) + int(pending.get("glueck", 0))
	for lc: Array in mods["glueck_chance"]:
		if rng.randf() * 100.0 < float(lc[0]):
			luck += int(lc[1])
	var sparks := rng.randf() * 100.0 < minf(100.0, SPARK_PCT * float(mods["funken"]))
	if sparks:
		luck += rng.randi_range(SPARK_MIN, SPARK_MAX)
	var luck_cells := PackedInt32Array()
	var luck_sym := -1
	var shapes := AASym.luck_shapes(luck)
	if not shapes.is_empty():
		luck_sym = AASym.pick_weighted(rng, w)
		var shape: Array = shapes[rng.randi_range(0, shapes.size() - 1)]
		for c: int in shape:
			grid[c] = luck_sym
			luck_cells.append(c)
	var trost_roll := rng.randf() * 100.0
	var res := evaluate(grid, stickers, mods, stake, int(pending.get("mal", 1)), trost_roll)
	res["grid"] = grid
	res["stickers"] = stickers
	res["luck"] = luck
	res["luck_cells"] = luck_cells
	res["luck_sym"] = luck_sym
	res["sparks"] = sparks
	return res


## Wertet ein fertiges Feld aus (auch für Tests und die Gewinntabelle).
static func evaluate(grid: PackedInt32Array, stickers: PackedInt32Array, mods: Dictionary, stake: int,
		extra_mult := 1, trost_roll := 0.0) -> Dictionary:
	var found := AASym.find_patterns(grid)
	var total := 0
	var ticket_cells := {}
	var jackpots := 0
	for p: Dictionary in found:
		var s: int = p["sym"]
		var gold := 0
		for c: int in p["cells"]:
			if stickers.size() > c and stickers[c] == AASym.MOD_GOLD:
				gold += 1
			elif stickers.size() > c and stickers[c] == AASym.MOD_TICKET:
				ticket_cells[c] = true
		p["value"] = symbol_value(mods, s)
		p["factor"] = pattern_factor(mods, p["id"])
		p["gold"] = gold
		var pay := mul_sat(mul_sat(int(p["value"]), int(p["factor"])), 1 << mini(gold, 6))
		pay = mul_sat(pay, maxi(1, stake))
		p["pay"] = pay
		total = add_sat(total, pay)
		if p["id"] == "jackpot":
			jackpots += 1
	var mult := 1
	for vm: Array in mods["viele_muster"]:
		if found.size() >= int(vm[0]):
			mult = mul_sat(mult, int(vm[1]))
	mult = mul_sat(mult, maxi(1, extra_mult))
	var trost := false
	if found.is_empty():
		var amount := 0
		for tr: Array in mods["trost"]:
			if trost_roll < float(tr[0]):
				amount += int(tr[1])
		if amount > 0:
			total = mul_sat(amount, maxi(1, stake))
			trost = true
	else:
		total = mul_sat(total, mult)
	return {"patterns": found, "total": total, "tickets": ticket_cells.size() + jackpots * JACKPOT_TICKETS,
		"jackpot": jackpots > 0, "mult": mult, "trost": trost}


## Erwarteter Gewinn je Spin in Einsätzen (Monte-Carlo; für Tests und Feinabstimmung).
static func estimate_ev(mods: Dictionary, samples: int, seed_v := 1) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var sum := 0
	for i in samples:
		sum += int(spin(rng, mods, {}, 1)["total"])
	return float(sum) / float(maxi(1, samples))
