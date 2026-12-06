class_name ATWorld
extends RefCounted
## Athena – alle Räume. Jeder Raum ist 20 × 11 Kacheln groß (ein Bildschirm wie bei klassischen
## Handheld- und Konsolenabenteuern). Raum-ID: „<gebiet>_<x>_<y>“ – Nachbarn im selben Gebiet sind
## über die Ränder verbunden (Öffnungen müssen auf beiden Seiten an derselben Stelle liegen, per Test
## geprüft). Sonderverbindungen (Türen, Treppen, Ausgänge eines Dungeons) stehen in den Metadaten.
##
## Gebiete: ow = Oberwelt (Tal Kieselgrund) · in = Innenräume · t = Wurzeltempel (Dungeon 1) ·
##          a1, a2, a3 = Athenas Turm, Etagen 1–3 (Dungeon 2)
##
## Kacheln:
##   .  Boden/Gras   ,  Bodenvariante   ;  Blumen   _  Weg   :  Sand   =  Brücke   M  Ruinenboden
##   X  Stromboden (nur mit Steinhaut)   P  Druckplatte (Steinblock)   O  Grube
##   #  Wand/Fels   T  Baum   ~  Wasser   S  Schild/Tafel   R  Dach   H  Hauswand   W  Fenster
##   D  Tür (Innenraum)   F  Zaun   |  Säule   L  Laserauge   E  Steinauge (Pfeil)   Y  Turmwand
##   r  Ruinenmauer   w  Steinsäule/Statue   A  Altar/Sockel   C  Truhe   t  Fackel   I  Tisch
##   U  Bett   N  Regal   Q  Theke   "  Gebüsch (Schwert)   p  Topf (Schwert)   o  Felsbrocken (Beben)
##   %  rissige Wand (Beben)   k  verschlossene Tür (Schlüssel)   B  große Tür (großer Schlüssel)
##   G  Tor/Gitter/Sperre (Flag)   b  verborgene Brücke (Flag)   *  Kristallschalter   Z  Turmtor
##   ^  Treppe hoch   v  Treppe runter

const OVERWORLD_GRID := Vector2i(5, 4)

