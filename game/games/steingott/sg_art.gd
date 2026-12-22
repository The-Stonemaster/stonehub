class_name SGArt
extends RefCounted
## Pixelgrafik von Steingott, komplett im Code: Einheiten, Fahrzeuge, Gebäude und Wahrzeichen als
## Textbilder (ein Zeichen je Pixel), Schiffsrümpfe und Luftschiffe aus Formen erzeugt.
## Beim Backen bekommt jedes Bild einen dunklen Umriss und Licht von oben links (helle Kante oben/links,
## Schatten unten/rechts). Bestimmte Zeichen gibt es nur in einem von zwei Animationsbildern: Beine,
## Flügel, Propeller, Kettenglieder, Flammen, Tentakel, Fahnen – so entstehen aus einem Textbild zwei
## Bilder, die sich abwechseln.
## Je Volk wird ein Atlas in dessen Farbe gebacken (F = Volksfarbe, f = dunkel, L = hell).
## Fahrzeuge, Schiffe, Flieger und Seetiere schauen nach rechts und werden gedreht; Figuren, Läufer und
## Gebäude stehen aufrecht und werden nur gespiegelt.

const OUTLINE := Color8(16, 14, 20)
const ATLAS_W := 1024

const PAL := {
	"w": Color8(240, 240, 236), "g": Color8(150, 154, 160), "d": Color8(78, 80, 88), "s": Color8(196, 202, 210),
	"x": Color8(28, 28, 32), "b": Color8(222, 178, 70), "B": Color8(150, 104, 40), "c": Color8(184, 98, 58),
	"r": Color8(214, 58, 50), "R": Color8(132, 30, 40), "o": Color8(252, 146, 40), "y": Color8(252, 224, 90),
	"G": Color8(38, 100, 44), "h": Color8(98, 178, 66), "n": Color8(128, 84, 44), "N": Color8(82, 52, 28),
	"u": Color8(62, 122, 222), "U": Color8(160, 218, 252), "p": Color8(242, 150, 204), "v": Color8(150, 88, 204),
	"m": Color8(142, 136, 130), "M": Color8(92, 88, 86), "l": Color8(255, 108, 28), "e": Color8(108, 132, 156),
	"E": Color8(58, 76, 100), "q": Color8(234, 194, 152), "t": Color8(66, 170, 158), "z": Color8(255, 248, 210),
}

## Zeichen, die nur in einem Animationsbild sichtbar sind: Zeichen → [Bild 0, Bild 1] ("." = leer)
const FRAME_CH := {
	"P": ["s", "x"], "Q": ["x", "s"],      # Kettenglieder, die laufen
	"j": ["d", "."], "k": [".", "d"],      # Beine (dunkel)
	"W": ["F", "."], "V": [".", "F"],      # Flügel, Schwanz, Körperbogen in Volksfarbe
	"Y": ["f", "."], "Z": [".", "f"],
	"A": ["o", "y"], "O": ["y", "o"],      # Flammen flackern
	"C": ["s", "."], "D": [".", "s"],      # Propellerblatt
	"H": ["v", "."], "X": [".", "v"],      # Nesselfäden
	"a": ["r", "."], "i": [".", "r"],      # Tentakel
	"J": ["N", "."], "I": [".", "N"],      # Wurzelbeine
	"1": ["B", "."], "2": [".", "B"],      # Greifenflügel
	"3": ["h", "."], "4": [".", "h"],      # Drachenflügel hell
	"5": ["G", "."], "6": [".", "G"],      # Drachenflügel dunkel
	"7": ["U", "w"], "8": ["w", "U"],      # Licht blinkt
}

## Name → [Zeichenraster (Array[String]), drehen?]
static var SPR := {}
static var _ready := false
static var _frames := {}          ## Name → [Bild 0, Bild 1] als Zeichenraster mit Umriss
static var _baked := {}

## Schornsteine je Gebäude/Einheit (Pixel im Bild, oben links = 0,0) für den Rauch in der Darstellung
const SMOKE := {
	"fabrik_0": [Vector2(6, 0), Vector2(8, 2)], "fabrik_1": [Vector2(2, 0), Vector2(8, 0)],
	"haus_1": [Vector2(6, 0)], "fabrik_3": [Vector2(7, 0)], "wunder_1": [Vector2(3, 0), Vector2(14, 0)],
	"dampflaeufer": [Vector2(2, 0)], "panzerlaeufer": [Vector2(4, 0), Vector2(7, 0)],
}

