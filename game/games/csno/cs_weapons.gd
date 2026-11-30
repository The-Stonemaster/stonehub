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
const SHOP_TABS := ["Pistolen", "MP & Schrot", "Gewehre", "Ausrüstung", "Granaten"]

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
		{"id": "marder", "name": "Marder 18", "slot": "secondary", "team": "T", "price": 200, "kill_reward": 300,
			"info": "Standardpistole der Terroristen. Großes Magazin, wenig Schaden.",
			"damage": 30.0, "armor_pen": 0.47, "range_mod": 0.85, "cycle": 0.15, "auto": false,
			"mag": 20, "reserve": 120, "reload": 2.2, "draw": 0.9, "speed": 6.10,
			"spread_stand": 0.32, "spread_crouch": 0.26, "spread_move": 2.6, "spread_air": 7.0,
			"spread_fire": 1.0, "spread_recover": 0.30,
			"rise": 2.6, "rise_k": 2.5, "sway": 0.6, "sway_start": 3, "sway_freq": 0.9, "punch": 0.55,
			"sound": "cs_shot_pistol", "pitch": 1.08},
		{"id": "falke", "name": "Falke 12", "slot": "secondary", "team": "CT", "price": 200, "kill_reward": 300,
			"info": "Standardpistole der Anti-Terror-Einheit. Präzise, kleines Magazin.",
			"damage": 35.0, "armor_pen": 0.505, "range_mod": 0.91, "cycle": 0.17, "auto": false,
			"mag": 12, "reserve": 24, "reload": 2.2, "draw": 0.9, "speed": 6.10,
			"spread_stand": 0.22, "spread_crouch": 0.18, "spread_move": 2.3, "spread_air": 7.0,
			"spread_fire": 1.2, "spread_recover": 0.32,
			"rise": 2.8, "rise_k": 2.5, "sway": 0.5, "sway_start": 3, "sway_freq": 0.8, "punch": 0.55,
			"sound": "cs_shot_pistol", "pitch": 0.94},
		{"id": "kobra", "name": "Kobra .50", "slot": "secondary", "team": "", "price": 700, "kill_reward": 300,
			"info": "Schwere Pistole. Ein Kopftreffer reicht – auch mit Helm.",
			"damage": 63.0, "armor_pen": 0.932, "range_mod": 0.81, "cycle": 0.225, "auto": false,
			"mag": 7, "reserve": 35, "reload": 2.2, "draw": 1.0, "speed": 5.84,
			"spread_stand": 0.28, "spread_crouch": 0.22, "spread_move": 4.2, "spread_air": 9.0,
			"spread_fire": 3.6, "spread_recover": 0.42,
			"rise": 5.5, "rise_k": 1.4, "sway": 1.0, "sway_start": 1, "sway_freq": 1.4, "punch": 0.6,
			"sound": "cs_shot_heavy", "pitch": 1.0},
		# --- MP & Schrot --------------------------------------------------------------------
		{"id": "wiesel", "name": "Wiesel MP", "slot": "primary", "team": "", "price": 1250, "kill_reward": 600,
			"info": "Maschinenpistole. Schnell, auch im Laufen brauchbar. 600\u00a0$ je Abschuss.",
			"damage": 26.0, "armor_pen": 0.60, "range_mod": 0.87, "cycle": 0.07, "auto": true,
			"mag": 30, "reserve": 120, "reload": 2.1, "draw": 1.0, "speed": 6.10,
			"spread_stand": 0.55, "spread_crouch": 0.45, "spread_move": 1.5, "spread_air": 6.0,
			"spread_fire": 0.32, "spread_recover": 0.28,
			"rise": 4.2, "rise_k": 4.5, "sway": 1.5, "sway_start": 6, "sway_freq": 0.55, "punch": 0.5,
			"sound": "cs_shot_smg", "pitch": 1.0},
		{"id": "keiler", "name": "Keiler", "slot": "primary", "team": "", "price": 1050, "kill_reward": 900,
			"info": "Schrotflinte, 9 Schrotkugeln je Schuss. Nur auf kurze Entfernung. 900\u00a0$ je Abschuss.",
			"damage": 26.0, "pellets": 9, "pellet_spread": 3.4, "armor_pen": 0.50, "range_mod": 0.70,
			"cycle": 0.88, "auto": false, "mag": 8, "reserve": 32, "shell_reload": 0.5, "reload": 0.45,
			"draw": 1.0, "speed": 5.59,
			"spread_stand": 0.6, "spread_crouch": 0.5, "spread_move": 1.6, "spread_air": 4.0,
			"spread_fire": 1.0, "spread_recover": 0.5,
			"rise": 3.2, "rise_k": 1.0, "sway": 0.4, "sway_start": 1, "sway_freq": 1.0, "punch": 0.6,
			"sound": "cs_shot_shotgun", "pitch": 1.0},
		# --- Gewehre --------------------------------------------------------------------
		{"id": "wolf", "name": "Wolf", "slot": "primary", "team": "T", "price": 2700, "kill_reward": 300,
			"info": "Sturmgewehr der Terroristen. Ein Kopftreffer reicht – auch mit Helm.",
			"damage": 36.0, "armor_pen": 0.775, "range_mod": 0.98, "cycle": 0.10, "auto": true,
			"mag": 30, "reserve": 90, "reload": 2.45, "draw": 1.1, "speed": 5.46,
			"spread_stand": 0.20, "spread_crouch": 0.14, "spread_move": 7.0, "spread_air": 10.0,
			"spread_fire": 0.42, "spread_recover": 0.36,
			"rise": 7.6, "rise_k": 5.0, "sway": 2.6, "sway_start": 8, "sway_freq": 0.42, "punch": 0.5,
			"sound": "cs_shot_rifle_t", "pitch": 1.0},
		{"id": "luchs", "name": "Luchs", "slot": "primary", "team": "CT", "price": 3100, "kill_reward": 300,
			"info": "Sturmgewehr der Anti-Terror-Einheit. Ruhiger als der Wolf, etwas weniger Schaden.",
			"damage": 33.0, "armor_pen": 0.70, "range_mod": 0.97, "cycle": 0.09, "auto": true,
			"mag": 30, "reserve": 90, "reload": 3.1, "draw": 1.1, "speed": 5.72,
			"spread_stand": 0.16, "spread_crouch": 0.11, "spread_move": 6.0, "spread_air": 9.0,
			"spread_fire": 0.36, "spread_recover": 0.34,
			"rise": 6.2, "rise_k": 5.5, "sway": 1.9, "sway_start": 8, "sway_freq": 0.46, "punch": 0.5,
			"sound": "cs_shot_rifle_ct", "pitch": 1.0},
		{"id": "adler", "name": "Adler", "slot": "primary", "team": "", "price": 4750, "kill_reward": 100,
			"info": "Scharfschützengewehr mit Zielfernrohr (LT halten). Ein Treffer am Körper reicht. 100\u00a0$ je Abschuss.",
			"damage": 115.0, "armor_pen": 0.975, "range_mod": 0.99, "cycle": 1.46, "auto": false,
			"mag": 5, "reserve": 30, "reload": 3.6, "draw": 1.25, "speed": 5.08, "scoped_speed": 2.54,
			"zoom_fov": 24.0, "scope_time": 0.18,
			"spread_stand": 5.0, "spread_crouch": 4.5, "spread_move": 9.0, "spread_air": 14.0,
			"spread_scoped": 0.03, "spread_scoped_move": 5.5,
			"spread_fire": 0.0, "spread_recover": 0.3,
			"rise": 4.0, "rise_k": 0.6, "sway": 0.0, "sway_start": 1, "sway_freq": 1.0, "punch": 0.8,
			"sound": "cs_shot_sniper", "pitch": 1.0},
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
static func shop_items(tab: int, team: int) -> Array:
	var side := "T" if team == CSTeam.T else "CT"
	var ids: Array = []
	match tab:
		0: ids = ["marder", "falke", "kobra"]
		1: ids = ["wiesel", "keiler"]
		2: ids = ["wolf", "luchs", "adler"]
		3: ids = ["weste", "helm", "kit"]
		4: ids = ["he", "blend", "rauch"]
	var out: Array = []
	for id: String in ids:
		var t: String = get_def(id).get("team", "")
		if t == "" or t == side:
			out.append(id)
	return out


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


## Geschwindigkeit in m/s für eine Waffe (Zielfernrohr: langsamer).
static func move_speed(id: String, scoped := false) -> float:
	var d := get_def(id)
	if scoped and d.has("scoped_speed"):
		return float(d["scoped_speed"])
	return float(d.get("speed", 6.1))


static func display_name(id: String) -> String:
	return str(get_def(id).get("name", id))
