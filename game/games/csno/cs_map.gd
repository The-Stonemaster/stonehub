class_name CSMap
extends Node3D
## Karte „Oase“: kompaktes Wüstendorf mit einem Bombenplatz (wie kompakte Karten für kleine Teams).
## Alles im Code erzeugt. Aus denselben Daten entstehen Darstellung, Kollision, Navigation und Radar.
##
## Koordinaten in Metern: x nach Osten, z nach Süden, y nach oben. Norden = −z (Blick der T beim Start).
##   CT-Spawn (Nordwesten, Höhe 1) – Bombenplatz A (Norden, Höhe 1) – Ecke (Nordosten, Höhe 1)
##   Hof (Westen) mit Treppe hoch zum Platz und CT-Gang hoch zum CT-Spawn
##   Tunnel (Westen, überdacht, mit Kammer) – Mitte (Verbindung Hof ↔ Gasse unter dem Platz)
##   Gasse (Osten, lang, mit Tor) mit Rampe hoch zur Ecke – T-Spawn (Süden)

const MIN := Vector2(-2.0, -2.0)      ## Ecke des Navigations-/Radarbereichs (x, z)
const SIZE := Vector2(58.0, 88.0)     ## Größe des Bereichs (x, z)
const CELL := 0.5                     ## Navigationsraster
const PLATEAU := 1.0                  ## Höhe von Platz, Ecke und CT-Spawn

const C_SAND := Color8(196, 166, 120)
const C_SAND_DARK := Color8(170, 142, 100)
const C_STONE := Color8(184, 170, 142)
const C_TILE := Color8(164, 136, 104)
const C_DIRT := Color8(124, 104, 80)
const C_PLASTER := [Color8(222, 202, 162), Color8(212, 180, 130), Color8(226, 212, 184), Color8(196, 148, 102),
	Color8(214, 188, 148), Color8(204, 166, 116)]
const C_BASE := Color8(150, 128, 98)
const C_WOOD := Color8(150, 104, 62)
const C_WOOD_DARK := Color8(104, 70, 42)
const C_WINDOW := Color8(46, 40, 36)
const C_SHUTTER := [Color8(70, 118, 150), Color8(86, 132, 92), Color8(160, 82, 60)]
const C_CLOTH := [Color8(190, 70, 56), Color8(60, 120, 160), Color8(220, 170, 60), Color8(90, 140, 90)]

## Begehbare Flächen: {x0, z0, x1, z1, y0, y1, axis ("" flach, "z" Rampe entlang z), kind}
var floors: Array[Dictionary] = []
## Feste Quader: {lo, hi, kind, col, nav (blockiert Navigation)}
var solids: Array[Dictionary] = []
## Nur Darstellung: [kind, Parameter …]
var decor: Array = []
## Benannte Orte für Bots: name → {pos: Vector3, look: Vector3 (Blickziel) }
var spots := {}
## Zonen für Namen in der Anzeige: [Rect2 (x, z, w, d), Name]
var zones: Array = []

var spawns := [[], []]                         ## je Seite: [{pos, yaw}]
var buy_zones := [Rect2(), Rect2()]
var plant_zone := Rect2(24.0, 6.0, 14.0, 13.0)
var plant_center := Vector3(31.0, PLATEAU, 12.5)
var nav: CSNav
var radar: Image
var body: StaticBody3D

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Karte"
	_define()


# --- Aufbau der Karte ---------------------------------------------------------------------

