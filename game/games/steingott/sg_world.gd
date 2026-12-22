class_name SGWorld
extends RefCounted
## Simulation von Steingott: eine Pixelwelt, in der Völker wachsen, forschen, Städte gründen, Bahnen,
## Seewege und Flugrouten bauen, handeln und Kriege führen. Der Spieler steuert nichts direkt, er formt
## die Welt und greift mit Götterwerkzeugen ein.
##
## Feste Raten, getrennt vom Zeichnen (step() läuft im Physiktakt mit der Spielgeschwindigkeit):
##   Bewegung, Schüsse, Fahrzeuge   30 Hz  (MOVE_DT) – die Darstellung blendet zwischen zwei Schritten
##   Zielsuche, Stadtabwehr          10 Hz  (über die Bewegungsschritte verteilt)
##   Wirtschaft, Aufstellen          2 Hz   (ECON_DT)
##   Ausbreitung, Diplomatie, Bau    0,5 Hz (AI_DT, die Völker reihum versetzt)
##   Gebiete                         in Stücken über mehrere Takte (TERR_PER_STEP Städte je Takt)
## Obergrenzen: MAX_UNITS Einheiten, MAX_VEHICLES Fahrzeuge, MAX_FX Geschosse – damit bleibt der Takt klein.

const MOVE_DT := 1.0 / 30.0       ## Schritt je Einheit (jede Einheit alle drei Unterschritte)
const SUB_DT := 1.0 / 90.0        ## Unterschritt: ein Drittel der Einheiten je Unterschritt
const ECON_DT := 0.5
const AI_DT := 2.0
const MAX_UNITS := 800
const MAX_VEHICLES := 260
const MAX_FX := 260
const MAX_BOOMS := 120
const GRID_CELL := 8               ## Felder je Zelle des Suchrasters
const GRID_W := SGDefs.W / GRID_CELL + 2
const COARSE := 2                  ## Gebietsraster: 2 × 2 Felder
const CW := SGDefs.W / COARSE
const CH := SGDefs.H / COARSE
const TERR_PER_STEP := 10
const NONE := 255
const YEAR_SECONDS := 6.0
const START_EXTRA := 2             ## so viele Völker kommen zu den fünf Arten noch dazu
const CONTACT := 64.0              ## Städte näher als das: Völker sind Nachbarn          ## eine Spielsekunde ist ein Sechstel Jahr

# --- Klassen -------------------------------------------------------------------------------------

class Faction:
	var id := 0
	var kind := 0
	var name := ""
	var color := Color.WHITE
	var alive := true
	var stage := 0
	var research := 0.0
	var gold := 40.0
	var bless_t := 0.0
	var curse_t := 0.0
	var pop := 0.0             ## Summe, im Wirtschaftstakt gezählt
	var n_cities := 0
	var n_units := 0
	var kills := 0
	var losses := 0
	var captured := 0
	var founded := 0.0
	var target_city := -1      ## Kriegsziel
	var front_city := -1       ## eigene Stadt am nächsten am Ziel
	var reach_land := false    ## Kriegsziel über Land erreichbar
	var sea_target := -1       ## Ziel an der Küste für Schiffe
	var extra := {}            ## Unbekanntes aus neueren Spielständen


class City:
	var id := 0
	var fac := 0
	var x := 0
	var y := 0
	var name := ""
	var pop := 50.0
	var cap := 1000.0
	var hp := 60.0
	var level := 1
	var water := false         ## Unterwasserstadt
	var has_port := false
	var port := Vector2i(-1, -1)
	var has_air := false
	var attacked_t := 0.0      ## > 0: wird gerade angegriffen
	var shoot_cd := 0.0
	var founded := 0.0
	var look := 0              ## Zufallswert für die Darstellung
	var capital := false       ## Hauptstadt (trägt ab Stufe 3 das Wahrzeichen)
	var wonder := false
	var razed_t := -100.0
	var extra := {}

	func cell() -> Vector2i:
		return Vector2i(x, y)

	func center() -> Vector2:
		return Vector2(x + 0.5, y + 0.5)

	func max_hp() -> float:
		return 40.0 + level * 45.0


class Route:
	var id := 0
	var kind := 0              ## R_RAIL, R_SEA, R_AIR
	var a := 0                 ## Stadt
	var b := 0
	var pts := PackedVector2Array()
	var cum := PackedFloat32Array()
	var length := 0.0
	var spawn_t := 0.0
	var vehicles := 0

	func build_cum() -> void:
		cum = PackedFloat32Array()
		cum.resize(pts.size())
		var s := 0.0
		for i in pts.size():
			if i > 0:
				s += pts[i].distance_to(pts[i - 1])
			cum[i] = s
		length = s

	## Lage und Richtung bei Weg s
	func at(s: float) -> Array:
		if pts.size() < 2:
			return [pts[0] if pts.size() > 0 else Vector2.ZERO, Vector2.RIGHT]
		s = clampf(s, 0.0, length)
		var i := cum.bsearch(s)
		i = clampi(i, 1, pts.size() - 1)
		var seg := cum[i] - cum[i - 1]
		var f := 0.0 if seg <= 0.0001 else (s - cum[i - 1]) / seg
		var d := pts[i] - pts[i - 1]
		return [pts[i - 1].lerp(pts[i], f), d.normalized() if d.length() > 0.0001 else Vector2.RIGHT]


class Vehicle:
	var route := 0
	var s := 0.0
	var dir := 1
	var speed := 2.0
	var kind := 0
	var rkind := 0
	var fac := 0
	var pos := Vector2.ZERO
	var prev := Vector2.ZERO
	var heading := Vector2.RIGHT
	var upd_t := 0.0


class Unit:
	var id := 0
	var type := 0
	var fac := 0
	var domain := 0
	var pos := Vector2.ZERO
	var prev := Vector2.ZERO
	var hp := 10.0
	var cd := 0.0
	var goal := -1             ## Zielstadt (-1 = ruht)
	var home := -1
	var path := PackedVector2Array()
	var pi := 0
	var path_ver := 0
	var target: Unit = null
	var search_t := 0.0
	var heading := Vector2.RIGHT
	var orbit := 0.0
	var cargo := 0
	var rail := -1             ## Panzerzug: Route
	var rail_s := 0.0
	var rail_dir := 1
	var alive := true
	var flash := 0.0           ## Trefferblitz für die Darstellung
	var upd_t := 0.0           ## Zeitpunkt des letzten Schritts (für die Darstellung)
	# Werte der Art, beim Aufstellen übernommen (spart Tabellenzugriffe im Takt)
	var range_t := 1.0
	var speed := 1.0
	var hits := 0
	var bit := 1               ## eigene Trefferklasse
	var stealth := false
	var is_rail := false

	func setup(t: int) -> void:
		type = t
		domain = SGDefs.u_domain(t)
		range_t = SGDefs.u_range(t)
		speed = SGDefs.u_speed(t)
		hits = SGDefs.u_hits(t)
		bit = SGDefs.hit_bit(domain)
		stealth = (SGDefs.u_flags(t) & SGDefs.F_STEALTH) != 0
		is_rail = (SGDefs.u_flags(t) & SGDefs.F_RAIL) != 0
	var req := ""              ## angeforderter Weg (Schlüssel), solange er im Hintergrund gesucht wird
	var req_ver := 0


class Fx:
	var kind := 0
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var t := 0.0
	var dur := 0.2


class Boom:
	var pos := Vector2.ZERO
	var t := 0.0
	var size := 1.0
	var kind := 0              ## 0 Explosion, 1 Blitz, 2 Funkeln (Segen), 3 Seuche, 4 Spritzer, 5 Rauch,
	                           ## 6 sinkendes Wrack, 7 abstürzender Flieger, 8 Schockwelle, 9 Großbrand
	var sprite := ""           ## Wrack/Absturz: Bild der Einheit
	var fac := 0
	var heading := Vector2.RIGHT


class Storm:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var r := 7.0
	var life := 18.0
	var strike_t := 0.0


class Meteor:
	var pos := Vector2.ZERO
	var t := 1.3


# --- Zustand -------------------------------------------------------------------------------------

var seed_value := 0
var rng := RandomNumberGenerator.new()
var heights := PackedByteArray()
var moist := PackedByteArray()
var forest := PackedByteArray()
var terrain := PackedByteArray()
var nav := SGNav.new()

var factions: Array[Faction] = []
var cities := {}               ## id → City
var routes := {}               ## id → Route
var vehicles: Array[Vehicle] = []
var units: Array[Unit] = []
var fx: Array[Fx] = []
var booms: Array[Boom] = []
var storms: Array[Storm] = []
var meteors: Array[Meteor] = []
var relations := {}            ## a * 32 + b (a < b) → {mood, war, war_t, truce}
var war_bits := PackedByteArray()  ## 32 × 32, schneller Blick „Krieg?“

var next_city := 1
var next_route := 1
var next_unit := 1
var time := 0.0
var shake := 0.0
var flash := 0.0               ## heller Lichtblitz über dem Bild (Meteor, Blitz), klingt ab

# Gebiete (Raster 2 × 2 Felder)
var owner := PackedByteArray()
var _t_owner := PackedByteArray()
var _t_dist := PackedFloat32Array()
var _t_list: Array = []
var _t_pos := -1
var territory_dirty := true
var territory_version := 0

# Änderungen für die Darstellung
var dirty_rects: Array[Rect2i] = []
var events: Array[Dictionary] = []
var event_count := 0
var sfx: Array = []            ## [name, Lage] – die Szene spielt sie gedrosselt ab
var stats := {"kriege": 0, "eroberungen": 0, "staedte": 0, "einheiten": 0, "meteore": 0}
var extra := {}

var prof := {}                 ## höchste Rechenzeit je Abschnitt in µs (für Tests und Messungen)
var prof_slow := {}            ## wie oft ein Abschnitt länger als 2,5 ms brauchte
var _move_acc := 0.0
var _econ_acc := 0.0
var _ai_acc := 0.0
var _ai_turn := 0
var _tick := 0
var _grid := {}
var _waiting: Array[Unit] = []
const UNIT_SPEED := 1.5            ## Tempo aller Einheiten (die Werte in SGDefs sind relativ)
var _names := {}
var _by_fac := {}
var _rcount := {}
var _rlink := {}
var _rindex_n := -1
var _rindex_next := -1


# --- Anlegen -------------------------------------------------------------------------------------

static func create(seed_v: int, with_factions := true) -> SGWorld:
	var w := SGWorld.new()
	w.seed_value = seed_v
	w.rng.seed = seed_v
	var g := SGGen.generate(seed_v)
	w.heights = g["heights"]
	w.moist = g["moist"]
	w.forest = g["forest"]
	w._init_maps()
	if with_factions:
		w.populate()
	return w


func _init_maps() -> void:
	terrain.resize(SGDefs.W * SGDefs.H)
	for y in SGDefs.H:
		for x in SGDefs.W:
			terrain[y * SGDefs.W + x] = _calc_terrain(x, y)
	nav.build(terrain)
	owner.resize(CW * CH)
	owner.fill(NONE)
	war_bits.resize(32 * 32)
	war_bits.fill(0)
	territory_dirty = true
	dirty_rects.append(Rect2i(0, 0, SGDefs.W, SGDefs.H))


func _calc_terrain(x: int, y: int) -> int:
	var i := y * SGDefs.W + x
	var lat := absf(y + 0.5 - SGDefs.H * 0.5) / (SGDefs.H * 0.5)
	return SGDefs.terrain_of(heights[i], moist[i], lat, forest[i] != 0)


