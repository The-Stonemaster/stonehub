class_name GGDefs
extends RefCounted
## Daten von Goldgestein: Fahrzeuge (vier Arten, je drei Größen), Schürffelder, Stufen der Waschanlage,
## Ausbauten der Automatik, Preise und Texte. Beschreibung: spezifikation/goldgestein.md (Projekt „Vibedeck“).
##
## Einheiten: Meter, Sekunden, Kilogramm, Newton; Volumen in m³ (lose Schüttung), Gold in Gramm, Geld in Euro.
## Lokale Achsen der Fahrzeuge: x rechts, y oben, −z vorne (wie Godot).

const RHO := 1800.0            ## Schüttdichte lose (kg/m³) – Kies, Abraum und Waschberge
const GOLD_PRICE := 92.0       ## Grundpreis €/g; der Kurs schwankt langsam um ±15 %
const START_MONEY := 12000

## Lose Arten (Farbe im Gelände, Anzeige im Löffel)
enum Kind { ABRAUM, KIES, WASCH }
const KIND_NAMES := ["Abraum", "Goldkies", "Waschberge"]

## Grabwiderstand (N je m² Schnittfläche) – lose Masse, gewachsener Abraum; Goldkies je Schürffeld
const K_LOOSE := 45000.0
const K_ABRAUM := 150000.0
const K_FELS := 4.0e6          ## Fels lässt sich nicht graben (Hydraulik bleibt stehen)

## Schürffelder: Mittelpunkt (x, z), Halbachsen, Drehung, Abraum- und Kiesdicke, Gehalt (g/m³ im Mittel,
## zum Fels hin reicher), Härte des Kieses (N/m²), Preis. Feld 1 gehört dir von Anfang an.
const CLAIMS := [
	{"id": 1, "name": "Bachrinne", "c": Vector2(1, 19), "r": Vector2(9, 18), "rot": 0.35,
		"abraum": 0.5, "kies": 1.4, "grade": 12.0, "k": 190000.0, "price": 0,
		"info": "Altes Bachbett neben der Anlage. Wenig Abraum, weicher Kies."},
	{"id": 2, "name": "Unterer Boden", "c": Vector2(-30, 32), "r": Vector2(17, 13), "rot": -0.4,
		"abraum": 1.2, "kies": 1.8, "grade": 20.0, "k": 230000.0, "price": 30000,
		"info": "Talboden im Süden. Etwas mehr Abraum, gleichmäßiger Kies."},
	{"id": 3, "name": "Westterrasse", "c": Vector2(-74, -4), "r": Vector2(9, 24), "rot": 0.0,
		"abraum": 2.0, "kies": 2.0, "grade": 32.0, "k": 280000.0, "price": 120000,
		"info": "Alte Flussterrasse auf der Westbank. Über die Rampe erreichbar."},
	{"id": 4, "name": "Tiefe Rinne", "c": Vector2(-14, -34), "r": Vector2(22, 9), "rot": 0.15,
		"abraum": 3.0, "kies": 2.4, "grade": 50.0, "k": 340000.0, "price": 450000,
		"info": "Tief eingeschnittene Urrinne. Fester Kies – ein großer Bagger hilft."},
	{"id": 5, "name": "Goldader", "c": Vector2(4, -74), "r": Vector2(20, 7), "rot": -0.1,
		"abraum": 4.0, "kies": 2.0, "grade": 80.0, "k": 420000.0, "price": 1400000,
		"info": "Spalten im Fels auf der Nordbank. Sehr harter Kies, sehr reich."},
]

## Waschanlage: Durchsatz (m³/h), Aufgabebunker (m³), Ausbeute, Fassung der Rinne (g), Preis
const PLANTS := [
	{"level": 1, "name": "Rinnenwäsche", "rate": 25.0, "hopper": 5.0, "recovery": 0.72, "sluice": 450.0, "price": 0,
		"info": "Rüttelrost über einer langen Waschrinne. Klein, aber zuverlässig."},
	{"level": 2, "name": "Siebanlage", "rate": 55.0, "hopper": 9.0, "recovery": 0.76, "sluice": 1400.0, "price": 32000,
		"info": "Schüttelsieb mit zwei Rinnen. Doppelter Durchsatz."},
	{"level": 3, "name": "Trommelanlage", "rate": 120.0, "hopper": 16.0, "recovery": 0.80, "sluice": 4500.0, "price": 170000,
		"info": "Waschtrommel mit Sprühdüsen und drei Rinnen."},
	{"level": 4, "name": "Großanlage", "rate": 250.0, "hopper": 28.0, "recovery": 0.83, "sluice": 14000.0, "price": 950000,
		"info": "Zwei Trommeln, großer Bunker, lange Rinnenfelder."},
]

