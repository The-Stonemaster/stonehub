class_name SGSave
extends RefCounted
## Spielstände von Steingott: drei Plätze user://steingott/platz_N.json
## (auf dem Deck ~/.local/share/stonehub/steingott/).
##
## Gespeichert wird die ganze Welt: Höhen, Feuchte und Wald je Feld (gepackt, Base64), Völker, Städte,
## Strecken samt Verlauf, Einheiten, Beziehungen und Statistik. Fahrzeuge, Geschosse und Unwetter
## nicht (sie entstehen neu). Wege der Einheiten werden nach dem Laden neu gesucht.
## Geschrieben wird atomar (temporäre Datei, dann umbenennen); unlesbare Dateien werden leise übergangen
## und als .kaputt aufbewahrt.
## Versionsübergreifend wie die anderen Stonehub-Spiele: Formatversion je Datei, Umwandlungskette,
## Unbekanntes aus neueren Versionen (Felder oben, in der Welt, je Volk und je Stadt) bleibt erhalten und
## wird zurückgeschrieben, eine neuere Versionsnummer bleibt stehen.
##
## Formatversionen:
##   1  (ab Stonehub 0.27.0)

const VERSION := 1
const SLOTS := 3
const MAX_BYTES := 16_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "welt", "ansicht"]
const KNOWN_WORLD := ["seed", "zeit", "breite", "hoehe", "hoehen", "feuchte", "wald", "voelker", "staedte", "routen", "einheiten",
	"beziehungen", "statistik", "naechste_stadt", "naechste_route", "naechste_einheit"]
const KNOWN_F := ["id", "art", "name", "farbe", "lebt", "stufe", "forschung", "gold", "segen", "fluch", "siege",
	"verluste", "erobert", "gegruendet"]
const KNOWN_C := ["id", "volk", "x", "y", "name", "einwohner", "platz", "lp", "wasser", "hafen", "hafen_x",
	"hafen_y", "flughafen", "gegruendet", "aussehen"]

static var dir := "user://steingott"   ## für Tests änderbar


static func slot_path(slot: int) -> String:
	return "%s/platz_%d.json" % [dir, slot]


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


static func count(v) -> int:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return int(v)
	return 0


static func num(v, def := 0.0) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v)
	return def


## Übersicht aller Plätze: [{slot, exists, ok, name, jahr, voelker, spielversion, unix}]
static func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, SLOTS + 1):
		var e := {"slot": i, "exists": exists(i), "ok": false, "name": "Leer", "jahr": 0, "voelker": 0,
			"spielversion": "", "unix": 0}
		if e["exists"]:
			var raw = _read(slot_path(i))
			if typeof(raw) == TYPE_DICTIONARY and typeof(raw.get("welt")) == TYPE_DICTIONARY:
				e["ok"] = true
				e["name"] = _nice_date(str(raw.get("gespeichert", "?")).replace("T", " "))
				e["unix"] = count(raw.get("gespeichert_unix", 0))
				e["spielversion"] = str(raw.get("spielversion", ""))
				var wd: Dictionary = raw["welt"]
				e["jahr"] = int(num(wd.get("zeit", 0.0)) / SGWorld.YEAR_SECONDS)
				var vl = wd.get("voelker", [])
				if typeof(vl) == TYPE_ARRAY:
					var n := 0
					for f in vl:
						if typeof(f) == TYPE_DICTIONARY and bool(f.get("lebt", true)):
							n += 1
					e["voelker"] = n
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


static func delete_slot(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot)))


# --- Schreiben -----------------------------------------------------------------------------------

static func _pack(b: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_DEFLATE))


static func _unpack(s: String, size: int) -> PackedByteArray:
	var raw := Marshalls.base64_to_raw(s)
	if raw.is_empty():
		return PackedByteArray()
	var out := raw.decompress(size, FileAccess.COMPRESSION_DEFLATE)
	return out if out.size() == size else PackedByteArray()


static func save_world(slot: int, w: SGWorld, view: Dictionary = {}) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var out := {}
	for k in w.extra:
		if not KNOWN.has(k) and not str(k).begins_with("_"):
			out[k] = w.extra[k]
	out["version"] = maxi(VERSION, int(w.extra.get("_version", VERSION)))
	out["spielversion"] = GCSave.game_version()
	out["gespeichert"] = Time.get_datetime_string_from_system(false, true)
	out["gespeichert_unix"] = int(Time.get_unix_time_from_system())
	out["welt"] = world_to_dict(w)
	out["ansicht"] = view
	return _write(slot_path(slot), out)


