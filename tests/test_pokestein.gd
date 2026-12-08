extends SceneTree
## Tests für Pokestein (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_pokestein.gd
## Daten (Wesen, Attacken, Lernlisten, Gegenstände, Typen), Karten (Größe, Zeichen, Warps, Kanten auf beiden Seiten,
## Gebäude, Begehbarkeit), Skripte (jeder Befehl, jeder Verweis), Fortschritt (welche Gebiete mit welchen Feldkräften
## erreichbar sind), Kampf (Schaden, Typen, Rhythmus, Zustände, Fangen, Erfahrung, Entwicklung), Uhr, Spielstand,
## Ereignisse mit echter Welt, Rechenzeit, die echte Spielszene mit Tastendrücken und alle Klänge.

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	PSSave.dir = "user://pokestein_test"
	PSArtTiles.ensure()
	_clean_saves()
	_test_data()
	_test_maps()
	_test_scripts()
	_test_progress()
	_test_battle()
	_test_clock()
	_test_save()
	_test_events()
	_test_performance()
	await _test_scene()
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
	for i in range(1, PSSave.SLOTS + 1):
		for ext in ["", ".tmp", ".kaputt"]:
			var p := ProjectSettings.globalize_path(PSSave.slot_path(i) + ext)
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)


# --- Daten ---------------------------------------------------------------------------------------------------------

func _test_data() -> void:
	print("Daten")
	check(PSSpecies.ORDER.size() == PSSpecies.SPECIES.size(), "Chronik-Reihenfolge enthält jedes Wesen genau einmal (%d)" % PSSpecies.ORDER.size())
	var bad: Array = []
	for id: String in PSSpecies.ORDER:
		var s: Dictionary = PSSpecies.SPECIES.get(id, {})
		if s.is_empty():
			bad.append(id + ": fehlt")
			continue
		for t: String in s["t"]:
			if not PSDefs.TYPES.has(t):
				bad.append("%s: Typ %s" % [id, t])
		if (s["b"] as Array).size() != 6:
			bad.append(id + ": Werte")
		if not PSDefs.ABILITIES.has(String(s.get("ab", ""))):
			bad.append("%s: Fähigkeit %s" % [id, s.get("ab", "")])
		var evo: Array = s.get("evo", [])
		if not evo.is_empty() and not PSSpecies.SPECIES.has(String(evo[0])):
			bad.append("%s: Entwicklung %s" % [id, evo[0]])
		if not PSSpecies.LINES.has(String(s.get("line", ""))):
			bad.append("%s: Lernliste %s" % [id, s.get("line", "")])
		if PSSpecies.moves_at(id, 1).is_empty():
			bad.append(id + ": keine Attacke auf Stufe 1")
	check(bad.is_empty(), "alle Wesen vollständig %s" % str(bad))
	bad.clear()
	for ln: String in PSSpecies.LINES:
		for e: Array in PSSpecies.LINES[ln]:
			if not PSMoves.MOVES.has(String(e[1])):
				bad.append("%s: %s" % [ln, e[1]])
	check(bad.is_empty(), "alle Lernlisten nennen bekannte Attacken %s" % str(bad))
	bad.clear()
	for mid: String in PSMoves.MOVES:
		var mv: Dictionary = PSMoves.MOVES[mid]
		if String(mv.get("t", "")) != "" and not PSDefs.TYPES.has(String(mv["t"])):
			bad.append(mid)
		if not String(mv.get("c", "")) in ["K", "E", "S"]:
			bad.append(mid + " Klasse")
	check(bad.is_empty(), "alle Attacken mit gültigem Typ und Klasse %s" % str(bad))
	var types_ok := true
	for a: String in PSDefs.TYPES:
		for b: String in PSDefs.TYPES:
			var f := PSDefs.eff_types(a, [b])
			if not f in [0.0, 0.5, 1.0, 2.0]:
				types_ok = false
	check(types_ok, "Typentabelle liefert nur 0, ½, 1 oder 2")
	bad.clear()
	for it: String in PSItems.ITEMS:
		if not String(PSItems.ITEMS[it]["cat"]) in PSItems.CATS:
			bad.append(it)
	for shop: String in PSStory.SHOPS:
		for it: String in PSStory.SHOPS[shop]:
			if not PSItems.ITEMS.has(it) or int(PSItems.ITEMS[it]["price"]) <= 0:
				bad.append("%s: %s" % [shop, it])
	check(bad.is_empty(), "Gegenstände und Läden stimmig %s" % str(bad))
	var m := PSMon.create("glimmigel", 5)
	check(m.moves.size() >= 2 and m.hp == m.max_hp(), "neues Wesen hat Attacken und volle LP")
	var m2 := PSMon.from_dict(m.to_dict())
	check(m2.sp == m.sp and m2.level == m.level and m2.moves == m.moves and m2.iv == m.iv, "Wesen übersteht Speichern und Laden")


# --- Karten --------------------------------------------------------------------------------------------------------

func _all_maps() -> Array:
	return PSMaps.all_ids()


func _map_size(id: String) -> Vector2i:
	var rows: Array = PSMaps.get_map(id)["rows"]
	return Vector2i(String(rows[0]).length(), rows.size())


