class_name PSArtMons
extends RefCounted
## Alle Wesen von Pokestein, im Code gezeichnet (PSPaint). Blick nach links in Dreiviertelansicht,
## Füße bei y ≈ 60 im 64er-Raster. Für die eigene Seite im Kampf wird das Bild gespiegelt.
## sprite(): 64 × 64 · icon(): 32 × 32 (dieselben Befehle in Maßstab 0,5) · ancient(): Urform der Geister.

const OUT := Color8(36, 26, 30)

static var _sprites := {}
static var _icons := {}
static var _ancient := {}
static var _silhouettes := {}
static var _tops := {}


static func sprite(id: String) -> ImageTexture:
	if not _sprites.has(id):
		var img := paint(id, 1.0)
		_tops[id] = img.get_used_rect().position.y
		_sprites[id] = ImageTexture.create_from_image(img)
	return _sprites[id]


## Oberste deckende Zeile des 64er-Bildes (für Anzeigen über dem Kopf)
static func top(id: String) -> int:
	if not _tops.has(id):
		sprite(id)
	return int(_tops[id])


static func icon(id: String) -> ImageTexture:
	if not _icons.has(id):
		_icons[id] = ImageTexture.create_from_image(paint(id, 0.5))
	return _icons[id]


static func ancient(id: String) -> ImageTexture:
	if not _ancient.has(id):
		_ancient[id] = ImageTexture.create_from_image(PSPaint.to_ancient(paint(id, 1.0)))
	return _ancient[id]


static func silhouette(id: String, small: bool = false) -> ImageTexture:
	var key := id + ("_k" if small else "")
	if not _silhouettes.has(key):
		var img := paint(id, 0.5 if small else 1.0)
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.0:
					img.set_pixel(x, y, Color8(40, 44, 60))
		_silhouettes[key] = ImageTexture.create_from_image(img)
	return _silhouettes[key]


static func paint(id: String, scale: float) -> Image:
	var p := PSPaint.new(scale)
	var fn := "_" + id
	var painter: Object = null
	for c: Object in [PSArtMons.new(), PSArtMonsB.new(), PSArtMonsC.new()]:
		if c.has_method(fn):
			painter = c
			break
	if painter != null:
		painter.call(fn, p)
	else:
		p.pal({"a": Color8(200, 60, 200)})
		p.circ(32, 40, 16, "a")
		p.eye(26, 36)
	return p.finish()


# === Starter: Moos-Mammut ==========================================================================

func _moosruessel(p: PSPaint) -> void:
	p.pal({"fur": Color8(168, 118, 78), "fur2": Color8(196, 146, 100), "moss": Color8(104, 176, 70),
		"leaf": Color8(130, 206, 84), "stem": Color8(92, 140, 60), "tusk": Color8(240, 230, 200)})
	p.cap(41, 50, 42, 59, 4.5, 4, "fur")
	p.cap(25, 50, 25, 59, 4, 3.6, "fur")
	p.ell(35, 45, 15, 11, "fur")
	p.ell(38, 36, 12, 6, "moss")
	p.circ(28, 37, 4.5, "moss", PSPaint.JOIN)
	p.circ(47, 39, 4.5, "moss", PSPaint.JOIN)
	p.circ(41, 32, 4, "moss", PSPaint.JOIN)
	p.cap(44, 50, 45, 60, 5, 4.5, "fur")
	p.cap(30, 50, 29, 60, 5, 4.5, "fur")
	p.ell(22, 37, 11, 10, "fur")
	p.cap(14, 41, 9, 51, 4, 2.8, "fur")
	p.cap(9, 51, 13, 55, 2.8, 2.2, "fur", PSPaint.JOIN)
	p.cap(17, 45, 13, 48, 1.6, 1.0, "tusk")
	p.ell(29, 37, 5, 7, "fur2", 0.15)
	p.cap(21, 28, 19, 22, 1, 1, "stem")
	p.ell(15, 21, 4.5, 2.2, "leaf", -0.5)
	p.ell(23, 19, 4.5, 2.2, "leaf", 0.7)
	p.eye(18, 35, 2.5)
	p.line(44, 59, 46, 59, Color8(240, 220, 190))
	p.line(28, 59, 30, 59, Color8(240, 220, 190))


