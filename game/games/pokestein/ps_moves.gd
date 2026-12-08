class_name PSMoves
extends RefCounted
## Attacken von Pokestein.
## Felder: n Name · t Typ · c Art (K = Körper: Kraft gegen Härte, E = Element: Essenz gegen Wille, S = Status)
## p Stärke · a Genauigkeit (0 = trifft immer) · pp Einsätze
## Wirkungen: st/stc Zustand und Chance · conf Verwirrung (Chance) · flinch Zurückschrecken (Chance)
## self/sc eigene Werte und Chance · foe/fc gegnerische Werte und Chance · heal Anteil · drain Anteil
## recoil Anteil · hits [min, max] · prio Vorrang · crit kritische Stufe · fixed "level" · time "tag"/"nacht"
## (×1,5 in der eigenen Zeit draußen, ×0,75 in der anderen) · heal_time · protect · rest · seed · d Beschreibung

const MOVES := {
	# Normal
	"rempler": {"n": "Rempler", "t": "Normal", "c": "K", "p": 40, "a": 100, "pp": 35, "d": "Ein kräftiger Stoß mit dem ganzen Körper."},
	"kratzer": {"n": "Kratzer", "t": "Normal", "c": "K", "p": 40, "a": 100, "pp": 35, "d": "Kratzt mit scharfen Krallen."},
	"ruckzuck": {"n": "Ruckzuck", "t": "Normal", "c": "K", "p": 40, "a": 100, "pp": 30, "prio": 1, "d": "So schnell, dass es fast immer zuerst trifft."},
	"biss": {"n": "Biss", "t": "Normal", "c": "K", "p": 60, "a": 100, "pp": 25, "flinch": 10, "d": "Beißt zu. Der Gegner schreckt vielleicht zurück."},
	"stampfer": {"n": "Stampfer", "t": "Normal", "c": "K", "p": 65, "a": 100, "pp": 20, "flinch": 30, "d": "Stampft auf. Der Gegner schreckt oft zurück."},
	"schlitzer": {"n": "Schlitzer", "t": "Normal", "c": "K", "p": 70, "a": 100, "pp": 20, "crit": 1, "d": "Trifft leicht kritisch."},
	"bodycheck": {"n": "Bodycheck", "t": "Normal", "c": "K", "p": 85, "a": 100, "pp": 15, "st": "laehm", "stc": 30, "d": "Wirft sich auf den Gegner. Kann lähmen."},
	"volle_wucht": {"n": "Volle Wucht", "t": "Normal", "c": "K", "p": 90, "a": 85, "pp": 20, "recoil": 0.25, "d": "Wilder Ansturm mit Rückstoß."},
	"urgewalt": {"n": "Urgewalt", "t": "Normal", "c": "K", "p": 120, "a": 100, "pp": 15, "recoil": 0.33, "d": "Alles auf eine Karte – starker Rückstoß."},
	"doppelhieb": {"n": "Doppelhieb", "t": "Normal", "c": "K", "p": 35, "a": 90, "pp": 10, "hits": [2, 2], "d": "Trifft zweimal hintereinander."},
	"hagelschlaege": {"n": "Hagelschläge", "t": "Normal", "c": "K", "p": 18, "a": 85, "pp": 20, "hits": [2, 5], "d": "Trifft zwei- bis fünfmal."},
	"knurren": {"n": "Knurren", "t": "Normal", "c": "S", "p": 0, "a": 100, "pp": 40, "foe": {"kraft": -1}, "d": "Senkt die Kraft des Gegners."},
	"wedeln": {"n": "Wedeln", "t": "Normal", "c": "S", "p": 0, "a": 100, "pp": 30, "foe": {"haerte": -1}, "d": "Senkt die Härte des Gegners."},
	"kriegsschrei": {"n": "Kriegsschrei", "t": "Normal", "c": "S", "p": 0, "a": 0, "pp": 20, "self": {"kraft": 1}, "d": "Erhöht die eigene Kraft."},
	"gellschrei": {"n": "Gellschrei", "t": "Normal", "c": "S", "p": 0, "a": 85, "pp": 30, "foe": {"wille": -2}, "d": "Ein schriller Schrei. Senkt den Willen stark."},
	"verschnaufen": {"n": "Verschnaufen", "t": "Normal", "c": "S", "p": 0, "a": 0, "pp": 10, "heal": 0.5, "d": "Heilt die Hälfte der eigenen LP."},
	"schutzwall": {"n": "Schutzwall", "t": "Normal", "c": "S", "p": 0, "a": 0, "pp": 10, "prio": 4, "protect": true, "d": "Schützt in dieser Runde vor allem. Zweimal hintereinander klappt selten."},
	"tiefschlaf": {"n": "Tiefschlaf", "t": "Normal", "c": "S", "p": 0, "a": 0, "pp": 10, "rest": true, "d": "Schläft zwei Runden und heilt dabei alles."},
	# Glut
	"funkenflug": {"n": "Funkenflug", "t": "Glut", "c": "E", "p": 40, "a": 100, "pp": 25, "st": "brand", "stc": 10, "d": "Kleine Funken. Können verbrennen."},
	"glutbiss": {"n": "Glutbiss", "t": "Glut", "c": "K", "p": 65, "a": 95, "pp": 15, "st": "brand", "stc": 10, "flinch": 10, "d": "Glühende Zähne. Kann verbrennen."},
	"feuerrad": {"n": "Feuerrad", "t": "Glut", "c": "K", "p": 60, "a": 100, "pp": 25, "st": "brand", "stc": 10, "d": "Rollt brennend auf den Gegner zu."},
	"lavaguss": {"n": "Lavaguss", "t": "Glut", "c": "E", "p": 80, "a": 100, "pp": 10, "foe": {"haerte": -1}, "fc": 30, "d": "Zähe Lava. Kann die Härte senken."},
	"flammenstoss": {"n": "Flammenstoß", "t": "Glut", "c": "E", "p": 90, "a": 100, "pp": 15, "st": "brand", "stc": 10, "d": "Ein heißer Feuerstrahl. Kann verbrennen."},
	"hitzewelle": {"n": "Hitzewelle", "t": "Glut", "c": "E", "p": 95, "a": 90, "pp": 10, "st": "brand", "stc": 10, "d": "Glühende Luft. Kann verbrennen."},
	"feuersturm": {"n": "Feuersturm", "t": "Glut", "c": "E", "p": 110, "a": 85, "pp": 5, "st": "brand", "stc": 30, "d": "Ein tosender Feuersturm."},
	"sonnenfeuer": {"n": "Sonnenfeuer", "t": "Glut", "c": "E", "p": 70, "a": 100, "pp": 10, "time": "tag", "d": "Bündelt Sonnenlicht. Bei Tag viel stärker."},
	"irrlichter": {"n": "Irrlichter", "t": "Glut", "c": "S", "p": 0, "a": 85, "pp": 15, "st": "brand", "stc": 100, "d": "Unheimliche Flammen verbrennen den Gegner."},
	"magmasturz": {"n": "Magmasturz", "t": "Glut", "c": "K", "p": 120, "a": 100, "pp": 15, "recoil": 0.33, "st": "brand", "stc": 10, "d": "Stürzt sich glühend auf den Gegner. Rückstoß."},
	"magmastachel": {"n": "Magmastachel", "t": "Glut", "c": "K", "p": 90, "a": 100, "pp": 15, "st": "brand", "stc": 30, "d": "Glühende Stacheln. Verbrennt oft."},
	"feuersteinglut": {"n": "Feuersteinglut", "t": "Glut", "c": "E", "p": 100, "a": 95, "pp": 10, "st": "brand", "stc": 20, "d": "Uraltes Feuer aus Feuerstein."},
	# Flut
	"wasserstrahl": {"n": "Wasserstrahl", "t": "Flut", "c": "E", "p": 40, "a": 100, "pp": 25, "d": "Spritzt Wasser."},
	"blubber": {"n": "Blubber", "t": "Flut", "c": "E", "p": 40, "a": 100, "pp": 30, "foe": {"tempo": -1}, "fc": 10, "d": "Blasen. Können das Tempo senken."},
	"welle": {"n": "Welle", "t": "Flut", "c": "E", "p": 65, "a": 100, "pp": 20, "d": "Eine kräftige Welle."},
	"kaskade": {"n": "Kaskade", "t": "Flut", "c": "K", "p": 80, "a": 100, "pp": 15, "flinch": 20, "d": "Prescht wie ein Wasserfall heran."},
	"flossenhieb": {"n": "Flossenhieb", "t": "Flut", "c": "K", "p": 80, "a": 90, "pp": 10, "crit": 1, "d": "Scharfe Flossen. Trifft leicht kritisch."},
	"flutwelle": {"n": "Flutwelle", "t": "Flut", "c": "E", "p": 90, "a": 100, "pp": 15, "d": "Eine gewaltige Welle."},
	"sturzflut": {"n": "Sturzflut", "t": "Flut", "c": "E", "p": 110, "a": 80, "pp": 5, "d": "Wassermassen mit voller Wucht."},
	"quellbad": {"n": "Quellbad", "t": "Flut", "c": "S", "p": 0, "a": 0, "pp": 10, "heal": 0.5, "d": "Badet in frischem Wasser und heilt die Hälfte der LP."},
	"dammbruch": {"n": "Dammbruch", "t": "Flut", "c": "K", "p": 100, "a": 90, "pp": 10, "flinch": 20, "d": "Ein ganzer Damm bricht über den Gegner herein."},
	# Flora
	"rankenhieb": {"n": "Rankenhieb", "t": "Flora", "c": "K", "p": 45, "a": 100, "pp": 25, "d": "Schlägt mit Ranken zu."},
	"blattwirbel": {"n": "Blattwirbel", "t": "Flora", "c": "E", "p": 55, "a": 95, "pp": 25, "crit": 1, "d": "Scharfe Blätter. Treffen leicht kritisch."},
	"saugwurzel": {"n": "Saugwurzel", "t": "Flora", "c": "E", "p": 40, "a": 100, "pp": 20, "drain": 0.5, "d": "Saugt Kraft ab und heilt sich damit."},
	"wurzelzehrer": {"n": "Wurzelzehrer", "t": "Flora", "c": "E", "p": 75, "a": 100, "pp": 10, "drain": 0.5, "d": "Zehrt kräftig und heilt sich damit."},
	"samenbombe": {"n": "Samenbombe", "t": "Flora", "c": "K", "p": 80, "a": 100, "pp": 15, "d": "Harte Samen prasseln nieder."},
	"sonnenstrahl": {"n": "Sonnenstrahl", "t": "Flora", "c": "E", "p": 90, "a": 100, "pp": 10, "time": "tag", "d": "Ein Strahl aus Sonnenlicht. Bei Tag viel stärker."},
	"schlafpollen": {"n": "Schlafpollen", "t": "Flora", "c": "S", "p": 0, "a": 75, "pp": 15, "st": "schlaf", "stc": 100, "d": "Pollen, die einschläfern."},
	"stachelpollen": {"n": "Stachelpollen", "t": "Flora", "c": "S", "p": 0, "a": 75, "pp": 30, "st": "laehm", "stc": 100, "d": "Pollen, die lähmen."},
	"saugsamen": {"n": "Saugsamen", "t": "Flora", "c": "S", "p": 0, "a": 90, "pp": 10, "seed": true, "d": "Ein Samen keimt im Gegner und zapft jede Runde LP ab."},
	"wachstum": {"n": "Wachstum", "t": "Flora", "c": "S", "p": 0, "a": 0, "pp": 20, "self": {"kraft": 1, "essenz": 1}, "d": "Wächst. Erhöht Kraft und Essenz."},
	"blaettersturm": {"n": "Blättersturm", "t": "Flora", "c": "E", "p": 130, "a": 90, "pp": 5, "self": {"essenz": -2}, "d": "Ein Sturm aus Blättern. Senkt danach die eigene Essenz stark."},
	"urhammer": {"n": "Urhammer", "t": "Flora", "c": "K", "p": 120, "a": 100, "pp": 15, "recoil": 0.33, "d": "Ein Schlag wie ein umstürzender Baum. Rückstoß."},
	"morgensonne": {"n": "Morgensonne", "t": "Flora", "c": "S", "p": 0, "a": 0, "pp": 5, "heal_time": "tag", "d": "Heilt LP – bei Tag viel, nachts wenig."},
	# Blitz
	"funkenschlag": {"n": "Funkenschlag", "t": "Blitz", "c": "E", "p": 40, "a": 100, "pp": 30, "st": "laehm", "stc": 10, "d": "Ein kleiner Schlag. Kann lähmen."},
	"funkensprung": {"n": "Funkensprung", "t": "Blitz", "c": "K", "p": 65, "a": 100, "pp": 20, "st": "laehm", "stc": 30, "d": "Springt geladen an. Lähmt oft."},
	"blitzbiss": {"n": "Blitzbiss", "t": "Blitz", "c": "K", "p": 65, "a": 95, "pp": 15, "st": "laehm", "stc": 10, "flinch": 10, "d": "Geladene Zähne. Kann lähmen."},
	"ladestrahl": {"n": "Ladestrahl", "t": "Blitz", "c": "E", "p": 50, "a": 90, "pp": 10, "self": {"essenz": 1}, "sc": 70, "d": "Erhöht oft die eigene Essenz."},
	"donnerkeil": {"n": "Donnerkeil", "t": "Blitz", "c": "E", "p": 90, "a": 100, "pp": 15, "st": "laehm", "stc": 10, "d": "Ein greller Blitz. Kann lähmen."},
	"gewitter": {"n": "Gewitter", "t": "Blitz", "c": "E", "p": 110, "a": 70, "pp": 10, "st": "laehm", "stc": 30, "d": "Ein ganzes Gewitter. Ungenau."},
	"laehmwelle": {"n": "Lähmwelle", "t": "Blitz", "c": "S", "p": 0, "a": 90, "pp": 20, "st": "laehm", "stc": 100, "d": "Lähmt den Gegner."},
	"blitzangriff": {"n": "Blitzangriff", "t": "Blitz", "c": "K", "p": 120, "a": 100, "pp": 15, "recoil": 0.33, "st": "laehm", "stc": 10, "d": "Ein Ansturm wie ein Blitz. Rückstoß."},
	# Fels
	"steinwurf": {"n": "Steinwurf", "t": "Fels", "c": "K", "p": 50, "a": 90, "pp": 15, "d": "Wirft einen Stein."},
	"felsgrab": {"n": "Felsgrab", "t": "Fels", "c": "K", "p": 60, "a": 95, "pp": 15, "foe": {"tempo": -1}, "d": "Felsen umschließen den Gegner und senken sein Tempo."},
	"meisselhieb": {"n": "Meißelhieb", "t": "Fels", "c": "K", "p": 70, "a": 100, "pp": 15, "crit": 1, "d": "Ein Hieb wie mit dem Steinmeißel. Trifft leicht kritisch."},
	"felswurf": {"n": "Felswurf", "t": "Fels", "c": "K", "p": 75, "a": 90, "pp": 10, "flinch": 30, "d": "Große Felsen. Der Gegner schreckt oft zurück."},
	"geroellwelle": {"n": "Geröllwelle", "t": "Fels", "c": "E", "p": 80, "a": 100, "pp": 10, "d": "Eine Welle aus Geröll und Steinkraft."},
	"steinkante": {"n": "Steinkante", "t": "Fels", "c": "K", "p": 100, "a": 80, "pp": 5, "crit": 1, "d": "Scharfe Steinkanten. Trifft leicht kritisch."},
	"kopfstein": {"n": "Kopfstein", "t": "Fels", "c": "K", "p": 150, "a": 80, "pp": 5, "recoil": 0.5, "d": "Ein harter Kopfstoß. Riesiger Rückstoß."},
	"verhaerten": {"n": "Verhärten", "t": "Fels", "c": "S", "p": 0, "a": 0, "pp": 15, "self": {"haerte": 2}, "d": "Wird hart wie Stein. Härte steigt stark."},
	# Erde
	"schlammwurf": {"n": "Schlammwurf", "t": "Erde", "c": "E", "p": 20, "a": 100, "pp": 10, "foe": {"genau": -1}, "d": "Schlamm ins Gesicht. Senkt die Genauigkeit."},
	"sandwirbel": {"n": "Sandwirbel", "t": "Erde", "c": "S", "p": 0, "a": 100, "pp": 15, "foe": {"genau": -1}, "d": "Wirbelt Sand auf. Senkt die Genauigkeit."},
	"knochenkeule": {"n": "Knochenkeule", "t": "Erde", "c": "K", "p": 65, "a": 85, "pp": 20, "flinch": 10, "d": "Ein Schlag mit einer Knochenkeule wie aus der Steinzeit."},
	"knochenbumerang": {"n": "Knochenbumerang", "t": "Erde", "c": "K", "p": 50, "a": 90, "pp": 10, "hits": [2, 2], "d": "Trifft hin und auf dem Rückweg."},
	"schaufler": {"n": "Schaufler", "t": "Erde", "c": "K", "p": 80, "a": 100, "pp": 10, "d": "Gräbt sich heran und schlägt von unten zu."},
	"erdkraft": {"n": "Erdkraft", "t": "Erde", "c": "E", "p": 90, "a": 100, "pp": 10, "foe": {"wille": -1}, "fc": 10, "d": "Kraft aus der Erde bricht hervor."},
	"erdbeben": {"n": "Erdbeben", "t": "Erde", "c": "K", "p": 100, "a": 100, "pp": 10, "d": "Lässt die Erde beben."},
	# Wind
	"windstoss": {"n": "Windstoß", "t": "Wind", "c": "E", "p": 40, "a": 100, "pp": 35, "d": "Ein kräftiger Windstoß."},
	"fluegelschlag": {"n": "Flügelschlag", "t": "Wind", "c": "K", "p": 60, "a": 100, "pp": 35, "d": "Schlägt mit den Flügeln."},
	"pfeilflug": {"n": "Pfeilflug", "t": "Wind", "c": "K", "p": 60, "a": 0, "pp": 20, "d": "Schießt wie ein Pfeil heran. Trifft immer."},
	"luftschnitt": {"n": "Luftschnitt", "t": "Wind", "c": "E", "p": 75, "a": 95, "pp": 15, "flinch": 30, "d": "Schneidende Luft. Der Gegner schreckt oft zurück."},
	"orkan": {"n": "Orkan", "t": "Wind", "c": "E", "p": 110, "a": 70, "pp": 10, "conf": 30, "d": "Ein Orkan. Kann verwirren."},
	"sturmangriff": {"n": "Sturmangriff", "t": "Wind", "c": "K", "p": 120, "a": 100, "pp": 15, "recoil": 0.33, "d": "Ein Sturzflug ohne Rücksicht. Rückstoß."},
	"federwirbel": {"n": "Federwirbel", "t": "Wind", "c": "S", "p": 0, "a": 100, "pp": 15, "foe": {"kraft": -2}, "d": "Ein Federwirbel. Senkt die Kraft stark."},
	"rueckenwind": {"n": "Rückenwind", "t": "Wind", "c": "S", "p": 0, "a": 0, "pp": 30, "self": {"tempo": 2}, "d": "Erhöht das eigene Tempo stark."},
	"landen": {"n": "Landen", "t": "Wind", "c": "S", "p": 0, "a": 0, "pp": 10, "heal": 0.5, "d": "Landet und ruht sich aus. Heilt die Hälfte der LP."},
	# Frost
	"pulverschnee": {"n": "Pulverschnee", "t": "Frost", "c": "E", "p": 40, "a": 100, "pp": 25, "st": "frost", "stc": 10, "d": "Eisiger Schnee. Kann einfrieren."},
	"eissplitter": {"n": "Eissplitter", "t": "Frost", "c": "K", "p": 40, "a": 100, "pp": 30, "prio": 1, "d": "Schnelle Eissplitter. Treffen fast immer zuerst."},
	"frostbiss": {"n": "Frostbiss", "t": "Frost", "c": "K", "p": 65, "a": 95, "pp": 15, "st": "frost", "stc": 10, "flinch": 10, "d": "Eiskalte Zähne. Kann einfrieren."},
	"eiszapfen": {"n": "Eiszapfen", "t": "Frost", "c": "K", "p": 25, "a": 100, "pp": 30, "hits": [2, 5], "d": "Zwei bis fünf Eiszapfen."},
	"eisstrahl": {"n": "Eisstrahl", "t": "Frost", "c": "E", "p": 90, "a": 100, "pp": 10, "st": "frost", "stc": 10, "d": "Ein eisiger Strahl. Kann einfrieren."},
	"schneesturm": {"n": "Schneesturm", "t": "Frost", "c": "E", "p": 110, "a": 70, "pp": 5, "st": "frost", "stc": 10, "d": "Ein heftiger Schneesturm. Ungenau."},
	"eishammer": {"n": "Eishammer", "t": "Frost", "c": "K", "p": 100, "a": 90, "pp": 10, "self": {"tempo": -1}, "d": "Ein Schlag wie ein Gletscher. Senkt das eigene Tempo."},
	"raureif": {"n": "Raureif", "t": "Frost", "c": "S", "p": 0, "a": 95, "pp": 20, "foe": {"tempo": -2}, "d": "Überzieht den Gegner mit Reif. Senkt sein Tempo stark."},
	# Faust
	"handkante": {"n": "Handkante", "t": "Faust", "c": "K", "p": 50, "a": 100, "pp": 25, "crit": 1, "d": "Trifft leicht kritisch."},
	"fusstritt": {"n": "Fußtritt", "t": "Faust", "c": "K", "p": 60, "a": 95, "pp": 25, "d": "Ein kräftiger Tritt."},
	"zehrschlag": {"n": "Zehrschlag", "t": "Faust", "c": "K", "p": 75, "a": 100, "pp": 10, "drain": 0.5, "d": "Ein Schlag, der Kraft zurückholt."},
	"aurafaust": {"n": "Aurafaust", "t": "Faust", "c": "E", "p": 80, "a": 0, "pp": 20, "d": "Eine Faust aus Lebenskraft. Trifft immer."},
	"hammerfaust": {"n": "Hammerfaust", "t": "Faust", "c": "K", "p": 100, "a": 90, "pp": 10, "self": {"tempo": -1}, "d": "Ein schwerer Schlag. Senkt das eigene Tempo."},
	"kreuzhieb": {"n": "Kreuzhieb", "t": "Faust", "c": "K", "p": 100, "a": 80, "pp": 5, "crit": 1, "d": "Zwei Hiebe über Kreuz. Trifft leicht kritisch."},
	"nahkampf": {"n": "Nahkampf", "t": "Faust", "c": "K", "p": 120, "a": 100, "pp": 5, "self": {"haerte": -1, "wille": -1}, "d": "Alles im Nahkampf. Senkt danach Härte und Willen."},
	"kraftschub": {"n": "Kraftschub", "t": "Faust", "c": "S", "p": 0, "a": 0, "pp": 20, "self": {"kraft": 1, "haerte": 1}, "d": "Spannt die Muskeln. Kraft und Härte steigen."},
	# Gift
	"giftstachel": {"n": "Giftstachel", "t": "Gift", "c": "K", "p": 15, "a": 100, "pp": 35, "st": "gift", "stc": 30, "d": "Ein Stachel. Vergiftet oft."},
	"saeure": {"n": "Säure", "t": "Gift", "c": "E", "p": 40, "a": 100, "pp": 30, "foe": {"wille": -1}, "fc": 10, "d": "Ätzende Säure. Kann den Willen senken."},
	"giftzahn": {"n": "Giftzahn", "t": "Gift", "c": "K", "p": 50, "a": 100, "pp": 15, "st": "gift", "stc": 50, "d": "Giftige Zähne. Vergiftet häufig."},
	"giftschlag": {"n": "Giftschlag", "t": "Gift", "c": "K", "p": 80, "a": 100, "pp": 20, "st": "gift", "stc": 30, "d": "Ein giftiger Stich. Vergiftet oft."},
	"schlammbombe": {"n": "Schlammbombe", "t": "Gift", "c": "E", "p": 90, "a": 100, "pp": 10, "st": "gift", "stc": 30, "d": "Giftiger Schlamm. Vergiftet oft."},
	"giftflut": {"n": "Giftflut", "t": "Gift", "c": "E", "p": 120, "a": 80, "pp": 5, "st": "gift", "stc": 30, "d": "Eine Flut aus Gift. Ungenau."},
	"toxin": {"n": "Toxin", "t": "Gift", "c": "S", "p": 0, "a": 90, "pp": 10, "st": "gift", "stc": 100, "d": "Vergiftet den Gegner."},
	# Käfer
	"kaeferbiss": {"n": "Käferbiss", "t": "Käfer", "c": "K", "p": 60, "a": 100, "pp": 20, "d": "Ein kräftiger Biss mit Kieferzangen."},
	"fadenschuss": {"n": "Fadenschuss", "t": "Käfer", "c": "S", "p": 0, "a": 95, "pp": 40, "foe": {"tempo": -2}, "d": "Klebrige Fäden. Senken das Tempo stark."},
	"stachelhagel": {"n": "Stachelhagel", "t": "Käfer", "c": "K", "p": 25, "a": 95, "pp": 20, "hits": [2, 5], "d": "Zwei bis fünf Stacheln."},
	"silberstaub": {"n": "Silberstaub", "t": "Käfer", "c": "E", "p": 60, "a": 100, "pp": 5, "self": {"kraft": 1, "haerte": 1, "essenz": 1, "wille": 1, "tempo": 1}, "sc": 10, "d": "Schimmernder Staub. Kann alle eigenen Werte erhöhen."},
	"scherenschnitt": {"n": "Scherenschnitt", "t": "Käfer", "c": "K", "p": 80, "a": 100, "pp": 15, "d": "Scharfe Scheren schneiden zu."},
	"surren": {"n": "Surren", "t": "Käfer", "c": "E", "p": 90, "a": 100, "pp": 10, "foe": {"wille": -1}, "fc": 10, "d": "Ein betäubendes Surren."},
	"geweihstoss": {"n": "Geweihstoß", "t": "Käfer", "c": "K", "p": 120, "a": 85, "pp": 10, "d": "Ein Stoß mit dem mächtigen Geweih."},
	"glimmerstaub": {"n": "Glimmerstaub", "t": "Käfer", "c": "S", "p": 0, "a": 100, "pp": 20, "foe": {"genau": -1}, "d": "Leuchtender Staub blendet. Senkt die Genauigkeit."},
	# Geist
	"schattenstoss": {"n": "Schattenstoß", "t": "Geist", "c": "K", "p": 40, "a": 100, "pp": 30, "prio": 1, "d": "Schlägt aus dem Schatten zu. Trifft fast immer zuerst."},
	"nachtschatten": {"n": "Nachtschatten", "t": "Geist", "c": "E", "p": 1, "a": 100, "pp": 15, "fixed": "level", "d": "Richtet Schaden in Höhe der eigenen Stufe an."},
	"schattenkugel": {"n": "Schattenkugel", "t": "Geist", "c": "E", "p": 80, "a": 100, "pp": 15, "foe": {"wille": -1}, "fc": 20, "d": "Eine Kugel aus Schatten. Kann den Willen senken."},
	"schattenklaue": {"n": "Schattenklaue", "t": "Geist", "c": "K", "p": 70, "a": 100, "pp": 15, "crit": 1, "d": "Eine Klaue aus Schatten. Trifft leicht kritisch."},
	"irrblick": {"n": "Irrblick", "t": "Geist", "c": "S", "p": 0, "a": 100, "pp": 10, "conf": 100, "d": "Ein unheimlicher Blick verwirrt den Gegner."},
	"mondklinge": {"n": "Mondklinge", "t": "Geist", "c": "K", "p": 75, "a": 100, "pp": 15, "time": "nacht", "d": "Eine Klinge aus Mondlicht. Nachts viel stärker."},
	"seelenraub": {"n": "Seelenraub", "t": "Geist", "c": "E", "p": 70, "a": 100, "pp": 10, "drain": 0.5, "d": "Raubt Lebenskraft und heilt sich damit."},
	# Kristall
	"glitzern": {"n": "Glitzern", "t": "Kristall", "c": "E", "p": 40, "a": 100, "pp": 25, "conf": 10, "d": "Grelles Glitzern. Kann verwirren."},
	"prismastrahl": {"n": "Prismastrahl", "t": "Kristall", "c": "E", "p": 65, "a": 100, "pp": 20, "conf": 10, "d": "Gebrochenes Licht. Kann verwirren."},
	"kristallklinge": {"n": "Kristallklinge", "t": "Kristall", "c": "K", "p": 70, "a": 100, "pp": 15, "crit": 1, "d": "Eine Klinge aus Kristall. Trifft leicht kritisch."},
	"kristallwelle": {"n": "Kristallwelle", "t": "Kristall", "c": "E", "p": 90, "a": 100, "pp": 10, "foe": {"wille": -1}, "fc": 10, "d": "Eine schwingende Welle aus Kristallkraft."},
	"kristallpanzer": {"n": "Kristallpanzer", "t": "Kristall", "c": "S", "p": 0, "a": 0, "pp": 20, "self": {"haerte": 1, "wille": 1}, "d": "Ein Panzer aus Kristall. Härte und Wille steigen."},
	"hypnoblick": {"n": "Hypnoblick", "t": "Kristall", "c": "S", "p": 0, "a": 60, "pp": 20, "st": "schlaf", "stc": 100, "d": "Ein funkelnder Blick schläfert ein."},
	"mondlicht": {"n": "Mondlicht", "t": "Kristall", "c": "S", "p": 0, "a": 0, "pp": 5, "heal_time": "nacht", "d": "Heilt LP – nachts viel, bei Tag wenig."},
	"diamanthagel": {"n": "Diamanthagel", "t": "Kristall", "c": "K", "p": 100, "a": 95, "pp": 5, "self": {"haerte": 1}, "sc": 50, "d": "Harte Kristalle. Erhöhen oft die eigene Härte."},
	"sternenglanz": {"n": "Sternenglanz", "t": "Kristall", "c": "E", "p": 110, "a": 85, "pp": 5, "d": "Das Licht ferner Sterne."},
	# Urzeit
	"urbiss": {"n": "Urbiss", "t": "Urzeit", "c": "K", "p": 60, "a": 100, "pp": 20, "d": "Ein Biss mit uralter Kraft."},
	"urwelle": {"n": "Urwelle", "t": "Urzeit", "c": "E", "p": 60, "a": 100, "pp": 20, "d": "Eine Welle aus uralter Kraft."},
	"urkraft": {"n": "Urkraft", "t": "Urzeit", "c": "E", "p": 60, "a": 100, "pp": 5, "self": {"kraft": 1, "haerte": 1, "essenz": 1, "wille": 1, "tempo": 1}, "sc": 10, "d": "Uralte Kraft. Kann alle eigenen Werte erhöhen."},
	"uralter_ruf": {"n": "Uralter Ruf", "t": "Urzeit", "c": "S", "p": 0, "a": 0, "pp": 20, "self": {"kraft": 1, "tempo": 1}, "d": "Ein Ruf aus der Urzeit. Kraft und Tempo steigen."},
	"hoehlengebruell": {"n": "Höhlengebrüll", "t": "Urzeit", "c": "S", "p": 0, "a": 100, "pp": 15, "foe": {"kraft": -1, "essenz": -1}, "d": "Ein Brüllen aus der Tiefe. Senkt Kraft und Essenz."},
	"urzorn": {"n": "Urzorn", "t": "Urzeit", "c": "K", "p": 120, "a": 100, "pp": 10, "self": {"haerte": -1}, "d": "Uralter Zorn. Senkt danach die eigene Härte."},
	"mammutstoss": {"n": "Mammutstoß", "t": "Urzeit", "c": "K", "p": 90, "a": 100, "pp": 10, "flinch": 30, "d": "Ein Stoß mit gewaltigen Stoßzähnen."},
	"flintschlag": {"n": "Flintschlag", "t": "Urzeit", "c": "K", "p": 90, "a": 100, "pp": 10, "crit": 1, "d": "Scharf wie eine Feuersteinklinge. Trifft leicht kritisch."},
	"saebelbiss": {"n": "Säbelbiss", "t": "Urzeit", "c": "K", "p": 85, "a": 95, "pp": 10, "crit": 1, "d": "Lange Säbelzähne. Treffen leicht kritisch."},
	"zeitenwende": {"n": "Zeitenwende", "t": "Urzeit", "c": "E", "p": 130, "a": 90, "pp": 5, "self": {"essenz": -1}, "d": "Die Kraft von zwölftausend Jahren."},
}


static func get_move(id: String) -> Dictionary:
	return MOVES.get(id, MOVES["rempler"])


static func move_name(id: String) -> String:
	return String(get_move(id)["n"])