func _test_maps() -> void:
	print("Karten")
	var ids := _all_maps()
	check(ids.size() >= 30, "%d Karten vorhanden" % ids.size())
	var bad: Array = []
	var game := PSGame.new()
	game.powers.assign(PSGame.FIELD_POWERS.duplicate())
	for id: String in ids:
		var d: Dictionary = PSMaps.get_map(id)
		var rows: Array = d["rows"]
		var w := String(rows[0]).length()
		for r: String in rows:
			if r.length() != w:
				bad.append("%s: Zeilenlänge" % id)
				break
		var leg: Dictionary = d.get("legend", {})
		for r: String in rows:
			for c in r:
				if not leg.has(c) and not PSMap.TERRAIN.has(c):
					bad.append("%s: Zeichen %s" % [id, c])
		if not PSArtTiles.TILESETS.has(String(d.get("tileset", ""))):
			bad.append("%s: Kachelsatz" % id)
		for k: String in leg:
			var o: Dictionary = leg[k]
			if o.has("b") and not PSArtTiles.BUILDINGS.has(String(o["b"])):
				bad.append("%s: Gebäude %s" % [id, o["b"]])
			if o.has("deco") and not PSArtTiles.has(String(o["deco"])):
				bad.append("%s: Bild %s" % [id, o["deco"]])
			if o.has("npc") and not PSArtChars.CHARS.has(String(o["npc"])):
				bad.append("%s: Figur %s" % [id, o["npc"]])
			if o.has("item") and not PSItems.ITEMS.has(String(o["item"])):
				bad.append("%s: Gegenstand %s" % [id, o["item"]])
			if o.has("mon") and not PSSpecies.SPECIES.has(String(o["mon"])):
				bad.append("%s: Wesen %s" % [id, o["mon"]])
			if o.has("trainer") and not PSStory.trainers().has(String(o["trainer"])):
				bad.append("%s: Trainer %s" % [id, o["trainer"]])
			if o.has("inst") and not PSStory.instances().has(String(o["inst"])):
				bad.append("%s: Innenraum %s" % [id, o["inst"]])
			for key in ["talk", "trigger"]:
				if o.has(key) and typeof(o[key]) == TYPE_STRING and not _is_text(String(o[key])) and not PSStory.scripts().has(String(o[key])):
					bad.append("%s: Skript %s" % [id, o[key]])
		for kind: String in d.get("enc", {}):
			for e: Array in d["enc"][kind]:
				if not PSSpecies.SPECIES.has(String(e[0])) or int(e[1]) > int(e[2]):
					bad.append("%s: Begegnung %s" % [id, e[0]])
		if d.has("escape") and not PSMaps.has_map(String(d["escape"][0])):
			bad.append("%s: Ausgang" % id)
		var map := PSMap.new()
		map.load_def(id, d, game.state_for(id))
		for p: Vector2i in map.warps:
			var wo: Dictionary = map.warps[p]
			var t = wo["warp"]
			if typeof(t) == TYPE_STRING:
				continue
			var ta: Array = t
			if not PSMaps.has_map(String(ta[0])):
				bad.append("%s: Warp nach %s" % [id, ta[0]])
				continue
			var tm := PSMap.new()
			tm.load_def(String(ta[0]), PSMaps.get_map(String(ta[0])), game.state_for(String(ta[0])))
			var tp := Vector2i(int(ta[1]), int(ta[2]))
			if not tm.inside(tp.x, tp.y) or tm.solid[tp.y * tm.w + tp.x] == 1:
				bad.append("%s → %s %s: Ziel blockiert" % [id, ta[0], tp])
			elif tm.warps.has(tp):
				bad.append("%s → %s %s: Ziel liegt auf einem Warp" % [id, ta[0], tp])
		for dir: String in d.get("edges", {}):
			var e2: Array = d["edges"][dir]
			if not PSMaps.has_map(String(e2[0])):
				bad.append("%s: Kante nach %s" % [id, e2[0]])
				continue
			var back: Array = PSMaps.get_map(String(e2[0])).get("edges", {}).get(PSWorld.OPP[dir], [])
			if back.is_empty() or String(back[0]) != id or int(back[1]) != -int(e2[1]):
				bad.append("%s %s: Rückkante fehlt oder passt nicht" % [id, dir])
			bad.append_array(_edge_problems(id, map, dir, e2, game))
	check(bad.is_empty(), "alle Karten stimmig (Zeichen, Bilder, Figuren, Warps, Kanten) %s" % str(bad))


func _is_text(s: String) -> bool:
	return s.contains(" ")


## Jedes offene Randfeld muss auf der Nachbarkarte auf einem begehbaren Feld landen
func _edge_problems(id: String, map: PSMap, dir: String, e: Array, game: PSGame) -> Array:
	var out: Array = []
	var tm := PSMap.new()
	tm.load_def(String(e[0]), PSMaps.get_map(String(e[0])), game.state_for(String(e[0])))
	var off := int(e[1])
	var n := map.w if dir in ["n", "s"] else map.h
	for i in n:
		var p: Vector2i = {"n": Vector2i(i, 0), "s": Vector2i(i, map.h - 1), "w": Vector2i(0, i), "e": Vector2i(map.w - 1, i)}[dir]
		if map.solid[p.y * map.w + p.x] == 1 or map.info(p.x, p.y).get("water", false):
			continue
		var t: Vector2i = {"n": Vector2i(i + off, tm.h - 1), "s": Vector2i(i + off, 0), "w": Vector2i(tm.w - 1, i + off), "e": Vector2i(0, i + off)}[dir]
		if not tm.inside(t.x, t.y) or tm.solid[t.y * tm.w + t.x] == 1:
			out.append("%s %s %s → %s %s blockiert" % [id, dir, p, e[0], t])
	return out


# --- Skripte -------------------------------------------------------------------------------------------------------

const COMMANDS := ["say", "ask", "if", "flag", "unflag", "give", "take", "money", "mon", "battle", "rival", "wild", "heal",
	"walk", "face", "emote", "warp", "sound", "music", "wait", "power", "fragment", "refresh", "end", "shake", "call",
	"heal_spot", "heal_spot_here", "ret", "fade_out", "fade_in", "clock", "flash", "starter", "name", "shop", "pc", "rest",
	"fossil", "credits", "chronik"]


