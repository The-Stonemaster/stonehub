class_name SFBoard
extends Node2D
## Spielfeld von Steinfall: Rahmen, liegende Steine, Geisterstein, fallender Stein und Effekte.
## Ursprung = linke obere Ecke des sichtbaren Felds (10 × 20 Felder zu je 34 Pixeln).
##
## Der Rahmen (dieser Knoten) wird nur bei Farbwechsel neu gezeichnet. Steine und Effekte liegen
## in einer eigenen Ebene, die jedes Bild neu gezeichnet wird – günstig, weil alle Steine aus einer
## einzigen Atlas-Textur kommen (Godot fasst sie zu wenigen Zeichenaufrufen zusammen).
##
## Effekte: Aufblitzen beim Ablegen, Abräum-Animation (aufleuchten, zur Mitte schrumpfen),
## Funken-Splitter, Spur beim Hard Drop, kurzes Nachfedern des Felds, Aufleuchten bei großen
## Abräumern und Levelwechsel, graue Steine beim Spielende, Funkenregen beim Ziel.

const CELL := 34
const COLS := SFGame.W
const ROWS := SFGame.VISIBLE
const ABOVE := 2            ## Reihen über dem Feld, die noch gezeichnet werden (Startplatz)
const MARGIN := 8.0
const FLASH_TIME := 0.18
const TRAIL_TIME := 0.22
const GRAVITY := 900.0

var game: SFGame
var accent := StonehubStyle.ACCENT
var show_ghost := true
var curtain := -1.0         ## Spielende: Reihen bis hierhin grau (-1 = aus)

var _layer: Node2D
var _atlas: Texture2D
var _base := Vector2.ZERO
var _bump := 0.0
var _flash: Array = []      ## {"cells": Array[Vector2i], "t": float}
var _trails: Array = []     ## {"x": int, "y0": int, "y1": int, "c": Color, "t": float}
var _parts: Array = []      ## {"p", "v", "c", "life", "max", "s", "rot", "spin"}
var _glow := 0.0
var _glow_color := Color.WHITE
var _burst := -1.0          ## Ziel: Reihen verschwinden von oben nach unten
var _burst_row := ROWS
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_atlas = SFArt.atlas(CELL)
	_rng.seed = 77
	_layer = Node2D.new()
	_layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_layer.draw.connect(_draw_layer)
	add_child(_layer)


func set_base(pos: Vector2) -> void:
	_base = pos
	position = pos


func set_accent(c: Color) -> void:
	if c != accent:
		accent = c
		queue_redraw()


func reset_effects() -> void:
	_flash.clear()
	_trails.clear()
	_parts.clear()
	_glow = 0.0
	_bump = 0.0
	_burst = -1.0
	_burst_row = ROWS
	curtain = -1.0
	position = _base


static func cell_pos(x: int, y: int) -> Vector2:
	return Vector2(x * CELL, (ROWS - 1 - y) * CELL)


static func size_px() -> Vector2:
	return Vector2(COLS * CELL, ROWS * CELL)


# --- Effekte auslösen --------------------------------------------------------------------

func on_lock(cells: Array) -> void:
	_flash.append({"cells": cells, "t": FLASH_TIME})


func on_hard_drop(cells: Array, rows: int, t: int) -> void:
	_bump = 7.0
	if rows <= 0:
		return
	var tops := {}
	for c: Vector2i in cells:
		tops[c.x] = maxi(tops.get(c.x, -99), c.y)
	for x: int in tops:
		_trails.append({"x": x, "y0": tops[x] + 1, "y1": tops[x] + rows, "c": SFArt.color(t), "t": TRAIL_TIME})


## Volle Reihen: Funken-Splitter in den Farben der Steine.
func on_clear(rows: Array, big: bool, glow_color: Color) -> void:
	for y: int in rows:
		for x in COLS:
			var t := game.cell(x, y)
			if t == 0:
				continue
			for k in (3 if big else 2):
				var p := cell_pos(x, y) + Vector2(_rng.randf_range(4, CELL - 4), _rng.randf_range(4, CELL - 4))
				var dir := (p.x - COLS * CELL * 0.5) / (COLS * CELL * 0.5)
				_spark(p, Vector2(dir * _rng.randf_range(60, 260) + _rng.randf_range(-60, 60), _rng.randf_range(-320, -80)),
					SFArt.color(t).lerp(Color.WHITE, _rng.randf_range(0.0, 0.5)), _rng.randf_range(0.45, 0.85))
	if big:
		glow(glow_color, 0.28)


