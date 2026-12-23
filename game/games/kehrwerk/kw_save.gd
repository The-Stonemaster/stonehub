class_name KWSave
extends RefCounted
## Spielstände von Kehrwerk: drei Plätze user://kehrwerk/slot_1.json … slot_3.json, atomar geschrieben.
## Unlesbare Dateien bleiben als .kaputt erhalten. Versionsübergreifend: Formatversion je Datei, unbekannte
## Felder aus neueren Versionen werden aufbewahrt und zurückgeschrieben. Gebäude und Boden stehen nicht im
## Stand (feste Saat), nur Schrott, Blüte und Fähnchen je Viertel.
##
## Formatversionen:
##   1  (ab Stonehub 0.29.0)

const VERSION := 1
const SLOTS := 3
const MAX_BYTES := 4_000_000
const KNOWN := ["version", "spielversion", "gespeichert", "gespeichert_unix", "spiel"]
const KNOWN_GAME := ["geld", "ansehen", "tag", "stunde", "nacht", "viertel", "roboter", "naechste_nummer", "roh", "ware",
	"preise", "selbstverkauf", "werkhof", "projekte", "funde", "wetter", "vorhersage", "angebote", "auftraege", "bewerber",
	"brief", "statistik", "buch", "verlauf", "fertig", "zufall"]

static var dir := "user://kehrwerk"      ## für Tests änderbar


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [dir, slot]


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


static func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, SLOTS + 1):
		var e := {"slot": i, "exists": exists(i), "ok": false, "name": "Leer", "tag": 0, "geld": 0.0, "projekte": 0, "unix": 0}
		if e["exists"]:
			var raw := _read(slot_path(i))
			if raw.get("spiel") is Dictionary:
				var sd: Dictionary = raw["spiel"]
				var s := str(raw.get("gespeichert", "")).replace("T", " ")
				if s.length() >= 16:
					s = "%s.%s.%s %s" % [s.substr(8, 2), s.substr(5, 2), s.substr(0, 4), s.substr(11, 5)]
				e["ok"] = true
				e["name"] = s
				e["tag"] = maxi(1, int(num(sd.get("tag"), 1.0)))
				e["geld"] = num(sd.get("geld"))
				e["projekte"] = arr(sd.get("projekte")).size()
				e["unix"] = int(num(raw.get("gespeichert_unix")))
			else:
				e["name"] = "Unlesbar"
		out.append(e)
	return out


## Neuester lesbarer Platz, 0 = keiner
static func newest_slot() -> int:
	var best := 0
	var best_t := -1
	for e in list_slots():
		if e["ok"] and int(e["unix"]) > best_t:
			best_t = int(e["unix"])
			best = int(e["slot"])
	return best


static func delete_slot(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot)))


# --- Schreiben ---------------------------------------------------------------------------------

static func save_game(slot: int, g: KWGame, meta := {}) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var out: Dictionary = dic(meta.get("extra")).duplicate(true)
	out["version"] = maxi(VERSION, int(meta.get("version", VERSION)))
	out["spielversion"] = GCSave.game_version()
	out["gespeichert"] = Time.get_datetime_string_from_system(false, true)
	out["gespeichert_unix"] = int(Time.get_unix_time_from_system())
	out["spiel"] = to_dict(g, meta)
	var tmp := slot_path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(JSON.stringify(out, "", true, true))
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(slot_path(slot))) == OK


static func to_dict(g: KWGame, meta := {}) -> Dictionary:
	var d: Dictionary = dic(meta.get("spiel")).duplicate(true)
	d["geld"] = g.money
	d["ansehen"] = g.rep
	d["tag"] = g.day
	d["stunde"] = g.hour
	d["nacht"] = g.night
	var towns := []
	for t in g.towns:
		var flags := []
		for c in t.flags:
			flags.append(t.idx(c))
		var am := []
		var bl := []
		for i in KWTown.N:
			am.append(snappedf(t.amount[i], 0.01))
			bl.append(snappedf(t.bloom[i], 0.01))
		towns.append({"offen": g.open_towns[t.index], "art": Marshalls.raw_to_base64(t.mat), "menge": am, "bluete": bl, "flaggen": flags})
	d["viertel"] = towns
	d["roboter"] = g.robots.map(_robot)
	d["bewerber"] = g.applicants.map(_robot)
	d["naechste_nummer"] = g.next_id
	d["roh"] = Array(g.raw)
	d["ware"] = Array(g.goods)
	d["preise"] = Array(g.price)
	d["selbstverkauf"] = Array(g.auto_sell)
	d["werkhof"] = g.yard
	d["projekte"] = g.built.keys()
	var f := {}
	for k: int in g.finds:
		f[str(k)] = g.finds[k]
	d["funde"] = f
	d["wetter"] = g.weather
	d["vorhersage"] = g.forecast
	d["angebote"] = g.offers
	d["auftraege"] = g.contracts
	d["brief"] = g.letter
	d["statistik"] = g.stats
	d["buch"] = g.book
	d["verlauf"] = g.history
	d["fertig"] = g.finished
	d["zufall"] = str(g.rng.state)
	return d


