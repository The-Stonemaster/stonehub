class_name OWDefs
extends RefCounted
## Daten von Orbitwerk: Himmelskörper, Gebäude, Starts, Missionen, Technologien, Zahlenformat.
##
## Lager („Pools“): „erde“ (Metall, Treibstoff – nur auf der Erde nutzbar) und „all“ (Regolith, Metall,
## Treibstoff, Eis – für alles im All). Jeder Asteroid hat ein eigenes Lager, das erst über ein Frachterdock
## (Transportroute) ins „all“-Lager kommt. Energie ist kein Vorrat, sondern ein Netz je Bereich (Erde / All).
## Mengen in Tonnen (t), Energie in Megawatt (MW), Zeiten in Sekunden.

const RES: Array[String] = ["regolith", "metall", "treibstoff", "eis"]
const RES_NAME := {"regolith": "Regolith", "metall": "Metall", "treibstoff": "Treibstoff", "eis": "Eis",
	"energie": "Energie"}
const RES_COLOR := {
	"energie": Color8(255, 226, 90),
	"regolith": Color8(214, 190, 150),
	"metall": Color8(120, 220, 255),
	"treibstoff": Color8(255, 150, 60),
	"eis": Color8(170, 240, 255),
}
const POOL_RES := {"erde": ["metall", "treibstoff"], "all": ["regolith", "metall", "treibstoff", "eis"]}

# --- Himmelskörper -------------------------------------------------------------------------------
## key, Name, Art, Bauplätze, Bahn (um „um“, Radius in Karteneinheiten, Umlaufzeit s, Startwinkel),
## Zeichenradius, Farbe, Beschreibung
const BODIES: Array[Dictionary] = [
	{"key": "erde", "name": "Erde", "art": "planet", "slots": 7, "um": "sonne", "r": 330.0, "period": 900.0,
		"phase": 0.4, "size": 22.0, "col": Color8(80, 190, 255), "pool": "erde",
		"desc": "Die Heimat. Hier gibt es alles – aber jedes Kilogramm muss aus einem tiefen Schwerkraftschacht gestartet werden."},
	{"key": "mond", "name": "Mond", "art": "mond", "slots": 6, "um": "erde", "r": 56.0, "period": 120.0,
		"phase": 1.3, "size": 9.0, "col": Color8(225, 230, 240), "pool": "all",
		"desc": "Regolith mit Eisen, Titan und Sauerstoff, Eis in den Kratern am Südpol. Ein Sechstel der Erdschwere."},
	{"key": "werft", "name": "Orbitalwerft", "art": "station", "slots": 6, "um": "erde", "r": 34.0, "period": 70.0,
		"phase": 4.2, "size": 8.0, "col": Color8(255, 110, 230), "pool": "all",
		"desc": "Werft im Erd-Mond-Raum. Frachter, Sonden und Replikatoren entstehen hier – ganz ohne Start von der Erde."},
	{"key": "ceres", "name": "Ceres", "art": "asteroid", "slots": 5, "um": "sonne", "r": 610.0, "period": 2400.0,
		"phase": 2.1, "size": 10.0, "col": Color8(160, 220, 255), "pool": "ceres",
		"desc": "Zwergplanet im Gürtel mit viel Wassereis unter der Kruste. Eisbohrer fördern hier dreimal so viel."},
	{"key": "vesta", "name": "Vesta", "art": "asteroid", "slots": 5, "um": "sonne", "r": 570.0, "period": 2100.0,
		"phase": 3.6, "size": 8.0, "col": Color8(255, 200, 120), "pool": "vesta",
		"desc": "Großer Gesteinsasteroid. Mining-Drohnen finden hier reichlich Regolith."},
	{"key": "psyche", "name": "Psyche", "art": "asteroid", "slots": 5, "um": "sonne", "r": 650.0, "period": 2700.0,
		"phase": 5.3, "size": 8.0, "col": Color8(170, 255, 190), "pool": "psyche",
		"desc": "Ein Metallasteroid aus Nickel und Eisen. Erz-Raffinerien gewinnen hier doppelt so viel Metall."},
	{"key": "helios", "name": "Helios-Station", "art": "station", "slots": 6, "um": "sonne", "r": 120.0, "period": 300.0,
		"phase": 0.9, "size": 8.0, "col": Color8(255, 170, 70), "pool": "all",
		"desc": "Sonnennahe Fabrik. Solarfelder liefern hier das Fünffache; Segmente für die Dyson-Sphäre entstehen hier."},
	{"key": "sonne", "name": "Sonne", "art": "stern", "slots": 0, "um": "", "r": 0.0, "period": 1.0,
		"phase": 0.0, "size": 40.0, "col": Color8(255, 220, 80), "pool": "all",
		"desc": "Das Ziel: eine Sphäre aus Sonnenkollektoren, Segment für Segment."},
]
const ASTEROIDS: Array[String] = ["ceres", "vesta", "psyche"]

