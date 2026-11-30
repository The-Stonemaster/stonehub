class_name SFArt
extends RefCounted
## Grafik von Steinfall, komplett im Code erzeugt (keine fremden Assets):
## - Steine als geschliffene Edelsteine: vier Facetten um eine glänzende Tafel, dunkle Kante,
##   Glanzpunkt mit kleinem Funkeln (2000er/2010er-Konsolen-Look)
## - Geisterstein als Umriss, weißer und grauer Stein für Effekte und das Spielende
## - weicher Lichtpunkt für den Hintergrund
## - Farbthemen je Level, angelehnt an die wechselnden Monatsfarben des PSP-Menüs
##
## Atlas je Kachelgröße (wird einmal erzeugt und behalten): Kachel 1–7 Steine, 8 grau, 9 weiß,
## 10–16 Geister der Steine 1–7.

const COLORS := [
	Color(0, 0, 0, 0),
	Color8(64, 214, 240),    # I Aquamarin
	Color8(246, 206, 62),    # O Citrin
	Color8(178, 92, 230),    # T Amethyst
	Color8(80, 210, 104),    # S Smaragd
	Color8(236, 74, 90),     # Z Rubin
	Color8(72, 120, 240),    # J Saphir
	Color8(246, 152, 60),    # L Bernstein
]
const GRAY := Color8(128, 137, 146)
const TILE_GRAY := 8
const TILE_WHITE := 9
const TILE_GHOST := 9   ## + Steinart (1–7) → 10–16
const TILES := 17

## Hintergrund je Level: oben, unten, Akzent (Wellen, Rahmen, Lichtpunkte)
const THEMES := [
	{"name": "Wald", "top": Color8(10, 23, 16), "bottom": Color8(23, 51, 35), "accent": Color8(120, 208, 140)},
	{"name": "Ozean", "top": Color8(7, 18, 31), "bottom": Color8(18, 53, 82), "accent": Color8(95, 182, 232)},
	{"name": "Amethyst", "top": Color8(20, 11, 31), "bottom": Color8(51, 24, 77), "accent": Color8(185, 138, 240)},
	{"name": "Bernstein", "top": Color8(28, 16, 6), "bottom": Color8(74, 42, 12), "accent": Color8(242, 166, 90)},
	{"name": "Rubin", "top": Color8(30, 8, 12), "bottom": Color8(77, 20, 32), "accent": Color8(240, 122, 138)},
	{"name": "Türkis", "top": Color8(6, 26, 26), "bottom": Color8(15, 69, 69), "accent": Color8(94, 224, 208)},
	{"name": "Saphir", "top": Color8(8, 13, 36), "bottom": Color8(24, 36, 92), "accent": Color8(124, 155, 255)},
	{"name": "Citrin", "top": Color8(26, 22, 6), "bottom": Color8(74, 62, 14), "accent": Color8(240, 212, 102)},
	{"name": "Rosé", "top": Color8(31, 10, 22), "bottom": Color8(79, 26, 58), "accent": Color8(245, 155, 203)},
	{"name": "Smaragd", "top": Color8(4, 24, 14), "bottom": Color8(13, 68, 38), "accent": Color8(95, 227, 154)},
	{"name": "Nacht", "top": Color8(10, 10, 18), "bottom": Color8(34, 34, 58), "accent": Color8(168, 180, 216)},
	{"name": "Glut", "top": Color8(31, 12, 4), "bottom": Color8(82, 32, 8), "accent": Color8(255, 138, 76)},
]

static var _atlases := {}
static var _orb: ImageTexture


static func theme(level: int) -> Dictionary:
	return THEMES[(maxi(level, 1) - 1) % THEMES.size()]


static func color(t: int) -> Color:
	return COLORS[clampi(t, 0, 7)]


## Atlas für eine Kachelgröße in Pixeln (z. B. 34 im Spielfeld, 24/18 in der Vorschau).
static func atlas(cell: int) -> ImageTexture:
	if not _atlases.has(cell):
		_atlases[cell] = ImageTexture.create_from_image(make_atlas_image(cell))
	return _atlases[cell]


static func tile_rect(cell: int, tile: int) -> Rect2:
	return Rect2(tile * cell, 0, cell, cell)


