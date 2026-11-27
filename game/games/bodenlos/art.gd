class_name BodenlosArt
extends RefCounted
## Pixelgrafik von Bodenlos. Alles wird beim ersten Aufruf im Code erzeugt (keine fremden Assets).
## Weltmaßstab: 1 Kachel = 16×16 Pixel, Kamera-Zoom 4 → 320×200 sichtbare Weltpixel.

const TILE := 16

# Farben -----------------------------------------------------------------------
const SKY_TOP := Color8(58, 132, 204)
const SKY_BOTTOM := Color8(186, 228, 240)
const HILL_FAR := Color8(110, 170, 168)
const HILL_FAR_LIGHT := Color8(138, 194, 186)
const HILL_NEAR := Color8(64, 142, 86)
const HILL_NEAR_LIGHT := Color8(96, 176, 98)
const CLOUD := Color8(250, 252, 255)
const CLOUD_SHADE := Color8(214, 232, 244)

const GRASS_LIGHT := Color8(134, 214, 92)
const GRASS := Color8(70, 160, 66)
const GRASS_DARK := Color8(44, 112, 52)
const DIRT := Color8(150, 98, 60)
const DIRT_DARK := Color8(110, 68, 42)
const DIRT_LIGHT := Color8(182, 126, 80)
const DIRT_EDGE := Color8(82, 50, 34)

const STONE := Color8(146, 154, 174)
const STONE_LIGHT := Color8(196, 202, 216)
const STONE_DARK := Color8(92, 98, 124)
const STONE_EDGE := Color8(60, 62, 84)

const OUTLINE := Color8(26, 28, 44)

const BARK := Color8(122, 80, 48)
const BARK_DARK := Color8(84, 54, 34)
const BARK_LIGHT := Color8(160, 108, 66)
const LEAF := Color8(58, 146, 70)
const LEAF_LIGHT := Color8(104, 190, 88)
const LEAF_DARK := Color8(36, 102, 52)
const LEAF_EDGE := Color8(24, 70, 40)

## Farbtabelle für die Figuren-Pixelkarten
const PLAYER_PALETTE := {
	"k": Color8(26, 28, 44),     # Umriss
	"G": Color8(150, 216, 108),  # Kapuze hell
	"g": Color8(74, 156, 69),    # Kapuze
	"s": Color8(246, 204, 161),  # Haut
	"c": Color8(214, 98, 58),    # Tunika
	"C": Color8(244, 146, 88),   # Tunika hell
	"b": Color8(92, 58, 41),     # Stiefel
	"w": Color8(255, 255, 255),
}

# Figur (Blick nach rechts), 16×16, Füße in der untersten Zeile -------------------
const _HEAD := [
	"................",
	"......kkkkk.....",
	".....kGGGGGk....",
	"....kGGGgggGk...",
	"...kGGgkkkkkk...",
	"...kGgkssssssk..",
	"...kggkssksksk..",
	"...kggkssssssk..",
	"....kggkkkkkk...",
]
const _BODY := [
	".....kcccccck...",
	"....kscCCcccsk..",
	".....kcccccck...",
]
const _LEGS_IDLE := [
	".....kcckcck....",
	".....kbbkbbk....",
	".....kbbkbbbk...",
	".....kkk.kkkk...",
]
const _LEGS_RUN1 := [
	"....kcck.kcck...",
	"...kbbk...kbbk..",
	"...kbbk...kbbbk.",
	"...kkk.....kkkk.",
]
const _LEGS_RUN2 := [
	".....kccccck....",
	"......kbbbk.....",
	"......kbbbbk....",
	"......kkkkkk....",
]
const _LEGS_JUMP := [
	"....kcck.kcck...",
	"....kbbk..kbbk..",
	"....kkk...kkkk..",
	"................",
]
const _BODY_JUMP := [
	"..ks.kcccccck...",
	"...kscCCcccc.sk.",
	".....kcccccck...",
]

## Klettern: Figur von hinten, Arme oben am Stamm (zweites Bild = gespiegelt)
const _CLIMB := [
	"................",
	"..kk..kkkkk..kk.",
	"..ksk.kGGGk.ksk.",
	"...kskGGGGGksk..",
	"....kGGGgGGGk...",
	"....kGGgggGGk...",
	"....kGgggggGk...",
	".....kgggggk....",
	".....kcccccck...",
	"....kcCcccccck..",
	"....kcccccccck..",
	".....kccccck....",
	".....kcck.kck...",
	".....kbbk.kbbk..",
	".....kbbk..kbk..",
	".....kkk...kkk..",
]