const ROOMS := {
	# ===================================================================== Oberwelt ============
	"ow_2_2": {
		"name": "Kieseldorf", "theme": "dorf", "music": "music_athena",
		"map": [
			"TTTTTTTTT__TTTTTTTTT",
			"T;..RRRRR__.;...;.TT",
			"T...RRRRR__.......;T",
			"T...HWDWH__..S.....T",
			"......_..__.........",
			"____________________",
			"...;.....__....;....",
			"T........__.......;T",
			"T.FFFF...__...;....T",
			"T..;.....__.....;..T",
			"TTTTTTTTT__TTTTTTTTT",
		],
		"doors": {"6,3": {"to": "in_huette", "at": [9, 9]}},
		"talk": {"13,3": "schild_dorf"},
		"npcs": [{"id": "pip", "x": 14, "y": 7, "look": "pip"}],
		"on_enter": "intro_dorf",
	},
	"ow_1_2": {
		"name": "Kieseldorf – Westen", "theme": "dorf", "music": "music_athena",
		"map": [
			"TTTTTTTTTTTTTTTTTTTT",
			"T.RRRRR......RRRRR.T",
			"T.RRRRR..;...RRRRR.T",
			"T.HWDWH......HWDWH.T",
			"T..._..........._...",
			"T...________________",
			"T;.......__......;..",
			"T..\"\"....__...\"\"...T",
			"T.;......__.....;.TT",
			"T..\".....__....\"..TT",
			"TTTTTTTTT__TTTTTTTTT",
		],
		"doors": {"4,3": {"to": "in_mira", "at": [9, 9]}, "15,3": {"to": "in_laden", "at": [9, 9]}},
	},
	"ow_1_3": {
		"name": "Seeufer", "theme": "dorf", "music": "music_athena",
		"map": [
			"TTTTTTTTT__TTTTTTTTT",
			"T~~~~~...__......;.T",
			"T~~~~~~..__.......\"T",
			"T~~~~~~:.__...;....T",
			"T~~~~~~::________...",
			"T~~~~~~~:::.______..",
			"T~~~~~~~::.......;..",
			"T~~~~~~~~::..\"\"....T",
			"T~~~~~~~~~::...;C..T",
			"TT~~~~~~~~~::.....TT",
			"TTTTTTTTTTTTTTTTTTTT",
		],
		"npcs": [{"id": "hedda", "x": 15, "y": 3, "look": "hedda"}],
		"chests": {"16,8": {"id": "ow_see_kiesel", "item": "kiesel50"}},
	},
	"ow_2_3": {
		"name": "Kieseldorf – Süden", "theme": "dorf", "music": "music_athena",
		"map": [
			"TTTTTTTTT__TTTTTTTTT",
			"T........__.RRRRR..T",
			"T.;......__.RRRRR..T",
			"T........__.HWDWH..T",
			".........__...._...T",
			"_______________....T",
			"...;.....__.....;..T",
			"T..FFFF..__.......TT",
			"T..F;;F..__..;....TT",
			"T~~~~~~~~~~~~~~~~~~T",
			"TTTTTTTTTTTTTTTTTTTT",
		],
		"doors": {"14,3": {"to": "in_schmiede", "at": [9, 9]}},
	},
	"ow_2_1": {
		"name": "Waldrand", "theme": "wald", "music": "music_athena",
		"map": [
			"TTTTTTTTT__TTTTTTTTT",
			"TTTTTTTTT__TTTTTTTTT",
			"TTTTTTT##GG##TTTTTTT",
			"TTT;.....__.....;TTT",
			"..\"......__..S.....T",
			"..\"..;...__...P...TT",
			"..\"......__.......TT",
			"TT;......__.....;.TT",
			"TTTT\"\"\"\"\"\"\"\"\"\"\"\"TTTT",
			"TTTT.....__.....TTTT",
			"TTTTTTTTT__TTTTTTTTT",
		],
		"gate": "waldtor",
		"plate": "waldtor",
		"talk": {"13,4": "schild_waldtor"},
		"npcs": [{"id": "bruno", "x": 6, "y": 9, "look": "bruno"}],
	},
	"ow_2_0": {
		"name": "Flüsterwald", "theme": "wald", "music": "music_athena",
		"map": [
			"TTTTTTTTTTTTTTTTTTTT",
			"TTTT;...TTTT...;TTTT",
			"TT......TTT.......TT",
			"TT..\"\"......\"\"....TT",
			"........TT.........T",
			"....;...TT.....;...T",
			"........TT.........T",
			"TT...\"\"....;....TTTT",
			"TTT......__......TTT",
			"TTTTT....__....TTTTT",
			"TTTTTTTTT__TTTTTTTTT",
		],
		"enemies": [["schleim", 4, 5], ["schleim", 13, 5], ["kaefer", 14, 6]],
	},
	"ow_1_1": {
		"name": "Flüsterwald – Westen", "theme": "wald", "music": "music_athena",
		"map": [
			"TTTTTTTTT__TTTTTTTTT",
			"TTTTTTT..__..TTTTTTT",
			"TTTTT;...__....;TTTT",
			"TTT.....\"__\".....TTT",
			"TT..............;...",
			"TT...TT......TT.....",
			"TT.;.TT......TT.....",
			"TTT......;......TTTT",
			"TTTT\"..........\"TTTT",
			"TTTTTTTT..C.TTTTTTTT",
			"TTTTTTTTTTTTTTTTTTTT",
		],
		"chests": {"10,9": {"id": "ow_wald_kiesel", "item": "kiesel20"}},
		"enemies": [["spross", 6, 3], ["spross", 14, 7], ["schleim", 10, 5]],
	},
	"ow_1_0": {
		"name": "Tempellichtung", "theme": "wald", "music": "music_athena",
		"map": [
			"TTTTTTTTTTTTTTTTTTTT",
			"TTTTTrrrrrrrrrrTTTTT",
			"TTTTrwrrrrrrrrwrTTTT",
			"TTT.rtrrrDDrrrtr.TTT",
			"TT;..w...__...w.....",
			"TT.......__.........",
			"TT...;...__....;....",
			"TTT......__......TTT",
			"TTTT\"...A__....\"TTTT",
			"TTTTTT...__...TTTTTT",
			"TTTTTTTTT__TTTTTTTTT",
		],
		"doors": {"9,3": {"to": "t_1_3", "at": [9, 9]}, "10,3": {"to": "t_1_3", "at": [10, 9]}},
		"talk": {"8,8": "runenstein"},
		"enemies": [["kaefer", 4, 6], ["schleim", 15, 5]],
	},
	"ow_3_2": {
		"name": "Fluss Silberlauf", "theme": "dorf", "music": "music_athena",
		"map": [
			"###########~~~~#####",
			"#;.........~~~~....#",
			"#....;.....~~~~.E..#",
			"#..........~~~~....#",
			"...........~~~~.....",
			"___________bbbb_____",
			"...........bbbb.....",
			"#..;.......~~~~..;.#",
			"#.......:..~~~~....#",
			"#......::.:~~~~....#",
			"###########~~~~#####",
		],
		"bridge": "flussbruecke",
		"eye": "flussbruecke",
		"npcs": [{"id": "ole", "x": 7, "y": 7, "look": "ole"}],
	},
	"ow_4_2": {
		"name": "Steinkreis", "theme": "hochland", "music": "music_athena",
		"map": [
			"#########__#########",
			"#;.......__......;.#",
			"#.......w__w.......#",
			"#.....w......w.....#",
			"..........;........#",
			"____.w...A....w....#",
			"...................#",
			"#.....w......w.....#",
			"#.......w..w.......#",
			"#;................;#",
			"####################",
		],
		"talk": {"9,5": "steinkreis"},
	},
	"ow_4_1": {
		"name": "Hochland", "theme": "hochland", "music": "music_athena",
		"map": [
			"####################",
			"##########rrrr######",
			"#...;.....rrrr.....#",
			"#..o..........o....#",
			"M.......:.......;..#",
			"MM.....:::.........#",
			"M......;..:........#",
			"#....o.....\"\"......#",
			"#........__......;.#",
			"#;.......__........#",
			"#########__#########",
		],
		"enemies": [["drohne", 6, 4], ["kaefer", 13, 7]],
		"on_enter": "hochland_hinweis",
	},
	"ow_3_1": {
		"name": "Ruinenfeld", "theme": "ruine", "music": "music_athena",
		"map": [
			"rrrrrrrrrMMrrrrrrrrr",
			"rMMMMMMMMMMMMMMMMMMr",
			"rXXXXXXXXXXXXXXXXXXr",
			"rXXXXXXXXXXXXXXXXXXr",
			"rMM|MMMMMM|MMXXMMMMM",
			"rMMMMMMMMMMMMXXMMMMM",
			"rMM|MMMMMM|MMXXMMMMM",
			"rMMMMMMMMMMMMXXMM|Mr",
			"r..;.MMMMMMMMXXMMMMr",
			"r....;...rr..XX..;.r",
			"rrrrrrrrrrrrrrrrrrrr",
		],
		"enemies": [["drohne", 6, 6], ["drohne", 10, 8]],
	},
	"ow_3_0": {
		"name": "Ruinenfeld – Norden", "theme": "ruine", "music": "music_athena",
		"map": [
			"rrrrrrrrrrrrrrrrrrrr",
			"rMMMM|MMMMMMMMMLMMMr",
			"rMMMMMMMMMMMMMMMMMMr",
			"rMM|MMMMMMMMXXMMMMMr",
			"rMMMMMMMMMMMXXMMMMMM",
			"rMMMMMMMMMMMMMMMMMMM",
			"rMM|MMMMMMMMMMMMMMMM",
			"rMMMMMMMMMMMMMM|MMMr",
			"r..;.MMMMMMMMMMr...r",
			"r....MMMM..MMMMr.;.r",
			"rrrrrrrrrMMrrrrrrrrr",
		],
		"lasers": {"15,1": "S"},
		"enemies": [["drohne", 5, 3]],
	},
	"ow_4_0": {
		"name": "Athenas Turm", "theme": "ruine", "music": "music_athena",
		"map": [
			"####YYYYYYYYYYYY####",
			"####YYYYYYYYYYYY####",
			"###YYYYYYYYYYYYYY###",
			"#MMYYYYYYZZYYYYYYMM#",
			"MMMMMMMMMMMMMMMMMMM#",
			"MMMMt.MMMMMMMM.tMMM#",
			"MMMMMMMMMMMMMMMMMMM#",
			"#;..MMMMMMMMMMMM..;#",
			"#....M|MMMMMM|M....#",
			"#;.....MMMMMM.....;#",
			"####################",
		],
		"doors": {"9,3": {"to": "a1_1_1", "at": [9, 9], "need": "turm_offen", "script": "turmtor"},
				  "10,3": {"to": "a1_1_1", "at": [10, 9], "need": "turm_offen", "script": "turmtor"}},
	},
	# ===================================================================== Innenräume ==========
	"in_huette": {
		"name": "Deine Hütte", "theme": "innen", "music": "music_athena_dorf",
		"map": [
			"####################",
			"####################",
			"####U.....NNN...####",
			"####U...........####",
			"####............####",
			"####...II.......####",
			"####...II....t..####",
			"####............####",
			"####....,,,,....####",
			"####.....,,.....####",
			"#########..#########",
		],
		"exits": {"S": {"to": "ow_2_2", "at": [6, 4]}},
		"talk": {"10,2": "regal_huette", "11,2": "regal_huette", "12,2": "regal_huette"},
	},
	"in_mira": {
		"name": "Haus der Dorfältesten", "theme": "innen", "music": "music_athena_dorf",
		"map": [
			"####################",
			"####################",
			"####NNN.....NNN.####",
			"####............####",
			"####............####",
			"####....III.....####",
			"####............####",
			"####.t..........####",
			"####....,,,,....####",
			"####.....,,.....####",
			"#########..#########",
		],
		"exits": {"S": {"to": "ow_1_2", "at": [4, 4]}},
		"npcs": [{"id": "mira", "x": 9, "y": 4, "look": "mira"}],
	},
	"in_laden": {
		"name": "Tildas Laden", "theme": "innen", "music": "music_athena_dorf",
		"map": [
			"####################",
			"####################",
			"####NNNN....NNNN####",
			"####............####",
			"####............####",
			"####..QQQQQQQQ..####",
			"####............####",
			"####............####",
			"####....,,,,....####",
			"####.....,,.....####",
			"#########..#########",
		],
		"exits": {"S": {"to": "ow_1_2", "at": [15, 4]}},
		"npcs": [{"id": "tilda", "x": 9, "y": 4, "look": "tilda"}],
		"talk": {"6,5": "laden", "7,5": "laden", "8,5": "laden", "9,5": "laden", "10,5": "laden",
				 "11,5": "laden", "12,5": "laden", "13,5": "laden"},
	},
	"in_schmiede": {
		"name": "Gerolds Schmiede", "theme": "innen", "music": "music_athena_dorf",
		"map": [
			"####################",
			"####################",
			"####tt......NNNN####",
			"####............####",
			"####..I.........####",
			"####............####",
			"####........I...####",
			"####............####",
			"####....,,,,....####",
			"####.....,,.....####",
			"#########..#########",
		],
		"exits": {"S": {"to": "ow_2_3", "at": [14, 4]}},
		"npcs": [{"id": "gerold", "x": 8, "y": 4, "look": "gerold"}],
	},
	# ===================================================================== Wurzeltempel ========
	"t_1_3": {
		"name": "Wurzeltempel – Eingang", "theme": "tempel", "music": "music_athena_tempel",
		"map": [
			"#########kk#########",
			"#t................t#",
			"#...w..........w...#",
			"#..................#",
			"#..p............p..#",
			"....................",
			"#..................#",
			"#..p............p..#",
			"#...w..........w...#",
			"#t................t#",
			"#########..#########",
		],
		"exits": {"S": {"to": "ow_1_0", "at": [9, 4]}},
		"checkpoint": true,
		"on_enter": "tempel_eingang",
	},
	"t_0_3": {
		"name": "Schleimkammer", "theme": "tempel", "music": "music_athena_tempel",
		"map": [
			"####################",
			"#,....,......,.....#",
			"#..##..........##..#",
			"#..##..........##..#",
			"#..................#",
			"#........C.........G",
			"#..................#",
			"#..##..........##..#",
			"#..##..........##..#",
			"#,....,......,.....#",
			"####################",
		],
		"gate": "clear",
		"chests": {"9,5": {"id": "t_schluessel", "item": "schluessel", "appear": "clear"}},
		"enemies": [["schleim", 4, 4], ["schleim", 14, 4], ["schleim", 6, 7], ["schleim", 14, 7], ["schleim", 9, 2]],
	},
	"t_2_3": {
		"name": "Schalterkammer", "theme": "tempel", "music": "music_athena_tempel",
		"map": [
			"#########GG#########",
			"#..................#",
			"#...S..........w...#",
			"#..................#",
			"#.....,,,,,,,,.....#",
			"......,,,P,,,,.....#",
			"#.....,,,,,,,,.....#",
			"#..................#",
			"#...w..........w...#",
			"#..................#",
			"####################",
		],
		"gate": "t_platte",
		"plate": "t_platte",
		"talk": {"4,2": "tafel_platte"},
		"enemies": [["kaefer", 14, 3], ["kaefer", 5, 8]],
	},
	"t_2_2": {
		"name": "Grubenkammer", "theme": "tempel", "music": "music_athena_tempel",
		"map": [
			"#########..#########",
			"#..................#",
			"#....OOOOOOOOOO....#",
			"#....OOOOOOOOOO....#",
			"#....OOO....OOO....#",
			"#....OOO.C..OOO....#",
			"#....OOO....OOO....#",
			"#....OOOOOOOOOO....#",
			"#..................#",
			"#..................#",
			"#########GG#########",
		],
		"gate": "t_platte",
		"chests": {"9,5": {"id": "t_bogen", "item": "bogen"}},
		"enemies": [["flatterer", 3, 3], ["flatterer", 16, 6]],
	},
	"t_2_1": {
		"name": "Augenkammer", "theme": "tempel", "music": "music_athena_tempel",
		"map": [
			"####################",
			"#.....OOO..........#",
			"#.....OOO..........#",
			"#E....OOO..........#",
			"#.....OOO....w.....#",
			"......bbb..........#",
			"#.....OOO....w.....#",
			"#.....OOO..........#",
			"#.....OOO..........#",
			"#.....OOO..........#",
			"#########..#########",
		],
		"bridge": "t_auge1",
		"eye": "t_auge1",
		"enemies": [["flatterer", 13, 2], ["flatterer", 15, 8], ["schleim", 11, 7]],
	},
	"t_1_1": {
		"name": "Vorhalle", "theme": "tempel", "music": "music_athena_tempel",
		"map": [
			"#########BB#########",
			"#t.......,,.......t#",
			"#..w............w..#",
			"#E.................#",
			"#..................#",
			"G...................",
			"#..................#",
			"#..w............w..#",
			"#..................#",
			"#t.......,,.......t#",
			"#########..#########",
		],
		"gate": "t_auge2",
		"eye": "t_auge2",
		"enemies": [["kaefer", 14, 3], ["schleim", 6, 7], ["schleim", 13, 7]],
	},
	"t_1_2": {
		"name": "Flattergang", "theme": "tempel", "music": "music_athena_tempel",
		"map": [
			"#########..#########",
			"#######......#######",
			"#######t....t#######",
			"####............####",
			"####..########..####",
			"####..########..####",
			"####..########..####",
			"####..########..####",
			"####............####",
			"#######p....p#######",
			"#########kk#########",
		],
		"enemies": [["flatterer", 5, 5], ["flatterer", 14, 4], ["flatterer", 9, 3]],
	},
	"t_0_1": {
		"name": "Wurzelsaal", "theme": "tempel", "music": "music_athena_tempel",
		"map": [
			"####################",
			"#,,..............,,#",
			"#,.....##..##.....,#",
			"#......##..##......#",
			"#..................#",
			"#..C...............G",
			"#..................#",
			"#......##..##......#",
			"#,.....##..##.....,#",
			"#,,..............,,#",
			"####################",
		],
		"gate": "t_auge2",
		"chests": {"3,5": {"id": "t_grosser_schluessel", "item": "grosser_schluessel"}},
		"enemies": [["spross", 9, 2], ["spross", 9, 8], ["kaefer", 14, 3], ["kaefer", 5, 7]],
	},
	"t_1_0": {
		"name": "Herz des Tempels", "theme": "tempel", "music": "music_athena_boss",
		"map": [
			"####################",
			"#t................t#",
			"#..................#",
			"#....,........,....#",
			"#..................#",
			"#..................#",
			"#..................#",
			"#....,........,....#",
			"#..................#",
			"#t................t#",
			"#########BB#########",
		],
		"boss": "koloss",
		"boss_flag": "koloss_besiegt",
		"on_enter": "koloss_start",
	},
	# ===================================================================== Athenas Turm ========
	"a1_1_1": {
		"name": "Turm – Eingangshalle", "theme": "turm", "music": "music_athena_turm",
		"map": [
			"#########kk#########",
			"#|................|#",
			"#..,,,,,,,,,,,,,,..#",
			"#..,............,..#",
			"#..,..|......|..,..#",
			"...,............,...",
			"#..,..|......|..,..#",
			"#..,............,..#",
			"#..,,,,,,,,,,,,,,..#",
			"#|................|#",
			"#########..#########",
		],
		"exits": {"S": {"to": "ow_4_0", "at": [9, 4]}},
		"checkpoint": true,
		"on_enter": "turm_eingang",
		"enemies": [["drohne", 6, 3], ["drohne", 13, 7]],
	},
	"a1_0_1": {
		"name": "Wächtersaal", "theme": "turm", "music": "music_athena_turm",
		"map": [
			"####################",
			"#..................#",
			"#..|............|..#",
			"#..................#",
			"#..................#",
			"#....C.............G",
			"#..................#",
			"#..................#",
			"#..|............|..#",
			"#..................#",
			"####################",
		],
		"gate": "clear",
		"chests": {"5,5": {"id": "a_schluessel", "item": "schluessel", "appear": "clear"}},
		"enemies": [["waechter", 6, 3], ["waechter", 6, 7], ["drohne", 12, 5]],
	},
	"a1_2_1": {
		"name": "Laserkorridor", "theme": "turm", "music": "music_athena_turm",
		"map": [
			"####################",
			"#...........L.XX...#",
			"#.............XX.^.#",
			"#..|..........XX...#",
			"#.............XX...#",
			"..............XX...#",
			"#.............XX...#",
			"#..|..........XX...#",
			"#.............XX...#",
			"#.............XX...#",
			"####################",
		],
		"lasers": {"12,1": "S"},
		"stairs": {"17,2": {"to": "a2_2_0", "at": [17, 3]}},
		"enemies": [["waechter", 6, 3], ["drohne", 8, 7]],
	},
	"a1_1_0": {
		"name": "Archiv der Alten", "theme": "turm", "music": "music_athena_turm",
		"map": [
			"####################",
			"#NNNN..........NNNN#",
			"#..................#",
			"#..|............|..#",
			"#........C.........#",
			"%..................#",
			"#..................#",
			"#..|............|..#",
			"#..................#",
			"#NNNN..........NNNN#",
			"#########kk#########",
		],
		"chests": {"9,4": {"id": "a_beben", "item": "beben"}},
		"enemies": [["drohne", 4, 6], ["drohne", 15, 6]],
	},
	"a1_0_0": {
		"name": "Treppenhaus", "theme": "turm", "music": "music_athena_turm",
		"map": [
			"####################",
			"#..................#",
			"#..................#",
			"#...^..............#",
			"#..................#",
			"#..................%",
			"#.....|......|.....#",
			"#..................#",
			"#..................#",
			"#..................#",
			"####################",
		],
		"stairs": {"4,3": {"to": "a2_0_0", "at": [4, 4]}},
		"enemies": [["waechter", 12, 7]],
	},
	"a2_0_0": {
		"name": "Drohnenhalle", "theme": "turm", "music": "music_athena_turm",
		"map": [
			"####################",
			"#..................#",
			"#........XX........#",
			"#...v....XX........#",
			"#..................#",
			"#...........|.......",
			"#..................#",
			"#........XX........#",
			"#........XX........#",
			"#..................#",
			"####################",
		],
		"stairs": {"4,3": {"to": "a1_0_0", "at": [4, 4]}},
		"enemies": [["drohne", 12, 2], ["drohne", 15, 8], ["drohne", 6, 8], ["waechter", 14, 5]],
	},
	"a2_1_0": {
		"name": "Kernkammer", "theme": "turm", "music": "music_athena_turm",
		"map": [
			"#########BB#########",
			"#########GG#########",
			"#..*............*..#",
			"#..................#",
			"#.......,,,,.......#",
			"........,..,.......%",
			"#.......,,,,.......#",
			"#..................#",
			"#..*............*..#",
			"#..................#",
			"####################",
		],
		"gate": "a_kristalle",
		"crystals": "a_kristalle",
		"exits": {"N": {"to": "a3_1_0", "at": [9, 9]}},
		"enemies": [["drohne", 6, 5], ["drohne", 13, 5]],
		"on_enter": "kernkammer",
	},
	"a2_2_0": {
		"name": "Schlüsselkammer", "theme": "turm", "music": "music_athena_turm",
		"map": [
			"####################",
			"#.....L............#",
			"#................v.#",
			"#..................#",
			"#..|..........|....#",
			"%..................#",
			"#.....XXXXXXXXXX...#",
			"#.....X........X...#",
			"#.....X...C....X...#",
			"#.....XXXXXXXXXX...#",
			"####################",
		],
		"lasers": {"6,1": "S"},
		"stairs": {"17,2": {"to": "a1_2_1", "at": [17, 3]}},
		"chests": {"10,8": {"id": "a_grosser_schluessel", "item": "grosser_schluessel"}},
		"enemies": [["waechter", 12, 4], ["drohne", 4, 3]],
	},
	"a3_1_0": {
		"name": "Kommandoebene", "theme": "turm", "music": "music_athena_boss",
		"map": [
			"#########GG#########",
			"#|................|#",
			"#..................#",
			"#..................#",
			"#..................#",
			"#..................#",
			"#..................#",
			"#..................#",
			"#..................#",
			"#|................|#",
			"#########BB#########",
		],
		"gate": "ares_besiegt",
		"exits": {"S": {"to": "a2_1_0", "at": [9, 2]}, "N": {"to": "a3_kammer", "at": [9, 9]}},
		"boss": "ares",
		"boss_flag": "ares_besiegt",
		"on_enter": "ares_start",
	},
	"a3_kammer": {
		"name": "Athenas Kern", "theme": "turm", "music": "music_athena_finale",
		"map": [
			"####################",
			"#|......,,,,......|#",
			"#.......,AA,.......#",
			"#.......,,,,.......#",
			"#..................#",
			"#..|............|..#",
			"#..................#",
			"#..................#",
			"#..|............|..#",
			"#..................#",
			"#########..#########",
		],
		"exits": {"S": {"to": "a3_1_0", "at": [9, 1]}},
		"on_enter": "athena_befreit",
	},
}

