class_name GCDesign
extends RefCounted
## Bauplan eines Schiffs auf dem quadratischen Raster.
##
## Der Kern liegt immer auf Feld (0, 0); das Raster reicht von −RADIUS bis +RADIUS.
## Jedes Teil: {"id", "x", "y", "rot"} – (x, y) ist das linke obere Feld nach Drehung.
## Vorne ist, wohin das Cockpit zeigt. Triebwerke wirken nur, wenn sie gleich gedreht sind wie
## das Cockpit (dann stoßen sie nach hinten aus).

const RADIUS := 6

const BASE_CRUISE := 170.0
const CRUISE_PER_THRUST := 12.0
const MAX_CRUISE := 330.0
const BASE_BOOST_SPEED := 320.0
const BOOST_PER_THRUST := 55.0
const MAX_BOOST_SPEED := 760.0
const BASE_TURN := 150.0
const MAX_TURN := 540.0
const BASE_GRIP := 2.4
const GRIP_PER_TURN := 0.012   ## je °/s Flügel-Wendigkeit: weniger Nachgleiten
const MAX_GRIP := 6.0

var parts: Array[Dictionary] = []


static func default_design() -> GCDesign:
	var d := GCDesign.new()
	d.parts = [
		{"id": "core", "x": 0, "y": 0, "rot": 0},
		{"id": "cockpit", "x": 0, "y": -1, "rot": 0},
		{"id": "wing_s", "x": -1, "y": 0, "rot": 0},
		{"id": "wing_s", "x": 1, "y": 0, "rot": 0},
	]
	return d


## Schiff für einen neuen Spielstand: Startschiff plus eine einfache Drone Bay hinter dem Kern.
static func start_design() -> GCDesign:
	var d := default_design()
	d.place("bay", 0, 1, 0)
	return d


func duplicate_design() -> GCDesign:
	var d := GCDesign.new()
	for p in parts:
		d.parts.append(p.duplicate())
	return d


# --- Belegung --------------------------------------------------------------------

## Feld → Index des Teils.
func occupancy() -> Dictionary:
	var occ := {}
	for i in parts.size():
		for c in part_cells(parts[i]):
			occ[c] = i
	return occ


