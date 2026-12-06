class_name ATGame
extends RefCounted
## Athena – Spiellogik (ohne Darstellung, testbar). Ein Takt = 1/90 s.
##
## Ablauf je Takt: Eingaben (in_*) → Sequenz oder Spiel → Ereignisse (events) für Klang und Bild.
## Modi: play · scroll (Raumwechsel über den Rand) · fade (Tür, Treppe, Ortswechsel) · seq
## (Zwischensequenz/Text, Spiel steht) · dead (gefallen, wartet auf das Menü).
## Viertelherzen: hp/max_hp zählen in Vierteln (12 = 3 Herzen).

const DT := ATDefs.DT
const T := ATDefs.TILE
const DIR_VEC: Array[Vector2] = [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]   # S, N, W, E
const DIR_NAME := ["S", "N", "W", "E"]
const FLOOR_CHARS := ".,;_:=MPf"

# --- Spielstand (bleibt) ---------------------------------------------------------------------
var flags := {}
var hp := ATDefs.START_HP
var max_hp := ATDefs.START_HP
var mana := ATDefs.MANA_MAX
var arrows := 0
var kiesel := 0
var keys := {"t": 0, "a": 0}
var big_keys := {"t": false, "a": false}
var opened := {}                 ## geöffnete Türen, zerbrochene Wände, geöffnete Truhen
var visited := {}
var potions := 0
var heart_pieces := 0
var deaths := 0
var kills := 0
var play_time := 0.0
var spell := 0                   ## gewählter Zauber (ATDefs.Spell)
var checkpoint := {"room": "ow_2_2", "x": 6, "y": 4}

# --- Raum ------------------------------------------------------------------------------------
var room_id := ""
var meta := {}
var map: Array[String] = []
var map_version := 0             ## steigt bei jeder sichtbaren Änderung der Kacheln
var dirty: Array[Vector2i] = []  ## einzeln geänderte Kacheln (Darstellung baut nur diese neu)
var dirty_full := true           ## alles neu aufbauen (Tore, Türen, Merker, neuer Raum)
var entry_pos := Vector2.ZERO
var npcs: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var block := {}                  ## beschworener Steinblock: {tile, pos, from, t}
var crystals := {}               ## "x,y" → verbleibende Leuchtzeit
var lasers: Array[Dictionary] = []   ## {from: Vector2, to: Vector2, dir}
var boss := {}                   ## Verweis auf den Boss-Eintrag in enemies
var boss_max := 0
var anim_t := 0.0

# --- Spieler ---------------------------------------------------------------------------------
var pos := Vector2(160, 100)
var prev_pos := Vector2(160, 100)
var dir := 0
var p_state := "idle"            ## idle walk sword bow cast hold fall
var p_t := 0.0
var walk_t := 0.0
var inv_t := 0.0
var knock := Vector2.ZERO
var knock_t := 0.0
var skin_t := 0.0
var mana_t := 0.0
var shock_t := 0.0
var push_t := 0.0
var sword_hit := {}
var on_stairs := false
var hold_item := ""
var dead := false

# --- Eingaben (je Takt gesetzt) --------------------------------------------------------------
var in_move := Vector2.ZERO
var in_a := false                ## Schwert / sprechen
var in_x := false                ## Bogen
var in_y := false                ## Zauber
var in_prev := false
var in_next := false
var in_advance := false          ## Text weiter (A oder B)

# --- Modus, Übergänge, Sequenzen -------------------------------------------------------------
var mode := "play"
var trans := {}
var seq: Array = []
var seq_i := 0
var seq_wait := 0.0
var dialog := {}                 ## {speaker, text, item?}
var crawl := ""
var black := false
var shop_open := false
var ending := false
var shake_t := 0.0
var toast := ""
var toast_t := 0.0
var pending_script: Array = []
var save_requested := false
var god := false                 ## Tests: kein Schaden
var events: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

var _toast_once := {}
var _next_uid := 1


func _init() -> void:
	rng.seed = 20261206


# =================================================================== Neues Spiel / Laden ======

func new_game() -> void:
	flags = {"steingeschoss": true, "steinblock": true}
	hp = ATDefs.START_HP
	max_hp = ATDefs.START_HP
	mana = ATDefs.MANA_MAX
	arrows = 0
	kiesel = 0
	keys = {"t": 0, "a": 0}
	big_keys = {"t": false, "a": false}
	opened = {}
	visited = {}
	potions = 0
	heart_pieces = 0
	deaths = 0
	kills = 0
	play_time = 0.0
	spell = ATDefs.Spell.STONE
	checkpoint = {"room": "ow_2_2", "x": 6, "y": 4}
	load_room("in_huette", tile_center(7, 4))
	dir = 0
	run_script(ATStory.intro())


## Nach dem Laden eines Spielstands: Raum betreten (am gespeicherten Ort)
func enter_saved(room: String, x: float, y: float) -> void:
	if not ATWorld.has_room(room):
		room = "ow_2_2"
		x = 6 * T + 8
		y = 4 * T + 8
	load_room(room, Vector2(x, y))
	mode = "play"


func tile_center(tx: int, ty: int) -> Vector2:
	return Vector2(tx * T + T * 0.5, ty * T + T * 0.5)


# =================================================================== Raum laden ===============

func load_room(id: String, at: Vector2) -> void:
	room_id = id
	meta = ATWorld.room(id)
	map.clear()
	for r: String in meta.get("map", []):
		map.append(r)
	_changed()
	pos = at
	prev_pos = at
	entry_pos = at
	npcs.clear()
	for n: Dictionary in meta.get("npcs", []):
		npcs.append({"id": n["id"], "look": n["look"], "pos": tile_center(int(n["x"]), int(n["y"])), "dir": 0})
	enemies.clear()
	shots.clear()
	pickups.clear()
	block = {}
	crystals = {}
	boss = {}
	knock = Vector2.ZERO
	knock_t = 0.0
	p_state = "idle"
	push_t = 0.0
	visited[id] = true
	on_stairs = _tile_char_at(pos) in "^v"
	if meta.get("checkpoint", false):
		checkpoint = {"room": id, "x": at.x, "y": at.y}
	elif ATWorld.area_of(id) == "ow" or ATWorld.area_of(id) == "in":
		checkpoint = {"room": "ow_2_2", "x": 6 * T + 8, "y": 4 * T + 8}
	_spawn_enemies()
	_update_lasers()
	save_requested = true


func _spawn_enemies() -> void:
	var gate: String = meta.get("gate", "")
	if gate == "clear" and flags.has(room_id + "_clear"):
		return
	var bflag: String = meta.get("boss_flag", "")
	if meta.has("boss") and not flags.has(bflag):
		_spawn_boss(String(meta["boss"]))
	for e: Array in meta.get("enemies", []):
		spawn_enemy(String(e[0]), tile_center(int(e[1]), int(e[2])))


func spawn_enemy(type: String, at: Vector2) -> Dictionary:
	var d: Dictionary = ATDefs.ENEMY[type]
	var e := {"type": type, "pos": at, "prev": at, "hp": int(d["hp"]), "dir": rng.randi_range(0, 3),
		"t": rng.randf_range(0.2, 1.2), "state": "idle", "inv": 0.0, "knock": Vector2.ZERO, "stun": 0.0,
		"vel": Vector2.ZERO, "phase": rng.randf() * TAU, "shot_t": rng.randf_range(1.0, 2.5), "dead": false,
		"flash": 0.0, "uid": _next_uid}
	_next_uid += 1
	enemies.append(e)
	return e


func _spawn_boss(type: String) -> void:
	if type == "koloss":
		boss = spawn_enemy("koloss", Vector2(160, 64))
		boss["state"] = "wake"
		boss["t"] = 1.2
		boss["eye"] = false
	elif type == "ares":
		boss = spawn_enemy("ares", Vector2(160, 62))
		boss["state"] = "shield"
		boss["t"] = 2.0
		boss["eye"] = false
		boss["base"] = Vector2(160, 62)
		boss["renew"] = false
		boss["angle"] = 0.0
		_ares_orbs(1.1)
	boss_max = int(boss["hp"])


func _ares_orbs(speed: float) -> void:
	for i in 4:
		var o := spawn_enemy("orb", boss["pos"])
		o["orbit"] = i * TAU / 4.0
		o["ospeed"] = speed
		o["shot_t"] = 1.5 + i * 0.8


# =================================================================== Takt =====================

func step() -> void:
	events.clear()
	anim_t += DT
	if toast_t > 0.0:
		toast_t -= DT
	if shake_t > 0.0:
		shake_t -= DT
	match mode:
		"play":
			play_time += DT
			_play_step()
			if mode == "play" and not pending_script.is_empty():
				var s := pending_script
				pending_script = []
				run_script(s)
		"scroll":
			_scroll_step()
		"fade":
			_fade_step()
		"script":
			_script_step()
		"dead":
			pass


func _play_step() -> void:
	prev_pos = pos
	for e in enemies:
		e["prev"] = e["pos"]
	for s in shots:
		s["prev"] = s["pos"]
	if not block.is_empty():
		block["prev"] = block["pos"]
	_regen(DT)
	if in_prev or in_next:
		_cycle_spell(1 if in_next else -1)
	_player_step(DT)
	if mode != "play":
		return
	_block_step(DT)
	_update_lasers()
	_enemies_step(DT)
	_shots_step(DT)
	_pickups_step(DT)
	_crystal_step(DT)
	_boss_supply(DT)
	_hazards(DT)
	_check_edges()


## In Bosskämpfen fallen Pfeile und Magiekristalle nach, wenn sie knapp werden (nie festsitzen)
var _supply_t := 0.0