func glow(c: Color, strength: float) -> void:
	_glow_color = c
	_glow = maxf(_glow, strength)


## Ziel erreicht: Reihen lösen sich von oben nach unten in Funken auf.
func start_burst() -> void:
	_burst = 0.0
	_burst_row = ROWS + ABOVE


func burst_done() -> bool:
	return _burst >= 0.0 and _burst_row < 0 and _parts.is_empty()


func _spark(p: Vector2, v: Vector2, c: Color, life: float) -> void:
	if _parts.size() > 400:
		return
	_parts.append({"p": p, "v": v, "c": c, "life": life, "max": life, "s": _rng.randf_range(3.0, 6.5),
		"rot": _rng.randf_range(0, TAU), "spin": _rng.randf_range(-8, 8)})


# --- Takt der Darstellung ---------------------------------------------------------------

func _process(delta: float) -> void:
	if _bump > 0.0:
		_bump = maxf(0.0, _bump - delta * 60.0)
		position = _base + Vector2(0, roundf(_bump * 0.6))
	for f: Dictionary in _flash:
		f["t"] -= delta
	_flash = _flash.filter(func(f): return f["t"] > 0.0)
	for tr: Dictionary in _trails:
		tr["t"] -= delta
	_trails = _trails.filter(func(tr): return tr["t"] > 0.0)
	for p: Dictionary in _parts:
		var v: Vector2 = p["v"]
		v.y += GRAVITY * delta
		p["v"] = v
		p["p"] += v * delta
		p["life"] -= delta
		p["rot"] += p["spin"] * delta
	_parts = _parts.filter(func(p): return p["life"] > 0.0)
	_glow = maxf(0.0, _glow - delta * 1.2)
	if _burst >= 0.0 and _burst_row >= 0:
		_burst += delta
		var target := ROWS + ABOVE - 1 - int(_burst / 0.035)
		while _burst_row > target and _burst_row >= 0:
			_burst_row -= 1
			_pop_row(_burst_row)
	_layer.queue_redraw()


func _pop_row(y: int) -> void:
	if y < 0 or game == null:
		return
	for x in COLS:
		var t := game.cell(x, y)
		if t == 0:
			continue
		var p := cell_pos(x, y) + Vector2(CELL * 0.5, CELL * 0.5)
		for k in 2:
			_spark(p, Vector2(_rng.randf_range(-220, 220), _rng.randf_range(-380, -120)),
				SFArt.color(t).lerp(Color.WHITE, _rng.randf_range(0.0, 0.6)), _rng.randf_range(0.5, 0.9))


# --- Zeichnen ----------------------------------------------------------------------------

## Rahmen: dunkles Glasbecken mit leuchtender Kante und feinem Raster.
func _draw() -> void:
	var sz := size_px()
	var outer := Rect2(Vector2(-MARGIN, -MARGIN), sz + Vector2(MARGIN, MARGIN) * 2.0)
	var sb := SFUi.box(Color(0.015, 0.03, 0.025, 0.86), Color(accent, 0.75), 10, 2)
	sb.shadow_color = Color(accent, 0.22)
	sb.shadow_size = 18
	draw_style_box(sb, outer)
	# leichter Verlauf im Becken
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]),
		PackedColorArray([Color(accent, 0.05), Color(accent, 0.05), Color(accent, 0.0), Color(accent, 0.0)]))
	var grid := Color(1, 1, 1, 0.045)
	for x in range(1, COLS):
		draw_line(Vector2(x * CELL, 0), Vector2(x * CELL, sz.y), grid, 1.0)
	for y in range(1, ROWS):
		draw_line(Vector2(0, y * CELL), Vector2(sz.x, y * CELL), grid, 1.0)


func _tile(ci: CanvasItem, pos: Vector2, tile: int, mod := Color.WHITE) -> void:
	ci.draw_texture_rect_region(_atlas, Rect2(pos, Vector2(CELL, CELL)), SFArt.tile_rect(CELL, tile), mod)


