class_name KWDefs
extends RefCounted
## Daten von Kehrwerk: Rohstoffe, Robotermodelle, Eigenheiten, Werkhof, Viertel, Projekte, Wetter,
## Fundstücke, Briefe (Ziele) und Namen. Reine Tabellen, keine Spiellogik.

const W := 26                       ## Felder je Viertel
const H := 20
const DAY_START := 6.0
const WORK_END := 20.0              ## Feierabend: alle Roboter fahren heim
const DAY_END := 21.0
const HOUR := 15.0                  ## Sekunden je Stunde bei Tempo 1

const MATS: Array[String] = ["kunststoff", "metall", "elektro", "schlick", "sperrgut"]
const MAT_NAME := {"kunststoff": "Kunststoff", "metall": "Metall", "elektro": "Elektronik", "schlick": "Ölschlick",
	"sperrgut": "Sperrgut"}
const MAT_PRICE := {"kunststoff": 3.0, "metall": 5.0, "elektro": 10.0, "schlick": 5.0, "sperrgut": 7.0}
const MAT_COL := {"kunststoff": Color8(255, 176, 92), "metall": Color8(168, 190, 214), "elektro": Color8(196, 150, 255),
	"schlick": Color8(120, 100, 150), "sperrgut": Color8(214, 150, 110)}

## Modelle: tempo Felder/s · last Einheiten · akku Sekunden Arbeit · kann Leistung je Rohstoff (0 = kann nicht)
const MODELS := {
	"murmel": {"name": "Murmel", "preis": 260, "tempo": 2.3, "last": 10, "akku": 85.0, "weg": "land",
		"kann": {"kunststoff": 1.0, "metall": 0.5, "elektro": 0.35, "schlick": 0.0, "sperrgut": 0.0},
		"text": "Rollende Kugel mit Schirmmütze. Billig, brav, für fast alles zu haben."},
	"stelzer": {"name": "Stelzer", "preis": 480, "tempo": 3.0, "last": 9, "akku": 75.0, "weg": "waten",
		"kann": {"kunststoff": 1.4, "metall": 0.4, "elektro": 0.8, "schlick": 0.0, "sperrgut": 0.0},
		"text": "Storch auf langen Beinen. Schnell und der Einzige, der durchs Wasser watet."},
	"zwicker": {"name": "Zwicker", "preis": 760, "tempo": 1.9, "last": 18, "akku": 95.0, "weg": "land",
		"kann": {"kunststoff": 0.5, "metall": 1.7, "elektro": 0.6, "schlick": 0.0, "sperrgut": 0.35},
		"text": "Krabbe mit zwei Scheren. Zerlegt Metall schneller, als man „Schrott“ sagen kann."},
	"schluerf": {"name": "Schlürf", "preis": 920, "tempo": 1.6, "last": 24, "akku": 100.0, "weg": "land",
		"kann": {"kunststoff": 0.3, "metall": 0.0, "elektro": 0.0, "schlick": 2.0, "sperrgut": 0.0},
		"text": "Schnecke mit Tank im Haus. Saugt Ölschlick auf und hinterlässt Glanz."},
	"funkel": {"name": "Funkel", "preis": 1350, "tempo": 3.6, "last": 8, "akku": 55.0, "weg": "luft",
		"kann": {"kunststoff": 0.9, "metall": 0.4, "elektro": 1.9, "schlick": 0.0, "sperrgut": 0.0},
		"text": "Motte mit Laternenbauch. Fliegt über alles hinweg und liebt Elektronik."},
	"wuchter": {"name": "Wuchter", "preis": 2100, "tempo": 1.4, "last": 44, "akku": 110.0, "weg": "land",
		"kann": {"kunststoff": 0.8, "metall": 1.4, "elektro": 0.2, "schlick": 0.4, "sperrgut": 2.1},
		"text": "Nashorn mit Ladeschaufel. Langsam, stur und stark genug für Sperrgut."},
}
const MODEL_ORDER: Array[String] = ["murmel", "stelzer", "zwicker", "schluerf", "funkel", "wuchter"]
const MODEL_REP := {"murmel": 0, "stelzer": 0, "zwicker": 6, "schluerf": 14, "funkel": 26, "wuchter": 32}

