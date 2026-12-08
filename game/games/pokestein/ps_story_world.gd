extends RefCounted
## Geschichte der Welt außerhalb von Kieselbach: Routen, Orte, Fundstätten, Trainer, Wächter, Geister.

# Wächter-Ablauf: ansprechen → Kampf (Urzeit-Wesen) → Wächter verblasst → Altar mit dem Tafelstück erscheint.

const SCRIPTS := {
	# --- Rivale -----------------------------------------------------------------------------------------------------
	"rivale_2": [
		["say", "{name}! Warte mal!", "{rivale}"],
		["flag", "rivale_da_r1"],
		["walk", "rivale", "s"],
		["face", "rivale", "player"],
		["say", "Du hast schon ein Tafelstück? Tante Ilse hat es mir erzählt. Das gibt's doch nicht!", "{rivale}"],
		["say", "Ich war in Torfmoor und hab trainiert wie verrückt. Mal sehen, ob sich das lohnt!", "{rivale}"],
		["rival", 2],
		["say", "Hmpf. Im Moor nördlich von Torfmoor soll ein Steinkreis stehen. Aber der Weg ist verschüttet.", "{rivale}"],
		["say", "Wer Felsen zerschlagen kann, kommt durch. Ich geh schon mal vor – irgendwie!", "{rivale}"],
		["walk", "rivale", "n"],
		["unflag", "rivale_da_r1"],
	],
	"rivale_3": [
		["say", "Da bist du ja endlich!", "{rivale}"],
		["flag", "rivale_da_dw"],
		["walk", "rivale", "ww"],
		["face", "rivale", "player"],
		["say", "Im Wald ist eine Höhle. Aber da drin ist es so dunkel, dass ich meine eigene Hand nicht sehe.", "{rivale}"],
		["say", "Brin hat dir doch das Leuchten gezeigt, oder? Dann zeig mal, was du noch kannst!", "{rivale}"],
		["rival", 3],
		["say", "Schon wieder … Okay, du bist gut. Aber ich hole auf, versprochen!", "{rivale}"],
		["walk", "rivale", "ee"],
		["unflag", "rivale_da_dw"],
	],
	"rivale_4": [
		["say", "He, {name}! Hier drüben!", "{rivale}"],
		["flag", "rivale_da_mh"],
		["walk", "rivale", "ww"],
		["face", "rivale", "player"],
		["say", "Muschelhafen! Hier gibt es ein Museum, das aus Fossilien wieder Wesen machen kann. Unglaublich, oder?", "{rivale}"],
		["say", "Draußen auf der Insel liegt eine Höhle, in der die Brandung singt. Aber zuerst: Revanche!", "{rivale}"],
		["rival", 4],
		["say", "Mein Wesen und ich werden immer besser. Das spüre ich. Nächstes Mal gewinne ich!", "{rivale}"],
		["walk", "rivale", "ee"],
		["unflag", "rivale_da_mh"],
	],
	"rivale_5": [
		["say", "{name}! Du kommst gerade richtig.", "{rivale}"],
		["flag", "rivale_da_gh"],
		["walk", "rivale", "ee"],
		["face", "rivale", "player"],
		["say", "Ich hab nachgedacht. Ura hat ihre Geschichte in acht Stücke geteilt, damit man sie sich verdienen muss.", "{rivale}"],
		["say", "Vielleicht geht es gar nicht darum, wer zuerst da ist. Aber kämpfen will ich trotzdem!", "{rivale}"],
		["rival", 5],
		["say", "Danke. Ehrlich. Ich glaube, mein Wesen hatte noch nie so viel Spaß.", "{rivale}"],
		["say", "Oben am Gipfel liegt die alte Sternwarte. Bergführer Alois sagt, dort zeigt sich nachts etwas.", "{rivale}"],
		["walk", "rivale", "ww"],
		["unflag", "rivale_da_gh"],
	],
	# --- Kieselbach: die Grube öffnet sich -------------------------------------------------------------------------
	"grube_oeffnen": [
		["say", "Die sieben Tafelstücke in deinem Beutel beginnen zu leuchten …"],
		["shake"],
		["sound", "ps_rumble"],
		["say", "Die Steinplatte am Grund der Grube zerspringt! Darunter führt eine alte Leiter in die Tiefe."],
		["flag", "rivale_da_kb"],
		["say", "{name}! Hast du das gesehen? Das ganze Dorf hat gewackelt!", "{rivale}"],
		["face", "rivale", "player"],
		["say", "Das letzte Stück liegt da unten, oder? Dort, wo alles begann.", "{rivale}"],
		["say", "Bevor du gehst: ein letzter Kampf. Ich will wissen, wie weit wir beide gekommen sind!", "{rivale}"],
		["rival", 6],
		["say", "Wahnsinn … Geh. Ura wartet auf dich. Ich halte hier oben Wache und sage Tante Ilse Bescheid.", "{rivale}"],
		["flag", "tiefe_offen"],
		["flag", "rivale_wache"],
		["unflag", "rivale_da_kb"],
		["call", "grube"],
	],
	"rivale_wache": [
		["say", "Ich passe hier oben auf. Viel Glück da unten, {name}!", "{rivale}"],
	],
	# --- Wege und Hinweise ------------------------------------------------------------------------------------------
	"grotte_dunkel": [
		["say", "Aus der Höhle weht kalte Luft. Drinnen ist es stockfinster – ohne Licht verirrst du dich sofort."],
		["walk", "player", "s"],
	],
	"mp_ewald": [
		["if", "nacht", [
			["say", "Hörst du das? Nachts summen die Steine im Kreis. Mein Großvater nannte es das Lied der Wächter.", "Moorkundler Ewald"],
		], [
			["say", "Der Steinkreis liegt am Ende des Pfads. Auf einem flachen Stein steht, in welcher Reihenfolge man die Zeichen weckt.", "Moorkundler Ewald"],
			["say", "Ich hab's nie geschafft. Ich hab immer beim Feuer angefangen. Feuer im Moor – was hab ich mir dabei gedacht?", "Moorkundler Ewald"],
		]],
	],
	"tm_piet": [
		["if", "!power:zerschlagen", [
			["say", "Der Weg nach Norden ist seit dem Erdrutsch verschüttet. Die Brocken da sind voller Risse – aber zerschlagen kann sie keiner.", "Torfstecher Piet"],
		], [
			["say", "Du hast die Brocken zerschlagen? Endlich komm ich wieder zu meinem Torfstich!", "Torfstecher Piet"],
		]],
	],
	"tm_gerda": [
		["say", "Östlich von hier beginnt der Dämmerwald. Dahinter rauscht ein breiter Fluss – ohne Schwimmen kommt da keiner rüber.", "Wanderin Gerda"],
		["say", "Und dahinter? Das Meer! Muschelhafen. Ich war seit Jahren nicht mehr dort.", "Wanderin Gerda"],
	],
	"mh_knut": [
		["say", "Siehst du die Insel da draußen? In der Höhle singt die Brandung. Bei Flut klingt es fast wie eine Stimme.", "Seemann Knut"],
	],
	"mh_wiebke": [
		["if", "!mh_geschenk", [
			["say", "Du willst zur Insel schwimmen? Mutig! Hier, das hilft gegen müde Beine.", "Fischerin Wiebke"],
			["give", "grosssalbe", 1],
			["flag", "mh_geschenk"],
		], [
			["say", "In der Höhle ziehen Strömungen. Lass dich nicht gegen die Felsen treiben!", "Fischerin Wiebke"],
		]],
	],
	"gh_alois": [
		["if", "!power:klettern", [
			["say", "Wie bist du denn hier heraufgekommen? Respekt!", "Bergführer Alois"],
		], [
			["say", "Hinter dem Dorf führt ein Kletterweg zum Gipfel. Dort oben steht die alte Sternwarte.", "Bergführer Alois"],
			["say", "Tagsüber ist da nur Wind. Aber nachts, wenn die Sterne wachen, sieht man dort eine Gestalt.", "Bergführer Alois"],
			["say", "Der Zugang zur Plattform ist verschüttet. Mit bloßen Händen gräbt man das nicht frei.", "Bergführer Alois"],
		]],
	],
	"gh_resi": [
		["say", "Im Schnee nördlich vom Dorf gibt es eine Höhle aus Eis. Da rutscht man wie auf einer Eisbahn!", "Kind Resi"],
	],
	# --- Fundstätte 1: Hünengrab (Asa) -----------------------------------------------------------------------------
	"asa": [
		["say", "Wer betritt die Kammer, in der unsere Gefährten schlafen?", "Asa"],
		["say", "Ich bin Asa. Ich habe Ura gelehrt, mit den Wesen zu sprechen, als sie noch klein war.", "Asa"],
		["say", "Du trägst einen Gefährten bei dir. Zeig mir, ob ihr einander vertraut.", "Asa"],
		["battle", "asa"],
		["say", "Ihr seid einander treu. So wie Ura und ihr erster Gefährte.", "Asa"],
		["say", "Nimm, was ich bewahrt habe. Und vergiss nicht: Wer mit Wesen geht, geht nie allein.", "Asa"],
		["flash"],
		["refresh"],
	],
	"altar_1": [["if", "frag_1", [["say", "Ein leerer Altar. Hier lag ein Stück des Ursteins."]], [["call", "altar_allgemein"], ["fragment", 1], ["flag", "frag_1"], ["power", "zerschlagen"],
		["say", "Mit Zerschlagen kann dein Wesen rissige Felsen zertrümmern. Drücke A vor einem solchen Felsen."],
		["refresh"]]]],
	"altar_allgemein": [
		["sound", "ps_item"],
		["say", "Auf dem Altar liegt ein Stück des Ursteins. Feine Ritzungen bedecken es."],
	],
	# --- Fundstätte 2: Steinkreis (Brin) ---------------------------------------------------------------------------
	"kreis_geloest": [
		["sound", "ps_fanfare"],
		["say", "Alle fünf Zeichen leuchten! Ein tiefes Summen erfüllt den Steinkreis …"],
		["shake"],
		["flag", "kreis_offen"],
		["refresh"],
		["say", "In der Mitte des Kreises erscheint eine Gestalt."],
	],
	"brin": [
		["say", "Sonne, Regen, Wind, Mond und Stein. Du hast zugehört. Das tun nur wenige.", "Brin"],
		["say", "Ich bin Brin. Ura kam zu mir, um zu lernen, wohin die Wesen im Winter ziehen.", "Brin"],
		["say", "Wissen allein genügt nicht. Zeig mir, dass du es auch anwenden kannst!", "Brin"],
		["battle", "brin"],
		["say", "Klug gekämpft. Das Licht, das ich dir zeige, wird dir in der Dunkelheit den Weg weisen.", "Brin"],
		["flash"],
		["refresh"],
	],
	"altar_2": [["if", "frag_2", [["say", "Ein leerer Altar. Hier lag ein Stück des Ursteins."]], [["call", "altar_allgemein"], ["fragment", 2], ["flag", "frag_2"], ["power", "leuchten"],
		["say", "Mit Leuchten erhellt dein Wesen dunkle Höhlen. Die Höhle im Dämmerwald wartet!"], ["refresh"]]]],
	# --- Fundstätte 3: Leuchtgrotte (Oru) --------------------------------------------------------------------------
	"oru": [
		["say", "Ah! Ein neues Gesicht in meiner Halle. Sieh dich ruhig um – jedes Bild hier ist ein Gefährte.", "Oru"],
		["say", "Ich bin Oru. Ich male, damit keiner vergessen wird. Auch Uras Gefährte ist hier, mit dem Moos auf dem Rücken.", "Oru"],
		["say", "Aber ein Bild entsteht nur aus dem, was man erlebt. Lass uns etwas erleben!", "Oru"],
		["battle", "oru"],
		["say", "Was für ein Kampf! Den male ich gleich morgen. Na ja – morgen in zwölftausend Jahren.", "Oru"],
		["flash"],
		["refresh"],
	],
	"altar_3": [["if", "frag_3", [["say", "Ein leerer Altar. Hier lag ein Stück des Ursteins."]], [["call", "altar_allgemein"], ["fragment", 3], ["flag", "frag_3"], ["power", "schwimmen"],
		["say", "Mit Schwimmen trägt dich dein Wesen über tiefes Wasser. Der Fluss im Dämmerwald ist kein Hindernis mehr."], ["refresh"]]]],
	# --- Fundstätte 4: Brandungshöhle (Wela) -----------------------------------------------------------------------
	"wela": [
		["say", "Das Wasser hat dich hergetragen. Es trägt nur die, die es nicht fürchten.", "Wela"],
		["say", "Ich bin Wela. Ura und ich sind gemeinsam bis ans Ende des Landes gezogen, dorthin, wo das große Wasser beginnt.", "Wela"],
		["say", "Die Brandung prüft jeden Felsen. Jetzt prüfe ich dich!", "Wela"],
		["battle", "wela"],
		["say", "Du stehst fest wie die Klippen. Nimm diese Kraft – sie bewegt, was sich nicht bewegen will.", "Wela"],
		["flash"],
		["refresh"],
	],
	"altar_4": [["if", "frag_4", [["say", "Ein leerer Altar. Hier lag ein Stück des Ursteins."]], [["call", "altar_allgemein"], ["fragment", 4], ["flag", "frag_4"], ["power", "stemmen"],
		["say", "Mit Stemmen schiebt dein Wesen schwere Felsblöcke. Auf dem Glutpfad nördlich von Muschelhafen liegt einer im Weg."], ["refresh"]]]],
	# --- Fundstätte 5: Glutkammern (Kaan) --------------------------------------------------------------------------
	"kaan": [
		["say", "Hitze und Mut – mehr braucht man nicht, um hierherzukommen. Oder Dummheit.", "Kaan"],
		["say", "Ich bin Kaan. Ich habe Ura gezeigt, wie man ein Feuer hütet, damit es wärmt und nicht frisst.", "Kaan"],
		["say", "Mal sehen, wie heiß dein Herz brennt!", "Kaan"],
		["battle", "kaan"],
		["say", "Ha! Du hast mich ins Schwitzen gebracht. Und das ist in diesem Berg gar nicht so leicht.", "Kaan"],
		["say", "Wer einmal einen Feuerberg bezwungen hat, den hält keine Wand mehr auf.", "Kaan"],
		["flash"],
		["refresh"],
	],
	"altar_5": [["if", "frag_5", [["say", "Ein leerer Altar. Hier lag ein Stück des Ursteins."]], [["call", "altar_allgemein"], ["fragment", 5], ["flag", "frag_5"], ["power", "klettern"],
		["say", "Mit Klettern überwindet dein Wesen Felswände mit Griffen. Auf dem Glutpfad führt eine solche Wand hinauf nach Gratheim."], ["refresh"]]]],
	# --- Fundstätte 6: Gletscherhöhle (Siku) -----------------------------------------------------------------------
	"siku": [
		["say", "Kalt, nicht wahr? Der lange Winter war kälter. Viele von uns haben ihn nicht überlebt.", "Siku"],
		["say", "Ich bin Siku. Ura und ich haben die Wesen in den Höhlen gewärmt, bis der Frühling kam.", "Siku"],
		["say", "Zeig mir, dass du zusammenhältst, wenn es kalt wird!", "Siku"],
		["battle", "siku"],
		["say", "Ihr wärmt einander. Das ist alles, was zählt. Nimm diese letzte Kraft: Grabe, und finde, was verborgen liegt.", "Siku"],
		["flash"],
		["refresh"],
	],
	"altar_6": [["if", "frag_6", [["say", "Ein leerer Altar. Hier lag ein Stück des Ursteins."]], [["call", "altar_allgemein"], ["fragment", 6], ["flag", "frag_6"], ["power", "graben"],
		["say", "Mit Graben legt dein Wesen lockere Erde frei. Oben an der Sternwarte ist der Zugang verschüttet."], ["refresh"]]]],
	# --- Fundstätte 7: Sternwarte (Tor) ----------------------------------------------------------------------------
	"tor": [
		["say", "Sieh nach oben. Acht Sterne über Felsmark. Kannst du sie zählen?", "Tor"],
		["say", "Ich bin Tor, der Sternenseher. Ura kam im Alter zu mir. Sie wollte wissen, wohin die Gefährten gehen, wenn sie sterben.", "Tor"],
		["say", "Ich sagte ihr: Sie werden zu Sternen. Und nun zeig mir dein Licht!", "Tor"],
		["battle", "tor"],
		["say", "Hell und klar. Uras Stern wird sich freuen.", "Tor"],
		["say", "Das letzte Stück liegt dort, wo alles begann. Unter dem Hügel am Bach. Geh nach Hause.", "Tor"],
		["flash"],
		["refresh"],
	],
	"altar_7": [["if", "frag_7", [["say", "Ein leerer Altar. Hier lag ein Stück des Ursteins."]], [["call", "altar_allgemein"], ["fragment", 7], ["flag", "frag_7"],
		["say", "Sieben Stücke! Das letzte liegt dort, wo alles begann – in der Grube von Kieselbach."], ["refresh"]]]],
	# --- Fundstätte 8: Die Tiefe (Ura) -----------------------------------------------------------------------------
	"ura": [
		["say", "Du hast sie alle gefunden. Asa, Brin, Oru, Wela, Kaan, Siku und Tor. Sie haben dich geprüft, und du hast bestanden.", "Ura"],
		["say", "Ich bin Ura. Vor langer Zeit habe ich meine Geschichte in einen Stein geritzt, damit jemand sie eines Tages liest.", "Ura"],
		["say", "Und nun bist du hier, mit deinen Gefährten, so wie ich damals mit meinen.", "Ura"],
		["say", "Lass uns kämpfen. Nicht als Feinde – als zwei Trainer, die sich über die Zeit hinweg begegnen.", "Ura"],
		["battle", "ura"],
		["say", "Danke. Jetzt weiß ich, dass die Geschichte weitergeht.", "Ura"],
		["say", "Mein erster Gefährte schläft im Stein. Weck ihn auf, wenn du magst. Er hat lange genug gewartet.", "Ura"],
		["flash"],
		["refresh"],
	],
	"altar_8": [["if", "frag_8", [["say", "Ein leerer Altar. Hier lag ein Stück des Ursteins."]], [
		["call", "altar_allgemein"], ["fragment", 8], ["flag", "frag_8"],
		["say", "Das letzte Stück fügt sich in deinen Händen an die anderen. Der Urstein ist vollständig!"],
		["shake"],
		["sound", "ps_rumble"],
		["say", "Aus dem Stein bricht ein Leuchten hervor. Licht sammelt sich mitten in der Halle zu einer Gestalt …"],
		["flag", "lithara_da"],
		["refresh"],
	]]],
	"lithara": [
		["ask", "Ein Wesen aus lebendigem Kristall schwebt vor dir. Es ist alt, älter als die Sterne über Felsmark. Lithara blickt dich an.", ["Herantreten", "Zurück"]],
		["if", "antwort=0", [
			["sound", "ps_alert"],
			["wild", "lithara", 55, "legend"],
			["if", "kampf_lithara_caught", [
				["unflag", "lithara_da"],
				["refresh"],
				["say", "Lithara leuchtet in deinem Fangstein wie ein kleiner Stern."],
			], [
				["say", "Lithara zieht sich in den Kristall zurück. Doch sein Leuchten bleibt – es wartet hier auf dich."],
			]],
			["if", "!ende_gesehen", [["call", "ende"]]],
		]],
	],
	"ende": [
		["flag", "ende_gesehen"],
		["fade_out"],
		["warp", "innen_labor", 7, 6, "n"],
		["fade_in"],
		["say", "{name}! Du bist zurück! {rivale} hat mir alles erzählt. Der Urstein … er ist vollständig?", "Prof. Feldspat"],
		["say", "Acht Kapitel. Ein ganzes Leben, geritzt in Stein. Ura war die erste Trainerin von Felsmark.", "Prof. Feldspat"],
		["say", "Und du hast ihre Geschichte nicht nur gelesen – du hast sie weitergeschrieben.", "Prof. Feldspat"],
		["say", "Die Wissenschaft wird Jahre brauchen, um das alles zu verstehen. Aber eines weiß ich schon heute:", "Prof. Feldspat"],
		["say", "Menschen und Wesen gehören zusammen. Schon immer.", "Prof. Feldspat"],
		["credits"],
		["say", "Felsmark ist groß, und es gibt noch viele Wesen für deine Chronik. Ruh dich aus – und dann zieh wieder los!", "Prof. Feldspat"],
		["heal_spot", 7, 6],
	],
}

