class_name SLCars
extends RefCounted
## Fahrzeugdaten von Schlidderstein: acht erfundene Hecktriebler (sechs Drifter, zwei Spaßautos), ihre
## Lackierungen und die Regler der Abstimmung. Reine Daten, läuft ohne Szenenknoten.
##
## Leistung in PS, Drehmoment in Nm, Masse in kg, Längen in m. „curve“ ist die Drehmomentkurve von 0 bis zur
## Höchstdrehzahl in gleichen Schritten (Anteil am größten Drehmoment). „diff“: Sperrwert 0–1, 1 = verschweißt.

const ORDER: Array[String] = ["kiesel", "feldspat", "transporter", "kei", "rotor", "granit", "basalt", "obsidian"]

const CARS := {
	"kiesel": {
		"name": "Kiesel 86", "info": "Leicht, wenig Leistung, ehrlich. Hier lernt man Schwung mitzunehmen.",
		"typ": "Coupé der 80er", "motor": "1,6 l Vierzylinder", "ps": 130, "nm": 150, "kg": 950, "vorn": 0.53,
		"gears": [3.59, 2.02, 1.38, 1.0, 0.86], "final": 4.9, "idle": 900, "red": 7600, "turbo": 0.0, "lag": 0.0,
		"curve": [0.45, 0.62, 0.76, 0.86, 0.94, 1.0, 0.98, 0.9, 0.76], "ie": 0.12, "diff": 0.45, "coast": 0.3,
		"lock": 45.0, "rate": 125.0, "base": 2.40, "track": 1.42, "h": 0.46, "r": 0.295, "len": 4.18, "wid": 1.63,
		"cd": 0.62, "mu_f": 1.0, "mu_r": 0.86, "fk": 1.75, "fh": 1.8, "ton": "r4", "farbe": Color8(236, 236, 230),
		"werte": [0.27, 0.9, 0.55, 0.85, 0.65, 0.75], "frei": 0},
	"feldspat": {
		"name": "Feldspat S", "info": "Das Arbeitstier der Driftszene: Turbo-Schub, gutmütig, viel Lenkwinkel.",
		"typ": "Turbo-Coupé der 90er", "motor": "2,0 l Vierzylinder, Turbo", "ps": 220, "nm": 280, "kg": 1240, "vorn": 0.55,
		"gears": [3.32, 1.9, 1.31, 1.0, 0.76], "final": 4.1, "idle": 850, "red": 7300, "turbo": 0.42, "lag": 0.55,
		"curve": [0.4, 0.55, 0.75, 0.95, 1.0, 1.0, 0.95, 0.84, 0.66], "ie": 0.15, "diff": 0.55, "coast": 0.35,
		"lock": 50.0, "rate": 135.0, "base": 2.525, "track": 1.48, "h": 0.47, "r": 0.31, "len": 4.5, "wid": 1.73,
		"cd": 0.64, "mu_f": 1.02, "mu_r": 0.9, "fk": 1.8, "fh": 1.85, "ton": "t4", "farbe": Color8(48, 96, 190),
		"werte": [0.46, 0.7, 0.7, 0.8, 0.7, 0.8], "frei": 0},
	"transporter": {
		"name": "Schotter-Transporter", "info": "Kastenwagen mit verschweißtem Differential. Wankt, dampft und rutscht trotzdem.",
		"typ": "Kastenwagen (Spaßauto)", "motor": "2,5 l Diesel, Turbo", "ps": 150, "nm": 350, "kg": 1900, "vorn": 0.5,
		"gears": [4.1, 2.35, 1.5, 1.0, 0.78], "final": 4.4, "idle": 750, "red": 4900, "turbo": 0.4, "lag": 0.7,
		"curve": [0.5, 0.7, 0.95, 1.0, 1.0, 0.95, 0.86, 0.74, 0.55], "ie": 0.3, "diff": 1.0, "coast": 1.0,
		"lock": 40.0, "rate": 105.0, "base": 2.95, "track": 1.62, "h": 0.68, "r": 0.33, "len": 4.95, "wid": 1.9,
		"cd": 1.05, "mu_f": 0.98, "mu_r": 0.8, "fk": 1.7, "fh": 1.75, "ton": "di", "farbe": Color8(240, 240, 240),
		"werte": [0.31, 0.25, 0.45, 0.6, 0.4, 0.95], "frei": 0},
	"kei": {
		"name": "Kiesflitzer Kei", "info": "Winziger Pritschenwagen mit Mittelmotor. Dreht sich, bevor man blinzelt.",
		"typ": "Mini-Pritschenwagen (Spaßauto)", "motor": "0,66 l Dreizylinder, Turbo", "ps": 64, "nm": 90, "kg": 750, "vorn": 0.45,
		"gears": [4.2, 2.5, 1.65, 1.16, 0.9], "final": 5.6, "idle": 1000, "red": 8200, "turbo": 0.3, "lag": 0.35,
		"curve": [0.45, 0.6, 0.78, 0.92, 1.0, 0.98, 0.9, 0.8, 0.66], "ie": 0.07, "diff": 1.0, "coast": 1.0,
		"lock": 42.0, "rate": 135.0, "base": 1.95, "track": 1.3, "h": 0.52, "r": 0.265, "len": 3.35, "wid": 1.46,
		"cd": 0.8, "mu_f": 0.96, "mu_r": 0.72, "fk": 1.8, "fh": 1.85, "ton": "i3", "farbe": Color8(244, 214, 70),
		"werte": [0.13, 1.0, 0.5, 0.4, 1.0, 1.0], "frei": 100_000},
	"rotor": {
		"name": "Rotor RX", "info": "Kreiskolben, genau mittig ausbalanciert. Dreht hoch und reagiert auf jeden Zucker.",
		"typ": "Kreiskolben-Sportwagen der 90er", "motor": "Kreiskolben, Biturbo", "ps": 255, "nm": 300, "kg": 1280, "vorn": 0.5,
		"gears": [3.48, 2.01, 1.39, 1.0, 0.72], "final": 4.1, "idle": 950, "red": 8300, "turbo": 0.35, "lag": 0.4,
		"curve": [0.35, 0.5, 0.7, 0.88, 0.96, 1.0, 0.98, 0.88, 0.7], "ie": 0.1, "diff": 0.6, "coast": 0.4,
		"lock": 52.0, "rate": 140.0, "base": 2.425, "track": 1.5, "h": 0.44, "r": 0.31, "len": 4.29, "wid": 1.76,
		"cd": 0.58, "mu_f": 1.04, "mu_r": 0.92, "fk": 1.9, "fh": 1.95, "ton": "wk", "farbe": Color8(206, 44, 38),
		"werte": [0.53, 0.68, 0.75, 0.6, 0.85, 0.85], "frei": 250_000},
	"granit": {
		"name": "Granit GT", "info": "Kräftiger Reihensechser ohne Turbo. Hängt sauber am Gas und bleibt berechenbar.",
		"typ": "Sportcoupé der 2000er", "motor": "3,2 l Reihensechser", "ps": 340, "nm": 365, "kg": 1450, "vorn": 0.51,
		"gears": [4.23, 2.53, 1.67, 1.23, 1.0, 0.83], "final": 3.62, "idle": 850, "red": 8000, "turbo": 0.0, "lag": 0.0,
		"curve": [0.55, 0.7, 0.82, 0.91, 0.97, 1.0, 0.98, 0.93, 0.8], "ie": 0.18, "diff": 0.6, "coast": 0.4,
		"lock": 55.0, "rate": 140.0, "base": 2.73, "track": 1.52, "h": 0.46, "r": 0.33, "len": 4.49, "wid": 1.78,
		"cd": 0.66, "mu_f": 1.06, "mu_r": 0.98, "fk": 1.9, "fh": 1.95, "ton": "r6", "farbe": Color8(120, 126, 138),
		"werte": [0.71, 0.52, 0.8, 0.75, 0.7, 0.85], "frei": 400_000},
	"basalt": {
		"name": "Basalt V8", "info": "Drehmoment in jeder Lebenslage. Qualmt schon im dritten Gang.",
		"typ": "Muscle-Coupé der 2000er", "motor": "5,0 l V8", "ps": 420, "nm": 530, "kg": 1650, "vorn": 0.54,
		"gears": [3.66, 2.43, 1.69, 1.32, 1.0, 0.65], "final": 3.55, "idle": 750, "red": 7000, "turbo": 0.0, "lag": 0.0,
		"curve": [0.65, 0.8, 0.9, 0.96, 1.0, 1.0, 0.95, 0.85, 0.7], "ie": 0.24, "diff": 0.75, "coast": 0.75,
		"lock": 55.0, "rate": 130.0, "base": 2.72, "track": 1.58, "h": 0.5, "r": 0.345, "len": 4.77, "wid": 1.88,
		"cd": 0.75, "mu_f": 1.03, "mu_r": 0.98, "fk": 1.75, "fh": 1.8, "ton": "v8", "farbe": Color8(240, 130, 30),
		"werte": [0.87, 0.38, 0.8, 0.65, 0.65, 0.95], "frei": 800_000},
	"obsidian": {
		"name": "Obsidian R", "info": "Winkelumbau bis 62° und Turbodruck ohne Ende. Verzeiht wenig, belohnt alles.",
		"typ": "Spitzensportler der 2000er", "motor": "3,0 l Reihensechser, Turbo", "ps": 480, "nm": 560, "kg": 1420, "vorn": 0.53,
		"gears": [3.83, 2.36, 1.69, 1.31, 1.0, 0.79], "final": 3.46, "idle": 850, "red": 7600, "turbo": 0.45, "lag": 0.8,
		"curve": [0.35, 0.5, 0.7, 0.9, 1.0, 1.0, 0.98, 0.9, 0.75], "ie": 0.17, "diff": 0.7, "coast": 0.5,
		"lock": 62.0, "rate": 155.0, "base": 2.55, "track": 1.54, "h": 0.45, "r": 0.335, "len": 4.51, "wid": 1.81,
		"cd": 0.66, "mu_f": 1.1, "mu_r": 1.06, "fk": 2.0, "fh": 2.0, "ton": "t6", "farbe": Color8(34, 30, 44),
		"werte": [1.0, 0.55, 1.0, 0.5, 0.9, 1.0], "frei": 1_500_000},
}