func _define() -> void:
	_rng.seed = 4711
	# Grundfläche (Höhe 0) unter allem
	floors.append({"x0": -8.0, "z0": -8.0, "x1": 64.0, "z1": 94.0, "y0": 0.0, "y1": 0.0, "axis": "", "kind": "none"})
	# Straßenbeläge (nur Darstellung, Höhe 0)
	_ground(4, 28, 24, 42, "sand")         # Hof
	_ground(24, 36, 44, 42, "tile")        # Mitte
	_ground(7, 62, 12, 72, "dirt")         # Tunnel Süd
	_ground(7, 54, 17.5, 62, "dirt")       # Tunnelkammer
	_ground(12.5, 42, 17.5, 54, "dirt")    # Tunnel Nord
	_ground(44, 28, 54, 72, "sand")        # Gasse
	_ground(4, 72, 54, 84, "sand")         # T-Spawn
	# Erhöhte Flächen (Höhe 1)
	_plateau(4, 2, 16, 20, "tile")         # CT-Spawn
	_plateau(16, 2, 44, 28, "stone")       # Bombenplatz A
	_plateau(44, 8, 54, 20, "stone")       # Ecke
	# Rampen (hoch nach Norden)
	_ramp(44, 20, 54, 28, PLATEAU, 0.0, "sand")    # Gasse → Ecke
	_ramp(4, 20, 10, 28, PLATEAU, 0.0, "tile")     # CT-Gang
	_ramp(16, 28, 22, 32, PLATEAU, 0.0, "steps")   # Treppe Hof → Platz

	# --- Außenmauern (hohe Häuser) --------------------------------------------------------
	_building(-6, -6, 62, 2, 0.0, 9.0, 0, false)            # Norden
	_building(-6, 2, 4, 92, 0.0, 8.5, 1, false)             # Westen
	_building(54, -6, 62, 92, 0.0, 8.0, 2, false)           # Osten
	_building(4, 84, 54, 92, 0.0, 7.0, 3, false)            # Süden
	_building(44, 2, 54, 8, PLATEAU, 7.5, 4)                # Eckhaus (Nordosten)

	# --- Innere Blöcke --------------------------------------------------------------------
	_building(10, 20, 16, 28, 0.0, 6.5, 5)                  # Wachhaus zwischen CT-Gang und Treppe
	_building(22, 28, 44, 36, 0.0, 6.0, 1)                  # Haus unter dem Platz
	_building(17.5, 42, 30, 54, 0.0, 7.0, 2)                # Markthalle Nord
	_building(30, 42, 44, 54, 0.0, 6.0, 0)                  # Wohnhaus
	_building(17.5, 54, 32, 64, 0.0, 6.5, 3)                # Speicher
	_building(32, 54, 44, 64, 0.0, 8.0, 4)                  # Turmhaus
	_building(12, 64, 44, 72, 0.0, 5.5, 5)                  # Häuserzeile am T-Spawn
	_building(12, 62, 17.5, 64, 0.0, 6.0, 1)                # Tunnel Ostwand (Süd)
	_building(4, 54, 7, 72, 0.0, 6.0, 3, false)             # Tunnel Westwand
	_building(4, 42, 12.5, 54, 0.0, 6.0, 0)                 # Block zwischen Hof und Tunnelkammer
	_solid(Vector3(7, 3.2, 46), Vector3(17.5, 3.9, 70), "roof", C_BASE)    # Tunneldach
	_solid(Vector3(10.8, 0.0, 57.0), Vector3(14.2, 3.2, 59.0), "pillar", C_PLASTER[3])   # Pfeiler in der Kammer (bricht die Sicht durch den Tunnel)
	_solid(Vector3(4, 0, 70), Vector3(7, 4.5, 72), "wall", C_PLASTER[3])   # Mauerecke am Tunneleingang

	# Mauer zwischen Platz und Gassenrampe (sonst Kante)
	_solid(Vector3(43.2, 0.0, 20), Vector3(44.0, 2.4, 28), "wall", C_PLASTER[4])
	# Platz-Ostseite: Mauer mit Durchgang zur Ecke (z 14–20)
	_solid(Vector3(43.0, PLATEAU, 8), Vector3(44.5, PLATEAU + 3.2, 14), "wall", C_PLASTER[0])
	# CT-Bogen: Mauer zwischen CT-Spawn und Platz mit 6 m Durchgang
	_solid(Vector3(15.2, PLATEAU, 2), Vector3(16.6, PLATEAU + 4.0, 8), "wall", C_PLASTER[2])
	_solid(Vector3(15.2, PLATEAU, 14), Vector3(16.6, PLATEAU + 4.0, 20), "wall", C_PLASTER[2])
	_solid(Vector3(15.2, PLATEAU + 3.0, 8), Vector3(16.6, PLATEAU + 4.0, 14), "lintel", C_PLASTER[2], false)
	# Mitteltür
	_solid(Vector3(33.4, 0, 36), Vector3(34.6, 3.4, 38.2), "wall", C_PLASTER[1])
	_solid(Vector3(33.4, 0, 40.6), Vector3(34.6, 3.4, 42), "wall", C_PLASTER[1])
	_solid(Vector3(33.4, 2.5, 38.2), Vector3(34.6, 3.4, 40.6), "lintel", C_PLASTER[1], false)
	decor.append(["door_open", Vector3(34.6, 0, 38.2), 1.2, 2.45, 0.6])
	# Gassentor (Öffnung im Westen) und Hofmauer davor (Durchgang im Osten): keine Sicht
	# von der Ecke durch die Gasse in den T-Spawn
	_solid(Vector3(44, 0, 55.4), Vector3(44.8, 4.6, 56.6), "wall", C_PLASTER[3])
	_solid(Vector3(48.0, 0, 55.4), Vector3(54, 4.6, 56.6), "wall", C_PLASTER[3])
	_solid(Vector3(44.8, 3.4, 55.4), Vector3(48.0, 4.6, 56.6), "lintel", C_PLASTER[3], false)
	decor.append(["door_open", Vector3(48.0, 0, 56.6), -1.6, 3.3, 1.4])
	_solid(Vector3(44, 0, 66.0), Vector3(50.4, 3.2, 67.0), "wall", C_PLASTER[1])

	# --- Deckung auf dem Bombenplatz ------------------------------------------------------
	var p := PLATEAU
	_crate(20.0, 8.0, 2.0, 1.2, p)                 # Kisten am CT-Bogen
	_crate(20.0, 10.0, 2.0, 1.2, p)
	_crate(20.2, 10.2, 1.6, 1.0, p + 1.2)
	_well(30.5, 13.0, p)                           # Brunnen
	_crate(37.0, 9.5, 2.2, 2.4, p)                 # Doppelkiste
	_crate(35.4, 10.3, 1.4, 1.0, p)
	_solid(Vector3(34.0, p, 21.8), Vector3(40.0, p + 1.05, 22.6), "lowwall", C_STONE)   # Mäuerchen
	_cart(25.0, 20.0, p, 0.0)                      # Karren
	_crate(40.6, 17.6, 1.8, 1.2, p)                # Kiste am Osteingang
	_barrel(42.2, 21.0, p)
	_barrel(42.6, 22.0, p)
	# Säulengang an der Nordwand des Platzes
	for x in [19.0, 23.0, 27.0, 35.0, 39.0]:
		_solid(Vector3(x - 0.3, p, 3.7), Vector3(x + 0.3, p + 3.2, 4.3), "pillar", C_PLASTER[2])
	_solid(Vector3(17.0, p + 3.2, 2.0), Vector3(41.5, p + 3.7, 4.6), "roof", C_BASE, false)
	# Geländer an der Westseite der Treppe
	_solid(Vector3(15.4, 0.0, 28.0), Vector3(16.0, 2.0, 31.6), "lowwall", C_STONE)
	_palm(18.5, 25.5, p)
	_palm(41.5, 25.0, p)
	decor.append(["site_mark", Vector3(31.0, p, 2.0)])
	# Ecke
	_crate(51.5, 11.0, 2.0, 1.3, p)
	_crate(46.0, 18.0, 1.4, 1.0, p)
	_barrel(52.6, 17.0, p)
	# CT-Spawn
	_solid(Vector3(8.0, p, 15.0), Vector3(12.0, p + 0.9, 15.8), "sandbag", Color8(170, 150, 108))
	_crate(5.0, 3.0, 1.8, 1.2, p)
	_crate(12.5, 3.5, 1.6, 1.6, p)
	_jeep(7.5, 6.0, p)
	# Hof
	_crate(13.0, 34.0, 2.0, 1.3, 0.0)
	_crate(14.6, 34.4, 1.2, 0.9, 0.0)
	_barrel(5.2, 40.6, 0.0)
	_barrel(6.0, 41.2, 0.0)
	_palm(21.0, 40.5, 0.0)
	_cart(5.0, 33.0, 0.0, PI * 0.5)
	# Mitte
	_crate(28.0, 36.2, 1.6, 1.3, 0.0)
	_crate(40.0, 40.4, 1.6, 1.0, 0.0)
	# Tunnelkammer
	_crate(15.6, 56.0, 1.6, 1.2, 0.0)
	_crate(8.2, 55.4, 1.4, 1.0, 0.0)
	# Gasse
	_car(46.6, 44.0, 0.0)
	_crate(52.4, 33.0, 1.8, 1.2, 0.0)
	_crate(52.6, 35.0, 1.4, 0.9, 0.0)
	_crate(45.4, 62.6, 1.8, 1.3, 0.0)
	_barrel(52.8, 50.0, 0.0)
	_barrel(53.0, 51.0, 0.0)
	_palm(52.6, 66.0, 0.0)
	# T-Spawn
	_truck(20.0, 78.0, 0.0)
	_crate(34.0, 76.0, 2.0, 1.3, 0.0)
	_crate(36.0, 76.4, 1.4, 1.0, 0.0)
	_barrel(42.0, 82.0, 0.0)
	_barrel(43.0, 82.6, 0.0)
	_palm(6.5, 81.5, 0.0)
	_palm(50.5, 81.0, 0.0)
	# Lampen im Tunnel
	for lp in [Vector3(15.0, 3.15, 48.0), Vector3(9.5, 3.15, 58.0), Vector3(9.5, 3.15, 66.0)]:
		decor.append(["lamp", lp])
	# Markisen, Kabel, Kulisse
	decor.append(["awning", Vector3(30.0, 4.2, 54.0), Vector3(6.0, 0, 0), 0])
	decor.append(["awning", Vector3(46.0, 3.0, 61.0), Vector3(0, 0, 3.0), 1])
	decor.append(["awning", Vector3(24.0, 3.2, 42.0), Vector3(5.0, 0, 0), 2])
	decor.append(["awning", Vector3(36.0, 2.8, 72.0), Vector3(5.0, 0, 0), 3])
	decor.append(["cable", Vector3(44.0, 5.0, 38.0), Vector3(54.0, 5.2, 41.0)])
	decor.append(["cable", Vector3(44.0, 5.5, 50.0), Vector3(54.0, 5.0, 47.0)])
	decor.append(["cable", Vector3(4.0, 5.0, 33.0), Vector3(16.0, 5.5, 36.0)])
	decor.append(["skyline"])

	# --- Zonen, Spawns, Kaufzonen ---------------------------------------------------------
	zones = [
		[Rect2(16, 2, 28, 26), "Bombenplatz A"], [Rect2(44, 8, 10, 12), "Ecke"], [Rect2(4, 2, 12, 18), "CT-Spawn"],
		[Rect2(4, 20, 6, 8), "CT-Gang"], [Rect2(16, 28, 6, 4), "Treppe"], [Rect2(4, 28, 20, 14), "Hof"],
		[Rect2(22, 36, 22, 6), "Mitte"], [Rect2(7, 42, 11, 30), "Tunnel"], [Rect2(44, 20, 10, 8), "Rampe"],
		[Rect2(44, 28, 10, 44), "Gasse"], [Rect2(4, 72, 50, 12), "T-Spawn"],
	]
	spawns[CSTeam.T] = [
		{"pos": Vector3(26.0, 0, 80.0), "yaw": 0.0}, {"pos": Vector3(30.0, 0, 81.0), "yaw": 0.0},
		{"pos": Vector3(34.0, 0, 80.0), "yaw": 0.0}]
	spawns[CSTeam.CT] = [
		{"pos": Vector3(8.0, PLATEAU, 10.0), "yaw": -PI * 0.5}, {"pos": Vector3(11.0, PLATEAU, 12.5), "yaw": -PI * 0.5},
		{"pos": Vector3(8.0, PLATEAU, 13.0), "yaw": -PI * 0.5}]
	buy_zones[CSTeam.T] = Rect2(4, 72, 50, 12)
	buy_zones[CSTeam.CT] = Rect2(4, 2, 12, 18)
	_define_spots()


