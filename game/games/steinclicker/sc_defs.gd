class_name SCDefs
extends RefCounted
## Steinclicker – alle Spieldaten: Gebäude, Upgrades, Erbe (Urgestein), Erfolge, Goldstein-Effekte,
## Zahlenformat. Die Listen werden beim ersten Zugriff einmal erzeugt (ensure()).
##
## Schlüssel („key“) sind dauerhaft – sie stehen in den Spielständen. Nie umbenennen, nur ergänzen.

const COST_GROWTH := 1.15          ## jedes weitere Gebäude kostet 15 % mehr
const BUY_AMOUNTS: Array[int] = [1, 10, 100]

## Gebäude: Preis des ersten, Steine je Sekunde je Stück
const BUILDINGS := [
	{"key": "meissel", "name": "Meißel", "plural": "Meißel", "stem": "Meißel", "cost": 15.0, "cps": 0.1,
		"desc": "Klopft ganz von selbst am Stein."},
	{"key": "steinmetz", "name": "Steinmetz", "plural": "Steinmetze", "stem": "Steinmetz", "cost": 100.0, "cps": 1.0,
		"desc": "Ein Meister seines Fachs mit Fäustel und Geduld."},
	{"key": "kiesgrube", "name": "Kiesgrube", "plural": "Kiesgruben", "stem": "Kiesgruben", "cost": 1100.0, "cps": 8.0,
		"desc": "Siebt Kiesel um Kiesel aus dem Boden."},
	{"key": "steinbruch", "name": "Steinbruch", "plural": "Steinbrüche", "stem": "Steinbruch", "cost": 12000.0, "cps": 47.0,
		"desc": "Bricht ganze Blöcke aus der Felswand."},
	{"key": "brecherwerk", "name": "Brecherwerk", "plural": "Brecherwerke", "stem": "Brecherwerk", "cost": 130000.0, "cps": 260.0,
		"desc": "Zerkleinert Felsen am laufenden Band."},
	{"key": "sprengmeister", "name": "Sprengmeister", "plural": "Sprengmeister", "stem": "Sprengmeister", "cost": 1.4e6, "cps": 1400.0,
		"desc": "Ein lauter Knall – und es regnet Steine."},
	{"key": "tunnelbohrer", "name": "Tunnelbohrer", "plural": "Tunnelbohrer", "stem": "Tunnelbohrer", "cost": 2.0e7, "cps": 7800.0,
		"desc": "Frisst sich durch ganze Gebirge."},
	{"key": "vulkan", "name": "Vulkan", "plural": "Vulkane", "stem": "Vulkan", "cost": 3.3e8, "cps": 44000.0,
		"desc": "Spuckt frisches Gestein aus der Tiefe."},
	{"key": "tiefenbohrung", "name": "Tiefenbohrung", "plural": "Tiefenbohrungen", "stem": "Tiefenbohrungs", "cost": 5.1e9, "cps": 2.6e5,
		"desc": "Holt Steine direkt aus dem Erdmantel."},
	{"key": "meteorfaenger", "name": "Meteorfänger", "plural": "Meteorfänger", "stem": "Meteorfänger", "cost": 7.5e10, "cps": 1.6e6,
		"desc": "Fängt Sternschnuppen mit einem riesigen Netz."},
	{"key": "asteroidenmine", "name": "Asteroidenmine", "plural": "Asteroidenminen", "stem": "Asteroidenminen", "cost": 1.0e12, "cps": 1.0e7,
		"desc": "Baut Gestein im Asteroidengürtel ab."},
	{"key": "planetenschmiede", "name": "Planetenschmiede", "plural": "Planetenschmieden", "stem": "Planetenschmieden", "cost": 1.4e13, "cps": 6.5e7,
		"desc": "Schmiedet Steine so groß wie Monde."},
	{"key": "zeitbrunnen", "name": "Zeitbrunnen", "plural": "Zeitbrunnen", "stem": "Zeitbrunnen", "cost": 1.7e14, "cps": 4.3e8,
		"desc": "Schöpft Steine aus der Steinzeit."},
	{"key": "neutronenpresse", "name": "Neutronenpresse", "plural": "Neutronenpressen", "stem": "Neutronenpressen", "cost": 2.1e15, "cps": 2.9e9,
		"desc": "Presst Sternenstaub zu dichtestem Stein."},
	{"key": "kristallresonator", "name": "Kristallresonator", "plural": "Kristallresonatoren", "stem": "Resonator", "cost": 2.6e16, "cps": 2.1e10,
		"desc": "Lässt Steine durch Schwingung wachsen."},
	{"key": "urknall", "name": "Urknall-Labor", "plural": "Urknall-Labore", "stem": "Urknall", "cost": 3.1e17, "cps": 1.5e11,
		"desc": "Startet kleine Universen – ganz aus Stein."},
]