const WERT_NAMES: Array[String] = ["Leistung", "Leichtbau", "Lenkwinkel", "Gutmütigkeit", "Drehfreude", "Spaß"]

## Regler der Abstimmung: Schlüssel, Name, kleinster/größter Wert, Schritt, Hinweis. 0 = Werkseinstellung.
const TUNE := [
	["lock", "Lenkwinkel", -5, 5, "Mehr Winkel fängt größere Drifts, macht die Lenkung aber nervöser."],
	["acker", "Ackermann", -5, 5, "Plus: das innere Rad lenkt stärker ein. Minus: beide Räder stehen parallel, ruhiger im Drift."],
	["diff", "Sperrwert", -5, 5, "Mehr Sperre lässt beide Hinterräder zugleich durchdrehen."],
	["bias", "Bremsbalance", -5, 5, "Plus: mehr Bremse vorn, stabil. Minus: mehr hinten, das Heck kommt beim Anbremsen."],
	["pf", "Reifendruck vorn", -5, 5, "Weniger Druck: mehr Grip vorn, trägere Lenkung."],
	["pr", "Reifendruck hinten", -5, 5, "Mehr Druck: weniger Grip hinten, das Heck rutscht leichter."],
	["sf", "Federhärte vorn", -5, 5, "Weich: mehr Gewichtsverlagerung. Hart: direkter."],
	["sr", "Federhärte hinten", -5, 5, "Hart: das Heck bricht früher aus."],
	["arb", "Stabilisatoren", -5, 5, "Plus: hinten steifer, dreht lieber ein. Minus: vorn steifer, untersteuert eher."],
	["final", "Achsübersetzung", -5, 5, "Plus: kürzer, mehr Zug und Drehzahl. Minus: länger, mehr Tempo je Gang."],
]

## Lackierungen je Auto: 0 = Grundfarbe, 1–5 freischaltbar. Dekor siehe Lack-Shader in sl_art.gd.
const PAINTS := [
	{"name": "Werkslack", "dekor": 0},
	{"name": "Rallyestreifen", "dekor": 1, "a": Color8(240, 240, 236), "b": Color8(208, 40, 36)},
	{"name": "Startnummer", "dekor": 2, "a": Color8(36, 128, 84), "b": Color8(245, 240, 220)},
	{"name": "Flammen", "dekor": 3, "a": Color8(26, 26, 30), "b": Color8(255, 122, 24)},
	{"name": "Zweifarbig", "dekor": 4, "a": Color8(240, 242, 244), "b": Color8(24, 26, 30)},
	{"name": "Inselwagen", "dekor": 5, "a": Color8(30, 176, 196), "b": Color8(255, 214, 82)},
]


static func get_car(id: String) -> Dictionary:
	return CARS.get(id, CARS["kiesel"])


static func default_tune() -> Dictionary:
	var t := {}
	for r: Array in TUNE:
		t[str(r[0])] = 0
	return t