## Benannte Orte (Bodenhöhe wird ergänzt). look = Punkt, auf den man dort schaut.
func _define_spots() -> void:
	var s := {
		# T-Wege
		"t_spawn": [30, 79, 30, 60], "t_west": [9.5, 76, 9.5, 60], "tunnel_s": [9.5, 66, 9.5, 56],
		"tunnel_k": [14.5, 59.5, 15, 46], "tunnel_n": [15, 46.5, 15, 36], "hof": [13, 37, 19, 30],
		"treppe_u": [19, 34, 19, 26], "treppe_o": [19, 25.5, 28, 14], "mitte_w": [25.5, 39, 34, 39],
		"mitte_tuer": [34, 39.4, 42, 39], "mitte_o": [42, 39, 49, 39], "t_ost": [48, 76, 52, 66],
		"gasse_s": [52.2, 69.5, 52, 62], "gasse_hof": [49.5, 61, 46.4, 56], "gassentor": [46.4, 55.8, 49, 40], "gasse_m": [49, 44, 49, 26],
		"gasse_n": [49, 30, 49, 16], "ecke": [49, 16, 40, 16], "site_ost": [42.4, 15.4, 30, 15],
		"site": [30, 18, 30, 10], "plant_1": [25.2, 12.5, 30, 18], "plant_2": [34.5, 15.5, 42, 17],
		"plant_3": [31, 8, 30, 18],
		# CT-Wege
		"ct_spawn": [10, 11, 20, 11], "ct_bogen": [17.5, 11, 30, 14], "ct_gang": [7, 24, 7, 34],
		"ct_gang_u": [7, 30, 15, 45],
		# Halteposten (CT) mit Blickziel
		"hold_gasse": [38.6, 13.4, 44, 17], "hold_ecke": [47, 9.6, 49, 50], "hold_treppe": [25, 22, 19, 28.5],
		"hold_hof": [8, 30.5, 15, 44], "hold_site": [28, 9, 30, 22], "hold_bogen": [19, 15, 19, 27],
		# Nach dem Legen (T)
		"pp_kisten": [21.5, 6.5, 32, 16], "pp_ecke": [50, 14.5, 40, 16], "pp_treppe": [19.5, 30.5, 19, 24],
		"pp_mitte": [26, 4.5, 31, 18],
	}
	for key: String in s:
		var v: Array = s[key]
		var pos := Vector3(v[0], 0.0, v[1])
		pos.y = height_at(pos.x, pos.z)
		var look := Vector3(v[2], 0.0, v[3])
		look.y = height_at(look.x, look.z) + 1.5
		spots[key] = {"pos": pos, "look": look}


func spot(key: String) -> Vector3:
	return spots[key]["pos"]


func spot_look(key: String) -> Vector3:
	return spots[key]["look"]


# --- Bausteine (Daten) ----------------------------------------------------------------------

func _ground(x0: float, z0: float, x1: float, z1: float, kind: String) -> void:
	floors.append({"x0": x0, "z0": z0, "x1": x1, "z1": z1, "y0": 0.0, "y1": 0.0, "axis": "", "kind": kind, "visual_only": true})


func _plateau(x0: float, z0: float, x1: float, z1: float, kind: String) -> void:
	floors.append({"x0": x0, "z0": z0, "x1": x1, "z1": z1, "y0": PLATEAU, "y1": PLATEAU, "axis": "", "kind": kind})


## Rampe entlang z: Höhe y_n am Nordrand (z0), y_s am Südrand (z1).
func _ramp(x0: float, z0: float, x1: float, z1: float, y_n: float, y_s: float, kind: String) -> void:
	floors.append({"x0": x0, "z0": z0, "x1": x1, "z1": z1, "y0": y_n, "y1": y_s, "axis": "z", "kind": kind})


func _solid(lo: Vector3, hi: Vector3, kind: String, col: Color, blocks_nav := true) -> Dictionary:
	var d := {"lo": lo, "hi": hi, "kind": kind, "col": col, "nav": blocks_nav}
	solids.append(d)
	return d


func _building(x0: float, z0: float, x1: float, z1: float, y0: float, h: float, style: int, windows := true) -> void:
	var d := _solid(Vector3(x0, y0, z0), Vector3(x1, y0 + h, z1), "building", C_PLASTER[style % C_PLASTER.size()])
	d["style"] = style
	d["windows"] = windows


func _crate(x: float, z: float, s: float, h: float, y0: float) -> void:
	_solid(Vector3(x - s / 2.0, y0, z - s / 2.0), Vector3(x + s / 2.0, y0 + h, z + s / 2.0), "crate", C_WOOD)


func _barrel(x: float, z: float, y0: float) -> void:
	_solid(Vector3(x - 0.32, y0, z - 0.32), Vector3(x + 0.32, y0 + 0.95, z + 0.32), "barrel", Color8(60, 104, 126))


func _well(x: float, z: float, y0: float) -> void:
	_solid(Vector3(x - 1.4, y0, z - 1.4), Vector3(x + 1.4, y0 + 0.9, z + 1.4), "well", C_STONE)


func _palm(x: float, z: float, y0: float) -> void:
	_solid(Vector3(x - 0.2, y0, z - 0.2), Vector3(x + 0.2, y0 + 5.0, z + 0.2), "palm", Color8(120, 90, 60), false)


func _cart(x: float, z: float, y0: float, rot: float) -> void:
	var hw := 0.8
	var hl := 1.4
	if absf(sin(rot)) > 0.5:
		var t := hw
		hw = hl
		hl = t
	_solid(Vector3(x - hw, y0, z - hl), Vector3(x + hw, y0 + 1.25, z + hl), "cart", C_WOOD)


func _car(x: float, z: float, y0: float) -> void:
	_solid(Vector3(x - 1.0, y0, z - 2.1), Vector3(x + 1.0, y0 + 1.45, z + 2.1), "car", Color8(200, 196, 180))


func _jeep(x: float, z: float, y0: float) -> void:
	_solid(Vector3(x - 1.1, y0, z - 2.0), Vector3(x + 1.1, y0 + 1.6, z + 2.0), "jeep", Color8(84, 96, 70))


