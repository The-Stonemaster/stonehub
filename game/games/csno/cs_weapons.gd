class_name CSWeapons
extends RefCounted
## Waffen und Ausrüstung von CS:NO. Werte an klassische Taktik-Shooter angelehnt, Namen eigene (Tiere).
## Einheiten: Meter, Sekunden, Grad. 1 CS-Einheit = 1 Zoll (2,54 cm).
##
## Schaden: Grundschaden × Trefferzone × range_mod^(Entfernung / 12,7 m) (12,7 m = 500 Einheiten),
## danach Rüstung (armor_pen = Anteil, der bei Rüstung durchgeht, Rest halb auf die Rüstung).
## Streuung (Grad): Grundwert (Stehen/Ducken) + Laufen + Springen + Feuern (klingt ab).
## Rückstoß: fester Verlauf je Schuss (Grad); die Ansicht zeigt die Hälfte davon.

const UNIT_500 := 12.7          ## 500 CS-Einheiten in Metern (Bezug für den Reichweitenabfall)
const MAX_MONEY := 16000
const START_MONEY := 800

enum Hit { HEAD, CHEST, STOMACH, LEGS }
const HIT_MULT := [4.0, 1.0, 1.25, 0.75]
const HIT_NAMES := ["Kopf", "Brust", "Bauch", "Beine"]

## Reihenfolge im Kaufmenü je Reiter
const SHOP_TABS := ["Pistolen", "MPs", "Schrot", "Gewehre", "MGs", "Scharfsch.", "Ausrüstung", "Granaten"]
## Waffenklasse je Reiter (die ersten sechs Reiter sind Waffen)
const TAB_CLASS := ["pistol", "smg", "shotgun", "rifle", "mg", "sniper"]
## Namen der Klassen (für Kaufmenü und Beschreibung)
const CLASS_NAMES := {"pistol": "Pistole", "smg": "Maschinenpistole", "shotgun": "Schrotflinte",
	"rifle": "Sturmgewehr", "mg": "Maschinengewehr", "sniper": "Scharfschützengewehr"}

## Zielen (LT halten) je Klasse – geht mit jeder Schusswaffe:
## zoom = Vergrößerung · time = Sekunden bis zum Anlegen · spread = Faktor auf die Streuung ·
## recoil = Faktor auf den Rückstoß · speed = Faktor auf das Lauftempo.
## Scharfschützengewehre nutzen beim Zielen ihre eigenen Streuwerte (spread_scoped).
const AIM := {
	"pistol": {"zoom": 1.25, "time": 0.12, "spread": 0.75, "recoil": 0.9, "speed": 0.85},
	"smg": {"zoom": 1.25, "time": 0.15, "spread": 0.75, "recoil": 0.9, "speed": 0.85},
	"shotgun": {"zoom": 1.0, "time": 0.15, "spread": 0.85, "recoil": 1.0, "speed": 0.85},
	"rifle": {"zoom": 2.0, "time": 0.2, "spread": 0.55, "recoil": 0.8, "speed": 0.7},
	"mg": {"zoom": 2.0, "time": 0.3, "spread": 0.55, "recoil": 0.8, "speed": 0.6},
	"sniper": {"zoom": 4.0, "time": 0.18, "spread": 1.0, "recoil": 1.0, "speed": 0.5},
}

static var _defs := {}
static var _patterns := {}