static func _robot(r: KWRobot) -> Dictionary:
	return {"nr": r.id, "modell": r.model, "name": r.title, "eigenheit": r.trait_key, "stufe": r.level, "erfahrung": r.xp,
		"module": r.modules, "viertel": r.town, "aufgabe": r.task, "takt": r.takt, "akku": r.battery, "zustand": r.health,
		"laune": r.mood, "x": r.pos.x, "y": r.pos.y, "last": Array(r.load_by), "panne": r.job == KWRobot.Job.BROKEN,
		"gesamt": r.total, "heute": r.today}


# --- Lesen -------------------------------------------------------------------------------------

## {"ok", "game", "meta"}; ok = false bei leerem oder unlesbarem Platz
static func load_game(slot: int) -> Dictionary:
	if not exists(slot):
		return {"ok": false}
	var raw := _read(slot_path(slot))
	if not raw.get("spiel") is Dictionary:
		var p := ProjectSettings.globalize_path(slot_path(slot))
		DirAccess.copy_absolute(p, p + ".kaputt")
		push_warning("Kehrwerk: Spielstand unlesbar – Kopie behalten: %s.kaputt" % p)
		return {"ok": false}
	var meta := {"version": int(num(raw.get("version"), 1.0)), "extra": {}, "spiel": {}}
	for k: String in raw:
		if not KNOWN.has(k):
			meta["extra"][k] = raw[k]
	var sd: Dictionary = raw["spiel"]
	for k: String in sd:
		if not KNOWN_GAME.has(k):
			meta["spiel"][k] = sd[k]
	return {"ok": true, "game": from_dict(sd), "meta": meta}


static func from_dict(d: Dictionary) -> KWGame:
	var g := KWGame.create()
	g.money = num(d.get("geld"), 0.0, true)
	g.rep = int(num(d.get("ansehen")))
	g.day = maxi(1, int(num(d.get("tag"), 1.0)))
	g.hour = clampf(num(d.get("stunde"), KWDefs.DAY_START), KWDefs.DAY_START, 23.0)
	g.night = d.get("nacht") is bool and d["nacht"]
	g.next_id = maxi(1, int(num(d.get("naechste_nummer"), 1.0)))
	var tl := arr(d.get("viertel"))
	for i in mini(tl.size(), g.towns.size()):
		if tl[i] is Dictionary:
			g.open_towns[i] = i == 0 or (tl[i].get("offen") is bool and tl[i]["offen"])
			_read_town(g.towns[i], tl[i])
	g.built.clear()
	for k: Variant in arr(d.get("projekte")):
		if KWDefs.PROJECTS.has(k):
			g.built[str(k)] = true
	for k: String in g.yard:
		g.yard[k] = clampi(int(num(dic(d.get("werkhof")).get(k))), 0, int(KWDefs.YARD[k][3]))
	_floats(g.raw, d.get("roh"), 0.0, 1e6)
	_floats(g.goods, d.get("ware"), 0.0, 1e6)
	_floats(g.price, d.get("preise"), 0.4, 2.0)
	var au := arr(d.get("selbstverkauf"))
	for i in mini(au.size(), 5):
		g.auto_sell[i] = au[i] is bool and au[i]
	var fd := dic(d.get("funde"))
	for k: String in fd:
		if k.is_valid_int() and k.to_int() >= 0 and k.to_int() < KWDefs.FINDS.size():
			g.finds[k.to_int()] = int(num(fd[k]))
	g.weather = str(d.get("wetter")) if KWDefs.WEATHER.has(d.get("wetter")) else "sonne"
	g.forecast = str(d.get("vorhersage")) if KWDefs.WEATHER.has(d.get("vorhersage")) else "wolken"
	g.robots.clear()
	for e: Variant in arr(d.get("roboter")):
		var r := _read_robot(e)
		if r != null:
			if not g.open_towns[r.town]:
				r.town = 0
			var t := g.towns[r.town]
			if not t.inside(r.cell()) or not t.passable(t.idx(r.cell()), r.way()):
				r.pos = Vector2(t.door)
			r.pos = Vector2(r.cell())      # Wege beginnen in der Feldmitte
			r.prev = r.pos
			if g.night and r.job != KWRobot.Job.BROKEN:
				r.job = KWRobot.Job.OFF
			g.robots.append(r)
			g.next_id = maxi(g.next_id, r.id + 1)
	if g.robots.is_empty():
		var r := g.make_robot("murmel")
		g._place(r, 0)
		g.robots.append(r)
	g.applicants.clear()
	for e: Variant in arr(d.get("bewerber")):
		var r := _read_robot(e)
		if r != null:
			g.applicants.append(r)
	g.offers = _contracts(d.get("angebote"))
	g.contracts = _contracts(d.get("auftraege"))
	g.letter = clampi(int(num(d.get("brief"))), 0, KWDefs.LETTERS.size())
	var st := dic(d.get("statistik"))
	for k: String in st:
		g.stats[k] = num(st[k])
	var bk := dic(d.get("buch"))
	for k: String in bk:
		g.book[k] = num(bk[k], 0.0, true)
	for e: Variant in arr(d.get("verlauf")):
		if e is Dictionary:
			var h := {}
			for k: String in e:
				h[k] = num(e[k], 0.0, true)
			g.history.append(h)
	g.finished = d.get("fertig") is bool and d["fertig"]
	if str(d.get("zufall")).is_valid_int():
		g.rng.state = str(d["zufall"]).to_int()
	g._recount()
	g.take_events()
	return g


