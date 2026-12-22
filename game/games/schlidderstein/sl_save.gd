class_name SLSave
extends RefCounted
## Fortschritt von Schlidderstein: user://schlidderstein/fortschritt.json (auf dem Deck
## ~/.local/share/stonehub/schlidderstein/). Punktekonto, Freischaltungen, Medaillen, Schliddersteine, Garagen,
## Rekorde, Abstimmung und Lack je Auto, Einstellungen.
##
## Atomar geschrieben, unlesbare Dateien bleiben als .kaputt erhalten. Versionsübergreifend: Formatversion,
## Umwandlungskette, Unbekanntes aus neueren Versionen wird zurückgeschrieben.
##
## Formatversionen:
##   1  (ab Stonehub 0.28.0)

const VERSION := 1
const KNOWN := ["version", "spielversion", "konto", "medaillen", "steine", "garagen", "rekorde", "autos", "auto",
	"letzte_garage", "einstellungen", "gesehen", "gefahren_s"]
const SETTINGS := {"kamera": 0, "vibration": true, "automatik": false}

static var dir := "user://schlidderstein"    ## für Tests änderbar

var konto := 0.0
var medaillen := {}          ## Aufgabe → {"stufe": 1–3, "punkte": beste}
var steine := {}             ## Stein-Kennung → true
var garagen := {"stadt": true}
var rekorde := {}            ## „strecke:<id>“ / „auto:<id>“ → {"serie", "drift"}
var autos := {}              ## Auto → {"lack": int, "tune": {…}}
var auto := "kiesel"
var letzte_garage := "stadt"
var einstellungen := SETTINGS.duplicate()
var gesehen := {}            ## schon angezeigte Freischaltungen
var gefahren_s := 0.0
var extra := {}
var file_version := VERSION
var kaputt := false


static func path() -> String:
	return dir + "/fortschritt.json"


static func load_progress() -> SLSave:
	var s := SLSave.new()
	if not FileAccess.file_exists(path()):
		return s
	var raw: Variant = _read(path())
	if typeof(raw) != TYPE_DICTIONARY:
		s.kaputt = true
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path()), ProjectSettings.globalize_path(path() + ".kaputt"))
		push_warning("Schlidderstein: Datei unlesbar – Kopie behalten: %s.kaputt" % path())
		return s
	var d := _migrate((raw as Dictionary).duplicate(true))
	s.file_version = maxi(VERSION, int(_num(d.get("version", 1))))
	for k: Variant in d:
		if not KNOWN.has(str(k)):
			s.extra[str(k)] = d[k]
	s.konto = _num(d.get("konto", 0.0))
	for id: Variant in _dict(d, "medaillen"):
		var m: Variant = d["medaillen"][id]
		if typeof(m) == TYPE_DICTIONARY:
			var e: Dictionary = m
			e["stufe"] = clampi(int(_num(e.get("stufe", 0))), 0, 3)
			e["punkte"] = _num(e.get("punkte", 0.0))
			s.medaillen[str(id)] = e
	for id: Variant in _dict(d, "steine"):
		s.steine[str(id)] = true
	for id: Variant in _dict(d, "garagen"):
		s.garagen[str(id)] = true
	for id: Variant in _dict(d, "gesehen"):
		s.gesehen[str(id)] = true
	for id: Variant in _dict(d, "rekorde"):
		var r: Variant = d["rekorde"][id]
		if typeof(r) == TYPE_DICTIONARY:
			var e: Dictionary = r
			e["serie"] = _num(e.get("serie", 0.0))
			e["drift"] = _num(e.get("drift", 0.0))
			s.rekorde[str(id)] = e
	for id: Variant in _dict(d, "autos"):
		var a: Variant = d["autos"][id]
		if typeof(a) == TYPE_DICTIONARY:
			var e: Dictionary = a
			e["lack"] = clampi(int(_num(e.get("lack", 0))), 0, SLCars.PAINTS.size() - 1)
			var tu: Dictionary = _dict(e, "tune")
			for k: Variant in tu:
				tu[k] = clampi(int(float(tu[k])), -5, 5) if typeof(tu[k]) in [TYPE_INT, TYPE_FLOAT] else 0
			e["tune"] = tu
			s.autos[str(id)] = e
	s.auto = str(d.get("auto", "kiesel"))
	if not SLCars.CARS.has(s.auto) or not s.car_unlocked(s.auto):
		s.auto = "kiesel"
	s.letzte_garage = str(d.get("letzte_garage", "stadt"))
	s.gefahren_s = _num(d.get("gefahren_s", 0.0))
	var es := _dict(d, "einstellungen")
	for k: Variant in es:
		s.einstellungen[str(k)] = es[k]
	s.einstellungen["kamera"] = clampi(int(_num(s.einstellungen["kamera"])), 0, 3)
	for k: String in ["vibration", "automatik"]:
		if typeof(s.einstellungen[k]) != TYPE_BOOL:
			s.einstellungen[k] = SETTINGS[k]
	return s


