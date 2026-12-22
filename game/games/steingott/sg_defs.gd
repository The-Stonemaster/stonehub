class_name SGDefs
extends RefCounted
## Daten von Steingott: Gelände, Fraktionsarten mit Technikstufen, Einheiten, Verkehrsmittel, Götterwerkzeuge.
## Einheiten der Karte: 1 Feld = 1 Kachel; Geschwindigkeiten in Feldern je Sekunde, Reichweiten in Feldern.

# --- Karte ---------------------------------------------------------------------------------------

const W := 640
const H := 400
const SEA_LEVEL := 100

# Geländearten (aus Höhe, Feuchte, Breite und Wald)
enum { T_DEEP, T_SEA, T_SHALLOW, T_BEACH, T_GRASS, T_STEPPE, T_DESERT, T_FOREST, T_HILLS, T_MOUNTAIN, T_SNOW }
const T_COUNT := 11
const T_NAMES: Array[String] = ["Tiefsee", "Meer", "Flachwasser", "Strand", "Wiese", "Steppe", "Wüste", "Wald",
	"Hügel", "Gebirge", "Schnee"]
## Grundfarben (werden je Pixel leicht verändert und schattiert)
const T_COLORS: Array[Color] = [
	Color8(22, 46, 104), Color8(34, 74, 140), Color8(58, 122, 176), Color8(222, 204, 140),
	Color8(98, 168, 72), Color8(164, 168, 84), Color8(224, 188, 112), Color8(42, 112, 52),
	Color8(132, 138, 74), Color8(124, 116, 108), Color8(236, 240, 246)]

static func is_water(t: int) -> bool:
	return t <= T_SHALLOW


## Geländeart aus Höhe (0..255), Feuchte (0..255), Breite (0 = Äquator, 1 = Pol) und Wald
static func terrain_of(h: int, moist: int, lat: float, forest: bool) -> int:
	if h < 70:
		return T_DEEP
	if h < 92:
		return T_SEA
	if h < SEA_LEVEL:
		return T_SHALLOW
	if h >= 222 or (h >= 190 and lat > 0.78):
		return T_SNOW
	if h >= 188:
		return T_MOUNTAIN
	if h >= 158:
		return T_HILLS
	if h < 104:
		return T_BEACH
	if forest:
		return T_FOREST
	if lat > 0.86:
		return T_SNOW
	if moist < 70 and lat < 0.55:
		return T_DESERT
	if moist < 110:
		return T_STEPPE
	return T_GRASS


# --- Fraktionsarten ------------------------------------------------------------------------------

