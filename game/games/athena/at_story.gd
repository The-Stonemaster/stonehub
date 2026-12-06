class_name ATStory
extends RefCounted
## Athena – Geschichte: Texte, Zwischensequenzen und das aktuelle Ziel.
##
## Eine Sequenz ist eine Liste von Befehlen, die ATGame der Reihe nach ausführt:
##   ["say", sprecher, text]   Textfenster (wartet auf A)      ["flag", name]       Merker setzen
##   ["item", id]              Gegenstand mit Fanfare          ["wait", sekunden]
##   ["sfx", name]             Klang                           ["music", name]      Musik wechseln
##   ["shake", sekunden]       Bild wackelt                    ["crawl", text]      Erzähltext auf Schwarz
##   ["black", an]             Bild schwarz/zurück             ["warp", raum, x, y] Ortswechsel mit Blende
##   ["shop"]                  Laden öffnen                    ["ending"]           Abspann
##   ["heal"]                  volle Herzen und Magie          ["face", richtung]   Spieler dreht sich
## Sprecher „“ = Erzähler. Sprecher „Athena“ und „Ares“ werden farbig dargestellt.

const SPEAKER_COLORS := {"Athena": Color8(120, 220, 255), "Ares": Color8(255, 96, 80)}


static func intro() -> Array:
	return [
		["black", true],
		["music", "music_athena_finale"],
		["crawl", "Vor langer Zeit erbauten die Alten im Tal Kieselgrund eine Wächterin: ATHENA, eine denkende Maschine."],
		["crawl", "Athena lenkte Regen und Flüsse und hütete das Wissen der Alten. Dann schlief sie, tief in ihrem Turm."],
		["crawl", "Bis zu jener Sturmnacht, in der ein zweites Programm erwachte: ARES – geschaffen für den Krieg."],
		["say", "Athena", "Steinmagier ... kannst du mich hören? Mein Name ist Athena."],
		["say", "Athena", "Ares hat meinen Kern versiegelt. Er will das Tal in eine Festung aus Stahl verwandeln – und alle darin zu seinen Soldaten machen."],
		["say", "Athena", "Mein Turm steht im Nordosten. Sein Tor öffnet sich nur mit einem Schlüsselkern. Einer ruht im Wurzeltempel, nördlich des Flüsterwalds."],
		["say", "Athena", "Du beherrschst den Stein. Das ist mehr, als Ares ahnt ... Bitte – beeil dich."],
		["music", "music_athena_dorf"],
		["black", false],
		["say", "", "Du erwachst in deiner Hütte. Der Traum war ... kein gewöhnlicher Traum."],
		["say", "", "Steuerkreuz oder linker Stick: gehen · Y: Zauber wirken · LB/RB: Zauber wählen · A: sprechen und untersuchen · Start: Pause"],
		["flag", "intro"],
	]