const ART := {
	# ================================ Stählerne Union =================================================
	"panzer": [true, [
		"QPQPQPQPQPQP....",
		"xxxxxxxxxxxx....",
		"fFFFFFFFFFFFf...",
		"fFFFLLLLLFFFf...",
		"fFFLLFFFFLddddds",
		"fFFLLFFFFLddddds",
		"fFFFLLLLLFFFf...",
		"fFFFFFFFFFFFf...",
		"xxxxxxxxxxxx....",
		"PQPQPQPQPQPQ...."]],
	"artillerie": [true, [
		"..xxx..........",
		".xMMMx.........",
		"fFFFFFf........",
		"fFLLFFFFddddddd",
		"fFLLFFFFddddddd",
		"fFFFFFf........",
		".xMMMx.........",
		"..xxx.........."]],
	"jaeger": [true, [
		"......FL.....",
		"......FL.....",
		"......FL....C",
		".f....FL....C",
		".ff..FFLL...C",
		"fFFFFFFFFFUxs",
		".ff..FFff...C",
		".f....Ff....C",
		"......Ff....C",
		"......Ff.....",
		"......Ff....."]],
	"kampfjet": [true, [
		"......F.........",
		"......FF........",
		"......FFL.......",
		".F....FFLL......",
		".FF..FFFFLL.....",
		"AFFFFFFFFFFFFUww",
		"OFF..FFFFff.....",
		".F....FFff......",
		"......FFf.......",
		"......FF........",
		"......F........."]],
	"uboot": [true, [
		"...EEEEEEEEEEE...",
		"..EEEEEEFFEEEEEE.",
		"CEEEEEEEFFLEEEEEe",
		"..EEEEEEEEEEEEEE.",
		"...EEEEEEEEEEE..."]],
	# ================================ Messing-Dominion ================================================
	"dampflaeufer": [false, [
		"..x.........",
		"..x.........",
		".bbbb.......",
		"bBBBBb......",
		"bBFFBbdddd..",
		"bBFLBbdddds.",
		"bBFFBb......",
		"bBBBBb......",
		".cbbc.......",
		".d..d.......",
		"jk..kj......",
		"jk..kj......",
		"jk..kj......",
		"jdkkdj......"]],
	"panzerlaeufer": [false, [
		"....x..x........",
		"....x..x........",
		"...bbbbbbb......",
		"..bBBBBBBBb.....",
		".bBBFFFFBBBb....",
		".bBFFLLFFBBbdddd",
		".bBFLyyLFBBbdddd",
		".bBFFLLFFBBb....",
		".bBBFFFFBBBb....",
		"..bBBBBBBBb.....",
		"...cbbbbbc......",
		"...d.....d......",
		"..jk.....kj.....",
		"..jk.....kj.....",
		"..jk.....kj.....",
		".jdk.....kdj...."]],
	"panzerzug": [true, [
		"xxxxxxxxxxxxxx..",
		"MFFFFFMbbbbbbbM.",
		"MFddFFMbBBBBBbbo",
		"MFddFFMbBxxBBbby",
		"MFFFFFMbbbbbbbM.",
		"xxxxxxxxxxxxxx.."]],
	"panzerwagen": [true, [
		"xxxxxxxxxxx",
		"MFFFFFFFFFM",
		"MFFddddFFFM",
		"MFFddddFFFM",
		"MFFFFFFFFFM",
		"xxxxxxxxxxx"]],
	# ================================ Thron der Tiefe =================================================
	"rochen": [true, [
		".....WW.....",
		"....WWFW....",
		"...WWFFW....",
		"..VVFFFFV...",
		"xxeFFLLFFew.",
		"..VVFFFFV...",
		"...WWFFW....",
		"....WWFW....",
		".....WW....."]],
	"panzerhai": [true, [
		"........E.........",
		".......EEE........",
		"Y....eeFFFFFee....",
		"YY.eeFFsFsFFFeee..",
		"fFeeeFFFFFFFFeeeew",
		"ZZ.eeFFsFsFFFeee..",
		"Z....eeFFFFFee....",
		".......EEE........",
		"........E........."]],
	"qualle": [false, [
		"..ppp.......",
		".pUUpp......",
		".pFFpp..pp..",
		"..vHvX.pUpp.",
		"..HvXv.pFpp.",
		"..v.v...vXvH",
		".X..H...Xv.v",
		".........H.X"]],
	"kraken": [true, [
		"..........RRR.......",
		"........RRFFFRR.....",
		".......RFFFLLFFR....",
		"a.i...RFFFLLLFFFR...",
		".a.i.RRFFFFLLFFFFR..",
		"i.aiaiRFFFFFFFFFwR..",
		"aiaiaiRFFFFFFFFFFRR.",
		"i.aiaiRFFFFFFFFFwR..",
		".a.i.RRFFFFFFFFFFR..",
		"a.i...RFFFFFFFFFR...",
		".......RFFFFFFFR....",
		"........RRFFFRR.....",
		"..........RRR......."]],
	"seeschlange": [true, [
		"..WW......VV......ff....",
		".WFFW....VFFV....fFFFf..",
		"WFFFFW..VFFFFV..fFFLFFw.",
		"FFLFFFFFFFFLFFFFFFFFFFFx",
		"VFFFFV..WFFFFW..fFFFFFw.",
		".VFFV....WFFW....fFFFf..",
		"..VV......WW......ff...."]],
	"leviathan": [true, [
		"............ffffffff............",
		".........ffFFFFFFFFFFff.........",
		"Y......ffFFsFFFsFFFsFFFff.......",
		"YY...ffFFFFFFFFFFFFFFFFFFff.....",
		"YYf.fFFFFLLLLLLLLLLLFFFFFFFf....",
		".fFFFFFFLLLLLLLLLLLLLLFFFFFFFf..",
		"..fFFFFFLLLLLLLLLLLLLLFFFFFF7Fw.",
		".fFFFFFFFFFFFFFFFFFFFFFFFFFFFf..",
		"ZZf.fFFFFFFFFFFFFFFFFFFFFFFFf...",
		"ZZ...ffFFFFFFFFFFFFFFFFFFff.....",
		"Z......ffFFsFFFsFFFsFFFff.......",
		".........ffFFFFFFFFFFff.........",
		"............ffffffff............"]],
	"wal": [true, [
		"Y.......EEEEEE......",
		"YY...EEEEnnnnEEEE...",
		"fEEEEEEenFFnneEEEE..",
		"EEEEEEEEnFFnnEEEEEEw",
		"fEEEEEEenFFnneEEEE..",
		"ZZ...EEEEnnnnEEEE...",
		"Z.......EEEEEE......"]],
	# ================================ Bergkönige ======================================================
	"golem": [false, [
		"...MMMM.....",
		"..MmmmmM....",
		"..MmlmlM....",
		".MMMmmMMM...",
		"MmmFFFFmmM..",
		"MmFFlFFFmMm.",
		"MmFFFFFFmMmm",
		"MmmFFFFmmM..",
		".MMmmmmMM...",
		"..MM..MM....",
		".jMk..kMj...",
		".jMk..kMj...",
		"jjMk..kMjj.."]],
	"lavakatapult": [true, [
		"..xx......xx...",
		".xMMx....xMMx..",
		"mmmmmmmmmmmmm..",
		"mFFFFFFFFFFFm..",
		"mFMMMMMMMNNNNlo",
		"mFMMMMMMMNNNNoA",
		"mFFFFFFFFFFFm..",
		"mmmmmmmmmmmmm..",
		".xMMx....xMMx..",
		"..xx......xx..."]],
	"bohrwurm": [true, [
		"..nn..nn..nn.......",
		".nNNnnNNnnNNn.ss...",
		"nNFFNNFFNNFFNNPQP..",
		"NFFLFFFLFFFLFFNQPQx",
		"NFFFFFFFFFFFFFNPQPx",
		"nNFFNNFFNNFFNNQPQ..",
		".nNNnnNNnnNNn.ss...",
		"..nn..nn..nn......."]],
	"titan": [false, [
		"......MMMM........",
		".....MmmmmM.......",
		".....MmlmlM.......",
		".....MMmmMM.......",
		"..MMMMmmmmMMMM....",
		".MmmmmFFFFmmmmM...",
		"MmmMmFFlFFFmMmmM..",
		"MmMMmFFllFFmMMmM..",
		"MmM.mFFFlFFm.MmM..",
		"MmM.mFFFFFFm.MmM..",
		"MlM.mmFFFFmm.MlM..",
		"MMM..mmmmmm..MMM..",
		".....MM..MM.......",
		"....jMk..kMj......",
		"....jMk..kMj......",
		"....jMk..kMj......",
		"...jjMk..kMjj....."]],
	"steinfloss": [true, [
		"nNnNnNnNnNn..",
		"NnnnnnnnnnnN.",
		"nnmmmnnFFnnn.",
		"NnmmmmnnnnnnN",
		"nnmmmnnFFnnn.",
		"NnnnnnnnnnnN.",
		"nNnNnNnNnNn.."]],
	# ================================ Ewiger Hain =====================================================
	"wurzelriese": [false, [
		"....hhhh......",
		"..hhhGhhhh....",
		".hhGhhhhGhh...",
		"hhhhhhGhhhhh..",
		"hGhhhhhhhGhh..",
		".hhhGhhhhhh...",
		"..hhhnnhhh....",
		"....nNnn......",
		"...nnyNyn.....",
		"..nnFFFFnn....",
		".n.nNNNn.n....",
		"n..nNNNn..n...",
		"...nN.Nn......",
		"..JnI.InJ.....",
		"..JnI.InJ.....",
		".JJnI.InJJ...."]],
	"rankenkoloss": [false, [
		"....hh..hh......",
		"..hhGhhhhGhh....",
		".hhGGhFFhGGhh...",
		".hGhhhFFhhhGh...",
		"..hhGhhhhGhh....",
		"h...nnnnnn...h..",
		".h.nnGnnGnn.h...",
		"..hnnnnnnnnh....",
		"...nnGyyGnn.....",
		"...nnnnnnnn.....",
		"...nnJ..Inn.....",
		"..JnnI..JnnI....",
		".JJn......nJJ..."]],
	"greifenreiter": [true, [
		".....11........",
		"....111........",
		"...1112........",
		"..22.bbb.......",
		".BBbbFFbbbqy...",
		"BBbbbFLbbbbqyy.",
		".BBbbFFbbbqy...",
		"..22.bbb.......",
		"...1112........",
		"....111........",
		".....11........"]],
	# ================================ Fahrzeuge =======================================================
	"zug_0": [true, [
		"xxxxxxxxxx..",
		"FFFFFFFFFFw.",
		"FUFFLLLFFFUw",
		"FUFFLLLFFFUw",
		"FFFFFFFFFFw.",
		"xxxxxxxxxx.."]],
	"wagen_0": [true, [
		"xxxxxxxxxxx",
		"rrrr.uuuuu.",
		"rRrr.uUuuu.",
		"rRrr.uUuuu.",
		"rrrr.uuuuu.",
		"xxxxxxxxxxx"]],
	"zug_1": [true, [
		"xxxxxxxxxxxx..",
		"nnnnxxbbbbbbx.",
		"nFFnxxBxBBBBbo",
		"nFFnxxBxBBBBby",
		"nnnnxxbbbbbbx.",
		"xxxxxxxxxxxx.."]],
	"wagen_1": [true, [
		"xxxxxxxxxx",
		"cbbbbbbbbc",
		"cFyFFyFFyc",
		"cFyFFyFFyc",
		"cbbbbbbbbc",
		"xxxxxxxxxx"]],
	"zug_3": [true, [
		"xxxxxxxxxx..",
		"MMMMMMMMMM..",
		"MmmFFFFmmMly",
		"MmmFFFFmmMly",
		"MMMMMMMMMM..",
		"xxxxxxxxxx.."]],
	"wagen_3": [true, [
		"xxxxxxxxx",
		"MmmmmmmmM",
		"MylyMylyM",
		"MlyyMlyyM",
		"MmmmmmmmM",
		"xxxxxxxxx"]],
	"zug_4": [true, [
		"...n.n.......",
		"....nn..JnI..",
		"..hhhhhnnnnq.",
		"..hFFhhnnnnqx",
		"..hhhhhnnnnq.",
		"....nn..InJ..",
		"...n.n......."]],
	"wagen_4": [true, [
		".nnnnnnnn.",
		"nhhGhhGhhn",
		"nhGhFhhGhn",
		"nhhGhhGhhn",
		".nnnnnnnn."]],
	"flugzeug_0": [true, [
		"......ww.......",
		"......ww.......",
		"......ww..C....",
		"f.....wwssC....",
		"fw....wwssD....",
		"fwwwwwwwwwwwwUw",
		"fwwwwwFFwwwwwUw",
		"fw....wwssD....",
		"f.....wwssC....",
		"......ww..C....",
		"......ww.......",
		"......ww......."]],
	"greif_4": [true, [
		"...11......",
		"..1112.....",
		"..22bbb....",
		"BBbbFbbbqy.",
		"..22bbb....",
		"..1112.....",
		"...11......"]],
	# ================================ Gebäude (von vorne) =============================================
	# Stählerne Union: Häuser mit Dach in Volksfarbe, Hochhäuser aus Glas, Fabriken mit Schloten
	"haus_0": [false, [
		"...FF...",
		"..FFFF..",
		".FFFFFF.",
		"FFFFFFFF",
		".wwwwww.",
		".wUwwUw.",
		".wwwwww.",
		".wwnnww."]],
	"turm_0": [false, [
		"...x...",
		"...x...",
		"..sss..",
		".sUsUs.",
		".s7s8s.",
		".sssss.",
		".sUsUs.",
		".s8s7s.",
		".sssss.",
		".sUsUs.",
		".sUsUs.",
		".sssss.",
		".sFFFs.",
		"sssnsss"]],
	"fabrik_0": [false, [
		"......x...",
		"......d...",
		"......d.x.",
		"FFF...d.d.",
		"FFFFFFdgdg",
		"gggggggggg",
		"gUgUgUgUgg",
		"gggggggggg",
		"ggnnggggUg",
		"gggggggggg"]],
	"wunder_0": [false, [
		".....x.....",
		".....x.....",
		".....7.....",
		"....sws....",
		"....sUs....",
		"....sws....",
		"...ssUss...",
		"...sUsUs...",
		"...ssUss...",
		"...FFFFF...",
		"...sUsUs...",
		"...ssUss...",
		"..ssUsUss..",
		"..sUsUsUs..",
		"..ssUsUss..",
		"..FFFFFFF..",
		"..sUsUsUs..",
		".ssUsUsUss.",
		".sUsUsUsUs.",
		".ssUsUsUss.",
		".FFFFFFFFF.",
		"sssUsUsUsss",
		"sUsssnsssUs",
		"sssssnsssss"]],
	# Messing-Dominion: Ziegel, Messingdächer, Uhrtürme, Schlote, Zahnräder
	"haus_1": [false, [
		"......x..",
		"..bbbbx..",
		".bBBBBBb.",
		"bBBBBBBBb",
		".cccccccc",
		".cUcccUcc",
		".cccnnccc",
		".cccnnccc"]],
	"turm_1": [false, [
		"...y...",
		"..bBb..",
		".bBBBb.",
		"bBBBBBb",
		".ccccc.",
		".cwwwc.",
		".cwxwc.",
		".cwwwc.",
		".ccccc.",
		".cUcUc.",
		".ccccc.",
		".cUcUc.",
		".ccccc.",
		"cccnccc"]],
	"fabrik_1": [false, [
		"..x.....x..",
		"..c.....c..",
		"..c..b..c..",
		"..c.bBb.c..",
		"cccbByBbccc",
		"cbcbBBBbcbc",
		"ccccbbbcccc",
		"cUcUcccUcUc",
		"ccccccccccc",
		"ccnnccccUcc",
		"ccccccccccc"]],
	"wunder_1": [false, [
		"...x..........x..",
		"...c...bbb....c..",
		"...c.bbBBBbb..c..",
		"...cbBBbbbBBb.c..",
		"...bBBbyyybBBbc..",
		"..bBBbyBBByBBb...",
		"..bBbyBxxxByBb...",
		"..bBbyBxyxByBb...",
		"..bBbyBxxxByBb...",
		"..bBBbyBBByBBb...",
		"...bBBbyyybBBb...",
		"cccbbBBbbbBBbbccc",
		"cUccbbBBBBBbbccUc",
		"cccccbbbbbbbccccc",
		"cUcUcFFFFFFFcUcUc",
		"ccccccccccccccccc",
		"cUcUccccnccccUcUc",
		"ccccccccnnccccccc"]],
	# Thron der Tiefe: Kuppeln, Muscheltürme, Perlen
	"haus_2": [false, [
		"...UU...",
		".UUzUUU.",
		"UUzUUUUU",
		"UUUUUUUU",
		"FFFFFFFF",
		".ffffff."]],
	"turm_2": [false, [
		"...p...",
		"...pp..",
		"..ppp..",
		"..pUpp.",
		".ppppp.",
		".pUppp.",
		"pppppp.",
		"pUppppp",
		"ppppppp",
		"FFFFFFF",
		".fffff."]],
	"fabrik_2": [false, [
		"..t....t..",
		".tUt..tUt.",
		"tUUUttUUUt",
		"tUzUttUzUt",
		"tttttttttt",
		"FFFFFFFFFF",
		".ffffffff."]],
	"wunder_2": [false, [
		".......UUUUUU.......",
		".....UUUzzUUUUU.....",
		"....UUzzzUUUUUUU....",
		"...UUzzUUUUUUUUUU...",
		"..UUUzUUUUUUUUUUUU..",
		"..UUUUUUUzzUUUUUUU..",
		".UUUUUUUzwwzUUUUUUU.",
		".UUUUUUUzwwzUUUUUUU.",
		"UUUUUUUUUzzUUUUUUUUU",
		"UUUUUUUUUUUUUUUUUUUU",
		"FFpFFFpFFFFFFpFFFpFF",
		"ffpffffpfffffpffffpf",
		".ffffffffffffffffff."]],
	# Bergkönige: Steinhütten, Wehrtürme mit Lavafenstern, Schmieden, der Thronberg
	"haus_3": [false, [
		"..MmmM..",
		".MmmmmM.",
		"MmmmmmmM",
		"MmFFFmmM",
		"MmmmmmmM",
		"MmmllmmM",
		"MMMllMMM"]],
	"turm_3": [false, [
		"m.m.m.m.",
		"mmmmmmmm",
		".MmmmmM.",
		".MmFFmM.",
		".MmmmmM.",
		".MmlmmM.",
		".MmmmmM.",
		".MmmmlM.",
		".MmmmmM.",
		".MmlmmM.",
		".MmmmmM.",
		"MMmmmmMM",
		"MmmllmmM",
		"MMMllMMM"]],
	"fabrik_3": [false, [
		".......x..",
		".......M..",
		"..MMMM.M..",
		".MmmmmMMm.",
		"MmmmmmmmmM",
		"MmFFmmmmmM",
		"MmmmmlllmM",
		"MmmmmlollM",
		"MMMMMMMMMM"]],
	"wunder_3": [false, [
		"........MM..........",
		".......MmmM.........",
		"......MmmmmM...M....",
		".....MmmmmmmM.MmM...",
		"....MmmmFmmmmMmmmM..",
		"...MmmmFFFmmmmmmmmM.",
		"..MmmmmmFmmmmmmmmmmM",
		"..MmmmyyyyymmmmmmmmM",
		".MmmmyMMMMMymmmmmmmM",
		".MmmmyMxxxMymmmmmmmM",
		"MmmmmyMxxxMymmlmmmmM",
		"MmmmmyMxxxMymmmmmmmM",
		"MmlmmyMxxxMymmmmmlmM",
		"MmmmmyMxxxMymmmmmmmM",
		"MmmmmmmlllmmmmmmmmmM",
		"MMMMMMMlllMMMMMMMMMM"]],
	# Ewiger Hain: Baumhäuser, Riesenbäume, Leuchtpilze, der Weltenbaum
	"haus_4": [false, [
		"..hhhhh..",
		".hhGhhhh.",
		"hhhhhGhhh",
		".hGhhhhh.",
		"..nFFFn..",
		"..nqnqn..",
		"...nnn...",
		"...nn....",
		"...nn....",
		"..nnnn..."]],
	"turm_4": [false, [
		"...hhhhh...",
		"..hhGhhhh..",
		".hhhhhGhhh.",
		"hhGhhhhhhGh",
		".hhhhGhhhh.",
		"..hhhhhhh..",
		"...nFFFn...",
		"...nnqnn...",
		"....nnn....",
		"...hhhhh...",
		"..hhGhhhh..",
		"...hhhhh...",
		"....nnn....",
		"....nnn....",
		"...nnnnn...",
		"..nn...nn.."]],
	"fabrik_4": [false, [
		"..ppppp..",
		".ppzpppp.",
		"ppppppzpp",
		"pzppppppp",
		"..yyyyy..",
		"...nnn...",
		"...nyn...",
		"...nnn...",
		"..nnnnn.."]],
	"wunder_4": [false, [
		".......hhhhhhh........",
		".....hhhGhhhhhhh......",
		"...hhhhhhhhyhhGhhh....",
		"..hhGhhhyhhhhhhhhhh...",
		".hhhhhhhhhhhGhhhyhhh..",
		"hhhyhhGhhhhhhhhhhhGhh.",
		"hGhhhhhhhhyhhhGhhhhhh.",
		".hhhhhGhhhhhhhhhhyhh..",
		"..hhhhhhhnnnhhGhhhh...",
		"...hhGhhnnNnnhhhh.....",
		".....hhnnNNNnnh.......",
		"........nNFNn.........",
		"........nNFNn.........",
		"........nNNNn.........",
		".......nnNNNnn........",
		"........nNNNn.........",
		"........nNyNn.........",
		"........nNNNn.........",
		".......nnNNNnn........",
		"......nnNNNNNnn.......",
		".....nn.nNNNn.nn......",
		"....nn..nn.nn..nn....."]],
	# Fahne, Hafen, Flugplätze
	"fahne": [false, [
		"xFFFW.",
		"xFFFFF",
		"xFFFV.",
		"x.....",
		"x.....",
		"x....."]],
	"hafen": [false, [
		"nnnnnnnnnn",
		"nNnnnnnnNn",
		"n.n....n.n",
		"N.N....N.N"]],
	"piste": [false, [
		"dddddddddddddd",
		"dwdwdwdwdwdwdd",
		"dddddddddddddd"]],
	"mast": [false, [
		"..y..",
		".bBb.",
		"..B..",
		"..B..",
		".cBc.",
		"..B..",
		".BBB.",
		"BB.BB"]],
	"horst": [false, [
		".nnnnnnn.",
		"nNwnnwNnn",
		"nnnNNnnnn",
		".nnnnnnn."]],
}


