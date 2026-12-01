class_name MWDefs
extends RefCounted
## Mondwerk – feste Spieldaten: Rohstoffe, Untergrund, Gebäude, Rezepte, Missionen.
## Schlüssel (Zeichenketten) werden in Spielständen gespeichert und ändern nie ihre Bedeutung.

# --- Rohstoffe ---------------------------------------------------------------------------

enum { NONE, REGOLITH, ILMENIT, EIS, WASSER, SAUERSTOFF, WASSERSTOFF, EISEN, ZIEGEL, GLAS, BAUTEIL, TREIBSTOFF }
const ITEM_COUNT := 12
const ITEM_NAMES: Array[String] = ["", "Regolith", "Ilmenit", "Eis", "Wasser", "Sauerstoff", "Wasserstoff",
	"Eisen", "Ziegel", "Glas", "Bauteil", "Treibstoff"]
const ITEM_KEYS: Array[String] = ["", "regolith", "ilmenit", "eis", "wasser", "sauerstoff", "wasserstoff",
	"eisen", "ziegel", "glas", "bauteil", "treibstoff"]
## Farbe je Rohstoff (Anzeige, Sortierer-Markierung)
const ITEM_COLORS: Array[Color] = [Color(0, 0, 0, 0), Color8(168, 164, 156), Color8(70, 62, 92), Color8(206, 236, 255),
	Color8(70, 150, 240), Color8(140, 210, 255), Color8(255, 150, 90), Color8(196, 202, 212), Color8(206, 132, 88),
	Color8(130, 230, 220), Color8(250, 200, 70), Color8(250, 250, 250)]

# --- Untergrund ---------------------------------------------------------------------------

enum { T_REGOLITH, T_ILMENIT, T_FELS, T_HANG, T_SCHATTEN, T_EIS }
const TERRAIN_NAMES: Array[String] = ["Regolith", "Ilmenit-Vorkommen", "Felsbrocken", "Kraterhang",
	"Kraterboden (ewiger Schatten)", "Wassereis (ewiger Schatten)"]

# --- Richtungen: 0 Osten, 1 Süden, 2 Westen, 3 Norden ----------------------------------------

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

# --- Gebäude ------------------------------------------------------------------------------

enum { K_CORE, K_BELT, K_CROSS, K_SPLIT, K_SORTER, K_POLE, K_DRILL, K_SOLAR, K_BATTERY, K_MACHINE, K_PAD }

const BELT_SPEED := 2.0           ## Felder je Sekunde
const BELT_SPACING := 0.25        ## Abstand der Teile auf dem Band (4 je Feld)
const PASS_TIME := 0.12           ## Durchlaufzeit von Kreuzung, Verteiler und Sortierer
const POLE_AREA := 3              ## Strommast versorgt ein Quadrat ±3 Felder (7 × 7)
const CORE_AREA := 3              ## Landemodul versorgt ±3 Felder um sich
const POLE_LINK := 9.0            ## Reichweite der Leitung zwischen Masten (Feldmitten)
const CORE_POWER := 12.0          ## kW Dauerleistung des Landemoduls
const OUT_CAP := 4                ## so viele fertige Teile warten höchstens in einer Maschine

## Reihenfolge = Reihenfolge in der Bauleiste
const BUILD_ORDER: Array[String] = ["band", "kreuzung", "verteiler", "sortierer", "mast", "bohrer", "eisbohrer",
	"solar", "solarfeld", "akku", "magnet", "sinter", "glasofen", "schmelze", "elektrolyse", "reduktion",
	"werkstatt", "verfluessiger", "rampe"]

