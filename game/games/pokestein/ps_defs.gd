class_name PSDefs
extends RefCounted
## Grunddaten von Pokestein: Typen und Typentabelle, Werte, Fähigkeiten, Tageszeiten, Erfahrungskurven.

const DT := 1.0 / 90.0
const MAX_LEVEL := 60
const TEAM_MAX := 6
const W := 320
const H := 200
const TILE := 16

# --- Typen -----------------------------------------------------------------------------------------

const TYPES := ["Normal", "Glut", "Flut", "Flora", "Blitz", "Fels", "Erde", "Wind", "Frost", "Faust", "Gift",
	"Käfer", "Geist", "Kristall", "Urzeit"]

const TYPE_COLORS := {
	"Normal": Color8(168, 164, 140), "Glut": Color8(236, 112, 56), "Flut": Color8(84, 140, 232),
	"Flora": Color8(104, 190, 80), "Blitz": Color8(244, 204, 52), "Fels": Color8(176, 150, 92),
	"Erde": Color8(196, 150, 84), "Wind": Color8(150, 176, 236), "Frost": Color8(126, 212, 222),
	"Faust": Color8(196, 64, 52), "Gift": Color8(160, 76, 176), "Käfer": Color8(164, 184, 40),
	"Geist": Color8(110, 92, 160), "Kristall": Color8(232, 110, 176), "Urzeit": Color8(118, 72, 210),
}

## Angreifer → {Verteidiger: Faktor}; nicht genannt = 1
const CHART := {
	"Normal": {"Fels": 0.5, "Kristall": 0.5, "Geist": 0.0},
	"Glut": {"Flora": 2.0, "Frost": 2.0, "Käfer": 2.0, "Glut": 0.5, "Flut": 0.5, "Fels": 0.5, "Urzeit": 0.5},
	"Flut": {"Glut": 2.0, "Fels": 2.0, "Erde": 2.0, "Flut": 0.5, "Flora": 0.5, "Urzeit": 0.5},
	"Flora": {"Flut": 2.0, "Fels": 2.0, "Erde": 2.0, "Glut": 0.5, "Flora": 0.5, "Gift": 0.5, "Wind": 0.5, "Käfer": 0.5, "Urzeit": 0.5},
	"Blitz": {"Flut": 2.0, "Wind": 2.0, "Kristall": 2.0, "Blitz": 0.5, "Flora": 0.5, "Urzeit": 0.5, "Erde": 0.0},
	"Fels": {"Glut": 2.0, "Frost": 2.0, "Wind": 2.0, "Käfer": 2.0, "Faust": 0.5, "Erde": 0.5},
	"Erde": {"Glut": 2.0, "Blitz": 2.0, "Fels": 2.0, "Gift": 2.0, "Flora": 0.5, "Käfer": 0.5, "Wind": 0.0},
	"Wind": {"Flora": 2.0, "Faust": 2.0, "Käfer": 2.0, "Blitz": 0.5, "Fels": 0.5, "Kristall": 0.5},
	"Frost": {"Flora": 2.0, "Erde": 2.0, "Wind": 2.0, "Urzeit": 2.0, "Glut": 0.5, "Flut": 0.5, "Frost": 0.5},
	"Faust": {"Normal": 2.0, "Fels": 2.0, "Frost": 2.0, "Kristall": 2.0, "Gift": 0.5, "Wind": 0.5, "Käfer": 0.5, "Geist": 0.0},
	"Gift": {"Flora": 2.0, "Käfer": 2.0, "Gift": 0.5, "Erde": 0.5, "Fels": 0.5, "Geist": 0.5, "Kristall": 0.0},
	"Käfer": {"Flora": 2.0, "Kristall": 2.0, "Glut": 0.5, "Wind": 0.5, "Faust": 0.5, "Geist": 0.5, "Gift": 0.5},
	"Geist": {"Geist": 2.0, "Kristall": 2.0, "Normal": 0.0, "Faust": 0.5},
	"Kristall": {"Faust": 2.0, "Gift": 2.0, "Kristall": 0.5, "Fels": 0.5},
	"Urzeit": {"Urzeit": 2.0, "Kristall": 0.5},
}


