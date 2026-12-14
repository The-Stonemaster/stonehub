class_name SKDefs
extends RefCounted
## Feste Daten von Stonecart: Fahrer, Karts, Klassen, Items, Punkte, Strecken-Reihenfolge.
## Alle Namen sind eigene Namen (keine Namen von Vorbildern im Repository).

const CLASSES := [
	{"id": "50", "name": "50 ccm", "speed": 0.78, "ai": 0.86, "rubber": 0.6},
	{"id": "100", "name": "100 ccm", "speed": 0.89, "ai": 0.93, "rubber": 0.8},
	{"id": "150", "name": "150 ccm", "speed": 1.0, "ai": 1.0, "rubber": 1.0},
	{"id": "spiegel", "name": "Spiegel", "speed": 1.0, "ai": 1.0, "rubber": 1.0, "mirror": true},
]

const BASE_SPEED := 25.0     ## Höchsttempo 150 ccm, mittlere Klasse, Allrounder (m/s ≈ 90 km/h)
const BASE_ACCEL := 12.5     ## m/s² beim Anfahren (bremst mit dem Quadrat der Geschwindigkeit ab)
const BASE_TURN := 1.9       ## rad/s bei mittlerem Tempo

const WEIGHT_CLASS := {
	"leicht": {"speed": 0.972, "accel": 1.18, "turn": 1.08, "mass": 1.0, "offroad": 1.03, "name": "Leicht"},
	"mittel": {"speed": 1.0, "accel": 1.0, "turn": 1.0, "mass": 1.3, "offroad": 1.0, "name": "Mittel"},
	"schwer": {"speed": 1.028, "accel": 0.86, "turn": 0.92, "mass": 1.7, "offroad": 0.97, "name": "Schwer"},
}

## Fahrer: zwei Farben für Kart und Anzeige (primär, sekundär), Stimme (Tonhöhe der Rufe)
const CHARS := [
	{"id": "magier", "name": "Steinmagier", "from": "Athena", "weight": "mittel",
		"c1": Color(0.33, 0.42, 0.66), "c2": Color(0.47, 0.90, 0.82), "voice": 1.0},
	{"id": "kim", "name": "Kim", "from": "Jumpocalypse", "weight": "mittel",
		"c1": Color(0.88, 0.25, 0.22), "c2": Color(0.95, 0.96, 0.98), "voice": 1.25},
	{"id": "bruno", "name": "Bruno", "from": "Jumpocalypse", "weight": "leicht",
		"c1": Color(0.85, 0.55, 0.25), "c2": Color(0.82, 0.22, 0.20), "voice": 1.15},
	{"id": "r7", "name": "R-7", "from": "Jumpocalypse", "weight": "schwer",
		"c1": Color(0.93, 0.67, 0.20), "c2": Color(0.35, 0.94, 0.86), "voice": 0.8},
	{"id": "kobold", "name": "Kiesel-Kobold", "from": "neu", "weight": "leicht",
		"c1": Color(0.45, 0.62, 0.30), "c2": Color(0.70, 0.70, 0.66), "voice": 1.45},
	{"id": "fee", "name": "Kristallfee", "from": "neu", "weight": "leicht",
		"c1": Color(0.78, 0.45, 0.92), "c2": Color(0.98, 0.70, 0.88), "voice": 1.55},
	{"id": "baer", "name": "Basalt-Bär", "from": "neu", "weight": "schwer",
		"c1": Color(0.36, 0.36, 0.40), "c2": Color(1.0, 0.45, 0.10), "voice": 0.65},
	{"id": "fuchs", "name": "Bernstein-Fuchs", "from": "neu", "weight": "mittel",
		"c1": Color(0.95, 0.55, 0.12), "c2": Color(0.98, 0.93, 0.82), "voice": 1.1},
]

## Karts: Faktoren auf Tempo, Beschleunigung, Lenken, Gewicht (Zuschlag), Drift, Offroad, Mini-Turbo
const KARTS := [
	{"id": "flitzer", "name": "Kieselflitzer", "speed": 0.975, "accel": 1.16, "turn": 1.1, "mass": -0.15,
		"drift": 1.08, "offroad": 1.06, "mt": 1.1, "desc": "leicht und wendig, zieht schnell an"},
	{"id": "renner", "name": "Granitrenner", "speed": 1.0, "accel": 1.0, "turn": 1.0, "mass": 0.0,
		"drift": 1.0, "offroad": 1.0, "mt": 1.0, "desc": "ausgewogen in allem"},
	{"id": "brecher", "name": "Felsbrecher", "speed": 1.03, "accel": 0.87, "turn": 0.9, "mass": 0.35,
		"drift": 0.93, "offroad": 0.95, "mt": 0.92, "desc": "schwer und schnell, schiebt andere weg"},
]

