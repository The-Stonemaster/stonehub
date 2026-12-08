class_name PSWorld
extends RefCounted
## Oberwelt (reine Logik, fester Takt): Bewegung im Raster, Personen, Begegnungen, Sichtlinien der Trainer,
## Feldkräfte. Wünsche an das Spiel (Warp, Skript, Kampf, Klang, Hinweis) landen in `requests`.

const WALK := 0.21
const RUN := 0.115
const SWIM := 0.19
const SLIDE := 0.075
const JUMP := 0.34
const CLIMB := 0.26
const NPC_STEP := 0.26
const TURN_HOLD := 0.085
const DIRV := {"n": Vector2i(0, -1), "s": Vector2i(0, 1), "w": Vector2i(-1, 0), "e": Vector2i(1, 0)}
const OPP := {"n": "s", "s": "n", "w": "e", "e": "w"}
const CURRENT_DIRS := ["n", "e", "s", "w"]

var game: PSGame
var map: PSMap
var pos := Vector2i.ZERO
var dir := "s"
var moving := false
var mfrom := Vector2i.ZERO
var mto := Vector2i.ZERO
var mt := 0.0
var mdur := WALK
var mkind := "walk"
var step_parity := 0
var swimming := false
var npcs: Array[Dictionary] = []
var requests: Array[Dictionary] = []
var locked := false
var hold_time := 0.0
var bump_cool := 0.0
var barrier_red := true            ## rote Sperren oben, blaue unten (Kristallschalter tauscht)
var player_path := ""              ## Skript: Spieler läuft diesen Weg ("nnwe…")
var rng := RandomNumberGenerator.new()
var encounters_on := true
var last_bump_hint := ""
var map_changed := 0


func setup(g: PSGame) -> void:
	game = g
	rng.randomize()


# --- Karte betreten ----------------------------------------------------------------------------------

func enter(map_id: String, x: int, y: int, d: String = "") -> void:
	var def := PSMaps.get_map(map_id)
	map = PSMap.new()
	var ddef := def
	if game.interior_inst != "" and def.get("kind", "") == "inside":
		ddef = def.duplicate(true)
		var inst: Dictionary = PSStory.instances().get(game.interior_inst, {})
		var legend: Dictionary = ddef.get("legend", {}).duplicate(true)
		var rows: Array = (ddef["rows"] as Array).duplicate()
		var extra_objs: Array = inst.get("npcs", [])
		var k := 0
		for o: Dictionary in extra_objs:
			var key := String(char(0x2460 + k))
			k += 1
			var od := o.duplicate(true)
			od["u"] = String(rows[int(od["y"])])[int(od["x"])]
			legend[key] = od
			var row: String = rows[int(od["y"])]
			rows[int(od["y"])] = row.substr(0, int(od["x"])) + key + row.substr(int(od["x"]) + 1)
		ddef["legend"] = legend
		ddef["rows"] = rows
	map.load_def(map_id, ddef, game.state_for(map_id))
	map.bake()
	game.map_id = map_id
	pos = Vector2i(x, y)
	if d != "":
		dir = d
	moving = false
	swimming = map.info(x, y).get("water", false)
	barrier_red = true
	player_path = ""
	_build_npcs()
	map_changed += 1


func _build_npcs() -> void:
	npcs.clear()
	for o in map.objects:
		if not o.has("npc"):
			continue
		var n := {"obj": o, "x": int(o["x"]), "y": int(o["y"]), "home": Vector2i(int(o["x"]), int(o["y"])),
			"dir": String(o.get("dir", "s")), "moving": false, "from": Vector2i.ZERO, "to": Vector2i.ZERO, "t": 0.0,
			"path": "", "timer": rng.randf_range(1.0, 3.0), "visible": true, "emote": 0.0, "id": String(o.get("id", ""))}
		npcs.append(n)
	refresh_visibility()


## Sichtbarkeit nach Flags und Tageszeit neu bestimmen
func refresh_visibility() -> void:
	for n in npcs:
		var o: Dictionary = n["obj"]
		var vis := game.check(String(o.get("show", "")), map.outdoors)
		if o.has("hide") and game.check(String(o["hide"]), map.outdoors):
			vis = false
		n["visible"] = vis


func npc_by_id(id: String) -> Dictionary:
	for n in npcs:
		if n["id"] == id:
			return n
	return {}