## Ausbauten der Waschanlage (Automatik und Verfahren). req: nötige Anlagenstufe bzw. vorheriger Ausbau.
const UPGRADES := [
	{"id": "matten", "name": "Rinnenmatten", "price": 3000, "req_level": 1, "req": "",
		"info": "Gerippte Matten halten Feingold besser fest: Ausbeute +5 %."},
	{"id": "fuellstand", "name": "Füllstandsautomatik", "price": 4500, "req_level": 1, "req": "",
		"info": "Die Anlage startet von selbst, sobald Material im Bunker liegt, und stoppt, wenn er leer ist."},
	{"id": "haldenband2", "name": "Langes Haldenband", "price": 9000, "req_level": 1, "req": "",
		"info": "Wirft die Waschberge weiter und höher ab – die Halde fasst viel mehr, bevor sie das Band erreicht."},
	{"id": "rinnenauto", "name": "Rinnen-Automatik", "price": 14000, "req_level": 1, "req": "fuellstand",
		"info": "Leert die Rinne von selbst, bevor sie voll ist. Das Gold landet im Tresor."},
	{"id": "vorrat", "name": "Vorratsbunker", "price": 22000, "req_level": 1, "req": "fuellstand",
		"info": "Großer Bunker an der Kippbühne (40 m³) mit Zuteilband: füttert die Anlage gleichmäßig, während du gräbst."},
	{"id": "schwenkband", "name": "Schwenk-Haldenband", "price": 60000, "req_level": 2, "req": "haldenband2",
		"info": "Das Haldenband schwenkt langsam hin und her und verteilt die Waschberge über einen Bogen."},
	{"id": "goldraum", "name": "Goldraum mit Rütteltisch", "price": 85000, "req_level": 2, "req": "rinnenauto",
		"info": "Trennt Feingold aus dem Konzentrat: Ausbeute +5 %."},
	{"id": "grossbunker", "name": "Großbunker", "price": 140000, "req_level": 3, "req": "vorrat",
		"info": "Vergrößert den Vorratsbunker auf 150 m³ mit doppelt so schnellem Zuteilband."},
	{"id": "feinrinne", "name": "Feinkornrinnen", "price": 320000, "req_level": 3, "req": "goldraum",
		"info": "Zusätzliche Rinnen für feinstes Gold: Ausbeute +4 %."},
]