## Grand-Prix-Punkte für die Plätze 1–8
const POINTS := [10, 8, 6, 4, 3, 2, 1, 0]

const TRACK_ORDER := ["wiesen", "schlucht", "stadt", "sterne"]
const CUP_NAME := "Kiesel-Cup"
const LAPS := 3

## Items: Name, Gruppe (ds = Satz der DS-Fassung, reihe = weitere Items der Reihe, eigen = eigene Ideen),
## Verteilung nach Platz: Mitte c (0 = Erster, 1 = Letzter), Breite w, Gewicht g.
## Wirkung siehe SKItems.
const ITEMS := {
	"banane": {"name": "Bananenschale", "group": "ds", "c": 0.0, "w": 0.55, "g": 10.0},
	"banane3": {"name": "3 Bananenschalen", "group": "ds", "c": 0.2, "w": 0.5, "g": 5.0},
	"gruen": {"name": "Prallstein", "group": "ds", "c": 0.1, "w": 0.6, "g": 10.0},
	"gruen3": {"name": "3 Prallsteine", "group": "ds", "c": 0.45, "w": 0.5, "g": 5.0},
	"rot": {"name": "Suchstein", "group": "ds", "c": 0.35, "w": 0.5, "g": 7.0},
	"rot3": {"name": "3 Suchsteine", "group": "ds", "c": 0.6, "w": 0.45, "g": 6.0},
	"stachel": {"name": "Jagdkristall", "group": "ds", "c": 0.88, "w": 0.3, "g": 2.5},
	"falle": {"name": "Fallen-Box", "group": "ds", "c": 0.05, "w": 0.4, "g": 6.0},
	"bombe": {"name": "Laufbombe", "group": "ds", "c": 0.5, "w": 0.45, "g": 4.0},
	"pilz": {"name": "Turbopilz", "group": "ds", "c": 0.55, "w": 0.5, "g": 7.0},
	"pilz3": {"name": "3 Turbopilze", "group": "ds", "c": 0.75, "w": 0.4, "g": 6.0},
	"goldpilz": {"name": "Goldpilz", "group": "ds", "c": 0.85, "w": 0.3, "g": 4.0},
	"stern": {"name": "Glitzerstern", "group": "ds", "c": 0.9, "w": 0.3, "g": 5.0},
	"blitz": {"name": "Schrumpfblitz", "group": "ds", "c": 1.0, "w": 0.25, "g": 3.0},
	"kugel": {"name": "Torpedo", "group": "ds", "c": 1.0, "w": 0.3, "g": 4.0},
	"tinte": {"name": "Tintenkrake", "group": "ds", "c": 0.45, "w": 0.4, "g": 3.0},
	"geist": {"name": "Klau-Geist", "group": "ds", "c": 0.55, "w": 0.45, "g": 2.5},
	"feder": {"name": "Sprungfeder", "group": "reihe", "c": 0.3, "w": 0.5, "g": 2.5},
	"muenze": {"name": "Münzen", "group": "reihe", "c": 0.05, "w": 0.5, "g": 6.0},
	"bananen5": {"name": "Bananenstaude", "group": "reihe", "c": 0.3, "w": 0.5, "g": 2.0},
	"riesenbanane": {"name": "Riesenbanane", "group": "reihe", "c": 0.15, "w": 0.45, "g": 3.0},
	"riesenstein": {"name": "Riesen-Rollstein", "group": "reihe", "c": 0.6, "w": 0.4, "g": 2.0},
	"herz": {"name": "Schutzherz", "group": "reihe", "c": 0.3, "w": 0.4, "g": 2.5},
	"schlepp": {"name": "Schleppdrohne", "group": "reihe", "c": 0.85, "w": 0.35, "g": 3.0},
	"faecher": {"name": "Funkenfächer", "group": "reihe", "c": 0.4, "w": 0.4, "g": 3.0},
	"ei": {"name": "Jagd-Ei", "group": "reihe", "c": 0.45, "w": 0.45, "g": 3.0},
	"riesenpilz": {"name": "Riesenpilz", "group": "reihe", "c": 0.8, "w": 0.35, "g": 3.0},
	"beben": {"name": "Bebenblock", "group": "reihe", "c": 0.85, "w": 0.3, "g": 2.0},
	"wolke": {"name": "Gewitterwolke", "group": "reihe", "c": 0.4, "w": 0.45, "g": 2.5},
	"glut": {"name": "Glutblüte", "group": "reihe", "c": 0.4, "w": 0.45, "g": 3.0},
	"schweif": {"name": "Wedelschweif", "group": "reihe", "c": 0.3, "w": 0.4, "g": 2.5},
	"sieben": {"name": "Siebenerkreis", "group": "reihe", "c": 0.65, "w": 0.35, "g": 2.0},
	"bumerang": {"name": "Bumerang", "group": "reihe", "c": 0.35, "w": 0.45, "g": 3.0},
	"schnapp": {"name": "Schnappkraut", "group": "reihe", "c": 0.55, "w": 0.4, "g": 2.5},
	"horn": {"name": "Druckhorn", "group": "reihe", "c": 0.15, "w": 0.45, "g": 3.0},
	"acht": {"name": "Achterkreis", "group": "reihe", "c": 0.85, "w": 0.3, "g": 1.5},
	"muenzstein": {"name": "Münzstein", "group": "reihe", "c": 0.3, "w": 0.45, "g": 3.0},
	"frost": {"name": "Frostblüte", "group": "reihe", "c": 0.45, "w": 0.4, "g": 2.5},
	"hammer": {"name": "Wurfhammer", "group": "reihe", "c": 0.45, "w": 0.4, "g": 2.5},
	"besen": {"name": "Zauberbesen", "group": "reihe", "c": 0.7, "w": 0.35, "g": 2.0},
	"funken": {"name": "Funkenstein", "group": "eigen", "c": 0.35, "w": 0.45, "g": 3.0},
	"kies": {"name": "Kieselspur", "group": "eigen", "c": 0.1, "w": 0.45, "g": 3.0},
	"tausch": {"name": "Platztausch-Rune", "group": "eigen", "c": 0.8, "w": 0.35, "g": 2.0},
	"lawine": {"name": "Felslawine", "group": "eigen", "c": 0.8, "w": 0.35, "g": 2.0},
	"sturm": {"name": "Sturmstein", "group": "eigen", "c": 0.7, "w": 0.4, "g": 2.0},
}