func _test_scripts() -> void:
	print("Skripte")
	var bad: Array = []
	var all := PSStory.scripts()
	for k: String in all:
		_check_cmds(all[k], k, bad)
	for k: String in PSStory.instances():
		for n: Dictionary in PSStory.instances()[k].get("npcs", []):
			if typeof(n.get("talk")) == TYPE_ARRAY:
				_check_cmds(n["talk"], k, bad)
			if not PSArtChars.CHARS.has(String(n.get("npc", ""))):
				bad.append("%s: Figur %s" % [k, n.get("npc")])
		var sh := String(PSStory.instances()[k].get("shop", ""))
		if sh != "" and not PSStory.SHOPS.has(sh):
			bad.append("%s: Laden %s" % [k, sh])
	for id: String in _all_maps():
		for c: String in PSMaps.get_map(id).get("legend", {}):
			var o: Dictionary = PSMaps.get_map(id)["legend"][c]
			if typeof(o.get("talk")) == TYPE_ARRAY:
				_check_cmds(o["talk"], id, bad)
		for e: Dictionary in PSMaps.get_map(id).get("enter", []):
			if not all.has(String(e["script"])):
				bad.append("%s: Eintrittsskript %s" % [id, e["script"]])
		if PSMaps.get_map(id).has("glyph_done") and not all.has(String(PSMaps.get_map(id)["glyph_done"])):
			bad.append(id + ": glyph_done")
	check(bad.is_empty(), "alle %d Skripte nutzen bekannte Befehle und Verweise %s" % [all.size(), str(bad)])
	bad.clear()
	for tid: String in PSStory.trainers():
		var td: Dictionary = PSStory.trainers()[tid]
		var team := PSStory.trainer_team(tid, "moosruessel")
		if team.is_empty() or team.size() > 6:
			bad.append(tid + ": Teamgröße")
		for e: Array in team:
			if not PSSpecies.SPECIES.has(String(e[0])) or int(e[1]) < 1 or int(e[1]) > 100:
				bad.append("%s: %s" % [tid, e[0]])
		if td.has("sprite") and not PSArtChars.CHARS.has(String(td["sprite"])):
			bad.append("%s: Figur" % tid)
	check(bad.is_empty(), "alle %d Trainer haben gültige Teams %s" % [PSStory.trainers().size(), str(bad)])
	# Jeder Trainer steht irgendwo oder wird von einem Skript gerufen
	var used := {}
	for id: String in _all_maps():
		for c: String in PSMaps.get_map(id).get("legend", {}):
			var o: Dictionary = PSMaps.get_map(id)["legend"][c]
			if o.has("trainer"):
				used[String(o["trainer"])] = true
	for k: String in all:
		_collect_battles(all[k], used)
	var unused: Array = []
	for tid: String in PSStory.trainers():
		if not used.has(tid):
			unused.append(tid)
	check(unused.is_empty(), "jeder Trainer kommt im Spiel vor %s" % str(unused))
	# Acht Tafelstücke, sechs Feldkräfte
	var frags := {}
	var powers := {}
	for k: String in all:
		_collect(all[k], "fragment", frags)
		_collect(all[k], "power", powers)
	check(frags.size() == 8, "alle acht Tafelstücke werden vergeben (%d)" % frags.size())
	check(powers.size() == PSGame.FIELD_POWERS.size(), "alle Feldkräfte werden vergeben (%d)" % powers.size())


func _check_cmds(cmds: Variant, where: String, bad: Array) -> void:
	if typeof(cmds) == TYPE_STRING:
		if not _is_text(String(cmds)) and not PSStory.scripts().has(String(cmds)):
			bad.append("%s: %s" % [where, cmds])
		return
	for c: Array in cmds:
		var op := String(c[0])
		if not op in COMMANDS:
			bad.append("%s: Befehl %s" % [where, op])
			continue
		match op:
			"if":
				_check_cmds(c[2], where, bad)
				if c.size() > 3:
					_check_cmds(c[3], where, bad)
			"call":
				if not PSStory.scripts().has(String(c[1])):
					bad.append("%s: call %s" % [where, c[1]])
			"give", "take":
				if not PSItems.ITEMS.has(String(c[1])):
					bad.append("%s: Gegenstand %s" % [where, c[1]])
			"mon", "wild":
				if not PSSpecies.SPECIES.has(String(c[1])):
					bad.append("%s: Wesen %s" % [where, c[1]])
			"battle":
				if not PSStory.trainers().has(String(c[1])):
					bad.append("%s: Trainer %s" % [where, c[1]])
			"rival":
				if not PSStory.trainers().has("rivale_%d" % int(c[1])):
					bad.append("%s: Rivale %s" % [where, c[1]])
			"warp":
				if not PSMaps.has_map(String(c[1])):
					bad.append("%s: Karte %s" % [where, c[1]])
			"power":
				if not String(c[1]) in PSGame.FIELD_POWERS:
					bad.append("%s: Kraft %s" % [where, c[1]])
			"ask":
				if c.size() > 2 and (c[2] as Array).size() > 4:
					bad.append("%s: zu viele Antworten" % where)


func _collect_battles(cmds: Variant, used: Dictionary) -> void:
	if typeof(cmds) != TYPE_ARRAY:
		return
	for c: Array in cmds:
		if String(c[0]) == "battle":
			used[String(c[1])] = true
		elif String(c[0]) == "rival":
			used["rivale_%d" % int(c[1])] = true
		elif String(c[0]) == "if":
			_collect_battles(c[2], used)
			if c.size() > 3:
				_collect_battles(c[3], used)


func _collect(cmds: Variant, op: String, out: Dictionary) -> void:
	if typeof(cmds) != TYPE_ARRAY:
		return
	for c: Array in cmds:
		if String(c[0]) == op:
			out[str(c[1])] = true
		elif String(c[0]) == "if":
			_collect(c[2], op, out)
			if c.size() > 3:
				_collect(c[3], op, out)


# --- Fortschritt: welche Gebiete mit welchen Kräften erreichbar sind ------------------------------------------------

