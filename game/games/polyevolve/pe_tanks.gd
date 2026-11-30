class_name PETanks
extends RefCounted
## Panzerdaten von Poly-evolve: kompletter Upgrade-Baum bis Stufe 45 (wie im Vorbild), dazu Bosse,
## Dominatoren, Mutterschiff und Arena-Schließer. Alle Maße in Vielfachen des Körperradius R.
##
## Lauf (barrel): a Winkel (Grad), y seitlicher Versatz, x Beginn, l Länge (Mündung), w Breite,
##   tw Breite an der Mündung relativ zu w (Trapez, 1 = Rechteck), k Art, d Phase (0..1 der Nachladezeit),
##   rl/dmg/pen/spd/life/sz Faktoren, spr Streuung (Grad), rec Rückstoß, trap Fallenspitze, deco nur Zierde.
## Arten: bullet, drone, auto_drone, necro, unit, auto_unit, trap, minion, rocket, skimmer, crasher, summon
## Geschütztürme (turret): a Lage (Grad), r Abstand, s Radius, l/w Lauf, rl/dmg/pen/spd Faktoren.

const STAT_COUNT := 8
const MAX_LEVEL := 45

## Punkte, ab denen ein Level erreicht ist (Index = Level - 1)
const LEVEL_SCORE := [
	0, 4, 13, 28, 50, 78, 113, 157, 211, 275,
	350, 437, 538, 655, 787, 938, 1109, 1301, 1516, 1757,
	2026, 2325, 2658, 3026, 3433, 3883, 4379, 4925, 5525, 6184,
	6907, 7698, 8537, 9426, 10368, 11367, 12426, 13549, 14739, 16000,
	17337, 18754, 20256, 21849, 23536,
]

const STAT_LABELS := ["Lebensregeneration", "Max. Leben", "Körperschaden", "Kugeltempo",
	"Durchschlag", "Kugelschaden", "Nachladen", "Bewegungstempo"]
const STAT_LABELS_DRONE := ["Lebensregeneration", "Max. Leben", "Körperschaden", "Drohnentempo",
	"Drohnenleben", "Drohnenschaden", "Nachladen", "Bewegungstempo"]
const STAT_LABELS_NECRO := ["Lebensregeneration", "Max. Leben", "Körperschaden", "Drohnentempo",
	"Drohnenleben", "Drohnenschaden", "Drohnenanzahl", "Bewegungstempo"]
const STAT_LABELS_TRAP := ["Lebensregeneration", "Max. Leben", "Körperschaden", "Fallentempo",
	"Fallenleben", "Fallenschaden", "Nachladen", "Bewegungstempo"]
## Farben der Wertebalken
const STAT_COLORS := [Color8(238, 182, 144), Color8(236, 108, 240), Color8(154, 108, 240), Color8(108, 150, 240),
	Color8(240, 216, 108), Color8(240, 108, 108), Color8(152, 240, 108), Color8(108, 240, 236)]

## Ab diesen Leveln gibt es eine neue Klasse
const TIER_LEVELS := [15, 30, 45]

static var CLASSES := {}
## Reihenfolge der Klassen im Baum (Sandbox-Auswahl, Tests)
static var ORDER: Array[String] = []
static var _children := {}


static func _static_init() -> void:
	_define()
	for id: String in CLASSES:
		_children[id] = []
	for id in ORDER:
		for p: String in CLASSES[id].get("from", []):
			_children[p].append(id)


# --- Abfragen ---------------------------------------------------------------------------

static func info(id: String) -> Dictionary:
	return CLASSES.get(id, CLASSES["tank"])


static func display_name(id: String) -> String:
	return str(info(id)["name"])


## Klassen, in die man von id aus mit dem gegebenen Level aufsteigen kann.
static func upgrades(id: String, level: int) -> Array:
	var out := []
	for c: String in _children.get(id, []):
		if level >= int(CLASSES[c]["level"]):
			out.append(c)
	return out


