class_name PSArtChars
extends RefCounted
## Figuren der Oberwelt (16 × 24, Füße unten) als „Anziehpuppe“: Kopf, Haare, Oberkörper, Beine aus
## Rechtecken je Richtung und Laufbild, danach automatisch umrandet. 4 Richtungen × 3 Bilder
## (Stehen, Schritt links, Schritt rechts); rechts = gespiegeltes links.
## Geister der Steinzeit sind halb durchsichtig und tragen Felle.

const W := 16
const H := 24
const DIRS := ["s", "n", "w", "e"]

## skin, hair, hair_style, top, top2 (Ärmel/Akzent), legs, shoes, extra
const CHARS := {
	"held_a": {"skin": Color8(244, 200, 160), "hair": Color8(90, 56, 36), "style": "kappe", "hat": Color8(210, 60, 50),
		"top": Color8(220, 70, 60), "top2": Color8(250, 250, 250), "legs": Color8(60, 80, 140), "shoes": Color8(60, 50, 50), "extra": "rucksack"},
	"held_b": {"skin": Color8(240, 196, 156), "hair": Color8(60, 40, 40), "style": "zopf", "hat": Color8(250, 250, 250),
		"top": Color8(60, 170, 170), "top2": Color8(250, 220, 90), "legs": Color8(50, 50, 70), "shoes": Color8(200, 70, 60), "extra": "rucksack"},
	"mama": {"skin": Color8(240, 200, 166), "hair": Color8(120, 70, 46), "style": "dutt", "top": Color8(230, 140, 160),
		"top2": Color8(250, 250, 250), "legs": Color8(110, 90, 130), "shoes": Color8(90, 60, 50), "extra": "schuerze"},
	"prof": {"skin": Color8(238, 200, 170), "hair": Color8(200, 200, 206), "style": "dutt", "top": Color8(244, 244, 244),
		"top2": Color8(120, 150, 190), "legs": Color8(90, 80, 70), "shoes": Color8(70, 50, 40), "extra": "brille"},
	"rivale": {"skin": Color8(240, 200, 160), "hair": Color8(240, 210, 110), "style": "stachel", "top": Color8(80, 160, 90),
		"top2": Color8(40, 60, 50), "legs": Color8(70, 70, 80), "shoes": Color8(240, 240, 240), "extra": ""},
	"junge": {"skin": Color8(236, 190, 150), "hair": Color8(50, 40, 36), "style": "kurz", "top": Color8(240, 200, 70),
		"top2": Color8(240, 200, 70), "legs": Color8(80, 110, 170), "shoes": Color8(200, 60, 60), "extra": "", "small": true},
	"maedchen": {"skin": Color8(244, 206, 170), "hair": Color8(200, 110, 60), "style": "zoepfe", "top": Color8(240, 130, 170),
		"top2": Color8(250, 250, 250), "legs": Color8(240, 130, 170), "shoes": Color8(90, 60, 60), "extra": "", "small": true},
	"wanderer": {"skin": Color8(230, 186, 146), "hair": Color8(110, 80, 50), "style": "hut", "hat": Color8(130, 110, 70),
		"top": Color8(110, 140, 80), "top2": Color8(110, 140, 80), "legs": Color8(120, 100, 70), "shoes": Color8(90, 60, 40), "extra": "rucksack"},
	"forscherin": {"skin": Color8(240, 196, 160), "hair": Color8(40, 36, 40), "style": "zopf", "hat": Color8(40, 36, 40),
		"top": Color8(244, 244, 244), "top2": Color8(244, 244, 244), "legs": Color8(70, 80, 110), "shoes": Color8(60, 50, 50), "extra": "brille"},
	"fischer": {"skin": Color8(220, 170, 130), "hair": Color8(120, 110, 100), "style": "muetze", "hat": Color8(60, 90, 140),
		"top": Color8(230, 200, 80), "top2": Color8(60, 90, 140), "legs": Color8(60, 80, 120), "shoes": Color8(50, 50, 60), "extra": "bart"},
	"schwimmer": {"skin": Color8(236, 190, 150), "hair": Color8(250, 250, 250), "style": "badekappe", "hat": Color8(240, 90, 80),
		"top": Color8(40, 120, 200), "top2": Color8(40, 120, 200), "legs": Color8(40, 120, 200), "shoes": Color8(236, 190, 150), "extra": ""},
	"bergsteiger": {"skin": Color8(226, 180, 140), "hair": Color8(80, 60, 40), "style": "helm", "hat": Color8(240, 180, 40),
		"top": Color8(200, 80, 50), "top2": Color8(200, 80, 50), "legs": Color8(70, 70, 90), "shoes": Color8(90, 70, 50), "extra": "rucksack"},
	"oma": {"skin": Color8(236, 200, 176), "hair": Color8(226, 226, 230), "style": "dutt", "top": Color8(150, 90, 130),
		"top2": Color8(150, 90, 130), "legs": Color8(110, 80, 110), "shoes": Color8(80, 60, 60), "extra": "", "old": true},
	"opa": {"skin": Color8(230, 190, 160), "hair": Color8(220, 220, 224), "style": "glatze", "top": Color8(120, 110, 90),
		"top2": Color8(120, 110, 90), "legs": Color8(90, 80, 70), "shoes": Color8(70, 50, 40), "extra": "bart", "old": true},
	"haendler": {"skin": Color8(236, 190, 150), "hair": Color8(70, 50, 40), "style": "kurz", "top": Color8(90, 150, 210),
		"top2": Color8(90, 150, 210), "legs": Color8(80, 70, 70), "shoes": Color8(60, 50, 50), "extra": "schuerze"},
	"quellhueterin": {"skin": Color8(244, 210, 180), "hair": Color8(90, 150, 210), "style": "lang", "top": Color8(240, 244, 250),
		"top2": Color8(120, 200, 220), "legs": Color8(240, 244, 250), "shoes": Color8(200, 200, 210), "extra": "robe"},
	"kaeferfan": {"skin": Color8(236, 190, 150), "hair": Color8(60, 40, 30), "style": "hut", "hat": Color8(240, 230, 190),
		"top": Color8(120, 170, 80), "top2": Color8(120, 170, 80), "legs": Color8(200, 170, 110), "shoes": Color8(90, 60, 40), "extra": "", "small": true},
	"arbeiter": {"skin": Color8(226, 180, 140), "hair": Color8(60, 50, 40), "style": "helm", "hat": Color8(250, 200, 50),
		"top": Color8(240, 130, 40), "top2": Color8(240, 130, 40), "legs": Color8(60, 70, 100), "shoes": Color8(70, 50, 40), "extra": "bart"},
	"seemann": {"skin": Color8(226, 180, 140), "hair": Color8(40, 40, 50), "style": "muetze", "hat": Color8(250, 250, 250),
		"top": Color8(250, 250, 250), "top2": Color8(40, 70, 140), "legs": Color8(40, 70, 140), "shoes": Color8(40, 40, 50), "extra": ""},
	"direktor": {"skin": Color8(236, 196, 160), "hair": Color8(90, 90, 96), "style": "kurz", "top": Color8(90, 70, 60),
		"top2": Color8(240, 240, 240), "legs": Color8(70, 60, 56), "shoes": Color8(40, 34, 30), "extra": "brille"},
	"lehrling": {"skin": Color8(240, 200, 166), "hair": Color8(170, 100, 60), "style": "kurz", "top": Color8(244, 244, 244),
		"top2": Color8(244, 244, 244), "legs": Color8(80, 90, 120), "shoes": Color8(60, 50, 50), "extra": ""},
	"geist": {"skin": Color8(176, 210, 230), "hair": Color8(70, 90, 110), "style": "lang", "top": Color8(150, 120, 90),
		"top2": Color8(210, 200, 170), "legs": Color8(120, 96, 72), "shoes": Color8(100, 80, 60), "extra": "fell", "ghost": true},
	"geist_asa": {"skin": Color8(180, 214, 232), "hair": Color8(120, 70, 50), "style": "zoepfe", "top": Color8(160, 110, 70),
		"top2": Color8(230, 220, 190), "legs": Color8(130, 96, 64), "shoes": Color8(100, 76, 56), "extra": "fell", "ghost": true},
	"geist_brin": {"skin": Color8(182, 216, 232), "hair": Color8(230, 230, 236), "style": "lang", "top": Color8(100, 120, 80),
		"top2": Color8(200, 190, 150), "legs": Color8(90, 100, 70), "shoes": Color8(90, 76, 56), "extra": "fell", "ghost": true, "old": true},
	"geist_oru": {"skin": Color8(186, 214, 236), "hair": Color8(40, 40, 60), "style": "kurz", "top": Color8(110, 90, 150),
		"top2": Color8(220, 190, 250), "legs": Color8(90, 76, 110), "shoes": Color8(80, 66, 90), "extra": "fell", "ghost": true},
	"geist_wela": {"skin": Color8(180, 216, 232), "hair": Color8(60, 80, 90), "style": "zopf", "hat": Color8(60, 80, 90),
		"top": Color8(80, 130, 150), "top2": Color8(230, 230, 220), "legs": Color8(70, 100, 110), "shoes": Color8(80, 70, 60), "extra": "fell", "ghost": true},
	"geist_kaan": {"skin": Color8(200, 200, 220), "hair": Color8(150, 50, 40), "style": "stachel", "top": Color8(160, 70, 50),
		"top2": Color8(240, 160, 80), "legs": Color8(120, 70, 50), "shoes": Color8(90, 60, 40), "extra": "fell", "ghost": true},
	"geist_siku": {"skin": Color8(190, 220, 236), "hair": Color8(60, 50, 50), "style": "kapuze", "hat": Color8(236, 236, 240),
		"top": Color8(220, 220, 226), "top2": Color8(160, 150, 140), "legs": Color8(160, 150, 140), "shoes": Color8(120, 110, 100), "extra": "fell", "ghost": true},
	"geist_tor": {"skin": Color8(186, 210, 240), "hair": Color8(220, 220, 240), "style": "glatze", "top": Color8(60, 70, 120),
		"top2": Color8(240, 220, 120), "legs": Color8(60, 64, 100), "shoes": Color8(70, 60, 70), "extra": "bart", "ghost": true, "old": true},
	"geist_ura": {"skin": Color8(200, 226, 240), "hair": Color8(200, 90, 60), "style": "lang", "top": Color8(190, 150, 100),
		"top2": Color8(250, 236, 200), "legs": Color8(150, 110, 76), "shoes": Color8(120, 90, 60), "extra": "fell", "ghost": true},
}