# --- Gebäude -----------------------------------------------------------------------------------
## key, Name, Kurzname, wo (Körper), Kosten (je Stufe 1, im Lager des Körpers), Kostenwachstum je Stufe,
## Erzeugung/Verbrauch je Stufe und Sekunde (+ = erzeugt, − = verbraucht; „energie“ im Netz), max je Körper
## (0 = beliebig), Art („abbau“, „wandler“, „energie“, „sonder“), Beschreibung
const BUILDINGS: Array[Dictionary] = [
	{"key": "kraftwerk", "name": "Solarkraftwerk", "short": "SOL", "wo": ["erde"], "cost": {"metall": 25.0}, "g": 1.24,
		"io": {"energie": 8.0}, "max": 0, "art": "energie", "stage": 0,
		"desc": "Liefert Strom für das Netz der Erde."},
	{"key": "mine", "name": "Bergwerk", "short": "MIN", "wo": ["erde"], "cost": {"metall": 30.0}, "g": 1.26,
		"io": {"metall": 1.2, "energie": -3.0}, "max": 0, "art": "abbau", "stage": 1,
		"desc": "Fördert Erz und schmilzt es zu Metall."},
	{"key": "raffinerie", "name": "Raffinerie", "short": "RAF", "wo": ["erde"], "cost": {"metall": 40.0}, "g": 1.26,
		"io": {"treibstoff": 2.5, "energie": -4.0}, "max": 0, "art": "abbau", "stage": 1,
		"desc": "Stellt Raketentreibstoff her (Methan und flüssigen Sauerstoff)."},
	{"key": "raketenwerft", "name": "Raketenwerft", "short": "WRF", "wo": ["erde"], "cost": {"metall": 120.0}, "g": 1.45,
		"io": {"energie": -4.0}, "max": 1, "art": "sonder", "stage": 3,
		"desc": "Baut Raketen aus Metall der Erde. Jede Stufe baut schneller und hält mehr Raketen bereit."},
	{"key": "rampe", "name": "Startrampe", "short": "RMP", "wo": ["erde"], "cost": {"metall": 160.0, "treibstoff": 60.0}, "g": 1.5,
		"io": {}, "max": 1, "art": "sonder", "stage": 3,
		"desc": "Startet Sonden und Frachtraketen. Jede Stufe erhöht die Nutzlast und verkürzt die Pause zwischen zwei Starts."},
	{"key": "solar", "name": "Solarfeld", "short": "SOL", "wo": ["mond", "werft", "ceres", "vesta", "psyche", "helios"],
		"cost": {"metall": 60.0}, "g": 1.24, "io": {"energie": 12.0}, "max": 0, "art": "energie", "stage": 0,
		"desc": "Dünne Solarfolien für das Netz im All. Im Gürtel nur halb so stark, an der Helios-Station fünfmal so stark."},
	{"key": "bagger", "name": "Regolith-Bagger", "short": "BAG", "wo": ["mond"], "cost": {"metall": 45.0}, "g": 1.25,
		"io": {"regolith": 3.0, "energie": -4.0}, "max": 0, "art": "abbau", "stage": 1,
		"desc": "Schaufelt Mondstaub (Regolith)."},
	{"key": "eisbohrer", "name": "Eisbohrer", "short": "EIS", "wo": ["mond", "ceres"], "cost": {"metall": 70.0}, "g": 1.25,
		"io": {"eis": 1.0, "energie": -5.0}, "max": 0, "art": "abbau", "stage": 1,
		"desc": "Bohrt Wassereis aus dauerhaft dunklen Kratern. Auf Ceres dreimal so ergiebig."},
	{"key": "schmelze", "name": "Regolith-Schmelze", "short": "SMZ", "wo": ["mond", "werft"], "cost": {"metall": 80.0}, "g": 1.26,
		"io": {"regolith": -3.0, "metall": 1.0, "treibstoff": 0.6, "energie": -8.0}, "max": 0, "art": "wandler", "stage": 2,
		"desc": "Schmilzt Regolith per Elektrolyse: Metall und Sauerstoff (für Treibstoff)."},
	{"key": "elektrolyse", "name": "Elektrolyse", "short": "ELY", "wo": ["mond", "werft", "ceres"], "cost": {"metall": 90.0}, "g": 1.26,
		"io": {"eis": -2.0, "treibstoff": 2.0, "energie": -8.0}, "max": 0, "art": "wandler", "stage": 2,
		"desc": "Spaltet geschmolzenes Eis in Wasserstoff und Sauerstoff – Treibstoff direkt vor Ort."},
	{"key": "drohnen", "name": "Mining-Drohnen", "short": "DRO", "wo": ["ceres", "vesta", "psyche"], "cost": {"metall": 300.0}, "g": 1.25,
		"io": {"regolith": 6.0, "energie": -6.0}, "max": 0, "art": "abbau", "stage": 1,
		"desc": "Ein Schwarm automatischer Drohnen trägt Gestein ab. Auf Vesta anderthalbmal so ergiebig."},
	{"key": "erzraffinerie", "name": "Erz-Raffinerie", "short": "ERZ", "wo": ["ceres", "vesta", "psyche", "werft"], "cost": {"metall": 400.0}, "g": 1.26,
		"io": {"regolith": -5.0, "metall": 2.5, "energie": -10.0}, "max": 0, "art": "wandler", "stage": 2,
		"desc": "Trennt Metall aus dem Gestein. Auf Psyche doppelt so viel Metall."},
	{"key": "dock", "name": "Frachterdock", "short": "DCK", "wo": ["ceres", "vesta", "psyche"], "cost": {"metall": 350.0}, "g": 1.3,
		"io": {}, "max": 1, "art": "sonder", "stage": 4,
		"desc": "Transportroute zur Werft: Frachter bringen das Lager des Asteroiden ins All-Lager. Verbraucht etwas Treibstoff je Tonne."},
	{"key": "replikator", "name": "Replikator", "short": "REP", "wo": ["werft"], "cost": {"metall": 3000.0}, "g": 1.0,
		"io": {"regolith": -1.0, "metall": 1.5, "energie": -2.0}, "max": 0, "art": "sonder", "stage": 2,
		"desc": "Selbstreplizierende Fabrik: macht aus Regolith Metall und baut sich dabei Stufe für Stufe selbst aus."},
	{"key": "segmentfabrik", "name": "Segmentfabrik", "short": "SEG", "wo": ["helios"], "cost": {"metall": 30000.0}, "g": 1.28,
		"io": {"metall": -40.0, "energie": -60.0}, "max": 0, "art": "sonder", "stage": 3,
		"desc": "Fertigt Kollektor-Segmente für die Dyson-Sphäre (je 800 t Metall)."},
	{"key": "katapult", "name": "Segmentkatapult", "short": "KAT", "wo": ["helios"], "cost": {"metall": 40000.0, "treibstoff": 10000.0}, "g": 1.3,
		"io": {"energie": -40.0}, "max": 1, "art": "sonder", "stage": 4,
		"desc": "Schießt fertige Segmente auf ihre Bahn um die Sonne. Jedes Segment braucht Treibstoff für die letzte Korrektur."},
]