const TRAITS := {
	"frueh": ["Frühaufsteher", "Vormittags 25 % flotter, ab 16 Uhr 10 % müder."],
	"abend": ["Nachteule", "Ab 15 Uhr 30 % flotter, vormittags 10 % müder."],
	"gruendlich": ["Gründlich", "Räumt 30 % schneller, fährt 10 % langsamer."],
	"raser": ["Raser", "Fährt 25 % schneller, verschleißt 40 % mehr."],
	"gemuetlich": ["Gemütlich", "Verschleißt nur halb so viel, fährt 8 % langsamer."],
	"spuernase": ["Spürnase", "Findet dreimal so oft Fundstücke."],
	"lehrling": ["Wissbegierig", "Sammelt 60 % mehr Erfahrung."],
	"regen": ["Regentänzer", "Bei Regen und Sturm 30 % besser."],
	"kumpel": ["Kumpel", "Alle Kollegen im selben Viertel arbeiten 6 % besser."],
	"sparsam": ["Sparsam", "Der Akku hält 35 % länger."],
	"packesel": ["Packesel", "Trägt 30 % mehr."],
}

const MODULES := {
	"motor": ["Motor", "+12 % Tempo je Stufe", 180],
	"greifer": ["Greifer", "+18 % Räumleistung je Stufe", 200],
	"last": ["Behälter", "+25 % Traglast je Stufe", 160],
	"akku": ["Akku", "+22 % Laufzeit je Stufe", 150],
}
const MODULE_ORDER: Array[String] = ["motor", "greifer", "last", "akku"]
const MODULE_MAX := 3
const LEVEL_MAX := 10
const TAKT := ["Schonend", "Normal", "Vollgas"]
const TAKT_TEMPO := [0.8, 1.0, 1.25]
const TAKT_WEAR := [0.5, 1.0, 1.9]
const TAKT_MOOD := [0.35, 1.0, 1.8]

## Werkhof: Name, Beschreibung, Grundpreis, höchste Stufe
const YARD := {
	"halle": ["Roboterhalle", "Platz für zwei weitere Roboter je Stufe.", 300, 8],
	"sortier": ["Sortieranlage", "Macht aus Schrott verkäufliche Rohstoffe, +55 % je Stufe.", 260, 6],
	"lager": ["Lager", "+160 Einheiten Platz für Schrott und Rohstoffe je Stufe.", 200, 6],
	"laden": ["Ladestation", "Eine Ladesäule mehr je Viertel und 20 % schneller laden je Stufe.", 320, 5],
	"werkstatt": ["Werkstatt", "Ab Stufe 1 warten sich Roboter selbst; jede Stufe spart 12 % Kosten.", 280, 5],
	"solar": ["Solardach", "−18 % Stromkosten je Stufe.", 240, 5],
}
const YARD_ORDER: Array[String] = ["halle", "sortier", "lager", "laden", "werkstatt", "solar"]

const WEATHER := {
	"sonne": ["Sonnig", "Beste Bedingungen."],
	"wolken": ["Wolkig", "Ein ruhiger Tag."],
	"regen": ["Regen", "Wege sind rutschig (−10 % Tempo), Ölschlick breitet sich aus."],
	"hitze": ["Hitze", "Akkus leeren sich 25 % schneller."],
	"sturm": ["Sturmflut", "−15 % Tempo. In der Nacht spült die Flut neuen Schrott an."],
}

## Viertel: Bedarf an Ansehen, Gebühr, Schrottmenge und Mischung
const DISTRICTS := [
	{"key": "strand", "name": "Muschelstrand", "rep": 0, "preis": 0, "menge": 900, "seed": 11,
		"mix": {"kunststoff": 0.72, "metall": 0.2, "elektro": 0.08},
		"text": "Hier wurde das meiste angespült. Strandkörbe gibt es irgendwo darunter."},
	{"key": "altstadt", "name": "Laternengassen", "rep": 14, "preis": 600, "menge": 1900, "seed": 23,
		"mix": {"kunststoff": 0.4, "metall": 0.36, "elektro": 0.2, "schlick": 0.04},
		"text": "Enge Gassen, schiefe Häuser. Früher brannte hier jeden Abend Licht."},
	{"key": "hafen", "name": "Kranhafen", "rep": 34, "preis": 1200, "menge": 3100, "seed": 37,
		"mix": {"kunststoff": 0.32, "metall": 0.36, "schlick": 0.18, "sperrgut": 0.14},
		"text": "Umgekippte Container, Öl im Becken. Im Wasser hilft nur, wer waten oder fliegen kann."},
	{"key": "park", "name": "Glashauspark", "rep": 60, "preis": 2200, "menge": 4100, "seed": 41,
		"mix": {"kunststoff": 0.3, "elektro": 0.18, "schlick": 0.32, "sperrgut": 0.2},
		"text": "Gewächshäuser voller Gerümpel. Unter dem Schlick wartet Erde auf Samen."},
	{"key": "klippe", "name": "Leuchtfeuerklippe", "rep": 92, "preis": 3800, "menge": 5200, "seed": 59,
		"mix": {"metall": 0.3, "elektro": 0.3, "schlick": 0.14, "sperrgut": 0.26},
		"text": "Der alte Leuchtturm ist dunkel. Ohne ihn findet kein Schiff mehr her."},
]