static func children(id: String) -> Array:
	return _children.get(id, [])


## Klassen im Upgrade-Baum (ohne Bosse u. ä.)
static func tree_classes() -> Array[String]:
	var out: Array[String] = []
	for id in ORDER:
		if CLASSES[id].get("tier", 0) > 0:
			out.append(id)
	return out


static func level_for_score(score: float) -> int:
	var lv := 1
	for i in range(1, LEVEL_SCORE.size()):
		if score >= LEVEL_SCORE[i]:
			lv = i + 1
		else:
			break
	return lv


static func score_for_level(level: int) -> int:
	return LEVEL_SCORE[clampi(level, 1, MAX_LEVEL) - 1]


## Skillpunkte, die man bis zu einem Level insgesamt bekommt (Level 2–28 je einer, dann ab 30 alle 3 Level) → 33 bei 45.
static func points_for_level(level: int) -> int:
	var p := mini(level, 28) - 1
	if level >= 30:
		p += 1 + (level - 30) / 3
	return p


static func is_smasher(id: String) -> bool:
	return info(id).get("smasher", false)


## Höchststufe eines Werts für die Klasse (Smasher: 10 auf Körperwerte, keine Kugelwerte).
static func stat_max(id: String, stat: int) -> int:
	if is_smasher(id):
		return 10 if stat in [0, 1, 2, 7] else 0
	return 7


static func stat_labels(id: String) -> Array:
	match str(info(id).get("labels", "bullet")):
		"drone":
			return STAT_LABELS_DRONE
		"necro":
			return STAT_LABELS_NECRO
		"trap":
			return STAT_LABELS_TRAP
	return STAT_LABELS


# --- Definitionen -------------------------------------------------------------------------

static func _b(a: float, y: float, l: float, w: float, d := 0.0, extra := {}) -> Dictionary:
	var b := {"a": deg_to_rad(a), "y": y, "x": 0.0, "l": l, "w": w, "tw": 1.0, "k": "bullet", "d": d,
		"rl": 1.0, "dmg": 1.0, "pen": 1.0, "spd": 1.0, "life": 1.0, "sz": 1.0, "spr": 0.0, "rec": 1.0,
		"trap": false, "deco": false}
	b.merge(extra, true)
	return b


static func _t(a: float, r: float, extra := {}) -> Dictionary:
	var t := {"a": deg_to_rad(a), "r": r, "s": 0.32, "l": 0.95, "w": 0.32, "rl": 1.0, "dmg": 0.6, "pen": 0.8,
		"spd": 1.0, "range": 820.0}
	t.merge(extra, true)
	return t


static func _add(id: String, name: String, tier: int, from: Array, level: int, barrels: Array, extra := {}) -> void:
	var c := {"id": id, "name": name, "tier": tier, "from": from, "level": level, "barrels": barrels,
		"turrets": [], "fov": 1.0, "speed": 1.0, "drones": 0, "invis": 0.0, "smasher": false, "spikes": "",
		"body": "circle", "bodydmg": 1.0, "hp": 1.0, "labels": "bullet"}
	c.merge(extra, true)
	CLASSES[id] = c
	ORDER.append(id)


static func _spawner(a: float, l: float, w: float, kind: String, d := 0.0, y := 0.0) -> Dictionary:
	return _b(a, y, l, w, d, {"tw": 1.7, "k": kind})


static func _trap(a: float, l: float, w: float, d := 0.0, extra := {}) -> Dictionary:
	var e := {"k": "trap", "trap": true, "rl": 1.5}
	e.merge(extra, true)
	return _b(a, 0.0, l, w, d, e)


