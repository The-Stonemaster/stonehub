class_name PSItems
extends RefCounted
## Gegenstände. Felder: n Name · cat Tasche ("heil", "fang", "feld", "schluessel") · price Preis in Muscheln (0 = unverkäuflich)
## heal LP (-1 = alle) · revive Anteil · cure Zustand ("*" = alle) · pp Einsätze für alle Attacken · ball Fangfaktor
## time Fangstein-Bedingung · level +Stufen · d Beschreibung

const ITEMS := {
	"heilkraut": {"n": "Heilkraut", "cat": "heil", "price": 150, "heal": 20, "d": "Ein bitteres Kraut. Heilt 20 LP."},
	"heilsalbe": {"n": "Heilsalbe", "cat": "heil", "price": 450, "heal": 60, "d": "Eine kühlende Salbe. Heilt 60 LP."},
	"grosssalbe": {"n": "Großsalbe", "cat": "heil", "price": 950, "heal": 150, "d": "Eine starke Salbe. Heilt 150 LP."},
	"vollsalbe": {"n": "Vollsalbe", "cat": "heil", "price": 2000, "heal": -1, "d": "Heilt alle LP."},
	"belebungskraut": {"n": "Belebungskraut", "cat": "heil", "price": 1200, "revive": 0.5, "d": "Weckt ein besiegtes Wesen mit halben LP auf."},
	"allheilbeere": {"n": "Allheilbeere", "cat": "heil", "price": 400, "cure": "*", "d": "Heilt jeden Zustand."},
	"gegengift": {"n": "Gegengift", "cat": "heil", "price": 100, "cure": "gift", "d": "Heilt eine Vergiftung."},
	"brandsalbe": {"n": "Brandsalbe", "cat": "heil", "price": 150, "cure": "brand", "d": "Heilt Verbrennungen."},
	"quellwasser": {"n": "Quellwasser", "cat": "heil", "price": 1200, "pp": 10, "d": "Frisches Quellwasser. Füllt jede Attacke um 10 Einsätze auf."},
	"urbeere": {"n": "Urbeere", "cat": "heil", "price": 0, "level": 1, "d": "Eine uralte, seltene Beere. Ein Wesen steigt um eine Stufe."},
	"fangstein": {"n": "Fangstein", "cat": "fang", "price": 200, "ball": 1.0, "d": "Ein glatter Stein mit eingeritztem Bannzeichen. Fängt wilde Wesen."},
	"bannstein": {"n": "Bannstein", "cat": "fang", "price": 600, "ball": 1.5, "d": "Mit stärkerem Bannzeichen. Fängt besser als ein Fangstein."},
	"kristallstein": {"n": "Kristallstein", "cat": "fang", "price": 1200, "ball": 2.0, "d": "Aus geschliffenem Kristall. Fängt sehr gut."},
	"nachtstein": {"n": "Nachtstein", "cat": "fang", "price": 1000, "ball": 3.0, "time": "nacht", "d": "Nachts oder unter Tage dreimal so gut, sonst wie ein Fangstein."},
	"sonnenstein": {"n": "Sonnenstein", "cat": "fang", "price": 1000, "ball": 3.0, "time": "tag", "d": "Bei Tag unter freiem Himmel dreimal so gut, sonst wie ein Fangstein."},
	"meisterstein": {"n": "Meisterstein", "cat": "fang", "price": 0, "ball": 255.0, "d": "Der Stein der ersten Trainerin. Fängt jedes Wesen."},
	"duftrauch": {"n": "Duftrauch", "cat": "feld", "price": 350, "repel": 120, "d": "Hält wilde Wesen für 120 Schritte fern."},
	"hoehlenseil": {"n": "Höhlenseil", "cat": "feld", "price": 550, "escape": true, "d": "Führt aus einer Höhle oder Fundstätte zurück zum Eingang."},
	"baerenschaedel": {"n": "Bärenschädel", "cat": "schluessel", "price": 0, "fossil": "hoehlenbaer", "d": "Ein uralter Schädel. Im Museum könnte man mehr daraus machen."},
	"saebelkiefer": {"n": "Säbelkiefer", "cat": "schluessel", "price": 0, "fossil": "saebelzahn", "d": "Ein Kiefer mit riesigen Zähnen. Ein Fall für das Museum."},
	"riesengeweih": {"n": "Riesengeweih", "cat": "schluessel", "price": 0, "fossil": "riesenhirsch", "d": "Ein gewaltiges Geweih aus dem Eis. Das Museum wird staunen."},
	"feldbuch": {"n": "Feldbuch", "cat": "schluessel", "price": 0, "d": "Dein Forschungsbuch mit der Chronik aller Wesen."},
}

const CATS := ["heil", "fang", "feld", "schluessel"]
const CAT_NAMES := {"heil": "Heilung", "fang": "Fangsteine", "feld": "Ausrüstung", "schluessel": "Wichtiges"}


static func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {"n": id, "cat": "schluessel", "price": 0, "d": ""})


static func item_name(id: String) -> String:
	return String(get_item(id)["n"])
