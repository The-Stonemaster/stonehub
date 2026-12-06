extends SceneTree
## Tests für Athena (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_athena.gd
## Räume (Größe, Zeichen, Übergänge auf beiden Seiten gleich, Türen, Treppen, Ausgänge, Truhen),
## Einzelmechaniken (Schwert, Bogen, Zauber, Rätsel, Schlüssel, Gefahren, Gegner, Fallen und Weiter, Laden),
## Spielstand (Hin und zurück, unbekannte Felder, kaputte Dateien), ein Bot, der die ganze Geschichte mit
## echten Eingaben durchspielt (vom Aufwachen bis zum Abspann), Rechenzeit und die echte Spielszene mit
## Tastendrücken.

const DT := 1.0 / 90.0

var failures := 0
var checks := 0
var g: ATGame
var _frame := 0
var _bot_log: Array[String] = []


func _initialize() -> void:
	await process_frame
	ATSave.dir = "user://athena_test"
	ATArt.ensure()
	_clean_saves()
	_test_rooms()
	_test_story_data()
	_test_mechanics()
	_test_hazards()
	_test_enemies()
	_test_death_and_shop()
	_test_save()
	_test_playthrough()
	_test_performance()
	await _test_scene()
	_test_code()
	_test_sounds()
	_clean_saves()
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


func _clean_saves() -> void:
	for i in range(1, 4):
		for ext in ["", ".tmp", ".kaputt"]:
			var p := ProjectSettings.globalize_path(ATSave.slot_path(i) + ext)
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)


func _fresh() -> ATGame:
	var x := ATGame.new()
	x.flags = {"steingeschoss": true, "steinblock": true}
	return x


# =================================================================== Räume ====================

func _test_rooms() -> void:
	print("Räume")
	var bad_size := []
	var bad_char := []
	for id: String in ATWorld.ROOMS:
		var m: Array = ATWorld.ROOMS[id]["map"]
		if m.size() != ATDefs.ROWS:
			bad_size.append(id)
		for row: String in m:
			if row.length() != ATDefs.COLS:
				bad_size.append(id)
			for ch in row:
				if not ATDefs.KNOWN.contains(ch) and ch != "f":
					bad_char.append("%s:%s" % [id, ch])
	check(bad_size.is_empty(), "alle %d Räume 20 × 11 Kacheln %s" % [ATWorld.ROOMS.size(), str(bad_size)])
	check(bad_char.is_empty(), "nur bekannte Kachelzeichen %s" % str(bad_char))
	# Übergänge: Öffnungen auf beiden Seiten gleich, keine Öffnung ins Leere
	var mismatch := []
	for id: String in ATWorld.ROOMS:
		for d: String in ["N", "S", "W", "E"]:
			var a := _openings(id, d)
			var n := ATWorld.neighbor(id, d)
			if n.is_empty():
				if not a.is_empty():
					mismatch.append("%s %s ins Leere" % [id, d])
				continue
			if n.get("fade", false):
				if a.is_empty():
					mismatch.append("%s %s Ausgang ohne Öffnung" % [id, d])
				continue
			var b := _openings(String(n["to"]), ATWorld.OPPOSITE[d])
			if a != b:
				mismatch.append("%s %s %s ≠ %s %s" % [id, d, str(a), String(n["to"]), str(b)])
	check(mismatch.is_empty(), "Ränder passen auf beiden Seiten zusammen %s" % str(mismatch))
	# Ankunft nach dem Raumwechsel liegt auf freiem Boden (nicht in Tor, Tür oder Wand)
	var bad_arrival := []
	for id: String in ATWorld.ROOMS:
		for d: String in ["N", "S", "W", "E"]:
			var n2 := ATWorld.neighbor(id, d)
			if n2.is_empty() or n2.get("fade", false):
				continue
			for o in _openings(id, d):
				var p := Vector2(o * 16 + 8, 88) if d in ["W", "E"] else Vector2(o * 16 + 8, 88)
				if d in ["W", "E"]:
					p = Vector2(8 if d == "W" else 312, o * 16 + 8)
				else:
					p = Vector2(o * 16 + 8, 8 if d == "N" else 168)
				var at := ATGame.scroll_arrival(String(n2["to"]), d, p)
				var c := ATDefs.tile_at(ATWorld.ROOMS[String(n2["to"])]["map"], floori(at.x / 16), floori(at.y / 16))
				if not (c in ".,;_:=MPf"):
					bad_arrival.append("%s %s → %s '%s'" % [id, d, String(n2["to"]), c])
	check(bad_arrival.is_empty(), "Ankunft nach jedem Raumwechsel auf freiem Boden %s" % str(bad_arrival))
	# Türen, Treppen, Ausgänge zeigen auf begehbare Kacheln
	var bad_target := []
	for id: String in ATWorld.ROOMS:
		var r: Dictionary = ATWorld.ROOMS[id]
		var targets := []
		for k: String in r.get("doors", {}):
			targets.append(r["doors"][k])
			var p := k.split(",")
			if not (ATDefs.tile_at(r["map"], p[0].to_int(), p[1].to_int()) in "DZ"):
				bad_target.append("%s Tür %s ist keine Tür" % [id, k])
		for k: String in r.get("stairs", {}):
			targets.append(r["stairs"][k])
			var p2 := k.split(",")
			if not (ATDefs.tile_at(r["map"], p2[0].to_int(), p2[1].to_int()) in "^v"):
				bad_target.append("%s Treppe %s" % [id, k])
		for d: String in r.get("exits", {}):
			targets.append(r["exits"][d])
		for t: Dictionary in targets:
			var to: String = t["to"]
			if not ATWorld.has_room(to):
				bad_target.append("%s → %s fehlt" % [id, to])
				continue
			var at: Array = t["at"]
			var c := ATDefs.tile_at(ATWorld.ROOMS[to]["map"], int(at[0]), int(at[1]))
			if not (c in ".,;_:=M^vP"):
				bad_target.append("%s → %s (%d,%d) = '%s'" % [id, to, int(at[0]), int(at[1]), c])
	check(bad_target.is_empty(), "Türen, Treppen und Ausgänge führen auf freie Kacheln %s" % str(bad_target))
	# Treppen kommen in Paaren
	var unpaired := []
	for id: String in ATWorld.ROOMS:
		for k: String in ATWorld.ROOMS[id].get("stairs", {}):
			var s: Dictionary = ATWorld.ROOMS[id]["stairs"][k]
			var back: Dictionary = ATWorld.ROOMS[String(s["to"])].get("stairs", {})
			var ok := false
			for k2: String in back:
				if String(back[k2]["to"]) == id:
					ok = true
			if not ok:
				unpaired.append(id)
	check(unpaired.is_empty(), "Treppen führen hin und zurück %s" % str(unpaired))
	# Truhen, NPCs, Gegner stehen auf passenden Kacheln
	var bad_obj := []
	var chest_ids := {}
	for id: String in ATWorld.ROOMS:
		var r2: Dictionary = ATWorld.ROOMS[id]
		for k: String in r2.get("chests", {}):
			var p3 := k.split(",")
			if ATDefs.tile_at(r2["map"], p3[0].to_int(), p3[1].to_int()) != "C":
				bad_obj.append("%s Truhe %s" % [id, k])
			var cid: String = r2["chests"][k]["id"]
			if chest_ids.has(cid):
				bad_obj.append("Truhe doppelt " + cid)
			chest_ids[cid] = true
			if not ATDefs.ITEM_NAMES.has(String(r2["chests"][k]["item"])):
				bad_obj.append("unbekannter Gegenstand " + cid)
		for n: Dictionary in r2.get("npcs", []):
			if not (ATDefs.tile_at(r2["map"], int(n["x"]), int(n["y"])) in ".,;_:M"):
				bad_obj.append("%s NPC %s" % [id, n["id"]])
		for e: Array in r2.get("enemies", []):
			var c2 := ATDefs.tile_at(r2["map"], int(e[1]), int(e[2]))
			if not (c2 in ".,;_:MX") or not ATDefs.ENEMY.has(String(e[0])):
				bad_obj.append("%s Gegner %s (%d,%d)" % [id, e[0], e[1], e[2]])
		for k: String in r2.get("talk", {}):
			var p4 := k.split(",")
			if not (ATDefs.tile_at(r2["map"], p4[0].to_int(), p4[1].to_int()) in "SANQ"):
				bad_obj.append("%s Text %s" % [id, k])
		for k: String in r2.get("lasers", {}):
			var p5 := k.split(",")
			if ATDefs.tile_at(r2["map"], p5[0].to_int(), p5[1].to_int()) != "L":
				bad_obj.append("%s Laser %s" % [id, k])
	check(bad_obj.is_empty(), "Truhen, Figuren, Gegner, Schilder und Laser stehen richtig %s" % str(bad_obj))
	# Rätsel-Merker: jede Kachel, die einen Merker braucht, hat einen
	var bad_flag := []
	for id: String in ATWorld.ROOMS:
		var r3: Dictionary = ATWorld.ROOMS[id]
		var all := "".join(PackedStringArray(r3["map"]))
		if all.contains("G") and String(r3.get("gate", "")) == "":
			bad_flag.append(id + " Tor ohne Merker")
		if all.contains("b") and String(r3.get("bridge", "")) == "":
			bad_flag.append(id + " Brücke ohne Merker")
		if all.contains("E") and String(r3.get("eye", "")) == "":
			bad_flag.append(id + " Auge ohne Merker")
		if all.contains("P") and String(r3.get("plate", "")) == "":
			bad_flag.append(id + " Platte ohne Merker")
		if all.contains("*") and String(r3.get("crystals", "")) == "":
			bad_flag.append(id + " Kristalle ohne Merker")
		if all.contains("L") and r3.get("lasers", {}).is_empty():
			bad_flag.append(id + " Laser ohne Richtung")
	check(bad_flag.is_empty(), "Tore, Brücken, Augen, Platten, Kristalle und Laser haben Merker %s" % str(bad_flag))
	check(ATWorld.neighbor("ow_2_2", "N")["to"] == "ow_2_1" and ATWorld.neighbor("t_1_3", "S")["to"] == "ow_1_0",
		"Nachbarn und Dungeon-Ausgänge")
	check(ATWorld.door_id("t_1_3", "t_1_2") == ATWorld.door_id("t_1_2", "t_1_3"), "Tür-Kennung von beiden Seiten gleich")
	var names: Array = []
	for id: String in ATWorld.ROOMS:
		names.append(String(ATWorld.ROOMS[id]["name"]))
	check(names.size() == 37, "37 Räume (14 Oberwelt, 4 Häuser, 9 Tempel, 10 Turm): %d" % names.size())


