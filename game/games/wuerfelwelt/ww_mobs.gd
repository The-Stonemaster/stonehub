class_name WWMobs
extends Node3D
## Freundliche Tiere: Schaf, Kuh, Huhn, Schwein – eigene Designs aus Quadern.
##
## Verhalten: herumlaufen und stehen bleiben; mit dem passenden Futter in der Hand folgen sie dem
## Spieler (Anlocken); zwei gefütterte Tiere derselben Art bekommen ein Junges (danach 5 Min. Pause),
## Junge wachsen in 10 Min. heran (Füttern beschleunigt). Schafe lassen sich scheren (Wolle wächst nach,
## wenn sie Gras fressen), Kühe melken (Eimer), Hühner legen Eier. Geschlagen fliehen sie; besiegt
## lassen sie Fleisch fallen. Keine Feinde.
##
## Tiere gehören zu ihrem Chunk: beim Entladen werden sie mit dem Chunk gespeichert, beim Laden erzeugt.
## Bewegt werden nur Tiere in der Nähe des Spielers (spart Rechenzeit).

const B := preload("ww_blocks.gd")
const ACTIVE_DIST := 48.0
const VISIBLE_DIST := 72.0
const GROW_TIME := 600.0
const BREED_COOLDOWN := 300.0
const LOVE_TIME := 30.0
const MAX_NEAR := 60          ## mehr Tiere im Umkreis → keine Zucht mehr

const TYPES := {
	"schaf": {"name": "Schaf", "hp": 8, "speed": 1.15, "food": "weizen", "meat": "rohes_hammelfleisch", "hw": 0.45, "h": 1.25},
	"kuh": {"name": "Kuh", "hp": 10, "speed": 1.0, "food": "weizen", "meat": "rohes_rindfleisch", "hw": 0.45, "h": 1.4},
	"huhn": {"name": "Huhn", "hp": 4, "speed": 1.25, "food": "samen", "meat": "rohes_haehnchen", "hw": 0.22, "h": 0.7},
	"schwein": {"name": "Schwein", "hp": 10, "speed": 1.1, "food": "karotte", "meat": "rohes_schweinefleisch", "hw": 0.45, "h": 0.9},
}

