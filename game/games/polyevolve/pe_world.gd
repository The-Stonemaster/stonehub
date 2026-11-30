class_name PEWorld
extends RefCounted
## Simulation der Arena von Poly-evolve – ohne Darstellung, damit sie auch ohne Bildschirm läuft.
## Fester Takt (90 Hz). Waffen: PEArms · Bots und Bosse: PEBot · Labyrinth: PEMaze.
##
## Schaden wie im Vorbild: Berühren sich zwei Objekte verschiedener Teams, verliert jedes je
## Vorbild-Takt (25 je Sekunde) so viel Leben, wie das andere Körperschaden hat. Kugeln haben
## „Leben“ (Durchschlag) und vergehen daran.

const TICK_RATE := 25.0
const CELL := 128.0
const STATIC_R := 40.0          ## größter Radius ruhender Formen (Alpha-Fünfecke ruhen nie)
const TANK_R := 25.0            ## Körperradius auf Level 1
const FRICTION := 2.8
const SHAPE_FRICTION := 2.4
const PUSH := 420.0
const BULLET_SPEED := 430.0
const BULLET_LIFE := 2.6
const TRAP_LIFE := 18.0
const UNIT_LIFE := 3.5
const BASE_RELOAD := 0.6
const MOVE_SPEED := 215.0
const HYPER_REGEN_AFTER := 30.0
const SHIELD_TIME := 4.0
const KILL_CAP := 23536
const BOSS_SCORE := 30000
const BOSS_INTERVAL := Vector2(240.0, 360.0)
const DYING_TIME := 0.16

enum Mode { FFA, TEAMS2, TEAMS4, DOMINATION, MOTHERSHIP, MAZE, SANDBOX }

const MODE_NAMES := ["FFA", "2 Teams", "4 Teams", "Domination", "Mothership", "Maze", "Sandbox"]
const MODE_TEXT := [
	"Jeder gegen jeden in einer großen Arena. In der Mitte liegt das Nest mit Fünfecken und Crashern.",
	"Team Blau gegen Team Rot. Jede Seite hat eine Basis mit Schutzdrohnen.",
	"Vier Teams, je eine Basis in einer Ecke.",
	"Zwei Teams kämpfen um vier Dominatoren. Wer alle vier hält, gewinnt die Runde.",
	"Jedes Team hat ein Mutterschiff. Wer das feindliche zerstört, gewinnt die Runde.",
	"Jeder gegen jeden in einem Labyrinth aus Mauern.",
	"Allein in einer kleinen Arena: Level frei erhöhen, jeden Panzer ausprobieren.",
]

const TEAM_COLORS := {
	1: Color8(20, 172, 224), 2: Color8(240, 78, 84), 3: Color8(36, 206, 108), 4: Color8(190, 127, 245),
	9: Color8(255, 228, 104),
}
const TEAM_NAMES := {1: "Blau", 2: "Rot", 3: "Grün", 4: "Lila"}
const ENEMY_RED := Color8(240, 78, 84)
const BARREL := Color8(153, 153, 153)
const NEUTRAL := Color8(172, 172, 172)
const DOM_BASE := Color8(96, 96, 96)
const WALL := Color8(150, 150, 152)
const SHAPE_COLORS := [Color8(255, 228, 107), Color8(250, 118, 117), Color8(118, 138, 250),
	Color8(118, 138, 250), Color8(240, 120, 220), Color8(240, 120, 220)]
## Formen: Ecken, Radius, Leben, Körperschaden, Punkte, Masse
const SHAPES := [
	{"sides": 4, "r": 26.0, "hp": 10.0, "dmg": 8.0, "xp": 10, "mass": 1.0},
	{"sides": 3, "r": 27.0, "hp": 30.0, "dmg": 8.0, "xp": 25, "mass": 1.3},
	{"sides": 5, "r": 37.0, "hp": 100.0, "dmg": 12.0, "xp": 130, "mass": 3.0},
	{"sides": 5, "r": 105.0, "hp": 3000.0, "dmg": 20.0, "xp": 3000, "mass": 40.0},
	{"sides": 3, "r": 15.0, "hp": 10.0, "dmg": 8.0, "xp": 15, "mass": 0.5},
	{"sides": 3, "r": 24.0, "hp": 30.0, "dmg": 8.0, "xp": 25, "mass": 0.9},
]
const BOSSES := ["guardian", "summoner", "fallen_booster", "fallen_overlord", "defender"]
const BOT_NAMES := [
	"Kugelblitz", "Eckenfresser", "Nova", "Bolzen", "Kreisel", "Sternschnuppe", "Pixel", "Komet", "Funke",
	"Schatten", "Orbit", "Quark", "Neutron", "Kobold", "Wirbel", "Tornado", "Zebra", "Panda", "Fuchs", "Igel",
	"Uhu", "Falke", "Biber", "Otter", "Hummel", "Kaktus", "Brezel", "Knödel", "Toast", "Waffel", "Muffin",
	"Mango", "Kiwi", "Limette", "Nudel", "Krümel", "Flummi", "Murmel", "Wusel", "Tüftler", "Raser",
	"Schleicher", "Rundling", "Kantig", "Fünfeck", "Alpha", "Omega", "Zenit", "Vektor", "Polygon", "Tangente",
	"Radius", "Sinus", "Delta", "Lambda", "Sigma", "Quadrat", "Dreieck", "Blitzbirne", "Rakete", "Donut",
	"Kometenkind", "Leuchtturm", "Gummiente", "Turbo", "Zickzack", "Dynamo", "Gizmo", "Ziegel",
]

var mode := Mode.FFA
var size := Vector2(8000, 8000)
var rng := RandomNumberGenerator.new()
var time := 0.0
var tick := 0
var next_id := 1

var objs: Array[PEObj] = []      ## alles, was sich bewegt oder handelt
var sleepers: Array[PEObj] = []  ## ruhende Formen (nicht im Takt, nur im festen Raster)
var tanks: Array[PEObj] = []
var dead_bots: Array[PEObj] = []
var dying: Array[PEObj] = []
var player: PEObj
var events: Array = []          ## [typ, ...] für Klänge und Meldungen (von der Oberfläche geleert)

# Formen
var shape_target := {}          ## Bereich × 10 + Unterart → Anzahl
var shape_count := {}
var nest := Rect2()
var has_nest := false
var bot_count := 35
var teams: Array[int] = []      ## Teams in diesem Modus (leer = jeder gegen jeden)
var bases: Array = []           ## {"team", "rect"}
var dominators: Array[PEObj] = []
var motherships: Array[PEObj] = []
var maze: PEMaze
var boss: PEObj
var boss_t := 0.0
var winner := 0                 ## Team, das die Runde gewonnen hat (0 = läuft)
var closing_t := 0.0
var with_bots := true