## Setzt je ein Volk jeder Art an einen passenden Ort, dazu zwei weitere Landvölker (die Welt ist groß)
func populate() -> void:
	var order := [SGDefs.K_MODERN, SGDefs.K_STEAM, SGDefs.K_WATER, SGDefs.K_STONE, SGDefs.K_GROVE]
	var extra := [SGDefs.K_MODERN, SGDefs.K_STEAM, SGDefs.K_STONE, SGDefs.K_GROVE]
	for i in START_EXTRA:
		order.append(extra.pop_at(rng.randi() % extra.size()))
	for k: int in order:
		var c := find_home(k, 900)
		if c.x >= 0:
			place_faction(k, c)


## Bester Ort für eine neue Hauptstadt einer Art (weit weg von anderen Städten)
func find_home(kind: int, samples: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_s := -1e9
	for n in samples:
		var x := rng.randi_range(8, SGDefs.W - 9)
		var y := rng.randi_range(8, SGDefs.H - 9)
		var hs := home_score(kind, x, y)
		if hs <= 0:
			continue
		var near := 1e9
		for c: City in cities.values():
			near = minf(near, Vector2(x - c.x, y - c.y).length())
		if near < 30.0:
			continue
		var s := hs * 3.0 + yield_sum(kind, x, y, 4) * 0.12 + minf(near, 90.0) * 0.4
		if kind == SGDefs.K_WATER:
			s += _water_depth_bonus(x, y)
		if s > best_s:
			best_s = s
			best = Vector2i(x, y)
	return best


func _water_depth_bonus(x: int, y: int) -> float:
	# Unterwasserstädte lieber nahe einer Küste (Kontakt zu anderen Völkern), aber nicht im Flachwasser direkt davor
	var land := 0
	for dy in range(-8, 9, 2):
		for dx in range(-8, 9, 2):
			if not SGDefs.is_water(t_at(x + dx, y + dy)):
				land += 1
	return clampf(float(land), 0.0, 12.0) * 1.2 - (6.0 if land > 30 else 0.0)


func t_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= SGDefs.W or y >= SGDefs.H:
		return SGDefs.T_DEEP
	return terrain[y * SGDefs.W + x]


func home_score(kind: int, x: int, y: int) -> int:
	return int(SGDefs.HOME[kind][t_at(x, y)])


func yield_sum(kind: int, x: int, y: int, r: int) -> float:
	var s := 0.0
	var tbl: Array = SGDefs.YIELD[kind]
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r:
				s += float(tbl[t_at(x + dx, y + dy)])
	return s


# --- Völker und Städte ---------------------------------------------------------------------------

func alive_factions() -> Array[Faction]:
	var out: Array[Faction] = []
	for f in factions:
		if f.alive:
			out.append(f)
	return out


func faction(id: int) -> Faction:
	if id < 0 or id >= factions.size():
		return null
	return factions[id]


func can_place_faction(kind: int, c: Vector2i) -> String:
	if alive_factions().size() >= SGDefs.MAX_FACTIONS:
		return "Höchstens %d Völker" % SGDefs.MAX_FACTIONS
	if factions.size() >= 31:
		return "Keine weiteren Völker möglich"
	if home_score(kind, c.x, c.y) <= 0:
		return "Ungeeignetes Gelände für " + SGDefs.KIND_NAMES[kind]
	if nearest_city(Vector2(c.x + 0.5, c.y + 0.5), 6.0) != null:
		return "Zu nah an einer Stadt"
	return ""


func place_faction(kind: int, c: Vector2i) -> Faction:
	if can_place_faction(kind, c) != "":
		return null
	var f := Faction.new()
	f.id = factions.size()
	f.kind = kind
	var same := 0
	for o in factions:
		if o.alive and o.kind == kind:
			same += 1
	var cols: Array = SGDefs.KIND_COLORS[kind]
	f.color = cols[same % cols.size()]
	f.founded = time
	f.gold = 60.0
	factions.append(f)
	var city := _new_city(f, c, 160.0)
	var names: Array = SGDefs.FACTION_NAMES[kind]
	f.name = str(names[rng.randi() % names.size()]) % city.name
	city.capital = true
	if kind == SGDefs.K_WATER:
		city.has_port = true
		city.port = c
	say("erscheint", {"a": f.name}, city.center(), f.color)
	sfx.append(["sg_place", city.center()])
	return f


func can_found_city(c: Vector2i) -> Array:
	var p := Vector2(c.x + 0.5, c.y + 0.5)
	if nearest_city(p, 5.0) != null:
		return [null, "Zu nah an einer Stadt"]
	var best: City = null
	var bd := 1e9
	for city: City in cities.values():
		var d := city.center().distance_to(p)
		if d < bd and d <= 40.0:
			bd = d
			best = city
	if best == null:
		return [null, "Kein Volk in der Nähe"]
	var f := factions[best.fac]
	if f.n_cities >= SGDefs.MAX_CITIES:
		return [null, "%s hat schon %d Städte" % [f.name, SGDefs.MAX_CITIES]]
	if home_score(f.kind, c.x, c.y) <= 0:
		return [null, "Ungeeignetes Gelände für " + f.name]
	return [f, ""]


func found_city_at(c: Vector2i) -> City:
	var r := can_found_city(c)
	var f: Faction = r[0]
	if f == null:
		return null
	var city := _new_city(f, c, 80.0)
	say("gruendung", {"a": f.name, "c": city.name}, city.center(), f.color)
	sfx.append(["sg_city", city.center()])
	return city


func _new_city(f: Faction, c: Vector2i, pop: float) -> City:
	var city := City.new()
	city.id = next_city
	next_city += 1
	city.fac = f.id
	city.x = c.x
	city.y = c.y
	city.pop = pop
	city.water = SGDefs.is_water(t_at(c.x, c.y))
	city.name = _city_name(f.kind)
	city.founded = time
	city.look = rng.randi()
	city.cap = 300.0 + yield_sum(f.kind, c.x, c.y, 5) * 14.0
	city.level = _level_of(pop)
	city.hp = city.max_hp()
	if city.water:
		city.has_port = true
		city.port = c
	cities[city.id] = city
	f.n_cities += 1
	stats["staedte"] = int(stats["staedte"]) + 1
	territory_dirty = true
	return city


func _city_name(kind: int) -> String:
	var a: Array = SGDefs.NAME_A[kind]
	var b: Array = SGDefs.NAME_B[kind]
	for n in 40:
		var s := "%s%s" % [a[rng.randi() % a.size()], b[rng.randi() % b.size()]]
		if not _names.has(s):
			_names[s] = true
			return s
	var s2 := "%s%s %d" % [a[0], b[0], next_city]
	_names[s2] = true
	return s2


static func _level_of(pop: float) -> int:
	if pop < 400.0:
		return 1
	if pop < 1500.0:
		return 2
	if pop < 4000.0:
		return 3
	return 4


func nearest_city(p: Vector2, maxd: float, fac := -1) -> City:
	var best: City = null
	var bd := maxd
	for c: City in cities.values():
		if fac >= 0 and c.fac != fac:
			continue
		var d := c.center().distance_to(p)
		if d <= bd:
			bd = d
			best = c
	return best


func cities_of(fac: int) -> Array[City]:
	var out: Array[City] = []
	for c: City in cities.values():
		if c.fac == fac:
			out.append(c)
	return out


## Stadt verschwindet. why: Meldungsart aus SGDefs.EV ({c} Stadt, {a} Verursacher), leer = keine Meldung
func destroy_city(c: City, why: String, by := "") -> void:
	if not cities.has(c.id):
		return
	cities.erase(c.id)
	var f := factions[c.fac]
	f.n_cities -= 1
	for r: Route in routes.values().duplicate():
		if r.a == c.id or r.b == c.id:
			remove_route(r)
	for u in units:
		if u.goal == c.id:
			u.goal = -1
		if u.home == c.id:
			u.home = -1
	_boom(c.center(), 2.2, 0)
	_boom(c.center(), 3.0, 8)
	_boom(c.center(), 1.6, 9)
	if why != "":
		say(why, {"c": c.name, "a": by}, c.center(), Color8(255, 140, 110))
	territory_dirty = true
	if f.n_cities <= 0:
		_faction_dies(f)


func _faction_dies(f: Faction) -> void:
	if not f.alive:
		return
	f.alive = false
	for u in units:
		if u.fac == f.id:
			u.alive = false
	for o in factions:
		if o.alive:
			_set_war(f.id, o.id, false)
	say("untergang", {"a": f.name}, Vector2(-1, -1), Color8(255, 120, 110))
	sfx.append(["sg_fall", Vector2(-1, -1)])


## Volk an einem Feld: Gebietsbesitzer, sonst nächste Stadt (bis 10 Felder)
func faction_at(c: Vector2i) -> Faction:
	var o := owner_at(c.x, c.y)
	if o != NONE and o < factions.size() and factions[o].alive:
		return factions[o]
	var city := nearest_city(Vector2(c.x + 0.5, c.y + 0.5), 10.0)
	return factions[city.fac] if city != null else null


func owner_at(x: int, y: int) -> int:
	var cx := clampi(x / COARSE, 0, CW - 1)
	var cy := clampi(y / COARSE, 0, CH - 1)
	return owner[cy * CW + cx]


# --- Beziehungen ---------------------------------------------------------------------------------

func rel(a: int, b: int) -> Dictionary:
	var key := mini(a, b) * 32 + maxi(a, b)
	if not relations.has(key):
		relations[key] = {"mood": 0.0, "war": false, "war_t": 0.0, "truce": 0.0}
	return relations[key]


func at_war(a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0 or a >= 32 or b >= 32:
		return false
	return war_bits[a * 32 + b] != 0


func _set_war(a: int, b: int, on: bool) -> void:
	if a < 32 and b < 32:
		war_bits[a * 32 + b] = 1 if on else 0
		war_bits[b * 32 + a] = 1 if on else 0
	var r := rel(a, b)
	r["war"] = on
	r["war_t"] = 0.0


func declare_war(a: int, b: int, forced := false) -> bool:
	if a == b or at_war(a, b):
		return false
	var fa := faction(a)
	var fb := faction(b)
	if fa == null or fb == null or not fa.alive or not fb.alive:
		return false
	_set_war(a, b, true)
	var r := rel(a, b)
	r["mood"] = -100.0
	r["truce"] = 0.0
	for rt: Route in routes.values().duplicate():
		var ca: City = cities.get(rt.a)
		var cb: City = cities.get(rt.b)
		if ca != null and cb != null and ((ca.fac == a and cb.fac == b) or (ca.fac == b and cb.fac == a)):
			remove_route(rt)
	stats["kriege"] = int(stats["kriege"]) + 1
	if forced:
		say("krieg_gott", {"a": fa.name, "b": fb.name}, Vector2(-1, -1), Color8(255, 110, 90))
	else:
		say("krieg", {"a": fa.name, "b": fb.name}, Vector2(-1, -1), Color8(255, 110, 90))
	sfx.append(["sg_war", Vector2(-1, -1)])
	return true


func make_peace(a: int, b: int, forced := false) -> bool:
	var fa := faction(a)
	var fb := faction(b)
	if fa == null or fb == null or a == b:
		return false
	var r := rel(a, b)
	var was := at_war(a, b)
	_set_war(a, b, false)
	r["mood"] = 50.0 if forced else 10.0
	r["truce"] = 150.0 if forced else 60.0
	for u in units:
		if (u.fac == a or u.fac == b) and u.goal >= 0:
			var g: City = cities.get(u.goal)
			if g != null and (g.fac == a or g.fac == b) and g.fac != u.fac:
				u.goal = -1
				u.target = null
				_send_home(u)
	if was or forced:
		if forced:
			say("frieden_gott", {"a": fa.name, "b": fb.name}, Vector2(-1, -1), Color8(150, 230, 160))
		else:
			say("frieden", {"a": fa.name, "b": fb.name}, Vector2(-1, -1), Color8(150, 230, 160))
		sfx.append(["sg_peace", Vector2(-1, -1)])
	return was


func enemies_of(fac: int) -> Array[int]:
	var out: Array[int] = []
	for f in factions:
		if f.alive and at_war(fac, f.id):
			out.append(f.id)
	return out


# --- Takt ----------------------------------------------------------------------------------------

func step(dt: float) -> void:
	time += dt
	_move_acc += dt
	var n := 0
	while _move_acc >= SUB_DT and n < 12:
		_move_acc -= SUB_DT
		var t0 := Time.get_ticks_usec()
		_sub_tick()
		_prof("bewegung", t0)
		n += 1
	if _move_acc > SUB_DT:
		_move_acc = SUB_DT * 0.999
	_econ_acc += dt
	if _econ_acc >= ECON_DT:
		_econ_acc -= ECON_DT
		var t1 := Time.get_ticks_usec()
		_econ_tick(ECON_DT)
		_prof("wirtschaft", t1)
	_ai_acc += dt
	# Die Völker reihum versetzt, damit nicht alle Wegsuchen in einem Takt liegen
	var nf := factions.size()
	if nf > 0:
		# je Volk zwei Durchgänge (Kriegsplanung, Bauen), alle reihum über AI_DT verteilt
		var per := AI_DT / float(nf * 2)
		while _ai_acc >= per:
			_ai_acc -= per
			var f := factions[(_ai_turn / 2) % nf]
			var part := _ai_turn % 2
			_ai_turn += 1
			if f.alive:
				var t2 := Time.get_ticks_usec()
				_ai_faction(f, part)
				_prof("volk", t2)
			if _ai_turn % (nf * 2) == 0:
				var t3 := Time.get_ticks_usec()
				_diplomacy(AI_DT)
				_prof("diplomatie", t3)
	var t4 := Time.get_ticks_usec()
	_territory_step()
	_prof("gebiete", t4)
	shake = maxf(0.0, shake - dt * 2.5)
	flash = maxf(0.0, flash - dt * 1.8)


func _prof(key: String, t0: int) -> void:
	var d := Time.get_ticks_usec() - t0
	if d > int(prof.get(key, 0)):
		prof[key] = d
	if d > 2500:
		prof_slow[key] = int(prof_slow.get(key, 0)) + 1


func year() -> int:
	return int(time / YEAR_SECONDS)


## Ein Unterschritt (90 je Spielsekunde): je ein Drittel der Einheiten und Fahrzeuge macht seinen
## 30-Hz-Schritt, dazu Suchraster, Stadtabwehr, Wege und Aufräumen reihum – so ist jeder Takt etwa
## gleich teuer statt jeder dritte dreimal so teuer.
func _sub_tick() -> void:
	_tick += 1
	var phase := _tick % 3
	var t0 := Time.get_ticks_usec()
	match _tick % 9:
		0:
			_build_grid()
			_prof("raster", t0)
		3:
			_city_defense(MOVE_DT * 3.0)
			_prof("abwehr", t0)
		6:
			nav.pump()
			_collect_paths()
			_prof("wege", t0)
	if _tick % 45 == 22:
		_cleanup()
	var t1 := Time.get_ticks_usec()
	for u in units:
		if u.alive and u.id % 3 == phase:
			_unit_step(u, MOVE_DT)
			u.upd_t = time
	_prof("einheiten", t1)
	for i in range(phase, vehicles.size(), 3):
		_vehicle_step(vehicles[i], MOVE_DT)
		vehicles[i].upd_t = time
	var t2 := Time.get_ticks_usec()
	_fx_step(SUB_DT)
	_disaster_step(SUB_DT)
	_prof("effekte", t2)


## Anteil zwischen letztem und nächstem Schritt einer Einheit (für weiche Darstellung)
func alpha_of(upd_t: float) -> float:
	return clampf((time - upd_t) / MOVE_DT, 0.0, 1.0)


func _cleanup() -> void:
	var keep: Array[Unit] = []
	for u in units:
		if u.alive:
			keep.append(u)
		else:
			u.target = null
	units = keep
	for f in factions:
		f.n_units = 0
	for u in units:
		factions[u.fac].n_units += 1


# --- Wirtschaft ----------------------------------------------------------------------------------

func _econ_tick(dt: float) -> void:
	for f in factions:
		f.pop = 0.0
		f.n_cities = 0
	for c: City in cities.values():
		var f := factions[c.fac]
		var g := 0.022
		var cap := c.cap
		if f.bless_t > 0.0:
			g *= 2.6
			cap *= 1.35
		if f.curse_t > 0.0:
			c.pop -= c.pop * 0.03 * dt
		else:
			c.pop += (c.pop * g * (1.0 - c.pop / cap) + 0.8) * dt
		if c.attacked_t > 0.0:
			c.attacked_t -= dt
		else:
			c.hp = minf(c.max_hp(), c.hp + c.max_hp() * 0.04 * dt)
		c.pop = clampf(c.pop, 5.0, cap * 1.5)
		var lv := _level_of(c.pop)
		if lv != c.level:
			if lv > c.level:
				c.hp += (lv - c.level) * 45.0
			c.level = lv
			territory_dirty = true
		if c.capital and not c.wonder and c.level >= 3:
			c.wonder = true
			say("wunder", {"a": f.name, "s": SGDefs.WONDER_NAMES[f.kind], "c": c.name}, c.center(), f.color)
			sfx.append(["sg_tech", c.center()])
		f.pop += c.pop
		f.n_cities += 1
	for f in factions:
		if not f.alive:
			continue
		if f.n_cities <= 0:
			_faction_dies(f)
			continue
		f.bless_t = maxf(0.0, f.bless_t - dt)
		f.curse_t = maxf(0.0, f.curse_t - dt)
		var inc := f.pop * 0.0013 + 0.3
		if f.curse_t > 0.0:
			inc *= 0.4
		f.gold = minf(f.gold + inc * dt, 5000.0)
		var res := pow(f.pop, 0.62) * 0.04
		if f.bless_t > 0.0:
			res *= 2.5
		if f.curse_t > 0.0:
			res = 0.0
		f.research += res * dt
		while f.stage < SGDefs.STAGES - 1 and f.research >= SGDefs.STAGE_COST[f.stage + 1]:
			f.stage += 1
			say("zeitalter", {"a": f.name, "s": SGDefs.STAGE_NAMES[f.kind][f.stage]}, _capital_pos(f), f.color)
			sfx.append(["sg_tech", _capital_pos(f)])
		if not enemies_of(f.id).is_empty():
			_recruit(f)
	# Fahrzeuge auf Routen
	for r: Route in routes.values():
		r.spawn_t -= dt
		var lim := 2 if r.length > 30.0 else 1
		if r.spawn_t <= 0.0 and r.vehicles < lim and vehicles.size() < MAX_VEHICLES:
			r.spawn_t = rng.randf_range(7.0, 13.0)
			_spawn_vehicle(r)


func _capital_pos(f: Faction) -> Vector2:
	var best: City = null
	for c: City in cities.values():
		if c.fac == f.id and (best == null or c.pop > best.pop):
			best = c
	return best.center() if best != null else Vector2(-1, -1)


func biggest_city(fac: int) -> City:
	var best: City = null
	for c: City in cities.values():
		if c.fac == fac and (best == null or c.pop > best.pop):
			best = c
	return best


# --- Ausbreitung und Bau (je Volk alle AI_DT Sekunden) -------------------------------------------

func _ai_faction(f: Faction, part: int) -> void:
	var own := cities_of(f.id)
	if own.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	if part == 0:
		_plan_war(f, own)
		_prof("v_krieg", t0)
		return
	# Höchstens eine größere Bauentscheidung je Durchgang
	t0 = Time.get_ticks_usec()
	var done := _expand(f, own)
	_prof("v_ausbreiten", t0)
	if done:
		return
	t0 = Time.get_ticks_usec()
	done = _build_rail(f, own)
	_prof("v_bahn", t0)
	if done:
		return
	t0 = Time.get_ticks_usec()
	done = _build_port_and_sea(f, own)
	_prof("v_see", t0)
	if done:
		return
	t0 = Time.get_ticks_usec()
	_build_air(f, own)
	_prof("v_luft", t0)


func _expand(f: Faction, own: Array[City]) -> bool:
	if own.size() >= SGDefs.MAX_CITIES or f.gold < 30.0 or f.curse_t > 0.0:
		return false
	var src: City = null
	for c in own:
		if c.pop > 420.0 and (src == null or c.pop > src.pop):
			src = c
	if src == null or rng.randf() > 0.55:
		return false
	var cand: Array = []
	for n in 28:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(7.0, 16.0)
		var x := int(src.x + cos(ang) * dist)
		var y := int(src.y + sin(ang) * dist)
		if x < 3 or y < 3 or x >= SGDefs.W - 3 or y >= SGDefs.H - 3:
			continue
		var hs := home_score(f.kind, x, y)
		if hs <= 0:
			continue
		if nearest_city(Vector2(x + 0.5, y + 0.5), 6.5) != null:
			continue
		var o := owner_at(x, y)
		if o != NONE and o != f.id:
			continue
		cand.append([hs * 10.0 + yield_sum(f.kind, x, y, 3) * 0.6 - dist * 0.8, Vector2i(x, y)])
	cand.sort_custom(func(p, q): return float(p[0]) > float(q[0]))
	var grid := SGNav.N_SEA if f.kind == SGDefs.K_WATER else SGNav.land_grid(f.kind)
	for e: Array in cand.slice(0, 3):
		var c: Vector2i = e[1]
		var ok := src.has_port and f.kind != SGDefs.K_WATER
		if not ok:
			ok = nav.connected(grid, _city_cell(src, grid), c)
		if ok:
			src.pop -= 50.0
			f.gold -= 30.0
			var nc := _new_city(f, c, 70.0)
			if f.kind == SGDefs.K_WATER:
				nc.has_port = true
			say("gruendung", {"a": f.name, "c": nc.name}, nc.center(), f.color)
			return true
	return false


## Feld einer Stadt im gegebenen Raster (Hafen für See, sonst die Stadt selbst oder ein Nachbarfeld)
func _city_cell(c: City, grid: int) -> Vector2i:
	if grid == SGNav.N_SEA:
		if c.has_port:
			return c.port
		return nav.nearest_passable(grid, c.cell(), 4)
	return nav.nearest_passable(grid, c.cell(), 2)


func _index_routes() -> void:
	_rcount.clear()
	_rlink.clear()
	for r: Route in routes.values():
		for cid: int in [r.a, r.b]:
			var k := cid * 4 + r.kind
			_rcount[k] = int(_rcount.get(k, 0)) + 1
		_rlink[_pair_key(r.a, r.b, r.kind)] = true
	_rindex_n = routes.size()
	_rindex_next = next_route


static func _pair_key(a: int, b: int, kind: int) -> int:
	return (mini(a, b) * 100000 + maxi(a, b)) * 4 + kind


func _routes_of(c: City, kind: int) -> int:
	if _rindex_n != routes.size() or _rindex_next != next_route:
		_index_routes()
	return int(_rcount.get(c.id * 4 + kind, 0))


func _linked(a: City, b: City, kind: int) -> bool:
	if _rindex_n != routes.size() or _rindex_next != next_route:
		_index_routes()
	return _rlink.has(_pair_key(a.id, b.id, kind))


func _friendly(a: int, b: int) -> bool:
	if a == b:
		return true
	if at_war(a, b):
		return false
	return float(rel(a, b)["mood"]) > 15.0


func _build_rail(f: Faction, own: Array[City]) -> bool:
	var st := SGDefs.RAIL_STAGE[f.kind]
	if st < 0 or f.stage < st or f.gold < SGDefs.ROUTE_COST[SGDefs.R_RAIL]:
		return false
	var grid := SGNav.land_grid(f.kind)
	# Erst Städte ohne Anschluss, dann Handel mit befreundeten Nachbarn
	for c in own:
		if c.water or _routes_of(c, SGDefs.R_RAIL) > 0:
			continue
		var best: City = null
		var bd := 28.0
		for o in own:
			if o == c or o.water:
				continue
			var d := o.center().distance_to(c.center())
			if d < bd:
				bd = d
				best = o
		if best != null and _try_route(f, SGDefs.R_RAIL, c, best, grid):
			return true
	if rng.randf() < 0.3:
		for c in own:
			if c.water or _routes_of(c, SGDefs.R_RAIL) >= 3:
				continue
			for o: City in cities.values():
				if o.fac == f.id or o.water or not _friendly(f.id, o.fac):
					continue
				var of := factions[o.fac]
				var ost := SGDefs.RAIL_STAGE[of.kind]
				if ost < 0 or of.stage < ost:
					continue
				if o.center().distance_to(c.center()) < 24.0 and not _linked(c, o, SGDefs.R_RAIL):
					var g2 := grid if SGNav.land_grid(of.kind) == grid else SGNav.N_LAND
					if _try_route(f, SGDefs.R_RAIL, c, o, g2):
						say("handel_bahn", {"a": f.name, "b": of.name}, c.center(), f.color)
						return true
	return false


## Wasserfeld, von dem aus Schiffe eine Stadt angreifen können (bis 4 Felder)
func _shore_cell(c: City) -> Vector2i:
	if c.water:
		return c.cell()
	return nav.nearest_passable(SGNav.N_SEA, c.cell(), 4)


func _coastal_cell(c: City) -> Vector2i:
	if c.water:
		return c.cell()
	return nav.nearest_passable(SGNav.N_SEA, c.cell(), 3)


func _build_port_and_sea(f: Faction, own: Array[City]) -> bool:
	var st := SGDefs.PORT_STAGE[f.kind]
	if f.stage < st:
		return false
	for c in own:
		if not c.has_port and not c.water:
			var p := _coastal_cell(c)
			if p.x >= 0 and f.gold >= 20.0:
				c.has_port = true
				c.port = p
				f.gold -= 20.0
				say("bau", {"c": c.name, "s": SGDefs.PORT_NAMES[f.kind]}, c.center(), f.color)
				return true
	if f.gold < SGDefs.ROUTE_COST[SGDefs.R_SEA]:
		return false
	for c in own:
		if not c.has_port or _routes_of(c, SGDefs.R_SEA) >= 2:
			continue
		var best: City = null
		var bd := 95.0
		for o: City in cities.values():
			if o == c or not o.has_port or not _friendly(f.id, o.fac):
				continue
			if _linked(c, o, SGDefs.R_SEA) or _routes_of(o, SGDefs.R_SEA) >= 3:
				continue
			var d := o.center().distance_to(c.center())
			if d < bd and d > 6.0:
				bd = d
				best = o
		if best != null and _try_route(f, SGDefs.R_SEA, c, best, SGNav.N_SEA):
			if best.fac != f.id:
				say("handel_see", {"a": f.name, "b": factions[best.fac].name}, c.center(), f.color)
			return true
	return false


func _build_air(f: Faction, own: Array[City]) -> bool:
	var st := SGDefs.AIR_STAGE[f.kind]
	if st < 0 or f.stage < st:
		return false
	for c in own:
		if not c.has_air and c.level >= 2 and f.gold >= 30.0:
			c.has_air = true
			f.gold -= 30.0
			say("bau", {"c": c.name, "s": SGDefs.AIR_NAMES[f.kind]}, c.center(), f.color)
			return true
	if f.gold < SGDefs.ROUTE_COST[SGDefs.R_AIR]:
		return false
	for c in own:
		if not c.has_air or _routes_of(c, SGDefs.R_AIR) >= 2:
			continue
		var best: City = null
		var bd := 120.0
		for o: City in cities.values():
			if o == c or not o.has_air or not _friendly(f.id, o.fac):
				continue
			if _linked(c, o, SGDefs.R_AIR) or _routes_of(o, SGDefs.R_AIR) >= 3:
				continue
			var d := o.center().distance_to(c.center())
			if d < bd and d > 12.0:
				bd = d
				best = o
		if best != null:
			_make_route(f, SGDefs.R_AIR, c, best, _arc(c.center(), best.center()))
			if best.fac != f.id:
				say("handel_luft", {"a": f.name, "b": factions[best.fac].name}, c.center(), f.color)
			return true
	return false


static func _arc(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := (b - a).normalized().orthogonal()
	var bend := a.distance_to(b) * 0.12
	for i in 13:
		var t := i / 12.0
		out.append(a.lerp(b, t) + n * sin(t * PI) * bend)
	return out


func _try_route(f: Faction, kind: int, a: City, b: City, grid: int) -> bool:
	var ca := _city_cell(a, grid)
	var cb := _city_cell(b, grid)
	if ca.x < 0 or cb.x < 0 or not nav.connected(grid, ca, cb):
		return false
	var pv = nav.request(grid, ca, cb, false)
	if pv == null:
		return false          # wird im Hintergrund gesucht – nächster Durchgang
	var p: PackedVector2Array = pv
	if not SGNav.reaches(p, cb):
		return false
	var limit := 70.0 if kind == SGDefs.R_RAIL else 200.0
	if p.size() > limit:
		return false
	var pts := PackedVector2Array()
	if kind == SGDefs.R_RAIL:
		pts.append(a.center())
	for q in _simplify(p):
		pts.append(q)
	if kind == SGDefs.R_RAIL:
		pts.append(b.center())
	_make_route(f, kind, a, b, pts)
	return true


## Gerade Stücke zusammenfassen (Richtung bleibt gleich)
static func _simplify(p: PackedVector2Array) -> PackedVector2Array:
	if p.size() < 3:
		return p
	var out := PackedVector2Array([p[0]])
	for i in range(1, p.size() - 1):
		var d1 := p[i] - p[i - 1]
		var d2 := p[i + 1] - p[i]
		if not d1.is_equal_approx(d2):
			out.append(p[i])
	out.append(p[p.size() - 1])
	return out


func _make_route(f: Faction, kind: int, a: City, b: City, pts: PackedVector2Array) -> Route:
	var r := Route.new()
	r.id = next_route
	next_route += 1
	r.kind = kind
	r.a = a.id
	r.b = b.id
	r.pts = pts
	r.build_cum()
	r.spawn_t = rng.randf_range(0.5, 3.0)
	routes[r.id] = r
	f.gold -= SGDefs.ROUTE_COST[kind]
	if b.fac == f.id:
		add_event("%s: %s %s – %s" % [f.name, _route_word(f.kind, kind), a.name, b.name], a.center(), f.color, true)
	return r


static func _route_word(kind: int, rkind: int) -> String:
	match rkind:
		SGDefs.R_RAIL:
			return SGDefs.RAIL_NAMES[kind]
		SGDefs.R_SEA:
			return "Seeweg"
	return "Fluglinie"


func remove_route(r: Route) -> void:
	routes.erase(r.id)
	var keep: Array[Vehicle] = []
	for v in vehicles:
		if v.route != r.id:
			keep.append(v)
	vehicles = keep
	for u in units:
		if u.rail == r.id:
			u.rail = -1


func _spawn_vehicle(r: Route) -> void:
	var ca: City = cities.get(r.a)
	var cb: City = cities.get(r.b)
	if ca == null or cb == null:
		return
	var from_a := rng.randf() < 0.5
	var c := ca if from_a else cb
	var f := factions[c.fac]
	var vk := f.kind
	var vdef: Array = SGDefs.VEHICLES[vk][r.kind]
	if str(vdef[0]) == "":
		vk = factions[(cb if from_a else ca).fac].kind
		vdef = SGDefs.VEHICLES[vk][r.kind]
		if str(vdef[0]) == "":
			return
	var v := Vehicle.new()
	v.route = r.id
	v.dir = 1 if from_a else -1
	v.s = 0.0 if from_a else r.length
	v.speed = float(vdef[1]) * rng.randf_range(0.9, 1.1)
	v.kind = vk
	v.rkind = r.kind
	v.fac = c.fac
	var at := r.at(v.s)
	v.pos = at[0]
	v.prev = v.pos
	v.heading = at[1] * v.dir
	vehicles.append(v)
	r.vehicles += 1


func _vehicle_step(v: Vehicle, dt: float) -> void:
	var r: Route = routes.get(v.route)
	if r == null:
		return
	v.prev = v.pos
	v.s += v.speed * dt * v.dir
	var arrived := false
	if v.s >= r.length:
		v.s = r.length
		arrived = true
	elif v.s <= 0.0:
		v.s = 0.0
		arrived = true
	var at := r.at(v.s)
	v.pos = at[0]
	var hd: Vector2 = at[1]
	v.heading = hd * v.dir
	if arrived:
		var ca: City = cities.get(r.a)
		var cb: City = cities.get(r.b)
		if ca != null and cb != null:
			var gain := 4.0 + r.length * 0.18
			factions[ca.fac].gold += gain
			if cb.fac != ca.fac:
				factions[cb.fac].gold += gain
				var rr := rel(ca.fac, cb.fac)
				rr["mood"] = minf(100.0, float(rr["mood"]) + 0.8)
		v.dir = -v.dir


# --- Diplomatie ----------------------------------------------------------------------------------

func _diplomacy(dt: float) -> void:
	var alive := alive_factions()
	_by_fac.clear()
	for c: City in cities.values():
		if _by_fac.has(c.fac):
			_by_fac[c.fac].append(c.center())
		else:
			_by_fac[c.fac] = [c.center()]
	for i in alive.size():
		for j in range(i + 1, alive.size()):
			var a := alive[i]
			var b := alive[j]
			var r := rel(a.id, b.id)
			r["truce"] = maxf(0.0, float(r["truce"]) - dt)
			var contact := _contact(a.id, b.id)
			if bool(r["war"]):
				r["war_t"] = float(r["war_t"]) + dt
				var wt := float(r["war_t"])
				if wt > 200.0 and rng.randf() < 0.03 + (0.06 if not contact else 0.0):
					make_peace(a.id, b.id)
				continue
			var mood := float(r["mood"])
			if contact:
				var aggr := (SGDefs.AGGRESSION[a.kind] + SGDefs.AGGRESSION[b.kind]) * 0.5
				mood -= aggr * 2.2 * dt * rng.randf_range(0.4, 1.6)
				mood += _trade_links(a.id, b.id) * 0.25 * dt
			elif a.n_cities >= 5 and b.n_cities >= 5:
				# Große Reiche werden auch über das Meer hinweg Rivalen
				mood -= (SGDefs.AGGRESSION[a.kind] + SGDefs.AGGRESSION[b.kind]) * 0.35 * dt * rng.randf_range(0.0, 1.5)
			else:
				mood += (0.0 - mood) * 0.02 * dt
			mood = clampf(mood, -100.0, 100.0)
			r["mood"] = mood
			if float(r["truce"]) <= 0.0 and mood < -55.0 and rng.randf() < 0.12:
				var att := a if SGDefs.AGGRESSION[a.kind] >= SGDefs.AGGRESSION[b.kind] else b
				var dfd := b if att == a else a
				# Wer schon Krieg führt, fängt keinen zweiten an – außer bei tiefem Hass
				if enemies_of(att.id).is_empty() or mood < -92.0:
					declare_war(att.id, dfd.id)


func _contact(a: int, b: int) -> bool:
	var la: Array = _by_fac.get(a, [])
	var lb: Array = _by_fac.get(b, [])
	for p: Vector2 in la:
		for q: Vector2 in lb:
			if p.distance_squared_to(q) < CONTACT * CONTACT:
				return true
	return false


func _trade_links(a: int, b: int) -> int:
	var n := 0
	for r: Route in routes.values():
		var ca: City = cities.get(r.a)
		var cb: City = cities.get(r.b)
		if ca != null and cb != null and ((ca.fac == a and cb.fac == b) or (ca.fac == b and cb.fac == a)):
			n += 1
	return n


# --- Krieg ---------------------------------------------------------------------------------------

func _plan_war(f: Faction, own: Array[City]) -> void:
	var foes := enemies_of(f.id)
	f.target_city = -1
	f.front_city = -1
	f.sea_target = -1
	if foes.is_empty():
		return
	var best_d := 1e9
	for c in own:
		for e: City in cities.values():
			if not foes.has(e.fac):
				continue
			var d := c.center().distance_squared_to(e.center())
			if d < best_d:
				best_d = d
				f.target_city = e.id
				f.front_city = c.id
	if f.target_city < 0:
		return
	var tgt: City = cities[f.target_city]
	var front: City = cities[f.front_city]
	f.reach_land = false
	if f.kind != SGDefs.K_WATER and not tgt.water:
		var grid := SGNav.land_grid(f.kind)
		var a := _city_cell(front, grid)
		var b := _city_cell(tgt, grid)
		f.reach_land = a.x >= 0 and b.x >= 0 and nav.connected(grid, a, b)
	# Ziel für Schiffe: die nächste feindliche Stadt in Reichweite vom Wasser (bis 4 Felder, so weit reicht ein Kraken)
	var sd := 1e9
	var src := front.center()
	for e: City in cities.values():
		if foes.has(e.fac) and (e.water or _shore_cell(e).x >= 0):
			var d := src.distance_squared_to(e.center())
			if d < sd:
				sd = d
				f.sea_target = e.id
	# Ruhende Einheiten schicken
	for u in units:
		if u.alive and u.fac == f.id and u.req == "" and (u.goal < 0 or not cities.has(u.goal) or cities[u.goal].fac == f.id):
			_assign_goal(u, f)


## Für Tests und Messungen: Zustand aller Einheiten zählen
func unit_states() -> Dictionary:
	var d := {"ruht": 0, "unterwegs": 0, "kampf": 0, "belagert": 0, "wartet": 0, "ohne_weg": 0}
	for u in units:
		if not u.alive:
			continue
		var g: City = cities.get(u.goal)
		if u.target != null and u.target.alive:
			d["kampf"] += 1
		elif g == null:
			d["ruht"] += 1
		elif u.pos.distance_to(g.center()) <= SGDefs.u_range(u.type) + 0.8:
			d["belagert"] += 1
		elif u.req != "":
			d["wartet"] += 1
		elif u.domain != SGDefs.D_AIR and u.rail < 0 and u.pi >= u.path.size():
			d["ohne_weg"] += 1
		else:
			d["unterwegs"] += 1
	return d


func _assign_goal(u: Unit, f: Faction) -> void:
	var g := f.target_city
	if u.domain == SGDefs.D_SEA or u.domain == SGDefs.D_SUB:
		g = f.sea_target
	elif u.domain == SGDefs.D_LAND and not f.reach_land and not u.is_rail:
		g = -1
	if g < 0 or not cities.has(g):
		return
	u.goal = g
	u.target = null
	_path_to_goal(u)


func _send_home(u: Unit) -> void:
	var home: City = cities.get(u.home)
	if home == null or home.fac != u.fac:
		home = nearest_city(u.pos, 1e9, u.fac)
	u.path = PackedVector2Array()
	u.pi = 0
	if home == null:
		return
	u.home = home.id
	if u.domain == SGDefs.D_AIR:
		u.path = PackedVector2Array([home.center()])
		return
	var grid := _unit_grid(u)
	var goal := _city_cell(home, grid)
	var start := _start_cell(u, grid)
	if goal.x >= 0 and start.x >= 0:
		_ask_path(u, grid, start, goal)


## Wartende Einheiten bekommen ihren Weg, sobald er im Hintergrund gefunden ist
func _collect_paths() -> void:
	if _waiting.is_empty():
		return
	var still: Array[Unit] = []
	var retry: Array[Unit] = []
	for u in _waiting:
		if not u.alive or u.req == "":
			continue
		if nav.cache.has(u.req):
			u.path = nav.cache[u.req]
			u.pi = 0
			u.path_ver = nav.version
			u.req = ""
		elif u.req_ver != nav.version:
			retry.append(u)
		else:
			still.append(u)
	_waiting = still
	for u in retry:
		u.req = ""
		if u.goal >= 0:
			_path_to_goal(u)
		else:
			_send_home(u)


func _ask_path(u: Unit, grid: int, start: Vector2i, goal: Vector2i) -> void:
	var p = nav.request(grid, start, goal, true)
	if p != null:
		u.path = p
		u.pi = 0
		u.path_ver = nav.version
		if u.req != "":
			u.req = ""
		return
	u.path = PackedVector2Array()
	u.pi = 0
	if u.req == "":
		_waiting.append(u)
	u.req = SGNav._key(grid, start, goal, true)
	u.req_ver = nav.version


## Startfeld für Wege: an der Heimatstadt deren Feld (gemeinsamer Weg für alle von dort),
## sonst die eigene Lage auf ein 3er-Raster gerundet (damit nahe Einheiten Wege teilen)
func _start_cell(u: Unit, grid: int) -> Vector2i:
	var home: City = cities.get(u.home)
	if home != null and home.center().distance_to(u.pos) < 3.0:
		var c := _city_cell(home, grid)
		if c.x >= 0:
			return c
	var q := Vector2i(int(u.pos.x) / 3 * 3 + 1, int(u.pos.y) / 3 * 3 + 1)
	if q.distance_to(Vector2i(int(u.pos.x), int(u.pos.y))) < 2.5 and nav.passable(grid, q.x, q.y):
		return q
	return nav.nearest_passable(grid, Vector2i(int(u.pos.x), int(u.pos.y)), 2)


func _unit_grid(u: Unit) -> int:
	if u.domain == SGDefs.D_SEA or u.domain == SGDefs.D_SUB:
		return SGNav.N_SEA
	return SGNav.land_grid(SGDefs.u_kind(u.type))


func _path_to_goal(u: Unit) -> void:
	var g: City = cities.get(u.goal)
	u.pi = 0
	u.path = PackedVector2Array()
	if g == null:
		return
	if u.domain == SGDefs.D_AIR:
		u.path = PackedVector2Array([g.center()])
		return
	if u.is_rail:
		return
	var grid := _unit_grid(u)
	var goal := g.cell() if grid != SGNav.N_SEA else _shore_cell(g)
	if goal.x < 0:
		return
	var start := _start_cell(u, grid)
	if start.x < 0:
		return
	_ask_path(u, grid, start, goal)


## Kaufen und Aufstellen (im Wirtschaftstakt, nur im Krieg)
func _recruit(f: Faction) -> void:
	if f.n_units >= unit_cap(f) or units.size() >= MAX_UNITS:
		return
	var front: City = cities.get(f.front_city)
	if front == null or front.fac != f.id:
		return
	# Angegriffene eigene Stadt zuerst verteidigen
	var spawn_at := front
	for c: City in cities.values():
		if c.fac == f.id and c.attacked_t > 0.0 and c.pop > spawn_at.pop * 0.3:
			spawn_at = c
			break
	var choices: Array[int] = []
	var weights: Array[float] = []
	var tgt: City = cities.get(f.target_city)
	for id in SGDefs.units_for(f.kind, f.stage):
		var d := SGDefs.u_domain(id)
		var fl := SGDefs.u_flags(id)
		var ok := false
		var carry := SGDefs.u_carry(id) > 0
		match d:
			SGDefs.D_LAND:
				if (fl & SGDefs.F_RAIL) != 0:
					ok = _routes_of(spawn_at, SGDefs.R_RAIL) > 0
				else:
					ok = (f.reach_land or spawn_at != front) and not spawn_at.water
			SGDefs.D_SEA, SGDefs.D_SUB:
				ok = spawn_at.has_port and f.sea_target >= 0
				if carry:
					ok = ok and not f.reach_land and tgt != null and not tgt.water
			SGDefs.D_AIR:
				ok = (spawn_at.has_air or f.kind == SGDefs.K_STEAM) and tgt != null \
					and tgt.center().distance_to(spawn_at.center()) < 110.0
				if carry:
					ok = ok and not f.reach_land and tgt != null and not tgt.water
		if not ok:
			continue
		var cost := SGDefs.u_cost(id)
		if float(cost) > f.gold:
			continue
		choices.append(id)
		# Neuere Einheiten bevorzugt, Truppentransporte seltener
		weights.append((1.0 + SGDefs.u_stage(id) * 1.4) * (0.45 if carry else 1.0))
	if choices.is_empty():
		_recruit_guard(f)
		return
	var tot := 0.0
	for wv in weights:
		tot += wv
	var pick := rng.randf() * tot
	var id := choices[0]
	for i in choices.size():
		pick -= weights[i]
		if pick <= 0.0:
			id = choices[i]
			break
	f.gold -= SGDefs.u_cost(id)
	var u := spawn_unit(id, f.id, spawn_at)
	if u != null:
		_assign_goal(u, f)


## Kein erreichbares Ziel: wenigstens eine Wache für die eigenen Städte (bis zu einem Drittel der Grenze),
## sie wartet daheim und kämpft mit allem, was in Reichweite kommt
func _recruit_guard(f: Faction) -> void:
	if f.n_units >= unit_cap(f) / 3:
		return
	var own := cities_of(f.id)
	if own.is_empty():
		return
	var at: City = own[rng.randi() % own.size()]
	for c in own:
		if c.attacked_t > 0.0:
			at = c
			break
	var choices: Array[int] = []
	for id in SGDefs.units_for(f.kind, f.stage):
		if SGDefs.u_carry(id) > 0 or (SGDefs.u_flags(id) & SGDefs.F_RAIL) != 0 or SGDefs.u_dmg(id) <= 0.0:
			continue
		if float(SGDefs.u_cost(id)) > f.gold:
			continue
		match SGDefs.u_domain(id):
			SGDefs.D_LAND:
				if at.water:
					continue
			SGDefs.D_SEA, SGDefs.D_SUB:
				if not at.has_port:
					continue
			SGDefs.D_AIR:
				if not at.has_air and f.kind != SGDefs.K_STEAM:
					continue
		choices.append(id)
	if choices.is_empty():
		return
	var id := choices[rng.randi() % choices.size()]
	f.gold -= SGDefs.u_cost(id)
	spawn_unit(id, f.id, at)


func unit_cap(f: Faction) -> int:
	return mini(30 + f.n_cities * 8, 170)


func spawn_unit(type: int, fac: int, at: City, pos := Vector2(-1, -1)) -> Unit:
	if units.size() >= MAX_UNITS:
		return null
	var u := Unit.new()
	u.id = next_unit
	next_unit += 1
	u.setup(type)
	u.fac = fac
	u.hp = SGDefs.u_hp(type)
	u.cargo = SGDefs.u_carry(type)
	u.cd = rng.randf() * SGDefs.u_rate(type)
	u.search_t = rng.randf() * 0.4
	u.orbit = rng.randf() * TAU
	if at != null:
		u.home = at.id
	var p := pos
	if p.x < 0.0 and at != null:
		var grid := _unit_grid(u)
		if u.domain == SGDefs.D_AIR:
			p = at.center()
		else:
			var c := _city_cell(at, grid)
			if c.x < 0:
				return null
			p = Vector2(c.x + 0.5, c.y + 0.5)
		if (SGDefs.u_flags(type) & SGDefs.F_RAIL) != 0:
			for r: Route in routes.values():
				if r.kind == SGDefs.R_RAIL and (r.a == at.id or r.b == at.id):
					u.rail = r.id
					u.rail_dir = 1 if r.a == at.id else -1
					u.rail_s = 0.0 if r.a == at.id else r.length
					p = r.at(u.rail_s)[0]
					break
	p += Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
	u.pos = p
	u.prev = p
	units.append(u)
	factions[fac].n_units += 1
	stats["einheiten"] = int(stats["einheiten"]) + 1
	return u


func _build_grid() -> void:
	_grid.clear()
	for u in units:
		if not u.alive:
			continue
		var k := int(u.pos.y) / GRID_CELL * GRID_W + int(u.pos.x) / GRID_CELL
		if _grid.has(k):
			_grid[k].append(u)
		else:
			_grid[k] = [u]


const SCAN_MAX := 48               ## höchstens so viele Gegner prüfen (dichte Schlachten)


func _find_target(u: Unit, radius: float) -> Unit:
	var hits := u.hits
	if hits == 0:
		return null
	var best: Unit = null
	var bd := radius * radius
	var px := u.pos.x
	var py := u.pos.y
	var fac := u.fac
	var row := fac * 32
	var cx0 := maxi(int(px - radius) / GRID_CELL, 0)
	var cx1 := int(px + radius) / GRID_CELL
	var cy0 := maxi(int(py - radius) / GRID_CELL, 0)
	var cy1 := int(py + radius) / GRID_CELL
	var seen := 0
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			var arr = _grid.get(cy * GRID_W + cx)
			if arr == null:
				continue
			for o: Unit in arr:
				if o.fac == fac or war_bits[row + o.fac] == 0 or (hits & o.bit) == 0 or not o.alive:
					continue
				var dx := o.pos.x - px
				var dy := o.pos.y - py
				var d := dx * dx + dy * dy
				if o.stealth and d > 6.25:
					continue
				if d < bd:
					bd = d
					best = o
				seen += 1
				if seen >= SCAN_MAX:
					return best
	return best


func _unit_step(u: Unit, dt: float) -> void:
	u.prev = u.pos
	u.flash = maxf(0.0, u.flash - dt)
	var rng_t := u.range_t
	u.search_t -= dt
	if u.search_t <= 0.0:
		u.search_t = 0.4
		if u.target == null or not u.target.alive or u.pos.distance_to(u.target.pos) > rng_t + 5.0:
			u.target = _find_target(u, rng_t + 4.0)
	var tg := u.target
	if tg != null and not tg.alive:
		u.target = null
		tg = null
	var goal: City = cities.get(u.goal)
	if goal != null and goal.fac == u.fac:
		goal = null
		u.goal = -1
	if goal != null and not at_war(u.fac, goal.fac):
		goal = null
		u.goal = -1
	var spd := u.speed * UNIT_SPEED
	for s: Storm in storms:
		if u.pos.distance_to(s.pos) < s.r:
			spd *= 0.6
			var hurt := 0.5 if u.domain == SGDefs.D_LAND else 3.5
			_damage(u, hurt * dt, -1)
	if not u.alive:
		return
	u.cd -= dt
	# Panzerzug auf Schienen
	if u.rail >= 0:
		_rail_step(u, dt, spd, tg, rng_t)
		return
	if u.domain == SGDefs.D_AIR:
		_air_step(u, dt, spd, tg, goal, rng_t)
		return
	# Boden und Wasser
	var engage := tg != null and u.pos.distance_to(tg.pos) <= rng_t
	if tg != null and not engage:
		# auf das Ziel zu, solange das Feld begehbar ist
		_step_toward(u, tg.pos, spd * dt)
	elif not engage:
		if u.cargo > 0 and goal != null:
			if _try_unload(u, goal):
				return
		if goal != null and u.pos.distance_to(goal.center()) <= rng_t + 0.6:
			_siege(u, goal)
		else:
			_follow_path(u, spd * dt)
	if engage and u.cd <= 0.0:
		_shoot(u, tg)


func _follow_path(u: Unit, dist: float) -> void:
	if u.path_ver != nav.version and u.pi < u.path.size():
		var nx := u.path[u.pi]
		u.path_ver = nav.version
		if not nav.passable(_unit_grid(u), int(nx.x), int(nx.y)):
			u.path = PackedVector2Array()
			u.pi = 0
			if u.goal >= 0:
				_path_to_goal(u)
			else:
				_send_home(u)
			return
	var guard := 0
	while dist > 0.0 and u.pi < u.path.size() and guard < 6:
		guard += 1
		var wp := u.path[u.pi]
		var d := wp - u.pos
		var ln := d.length()
		if ln <= dist:
			u.pos = wp
			dist -= ln
			u.pi += 1
		else:
			u.pos += d / ln * dist
			u.heading = d / ln
			dist = 0.0
	if u.pi >= u.path.size() and u.goal < 0:
		# angekommen: kleine Wache vor der Stadt
		u.orbit += 0.02


func _step_toward(u: Unit, p: Vector2, dist: float) -> void:
	var d := p - u.pos
	var ln := d.length()
	if ln < 0.01:
		return
	var np := u.pos + d / ln * minf(dist, ln)
	if nav.passable(_unit_grid(u), int(np.x), int(np.y)):
		u.pos = np
		u.heading = d / ln
	else:
		_follow_path(u, dist)


func _air_step(u: Unit, dt: float, spd: float, tg: Unit, goal: City, rng_t: float) -> void:
	var aim := Vector2(-1, -1)
	var attack_city := false
	if tg != null:
		aim = tg.pos
	elif goal != null:
		aim = goal.center()
		attack_city = true
	elif u.path.size() > 0:
		aim = u.path[0]
	if aim.x < 0.0:
		return
	var d := aim - u.pos
	var ln := d.length()
	var circle := rng_t * 0.8 + 0.6
	if u.cargo > 0 and goal != null and ln < 2.5:
		if _try_unload(u, goal):
			return
	if ln > circle:
		var dir := d / ln
		u.heading = u.heading.lerp(dir, clampf(dt * 4.0, 0.0, 1.0)).normalized()
		u.pos += u.heading * spd * dt
	else:
		# kreisen
		u.orbit += dt * spd / maxf(circle, 0.5)
		var want := aim + Vector2(cos(u.orbit), sin(u.orbit)) * circle
		var dd := want - u.pos
		if dd.length() > 0.01:
			u.heading = u.heading.lerp(dd.normalized(), clampf(dt * 5.0, 0.0, 1.0)).normalized()
		u.pos += u.heading * minf(spd * dt, dd.length() + 0.05)
		if tg != null and u.cd <= 0.0 and u.pos.distance_to(tg.pos) <= rng_t + 0.3:
			_shoot(u, tg)
		elif attack_city and goal != null and u.cd <= 0.0 and SGDefs.u_dmg(u.type) > 0.0:
			_siege(u, goal)
	u.pos.x = clampf(u.pos.x, 0.5, SGDefs.W - 0.5)
	u.pos.y = clampf(u.pos.y, 0.5, SGDefs.H - 0.5)
	if tg != null and u.cd <= 0.0 and u.pos.distance_to(tg.pos) <= rng_t:
		_shoot(u, tg)


func _rail_step(u: Unit, dt: float, spd: float, tg: Unit, rng_t: float) -> void:
	var r: Route = routes.get(u.rail)
	if r == null:
		u.rail = -1
		_damage(u, 9999.0, -1)
		return
	if tg != null and u.pos.distance_to(tg.pos) <= rng_t:
		if u.cd <= 0.0:
			_shoot(u, tg)
		return
	u.rail_s += spd * dt * u.rail_dir
	if u.rail_s >= r.length or u.rail_s <= 0.0:
		u.rail_s = clampf(u.rail_s, 0.0, r.length)
		u.rail_dir = -u.rail_dir
	var at := r.at(u.rail_s)
	u.pos = at[0]
	var hd: Vector2 = at[1]
	u.heading = hd * u.rail_dir
	var goal: City = cities.get(u.goal)
	if goal != null and u.cd <= 0.0 and u.pos.distance_to(goal.center()) <= rng_t + 0.6:
		_siege(u, goal)


func _try_unload(u: Unit, goal: City) -> bool:
	var grid := SGNav.land_grid(SGDefs.u_kind(u.type))
	var dist := 4.5 if u.domain != SGDefs.D_AIR else 2.6
	if u.pos.distance_to(goal.center()) > dist + (0.0 if u.domain == SGDefs.D_AIR else 3.0):
		return false
	var land := nav.nearest_passable(grid, Vector2i(int(u.pos.x), int(u.pos.y)), 3)
	if land.x < 0:
		return false
	var ct := SGDefs.u_carry_type(u.type)
	if ct < 0:
		return false
	for i in u.cargo:
		var t := spawn_unit(ct, u.fac, null, Vector2(land.x + 0.5, land.y + 0.5))
		if t != null:
			t.goal = goal.id
			t.home = u.home
			_path_to_goal(t)
	u.cargo = 0
	_boom(u.pos, 0.8, 4)
	sfx.append(["sg_unload", u.pos])
	# Transport kehrt nicht zurück: er löst sich auf, damit er die Grenze nicht belegt
	u.alive = false
	return true


func _shoot(u: Unit, tg: Unit) -> void:
	u.cd = SGDefs.u_rate(u.type) * rng.randf_range(0.85, 1.15)
	var dmg := SGDefs.u_dmg(u.type) * rng.randf_range(0.8, 1.2)
	# Wasserfraktion an der Küste stark, Landeinheiten gegen Kraken schwach
	if u.domain == SGDefs.D_LAND and tg.domain == SGDefs.D_SEA:
		dmg *= 0.6
	_fx(SGDefs.u_proj(u.type), u.pos, tg.pos)
	_damage(tg, dmg, u.fac)
	if rng.randf() < 0.25:
		sfx.append(["sg_shot_%d" % _shot_snd(SGDefs.u_proj(u.type)), u.pos])


static func _shot_snd(proj: int) -> int:
	match proj:
		SGDefs.P_SHELL, SGDefs.P_LAVA, SGDefs.P_TORPEDO:
			return 1
		SGDefs.P_MISSILE, SGDefs.P_FIRE:
			return 2
		SGDefs.P_BITE:
			return 3
	return 0


func _siege(u: Unit, c: City) -> void:
	if u.cd > 0.0:
		return
	u.cd = SGDefs.u_rate(u.type) * rng.randf_range(0.85, 1.15)
	var dmg := SGDefs.u_dmg(u.type) * SGDefs.u_siege(u.type) * rng.randf_range(0.8, 1.2)
	if dmg <= 0.0:
		return
	_fx(SGDefs.u_proj(u.type), u.pos, c.center() + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)))
	c.hp -= dmg
	c.attacked_t = 4.0
	c.pop = maxf(5.0, c.pop - dmg * 0.4)
	if rng.randf() < 0.3:
		_boom(c.center() + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8)), 0.7, 0)
	if c.hp <= 0.0:
		_city_falls(c, u)


