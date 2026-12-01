class_name SCSave
extends RefCounted
## Spielstände von Steinclicker: drei Plätze user://steinclicker/slot_1.json … slot_3.json
## (auf dem Deck ~/.local/share/stonehub/steinclicker/).
##
## Geschrieben wird atomar (temporäre Datei, dann umbenennen); unlesbare Dateien werden leise übergangen und
## als .kaputt aufbewahrt. Versionsübergreifend wie die übrigen Spiele: Formatversion je Datei,
## Umwandlungskette, Unbekanntes aus neueren Versionen (Felder, Gebäude, Upgrades, Erbe, Erfolge) bleibt
## erhalten und wird zurückgeschrieben, eine neuere Formatversion bleibt stehen.
## „gespeichert_unix“ ist zugleich der Zeitpunkt für den Offline-Ertrag beim nächsten Laden.
##
## Formatversionen:
##   1  (ab Stonehub 0.19.0)

const VERSION := 1
const SLOTS := 3
const MAX_BYTES := 4_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "spiel"]
const KNOWN_GAME := ["steine", "aera_steine", "gesamt", "hand_aera", "hand_gesamt", "klicks_aera", "klicks_gesamt",
	"gold_aera", "gold_gesamt", "zeit_aera", "zeit_gesamt", "offline_gesamt", "zeitalter", "prestige", "urgestein",
	"gebaeude", "upgrades", "erbe", "erfolge", "effekte", "goldstein_in", "kaufmenge", "sichtbar"]

static var dir := "user://steinclicker"   ## für Tests änderbar


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [dir, slot]


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


## Übersicht aller Plätze: [{slot, exists, ok, name, steine, cps, prestige, spielversion, unix}]
static func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, SLOTS + 1):
		var e := {"slot": i, "exists": exists(i), "ok": false, "name": "Leer", "steine": 0.0, "gesamt": 0.0,
			"prestige": 0, "zeitalter": 0, "spielversion": "", "unix": 0}
		if e["exists"]:
			var raw = _read(slot_path(i))
			if typeof(raw) == TYPE_DICTIONARY and typeof(raw.get("spiel")) == TYPE_DICTIONARY:
				var sd: Dictionary = raw["spiel"]
				e["ok"] = true
				e["name"] = _nice_date(str(raw.get("gespeichert", "?")).replace("T", " "))
				e["unix"] = count(raw.get("gespeichert_unix", 0))
				e["spielversion"] = str(raw.get("spielversion", ""))
				e["steine"] = num(sd.get("steine", 0.0))
				e["gesamt"] = num(sd.get("gesamt", 0.0))
				e["prestige"] = count(sd.get("prestige", 0))
				e["zeitalter"] = count(sd.get("zeitalter", 0))
			else:
				e["name"] = "Unlesbar"
		out.append(e)
	return out


## Neuester lesbarer Platz (nach Zeitpunkt), 0 = keiner
static func newest_slot() -> int:
	var best := 0
	var best_t := -1
	for e in list_slots():
		if e["ok"] and int(e["unix"]) > best_t:
			best_t = int(e["unix"])
			best = int(e["slot"])
	return best


## „2026-12-01 01:23:45“ → „01.12.2026 01:23“
static func _nice_date(s: String) -> String:
	if s.length() >= 16 and s[4] == "-" and s[7] == "-":
		return "%s.%s.%s %s" % [s.substr(8, 2), s.substr(5, 2), s.substr(0, 4), s.substr(11, 5)]
	return s


static func delete_slot(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot)))


# --- Schreiben -------------------------------------------------------------------------------

static func save_game(slot: int, g: SCGame, meta: Dictionary = {}, unix := -1) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var out := {}
	var extra = meta.get("_extra", {})
	if typeof(extra) == TYPE_DICTIONARY:
		for k in extra:
			out[k] = extra[k]
	out["version"] = maxi(VERSION, int(meta.get("_version", VERSION)))
	out["spielversion"] = GCSave.game_version()
	out["gespeichert"] = Time.get_datetime_string_from_system(false, true)
	out["gespeichert_unix"] = int(Time.get_unix_time_from_system()) if unix < 0 else unix
	out["spiel"] = game_to_dict(g, meta)
	return _write(slot_path(slot), out)


