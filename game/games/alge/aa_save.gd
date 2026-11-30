class_name AASave
extends RefCounted
## Spielstand von Alge Alge Alge: eine Datei user://alge_alge_alge.json
## (auf dem Deck ~/.local/share/stonehub/alge_alge_alge.json).
##
##   lauf     das laufende Spiel (Münzen, Tickets, Glücksbringer, Theke, laufende Runde …) – fehlt, wenn noch
##            kein Spiel begonnen wurde
##   rekorde  bleiben auch bei „Neues Spiel“ erhalten
##
## Geschrieben wird atomar (temporäre Datei, dann umbenennen). Unlesbare Dateien werden leise übergangen
## (keine Godot-Fehlermeldung) und als .kaputt aufbewahrt.
## Versionsübergreifend wie Galactic Crystal und Würfelwelt: Formatversion je Datei, Umwandlungskette,
## Unbekanntes aus neueren Versionen bleibt erhalten und wird zurückgeschrieben, eine neuere
## Versionsnummer bleibt stehen. Glücksbringer- und Symbol-IDs ändern nie ihre Bedeutung; unbekannte
## Glücksbringer bleiben liegen (ohne Wirkung).
##
## Formatversionen:
##   1  (ab Stonehub 0.12.0)

const VERSION := 1
const MAX_BYTES := 1_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "lauf", "rekorde"]

static var path := "user://alge_alge_alge.json"   ## für Tests änderbar


static func exists() -> bool:
	return FileAccess.file_exists(path)


## Liest die Datei. Ergebnis: {"ok": bool, "lauf": Dictionary oder null, "rekorde": Dictionary,
## "_version": Zahl (falls neuer), "_extra": Unbekanntes, "kaputt": bool}
static func load_file() -> Dictionary:
	var out := {"ok": false, "lauf": null, "rekorde": {}, "kaputt": false}
	if not exists():
		return out
	var raw = _read(path)
	if typeof(raw) != TYPE_DICTIONARY:
		out["kaputt"] = true
		_keep_broken(path)
		return out
	var d := _migrate(raw.duplicate(true))
	var fv := count(raw.get("version", 1))
	if fv > VERSION:
		out["_version"] = fv
	if typeof(d.get("lauf")) == TYPE_DICTIONARY:
		out["lauf"] = d["lauf"]
	if typeof(d.get("rekorde")) == TYPE_DICTIONARY:
		out["rekorde"] = d["rekorde"]
	for k in ["spielversion", "gespeichert"]:
		if typeof(d.get(k)) == TYPE_STRING:
			out[k] = d[k]
	out["gespeichert_unix"] = count(d.get("gespeichert_unix", 0))
	var extra := {}
	for k in d:
		if not KNOWN.has(str(k)):
			extra[str(k)] = d[k]
	if not extra.is_empty():
		out["_extra"] = extra
	out["ok"] = true
	return out


## Schreibt Lauf (oder null) und Rekorde. meta: Rückgabe von load_file (für Unbekanntes und Version).
static func save_file(run_dict, records: Dictionary, meta: Dictionary = {}) -> bool:
	var out := {}
	var extra = meta.get("_extra", {})
	if typeof(extra) == TYPE_DICTIONARY:
		for k in extra:
			out[k] = extra[k]
	out["version"] = maxi(VERSION, int(meta.get("_version", VERSION)))
	out["spielversion"] = GCSave.game_version()
	out["gespeichert"] = Time.get_datetime_string_from_system(false, false)
	out["gespeichert_unix"] = int(Time.get_unix_time_from_system())
	if run_dict != null:
		out["lauf"] = run_dict
	out["rekorde"] = records.duplicate()
	return _write(path, out)


static func delete() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _migrate(d: Dictionary) -> Dictionary:
	# Bisher nur Format 1. Künftige Umwandlungen hier Schritt für Schritt ergänzen.
	return d


## Zahl aus dem Spielstand: alles, was keine Zahl ist, wird 0; nie negativ.
static func count(v) -> int:
	match typeof(v):
		TYPE_INT:
			return maxi(0, v)
		TYPE_FLOAT:
			return maxi(0, int(clampf(v, 0.0, 1e15)))
		TYPE_STRING:
			return maxi(0, v.to_int()) if v.is_valid_int() else 0
	return 0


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
	var ok := f.store_string(JSON.stringify(content, "\t"))
	f.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(p)) == OK


static func _keep_broken(p: String) -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".kaputt"))
	push_warning("Alge Alge Alge: Spielstand unlesbar – Kopie behalten: %s.kaputt" % p)
