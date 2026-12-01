extends SceneTree
## Tests für Steinclicker (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_steinclicker.gd
## Daten, Zahlenformat, Preise, Produktion und Klopfen, Upgrades, Goldsteine und Effekte, Erfolge, Urgestein
## und Erbe, Offline-Ertrag, Spielstände (versionsübergreifend), echte Spielszene (genau ein Takt je
## Physiktakt, A-Drücke, Touchscreen, Bereiche, Pause, Übersicht, neues Zeitalter), Klänge – und ein Bot,
## der zwei Stunden spielt (Meilensteine) und die Rechenzeit misst.

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	SCSave.dir = "user://steinclicker_test"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCSave.dir))
	_clean_saves()
	SCDefs.ensure()
	_test_data()
	_test_format()
	_test_prices()
	_test_production()
	_test_upgrades()
	_test_gold()
	_test_achievements()
	_test_prestige()
	_test_offline()
	_test_save()
	await _test_scene()
	_test_bot()
	_test_sounds()
	_clean_saves()
	print("%d Prüfungen, %d Fehler" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FEHLER ", what)


func near(a: float, b: float, rel := 1e-6) -> bool:
	return absf(a - b) <= maxf(absf(b) * rel, 1e-9)


func _clean_saves() -> void:
	for i in range(1, SCSave.SLOTS + 1):
		SCSave.delete_slot(i)
		for ext in [".kaputt", ".tmp"]:
			var p := ProjectSettings.globalize_path(SCSave.slot_path(i) + ext)
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)


# --- Daten ---------------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	check(SCDefs.BUILDINGS.size() == 16, "16 Gebäude")
	var ok_order := true
	for b in range(1, SCDefs.BUILDINGS.size()):
		if float(SCDefs.BUILDINGS[b]["cost"]) <= float(SCDefs.BUILDINGS[b - 1]["cost"]) or float(SCDefs.BUILDINGS[b]["cps"]) <= float(SCDefs.BUILDINGS[b - 1]["cps"]):
			ok_order = false
	check(ok_order, "Gebäude werden teurer und stärker")
	var keys := {}
	var dup := false
	for u in SCDefs.UPGRADES:
		if keys.has(u["key"]):
			dup = true
		keys[u["key"]] = true
	check(not dup and SCDefs.UPGRADES.size() == 9 + 15 * 8 + 7 + 14 + 3, "153 Upgrades mit eindeutigen Schlüsseln (%d)" % SCDefs.UPGRADES.size())
	keys.clear()
	dup = false
	for a in SCDefs.ACHIEVEMENTS:
		if keys.has(a["key"]):
			dup = true
		keys[a["key"]] = true
	check(not dup and SCDefs.ACHIEVEMENTS.size() >= 100, "%d Erfolge mit eindeutigen Schlüsseln" % SCDefs.ACHIEVEMENTS.size())
	check(SCDefs.ERBE.size() == 9 and SCDefs.ERBE_BY_KEY.size() == 9, "9 Erbe-Verbesserungen")
	var needs_ok := true
	for e in SCDefs.ERBE:
		if str(e[3]) != "" and not SCDefs.ERBE_BY_KEY.has(e[3]):
			needs_ok = false
	check(needs_ok, "Erbe-Voraussetzungen gibt es")
	var tier_ok := true
	for b in range(1, 16):
		var last := 0.0
		for t in 8:
			var u: Dictionary = SCDefs.UP_BY_KEY["%s_%d" % [SCDefs.BUILDINGS[b]["key"], t + 1]]
			if float(u["price"]) <= last or int(u["b"]) != b:
				tier_ok = false
			last = float(u["price"])
	check(tier_ok, "Gebäude-Upgrades je Stufe teurer")
	var forbidden := false
	for f in DirAccess.get_files_at("res://games/steinclicker"):
		if f.ends_with(".gd"):
			var txt := FileAccess.get_file_as_string("res://games/steinclicker/" + f).to_lower()
			if txt.contains("cook" + "ie") or txt.contains("kek" + "s"):
				forbidden = true
	check(not forbidden, "kein Name des Vorbilds im Code")


func _test_format() -> void:
	print("Zahlenformat")
	check(SCDefs.fmt(0.1, 1) == "0,1", "0,1")
	check(SCDefs.fmt(12.34, 1) == "12,3", "12,3")
	check(SCDefs.fmt(5.0, 1) == "5", "ganze Zahl ohne Komma")
	check(SCDefs.fmt(1234.0) == "1.234", "Tausenderpunkt")
	check(SCDefs.fmt(999999.0) == "999.999", "999.999")
	check(SCDefs.fmt(1.0e6) == "1,000 Mio.", "1,000 Mio.")
	check(SCDefs.fmt(1234567.0) == "1,234 Mio.", "1,234 Mio.")
	check(SCDefs.fmt(2.5e9) == "2,500 Mrd.", "Milliarden")
	check(SCDefs.fmt(3.4e15) == "3,400 Brd.", "Billiarden")
	check(SCDefs.fmt(999999999.9) == "999,999 Mio.", "kein Aufrunden auf 1000 Mio.")
	check(SCDefs.fmt(1e70).begins_with("1,000e70"), "sehr große Zahlen wissenschaftlich")
	check(SCDefs.fmt_name(1e12) == "1 Bio." and SCDefs.fmt_name(1000) == "1.000", "runde Namen")
	check(SCDefs.stones_count(1.0) == "1 Stein" and SCDefs.stones_count(2.0) == "2 Steine", "Einzahl und Mehrzahl")
	check(SCDefs.fmt_duration(3725) == "1 h 2 min" and SCDefs.fmt_duration(75) == "1 min 15 s", "Dauer")
	check(SCDefs.fmt_pct(0.25) == "25 %" and SCDefs.fmt_pct(0.075) == "7,5 %", "Prozent")