## name, kind, size, cost, power (kW Bedarf), gen (kW bei voller Sonne), cap (kJ), rate (kW),
## recipe: {in: {item: n}, out: [item, ...], time: s}, desc
const B := {
	"kern": {"name": "Landemodul", "kind": K_CORE, "size": 3, "cost": {},
		"desc": "Lager und Basis. Alles, was ein Band hineinbringt, kommt ins Lager. Liefert dauerhaft 12 kW."},
	"band": {"name": "Förderband", "kind": K_BELT, "size": 1, "cost": {EISEN: 1},
		"desc": "Transportiert Teile mit 2 Feldern pro Sekunde. A gehalten und fliegen zieht eine Bandstrecke."},
	"kreuzung": {"name": "Kreuzung", "kind": K_CROSS, "size": 1, "cost": {EISEN: 2},
		"desc": "Zwei Bänder kreuzen sich, ohne sich zu vermischen."},
	"verteiler": {"name": "Verteiler", "kind": K_SPLIT, "size": 1, "cost": {EISEN: 2},
		"desc": "Verteilt ankommende Teile reihum auf die übrigen Seiten."},
	"sortierer": {"name": "Sortierer", "kind": K_SORTER, "size": 1, "cost": {EISEN: 2, GLAS: 1},
		"desc": "Nimmt von hinten. Der gewählte Rohstoff geht geradeaus, alles andere zur Seite. Rohstoff wählen: A im Info-Fenster."},
	"mast": {"name": "Strommast", "kind": K_POLE, "size": 1, "cost": {EISEN: 2},
		"desc": "Versorgt alles im Quadrat 7 × 7 und verbindet sich mit Masten bis 9 Felder entfernt."},
	"bohrer": {"name": "Bohrer", "kind": K_DRILL, "size": 2, "cost": {EISEN: 8}, "power": 4.0,
		"desc": "Fördert Regolith – steht er auf Ilmenit, fördert er Ilmenit (schneller, je mehr Ilmenit darunter liegt). Nicht auf Eis."},
	"eisbohrer": {"name": "Eisbohrer", "kind": K_DRILL, "size": 2, "cost": {EISEN: 10, ZIEGEL: 12}, "power": 12.0,
		"desc": "Beheizter Bohrer für Wassereis im ewigen Schatten. Je mehr Eis darunter liegt, desto schneller."},
	"solar": {"name": "Solarmodul", "kind": K_SOLAR, "size": 2, "cost": {EISEN: 2, GLAS: 6}, "gen": 10.0,
		"desc": "10 kW bei voller Sonne. Im Kraterschatten und in der Mondnacht nichts."},
	"solarfeld": {"name": "Großes Solarfeld", "kind": K_SOLAR, "size": 3, "cost": {EISEN: 4, GLAS: 14, BAUTEIL: 2}, "gen": 28.0,
		"desc": "28 kW bei voller Sonne – nachgeführt und mit besseren Zellen."},
	"akku": {"name": "Akku", "kind": K_BATTERY, "size": 1, "cost": {EISEN: 4, ZIEGEL: 8}, "cap": 1200.0, "rate": 20.0,
		"desc": "Speichert Überschuss (1 200 kJ) und gibt ihn in der Mondnacht ab (bis 20 kW)."},
	"magnet": {"name": "Magnetabscheider", "kind": K_MACHINE, "size": 2, "cost": {EISEN: 10}, "power": 6.0,
		"recipe": {"in": {REGOLITH: 3}, "out": [EISEN], "time": 3.0},
		"desc": "Zieht gediegene Eisenkörnchen aus dem Regolith: 3 Regolith → 1 Eisen."},
	"sinter": {"name": "Sinterofen", "kind": K_MACHINE, "size": 2, "cost": {EISEN: 10}, "power": 8.0,
		"recipe": {"in": {REGOLITH: 2}, "out": [ZIEGEL], "time": 3.0},
		"desc": "Backt Regolith zu Ziegeln: 2 Regolith → 1 Ziegel."},
	"glasofen": {"name": "Glasofen", "kind": K_MACHINE, "size": 2, "cost": {EISEN: 6, ZIEGEL: 6}, "power": 10.0,
		"recipe": {"in": {REGOLITH: 2}, "out": [GLAS], "time": 3.0},
		"desc": "Schmilzt Regolith zu Glas: 2 Regolith → 1 Glas."},
	"schmelze": {"name": "Eisschmelze", "kind": K_MACHINE, "size": 2, "cost": {EISEN: 6, ZIEGEL: 10}, "power": 6.0,
		"recipe": {"in": {EIS: 1}, "out": [WASSER], "time": 1.5},
		"desc": "Taut Eis und filtert es: 1 Eis → 1 Wasser."},
	"elektrolyse": {"name": "Elektrolyseur", "kind": K_MACHINE, "size": 2, "cost": {EISEN: 8, GLAS: 10, ZIEGEL: 8}, "power": 30.0,
		"recipe": {"in": {WASSER: 2}, "out": [WASSERSTOFF, SAUERSTOFF, WASSERSTOFF], "time": 4.0},
		"desc": "Spaltet Wasser: 2 Wasser → 2 Wasserstoff + 1 Sauerstoff. Beides kommt abwechselnd vorne heraus."},
	"reduktion": {"name": "Reduktionsreaktor", "kind": K_MACHINE, "size": 2, "cost": {EISEN: 10, ZIEGEL: 16, GLAS: 6}, "power": 20.0,
		"recipe": {"in": {ILMENIT: 1, WASSERSTOFF: 1}, "out": [EISEN, WASSER], "time": 4.0},
		"desc": "Wasserstoff reduziert Ilmenit: 1 Ilmenit + 1 Wasserstoff → 1 Eisen + 1 Wasser. Das Wasser kann zurück in die Elektrolyse."},
	"werkstatt": {"name": "Werkstatt", "kind": K_MACHINE, "size": 2, "cost": {EISEN: 8, ZIEGEL: 12}, "power": 8.0,
		"recipe": {"in": {EISEN: 2, GLAS: 1}, "out": [BAUTEIL], "time": 4.0},
		"desc": "Fertigt Bauteile: 2 Eisen + 1 Glas → 1 Bauteil."},
	"verfluessiger": {"name": "Verflüssiger", "kind": K_MACHINE, "size": 2, "cost": {EISEN: 8, GLAS: 10, BAUTEIL: 6}, "power": 24.0,
		"recipe": {"in": {SAUERSTOFF: 1, WASSERSTOFF: 2}, "out": [TREIBSTOFF], "time": 3.0},
		"desc": "Kühlt und verflüssigt: 1 Sauerstoff + 2 Wasserstoff → 1 Treibstoff (LOX/LH₂)."},
	"rampe": {"name": "Startrampe", "kind": K_PAD, "size": 3, "cost": {EISEN: 20, ZIEGEL: 40, BAUTEIL: 16},
		"desc": "Nimmt Treibstoff. Ist die Rakete voll, startet sie nach einem Countdown. Es gibt nur eine."},
}