func _city_falls(c: City, u: Unit) -> void:
	var att := factions[u.fac]
	var dfd := factions[c.fac]
	var can_capture := false
	if c.water:
		can_capture = att.kind == SGDefs.K_WATER and (u.domain == SGDefs.D_SEA or u.domain == SGDefs.D_SUB)
	else:
		can_capture = u.domain == SGDefs.D_LAND or _land_unit_near(u.fac, c.center(), 3.0)
	if att.kind == SGDefs.K_WATER and not c.water:
		can_capture = false
	if can_capture:
		c.fac = att.id
		c.pop *= 0.6
		c.hp = c.max_hp() * 0.35
		c.attacked_t = 0.0
		dfd.n_cities -= 1
		att.n_cities += 1
		att.captured += 1
		stats["eroberungen"] = int(stats["eroberungen"]) + 1
		c.has_air = c.has_air and SGDefs.AIR_STAGE[att.kind] >= 0
		if not c.water and c.has_port and SGDefs.PORT_STAGE[att.kind] > att.stage:
			c.has_port = false
		for r: Route in routes.values().duplicate():
			if r.a == c.id or r.b == c.id:
				var o: City = cities.get(r.b if r.a == c.id else r.a)
				if o == null or not _friendly(att.id, o.fac) or (r.kind == SGDefs.R_RAIL and SGDefs.RAIL_STAGE[att.kind] < 0):
					remove_route(r)
		for x in units:
			if x.goal == c.id and x.fac == att.id:
				x.goal = -1
		say("erobert", {"a": att.name, "c": c.name}, c.center(), att.color)
		c.capital = false
		sfx.append(["sg_capture", c.center()])
		territory_dirty = true
		_boom(c.center(), 1.6, 0)
		if dfd.n_cities <= 0:
			_faction_dies(dfd)
	else:
		c.pop *= 0.55
		c.hp = c.max_hp() * 0.4
		if c.pop < 40.0:
			sfx.append(["sg_boom", c.center()])
			destroy_city(c, "ausgeloescht", att.name)
			return
		if time - c.razed_t > 25.0:
			say("verwuestet", {"a": att.name, "c": c.name}, c.center(), att.color)
		c.razed_t = time
		sfx.append(["sg_boom", c.center()])
		_boom(c.center(), 2.0, 0)