static func _ensure() -> void:
	if not _defs.is_empty():
		return
	var all := [
		# --- Messer -----------------------------------------------------------------------
		{"id": "messer", "name": "Messer", "slot": "knife", "team": "", "price": 0, "kill_reward": 1500,
			"damage": 40.0, "back_damage": 90.0, "armor_pen": 0.85, "cycle": 0.45, "reach": 1.7,
			"speed": 6.35, "draw": 0.6},
		# --- Pistolen ---------------------------------------------------------------------
		{"id": "marder", "class": "pistol", "name": "Marder 18", "slot": "secondary", "team": "T", "price": 200, "kill_reward": 300,
			"info": "Standardpistole der Terroristen. Großes Magazin, wenig Schaden.",
			"damage": 30.0, "armor_pen": 0.47, "range_mod": 0.85, "cycle": 0.15, "auto": false,
			"mag": 20, "reserve": 120, "reload": 2.2, "draw": 0.9, "speed": 6.10,
			"spread_stand": 0.32, "spread_crouch": 0.26, "spread_move": 2.6, "spread_air": 7.0,
			"spread_fire": 1.0, "spread_recover": 0.30,
			"rise": 2.6, "rise_k": 2.5, "sway": 0.6, "sway_start": 3, "sway_freq": 0.9, "punch": 0.55,
			"sound": "cs_shot_pistol", "pitch": 1.08},
		{"id": "falke", "class": "pistol", "name": "Falke 12", "slot": "secondary", "team": "CT", "price": 200, "kill_reward": 300,
			"info": "Standardpistole der Anti-Terror-Einheit. Präzise, kleines Magazin.",
			"damage": 35.0, "armor_pen": 0.505, "range_mod": 0.91, "cycle": 0.17, "auto": false,
			"mag": 12, "reserve": 24, "reload": 2.2, "draw": 0.9, "speed": 6.10,
			"spread_stand": 0.22, "spread_crouch": 0.18, "spread_move": 2.3, "spread_air": 7.0,
			"spread_fire": 1.2, "spread_recover": 0.32,
			"rise": 2.8, "rise_k": 2.5, "sway": 0.5, "sway_start": 3, "sway_freq": 0.8, "punch": 0.55,
			"sound": "cs_shot_pistol", "pitch": 0.94},
		{"id": "kobra", "class": "pistol", "name": "Kobra .50", "slot": "secondary", "team": "", "price": 700, "kill_reward": 300,
			"info": "Schwere Pistole. Ein Kopftreffer reicht – auch mit Helm.",
			"damage": 63.0, "armor_pen": 0.932, "range_mod": 0.81, "cycle": 0.225, "auto": false,
			"mag": 7, "reserve": 35, "reload": 2.2, "draw": 1.0, "speed": 5.84,
			"spread_stand": 0.28, "spread_crouch": 0.22, "spread_move": 4.2, "spread_air": 9.0,
			"spread_fire": 3.6, "spread_recover": 0.42,
			"rise": 5.5, "rise_k": 1.4, "sway": 1.0, "sway_start": 1, "sway_freq": 1.4, "punch": 0.6,
			"sound": "cs_shot_heavy", "pitch": 1.0},
		# --- Maschinenpistolen / Schrotflinten --------------------------------------------------------------------
		{"id": "wiesel", "class": "smg", "name": "Wiesel MP", "slot": "primary", "team": "", "price": 1250, "kill_reward": 600,
			"info": "Maschinenpistole. Schnell, auch im Laufen brauchbar. 600\u00a0$ je Abschuss.",
			"damage": 26.0, "armor_pen": 0.60, "range_mod": 0.87, "cycle": 0.07, "auto": true,
			"mag": 30, "reserve": 120, "reload": 2.1, "draw": 1.0, "speed": 6.10,
			"spread_stand": 0.55, "spread_crouch": 0.45, "spread_move": 1.5, "spread_air": 6.0,
			"spread_fire": 0.32, "spread_recover": 0.28,
			"rise": 4.2, "rise_k": 4.5, "sway": 1.5, "sway_start": 6, "sway_freq": 0.55, "punch": 0.5,
			"sound": "cs_shot_smg", "pitch": 1.0},
		{"id": "keiler", "class": "shotgun", "name": "Keiler", "slot": "primary", "team": "", "price": 1050, "kill_reward": 900,
			"info": "Schrotflinte, 9 Schrotkugeln je Schuss. Nur auf kurze Entfernung. 900\u00a0$ je Abschuss.",
			"damage": 26.0, "pellets": 9, "pellet_spread": 3.4, "armor_pen": 0.50, "range_mod": 0.70,
			"cycle": 0.88, "auto": false, "mag": 8, "reserve": 32, "shell_reload": 0.5, "reload": 0.45,
			"draw": 1.0, "speed": 5.59,
			"spread_stand": 0.6, "spread_crouch": 0.5, "spread_move": 1.6, "spread_air": 4.0,
			"spread_fire": 1.0, "spread_recover": 0.5,
			"rise": 3.2, "rise_k": 1.0, "sway": 0.4, "sway_start": 1, "sway_freq": 1.0, "punch": 0.6,
			"sound": "cs_shot_shotgun", "pitch": 1.0},
		# --- Gewehre --------------------------------------------------------------------
		{"id": "wolf", "class": "rifle", "name": "Wolf", "slot": "primary", "team": "T", "price": 2700, "kill_reward": 300,
			"info": "Sturmgewehr der Terroristen. Ein Kopftreffer reicht – auch mit Helm.",
			"damage": 36.0, "armor_pen": 0.775, "range_mod": 0.98, "cycle": 0.10, "auto": true,
			"mag": 30, "reserve": 90, "reload": 2.45, "draw": 1.1, "speed": 5.46,
			"spread_stand": 0.20, "spread_crouch": 0.14, "spread_move": 7.0, "spread_air": 10.0,
			"spread_fire": 0.42, "spread_recover": 0.36,
			"rise": 7.6, "rise_k": 5.0, "sway": 2.6, "sway_start": 8, "sway_freq": 0.42, "punch": 0.5,
			"sound": "cs_shot_rifle_t", "pitch": 1.0},
		{"id": "luchs", "class": "rifle", "name": "Luchs", "slot": "primary", "team": "CT", "price": 3100, "kill_reward": 300,
			"info": "Sturmgewehr der Anti-Terror-Einheit. Ruhiger als der Wolf, etwas weniger Schaden.",
			"damage": 33.0, "armor_pen": 0.70, "range_mod": 0.97, "cycle": 0.09, "auto": true,
			"mag": 30, "reserve": 90, "reload": 3.1, "draw": 1.1, "speed": 5.72,
			"spread_stand": 0.16, "spread_crouch": 0.11, "spread_move": 6.0, "spread_air": 9.0,
			"spread_fire": 0.36, "spread_recover": 0.34,
			"rise": 6.2, "rise_k": 5.5, "sway": 1.9, "sway_start": 8, "sway_freq": 0.46, "punch": 0.5,
			"sound": "cs_shot_rifle_ct", "pitch": 1.0},
		{"id": "adler", "class": "sniper", "name": "Adler", "slot": "primary", "team": "", "price": 4750, "kill_reward": 100,
			"info": "Schweres Scharfschützengewehr, Zielfernrohr 4-fach (LT). Ein Treffer am Körper reicht. 100\u00a0$ je Abschuss.",
			"damage": 115.0, "armor_pen": 0.975, "range_mod": 0.99, "cycle": 1.46, "auto": false,
			"mag": 5, "reserve": 30, "reload": 3.6, "draw": 1.25, "speed": 5.08,
			"bolt": true,
			"spread_stand": 5.0, "spread_crouch": 4.5, "spread_move": 9.0, "spread_air": 14.0,
			"spread_scoped": 0.03, "spread_scoped_move": 5.5,
			"spread_fire": 0.0, "spread_recover": 0.3,
			"rise": 4.0, "rise_k": 0.6, "sway": 0.0, "sway_start": 1, "sway_freq": 1.0, "punch": 0.8,
			"sound": "cs_shot_sniper", "pitch": 1.0},
		# --- weitere Pistolen ----------------------------------------------------------------
		{"id": "hornisse", "class": "pistol", "name": "Hornisse 9", "slot": "secondary", "team": "T", "price": 500, "kill_reward": 300,
			"info": "Schnelle Pistole der Terroristen mit Magazin vor dem Abzug. Stark gegen Westen, ungenau im Laufen.",
			"damage": 33.0, "armor_pen": 0.906, "range_mod": 0.83, "cycle": 0.12, "auto": false,
			"mag": 18, "reserve": 90, "reload": 2.5, "draw": 0.9, "speed": 6.10,
			"spread_stand": 0.40, "spread_crouch": 0.33, "spread_move": 3.4, "spread_air": 8.0,
			"spread_fire": 1.1, "spread_recover": 0.30,
			"rise": 3.4, "rise_k": 2.6, "sway": 0.9, "sway_start": 3, "sway_freq": 1.0, "punch": 0.55,
			"sound": "cs_shot_pistol", "pitch": 1.18},
		{"id": "otter", "class": "pistol", "name": "Otter 57", "slot": "secondary", "team": "CT", "price": 500, "kill_reward": 300,
			"info": "Pistole der Anti-Terror-Einheit mit 20 Schuss. Stark gegen Westen.",
			"damage": 32.0, "armor_pen": 0.91, "range_mod": 0.81, "cycle": 0.15, "auto": false,
			"mag": 20, "reserve": 100, "reload": 2.2, "draw": 0.9, "speed": 6.10,
			"spread_stand": 0.28, "spread_crouch": 0.23, "spread_move": 2.7, "spread_air": 7.0,
			"spread_fire": 1.1, "spread_recover": 0.30,
			"rise": 3.0, "rise_k": 2.5, "sway": 0.7, "sway_start": 3, "sway_freq": 0.9, "punch": 0.55,
			"sound": "cs_shot_pistol", "pitch": 1.0},
		# --- weitere Maschinenpistolen -----------------------------------------------------------
		{"id": "igel", "class": "smg", "name": "Igel 10", "slot": "primary", "team": "T", "price": 1050, "kill_reward": 600,
			"info": "Kleine Maschinenpistole der Terroristen. Sehr schnell, stark im Nahkampf. 600 $ je Abschuss.",
			"damage": 29.0, "armor_pen": 0.575, "range_mod": 0.80, "cycle": 0.075, "auto": true,
			"mag": 30, "reserve": 100, "reload": 2.6, "draw": 1.0, "speed": 6.10,
			"spread_stand": 0.75, "spread_crouch": 0.62, "spread_move": 1.4, "spread_air": 6.0,
			"spread_fire": 0.36, "spread_recover": 0.28,
			"rise": 4.6, "rise_k": 4.0, "sway": 1.9, "sway_start": 5, "sway_freq": 0.6, "punch": 0.5,
			"sound": "cs_shot_smg", "pitch": 1.12},
		{"id": "frettchen", "class": "smg", "name": "Frettchen 9", "slot": "primary", "team": "CT", "price": 1250, "kill_reward": 600,
			"info": "Maschinenpistole der Anti-Terror-Einheit. Ruhig und schnell. 600 $ je Abschuss.",
			"damage": 26.0, "armor_pen": 0.60, "range_mod": 0.87, "cycle": 0.07, "auto": true,
			"mag": 30, "reserve": 120, "reload": 2.1, "draw": 1.0, "speed": 6.10,
			"spread_stand": 0.50, "spread_crouch": 0.40, "spread_move": 1.3, "spread_air": 6.0,
			"spread_fire": 0.30, "spread_recover": 0.27,
			"rise": 3.9, "rise_k": 4.5, "sway": 1.3, "sway_start": 6, "sway_freq": 0.6, "punch": 0.5,
			"sound": "cs_shot_smg", "pitch": 1.06},
		{"id": "biber", "class": "smg", "name": "Biber 45", "slot": "primary", "team": "", "price": 1200, "kill_reward": 600,
			"info": "Schwere Maschinenpistole. Langsamer, aber mehr Schaden je Treffer. 600 $ je Abschuss.",
			"damage": 35.0, "armor_pen": 0.65, "range_mod": 0.75, "cycle": 0.09, "auto": true,
			"mag": 25, "reserve": 100, "reload": 3.5, "draw": 1.0, "speed": 5.84,
			"spread_stand": 0.55, "spread_crouch": 0.45, "spread_move": 1.7, "spread_air": 6.0,
			"spread_fire": 0.38, "spread_recover": 0.30,
			"rise": 4.8, "rise_k": 4.5, "sway": 1.6, "sway_start": 6, "sway_freq": 0.5, "punch": 0.5,
			"sound": "cs_shot_smg", "pitch": 0.88},
		# --- weitere Schrotflinten ---------------------------------------------------------------
		{"id": "eber", "class": "shotgun", "name": "Eber", "slot": "primary", "team": "T", "price": 1100, "kill_reward": 900,
			"info": "Abgesägte Schrotflinte der Terroristen. Breite Streuung, nur ganz nah tödlich. 900 $ je Abschuss.",
			"damage": 32.0, "pellets": 8, "pellet_spread": 4.8, "armor_pen": 0.75, "range_mod": 0.45,
			"cycle": 0.85, "auto": false, "mag": 7, "reserve": 32, "shell_reload": 0.5, "reload": 0.45,
			"draw": 1.0, "speed": 5.84,
			"spread_stand": 0.8, "spread_crouch": 0.7, "spread_move": 1.4, "spread_air": 4.0,
			"spread_fire": 1.0, "spread_recover": 0.5,
			"rise": 3.6, "rise_k": 1.0, "sway": 0.5, "sway_start": 1, "sway_freq": 1.0, "punch": 0.65,
			"sound": "cs_shot_shotgun", "pitch": 1.08},
		{"id": "grizzly", "class": "shotgun", "name": "Grizzly", "slot": "primary", "team": "CT", "price": 1300, "kill_reward": 900,
			"info": "Schrotflinte der Anti-Terror-Einheit mit Steckmagazin (5 Schuss, schnell nachgeladen). 900 $ je Abschuss.",
			"damage": 30.0, "pellets": 8, "pellet_spread": 2.8, "armor_pen": 0.75, "range_mod": 0.60,
			"cycle": 0.85, "auto": false, "mag": 5, "reserve": 32, "reload": 2.5,
			"draw": 1.0, "speed": 5.84,
			"spread_stand": 0.6, "spread_crouch": 0.5, "spread_move": 1.6, "spread_air": 4.0,
			"spread_fire": 1.0, "spread_recover": 0.5,
			"rise": 3.4, "rise_k": 1.0, "sway": 0.4, "sway_start": 1, "sway_freq": 1.0, "punch": 0.6,
			"sound": "cs_shot_shotgun", "pitch": 0.94},
		{"id": "bulle", "class": "shotgun", "name": "Bulle", "slot": "primary", "team": "", "price": 2000, "kill_reward": 900,
			"info": "Selbstladende Schrotflinte: Feuer, solange RT gehalten wird. 900 $ je Abschuss.",
			"damage": 20.0, "pellets": 6, "pellet_spread": 3.6, "armor_pen": 0.80, "range_mod": 0.70,
			"cycle": 0.35, "auto": true, "mag": 7, "reserve": 32, "shell_reload": 0.4, "reload": 0.45,
			"draw": 1.0, "speed": 5.59,
			"spread_stand": 0.7, "spread_crouch": 0.6, "spread_move": 1.6, "spread_air": 4.0,
			"spread_fire": 0.6, "spread_recover": 0.4,
			"rise": 4.0, "rise_k": 2.0, "sway": 0.8, "sway_start": 2, "sway_freq": 0.9, "punch": 0.6,
			"sound": "cs_shot_shotgun", "pitch": 1.14},
		# --- weitere Sturmgewehre ----------------------------------------------------------------
		{"id": "schakal", "class": "rifle", "name": "Schakal", "slot": "primary", "team": "T", "price": 1800, "kill_reward": 300,
			"info": "Günstiges Sturmgewehr der Terroristen mit 35 Schuss. Weniger genau als der Wolf.",
			"damage": 30.0, "armor_pen": 0.775, "range_mod": 0.98, "cycle": 0.09, "auto": true,
			"mag": 35, "reserve": 90, "reload": 3.0, "draw": 1.1, "speed": 5.84,
			"spread_stand": 0.30, "spread_crouch": 0.22, "spread_move": 6.5, "spread_air": 10.0,
			"spread_fire": 0.44, "spread_recover": 0.36,
			"rise": 6.8, "rise_k": 5.0, "sway": 2.4, "sway_start": 8, "sway_freq": 0.45, "punch": 0.5,
			"sound": "cs_shot_rifle_t", "pitch": 1.08},
		{"id": "puma", "class": "rifle", "name": "Puma", "slot": "primary", "team": "CT", "price": 2050, "kill_reward": 300,
			"info": "Günstiges Sturmgewehr der Anti-Terror-Einheit mit 25 Schuss.",
			"damage": 30.0, "armor_pen": 0.70, "range_mod": 0.96, "cycle": 0.09, "auto": true,
			"mag": 25, "reserve": 90, "reload": 3.3, "draw": 1.1, "speed": 5.84,
			"spread_stand": 0.26, "spread_crouch": 0.19, "spread_move": 6.0, "spread_air": 9.5,
			"spread_fire": 0.40, "spread_recover": 0.34,
			"rise": 6.4, "rise_k": 5.0, "sway": 2.1, "sway_start": 8, "sway_freq": 0.47, "punch": 0.5,
			"sound": "cs_shot_rifle_ct", "pitch": 1.08},
		{"id": "gepard", "class": "rifle", "name": "Gepard", "slot": "primary", "team": "T", "price": 3000, "kill_reward": 300,
			"info": "Präzises Sturmgewehr der Terroristen. Durchschlägt Westen fast ganz, aber schwerer.",
			"damage": 30.0, "armor_pen": 1.0, "range_mod": 0.98, "cycle": 0.09, "auto": true,
			"mag": 30, "reserve": 90, "reload": 2.8, "draw": 1.1, "speed": 5.33,
			"spread_stand": 0.15, "spread_crouch": 0.11, "spread_move": 7.0, "spread_air": 10.0,
			"spread_fire": 0.40, "spread_recover": 0.36,
			"rise": 7.0, "rise_k": 5.5, "sway": 2.2, "sway_start": 8, "sway_freq": 0.44, "punch": 0.5,
			"sound": "cs_shot_rifle_t", "pitch": 0.92},
		{"id": "uhu", "class": "rifle", "name": "Uhu", "slot": "primary", "team": "CT", "price": 3300, "kill_reward": 300,
			"info": "Präzises Sturmgewehr der Anti-Terror-Einheit. Ruhig, durchschlägt Westen gut.",
			"damage": 28.0, "armor_pen": 0.90, "range_mod": 0.98, "cycle": 0.09, "auto": true,
			"mag": 30, "reserve": 90, "reload": 3.8, "draw": 1.1, "speed": 5.59,
			"spread_stand": 0.14, "spread_crouch": 0.10, "spread_move": 6.5, "spread_air": 9.5,
			"spread_fire": 0.36, "spread_recover": 0.34,
			"rise": 6.0, "rise_k": 5.5, "sway": 1.8, "sway_start": 8, "sway_freq": 0.46, "punch": 0.5,
			"sound": "cs_shot_rifle_ct", "pitch": 0.92},
		# --- Maschinengewehre ----------------------------------------------------------------
		{"id": "nashorn", "class": "mg", "name": "Nashorn", "slot": "primary", "team": "", "price": 1700, "kill_reward": 300,
			"info": "Leichtes Maschinengewehr mit 150 Schuss. Erst wild, im Dauerfeuer ruhiger. Sehr langsam.",
			"damage": 35.0, "armor_pen": 0.71, "range_mod": 0.97, "cycle": 0.075, "auto": true,
			"mag": 150, "reserve": 300, "reload": 5.7, "draw": 1.3, "speed": 4.70,
			"spread_stand": 1.1, "spread_crouch": 0.9, "spread_move": 8.0, "spread_air": 12.0,
			"spread_fire": 0.30, "spread_recover": 0.45,
			"rise": 6.5, "rise_k": 4.0, "sway": 2.0, "sway_start": 6, "sway_freq": 0.35, "punch": 0.45,
			"sound": "cs_shot_rifle_ct", "pitch": 0.82},
		{"id": "elch", "class": "mg", "name": "Elch", "slot": "primary", "team": "", "price": 3200, "kill_reward": 300,
			"info": "Maschinengewehr mit 75 Schuss. Genauer als das Nashorn, kräftig gegen Westen.",
			"damage": 32.0, "armor_pen": 0.78, "range_mod": 0.97, "cycle": 0.08, "auto": true,
			"mag": 75, "reserve": 225, "reload": 4.5, "draw": 1.3, "speed": 4.95,
			"spread_stand": 0.6, "spread_crouch": 0.48, "spread_move": 8.0, "spread_air": 12.0,
			"spread_fire": 0.36, "spread_recover": 0.40,
			"rise": 7.2, "rise_k": 5.0, "sway": 2.2, "sway_start": 7, "sway_freq": 0.38, "punch": 0.5,
			"sound": "cs_shot_rifle_t", "pitch": 0.84},
		{"id": "bueffel", "class": "mg", "name": "Büffel", "slot": "primary", "team": "", "price": 5200, "kill_reward": 300,
			"info": "Schweres Maschinengewehr mit 100 Schuss. Viel Schaden auf Entfernung, sehr langsam.",
			"damage": 32.0, "armor_pen": 0.80, "range_mod": 0.97, "cycle": 0.08, "auto": true,
			"mag": 100, "reserve": 200, "reload": 5.7, "draw": 1.4, "speed": 4.95,
			"spread_stand": 0.5, "spread_crouch": 0.40, "spread_move": 8.5, "spread_air": 12.0,
			"spread_fire": 0.34, "spread_recover": 0.40,
			"rise": 7.6, "rise_k": 5.0, "sway": 2.4, "sway_start": 7, "sway_freq": 0.36, "punch": 0.5,
			"sound": "cs_shot_rifle_t", "pitch": 0.76},
		# --- weitere Scharfschützengewehre ----------------------------------------------------------
		{"id": "sperber", "class": "sniper", "name": "Sperber", "slot": "primary", "team": "", "price": 1700, "kill_reward": 300,
			"info": "Leichtes Scharfschützengewehr, Zielfernrohr 4-fach (LT). Kopftreffer tödlich, schnell zu Fuß.",
			"damage": 88.0, "armor_pen": 0.85, "range_mod": 0.98, "cycle": 1.25, "auto": false, "bolt": true,
			"mag": 10, "reserve": 90, "reload": 3.7, "draw": 1.1, "speed": 5.84,
			"spread_stand": 3.0, "spread_crouch": 2.6, "spread_move": 7.0, "spread_air": 4.0,
			"spread_scoped": 0.06, "spread_scoped_move": 4.0,
			"spread_fire": 0.0, "spread_recover": 0.3,
			"rise": 3.0, "rise_k": 0.6, "sway": 0.0, "sway_start": 1, "sway_freq": 1.0, "punch": 0.7,
			"sound": "cs_shot_sniper", "pitch": 1.15},
		{"id": "kondor", "class": "sniper", "name": "Kondor", "slot": "primary", "team": "T", "price": 5000, "kill_reward": 300,
			"info": "Selbstladendes Scharfschützengewehr der Terroristen, Zielfernrohr 4-fach (LT). Schnelle Schussfolge.",
			"damage": 80.0, "armor_pen": 0.825, "range_mod": 0.98, "cycle": 0.25, "auto": false,
			"mag": 20, "reserve": 90, "reload": 4.7, "draw": 1.3, "speed": 5.33,
			"spread_stand": 4.0, "spread_crouch": 3.6, "spread_move": 8.5, "spread_air": 13.0,
			"spread_scoped": 0.08, "spread_scoped_move": 5.0,
			"spread_fire": 0.6, "spread_recover": 0.35,
			"rise": 3.0, "rise_k": 1.2, "sway": 0.6, "sway_start": 2, "sway_freq": 0.9, "punch": 0.6,
			"sound": "cs_shot_sniper", "pitch": 1.05},
		{"id": "bussard", "class": "sniper", "name": "Bussard", "slot": "primary", "team": "CT", "price": 5000, "kill_reward": 300,
			"info": "Selbstladendes Scharfschützengewehr der Anti-Terror-Einheit, Zielfernrohr 4-fach (LT). Schnelle Schussfolge.",
			"damage": 80.0, "armor_pen": 0.825, "range_mod": 0.98, "cycle": 0.25, "auto": false,
			"mag": 20, "reserve": 90, "reload": 3.1, "draw": 1.3, "speed": 5.33,
			"spread_stand": 4.0, "spread_crouch": 3.6, "spread_move": 8.5, "spread_air": 13.0,
			"spread_scoped": 0.08, "spread_scoped_move": 5.0,
			"spread_fire": 0.6, "spread_recover": 0.35,
			"rise": 3.0, "rise_k": 1.2, "sway": 0.6, "sway_start": 2, "sway_freq": 0.9, "punch": 0.6,
			"sound": "cs_shot_sniper", "pitch": 0.97},
		# --- Granaten -------------------------------------------------------------------
		{"id": "he", "name": "HE-Granate", "slot": "grenade", "team": "", "price": 300, "kill_reward": 300,
			"info": "Splittergranate: bis 98 Schaden im Umkreis von 8 m (Rüstung halbiert).",
			"max": 1, "damage": 98.0, "radius": 8.0, "draw": 0.6, "speed": 6.10},
		{"id": "blend", "name": "Blendgranate", "slot": "grenade", "team": "", "price": 200, "kill_reward": 300,
			"info": "Blendet alle, die zur Explosion schauen – bis zu 5 Sekunden. Höchstens 2.",
			"max": 2, "draw": 0.6, "speed": 6.10},
		{"id": "rauch", "name": "Rauchgranate", "slot": "grenade", "team": "", "price": 300, "kill_reward": 300,
			"info": "Rauchwolke (Durchmesser 7,5 m) für 18 Sekunden – niemand sieht hindurch.",
			"max": 1, "draw": 0.6, "speed": 6.10},
		# --- Ausrüstung -----------------------------------------------------------------
		{"id": "weste", "name": "Weste", "slot": "gear", "team": "", "price": 650,
			"info": "Kevlarweste: 100 Rüstung für Brust und Bauch."},
		{"id": "helm", "name": "Weste + Helm", "slot": "gear", "team": "", "price": 1000,
			"info": "Weste und Helm (schützt den Kopf). Mit voller Weste kostet der Helm 350\u00a0$."},
		{"id": "kit", "name": "Entschärfer", "slot": "gear", "team": "CT", "price": 400,
			"info": "Halbiert die Zeit zum Entschärfen (5 statt 10 Sekunden)."},
	]
	for d: Dictionary in all:
		_defs[d["id"]] = d


