class_name OWSave
extends RefCounted
## Spielstände von Orbitwerk: drei Plätze user://orbitwerk/slot_1.json … slot_3.json
## (auf dem Deck ~/.local/share/stonehub/orbitwerk/).
##
## Atomar geschrieben (temporäre Datei, dann umbenennen); unlesbare Dateien werden leise übergangen und als
## .kaputt aufbewahrt. Versionsübergreifend: Formatversion je Datei, Umwandlungskette, Unbekanntes aus neueren
## Versionen (Felder, Gebäude, Technologien, Körper) bleibt erhalten und wird zurückgeschrieben; eine neuere
## Formatversion bleibt stehen. „gespeichert_unix“ ist zugleich der Zeitpunkt für den Offline-Ertrag.
##
## Formatversionen:
##   1  (ab Stonehub 0.24.0)

const VERSION := 1
const SLOTS := 3
const MAX_BYTES := 4_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "spiel"]
const KNOWN_GAME := ["system", "sternkarten", "sternkarten_gesamt", "technologien", "lager", "erkundet", "stationen",
	"plaetze", "sonden", "raketen", "rakete_fortschritt", "rakete_bezahlt", "startpause", "fluege", "automatik_frei",
	"automatik", "tanken", "mission", "statistik", "segmente", "segmentlager", "zeit_lauf", "zeit_gesamt",
	"offline_gesamt"]

static var dir := "user://orbitwerk"   ## für Tests änderbar


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [dir, slot]


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


## Übersicht aller Plätze: [{slot, exists, ok, name, system, dyson, mission, spielversion, unix}]
static func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, SLOTS + 1):
		var e := {"slot": i, "exists": exists(i), "ok": false, "name": "Leer", "system": 1, "dyson": 0.0,
			"mission": 0, "spielversion": "", "unix": 0, "zeit": 0.0}
		if e["exists"]:
			var raw = _read(slot_path(i))
			if typeof(raw) == TYPE_DICTIONARY and typeof(raw.get("spiel")) == TYPE_DICTIONARY:
				var sd: Dictionary = raw["spiel"]
				e["ok"] = true
				e["name"] = _nice_date(str(raw.get("gespeichert", "?")).replace("T", " "))
				e["unix"] = count(raw.get("gespeichert_unix", 0))
				e["spielversion"] = str(raw.get("spielversion", ""))
				e["system"] = maxi(1, count(sd.get("system", 1)))
				e["dyson"] = clampf(float(count(sd.get("segmente", 0))) / float(OWDefs.DYSON_TOTAL), 0.0, 1.0)
				e["mission"] = count(sd.get("mission", 0))
				e["zeit"] = num(sd.get("zeit_lauf", 0.0))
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


## „2026-12-12 15:49:00“ → „12.12.2026 15:49“
static func _nice_date(s: String) -> String:
	if s.length() >= 16 and s[4] == "-" and s[7] == "-":
		return "%s.%s.%s %s" % [s.substr(8, 2), s.substr(5, 2), s.substr(0, 4), s.substr(11, 5)]
	return s


static func delete_slot(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot)))


# --- Schreiben -------------------------------------------------------------------------------

static func save_game(slot: int, g: OWGame, meta: Dictionary = {}, unix := -1) -> bool:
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


