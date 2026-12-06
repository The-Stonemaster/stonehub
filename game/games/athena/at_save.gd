class_name ATSave
extends RefCounted
## Athena – Spielstände: drei Plätze user://athena/slot_1.json … slot_3.json
## (auf dem Deck ~/.local/share/stonehub/athena/). Gespeichert wird automatisch bei jedem Raumwechsel,
## bei wichtigen Funden und beim Verlassen.
##
## Atomar geschrieben (temporäre Datei, dann umbenennen); unlesbare Dateien werden übergangen und als
## .kaputt aufbewahrt. Versionsübergreifend: Formatversion je Datei, Umwandlungskette, unbekannte Felder
## (auf oberster Ebene und im Spiel-Teil) bleiben erhalten, eine neuere Versionsnummer bleibt stehen.
##
## Formatversionen:
##   1  (ab Stonehub 0.22.0)

const VERSION := 1
const SLOTS := 3
const MAX_BYTES := 2_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "spiel"]

static var dir := "user://athena"    ## für Tests änderbar


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [dir, slot]


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


## Übersicht aller Plätze: [{slot, exists, ok, name, herzen, zeit, ziel, fertig, unix}]
static func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, SLOTS + 1):
		var e := {"slot": i, "exists": exists(i), "ok": false, "name": "Leer", "herzen": 0, "zeit": 0.0,
			"fertig": false, "unix": 0}
		if e["exists"]:
			var raw = _read(slot_path(i))
			if typeof(raw) == TYPE_DICTIONARY and typeof(raw.get("spiel")) == TYPE_DICTIONARY:
				var sp: Dictionary = raw["spiel"]
				e["ok"] = true
				e["name"] = _nice_date(str(raw.get("gespeichert", "?")))
				e["unix"] = int(ATGame._num(raw.get("gespeichert_unix"), 0.0))
				e["herzen"] = int(ATGame._num(sp.get("herzen_max"), 12.0)) / 4
				e["zeit"] = ATGame._num(sp.get("zeit"), 0.0)
				var m = sp.get("merker")
				e["fertig"] = typeof(m) == TYPE_ARRAY and m.has("durchgespielt")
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


static func time_text(sec: float) -> String:
	var m := int(sec) / 60
	return "%d:%02d" % [m / 60, m % 60]


static func delete_slot(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot)))


## Schreibt den Spielstand. extra: beim Laden gemerkte unbekannte Felder ({"_top": {}, "_spiel": {}, "_version": n})
static func save_game(slot: int, g: ATGame, extra: Dictionary = {}) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var out := {}
	var top = extra.get("_top", {})
	if typeof(top) == TYPE_DICTIONARY:
		for k in top:
			out[k] = top[k]
	out["version"] = maxi(VERSION, int(extra.get("_version", VERSION)))
	out["spielversion"] = GCSave.game_version()
	out["gespeichert"] = Time.get_datetime_string_from_system(false, true)
	out["gespeichert_unix"] = int(Time.get_unix_time_from_system())
	var sp := {}
	var sx = extra.get("_spiel", {})
	if typeof(sx) == TYPE_DICTIONARY:
		for k in sx:
			sp[k] = sx[k]
	var d := g.to_dict()
	for k in d:
		sp[k] = d[k]
	out["spiel"] = sp
	return _write(slot_path(slot), out)


## Lädt einen Spielstand in das Spiel. Rückgabe: extra (für das Zurückschreiben) oder {} bei Fehler.
static func load_game(slot: int, g: ATGame) -> Dictionary:
	var raw = _read(slot_path(slot))
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("spiel")) != TYPE_DICTIONARY:
		if exists(slot):
			_keep_broken(slot_path(slot))
		return {}
	var d: Dictionary = _migrate(raw)
	var sp: Dictionary = d["spiel"]
	g.from_dict(sp)
	var top := {}
	for k in d:
		if not KNOWN.has(k):
			top[k] = d[k]
	var known_sp := g.to_dict().keys()
	var spx := {}
	for k in sp:
		if not known_sp.has(k):
			spx[k] = sp[k]
	return {"_top": top, "_spiel": spx, "_version": int(ATGame._num(d.get("version"), 1.0)), "ok": true}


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
	var ok := f.store_string(JSON.stringify(content))
	f.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(p)) == OK


static func _keep_broken(p: String) -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".kaputt"))
	push_warning("Athena: Spielstand unlesbar – Kopie behalten: %s.kaputt" % p)
