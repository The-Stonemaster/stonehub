class_name MWSave
extends RefCounted
## Spielstände von Mondwerk: drei Plätze user://mondwerk/slot_1.json … slot_3.json
## (auf dem Deck ~/.local/share/stonehub/mondwerk/).
##
## Gespeichert wird alles außer der Karte selbst: Die entsteht aus dem Zufallswert neu (Kartenversion
## „karte“ – ändert sich die Erzeugung einmal, muss die alte Version für alte Stände erhalten bleiben).
## Geschrieben wird atomar (temporäre Datei, dann umbenennen); unlesbare Dateien werden leise übergangen
## und als .kaputt aufbewahrt.
## Versionsübergreifend wie Galactic Crystal: Formatversion je Datei, Umwandlungskette, Unbekanntes aus
## neueren Versionen (Felder, Gebäudetypen, Rohstoffe) bleibt erhalten und wird zurückgeschrieben, eine
## neuere Versionsnummer bleibt stehen.
##
## Formatversionen:
##   1  (ab Stonehub 0.18.0)

const VERSION := 1
const MAP_VERSION := 1
const SLOTS := 3
const MAX_BYTES := 8_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "welt"]
const KNOWN_WORLD := ["seed", "karte", "zeit", "sonne", "mission", "starts", "lager", "geliefert", "frei",
	"gebaeude", "drohne", "zoom", "auswahl", "naechste_id"]
const KNOWN_B := ["typ", "x", "y", "r", "teile", "filter", "vorrat", "ausgabe", "arbeit", "laeuft",
	"ladung", "treibstoff", "rampe", "rampe_t", "durch", "erzeugt"]

static var dir := "user://mondwerk"   ## für Tests änderbar


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [dir, slot]


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


## Übersicht aller Plätze: [{slot, exists, ok, name, mission, starts, spielversion, unix}]
static func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, SLOTS + 1):
		var e := {"slot": i, "exists": exists(i), "ok": false, "name": "Leer", "mission": 0, "starts": 0,
			"spielversion": "", "unix": 0}
		if e["exists"]:
			var raw = _read(slot_path(i))
			if typeof(raw) == TYPE_DICTIONARY and typeof(raw.get("welt")) == TYPE_DICTIONARY:
				e["ok"] = true
				e["name"] = str(raw.get("gespeichert", "?")).replace("T", " ")
				e["name"] = _nice_date(e["name"])
				e["unix"] = count(raw.get("gespeichert_unix", 0))
				e["spielversion"] = str(raw.get("spielversion", ""))
				var wd: Dictionary = raw["welt"]
				e["mission"] = count(wd.get("mission", 0))
				e["starts"] = count(wd.get("starts", 0))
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


# --- Schreiben ---------------------------------------------------------------------------

static func save_world(slot: int, w: MWWorld, ui: Dictionary = {}, meta: Dictionary = {}) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var out := {}
	var extra = meta.get("_extra", {})
	if typeof(extra) == TYPE_DICTIONARY:
		for k in extra:
			out[k] = extra[k]
	out["version"] = maxi(VERSION, int(meta.get("_version", VERSION)))
	out["spielversion"] = GCSave.game_version()
	out["gespeichert"] = Time.get_datetime_string_from_system(false, true)
	out["gespeichert_unix"] = int(Time.get_unix_time_from_system())
	out["welt"] = world_to_dict(w, ui, meta)
	return _write(slot_path(slot), out)


static func world_to_dict(w: MWWorld, ui: Dictionary = {}, meta: Dictionary = {}) -> Dictionary:
	var d := {}
	var wextra = meta.get("_welt_extra", {})
	if typeof(wextra) == TYPE_DICTIONARY:
		for k in wextra:
			d[k] = wextra[k]
	d["seed"] = w.seed_value
	d["karte"] = MAP_VERSION
	d["zeit"] = snappedf(w.play_time, 0.01)
	d["sonne"] = snappedf(w.sun_t, 0.01)
	d["mission"] = w.mission
	d["starts"] = w.launches
	d["naechste_id"] = w.next_building_id
	var lager := {}
	var geliefert := {}
	for i in range(1, MWDefs.ITEM_COUNT):
		lager[MWDefs.ITEM_KEYS[i]] = w.lager[i]
		geliefert[MWDefs.ITEM_KEYS[i]] = w.delivered[i]
	var lx = meta.get("_lager_extra", {})
	if typeof(lx) == TYPE_DICTIONARY:
		for k in lx:
			lager[k] = lx[k]
	d["lager"] = lager
	d["geliefert"] = geliefert
	var frei: Array = []
	for t in MWDefs.BUILD_ORDER:
		if w.unlocked.has(t):
			frei.append(t)
	var fx = meta.get("_frei_extra", [])
	if typeof(fx) == TYPE_ARRAY:
		for t in fx:
			if not frei.has(t):
				frei.append(t)
	d["frei"] = frei
	var list: Array = []
	var ids: Array = w.buildings.keys()
	ids.sort()
	for id in ids:
		var b: MWBuilding = w.buildings[id]
		if b.kind == MWDefs.K_CORE:
			continue
		list.append(_building_to_dict(b))
	var ux = meta.get("_unbekannt", [])
	if typeof(ux) == TYPE_ARRAY:
		list.append_array(ux)
	d["gebaeude"] = list
	for k in ui:
		d[k] = ui[k]
	return d