func _reach(powers: Array, flags: Dictionary) -> Dictionary:
	var game := PSGame.new()
	game.powers.assign(powers.duplicate())
	for f: String in flags:
		game.set_flag(f)
	var seen_maps := {}
	var visited := {}
	var queue: Array = [["kieselbach", Vector2i(5, 9)]]
	var maps := {}
	while not queue.is_empty():
		var it: Array = queue.pop_front()
		var mid := String(it[0])
		var start: Vector2i = it[1]
		var key := "%s:%d:%d" % [mid, start.x, start.y]
		if visited.has(key):
			continue
		visited[key] = true
		seen_maps[mid] = true
		if not maps.has(mid):
			var m := PSMap.new()
			m.load_def(mid, PSMaps.get_map(mid), game.state_for(mid))
			maps[mid] = m
		var map: PSMap = maps[mid]
		for p: Vector2i in _flood(map, start, game):
			if map.warps.has(p) and p != start:
				var t = map.warps[p]["warp"]
				if typeof(t) == TYPE_ARRAY:
					queue.append([String(t[0]), Vector2i(int(t[1]), int(t[2]))])
				continue
			for dir: String in map.def.get("edges", {}):
				var at_edge: bool = (dir == "n" and p.y == 0) or (dir == "s" and p.y == map.h - 1) or (dir == "w" and p.x == 0) or (dir == "e" and p.x == map.w - 1)
				if not at_edge:
					continue
				var e: Array = map.def["edges"][dir]
				var sz := _map_size(String(e[0]))
				var off := int(e[1])
				var t2: Vector2i = {"n": Vector2i(p.x + off, sz.y - 1), "s": Vector2i(p.x + off, 0), "w": Vector2i(sz.x - 1, p.y + off), "e": Vector2i(0, p.y + off)}[dir]
				queue.append([String(e[0]), t2])
	return seen_maps


## Begehbare Felder von start aus (Wasser nur mit Schwimmen, Kanten nur nach unten, Eis rutscht, Auslöser
## mit Zurückschicken gelten als Wand)
func _flood(map: PSMap, start: Vector2i, game: PSGame) -> Array:
	var seen := {start: true}
	var out: Array = [start]
	var i := 0
	var blockers := {}
	for o in map.objects:
		if o.has("trigger") and String(o["trigger"]) == "grotte_dunkel" and game.check(String(o.get("cond", "")), map.outdoors):
			blockers[Vector2i(int(o["x"]), int(o["y"]))] = true
	while i < out.size():
		var p: Vector2i = out[i]
		i += 1
		if map.warps.has(p) and p != start:
			continue
		for dir: String in PSWorld.DIRV:
			var d: Vector2i = PSWorld.DIRV[dir]
			var q: Vector2i = p + d
			if not map.inside(q.x, q.y):
				continue
			var c := map.ch(q.x, q.y)
			if c == "v":
				if dir == "s" and _ok(map, q + d, game):
					q = q + d
				else:
					continue
			elif not _ok(map, q, game) or blockers.has(q):
				continue
			elif c == "O" and not _ok(map, q + d, game):
				continue
			while map.ch(q.x, q.y) == "I" and map.inside(q.x + d.x, q.y + d.y) and _ok(map, q + d, game):
				q = q + d
			if not seen.has(q):
				seen[q] = true
				out.append(q)
	return out


func _ok(map: PSMap, p: Vector2i, game: PSGame) -> bool:
	if not map.inside(p.x, p.y):
		return false
	var c := map.ch(p.x, p.y)
	var inf := map.info(p.x, p.y)
	match c:
		"X":
			return game.powers.has("zerschlagen")
		"D":
			return game.powers.has("graben")
		"O":
			return game.powers.has("stemmen")
		"H":
			return game.powers.has("klettern")
	if map.solid[p.y * map.w + p.x] == 1:
		return false
	for o in map.objects:
		if int(o["x"]) == p.x and int(o["y"]) == p.y and o.has("item") and not o.get("hidden", false):
			return false
	if inf.get("water", false):
		return game.powers.has("schwimmen")
	return true


