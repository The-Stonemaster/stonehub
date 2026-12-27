class_name GGSave
extends RefCounted
## Spielstände von Goldgestein: drei Plätze, je Platz ein Ordner user://goldgestein/platz_N/ (auf dem Deck
## ~/.local/share/stonehub/goldgestein/platz_N/) mit
##   stand.json     Geld, Gold, Kurs, Felder, Fahrzeuge (Lage, Inhalt), Anlage, Statistik
##   gelaende.bin   Höhenfeld mit Schichten und Gold (GGTerrain.to_bytes, komprimiert)
##
## Atomar geschrieben (temporäre Datei, dann umbenennen; erst das Gelände, dann der Stand). Unlesbare Dateien
## werden als .kaputt aufbewahrt, der Platz gilt dann als leer. Versionsübergreifend: Formatversion je Datei,
## Umwandlungskette (_migrate), unbekannte Felder aus neueren Versionen bleiben erhalten und werden
## zurückgeschrieben.
##
## Formatversionen:
##   1  (Stonehub 0.26.0 bis 0.29) altes Höhenfeld – lässt sich nicht übernehmen: Der Platz zeigt „frühere Version“,
##      ein neues Spiel legt die alten Dateien als .v1 daneben
##   2  (ab Stonehub 0.30.0) neue Erdphysik

const VERSION := 2
const FIRST := 2                 ## ältere Formate lassen sich nicht laden
const SLOTS := 3
const MAX_JSON := 8_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "stand", "anlage"]

static var dir := "user://goldgestein"   ## für Tests änderbar


static func slot_dir(slot: int) -> String:
	return dir + "/platz_%d" % slot


static func stand_path(slot: int) -> String:
	return slot_dir(slot) + "/stand.json"


static func terrain_path(slot: int) -> String:
	return slot_dir(slot) + "/gelaende.bin"


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(stand_path(slot)) and FileAccess.file_exists(terrain_path(slot))


## Kurzinfo für das Titelmenü: {} = leer, sonst {"geld", "zeit", "felder", "gold", "gespeichert"}
static func summary(slot: int) -> Dictionary:
	if not exists(slot):
		return {}
	var d = _read_json(stand_path(slot))
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("stand")) != TYPE_DICTIONARY:
		return {"kaputt": true}
	if _version(d) < FIRST:
		return {"alt": true, "gespeichert": str(d.get("gespeichert", ""))}
	var st: Dictionary = d["stand"]
	var cl = st.get("felder", [1])
	return {
		"geld": GGState._num(st.get("geld", 0), -1e12, 1e12),
		"zeit": GGState._num(st.get("spielzeit", 0), 0, 1e9),
		"felder": cl.size() if cl is Array else 1,
		"gold": GGState._num(st.get("tresor", 0), 0, 1e12),
		"gespeichert": str(d.get("gespeichert", "")),
	}


## Speichert Stand und Gelände. extra: unbekannte Felder aus dem geladenen Stand (werden behalten).
static func save(slot: int, state: GGState, plant: GGPlant, terrain: GGTerrain, extra := {}) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(slot_dir(slot)))
	_keep_old(slot)
	if not _write_bytes(terrain_path(slot), terrain.to_bytes()):
		return false
	var d: Dictionary = extra.duplicate(true)
	d["version"] = VERSION
	d["spielversion"] = str(ProjectSettings.get_setting("application/config/version", ""))
	d["gespeichert"] = Time.get_datetime_string_from_system(false, true)
	d["stand"] = state.to_dict()
	d["anlage"] = plant.to_dict()
	return _write_json(stand_path(slot), d)


## Lädt einen Platz in state/plant/terrain. Rückgabe: {"ok": bool, "extra": {…}, "kaputt": bool}
static func load_slot(slot: int, state: GGState, plant: GGPlant, terrain: GGTerrain) -> Dictionary:
	var out := {"ok": false, "extra": {}, "kaputt": false}
	if not exists(slot):
		return out
	var raw = _read_json(stand_path(slot))
	var bytes := FileAccess.get_file_as_bytes(terrain_path(slot))
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("stand")) != TYPE_DICTIONARY:
		_keep_broken(stand_path(slot))
		out["kaputt"] = true
		return out
	if _version(raw) < FIRST:
		out["alt"] = true
		return out
	var d := _migrate(raw.duplicate(true))
	if not terrain.from_bytes(bytes):
		_keep_broken(terrain_path(slot))
		out["kaputt"] = true
		return out
	state.from_dict(d["stand"])
	var an = d.get("anlage", {})
	plant.from_dict(an if an is Dictionary else {})
	var extra := {}
	for k in d:
		if not KNOWN.has(str(k)):
			extra[str(k)] = d[k]
	out["ok"] = true
	out["extra"] = extra
	return out


static func delete_slot(slot: int) -> void:
	for p: String in [stand_path(slot), terrain_path(slot)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


static func _version(d: Dictionary) -> int:
	var v = d.get("version", 1)
	return int(v) if v is int or v is float else 1


## Dateien eines nicht mehr ladbaren Formats beiseitelegen, bevor ein neues Spiel den Platz belegt
static func _keep_old(slot: int) -> void:
	var d = _read_json(stand_path(slot)) if exists(slot) else null
	if d is Dictionary and _version(d) < FIRST:
		for p: String in [stand_path(slot), terrain_path(slot)]:
			DirAccess.rename_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".v%d" % _version(d)))


static func _migrate(d: Dictionary) -> Dictionary:
	# Bisher nur Format 2. Künftige Umwandlungen hier Schritt für Schritt ergänzen.
	return d


static func _read_json(p: String) -> Variant:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var parsed = null
	if f.get_length() <= MAX_JSON:
		var json := JSON.new()
		if json.parse(f.get_as_text()) == OK:
			parsed = json.data
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else null


static func _write_json(p: String, content: Dictionary) -> bool:
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(JSON.stringify(content, "\t", false, true))
	f.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(p)) == OK


static func _write_bytes(p: String, data: PackedByteArray) -> bool:
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_buffer(data)
	f.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(p)) == OK


static func _keep_broken(p: String) -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".kaputt"))
	push_warning("Goldgestein: Datei unlesbar – Kopie behalten: %s.kaputt" % p)