# --- Sonderwerte ---------------------------------------------------------------------------------
const ROCKET_COST := 40.0         ## Erd-Metall je Rakete
const ROCKET_TIME := 18.0         ## s je Rakete auf Stufe 1
const ROCKET_CAP := 2             ## + Stufe
const LAUNCH_PAUSE := 5.0         ## s zwischen zwei Starts auf Stufe 1
const PAYLOAD := 60.0             ## t Metall je Frachtrakete auf Stufe 1
const FUEL_PER_T := 3.0           ## Erd-Treibstoff je Tonne Nutzlast
const TANKEN_EARTH := 0.4         ## mit Orbitalem Tanken: Anteil, der noch von der Erde kommt
const DOCK_CAP := 4.0             ## t/s je Stufe
const DOCK_FUEL := 0.03           ## All-Treibstoff je transportierter Tonne
const REP_GROW := 25.0            ## s je Stufe Wachstum (Stufe 1)
const REP_GROW_COST := 40.0       ## Metall je neue Stufe × (1 + Stufe / 50)
const REP_MAX := 300
const SEGMENT_METAL := 800.0      ## t Metall je Segment
const SEGMENT_FUEL := 60.0        ## t All-Treibstoff je gesetztem Segment
const SEGMENT_POWER := 40.0       ## MW je gesetztem Segment
const KATAPULT_RATE := 0.12       ## Segmente/s je Stufe
const DYSON_TOTAL := 2000
const MILESTONES: Array[int] = [10, 25, 50, 100, 150, 200]   ## je erreichte Stufe × 2
const FLIGHT := {"mond": 9.0, "guertel": 22.0, "sonne": 26.0, "fracht": 7.0}
const OFFLINE_RATE := [0.25, 0.5, 0.75]
const OFFLINE_MAX := 7.0 * 86400.0
const PRESTIGE_MIN := 0.10        ## ab 10 % Dyson-Sphäre