enum { K_MODERN, K_STEAM, K_WATER, K_STONE, K_GROVE }
const KIND_COUNT := 5
const KIND_NAMES: Array[String] = ["Stählerne Union", "Messing-Dominion", "Thron der Tiefe", "Bergkönige", "Ewiger Hain"]
const KIND_SHORT: Array[String] = ["Moderne", "Dampfzeit", "Tiefsee", "Gebirge", "Wildwald"]
const KIND_DESC: Array[String] = [
	"Eine Nation aus Stahl und Beton. Schienen spannen sich über das Land, Häfen und Flughäfen wachsen – bis Panzerkolonnen, Schlachtschiffe, Jagd-U-Boote und Überschalljäger aufbrechen.",
	"Ein Reich aus Messing, Dampf und Zahnrad. Zeppeline tragen Handel und Krieg über die Wolken, Dampfkolosse stampfen voran, und auf den Schienen donnert die Eisenfaust.",
	"Ein Reich unter den Wellen, regiert von Kuppeln aus Perlmutt. Mantarochen, Panzerhaie und Kriegskraken überfallen die Küsten – an Land aber ist der Thron machtlos.",
	"Ein uraltes Volk in den Bergen. Tunnelbahnen bohren sich durch Fels, Basaltgolems und Magmaschleudern brechen Mauern, und am Ende erwachen die Bergtitanen.",
	"Ein Wald, der denkt. Baumstädte wachsen aus uralten Stämmen, Rankenpfade verbinden die Haine, Greifen kreisen über den Wipfeln – und eines Tages fliegen Smaragddrachen.",
]
## Farben je Art (weitere Fraktionen derselben Art nehmen die nächste Farbe)
const KIND_COLORS: Array = [
	[Color8(70, 140, 235), Color8(235, 235, 245), Color8(60, 200, 210)],
	[Color8(222, 150, 50), Color8(186, 92, 52), Color8(240, 206, 90)],
	[Color8(40, 220, 190), Color8(120, 110, 240), Color8(80, 170, 255)],
	[Color8(196, 70, 60), Color8(150, 150, 160), Color8(230, 110, 40)],
	[Color8(150, 230, 80), Color8(230, 120, 200), Color8(250, 240, 120)],
]
const STAGE_NAMES: Array = [
	["Zeit der Pioniere", "Eisenbahnzeitalter", "Stahl und Motor", "Flügel der Nation", "Überschallzeitalter"],
	["Werkstattgilden", "Kesselfeuer", "Zeitalter der Zeppeline", "Eiserne Schienen", "Himmelsfestungen"],
	["Erwachen im Riff", "Herrschaft der Strömung", "Tiefenhäfen", "Ruf der Kraken", "Zeit der Leviathane"],
	["Höhlenfeuer", "Tunnelkönige", "Glut der Schmieden", "Golemgesang", "Titanenzorn"],
	["Junge Haine", "Rankenpfade", "Greifenhorste", "Erwachen der Riesen", "Drachenzeit"],
]
const STAGES := 5
## Forschung, die bis zur Stufe nötig ist (Summe)
const STAGE_COST: Array[float] = [0.0, 380.0, 1500.0, 3800.0, 7800.0]
## Ab welcher Stufe Bahn / Hafen / Luftverkehr (-1 = nie)
const RAIL_STAGE: Array[int] = [1, 1, -1, 1, 1]
const PORT_STAGE: Array[int] = [1, 1, 1, 2, 2]
const AIR_STAGE: Array[int] = [3, 2, -1, -1, 2]
## Angriffslust 0..1
const AGGRESSION: Array[float] = [0.6, 0.7, 0.5, 0.42, 0.32]
const RAIL_NAMES: Array[String] = ["Eisenbahn", "Dampfbahn", "", "Tunnelbahn", "Rankenpfad"]
const PORT_NAMES: Array[String] = ["Hafen", "Dampferhafen", "Tiefenhafen", "Felshafen", "Blatthafen"]
const AIR_NAMES: Array[String] = ["Flughafen", "Zeppelinmast", "", "", "Greifenhorst"]
## Wahrzeichen der Hauptstadt je Art
const WONDER_NAMES: Array[String] = ["Turm der Union", "Großes Zahnwerk", "Perlenkuppel", "Thronberg", "Weltenbaum"]

## Wie gut eine Geländeart für eine Stadt der Art ist (0 = unmöglich)
const HOME: Array = [
	# DEEP SEA SHAL BEACH GRASS STEPPE DESERT FOREST HILLS MOUNT SNOW
	[0, 0, 0, 3, 6, 4, 1, 3, 2, 0, 0],
	[0, 0, 0, 3, 5, 5, 2, 2, 4, 0, 0],
	[1, 5, 6, 0, 0, 0, 0, 0, 0, 0, 0],
	[0, 0, 0, 0, 1, 2, 1, 1, 6, 5, 1],
	[0, 0, 0, 0, 3, 1, 0, 7, 2, 0, 0],
]
## Wie viel Nahrung/Platz ein Feld im Umkreis bringt
const YIELD: Array = [
	[0, 1, 2, 2, 5, 3, 1, 3, 2, 1, 0],
	[0, 1, 2, 2, 4, 4, 1, 2, 3, 1, 0],
	[2, 3, 4, 2, 0, 0, 0, 0, 0, 0, 0],
	[0, 1, 1, 1, 2, 2, 1, 2, 5, 4, 1],
	[0, 1, 2, 1, 3, 1, 0, 6, 2, 0, 0],
]

