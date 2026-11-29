class_name WWItems
extends RefCounted
## Gegenstände von Würfelwelt. Gespeichert werden Text-IDs (z. B. "eisen_spitzhacke") – stabil über
## Versionen. Unbekannte IDs aus neueren Versionen bleiben im Inventar erhalten (werden als „?“
## gezeigt), gehen also nach einem Rollback nicht verloren.

const B = preload("ww_blocks.gd")
const T = B.Tool

## Werkzeugstufen: Holz 0, Stein 1, Eisen 2, Kristall 3
const MATS := [
	["holz", "Holz", 2.0, 60, 0],
	["stein", "Stein", 4.0, 132, 1],
	["eisen", "Eisen", 6.0, 251, 2],
	["kristall", "Kristall", 8.0, 1562, 3],
]
const TOOLS := [
	["spitzhacke", "spitzhacke", T.PICKAXE],
	["axt", "axt", T.AXE],
	["schaufel", "schaufel", T.SHOVEL],
	["hacke", "hacke", T.HOE],
]
const TOOL_NAMES := {"spitzhacke": "Spitzhacke", "axt": "Axt", "schaufel": "Schaufel", "hacke": "Hacke"}

## Kreativ-Reiter
const CATS := ["Bauen", "Natur", "Werkzeuge", "Essen", "Material"]

static var defs := {}        ## id → {name, stack, block, tool, tier, speed, dur, food, sat, fuel, cat, ...}
static var order: Array[String] = []   ## Reihenfolge für das Kreativ-Inventar
static var _done := false


static func init() -> void:
	if _done:
		return
	WWBlocks.init()
	# Blöcke als Gegenstände
	var bauen := ["stein", "pflasterstein", "steinziegel", "ziegelblock", "sandstein", "eichenbretter", "birkenbretter",
		"tannenbretter", "eichenstamm", "birkenstamm", "tannenstamm", "glas", "wolle_weiss", "wolle_grau",
		"wolle_braun", "wolle_schwarz", "wolle_rot", "wolle_gelb", "wolle_blau", "eisenblock", "goldblock",
		"kristallblock", "kohleblock", "heuballen", "werkbank", "ofen", "truhe", "fackel"]
	var natur := ["gras", "erde", "sand", "kies", "tonblock", "schnee", "schneegras", "grundgestein", "kohleerz",
		"eisenerz", "golderz", "kristallerz", "eichenlaub", "birkenlaub", "tannennadeln", "grasbueschel", "mohn",
		"loewenzahn", "kornblume", "eichensetzling", "birkensetzling", "tannensetzling", "trockenbusch"]
	for list_cat in [[bauen, "Bauen"], [natur, "Natur"]]:
		for id: String in list_cat[0]:
			var bid := _block_of(id)
			_add(id, B.NAMES[bid], {"block": bid, "cat": list_cat[1]})
	# Werkzeuge
	for m in MATS:
		for t in TOOLS:
			var id: String = m[0] + "_" + t[0]
			_add(id, str(m[1]) + str(TOOL_NAMES[t[0]]).to_lower(),  # z. B. „Holzspitzhacke“, „Steinaxt“
				{"stack": 1, "tool": t[2], "tier": m[4], "speed": m[2], "dur": m[3], "dmg": 2 + m[4] + (1 if t[2] == T.AXE else 0),
				"cat": "Werkzeuge", "mat": m[0], "kind": t[1], "fuel": 5.0 if m[0] == "holz" else 0.0})
	_add("schere", "Schere", {"stack": 1, "tool": T.SHEARS, "tier": 2, "speed": 6.0, "dur": 238, "cat": "Werkzeuge"})
	_add("eimer", "Eimer", {"stack": 16, "cat": "Werkzeuge"})
	_add("wassereimer", "Wassereimer", {"stack": 1, "cat": "Werkzeuge"})
	_add("milcheimer", "Milcheimer", {"stack": 1, "cat": "Essen", "food": 4, "sat": 4.0, "drink": true})
	# Essen
	var foods := [
		["apfel", "Apfel", 4, 2.4], ["brot", "Brot", 5, 6.0], ["karotte", "Karotte", 3, 3.6],
		["rohes_hammelfleisch", "Rohes Hammelfleisch", 2, 1.2], ["hammelbraten", "Hammelbraten", 6, 9.6],
		["rohes_rindfleisch", "Rohes Rindfleisch", 3, 1.8], ["steak", "Steak", 8, 12.8],
		["rohes_haehnchen", "Rohes Hähnchen", 2, 1.2], ["brathaehnchen", "Brathähnchen", 6, 7.2],
		["rohes_schweinefleisch", "Rohes Schweinefleisch", 3, 1.8], ["schweinebraten", "Schweinebraten", 8, 12.8],
		["spiegelei", "Spiegelei", 5, 6.0],
	]
	for f in foods:
		_add(f[0], f[1], {"food": f[2], "sat": f[3], "cat": "Essen"})
	defs["karotte"]["plant"] = B.CARROT
	# Material
	var mats := [
		["stock", "Stock"], ["kohle", "Kohle"], ["eisenbarren", "Eisenbarren"], ["goldbarren", "Goldbarren"],
		["kristall", "Kristall"], ["ton", "Tonklumpen"], ["ziegel", "Ziegelstein"], ["weizen", "Weizen"],
		["samen", "Weizensamen"], ["ei", "Ei"], ["farbstoff_rot", "Roter Farbstoff"],
		["farbstoff_gelb", "Gelber Farbstoff"], ["farbstoff_blau", "Blauer Farbstoff"],
	]
	for m in mats:
		_add(m[0], m[1], {"cat": "Material"})
	defs["ei"]["stack"] = 16
	defs["samen"]["plant"] = B.WHEAT
	# Brennstoffe (Sekunden; ein Gegenstand schmilzt in WWRecipes.SMELT_TIME)
	for id in ["kohle"]:
		defs[id]["fuel"] = 40.0
	defs["kohleblock"]["fuel"] = 400.0
	for id in ["eichenstamm", "birkenstamm", "tannenstamm", "eichenbretter", "birkenbretter", "tannenbretter",
			"werkbank", "truhe"]:
		defs[id]["fuel"] = 7.5
	for id in ["stock", "eichensetzling", "birkensetzling", "tannensetzling", "trockenbusch"]:
		defs[id]["fuel"] = 2.5
	_done = true


