class_name GCSave
extends RefCounted
## Spielstände von Galactic Crystal: drei Speicherslots.
##
## Dateien: user://galactic_crystal/slot_1.json … slot_3.json
## (auf dem Deck ~/.local/share/stonehub/galactic_crystal/).
## Geschrieben wird atomar: erst in eine temporäre Datei, dann umbenennen.
##
## Versionsübergreifend:
##   - Jede Datei trägt ihre Formatversion ("version"). Ältere Formate werden beim Laden Schritt für
##     Schritt auf das aktuelle Format gebracht (_migrate). Für jede künftige Formatänderung kommt dort
##     ein weiterer Schritt dazu – alte Spielstände bleiben so immer ladbar.
##   - Fehlende Felder bekommen Standardwerte, falsche Datentypen werden abgefangen.
##   - Was diese Version nicht kennt (Felder, Teile im Lager oder am Schiff aus einer neueren Version),
##     bleibt erhalten und wird beim Speichern unverändert zurückgeschrieben. Ein Stand aus einer
##     neueren Version behält seine Versionsnummer. So geht auch nach einem Rollback nichts verloren.
##
## Formatversionen:
##   1  (Stonehub 0.5.0–0.6.0) eine Datei user://galactic_crystal.json, Währung "credits"
##   2  (ab Stonehub 0.7.0)    drei Slots, Währung "kristalle" (1 eingesammelter Kristall = 1 Kristall,
##                              Preise ÷ 10), Zeitstempel "gespeichert"

const VERSION := 2
const SLOTS := 3
const START_KRISTALLE := 50
const MAX_BYTES := 1_000_000  ## größer kann ein echter Spielstand nicht werden

## Felder, die diese Version kennt (alles andere wird aufbewahrt)
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "kristalle", "cargo",
	"lager", "ship", "stats"]

static var dir := "user://galactic_crystal"          ## für Tests änderbar
static var legacy_path := "user://galactic_crystal.json"  ## Spielstand aus Format 1


static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"kristalle": START_KRISTALLE,
		"cargo": 0,
		"lager": {},
		"ship": GCDesign.start_design().to_array(),  # mit einfacher Drone Bay
		"stats": {"verdient": 0, "gesammelt": 0, "abgebaut": 0},
	}


static func slot_path(slot: int) -> String:
	return dir.path_join("slot_%d.json" % slot)


static func valid_slot(slot: int) -> bool:
	return slot >= 1 and slot <= SLOTS


# --- Slots ----------------------------------------------------------------------------

## Kurzinfo für die Slot-Liste:
## {slot, state ("leer" | "ok" | "kaputt"), name (Datum und Uhrzeit), kristalle, spielversion, unix}
static func slot_info(slot: int) -> Dictionary:
	var info := {"slot": slot, "state": "leer", "name": "", "kristalle": 0, "spielversion": "", "unix": 0}
	if not FileAccess.file_exists(slot_path(slot)):
		return info
	var raw = _read(slot_path(slot))
	if typeof(raw) != TYPE_DICTIONARY:
		info["state"] = "kaputt"
		return info
	var d := parse(raw)
	info["state"] = "ok"
	info["name"] = display_name(str(d.get("gespeichert", "")))
	info["kristalle"] = int(d["kristalle"])
	info["spielversion"] = str(d.get("spielversion", ""))
	info["unix"] = int(d.get("gespeichert_unix", 0))
	return info


static func all_infos() -> Array:
	var out := []
	for i in range(1, SLOTS + 1):
		out.append(slot_info(i))
	return out


## Slot mit dem neuesten Spielstand (0, wenn es keinen gibt).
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


## Lädt einen Slot. Leer oder unlesbar → leeres Dictionary.
static func load_slot(slot: int) -> Dictionary:
	if not valid_slot(slot) or not FileAccess.file_exists(slot_path(slot)):
		return {}
	var raw = _read(slot_path(slot))
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	return parse(raw)