func _truck(x: float, z: float, y0: float) -> void:
	_solid(Vector3(x - 1.3, y0, z - 3.2), Vector3(x + 1.3, y0 + 2.6, z + 3.2), "truck", Color8(150, 60, 48))


# --- Abfragen ---------------------------------------------------------------------------------

## Bodenhöhe an (x, z) (höchste begehbare Fläche, ohne Kisten).
func height_at(x: float, z: float) -> float:
	var h := -100.0
	for f: Dictionary in floors:
		if f.get("visual_only", false):
			continue
		if x < f["x0"] or x > f["x1"] or z < f["z0"] or z > f["z1"]:
			continue
		h = maxf(h, _floor_y(f, z))
	return maxf(h, 0.0)


func _floor_y(f: Dictionary, z: float) -> float:
	if f["axis"] == "z":
		var t := clampf((z - float(f["z0"])) / (float(f["z1"]) - float(f["z0"])), 0.0, 1.0)
		return lerpf(f["y0"], f["y1"], t)
	return f["y0"]


func in_plant_zone(p: Vector3) -> bool:
	return plant_zone.has_point(Vector2(p.x, p.z)) and absf(p.y - PLATEAU) < 0.6


func in_buy_zone(team: int, p: Vector3) -> bool:
	return buy_zones[team].has_point(Vector2(p.x, p.z))


func zone_name(p: Vector3) -> String:
	for z: Array in zones:
		if (z[0] as Rect2).has_point(Vector2(p.x, p.z)):
			return z[1]
	return ""


func spawn_point(team: int, i: int) -> Dictionary:
	var list: Array = spawns[team]
	return list[i % list.size()]


# --- Bauen (Kollision, Darstellung, Navigation, Radar) ------------------------------------------

func build(visuals := true) -> void:
	_build_collision()
	nav = CSNav.new()
	nav.build(self)
	radar = _make_radar()
	if visuals:
		_build_visuals()


func _build_collision() -> void:
	body = StaticBody3D.new()
	body.name = "Kollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for f: Dictionary in floors:
		if f.get("visual_only", false):
			continue
		var x0: float = f["x0"]
		var x1: float = f["x1"]
		var z0: float = f["z0"]
		var z1: float = f["z1"]
		if f["axis"] == "":
			_add_box_shape(Vector3(x0, -0.6, z0), Vector3(x1, f["y0"], z1))
		else:
			# Keil: Oberseite schräg von y0 (Norden) nach y1 (Süden)
			var yn: float = f["y0"]
			var ys: float = f["y1"]
			var pts := PackedVector3Array([
				Vector3(x0, -0.1, z0), Vector3(x1, -0.1, z0), Vector3(x0, -0.1, z1), Vector3(x1, -0.1, z1),
				Vector3(x0, yn, z0), Vector3(x1, yn, z0), Vector3(x0, ys, z1), Vector3(x1, ys, z1)])
			var shape := ConvexPolygonShape3D.new()
			shape.points = pts
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)
	for s: Dictionary in solids:
		if s["kind"] == "palm":
			# nur der Stamm
			_add_box_shape(s["lo"], s["hi"])
			continue
		_add_box_shape(s["lo"], s["hi"])


func _add_box_shape(lo: Vector3, hi: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = (hi - lo).abs()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = (lo + hi) / 2.0
	body.add_child(cs)


func _exit_tree() -> void:
	# Formen erst nach dem Körper freigeben (sonst meldet die Physik-Engine Fehler)
	if body != null and is_instance_valid(body):
		body.collision_layer = 0


# --- Radar ------------------------------------------------------------------------------------

const RADAR_PX := 4.0   ## Pixel je Meter

func _make_radar() -> Image:
	var w := int(SIZE.x * RADAR_PX)
	var h := int(SIZE.y * RADAR_PX)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for py in h:
		for px in w:
			var x := MIN.x + (px + 0.5) / RADAR_PX
			var z := MIN.y + (py + 0.5) / RADAR_PX
			var cell := nav.cell_of(Vector3(x, 0, z))
			if nav.is_walkable_raw(cell):
				var y := height_at(x, z)
				var c := Color(0.42, 0.40, 0.33, 0.9).lerp(Color(0.62, 0.58, 0.46, 0.9), clampf(y / PLATEAU, 0.0, 1.0))
				img.set_pixel(px, py, c)
	# Kisten und Hindernisse dunkel, Bombenplatz markiert
	for s: Dictionary in solids:
		var lo: Vector3 = s["lo"]
		var hi: Vector3 = s["hi"]
		if s["kind"] in ["building", "wall", "roof", "lintel"]:
			continue
		var r := Rect2i(int((lo.x - MIN.x) * RADAR_PX), int((lo.z - MIN.y) * RADAR_PX),
			int((hi.x - lo.x) * RADAR_PX), int((hi.z - lo.z) * RADAR_PX))
		img.fill_rect(r.intersection(Rect2i(0, 0, w, h)), Color(0.22, 0.2, 0.17, 0.9))
	var pz := Rect2i(int((plant_zone.position.x - MIN.x) * RADAR_PX), int((plant_zone.position.y - MIN.y) * RADAR_PX),
		int(plant_zone.size.x * RADAR_PX), int(plant_zone.size.y * RADAR_PX))
	for py in range(pz.position.y, pz.end.y):
		for px in range(pz.position.x, pz.end.x):
			if px < 0 or py < 0 or px >= w or py >= h:
				continue
			var c := img.get_pixel(px, py)
			if c.a > 0.5 and c.r > 0.3:
				img.set_pixel(px, py, c.lerp(Color(0.85, 0.36, 0.28, 0.95), 0.28))
	return img


## Radarposition (Pixel im Radarbild) eines Weltpunkts.
static func radar_pos(p: Vector3) -> Vector2:
	return Vector2((p.x - MIN.x) * RADAR_PX, (p.z - MIN.y) * RADAR_PX)


# --- Darstellung --------------------------------------------------------------------------------

func _build_visuals() -> void:
	var m := CSMesh.new()
	var glow := CSMesh.new()
	for f: Dictionary in floors:
		_draw_floor(m, f)
	for s: Dictionary in solids:
		_draw_solid(m, s)
	for d: Array in decor:
		_draw_decor(m, glow, d)
	var mi := MeshInstance3D.new()
	mi.name = "Karte"
	mi.mesh = m.commit(null, CSMesh.mat_paint())
	add_child(mi)
	if not glow.is_empty():
		var gi := MeshInstance3D.new()
		gi.name = "Lampen"
		gi.mesh = glow.commit(null, CSMesh.mat_glow())
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gi)
	triangles = m.triangle_count() + glow.triangle_count()


var triangles := 0


func _vary(c: Color, amount := 0.05) -> Color:
	var f := 1.0 + _rng.randf_range(-amount, amount)
	return Color(c.r * f, c.g * f, c.b * f, 1.0)


func _floor_color(kind: String) -> Color:
	match kind:
		"sand": return C_SAND
		"stone": return C_STONE
		"tile": return C_TILE
		"dirt": return C_DIRT
		"steps": return C_STONE
	return C_SAND_DARK