static func _block_of(id: String) -> int:
	for b in B.COUNT:
		if B.ITEM[b] == id:
			return b
	return -1


static func _add(id: String, name: String, o: Dictionary) -> void:
	var d := {"name": name, "stack": 64, "block": -1, "tool": T.NONE, "tier": -1, "speed": 1.0, "dur": 0,
		"dmg": 1, "food": 0, "sat": 0.0, "fuel": 0.0, "cat": "Material", "plant": -1}
	for k in o:
		d[k] = o[k]
	defs[id] = d
	order.append(id)


static func has(id: String) -> bool:
	return defs.has(id)


static func def(id: String) -> Dictionary:
	return defs.get(id, {"name": "Unbekannt (" + id + ")", "stack": 64, "block": -1, "tool": T.NONE, "tier": -1,
		"speed": 1.0, "dur": 0, "dmg": 1, "food": 0, "sat": 0.0, "fuel": 0.0, "cat": "", "plant": -1})


static func name_of(id: String) -> String:
	return str(def(id)["name"])


static func stack_of(id: String) -> int:
	return int(def(id)["stack"])


static func is_tool_item(id: String) -> bool:
	return int(def(id)["dur"]) > 0


# --- Abbauen --------------------------------------------------------------------------------

## Abbauzeit in Sekunden (−1 = nicht abbaubar). Nach dem klassischen Vorbild:
## passendes Werkzeug: Härte × 1,5 / Tempo; nötiges Werkzeug fehlt: Härte × 5; sonst Härte × 1,5.
static func break_time(block: int, tool_id: String) -> float:
	var hard := B.HARDNESS[block]
	if hard < 0.0:
		return -1.0
	if hard == 0.0:
		return 0.05
	var d := def(tool_id) if tool_id != "" else {}
	var need := B.TOOL[block]
	var ttype: int = d.get("tool", T.NONE)
	var speed := 1.0
	if need != T.NONE and ttype == need:
		speed = float(d.get("speed", 1.0))
	elif ttype == T.SHEARS and (B.is_leaves(block) or (block >= B.WOOL and block < B.WOOL + 7)):
		speed = 6.0
	var gets := can_harvest(block, tool_id)
	if not gets:
		return hard * 5.0
	return hard * 1.5 / speed


## Bekommt man mit diesem Werkzeug einen Ertrag? (Stein, Erze, Metallblöcke brauchen eine Spitzhacke)
static func can_harvest(block: int, tool_id: String) -> bool:
	var tier := B.TIER[block]
	if tier < 0:
		return true
	var d := def(tool_id) if tool_id != "" else {}
	return int(d.get("tool", T.NONE)) == B.TOOL[block] and int(d.get("tier", -1)) >= tier