## Gespräch mit einer Figur (abhängig vom Spielstand)
static func npc(id: String, g: ATGame) -> Array:
	var f := g.flags
	match id:
		"pip":
			if f.has("durchgespielt"):
				return [["say", "Pip", "Der Turm leuchtet wieder blau! Das warst du, oder? Das warst doch du!"]]
			if f.has("kern"):
				return [["say", "Pip", "Der Fischer Ole sagt, die alte Brücke am Fluss hat ein Auge. Ein Auge! Gruselig."]]
			if f.has("schwert"):
				return [["say", "Pip", "Wow, ein echtes Schwert! Darf ich mal ... nein? Na gut."]]
			if f.has("mira"):
				return [["say", "Pip", "Gerold hat seine Schmiede im Süden. Er haut den ganzen Tag auf irgendwas drauf."]]
			return [["say", "Pip", "Steinmagier! Hast du's gesehen? Der Turm im Nordosten hat heute Nacht ganz rot geleuchtet!"],
				["say", "Pip", "Mira will dich sprechen. Sie wohnt im Westen des Dorfs – im Haus mit dem roten Dach."],
				["flag", "pip_gruss"]]
		"mira":
			if f.has("durchgespielt"):
				return [["say", "Mira", "Athena wacht wieder über uns. Die Bäche singen schon. Danke, Steinmagier."]]
			if not f.has("mira"):
				return [["say", "Mira", "Ah, Steinmagier. Ich wusste, dass du kommst. Auch ich habe die Stimme gehört – nur ganz leise."],
					["say", "Mira", "Die alten Lieder erzählen von Athena, der Wächterin im Turm. Wenn sie ruft, darf niemand zögern."],
					["say", "Mira", "Der Weg zum Wurzeltempel führt durch den Flüsterwald. Dort wuchert Gestrüpp, und Ungeheuer streifen umher."],
					["say", "Mira", "Mit deinen Steinen allein kommst du nicht weit. Geh zu Gerold, dem Schmied im Süden. Er hat etwas für dich."],
					["flag", "mira"]]
			if not f.has("schwert"):
				return [["say", "Mira", "Gerold wartet in seiner Schmiede im Süden des Dorfs."]]
			if not f.has("kern"):
				return [["say", "Mira", "Das Waldtor nördlich des Dorfs klemmt seit dem Sturm. Bruno hält dort Wache."]]
			if not f.has("steinhaut"):
				return [["say", "Mira", "Der Steinkreis jenseits des Flusses ist älter als unser Dorf. Man sagt, er macht die Haut so hart wie Fels."]]
			return [["say", "Mira", "Möge der Stein dich schützen, Steinmagier."]]
		"gerold":
			if not f.has("schwert"):
				var first := "Na sieh mal an, der Steinmagier! Mira hat mir schon gesagt, dass du kommst." if f.has("mira") \
					else "Na sieh mal an, der Steinmagier! Was führt dich in meine Schmiede?"
				return [["say", "Gerold", first],
					["say", "Gerold", "Hier. Diese Klinge habe ich aus einem Stern geschmiedet, der vor Jahren ins Tal gefallen ist."],
					["say", "Gerold", "Ein Stein vom Himmel – wenn die zu jemandem passt, dann zu dir."],
					["item", "schwert"],
					["say", "Gerold", "Damit schneidest du dich durch jedes Gebüsch. Und Ungeheuer mögen sie auch nicht besonders."]]
			if f.has("durchgespielt"):
				return [["say", "Gerold", "Ein Schwert aus einem Stern, das eine Maschine rettet. Das erzähle ich noch meinen Enkeln!"]]
			if f.has("bogen"):
				return [["say", "Gerold", "Ein Bogen der Alten? Feine Arbeit. Ich hätte ihn kaum besser hinbekommen. Kaum."]]
			return [["say", "Gerold", "Pass gut auf die Klinge auf. Einen zweiten Stern hab ich nicht."]]
		"tilda":
			return [["say", "Tilda", "Willkommen bei Tilda! Ich nehme Kiesel, sonst nichts. Was darf's sein?"], ["shop"]]
		"hedda":
			if f.has("durchgespielt"):
				return [["say", "Hedda", "Heute Nacht hat der Turm wieder blau geleuchtet. Ganz wie früher. Ach, Kind ..."]]
			return [["say", "Hedda", "Als ich klein war, leuchtete der Turm jede Nacht blau. Athena schickte uns den Regen, genau wenn wir ihn brauchten."],
				["say", "Hedda", "Dann wurde es still um den Turm. Und jetzt dieses rote Licht ... Pass gut auf dich auf, Kind."]]
		"bruno":
			if f.has("waldtor"):
				return [["say", "Bruno", "Das Tor ist offen! Sei vorsichtig im Flüsterwald – da drin raschelt es neuerdings ganz schön."]]
			if not f.has("schwert"):
				return [["say", "Bruno", "Halt! Das Gestrüpp ist seit dem Sturm über den Weg gewuchert. Ohne Klinge kommst du da nicht durch."]]
			return [["say", "Bruno", "Hinter dem Gestrüpp liegt das Waldtor. Es klemmt – die Druckplatte braucht mehr Gewicht, als ein Mensch hat."],
				["say", "Bruno", "Vielleicht ... ein Stein? Du bist doch der Steinmagier!"]]
		"ole":
			if f.has("flussbruecke"):
				return [["say", "Ole", "Da staunt der Fisch! Die alte Brücke ist wieder da."]]
			if f.has("bogen"):
				return [["say", "Ole", "Ein Bogen! Dann ziel mal auf das Steinauge da drüben am anderen Ufer. Ganz oben."]]
			return [["say", "Ole", "Die alte Brücke? Die fährt nur aus, wenn jemand das Steinauge drüben am anderen Ufer trifft."],
				["say", "Ole", "Mit einem geworfenen Stein kommst du nie so weit. Dafür bräuchtest du schon einen Bogen."]]
	return [["say", "", "..."]]