func _openings(id: String, d: String) -> Array:
	var m: Array = ATWorld.ROOMS[id]["map"]
	var out := []
	var wall := "#TrY~"
	match d:
		"N":
			for x in ATDefs.COLS:
				if not wall.contains(ATDefs.tile_at(m, x, 0)):
					out.append(x)
		"S":
			for x in ATDefs.COLS:
				if not wall.contains(ATDefs.tile_at(m, x, ATDefs.ROWS - 1)):
					out.append(x)
		"W":
			for y in ATDefs.ROWS:
				if not wall.contains(ATDefs.tile_at(m, 0, y)):
					out.append(y)
		"E":
			for y in ATDefs.ROWS:
				if not wall.contains(ATDefs.tile_at(m, ATDefs.COLS - 1, y)):
					out.append(y)
	return out


func _test_story_data() -> void:
	print("Geschichte")
	var x := _fresh()
	var intro := ATStory.intro()
	check(intro.size() >= 10 and String(intro[-1][1]) == "intro", "Einleitung endet mit dem Merker „intro“")
	var objectives := {}
	var order := ["mira", "schwert", "waldtor", "kern", "flussbruecke", "steinhaut", "turm_offen", "ares_besiegt", "durchgespielt"]
	objectives[x.objective()] = true
	for f: String in order:
		x.flags[f] = true
		objectives[x.objective()] = true
	check(objectives.size() == order.size() + 1, "zu jedem Abschnitt ein eigenes Ziel (%d)" % objectives.size())
	var long_lines := []
	for id in ["pip", "mira", "gerold", "tilda", "hedda", "bruno", "ole"]:
		for c: Array in ATStory.npc(id, x):
			if c[0] == "say" and String(c[2]).length() > 180:
				long_lines.append(id)
	for s in ["intro_dorf", "tempel_eingang", "koloss_start", "koloss_sieg", "turmtor", "turm_eingang", "kernkammer",
			"ares_start", "ares_sieg", "athena_befreit", "steinkreis"]:
		var y := _fresh()
		y.flags["kern"] = true
		for c: Array in ATStory.script(s, y) + ATStory.thing(s, y):
			if c[0] == "say" and String(c[2]).length() > 180:
				long_lines.append(s)
	check(long_lines.is_empty(), "alle Texte passen ins Textfenster (≤ 180 Zeichen) %s" % str(long_lines))
	for id: String in ATDefs.ITEM_NAMES:
		if id in ["steingeschoss", "steinblock"]:
			continue
		check(ATStory.item_text(id) != "Du hast etwas erhalten!" and ATArt.has("item/" + id) or id.begins_with("kiesel"),
			"Gegenstand %s: Text und Bild" % id)


# =================================================================== Mechaniken ===============

func _step(x: ATGame, n: int = 1) -> void:
	for i in n:
		x.step()


func _press(x: ATGame, what: String) -> void:
	x.set("in_" + what, true)
	x.step()
	x.set("in_" + what, false)


func _walk(x: ATGame, d: Vector2, sec: float) -> void:
	x.in_move = d
	_step(x, int(sec * 90.0))
	x.in_move = Vector2.ZERO


