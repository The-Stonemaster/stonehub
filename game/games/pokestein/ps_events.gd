class_name PSEvents
extends RefCounted
## Führt Ereignis-Skripte aus (Listen von Befehlen, siehe PSStory). Ein Befehl kann warten: auf die Textbox,
## auf laufende Figuren, auf eine Zeit oder auf das Spiel (Kampf, Laden, Menüs) – dann ruft das Spiel resume().
##
## Befehle: say, ask, if, flag, unflag, give, take, money, mon, battle, rival, wild, heal, walk, face, emote,
## warp, sound, music, wait, power, fragment, starter, name, shop, pc, rest, fossil, refresh, end, credits,
## shake, call, heal_spot, fade_out, fade_in, clock, chronik, flash

var host: Node
var game: PSGame
var world: PSWorld
var dialog: PSDialog
var stack: Array = []          ## [[Befehle, Index, npc], …]
var waiting := ""              ## "", "dialog", "walk", "time", "host"
var wait_t := 0.0
var answer := -1
var running := false
var npc: Dictionary = {}       ## Person, die das Skript ausgelöst hat
var aborted := false


func setup(h: Node, g: PSGame, w: PSWorld, d: PSDialog) -> void:
	host = h
	game = g
	world = w
	dialog = d


## Skript starten: id (aus PSStory.SCRIPTS), Liste von Befehlen oder einfacher Text
func run(script, who: Dictionary = {}) -> void:
	var list := PSEvents.resolve(script)
	if list.is_empty():
		return
	stack = [[list, 0]]
	npc = who
	running = true
	waiting = ""
	aborted = false
	world.locked = true


static func resolve(script) -> Array:
	if typeof(script) == TYPE_ARRAY:
		return script
	if typeof(script) == TYPE_STRING:
		var s := String(script)
		if PSStory.scripts().has(s):
			return PSStory.scripts()[s]
		return [["say", s]]
	return []


func abort() -> void:
	stack.clear()
	running = false
	waiting = ""
	aborted = true
	world.locked = false
	dialog.close()


func resume() -> void:
	if waiting == "host":
		waiting = ""


func text(s: String) -> String:
	var t := s.replace("{name}", game.player_name).replace("{rivale}", game.rival_name).replace("{wesen}", game.power_user())
	if game.starter != "":
		t = t.replace("{starter}", String(PSSpecies.get_sp(game.starter)["n"]))
	return t


func update(dt: float) -> void:
	if not running:
		return
	var guard := 0
	while running and guard < 200:
		guard += 1
		match waiting:
			"dialog":
				if dialog.active:
					return
				answer = dialog.result
				waiting = ""
			"walk":
				if not world.npcs_idle() or world.moving or world.player_path != "":
					return
				waiting = ""
			"time":
				wait_t -= dt
				if wait_t > 0.0:
					return
				waiting = ""
			"host":
				return
		if stack.is_empty():
			running = false
			world.locked = false
			return
		var top: Array = stack[stack.size() - 1]
		var list: Array = top[0]
		var pc: int = top[1]
		if pc >= list.size():
			stack.pop_back()
			continue
		top[1] = pc + 1
		_exec(list[pc])


func _who_npc(who: String) -> Dictionary:
	if who == "self":
		return npc
	return world.npc_by_id(who)