## Gebietsname für die Karte und für Schlüssel
const AREA_NAMES := {"ow": "Tal Kieselgrund", "in": "Kieseldorf", "t": "Wurzeltempel",
	"a1": "Athenas Turm · Etage 1", "a2": "Athenas Turm · Etage 2", "a3": "Athenas Turm · Spitze"}


static func room(id: String) -> Dictionary:
	return ROOMS.get(id, {})


static func has_room(id: String) -> bool:
	return ROOMS.has(id)


## „ow_2_2“ → „ow“
static func area_of(id: String) -> String:
	var p := id.split("_")
	return p[0] if p.size() > 0 else ""


## Schlüssel-Gebiet: Tempel „t“, Turm „a“ (alle Etagen gemeinsam), sonst „“
static func key_area(id: String) -> String:
	var a := area_of(id)
	if a == "t":
		return "t"
	if a.begins_with("a"):
		return "a"
	return ""


static func is_dungeon(id: String) -> bool:
	return key_area(id) != ""


## Rasterlage im Gebiet (Innenräume: (-1, -1))
static func grid_pos(id: String) -> Vector2i:
	var p := id.split("_")
	if p.size() == 3 and p[1].is_valid_int() and p[2].is_valid_int():
		return Vector2i(p[1].to_int(), p[2].to_int())
	return Vector2i(-1, -1)