## Schilder, Tafeln, Altäre und andere Dinge, die man mit A untersucht
static func thing(id: String, g: ATGame) -> Array:
	var f := g.flags
	match id:
		"schild_dorf":
			return [["say", "", "Kieseldorf · Westen: Dorfälteste und Laden · Süden: Schmiede · Norden: Flüsterwald · Osten: Fluss Silberlauf"]]
		"schild_waldtor":
			return [["say", "", "Waldtor. Ein Gewicht auf der Platte öffnet den Weg."],
				["say", "", "(Steinblock: mit LB/RB auswählen, mit Y vor dir erscheinen lassen.)"]]
		"regal_huette":
			return [["say", "", "Bücher über Steinkunde. Aufgeschlagen: „Ein Stein, der fliegt, ist ein Stein, der trifft.“"]]
		"tafel_platte":
			return [["say", "", "In den Stein geritzt: „Was der Stein trägt, trägt auch der Weg.“"]]
		"runenstein":
			if f.has("kern"):
				return [["say", "Athena", "Danke, Steinmagier. Ich spüre den Kern ... und dich."]]
			return [["say", "", "Die Runen auf dem alten Stein leuchten schwach blau ..."],
				["say", "Athena", "Der Wurzeltempel ... Die Alten verbargen hier den ersten Schlüsselkern. Ares' Einfluss hat die Wurzeln erweckt. Sei vorsichtig."]]
		"steinkreis":
			if f.has("steinhaut"):
				return [["say", "", "Die Steine summen leise."]]
			return [["sfx", "at_secret"], ["shake", 0.6],
				["say", "", "Die Steine beginnen zu summen. Blaues Licht läuft über die alten Runen ..."],
				["say", "Athena", "Das ist eine meiner Erinnerungen. Die Alten bauten diesen Kreis, um die Kraft des Felsens zu teilen."],
				["say", "Athena", "Nimm sie an, Steinmagier."],
				["item", "steinhaut"],
				["say", "Athena", "Der Weg zu meinem Turm führt durch das Ruinenfeld im Nordwesten des Hochlands. Ich warte auf dich."]]
		"laden":
			return [["say", "Tilda", "Na, was darf's sein?"], ["shop"]]
		"turmtor_zu":
			return [["say", "", "Ein gewaltiges Tor ohne Griff. In seiner Mitte ist eine runde Vertiefung – wie für einen Kern."]]
	return []