const NAME_A: Array = [
	["Nord", "Süd", "Ost", "West", "Neu", "Hoch", "Groß", "Stahl", "Licht", "Fern", "Eisen", "Sternen", "Kron", "Adler", "Silber", "Donner"],
	["Kupfer", "Messing", "Kessel", "Zahn", "Ruß", "Dampf", "Bolzen", "Kolben", "Nieten", "Funken", "Glut", "Esse", "Schlot", "Gold", "Bronze", "Uhr"],
	["Korallen", "Perlen", "Tang", "Muschel", "Tiefen", "Strom", "Riff", "Schaum", "Gezeiten", "Abyss", "Nacht", "Silber", "Nebel", "Wal", "Mond", "Salz"],
	["Granit", "Basalt", "Fels", "Erz", "Amboss", "Kristall", "Schiefer", "Kluft", "Hammer", "Obsidian", "Eisen", "Donner", "Glut", "Grauen", "Runen", "Diamant"],
	["Moos", "Eichen", "Farn", "Linden", "Rinden", "Tau", "Blüten", "Wurzel", "Silber", "Mond", "Laub", "Dorn", "Nebel", "Sonnen", "Efeu", "Hirsch"],
]
const NAME_B: Array = [
	["stadt", "burg", "hafen", "heim", "furt", "brück", "berg", "au", "tal", "gard", "werth", "feld", "hall", "wacht"],
	["werk", "hütte", "kessel", "schmiede", "port", "esse", "turm", "grube", "hall", "feste", "heim", "zahn", "hammer", "burg"],
	["grund", "tiefe", "riff", "grotte", "kuppel", "bucht", "graben", "becken", "schlund", "hort", "palast", "spirale", "see", "tor"],
	["horst", "halle", "feste", "tor", "grube", "kluft", "wacht", "berg", "mark", "hall", "stein", "zinne", "heim", "esse"],
	["hain", "lichtung", "wipfel", "grün", "quell", "bühl", "wald", "loh", "au", "krone", "ring", "herz", "tal", "ruh"],
]
## Reichsnamen (%s = Name der Hauptstadt)
const FACTION_NAMES: Array = [
	["Vereinigte Republik %s", "Stählerne Union von %s", "Föderation %s", "Großes Commonwealth %s", "Freie Staaten von %s"],
	["Messing-Dominion %s", "Kesselkrone von %s", "Zahnradimperium %s", "Großherzogtum %s", "Dampfkönigreich %s"],
	["Korallenthron von %s", "Abyssisches Reich %s", "Perlenkaiserreich %s", "Gezeitenhof von %s", "Tiefenkönigtum %s"],
	["Bergkönigtum %s", "Granitthron von %s", "Hammerclan von %s", "Basaltreich %s", "Ewige Feste %s"],
	["Ewiger Hain von %s", "Smaragdkreis %s", "Uralter Wald von %s", "Silberlaubbund %s", "Wipfelreich %s"],
]

## Meldungen mit Abwandlungen ({a} {b} Völker, {c} Stadt, {s} Zeitalter, {n} Zahl)
const EV := {
	"krieg": ["Die Kriegstrommeln von {a} dröhnen – Krieg gegen {b}!", "{a} zieht gegen {b} in den Krieg", "{a} erklärt {b} den Krieg", "Kein Frieden mehr: {a} greift {b} an"],
	"krieg_gott": ["Die Götter säen Zwietracht: {a} und {b} greifen zu den Waffen", "Göttlicher Zorn treibt {a} in den Krieg gegen {b}"],
	"frieden": ["{a} und {b} schließen Frieden", "Zwischen {a} und {b} schweigen die Waffen", "{a} und {b} begraben das Kriegsbeil"],
	"frieden_gott": ["Götterfrieden: {a} und {b} legen die Waffen nieder", "Ein Machtwort vom Himmel – {a} und {b} müssen Frieden halten"],
	"erobert": ["{a} erobert {c}!", "Die Banner von {a} wehen über {c}", "{c} fällt an {a}"],
	"verwuestet": ["{a} verwüstet {c}", "{a} legt {c} in Schutt und Asche", "{c} brennt – {a} verwüstet die Stadt"],
	"erscheint": ["{a} erhebt sich", "Ein neues Reich erwacht: {a}", "{a} betritt die Bühne der Welt"],
	"ausgeloescht": ["{a} löscht {c} aus – nur Asche bleibt", "{c} ist nicht mehr: {a} hat die Stadt ausgelöscht", "Von {c} bleibt nur Asche"],
	"versinkt": ["{c} versinkt in den Fluten", "Das Meer verschlingt {c}"],
	"trocken": ["{c} liegt plötzlich auf dem Trockenen", "Das Meer weicht – {c} verdorrt"],
	"einsturz": ["{c} stürzt in sich zusammen", "Der Boden verschlingt {c}"],
	"verglueht": ["{c} verglüht im Sternenfeuer", "Der Stern löscht {c} aus"],
	"untergang": ["Das Reich {a} ist untergegangen", "{a} ist gefallen – nur Ruinen bleiben", "Das letzte Licht von {a} erlischt"],
	"zeitalter": ["{a} betritt ein neues Zeitalter: {s}", "{a} erreicht: {s}", "Ein neues Zeitalter für {a}: {s}"],
	"gruendung": ["{a} gründet {c}", "{a} gründet die Stadt {c}", "Neue Stadt für {a}: {c}"],
	"sturm": ["Ein Göttersturm zieht auf", "Schwarze Wolken türmen sich – der Himmel zürnt"],
	"beben": ["Die Erde bebt!", "Erdenzorn: Der Boden reißt auf"],
	"beben_staedte": ["Die Erde bebt – {n} Städte erschüttert", "Erdenzorn erschüttert {n} Städte"],
	"meteor": ["Feuer fällt vom Himmel", "Ein Stern stürzt auf die Welt", "Sternenfall! Ein Krater klafft"],
	"segen": ["Goldenes Licht segnet {a}", "Die Götter lächeln auf {a} herab"],
	"fluch": ["Die Schwarze Seuche befällt {a}", "Ein Fluch liegt über {a}"],
	"handel_bahn": ["Eine Handelsbahn verbindet {a} und {b}", "Züge rollen zwischen {a} und {b}"],
	"handel_see": ["Handelsschiffe kreuzen zwischen {a} und {b}", "Seehandel zwischen {a} und {b}"],
	"handel_luft": ["Eine Luftbrücke verbindet {a} und {b}", "Fluglinie zwischen {a} und {b}"],
	"bau": ["{c} baut einen {s}", "In {c} entsteht ein {s}"],
	"wunder": ["{a} vollendet ein Wahrzeichen: {s} in {c}"],
}