func _draw_floor(m: CSMesh, f: Dictionary) -> void:
	var kind: String = f["kind"]
	var x0: float = f["x0"]
	var x1: float = f["x1"]
	var z0: float = f["z0"]
	var z1: float = f["z1"]
	if kind == "none":
		# Grundfläche: grobe Kacheln
		_tiles(m, x0, z0, x1, z1, 0.0, 4.0, C_SAND_DARK, 0.06, 0.0)
		return
	var col := _floor_color(kind)
	if f["axis"] == "":
		var y: float = f["y0"]
		var lift := 0.01 if f.get("visual_only", false) else 0.0
		match kind:
			"stone": _tiles(m, x0, z0, x1, z1, y + lift, 2.0, col, 0.05, 0.07)
			"tile": _tiles(m, x0, z0, x1, z1, y + lift, 1.0, col, 0.07, 0.05)
			"sand": _tiles(m, x0, z0, x1, z1, y + lift, 2.0, col, 0.035, 0.0)
			"dirt": _tiles(m, x0, z0, x1, z1, y + lift, 2.0, col, 0.06, 0.0)
		# Kanten erhöhter Flächen (Stützmauer), sichtbar wo keine Mauer davor steht
		if y > 0.05:
			var edge := C_BASE
			m.quad4(Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, y, z1), Vector3(x0, y, z1), edge.darkened(0.2), edge.darkened(0.2), edge, edge)
			m.quad4(Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3(x0, y, z0), Vector3(x1, y, z0), edge.darkened(0.2), edge.darkened(0.2), edge, edge)
			m.quad4(Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), edge.darkened(0.2), edge.darkened(0.2), edge, edge)
			m.quad4(Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x0, y, z1), Vector3(x0, y, z0), edge.darkened(0.2), edge.darkened(0.2), edge, edge)
		return
	# Rampen
	var yn: float = f["y0"]
	var ys: float = f["y1"]
	if kind == "steps":
		var n := 6
		for i in n:
			var za := lerpf(z0, z1, float(i) / n)
			var zb := lerpf(z0, z1, float(i + 1) / n)
			var yt := lerpf(yn, ys, (float(i) + 0.5) / n) + (yn - ys) / n * 0.5
			m.aabb(Vector3(x0, 0.0, za), Vector3(x1, yt, zb), _vary(C_STONE, 0.03), Color(0, 0, 0, 0), 0.25)
		return
	var steps := int(ceil((z1 - z0) / 2.0))
	for i in steps:
		var za := lerpf(z0, z1, float(i) / steps)
		var zb := lerpf(z0, z1, float(i + 1) / steps)
		var ya := lerpf(yn, ys, float(i) / steps)
		var yb := lerpf(yn, ys, float(i + 1) / steps)
		var cx := 2.0 if kind == "sand" else 1.0
		var nx := int(ceil((x1 - x0) / cx))
		for j in nx:
			var xa := lerpf(x0, x1, float(j) / nx)
			var xb := lerpf(x0, x1, float(j + 1) / nx)
			var c := _vary(col, 0.04)
			m.quad(Vector3(xa, yb + 0.005, zb), Vector3(xb, yb + 0.005, zb), Vector3(xb, ya + 0.005, za), Vector3(xa, ya + 0.005, za), c)
	# Seitenflächen der Rampe
	var e := C_BASE.darkened(0.1)
	m.quad(Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x0, ys, z1), Vector3(x0, yn, z0), e)
	m.quad(Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x1, yn, z0), Vector3(x1, ys, z1), e)


## Kacheln mit Farbrauschen; gap > 0 zeichnet Fugen (dunkler Grund darunter).
func _tiles(m: CSMesh, x0: float, z0: float, x1: float, z1: float, y: float, size: float, col: Color, vary: float, gap: float) -> void:
	if gap > 0.0:
		var dark := col.darkened(0.22)
		m.quad(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), dark)
	var nx := int(ceil((x1 - x0) / size))
	var nz := int(ceil((z1 - z0) / size))
	for i in nx:
		for j in nz:
			var xa := x0 + i * size + gap * 0.5
			var xb := minf(x0 + (i + 1) * size, x1) - gap * 0.5
			var za := z0 + j * size + gap * 0.5
			var zb := minf(z0 + (j + 1) * size, z1) - gap * 0.5
			var c := _vary(col, vary)
			var yy := y + (0.012 if gap > 0.0 else 0.0)
			m.quad(Vector3(xa, yy, zb), Vector3(xb, yy, zb), Vector3(xb, yy, za), Vector3(xa, yy, za), c)


func _draw_solid(m: CSMesh, s: Dictionary) -> void:
	var lo: Vector3 = s["lo"]
	var hi: Vector3 = s["hi"]
	var col: Color = s["col"]
	match s["kind"]:
		"building":
			_draw_building(m, s)
		"wall", "lintel":
			m.aabb(lo, hi, _vary(col, 0.03), Color(0, 0, 0, 0), 0.22, s["kind"] == "lintel")
			m.aabb(Vector3(lo.x - 0.06, hi.y, lo.z - 0.06), Vector3(hi.x + 0.06, hi.y + 0.14, hi.z + 0.06), C_BASE, C_STONE)
		"roof":
			m.aabb(lo, hi, col.darkened(0.1), Color8(170, 130, 96), 0.0, true)
		"lowwall":
			m.aabb(lo, hi, col, col.lightened(0.08), 0.25)
		"pillar":
			m.aabb(lo, hi, col, col, 0.2)
			m.aabb(lo - Vector3(0.08, 0, 0.08), Vector3(hi.x + 0.08, lo.y + 0.35, hi.z + 0.08), C_BASE)
			m.aabb(Vector3(lo.x - 0.08, hi.y - 0.25, lo.z - 0.08), hi + Vector3(0.08, 0, 0.08), C_BASE.lightened(0.1))
		"sandbag":
			_draw_sandbags(m, lo, hi, col)
		"crate":
			_draw_crate(m, lo, hi)
		"barrel":
			var c := (lo + hi) / 2.0
			var bc: Color = C_SHUTTER[_rng.randi() % 3]
			m.cylinder(Vector3(c.x, lo.y + 0.475, c.z), Vector3.UP, 0.31, 0.95, 8, bc, bc.lightened(0.12))
			m.cylinder(Vector3(c.x, lo.y + 0.3, c.z), Vector3.UP, 0.33, 0.06, 8, bc.darkened(0.3), Color(0, 0, 0, 0), false)
			m.cylinder(Vector3(c.x, lo.y + 0.7, c.z), Vector3.UP, 0.33, 0.06, 8, bc.darkened(0.3), Color(0, 0, 0, 0), false)
		"well":
			_draw_well(m, lo, hi)
		"palm":
			_draw_palm(m, Vector3((lo.x + hi.x) / 2.0, lo.y, (lo.z + hi.z) / 2.0))
		"cart":
			_draw_cart(m, lo, hi)
		"car":
			_draw_car(m, lo, hi, col, Color8(70, 110, 140))
		"jeep":
			_draw_car(m, lo, hi, col, Color8(60, 70, 52))
		"truck":
			_draw_truck(m, lo, hi, col)
		_:
			m.aabb(lo, hi, col)


