class_name PSBattle
extends RefCounted
## Rundenkampf 1 gegen 1 (reine Logik). Jede Runde erzeugt eine Liste von Ereignissen, die die Oberfläche
## nacheinander abspielt: {"t": "text"/"move"/"hp"/"faint"/"send"/"status"/"stat"/"exp"/"levelup"/"learn"/
## "throw"/"hit"/"miss"/"rhythm"/"end", …}.
## Seiten: 0 = Spieler, 1 = Gegner. Arten: "wild", "trainer", "rival", "guardian", "legend".
## Schaden: ((2·Stufe/5 + 2) · Stärke · A/D / 50 + 2) · Volltreffer 1,5 · Zufall 0,85–1 · gleicher Typ 1,5 · Typ.
## Tag und Nacht: Wesen mit Rhythmus sind draußen in ihrer Zeit stärker (Kraft/Essenz ×1,25, Tempo ×1,1),
## in der falschen Zeit schwächer (Kraft/Essenz ×0,8). Dämmerung und unter Tage sind neutral.

const STRUGGLE := {"n": "Verzweiflung", "t": "", "c": "K", "p": 50, "a": 0, "pp": 1, "recoil": 0.25}
const CRIT_CHANCE := [1.0 / 16.0, 1.0 / 8.0, 1.0 / 4.0, 1.0 / 2.0]

var kind := "wild"
var teams: Array = [[], []]
var active: Array[int] = [0, 0]
var phase := "tag"
var outdoors := true
var inv := {}
var trainer_name := ""
var enemy_items: Array = []
var rng := RandomNumberGenerator.new()
var events: Array[Dictionary] = []
var over := false
var result := ""
var need_switch := false
var turn := 0
var run_attempts := 0
var participants := {}
var leveled := {}            ## uid → true (für Entwicklungen nach dem Kampf)
var caught_mon: PSMon
var smart := false           ## Rivale und Geister wählen klüger
var caught_set := {}         ## schon gebannte Arten (Anzeige im Kampf)
var vol: Array = [{}, {}]
var _fainted_done := {}


func setup(player: Array, enemy: Array, battle_kind: String, ctx: Dictionary = {}) -> void:
	teams = [player, enemy]
	kind = battle_kind
	phase = String(ctx.get("phase", "tag"))
	outdoors = bool(ctx.get("outdoors", true))
	if not outdoors:
		phase = "unter"
	inv = ctx.get("inv", {})
	trainer_name = String(ctx.get("trainer", ""))
	enemy_items = (ctx.get("items", []) as Array).duplicate()
	smart = kind == "rival" or kind == "guardian" or bool(ctx.get("smart", false))
	caught_set = ctx.get("caught", {})
	if ctx.has("seed"):
		rng.seed = int(ctx["seed"])
	else:
		rng.randomize()
	active = [_first_alive(0), 0]
	vol = [_fresh_vol(), _fresh_vol()]


func _fresh_vol() -> Dictionary:
	return {"st": {"kraft": 0, "haerte": 0, "essenz": 0, "wille": 0, "tempo": 0, "genau": 0, "ausweich": 0},
		"conf": 0, "seed": false, "prot": 0, "protected": false, "flinch": false, "moved": false}


func game_caught(sp: String) -> bool:
	return caught_set.has(sp)


func mon(side: int) -> PSMon:
	return teams[side][active[side]]


func _first_alive(side: int) -> int:
	for i in teams[side].size():
		if not (teams[side][i] as PSMon).fainted():
			return i
	return 0


func alive_count(side: int) -> int:
	var n := 0
	for m: PSMon in teams[side]:
		if not m.fainted():
			n += 1
	return n


func _say(s: String) -> void:
	events.append({"t": "text", "s": s})


func _who(side: int) -> String:
	if side == 0:
		return mon(0).name()
	return ("Das wilde " if kind == "wild" or kind == "legend" else "Das gegnerische ") + mon(1).name()


# --- Start --------------------------------------------------------------------------------------------

func start() -> void:
	events.clear()
	var e := mon(1)
	match kind:
		"wild":
			events.append({"t": "send", "side": 1, "idx": active[1]})
			_say("Ein wildes %s erscheint!" % e.name())
		"legend":
			events.append({"t": "send", "side": 1, "idx": active[1]})
			_say("%s erwacht!" % e.name())
		"guardian":
			_say("%s ruft %s!" % [trainer_name, e.name()])
			events.append({"t": "send", "side": 1, "idx": active[1]})
		_:
			_say("%s fordert dich heraus!" % trainer_name)
			_say("%s schickt %s!" % [trainer_name, e.name()])
			events.append({"t": "send", "side": 1, "idx": active[1]})
	_on_enter(1)
	_say("Los, %s!" % mon(0).name())
	events.append({"t": "send", "side": 0, "idx": active[0]})
	_on_enter(0)
	_track()


func _track() -> void:
	var e := mon(1)
	if not participants.has(e.uid):
		participants[e.uid] = []
	var p := mon(0)
	if not p.fainted() and not (participants[e.uid] as Array).has(p.uid):
		(participants[e.uid] as Array).append(p.uid)