# --- Einheiten -----------------------------------------------------------------------------------

enum { D_LAND, D_SEA, D_AIR, D_SUB }
const HIT_L := 1
const HIT_S := 2
const HIT_A := 4
const HIT_U := 8
## Geschossarten für die Darstellung
enum { P_BULLET, P_SHELL, P_MISSILE, P_ARROW, P_LAVA, P_FIRE, P_BITE, P_BOLT, P_TORPEDO }

## key, name, art, stufe, bereich, hp, schaden, reichweite, schussabstand (s), tempo, kosten,
## trifft (Maske), Belagerung (Faktor gegen Städte), Ladung (Zahl), Ladung-Typ, Geschoss, Flags
const UNIT_FIELDS := ["key", "name", "kind", "stage", "domain", "hp", "dmg", "range", "rate", "speed", "cost",
	"hits", "siege", "carry", "carry_type", "proj", "flags"]
const F_RAIL := 1        ## fährt nur auf eigenen Schienen
const F_HEAVY := 2       ## groß gezeichnet
const F_STEALTH := 4     ## nur aus der Nähe zu sehen und zu treffen

const UNITS: Array = [
	# Moderne Nation
	["miliz", "Landwehr", K_MODERN, 0, D_LAND, 22, 3.0, 1.6, 1.0, 1.2, 8, HIT_L | HIT_S, 1.0, 0, "", P_BULLET, 0],
	["infanterie", "Sturmgrenadiere", K_MODERN, 1, D_LAND, 32, 4.0, 2.0, 0.9, 1.3, 12, HIT_L | HIT_S | HIT_A, 1.0, 0, "", P_BULLET, 0],
	["artillerie", "Haubitzen", K_MODERN, 1, D_LAND, 26, 9.0, 5.0, 2.6, 0.8, 24, HIT_L | HIT_S, 2.0, 0, "", P_SHELL, 0],
	["kanonenboot", "Küstenkreuzer", K_MODERN, 1, D_SEA, 50, 6.0, 3.5, 1.4, 1.9, 22, HIT_L | HIT_S, 1.2, 0, "", P_SHELL, 0],
	["panzer", "Kampfpanzer", K_MODERN, 2, D_LAND, 85, 9.0, 3.0, 1.6, 1.6, 40, HIT_L | HIT_S, 1.4, 0, "", P_SHELL, 0],
	["zerstoerer", "Zerstörer", K_MODERN, 2, D_SEA, 115, 8.0, 4.5, 1.0, 2.4, 50, HIT_L | HIT_S | HIT_A | HIT_U, 1.2, 0, "", P_SHELL, 0],
	["landungsschiff", "Landungsflotte", K_MODERN, 2, D_SEA, 70, 0.0, 0.0, 9.0, 2.0, 34, 0, 0.0, 3, "infanterie", P_BULLET, 0],
	["jaeger", "Propellerjäger", K_MODERN, 3, D_AIR, 40, 5.0, 3.0, 0.6, 5.0, 40, HIT_A | HIT_L | HIT_S, 0.8, 0, "", P_BULLET, 0],
	["uboot", "Jagd-U-Boot", K_MODERN, 3, D_SUB, 80, 15.0, 4.0, 2.6, 1.9, 45, HIT_S | HIT_U, 0.5, 0, "", P_TORPEDO, F_STEALTH],
	["kampfjet", "Überschalljäger", K_MODERN, 4, D_AIR, 62, 9.0, 4.5, 0.5, 7.5, 70, HIT_A | HIT_L | HIT_S, 1.0, 0, "", P_MISSILE, 0],
	["schlachtschiff", "Großkampfschiff", K_MODERN, 4, D_SEA, 260, 20.0, 7.0, 2.2, 1.6, 110, HIT_L | HIT_S | HIT_A, 2.0, 0, "", P_SHELL, F_HEAVY],
	# Messingbund
	["messingmiliz", "Messinggarde", K_STEAM, 0, D_LAND, 24, 3.0, 1.6, 1.0, 1.1, 8, HIT_L | HIT_S, 1.0, 0, "", P_BULLET, 0],
	["dampflaeufer", "Dampfkoloss", K_STEAM, 1, D_LAND, 58, 6.0, 2.5, 1.2, 1.1, 24, HIT_L | HIT_S | HIT_A, 1.2, 0, "", P_BULLET, 0],
	["panzerdampfer", "Panzerdampfer", K_STEAM, 1, D_SEA, 92, 7.0, 3.5, 1.4, 1.6, 32, HIT_L | HIT_S, 1.3, 0, "", P_SHELL, 0],
	["kriegsluftschiff", "Kriegszeppelin", K_STEAM, 2, D_AIR, 150, 7.0, 4.0, 1.2, 1.6, 55, HIT_L | HIT_S | HIT_A, 1.6, 0, "", P_SHELL, F_HEAVY],
	["panzerzug", "Panzerzug Eisenfaust", K_STEAM, 3, D_LAND, 220, 14.0, 4.5, 1.3, 2.4, 70, HIT_L | HIT_S | HIT_A, 1.6, 0, "", P_SHELL, F_RAIL | F_HEAVY],
	["truppenluftschiff", "Truppenzeppelin", K_STEAM, 3, D_AIR, 95, 0.0, 0.0, 9.0, 1.8, 40, 0, 0.0, 3, "dampflaeufer", P_BULLET, F_HEAVY],
	["panzerlaeufer", "Zahnradtitan", K_STEAM, 3, D_LAND, 150, 12.0, 3.0, 1.6, 0.9, 60, HIT_L | HIT_S | HIT_A, 1.6, 0, "", P_SHELL, 0],
	["himmelsfestung", "Himmelsfestung", K_STEAM, 4, D_AIR, 420, 16.0, 5.0, 1.0, 1.1, 160, HIT_L | HIT_S | HIT_A, 2.5, 0, "", P_SHELL, F_HEAVY],
	# Tiefenreich
	["rochen", "Mantarochen", K_WATER, 0, D_SEA, 30, 5.0, 1.5, 0.7, 3.4, 10, HIT_S | HIT_U, 0.8, 0, "", P_BITE, 0],
	["panzerhai", "Panzerhai", K_WATER, 1, D_SEA, 82, 9.0, 1.6, 0.9, 2.6, 26, HIT_S | HIT_U, 1.0, 0, "", P_BITE, 0],
	["qualle", "Nesselschwarm", K_WATER, 2, D_SEA, 40, 4.0, 3.0, 0.8, 1.8, 20, HIT_A | HIT_S, 0.5, 0, "", P_BOLT, 0],
	["kraken", "Kriegskraken", K_WATER, 2, D_SEA, 185, 14.0, 3.2, 1.8, 1.0, 60, HIT_L | HIT_S, 3.0, 0, "", P_BITE, F_HEAVY],
	["seeschlange", "Abyss-Seeschlange", K_WATER, 3, D_SUB, 110, 12.0, 2.5, 1.2, 2.4, 45, HIT_S | HIT_U, 0.8, 0, "", P_BITE, F_STEALTH],
	["leviathan", "Leviathan", K_WATER, 4, D_SEA, 620, 30.0, 4.0, 2.0, 1.2, 200, HIT_L | HIT_S | HIT_U, 3.0, 0, "", P_BITE, F_HEAVY],
	# Steinvolk
	["steinkrieger", "Granitwächter", K_STONE, 0, D_LAND, 42, 4.0, 1.4, 1.0, 1.0, 10, HIT_L | HIT_S, 1.0, 0, "", P_BULLET, 0],
	["golem", "Basaltgolem", K_STONE, 1, D_LAND, 125, 9.0, 1.8, 1.4, 0.8, 32, HIT_L | HIT_S | HIT_A, 1.5, 0, "", P_LAVA, 0],
	["steinfloss", "Felsfloß", K_STONE, 2, D_SEA, 60, 4.0, 2.5, 1.5, 1.0, 22, HIT_L | HIT_S, 0.8, 3, "steinkrieger", P_ARROW, 0],
	["lavakatapult", "Magmaschleuder", K_STONE, 2, D_LAND, 50, 16.0, 6.0, 3.0, 0.6, 40, HIT_L | HIT_S, 3.0, 0, "", P_LAVA, 0],
	["bohrwurm", "Erdwurm", K_STONE, 3, D_LAND, 105, 12.0, 1.4, 1.0, 1.5, 50, HIT_L, 1.5, 0, "", P_BITE, 0],
	["titan", "Bergtitan", K_STONE, 4, D_LAND, 460, 24.0, 2.2, 1.6, 0.7, 160, HIT_L | HIT_S | HIT_A, 2.5, 0, "", P_LAVA, F_HEAVY],
	# Hain
	["waldlaeufer", "Dornenschützen", K_GROVE, 0, D_LAND, 26, 4.0, 3.0, 1.0, 1.4, 10, HIT_L | HIT_S | HIT_A, 0.8, 0, "", P_ARROW, 0],
	["wurzelriese", "Eichenriese", K_GROVE, 1, D_LAND, 140, 8.0, 1.5, 1.4, 0.8, 34, HIT_L | HIT_S, 2.0, 0, "", P_BITE, 0],
	["blattsegler", "Blattsegler", K_GROVE, 2, D_SEA, 50, 5.0, 3.0, 1.2, 2.2, 22, HIT_L | HIT_S | HIT_A, 0.8, 3, "waldlaeufer", P_ARROW, 0],
	["greifenreiter", "Greifenreiter", K_GROVE, 2, D_AIR, 52, 6.0, 1.5, 0.8, 4.5, 32, HIT_A | HIT_L | HIT_S, 1.0, 0, "", P_BITE, 0],
	["rankenkoloss", "Dornenkoloss", K_GROVE, 3, D_LAND, 260, 14.0, 2.0, 1.6, 0.6, 80, HIT_L | HIT_S, 2.5, 0, "", P_BITE, F_HEAVY],
	["drache", "Smaragddrache", K_GROVE, 4, D_AIR, 300, 20.0, 3.0, 1.2, 3.5, 140, HIT_L | HIT_S | HIT_A, 2.0, 0, "", P_FIRE, F_HEAVY],
]