static func part_cells(p: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var anchor := Vector2i(int(p["x"]), int(p["y"]))
	for c in GCParts.cells(p["id"], int(p["rot"])):
		out.append(anchor + c)
	return out


func index_at(cell: Vector2i) -> int:
	return occupancy().get(cell, -1)


static func in_grid(cell: Vector2i) -> bool:
	return absi(cell.x) <= RADIUS and absi(cell.y) <= RADIUS


## Passt das Teil frei auf das Raster? (ignore = Index, der beim Prüfen nicht zählt)
func can_place(id: String, x: int, y: int, rot: int, ignore := -1) -> bool:
	if not GCParts.has(id) or id == "core":
		return false
	var occ := occupancy()
	for c in GCParts.cells(id, rot):
		var cell := Vector2i(x, y) + c
		if not in_grid(cell):
			return false
		if occ.has(cell) and occ[cell] != ignore:
			return false
	return true


func place(id: String, x: int, y: int, rot: int) -> bool:
	if not can_place(id, x, y, rot):
		return false
	parts.append({"id": id, "x": x, "y": y, "rot": posmod(rot, 4)})
	return true


## Entfernt das Teil auf dem Feld (nicht den Kern) und gibt es zurück, sonst {}.
func remove_at(cell: Vector2i) -> Dictionary:
	var i := index_at(cell)
	if i < 0 or parts[i]["id"] == "core":
		return {}
	var p: Dictionary = parts[i]
	parts.remove_at(i)
	return p


## Dreht ein eingebautes Teil an Ort und Stelle (Anker bleibt), wenn es passt.
func rotate_at(cell: Vector2i) -> bool:
	var i := index_at(cell)
	if i < 0 or parts[i]["id"] == "core":
		return false
	var p: Dictionary = parts[i]
	var r := posmod(int(p["rot"]) + 1, 4)
	if not can_place(p["id"], int(p["x"]), int(p["y"]), r, i):
		return false
	p["rot"] = r
	return true


func count(id: String) -> int:
	var n := 0
	for p in parts:
		if p["id"] == id:
			n += 1
	return n


func cockpit() -> Dictionary:
	for p in parts:
		if p["id"] == "cockpit":
			return p
	return {}


## Vorne als Rasterrichtung (Cockpit), ohne Cockpit nach oben.
func forward() -> Vector2i:
	var c := cockpit()
	return GCParts.facing(int(c["rot"])) if not c.is_empty() else Vector2i(0, -1)


func forward_rot() -> int:
	var c := cockpit()
	return int(c["rot"]) if not c.is_empty() else 0


## Indizes der Teile, die über Nachbarfelder mit dem Kern verbunden sind.
func connected_indices() -> Dictionary:
	var occ := occupancy()
	var seen := {}
	var core_i: int = occ.get(Vector2i.ZERO, -1)
	if core_i < 0:
		return seen
	var stack: Array[int] = [core_i]
	seen[core_i] = true
	while not stack.is_empty():
		var i: int = stack.pop_back()
		for c in part_cells(parts[i]):
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var j: int = occ.get(c + d, -1)
				if j >= 0 and not seen.has(j):
					seen[j] = true
					stack.append(j)
	return seen


func disconnected_indices() -> Array[int]:
	var conn := connected_indices()
	var out: Array[int] = []
	for i in parts.size():
		if not conn.has(i):
			out.append(i)
	return out


func thruster_effective(p: Dictionary) -> bool:
	return GCParts.is_thruster(p["id"]) and int(p["rot"]) == forward_rot()


## Probleme, die das Losfliegen verhindern.
func problems() -> Array[String]:
	var out: Array[String] = []
	if count("core") != 1:
		out.append("Kern fehlt")
	var cockpits := count("cockpit")
	if cockpits == 0:
		out.append("Kein Cockpit eingebaut")
	elif cockpits > 1:
		out.append("Nur ein Cockpit erlaubt")
	var loose := disconnected_indices().size()
	if loose > 0:
		out.append("%d Teil%s ohne Verbindung zum Kern" % [loose, "e" if loose > 1 else ""])
	return out


## Hinweise, die das Fliegen nicht verhindern.
func warnings() -> Array[String]:
	var out: Array[String] = []
	var bad := 0
	for p in parts:
		if GCParts.is_thruster(p["id"]) and not thruster_effective(p):
			bad += 1
	if bad > 0:
		out.append("%d Triebwerk%s zeigt nicht nach hinten – wirkungslos" % [bad, "e" if bad > 1 else ""])
	return out


# --- Werte -----------------------------------------------------------------------

## Werte des Schiffs; nur mit dem Kern verbundene Teile zählen.
func stats() -> Dictionary:
	var conn := connected_indices()
	var turn_bonus := 0.0
	var cargo := 0.0
	var drones := 0
	var boost := 0.0
	var thrust := 0.0
	var thr_ok := 0
	var thr_all := 0
	for i in parts.size():
		if not conn.has(i):
			continue
		var p := parts[i]
		var id: String = p["id"]
		turn_bonus += GCParts.stat(id, "turn")
		cargo += GCParts.stat(id, "cargo")
		drones += int(GCParts.stat(id, "drones"))
		boost += GCParts.stat(id, "boost")
		if GCParts.is_thruster(id):
			thr_all += 1
			if thruster_effective(p):
				thr_ok += 1
				thrust += GCParts.stat(id, "thrust")
	return {
		"cruise": minf(BASE_CRUISE + thrust * CRUISE_PER_THRUST, MAX_CRUISE),
		"boost_speed": minf(BASE_BOOST_SPEED + thrust * BOOST_PER_THRUST, MAX_BOOST_SPEED),
		"turn": minf(BASE_TURN + turn_bonus, MAX_TURN),
		"grip": minf(BASE_GRIP + turn_bonus * GRIP_PER_TURN, MAX_GRIP),
		"boost_time": boost,
		"cargo": int(cargo),
		"drones": drones,
		"thrust": thrust,
		"thrusters_ok": thr_ok,
		"thrusters_all": thr_all,
	}


## Größte Ausdehnung in Feldern (für den Kamera-Zoom).
func extent() -> int:
	var lo := Vector2i(0, 0)
	var hi := Vector2i(0, 0)
	for c in occupancy().keys():
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	return maxi(hi.x - lo.x, hi.y - lo.y) + 1


# --- Speichern -------------------------------------------------------------------

func to_array() -> Array:
	var out := []
	for p in parts:
		out.append({"id": p["id"], "x": int(p["x"]), "y": int(p["y"]), "rot": int(p["rot"])})
	return out


## Liest einen gespeicherten Bauplan. Ungültige Einträge werden übersprungen; fehlt der Kern
## oder ist nichts Brauchbares da, gibt es das Startschiff.
static func from_array(data) -> GCDesign:
	var d := GCDesign.new()
	if typeof(data) != TYPE_ARRAY:
		return default_design()
	d.parts.append({"id": "core", "x": 0, "y": 0, "rot": 0})
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var id := str(e.get("id", ""))
		if id == "core" or not GCParts.has(id):
			continue
		var x := int(e.get("x", 0))
		var y := int(e.get("y", 0))
		var r := posmod(int(e.get("rot", 0)), 4)
		d.place(id, x, y, r)
	if d.count("cockpit") == 0 and d.parts.size() == 1:
		return default_design()
	return d
