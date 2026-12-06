class_name SSBoats
extends RefCounted
## Die acht Boote von Schwimmstein: Daten für Physik, Modell und Bootswahl.
##
## Rumpf als Spanten (vom Heck +z zum Bug −z, vorwärts ist −z): [z, halbe Breite Deck, halbe Breite Kimm,
## Kiel-y, Kimm-y, Deck-y]. Daraus entstehen Auftriebssäulen (Fläche × Höhe), die in jedem Physikschritt so tief
## eintauchen, wie das Wasser an ihrer Stelle steht – Auftrieb, Krängung, Trimm und Schaukeln in Wellen ergeben
## sich daraus von selbst. Masse und Schwerpunkt enthalten die Fahrerin (60 kg).

const RHO := 1000.0
const G := 9.81


static func all() -> Array[Dictionary]:
	return [kajak(), ruderboot(), tretboot(), schlauchboot(), sportboot(), jetski(), luftkissen(), segeljolle()]


static func kajak() -> Dictionary:
	return {
		"id": "kajak", "name": "Kajak", "kind": "paddle", "group": "Muskelkraft",
		"info": "Schmal, schnell gepaddelt und kippelig. LT und RT paddeln links und rechts – abwechselnd geradeaus, einseitig eine Kurve.",
		"stats": ["Doppelpaddel", "82 kg", "bis 8 km/h", "kentert leicht, Eskimorolle mit Y"],
		"mass": 82.0, "com": Vector3(0, 0.1, 0.15), "inertia": Vector3(52, 55, 7), "roll_damp": 2.4,
		"stations": [[2.15, 0.03, 0.02, 0.03, 0.06, 0.16], [1.6, 0.19, 0.15, -0.07, -0.03, 0.18],
			[0.8, 0.30, 0.26, -0.12, -0.06, 0.21], [0.0, 0.32, 0.28, -0.13, -0.07, 0.24],
			[-0.8, 0.29, 0.25, -0.12, -0.06, 0.22], [-1.6, 0.17, 0.13, -0.06, -0.02, 0.19],
			[-2.15, 0.03, 0.02, 0.05, 0.08, 0.18]],
		"n_lat": 2, "cf": 0.006, "c_lat": 1.6, "c_vert": 1.8, "lin_vert": 30.0,
		"wave": [0.02, 2.4, false], "plane_k": 0.0, "added": Vector3(0.6, 0.8, 0.08), "added_rot": 0.3,
		"thrust": 150.0, "steer_max": 0.0,
		"bow": Vector3(0, 0, -2.0), "stern": Vector3(0, 0, 2.0), "wake_size": 0.35,
		"cam": [5.2, 9.0], "cam_h": 0.9, "seat": Vector3(0, -0.06, 0.25), "pose": "kayak",
		"deck_open": [[-0.15, 0.6], 0.2], "color": Color(0.98, 0.72, 0.18),
	}


static func ruderboot() -> Dictionary:
	return {
		"id": "ruderboot", "name": "Ruderboot", "kind": "oars", "group": "Muskelkraft",
		"info": "Gemütliches Holzboot mit zwei Riemen. Du sitzt rückwärts zur Fahrtrichtung. LT und RT ziehen die Riemen links und rechts.",
		"stats": ["zwei Riemen", "180 kg", "bis 7 km/h", "dreht auf der Stelle"],
		"mass": 180.0, "com": Vector3(0, 0.1, 0.1), "inertia": Vector3(180, 200, 55),
		"stations": [[1.8, 0.56, 0.46, -0.06, -0.02, 0.42], [1.2, 0.68, 0.56, -0.15, -0.06, 0.40],
			[0.4, 0.72, 0.60, -0.18, -0.07, 0.40], [-0.4, 0.68, 0.56, -0.17, -0.06, 0.42],
			[-1.2, 0.48, 0.38, -0.12, -0.03, 0.46], [-1.8, 0.05, 0.03, -0.02, 0.05, 0.52]],
		"n_lat": 3, "cf": 0.007, "c_lat": 1.1, "c_vert": 1.6, "lin_vert": 40.0,
		"wave": [0.03, 2.2, false], "plane_k": 0.0, "added": Vector3(0.5, 0.8, 0.1), "added_rot": 0.3,
		"thrust": 190.0, "steer_max": 0.0,
		"bow": Vector3(0, 0, -1.7), "stern": Vector3(0, 0, 1.7), "wake_size": 0.45,
		"cam": [6.0, 10.0], "cam_h": 1.0, "seat": Vector3(0, 0.12, 0.05), "pose": "row",
		"oarlock": Vector3(0.74, 0.46, -0.3), "color": Color(0.62, 0.40, 0.24),
	}