func _test_progress() -> void:
	print("Fortschritt")
	var expect := [
		[[], ["kieselbach", "route1", "torfmoor", "huenengrab_2", "daemmerwald"], ["moorpfad", "leuchtgrotte_1", "kuestenweg"]],
		[["zerschlagen"], ["moorpfad", "steinkreis"], ["leuchtgrotte_1", "kuestenweg"]],
		[["zerschlagen", "leuchten"], ["leuchtgrotte_2"], ["kuestenweg", "muschelhafen"]],
		[["zerschlagen", "leuchten", "schwimmen"], ["kuestenweg", "muschelhafen", "brandung_2"], ["feuerberg", "gratheim"]],
		[["zerschlagen", "leuchten", "schwimmen", "stemmen"], ["feuerberg", "feuerberg_1"], ["gratheim", "firnpfad"]],
		[["zerschlagen", "leuchten", "schwimmen", "stemmen", "klettern"], ["gratheim", "firnpfad", "gletscher_2", "sternwarte"], []],
	]
	for e: Array in expect:
		var r := _reach(e[0], {})
		var miss: Array = []
		var extra: Array = []
		for m: String in e[1]:
			if not r.has(m):
				miss.append(m)
		for m: String in e[2]:
			if r.has(m):
				extra.append(m)
		check(miss.is_empty() and extra.is_empty(), "mit %s: erreichbar %s, gesperrt %s %s %s" % [str(e[0]), str(e[1]), str(e[2]), str(miss), str(extra)])
	# Glutkammern: mit gefüllter Lava ist das Herz des Berges erreichbar
	var game := PSGame.new()
	game.powers.assign(PSGame.FIELD_POWERS.duplicate())
	game.clear_cell("feuerberg_1", 8, 12)
	game.clear_cell("feuerberg_1", 12, 6)
	var fm := PSMap.new()
	fm.load_def("feuerberg_1", PSMaps.get_map("feuerberg_1"), game.state_for("feuerberg_1"))
	var fl := _flood(fm, Vector2i(12, 20), game)
	check(fl.has(Vector2i(20, 2)), "Glutkammern: Treppe nach zwei gefüllten Lavafeldern erreichbar")
	game = PSGame.new()
	game.powers.assign(PSGame.FIELD_POWERS.duplicate())
	fm = PSMap.new()
	fm.load_def("feuerberg_1", PSMaps.get_map("feuerberg_1"), game.state_for("feuerberg_1"))
	check(not _flood(fm, Vector2i(12, 20), game).has(Vector2i(20, 2)), "Glutkammern: ohne Steine in der Lava kein Weg")
	# Gletscher: Treppe über das Eis erreichbar
	var gm := PSMap.new()
	gm.load_def("gletscher_1", PSMaps.get_map("gletscher_1"), game.state_for("gletscher_1"))
	var gl := _flood(gm, Vector2i(13, 20), game)
	check(gl.has(Vector2i(11, 2)), "Gletscherhöhle: Treppe über das Eis erreichbar")
	check(gl.has(Vector2i(19, 4)) or gl.has(Vector2i(19, 2)), "Gletscherhöhle: Geweih erreichbar")
	# Tiefe: Halle nur mit allen Kräften
	var tm := PSMap.new()
	tm.load_def("tiefe_1", PSMaps.get_map("tiefe_1"), game.state_for("tiefe_1"))
	check(_flood(tm, Vector2i(14, 2), game).has(Vector2i(24, 19)), "Tiefe: Treppe zu Uras Halle mit allen Kräften erreichbar")
	var g2 := PSGame.new()
	g2.powers.assign(["zerschlagen", "leuchten", "schwimmen", "stemmen", "klettern"])
	tm = PSMap.new()
	tm.load_def("tiefe_1", PSMaps.get_map("tiefe_1"), g2.state_for("tiefe_1"))
	check(not _flood(tm, Vector2i(14, 2), g2).has(Vector2i(24, 19)), "Tiefe: ohne Graben kein Weg zur Halle")


# --- Kampf ---------------------------------------------------------------------------------------------------------

func _battle(a: PSMon, b: PSMon, kind: String = "wild", ph: String = "tag", outdoors: bool = true) -> PSBattle:
	var bt := PSBattle.new()
	bt.rng.seed = 7
	bt.setup([a], [b], kind, {"phase": ph, "outdoors": outdoors, "inv": {"fangstein": 10, "heilkraut": 3}})
	bt.start()
	return bt


func _test_battle() -> void:
	print("Kampf")
	var r := RandomNumberGenerator.new()
	r.seed = 3
	check(is_equal_approx(PSDefs.eff_types("Flut", ["Glut"]), 2.0), "Flut ist gegen Glut sehr effektiv")
	check(is_equal_approx(PSDefs.eff_types("Glut", ["Flut"]), 0.5), "Glut ist gegen Flut schwach")
	var fire := PSMon.create("glimmigel", 20, r)
	var water := PSMon.create("bibbel", 20, r)
	var bt := _battle(fire, water)
	var mv_fire := PSMoves.get_move("funkenflug")
	var dmg_fire := bt.calc_damage(0, mv_fire, false, 1.0)
	var bt2 := _battle(water, fire)
	var dmg_water := bt2.calc_damage(0, PSMoves.get_move("wasserstrahl"), false, 1.0)
	check(dmg_water > dmg_fire, "Typvorteil wirkt im Schaden (%d gegen %d)" % [dmg_water, dmg_fire])
	check(bt.calc_damage(0, mv_fire, true, 1.0) > dmg_fire, "Volltreffer macht mehr Schaden")
	# Rhythmus: Igel (nacht) nachts stark, bei Tag schwach, unter Tage neutral
	var night := _battle(PSMon.create("glimmigel", 20, r), PSMon.create("murmli", 20, r), "wild", "nacht")
	var day := _battle(PSMon.create("glimmigel", 20, r), PSMon.create("murmli", 20, r), "wild", "tag")
	var cave := _battle(PSMon.create("glimmigel", 20, r), PSMon.create("murmli", 20, r), "wild", "unter", false)
	check(night.rhythm_mode(0) == "gut" and day.rhythm_mode(0) == "schlecht" and cave.rhythm_mode(0) == "", "Rhythmus: nachts gut, tags schlecht, unter Tage neutral")
	check(night.eff_stat(0, "kraft") > cave.eff_stat(0, "kraft") and cave.eff_stat(0, "kraft") > day.eff_stat(0, "kraft"), "Rhythmus ändert die Kraft")
	var dawn := _battle(PSMon.create("glimmigel", 20, r), PSMon.create("murmli", 20, r), "wild", "morgen")
	check(dawn.rhythm_mode(0) == "", "Dämmerung ist neutral")
	# Fangen
	var wild := PSMon.create("murmli", 5, r)
	var bc := _battle(PSMon.create("glimmigel", 10, r), wild)
	var full := bc.catch_chance("fangstein")
	wild.hp = 1
	var low := bc.catch_chance("fangstein")
	wild.status = "schlaf"
	var sleep := bc.catch_chance("fangstein")
	check(full < low and low < sleep, "Fangchance steigt mit Schwäche und Schlaf (%.2f < %.2f < %.2f)" % [full, low, sleep])
	check(bc.catch_chance("meisterstein") >= 1.0, "Meisterstein fängt sicher")
	var bnight := _battle(PSMon.create("glimmigel", 10, r), PSMon.create("murmli", 5, r), "wild", "nacht")
	var bday := _battle(PSMon.create("glimmigel", 10, r), PSMon.create("murmli", 5, r), "wild", "tag")
	check(bnight.catch_factor("nachtstein") > bday.catch_factor("nachtstein") and bday.catch_factor("sonnenstein") > bnight.catch_factor("sonnenstein"), "Nacht- und Sonnenstein wirken nur zu ihrer Zeit")
	var ghost := PSMon.create("irrlicht", 10, r)
	ghost.ancient = true
	var bg := _battle(PSMon.create("glimmigel", 10, r), ghost, "guardian")
	check(not bg.can_catch(), "Urzeit-Wesen der Wächter lassen sich nicht bannen")
	# Ein ganzer Kampf bis zum Ende
	var strong := PSMon.create("glimmigel", 30, r)
	var weak := PSMon.create("murmli", 3, r)
	var bw := _battle(strong, weak)
	var exp0 := strong.exp
	var guard := 0
	while not bw.over and guard < 30:
		bw.act({"type": "move", "slot": 0})
		guard += 1
	check(bw.over and bw.result == "win", "starkes Wesen gewinnt gegen schwaches")
	check(strong.exp > exp0, "Sieg bringt Erfahrung")
	# Fliehen gegen Wächter unmöglich
	var bf := _battle(PSMon.create("glimmigel", 10, r), PSMon.create("murmli", 10, r), "guardian")
	bf.act({"type": "run"})
	check(not bf.over, "aus Wächterkämpfen gibt es keine Flucht")
	# Stufenaufstieg und Entwicklung
	var m := PSMon.create("glimmigel", 15, r)
	m.gain_exp(PSDefs.exp_for(16, String(m.data()["exp"])) - m.exp + 1)
	check(m.level == 16 and m.evolution_target("tag") == "glutigel", "Glimmigel entwickelt sich ab Stufe 16")
	m.evolve("glutigel")
	check(m.sp == "glutigel" and m.hp <= m.max_hp(), "Entwicklung ändert die Art")
	var rp := PSMon.create("raupel", 12, r)
	check(rp.evolution_target("tag") == "" and rp.evolution_target("nacht") == "mottlicht", "Raupel entwickelt sich nur nachts")
	# Rivale wählt das Startwesen mit Typvorteil
	var t1 := PSStory.trainer_team("rivale_2", "moosruessel")
	var t2 := PSStory.trainer_team("rivale_6", "bibbel")
	check(String(t1[t1.size() - 1][0]) == "glimmigel" and String(t2[t2.size() - 1][0]) == "dammbiber" or String(t2[t2.size() - 1][0]) == "urwaldmammut", "Rivale nimmt das passende Startwesen und entwickelt es")


