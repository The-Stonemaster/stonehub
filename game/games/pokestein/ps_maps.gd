class_name PSMaps
extends RefCounted
## Karten von Felsmark. Jede Karte: name, kind ("town", "route", "cave", "site", "inside"), tileset, music, bg
## (Kampfhintergrund), rows (ein Zeichen je Feld, siehe PSMap.TERRAIN), legend (Zeichen → Objekt), edges
## (Übergang am Rand: Richtung → [Karte, Versatz]), enc (Begegnungen: Art → [[Wesen, min, max, Gewicht, Zeit]]),
## rate (Begegnungsrate je Art), floor (Boden unter Objekten), dark (finster), ground/wall (Kachelsatz ändern).
##
## Objekte: npc (Figur, id, name, dir, move, talk, trainer, sight, show, hide) · item (+ n, hidden) · sign ·
## warp ([Karte, x, y, Blick] oder "zurueck"; look) · b (Gebäude; to, inst) · trigger (Skript; once, cond) ·
## deco (Bild; fw/fh Grundfläche, flat, dx/dy, talk) · heal · pc · counter · altar · glyph · kschalter · sperre ·
## light (Lichtschein nachts) · anim (Bilder) · dug_hole

const M1 = preload("res://games/pokestein/ps_maps_world.gd")
const M2 = preload("res://games/pokestein/ps_maps_dungeons.gd")