static func make_atlas_image(s: int) -> Image:
	var img := Image.create_empty(s * TILES, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for t in range(1, 8):
		_gem(img, t * s, s, COLORS[t])
		_ghost(img, (TILE_GHOST + t) * s, s, COLORS[t])
	_gem(img, TILE_GRAY * s, s, GRAY)
	_gem(img, TILE_WHITE * s, s, Color(1, 1, 1))
	return img


## Abstand zum Rand eines abgerundeten Quadrats [a, b]² mit Eckradius r (negativ = innen).
static func _sdf(p: Vector2, a: float, b: float, r: float) -> float:
	var c := (a + b) * 0.5
	var half := (b - a) * 0.5 - r
	var q := Vector2(absf(p.x - c) - half, absf(p.y - c) - half)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


static func _gem(img: Image, ox: int, s: int, base: Color) -> void:
	var a := 1.0
	var b := s - 1.0
	var r := maxf(1.5, s * 0.13)
	var d := maxf(2.0, roundf(s * 0.23))   # Breite der Facetten
	var c := (a + b) * 0.5
	var t0 := a + d
	var t1 := b - d
	var hi := base.lerp(Color.WHITE, 0.55)
	var top := base.lerp(Color.WHITE, 0.34)
	var left := base.lerp(Color.WHITE, 0.14)
	var right := base.darkened(0.24)
	var bottom := base.darkened(0.42)
	var edge := base.darkened(0.62)
	for y in s:
		for x in s:
			var p := Vector2(x + 0.5, y + 0.5)
			var sd := _sdf(p, a, b, r)
			var alpha := clampf(0.5 - sd, 0.0, 1.0)
			if alpha <= 0.0:
				continue
			var col: Color
			var dx := p.x - c
			var dy := p.y - c
			var inner := p.x > t0 and p.x < t1 and p.y > t0 and p.y < t1
			if inner:
				# Tafel: Verlauf von hell (oben) nach etwas dunkler (unten), Glanz in der oberen Hälfte
				var k := (p.y - t0) / maxf(1.0, t1 - t0)
				col = base.lerp(Color.WHITE, 0.16 * (1.0 - k)).darkened(0.12 * k)
				if k < 0.42:
					col = col.lerp(Color.WHITE, 0.09)
				var e_lt := minf(p.x - t0, p.y - t0)
				var e_rb := minf(t1 - p.x, t1 - p.y)
				if e_lt < 1.0:
					col = col.lerp(hi, 0.45)
				elif e_rb < 1.0:
					col = col.darkened(0.18)
			elif absf(dx) > absf(dy):
				col = left if dx < 0.0 else right
			else:
				col = top if dy < 0.0 else bottom
			# feine Facettenkanten auf den Diagonalen
			if not inner and absf(absf(dx) - absf(dy)) < 0.6:
				col = col.lerp(hi, 0.22 if dy < 0.0 or dx < 0.0 else 0.08)
			# dunkle Außenkante
			if sd > -1.25:
				col = col.lerp(edge, 0.7)
			img.set_pixel(ox + x, y, Color(col.r, col.g, col.b, alpha))
	# Glanzpunkt oben links auf der Tafel und ein kleines Funkeln
	var gx := t0 + (t1 - t0) * 0.30
	var gy := t0 + (t1 - t0) * 0.28
	var gr := maxf(1.2, (t1 - t0) * 0.30)
	for y in range(int(t0), int(ceilf(t1))):
		for x in range(int(t0), int(ceilf(t1))):
			var q := Vector2((x + 0.5 - gx) / gr, (y + 0.5 - gy) / (gr * 0.7))
			var f := 1.0 - q.length()
			if f > 0.0:
				var old := img.get_pixel(ox + x, y)
				img.set_pixel(ox + x, y, Color(old.lerp(Color.WHITE, minf(0.55, f * 0.8)), old.a))
	if s >= 16:
		var sp := Vector2i(int(a + d * 0.55), int(a + d * 0.55))
		_blend(img, ox + sp.x, sp.y, 0.95)
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			_blend(img, ox + sp.x + o.x, sp.y + o.y, 0.5)


static func _blend(img: Image, x: int, y: int, k: float) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	var old := img.get_pixel(x, y)
	if old.a <= 0.0:
		return
	img.set_pixel(x, y, Color(old.lerp(Color.WHITE, k), old.a))


static func _ghost(img: Image, ox: int, s: int, base: Color) -> void:
	var a := 1.0
	var b := s - 1.0
	var r := maxf(1.5, s * 0.13)
	var d := maxf(2.0, roundf(s * 0.23))
	var line := base.lerp(Color.WHITE, 0.3)
	for y in s:
		for x in s:
			var p := Vector2(x + 0.5, y + 0.5)
			var sd := _sdf(p, a, b, r)
			var alpha := clampf(0.5 - sd, 0.0, 1.0)
			if alpha <= 0.0:
				continue
			var col := Color(base, 0.16)
			if sd > -2.2:
				col = Color(line, 0.85)
			else:
				var inner := _sdf(p, a + d, b - d, maxf(1.0, r * 0.5))
				if absf(inner) < 0.6:
					col = Color(line, 0.32)
			img.set_pixel(ox + x, y, Color(col.r, col.g, col.b, col.a * alpha))


## Weicher, runder Lichtpunkt (weiß, nach außen durchsichtig) für den Hintergrund und Funken.
static func orb() -> ImageTexture:
	if _orb == null:
		var n := 64
		var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var dist := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
				var f := clampf(1.0 - dist, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, f * f))
		_orb = ImageTexture.create_from_image(img)
	return _orb
