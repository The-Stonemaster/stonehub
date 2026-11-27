class_name GCSave
extends RefCounted
## Spielstand von Galactic Crystal: Credits, Ladung, Lager, Schiff und Statistik.
## Datei: user://galactic_crystal.json (auf dem Deck ~/.local/share/stonehub/galactic_crystal.json).
## Geschrieben wird atomar: erst in eine temporäre Datei, dann umbenennen.

const FILE := "user://galactic_crystal.json"
const VERSION := 1

static var path := FILE  ## für Tests änderbar


static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"credits": 0,
		"cargo": 0,
		"lager": {},
		"ship": GCDesign.default_design().to_array(),
		"stats": {"verdient": 0, "kristalle": 0, "abgebaut": 0},
	}


const MAX_BYTES := 1_000_000  ## größer kann ein echter Spielstand nicht werden


static func load_game() -> Dictionary:
	var data := defaults()
	if not FileAccess.file_exists(path):
		return data
	var parsed = null
	var f := FileAccess.open(path, FileAccess.READ)
	if f != null and f.get_length() <= MAX_BYTES:
		var json := JSON.new()  # Instanz statt JSON.parse_string: meldet Fehler leise über den Rückgabewert
		if json.parse(f.get_as_text()) == OK:
			parsed = json.data
	if f != null:
		f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		# Kopie behalten, damit der alte Stand nicht beim nächsten Speichern verloren ist
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".kaputt"))
		push_warning("Galactic Crystal: Spielstand unlesbar – starte neu (Kopie: %s.kaputt)" % path)
		return data
	data["credits"] = _count(parsed.get("credits", 0))
	data["cargo"] = _count(parsed.get("cargo", 0))
	var lager := {}
	var raw_lager = parsed.get("lager", {})
	if typeof(raw_lager) == TYPE_DICTIONARY:
		for id in raw_lager.keys():
			var n := _count(raw_lager[id])
			if GCParts.has(str(id)) and str(id) != "core" and n > 0:
				lager[str(id)] = n
	data["lager"] = lager
	if parsed.has("ship"):
		data["ship"] = GCDesign.from_array(parsed["ship"]).to_array()
	var raw_stats = parsed.get("stats", {})
	if typeof(raw_stats) == TYPE_DICTIONARY:
		for k in data["stats"].keys():
			data["stats"][k] = _count(raw_stats.get(k, 0))
	return data


## Zahl aus dem Spielstand lesen: alles, was keine Zahl ist, wird 0; nie negativ.
static func _count(v) -> int:
	match typeof(v):
		TYPE_INT:
			return maxi(0, v)
		TYPE_FLOAT:
			return maxi(0, int(clampf(v, 0.0, 1e15)))
		TYPE_STRING:
			return maxi(0, v.to_int()) if v.is_valid_int() else 0
	return 0


static func save_game(data: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK
