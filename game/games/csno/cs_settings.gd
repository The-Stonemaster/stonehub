class_name CSSettings
extends RefCounted
## Einstellungen von CS:NO (gespeichert in user://csno.cfg).

const FILE := "user://csno.cfg"
const DIFFICULTY := ["Leicht", "Normal", "Schwer", "Experte"]
const SIDES := ["Terroristen", "Anti-Terror", "Zufall"]
const ASSIST := ["Aus", "Schwach", "Mittel", "Stark"]
const SENS_MIN := 1
const SENS_MAX := 10

static var difficulty := 1
static var side := 0
static var assist := 2
static var sensitivity := 5
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	difficulty = clampi(int(cfg.get_value("match", "schwierigkeit", difficulty)), 0, DIFFICULTY.size() - 1)
	side = clampi(int(cfg.get_value("match", "seite", side)), 0, SIDES.size() - 1)
	assist = clampi(int(cfg.get_value("steuerung", "zielhilfe", assist)), 0, ASSIST.size() - 1)
	sensitivity = clampi(int(cfg.get_value("steuerung", "empfindlichkeit", sensitivity)), SENS_MIN, SENS_MAX)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("match", "schwierigkeit", difficulty)
	cfg.set_value("match", "seite", side)
	cfg.set_value("steuerung", "zielhilfe", assist)
	cfg.set_value("steuerung", "empfindlichkeit", sensitivity)
	cfg.save(FILE)


## Für Tests: Werte zurücksetzen und neu laden.
static func reset() -> void:
	difficulty = 1
	side = 0
	assist = 2
	sensitivity = 5
	_loaded = false