static func eff(atk: String, def: String) -> float:
	var row: Dictionary = CHART.get(atk, {})
	return float(row.get(def, 1.0))


static func eff_types(atk: String, defs: Array) -> float:
	var f := 1.0
	for d: String in defs:
		f *= eff(atk, d)
	return f


# --- Werte -------------------------------------------------------------------------------------------

## Reihenfolge der Werte in allen Listen
const STATS := ["lp", "kraft", "haerte", "essenz", "wille", "tempo"]
const STAT_NAMES := {"lp": "LP", "kraft": "Kraft", "haerte": "Härte", "essenz": "Essenz", "wille": "Wille", "tempo": "Tempo",
	"genau": "Genauigkeit", "ausweich": "Ausweichen"}

## Stufen −6 … +6
static func stage_mult(st: int) -> float:
	return (2.0 + st) / 2.0 if st >= 0 else 2.0 / (2.0 - st)


static func acc_mult(st: int) -> float:
	return (3.0 + st) / 3.0 if st >= 0 else 3.0 / (3.0 - st)


# --- Zustände ------------------------------------------------------------------------------------------

const STATUS_NAMES := {"": "", "brand": "Brand", "gift": "Gift", "laehm": "Lähmung", "schlaf": "Schlaf", "frost": "Frost"}
const STATUS_SHORT := {"brand": "BRD", "gift": "GIF", "laehm": "LÄH", "schlaf": "SLF", "frost": "FRO"}
const STATUS_COLORS := {"brand": Color8(232, 96, 56), "gift": Color8(160, 80, 176), "laehm": Color8(220, 186, 40),
	"schlaf": Color8(140, 140, 160), "frost": Color8(110, 196, 220)}

# --- Tag und Nacht -----------------------------------------------------------------------------------------
## Eigene Spieluhr (nicht die Uhr des Decks): 24 Spielstunden dauern 20 Minuten.
## Wirkung auf Wesen mit Rhythmus nur draußen: „tag“ stark bei Tag, schwach bei Nacht; „nacht“ umgekehrt.
## Morgen- und Abenddämmerung sind neutral. Unter Tage gibt es weder Tag noch Nacht.

const DAY_MINUTES := 1440
const REAL_SECONDS_PER_DAY := 1200.0
const MIN_PER_SEC := DAY_MINUTES / REAL_SECONDS_PER_DAY
const RHYTHM_GOOD := 1.25        ## Kraft und Essenz in der eigenen Zeit
const RHYTHM_GOOD_TEMPO := 1.1
const RHYTHM_BAD := 0.8          ## Kraft und Essenz in der falschen Zeit

## Phase zu einer Spielminute: "morgen" (5–7 Uhr), "tag" (7–19), "abend" (19–21), "nacht" (21–5)
static func phase(minute: int) -> String:
	var h := (minute / 60) % 24
	if h >= 5 and h < 7:
		return "morgen"
	if h >= 7 and h < 19:
		return "tag"
	if h >= 19 and h < 21:
		return "abend"
	return "nacht"


static func clock_text(minute: int) -> String:
	return "%02d:%02d" % [(minute / 60) % 24, minute % 60]


const PHASE_NAMES := {"morgen": "Morgen", "tag": "Tag", "abend": "Abend", "nacht": "Nacht", "unter": "Unter Tage"}

# --- Erfahrung ------------------------------------------------------------------------------------------------

## Erfahrung für eine Stufe: Gruppe "schnell" 0,8·n³, "mittel" n³, "langsam" 1,25·n³
static func exp_for(level: int, group: String) -> int:
	var n := float(level)
	match group:
		"schnell":
			return int(0.8 * n * n * n)
		"langsam":
			return int(1.25 * n * n * n)
	return int(n * n * n)


# --- Fähigkeiten ----------------------------------------------------------------------------------------------