func _test_mechanics() -> void:
	print("Mechaniken")
	ATArt.ensure()
	check(ATArt.tex != null and ATArt.has("spr/p_down_0") and ATArt.has("spr/koloss_auge") and ATArt.has("spr/ares"),
		"Pixelgrafik erzeugt (Atlas mit Spieler, Bossen)")
	var x := _fresh()
	x.flags["schwert"] = true
	x.warp("ow_2_1", 9, 9)
	check(x.tile(9, 8) == "\"", "Gebüsch vor dem Waldtor")
	x.dir = 1
	_press(x, "a")
	_step(x, 30)
	check(x.tile(9, 8) == "." or x.tile(10, 8) == ".", "Schwert schneidet Gebüsch")
	# Steinblock auf die Platte → Waldtor offen
	x.warp("ow_2_1", 14, 6)
	x.dir = 1
	x.spell = ATDefs.Spell.BLOCK
	var m0 := x.mana
	check(not x.gate_open(), "Waldtor zu")
	_press(x, "y")
	_step(x, 5)
	check(not x.block.is_empty() and x.flags.has("waldtor") and x.gate_open(), "Steinblock auf der Platte öffnet das Waldtor")
	check(x.mana == m0 - 4, "Steinblock kostet 4 Magie")
	# Steinblock lässt sich schieben
	x.warp("t_1_3", 9, 6)
	x.dir = 1
	_press(x, "y")
	var b0: Vector2i = x.block["tile"]
	_walk(x, Vector2(0, -1), 1.0)
	check((x.block["tile"] as Vector2i) == b0 + Vector2i(0, -1), "Steinblock wird geschoben")
	# Grube füllen
	x.warp("t_2_2", 9, 8)
	x.dir = 1
	x.mana = 16
	_press(x, "y")
	check(x.tile(9, 7) == "f", "Steinblock füllt eine Grube")
	_walk(x, Vector2(0, -1), 0.6)
	check(x.tile_of(x.pos).y <= 6 and x.p_state != "fall", "über die gefüllte Grube auf die Insel")
	# Grube: Sturz kostet ein halbes Herz, zurück zum Eingang
	x.warp("t_2_2", 4, 3)
	x.hp = 12
	_walk(x, Vector2(1, 0), 0.5)
	_step(x, 60)
	check(x.hp == 10 and x.pos == x.entry_pos, "Sturz in die Grube: halbes Herz, zurück zum Eingang")
	# Steinauge nur mit Pfeil
	x.warp("ow_3_2", 10, 2)
	x.flags["bogen"] = true
	x.arrows = 5
	x.dir = 3
	x.spell = ATDefs.Spell.STONE
	_press(x, "y")
	_step(x, 60)
	check(not x.flags.has("flussbruecke"), "Steingeschoss weckt das Steinauge nicht")
	x.mana = 16
	_press(x, "x")
	_step(x, 60)
	check(x.flags.has("flussbruecke") and x.arrows == 4, "Pfeil weckt das Steinauge → Brücke")
	check(not x.is_solid(12, 5, "player"), "Brücke begehbar")
	# Truhe und Schlüssel, verschlossene Tür
	x.warp("t_0_1", 4, 5)
	x.flags["t_auge2"] = true
	x.dir = 2
	_press(x, "a")
	check(x.mode == "script" and x.big_keys["t"], "Truhe: großer Schlüssel")
	_advance(x)
	x.warp("t_1_3", 9, 1)
	x.keys["t"] = 1
	x.dir = 1
	_walk(x, Vector2(0, -1), 0.1)
	check(x.keys["t"] == 0 and x.opened.has(ATWorld.door_id("t_1_3", "t_1_2")), "kleiner Schlüssel öffnet die Tür")
	_walk(x, Vector2(0, -1), 0.3)
	check(x.room_id == "t_1_2" and x.mode == "scroll", "durch die geöffnete Tür in den nächsten Raum")
	_step(x, 70)
	check(x.mode == "play" and not x.is_solid(9, 10, "player"), "Tür ist auch von der anderen Seite offen")
	# Beben bricht rissige Wand
	x.warp("a1_1_0", 2, 5)
	x.flags["beben"] = true
	x.spell = ATDefs.Spell.QUAKE
	x.mana = 16
	_press(x, "y")
	check(x.opened.has(ATWorld.door_id("a1_1_0", "a1_0_0")) and x.mana == 8, "Beben bricht die rissige Wand (8 Magie)")
	# Zauber wechseln nur über bekannte
	var y := _fresh()
	y.spell = 0
	_press(y, "next")
	check(y.spell == ATDefs.Spell.BLOCK, "LB/RB wechselt zwischen bekannten Zaubern")
	_press(y, "next")
	check(y.spell == ATDefs.Spell.STONE, "unbekannte Zauber werden übersprungen")
	# Zu wenig Magie
	y.warp("ow_2_2", 9, 6)
	y.mana = 2
	y.spell = ATDefs.Spell.BLOCK
	_press(y, "y")
	check(y.block.is_empty() and y.mana == 2 and y.toast != "", "zu wenig Magie: nichts passiert, Hinweis")
	# Kristallschalter: alle vier gleichzeitig
	var z := _fresh()
	z.warp("a2_1_0", 3, 3)
	z.enemies.clear()
	z.dir = 1
	z.flags["schwert"] = true
	_press(z, "a")
	_step(z, 30)
	check(z.crystal_lit(3, 2) and not z.flags.has("a_kristalle"), "ein Kristall leuchtet")
	z._hit_crystal(16, 2)
	z._hit_crystal(3, 8)
	check(not z.gate_open(), "drei Kristalle: Sperre bleibt")
	z._hit_crystal(16, 8)
	check(z.flags.has("a_kristalle") and z.gate_open(), "alle vier Kristalle: Sperre offen")
	var w := _fresh()
	w.warp("a2_1_0", 3, 3)
	w._hit_crystal(3, 2)
	_step(w, 920)
	check(not w.crystal_lit(3, 2), "Kristalle erlöschen nach 10 s wieder")


func _advance(x: ATGame, max_ticks: int = 20000) -> void:
	var n := 0
	while (x.mode == "script" or x.mode == "fade") and n < max_ticks:
		if x.shop_open:
			x.shop_done()
		x.in_advance = n % 3 == 0
		x.step()
		n += 1
	x.in_advance = false


func _test_hazards() -> void:
	print("Gefahren")
	var x := _fresh()
	x.warp("ow_3_1", 18, 5)
	x.enemies.clear()
	x.hp = 12
	_walk(x, Vector2(-1, 0), 1.6)
	check(x.tile_of(x.pos).x >= 15 and x.hp < 12, "Stromboden wirft zurück und schadet")
	x.flags["steinhaut"] = true
	x.spell = ATDefs.Spell.SKIN
	x.mana = 16
	x.hp = 12
	x.inv_t = 0.0
	_press(x, "y")
	check(x.skin_t > 7.0 and x.mana == 10, "Steinhaut wirkt (6 Magie)")
	_walk(x, Vector2(-1, 0), 1.6)
	check(x.tile_of(x.pos).x < 13 and x.hp == 12, "mit Steinhaut über den Stromboden")
	x.inv_t = 0.0
	x.hurt(4, x.pos + Vector2(10, 0))
	check(x.hp == 10, "Steinhaut halbiert den Schaden")
	# Laser und Steinblock
	var y := _fresh()
	y.warp("ow_3_0", 14, 5)
	y.enemies.clear()
	check(y.lasers.size() == 1 and (y.lasers[0]["to"] as Vector2).y > 100.0, "Laser reicht bis zur Säule")
	y.hp = 12
	_walk(y, Vector2(1, 0), 0.6)
	check(y.hp < 12 and y.tile_of(y.pos).x <= 15, "Laser verletzt und hält auf")
	y.warp("ow_3_0", 14, 3)
	y.enemies.clear()
	y.dir = 3
	y.spell = ATDefs.Spell.BLOCK
	y.mana = 16
	_press(y, "y")
	_step(y, 2)
	check((y.lasers[0]["to"] as Vector2).y <= 3 * 16, "Steinblock hält den Laser auf")
	y.warp("ow_3_0", 14, 5)
	y.block = {"tile": Vector2i(15, 3), "pos": y.tile_center(15, 3), "prev": y.tile_center(15, 3), "from": Vector2.ZERO, "to": Vector2.ZERO, "t": 1.0}
	y.enemies.clear()
	y.hp = 12
	_walk(y, Vector2(1, 0), 1.2)
	check(y.hp == 12 and (y.tile_of(y.pos).x >= 17 or y.room_id == "ow_4_0"), "am blockierten Laser vorbei")