static func get_def(id: String) -> Dictionary:
	_ensure()
	return _defs.get(id, {})


static func has(id: String) -> bool:
	_ensure()
	return _defs.has(id)


static func all_ids() -> Array:
	_ensure()
	return _defs.keys()


## Startpistole je Seite.
static func default_pistol(team: int) -> String:
	return "marder" if team == CSTeam.T else "falke"


## Einträge des Kaufmenüs je Reiter für eine Seite (Waffen der anderen Seite fehlen).
## Waffen-Reiter sortiert nach Preis; jede Seite sieht in jedem Waffen-Reiter mindestens 3 Waffen.
static func shop_items(tab: int, team: int) -> Array:
	_ensure()
	var side := "T" if team == CSTeam.T else "CT"
	var ids: Array = []
	if tab >= 0 and tab < TAB_CLASS.size():
		for id: String in _defs:
			if str(_defs[id].get("class", "")) == TAB_CLASS[tab]:
				ids.append(id)
		ids.sort_custom(func(a: String, b: String) -> bool:
			var pa := int(_defs[a]["price"])
			var pb := int(_defs[b]["price"])
			return pa < pb if pa != pb else a < b)
	elif tab == TAB_CLASS.size():
		ids = ["weste", "helm", "kit"]
	elif tab == TAB_CLASS.size() + 1:
		ids = ["he", "blend", "rauch"]
	var out: Array = []
	for id: String in ids:
		var t: String = get_def(id).get("team", "")
		if t == "" or t == side:
			out.append(id)
	return out


