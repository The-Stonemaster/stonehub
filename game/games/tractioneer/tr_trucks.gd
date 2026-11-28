class_name TRTrucks
extends RefCounted
## Fahrzeugdaten für Tractioneer. Koordinaten im Fahrzeug: x rechts, y oben, −z vorne;
## Ursprung in der Mitte zwischen den Achsen auf Höhe der Radmitten in Ruhelage.
##
##   Bison 6×6 – schwerer Allrad-LKW mit Pritsche (angelehnt an Ural/ZIL)
##   Dachs 4×4 – kompakter Geländewagen-LKW (angelehnt an Unimog/GAZ-66)
## Beide: Einzelradaufhängung, Hinterachse(n) immer angetrieben, Vorderachse per Allrad zuschaltbar,
## Differentialsperre für alle Achsen, Automatik mit Untersetzung (Low).

static func all() -> Array[Dictionary]:
	return [bison(), dachs()]


static func by_id(id: String) -> Dictionary:
	for t in all():
		if t["id"] == id:
			return t
	return bison()


static func bison() -> Dictionary:
	return {
		"id": "bison",
		"name": "Bison 6×6",
		"drive_label": "6×6",
		"info": "Schwerer Allrad-LKW mit Pritsche. Drei Achsen und viel Kraft, braucht aber Platz und frisst sich im Schlamm schnell fest.",
		"mass": 9200.0,
		"com": Vector3(0.0, 0.55, 0.0),
		"inertia": Vector3(40000.0, 42000.0, 7500.0),   # Nicken (x), Gieren (y), Rollen (z)
		"wheel_radius": 0.6,
		"wheel_width": 0.42,
		"wheel_inertia": 30.0,
		"track": 2.0,
		"travel_up": 0.24,
		"travel_down": 0.22,
		"zeta_bump": 0.3,
		"zeta_rebound": 0.5,
		"anti_roll": 0.25,
		"axles": [
			{"z": -2.3, "steer": true, "drive": 2},
			{"z": 1.25, "steer": false, "drive": 1},
			{"z": 2.65, "steer": false, "drive": 1},
		],
		"max_steer": 0.6,
		"steer_rate": 1.0,
		"engine": {
			"torque": 950.0, "idle": 700.0, "max": 2300.0, "inertia": 1.6,
			"curve": [Vector2(0, 0.55), Vector2(700, 0.74), Vector2(1100, 0.93), Vector2(1450, 1.0),
				Vector2(1900, 0.92), Vector2(2300, 0.76), Vector2(2600, 0.4)],
			"power_label": "230 PS · 950 Nm",
			"sound_pitch": 0.92,
		},
		"gears": [6.2, 3.4, 1.9, 1.15, 0.8],
		"reverse": 6.0,
		"low": 2.15,
		"final_drive": 7.5,
		"clutch_max": 2600.0,
		"shift_time": 0.5,
		"brake": 9000.0,
		"handbrake": 7000.0,
		"hold": 5500.0,
		"cd_a": 6.0,
		# Kollision des Aufbaus (Mitte, Größe); Unterkante Rahmen 0,5 m über dem Boden
		"boxes": [
			[Vector3(0, 0.25, -0.1), Vector3(1.15, 0.5, 7.1)],     # Rahmen
			[Vector3(0, 1.15, -2.75), Vector3(1.8, 1.1, 1.8)],    # Motorhaube
			[Vector3(0, 1.75, -1.1), Vector3(2.3, 1.7, 1.6)],     # Fahrerhaus
			[Vector3(0, 1.35, 1.75), Vector3(2.44, 0.9, 3.7)],    # Pritsche
			[Vector3(0, 0.45, -2.3), Vector3(2.4, 0.5, 1.3)],     # Kotflügel vorne
			[Vector3(0, 0.62, 1.95), Vector3(2.44, 0.24, 2.9)],   # Kotflügel hinten
		],
		# Unterboden-Punkte (sitzen im tiefen Schlamm auf)
		"belly": [Vector3(0, 0.0, -2.9), Vector3(0, 0.0, -1.0), Vector3(0, 0.0, 0.6),
			Vector3(0, 0.0, 1.95), Vector3(0, 0.0, 3.3)],
		"exhaust": Vector3(-1.2, 2.75, -1.95),
		"camera_dist": [10.5, 16.0],
		"length": 7.4,
	}


static func dachs() -> Dictionary:
	return {
		"id": "dachs",
		"name": "Dachs 4×4",
		"drive_label": "4×4",
		"info": "Kompakter Geländewagen-LKW. Leicht und wendig, kommt mit langen Federwegen über fast jede Kuppe.",
		"mass": 5200.0,
		"com": Vector3(0.0, 0.6, -0.1),
		"inertia": Vector3(14000.0, 15000.0, 3600.0),
		"wheel_radius": 0.53,
		"wheel_width": 0.36,
		"wheel_inertia": 18.0,
		"track": 1.8,
		"travel_up": 0.26,
		"travel_down": 0.24,
		"zeta_bump": 0.3,
		"zeta_rebound": 0.5,
		"anti_roll": 0.2,
		"axles": [
			{"z": -1.55, "steer": true, "drive": 2},
			{"z": 1.55, "steer": false, "drive": 1},
		],
		"max_steer": 0.65,
		"steer_rate": 1.2,
		"engine": {
			"torque": 560.0, "idle": 750.0, "max": 2800.0, "inertia": 0.9,
			"curve": [Vector2(0, 0.55), Vector2(750, 0.75), Vector2(1200, 0.94), Vector2(1600, 1.0),
				Vector2(2200, 0.93), Vector2(2800, 0.74), Vector2(3100, 0.4)],
			"power_label": "150 PS · 560 Nm",
			"sound_pitch": 1.12,
		},
		"gears": [6.0, 3.3, 1.8, 1.0],
		"reverse": 5.6,
		"low": 2.0,
		"final_drive": 6.8,
		"clutch_max": 1500.0,
		"shift_time": 0.4,
		"brake": 6000.0,
		"handbrake": 4500.0,
		"hold": 3600.0,
		"cd_a": 4.6,
		"boxes": [
			[Vector3(0, 0.2, 0.0), Vector3(1.0, 0.5, 4.9)],       # Rahmen
			[Vector3(0, 1.0, -2.25), Vector3(1.6, 0.8, 0.9)],     # Haube
			[Vector3(0, 1.55, -1.25), Vector3(2.1, 1.5, 1.6)],    # Fahrerhaus
			[Vector3(0, 1.0, 1.25), Vector3(2.16, 0.75, 2.8)],    # Pritsche
			[Vector3(0, 0.5, -1.55), Vector3(2.22, 0.36, 1.2)],   # Kotflügel vorne
			[Vector3(0, 0.5, 1.55), Vector3(2.22, 0.36, 1.2)],    # Kotflügel hinten
		],
		"belly": [Vector3(0, -0.05, -2.0), Vector3(0, -0.05, 0.0), Vector3(0, -0.05, 2.0)],
		"exhaust": Vector3(1.08, 2.45, -1.95),
		"camera_dist": [8.5, 13.0],
		"length": 5.3,
	}
