class_name PSArtTiles
extends RefCounted
## Kachelgrafik von Pokestein (16 × 16), komplett im Code erzeugt, alles in einem Atlas.
## Böden werden im versetzten Raster gezeichnet (jede Bodenkachel sieht die vier umliegenden Felder):
## je Material 16 Masken mit weichen, leicht unregelmäßigen Rändern – so gehen Gras, Weg, Sand, Wasser,
## Schnee usw. von selbst sauber ineinander über. Wasser und Lava haben 4 Bilder.
## Darüber liegen Felder mit Dingen (Bäume, Felsen, Hohes Gras, Zäune …) und große Bilder (Gebäude).

const T := 16
const AW := 1024
const AH := 1024

const MATERIALS := {
	"gras_wiese": {"c": Color8(112, 184, 80), "rank": 3},
	"gras_moor": {"c": Color8(132, 146, 78), "rank": 3},
	"gras_wald": {"c": Color8(78, 150, 70), "rank": 3},
	"gras_berg": {"c": Color8(128, 158, 104), "rank": 3},
	"weg": {"c": Color8(214, 182, 124), "rank": 5},
	"sand": {"c": Color8(238, 220, 168), "rank": 2},
	"schnee": {"c": Color8(236, 242, 250), "rank": 3},
	"pflaster": {"c": Color8(186, 182, 172), "rank": 6},
	"moor": {"c": Color8(104, 88, 62), "rank": 1},
	"wasser": {"c": Color8(72, 140, 220), "rank": 0, "frames": 4},
	"lava": {"c": Color8(236, 96, 32), "rank": 0, "frames": 4},
	"eis": {"c": Color8(178, 222, 242), "rank": 4},
	"hoehle": {"c": Color8(152, 124, 94), "rank": 3},
	"kristall": {"c": Color8(112, 98, 152), "rank": 3},
	"eishoehle": {"c": Color8(150, 190, 214), "rank": 3},
	"asche": {"c": Color8(98, 86, 84), "rank": 3},
	"ruine": {"c": Color8(190, 164, 122), "rank": 6},
	"holz": {"c": Color8(196, 142, 92), "rank": 7},
	"stein": {"c": Color8(176, 170, 160), "rank": 7},
}

## Standard-Boden und Wandstil je Kachelsatz
const TILESETS := {
	"wiese": {"ground": "gras_wiese", "wall": "fels", "tree": "laub"},
	"moor": {"ground": "gras_moor", "wall": "fels", "tree": "birke"},
	"wald": {"ground": "gras_wald", "wall": "fels", "tree": "dunkel"},
	"kueste": {"ground": "gras_wiese", "wall": "klippe", "tree": "kiefer"},
	"berg": {"ground": "gras_berg", "wall": "fels", "tree": "tanne"},
	"schnee": {"ground": "schnee", "wall": "eiswand", "tree": "schneetanne"},
	"vulkan": {"ground": "asche", "wall": "basalt", "tree": "tot"},
	"hoehle": {"ground": "hoehle", "wall": "hoehlenwand", "tree": "laub"},
	"kristall": {"ground": "kristall", "wall": "kristallwand", "tree": "laub"},
	"eis": {"ground": "eishoehle", "wall": "eiswand", "tree": "schneetanne"},
	"ruine": {"ground": "ruine", "wall": "ruinenwand", "tree": "laub"},
	"innen": {"ground": "holz", "wall": "innenwand", "tree": "laub"},
}

const WALLS := {
	"fels": [Color8(150, 134, 112), Color8(112, 96, 80), Color8(186, 172, 146)],
	"klippe": [Color8(186, 160, 120), Color8(146, 118, 84), Color8(220, 200, 160)],
	"hoehlenwand": [Color8(118, 92, 70), Color8(82, 62, 48), Color8(150, 122, 94)],
	"kristallwand": [Color8(86, 74, 124), Color8(58, 48, 92), Color8(130, 116, 178)],
	"eiswand": [Color8(150, 196, 226), Color8(104, 150, 196), Color8(214, 236, 250)],
	"basalt": [Color8(70, 62, 66), Color8(44, 38, 44), Color8(104, 94, 96)],
	"ruinenwand": [Color8(172, 146, 104), Color8(130, 106, 74), Color8(208, 186, 144)],
	"innenwand": [Color8(222, 206, 178), Color8(176, 150, 118), Color8(240, 230, 210)],
}

static var atlas: ImageTexture
static var img: Image
static var regions := {}
static var _cx := 0
static var _cy := 0
static var _row_h := 0