static func game_to_dict(g: OWGame, meta: Dictionary = {}) -> Dictionary:
	var d := {}
	var gx = meta.get("_spiel_extra", {})
	if typeof(gx) == TYPE_DICTIONARY:
		for k in gx:
			d[k] = gx[k]
	d["system"] = g.system_no
	d["sternkarten"] = g.sternkarten
	d["sternkarten_gesamt"] = g.sternkarten_total
	var tx := {}
	var tex = meta.get("_tech_extra", {})
	if typeof(tex) == TYPE_DICTIONARY:
		tx = tex.duplicate()
	for k in g.techs:
		if int(g.techs[k]) > 0:
			tx[k] = int(g.techs[k])
	d["technologien"] = tx
	var lager := {}
	for p in g.pools:
		var e := {}
		for r in g.pools[p]:
			e[r] = snappedf(float(g.pools[p][r]), 0.001)
		lager[p] = e
	d["lager"] = lager
	d["erkundet"] = _true_keys(g.opened, meta.get("_erkundet_extra", []))
	d["stationen"] = _true_keys(g.stations, meta.get("_stationen_extra", []))
	d["sonden"] = _true_keys(g.probes, meta.get("_sonden_extra", []))
	var pl := {}
	var px = meta.get("_plaetze_extra", {})
	for bk in g.slots:
		var arr: Array = []
		for i in g.slots[bk].size():
			var s: Dictionary = g.slots[bk][i]
			if s["b"] == "" and typeof(px) == TYPE_DICTIONARY and px.has(bk) and typeof(px[bk]) == TYPE_DICTIONARY and px[bk].has(str(i)):
				arr.append(px[bk][str(i)])   # Gebäude aus einer neueren Version unverändert zurückschreiben
			elif s["b"] == "":
				arr.append(null)
			else:
				arr.append({"b": s["b"], "stufe": int(s["lvl"]), "p": snappedf(float(s["p"]), 0.0001)})
		pl[bk] = arr
	if typeof(px) == TYPE_DICTIONARY:
		for bk in px:
			if not pl.has(bk) and px[bk] is Array:
				pl[bk] = px[bk]   # ganzer Körper aus einer neueren Version
	d["plaetze"] = pl
	d["raketen"] = g.rockets
	d["rakete_fortschritt"] = snappedf(g.rocket_p, 0.0001)
	d["rakete_bezahlt"] = g.rocket_paid
	d["startpause"] = snappedf(g.launch_cd, 0.01)
	var fl: Array = []
	for f in g.flights:
		fl.append({"typ": f["typ"], "ziel": f["ziel"], "t": snappedf(float(f["t"]), 0.01), "dauer": f["dauer"],
			"menge": f["menge"]})
	d["fluege"] = fl
	d["automatik_frei"] = g.automatik_unlocked
	d["automatik"] = g.automatik
	d["tanken"] = g.tanken
	d["mission"] = g.mission
	var st := {}
	for k in g.stats:
		st[k] = snappedf(float(g.stats[k]), 0.01)
	d["statistik"] = st
	d["segmente"] = g.segments
	d["segmentlager"] = snappedf(g.seg_stock, 0.0001)
	d["zeit_lauf"] = snappedf(g.time_run, 0.01)
	d["zeit_gesamt"] = snappedf(g.time_total, 0.01)
	d["offline_gesamt"] = snappedf(g.offline_total, 0.01)
	return d


static func _true_keys(dict: Dictionary, extra) -> Array:
	var list: Array = []
	for k in dict:
		if dict[k]:
			list.append(k)
	list.sort()
	if typeof(extra) == TYPE_ARRAY:
		for k in extra:
			if not list.has(k):
				list.append(k)
	return list


# --- Lesen -----------------------------------------------------------------------------------

## Ergebnis: {"ok": bool, "game": OWGame, "meta": {...}, "unix": int, "kaputt": bool}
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