func _test_enemies() -> void:
	print("Gegner")
	var x := _fresh()
	x.flags["schwert"] = true
	x.warp("ow_2_2", 9, 6)
	var e := x.spawn_enemy("schleim", x.pos + Vector2(0, 14))
	x.dir = 0
	_press(x, "a")
	_step(x, 25)
	check(int(e["hp"]) == 0 or e["dead"], "Schwert besiegt einen Moosschleim (2 Treffer = 2 Schaden)")
	var g2 := x.spawn_enemy("waechter", x.pos + Vector2(0, 16))
	g2["dir"] = 1
	g2["state"] = "idle"
	g2["t"] = 5.0
	g2["shot_t"] = 9.0
	var hp0 := int(g2["hp"])
	x.sword_hit = {}
	x._hit_enemy(g2, 2, "sword", Vector2(0, 1))
	check(int(g2["hp"]) == hp0, "Rostwächter: Schild hält Hieb von vorn ab")
	g2["inv"] = 0.0
	g2["state"] = "tired"
	x._hit_enemy(g2, 2, "sword", Vector2(0, 1))
	check(int(g2["hp"]) == hp0 - 2, "Rostwächter nach dem Sturmangriff verwundbar")
	g2["inv"] = 0.0
	g2["state"] = "idle"
	g2["dir"] = 0
	x._hit_enemy(g2, 2, "sword", Vector2(0, 1))
	check(int(g2["hp"]) == hp0 - 4, "Rostwächter von hinten verwundbar")
	# Boss Mooskoloss: nur über das Auge
	var k := _fresh()
	k.flags["bogen"] = true
	k.flags["schwert"] = true
	k.warp("t_1_0", 9, 8)
	check(not k.boss.is_empty() and k.boss["type"] == "koloss", "Mooskoloss erscheint")
	var b := k.boss
	k._hit_enemy(b, 2, "sword", Vector2.ZERO)
	check(int(b["hp"]) == 12, "Koloss ohne geöffnetes Auge unverwundbar")
	b["state"] = "eye"
	b["inv"] = 0.0
	k._hit_enemy(b, 3, "arrow", Vector2.ZERO)
	check(b["state"] == "stun", "Pfeil ins Auge betäubt den Koloss")
	b["inv"] = 0.0
	k._hit_enemy(b, 2, "sword", Vector2.ZERO)
	check(int(b["hp"]) == 10, "betäubter Koloss nimmt Schwertschaden")
	k.opened[ATWorld.door_id("t_1_0", "t_1_1")] = true
	check(k.is_solid(9, 10, "player"), "große Tür schließt sich, solange der Boss lebt")
	k._kill(b)
	check(not k.is_solid(9, 10, "player"), "nach dem Sieg ist die große Tür wieder offen")
	# ARES: Schildknoten nur durch Beben
	var a := _fresh()
	a.warp("a3_1_0", 9, 7)
	var orbs := 0
	for o in a.enemies:
		if o["type"] == "orb":
			orbs += 1
	check(orbs == 4 and a.boss["type"] == "ares", "ARES mit vier Schildknoten")
	a._hit_enemy(a.boss, 3, "arrow", Vector2.ZERO)
	check(int(a.boss["hp"]) == 18, "ARES mit Schilden unverwundbar")
	for o in a.enemies:
		if o["type"] == "orb":
			a._hit_enemy(o, 3, "arrow", Vector2.ZERO)
	check(a.enemies.filter(func(o): return o["type"] == "orb" and not o["dead"]).size() == 4, "Pfeile prallen an Schildknoten ab")
	a.flags["beben"] = true
	a.spell = ATDefs.Spell.QUAKE
	a.mana = 16
	a.pos = (a.enemies[1]["pos"] as Vector2) + Vector2(0, 10)
	_press(a, "y")
	check(a.enemies.filter(func(o): return o["type"] == "orb" and not o["dead"]).size() < 4, "Beben zerstört nahe Schildknoten")


func _test_death_and_shop() -> void:
	print("Fallen, Weiter, Laden")
	var x := _fresh()
	x.warp("t_0_3", 9, 7)
	x.checkpoint = {"room": "t_1_3", "x": 152.0, "y": 152.0}
	x.hp = 2
	x.hurt(4, x.pos + Vector2(8, 0))
	check(x.mode == "dead" and x.dead and x.deaths == 1, "Herzen leer: gefallen")
	x.continue_after_death()
	check(x.room_id == "t_1_3" and x.hp == 12 and x.mode == "play", "Weiter am Eingang des Dungeons mit drei Herzen")
	var y := _fresh()
	y.warp("ow_2_2", 9, 6)
	y.potions = 1
	y.max_hp = 20
	y.hp = 1
	y.hurt(4, y.pos)
	check(y.mode == "play" and y.hp == 20 and y.potions == 0, "Heiltrank rettet einmal")
	# Laden
	var s := _fresh()
	s.warp("in_laden", 9, 7)
	s.kiesel = 200
	check(s.shop_reason(0) != "", "Pfeile ohne Bogen nicht kaufbar")
	s.flags["bogen"] = true
	s.arrows = 10
	check(s.shop_buy(0) and s.arrows == 20 and s.kiesel == 185, "10 Pfeile für 15 Kiesel")
	check(s.shop_buy(1) and s.potions == 1 and not s.shop_buy(1), "Heiltrank: nur einer")
	var mh := s.max_hp
	check(s.shop_buy(2) and s.heart_pieces == 1 and s.flags.has("laden_herzteil") and not s.shop_buy(2), "Herzteil nur einmal")
	s.heart_pieces = 3
	s.give_item("herzteil")
	check(s.max_hp == mh + 4, "vier Herzteile ergeben ein Herz")
	s.kiesel = 5
	check(s.shop_reason(1) != "", "zu wenig Kiesel")
	# Tilda im Spiel ansprechen öffnet den Laden
	var t := _fresh()
	t.warp("in_laden", 9, 6)
	t.dir = 1
	_press(t, "a")
	var n := 0
	while not t.shop_open and n < 400:
		t.in_advance = n % 3 == 0
		t.step()
		n += 1
	check(t.shop_open, "Tilda öffnet den Laden")
	t.shop_done()
	_advance(t)
	check(t.mode == "play", "Laden schließen → weiter spielen")


# =================================================================== Spielstand ===============