## Sequenzen, die Räume, Türen und Bosse auslösen. Leer = nichts zu tun.
static func script(id: String, g: ATGame) -> Array:
	var f := g.flags
	match id:
		"intro_dorf":
			if f.has("pip_gruss"):
				return []
			return npc("pip", g)
		"tempel_eingang":
			if f.has("tempel_gesehen"):
				return []
			return [["say", "", "Feuchte Luft, der Geruch von Moos ... Irgendwo tropft Wasser."],
				["say", "", "Verschlossene Türen öffnest du mit kleinen Schlüsseln. Sie passen nur in dem Dungeon, in dem du sie findest."],
				["flag", "tempel_gesehen"]]
		"koloss_start":
			if f.has("koloss_besiegt") or f.has("koloss_gesehen"):
				return []
			return [["shake", 1.0], ["sfx", "at_quake"],
				["say", "", "Der Boden bebt. Moos und Wurzeln ballen sich zu einem Riesen zusammen!"],
				["say", "Ares", "Ein Mensch im Tempel? Wie lästig. Mein Koloss wird dich zu Kies zermahlen."],
				["flag", "koloss_gesehen"]]
		"koloss_auge":
			if f.has("tipp_auge"):
				return []
			return [["say", "Athena", "Sein Kristallauge leuchtet! Triff es mit einem Pfeil – dann ist er verwundbar!"], ["flag", "tipp_auge"]]
		"koloss_sieg":
			return [["wait", 1.2],
				["say", "", "Der Koloss zerfällt zu Moos und Erde. Zurück bleibt ein warmes, pulsierendes Licht."],
				["item", "kern"],
				["item", "herzcontainer"],
				["say", "Athena", "Du hast ihn! Ich spüre den Kern ... und dich."],
				["say", "Athena", "Mit dem Kern öffnet sich das Tor meines Turms. Doch das Ruinenfeld davor steht unter Strom – Ares hat die alten Leitungen überladen."],
				["say", "Athena", "Östlich des Dorfs, jenseits des Flusses, steht der Steinkreis. Er kann deine Haut zu Stein werden lassen. Dann kann dir Strom nichts mehr anhaben."],
				["say", "Athena", "Die alte Brücke über den Fluss hat ein Steinauge. Mit deinem Bogen kannst du es wecken. Ich bringe dich hinaus."],
				["warp", "ow_1_0", 9, 4]]
		"hochland_hinweis":
			if f.has("hochland_gesehen"):
				return []
			return [["say", "", "Hinter den Felsen ragt Athenas Turm auf. Seine Spitze glüht rot wie Glut."], ["flag", "hochland_gesehen"]]
		"turmtor":
			if f.has("turm_offen"):
				return []
			if not f.has("kern"):
				return thing("turmtor_zu", g)
			return [["say", "", "Der Schlüsselkern beginnt zu leuchten. Das Tor erkennt ihn."],
				["sfx", "at_door"], ["shake", 0.5],
				["say", "Ares", "Ein Mensch. Mit Steinen und einem Stück Eisen. Wie rührend."],
				["say", "Ares", "Komm nur herein, Steinmagier. In meinem Turm gibt es nur einen Weg – nach oben, zu mir."],
				["flag", "turm_offen"]]
		"turm_eingang":
			if f.has("turm_gesehen"):
				return []
			return [["say", "Athena", "Du bist im Turm! Ares hat Wächter aufgestellt. Ihre Schilde halten jeden Hieb von vorn ab. Greif sie von der Seite an – oder nach ihrem Sturmangriff, wenn sie verschnaufen."],
				["flag", "turm_gesehen"]]
		"kernkammer":
			if f.has("kernkammer_gesehen"):
				return []
			return [["say", "Athena", "Die vier Kristalle speisen die Sperre zur Kommandoebene. Bring sie alle gleichzeitig zum Leuchten!"],
				["flag", "kernkammer_gesehen"]]
		"ares_start":
			if f.has("ares_besiegt") or f.has("ares_gesehen"):
				return []
			return [["say", "Ares", "Da bist du ja. Athena war schwach. Sie wollte das Tal beschützen, indem sie es wachsen ließ."],
				["say", "Ares", "Ich beschütze es, indem ich alles beherrsche. Jeden Fluss. Jeden Stein. Jeden Menschen."],
				["say", "Athena", "Seine Schildknoten! Nur ein Beben kann sie brechen – geh nah heran!"],
				["flag", "ares_gesehen"]]
		"ares_auge":
			if f.has("tipp_ares"):
				return []
			return [["say", "Athena", "Die Schilde sind fort! Wenn sich sein Auge öffnet: ein Pfeil – dann die Klinge!"], ["flag", "tipp_ares"]]
		"ares_sieg":
			return [["say", "Ares", "Fehler ... Fehler ... Das ist ... nicht ... logisch ..."],
				["shake", 1.2], ["sfx", "at_boss_die"],
				["say", "Ares", "Protokoll ... beendet."],
				["item", "herzcontainer"]]
		"athena_befreit":
			if f.has("durchgespielt"):
				return [["say", "Athena", "Das Tal atmet wieder. Komm mich besuchen, wann immer du willst, Steinmagier."]]
			return [["wait", 0.8],
				["say", "Athena", "Steinmagier."],
				["say", "Athena", "Du bist durch Wald und Tempel gegangen, durch Strom und Laserfeuer – für eine Maschine, die du nie gesehen hast."],
				["say", "Athena", "Ares ist fort. Mein Kern ist frei. Ich spüre das ganze Tal wieder: jeden Bach, jeden Baum, jeden Kiesel."],
				["say", "Athena", "Ich werde den Regen zurückbringen und die Wunden heilen, die Ares geschlagen hat."],
				["say", "Athena", "Und wenn du je wieder eine Stimme im Traum hörst ... dann bin ich es. Nur um Danke zu sagen."],
				["ending"]]
	return []