func _moosmammut(p: PSPaint) -> void:
	p.pal({"fur": Color8(150, 100, 66), "fur2": Color8(182, 132, 90), "moss": Color8(92, 164, 64),
		"moss2": Color8(70, 130, 52), "flower": Color8(250, 214, 92), "tusk": Color8(240, 230, 200)})
	p.cap(46, 46, 47, 59, 6, 5.5, "fur")
	p.cap(26, 46, 26, 59, 5.5, 5, "fur")
	p.ell(38, 39, 19, 14, "fur")
	p.ell(40, 28, 17, 8, "moss")
	p.circ(27, 29, 6, "moss", PSPaint.JOIN)
	p.circ(53, 32, 6, "moss", PSPaint.JOIN)
	p.circ(36, 22, 6, "moss", PSPaint.JOIN)
	p.circ(47, 22, 5, "moss", PSPaint.JOIN)
	p.ell(44, 30, 8, 3, "moss2", 0.2, PSPaint.PAINT)
	p.cap(50, 46, 51, 60, 6.5, 6, "fur")
	p.cap(31, 46, 30, 60, 6.5, 6, "fur")
	p.ell(20, 30, 12, 12, "fur")
	p.cap(12, 34, 7, 50, 4.5, 3, "fur")
	p.cap(7, 50, 11, 55, 3, 2.4, "fur", PSPaint.JOIN)
	p.cap(16, 40, 8, 44, 2.2, 1.4, "tusk")
	p.cap(8, 44, 6, 41, 1.4, 1, "tusk", PSPaint.JOIN)
	p.ell(28, 31, 6, 8, "fur2", 0.15)
	p.circ(35, 21, 2, "flower")
	p.circ(48, 23, 2, "flower")
	p.circ(55, 31, 1.6, "flower")
	p.eye(16, 28, 2.6)
	p.line(49, 59, 52, 59, Color8(236, 214, 180))
	p.line(29, 59, 32, 59, Color8(236, 214, 180))


func _urwaldmammut(p: PSPaint) -> void:
	p.pal({"fur": Color8(126, 82, 54), "fur2": Color8(160, 112, 76), "moss": Color8(78, 150, 58),
		"moss2": Color8(58, 116, 46), "bark": Color8(110, 78, 50), "leaf": Color8(110, 190, 76),
		"tusk": Color8(244, 236, 210), "stone": Color8(150, 146, 136)})
	p.cap(49, 42, 50, 60, 7, 6.5, "fur")
	p.cap(27, 42, 27, 60, 6.5, 6, "fur")
	p.ell(40, 36, 21, 15, "fur")
	p.ell(43, 24, 19, 9, "moss")
	p.circ(29, 25, 7, "moss", PSPaint.JOIN)
	p.circ(57, 28, 6, "moss", PSPaint.JOIN)
	p.ell(46, 27, 9, 3, "moss2", 0.2, PSPaint.PAINT)
	p.rect(44, 10, 3, 12, "bark")
	p.circ(45, 9, 6, "leaf")
	p.circ(40, 12, 4, "leaf", PSPaint.JOIN)
	p.circ(51, 12, 4, "leaf", PSPaint.JOIN)
	p.ell(33, 20, 4, 3, "stone")
	p.cap(54, 42, 55, 61, 7.5, 7, "fur")
	p.cap(33, 42, 32, 61, 7.5, 7, "fur")
	p.ell(19, 27, 13, 12, "fur")
	p.cap(10, 32, 5, 50, 5, 3.4, "fur")
	p.cap(5, 50, 9, 56, 3.4, 2.6, "fur", PSPaint.JOIN)
	p.cap(16, 38, 6, 44, 3, 2, "tusk")
	p.cap(6, 44, 2, 37, 2, 1.2, "tusk", PSPaint.JOIN)
	p.cap(2, 37, 4, 31, 1.2, 0.8, "tusk", PSPaint.JOIN)
	p.ell(27, 28, 7, 9, "fur2", 0.15)
	p.ell(17, 18, 8, 3.5, "moss")
	p.eye(14, 25, 2.6)
	p.line(12, 22, 17, 23, Color8(60, 40, 30))
	p.line(52, 60, 56, 60, Color8(236, 214, 180))
	p.line(30, 60, 34, 60, Color8(236, 214, 180))


# === Starter: Glut-Igel ============================================================================

func _hedge_spines(p: PSPaint, cx: float, cy: float, rx: float, ry: float, n: int, length: float, col: String, tip: String, flame: bool) -> void:
	for k in n:
		var a := lerpf(-2.7, -0.15, float(k) / float(n - 1))
		var bx := cx + cos(a) * rx * 0.86
		var by := cy + sin(a) * ry * 0.86
		var tx := cx + cos(a) * (rx + length)
		var ty := cy + sin(a) * (ry + length) - 1.0
		p.spike(bx, by, tx + 2.0, ty, 4.6, col)
		if flame:
			p.ell(tx + 2.0, ty - 1.5, 2.2, 3.2, tip, a + PI / 2.0)
		else:
			p.circ(tx + 1.6, ty + 0.4, 1.2, tip, PSPaint.SOFT)