# Raster
var gw := 1
var gh := 1
var dyn_cells: Array = []
var dyn_used := PackedInt32Array()
var st_cells: Array = []
var _stamp := 0
var _names: Array = []

var perf_step_us := 0           ## Rechenzeit des letzten Schritts (µs)


func setup(m: int, seed_value: int, bots := true) -> void:
	mode = m
	rng.seed = seed_value
	with_bots = bots
	objs.clear()
	sleepers.clear()
	tanks.clear()
	dead_bots.clear()
	dying.clear()
	events.clear()
	dominators.clear()
	motherships.clear()
	bases.clear()
	teams.clear()
	shape_target.clear()
	shape_count.clear()
	player = null
	boss = null
	winner = 0
	closing_t = 0.0
	time = 0.0
	maze = null
	has_nest = false
	_names = BOT_NAMES.duplicate()
	_shuffle(_names)
	match mode:
		Mode.FFA:
			size = Vector2(8000, 8000)
			bot_count = 35
			_nest(1400)
			_shapes_field(380, 140, 50)
		Mode.TEAMS2:
			size = Vector2(8000, 8000)
			bot_count = 35
			teams = [1, 2]
			bases = [{"team": 1, "rect": Rect2(0, 0, 900, 8000)}, {"team": 2, "rect": Rect2(7100, 0, 900, 8000)}]
			_nest(1400)
			_shapes_field(360, 130, 45)
		Mode.TEAMS4:
			size = Vector2(8000, 8000)
			bot_count = 35
			teams = [1, 2, 3, 4]
			bases = [{"team": 1, "rect": Rect2(0, 0, 1100, 1100)}, {"team": 4, "rect": Rect2(6900, 0, 1100, 1100)},
				{"team": 3, "rect": Rect2(0, 6900, 1100, 1100)}, {"team": 2, "rect": Rect2(6900, 6900, 1100, 1100)}]
			_nest(1400)
			_shapes_field(360, 130, 45)
		Mode.DOMINATION:
			size = Vector2(8000, 8000)
			bot_count = 35
			teams = [1, 2]
			bases = [{"team": 1, "rect": Rect2(0, 0, 700, 8000)}, {"team": 2, "rect": Rect2(7300, 0, 700, 8000)}]
			_nest(1000)
			_shapes_field(360, 130, 45)
		Mode.MOTHERSHIP:
			size = Vector2(8000, 8000)
			bot_count = 35
			teams = [1, 2]
			_nest(1200)
			_shapes_field(360, 130, 45)
		Mode.MAZE:
			size = Vector2(8000, 8000)
			bot_count = 30
			maze = PEMaze.new()
			maze.generate(size, rng)
			_shapes_field(330, 130, 70)
		Mode.SANDBOX:
			size = Vector2(3000, 3000)
			bot_count = 0
			_shapes_field(40, 16, 6)
	if not with_bots:
		bot_count = 0
	gw = int(ceil(size.x / CELL)) + 2
	gh = int(ceil(size.y / CELL)) + 2
	dyn_cells.resize(gw * gh)
	st_cells.resize(gw * gh)
	for i in gw * gh:
		dyn_cells[i] = []
		st_cells[i] = []
	dyn_used.clear()
	# Formen sofort verteilen
	for key: int in shape_target:
		for i in int(shape_target[key]):
			spawn_shape(key % 10, key / 10, true)
	_setup_objectives()
	boss_t = rng.randf_range(BOSS_INTERVAL.x, BOSS_INTERVAL.y) * 0.5
	for i in bot_count:
		var t := spawn_tank(_bot_team(i), PEObj.R.BOT, _next_name())
		PEBot.init_bot(self, t, true)


func _nest(edge: float) -> void:
	has_nest = true
	nest = Rect2(size / 2.0 - Vector2(edge, edge) / 2.0, Vector2(edge, edge))
	var area := edge * edge / (1400.0 * 1400.0)
	shape_target[10 + PEObj.S.PENTAGON] = int(48 * area)
	shape_target[10 + PEObj.S.ALPHA] = 2 if edge >= 1200 else 1
	shape_target[10 + PEObj.S.CRASHER_S] = int(14 * area)
	shape_target[10 + PEObj.S.CRASHER_L] = int(7 * area)


func _shapes_field(squares: int, triangles: int, pentagons: int) -> void:
	shape_target[PEObj.S.SQUARE] = squares
	shape_target[PEObj.S.TRIANGLE] = triangles
	shape_target[PEObj.S.PENTAGON] = pentagons


func _bot_team(i: int) -> int:
	if teams.is_empty():
		return 100 + i
	# Spieler ist in Team 1 → Team 1 bekommt einen Bot weniger
	var order := []
	for t in teams:
		order.append(t)
	var n := i + 1
	return order[n % order.size()]


func _setup_objectives() -> void:
	if mode == Mode.DOMINATION:
		var c := size / 2.0
		var spots := [[c + Vector2(-1500, -1500), "dom_destroyer"], [c + Vector2(1500, -1500), "dom_gunner"],
			[c + Vector2(-1500, 1500), "dom_trapper"], [c + Vector2(1500, 1500), "dom_destroyer"]]
		for s in spots:
			var d := spawn_special(s[1], s[0], 0, PEObj.R.DOMINATOR)
			dominators.append(d)
	elif mode == Mode.MOTHERSHIP:
		for t in [1, 2]:
			var p := Vector2(1700 if t == 1 else size.x - 1700, size.y / 2.0)
			var m := spawn_special("mothership", p, t, PEObj.R.MOTHERSHIP)
			motherships.append(m)
	for i in bases.size():
		var r: Rect2 = bases[i]["rect"]
		for k in 5:
			var p := spawn_drone(null, r.get_center(), PEObj.D.PROTECTOR, int(bases[i]["team"]))
			p.zone = i
			p.home = r.get_center()
			p.pos = r.get_center() + Vector2.from_angle(TAU * k / 5.0) * 120.0
			p.prev_pos = p.pos


func _next_name() -> String:
	if _names.is_empty():
		_names = BOT_NAMES.duplicate()
		_shuffle(_names)
	return str(_names.pop_back())


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp


## Bricht gegenseitige Verweise auf (sonst blieben die Objekte als Kreise im Speicher).
func dispose() -> void:
	for list: Array[PEObj] in [objs, sleepers, dying, dead_bots, tanks, dominators, motherships]:
		for o in list:
			o.owner = null
			o.target = null
			o.last_hit = null
		list.clear()
	player = null
	boss = null
	for c in dyn_cells:
		c.clear()
	for c in st_cells:
		c.clear()