## Sonden: Ziel → {Name, Kosten, Bedingung, schaltet frei}
const PROBES: Array[Dictionary] = [
	{"key": "mond", "name": "Sonde zum Mond", "fuel": 150.0, "from": "erde", "opens": ["mond"],
		"desc": "Erkundet den Mond: Regolith, Eis am Südpol, Bauplätze."},
	{"key": "guertel", "name": "Sonde zum Asteroidengürtel", "fuel": 4000.0, "from": "erde", "opens": ["ceres", "vesta", "psyche"],
		"desc": "Erkundet Ceres, Vesta und Psyche im Asteroidengürtel."},
	{"key": "sonne", "name": "Sonde zur Sonne", "fuel": 6000.0, "from": "all", "opens": ["helios"],
		"desc": "Sucht einen Bauplatz nahe der Sonne für die Helios-Station. Startet von der Orbitalwerft mit Treibstoff aus dem All."},
]

## Kernmodule für Stationen (werden mit A am Körper gebaut)
const STATION_COST := {
	"werft": {"metall": 15000.0, "treibstoff": 5000.0},
	"helios": {"metall": 150000.0, "treibstoff": 50000.0},
}

# --- Missionen -----------------------------------------------------------------------------------
## typ: build (Gebäude b irgendwo, auf Körper on), level (Summe der Stufen von b ≥ n), launch (Sonde),
## stat (Statistikwert ≥ n), station, dyson (Anteil ≥ n). Belohnung: Lager + Freischaltung.
const MISSIONS: Array[Dictionary] = [
	{"name": "Treibstoff für den Aufbruch", "typ": "build", "b": "raffinerie", "n": 1,
		"text": "Baue eine Raffinerie auf der Erde.", "reward": {"erde": {"metall": 40.0}},
		"tipp": "Wähle mit dem Steuerkreuz einen freien Bauplatz um die Erde und drücke A."},
	{"name": "Raketenbau", "typ": "build", "b": "raketenwerft", "n": 1,
		"text": "Baue eine Raketenwerft.", "reward": {"erde": {"metall": 60.0}},
		"tipp": "Die Werft baut Raketen aus Erd-Metall, solange Platz im Lager ist."},
	{"name": "Startplatz", "typ": "build", "b": "rampe", "n": 1,
		"text": "Baue eine Startrampe.", "reward": {"erde": {"treibstoff": 100.0}},
		"tipp": "A auf der Startrampe öffnet die Startliste."},
	{"name": "Erster Start", "typ": "launch", "b": "mond", "n": 1,
		"text": "Starte die Sonde zum Mond.", "reward": {"erde": {"metall": 100.0}},
		"tipp": "Die Sonde braucht eine fertige Rakete und Treibstoff von der Erde."},
	{"name": "Fracht für den Mond", "typ": "stat", "b": "fracht_metall", "n": 400.0,
		"text": "Bringe 400 t Metall per Frachtrakete ins All.", "reward": {"all": {"metall": 100.0}},
		"tipp": "Jeder Start kostet viel Treibstoff – das bremst. Mit LB/RB wechselst du zum Mond."},
	{"name": "Fuß auf dem Mond", "typ": "build_on", "b": "bagger", "on": "mond", "n": 1,
		"text": "Baue ein Solarfeld und einen Regolith-Bagger auf dem Mond.", "also": "solar", "reward": {"all": {"metall": 120.0}},
		"tipp": "Gebäude im All bezahlst du aus dem All-Lager."},
	{"name": "Metall vom Mond", "typ": "stat", "b": "all_metall", "n": 1000.0,
		"text": "Gewinne 1.000 t Metall im All.", "reward": {"all": {"metall": 200.0}}, "unlock": "automatik",
		"tipp": "Die Regolith-Schmelze macht aus Mondstaub Metall und Sauerstoff. Belohnung: Startautomatik."},
	{"name": "Treibstoff vor Ort", "typ": "stat", "b": "all_treibstoff", "n": 2000.0,
		"text": "Stelle 2.000 t Treibstoff im All her.", "reward": {"all": {"metall": 300.0}}, "unlock": "tanken",
		"tipp": "Eisbohrer und Elektrolyse auf dem Mond. Belohnung: Orbitales Tanken – Starts kosten 60 % weniger Erd-Treibstoff."},
	{"name": "Ins Gürtelfeld", "typ": "launch", "b": "guertel", "n": 1,
		"text": "Starte die Sonde zum Asteroidengürtel.", "reward": {"all": {"metall": 600.0}},
		"tipp": "Weit draußen – die Sonde braucht viel Treibstoff."},
	{"name": "Schwarm", "typ": "build", "b": "drohnen", "n": 1,
		"text": "Setze Mining-Drohnen auf einem Asteroiden ab.", "reward": {"all": {"treibstoff": 400.0}},
		"tipp": "Was im Gürtel entsteht, bleibt erst im Lager des Asteroiden."},
	{"name": "Transportroute", "typ": "build", "b": "dock", "n": 1,
		"text": "Baue ein Frachterdock.", "reward": {"all": {"metall": 1000.0}},
		"tipp": "Das Dock bringt das Lager des Asteroiden ins All-Lager."},
	{"name": "Erzstrom", "typ": "stat", "b": "route_t", "n": 20000.0,
		"text": "Liefere 20.000 t über Transportrouten.", "reward": {"all": {"metall": 2000.0}},
		"tipp": "Erz-Raffinerien auf den Asteroiden machen aus Gestein Metall."},
	{"name": "Werft im All", "typ": "station", "b": "werft", "n": 1,
		"text": "Baue das Kernmodul der Orbitalwerft.", "reward": {"all": {"metall": 3000.0}},
		"tipp": "Wähle die Orbitalwerft neben der Erde und drücke A. Ab jetzt starten Sonden aus dem All."},
	{"name": "Von selbst", "typ": "build", "b": "replikator", "n": 1,
		"text": "Baue einen Replikator in der Werft.", "reward": {"all": {"regolith": 5000.0}},
		"tipp": "Replikatoren bauen sich selbst aus, solange Metall im All-Lager ist."},
	{"name": "Exponentiell", "typ": "level", "b": "replikator", "n": 200,
		"text": "Bringe die Replikatoren auf zusammen Stufe 200.", "reward": {"all": {"metall": 20000.0}},
		"tipp": "Mehr Regolith ins All: Bagger auf dem Mond, Regolith über die Routen."},
	{"name": "Zur Sonne", "typ": "launch", "b": "sonne", "n": 1,
		"text": "Starte die Sonde zur Sonne.", "reward": {"all": {"treibstoff": 10000.0}},
		"tipp": "Diese Sonde startet von der Orbitalwerft – mit Treibstoff aus dem All."},
	{"name": "Helios", "typ": "station", "b": "helios", "n": 1,
		"text": "Baue die Helios-Station.", "reward": {"all": {"metall": 30000.0}},
		"tipp": "Nahe der Sonne liefern Solarfelder fünfmal so viel."},
	{"name": "Das erste Segment", "typ": "stat", "b": "segmente", "n": 1.0,
		"text": "Setze das erste Segment der Dyson-Sphäre.", "reward": {"all": {"treibstoff": 20000.0}},
		"tipp": "Segmentfabrik und Segmentkatapult an der Helios-Station. Jedes Segment liefert Energie."},
	{"name": "Ein Zehntel", "typ": "dyson", "n": 0.10,
		"text": "Bringe die Dyson-Sphäre auf 10 %.", "reward": {"all": {"metall": 200000.0}},
		"tipp": "Ab jetzt ist ein neues Sonnensystem möglich (Übersicht mit Select)."},
	{"name": "Ein Viertel", "typ": "dyson", "n": 0.25,
		"text": "Bringe die Dyson-Sphäre auf 25 %.", "reward": {"all": {"metall": 500000.0}},
		"tipp": "Mehr Segmentfabriken, mehr Metall, mehr Treibstoff."},
	{"name": "Halbe Sonne", "typ": "dyson", "n": 0.5,
		"text": "Bringe die Dyson-Sphäre auf 50 %.", "reward": {"all": {"metall": 1000000.0}},
		"tipp": "Die Sphäre liefert immer mehr Energie."},
	{"name": "Die Sphäre ist geschlossen", "typ": "dyson", "n": 1.0,
		"text": "Vollende die Dyson-Sphäre.", "reward": {},
		"tipp": "Danach: ein neues Sonnensystem mit dauerhaften Technologien."},
]