static func ensure() -> void:
	if _ready:
		return
	_ready = true
	for k: String in ART:
		var e: Array = ART[k]
		SPR[k] = [_pad(e[1]), bool(e[0])]
	# Trupps aus drei Figuren (Kopf/Helm, Körper in Volksfarbe, Waffe), laufen mit den Beinen
	_squad("miliz", ["....", ".GG.", ".qq."], "d")
	_squad("infanterie", ["....", ".MM.", ".qq."], "x")
	_squad("messingmiliz", ["..y.", ".bb.", ".qq."], "B")
	_squad("steinkrieger", ["....", ".mm.", ".ml."], "M")
	_squad("waldlaeufer", ["..G.", ".GG.", ".qq."], "n")
	# Schiffe (Rumpf, Deck, Aufbauten)
	SPR["kanonenboot"] = [_ship(15, 6, "g", "s", [[3, "FF", 2], [7, "ddd", 1], [11, "x", 1]]), true]
	SPR["zerstoerer"] = [_ship(20, 7, "g", "s", [[2, "dd", 1], [5, "FFF", 3], [8, "FUF", 1], [11, "xx", 1], [15, "dd", 1]]), true]
	SPR["landungsschiff"] = [_ship(18, 8, "g", "d", [[2, "FFF", 3], [7, "F.F.F.F", 4]]), true]
	SPR["schlachtschiff"] = [_ship(30, 10, "g", "s", [[3, "ddd", 2], [7, "ddd", 2], [11, "FFFF", 4], [13, "FUUF", 2],
		[18, "ddd", 2], [23, "ddd", 2]]), true]
	SPR["panzerdampfer"] = [_paddle(_ship(17, 8, "c", "B", [[3, "nn", 2], [6, "xFx", 2], [11, "dd", 2]])), true]
	SPR["blattsegler"] = [_sail(_ship(15, 7, "h", "G", [[3, "nn", 1]]), 8), true]
	SPR["frachter_0"] = [_ship(20, 7, "F", "g", [[2, "ru", 3], [5, "yg", 3], [8, "ur", 3], [11, "gy", 3], [15, "wU", 1]]), true]
	SPR["dampfer_1"] = [_paddle(_ship(15, 7, "c", "B", [[3, "nn", 2], [6, "xx", 1], [10, "FF", 1]])), true]
	SPR["floss_3"] = SPR["steinfloss"]
	SPR["blatt_4"] = [_sail(_ship(12, 6, "h", "G", []), 6), true]
	SPR["drache"] = [_dragon(), true]
	# Luftschiffe
	SPR["kriegsluftschiff"] = [_airship(24, 10, true), true]
	SPR["truppenluftschiff"] = [_airship(18, 8, false), true]
	SPR["himmelsfestung"] = [_airship(32, 14, true), true]
	SPR["luftschiff_1"] = [_airship(15, 7, false), true]
	# Animationsbilder und Umrisse einmal vorbereiten (danach nur noch lesen – auch aus Hintergrundfäden)
	for k: String in SPR:
		var rows: Array = SPR[k][0]
		var fr: Array = []
		for i in 2:
			fr.append(_outlined(_frame_rows(rows, i)))
		_frames[k] = fr


