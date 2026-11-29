class_name WWBlocks
extends RefCounted
## Blockregister von Würfelwelt.
##
## WICHTIG: Block-IDs sind fest. Spielstände speichern die IDs je Zelle – eine ID wird nie neu
## vergeben oder umgedeutet. Neue Blöcke bekommen neue, bisher freie IDs. Unbekannte IDs (z. B. aus
## einer neueren Version nach einem Rollback) bleiben erhalten, werden mit „?“-Textur gezeichnet und
## lassen sich nicht abbauen.
##
## Die Eigenschaften liegen in Packed-Tabellen (Index = Block-ID), damit Generator, Licht und Mesher
## auch in Worker-Threads schnell und ohne Wörterbuch-Zugriffe lesen können.

const H := 128              ## Welthöhe (y = 0 … 127)
const SEA := 48             ## Meeresspiegel (oberste Wasserzelle y = 47)

const AIR := 0
const BEDROCK := 1
const STONE := 2
const COBBLE := 3
const DIRT := 4
const GRASS := 5
const SAND := 6
const GRAVEL := 7
const CLAY := 8
const SANDSTONE := 9
const SNOW := 10
const SNOW_GRASS := 11
const LOG_OAK := 12
const LOG_BIRCH := 13
const LOG_SPRUCE := 14
const LEAVES_OAK := 15
const LEAVES_BIRCH := 16
const LEAVES_SPRUCE := 17
const PLANKS_OAK := 18
const PLANKS_BIRCH := 19
const PLANKS_SPRUCE := 20
const COAL_ORE := 21
const IRON_ORE := 22
const GOLD_ORE := 23
const CRYSTAL_ORE := 24
const IRON_BLOCK := 25
const GOLD_BLOCK := 26
const CRYSTAL_BLOCK := 27
const COAL_BLOCK := 28
const GLASS := 29
const BRICKS := 30
const STONE_BRICKS := 31
const CRAFTING := 32
const FURNACE := 33         ## 33–36: Front nach Norden, Osten, Süden, Westen
const FURNACE_LIT := 37     ## 37–40
const CHEST := 41           ## 41–44
const HAY := 45
const FARMLAND := 46
const FARMLAND_WET := 47
const TORCH := 48           ## steht auf dem Boden
const TORCH_WALL := 49      ## 49–52: Stütze im Norden, Osten, Süden, Westen
const TALL_GRASS := 53
const FLOWER_RED := 54
const FLOWER_YELLOW := 55
const FLOWER_BLUE := 56
const SAPLING_OAK := 57
const SAPLING_BIRCH := 58
const SAPLING_SPRUCE := 59
const DEAD_BUSH := 60
const WHEAT := 61           ## 61–64: Stufe 0–3
const CARROT := 65          ## 65–68: Stufe 0–3
const WATER := 69           ## Quelle
const WATER_FLOW := 70      ## 70–76: fließend, Stufe 1–7 (7 = am schwächsten)
const WATER_FALL := 77      ## fallendes Wasser
const WOOL := 78            ## 78–84: weiß, grau, braun, schwarz, rot, gelb, blau

const COUNT := 85           ## erste freie ID

enum Render { NONE, CUBE, CUTOUT, CROSS, WATER, TORCH, CROP }
enum Tool { NONE, PICKAXE, AXE, SHOVEL, HOE, SHEARS }
enum Snd { STONE, WOOD, GRAVEL, SAND, GRASS, GLASS, WOOL, SNOW }

## Richtungen (Front/Stütze): 0 Norden (−z), 1 Osten (+x), 2 Süden (+z), 3 Westen (−x)
const DIR_X := [0, 1, 0, -1]
const DIR_Z := [-1, 0, 1, 0]

## Flächen: 0 oben (+y), 1 unten (−y), 2 Osten (+x), 3 Westen (−x), 4 Süden (+z), 5 Norden (−z)
const FACE_DIR := [Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

static var RENDER := PackedByteArray()
static var OCCLUDES := PackedByteArray()     ## voller, undurchsichtiger Würfel (verdeckt Nachbarflächen, wirft AO)
static var SOLID := PackedByteArray()        ## Kollision
static var LIGHT_COST := PackedByteArray()   ## 0 = sperrt Licht, 1 = wie Luft, 2 = Laub/Wasser (dämpft)
static var EMIT := PackedByteArray()         ## Eigenleuchten 0–15
static var CULL_SAME := PackedByteArray()    ## Flächen zwischen gleichartigen Blöcken weglassen (Glas, Laub)
static var REPLACEABLE := PackedByteArray()  ## Platzieren ersetzt diesen Block (Luft, Wasser, Grasbüschel)
static var DEFINED := PackedByteArray()
static var TOOL := PackedByteArray()
static var TIER := PackedInt32Array()        ## nötige Werkzeugstufe für Ertrag (−1 = keine)
static var HARDNESS := PackedFloat32Array()  ## −1 = unzerstörbar
static var SOUND := PackedByteArray()
static var TEX := PackedInt32Array()         ## Texturebene je Block und Fläche (ID × 6 + Fläche)
static var NAMES := PackedStringArray()
static var ITEM := PackedStringArray()       ## Gegenstand, der diesen Block setzt (für Kreativ-Auswahl)
static var _done := false


static func init() -> void:
	if _done:
		return
	var n := 256
	# Packed-Arrays sind Werttypen – jedes einzeln vergrößern (eine Schleife würde Kopien vergrößern)
	RENDER.resize(n)
	OCCLUDES.resize(n)
	SOLID.resize(n)
	LIGHT_COST.resize(n)
	EMIT.resize(n)
	CULL_SAME.resize(n)
	REPLACEABLE.resize(n)
	DEFINED.resize(n)
	TOOL.resize(n)
	SOUND.resize(n)
	TIER.resize(n)
	HARDNESS.resize(n)
	TEX.resize(n * 6)
	NAMES.resize(n)
	ITEM.resize(n)
	var unknown := WWTex.layer("unbekannt")
	for id in n:
		RENDER[id] = Render.CUBE
		OCCLUDES[id] = 1
		SOLID[id] = 1
		LIGHT_COST[id] = 0
		TIER[id] = -1
		HARDNESS[id] = -1.0
		NAMES[id] = "Unbekannter Block"
		ITEM[id] = ""
		for f in 6:
			TEX[id * 6 + f] = unknown

	_def(AIR, "", "Luft", Render.NONE, [], {"solid": false, "cost": 1, "replace": true})
	_def(BEDROCK, "grundgestein", "Grundgestein", Render.CUBE, ["grundgestein"], {"hard": -1.0, "snd": Snd.STONE})
	_def(STONE, "stein", "Stein", Render.CUBE, ["stein"], {"hard": 1.5, "tool": Tool.PICKAXE, "tier": 0})
	_def(COBBLE, "pflasterstein", "Pflasterstein", Render.CUBE, ["pflasterstein"], {"hard": 2.0, "tool": Tool.PICKAXE, "tier": 0})
	_def(DIRT, "erde", "Erde", Render.CUBE, ["erde"], {"hard": 0.5, "tool": Tool.SHOVEL, "snd": Snd.GRAVEL})
	_def(GRASS, "gras", "Grasblock", Render.CUBE, ["gras_oben", "erde", "gras_seite"], {"hard": 0.6, "tool": Tool.SHOVEL, "snd": Snd.GRASS})
	_def(SAND, "sand", "Sand", Render.CUBE, ["sand"], {"hard": 0.5, "tool": Tool.SHOVEL, "snd": Snd.SAND})
	_def(GRAVEL, "kies", "Kies", Render.CUBE, ["kies"], {"hard": 0.6, "tool": Tool.SHOVEL, "snd": Snd.GRAVEL})
	_def(CLAY, "tonblock", "Tonblock", Render.CUBE, ["ton"], {"hard": 0.6, "tool": Tool.SHOVEL, "snd": Snd.GRAVEL})
	_def(SANDSTONE, "sandstein", "Sandstein", Render.CUBE, ["sandstein_oben", "sandstein_oben", "sandstein_seite"], {"hard": 0.8, "tool": Tool.PICKAXE, "tier": 0})
	_def(SNOW, "schnee", "Schneeblock", Render.CUBE, ["schnee"], {"hard": 0.2, "tool": Tool.SHOVEL, "snd": Snd.SNOW})
	_def(SNOW_GRASS, "schneegras", "Verschneites Gras", Render.CUBE, ["schnee", "erde", "schneegras_seite"], {"hard": 0.6, "tool": Tool.SHOVEL, "snd": Snd.SNOW})
	_def(LOG_OAK, "eichenstamm", "Eichenstamm", Render.CUBE, ["eiche_ringe", "eiche_ringe", "eiche_rinde"], {"hard": 2.0, "tool": Tool.AXE, "snd": Snd.WOOD})
	_def(LOG_BIRCH, "birkenstamm", "Birkenstamm", Render.CUBE, ["birke_ringe", "birke_ringe", "birke_rinde"], {"hard": 2.0, "tool": Tool.AXE, "snd": Snd.WOOD})
	_def(LOG_SPRUCE, "tannenstamm", "Tannenstamm", Render.CUBE, ["tanne_ringe", "tanne_ringe", "tanne_rinde"], {"hard": 2.0, "tool": Tool.AXE, "snd": Snd.WOOD})
	var leaf := {"hard": 0.2, "tool": Tool.SHEARS, "snd": Snd.GRASS, "cost": 2, "occl": false, "cull_same": true}
	_def(LEAVES_OAK, "eichenlaub", "Eichenlaub", Render.CUTOUT, ["eiche_laub"], leaf)
	_def(LEAVES_BIRCH, "birkenlaub", "Birkenlaub", Render.CUTOUT, ["birke_laub"], leaf)
	_def(LEAVES_SPRUCE, "tannennadeln", "Tannennadeln", Render.CUTOUT, ["tanne_nadeln"], leaf)
	_def(PLANKS_OAK, "eichenbretter", "Eichenbretter", Render.CUBE, ["eiche_bretter"], {"hard": 2.0, "tool": Tool.AXE, "snd": Snd.WOOD})
	_def(PLANKS_BIRCH, "birkenbretter", "Birkenbretter", Render.CUBE, ["birke_bretter"], {"hard": 2.0, "tool": Tool.AXE, "snd": Snd.WOOD})
	_def(PLANKS_SPRUCE, "tannenbretter", "Tannenbretter", Render.CUBE, ["tanne_bretter"], {"hard": 2.0, "tool": Tool.AXE, "snd": Snd.WOOD})
	_def(COAL_ORE, "kohleerz", "Kohleerz", Render.CUBE, ["kohleerz"], {"hard": 3.0, "tool": Tool.PICKAXE, "tier": 0})
	_def(IRON_ORE, "eisenerz", "Eisenerz", Render.CUBE, ["eisenerz"], {"hard": 3.0, "tool": Tool.PICKAXE, "tier": 1})
	_def(GOLD_ORE, "golderz", "Golderz", Render.CUBE, ["golderz"], {"hard": 3.0, "tool": Tool.PICKAXE, "tier": 2})
	_def(CRYSTAL_ORE, "kristallerz", "Kristallerz", Render.CUBE, ["kristallerz"], {"hard": 3.0, "tool": Tool.PICKAXE, "tier": 2})
	_def(IRON_BLOCK, "eisenblock", "Eisenblock", Render.CUBE, ["eisenblock"], {"hard": 5.0, "tool": Tool.PICKAXE, "tier": 1})
	_def(GOLD_BLOCK, "goldblock", "Goldblock", Render.CUBE, ["goldblock"], {"hard": 3.0, "tool": Tool.PICKAXE, "tier": 2})
	_def(CRYSTAL_BLOCK, "kristallblock", "Kristallblock", Render.CUBE, ["kristallblock"], {"hard": 5.0, "tool": Tool.PICKAXE, "tier": 2, "snd": Snd.GLASS})
	_def(COAL_BLOCK, "kohleblock", "Kohleblock", Render.CUBE, ["kohleblock"], {"hard": 5.0, "tool": Tool.PICKAXE, "tier": 0})
	_def(GLASS, "glas", "Glas", Render.CUTOUT, ["glas"], {"hard": 0.3, "snd": Snd.GLASS, "cost": 1, "occl": false, "cull_same": true})
	_def(BRICKS, "ziegelblock", "Ziegelblock", Render.CUBE, ["ziegel"], {"hard": 2.0, "tool": Tool.PICKAXE, "tier": 0})
	_def(STONE_BRICKS, "steinziegel", "Steinziegel", Render.CUBE, ["steinziegel"], {"hard": 1.5, "tool": Tool.PICKAXE, "tier": 0})
	_def(CRAFTING, "werkbank", "Werkbank", Render.CUBE, ["werkbank_oben", "eiche_bretter", "werkbank_seite", "werkbank_seite", "werkbank_vorne", "werkbank_vorne"], {"hard": 2.5, "tool": Tool.AXE, "snd": Snd.WOOD})
	for d in 4:
		_def(FURNACE + d, "ofen", "Ofen", Render.CUBE, _faced(d, "ofen_vorne", "ofen_seite", "ofen_oben"), {"hard": 3.5, "tool": Tool.PICKAXE, "tier": 0})
		_def(FURNACE_LIT + d, "ofen", "Ofen", Render.CUBE, _faced(d, "ofen_vorne_an", "ofen_seite", "ofen_oben"), {"hard": 3.5, "tool": Tool.PICKAXE, "tier": 0, "emit": 13})
		_def(CHEST + d, "truhe", "Truhe", Render.CUBE, _faced(d, "truhe_vorne", "truhe_seite", "truhe_oben"), {"hard": 2.5, "tool": Tool.AXE, "snd": Snd.WOOD})
	_def(HAY, "heuballen", "Heuballen", Render.CUBE, ["heu_oben", "heu_oben", "heu_seite"], {"hard": 0.5, "tool": Tool.HOE, "snd": Snd.GRASS})
	_def(FARMLAND, "", "Ackerboden", Render.CUBE, ["acker_trocken", "erde", "erde"], {"hard": 0.6, "tool": Tool.SHOVEL, "snd": Snd.GRAVEL})
	_def(FARMLAND_WET, "", "Ackerboden", Render.CUBE, ["acker_feucht", "erde", "erde"], {"hard": 0.6, "tool": Tool.SHOVEL, "snd": Snd.GRAVEL})
	var torch := {"hard": 0.0, "snd": Snd.WOOD, "solid": false, "cost": 1, "occl": false, "emit": 14}
	_def(TORCH, "fackel", "Fackel", Render.TORCH, ["fackel"], torch)
	for d in 4:
		_def(TORCH_WALL + d, "fackel", "Fackel", Render.TORCH, ["fackel"], torch)
	var plant := {"hard": 0.0, "snd": Snd.GRASS, "solid": false, "cost": 1, "occl": false}
	var grass_plant := plant.duplicate()
	grass_plant["replace"] = true
	_def(TALL_GRASS, "grasbueschel", "Grasbüschel", Render.CROSS, ["grasbueschel"], grass_plant)
	_def(FLOWER_RED, "mohn", "Mohn", Render.CROSS, ["mohn"], plant)
	_def(FLOWER_YELLOW, "loewenzahn", "Löwenzahn", Render.CROSS, ["loewenzahn"], plant)
	_def(FLOWER_BLUE, "kornblume", "Kornblume", Render.CROSS, ["kornblume"], plant)
	_def(SAPLING_OAK, "eichensetzling", "Eichensetzling", Render.CROSS, ["eiche_setzling"], plant)
	_def(SAPLING_BIRCH, "birkensetzling", "Birkensetzling", Render.CROSS, ["birke_setzling"], plant)
	_def(SAPLING_SPRUCE, "tannensetzling", "Tannensetzling", Render.CROSS, ["tanne_setzling"], plant)
	_def(DEAD_BUSH, "trockenbusch", "Trockenbusch", Render.CROSS, ["trockenbusch"], grass_plant)
	for s in 4:
		_def(WHEAT + s, "", "Weizen", Render.CROP, ["weizen_%d" % s], plant)
		_def(CARROT + s, "", "Karotten", Render.CROP, ["karotte_%d" % s], plant)
	var water := {"hard": -1.0, "solid": false, "cost": 2, "occl": false, "replace": true, "cull_same": true}
	_def(WATER, "", "Wasser", Render.WATER, ["wasser"], water)
	for l in 7:
		_def(WATER_FLOW + l, "", "Wasser", Render.WATER, ["wasser"], water)
	_def(WATER_FALL, "", "Wasser", Render.WATER, ["wasser"], water)
	var wool := ["weiss", "grau", "braun", "schwarz", "rot", "gelb", "blau"]
	var wool_names := ["Weiße Wolle", "Graue Wolle", "Braune Wolle", "Schwarze Wolle", "Rote Wolle", "Gelbe Wolle", "Blaue Wolle"]
	for i in wool.size():
		_def(WOOL + i, "wolle_" + wool[i], wool_names[i], Render.CUBE, ["wolle_" + wool[i]], {"hard": 0.8, "tool": Tool.SHEARS, "snd": Snd.WOOL})
	_done = true


## Flächentexturen für Blöcke mit Front (Ofen, Truhe): Front in Richtung d, oben/unten gleich.
static func _faced(d: int, front: String, side: String, top: String) -> Array:
	# Flächenreihenfolge: oben, unten, Osten, Westen, Süden, Norden
	var t := [top, top, side, side, side, side]
	var face_of_dir := [5, 2, 4, 3]  # Norden → Fläche 5, Osten → 2, Süden → 4, Westen → 3
	t[face_of_dir[d]] = front
	return t


## Legt einen Block fest. tex: 1 Name (alle Flächen), 3 Namen (oben, unten, Seiten) oder 6 Namen.
static func _def(id: int, item: String, name: String, render: int, tex: Array, o: Dictionary) -> void:
	DEFINED[id] = 1
	NAMES[id] = name
	ITEM[id] = item
	RENDER[id] = render
	var solid: bool = o.get("solid", true)
	SOLID[id] = 1 if solid else 0
	var occl: bool = o.get("occl", render == Render.CUBE)
	OCCLUDES[id] = 1 if occl else 0
	LIGHT_COST[id] = int(o.get("cost", 0 if occl else 1))
	EMIT[id] = int(o.get("emit", 0))
	CULL_SAME[id] = 1 if o.get("cull_same", false) else 0
	REPLACEABLE[id] = 1 if o.get("replace", false) else 0
	TOOL[id] = int(o.get("tool", Tool.NONE))
	TIER[id] = int(o.get("tier", -1))
	HARDNESS[id] = float(o.get("hard", 1.0))
	SOUND[id] = int(o.get("snd", Snd.STONE))
	var names: Array = []
	match tex.size():
		0:
			return
		1:
			names = [tex[0], tex[0], tex[0], tex[0], tex[0], tex[0]]
		3:
			names = [tex[0], tex[1], tex[2], tex[2], tex[2], tex[2]]
		_:
			names = tex
	for f in 6:
		TEX[id * 6 + f] = WWTex.layer(str(names[f]))


# --- Abfragen ------------------------------------------------------------------------------

static func is_water(b: int) -> bool:
	return b >= WATER and b <= WATER_FALL


## Wasserstufe: 0 = Quelle, 1–7 fließend, 8 = fallend; −1 = kein Wasser.
static func water_level(b: int) -> int:
	if b == WATER:
		return 0
	if b >= WATER_FLOW and b < WATER_FLOW + 7:
		return b - WATER_FLOW + 1
	if b == WATER_FALL:
		return 8
	return -1


static func is_furnace(b: int) -> bool:
	return b >= FURNACE and b < FURNACE_LIT + 4


static func is_chest(b: int) -> bool:
	return b >= CHEST and b < CHEST + 4


static func is_torch(b: int) -> bool:
	return b >= TORCH and b < TORCH_WALL + 4


static func is_crop(b: int) -> bool:
	return b >= WHEAT and b < CARROT + 4


static func crop_stage(b: int) -> int:
	return (b - WHEAT) % 4


static func is_sapling(b: int) -> bool:
	return b >= SAPLING_OAK and b <= SAPLING_SPRUCE


static func is_leaves(b: int) -> bool:
	return b >= LEAVES_OAK and b <= LEAVES_SPRUCE


static func is_log(b: int) -> bool:
	return b >= LOG_OAK and b <= LOG_SPRUCE


static func is_farmland(b: int) -> bool:
	return b == FARMLAND or b == FARMLAND_WET


## Pflanzen, die auf Gras/Erde stehen müssen (fallen sonst ab).
static func needs_soil(b: int) -> bool:
	return b == TALL_GRASS or (b >= FLOWER_RED and b <= SAPLING_SPRUCE)


static func is_soil(b: int) -> bool:
	return b == GRASS or b == DIRT or b == SNOW_GRASS or b == FARMLAND or b == FARMLAND_WET


## Richtung der Front (Ofen/Truhe), −1 wenn ohne Front.
static func facing(b: int) -> int:
	if b >= FURNACE and b < FURNACE + 4:
		return b - FURNACE
	if b >= FURNACE_LIT and b < FURNACE_LIT + 4:
		return b - FURNACE_LIT
	if b >= CHEST and b < CHEST + 4:
		return b - CHEST
	return -1


static func breakable(b: int, creative: bool) -> bool:
	if DEFINED[b] == 0 or b == AIR or is_water(b):
		return false
	return creative or HARDNESS[b] >= 0.0


## Kann der Spieler den Block anvisieren? (Luft und Wasser nicht)
static func selectable(b: int) -> bool:
	return b != AIR and not is_water(b)