func _land_unit_near(fac: int, p: Vector2, r: float) -> bool:
	for u in units:
		if u.alive and u.fac == fac and u.domain == SGDefs.D_LAND and u.pos.distance_to(p) <= r:
			return true
	return false


func _damage(u: Unit, dmg: float, by: int) -> void:
	if not u.alive:
		return
	u.hp -= dmg
	u.flash = 0.12
	if u.hp <= 0.0:
		u.alive = false
		factions[u.fac].losses += 1
		if by >= 0:
			factions[by].kills += 1
		var big := 1.4 if (SGDefs.u_flags(u.type) & SGDefs.F_HEAVY) != 0 else 0.9
		_boom(u.pos, big, 4 if u.domain == SGDefs.D_SEA or u.domain == SGDefs.D_SUB else 0)
		# Schiffe sinken, Flieger stürzen ab (die Darstellung zeigt das Bild der Einheit)
		if u.domain == SGDefs.D_SEA or u.domain == SGDefs.D_AIR:
			var b := _boom(u.pos, big, 6 if u.domain == SGDefs.D_SEA else 7)
			b.sprite = SGDefs.u_key(u.type)
			b.fac = u.fac
			b.heading = u.heading
		if big > 1.0:
			_boom(u.pos, big * 1.6, 8)
		if rng.randf() < 0.5 or big > 1.0:
			sfx.append(["sg_boom", u.pos])