## Entfernt alle Formen und stoppt das Nachwachsen (Tests, leere Arena).
func clear_shapes() -> void:
	shape_target.clear()
	shape_count.clear()
	for o in sleepers:
		o.alive = false
	sleepers.clear()
	for c in st_cells:
		c.clear()
	for o in objs:
		if o.kind == PEObj.K.SHAPE:
			o.alive = false
	_cleanup()
	dying.clear()


# --- Farben ------------------------------------------------------------------------------

func team_color(team: int) -> Color:
	if TEAM_COLORS.has(team):
		return TEAM_COLORS[team]
	return ENEMY_RED if team >= 100 else NEUTRAL


func is_team_mode() -> bool:
	return not teams.is_empty()


# --- Erzeugen ----------------------------------------------------------------------------

func _new(kind: int, add := true) -> PEObj:
	var o := PEObj.new()
	o.id = next_id
	next_id += 1
	o.kind = kind
	o.in_objs = add
	if add:
		objs.append(o)
	return o


func spawn_shape(sub: int, region: int, initial := false) -> PEObj:
	var d: Dictionary = SHAPES[sub]
	var r: float = d["r"]
	var p := _free_spot(r + 30.0, region)
	var moving := sub == PEObj.S.ALPHA or sub == PEObj.S.CRASHER_S or sub == PEObj.S.CRASHER_L
	var o := _new(PEObj.K.SHAPE, moving)
	o.sub = sub
	o.region = region
	o.radius = r
	o.pos = p
	o.prev_pos = p
	o.angle = rng.randf() * TAU
	o.prev_angle = o.angle
	o.spin = rng.randf_range(0.15, 0.4) * (1.0 if rng.randf() < 0.5 else -1.0)
	if sub == PEObj.S.ALPHA:
		o.spin *= 0.3
	o.hp = d["hp"]
	o.max_hp = d["hp"]
	o.dmg = d["dmg"]
	o.xp_value = d["xp"]
	o.mass = d["mass"]
	o.color = SHAPE_COLORS[sub]
	o.fade_in = 1.0 if initial else 0.0
	o.team = 0
	var key := region * 10 + sub
	shape_count[key] = int(shape_count.get(key, 0)) + 1
	if not moving:
		_sleep(o)
	return o


func _free_spot(r: float, region: int) -> Vector2:
	var p := Vector2.ZERO
	for attempt in 30:
		if region == 1:
			p = Vector2(rng.randf_range(nest.position.x + r, nest.end.x - r), rng.randf_range(nest.position.y + r, nest.end.y - r))
		else:
			p = Vector2(rng.randf_range(r + 40, size.x - r - 40), rng.randf_range(r + 40, size.y - r - 40))
			if has_nest and nest.grow(r + 60).has_point(p):
				continue
			if _in_base(p, r + 40) >= 0:
				continue
		if maze and maze.blocked_circle(p, r + 10):
			continue
		if _near_any(p, r + 20):
			continue
		return p
	return p


func _near_any(p: Vector2, r: float) -> bool:
	var c := _cell_index(p)
	var cx := c % gw
	var cy := c / gw
	for y in range(maxi(cy - 1, 0), mini(cy + 2, gh)):
		for x in range(maxi(cx - 1, 0), mini(cx + 2, gw)):
			for o: PEObj in st_cells[y * gw + x]:
				if o.pos.distance_squared_to(p) < (r + o.radius) * (r + o.radius):
					return true
	for t in tanks:
		if t.pos.distance_squared_to(p) < (r + t.radius + 80.0) * (r + t.radius + 80.0):
			return true
	return false


func _in_base(p: Vector2, margin := 0.0) -> int:
	for i in bases.size():
		var r: Rect2 = bases[i]["rect"]
		if r.grow(margin).has_point(p):
			return i
	return -1


## Neuer Panzer (Spieler oder Bot) an einem freien Platz.
func spawn_tank(team: int, role: int, name: String) -> PEObj:
	var t := _new(PEObj.K.TANK)
	t.team = team
	t.role = role
	t.name = name
	t.born = time
	set_class(t, "tank")
	t.level = 1
	t.score = 0
	t.points = 0
	t.stats = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	_apply_level(t)
	t.hp = t.max_hp
	t.color = team_color(team)
	t.pos = spawn_point(team)
	t.prev_pos = t.pos
	t.angle = rng.randf() * TAU
	t.prev_angle = t.angle
	t.aim = Vector2.from_angle(t.angle)
	t.shield = SHIELD_TIME
	tanks.append(t)
	if role == PEObj.R.PLAYER:
		player = t
	return t


func spawn_point(team: int) -> Vector2:
	if mode == Mode.MOTHERSHIP:
		for m in motherships:
			if m.team == team and m.alive:
				return m.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(300, 600)
	for b in bases:
		if int(b["team"]) == team:
			var r: Rect2 = b["rect"]
			return Vector2(rng.randf_range(r.position.x + 80, r.end.x - 80), rng.randf_range(r.position.y + 300, r.end.y - 300)) \
				if r.size.y > 3000 else Vector2(rng.randf_range(r.position.x + 120, r.end.x - 120), rng.randf_range(r.position.y + 120, r.end.y - 120))
	# Jeder gegen jeden: weit weg von anderen Panzern, nicht im Nest
	var best := Vector2(size / 2.0)
	var best_d := -1.0
	for attempt in 14:
		var p := Vector2(rng.randf_range(300, size.x - 300), rng.randf_range(300, size.y - 300))
		if has_nest and nest.grow(300).has_point(p):
			continue
		if maze and maze.blocked_circle(p, 60):
			continue
		var dmin := 1e9
		for t in tanks:
			if t.alive and t.team != team:
				dmin = minf(dmin, t.pos.distance_to(p))
		if dmin > best_d:
			best_d = dmin
			best = p
	return best


## Boss, Dominator, Mutterschiff oder Arena-Schließer.
func spawn_special(cls: String, p: Vector2, team: int, role: int) -> PEObj:
	var t := _new(PEObj.K.TANK)
	t.team = team
	t.role = role
	set_class(t, cls)
	t.name = PETanks.display_name(cls)
	t.level = 45
	t.pos = p
	t.prev_pos = p
	t.home = p
	t.born = time
	t.angle = rng.randf() * TAU
	t.prev_angle = t.angle
	t.stats = PackedInt32Array([3, 5, 5, 4, 5, 5, 4, 2])
	match role:
		PEObj.R.BOSS:
			t.radius = 70.0 if cls != "defender" else 85.0
			t.max_hp = 3000.0 if cls != "fallen_booster" else 2400.0
			t.dmg = 30.0
			t.mass = 60.0
			t.color = {"guardian": Color8(240, 120, 220), "summoner": Color8(255, 228, 107),
				"defender": Color8(245, 150, 95)}.get(cls, Color8(160, 160, 160))
			t.xp_value = BOSS_SCORE
			t.name = PETanks.display_name(cls)
		PEObj.R.DOMINATOR:
			t.radius = 62.0
			t.max_hp = 6000.0
			t.dmg = 20.0
			t.mass = 1e6
			t.color = NEUTRAL if team == 0 else team_color(team)
		PEObj.R.MOTHERSHIP:
			t.radius = 190.0
			t.max_hp = 7000.0
			t.dmg = 40.0
			t.mass = 400.0
			t.color = team_color(team)
			t.name = "Mutterschiff " + str(TEAM_NAMES.get(team, ""))
		PEObj.R.CLOSER:
			t.radius = 50.0
			t.max_hp = 1e9
			t.invuln = true
			t.dmg = 200.0
			t.mass = 200.0
			t.color = TEAM_COLORS[9]
	t.hp = t.max_hp
	tanks.append(t)
	return t


func spawn_bullet(owner: PEObj, p: Vector2, dir: Vector2, r: float, spd: float, hp: float, dmg: float,
		life: float, sub := PEObj.B.NORMAL) -> PEObj:
	var o := _new(PEObj.K.BULLET)
	o.owner = owner
	o.team = owner.team
	o.sub = sub
	o.pos = p
	o.prev_pos = p
	o.radius = r
	o.speed = spd
	o.vel = dir * spd
	o.angle = dir.angle()
	o.prev_angle = o.angle
	o.hp = hp
	o.max_hp = hp
	o.dmg = dmg
	o.life = life
	o.mass = r * r * 0.01
	o.color = owner.color
	return o


func spawn_trap(owner: PEObj, p: Vector2, dir: Vector2, r: float, spd: float, hp: float, dmg: float) -> PEObj:
	var o := _new(PEObj.K.TRAP)
	o.owner = owner
	o.team = owner.team
	o.pos = p
	o.prev_pos = p
	o.radius = r
	o.vel = dir * spd
	o.angle = dir.angle()
	o.prev_angle = o.angle
	o.spin = 0.0
	o.hp = hp
	o.max_hp = hp
	o.dmg = dmg
	o.life = TRAP_LIFE
	o.friction = 5.5
	o.mass = r * r * 0.03
	o.color = owner.color
	return o


func spawn_drone(owner: PEObj, p: Vector2, sub: int, team := -1) -> PEObj:
	var o := _new(PEObj.K.DRONE)
	o.owner = owner
	o.team = owner.team if owner else team
	o.sub = sub
	o.pos = p
	o.prev_pos = p
	o.color = owner.color if owner else team_color(o.team)
	if owner:
		o.angle = (p - owner.pos).angle()
		owner.drones += 1
	o.prev_angle = o.angle
	o.mass = 1.0
	if sub == PEObj.D.PROTECTOR:
		o.radius = 22.0
		o.hp = 1e9
		o.max_hp = 1e9
		o.invuln = true
		o.dmg = 120.0
		o.speed = 560.0
		o.mass = 50.0
	return o


func spawn_minion(owner: PEObj, p: Vector2) -> PEObj:
	var o := _new(PEObj.K.MINION)
	o.owner = owner
	o.team = owner.team
	o.pos = p
	o.prev_pos = p
	o.color = owner.color
	o.angle = (p - owner.pos).angle()
	o.prev_angle = o.angle
	o.radius = owner.radius * 0.5
	o.mass = 2.0
	o.reload = PackedFloat32Array([0.5])
	owner.drones += 1
	return o


# --- Klasse, Level, Werte ------------------------------------------------------------------

func set_class(t: PEObj, cls: String) -> void:
	t.cls = cls
	t.cdef = PETanks.info(cls)
	var n: int = t.cdef["barrels"].size()
	t.reload.resize(n)
	for i in n:
		t.reload[i] = 0.0
	var nt: int = t.cdef["turrets"].size()
	t.turret_angle.resize(nt)
	t.turret_reload.resize(nt)
	for i in nt:
		t.turret_angle[i] = t.angle
		t.turret_reload[i] = 0.0
	t.upgrade_skip = false
	if t.role <= PEObj.R.BOT:
		# Smasher können keine Kugelwerte haben: bereits vergebene Punkte zurückgeben
		for s in PETanks.STAT_COUNT:
			var mx := PETanks.stat_max(cls, s)
			if t.stats[s] > mx:
				t.points += t.stats[s] - mx
				t.stats[s] = mx
		_apply_level(t)


func _apply_level(t: PEObj) -> void:
	if t.role > PEObj.R.BOT:
		return
	var ratio := t.hp / t.max_hp if t.max_hp > 0 else 1.0
	t.radius = TANK_R * pow(1.01, t.level - 1)
	t.max_hp = (50.0 + 2.0 * (t.level - 1) + 20.0 * t.stats[1]) * float(t.cdef.get("hp", 1.0))
	t.hp = clampf(ratio, 0.0, 1.0) * t.max_hp
	t.dmg = (20.0 + 4.0 * t.stats[2]) * float(t.cdef.get("bodydmg", 1.0))
	t.mass = t.radius * t.radius / 625.0 * (1.5 if PETanks.is_smasher(t.cls) else 1.0)


func add_score(t: PEObj, amount: float) -> void:
	if t.role > PEObj.R.BOT:
		return
	t.score += amount
	var lv := PETanks.level_for_score(t.score)
	if lv > t.level:
		var old := t.level
		t.points += PETanks.points_for_level(lv) - PETanks.points_for_level(old)
		t.level = lv
		_apply_level(t)
		events.append(["levelup", t, old])


## Setzt Level und Punkte direkt (Bots beim Start, Wiedererscheinen, Sandbox).
func set_level(t: PEObj, lv: int) -> void:
	lv = clampi(lv, 1, PETanks.MAX_LEVEL)
	t.score = maxf(t.score, PETanks.score_for_level(lv))
	if lv <= t.level:
		return
	t.points += PETanks.points_for_level(lv) - PETanks.points_for_level(t.level)
	t.level = lv
	_apply_level(t)


## Einen Skillpunkt in Wert s stecken. Gibt true zurück, wenn es ging.
func add_stat(t: PEObj, s: int) -> bool:
	if t.points <= 0 or s < 0 or s >= PETanks.STAT_COUNT:
		return false
	if t.stats[s] >= PETanks.stat_max(t.cls, s):
		return false
	t.stats[s] += 1
	t.points -= 1
	if s == 1 or s == 2:
		_apply_level(t)
	return true