## Stufen der Gebäude-Upgrades: nötige Anzahl, Preis × Grundpreis, Name (Wortanfang)
const TIER_NEED: Array[int] = [1, 5, 25, 50, 100, 150, 200, 250]
const TIER_PRICE: Array[float] = [10.0, 50.0, 500.0, 50000.0, 5.0e6, 5.0e8, 5.0e10, 5.0e13]
const TIER_NAMES: Array[String] = ["Bronze", "Eisen", "Stahl", "Gold", "Platin", "Kristall", "Mondstein", "Sternenstaub"]
const TIER_COLORS: Array[Color] = [Color8(205, 127, 70), Color8(150, 160, 170), Color8(110, 170, 210), Color8(255, 205, 70),
	Color8(225, 230, 240), Color8(150, 235, 255), Color8(190, 170, 255), Color8(255, 140, 220)]

## Meißel- und Klick-Upgrades (eigene Reihe): [key, name, preis, nötige Meißel, art, wert, text]
##   art "x2": Meißel und Klicks × 2 · "plus": +wert Steine je Nicht-Meißel-Gebäude (für Meißel und Klicks) ·
##   "plusmul": dieser Bonus × wert
const MEISSEL_UPS := [
	["m_gehaertet", "Gehärteter Meißel", 100.0, 1, "x2", 2.0, "Meißel und Klopfer bringen doppelt so viel."],
	["m_hartmetall", "Hartmetallspitze", 500.0, 1, "x2", 2.0, "Meißel und Klopfer bringen doppelt so viel."],
	["m_pressluft", "Pressluftmeißel", 10000.0, 10, "x2", 2.0, "Meißel und Klopfer bringen doppelt so viel."],
	["m_tausend", "Tausend Meißel", 100000.0, 25, "plus", 0.1, "Meißel und Klopfer bringen +0,1 Steine je Gebäude, das kein Meißel ist."],
	["m_million", "Millionen Meißel", 1.0e7, 50, "plusmul", 5.0, "Der Bonus von „Tausend Meißel“ × 5."],
	["m_milliarde", "Milliarden Meißel", 1.0e8, 100, "plusmul", 10.0, "Der Bonus von „Tausend Meißel“ × 10."],
	["m_billion", "Billionen Meißel", 1.0e9, 150, "plusmul", 20.0, "Der Bonus von „Tausend Meißel“ × 20."],
	["m_billiarde", "Billiarden Meißel", 1.0e10, 200, "plusmul", 20.0, "Der Bonus von „Tausend Meißel“ × 20."],
	["m_trillion", "Trillionen Meißel", 1.0e11, 250, "plusmul", 20.0, "Der Bonus von „Tausend Meißel“ × 20."],
]

## Hämmer: jeder Klick bringt zusätzlich 1 % der Steine/s. [key, name, preis, nötige handgeklopfte Steine]
const HAMMER_UPS := [
	["h_holz", "Holzhammer", 50000.0, 1000.0],
	["h_faeustel", "Fäustel", 5.0e6, 1.0e5],
	["h_vorschlag", "Vorschlaghammer", 5.0e8, 1.0e7],
	["h_pressluft", "Presslufthammer", 5.0e10, 1.0e9],
	["h_hydraulik", "Hydraulikhammer", 5.0e12, 1.0e11],
	["h_dampf", "Dampfhammer", 5.0e14, 1.0e13],
	["h_schmiede", "Schmiedehammer", 5.0e16, 1.0e15],
]

