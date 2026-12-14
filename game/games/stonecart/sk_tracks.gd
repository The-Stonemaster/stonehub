class_name SKTracks
extends RefCounted
## Die vier Strecken des Kiesel-Cups als Daten.
##
## pts: Kontrollpunkte [x, y, z, halbe Breite, Querneigung°, Seitenstreifen links, rechts]
## zones: Abschnitte (von/bis als Kontrollpunkt-Index) mit Banden (0 offen/Absturz, 1 Bande, 2 Öffnung),
##   Untergrund, Tunnel, Lücken (gap)
## features: Rampen (h), Buckel, Turbofelder (boost) mit u0/u1 und Querlage d0/d1
## boxes: Item-Reihen (u), coins: Münzreihen [u0, u1, d], hazards: bewegte Hindernisse je Thema
## start_u: Start- und Ziellinie

const S := SKPath.Surf


static func get_def(id: String) -> Dictionary:
	match id:
		"schlucht":
			return _schlucht()
		"stadt":
			return _stadt()
		"sterne":
			return _sterne()
	return _wiesen()


static func track_name(id: String) -> String:
	return str(get_def(id)["name"])


# --- 1: Kieselwiesen ------------------------------------------------------------------------------
## Sanfte Hügel mit Dorf, Windmühle und Blumenwiesen; Brücke über einen Bach, Tunnel durch den
## Mühlenhügel, Sprung über den Ententeich, Schafe auf der Weide.

static func _wiesen() -> Dictionary:
	return {
		"id": "wiesen", "name": "Kieselwiesen", "theme": "huegel",
		"pts": [
			[35, 0, 60, 10], [35, 0, 0, 10], [35, 0, -60, 10], [27, 1.5, -115, 10, -3], [-5, 4.5, -155, 10, -5],
			[-55, 8, -172, 10, -3], [-105, 7.5, -160, 10, 0], [-138, 5, -128, 9.5, 4], [-145, 3, -88, 9, 0],
			[-125, 2, -55, 9, -3], [-128, 1, -18, 8.5, 0], [-155, 1, 15, 9, 0], [-172, 2, 52, 10, 0],
			[-158, 3.5, 92, 10, -4], [-118, 6, 110, 10, 0], [-78, 7, 115, 9], [-38, 7, 115, 9],
			[-8, 4, 113, 10], [18, 1.5, 114, 10, -2], [34, 0.3, 98, 10, -5],
		],
		"defaults": {"wall": 1, "surf": S.GRASS, "shoulder": 7.0, "slope": 0.035},
		"zones": [
			{"from": 9.6, "to": 10.45, "surf": S.METAL, "slope": 0.0, "sh": 0.8},
			{"from": 14.85, "to": 16.1, "tunnel": 1, "sh": 1.2},
			{"from": 16.92, "to": 17.28, "gap": 1, "wall": 0},
			{"from": 16.6, "to": 16.92, "wall": 0},
			{"from": 17.28, "to": 17.6, "wall": 0},
		],
		"features": [
			{"kind": "ramp", "u0": 16.72, "u1": 16.91, "d0": -10.0, "d1": 10.0, "h": 1.5},
			{"kind": "boost", "u0": 16.2, "u1": 16.3, "d0": -6.0, "d1": -2.0},
			{"kind": "boost", "u0": 16.2, "u1": 16.3, "d0": 2.0, "d1": 6.0},
			{"kind": "boost", "u0": 1.45, "u1": 1.55, "d0": -2.0, "d1": 2.0},
			{"kind": "bump", "u0": 5.6, "u1": 5.95, "d0": -14.0, "d1": 14.0, "h": 0.6},
		],
		"water": [[16.9, 17.3]],
		"boxes": [1.75, 6.55, 11.45, 18.2],
		"coins": [[0.7, 1.3, -5.0], [3.3, 3.9, 4.0], [8.2, 8.8, 0.0], [12.3, 12.9, -4.0], [14.2, 14.7, 3.0]],
		"hazards": {"kind": "schafe", "u0": 11.6, "u1": 12.7, "count": 4},
		"start_u": 0.55,
		"sun": Vector3(-48, -35, 0), "music": "music_stonecart_wiesen",
	}


# --- 2: Rotfels-Schlucht -------------------------------------------------------------------------
## Canyon aus rotem Sandstein: Start im Talgrund, Staubteufel um den Tafelberg, Klippenweg ohne Bande,
## Felsbogen-Brücke hoch über der Startgeraden, Sprung über die Schlucht, alte Mine.