## Aufstieg in eine neue Klasse (nur erlaubte Ziele). Gibt true zurück, wenn es ging.
func upgrade(t: PEObj, cls: String) -> bool:
	if not cls in PETanks.upgrades(t.cls, t.level):
		return false
	set_class(t, cls)
	events.append(["evolve", t])
	return true


func speed_of(t: PEObj) -> float:
	return MOVE_SPEED * (1.0 + 0.07 * t.stats[7]) * pow(0.99, t.level - 1) * float(t.cdef.get("speed", 1.0))


func reload_time(t: PEObj) -> float:
	return BASE_RELOAD * pow(0.914, t.stats[6])


func bullet_speed(t: PEObj) -> float:
	return BULLET_SPEED * (1.0 + 0.1 * t.stats[3])


func bullet_hp(t: PEObj) -> float:
	return 8.0 + 6.0 * t.stats[4]


func bullet_dmg(t: PEObj) -> float:
	return 7.0 + 3.0 * t.stats[5]


func drone_limit(t: PEObj) -> int:
	var n: int = t.cdef.get("drones", 0)
	if t.cls == "necromancer":
		n += 2 * t.stats[6]
	return n


## Sichtfeld (Breite des sichtbaren Ausschnitts in Welteinheiten)
func view_width(t: PEObj) -> float:
	var f := 1.0 + (t.level - 1) * 0.006
	return 1600.0 * f * float(t.cdef.get("fov", 1.0))


# --- Schritt -------------------------------------------------------------------------------