func _city_defense(dt: float) -> void:
	for c: City in cities.values():
		c.shoot_cd -= dt
		if c.shoot_cd > 0.0:
			continue
		var f := factions[c.fac]
		var t := _find_city_target(c, 2.8 + c.level * 0.3, f.stage >= 2)
		if t != null:
			c.shoot_cd = 1.2
			var dmg := 2.5 + c.level * 1.8 + f.stage * 0.8
			_fx(SGDefs.P_BULLET if f.kind != SGDefs.K_GROVE else SGDefs.P_ARROW, c.center(), t.pos)
			_damage(t, dmg, c.fac)
			c.attacked_t = maxf(c.attacked_t, 3.0)


func _find_city_target(c: City, radius: float, anti_air: bool) -> Unit:
	var best: Unit = null
	var bd := radius * radius
	var p := c.center()
	var cx0 := int(p.x - radius) / GRID_CELL
	var cx1 := int(p.x + radius) / GRID_CELL
	var cy0 := int(p.y - radius) / GRID_CELL
	var cy1 := int(p.y + radius) / GRID_CELL
	for cy in range(maxi(cy0, 0), cy1 + 1):
		for cx in range(maxi(cx0, 0), cx1 + 1):
			var arr = _grid.get(cy * GRID_W + cx)
			if arr == null:
				continue
			for o: Unit in arr:
				if o.fac == c.fac or war_bits[c.fac * 32 + o.fac] == 0 or not o.alive:
					continue
				if o.domain == SGDefs.D_AIR and not anti_air:
					continue
				if o.domain == SGDefs.D_SUB and not c.water:
					continue
				var d := p.distance_squared_to(o.pos)
				if d < bd:
					bd = d
					best = o
	return best