const DIRS := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "W": Vector2i(-1, 0), "E": Vector2i(1, 0)}
const OPPOSITE := {"N": "S", "S": "N", "W": "E", "E": "W"}


## Nachbarraum über einen Rand. Leer, wenn es keinen gibt. Sonderausgänge haben Vorrang
## (dann {"to", "at", "fade": true}).
static func neighbor(id: String, dir: String) -> Dictionary:
	var r := room(id)
	var ex: Dictionary = r.get("exits", {})
	if ex.has(dir):
		var e: Dictionary = ex[dir]
		return {"to": e["to"], "at": e["at"], "fade": true}
	var g := grid_pos(id)
	if g.x < 0:
		return {}
	var dv: Vector2i = DIRS[dir]
	var n := g + dv
	var nid := "%s_%d_%d" % [area_of(id), n.x, n.y]
	if has_room(nid):
		return {"to": nid, "fade": false}
	return {}


## Kennung einer Tür/Wand zwischen zwei Räumen (beide Seiten teilen den Zustand)
static func door_id(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]


## Richtung einer Randkachel (für Türen auf dem Rand)
static func edge_dir(x: int, y: int) -> String:
	if y == 0:
		return "N"
	if y == ATDefs.ROWS - 1:
		return "S"
	if x == 0:
		return "W"
	if x == ATDefs.COLS - 1:
		return "E"
	return ""