static func _building_to_dict(b: MWBuilding) -> Dictionary:
	var e := {"typ": b.type, "x": b.x, "y": b.y, "r": b.rot}
	if b.items.size() > 0:
		var it: Array = []
		for i in b.items.size():
			it.append([MWDefs.ITEM_KEYS[b.items[i]], snappedf(b.pos[i], 0.001)])
		e["teile"] = it
	if b.kind == MWDefs.K_SORTER and b.filter != 0:
		e["filter"] = MWDefs.ITEM_KEYS[b.filter]
	var v := {}
	for i in range(1, MWDefs.ITEM_COUNT):
		if b.inbuf[i] > 0:
			v[MWDefs.ITEM_KEYS[i]] = b.inbuf[i]
	if not v.is_empty():
		e["vorrat"] = v
	if b.outq.size() > 0:
		var q: Array = []
		for item in b.outq:
			q.append(MWDefs.ITEM_KEYS[item])
		e["ausgabe"] = q
	if b.crafting:
		e["laeuft"] = true
		e["arbeit"] = snappedf(b.progress, 0.001)
	if b.produced > 0:
		e["erzeugt"] = b.produced
	if b.kind == MWDefs.K_BATTERY:
		e["ladung"] = snappedf(b.charge, 0.1)
	if b.kind == MWDefs.K_PAD:
		e["treibstoff"] = b.fuel
		e["rampe"] = b.pad_state
		e["rampe_t"] = snappedf(b.pad_t, 0.01)
	var durch: Array = []
	for s in b.pass_items.size():
		if b.pass_items[s] != 0:
			durch.append([s, MWDefs.ITEM_KEYS[b.pass_items[s]], b.pass_from[s], snappedf(b.pass_t[s], 0.001)])
	if not durch.is_empty():
		e["durch"] = durch
	return e


# --- Lesen -------------------------------------------------------------------------------

## Ergebnis: {"ok": bool, "world": MWWorld, "ui": {drohne, zoom, auswahl}, "meta": {...}, "kaputt": bool}
static func load_world(slot: int) -> Dictionary:
	var out := {"ok": false, "kaputt": false}
	if not exists(slot):
		return out
	var raw = _read(slot_path(slot))
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("welt")) != TYPE_DICTIONARY:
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
	var res := world_from_dict(d["welt"], meta)
	out["world"] = res["world"]
	out["ui"] = res["ui"]
	out["meta"] = meta
	out["ok"] = true
	return out


static func world_from_dict(wd: Dictionary, meta: Dictionary) -> Dictionary:
	var w := MWWorld.new()
	w._setup(count(wd.get("seed", 1)))
	w.core = w._add("kern", MWGen.CORE_X, MWGen.CORE_Y, 0)
	w.play_time = num(wd.get("zeit", 0.0))
	w.sun_t = fposmod(num(wd.get("sonne", MWDefs.SUN_START)), MWDefs.SUN_CYCLE)
	w.sun = MWDefs.sun_at(w.sun_t)
	w._night = w.is_night()
	w.mission = mini(count(wd.get("mission", 0)), MWDefs.MISSIONS.size())
	w.launches = count(wd.get("starts", 0))
	var lx := {}
	var lager = wd.get("lager", {})
	if typeof(lager) == TYPE_DICTIONARY:
		for k in lager:
			var item := MWDefs.item_from_key(str(k))
			if item > 0:
				w.lager[item] = count(lager[k])
			else:
				lx[str(k)] = lager[k]
	if not lx.is_empty():
		meta["_lager_extra"] = lx
	var gel = wd.get("geliefert", {})
	if typeof(gel) == TYPE_DICTIONARY:
		for k in gel:
			var item := MWDefs.item_from_key(str(k))
			if item > 0:
				w.delivered[item] = count(gel[k])
	var fx: Array = []
	var frei = wd.get("frei", [])
	if typeof(frei) == TYPE_ARRAY:
		for t in frei:
			if MWDefs.B.has(str(t)):
				w.unlocked[str(t)] = true
			else:
				fx.append(t)
	for t in MWDefs.START_UNLOCKED:
		w.unlocked[t] = true
	# Freischaltungen erfüllter Missionen nachtragen (falls neue Gebäude dazugekommen sind)
	for i in w.mission:
		for t: String in MWDefs.MISSIONS[i]["unlock"]:
			w.unlocked[t] = true
	if not fx.is_empty():
		meta["_frei_extra"] = fx
	var unknown: Array = []
	var list = wd.get("gebaeude", [])
	if typeof(list) == TYPE_ARRAY:
		for e in list:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var type := str(e.get("typ", ""))
			if not MWDefs.B.has(type) or type == "kern":
				unknown.append(e)
				continue
			var b := _restore_building(w, e, type)
			if b == null:
				unknown.append(e)
	if not unknown.is_empty():
		meta["_unbekannt"] = unknown
	w.next_building_id = maxi(w.next_building_id, count(wd.get("naechste_id", 0)))
	var wextra := {}
	for k in wd:
		if not KNOWN_WORLD.has(str(k)):
			wextra[str(k)] = wd[k]
	if not wextra.is_empty():
		meta["_welt_extra"] = wextra
	var ui := {}
	for k in ["drohne", "zoom", "auswahl"]:
		if wd.has(k):
			ui[k] = wd[k]
	return {"world": w, "ui": ui}