func _on_enter(side: int) -> void:
	vol[side] = _fresh_vol()
	var m := mon(side)
	var r := rhythm_mode(side)
	if r == "gut":
		_say(("Die Sonne stärkt %s!" if phase == "tag" else "Die Nacht stärkt %s!") % m.name())
		events.append({"t": "rhythm", "side": side, "mode": r})
	elif r == "schlecht":
		_say(("%s ist bei Tag träge." if phase == "tag" else "%s ist nachts schläfrig.") % m.name())
		events.append({"t": "rhythm", "side": side, "mode": r})
	match m.ability():
		"einschuechtern":
			var o := mon(1 - side)
			if not o.fainted():
				if o.ability() == "urinstinkt":
					_say("%s lässt sich nicht einschüchtern!" % o.name())
				else:
					_say("%s schüchtert %s ein!" % [m.name(), o.name()])
					_change_stat(1 - side, "kraft", -1, true)
		"windreiter":
			_change_stat(side, "tempo", 1, false)


# --- Werte --------------------------------------------------------------------------------------------

## "gut", "schlecht" oder "" – Wirkung von Tag und Nacht auf dieses Wesen
func rhythm_mode(side: int) -> String:
	return PSBattle.rhythm_for(mon(side), phase, outdoors)


static func rhythm_for(m: PSMon, ph: String, out: bool) -> String:
	if not out:
		return ""
	var rh := m.rhythm()
	if rh == "" or (ph != "tag" and ph != "nacht"):
		return ""
	if rh == ph:
		return "gut"
	if m.ability() == "zwielicht":
		return ""
	return "schlecht"


## Wirksamer Wert mit Stufen, Tageszeit, Fähigkeiten und Zustand
func eff_stat(side: int, key: String, use_stage: bool = true) -> float:
	var m := mon(side)
	var v := float(m.stats[key])
	if use_stage and vol[side]["st"].has(key):
		v *= PSDefs.stage_mult(int(vol[side]["st"][key]))
	var r := rhythm_mode(side)
	if key == "kraft" or key == "essenz":
		if r == "gut":
			v *= PSDefs.RHYTHM_GOOD
		elif r == "schlecht":
			v *= PSDefs.RHYTHM_BAD
		if m.ability() == "hoehlenkind" and not outdoors:
			v *= 1.2
	if key == "tempo":
		if r == "gut":
			v *= PSDefs.RHYTHM_GOOD_TEMPO
		if m.status == "laehm":
			v *= 0.5
	if key == "kraft":
		if m.ability() == "kraftprotz":
			v *= 1.3
		if m.ability() == "verbissen" and m.status != "":
			v *= 1.5
	if key == "essenz" and m.ability() == "sonnenkind" and outdoors and phase == "tag":
		v *= 1.3
	return maxf(v, 1.0)


func _move_data(m: PSMon, slot: int) -> Dictionary:
	if slot < 0 or slot >= m.moves.size():
		return STRUGGLE
	return PSMoves.get_move(m.moves[slot])


## Schaden ohne Zufall (für KI und Tests): crit = Volltreffer, rnd = Zufallsfaktor
func calc_damage(side: int, move: Dictionary, crit: bool = false, rnd: float = 1.0) -> int:
	var t := 1 - side
	var m := mon(side)
	var d := mon(t)
	if move.get("fixed", "") == "level":
		return m.level
	var phys := String(move["c"]) == "K"
	var ak := "kraft" if phys else "essenz"
	var dk := "haerte" if phys else "wille"
	var ast := int(vol[side]["st"][ak])
	var dst := int(vol[t]["st"][dk])
	if crit:
		ast = maxi(ast, 0)
		dst = mini(dst, 0)
	var a := eff_stat(side, ak, false) * PSDefs.stage_mult(ast)
	var dd := eff_stat(t, dk, false) * PSDefs.stage_mult(dst)
	var power := float(move["p"])
	var mtype := String(move["t"])
	var ab := m.ability()
	if ab == "technik" and power <= 60.0:
		power *= 1.5
	if move.has("time") and outdoors:
		if phase == String(move["time"]):
			power *= 1.5
		elif phase == "tag" or phase == "nacht":
			power *= 0.75
	var low := m.hp * 3 <= m.max_hp()
	if low and ((ab == "glutkern" and mtype == "Glut") or (ab == "quellkern" and mtype == "Flut") or (ab == "wurzelkern" and mtype == "Flora") or (ab == "schwarm" and mtype == "Käfer")):
		power *= 1.5
	if ab == "urinstinkt" and mtype == "Urzeit":
		power *= 1.2
	if ab == "windreiter" and mtype == "Wind":
		power *= 1.2
	var base := floorf(floorf(floorf(2.0 * m.level / 5.0 + 2.0) * power * a / dd) / 50.0) + 2.0
	if phys and m.status == "brand" and ab != "verbissen":
		base *= 0.5
	if crit:
		base *= 1.5
	base *= rnd
	if mtype != "" and m.types().has(mtype):
		base *= 1.5
	var e := PSDefs.eff_types(mtype, d.types()) if mtype != "" else 1.0
	base *= e
	var dab := d.ability()
	if phys and dab == "felshaut":
		base *= 0.75
	if dab == "dickfell" and (mtype == "Glut" or mtype == "Frost"):
		base *= 0.5
	if dab == "frostschild" and mtype == "Frost":
		base *= 0.5
	if dab == "steinwille" and e >= 2.0:
		base *= 0.75
	if e <= 0.0:
		return 0
	return maxi(1, int(base))


# --- Runde ----------------------------------------------------------------------------------------------

