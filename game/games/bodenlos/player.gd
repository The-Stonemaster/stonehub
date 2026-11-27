class_name BodenlosPlayer
extends Node2D
## Spielfigur: Laufen, Springen, Doppelsprung, Wandsprung, Luft-Dash, Federn, Klettern an Baumstämmen.
## position = Mitte der Füße. Bewegung läuft im festen Physiktakt (90 Hz), unabhängig von der Bildrate.
## Eingaben kommen über die Variablen input_* (vom Spiel gesetzt) – so auch ohne Controller testbar.

signal action(kind: String, source: String)  ## Luftaktion ausgeführt (source: gleiche Quelle zählt nicht doppelt)
signal landed                                 ## von der Luft auf festem Boden aufgekommen
signal coins_collected(count: int)
signal fell                                   ## in einen Abgrund gefallen
signal sound(name: String)                    ## Klang abspielen (Sprung, Landung …)

const HALF_W := 5.0
const HEIGHT := 14.0

const RUN_SPEED := 115.0
const ACCEL_GROUND := 1100.0
const DECEL_GROUND := 1500.0
const ACCEL_AIR := 850.0
const GRAVITY := 950.0
const MAX_FALL := 380.0
const JUMP_SPEED := 310.0
const JUMP_CUT := 0.5          ## Taste früh losgelassen → Sprung kürzer
const DOUBLE_JUMP_SPEED := 270.0
const WALL_SLIDE_SPEED := 70.0
const WALL_JUMP_X := 150.0
const WALL_JUMP_Y := 290.0
const WALL_LOCK := 0.13        ## kurz keine Lenkung nach dem Wandsprung
const DASH_SPEED := 240.0
const DASH_TIME := 0.16
const SPRING_SPEED := 440.0
const COYOTE := 0.08
const JUMP_BUFFER := 0.1
const WALL_GRACE := 0.08
const CLIMB_SPEED := 75.0      ## Klettern hoch/runter
const CLIMB_SNAP := 160.0      ## so schnell rückt die Figur an die Stammmitte
const CLIMB_REGRAB := 0.25     ## nach dem Absprung kurz nicht wieder festhalten

var world: BodenlosWorld
var vel := Vector2.ZERO
var facing := 1
var on_ground := false
var controlled := true  ## false = Eingaben werden ignoriert (Ziel erreicht)
var auto_x := 0.0       ## Laufrichtung, wenn nicht gesteuert (Gang zum Haus)

# Eingaben (vom Spiel pro Physikschritt gesetzt)
var input_x := 0.0
var input_jump_pressed := false
var input_jump_held := false
var input_dash_pressed := false
var input_y := 0.0  ## -1 = hoch (klettern), 1 = runter

var can_double := true
var can_dash := true
var dashing := 0.0
var wall_side := 0     ## -1 Wand links, 1 Wand rechts, 0 keine
var wall_cell_x := 0
var visible_player := true
var climbing := false  ## hängt am Stamm (Kombo bleibt offen, gibt keine Punkte)
var _climb_x := 0.0
var _climb_cell_x := 0
var _climb_cooldown := 0.0
var _climb_dist := 0.0

var _coyote := 0.0
var _buffer := 0.0
var _wall_grace := 0.0
var _wall_grace_side := 0
var _wall_grace_x := 0
var _wall_lock := 0.0
var _squash := 0.0
var _anim := 0.0
var _trail: Array[Vector2] = []
var _sprite_alpha := 1.0
var _cuttable := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func place(p: Vector2) -> void:
	position = p
	vel = Vector2.ZERO
	dashing = 0.0
	can_double = true
	can_dash = true
	on_ground = true
	climbing = false
	_climb_cooldown = 0.0
	# Zwischenzustände zurücksetzen (sonst wirkt z. B. ein gekürzter Sprung nach dem Wiedererscheinen nach)
	_cuttable = false
	_buffer = 0.0
	_coyote = 0.0
	_wall_lock = 0.0
	_wall_grace = 0.0
	wall_side = 0
	_trail.clear()
	reset_physics_interpolation()


func body_rect(p: Vector2 = position) -> Rect2:
	return Rect2(p.x - HALF_W, p.y - HEIGHT, HALF_W * 2.0, HEIGHT)


func set_alpha(a: float) -> void:
	_sprite_alpha = a
	queue_redraw()