static func _pad(rows: Array) -> Array[String]:
	var w := 0
	for r: String in rows:
		w = maxi(w, r.length())
	var out: Array[String] = []
	for r: String in rows:
		out.append(r + ".".repeat(w - r.length()))
	return out


## Figur (5 × 8, nach rechts): Kopf aus head (3 Zeilen), Körper in Volksfarbe, Waffe, laufende Beine
static func _figure(head: Array, gun: String) -> Array[String]:
	var rows: Array[String] = []
	for h: String in head:
		rows.append(h + ".")
	rows.append(".FF..")
	rows.append("FFF" + gun + gun)
	rows.append(".FF..")
	rows.append(".ff..")
	rows.append("jkkj.")
	rows.append("j..j.")
	return rows


static func _squad(name: String, head: Array, gun: String) -> void:
	var fig := _figure(head, gun)
	var w := 15
	var h := 13
	var grid: Array = []
	for y in h:
		var row: Array[String] = []
		row.resize(w)
		row.fill(".")
		grid.append(row)
	for o: Vector2i in [Vector2i(5, 0), Vector2i(0, 4), Vector2i(10, 3)]:
		for y in fig.size():
			for x in fig[y].length():
				var ch := fig[y][x]
				if ch != ".":
					grid[o.y + y][o.x + x] = ch
	var out: Array[String] = []
	for row: Array in grid:
		out.append("".join(row))
	SPR[name] = [out, false]


