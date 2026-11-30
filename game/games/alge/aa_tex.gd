class_name AATex
extends RefCounted
## Texturen von Alge Alge Alge, komplett im Code gezeichnet (keine fremden Assets):
##   Symbol-Atlas  8 Symbole × 4 Varianten (normal, golden, mit Ticket, verwischt) auf cremefarbenem Walzenband
##   Glücksbringer-Atlas  32×32-Pixelbilder aller Glücksbringer + Sonderbilder (?, Schloss, neuer Platz)
##   Teppich  Spielhallen-Teppich mit Neon-Formen (kachelbar)

const SYM := 32           ## Pixelgröße eines Symbols
const CELL := 40          ## Atlas-Zelle (Symbol + Rand)
const VARIANTS := 4       ## normal, gold, ticket, blur
const V_NORMAL := 0
const V_GOLD := 1
const V_TICKET := 2
const V_BLUR := 3
const ICON := 32
const ICON_COLS := 8
const EXTRA_ICONS := ["unbekannt", "schloss", "platz"]

const OUTLINE := Color8(28, 18, 30)
const CREAM := Color8(246, 236, 212)
const CREAM_DARK := Color8(214, 198, 168)

static var _cache := {}


# --- Kleine Zeichenfläche -------------------------------------------------------------------------