func _boss_supply(dt: float) -> void:
	if boss.is_empty() or boss["dead"]:
		return
	_supply_t += dt
	if _supply_t < 6.0:
		return
	var kind := ""
	if String(boss["type"]) == "koloss" and arrows < 4 and flags.has("bogen"):
		kind = "pfeile"
	elif String(boss["type"]) == "ares" and mana < 8:
		kind = "kristall"
	elif String(boss["type"]) == "ares" and arrows < 4 and flags.has("bogen"):
		kind = "pfeile"
	if kind == "":
		return
	for p in pickups:
		if p["kind"] == kind:
			return
	_supply_t = 0.0
	for i in 20:
		var tx := rng.randi_range(2, ATDefs.COLS - 3)
		var ty := rng.randi_range(3, ATDefs.ROWS - 3)
		if tile(tx, ty) in FLOOR_CHARS and tile_center(tx, ty).distance_to(pos) > 40.0:
			pickups.append({"kind": kind, "pos": tile_center(tx, ty), "life": 12.0, "t": 0.0})
			_ev("fx", {"k": "summon", "p": tile_center(tx, ty)})
			return


func _regen(dt: float) -> void:
	if inv_t > 0.0:
		inv_t -= dt
	if skin_t > 0.0:
		skin_t -= dt
		if skin_t <= 0.0:
			_ev("sfx", {"n": "at_skin_end"})
	if shock_t > 0.0:
		shock_t -= dt
	if mana < ATDefs.MANA_MAX:
		mana_t += dt
		if mana_t >= ATDefs.MANA_REGEN:
			mana_t = 0.0
			mana += 1
	else:
		mana_t = 0.0


func _cycle_spell(d: int) -> void:
	var known: Array[int] = []
	for i in 4:
		if flags.has(ATDefs.SPELL_KEYS[i]):
			known.append(i)
	if known.size() <= 1:
		return
	var idx := maxi(known.find(spell), 0)
	spell = known[(idx + d + known.size()) % known.size()]
	_ev("sfx", {"n": "at_menu_move"})


func known_spell(s: int) -> bool:
	return flags.has(ATDefs.SPELL_KEYS[s])


# =================================================================== Spieler ==================

func _player_step(dt: float) -> void:
	if p_state == "fall":
		p_t += dt
		if p_t >= 0.55:
			p_state = "idle"
			pos = entry_pos
			prev_pos = pos
			hurt(2, pos, false)
		return
	if p_state == "hold":
		return
	# Aktionen
	if p_state in ["sword", "bow", "cast"]:
		p_t += dt
		if p_state == "sword":
			_sword_hits()
			if p_t >= ATDefs.SWORD_TIME:
				p_state = "idle"
		elif p_state == "bow" and p_t >= ATDefs.BOW_TIME:
			p_state = "idle"
		elif p_state == "cast" and p_t >= ATDefs.CAST_TIME:
			p_state = "idle"
	var busy := p_state in ["sword", "bow", "cast"]
	if not busy:
		if in_a:
			if not _interact():
				if flags.has("schwert"):
					_start_sword()
		elif in_x and flags.has("bogen"):
			_shoot_arrow()
		elif in_y:
			_cast()
		if mode != "play":
			return
	# Bewegung
	var mv := Vector2.ZERO
	if knock_t > 0.0:
		knock_t -= dt
		mv = knock * dt
	elif not (p_state in ["sword", "bow", "cast"]) and in_move.length() > 0.2:
		var m := in_move
		if m.length() > 1.0:
			m = m.normalized()
		mv = m * ATDefs.P_SPEED * dt
		if absf(m.x) > absf(m.y) + 0.05:
			dir = 3 if m.x > 0 else 2
		elif absf(m.y) > absf(m.x) + 0.05:
			dir = 0 if m.y > 0 else 1
		elif not _dir_matches(m):
			dir = (3 if m.x > 0 else 2) if absf(m.x) >= absf(m.y) else (0 if m.y > 0 else 1)
		walk_t += dt
		if p_state == "idle":
			p_state = "walk"
	else:
		if p_state == "walk":
			p_state = "idle"
		push_t = 0.0
	if mv != Vector2.ZERO:
		_move_player(mv)
	# Treppen
	var ch := _tile_char_at(pos)
	if ch in "^v":
		if not on_stairs:
			_take_stairs()
	else:
		on_stairs = false


func _dir_matches(m: Vector2) -> bool:
	return DIR_VEC[dir].dot(m) > 0.0


## Bewegung mit Kachelkollision, Gleiten an Kanten und Durchschlüpfen an Ecken
func _move_player(mv: Vector2) -> void:
	var blocked_x := false
	var blocked_y := false
	if mv.x != 0.0:
		var np := pos + Vector2(mv.x, 0)
		var hit := _box_blocker(np, ATDefs.P_BOX, "player")
		if hit.is_empty():
			pos = np
		else:
			blocked_x = true
			_on_blocked(hit, Vector2(signf(mv.x), 0))
			if knock_t <= 0.0 and absf(mv.y) < 0.01:
				_nudge(Vector2(signf(mv.x), 0), absf(mv.x))
	if mv.y != 0.0:
		var np2 := pos + Vector2(0, mv.y)
		var hit2 := _box_blocker(np2, ATDefs.P_BOX, "player")
		if hit2.is_empty():
			pos = np2
		else:
			blocked_y = true
			_on_blocked(hit2, Vector2(0, signf(mv.y)))
			if knock_t <= 0.0 and absf(mv.x) < 0.01:
				_nudge(Vector2(0, signf(mv.y)), absf(mv.y))
	if not (blocked_x or blocked_y):
		push_t = 0.0


## An Ecken vorbeischlüpfen: Ist die Bahn knapp daneben frei, schiebt es den Spieler seitlich hin.
func _nudge(d: Vector2, amount: float) -> void:
	var side := Vector2(d.y, d.x).abs()
	for off: float in [3.0, 6.0]:
		for s: float in [-1.0, 1.0]:
			var test: Vector2 = pos + side * s * off + d * amount
			if _box_blocker(test, ATDefs.P_BOX, "player").is_empty():
				var step := pos + side * s * minf(off, amount * 1.2)
				if _box_blocker(step, ATDefs.P_BOX, "player").is_empty():
					pos = step
				return


## Was den Spieler aufhält: Türen, verschlossene Türen, Steinblock zum Schieben
func _on_blocked(hit: Dictionary, d: Vector2) -> void:
	var kind: String = hit.get("kind", "")
	if kind == "block":
		if DIR_VEC[dir].dot(d) > 0.5:
			push_t += DT
			if push_t > 0.35:
				push_t = 0.0
				_push_block(Vector2i(int(d.x), int(d.y)))
		return
	if kind == "npc":
		return
	var tx: int = hit.get("tx", -1)
	var ty: int = hit.get("ty", -1)
	var c := tile(tx, ty)
	if c == "D" or c == "Z":
		if d.y < 0:
			_enter_door(tx, ty)
	elif c == "k" or c == "B":
		if DIR_VEC[dir].dot(d) > 0.5:
			_try_unlock(tx, ty, c)
	elif c == "P":
		pass


func _enter_door(tx: int, ty: int) -> void:
	var doors: Dictionary = meta.get("doors", {})
	var key := "%d,%d" % [tx, ty]
	if not doors.has(key):
		return
	var dd: Dictionary = doors[key]
	var need: String = dd.get("need", "")
	if need != "" and not flags.has(need):
		var s := ATStory.script(String(dd.get("script", "")), self)
		if not s.is_empty():
			run_script(s)
		return
	var at: Array = dd["at"]
	start_fade(String(dd["to"]), tile_center(int(at[0]), int(at[1])), 1)
	_ev("sfx", {"n": "at_door"})


func _try_unlock(tx: int, ty: int, c: String) -> void:
	var did := _door_id_at(tx, ty)
	if did == "" or opened.has(did):
		return
	var area := ATWorld.key_area(room_id)
	if c == "k":
		if int(keys.get(area, 0)) > 0:
			keys[area] = int(keys[area]) - 1
			opened[did] = true
			_changed()
			_ev("sfx", {"n": "at_unlock"})
			save_requested = true
		else:
			show_toast("Verschlossen. Du brauchst einen kleinen Schlüssel.", "lock_" + did)
	else:
		if boss_alive():
			return
		if big_keys.get(area, false):
			opened[did] = true
			_changed()
			_ev("sfx", {"n": "at_unlock"})
			_ev("sfx", {"n": "at_secret"})
			save_requested = true
		else:
			show_toast("Eine große Tür. Dafür brauchst du den großen Schlüssel.", "boss_" + did)


func _take_stairs() -> void:
	var st: Dictionary = meta.get("stairs", {})
	var tp := tile_of(pos)
	var key := "%d,%d" % [tp.x, tp.y]
	if not st.has(key):
		return
	var s: Dictionary = st[key]
	var at: Array = s["at"]
	on_stairs = true
	_ev("sfx", {"n": "at_stairs"})
	start_fade(String(s["to"]), tile_center(int(at[0]), int(at[1])), 0)


## A: sprechen, lesen, Truhe öffnen. true = etwas gefunden
func _interact() -> bool:
	var front := pos + DIR_VEC[dir] * 12.0
	for n in npcs:
		var np: Vector2 = n["pos"]
		if np.distance_to(front) < 13.0 or np.distance_to(pos) < 15.0 and DIR_VEC[dir].dot(np - pos) > 0.0:
			n["dir"] = _dir_toward(np, pos)
			run_script(ATStory.npc(String(n["id"]), self))
			return true
	var ft := tile_of(front)
	var c := tile(ft.x, ft.y)
	var key := "%d,%d" % [ft.x, ft.y]
	var talk: Dictionary = meta.get("talk", {})
	if talk.has(key):
		var s := ATStory.thing(String(talk[key]), self)
		if not s.is_empty():
			run_script(s)
			return true
	if c == "C" and not _chest_hidden(ft.x, ft.y):
		_open_chest(ft.x, ft.y)
		return true
	if c == "Z":
		var s2 := ATStory.script("turmtor", self)
		if not s2.is_empty():
			run_script(s2)
			return true
	return false