static func _define() -> void:
	var BASIC := [_b(0, 0, 1.9, 0.84)]
	# Stufe 1
	_add("tank", "Tank", 1, [], 1, BASIC)
	# Stufe 2 (Level 15)
	_add("twin", "Twin", 2, ["tank"], 15, [
		_b(0, -0.5, 1.9, 0.64, 0.0, {"dmg": 0.65, "pen": 0.9}),
		_b(0, 0.5, 1.9, 0.64, 0.5, {"dmg": 0.65, "pen": 0.9})])
	_add("sniper", "Sniper", 2, ["tank"], 15, [
		_b(0, 0, 2.3, 0.84, 0.0, {"rl": 1.5, "spd": 1.5, "life": 1.25})], {"fov": 1.11})
	_add("machine_gun", "Machine Gun", 2, ["tank"], 15, [
		_b(0, 0, 1.75, 0.84, 0.0, {"tw": 1.55, "rl": 0.5, "dmg": 0.7, "spr": 12.0})])
	_add("flank_guard", "Flank Guard", 2, ["tank"], 15, [
		_b(0, 0, 1.9, 0.84), _b(180, 0, 1.6, 0.84)])
	# Stufe 3 (Level 30)
	_add("triple_shot", "Triple Shot", 3, ["twin"], 30, [
		_b(-45, 0, 1.9, 0.84, 0.0, {"dmg": 0.7}), _b(45, 0, 1.9, 0.84, 0.0, {"dmg": 0.7}),
		_b(0, 0, 1.9, 0.84, 0.0, {"dmg": 0.7})])
	_add("quad_tank", "Quad Tank", 3, ["twin", "flank_guard"], 30, _ring(4, 1.9, 0.84, {"dmg": 0.75}, false))
	_add("twin_flank", "Twin Flank", 3, ["twin", "flank_guard"], 30, _twins([0, 180], 0.65))
	_add("assassin", "Assassin", 3, ["sniper"], 30, [
		_b(0, 0, 2.7, 0.84, 0.0, {"rl": 2.0, "spd": 1.75, "life": 1.45}),
		_b(0, 0, 1.2, 1.15, 0.0, {"tw": 0.73, "deco": true})], {"fov": 1.25, "speed": 0.95})
	_add("overseer", "Overseer", 3, ["sniper"], 30, [
		_spawner(90, 1.5, 0.66, "drone"), _spawner(-90, 1.5, 0.66, "drone", 0.5)],
		{"drones": 8, "fov": 1.1, "speed": 0.9, "labels": "drone"})
	_add("hunter", "Hunter", 3, ["sniper"], 30, [
		_b(0, 0, 2.3, 0.56, 0.0, {"rl": 1.3, "spd": 1.25, "dmg": 0.75, "life": 1.2}),
		_b(0, 0, 2.0, 0.84, 0.15, {"rl": 1.3, "spd": 1.25, "dmg": 0.75, "life": 1.2})], {"fov": 1.11})
	_add("trapper", "Trapper", 3, ["sniper"], 30, [_trap(0, 1.4, 0.84)], {"labels": "trap"})
	_add("destroyer", "Destroyer", 3, ["machine_gun"], 30, [
		_b(0, 0, 1.9, 1.2, 0.0, {"rl": 4.0, "dmg": 3.0, "pen": 2.0, "spd": 0.7, "rec": 14.0})])
	_add("gunner", "Gunner", 3, ["machine_gun"], 30, _gunner(0.0))
	_add("tri_angle", "Tri-Angle", 3, ["flank_guard"], 30, [
		_b(0, 0, 1.9, 0.84), _thruster(150, 1.6, 0.5), _thruster(-150, 1.6, 0.5)])
	_add("auto_3", "Auto 3", 3, ["flank_guard"], 30, [], {"turrets": [_t(0, 0.72), _t(120, 0.72), _t(240, 0.72)]})
	_add("smasher", "Smasher", 3, ["tank"], 30, [], {"smasher": true, "spikes": "hex", "bodydmg": 1.5,
		"speed": 1.05})
	# Stufe 4 (Level 45)
	_add("triplet", "Triplet", 4, ["triple_shot"], 45, [
		_b(0, -0.5, 1.6, 0.6, 0.5, {"dmg": 0.6, "pen": 0.7}), _b(0, 0.5, 1.6, 0.6, 0.5, {"dmg": 0.6, "pen": 0.7}),
		_b(0, 0, 1.9, 0.66, 0.0, {"dmg": 0.6, "pen": 0.7})])
	_add("penta_shot", "Penta Shot", 4, ["triple_shot"], 45, [
		_b(-45, 0, 1.5, 0.84, 0.66, {"dmg": 0.55}), _b(45, 0, 1.5, 0.84, 0.66, {"dmg": 0.55}),
		_b(-22.5, 0, 1.7, 0.84, 0.33, {"dmg": 0.55}), _b(22.5, 0, 1.7, 0.84, 0.33, {"dmg": 0.55}),
		_b(0, 0, 1.9, 0.84, 0.0, {"dmg": 0.55})])
	var spread := []
	for i in range(5, 0, -1):
		var ang := 15.0 * i
		var ln := 1.9 - 0.11 * i
		for s in [-1.0, 1.0]:
			spread.append(_b(ang * s, 0, ln, 0.42, i / 6.0, {"dmg": 0.45, "pen": 0.8, "rl": 1.3}))
	spread.append(_b(0, 0, 1.9, 0.7, 0.0, {"dmg": 0.7, "rl": 1.3}))
	_add("spread_shot", "Spread Shot", 4, ["triple_shot"], 45, spread)
	_add("octo_tank", "Octo Tank", 4, ["quad_tank"], 45, _ring(8, 1.9, 0.84, {"dmg": 0.65}, true))
	_add("auto_5", "Auto 5", 4, ["quad_tank", "auto_3"], 45, [], {"turrets": [
		_t(0, 0.74, {"s": 0.28}), _t(72, 0.74, {"s": 0.28}), _t(144, 0.74, {"s": 0.28}), _t(216, 0.74, {"s": 0.28}),
		_t(288, 0.74, {"s": 0.28})]})
	_add("triple_twin", "Triple Twin", 4, ["twin_flank"], 45, _twins([0, 120, 240], 0.55))
	_add("battleship", "Battleship", 4, ["twin_flank", "overseer"], 45, [
		_b(90, -0.42, 1.3, 0.4, 0.0, {"tw": 1.5, "k": "unit", "rl": 0.45}),
		_b(90, 0.42, 1.3, 0.4, 0.5, {"tw": 1.5, "k": "auto_unit", "rl": 0.45}),
		_b(-90, -0.42, 1.3, 0.4, 0.25, {"tw": 1.5, "k": "auto_unit", "rl": 0.45}),
		_b(-90, 0.42, 1.3, 0.4, 0.75, {"tw": 1.5, "k": "unit", "rl": 0.45})], {"labels": "drone", "fov": 1.1})
	_add("ranger", "Ranger", 4, ["assassin"], 45, [
		_b(0, 0, 2.95, 0.84, 0.0, {"rl": 2.3, "spd": 1.9, "life": 1.55}),
		_b(0, 0, 1.25, 1.2, 0.0, {"tw": 0.7, "deco": true})], {"fov": 1.43, "speed": 0.92})
	_add("stalker", "Stalker", 4, ["assassin"], 45, [
		_b(0, 0, 2.6, 0.84, 0.0, {"tw": 1.25, "rl": 2.0, "spd": 1.75, "life": 1.45})],
		{"fov": 1.25, "speed": 0.95, "invis": 1.5})
	_add("overlord", "Overlord", 4, ["overseer"], 45, [
		_spawner(0, 1.5, 0.66, "drone"), _spawner(90, 1.5, 0.66, "drone", 0.25),
		_spawner(180, 1.5, 0.66, "drone", 0.5), _spawner(270, 1.5, 0.66, "drone", 0.75)],
		{"drones": 8, "fov": 1.1, "speed": 0.9, "labels": "drone"})
	_add("necromancer", "Necromancer", 4, ["overseer"], 45, [
		_spawner(90, 1.45, 0.66, "necro"), _spawner(-90, 1.45, 0.66, "necro", 0.5)],
		{"drones": 20, "fov": 1.1, "speed": 0.9, "body": "square", "labels": "necro"})
	_add("manager", "Manager", 4, ["overseer"], 45, [_b(0, 0, 1.5, 0.84, 0.0, {"tw": 1.6, "k": "drone"})],
		{"drones": 8, "fov": 1.1, "invis": 1.5, "labels": "drone"})
	_add("overtrapper", "Overtrapper", 4, ["overseer", "trapper"], 45, [
		_trap(0, 1.4, 0.84), _spawner(125, 1.4, 0.6, "drone"), _spawner(-125, 1.4, 0.6, "drone", 0.5)],
		{"drones": 2, "labels": "trap"})
	_add("factory", "Factory", 4, ["overseer"], 45, [_b(0, 0, 1.4, 1.0, 0.0, {"tw": 1.4, "k": "minion"})],
		{"drones": 6, "fov": 1.1, "speed": 0.9, "body": "square", "labels": "drone"})
	_add("predator", "Predator", 4, ["hunter"], 45, [
		_b(0, 0, 2.35, 0.55, 0.0, {"rl": 1.5, "spd": 1.3, "dmg": 0.7, "life": 1.3}),
		_b(0, 0, 2.15, 0.75, 0.12, {"rl": 1.5, "spd": 1.3, "dmg": 0.7, "life": 1.3}),
		_b(0, 0, 1.95, 0.95, 0.24, {"rl": 1.5, "spd": 1.3, "dmg": 0.7, "life": 1.3})],
		{"fov": 1.25, "zoom": true})
	var stream := []
	for i in 5:
		stream.append(_b(0, 0, 2.3 - 0.15 * i, 0.6, i * 0.2, {"dmg": 0.25, "pen": 0.6, "spd": 1.1}))
	_add("streamliner", "Streamliner", 4, ["hunter", "gunner"], 45, stream, {"fov": 1.11})
	_add("tri_trapper", "Tri-Trapper", 4, ["trapper"], 45, [_trap(0, 1.4, 0.84), _trap(120, 1.4, 0.84),
		_trap(240, 1.4, 0.84)], {"labels": "trap"})
	_add("gunner_trapper", "Gunner Trapper", 4, ["trapper", "gunner"], 45, [
		_b(0, -0.3, 1.7, 0.38, 0.0, {"dmg": 0.5, "pen": 0.6, "rl": 0.6}),
		_b(0, 0.3, 1.7, 0.38, 0.5, {"dmg": 0.5, "pen": 0.6, "rl": 0.6}),
		_trap(180, 1.35, 1.0, 0.0, {"rec": 3.0})], {"labels": "trap"})
	_add("mega_trapper", "Mega Trapper", 4, ["trapper"], 45, [
		_trap(0, 1.45, 1.15, 0.0, {"rl": 2.6, "dmg": 1.7, "pen": 2.2})], {"labels": "trap"})
	_add("auto_trapper", "Auto Trapper", 4, ["trapper"], 45, [_trap(0, 1.4, 0.84)],
		{"turrets": [_t(0, 0.0, {"s": 0.45, "l": 1.05, "w": 0.4})], "labels": "trap"})
	_add("hybrid", "Hybrid", 4, ["destroyer"], 45, [
		_b(0, 0, 1.9, 1.2, 0.0, {"rl": 4.0, "dmg": 3.0, "pen": 2.0, "spd": 0.7, "rec": 14.0}),
		_spawner(180, 1.45, 0.66, "auto_drone")], {"drones": 2})
	_add("annihilator", "Annihilator", 4, ["destroyer"], 45, [
		_b(0, 0, 1.9, 1.65, 0.0, {"rl": 4.0, "dmg": 4.0, "pen": 2.6, "spd": 0.65, "rec": 24.0})])
	_add("skimmer", "Skimmer", 4, ["destroyer"], 45, [
		_b(0, 0, 1.9, 1.2, 0.0, {"tw": 0.82, "k": "skimmer", "rl": 3.5, "dmg": 1.4, "pen": 2.0, "spd": 0.55,
			"rec": 6.0}),
		_b(0, 0, 1.25, 1.35, 0.0, {"deco": true})])
	_add("rocketeer", "Rocketeer", 4, ["destroyer"], 45, [
		_b(0, 0, 1.9, 0.9, 0.0, {"tw": 1.45, "k": "rocket", "rl": 3.2, "dmg": 1.5, "pen": 2.0, "spd": 0.35,
			"rec": 4.0})])
	_add("auto_gunner", "Auto Gunner", 4, ["gunner", "auto_3"], 45, _gunner(0.0),
		{"turrets": [_t(0, 0.0, {"s": 0.45, "l": 1.05, "w": 0.4})]})
	_add("booster", "Booster", 4, ["tri_angle"], 45, [
		_b(0, 0, 1.9, 0.84), _thruster(135, 1.45, 0.5), _thruster(-135, 1.45, 0.5),
		_thruster(160, 1.65, 0.0), _thruster(-160, 1.65, 0.0)])
	_add("fighter", "Fighter", 4, ["tri_angle"], 45, [
		_b(0, 0, 1.9, 0.84), _b(90, 0, 1.6, 0.84, 0.0, {"dmg": 0.8}), _b(-90, 0, 1.6, 0.84, 0.0, {"dmg": 0.8}),
		_thruster(150, 1.6, 0.5), _thruster(-150, 1.6, 0.5)])
	_add("landmine", "Landmine", 4, ["smasher"], 45, [], {"smasher": true, "spikes": "land", "bodydmg": 1.5,
		"speed": 1.05, "invis": 1.5})
	_add("auto_smasher", "Auto Smasher", 4, ["smasher"], 45, [], {"smasher": true, "spikes": "hex",
		"bodydmg": 1.5, "speed": 1.05, "turrets": [_t(0, 0.0, {"s": 0.45, "l": 1.05, "w": 0.4})]})
	_add("spike", "Spike", 4, ["smasher"], 45, [], {"smasher": true, "spikes": "spike", "bodydmg": 2.0,
		"speed": 1.0})
	_add("sprayer", "Sprayer", 4, ["machine_gun"], 45, [
		_b(0, 0, 2.3, 0.5, 0.0, {"dmg": 0.6, "spr": 3.0}),
		_b(0, 0, 1.75, 0.84, 0.5, {"tw": 1.55, "rl": 0.5, "dmg": 0.6, "spr": 12.0})])

	# --- Gegner außerhalb des Baums (tier 0) ---
	_add("guardian", "Wächter", 0, [], 0, [_spawner(0, 1.3, 0.5, "crasher")],
		{"drones": 24, "body": "triangle", "speed": 0.55, "hp": 1.0})
	_add("summoner", "Beschwörer", 0, [], 0, [
		_spawner(0, 1.25, 0.55, "summon"), _spawner(90, 1.25, 0.55, "summon", 0.25),
		_spawner(180, 1.25, 0.55, "summon", 0.5), _spawner(270, 1.25, 0.55, "summon", 0.75)],
		{"drones": 28, "body": "square", "speed": 0.45})
	_add("fallen_booster", "Gefallener Booster", 0, [], 0, [
		_b(0, 0, 1.9, 0.84), _thruster(135, 1.45, 0.5), _thruster(-135, 1.45, 0.5),
		_thruster(160, 1.65, 0.0), _thruster(-160, 1.65, 0.0)], {"speed": 1.1})
	_add("fallen_overlord", "Gefallener Overlord", 0, [], 0, [
		_spawner(0, 1.5, 0.66, "auto_drone"), _spawner(90, 1.5, 0.66, "auto_drone", 0.25),
		_spawner(180, 1.5, 0.66, "auto_drone", 0.5), _spawner(270, 1.5, 0.66, "auto_drone", 0.75)],
		{"drones": 12, "speed": 0.5})
	_add("defender", "Verteidiger", 0, [], 0, [
		_trap(0, 1.15, 0.5, 0.0, {"rl": 1.0}), _trap(120, 1.15, 0.5, 0.33, {"rl": 1.0}),
		_trap(240, 1.15, 0.5, 0.66, {"rl": 1.0})],
		{"body": "triangle", "speed": 0.4, "turrets": [
			_t(60, 0.62, {"s": 0.2, "l": 0.5, "w": 0.2, "range": 900.0}),
			_t(180, 0.62, {"s": 0.2, "l": 0.5, "w": 0.2, "range": 900.0}),
			_t(300, 0.62, {"s": 0.2, "l": 0.5, "w": 0.2, "range": 900.0})]})
	_add("dom_destroyer", "Dominator", 0, [], 0, [
		_b(0, 0, 1.75, 0.8, 0.0, {"rl": 3.0, "dmg": 3.0, "pen": 2.2, "spd": 0.8, "rec": 0.0})],
		{"spikes": "dom", "speed": 0.0})
	_add("dom_gunner", "Dominator", 0, [], 0, [
		_b(0, -0.24, 1.45, 0.2, 0.0, {"dmg": 0.6, "pen": 0.8, "rl": 0.45, "rec": 0.0}),
		_b(0, 0.24, 1.45, 0.2, 0.5, {"dmg": 0.6, "pen": 0.8, "rl": 0.45, "rec": 0.0}),
		_b(0, 0, 1.65, 0.2, 0.25, {"dmg": 0.6, "pen": 0.8, "rl": 0.45, "rec": 0.0}),
		_b(0, 0, 1.3, 0.62, 0.0, {"deco": true})], {"spikes": "dom", "speed": 0.0})
	_add("dom_trapper", "Dominator", 0, [], 0, [
		_trap(0, 1.3, 0.62, 0.0, {"rl": 1.6, "rec": 0.0, "pen": 1.6, "dmg": 1.4})], {"spikes": "dom", "speed": 0.0})
	var mother := []
	for i in 16:
		mother.append(_spawner(i * 22.5, 1.16, 0.12, "auto_drone" if i % 2 == 0 else "drone", i / 16.0))
	_add("mothership", "Mutterschiff", 0, [], 0, mother, {"drones": 40, "speed": 0.35})
	_add("closer", "Arena-Schließer", 0, [], 0, [_b(0, 0, 2.0, 0.84, 0.0, {"rl": 0.6, "dmg": 100.0,
		"pen": 100.0, "spd": 1.6})], {"speed": 2.4})