## Schiff von oben: spitzer Bug rechts, Heck links; parts = [[x, Text, Zeilen] …] mittig aufgesetzt
static func _ship(length: int, beam: int, hull: String, deck: String, parts: Array) -> Array[String]:
	var grid: Array = []
	for y in beam:
		var row: Array[String] = []
		row.resize(length)
		row.fill(".")
		grid.append(row)
	var mid := (beam - 1) * 0.5
	for x in length:
		var t := float(x) / float(length - 1)
		var hw := mid + 0.5
		if t > 0.62:
			hw *= 1.0 - (t - 0.62) / 0.38 * 0.92
		if t < 0.06:
			hw *= 0.8
		for y in beam:
			var dy := absf(y - mid)
			if dy <= hw - 0.05:
				grid[y][x] = deck if dy < hw - 1.0 and x > 0 and x < length - 2 else hull
	for p: Array in parts:
		var px: int = p[0]
		var txt: String = p[1]
		var h: int = p[2]
		var y0 := int(floor(mid)) - (h - 1) / 2 if h > 0 else int(floor(mid))
		for yy in maxi(h, 1):
			var y := y0 + yy
			if beam % 2 == 0 and h >= 2:
				y = int(mid) - h / 2 + 1 + yy
			if y < 0 or y >= beam:
				continue
			for i in txt.length():
				var ch := txt[i]
				if ch != "." and px + i < length:
					grid[y][px + i] = ch
	var out: Array[String] = []
	for row: Array in grid:
		out.append("".join(row))
	return out