func _draw_layer() -> void:
	if game == null:
		return
	var ci := _layer
	var clearing: Array[int] = []
	var k := 0.0
	if game.phase == SFGame.Phase.CLEARING:
		clearing = game.clearing_rows()
		k = clampf(game.phase_time / SFGame.CLEAR_DELAY, 0.0, 1.0)
	var top_row := ROWS + ABOVE
	if _burst >= 0.0:
		top_row = mini(top_row, _burst_row)
	# liegende Steine
	for y in range(0, mini(top_row, ROWS + ABOVE)):
		var is_clear := y in clearing
		for x in COLS:
			var t := game.cell(x, y)
			if t == 0:
				continue
			var pos := cell_pos(x, y)
			if is_clear:
				_draw_clearing_cell(ci, pos, x, t, k)
			elif curtain >= 0.0 and y < curtain:
				_tile(ci, pos, SFArt.TILE_GRAY)
			else:
				_tile(ci, pos, t)
	# Spur beim Hard Drop
	for tr: Dictionary in _trails:
		var a: float = tr["t"] / TRAIL_TIME
		var c: Color = tr["c"]
		var x0: float = tr["x"] * CELL + CELL * 0.18
		var x1: float = x0 + CELL * 0.64
		var yb := cell_pos(0, tr["y0"]).y + CELL
		var yt := cell_pos(0, tr["y1"]).y
		ci.draw_polygon(PackedVector2Array([Vector2(x0, yt), Vector2(x1, yt), Vector2(x1, yb), Vector2(x0, yb)]),
			PackedColorArray([Color(c, 0.0), Color(c, 0.0), Color(c, 0.42 * a), Color(c, 0.42 * a)]))
	# Geisterstein und fallender Stein
	if game.cur != 0 and game.phase == SFGame.Phase.FALLING:
		if show_ghost:
			var gy := game.ghost_y()
			if gy != game.py:
				for c in game.cells_at(game.cur, game.rot, game.px, gy):
					if c.y < ROWS:
						_tile(ci, cell_pos(c.x, c.y), SFArt.TILE_GHOST + game.cur)
		var lock := game.lock_progress()
		var mod := Color(1, 1, 1).lerp(Color(0.68, 0.68, 0.72), lock * 0.85)
		for c in game.current_cells():
			if c.y < ROWS + ABOVE:
				_tile(ci, cell_pos(c.x, c.y), game.cur, mod)
	elif game.cur != 0 and game.phase == SFGame.Phase.OVER:
		for c in game.current_cells():
			if c.y < ROWS + ABOVE:
				_tile(ci, cell_pos(c.x, c.y), SFArt.TILE_GRAY if curtain >= 0.0 else game.cur, Color(1, 1, 1, 0.8))
	# Aufblitzen beim Ablegen
	for f: Dictionary in _flash:
		var a: float = f["t"] / FLASH_TIME
		for c: Vector2i in f["cells"]:
			if c.y < ROWS + ABOVE and not (c.y in clearing):
				_tile(ci, cell_pos(c.x, c.y), SFArt.TILE_WHITE, Color(1, 1, 1, 0.55 * a))
	# Leuchten über dem ganzen Feld
	if _glow > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, size_px()), Color(_glow_color, _glow * 0.5))
	# Funken-Splitter (kleine Rauten)
	for p: Dictionary in _parts:
		var a: float = clampf(p["life"] / p["max"], 0.0, 1.0)
		var s: float = p["s"] * (0.6 + 0.4 * a)
		var r: float = p["rot"]
		var ctr: Vector2 = p["p"]
		var dx := Vector2(cos(r), sin(r)) * s
		var dy := Vector2(-sin(r), cos(r)) * s * 0.55
		ci.draw_colored_polygon(PackedVector2Array([ctr + dx, ctr + dy, ctr - dx, ctr - dy]), Color(p["c"], a))


## Volle Reihe beim Abräumen: erst aufleuchten, dann zur Mitte hin schrumpfen.
func _draw_clearing_cell(ci: CanvasItem, pos: Vector2, x: int, t: int, k: float) -> void:
	if k < 0.35:
		_tile(ci, pos, t)
		_tile(ci, pos, SFArt.TILE_WHITE, Color(1, 1, 1, k / 0.35 * 0.9))
		return
	var shrink := (k - 0.35) / 0.65
	var half := COLS * 0.5 * (1.0 - shrink)
	if absf(x + 0.5 - COLS * 0.5) > half:
		return
	var sz := CELL * (1.0 - shrink * 0.5)
	var off := (CELL - sz) * 0.5
	ci.draw_texture_rect_region(_atlas, Rect2(pos + Vector2(off, off), Vector2(sz, sz)),
		SFArt.tile_rect(CELL, SFArt.TILE_WHITE), Color(1, 1, 1, 1.0 - shrink * 0.6))