# --- Preise und Produktion -------------------------------------------------------------------

func _test_prices() -> void:
	print("Preise")
	var g := SCGame.create(1)
	check(g.building_price(0, 1) == 15.0, "erster Meißel 15")
	var sum := 0.0
	for i in 10:
		sum += SCDefs.building_price(1, 5 + i, 1)
	check(absf(SCDefs.building_price(1, 5, 10) - sum) <= 10.0, "Preis für 10 = Summe der Einzelpreise (bis auf Rundung)")
	check(not g.buy_building(0, 1), "ohne Steine kein Kauf")
	g.stones = 100.0
	check(g.buy_building(0, 1) and g.owned[0] == 1 and near(g.stones, 85.0), "Meißel gekauft, 15 Steine weg")
	check(g.building_price(0, 1) == ceilf(15.0 * 1.15), "zweiter Meißel 15 % teurer")
	g.buy_amount = 10
	var p10 := g.building_price(0)
	g.stones = p10 - 1.0
	check(not g.buy_building(0), "×10 nicht bezahlbar")
	g.stones = p10
	check(g.buy_building(0) and g.owned[0] == 11 and g.stones < 1.0, "×10 gekauft")
	g.erbe["e_haendler"] = true
	check(near(g.building_price(1, 1), ceilf(SCDefs.building_price(1, 0, 1) * 0.95)), "Händlerblut: 5 % billiger")
	check(not g.can_buy_building(8, 1), "verdecktes Gebäude nicht kaufbar")


func _test_production() -> void:
	print("Produktion und Klopfen")
	var g := SCGame.create(1)
	check(g.click_value() == 1.0 and g.cps == 0.0, "Start: 1 Stein je Klopfer, keine Produktion")
	g.click()
	check(g.stones == 1.0 and g.clicks_era == 1 and g.hand_era == 1.0, "Klopfer zählt")
	g.owned[0] = 10
	g.owned[1] = 2
	g.recalc()
	check(near(_raw(g), 10 * 0.1 + 2 * 1.0) and near(g.cps, _raw(g) * g.global_mult), "10 Meißel + 2 Steinmetze = 3/s (vor Boni)")
	var before := g.stones
	for i in 90:
		g.step(1.0 / 90.0)
	check(near(g.stones - before, g.cps, 0.05), "eine Sekunde bringt die Steine/s")
	g.bought["m_gehaertet"] = true
	g.recalc()
	check(near(_raw(g), 10 * 0.2 + 2.0) and g.click_value() == 2.0, "Gehärteter Meißel: Meißel und Klopfer × 2")
	g.bought["m_tausend"] = true
	g.recalc()
	check(near(g.meissel_each, 0.2 + 0.1 * 2) and near(g.click_value(), 2.0 + 0.1 * 2), "Tausend Meißel: +0,1 je anderes Gebäude")
	g.bought["m_million"] = true
	g.recalc()
	check(near(g.meissel_each, 0.2 + 0.5 * 2), "Millionen Meißel: Bonus × 5")
	g.bought["steinmetz_1"] = true
	g.recalc()
	check(near(g.building_cps[1], 4.0), "Bronze-Steinmetz: Steinmetze × 2")
	# Faktoren auf einem frischen Stand (ohne automatisch freigeschaltete Erfolge)
	var f := SCGame.create(1)
	f.owned[1] = 10
	f.recalc()
	var c0 := f.cps
	check(near(c0, 10.0), "frischer Stand: 10 Steinmetze = 10/s")
	f.bought["s_sandstein"] = true
	f.recalc()
	check(near(f.cps, c0 * 1.05), "Sandstein: +5 %")
	c0 = f.cps
	f.prestige = 10
	f.recalc()
	check(near(f.cps, c0 * 1.10), "Urgestein-Stufe 10: +10 %")
	c0 = f.cps
	f.achievements["klick_1"] = true
	f.achievements["aera_0"] = true
	f.recalc()
	check(near(f.cps, c0 * 1.02), "2 Erfolge: +2 %")
	f.erbe["e_ruhm"] = true
	f.recalc()
	check(near(f.cps, c0 * 1.04), "Ruhmeshalle: Erfolge zählen doppelt")
	var cv := g.click_value()
	g.bought["h_holz"] = true
	g.recalc()
	check(near(g.click_value(), cv + g.cps * 0.01), "Holzhammer: Klopfer +1 % der Steine/s")
	check(near(g.building_share(1) + g.building_share(0), 1.0), "Anteile ergeben 100 %")