## Steinsorten: alle Steine/s × (1 + prozent). [key, name, preis, prozent, farbe]
## Erscheinen, sobald in diesem Zeitalter die Hälfte des Preises gesammelt wurde.
const SORTEN := [
	["s_sandstein", "Sandstein", 999999.0, 5, Color8(222, 190, 130)],
	["s_kalkstein", "Kalkstein", 9999999.0, 5, Color8(230, 226, 210)],
	["s_schiefer", "Schiefer", 99999999.0, 5, Color8(90, 100, 115)],
	["s_granit", "Granit", 999999999.0, 5, Color8(200, 150, 150)],
	["s_basalt", "Basalt", 9.999999999e9, 5, Color8(60, 64, 70)],
	["s_marmor", "Marmor", 9.9999999999e10, 10, Color8(245, 245, 250)],
	["s_obsidian", "Obsidian", 9.99999999999e11, 10, Color8(40, 30, 60)],
	["s_jade", "Jade", 9.999999999999e12, 10, Color8(80, 190, 130)],
	["s_lapislazuli", "Lapislazuli", 9.9999999999999e13, 10, Color8(40, 80, 200)],
	["s_malachit", "Malachit", 9.99999999999999e14, 10, Color8(20, 150, 100)],
	["s_opal", "Opal", 9.999e15, 15, Color8(200, 230, 255)],
	["s_saphir", "Saphir", 9.999e16, 15, Color8(30, 70, 230)],
	["s_rubin", "Rubin", 9.999e17, 15, Color8(220, 30, 70)],
	["s_diamant", "Diamant", 9.999e18, 20, Color8(220, 250, 255)],
]

## Goldstein-Upgrades: [key, name, preis, nötige Goldsteine insgesamt, text]
const GOLD_UPS := [
	["g_glueck", "Glückssteine", 777777777.0, 7, "Goldsteine erscheinen doppelt so oft und bleiben doppelt so lange."],
	["g_finder", "Wünschelrute", 77777777777.0, 27, "Goldsteine erscheinen noch einmal doppelt so oft."],
	["g_ader", "Goldene Ader", 77777777777777.0, 77, "Effekte der Goldsteine halten doppelt so lange."],
]

## Erbe: dauerhafte Verbesserungen gegen Urgestein (bleiben in jedem Zeitalter). [key, name, preis, vorher nötig, text]
const ERBE := [
	["e_nacht", "Nachtschicht", 5, "", "Offline-Ertrag +25 % der Steine/s."],
	["e_glueck", "Glücksader", 9, "", "Goldsteine erscheinen 5 % öfter und bleiben 10 % länger."],
	["e_werkzeug", "Werkzeugkiste", 25, "", "Jedes neue Zeitalter beginnt mit den ersten drei Meißel-Upgrades."],
	["e_hammer", "Goldener Hammer", 25, "", "Jeder Klopfer bringt zusätzlich 1 % der Steine/s."],
	["e_muehle", "Ewige Mühle", 55, "e_nacht", "Offline-Ertrag noch einmal +25 % der Steine/s."],
	["e_haendler", "Händlerblut", 99, "", "Alle Gebäude kosten 5 % weniger."],
	["e_feilschen", "Feilschen", 99, "", "Alle Upgrades kosten 5 % weniger."],
	["e_ruhm", "Ruhmeshalle", 333, "", "Jeder Erfolg bringt +2 % statt +1 % Steine/s."],
	["e_goldregen", "Goldregen", 777, "e_glueck", "Goldsteine erscheinen 10 % öfter, ihre Effekte halten 10 % länger."],
]

## Goldstein
const GOLD_MIN_WAIT := 120.0
const GOLD_MAX_WAIT := 300.0
const GOLD_LIFE := 13.0
const FRENZY_MULT := 7.0           ## Goldader: Steine/s × 7
const FRENZY_TIME := 77.0
const CLICK_MULT := 777.0          ## Hammerrausch: Klicks × 777
const CLICK_TIME := 13.0

## Urgestein (Prestige): Stufe = Kubikwurzel(alle je gesammelten Steine / PRESTIGE_UNIT)
const PRESTIGE_UNIT := 1.0e12
const PRESTIGE_BONUS := 0.01       ## +1 % Steine/s je Urgestein-Stufe
const ACH_BONUS := 0.01            ## +1 % Steine/s je Erfolg (Ruhmeshalle: 2 %)
const OFFLINE_BASE := 0.25
const OFFLINE_MAX := 7.0 * 86400.0 ## höchstens 7 Tage werden angerechnet

const SUFFIX: Array[String] = ["Mio.", "Mrd.", "Bio.", "Brd.", "Trio.", "Trd.", "Quadrio.", "Quadrd.", "Quint.",
	"Quintd.", "Sext.", "Sextd.", "Sept.", "Septd.", "Okt.", "Oktd.", "Non.", "Nond.", "Dez.", "Dezd."]