func _test_save() -> void:
	print("Spielstand")
	_clean_saves()
	var x := _fresh()
	x.warp("t_2_2", 9, 8)
	x.flags["schwert"] = true
	x.flags["bogen"] = true
	x.flags["t_platte"] = true
	x.keys["t"] = 1
	x.max_hp = 20
	x.hp = 15
	x.kiesel = 77
	x.arrows = 12
	x.opened["t_schluessel"] = true
	x.play_time = 1234.5
	x.spell = ATDefs.Spell.BLOCK
	check(ATSave.save_game(2, x), "Spielstand geschrieben")
	var info := ATSave.list_slots()
	check(info[1]["ok"] and int(info[1]["herzen"]) == 5 and not info[0]["exists"], "Übersicht: Platz 2 mit 5 Herzen")
	check(ATSave.newest_slot() == 2, "neuester Platz")
	var y := ATGame.new()
	var ex := ATSave.load_game(2, y)
	check(not ex.is_empty(), "Spielstand geladen")
	check(y.room_id == "t_2_2" and y.hp == 15 and y.max_hp == 20 and y.kiesel == 77 and y.arrows == 12,
		"Raum, Herzen, Kiesel, Pfeile")
	check(y.flags.has("bogen") and y.flags.has("t_platte") and y.keys["t"] == 1 and y.opened.has("t_schluessel"),
		"Merker, Schlüssel, geöffnete Truhen")
	check(y.spell == ATDefs.Spell.BLOCK and absf(y.play_time - 1234.5) < 0.2, "Zauber und Spielzeit")
	# Unbekanntes aus neueren Versionen bleibt erhalten
	var raw = JSON.parse_string(FileAccess.get_file_as_string(ATSave.slot_path(2)))
	raw["version"] = 7
	raw["zukunft"] = {"a": 1}
	raw["spiel"]["neues_feld"] = [1, 2, 3]
	var f := FileAccess.open(ATSave.slot_path(2), FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var z := ATGame.new()
	var ex2 := ATSave.load_game(2, z)
	ATSave.save_game(2, z, ex2)
	var raw2 = JSON.parse_string(FileAccess.get_file_as_string(ATSave.slot_path(2)))
	check(int(raw2["version"]) == 7 and raw2.has("zukunft") and raw2["spiel"].has("neues_feld"),
		"unbekannte Felder und neuere Version bleiben erhalten")
	# Kaputte Datei
	var f2 := FileAccess.open(ATSave.slot_path(3), FileAccess.WRITE)
	f2.store_string("{kaputt")
	f2.close()
	var info2 := ATSave.list_slots()
	check(info2[2]["exists"] and not info2[2]["ok"] and info2[2]["name"] == "Unlesbar", "kaputter Platz: „Unlesbar“")
	check(ATSave.load_game(3, ATGame.new()).is_empty() and FileAccess.file_exists(ATSave.slot_path(3) + ".kaputt"),
		"kaputter Platz wird nicht geladen, Kopie bleibt")
	# Falsche Typen
	var w := ATGame.new()
	w.from_dict({"raum": "gibtsnicht", "herzen": "viele", "merker": "nein", "kiesel": -5, "pfeile": 999})
	check(w.room_id == "ow_2_2" and w.hp >= 1 and w.kiesel == 0 and w.arrows == ATDefs.ARROWS_MAX,
		"falsche Werte werden abgefangen")
	# Im Bosskampf gespeichert → am Kontrollpunkt weiter
	var b := _fresh()
	b.warp("t_1_3", 9, 8)
	b.warp("t_1_0", 9, 8)
	check(String(b.to_dict()["raum"]) == "t_1_3", "Speichern im Bossraum: weiter am Dungeon-Eingang")
	ATSave.delete_slot(2)
	check(not ATSave.exists(2), "Platz gelöscht")
	_clean_saves()


# =================================================================== Durchspielen (Bot) =======

func _log(s: String) -> void:
	_bot_log.append(s)


## Ein Takt des Bots. Texte werden automatisch weitergeblättert.
func _tick() -> void:
	_frame += 1
	if g.shop_open:
		g.shop_done()
	if g.mode == "script":
		g.in_move = Vector2.ZERO
		g.in_advance = _frame % 3 == 0
	else:
		g.in_advance = false
	g.step()
	g.in_a = false
	g.in_x = false
	g.in_y = false
	g.in_prev = false
	g.in_next = false


func _settle(max_ticks: int = 6000) -> void:
	var n := 0
	while g.mode != "play" and n < max_ticks:
		g.in_move = Vector2.ZERO
		_tick()
		n += 1


func _passable(tx: int, ty: int, allow_x: bool) -> bool:
	if tx < 0 or ty < 0 or tx >= ATDefs.COLS or ty >= ATDefs.ROWS:
		return false
	var c := g.tile(tx, ty)
	if c == "\"" and g.flags.has("schwert"):
		return true       # Gebüsch wird unterwegs geschnitten
	if g.is_solid(tx, ty, "player"):
		return false
	if c == "O" or (c == "b" and not g._bridge_open()):
		return false
	if c == "X" and not allow_x:
		return false
	if not g.block.is_empty() and (g.block["tile"] as Vector2i) == Vector2i(tx, ty):
		return false
	for n in g.npcs:
		if g.tile_of(n["pos"]) == Vector2i(tx, ty):
			return false
	var r := Rect2(Vector2(tx * 16, ty * 16), Vector2(16, 16))
	for l in g.lasers:
		if g._laser_rect(l).intersects(r.grow(-3)):
			return false
	return true


func _path(to: Vector2i, allow_x: bool) -> Array[Vector2i]:
	var start := g.tile_of(g.pos)
	var prev := {start: start}
	var q: Array[Vector2i] = [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == to:
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if prev.has(n):
				continue
			if n != to and not _passable(n.x, n.y, allow_x):
				continue
			if n == to and not (_passable(n.x, n.y, allow_x) or g.tile(n.x, n.y) in "DZkB"):
				continue
			prev[n] = c
			q.append(n)
	if not prev.has(to):
		return []
	var out: Array[Vector2i] = []
	var cur := to
	while cur != start:
		out.push_front(cur)
		cur = prev[cur]
	return out


## Geht zu einer Kachel (Mitte). Weicht Gegnern nicht aus (Gott-Modus). true = angekommen
func walk_to(tx: int, ty: int, allow_x: bool = false, max_ticks: int = 2400) -> bool:
	var room := g.room_id
	var target := Vector2i(tx, ty)
	var ticks := 0
	var last_pos := g.pos
	var stuck := 0
	while ticks < max_ticks:
		if g.mode != "play":
			_tick()
			ticks += 1
			continue
		if g.room_id != room:
			return false
		if g.tile_of(g.pos) == target and g.pos.distance_to(g.tile_center(tx, ty)) < 2.5:
			g.in_move = Vector2.ZERO
			return true
		var path := _path(target, allow_x)
		if path.is_empty() and g.tile_of(g.pos) != target:
			_log("kein Weg in %s nach %s von %s" % [room, str(target), str(g.tile_of(g.pos))])
			return false
		var wp := target if path.is_empty() else path[0]
		if g.tile(wp.x, wp.y) == "\"":
			var dd := wp - g.tile_of(g.pos)
			g.dir = 3 if dd.x > 0 else (2 if dd.x < 0 else (0 if dd.y > 0 else 1))
			g.in_move = Vector2.ZERO
			g.in_a = true
			_tick()
			for i in 26:
				_tick()
			ticks += 27
			continue
		var aim := g.tile_center(wp.x, wp.y)
		if path.size() >= 2 and g.pos.distance_to(aim) < 5.0:
			aim = g.tile_center(path[1].x, path[1].y)
		var d := aim - g.pos
		if allow_x and g.flags.has("steinhaut"):
			var nxt := g.tile(wp.x, wp.y)
			if (nxt == "X" or g._tile_char_at(g.pos) == "X") and g.skin_t < 2.0:
				if g.mana < 6:
					g.mana = 6     # Bot wartet nicht auf Magie
				g.spell = ATDefs.Spell.SKIN
				g.in_y = true
		g.in_move = d.normalized() if d.length() > 0.5 else Vector2.ZERO
		_tick()
		ticks += 1
		if g.pos.distance_to(last_pos) < 0.05:
			stuck += 1
			if stuck > 60:
				g.in_move = Vector2.from_angle(randf() * TAU)
				for i in 10:
					_tick()
				stuck = 0
		else:
			stuck = 0
		last_pos = g.pos
	_log("Zeit abgelaufen in %s nach %s (bei %s)" % [room, str(target), str(g.tile_of(g.pos))])
	return false


func face(d: int) -> void:
	g.dir = d
	g.in_move = Vector2.ZERO
	_tick()


func press_a() -> void:
	g.in_a = true
	_tick()
	for i in 30:
		_tick()
	_settle()


func shoot(d: int) -> void:
	g.dir = d
	g.in_x = true
	_tick()
	for i in 60:
		_tick()


func cast(spell: int, d: int) -> void:
	g.dir = d
	g.spell = spell
	if g.mana < ATDefs.spell_cost(spell):
		g.mana = ATDefs.spell_cost(spell)    # Bot wartet nicht auf Magie
	g.in_y = true
	_tick()
	for i in 25:
		_tick()


## Verlässt den Raum über einen Rand
func leave(dir: String, max_ticks: int = 2400) -> bool:
	var room := g.room_id
	var tiles: Array[Vector2i] = []
	for i in range(ATDefs.COLS if dir in ["N", "S"] else ATDefs.ROWS):
		var t := Vector2i(i, 0) if dir == "N" else (Vector2i(i, ATDefs.ROWS - 1) if dir == "S" else
			(Vector2i(0, i) if dir == "W" else Vector2i(ATDefs.COLS - 1, i)))
		if not g.is_solid(t.x, t.y, "player"):
			tiles.append(t)
	if tiles.is_empty():
		# verschlossene Tür: davor stellen und dagegen gehen (Schlüssel)
		var dv0: Vector2i = ATWorld.DIRS[dir]
		for i in range(ATDefs.COLS if dir in ["N", "S"] else ATDefs.ROWS):
			var t0 := Vector2i(i, 0) if dir == "N" else (Vector2i(i, ATDefs.ROWS - 1) if dir == "S" else
				(Vector2i(0, i) if dir == "W" else Vector2i(ATDefs.COLS - 1, i)))
			if g.tile(t0.x, t0.y) in "kB":
				var inner := t0 - dv0
				if walk_to(inner.x, inner.y):
					g.dir = ["S", "N", "W", "E"].find(dir)
					for k in 30:
						g.in_move = Vector2(dv0)
						_tick()
						if g.room_id != room:
							break
					g.in_move = Vector2.ZERO
					if g.room_id != room:
						_settle()
						return true
					return leave(dir, max_ticks)
				break
		_log("kein Ausgang %s in %s" % [dir, room])
		return false
	var best := tiles[0]
	var best_len := 9999
	for t in tiles:
		var p := _path(t, g.flags.has("steinhaut"))
		if not p.is_empty() and p.size() < best_len or g.tile_of(g.pos) == t:
			best = t
			best_len = p.size()
	if not walk_to(best.x, best.y, g.flags.has("steinhaut"), max_ticks):
		if g.room_id != room:
			_settle()
			return true
		return false
	var dv: Vector2i = ATWorld.DIRS[dir]
	var n := 0
	while g.room_id == room and n < 400:
		g.in_move = Vector2(dv)
		_tick()
		n += 1
	g.in_move = Vector2.ZERO
	_settle()
	return g.room_id != room


## Tür (Haus, Tempel, Turm) betreten: unter die Tür stellen, nach oben gehen
func enter_door(tx: int, ty: int) -> bool:
	var room := g.room_id
	if not walk_to(tx, ty + 1):
		return false
	var n := 0
	while g.room_id == room and n < 300:
		g.in_move = Vector2(0, -1)
		_tick()
		n += 1
	g.in_move = Vector2.ZERO
	_settle()
	return g.room_id != room


func talk(npc: String) -> bool:
	for n in g.npcs:
		if n["id"] == npc:
			var t := g.tile_of(n["pos"])
			for d: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var s := t + d
				if _passable(s.x, s.y, false) and walk_to(s.x, s.y):
					var fd := 1 if d.y > 0 else (0 if d.y < 0 else (2 if d.x > 0 else 3))
					face(fd)
					press_a()
					return true
	_log("Figur %s nicht erreicht" % npc)
	return false


func open_at(tx: int, ty: int, d: int) -> bool:
	var dv: Vector2 = ATGame.DIR_VEC[d]
	var st := Vector2i(tx - int(dv.x), ty - int(dv.y))
	if not walk_to(st.x, st.y):
		return false
	face(d)
	press_a()
	return true


func swing_at(tx: int, ty: int, d: int) -> void:
	var dv: Vector2 = ATGame.DIR_VEC[d]
	walk_to(tx - int(dv.x), ty - int(dv.y))
	face(d)
	g.in_a = true
	_tick()
	for i in 30:
		_tick()


## Kämpft, bis keine Gegner (außer Schildknoten) mehr leben
func fight(max_ticks: int = 9000) -> bool:
	var ticks := 0
	var sw := 0
	while g.enemies_alive() > 0 and ticks < max_ticks:
		if g.mode != "play":
			_tick()
			ticks += 1
			continue
		var best := {}
		var bd := 1e9
		for e in g.enemies:
			if e["dead"] or e["type"] == "orb":
				continue
			var dd: float = (e["pos"] as Vector2).distance_to(g.pos)
			if dd < bd:
				bd = dd
				best = e
		if best.is_empty():
			break
		var ep: Vector2 = best["pos"]
		var to := ep - g.pos
		var type: String = best["type"]
		sw -= 1
		if type == "drohne" or type == "flatterer" and bd > 40.0:
			# Ausrichten und schießen
			if absf(to.x) < 6.0 or absf(to.y) < 6.0:
				g.dir = g._dir_toward(Vector2.ZERO, to)
				if sw <= 0:
					if g.flags.has("bogen") and g.arrows > 3:
						g.in_x = true
					else:
						g.spell = ATDefs.Spell.STONE
						if g.mana < 1:
							g.mana = 4
						g.in_y = true
					sw = 30
				g.in_move = Vector2.ZERO
			else:
				g.in_move = Vector2(signf(to.x), 0) if absf(to.x) < absf(to.y) else Vector2(0, signf(to.y))
		elif type == "waechter" and best["state"] != "tired" and float(best["stun"]) <= 0.0:
			# Abstand halten, Sturmangriff abwarten
			if bd < 26.0:
				g.in_move = -to.normalized()
			elif bd > 40.0:
				g.in_move = to.normalized()
			else:
				g.in_move = Vector2.ZERO
		else:
			if bd > 15.0:
				g.in_move = to.normalized()
			else:
				g.in_move = Vector2.ZERO
				g.dir = g._dir_toward(Vector2.ZERO, to)
				if sw <= 0:
					g.in_a = true
					sw = 26
		_tick()
		ticks += 1
	g.in_move = Vector2.ZERO
	if g.enemies_alive() > 0:
		_log("Kampf nicht gewonnen in %s (%d übrig)" % [g.room_id, g.enemies_alive()])
	return g.enemies_alive() == 0


func fight_koloss(max_ticks: int = 30000) -> bool:
	var ticks := 0
	var sw := 0
	while not g.flags.has("koloss_besiegt") and ticks < max_ticks:
		if g.mode != "play" or g.boss.is_empty():
			_tick()
			ticks += 1
			continue
		var b := g.boss
		var bp: Vector2 = b["pos"]
		sw -= 1
		if b["state"] == "eye":
			var want := Vector2(bp.x, minf(bp.y + 56.0, 150.0))
			var d := want - g.pos
			if absf(d.x) > 3.0 or absf(d.y) > 8.0:
				g.in_move = d.normalized()
			else:
				g.in_move = Vector2.ZERO
				g.dir = 1
				if sw <= 0:
					if g.arrows <= 0:
						g.arrows = 5
					g.in_x = true
					sw = 40
		elif b["state"] == "stun":
			var to := bp + Vector2(0, 12) - g.pos
			if to.length() > 20.0:
				g.in_move = to.normalized()
			else:
				g.in_move = Vector2.ZERO
				g.dir = g._dir_toward(Vector2.ZERO, bp - g.pos)
				if sw <= 0:
					g.in_a = true
					sw = 24
		else:
			var away := g.pos - bp
			g.in_move = away.normalized() if away.length() < 60.0 else Vector2.ZERO
		_tick()
		ticks += 1
	g.in_move = Vector2.ZERO
	return g.flags.has("koloss_besiegt")


func fight_ares(max_ticks: int = 40000) -> bool:
	var ticks := 0
	var sw := 0
	while not g.flags.has("ares_besiegt") and ticks < max_ticks:
		if g.mode != "play" or g.boss.is_empty():
			_tick()
			ticks += 1
			continue
		var b := g.boss
		var bp: Vector2 = b["pos"]
		sw -= 1
		var orbs := g.enemies.filter(func(o): return o["type"] == "orb" and not o["dead"])
		if not orbs.is_empty():
			var want := bp + Vector2(0, 34)
			var d := want - g.pos
			g.in_move = d.normalized() if d.length() > 4.0 else Vector2.ZERO
			var near := 0
			for o in orbs:
				if (o["pos"] as Vector2).distance_to(g.pos) < ATDefs.QUAKE_RADIUS + 18.0:
					near += 1
			if near >= 1 and sw <= 0 and g.mana >= 8:
				g.spell = ATDefs.Spell.QUAKE
				g.in_y = true
				sw = 40
			elif g.mana < 8:
				# Magiekristalle einsammeln (fallen im Bosskampf nach)
				for p in g.pickups:
					if p["kind"] == "kristall":
						g.in_move = ((p["pos"] as Vector2) - g.pos).normalized()
						break
		elif b["state"] == "eye":
			var want2 := Vector2(bp.x, minf(bp.y + 60.0, 150.0))
			var d2 := want2 - g.pos
			if absf(d2.x) > 3.0 or absf(d2.y) > 10.0:
				g.in_move = d2.normalized()
			else:
				g.in_move = Vector2.ZERO
				g.dir = 1
				if sw <= 0:
					if g.arrows <= 0:
						g.arrows = 5
					g.in_x = true
					sw = 40
		elif b["state"] == "down":
			var to := bp + Vector2(0, 18) - g.pos
			if to.length() > 18.0:
				g.in_move = to.normalized()
			else:
				g.in_move = Vector2.ZERO
				g.dir = 1
				if sw <= 0:
					g.in_a = true
					sw = 24
		else:
			var want3 := Vector2(bp.x, 140.0)
			var d3 := want3 - g.pos
			g.in_move = d3.normalized() if d3.length() > 6.0 else Vector2.ZERO
		_tick()
		ticks += 1
	g.in_move = Vector2.ZERO
	return g.flags.has("ares_besiegt")


func _route(rooms: Array) -> bool:
	for step: Array in rooms:
		var ok := leave(String(step[0]))
		if not ok or g.room_id != String(step[1]):
			_log("Weg %s → %s fehlgeschlagen (in %s)" % [step[0], step[1], g.room_id])
			return false
	return true


func _test_playthrough() -> void:
	print("Durchspielen (Bot mit echten Eingaben, ohne Schaden)")
	seed(7)
	g = ATGame.new()
	g.god = true
	g.new_game()
	_settle()
	check(g.flags.has("intro") and g.room_id == "in_huette" and g.mode == "play", "Einleitung → Hütte")
	var ok := true
	# Dorf
	ok = ok and leave("S") and g.room_id == "ow_2_2"
	_settle()
	check(ok and g.flags.has("pip_gruss"), "Pip begrüßt den Steinmagier im Dorf")
	ok = ok and leave("W") and enter_door(4, 3) and g.room_id == "in_mira"
	ok = ok and talk("mira")
	check(ok and g.flags.has("mira"), "Mira gesprochen")
	ok = ok and leave("S") and _route([["E", "ow_2_2"], ["S", "ow_2_3"]]) and enter_door(14, 3)
	ok = ok and talk("gerold")
	check(ok and g.flags.has("schwert"), "Gerold schenkt die Sternenklinge")
	ok = ok and leave("S") and _route([["N", "ow_2_2"], ["N", "ow_2_1"]])
	# Waldtor: Gebüsch schneiden, Steinblock auf die Platte
	if ok:
		swing_at(9, 8, 1)
		walk_to(14, 6)
		cast(ATDefs.Spell.BLOCK, 1)
	check(ok and g.flags.has("waldtor"), "Gebüsch geschnitten, Steinblock öffnet das Waldtor")
	ok = ok and _route([["N", "ow_2_0"], ["W", "ow_1_0"]]) and enter_door(9, 3)
	check(ok and g.room_id == "t_1_3", "Wurzeltempel betreten")
	# Wurzeltempel
	ok = ok and leave("W") and g.room_id == "t_0_3"
	ok = ok and fight()
	ok = ok and open_at(9, 5, 1)
	check(ok and g.keys["t"] == 1, "Schleimkammer: alle besiegt, Truhe mit Schlüssel")
	ok = ok and _route([["E", "t_1_3"], ["E", "t_2_3"]])
	if ok:
		walk_to(9, 6)
		cast(ATDefs.Spell.BLOCK, 1)
	check(ok and g.flags.has("t_platte"), "Schalterkammer: Steinblock auf die Platte")
	ok = ok and leave("N") and g.room_id == "t_2_2"
	if ok:
		walk_to(9, 8)
		cast(ATDefs.Spell.BLOCK, 1)
		ok = open_at(9, 5, 1)
	check(ok and g.flags.has("bogen"), "Grubenkammer: Grube gefüllt, Bogen gefunden")
	ok = ok and leave("N") and g.room_id == "t_2_1"
	if ok:
		walk_to(10, 3)
		shoot(2)
	check(ok and g.flags.has("t_auge1"), "Augenkammer: Pfeil weckt das Steinauge, Brücke erscheint")
	ok = ok and leave("W") and g.room_id == "t_1_1"
	if ok:
		walk_to(10, 3)
		shoot(2)
	check(ok and g.flags.has("t_auge2"), "Vorhalle: Steinauge öffnet das Gitter")
	ok = ok and leave("W") and g.room_id == "t_0_1"
	ok = ok and open_at(3, 5, 2)
	check(ok and g.big_keys["t"], "Wurzelsaal: großer Schlüssel")
	ok = ok and leave("E") and g.room_id == "t_1_1"
	ok = ok and leave("N") and g.room_id == "t_1_0"
	_settle()
	check(ok and g.boss.size() > 0, "große Tür geöffnet, Mooskoloss erwacht")
	ok = ok and fight_koloss()
	_settle()
	check(ok and g.flags.has("kern") and g.room_id == "ow_1_0" and g.max_hp == 16, "Mooskoloss besiegt: Schlüsselkern, Herzcontainer, zurück auf der Lichtung")
	# Fluss und Steinkreis
	ok = ok and _route([["S", "ow_1_1"], ["E", "ow_2_1"], ["S", "ow_2_2"], ["E", "ow_3_2"]])
	if ok:
		walk_to(10, 2)
		shoot(3)
	check(ok and g.flags.has("flussbruecke"), "Fluss: Steinauge mit dem Pfeil, Brücke fährt aus")
	ok = ok and leave("E") and g.room_id == "ow_4_2"
	ok = ok and open_at(9, 5, 1)
	check(ok and g.flags.has("steinhaut"), "Steinkreis: Steinhaut erlernt")
	# Ruinenfeld
	ok = ok and _route([["N", "ow_4_1"], ["W", "ow_3_1"], ["N", "ow_3_0"]])
	check(ok and g.room_id == "ow_3_0", "mit Steinhaut über den Stromboden des Ruinenfelds")
	if ok:
		walk_to(14, 3)
		cast(ATDefs.Spell.BLOCK, 3)
	ok = ok and leave("E") and g.room_id == "ow_4_0"
	check(ok, "Laser mit dem Steinblock aufgehalten, am Turmtor")
	if ok:
		walk_to(9, 4)
		face(1)
		press_a()
	check(ok and g.flags.has("turm_offen"), "Schlüsselkern öffnet Athenas Turm")
	ok = ok and enter_door(9, 3) and g.room_id == "a1_1_1"
	_settle()
	# Turm
	ok = ok and leave("W") and g.room_id == "a1_0_1" and fight() and open_at(5, 5, 2)
	check(ok and g.keys["a"] == 1, "Wächtersaal: Rostwächter besiegt, Schlüssel")
	ok = ok and leave("E") and leave("N") and g.room_id == "a1_1_0"
	ok = ok and open_at(9, 4, 1)
	check(ok and g.flags.has("beben"), "Archiv: Beben gefunden")
	if ok:
		walk_to(2, 5)
		cast(ATDefs.Spell.QUAKE, 2)
	ok = ok and leave("W") and g.room_id == "a1_0_0"
	check(ok, "Beben bricht die rissige Wand")
	if ok:
		walk_to(4, 3)
		_settle()
	check(ok and g.room_id == "a2_0_0", "Treppe in die zweite Etage")
	ok = ok and leave("E") and g.room_id == "a2_1_0"
	if ok:
		g.enemies.clear()
		for c: Vector2i in [Vector2i(3, 2), Vector2i(16, 2), Vector2i(16, 8), Vector2i(3, 8)]:
			var dy := 1 if c.y < 5 else -1
			walk_to(c.x, c.y + dy)
			face(1 if dy > 0 else 0)
			g.in_a = true
			_tick()
			for i in 26:
				_tick()
	check(ok and g.flags.has("a_kristalle"), "Kernkammer: alle vier Kristalle gleichzeitig zum Leuchten gebracht")
	if ok:
		walk_to(17, 5)
		cast(ATDefs.Spell.QUAKE, 3)
	ok = ok and leave("E") and g.room_id == "a2_2_0"
	if ok:
		walk_to(5, 2)
		cast(ATDefs.Spell.BLOCK, 3)
		walk_to(10, 7, true)
		face(0)
		press_a()
	check(ok and g.big_keys["a"], "Schlüsselkammer: Laser blockiert, mit Steinhaut zum großen Schlüssel")
	ok = ok and leave("W") and g.room_id == "a2_1_0"
	ok = ok and leave("N") and g.room_id == "a3_1_0"
	_settle()
	check(ok and g.boss.size() > 0 and g.boss["type"] == "ares", "Kommandoebene: ARES")
	ok = ok and fight_ares()
	_settle()
	check(ok and g.flags.has("ares_besiegt") and g.gate_open(), "ARES besiegt, Weg zu Athena frei")
	ok = ok and leave("N") and g.room_id == "a3_kammer"
	var n := 0
	while not g.ending and n < 8000:
		_tick()
		n += 1
	check(ok and g.ending, "Athena befreit → Abspann")
	g.finish_ending()
	check(g.flags.has("durchgespielt") and g.room_id == "ow_2_2" and g.mode == "play", "nach dem Abspann weiter im Dorf")
	print("     Bot-Spielzeit %s (ohne Umwege und Lesen; ein Mensch braucht deutlich länger), %d Gegner besiegt" %
		[ATSave.time_text(g.play_time), g.kills])
	print("     Bot-Spielzeit in Sekunden: %.0f" % g.play_time)
	if not _bot_log.is_empty():
		print("     Bot-Protokoll: ", "; ".join(_bot_log.slice(0, 8)))
	# Kurzer zweiter Weg im Turm: Laserkorridor (Steinblock + Steinhaut) und Treppe
	var x := _fresh()
	x.god = true
	x.flags["steinhaut"] = true
	g = x
	x.warp("a1_2_1", 1, 5)
	x.enemies.clear()
	walk_to(11, 2)
	cast(ATDefs.Spell.BLOCK, 3)
	var ok2 := walk_to(17, 3, true)
	walk_to(17, 2, true)
	_settle()
	check(ok2 and x.room_id == "a2_2_0", "Laserkorridor: Laser blockiert, Strom mit Steinhaut, Treppe nach oben")


# =================================================================== Rechenzeit ===============

func _test_performance() -> void:
	print("Rechenzeit")
	var x := _fresh()
	x.god = true
	x.flags["bogen"] = true
	x.flags["beben"] = true
	x.warp("a3_1_0", 9, 8)
	for i in 4:
		x.spawn_enemy("drohne", Vector2(60 + i * 60, 120))
	var times: Array[float] = []
	for i in 900:
		x.in_move = Vector2.from_angle(i * 0.05)
		x.in_a = i % 20 == 0
		x.in_x = i % 45 == 0
		var t0 := Time.get_ticks_usec()
		x.step()
		times.append(float(Time.get_ticks_usec() - t0))
		if x.mode != "play":
			_advance(x)
	times.sort()
	var avg := 0.0
	for t in times:
		avg += t
	avg /= times.size()
	var p99 := times[int(times.size() * 0.99)]
	print("     Takt im Bosskampf: Ø %.0f µs, 99. Perzentil %.0f µs, höchstens %.0f µs" % [avg, p99, times[-1]])
	check(p99 < 3000.0, "Takt im Bosskampf unter 3 ms (99. Perzentil)")
	# Raumbild: Aufbau zweier Animationsbilder
	var v := ATView.new()
	root.add_child(v)
	var y := _fresh()
	y.warp("ow_2_2", 9, 6)
	v.set_game(y)
	var t1 := Time.get_ticks_usec()
	v._build_room()
	var build := float(Time.get_ticks_usec() - t1) / 1000.0
	print("     Raumbild aufbauen: %.1f ms" % build)
	check(build < 40.0, "Raumbild in unter 40 ms aufgebaut")
	y.set_tile(3, 7, ".")
	var t2 := Time.get_ticks_usec()
	v._process(0.016)
	var patch := float(Time.get_ticks_usec() - t2) / 1000.0
	print("     eine Kachel ändern (Gebüsch): %.2f ms" % patch)
	check(patch < 3.0 and not y.dirty_full and y.dirty.is_empty(), "einzelne Kachel ändern ohne Neuaufbau (unter 3 ms)")
	v.queue_free()


# =================================================================== Echte Szene ==============

func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	for i in frames:
		await physics_frame
	Input.action_release(action)
	await physics_frame


func _tap(action: String) -> void:
	for i in 3:
		await process_frame
	Input.action_press(action)
	await physics_frame
	await process_frame
	Input.action_release(action)
	await physics_frame
	await process_frame


func _test_scene() -> void:
	print("Echte Spielszene")
	_clean_saves()
	var sc: PackedScene = load("res://games/athena/athena.tscn")
	var main = sc.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	check(main.state == main.State.TITLE and main.title_menu.active, "Titelbild mit Menü")
	check(main.view.is_physics_interpolated() == false and main.hud.is_physics_interpolated() == false,
		"Darstellung ohne Physik-Interpolation (wird je Bild bewegt)")
	check(main._title_items[0] == "Neues Spiel", "ohne Spielstand: erster Eintrag „Neues Spiel“")
	await _tap("sh_accept")
	check(main.state == main.State.SLOTS, "Neues Spiel → Spielstand wählen")
	await _tap("sh_accept")
	check(main.state == main.State.PLAY and main.slot == 1 and main.game.mode == "script", "Platz 1 → Einleitung läuft")
	check(ATSave.exists(1), "neuer Spielstand sofort gespeichert")
	var n := 0
	while main.game.mode == "script" and n < 80:
		await _tap("at_a")
		await _tap("at_a")
		n += 1
	check(main.game.mode == "play" and main.game.room_id == "in_huette", "Einleitung mit A durchgeblättert")
	var p0: Vector2 = main.game.pos
	await _hold("at_right", 30)
	check(main.game.pos.x > p0.x + 10.0, "Steuerkreuz bewegt den Steinmagier")
	await _hold("at_down", 200)
	n = 0
	while main.game.room_id == "in_huette" and n < 200:
		await _hold("at_left", 4)
		await _hold("at_down", 20)
		n += 1
	await _hold("at_down", 5)
	for i in 120:
		await physics_frame
	check(main.game.room_id == "ow_2_2", "aus der Hütte ins Dorf")
	n = 0
	while main.game.mode == "script" and n < 40:
		await _tap("at_a")
		n += 1
	# Ein Takt je Physiktakt
	var t0: int = main.game.anim_t * 90.0
	for i in 30:
		await physics_frame
	var dt: int = roundi(main.game.anim_t * 90.0) - t0
	check(dt >= 29 and dt <= 31, "genau ein Spieltakt je Physiktakt (%d)" % dt)
	# Pause
	await _tap("at_pause")
	check(main.state == main.State.PAUSE and main.pause_menu.active, "Start öffnet die Pause")
	await _tap("at_pause")
	check(main.state == main.State.PLAY, "Start schließt die Pause")
	for i in 30:
		await physics_frame
	# Zauber wechseln mit RB
	main.game.flags["steinhaut"] = true
	var sp: int = main.game.spell
	await _tap("at_next")
	check(main.game.spell != sp, "RB wechselt den Zauber")
	main._save()
	main.queue_free()
	await process_frame
	# Weiterspielen lädt den Stand
	var main2 = sc.instantiate()
	root.add_child(main2)
	await process_frame
	await process_frame
	check(main2._title_items[0] == "Weiterspielen", "mit Spielstand: „Weiterspielen“")
	await _tap("sh_accept")
	check(main2.state == main2.State.PLAY and main2.game.room_id == "ow_2_2" and main2.game.flags.has("intro"),
		"Weiterspielen lädt den Stand (Dorf)")
	main2.queue_free()
	await process_frame
	_clean_saves()


# =================================================================== Code und Klänge ==========

func _test_code() -> void:
	print("Code")
	var bad := []
	var dir := DirAccess.open("res://games/athena")
	for f in dir.get_files():
		if not (f.ends_with(".gd") or f.ends_with(".tscn")):
			continue
		var txt := FileAccess.get_file_as_string("res://games/athena/" + f).to_lower()
		for word in ["zelda", "hyrule", "triforce", "ganon"]:
			if txt.contains(word):
				bad.append("%s: %s" % [f, word])
	check(bad.is_empty(), "keine Namen fremder Spiele im Code %s" % str(bad))


func _test_sounds() -> void:
	print("Klänge")
	var missing := []
	var names := {}
	var dir := DirAccess.open("res://games/athena")
	var re := RegEx.new()
	re.compile("\"(at_[a-z_]+|music_athena[a-z_]*)\"")
	for f in dir.get_files():
		if not f.ends_with(".gd"):
			continue
		var txt := FileAccess.get_file_as_string("res://games/athena/" + f)
		for m in re.search_all(txt):
			names[m.get_string(1)] = true
	for k: String in names:
		if k in ["at_a", "at_b", "at_x", "at_y", "at_left", "at_right", "at_up", "at_down", "at_prev", "at_next", "at_pause"]:
			continue
		if not ResourceLoader.exists("res://audio/%s.wav" % k):
			missing.append(k)
	check(missing.is_empty(), "alle %d Klänge und Musikstücke vorhanden %s" % [names.size(), str(missing)])
