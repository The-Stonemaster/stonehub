class_name WWSave
extends RefCounted
## Spielstände von Würfelwelt: drei Welten (Slots).
##
## Ordner je Welt: user://wuerfelwelt/welt_1 … welt_3 (auf dem Deck ~/.local/share/stonehub/wuerfelwelt/)
##   welt.json        Seed, Spielmodus, Tageszeit, Spieler, Inventar, Statistik
##   chunks/r_X_Z/    alle besuchten Chunks (Blöcke, Tiere, Truhen, Öfen) – siehe WWWorld
## Geschrieben wird atomar (temporäre Datei, dann umbenennen).
##
## Versionsübergreifend (wie Galactic Crystal): Formatversion je Datei, ältere Formate werden Schritt
## für Schritt umgewandelt, Unbekanntes aus neueren Versionen bleibt erhalten und wird zurückgeschrieben,
## eine neuere Versionsnummer bleibt stehen. Block-IDs und Gegenstands-IDs ändern nie ihre Bedeutung.
##
## Formatversionen:
##   1  (ab Stonehub 0.11.0)

const VERSION := 1
const SLOTS := 3
const MAX_BYTES := 2_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "erstellt", "seed", "modus",
	"zeit", "tag", "spieler", "inventar", "auswahl", "statistik"]

static var dir := "user://wuerfelwelt"    ## für Tests änderbar


static func world_dir(slot: int) -> String:
	return dir.path_join("welt_%d" % slot)


static func meta_path(slot: int) -> String:
	return world_dir(slot).path_join("welt.json")


static func valid_slot(slot: int) -> bool:
	return slot >= 1 and slot <= SLOTS


static func defaults() -> Dictionary:
	return {"version": VERSION, "seed": 0, "modus": "ueberleben", "zeit": 0.08, "tag": 1, "spieler": {},
		"inventar": [], "auswahl": 0, "statistik": {"abgebaut": 0, "gesetzt": 0, "hergestellt": 0}}


## Kurzinfo: {slot, state ("leer" | "ok" | "kaputt"), name, modus, tag, spielversion, unix}
static func slot_info(slot: int) -> Dictionary:
	var info := {"slot": slot, "state": "leer", "name": "", "modus": "", "tag": 1, "spielversion": "", "unix": 0}
	if not FileAccess.file_exists(meta_path(slot)):
		return info
	var raw = _read(meta_path(slot))
	if typeof(raw) != TYPE_DICTIONARY:
		info["state"] = "kaputt"
		return info
	var d := parse(raw)
	info["state"] = "ok"
	info["name"] = display_name(str(d.get("gespeichert", "")))
	info["modus"] = d["modus"]
	info["tag"] = int(d["tag"])
	info["spielversion"] = str(d.get("spielversion", ""))
	info["unix"] = int(d.get("gespeichert_unix", 0))
	return info


static func all_infos() -> Array:
	var out := []
	for i in range(1, SLOTS + 1):
		out.append(slot_info(i))
	return out


static func latest_slot() -> int:
	var best := 0
	var best_t := -1
	for info in all_infos():
		if info["state"] == "ok" and int(info["unix"]) > best_t:
			best_t = int(info["unix"])
			best = int(info["slot"])
	return best


static func has_any() -> bool:
	return latest_slot() > 0


static func load_meta(slot: int) -> Dictionary:
	if not valid_slot(slot) or not FileAccess.file_exists(meta_path(slot)):
		return {}
	var raw = _read(meta_path(slot))
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	return parse(raw)


static func save_meta(slot: int, data: Dictionary) -> bool:
	if not valid_slot(slot):
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(world_dir(slot)))
	var path := meta_path(slot)
	if FileAccess.file_exists(path) and typeof(_read(path)) != TYPE_DICTIONARY:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".kaputt"))
	data["gespeichert_unix"] = int(Time.get_unix_time_from_system())
	data["gespeichert"] = Time.get_datetime_string_from_system(false, false)
	data["spielversion"] = GCSave.game_version()
	return _write(path, to_file(data))