func _raw(g: SCGame) -> float:
	var r := 0.0
	for v in g.building_cps:
		r += v
	return r


func _test_upgrades() -> void:
	print("Upgrades")
	var g := SCGame.create(1)
	check(g.available_upgrades().is_empty(), "am Anfang keine Upgrades")
	g.stones = 1000.0
	g.buy_building(0, 1)
	var keys := []
	for u in g.available_upgrades():
		keys.append(u["key"])
	check(keys.has("m_gehaertet") and keys.has("m_hartmetall") and not keys.has("m_pressluft"), "1 Meißel schaltet zwei Meißel-Upgrades frei")
	var sorted := true
	var list := g.available_upgrades()
	for i in range(1, list.size()):
		if float(list[i]["price"]) < float(list[i - 1]["price"]):
			sorted = false
	check(sorted, "nach Preis sortiert")
	var ev := g.take_events()
	check(ev.any(func(e): return e["t"] == "upgrades" and e["neu"]), "Ereignis bei neuen Upgrades")
	check(g.buy_upgrade("m_gehaertet") and g.bought.has("m_gehaertet"), "Upgrade gekauft")
	check(not g.available_upgrades().any(func(u): return u["key"] == "m_gehaertet"), "gekauftes Upgrade verschwindet aus der Liste")
	check(not g.buy_upgrade("m_gehaertet"), "nicht zweimal kaufbar")
	check(not g.buy_upgrade("m_pressluft"), "noch nicht freigeschaltetes Upgrade nicht kaufbar")
	g.stones = 0.0
	check(not g.buy_upgrade("m_hartmetall"), "ohne Steine kein Upgrade")
	g.erbe["e_feilschen"] = true
	check(g.upgrade_price(SCDefs.UP_BY_KEY["m_hartmetall"]) == ceilf(500.0 * 0.95), "Feilschen: 5 % billiger")
	var h := SCGame.create(1)
	h.hand_total = 1000.0
	h.check_progress()
	check(h.available_upgrades().any(func(u): return u["key"] == "h_holz"), "1.000 handgeklopfte Steine schalten den Holzhammer frei")
	h.era_earned = 500000.0
	h.check_progress()
	check(h.available_upgrades().any(func(u): return u["key"] == "s_sandstein"), "Steinsorte erscheint bei halbem Preis")
	# Sichtbare Gebäude
	var r := SCGame.create(1)
	check(r.revealed == 2, "anfangs zwei Gebäude sichtbar")
	r.era_earned = 1100.0 * 0.25
	r.check_progress()
	check(r.revealed == 3, "Kiesgrube erscheint mit einem Viertel ihres Preises")


# --- Goldsteine ------------------------------------------------------------------------------

func _test_gold() -> void:
	print("Goldsteine")
	var g := SCGame.create(7)
	check(g.gold_wait >= SCDefs.GOLD_MIN_WAIT and g.gold_wait <= SCDefs.GOLD_MAX_WAIT, "erster Goldstein nach 2–5 min")
	var t := 0.0
	while not g.gold_active and t < 400.0:
		g.step(0.5)
		t += 0.5
	check(g.gold_active and g.take_events().any(func(e): return e["t"] == "gold_spawn"), "Goldstein erscheint")
	check(near(g.gold_life, SCDefs.GOLD_LIFE, 0.05), "bleibt 13 s")
	for i in 30:
		g.step(0.5)
	check(not g.gold_active and g.take_events().any(func(e): return e["t"] == "gold_miss"), "verschwindet ungefangen")
	g.owned[1] = 10
	g.recalc()
	g.stones = 1000.0
	g.spawn_gold()
	var res := g.catch_gold("fund")
	check(near(float(res["steine"]), minf(1000.0 * 0.15, 10.0 * 900.0) + 13.0) and g.gold_total == 1, "Glücksfund: 15 % der Steine (höchstens 15 min) + 13")
	g.spawn_gold()
	var c0 := g.cps
	res = g.catch_gold("goldader")
	check(near(g.cps, c0 * 7.0) and near(float(res["dauer"]), 77.0), "Goldader: Steine/s × 7 für 77 s")
	g.spawn_gold()
	var cv := g.click_value()
	g.catch_gold("hammerrausch")
	check(near(g.click_value(), cv * 777.0), "Hammerrausch: Klopfer × 777")
	g.spawn_gold()
	g.catch_gold("goldader")
	check(g.buffs.size() == 2, "gleicher Effekt verlängert statt doppelt")
	for i in 20:
		g.step(1.0)
	check(not g.has_buff("hammerrausch") and g.has_buff("goldader"), "Hammerrausch endet nach 13 s")
	check(g.take_events().any(func(e): return e["t"] == "buff_end"), "Ereignis beim Ende")
	for i in 70:
		g.step(1.0)
	check(not g.has_buff("goldader") and near(g.cps, g.cps_base) and g.cps < c0 * 2.0, "Goldader endet, Produktion wieder normal")
	check(g.catch_gold().is_empty(), "ohne Goldstein nichts zu fangen")
	var p := g.buff_rest("goldader")
	g.spawn_gold()
	var gl := g.gold_life
	g.step(5.0, false)
	check(g.gold_life == gl and p == 0.0, "Pause: Goldstein ruht")
	g.bought["g_glueck"] = true
	var waits := 0.0
	for i in 200:
		waits += g._next_gold_wait()
	check(waits / 200.0 < (SCDefs.GOLD_MIN_WAIT + SCDefs.GOLD_MAX_WAIT) * 0.5 * 0.6, "Glückssteine: doppelt so oft")
	check(near(g.gold_life_time(), 26.0), "Glückssteine: doppelt so lange sichtbar")
	g.bought["g_ader"] = true
	check(near(g.effect_time_mult(), 2.0), "Goldene Ader: Effekte doppelt so lang")