## Schaufelräder an beiden Seiten (laufen über die Kettenzeichen)
static func _paddle(rows: Array[String]) -> Array[String]:
	var w := rows[0].length()
	var cx := int(w * 0.45)
	var top := ".".repeat(cx - 1) + "PQP" + ".".repeat(w - cx - 2)
	var bot := ".".repeat(cx - 1) + "QPQ" + ".".repeat(w - cx - 2)
	var out: Array[String] = [top]
	out.append_array(rows)
	out.append(bot)
	return out


## Segel quer über das Deck (weiß mit Volksfarbe)
static func _sail(rows: Array[String], x: int) -> Array[String]:
	var out: Array[String] = []
	var h := rows.size()
	for y in h:
		var r := rows[y]
		var ch := "w" if y != h / 2 else "F"
		if y == 0 or y == h - 1:
			ch = "W" if y == 0 else "V"
		out.append(r.substr(0, x) + ch + r.substr(x + 1))
	return out


## Luftschiff von oben: Hülle als Ellipse, Messingbänder, Leitwerk am Heck, Propeller, bei Kriegsschiffen Geschütze
static func _airship(length: int, beam: int, armed: bool) -> Array[String]:
	var w := length + 4
	var grid: Array = []
	for y in beam + 2:
		var row: Array[String] = []
		row.resize(w)
		row.fill(".")
		grid.append(row)
	var cy := (beam + 1) * 0.5
	var cx := 4.0 + length * 0.5
	for y in beam + 2:
		for x in w:
			var nx := (x + 0.5 - cx) / (length * 0.5)
			var ny := (y + 0.5 - cy) / (beam * 0.5)
			if nx * nx + ny * ny <= 1.0:
				var ch := "F"
				if ny < -0.4:
					ch = "L"
				elif ny > 0.5:
					ch = "f"
				if (x - 4) % 5 == 2 and absf(ny) < 0.92:
					ch = "b"
				grid[y][x] = ch
	# Leitwerk und Propeller am Heck
	var yc := int(cy)
	for k in 3:
		grid[0][k + 2] = "f"
		grid[beam + 1][k + 2] = "f"
		grid[yc][k + 1] = "f"
	grid[yc - 1][0] = "C"
	grid[yc + 1][0] = "C"
	grid[yc][0] = "s"
	grid[yc][w - 1] = "B"
	if armed:
		for x in range(7, length - 1, 6):
			grid[yc - 1][x] = "d"
			grid[yc][x] = "d"
			grid[yc][x + 1] = "d"
			grid[yc + 1][x] = "d"
	var out: Array[String] = []
	for row: Array in grid:
		out.append("".join(row))
	return out