func _glimmigel(p: PSPaint) -> void:
	p.pal({"skin": Color8(214, 176, 132), "belly": Color8(240, 214, 176), "spine": Color8(132, 46, 40),
		"ember": Color8(255, 168, 64), "nose": Color8(60, 40, 40), "feet": Color8(170, 120, 90)})
	_hedge_spines(p, 36, 46, 13, 10, 9, 6.0, "spine", "ember", false)
	p.ell(36, 47, 14, 10, "spine")
	p.cap(41, 53, 42, 58, 3, 2.6, "feet")
	p.ell(25, 49, 10, 8, "skin")
	p.ell(29, 53, 7, 4, "belly", 0, PSPaint.PAINT)
	p.ell(16, 51, 6, 3.6, "skin", -0.15)
	p.circ(11, 51, 1.5, "nose", PSPaint.SOFT)
	p.cap(26, 55, 25, 59, 3, 2.6, "feet")
	p.cap(35, 55, 35, 59, 3, 2.6, "feet")
	p.ell(26, 41, 3, 3.5, "skin")
	p.eye(20, 47, 2.4)
	p.px(21, 52, Color8(240, 130, 120))


func _glutigel(p: PSPaint) -> void:
	p.pal({"skin": Color8(206, 164, 118), "belly": Color8(238, 206, 160), "spine": Color8(150, 44, 34),
		"flame": Color8(255, 150, 40), "nose": Color8(60, 40, 40), "feet": Color8(160, 108, 80)})
	_hedge_spines(p, 37, 41, 16, 13, 10, 9.0, "spine", "flame", true)
	p.ell(37, 42, 17, 13, "spine")
	p.cap(45, 50, 47, 59, 4, 3.4, "feet")
	p.ell(24, 45, 11, 10, "skin")
	p.ell(28, 51, 8, 5, "belly", 0, PSPaint.PAINT)
	p.ell(14, 47, 7, 4.2, "skin", -0.2)
	p.circ(8, 47, 1.8, "nose", PSPaint.SOFT)
	p.cap(26, 52, 24, 59, 4, 3.4, "feet")
	p.cap(37, 53, 37, 59, 4, 3.4, "feet")
	p.cap(16, 52, 12, 54, 2.2, 1.8, "feet")
	p.ell(26, 36, 3.5, 4, "skin")
	p.eye(18, 42, 2.6)
	p.line(12, 50, 16, 51, Color8(90, 50, 40))


func _magmaigel(p: PSPaint) -> void:
	p.pal({"skin": Color8(190, 144, 104), "rock": Color8(84, 76, 80), "rock2": Color8(112, 102, 104),
		"lava": Color8(255, 120, 30), "glow": Color8(255, 210, 90), "nose": Color8(50, 36, 36), "feet": Color8(140, 96, 70)})
	for k in 11:
		var a := lerpf(-2.8, -0.1, k / 10.0)
		var bx := 38.0 + cos(a) * 15.0
		var by := 36.0 + sin(a) * 12.0
		p.spike(bx, by, 40.0 + cos(a) * 31.0, 33.0 + sin(a) * 26.0, 6.0, "rock")
		p.ell(40.0 + cos(a) * 29.0, 34.0 + sin(a) * 24.0, 1.6, 2.6, "lava", a + PI / 2.0)
	p.ell(38, 38, 20, 16, "rock")
	p.ell(32, 30, 8, 5, "rock2", 0.3, PSPaint.PAINT)
	p.ell(48, 36, 6, 7, "rock2", 0.0, PSPaint.PAINT)
	p.cap(48, 46, 50, 60, 6, 5, "rock")
	p.ell(22, 42, 13, 12, "skin")
	p.ell(11, 45, 8, 5, "skin", -0.2)
	p.circ(4, 45, 2, "nose", PSPaint.SOFT)
	p.cap(26, 50, 23, 60, 6, 5, "rock")
	p.cap(38, 50, 38, 60, 6, 5, "rock")
	p.line(30, 30, 36, 35, Color8(255, 150, 50))
	p.line(36, 35, 34, 41, Color8(255, 150, 50))
	p.line(46, 40, 52, 44, Color8(255, 150, 50))
	p.line(24, 56, 26, 58, Color8(255, 150, 50))
	p.ell(24, 32, 4, 4.5, "skin")
	p.eye(15, 39, 2.7, -0.5, Color8(80, 20, 10))
	p.line(10, 35, 18, 37, Color8(70, 40, 30))
	p.line(9, 49, 15, 50, Color8(80, 44, 34))


# === Starter: Biber ===============================================================================