func npc_at(x: int, y: int) -> Dictionary:
	for n in npcs:
		if not n["visible"]:
			continue
		if (int(n["x"]) == x and int(n["y"]) == y) or (n["moving"] and n["to"] == Vector2i(x, y)):
			return n
	return {}


func object_at(x: int, y: int) -> Dictionary:
	for o in map.objects:
		if o.has("npc"):
			continue
		var ox := int(o["x"])
		var oy := int(o["y"])
		var fw := int(o.get("fw", 1))
		var fh := int(o.get("fh", 1))
		if x >= ox and x < ox + fw and y <= oy and y > oy - fh:
			if o.has("item") and game.flag(item_flag(o)):
				continue
			if o.has("show") and not game.check(String(o["show"]), map.outdoors):
				continue
			return o
	return {}


func item_flag(o: Dictionary) -> String:
	return String(o.get("flag", "item:%s:%d:%d" % [map.id, int(o["x"]), int(o["y"])]))


# --- Begehbarkeit -------------------------------------------------------------------------------------------

func barrier_up(o: Dictionary) -> bool:
	var red := String(o["sperre"]) == "rot"
	return red == barrier_red


func passable(x: int, y: int, for_player: bool = true) -> bool:
	if not map.inside(x, y):
		return false
	if map.solid[y * map.w + x] == 1:
		return false
	var inf := map.info(x, y)
	if inf.get("water", false) and not (for_player and swimming):
		return false
	if not npc_at(x, y).is_empty():
		return false
	if for_player and Vector2i(x, y) == pos and not moving:
		return false
	for o in map.objects:
		if int(o["x"]) == x and int(o["y"]) == y:
			if o.has("sperre") and barrier_up(o):
				return false
			if o.has("item") and not game.flag(item_flag(o)) and not o.get("hidden", false):
				return false
			if o.has("solid_if") and game.check(String(o["solid_if"]), map.outdoors):
				return false
	return true


# --- Takt ------------------------------------------------------------------------------------------------------

## input: {"dir": "n"/"s"/"w"/"e"/"", "run": bool, "a": bool}
func tick(dt: float, input: Dictionary) -> void:
	bump_cool = maxf(0.0, bump_cool - dt)
	_tick_npcs(dt)
	if moving:
		mt += dt / mdur
		if mt >= 1.0:
			mt = 1.0
			moving = false
			pos = mto
			_arrive()
		return
	if player_path != "":
		var d := player_path[0]
		player_path = player_path.substr(1)
		if DIRV.has(d):
			dir = d
			var tgt: Vector2i = pos + DIRV[d]
			_start_move(tgt, WALK, "walk")
		return
	if locked:
		return
	var d2 := String(input.get("dir", ""))
	if d2 == "":
		hold_time = 0.0
		if input.get("a", false):
			interact()
		return
	if d2 != dir and hold_time < TURN_HOLD and not swimming and mkind != "slide":
		dir = d2
		hold_time += dt
		return
	hold_time += dt
	dir = d2
	try_move(d2, bool(input.get("run", false)))


