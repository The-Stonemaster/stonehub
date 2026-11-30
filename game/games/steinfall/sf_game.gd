class_name SFGame
extends RefCounted
## Regeln von Steinfall – moderne Standardregeln für Fallblock-Spiele, ohne Darstellung.
##
## Spielfeld 10 breit, 20 Reihen sichtbar, darüber 20 unsichtbare Pufferreihen.
## - Steine nach dem 7er-Beutel (jeder der sieben Steine einmal je Beutel, gemischt), 5 in der Vorschau
## - Drehen mit Wandsprüngen (SRS), Halten (einmal je Stein), Geisterstein, Soft und Hard Drop
## - Neue Steine erscheinen über dem Feld (Reihen 21/22) und rutschen sofort eine Reihe tiefer
## - Ablegen nach 0,5 s Bodenkontakt; Verschieben/Drehen setzt die Zeit zurück, höchstens 15-mal,
##   bis der Stein eine neue tiefste Reihe erreicht („Extended Placement“)
## - Punkte nach Guideline: Reihen, T-Spins (3-Ecken-Regel, Mini), Back-to-Back ×1,5, Kombos,
##   Feld leer (Perfect Clear), Soft Drop 1 und Hard Drop 2 Punkte je Reihe – alles × Level
## - Level steigt alle 10 Reihen, Fallgeschwindigkeit nach Guideline-Formel (ab Level 20: sofort)
## - Ende: Stein erscheint auf belegten Feldern (Block Out) oder liegt ganz über dem Feld (Lock Out)
##
## Modi: "marathon" (Level 1–15, geschafft nach 150 Reihen), "endlos" (ohne Ende),
##       "sprint" (40 Reihen auf Zeit, Level 1), "ultra" (2 Minuten auf Punkte, Level 1).
##
## Benutzung: start() → je Takt Aktionen (move, rotate, hold, hard_drop, soft_drop) und step(dt).
## Was passiert ist, steht in events (Liste von Dictionaries) und wird mit take_events() abgeholt.

const W := 10
const H := 40
const VISIBLE := 20
const SPAWN_ROW := 20            ## unterste belegte Reihe eines neuen Steins (erste unsichtbare Reihe)
const PREVIEW := 5
const LOCK_DELAY := 0.5
const MOVE_RESETS := 15
const ARE := 0.1                 ## Pause vor dem nächsten Stein, wenn keine Reihe voll war
const CLEAR_DELAY := 0.35        ## Abräumen der vollen Reihen (Animation)
const SOFT_DROP_FACTOR := 20.0   ## Soft Drop = 20-fache Fallgeschwindigkeit
const READY_TIME := 1.6          ## „Bereit“ + „Los!“ vor dem ersten Stein
const GO_AT := 0.9               ## ab hier steht „Los!“ da
const LINES_PER_LEVEL := 10
const MARATHON_LINES := 150
const MARATHON_MAX_LEVEL := 15
const SPRINT_LINES := 40
const ULTRA_TIME := 120.0
const MAX_GRAVITY := 1200.0      ## Reihen je Sekunde: 20 je Bild bei 60 Bildern/s („20G“)
const MAX_START_LEVEL := 15

const LINE_POINTS := [0, 100, 300, 500, 800]
const MINI_POINTS := [100, 200, 400, 400]
const TSPIN_POINTS := [400, 800, 1200, 1600]
const ALL_CLEAR_POINTS := [0, 800, 1200, 1800, 2000]
const ALL_CLEAR_B2B_QUAD := 3200
const STAT_KEYS := ["", "singles", "doubles", "triples", "quads"]

const MODES := ["marathon", "endlos", "sprint", "ultra"]

enum Phase { READY, FALLING, ARE, CLEARING, OVER, DONE }
enum Spin { NONE, MINI, FULL }