static func world_to_dict(w: SGWorld) -> Dictionary:
	var d := {}
	var wx = w.extra.get("_welt", {})
	if typeof(wx) == TYPE_DICTIONARY:
		for k in wx:
			d[k] = wx[k]
	d["seed"] = w.seed_value
	d["zeit"] = snappedf(w.time, 0.01)
	d["breite"] = SGDefs.W
	d["hoehe"] = SGDefs.H
	d["hoehen"] = _pack(w.heights)
	d["feuchte"] = _pack(w.moist)
	d["wald"] = _pack(w.forest)
	d["naechste_stadt"] = w.next_city
	d["naechste_route"] = w.next_route
	d["naechste_einheit"] = w.next_unit
	var fl: Array = []
	for f in w.factions:
		var e := f.extra.duplicate()
		e["id"] = f.id
		e["art"] = f.kind
		e["name"] = f.name
		e["farbe"] = f.color.to_html(false)
		e["lebt"] = f.alive
		e["stufe"] = f.stage
		e["forschung"] = snappedf(f.research, 0.01)
		e["gold"] = snappedf(f.gold, 0.01)
		e["segen"] = snappedf(f.bless_t, 0.01)
		e["fluch"] = snappedf(f.curse_t, 0.01)
		e["siege"] = f.kills
		e["verluste"] = f.losses
		e["erobert"] = f.captured
		e["gegruendet"] = snappedf(f.founded, 0.01)
		fl.append(e)
	d["voelker"] = fl
	var cl: Array = []
	var ids: Array = w.cities.keys()
	ids.sort()
	for id in ids:
		var c: SGWorld.City = w.cities[id]
		var e := c.extra.duplicate()
		e["id"] = c.id
		e["volk"] = c.fac
		e["x"] = c.x
		e["y"] = c.y
		e["name"] = c.name
		e["einwohner"] = snappedf(c.pop, 0.01)
		e["platz"] = snappedf(c.cap, 0.01)
		e["lp"] = snappedf(c.hp, 0.01)
		e["wasser"] = c.water
		e["hafen"] = c.has_port
		e["hafen_x"] = c.port.x
		e["hafen_y"] = c.port.y
		e["flughafen"] = c.has_air
		e["gegruendet"] = snappedf(c.founded, 0.01)
		e["aussehen"] = c.look
		cl.append(e)
	d["staedte"] = cl
	var rl: Array = []
	for r: SGWorld.Route in w.routes.values():
		var pts: Array = []
		for p in r.pts:
			pts.append(snappedf(p.x, 0.01))
			pts.append(snappedf(p.y, 0.01))
		rl.append({"id": r.id, "art": r.kind, "a": r.a, "b": r.b, "punkte": pts})
	d["routen"] = rl
	var ul: Array = []
	for u in w.units:
		if not u.alive:
			continue
		ul.append({"id": u.id, "typ": SGDefs.u_key(u.type), "volk": u.fac, "x": snappedf(u.pos.x, 0.01),
			"y": snappedf(u.pos.y, 0.01), "lp": snappedf(u.hp, 0.01), "ziel": u.goal, "heimat": u.home,
			"ladung": u.cargo, "strecke": u.rail, "s": snappedf(u.rail_s, 0.01), "richtung": u.rail_dir})
	d["einheiten"] = ul
	var bl: Array = []
	for key: int in w.relations:
		var r: Dictionary = w.relations[key]
		bl.append({"a": key / 32, "b": key % 32, "stimmung": snappedf(float(r["mood"]), 0.01), "krieg": bool(r["war"]),
			"kriegsdauer": snappedf(float(r["war_t"]), 0.01), "waffenruhe": snappedf(float(r["truce"]), 0.01)})
	d["beziehungen"] = bl
	d["statistik"] = w.stats.duplicate()
	return d


static func _write(path: String, data: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)
	return DirAccess.rename_absolute(abs_tmp, abs_path) == OK


# --- Lesen ---------------------------------------------------------------------------------------

static func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return null
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) != OK:
		return null
	return j.data