func step(delta: float) -> void:
	var ix := input_x if controlled else auto_x
	var jump_pressed := input_jump_pressed and controlled
	var jump_held := input_jump_held and controlled
	var dash_pressed := input_dash_pressed and controlled

	_coyote = maxf(_coyote - delta, 0.0)
	_buffer = maxf(_buffer - delta, 0.0)
	_wall_grace = maxf(_wall_grace - delta, 0.0)
	_wall_lock = maxf(_wall_lock - delta, 0.0)
	_squash = maxf(_squash - delta, 0.0)
	if jump_pressed:
		_buffer = JUMP_BUFFER

	# --- Klettern (eigener Zustand: keine Schwerkraft, hoch/runter am Stamm)
	var iy := input_y if controlled else 0.0
	_climb_cooldown = maxf(_climb_cooldown - delta, 0.0)
	if not climbing and controlled and dashing <= 0.0 and _climb_cooldown <= 0.0:
		if iy < -0.5:
			var c := world.climbable_cell_near(position.x, position.y - HEIGHT * 0.5)
			if c.x >= 0:
				_start_climb(c.x)
		elif iy > 0.5 and on_ground:
			var c := world.climbable_cell_near(position.x, position.y + 2.0)  # unter den Füßen (Krone)
			if c.x >= 0:
				_start_climb(c.x)
				position.y += 1.0
	if climbing:
		var was_ground_c := on_ground
		_climb_step(delta, ix, iy)
		if on_ground and not was_ground_c:
			can_double = true
			can_dash = true
			_squash = 0.09
			landed.emit()
		_finish_step(delta)
		return

	if absf(ix) > 0.1 and _wall_lock <= 0.0 and dashing <= 0.0:
		facing = 1 if ix > 0 else -1

	# --- Waagerecht
	if dashing > 0.0:
		dashing -= delta
		vel = Vector2(facing * DASH_SPEED, 0.0)
		if dashing <= 0.0:
			vel.x = facing * RUN_SPEED
	elif _wall_lock <= 0.0:
		var target := ix * RUN_SPEED
		var accel := ACCEL_GROUND if on_ground else ACCEL_AIR
		if on_ground and absf(ix) < 0.1:
			accel = DECEL_GROUND
		vel.x = move_toward(vel.x, target, accel * delta)

	# --- Sprünge
	if _buffer > 0.0:
		if on_ground or _coyote > 0.0:
			_do_jump(JUMP_SPEED)
			sound.emit("bl_jump")
		elif wall_side != 0 or _wall_grace > 0.0:
			var side := wall_side if wall_side != 0 else _wall_grace_side
			var cx := wall_cell_x if wall_side != 0 else _wall_grace_x
			_do_jump(WALL_JUMP_Y)
			vel.x = -side * WALL_JUMP_X
			facing = -side
			_wall_lock = WALL_LOCK
			can_double = true
			can_dash = true
			dashing = 0.0
			_wall_grace = 0.0
			sound.emit("bl_wall")
			action.emit("wall", "w%d_%d" % [side, cx])
		elif can_double and controlled and jump_pressed:
			_do_jump(DOUBLE_JUMP_SPEED)
			can_double = false
			dashing = 0.0
			sound.emit("bl_double")
			action.emit("double", "")

	if dash_pressed and not on_ground and can_dash and dashing <= 0.0:
		if absf(ix) > 0.1:
			facing = 1 if ix > 0 else -1
		dashing = DASH_TIME
		can_dash = false
		_wall_lock = 0.0
		vel = Vector2(facing * DASH_SPEED, 0.0)
		sound.emit("bl_dash")
		action.emit("dash", "")

	# Sprung kürzen, wenn die Taste früh losgelassen wird
	if _cuttable and not jump_held and vel.y < -JUMP_SPEED * JUMP_CUT and dashing <= 0.0 and _wall_lock <= 0.0:
		vel.y = -JUMP_SPEED * JUMP_CUT
	if vel.y >= 0.0:
		_cuttable = false

	# --- Senkrecht
	if dashing <= 0.0:
		vel.y = minf(vel.y + GRAVITY * delta, MAX_FALL)
		if wall_side != 0 and vel.y > WALL_SLIDE_SPEED and signf(ix) == wall_side:
			vel.y = WALL_SLIDE_SPEED

	var was_ground := on_ground
	var prev_y := position.y
	var fall_speed := vel.y
	_move_x(vel.x * delta)
	_move_y(vel.y * delta)

	# Federn (zählen nicht als Landung)
	if vel.y >= 0.0:
		var s := world.spring_hit(position.x, prev_y, position.y, HALF_W)
		if s.x >= 0:
			position.y = world.spring_top(s)
			vel.y = -SPRING_SPEED
			on_ground = false
			can_double = true
			can_dash = true
			dashing = 0.0
			_squash = 0.0
			_cuttable = false
			world.press_spring(s)
			sound.emit("bl_spring")
			action.emit("spring", "s%d_%d" % [s.x, s.y])

	if was_ground and not on_ground and vel.y >= 0.0:
		_coyote = COYOTE
	if on_ground and not was_ground:
		can_double = true
		can_dash = true
		_squash = 0.09
		if fall_speed > 120.0:
			sound.emit("bl_land")
		landed.emit()

	_update_wall()
	_finish_step(delta)


