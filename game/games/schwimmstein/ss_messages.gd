class_name SSMessages
extends RefCounted
## Die 40 Flaschenposten (Botschaften früherer Besucher der Hallen) und die Sammlung.
## Jede gefundene Flasche enthält die nächste noch unbekannte Botschaft – so erzählen sie der Reihe nach
## eine kleine Geschichte (Wanda, die Aufpasserin; Ole, der Kartograf; Pim; Frau Lindqvist; Kapitän
## Brask; A. & J.; die Sage vom Schwimmstein). Sind alle gefunden, sind weitere Flaschen leer.
## Gespeichert in user://schwimmstein.cfg (Sammlung, Zahl der Flaschen, Strecke, Einstellungen).

const PATH := "user://schwimmstein.cfg"
const FORMAT := 1

const TEXTS := [
	["Wer das hier findet: Willkommen in den Hallen. Das Wasser ist warm, die Säulen sind freundlich. Wenn du dich verirrst – das gehört dazu.", "W."],
	["Tag 1 meiner Vermessung. Ich zeichne jeden Kanal und jede Halle. Morgen bin ich fertig, denke ich.", "Ole, Kartograf"],
	["Tag 9. Meine Karte stimmt nicht mehr. Die Kanäle liegen anders als gestern. Oder ich.", "Ole"],
	["Ich habe Mama gesagt, ich gehe nur kurz Wasser holen. Das ist jetzt schon sehr kurz her. Hier ist es schön.", "Pim (7)"],
	["Notiz zur Flora: Die Ranken wachsen nur dort, wo Licht durch die Oberlichter fällt. Sie wachsen dem Licht entgegen, nicht dem Boden. Bemerkenswert.", "E. Lindqvist"],
	["Hinter jedem Wasserfall ist es still. Probier es aus.", "W."],
	["Ich war vierzig Jahre Seemann. Hier gibt es keinen Horizont, nur den nächsten Bogen. Trotzdem riecht es nach Meer.", "Kapitän Brask"],
	["An die Person mit dem blauen Rucksack: Du paddelst falsch herum. Nur ein Scherz. Weiter so.", "W."],
	["Man erzählt sich, irgendwo hier liegt der Schwimmstein. Ein Stein, der nicht sinkt. Solange er schwimmt, fließt das Wasser.", "unbekannt"],
	["Die Bahnenbecken sind die ältesten Hallen. Wer dort zehn Bahnen schwimmt, hört angeblich eine Glocke. Ich habe es probiert. Es war nur mein Magen.", "Pim"],
	["Wir haben uns im Kuppelsaal kennengelernt, unter dem großen Wasserfall. Jetzt fahren wir jeden Abend dorthin zurück.", "A. & J."],
	["Tag 23. Ich habe aufgehört, Karten zu zeichnen. Ich zeichne jetzt nur noch, wie sich die Hallen anfühlen.", "Ole"],
	["Die Kammern sind nicht leer. Sie warten nur.", "W."],
	["Wer ein Schwan-Tretboot sieht, das allein fährt: Das ist Gustav. Es gehört niemandem. Lasst es fahren.", "unbekannt"],
	["Flora, Fortsetzung: Die Farne in den Beeten drehen sich nachts zur Mitte der Halle. Ich weiß nicht, wo hier die Nacht ist, aber sie tun es.", "E. Lindqvist"],
	["Der Luftzug kommt immer aus einer anderen Richtung. Ich glaube, die Hallen atmen.", "Kapitän Brask"],
	["Ich habe einen Schwimmstein gefunden! Es war nur ein Bimsstein. Er schwimmt trotzdem. Ich behalte ihn.", "Pim"],
	["Wenn du müde bist: Leg dich auf einen Steg und hör den Wasserfällen zu. Es gibt hier keine Eile.", "W."],
	["Das Wasser ist so klar, dass man die Fugen am Boden zählen kann. Ich bin bei 41 806.", "anonym"],
	["Tag 40. Ich glaube, die Hallen bauen sich hinter mir neu, damit ich nie zweimal dasselbe sehe. Wie aufmerksam von ihnen.", "Ole"],
	["Ein Tipp zum Kajak: Wenn du kenterst, halt die Luft an und lächle. Dann Y.", "W."],
	["Wir wollten nur einen Nachmittag bleiben. Das war vor drei Sommern. Bereut haben wir keinen Tag.", "A. & J."],
	["Es gibt eine Halle, in der alle Wasserfälle gleichzeitig verstummen. Nur für einen Atemzug. Dann geht es weiter, als wäre nichts gewesen.", "unbekannt"],
	["Flora, Schluss: Ich habe aufgehört, die Pflanzen zu bestimmen. Sie haben angefangen, mich zu bestimmen. Ich bin jetzt »große, freundliche Gießkanne«.", "E. Lindqvist"],
	["Mein Kompass dreht sich hier im Kreis. Ich habe ihn trotzdem behalten. Er ist ein sehr guter Kreis-Zeiger.", "Kapitän Brask"],
	["Mama, falls du das liest: Mir geht es gut. Ich habe ein Ruderboot und einen Bimsstein.", "Pim"],
	["Die Lampen in den Kanälen hat niemand angezündet. Sie brennen einfach. Ich habe aufgehört, mich zu wundern.", "W."],
	["Wer die Flaschen sammelt, sammelt auch uns ein bisschen ein. Danke.", "alle, die hier waren"],
	["Ich habe den Schwimmstein gesehen. Er lag in einer Kammer auf dem Wasser und leuchtete wie ein Oberlicht. Als ich näher kam, war er fort.", "unbekannt"],
	["Tag 61. Ich habe eine Halle gefunden, die aussieht wie mein Kinderzimmer, nur mit Wasser und Säulen. Ich war nicht traurig.", "Ole"],
	["Falls du segelst: Gegen den Wind geht es nicht. Im Zickzack schon. Das gilt auch für fast alles andere.", "Kapitän Brask"],
	["Heute habe ich Pim wiedergetroffen. Er ist jetzt groß und baut Boote. Er hat mir einen Schwan geschenkt. Er heißt Gustav.", "W."],
	["Ich bin Wanda. Ich passe hier auf, seit ich denken kann. Ich musste nie jemanden retten, es ist nie jemand untergegangen. Das ist der schönste Beruf der Welt.", "Wanda"],
	["Die Hallen haben kein Ende. Ich habe es nachgerechnet. Das Ergebnis war ein Wasserfall.", "Ole"],
	["Wer schnell fährt, sieht viele Hallen. Wer langsam fährt, sieht sie richtig. Beides ist gut.", "W."],
	["Wir haben unsere Namen in eine Fuge im Kuppelsaal geritzt. Wenn du sie findest, sag Hallo. Wenn nicht, auch.", "A. & J."],
	["Der Schwimmstein ist kein Stein, glaube ich. Er ist ein Versprechen: dass immer irgendwo Licht durch die Decke fällt.", "E. Lindqvist"],
	["Ich bin zu alt für das Meer, aber nicht für die Hallen. Hier rudert man nie gegen den Sturm, nur durch Licht.", "Kapitän Brask"],
	["Wanda sagt, irgendwann kommt jemand mit einem blauen Rucksack, der alle Flaschen findet. Wir haben gelacht. Jetzt schreiben wir trotzdem.", "Pim"],
	["Du hast sie alle gefunden. Dann gehören die Hallen jetzt auch dir. Pass gut auf sie auf – und wenn du magst, schreib selbst eine Flasche.", "W."],
]