func _dir_toward(from: Vector2, to: Vector2) -> int:
	var d := to - from
	if absf(d.x) > absf(d.y):
		return 3 if d.x > 0 else 2
	return 0 if d.y > 0 else 1


func _open_chest(tx: int, ty: int) -> void:
	var chests: Dictionary = meta.get("chests", {})
	var key := "%d,%d" % [tx, ty]
	if not chests.has(key):
		return
	var c: Dictionary = chests[key]
	var id: String = c["id"]
	if opened.has(id):
		show_toast("Die Truhe ist leer.", "")
		return
	opened[id] = true
	_changed()
	_ev("sfx", {"n": "at_chest"})
	run_script([["item", String(c["item"])]])


func _chest_hidden(tx: int, ty: int) -> bool:
	var chests: Dictionary = meta.get("chests", {})
	var key := "%d,%d" % [tx, ty]
	if not chests.has(key):
		return false
	var c: Dictionary = chests[key]
	if c.get("appear", "") == "clear":
		return not (flags.has(room_id + "_clear") or opened.has(String(c["id"])))
	return false


# --- Schwert ---------------------------------------------------------------------------------

func _start_sword() -> void:
	p_state = "sword"
	p_t = 0.0
	sword_hit = {}
	_ev("sfx", {"n": "at_sword"})


func sword_box() -> Rect2:
	var c := pos + Vector2(0, -4) + DIR_VEC[dir] * 13.0
	var s := Vector2(22, 14) if dir < 2 else Vector2(14, 22)
	return Rect2(c - s * 0.5, s)


func _sword_hits() -> void:
	if p_t < 0.04 or p_t > 0.2:
		return
	var box := sword_box()
	for e in enemies:
		if e["dead"] or sword_hit.has(int(e["uid"])):
			continue
		if box.intersects(enemy_rect(e)):
			sword_hit[int(e["uid"])] = true
			_hit_enemy(e, ATDefs.SWORD_DMG, "sword", DIR_VEC[dir])
	# Gebüsch, Töpfe, Kristalle
	var t0 := tile_of(box.position)
	var t1 := tile_of(box.end - Vector2(0.01, 0.01))
	for ty in range(t0.y, t1.y + 1):
		for tx in range(t0.x, t1.x + 1):
			var k := "s%d,%d" % [tx, ty]
			if sword_hit.has(k):
				continue
			var c := tile(tx, ty)
			if c == "\"" or c == "p":
				sword_hit[k] = true
				_break_tile(tx, ty, c)
			elif c == "*":
				sword_hit[k] = true
				_hit_crystal(tx, ty)


func _break_tile(tx: int, ty: int, c: String) -> void:
	set_tile(tx, ty, "." if c != "o" else ".")
	var at := tile_center(tx, ty)
	if c == "\"":
		_ev("fx", {"k": "leaves", "p": at})
		_ev("sfx", {"n": "at_bush"})
		_drop(at, 0.22)
	elif c == "p":
		_ev("fx", {"k": "shards", "p": at})
		_ev("sfx", {"n": "at_pot"})
		_drop(at, 0.5)
	elif c == "o":
		_ev("fx", {"k": "rubble", "p": at})
		_ev("sfx", {"n": "at_rubble"})
		_drop(at, 0.4)


# --- Bogen -----------------------------------------------------------------------------------

func _shoot_arrow() -> void:
	if arrows <= 0:
		show_toast("Keine Pfeile mehr!", "")
		_ev("sfx", {"n": "at_error"})
		return
	arrows -= 1
	p_state = "bow"
	p_t = 0.0
	var v: Vector2 = DIR_VEC[dir] * ATDefs.ARROW_SPEED
	_add_shot("arrow", pos + Vector2(0, -5) + DIR_VEC[dir] * 8.0, v, true)
	_ev("sfx", {"n": "at_bow"})


func _add_shot(kind: String, at: Vector2, v: Vector2, friendly: bool) -> Dictionary:
	var s := {"kind": kind, "pos": at, "prev": at, "vel": v, "friendly": friendly, "dist": 0.0, "dead": false}
	shots.append(s)
	return s


# --- Zauber ----------------------------------------------------------------------------------

func _cast() -> void:
	if not known_spell(spell):
		return
	var cost := ATDefs.spell_cost(spell)
	if mana < cost:
		show_toast("Zu wenig Magie!", "")
		_ev("sfx", {"n": "at_error"})
		return
	match spell:
		ATDefs.Spell.STONE:
			_add_shot("stone", pos + Vector2(0, -5) + DIR_VEC[dir] * 8.0, DIR_VEC[dir] * ATDefs.STONE_SPEED, true)
			_ev("sfx", {"n": "at_stone"})
		ATDefs.Spell.BLOCK:
			if not _summon_block():
				show_toast("Hier ist kein Platz für einen Steinblock.", "")
				_ev("sfx", {"n": "at_error"})
				return
		ATDefs.Spell.SKIN:
			skin_t = ATDefs.SKIN_TIME
			_ev("sfx", {"n": "at_skin"})
			_ev("fx", {"k": "skin", "p": pos})
		ATDefs.Spell.QUAKE:
			_quake()
	mana -= cost
	p_state = "cast"
	p_t = 0.0


func block_target() -> Vector2i:
	var tp := tile_of(pos)
	var d := DIR_VEC[dir]
	return tp + Vector2i(int(d.x), int(d.y))


func _summon_block() -> bool:
	var t := block_target()
	var c := tile(t.x, t.y)
	if t.x <= 0 or t.y <= 0 or t.x >= ATDefs.COLS - 1 or t.y >= ATDefs.ROWS - 1:
		return false
	if c == "O" or (c == "b" and not _bridge_open()):
		if c == "O":
			if not block.is_empty():
				_ev("fx", {"k": "rubble", "p": block["pos"]})
				block = {}
			set_tile(t.x, t.y, "f")
			_ev("fx", {"k": "rubble", "p": tile_center(t.x, t.y)})
			_ev("sfx", {"n": "at_block"})
			return true
		return false
	if not (c in FLOOR_CHARS or c == "X"):
		return false
	var r := Rect2(Vector2(t.x * T, t.y * T), Vector2(T, T))
	if r.grow(-1).intersects(Rect2(pos - ATDefs.P_BOX * 0.5, ATDefs.P_BOX)):
		return false
	for e in enemies:
		if not e["dead"] and r.intersects(enemy_rect(e)) and not _enemy_flies(e):
			return false
	for n in npcs:
		if r.has_point(n["pos"]):
			return false
	if not block.is_empty():
		_ev("fx", {"k": "rubble", "p": block["pos"]})
	var at := tile_center(t.x, t.y)
	block = {"tile": t, "pos": at, "prev": at, "from": at, "to": at, "t": 1.0}
	_ev("fx", {"k": "summon", "p": at})
	_ev("sfx", {"n": "at_block"})
	_check_plate()
	return true


func _push_block(d: Vector2i) -> void:
	if block.is_empty() or float(block["t"]) < 1.0:
		return
	var t: Vector2i = block["tile"]
	var n := t + d
	var c := tile(n.x, n.y)
	if n.x <= 0 or n.y <= 0 or n.x >= ATDefs.COLS - 1 or n.y >= ATDefs.ROWS - 1:
		return
	if not (c in FLOOR_CHARS or c == "X" or c == "O"):
		return
	var r := Rect2(Vector2(n.x * T, n.y * T), Vector2(T, T))
	for e in enemies:
		if not e["dead"] and r.intersects(enemy_rect(e)) and not _enemy_flies(e):
			return
	block["tile"] = n
	block["from"] = block["pos"]
	block["to"] = tile_center(n.x, n.y)
	block["t"] = 0.0
	_ev("sfx", {"n": "at_push"})


func _block_step(dt: float) -> void:
	if block.is_empty():
		return
	if float(block["t"]) < 1.0:
		block["t"] = minf(1.0, float(block["t"]) + dt / 0.25)
		var a: Vector2 = block["from"]
		var b: Vector2 = block["to"]
		block["pos"] = a.lerp(b, float(block["t"]))
		if float(block["t"]) >= 1.0:
			var t: Vector2i = block["tile"]
			if tile(t.x, t.y) == "O":
				set_tile(t.x, t.y, "f")
				_ev("fx", {"k": "rubble", "p": block["pos"]})
				_ev("sfx", {"n": "at_rubble"})
				block = {}
				return
			_check_plate()


func _check_plate() -> void:
	if block.is_empty():
		return
	var t: Vector2i = block["tile"]
	if tile(t.x, t.y) == "P":
		var f: String = meta.get("plate", "")
		if f != "" and not flags.has(f):
			flags[f] = true
			_changed()
			_ev("sfx", {"n": "at_switch"})
			_ev("sfx", {"n": "at_secret"})
			save_requested = true