## Fahrzeuge. type: bagger, kipper, lader, raupe. Gemeinsam: Masse, Maße der Kollisionskörper, Antrieb.
## cab_at: Mitte des Kabinenbodens, nose: Vorderkante des Fahrgestells, cyl: Lager des Kippzylinders am Rahmen und an
## der Mulde (x > 0: zwei Zylinder). Daraus baut tools/modelle/fahrzeuge.py auch die Modelle; danach dort neu bauen.
## Räder: y = 0 ist die Achshöhe, bei Ketten die Unterkante.
## Werte an echten Maschinen der jeweiligen Klasse angelehnt (nicht exakt).
const VEHICLES := {
	# --- Bagger (Kettenbagger, ISO-Steuerung) ---
	"b5": {"type": "bagger", "sc": 0.585, "name": "Kompaktbagger B5", "price": 26000, "size": 0,
		"info": "5 t, Löffel 0,25 m³. Wendig, für den Anfang.",
		"track_w": 0.35},
	"b22": {"type": "bagger", "sc": 1.0, "name": "Kettenbagger B22", "price": 55000, "size": 1,
		"info": "22 t, Löffel 1,2 m³. Das Arbeitstier im Steinbruch.",
		"track_w": 0.6},
	"b60": {"type": "bagger", "sc": 1.45, "name": "Großbagger B60", "price": 420000, "size": 2,
		"info": "60 t, Löffel 3,8 m³. Reißt auch harten Kies.",
		"track_w": 0.87},
	# --- Muldenkipper ---
	"d3": {"type": "kipper", "name": "Dumper D3", "price": 16000, "size": 0,
		"info": "Vorderkipper mit Knicklenkung, 3 m³. Kippt nach vorne.",
		"mass": 4300.0, "wheelbase": 2.2, "track": 1.65, "wheel_r": 0.55, "wheel_w": 0.4, "axles": [-1.15, 1.05],
		"drive": [1, 1], "steer_mode": "knick", "max_steer": 0.6, "steer_rate": 1.1, "hinge_z": -0.15,
		"bed": {"pos": Vector3(0, 0.8, -1.55), "size": Vector3(1.75, 0.75, 1.9), "cell": 0.25, "tip": "vorne",
			"hinge": Vector3(0, 0.52, -2.42), "max_angle": 1.45, "rate": 0.75,
			"cyl": [Vector3(0, 0.12, -0.42), Vector3(0, 0.62, -1.3)]},
		"cap": 3.0, "engine": {"kw": 40.0, "nm": 230.0, "idle": 850.0, "max": 2600.0},
		"gears": [3.6, 1.9, 1.0], "final": 18.0, "top_kmh": 25.0, "nose": -1.75,
		"cab": Vector3(1.15, 1.5, 1.2), "cab_at": Vector3(0, 0.3, 0.58)},
	"k25": {"type": "kipper", "name": "Knicklenker K25", "price": 70000, "size": 1,
		"info": "Knickgelenkter Muldenkipper, 6×6, 14 m³.",
		"mass": 22000.0, "wheelbase": 5.1, "track": 2.35, "wheel_r": 0.8, "wheel_w": 0.62, "axles": [-2.55, 1.85, 3.55],
		"drive": [1, 1, 1], "steer_mode": "knick", "max_steer": 0.72, "steer_rate": 0.7, "hinge_z": -1.2,
		"bed": {"pos": Vector3(0, 1.2, 1.95), "size": Vector3(2.75, 1.35, 5.3), "cell": 0.4, "tip": "hinten",
			"hinge": Vector3(0, 0.78, 4.5), "max_angle": 1.2, "rate": 0.11,
			"cyl": [Vector3(1.56, 0.42, 0.1), Vector3(1.56, 1.66, 1.7)]},
		"cap": 14.0, "engine": {"kw": 235.0, "nm": 1600.0, "idle": 700.0, "max": 2100.0},
		"gears": [4.8, 3.2, 2.1, 1.45, 1.0, 0.78], "final": 27.0, "top_kmh": 50.0, "nose": -4.9,
		"cab": Vector3(1.8, 1.75, 1.7), "cab_at": Vector3(0, 1.1, -2.55)},
	"m60": {"type": "kipper", "name": "Muldenkipper M60", "price": 480000, "size": 2,
		"info": "Starrer Schwerlastkipper, 60 t Nutzlast, 35 m³.",
		"mass": 45000.0, "wheelbase": 4.4, "track": 3.3, "wheel_r": 1.06, "wheel_w": 0.85, "axles": [-2.35, 2.05],
		"drive": [0, 1], "steer_mode": "vorne", "max_steer": 0.62, "steer_rate": 0.65, "hinge_z": 0.0,
		"bed": {"pos": Vector3(0, 1.8, 0.95), "size": Vector3(4.35, 1.6, 6.7), "cell": 0.5, "tip": "hinten",
			"hinge": Vector3(0, 1.2, 3.75), "max_angle": 1.05, "rate": 0.07,
			"cyl": [Vector3(0.5, 0.35, -0.45), Vector3(0.5, 1.5, 1.35)]},
		"cap": 35.0, "engine": {"kw": 520.0, "nm": 3300.0, "idle": 650.0, "max": 2000.0},
		"gears": [4.6, 3.3, 2.4, 1.75, 1.3, 1.0], "final": 31.0, "top_kmh": 55.0, "nose": -4.2,
		"cab": Vector3(1.6, 1.8, 1.7), "cab_at": Vector3(-1.2, 1.95, -3.32)},
	# --- Radlader ---
	"l1": {"type": "lader", "name": "Kompaktlader L1", "price": 18000, "size": 0,
		"info": "Kleiner Radlader, Schaufel 0,9 m³. Füttert die Anlage vom Haufen.",
		"mass": 4800.0, "wheelbase": 1.95, "track": 1.45, "wheel_r": 0.5, "wheel_w": 0.4, "axles": [-0.97, 0.97],
		"drive": [1, 1], "steer_mode": "knick", "max_steer": 0.7, "steer_rate": 1.1, "hinge_z": 0.0,
		"arm_pivot": Vector3(0, 1.00, -0.35), "arm_len": 2.05, "bucket_w": 1.85, "bucket_cap": 0.9, "bucket_d": 0.85,
		"arm_rate": 0.65, "tilt_rate": 1.25, "lift_force": 32000.0, "breakout": 38000.0,
		"engine": {"kw": 45.0, "nm": 230.0, "idle": 900.0, "max": 2600.0},
		"gears": [3.0, 1.6, 1.0], "final": 17.0, "top_kmh": 20.0, "cab": Vector3(1.15, 1.5, 1.25), "cab_at": Vector3(0, 0.42, 0.42)},
	"l4": {"type": "lader", "name": "Radlader L4", "price": 95000, "size": 1,
		"info": "Mittlerer Radlader, Schaufel 3,5 m³.",
		"mass": 15500.0, "wheelbase": 3.1, "track": 2.05, "wheel_r": 0.78, "wheel_w": 0.6, "axles": [-1.55, 1.55],
		"drive": [1, 1], "steer_mode": "knick", "max_steer": 0.7, "steer_rate": 0.8, "hinge_z": 0.0,
		"arm_pivot": Vector3(0, 1.57, -0.6), "arm_len": 3.05, "bucket_w": 2.75, "bucket_cap": 3.5, "bucket_d": 1.3,
		"arm_rate": 0.5, "tilt_rate": 0.95, "lift_force": 120000.0, "breakout": 140000.0,
		"engine": {"kw": 145.0, "nm": 900.0, "idle": 800.0, "max": 2200.0},
		"gears": [3.8, 2.1, 1.25, 0.8], "final": 22.0, "top_kmh": 38.0, "cab": Vector3(1.45, 1.65, 1.55), "cab_at": Vector3(0, 0.85, 0.62)},
	"l9": {"type": "lader", "name": "Großradlader L9", "price": 390000, "size": 2,
		"info": "Großer Radlader, Schaufel 8 m³.",
		"mass": 35000.0, "wheelbase": 3.75, "track": 2.55, "wheel_r": 1.0, "wheel_w": 0.8, "axles": [-1.9, 1.85],
		"drive": [1, 1], "steer_mode": "knick", "max_steer": 0.68, "steer_rate": 0.65, "hinge_z": 0.0,
		"arm_pivot": Vector3(0, 1.95, -0.75), "arm_len": 3.7, "bucket_w": 3.65, "bucket_cap": 8.0, "bucket_d": 1.65,
		"arm_rate": 0.42, "tilt_rate": 0.8, "lift_force": 290000.0, "breakout": 300000.0,
		"engine": {"kw": 300.0, "nm": 2000.0, "idle": 700.0, "max": 2100.0},
		"gears": [3.9, 2.2, 1.3, 0.85], "final": 23.0, "top_kmh": 36.0, "cab": Vector3(1.6, 1.8, 1.75), "cab_at": Vector3(0, 1.15, 0.7)},
	# --- Planierraupen ---
	"r7": {"type": "raupe", "name": "Planierraupe R7", "price": 22000, "size": 0,
		"info": "Kleine Raupe, Schild 2,6 m. Schiebt Abraum und Waschberge.",
		"mass": 8500.0, "track_gauge": 1.6, "track_len": 2.15, "track_w": 0.45, "track_h": 0.6,
		"body": Vector3(1.6, 1.0, 3.0), "body_y": 0.55, "cab": Vector3(1.25, 1.5, 1.3), "cab_at": Vector3(0, 0.95, 0.4),
		"blade_w": 2.6, "blade_h": 0.95, "blade_z": -2.05, "blade_lift": [-0.35, 0.75], "blade_rate": 0.45,
		"blade_force": 70000.0, "track_speed": 2.7, "track_force": 52000.0, "engine_kw": 60.0},
	"r18": {"type": "raupe", "name": "Planierraupe R18", "price": 110000, "size": 1,
		"info": "Mittlere Raupe, Schild 3,6 m.",
		"mass": 20000.0, "track_gauge": 2.0, "track_len": 2.85, "track_w": 0.56, "track_h": 0.85,
		"body": Vector3(2.0, 1.35, 4.0), "body_y": 0.75, "cab": Vector3(1.45, 1.6, 1.5), "cab_at": Vector3(0, 1.4, 0.6),
		"blade_w": 3.6, "blade_h": 1.3, "blade_z": -2.75, "blade_lift": [-0.45, 1.0], "blade_rate": 0.4,
		"blade_force": 170000.0, "track_speed": 3.0, "track_force": 125000.0, "engine_kw": 130.0},
	"r45": {"type": "raupe", "name": "Planierraupe R45", "price": 460000, "size": 2,
		"info": "Große Raupe, Schild 4,6 m. Räumt ganze Halden.",
		"mass": 48000.0, "track_gauge": 2.5, "track_len": 3.6, "track_w": 0.7, "track_h": 1.1,
		"body": Vector3(2.6, 1.7, 5.0), "body_y": 1.0, "cab": Vector3(1.6, 1.8, 1.7), "cab_at": Vector3(0, 1.9, 0.8),
		"blade_w": 4.6, "blade_h": 1.8, "blade_z": -3.45, "blade_lift": [-0.6, 1.3], "blade_rate": 0.35,
		"blade_force": 420000.0, "track_speed": 3.0, "track_force": 300000.0, "engine_kw": 300.0},
}

