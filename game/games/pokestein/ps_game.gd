class_name PSGame
extends RefCounted
## Spielzustand von Pokestein: Spieler, Team, Gehege, Beutel, Muscheln, Flags, Feldkräfte, Tafelstücke,
## Chronik, Ort, Spieluhr. Wird als Ganzes gespeichert (ps_save.gd).

const FIELD_POWERS := ["zerschlagen", "leuchten", "schwimmen", "stemmen", "klettern", "graben"]
const POWER_NAMES := {"zerschlagen": "Zerschlagen", "leuchten": "Leuchten", "schwimmen": "Schwimmen",
	"stemmen": "Stemmen", "klettern": "Klettern", "graben": "Graben"}
const POWER_TEXT := {
	"zerschlagen": "Rissige Felsen zerschlagen (A vor dem Felsen).",
	"leuchten": "Dunkle Höhlen hell ausleuchten.",
	"schwimmen": "Über tiefes Wasser schwimmen (einfach hineingehen).",
	"stemmen": "Schwere Felsblöcke schieben.",
	"klettern": "Felswände mit Griffen hinauf- und hinabklettern.",
	"graben": "Lockere Erde aufgraben (A vor der Stelle).",
}

var player_name := "Mika"
var figure := 0
var rival_name := "Lasse"
var starter := ""
var team: Array[PSMon] = []
var box: Array[PSMon] = []
var bag := {}
var money := 3000
var flags := {}
var powers: Array[String] = []
var fragments: Array[int] = []
var seen := {}
var caught := {}
var map_id := "spieler_zimmer"
var pos := Vector2i(3, 4)
var facing := "s"
var minute := 8 * 60
var playtime := 0.0
var steps := 0
var repel := 0
var heal_spot := {"map": "spieler_haus", "x": 5, "y": 4}
var map_state := {}
var extra := {}
var interior_return := {}     ## Rückweg aus einem Innenraum: {"map", "x", "y"}
var interior_inst := ""
var cleared_trainers := {}


func sprite_id() -> String:
	return "held_a" if figure == 0 else "held_b"


# --- Flags und Bedingungen --------------------------------------------------------------------------------

func flag(name: String) -> bool:
	return flags.has(name)


func set_flag(name: String, on: bool = true) -> void:
	if on:
		flags[name] = true
	else:
		flags.erase(name)


## Bedingung: "a", "!a", "item:x", "power:x", "nacht", "tag", "frag>=3", "team>=1", "starter:x",
## "caught:x", mehrere mit "&" verbunden. outdoors: ob die aktuelle Karte draußen liegt.
func check(cond: String, outdoors: bool = true) -> bool:
	if cond == "":
		return true
	for part in cond.split("&"):
		var c := part.strip_edges()
		var neg := c.begins_with("!")
		if neg:
			c = c.substr(1)
		var ok := false
		if c.begins_with("flag:"):
			ok = flag(c.substr(5))
		elif c.begins_with("item:"):
			ok = count(c.substr(5)) > 0
		elif c.begins_with("power:"):
			ok = powers.has(c.substr(6))
		elif c.begins_with("frag>="):
			ok = fragments.size() >= int(c.substr(6))
		elif c.begins_with("team>="):
			ok = team.size() >= int(c.substr(6))
		elif c.begins_with("starter:"):
			ok = starter == c.substr(8)
		elif c.begins_with("caught:"):
			ok = caught.has(c.substr(7))
		elif c.begins_with("money>="):
			ok = money >= int(c.substr(7))
		elif c == "nacht":
			ok = outdoors and PSDefs.phase(minute) == "nacht"
		elif c == "tag":
			ok = not outdoors or PSDefs.phase(minute) != "nacht"
		else:
			ok = flag(c)
		if ok == neg:
			return false
	return true


## Tageszeit für Kämpfe und Begegnungen ("unter" unter Tage)
func phase_for(outdoors: bool) -> String:
	return PSDefs.phase(minute) if outdoors else "unter"


func advance_clock(seconds: float) -> void:
	_clock_acc += seconds * PSDefs.MIN_PER_SEC
	while _clock_acc >= 1.0:
		_clock_acc -= 1.0
		minute = (minute + 1) % PSDefs.DAY_MINUTES