static var UPGRADES: Array[Dictionary] = []     ## alle Upgrades (siehe _build_upgrades)
static var UP_BY_KEY: Dictionary = {}
static var ACHIEVEMENTS: Array[Dictionary] = []
static var ACH_BY_KEY: Dictionary = {}
static var ERBE_BY_KEY: Dictionary = {}
static var B_INDEX: Dictionary = {}             ## Gebäude-Schlüssel → Index
static var _built := false


static func ensure() -> void:
	if _built:
		return
	_built = true
	for i in BUILDINGS.size():
		B_INDEX[BUILDINGS[i]["key"]] = i
	_build_upgrades()
	_build_achievements()
	for e in ERBE:
		ERBE_BY_KEY[e[0]] = {"key": e[0], "name": e[1], "price": int(e[2]), "need": e[3], "desc": e[4]}


static func building_count() -> int:
	return BUILDINGS.size()


## Upgrade: {key, name, desc, price, kind, b (Gebäude-Index), value, need_kind, need}
##   kind: "geb" (Gebäude × 2), "x2" / "plus" / "plusmul" (Meißel & Klick), "hammer", "sorte", "gold"
##   need_kind: "geb" (Anzahl Gebäude b), "hand" (handgeklopft), "aera" (Steine in diesem Zeitalter), "gold"
static func _build_upgrades() -> void:
	UPGRADES.clear()
	for u in MEISSEL_UPS:
		_add_up({"key": u[0], "name": u[1], "price": u[2], "kind": u[4], "b": 0, "value": u[5], "desc": u[6],
			"need_kind": "geb", "need": float(u[3]), "icon": "meissel", "tier": -1})
	for b in range(1, BUILDINGS.size()):
		var bd: Dictionary = BUILDINGS[b]
		for t in TIER_NEED.size():
			_add_up({"key": "%s_%d" % [bd["key"], t + 1], "name": "%s-%s" % [TIER_NAMES[t], bd["name"]],
				"price": float(bd["cost"]) * TIER_PRICE[t], "kind": "geb", "b": b, "value": 2.0,
				"desc": "%s arbeiten doppelt so schnell." % bd["plural"], "need_kind": "geb", "need": float(TIER_NEED[t]),
				"icon": bd["key"], "tier": t})
	for i in HAMMER_UPS.size():
		var u: Array = HAMMER_UPS[i]
		_add_up({"key": u[0], "name": u[1], "price": u[2], "kind": "hammer", "b": -1, "value": 0.01,
			"desc": "Jeder Klopfer bringt zusätzlich 1 % der Steine/s.", "need_kind": "hand", "need": u[3],
			"icon": "hammer", "tier": i})
	for s in SORTEN:
		_add_up({"key": s[0], "name": s[1], "price": s[2], "kind": "sorte", "b": -1, "value": float(s[3]) / 100.0,
			"desc": "Alle Steine/s +%d %%." % s[3], "need_kind": "aera", "need": float(s[2]) * 0.5,
			"icon": "sorte", "color": s[4], "tier": -1})
	for g in GOLD_UPS:
		_add_up({"key": g[0], "name": g[1], "price": g[2], "kind": "gold", "b": -1, "value": 0.0, "desc": g[4],
			"need_kind": "gold", "need": float(g[3]), "icon": "gold", "tier": -1})


static func _add_up(u: Dictionary) -> void:
	UPGRADES.append(u)
	UP_BY_KEY[u["key"]] = u