## Eine Runde mit der Aktion des Spielers: {"type": "move", "slot": i} · {"type": "switch", "to": i}
## · {"type": "item", "item": id, "target": i} · {"type": "run"}
func act(a: Dictionary) -> void:
	events.clear()
	if over or need_switch:
		return
	turn += 1
	for s in 2:
		vol[s]["protected"] = false
		vol[s]["flinch"] = false
		vol[s]["moved"] = false
	_track()
	var ea := ai_action()
	var pt := String(a.get("type", "move"))
	if pt == "run":
		_try_run()
		if over:
			return
	elif pt == "switch":
		_switch(0, int(a["to"]))
	elif pt == "item":
		_use_item(String(a["item"]), int(a.get("target", active[0])))
		if over:
			return
	if String(ea["type"]) == "item":
		_enemy_item(String(ea["item"]))
	var order: Array = []
	if pt == "move":
		order.append([0, int(a.get("slot", 0)), mon(0).uid])
	if String(ea["type"]) == "move":
		order.append([1, int(ea["slot"]), mon(1).uid])
	if order.size() == 2:
		var p0 := int(_move_data(mon(0), int(order[0][1])).get("prio", 0))
		var p1 := int(_move_data(mon(1), int(order[1][1])).get("prio", 0))
		var first0 := true
		if p1 > p0:
			first0 = false
		elif p1 == p0:
			var t0 := eff_stat(0, "tempo")
			var t1 := eff_stat(1, "tempo")
			first0 = t0 > t1 or (t0 == t1 and rng.randf() < 0.5)
		if not first0:
			order.reverse()
	for o: Array in order:
		if over:
			break
		var s := int(o[0])
		if mon(s).uid != int(o[2]) or mon(s).fainted() or mon(1 - s).fainted():
			continue
		_use_move(s, int(o[1]))
		_check_faints()
	if not over and not need_switch:
		_end_of_turn()
		_check_faints()


func usable_slots(side: int) -> Array[int]:
	var out: Array[int] = []
	var m := mon(side)
	for i in m.moves.size():
		if m.pp[i] > 0:
			out.append(i)
	return out


func _use_move(s: int, slot: int) -> void:
	var t := 1 - s
	var m := mon(s)
	var d := mon(t)
	if slot >= 0 and (slot >= m.moves.size() or m.pp[slot] <= 0):
		slot = -1 if usable_slots(s).is_empty() else usable_slots(s)[0]
	var mv := _move_data(m, slot)
	var mid := m.moves[slot] if slot >= 0 else "verzweiflung"
	if m.status == "schlaf":
		m.sleep_turns -= 1
		if m.sleep_turns <= 0:
			m.status = ""
			_say("%s wacht auf!" % m.name())
			events.append({"t": "status", "side": s, "status": ""})
		else:
			_say("%s schläft tief und fest." % m.name())
			return
	if m.status == "frost":
		if rng.randf() < 0.2 or String(mv["t"]) == "Glut":
			m.status = ""
			_say("%s taut auf!" % m.name())
			events.append({"t": "status", "side": s, "status": ""})
		else:
			_say("%s ist eingefroren!" % m.name())
			return
	if vol[s]["flinch"]:
		_say("%s schreckt zurück!" % m.name())
		return
	if int(vol[s]["conf"]) > 0:
		vol[s]["conf"] = int(vol[s]["conf"]) - 1
		if int(vol[s]["conf"]) == 0:
			_say("%s ist nicht mehr verwirrt." % m.name())
		else:
			_say("%s ist verwirrt." % m.name())
			if rng.randf() < 0.33:
				var self_dmg := maxi(1, int((floorf(floorf(2.0 * m.level / 5.0 + 2.0) * 40.0 * eff_stat(s, "kraft") / eff_stat(s, "haerte")) / 50.0 + 2.0) * rng.randf_range(0.85, 1.0)))
				_say("Es verletzt sich vor Verwirrung selbst!")
				_hurt(s, self_dmg)
				return
	if m.status == "laehm" and rng.randf() < 0.25:
		_say("%s ist gelähmt und kann sich nicht bewegen!" % m.name())
		return
	if slot >= 0:
		m.pp[slot] -= 1
	else:
		_say("%s hat keine Attacken mehr übrig!" % m.name())
	_say("%s setzt %s ein!" % [m.name(), String(mv["n"])])
	vol[s]["moved"] = true
	if mv.get("protect", false):
		var chance := 1.0 / pow(3.0, float(vol[s]["prot"]))
		if rng.randf() < chance:
			vol[s]["protected"] = true
			vol[s]["prot"] = int(vol[s]["prot"]) + 1
			_say("%s schützt sich!" % m.name())
		else:
			vol[s]["prot"] = 0
			_say("Aber es schlägt fehl!")
		return
	vol[s]["prot"] = 0
	var cat := String(mv["c"])
	var targets_foe := cat != "S" or mv.has("foe") or mv.has("st") or mv.has("conf") or mv.has("seed")
	if targets_foe and vol[t]["protected"]:
		_say("%s schützt sich!" % d.name())
		return
	if targets_foe and not _hits(s, t, mv):
		events.append({"t": "miss", "side": s})
		_say("Daneben!")
		return
	events.append({"t": "move", "side": s, "move": mid, "type": String(mv["t"])})
	if cat != "S":
		_damage_move(s, t, mv)
	else:
		_status_move(s, t, mv)


