class_name PSSave
extends RefCounted
## Spielstände von Pokestein: drei Plätze user://pokestein/slot_1.json … slot_3.json
## (auf dem Deck ~/.local/share/stonehub/pokestein/).
##
## Wie die übrigen Spiele: atomar geschrieben (temporäre Datei, dann umbenennen), unlesbare Dateien werden
## leise übergangen und als .kaputt aufbewahrt, Formatversion je Datei mit Umwandlungskette, Unbekanntes aus
## neueren Versionen bleibt erhalten (siehe PSGame.extra), eine neuere Formatversion bleibt stehen.
##
## Formatversionen:
##   1  (ab Stonehub 0.22.0)

const VERSION := 1
const SLOTS := 3
const MAX_BYTES := 4_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "spiel"]

static var dir := "user://pokestein"   ## für Tests änderbar


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [dir, slot]


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


## Übersicht: [{slot, exists, ok, name, spieler, tafel, chronik, zeit, ort, unix}]
static func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, SLOTS + 1):
		var e := {"slot": i, "exists": exists(i), "ok": false, "name": "Leer", "spieler": "", "tafel": 0, "chronik": 0,
			"zeit": 0.0, "ort": "", "unix": 0}
		if e["exists"]:
			var raw = _read(slot_path(i))
			if typeof(raw) == TYPE_DICTIONARY and typeof(raw.get("spiel")) == TYPE_DICTIONARY:
				var sd: Dictionary = raw["spiel"]
				e["ok"] = true
				e["name"] = _nice_date(str(raw.get("gespeichert", "?")).replace("T", " "))
				e["unix"] = int(raw.get("gespeichert_unix", 0))
				e["spieler"] = str(sd.get("name", "?")).substr(0, 10)
				var tf = sd.get("tafel", [])
				e["tafel"] = (tf as Array).size() if typeof(tf) == TYPE_ARRAY else 0
				var ca = sd.get("gefangen", [])
				e["chronik"] = (ca as Array).size() if typeof(ca) == TYPE_ARRAY else 0
				e["zeit"] = float(sd.get("spielzeit", 0.0)) if typeof(sd.get("spielzeit", 0.0)) in [TYPE_INT, TYPE_FLOAT] else 0.0
				var map := str(sd.get("karte", ""))
				e["ort"] = String(PSMaps.get_map(map).get("name", "")) if PSMaps.has_map(map) else ""
			else:
				e["name"] = "Unlesbar"
		out.append(e)
	return out


static func newest_slot() -> int:
	var best := 0
	var best_t := -1
	for e in list_slots():
		if e["ok"] and int(e["unix"]) > best_t:
			best_t = int(e["unix"])
			best = int(e["slot"])
	return best


static func _nice_date(s: String) -> String:
	if s.length() >= 16 and s[4] == "-" and s[7] == "-":
		return "%s.%s.%s %s" % [s.substr(8, 2), s.substr(5, 2), s.substr(0, 4), s.substr(11, 5)]
	return s


static func play_time_text(sec: float) -> String:
	var m := int(sec / 60.0)
	return "%d:%02d h" % [m / 60, m % 60]


static func delete_slot(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot)))


static func save_game(slot: int, g: PSGame, file_version: int = VERSION) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var out := {}
	var top_extra = g.extra.get("_datei", {})
	if typeof(top_extra) == TYPE_DICTIONARY:
		for k in top_extra:
			out[k] = top_extra[k]
	out["version"] = maxi(VERSION, file_version)
	out["spielversion"] = GCSave.game_version()
	out["gespeichert"] = Time.get_datetime_string_from_system(false, true)
	out["gespeichert_unix"] = int(Time.get_unix_time_from_system())
	var sd := g.to_dict()
	sd.erase("_datei")
	out["spiel"] = sd
	return _write(slot_path(slot), out)


## Ergebnis: {"ok": bool, "game": PSGame, "version": int, "kaputt": bool}
static func load_game(slot: int) -> Dictionary:
	var out := {"ok": false, "kaputt": false}
	if not exists(slot):
		return out
	var raw = _read(slot_path(slot))
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("spiel")) != TYPE_DICTIONARY:
		out["kaputt"] = true
		_keep_broken(slot_path(slot))
		return out
	var d := _migrate(raw.duplicate(true))
	var g := PSGame.from_dict(d["spiel"])
	var top := {}
	for k in d:
		if not KNOWN.has(str(k)):
			top[str(k)] = d[k]
	if not top.is_empty():
		g.extra["_datei"] = top
	if not PSMaps.has_map(g.map_id):
		g.map_id = "kieselbach"
		g.pos = Vector2i(15, 9)
	out["game"] = g
	out["version"] = int(raw.get("version", 1)) if typeof(raw.get("version", 1)) in [TYPE_INT, TYPE_FLOAT] else 1
	out["ok"] = true
	return out


static func _migrate(d: Dictionary) -> Dictionary:
	# Bisher nur Format 1. Künftige Umwandlungen hier Schritt für Schritt ergänzen.
	return d


static func _read(p: String) -> Variant:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var parsed = null
	if f.get_length() <= MAX_BYTES:
		var json := JSON.new()
		if json.parse(f.get_as_text()) == OK:
			parsed = json.data
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else null


static func _write(p: String, content: Dictionary) -> bool:
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(JSON.stringify(content, "", true, true))
	f.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(p)) == OK


static func _keep_broken(p: String) -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".kaputt"))
	push_warning("Pokestein: Spielstand unlesbar – Kopie behalten: %s.kaputt" % p)