const ABILITIES := {
	"stachelglut": ["Stachelglut", "Wer es berührt, kann sich verbrennen (30 %)."],
	"dammbau": ["Dammbau", "Härte steigt, wenn es von Körper-Attacken getroffen wird."],
	"sonnenkind": ["Sonnenkind", "Bei Tag unter freiem Himmel Essenz ×1,3."],
	"mondkind": ["Mondkind", "Nachts heilt es jede Runde 1/16 seiner LP."],
	"nachtjaeger": ["Nachtjäger", "Nachts treffen seine Attacken leichter kritisch."],
	"zwielicht": ["Zwielicht", "Tag und Nacht schwächen es nie."],
	"felshaut": ["Felshaut", "Körper-Attacken schaden ihm nur zu 75 %."],
	"schwebend": ["Schwebend", "Erde-Attacken treffen es nicht."],
	"giftstachel": ["Giftstachel", "Wer es berührt, kann vergiftet werden (30 %)."],
	"statik": ["Statik", "Wer es berührt, kann gelähmt werden (30 %)."],
	"flammkoerper": ["Flammkörper", "Wer es berührt, kann sich verbrennen (30 %)."],
	"dickfell": ["Dickfell", "Glut- und Frost-Attacken schaden nur halb."],
	"robust": ["Robust", "Übersteht mit vollen LP jeden Treffer mit 1 LP."],
	"einschuechtern": ["Einschüchtern", "Senkt beim Erscheinen die Kraft des Gegners."],
	"wasserspeicher": ["Wasserspeicher", "Flut-Attacken heilen es, statt zu schaden."],
	"blitzfaenger": ["Blitzfänger", "Blitz-Attacken heilen es, statt zu schaden."],
	"wachsam": ["Wachsam", "Schläft nie ein."],
	"immunitaet": ["Immunität", "Wird nie vergiftet."],
	"brandschutz": ["Brandschutz", "Verbrennt sich nie."],
	"technik": ["Technik", "Attacken bis Stärke 60 wirken ×1,5."],
	"sturkopf": ["Sturkopf", "Erleidet keinen Rückstoß."],
	"glueckspilz": ["Glückspilz", "Trifft leichter kritisch."],
	"verbissen": ["Verbissen", "Mit einem Zustand Kraft ×1,5 (Brand halbiert nicht)."],
	"pilzsporen": ["Pilzsporen", "Wer es berührt, kann schlafen, sich vergiften oder lähmen (30 %)."],
	"kristallklar": ["Kristallklar", "Gegner können seine Werte nicht senken."],
	"echolot": ["Echolot", "Seine Genauigkeit sinkt nie; trifft auch Ausweichende."],
	"hoehlenkind": ["Höhlenkind", "Unter Tage Kraft und Essenz ×1,2."],
	"schwarm": ["Schwarm", "Bei wenig LP Käfer-Attacken ×1,5."],
	"glutkern": ["Glutkern", "Bei wenig LP Glut-Attacken ×1,5."],
	"quellkern": ["Quellkern", "Bei wenig LP Flut-Attacken ×1,5."],
	"wurzelkern": ["Wurzelkern", "Bei wenig LP Flora-Attacken ×1,5."],
	"schnellstart": ["Schnellstart", "Tempo steigt am Ende jeder Runde."],
	"steinwille": ["Steinwille", "Sehr effektive Treffer schaden ihm nur zu 75 %."],
	"erdung": ["Erdung", "Blitz-Attacken treffen es nicht."],
	"frostschild": ["Frostschild", "Frost-Attacken schaden halb; friert nie ein."],
	"leuchtstaub": ["Leuchtstaub", "Nachts senkt sein Schimmer die Genauigkeit der Gegner."],
	"urinstinkt": ["Urinstinkt", "Urzeit-Attacken wirken ×1,2; nie eingeschüchtert."],
	"dornen": ["Dornen", "Wer es berührt, verliert 1/8 seiner LP."],
	"regenerat": ["Regenerat", "Heilt 1/3 seiner LP beim Auswechseln."],
	"kraftprotz": ["Kraftprotz", "Kraft ×1,3."],
	"windreiter": ["Windreiter", "Wind-Attacken wirken ×1,2; Tempo +1 beim Erscheinen."],
	"urahn": ["Urahn", "Alle Werte steigen leicht, wenn es Schaden nimmt."],
}


static func ability_name(id: String) -> String:
	return String((ABILITIES.get(id, ["?", ""]) as Array)[0])


static func ability_text(id: String) -> String:
	return String((ABILITIES.get(id, ["?", ""]) as Array)[1])