func _quake() -> void:
	shake_t = 0.5
	_ev("sfx", {"n": "at_quake"})
	_ev("fx", {"k": "quake", "p": pos})
	var r := ATDefs.QUAKE_RADIUS
	for e in enemies:
		if e["dead"]:
			continue
		var d: float = (e["pos"] as Vector2).distance_to(pos)
		if d > r + (22.0 if e["type"] == "orb" else 12.0):
			continue
		match String(e["type"]):
			"orb":
				_kill(e)
			"waechter":
				e["stun"] = 2.8
				_hit_enemy(e, ATDefs.QUAKE_DMG, "quake", Vector2.ZERO)
			"koloss":
				if e["state"] in ["walk", "windup", "throw"]:
					e["state"] = "stagger"
					e["t"] = 1.0
					_ev("sfx", {"n": "at_boss_hit"})
			"ares":
				pass
			_:
				e["stun"] = 2.0
				_hit_enemy(e, ATDefs.QUAKE_DMG, "quake", Vector2.ZERO)
	# rissige Wände und Felsbrocken
	for ty in ATDefs.ROWS:
		for tx in ATDefs.COLS:
			var c := tile(tx, ty)
			if c != "%" and c != "o":
				continue
			if tile_center(tx, ty).distance_to(pos) > r + 10.0:
				continue
			if c == "o":
				_break_tile(tx, ty, "o")
			else:
				var did := _door_id_at(tx, ty)
				if did != "" and not opened.has(did):
					opened[did] = true
					_changed()
					_ev("fx", {"k": "rubble", "p": tile_center(tx, ty)})
					_ev("sfx", {"n": "at_rubble"})
					_ev("sfx", {"n": "at_secret"})
					save_requested = true


# =================================================================== Schaden ==================

func hurt(dmg: int, from: Vector2, push: bool = true) -> void:
	if god or inv_t > 0.0 or mode != "play" or dead:
		return
	if skin_t > 0.0:
		dmg = maxi(1, dmg / 2)
	hp -= dmg
	inv_t = ATDefs.P_HURT_INV
	_ev("sfx", {"n": "at_hurt"})
	if push:
		var away := pos - from
		knock = (away.normalized() if away.length() > 0.1 else -DIR_VEC[dir]) * ATDefs.P_KNOCK
		knock_t = 0.16
	if p_state in ["sword", "bow", "cast"]:
		p_state = "idle"
	if hp <= 0:
		if potions > 0:
			potions -= 1
			hp = max_hp
			_ev("sfx", {"n": "at_potion"})
			show_toast("Der Heiltrank rettet dich!", "")
		else:
			hp = 0
			_die()


func _die() -> void:
	dead = true
	deaths += 1
	mode = "dead"
	_ev("sfx", {"n": "at_gameover"})
	_ev("dead", {})


## Weiter nach dem Fallen: am letzten Kontrollpunkt mit mindestens drei Herzen
func continue_after_death() -> void:
	dead = false
	hp = maxi(mini(max_hp, 12), hp)
	mana = ATDefs.MANA_MAX
	inv_t = 0.0
	skin_t = 0.0
	knock_t = 0.0
	mode = "play"
	load_room(String(checkpoint["room"]), Vector2(float(checkpoint["x"]), float(checkpoint["y"])))
	dir = 0


func _hazards(dt: float) -> void:
	if p_state == "fall":
		return
	var c := _tile_char_at(pos)
	# Grube
	if c == "O" or (c == "b" and not _bridge_open()):
		if not _block_under(pos):
			p_state = "fall"
			p_t = 0.0
			knock_t = 0.0
			_ev("sfx", {"n": "at_fall"})
			return
	# Stromboden
	if c == "X" and skin_t <= 0.0 and shock_t <= 0.0 and not god:
		shock_t = 0.6
		_ev("fx", {"k": "zap", "p": pos})
		_ev("sfx", {"n": "at_zap"})
		show_toast("Der Boden steht unter Strom!", "strom")
		var back := prev_pos - pos
		if back.length() < 0.1:
			back = -DIR_VEC[dir]
		var save_inv := inv_t
		inv_t = 0.0
		hurt(2, pos - back.normalized() * 10.0)
		if inv_t <= 0.0:
			inv_t = save_inv
		knock = back.normalized() * 190.0
		knock_t = 0.22
	# Laser
	var pr := Rect2(pos - ATDefs.P_BOX * 0.5 - Vector2(0, 6), ATDefs.P_BOX + Vector2(0, 6))
	for l in lasers:
		if _laser_rect(l).intersects(pr):
			var ahead := prev_pos - pos
			var from: Vector2 = pos - (ahead.normalized() if ahead.length() > 0.05 else -DIR_VEC[dir]) * 8.0
			hurt(3, from)
			_ev("fx", {"k": "zap", "p": pos})
			break
	# Druckplatte ohne Gewicht
	if c == "P" and not flags.has(String(meta.get("plate", ""))):
		show_toast("Die Platte rührt sich nicht. Du bist zu leicht.", "plate_" + room_id)


func _block_under(p: Vector2) -> bool:
	return not block.is_empty() and (block["pos"] as Vector2).distance_to(p) < 9.0


# =================================================================== Gegner ===================

func enemy_rect(e: Dictionary) -> Rect2:
	var b: Vector2 = ATDefs.ENEMY[e["type"]]["box"]
	var p: Vector2 = e["pos"]
	return Rect2(p - b * 0.5, b)


func _enemy_flies(e: Dictionary) -> bool:
	return bool(ATDefs.ENEMY[e["type"]]["fly"])


func enemies_alive() -> int:
	var n := 0
	for e in enemies:
		if not e["dead"] and e["type"] != "orb":
			n += 1
	return n


func _enemies_step(dt: float) -> void:
	for e in enemies:
		if e["dead"]:
			continue
		if float(e["inv"]) > 0.0:
			e["inv"] = float(e["inv"]) - dt
		if float(e["flash"]) > 0.0:
			e["flash"] = float(e["flash"]) - dt
		var kn: Vector2 = e["knock"]
		if kn.length() > 1.0:
			_move_enemy(e, kn * dt)
			e["knock"] = kn * 0.82
		if float(e["stun"]) > 0.0:
			e["stun"] = float(e["stun"]) - dt
			if e["type"] != "koloss" and e["type"] != "ares":
				continue
		match String(e["type"]):
			"schleim":
				_ai_slime(e, dt)
			"kaefer":
				_ai_beetle(e, dt)
			"spross":
				_ai_sprout(e, dt)
			"flatterer":
				_ai_bat(e, dt)
			"drohne":
				_ai_drone(e, dt)
			"waechter":
				_ai_guard(e, dt)
			"koloss":
				_ai_koloss(e, dt)
			"ares":
				_ai_ares(e, dt)
			"orb":
				_ai_orb(e, dt)
		# Berührung
		if not e["dead"] and float(e["stun"]) <= 0.0 and e["type"] != "ares":
			var pr := Rect2(pos - ATDefs.P_BOX * 0.5 - Vector2(0, 4), ATDefs.P_BOX + Vector2(0, 4))
			if enemy_rect(e).grow(-1).intersects(pr):
				hurt(int(ATDefs.ENEMY[e["type"]]["dmg"]), e["pos"])
	# Aufräumen
	var i := 0
	while i < enemies.size():
		if enemies[i]["dead"]:
			enemies.remove_at(i)
		else:
			i += 1
	if enemies_alive() == 0 and String(meta.get("gate", "")) == "clear" and not flags.has(room_id + "_clear") \
			and not meta.get("enemies", []).is_empty():
		flags[room_id + "_clear"] = true
		_changed()
		_ev("sfx", {"n": "at_secret"})
		save_requested = true


func _move_enemy(e: Dictionary, mv: Vector2) -> bool:
	var b: Vector2 = ATDefs.ENEMY[e["type"]]["box"]
	var mover := "fly" if _enemy_flies(e) else "enemy"
	var ok := true
	var p: Vector2 = e["pos"]
	if mv.x != 0.0:
		var np := p + Vector2(mv.x, 0)
		if _box_blocker(np, b, mover).is_empty():
			p = np
		else:
			ok = false
	if mv.y != 0.0:
		var np2 := p + Vector2(0, mv.y)
		if _box_blocker(np2, b, mover).is_empty():
			p = np2
		else:
			ok = false
	e["pos"] = p
	return ok


func _to_player(e: Dictionary) -> Vector2:
	return pos - (e["pos"] as Vector2)


func _ai_slime(e: Dictionary, dt: float) -> void:
	e["t"] = float(e["t"]) - dt
	if e["state"] == "hop":
		var v: Vector2 = e["vel"]
		_move_enemy(e, v * dt)
		if float(e["t"]) <= 0.0:
			e["state"] = "idle"
			e["t"] = rng.randf_range(0.5, 1.1)
	elif float(e["t"]) <= 0.0:
		var to := _to_player(e)
		var d := to.normalized() if to.length() < 110.0 else Vector2.from_angle(rng.randf() * TAU)
		e["vel"] = d * 72.0
		e["state"] = "hop"
		e["t"] = 0.36


func _ai_beetle(e: Dictionary, dt: float) -> void:
	e["t"] = float(e["t"]) - dt
	var to := _to_player(e)
	if float(e["t"]) <= 0.0:
		e["t"] = rng.randf_range(1.0, 2.2)
		if to.length() < 90.0 and rng.randf() < 0.6:
			e["dir"] = _dir_toward(Vector2.ZERO, to)
		else:
			e["dir"] = rng.randi_range(0, 3)
	var sp: float = ATDefs.ENEMY["kaefer"]["speed"]
	if not _move_enemy(e, DIR_VEC[int(e["dir"])] * sp * dt):
		e["dir"] = rng.randi_range(0, 3)


func _ai_sprout(e: Dictionary, dt: float) -> void:
	e["shot_t"] = float(e["shot_t"]) - dt
	var to := _to_player(e)
	e["dir"] = _dir_toward(Vector2.ZERO, to)
	if float(e["shot_t"]) <= 0.0:
		e["shot_t"] = rng.randf_range(2.0, 2.8)
		if to.length() < 110.0:
			_add_shot("seed", (e["pos"] as Vector2) + to.normalized() * 8.0, to.normalized() * 95.0, false)
			_ev("sfx", {"n": "at_spit"})
			e["state"] = "spit"
			e["t"] = 0.3
	if e["state"] == "spit":
		e["t"] = float(e["t"]) - dt
		if float(e["t"]) <= 0.0:
			e["state"] = "idle"