func _hits(s: int, t: int, mv: Dictionary) -> bool:
	var acc := float(mv.get("a", 100))
	if acc <= 0.0:
		return true
	var st := int(vol[s]["st"]["genau"])
	var ev := int(vol[t]["st"]["ausweich"])
	if mon(s).ability() == "echolot":
		ev = mini(ev, 0)
	var mult := PSDefs.acc_mult(clampi(st - ev, -6, 6))
	if mon(t).ability() == "leuchtstaub" and outdoors and phase == "nacht":
		mult *= 0.85
	return rng.randf() * 100.0 < acc * mult


func _crit(s: int, mv: Dictionary) -> bool:
	var stage := int(mv.get("crit", 0))
	var m := mon(s)
	if m.ability() == "glueckspilz":
		stage += 1
	if m.ability() == "nachtjaeger" and outdoors and phase == "nacht":
		stage += 1
	return rng.randf() < CRIT_CHANCE[clampi(stage, 0, 3)]


func _hurt(side: int, amount: int) -> void:
	var m := mon(side)
	var before := m.hp
	m.hp = maxi(0, m.hp - amount)
	events.append({"t": "hp", "side": side, "from": before, "to": m.hp, "max": m.max_hp()})


func _heal(side: int, amount: int) -> int:
	var m := mon(side)
	var before := m.hp
	m.hp = mini(m.max_hp(), m.hp + maxi(amount, 0))
	if m.hp != before:
		events.append({"t": "hp", "side": side, "from": before, "to": m.hp, "max": m.max_hp()})
	return m.hp - before


func _damage_move(s: int, t: int, mv: Dictionary) -> void:
	var m := mon(s)
	var d := mon(t)
	var mtype := String(mv["t"])
	var dab := d.ability()
	if (mtype == "Erde" and dab == "schwebend") or (mtype == "Blitz" and dab == "erdung"):
		_say("%s ist immun – es hat keine Wirkung!" % d.name())
		return
	if (mtype == "Flut" and dab == "wasserspeicher") or (mtype == "Blitz" and dab == "blitzfaenger"):
		var healed := _heal(t, d.max_hp() / 4)
		_say(("%s saugt die Attacke auf und heilt sich!" if healed > 0 else "%s saugt die Attacke auf!") % d.name())
		return
	var e := PSDefs.eff_types(mtype, d.types()) if mtype != "" else 1.0
	if e <= 0.0:
		_say("Es hat keine Wirkung auf %s …" % d.name())
		return
	var hits := 1
	if mv.has("hits"):
		var hr: Array = mv["hits"]
		if int(hr[0]) == int(hr[1]):
			hits = int(hr[0])
		else:
			var roll := rng.randf()
			hits = 2 if roll < 0.35 else (3 if roll < 0.7 else (4 if roll < 0.85 else 5))
	var total := 0
	var landed := 0
	for h in hits:
		if d.fainted():
			break
		var crit := _crit(s, mv)
		var dmg := calc_damage(s, mv, crit, rng.randf_range(0.85, 1.0))
		if dab == "robust" and d.hp == d.max_hp() and dmg >= d.hp:
			dmg = d.hp - 1
			_hurt(t, dmg)
			_say("%s hält dank Robust durch!" % d.name())
		else:
			_hurt(t, dmg)
		events.append({"t": "hit", "side": t, "eff": e, "crit": crit})
		total += dmg
		landed += 1
		if crit:
			_say("Ein Volltreffer!")
		if String(mv["c"]) == "K" and not m.fainted():
			_contact(s, t)
		if String(mv["c"]) == "K" and dab == "dammbau" and not d.fainted():
			_change_stat(t, "haerte", 1, false)
		if dab == "urahn" and not d.fainted() and rng.randf() < 0.5:
			var keys := ["kraft", "haerte", "essenz", "wille", "tempo"]
			_change_stat(t, String(keys[rng.randi_range(0, 4)]), 1, false)
	if hits > 1:
		_say("%d Treffer!" % landed)
	if e >= 2.0:
		_say("Das ist sehr effektiv!")
	elif e < 1.0:
		_say("Das ist nicht sehr effektiv …")
	if mtype == "Glut" and d.status == "frost" and not d.fainted():
		d.status = ""
		_say("%s taut auf!" % d.name())
		events.append({"t": "status", "side": t, "status": ""})
	if mv.has("drain") and not m.fainted():
		if _heal(s, int(total * float(mv["drain"]))) > 0:
			_say("%s holt sich Kraft zurück!" % m.name())
	if mv.has("recoil") and not m.fainted() and m.ability() != "sturkopf":
		_hurt(s, maxi(1, int(total * float(mv["recoil"]))))
		_say("%s wird vom Rückstoß getroffen!" % m.name())
	if not d.fainted():
		if mv.has("st") and rng.randi_range(1, 100) <= int(mv.get("stc", 100)):
			_try_status(t, String(mv["st"]), false)
		if mv.has("flinch") and not vol[t]["moved"] and rng.randi_range(1, 100) <= int(mv["flinch"]):
			vol[t]["flinch"] = true
		if mv.has("conf") and rng.randi_range(1, 100) <= int(mv["conf"]):
			_confuse(t, false)
		if mv.has("foe") and rng.randi_range(1, 100) <= int(mv.get("fc", 100)):
			for k: String in mv["foe"]:
				_change_stat(t, k, int(mv["foe"][k]), true)
	if mv.has("self") and not m.fainted() and rng.randi_range(1, 100) <= int(mv.get("sc", 100)):
		for k: String in mv["self"]:
			_change_stat(s, k, int(mv["self"][k]), false)


