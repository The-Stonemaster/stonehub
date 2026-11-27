class_name GCParts
extends RefCounted
## Teilekatalog von Galactic Crystal.
##
## Jedes Teil ist in Grundstellung (Drehung 0) beschrieben: Breite w × Höhe h in Rasterfeldern,
## „vorne“ ist oben (−y). Drehung r = 0..3 bedeutet r × 90° im Uhrzeigersinn.
## Das Cockpit zeigt in Grundstellung nach oben; Triebwerke stoßen nach unten aus (also nach hinten,
## wenn sie gleich gedreht sind wie das Cockpit).
##
## Werte (ohne Gewicht – mehr Teile sind immer besser):
##   turn   Wendigkeit in °/s
##   cargo  Laderaum in Kristallen
##   drones Anzahl Drohnen
##   boost  Boost-Dauer in Sekunden
##   thrust Schub (zählt nur, wenn das Triebwerk nach hinten zeigt)

const CATALOG := {
	"core": {"name": "Kern", "w": 1, "h": 1, "price": 0, "buy": false,
		"desc": "Herz des Schiffs: Grundantrieb, Boost 1,5 s und 10 Laderaum. Fest in der Mitte.",
		"cargo": 10, "boost": 1.5},
	"cockpit": {"name": "Cockpit", "w": 1, "h": 1, "price": 0, "buy": false,
		"desc": "Bestimmt, wo vorne ist. Genau eins pro Schiff."},
	"block": {"name": "Block", "w": 1, "h": 1, "price": 20, "buy": true,
		"desc": "Einfaches Verbindungsstück für die Form deines Schiffs."},
	"wing_s": {"name": "Mini-Flügel", "w": 1, "h": 1, "price": 60, "buy": true,
		"desc": "Kleiner Flügel: etwas wendiger.", "turn": 25.0},
	"wing_m": {"name": "Flügel mittel", "w": 2, "h": 1, "price": 160, "buy": true,
		"desc": "Mittlerer Flügel: deutlich wendiger.", "turn": 45.0},
	"wing_l": {"name": "Flügel groß", "w": 3, "h": 1, "price": 360, "buy": true,
		"desc": "Großer Flügel: sehr wendig.", "turn": 70.0},
	"cargo": {"name": "Cargo-Behälter", "w": 1, "h": 1, "price": 90, "buy": true,
		"desc": "Lagert 25 Kristalle.", "cargo": 25},
	"cargo_l": {"name": "Cargo-Behälter groß", "w": 2, "h": 2, "price": 420, "buy": true,
		"desc": "Großer Behälter für 120 Kristalle.", "cargo": 120},
	"bay": {"name": "Drone Bay", "w": 1, "h": 1, "price": 220, "buy": true,
		"desc": "Bringt eine Abbau-Drohne mit.", "drones": 1},
	"bay_2": {"name": "Drone Bay doppelt", "w": 2, "h": 1, "price": 520, "buy": true,
		"desc": "Zwei Abbau-Drohnen.", "drones": 2},
	"tank_s": {"name": "Boost-Tank klein", "w": 1, "h": 1, "price": 80, "buy": true,
		"desc": "Boost hält 0,6 s länger.", "boost": 0.6},
	"tank": {"name": "Boost-Tank", "w": 1, "h": 2, "price": 170, "buy": true,
		"desc": "Boost hält 1,5 s länger.", "boost": 1.5},
	"thr": {"name": "Boost-Triebwerk", "w": 1, "h": 2, "price": 200, "buy": true,
		"desc": "Mehr Schub für Reise- und Boost-Tempo. Wirkt nur nach hinten zeigend.", "thrust": 1.0},
	"thr_w": {"name": "Boost-Triebwerk breit", "w": 2, "h": 1, "price": 260, "buy": true,
		"desc": "Zwei Düsen nebeneinander. Wirkt nur nach hinten zeigend.", "thrust": 1.2},
	"thr_l": {"name": "Boost-Triebwerk groß", "w": 2, "h": 2, "price": 650, "buy": true,
		"desc": "Sehr viel Schub. Wirkt nur nach hinten zeigend.", "thrust": 2.6},
}

## Reihenfolge im Shop und im Lager.
const ORDER := ["block", "wing_s", "wing_m", "wing_l", "cargo", "cargo_l", "bay", "bay_2",
	"tank_s", "tank", "thr", "thr_w", "thr_l", "cockpit"]

const THRUSTERS := ["thr", "thr_w", "thr_l"]

## Blickrichtung je Drehung (Grundstellung zeigt nach oben).
const FACING := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


static func has(id: String) -> bool:
	return CATALOG.has(id)


static func info(id: String) -> Dictionary:
	return CATALOG.get(id, {})


static func display_name(id: String) -> String:
	return str(info(id).get("name", id))


static func stat(id: String, key: String) -> float:
	return float(info(id).get(key, 0.0))


static func is_thruster(id: String) -> bool:
	return id in THRUSTERS


## Größe nach Drehung (Breite, Höhe in Feldern).
static func size(id: String, rot: int) -> Vector2i:
	var d := info(id)
	var w := int(d.get("w", 1))
	var h := int(d.get("h", 1))
	return Vector2i(h, w) if posmod(rot, 2) == 1 else Vector2i(w, h)


## Belegte Felder relativ zum linken oberen Feld (Anker) nach Drehung.
static func cells(id: String, rot: int) -> Array[Vector2i]:
	var s := size(id, rot)
	var out: Array[Vector2i] = []
	for y in s.y:
		for x in s.x:
			out.append(Vector2i(x, y))
	return out


static func facing(rot: int) -> Vector2i:
	return FACING[posmod(rot, 4)]


static func size_text(id: String) -> String:
	var d := info(id)
	return "%d×%d" % [int(d.get("w", 1)), int(d.get("h", 1))]


## Kurze Beschreibung der Wirkung für Shop und Garage.
static func effect_text(id: String) -> String:
	var d := info(id)
	var parts: Array[String] = []
	if d.has("turn"):
		parts.append("Wendigkeit +%d °/s" % int(d["turn"]))
	if d.has("cargo"):
		parts.append("Laderaum +%d" % int(d["cargo"]))
	if d.has("drones"):
		parts.append("%d Drohne%s" % [int(d["drones"]), "n" if int(d["drones"]) > 1 else ""])
	if d.has("boost"):
		parts.append("Boost +%s s" % str(snappedf(float(d["boost"]), 0.1)).replace(".", ","))
	if d.has("thrust"):
		parts.append("Schub %s" % str(snappedf(float(d["thrust"]), 0.1)).replace(".", ","))
	if parts.is_empty():
		return "Verbindungsstück" if id == "block" else ("Bestimmt vorne" if id == "cockpit" else "")
	return ", ".join(parts)