# --- Technologien (bleiben über alle Sonnensysteme) --------------------------------------------------
## key, Name, Stufen, Preise je Stufe (Sternkarten), Beschreibung
const TECHS: Array[Dictionary] = [
	{"key": "triebwerke", "name": "Effiziente Triebwerke", "max": 3, "price": [2, 4, 6],
		"desc": "Starts von der Erde brauchen je Stufe 15 % weniger Treibstoff."},
	{"key": "bohrer", "name": "Bessere Bohrer", "max": 5, "price": [2, 3, 4, 6, 8],
		"desc": "Bergwerke, Bagger, Eisbohrer und Drohnen fördern je Stufe 25 % mehr."},
	{"key": "solar", "name": "Dünnschicht-Solar", "max": 5, "price": [2, 3, 4, 6, 8],
		"desc": "Kraftwerke und Solarfelder liefern je Stufe 20 % mehr Energie."},
	{"key": "werkzeug", "name": "Werkzeugbau", "max": 3, "price": [3, 5, 8],
		"desc": "Bauen und Ausbauen kostet je Stufe 10 % weniger."},
	{"key": "replikator", "name": "Replikator-Code", "max": 3, "price": [3, 5, 8],
		"desc": "Replikatoren wachsen je Stufe 30 % schneller."},
	{"key": "frachter", "name": "Große Frachter", "max": 3, "price": [2, 4, 6],
		"desc": "Frachterdocks transportieren je Stufe 30 % mehr."},
	{"key": "karten", "name": "Kartiertes System", "max": 1, "price": [4],
		"desc": "Der Mond ist von Anfang an erkundet."},
	{"key": "automatik", "name": "Startautomatik ab Werk", "max": 1, "price": [3],
		"desc": "Die Startautomatik ist von Anfang an freigeschaltet."},
	{"key": "kapital", "name": "Startkapital", "max": 3, "price": [2, 4, 6],
		"desc": "Je Stufe 500 t Metall und 500 t Treibstoff auf der Erde zum Start."},
	{"key": "offline", "name": "Fernsteuerung", "max": 2, "price": [4, 8],
		"desc": "Offline-Ertrag 25 % → 50 % → 75 % der Zeit."},
]