var _clock_acc := 0.0


# --- Beutel --------------------------------------------------------------------------------------------------

func count(item: String) -> int:
	return int(bag.get(item, 0))


func add_item(item: String, n: int = 1) -> void:
	bag[item] = mini(999, count(item) + n)


func remove_item(item: String, n: int = 1) -> bool:
	if count(item) < n:
		return false
	bag[item] = count(item) - n
	if int(bag[item]) <= 0:
		bag.erase(item)
	return true


func items_in(cat: String) -> Array[String]:
	var out: Array[String] = []
	for k: String in PSItems.ITEMS:
		if String(PSItems.ITEMS[k]["cat"]) == cat and count(k) > 0:
			out.append(k)
	return out


# --- Wesen -----------------------------------------------------------------------------------------------------

## Neues Wesen aufnehmen: ins Team oder ins Gehege. Liefert "team" oder "gehege".
func give_mon(m: PSMon) -> String:
	mark_caught(m.sp)
	if team.size() < PSDefs.TEAM_MAX:
		team.append(m)
		return "team"
	box.append(m)
	return "gehege"


func mark_seen(sp: String) -> void:
	seen[sp] = true


func mark_caught(sp: String) -> void:
	seen[sp] = true
	caught[sp] = true


func first_alive() -> int:
	for i in team.size():
		if not team[i].fainted():
			return i
	return -1


func all_fainted() -> bool:
	return first_alive() < 0


func heal_team() -> void:
	for m in team:
		m.heal_full()


func lead_level() -> int:
	var i := first_alive()
	return team[i].level if i >= 0 else 1


func top_level() -> int:
	var lv := 1
	for m in team:
		lv = maxi(lv, m.level)
	return lv


## Wesen, das eine Feldkraft vorführt (erstes kampffähiges)
func power_user() -> String:
	var i := first_alive()
	if i < 0 and team.size() > 0:
		i = 0
	return team[i].name() if i >= 0 else "Dein Wesen"


# --- Kartenzustand ----------------------------------------------------------------------------------------------

func state_for(map: String) -> Dictionary:
	if not map_state.has(map):
		map_state[map] = {"weg": []}
	return map_state[map]


func clear_cell(map: String, x: int, y: int) -> void:
	var st := state_for(map)
	var key := "%d,%d" % [x, y]
	if not (st["weg"] as Array).has(key):
		(st["weg"] as Array).append(key)


func cell_cleared(map: String, x: int, y: int) -> bool:
	return map_state.has(map) and (map_state[map]["weg"] as Array).has("%d,%d" % [x, y])


# --- Speichern -------------------------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var d := extra.duplicate(true)
	var t: Array = []
	for m in team:
		t.append(m.to_dict())
	var b: Array = []
	for m in box:
		b.append(m.to_dict())
	var fl: Array = flags.keys()
	fl.sort()
	var se: Array = seen.keys()
	se.sort()
	var ca: Array = caught.keys()
	ca.sort()
	d["name"] = player_name
	d["figur"] = figure
	d["rivale"] = rival_name
	d["starter"] = starter
	d["team"] = t
	d["gehege"] = b
	d["beutel"] = bag.duplicate()
	d["muscheln"] = money
	d["flags"] = fl
	d["kraefte"] = powers.duplicate()
	d["tafel"] = fragments.duplicate()
	d["gesehen"] = se
	d["gefangen"] = ca
	d["karte"] = map_id
	d["x"] = pos.x
	d["y"] = pos.y
	d["blick"] = facing
	d["uhr"] = minute
	d["spielzeit"] = snappedf(playtime, 0.1)
	d["schritte"] = steps
	d["duftrauch"] = repel
	d["rastplatz"] = heal_spot.duplicate(true)
	d["kartenzustand"] = map_state.duplicate(true)
	d["rueckweg"] = interior_return.duplicate()
	d["innenraum"] = interior_inst
	return d


const KNOWN := ["name", "figur", "rivale", "starter", "team", "gehege", "beutel", "muscheln", "flags", "kraefte", "tafel",
	"gesehen", "gefangen", "karte", "x", "y", "blick", "uhr", "spielzeit", "schritte", "duftrauch", "rastplatz",
	"kartenzustand", "rueckweg", "innenraum"]


