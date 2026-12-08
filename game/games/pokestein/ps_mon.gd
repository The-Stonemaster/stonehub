class_name PSMon
extends RefCounted
## Ein einzelnes Wesen: Art, Stufe, Erfahrung, Anlagen, LP, Attacken, Zustand.
## Werte: LP = (2·Grund + Anlage)·Stufe/100 + Stufe + 10, sonst (2·Grund + Anlage)·Stufe/100 + 5.

static var _next_uid := 1

var uid := 0
var sp := "murmli"
var level := 1
var exp := 0
var iv: Array[int] = [0, 0, 0, 0, 0, 0]
var hp := 1
var moves: Array[String] = []
var pp: Array[int] = []
var status := ""
var sleep_turns := 0
var ancient := false          ## Urform eines Steinzeit-Geists (nicht fangbar)
var met := ""                 ## Fundort
var stats := {"lp": 1, "kraft": 1, "haerte": 1, "essenz": 1, "wille": 1, "tempo": 1}


static func create(species: String, lvl: int, rng: RandomNumberGenerator = null) -> PSMon:
	var m := PSMon.new()
	m.uid = _next_uid
	_next_uid += 1
	m.sp = species
	m.level = clampi(lvl, 1, PSDefs.MAX_LEVEL)
	for i in 6:
		m.iv[i] = rng.randi_range(0, 15) if rng else randi_range(0, 15)
	m.exp = PSDefs.exp_for(m.level, m.data()["exp"]) if m.level > 1 else 0
	m.recalc()
	m.hp = m.stats["lp"]
	m.moves = PSSpecies.moves_up_to(species, m.level)
	m.pp.clear()
	for mv in m.moves:
		m.pp.append(int(PSMoves.get_move(mv)["pp"]))
	return m


func data() -> Dictionary:
	return PSSpecies.get_sp(sp)


func name() -> String:
	return ("Ur-" if ancient else "") + String(data()["n"])


func types() -> Array:
	var t: Array = data()["t"]
	if ancient and not t.has("Urzeit"):
		return [t[0], "Urzeit"]
	return t


func ability() -> String:
	return String(data()["ab"])


func rhythm() -> String:
	return String(data()["rh"])


func recalc() -> void:
	var b: Array = data()["b"]
	var mult := 1.12 if ancient else 1.0
	for i in 6:
		var key: String = PSDefs.STATS[i]
		var base := int(b[i])
		var v := (2 * base + iv[i]) * level / 100
		if i == 0:
			stats[key] = int((v + level + 10) * mult)
		else:
			stats[key] = int((v + 5) * mult)


func max_hp() -> int:
	return int(stats["lp"])


func fainted() -> bool:
	return hp <= 0


func exp_floor() -> int:
	return PSDefs.exp_for(level, data()["exp"]) if level > 1 else 0


func exp_next() -> int:
	return PSDefs.exp_for(level + 1, data()["exp"])


## Anteil 0..1 zur nächsten Stufe
func exp_ratio() -> float:
	if level >= PSDefs.MAX_LEVEL:
		return 1.0
	var a := exp_floor()
	var b := exp_next()
	return clampf(float(exp - a) / float(maxi(b - a, 1)), 0.0, 1.0)


## Erfahrung hinzufügen; liefert eine Liste von Stufenaufstiegen [{level, old, new, learn: [...]}]
func gain_exp(amount: int) -> Array[Dictionary]:
	var ups: Array[Dictionary] = []
	if level >= PSDefs.MAX_LEVEL:
		return ups
	exp += amount
	while level < PSDefs.MAX_LEVEL and exp >= exp_next():
		ups.append(level_up())
	if level >= PSDefs.MAX_LEVEL:
		exp = exp_floor()
	return ups


## Eine Stufe aufsteigen (auch für die Urbeere)
func level_up() -> Dictionary:
	var old := stats.duplicate()
	var old_max := max_hp()
	level += 1
	if exp < exp_floor():
		exp = exp_floor()
	recalc()
	if hp > 0:
		hp = mini(max_hp(), hp + max_hp() - old_max)
	return {"level": level, "old": old, "new": stats.duplicate(), "learn": PSSpecies.moves_at(sp, level)}


## Neue Attacke lernen; slot -1 = anhängen (nur mit freiem Platz)
func learn(move: String, slot: int = -1) -> bool:
	if moves.has(move):
		return false
	var p := int(PSMoves.get_move(move)["pp"])
	if slot < 0:
		if moves.size() >= 4:
			return false
		moves.append(move)
		pp.append(p)
	else:
		moves[slot] = move
		pp[slot] = p
	return true


## Ziel einer Entwicklung bei dieser Tageszeit ("" = keine). phase: "tag", "nacht", "morgen", "abend", "unter"
func evolution_target(phase: String) -> String:
	var e: Array = data()["evo"]
	if e.is_empty() or ancient:
		return ""
	if level < int(e[1]):
		return ""
	var cond := String(e[2])
	if cond == "tag" and phase != "tag":
		return ""
	if cond == "nacht" and phase != "nacht":
		return ""
	return String(e[0])


func evolve(to: String) -> void:
	var ratio := float(hp) / float(maxi(max_hp(), 1))
	sp = to
	recalc()
	hp = maxi(1, int(round(max_hp() * ratio))) if hp > 0 else 0


func heal_full() -> void:
	recalc()
	hp = max_hp()
	status = ""
	sleep_turns = 0
	for i in moves.size():
		pp[i] = int(PSMoves.get_move(moves[i])["pp"])


func max_pp(i: int) -> int:
	return int(PSMoves.get_move(moves[i])["pp"])


# --- Speichern ----------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"art": sp, "stufe": level, "ep": exp, "anlagen": iv.duplicate(), "lp": hp, "attacken": moves.duplicate(),
		"ae": pp.duplicate(), "zustand": status, "fundort": met}


static func from_dict(d: Dictionary) -> PSMon:
	var species := String(d.get("art", "murmli"))
	if not PSSpecies.SPECIES.has(species):
		return null
	var m := PSMon.new()
	m.uid = _next_uid
	_next_uid += 1
	m.sp = species
	m.level = clampi(int(d.get("stufe", 5)), 1, PSDefs.MAX_LEVEL)
	m.exp = maxi(int(d.get("ep", 0)), PSDefs.exp_for(m.level, m.data()["exp"]) if m.level > 1 else 0)
	var ivs = d.get("anlagen", [])
	if typeof(ivs) == TYPE_ARRAY and (ivs as Array).size() == 6:
		for i in 6:
			m.iv[i] = clampi(int(ivs[i]), 0, 15)
	m.recalc()
	m.hp = clampi(int(d.get("lp", m.max_hp())), 0, m.max_hp())
	var mv = d.get("attacken", [])
	var pps = d.get("ae", [])
	if typeof(mv) == TYPE_ARRAY:
		for i in (mv as Array).size():
			var id := String(mv[i])
			if PSMoves.MOVES.has(id) and m.moves.size() < 4 and not m.moves.has(id):
				m.moves.append(id)
				var maxp := int(PSMoves.get_move(id)["pp"])
				var v := maxp
				if typeof(pps) == TYPE_ARRAY and i < (pps as Array).size():
					v = clampi(int(pps[i]), 0, maxp)
				m.pp.append(v)
	if m.moves.is_empty():
		m.moves = PSSpecies.moves_up_to(species, m.level)
		for id in m.moves:
			m.pp.append(int(PSMoves.get_move(id)["pp"]))
	var st := String(d.get("zustand", ""))
	m.status = st if PSDefs.STATUS_NAMES.has(st) else ""
	m.met = String(d.get("fundort", ""))
	return m