## Waffen einer Klasse, die eine Seite kaufen kann (nach Preis).
static func class_items(cls: String, team: int) -> Array:
	var tab := TAB_CLASS.find(cls)
	return shop_items(tab, team) if tab >= 0 else []


## Klasse einer Waffe ("pistol", "smg", "shotgun", "rifle", "mg", "sniper"), sonst "".
static func weapon_class(id: String) -> String:
	return str(get_def(id).get("class", ""))


## Zielwerte (siehe AIM) für eine Waffe; leer, wenn man mit ihr nicht zielen kann.
static func aim(id: String) -> Dictionary:
	return AIM.get(weapon_class(id), {})


## Vergrößerung beim Zielen (1,0 = keine).
static func zoom(id: String) -> float:
	return float(aim(id).get("zoom", 1.0))


## Sichtfeld (senkrecht, Grad) beim Zielen mit Vergrößerung z – Bild z-fach größer.
static func zoomed_fov(base_fov: float, z: float) -> float:
	if z <= 1.0:
		return base_fov
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov) * 0.5) / z))


## Rückstoßverlauf (Grad, x = seitlich, y = nach oben) für Schuss Nr. i (0 = erster Schuss).
## Steigt zuerst gleichmäßig an und pendelt dann seitlich (wie ein Sprühmuster).
static func recoil(id: String, i: float) -> Vector2:
	var d := get_def(id)
	if d.is_empty() or not d.has("rise"):
		return Vector2.ZERO
	var rise := float(d["rise"])
	var k := maxf(float(d["rise_k"]), 0.01)
	var y := rise * (1.0 - exp(-i / k))
	var x := 0.0
	var s := float(d["sway_start"])
	if i > s:
		var t := i - s
		# erst nach rechts, dann pendelnd – Amplitude wächst in den ersten Schwüngen
		x = float(d["sway"]) * sin(t * float(d["sway_freq"])) * minf(1.0, t / 3.0)
	return Vector2(x, y)