## Erfolg: {key, name, desc, kind, value, b}
##   kind: "aera", "gesamt", "cps", "klicks", "hand", "gold", "upgrades", "zeitalter", "geb", "alle", "offline",
##   "ohneklick", "schnell"
static func _build_achievements() -> void:
	ACHIEVEMENTS.clear()
	var aera := [[1.0, "Erster Splitter"], [1e3, "Kieselsammler"], [1e5, "Steinhaufen"], [1e6, "Geröllfeld"],
		[1e7, "Steinreich"], [1e8, "Felsenfest"], [1e9, "Gebirgsbildner"], [1e10, "Kontinentaldrift"],
		[1e11, "Erdkruste"], [1e12, "Planetenmasse"], [1e13, "Sternenstein"], [1e15, "Galaxie aus Granit"],
		[1e18, "Universum aus Basalt"], [1e21, "Steinzeit ohne Ende"]]
	for a in aera:
		_add_ach("aera_%d" % int(round(log(a[0]) / log(10.0))), a[1], "%s in einem Zeitalter sammeln." % stones_text(a[0]), "aera", a[0])
	var cps := [[1.0, "Es klopft"], [10.0, "Steinschlag"], [100.0, "Geröllawine"], [1e3, "Bergrutsch"], [1e4, "Erdbeben"],
		[1e5, "Vulkanausbruch"], [1e6, "Meteoritenschauer"], [1e7, "Asteroidengürtel"], [1e8, "Sternenfabrik"],
		[1e9, "Steinzeitmaschine"], [1e10, "Unendlicher Stein"]]
	for a in cps:
		_add_ach("cps_%d" % int(round(log(a[0]) / log(10.0))), a[1], "%s je Sekunde erreichen." % stones_text(a[0]), "cps", a[0])
	var klicks := [[1.0, "Klopf, klopf"], [100.0, "Fleißige Hand"], [1000.0, "Sehnenscheide"], [10000.0, "Hammerhand"],
		[50000.0, "Unermüdlich"]]
	for a in klicks:
		_add_ach("klick_%d" % int(a[0]), a[1], ("Einmal auf den Stein klopfen." if a[0] == 1.0 else "%s-mal auf den Stein klopfen." % fmt(a[0])), "klicks", a[0])
	var hand := [[1e3, "Handarbeit"], [1e5, "Kunsthandwerk"], [1e7, "Meisterstück"], [1e9, "Titanenhand"],
		[1e11, "Faust des Berges"], [1e13, "Steinerne Faust"]]
	for a in hand:
		_add_ach("hand_%d" % int(round(log(a[0]) / log(10.0))), a[1], "%s von Hand klopfen." % stones_text(a[0]), "hand", a[0])
	var gold := [[1.0, "Goldfund"], [7.0, "Goldgräber"], [27.0, "Goldrausch"], [77.0, "Goldene Hände"], [777.0, "König Midas"]]
	for a in gold:
		_add_ach("gold_%d" % int(a[0]), a[1], "%s %s fangen." % [fmt(a[0]), "Goldstein" if a[0] == 1.0 else "Goldsteine"], "gold", a[0])
	var ups := [[20.0, "Werkzeugkiste"], [50.0, "Werkstatt"], [100.0, "Ingenieurskunst"], [150.0, "Erfinderwerkstatt"]]
	for a in ups:
		_add_ach("up_%d" % int(a[0]), a[1], "%d Upgrades in einem Zeitalter kaufen." % int(a[0]), "upgrades", a[0])
	var ages := [[1.0, "Neues Zeitalter"], [5.0, "Erdgeschichte"], [10.0, "Ewiger Fels"]]
	for a in ages:
		_add_ach("zeit_%d" % int(a[0]), a[1], "%d %s beginnen." % [int(a[0]), "neues Zeitalter" if a[0] == 1.0 else "neue Zeitalter"], "zeitalter", a[0])
	var titles := [[1.0, "Lehrling"], [50.0, "Meister"], [100.0, "Baron"], [150.0, "Magnat"]]
	for b in BUILDINGS.size():
		var bd: Dictionary = BUILDINGS[b]
		for t in titles:
			var n := int(t[0])
			_add_ach("geb_%s_%d" % [bd["key"], n], "%s-%s" % [bd["stem"], t[1]],
				"%d %s besitzen." % [n, bd["name"] if n == 1 else bd["plural"]], "geb", t[0], b)
	_add_ach("alle_1", "Vielfalt", "Von jedem Gebäude mindestens eins besitzen.", "alle", 1.0)
	_add_ach("alle_25", "Ausgewogen", "Von jedem Gebäude mindestens 25 besitzen.", "alle", 25.0)
	_add_ach("alle_100", "Steinimperium", "Von jedem Gebäude mindestens 100 besitzen.", "alle", 100.0)
	_add_ach("offline", "Nachtschicht", "Steine sammeln, während Steinclicker ruht.", "offline", 1.0)
	_add_ach("ohneklick", "Hände in den Taschen", "1 Mio. Steine in einem Zeitalter sammeln, ohne ein einziges Mal zu klopfen.", "ohneklick", 1e6)
	_add_ach("schnell", "Flinke Finger", "15-mal in einer Sekunde auf den Stein klopfen.", "schnell", 15.0)