## Projekte: Platz im Viertel, Mindestsauberkeit, Kosten, Wirkung (pacht je Tag, ansehen, bonus)
const PROJECTS := {
	"eisdiele": {"ort": 0, "name": "Eisdiele Möwe", "pos": Vector2i(6, 5), "sauber": 0.3, "geld": 350,
		"mat": {"kunststoff": 30}, "pacht": 45, "rep": 4, "art": "laden", "text": "Drei Sorten, vier Möwen, immer eine Schlange."},
	"koerbe": {"ort": 0, "name": "Strandkorbverleih", "pos": Vector2i(17, 12), "sauber": 0.5, "geld": 520,
		"mat": {"kunststoff": 45, "metall": 10}, "pacht": 60, "rep": 4, "art": "koerbe", "text": "Bunte Körbe in Reih und Glied."},
	"pavillon": {"ort": 0, "name": "Musikpavillon", "pos": Vector2i(20, 5), "sauber": 0.7, "geld": 900,
		"mat": {"metall": 45}, "pacht": 40, "rep": 7, "bonus": "laune", "art": "pavillon",
		"text": "Musik hebt die Laune: Roboter erholen sich nachts vollständig."},
	"steg": {"ort": 0, "name": "Badesteg", "pos": Vector2i(8, 14), "sauber": 0.85, "geld": 1200,
		"mat": {"metall": 40, "kunststoff": 60}, "pacht": 90, "rep": 6, "art": "turm", "text": "Mit Sprungturm. Bademeister gesucht."},
	"baecker": {"ort": 1, "name": "Bäckerei Krume", "pos": Vector2i(5, 5), "sauber": 0.25, "geld": 900,
		"mat": {"metall": 40}, "pacht": 95, "rep": 5, "art": "laden", "text": "Um fünf duftet die ganze Gasse."},
	"laternen": {"ort": 1, "name": "Laternenmeisterei", "pos": Vector2i(17, 5), "sauber": 0.45, "geld": 1300,
		"mat": {"elektro": 40, "metall": 30}, "pacht": 50, "rep": 8, "bonus": "licht", "art": "laternen",
		"text": "Es wird wieder hell: Der Arbeitstag dauert eine Stunde länger."},
	"brunnen": {"ort": 1, "name": "Marktbrunnen", "pos": Vector2i(13, 9), "sauber": 0.65, "geld": 1700,
		"mat": {"metall": 80}, "pacht": 70, "rep": 8, "art": "brunnen", "text": "Man wirft Münzen hinein. Der Rathausfrosch freut sich."},
	"schule": {"ort": 1, "name": "Roboterschule", "pos": Vector2i(9, 13), "sauber": 0.85, "geld": 2400,
		"mat": {"elektro": 70}, "pacht": 40, "rep": 9, "bonus": "schule", "art": "schule",
		"text": "Alle Roboter sammeln 50 % mehr Erfahrung."},
	"fischmarkt": {"ort": 2, "name": "Fischmarkt", "pos": Vector2i(5, 4), "sauber": 0.25, "geld": 1300,
		"mat": {"metall": 90, "kunststoff": 60}, "pacht": 170, "rep": 7, "art": "laden", "text": "Laut, nass, herrlich."},
	"werft": {"ort": 2, "name": "Bootswerft", "pos": Vector2i(15, 4), "sauber": 0.45, "geld": 1900,
		"mat": {"metall": 140, "sperrgut": 40}, "pacht": 220, "rep": 9, "art": "werft", "text": "Aus Schrott werden Planken, aus Planken Boote."},
	"kran": {"ort": 2, "name": "Alter Hafenkran", "pos": Vector2i(17, 11), "sauber": 0.65, "geld": 2300,
		"mat": {"metall": 180, "elektro": 50}, "pacht": 120, "rep": 10, "bonus": "kran", "art": "kran",
		"text": "Er hebt wieder: Rohstoffe erzielen 12 % bessere Preise."},
	"faehre": {"ort": 2, "name": "Fähranleger", "pos": Vector2i(4, 15), "sauber": 0.85, "geld": 2850,
		"mat": {"metall": 120, "schlick": 80}, "pacht": 300, "rep": 12, "art": "turm", "text": "Die erste Fähre seit Jahren bringt Gäste."},
	"beete": {"ort": 3, "name": "Gemüsebeete", "pos": Vector2i(5, 5), "sauber": 0.25, "geld": 2200,
		"mat": {"schlick": 90}, "pacht": 230, "rep": 9, "art": "beete", "text": "Gereinigter Schlick ist erstaunlich guter Dünger."},
	"palmenhaus": {"ort": 3, "name": "Palmenhaus", "pos": Vector2i(17, 5), "sauber": 0.45, "geld": 3150,
		"mat": {"kunststoff": 160, "metall": 120}, "pacht": 300, "rep": 11, "art": "glashaus", "text": "Warm, feucht und voller Schmetterlinge."},
	"teehaus": {"ort": 3, "name": "Teehaus am Teich", "pos": Vector2i(17, 13), "sauber": 0.65, "geld": 3550,
		"mat": {"sperrgut": 120}, "pacht": 340, "rep": 12, "bonus": "ruhe", "art": "pavillon",
		"text": "Ein Ort zum Durchatmen: Laune sinkt nur noch halb so schnell."},
	"labor": {"ort": 3, "name": "Samenlabor", "pos": Vector2i(6, 14), "sauber": 0.85, "geld": 4350,
		"mat": {"elektro": 140, "schlick": 120}, "pacht": 260, "rep": 14, "bonus": "labor", "art": "schule",
		"text": "Dünenpflanzen halten den Schrott ab: Es wird nur halb so viel angespült."},
	"wetterwarte": {"ort": 4, "name": "Wetterwarte", "pos": Vector2i(5, 5), "sauber": 0.25, "geld": 4100,
		"mat": {"elektro": 130}, "pacht": 160, "rep": 12, "bonus": "wetter", "art": "schule",
		"text": "Früh gewarnt ist halb gewonnen: Sturmfluten richten nur halben Schaden an."},
	"seilbahn": {"ort": 4, "name": "Seilbahn", "pos": Vector2i(17, 5), "sauber": 0.45, "geld": 5600,
		"mat": {"metall": 260, "elektro": 90}, "pacht": 480, "rep": 14, "art": "kran", "text": "Zwei Gondeln, eine Aussicht."},
	"gasthof": {"ort": 4, "name": "Gasthof Windfang", "pos": Vector2i(6, 13), "sauber": 0.65, "geld": 6100,
		"mat": {"sperrgut": 220, "kunststoff": 120}, "pacht": 620, "rep": 15, "art": "laden", "text": "Zimmer mit Seeblick, Frühstück ab sieben."},
	"leuchtturm": {"ort": 4, "name": "Leuchtturm", "pos": Vector2i(14, 9), "sauber": 0.85, "geld": 7500,
		"mat": {"elektro": 220, "metall": 240, "sperrgut": 120}, "pacht": 500, "rep": 25, "art": "leuchtturm",
		"text": "Sein Licht reicht bis zum Horizont."},
}