func _exec(cmd: Array) -> void:
	var op := String(cmd[0])
	match op:
		"say":
			var who := ""
			if cmd.size() > 2:
				who = String(cmd[2])
			elif not npc.is_empty():
				who = String((npc["obj"] as Dictionary).get("name", ""))
			dialog.say(text(String(cmd[1])), text(who))
			waiting = "dialog"
		"ask":
			var who2 := String(cmd[3]) if cmd.size() > 3 else (String((npc["obj"] as Dictionary).get("name", "")) if not npc.is_empty() else "")
			var opts: Array = cmd[2] if cmd.size() > 2 else ["Ja", "Nein"]
			dialog.say(text(String(cmd[1])), text(who2), opts)
			waiting = "dialog"
		"if":
			var ok := false
			var cond := String(cmd[1])
			if cond.begins_with("antwort="):
				ok = answer == int(cond.substr(8))
			else:
				ok = game.check(cond, world.map.outdoors)
			if ok:
				stack.append([cmd[2], 0])
			elif cmd.size() > 3:
				stack.append([cmd[3], 0])
		"flag":
			game.set_flag(String(cmd[1]))
			world.refresh_visibility()
		"unflag":
			game.set_flag(String(cmd[1]), false)
			world.refresh_visibility()
		"give":
			var n := int(cmd[2]) if cmd.size() > 2 else 1
			game.add_item(String(cmd[1]), n)
			StonehubSound.play("ps_item")
			var nm := PSItems.item_name(String(cmd[1]))
			dialog.say(text("{name} erhält %s!" % (nm if n == 1 else "%d × %s" % [n, nm])))
			waiting = "dialog"
		"take":
			game.remove_item(String(cmd[1]), int(cmd[2]) if cmd.size() > 2 else 1)
		"money":
			game.money = maxi(0, game.money + int(cmd[1]))
		"mon":
			var m := PSMon.create(String(cmd[1]), int(cmd[2]))
			m.met = String(world.map.def.get("name", ""))
			var where := game.give_mon(m)
			StonehubSound.play("ps_fanfare")
			dialog.say(text("{name} erhält %s!" % m.name()) + ("" if where == "team" else " Es wird ins Gehege geschickt."))
			waiting = "dialog"
		"battle":
			waiting = "host"
			host.call("event_battle", String(cmd[1]), npc)
		"rival":
			waiting = "host"
			host.call("event_battle", "rivale_%d" % int(cmd[1]), npc)
		"wild":
			waiting = "host"
			host.call("event_wild", String(cmd[1]), int(cmd[2]), String(cmd[3]) if cmd.size() > 3 else "wild")
		"heal":
			game.heal_team()
			StonehubSound.play("ps_heal")
			waiting = "host"
			host.call("event_heal_flash")
		"walk":
			var who3 := String(cmd[1])
			if who3 == "player":
				world.player_path = String(cmd[2])
			else:
				var n2 := _who_npc(who3)
				if not n2.is_empty():
					n2["path"] = String(n2["path"]) + String(cmd[2])
			waiting = "walk"
		"face":
			var who4 := String(cmd[1])
			if who4 == "player":
				world.dir = String(cmd[2])
			else:
				var n3 := _who_npc(who4)
				if not n3.is_empty():
					if String(cmd[2]) == "player":
						n3["dir"] = _toward(n3)
					else:
						n3["dir"] = String(cmd[2])
		"emote":
			var n4 := _who_npc(String(cmd[1]))
			if not n4.is_empty():
				n4["emote"] = 0.9
				StonehubSound.play("ps_alert")
				wait_t = 0.6
				waiting = "time"
		"warp":
			waiting = "host"
			host.call("event_warp", String(cmd[1]), int(cmd[2]), int(cmd[3]), String(cmd[4]) if cmd.size() > 4 else "")
		"sound":
			StonehubSound.play(String(cmd[1]))
		"music":
			host.call("set_music", String(cmd[1]))
		"wait":
			wait_t = float(cmd[1])
			waiting = "time"
		"power":
			var p := String(cmd[1])
			if not game.powers.has(p):
				game.powers.append(p)
			StonehubSound.play("ps_fanfare")
			dialog.say(text("Neue Feldkraft: %s! %s" % [PSGame.POWER_NAMES[p], PSGame.POWER_TEXT[p]]))
			waiting = "dialog"
		"fragment":
			var f := int(cmd[1])
			if not game.fragments.has(f):
				game.fragments.append(f)
				game.fragments.sort()
			waiting = "host"
			host.call("event_fragment", f)
		"starter", "name", "shop", "pc", "rest", "fossil", "credits", "chronik":
			waiting = "host"
			host.call("event_menu", op, cmd.slice(1))
		"refresh":
			world.refresh_visibility()
		"end":
			stack.clear()
		"shake":
			host.call("event_shake")
		"call":
			stack.append([PSEvents.resolve(String(cmd[1])), 0])
		"heal_spot":
			game.heal_spot = {"map": world.map.id, "x": int(cmd[1]), "y": int(cmd[2])}
		"heal_spot_here":
			game.heal_spot = {"map": world.map.id, "x": world.pos.x, "y": world.pos.y, "inst": game.interior_inst,
				"ret": game.interior_return.duplicate()}
		"fade_out":
			waiting = "host"
			host.call("event_fade", true)
		"fade_in":
			waiting = "host"
			host.call("event_fade", false)
		"clock":
			game.minute = int(cmd[1])
			world.refresh_visibility()
		"flash":
			waiting = "host"
			host.call("event_heal_flash")
		_:
			push_warning("PSEvents: unbekannter Befehl " + op)


func _toward(n: Dictionary) -> String:
	var d := world.pos - Vector2i(int(n["x"]), int(n["y"]))
	if absi(d.x) > absi(d.y):
		return "e" if d.x > 0 else "w"
	return "s" if d.y > 0 else "n"