## Schaden nach Entfernung (ohne Trefferzone und Rüstung).
static func damage_at(id: String, dist: float) -> float:
	var d := get_def(id)
	return float(d.get("damage", 0.0)) * pow(float(d.get("range_mod", 1.0)), dist / UNIT_500)


## Rüstung wie in klassischen Taktik-Shootern: [Schaden für Leben, Abzug an Rüstung].
## armor_pen: Anteil des Schadens, der bei Rüstung durchgeht; die Rüstung verliert die Hälfte des Rests.
## Reicht die Rüstung nicht, geht der ungedeckte Teil aufs Leben.
static func apply_armor(damage: float, hit: int, armor: float, helmet: bool, armor_pen: float) -> Vector2:
	var protected := false
	if hit == Hit.HEAD:
		protected = helmet and armor > 0.0
	elif hit == Hit.CHEST or hit == Hit.STOMACH:
		protected = armor > 0.0
	if not protected:
		return Vector2(damage, 0.0)
	var health_dmg := damage * armor_pen
	var armor_dmg := (damage - health_dmg) * 0.5
	if armor_dmg > armor:
		armor_dmg = armor
		health_dmg = damage - armor * 2.0
	return Vector2(health_dmg, armor_dmg)


## Preis eines Ausrüstungsteils für einen Spieler (Helm mit voller Weste: 350 $).
static func price_for(id: String, armor: float, helmet: bool) -> int:
	var d := get_def(id)
	var p := int(d.get("price", 0))
	if id == "helm":
		if helmet and armor >= 100.0:
			return 0
		if armor >= 100.0:
			return 350
	return p


## Geschwindigkeit in m/s für eine Waffe (beim Zielen langsamer, je nach Klasse).
static func move_speed(id: String, aimed := false) -> float:
	var d := get_def(id)
	var s := float(d.get("speed", 6.1))
	if aimed:
		s *= float(aim(id).get("speed", 1.0))
	return s


static func display_name(id: String) -> String:
	return str(get_def(id).get("name", id))