static func _ring(n: int, l: float, w: float, extra: Dictionary, alternate: bool) -> Array:
	var out := []
	for i in n:
		out.append(_b(360.0 * i / n, 0, l, w, (0.5 if alternate and i % 2 == 1 else 0.0), extra))
	return out


static func _twins(angles: Array, dmg: float) -> Array:
	var out := []
	for a: float in angles:
		out.append(_b(a, -0.5, 1.9, 0.64, 0.0, {"dmg": dmg, "pen": 0.9}))
		out.append(_b(a, 0.5, 1.9, 0.64, 0.5, {"dmg": dmg, "pen": 0.9}))
	return out


static func _gunner(phase: float) -> Array:
	var e := {"dmg": 0.5, "pen": 0.55, "rl": 0.6}
	return [_b(0, -0.6, 1.5, 0.38, phase + 0.5, e), _b(0, 0.6, 1.5, 0.38, phase + 0.75, e),
		_b(0, -0.3, 1.9, 0.38, phase, e), _b(0, 0.3, 1.9, 0.38, phase + 0.25, e)]


## Schub-Lauf nach hinten (Tri-Angle, Booster, Fighter): schwache Kugeln, starker Rückstoß nach vorn.
static func _thruster(a: float, l: float, d: float) -> Dictionary:
	return _b(a, 0, l, 0.84, d, {"rec": 3.2, "dmg": 0.2, "pen": 0.5, "life": 0.5})
