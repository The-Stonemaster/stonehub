class_name PSStory
extends RefCounted
## Geschichte von Pokestein: Skripte (Befehle siehe PSEvents), Trainer, Innenräume und Läden.
## Texte: {name} = Spielername, {rivale} = Lasse, {wesen} = erstes Wesen im Team, {starter} = Startwesen.

const S2 = preload("res://games/pokestein/ps_story_world.gd")

## Rivale nimmt das Wesen mit Typvorteil
const RIVAL_PICK := {"moosruessel": "glimmigel", "glimmigel": "bibbel", "bibbel": "moosruessel"}
const STARTER_LINES := {
	"moosruessel": ["moosruessel", "moosmammut", "urwaldmammut"],
	"glimmigel": ["glimmigel", "glutigel", "magmaigel"],
	"bibbel": ["bibbel", "bachbiber", "dammbiber"],
}

const SCRIPTS_BASE := {
	# --- Zuhause ---------------------------------------------------------------------------------------
	"intro": [
		["wait", 0.4],
		["say", "Heute ist dein erster Tag als Forschungsassistent bei Professorin Feldspat."],
		["say", "Seit dem großen Fund in der Grabung spricht ganz Kieselbach von nichts anderem."],
		["say", "Am besten gehst du gleich hinunter."],
		["flag", "intro_done"],
	],
	"mama": [
		["if", "!got_starter", [
			["say", "Guten Morgen, {name}! Die Professorin hat schon zweimal angerufen."],
			["say", "Dieser Stein aus der Grabung ist in allen Zeitungen. Steinzeit-Menschen mit Wesen – stell dir das vor!"],
			["say", "Lauf schnell rüber zur Forschungsstation. Sie liegt oben am Dorfplatz."],
		], [
			["say", "Da bist du ja! Und mit einem eigenen Wesen – ich bin so stolz auf dich."],
			["say", "Ruht euch kurz aus, bevor ihr wieder losgeht."],
			["heal"],
			["say", "So, frisch wie der Morgen! Pass gut auf euch auf."],
		]],
	],
	# --- Forschungsstation ------------------------------------------------------------------------------------
	"prof": [
		["if", "!prof_intro", [["call", "prof_intro"]], [
			["if", "!got_starter", [["say", "Na los, such dir einen Gefährten aus! Die Bannsteine liegen dort auf dem Tisch.", "Prof. Feldspat"]], [
				["call", "prof_hinweis"],
			]],
		]],
	],
	"prof_intro": [
		["face", "self", "player"],
		["say", "Ah, {name}! Da bist du ja. Komm, sieh dir das an!", "Prof. Feldspat"],
		["say", "Das ist der Urstein. Vor drei Wochen haben wir ihn in der Grabung gefunden – rund zwölftausend Jahre alt.", "Prof. Feldspat"],
		["say", "Sieh dir die Ritzungen an: Menschen. Und neben ihnen … Wesen. Sie kämpfen nicht gegeneinander, sie kämpfen gemeinsam!", "Prof. Feldspat"],
		["say", "Die Menschen der Steinzeit waren schon Trainer. Das stellt alles auf den Kopf, was wir über unsere Geschichte wussten!", "Prof. Feldspat"],
		["say", "Leider ist der Stein zerbrochen. Acht Stücke fehlen. Die Zeichen am Rand deuten auf acht Fundstätten in ganz Felsmark.", "Prof. Feldspat"],
		["say", "Ober- und unterirdisch, manche seit Jahrtausenden unberührt. Dafür brauche ich jemanden mit Mut – und einen Gefährten.", "Prof. Feldspat"],
		["say", "Auf dem Tisch liegen drei Bannsteine mit Wesen aus unserem Forschungsgehege. Such dir eins aus!", "Prof. Feldspat"],
		["flag", "prof_intro"],
	],
	"starter_tisch": [
		["if", "got_starter", [["say", "Hier lagen die drei Bannsteine. Jetzt ist nur noch einer übrig."]], [
			["if", "!prof_intro", [["say", "Drei Bannsteine mit eingeritzten Zeichen. Besser erst mit der Professorin sprechen."]], [
				["starter"],
				["if", "got_starter", [["call", "rivale_kommt"]]],
			]],
		]],
	],
	"rivale_kommt": [
		["say", "Moment! Wartet auf mich!", "???"],
		["walk", "rivale_labor", "nnn"],
		["face", "player", "w"],
		["face", "rivale_labor", "e"],
		["say", "Puh, geschafft. Hallo, Tante Ilse! Hallo, {name}!", "{rivale}"],
		["say", "Ich bin auch Assistent hier, schon vergessen? Ich will auch eins!", "{rivale}"],
		["say", "{rivale}, du bist zu spät – aber gut, nimm dir den letzten Bannstein.", "Prof. Feldspat"],
		["say", "Den nehme ich! Und weißt du was, {name}? Lass uns gleich sehen, wer der bessere Trainer ist!", "{rivale}"],
		["rival", 1],
		["say", "Na gut … fürs Erste. Aber die Stücke des Ursteins finde ich vor dir!", "{rivale}"],
		["walk", "rivale_labor", "sss"],
		["flag", "rivale_1_weg"],
		["call", "prof_auftrag"],
	],
	"prof_auftrag": [
		["face", "prof", "player"],
		["say", "Dieser Junge … Er meint es nicht böse. Hier, das brauchst du für die Reise:", "Prof. Feldspat"],
		["give", "feldbuch", 1],
		["say", "Das Feldbuch führt deine Chronik. Jedes Wesen, das du siehst oder bannst, wird darin eingetragen.", "Prof. Feldspat"],
		["give", "fangstein", 5],
		["give", "heilkraut", 3],
		["say", "Mit Fangsteinen bannst du wilde Wesen – am besten, wenn sie geschwächt sind oder schlafen.", "Prof. Feldspat"],
		["say", "Übrigens: Viele Wesen haben einen Rhythmus. Manche sind bei Tag stark, andere nachts. Achte auf Sonne und Mond!", "Prof. Feldspat"],
		["say", "Die erste Spur führt zum Hünengrab am Ostrand des Dorfs. Seit dem Fund hört man dort nachts Stimmen …", "Prof. Feldspat"],
		["say", "Komm zu mir, wenn du etwas findest. Viel Glück, {name}!", "Prof. Feldspat"],
		["flag", "prof_auftrag"],
	],
	"prof_hinweis": [
		["if", "frag>=7", [["say", "Sieben Stücke! Der Urstein ist fast vollständig. Das letzte Stück liegt dort, wo alles begann – unter der Grabung.", "Prof. Feldspat"]], [
		["if", "frag>=1", [
			["say", "Jedes Tafelstück erzählt ein Kapitel aus Uras Leben. Ich lese sie jeden Abend wieder und wieder.", "Prof. Feldspat"],
			["say", "Wenn du die Tafel ansehen willst: Sie liegt in deinem Menü unter „Tafel“.", "Prof. Feldspat"],
		], [
			["say", "Das Hünengrab liegt hinter dem Zaun am Ostrand des Dorfs. Sei vorsichtig da drin!", "Prof. Feldspat"],
		]]]],
		["if", "!item:fangstein", [
			["say", "Dir sind die Fangsteine ausgegangen? Hier, nimm ein paar. Im Laden in Torfmoor gibt es mehr.", "Prof. Feldspat"],
			["give", "fangstein", 3],
		]],
	],
	"urstein": [
		["say", "Der Urstein. Feine Ritzungen zeigen Menschen und Wesen Seite an Seite, darüber ein achtzackiger Stern."],
		["if", "frag>=1", [["say", "Die gefundenen Stücke liegen passgenau an den Bruchkanten."]]],
	],
	"lehrling": [
		["if", "!got_starter", [["say", "Die Professorin hat seit drei Wochen kaum geschlafen. Dieser Stein lässt sie nicht los.", "Assistent Jonas"]], [
			["say", "Tipp von mir: Halte B gedrückt, dann rennst du. Und in hohem Gras lauern wilde Wesen.", "Assistent Jonas"],
			["say", "Geschwächte Wesen lassen sich leichter bannen. Schlafende noch leichter!", "Assistent Jonas"],
		]],
	],
	# --- Kieselbach -------------------------------------------------------------------------------------------------
	"nord_sperre": [
		["say", "He, warte! Ohne eigenes Wesen solltest du nicht ins hohe Gras gehen!", "Stimme"],
		["walk", "player", "s"],
	],
	"torwache": [
		["say", "Hier geht's zum Hünengrab. Ohne Wesen lasse ich niemanden durch – da drinnen spukt's!", "Grabungsleiter Bertram"],
	],
	"bertram": [
		["say", "Seit wir den Urstein gefunden haben, leuchtet nachts etwas im Hünengrab. Mir ist das nicht geheuer.", "Grabungsleiter Bertram"],
	],
	"grube": [
		["if", "tiefe_offen", [["warp", "tiefe_1", 14, 2, "s"]], [
			["if", "frag>=7", [["call", "grube_oeffnen"]], [
				["say", "Die Grube, in der der Urstein lag. Ganz unten ist der Boden mit einer glatten Steinplatte versiegelt."],
			]],
		]],
	],
	"kb_kind": [["say", "Ich will später auch Wesen-Forscher werden! Oder Lokführer. Oder beides!", "Kind"]],
	"kb_frau": [
		["if", "nacht", [["say", "Nachts kommen andere Wesen heraus als bei Tag. Und die Igel glimmen dann so schön!", "Gärtnerin Hella"]],
			[["say", "Bei Sonnenschein sind meine Moos-Wesen besonders munter. Bei Nacht schlafen sie.", "Gärtnerin Hella"]]],
	],
	"kb_arbeiter": [["say", "Wir graben hier seit dem Frühjahr. Der Urstein lag in der Grube dort, tief unter dem Sand.", "Arbeiter Ole"]],
	# --- Rasthaus, Laden, Gehege ------------------------------------------------------------------------------------
	"quelle": [
		["ask", "Willkommen im Rasthaus! Möchtest du deine Wesen in der warmen Quelle ausruhen lassen?", ["Ja", "Rasten", "Nein"], "Quellhüterin"],
		["if", "antwort=0", [["call", "quelle_heilen"]], [
			["if", "antwort=1", [["rest"]], [["say", "Komm jederzeit wieder!", "Quellhüterin"]]],
		]],
	],
	"quelle_heilen": [
		["say", "Einen Augenblick …", "Quellhüterin"],
		["heal"],
		["heal_spot_here"],
		["say", "Deine Wesen sind wieder bei Kräften. Komm jederzeit wieder!", "Quellhüterin"],
	],
	"quellbecken": [
		["ask", "Eine dampfende Quelle. Deine Wesen darin baden lassen?", ["Ja", "Nein"]],
		["if", "antwort=0", [["heal"], ["heal_spot_here"], ["say", "Deine Wesen sind wieder bei Kräften."]]],
	],
	"laden": [["shop", "auto"]],
	"gehege": [["pc"]],
	"marn": [
		["if", "!marn_kennt", [
			["say", "Willkommen im Museum Muschelhafen! Ich bin Direktorin Marn.", "Direktorin Marn"],
			["say", "Mit dieser Maschine kann ich aus Fossilien wieder lebende Wesen der Urzeit erwecken. Fragt mich nicht, wie – es funktioniert einfach!", "Direktorin Marn"],
			["flag", "marn_kennt"],
		]],
		["fossil"],
	],
}

