class_name ATDefs
extends RefCounted
## Athena – feste Daten: Maße, Zauber, Gegenstände, Gegnerwerte, Kachelregeln.
## Alle Längen in Spielpixeln (eine Kachel = 16 px). Dargestellt wird mit Faktor 4 (1280 × 800).

const DT := 1.0 / 90.0
const TILE := 16
const COLS := 20
const ROWS := 11
const ROOM_W := COLS * TILE          # 320
const ROOM_H := ROWS * TILE          # 176
const SCALE := 4.0
const HUD_H := 24                    # Spielpixel über dem Raum (96 Bildschirmpixel)

# --- Spieler ---------------------------------------------------------------------------------
const P_SPEED := 84.0
const P_BOX := Vector2(10, 8)        # Fußkiste, Mitte = Position
const P_HURT_INV := 0.9
const P_KNOCK := 150.0
const START_HP := 12                 # in Viertelherzen (3 Herzen)
const MAX_HP_CAP := 40               # 10 Herzen
const MANA_MAX := 16
const MANA_REGEN := 2.0              # Sekunden je Manapunkt
const ARROWS_MAX := 30
const KIESEL_MAX := 999

const SWORD_TIME := 0.24
const SWORD_DMG := 2
const BOW_TIME := 0.28
const ARROW_SPEED := 250.0
const ARROW_DMG := 3
const STONE_SPEED := 170.0
const STONE_RANGE := 76.0
const STONE_DMG := 1
const CAST_TIME := 0.22
const SKIN_TIME := 8.0
const QUAKE_RADIUS := 50.0
const QUAKE_DMG := 3

# --- Zauber ----------------------------------------------------------------------------------
enum Spell { STONE, BLOCK, SKIN, QUAKE }
const SPELL_KEYS := ["steingeschoss", "steinblock", "steinhaut", "beben"]
const SPELL_NAMES := ["Steingeschoss", "Steinblock", "Steinhaut", "Beben"]
const SPELL_COST := [1, 4, 6, 8]

# --- Gegenstände (Schlüssel im Spielstand) ---------------------------------------------------
const ITEM_NAMES := {
	"schwert": "Sternenklinge",
	"bogen": "Bogen der Alten",
	"steingeschoss": "Steingeschoss",
	"steinblock": "Steinblock",
	"steinhaut": "Steinhaut",
	"beben": "Beben",
	"kern": "Schlüsselkern",
	"herzcontainer": "Herzcontainer",
	"herzteil": "Herzteil",
	"trank": "Heiltrank",
	"schluessel": "kleiner Schlüssel",
	"grosser_schluessel": "großer Schlüssel",
	"pfeile": "10 Pfeile",
	"kiesel20": "20 Kiesel",
	"kiesel50": "50 Kiesel",
}

# --- Gegner ----------------------------------------------------------------------------------
## hp: Treffer in Schadenspunkten · dmg: Viertelherzen · speed: px/s · fly: über Gruben/Strom
const ENEMY := {
	"schleim":  {"hp": 2, "dmg": 2, "speed": 34.0, "box": Vector2(12, 10), "fly": false, "name": "Moosschleim"},
	"kaefer":   {"hp": 3, "dmg": 2, "speed": 42.0, "box": Vector2(12, 12), "fly": false, "name": "Dornkäfer"},
	"spross":   {"hp": 3, "dmg": 2, "speed": 0.0, "box": Vector2(12, 12), "fly": false, "name": "Wurzelspross"},
	"flatterer":{"hp": 1, "dmg": 2, "speed": 60.0, "box": Vector2(10, 8), "fly": true, "name": "Höhlenflatterer"},
	"drohne":   {"hp": 2, "dmg": 2, "speed": 40.0, "box": Vector2(12, 10), "fly": true, "name": "Rostdrohne"},
	"waechter": {"hp": 6, "dmg": 4, "speed": 30.0, "box": Vector2(12, 12), "fly": false, "name": "Rostwächter"},
	"koloss":   {"hp": 12, "dmg": 4, "speed": 26.0, "box": Vector2(36, 28), "fly": false, "name": "Mooskoloss"},
	"ares":     {"hp": 18, "dmg": 4, "speed": 0.0, "box": Vector2(44, 34), "fly": true, "name": "ARES"},
	"orb":      {"hp": 1, "dmg": 3, "speed": 0.0, "box": Vector2(10, 10), "fly": true, "name": "Schildknoten"},
}

# --- Kacheln ---------------------------------------------------------------------------------
## Zeichen im Raumplan → Bedeutung. „solid“: Spieler und Gegner kommen nicht durch.
## Einige hängen vom Zustand ab (Tore, Brücken, Gebüsch, Türen) – siehe ATGame.is_solid().
const SOLID := "#T~SRHWDF|LEYrwACtpkBG%\"o*vbOZ^IUNQ"
const WALKABLE_ALWAYS := ".,;_:=MXP"
## Zeichen, die je nach Zustand begehbar sind
const STATEFUL := "\"pkBG%bOo"
const KNOWN := ".,;_:=MXP#T~SRHWDF|LEYrwACtpkBG%\"o*vbOZ^IUNQ"


static func tile_at(map: Array, x: int, y: int) -> String:
	if y < 0 or y >= map.size() or x < 0 or x >= COLS:
		return "#"
	var row: String = map[y]
	return row[x]


static func spell_cost(s: int) -> int:
	return SPELL_COST[s]


static func item_name(id: String) -> String:
	return ITEM_NAMES.get(id, id)