# --- Uhr ------------------------------------------------------------------------------------------------------------

func _test_clock() -> void:
	print("Uhr")
	var g := PSGame.new()
	g.minute = 0
	g.advance_clock(PSDefs.REAL_SECONDS_PER_DAY)
	check(g.minute == 0, "ein Spieltag dauert 20 echte Minuten")
	g.minute = 6 * 60
	check(PSDefs.phase(g.minute) == "morgen" and PSDefs.phase(12 * 60) == "tag" and PSDefs.phase(20 * 60) == "abend" and PSDefs.phase(23 * 60) == "nacht" and PSDefs.phase(3 * 60) == "nacht", "Tageszeiten: Morgen, Tag, Abend, Nacht")
	check(g.phase_for(false) == "unter", "unter Tage gibt es keine Tageszeit")
	g.minute = 23 * 60
	check(g.check("nacht", true) and not g.check("nacht", false), "Bedingung „nacht“ nur unter freiem Himmel")
	check(PSDefs.clock_text(13 * 60 + 5) == "13:05", "Uhrzeit wird richtig angezeigt")


# --- Spielstand -----------------------------------------------------------------------------------------------------

func _test_save() -> void:
	print("Spielstand")
	var g := PSGame.new()
	g.player_name = "Testa"
	g.rival_name = "Lasse"
	g.map_id = "torfmoor"
	g.pos = Vector2i(14, 10)
	g.minute = 777
	g.money = 1234
	g.team.append(PSMon.create("bibbel", 12))
	g.add_item("fangstein", 7)
	g.powers.assign(["zerschlagen", "leuchten"])
	g.fragments.assign([1, 2])
	g.set_flag("tr_r1_jan")
	g.clear_cell("torfmoor", 14, 2)
	g.extra["zukunft"] = {"x": 1}
	check(PSSave.save_game(1, g), "Spielstand wird geschrieben")
	var r := PSSave.load_game(1)
	var h: PSGame = r.get("game")
	check(r["ok"] and h.player_name == "Testa" and h.map_id == "torfmoor" and h.pos == Vector2i(14, 10) and h.minute == 777 and h.money == 1234,
		"Ort, Zeit und Geld überstehen Speichern und Laden")
	check(h.team.size() == 1 and h.team[0].sp == "bibbel" and h.count("fangstein") == 7 and h.powers.size() == 2 and h.fragments == [1, 2] and h.flag("tr_r1_jan") and h.cell_cleared("torfmoor", 14, 2),
		"Team, Beutel, Kräfte, Tafelstücke, Merker und geöffnete Felder bleiben erhalten")
	check(h.extra.has("zukunft"), "unbekannte Felder aus neueren Versionen bleiben erhalten")
	var f := FileAccess.open(PSSave.slot_path(2), FileAccess.WRITE)
	f.store_string("{kaputt")
	f.close()
	var r2 := PSSave.load_game(2)
	check(not r2["ok"] and r2["kaputt"], "kaputte Datei wird erkannt und beiseitegelegt")
	check(FileAccess.file_exists(PSSave.slot_path(2) + ".kaputt"), "vom kaputten Stand bleibt eine Kopie zur Rettung")
	var big := FileAccess.open(PSSave.slot_path(3), FileAccess.WRITE)
	big.store_string(JSON.stringify({"version": 99, "spiel": g.to_dict(), "neu_oben": true}))
	big.close()
	var r3 := PSSave.load_game(3)
	check(r3["ok"] and r3["version"] == 99, "Spielstand aus neuerer Version lädt")