static func tretboot() -> Dictionary:
	return {
		"id": "tretboot", "name": "Tretboot", "kind": "pedal", "group": "Muskelkraft",
		"info": "Ein weißer Schwan auf zwei Schwimmern – kaum umzuwerfen. RT tritt vorwärts, LT rückwärts, der Stick lenkt das Ruder.",
		"stats": ["Schaufelrad", "220 kg", "bis 6 km/h", "sehr stabil, lenkt nur in Fahrt"],
		"mass": 220.0, "com": Vector3(0, 0.25, 0.1), "inertia": Vector3(210, 260, 140),
		"stations": [[1.55, 0.18, 0.12, -0.05, -0.02, 0.18], [1.0, 0.24, 0.20, -0.17, -0.08, 0.18],
			[0.0, 0.25, 0.21, -0.20, -0.09, 0.18], [-1.0, 0.24, 0.20, -0.16, -0.07, 0.20],
			[-1.6, 0.08, 0.05, -0.02, 0.04, 0.24]],
		"pontoons": [-0.66, 0.66], "n_lat": 1, "cf": 0.008, "c_lat": 1.3, "c_vert": 2.2, "lin_vert": 50.0,
		"wave": [0.035, 2.0, false], "plane_k": 0.0, "added": Vector3(0.6, 0.9, 0.1), "added_rot": 0.3,
		"thrust": 95.0, "steer_max": 0.6, "rudder_k": 70.0, "rudder": Vector3(0, -0.15, 1.5),
		"bow": Vector3(0, 0, -1.5), "stern": Vector3(0, 0, 1.5), "wake_size": 0.5,
		"cam": [6.2, 10.0], "cam_h": 1.1, "seat": Vector3(-0.38, 0.42, 0.25), "pose": "pedal",
		"color": Color(0.96, 0.97, 0.98),
	}


static func schlauchboot() -> Dictionary:
	return {
		"id": "schlauchboot", "name": "Schlauchboot", "kind": "outboard", "group": "Motorboote",
		"info": "Leichtes Schlauchboot mit 15-PS-Außenborder. Du lenkst mit der Pinne – der Motor dreht mit, darum lenkt es auch langsam gut.",
		"stats": ["Außenborder 15 PS", "190 kg", "bis 34 km/h", "kommt ins Gleiten"],
		"mass": 190.0, "com": Vector3(0, 0.08, 0.55), "inertia": Vector3(210, 240, 70),
		"stations": [[1.9, 0.84, 0.60, -0.10, -0.08, 0.34], [1.2, 0.85, 0.62, -0.12, -0.08, 0.34],
			[0.2, 0.85, 0.62, -0.12, -0.08, 0.34], [-0.8, 0.80, 0.56, -0.09, -0.05, 0.36],
			[-1.5, 0.58, 0.36, -0.02, 0.02, 0.42], [-1.95, 0.20, 0.08, 0.10, 0.14, 0.48]],
		"n_lat": 3, "cf": 0.0065, "c_lat": 0.9, "c_vert": 2.0, "lin_vert": 40.0,
		"wave": [0.10, 2.4, true], "plane_k": 9.0, "added": Vector3(0.4, 0.7, 0.06), "added_rot": 0.25,
		"thrust": 1650.0, "reverse": 0.4, "spool": 0.35, "steer_max": 0.45, "prop_v": 14.0, "yaw_damp": 2.0, "bank": 0.18, "prop": Vector3(0, -0.32, 2.1),
		"bow": Vector3(0, 0, -1.8), "stern": Vector3(0, 0, 1.8), "wake_size": 0.8,
		"cam": [6.5, 11.0], "cam_h": 1.0, "seat": Vector3(0.48, 0.30, 1.35), "pose": "tiller",
		"color": Color(0.95, 0.46, 0.20),
	}