## Trainer: name, sprite, kind ("trainer", "rival", "guardian"), team [[Art, Stufe]], ancient (Urzeit-Färbung),
## money (Muscheln je Stufe des stärksten Wesens), pre / win / post (Texte)
const TRAINERS := {
	# Rivale (Startwesen mit Typvorteil, Stufe entscheidet die Entwicklung)
	"rivale_2": {"name": "{rivale}", "sprite": "rivale", "kind": "rival", "money": 14, "stage_levels": [[12]],
		"extra": [["spaetzle", 10]], "win": "Was?! Schon wieder?", "lose": "Ha! Diesmal hab ich gewonnen!"},
	"rivale_3": {"name": "{rivale}", "sprite": "rivale", "kind": "rival", "money": 16, "stage_levels": [[20]],
		"extra": [["turmfalk", 18], ["kaeferling", 17]], "win": "Du wirst mir langsam unheimlich!"},
	"rivale_4": {"name": "{rivale}", "sprite": "rivale", "kind": "rival", "money": 18, "stage_levels": [[28]],
		"extra": [["turmfalk", 25], ["geweihkaefer", 26], ["teichfrosch", 25]], "win": "Argh! So knapp!"},
	"rivale_5": {"name": "{rivale}", "sprite": "rivale", "kind": "rival", "money": 20, "stage_levels": [[37]],
		"extra": [["turmfalk", 34], ["geweihkaefer", 34], ["moorkroete", 35], ["quarzkitz", 33]], "win": "Das war unser bester Kampf bisher!"},
	"rivale_6": {"name": "{rivale}", "sprite": "rivale", "kind": "rival", "money": 25, "stage_levels": [[49]],
		"extra": [["turmfalk", 45], ["geweihkaefer", 46], ["moorkroete", 46], ["quarzhirsch", 47], ["blitzhoernchen", 46]],
		"win": "Ich hab alles gegeben. Und du warst trotzdem besser. Respekt."},
	# Wächter der Fundstätten (Urzeit-Wesen)
	"asa": {"name": "Asa", "sprite": "geist_asa", "kind": "guardian", "ancient": true, "money": 0,
		"team": [["murmli", 9], ["buddel", 10], ["menhirchen", 11]]},
	"brin": {"name": "Brin", "sprite": "geist_brin", "kind": "guardian", "ancient": true, "money": 0,
		"team": [["natterli", 16], ["torfling", 16], ["irrlicht", 17], ["menhirchen", 18]]},
	"oru": {"name": "Oru", "sprite": "geist_oru", "kind": "guardian", "ancient": true, "money": 0,
		"team": [["mottlicht", 22], ["tropfling", 23], ["grottenolm", 24], ["quarzkitz", 25]]},
	"wela": {"name": "Wela", "sprite": "geist_wela", "kind": "guardian", "ancient": true, "money": 0,
		"team": [["knipser", 29], ["zitterling", 30], ["sturmmoewe", 30], ["panzerkrabbe", 32]]},
	"kaan": {"name": "Kaan", "sprite": "geist_kaan", "kind": "guardian", "ancient": true, "money": 0,
		"team": [["schlackling", 35], ["irrfeuer", 36], ["lavaschnecke", 36], ["steinbock", 37]]},
	"siku": {"name": "Siku", "sprite": "geist_siku", "kind": "guardian", "ancient": true, "money": 0,
		"team": [["firnhase", 40], ["stalagmor", 41], ["frostkauz", 41], ["wollnashorn", 42]]},
	"tor": {"name": "Tor", "sprite": "geist_tor", "kind": "guardian", "ancient": true, "money": 0,
		"team": [["mottlicht", 44], ["nachtfluegler", 44], ["grossmenhir", 45], ["quarzhirsch", 45], ["gipfeladler", 46]]},
	"ura": {"name": "Ura", "sprite": "geist_ura", "kind": "guardian", "ancient": true, "money": 0,
		"team": [["hoehlenbaer", 50], ["saebelzahn", 51], ["riesenhirsch", 51], ["wollnashorn", 51], ["flintdrache", 52], ["urwaldmammut", 54]]},
	# Route 1
	"r1_jan": {"name": "Junge Jan", "team": [["murmli", 4], ["raupel", 4]], "money": 10,
		"pre": "He, du! Wir haben uns angesehen – das heißt Kampf!", "win": "Ach menno.", "post": "Ich muss mehr trainieren. Mein Murmli auch."},
	"r1_mia": {"name": "Schülerin Mia", "team": [["spaetzle", 5]], "money": 10,
		"pre": "Mein Spätzle ist das schnellste im ganzen Dorf!", "win": "Du warst schneller …", "post": "Spätzle sind tagsüber am stärksten. Nachts schlafen sie lieber."},
	"r1_kurt": {"name": "Käferfan Kurt", "team": [["raupel", 4], ["kaeferling", 5], ["raupel", 5]], "money": 12,
		"pre": "Käfer sind die Größten! Gleich siehst du's!", "win": "Meine Käfer …", "post": "Raupel entwickeln sich nur nachts. Komisch, oder?"},
	# Moorpfad
	"mp_rolf": {"name": "Wanderer Rolf", "team": [["natterli", 12], ["murmli", 12]], "money": 14,
		"pre": "Im Moor muss man trittsicher sein. Und kampfbereit!", "win": "Puh, ich steck fest.", "post": "Pass auf die Natterli auf, die beißen gern giftig."},
	"mp_anna": {"name": "Forscherin Anna", "team": [["torfling", 12], ["pilzlein", 13]], "money": 16,
		"pre": "Ich untersuche die Wesen des Moors. Du bist mein nächstes Experiment!", "win": "Interessante Daten …", "post": "Torflinge werden nachts zu etwas ganz anderem, wenn sie stark genug sind."},
	"mp_hinnerk": {"name": "Angler Hinnerk", "team": [["kaulquapp", 11], ["kaulquapp", 12], ["teichfrosch", 17]], "money": 14,
		"pre": "Beißt was an? Ja – du!", "win": "Der Fang ist mir entwischt.", "post": "Im Teich leben Kaulquapps. Wer schwimmen kann, findet noch mehr."},
	"mp_geist": {"name": "Steinzeit-Geist", "sprite": "geist", "ancient": true, "team": [["irrlicht", 14], ["flederling", 14]], "money": 0,
		"pre": "Uuuh … Wer stört die Nacht im Moor …?", "win": "Uuuh … du kämpfst wie Ura …", "post": "…"},
	# Dämmerwald
	"dw_otto": {"name": "Käferfan Otto", "team": [["kaeferling", 16], ["raupel", 15], ["mottlicht", 16]], "money": 16,
		"pre": "Im Dämmerwald gibt es die besten Käfer!", "win": "Mein Netz hat Löcher!", "post": "Glühwürmer leuchten nur nachts. Dann ist der Wald wunderschön."},
	"dw_linda": {"name": "Forscherin Linda", "team": [["funkhoernchen", 17], ["pilzlein", 17]], "money": 18,
		"pre": "Die Kristalle aus der Grotte – hast du sie gesehen? Erst kämpfen, dann reden!", "win": "Na schön, reden wir.", "post": "In der Grotte gibt es Kristallschalter. Sie senken die Sperren einer Farbe."},
	"dw_tim": {"name": "Junge Tim", "team": [["murmli", 16], ["spaetzle", 16], ["funkhoernchen", 17]], "money": 14,
		"pre": "Ich hab mich verlaufen. Aber kämpfen kann ich trotzdem!", "win": "Und jetzt bin ich auch noch besiegt.", "post": "Weißt du, wo es nach Torfmoor geht?"},
	"dw_geist": {"name": "Steinzeit-Geist", "sprite": "geist", "ancient": true, "team": [["glitzerspinne", 18], ["irrlicht", 19]], "money": 0,
		"pre": "Uuuh … der Wald gehört der Nacht …", "win": "Uuuh … die Nacht verneigt sich …", "post": "…"},
	# Küstenweg
	"kw_bert": {"name": "Wanderer Bert", "team": [["natterli", 21], ["murmli", 21], ["moewi", 22]], "money": 16,
		"pre": "Endlich Meerluft! Zeit für einen Kampf!", "win": "Die Luft ist raus.", "post": "Möwis kreisen hier überall."},
	"kw_ella": {"name": "Schülerin Ella", "team": [["moewi", 22], ["knipser", 23]], "money": 14,
		"pre": "Ich sammle Muscheln. Und Siege!", "win": "Nur Muscheln heute.", "post": "Knipser verstecken sich im Sand."},
	"kw_sven": {"name": "Schwimmer Sven", "team": [["kaulquapp", 22], ["teichfrosch", 23], ["zitterling", 22]], "money": 16,
		"pre": "Bist du auch zum Schwimmen hier?", "win": "Ich geh baden. Im wörtlichen Sinn.", "post": "Nachts kommen Zitterlinge ans Ufer. Vorsicht, die bitzeln!"},
	# Glutpfad / Feuerberg
	"gp_karl": {"name": "Bergsteiger Karl", "team": [["bockling", 29], ["buddel", 29], ["steinbock", 31]], "money": 18,
		"pre": "Berg heil! Und Kampf heil!", "win": "Abgestürzt!", "post": "Oben auf dem Plateau liegt Gratheim. Aber nur, wer klettern kann, kommt hin."},
	"gp_hans": {"name": "Arbeiter Hans", "team": [["schlackling", 30], ["menhirchen", 30]], "money": 18,
		"pre": "Der Felsblock da vorne lässt sich nicht bewegen. Ich hab's versucht. Jetzt kämpfe ich eben.", "win": "Auch das bewegt sich nicht.", "post": "Wer stemmen kann, schiebt den Block in die Lava. Hab ich mal gehört."},
	"gp_uwe": {"name": "Wanderer Uwe", "team": [["turmfalk", 30], ["natterli", 29], ["giftnatter", 31]], "money": 18,
		"pre": "Hier oben pfeift der Wind. Und mein Turmfalk pfeift mit!", "win": "Weggeweht …", "post": "Turmfalken sehen alles. Nur meine Niederlage nicht."},
	"fb_greta": {"name": "Bergsteigerin Greta", "team": [["schlackling", 32], ["lavaschnecke", 34]], "money": 20,
		"pre": "Hitzefest? Das werden wir sehen!", "win": "Mir ist heiß geworden …", "post": "In den Glutkammern musst du Felsblöcke in die Lava stemmen."},
	"fb_bodo": {"name": "Arbeiter Bodo", "team": [["buddel", 33], ["schaufelmull", 34], ["schlackling", 33]], "money": 20,
		"pre": "Ich grabe hier nach Erz. Störst du mich etwa?", "win": "Mein Erz!", "post": "Weiter oben soll es noch heißer sein."},
	# Gratheim / Firnpfad / Gletscher
	"fp_vroni": {"name": "Bergsteigerin Vroni", "team": [["firnhase", 36], ["wollni", 36], ["bockling", 35]], "money": 20,
		"pre": "Schnee unter den Füßen und ein Kampf vor der Brust!", "win": "Ich bin eingeschneit.", "post": "Die Eishöhle liegt ganz oben am Pfad."},
	"fp_sepp": {"name": "Wanderer Sepp", "team": [["steinbock", 37], ["gipfeladler", 37]], "money": 20,
		"pre": "Der Gipfeladler gehört mir. Willst du ihn sehen?", "win": "Er ist davongeflogen!", "post": "Gipfeladler zeigen sich nur tagsüber."},
	"fp_geist": {"name": "Steinzeit-Geist", "sprite": "geist", "ancient": true, "team": [["frostkauz", 38], ["irrfeuer", 38], ["wollni", 37]], "money": 0,
		"pre": "Uuuh … friert der lange Winter noch …?", "win": "Uuuh … es wird wärmer …", "post": "…"},
	"gl_xaver": {"name": "Bergsteiger Xaver", "team": [["wollni", 38], ["stalagmor", 38], ["frostkauz", 39]], "money": 22,
		"pre": "Ich rutsche hier seit Stunden im Kreis. Ein Kampf zur Abwechslung!", "win": "Und wieder ausgerutscht.", "post": "Auf dem Eis halten dich nur Felsen auf. Denk voraus!"},
	# Hünengrab
	"hg_bea": {"name": "Archäologin Bea", "team": [["buddel", 6], ["menhirchen", 7]], "money": 14,
		"pre": "Hier unten haben wir Knochen von Wesen gefunden. Und du störst meine Grabung!", "win": "Na gut, na gut.", "post": "Die Kammer weiter hinten ist versiegelt. Nur nachts hört man dort Stimmen – oder immer?"},
	"hg_geist": {"name": "Steinzeit-Geist", "sprite": "geist", "ancient": true, "team": [["flederling", 7], ["irrlicht", 8]], "money": 0,
		"pre": "Uuuh … wer wandelt im Grab …?", "win": "Uuuh … geh weiter, Kind …", "post": "…"},
	# Leuchtgrotte / Brandung
	"lg_moritz": {"name": "Käferfan Moritz", "team": [["glitzerspinne", 21], ["mottlicht", 21], ["gluehwurm", 22]], "money": 18,
		"pre": "Endlich Licht! Und gleich ein Gegner!", "win": "Das Licht geht aus.", "post": "Hast du die Schalter schon ausprobiert? Rot runter, Blau hoch – oder andersrum."},
	"bh_jule": {"name": "Schwimmerin Jule", "team": [["zitterling", 26], ["knipser", 27], ["moewi", 26]], "money": 18,
		"pre": "Gegen die Strömung zu schwimmen ist sinnlos. Gegen mich auch!", "win": "Abgetrieben!", "post": "Die Kammer unten ist uralt. Da wohnt jemand."},
	"bh_hark": {"name": "Seemann Hark", "team": [["knipser", 25], ["tropfling", 26], ["zitterling", 25]], "money": 20,
		"pre": "Ahoi! Bist du durch die Strömung gekommen? Dann bist du stark genug für mich.", "win": "Schiffbruch!", "post": "Lass dich von den Strömungen nicht nach Süden ziehen."},
	# Die Tiefe
	"ti_geist1": {"name": "Uras Gefährte", "sprite": "geist", "ancient": true, "team": [["grossmenhir", 46], ["nachtfluegler", 46], ["stalagmor", 47]], "money": 0,
		"pre": "Uuuh … wer zu Ura will, muss an uns vorbei …", "win": "Uuuh … geh, Ura wartet …", "post": "…"},
	"ti_geist2": {"name": "Uras Gefährte", "sprite": "geist", "ancient": true, "team": [["irrfeuer", 47], ["zitteraal", 47], ["schaufelmull", 47]], "money": 0,
		"pre": "Uuuh … wir haben so lange gewartet …", "win": "Uuuh … endlich …", "post": "…"},
	"ti_geist3": {"name": "Uras Gefährte", "sprite": "geist", "ancient": true, "team": [["flintechse", 47], ["giftnatter", 47], ["geweihkaefer", 48], ["quarzhirsch", 48]], "money": 0,
		"pre": "Uuuh … der letzte Wächter vor der Halle …", "win": "Uuuh … du bist würdig …", "post": "…"},
}