## Gemeinsamer Abschluss jedes Schritts: Münzen, Abgrund, Animation.
func _finish_step(delta: float) -> void:
	var got := world.collect_coins(body_rect())
	if got > 0:
		coins_collected.emit(got)

	if position.y > world.pixel_height() + 48.0:
		fell.emit()

	_anim += delta
	_trail.push_front(position)
	if _trail.size() > 5:
		_trail.pop_back()
	queue_redraw()


# --- Klettern -----------------------------------------------------------------

func _start_climb(cell_x: int) -> void:
	climbing = true
	_climb_cell_x = cell_x
	_climb_x = cell_x * BodenlosArt.TILE + BodenlosArt.TILE * 0.5
	vel = Vector2.ZERO
	dashing = 0.0
	on_ground = false
	wall_side = 0
	_wall_lock = 0.0
	_coyote = 0.0
	_cuttable = false
	can_double = true  # wie an Wand und Feder: Fähigkeiten wieder bereit
	can_dash = true
	sound.emit("bl_grab")


## Ein Schritt am Stamm: A springt ab, hoch/runter klettert.
## Oben auf der Krone bzw. unten auf dem Boden steigt die Figur ab und steht.
func _climb_step(delta: float, ix: float, iy: float) -> void:
	var T := float(BodenlosArt.TILE)
	wall_side = 0
	position.x = move_toward(position.x, _climb_x, CLIMB_SNAP * delta)
	if absf(ix) > 0.1:
		facing = 1 if ix > 0 else -1
	if _buffer > 0.0:
		climbing = false
		_climb_cooldown = CLIMB_REGRAB
		_do_jump(JUMP_SPEED)
		vel.x = ix * RUN_SPEED
		sound.emit("bl_jump")
		return
	if absf(iy) < 0.5:
		return
	var new_y := position.y + signf(iy) * CLIMB_SPEED * delta
	_climb_dist += absf(new_y - position.y)
	if iy < 0.0:
		# hoch: Ist über den Füßen noch Stamm/Krone? Sonst oben angekommen.
		var cy := floori((new_y - 0.01) / T)
		if not world.is_climbable(_climb_cell_x, cy):
			new_y = (cy + 1) * T
			if world.is_oneway_top(_climb_cell_x, cy + 1) or world.is_solid(_climb_cell_x, cy + 1):
				position.y = new_y
				climbing = false
				on_ground = true
				return
		if world.rect_hits_solid(body_rect(Vector2(position.x, new_y))):
			return  # Decke
		position.y = new_y
	else:
		# runter: auf festem Boden absteigen, am Stammende loslassen
		if world.rect_hits_solid(Rect2(position.x - HALF_W, new_y - 0.5, HALF_W * 2.0, 0.5)):
			position.y = floorf(new_y / T) * T
			climbing = false
			on_ground = true
			return
		if not world.is_climbable(_climb_cell_x, floori((new_y - 1.0) / T)):
			climbing = false
			_climb_cooldown = CLIMB_REGRAB
			return
		position.y = minf(new_y, world.pixel_height())


func _do_jump(speed: float) -> void:
	vel.y = -speed
	_cuttable = true
	on_ground = false
	_coyote = 0.0
	_buffer = 0.0