var mode := "marathon"
var start_level := 1
var level := 1
var lines := 0
var score := 0
var time := 0.0                  ## Spielzeit ab „Los!“ (Sprint: bis zur 40. Reihe)
var phase := Phase.READY
var phase_time := 0.0
var combo := -1                  ## -1 = keine Kombo; 1 = zweite Reihen-Ablage in Folge …
var b2b := false                 ## letzte Reihen-Ablage war schwierig (Vierer oder T-Spin)
var end_reason := ""             ## "block_out", "lock_out", "goal", "time"
var goal_reached := false

var grid := PackedByteArray()    ## W × H, 0 = leer, sonst Steinart 1–7
var queue: Array[int] = []
var hold_type := 0
var hold_used := false

var cur := 0                     ## fallender Stein (0 = keiner)
var rot := 0
var px := 0
var py := 0
var soft_drop := false

var stats := {}
var events: Array[Dictionary] = []

var _gravity_acc := 0.0
var _lock_timer := 0.0
var _resets_left := MOVE_RESETS
var _lowest := 0
var _landed := false             ## Bodenkontakt seit der tiefsten Reihe → Züge zählen
var _last_rotate := false        ## letzte erfolgreiche Aktion war eine Drehung (für T-Spins)
var _last_kick := -1
var _pending_rotate := 0         ## Drehen/Halten vor dem Erscheinen (IRS/IHS)
var _pending_hold := false
var _clear_rows: Array[int] = []
var _rng := RandomNumberGenerator.new()


func start(p_mode: String, p_start_level: int = 1, seed: int = -1) -> void:
	mode = p_mode if p_mode in MODES else "marathon"
	start_level = clampi(p_start_level, 1, MAX_START_LEVEL) if mode in ["marathon", "endlos"] else 1
	level = start_level
	lines = 0
	score = 0
	time = 0.0
	combo = -1
	b2b = false
	end_reason = ""
	goal_reached = false
	grid = PackedByteArray()
	grid.resize(W * H)
	grid.fill(0)
	queue.clear()
	hold_type = 0
	hold_used = false
	cur = 0
	soft_drop = false
	_pending_rotate = 0
	_pending_hold = false
	_clear_rows.clear()
	if seed >= 0:
		_rng.seed = seed
	else:
		_rng.randomize()
	_fill_queue()
	stats = {"pieces": 0, "singles": 0, "doubles": 0, "triples": 0, "quads": 0, "tspins": 0,
		"max_combo": 0, "all_clears": 0, "b2b": 0}
	events.clear()
	phase = Phase.READY
	phase_time = 0.0


func take_events() -> Array[Dictionary]:
	var e := events
	events = []
	return e


# --- Takt ----------------------------------------------------------------------------

func step(dt: float) -> void:
	match phase:
		Phase.READY:
			phase_time += dt
			if phase_time >= READY_TIME:
				_spawn_next()
		Phase.FALLING:
			_advance_time(dt)
			if phase == Phase.FALLING:
				_apply_gravity(dt)
		Phase.ARE:
			_advance_time(dt)
			if phase == Phase.ARE:
				phase_time += dt
				if phase_time >= ARE:
					_spawn_next()
		Phase.CLEARING:
			_advance_time(dt)
			if phase == Phase.CLEARING:
				phase_time += dt
				if phase_time >= CLEAR_DELAY:
					_collapse()
					if goal_reached:
						_finish("goal")
					else:
						_spawn_next()


func _advance_time(dt: float) -> void:
	if goal_reached:
		return
	time += dt
	if mode == "ultra" and time >= ULTRA_TIME:
		time = ULTRA_TIME
		_finish("time")


## Fallgeschwindigkeit in Reihen je Sekunde (Guideline: Sekunden je Reihe = (0,8 − (L−1)·0,007)^(L−1)).
static func gravity(lv: int) -> float:
	var l := clampi(lv, 1, 20)
	var sec := pow(0.8 - (l - 1) * 0.007, l - 1)
	return minf(1.0 / sec, MAX_GRAVITY)