func _draw_building(m: CSMesh, s: Dictionary) -> void:
	var lo: Vector3 = s["lo"]
	var hi: Vector3 = s["hi"]
	var col: Color = _vary(s["col"], 0.025)
	var style: int = s["style"]
	m.aabb(lo, hi, col, col.darkened(0.12), 0.18)
	# Sockel
	var base_h := minf(0.55, (hi.y - lo.y) * 0.2)
	m.aabb(Vector3(lo.x - 0.05, lo.y, lo.z - 0.05), Vector3(hi.x + 0.05, lo.y + base_h, hi.z + 0.05), C_BASE, C_BASE, 0.2)
	# Gesims oben
	m.aabb(Vector3(lo.x - 0.12, hi.y - 0.25, lo.z - 0.12), Vector3(hi.x + 0.12, hi.y, hi.z + 0.12), col.darkened(0.08), col.darkened(0.18))
	# Brüstung auf dem Dach (nur Rand)
	if hi.y - lo.y > 4.0:
		var t := 0.25
		var ph := 0.45
		m.aabb(Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y + ph, lo.z + t), col.darkened(0.05))
		m.aabb(Vector3(lo.x, hi.y, hi.z - t), Vector3(hi.x, hi.y + ph, hi.z), col.darkened(0.05))
		m.aabb(Vector3(lo.x, hi.y, lo.z), Vector3(lo.x + t, hi.y + ph, hi.z), col.darkened(0.05))
		m.aabb(Vector3(hi.x - t, hi.y, lo.z), Vector3(hi.x, hi.y + ph, hi.z), col.darkened(0.05))
	if not s.get("windows", true) and hi.y - lo.y < 6.0:
		return
	# Fenster und Türen auf allen vier Seiten
	var floors_n := maxi(1, int((hi.y - lo.y - 0.5) / 3.0))
	for side in 4:
		var horiz := side < 2
		var a := lo.x if horiz else lo.z
		var b := hi.x if horiz else hi.z
		var length := b - a
		var n := int(length / 3.2)
		if n <= 0:
			continue
		for fl in floors_n:
			for k in n:
				if _rng.randf() < 0.3:
					continue
				var c := a + (k + 0.5) * length / n
				var y0 := lo.y + 1.1 + fl * 3.0
				var y1 := y0 + 1.3
				var shutter: Color = C_SHUTTER[(style + k + fl) % C_SHUTTER.size()]
				_window(m, side, lo, hi, c, y0, y1, shutter)
		# Tür im Erdgeschoss (eine je Seite, zufällig)
		if lo.y < 0.5 and length > 5.0 and _rng.randf() < 0.55:
			var c := a + _rng.randf_range(0.25, 0.75) * length
			_window(m, side, lo, hi, c, lo.y, lo.y + 2.3, C_WOOD_DARK, true)


## Fenster (dunkle Fläche mit Rahmen und Fensterläden) auf Seite 0 (−z), 1 (+z), 2 (−x), 3 (+x).
func _window(m: CSMesh, side: int, lo: Vector3, hi: Vector3, c: float, y0: float, y1: float, shutter: Color, door := false) -> void:
	var hw := 0.62 if not door else 0.7
	var d := 0.06
	var frame := C_BASE.lightened(0.1)
	var inner := C_WINDOW if not door else shutter
	match side:
		0:
			m.aabb(Vector3(c - hw - 0.1, y0 - 0.1, lo.z - d), Vector3(c + hw + 0.1, y1 + 0.1, lo.z), frame)
			m.aabb(Vector3(c - hw, y0, lo.z - d - 0.02), Vector3(c + hw, y1, lo.z - d), inner)
			if not door:
				m.aabb(Vector3(c - hw - 0.55, y0, lo.z - 0.1), Vector3(c - hw - 0.1, y1, lo.z), shutter)
				m.aabb(Vector3(c + hw + 0.1, y0, lo.z - 0.1), Vector3(c + hw + 0.55, y1, lo.z), shutter)
		1:
			m.aabb(Vector3(c - hw - 0.1, y0 - 0.1, hi.z), Vector3(c + hw + 0.1, y1 + 0.1, hi.z + d), frame)
			m.aabb(Vector3(c - hw, y0, hi.z + d), Vector3(c + hw, y1, hi.z + d + 0.02), inner)
			if not door:
				m.aabb(Vector3(c - hw - 0.55, y0, hi.z), Vector3(c - hw - 0.1, y1, hi.z + 0.1), shutter)
				m.aabb(Vector3(c + hw + 0.1, y0, hi.z), Vector3(c + hw + 0.55, y1, hi.z + 0.1), shutter)
		2:
			m.aabb(Vector3(lo.x - d, y0 - 0.1, c - hw - 0.1), Vector3(lo.x, y1 + 0.1, c + hw + 0.1), frame)
			m.aabb(Vector3(lo.x - d - 0.02, y0, c - hw), Vector3(lo.x - d, y1, c + hw), inner)
			if not door:
				m.aabb(Vector3(lo.x - 0.1, y0, c - hw - 0.55), Vector3(lo.x, y1, c - hw - 0.1), shutter)
				m.aabb(Vector3(lo.x - 0.1, y0, c + hw + 0.1), Vector3(lo.x, y1, c + hw + 0.55), shutter)
		3:
			m.aabb(Vector3(hi.x, y0 - 0.1, c - hw - 0.1), Vector3(hi.x + d, y1 + 0.1, c + hw + 0.1), frame)
			m.aabb(Vector3(hi.x + d, y0, c - hw), Vector3(hi.x + d + 0.02, y1, c + hw), inner)
			if not door:
				m.aabb(Vector3(hi.x, y0, c - hw - 0.55), Vector3(hi.x + 0.1, y1, c - hw - 0.1), shutter)
				m.aabb(Vector3(hi.x, y0, c + hw + 0.1), Vector3(hi.x + 0.1, y1, c + hw + 0.55), shutter)


func _draw_crate(m: CSMesh, lo: Vector3, hi: Vector3) -> void:
	var c := _vary(C_WOOD, 0.06)
	var e := 0.08
	m.aabb(Vector3(lo.x + 0.03, lo.y, lo.z + 0.03), Vector3(hi.x - 0.03, hi.y - 0.02, hi.z - 0.03), c, c.lightened(0.06), 0.15)
	var fc := c.darkened(0.3)
	# Kanten (Rahmen)
	for x in [lo.x, hi.x - e]:
		for z in [lo.z, hi.z - e]:
			m.aabb(Vector3(x, lo.y, z), Vector3(x + e, hi.y, z + e), fc)
	m.aabb(Vector3(lo.x, hi.y - e, lo.z), Vector3(hi.x, hi.y, lo.z + e), fc)
	m.aabb(Vector3(lo.x, hi.y - e, hi.z - e), Vector3(hi.x, hi.y, hi.z), fc)
	m.aabb(Vector3(lo.x, hi.y - e, lo.z), Vector3(lo.x + e, hi.y, hi.z), fc)
	m.aabb(Vector3(hi.x - e, hi.y - e, lo.z), Vector3(hi.x, hi.y, hi.z), fc)


func _draw_sandbags(m: CSMesh, lo: Vector3, hi: Vector3, col: Color) -> void:
	var rows := 3
	var h := (hi.y - lo.y) / rows
	for r in rows:
		var x := lo.x + (0.3 if r % 2 == 1 else 0.0)
		while x < hi.x - 0.2:
			var x2 := minf(x + 0.6, hi.x)
			m.aabb(Vector3(x, lo.y + r * h, lo.z), Vector3(x2 - 0.03, lo.y + (r + 1) * h - 0.02, hi.z), _vary(col, 0.06))
			x = x2