# --- Ereignisse mit echter Welt --------------------------------------------------------------------------------------

class FakeHost:
	extends Node
	var calls: Array = []
	var events: PSEvents

	func event_battle(tid: String, _n: Dictionary) -> void:
		calls.append("battle:" + tid)
		events.game.set_flag("tr_" + tid)
		events.resume()

	func event_wild(sp: String, _l: int, _k: String) -> void:
		calls.append("wild:" + sp)
		events.game.set_flag("kampf_%s_caught" % sp)
		events.resume()

	func event_warp(m: String, x: int, y: int, d: String) -> void:
		calls.append("warp:" + m)
		events.world.enter(m, x, y, d)
		events.resume()

	func event_menu(op: String, _a: Array) -> void:
		calls.append("menu:" + op)
		events.resume()

	func event_fragment(n: int) -> void:
		calls.append("fragment:%d" % n)
		events.resume()

	func event_fade(_o: bool) -> void:
		events.resume()

	func event_heal_flash() -> void:
		events.resume()

	func event_shake() -> void:
		pass

	func set_music(_id: String) -> void:
		pass


class FakeDialog:
	extends PSDialog
	var lines: Array = []

	var answers: Array = []

	func say(text: String, who: String = "", opts: Array = []) -> void:
		lines.append(text)
		active = false
		result = 0
		if not opts.is_empty() and not answers.is_empty():
			result = int(answers.pop_front())

	func close() -> void:
		active = false


var _to_free: Array = []


func _run_script(name: String, g: PSGame, map: String, pos: Vector2i, answers: Array = []) -> FakeHost:
	var w := PSWorld.new()
	w.setup(g)
	w.enter(map, pos.x, pos.y, "n")
	var ev := PSEvents.new()
	var host := FakeHost.new()
	host.events = ev
	var dlg := FakeDialog.new()
	dlg.answers = answers.duplicate()
	ev.setup(host, g, w, dlg)
	ev.run(name)
	for i in 3000:
		if not ev.running:
			break
		if ev.waiting == "walk":
			w.player_path = ""
			for n in w.npcs:
				n["path"] = ""
				n["moving"] = false
			w.moving = false
		ev.update(0.1)
	_to_free.append(host)
	_to_free.append(dlg)
	return host


func _test_events() -> void:
	print("Ereignisse")
	var g := PSGame.new()
	g.team.append(PSMon.create("glimmigel", 30))
	g.set_flag("tr_asa")
	var h := _run_script("altar_1", g, "huenengrab_2", Vector2i(9, 3))
	check(g.fragments.has(1) and g.powers.has("zerschlagen") and h.calls.has("fragment:1"), "Altar 1 gibt Tafelstück und Zerschlagen")
	var h2 := _run_script("altar_1", g, "huenengrab_2", Vector2i(9, 3))
	check(not h2.calls.has("fragment:1"), "leerer Altar gibt nichts doppelt")
	var g2 := PSGame.new()
	g2.team.append(PSMon.create("glimmigel", 30))
	var h3 := _run_script("asa", g2, "huenengrab_2", Vector2i(9, 6))
	check(h3.calls.has("battle:asa") and g2.flag("tr_asa"), "Asa fordert zum Kampf")
	# Steinkreis: richtige Reihenfolge öffnet den Kreis
	var g3 := PSGame.new()
	for fl in ["sk_g1", "sk_g2", "sk_g3", "sk_g4"]:
		g3.set_flag(fl)
	g3.set_flag("sk_g5")
	g3.set_flag("kreis_geloest")
	_run_script("kreis_geloest", g3, "steinkreis", Vector2i(11, 13))
	check(g3.flag("kreis_offen"), "gelöster Steinkreis lässt Brin erscheinen")
	# Grube: mit sieben Stücken und Sieg über den Rivalen geht es hinab
	var g4 := PSGame.new()
	g4.team.append(PSMon.create("glimmigel", 50))
	g4.fragments.assign([1, 2, 3, 4, 5, 6, 7])
	var h4 := _run_script("grube", g4, "kieselbach", Vector2i(23, 16))
	check(h4.calls.has("battle:rivale_6") and g4.flag("tiefe_offen") and h4.calls.has("warp:tiefe_1"), "Grube öffnet sich nach sieben Stücken, Rivale, dann hinab")
	var g5 := PSGame.new()
	var h5 := _run_script("grube", g5, "kieselbach", Vector2i(23, 16))
	check(not h5.calls.has("warp:tiefe_1") and not g5.flag("tiefe_offen"), "ohne Stücke bleibt die Grube versiegelt")
	# Lithara und Abspann
	var g6 := PSGame.new()
	g6.team.append(PSMon.create("glimmigel", 50))
	g6.set_flag("lithara_da")
	var h6 := _run_script("lithara", g6, "tiefe_2", Vector2i(11, 8), [0])
	check(h6.calls.has("wild:lithara") and not g6.flag("lithara_da") and h6.calls.has("menu:credits") and g6.flag("ende_gesehen"), "Lithara: Kampf, Fang, Abspann")
	# Laden und Museum
	var shop: Dictionary = PSStory.instances()["mh_laden"]
	check(String(shop["shop"]) == "muschelhafen", "Laden in Muschelhafen hat sein Sortiment")
	var g7 := PSGame.new()
	var h7 := _run_script("marn", g7, "innen_museum", Vector2i(9, 6))
	check(h7.calls.has("menu:fossil") and g7.flag("marn_kennt"), "Direktorin Marn bietet die Fossil-Maschine an")
	for o: Node in _to_free:
		o.free()
	_to_free.clear()


# --- Rechenzeit -----------------------------------------------------------------------------------------------------