func _move_x(dx: float) -> void:
	if dx == 0.0:
		return
	position.x += dx
	var r := body_rect()
	if world.rect_hits_solid(r):
		var T := float(BodenlosArt.TILE)
		if dx > 0.0:
			position.x = floorf(r.end.x / T) * T - HALF_W - 0.001
		else:
			position.x = (floorf(r.position.x / T) + 1.0) * T + HALF_W + 0.001
		vel.x = 0.0
		if dashing > 0.0:
			dashing = 0.0


func _move_y(dy: float) -> void:
	on_ground = false
	if dy == 0.0:
		dy = 0.01
	position.y += dy
	var r := body_rect()
	if world.rect_hits_solid(r):
		var T := float(BodenlosArt.TILE)
		if dy > 0.0:
			position.y = floorf(position.y / T) * T
			on_ground = true
		else:
			position.y = (floorf(r.position.y / T) + 1.0) * T + HEIGHT + 0.001
		vel.y = 0.0
	elif dy > 0.0:
		# Baumkronen: nur von oben fest (von unten springt man hindurch)
		var top := world.oneway_landing(r.position.x, r.end.x, position.y - dy, position.y)
		if top >= 0.0:
			position.y = top
			on_ground = true
			vel.y = 0.0


func _update_wall() -> void:
	wall_side = 0
	if on_ground:
		return
	var T := float(BodenlosArt.TILE)
	var probe_top := position.y - HEIGHT + 3.0
	var probe_h := HEIGHT - 6.0
	if world.rect_hits_solid(Rect2(position.x + HALF_W, probe_top, 1.5, probe_h)):
		wall_side = 1
		wall_cell_x = floori((position.x + HALF_W + 1.0) / T)
	elif world.rect_hits_solid(Rect2(position.x - HALF_W - 1.5, probe_top, 1.5, probe_h)):
		wall_side = -1
		wall_cell_x = floori((position.x - HALF_W - 1.0) / T)
	if wall_side != 0:
		_wall_grace = WALL_GRACE
		_wall_grace_side = wall_side
		_wall_grace_x = wall_cell_x


# --- Darstellung --------------------------------------------------------------

func _frame() -> int:
	if climbing:
		return BodenlosArt.Frame.CLIMB
	if not on_ground:
		return BodenlosArt.Frame.JUMP if vel.y < 0.0 else BodenlosArt.Frame.FALL
	if absf(vel.x) > 10.0:
		return [BodenlosArt.Frame.RUN1, BodenlosArt.Frame.IDLE, BodenlosArt.Frame.RUN2, BodenlosArt.Frame.IDLE][int(_anim * 10.0) % 4]
	return BodenlosArt.Frame.IDLE


func _draw() -> void:
	if not visible_player:
		return
	var sheet := BodenlosArt.player_sheet
	var src := Rect2(_frame() * 16, 0, 16, 16)
	var face := facing
	if wall_side != 0 and not on_ground and vel.y > 0.0:
		face = -wall_side  # an der Wand: Blick weg von der Wand
	if climbing:
		face = 1 if int(_climb_dist / 6.0) % 2 == 0 else -1  # Klettern: Arme/Beine abwechselnd
	# Nachbilder beim Dash
	if dashing > 0.0:
		for i in range(1, _trail.size()):
			var off := _trail[i] - position
			var a := 0.35 * (1.0 - float(i) / _trail.size()) * _sprite_alpha
			_draw_sprite(sheet, src, off, face, Color(0.6, 1.0, 0.7, a), Vector2.ONE)
	var sc := Vector2.ONE
	if _squash > 0.0:
		sc = Vector2(1.2, 0.8)
	_draw_sprite(sheet, src, Vector2.ZERO, face, Color(1, 1, 1, _sprite_alpha), sc)


func _draw_sprite(sheet: Texture2D, src: Rect2, off: Vector2, face: int, mod: Color, sc: Vector2) -> void:
	draw_texture_rect_region(sheet, sprite_rect(off, face, sc), src, mod)


## Zielrechteck der Figur, mittig über den Füßen. Blick nach links = negative Breite:
## Godot spiegelt dann an Ort und Stelle (gleiche Fläche) – die Position darf sich nicht ändern.
static func sprite_rect(off: Vector2, face: int, sc: Vector2 = Vector2.ONE) -> Rect2:
	var size := Vector2(16.0 * sc.x, 16.0 * sc.y)
	var dst := Rect2(off + Vector2(-size.x / 2.0, -size.y), size)
	if face < 0:
		dst.size.x = -dst.size.x
	return dst