func step(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	time += dt
	tick += 1
	_update_dying(dt)
	_respawns(dt)
	_spawn_shapes()
	_boss_timer(dt)
	_mode_rules(dt)
	# Steuerung und Waffen (neue Geschosse kommen ans Ende der Liste und bewegen sich erst im nächsten Takt)
	var n := objs.size()
	for i in n:
		var o := objs[i]
		o.prev_angle = o.angle
		if not o.alive:
			continue
		match o.kind:
			PEObj.K.TANK:
				if o.role != PEObj.R.PLAYER:
					PEBot.control(self, o, dt)
				_tank_move(o, dt)
				PEArms.update_tank(self, o, dt)
			PEObj.K.DRONE:
				PEArms.update_drone(self, o, dt)
			PEObj.K.MINION:
				PEArms.update_minion(self, o, dt)
			PEObj.K.BULLET:
				if o.sub != PEObj.B.NORMAL:
					PEArms.update_special_bullet(self, o, dt)
			PEObj.K.SHAPE:
				if o.sub == PEObj.S.CRASHER_S or o.sub == PEObj.S.CRASHER_L:
					_crasher(o, dt)
	_integrate(dt)
	_collide(dt)
	_cleanup()
	perf_step_us = Time.get_ticks_usec() - t0


func _tank_move(t: PEObj, dt: float) -> void:
	if t.shield > 0.0:
		t.shield -= dt
		if t.firing and t.age > 0.3:
			t.shield = 0.0
	t.age += dt
	var spd := speed_of(t) if t.role <= PEObj.R.BOT else MOVE_SPEED * float(t.cdef.get("speed", 1.0))
	var k := exp(-FRICTION * dt)
	t.vel = t.vel * k + t.move.limit_length(1.0) * spd * (1.0 - k)
	if t.auto_spin and t.role <= PEObj.R.BOT:
		t.aim = t.aim.rotated(1.4 * dt)
	t.angle = t.aim.angle()
	# Regeneration
	if t.role <= PEObj.R.BOT and t.hp < t.max_hp:
		t.calm_t += dt
		var rate := 0.025 + 0.011 * t.stats[0]
		if t.calm_t > HYPER_REGEN_AFTER:
			rate += 0.25
		t.hp = minf(t.max_hp, t.hp + t.max_hp * rate * dt)
	elif t.role == PEObj.R.DOMINATOR or t.role == PEObj.R.MOTHERSHIP or t.role == PEObj.R.BOSS:
		t.calm_t += dt
		if t.calm_t > 10.0:
			t.hp = minf(t.max_hp, t.hp + t.max_hp * 0.01 * dt)
	# Unsichtbarkeit (Stalker, Manager, Landmine)
	var inv: float = t.cdef.get("invis", 0.0)
	if inv > 0.0:
		if t.firing or t.move.length_squared() > 0.01:
			t.idle_t = 0.0
		else:
			t.idle_t += dt
		var target_alpha := 1.0 if t.idle_t < inv else 0.0
		t.alpha = move_toward(t.alpha, target_alpha, dt * (4.0 if target_alpha > t.alpha else 1.6))
	else:
		t.alpha = 1.0


func _crasher(o: PEObj, dt: float) -> void:
	o.seek_t -= dt
	if o.seek_t <= 0.0:
		o.seek_t = 0.3
		o.target = nearest_enemy_tank(o.pos, 0, 650.0)
	var desired := Vector2.ZERO
	if o.target and o.target.alive:
		desired = (o.target.pos - o.pos).normalized() * (300.0 if o.sub == PEObj.S.CRASHER_S else 250.0)
		o.angle = desired.angle()
	o.vel = o.vel.lerp(desired, 1.0 - exp(-2.5 * dt))
	if has_nest and not nest.grow(200).has_point(o.pos):
		o.vel += (nest.get_center() - o.pos).normalized() * 200.0 * dt


func _integrate(dt: float) -> void:
	var shape_k := exp(-SHAPE_FRICTION * dt)
	for o in objs:
		if not o.alive or o.sleeping:
			continue
		o.prev_pos = o.pos
		o.pos += o.vel * dt
		match o.kind:
			PEObj.K.BULLET:
				o.life -= dt
				if o.life <= 0.0:
					o.alive = false
					o.hp = 0.0
				elif maze and maze.blocked_point(o.pos):
					o.alive = false
					o.hp = 0.0
			PEObj.K.TRAP:
				o.vel *= exp(-o.friction * dt)
				o.life -= dt
				o.angle += o.spin * dt
				if o.life <= 0.0:
					o.alive = false
			PEObj.K.DRONE:
				if o.life > 0.0:
					o.life -= dt
					if o.life <= 0.0:
						o.alive = false
			PEObj.K.SHAPE:
				if o.sub == PEObj.S.CRASHER_S or o.sub == PEObj.S.CRASHER_L:
					pass
				else:
					o.vel *= shape_k
					if o.sub != PEObj.S.ALPHA and o.vel.length_squared() < 9.0:
						o.stuck_t += dt
						if o.stuck_t > 0.4:
							o.vel = Vector2.ZERO
							_sleep(o)
					else:
						o.stuck_t = 0.0
		if o.fade_in < 1.0:
			o.fade_in = minf(1.0, o.fade_in + dt * 3.0)
		if o.hit_t > 0.0:
			o.hit_t -= dt
		if o.kind != PEObj.K.BULLET:
			_bounds(o)


func _bounds(o: PEObj) -> void:
	if o.role == PEObj.R.DOMINATOR:
		return
	var r := o.radius
	# Weicher Rand: wer hinausragt, wird zurückgeschoben (höchstens 30 Einheiten tief)
	if o.pos.x < r:
		o.vel.x = maxf(o.vel.x, (r - o.pos.x) * 4.0)
		o.pos.x = maxf(o.pos.x, r - 30.0)
	elif o.pos.x > size.x - r:
		o.vel.x = minf(o.vel.x, (size.x - r - o.pos.x) * 4.0)
		o.pos.x = minf(o.pos.x, size.x - r + 30.0)
	if o.pos.y < r:
		o.vel.y = maxf(o.vel.y, (r - o.pos.y) * 4.0)
		o.pos.y = maxf(o.pos.y, r - 30.0)
	elif o.pos.y > size.y - r:
		o.vel.y = minf(o.vel.y, (size.y - r - o.pos.y) * 4.0)
		o.pos.y = minf(o.pos.y, size.y - r + 30.0)
	if maze:
		maze.resolve(o)


# --- Raster und Kollisionen --------------------------------------------------------------

func _cell_index(p: Vector2) -> int:
	var cx := clampi(int(p.x / CELL) + 1, 0, gw - 1)
	var cy := clampi(int(p.y / CELL) + 1, 0, gh - 1)
	return cy * gw + cx


## Form ruht: raus aus dem Takt (Liste `objs` wird beim Aufräumen gekürzt), rein ins feste Raster.
func _sleep(o: PEObj) -> void:
	if o.sleeping:
		return
	o.sleeping = true
	o.vel = Vector2.ZERO
	o.prev_pos = o.pos
	o.prev_angle = o.angle
	o.static_cell = _cell_index(o.pos)
	st_cells[o.static_cell].append(o)
	o.sleep_idx = sleepers.size()
	sleepers.append(o)


func _wake(o: PEObj) -> void:
	if not o.sleeping:
		return
	o.sleeping = false
	o.stuck_t = 0.0
	st_cells[o.static_cell].erase(o)
	o.static_cell = -1
	var last := sleepers[sleepers.size() - 1]
	sleepers[o.sleep_idx] = last
	last.sleep_idx = o.sleep_idx
	sleepers.resize(sleepers.size() - 1)
	o.sleep_idx = -1
	if not o.in_objs:
		objs.append(o)


func _collide(dt: float) -> void:
	for c in dyn_used:
		dyn_cells[c].clear()
	dyn_used.clear()
	var k := TICK_RATE * dt
	var n := objs.size()
	var inv := 1.0 / CELL
	var gx := gw - 1
	var gy := gh - 1
	for i in n:
		var a := objs[i]
		if not a.alive or a.sleeping:
			continue
		_stamp += 1
		var st := _stamp
		a.stamp = st
		var r := a.radius
		var ap := a.pos
		var abul := a.kind == PEObj.K.BULLET
		var ateam := a.team
		var fx := ap.x * inv + 1.0
		var fy := ap.y * inv + 1.0
		var rc := r * inv
		var x0 := clampi(int(fx - rc), 0, gx)
		var x1 := clampi(int(fx + rc), 0, gx)
		var y0 := clampi(int(fy - rc), 0, gy)
		var y1 := clampi(int(fy + rc), 0, gy)
		# Einfügen und gegen bereits Eingefügte prüfen (jedes Paar genau einmal)
		for y in range(y0, y1 + 1):
			var row := y * gw
			for x in range(x0, x1 + 1):
				var cell: Array = dyn_cells[row + x]
				if cell.is_empty():
					dyn_used.append(row + x)
				else:
					for b: PEObj in cell:
						if b.stamp == st:
							continue
						b.stamp = st
						if b.team == ateam and (abul or b.kind == PEObj.K.BULLET):
							continue
						var rr := r + b.radius
						if (b.pos - ap).length_squared() < rr * rr and b.alive:
							_pair(a, b, k, dt)
				cell.append(a)
		# Ruhende Formen (nur Mittelpunkt im Raster → Bereich um STATIC_R erweitert)
		if a.kind == PEObj.K.SHAPE and a.sub >= PEObj.S.CRASHER_S:
			continue
		rc = (r + STATIC_R) * inv
		x0 = clampi(int(fx - rc), 0, gx)
		x1 = clampi(int(fx + rc), 0, gx)
		y0 = clampi(int(fy - rc), 0, gy)
		y1 = clampi(int(fy + rc), 0, gy)
		for y in range(y0, y1 + 1):
			var row := y * gw
			for x in range(x0, x1 + 1):
				var cell: Array = st_cells[row + x]
				if cell.is_empty():
					continue
				for j in range(cell.size() - 1, -1, -1):
					var b: PEObj = cell[j]
					var rr := r + b.radius
					if (b.pos - ap).length_squared() < rr * rr:
						_pair(a, b, k, dt)


func _pair(a: PEObj, b: PEObj, k: float, dt: float) -> void:
	var d := b.pos - a.pos
	var rr := a.radius + b.radius
	var d2 := d.length_squared()
	if d2 >= rr * rr:
		return
	if a.team == b.team:
		# Gleiches Team (oder beide neutral): nur Abstoßen innerhalb von Gruppen
		var ka := a.kind
		var kb := b.kind
		if ka == PEObj.K.BULLET or kb == PEObj.K.BULLET:
			return
		if ka == kb or (ka == PEObj.K.DRONE and kb == PEObj.K.MINION) or (ka == PEObj.K.MINION and kb == PEObj.K.DRONE):
			if ka == PEObj.K.TANK and (a.role >= PEObj.R.DOMINATOR or b.role >= PEObj.R.DOMINATOR):
				return
			_push(a, b, d, d2, rr, dt, 0.6 if ka == PEObj.K.TANK else 1.0)
		return
	# Verschiedene Teams: Schaden und Abstoßen
	if a.shield > 0.0 or b.shield > 0.0:
		if a.kind != PEObj.K.BULLET and b.kind != PEObj.K.BULLET:
			_push(a, b, d, d2, rr, dt, 1.0)
		return
	var da := b.dmg * k
	var db := a.dmg * k
	if a.kind == PEObj.K.TANK and b.kind == PEObj.K.TANK:
		# Rammen zwischen Panzern ist im Vorbild stärker
		da *= 1.5
		db *= 1.5
	if not a.invuln:
		a.hp -= da
		a.hit_t = 0.08
		a.calm_t = 0.0
		a.last_hit = _credit(b)
		if a.sleeping:
			_wake(a)
	if not b.invuln:
		b.hp -= db
		b.hit_t = 0.08
		b.calm_t = 0.0
		b.last_hit = _credit(a)
		if b.sleeping:
			_wake(b)
	var abul := a.kind == PEObj.K.BULLET
	var bbul := b.kind == PEObj.K.BULLET
	if abul and bbul:
		return
	if abul:
		_knock(a, b, dt)
	elif bbul:
		_knock(b, a, dt)
	else:
		_push(a, b, d, d2, rr, dt, 1.0)


func _credit(o: PEObj) -> PEObj:
	if o.kind == PEObj.K.TANK:
		return o
	return o.owner if o.owner else o


func _push(a: PEObj, b: PEObj, d: Vector2, d2: float, rr: float, dt: float, strength: float) -> void:
	var dist := sqrt(d2)
	var nrm := d / dist if dist > 0.001 else Vector2.RIGHT
	var overlap := rr - dist
	var total := a.mass + b.mass
	var f := overlap * PUSH * dt * strength
	if a.sleeping:
		_wake(a)
	if b.sleeping:
		_wake(b)
	if a.role != PEObj.R.DOMINATOR and a.kind != PEObj.K.BULLET:
		a.vel -= nrm * f * (b.mass / total)
	if b.role != PEObj.R.DOMINATOR and b.kind != PEObj.K.BULLET:
		b.vel += nrm * f * (a.mass / total)


## Kugeln schieben, was sie treffen (Formen fliegen davon, Panzer werden leicht zurückgestoßen).
func _knock(bullet: PEObj, o: PEObj, dt: float) -> void:
	if o.role == PEObj.R.DOMINATOR or o.kind == PEObj.K.BULLET:
		return
	var dir := bullet.vel.normalized()
	var f := 1.0
	if o.kind == PEObj.K.TANK:
		f = 0.35
	o.vel += dir * minf(bullet.mass / o.mass, 3.0) * 900.0 * dt * f


## Tote Objekte entfernen, Belohnungen verteilen.
func _cleanup() -> void:
	var w := 0
	var n := objs.size()
	for i in n:
		var o := objs[i]
		if o.alive and o.hp <= 0.0 and not o.invuln:
			_kill(o)
		if o.alive:
			o.in_objs = not o.sleeping
			if o.sleeping:
				o.in_objs = false
			else:
				objs[w] = o
				w += 1
		else:
			o.in_objs = false
			_removed(o)
	# Was beim Aufräumen neu entstand (Necromancer-Drohnen, eroberte Dominatoren, Arena-Schließer), bleibt
	var extra := objs.size() - n
	for i in extra:
		objs[w + i] = objs[n + i]
	objs.resize(w + extra)
	var tw := 0
	for i in tanks.size():
		var t := tanks[i]
		if t.alive:
			tanks[tw] = t
			tw += 1
	tanks.resize(tw)


func _removed(o: PEObj) -> void:
	if o.sleeping:
		_wake(o)
	match o.kind:
		PEObj.K.DRONE, PEObj.K.MINION:
			if o.owner:
				o.owner.drones -= 1
		PEObj.K.SHAPE:
			var key := o.region * 10 + o.sub
			shape_count[key] = int(shape_count.get(key, 1)) - 1
	o.dying = DYING_TIME
	dying.append(o)


func _kill(o: PEObj) -> void:
	o.alive = false
	var killer := o.last_hit
	if killer == o:
		killer = null
	match o.kind:
		PEObj.K.SHAPE:
			if killer and killer.kind == PEObj.K.TANK and killer.alive:
				add_score(killer, o.xp_value)
				if killer.cls == "necromancer" and o.sub == PEObj.S.SQUARE and killer.drones < drone_limit(killer):
					var dr := spawn_drone(killer, o.pos, PEObj.D.NECRO)
					PEArms.setup_drone(self, killer, dr)
				if killer == player:
					events.append(["pop", o])
		PEObj.K.TANK:
			_tank_died(o, killer)
		_:
			pass


func _tank_died(t: PEObj, killer: PEObj) -> void:
	# Drohnen und Minions vergehen mit ihrem Panzer
	for o in objs:
		if o.owner == t and (o.kind == PEObj.K.DRONE or o.kind == PEObj.K.MINION):
			o.alive = false
	if killer and killer.kind == PEObj.K.TANK and killer.alive:
		var reward := 0.0
		match t.role:
			PEObj.R.PLAYER, PEObj.R.BOT:
				reward = minf(t.score, KILL_CAP)
			PEObj.R.BOSS:
				reward = BOSS_SCORE
		if reward > 0.0:
			add_score(killer, reward)
		if t.role <= PEObj.R.BOT:
			killer.kills += 1
	events.append(["death", t, killer])
	match t.role:
		PEObj.R.BOT:
			t.respawn_t = rng.randf_range(3.0, 7.0)
			dead_bots.append(t)
		PEObj.R.BOSS:
			if boss == t:
				boss = null
			boss_t = rng.randf_range(BOSS_INTERVAL.x, BOSS_INTERVAL.y)
		PEObj.R.DOMINATOR:
			_capture(t, killer)
		PEObj.R.MOTHERSHIP:
			if winner == 0:
				for m in motherships:
					if m != t and m.alive:
						_win(m.team)


func _update_dying(dt: float) -> void:
	var w := 0
	for i in dying.size():
		var o := dying[i]
		o.dying -= dt
		o.prev_pos = o.pos
		o.pos += o.vel * dt * 0.5
		if o.dying > 0.0:
			dying[w] = o
			w += 1
	dying.resize(w)


# --- Wiedererscheinen, Formen, Bosse ----------------------------------------------------

## Level nach dem Tod: die Hälfte, höchstens 22.
static func respawn_level(level: int) -> int:
	return clampi(level / 2, 1, 22)


func respawn_tank(t: PEObj) -> void:
	var lv := respawn_level(t.level)
	t.alive = true
	t.kills = 0
	t.drones = 0
	t.score = 0
	t.level = 1
	t.points = 0
	t.stats = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	t.vel = Vector2.ZERO
	t.last_hit = null
	t.hit_t = 0.0
	t.calm_t = 0.0
	t.alpha = 1.0
	t.idle_t = 0.0
	t.age = 0.0
	t.dying = 0.0
	t.born = time
	t.firing = false
	set_class(t, "tank")
	set_level(t, lv)
	t.hp = t.max_hp
	t.pos = spawn_point(t.team)
	t.prev_pos = t.pos
	t.shield = SHIELD_TIME
	if not t in objs:
		objs.append(t)
	t.in_objs = true
	tanks.append(t)


func _respawns(dt: float) -> void:
	if winner != 0:
		return
	var w := 0
	for i in dead_bots.size():
		var t := dead_bots[i]
		t.respawn_t -= dt
		if t.respawn_t <= 0.0:
			respawn_tank(t)
			PEBot.init_bot(self, t, false)
		else:
			dead_bots[w] = t
			w += 1
	dead_bots.resize(w)


func _spawn_shapes() -> void:
	if tick % 9 != 0:
		return
	for key: int in shape_target:
		var have := int(shape_count.get(key, 0))
		var want := int(shape_target[key])
		if have < want and rng.randf() < 0.35:
			spawn_shape(key % 10, key / 10)


func _boss_timer(dt: float) -> void:
	if mode in [Mode.DOMINATION, Mode.MOTHERSHIP, Mode.SANDBOX] or boss or not with_bots:
		return
	boss_t -= dt
	if boss_t <= 0.0:
		spawn_boss(BOSSES[rng.randi_range(0, BOSSES.size() - 1)])


func spawn_boss(cls: String) -> PEObj:
	var p := Vector2.ZERO
	for attempt in 20:
		p = Vector2(rng.randf_range(600, size.x - 600), rng.randf_range(600, size.y - 600))
		if _in_base(p, 600) < 0 and not (maze and maze.blocked_circle(p, 120)):
			break
	boss = spawn_special(cls, p, 0, PEObj.R.BOSS)
	events.append(["boss", boss])
	return boss


# --- Modusregeln ----------------------------------------------------------------------------

func _mode_rules(dt: float) -> void:
	if winner != 0:
		closing_t += dt
	# Basen: feindliche Panzer in einer Basis bekommen Schaden durch die Schutzdrohnen (PEArms)


func _capture(d: PEObj, killer: PEObj) -> void:
	var new_team := 0
	if killer and killer.team in teams:
		new_team = killer.team
	elif d.team != 0:
		new_team = 0
	var nd := spawn_special(d.cls, d.home, new_team, PEObj.R.DOMINATOR)
	nd.angle = d.angle
	nd.prev_angle = d.angle
	var idx := dominators.find(d)
	if idx >= 0:
		dominators[idx] = nd
	events.append(["capture", nd, new_team])
	if new_team != 0 and winner == 0:
		var all := true
		for x in dominators:
			if x.team != new_team:
				all = false
		if all:
			_win(new_team)


func _win(team: int) -> void:
	winner = team
	closing_t = 0.0
	events.append(["win", team])
	# Arena-Schließer kommen von den Rändern
	for i in 6:
		var p := Vector2(size.x * (0.15 + 0.14 * i), 60.0 if i % 2 == 0 else size.y - 60.0)
		var c := spawn_special("closer", p, 9, PEObj.R.CLOSER)
		c.shield = 0.0


# --- Abfragen ------------------------------------------------------------------------------

## Nächster feindlicher Panzer in Reichweite (unsichtbare und geschützte zählen nicht).
func nearest_enemy_tank(p: Vector2, team: int, rng_max: float, any_role := true) -> PEObj:
	var best: PEObj = null
	var bd := rng_max * rng_max
	for t in tanks:
		if not t.alive or t.team == team or t.alpha < 0.3 or t.role == PEObj.R.CLOSER:
			continue
		if team == 0 and t.role > PEObj.R.BOT:
			continue
		if not any_role and t.role > PEObj.R.BOT:
			continue
		var d2 := t.pos.distance_squared_to(p) - t.radius * t.radius
		if d2 < bd:
			bd = d2
			best = t
	return best


## Objekte im Umkreis (bewegliche aus dem Raster des letzten Takts, ruhende Formen).
func query(p: Vector2, r: float, out: Array[PEObj]) -> void:
	out.clear()
	_stamp += 1
	var st := _stamp
	var x0 := clampi(int((p.x - r - STATIC_R) / CELL) + 1, 0, gw - 1)
	var x1 := clampi(int((p.x + r + STATIC_R) / CELL) + 1, 0, gw - 1)
	var y0 := clampi(int((p.y - r - STATIC_R) / CELL) + 1, 0, gh - 1)
	var y1 := clampi(int((p.y + r + STATIC_R) / CELL) + 1, 0, gh - 1)
	var r2 := r * r
	for y in range(y0, y1 + 1):
		var row := y * gw
		for x in range(x0, x1 + 1):
			for o: PEObj in dyn_cells[row + x]:
				if o.stamp != st and o.alive:
					o.stamp = st
					if o.pos.distance_squared_to(p) <= r2:
						out.append(o)
			for o: PEObj in st_cells[row + x]:
				if o.stamp != st:
					o.stamp = st
					if o.pos.distance_squared_to(p) <= r2:
						out.append(o)


## Nächstes Ziel für Autotürme und selbstständige Drohnen: Panzer vor Drohnen/Minions vor Formen.
func nearest_target(p: Vector2, team: int, r: float, buf: Array[PEObj]) -> PEObj:
	var t := nearest_enemy_tank(p, team, r)
	if t:
		return t
	query(p, r, buf)
	var best: PEObj = null
	var bd := 1e18
	var best_prio := 9
	for o in buf:
		if o.team == team or not o.alive or o.invuln:
			continue
		var prio := 9
		match o.kind:
			PEObj.K.DRONE, PEObj.K.MINION:
				prio = 1
			PEObj.K.SHAPE:
				prio = 2
			PEObj.K.TANK:
				prio = 0
			_:
				continue
		if team == 0 and o.kind == PEObj.K.SHAPE:
			continue
		var d2 := o.pos.distance_squared_to(p)
		if prio < best_prio or (prio == best_prio and d2 < bd):
			best_prio = prio
			bd = d2
			best = o
	return best


func team_of_point(p: Vector2) -> int:
	var i := _in_base(p)
	return int(bases[i]["team"]) if i >= 0 else 0


## Rangliste: Spieler und Bots nach Punkten.
func leaderboard(n := 10) -> Array[PEObj]:
	var list: Array[PEObj] = []
	for t in tanks:
		if t.alive and t.role <= PEObj.R.BOT:
			list.append(t)
	list.sort_custom(func(a: PEObj, b: PEObj) -> bool: return a.score > b.score)
	if list.size() > n:
		list.resize(n)
	return list
