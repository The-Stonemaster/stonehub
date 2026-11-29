class_name WWPlayer
extends RefCounted
## Spielfigur in Würfelwelt: Bewegung im festen Takt (90 Hz) mit eigener Kollision gegen die Blöcke,
## Springen, Schleichen (mit Kantenschutz), Sprinten, Schwimmen, Fliegen (Kreativ), dazu Leben,
## Hunger, Luft und Fallschaden im Überleben-Modus.
##
## Maße wie beim Vorbild: 0,6 × 1,8 × 0,6 Blöcke, Augenhöhe 1,62 (geschlichen 1,32).

const B := preload("ww_blocks.gd")
const HW := 0.3
const HEIGHT := 1.8
const HEIGHT_SNEAK := 1.5
const EYE := 1.62
const EYE_SNEAK := 1.32
const GRAVITY := 30.0
const JUMP_V := 8.7           ## ≈ 1,25 Blöcke hoch
const WALK := 4.3
const SPRINT := 5.6
const SNEAK := 1.3
const FLY := 10.9
const MAX_FALL := 60.0
const MAX_HEALTH := 20
const MAX_HUNGER := 20
const AIR_TIME := 15.0        ## Sekunden unter Wasser bis zum Ertrinken

var world: WWWorld
var pos := Vector3.ZERO        ## Fußmitte
var prev_pos := Vector3.ZERO   ## für die Darstellung zwischen den Takten
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var on_ground := false
var in_water := false
var head_in_water := false
var flying := false
var sneaking := false
var sprinting := false
var creative := false
var frozen := true             ## bis der Chunk unter der Figur fertig ist

var health := MAX_HEALTH
var hunger := MAX_HUNGER
var saturation := 5.0
var exhaustion := 0.0
var air := AIR_TIME
var dead := false
var hurt_t := 0.0              ## rotes Aufblinken
var spawn := Vector3.ZERO
var fall_start := 0.0
var no_fall_once := false      ## nach Wechsel des Spielmodus: einmal kein Fallschaden

var _regen_t := 0.0
var _starve_t := 0.0
var _drown_t := 0.0
var _jump_tap_t := 10.0
var _was_jump := false
var _step_dist := 0.0
var events: Array[String] = []  ## „schritt“, „sprung“, „aua“, „platsch“ … (für Klänge)


func _init(p_world: WWWorld) -> void:
	world = p_world


func eye_height() -> float:
	return EYE_SNEAK if sneaking and not flying else EYE


func eye_pos() -> Vector3:
	return pos + Vector3(0, eye_height(), 0)


## Position für die Darstellung (zwischen zwei Takten weich)
func render_eye(fraction: float) -> Vector3:
	return prev_pos.lerp(pos, fraction) + Vector3(0, eye_height(), 0)


func look_dir() -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


func place_at(p: Vector3) -> void:
	pos = p
	prev_pos = p
	vel = Vector3.ZERO
	fall_start = p.y


# --- Bewegung --------------------------------------------------------------------------------