## Items, die den Führenden treffen oder überholen lassen: nie für die vorderen Plätze
const FRONT_FORBIDDEN := ["stachel", "blitz", "tausch", "lawine", "kugel", "schlepp", "beben", "besen"]
## Items, von denen nur eines gleichzeitig im Rennen wirken darf
const UNIQUE_ACTIVE := ["stachel", "blitz", "beben", "lawine", "sturm", "besen"]


static func char_def(id: String) -> Dictionary:
	for c: Dictionary in CHARS:
		if c["id"] == id:
			return c
	return CHARS[0]


static func kart_def(id: String) -> Dictionary:
	for k: Dictionary in KARTS:
		if k["id"] == id:
			return k
	return KARTS[1]


static func class_def(id: String) -> Dictionary:
	for c: Dictionary in CLASSES:
		if c["id"] == id:
			return c
	return CLASSES[2]


## Fahrwerte aus Fahrer, Kart und Klasse.
static func stats(char_id: String, kart_id: String, class_id: String) -> Dictionary:
	var ch := char_def(char_id)
	var kt := kart_def(kart_id)
	var cl := class_def(class_id)
	var wc: Dictionary = WEIGHT_CLASS[ch["weight"]]
	var speed := BASE_SPEED * float(cl["speed"]) * float(wc["speed"]) * float(kt["speed"])
	return {
		"vmax": speed,
		"accel": BASE_ACCEL * float(wc["accel"]) * float(kt["accel"]) * lerpf(1.0, float(cl["speed"]), 0.5),
		"turn": BASE_TURN * float(wc["turn"]) * float(kt["turn"]),
		"mass": float(wc["mass"]) + float(kt["mass"]),
		"drift": float(kt["drift"]),
		"offroad": 0.55 * float(wc["offroad"]) * float(kt["offroad"]),
		"mt": float(kt["mt"]),
	}


## Anzeige-Werte 0..1 für die Auswahl (Tempo, Beschleunigung, Gewicht, Lenken, Drift, Offroad).
static func display_stats(char_id: String, kart_id: String) -> Array:
	var s := stats(char_id, kart_id, "150")
	return [
		["Tempo", clampf((s["vmax"] / BASE_SPEED - 0.93) / 0.14, 0.05, 1.0)],
		["Beschleunigung", clampf((s["accel"] / BASE_ACCEL - 0.7) / 0.7, 0.05, 1.0)],
		["Gewicht", clampf((s["mass"] - 0.8) / 1.3, 0.05, 1.0)],
		["Lenken", clampf((s["turn"] / BASE_TURN - 0.78) / 0.45, 0.05, 1.0)],
		["Drift", clampf((s["drift"] - 0.85) / 0.3, 0.05, 1.0)],
		["Offroad", clampf((s["offroad"] / 0.55 - 0.88) / 0.24, 0.05, 1.0)],
	]


static func item_name(id: String) -> String:
	return str(ITEMS[id]["name"]) if ITEMS.has(id) else ""


static func item_ids() -> Array:
	return ITEMS.keys()