class Canvas extends RefCounted:
	var img: Image
	var w := 0
	var h := 0

	func _init(p_w: int, p_h: int, fill := Color(0, 0, 0, 0)) -> void:
		w = p_w
		h = p_h
		img = Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(fill)

	func px(x: int, y: int, c: Color) -> void:
		if x >= 0 and y >= 0 and x < w and y < h:
			img.set_pixel(x, y, c)

	func get_px(x: int, y: int) -> Color:
		if x >= 0 and y >= 0 and x < w and y < h:
			return img.get_pixel(x, y)
		return Color(0, 0, 0, 0)

	func rect(x: int, y: int, rw: int, rh: int, c: Color) -> void:
		for yy in range(y, y + rh):
			for xx in range(x, x + rw):
				px(xx, yy, c)

	func ellipse(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
		for yy in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
			for xx in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
				var dx := (xx + 0.5 - cx) / rx
				var dy := (yy + 0.5 - cy) / ry
				if dx * dx + dy * dy <= 1.0:
					px(xx, yy, c)

	func circle(cx: float, cy: float, r: float, c: Color) -> void:
		ellipse(cx, cy, r, r, c)

	func ring(cx: float, cy: float, r0: float, r1: float, c: Color) -> void:
		for yy in range(int(floor(cy - r1)), int(ceil(cy + r1)) + 1):
			for xx in range(int(floor(cx - r1)), int(ceil(cx + r1)) + 1):
				var d := Vector2(xx + 0.5 - cx, yy + 0.5 - cy).length()
				if d >= r0 and d <= r1:
					px(xx, yy, c)

	func line(x0: float, y0: float, x1: float, y1: float, c: Color, thick := 1.0) -> void:
		var steps := int(maxf(absf(x1 - x0), absf(y1 - y0)) * 2.0) + 1
		for i in steps + 1:
			var t := float(i) / steps
			var x := lerpf(x0, x1, t)
			var y := lerpf(y0, y1, t)
			if thick <= 1.0:
				px(int(floor(x)), int(floor(y)), c)
			else:
				circle(x, y, thick * 0.5, c)

	## Gefülltes Vieleck (Punkte in Pixelkoordinaten).
	func poly(pts: Array, c: Color) -> void:
		var p := PackedVector2Array(pts)
		var miny := h
		var maxy := 0
		for v in p:
			miny = mini(miny, int(floor(v.y)))
			maxy = maxi(maxy, int(ceil(v.y)))
		for yy in range(maxi(0, miny), mini(h, maxy + 1)):
			for xx in w:
				if Geometry2D.is_point_in_polygon(Vector2(xx + 0.5, yy + 0.5), p):
					px(xx, yy, c)

	## 1 Pixel dunkle Kontur um alles Deckende.
	func outline(c := AATex.OUTLINE) -> void:
		var src := img.duplicate() as Image
		for yy in h:
			for xx in w:
				if src.get_pixel(xx, yy).a > 0.5:
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q := Vector2i(xx, yy) + d
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixel(q.x, q.y).a > 0.5:
						img.set_pixel(xx, yy, c)
						break

	func blit(src: Image, ox: int, oy: int) -> void:
		for yy in src.get_height():
			for xx in src.get_width():
				var c := src.get_pixel(xx, yy)
				if c.a <= 0.01:
					continue
				var d := get_px(ox + xx, oy + yy)
				px(ox + xx, oy + yy, d.lerp(Color(c.r, c.g, c.b, 1.0), c.a) if d.a > 0.0 else c)


# --- Symbole --------------------------------------------------------------------------------------

static func symbol_image(s: int) -> Image:
	var c := Canvas.new(SYM, SYM)
	match s:
		0:  # Kirsche
			c.line(16, 4, 10, 18, Color8(70, 140, 50), 2.0)
			c.line(16, 4, 22, 19, Color8(70, 140, 50), 2.0)
			c.poly([Vector2(16, 4), Vector2(25, 2), Vector2(27, 6), Vector2(19, 7)], Color8(90, 175, 60))
			c.circle(10, 22, 6.5, Color8(214, 30, 52))
			c.circle(22, 23, 6.5, Color8(196, 22, 44))
			c.circle(8, 20, 2.0, Color8(255, 150, 160))
			c.circle(20, 21, 2.0, Color8(255, 140, 150))
		1:  # Zitrone
			c.ellipse(16, 18, 12.5, 9.5, Color8(250, 214, 40))
			c.poly([Vector2(3, 18), Vector2(0, 17), Vector2(4, 15)], Color8(250, 214, 40))
			c.poly([Vector2(29, 18), Vector2(32, 19), Vector2(28, 21)], Color8(250, 214, 40))
			c.ellipse(19, 22, 8, 4, Color8(226, 182, 24))
			c.ellipse(12, 14, 4, 2.2, Color8(255, 246, 170))
			c.poly([Vector2(17, 9), Vector2(23, 3), Vector2(26, 5), Vector2(20, 10)], Color8(90, 175, 60))
		2:  # Traube
			c.line(16, 3, 16, 9, Color8(110, 80, 40), 2.0)
			c.poly([Vector2(16, 6), Vector2(25, 3), Vector2(26, 8), Vector2(18, 9)], Color8(90, 175, 60))
			var g := Color8(134, 60, 170)
			var gd := Color8(104, 40, 140)
			for p: Vector3 in [Vector3(10, 12, 0), Vector3(16, 11, 1), Vector3(22, 12, 0), Vector3(7, 18, 1),
					Vector3(13, 18, 0), Vector3(19, 18, 1), Vector3(25, 18, 0), Vector3(10, 24, 0), Vector3(16, 24, 1),
					Vector3(22, 24, 0), Vector3(13, 29, 1), Vector3(19, 29, 0)]:
				c.circle(p.x, p.y, 3.8, gd if p.z > 0.5 else g)
			for p: Vector2 in [Vector2(9, 11), Vector2(15, 10), Vector2(12, 17), Vector2(18, 17), Vector2(15, 23)]:
				c.px(int(p.x), int(p.y), Color8(220, 180, 240))
		3:  # Melone (Scheibe)
			c.poly([Vector2(1, 12), Vector2(31, 12), Vector2(28, 21), Vector2(16, 28), Vector2(4, 21)], Color8(40, 140, 60))
			c.poly([Vector2(3, 12), Vector2(29, 12), Vector2(26, 19), Vector2(16, 25), Vector2(6, 19)], Color8(240, 240, 220))
			c.poly([Vector2(4, 12), Vector2(28, 12), Vector2(25, 18), Vector2(16, 23), Vector2(7, 18)], Color8(232, 58, 70))
			for p: Vector2 in [Vector2(10, 15), Vector2(15, 17), Vector2(20, 15), Vector2(17, 20), Vector2(13, 20), Vector2(23, 14)]:
				c.rect(int(p.x), int(p.y), 1, 2, Color8(30, 20, 20))
			c.rect(4, 12, 24, 1, Color8(255, 120, 130))
		4:  # Glocke
			var gold := Color8(240, 186, 40)
			c.poly([Vector2(16, 4), Vector2(22, 7), Vector2(24, 14), Vector2(25, 22), Vector2(29, 25), Vector2(3, 25),
				Vector2(7, 22), Vector2(8, 14), Vector2(10, 7)], gold)
			c.rect(14, 2, 4, 3, Color8(200, 150, 30))
			c.rect(3, 24, 26, 3, Color8(214, 160, 30))
			c.circle(16, 28, 3, Color8(180, 130, 30))
			c.poly([Vector2(11, 9), Vector2(13, 7), Vector2(12, 20), Vector2(10, 20)], Color8(255, 236, 150))
		5:  # BAR
			c.rect(2, 9, 28, 15, Color8(30, 30, 40))
			c.rect(2, 9, 28, 2, Color8(70, 70, 90))
			_pixel_word(c, "BAR", 5, 12, Color8(255, 220, 60))
		6:  # Sieben
			var red := Color8(226, 32, 40)
			c.poly([Vector2(5, 4), Vector2(28, 4), Vector2(28, 9), Vector2(17, 29), Vector2(10, 29), Vector2(20, 10),
				Vector2(5, 10)], red)
			c.poly([Vector2(7, 5), Vector2(26, 5), Vector2(26, 7), Vector2(8, 7)], Color8(255, 140, 140))
			c.poly([Vector2(16, 13), Vector2(18, 12), Vector2(12, 26), Vector2(11, 26)], Color8(150, 16, 24))
		7:  # Alge: drei Wedel, die gemeinsam in der Strömung wogen, auf einem Stein, mit Luftblasen
			var cols := [Color8(64, 180, 84), Color8(40, 146, 70), Color8(84, 200, 104)]
			var bases := [8.5, 16.0, 23.5]
			var tops := [8, 3, 10]
			for i in 3:
				var col: Color = cols[i]
				for y in range(tops[i], 29):
					var k := float(29 - y) / float(29 - tops[i])
					var x: float = bases[i] + sin(y * 0.45 + i * 0.4) * 1.7 * k
					var xi := int(round(x))
					c.rect(xi - 1, y, 3, 1, col)
					c.px(xi, y, col.lightened(0.25))
				c.circle(bases[i] + sin(tops[i] * 0.45 + i * 0.4) * 1.7, tops[i] + 0.5, 1.6, col)
			c.ellipse(16, 29, 12, 2.6, Color8(150, 140, 130))
			c.ellipse(12, 28, 4, 1.2, Color8(195, 185, 175))
			c.ring(28, 8, 1.0, 2.2, Color8(150, 220, 255))
			c.ring(27, 3, 0.5, 1.5, Color8(150, 220, 255))
	c.outline()
	return c.img


static func _pixel_word(c: Canvas, word: String, x: int, y: int, col: Color) -> void:
	var font := {"B": "11.|1.1|11.|1.1|11.", "A": ".1.|1.1|111|1.1|1.1", "R": "11.|1.1|11.|1.1|1.1",
		"F": "111|1..|11.|1..|1..", "E": "111|1..|11.|1..|111", "I": "111|.1.|.1.|.1.|111", "+": "...|.1.|111|.1.|...",
		"?": "11.|..1|.1.|...|.1.", "2": "111|..1|111|1..|111", "3": "111|..1|.11|..1|111"}
	var cx := x
	for ch in word:
		var g: String = font.get(ch, "")
		var rows := g.split("|")
		for ry in rows.size():
			for rx in rows[ry].length():
				if rows[ry][rx] == "1":
					c.rect(cx + rx * 2, y + ry * 2, 2, 2, col)
		cx += 8


## Symbol-Atlas als Image (CELL×CELL je Feld, Spalte = Symbol, Zeile = Variante).
static func symbol_atlas_image() -> Image:
	var atlas := Canvas.new(CELL * AASym.COUNT, CELL * VARIANTS)
	for s in AASym.COUNT:
		var sym := symbol_image(s)
		for v in VARIANTS:
			var ox := s * CELL
			var oy := v * CELL
			_cell_background(atlas, ox, oy)
			var img := sym
			if v == V_GOLD:
				img = _gold_tint(sym)
			atlas.blit(img, ox + (CELL - SYM) / 2, oy + (CELL - SYM) / 2)
			if v == V_GOLD:
				_sparkle(atlas, ox + 7, oy + 8)
				_sparkle(atlas, ox + 32, oy + 30)
			elif v == V_TICKET:
				_ticket_badge(atlas, ox + 24, oy + 28)
	# Verwischte Variante aus der normalen Zeile
	var src := atlas.img.duplicate() as Image
	for s in AASym.COUNT:
		for yy in CELL:
			for xx in CELL:
				var acc := Color(0, 0, 0, 0)
				var n := 0
				for k in range(-6, 7):
					var sy := posmod(yy + k, CELL)
					acc += src.get_pixel(s * CELL + xx, sy)
					n += 1
				atlas.img.set_pixel(s * CELL + xx, V_BLUR * CELL + yy, acc / n)
	return atlas.img


static func _cell_background(c: Canvas, ox: int, oy: int) -> void:
	for yy in CELL:
		var t := absf(float(yy) / (CELL - 1) - 0.5) * 2.0
		var col := CREAM.lerp(CREAM_DARK, t * t * 0.8)
		for xx in CELL:
			c.px(ox + xx, oy + yy, col)
	c.rect(ox, oy, CELL, 1, CREAM_DARK.darkened(0.15))
	c.rect(ox, oy + CELL - 1, CELL, 1, CREAM_DARK.darkened(0.15))


static func _gold_tint(src: Image) -> Image:
	var img := src.duplicate() as Image
	for yy in img.get_height():
		for xx in img.get_width():
			var c := img.get_pixel(xx, yy)
			if c.a < 0.5:
				continue
			var l := c.get_luminance()
			if c.r < 0.15 and c.g < 0.15 and c.b < 0.2:  # Kontur bleibt dunkel
				img.set_pixel(xx, yy, Color8(90, 55, 10))
				continue
			img.set_pixel(xx, yy, Color8(150, 96, 12).lerp(Color8(255, 236, 120), clampf(l * 1.3, 0.0, 1.0)))
	return img


static func _sparkle(c: Canvas, x: int, y: int) -> void:
	var w := Color(1, 1, 0.85)
	c.px(x, y, w)
	c.px(x - 1, y, w)
	c.px(x + 1, y, w)
	c.px(x, y - 1, w)
	c.px(x, y + 1, w)
	c.px(x - 2, y, Color(1, 0.9, 0.5))
	c.px(x + 2, y, Color(1, 0.9, 0.5))
	c.px(x, y - 2, Color(1, 0.9, 0.5))
	c.px(x, y + 2, Color(1, 0.9, 0.5))


static func _ticket_badge(c: Canvas, x: int, y: int) -> void:
	c.rect(x - 1, y - 1, 14, 9, OUTLINE)
	c.rect(x, y, 12, 7, Color8(255, 140, 40))
	c.rect(x + 1, y + 1, 10, 1, Color8(255, 200, 120))
	c.px(x, y + 3, OUTLINE)
	c.px(x + 11, y + 3, OUTLINE)
	for i in 3:
		c.px(x + 4 + i * 2, y + 4, Color8(150, 60, 10))


static func symbol_atlas() -> ImageTexture:
	if not _cache.has("sym"):
		_cache["sym"] = ImageTexture.create_from_image(symbol_atlas_image())
	return _cache["sym"]


## UV-Rechteck einer Atlas-Zelle (0..1).
static func symbol_uv(s: int, variant: int) -> Rect2:
	var w := float(CELL * AASym.COUNT)
	var h := float(CELL * VARIANTS)
	return Rect2(s * CELL / w, variant * CELL / h, CELL / w, CELL / h)


## Einzelnes Symbol als kleine Textur (für Tabellen und Anzeige).
static func symbol_texture(s: int) -> ImageTexture:
	var key := "s%d" % s
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(symbol_image(s))
	return _cache[key]


# --- Glücksbringer --------------------------------------------------------------------------------

static func icon_count() -> int:
	return AACharms.LIST.size() + EXTRA_ICONS.size()


static func icon_slot(id: String) -> int:
	var i := AACharms.icon_index(id)
	if i >= 0:
		return i
	var e := EXTRA_ICONS.find(id)
	return AACharms.LIST.size() + (e if e >= 0 else 0)


static func icon_atlas() -> ImageTexture:
	if not _cache.has("icons"):
		var n := icon_count()
		var rows := int(ceil(float(n) / ICON_COLS))
		var atlas := Canvas.new(ICON * ICON_COLS, ICON * rows)
		for i in n:
			var id: String = AACharms.LIST[i]["id"] if i < AACharms.LIST.size() else EXTRA_ICONS[i - AACharms.LIST.size()]
			atlas.blit(charm_image(id), (i % ICON_COLS) * ICON, (i / ICON_COLS) * ICON)
		_cache["icons_img"] = atlas.img
		_cache["icons"] = ImageTexture.create_from_image(atlas.img)
	return _cache["icons"]


static func icon_region(id: String) -> Rect2:
	var i := icon_slot(id)
	return Rect2((i % ICON_COLS) * ICON, (i / ICON_COLS) * ICON, ICON, ICON)


## Einzelbild als Textur (für Sprite3D).
static func icon_texture(id: String) -> AtlasTexture:
	var key := "ic_" + id
	if not _cache.has(key):
		var at := AtlasTexture.new()
		at.atlas = icon_atlas()
		at.region = icon_region(id)
		_cache[key] = at
	return _cache[key]


static func charm_image(id: String) -> Image:
	var c := Canvas.new(ICON, ICON)
	match id:
		"kirschlolli":
			c.rect(15, 16, 2, 15, Color8(240, 240, 240))
			c.circle(16, 11, 9, Color8(220, 30, 60))
			c.ring(16, 11, 3, 5, Color8(255, 170, 190))
			c.circle(12, 7, 1.6, Color8(255, 220, 230))
		"brausepulver":
			c.poly([Vector2(7, 6), Vector2(25, 6), Vector2(25, 28), Vector2(7, 28)], Color8(250, 214, 40))
			for i in 6:
				c.px(7 + i * 3, 5, Color8(250, 214, 40))
				c.px(8 + i * 3, 4, Color8(250, 214, 40))
			c.rect(9, 13, 14, 8, Color8(255, 255, 255))
			c.line(11, 19, 15, 14, Color8(240, 80, 40), 2.0)
			c.line(15, 14, 17, 18, Color8(240, 80, 40), 2.0)
			c.line(17, 18, 21, 14, Color8(240, 80, 40), 2.0)
			for p: Vector2 in [Vector2(5, 3), Vector2(27, 9), Vector2(28, 24)]:
				c.px(int(p.x), int(p.y), Color(1, 1, 0.8))
		"traubenzucker":
			for p: Vector2 in [Vector2(6, 17), Vector2(16, 17), Vector2(11, 7)]:
				c.rect(int(p.x), int(p.y), 10, 10, Color8(250, 250, 250))
				c.rect(int(p.x), int(p.y), 10, 2, Color8(255, 255, 255))
				c.rect(int(p.x) + 8, int(p.y) + 2, 2, 8, Color8(200, 200, 215))
				c.rect(int(p.x) + 3, int(p.y) + 4, 4, 3, Color8(150, 80, 190))
		"kaugummi":
			c.poly([Vector2(3, 12), Vector2(8, 15), Vector2(8, 19), Vector2(3, 22)], Color8(255, 120, 190))
			c.poly([Vector2(29, 12), Vector2(24, 15), Vector2(24, 19), Vector2(29, 22)], Color8(255, 120, 190))
			c.circle(16, 17, 9, Color8(80, 200, 100))
			c.circle(13, 13, 3, Color8(190, 255, 200))
		"fahrradklingel":
			c.rect(4, 22, 24, 4, Color8(120, 120, 130))
			c.ellipse(16, 18, 11, 8, Color8(200, 205, 215))
			c.rect(5, 18, 22, 4, Color8(200, 205, 215))
			c.ellipse(12, 14, 4, 2, Color8(250, 250, 255))
			c.rect(14, 8, 4, 3, Color8(150, 150, 160))
			c.line(24, 20, 30, 15, Color8(60, 60, 70), 2.0)
		"kronkorken":
			for i in 16:
				var a := TAU * i / 16.0
				c.circle(16 + cos(a) * 11, 16 + sin(a) * 11, 3, Color8(210, 40, 40))
			c.circle(16, 16, 11, Color8(220, 50, 50))
			c.circle(16, 16, 7, Color8(240, 240, 240))
			c.poly([Vector2(16, 11), Vector2(17.5, 15), Vector2(21, 15), Vector2(18, 17.5), Vector2(19, 21), Vector2(16, 19),
				Vector2(13, 21), Vector2(14, 17.5), Vector2(11, 15), Vector2(14.5, 15)], Color8(220, 50, 50))
		"anstecker":
			c.circle(16, 16, 13, Color8(50, 110, 220))
			c.ring(16, 16, 11, 13, Color8(250, 250, 255))
			c.poly([Vector2(10, 8), Vector2(23, 8), Vector2(23, 11), Vector2(17, 24), Vector2(13, 24), Vector2(19, 11), Vector2(10, 11)],
				Color8(240, 40, 50))
		"aquarium":
			c.rect(3, 9, 26, 19, Color8(140, 210, 240))
			c.rect(3, 13, 26, 15, Color8(60, 150, 220))
			c.rect(3, 9, 26, 2, Color8(80, 80, 90))
			for i in 3:
				for y in range(17, 27):
					c.px(7 + i * 4 + int(round(sin(y * 0.6 + i) * 1.2)), y, Color8(60, 190, 80))
			c.ellipse(21, 19, 3.5, 2.2, Color8(255, 140, 30))
			c.poly([Vector2(24, 19), Vector2(27, 17), Vector2(27, 21)], Color8(255, 140, 30))
			c.px(20, 18, OUTLINE)
			c.rect(3, 27, 26, 2, Color8(210, 180, 120))
		"obstsalat":
			c.circle(10, 13, 4.5, Color8(220, 30, 50))
			c.circle(18, 11, 4.5, Color8(250, 210, 40))
			c.circle(23, 15, 4, Color8(140, 70, 180))
			c.circle(14, 16, 4, Color8(90, 200, 90))
			c.poly([Vector2(3, 16), Vector2(29, 16), Vector2(25, 26), Vector2(7, 26)], Color8(230, 230, 240))
			c.rect(6, 18, 20, 2, Color8(120, 180, 255))
		"fruchtgummi":
			var r := Color8(240, 60, 70)
			c.circle(16, 9, 6, r)
			c.circle(11, 4.5, 2.5, r)
			c.circle(21, 4.5, 2.5, r)
			c.ellipse(16, 20, 8, 9, r)
			c.circle(9, 16, 3, r)
			c.circle(23, 16, 3, r)
			c.circle(11, 28, 3, r)
			c.circle(21, 28, 3, r)
			c.circle(13, 18, 2, Color8(255, 170, 170))
			c.px(14, 8, OUTLINE)
			c.px(18, 8, OUTLINE)
		"magnet":
			c.ring(16, 14, 5, 11, Color8(220, 40, 40))
			c.rect(5, 14, 6, 10, Color8(220, 40, 40))
			c.rect(21, 14, 6, 10, Color8(220, 40, 40))
			c.rect(11, 14, 10, 12, Color(0, 0, 0, 0))
			c.rect(5, 24, 6, 5, Color8(220, 220, 230))
			c.rect(21, 24, 6, 5, Color8(220, 220, 230))
			c.rect(8, 6, 4, 2, Color8(255, 150, 150))
		"giesskanne":
			c.rect(8, 12, 15, 15, Color8(60, 170, 90))
			c.ring(15, 12, 4, 6, Color8(40, 130, 70))
			c.rect(8, 12, 15, 2, Color8(110, 210, 130))
			c.line(22, 22, 29, 12, Color8(60, 170, 90), 3.0)
			c.ellipse(29, 11, 2, 2, Color8(40, 130, 70))
			for p: Vector2 in [Vector2(30, 16), Vector2(28, 19), Vector2(31, 21)]:
				c.px(int(p.x), int(p.y), Color8(120, 200, 255))
		"lineal":
			c.poly([Vector2(3, 22), Vector2(22, 3), Vector2(29, 10), Vector2(10, 29)], Color8(250, 210, 60))
			for i in 8:
				var t := 0.12 + i * 0.1
				var p := Vector2(3, 22).lerp(Vector2(22, 3), t)
				var l := 4.0 if i % 2 == 0 else 2.5
				c.line(p.x + 0.5, p.y + 0.5, p.x + 0.5 + l * 0.7, p.y + 0.5 + l * 0.7, Color8(90, 60, 20))
		"bauklotz":
			c.rect(4, 19, 11, 10, Color8(220, 60, 60))
			c.rect(16, 19, 11, 10, Color8(60, 110, 220))
			c.rect(10, 8, 11, 11, Color8(250, 200, 50))
			c.rect(4, 19, 11, 2, Color8(255, 130, 130))
			c.rect(16, 19, 11, 2, Color8(140, 180, 255))
			c.rect(10, 8, 11, 2, Color8(255, 240, 150))
			c.circle(15.5, 13.5, 2, Color8(220, 160, 30))
		"skateboard":
			c.poly([Vector2(3, 20), Vector2(5, 15), Vector2(27, 9), Vector2(30, 12), Vector2(28, 16), Vector2(6, 22)], Color8(240, 120, 30))
			c.line(7, 18, 26, 13, Color8(60, 40, 90), 1.0)
			c.circle(9, 24, 2.5, Color8(240, 240, 240))
			c.circle(24, 20, 2.5, Color8(240, 240, 240))
		"blitz":
			c.poly([Vector2(19, 1), Vector2(6, 18), Vector2(15, 18), Vector2(11, 31), Vector2(26, 12), Vector2(17, 12), Vector2(22, 1)],
				Color8(255, 230, 40))
			c.poly([Vector2(19, 4), Vector2(10, 16), Vector2(13, 16)], Color8(255, 255, 200))
		"fernglas":
			c.rect(5, 10, 9, 17, Color8(50, 50, 60))
			c.rect(18, 10, 9, 17, Color8(50, 50, 60))
			c.rect(13, 13, 6, 6, Color8(80, 80, 90))
			c.circle(9.5, 26, 4.5, Color8(120, 190, 240))
			c.circle(22.5, 26, 4.5, Color8(120, 190, 240))
			c.circle(8.5, 25, 1.5, Color8(240, 250, 255))
			c.circle(21.5, 25, 1.5, Color8(240, 250, 255))
			c.rect(6, 10, 7, 2, Color8(90, 90, 100))
			c.rect(19, 10, 7, 2, Color8(90, 90, 100))
		"hufeisen":
			c.ring(16, 15, 6, 12, Color8(170, 170, 185))
			c.rect(4, 15, 7, 13, Color8(170, 170, 185))
			c.rect(21, 15, 7, 13, Color8(170, 170, 185))
			c.rect(10, 14, 12, 15, Color(0, 0, 0, 0))
			for p: Vector2 in [Vector2(6, 9), Vector2(16, 4), Vector2(26, 9), Vector2(6, 20), Vector2(26, 20)]:
				c.px(int(p.x), int(p.y), Color8(80, 80, 90))
			c.rect(4, 27, 7, 2, Color8(120, 120, 135))
			c.rect(21, 27, 7, 2, Color8(120, 120, 135))
		"kleeblatt":
			var g := Color8(60, 180, 80)
			for d: Vector2 in [Vector2(-5, -5), Vector2(5, -5), Vector2(-5, 5), Vector2(5, 5)]:
				c.circle(16 + d.x * 1.0, 14 + d.y * 1.0, 5.5, g)
			c.circle(16, 14, 3, Color8(40, 150, 60))
			c.line(17, 19, 22, 30, Color8(40, 140, 60), 2.0)
			c.circle(11, 9, 1.5, Color8(170, 240, 170))
		"marienkaefer":
			c.circle(16, 9, 5, Color8(30, 30, 30))
			c.ellipse(16, 19, 11, 10, Color8(220, 30, 30))
			c.line(16, 10, 16, 29, Color8(30, 30, 30))
			for p: Vector2 in [Vector2(11, 16), Vector2(21, 16), Vector2(10, 23), Vector2(22, 23), Vector2(16, 21)]:
				c.circle(p.x, p.y, 2.2, Color8(30, 30, 30))
			c.px(14, 7, Color(1, 1, 1))
			c.px(18, 7, Color(1, 1, 1))
		"goldfolie":
			c.poly([Vector2(16, 2), Vector2(20, 12), Vector2(30, 12), Vector2(22, 18), Vector2(25, 29), Vector2(16, 22),
				Vector2(7, 29), Vector2(10, 18), Vector2(2, 12), Vector2(12, 12)], Color8(245, 196, 40))
			c.poly([Vector2(16, 6), Vector2(18, 12), Vector2(14, 12)], Color8(255, 245, 170))
			_sparkle(c, 26, 4)
		"stempelkarte":
			c.rect(3, 7, 26, 18, Color8(250, 240, 220))
			c.rect(3, 7, 26, 4, Color8(240, 120, 60))
			for i in 4:
				for j in 2:
					var filled := i + j * 4 < 5
					c.ring(8 + i * 5.5, 15 + j * 6, 1.4, 2.4, Color8(200, 60, 60))
					if filled:
						c.circle(8 + i * 5.5, 15 + j * 6, 1.6, Color8(220, 50, 70))
		"sparschwein":
			var pink := Color8(250, 160, 190)
			c.ellipse(16, 18, 12, 9, pink)
			c.circle(27, 17, 3.5, Color8(240, 130, 170))
			c.poly([Vector2(9, 9), Vector2(12, 4), Vector2(14, 10)], pink)
			c.rect(8, 25, 3, 5, pink)
			c.rect(20, 25, 3, 5, pink)
			c.rect(12, 10, 7, 2, Color8(120, 50, 70))
			c.px(22, 15, OUTLINE)
			c.circle(15.5, 6, 3, Color8(250, 200, 50))
		"winkekatze":
			c.ellipse(16, 22, 10, 9, Color8(250, 250, 245))
			c.circle(16, 11, 8, Color8(250, 250, 245))
			c.poly([Vector2(9, 7), Vector2(10, 1), Vector2(14, 5)], Color8(250, 250, 245))
			c.poly([Vector2(23, 7), Vector2(22, 1), Vector2(18, 5)], Color8(250, 250, 245))
			c.rect(24, 4, 5, 12, Color8(250, 250, 245))
			c.rect(9, 17, 14, 2, Color8(220, 40, 40))
			c.circle(16, 25, 4, Color8(250, 200, 50))
			c.px(13, 11, OUTLINE)
			c.px(19, 11, OUTLINE)
			c.px(16, 13, Color8(240, 120, 140))
		"freilos":
			c.rect(2, 8, 28, 16, Color8(255, 120, 180))
			for y in range(9, 24, 3):
				c.px(9, y, Color8(255, 220, 240))
			c.circle(2, 16, 2.5, Color(0, 0, 0, 0))
			c.circle(30, 16, 2.5, Color(0, 0, 0, 0))
			_pixel_word(c, "+2", 12, 11, Color8(255, 255, 255))
		"glueckspilz":
			c.rect(12, 17, 8, 12, Color8(245, 235, 215))
			c.ellipse(16, 14, 13, 9, Color8(220, 40, 40))
			for p: Vector2 in [Vector2(10, 10), Vector2(19, 8), Vector2(23, 14), Vector2(13, 15), Vector2(6, 15)]:
				c.circle(p.x, p.y, 2, Color8(255, 255, 255))
		"wuerfelbecher":
			c.poly([Vector2(3, 8), Vector2(17, 8), Vector2(15, 28), Vector2(5, 28)], Color8(150, 90, 50))
			c.rect(3, 8, 14, 3, Color8(190, 120, 70))
			c.rect(17, 16, 12, 12, Color8(250, 250, 250))
			for p: Vector2 in [Vector2(19, 18), Vector2(25, 18), Vector2(22, 21), Vector2(19, 24), Vector2(25, 24)]:
				c.rect(int(p.x), int(p.y), 2, 2, Color8(30, 30, 30))
		"taschenrechner":
			c.rect(6, 2, 20, 28, Color8(80, 85, 95))
			c.rect(9, 5, 14, 6, Color8(160, 200, 120))
			c.rect(10, 7, 9, 2, Color8(60, 80, 50))
			for i in 3:
				for j in 4:
					var col := Color8(230, 230, 235) if not (i == 2 and j == 3) else Color8(240, 120, 40)
					c.rect(9 + i * 5, 13 + j * 4, 4, 3, col)
		"klapphandy":
			c.rect(9, 1, 14, 14, Color8(150, 170, 200))
			c.rect(11, 3, 10, 9, Color8(120, 220, 255))
			c.rect(9, 16, 14, 15, Color8(110, 130, 170))
			for i in 3:
				for j in 3:
					c.rect(11 + i * 4, 18 + j * 4, 2, 2, Color8(230, 235, 245))
			c.line(21, 1, 23, -3, Color8(60, 60, 70))
			c.rect(13, 6, 6, 2, Color8(255, 255, 255))
		"radiergummi":
			c.poly([Vector2(3, 19), Vector2(17, 5), Vector2(29, 17), Vector2(15, 31)], Color8(250, 150, 170))
			c.poly([Vector2(3, 19), Vector2(10, 12), Vector2(22, 24), Vector2(15, 31)], Color8(80, 120, 230))
			c.line(10, 12, 22, 24, Color8(240, 240, 250))
		"glueckskeks":
			c.poly([Vector2(3, 22), Vector2(9, 9), Vector2(16, 6), Vector2(23, 9), Vector2(29, 22), Vector2(16, 17)], Color8(220, 170, 90))
			c.poly([Vector2(9, 11), Vector2(16, 8), Vector2(16, 16)], Color8(240, 200, 120))
			c.rect(14, 16, 14, 4, Color8(255, 255, 255))
			c.rect(17, 17, 8, 1, Color8(220, 60, 60))
		"batterie":
			c.rect(7, 6, 18, 24, Color8(40, 40, 45))
			c.rect(7, 6, 18, 9, Color8(240, 180, 40))
			c.rect(12, 2, 8, 4, Color8(180, 180, 190))
			c.rect(14, 18, 4, 9, Color8(240, 240, 240))
			c.rect(11, 21, 10, 3, Color8(240, 240, 240))
		"schloss":
			c.ring(16, 12, 4, 7, Color8(150, 150, 160))
			c.rect(7, 14, 18, 15, Color8(200, 170, 60))
			c.rect(14, 19, 4, 6, Color8(60, 40, 20))
		"platz":
			c.rect(4, 4, 24, 24, Color8(120, 80, 40))
			c.rect(7, 7, 18, 18, Color8(60, 40, 25))
			c.rect(14, 10, 4, 12, Color8(120, 230, 140))
			c.rect(10, 14, 12, 4, Color8(120, 230, 140))
		_:  # unbekannt
			c.circle(16, 16, 12, Color8(120, 120, 140))
			_pixel_word(c, "?", 13, 11, Color8(255, 255, 255))
	c.outline()
	return c.img


# --- Teppich --------------------------------------------------------------------------------------

## Kachelbarer Spielhallen-Teppich: dunkles Blau mit Neon-Dreiecken, Kringeln, Kreisen und Punkten.
static func carpet() -> ImageTexture:
	if _cache.has("carpet"):
		return _cache["carpet"]
	var n := 128
	var c := Canvas.new(n, n, Color8(18, 14, 42))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var cols := [Color8(40, 210, 230), Color8(240, 60, 190), Color8(250, 210, 50), Color8(120, 90, 255)]
	for i in 26:
		var col: Color = cols[i % cols.size()]
		var x := rng.randf_range(0, n)
		var y := rng.randf_range(0, n)
		var kind := i % 4
		for ox in [-n, 0, n]:
			for oy in [-n, 0, n]:
				var px: float = x + ox
				var py: float = y + oy
				match kind:
					0:
						c.poly([Vector2(px, py - 5), Vector2(px + 5, py + 4), Vector2(px - 5, py + 4)], col)
					1:
						for k in 12:
							c.px(int(px + k), int(py + sin(k * 0.9) * 2.5), col)
							c.px(int(px + k), int(py + 1 + sin(k * 0.9) * 2.5), col)
					2:
						c.ring(px, py, 2.5, 4.2, col)
					3:
						c.rect(int(px), int(py), 3, 3, col)
	for i in 300:
		c.px(rng.randi_range(0, n - 1), rng.randi_range(0, n - 1), Color8(60, 50, 110))
	c.img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(c.img)
	_cache["carpet"] = tex
	return tex