# --- Effekte -------------------------------------------------------------------------------------

func _fx(kind: int, a: Vector2, b: Vector2) -> void:
	if fx.size() >= MAX_FX:
		return
	var e := Fx.new()
	e.kind = kind
	e.a = a
	e.b = b
	e.dur = clampf(a.distance_to(b) / 14.0, 0.08, 0.5)
	if kind == SGDefs.P_SHELL or kind == SGDefs.P_LAVA:
		e.dur *= 1.8
	fx.append(e)


func _boom(p: Vector2, size: float, kind: int) -> Boom:
	if booms.size() >= MAX_BOOMS:
		booms.remove_at(0)
	var b := Boom.new()
	b.pos = p
	b.size = size
	b.kind = kind
	booms.append(b)
	return b


## Lebensdauer einer Effektart in Sekunden
static func boom_life(kind: int) -> float:
	match kind:
		2, 3:
			return 1.2
		5:
			return 2.0
		6:
			return 2.6
		7:
			return 1.4
		8:
			return 0.7
		9:
			return 3.0
	return 0.6


func _fx_step(dt: float) -> void:
	var i := 0
	while i < fx.size():
		fx[i].t += dt
		if fx[i].t >= fx[i].dur:
			if fx[i].kind == SGDefs.P_SHELL or fx[i].kind == SGDefs.P_LAVA or fx[i].kind == SGDefs.P_MISSILE:
				_boom(fx[i].b, 0.5, 0)
			fx.remove_at(i)
		else:
			i += 1
	i = 0
	while i < booms.size():
		booms[i].t += dt
		if booms[i].t >= boom_life(booms[i].kind):
			booms.remove_at(i)
		else:
			i += 1


