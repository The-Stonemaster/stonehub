class_name JPBot
extends RefCounted
## Einfacher Kletter-Bot: folgt dem Hauptweg nach oben. Spielt die Vorführung hinter dem Titelbild und
## prüft in den Tests, dass die erzeugte Welt schaffbar ist. Weicht Gegnern nur aus, indem er auf die
## andere Seite der Zielplattform springt; Trümmer, Krähen und Nebel ignoriert er.

const D = preload("res://games/jumpocalypse/jp_defs.gd")

var locked: Dictionary = {}
var _last_jump := false
var _stuck_t := 0.0
var _last_ground := 0
var _run_dir := 1.0


func reset() -> void:
	locked = {}
	_last_jump = false
	_stuck_t = 0.0
	_last_ground = 0


func _aim(r: JPRun, t: Dictionary) -> float:
	var w: float = t["w"]
	var aim: float = t["x"] + w * 0.5
	for f: Dictionary in r.foes:
		if not f["dead"] and f["kind"] != D.Foe.CROW and f["plat"].get("id", -1) == t["id"]:
			aim = t["x"] + (w - 8.0 if f["x"] + 6.0 < aim else 8.0)
	return aim


## Setzt die Eingaben des Laufs für den nächsten Takt.
func drive(r: JPRun) -> void:
	var target: Dictionary = locked
	if r.on_ground or target.is_empty() or not r.platforms.has(target):
		target = {}
		for p: Dictionary in r.platforms:
			if not p["main"] or p["y"] >= r.pos.y - 2.0:
				continue
			if target.is_empty() or p["y"] > target["y"]:
				target = p
		locked = target
	r.in_jump_pressed = false
	r.in_down = false
	if target.is_empty():
		r.in_x = 0.0
		return
	var w: float = target["w"]
	var aim := _aim(r, target)
	var dx := aim - r.pos.x
	var rise: float = r.pos.y - target["y"]
	var edge := maxf(0.0, maxf(target["x"] - r.pos.x - r.half_w, r.pos.x - r.half_w - (target["x"] + w)))
	if r.on_ground:
		if r.ground_id != _last_ground:
			_last_ground = r.ground_id
			_stuck_t = 0.0
		_stuck_t += D.DT
		r.in_run = edge > 36.0 or rise > 54.0
		var fast := absf(r.vel.x) > 120.0
		var reach := 26.0 + maxf(0.0, 60.0 - rise) * 1.1 + (34.0 if fast else 0.0)
		var ok_target: bool = target["solid"] and rise < (70.0 if fast else 58.0)
		if target["type"] == D.Plat.VINE and (r.vine_state(target) != 0 or float(target["t"]) > D.VINE_ON - 0.6):
			ok_target = false
		var need_run := rise >= 54.0 and not fast
		r.in_x = signf(dx) if absf(dx) > 2.0 else 0.0
		var moving_ok := edge <= 6.0 or r.vel.x * signf(dx) > 60.0
		if ok_target and edge <= reach and moving_ok and not need_run and not _last_jump:
			r.in_jump_pressed = true
		elif need_run and edge <= reach + 30.0:
			# Anlauf: auf der eigenen Plattform hin und her rennen
			var gp := r.platform_by_id(r.ground_id)
			if not gp.is_empty():
				if r.pos.x > gp["x"] + gp["w"] - 6.0:
					_run_dir = -1.0
				elif r.pos.x < gp["x"] + 6.0:
					_run_dir = 1.0
			r.in_x = _run_dir
		if not target["solid"] or (target["type"] == D.Plat.VINE and not ok_target):
			r.in_x = 0.0 if edge < 30.0 else r.in_x
		if _stuck_t > 4.0:
			r.in_x = 1.0 if int(_stuck_t) % 2 == 0 else -1.0
			r.in_run = true
			if not _last_jump:
				r.in_jump_pressed = true
		r.in_jump_held = true
	else:
		r.in_jump_held = r.vel.y < 0.0
		var vmax: float = (D.RUN if r.in_run else D.WALK) * float(r.chara["run"])
		var desired := clampf(dx * 3.0, -vmax, vmax)
		r.in_x = clampf(desired / vmax, -1.0, 1.0)
		if absf(desired - r.vel.x) > 30.0:
			r.in_x = signf(desired - r.vel.x)
	_last_jump = r.in_jump_pressed