static func _schlucht() -> Dictionary:
	return {
		"id": "schlucht", "name": "Rotfels-Schlucht", "theme": "wueste",
		"pts": [
			[-60, 0, 0, 10], [20, 0, 0, 10], [80, 0, -5, 10, 3], [125, 1, 25, 10, 5], [130, 3, 75, 10, 3],
			[110, 6, 120, 10, 4], [60, 10, 135, 9, 0, 3, 5], [0, 14, 130, 9, 0, 3, 5], [-50, 16, 115, 9, 4, 3, 4],
			[-85, 16, 80, 9, 5], [-80, 15, 40, 8.5, 0, 1, 1], [-50, 14, -20, 8.5, 0, 1, 1], [-30, 12, -60, 9],
			[-60, 9, -110, 10, -4], [-110, 6, -120, 10], [-160, 3, -90, 10, -4], [-170, 1, -40, 10, -3],
			[-130, 0, 10, 10], [-95, 0, 5, 10],
		],
		"defaults": {"wall": 1, "surf": S.SAND, "shoulder": 6.0, "slope": 0.05},
		"zones": [
			{"from": 5.7, "to": 8.6, "wall_r": 0},
			{"from": 9.7, "to": 11.6, "surf": S.STONE, "slope": 0.0},
			{"from": 13.55, "to": 13.82, "gap": 1, "wall": 0},
			{"from": 13.4, "to": 13.55, "wall": 0},
			{"from": 13.82, "to": 13.95, "wall": 0},
			{"from": 15.6, "to": 16.6, "surf": S.DIRT},
		],
		"features": [
			{"kind": "ramp", "u0": 13.38, "u1": 13.54, "d0": -10.0, "d1": 10.0, "h": 1.6},
			{"kind": "boost", "u0": 12.75, "u1": 12.85, "d0": -3.0, "d1": 3.0},
			{"kind": "boost", "u0": 16.5, "u1": 16.6, "d0": -6.0, "d1": -2.0},
			{"kind": "boost", "u0": 16.5, "u1": 16.6, "d0": 2.0, "d1": 6.0},
			{"kind": "bump", "u0": 3.5, "u1": 3.75, "d0": -14.0, "d1": 14.0, "h": 0.5},
			{"kind": "bump", "u0": 4.1, "u1": 4.35, "d0": -14.0, "d1": 14.0, "h": 0.5},
		],
		"water": [],
		"boxes": [1.6, 5.4, 9.5, 14.4],
		"coins": [[0.3, 1.0, 4.0], [3.6, 4.4, -3.0], [6.4, 7.2, -3.0], [11.8, 12.5, 0.0], [16.8, 17.5, 3.0]],
		"hazards": {"kind": "staubteufel", "u0": 3.6, "u1": 5.2, "count": 3},
		"start_u": 0.35,
		"sun": Vector3(-40, 60, 0), "music": "music_stonecart_schlucht",
	}


# --- 3: Rankenstadt ---------------------------------------------------------------------------------
## Überwucherte, verlassene Großstadt (Jumpocalypse): Kanalstraße, rechtwinklige Häuserblocks mit
## verlassenen Autos, Hochstraße über die Startgerade, Sprung über die eingestürzte Fahrbahn, Trümmerregen.

static func _stadt() -> Dictionary:
	return {
		"id": "stadt", "name": "Rankenstadt", "theme": "stadt",
		"pts": [
			[0, 0, 60, 10], [0, 0, -20, 10], [0, 0, -90, 10], [-10, 0, -130, 10, -3], [-50, 0, -145, 10],
			[-110, 0, -140, 10, -3], [-145, 0, -115, 10, -3], [-150, 0, -70, 10], [-130, 1, -40, 10, 3],
			[-90, 5, -30, 9, 0, 1, 1], [-40, 9, -30, 9, 0, 1, 1], [20, 10, -30, 9, 0, 1, 1], [70, 10, -40, 9, 0, 1, 1],
			[110, 9, -20, 9, 5, 1, 1], [120, 8, 30, 9, 0, 1, 1], [110, 4, 80, 10, 0, 1, 1], [70, 1, 110, 10],
			[25, 0, 115, 10], [2, 0, 100, 10, -3],
		],
		"defaults": {"wall": 1, "surf": S.STONE, "shoulder": 4.0, "slope": 0.0},
		"zones": [
			{"from": 8.6, "to": 15.4, "surf": S.ROAD},
			{"from": 14.0, "to": 14.3, "gap": 1, "wall": 0},
			{"from": 13.85, "to": 14.0, "wall": 0},
			{"from": 14.3, "to": 14.42, "wall": 0},
		],
		"features": [
			{"kind": "ramp", "u0": 13.82, "u1": 13.99, "d0": -9.0, "d1": 9.0, "h": 1.5},
			{"kind": "boost", "u0": 13.45, "u1": 13.55, "d0": -3.0, "d1": 3.0},
			{"kind": "boost", "u0": 1.5, "u1": 1.6, "d0": 2.0, "d1": 6.0},
			{"kind": "boost", "u0": 7.3, "u1": 7.4, "d0": -6.0, "d1": -2.0},
		],
		"water": [],
		"boxes": [1.55, 5.5, 10.6, 16.6],
		"coins": [[0.4, 1.2, -4.0], [4.4, 5.0, 0.0], [8.8, 9.6, 0.0], [11.3, 12.0, 3.0], [16.9, 17.8, -3.0]],
		"hazards": {"kind": "truemmer", "u0": 10.0, "u1": 12.8, "count": 3},
		"start_u": 0.45,
		"sun": Vector3(-55, -25, 0), "music": "music_stonecart_stadt",
	}


# --- 4: Sternenbahn -----------------------------------------------------------------------------------
## Leuchtende Bahn im All (Orbitwerk): kaum Banden, Wendel um einen Planeten, Sprung mit wenig
## Schwerkraft über eine Lücke, Asteroiden kreuzen die Bahn, Dyson-Ringe im Hintergrund.

static func _sterne() -> Dictionary:
	var pts: Array = [[0, 0, 60, 9.5], [0, 0, 0, 9.5], [0, 1, -50, 9.5], [-25, 2, -88, 9.5, -6], [-70, 4, -100, 9.5],
		[-110, 5, -100, 9.5]]
	for k in 13:
		var th := TAU * k / 12.0
		var y := 6.0 + 18.0 * th / TAU
		pts.append([snappedf(-140.0 - 45.0 * sin(th), 0.1), snappedf(y, 0.1), snappedf(-55.0 - 45.0 * cos(th), 0.1),
			9.0, -9.0 if k > 0 and k < 12 else -4.0])
	pts.append_array([[-185, 24, -100, 9.5], [-215, 23.5, -72, 9.5, -8], [-226, 22, -25, 9.5], [-216, 20, 25, 9.5],
		[-200, 18, 55, 9.5], [-178, 12, 88, 9.5], [-150, 9, 108, 9.5, -5], [-100, 6, 126, 9.5], [-45, 3, 132, 9.5],
		[-5, 1.5, 122, 9.5, -8], [12, 0.5, 100, 9.5, -6]])
	return {
		"id": "sterne", "name": "Sternenbahn", "theme": "all",
		"pts": pts,
		"defaults": {"wall": 0, "surf": S.GLOW, "shoulder": 0.6, "slope": 0.0},
		"zones": [
			{"from": 0.0, "to": 2.2, "wall": 1},
			{"from": 2.2, "to": 3.8, "wall_r": 1},
			{"from": 5.5, "to": 18.5, "wall_l": 1},
			{"from": 22.35, "to": 22.75, "gap": 1},
			{"from": 27.0, "to": 29.6, "wall_r": 1},
		],
		"features": [
			{"kind": "ramp", "u0": 22.12, "u1": 22.34, "d0": -9.5, "d1": 9.5, "h": 1.7},
			{"kind": "boost", "u0": 21.6, "u1": 21.7, "d0": -5.0, "d1": -1.0},
			{"kind": "boost", "u0": 21.6, "u1": 21.7, "d0": 1.0, "d1": 5.0},
			{"kind": "boost", "u0": 1.4, "u1": 1.5, "d0": -2.0, "d1": 2.0},
			{"kind": "boost", "u0": 25.2, "u1": 25.3, "d0": -2.0, "d1": 2.0},
		],
		"low_gravity": [[21.9, 23.4]],
		"water": [],
		"boxes": [1.75, 8.0, 19.4, 24.6],
		"coins": [[0.6, 1.3, 3.0], [11.0, 12.5, -3.0], [19.8, 20.8, 0.0], [23.6, 24.3, 0.0], [26.5, 27.3, -3.0]],
		"hazards": {"kind": "asteroiden", "u0": 26.0, "u1": 28.5, "count": 4},
		"start_u": 0.5,
		"sun": Vector3(-30, 40, 0), "music": "music_stonecart_sterne",
	}