# --- Gebiete -------------------------------------------------------------------------------------

func _territory_step() -> void:
	if _t_pos < 0:
		if not territory_dirty:
			return
		territory_dirty = false
		_t_owner.resize(CW * CH)
		_t_owner.fill(NONE)
		_t_dist.resize(CW * CH)
		_t_dist.fill(1e9)
		_t_list = cities.values()
		_t_pos = 0
	var end := mini(_t_pos + TERR_PER_STEP, _t_list.size())
	for i in range(_t_pos, end):
		var c: City = _t_list[i]
		if not cities.has(c.id):
			continue
		var r := (4.0 + c.level * 2.2) / COARSE
		var water_kind := factions[c.fac].kind == SGDefs.K_WATER
		var cx := (c.x + 0.5) / COARSE
		var cy := (c.y + 0.5) / COARSE
		var ri := int(ceilf(r))
		for yy in range(maxi(0, int(cy) - ri), mini(CH, int(cy) + ri + 1)):
			for xx in range(maxi(0, int(cx) - ri), mini(CW, int(cx) + ri + 1)):
				var dx := xx + 0.5 - cx
				var dy := yy + 0.5 - cy
				var d := dx * dx + dy * dy
				if d > r * r:
					continue
				var t := terrain[(yy * COARSE) * SGDefs.W + xx * COARSE]
				var wet := SGDefs.is_water(t)
				if water_kind != wet and not (not water_kind and t == SGDefs.T_SHALLOW):
					continue
				var k := yy * CW + xx
				d /= (0.6 + c.level * 0.25)
				if d < _t_dist[k]:
					_t_dist[k] = d
					_t_owner[k] = c.fac
	_t_pos = end
	if _t_pos >= _t_list.size():
		owner = _t_owner.duplicate()
		_t_pos = -1
		territory_version += 1


# --- Götterwerkzeuge -----------------------------------------------------------------------------

## Malt Gelände. art: Index in SGDefs.TERRAIN_BRUSHES, r = Radius in Feldern, k = Stärke 0..1
func paint(c: Vector2i, art: int, r: int, k: float) -> Rect2i:
	var x0 := maxi(0, c.x - r)
	var x1 := mini(SGDefs.W - 1, c.x + r)
	var y0 := maxi(0, c.y - r)
	var y1 := mini(SGDefs.H - 1, c.y + r)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x - c.x, y - c.y).length()
			if d > r + 0.5:
				continue
			var fall := clampf(1.0 - d / (r + 1.0), 0.15, 1.0) * k
			var i := y * SGDefs.W + x
			var hv := float(heights[i])
			match art:
				0:  # Land
					var target := 118.0 + float(int(x * 7 + y * 13) % 9)
					if hv < target or hv > 157.0:
						hv = lerpf(hv, target, fall)
					forest[i] = 0 if hv < 104 else forest[i]
				1:  # Meer
					hv = lerpf(hv, 82.0 - float(int(x * 5 + y * 3) % 7), fall)
					forest[i] = 0
				2:  # Berge
					hv = lerpf(hv, 214.0 + float(int(x * 11 + y * 7) % 20), fall)
					forest[i] = 0
				3:  # Wald
					if hv < 104.0:
						hv = lerpf(hv, 120.0, fall)
					if hv >= 104.0 and hv < 158.0 and fall > 0.12:
						forest[i] = 1
						moist[i] = maxi(moist[i], 150)
				4:  # Wüste
					if hv < 104.0:
						hv = lerpf(hv, 112.0, fall)
					if fall > 0.12:
						forest[i] = 0
						moist[i] = mini(moist[i], 40)
				5:  # Hügel
					hv = lerpf(hv, 172.0, fall)
					forest[i] = 0
			heights[i] = clampi(roundi(hv), 0, 255)
	var rect := Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
	_terrain_changed(rect)
	return rect