func _draw_well(m: CSMesh, lo: Vector3, hi: Vector3) -> void:
	var c := (lo + hi) / 2.0
	var base := Vector3(c.x, lo.y, c.z)
	m.cylinder(base + Vector3(0, 0.45, 0), Vector3.UP, 1.4, 0.9, 10, C_STONE.darkened(0.05), C_STONE.lightened(0.05))
	m.cylinder(base + Vector3(0, 0.86, 0), Vector3.UP, 1.15, 0.02, 10, Color8(70, 120, 140))
	# Pfosten und Dach
	for sx in [-1.0, 1.0]:
		m.aabb(base + Vector3(sx * 1.2 - 0.08, 0.9, -0.08), base + Vector3(sx * 1.2 + 0.08, 2.9, 0.08), C_WOOD_DARK)
	m.aabb(base + Vector3(-1.35, 2.75, -0.06), base + Vector3(1.35, 2.87, 0.06), C_WOOD_DARK)
	var r1 := base + Vector3(-1.6, 2.8, -1.0)
	var r2 := base + Vector3(1.6, 2.8, -1.0)
	var r3 := base + Vector3(1.6, 2.8, 1.0)
	var r4 := base + Vector3(-1.6, 2.8, 1.0)
	var top1 := base + Vector3(-1.6, 3.4, 0.0)
	var top2 := base + Vector3(1.6, 3.4, 0.0)
	var roof := Color8(170, 86, 58)
	m.quad_out(r1, r2, top2, top1, roof, Vector3(0, 1, -1))
	m.quad_out(r4, r3, top2, top1, roof, Vector3(0, 1, 1))
	m.quad_out(r1, r2, top2, top1, roof.darkened(0.3), Vector3(0, -1, 1))
	m.quad_out(r4, r3, top2, top1, roof.darkened(0.3), Vector3(0, -1, -1))
	m.tri_out(r1, r4, top1, roof.darkened(0.1), Vector3(-1, 0, 0))
	m.tri_out(r2, r3, top2, roof.darkened(0.1), Vector3(1, 0, 0))
	m.cylinder(base + Vector3(0, 2.3, 0), Vector3.RIGHT, 0.1, 2.3, 6, C_WOOD)


func _draw_palm(m: CSMesh, base: Vector3) -> void:
	var trunk := Color8(132, 100, 66)
	var segs := 6
	var lean := Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6))
	var prev := base
	for i in segs:
		var t := float(i + 1) / segs
		var p := base + Vector3(0, 5.0 * t, 0) + lean * t * t
		m.cone(prev, (p - prev).normalized(), 0.22 - i * 0.015, 0.2 - i * 0.015, prev.distance_to(p), 6,
			trunk.darkened(0.08 * (i % 2)))
		prev = p
	var top := prev
	var leaf := Color8(84, 140, 62)
	for k in 7:
		var a := TAU * k / 7.0 + _rng.randf() * 0.4
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var mid := top + dir * 1.4 + Vector3(0, 0.25, 0)
		var tip := top + dir * 2.7 + Vector3(0, -0.7, 0)
		var lc := _vary(leaf, 0.12)
		m.tri_out(top, mid + side * 0.45, mid - side * 0.45, lc, Vector3(0, 1, 0))
		m.tri_out(mid + side * 0.45, tip, mid - side * 0.45, lc.darkened(0.08), Vector3(0, 1, 0))
		m.tri_out(top, mid - side * 0.45, mid + side * 0.45, lc.darkened(0.25), Vector3(0, -1, 0))
		m.tri_out(mid - side * 0.45, tip, mid + side * 0.45, lc.darkened(0.3), Vector3(0, -1, 0))


func _draw_cart(m: CSMesh, lo: Vector3, hi: Vector3) -> void:
	var c := C_WOOD
	var long_x := (hi.x - lo.x) > (hi.z - lo.z)
	m.aabb(Vector3(lo.x, lo.y + 0.55, lo.z), Vector3(hi.x, lo.y + 0.7, hi.z), c.darkened(0.1))
	var t := 0.08
	m.aabb(Vector3(lo.x, lo.y + 0.7, lo.z), Vector3(hi.x, hi.y, lo.z + t), c)
	m.aabb(Vector3(lo.x, lo.y + 0.7, hi.z - t), Vector3(hi.x, hi.y, hi.z), c)
	m.aabb(Vector3(lo.x, lo.y + 0.7, lo.z), Vector3(lo.x + t, hi.y, hi.z), c)
	m.aabb(Vector3(hi.x - t, lo.y + 0.7, lo.z), Vector3(hi.x, hi.y, hi.z), c)
	var cx := (lo.x + hi.x) / 2.0
	var cz := (lo.z + hi.z) / 2.0
	if long_x:
		for sz in [lo.z - 0.06, hi.z + 0.06]:
			m.cylinder(Vector3(cx, lo.y + 0.5, sz), Vector3(0, 0, 1), 0.5, 0.1, 10, C_WOOD_DARK)
	else:
		for sx in [lo.x - 0.06, hi.x + 0.06]:
			m.cylinder(Vector3(sx, lo.y + 0.5, cz), Vector3(1, 0, 0), 0.5, 0.1, 10, C_WOOD_DARK)
	# Ladung: Säcke
	m.aabb(Vector3(cx - 0.4, lo.y + 0.7, cz - 0.35), Vector3(cx + 0.35, lo.y + 1.05, cz + 0.4), Color8(200, 180, 140))


func _draw_car(m: CSMesh, lo: Vector3, hi: Vector3, col: Color, glass: Color) -> void:
	var cx := (lo.x + hi.x) / 2.0
	var y := lo.y
	m.aabb(Vector3(lo.x, y + 0.3, lo.z), Vector3(hi.x, y + 0.9, hi.z), col, col.lightened(0.05), 0.1)
	m.aabb(Vector3(lo.x + 0.1, y + 0.9, lo.z + 0.9), Vector3(hi.x - 0.1, hi.y, hi.z - 1.1), col.darkened(0.05))
	m.aabb(Vector3(lo.x + 0.08, y + 0.95, lo.z + 0.95), Vector3(hi.x - 0.08, hi.y - 0.1, hi.z - 1.15), glass)
	for wz in [lo.z + 0.7, hi.z - 0.7]:
		for wx in [lo.x - 0.02, hi.x + 0.02]:
			m.cylinder(Vector3(wx, y + 0.32, wz), Vector3.RIGHT, 0.32, 0.2, 8, Color8(30, 30, 30))
	m.aabb(Vector3(cx - 0.7, y + 0.5, lo.z - 0.04), Vector3(cx + 0.7, y + 0.65, lo.z), Color8(220, 220, 200))


func _draw_truck(m: CSMesh, lo: Vector3, hi: Vector3, col: Color) -> void:
	var y := lo.y
	# Fahrerhaus vorne (Norden), Pritsche hinten
	m.aabb(Vector3(lo.x, y + 0.5, lo.z), Vector3(hi.x, hi.y, lo.z + 1.9), col, col.darkened(0.1), 0.1)
	m.aabb(Vector3(lo.x + 0.05, y + 1.5, lo.z - 0.02), Vector3(hi.x - 0.05, hi.y - 0.3, lo.z + 0.02), Color8(60, 80, 96))
	m.aabb(Vector3(lo.x, y + 0.5, lo.z + 2.0), Vector3(hi.x, y + 1.0, hi.z), C_WOOD_DARK)
	var t := 0.1
	var bh := y + 1.8
	m.aabb(Vector3(lo.x, y + 1.0, lo.z + 2.0), Vector3(hi.x, bh, lo.z + 2.0 + t), C_WOOD)
	m.aabb(Vector3(lo.x, y + 1.0, hi.z - t), Vector3(hi.x, bh, hi.z), C_WOOD)
	m.aabb(Vector3(lo.x, y + 1.0, lo.z + 2.0), Vector3(lo.x + t, bh, hi.z), C_WOOD)
	m.aabb(Vector3(hi.x - t, y + 1.0, lo.z + 2.0), Vector3(hi.x, bh, hi.z), C_WOOD)
	# Plane
	var cloth := Color8(150, 140, 100)
	m.aabb(Vector3(lo.x, bh, lo.z + 2.0), Vector3(hi.x, hi.y, hi.z), cloth, cloth.lightened(0.05), 0.1)
	for wz in [lo.z + 1.0, hi.z - 1.6, hi.z - 0.6]:
		for wx in [lo.x - 0.05, hi.x + 0.05]:
			m.cylinder(Vector3(wx, y + 0.45, wz), Vector3.RIGHT, 0.45, 0.3, 8, Color8(28, 28, 28))