enum Frame { IDLE, RUN1, RUN2, JUMP, FALL, CLIMB }

static var _built := false
static var player_sheet: ImageTexture  ## Frames nebeneinander, je 16×16
static var coin_frames: Array[ImageTexture] = []
static var spring_frames: Array[ImageTexture] = []  ## 0 = entspannt, 1 = gedrückt
static var flag_frames: Array[ImageTexture] = []
static var house_closed: ImageTexture
static var house_open: ImageTexture
static var sky: ImageTexture
static var hills_far: ImageTexture
static var hills_near: ImageTexture
static var clouds: ImageTexture


static func ensure() -> void:
	if _built:
		return
	_built = true
	_build_player()
	_build_coins()
	_build_springs()
	_build_flag()
	_build_house()
	_build_background()


static func tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


static func blank(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


## Pixelkarte (Zeichen → Farbe) in ein Bild malen.
static func paint_map(img: Image, rows: Array, palette: Dictionary, ox: int, oy: int) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if palette.has(ch):
				img.set_pixel(ox + x, oy + y, palette[ch])


# --- Figur --------------------------------------------------------------------

static func _build_player() -> void:
	var frames := [
		_HEAD + _BODY + _LEGS_IDLE,
		_HEAD + _BODY + _LEGS_RUN1,
		_HEAD + _BODY + _LEGS_RUN2,
		_HEAD + _BODY_JUMP + _LEGS_JUMP,
		_HEAD + _BODY_JUMP + _LEGS_IDLE,
		_CLIMB,
	]
	var img := blank(TILE * frames.size(), TILE)
	for i in frames.size():
		var rows: Array = frames[i]
		paint_map(img, rows, PLAYER_PALETTE, i * TILE, TILE - rows.size())
	player_sheet = tex(img)


# --- Münzen, Federn, Fahne, Haus ------------------------------------------------

static func _build_coins() -> void:
	var gold := Color8(248, 201, 72)
	var dark := Color8(176, 116, 24)
	var shine := Color8(255, 244, 176)
	for half_w: float in [4.6, 3.0, 1.2, 3.0]:
		var img := blank(TILE, TILE)
		for y in range(2, 14):
			for x in TILE:
				var dx := (x + 0.5 - 8.0) / maxf(half_w, 0.6)
				var dy := (y + 0.5 - 8.0) / 6.0
				var d := dx * dx + dy * dy
				if d <= 1.0:
					var c := gold
					if d > 0.62:
						c = dark
					elif dx < -0.25 and dy < 0.1:
						c = shine
					img.set_pixel(x, y, c)
		if half_w > 2.0:  # Prägung
			for y in range(6, 10):
				img.set_pixel(8, y, dark)
		coin_frames.append(tex(img))


static func _build_springs() -> void:
	var base := Color8(70, 74, 96)
	var coil := Color8(170, 176, 196)
	var coil_dark := Color8(110, 116, 140)
	var pad := Color8(226, 72, 72)
	var pad_light := Color8(255, 140, 130)
	for compressed in [false, true]:
		var img := blank(TILE, TILE)
		img.fill_rect(Rect2i(2, 14, 12, 2), base)
		var pad_y := 11 if compressed else 7
		for y in range(pad_y + 2, 14):
			var x := 5 if (y % 2 == 0) else 7
			img.fill_rect(Rect2i(x, y, 4, 1), coil if y % 2 == 0 else coil_dark)
		img.fill_rect(Rect2i(1, pad_y, 14, 2), pad)
		img.fill_rect(Rect2i(2, pad_y, 11, 1), pad_light)
		img.fill_rect(Rect2i(1, pad_y + 2, 14, 1), OUTLINE)
		spring_frames.append(tex(img))


static func _build_flag() -> void:
	var pole := Color8(214, 220, 232)
	var pole_dark := Color8(130, 136, 156)
	var ball := Color8(248, 201, 72)
	var cloth := Color8(120, 208, 140)
	var cloth_dark := Color8(66, 150, 92)
	for frame in 2:
		var img := blank(32, 64)
		img.fill_rect(Rect2i(3, 4, 2, 60), pole)
		img.fill_rect(Rect2i(4, 4, 1, 60), pole_dark)
		img.fill_rect(Rect2i(2, 0, 4, 4), ball)
		img.set_pixel(2, 0, Color(0, 0, 0, 0))
		img.set_pixel(5, 0, Color(0, 0, 0, 0))
		for x in range(5, 27):
			var t := (x - 5) / 22.0
			var wave := sin(t * PI * 2.0 + frame * PI) * 1.6 * t
			var top := 6.0 + t * 8.0 + wave
			var bottom := 26.0 - t * 8.0 + wave
			for y in range(int(top), int(bottom)):
				img.set_pixel(x, y, cloth_dark if (y > bottom - 3 or x > 24) else cloth)
		# Stern auf der Fahne
		for p: Vector2i in [Vector2i(11, 13), Vector2i(10, 14), Vector2i(11, 14), Vector2i(12, 14), Vector2i(11, 15)]:
			img.set_pixelv(p + Vector2i(0, int(sin(0.3 + frame * PI) * 0.5)), Color.WHITE)
		flag_frames.append(tex(img))


static func _build_house() -> void:
	for open in [false, true]:
		var img := blank(64, 72)
		var wall := Color8(236, 216, 172)
		var wall_dark := Color8(196, 170, 124)
		var roof := Color8(184, 72, 58)
		var roof_dark := Color8(132, 46, 42)
		var wood := Color8(124, 76, 44)
		var wood_dark := Color8(86, 50, 30)
		var glass := Color8(255, 226, 120)
		# Schornstein
		img.fill_rect(Rect2i(44, 4, 8, 16), Color8(150, 92, 74))
		img.fill_rect(Rect2i(43, 2, 10, 3), OUTLINE)
		# Wand
		img.fill_rect(Rect2i(4, 32, 56, 40), wall)
		img.fill_rect(Rect2i(4, 32, 2, 40), wall_dark)
		img.fill_rect(Rect2i(58, 32, 2, 40), wall_dark)
		for y in range(38, 72, 8):
			img.fill_rect(Rect2i(6, y, 52, 1), wall_dark)
		# Dach
		for y in range(6, 34):
			var half := int((y - 6) * 1.2) + 4
			for x in range(32 - half, 32 + half):
				if x < 0 or x >= 64:
					continue
				var c := roof
				if (y - 6) % 5 == 4:
					c = roof_dark
				img.set_pixel(x, y, c)
			if 32 - half >= 0:
				img.set_pixel(maxi(32 - half, 0), y, OUTLINE)
			if 32 + half - 1 < 64:
				img.set_pixel(mini(32 + half - 1, 63), y, OUTLINE)
		# Fenster
		for wx in [10, 44]:
			img.fill_rect(Rect2i(wx - 1, 41, 12, 12), OUTLINE)
			img.fill_rect(Rect2i(wx, 42, 10, 10), glass)
			img.fill_rect(Rect2i(wx + 4, 42, 2, 10), wood_dark)
			img.fill_rect(Rect2i(wx, 46, 10, 2), wood_dark)
		# Tür
		img.fill_rect(Rect2i(24, 47, 16, 25), OUTLINE)
		if open:
			img.fill_rect(Rect2i(25, 48, 14, 24), Color8(40, 24, 18))
			img.fill_rect(Rect2i(25, 48, 4, 24), wood)
		else:
			img.fill_rect(Rect2i(25, 48, 14, 24), wood)
			for x in range(28, 39, 4):
				img.fill_rect(Rect2i(x, 49, 1, 22), wood_dark)
			img.fill_rect(Rect2i(35, 59, 2, 2), glass)
		if open:
			house_open = tex(img)
		else:
			house_closed = tex(img)


# --- Hintergrund ----------------------------------------------------------------

static func _build_background() -> void:
	# Himmel mit geordnetem Dithering (Bayer 4×4) zwischen den Farbstufen
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var steps := 6
	var img := Image.create_empty(320, 200, false, Image.FORMAT_RGB8)
	for y in 200:
		var t := y / 199.0 * (steps - 1)
		for x in 320:
			var level := floori(t)
			var frac := t - level
			if frac * 16.0 > bayer[(y % 4) * 4 + (x % 4)] + 0.5:
				level += 1
			img.set_pixel(x, y, SKY_TOP.lerp(SKY_BOTTOM, float(level) / (steps - 1)))
	sky = tex(img)

	hills_far = tex(_hills(170, 72.0, [[2, 22.0, 0.3], [5, 9.0, 1.1], [9, 4.0, 2.0]], HILL_FAR, HILL_FAR_LIGHT))
	hills_near = tex(_hills(120, 50.0, [[3, 16.0, 1.4], [7, 7.0, 0.2], [13, 3.0, 0.8]], HILL_NEAR, HILL_NEAR_LIGHT))
	clouds = tex(_clouds())


## Wiederholbare Hügelkette 320 px breit; Wellen mit ganzzahliger Frequenz.
static func _hills(h: int, base: float, waves: Array, col: Color, light: Color) -> Image:
	var img := blank(320, h)
	for x in 320:
		var top := base
		for w: Array in waves:
			top -= sin(x / 320.0 * TAU * w[0] + w[2]) * w[1]
		var ti := clampi(int(top), 0, h - 1)
		for y in range(ti, h):
			img.set_pixel(x, y, light if y < ti + 2 else col)
	return img


static func _clouds() -> Image:
	var img := blank(320, 70)
	var puffs := [
		[30, 30, [[0, 0, 9], [10, -4, 11], [22, 0, 8], [12, 4, 8]]],
		[150, 18, [[0, 0, 7], [8, -3, 9], [18, 0, 7]]],
		[240, 40, [[0, 0, 8], [11, -5, 10], [23, -1, 9], [33, 2, 6]]],
	]
	# Erst der Schatten, dann die helle Wolke leicht nach oben versetzt darüber
	for pass_i in 2:
		var col := CLOUD_SHADE if pass_i == 0 else CLOUD
		var lift := 0.0 if pass_i == 0 else 2.0
		for cl: Array in puffs:
			for p: Array in cl[2]:
				var cx: float = cl[0] + p[0]
				var cy: float = cl[1] + p[1] - lift
				var r: float = p[2] - (1.0 if pass_i == 1 else 0.0)
				for y in range(int(cy - r) - 1, int(cy + r) + 2):
					for x in range(int(cx - r) - 1, int(cx + r) + 2):
						if y >= 0 and y < 70 and Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
							img.set_pixel(posmod(x, 320), y, col)
	return img


# --- Kacheln (werden pro Abschnitt in ein Bild gemalt) -----------------------------

## Malt eine Kachel an (px, py). n = Nachbarn [oben, rechts, unten, links] fest?
static func paint_tile(img: Image, kind: String, px: int, py: int, n: Array, seed_v: int) -> void:
	if kind == "#":
		_paint_ground(img, px, py, n, seed_v)
	elif kind == "B":
		_paint_stone(img, px, py, n, seed_v)
	elif kind == "T":
		_paint_trunk(img, px, py, n, seed_v)
	elif kind == "C" or kind == "K":
		_paint_crown(img, px, py, n, seed_v, kind == "K")


static func _hash(a: int, b: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663)
	return absi(h)


static func _paint_ground(img: Image, px: int, py: int, n: Array, seed_v: int) -> void:
	img.fill_rect(Rect2i(px, py, TILE, TILE), DIRT)
	for i in 6:
		var h := _hash(seed_v, i)
		var sx := h % TILE
		var sy := (h / TILE) % TILE
		img.set_pixel(px + sx, py + sy, DIRT_DARK if i % 2 == 0 else DIRT_LIGHT)
		if sx < TILE - 1:
			img.set_pixel(px + sx + 1, py + sy, DIRT_DARK if i % 2 == 0 else DIRT_LIGHT)
	if not n[0]:  # Gras oben
		img.fill_rect(Rect2i(px, py, TILE, 4), GRASS)
		img.fill_rect(Rect2i(px, py, TILE, 1), GRASS_LIGHT)
		for x in TILE:
			var h := _hash(seed_v + x, 7) % 5
			if h == 0:
				img.set_pixel(px + x, py + 4, GRASS)
				img.set_pixel(px + x, py + 5, GRASS_DARK)
			elif h == 1:
				img.set_pixel(px + x, py + 4, GRASS_DARK)
			if h == 2:
				img.set_pixel(px + x, py + 1, GRASS_LIGHT)
	if not n[1]:
		img.fill_rect(Rect2i(px + TILE - 1, py, 1, TILE), DIRT_EDGE)
	if not n[3]:
		img.fill_rect(Rect2i(px, py, 1, TILE), DIRT_EDGE)
	if not n[2]:
		img.fill_rect(Rect2i(px, py + TILE - 1, TILE, 1), DIRT_EDGE)


static func _paint_stone(img: Image, px: int, py: int, n: Array, seed_v: int) -> void:
	img.fill_rect(Rect2i(px, py, TILE, TILE), STONE)
	# Mauerwerk: zwei Reihen, versetzte Fugen
	img.fill_rect(Rect2i(px, py + 7, TILE, 1), STONE_DARK)
	img.fill_rect(Rect2i(px, py + 15, TILE, 1), STONE_DARK)
	img.fill_rect(Rect2i(px + 11, py, 1, 7), STONE_DARK)
	img.fill_rect(Rect2i(px + 4, py + 8, 1, 7), STONE_DARK)
	img.fill_rect(Rect2i(px, py, 11, 1), STONE_LIGHT)
	img.fill_rect(Rect2i(px + 12, py, 4, 1), STONE_LIGHT)
	img.fill_rect(Rect2i(px, py + 8, 4, 1), STONE_LIGHT)
	img.fill_rect(Rect2i(px + 5, py + 8, 11, 1), STONE_LIGHT)
	if _hash(seed_v, 3) % 3 == 0:
		img.set_pixel(px + 7, py + 3, STONE_DARK)
		img.set_pixel(px + 8, py + 4, STONE_DARK)
	if not n[0]:
		img.fill_rect(Rect2i(px, py, TILE, 1), STONE_EDGE)
	if not n[1]:
		img.fill_rect(Rect2i(px + TILE - 1, py, 1, TILE), STONE_EDGE)
	if not n[2]:
		img.fill_rect(Rect2i(px, py + TILE - 1, TILE, 1), STONE_EDGE)
	if not n[3]:
		img.fill_rect(Rect2i(px, py, 1, TILE), STONE_EDGE)



## Stamm: 10 Pixel breit, mittig in der Kachel, senkrechte Rinde. Unten am Boden etwas breiter.
static func _paint_trunk(img: Image, px: int, py: int, n: Array, seed_v: int) -> void:
	img.fill_rect(Rect2i(px + 3, py, 10, TILE), BARK)
	img.fill_rect(Rect2i(px + 3, py, 1, TILE), OUTLINE)
	img.fill_rect(Rect2i(px + 12, py, 1, TILE), OUTLINE)
	img.fill_rect(Rect2i(px + 4, py, 2, TILE), BARK_LIGHT)
	img.fill_rect(Rect2i(px + 10, py, 2, TILE), BARK_DARK)
	for i in 3:
		var h := _hash(seed_v, i + 11)
		var x := 6 + (h % 4)
		var y := (h / 4) % 12
		img.fill_rect(Rect2i(px + x, py + y, 1, 4), BARK_DARK)
	if not n[2]:  # Wurzelansatz über dem Boden
		img.fill_rect(Rect2i(px + 1, py + 12, 14, 4), BARK)
		img.fill_rect(Rect2i(px + 1, py + 12, 1, 4), OUTLINE)
		img.fill_rect(Rect2i(px + 14, py + 12, 1, 4), OUTLINE)
		img.fill_rect(Rect2i(px + 2, py + 12, 2, 4), BARK_LIGHT)
		img.fill_rect(Rect2i(px + 12, py + 12, 2, 4), BARK_DARK)


## Krone: eckiger Laubblock. Oben Lichtkante, unten Schatten, außen dunkler Rand.
## In der Stammspalte (K) schimmert der Stamm als dunkler Streifen durch → man sieht, wo man klettert.
static func _paint_crown(img: Image, px: int, py: int, n: Array, seed_v: int, trunk: bool) -> void:
	img.fill_rect(Rect2i(px, py, TILE, TILE), LEAF)
	for i in 7:
		var h := _hash(seed_v, i + 3)
		var x := h % 15
		var y := (h / 16) % 15
		img.fill_rect(Rect2i(px + x, py + y, 2, 2), LEAF_LIGHT if i % 3 == 0 else LEAF_DARK)
	if trunk:
		img.fill_rect(Rect2i(px + 6, py, 4, TILE), LEAF_DARK)
	if not n[0]:
		img.fill_rect(Rect2i(px, py, TILE, 1), LEAF_EDGE)
		img.fill_rect(Rect2i(px, py + 1, TILE, 2), LEAF_LIGHT)
	if not n[2]:
		img.fill_rect(Rect2i(px, py + TILE - 3, TILE, 2), LEAF_DARK)
		img.fill_rect(Rect2i(px, py + TILE - 1, TILE, 1), LEAF_EDGE)
		if trunk:
			img.fill_rect(Rect2i(px + 3, py + TILE - 1, 10, 1), BARK_DARK)
	if not n[1]:
		img.fill_rect(Rect2i(px + TILE - 1, py, 1, TILE), LEAF_EDGE)
	if not n[3]:
		img.fill_rect(Rect2i(px, py, 1, TILE), LEAF_EDGE)