func _test_performance() -> void:
	print("Rechenzeit")
	var g := PSGame.new()
	g.powers.assign(["leuchten"])
	var worst := 0.0
	var worst_id := ""
	for id: String in _all_maps():
		var t0 := Time.get_ticks_usec()
		var m := PSMap.new()
		m.load_def(id, PSMaps.get_map(id), g.state_for(id))
		m.bake()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if ms > worst:
			worst = ms
			worst_id = id
	check(worst < 120.0, "Karte bauen: höchstens %.1f ms (%s), unter 120 ms" % [worst, worst_id])
	var t1 := Time.get_ticks_usec()
	for id: String in ["lithara", "urwaldmammut", "flintdrache", "glitzerspinne"]:
		PSArtMons.paint(id, 1.0)
		PSArtMons.paint(id, 0.5)
	var per := (Time.get_ticks_usec() - t1) / 4000.0
	check(per < 30.0, "Wesen zeichnen: %.1f ms je Wesen (Bild und Symbol), unter 30 ms" % per)
	var w := PSWorld.new()
	w.setup(g)
	w.enter("muschelhafen", 16, 10, "s")
	var t2 := Time.get_ticks_usec()
	for i in 900:
		w.tick(1.0 / 90.0, {"dir": ["n", "e", "s", "w"][(i / 60) % 4]})
		g.advance_clock(1.0 / 90.0)
	var tick_ms := (Time.get_ticks_usec() - t2) / 900000.0
	check(tick_ms < 1.0, "Oberwelt-Takt: %.3f ms je Bild, unter 1 ms" % tick_ms)
	var r := RandomNumberGenerator.new()
	var t3 := Time.get_ticks_usec()
	for i in 200:
		var bt := _battle(PSMon.create("magmaigel", 40, r), PSMon.create("dammbiber", 40, r))
		bt.act({"type": "move", "slot": i % 2})
	var turn_ms := (Time.get_ticks_usec() - t3) / 200000.0
	check(turn_ms < 5.0, "Kampfrunde berechnen: %.2f ms, unter 5 ms" % turn_ms)


# --- Echte Spielszene -----------------------------------------------------------------------------------------------

func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _tap(node: Node, action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _test_scene() -> void:
	print("Spielszene")
	var scene: PackedScene = load("res://games/pokestein/pokestein.tscn")
	check(scene != null, "Szene lädt")
	var node = scene.instantiate()
	node.auto_start = false
	root.add_child(node)
	await _frames(5)
	var g := PSGame.new()
	g.player_name = "Testa"
	g.map_id = "route1"
	g.pos = Vector2i(11, 20)
	g.facing = "n"
	g.set_flag("intro_done")
	g.set_flag("got_starter")
	g.team.append(PSMon.create("glimmigel", 30))
	g.add_item("fangstein", 5)
	node.start_direct(g, 1)
	await _frames(10)
	check(node.state == "world" and node.world.map.id == "route1", "Spiel startet auf Route 1")
	var w: PSWorld = node.world
	w.encounters_on = false
	node.test_inputs = {"dir": "n"}
	var y0 := w.pos.y
	for i in 120:
		await process_frame
		if w.pos.y <= y0 - 3:
			break
	node.test_inputs = {}
	await _frames(30)
	check(w.pos.y <= y0 - 3, "Steuerkreuz bewegt die Figur (%d → %d)" % [y0, w.pos.y])
	# Startmenü öffnen und schließen
	await _tap(node, "ps_menu")
	await _frames(10)
	check(node.menu_screen.visible, "Menütaste öffnet das Startmenü")
	await _tap(node, "sh_back")
	await _frames(10)
	check(not node.menu_screen.visible, "Zurück schließt das Startmenü")
	# Wilder Kampf mit echten Tasten bis zum Ende
	node._wild_encounter("murmli", 3)
	var saw_battle := false
	for i in 900:
		await _frames(2)
		if node.state == "battle":
			saw_battle = true
			await _tap(node, "sh_accept")
		elif node.dialog.active:
			await _tap(node, "sh_accept")
		elif saw_battle and not node.busy and not node.events.running:
			break
	check(saw_battle and node.state == "world", "Kampf mit Tastendrücken bis zum Sieg und zurück in die Welt")
	check(g.team[0].exp > PSDefs.exp_for(30, String(g.team[0].data()["exp"])), "nach dem Kampf hat das Wesen Erfahrung bekommen")
	check(PSSave.exists(1), "nach dem Kampf wurde automatisch gespeichert")
	node.queue_free()
	await _frames(5)


# --- Klänge ---------------------------------------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var missing := []
	var names := {}
	var dir := DirAccess.open("res://games/pokestein")
	var re := RegEx.new()
	re.compile("\"(ps_[a-z_0-9]+|music_pokestein_[a-z_]+)\"")
	for f in dir.get_files():
		if not f.ends_with(".gd"):
			continue
		var txt := FileAccess.get_file_as_string("res://games/pokestein/" + f)
		for m in re.search_all(txt):
			names[m.get_string(1)] = true
	for i in range(1, 7):
		names["ps_ruf_%d" % i] = true
	for id: String in _all_maps():
		names["music_pokestein_" + String(PSMaps.get_map(id).get("music", "route"))] = true
	for k in ["titel", "nacht", "kampf", "trainer", "waechter"]:
		names["music_pokestein_" + k] = true
	var alias := {"music_pokestein_labor": "music_pokestein_ort", "music_pokestein_laden": "music_pokestein_rast", "music_pokestein_rivale": "music_pokestein_trainer"}
	for k: String in names:
		if k in ["ps_menu", "ps_x"]:
			continue
		var real := String(alias.get(k, k))
		if not ResourceLoader.exists("res://audio/%s.wav" % real):
			missing.append(k)
	check(missing.is_empty(), "alle %d Klänge und Musikstücke vorhanden %s" % [names.size(), str(missing)])