static var _unit_index := {}


static func unit_count() -> int:
	return UNITS.size()


static func unit_id(key: String) -> int:
	if _unit_index.is_empty():
		for i in UNITS.size():
			_unit_index[str(UNITS[i][0])] = i
	return int(_unit_index.get(key, -1))


static func u_key(id: int) -> String:
	return str(UNITS[id][0])

static func u_name(id: int) -> String:
	return str(UNITS[id][1])

static func u_kind(id: int) -> int:
	return int(UNITS[id][2])

static func u_stage(id: int) -> int:
	return int(UNITS[id][3])

static func u_domain(id: int) -> int:
	return int(UNITS[id][4])

static func u_hp(id: int) -> float:
	return float(UNITS[id][5])

static func u_dmg(id: int) -> float:
	return float(UNITS[id][6])

static func u_range(id: int) -> float:
	return float(UNITS[id][7])

static func u_rate(id: int) -> float:
	return float(UNITS[id][8])

static func u_speed(id: int) -> float:
	return float(UNITS[id][9])

static func u_cost(id: int) -> int:
	return int(UNITS[id][10])

static func u_hits(id: int) -> int:
	return int(UNITS[id][11])

static func u_siege(id: int) -> float:
	return float(UNITS[id][12])

static func u_carry(id: int) -> int:
	return int(UNITS[id][13])