# --- Erfolge ---------------------------------------------------------------------------------

func _test_achievements() -> void:
	print("Erfolge")
	var g := SCGame.create(1)
	g.click()
	g.check_progress()
	check(g.achievements.has("klick_1") and g.achievements.has("aera_0"), "erster Klopfer: zwei Erfolge")
	var ev := g.take_events()
	check(ev.filter(func(e): return e["t"] == "ach").size() == 2, "Ereignisse für Einblendungen")
	var c0 := g.cps_base
	check(g.global_mult > 1.0, "Erfolge erhöhen die Produktion")
	for i in 15:
		g.click()
	check(g.achievements.has("schnell"), "Flinke Finger: 15 in einer Sekunde")
	var s := SCGame.create(1)
	for i in 15:
		s.click()
		s.step(0.2)
	s.check_progress()
	check(not s.achievements.has("schnell"), "15 Klopfer über drei Sekunden zählen nicht")
	var n := SCGame.create(1)
	n.era_earned = 1.0e6
	n.check_progress()
	check(n.achievements.has("ohneklick"), "Hände in den Taschen")
	n.owned.fill(1)
	n.check_progress()
	check(n.achievements.has("alle_1") and n.achievements.has("geb_urknall_1"), "Vielfalt und Urknall-Lehrling")
	check(c0 >= 0.0, "Produktion bleibt gültig")


# --- Urgestein ---------------------------------------------------------------------------------

func _test_prestige() -> void:
	print("Urgestein")
	check(SCDefs.prestige_level(0.0) == 0 and SCDefs.prestige_level(1e12) == 1 and SCDefs.prestige_level(8e12) == 2, "Stufe = Kubikwurzel(Steine / 1 Bio.)")
	check(SCDefs.prestige_level(SCDefs.prestige_needed(7)) == 7 and SCDefs.prestige_level(SCDefs.prestige_needed(7) * 0.999) == 6, "Grenze genau")
	var g := SCGame.create(1)
	g.all_time = 27e12
	g.era_earned = 27e12
	g.stones = 5e12
	g.owned.fill(5)
	g.bought["m_gehaertet"] = true
	g.bought["steinmetz_1"] = true
	g.achievements["klick_1"] = true
	g.clicks_total = 50
	g.gold_total = 3
	check(g.prestige_gain() == 3, "27 Bio. Steine bringen 3 Urgestein")
	var gain := g.start_new_era()
	check(gain == 3 and g.prestige == 3 and g.urgestein == 3 and g.eras == 1, "neues Zeitalter: Stufe 3, 3 Urgestein")
	check(g.stones == 0.0 and g.era_earned == 0.0 and g.owned[0] == 0 and g.bought.is_empty(), "Steine, Gebäude und Upgrades zurückgesetzt")
	check(g.all_time == 27e12 and g.clicks_total == 50 and g.gold_total == 3 and g.achievements.has("klick_1"), "Gesamtwerte und Erfolge bleiben")
	check(g.achievements.has("zeit_1"), "Erfolg „Neues Zeitalter“")
	check(g.prestige_gain() == 0, "gleich danach kein weiteres Urgestein")
	check(not g.buy_erbe("e_muehle"), "Ewige Mühle braucht erst Nachtschicht")
	check(not g.buy_erbe("e_glueck"), "Glücksader (9) zu teuer")
	check(g.buy_erbe("e_nacht") == false and g.urgestein == 3, "Nachtschicht (5) zu teuer")
	g.urgestein = 100
	check(g.buy_erbe("e_nacht") and g.urgestein == 95, "Nachtschicht gekauft")
	check(g.buy_erbe("e_muehle") and near(g.offline_rate(), 0.75), "Ewige Mühle: Offline 75 %")
	check(not g.buy_erbe("e_nacht"), "nicht zweimal")
	check(g.buy_erbe("e_werkzeug"), "Werkzeugkiste gekauft")
	g.start_new_era()
	check(g.bought.has("m_gehaertet") and g.bought.has("m_hartmetall") and g.bought.has("m_pressluft") and g.bought.size() == 3, "Werkzeugkiste: drei Meißel-Upgrades im neuen Zeitalter")
	check(g.prestige == 3 and g.erbe.size() == 3, "Erbe bleibt")


# --- Offline -----------------------------------------------------------------------------------