func to_dict() -> Dictionary:
	var d := extra.duplicate(true)
	d.merge({"version": maxi(VERSION, file_version), "spielversion": str(ProjectSettings.get_setting("application/config/version", "")),
		"konto": konto, "medaillen": medaillen, "steine": steine, "garagen": garagen, "rekorde": rekorde, "autos": autos, "auto": auto,
		"letzte_garage": letzte_garage, "einstellungen": einstellungen, "gesehen": gesehen, "gefahren_s": gefahren_s}, true)
	return d


func save() -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var tmp := path() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(JSON.stringify(to_dict(), "", true, true))
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path())) == OK


# --- Freischalten --------------------------------------------------------------------------------------

func car_unlocked(id: String) -> bool:
	return konto >= float(SLCars.get_car(id)["frei"])


func track_unlocked(id: String) -> bool:
	return konto >= float(SLTracks.INFO[id]["frei"])


func gold_count() -> int:
	var n := 0
	for id: String in medaillen:
		if int(medaillen[id]["stufe"]) >= 3:
			n += 1
	return n


## Zahl der freien Lackierungen (ohne Werkslack): je 10 Steine und je 10 Goldmedaillen eine.
func paints_unlocked() -> int:
	return clampi(steine.size() / 10 + gold_count() / 10, 0, SLCars.PAINTS.size() - 1)


## Neue Freischaltungen seit dem letzten Aufruf als Texte für die Einblendung.
func news() -> Array[String]:
	var out: Array[String] = []
	for id in SLCars.ORDER:
		if car_unlocked(id) and int(SLCars.get_car(id)["frei"]) > 0 and not gesehen.has("auto:" + id):
			gesehen["auto:" + id] = true
			out.append("NEU: %s in der Garage" % SLCars.get_car(id)["name"])
	for id in SLTracks.ORDER:
		if track_unlocked(id) and int(SLTracks.INFO[id]["frei"]) > 0 and not gesehen.has("strecke:" + id):
			gesehen["strecke:" + id] = true
			out.append("NEU: Strecke %s" % SLTracks.INFO[id]["name"])
	for k in range(1, paints_unlocked() + 1):
		if not gesehen.has("lack:%d" % k):
			gesehen["lack:%d" % k] = true
			out.append("NEU: Lackierung %s" % SLCars.PAINTS[k]["name"])
	return out


# --- Eintragen -----------------------------------------------------------------------------------------

func car_data(id: String) -> Dictionary:
	if not autos.has(id):
		autos[id] = {"lack": 0, "tune": SLCars.default_tune()}
	return autos[id]


## Serie gutgeschrieben. Rückgabe: Schlüssel der verbesserten Rekorde.
func submit_series(points: float, drift: float, place: String, car: String) -> Array[String]:
	konto += points
	var out: Array[String] = []
	for key: String in ["strecke:" + place, "auto:" + car]:
		var r: Dictionary = rekorde.get(key, {"serie": 0.0, "drift": 0.0})
		if points > float(r["serie"]):
			r["serie"] = points
			out.append(key)
		r["drift"] = maxf(float(r["drift"]), drift)
		rekorde[key] = r
	return out


## Aufgabe beendet. Rückgabe: true, wenn die Medaille besser wurde.
func submit_task(id: String, level: int, points: float) -> bool:
	var m: Dictionary = medaillen.get(id, {"stufe": 0, "punkte": 0.0})
	var better := level > int(m["stufe"])
	m["stufe"] = maxi(level, int(m["stufe"]))
	m["punkte"] = maxf(points, float(m["punkte"]))
	medaillen[id] = m
	return better


func medal(id: String) -> int:
	return int(medaillen[id]["stufe"]) if medaillen.has(id) else 0


# --- Hilfen -------------------------------------------------------------------------------------------

static func _migrate(d: Dictionary) -> Dictionary:
	# Bisher nur Format 1. Künftige Umwandlungen hier Schritt für Schritt ergänzen.
	return d


static func _dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func _num(v: Variant) -> float:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
		var f := float(v)
		return f if is_finite(f) and f >= 0.0 else 0.0
	return 0.0


static func _read(p: String) -> Variant:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() > 4_000_000:
		return null
	var json := JSON.new()
	return json.data if json.parse(f.get_as_text()) == OK else null