static func _add_ach(key: String, name: String, desc: String, kind: String, value: float, b := -1) -> void:
	var a := {"key": key, "name": name, "desc": desc, "kind": kind, "value": value, "b": b}
	ACHIEVEMENTS.append(a)
	ACH_BY_KEY[key] = a


# --- Preise --------------------------------------------------------------------------------

## Preis für n Gebäude, wenn schon `owned` vorhanden sind (geometrische Reihe).
static func building_price(b: int, owned: int, n: int = 1, discount := 1.0) -> float:
	var base: float = float(BUILDINGS[b]["cost"]) * pow(COST_GROWTH, owned)
	return ceilf(base * (pow(COST_GROWTH, n) - 1.0) / (COST_GROWTH - 1.0) * discount)


## Prestige-Stufe aus allen je gesammelten Steinen
static func prestige_level(all_time: float) -> int:
	if all_time <= 0.0:
		return 0
	return int(floor(pow(all_time / PRESTIGE_UNIT, 1.0 / 3.0) + 1e-9))


## Steine, die für eine Prestige-Stufe nötig sind
static func prestige_needed(level: int) -> float:
	return pow(float(level), 3.0) * PRESTIGE_UNIT


# --- Zahlen --------------------------------------------------------------------------------

## Zahl für die Anzeige: bis 999.999 ganz (mit Punkten), darüber „1,234 Mio.“ usw.
## decimals: Nachkommastellen unter 1000 (z. B. 1 für Steine/s „12,3“).
static func fmt(x: float, decimals := 0) -> String:
	if is_nan(x) or is_inf(x):
		return "∞"
	if x < 0.0:
		return "-" + fmt(-x, decimals)
	if x < 1000.0 and decimals > 0:
		var p := pow(10.0, decimals)
		var r := floorf(x * p + 0.0001) / p
		if is_equal_approx(r, floorf(r)):
			return str(int(r))
		return (("%." + str(decimals) + "f") % r).replace(".", ",")
	if x < 1.0e6:
		return _dots(int(floorf(x + 1e-6)))
	var idx := int(floorf(log(x) / log(10.0) / 3.0)) - 2
	var m := x / pow(10.0, 3.0 * (idx + 2))
	if m >= 1000.0:          # Rundungsfehler des Logarithmus ausgleichen
		idx += 1
		m /= 1000.0
	elif m < 1.0:
		idx -= 1
		m *= 1000.0
	m = floorf(m * 1000.0 + 1e-6) / 1000.0
	if m >= 1000.0:
		m /= 1000.0
		idx += 1
	if idx >= SUFFIX.size():
		var ex := int(floorf(log(x) / log(10.0) + 1e-9))
		return ("%.3f" % (x / pow(10.0, ex))).replace(".", ",") + "e" + str(ex)
	return ("%.3f" % m).replace(".", ",") + " " + SUFFIX[idx]


## „1 Stein“, „1.000 Steine“, „1 Mio. Steine“
## Anzahl mit Einheit für die Anzeige: „1 Stein“, „12,5 Steine“
static func stones_count(x: float, decimals := 0) -> String:
	var s := fmt(x, decimals)
	return s + (" Stein" if s == "1" else " Steine")


static func stones_text(x: float) -> String:
	return "1 Stein" if x == 1.0 else fmt_name(x) + " Steine"


## Runde Zahlen für Texte: 1000 → „1.000“, 1e6 → „1 Mio.“, 1e12 → „1 Bio.“
static func fmt_name(x: float) -> String:
	if x < 1.0e6:
		return _dots(int(x))
	var s := fmt(x)
	return s.replace(",000 ", " ").replace(",00 ", " ").replace(",0 ", " ")


static func _dots(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## Dauer: 3725 → „1 h 2 min“, 75 → „1 min 15 s“
static func fmt_duration(sec: float) -> String:
	var s := int(maxf(sec, 0.0))
	if s >= 86400:
		return "%d d %d h" % [s / 86400, (s % 86400) / 3600]
	if s >= 3600:
		return "%d h %d min" % [s / 3600, (s % 3600) / 60]
	if s >= 60:
		return "%d min %d s" % [s / 60, s % 60]
	return "%d s" % s


## Prozent mit Komma: 0.075 → „7,5 %“
static func fmt_pct(x: float) -> String:
	var v := x * 100.0
	if absf(v - roundf(v)) < 0.05:
		return "%d %%" % int(roundf(v))
	return ("%.1f %%" % v).replace(".", ",")
