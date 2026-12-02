class_name JPDefs
extends RefCounted
## Jumpocalypse – Daten und Zahlen: Welt, Bewegung, Figuren, Zonen, Plattformen, Gegner, Gegenstände, Ereignisse.
## Einheiten: Welt-Pixel (1 Kachel = 16 px = 1 m Höhe), Sekunden. y wächst nach unten, die Straße liegt bei y = 0.

const TILE := 16
const COLS := 26                         ## Weltbreite in Kacheln (je 2 Spalten links und rechts = Hausfassaden)
const WORLD_W := COLS * TILE             ## 416 px
const PLAY_L := 2 * TILE                 ## linke Innenkante der Fassade
const PLAY_R := WORLD_W - 2 * TILE       ## rechte Innenkante der Fassade (Spielfeld 22 Kacheln = 352 px)
const ZOOM := 3.0                        ## 1280 × 800 → ca. 427 × 267 Welt-Pixel
const VIEW_W := 1280.0 / ZOOM
const VIEW_H := 800.0 / ZOOM
const PLAYER_SCREEN := 0.62              ## Figur sitzt bei 62 % der Bildhöhe (mehr Blick nach oben)
const DT := 1.0 / 90.0

# --- Bewegung (Grundwerte, Figuren ändern sie per Faktor) ---------------------------------
const WALK := 95.0
const RUN := 155.0
const ACC_GROUND := 620.0
const ACC_AIR := 420.0
const DECEL := 760.0
const SKID := 1300.0                     ## Gegenlenken am Boden bremst stärker (Rutschen)
const JUMP_V := 330.0
const JUMP_RUN_BONUS := 0.22             ## Absprung schneller → höher (× waagerechtes Tempo)
const GRAV_HOLD := 880.0                 ## steigend mit gehaltener Sprungtaste
const GRAV := 1650.0                     ## sonst (kurzer Hüpfer bei frühem Loslassen)
const MAX_FALL := 400.0
const COYOTE := 0.08
const JUMP_BUFFER := 0.12
const DROP_TIME := 0.25                  ## nach Runter + A so lange durch Plattformen fallen
const STOMP_BOUNCE := 300.0
const STOMP_BOUNCE_HOLD := 400.0
const HURT_INVULN := 1.4
const RESPAWN_INVULN := 2.0
const HURT_KNOCK := Vector2(130.0, -200.0)
const SPRING_V := 560.0                  ## Matratze
const HALF_W := 5.0
const HEIGHT := 14.0

# --- Nebel -----------------------------------------------------------------------------------
const FOG_START_Y := 120.0               ## Startlage unter der Straße
const FOG_DELAY := 6.0                   ## so lange ruht er nach dem Start
const FOG_SPEED := 10.0                  ## px/s am Boden …
const FOG_SPEED_PER_M := 0.015           ## … plus je erreichtem Meter (gedeckelt bei FOG_MAX_M)
const FOG_MAX_M := 1500.0
const FOG_BAND := 40.0                   ## höchstens so weit unter dem unteren Bildrand
const FOG_TICK := 1.2                    ## Schaden im Nebel alle … s
const FOG_RESPAWN_GAP := 56.0            ## Abstand Rettungsplattform – Nebel

# --- Punkte ----------------------------------------------------------------------------------
const PTS_PER_M := 10
const PTS_CAP := 25
const PTS_MUTANT := 100
const PTS_CROW := 150
const PTS_FULL_CAN := 200
const PTS_MILESTONE := 500               ## alle 100 m

# --- Figuren ---------------------------------------------------------------------------------
## unlock: nötige Bestmarke in Metern · hearts: Herzen · run/jump/air: Faktoren · gust: Wirkung von Böen
## Besonderheiten: double (Doppelsprung), small (kleinere Figur), botanist (Dornen harmlos, Ranken bleiben,
## Nebel wirkt verzögert), hover (Gleiten mit gehaltenem A), magnet (Kronkorken-Magnet)
const CHARACTERS := [
	{"id": "kim", "name": "Kim", "title": "Läuferin", "unlock": 0, "hearts": 3, "run": 1.0, "jump": 1.0, "air": 1.0, "gust": 1.0,
		"text": "Ausgewogen. Kennt jede Feuerleiter der Stadt."},
	{"id": "rocco", "name": "Rocco", "title": "Schrottsammler", "unlock": 150, "hearts": 4, "run": 0.9, "jump": 0.96, "air": 0.9, "gust": 0.5,
		"text": "4 Herzen, etwas langsamer. Böen schieben ihn nur halb so stark."},
	{"id": "mila", "name": "Mila", "title": "Parkour", "unlock": 300, "hearts": 2, "run": 1.12, "jump": 1.07, "air": 1.3, "gust": 1.0,
		"text": "Nur 2 Herzen, dafür schneller, höher und wendiger in der Luft."},
	{"id": "bruno", "name": "Bruno", "title": "Streuner", "unlock": 500, "hearts": 3, "run": 1.05, "jump": 0.95, "air": 1.1, "gust": 1.0,
		"double": true, "small": true, "text": "Kleiner Hund mit Doppelsprung. Schwerer zu treffen."},
	{"id": "ada", "name": "Ada", "title": "Botanikerin", "unlock": 750, "hearts": 3, "run": 1.0, "jump": 1.0, "air": 1.0, "gust": 1.0,
		"botanist": true, "text": "Dornen tun ihr nichts, Ranken bleiben unter ihr stehen, Nebel wirkt erst nach 1,5 s."},
	{"id": "r7", "name": "R-7", "title": "Wartungsroboter", "unlock": 1000, "hearts": 3, "run": 1.0, "jump": 1.0, "air": 1.0, "gust": 0.8,
		"hover": true, "magnet": true, "text": "Gleitet mit gehaltenem A, zieht Kronkorken an."},
]
const HOVER_FALL := 55.0
const HOVER_TIME := 1.6
const MAGNET_R := 52.0
const BOTANIST_FOG_DELAY := 1.5