const ANIMAL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform float light = 1.0;
uniform float flash = 0.0;
uniform vec3 fog_color : source_color = vec3(0.6, 0.75, 0.95);
uniform float fog_near = 60.0;
uniform float fog_far = 100.0;
varying float v_fog;
varying float v_shade;
void vertex() {
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_shade = 0.62 + 0.38 * max(n.y, 0.0) + 0.12 * abs(n.z) - 0.18 * max(-n.y, 0.0);
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_fog = clamp((length(vp) - fog_near) / max(fog_far - fog_near, 0.01), 0.0, 1.0);
}
void fragment() {
	vec3 c = COLOR.rgb * light * v_shade;
	c = mix(c, vec3(0.95, 0.15, 0.1), flash * 0.6);
	ALBEDO = mix(c, fog_color, v_fog);
}
"""

var world: WWWorld
var game: Node
var animals: Array = []
var rng := RandomNumberGenerator.new()
var _shader: Shader
var _mesh_cache := {}


class Animal extends RefCounted:
	var kind := "schaf"
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var hp := 8
	var age := 999999.0       ## Sekunden; < GROW_TIME = Jungtier
	var color := 0            ## Schaf: Wollfarbe (0 weiß, 1 grau, 2 braun, 3 schwarz)
	var sheared := false
	var love := 0.0
	var cooldown := 0.0
	var egg_t := 400.0
	var on_ground := false
	var target := Vector3.ZERO
	var has_target := false
	var think := 0.0
	var panic := 0.0
	var flash := 0.0
	var eat_t := 0.0
	var walk := 0.0
	var head_pitch := 0.0
	var head_yaw := 0.0
	var node: Node3D
	var mat: ShaderMaterial
	var parts := {}
	var extra := {}           ## Unbekanntes aus neueren Versionen

	func baby() -> bool:
		return age < WWMobs.GROW_TIME


func setup(p_world: WWWorld, p_game: Node) -> void:
	world = p_world
	game = p_game
	rng.randomize()
	_shader = Shader.new()
	_shader.code = ANIMAL_SHADER
	world.chunk_loaded.connect(_on_chunk_loaded)
	world.chunk_unloading.connect(_on_chunk_unloading)
	world.mobs_provider = mobs_in_chunk


# --- Laden / Speichern -------------------------------------------------------------------------

func _on_chunk_loaded(key: Vector2i) -> void:
	var c: WWChunk = world.chunks.get(key)
	if c == null or c.mobs.is_empty():
		return
	for d in c.mobs:
		if typeof(d) == TYPE_DICTIONARY:
			spawn_from(d)
	c.mobs = []


func _on_chunk_unloading(key: Vector2i) -> void:
	var i := 0
	while i < animals.size():
		var a: Animal = animals[i]
		if _key_of(a.pos) == key:
			a.node.queue_free()
			animals.remove_at(i)
		else:
			i += 1


func _key_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)


func mobs_in_chunk(key: Vector2i) -> Array:
	var out := []
	for a: Animal in animals:
		if _key_of(a.pos) == key:
			out.append(to_dict(a))
	return out


func to_dict(a: Animal) -> Dictionary:
	var d := a.extra.duplicate()
	d["art"] = a.kind
	d["x"] = a.pos.x
	d["y"] = a.pos.y
	d["z"] = a.pos.z
	d["blick"] = a.yaw
	d["leben"] = a.hp
	d["alter"] = a.age
	d["farbe"] = a.color
	d["geschoren"] = a.sheared
	d["pause"] = a.cooldown
	d["ei"] = a.egg_t
	return d


func spawn_from(d: Dictionary) -> Animal:
	var kind := str(d.get("art", ""))
	if not TYPES.has(kind):
		return null
	var a := Animal.new()
	a.kind = kind
	a.pos = Vector3(float(d.get("x", 0.0)), float(d.get("y", 64.0)), float(d.get("z", 0.0)))
	a.prev = a.pos
	a.yaw = float(d.get("blick", rng.randf() * TAU))
	a.hp = clampi(int(d.get("leben", TYPES[kind]["hp"])), 1, int(TYPES[kind]["hp"]))
	a.age = float(d.get("alter", 999999.0))
	var col := int(d.get("farbe", 0))
	if kind == "schaf" and not d.has("alter"):
		# neue Herde: Wollfarbe aus der Zufallszahl 0–99
		col = 0 if col < 80 else (1 if col < 88 else (2 if col < 95 else 3))
	a.color = clampi(col, 0, 3)
	a.sheared = bool(d.get("geschoren", false))
	a.cooldown = float(d.get("pause", 0.0))
	a.egg_t = float(d.get("ei", rng.randf_range(300.0, 600.0)))
	for k in d:
		if not str(k) in ["art", "x", "y", "z", "blick", "leben", "alter", "farbe", "geschoren", "pause", "ei"]:
			a.extra[k] = d[k]
	_build_node(a)
	animals.append(a)
	return a


func spawn(kind: String, p: Vector3, baby := false) -> Animal:
	var d := {"art": kind, "x": p.x, "y": p.y, "z": p.z, "alter": 0.0 if baby else 999999.0,
		"farbe": 0}
	return spawn_from(d)


# --- Takt --------------------------------------------------------------------------------------

func step(dt: float, player: WWPlayer, held_id: String) -> void:
	var pp := player.pos
	var near := 0
	for a: Animal in animals:
		if a.pos.distance_squared_to(pp) < ACTIVE_DIST * ACTIVE_DIST:
			near += 1
	var i := 0
	while i < animals.size():
		var a: Animal = animals[i]
		var d2 := a.pos.distance_squared_to(pp)
		a.prev = a.pos
		if d2 > ACTIVE_DIST * ACTIVE_DIST or not world.is_ready_at(floori(a.pos.x), floori(a.pos.z)):
			i += 1
			continue
		_think(a, dt, player, held_id, near)
		_physics(a, dt)
		if a.pos.y < -20.0:
			a.node.queue_free()
			animals.remove_at(i)
			continue
		i += 1


func _think(a: Animal, dt: float, player: WWPlayer, held_id: String, near: int) -> void:
	var t: Dictionary = TYPES[a.kind]
	a.age += dt
	a.cooldown = maxf(0.0, a.cooldown - dt)
	a.love = maxf(0.0, a.love - dt)
	a.panic = maxf(0.0, a.panic - dt)
	a.flash = maxf(0.0, a.flash - dt * 3.0)
	a.think -= dt
	var speed: float = t["speed"]
	var goal := Vector3.ZERO
	var go := false
	var to_player := player.pos - a.pos
	var lured: bool = held_id == t["food"] and to_player.length() < 9.0 and a.panic <= 0.0 and not player.dead
	a.head_yaw = 0.0
	a.head_pitch = lerpf(a.head_pitch, 0.0, 1.0 - exp(-6.0 * dt))
	if a.panic > 0.0:
		if a.think <= 0.0 or not a.has_target:
			var away := Vector3(a.pos.x - player.pos.x, 0, a.pos.z - player.pos.z).normalized()
			away = away.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8))
			a.target = a.pos + away * 8.0
			a.has_target = true
			a.think = 1.0
		goal = a.target
		go = true
		speed *= 2.1
	elif a.love > 0.0:
		var partner := _partner(a, near)
		if partner != null:
			goal = partner.pos
			go = a.pos.distance_to(partner.pos) > 1.3
			if not go:
				_breed(a, partner)
		elif lured:
			goal = player.pos
			go = to_player.length() > 2.2
	elif lured:
		goal = player.pos
		go = to_player.length() > 2.2
		# Kopf zum Spieler drehen
		var want := atan2(-to_player.x, -to_player.z)
		a.head_yaw = clampf(wrapf(want - a.yaw, -PI, PI), -0.9, 0.9)
		a.head_pitch = clampf(atan2(to_player.y + 1.0, Vector2(to_player.x, to_player.z).length()), -0.5, 0.6)
	else:
		if a.think <= 0.0:
			a.think = rng.randf_range(3.0, 9.0)
			if rng.randf() < 0.55:
				var ang := rng.randf() * TAU
				a.target = a.pos + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(3.0, 8.0)
				a.has_target = true
			else:
				a.has_target = false
				# Schaf frisst Gras (Wolle wächst nach)
				if a.kind == "schaf" and a.sheared and rng.randf() < 0.5:
					var below := Vector3i(floori(a.pos.x), floori(a.pos.y) - 1, floori(a.pos.z))
					if world.get_blockv(below) == B.GRASS:
						a.eat_t = 1.6
		if a.has_target:
			goal = a.target
			go = Vector2(goal.x - a.pos.x, goal.z - a.pos.z).length() > 0.6
			if not go:
				a.has_target = false
	if a.eat_t > 0.0:
		a.eat_t -= dt
		go = false
		a.head_pitch = lerpf(a.head_pitch, -0.9, 1.0 - exp(-8.0 * dt))
		if a.eat_t <= 0.0:
			var below := Vector3i(floori(a.pos.x), floori(a.pos.y) - 1, floori(a.pos.z))
			if world.get_blockv(below) == B.GRASS:
				world.set_blockv(below, B.DIRT)
				a.sheared = false
				_rebuild(a)
	# Huhn legt Eier
	if a.kind == "huhn" and not a.baby():
		a.egg_t -= dt
		if a.egg_t <= 0.0:
			a.egg_t = rng.randf_range(300.0, 600.0)
			game.spawn_drop(a.pos + Vector3(0, 0.3, 0), "ei", 1, 0)
			game.sfx_at("ww_egg", a.pos)
	# Bewegung zum Ziel
	if a.baby():
		speed *= 1.2
	if go:
		var dir := Vector3(goal.x - a.pos.x, 0, goal.z - a.pos.z)
		if dir.length() > 0.01:
			dir = dir.normalized()
			var want := atan2(-dir.x, -dir.z)
			a.yaw = lerp_angle(a.yaw, want, 1.0 - exp(-6.0 * dt))
			var k := 1.0 - exp(-8.0 * dt)
			a.vel.x = lerpf(a.vel.x, dir.x * speed, k)
			a.vel.z = lerpf(a.vel.z, dir.z * speed, k)
	else:
		var k := 1.0 - exp(-10.0 * dt)
		a.vel.x = lerpf(a.vel.x, 0.0, k)
		a.vel.z = lerpf(a.vel.z, 0.0, k)


func _partner(a: Animal, near: int) -> Animal:
	if near >= MAX_NEAR:
		return null
	var best: Animal = null
	var bd := 64.0
	for b: Animal in animals:
		if b == a or b.kind != a.kind or b.love <= 0.0 or b.baby():
			continue
		var d := a.pos.distance_squared_to(b.pos)
		if d < bd:
			bd = d
			best = b
	return best


func _breed(a: Animal, b: Animal) -> void:
	a.love = 0.0
	b.love = 0.0
	a.cooldown = BREED_COOLDOWN
	b.cooldown = BREED_COOLDOWN
	var child := spawn(a.kind, (a.pos + b.pos) * 0.5 + Vector3(0, 0.1, 0), true)
	if child != null and a.kind == "schaf":
		child.color = a.color if rng.randf() < 0.5 else b.color
		_rebuild(child)
	game.particles.hearts((a.pos + b.pos) * 0.5 + Vector3(0, 1.0, 0))
	game.sfx_at(_voice(a.kind), a.pos)


func _physics(a: Animal, dt: float) -> void:
	var t: Dictionary = TYPES[a.kind]
	var scale := _scale(a)
	var hw: float = t["hw"] * scale
	var h: float = t["h"] * scale
	var in_water := B.is_water(world.get_block(floori(a.pos.x), floori(a.pos.y + 0.3), floori(a.pos.z)))
	if in_water:
		a.vel.y = minf(a.vel.y + 14.0 * dt, 1.6)  # schwimmt oben
	else:
		var g := 30.0
		if a.kind == "huhn" and a.vel.y < 0.0:
			g = 12.0       # flattert
			a.vel.y = maxf(a.vel.y, -3.0)
		a.vel.y = maxf(a.vel.y - g * dt, -40.0)
	a.on_ground = false
	if _axis(a, 1, a.vel.y * dt, hw, h):
		if a.vel.y < 0.0:
			a.on_ground = true
		a.vel.y = 0.0
	var bx := _axis(a, 0, a.vel.x * dt, hw, h)
	var bz := _axis(a, 2, a.vel.z * dt, hw, h)
	# gegen eine Stufe gelaufen → springen
	if (bx or bz) and (a.on_ground or in_water):
		a.vel.y = 7.8
		a.think = minf(a.think, 2.0)
	var moved := Vector2(a.vel.x, a.vel.z).length()
	a.walk += moved * dt * 5.0


func _scale(a: Animal) -> float:
	return 0.55 + 0.45 * clampf(a.age / GROW_TIME, 0.0, 1.0) if a.baby() else 1.0


func _axis(a: Animal, ax: int, d: float, hw: float, h: float) -> bool:
	if d == 0.0:
		return false
	a.pos[ax] += d
	var mn := a.pos - Vector3(hw, 0, hw)
	var mx := a.pos + Vector3(hw, h, hw)
	var hit := false
	for x in range(floori(mn.x), floori(mx.x - 0.0001) + 1):
		for y in range(floori(mn.y), floori(mx.y - 0.0001) + 1):
			for z in range(floori(mn.z), floori(mx.z - 0.0001) + 1):
				if B.SOLID[world.get_block(x, y, z, B.STONE)] == 0:
					continue
				hit = true
				var cell := Vector3(x, y, z)
				var ep := h if ax == 1 else hw
				var en := 0.0 if ax == 1 else hw
				if d > 0.0:
					a.pos[ax] = minf(a.pos[ax], cell[ax] - ep - 0.0001)
				else:
					a.pos[ax] = maxf(a.pos[ax], cell[ax] + 1.0 + en + 0.0001)
	return hit


## Darstellung (jedes Bild): Lage zwischen den Takten, Laufen, Kopf, Licht
func update_view(fraction: float, cam_pos: Vector3) -> void:
	for a: Animal in animals:
		var p := a.prev.lerp(a.pos, fraction)
		var d2 := p.distance_squared_to(cam_pos)
		var vis := d2 < VISIBLE_DIST * VISIBLE_DIST
		a.node.visible = vis
		if not vis:
			continue
		a.node.position = p
		a.node.rotation.y = a.yaw
		var s := _scale(a)
		a.node.scale = Vector3(s, s, s)
		var swing := sin(a.walk) * minf(Vector2(a.vel.x, a.vel.z).length() * 0.5, 0.7)
		for k in ["leg0", "leg3"]:
			if a.parts.has(k):
				(a.parts[k] as Node3D).rotation.x = swing
		for k in ["leg1", "leg2"]:
			if a.parts.has(k):
				(a.parts[k] as Node3D).rotation.x = -swing
		if a.parts.has("head"):
			var hd: Node3D = a.parts["head"]
			hd.rotation = Vector3(a.head_pitch, a.head_yaw, 0)
			if a.baby():
				hd.scale = Vector3(1.3, 1.3, 1.3)
			else:
				hd.scale = Vector3.ONE
		if a.kind == "huhn" and a.parts.has("wingl"):
			var flap := 0.0 if a.on_ground else sin(Time.get_ticks_msec() * 0.03) * 0.7 + 0.7
			(a.parts["wingl"] as Node3D).rotation.z = -flap
			(a.parts["wingr"] as Node3D).rotation.z = flap
		var light := world.brightness_at(p + Vector3(0, 0.6, 0))
		a.mat.set_shader_parameter("light", light)
		a.mat.set_shader_parameter("flash", a.flash)


func set_fog(col: Color, near: float, far: float) -> void:
	for a: Animal in animals:
		a.mat.set_shader_parameter("fog_color", col)
		a.mat.set_shader_parameter("fog_near", near)
		a.mat.set_shader_parameter("fog_far", far)


# --- Wechselwirkung ----------------------------------------------------------------------------

## Tier im Blick (Strahl gegen die Quader). Gibt [Tier, Entfernung] oder [] zurück.
func raycast(origin: Vector3, dir: Vector3, max_dist: float) -> Array:
	var best: Animal = null
	var bt := max_dist
	for a: Animal in animals:
		if a.pos.distance_squared_to(origin) > (max_dist + 2.0) * (max_dist + 2.0):
			continue
		var t: Dictionary = TYPES[a.kind]
		var s := _scale(a)
		var mn := a.pos - Vector3(t["hw"] * s, 0, t["hw"] * s)
		var mx := a.pos + Vector3(t["hw"] * s, t["h"] * s, t["hw"] * s)
		var hit := _ray_box(origin, dir, mn, mx)
		if hit >= 0.0 and hit < bt:
			bt = hit
			best = a
	return [best, bt] if best != null else []


static func _ray_box(o: Vector3, d: Vector3, mn: Vector3, mx: Vector3) -> float:
	var t0 := -INF
	var t1 := INF
	for i in 3:
		if absf(d[i]) < 1e-8:
			if o[i] < mn[i] or o[i] > mx[i]:
				return -1.0
			continue
		var a := (mn[i] - o[i]) / d[i]
		var b := (mx[i] - o[i]) / d[i]
		if a > b:
			var tmp := a
			a = b
			b = tmp
		t0 = maxf(t0, a)
		t1 = minf(t1, b)
		if t0 > t1:
			return -1.0
	if t1 < 0.0:
		return -1.0
	return maxf(t0, 0.0)


## Benutzen (LT) mit einem Gegenstand. Gibt eine Aktion zurück: "" (nichts), "fuettern", "scheren",
## "melken" – das Hauptspiel verbraucht dann Futter, nutzt die Schere ab bzw. füllt den Eimer.
func use(a: Animal, held_id: String) -> String:
	var t: Dictionary = TYPES[a.kind]
	if held_id == t["food"]:
		if a.baby():
			a.age += GROW_TIME * 0.1
			game.particles.hearts(a.pos + Vector3(0, 0.8, 0), 2)
			return "fuettern"
		if a.cooldown <= 0.0 and a.love <= 0.0:
			a.love = LOVE_TIME
			game.particles.hearts(a.pos + Vector3(0, 1.2, 0))
			game.sfx_at(_voice(a.kind), a.pos)
			return "fuettern"
		return ""
	if a.kind == "schaf" and held_id == "schere" and not a.sheared and not a.baby():
		a.sheared = true
		_rebuild(a)
		var wool: String = ["wolle_weiss", "wolle_grau", "wolle_braun", "wolle_schwarz"][a.color]
		game.spawn_drop(a.pos + Vector3(0, 1.0, 0), wool, rng.randi_range(1, 3), 0)
		game.sfx_at("ww_shear", a.pos)
		return "scheren"
	if a.kind == "kuh" and held_id == "eimer" and not a.baby():
		game.sfx_at("ww_milk", a.pos)
		return "melken"
	return ""


## Schlag (RT). damage: Schaden je nach Werkzeug.
func hit(a: Animal, damage: int, from: Vector3) -> void:
	a.hp -= damage
	a.flash = 1.0
	a.panic = 5.0
	a.has_target = false
	var push := Vector3(a.pos.x - from.x, 0, a.pos.z - from.z).normalized() * 5.0
	a.vel += push + Vector3(0, 5.0, 0)
	game.sfx_at(_voice(a.kind), a.pos, 1.25)
	if a.hp <= 0:
		_die(a)


func _die(a: Animal) -> void:
	var t: Dictionary = TYPES[a.kind]
	if not a.baby():
		game.spawn_drop(a.pos + Vector3(0, 0.5, 0), t["meat"], rng.randi_range(1, 3), 0)
		if a.kind == "schaf" and not a.sheared:
			game.spawn_drop(a.pos + Vector3(0, 0.6, 0), ["wolle_weiss", "wolle_grau", "wolle_braun", "wolle_schwarz"][a.color], 1, 0)
	game.particles.poof(a.pos + Vector3(0, 0.5, 0))
	game.sfx_at("ww_poof", a.pos)
	a.node.queue_free()
	animals.erase(a)


static func _voice(kind: String) -> String:
	return "ww_" + kind


## Zufällig ein Laut eines nahen Tiers (vom Hauptspiel ab und zu aufgerufen)
func ambient(cam: Vector3) -> void:
	if animals.is_empty():
		return
	var a: Animal = animals[rng.randi_range(0, animals.size() - 1)]
	if a.pos.distance_to(cam) < 20.0:
		game.sfx_at(_voice(a.kind), a.pos, 1.3 if a.baby() else 1.0)


# --- Modelle -----------------------------------------------------------------------------------

func _build_node(a: Animal) -> void:
	a.mat = ShaderMaterial.new()
	a.mat.shader = _shader
	a.node = Node3D.new()
	a.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(a.node)
	_assemble(a)


func _rebuild(a: Animal) -> void:
	for c in a.node.get_children():
		c.queue_free()
	a.parts.clear()
	_assemble(a)


## Quader mit Eckfarben: c = Grundfarbe, oben etwas heller
static func _box(st: SurfaceTool, mn: Vector3, mx: Vector3, c: Color) -> void:
	var faces := [
		[Vector3(0, 1, 0), [Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z)]],
		[Vector3(0, -1, 0), [Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mn.y, mn.z)]],
		[Vector3(1, 0, 0), [Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z)]],
		[Vector3(-1, 0, 0), [Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mn.y, mx.z)]],
		[Vector3(0, 0, 1), [Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mn.y, mx.z)]],
		[Vector3(0, 0, -1), [Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z)]],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var v: Array = f[1]
		var col := c.lightened(0.08) if n.y > 0.5 else c
		st.set_normal(n)
		st.set_color(col)
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[i])


func _part(a: Animal, name: String, pivot: Vector3, boxes: Array) -> Node3D:
	var key := "%s_%s_%d_%s_%s" % [a.kind, name, a.color, str(a.sheared), str(boxes.size())]
	var mesh: ArrayMesh = _mesh_cache.get(key)
	if mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b in boxes:
			_box(st, (b[0] as Vector3) - pivot, (b[1] as Vector3) - pivot, b[2])
		mesh = st.commit()
		_mesh_cache[key] = mesh
	var pv := Node3D.new()
	pv.position = pivot
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = a.mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pv.add_child(mi)
	a.node.add_child(pv)
	a.parts[name] = pv
	return pv


## Baut das Tier aus Quadern (Maße in Blöcken, vorne = −z). Eigene Designs.
func _assemble(a: Animal) -> void:
	var px := 1.0 / 16.0
	match a.kind:
		"schaf":
			var wool: Color = [Color8(238, 232, 218), Color8(150, 150, 154), Color8(116, 82, 56), Color8(46, 42, 48)][a.color]
			var face := Color8(74, 59, 50)
			var horn := Color8(214, 196, 160)
			var leg := Color8(66, 52, 44)
			if a.sheared:
				_part(a, "body", Vector3(0, 0.7, 0), [[Vector3(-0.32, 0.46, -0.48), Vector3(0.32, 0.92, 0.48), Color8(214, 184, 160)]])
			else:
				_part(a, "body", Vector3(0, 0.7, 0), [[Vector3(-0.45, 0.42, -0.58), Vector3(0.45, 1.16, 0.58), wool],
					[Vector3(-0.38, 1.16, -0.44), Vector3(0.38, 1.24, 0.44), wool]])
			var head := [[Vector3(-0.22, 0.82, -0.86), Vector3(0.22, 1.24, -0.5), face],
				[Vector3(-0.24, 1.16, -0.8), Vector3(0.24, 1.32, -0.54), wool if not a.sheared else face],
				[Vector3(-0.3, 1.02, -0.68), Vector3(-0.22, 1.18, -0.56), horn], [Vector3(0.22, 1.02, -0.68), Vector3(0.3, 1.18, -0.56), horn],
				[Vector3(-0.32, 0.96, -0.62), Vector3(-0.26, 1.04, -0.52), horn], [Vector3(0.26, 0.96, -0.62), Vector3(0.32, 1.04, -0.52), horn],
				[Vector3(-0.16, 1.06, -0.875), Vector3(-0.07, 1.13, -0.86), Color8(250, 250, 240)],
				[Vector3(0.07, 1.06, -0.875), Vector3(0.16, 1.13, -0.86), Color8(250, 250, 240)],
				[Vector3(-0.13, 1.06, -0.88), Vector3(-0.08, 1.11, -0.87), Color8(20, 18, 16)],
				[Vector3(0.08, 1.06, -0.88), Vector3(0.13, 1.11, -0.87), Color8(20, 18, 16)]]
			_part(a, "head", Vector3(0, 1.0, -0.55), head)
			_legs(a, 0.26, 0.4, 0.46, 0.1, leg)
		"kuh":
			var fur := Color8(160, 88, 46)
			var dark := Color8(124, 66, 34)
			_part(a, "body", Vector3(0, 0.9, 0), [[Vector3(-0.47, 0.58, -0.72), Vector3(0.47, 1.36, 0.72), fur],
				[Vector3(-0.5, 0.62, -0.6), Vector3(0.5, 1.2, 0.5), dark], [Vector3(-0.05, 1.0, 0.72), Vector3(0.05, 1.3, 0.78), dark]])
			_part(a, "head", Vector3(0, 1.15, -0.72), [[Vector3(-0.3, 0.92, -1.18), Vector3(0.3, 1.42, -0.72), fur],
				[Vector3(-0.32, 1.18, -1.22), Vector3(0.32, 1.44, -0.9), dark],
				[Vector3(-0.2, 0.92, -1.26), Vector3(0.2, 1.1, -1.12), Color8(214, 160, 138)],
				[Vector3(-0.12, 0.98, -1.27), Vector3(-0.06, 1.04, -1.26), Color8(60, 30, 26)],
				[Vector3(0.06, 0.98, -1.27), Vector3(0.12, 1.04, -1.26), Color8(60, 30, 26)],
				[Vector3(-0.72, 1.36, -0.98), Vector3(-0.3, 1.44, -0.9), Color8(234, 222, 196)],
				[Vector3(0.3, 1.36, -0.98), Vector3(0.72, 1.44, -0.9), Color8(234, 222, 196)],
				[Vector3(-0.8, 1.44, -0.98), Vector3(-0.68, 1.58, -0.9), Color8(70, 60, 50)],
				[Vector3(0.68, 1.44, -0.98), Vector3(0.8, 1.58, -0.9), Color8(70, 60, 50)]])
			_legs(a, 0.3, 0.6, 0.58, 0.125, dark)
		"huhn":
			var feather := Color8(168, 104, 58)
			var light := Color8(206, 150, 96)
			_part(a, "body", Vector3(0, 0.4, 0), [[Vector3(-0.22, 0.24, -0.26), Vector3(0.22, 0.6, 0.28), feather],
				[Vector3(-0.16, 0.5, 0.22), Vector3(0.16, 0.74, 0.36), Color8(110, 64, 34)],
				[Vector3(-0.14, 0.6, -0.1), Vector3(0.14, 0.62, 0.14), light]])
			_part(a, "head", Vector3(0, 0.6, -0.22), [[Vector3(-0.13, 0.52, -0.38), Vector3(0.13, 0.84, -0.18), feather],
				[Vector3(-0.04, 0.84, -0.34), Vector3(0.04, 0.94, -0.2), Color8(214, 58, 46)],
				[Vector3(-0.05, 0.6, -0.48), Vector3(0.05, 0.68, -0.38), Color8(242, 182, 64)],
				[Vector3(-0.03, 0.5, -0.42), Vector3(0.03, 0.6, -0.38), Color8(214, 58, 46)],
				[Vector3(-0.1, 0.72, -0.385), Vector3(-0.05, 0.77, -0.38), Color8(20, 18, 16)],
				[Vector3(0.05, 0.72, -0.385), Vector3(0.1, 0.77, -0.38), Color8(20, 18, 16)]])
			_part(a, "wingl", Vector3(-0.22, 0.56, 0), [[Vector3(-0.27, 0.3, -0.18), Vector3(-0.22, 0.56, 0.24), light]])
			_part(a, "wingr", Vector3(0.22, 0.56, 0), [[Vector3(0.22, 0.3, -0.18), Vector3(0.27, 0.56, 0.24), light]])
			var yel := Color8(236, 176, 60)
			_part(a, "leg0", Vector3(-0.08, 0.26, 0.02), [[Vector3(-0.1, 0.0, -0.04), Vector3(-0.06, 0.26, 0.0), yel], [Vector3(-0.12, 0.0, -0.1), Vector3(-0.04, 0.02, 0.02), yel]])
			_part(a, "leg1", Vector3(0.08, 0.26, 0.02), [[Vector3(0.06, 0.0, -0.04), Vector3(0.1, 0.26, 0.0), yel], [Vector3(0.04, 0.0, -0.1), Vector3(0.12, 0.02, 0.02), yel]])
		"schwein":
			var curl := Color8(216, 201, 168)
			var curl2 := Color8(196, 180, 146)
			var snout := Color8(200, 160, 144)
			_part(a, "body", Vector3(0, 0.6, 0), [[Vector3(-0.4, 0.36, -0.56), Vector3(0.4, 0.92, 0.58), curl],
				[Vector3(-0.42, 0.5, -0.4), Vector3(0.42, 0.86, 0.3), curl2], [Vector3(-0.04, 0.7, 0.58), Vector3(0.04, 0.8, 0.66), curl2]])
			_part(a, "head", Vector3(0, 0.72, -0.56), [[Vector3(-0.27, 0.5, -0.98), Vector3(0.27, 0.96, -0.56), curl],
				[Vector3(-0.16, 0.56, -1.06), Vector3(0.16, 0.76, -0.98), snout],
				[Vector3(-0.09, 0.62, -1.07), Vector3(-0.04, 0.68, -1.06), Color8(70, 44, 40)],
				[Vector3(0.04, 0.62, -1.07), Vector3(0.09, 0.68, -1.06), Color8(70, 44, 40)],
				[Vector3(-0.3, 0.82, -0.9), Vector3(-0.14, 0.98, -0.76), curl2], [Vector3(0.14, 0.82, -0.9), Vector3(0.3, 0.98, -0.76), curl2],
				[Vector3(-0.18, 0.8, -0.985), Vector3(-0.1, 0.86, -0.98), Color8(30, 24, 20)],
				[Vector3(0.1, 0.8, -0.985), Vector3(0.18, 0.86, -0.98), Color8(30, 24, 20)]])
			_legs(a, 0.25, 0.36, 0.42, 0.11, Color8(74, 64, 58))


## Vier Beine: x Abstand, Höhe, z Abstand, halbe Dicke
func _legs(a: Animal, x: float, h: float, z: float, t: float, c: Color) -> void:
	var spots := [Vector3(-x, h, -z), Vector3(x, h, -z), Vector3(-x, h, z), Vector3(x, h, z)]
	for i in 4:
		var s: Vector3 = spots[i]
		_part(a, "leg%d" % i, s, [[Vector3(s.x - t, 0.0, s.z - t), Vector3(s.x + t, h, s.z + t), c]])