## Drache von oben: Leib, Hals, gehörnter Kopf und Schwanz als Text, die Schwingen als Flächen mit
## Knochen – ausgebreitet (Bild 0) und nach hinten geschlagen (Bild 1)
static func _dragon() -> Array[String]:
	var w := 28
	var h := 23
	var body := {
		9: "...........hhhhhh.......h.h..",
		10: "G.........hhhFFhhh...hhhhh...",
		11: "GGGhhhhhhhhhhFLFhhhhhhhhhGwyo",
		12: "G.........hhhFFhhh...hhhhh...",
		13: "...........hhhhhh.......h.h..",
	}
	var grid: Array = []
	for y in h:
		var row: Array[String] = []
		row.resize(w)
		row.fill(".")
		if body.has(y):
			var t: String = body[y]
			for x in mini(w, t.length()):
				row[x] = t[x]
		grid.append(row)
	var up0 := PackedVector2Array([Vector2(16, 10), Vector2(10, 0), Vector2(4, 3), Vector2(1, 7), Vector2(10, 10)])
	var up1 := PackedVector2Array([Vector2(16, 10), Vector2(6, 4), Vector2(1, 7.5), Vector2(10, 10)])
	var bone0: Array[Vector2i] = _line_cells(Vector2i(15, 9), Vector2i(10, 0)) + _line_cells(Vector2i(14, 9), Vector2i(4, 3))
	var bone1: Array[Vector2i] = _line_cells(Vector2i(15, 9), Vector2i(6, 4))
	for y in h:
		for x in w:
			if grid[y][x] != ".":
				continue
			# obere Schwinge direkt, untere gespiegelt
			var yy := y if y <= 11 else h - 1 - y
			var pt := Vector2(x + 0.5, yy + 0.5)
			var in0 := Geometry2D.is_point_in_polygon(pt, up0)
			var in1 := Geometry2D.is_point_in_polygon(pt, up1)
			var b0 := bone0.has(Vector2i(x, yy))
			var b1 := bone1.has(Vector2i(x, yy))
			if in0 and in1:
				grid[y][x] = "h" if b0 or b1 else "G"
			elif in0:
				grid[y][x] = "3" if b0 else "5"
			elif in1:
				grid[y][x] = "4" if b1 else "6"
	var out: Array[String] = []
	for row: Array in grid:
		out.append("".join(row))
	return out


static func _line_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in n + 1:
		var t := float(i) / maxf(1.0, float(n))
		out.append(Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t))))
	return out


## Raster eines Animationsbildes: Bildzeichen auflösen
static func _frame_rows(rows: Array, frame: int) -> Array[String]:
	var out: Array[String] = []
	for r: String in rows:
		var s := ""
		for i in r.length():
			var ch := r[i]
			if FRAME_CH.has(ch):
				s += str(FRAME_CH[ch][frame])
			else:
				s += ch
		out.append(s)
	return out