func _test_offline() -> void:
	print("Offline-Ertrag")
	var g := SCGame.create(1)
	check(g.apply_offline(3600.0) == 0.0, "ohne Produktion kein Ertrag")
	g.owned[1] = 10
	g.recalc()
	var v := g.apply_offline(3600.0)
	check(near(v, 10.0 * 3600.0 * 0.25) and g.achievements.has("offline"), "1 h mit 10/s: 25 % = 9.000 Steine")
	check(g.apply_offline(-500.0) == 0.0, "zurückgestellte Uhr bringt nichts")
	var cap := g.apply_offline(30.0 * 86400.0)
	check(near(cap, g.cps_base * SCDefs.OFFLINE_MAX * 0.25), "höchstens 7 Tage")
	g.spawn_gold()
	g.catch_gold("goldader")
	var base := g.cps_base
	check(near(g.apply_offline(100.0), base * 100.0 * 0.25), "Goldader zählt offline nicht")


# --- Spielstände -------------------------------------------------------------------------------

func _test_save() -> void:
	print("Spielstände")
	_clean_saves()
	var g := SCGame.create(1)
	g.stones = 1.234567e15
	g.era_earned = 2.5e15
	g.all_time = 9.87654321e17
	g.hand_era = 1e5
	g.hand_total = 2e5
	g.clicks_era = 12
	g.clicks_total = 3456
	g.gold_era = 2
	g.gold_total = 9
	g.time_era = 100.5
	g.time_total = 5000.25
	g.offline_total = 77.0
	g.eras = 2
	g.prestige = 4
	g.urgestein = 1
	g.owned[0] = 50
	g.owned[15] = 3
	g.bought["m_gehaertet"] = true
	g.bought["urknall_2"] = true
	g.erbe["e_nacht"] = true
	g.achievements["klick_1"] = true
	g.buffs.append({"typ": "goldader", "rest": 30.0, "dauer": 77.0})
	g.buy_amount = 100
	g.revealed = 16
	g.recalc()
	g.check_progress()
	check(SCSave.save_game(2, g, {}, 1700000000), "gespeichert")
	var r := SCSave.load_game(2)
	check(r["ok"] and r["unix"] == 1700000000, "geladen, Zeitpunkt für Offline-Ertrag")
	var h: SCGame = r["game"]
	check(near(h.stones, g.stones) and near(h.era_earned, g.era_earned) and near(h.all_time, g.all_time), "große Zahlen genau")
	check(h.clicks_total == 3456 and h.gold_total == 9 and h.eras == 2 and h.prestige == 4 and h.urgestein == 1, "Zähler")
	check(h.owned[0] == 50 and h.owned[15] == 3 and h.bought.has("urknall_2") and h.erbe.has("e_nacht") and h.achievements.has("klick_1"), "Gebäude, Upgrades, Erbe, Erfolge")
	check(h.has_buff("goldader") and near(h.buff_rest("goldader"), 30.0) and h.buy_amount == 100 and h.revealed == 16, "Effekte, Kaufmenge, Sichtbares")
	check(near(h.cps, g.cps), "gleiche Produktion")
	var list := SCSave.list_slots()
	check(list[1]["ok"] and not list[0]["exists"] and near(float(list[1]["steine"]), g.stones) and int(list[1]["prestige"]) == 4, "Übersicht der Plätze")
	check(SCSave.newest_slot() == 2, "neuester Platz")
	# Unbekanntes aus neueren Versionen bleibt erhalten
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCSave.slot_path(2)))
	raw["version"] = 9
	raw["zukunft"] = {"a": 1}
	raw["spiel"]["neues_feld"] = 42
	raw["spiel"]["gebaeude"]["dysonsphaere"] = 7
	raw["spiel"]["upgrades"].append("z_zukunft")
	raw["spiel"]["erbe"].append("e_zukunft")
	raw["spiel"]["erfolge"].append("x_zukunft")
	var f := FileAccess.open(SCSave.slot_path(2), FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	r = SCSave.load_game(2)
	check(r["ok"], "Stand aus neuerer Version lesbar")
	SCSave.save_game(2, r["game"], r["meta"])
	var back = JSON.parse_string(FileAccess.get_file_as_string(SCSave.slot_path(2)))
	check(int(back["version"]) == 9 and back.has("zukunft") and int(back["spiel"]["neues_feld"]) == 42, "neuere Version und unbekannte Felder bleiben")
	check(int(back["spiel"]["gebaeude"]["dysonsphaere"]) == 7 and back["spiel"]["upgrades"].has("z_zukunft") and back["spiel"]["erbe"].has("e_zukunft")
		and back["spiel"]["erfolge"].has("x_zukunft"), "unbekannte Gebäude, Upgrades, Erbe, Erfolge bleiben")
	# Kaputte Werte und Dateien
	f = FileAccess.open(SCSave.slot_path(3), FileAccess.WRITE)
	f.store_string('{"version": 1, "spiel": {"steine": "viel", "gebaeude": {"meissel": -5, "steinmetz": 3.7}, "kaufmenge": 7, "effekte": [{"typ": "boom", "rest": 5}], "sichtbar": 99}}')
	f.close()
	r = SCSave.load_game(3)
	var k: SCGame = r["game"]
	check(r["ok"] and k.stones == 0.0 and k.owned[0] == 0 and k.owned[1] == 3 and k.buy_amount == 1 and k.buffs.is_empty() and k.revealed == 16, "falsche Werte werden abgefangen")
	f = FileAccess.open(SCSave.slot_path(1), FileAccess.WRITE)
	f.store_string("{kaputt")
	f.close()
	r = SCSave.load_game(1)
	check(not r["ok"] and r["kaputt"] and FileAccess.file_exists(SCSave.slot_path(1) + ".kaputt"), "unlesbare Datei: .kaputt-Kopie")
	check(SCSave.list_slots()[0]["name"] == "Unlesbar", "unlesbarer Platz in der Liste")
	SCSave.delete_slot(3)
	check(not SCSave.exists(3), "Platz gelöscht")
	_clean_saves()


# --- Echte Spielszene ----------------------------------------------------------------------------

func _test_scene() -> void:
	print("Spielszene")
	_clean_saves()
	change_scene_to_file("res://games/steinclicker/steinclicker.tscn")
	for i in 5:
		await process_frame
	var sc = current_scene
	check(sc != null and sc.state == sc.State.TITLE, "Titelbild")
	check(sc.title_menu.items == ["Neues Spiel", "Steuerung", "Zurück zum Hauptmenü"], "ohne Spielstand: Neues Spiel, Steuerung, Hauptmenü")
	sc._open_slots("neu")
	check(sc.state == sc.State.SLOTS and sc.slots_menu.index == 0, "Platzwahl")
	sc._on_slot_chosen(0)
	await process_frame
	check(sc.state == sc.State.PLAY and sc.game != null and SCSave.exists(1), "neues Spiel in Slot 1 (gleich gespeichert)")
	check(sc.zone == sc.ZONE_STONE and sc.stone.focused, "Auswahl auf dem Stein")
	# genau ein Takt je Physiktakt
	await physics_frame
	var c0: float = sc.game.clock
	for i in 45:
		await physics_frame
	var ticks: float = (sc.game.clock - c0) * 90.0
	check(absf(ticks - 45.0) <= 1.01, "genau ein Takt je Physiktakt (%.1f bei 45)" % ticks)
	sc.auto_step = false
	# A klopft (jeder Druck zählt)
	for i in 3:
		await process_frame
	sc.input_block = 0.0
	var k0: int = sc.game.clicks_era
	for i in 5:
		_press_joy(JOY_BUTTON_A, true)
		await process_frame
		_press_joy(JOY_BUTTON_A, false)
		await process_frame
	check(sc.game.clicks_era - k0 == 5, "5 A-Drücke = 5 Klopfer")
	# Touchscreen: Stein, mehrere Finger, emulierte Maus zählt nicht doppelt
	k0 = sc.game.clicks_era
	sc._input(_touch(SCStone.CENTER, true, 0))
	sc._input(_touch(SCStone.CENTER + Vector2(30, 10), true, 1))
	var emu := InputEventMouseButton.new()
	emu.device = InputEvent.DEVICE_ID_EMULATION
	emu.button_index = MOUSE_BUTTON_LEFT
	emu.pressed = true
	emu.position = SCStone.CENTER
	sc._input(emu)
	sc._input(_touch(SCStone.CENTER, false, 0))
	sc._input(_touch(SCStone.CENTER, false, 1))
	check(sc.game.clicks_era - k0 == 2, "zwei Finger = zwei Klopfer, emulierte Maus nicht")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = SCStone.CENTER
	sc._last_touch_ms = -10000
	k0 = sc.game.clicks_era
	sc._input(mouse)
	check(sc.game.clicks_era - k0 == 1, "Mausklick auf den Stein")
	check(sc.game.clicks_era > 0 and sc.stone._floats.size() > 0, "aufsteigende Zahlen")
	# Gebäude per Antippen kaufen
	sc.game.stones = 1000.0
	var row_p: Vector2 = SCShop.LIST.position + Vector2(100, SCShop.ROW_H * 0.5)
	sc._input(_touch(row_p, true, 0))
	sc._input(_touch(row_p, false, 0))
	check(sc.game.owned[0] == 1 and sc.zone == sc.ZONE_SHOP, "Meißel durch Antippen gekauft")
	# Ziehen ist kein Kauf
	sc._input(_touch(row_p, true, 0))
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = row_p + Vector2(0, 40)
	drag.relative = Vector2(0, 40)
	sc._input(drag)
	sc._input(_touch(row_p + Vector2(0, 40), false, 0))
	check(sc.game.owned[0] == 1, "Ziehen über die Liste kauft nichts")
	# Menge mit X, Kaufen mit A in der Gebäudeliste
	sc.input_block = 0.0
	Input.action_press("sc_x")
	await process_frame
	Input.action_release("sc_x")
	await process_frame
	check(sc.game.buy_amount == 10, "X: Kaufmenge 10")
	sc.game.buy_amount = 1
	sc.game.stones = 1000.0
	_press_joy(JOY_BUTTON_A, true)
	await process_frame
	_press_joy(JOY_BUTTON_A, false)
	await process_frame
	check(sc.game.owned[0] == 2, "A kauft in der Gebäudeliste")
	# Bereiche mit LB/RB und B
	Input.action_press("sc_rb")
	await process_frame
	Input.action_release("sc_rb")
	await process_frame
	check(sc.zone == sc.ZONE_STONE, "RB von den Gebäuden zum Stein (ohne Upgrades)")
	sc.game.stones = 10000.0
	sc.game.check_progress()
	sc._handle_events()
	check(sc.upgrades.count() > 0, "Upgrades erscheinen")
	sc._cycle_zone(1)
	check(sc.zone == sc.ZONE_UPGRADES and sc.info.mode == "upgrade", "RB: Upgrades mit Infotafel")
	var key: String = sc.upgrades.current()["key"]
	_press_joy(JOY_BUTTON_A, true)
	await process_frame
	_press_joy(JOY_BUTTON_A, false)
	await process_frame
	check(sc.game.bought.has(key), "A kauft das gewählte Upgrade")
	Input.action_press("sc_b")
	await process_frame
	Input.action_release("sc_b")
	await process_frame
	check(sc.zone == sc.ZONE_STONE, "B: zurück zum Stein")
	# Goldstein mit Y
	sc.game.spawn_gold()
	sc._handle_events()
	check(sc._footer_key.contains("Goldstein"), "Tastenzeile zeigt Y für den Goldstein")
	Input.action_press("sc_y")
	await process_frame
	Input.action_release("sc_y")
	await process_frame
	check(not sc.game.gold_active and sc.game.gold_total == 1, "Y fängt den Goldstein")
	sc.game.spawn_gold()
	sc._input(_touch(sc.gold.center(), true, 0))
	check(sc.game.gold_total == 2, "Goldstein antippen")
	# Pause: Gebäude arbeiten weiter, Goldstein ruht
	sc.game.owned[1] = 10
	sc.game.recalc()
	sc._pause()
	check(sc.state == sc.State.PAUSE and sc.pause_menu.active, "Pause")
	sc.game.spawn_gold()
	var gl: float = sc.game.gold_life
	var st: float = sc.game.stones
	for i in 90:
		sc.tick(1.0 / 90.0)
	check(sc.game.stones > st and sc.game.gold_life == gl, "in der Pause: Produktion ja, Goldstein ruht")
	sc._on_pause_chosen(1)
	check(sc.state == sc.State.OVERVIEW and sc.overview.visible, "Übersicht aus der Pause")
	sc.overview.set_tab(2)
	sc.game.all_time = 8e12
	sc.overview.era_index = 0
	sc.overview._accept()
	check(sc.state == sc.State.CONFIRM and sc.confirm_menu.active, "Rückfrage vor dem neuen Zeitalter")
	sc._on_confirm(0)
	check(sc.state == sc.State.OVERVIEW and sc.game.eras == 0, "„Nein“: nichts passiert")
	sc.overview._accept()
	sc._on_confirm(1)
	check(sc.state == sc.State.PLAY and sc.game.eras == 1 and sc.game.prestige == 2 and sc.game.owned[1] == 0, "neues Zeitalter: Stufe 2, Gebäude weg")
	# Ruhezustand: Lücke der Uhr bringt Offline-Ertrag
	sc.game.owned[1] = 10
	sc.game.recalc()
	sc.auto_step = true
	sc._last_unix = Time.get_unix_time_from_system() - 600.0
	st = sc.game.stones
	sc.tick(1.0 / 90.0)
	sc.auto_step = false
	check(sc.game.stones - st > 10.0 * 0.25 * 590.0, "nach dem Ruhezustand: Offline-Ertrag für 10 min")
	# Darstellung
	var interp_ok := true
	for n in [sc.stone, sc.hud, sc.shop, sc.upgrades, sc.info, sc.gold, sc.hud.ticker_label]:
		if n.is_physics_interpolated():
			interp_ok = false
	check(interp_ok, "pro Bild bewegte Knoten ohne Physik-Interpolation")
	check(_find_multimesh(sc) == 0, "kein MultiMesh (auf dem Deck unsichtbar)")
	# Speichern, Titelbild, Weiterspielen mit Offline-Ertrag
	check(sc._save(), "speichern")
	sc._on_pause_chosen(3)
	check(sc.state == sc.State.TITLE and sc.title_menu.items[0] == "Weiterspielen", "Titelbild mit „Weiterspielen“")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCSave.slot_path(1)))
	raw["gespeichert_unix"] = int(Time.get_unix_time_from_system()) - 3600
	var f := FileAccess.open(SCSave.slot_path(1), FileAccess.WRITE)
	f.store_string(JSON.stringify(raw, "", true, true))
	f.close()
	sc._on_title_chosen(0)
	check(sc.state == sc.State.PLAY and sc.game.offline_total > 10.0 * 0.25 * 3500.0, "Weiterspielen: 1 h Offline-Ertrag")
	check(sc.hud._toasts.any(func(t): return str(t["title"]).begins_with("Willkommen")), "Willkommen-zurück-Einblendung")
	# Slot löschen mit Rückfrage
	sc._show_title()
	sc._open_slots("laden")
	sc._confirm("loeschen", 1, "x", "y")
	check(not sc.slots_menu.active, "Liste ruht während der Rückfrage")
	sc._on_confirm(1)
	check(not SCSave.exists(1) and sc.slots_menu.active, "Slot gelöscht, Liste wieder aktiv")
	sc._to_main_menu()
	for i in 5:
		await process_frame
	check(current_scene != null and current_scene.scene_file_path == "res://main.tscn", "zurück ins Hauptmenü")
	_clean_saves()