static func u_carry_type(id: int) -> int:
	return unit_id(str(UNITS[id][14]))

static func u_proj(id: int) -> int:
	return int(UNITS[id][15])

static func u_flags(id: int) -> int:
	return int(UNITS[id][16])


## Bitmaske „wird getroffen von“ je Bereich
static func hit_bit(domain: int) -> int:
	match domain:
		D_LAND:
			return HIT_L
		D_SEA:
			return HIT_S
		D_AIR:
			return HIT_A
	return HIT_U


## Einheiten einer Art bis zu einer Stufe
static func units_for(kind: int, stage: int) -> Array[int]:
	var out: Array[int] = []
	for i in UNITS.size():
		if int(UNITS[i][2]) == kind and int(UNITS[i][3]) <= stage:
			out.append(i)
	return out


# --- Verkehr -------------------------------------------------------------------------------------

enum { R_RAIL, R_SEA, R_AIR }
const ROUTE_NAMES: Array[String] = ["Bahn", "Seeweg", "Flugroute"]
## Verkehrsmittel je Art und Routenart: [Name, Tempo]
const VEHICLES: Array = [
	[["Güterzug", 3.2], ["Containerfrachter", 2.0], ["Frachtflugzeug", 5.5]],
	[["Dampfexpress", 2.6], ["Raddampfer", 1.6], ["Frachtzeppelin", 1.9]],
	[["", 1.0], ["Walkarawane", 1.5], ["", 1.0]],
	[["Tunnelzug", 2.4], ["Felsfloß", 1.0], ["", 1.0]],
	[["Hirschkarawane", 2.0], ["Blattsegler", 1.8], ["Greifenbote", 3.6]],
]
const ROUTE_COST: Array[int] = [40, 30, 60]