var found: Array[int] = []      ## gefundene Botschaften in der Reihenfolge des Findens
var bottles := 0                ## gefundene Flaschen insgesamt (auch leere)
var distance := 0.0             ## gefahrene Strecke (m)
var boat := 0
var reflections := true
var _extra := {}                ## unbekannte Einträge neuerer Versionen bleiben erhalten


static func count() -> int:
	return TEXTS.size()


## Nächste Botschaft für eine gefundene Flasche (−1 = leer, alle gefunden).
func take_next() -> int:
	bottles += 1
	for i in TEXTS.size():
		if not found.has(i):
			found.append(i)
			return i
	return -1


func has_found(i: int) -> bool:
	return found.has(i)


static func text(i: int) -> String:
	return str(TEXTS[i][0])


static func sender(i: int) -> String:
	return str(TEXTS[i][1])


func load_file(path := PATH) -> void:
	var cf := ConfigFile.new()
	if not FileAccess.file_exists(path) or cf.load(path) != OK:
		return
	var f: Variant = cf.get_value("sammlung", "gefunden", [])
	found.clear()
	if f is Array:
		for v: Variant in f:
			if not (v is int or v is float):
				continue
			var n := int(v)
			if n >= 0 and n < TEXTS.size() and not found.has(n):
				found.append(n)
	bottles = maxi(int(cf.get_value("sammlung", "flaschen", found.size())), found.size())
	distance = maxf(0.0, float(cf.get_value("statistik", "strecke_m", 0.0)))
	boat = clampi(int(cf.get_value("spiel", "boot", 0)), 0, 7)
	reflections = bool(cf.get_value("spiel", "spiegelungen", true))
	_extra.clear()
	for sec in cf.get_sections():
		for key in cf.get_section_keys(sec):
			if not _known(sec, key):
				_extra[sec + "/" + key] = cf.get_value(sec, key)


static func _known(sec: String, key: String) -> bool:
	return (sec == "sammlung" and key in ["gefunden", "flaschen"]) or (sec == "statistik" and key == "strecke_m") \
		or (sec == "spiel" and key in ["boot", "spiegelungen", "format"])


func save_file(path := PATH) -> void:
	var cf := ConfigFile.new()
	for k: String in _extra:
		var parts := k.split("/", false, 1)
		if parts.size() == 2:
			cf.set_value(parts[0], parts[1], _extra[k])
	cf.set_value("spiel", "format", FORMAT)
	cf.set_value("spiel", "boot", boat)
	cf.set_value("spiel", "spiegelungen", reflections)
	var arr: Array = []
	for n in found:
		arr.append(n)
	cf.set_value("sammlung", "gefunden", arr)
	cf.set_value("sammlung", "flaschen", bottles)
	cf.set_value("statistik", "strecke_m", snappedf(distance, 0.1))
	cf.save(path)