## Fähigkeiten, die bei Berührung wirken (Körper-Attacken)
func _contact(s: int, t: int) -> void:
	var d := mon(t)
	var m := mon(s)
	match d.ability():
		"stachelglut", "flammkoerper":
			if rng.randf() < 0.3:
				_try_status(s, "brand", false)
		"giftstachel":
			if rng.randf() < 0.3:
				_try_status(s, "gift", false)
		"statik":
			if rng.randf() < 0.3:
				_try_status(s, "laehm", false)
		"pilzsporen":
			if rng.randf() < 0.3:
				_try_status(s, ["schlaf", "gift", "laehm"][rng.randi_range(0, 2)], false)
		"dornen":
			_hurt(s, maxi(1, m.max_hp() / 8))
			_say("%s verletzt sich an den Dornen!" % m.name())


func _status_move(s: int, t: int, mv: Dictionary) -> void:
	var m := mon(s)
	var d := mon(t)
	var did := false
	if mv.has("heal"):
		did = true
		if _heal(s, int(m.max_hp() * float(mv["heal"]))) > 0:
			_say("%s erholt sich!" % m.name())
		else:
			_say("%s hat bereits alle LP!" % m.name())
	if mv.has("heal_time"):
		did = true
		var frac := 0.5
		if outdoors and (phase == "tag" or phase == "nacht"):
			frac = 2.0 / 3.0 if phase == String(mv["heal_time"]) else 1.0 / 3.0
		if _heal(s, int(m.max_hp() * frac)) > 0:
			_say("%s erholt sich!" % m.name())
		else:
			_say("%s hat bereits alle LP!" % m.name())
	if mv.get("rest", false):
		did = true
		if m.hp >= m.max_hp() and m.status == "":
			_say("Aber es schlägt fehl!")
		elif m.ability() == "wachsam":
			_say("%s kann nicht einschlafen!" % m.name())
		else:
			m.status = "schlaf"
			m.sleep_turns = 3
			events.append({"t": "status", "side": s, "status": "schlaf"})
			_heal(s, m.max_hp())
			_say("%s schläft ein und erholt sich vollständig!" % m.name())
	if mv.get("seed", false):
		did = true
		if d.types().has("Flora"):
			_say("Es hat keine Wirkung auf %s …" % d.name())
		elif vol[t]["seed"]:
			_say("%s ist schon angezapft!" % d.name())
		else:
			vol[t]["seed"] = true
			_say("Ein Samen keimt in %s!" % d.name())
	if mv.has("st"):
		did = true
		_try_status(t, String(mv["st"]), true)
	if mv.has("conf"):
		did = true
		_confuse(t, true)
	if mv.has("foe"):
		did = true
		for k: String in mv["foe"]:
			_change_stat(t, k, int(mv["foe"][k]), true)
	if mv.has("self"):
		did = true
		for k: String in mv["self"]:
			_change_stat(s, k, int(mv["self"][k]), false)
	if not did:
		_say("Nichts passiert.")


func status_immune(m: PSMon, st: String) -> bool:
	var t := m.types()
	var ab := m.ability()
	match st:
		"brand":
			return t.has("Glut") or ab == "brandschutz"
		"gift":
			return t.has("Gift") or t.has("Kristall") or ab == "immunitaet"
		"laehm":
			return t.has("Blitz")
		"schlaf":
			return ab == "wachsam"
		"frost":
			return t.has("Frost") or ab == "frostschild"
	return false


func _try_status(t: int, st: String, loud: bool) -> void:
	var d := mon(t)
	if d.fainted():
		return
	if d.status != "":
		if loud:
			_say("%s hat bereits einen Zustand." % d.name())
		return
	if status_immune(d, st):
		if loud:
			_say("Es hat keine Wirkung auf %s …" % d.name())
		return
	d.status = st
	if st == "schlaf":
		d.sleep_turns = rng.randi_range(2, 4)
	events.append({"t": "status", "side": t, "status": st})
	match st:
		"brand":
			_say("%s hat sich verbrannt!" % d.name())
		"gift":
			_say("%s wurde vergiftet!" % d.name())
		"laehm":
			_say("%s ist gelähmt!" % d.name())
		"schlaf":
			_say("%s schläft ein!" % d.name())
		"frost":
			_say("%s friert ein!" % d.name())


func _confuse(t: int, loud: bool) -> void:
	var d := mon(t)
	if int(vol[t]["conf"]) > 0:
		if loud:
			_say("%s ist bereits verwirrt." % d.name())
		return
	vol[t]["conf"] = rng.randi_range(2, 5)
	_say("%s ist verwirrt!" % d.name())


