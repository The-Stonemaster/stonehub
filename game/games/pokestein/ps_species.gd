class_name PSSpecies
extends RefCounted
## Alle Wesen von Felsmark (Chronik-Reihenfolge).
## Felder: n Name · art Gattung · t Typen · b Grundwerte [LP, Kraft, Härte, Essenz, Wille, Tempo] · ab Fähigkeit
## rh Rhythmus ("tag", "nacht" oder "") · line Lernliste · st Stufe in der Entwicklungslinie
## evo [Ziel, Stufe, Bedingung ("", "tag", "nacht")] · exp Erfahrungsgruppe · cr Fangrate (3–255)
## txt Chronik-Text · fossil (nur aus Fossilien) · legend (Legende)

const ORDER := ["moosruessel", "moosmammut", "urwaldmammut", "glimmigel", "glutigel", "magmaigel", "bibbel", "bachbiber",
	"dammbiber", "spaetzle", "turmfalk", "murmli", "pfiffmurmel", "raupel", "mottlicht", "kaeferling", "geweihkaefer",
	"funkhoernchen", "blitzhoernchen", "kaulquapp", "teichfrosch", "moorkroete", "pilzlein", "fliegenpilz", "torfling",
	"moorgeist", "natterli", "giftnatter", "irrlicht", "irrfeuer", "menhirchen", "grossmenhir", "buddel", "schaufelmull",
	"flederling", "nachtfluegler", "gluehwurm", "quarzkitz", "quarzhirsch", "tropfling", "stalagmor", "grottenolm",
	"glitzerspinne", "bockling", "steinbock", "moewi", "sturmmoewe", "knipser", "panzerkrabbe", "zitterling", "zitteraal",
	"schlackling", "lavaschnecke", "wollni", "wollnashorn", "frostkauz", "firnhase", "gipfeladler", "flint", "flintechse",
	"flintdrache", "hoehlenbaer", "saebelzahn", "riesenhirsch", "lithara"]