## Neue Welt anlegen (alte Welt im Slot wird vorher gelöscht).
static func new_world(slot: int, mode: String, seed_v: int) -> Dictionary:
	delete_slot(slot)
	var d := defaults()
	d["seed"] = seed_v
	d["modus"] = mode
	d["erstellt"] = Time.get_datetime_string_from_system(false, false)
	save_meta(slot, d)
	return d


## Löscht eine Welt (nur innerhalb von user://wuerfelwelt/welt_N, Verknüpfungen werden nicht verfolgt).
static func delete_slot(slot: int) -> bool:
	if not valid_slot(slot):
		return false
	var root := ProjectSettings.globalize_path(world_dir(slot))
	if not DirAccess.dir_exists_absolute(root):
		return false
	_remove_tree(root)
	return not DirAccess.dir_exists_absolute(root)


static func _remove_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	for sub in d.get_directories():
		var p := path.path_join(sub)
		if DirAccess.open(p) != null and not d.is_link(sub):
			_remove_tree(p)
		else:
			DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(path)


# --- Format -------------------------------------------------------------------------------------

static func parse(raw: Dictionary) -> Dictionary:
	var src := _migrate(raw.duplicate(true))
	var d := defaults()
	var fv := _int(raw.get("version", 1))
	if fv > VERSION:
		d["_version"] = fv
	d["seed"] = int(src.get("seed", 0)) if typeof(src.get("seed")) in [TYPE_INT, TYPE_FLOAT] else 0
	d["modus"] = "kreativ" if str(src.get("modus", "")) == "kreativ" else "ueberleben"
	d["zeit"] = clampf(float(src.get("zeit", 0.08)) if typeof(src.get("zeit")) in [TYPE_INT, TYPE_FLOAT] else 0.08, 0.0, 0.9999)
	d["tag"] = maxi(1, _int(src.get("tag", 1)))
	if typeof(src.get("spieler")) == TYPE_DICTIONARY:
		d["spieler"] = src["spieler"]
	if typeof(src.get("inventar")) == TYPE_ARRAY:
		d["inventar"] = src["inventar"]
	d["auswahl"] = clampi(_int(src.get("auswahl", 0)), 0, 8)
	if typeof(src.get("statistik")) == TYPE_DICTIONARY:
		for k in src["statistik"]:
			d["statistik"][str(k)] = _int(src["statistik"][k])
	for k in ["spielversion", "gespeichert", "erstellt"]:
		if typeof(src.get(k)) == TYPE_STRING:
			d[k] = src[k]
	d["gespeichert_unix"] = _int(src.get("gespeichert_unix", 0))
	var extra := {}
	for k in src.keys():
		if not KNOWN.has(str(k)):
			extra[str(k)] = src[k]
	if not extra.is_empty():
		d["_extra"] = extra
	return d


static func to_file(data: Dictionary) -> Dictionary:
	var out := {}
	var extra = data.get("_extra", {})
	if typeof(extra) == TYPE_DICTIONARY:
		for k in extra:
			out[k] = extra[k]
	for k in data:
		if not str(k).begins_with("_"):
			out[k] = data[k]
	out["version"] = maxi(VERSION, int(data.get("_version", VERSION)))
	return out


static func _migrate(d: Dictionary) -> Dictionary:
	# Bisher nur Format 1. Künftige Umwandlungen hier Schritt für Schritt ergänzen.
	return d


static func display_name(stamp: String) -> String:
	return GCSave.display_name(stamp)


static func _int(v) -> int:
	match typeof(v):
		TYPE_INT:
			return maxi(0, v)
		TYPE_FLOAT:
			return maxi(0, int(clampf(v, 0.0, 1e15)))
		TYPE_STRING:
			return maxi(0, v.to_int()) if v.is_valid_int() else 0
	return 0


static func _read(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var parsed = null
	if f.get_length() <= MAX_BYTES:
		var json := JSON.new()
		if json.parse(f.get_as_text()) == OK:
			parsed = json.data
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else null


static func _write(path: String, content: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(JSON.stringify(content, "\t"))
	f.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK
