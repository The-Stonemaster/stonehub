class_name SFLogo
extends Node2D
## Schriftzug „STEINFALL“ aus kleinen Edelstein-Steinen (Pixelschrift 5×7 als Raster).
## Beim Öffnen fallen die Buchstaben nacheinander herab und landen mit einem leisen Klacken.

const TEXT := "STEINFALL"
const TILE := 14
const LETTER_COLORS := [5, 7, 2, 4, 1, 6, 3, 5, 7]   ## Rubin, Bernstein, Citrin, Smaragd, Aquamarin …
const DROP := 0.42      ## Fallzeit je Buchstabe
const STAGGER := 0.07   ## Abstand zwischen den Buchstaben
const LAND_SOUND := "sf_logo"

var _t := -1.0
var _landed: Array[bool] = []
var _cells: Array = []  ## je Buchstabe: Array[Vector2i] der belegten Rasterpunkte


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var t := PixelFont.normalize(TEXT)
	for i in t.length():
		var pts: Array[Vector2i] = []
		var img := PixelFont.make_image(t[i])
		for y in PixelFont.H:
			for x in PixelFont.W:
				if img.get_pixel(x, y).a > 0.5:
					pts.append(Vector2i(x, y))
		_cells.append(pts)
		_landed.append(true)
	set_process(false)


static func width() -> float:
	return (TEXT.length() * (PixelFont.W + PixelFont.SPACING) - PixelFont.SPACING) * TILE


static func height() -> float:
	return PixelFont.H * TILE


func play_intro() -> void:
	_t = 0.0
	for i in _landed.size():
		_landed[i] = false
	set_process(true)
	queue_redraw()


func intro_done() -> bool:
	return _t < 0.0


func _process(delta: float) -> void:
	_t += delta
	for i in _landed.size():
		if not _landed[i] and _t >= i * STAGGER + DROP:
			_landed[i] = true
			StonehubSound.play(LAND_SOUND, -6.0, 0.9 + i * 0.03)
	if _t > (_landed.size() - 1) * STAGGER + DROP + 0.3:
		_t = -1.0
		set_process(false)
	queue_redraw()


## Fallhöhe eines Buchstabens: beschleunigt fallen, kurz nachfedern.
func _offset(i: int) -> float:
	if _t < 0.0:
		return 0.0
	var lt := _t - i * STAGGER
	if lt <= 0.0:
		return -420.0
	if lt < DROP:
		var k := lt / DROP
		return -420.0 * (1.0 - k * k)
	var after := lt - DROP
	return -10.0 * exp(-after * 14.0) * absf(sin(after * 22.0))


func _draw() -> void:
	var atlas := SFArt.atlas(TILE)
	var step := (PixelFont.W + PixelFont.SPACING) * TILE
	for i in _cells.size():
		var oy := _offset(i)
		var tile: int = LETTER_COLORS[i % LETTER_COLORS.size()]
		for c: Vector2i in _cells[i]:
			var pos := Vector2(i * step + c.x * TILE, c.y * TILE + oy)
			draw_texture_rect_region(atlas, Rect2(pos + Vector2(3, 4), Vector2(TILE, TILE)), SFArt.tile_rect(TILE, tile),
				Color(0, 0, 0, 0.35))
		for c: Vector2i in _cells[i]:
			var pos := Vector2(i * step + c.x * TILE, c.y * TILE + oy)
			draw_texture_rect_region(atlas, Rect2(pos, Vector2(TILE, TILE)), SFArt.tile_rect(TILE, tile))