## Platz laden: {world, view} oder {} bei unlesbarem Stand (der dann als .kaputt aufbewahrt wird)
static func load_slot(slot: int) -> Dictionary:
	var raw = _read(slot_path(slot))
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("welt")) != TYPE_DICTIONARY:
		_keep_broken(slot)
		return {}
	var data: Dictionary = upgrade(raw)
	var w := dict_to_world(data["welt"])
	if w == null:
		_keep_broken(slot)
		return {}
	for k in data:
		if not KNOWN.has(k):
			w.extra[k] = data[k]
	w.extra["_version"] = count(data.get("version", VERSION))
	var view = data.get("ansicht", {})
	return {"world": w, "view": view if typeof(view) == TYPE_DICTIONARY else {}}


static func _keep_broken(slot: int) -> void:
	var p := ProjectSettings.globalize_path(slot_path(slot))
	if FileAccess.file_exists(slot_path(slot)):
		DirAccess.copy_absolute(p, p + ".kaputt")


## Umwandlungskette für ältere Formate (bisher nur Version 1)
static func upgrade(d: Dictionary) -> Dictionary:
	return d


static func dict_to_world(d: Dictionary) -> SGWorld:
	# Weltgröße muss passen (fehlt die Angabe, entscheidet die Länge der Felder)
	if d.has("breite") and (count(d["breite"]) != SGDefs.W or count(d.get("hoehe", 0)) != SGDefs.H):
		return null
	var n := SGDefs.W * SGDefs.H
	var hts := _unpack(str(d.get("hoehen", "")), n)
	var mst := _unpack(str(d.get("feuchte", "")), n)
	var frs := _unpack(str(d.get("wald", "")), n)
	if hts.size() != n or mst.size() != n or frs.size() != n:
		return null
	var w := SGWorld.new()
	w.seed_value = count(d.get("seed", 0))
	w.rng.seed = w.seed_value + count(d.get("naechste_einheit", 0))
	w.heights = hts
	w.moist = mst
	w.forest = frs
	w.time = num(d.get("zeit", 0.0))
	w._init_maps()
	var wx := {}
	for k in d:
		if not KNOWN_WORLD.has(k):
			wx[k] = d[k]
	w.extra["_welt"] = wx
	# Völker (Reihenfolge = Nummer)
	var vl = d.get("voelker", [])
	if typeof(vl) == TYPE_ARRAY:
		for e in vl:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var f := SGWorld.Faction.new()
			f.id = w.factions.size()
			f.kind = clampi(count(e.get("art", 0)), 0, SGDefs.KIND_COUNT - 1)
			f.name = str(e.get("name", "Volk %d" % f.id))
			f.color = Color.html(str(e.get("farbe", "ffffff"))) if Color.html_is_valid(str(e.get("farbe", ""))) else Color.WHITE
			f.alive = bool(e.get("lebt", true))
			f.stage = clampi(count(e.get("stufe", 0)), 0, SGDefs.STAGES - 1)
			f.research = num(e.get("forschung", 0.0))
			f.gold = num(e.get("gold", 0.0))
			f.bless_t = num(e.get("segen", 0.0))
			f.curse_t = num(e.get("fluch", 0.0))
			f.kills = count(e.get("siege", 0))
			f.losses = count(e.get("verluste", 0))
			f.captured = count(e.get("erobert", 0))
			f.founded = num(e.get("gegruendet", 0.0))
			for k in e:
				if not KNOWN_F.has(k):
					f.extra[k] = e[k]
			w.factions.append(f)
	var nf := w.factions.size()
	var cl = d.get("staedte", [])
	if typeof(cl) == TYPE_ARRAY:
		for e in cl:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var fac := count(e.get("volk", -1))
			if fac < 0 or fac >= nf:
				continue
			var c := SGWorld.City.new()
			c.id = count(e.get("id", 0))
			c.fac = fac
			c.x = clampi(count(e.get("x", 0)), 0, SGDefs.W - 1)
			c.y = clampi(count(e.get("y", 0)), 0, SGDefs.H - 1)
			c.name = str(e.get("name", "Stadt"))
			c.pop = maxf(5.0, num(e.get("einwohner", 50.0)))
			c.cap = maxf(100.0, num(e.get("platz", 1000.0)))
			c.level = SGWorld._level_of(c.pop)
			c.hp = clampf(num(e.get("lp", c.max_hp())), 1.0, c.max_hp())
			c.water = bool(e.get("wasser", false))
			c.has_port = bool(e.get("hafen", false))
			c.port = Vector2i(count(e.get("hafen_x", -1)), count(e.get("hafen_y", -1)))
			c.has_air = bool(e.get("flughafen", false))
			c.founded = num(e.get("gegruendet", 0.0))
			c.look = count(e.get("aussehen", 0))
			for k in e:
				if not KNOWN_C.has(k):
					c.extra[k] = e[k]
			if c.id <= 0 or w.cities.has(c.id):
				continue
			w.cities[c.id] = c
			w._names[c.name] = true
	for f in w.factions:
		f.n_cities = 0
	for c: SGWorld.City in w.cities.values():
		w.factions[c.fac].n_cities += 1
	var rl = d.get("routen", [])
	if typeof(rl) == TYPE_ARRAY:
		for e in rl:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var r := SGWorld.Route.new()
			r.id = count(e.get("id", 0))
			r.kind = clampi(count(e.get("art", 0)), 0, 2)
			r.a = count(e.get("a", 0))
			r.b = count(e.get("b", 0))
			var pl = e.get("punkte", [])
			if typeof(pl) != TYPE_ARRAY or not w.cities.has(r.a) or not w.cities.has(r.b) or r.id <= 0:
				continue
			for i in range(0, pl.size() - 1, 2):
				r.pts.append(Vector2(num(pl[i]), num(pl[i + 1])))
			if r.pts.size() < 2:
				continue
			r.build_cum()
			w.routes[r.id] = r
	var ul = d.get("einheiten", [])
	if typeof(ul) == TYPE_ARRAY:
		for e in ul:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var t := SGDefs.unit_id(str(e.get("typ", "")))
			var fac := count(e.get("volk", -1))
			if t < 0 or fac < 0 or fac >= nf or not w.factions[fac].alive:
				continue
			var u := SGWorld.Unit.new()
			u.setup(t)
			u.id = count(e.get("id", 0))
			u.fac = fac
			u.pos = Vector2(clampf(num(e.get("x", 0.0)), 0.0, SGDefs.W - 0.01), clampf(num(e.get("y", 0.0)), 0.0, SGDefs.H - 0.01))
			u.prev = u.pos
			u.hp = clampf(num(e.get("lp", SGDefs.u_hp(t))), 1.0, SGDefs.u_hp(t))
			u.goal = count(e.get("ziel", -1))
			u.home = count(e.get("heimat", -1))
			u.cargo = clampi(count(e.get("ladung", 0)), 0, SGDefs.u_carry(t))
			u.rail = count(e.get("strecke", -1))
			u.rail_s = num(e.get("s", 0.0))
			u.rail_dir = 1 if count(e.get("richtung", 1)) >= 0 else -1
			if u.rail >= 0 and not w.routes.has(u.rail):
				u.rail = -1
				if u.is_rail:
					continue
			w.units.append(u)
	var bl = d.get("beziehungen", [])
	if typeof(bl) == TYPE_ARRAY:
		for e in bl:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var a := count(e.get("a", -1))
			var b := count(e.get("b", -1))
			if a < 0 or b < 0 or a >= nf or b >= nf or a == b:
				continue
			var r := w.rel(a, b)
			r["mood"] = clampf(num(e.get("stimmung", 0.0)), -100.0, 100.0)
			r["war_t"] = num(e.get("kriegsdauer", 0.0))
			r["truce"] = num(e.get("waffenruhe", 0.0))
			if bool(e.get("krieg", false)) and w.factions[a].alive and w.factions[b].alive:
				w._set_war(a, b, true)
				r["war_t"] = num(e.get("kriegsdauer", 0.0))
	var st = d.get("statistik", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in st:
			w.stats[k] = st[k]
	var mx := 0
	for id: int in w.cities:
		mx = maxi(mx, id)
	w.next_city = maxi(count(d.get("naechste_stadt", 1)), mx + 1)
	mx = 0
	for id: int in w.routes:
		mx = maxi(mx, id)
	w.next_route = maxi(count(d.get("naechste_route", 1)), mx + 1)
	mx = 0
	for u in w.units:
		mx = maxi(mx, u.id)
	w.next_unit = maxi(count(d.get("naechste_einheit", 1)), mx + 1)
	w.after_load()
	return w