func try_move(d: String, run: bool = false) -> void:
	var tgt: Vector2i = pos + DIRV[d]
	if not map.inside(tgt.x, tgt.y):
		_try_edge(d)
		return
	var cur := map.info(pos.x, pos.y)
	var inf := map.info(tgt.x, tgt.y)
	var c := map.ch(tgt.x, tgt.y)
	# Kante: nach unten über die Kante springen
	if c == "v":
		if d == "s" and passable(tgt.x, tgt.y + 1):
			_start_move(tgt + Vector2i(0, 1), JUMP, "jump")
			requests.append({"t": "sound", "s": "ps_jump"})
		else:
			_bump("")
		return
	# Klettern
	if inf.get("climb", false) or cur.get("climb", false):
		if inf.get("climb", false):
			if not game.powers.has("klettern"):
				_bump("klettern")
				return
			if d == "n" or d == "s":
				_start_move(tgt, CLIMB, "climb")
				return
			_bump("")
			return
		if cur.get("climb", false) and (d == "w" or d == "e"):
			_bump("")
			return
	# Wasser
	if inf.get("water", false) and not swimming:
		if game.powers.has("schwimmen") and npc_at(tgt.x, tgt.y).is_empty():
			swimming = true
			requests.append({"t": "sound", "s": "ps_splash"})
			_start_move(tgt, SWIM, "swim")
		else:
			_bump("wasser")
		return
	# Schiebefels
	if c == "O":
		if not game.powers.has("stemmen"):
			_bump("stemmen")
			return
		var beyond: Vector2i = tgt + DIRV[d]
		var bc := map.ch(beyond.x, beyond.y)
		if bc == "L":
			map.set_ch(tgt.x, tgt.y, map.floor_char())
			map.set_ch(beyond.x, beyond.y, "a")
			game.clear_cell(map.id, beyond.x, beyond.y)
			map.bake()
			requests.append({"t": "sound", "s": "ps_lava"})
			requests.append({"t": "hint", "s": "Der Felsblock versinkt zischend in der Lava – ein Weg entsteht!"})
			return
		var can: bool = map.inside(beyond.x, beyond.y) and passable(beyond.x, beyond.y, false) and not map.info(beyond.x, beyond.y).get("water", false) and not map.warps.has(beyond) and map.ch(beyond.x, beyond.y) != "v"
		if can:
			map.set_ch(tgt.x, tgt.y, map.floor_char())
			map.set_ch(beyond.x, beyond.y, "O")
			requests.append({"t": "sound", "s": "ps_push"})
			_start_move(tgt, WALK * 1.4, "walk")
		else:
			_bump("")
		return
	if swimming and not inf.get("water", false):
		if passable(tgt.x, tgt.y, true):
			swimming = false
			_start_move(tgt, SWIM, "walk")
		else:
			_bump("")
		return
	if passable(tgt.x, tgt.y):
		var spd := SWIM if swimming else (RUN if run else WALK)
		_start_move(tgt, spd, "swim" if swimming else ("run" if run else "walk"))
	else:
		var hint := ""
		if c == "X":
			hint = "riss"
		elif c == "D":
			hint = "erde"
		_bump(hint)


func _try_edge(d: String) -> void:
	var edges: Dictionary = map.def.get("edges", {})
	if not edges.has(d):
		_bump("")
		return
	var e: Array = edges[d]
	var tdef := PSMaps.get_map(String(e[0]))
	var rows: Array = tdef["rows"]
	var th := rows.size()
	var tw := String(rows[0]).length()
	var off := int(e[1]) if e.size() > 1 else 0
	var t := Vector2i.ZERO
	match d:
		"n":
			t = Vector2i(pos.x + off, th - 1)
		"s":
			t = Vector2i(pos.x + off, 0)
		"w":
			t = Vector2i(tw - 1, pos.y + off)
		"e":
			t = Vector2i(0, pos.y + off)
	requests.append({"t": "warp", "map": String(e[0]), "x": t.x, "y": t.y, "dir": d, "edge": true})


func _bump(hint: String) -> void:
	if bump_cool <= 0.0:
		requests.append({"t": "sound", "s": "ps_bump"})
		bump_cool = 0.35
	if hint != "" and hint != last_bump_hint:
		last_bump_hint = hint
		requests.append({"t": "field_hint", "s": hint})


func _start_move(tgt: Vector2i, dur: float, kind: String) -> void:
	moving = true
	mfrom = pos
	mto = tgt
	mt = 0.0
	mdur = dur
	mkind = kind
	step_parity = 1 - step_parity
	last_bump_hint = ""