func _ai_bat(e: Dictionary, dt: float) -> void:
	e["t"] = float(e["t"]) - dt
	if float(e["t"]) <= 0.0:
		e["t"] = rng.randf_range(0.3, 0.7)
		var to := _to_player(e)
		var a := rng.randf() * TAU
		var d := Vector2.from_angle(a)
		if to.length() < 100.0 and rng.randf() < 0.55:
			d = (to.normalized() + d * 0.4).normalized()
		e["vel"] = d * float(ATDefs.ENEMY["flatterer"]["speed"])
	if not _move_enemy(e, (e["vel"] as Vector2) * dt):
		e["vel"] = -(e["vel"] as Vector2)


func _ai_drone(e: Dictionary, dt: float) -> void:
	e["phase"] = float(e["phase"]) + dt
	var to := _to_player(e)
	var want := to - to.normalized() * 64.0
	var mv := want.limit_length(1.0) * float(ATDefs.ENEMY["drohne"]["speed"])
	mv += Vector2(cos(float(e["phase"]) * 1.7), sin(float(e["phase"]) * 2.3)) * 18.0
	_move_enemy(e, mv * dt)
	e["shot_t"] = float(e["shot_t"]) - dt
	if float(e["shot_t"]) <= 0.0:
		e["shot_t"] = rng.randf_range(2.2, 3.2)
		if to.length() < 150.0:
			_add_shot("bolt", (e["pos"] as Vector2) + to.normalized() * 8.0, to.normalized() * 110.0, false)
			_ev("sfx", {"n": "at_laser_shot"})


## Rostwächter: Schild nach vorn, dreht sich langsam zum Spieler. Ab und zu ein Sturmangriff –
## danach ist er kurz erschöpft und der Schild unten.
func _ai_guard(e: Dictionary, dt: float) -> void:
	var to := _to_player(e)
	e["t"] = float(e["t"]) - dt
	e["shot_t"] = float(e["shot_t"]) - dt
	var sp: float = ATDefs.ENEMY["waechter"]["speed"]
	match String(e["state"]):
		"lunge":
			if not _move_enemy(e, (e["vel"] as Vector2) * dt) or float(e["t"]) <= 0.0:
				e["state"] = "tired"
				e["t"] = 1.2
				_ev("sfx", {"n": "at_tink"})
			return
		"tired":
			if float(e["t"]) <= 0.0:
				e["state"] = "idle"
				e["t"] = 0.6
				e["shot_t"] = rng.randf_range(2.2, 3.2)
			return
	if float(e["t"]) <= 0.0:
		e["t"] = 1.0
		e["dir"] = _dir_toward(Vector2.ZERO, to)
	if float(e["shot_t"]) <= 0.0 and to.length() < 64.0:
		e["dir"] = _dir_toward(Vector2.ZERO, to)
		e["state"] = "lunge"
		e["t"] = 0.45
		e["vel"] = DIR_VEC[int(e["dir"])] * 130.0
		_ev("sfx", {"n": "at_push"})
		return
	if to.length() > 14.0:
		var mv := DIR_VEC[int(e["dir"])] * sp
		if absf(to.x) > 4.0 and absf(to.y) > 4.0:
			mv = to.normalized() * sp * 0.9
		_move_enemy(e, mv * dt)


func _ai_orb(e: Dictionary, dt: float) -> void:
	if boss.is_empty() or boss["dead"]:
		_kill(e)
		return
	e["orbit"] = float(e["orbit"]) + float(e["ospeed"]) * dt
	var r := 36.0 + sin(anim_t * 1.3) * 6.0
	e["pos"] = (boss["pos"] as Vector2) + Vector2.from_angle(float(e["orbit"])) * Vector2(r * 1.25, r)
	e["shot_t"] = float(e["shot_t"]) - dt
	if float(e["shot_t"]) <= 0.0:
		e["shot_t"] = rng.randf_range(2.6, 3.6)
		var to := _to_player(e)
		_add_shot("bolt", e["pos"], to.normalized() * 100.0, false)
		_ev("sfx", {"n": "at_laser_shot"})


# --- Boss: Mooskoloss ------------------------------------------------------------------------

func _ai_koloss(e: Dictionary, dt: float) -> void:
	e["t"] = float(e["t"]) - dt
	var to := _to_player(e)
	var fast := int(e["hp"]) <= boss_max / 2
	match String(e["state"]):
		"wake":
			if float(e["t"]) <= 0.0:
				e["state"] = "walk"
				e["t"] = 2.0
		"walk":
			_move_enemy(e, to.normalized() * (36.0 if fast else 26.0) * dt)
			if float(e["t"]) <= 0.0:
				e["state"] = "windup"
				e["t"] = 0.6
		"windup":
			if float(e["t"]) <= 0.0:
				e["state"] = "throw"
				e["t"] = 0.9
				shake_t = 0.35
				_ev("sfx", {"n": "at_quake"})
				_ev("fx", {"k": "slam", "p": e["pos"]})
				if to.length() < 48.0:
					hurt(4, e["pos"])
				var n := 5 if fast else 3
				for i in n:
					var a := to.angle() + (i - (n - 1) / 2.0) * 0.38
					_add_shot("rock", (e["pos"] as Vector2) + Vector2(0, -8), Vector2.from_angle(a) * 105.0, false)
		"throw":
			if float(e["t"]) <= 0.0:
				e["state"] = "eye"
				e["eye"] = true
				e["t"] = 2.6
				_ev("sfx", {"n": "at_eye_open"})
				if not flags.has("tipp_auge"):
					pending_script = ATStory.script("koloss_auge", self)
		"eye":
			if float(e["t"]) <= 0.0:
				e["eye"] = false
				e["state"] = "walk"
				e["t"] = 1.6 if fast else 2.2
		"stun":
			if float(e["t"]) <= 0.0:
				e["state"] = "walk"
				e["t"] = 1.2
		"stagger":
			if float(e["t"]) <= 0.0:
				e["state"] = "walk"
				e["t"] = 1.0


# --- Boss: ARES ------------------------------------------------------------------------------

func _ai_ares(e: Dictionary, dt: float) -> void:
	e["t"] = float(e["t"]) - dt
	var base: Vector2 = e["base"]
	var orbs := 0
	for o in enemies:
		if o["type"] == "orb" and not o["dead"]:
			orbs += 1
	match String(e["state"]):
		"shield":
			e["pos"] = base + Vector2(sin(anim_t * 0.7) * 40.0, sin(anim_t * 1.1) * 8.0)
			if orbs == 0:
				_ares_to_laser(e)
				_ev("sfx", {"n": "at_secret"})
				if not flags.has("tipp_ares"):
					pending_script = ATStory.script("ares_auge", self)
		"laser":
			e["pos"] = base + Vector2(sin(anim_t * 0.5) * 24.0, 0)
			var sp := 1.15 if bool(e["renew"]) else 0.95
			e["angle"] = float(e["angle"]) + sp * dt
			_laser_beam_hit(e)
			if float(e["t"]) <= 0.0:
				e["state"] = "eye"
				e["eye"] = true
				e["t"] = 2.4
				_ev("sfx", {"n": "at_eye_open"})
		"eye":
			if float(e["t"]) <= 0.0:
				e["eye"] = false
				_ares_to_laser(e)
		"down":
			e["pos"] = (e["pos"] as Vector2).lerp(base + Vector2(0, 30), minf(1.0, dt * 4.0))
			if float(e["t"]) <= 0.0:
				if int(e["hp"]) <= boss_max / 2 and not bool(e["renew"]):
					e["renew"] = true
					e["state"] = "shield"
					_ares_orbs(1.6)
					show_toast("ARES erneuert seine Schildknoten!", "")
					_ev("sfx", {"n": "at_eye_open"})
				else:
					_ares_to_laser(e)


func _ares_to_laser(e: Dictionary) -> void:
	e["state"] = "laser"
	e["t"] = 3.4
	e["angle"] = (pos - (e["pos"] as Vector2)).angle() + PI * 0.6
	var n_drones := 0
	for o in enemies:
		if o["type"] == "drohne" and not o["dead"]:
			n_drones += 1
	if n_drones < 2:
		spawn_enemy("drohne", (e["pos"] as Vector2) + Vector2(rng.randf_range(-30, 30), 28))
		_ev("fx", {"k": "summon", "p": (e["pos"] as Vector2) + Vector2(0, 28)})


func ares_beam(e: Dictionary) -> Array:
	var c: Vector2 = (e["pos"] as Vector2) + Vector2(0, -2)
	var a: float = e["angle"]
	return [c, c + Vector2.from_angle(a) * 260.0, c + Vector2.from_angle(a + PI) * 260.0]


func _laser_beam_hit(e: Dictionary) -> void:
	var b := ares_beam(e)
	var c: Vector2 = b[0]
	var p := pos + Vector2(0, -4)
	for k in [1, 2]:
		var q := Geometry2D.get_closest_point_to_segment(p, c, b[k])
		if q.distance_to(p) < 6.0 and q.distance_to(c) > 18.0:
			hurt(3, q)
			return


# --- Treffer ---------------------------------------------------------------------------------