static func game_to_dict(g: SCGame, meta: Dictionary = {}) -> Dictionary:
	var d := {}
	var gx = meta.get("_spiel_extra", {})
	if typeof(gx) == TYPE_DICTIONARY:
		for k in gx:
			d[k] = gx[k]
	d["steine"] = g.stones
	d["aera_steine"] = g.era_earned
	d["gesamt"] = g.all_time
	d["hand_aera"] = g.hand_era
	d["hand_gesamt"] = g.hand_total
	d["klicks_aera"] = g.clicks_era
	d["klicks_gesamt"] = g.clicks_total
	d["gold_aera"] = g.gold_era
	d["gold_gesamt"] = g.gold_total
	d["zeit_aera"] = snappedf(g.time_era, 0.01)
	d["zeit_gesamt"] = snappedf(g.time_total, 0.01)
	d["offline_gesamt"] = g.offline_total
	d["zeitalter"] = g.eras
	d["prestige"] = g.prestige
	d["urgestein"] = g.urgestein
	var geb := {}
	for b in SCDefs.building_count():
		if g.owned[b] > 0:
			geb[SCDefs.BUILDINGS[b]["key"]] = g.owned[b]
	var bx = meta.get("_gebaeude_extra", {})
	if typeof(bx) == TYPE_DICTIONARY:
		for k in bx:
			geb[k] = bx[k]
	d["gebaeude"] = geb
	d["upgrades"] = _keys_with_extra(g.bought, meta.get("_upgrades_extra", []))
	d["erbe"] = _keys_with_extra(g.erbe, meta.get("_erbe_extra", []))
	d["erfolge"] = _keys_with_extra(g.achievements, meta.get("_erfolge_extra", []))
	var fx: Array = []
	for b in g.buffs:
		fx.append({"typ": b["typ"], "rest": snappedf(float(b["rest"]), 0.01), "dauer": snappedf(float(b["dauer"]), 0.01)})
	d["effekte"] = fx
	d["goldstein_in"] = snappedf(maxf(g.gold_wait, 0.0) if not g.gold_active else 5.0, 0.01)
	d["kaufmenge"] = g.buy_amount
	d["sichtbar"] = g.revealed
	return d


static func _keys_with_extra(dict: Dictionary, extra) -> Array:
	var list: Array = dict.keys()
	list.sort()
	if typeof(extra) == TYPE_ARRAY:
		for k in extra:
			if not list.has(k):
				list.append(k)
	return list


# --- Lesen -----------------------------------------------------------------------------------

## Ergebnis: {"ok": bool, "game": SCGame, "meta": {...}, "unix": int (Zeitpunkt des Speicherns), "kaputt": bool}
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
	var meta := {}
	var fv := count(raw.get("version", 1))
	if fv > VERSION:
		meta["_version"] = fv
	var extra := {}
	for k in d:
		if not KNOWN.has(str(k)):
			extra[str(k)] = d[k]
	if not extra.is_empty():
		meta["_extra"] = extra
	out["game"] = game_from_dict(d["spiel"], meta)
	out["meta"] = meta
	out["unix"] = count(raw.get("gespeichert_unix", 0))
	out["ok"] = true
	return out