static func ensure() -> void:
	if atlas != null:
		return
	img = Image.create_empty(AW, AH, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_cx = 0
	_cy = 0
	_row_h = 0
	for m: String in MATERIALS:
		_make_material(m)
	_make_foam()
	for w: String in WALLS:
		_make_walls(w)
	_make_decor()
	atlas = ImageTexture.create_from_image(img)


static func has(name: String) -> bool:
	return regions.has(name)


static func r(name: String) -> Rect2:
	return regions.get(name, Rect2(0, 0, T, T))


## Platz im Atlas reservieren
static func _alloc(name: String, w: int, h: int) -> Vector2i:
	if _cx + w > AW:
		_cx = 0
		_cy += _row_h
		_row_h = 0
	var p := Vector2i(_cx, _cy)
	regions[name] = Rect2(p.x, p.y, w, h)
	_cx += w
	_row_h = maxi(_row_h, h)
	return p


static func hsh(x: int, y: int, s: int = 0) -> float:
	var n := (x * 374761393 + y * 668265263 + s * 2246822519) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177
	n = n & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0


static func _shade(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)


static func _mixc(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, t)


static func _put(o: Vector2i, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0:
		return
	img.set_pixel(o.x + x, o.y + y, c)


static func _blend(o: Vector2i, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0:
		return
	var base := img.get_pixel(o.x + x, o.y + y)
	img.set_pixel(o.x + x, o.y + y, base.blend(c))


static func _fill(o: Vector2i, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_put(o, xx, yy, c)


# --- Böden -------------------------------------------------------------------------------------------

## Farbe eines Bodenpixels (gx, gy = Pixel im Muster, f = Bild der Animation)
static func _mat_px(m: String, gx: int, gy: int, f: int, v: int) -> Color:
	var base: Color = MATERIALS[m]["c"]
	var n := hsh(gx, gy, v * 7 + 3)
	match m:
		"gras_wiese", "gras_moor", "gras_wald", "gras_berg":
			if n > 0.93:
				return _shade(base, 1.18)
			if n < 0.07:
				return _shade(base, 0.86)
			if (gx + gy * 3 + v) % 9 == 0 and hsh(gx, gy, 11) > 0.6:
				return _shade(base, 0.9)
			return base
		"weg", "sand", "asche", "hoehle":
			if n > 0.9:
				return _shade(base, 1.08)
			if n < 0.1:
				return _shade(base, 0.9)
			if hsh(gx / 2, gy / 2, v + 5) > 0.94:
				return _shade(base, 0.82)
			return base
		"schnee":
			if n > 0.95:
				return Color8(255, 255, 255)
			if n < 0.06:
				return Color8(214, 226, 242)
			return base
		"pflaster", "stein":
			var bx := (gx + (4 if (gy / 8) % 2 == 1 else 0)) % 8
			var by := gy % 8
			if bx == 0 or by == 0:
				return _shade(base, 0.84)
			if bx == 1 or by == 1:
				return _shade(base, 1.08)
			return _shade(base, 0.97 + hsh(gx / 8, gy / 8, v) * 0.06)
		"ruine":
			var bx2 := gx % 16
			var by2 := gy % 8
			if by2 == 0 or (bx2 == (0 if (gy / 8) % 2 == 0 else 8)):
				return _shade(base, 0.8)
			if n > 0.92:
				return _shade(base, 1.07)
			return base
		"holz":
			var plank := gy / 4
			if gy % 4 == 0:
				return _shade(base, 0.8)
			if (gx + plank * 5) % 16 == 0:
				return _shade(base, 0.86)
			return _shade(base, 0.96 + hsh(gx / 4, plank, 2) * 0.08)
		"moor":
			if n > 0.88:
				return Color8(88, 120, 64)
			if n < 0.12:
				return _shade(base, 0.82)
			return base
		"eis", "eishoehle":
			if (gx + gy) % 11 == 0 and n > 0.4:
				return Color8(236, 248, 255)
			if n < 0.08:
				return _shade(base, 0.93)
			return base
		"kristall":
			if n > 0.95:
				return Color8(200, 170, 240)
			if n < 0.08:
				return _shade(base, 0.85)
			return base
		"wasser":
			var w1 := sin((gx * 0.5 + gy * 0.25) + f * PI / 2.0)
			var w2 := sin((gx * 0.2 - gy * 0.55) - f * PI / 2.0 + 1.3)
			var vv := w1 + w2
			if vv > 1.55:
				return Color8(176, 220, 252)
			if vv > 1.1:
				return Color8(112, 176, 236)
			if vv < -1.4:
				return _shade(base, 0.88)
			return base
		"lava":
			var l1 := sin((gx * 0.45 + gy * 0.3) + f * PI / 2.0)
			var l2 := sin((gx * 0.3 - gy * 0.5) - f * PI / 2.0 + 2.0)
			var lv := l1 + l2
			if lv > 1.4:
				return Color8(255, 226, 120)
			if lv > 0.6:
				return Color8(252, 160, 56)
			if lv < -1.2:
				return Color8(176, 52, 24)
			return base
	return base


static func _edge_color(m: String) -> Color:
	match m:
		"weg":
			return Color8(176, 140, 90)
		"sand":
			return Color8(212, 188, 132)
		"pflaster", "stein", "ruine":
			return Color8(130, 122, 112)
		"schnee":
			return Color8(196, 212, 232)
		"moor":
			return Color8(78, 66, 46)
		"eis", "eishoehle":
			return Color8(130, 180, 210)
		"holz":
			return Color8(150, 104, 66)
	var base: Color = MATERIALS[m]["c"]
	return _shade(base, 0.78)


## Erzeugt die 16 Masken (je Bild) eines Materials: Name "m:<material>:<maske>:<bild>"
## Maske: Bit 1 = oben links, 2 = oben rechts, 4 = unten links, 8 = unten rechts.
static func _make_material(m: String) -> void:
	var frames := int(MATERIALS[m].get("frames", 1))
	for f in frames:
		for mask in range(1, 16):
			var variants := 3 if mask == 15 else 1
			for v in variants:
				var name := "m:%s:%d:%d" % [m, mask, f] + (":%d" % v if v > 0 else "")
				var o := _alloc(name, T, T)
				for y in T:
					for x in T:
						var u := (x + 0.5) / T
						var w := (y + 0.5) / T
						var tl := 1.0 if mask & 1 else 0.0
						var tr := 1.0 if mask & 2 else 0.0
						var bl := 1.0 if mask & 4 else 0.0
						var br := 1.0 if mask & 8 else 0.0
						var su := u * u * (3.0 - 2.0 * u)
						var sw := w * w * (3.0 - 2.0 * w)
						var val := lerpf(lerpf(tl, tr, su), lerpf(bl, br, su), sw)
						var win := sin(PI * u) * sin(PI * w)
						val += (hsh(x, y, mask * 13 + 5) - 0.5) * 0.36 * win
						if mask == 15 or val > 0.5:
							var c := _mat_px(m, x + v * 16, y, f, v)
							if mask != 15 and val < 0.6:
								c = _edge_color(m)
								if m == "wasser" or m == "lava":
									c = Color8(220, 240, 255) if m == "wasser" else Color8(255, 210, 120)
							img.set_pixel(o.x + x, o.y + y, c)


## Gischt am Ufer: liegt zwischen Wasser und Land (gleiche Ränder wie die Land-Masken)
static func _make_foam() -> void:
	for mask in range(1, 15):
		var o := _alloc("f:%d" % mask, T, T)
		for y in T:
			for x in T:
				var u := (x + 0.5) / T
				var w := (y + 0.5) / T
				var tl := 1.0 if mask & 1 else 0.0
				var tr := 1.0 if mask & 2 else 0.0
				var bl := 1.0 if mask & 4 else 0.0
				var br := 1.0 if mask & 8 else 0.0
				var su := u * u * (3.0 - 2.0 * u)
				var sw := w * w * (3.0 - 2.0 * w)
				var val := lerpf(lerpf(tl, tr, su), lerpf(bl, br, su), sw)
				var win := sin(PI * u) * sin(PI * w)
				val += (hsh(x, y, mask * 13 + 5) - 0.5) * 0.36 * win
				if val > 0.36 and val <= 0.5:
					img.set_pixel(o.x + x, o.y + y, Color(0.86, 0.95, 1.0, 0.85 if val > 0.43 else 0.45))


# --- Wände und Klippen (16 Varianten je Stil nach den vier Nachbarn) -------------------------------------
## Bits: 1 = oben gleich, 2 = rechts gleich, 4 = unten gleich, 8 = links gleich.
## Wo unten keine Wand ist, sieht man die Front (Gesteinsschichten), sonst die Oberseite.

static func _make_walls(style: String) -> void:
	if style == "innenwand":
		_make_inner_walls()
		return
	var cols: Array = WALLS[style]
	var top: Color = cols[2]
	var face: Color = cols[0]
	var dark: Color = cols[1]
	for mask in 16:
		var o := _alloc("w:%s:%d" % [style, mask], T, T)
		var up := mask & 1 != 0
		var right := mask & 2 != 0
		var down := mask & 4 != 0
		var left := mask & 8 != 0
		for y in T:
			for x in T:
				var c: Color
				var face_start := 6 if not down else 99
				if y >= face_start:
					var band := (y - face_start) % 4
					c = face if band != 0 else dark
					if hsh(x, y, 31) > 0.86:
						c = _shade(c, 0.9)
					if (x + y * 2) % 7 == 0 and band == 2:
						c = _shade(face, 1.08)
					if y == T - 1:
						c = _shade(dark, 0.85)
				else:
					c = top
					var n := hsh(x, y, 17 + mask)
					if n > 0.88:
						c = _shade(top, 1.07)
					elif n < 0.12:
						c = _shade(top, 0.9)
					if style == "innenwand":
						c = top if y < 4 else Color8(206, 188, 158)
				if not up and y == 0:
					c = _shade(top, 1.15)
				if not left and x == 0 and (y < 6 or down):
					c = _shade(top, 1.1)
				if not right and x == T - 1 and (y < 6 or down):
					c = _shade(dark, 0.9)
				if not down and y == 5:
					c = _shade(top, 0.82)
				img.set_pixel(o.x + x, o.y + y, c)
		if style == "kristallwand":
			for k in 3:
				var cx := int(hsh(mask, k, 3) * 12) + 2
				var cy := int(hsh(mask, k, 4) * 4) + 1
				_put(o, cx, cy, Color8(220, 190, 255))
				_put(o, cx, cy + 1, Color8(170, 140, 230))
		if style == "innenwand" and not down:
			for x in T:
				_put(o, x, 14, Color8(150, 116, 80))
				_put(o, x, 15, Color8(120, 90, 60))


## Innenwände: Oberkante dunkel (Raumumriss), Wände mit Boden darunter als Tapete mit Fußleiste
static func _make_inner_walls() -> void:
	var top := Color8(74, 60, 58)
	var top_hi := Color8(104, 88, 82)
	var paper := Color8(236, 222, 190)
	var paper2 := Color8(222, 204, 170)
	for mask in 16:
		var o := _alloc("w:innenwand:%d" % mask, T, T)
		var down := mask & 4 != 0
		for y in T:
			for x in T:
				var c := top
				if down:
					c = top
					if (mask & 1) == 0 and y < 2:
						c = top_hi
				else:
					if y < 3:
						c = top
					elif y >= 13:
						c = Color8(150, 104, 66) if y < 15 else Color8(110, 74, 46)
					else:
						c = paper if (x / 4) % 2 == 0 else paper2
						if y == 3:
							c = Color8(196, 176, 140)
				img.set_pixel(o.x + x, o.y + y, c)
	var om := _alloc("i:matte", T, T)
	for y in range(3, 14):
		for x in range(2, 14):
			_put(om, x, y, Color8(170, 70, 60) if (x + y) % 2 == 0 else Color8(150, 60, 52))
	_fill(om, 2, 3, 12, 1, Color8(200, 100, 80))


# --- Dinge auf Feldern ----------------------------------------------------------------------------------

static func _make_decor() -> void:
	# Hohes Gras (2 Bilder) und die Unterkante, die über der Figur liegt
	for f in 2:
		for g: String in ["wiese", "moor", "wald", "berg"]:
			var base: Color = MATERIALS["gras_" + g]["c"]
			var o := _alloc("tall:%s:%d" % [g, f], T, T)
			for k in 7:
				var bx := 1 + (k * 5) % 15
				var by := 6 + (k * 7) % 10
				var h := 7 + int(hsh(k, 1, 2) * 3)
				for t in h:
					var sway := int(round(sin(t * 0.4 + f * 1.4 + k) * 0.8)) if t > 2 else 0
					var c := _shade(base, 0.72) if t < 2 else (_shade(base, 1.1) if t > h - 3 else _shade(base, 0.9))
					_put(o, clampi(bx + sway, 0, 15), clampi(by - t + 3, 0, 15), c)
					_put(o, clampi(bx + sway + 1, 0, 15), clampi(by - t + 3, 0, 15), _shade(c, 0.85))
	# Blumen (2 Bilder)
	for f in 2:
		var o := _alloc("flowers:%d" % f, T, T)
		var cols := [Color8(250, 96, 96), Color8(255, 236, 110), Color8(250, 250, 250), Color8(250, 150, 210)]
		for k in 4:
			var x := 2 + (k * 7) % 12 + (1 if f == 1 and k % 2 == 0 else 0)
			var y := 3 + (k * 5) % 10
			var c: Color = cols[k % 4]
			_put(o, x, y, c)
			_put(o, x - 1, y, _shade(c, 0.85))
			_put(o, x + 1, y, _shade(c, 0.85))
			_put(o, x, y - 1, _shade(c, 1.1))
			_put(o, x, y + 1, Color8(255, 220, 90))
			_put(o, x, y + 2, Color8(60, 120, 50))
	_make_trees()
	_make_rocks()
	_make_misc()
	_make_buildings()
	_make_interior()


static func _make_trees() -> void:
	var kinds := {
		"laub": [Color8(70, 150, 66), Color8(40, 104, 52), Color8(130, 200, 92)],
		"birke": [Color8(130, 176, 78), Color8(84, 130, 56), Color8(186, 220, 120)],
		"dunkel": [Color8(48, 116, 60), Color8(26, 76, 44), Color8(94, 160, 80)],
		"kiefer": [Color8(60, 130, 90), Color8(34, 88, 64), Color8(110, 176, 120)],
		"tanne": [Color8(50, 120, 84), Color8(28, 80, 58), Color8(94, 160, 110)],
		"schneetanne": [Color8(56, 116, 96), Color8(30, 76, 66), Color8(236, 244, 252)],
		"tot": [Color8(92, 76, 68), Color8(60, 48, 44), Color8(130, 112, 100)],
	}
	for k: String in kinds:
		var cols: Array = kinds[k]
		for trunk in 2:
			var o := _alloc("tree:%s:%d" % [k, trunk], T, 22)
			var trunk_col := Color8(110, 78, 50) if k != "birke" else Color8(232, 228, 216)
			if trunk == 1:
				for y in range(15, 22):
					for x in range(6, 10):
						var c := trunk_col if x < 9 else _shade(trunk_col, 0.75)
						if k == "birke" and (y + x) % 4 == 0:
							c = Color8(60, 56, 52)
						_put(o, x, y, c)
				for x in range(4, 12):
					_put(o, x, 21, Color(0, 0, 0, 0.25))
			if k == "tanne" or k == "schneetanne" or k == "kiefer":
				for y in range(0, 18):
					var half := int(1 + y * 0.42) if y < 17 else 6
					var tier := y % 6
					half += tier / 2
					half = mini(half, 7)
					for x in range(8 - half, 8 + half):
						var c: Color = cols[0]
						if x < 8 - half + 2 and y > 1:
							c = cols[2] if k != "schneetanne" else cols[0]
						if x > 8 + half - 3:
							c = cols[1]
						if tier == 5:
							c = cols[1]
						if k == "schneetanne" and tier <= 1 and x < 8 + half - 1:
							c = cols[2]
						_put(o, x, y, c)
			elif k == "tot":
				for y in range(4, 18):
					_put(o, 7, y, cols[0])
					_put(o, 8, y, cols[1])
				for t in 5:
					_put(o, 6 - t, 9 - t, cols[0])
					_put(o, 9 + t, 7 - t, cols[0])
					_put(o, 9 + t / 2, 12 - t, cols[2])
			else:
				for y in 18:
					for x in T:
						var dx := (x + 0.5 - 8.0) / 7.6
						var dy := (y + 0.5 - 8.0) / 8.4
						var d := dx * dx + dy * dy
						var bump := 0.06 * sin(atan2(dy, dx) * 6.0)
						if d < 1.0 + bump:
							var l := -dx * 0.6 - dy * 0.8
							var c: Color = cols[0]
							if l > 0.45:
								c = cols[2]
							elif l < -0.35:
								c = cols[1]
							if hsh(x, y, 9) > 0.88:
								c = _shade(c, 0.9)
							if d > 0.86 + bump and l < 0.2:
								c = _shade(cols[1], 0.85)
							_put(o, x, y, c)


static func _make_rocks() -> void:
	# Felsbrocken, rissiger Fels, Schiebefels
	for kind: String in ["brocken", "riss", "schiebe"]:
		var o := _alloc("rock:" + kind, T, T)
		var base := Color8(156, 148, 140) if kind != "schiebe" else Color8(170, 150, 120)
		for y in T:
			for x in T:
				var dx := (x + 0.5 - 8.0) / 7.2
				var dy := (y + 0.5 - 8.8) / 6.6
				var d := dx * dx + dy * dy
				if d < 1.0:
					var l := -dx * 0.55 - dy * 0.85
					var c := base
					if l > 0.5:
						c = _shade(base, 1.2)
					elif l < -0.3:
						c = _shade(base, 0.72)
					if d > 0.82:
						c = _shade(base, 0.55)
					_put(o, x, y, c)
		if kind == "riss":
			var pts := [[8, 3], [7, 5], [9, 7], [7, 9], [8, 11], [10, 12]]
			for p: Array in pts:
				_put(o, int(p[0]), int(p[1]), Color8(60, 52, 48))
				_put(o, int(p[0]) + 1, int(p[1]), Color8(90, 80, 74))
			_put(o, 6, 7, Color8(60, 52, 48))
			_put(o, 5, 8, Color8(60, 52, 48))
		if kind == "schiebe":
			for x in range(4, 12):
				_put(o, x, 8, Color8(120, 100, 76))
			for y in range(5, 12):
				_put(o, 8, y, Color8(120, 100, 76))
	# Stalagmit und Kristall (16 × 22)
	var o2 := _alloc("stalagmit", T, 22)
	for y in 22:
		var half := int(1 + y * 0.3)
		for x in range(8 - half, 8 + half):
			var c := Color8(150, 122, 94) if x < 8 else Color8(110, 86, 66)
			if x == 8 - half:
				c = Color8(186, 160, 130)
			_put(o2, x, y, c)
	for kc: String in ["lila", "blau", "eis"]:
		var oc := _alloc("kristall:" + kc, T, 22)
		var cc: Array = {"lila": [Color8(200, 140, 250), Color8(140, 90, 210), Color8(250, 220, 255)],
			"blau": [Color8(120, 180, 250), Color8(70, 120, 210), Color8(220, 240, 255)],
			"eis": [Color8(180, 230, 250), Color8(120, 180, 220), Color8(250, 255, 255)]}[kc]
		for s in 3:
			var sx := 4 + s * 4
			var sh := 14 + (s % 2) * 6
			for y in range(22 - sh, 22):
				var w := 2 if y > 22 - sh + 2 else 1
				for x in range(sx - w, sx + w):
					var c: Color = cc[0] if x < sx else cc[1]
					if y < 22 - sh + 3:
						c = cc[2]
					_put(oc, x, y, c)
	# Menhir (16 × 26)
	var om := _alloc("menhir", T, 26)
	for y in range(2, 26):
		var half := 5 if y > 6 else 3 + y / 3
		for x in range(8 - half, 8 + half):
			var c := Color8(160, 152, 140)
			if x < 8 - half + 2:
				c = Color8(196, 188, 174)
			elif x > 8 + half - 3:
				c = Color8(112, 104, 96)
			if hsh(x, y, 41) > 0.9:
				c = _shade(c, 0.88)
			_put(om, x, y, c)
	for x in range(3, 13):
		_put(om, x, 25, Color(0, 0, 0, 0.3))
	# Leuchtende Glyphe auf dem Menhir (wird nachts darübergelegt)
	var og := _alloc("menhir_glyph", T, 26)
	for y in range(9, 19):
		_put(og, 8, y, Color8(140, 255, 220))
	for x in range(5, 12):
		_put(og, x, 13, Color8(140, 255, 220))


static func _make_misc() -> void:
	# Lockere Erde (Graben)
	var o := _alloc("erde", T, T)
	for y in range(3, 14):
		for x in range(2, 14):
			var dx := (x - 7.5) / 6.0
			var dy := (y - 8.0) / 5.0
			if dx * dx + dy * dy < 1.0:
				var c := Color8(126, 92, 60) if hsh(x, y, 5) > 0.3 else Color8(98, 70, 46)
				if dy < -0.5:
					c = Color8(150, 112, 74)
				_put(o, x, y, c)
	# Loch nach dem Graben
	var oh := _alloc("loch", T, T)
	for y in range(4, 13):
		for x in range(3, 13):
			var dx := (x - 7.5) / 5.0
			var dy := (y - 8.0) / 4.0
			if dx * dx + dy * dy < 1.0:
				_put(oh, x, y, Color8(40, 28, 22) if dy > -0.4 else Color8(90, 64, 44))
	# Kante (nach unten springen): 3 Varianten (links, mitte, rechts)
	for v in 3:
		var ol := _alloc("kante:%d" % v, T, T)
		for x in T:
			for y in range(9, 14):
				var c := Color8(116, 150, 72) if y < 11 else Color8(90, 112, 60)
				if y == 13:
					c = Color8(64, 80, 44)
				if (v == 0 and x < 2) or (v == 2 and x > 13):
					continue
				_put(ol, x, y, c)
	# Zaun: Bits 1 = links verbunden, 2 = rechts verbunden
	for m in 4:
		var of := _alloc("zaun:%d" % m, T, T)
		var wood := Color8(176, 128, 80)
		var dk := Color8(120, 82, 50)
		for y in range(5, 15):
			_put(of, 7, y, wood)
			_put(of, 8, y, dk)
		for x in range(0 if m & 1 else 6, 16 if m & 2 else 10):
			_put(of, x, 7, wood)
			_put(of, x, 8, dk)
			_put(of, x, 11, wood)
			_put(of, x, 12, dk)
		_put(of, 7, 4, _shade(wood, 1.2))
	# Hecke
	var oe := _alloc("hecke", T, T)
	for y in range(1, 16):
		for x in T:
			var c := Color8(60, 130, 60)
			var n := hsh(x, y, 77)
			if n > 0.75:
				c = Color8(96, 170, 80)
			elif n < 0.2:
				c = Color8(40, 96, 48)
			if y > 12:
				c = Color8(36, 84, 42)
			_put(oe, x, y, c)
	# Kletterwand-Griffe
	var oc := _alloc("griffe", T, T)
	for k in 4:
		var x := 3 + (k % 2) * 8
		var y := 2 + k * 3
		_fill(oc, x, y, 3, 2, Color8(90, 70, 52))
		_put(oc, x, y, Color8(150, 126, 96))
	# Brücke (waagerecht und senkrecht)
	for v in 2:
		var ob := _alloc("bruecke:%d" % v, T, T)
		for y in T:
			for x in T:
				var along := x if v == 0 else y
				var across := y if v == 0 else x
				if across < 2 or across > 13:
					_put(ob, x, y, Color8(120, 84, 52) if across in [0, 15] else Color8(160, 116, 72))
				else:
					var c := Color8(196, 150, 96) if (along / 4) % 2 == 0 else Color8(184, 138, 86)
					if along % 4 == 3:
						c = Color8(138, 98, 60)
					_put(ob, x, y, c)
	# Strömung (Pfeile auf Wasser): 0 hoch, 1 rechts, 2 runter, 3 links
	for d in 4:
		var oa := _alloc("stroemung:%d" % d, T, T)
		for k in 6:
			var p := Vector2(8, 4 + k)
			var q := Vector2(8 - (5 - k) * 0.6, 4 + k)
			var q2 := Vector2(8 + (5 - k) * 0.6, 4 + k)
			for t in 3:
				var pts := [p, q.lerp(p, t / 3.0), q2.lerp(p, t / 3.0)]
				for pp: Vector2 in pts:
					var rp := _rot(pp, d)
					_blend(oa, int(rp.x), int(rp.y), Color(1, 1, 1, 0.55))
	# Fundbeutel (Gegenstand am Boden)
	var oi := _alloc("beutel", T, T)
	for y in range(5, 14):
		for x in range(4, 12):
			var dx := (x - 7.5) / 4.0
			var dy := (y - 10.0) / 4.0
			if dx * dx + dy * dy < 1.0:
				_put(oi, x, y, Color8(200, 70, 60) if dy < 0.0 else Color8(240, 236, 226))
	_fill(oi, 4, 9, 8, 1, Color8(50, 40, 40))
	_put(oi, 7, 9, Color8(250, 250, 250))
	# Schild
	var os := _alloc("schild", T, T)
	_fill(os, 2, 2, 12, 8, Color8(196, 150, 96))
	_fill(os, 2, 9, 12, 1, Color8(130, 92, 56))
	_fill(os, 3, 3, 10, 1, Color8(230, 190, 130))
	_fill(os, 7, 10, 2, 6, Color8(130, 92, 56))
	for x in range(4, 12, 2):
		_put(os, x, 5, Color8(110, 76, 46))
		_put(os, x, 7, Color8(110, 76, 46))
	# Glyphenstein (Schalter in Ruinen): aus / an
	for on in 2:
		var og := _alloc("glyphe:%d" % on, T, T)
		_fill(og, 2, 2, 12, 12, Color8(150, 132, 110))
		_fill(og, 3, 3, 10, 10, Color8(176, 156, 130))
		var gc := Color8(110, 92, 72) if on == 0 else Color8(120, 255, 210)
		for t in 6:
			_put(og, 5 + t, 5 + t, gc)
			_put(og, 10 - t, 5 + t, gc)
		_fill(og, 7, 4, 2, 8, gc)
	# Kristallschalter und Sperren (rot / blau), Sperre unten = abgesenkt
	for col in 2:
		var cs := _alloc("kschalter:%d" % col, T, 20)
		var cc := Color8(240, 90, 90) if col == 0 else Color8(90, 140, 250)
		for y in range(2, 18):
			var half := 5 - absi(y - 10) / 2
			for x in range(8 - half, 8 + half):
				_put(cs, x, y, cc if x < 8 else _shade(cc, 0.7))
		_put(cs, 6, 6, Color8(255, 255, 255))
		for up in 2:
			var sb := _alloc("sperre:%d:%d" % [col, up], T, 20 if up == 1 else T)
			if up == 1:
				_fill(sb, 1, 4, 14, 14, _shade(cc, 0.8))
				_fill(sb, 1, 2, 14, 3, _shade(cc, 1.2))
				_fill(sb, 2, 6, 2, 10, _shade(cc, 1.1))
			else:
				_fill(sb, 2, 10, 12, 3, _shade(cc, 0.6))
				_fill(sb, 2, 9, 12, 1, _shade(cc, 0.9))
	# Höhleneingang (dunkle Öffnung in der Felswand) und Leiter/Treppe
	var oh2 := _alloc("hoehleneingang", T, T)
	for y in T:
		for x in T:
			var dx := (x - 7.5) / 7.0
			var dy := (y - 15.0) / 13.0
			if dx * dx + dy * dy < 1.0:
				_put(oh2, x, y, Color8(24, 18, 16) if dx * dx + dy * dy < 0.8 else Color8(60, 48, 40))
	var ot := _alloc("treppe_runter", T, T)
	for k in 4:
		_fill(ot, 2, k * 4, 12, 4, _shade(Color8(120, 100, 80), 1.0 - k * 0.18))
		_fill(ot, 2, k * 4, 12, 1, _shade(Color8(160, 140, 116), 1.0 - k * 0.15))
	var ou := _alloc("treppe_hoch", T, T)
	for k in 4:
		_fill(ou, 2, k * 4, 12, 4, _shade(Color8(150, 130, 106), 0.7 + k * 0.1))
		_fill(ou, 2, k * 4 + 3, 12, 1, Color8(90, 72, 56))
	var ol2 := _alloc("leiter", T, T)
	_fill(ol2, 3, 0, 2, 16, Color8(150, 106, 64))
	_fill(ol2, 11, 0, 2, 16, Color8(150, 106, 64))
	for k in 4:
		_fill(ol2, 3, 2 + k * 4, 10, 2, Color8(186, 140, 90))
	# Altar mit Tafelstück
	var oa2 := _alloc("altar", T, 20)
	_fill(oa2, 1, 8, 14, 12, Color8(140, 124, 104))
	_fill(oa2, 1, 8, 14, 2, Color8(186, 170, 146))
	_fill(oa2, 2, 18, 12, 2, Color8(100, 88, 74))
	var ofr := _alloc("tafelstueck", T, T)
	var pts2 := [Vector2(3, 4), Vector2(12, 3), Vector2(13, 11), Vector2(6, 13), Vector2(2, 9)]
	for y in T:
		for x in T:
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), PackedVector2Array(pts2)):
				_put(ofr, x, y, Color8(206, 190, 160) if (x + y) % 5 != 0 else Color8(150, 132, 104))
	_put(ofr, 6, 7, Color8(150, 60, 40))
	_put(ofr, 7, 7, Color8(150, 60, 40))
	_put(ofr, 9, 6, Color8(150, 60, 40))
	_put(ofr, 8, 9, Color8(150, 60, 40))
	# Heilquelle (Becken, 2 Bilder Dampf)
	for f in 2:
		var oq := _alloc("quelle:%d" % f, 32, 24)
		for y in range(8, 24):
			for x in 32:
				var dx := (x - 15.5) / 15.0
				var dy := (y - 16.0) / 7.5
				var d := dx * dx + dy * dy
				if d < 1.0:
					var c := Color8(150, 140, 130)
					if d < 0.66:
						c = Color8(100, 200, 230) if hsh(x, y + f, 4) > 0.2 else Color8(200, 240, 250)
					elif dy < -0.3:
						c = Color8(186, 176, 164)
					_put(oq, x, y, c)
		for k in 3:
			for t in 6:
				var sx := 9 + k * 7 + int(sin(t * 0.9 + f * 2.0 + k) * 1.5)
				_blend(oq, sx, 10 - t, Color(1, 1, 1, 0.35))
	# Lampe (Laterne) und ihr Lichtschein
	var ola := _alloc("laterne", T, 28)
	_fill(ola, 7, 8, 2, 20, Color8(70, 66, 70))
	_fill(ola, 5, 2, 6, 7, Color8(60, 56, 60))
	_fill(ola, 6, 3, 4, 5, Color8(255, 226, 140))
	_fill(ola, 4, 1, 8, 1, Color8(80, 76, 80))
	var gl := _alloc("schein", 48, 48)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length() / 24.0
			if d < 1.0:
				_put(gl, x, y, Color(1.0, 0.82, 0.5, (1.0 - d) * (1.0 - d) * 0.55))
	# Boot (Hafen)
	var obo := _alloc("boot", 32, 16)
	for y in range(4, 14):
		for x in range(1, 31):
			var dy := (y - 4) / 10.0
			var inset := int(dy * dy * 6.0)
			if x > inset and x < 31 - inset:
				_put(obo, x, y, Color8(176, 110, 70) if y > 6 else Color8(230, 230, 220))
	_fill(obo, 2, 5, 28, 1, Color8(200, 60, 50))


static func _rot(p: Vector2, d: int) -> Vector2:
	var c := Vector2(7.5, 7.5)
	var v := p - c
	for i in d:
		v = Vector2(-v.y, v.x)
	return c + v


# --- Gebäude (große Bilder, Grundfläche in Feldern) ---------------------------------------------------
## Name "b:<art>": Bild; Grundfläche und Tür stehen in BUILDINGS.

const BUILDINGS := {
	"haus_rot": {"w": 4, "h": 3, "door": Vector2i(1, 2), "roof": Color8(206, 82, 66), "wall": Color8(240, 226, 200)},
	"haus_blau": {"w": 4, "h": 3, "door": Vector2i(2, 2), "roof": Color8(76, 116, 196), "wall": Color8(236, 228, 210)},
	"haus_gruen": {"w": 4, "h": 3, "door": Vector2i(1, 2), "roof": Color8(86, 150, 90), "wall": Color8(232, 222, 196)},
	"haus_braun": {"w": 4, "h": 3, "door": Vector2i(2, 2), "roof": Color8(150, 104, 70), "wall": Color8(226, 210, 180)},
	"rasthaus": {"w": 5, "h": 4, "door": Vector2i(2, 3), "roof": Color8(80, 170, 190), "wall": Color8(244, 238, 226)},
	"laden": {"w": 4, "h": 3, "door": Vector2i(1, 2), "roof": Color8(230, 170, 60), "wall": Color8(244, 236, 220)},
	"labor": {"w": 6, "h": 4, "door": Vector2i(2, 3), "roof": Color8(150, 150, 160), "wall": Color8(236, 236, 240)},
	"museum": {"w": 6, "h": 4, "door": Vector2i(3, 3), "roof": Color8(170, 120, 90), "wall": Color8(230, 216, 190)},
	"stelzenhaus": {"w": 4, "h": 3, "door": Vector2i(1, 2), "roof": Color8(160, 140, 90), "wall": Color8(170, 130, 90)},
	"huette": {"w": 4, "h": 3, "door": Vector2i(2, 2), "roof": Color8(120, 90, 70), "wall": Color8(160, 120, 84)},
	"leuchtturm": {"w": 2, "h": 2, "door": Vector2i(0, 1), "roof": Color8(210, 60, 50), "wall": Color8(244, 244, 240)},
	"zelt": {"w": 3, "h": 2, "door": Vector2i(1, 1), "roof": Color8(220, 200, 150), "wall": Color8(200, 180, 130)},
	"huegelgrab": {"w": 5, "h": 3, "door": Vector2i(2, 2), "roof": Color8(100, 160, 80), "wall": Color8(140, 130, 116)},
}


static func _make_buildings() -> void:
	for k: String in BUILDINGS:
		var b: Dictionary = BUILDINGS[k]
		var w := int(b["w"]) * T
		var h := int(b["h"]) * T + 14
		var o := _alloc("b:" + k, w, h)
		var roof: Color = b["roof"]
		var wall: Color = b["wall"]
		var door: Vector2i = b["door"]
		if k == "huegelgrab":
			for y in h:
				for x in w:
					var dx := (x + 0.5 - w / 2.0) / (w / 2.0)
					var dy := (y + 0.5 - (h - 4.0)) / (h - 6.0)
					if dx * dx + dy * dy < 1.0 and y < h - 2:
						var c := roof if hsh(x, y, 3) > 0.15 else _shade(roof, 0.85)
						if dx < -0.2 and dy < -0.3:
							c = _shade(roof, 1.15)
						if dx > 0.4:
							c = _shade(roof, 0.82)
						_put(o, x, y, c)
			var dxp := door.x * T
			_fill(o, dxp - 2, h - 20, T + 4, 20, Color8(130, 120, 106))
			_fill(o, dxp, h - 16, T, 16, Color8(30, 22, 20))
			_fill(o, dxp - 3, h - 22, T + 6, 4, Color8(160, 150, 136))
			continue
		if k == "zelt":
			for y in h:
				var half := int((y + 2) * w / 2.0 / h) + 2
				for x in range(w / 2 - half, w / 2 + half):
					if x < 0 or x >= w:
						continue
					var c := roof if x < w / 2 else _shade(roof, 0.82)
					_put(o, x, y, c)
			_fill(o, door.x * T + 3, h - 14, 10, 14, Color8(70, 52, 40))
			continue
		var wall_top := h - int(b["h"]) * T + 10
		if k == "leuchtturm":
			for y in range(0, h):
				var half := 9 + y / 8
				for x in range(w / 2 - half, w / 2 + half):
					if x < 0 or x >= w:
						continue
					var band := (y / 8) % 2 == 0
					var c := wall if band else roof
					if y < 10:
						c = Color8(255, 230, 140) if y > 3 else roof
					if x > w / 2 + half - 4:
						c = _shade(c, 0.8)
					_put(o, x, y, c)
			_fill(o, door.x * T + 4, h - 14, 9, 14, Color8(80, 60, 50))
			continue
		# Wand
		for y in range(wall_top, h):
			for x in range(1, w - 1):
				var c := wall
				if x < 3:
					c = _shade(wall, 1.05)
				if x > w - 4:
					c = _shade(wall, 0.86)
				if k == "stelzenhaus" or k == "huette":
					c = wall if (y / 3) % 2 == 0 else _shade(wall, 0.9)
				_put(o, x, y, c)
		# Fenster
		var win_y := wall_top + 6
		for i in int(b["w"]):
			if i == door.x:
				continue
			var wx := i * T + 4
			_fill(o, wx - 1, win_y - 1, 10, 9, Color8(110, 86, 64))
			_fill(o, wx, win_y, 8, 7, Color8(150, 200, 236))
			_fill(o, wx, win_y, 3, 2, Color8(220, 240, 255))
			_fill(o, wx + 4, win_y, 1, 7, Color8(110, 86, 64))
		# Tür
		var dx2 := door.x * T + 3
		_fill(o, dx2 - 1, h - 15, 12, 15, Color8(90, 64, 46))
		_fill(o, dx2, h - 14, 10, 14, Color8(150, 100, 64) if k != "rasthaus" else Color8(120, 180, 210))
		_put(o, dx2 + 8, h - 7, Color8(240, 210, 120))
		# Dach
		var roof_bottom := wall_top + 1
		for y in range(0, roof_bottom):
			var inset := maxi(0, 6 - y)
			for x in range(inset, w - inset):
				var c := roof
				if (y % 4) == 3:
					c = _shade(roof, 0.82)
				if x < inset + 3:
					c = _shade(roof, 1.12)
				if x > w - inset - 4:
					c = _shade(roof, 0.8)
				if y >= roof_bottom - 2:
					c = _shade(roof, 0.65)
				_put(o, x, y, c)
		# Schilder für besondere Häuser
		if k == "rasthaus":
			_fill(o, w / 2 - 7, wall_top - 12, 14, 9, Color8(250, 250, 250))
			_fill(o, w / 2 - 1, wall_top - 11, 2, 7, Color8(80, 170, 190))
			_fill(o, w / 2 - 4, wall_top - 8, 8, 2, Color8(80, 170, 190))
		elif k == "laden":
			_fill(o, w / 2 - 8, wall_top - 11, 16, 8, Color8(250, 244, 230))
			for x in range(w / 2 - 6, w / 2 + 6, 3):
				_fill(o, x, wall_top - 9, 2, 4, Color8(230, 170, 60))
		elif k == "labor" or k == "museum":
			_fill(o, w / 2 - 10, wall_top - 11, 20, 8, Color8(250, 250, 250))
			_fill(o, w / 2 - 8, wall_top - 8, 16, 2, roof)


# --- Einrichtung (Innenräume) -------------------------------------------------------------------------

static func _make_interior() -> void:
	var items := {
		"tisch": [32, 20], "bett": [16, 28], "regal": [16, 26], "pflanze": [16, 20], "teppich": [32, 16],
		"theke": [48, 18], "terminal": [16, 24], "sockel": [16, 22], "vitrine": [16, 22], "maschine": [32, 28],
		"bank": [32, 14], "fenster": [16, 12], "kiste": [16, 16], "kamin": [32, 24], "herd": [16, 22],
		"bild": [16, 12], "stuhl": [16, 16], "fossil": [32, 22], "starter": [16, 12], "urstein": [16, 26],
		"lagerfeuer": [16, 16],
	}
	for k: String in items:
		var sz: Array = items[k]
		var o := _alloc("i:" + k, int(sz[0]), int(sz[1]))
		_draw_interior(k, o, int(sz[0]), int(sz[1]))


static func _draw_interior(k: String, o: Vector2i, w: int, h: int) -> void:
	var wood := Color8(176, 122, 76)
	var dk := Color8(120, 80, 50)
	match k:
		"tisch":
			_fill(o, 1, 4, w - 2, 10, wood)
			_fill(o, 1, 4, w - 2, 2, _shade(wood, 1.2))
			_fill(o, 1, 13, w - 2, 1, dk)
			_fill(o, 3, 14, 2, 6, dk)
			_fill(o, w - 5, 14, 2, 6, dk)
		"bett":
			_fill(o, 1, 2, 14, 24, Color8(150, 104, 70))
			_fill(o, 2, 3, 12, 6, Color8(250, 250, 250))
			_fill(o, 2, 9, 12, 15, Color8(90, 140, 210))
			_fill(o, 2, 9, 12, 2, Color8(130, 176, 236))
		"regal":
			_fill(o, 1, 0, 14, 26, dk)
			for s in 3:
				_fill(o, 2, 2 + s * 8, 12, 6, Color8(70, 50, 36))
				for b in 5:
					var bc: Color = [Color8(200, 70, 60), Color8(70, 120, 200), Color8(90, 170, 90), Color8(230, 200, 90), Color8(160, 90, 170)][(b + s) % 5]
					_fill(o, 3 + b * 2, 3 + s * 8, 2, 5, bc)
		"pflanze":
			_fill(o, 5, 13, 6, 7, Color8(190, 110, 70))
			for t in 12:
				var a := t * 0.55
				var x := 8 + int(cos(a) * (2 + t / 3.0))
				var y := 11 - int(absf(sin(a)) * (3 + t / 2.0))
				_fill(o, x - 1, y, 3, 2, Color8(80, 160, 80) if t % 2 == 0 else Color8(60, 130, 64))
		"teppich":
			_fill(o, 0, 0, w, h, Color8(180, 70, 70))
			_fill(o, 2, 2, w - 4, h - 4, Color8(210, 110, 90))
			for x in range(4, w - 4, 4):
				_put(o, x, h / 2, Color8(250, 220, 140))
		"theke":
			_fill(o, 0, 4, w, 14, Color8(150, 110, 80))
			_fill(o, 0, 2, w, 4, Color8(200, 160, 120))
			_fill(o, 0, 17, w, 1, dk)
		"terminal":
			_fill(o, 2, 4, 12, 20, Color8(110, 116, 130))
			_fill(o, 3, 6, 10, 8, Color8(60, 200, 170))
			_fill(o, 4, 7, 4, 1, Color8(200, 255, 240))
			_fill(o, 4, 17, 8, 2, Color8(80, 84, 96))
		"sockel":
			_fill(o, 2, 8, 12, 14, Color8(150, 140, 130))
			_fill(o, 1, 6, 14, 3, Color8(190, 180, 166))
		"vitrine":
			_fill(o, 1, 4, 14, 18, Color8(140, 110, 80))
			_fill(o, 2, 5, 12, 10, Color8(180, 220, 240))
			_fill(o, 5, 9, 6, 4, Color8(220, 206, 180))
		"maschine":
			_fill(o, 2, 6, 28, 22, Color8(120, 130, 150))
			_fill(o, 4, 8, 12, 10, Color8(80, 220, 200))
			_fill(o, 20, 9, 6, 3, Color8(240, 90, 80))
			_fill(o, 20, 14, 6, 3, Color8(240, 210, 80))
			_fill(o, 2, 4, 28, 3, Color8(160, 170, 186))
		"bank":
			_fill(o, 0, 4, w, 5, wood)
			_fill(o, 2, 9, 2, 5, dk)
			_fill(o, w - 4, 9, 2, 5, dk)
		"fenster":
			_fill(o, 1, 1, 14, 10, Color8(120, 90, 60))
			_fill(o, 2, 2, 12, 8, Color8(160, 210, 240))
			_fill(o, 7, 2, 1, 8, Color8(120, 90, 60))
		"kiste":
			_fill(o, 1, 3, 14, 13, wood)
			_fill(o, 1, 3, 14, 2, _shade(wood, 1.2))
			_fill(o, 7, 3, 2, 13, dk)
		"kamin":
			_fill(o, 0, 0, w, h, Color8(150, 130, 120))
			_fill(o, 6, 8, 20, 16, Color8(40, 30, 28))
			_fill(o, 10, 16, 12, 6, Color8(250, 150, 60))
			_fill(o, 13, 13, 6, 4, Color8(255, 220, 110))
		"herd":
			_fill(o, 1, 4, 14, 18, Color8(200, 200, 206))
			_fill(o, 3, 6, 4, 2, Color8(60, 60, 66))
			_fill(o, 9, 6, 4, 2, Color8(60, 60, 66))
			_fill(o, 3, 12, 10, 7, Color8(150, 150, 160))
		"bild":
			_fill(o, 1, 1, 14, 10, Color8(150, 110, 70))
			_fill(o, 2, 2, 12, 8, Color8(230, 210, 170))
			_fill(o, 4, 5, 3, 2, Color8(160, 60, 40))
			_fill(o, 9, 4, 2, 4, Color8(160, 60, 40))
		"stuhl":
			_fill(o, 4, 2, 8, 7, wood)
			_fill(o, 4, 9, 8, 3, _shade(wood, 1.15))
			_fill(o, 4, 12, 2, 4, dk)
			_fill(o, 10, 12, 2, 4, dk)
		"fossil":
			_fill(o, 0, 12, w, 10, Color8(150, 140, 130))
			_fill(o, 0, 10, w, 3, Color8(190, 180, 166))
			for t in 10:
				_fill(o, 6 + t * 2, 6 - int(sin(t * 0.6) * 3), 2, 4, Color8(236, 226, 200))
		"starter":
			for s in 3:
				var cx := 2 + s * 5
				_fill(o, cx, 4, 4, 4, [Color8(110, 190, 90), Color8(240, 120, 60), Color8(90, 150, 230)][s])
				_put(o, cx, 4, Color8(255, 255, 255))
		"urstein":
			_fill(o, 2, 12, 12, 14, Color8(150, 140, 130))
			_fill(o, 1, 10, 14, 3, Color8(190, 180, 166))
			var pts := [Vector2(3, 1), Vector2(13, 2), Vector2(12, 10), Vector2(4, 10)]
			for y in 11:
				for x in T:
					if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), PackedVector2Array(pts)):
						_put(o, x, y, Color8(186, 170, 140) if (x * 3 + y) % 7 != 0 else Color8(140, 120, 96))
			_put(o, 6, 4, Color8(160, 60, 40))
			_put(o, 9, 6, Color8(160, 60, 40))
			_put(o, 7, 7, Color8(160, 60, 40))
		"lagerfeuer":
			for t in 5:
				_fill(o, 2 + t * 2, 12, 3, 2, Color8(110, 76, 50))
			_fill(o, 5, 5, 6, 7, Color8(250, 140, 50))
			_fill(o, 6, 3, 4, 5, Color8(255, 210, 100))