## Ein Takt. inp: {move: Vector2 (x rechts, y vorwärts), jump, sneak, sprint: bool}
func step(dt: float, inp: Dictionary) -> void:
	prev_pos = pos
	events.clear()
	if dead:
		return
	if frozen:
		if world.is_ready_at(floori(pos.x), floori(pos.z)):
			frozen = false
		else:
			return
	var move: Vector2 = inp.get("move", Vector2.ZERO)
	var jump: bool = inp.get("jump", false)
	var jump_pressed := jump and not _was_jump
	_was_jump = jump
	sneaking = inp.get("sneak", false) and not flying
	var want_sprint: bool = inp.get("sprint", false)
	if want_sprint and move.y > 0.5 and not sneaking and (creative or hunger > 6):
		sprinting = true
	if move.y <= 0.3 or sneaking or (not creative and hunger <= 6):
		sprinting = false

	# Fliegen umschalten: zweimal schnell springen (nur Kreativ)
	_jump_tap_t += dt
	if jump_pressed:
		if creative and _jump_tap_t < 0.3:
			flying = not flying
			vel.y = 0.0
			_jump_tap_t = 10.0
		else:
			_jump_tap_t = 0.0
	if not creative:
		flying = false

	var feet_b := world.get_block(floori(pos.x), floori(pos.y + 0.1), floori(pos.z))
	var body_b := world.get_block(floori(pos.x), floori(pos.y + 0.9), floori(pos.z))
	var was_in_water := in_water
	in_water = B.is_water(feet_b) or B.is_water(body_b)
	head_in_water = B.is_water(world.get_block(floori(pos.x), floori(pos.y + eye_height()), floori(pos.z)))
	if in_water and not was_in_water and vel.y < -4.0:
		events.append("platsch")

	# gewünschte Richtung
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var wish := (right * move.x + fwd * move.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var speed := WALK
	if flying:
		speed = FLY * (2.0 if sprinting else 1.0)
	elif sneaking:
		speed = SNEAK
	elif sprinting:
		speed = SPRINT
	if in_water and not flying:
		speed *= 0.5
	var target := wish * speed
	var accel := 12.0 if (on_ground or flying) else 3.0
	if in_water:
		accel = 6.0
	var k := 1.0 - exp(-accel * dt)
	vel.x = lerpf(vel.x, target.x, k)
	vel.z = lerpf(vel.z, target.z, k)

	# senkrecht
	if flying:
		var up := (1.0 if jump else 0.0) - (1.0 if inp.get("sneak", false) else 0.0)
		vel.y = lerpf(vel.y, up * 8.0, 1.0 - exp(-10.0 * dt))
	elif in_water:
		if jump:
			vel.y = minf(vel.y + 22.0 * dt, 3.2)
		else:
			vel.y = maxf(vel.y - 9.0 * dt, -2.4)
		vel.y *= exp(-1.5 * dt)
	else:
		vel.y = maxf(vel.y - GRAVITY * dt, -MAX_FALL)
		if jump and on_ground:
			vel.y = JUMP_V
			events.append("sprung")
			if sprinting:
				vel += fwd * 1.6
			exhaustion += 0.2 if sprinting else 0.05

	var old := pos
	var ground_before := on_ground
	on_ground = false
	var hit_y := _axis(1, vel.y * dt)
	if hit_y:
		if vel.y < 0.0:
			on_ground = true
		vel.y = 0.0
	var hit_x := _axis_h(0, vel.x * dt)
	var hit_z := _axis_h(2, vel.z * dt)
	if hit_x:
		vel.x = 0.0
	if hit_z:
		vel.z = 0.0
	# aus dem Wasser klettern: an einer Kante mit Springen nach oben
	if in_water and (hit_x or hit_z) and jump:
		vel.y = 5.2
	if flying and on_ground and vel.y <= 0.0 and not jump:
		flying = false

	# Fallschaden
	if on_ground or in_water or flying:
		if on_ground and not ground_before and not creative and not in_water:
			var dist := fall_start - pos.y
			if dist > 3.0 and not no_fall_once:
				damage(int(ceil(dist - 3.0)))
			no_fall_once = false
		fall_start = pos.y
	else:
		fall_start = maxf(fall_start, pos.y)

	# Erschöpfung durch Bewegung, Schrittgeräusche
	var moved := Vector2(pos.x - old.x, pos.z - old.z).length()
	if on_ground and not flying:
		exhaustion += moved * (0.1 if sprinting else 0.02)
		_step_dist += moved
		if _step_dist > (2.2 if not sprinting else 2.6):
			_step_dist = 0.0
			events.append("schritt")
	elif in_water:
		exhaustion += moved * 0.015
	_stats(dt)


func solid_at(x: int, y: int, z: int) -> bool:
	return B.SOLID[world.get_block(x, y, z, B.STONE)] == 1


func _height() -> float:
	return HEIGHT_SNEAK if sneaking else HEIGHT


## Überlappt die Figur an Position p feste Blöcke?
func collides_at(p: Vector3) -> bool:
	var h := _height()
	for x in range(floori(p.x - HW), floori(p.x + HW - 0.0001) + 1):
		for y in range(floori(p.y), floori(p.y + h - 0.0001) + 1):
			for z in range(floori(p.z - HW), floori(p.z + HW - 0.0001) + 1):
				if solid_at(x, y, z):
					return true
	return false


## Bewegt entlang einer Achse und schiebt aus festen Blöcken zurück. Gibt true bei Kollision.
func _axis(a: int, d: float) -> bool:
	if d == 0.0:
		return false
	var h := _height()
	pos[a] += d
	var mn := pos - Vector3(HW, 0, HW)
	var mx := pos + Vector3(HW, h, HW)
	var hit := false
	for x in range(floori(mn.x), floori(mx.x - 0.0001) + 1):
		for y in range(floori(mn.y), floori(mx.y - 0.0001) + 1):
			for z in range(floori(mn.z), floori(mx.z - 0.0001) + 1):
				if not solid_at(x, y, z):
					continue
				hit = true
				var cell := Vector3(x, y, z)
				var ext_pos := h if a == 1 else HW
				var ext_neg := 0.0 if a == 1 else HW
				if d > 0.0:
					pos[a] = minf(pos[a], cell[a] - ext_pos - 0.0001)
				else:
					pos[a] = maxf(pos[a], cell[a] + 1.0 + ext_neg + 0.0001)
	return hit


## Waagerecht mit Kantenschutz beim Schleichen (man fällt nicht von Blöcken).
func _axis_h(a: int, d: float) -> bool:
	if d == 0.0:
		return false
	if sneaking and on_ground and not flying:
		var test := pos
		test[a] += d
		if not _supported(test):
			return true
	return _axis(a, d)


func _supported(p: Vector3) -> bool:
	var y := floori(p.y - 0.05)
	for x in range(floori(p.x - HW), floori(p.x + HW - 0.0001) + 1):
		for z in range(floori(p.z - HW), floori(p.z + HW - 0.0001) + 1):
			if solid_at(x, y, z):
				return true
	return false


# --- Leben und Hunger ---------------------------------------------------------------------------

func damage(n: int) -> void:
	if creative or dead or n <= 0:
		return
	health = maxi(0, health - n)
	hurt_t = 0.35
	events.append("aua")
	exhaustion += 0.1
	if health <= 0:
		dead = true


func eat(food: int, sat: float) -> void:
	hunger = mini(MAX_HUNGER, hunger + food)
	saturation = minf(float(hunger), saturation + sat)


func can_eat() -> bool:
	return not creative and hunger < MAX_HUNGER


func _stats(dt: float) -> void:
	hurt_t = maxf(0.0, hurt_t - dt)
	if creative:
		health = MAX_HEALTH
		hunger = MAX_HUNGER
		air = AIR_TIME
		return
	# langsamer Grundverbrauch – Hunger sinkt auch ohne viel Bewegung
	exhaustion += 0.004 * dt
	while exhaustion >= 4.0:
		exhaustion -= 4.0
		if saturation > 0.0:
			saturation = maxf(0.0, saturation - 1.0)
		else:
			hunger = maxi(0, hunger - 1)
	# Heilen bei vollem Magen, Verhungern bis höchstens ein halbes Herz
	if hunger >= 18 and health < MAX_HEALTH:
		_regen_t += dt
		if _regen_t >= 4.0:
			_regen_t = 0.0
			health += 1
			exhaustion += 4.0
	else:
		_regen_t = 0.0
	if hunger <= 0 and health > 1:
		_starve_t += dt
		if _starve_t >= 4.0:
			_starve_t = 0.0
			damage(1)
	else:
		_starve_t = 0.0
	# Luft
	if head_in_water:
		air = maxf(0.0, air - dt)
		if air <= 0.0:
			_drown_t += dt
			if _drown_t >= 1.0:
				_drown_t = 0.0
				damage(2)
	else:
		air = minf(AIR_TIME, air + dt * 5.0)
		_drown_t = 0.0


func respawn() -> void:
	dead = false
	health = MAX_HEALTH
	hunger = MAX_HUNGER
	saturation = 5.0
	exhaustion = 0.0
	air = AIR_TIME
	flying = false
	place_at(spawn)
	frozen = true


func to_dict() -> Dictionary:
	return {"pos": [pos.x, pos.y, pos.z], "yaw": yaw, "pitch": pitch, "leben": health, "hunger": hunger,
		"saettigung": saturation, "erschoepfung": exhaustion, "luft": air, "fliegt": flying,
		"spawn": [spawn.x, spawn.y, spawn.z]}


func from_dict(d: Dictionary) -> void:
	var p = d.get("pos", [])
	if typeof(p) == TYPE_ARRAY and p.size() == 3:
		place_at(Vector3(float(p[0]), float(p[1]), float(p[2])))
	var s = d.get("spawn", [])
	if typeof(s) == TYPE_ARRAY and s.size() == 3:
		spawn = Vector3(float(s[0]), float(s[1]), float(s[2]))
	yaw = float(d.get("yaw", 0.0))
	pitch = clampf(float(d.get("pitch", 0.0)), -1.5, 1.5)
	health = clampi(int(d.get("leben", MAX_HEALTH)), 1, MAX_HEALTH)
	hunger = clampi(int(d.get("hunger", MAX_HUNGER)), 0, MAX_HUNGER)
	saturation = clampf(float(d.get("saettigung", 5.0)), 0.0, 20.0)
	exhaustion = clampf(float(d.get("erschoepfung", 0.0)), 0.0, 4.0)
	air = clampf(float(d.get("luft", AIR_TIME)), 0.0, AIR_TIME)
	flying = bool(d.get("fliegt", false))