func _arrive() -> void:
	var inf := map.info(pos.x, pos.y)
	game.facing = dir
	game.pos = pos
	if mkind != "slide" and mkind != "current":
		game.steps += 1
		if game.repel > 0:
			game.repel -= 1
			if game.repel == 0:
				requests.append({"t": "hint", "s": "Der Duftrauch ist verflogen."})
	if map.warps.has(pos):
		var wo: Dictionary = map.warps[pos]
		requests.append({"t": "warp_obj", "obj": wo})
		return
	for o in map.objects:
		if o.has("trigger") and int(o["x"]) == pos.x and int(o["y"]) == pos.y:
			if o.has("once") and game.flag(String(o["once"])):
				continue
			if o.has("cond") and not game.check(String(o["cond"]), map.outdoors):
				continue
			requests.append({"t": "script", "script": o["trigger"], "obj": o})
			return
	# Weiterrutschen auf Eis / Strömung
	if inf.get("ice", false) and mkind != "jump":
		var nxt: Vector2i = pos + DIRV[dir]
		if map.inside(nxt.x, nxt.y) and passable(nxt.x, nxt.y) and map.ch(nxt.x, nxt.y) != "v":
			_start_move(nxt, SLIDE, "slide")
			return
	if inf.has("current") and swimming:
		var cd: String = CURRENT_DIRS[int(inf["current"])]
		var nxt2: Vector2i = pos + DIRV[cd]
		if map.inside(nxt2.x, nxt2.y) and (passable(nxt2.x, nxt2.y) or (map.info(nxt2.x, nxt2.y).get("water", false) and npc_at(nxt2.x, nxt2.y).is_empty())):
			dir = cd
			_start_move(nxt2, SLIDE * 1.6, "current")
			return
	if inf.get("climb", false):
		var nxt3: Vector2i = pos + DIRV[dir]
		if map.inside(nxt3.x, nxt3.y) and (map.info(nxt3.x, nxt3.y).get("climb", false) or passable(nxt3.x, nxt3.y)):
			_start_move(nxt3, CLIMB, "climb")
			return
	if check_trainers():
		return
	if mkind != "slide" and mkind != "current" and mkind != "climb":
		_roll_encounter(inf)


func _roll_encounter(inf: Dictionary) -> void:
	if not encounters_on or game.repel > 0:
		return
	var kind := String(inf.get("enc", ""))
	if swimming and inf.get("water", false):
		kind = "wasser"
	if kind == "" and not map.outdoors and map.def.has("enc") and (map.def["enc"] as Dictionary).has("hoehle") and map.ch(pos.x, pos.y) == "g":
		kind = "hoehle"
	if kind == "":
		return
	var enc: Dictionary = map.def.get("enc", {})
	if not enc.has(kind):
		return
	var rates: Dictionary = map.def.get("rate", {})
	var rate := float(rates.get(kind, 0.1 if kind == "gras" else 0.07))
	if rng.randf() >= rate:
		return
	var pick := pick_encounter(kind)
	if pick.is_empty():
		return
	requests.append({"t": "encounter", "sp": pick["sp"], "level": pick["level"]})


## Wesen aus der Begegnungsliste nach Tageszeit: [Art, min, max, Gewicht, Zeit ("", "tag", "nacht")]
func pick_encounter(kind: String) -> Dictionary:
	var list: Array = (map.def.get("enc", {}) as Dictionary).get(kind, [])
	var ph := game.phase_for(map.outdoors)
	var pool: Array = []
	var total := 0.0
	for e: Array in list:
		var z := String(e[4]) if e.size() > 4 else ""
		if z == "tag" and ph == "nacht":
			continue
		if z == "nacht" and (ph == "tag"):
			continue
		pool.append(e)
		total += float(e[3])
	if pool.is_empty():
		return {}
	var r := rng.randf() * total
	for e: Array in pool:
		r -= float(e[3])
		if r <= 0.0:
			return {"sp": String(e[0]), "level": rng.randi_range(int(e[1]), int(e[2]))}
	var last: Array = pool[pool.size() - 1]
	return {"sp": String(last[0]), "level": int(last[1])}


## Sieht ein Trainer den Spieler? Dann läuft er heran (Skript im Spiel).
func check_trainers() -> bool:
	for n in npcs:
		if not n["visible"] or n["moving"]:
			continue
		var o: Dictionary = n["obj"]
		if not o.has("trainer") or game.flag("tr_" + String(o["trainer"])):
			continue
		var d: Vector2i = DIRV[n["dir"]]
		var p := Vector2i(int(n["x"]), int(n["y"]))
		for k in int(o.get("sight", 4)):
			p += d
			if p == pos:
				requests.append({"t": "trainer", "npc": n})
				return true
			if not map.inside(p.x, p.y) or map.solid[p.y * map.w + p.x] == 1 or not npc_at(p.x, p.y).is_empty():
				break
			if map.info(p.x, p.y).get("water", false) and not swimming:
				break
	return false


# --- Ansprechen und Feldkräfte -----------------------------------------------------------------------------------

func front() -> Vector2i:
	return pos + DIRV[dir]