const TRAINERS_BASE := {
	"rivale_1": {"name": "{rivale}", "sprite": "rivale", "kind": "rival", "lose_ok": true, "money": 12, "music": "rivale",
		"stage_levels": [[5]], "extra": [],
		"pre": "", "win": "Was?! Ich hab verloren?", "lose": "Ha! Ich bin eben der Bessere!"},
}

## Innenräume mit eigenen Personen (Schlüssel = inst des Gebäudes)
const INSTANCES_BASE := {
	"kb_nachbar": {"name": "Haus der Familie Brecher", "npcs": [
		{"x": 3, "y": 4, "npc": "opa", "name": "Opa Brecher", "dir": "e", "talk": [
			["say", "Als ich jung war, haben wir in der Grabung nur Tonscherben gefunden. Und jetzt so ein Stein!", "Opa Brecher"],
			["say", "Mein Vater sagte immer: Die Steine im Moor singen, wenn die Sterne wachen. Ich hab's nie gehört.", "Opa Brecher"]]},
	]},
	"kb_oma": {"name": "Haus von Gärtnerin Hella", "npcs": [
		{"x": 6, "y": 3, "npc": "oma", "name": "Oma Lisbeth", "dir": "s", "move": "look", "talk": [
			["if", "!kb_heilkraut", [
				["say", "Du gehst auf Reisen? Dann nimm das hier mit, Kindchen.", "Oma Lisbeth"],
				["give", "heilkraut", 2],
				["flag", "kb_heilkraut"],
			], [
				["say", "Wesen werden müde wie wir. Gönn ihnen in den Rasthäusern eine Rast.", "Oma Lisbeth"],
			]]]},
	]},
}