static func _read_town(t: KWTown, d: Dictionary) -> void:
	var m := Marshalls.base64_to_raw(str(d.get("art"))) if d.get("art") is String and str(d["art"]).length() % 4 == 0 else PackedByteArray()
	var am := arr(d.get("menge"))
	var bl := arr(d.get("bluete"))
	if m.size() != KWTown.N or am.size() != KWTown.N:
		return      # unbrauchbar: Viertel im Anfangszustand
	t.left = 0.0
	for i in KWTown.N:
		var n := num(am[i])
		var ok := m[i] > 0 and m[i] <= 5 and n > 0.0 and t.solid[i] == 0
		t.mat[i] = m[i] if ok else 0
		t.amount[i] = n if ok else 0.0
		t.left += t.amount[i]
		t.bloom[i] = clampf(num(bl[i]), 0.0, 1.0) if i < bl.size() else 0.0
	for c: Variant in arr(d.get("flaggen")):
		var i := int(num(c))
		if i < KWTown.N and t.flags.size() < 3 and t.mat[i] != 0:
			t.flags.append(Vector2i(i % KWTown.W, i / KWTown.W))


static func _read_robot(e: Variant) -> KWRobot:
	if not e is Dictionary or not KWDefs.MODELS.has(e.get("modell")):
		return null
	var d: Dictionary = e
	var r := KWRobot.new()
	r.id = maxi(1, int(num(d.get("nr"), 1.0)))
	r.model = str(d["modell"])
	r.title = str(d.get("name", "Knirps")).left(16)
	r.trait_key = str(d.get("eigenheit")) if KWDefs.TRAITS.has(d.get("eigenheit")) else "frueh"
	r.level = clampi(int(num(d.get("stufe"), 1.0)), 1, KWDefs.LEVEL_MAX)
	r.xp = num(d.get("erfahrung"))
	for k: String in r.modules:
		r.modules[k] = clampi(int(num(dic(d.get("module")).get(k))), 0, KWDefs.MODULE_MAX)
	r.town = clampi(int(num(d.get("viertel"))), 0, KWDefs.DISTRICTS.size() - 1)
	r.task = clampi(int(num(d.get("aufgabe"), -1.0, true)), -1, 4)
	r.takt = clampi(int(num(d.get("takt"), 1.0)), 0, 2)
	r.battery = clampf(num(d.get("akku"), 1.0), 0.0, 1.0)
	r.health = clampf(num(d.get("zustand"), 1.0), 0.0, 1.0)
	r.mood = clampf(num(d.get("laune"), 0.8), 0.0, 1.0)
	r.pos = Vector2(num(d.get("x"), 12.0), num(d.get("y"), 7.0))
	_floats(r.load_by, d.get("last"), 0.0, 1e4)
	r.total = num(d.get("gesamt"))
	r.today = num(d.get("heute"))
	if d.get("panne") is bool and d["panne"]:
		r.job = KWRobot.Job.BROKEN
	return r


static func _contracts(v: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Variant in arr(v):
		if e is Dictionary and e.get("art") in ["sammeln", "liefern", "raeumen"] and out.size() < 3:
			out.append({"art": e["art"], "tage": maxi(1, int(num(e.get("tage"), 1.0))), "stand": num(e.get("stand")),
				"was": clampi(int(num(e.get("was"))), 0, 4), "ziel": maxf(1.0, num(e.get("ziel"), 1.0)), "geld": int(num(e.get("geld"))),
				"rep": int(num(e.get("rep")))})
	return out


static func _floats(into: PackedFloat32Array, v: Variant, lo: float, hi: float) -> void:
	var a := arr(v)
	for i in mini(a.size(), into.size()):
		into[i] = clampf(num(a[i]), lo, hi)


static func arr(v: Variant) -> Array:
	return v if v is Array else []


static func dic(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## Zahl aus dem Spielstand; alles andere (auch unendlich, sonst negativ) wird zum Ersatzwert.
static func num(v: Variant, other := 0.0, negative := false) -> float:
	if v is int or v is float:
		var f := float(v)
		if is_finite(f) and (negative or f >= 0.0):
			return f
	return other


static func _read(p: String) -> Dictionary:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	return json.data