static var atlas: ImageTexture
static var regions := {}


static func ensure() -> void:
	if atlas != null:
		return
	var n := CHARS.size()
	var img := Image.create_empty(W * 12, H * n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var row := 0
	for id: String in CHARS:
		var c: Dictionary = CHARS[id]
		for di in 4:
			for f in 3:
				var fr := _frame(c, DIRS[di], f)
				var x := (di * 3 + f) * W
				img.blit_rect(fr, Rect2i(0, 0, W, H), Vector2i(x, row * H))
				regions["%s:%s:%d" % [id, DIRS[di], f]] = Rect2(x, row * H, W, H)
		row += 1
	atlas = ImageTexture.create_from_image(img)


static func region(id: String, dir: String, frame: int) -> Rect2:
	ensure()
	var key := "%s:%s:%d" % [id, dir, frame]
	if not regions.has(key):
		key = "%s:%s:%d" % ["junge", dir, frame]
	return regions[key]


static func _r(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if xx >= 0 and yy >= 0 and xx < W and yy < H:
				img.set_pixel(xx, yy, c)


static func _p(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)


static func _sh(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)


## Ein Bild: dir "s" (vorne), "n" (hinten), "w" (links), "e" (rechts = gespiegelt), f 0 = stehen, 1/2 = Schritt
static func _frame(c: Dictionary, dir: String, f: int) -> Image:
	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mirror := dir == "e"
	var d := "w" if dir == "e" else dir
	var small: bool = c.get("small", false)
	var old: bool = c.get("old", false)
	var top0 := 3 if small else 1
	var skin: Color = c["skin"]
	var hair: Color = c["hair"]
	var top: Color = c["top"]
	var top2: Color = c["top2"]
	var legs: Color = c["legs"]
	var shoes: Color = c["shoes"]
	var style: String = c["style"]
	var extra: String = c["extra"]
	var bob := 1 if f != 0 else 0
	var hy := top0 + bob
	# Beine
	var leg_y := 16 + (1 if small else 0)
	if d == "w":
		var ahead := 2 if f == 1 else (-1 if f == 2 else 0)
		_r(img, 6, leg_y, 3, 6, _sh(legs, 0.8))
		_r(img, 7 + ahead, leg_y, 3, 6, legs)
		_r(img, 6, 22, 3, 2, _sh(shoes, 0.8))
		_r(img, 6 + ahead, 22, 4, 2, shoes)
	else:
		var l_up := 1 if f == 1 else 0
		var r_up := 1 if f == 2 else 0
		_r(img, 5, leg_y, 3, 6 - l_up, legs)
		_r(img, 8, leg_y, 3, 6 - r_up, _sh(legs, 0.9))
		_r(img, 5, 22 - l_up, 3, 2, shoes)
		_r(img, 8, 22 - r_up, 3, 2, shoes)
	# Rumpf
	var by := hy + 8
	var bh := leg_y - by + 1
	_r(img, 4, by, 8, bh, top)
	if extra == "robe" or extra == "schuerze":
		_r(img, 5, by + 2, 6, bh + 2, top2 if extra == "schuerze" else top)
	if extra == "fell":
		_r(img, 3, by, 10, 3, top2)
		_r(img, 4, by + 3, 8, 1, _sh(top2, 0.8))
	if d == "s":
		_r(img, 7, by, 2, 2, top2)
	if d == "w":
		var swing := 1 if f == 1 else (-1 if f == 2 else 0)
		_r(img, 6 + swing, by + 1, 3, 5, _sh(top, 0.85))
		_r(img, 6 + swing, by + 6, 3, 2, skin)
	else:
		var sw := 1 if f == 1 else (0)
		var sw2 := 1 if f == 2 else 0
		_r(img, 2, by + 1 + sw, 2, 5, _sh(top, 0.85))
		_r(img, 12, by + 1 + sw2, 2, 5, _sh(top, 0.85))
		_r(img, 2, by + 6 + sw, 2, 2, skin)
		_r(img, 12, by + 6 + sw2, 2, 2, skin)
	if extra == "rucksack":
		if d == "n":
			_r(img, 4, by + 1, 8, 6, Color8(150, 100, 60))
			_r(img, 5, by + 2, 6, 1, Color8(190, 140, 90))
		elif d == "w":
			_r(img, 9, by + 1, 4, 6, Color8(150, 100, 60))
		else:
			_r(img, 4, by, 1, 4, Color8(120, 80, 50))
			_r(img, 11, by, 1, 4, Color8(120, 80, 50))
	# Kopf
	var hx := 4
	_r(img, hx, hy, 8, 8, skin)
	if d == "s":
		var ey := hy + 4
		_p(img, hx + 2, ey, Color8(40, 30, 30))
		_p(img, hx + 5, ey, Color8(40, 30, 30))
		_p(img, hx + 2, ey - 1, Color8(40, 30, 30))
		_p(img, hx + 5, ey - 1, Color8(40, 30, 30))
		if extra == "brille":
			_r(img, hx + 1, ey - 1, 3, 1, Color8(60, 60, 70))
			_r(img, hx + 4, ey - 1, 3, 1, Color8(60, 60, 70))
		_p(img, hx + 1, ey + 1, _sh(Color8(240, 140, 130), 1.0))
		_p(img, hx + 6, ey + 1, _sh(Color8(240, 140, 130), 1.0))
		if extra == "bart":
			_r(img, hx + 1, hy + 6, 6, 2, hair)
	elif d == "w":
		_p(img, hx + 1, hy + 4, Color8(40, 30, 30))
		_p(img, hx + 1, hy + 3, Color8(40, 30, 30))
		_p(img, hx - 1, hy + 5, skin)
		if extra == "brille":
			_r(img, hx, hy + 3, 3, 1, Color8(60, 60, 70))
		if extra == "bart":
			_r(img, hx, hy + 6, 4, 2, hair)
	# Haare
	var hat: Color = c.get("hat", hair)
	match style:
		"kurz":
			_r(img, hx, hy, 8, 3, hair)
			if d == "n":
				_r(img, hx, hy, 8, 6, hair)
			elif d == "w":
				_r(img, hx + 3, hy, 5, 5, hair)
		"stachel":
			_r(img, hx, hy, 8, 3, hair)
			_p(img, hx + 1, hy - 1, hair)
			_p(img, hx + 4, hy - 1, hair)
			_p(img, hx + 7, hy - 1, hair)
			if d == "n":
				_r(img, hx, hy, 8, 6, hair)
			elif d == "w":
				_r(img, hx + 3, hy, 5, 5, hair)
				_p(img, hx + 8, hy + 1, hair)
		"lang", "zopf", "zoepfe", "dutt":
			_r(img, hx, hy, 8, 3, hair)
			if d == "n":
				_r(img, hx, hy, 8, 9 if style == "lang" else 7, hair)
			elif d == "w":
				_r(img, hx + 3, hy, 5, 7 if style == "lang" else 5, hair)
			else:
				_r(img, hx - (1 if style == "lang" else 0), hy + 1, 1 if style == "lang" else 1, 7 if style == "lang" else 3, hair)
				_r(img, hx + 7, hy + 1, 1 if style != "lang" else 2, 7 if style == "lang" else 3, hair)
			if style == "zopf":
				if d == "n":
					_r(img, hx + 3, hy + 6, 2, 5, hair)
				elif d == "w":
					_r(img, hx + 8, hy + 3, 2, 5, hair)
			if style == "zoepfe":
				_r(img, hx - 1, hy + 3, 2, 4, hair)
				_r(img, hx + 7, hy + 3, 2, 4, hair)
			if style == "dutt":
				_r(img, hx + 2, hy - 2, 4, 3, hair)
		"kappe":
			_r(img, hx, hy, 8, 3, hat)
			_r(img, hx, hy + 3, 8, 1, hair)
			if d == "s":
				_r(img, hx, hy + 3, 8, 1, _sh(hat, 0.75))
			elif d == "w":
				_r(img, hx - 2, hy + 2, 3, 1, _sh(hat, 0.75))
				_r(img, hx + 4, hy + 3, 4, 3, hair)
			else:
				_r(img, hx, hy + 3, 8, 3, hair)
		"hut", "muetze", "helm", "badekappe", "kapuze":
			var hh := 3 if style != "kapuze" else 8
			_r(img, hx - (1 if style == "hut" else 0), hy, 8 + (2 if style == "hut" else 0), hh, hat)
			if style == "hut":
				_r(img, hx - 2, hy + 2, 12, 1, _sh(hat, 0.8))
			if style == "helm":
				_p(img, hx + 3, hy + 1, Color8(255, 255, 220))
			if style == "kapuze" and d == "s":
				_r(img, hx + 1, hy + 2, 6, 5, skin)
				_p(img, hx + 2, hy + 4, Color8(40, 30, 30))
				_p(img, hx + 5, hy + 4, Color8(40, 30, 30))
			if d == "n" and style != "kapuze":
				_r(img, hx, hy + 3, 8, 3, hair)
		"glatze":
			if d != "s":
				_r(img, hx + (3 if d == "w" else 0), hy + 3, 5 if d == "w" else 8, 2, hair)
	if old and d == "s":
		_p(img, hx + 3, hy + 6, _sh(skin, 0.85))
	# Umriss
	var out := img.duplicate() as Image
	var oc := Color8(40, 32, 36)
	for y in H:
		for x in W:
			if img.get_pixel(x, y).a > 0.0:
				continue
			for k in 4:
				var xx: int = x + [1, -1, 0, 0][k]
				var yy: int = y + [0, 0, 1, -1][k]
				if xx >= 0 and yy >= 0 and xx < W and yy < H and img.get_pixel(xx, yy).a > 0.0:
					out.set_pixel(x, y, oc)
					break
	if c.get("ghost", false):
		for y in H:
			for x in W:
				var p := out.get_pixel(x, y)
				if p.a > 0.0:
					var g := p.lerp(Color8(170, 220, 255), 0.35)
					g.a = 0.78
					out.set_pixel(x, y, g)
	if mirror:
		out.flip_x()
	return out