static func _restore_building(w: MWWorld, e: Dictionary, type: String) -> MWBuilding:
	var x := count(e.get("x", -1))
	var y := count(e.get("y", -1))
	var s := MWDefs.size_of(type)
	if x + s > MWWorld.W or y + s > MWWorld.H:
		return null
	for yy in range(y, y + s):
		for xx in range(x, x + s):
			if w.occ[yy * MWWorld.W + xx] != 0 or w.terrain[yy * MWWorld.W + xx] == MWDefs.T_FELS:
				return null
	if MWDefs.def(type)["kind"] == MWDefs.K_PAD and w.pad != null:
		return null
	var b := w._add(type, x, y, count(e.get("r", 0)) % 4)
	var teile = e.get("teile", [])
	if typeof(teile) == TYPE_ARRAY and b.kind == MWDefs.K_BELT:
		var last := 2.0
		for t in teile:
			if typeof(t) == TYPE_ARRAY and t.size() >= 2:
				var item := MWDefs.item_from_key(str(t[0]))
				var p := clampf(num(t[1]), 0.0, 1.0)
				if item > 0 and b.items.size() < 4 and p <= last - MWDefs.BELT_SPACING * 0.99:
					b.items.append(item)
					b.pos.append(p)
					last = p
	if b.kind == MWDefs.K_SORTER:
		b.filter = maxi(0, MWDefs.item_from_key(str(e.get("filter", ""))))
	var v = e.get("vorrat", {})
	if typeof(v) == TYPE_DICTIONARY:
		for k in v:
			var item := MWDefs.item_from_key(str(k))
			if item > 0:
				b.inbuf[item] = mini(count(v[k]), 99)
	var q = e.get("ausgabe", [])
	if typeof(q) == TYPE_ARRAY:
		for k in q:
			var item := MWDefs.item_from_key(str(k))
			if item > 0 and b.outq.size() < 8:
				b.outq.append(item)
	if b.kind == MWDefs.K_MACHINE or b.kind == MWDefs.K_DRILL:
		b.crafting = e.get("laeuft", false) == true
		b.progress = clampf(num(e.get("arbeit", 0.0)), 0.0, 0.999)
	b.produced = count(e.get("erzeugt", 0))
	if b.kind == MWDefs.K_BATTERY:
		b.charge = clampf(num(e.get("ladung", 0.0)), 0.0, float(MWDefs.B[type]["cap"]))
	if b.kind == MWDefs.K_PAD:
		b.fuel = count(e.get("treibstoff", 0))
		b.pad_state = clampi(count(e.get("rampe", 0)), 0, 3)
		b.pad_t = num(e.get("rampe_t", 0.0))
	var durch = e.get("durch", [])
	if typeof(durch) == TYPE_ARRAY:
		for t in durch:
			if typeof(t) == TYPE_ARRAY and t.size() >= 4:
				var s_i := count(t[0])
				var item := MWDefs.item_from_key(str(t[1]))
				if s_i < b.pass_items.size() and item > 0:
					b.pass_items[s_i] = item
					b.pass_from[s_i] = count(t[2]) % 4
					b.pass_t[s_i] = clampf(num(t[3]), 0.0, MWDefs.PASS_TIME)
	# unbekannte Felder des Gebäudes bleiben nicht erhalten (Gebäude werden neu geschrieben) –
	# neue Felder künftiger Versionen müssen daher einen sinnvollen Standardwert haben
	return b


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
	var ok := f.store_string(JSON.stringify(content))
	f.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(p)) == OK


static func _keep_broken(p: String) -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".kaputt"))
	push_warning("Mondwerk: Spielstand unlesbar – Kopie behalten: %s.kaputt" % p)