func _press_joy(button: JoyButton, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = pressed
	e.device = 0
	Input.parse_input_event(e)


func _touch(p: Vector2, pressed: bool, idx: int) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = pressed
	e.index = idx
	return e


func _find_multimesh(n: Node) -> int:
	var c := 1 if n is MultiMeshInstance2D else 0
	for k in n.get_children():
		c += _find_multimesh(k)
	return c


# --- Bot ---------------------------------------------------------------------------------------

## Spielt zwei Stunden (5 Klopfer/s, fängt jeden Goldstein, kauft das, was sich am schnellsten lohnt).
func _test_bot() -> void:
	print("Bot (2 Stunden)")
	var g := SCGame.create(3)
	var t := 0.0
	var dt := 1.0
	var marks := {1e6: -1.0, 1e9: -1.0, 1e10: -1.0}
	while t < 7200.0:
		for k in 5:
			g.click()
		g.step(dt)
		t += dt
		if g.gold_active:
			g.catch_gold()
		_bot_buy(g)
		for m in marks:
			if marks[m] < 0.0 and g.era_earned >= m:
				marks[m] = t
	print("    1 Mio. nach %s, 1 Mrd. nach %s, 10 Mrd. nach %s, Ende %s Steine, %d Upgrades, %d Erfolge" % [
		SCDefs.fmt_duration(marks[1e6]), SCDefs.fmt_duration(marks[1e9]), SCDefs.fmt_duration(marks[1e10]),
		SCDefs.fmt(g.era_earned), g.bought.size(), g.achievements.size()])
	check(marks[1e6] > 180.0 and marks[1e6] < 1500.0, "1 Mio. Steine nach 3–25 min")
	check(marks[1e9] > 1200.0 and marks[1e9] < 5400.0, "1 Mrd. Steine nach 20–90 min")
	check(g.owned[7] > 0 and g.bought.size() > 20, "nach 2 h: Vulkane und über 20 Upgrades")
	# Rechenzeit eines Takts mit großem Stand
	var us := PackedInt64Array()
	for i in 900:
		var t0 := Time.get_ticks_usec()
		g.step(1.0 / 90.0)
		us.append(Time.get_ticks_usec() - t0)
	us.sort()
	var avg := 0.0
	for v in us:
		avg += v
	avg /= us.size()
	print("    Takt: Ø %.1f µs, 99. Perzentil %d µs, höchstens %d µs" % [avg, us[int(us.size() * 0.99)], us[us.size() - 1]])
	check(avg < 200.0, "Takt im Mittel unter 0,2 ms")
	var t1 := Time.get_ticks_usec()
	for i in 100:
		g.click()
	check((Time.get_ticks_usec() - t1) / 100.0 < 200.0, "ein Klopfer unter 0,2 ms")


func _bot_gain(g: SCGame, b: int, key: String) -> float:
	var before := g.cps_base + 5.0 * g.click_value()
	if b >= 0:
		g.owned[b] += 1
	else:
		g.bought[key] = true
	g.recalc()
	var d := g.cps_base + 5.0 * g.click_value() - before
	if b >= 0:
		g.owned[b] -= 1
	else:
		g.bought.erase(key)
	g.recalc()
	return d


func _bot_buy(g: SCGame) -> void:
	var rate := g.cps_base + 5.0 * g.click_value()
	var best_score := INF
	var best_b := -2
	var best_key := ""
	var best_price := 0.0
	for b in g.revealed:
		var price := g.building_price(b, 1)
		var gn := _bot_gain(g, b, "")
		if gn > 0.0:
			var score := price / gn + maxf(0.0, price - g.stones) / maxf(rate, 0.1)
			if score < best_score:
				best_score = score
				best_b = b
				best_price = price
	for u in g.available_upgrades():
		var price := g.upgrade_price(u)
		var gn := _bot_gain(g, -1, str(u["key"]))
		if gn <= 0.0:
			if price < rate * 120.0 and g.stones >= price:
				g.buy_upgrade(str(u["key"]))
			continue
		var score := price / gn + maxf(0.0, price - g.stones) / maxf(rate, 0.1)
		if score < best_score:
			best_score = score
			best_b = -1
			best_key = str(u["key"])
			best_price = price
	if best_b == -2 or g.stones < best_price:
		return
	if best_b >= 0:
		g.buy_building(best_b, 1)
	else:
		g.buy_upgrade(best_key)


# --- Klänge ------------------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var src := ""
	for f in DirAccess.get_files_at("res://games/steinclicker"):
		if f.ends_with(".gd"):
			src += FileAccess.get_file_as_string("res://games/steinclicker/" + f)
	var rx := RegEx.new()
	rx.compile("\"(sc_[a-z_]+|music_steinclicker)\"")
	var names := {}
	for m in rx.search_all(src):
		names[m.get_string(1)] = true
	var missing := []
	for n in names:
		if InputMap.has_action(n):
			continue
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(names.size() >= 15 and missing.is_empty(), "alle Klänge vorhanden (%d, fehlen: %s)" % [names.size(), str(missing)])
