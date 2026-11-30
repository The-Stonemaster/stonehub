extends SceneTree
## Tests für Alge Alge Alge: Symbole und Muster, Automat (Gewinn, Aufkleber, Glück, Erwartungswert),
## Glücksbringer, Lauf (Runden, Einsatz, Freirunde, Theke, Plätze, Ablage, Verkaufen, Aktivieren),
## Spielstand (versionsübergreifend), Walzen, Ablauf im Spiel, Rechenzeit.
##
##   godot --headless --path game --script ../tests/test_alge.gd

var checks := 0
var failures := 0
const TEST_SAVE := "user://alge_test.json"


func _initialize() -> void:
	await process_frame
	AASave.path = TEST_SAVE
	_clean()
	_test_symbols()
	_test_machine()
	_test_charms()
	_test_run()
	_test_save()
	_test_textures()
	await _test_reels()
	await _test_flow()
	_test_performance()
	_clean()
	print("")
	print("%d Prüfungen, %d Fehler" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(ok: bool, msg: String) -> void:
	checks += 1
	if ok:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FEHL ", msg)


func _clean() -> void:
	AASave.delete()
	for suffix in [".tmp", ".kaputt"]:
		var p := ProjectSettings.globalize_path(TEST_SAVE + suffix)
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(p)


static func grid_of(rows: Array) -> PackedInt32Array:
	var g := PackedInt32Array()
	for r: Array in rows:
		for v in r:
			g.append(int(v))
	return g


## Feld ohne jedes Muster (keine drei gleichen in Reihe, Spalte oder schräg).
static func no_pattern_grid() -> PackedInt32Array:
	return grid_of([[0, 1, 2, 3, 4], [5, 6, 7, 0, 1], [2, 3, 4, 5, 6]])


static func count_ids(pats: Array, pid: String) -> int:
	var n := 0
	for p: Dictionary in pats:
		if p["id"] == pid:
			n += 1
	return n


# --- Symbole und Muster ---------------------------------------------------------------------------

func _test_symbols() -> void:
	print("Symbole und Muster")
	var wsum := 0
	for w in AASym.WEIGHT:
		wsum += w
	check(AASym.COUNT == 8 and AASym.IDS.size() == 8 and AASym.VALUE.size() == 8 and wsum == 100,
		"8 Symbole, Häufigkeiten ergeben 100 %")
	check(AASym.IDS[7] == "alge" and int(AASym.VALUE[7]) == 8 and int(AASym.WEIGHT[7]) == 5,
		"Alge ist das wertvollste und seltenste Symbol (Wert 8, 5 %)")
	check(AASym.find_patterns(no_pattern_grid()).is_empty(), "Feld ohne Muster: nichts gefunden")
	var g := grid_of([[0, 0, 0, 1, 2], [3, 4, 5, 6, 7], [1, 2, 3, 4, 5]])
	var p := AASym.find_patterns(g)
	check(p.size() == 1 and p[0]["id"] == "dreier" and p[0]["sym"] == 0 and Array(p[0]["cells"]) == [0, 1, 2],
		"Dreier oben links (Kirschen)")
	g = grid_of([[1, 3, 3, 3, 3], [0, 4, 5, 6, 7], [2, 1, 0, 4, 5]])
	p = AASym.find_patterns(g)
	check(p.size() == 1 and p[0]["id"] == "vierer", "Vierer zählt nur als Vierer (nicht zusätzlich als Dreier)")
	g = grid_of([[0, 1, 2, 3, 4], [6, 6, 6, 6, 6], [2, 3, 4, 5, 7]])
	p = AASym.find_patterns(g)
	check(p.size() == 1 and p[0]["id"] == "fuenfer" and Array(p[0]["cells"]) == [5, 6, 7, 8, 9], "volle Reihe = Fünfer")
	g = grid_of([[0, 1, 4, 3, 2], [3, 2, 4, 1, 0], [1, 0, 4, 2, 3]])
	p = AASym.find_patterns(g)
	check(p.size() == 1 and p[0]["id"] == "saeule" and Array(p[0]["cells"]) == [2, 7, 12], "Säule in der Mitte")
	g = grid_of([[5, 0, 1, 2, 3], [1, 5, 2, 3, 0], [2, 3, 5, 0, 1]])
	p = AASym.find_patterns(g)
	check(p.size() == 1 and p[0]["id"] == "schraege" and Array(p[0]["cells"]) == [0, 6, 12], "Schräge nach rechts unten")
	g = grid_of([[0, 1, 5, 2, 3], [1, 5, 2, 3, 0], [5, 3, 0, 1, 2]])
	p = AASym.find_patterns(g)
	check(p.size() == 1 and p[0]["id"] == "schraege" and Array(p[0]["cells"]) == [10, 6, 2], "Schräge nach rechts oben")
	g = grid_of([[7, 0, 1, 2, 7], [3, 7, 4, 7, 5], [6, 5, 7, 0, 1]])
	p = AASym.find_patterns(g)
	check(count_ids(p, "zickzack") == 1 and count_ids(p, "schraege") == 2 and p.size() == 3,
		"Zickzack (V) – dazu zählen die beiden enthaltenen Schrägen")
	g = grid_of([[1, 0, 2, 3, 4], [5, 1, 6, 1, 7], [1, 2, 3, 4, 1]])
	check(count_ids(AASym.find_patterns(g), "zickzack") == 0, "Λ mit falscher Spitze ist kein Zickzack")
	g = grid_of([[0, 1, 4, 2, 3], [1, 4, 2, 4, 0], [4, 3, 0, 1, 4]])
	p = AASym.find_patterns(g)
	check(count_ids(p, "zickzack") == 1 and count_ids(p, "schraege") == 2 and p.size() == 3, "Zickzack (Λ) mit zwei Schrägen")
	g = grid_of([[3, 1, 0, 2, 3], [4, 3, 5, 3, 6], [7, 0, 3, 1, 2]])
	check(count_ids(AASym.find_patterns(g), "zickzack") == 1, "V mit Symbol 3 → Zickzack")
	g = grid_of([[1, 2, 2, 2, 3], [2, 2, 2, 2, 2], [4, 2, 2, 2, 5]])
	p = AASym.find_patterns(g)
	check(count_ids(p, "auge") == 1 and count_ids(p, "fuenfer") == 1 and count_ids(p, "dreier") == 2
		and count_ids(p, "saeule") == 3 and count_ids(p, "schraege") == 2 and p.size() == 9,
		"Auge: dazu Fünfer, zwei Dreier, drei Säulen, zwei Schrägen (9 Muster)")
	var all7 := PackedInt32Array()
	all7.resize(15)
	all7.fill(7)
	p = AASym.find_patterns(all7)
	check(count_ids(p, "jackpot") == 1 and p.size() == 18, "Jackpot: alle 15 gleich → 18 Muster")
	var sizes_ok := true
	for spec: Array in [[2, 0, 0], [3, 20, 3], [4, 6, 4], [5, 5, 5], [6, 5, 5], [7, 3, 7], [10, 3, 7], [11, 1, 11], [14, 1, 11], [15, 1, 15], [30, 1, 15]]:
		var shapes := AASym.luck_shapes(spec[0])
		if shapes.size() != spec[1]:
			sizes_ok = false
		for sh: Array in shapes:
			if sh.size() != spec[2]:
				sizes_ok = false
	check(sizes_ok, "Glücksformen: unter 3 nichts, 3 → 20 Dreierformen, 4 Vierer, 5 Fünfer/Zickzack, 7 Kreuz, 11 Auge, 15 Jackpot")
	var shapes_valid := true
	for luck in [3, 4, 5, 7, 11]:
		for sh: Array in AASym.luck_shapes(luck):
			var gg := no_pattern_grid()
			for c: int in sh:
				gg[c] = 7
			if AASym.find_patterns(gg).is_empty():
				shapes_valid = false
	check(shapes_valid, "jede Glücksform ergibt mindestens ein Muster")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var counts := [0, 0, 0]
	for i in 3000:
		counts[AASym.pick_weighted(rng, PackedInt32Array([1, 0, 3]))] += 1
	check(counts[1] == 0 and absf(counts[2] / 3000.0 - 0.75) < 0.04, "gewichtete Auswahl: Gewicht 0 nie, 3:1 ≈ 75 %")
	check(AASym.pick_weighted(rng, PackedInt32Array([0, 0])) == -1, "alle Gewichte 0 → -1")


# --- Automat --------------------------------------------------------------------------------------

func _test_machine() -> void:
	print("Automat")
	var none := AACharms.empty_mods()
	var st := PackedInt32Array()
	st.resize(15)
	var g := grid_of([[0, 0, 0, 1, 2], [3, 4, 5, 6, 7], [1, 2, 3, 4, 5]])
	var r := AAMachine.evaluate(g, st, none, 1)
	check(r["total"] == 1 and r["patterns"].size() == 1 and r["tickets"] == 0, "Dreier Kirschen bei Einsatz 1 = 1 Münze")
	r = AAMachine.evaluate(g, st, none, 5)
	check(r["total"] == 5, "… bei Einsatz 5 = 5 Münzen")
	var sg := st.duplicate()
	sg[1] = AASym.MOD_GOLD
	check(AAMachine.evaluate(g, sg, none, 1)["total"] == 2, "goldenes Feld im Muster verdoppelt")
	sg[2] = AASym.MOD_GOLD
	check(AAMachine.evaluate(g, sg, none, 1)["total"] == 4, "zwei goldene Felder: × 4")
	var tk := st.duplicate()
	tk[0] = AASym.MOD_TICKET
	tk[9] = AASym.MOD_TICKET
	check(AAMachine.evaluate(g, tk, none, 1)["tickets"] == 1, "Ticket-Feld im Muster: +1 Ticket (außerhalb zählt nicht)")
	var lolli := AACharms.build_mods(["kirschlolli"])
	check(AAMachine.evaluate(g, st, lolli, 1)["total"] == 2, "Kirschlolli: Kirschen +1 Wert → 2")
	var lineal := AACharms.build_mods(["lineal"])
	check(AAMachine.evaluate(g, st, lineal, 1)["total"] == 2, "Lineal: Dreier-Faktor +1 → 2")
	var both := AACharms.build_mods(["kirschlolli", "lineal"])
	check(AAMachine.evaluate(g, st, both, 3)["total"] == 12, "beide zusammen bei Einsatz 3: 2 × 2 × 3 = 12")
	var all7 := PackedInt32Array()
	all7.resize(15)
	all7.fill(7)
	r = AAMachine.evaluate(all7, st, none, 1)
	check(r["jackpot"] and r["total"] == 8 * 56 and r["tickets"] == AAMachine.JACKPOT_TICKETS,
		"Jackpot Algen: 8 × 56 = 448 Münzen und 5 Tickets")
	var eye := grid_of([[1, 2, 2, 2, 3], [2, 2, 2, 2, 2], [4, 2, 2, 2, 5]])
	var cat := AACharms.build_mods(["winkekatze"])
	var base_eye: int = AAMachine.evaluate(eye, st, none, 1)["total"]
	check(AAMachine.evaluate(eye, st, cat, 1)["total"] == base_eye * 2, "Winkekatze: ab 3 Mustern doppelt")
	check(AAMachine.evaluate(g, st, cat, 1)["total"] == 1, "Winkekatze: ein Muster – kein Bonus")
	check(AAMachine.evaluate(g, st, none, 1, 3)["total"] == 3, "Taschenrechner (× 3) auf den nächsten Spin")
	var pilz := AACharms.build_mods(["glueckspilz"])
	check(AAMachine.evaluate(no_pattern_grid(), st, pilz, 4, 1, 10.0)["total"] == 4 and
		AAMachine.evaluate(no_pattern_grid(), st, pilz, 4, 1, 10.0)["trost"], "Glückspilz: ohne Muster (Wurf 10 < 50) 1 × Einsatz")
	check(AAMachine.evaluate(no_pattern_grid(), st, pilz, 4, 1, 80.0)["total"] == 0, "Glückspilz: Wurf 80 → nichts")
	var w := AAMachine.weights(none, ["kirsche", "zitrone"])
	check(w[0] == 0 and w[1] == 0 and w[2] == AASym.WEIGHT[2], "Radiergummi: ohne Kirschen und Zitronen")
	var all_ids := []
	for s in AASym.IDS:
		all_ids.append(s)
	w = AAMachine.weights(none, all_ids)
	var wsum := 0
	for v in w:
		wsum += v
	check(wsum == 100, "nie ein leerer Automat (alles entfernt → Grundwerte)")
	check(AAMachine.mul_sat(AAMachine.CAP, 2) == AAMachine.CAP and AAMachine.add_sat(AAMachine.CAP - 1, 5) == AAMachine.CAP
		and AAMachine.mul_sat(3, 4) == 12, "Rechnung mit Obergrenze (15 Stellen) läuft nie über")
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 99
	b.seed = 99
	var ra := AAMachine.spin(a, none, {}, 1)
	var rb := AAMachine.spin(b, none, {}, 1)
	check(ra["grid"] == rb["grid"] and ra["total"] == rb["total"], "gleicher Zufallswert → gleicher Spin")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var jack_ok := true
	var eye_ok := true
	var pat_ok := true
	for i in 100:
		if not AAMachine.spin(rng, none, {"glueck": 15}, 1)["jackpot"]:
			jack_ok = false
		var e := AAMachine.spin(rng, none, {"glueck": 11}, 1)
		if count_ids(e["patterns"], "auge") < 1:
			eye_ok = false
		if AAMachine.spin(rng, none, {"glueck": 3}, 1)["patterns"].is_empty():
			pat_ok = false
	check(jack_ok, "Glück 15: immer Jackpot (100 Spins)")
	check(eye_ok, "Glück 11: immer mindestens ein Auge")
	check(pat_ok, "Glück 3: immer mindestens ein Muster")
	var ev := AAMachine.estimate_ev(none, 20000, 11)
	check(ev > 0.95 and ev < 1.3, "Grund-Erwartung je Spin %.3f Einsätze" % ev)
	check(ev * AARun.SPINS_JE_RUNDE < AARun.RUNDENPREIS, "ohne Glücksbringer bringt eine Runde weniger als sie kostet (%.0f %%)" %
		(100.0 * ev * AARun.SPINS_JE_RUNDE / AARun.RUNDENPREIS))
	var ev2 := AAMachine.estimate_ev(AACharms.build_mods(["lineal", "skateboard"]), 12000, 12)
	check(ev2 * AARun.SPINS_JE_RUNDE > AARun.RUNDENPREIS * 1.1, "zwei gewöhnliche Glücksbringer machen die Runde lohnend (%.0f %%)" %
		(100.0 * ev2 * AARun.SPINS_JE_RUNDE / AARun.RUNDENPREIS))
	var ev4 := AAMachine.estimate_ev(AACharms.build_mods(["lineal", "skateboard", "bauklotz", "kirschlolli"]), 12000, 13)
	check(ev4 > 2.5, "vier passende Glücksbringer: Erwartung %.2f je Spin" % ev4)
	var spark := AACharms.build_mods(["hufeisen"])
	check(is_equal_approx(minf(100.0, AAMachine.SPARK_PCT * float(spark["funken"])), 16.0), "Hufeisen: Funkenflug 16 %")


# --- Glücksbringer --------------------------------------------------------------------------------

func _test_charms() -> void:
	print("Glücksbringer")
	var ids := {}
	var fields_ok := true
	var fx_ok := true
	var known_fx := ["wert", "gewicht", "faktor", "glueck", "glueck_chance", "funken", "gold", "ticket", "zinsen",
		"viele_muster", "spins", "trost"]
	var known_use := ["glueck", "mal", "ohne", "spins", "aufladen"]
	var actives := 0
	for d: Dictionary in AACharms.LIST:
		if ids.has(d["id"]):
			fields_ok = false
		ids[d["id"]] = true
		for k in ["id", "name", "rar", "preis", "art", "text"]:
			if not d.has(k):
				fields_ok = false
		if int(d["preis"]) < 2 or int(d["preis"]) > 7 or int(d["rar"]) < 0 or int(d["rar"]) > 2:
			fields_ok = false
		match str(d["art"]):
			"passiv":
				for k: String in d["fx"]:
					if not known_fx.has(k):
						fx_ok = false
					if k in ["wert", "gewicht"]:
						for sym: String in d["fx"][k]:
							if AASym.index_of(sym) < 0:
								fx_ok = false
					if k == "faktor":
						for pid: String in d["fx"][k]:
							if not AASym.PATTERNS.has(pid) and not AASym.GROUPS.has(pid):
								fx_ok = false
			"aktiv", "sofort":
				for k: String in d["use"]:
					if not known_use.has(k):
						fx_ok = false
				if str(d["art"]) == "aktiv":
					actives += 1
					if int(d.get("ladungen", 0)) < 1:
						fx_ok = false
			_:
				fields_ok = false
	check(AACharms.LIST.size() >= 30 and fields_ok, "%d Glücksbringer, IDs eindeutig, alle Angaben vollständig" % AACharms.LIST.size())
	check(fx_ok, "alle Wirkungen und Symbol-/Musterverweise sind bekannt")
	check(actives == 5, "5 aktive Glücksbringer mit Ladungen")
	var m := AACharms.build_mods(["kirschlolli", "obstsalat", "lineal", "goldfolie", "stempelkarte", "hufeisen", "unbekannt_xyz"])
	check(m["wert"][0] == 2 and m["wert"][1] == 1 and m["faktor"]["dreier"] == 1 and m["faktor"]["fuenfer"] == 1
		and m["gold"] == 2 and m["ticket"] == 2 and m["funken"] == 2, "Wirkungen addieren sich, Gruppe „Reihen“ wird aufgeteilt, Unbekanntes übergangen")
	var m2 := AACharms.build_mods(["wuerfelbecher", "batterie"])
	check(m2["glueck"] == 0 and m2["wert"][0] == 0, "aktive und sofortige Glücksbringer wirken nicht passiv")
	check(AACharms.sell_price("kleeblatt") == 3 and AACharms.sell_price("kirschlolli") == 1 and AACharms.sell_price("nix") == 0,
		"Verkaufspreis: halber Preis, mindestens 1, Unbekanntes 0")
	check(AACharms.is_active("klapphandy") and AACharms.is_instant("batterie") and not AACharms.is_active("lineal"),
		"Arten: aktiv, sofort, passiv")


# --- Lauf -----------------------------------------------------------------------------------------

func _equip(run: AARun, id: String, slot := -1) -> void:
	var k := slot if slot >= 0 else run.free_index("platz")
	run.ausgeruestet[k] = AARun.make_entry(id)
	run.mark_dirty()


func _play_round(run: AARun) -> Dictionary:
	run.start_round()
	while run.spins_uebrig > 0:
		run.spin()
	return run.end_round()


func _test_run() -> void:
	print("Lauf")
	var run := AARun.new()
	run.rng.seed = 5
	run.reset()
	var offers_ok := run.theke.size() == 4
	var seen := {}
	for t in run.theke:
		if str(t) == "" or seen.has(t):
			offers_ok = false
		seen[t] = true
	check(run.muenzen == 50 and run.tickets == 3 and run.einsatz == 1 and run.plaetze == 4 and offers_ok,
		"Start: 50 Münzen, 3 Tickets, Einsatz 1, 4 Plätze, 4 verschiedene Angebote")
	var levels := AARun.stake_levels()
	check(levels.slice(0, 7) == [1, 2, 5, 10, 20, 50, 100] and levels[-1] == AARun.EINSATZ_MAX, "Einsatzstufen 1-2-5")
	check(run.stake_step(1) and run.einsatz == 2 and run.stake_step(1) and run.einsatz == 5 and not run.stake_step(1)
		and run.einsatz == 5, "Einsatz hoch bis 5 (Runde 50 = alle Münzen), höher geht nicht")
	run.stake_step(-1)
	run.stake_step(-1)
	check(run.einsatz == 1 and not run.stake_step(-1), "Einsatz zurück auf 1, tiefer geht nicht")
	var r := run.start_round()
	check(r["ok"] and not r["frei"] and r["kosten"] == 10 and run.muenzen == 40 and run.in_runde and run.spins_uebrig == 7,
		"Runde starten: 10 Münzen, 7 Spins")
	check(not run.stake_step(1) and run.buy(0)["ok"] == false and run.reroll()["ok"] == false and run.buy_slot()["ok"] == false,
		"während der Runde: kein Einsatz, kein Kauf, kein Neubestücken")
	var before := run.muenzen
	var tickets_before := run.tickets
	var res := run.spin()
	check(run.spins_uebrig == 6 and run.muenzen == before + int(res["total"]) and run.tickets == tickets_before + int(res["tickets"])
		and run.statistik["spins"] == 1, "Spin: Gewinn und Tickets sofort gutgeschrieben")
	while run.spins_uebrig > 0:
		run.spin()
	check(run.spin().is_empty(), "keine Spins mehr übrig → kein Spin")
	var win := run.rundengewinn
	var t0 := run.tickets
	var sum := run.end_round()
	check(not run.in_runde and run.runde == 1 and sum["tickets"] == AARun.round_tickets(win, 1) and run.tickets == t0 + sum["tickets"],
		"Rundenende: 1 Ticket + √(Gewinn ÷ 10 Einsätze) = %d" % sum["tickets"])
	check(AARun.round_tickets(0, 1) == 1 and AARun.round_tickets(10, 1) == 2 and AARun.round_tickets(40, 1) == 3
		and AARun.round_tickets(40, 4) == 2, "Ticketformel unabhängig vom Einsatz")
	# Freirunde
	run.muenzen = 3
	r = run.start_round()
	check(r["frei"] and r["kosten"] == 0 and run.muenzen == 3 and run.statistik["freirunden"] == 1, "pleite → Freirunde (kostenlos)")
	run.spins_uebrig = 0
	run.end_round()
	run.muenzen = 60
	run.einsatz = 10
	r = run.start_round()
	check(r["gesenkt"] and run.einsatz == 5 and run.muenzen == 10, "zu hoher Einsatz wird beim Start gesenkt (10 → 5)")
	run.spins_uebrig = 0
	run.end_round()
	# Kaufen
	run.reset()
	run.tickets = 100
	var id0 := str(run.theke[0])
	r = run.buy(0)
	check(r["ok"] and (r["wohin"] == "platz" or r["wohin"] == "sofort") and str(run.theke[0]) == ""
		and run.tickets == 100 - AACharms.price(id0), "Kauf: Tickets weg, Angebot leer")
	check(not run.buy(0)["ok"], "leerer Sockel: nicht kaufbar")
	run.reset()
	run.tickets = 100
	for i in 4:
		_equip(run, ["lineal", "bauklotz", "skateboard", "hufeisen"][i], i)
	run.theke[0] = "kirschlolli"
	r = run.buy(0)
	check(r["ok"] and r["wohin"] == "ablage" and run.ablage[0]["id"] == "kirschlolli", "Plätze voll → Ablage")
	for i in range(1, AARun.ABLAGE):
		run.ablage[i] = AARun.make_entry("brausepulver")
	run.theke[1] = "traubenzucker"
	r = run.buy(1)
	check(not r["ok"] and run.tickets == 100 - 2, "Plätze und Ablage voll → kein Kauf, keine Tickets weg")
	# Batterie
	run.reset()
	_equip(run, "wuerfelbecher", 0)
	run.ausgeruestet[0]["ladungen"] = 0
	run.theke[0] = "batterie"
	run.tickets = 5
	r = run.buy(0)
	check(r["ok"] and r["wohin"] == "sofort" and run.ausgeruestet[0]["ladungen"] == 2 and run.free_index("platz") == 1,
		"Batterie: lädt sofort voll auf, braucht keinen Platz")
	# Restock ohne Besitz
	var owned_ok := true
	for k in 30:
		run.restock()
		for t in run.theke:
			if run.owned_ids().has(t):
				owned_ok = false
	check(owned_ok, "neue Ware enthält nichts, was man schon besitzt")
	run.reset()
	run.ausgeruestet[0] = null
	var no_batt := true
	for k in 40:
		run.restock()
		if run.theke.has("batterie"):
			no_batt = false
	check(no_batt, "Batterie wird nur angeboten, wenn ein aktiver Glücksbringer ausgerüstet ist")
	# Neu bestücken
	run.reset()
	run.muenzen = 100
	var c1 := run.reroll()
	var c2 := run.reroll()
	var c3 := run.reroll()
	check(c1["kosten"] == 10 and c2["kosten"] == 20 and c3["kosten"] == 40 and run.muenzen == 30, "Neu bestücken: 10, 20, 40 Münzen")
	run.start_round()
	run.spins_uebrig = 0
	run.end_round()
	check(run.reroll_cost() == 10, "… nach dem Rundenende wieder 10")
	# Plätze kaufen
	run.reset()
	run.muenzen = 300000
	var p5 := run.buy_slot()
	var p6 := run.buy_slot()
	var p7 := run.buy_slot()
	var p8 := run.buy_slot()
	check(p5["kosten"] == 250 and p6["kosten"] == 2500 and p7["kosten"] == 25000 and p8["kosten"] == 250000 and run.plaetze == 8
		and run.slot_price() == -1 and not run.buy_slot()["ok"], "Plätze 5–8 für 250 / 2.500 / 25.000 / 250.000 Münzen, dann Schluss")
	# Ablage und Wirkung
	run.reset()
	run.ablage[0] = AARun.make_entry("kirschlolli")
	check(run.mods()["wert"][0] == 0, "in der Ablage ohne Wirkung")
	check(run.move_entry("ablage", 0, "platz", 2) and run.ausgeruestet[2]["id"] == "kirschlolli" and run.mods()["wert"][0] == 1,
		"in einen Platz gelegt: wirkt")
	check(not run.move_entry("platz", 2, "platz", 6) and run.ausgeruestet[2] != null, "gesperrter Platz 7: nicht nutzbar")
	_equip(run, "lineal", 0)
	check(run.move_entry("platz", 0, "platz", 2) and run.ausgeruestet[0]["id"] == "kirschlolli" and run.ausgeruestet[2]["id"] == "lineal",
		"zwei Plätze tauschen")
	run.start_round()
	check(not run.move_entry("platz", 0, "ablage", 0) and not run.sell("platz", 0)["ok"], "während der Runde: nicht tauschen oder verkaufen")
	run.spins_uebrig = 0
	run.end_round()
	var tk := run.tickets
	r = run.sell("platz", 2)
	check(r["ok"] and run.ausgeruestet[2] == null and run.tickets == tk + 1 and run.mods()["faktor"].get("dreier", 0) == 0,
		"verkaufen: halber Preis zurück, Wirkung weg")
	check(not run.sell("platz", 2)["ok"], "leeres Fach: nichts zu verkaufen")
	# Aktivieren
	run.reset()
	_equip(run, "wuerfelbecher", 0)
	_equip(run, "klapphandy", 1)
	_equip(run, "glueckskeks", 2)
	_equip(run, "lineal", 3)
	check(not run.activate(0)["ok"], "Aktivieren nur während einer Runde")
	run.start_round()
	r = run.activate(0)
	check(r["ok"] and run.ausgeruestet[0]["ladungen"] == 1 and run.vorgemerkt["glueck"] == 6, "Würfelbecher: Ladung weg, +6 Glück vorgemerkt")
	res = run.spin()
	check(res["luck"] >= 6 and not res["patterns"].is_empty() and run.vorgemerkt.is_empty(), "nächster Spin mit mindestens 6 Glück und Muster")
	var left := run.spins_uebrig
	r = run.activate(1)
	check(r["ok"] and run.spins_uebrig == left + 3 and run.spins_runde == 10, "Klapphandy: sofort +3 Spins")
	check(not run.activate(1)["ok"], "keine Ladung mehr → geht nicht")
	check(not run.activate(3)["ok"], "passiver Glücksbringer ist nicht aktivierbar")
	r = run.activate(2)
	check(r["ok"] and r["verbraucht"] and run.ausgeruestet[2] == null and run.vorgemerkt["glueck"] == 15, "Glückskeks: einmalig, verschwindet")
	res = run.spin()
	check(res["jackpot"], "… nächster Spin ist ein Jackpot")
	while run.spins_uebrig > 0:
		run.spin()
	var s1 := run.end_round()
	check(run.ausgeruestet[0]["ladungen"] == 2 and s1["aufgeladen"].has("wuerfelbecher") and run.ausgeruestet[1]["ladungen"] == 0,
		"Rundenende: Würfelbecher +1 (voll), Klapphandy erst nach 2 Runden")
	_play_round(run)
	check(run.ausgeruestet[1]["ladungen"] == 1, "… Klapphandy nach der zweiten Runde wieder geladen")
	run.reset()
	_equip(run, "freilos", 0)
	run.start_round()
	check(run.spins_uebrig == 9, "Freilos: 9 Spins je Runde")
	run.spins_uebrig = 0
	run.end_round()
	run.reset()
	_equip(run, "sparschwein", 0)
	run.muenzen = 1000
	run.start_round()
	run.spins_uebrig = 0
	var before_i := run.muenzen
	var si := run.end_round()
	check(si["zinsen"] == before_i * 3 / 100 and run.muenzen == before_i + si["zinsen"], "Sparschwein: 3 % Zinsen am Rundenende")
	# Rekorde
	run.reset()
	run.rekorde = AARun.default_records()
	run.muenzen = 5000
	run.einsatz = 100
	run.start_round()
	run.vorgemerkt = {"glueck": 15}
	res = run.spin()
	check(run.rekorde["gewinn"] == res["total"] and run.rekorde["jackpots"] == 1 and run.rekorde["einsatz"] == 100
		and run.rekorde["muster"] == 18 and run.rekorde["kontostand"] == run.muenzen and res["rekorde"].has("gewinn"),
		"Rekorde: größter Gewinn, Jackpots, Einsatz, Muster, Kontostand")
	var rec := run.rekorde.duplicate()
	run.reset()
	check(run.rekorde == rec and run.muenzen == 50, "Neues Spiel: Rekorde bleiben")


# --- Spielstand -----------------------------------------------------------------------------------

func _test_save() -> void:
	print("Spielstand")
	_clean()
	check(not AASave.exists() and AASave.load_file()["lauf"] == null, "ohne Datei: kein Lauf")
	var run := AARun.new()
	run.rng.seed = 2
	run.reset()
	run.muenzen = 123456
	run.tickets = 17
	run.einsatz = 20
	run.plaetze = 6
	_equip(run, "wuerfelbecher", 0)
	run.ausgeruestet[0]["ladungen"] = 1
	_equip(run, "lineal", 5)
	run.ablage[3] = AARun.make_entry("kleeblatt")
	run.theke = ["hufeisen", "", "magnet", "batterie"]
	run.neu_bestueckt = 2
	run.start_round()
	run.spin()
	run.activate(0)
	run.rekorde["jackpots"] = 4
	check(AASave.save_file(run.to_dict(), run.rekorde), "speichern")
	var m := AASave.load_file()
	var r2 := AARun.new()
	r2.load_dict(m["lauf"])
	r2.load_records(m["rekorde"])
	check(r2.muenzen == run.muenzen and r2.tickets == run.tickets and r2.einsatz == 20 and r2.plaetze == 6, "Münzen, Tickets, Einsatz, Plätze")
	check(r2.ausgeruestet[0]["id"] == "wuerfelbecher" and r2.ausgeruestet[0]["ladungen"] == 0 and r2.ausgeruestet[5]["id"] == "lineal"
		and r2.ablage[3]["id"] == "kleeblatt", "Glücksbringer mit Ladungen auf Plätzen und in der Ablage")
	check(r2.theke == run.theke and r2.neu_bestueckt == 2, "Preistheke und Neubestücken")
	check(r2.in_runde and r2.spins_uebrig == run.spins_uebrig and r2.rundeneinsatz == 20 and r2.vorgemerkt.get("glueck", 0) == 6,
		"laufende Runde mit vorgemerktem Glück")
	check(r2.rekorde["jackpots"] == 4 and r2.statistik["spins"] == 1, "Rekorde und Statistik")
	# Unbekanntes aus neueren Versionen
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	d["version"] = 9
	d["zukunft"] = {"x": 1}
	d["lauf"]["neues_feld"] = [1, 2]
	d["lauf"]["ablage"][0] = {"id": "zauberhut_aus_v2", "ladungen": 3, "farbe": "blau"}
	d["lauf"]["ausgeruestet"][1] = {"id": "regenbogen_aus_v2", "ladungen": 0}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	m = AASave.load_file()
	var r3 := AARun.new()
	r3.load_dict(m["lauf"])
	check(r3.ablage[0]["id"] == "zauberhut_aus_v2" and r3.ablage[0]["farbe"] == "blau" and r3.ausgeruestet[1]["id"] == "regenbogen_aus_v2",
		"unbekannte Glücksbringer bleiben liegen (mit ihren Angaben)")
	check(r3.mods()["glueck"] == 0 and AACharms.sell_price("zauberhut_aus_v2") == 0, "… ohne Wirkung, Verkaufswert 0")
	AASave.save_file(r3.to_dict(), r3.rekorde, m)
	var d2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE))
	check(int(d2["version"]) == 9 and d2.has("zukunft") and d2["lauf"].has("neues_feld") and d2["lauf"]["ablage"][0]["farbe"] == "blau",
		"neuere Versionsnummer und Unbekanntes bleiben beim Speichern erhalten")
	# Falsche Typen
	d2["lauf"]["muenzen"] = "viel"
	d2["lauf"]["tickets"] = -5
	d2["lauf"]["einsatz"] = 7
	d2["lauf"]["plaetze"] = 99
	d2["lauf"]["ausgeruestet"] = "kaputt"
	d2["lauf"]["theke"] = [42, "gibtsnicht", "lineal"]
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d2))
	f.close()
	var r4 := AARun.new()
	r4.load_dict(AASave.load_file()["lauf"])
	check(r4.muenzen == 0 and r4.tickets == 0 and r4.einsatz == 1 and r4.plaetze == AARun.PLAETZE_MAX
		and r4.equipped_ids().is_empty() and r4.theke == ["", "", "lineal", ""], "falsche Werte werden ersetzt (keine Abstürze)")
	# Unlesbar
	f = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{kaputt")
	f.close()
	m = AASave.load_file()
	check(m["kaputt"] and m["lauf"] == null and FileAccess.file_exists(TEST_SAVE + ".kaputt"), "unlesbare Datei: leise übergangen, Kopie .kaputt")
	_clean()


# --- Texturen -------------------------------------------------------------------------------------

func _test_textures() -> void:
	print("Texturen")
	var atlas := AATex.symbol_atlas_image()
	check(atlas.get_width() == AATex.CELL * 8 and atlas.get_height() == AATex.CELL * 4, "Symbol-Atlas 8 × 4 Felder")
	var unk := AATex.charm_image("unbekannt")
	var distinct := true
	for d: Dictionary in AACharms.LIST:
		if AATex.charm_image(d["id"]).get_data() == unk.get_data():
			distinct = false
	check(distinct, "jeder Glücksbringer hat ein eigenes Bild")
	var tex := AATex.icon_atlas()
	var last := AATex.icon_region("platz")
	check(tex.get_width() >= last.end.x and tex.get_height() >= last.end.y, "Bilder-Atlas enthält alle Glücksbringer und Sonderbilder")
	var gold := AATex.symbol_uv(3, AATex.V_GOLD)
	check(is_equal_approx(gold.position.x, 3.0 / 8.0) and is_equal_approx(gold.position.y, 0.25), "Atlas-Koordinaten (Melone golden)")


# --- Walzen ---------------------------------------------------------------------------------------

func _test_reels() -> void:
	print("Walzen")
	var reels := AAReels.new()
	root.add_child(reels)
	reels.setup()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var ok := true
	var times := []
	for k in 6:
		var res := AAMachine.spin(rng, AACharms.empty_mods(), {}, 1)
		reels.spin_to(res["grid"], res["stickers"])
		var t := 0.0
		if k % 2 == 1:
			for i in 10:
				reels._process(1.0 / 90.0)
				t += 1.0 / 90.0
			reels.hurry()
		var steps := 0
		while reels.is_spinning() and steps < 2000:
			reels._process(1.0 / 90.0)
			t += 1.0 / 90.0
			steps += 1
		times.append(t)
		if reels.visible_grid() != res["grid"]:
			ok = false
	check(ok, "Walzen halten genau auf dem berechneten Feld an (6 Spins)")
	check(times[0] > 1.2 and times[0] < 2.6, "Drehdauer %.2f s (von links nach rechts)" % times[0])
	check(times[1] < 1.1, "A während des Drehens hält schnell an (%.2f s)" % times[1])
	reels.highlight(PackedInt32Array([0, 6, 12]), Color.RED)
	check(reels.frames[0].visible and reels.frames[6].visible and not reels.frames[1].visible, "Hervorheben einzelner Felder")
	reels.clear_highlights()
	var any := false
	for fr in reels.frames:
		any = any or fr.visible
	check(not any, "Hervorhebung wieder aus")
	reels.queue_free()
	await process_frame


# --- Ablauf ---------------------------------------------------------------------------------------

func _spin_through(game: Node) -> void:
	var guard := 0
	while (game.state == game.State.SPIN or game.state == game.State.SCORE) and guard < 4000:
		if game.state == game.State.SPIN and guard % 20 == 5:
			game.reels.hurry()
		if game.state == game.State.SCORE and guard % 10 == 9:
			game.skip_scoring()
		await process_frame
		guard += 1


func _visible_ui(game: Node) -> Array:
	var out := []
	for n in [game.start_menu, game.pause_menu, game.confirm, game.table, game.help, game.records, game.info, game.logo, game.hud]:
		if n.visible:
			out.append(n.name if n.name != "" else n.get_class())
	return out


func _test_flow() -> void:
	print("Ablauf")
	_clean()
	Engine.time_scale = 6.0
	var game: Node = load("res://games/alge/alge.tscn").instantiate()
	game._test_mode = true
	game.player_input = false
	root.add_child(game)
	while not game.loaded:
		await process_frame
	check(game.state == game.State.START and game.start_menu.visible and game.logo.visible and not game.hud.visible,
		"Start: Startbildschirm mit Logo, Anzeige aus")
	check(not game.is_physics_interpolated() and not game.cam.is_physics_interpolated()
		and not game.reels.is_physics_interpolated() and not game.hud.is_physics_interpolated(),
		"ohne Physik-Interpolation (Kamera, Walzen und Anzeige bewegen sich pro Bild)")
	check(game.start_menu.items == game.START_ITEMS_NEW, "ohne Spielstand: Spiel starten · Rekorde · Steuerung · Hauptmenü")
	game._on_start_chosen(1)
	check(game.state == game.State.RECORDS and game.records.visible and not game.start_menu.visible, "Rekorde anzeigen")
	game._close_overlay()
	check(game.state == game.State.START and game.start_menu.visible, "zurück zum Startbildschirm")
	game._on_start_chosen(0)
	check(game.state == game.State.IDLE and game.hud.visible and not game.start_menu.visible and not game.logo.visible
		and game.station == "automat", "Spiel starten: am Automaten, Anzeige an")
	check(AASave.exists(), "neues Spiel wird gleich gespeichert")
	game.run.rng.seed = 77
	game.stake_step(1)
	check(game.run.einsatz == 2, "Einsatz hoch (▲)")
	game.stake_step(-1)
	game.start_round()
	check(game.run.in_runde and game.run.muenzen == 40 and game.mach["led_kredit"].text == "KREDIT 40", "Runde starten: LED zeigt 40")
	game.go_station("theke")
	check(game.state == game.State.IDLE and game.station == "automat", "während der Runde: Preistheke gesperrt")
	game.pull_lever()
	check(game.state == game.State.SPIN and game.reels.is_spinning(), "Hebel ziehen: Walzen drehen")
	var res: Dictionary = game.last_result
	await _spin_through(game)
	check(game.state == game.State.IDLE and game.reels.visible_grid() == res["grid"], "nach der Wertung: zurück, Walzen zeigen das Ergebnis")
	check(game.mach["led_gewinn"].text == "GEWINN " + AAUi.fmt(int(res["total"])), "LED zeigt den Gewinn")
	var guard := 0
	while game.run.in_runde and guard < 20:
		game.pull_lever()
		await _spin_through(game)
		guard += 1
	check(game.state == game.State.ROUND_END and game.hud.summary_visible(), "nach 7 Spins: Rundenübersicht")
	game.close_summary()
	check(game.state == game.State.IDLE and not game.run.in_runde and game.run.tickets > 3, "Übersicht schließen: zwischen den Runden, Tickets erhalten")
	# Preistheke
	game.run.tickets = 50
	game.run.theke = ["kirschlolli", "wuerfelbecher", "lineal", "kleeblatt"]
	game.go_station("theke")
	check(game.state == game.State.SHOP and game.info.visible and not game.hud.show_bar, "Preistheke: Infotafel statt Glücksbringer-Leiste")
	game.shop_select(1)
	game.shop_buy()
	check(game.run.ausgeruestet[0] != null and game.run.ausgeruestet[0]["id"] == "wuerfelbecher" and game.run.theke[1] == "",
		"Würfelbecher gekauft → Platz 1")
	check(not game.counter["sprites"][1].visible and game.counter["sprites"][0].visible, "Sockel leer, die anderen zeigen ihre Ware")
	game.shop_select(0)
	game.shop_buy()
	game.shop_select(4)
	game.run.muenzen = 300
	game.shop_buy()
	check(game.run.plaetze == 5 and game.run.muenzen == 50, "neuer Platz für 250 Münzen")
	var rr: int = game.run.muenzen
	game.shop_reroll()
	check(game.run.muenzen == rr - 10, "neu bestücken kostet 10 Münzen")
	# Setzkasten
	game.go_station("brett")
	check(game.state == game.State.BOARD and game.info.visible and game.kasten["cursor"].visible, "Setzkasten mit Auswahlrahmen")
	game.board_accept()
	check(game.held.get("area", "") == "platz" and game.held.get("i", -1) == 0, "Würfelbecher angehoben")
	game.board_move(Vector2i(0, 2))
	game.board_accept()
	check(game.run.ablage[0] != null and game.run.ablage[0]["id"] == "wuerfelbecher" and game.run.ausgeruestet[0] == null
		and game.held.is_empty(), "in die Ablage gelegt")
	check(game.kasten["sprites"][8].visible and not game.kasten["locks"][4].visible and game.kasten["locks"][5].visible,
		"Setzkasten zeigt Ablage, freien Platz 5 und gesperrte Plätze")
	game.board_accept()
	game.board_move(Vector2i(0, -2))
	game.board_accept()
	check(game.run.ausgeruestet[0]["id"] == "wuerfelbecher", "zurück auf Platz 1")
	game.board_move(Vector2i(1, 0))
	var tk: int = game.run.tickets
	game.board_sell()
	check(game.state == game.State.CONFIRM and game.confirm.visible, "Verkaufen fragt nach")
	game._on_confirm_chosen(0)
	check(game.state == game.State.BOARD and game.run.ausgeruestet[1] != null, "„Nein“: bleibt")
	game.board_sell()
	game._on_confirm_chosen(1)
	check(game.run.ausgeruestet[1] == null and game.run.tickets == tk + 1, "„Ja“: verkauft (+1 Ticket)")
	# Aktivieren
	game.go_station("automat")
	game.start_round()
	check(game.active_sel == 0 and game.hud.selected_slot == 0, "in der Runde: Würfelbecher markiert")
	game.activate()
	check(game.run.ausgeruestet[0]["ladungen"] == 1 and game.run.vorgemerkt.get("glueck", 0) == 6
		and game._pending_text().contains("+6 Glück"), "aktiviert: „Nächster Spin: +6 Glück“")
	game.pull_lever()
	res = game.last_result
	await _spin_through(game)
	check(int(res["luck"]) >= 6 and not res["patterns"].is_empty(), "Spin mit +6 Glück ergibt ein Muster")
	# Tabelle, Pause, Überlagerungen
	game.open_table()
	check(game.state == game.State.TABLE and game.table.visible, "Gewinntabelle")
	game.close_table()
	game.pause()
	check(paused and game.state == game.State.PAUSE and game.pause_menu.visible and game.pause_menu.items == game.PAUSE_ITEMS,
		"Pause: angehalten, fünf Einträge")
	check(_visible_ui(game).size() == 2, "in der Pause nur Pause-Menü und Anzeige sichtbar")
	game._on_pause_chosen(3)
	check(game.state == game.State.HELP and game.help.visible and not game.pause_menu.visible, "Steuerung")
	game._close_overlay()
	check(game.state == game.State.PAUSE and game.pause_menu.visible, "zurück in die Pause")
	game.resume()
	check(not paused and game.state == game.State.IDLE, "weiter")
	var coins: int = game.run.muenzen
	game.pause()
	game._on_pause_chosen(4)
	await process_frame
	await process_frame
	check(not paused and current_scene != null and current_scene.name == "Main", "Zurück zum Hauptmenü (gespeichert, nicht angehalten)")
	game.queue_free()
	await process_frame
	# Weiterspielen
	var g2: Node = load("res://games/alge/alge.tscn").instantiate()
	g2._test_mode = true
	g2.player_input = false
	root.add_child(g2)
	while not g2.loaded:
		await process_frame
	check(g2.start_menu.items == g2.START_ITEMS_SAVE and g2.run.muenzen == coins and g2.run.in_runde, "mit Spielstand: Weiterspielen (mitten in der Runde)")
	g2._on_start_chosen(0)
	check(g2.state == g2.State.IDLE and g2.run.ausgeruestet[0]["id"] == "wuerfelbecher", "weiter am Automaten")
	g2.save()
	g2._show_start()
	g2._on_start_chosen(1)
	check(g2.state == g2.State.CONFIRM, "Neues Spiel fragt nach")
	g2._on_confirm_chosen(0)
	check(g2.state == g2.State.START and g2.run.muenzen == coins, "„Nein“: alles bleibt")
	var rec: Dictionary = g2.run.rekorde.duplicate()
	g2._on_start_chosen(1)
	g2._on_confirm_chosen(1)
	check(g2.state == g2.State.IDLE and g2.run.muenzen == 50 and g2.run.equipped_ids().is_empty() and g2.run.rekorde == rec,
		"„Ja“: neues Spiel, Rekorde bleiben")
	g2.queue_free()
	await process_frame
	Engine.time_scale = 1.0
	_clean()


# --- Rechenzeit -----------------------------------------------------------------------------------

func _test_performance() -> void:
	print("Rechenzeit")
	var mods := AACharms.build_mods(["lineal", "skateboard", "bauklotz", "kirschlolli", "winkekatze", "kleeblatt", "hufeisen", "goldfolie"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var t0 := Time.get_ticks_usec()
	for i in 2000:
		AAMachine.spin(rng, mods, {}, 10)
	var per := float(Time.get_ticks_usec() - t0) / 2000.0
	print("  Spin samt Wertung: %.0f µs" % per)
	check(per < 400.0, "ein Spin samt Wertung dauert deutlich unter 1 ms")
	var reels := AAReels.new()
	root.add_child(reels)
	reels.setup()
	var r: AAReels.Reel = reels.reels[0]
	t0 = Time.get_ticks_usec()
	for i in 300:
		reels._rebuild(r)
	var per_r := float(Time.get_ticks_usec() - t0) / 300.0
	print("  Walze neu aufbauen: %.0f µs" % per_r)
	check(per_r < 600.0, "eine Walze neu aufbauen dauert unter 0,6 ms")
	reels.queue_free()