func interact() -> void:
	var f := front()
	var n := npc_at(f.x, f.y)
	if n.is_empty():
		var o0 := object_at(f.x, f.y)
		if o0.get("counter", false):
			var f2: Vector2i = f + DIRV[dir]
			n = npc_at(f2.x, f2.y)
	if not n.is_empty():
		if not n["moving"]:
			n["dir"] = OPP[dir]
		requests.append({"t": "talk", "npc": n})
		return
	var o := object_at(f.x, f.y)
	if not o.is_empty():
		requests.append({"t": "object", "obj": o})
		return
	var c := map.ch(f.x, f.y)
	match c:
		"X":
			requests.append({"t": "field", "power": "zerschlagen", "x": f.x, "y": f.y})
		"D":
			requests.append({"t": "field", "power": "graben", "x": f.x, "y": f.y})
		"O":
			requests.append({"t": "field_hint", "s": "stemmen"})
		"~":
			if not game.powers.has("schwimmen"):
				requests.append({"t": "field_hint", "s": "wasser"})
		"H":
			if not game.powers.has("klettern"):
				requests.append({"t": "field_hint", "s": "klettern"})


## Feld leeren (Fels zerschlagen, Erde gegraben)
func clear_field(x: int, y: int) -> void:
	game.clear_cell(map.id, x, y)
	map.set_ch(x, y, map.floor_char())


# --- Personen -----------------------------------------------------------------------------------------------------

func _tick_npcs(dt: float) -> void:
	for n in npcs:
		if n["emote"] > 0.0:
			n["emote"] = maxf(0.0, float(n["emote"]) - dt)
		if not n["visible"]:
			continue
		if n["moving"]:
			n["t"] = float(n["t"]) + dt / NPC_STEP
			if float(n["t"]) >= 1.0:
				n["moving"] = false
				n["x"] = (n["to"] as Vector2i).x
				n["y"] = (n["to"] as Vector2i).y
			continue
		var path := String(n["path"])
		if path != "":
			var d := path[0]
			n["path"] = path.substr(1)
			if DIRV.has(d):
				n["dir"] = d
				var tgt: Vector2i = Vector2i(int(n["x"]), int(n["y"])) + DIRV[d]
				n["from"] = Vector2i(int(n["x"]), int(n["y"]))
				n["to"] = tgt
				n["t"] = 0.0
				n["moving"] = true
			elif d == "N" or d == "S" or d == "W" or d == "E":
				n["dir"] = d.to_lower()
			continue
		if locked:
			continue
		var mv := String((n["obj"] as Dictionary).get("move", "still"))
		if mv == "still":
			continue
		n["timer"] = float(n["timer"]) - dt
		if float(n["timer"]) > 0.0:
			continue
		n["timer"] = rng.randf_range(1.5, 4.0)
		var dirs := ["n", "s", "w", "e"]
		var d2: String = dirs[rng.randi_range(0, 3)]
		n["dir"] = d2
		if mv == "wander":
			var tgt2: Vector2i = Vector2i(int(n["x"]), int(n["y"])) + DIRV[d2]
			var home: Vector2i = n["home"]
			if absi(tgt2.x - home.x) <= 2 and absi(tgt2.y - home.y) <= 2 and passable(tgt2.x, tgt2.y, false) and tgt2 != pos and not (moving and tgt2 == mto) and not map.warps.has(tgt2):
				n["from"] = Vector2i(int(n["x"]), int(n["y"]))
				n["to"] = tgt2
				n["t"] = 0.0
				n["moving"] = true


func npcs_idle() -> bool:
	for n in npcs:
		if n["moving"] or String(n["path"]) != "":
			return false
	return true


## Sichtbare Lage einer Person in Pixeln (für die Darstellung)
func npc_pixel(n: Dictionary) -> Vector2:
	if n["moving"]:
		var a: Vector2i = n["from"]
		var b: Vector2i = n["to"]
		return Vector2(a).lerp(Vector2(b), clampf(float(n["t"]), 0.0, 1.0)) * PSMap.T
	return Vector2(int(n["x"]), int(n["y"])) * PSMap.T


func player_pixel() -> Vector2:
	if moving:
		return Vector2(mfrom).lerp(Vector2(mto), mt) * PSMap.T
	return Vector2(pos) * PSMap.T


## Sprunghöhe beim Kantensprung (Pixel)
func hop() -> float:
	if moving and mkind == "jump":
		return sin(mt * PI) * 8.0
	return 0.0