## Namen der Sonnensysteme (Prestige)
const SYSTEM_NAMES: Array[String] = ["Sol", "Lumen", "Aurora", "Kepler", "Vega", "Nova", "Altair", "Lyra", "Orion",
	"Helix", "Zenit", "Polaris", "Andros", "Cygna", "Tauri"]

static var B_BY_KEY: Dictionary = {}
static var BODY_BY_KEY: Dictionary = {}
static var BODY_INDEX: Dictionary = {}
static var TECH_BY_KEY: Dictionary = {}
static var PROBE_BY_KEY: Dictionary = {}
static var _built := false


static func ensure() -> void:
	if _built:
		return
	_built = true
	for b in BUILDINGS:
		B_BY_KEY[b["key"]] = b
	for i in BODIES.size():
		BODY_BY_KEY[BODIES[i]["key"]] = BODIES[i]
		BODY_INDEX[BODIES[i]["key"]] = i
	for t in TECHS:
		TECH_BY_KEY[t["key"]] = t
	for p in PROBES:
		PROBE_BY_KEY[p["key"]] = p


static func building(key: String) -> Dictionary:
	ensure()
	return B_BY_KEY.get(key, {})


static func body(key: String) -> Dictionary:
	ensure()
	return BODY_BY_KEY.get(key, {})