func _change_stat(side: int, key: String, delta: int, by_foe: bool) -> void:
	var m := mon(side)
	if m.fainted():
		return
	if delta < 0 and by_foe and m.ability() == "kristallklar":
		_say("Kristallklar schützt die Werte von %s!" % m.name())
		return
	if delta < 0 and key == "genau" and m.ability() == "echolot":
		_say("Das Echolot von %s lässt sich nicht täuschen!" % m.name())
		return
	var cur := int(vol[side]["st"][key])
	var nv := clampi(cur + delta, -6, 6)
	var label := String(PSDefs.STAT_NAMES[key])
	var art := "Die" if key in ["kraft", "haerte", "essenz", "genau"] else "Der"
	if key == "tempo":
		art = "Das"
	if nv == cur:
		_say("%s %s von %s kann nicht weiter %s." % [art, label, m.name(), "steigen" if delta > 0 else "sinken"])
		return
	vol[side]["st"][key] = nv
	events.append({"t": "stat", "side": side, "stat": key, "delta": nv - cur})
	var how := ""
	if delta >= 2:
		how = "steigt stark"
	elif delta == 1:
		how = "steigt"
	elif delta == -1:
		how = "sinkt"
	else:
		how = "sinkt stark"
	_say("%s %s von %s %s!" % [art, label, m.name(), how])


func _end_of_turn() -> void:
	for s in 2:
		var m := mon(s)
		if m.fainted():
			continue
		if m.status == "brand":
			_hurt(s, maxi(1, m.max_hp() / 16))
			_say("%s leidet unter der Verbrennung." % m.name())
		elif m.status == "gift":
			_hurt(s, maxi(1, m.max_hp() / 8))
			_say("%s leidet unter dem Gift." % m.name())
		if m.fainted():
			continue
		if vol[s]["seed"] and not mon(1 - s).fainted():
			var amt := mini(m.hp, maxi(1, m.max_hp() / 8))
			_hurt(s, amt)
			_heal(1 - s, amt)
			_say("Der Samen zapft %s an!" % m.name())
		if m.fainted():
			continue
		if m.ability() == "mondkind" and outdoors and phase == "nacht" and m.hp < m.max_hp():
			_heal(s, maxi(1, m.max_hp() / 16))
			_say("Das Mondlicht heilt %s." % m.name())
		if m.ability() == "schnellstart":
			_change_stat(s, "tempo", 1, false)


# --- Besiegt, Wechsel, Erfahrung ----------------------------------------------------------------------------

func _check_faints() -> void:
	for s in [1, 0]:
		var m := mon(s)
		if not m.fainted() or _fainted_done.has(m.uid):
			continue
		_fainted_done[m.uid] = true
		events.append({"t": "faint", "side": s})
		_say("%s wurde besiegt!" % _who(s))
		if s == 1:
			_award_exp(m)
	if mon(1).fainted():
		if alive_count(1) == 0:
			_finish("win")
			return
		else:
			var nxt := _ai_next()
			active[1] = nxt
			_say("%s schickt %s!" % [trainer_name, mon(1).name()])
			events.append({"t": "send", "side": 1, "idx": nxt})
			_on_enter(1)
	if mon(0).fainted():
		if alive_count(0) == 0:
			_finish("lose")
			return
		need_switch = true
		events.append({"t": "need_switch"})
	_track()


func _finish(r: String) -> void:
	over = true
	result = r
	if r == "win":
		if kind != "wild" and kind != "legend":
			_say("Du hast gegen %s gewonnen!" % trainer_name)
	elif r == "lose":
		_say("Du hast keine kampffähigen Wesen mehr …")
	events.append({"t": "end", "result": r})


## Nach einer Niederlage des eigenen Wesens: neues Wesen schicken
func switch_in(idx: int) -> void:
	events.clear()
	need_switch = false
	active[0] = idx
	_say("Los, %s!" % mon(0).name())
	events.append({"t": "send", "side": 0, "idx": idx})
	_on_enter(0)
	_track()


func _switch(side: int, idx: int) -> void:
	var old := mon(side)
	if old.ability() == "regenerat" and not old.fainted():
		old.hp = mini(old.max_hp(), old.hp + old.max_hp() / 3)
	_say("%s, komm zurück!" % old.name())
	events.append({"t": "recall", "side": side})
	active[side] = idx
	_say("Los, %s!" % mon(side).name())
	events.append({"t": "send", "side": side, "idx": idx})
	_on_enter(side)
	_track()


func _award_exp(e: PSMon) -> void:
	var base := PSSpecies.base_exp(e.sp) * e.level / 7.0
	if kind != "wild" and kind != "legend":
		base *= 1.5
	var parts: Array = participants.get(e.uid, [])
	for i in teams[0].size():
		var pm: PSMon = teams[0][i]
		if pm.fainted() or pm.level >= PSDefs.MAX_LEVEL:
			continue
		var share := 1.0 if parts.has(pm.uid) else 0.5
		var scale := clampf(pow((2.0 * e.level + 10.0) / (e.level + pm.level + 10.0), 2.0), 0.35, 2.5)
		var amount := maxi(1, int(base * share * scale))
		var from_ratio := pm.exp_ratio()
		var from_level := pm.level
		var ups := pm.gain_exp(amount)
		_say("%s erhält %d Erfahrungspunkte!" % [pm.name(), amount])
		events.append({"t": "exp", "idx": i, "from": from_ratio, "level": from_level, "to": pm.exp_ratio(), "to_level": pm.level})
		for up: Dictionary in ups:
			leveled[pm.uid] = true
			events.append({"t": "levelup", "idx": i, "level": int(up["level"]), "old": up["old"], "new": up["new"]})
			_say("%s erreicht Stufe %d!" % [pm.name(), int(up["level"])])
			for mv: String in up["learn"]:
				if pm.moves.has(mv):
					continue
				if pm.learn(mv):
					_say("%s lernt %s!" % [pm.name(), PSMoves.move_name(mv)])
				else:
					events.append({"t": "learn", "idx": i, "move": mv})


