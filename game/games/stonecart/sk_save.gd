class_name SKSave
extends RefCounted
## Fortschritt von Stonecart: user://stonecart/fortschritt.json (Rekorde im Zeitfahren, Pokale und Wertung je
## Klasse, letzte Auswahl) und je Strecke der beste Geist user://stonecart/geist_<strecke>.json
## (auf dem Deck ~/.local/share/stonehub/stonecart/).
##
## Atomar geschrieben (temporäre Datei, dann umbenennen); unlesbare Dateien werden leise übergangen und als
## .kaputt aufbewahrt. Versionsübergreifend: Formatversion je Datei, Umwandlungskette, Unbekanntes aus neueren
## Versionen (Felder, Strecken, Klassen) bleibt erhalten und wird zurückgeschrieben.
##
## Formatversionen:
##   1  (ab Stonehub 0.25.0)

const VERSION := 1
const MAX_BYTES := 8_000_000
const KNOWN := ["version", "spielversion", "rekorde", "pokale", "auswahl"]
const TROPHY_ORDER := ["gold", "silber", "bronze"]
const RANK_ORDER := ["3 Sterne", "2 Sterne", "1 Stern", "A", "B", "C", "D"]

static var dir := "user://stonecart"   ## für Tests änderbar

var rekorde := {}        ## Strecke → {"zeit", "runde", "fahrer", "kart"}
var pokale := {}         ## Klasse → {"pokal", "wertung", "punkte"}
var auswahl := {"fahrer": "magier", "kart": "renner", "klasse": "100"}
var extra := {}          ## Unbekanntes aus neueren Versionen
var file_version := VERSION
var kaputt := false      ## Datei war unlesbar (Kopie liegt als .kaputt daneben)


static func progress_path() -> String:
	return dir + "/fortschritt.json"


static func ghost_path(track_id: String) -> String:
	return dir + "/geist_%s.json" % track_id


# --- Fortschritt ---------------------------------------------------------------------------------------

static func load_progress() -> SKSave:
	var s := SKSave.new()
	var p := progress_path()
	if not FileAccess.file_exists(p):
		return s
	var raw = _read(p)
	if typeof(raw) != TYPE_DICTIONARY:
		s.kaputt = true
		_keep_broken(p)
		return s
	var d := _migrate(raw.duplicate(true))
	s.file_version = maxi(VERSION, _count(raw.get("version", 1)))
	for k in d:
		if not KNOWN.has(str(k)):
			s.extra[str(k)] = d[k]
	var rk = d.get("rekorde", {})
	if typeof(rk) == TYPE_DICTIONARY:
		for tid in rk:
			var r = rk[tid]
			if typeof(r) != TYPE_DICTIONARY:
				continue
			var zeit := _num(r.get("zeit", 0.0))
			if zeit <= 0.0:
				continue
			var entry: Dictionary = r.duplicate()
			entry["zeit"] = zeit
			entry["runde"] = _num(r.get("runde", 0.0))
			entry["fahrer"] = str(r.get("fahrer", ""))
			entry["kart"] = str(r.get("kart", ""))
			s.rekorde[str(tid)] = entry
	var pk = d.get("pokale", {})
	if typeof(pk) == TYPE_DICTIONARY:
		for cid in pk:
			var c = pk[cid]
			if typeof(c) != TYPE_DICTIONARY or not TROPHY_ORDER.has(str(c.get("pokal", ""))):
				continue
			var entry2: Dictionary = c.duplicate()
			entry2["pokal"] = str(c["pokal"])
			entry2["wertung"] = str(c.get("wertung", "D")) if RANK_ORDER.has(str(c.get("wertung", ""))) else "D"
			entry2["punkte"] = _count(c.get("punkte", 0))
			s.pokale[str(cid)] = entry2
	var au = d.get("auswahl", {})
	if typeof(au) == TYPE_DICTIONARY:
		for key: String in ["fahrer", "kart", "klasse"]:
			if au.has(key):
				s.auswahl[key] = str(au[key])
		for key in au:
			if not s.auswahl.has(str(key)):
				s.auswahl[str(key)] = au[key]
	return s


func to_dict() -> Dictionary:
	var d := extra.duplicate(true)
	d["version"] = maxi(VERSION, file_version)
	d["spielversion"] = str(ProjectSettings.get_setting("application/config/version", ""))
	d["rekorde"] = rekorde.duplicate(true)
	d["pokale"] = pokale.duplicate(true)
	d["auswahl"] = auswahl.duplicate(true)
	return d


func save() -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	return _write(progress_path(), to_dict())


## Spiegel-Klasse: frei nach Gold im 150-ccm-Pokal.
func mirror_unlocked() -> bool:
	return pokale.has("150") and str(pokale["150"].get("pokal", "")) == "gold"


func record(track_id: String) -> Dictionary:
	return rekorde.get(track_id, {})