static func from_dict(d: Dictionary) -> PSGame:
	var g := PSGame.new()
	for k: String in d:
		if not KNOWN.has(k):
			g.extra[k] = d[k]
	g.player_name = String(d.get("name", "Mika")).substr(0, 10)
	g.figure = clampi(int(d.get("figur", 0)), 0, 1)
	g.rival_name = String(d.get("rivale", "Lasse"))
	g.starter = String(d.get("starter", ""))
	for key: String in ["team", "gehege"]:
		var arr = d.get(key, [])
		if typeof(arr) == TYPE_ARRAY:
			for md in arr:
				if typeof(md) == TYPE_DICTIONARY:
					var m := PSMon.from_dict(md)
					if m:
						if key == "team" and g.team.size() < PSDefs.TEAM_MAX:
							g.team.append(m)
						else:
							g.box.append(m)
	var bg = d.get("beutel", {})
	if typeof(bg) == TYPE_DICTIONARY:
		for k in bg:
			var n := int(bg[k])
			if n > 0:
				g.bag[String(k)] = mini(n, 999)
	g.money = maxi(0, int(d.get("muscheln", 3000)))
	for key2: String in ["flags", "gesehen", "gefangen"]:
		var arr2 = d.get(key2, [])
		if typeof(arr2) == TYPE_ARRAY:
			for v in arr2:
				match key2:
					"flags":
						g.flags[String(v)] = true
					"gesehen":
						g.seen[String(v)] = true
					"gefangen":
						g.caught[String(v)] = true
	var pw = d.get("kraefte", [])
	if typeof(pw) == TYPE_ARRAY:
		for v in pw:
			if FIELD_POWERS.has(String(v)) and not g.powers.has(String(v)):
				g.powers.append(String(v))
	var fr = d.get("tafel", [])
	if typeof(fr) == TYPE_ARRAY:
		for v in fr:
			var n2 := int(v)
			if n2 >= 1 and n2 <= 8 and not g.fragments.has(n2):
				g.fragments.append(n2)
	g.fragments.sort()
	g.map_id = String(d.get("karte", "spieler_zimmer"))
	g.pos = Vector2i(int(d.get("x", 3)), int(d.get("y", 4)))
	g.facing = String(d.get("blick", "s"))
	if not ["n", "s", "w", "e"].has(g.facing):
		g.facing = "s"
	g.minute = posmod(int(d.get("uhr", 480)), PSDefs.DAY_MINUTES)
	g.playtime = maxf(0.0, float(d.get("spielzeit", 0.0)))
	g.steps = maxi(0, int(d.get("schritte", 0)))
	g.repel = maxi(0, int(d.get("duftrauch", 0)))
	var hs = d.get("rastplatz", {})
	if typeof(hs) == TYPE_DICTIONARY and hs.has("map"):
		g.heal_spot = {"map": String(hs["map"]), "x": int(hs.get("x", 0)), "y": int(hs.get("y", 0)), "inst": String(hs.get("inst", ""))}
		var hr = hs.get("ret", {})
		if typeof(hr) == TYPE_DICTIONARY and hr.has("map"):
			g.heal_spot["ret"] = {"map": String(hr["map"]), "x": int(hr.get("x", 0)), "y": int(hr.get("y", 0))}
	var ms = d.get("kartenzustand", {})
	if typeof(ms) == TYPE_DICTIONARY:
		for k in ms:
			if typeof(ms[k]) == TYPE_DICTIONARY:
				var weg: Array = []
				var src = (ms[k] as Dictionary).get("weg", [])
				if typeof(src) == TYPE_ARRAY:
					for v in src:
						weg.append(String(v))
				g.map_state[String(k)] = {"weg": weg}
	var rw = d.get("rueckweg", {})
	if typeof(rw) == TYPE_DICTIONARY and rw.has("map"):
		g.interior_return = {"map": String(rw["map"]), "x": int(rw.get("x", 0)), "y": int(rw.get("y", 0))}
	g.interior_inst = String(d.get("innenraum", ""))
	return g