const FINDS := [
	["Taschenuhr", "Geht rückwärts, aber zuverlässig."], ["Linker Gummistiefel", "Größe 52. Der rechte wird vermisst."],
	["Flaschenpost", "„Bitte Rücksendeadresse beachten.“ Es steht keine drauf."], ["Spieldose", "Spielt drei Töne und dann ein Niesen."],
	["Messingkompass", "Zeigt immer zum nächsten Imbiss."], ["Schneekugel", "Darin schneit es auf einen Kaktus."],
	["Schachfigur", "Ein Springer mit Sonnenbrand."], ["Glasauge", "Schaut dich nicht an. Meistens."],
	["Angelpokal", "„Für den zweitgrößten Hering.“"], ["Teekanne ohne Boden", "Ideal für Leute ohne Zeit."],
	["Schatzkarte", "Der Schatz liegt laut Karte unter dem Werkhof."], ["Blechfrosch", "Hüpft, wenn keiner hinsieht."],
	["Opernglas", "Vergrößert nur Möwen."], ["Tagebuch eines Matrosen", "Jeder Eintrag: „Wieder nass.“"],
	["Kronleuchter", "Etwas verbeult, sehr feierlich."], ["Goldener Kehrbesen", "Der Legende nach fegt er von selbst."],
]