const SPECIES := {
	"moosruessel": {"n": "Moosrüssel", "art": "Mooskalb", "t": ["Flora"], "b": [55, 54, 58, 45, 52, 46], "ab": "wurzelkern", "rh": "tag",
		"line": "moos", "st": 1, "evo": ["moosmammut", 16, ""], "exp": "langsam", "cr": 45,
		"txt": "Trägt ein Moospolster auf dem Rücken, das bei Sonne wächst. Die Steinzeit-Tafel zeigt es neben einem Lagerfeuer."},
	"moosmammut": {"n": "Moosmammut", "art": "Moosmammut", "t": ["Flora"], "b": [72, 70, 76, 58, 68, 61], "ab": "wurzelkern", "rh": "tag",
		"line": "moos", "st": 2, "evo": ["urwaldmammut", 34, ""], "exp": "langsam", "cr": 45,
		"txt": "In seinem Moos blühen kleine Blumen. Es wandert langsam und lässt eine grüne Spur zurück."},
	"urwaldmammut": {"n": "Urwaldmammut", "art": "Urwald", "t": ["Flora", "Urzeit"], "b": [100, 108, 100, 70, 90, 57], "ab": "wurzelkern", "rh": "tag",
		"line": "moos", "st": 3, "evo": [], "exp": "langsam", "cr": 45,
		"txt": "Auf seinem Rücken wächst ein ganzer kleiner Wald. Forscher glauben, dass seine Art die Eiszeit überdauert hat."},
	"glimmigel": {"n": "Glimmigel", "art": "Funkenigel", "t": ["Glut"], "b": [44, 50, 42, 62, 48, 64], "ab": "stachelglut", "rh": "nacht",
		"line": "igel", "st": 1, "evo": ["glutigel", 16, ""], "exp": "langsam", "cr": 45,
		"txt": "Nachts glimmen seine Stachelspitzen wie Glut. Bei Tag rollt es sich gern zu einem warmen Ball zusammen."},
	"glutigel": {"n": "Glutigel", "art": "Glutigel", "t": ["Glut"], "b": [58, 64, 56, 80, 62, 85], "ab": "stachelglut", "rh": "nacht",
		"line": "igel", "st": 2, "evo": ["magmaigel", 34, ""], "exp": "langsam", "cr": 45,
		"txt": "Aus seinen Stacheln züngeln kleine Flammen. In kalten Nächten wärmten sich die ersten Menschen an ihm."},
	"magmaigel": {"n": "Magmaigel", "art": "Magmaigel", "t": ["Glut", "Fels"], "b": [78, 84, 96, 109, 80, 78], "ab": "stachelglut", "rh": "nacht",
		"line": "igel", "st": 3, "evo": [], "exp": "langsam", "cr": 45,
		"txt": "Sein Panzer ist zu Stein erstarrte Lava. Durch die Risse leuchtet die Glut in seinem Inneren."},
	"bibbel": {"n": "Bibbel", "art": "Bachbiber", "t": ["Flut"], "b": [54, 56, 58, 50, 50, 42], "ab": "dammbau", "rh": "",
		"line": "biber", "st": 1, "evo": ["bachbiber", 16, ""], "exp": "langsam", "cr": 45,
		"txt": "Nagt aus Neugier an allem, was es findet. Sein flacher Schwanz klatscht aufs Wasser, wenn es sich freut."},
	"bachbiber": {"n": "Bachbiber", "art": "Bachbiber", "t": ["Flut"], "b": [70, 74, 74, 64, 64, 59], "ab": "dammbau", "rh": "",
		"line": "biber", "st": 2, "evo": ["dammbiber", 34, ""], "exp": "langsam", "cr": 45,
		"txt": "Trägt immer einen Lieblingsstock bei sich. Mit ihm schlägt es Wellen und wehrt Angreifer ab."},
	"dammbiber": {"n": "Dammbiber", "art": "Dammbauer", "t": ["Flut", "Erde"], "b": [100, 104, 110, 70, 86, 55], "ab": "dammbau", "rh": "",
		"line": "biber", "st": 3, "evo": [], "exp": "langsam", "cr": 45,
		"txt": "Baut in einer Nacht einen Damm, der einen ganzen Fluss staut. Sein Fell ist mit Lehm verstärkt."},
	"spaetzle": {"n": "Spätzle", "art": "Spatz", "t": ["Normal", "Wind"], "b": [40, 45, 38, 35, 35, 57], "ab": "windreiter", "rh": "tag",
		"line": "spatz", "st": 1, "evo": ["turmfalk", 18, ""], "exp": "schnell", "cr": 255,
		"txt": "Zwitschert schon vor Sonnenaufgang. Nachts schläft es tief und fest in Hecken."},
	"turmfalk": {"n": "Turmfalk", "art": "Falke", "t": ["Normal", "Wind"], "b": [70, 80, 64, 55, 58, 98], "ab": "windreiter", "rh": "tag",
		"line": "spatz", "st": 2, "evo": [], "exp": "schnell", "cr": 120,
		"txt": "Steht im Wind still in der Luft und stößt blitzschnell herab. Brütet gern auf alten Türmen."},
	"murmli": {"n": "Murmli", "art": "Murmeltier", "t": ["Normal"], "b": [52, 48, 42, 30, 38, 50], "ab": "wachsam", "rh": "tag",
		"line": "murmel", "st": 1, "evo": ["pfiffmurmel", 20, ""], "exp": "mittel", "cr": 255,
		"txt": "Hält auf Steinen Wache und pfeift bei Gefahr. Es hält einen langen Winterschlaf."},
	"pfiffmurmel": {"n": "Pfiffmurmel", "art": "Murmeltier", "t": ["Normal"], "b": [86, 80, 66, 50, 64, 84], "ab": "wachsam", "rh": "tag",
		"line": "murmel", "st": 2, "evo": [], "exp": "mittel", "cr": 127,
		"txt": "Sein Pfiff ist kilometerweit zu hören. Ganze Kolonien graben Gänge unter den Wiesen."},
	"raupel": {"n": "Raupel", "art": "Raupe", "t": ["Käfer"], "b": [45, 35, 45, 30, 30, 40], "ab": "schwarm", "rh": "",
		"line": "raupe", "st": 1, "evo": ["mottlicht", 12, "nacht"], "exp": "mittel", "cr": 255,
		"txt": "Frisst Blätter, bis es satt ist. Es entwickelt sich nur in einer Nacht – dann zieht es das Licht an."},
	"mottlicht": {"n": "Mottlicht", "art": "Lichtmotte", "t": ["Käfer", "Kristall"], "b": [65, 40, 55, 95, 80, 90], "ab": "leuchtstaub", "rh": "nacht",
		"line": "raupe", "st": 2, "evo": [], "exp": "mittel", "cr": 90,
		"txt": "Seine Flügel bestehen aus hauchdünnen Kristallschuppen. Nachts tanzt es um jedes Licht."},
	"kaeferling": {"n": "Käferling", "art": "Käfer", "t": ["Käfer"], "b": [48, 62, 58, 25, 36, 41], "ab": "kraftprotz", "rh": "",
		"line": "kaefer", "st": 1, "evo": ["geweihkaefer", 24, ""], "exp": "mittel", "cr": 190,
		"txt": "Stemmt das Zwanzigfache seines Gewichts. Es übt seine Kraft an Ästen und Steinchen."},
	"geweihkaefer": {"n": "Geweihkäfer", "art": "Geweihkäfer", "t": ["Käfer", "Faust"], "b": [74, 112, 96, 40, 68, 70], "ab": "kraftprotz", "rh": "",
		"line": "kaefer", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Ringt mit seinem Geweih um den besten Platz am Baum. Sein Panzer glänzt wie poliertes Holz."},
	"funkhoernchen": {"n": "Funkhörnchen", "art": "Funkhörnchen", "t": ["Blitz"], "b": [45, 48, 38, 60, 46, 78], "ab": "statik", "rh": "tag",
		"line": "hoernchen", "st": 1, "evo": ["blitzhoernchen", 26, ""], "exp": "mittel", "cr": 190,
		"txt": "Reibt seinen buschigen Schwanz an Baumrinde, bis er knistert. Vergräbt Nüsse – und vergisst sie."},
	"blitzhoernchen": {"n": "Blitzhörnchen", "art": "Flughörnchen", "t": ["Blitz", "Wind"], "b": [68, 72, 58, 94, 70, 113], "ab": "statik", "rh": "tag",
		"line": "hoernchen", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Gleitet mit gespannter Flughaut von Baum zu Baum. Bei Gewitter sieht man es zwischen den Blitzen."},
	"kaulquapp": {"n": "Kaulquapp", "art": "Kaulquappe", "t": ["Flut"], "b": [44, 40, 40, 44, 40, 62], "ab": "wasserspeicher", "rh": "",
		"line": "frosch", "st": 1, "evo": ["teichfrosch", 17, ""], "exp": "mittel", "cr": 255,
		"txt": "Wimmelt in jedem Tümpel. Sein durchsichtiger Bauch zeigt, was es zuletzt gegessen hat."},
	"teichfrosch": {"n": "Teichfrosch", "art": "Frosch", "t": ["Flut"], "b": [66, 62, 62, 64, 62, 84], "ab": "wasserspeicher", "rh": "",
		"line": "frosch", "st": 2, "evo": ["moorkroete", 32, ""], "exp": "mittel", "cr": 120,
		"txt": "Quakt im Chor, sobald es dämmert. Mit einem Sprung überwindet es den halben Teich."},
	"moorkroete": {"n": "Moorkröte", "art": "Moorkröte", "t": ["Flut", "Gift"], "b": [92, 84, 80, 90, 80, 74], "ab": "giftstachel", "rh": "nacht",
		"line": "frosch", "st": 3, "evo": [], "exp": "mittel", "cr": 45,
		"txt": "Ihre warzige Haut sondert ein Gift ab. Nachts singt sie ein tiefes, unheimliches Lied über dem Moor."},
	"pilzlein": {"n": "Pilzlein", "art": "Pilz", "t": ["Flora", "Gift"], "b": [48, 52, 50, 46, 50, 24], "ab": "pilzsporen", "rh": "nacht",
		"line": "pilz", "st": 1, "evo": ["fliegenpilz", 24, ""], "exp": "mittel", "cr": 190,
		"txt": "Steht tagsüber reglos im Laub und wird leicht übersehen. Nachts wandert es auf winzigen Füßen."},
	"fliegenpilz": {"n": "Fliegenpilz", "art": "Giftpilz", "t": ["Flora", "Gift"], "b": [72, 90, 80, 84, 90, 44], "ab": "pilzsporen", "rh": "nacht",
		"line": "pilz", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Die weißen Punkte auf seinem Hut sind Sporenpolster. Wer daran schnuppert, schläft auf der Stelle ein."},
	"torfling": {"n": "Torfling", "art": "Torfklumpen", "t": ["Erde", "Flora"], "b": [56, 52, 64, 44, 52, 32], "ab": "regenerat", "rh": "",
		"line": "torf", "st": 1, "evo": ["moorgeist", 26, "nacht"], "exp": "mittel", "cr": 190,
		"txt": "Ein lebender Klumpen Torf mit Moos obendrauf. Wer ihn zu Hause trocknen lässt, hat bald einen Untermieter."},
	"moorgeist": {"n": "Moorgeist", "art": "Moorgeist", "t": ["Geist", "Flora"], "b": [76, 60, 82, 98, 94, 70], "ab": "mondkind", "rh": "nacht",
		"line": "torf", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Steigt in Vollmondnächten als grüner Nebel aus dem Moor. Es führt Verirrte sicher heim – meistens."},
	"natterli": {"n": "Natterli", "art": "Natter", "t": ["Gift"], "b": [42, 58, 40, 40, 44, 66], "ab": "einschuechtern", "rh": "",
		"line": "natter", "st": 1, "evo": ["giftnatter", 28, ""], "exp": "mittel", "cr": 190,
		"txt": "Sonnt sich auf warmen Steinen und zischt jeden an, der zu nahe kommt. Eigentlich ist es scheu."},
	"giftnatter": {"n": "Giftnatter", "art": "Giftnatter", "t": ["Gift", "Erde"], "b": [72, 98, 70, 64, 72, 94], "ab": "einschuechtern", "rh": "",
		"line": "natter", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Gräbt sich im Sand ein und wartet. Das Muster auf ihrem Rücken gleicht alten Felsritzungen."},
	"irrlicht": {"n": "Irrlicht", "art": "Irrlicht", "t": ["Geist", "Glut"], "b": [40, 30, 40, 70, 56, 74], "ab": "schwebend", "rh": "nacht",
		"line": "irrlicht", "st": 1, "evo": ["irrfeuer", 30, "nacht"], "exp": "mittel", "cr": 150,
		"txt": "Ein schwebendes Flämmchen, das nur nachts erscheint. Wer ihm folgt, landet oft im Moor."},
	"irrfeuer": {"n": "Irrfeuer", "art": "Geisterflamme", "t": ["Geist", "Glut"], "b": [60, 50, 60, 112, 90, 108], "ab": "schwebend", "rh": "nacht",
		"line": "irrlicht", "st": 2, "evo": [], "exp": "mittel", "cr": 60,
		"txt": "Brennt ohne Holz und ohne Wärme. Die alten Sagen nennen es die Laterne der Toten."},
	"menhirchen": {"n": "Menhirchen", "art": "Steinwesen", "t": ["Fels"], "b": [50, 70, 90, 30, 40, 20], "ab": "felshaut", "rh": "",
		"line": "menhir", "st": 1, "evo": ["grossmenhir", 30, ""], "exp": "mittel", "cr": 190,
		"txt": "Steht so still, dass man es für einen kleinen Gedenkstein hält. Die Ritzungen auf ihm verändern sich langsam."},
	"grossmenhir": {"n": "Großmenhir", "art": "Steinwesen", "t": ["Fels", "Kristall"], "b": [80, 105, 130, 60, 70, 30], "ab": "felshaut", "rh": "",
		"line": "menhir", "st": 2, "evo": [], "exp": "mittel", "cr": 60,
		"txt": "Manche Steinkreise sind in Wahrheit schlafende Großmenhire. In ihrem Inneren schimmert Kristall."},
	"buddel": {"n": "Buddel", "art": "Maulwurf", "t": ["Erde"], "b": [50, 60, 50, 30, 40, 50], "ab": "hoehlenkind", "rh": "",
		"line": "buddel", "st": 1, "evo": ["schaufelmull", 26, ""], "exp": "mittel", "cr": 190,
		"txt": "Gräbt mit seinen Schaufelpfoten in Sekunden einen Gang. Ans Licht kommt es nur ungern."},
	"schaufelmull": {"n": "Schaufelmull", "art": "Grabwesen", "t": ["Erde", "Faust"], "b": [80, 105, 80, 40, 60, 75], "ab": "hoehlenkind", "rh": "",
		"line": "buddel", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Seine Pfoten sind härter als Stein. Bergleute erzählen, dass es verschüttete Stollen freiräumt."},
	"flederling": {"n": "Flederling", "art": "Fledermaus", "t": ["Wind", "Geist"], "b": [40, 45, 35, 40, 40, 70], "ab": "echolot", "rh": "nacht",
		"line": "fleder", "st": 1, "evo": ["nachtfluegler", 28, ""], "exp": "mittel", "cr": 255,
		"txt": "Hängt tagsüber kopfüber in Höhlen. Mit leisen Rufen findet es seinen Weg im Dunkeln."},
	"nachtfluegler": {"n": "Nachtflügler", "art": "Nachtflügler", "t": ["Wind", "Geist"], "b": [75, 85, 70, 70, 75, 115], "ab": "echolot", "rh": "nacht",
		"line": "fleder", "st": 2, "evo": [], "exp": "mittel", "cr": 90,
		"txt": "Wenn es mit weiten Schwingen über den Mond zieht, verstummen alle Tiere im Wald."},
	"gluehwurm": {"n": "Glühwurm", "art": "Leuchtkäfer", "t": ["Käfer", "Blitz"], "b": [60, 50, 55, 85, 75, 90], "ab": "leuchtstaub", "rh": "nacht",
		"line": "gluehwurm", "st": 1, "evo": [], "exp": "mittel", "cr": 120,
		"txt": "Sein Hinterleib leuchtet in warmen Sommernächten. Ganze Schwärme blinken im Takt."},
	"quarzkitz": {"n": "Quarzkitz", "art": "Kristallkitz", "t": ["Kristall"], "b": [48, 40, 45, 60, 55, 72], "ab": "sonnenkind", "rh": "tag",
		"line": "quarz", "st": 1, "evo": ["quarzhirsch", 30, "tag"], "exp": "mittel", "cr": 120,
		"txt": "Auf seinem Rücken wachsen kleine Quarze, die das Sonnenlicht in Regenbögen zerlegen."},
	"quarzhirsch": {"n": "Quarzhirsch", "art": "Kristallhirsch", "t": ["Kristall", "Normal"], "b": [78, 70, 68, 100, 90, 94], "ab": "sonnenkind", "rh": "tag",
		"line": "quarz", "st": 2, "evo": [], "exp": "mittel", "cr": 45,
		"txt": "Sein Geweih aus Bergkristall leuchtet bei Sonnenaufgang. Man sieht ihn selten und nie lange."},
	"tropfling": {"n": "Tropfling", "art": "Tropfstein", "t": ["Fels", "Flut"], "b": [48, 55, 70, 50, 55, 25], "ab": "steinwille", "rh": "",
		"line": "tropf", "st": 1, "evo": ["stalagmor", 34, ""], "exp": "mittel", "cr": 190,
		"txt": "Wächst in hundert Jahren nur einen Fingerbreit. Von seiner Spitze tropft klares Höhlenwasser."},
	"stalagmor": {"n": "Stalagmor", "art": "Tropfstein", "t": ["Fels", "Flut"], "b": [85, 90, 115, 80, 85, 35], "ab": "steinwille", "rh": "",
		"line": "tropf", "st": 2, "evo": [], "exp": "mittel", "cr": 60,
		"txt": "Ein uralter Tropfstein, der laufen gelernt hat. In seinen Hallen ist es immer feucht und still."},
	"grottenolm": {"n": "Grottenolm", "art": "Höhlenmolch", "t": ["Flut", "Kristall"], "b": [90, 55, 70, 85, 85, 55], "ab": "hoehlenkind", "rh": "",
		"line": "olm", "st": 1, "evo": [], "exp": "mittel", "cr": 90,
		"txt": "Blind, blass und über hundert Jahre alt. Es spürt Bewegungen im Wasser auf große Entfernung."},
	"glitzerspinne": {"n": "Glitzerspinne", "art": "Kristallspinne", "t": ["Käfer", "Gift"], "b": [60, 80, 60, 70, 60, 85], "ab": "nachtjaeger", "rh": "nacht",
		"line": "spinne", "st": 1, "evo": [], "exp": "mittel", "cr": 90,
		"txt": "Webt Netze zwischen Kristallen, die im Licht funkeln. Was darin glitzert, ist meist ihr Abendessen."},
	"bockling": {"n": "Bockling", "art": "Zicklein", "t": ["Faust"], "b": [50, 72, 50, 30, 40, 58], "ab": "sturkopf", "rh": "tag",
		"line": "bock", "st": 1, "evo": ["steinbock", 30, ""], "exp": "mittel", "cr": 190,
		"txt": "Rammt alles, was sich nicht wegduckt – auch Felsen. Danach schüttelt es nur kurz den Kopf."},
	"steinbock": {"n": "Steinbock", "art": "Steinbock", "t": ["Faust", "Fels"], "b": [80, 115, 90, 45, 70, 85], "ab": "sturkopf", "rh": "tag",
		"line": "bock", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Klettert an senkrechten Wänden. Das Krachen seiner Hörner hallt bis ins Tal."},
	"moewi": {"n": "Möwi", "art": "Möwe", "t": ["Wind", "Flut"], "b": [40, 40, 35, 50, 40, 70], "ab": "windreiter", "rh": "tag",
		"line": "moewe", "st": 1, "evo": ["sturmmoewe", 25, ""], "exp": "mittel", "cr": 190,
		"txt": "Stibitzt Fischern die Brote vom Kai. Es kreischt laut, wenn es etwas erbeutet hat."},
	"sturmmoewe": {"n": "Sturmmöwe", "art": "Sturmvogel", "t": ["Wind", "Flut"], "b": [65, 60, 60, 90, 70, 100], "ab": "windreiter", "rh": "tag",
		"line": "moewe", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Fliegt bei jedem Wetter aufs offene Meer. Seeleute sehen in ihr ein gutes Zeichen."},
	"knipser": {"n": "Knipser", "art": "Krabbe", "t": ["Flut", "Fels"], "b": [45, 70, 85, 35, 40, 40], "ab": "felshaut", "rh": "",
		"line": "krabbe", "st": 1, "evo": ["panzerkrabbe", 30, ""], "exp": "mittel", "cr": 190,
		"txt": "Knipst mit seinen Scheren nach allem, was glänzt. Lebt zwischen Klippen und Muscheln."},
	"panzerkrabbe": {"n": "Panzerkrabbe", "art": "Panzerkrabbe", "t": ["Flut", "Fels"], "b": [70, 110, 120, 50, 65, 60], "ab": "felshaut", "rh": "",
		"line": "krabbe", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Ihr Panzer ist mit Muscheln und Seepocken bewachsen. Ihre Schere zerbricht Steine."},
	"zitterling": {"n": "Zitterling", "art": "Zitterfisch", "t": ["Flut", "Blitz"], "b": [50, 45, 40, 60, 50, 60], "ab": "blitzfaenger", "rh": "nacht",
		"line": "zitter", "st": 1, "evo": ["zitteraal", 32, ""], "exp": "mittel", "cr": 190,
		"txt": "Leuchtet nachts in Gezeitentümpeln schwach blau. Wer es berührt, spürt ein Kribbeln."},
	"zitteraal": {"n": "Zitteraal", "art": "Zitteraal", "t": ["Flut", "Blitz"], "b": [85, 80, 70, 105, 80, 75], "ab": "blitzfaenger", "rh": "nacht",
		"line": "zitter", "st": 2, "evo": [], "exp": "mittel", "cr": 60,
		"txt": "Schlängelt sich durch Meereshöhlen. Seine Schläge erhellen das dunkle Wasser."},
	"schlackling": {"n": "Schlackling", "art": "Schlacke", "t": ["Glut", "Fels"], "b": [50, 50, 70, 60, 50, 20], "ab": "glutkern", "rh": "",
		"line": "schlacke", "st": 1, "evo": ["lavaschnecke", 36, ""], "exp": "mittel", "cr": 190,
		"txt": "Ein glühender Klumpen, der langsam abkühlt und dann wieder ins Feuer kriecht."},
	"lavaschnecke": {"n": "Lavaschnecke", "art": "Lavaschnecke", "t": ["Glut", "Fels"], "b": [75, 60, 120, 100, 80, 30], "ab": "flammkoerper", "rh": "",
		"line": "schlacke", "st": 2, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Ihr Haus ist ein kleiner Vulkan. Wo sie entlangkriecht, bleibt eine Spur aus Basalt."},
	"wollni": {"n": "Wollni", "art": "Wollkalb", "t": ["Frost"], "b": [60, 55, 55, 40, 45, 40], "ab": "dickfell", "rh": "",
		"line": "woll", "st": 1, "evo": ["wollnashorn", 36, ""], "exp": "langsam", "cr": 190,
		"txt": "Sein dichtes Fell hält jede Kälte ab. Es wälzt sich vergnügt im Schnee."},
	"wollnashorn": {"n": "Wollnashorn", "art": "Wollnashorn", "t": ["Frost", "Fels"], "b": [105, 115, 105, 50, 70, 50], "ab": "dickfell", "rh": "",
		"line": "woll", "st": 2, "evo": [], "exp": "langsam", "cr": 60,
		"txt": "Die Tafel erzählt, wie Wollnashörner im langen Winter Kinder durch den Schnee trugen."},
	"frostkauz": {"n": "Frostkauz", "art": "Schneeeule", "t": ["Frost", "Wind"], "b": [70, 60, 60, 95, 85, 95], "ab": "nachtjaeger", "rh": "nacht",
		"line": "kauz", "st": 1, "evo": [], "exp": "mittel", "cr": 75,
		"txt": "Gleitet lautlos durch Eishöhlen. Sein Ruf lässt Raureif an den Wänden wachsen."},
	"firnhase": {"n": "Firnhase", "art": "Schneehase", "t": ["Frost"], "b": [60, 85, 55, 50, 55, 115], "ab": "schnellstart", "rh": "tag",
		"line": "hase", "st": 1, "evo": [], "exp": "mittel", "cr": 90,
		"txt": "Im Winter weiß, im Sommer grau. Auf Eis ist es schneller als jedes andere Wesen."},
	"gipfeladler": {"n": "Gipfeladler", "art": "Bergadler", "t": ["Wind", "Faust"], "b": [80, 115, 75, 50, 70, 105], "ab": "einschuechtern", "rh": "tag",
		"line": "adler", "st": 1, "evo": [], "exp": "langsam", "cr": 45,
		"txt": "Kreist über den höchsten Gipfeln. Mit seinen Fängen packt es sogar junge Steinböcke."},
	"flint": {"n": "Flint", "art": "Feuerstein", "t": ["Urzeit", "Fels"], "b": [52, 64, 50, 45, 50, 39], "ab": "urinstinkt", "rh": "",
		"line": "flint", "st": 1, "evo": ["flintechse", 32, ""], "exp": "langsam", "cr": 45,
		"txt": "Wenn es mit dem Schwanz auf Stein schlägt, sprühen Funken. Die ersten Menschen machten so Feuer."},
	"flintechse": {"n": "Flintechse", "art": "Feuerstein", "t": ["Urzeit", "Fels"], "b": [70, 90, 75, 60, 65, 60], "ab": "urinstinkt", "rh": "",
		"line": "flint", "st": 2, "evo": ["flintdrache", 50, ""], "exp": "langsam", "cr": 45,
		"txt": "Ihre Schuppen sind scharfkantig wie Faustkeile. Sie lebt zurückgezogen in heißen Felsspalten."},
	"flintdrache": {"n": "Flintdrache", "art": "Urdrache", "t": ["Urzeit", "Glut"], "b": [95, 130, 90, 95, 85, 105], "ab": "urinstinkt", "rh": "",
		"line": "flint", "st": 3, "evo": [], "exp": "langsam", "cr": 45,
		"txt": "Ein Wesen aus der Zeit vor allen Zeiten. Sein Atem entzündet Feuerstein im Flug."},
	"hoehlenbaer": {"n": "Höhlenbär", "art": "Höhlenbär", "t": ["Faust", "Urzeit"], "b": [110, 125, 90, 40, 75, 50], "ab": "kraftprotz", "rh": "nacht",
		"line": "baer", "st": 1, "evo": [], "exp": "langsam", "cr": 45, "fossil": true,
		"txt": "Vor zwölftausend Jahren teilten Menschen ihre Höhlen mit ihm. Aus einem Schädel zurückgeholt."},
	"saebelzahn": {"n": "Säbelzahn", "art": "Säbelkatze", "t": ["Urzeit", "Normal"], "b": [75, 120, 70, 50, 65, 110], "ab": "nachtjaeger", "rh": "nacht",
		"line": "saebel", "st": 1, "evo": [], "exp": "langsam", "cr": 45, "fossil": true,
		"txt": "Jagte in der Dämmerung. Die Tafel zeigt, wie es mit Menschen gemeinsam auf die Pirsch ging."},
	"riesenhirsch": {"n": "Riesenhirsch", "art": "Urhirsch", "t": ["Urzeit", "Kristall"], "b": [85, 75, 80, 100, 85, 65], "ab": "sonnenkind", "rh": "tag",
		"line": "riesenhirsch", "st": 1, "evo": [], "exp": "langsam", "cr": 45, "fossil": true,
		"txt": "Sein Geweih maß über drei Meter. Die alten Clans hielten es für einen Boten der Sonne."},
	"lithara": {"n": "Lithara", "art": "Ursteinwesen", "t": ["Urzeit", "Kristall"], "b": [100, 100, 110, 130, 110, 120], "ab": "urahn", "rh": "",
		"line": "lithara", "st": 1, "evo": [], "exp": "langsam", "cr": 3, "legend": true,
		"txt": "Aus dem Urstein selbst geboren. Es schlief zwölftausend Jahre unter dem ersten Feuer und träumte von seiner Gefährtin."},
}

## Lernlisten je Entwicklungslinie: [Stufe, Attacke, ab Entwicklungsstufe]
const LINES := {
	"moos": [[1, "rempler", 1], [1, "knurren", 1], [5, "rankenhieb", 1], [8, "saugwurzel", 1], [12, "wachstum", 1], [15, "stampfer", 1],
		[19, "samenbombe", 1], [23, "saugsamen", 1], [27, "wurzelzehrer", 1], [31, "morgensonne", 1], [34, "mammutstoss", 3], [38, "erdbeben", 3],
		[42, "urhammer", 2], [47, "sonnenstrahl", 1], [53, "blaettersturm", 3]],
	"igel": [[1, "kratzer", 1], [1, "knurren", 1], [5, "funkenflug", 1], [9, "ruckzuck", 1], [13, "glutbiss", 1], [17, "feuerrad", 1],
		[21, "irrlichter", 1], [25, "lavaguss", 1], [30, "flammenstoss", 1], [34, "magmastachel", 3], [38, "felsgrab", 3], [42, "hitzewelle", 1],
		[47, "steinkante", 3], [52, "feuersturm", 1]],
	"biber": [[1, "rempler", 1], [1, "wedeln", 1], [5, "wasserstrahl", 1], [9, "biss", 1], [13, "blubber", 1], [17, "kaskade", 1],
		[21, "kraftschub", 1], [25, "welle", 1], [29, "knochenkeule", 1], [33, "flutwelle", 1], [34, "dammbruch", 3], [38, "schaufler", 3],
		[43, "erdbeben", 3], [48, "sturzflut", 1]],
	"spatz": [[1, "rempler", 1], [1, "sandwirbel", 1], [5, "windstoss", 1], [9, "ruckzuck", 1], [13, "fluegelschlag", 1], [17, "federwirbel", 1],
		[21, "pfeilflug", 1], [25, "rueckenwind", 1], [29, "luftschnitt", 1], [33, "landen", 1], [38, "sturmangriff", 2]],
	"murmel": [[1, "kratzer", 1], [1, "knurren", 1], [4, "ruckzuck", 1], [8, "biss", 1], [12, "kriegsschrei", 1], [16, "stampfer", 1],
		[20, "schaufler", 2], [24, "schlitzer", 1], [28, "bodycheck", 1], [32, "verschnaufen", 1], [36, "urgewalt", 2]],
	"raupe": [[1, "rempler", 1], [1, "fadenschuss", 1], [7, "kaeferbiss", 1], [12, "glitzern", 2], [14, "glimmerstaub", 2], [18, "prismastrahl", 2],
		[22, "silberstaub", 2], [26, "hypnoblick", 2], [30, "surren", 2], [36, "kristallwelle", 2], [42, "mondlicht", 2]],
	"kaefer": [[1, "rempler", 1], [1, "knurren", 1], [6, "kaeferbiss", 1], [10, "handkante", 1], [14, "felsgrab", 1], [18, "scherenschnitt", 1],
		[22, "kraftschub", 1], [24, "zehrschlag", 2], [28, "kreuzhieb", 2], [34, "geweihstoss", 2], [40, "nahkampf", 2]],
	"hoernchen": [[1, "rempler", 1], [1, "wedeln", 1], [5, "funkenschlag", 1], [9, "ruckzuck", 1], [13, "funkensprung", 1], [17, "laehmwelle", 1],
		[21, "blitzbiss", 1], [26, "luftschnitt", 2], [30, "donnerkeil", 1], [36, "rueckenwind", 2], [42, "blitzangriff", 2], [48, "gewitter", 1]],
	"frosch": [[1, "blubber", 1], [1, "knurren", 1], [5, "wasserstrahl", 1], [9, "schlammwurf", 1], [13, "welle", 1], [17, "fusstritt", 2],
		[21, "kaskade", 1], [25, "doppelhieb", 2], [29, "flutwelle", 1], [32, "giftschlag", 3], [36, "schlammbombe", 3], [40, "sturzflut", 1],
		[44, "giftflut", 3]],
	"pilz": [[1, "rempler", 1], [1, "stachelpollen", 1], [6, "saugwurzel", 1], [10, "giftstachel", 1], [14, "schlafpollen", 1], [18, "saeure", 1],
		[22, "wurzelzehrer", 1], [24, "giftschlag", 2], [28, "samenbombe", 1], [32, "schlammbombe", 1], [38, "toxin", 1], [44, "giftflut", 2]],
	"torf": [[1, "rempler", 1], [1, "schlammwurf", 1], [6, "rankenhieb", 1], [10, "saugwurzel", 1], [14, "knochenkeule", 1], [18, "schaufler", 1],
		[22, "saugsamen", 1], [26, "schattenkugel", 2], [28, "irrblick", 2], [30, "wurzelzehrer", 1], [34, "seelenraub", 2], [38, "erdkraft", 1],
		[44, "mondlicht", 2]],
	"natter": [[1, "biss", 1], [1, "knurren", 1], [5, "giftstachel", 1], [9, "ruckzuck", 1], [13, "giftzahn", 1], [17, "sandwirbel", 1],
		[21, "schlitzer", 1], [25, "giftschlag", 1], [28, "schaufler", 2], [32, "toxin", 1], [36, "erdbeben", 2], [42, "giftflut", 1]],
	"irrlicht": [[1, "funkenflug", 1], [1, "irrblick", 1], [6, "schattenstoss", 1], [10, "nachtschatten", 1], [14, "irrlichter", 1], [19, "feuerrad", 1],
		[24, "schattenkugel", 1], [28, "hitzewelle", 1], [30, "seelenraub", 2], [34, "flammenstoss", 1], [40, "mondklinge", 1], [46, "feuersturm", 2]],
	"menhir": [[1, "rempler", 1], [1, "verhaerten", 1], [5, "steinwurf", 1], [10, "felsgrab", 1], [15, "meisselhieb", 1], [20, "stampfer", 1],
		[25, "felswurf", 1], [30, "geroellwelle", 2], [32, "prismastrahl", 2], [35, "kristallpanzer", 2], [40, "steinkante", 1], [45, "diamanthagel", 2],
		[50, "kopfstein", 1]],
	"buddel": [[1, "kratzer", 1], [1, "sandwirbel", 1], [5, "schlammwurf", 1], [9, "knochenkeule", 1], [16, "schaufler", 1], [20, "handkante", 1],
		[24, "knochenbumerang", 1], [26, "zehrschlag", 2], [30, "felswurf", 1], [34, "erdbeben", 1], [40, "hammerfaust", 2], [46, "nahkampf", 2]],
	"fleder": [[1, "windstoss", 1], [1, "ruckzuck", 1], [6, "schattenstoss", 1], [10, "fluegelschlag", 1], [14, "nachtschatten", 1], [18, "luftschnitt", 1],
		[22, "seelenraub", 1], [28, "schattenklaue", 2], [32, "mondklinge", 1], [38, "sturmangriff", 2], [44, "orkan", 1]],
	"gluehwurm": [[1, "rempler", 1], [1, "glimmerstaub", 1], [6, "funkenschlag", 1], [10, "kaeferbiss", 1], [15, "laehmwelle", 1], [20, "silberstaub", 1],
		[25, "funkensprung", 1], [30, "donnerkeil", 1], [36, "surren", 1], [42, "mondlicht", 1], [48, "gewitter", 1]],
	"quarz": [[1, "rempler", 1], [1, "glitzern", 1], [5, "ruckzuck", 1], [12, "prismastrahl", 1], [16, "stampfer", 1], [20, "sonnenfeuer", 1],
		[24, "kristallklinge", 1], [28, "kristallpanzer", 1], [30, "hypnoblick", 2], [34, "kristallwelle", 1], [40, "sonnenstrahl", 1], [46, "sternenglanz", 2]],
	"tropf": [[1, "wasserstrahl", 1], [1, "verhaerten", 1], [6, "steinwurf", 1], [11, "blubber", 1], [16, "felsgrab", 1], [21, "welle", 1],
		[26, "felswurf", 1], [31, "quellbad", 1], [34, "steinkante", 2], [38, "flutwelle", 1], [44, "kopfstein", 2]],
	"olm": [[1, "wasserstrahl", 1], [1, "glitzern", 1], [6, "blubber", 1], [11, "prismastrahl", 1], [16, "welle", 1], [21, "quellbad", 1],
		[26, "hypnoblick", 1], [31, "kristallwelle", 1], [36, "flutwelle", 1], [42, "mondlicht", 1], [48, "sturzflut", 1]],
	"spinne": [[1, "giftstachel", 1], [1, "fadenschuss", 1], [6, "kaeferbiss", 1], [11, "giftzahn", 1], [16, "stachelhagel", 1], [21, "schattenklaue", 1],
		[26, "giftschlag", 1], [31, "scherenschnitt", 1], [36, "toxin", 1], [41, "kristallklinge", 1], [46, "giftflut", 1]],
	"bock": [[1, "rempler", 1], [1, "knurren", 1], [5, "handkante", 1], [9, "stampfer", 1], [13, "fusstritt", 1], [17, "kraftschub", 1],
		[21, "felsgrab", 1], [25, "zehrschlag", 1], [30, "steinkante", 2], [34, "kreuzhieb", 1], [40, "kopfstein", 2], [46, "nahkampf", 1]],
	"moewe": [[1, "windstoss", 1], [1, "wasserstrahl", 1], [6, "ruckzuck", 1], [10, "blubber", 1], [14, "fluegelschlag", 1], [18, "welle", 1],
		[22, "luftschnitt", 1], [25, "rueckenwind", 2], [28, "landen", 1], [32, "flutwelle", 1], [38, "orkan", 2], [44, "sturmangriff", 2]],
	"krabbe": [[1, "kratzer", 1], [1, "verhaerten", 1], [5, "blubber", 1], [9, "steinwurf", 1], [13, "doppelhieb", 1], [17, "felsgrab", 1],
		[21, "kaskade", 1], [26, "meisselhieb", 1], [30, "steinkante", 2], [35, "kraftschub", 1], [40, "kopfstein", 2], [45, "kreuzhieb", 1]],
	"zitter": [[1, "funkenschlag", 1], [1, "wasserstrahl", 1], [6, "blubber", 1], [11, "funkensprung", 1], [16, "welle", 1], [21, "laehmwelle", 1],
		[26, "blitzbiss", 1], [30, "flutwelle", 1], [32, "donnerkeil", 2], [38, "gewitter", 2], [44, "sturzflut", 1]],
	"schlacke": [[1, "funkenflug", 1], [1, "verhaerten", 1], [6, "steinwurf", 1], [11, "feuerrad", 1], [16, "felsgrab", 1], [21, "lavaguss", 1],
		[26, "geroellwelle", 1], [30, "flammenstoss", 1], [36, "hitzewelle", 2], [40, "steinkante", 1], [46, "feuersturm", 2]],
	"woll": [[1, "rempler", 1], [1, "knurren", 1], [5, "pulverschnee", 1], [9, "stampfer", 1], [13, "frostbiss", 1], [17, "raureif", 1],
		[21, "eiszapfen", 1], [25, "felsgrab", 1], [30, "bodycheck", 1], [36, "eishammer", 2], [40, "steinkante", 2], [46, "schneesturm", 1],
		[50, "urgewalt", 2]],
	"kauz": [[1, "windstoss", 1], [1, "hypnoblick", 1], [6, "pulverschnee", 1], [11, "fluegelschlag", 1], [16, "nachtschatten", 1], [21, "luftschnitt", 1],
		[26, "eisstrahl", 1], [31, "mondlicht", 1], [36, "orkan", 1], [42, "schneesturm", 1]],
	"hase": [[1, "ruckzuck", 1], [1, "knurren", 1], [6, "eissplitter", 1], [11, "fusstritt", 1], [16, "frostbiss", 1], [21, "doppelhieb", 1],
		[26, "eiszapfen", 1], [31, "rueckenwind", 1], [36, "eishammer", 1], [42, "urgewalt", 1]],
	"adler": [[1, "fluegelschlag", 1], [1, "knurren", 1], [6, "ruckzuck", 1], [11, "handkante", 1], [16, "pfeilflug", 1], [21, "federwirbel", 1],
		[26, "zehrschlag", 1], [31, "luftschnitt", 1], [36, "kreuzhieb", 1], [41, "sturmangriff", 1], [46, "nahkampf", 1]],
	"flint": [[1, "kratzer", 1], [1, "knurren", 1], [5, "urbiss", 1], [9, "steinwurf", 1], [13, "urwelle", 1], [17, "felsgrab", 1],
		[21, "uralter_ruf", 1], [25, "meisselhieb", 1], [29, "flintschlag", 1], [32, "urkraft", 2], [36, "felswurf", 1], [40, "urzorn", 2],
		[45, "feuersteinglut", 3], [50, "flammenstoss", 3], [55, "steinkante", 1]],
	"baer": [[1, "kratzer", 1], [1, "knurren", 1], [8, "urbiss", 1], [14, "handkante", 1], [20, "hoehlengebruell", 1], [26, "zehrschlag", 1],
		[30, "kraftschub", 1], [34, "hammerfaust", 1], [38, "urkraft", 1], [42, "erdbeben", 1], [46, "urzorn", 1], [52, "nahkampf", 1]],
	"saebel": [[1, "kratzer", 1], [1, "knurren", 1], [8, "ruckzuck", 1], [14, "biss", 1], [20, "urbiss", 1], [26, "schlitzer", 1],
		[30, "saebelbiss", 1], [34, "mondklinge", 1], [38, "uralter_ruf", 1], [42, "urkraft", 1], [46, "urzorn", 1], [52, "urgewalt", 1]],
	"riesenhirsch": [[1, "rempler", 1], [1, "glitzern", 1], [8, "stampfer", 1], [14, "prismastrahl", 1], [20, "urwelle", 1], [26, "kristallklinge", 1],
		[30, "sonnenfeuer", 1], [34, "kristallwelle", 1], [38, "urkraft", 1], [42, "morgensonne", 1], [46, "sternenglanz", 1], [52, "urzorn", 1]],
	"lithara": [[1, "urwelle", 1], [1, "kristallpanzer", 1], [1, "prismastrahl", 1], [1, "urkraft", 1], [45, "kristallwelle", 1], [50, "sternenglanz", 1],
		[55, "zeitenwende", 1], [58, "mondlicht", 1]],
}


static func get_sp(id: String) -> Dictionary:
	return SPECIES.get(id, SPECIES["murmli"])


static func number(id: String) -> int:
	return ORDER.find(id) + 1


static func bst(id: String) -> int:
	var t := 0
	for v: int in get_sp(id)["b"]:
		t += v
	return t


## Grund-Erfahrung beim Besiegen
static func base_exp(id: String) -> int:
	var sp := get_sp(id)
	if sp.get("legend", false):
		return 300
	return int(bst(id) * (0.16 + 0.05 * int(sp["st"])))


## Attacken, die ein Wesen mit genau dieser Stufe lernt
static func moves_at(id: String, level: int) -> Array[String]:
	var sp := get_sp(id)
	var out: Array[String] = []
	for e: Array in LINES[sp["line"]]:
		if int(e[0]) == level and int(sp["st"]) >= int(e[2]):
			out.append(String(e[1]))
	return out


## Die letzten bis zu vier Attacken, die bis zu einer Stufe gelernt werden
static func moves_up_to(id: String, level: int) -> Array[String]:
	var sp := get_sp(id)
	var out: Array[String] = []
	for e: Array in LINES[sp["line"]]:
		if int(e[0]) <= level and int(sp["st"]) >= int(e[2]):
			var m := String(e[1])
			if out.has(m):
				out.erase(m)
			out.append(m)
	while out.size() > 4:
		out.remove_at(0)
	return out


## Vorstufe (für die Chronik)
static func pre_evolution(id: String) -> String:
	for k: String in SPECIES:
		var e: Array = SPECIES[k]["evo"]
		if e.size() > 0 and String(e[0]) == id:
			return k
	return ""