func _draw_decor(m: CSMesh, glow: CSMesh, d: Array) -> void:
	match d[0]:
		"door_open":
			# geöffneter Türflügel an Scharnier p, Winkel, Höhe, Breite
			var p: Vector3 = d[1]
			var ang: float = d[2]
			var h: float = d[3]
			var w: float = d[4]
			var dir := Vector3(sin(ang), 0, cos(ang))
			var side := Vector3(-dir.z, 0, dir.x) * 0.04
			var a := p
			var b := p + dir * w
			var col := C_WOOD.darkened(0.1)
			m.quad_out(a - side, b - side, b - side + Vector3(0, h, 0), a - side + Vector3(0, h, 0), col, -side)
			m.quad_out(a + side, b + side, b + side + Vector3(0, h, 0), a + side + Vector3(0, h, 0), col.darkened(0.1), side)
		"lamp":
			var p: Vector3 = d[1]
			m.aabb(p + Vector3(-0.02, 0.0, -0.02), p + Vector3(0.02, 0.25, 0.02), Color8(40, 40, 40))
			glow.aabb(p + Vector3(-0.18, -0.12, -0.18), p + Vector3(0.18, 0.0, 0.18), Color8(255, 220, 150), Color(0, 0, 0, 0), 0.0, true)
		"awning":
			var p: Vector3 = d[1]
			var ext: Vector3 = d[2]
			var col: Color = C_CLOTH[int(d[3]) % C_CLOTH.size()]
			var out := Vector3(0, 0, 1.4) if ext.x != 0.0 else Vector3(-1.4, 0, 0)
			if d[3] == 3:
				out = Vector3(0, 0, 1.4)
			var a := p - ext / 2.0
			var b := p + ext / 2.0
			for q in [a, b]:
				var tip: Vector3 = q + out + Vector3(0, -0.6, 0)
				m.box((q + tip) / 2.0 + Vector3(0, -0.05, 0), Vector3(0.05, 0.05, q.distance_to(tip)), C_WOOD_DARK,
					Basis.looking_at((tip - q).normalized(), Vector3.UP))
			# Volant (Stoffkante)
			var va := a + out + Vector3(0, -0.6, 0)
			var vb := b + out + Vector3(0, -0.6, 0)
			m.quad_out(va, vb, vb + Vector3(0, -0.25, 0), va + Vector3(0, -0.25, 0), col.darkened(0.1), out)
			m.quad_out(va, vb, vb + Vector3(0, -0.25, 0), va + Vector3(0, -0.25, 0), col.darkened(0.4), -out)
			m.quad_out(a, b, b + out + Vector3(0, -0.6, 0), a + out + Vector3(0, -0.6, 0), col, Vector3(0, 1, 0))
			m.quad_out(a, b, b + out + Vector3(0, -0.6, 0), a + out + Vector3(0, -0.6, 0), col.darkened(0.35), Vector3(0, -1, 0))
		"cable":
			var a: Vector3 = d[1]
			var b: Vector3 = d[2]
			var n := 8
			var prev := a
			for i in range(1, n + 1):
				var t := float(i) / n
				var p := a.lerp(b, t) + Vector3(0, -0.6 * sin(t * PI), 0)
				m.box((prev + p) / 2.0, Vector3(0.04, 0.04, prev.distance_to(p)), Color8(30, 30, 30),
					Basis.looking_at((p - prev).normalized(), Vector3.UP if absf((p - prev).normalized().y) < 0.99 else Vector3.RIGHT))
				prev = p
		"site_mark":
			# großes „A“ an der Nordwand des Platzes
			var p: Vector3 = d[1]
			var red := Color8(196, 64, 48)
			var z := p.z + 0.05
			var y := p.y + 1.2
			var thick := 0.32
			m.box(Vector3(p.x - 0.55, y + 1.0, z), Vector3(thick, 2.2, 0.05), red, Basis(Vector3(0, 0, 1), -0.32))
			m.box(Vector3(p.x + 0.55, y + 1.0, z), Vector3(thick, 2.2, 0.05), red, Basis(Vector3(0, 0, 1), 0.32))
			m.box(Vector3(p.x, y + 0.85, z), Vector3(1.0, thick, 0.05), red)
		"skyline":
			_draw_skyline(m)


## Ferne Kuppeln, Türme und Palmen hinter den Außenmauern (nur Kulisse).
func _draw_skyline(m: CSMesh) -> void:
	var items := [[-14, 10, "dome"], [-12, 40, "tower"], [-16, 70, "dome"], [70, 20, "tower"], [72, 52, "dome"],
		[68, 80, "dome"], [20, -14, "dome"], [44, -16, "tower"], [10, 100, "dome"], [40, 100, "tower"]]
	for it: Array in items:
		var base := Vector3(it[0], 0, it[1])
		var c: Color = C_PLASTER[_rng.randi() % C_PLASTER.size()].darkened(0.05)
		if it[2] == "dome":
			m.aabb(base + Vector3(-4, 0, -4), base + Vector3(4, 9, 4), c, Color(0, 0, 0, 0), 0.0)
			m.cone(base + Vector3(0, 9, 0), Vector3.UP, 3.8, 0.0, 4.2, 10, Color8(230, 236, 236).darkened(0.05))
		else:
			m.aabb(base + Vector3(-1.4, 0, -1.4), base + Vector3(1.4, 18, 1.4), c, Color(0, 0, 0, 0), 0.0)
			m.aabb(base + Vector3(-1.8, 16, -1.8), base + Vector3(1.8, 17, 1.8), c.darkened(0.1))
			m.cone(base + Vector3(0, 18, 0), Vector3.UP, 1.2, 0.0, 2.6, 8, Color8(80, 140, 120))


# --- Umgebung ---------------------------------------------------------------------------------

## Wüstenhimmel, warme Sonne mit Schatten, leichter Dunst.
static func make_environment(parent: Node) -> DirectionalLight3D:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.30, 0.52, 0.80)
	sm.sky_horizon_color = Color(0.84, 0.80, 0.70)
	sm.ground_horizon_color = Color(0.80, 0.72, 0.58)
	sm.ground_bottom_color = Color(0.42, 0.36, 0.28)
	sm.sun_angle_max = 18.0
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.86, 0.76, 0.64)
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.80, 0.70)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.1
	var we := WorldEnvironment.new()
	we.name = "Umgebung"
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sonne"
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 0.84
	sun.rotation_degrees = Vector3(-50.0, -32.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 1.6
	parent.add_child(sun)
	return sun