## Rakete: Treibstoff für den ersten Start, danach je Start mehr
const ROCKET_FIRST := 60
const ROCKET_STEP := 40
const COUNTDOWN := 10.0
const LAUNCH_TIME := 6.0
const RELOAD_TIME := 14.0

## Bohrer: Sekunden je Teil bei vollem Vorkommen
const DRILL_REGOLITH := 1.5
const DRILL_ILMENIT := 2.0
const DRILL_EIS := 2.0

# --- Sonne -------------------------------------------------------------------------------

const SUN_CYCLE := 360.0          ## Sekunden je Umlauf
const SUN_DUSK := 285.0           ## Dämmerung beginnt
const SUN_NIGHT := 300.0          ## Mondnacht
const SUN_DAWN := 345.0           ## Morgendämmerung
const SUN_START := 20.0

# --- Start ---------------------------------------------------------------------------------

const START_ITEMS := {EISEN: 80, GLAS: 18}
const START_UNLOCKED: Array[String] = ["band", "mast", "bohrer", "solar", "magnet"]

## goal: {item: Menge} (insgesamt ins Landemodul geliefert) oder {"starts": n}
const MISSIONS: Array[Dictionary] = [
	{"title": "Erste Proben", "text": "Die Bodenkontrolle will Regolith untersuchen. Bohrer auf den Mondboden, Band zum Landemodul.",
		"goal": {REGOLITH: 30}, "unlock": ["sinter", "glasofen"], "gift": {EISEN: 20}},
	{"title": "Eigenes Eisen", "text": "Im Regolith stecken winzige Körnchen gediegenen Eisens. Der Magnetabscheider holt sie heraus.",
		"goal": {EISEN: 25}, "unlock": ["akku", "verteiler", "kreuzung"], "gift": {GLAS: 12}},
	{"title": "Mondbaustoffe", "text": "Ziegel und Glas aus Regolith – damit lässt sich richtig bauen.",
		"goal": {ZIEGEL: 30, GLAS: 20}, "unlock": ["sortierer"], "gift": {EISEN: 30}},
	{"title": "Ilmenit-Proben", "text": "Ilmenit (FeTiO₃) enthält Eisen und Sauerstoff. Proben vom dunklen Vorkommen bitte.",
		"goal": {ILMENIT: 30}, "unlock": ["eisbohrer", "schmelze"], "gift": {}},
	{"title": "Wasser aus dem Schatten", "text": "Im ewigen Schatten des Kraters liegt Wassereis. Fördern, schmelzen, liefern.",
		"goal": {WASSER: 40}, "unlock": ["elektrolyse"], "gift": {}},
	{"title": "Atemluft", "text": "Elektrolyse spaltet Wasser in Wasserstoff und Sauerstoff. Beides wird gebraucht.",
		"goal": {SAUERSTOFF: 30, WASSERSTOFF: 30}, "unlock": ["reduktion", "werkstatt"], "gift": {}},
	{"title": "Industrie", "text": "Bauteile und viel Eisen – die Rückkehrrakete braucht eine Startrampe.",
		"goal": {BAUTEIL: 30, EISEN: 100}, "unlock": ["verfluessiger", "rampe", "solarfeld"], "gift": {}},
	{"title": "Heimflug", "text": "Betanke die Rakete auf der Startrampe mit Treibstoff und schick sie los.",
		"goal": {"starts": 1}, "unlock": [], "gift": {}},
]