# --- Gegenstände, Fangen, Flucht -------------------------------------------------------------------------------

func _use_item(item: String, target: int) -> void:
	var it := PSItems.get_item(item)
	if int(inv.get(item, 0)) <= 0:
		_say("Du hast keinen %s mehr." % String(it["n"]))
		return
	inv[item] = int(inv[item]) - 1
	if String(it["cat"]) == "fang":
		_throw(item)
		return
	var m: PSMon = teams[0][target]
	_say("Du verwendest %s." % String(it["n"]))
	var is_active := target == active[0]
	PSBattle.apply_item(m, item)
	if is_active:
		events.append({"t": "hp", "side": 0, "from": -1, "to": m.hp, "max": m.max_hp()})
		events.append({"t": "status", "side": 0, "status": m.status})
	_say(PSBattle.item_result_text(m, item))


## Wendet einen Heilgegenstand an (auch außerhalb des Kampfs). Liefert false, wenn er nichts bewirkt.
static func apply_item(m: PSMon, item: String) -> bool:
	var it := PSItems.get_item(item)
	if it.has("revive"):
		if not m.fainted():
			return false
		m.hp = maxi(1, int(m.max_hp() * float(it["revive"])))
		return true
	if m.fainted():
		return false
	var did := false
	if it.has("heal"):
		var h := int(it["heal"])
		if m.hp < m.max_hp():
			m.hp = m.max_hp() if h < 0 else mini(m.max_hp(), m.hp + h)
			did = true
	if it.has("cure"):
		var c := String(it["cure"])
		if m.status != "" and (c == "*" or c == m.status):
			m.status = ""
			m.sleep_turns = 0
			did = true
	if it.has("pp"):
		for i in m.moves.size():
			if m.pp[i] < m.max_pp(i):
				m.pp[i] = mini(m.max_pp(i), m.pp[i] + int(it["pp"]))
				did = true
	return did


static func item_result_text(m: PSMon, item: String) -> String:
	var it := PSItems.get_item(item)
	if it.has("revive"):
		return "%s ist wieder kampfbereit!" % m.name()
	if it.has("pp"):
		return "Die Attacken von %s sind aufgefüllt." % m.name()
	if it.has("cure") and not it.has("heal"):
		return "%s geht es wieder gut." % m.name()
	return "%s hat jetzt %d LP." % [m.name(), m.hp]


func can_catch() -> bool:
	return (kind == "wild" or kind == "legend") and not mon(1).ancient


func catch_factor(item: String) -> float:
	var it := PSItems.get_item(item)
	var ball := float(it.get("ball", 1.0))
	if it.has("time"):
		var tc := String(it["time"])
		var ok := (tc == "nacht" and (phase == "nacht" or phase == "unter")) or (tc == "tag" and phase == "tag" and outdoors)
		if not ok:
			ball = 1.0
	return ball


func _throw(item: String) -> void:
	var it := PSItems.get_item(item)
	_say("Du wirfst einen %s!" % String(it["n"]))
	if not can_catch():
		events.append({"t": "throw", "item": item, "shakes": -1, "caught": false})
		_say("Der Stein prallt ab! Dieses Wesen lässt sich nicht bannen.")
		return
	var d := mon(1)
	var cr := float(d.data()["cr"])
	var ball := catch_factor(item)
	var bonus := 1.0
	if d.status == "schlaf" or d.status == "frost":
		bonus = 2.0
	elif d.status != "":
		bonus = 1.5
	var a := ((3.0 * d.max_hp() - 2.0 * d.hp) * cr * ball) / (3.0 * d.max_hp()) * bonus
	var shakes := 0
	var caught := false
	if a >= 255.0:
		shakes = 3
		caught = true
	else:
		var b := 65536.0 / pow(255.0 / maxf(a, 0.1), 0.1875)
		var passed := 0
		for k in 4:
			if rng.randf() * 65536.0 < b:
				passed += 1
			else:
				break
		caught = passed >= 4
		shakes = mini(passed, 3)
	events.append({"t": "throw", "item": item, "shakes": shakes, "caught": caught})
	if caught:
		caught_mon = d
		_say("Geschafft! %s wurde gebannt!" % d.name())
		over = true
		result = "caught"
		events.append({"t": "end", "result": "caught"})
	else:
		_say(["Oh nein! Es hat sich sofort befreit!", "Ach! Fast hätte es geklappt.", "So knapp!", "Mist! Beinahe!"][shakes])


## Fangwahrscheinlichkeit 0..1 (für Tests und Anzeige)
func catch_chance(item: String) -> float:
	var d := mon(1)
	var cr := float(d.data()["cr"])
	var bonus := 2.0 if (d.status == "schlaf" or d.status == "frost") else (1.5 if d.status != "" else 1.0)
	var a := ((3.0 * d.max_hp() - 2.0 * d.hp) * cr * catch_factor(item)) / (3.0 * d.max_hp()) * bonus
	if a >= 255.0:
		return 1.0
	var b := 65536.0 / pow(255.0 / maxf(a, 0.1), 0.1875)
	return pow(b / 65536.0, 4.0)