static func game_from_dict(sd: Dictionary, meta: Dictionary) -> OWGame:
	OWDefs.ensure()
	var techs := {}
	var tx := {}
	var tl = sd.get("technologien", {})
	if typeof(tl) == TYPE_DICTIONARY:
		for k in tl:
			if OWDefs.TECH_BY_KEY.has(str(k)):
				techs[str(k)] = mini(count(tl[k]), int(OWDefs.TECH_BY_KEY[str(k)]["max"]))
			else:
				tx[str(k)] = tl[k]
	if not tx.is_empty():
		meta["_tech_extra"] = tx
	var g := OWGame.create(maxi(1, count(sd.get("system", 1))), techs, count(sd.get("sternkarten", 0)),
		count(sd.get("sternkarten_gesamt", 0)))
	g.sternkarten_total = maxi(g.sternkarten_total, g.sternkarten)
	var lager = sd.get("lager", {})
	if typeof(lager) == TYPE_DICTIONARY:
		for p in g.pools:
			if typeof(lager.get(p)) == TYPE_DICTIONARY:
				for r in g.pools[p]:
					g.pools[p][r] = num(lager[p].get(r, 0.0))
	g.opened = {"erde": true, "sonne": true, "werft": true}
	_read_true(sd.get("erkundet", []), OWDefs.BODY_BY_KEY, g.opened, meta, "_erkundet_extra")
	g.stations = {}
	_read_true(sd.get("stationen", []), OWDefs.STATION_COST, g.stations, meta, "_stationen_extra")
	g.probes = {}
	_read_true(sd.get("sonden", []), OWDefs.PROBE_BY_KEY, g.probes, meta, "_sonden_extra")
	var px := {}
	var pl = sd.get("plaetze", {})
	if typeof(pl) == TYPE_DICTIONARY:
		for bk in pl:
			if not g.slots.has(str(bk)):
				px[str(bk)] = pl[bk]
				continue
			if typeof(pl[bk]) != TYPE_ARRAY:
				continue
			var arr: Array = pl[bk]
			var n := mini(arr.size(), g.slots[str(bk)].size())
			for i in n:
				g.slots[str(bk)][i] = {"b": "", "lvl": 0, "p": 0.0}
				var e = arr[i]
				if typeof(e) != TYPE_DICTIONARY:
					continue
				var b := str(e.get("b", ""))
				var bd := OWDefs.building(b)
				if bd.is_empty() or not (str(bk) in bd["wo"]):
					if not px.has(str(bk)):
						px[str(bk)] = {}
					if typeof(px[str(bk)]) == TYPE_DICTIONARY:
						px[str(bk)][str(i)] = e
					continue
				var mx := OWDefs.REP_MAX if b == "replikator" else 100000
				g.slots[str(bk)][i] = {"b": b, "lvl": clampi(count(e.get("stufe", 1)), 1, mx),
					"p": clampf(num(e.get("p", 0.0)), 0.0, 5.0)}
	if not px.is_empty():
		meta["_plaetze_extra"] = px
	g.rockets = mini(count(sd.get("raketen", 0)), 1000)
	g.rocket_p = clampf(num(sd.get("rakete_fortschritt", 0.0)), 0.0, 1.0)
	g.rocket_paid = sd.get("rakete_bezahlt", false) == true
	g.launch_cd = clampf(num(sd.get("startpause", 0.0)), 0.0, 60.0)
	g.flights.clear()
	var fl = sd.get("fluege", [])
	if typeof(fl) == TYPE_ARRAY:
		for f in fl:
			if typeof(f) != TYPE_DICTIONARY:
				continue
			var typ := str(f.get("typ", ""))
			var ziel := str(f.get("ziel", ""))
			if typ == "fracht" and ziel == "fracht" or typ == "sonde" and OWDefs.PROBE_BY_KEY.has(ziel):
				var dauer := maxf(num(f.get("dauer", 1.0)), 0.1)
				g.flights.append({"typ": typ, "ziel": ziel, "t": clampf(num(f.get("t", 0.0)), 0.0, dauer), "dauer": dauer,
					"menge": num(f.get("menge", 0.0))})
	g.automatik_unlocked = sd.get("automatik_frei", false) == true or g.tech("automatik") > 0
	g.automatik = sd.get("automatik", false) == true and g.automatik_unlocked
	g.tanken = sd.get("tanken", false) == true
	g.mission = mini(count(sd.get("mission", 0)), OWDefs.MISSIONS.size())
	var st = sd.get("statistik", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in st:
			g.stats[str(k)] = num(st[k])
	g.segments = mini(count(sd.get("segmente", 0)), OWDefs.DYSON_TOTAL)
	g.seg_stock = minf(num(sd.get("segmentlager", 0.0)), 1.0e9)
	g.time_run = num(sd.get("zeit_lauf", 0.0))
	g.time_total = maxf(num(sd.get("zeit_gesamt", 0.0)), g.time_run)
	g.offline_total = num(sd.get("offline_gesamt", 0.0))
	var gx := {}
	for k in sd:
		if not KNOWN_GAME.has(str(k)):
			gx[str(k)] = sd[k]
	if not gx.is_empty():
		meta["_spiel_extra"] = gx
	g._order_dirty = true
	g.take_events()
	return g


static func _read_true(list, known: Dictionary, target: Dictionary, meta: Dictionary, extra_key: String) -> void:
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


## Kommazahl: keine Zahl, unendlich oder negativ → 0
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
	push_warning("Orbitwerk: Spielstand unlesbar – Kopie behalten: %s.kaputt" % p)