func _apply_gravity(dt: float) -> void:
	var rate := gravity(level)
	if soft_drop:
		rate = minf(rate * SOFT_DROP_FACTOR, MAX_GRAVITY)
	_gravity_acc += rate * dt
	var moved := 0
	while _gravity_acc >= 1.0:
		if _fits(cur, rot, px, py - 1):
			py -= 1
			_gravity_acc -= 1.0
			moved += 1
			_check_lowest()
		else:
			_gravity_acc = 0.0
			break
	if moved > 0:
		_last_rotate = false
		if soft_drop:
			score += moved
	if not _fits(cur, rot, px, py - 1):
		_gravity_acc = 0.0
		_landed = true
		_lock_timer += dt
		if _lock_timer >= LOCK_DELAY - 0.0001 or _resets_left <= 0:
			_lock(false)


func _check_lowest() -> void:
	if py < _lowest:
		_lowest = py
		_resets_left = MOVE_RESETS
		_lock_timer = 0.0
		_landed = false


## Nach erfolgreichem Verschieben/Drehen: Ablegezeit zurücksetzen (höchstens 15-mal je Reihe).
func _after_shift() -> void:
	if _landed and _resets_left > 0:
		_resets_left -= 1
		_lock_timer = 0.0
	_check_lowest()


# --- Aktionen ------------------------------------------------------------------------

func move(dx: int) -> bool:
	if phase != Phase.FALLING or cur == 0:
		return false
	if not _fits(cur, rot, px + dx, py):
		return false
	px += dx
	_last_rotate = false
	_after_shift()
	events.append({"type": "move"})
	return true


## dir = 1: im Uhrzeigersinn, -1: gegen den Uhrzeigersinn.
func rotate(dir: int) -> bool:
	if phase != Phase.FALLING or cur == 0:
		if phase in [Phase.READY, Phase.ARE, Phase.CLEARING]:
			_pending_rotate = dir
		return false
	if cur == SFPieces.O:
		return false
	var to := (rot + dir + 4) % 4
	var tests := SFPieces.kicks(cur, rot, to)
	for i in tests.size():
		var k: Vector2i = tests[i]
		if _fits(cur, to, px + k.x, py + k.y):
			px += k.x
			py += k.y
			rot = to
			_last_rotate = true
			_last_kick = i
			_after_shift()
			events.append({"type": "rotate", "kick": i})
			return true
	return false


func hold() -> bool:
	if phase != Phase.FALLING or cur == 0:
		if phase in [Phase.READY, Phase.ARE, Phase.CLEARING]:
			_pending_hold = true
		return false
	if hold_used:
		events.append({"type": "hold_denied"})
		return false
	var prev := cur
	if hold_type == 0:
		hold_type = prev
		_spawn(_take_next())
	else:
		var t := hold_type
		hold_type = prev
		_spawn(t)
	hold_used = true
	events.append({"type": "hold", "piece": hold_type})
	return true


func hard_drop() -> bool:
	if phase != Phase.FALLING or cur == 0:
		return false
	var dist := 0
	while _fits(cur, rot, px, py - 1):
		py -= 1
		dist += 1
	if dist > 0:
		_last_rotate = false
	score += 2 * dist
	events.append({"type": "hard_drop", "rows": dist, "cells": current_cells(), "piece": cur})
	_lock(true)
	return true


# --- Erscheinen, Ablegen, Abräumen ------------------------------------------------------