# --- Zonen -----------------------------------------------------------------------------------
## from: ab Meter · sky: Himmel oben/unten · haze: Dunst für ferne Türme · tint: Tönung der Fassade
## Tageszeit wandert mit der Höhe: unten sonniger Tag (Vorlage Leon), dann Nachmittag, Sonnenuntergang, Nacht.
const ZONES := [
	{"from": 0, "name": "Straßenschlucht", "sky_top": Color8(28, 116, 232), "sky_bottom": Color8(150, 214, 252), "haze": Color8(176, 214, 244), "tint": Color8(255, 255, 255)},
	{"from": 120, "name": "Bürotürme", "sky_top": Color8(22, 104, 228), "sky_bottom": Color8(136, 206, 252), "haze": Color8(166, 208, 244), "tint": Color8(255, 254, 250)},
	{"from": 300, "name": "Kranwald", "sky_top": Color8(40, 110, 214), "sky_bottom": Color8(248, 222, 176), "haze": Color8(226, 214, 200), "tint": Color8(255, 244, 226)},
	{"from": 500, "name": "Wolkengrenze", "sky_top": Color8(64, 72, 170), "sky_bottom": Color8(255, 160, 116), "haze": Color8(236, 164, 150), "tint": Color8(255, 218, 196)},
	{"from": 750, "name": "Sturmspitzen", "sky_top": Color8(24, 36, 92), "sky_bottom": Color8(92, 112, 168), "haze": Color8(96, 116, 160), "tint": Color8(178, 192, 228)},
	{"from": 1000, "name": "Über den Wolken", "sky_top": Color8(8, 14, 52), "sky_bottom": Color8(42, 66, 140), "haze": Color8(56, 78, 140), "tint": Color8(164, 180, 232)},
]

# --- Plattformen ------------------------------------------------------------------------------
enum Plat { GROUND, STEEL, BALCONY, CRUMBLE, SCAFFOLD, HOOK, LIFT, VINE, RESCUE }
const PLAT_NAMES := ["Straße", "Stahlträger", "Balkon", "Bröckelbalkon", "Rostgerüst", "Kranhaken", "Lastenkorb", "Rankenbrücke", "Rettungsbrett"]
const CRUMBLE_DELAY := 0.45
const SCAFFOLD_SINK := 30.0
const SCAFFOLD_RISE := 20.0
const SCAFFOLD_MAX := 48.0
const VINE_ON := 3.0
const VINE_WARN := 0.8
const VINE_OFF := 1.6
const VINE_GROW := 0.4
const RESCUE_LIFE := 6.0

# --- Gegner -----------------------------------------------------------------------------------
enum Foe { MUTANT, THORN, CROW }
const MUTANT_SPEED := 24.0
const MUTANT_SPEED_PER_M := 0.02
const CROW_SPEED := 68.0
const CROW_DIVE := 115.0
const CROW_DIVE_TIME := 0.8

# --- Gegenstände ------------------------------------------------------------------------------
enum Item { CAP, CAN, BOOTS, ROCKET, MASK, LID }
const ITEM_NAMES := ["Kronkorken", "Konservendose", "Sprungstiefel", "Raketenrucksack", "Gasmaske", "Mülltonnendeckel"]
const BOOTS_TIME := 12.0
const BOOTS_JUMP := 1.25
const ROCKET_TIME := 2.6
const ROCKET_V := 400.0
const MASK_TIME := 12.0
## Inhalt der Versorgungskisten: [Gegenstand, Gewicht]
const CRATE_LOOT := [[Item.CAP, 35], [Item.CAN, 20], [Item.BOOTS, 15], [Item.ROCKET, 10], [Item.MASK, 10], [Item.LID, 10]]

# --- Ereignisse -------------------------------------------------------------------------------
enum Ev { NONE, GUST, DEBRIS, BLACKOUT }
const GUST_FROM := 200
const DEBRIS_FROM := 120
const BLACKOUT_FROM := 500
const CROWS_FROM := 80
const GUST_WARN := 1.5
const GUST_TIME := 3.0
const GUST_FORCE := 300.0               ## in der Luft (px/s²)
const GUST_GROUND := 40.0               ## am Boden (px/s Schieben)
const DEBRIS_WARN := 1.2
const DEBRIS_TIME := 3.4
const BLACKOUT_WARN := 1.0
const BLACKOUT_TIME := 9.0
const LIGHT_R := 72.0


static func zone_index(m: float) -> int:
	var z := 0
	for i in ZONES.size():
		if m >= float(ZONES[i]["from"]):
			z = i
	return z


static func character(id: String) -> Dictionary:
	for c: Dictionary in CHARACTERS:
		if c["id"] == id:
			return c
	return CHARACTERS[0]


static func character_index(id: String) -> int:
	for i in CHARACTERS.size():
		if CHARACTERS[i]["id"] == id:
			return i
	return 0


## Schwierigkeit 0..1 nach Höhe (voll bei 1200 m).
static func difficulty(m: float) -> float:
	return clampf(m / 1200.0, 0.0, 1.0)


## 12345 → "12.345"
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