## Trifft einen Gegner. via: sword, arrow, stone, quake
func _hit_enemy(e: Dictionary, dmg: int, via: String, d: Vector2) -> void:
	if e["dead"] or float(e["inv"]) > 0.0:
		return
	var type: String = e["type"]
	# Rostwächter: Schild nach vorn
	if type == "waechter" and via != "quake" and float(e["stun"]) <= 0.0 and e["state"] != "tired":
		var facing: Vector2 = DIR_VEC[int(e["dir"])]
		var src: Vector2 = pos if via == "sword" else (e["pos"] as Vector2) - d * 10.0
		if facing.dot((src - (e["pos"] as Vector2)).normalized()) > 0.45:
			_ev("sfx", {"n": "at_tink"})
			_ev("fx", {"k": "spark", "p": (e["pos"] as Vector2) + facing * 7.0})
			if via == "sword":
				knock = -DIR_VEC[dir] * 110.0
				knock_t = 0.1
			e["inv"] = 0.15
			return
	if type == "orb":
		if via != "quake":
			_ev("sfx", {"n": "at_tink"})
			_ev("fx", {"k": "spark", "p": e["pos"]})
			e["inv"] = 0.15
		return
	if type == "koloss":
		if via == "arrow" and e["state"] == "eye":
			e["state"] = "stun"
			e["eye"] = false
			e["t"] = 3.6
			e["inv"] = 0.25
			_ev("sfx", {"n": "at_boss_hit"})
			_ev("fx", {"k": "spark", "p": (e["pos"] as Vector2) + Vector2(0, -14)})
			return
		if via == "sword" and e["state"] == "stun":
			pass
		else:
			_ev("sfx", {"n": "at_tink"})
			e["inv"] = 0.15
			return
	if type == "ares":
		if via == "arrow" and e["state"] == "eye":
			e["state"] = "down"
			e["eye"] = false
			e["t"] = 3.8
			e["inv"] = 0.25
			_ev("sfx", {"n": "at_boss_hit"})
			return
		if via == "sword" and e["state"] == "down":
			pass
		else:
			_ev("sfx", {"n": "at_tink"})
			e["inv"] = 0.15
			return
	e["hp"] = int(e["hp"]) - dmg
	e["inv"] = 0.3 if type != "koloss" and type != "ares" else 0.22
	e["flash"] = 0.2
	if type != "koloss" and type != "ares" and type != "spross":
		e["knock"] = d * 150.0 if d != Vector2.ZERO else Vector2.ZERO
	if via == "stone" and type != "koloss" and type != "ares":
		e["stun"] = maxf(float(e["stun"]), 0.7)
	_ev("sfx", {"n": "at_boss_hit" if type == "koloss" or type == "ares" else "at_hit"})
	if int(e["hp"]) <= 0:
		_kill(e)


func _kill(e: Dictionary) -> void:
	if e["dead"]:
		return
	e["dead"] = true
	var type: String = e["type"]
	if type != "orb":
		kills += 1
	_ev("fx", {"k": "poof", "p": e["pos"]})
	if type == "koloss" or type == "ares":
		_ev("fx", {"k": "boss_die", "p": e["pos"]})
		_ev("sfx", {"n": "at_boss_die"})
		shake_t = 1.0
		flags[String(meta.get("boss_flag", type))] = true
		_changed()
		for o in enemies:
			if not o["dead"] and o != e:
				o["dead"] = true
				_ev("fx", {"k": "poof", "p": o["pos"]})
		shots.clear()
		lasers.clear()
		save_requested = true
		pending_script = ATStory.script("koloss_sieg" if type == "koloss" else "ares_sieg", self)
		return
	_ev("sfx", {"n": "at_orb" if type == "orb" else "at_kill"})
	if type != "orb":
		_drop(e["pos"], 0.55)


func _drop(at: Vector2, chance: float) -> void:
	if rng.randf() > chance:
		return
	var r := rng.randf()
	var kind := "kiesel"
	if hp < max_hp and r < 0.3:
		kind = "herz"
	elif mana < ATDefs.MANA_MAX and r < 0.55:
		kind = "kristall"
	elif flags.has("bogen") and arrows < ATDefs.ARROWS_MAX and r < 0.7:
		kind = "pfeile"
	elif r > 0.93:
		kind = "kiesel5"
	pickups.append({"kind": kind, "pos": at, "life": 9.0, "t": 0.0})


# =================================================================== Geschosse ================

func _shots_step(dt: float) -> void:
	for s in shots:
		if s["dead"]:
			continue
		var v: Vector2 = s["vel"]
		var np: Vector2 = (s["pos"] as Vector2) + v * dt
		s["dist"] = float(s["dist"]) + v.length() * dt
		var kind: String = s["kind"]
		if kind == "stone" and float(s["dist"]) > ATDefs.STONE_RANGE:
			s["dead"] = true
			_ev("fx", {"k": "pebble", "p": np})
			continue
		s["pos"] = np
		# Kacheln
		var tp := tile_of(np)
		var c := tile(tp.x, tp.y)
		if _shot_blocked(tp.x, tp.y, c):
			s["dead"] = true
			if s["friendly"]:
				_shot_hits_tile(s, tp.x, tp.y, c)
			else:
				_ev("fx", {"k": "spark" if kind == "bolt" else "pebble", "p": np})
			continue
		if not block.is_empty() and (block["pos"] as Vector2).distance_to(np) < 9.0:
			s["dead"] = true
			_ev("fx", {"k": "pebble", "p": np})
			_ev("sfx", {"n": "at_tink"})
			continue
		if s["friendly"]:
			for e in enemies:
				if e["dead"]:
					continue
				var er := enemy_rect(e)
				if kind == "arrow" and e["type"] == "koloss":
					er = Rect2((e["pos"] as Vector2) + Vector2(-8, -24), Vector2(16, 14))
				if kind == "arrow" and e["type"] == "ares":
					er = Rect2((e["pos"] as Vector2) + Vector2(-10, -12), Vector2(20, 18))
				if er.has_point(np):
					s["dead"] = true
					_hit_enemy(e, ATDefs.ARROW_DMG if kind == "arrow" else ATDefs.STONE_DMG, kind, v.normalized())
					break
		else:
			var pr := Rect2(pos - ATDefs.P_BOX * 0.5 - Vector2(0, 8), ATDefs.P_BOX + Vector2(0, 8))
			if pr.has_point(np):
				s["dead"] = true
				hurt(3 if kind == "rock" else 2, np - v.normalized() * 6.0)
		if np.x < -8 or np.y < -8 or np.x > ATDefs.ROOM_W + 8 or np.y > ATDefs.ROOM_H + 8:
			s["dead"] = true
	var i := 0
	while i < shots.size():
		if shots[i]["dead"]:
			shots.remove_at(i)
		else:
			i += 1


func _shot_blocked(tx: int, ty: int, c: String) -> bool:
	if c in FLOOR_CHARS or c in "X~O^v":
		return false
	if c == "b":
		return false
	if c == "\"" or c == "p":
		return true
	return is_solid(tx, ty, "proj")


func _shot_hits_tile(s: Dictionary, tx: int, ty: int, c: String) -> void:
	var kind: String = s["kind"]
	var at := tile_center(tx, ty)
	if c == "E":
		var f: String = meta.get("eye", "")
		if kind == "arrow":
			if f != "" and not flags.has(f):
				flags[f] = true
				_changed()
				_ev("sfx", {"n": "at_switch"})
				_ev("sfx", {"n": "at_secret"})
				_ev("fx", {"k": "spark", "p": at})
				save_requested = true
		else:
			_ev("sfx", {"n": "at_tink"})
			if not flags.has(f):
				show_toast("Das Steinauge blinzelt nicht einmal. Steine sind ihm zu schwach.", "eye_stone")
		return
	if c == "*":
		_hit_crystal(tx, ty)
		return
	if c == "\"" or c == "p":
		if kind == "stone" or kind == "arrow":
			_break_tile(tx, ty, c)
		return
	_ev("fx", {"k": "pebble" if kind == "stone" else "spark", "p": (s["pos"] as Vector2)})
	_ev("sfx", {"n": "at_tink"})


func _hit_crystal(tx: int, ty: int) -> void:
	var f: String = meta.get("crystals", "")
	if f == "" or flags.has(f):
		return
	crystals["%d,%d" % [tx, ty]] = 10.0
	_ev("sfx", {"n": "at_crystal_on"})
	_ev("fx", {"k": "spark", "p": tile_center(tx, ty)})
	var total := 0
	for ty2 in ATDefs.ROWS:
		for tx2 in ATDefs.COLS:
			if tile(tx2, ty2) == "*":
				total += 1
	if crystals.size() >= total and total > 0:
		flags[f] = true
		_changed()
		_ev("sfx", {"n": "at_secret"})
		save_requested = true


func _crystal_step(dt: float) -> void:
	var f: String = meta.get("crystals", "")
	if f == "" or flags.has(f):
		return
	for k in crystals.keys():
		crystals[k] = float(crystals[k]) - dt
		if float(crystals[k]) <= 0.0:
			crystals.erase(k)
			_ev("sfx", {"n": "at_crystal_off"})


func crystal_lit(tx: int, ty: int) -> bool:
	var f: String = meta.get("crystals", "")
	return flags.has(f) or crystals.has("%d,%d" % [tx, ty])


# =================================================================== Sammeln ==================

func _pickups_step(dt: float) -> void:
	var i := 0
	while i < pickups.size():
		var p: Dictionary = pickups[i]
		p["t"] = float(p["t"]) + dt
		p["life"] = float(p["life"]) - dt
		if (p["pos"] as Vector2).distance_to(pos + Vector2(0, -4)) < 11.0 and float(p["t"]) > 0.25:
			_collect(String(p["kind"]))
			pickups.remove_at(i)
			continue
		if float(p["life"]) <= 0.0:
			pickups.remove_at(i)
			continue
		i += 1