func _terrain_changed(rect: Rect2i) -> void:
	var changed := false
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var i := y * SGDefs.W + x
			var t := _calc_terrain(x, y)
			if t != terrain[i]:
				terrain[i] = t
				nav.set_cell(x, y, t)
				changed = true
	dirty_rects.append(rect.grow(1).intersection(Rect2i(0, 0, SGDefs.W, SGDefs.H)))
	if not changed:
		return
	nav.terrain_changed(terrain)
	territory_dirty = true
	# Städte, die nun auf falschem Grund stehen
	for city: City in cities.values().duplicate():
		if not rect.grow(1).has_point(city.cell()):
			continue
		var wet := SGDefs.is_water(t_at(city.x, city.y))
		if wet != city.water:
			destroy_city(city, "versinkt" if wet else "trocken")
		elif city.has_port and not city.water and _coastal_cell(city).x < 0:
			city.has_port = false
	# Strecken prüfen: jedes Stück abtasten
	var area := rect.grow(1)
	for r: Route in routes.values().duplicate():
		if r.kind == SGDefs.R_AIR:
			continue
		var ca: City = cities.get(r.a)
		var grid := SGNav.N_LAND
		if r.kind == SGDefs.R_SEA:
			grid = SGNav.N_SEA
		elif ca != null:
			grid = SGNav.land_grid(factions[ca.fac].kind)
		if _route_blocked(r, grid, area):
			remove_route(r)
	# Einheiten auf falschem Grund
	for u in units:
		if not u.alive or u.domain == SGDefs.D_AIR or u.rail >= 0:
			continue
		if rect.grow(1).has_point(Vector2i(int(u.pos.x), int(u.pos.y))):
			if not nav.passable(_unit_grid(u), int(u.pos.x), int(u.pos.y)):
				_damage(u, 9999.0, -1)


func _route_blocked(r: Route, grid: int, area: Rect2i) -> bool:
	# Anfang und Ende (Stadtmitten) liegen bei Bahnen in der Stadt und zählen nicht
	var first := 1 if r.kind == SGDefs.R_RAIL else 0
	var last := r.pts.size() - (2 if r.kind == SGDefs.R_RAIL else 1)
	for i in range(first, last):
		var p := r.pts[i]
		var q := r.pts[i + 1] if i + 1 <= last else p
		var n := maxi(1, int(ceilf(p.distance_to(q))))
		for k in n + 1:
			var m := p.lerp(q, float(k) / float(n))
			var cell := Vector2i(int(m.x), int(m.y))
			if area.has_point(cell) and not nav.passable(grid, cell.x, cell.y):
				return true
	return false


func storm_at(p: Vector2) -> void:
	var s := Storm.new()
	s.pos = p
	var a := rng.randf() * TAU
	s.vel = Vector2(cos(a), sin(a)) * 1.1
	storms.append(s)
	say("sturm", {}, p, Color8(170, 190, 255))
	sfx.append(["sg_thunder", p])


func quake_at(p: Vector2, r: float) -> void:
	shake = 1.0
	_boom(p, r * 0.5, 5)
	var hit := 0
	for c: City in cities.values().duplicate():
		var d := c.center().distance_to(p)
		if d < r:
			var k := 1.0 - d / r
			c.hp -= c.max_hp() * 0.7 * k
			c.pop *= 1.0 - 0.25 * k
			c.attacked_t = 3.0
			hit += 1
			if c.hp <= 0.0 and c.pop < 60.0:
				destroy_city(c, "einsturz")
			elif c.hp <= 0.0:
				c.hp = 5.0
	for rt: Route in routes.values().duplicate():
		if rt.kind != SGDefs.R_RAIL:
			continue
		for q in rt.pts:
			if q.distance_to(p) < r * 0.8 and rng.randf() < 0.7:
				remove_route(rt)
				break
	# Boden verrutscht ein wenig (Land bleibt Land, Wasser bleibt Wasser)
	var ri := int(r)
	for y in range(maxi(0, int(p.y) - ri), mini(SGDefs.H, int(p.y) + ri + 1)):
		for x in range(maxi(0, int(p.x) - ri), mini(SGDefs.W, int(p.x) + ri + 1)):
			if Vector2(x + 0.5, y + 0.5).distance_to(p) > r:
				continue
			var i := y * SGDefs.W + x
			var hv := int(heights[i]) + rng.randi_range(-9, 9)
			if heights[i] >= SGDefs.SEA_LEVEL:
				hv = maxi(hv, SGDefs.SEA_LEVEL)
			else:
				hv = mini(hv, SGDefs.SEA_LEVEL - 1)
			heights[i] = clampi(hv, 0, 255)
	_terrain_changed(Rect2i(int(p.x) - ri, int(p.y) - ri, ri * 2 + 1, ri * 2 + 1).intersection(Rect2i(0, 0, SGDefs.W, SGDefs.H)))
	say("beben" if hit == 0 else "beben_staedte", {"n": hit}, p, Color8(230, 180, 120))
	sfx.append(["sg_quake", p])


func meteor_at(p: Vector2) -> void:
	var m := Meteor.new()
	m.pos = p
	meteors.append(m)
	sfx.append(["sg_meteor_fall", p])


func _meteor_hit(p: Vector2) -> void:
	stats["meteore"] = int(stats["meteore"]) + 1
	shake = 1.4
	var r := 4.5
	var ri := int(ceilf(r + 2.0))
	for y in range(maxi(0, int(p.y) - ri), mini(SGDefs.H, int(p.y) + ri + 1)):
		for x in range(maxi(0, int(p.x) - ri), mini(SGDefs.W, int(p.x) + ri + 1)):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(p)
			var i := y * SGDefs.W + x
			if d < r:
				heights[i] = clampi(int(lerpf(55.0, 95.0, d / r)), 0, 255)
				forest[i] = 0
			elif d < r + 2.0:
				heights[i] = clampi(int(heights[i]) + 18, 0, 255)
				forest[i] = 0
	_terrain_changed(Rect2i(int(p.x) - ri, int(p.y) - ri, ri * 2 + 1, ri * 2 + 1).intersection(Rect2i(0, 0, SGDefs.W, SGDefs.H)))
	for u in units:
		if u.alive:
			var d := u.pos.distance_to(p)
			if d < 7.0:
				_damage(u, 400.0 * (1.0 - d / 7.0) + 20.0, -1)
	for c: City in cities.values().duplicate():
		var d := c.center().distance_to(p)
		if d < r + 1.0:
			destroy_city(c, "verglueht")
		elif d < 9.0:
			c.hp -= c.max_hp() * 0.6
			c.pop *= 0.7
			c.attacked_t = 4.0
	for k in 10:
		_boom(p + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)), rng.randf_range(1.0, 2.4), 0 if k < 6 else 5)
	_boom(p, 5.0, 8)
	_boom(p, 9.0, 8)
	_boom(p, 2.0, 9)
	flash = 1.0
	say("meteor", {}, p, Color8(255, 170, 90))
	sfx.append(["sg_meteor_hit", p])


func bless(f: Faction) -> void:
	f.bless_t = 60.0
	f.curse_t = 0.0
	f.research += 120.0 + f.research * 0.08
	f.gold += 80.0
	for c: City in cities.values():
		if c.fac == f.id:
			_boom(c.center(), 1.4, 2)
			c.hp = c.max_hp()
	say("segen", {"a": f.name}, _capital_pos(f), Color8(255, 230, 130))
	sfx.append(["sg_bless", _capital_pos(f)])


func curse(f: Faction) -> void:
	f.curse_t = 60.0
	f.bless_t = 0.0
	for c: City in cities.values():
		if c.fac == f.id:
			_boom(c.center(), 1.4, 3)
	say("fluch", {"a": f.name}, _capital_pos(f), Color8(200, 130, 240))
	sfx.append(["sg_curse", _capital_pos(f)])


func _disaster_step(dt: float) -> void:
	var i := 0
	while i < storms.size():
		var s := storms[i]
		s.life -= dt
		s.pos += s.vel * dt
		s.vel = s.vel.rotated(rng.randf_range(-0.6, 0.6) * dt)
		s.strike_t -= dt
		if s.strike_t <= 0.0:
			s.strike_t = rng.randf_range(0.25, 0.6)
			var p := s.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * s.r
			_boom(p, 1.0, 1)
			flash = maxf(flash, 0.22)
			for u in units:
				if u.alive and u.pos.distance_to(p) < 1.4:
					_damage(u, 30.0, -1)
			var c := nearest_city(p, 1.4)
			if c != null:
				c.hp -= 10.0
				c.pop = maxf(5.0, c.pop - 8.0)
				c.attacked_t = 2.0
			if rng.randf() < 0.35:
				sfx.append(["sg_thunder", p])
		if s.life <= 0.0:
			storms.remove_at(i)
		else:
			i += 1
	i = 0
	while i < meteors.size():
		meteors[i].t -= dt
		if meteors[i].t <= 0.0:
			var p := meteors[i].pos
			meteors.remove_at(i)
			_meteor_hit(p)
		else:
			i += 1


## Nach dem Laden: Zähler, Wege und Gebiete wiederherstellen
func after_load() -> void:
	for f in factions:
		f.n_units = 0
	for c: City in cities.values():
		if c.water:
			c.has_port = true
			c.port = c.cell()
	for u in units:
		factions[u.fac].n_units += 1
		if u.rail >= 0 and routes.has(u.rail):
			var r: Route = routes[u.rail]
			u.rail_s = clampf(u.rail_s, 0.0, r.length)
			u.pos = r.at(u.rail_s)[0]
			u.prev = u.pos
		elif u.goal >= 0 and cities.has(u.goal):
			_path_to_goal(u)
		else:
			u.goal = -1
	territory_dirty = true


## Beim Verlassen: Verweise zwischen Einheiten lösen (sonst halten sie sich gegenseitig fest)
func release() -> void:
	for u in units:
		u.target = null
	units.clear()
	_waiting.clear()
	nav.finish()
	_grid.clear()
	vehicles.clear()


# --- Meldungen -----------------------------------------------------------------------------------

## Meldung aus SGDefs.EV mit zufälliger Abwandlung
func ev(key: String, vals: Dictionary) -> String:
	var list: Array = SGDefs.EV[key]
	return str(list[rng.randi() % list.size()]).format(vals)


## Meldung einer Art (Schlüssel aus SGDefs.EV) mit zufälliger Abwandlung
func say(key: String, vals: Dictionary, pos: Vector2, col: Color, quiet := false) -> void:
	add_event(ev(key, vals), pos, col, quiet, key)


func add_event(text: String, pos: Vector2, col: Color, quiet := false, key := "") -> void:
	events.append({"text": text, "pos": pos, "col": col, "t": time, "quiet": quiet, "n": event_count, "k": key})
	event_count += 1
	if events.size() > 60:
		events.remove_at(0)


## Kurzer Überblick über ein Volk für Anzeige und Übersicht
func war_names(f: Faction) -> String:
	var names: Array[String] = []
	for o in enemies_of(f.id):
		names.append(factions[o].name)
	return ", ".join(names)


func total_units_of(fac: int, domain: int) -> int:
	var n := 0
	for u in units:
		if u.alive and u.fac == fac and (domain < 0 or u.domain == domain or (domain == SGDefs.D_SEA and u.domain == SGDefs.D_SUB)):
			n += 1
	return n