## Ertrag beim Abbauen: Array von [Gegenstand, Anzahl]
static func drops(block: int, tool_id: String, rng: RandomNumberGenerator) -> Array:
	if not can_harvest(block, tool_id):
		return []
	var shears := int(def(tool_id).get("tool", T.NONE)) == T.SHEARS if tool_id != "" else false
	match block:
		B.STONE: return [["pflasterstein", 1]]
		B.GRASS, B.SNOW_GRASS, B.FARMLAND, B.FARMLAND_WET: return [["erde", 1]]
		B.COAL_ORE: return [["kohle", 1]]
		B.CRYSTAL_ORE: return [["kristall", 1]]
		B.CLAY: return [["ton", 4]]
		B.GLASS: return []
		B.TALL_GRASS:
			if shears:
				return [["grasbueschel", 1]]
			return [["samen", 1]] if rng.randf() < 0.14 else []
		B.DEAD_BUSH: return [["stock", rng.randi_range(0, 2)]]
		B.BEDROCK: return []
	if B.is_leaves(block):
		if shears:
			return [[B.ITEM[block], 1]]
		var out := []
		if rng.randf() < 0.06:
			out.append([["eichensetzling", "birkensetzling", "tannensetzling"][block - B.LEAVES_OAK], 1])
		if block == B.LEAVES_OAK and rng.randf() < 0.04:
			out.append(["apfel", 1])
		return out
	if block >= B.WHEAT and block < B.WHEAT + 4:
		if B.crop_stage(block) == 3:
			return [["weizen", 1], ["samen", rng.randi_range(1, 3)]]
		return [["samen", 1]]
	if block >= B.CARROT and block < B.CARROT + 4:
		return [["karotte", rng.randi_range(2, 4) if B.crop_stage(block) == 3 else 1]]
	var item := B.ITEM[block]
	if item == "":
		return []
	return [[item, 1]]


# --- Inventar -----------------------------------------------------------------------------------

## Inventar mit Plätzen: 0–8 Schnellleiste, 9–35 Rucksack (beim Spieler). Auch für Truhen (27) und
## Öfen (3) genutzt. Je Platz: Gegenstand, Anzahl, Abnutzung.
class Inv extends RefCounted:
	var ids := PackedStringArray()
	var counts := PackedInt32Array()
	var wear := PackedInt32Array()

	func _init(size: int = 36) -> void:
		ids.resize(size)
		counts.resize(size)
		wear.resize(size)

	func size() -> int:
		return ids.size()

	func clear() -> void:
		for i in ids.size():
			ids[i] = ""
			counts[i] = 0
			wear[i] = 0

	func set_slot(i: int, id: String, n: int, w: int = 0) -> void:
		if n <= 0 or id == "":
			id = ""
			n = 0
			w = 0
		ids[i] = id
		counts[i] = n
		wear[i] = w

	func is_empty(i: int) -> bool:
		return ids[i] == "" or counts[i] <= 0

	func count(id: String) -> int:
		var n := 0
		for i in ids.size():
			if ids[i] == id:
				n += counts[i]
		return n

	## Legt Gegenstände ab (erst auf passende Stapel, dann in freie Plätze; Schnellleiste zuerst).
	## Gibt zurück, was nicht mehr passt.
	func add(id: String, n: int, w: int = 0) -> int:
		if n <= 0 or id == "":
			return 0
		var stack := WWItems.stack_of(id)
		if stack > 1:
			for i in ids.size():
				if ids[i] == id and counts[i] < stack:
					var put := mini(n, stack - counts[i])
					counts[i] += put
					n -= put
					if n == 0:
						return 0
		for i in ids.size():
			if ids[i] == "" or counts[i] <= 0:
				var put := mini(n, stack)
				set_slot(i, id, put, w)
				n -= put
				if n == 0:
					return 0
		return n

	func can_add(id: String, n: int) -> bool:
		var stack := WWItems.stack_of(id)
		for i in ids.size():
			if ids[i] == "" or counts[i] <= 0:
				n -= stack
			elif ids[i] == id and stack > 1:
				n -= stack - counts[i]
			if n <= 0:
				return true
		return n <= 0

	## Entfernt bis zu n Stück (von hinten nach vorne, damit die Schnellleiste möglichst bleibt).
	func remove(id: String, n: int) -> int:
		var removed := 0
		var i := ids.size() - 1
		while i >= 0 and removed < n:
			if ids[i] == id:
				var take := mini(n - removed, counts[i])
				counts[i] -= take
				removed += take
				if counts[i] <= 0:
					set_slot(i, "", 0)
			i -= 1
		return removed

	func take_one(i: int) -> void:
		counts[i] -= 1
		if counts[i] <= 0:
			set_slot(i, "", 0)

	func to_array() -> Array:
		var out := []
		for i in ids.size():
			if ids[i] == "" or counts[i] <= 0:
				out.append(null)
			else:
				out.append([ids[i], counts[i], wear[i]])
		return out

	## Aus gespeicherten Daten (fehlerhafte Einträge werden leer, Unbekanntes bleibt erhalten)
	func from_array(a) -> void:
		clear()
		if typeof(a) != TYPE_ARRAY:
			return
		for i in mini(a.size(), ids.size()):
			var e = a[i]
			if typeof(e) == TYPE_ARRAY and e.size() >= 2 and typeof(e[0]) == TYPE_STRING:
				var n := int(e[1]) if typeof(e[1]) in [TYPE_INT, TYPE_FLOAT] else 0
				var w := int(e[2]) if e.size() > 2 and typeof(e[2]) in [TYPE_INT, TYPE_FLOAT] else 0
				set_slot(i, e[0], clampi(n, 0, 9999), maxi(0, w))