## Speichert in einen Slot und setzt Zeitstempel und Spielversion (auch in data).
static func save_slot(slot: int, data: Dictionary) -> bool:
	if not valid_slot(slot):
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := slot_path(slot)
	# Ein unlesbarer Stand wird vor dem Überschreiben als Kopie aufbewahrt
	if FileAccess.file_exists(path) and typeof(_read(path)) != TYPE_DICTIONARY:
		_keep_broken(path)
	data["gespeichert_unix"] = int(Time.get_unix_time_from_system())
	data["gespeichert"] = Time.get_datetime_string_from_system(false, false)
	data["spielversion"] = game_version()
	return _write(path, to_file(data))


static func delete_slot(slot: int) -> bool:
	if not valid_slot(slot) or not FileAccess.file_exists(slot_path(slot)):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot))) == OK


## Übernimmt einen Spielstand aus Format 1 (eine Datei, bis Stonehub 0.6.0) in Slot 1,
## sofern noch kein Slot belegt ist. Die alte Datei bleibt als .uebernommen erhalten.
## Gibt den Slot zurück (0, wenn nichts übernommen wurde).
static func import_legacy() -> int:
	if not FileAccess.file_exists(legacy_path):
		return 0
	for i in range(1, SLOTS + 1):
		if FileAccess.file_exists(slot_path(i)):
			return 0
	var abs_old := ProjectSettings.globalize_path(legacy_path)
	var raw = _read(legacy_path)
	if typeof(raw) != TYPE_DICTIONARY:
		DirAccess.rename_absolute(abs_old, abs_old + ".kaputt")
		return 0
	var d := parse(raw)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	# Benannt nach dem Zeitpunkt, an dem der alte Stand zuletzt gespeichert wurde
	var mtime := int(FileAccess.get_modified_time(legacy_path))
	if mtime <= 0:
		mtime = int(Time.get_unix_time_from_system())
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	d["gespeichert_unix"] = mtime
	d["gespeichert"] = Time.get_datetime_string_from_unix_time(mtime + bias, false)
	d["spielversion"] = str(raw.get("spielversion", "0.6.0"))
	if not _write(slot_path(1), to_file(d)):
		return 0
	DirAccess.rename_absolute(abs_old, abs_old + ".uebernommen")
	return 1


# --- Format ---------------------------------------------------------------------------

## Rohdaten (beliebige Formatversion) → Spielstand im aktuellen Format.
static func parse(raw: Dictionary) -> Dictionary:
	var src := _migrate(raw.duplicate(true))
	var data := defaults()
	var file_version := _count(raw.get("version", 1))
	if file_version > VERSION:
		data["_version"] = file_version  # neuere Version: Nummer beim Speichern behalten
	data["kristalle"] = _count(src.get("kristalle", 0))
	data["cargo"] = _count(src.get("cargo", 0))
	for k in ["spielversion", "gespeichert"]:
		if typeof(src.get(k)) == TYPE_STRING:
			data[k] = src[k]
	data["gespeichert_unix"] = _count(src.get("gespeichert_unix", 0))

	var lager := {}
	var lager_extra := {}
	var raw_lager = src.get("lager", {})
	if typeof(raw_lager) == TYPE_DICTIONARY:
		for id in raw_lager.keys():
			var n := _count(raw_lager[id])
			if n <= 0 or str(id) == "core":
				continue
			if GCParts.has(str(id)):
				lager[str(id)] = n
			else:
				lager_extra[str(id)] = n  # Teil aus einer neueren Version
	data["lager"] = lager
	if not lager_extra.is_empty():
		data["_lager_extra"] = lager_extra

	if src.has("ship"):
		data["ship"] = GCDesign.from_array(src["ship"]).to_array()
		var ship_extra := []
		if typeof(src["ship"]) == TYPE_ARRAY:
			for e in src["ship"]:
				if typeof(e) == TYPE_DICTIONARY and not GCParts.has(str(e.get("id", ""))):
					ship_extra.append(e)
		if not ship_extra.is_empty():
			data["_ship_extra"] = ship_extra

	var raw_stats = src.get("stats", {})
	if typeof(raw_stats) == TYPE_DICTIONARY:
		for k in raw_stats.keys():
			data["stats"][str(k)] = _count(raw_stats[k])

	var extra := {}
	for k in src.keys():
		if not KNOWN.has(str(k)):
			extra[str(k)] = src[k]
	if not extra.is_empty():
		data["_extra"] = extra
	return data