static func sportboot() -> Dictionary:
	return {
		"id": "sportboot", "name": "Sportboot", "kind": "sterndrive", "group": "Motorboote",
		"info": "Offenes Sportboot mit Z-Antrieb. Schwer und satt im Wasser, hebt bei Tempo den Bug und gleitet dann flach über das Wasser.",
		"stats": ["Z-Antrieb 150 PS", "1,2 t", "bis 62 km/h", "Bugwelle, tiefes Kielwasser"],
		"mass": 1210.0, "com": Vector3(0, 0.05, 0.45), "inertia": Vector3(3300, 3800, 900),
		"stations": [[2.8, 1.10, 0.92, -0.32, -0.10, 0.62], [1.8, 1.15, 0.96, -0.38, -0.11, 0.64],
			[0.6, 1.16, 0.95, -0.42, -0.11, 0.68], [-0.6, 1.08, 0.84, -0.40, -0.07, 0.74],
			[-1.7, 0.80, 0.52, -0.30, 0.02, 0.80], [-2.5, 0.36, 0.14, -0.10, 0.22, 0.86],
			[-2.85, 0.04, 0.02, 0.10, 0.36, 0.88]],
		"n_lat": 3, "cf": 0.005, "c_lat": 1.0, "c_vert": 2.2, "lin_vert": 60.0,
		"wave": [0.12, 3.0, true], "plane_k": 10.0, "added": Vector3(0.35, 0.6, 0.05), "added_rot": 0.2,
		"thrust": 5600.0, "reverse": 0.35, "spool": 0.7, "steer_max": 0.42, "prop_v": 24.0, "bank": 0.3, "prop": Vector3(0, -0.6, 2.9),
		"bow": Vector3(0, 0, -2.6), "stern": Vector3(0, 0, 2.6), "wake_size": 1.0,
		"cam": [9.5, 15.0], "cam_h": 1.4, "seat": Vector3(0.5, 0.32, 0.3), "pose": "wheel",
		"color": Color(0.96, 0.97, 0.98),
	}


static func jetski() -> Dictionary:
	return {
		"id": "jetski", "name": "Jetski", "kind": "jet", "group": "Exoten",
		"info": "Wendig und schnell. Gelenkt wird nur mit dem Wasserstrahl – ohne Gas dreht er kaum. Leg dich in die Kurve!",
		"stats": ["Wasserstrahl", "390 kg", "bis 68 km/h", "lenkt nur mit Schub"],
		"mass": 390.0, "com": Vector3(0, 0.12, 0.25), "inertia": Vector3(300, 330, 75),
		"stations": [[1.55, 0.52, 0.40, -0.16, -0.08, 0.30], [0.8, 0.58, 0.46, -0.24, -0.10, 0.34],
			[0.0, 0.58, 0.45, -0.26, -0.10, 0.38], [-0.8, 0.50, 0.36, -0.22, -0.05, 0.40],
			[-1.35, 0.30, 0.16, -0.10, 0.04, 0.40], [-1.6, 0.05, 0.03, 0.04, 0.12, 0.38]],
		"n_lat": 2, "cf": 0.005, "c_lat": 1.1, "c_vert": 2.2, "lin_vert": 45.0,
		"wave": [0.10, 2.4, true], "plane_k": 11.0, "added": Vector3(0.4, 0.6, 0.05), "added_rot": 0.2,
		"thrust": 3300.0, "reverse": 0.3, "spool": 0.25, "steer_max": 0.42, "prop_v": 30.0, "roll_damp": 2.5, "yaw_damp": 1.3, "bank": 0.12, "prop": Vector3(0, -0.24, 1.45),
		"bow": Vector3(0, 0, -1.4), "stern": Vector3(0, 0, 1.4), "wake_size": 0.75,
		"cam": [6.0, 10.0], "cam_h": 1.2, "seat": Vector3(0, 0.62, 0.35), "pose": "jetski",
		"color": Color(0.12, 0.62, 0.66),
	}


static func luftkissen() -> Dictionary:
	return {
		"id": "luftkissen", "name": "Luftkissenboot", "kind": "hover", "group": "Exoten",
		"info": "Schwebt auf einem Luftkissen – fast ohne Reibung. Es rutscht wie auf Eis, treibt im Luftzug und fährt sogar über die Stege.",
		"stats": ["Propeller + Hubgebläse", "540 kg", "bis 50 km/h", "rutscht, fährt an Land"],
		"mass": 540.0, "com": Vector3(0, 0.45, 0.15), "inertia": Vector3(700, 900, 420),
		"stations": [[2.05, 0.95, 0.85, 0.10, 0.12, 0.62], [1.2, 1.08, 1.0, 0.08, 0.10, 0.62],
			[0.0, 1.10, 1.02, 0.08, 0.10, 0.62], [-1.2, 1.06, 0.96, 0.08, 0.10, 0.62],
			[-2.05, 0.80, 0.66, 0.12, 0.16, 0.62]],
		"n_lat": 3, "cf": 0.004, "c_lat": 0.6, "c_vert": 2.0, "lin_vert": 60.0,
		"wave": [0.0, 3.0, false], "plane_k": 0.0, "added": Vector3(0.05, 0.1, 0.02), "added_rot": 0.05,
		"thrust": 2100.0, "reverse": 0.5, "spool": 0.5, "steer_max": 0.6, "prop": Vector3(0, 1.35, 1.75),
		"cushion": [Vector3(-0.9, 0.0, -1.6), Vector3(0.9, 0.0, -1.6), Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0),
			Vector3(-0.9, 0.0, 1.6), Vector3(0.9, 0.0, 1.6)],
		"hover_gap": 0.22, "cushion_k": 30000.0, "cushion_d": 2600.0,
		"bow": Vector3(0, 0, -2.0), "stern": Vector3(0, 0, 2.0), "wake_size": 0.3,
		"cam": [8.0, 13.0], "cam_h": 1.4, "seat": Vector3(-0.42, 0.72, -0.25), "pose": "hover",
		"color": Color(0.96, 0.52, 0.16),
	}


static func segeljolle() -> Dictionary:
	return {
		"id": "segeljolle", "name": "Segeljolle", "kind": "sail", "group": "Segeljolle",
		"info": "Kleine Jolle mit Großsegel. Der Luftzug in den Hallen treibt sie an – genau gegen den Wind geht es nicht. RT holt die Schot dicht, LT fiert sie.",
		"stats": ["Großsegel 8 m²", "160 kg", "bis 14 km/h", "Segel trimmen, Schwert"],
		"mass": 160.0, "com": Vector3(0, 0.18, 0.2), "inertia": Vector3(240, 260, 140),
		"stations": [[2.1, 0.66, 0.52, -0.05, -0.02, 0.32], [1.4, 0.78, 0.62, -0.12, -0.04, 0.33],
			[0.4, 0.80, 0.65, -0.15, -0.05, 0.35], [-0.6, 0.74, 0.58, -0.14, -0.03, 0.37],
			[-1.5, 0.48, 0.32, -0.09, 0.02, 0.40], [-2.1, 0.04, 0.02, 0.02, 0.10, 0.44]],
		"n_lat": 3, "cf": 0.006, "c_lat": 1.0, "c_vert": 1.8, "lin_vert": 40.0,
		"wave": [0.04, 2.5, true], "plane_k": 4.0, "added": Vector3(0.5, 0.7, 0.08), "added_rot": 0.3,
		"thrust": 0.0, "steer_max": 0.6, "rudder_k": 110.0, "rudder": Vector3(0, -0.35, 2.2),
		"sail_area": 8.0, "mast": Vector3(0, 0.35, -0.75), "mast_h": 6.2, "boom_len": 2.6, "ce_h": 2.3,
		"board": Vector3(0, -0.6, 0.1), "board_k": 900.0,
		"bow": Vector3(0, 0, -2.0), "stern": Vector3(0, 0, 2.0), "wake_size": 0.5,
		"cam": [8.5, 13.5], "cam_h": 1.8, "seat": Vector3(0.45, 0.32, 1.0), "pose": "sail",
		"color": Color(0.94, 0.95, 0.97),
	}


## Auftriebssäulen aus den Spanten: [Unterkante (lokal), Fläche, Höhe, Länge des Abschnitts]
static func samples(def: Dictionary) -> Array:
	var out := []
	var st: Array = def["stations"]
	var nl := int(def["n_lat"])
	var offs: Array = def.get("pontoons", [0.0])
	for off: float in offs:
		for i in st.size() - 1:
			var a: Array = st[i]
			var b: Array = st[i + 1]
			var dz := absf(float(b[0]) - float(a[0]))
			var zm := (float(a[0]) + float(b[0])) / 2.0
			var hb := (float(a[1]) + float(b[1])) / 2.0
			var hc := (float(a[2]) + float(b[2])) / 2.0
			var yk := (float(a[3]) + float(b[3])) / 2.0
			var yc := (float(a[4]) + float(b[4])) / 2.0
			var yd := (float(a[5]) + float(b[5])) / 2.0
			var hw := (hb + hc) / 2.0
			for j in nl:
				var fx := ((j + 0.5) / nl) * 2.0 - 1.0
				var yb := lerpf(yk, yc, absf(fx))
				out.append([Vector3(off + fx * hw, yb, zm), dz * 2.0 * hw / nl, maxf(0.05, yd - yb), dz])
	return out


## Verdrängung (m³), wenn die Wasserlinie bei y = wl liegt (für Tests und Abstimmung).
static func displaced(def: Dictionary, wl: float) -> float:
	var v := 0.0
	for s: Array in samples(def):
		var p: Vector3 = s[0]
		v += float(s[1]) * clampf(wl - p.y, 0.0, float(s[2]))
	return v