static func system_name(n: int) -> String:
	var base := SYSTEM_NAMES[(n - 1) % SYSTEM_NAMES.size()]
	var round_no := (n - 1) / SYSTEM_NAMES.size()
	return base if round_no == 0 else "%s %d" % [base, round_no + 1]


# --- Zahlenformat --------------------------------------------------------------------------------

const SUFFIX: Array[String] = ["Mio.", "Mrd.", "Bio.", "Brd.", "Trio.", "Trd."]


## 1234 → „1.234“, 12,34 → „12,3“, 1,5e6 → „1,50 Mio.“
static func fmt(x: float, decimals := 0) -> String:
	if is_nan(x) or is_inf(x):
		return "∞"
	if x < 0.0:
		return "-" + fmt(-x, decimals)
	if x < 100.0 and decimals > 0:
		var p := pow(10.0, decimals)
		var r := floorf(x * p + 0.0001) / p
		if is_equal_approx(r, floorf(r)):
			return str(int(r))
		return (("%." + str(decimals) + "f") % r).replace(".", ",")
	if x < 1.0e6:
		return _dots(int(floorf(x + 1e-6)))
	var e3 := int(floorf(log(x) / log(10.0) / 3.0))
	var m := x / pow(10.0, 3.0 * e3)
	if m >= 1000.0:
		e3 += 1
		m /= 1000.0
	elif m < 1.0:
		e3 -= 1
		m *= 1000.0
	var idx := e3 - 2
	if idx >= SUFFIX.size():
		var ex := int(floorf(log(x) / log(10.0) + 1e-9))
		return ("%.2f" % (x / pow(10.0, ex))).replace(".", ",") + "e" + str(ex)
	var digits := 2 if m < 10.0 else (1 if m < 100.0 else 0)
	m = floorf(m * pow(10.0, digits) + 1e-6) / pow(10.0, digits)
	return (("%." + str(digits) + "f") % m).replace(".", ",") + " " + SUFFIX[idx]


static func _dots(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## Tonnen: „1.234 t“
static func t(x: float) -> String:
	return fmt(x, 1 if x < 10.0 else 0) + " t"


## Rate: „+12,5/s“
static func rate(x: float) -> String:
	if absf(x) < 0.05:
		return "±0/s"
	return ("+" if x > 0 else "−") + fmt(absf(x), 1) + "/s"


## Energie aus MW: „850 MW“, „12,5 GW“
static func power(mw: float) -> String:
	if mw >= 1.0e6:
		return fmt(mw / 1.0e6, 1) + " TW"
	if mw >= 1000.0:
		return fmt(mw / 1000.0, 1) + " GW"
	return fmt(mw, 1) + " MW"


static func duration(sec: float) -> String:
	var s := int(maxf(sec, 0.0))
	if s >= 86400:
		return "%d d %d h" % [s / 86400, (s % 86400) / 3600]
	if s >= 3600:
		return "%d h %d min" % [s / 3600, (s % 3600) / 60]
	if s >= 60:
		return "%d min %d s" % [s / 60, s % 60]
	return "%d s" % s


static func pct(x: float) -> String:
	var v := x * 100.0
	if v < 10.0 and absf(v - roundf(v)) >= 0.05:
		return ("%.1f %%" % v).replace(".", ",")
	return "%d %%" % int(floorf(v + 1e-6))


## Kosten als Text: „120 t Metall · 60 t Treibstoff“
static func cost_text(c: Dictionary) -> String:
	var parts: Array[String] = []
	for k in ["metall", "treibstoff", "regolith", "eis"]:
		if c.has(k) and float(c[k]) > 0.0:
			parts.append("%s %s" % [t(float(c[k])), RES_NAME[k]])
	return " · ".join(parts) if not parts.is_empty() else "kostenlos"