const TYPE_ORDER := ["bagger", "kipper", "lader", "raupe"]
const TYPE_NAMES := {"bagger": "Bagger", "kipper": "Muldenkipper", "lader": "Radlader", "raupe": "Planierraupe"}
const VEHICLE_ORDER := ["b5", "b22", "b60", "d3", "k25", "m60", "l1", "l4", "l9", "r7", "r18", "r45"]
const START_VEHICLES := ["b5", "d3"]

## Lackfarbe je Art (der Bagger hat seine in GGMats)
const PAINT := {
	"kipper": Color(0.95, 0.66, 0.05),
	"lader": Color(0.93, 0.50, 0.03),
	"raupe": Color(0.94, 0.61, 0.04),
}


static func vehicle(id: String) -> Dictionary:
	return VEHICLES.get(id, {})


static func claim(id: int) -> Dictionary:
	for c: Dictionary in CLAIMS:
		if int(c["id"]) == id:
			return c
	return {}


static func plant(level: int) -> Dictionary:
	return PLANTS[clampi(level, 1, PLANTS.size()) - 1]


static func upgrade(id: String) -> Dictionary:
	for u: Dictionary in UPGRADES:
		if str(u["id"]) == id:
			return u
	return {}


## Geld mit Tausenderpunkten: 1234567 → "1.234.567 €"
static func money(v: float) -> String:
	var neg := v < 0.0
	var s := str(int(roundf(absf(v))))
	var out := ""
	var n := s.length()
	for i in n:
		out += s[i]
		var left := n - 1 - i
		if left > 0 and left % 3 == 0:
			out += "."
	return ("−" if neg else "") + out + " €"


## Gramm: 1234,5 → "1.234,5 g", ab 10 kg in kg
static func grams(g: float) -> String:
	if g >= 10000.0:
		return ("%.2f kg" % (g / 1000.0)).replace(".", ",")
	var whole := int(floorf(g))
	var tenth := int(floorf((g - whole) * 10.0 + 0.0001))
	var s := str(whole)
	var out := ""
	var n := s.length()
	for i in n:
		out += s[i]
		var left := n - 1 - i
		if left > 0 and left % 3 == 0:
			out += "."
	return "%s,%d g" % [out, tenth]


## Zahl mit Komma: 3.25 → "3,3" (eine Nachkommastelle)
static func num1(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")