## Spielstand → Inhalt der Datei (Aufbewahrtes wieder eingefügt, interne Felder entfernt).
static func to_file(data: Dictionary) -> Dictionary:
	var out := {}
	var extra = data.get("_extra", {})
	if typeof(extra) == TYPE_DICTIONARY:
		for k in extra.keys():
			out[k] = extra[k]
	for k in data.keys():
		if not str(k).begins_with("_"):
			out[k] = data[k]
	out["version"] = maxi(VERSION, int(data.get("_version", VERSION)))
	var lager: Dictionary = (data.get("lager", {}) as Dictionary).duplicate()
	var lager_extra = data.get("_lager_extra", {})
	if typeof(lager_extra) == TYPE_DICTIONARY:
		for k in lager_extra.keys():
			lager[k] = lager_extra[k]
	out["lager"] = lager
	var ship: Array = (data.get("ship", []) as Array).duplicate()
	var ship_extra = data.get("_ship_extra", [])
	if typeof(ship_extra) == TYPE_ARRAY:
		ship.append_array(ship_extra)
	out["ship"] = ship
	return out


## Ältere Formate Schritt für Schritt auf das aktuelle Format bringen.
static func _migrate(d: Dictionary) -> Dictionary:
	var v := maxi(1, _count(d.get("version", 1)))
	while v < VERSION:
		match v:
			1:
				d = _v1_to_v2(d)
		v += 1
		d["version"] = v
	return d


## Format 1 → 2: Credits werden zu Kristallen (Preise sind jetzt ein Zehntel, also Guthaben ÷ 10,
## damit es gleich viel wert bleibt); die Statistik „kristalle“ heißt jetzt „gesammelt“.
static func _v1_to_v2(d: Dictionary) -> Dictionary:
	d["kristalle"] = _count(d.get("credits", 0)) / 10
	d.erase("credits")
	var st = d.get("stats", {})
	if typeof(st) == TYPE_DICTIONARY:
		if st.has("verdient"):
			st["verdient"] = _count(st["verdient"]) / 10
		if st.has("kristalle"):
			st["gesammelt"] = _count(st["kristalle"])
			st.erase("kristalle")
	return d


## Anzeigename aus dem Zeitstempel: „27.11.2026 11:42“.
static func display_name(stamp: String) -> String:
	# Erwartet „JJJJ-MM-TTTHH:MM:SS“ (Ortszeit)
	if stamp.length() < 16:
		return "Ohne Datum"
	var d := stamp.substr(0, 10).split("-")
	if d.size() != 3:
		return "Ohne Datum"
	return "%s.%s.%s %s" % [d[2], d[1], d[0], stamp.substr(11, 5)]


## Installierte Stonehub-Version (wie im Hauptmenü ermittelt).
static func game_version() -> String:
	var v := OS.get_environment("STONEHUB_VERSION").strip_edges()
	if v != "":
		return v
	var file := OS.get_executable_path().get_base_dir().path_join("VERSION")
	if FileAccess.file_exists(file):
		return FileAccess.get_file_as_string(file).strip_edges()
	return str(ProjectSettings.get_setting("application/config/version", "dev"))


# --- Dateien --------------------------------------------------------------------------

## Liest eine Datei leise (ohne Godot-Fehlermeldung). Unlesbar → null.
static func _read(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var parsed = null
	if f.get_length() <= MAX_BYTES:
		var json := JSON.new()  # Instanz statt JSON.parse_string: meldet Fehler leise über den Rückgabewert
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


static func _keep_broken(path: String) -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".kaputt"))
	push_warning("Galactic Crystal: Spielstand unlesbar – Kopie behalten: %s.kaputt" % path)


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