const INSIDE := {
	"spieler_zimmer": {"name": "Dein Zimmer", "kind": "inside", "tileset": "innen", "music": "ort", "floor": "w",
		"enter": [{"cond": "!intro_done", "script": "intro"}],
		"rows": [
			"#########",
			"###W#####",
			"#wKwwwY2#",
			"#Bwwwwww#",
			"#wwwUwww#",
			"#wwwwwww#",
			"#wwwwwww#",
			"#########"],
		"legend": {
			"W": {"deco": "i:fenster", "flat": true, "u": "#"},
			"K": {"deco": "i:tisch", "fw": 2, "fh": 1, "talk": "Auf dem Schreibtisch liegt dein Feldbuch. Darin steht in deiner Schrift: „Heute fängt alles an!“"},
			"Y": {"deco": "i:pflanze"},
			"B": {"deco": "i:bett", "fw": 1, "fh": 2, "talk": "Dein Bett. Für ein Nickerchen ist jetzt keine Zeit!"},
			"U": {"deco": "i:teppich", "flat": true, "u": "w"},
			"2": {"warp": ["spieler_haus", 9, 3, "s"], "look": "treppe_runter"},
		}},
	"spieler_haus": {"name": "Dein Zuhause", "kind": "inside", "tileset": "innen", "music": "ort", "floor": "w",
		"rows": [
			"###########",
			"##W###W####",
			"#hQwwwwwY2#",
			"#wwwwwwwww#",
			"#wwwKwwAww#",
			"#wwwwwwwww#",
			"#wwwwwwwww#",
			"#####1#####"],
		"legend": {
			"W": {"deco": "i:fenster", "flat": true, "u": "#"},
			"h": {"deco": "i:herd", "talk": "Es duftet nach Bratkartoffeln."},
			"Q": {"deco": "i:regal", "talk": "Bücher über Steine. Viele Bücher über Steine."},
			"Y": {"deco": "i:pflanze"},
			"K": {"deco": "i:tisch", "fw": 2, "fh": 1},
			"A": {"npc": "mama", "id": "mama", "name": "Mama", "dir": "w", "talk": "mama"},
			"2": {"warp": ["spieler_zimmer", 7, 3, "s"], "look": "treppe_hoch"},
			"1": {"warp": ["kieselbach", 4, 9, "s"], "u": "w"},
		}},
	"innen_labor": {"name": "Forschungsstation", "kind": "inside", "tileset": "innen", "ground": "stein", "music": "labor", "floor": "q",
		"rows": [
			"##############",
			"##############",
			"#QQwGwwUwwwQQ#",
			"#qqqqqqqqqqqq#",
			"#qqqqqqqqKqqq#",
			"#qqqqqqAqqqqq#",
			"#qqBqqqqqqqqq#",
			"#qqqqqqqqqqqq#",
			"#Yqqqqqqrqqqq#",
			"#######1######"],
		"legend": {
			"Q": {"deco": "i:regal", "talk": "Fachbücher: „Die Steinzeit in Felsmark“, „Ritzungen und ihre Deutung“, „Wesen und Mensch“."},
			"G": {"deco": "i:maschine", "fw": 2, "fh": 1, "talk": "Ein Gerät, das Gesteinsproben untersucht. Es piept zufrieden."},
			"U": {"deco": "i:urstein", "talk": "urstein"},
			"K": {"deco": "i:tisch", "fw": 2, "fh": 1, "talk": "starter_tisch"},
			"A": {"npc": "prof", "id": "prof", "name": "Prof. Feldspat", "dir": "s", "talk": "prof"},
			"B": {"npc": "lehrling", "id": "lehrling", "name": "Assistent Jonas", "dir": "e", "move": "look", "talk": "lehrling"},
			"Y": {"deco": "i:pflanze"},
			"r": {"npc": "rivale", "id": "rivale_labor", "name": "{rivale}", "dir": "n", "show": "got_starter&!rivale_1_weg", "u": "q"},
			"1": {"warp": ["kieselbach", 19, 7, "s"], "u": "q"},
		}},
	"innen_haus": {"name": "Haus", "kind": "inside", "tileset": "innen", "music": "ort", "floor": "w",
		"rows": [
			"##########",
			"###W##W###",
			"#QwwwwwYw#",
			"#wwwwwwwB#",
			"#wwwKwwww#",
			"#wwwwwwww#",
			"#wwwwwwww#",
			"#####1####"],
		"legend": {
			"W": {"deco": "i:fenster", "flat": true, "u": "#"},
			"Q": {"deco": "i:regal"},
			"Y": {"deco": "i:pflanze"},
			"B": {"deco": "i:bett", "fw": 1, "fh": 2},
			"K": {"deco": "i:tisch", "fw": 2, "fh": 1},
			"1": {"warp": "zurueck", "u": "w"},
		}},
	"innen_rasthaus": {"name": "Rasthaus", "kind": "inside", "tileset": "innen", "ground": "stein", "music": "rast", "floor": "q",
		"rows": [
			"#############",
			"#############",
			"#YqqqqqqqqpY#",
			"#qqqqqqqqqqq#",
			"#qqqqhqAqqqq#",
			"#qqqqqqqqqqq#",
			"#qjqqqqqqqjq#",
			"#qqqqqqqqqqq#",
			"######1######"],
		"legend": {
			"Y": {"deco": "i:pflanze"},
			"p": {"deco": "i:terminal", "pc": true},
			"h": {"heal": true, "anim": ["quelle:0", "quelle:1"], "fw": 2, "fh": 1, "dy": 4},
			"A": {"npc": "quellhueterin", "id": "huueterin", "name": "Quellhüterin", "dir": "s", "talk": "quelle"},
			"j": {"deco": "i:bank", "fw": 2, "fh": 1},
			"1": {"warp": "zurueck", "u": "q"},
		}},
	"innen_museum": {"name": "Museum Muschelhafen", "kind": "inside", "tileset": "innen", "ground": "stein", "music": "ort", "floor": "q",
		"rows": [
			"#############",
			"#############",
			"#VqqFqqqGGqV#",
			"#qqqqqqqqqqq#",
			"#VqqqqqqqAqV#",
			"#qqqqqqqqqqq#",
			"#qqSqqqqqTqq#",
			"#Yqqqqqqqqqq#",
			"#qqqqqqqqqqY#",
			"######1######"],
		"legend": {
			"V": {"deco": "i:vitrine", "talk": "Eine Vitrine mit Faustkeilen und Pfeilspitzen aus Feuerstein. „Fundort: Kieselbach“."},
			"F": {"deco": "i:fossil", "talk": "Das Skelett eines riesigen Wesens. Auf dem Schild steht: „Urzeit – Art unbekannt“."},
			"G": {"deco": "i:maschine", "fw": 2, "fh": 1, "talk": [["fossil"]]},
			"S": {"deco": "i:sockel", "talk": "Ein Sockel mit einer Nachbildung des Ursteins. Daneben ein Zettel: „Original in der Forschungsstation Kieselbach“."},
			"T": {"deco": "i:sockel", "talk": "Ein leerer Sockel. Ein Schild verspricht: „Bald: die Tafel der Ura“."},
			"Y": {"deco": "i:pflanze"},
			"A": {"npc": "direktor", "id": "marn", "name": "Direktorin Marn", "dir": "s", "talk": "marn"},
			"1": {"warp": ["muschelhafen", 10, 6, "s"], "u": "q"},
		}},
	"innen_laden": {"name": "Laden", "kind": "inside", "tileset": "innen", "ground": "stein", "music": "laden", "floor": "q",
		"rows": [
			"##########",
			"##########",
			"#QqqAqqQQ#",
			"#qqcccqqq#",
			"#qqqqqqqq#",
			"#qqqqqqqY#",
			"#qqqqqqqq#",
			"#####1####"],
		"legend": {
			"Q": {"deco": "i:regal", "talk": "Regale voller Fangsteine, Kräuter und Salben."},
			"Y": {"deco": "i:pflanze"},
			"c": {"deco": "i:theke", "counter": true, "fw": 1, "fh": 1, "dx": -16},
			"A": {"npc": "haendler", "id": "haendler", "name": "Händler", "dir": "s", "talk": "laden"},
			"1": {"warp": "zurueck", "u": "q"},
		}},
}


static func get_map(id: String) -> Dictionary:
	if INSIDE.has(id):
		return INSIDE[id]
	if M1.MAPS.has(id):
		return M1.MAPS[id]
	if M2.MAPS.has(id):
		return M2.MAPS[id]
	push_warning("PSMaps: Karte fehlt: " + id)
	return INSIDE["spieler_zimmer"]


static func has_map(id: String) -> bool:
	return INSIDE.has(id) or M1.MAPS.has(id) or M2.MAPS.has(id)


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in [INSIDE, M1.MAPS, M2.MAPS]:
		for k: String in d:
			out.append(k)
	return out