func _fill_queue() -> void:
	while queue.size() <= PREVIEW:
		var bag: Array[int] = []
		bag.assign(SFPieces.TYPES)
		for i in range(bag.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp := bag[i]
			bag[i] = bag[j]
			bag[j] = tmp
		queue.append_array(bag)


func _take_next() -> int:
	var t: int = queue.pop_front()
	_fill_queue()
	return t


func _spawn_next() -> void:
	hold_used = false
	_spawn(_take_next())
	if phase == Phase.FALLING and _pending_hold:
		_pending_hold = false
		hold()
	if phase == Phase.FALLING and _pending_rotate != 0:
		var d := _pending_rotate
		_pending_rotate = 0
		rotate(d)
	_pending_hold = false
	_pending_rotate = 0


func _spawn(t: int) -> void:
	cur = t
	rot = 0
	px = SFPieces.spawn_x(t)
	py = SPAWN_ROW - SFPieces.min_y(t, 0)
	_gravity_acc = 0.0
	_lock_timer = 0.0
	_resets_left = MOVE_RESETS
	_landed = false
	_last_rotate = false
	_last_kick = -1
	phase = Phase.FALLING
	phase_time = 0.0
	if not _fits(cur, rot, px, py):
		_game_over("block_out")
		return
	if _fits(cur, rot, px, py - 1):
		py -= 1  # Guideline: sofort eine Reihe tiefer, wenn frei
	_lowest = py
	events.append({"type": "spawn", "piece": t})


func _lock(hard: bool) -> void:
	var cells := current_cells()
	var spin := _detect_spin()
	var t := cur
	var above := true
	for c in cells:
		grid[c.y * W + c.x] = t
		if c.y < VISIBLE:
			above = false
	cur = 0
	stats["pieces"] += 1
	events.append({"type": "lock", "cells": cells, "piece": t, "hard": hard})
	if above:
		_game_over("lock_out")
		return
	var full := _full_rows(cells)
	_score(full, spin, t)
	if full.size() > 0:
		_clear_rows = full
		phase = Phase.CLEARING
	else:
		phase = Phase.ARE
	phase_time = 0.0


func _score(full: Array[int], spin: int, t: int) -> void:
	var n := full.size()
	var base := 0
	match spin:
		Spin.FULL:
			base = TSPIN_POINTS[n]
		Spin.MINI:
			base = MINI_POINTS[mini(n, 3)]
		_:
			base = LINE_POINTS[n]
	var difficult := n > 0 and (n == 4 or spin != Spin.NONE)
	var b2b_bonus := false
	if difficult:
		if b2b:
			b2b_bonus = true
			base = base * 3 / 2
			stats["b2b"] += 1
		b2b = true
	elif n > 0:
		b2b = false
	var pts := base * level
	if n > 0:
		combo += 1
		if combo > 0:
			pts += 50 * combo * level
	else:
		combo = -1
	var all_clear := n > 0 and _empty_without(full)
	if all_clear:
		pts += (ALL_CLEAR_B2B_QUAD if n == 4 and b2b_bonus else ALL_CLEAR_POINTS[n]) * level
		stats["all_clears"] += 1
	score += pts
	if spin != Spin.NONE:
		stats["tspins"] += 1
	if n > 0:
		stats[STAT_KEYS[n]] += 1
		stats["max_combo"] = maxi(stats["max_combo"], combo)
	if n > 0 or spin != Spin.NONE:
		events.append({"type": "clear", "rows": full, "lines": n, "spin": spin, "b2b": b2b_bonus,
			"combo": combo, "all_clear": all_clear, "points": pts, "piece": t})
	if n > 0:
		var old_level := level
		lines += n
		_update_level()
		if level > old_level:
			events.append({"type": "level_up", "level": level})
		if (mode == "marathon" and lines >= MARATHON_LINES) or (mode == "sprint" and lines >= SPRINT_LINES):
			goal_reached = true
			events.append({"type": "goal"})


func _update_level() -> void:
	match mode:
		"marathon":
			level = mini(start_level + lines / LINES_PER_LEVEL, MARATHON_MAX_LEVEL)
		"endlos":
			level = start_level + lines / LINES_PER_LEVEL
		_:
			level = 1


## T-Spin nach der 3-Ecken-Regel: letzte Aktion war eine Drehung und mindestens drei der vier
## Ecken um die Mitte des T sind belegt (Wand und Boden zählen mit). Liegen beide Ecken auf der
## Seite, in die das T zeigt, ist es eine volle T-Spin, sonst eine Mini – außer der letzte
## Wandsprung-Versuch (TST-Kick) wurde gebraucht.
func _detect_spin() -> int:
	if cur != SFPieces.T or not _last_rotate:
		return Spin.NONE
	var cx := px + 1
	var cy := py + 1
	var corners := [Vector2i(-1, 1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, -1)]  # oben links, oben rechts, unten rechts, unten links
	var occ: Array[bool] = []
	var count := 0
	for c: Vector2i in corners:
		var o := occupied(cx + c.x, cy + c.y)
		occ.append(o)
		if o:
			count += 1
	if count < 3:
		return Spin.NONE
	var front: Array = [[0, 1], [1, 2], [2, 3], [3, 0]][rot]
	if (occ[front[0]] and occ[front[1]]) or _last_kick == 4:
		return Spin.FULL
	return Spin.MINI


## Volle Reihen – nur die Reihen des gerade abgelegten Steins können voll geworden sein (höchstens 4).
func _full_rows(cells: Array[Vector2i]) -> Array[int]:
	var rows: Array[int] = []
	for y in H:
		var touched := false
		for c in cells:
			if c.y == y:
				touched = true
		if not touched:
			continue
		var full := true
		for x in W:
			if grid[y * W + x] == 0:
				full = false
				break
		if full:
			rows.append(y)
	return rows


func _empty_without(rows: Array[int]) -> bool:
	for y in H:
		if y in rows:
			continue
		for x in W:
			if grid[y * W + x] != 0:
				return false
	return true


func _collapse() -> void:
	var g := PackedByteArray()
	g.resize(W * H)
	g.fill(0)
	var dst := 0
	for y in H:
		if y in _clear_rows:
			continue
		for x in W:
			g[dst * W + x] = grid[y * W + x]
		dst += 1
	grid = g
	_clear_rows.clear()


func _game_over(reason: String) -> void:
	phase = Phase.OVER
	end_reason = reason
	events.append({"type": "game_over", "reason": reason})


func _finish(reason: String) -> void:
	phase = Phase.DONE
	end_reason = reason
	cur = 0
	events.append({"type": "finish", "reason": reason})


# --- Abfragen ------------------------------------------------------------------------

func occupied(x: int, y: int) -> bool:
	if x < 0 or x >= W or y < 0:
		return true
	if y >= H:
		return false
	return grid[y * W + x] != 0


func cell(x: int, y: int) -> int:
	if x < 0 or x >= W or y < 0 or y >= H:
		return 0
	return grid[y * W + x]


func _fits(t: int, r: int, x: int, y: int) -> bool:
	for c in SFPieces.cells(t, r):
		var gx := x + c.x
		var gy := y + c.y
		if gx < 0 or gx >= W or gy < 0:
			return false
		if gy < H and grid[gy * W + gx] != 0:
			return false
	return true


func fits(t: int, r: int, x: int, y: int) -> bool:
	return _fits(t, r, x, y)


func cells_at(t: int, r: int, x: int, y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in SFPieces.cells(t, r):
		out.append(Vector2i(x + c.x, y + c.y))
	return out


func current_cells() -> Array[Vector2i]:
	if cur == 0:
		var none: Array[Vector2i] = []
		return none
	return cells_at(cur, rot, px, py)


## Reihe, in der der Stein beim Hard Drop landen würde (Geisterstein).
func ghost_y() -> int:
	if cur == 0:
		return py
	var y := py
	while _fits(cur, rot, px, y - 1):
		y -= 1
	return y


func clearing_rows() -> Array[int]:
	return _clear_rows


## 0..1: wie weit die Ablegezeit des liegenden Steins abgelaufen ist (für die Darstellung).
func lock_progress() -> float:
	if phase != Phase.FALLING or cur == 0 or _fits(cur, rot, px, py - 1):
		return 0.0
	return clampf(_lock_timer / LOCK_DELAY, 0.0, 1.0)


func lines_goal() -> int:
	match mode:
		"marathon":
			return MARATHON_LINES
		"sprint":
			return SPRINT_LINES
	return 0


func playing() -> bool:
	return phase in [Phase.FALLING, Phase.ARE, Phase.CLEARING]


func ended() -> bool:
	return phase == Phase.OVER or phase == Phase.DONE