func _collect(kind: String) -> void:
	match kind:
		"herz":
			hp = mini(max_hp, hp + 4)
			_ev("sfx", {"n": "at_heart"})
		"kristall":
			mana = mini(ATDefs.MANA_MAX, mana + 4)
			_ev("sfx", {"n": "at_crystal"})
		"kiesel":
			kiesel = mini(ATDefs.KIESEL_MAX, kiesel + 1)
			_ev("sfx", {"n": "at_kiesel"})
		"kiesel5":
			kiesel = mini(ATDefs.KIESEL_MAX, kiesel + 5)
			_ev("sfx", {"n": "at_kiesel"})
		"pfeile":
			arrows = mini(ATDefs.ARROWS_MAX, arrows + 5)
			_ev("sfx", {"n": "at_kiesel"})


## Gegenstand erhalten (Truhe, Figur, Boss)
func give_item(id: String) -> void:
	match id:
		"schwert", "steinhaut", "beben", "kern":
			flags[id] = true
		"bogen":
			flags[id] = true
			arrows = mini(ATDefs.ARROWS_MAX, arrows + 20)
		"herzcontainer":
			max_hp = mini(ATDefs.MAX_HP_CAP, max_hp + 4)
			hp = max_hp
		"herzteil":
			heart_pieces += 1
			if heart_pieces % 4 == 0:
				max_hp = mini(ATDefs.MAX_HP_CAP, max_hp + 4)
			hp = max_hp
		"trank":
			potions = 1
		"schluessel":
			var a := ATWorld.key_area(room_id)
			keys[a] = int(keys.get(a, 0)) + 1
		"grosser_schluessel":
			big_keys[ATWorld.key_area(room_id)] = true
		"pfeile":
			arrows = mini(ATDefs.ARROWS_MAX, arrows + 10)
		"kiesel20":
			kiesel = mini(ATDefs.KIESEL_MAX, kiesel + 20)
		"kiesel50":
			kiesel = mini(ATDefs.KIESEL_MAX, kiesel + 50)
	if id == "steinhaut":
		spell = ATDefs.Spell.SKIN
	elif id == "beben":
		spell = ATDefs.Spell.QUAKE
	save_requested = true


# =================================================================== Laden (Tilda) ============

const SHOP := [
	{"id": "pfeile", "name": "10 Pfeile", "preis": 15},
	{"id": "trank", "name": "Heiltrank", "preis": 40},
	{"id": "herzteil", "name": "Herzteil", "preis": 120},
]


## Kann der Spieler das kaufen? "" = ja, sonst Grund
func shop_reason(i: int) -> String:
	var it: Dictionary = SHOP[i]
	var id: String = it["id"]
	if id == "pfeile" and not flags.has("bogen"):
		return "Ohne Bogen nützen dir Pfeile nichts."
	if id == "pfeile" and arrows >= ATDefs.ARROWS_MAX:
		return "Dein Köcher ist schon voll."
	if id == "trank" and potions > 0:
		return "Du trägst schon einen Heiltrank."
	if id == "herzteil" and flags.has("laden_herzteil"):
		return "Das war mein einziges Herzteil."
	if kiesel < int(it["preis"]):
		return "Dafür reichen deine Kiesel nicht."
	return ""


func shop_buy(i: int) -> bool:
	if shop_reason(i) != "":
		return false
	var it: Dictionary = SHOP[i]
	kiesel -= int(it["preis"])
	var id: String = it["id"]
	if id == "herzteil":
		flags["laden_herzteil"] = true
	give_item(id)
	_ev("sfx", {"n": "at_buy"})
	return true


func shop_done() -> void:
	shop_open = false
	if mode == "script":
		_script_next()


# =================================================================== Sequenzen ================

func run_script(s: Array) -> void:
	if s.is_empty():
		return
	seq = s
	seq_i = 0
	seq_wait = 0.0
	dialog = {}
	mode = "script"
	p_state = "idle" if p_state in ["walk", "sword", "bow", "cast"] else p_state
	_script_next()


func _script_step() -> void:
	if shop_open:
		return
	if seq_wait > 0.0:
		seq_wait -= DT
		if seq_wait <= 0.0:
			seq_wait = 0.0
			seq_i += 1
			_script_next()
		return
	if not dialog.is_empty() or crawl != "":
		if in_advance:
			_ev("sfx", {"n": "at_text_next"})
			dialog = {}
			crawl = ""
			hold_item = ""
			if p_state == "hold":
				p_state = "idle"
			seq_i += 1
			_script_next()


func _script_next() -> void:
	while seq_i < seq.size():
		var c: Array = seq[seq_i]
		var cmd: String = c[0]
		match cmd:
			"say":
				dialog = {"speaker": String(c[1]), "text": String(c[2])}
				return
			"crawl":
				crawl = String(c[1])
				return
			"item":
				var id: String = c[1]
				give_item(id)
				hold_item = id
				p_state = "hold"
				dir = 0
				dialog = {"speaker": "", "text": ATStory.item_text(id), "item": id}
				_ev("sfx", {"n": "at_item"})
				_ev("item", {"id": id})
				return
			"wait":
				seq_wait = float(c[1])
				return
			"flag":
				flags[String(c[1])] = true
				_changed()
				save_requested = true
			"sfx":
				_ev("sfx", {"n": String(c[1])})
			"music":
				_ev("music", {"n": String(c[1])})
			"shake":
				shake_t = float(c[1])
			"black":
				black = bool(c[1])
			"heal":
				hp = max_hp
				mana = ATDefs.MANA_MAX
			"face":
				dir = int(c[1])
			"shop":
				shop_open = true
				seq_i += 1
				return
			"warp":
				seq_i += 1
				var rest := seq.slice(seq_i)
				seq = []
				dialog = {}
				start_fade(String(c[1]), tile_center(int(c[2]), int(c[3])), 0)
				if not rest.is_empty():
					trans["after"] = rest
				return
			"ending":
				ending = true
				seq_i += 1
				return
		seq_i += 1
	# fertig
	seq = []
	seq_i = 0
	if mode == "script":
		mode = "play"
		in_a = false


## Nach dem Abspann (vom Hauptskript aufgerufen)
func finish_ending() -> void:
	ending = false
	flags["durchgespielt"] = true
	hp = max_hp
	seq = []
	mode = "play"
	load_room("ow_2_2", tile_center(6, 4))
	dir = 0
	save_requested = true


# =================================================================== Übergänge ================

func _check_edges() -> void:
	if p_state == "fall":
		return
	var d := ""
	if pos.x < 4.0 and in_move.x < -0.2:
		d = "W"
	elif pos.x > ATDefs.ROOM_W - 4.0 and in_move.x > 0.2:
		d = "E"
	elif pos.y < 6.0 and in_move.y < -0.2:
		d = "N"
	elif pos.y > ATDefs.ROOM_H - 3.0 and in_move.y > 0.2:
		d = "S"
	if d == "":
		return
	var n := ATWorld.neighbor(room_id, d)
	if n.is_empty():
		return
	if n.get("fade", false):
		var at: Array = n["at"]
		start_fade(String(n["to"]), tile_center(int(at[0]), int(at[1])), 0 if d == "S" else (1 if d == "N" else dir))
		return
	_start_scroll(String(n["to"]), d)


func _start_scroll(to: String, d: String) -> void:
	var from_id := room_id
	var from_map := map.duplicate()
	var from_version := map_version
	var p := pos
	var np := p
	np = scroll_arrival(to, d, p)
	trans = {"kind": "scroll", "from": from_id, "from_map": from_map, "from_version": from_version, "dir": d,
		"t": 0.0, "dur": 0.62, "p_from": p, "p_to": np}
	load_room(to, np)
	mode = "scroll"


## Ankunft nach einem Raumwechsel über den Rand: eine Kachel hinter der Öffnung (nicht im Tor)
static func scroll_arrival(to: String, d: String, p: Vector2) -> Vector2:
	var np := p
	match d:
		"W":
			np.x = ATDefs.ROOM_W - 24.0
		"E":
			np.x = 24.0
		"N":
			np.y = ATDefs.ROOM_H - 22.0
		"S":
			np.y = 26.0
	var m: Array = ATWorld.room(to).get("map", [])
	var t := Vector2i(floori(np.x / T), floori(np.y / T))
	if not (ATDefs.tile_at(m, t.x, t.y) in FLOOR_CHARS):
		# auf die nächste freie Kachel entlang des Rands ausweichen
		for off in [1, -1, 2, -2]:
			var t2 := t + (Vector2i(off, 0) if d in ["N", "S"] else Vector2i(0, off))
			if ATDefs.tile_at(m, t2.x, t2.y) in FLOOR_CHARS:
				return Vector2(t2.x * T + T * 0.5, t2.y * T + T * 0.5)
	return np


func _scroll_step() -> void:
	trans["t"] = float(trans["t"]) + DT / float(trans["dur"])
	walk_t += DT
	if float(trans["t"]) >= 1.0:
		trans = {}
		mode = "play"
		_room_entered()


func start_fade(to: String, at: Vector2, face: int) -> void:
	trans = {"kind": "fade", "t": 0.0, "to": to, "at": at, "face": face, "loaded": false}
	mode = "fade"
	p_state = "idle"


func _fade_step() -> void:
	trans["t"] = float(trans["t"]) + DT / 0.32
	if float(trans["t"]) >= 1.0 and not bool(trans["loaded"]):
		trans["loaded"] = true
		load_room(String(trans["to"]), trans["at"])
		dir = int(trans["face"])
		dialog = {}
	if float(trans["t"]) >= 2.0:
		var after: Array = trans.get("after", [])
		trans = {}
		mode = "play"
		if not after.is_empty():
			run_script(after)
		else:
			_room_entered()


func _room_entered() -> void:
	var s := ATStory.script(String(meta.get("on_enter", "")), self)
	if not s.is_empty():
		run_script(s)