## Zeitfahren beendet: neue Bestzeit / beste Runde übernehmen. Rückgabe {"zeit": bool, "runde": bool}.
func submit_time(track_id: String, total: float, best_lap: float, char_id: String, kart_id: String) -> Dictionary:
	var out := {"zeit": false, "runde": false}
	if total <= 0.0 or not is_finite(total):
		return out
	var r: Dictionary = rekorde.get(track_id, {}).duplicate()
	if float(r.get("zeit", 0.0)) <= 0.0 or total < float(r["zeit"]):
		r["zeit"] = total
		r["fahrer"] = char_id
		r["kart"] = kart_id
		out["zeit"] = true
	if best_lap > 0.0 and (float(r.get("runde", 0.0)) <= 0.0 or best_lap < float(r["runde"])):
		r["runde"] = best_lap
		out["runde"] = true
	rekorde[track_id] = r
	return out


## Grand Prix beendet: bester Pokal und beste Wertung je Klasse. Rückgabe: true, wenn etwas besser wurde.
func submit_cup(class_id: String, trophy: String, rank: String, points: int) -> bool:
	if not TROPHY_ORDER.has(trophy):
		return false
	var c: Dictionary = pokale.get(class_id, {}).duplicate()
	var better := false
	if not c.has("pokal") or TROPHY_ORDER.find(trophy) < TROPHY_ORDER.find(str(c["pokal"])):
		c["pokal"] = trophy
		better = true
	if not c.has("wertung") or RANK_ORDER.find(rank) < RANK_ORDER.find(str(c["wertung"])):
		c["wertung"] = rank
		better = true
	if points > int(c.get("punkte", 0)):
		c["punkte"] = points
		better = true
	pokale[class_id] = c
	return better


## Pokal nach dem Endplatz im Grand Prix ("" = keiner).
static func trophy_for(place: int) -> String:
	match place:
		1:
			return "gold"
		2:
			return "silber"
		3:
			return "bronze"
	return ""


## Wertung nach den Punkten (höchstens 40 bei vier Siegen).
static func rank_for(points: int) -> String:
	if points >= 40:
		return "3 Sterne"
	if points >= 37:
		return "2 Sterne"
	if points >= 34:
		return "1 Stern"
	if points >= 30:
		return "A"
	if points >= 25:
		return "B"
	if points >= 20:
		return "C"
	return "D"


# --- Geister ---------------------------------------------------------------------------------------------

static func save_ghost(track_id: String, g: SKGhost) -> bool:
	if g == null or g.data.size() < SKGhost.STRIDE * 2:
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var d := {
		"version": VERSION,
		"strecke": track_id,
		"zeit": g.total,
		"fahrer": g.char_id,
		"kart": g.kart_id,
		"proben": g.data.size() / SKGhost.STRIDE,
		"daten": Marshalls.raw_to_base64(g.data.to_byte_array()),
	}
	return _write(ghost_path(track_id), d)


## Geist der Strecke oder null (keiner oder unlesbar – dann .kaputt-Kopie).
static func load_ghost(track_id: String) -> SKGhost:
	var p := ghost_path(track_id)
	if not FileAccess.file_exists(p):
		return null
	var raw = _read(p)
	var g: SKGhost = null
	if typeof(raw) == TYPE_DICTIONARY and typeof(raw.get("daten")) == TYPE_STRING:
		var bytes := Marshalls.base64_to_raw(str(raw["daten"]))
		var data := bytes.to_float32_array() if bytes.size() % 4 == 0 else PackedFloat32Array()
		if data.size() >= SKGhost.STRIDE * 2 and data.size() % SKGhost.STRIDE == 0 and _ghost_ok(data):
			g = SKGhost.new()
			g.data = data
			g.total = _num(raw.get("zeit", 0.0))
			g.char_id = str(raw.get("fahrer", "magier"))
			g.kart_id = str(raw.get("kart", "renner"))
			if SKDefs.char_def(g.char_id)["id"] != g.char_id:
				g.char_id = "magier"
			if SKDefs.kart_def(g.kart_id)["id"] != g.kart_id:
				g.kart_id = "renner"
	if g == null:
		_keep_broken(p)
	return g


## Zeiten aufsteigend, alle Werte endlich.
static func _ghost_ok(data: PackedFloat32Array) -> bool:
	var last := -1.0
	for i in range(0, data.size(), SKGhost.STRIDE):
		for j in SKGhost.STRIDE:
			if not is_finite(data[i + j]):
				return false
		if data[i] < last:
			return false
		last = data[i]
	return true


# --- Hilfen ----------------------------------------------------------------------------------------------

static func _migrate(d: Dictionary) -> Dictionary:
	# Bisher nur Format 1. Künftige Umwandlungen hier Schritt für Schritt ergänzen.
	return d


static func _count(v) -> int:
	match typeof(v):
		TYPE_INT:
			return maxi(0, v)
		TYPE_FLOAT:
			return maxi(0, int(clampf(v, 0.0, 1e9)))
		TYPE_STRING:
			return maxi(0, v.to_int()) if v.is_valid_int() else 0
	return 0


static func _num(v) -> float:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			var f := float(v)
			return f if is_finite(f) and f >= 0.0 else 0.0
	return 0.0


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
	push_warning("Stonecart: Datei unlesbar – Kopie behalten: %s.kaputt" % p)