static func game_from_dict(sd: Dictionary, meta: Dictionary) -> SCGame:
	var g := SCGame.create()
	g.stones = num(sd.get("steine", 0.0))
	g.era_earned = maxf(num(sd.get("aera_steine", 0.0)), 0.0)
	g.all_time = maxf(num(sd.get("gesamt", 0.0)), g.era_earned)
	g.hand_era = num(sd.get("hand_aera", 0.0))
	g.hand_total = maxf(num(sd.get("hand_gesamt", 0.0)), g.hand_era)
	g.clicks_era = count(sd.get("klicks_aera", 0))
	g.clicks_total = maxi(count(sd.get("klicks_gesamt", 0)), g.clicks_era)
	g.gold_era = count(sd.get("gold_aera", 0))
	g.gold_total = maxi(count(sd.get("gold_gesamt", 0)), g.gold_era)
	g.time_era = num(sd.get("zeit_aera", 0.0))
	g.time_total = maxf(num(sd.get("zeit_gesamt", 0.0)), g.time_era)
	g.offline_total = num(sd.get("offline_gesamt", 0.0))
	g.eras = count(sd.get("zeitalter", 0))
	g.prestige = count(sd.get("prestige", 0))
	g.urgestein = count(sd.get("urgestein", 0))
	var bx := {}
	var geb = sd.get("gebaeude", {})
	if typeof(geb) == TYPE_DICTIONARY:
		for k in geb:
			if SCDefs.B_INDEX.has(str(k)):
				g.owned[int(SCDefs.B_INDEX[str(k)])] = mini(count(geb[k]), 100000)
			else:
				bx[str(k)] = geb[k]
	if not bx.is_empty():
		meta["_gebaeude_extra"] = bx
	_read_keys(sd.get("upgrades", []), SCDefs.UP_BY_KEY, g.bought, meta, "_upgrades_extra")
	_read_keys(sd.get("erbe", []), SCDefs.ERBE_BY_KEY, g.erbe, meta, "_erbe_extra")
	_read_keys(sd.get("erfolge", []), SCDefs.ACH_BY_KEY, g.achievements, meta, "_erfolge_extra")
	var fx = sd.get("effekte", [])
	if typeof(fx) == TYPE_ARRAY:
		for e in fx:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("typ", "")) in ["goldader", "hammerrausch"]:
				var dauer := maxf(num(e.get("dauer", 0.0)), 1.0)
				var rest := clampf(num(e.get("rest", 0.0)), 0.0, dauer)
				if rest > 0.0:
					g.buffs.append({"typ": str(e["typ"]), "rest": rest, "dauer": dauer})
	if sd.has("goldstein_in"):
		g.gold_wait = clampf(num(sd["goldstein_in"]), 1.0, SCDefs.GOLD_MAX_WAIT)
	var amount := count(sd.get("kaufmenge", 1))
	g.buy_amount = amount if SCDefs.BUY_AMOUNTS.has(amount) else 1
	g.revealed = clampi(count(sd.get("sichtbar", 2)), 2, SCDefs.building_count())
	var gx := {}
	for k in sd:
		if not KNOWN_GAME.has(str(k)):
			gx[str(k)] = sd[k]
	if not gx.is_empty():
		meta["_spiel_extra"] = gx
	g.recalc()
	g.check_progress()
	g.take_events()
	return g


static func _read_keys(list, known: Dictionary, target: Dictionary, meta: Dictionary, extra_key: String) -> void:
	if typeof(list) != TYPE_ARRAY:
		return
	var extra: Array = []
	for k in list:
		var s := str(k)
		if known.has(s):
			target[s] = true
		elif not extra.has(k):
			extra.append(k)
	if not extra.is_empty():
		meta[extra_key] = extra


static func _migrate(d: Dictionary) -> Dictionary:
	# Bisher nur Format 1. Künftige Umwandlungen hier Schritt für Schritt ergänzen.
	return d


## Ganze Zahl aus dem Spielstand: alles, was keine Zahl ist, wird 0; nie negativ.
static func count(v) -> int:
	match typeof(v):
		TYPE_INT:
			return maxi(0, v)
		TYPE_FLOAT:
			return maxi(0, int(clampf(v, 0.0, 1e15)))
		TYPE_STRING:
			return maxi(0, v.to_int()) if v.is_valid_int() else 0
	return 0


## Kommazahl (auch sehr groß): keine Zahl, unendlich oder negativ → 0
static func num(v) -> float:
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
	push_warning("Steinclicker: Spielstand unlesbar – Kopie behalten: %s.kaputt" % p)