func _bibbel(p: PSPaint) -> void:
	p.pal({"fur": Color8(150, 102, 66), "belly": Color8(232, 204, 160), "tail": Color8(78, 102, 140),
		"tooth": Color8(250, 244, 220), "nose": Color8(54, 36, 34), "drop": Color8(110, 190, 240)})
	p.ell(52, 54, 10, 4.5, "tail", -0.25)
	p.ell(52, 54, 8, 3, "tail", -0.25, PSPaint.PAINT)
	p.cap(40, 52, 42, 59, 4, 3.4, "fur")
	p.ell(35, 46, 13, 12, "fur")
	p.ell(30, 50, 8, 7, "belly", 0, PSPaint.PAINT)
	p.cap(28, 53, 26, 59, 3.6, 3, "fur")
	p.ell(23, 36, 11, 10, "fur")
	p.ell(15, 40, 6, 5, "belly")
	p.circ(10, 38, 2, "nose", PSPaint.SOFT)
	p.rect(12, 43, 3, 4, "tooth", PSPaint.NEW, 0.2)
	p.circ(28, 27, 3.5, "fur")
	p.cap(22, 49, 19, 53, 2.4, 2, "fur")
	p.eye(19, 34, 2.5)
	p.ell(30, 23, 2.4, 3.4, "drop")
	p.line(52, 51, 58, 55, Color8(56, 74, 104))
	p.line(48, 53, 54, 57, Color8(56, 74, 104))


func _bachbiber(p: PSPaint) -> void:
	p.pal({"fur": Color8(140, 92, 58), "belly": Color8(228, 196, 150), "tail": Color8(70, 96, 136),
		"tooth": Color8(250, 244, 220), "nose": Color8(54, 36, 34), "wave": Color8(110, 186, 236), "stick": Color8(150, 116, 70)})
	p.ell(48, 55, 13, 5, "tail", -0.2)
	p.cap(40, 50, 44, 59, 5, 4, "fur")
	p.ell(34, 42, 13, 16, "fur")
	p.ell(29, 46, 8, 10, "belly", 0, PSPaint.PAINT)
	p.cap(27, 50, 25, 59, 5, 4, "fur")
	p.ell(26, 24, 11, 10, "fur")
	p.ell(17, 28, 6.5, 5, "belly")
	p.circ(12, 26, 2.2, "nose", PSPaint.SOFT)
	p.rect(14, 31, 3, 4, "tooth", PSPaint.NEW, 0.2)
	p.circ(31, 15, 3.5, "fur")
	p.ell(36, 15, 6, 3, "wave", -0.4)
	p.ell(40, 19, 5, 2.5, "wave", -0.2, PSPaint.JOIN)
	p.cap(14, 50, 40, 36, 1.8, 1.8, "stick")
	p.cap(24, 40, 18, 44, 3, 2.4, "fur")
	p.eye(21, 22, 2.6)
	p.line(44, 52, 56, 57, Color8(52, 72, 104))


func _dammbiber(p: PSPaint) -> void:
	p.pal({"fur": Color8(124, 82, 52), "belly": Color8(214, 182, 136), "tail": Color8(62, 88, 126),
		"tooth": Color8(250, 244, 220), "nose": Color8(50, 34, 32), "mud": Color8(112, 92, 66),
		"log": Color8(160, 116, 70), "stone": Color8(140, 140, 136), "wave": Color8(100, 180, 232)})
	p.ell(50, 54, 15, 6.5, "tail", -0.15)
	p.ell(54, 52, 7, 3, "wave", -0.15, PSPaint.PAINT)
	p.cap(43, 46, 46, 59, 7, 6, "fur")
	p.ell(35, 38, 17, 19, "fur")
	p.ell(29, 42, 10, 13, "belly", 0, PSPaint.PAINT)
	p.ell(42, 26, 9, 6, "mud", 0.3)
	p.circ(46, 22, 3, "stone")
	p.circ(39, 22, 2.5, "stone")
	p.cap(28, 48, 25, 60, 7, 6, "fur")
	p.ell(24, 20, 13, 12, "fur")
	p.ell(13, 25, 8, 6, "belly")
	p.circ(7, 22, 2.6, "nose", PSPaint.SOFT)
	p.rect(9, 28, 4, 5, "tooth", PSPaint.NEW, 0.2)
	p.circ(31, 9, 4, "fur")
	p.cap(4, 46, 34, 52, 5, 5, "log")
	p.circ(4, 46, 4, "log", PSPaint.JOIN)
	p.ell(5, 46, 2.5, 2.5, "fur", 0, PSPaint.PAINT)
	p.cap(26, 36, 14, 44, 4.5, 3.6, "fur")
	p.eye(18, 17, 2.7, -0.5)
	p.line(13, 13, 21, 14, Color8(70, 44, 30))
	p.line(48, 52, 62, 56, Color8(46, 66, 98))