static func _color(ch: String, fcol: Color) -> Color:
	match ch:
		"F":
			return fcol
		"f":
			return fcol.darkened(0.42)
		"L":
			return fcol.lerp(Color.WHITE, 0.45)
	return PAL.get(ch, Color.MAGENTA)


## Rand von einem Pixel und Umriss („K“) auf dem Zeichenraster
static func _outlined(rows: Array) -> Array[String]:
	var w: int = rows[0].length() + 2
	var h := rows.size() + 2
	var grid: Array[String] = []
	for y in h:
		var line := "."
		if y > 0 and y < h - 1:
			line += str(rows[y - 1])
		else:
			line += ".".repeat(w - 2)
		line += "."
		grid.append(line)
	var out: Array[String] = []
	for y in h:
		var row: String = grid[y]
		var res := ""
		for x in w:
			var ch := row[x]
			if ch == ".":
				var near := false
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var qx := x + d.x
					var qy := y + d.y
					if qx >= 0 and qy >= 0 and qx < w and qy < h and grid[qy][qx] != ".":
						near = true
						break
				res += "K" if near else "."
			else:
				res += ch
		out.append(res)
	return out


## Atlasbild eines Volkes ohne Textur (darf in einem Hintergrundfaden laufen, wenn ensure() schon lief):
## {img, rects: Name → [Rect2 Bild 0, Rect2 Bild 1], rot: Name → bool}
static func bake_image(fcol: Color) -> Dictionary:
	var names: Array = SPR.keys()
	names.sort()
	# Regalpacken: Bilder nebeneinander, bei voller Breite neue Reihe
	var x := 0
	var y := 0
	var row_h := 0
	var rects := {}
	var rot := {}
	var pos := []
	for n: String in names:
		var fr: Array = _frames[n]
		var fw: int = fr[0][0].length()
		var fh: int = fr[0].size()
		var both: Array = []
		for i in 2:
			if x + fw > ATLAS_W:
				x = 0
				y += row_h + 1
				row_h = 0
			both.append(Rect2(x, y, fw, fh))
			pos.append([n, i, x, y])
			x += fw + 1
			row_h = maxi(row_h, fh)
		rects[n] = both
		rot[n] = SPR[n][1]
	var img := Image.create(ATLAS_W, y + row_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cols := {"K": OUTLINE}
	for e: Array in pos:
		var rows: Array = _frames[e[0]][e[1]]
		var ox: int = e[2]
		var oy: int = e[3]
		var hh := rows.size()
		var ww: int = rows[0].length()
		for yy in hh:
			var line: String = rows[yy]
			for xx in ww:
				var ch := line[xx]
				if ch == ".":
					continue
				if not cols.has(ch):
					cols[ch] = _color(ch, fcol)
				var c: Color = cols[ch]
				if ch != "K":
					# Licht von oben links: Kante oben/links hell, unten/rechts dunkel
					var up := yy == 0 or _edge(rows[yy - 1][xx])
					var lf := xx == 0 or _edge(line[xx - 1])
					var dn := yy == hh - 1 or _edge(rows[yy + 1][xx])
					var rt := xx == ww - 1 or _edge(line[xx + 1])
					var lit := (1 if up else 0) + (1 if lf else 0) - (1 if dn else 0) - (1 if rt else 0)
					if lit > 0:
						c = c.lightened(0.2 * lit)
					elif lit < 0:
						c = c.darkened(0.16 * -lit)
				img.set_pixel(ox + xx, oy + yy, c)
	return {"img": img, "rects": rects, "rot": rot}


static func _edge(ch: String) -> bool:
	return ch == "." or ch == "K"


## Atlas eines Volkes: {tex, rects, rot}; je Farbe zwischengespeichert
static func bake(fcol: Color) -> Dictionary:
	ensure()
	var key := fcol.to_html(false)
	if _baked.has(key):
		return _baked[key]
	return adopt(fcol, bake_image(fcol))


## Vorgebackenes Atlasbild (aus bake_image) als Textur übernehmen
static func adopt(fcol: Color, d: Dictionary) -> Dictionary:
	var key := fcol.to_html(false)
	if _baked.has(key):
		return _baked[key]
	var res := {"tex": ImageTexture.create_from_image(d["img"]), "rects": d["rects"], "rot": d["rot"]}
	_baked[key] = res
	return res


static func is_baked(fcol: Color) -> bool:
	return _baked.has(fcol.to_html(false))


## Bildname einer Einheit
static func unit_sprite(type: int) -> String:
	return SGDefs.u_key(type)


## Bildname eines Fahrzeugs je Art und Routenart
static func vehicle_sprite(kind: int, rkind: int) -> String:
	match rkind:
		SGDefs.R_RAIL:
			return "zug_%d" % kind if kind != SGDefs.K_WATER else "zug_0"
		SGDefs.R_SEA:
			match kind:
				SGDefs.K_MODERN:
					return "frachter_0"
				SGDefs.K_STEAM:
					return "dampfer_1"
				SGDefs.K_WATER:
					return "wal"
				SGDefs.K_STONE:
					return "floss_3"
			return "blatt_4"
	match kind:
		SGDefs.K_STEAM:
			return "luftschiff_1"
		SGDefs.K_GROVE:
			return "greif_4"
	return "flugzeug_0"


## Wagenbild hinter einer Lok (leer = keine Wagen)
static func wagon_sprite(kind: int) -> String:
	match kind:
		SGDefs.K_MODERN:
			return "wagen_0"
		SGDefs.K_STEAM:
			return "wagen_1"
		SGDefs.K_STONE:
			return "wagen_3"
		SGDefs.K_GROVE:
			return "wagen_4"
	return ""


## Gebäudebilder je Art
static func building(kind: String, k: int) -> String:
	return "%s_%d" % [kind, k]