func _try_run() -> void:
	if kind != "wild":
		_say("Aus diesem Kampf gibt es kein Entkommen!")
		return
	run_attempts += 1
	var pt := eff_stat(0, "tempo")
	var et := eff_stat(1, "tempo")
	var ok := pt >= et or rng.randf() * 256.0 < (pt * 128.0 / et + 30.0 * run_attempts)
	if ok:
		_say("Du bist entkommen!")
		over = true
		result = "run"
		events.append({"t": "end", "result": "run"})
	else:
		_say("Flucht gescheitert!")


func _enemy_item(item: String) -> void:
	enemy_items.erase(item)
	var m := mon(1)
	_say("%s verwendet %s." % [trainer_name, PSItems.item_name(item)])
	var before := m.hp
	PSBattle.apply_item(m, item)
	events.append({"t": "hp", "side": 1, "from": before, "to": m.hp, "max": m.max_hp()})


# --- Gegner-KI ---------------------------------------------------------------------------------------------------

func ai_action() -> Dictionary:
	var m := mon(1)
	var slots := usable_slots(1)
	if slots.is_empty():
		return {"type": "move", "slot": -1}
	if kind != "wild" and kind != "legend" and m.hp * 4 < m.max_hp():
		for it: String in ["vollsalbe", "grosssalbe", "heilsalbe"]:
			if enemy_items.has(it) and rng.randf() < 0.75:
				return {"type": "item", "item": it}
	if kind == "wild":
		var weights: Array[float] = []
		var total := 0.0
		for i in slots:
			var w := 3.0 if String(PSMoves.get_move(m.moves[i])["c"]) != "S" else 1.0
			weights.append(w)
			total += w
		var r := rng.randf() * total
		for k in slots.size():
			r -= weights[k]
			if r <= 0.0:
				return {"type": "move", "slot": slots[k]}
		return {"type": "move", "slot": slots[0]}
	var best := slots[0]
	var best_score := -1.0e9
	for i in slots:
		var sc := score_move(1, i) + rng.randf() * (8.0 if smart else 22.0)
		if sc > best_score:
			best_score = sc
			best = i
	return {"type": "move", "slot": best}


## Bewertung einer Attacke für die KI
func score_move(side: int, slot: int) -> float:
	var m := mon(side)
	var d := mon(1 - side)
	var mv := PSMoves.get_move(m.moves[slot])
	var cat := String(mv["c"])
	if cat != "S":
		var dmg := float(calc_damage(side, mv, false, 0.92))
		var dab := d.ability()
		var mt := String(mv["t"])
		if (mt == "Erde" and dab == "schwebend") or (mt == "Blitz" and (dab == "erdung" or dab == "blitzfaenger")) or (mt == "Flut" and dab == "wasserspeicher"):
			dmg = 0.0
		if mv.has("hits"):
			var hr: Array = mv["hits"]
			dmg *= float(hr[0]) if int(hr[0]) == int(hr[1]) else 3.0
		var acc := float(mv.get("a", 100))
		var sc := minf(dmg, float(d.hp)) / float(maxi(d.max_hp(), 1)) * 100.0 * (1.0 if acc <= 0.0 else acc / 100.0)
		if dmg >= d.hp:
			sc += 40.0
		if mv.has("recoil"):
			sc -= 8.0
		if int(mv.get("prio", 0)) > 0 and dmg >= d.hp:
			sc += 30.0
		return sc
	var sc2 := 0.0
	if mv.has("heal") or mv.has("heal_time"):
		sc2 = 85.0 if m.hp * 100 < m.max_hp() * 45 else -20.0
	elif mv.get("rest", false):
		sc2 = 70.0 if m.hp * 100 < m.max_hp() * 35 else -30.0
	elif mv.has("st"):
		sc2 = 0.0 if d.status != "" or status_immune(d, String(mv["st"])) else (55.0 if String(mv["st"]) == "schlaf" else 42.0)
	elif mv.has("conf"):
		sc2 = 0.0 if int(vol[1 - side]["conf"]) > 0 else 30.0
	elif mv.get("seed", false):
		sc2 = 0.0 if vol[1 - side]["seed"] or d.types().has("Flora") else 38.0
	elif mv.get("protect", false):
		sc2 = 8.0
	elif mv.has("self"):
		var room := 0
		for k: String in mv["self"]:
			room += 6 - int(vol[side]["st"][k])
		sc2 = 34.0 if m.hp * 100 > m.max_hp() * 55 and room > 8 else 4.0
	elif mv.has("foe"):
		var room2 := 0
		for k: String in mv["foe"]:
			room2 += 6 + int(vol[1 - side]["st"][k])
		sc2 = 24.0 if room2 > 9 else 2.0
	return sc2


## Nächstes Wesen eines Trainers nach einer Niederlage
func _ai_next() -> int:
	var best := -1
	var best_score := -1.0e9
	for i in teams[1].size():
		var m: PSMon = teams[1][i]
		if m.fainted():
			continue
		if not smart:
			return i
		var sc := 0.0
		for mv: String in m.moves:
			var md := PSMoves.get_move(mv)
			if String(md["c"]) != "S":
				sc = maxf(sc, PSDefs.eff_types(String(md["t"]), mon(0).types()) * float(md["p"]))
		for t: String in mon(0).types():
			sc -= PSDefs.eff_types(t, m.types()) * 30.0
		if sc > best_score:
			best_score = sc
			best = i
	return maxi(best, 0)