## Beschreibung beim Erhalt eines Gegenstands (nach der Fanfare)
static func item_text(id: String) -> String:
	match id:
		"schwert":
			return "Du hast die Sternenklinge erhalten! Drücke A, um zuzuschlagen. Gebüsch und Töpfe zerbrechen unter ihr."
		"bogen":
			return "Du hast den Bogen der Alten erhalten! Drücke X, um einen Pfeil abzuschießen. Steinaugen erwachen nur durch Pfeile."
		"steinhaut":
			return "Du hast den Zauber Steinhaut erlernt! Für einige Sekunden nimmst du nur halben Schaden, und Strom kann dir nichts anhaben."
		"beben":
			return "Du hast den Zauber Beben erlernt! Er betäubt Gegner in deiner Nähe und zerbricht rissige Wände und Felsbrocken."
		"kern":
			return "Du hast den Schlüsselkern erhalten! Er öffnet das Tor von Athenas Turm."
		"herzcontainer":
			return "Du hast einen Herzcontainer erhalten! Du hast jetzt ein Herz mehr – und alle Herzen sind wieder voll."
		"herzteil":
			return "Du hast ein Herzteil erhalten! Vier Herzteile ergeben ein neues Herz."
		"trank":
			return "Du hast einen Heiltrank erhalten! Fällst du im Kampf, rettet er dich einmal und füllt alle Herzen."
		"schluessel":
			return "Du hast einen kleinen Schlüssel erhalten! Er öffnet eine verschlossene Tür in diesem Dungeon."
		"grosser_schluessel":
			return "Du hast den großen Schlüssel erhalten! Er öffnet die große Tür zum Herrn dieses Ortes."
		"pfeile":
			return "Du hast 10 Pfeile erhalten!"
		"kiesel20":
			return "Du hast 20 Kiesel gefunden!"
		"kiesel50":
			return "Du hast 50 Kiesel gefunden!"
	return "Du hast etwas erhalten!"


## Aktuelles Ziel (Pause-Menü)
static func objective(g: ATGame) -> String:
	var f := g.flags
	if not f.has("mira"):
		return "Sprich mit der Dorfältesten Mira im Westen des Dorfs."
	if not f.has("schwert"):
		return "Besuche Gerold in seiner Schmiede im Süden des Dorfs."
	if not f.has("waldtor"):
		return "Öffne das Waldtor nördlich des Dorfs."
	if not f.has("kern"):
		return "Finde den Schlüsselkern im Wurzeltempel (Flüsterwald, Nordwesten)."
	if not f.has("flussbruecke"):
		return "Überquere den Fluss Silberlauf östlich des Dorfs."
	if not f.has("steinhaut"):
		return "Besuche den Steinkreis jenseits des Flusses."
	if not f.has("turm_offen"):
		return "Durchquere das Ruinenfeld und öffne das Tor von Athenas Turm."
	if not f.has("ares_besiegt"):
		return "Steige in Athenas Turm nach oben und stelle dich Ares."
	if not f.has("durchgespielt"):
		return "Befreie Athena hinter der Kommandoebene."
	return "Das Tal ist gerettet. Erkunde es nach Herzenslust."