static func def(type: String) -> Dictionary:
	return B.get(type, {})


static func size_of(type: String) -> int:
	return int(B[type]["size"]) if B.has(type) else 1


static func cost_of(type: String) -> Dictionary:
	return B[type]["cost"] if B.has(type) else {}


static func item_name(item: int) -> String:
	return ITEM_NAMES[item] if item >= 0 and item < ITEM_COUNT else "?"


static func item_from_key(key: String) -> int:
	return ITEM_KEYS.find(key)


static func rocket_target(launches: int) -> int:
	return ROCKET_FIRST + ROCKET_STEP * launches


## Sonnenstand 0..1 zum Zeitpunkt t (Sekunden im Umlauf). Am Tag schwankt er leicht (die Sonne
## kreist am Horizont und steht mal höher, mal niedriger), in der Mondnacht ist er 0.
static func sun_at(t: float) -> float:
	t = fposmod(t, SUN_CYCLE)
	var day := 0.9 + 0.1 * sin(t / SUN_DUSK * TAU)
	if t < SUN_DUSK:
		return day
	if t < SUN_NIGHT:
		return day * (1.0 - (t - SUN_DUSK) / (SUN_NIGHT - SUN_DUSK))
	if t < SUN_DAWN:
		return 0.0
	return 0.9 * (t - SUN_DAWN) / (SUN_CYCLE - SUN_DAWN)


static func cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for item: int in cost:
		parts.append("%d %s" % [int(cost[item]), ITEM_NAMES[item]])
	return " · ".join(parts) if not parts.is_empty() else "kostenlos"


static func recipe_text(type: String) -> String:
	var d := def(type)
	if not d.has("recipe"):
		return ""
	var r: Dictionary = d["recipe"]
	var ins: Array[String] = []
	for item: int in r["in"]:
		ins.append("%d %s" % [int(r["in"][item]), ITEM_NAMES[item]])
	var counts := {}
	var order: Array[int] = []
	for item: int in r["out"]:
		if not counts.has(item):
			counts[item] = 0
			order.append(item)
		counts[item] = int(counts[item]) + 1
	var outs: Array[String] = []
	for item in order:
		outs.append("%d %s" % [int(counts[item]), ITEM_NAMES[item]])
	return "%s → %s  (%s s)" % [" + ".join(ins), " + ".join(outs), str(r["time"]).replace(".", ",")]