## Briefe des Stadtrats: Ziele, die durch das Spiel führen
const LETTERS := [
	{"key": "sammeln", "wert": 40, "titel": "Erster Arbeitstag", "text": "Lass deine Roboter 40 Einheiten Schrott einsammeln.", "geld": 100, "rep": 2},
	{"key": "verkauf", "wert": 100, "titel": "Aus Schrott wird Geld", "text": "Verkaufe Rohstoffe für 100 Taler (Y → Markt).", "geld": 80, "rep": 2},
	{"key": "roboter", "wert": 3, "titel": "Verstärkung", "text": "Stelle einen dritten Roboter ein (Y → Bewerber).", "geld": 120, "rep": 2},
	{"key": "projekte", "wert": 1, "titel": "Es gibt wieder Eis", "text": "Baue das erste Projekt wieder auf (Y → Viertel).", "geld": 150, "rep": 3},
	{"key": "auftraege", "wert": 1, "titel": "Kundschaft", "text": "Erfülle einen Auftrag (Y → Aufträge).", "geld": 150, "rep": 3},
	{"key": "werkstatt", "wert": 1, "titel": "Ölkännchen", "text": "Baue eine Werkstatt, damit sich Roboter selbst warten.", "geld": 150, "rep": 3},
	{"key": "viertel", "wert": 2, "titel": "Licht in den Gassen", "text": "Übernimm die Laternengassen (Y → Viertel).", "geld": 300, "rep": 4},
	{"key": "module", "wert": 3, "titel": "Bastelstunde", "text": "Baue drei Module in deine Roboter ein (Y → Team).", "geld": 250, "rep": 3},
	{"key": "sauber0", "wert": 95, "titel": "Barfuß am Strand", "text": "Bringe den Muschelstrand auf 95 % Sauberkeit.", "geld": 400, "rep": 5},
	{"key": "viertel", "wert": 3, "titel": "Klar Schiff", "text": "Übernimm den Kranhafen.", "geld": 500, "rep": 5},
	{"key": "roboter", "wert": 8, "titel": "Kleine Kolonne", "text": "Beschäftige acht Roboter.", "geld": 600, "rep": 5},
	{"key": "viertel", "wert": 4, "titel": "Grüner Daumen", "text": "Übernimm den Glashauspark.", "geld": 900, "rep": 6},
	{"key": "projekte", "wert": 12, "titel": "Die Stadt lebt", "text": "Baue zwölf Projekte wieder auf.", "geld": 1200, "rep": 8},
	{"key": "viertel", "wert": 5, "titel": "Der dunkle Turm", "text": "Übernimm die Leuchtfeuerklippe.", "geld": 1500, "rep": 8},
	{"key": "projekte", "wert": 20, "titel": "Hafenfest", "text": "Baue alle zwanzig Projekte wieder auf.", "geld": 5000, "rep": 20},
]

const NAMES: Array[String] = ["Pummel", "Knirps", "Bolle", "Flitz", "Tüftel", "Mokka", "Schnurz", "Pelle", "Rosti", "Krümel",
	"Zappel", "Wanda", "Hektor", "Trudi", "Balduin", "Fussel", "Otti", "Kasimir", "Lotte", "Piet", "Muckel", "Selma",
	"Grummel", "Nupsi", "Fiete", "Bruno", "Zilly", "Hummel", "Kalle", "Berta", "Schraubi", "Emil", "Tilda", "Knut",
	"Paula", "Rufus", "Socke", "Wilma", "Zorro", "Ida", "Jaspar", "Pinsel", "Moritz", "Ferdi"]


static func money(v: float) -> String:
	var n := roundi(v)
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("−" if n < 0 else "") + s + out + " T"


## 2.35 → „2,4“
static func comma(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


static func clock(h: float) -> String:
	var m := int(h * 60.0 + 0.001)
	return "%02d:%02d" % [m / 60, (m % 60) / 10 * 10]


static func district_projects(i: int) -> Array[String]:
	var out: Array[String] = []
	for k: String in PROJECTS:
		if int(PROJECTS[k]["ort"]) == i:
			out.append(k)
	return out


static func mat_text(m: Dictionary) -> String:
	var parts: Array[String] = []
	for k: String in MATS:
		if int(m.get(k, 0)) > 0:
			parts.append("%d %s" % [int(m[k]), MAT_NAME[k]])
	return " · ".join(parts)