const SHOPS := {
	"torfmoor": ["fangstein", "heilkraut", "heilsalbe", "gegengift", "brandsalbe", "duftrauch"],
	"muschelhafen": ["fangstein", "bannstein", "nachtstein", "sonnenstein", "heilsalbe", "grosssalbe", "allheilbeere", "belebungskraut", "duftrauch", "hoehlenseil"],
	"gratheim": ["bannstein", "kristallstein", "nachtstein", "sonnenstein", "grosssalbe", "vollsalbe", "allheilbeere", "belebungskraut", "quellwasser", "duftrauch", "hoehlenseil"],
}

static var _scripts := {}
static var _trainers := {}
static var _instances := {}


static func scripts() -> Dictionary:
	if _scripts.is_empty():
		_scripts = SCRIPTS_BASE.duplicate()
		_scripts.merge(S2.SCRIPTS)
	return _scripts


static func trainers() -> Dictionary:
	if _trainers.is_empty():
		_trainers = TRAINERS_BASE.duplicate()
		_trainers.merge(S2.TRAINERS)
	return _trainers


static func instances() -> Dictionary:
	if _instances.is_empty():
		_instances = INSTANCES_BASE.duplicate()
		_instances.merge(S2.INSTANCES)
	return _instances


## Team eines Trainers. Rivale: Startwesen mit Typvorteil (Stufe → Entwicklung) plus weitere Wesen.
static func trainer_team(id: String, starter: String) -> Array:
	var t: Dictionary = trainers().get(id, {})
	var out: Array = []
	if t.has("stage_levels"):
		var pick: String = RIVAL_PICK.get(starter, "glimmigel")
		var line: Array = STARTER_LINES[pick]
		for e: Array in t.get("extra", []):
			out.append([String(e[0]), int(e[1])])
		var lv := int((t["stage_levels"] as Array)[0][0])
		var sp: String = line[0] if lv < 16 else (line[1] if lv < 34 else line[2])
		out.append([sp, lv])
		return out
	for e: Array in t.get("team", []):
		out.append([String(e[0]), int(e[1])])
	return out