## Innenräume mit eigenen Personen (Schlüssel = inst des Gebäudes); shop = Ladensortiment
const INSTANCES := {
	"tm_rast": {"name": "Rasthaus Torfmoor", "npcs": []},
	"mh_rast": {"name": "Rasthaus Muschelhafen", "npcs": []},
	"gh_rast": {"name": "Rasthaus Gratheim", "npcs": [
		{"x": 3, "y": 6, "npc": "bergsteiger", "name": "Bergsteiger", "dir": "e", "talk": [
			["say", "Nach dem Rasten schmeckt der Gipfel doppelt gut.", "Bergsteiger"]]}]},
	"tm_laden": {"name": "Laden Torfmoor", "shop": "torfmoor", "npcs": []},
	"mh_laden": {"name": "Laden Muschelhafen", "shop": "muschelhafen", "npcs": []},
	"gh_laden": {"name": "Laden Gratheim", "shop": "gratheim", "npcs": []},
	"tm_haus": {"name": "Stelzenhaus", "npcs": [
		{"x": 4, "y": 4, "npc": "oma", "name": "Oma Tjarda", "dir": "s", "talk": [
			["say", "Das Haus steht auf Stelzen, weil das Moor jeden Frühling steigt. Die Steinzeitleute haben es genauso gemacht.", "Oma Tjarda"],
			["if", "!tm_beere", [
				["say", "Hier, Kind. Eine Allheilbeere aus meinem Garten.", "Oma Tjarda"],
				["give", "allheilbeere", 1],
				["flag", "tm_beere"]]]]}]},
	"tm_huette": {"name": "Hütte am Moor", "npcs": [
		{"x": 6, "y": 4, "npc": "fischer", "name": "Moorfischer Tammo", "dir": "w", "talk": [
			["say", "Im Moorpfad wohnt ein Geist, sagen die Leute. Nur nachts. Ich glaub ja nicht an so was.", "Moorfischer Tammo"],
			["say", "Na gut, ein bisschen.", "Moorfischer Tammo"]]}]},
	"mh_haus": {"name": "Haus am Hafen", "npcs": [
		{"x": 3, "y": 4, "npc": "seemann", "name": "Kapitän Ove", "dir": "e", "talk": [
			["say", "In meiner Jugend bin ich bis ans Ende des Meeres gefahren. Da ist nichts. Nur noch mehr Meer.", "Kapitän Ove"],
			["if", "!mh_seil", [
				["say", "Nimm das. Ein gutes Seil bringt dich aus jeder Höhle zurück.", "Kapitän Ove"],
				["give", "hoehlenseil", 2],
				["flag", "mh_seil"]]]]}]},
	"gh_haus": {"name": "Berghütte", "npcs": [
		{"x": 5, "y": 4, "npc": "opa", "name": "Opa Florian", "dir": "s", "talk": [
			["say", "Als Bub hab ich im Gletscher ein Geweih gefunden, so groß wie ein Scheunentor. Ich hab's liegen lassen.", "Opa Florian"],
			["say", "Vielleicht liegt es noch da. Das Museum in Muschelhafen würde sich freuen.", "Opa Florian"]]}]},
	"gh_haus2": {"name": "Haus der Familie Huber", "npcs": [
		{"x": 3, "y": 3, "npc": "forscherin", "name": "Sternkundlerin Hanne", "dir": "e", "talk": [
			["say", "Die Sternwarte ist älter als das Dorf. Viel älter. Die Steine sind nach den Sternen ausgerichtet.", "Sternkundlerin Hanne"],
			["if", "!gh_nachtstein", [
				["say", "Für nächtliche Ausflüge: ein Nachtstein. Bei Nacht fängt er dreimal so gut.", "Sternkundlerin Hanne"],
				["give", "nachtstein", 3],
				["flag", "gh_nachtstein"]]]]}]},
}