## Raum sofort betreten (Tests, Laden)
func warp(id: String, tx: int, ty: int) -> void:
	load_room(id, tile_center(tx, ty))
	mode = "play"


# =================================================================== Kacheln ==================

func tile(tx: int, ty: int) -> String:
	if ty < 0 or ty >= map.size() or tx < 0 or tx >= ATDefs.COLS:
		return "#"
	return map[ty][tx]


func set_tile(tx: int, ty: int, c: String) -> void:
	if ty < 0 or ty >= map.size() or tx < 0 or tx >= ATDefs.COLS:
		return
	var row := map[ty]
	map[ty] = row.substr(0, tx) + c + row.substr(tx + 1)
	dirty.append(Vector2i(tx, ty))
	map_version += 1


func _changed() -> void:
	dirty_full = true
	map_version += 1


func tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / T), floori(p.y / T))


func _tile_char_at(p: Vector2) -> String:
	var t := tile_of(p)
	return tile(t.x, t.y)


func _door_id_at(tx: int, ty: int) -> String:
	var d := ATWorld.edge_dir(tx, ty)
	if d == "":
		return ""
	var n := ATWorld.neighbor(room_id, d)
	if n.is_empty():
		return room_id + "|" + d
	return ATWorld.door_id(room_id, String(n["to"]))


func gate_open() -> bool:
	var g: String = meta.get("gate", "")
	if g == "":
		return false
	if g == "clear":
		return enemies_alive() == 0
	return flags.has(g)


func _bridge_open() -> bool:
	var b: String = meta.get("bridge", "")
	return b != "" and flags.has(b)


func door_open(tx: int, ty: int) -> bool:
	if boss_alive() and tile(tx, ty) == "B":
		return false      # Bosstür schließt sich hinter dem Spieler
	return opened.has(_door_id_at(tx, ty))


func boss_alive() -> bool:
	return not boss.is_empty() and not boss["dead"]


## Ist eine Kachel für diese Art von Beweger fest? mover: player, enemy, fly, proj
func is_solid(tx: int, ty: int, mover: String) -> bool:
	var c := tile(tx, ty)
	if c in FLOOR_CHARS or c == "^" or c == "v":
		return false
	match c:
		"X":
			return mover == "enemy"
		"O":
			return mover == "enemy"
		"~":
			return mover != "fly" and mover != "proj"
		"b":
			if _bridge_open():
				return false
			if meta.get("theme", "") in ["tempel", "turm"]:
				return mover == "enemy"
			return mover != "fly" and mover != "proj"
		"G":
			return not gate_open()
		"k", "B", "%":
			return not door_open(tx, ty)
		"C":
			return not _chest_hidden(tx, ty)
	return true


## Erstes Hindernis für eine Kiste an Position p (Mitte) – leer, wenn frei
func _box_blocker(p: Vector2, size: Vector2, mover: String) -> Dictionary:
	var r := Rect2(p - size * 0.5, size)
	var t0 := tile_of(r.position)
	var t1 := tile_of(r.end - Vector2(0.001, 0.001))
	for ty in range(t0.y, t1.y + 1):
		for tx in range(t0.x, t1.x + 1):
			if tx < 0 or tx >= ATDefs.COLS or ty < 0 or ty >= ATDefs.ROWS:
				if mover == "player" or mover == "proj":
					continue      # Ränder: Raumwechsel prüft _check_edges
				return {"tx": tx, "ty": ty}
			if is_solid(tx, ty, mover):
				return {"tx": tx, "ty": ty}
	if not block.is_empty():
		var br := Rect2((block["pos"] as Vector2) - Vector2(8, 8), Vector2(16, 16))
		if br.intersects(r) and mover != "fly":
			return {"kind": "block"}
	if mover == "player":
		for n in npcs:
			var nr := Rect2((n["pos"] as Vector2) - Vector2(6, 4), Vector2(12, 10))
			if nr.intersects(r):
				return {"kind": "npc"}
	return {}


func _update_lasers() -> void:
	lasers.clear()
	var ls: Dictionary = meta.get("lasers", {})
	for k: String in ls:
		var parts := k.split(",")
		var tx := parts[0].to_int()
		var ty := parts[1].to_int()
		var d: String = ls[k]
		var dv: Vector2i = ATWorld.DIRS[d]
		var cx := tx + dv.x
		var cy := ty + dv.y
		var bt: Vector2i = block["tile"] if not block.is_empty() and float(block["t"]) >= 1.0 else Vector2i(-9, -9)
		while cx >= 0 and cy >= 0 and cx < ATDefs.COLS and cy < ATDefs.ROWS:
			if Vector2i(cx, cy) == bt:
				break
			if is_solid(cx, cy, "proj") and tile(cx, cy) != "~":
				break
			cx += dv.x
			cy += dv.y
		var a := tile_center(tx, ty) + Vector2(dv) * 8.0
		var b := tile_center(cx, cy) - Vector2(dv) * 8.0
		lasers.append({"from": a, "to": b, "dir": d})


func _laser_rect(l: Dictionary) -> Rect2:
	var a: Vector2 = l["from"]
	var b: Vector2 = l["to"]
	var r := Rect2(a, Vector2.ZERO).expand(b)
	return r.grow(2.0)


# =================================================================== Hilfen ===================

func show_toast(text: String, once_key: String) -> void:
	if once_key != "":
		if _toast_once.has(once_key):
			return
		_toast_once[once_key] = true
	toast = text
	toast_t = 2.6


func _ev(t: String, d: Dictionary) -> void:
	d["t"] = t
	events.append(d)


func objective() -> String:
	return ATStory.objective(self)


# =================================================================== Spielstand ===============

func to_dict() -> Dictionary:
	var at := pos
	var rid := room_id
	if mode == "scroll" or mode == "fade":
		at = entry_pos
	if ATWorld.room(rid).has("boss") and not flags.has(String(ATWorld.room(rid).get("boss_flag", ""))):
		rid = String(checkpoint["room"])
		at = Vector2(float(checkpoint["x"]), float(checkpoint["y"]))
	return {
		"raum": rid, "x": snappedf(at.x, 0.1), "y": snappedf(at.y, 0.1), "richtung": dir,
		"herzen": hp, "herzen_max": max_hp, "magie": mana, "pfeile": arrows, "kiesel": kiesel,
		"schluessel": keys.duplicate(), "grosse_schluessel": big_keys.duplicate(),
		"merker": flags.keys(), "offen": opened.keys(), "besucht": visited.keys(),
		"trank": potions, "herzteile": heart_pieces, "tode": deaths, "besiegt": kills,
		"zeit": snappedf(play_time, 0.1), "zauber": ATDefs.SPELL_KEYS[spell],
		"kontrollpunkt": checkpoint.duplicate(),
	}


func from_dict(d: Dictionary) -> void:
	flags = {}
	for f in _arr(d.get("merker")):
		flags[str(f)] = true
	flags["steingeschoss"] = true
	flags["steinblock"] = true
	opened = {}
	for o in _arr(d.get("offen")):
		opened[str(o)] = true
	visited = {}
	for v in _arr(d.get("besucht")):
		visited[str(v)] = true
	max_hp = clampi(_int(d.get("herzen_max"), ATDefs.START_HP), 4, ATDefs.MAX_HP_CAP)
	hp = clampi(_int(d.get("herzen"), max_hp), 1, max_hp)
	mana = clampi(_int(d.get("magie"), ATDefs.MANA_MAX), 0, ATDefs.MANA_MAX)
	arrows = clampi(_int(d.get("pfeile"), 0), 0, ATDefs.ARROWS_MAX)
	kiesel = clampi(_int(d.get("kiesel"), 0), 0, ATDefs.KIESEL_MAX)
	keys = {"t": 0, "a": 0}
	var k = d.get("schluessel")
	if typeof(k) == TYPE_DICTIONARY:
		for a in ["t", "a"]:
			keys[a] = clampi(_int(k.get(a), 0), 0, 9)
	big_keys = {"t": false, "a": false}
	var bk = d.get("grosse_schluessel")
	if typeof(bk) == TYPE_DICTIONARY:
		for a in ["t", "a"]:
			big_keys[a] = bk.get(a) == true
	potions = clampi(_int(d.get("trank"), 0), 0, 1)
	heart_pieces = clampi(_int(d.get("herzteile"), 0), 0, 40)
	deaths = maxi(0, _int(d.get("tode"), 0))
	kills = maxi(0, _int(d.get("besiegt"), 0))
	var zt = d.get("zeit")
	play_time = maxf(0.0, float(zt)) if typeof(zt) in [TYPE_INT, TYPE_FLOAT] else 0.0
	spell = maxi(0, ATDefs.SPELL_KEYS.find(str(d.get("zauber", "steingeschoss"))))
	if not known_spell(spell):
		spell = 0
	var cp = d.get("kontrollpunkt")
	if typeof(cp) == TYPE_DICTIONARY and ATWorld.has_room(str(cp.get("room", ""))):
		checkpoint = {"room": str(cp["room"]), "x": float(_num(cp.get("x"), 104.0)), "y": float(_num(cp.get("y"), 72.0))}
	dir = clampi(_int(d.get("richtung"), 0), 0, 3)
	enter_saved(str(d.get("raum", "ow_2_2")), _num(d.get("x"), 104.0), _num(d.get("y"), 72.0))


static func _arr(v) -> Array:
	return v if typeof(v) == TYPE_ARRAY else []


static func _int(v, def: int) -> int:
	match typeof(v):
		TYPE_INT:
			return v
		TYPE_FLOAT:
			return int(v) if is_finite(v) else def
	return def


static func _num(v, def: float) -> float:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			var f := float(v)
			return f if is_finite(f) else def
	return def