# --- Götterwerkzeuge -----------------------------------------------------------------------------

enum { TOOL_LOOK, TOOL_TERRAIN, TOOL_FACTION, TOOL_CITY, TOOL_STORM, TOOL_QUAKE, TOOL_METEOR, TOOL_BLESS,
	TOOL_CURSE, TOOL_WAR, TOOL_PEACE }
const TOOL_COUNT := 11
const TOOL_NAMES: Array[String] = ["Allsehendes Auge", "Weltformen", "Volk erwecken", "Stadt stiften", "Göttersturm",
	"Erdenzorn", "Sternenfall", "Goldener Segen", "Schwarze Seuche", "Zwietracht säen", "Götterfrieden"]
const TOOL_HELP: Array[String] = [
	"Dein Blick ruht auf der Welt: A zeigt Stadt, Reich und Land unter dem Zeiger",
	"Hebe Kontinente, flute Meere, türme Gebirge. A halten malt · Steuerkreuz hoch/runter: Art · links/rechts: Pinsel",
	"Erwecke ein neues Volk mit seiner Hauptstadt · Steuerkreuz hoch/runter: welches Volk",
	"Stifte dem nächsten Reich eine neue Stadt",
	"Rufe ein Gewitter herbei – Blitze treffen Schiffe, Zeppeline und Drachen besonders hart",
	"Lass die Erde beben: Städte wanken, Schienen reißen · links/rechts: Stärke",
	"Ein Stern stürzt vom Himmel und reißt einen Krater, den das Meer füllt",
	"Goldenes Licht: Das Reich wächst, forscht und heilt eine Weile schneller",
	"Eine Seuche: Das Reich schrumpft, Forschung und Handel stocken",
	"Wähle ein Reich, dann sein Opfer – der Krieg beginnt sofort",
	"Wähle zwei Reiche – sie müssen die Waffen niederlegen",
]
const TERRAIN_BRUSHES: Array[String] = ["Land", "Meer", "Gebirge", "Wald", "Wüste", "Hügel"]
const MAX_FACTIONS := 8
const MAX_CITIES := 22
