class_name MWArt
extends RefCounted
## Pixelgrafik von Mondwerk – komplett im Code erzeugt (keine fremden Dateien).
##
## Atlas (512 × 512): alle Gebäude (nach Osten gerichtet, 16 Pixel je Feld), Band-Animationen,
## Rohstoff-Symbole (8 × 8), Drohne, Rakete. Ein zweiter Atlas gleicher Aufteilung enthält das
## Leuchten (Lampen, Glut, Anzeigen) – der Shader addiert es, nachts bleibt es hell.
## Animationen: 4 Bilder nebeneinander (Region mit negativer Breite, siehe MWRender).
## Karte: ein Bild 1536 × 1536 aus Kachelvarianten, Kraterhang und kleine Krater pixelgenau schattiert.

const T := 16
const SIZE := 512

const OUT := Color8(20, 22, 28)
const M_HI := Color8(214, 218, 226)
const M_LT := Color8(170, 176, 186)
const M_MD := Color8(124, 130, 142)
const M_DK := Color8(78, 84, 96)
const M_VD := Color8(46, 50, 60)
const GOLD := Color8(228, 182, 64)
const GOLD_DK := Color8(158, 116, 34)
const ORANGE := Color8(240, 140, 44)
const HAZ := Color8(242, 194, 48)
const RED := Color8(216, 64, 64)
const GREEN := Color8(88, 214, 110)
const CYAN := Color8(90, 224, 230)
const BLUE := Color8(50, 96, 172)
const BLUE_DK := Color8(26, 50, 104)
const WHITE := Color8(236, 240, 246)

static var atlas: ImageTexture
static var emissive: ImageTexture
static var regions := {}            ## Name → Rect2i im Atlas
static var _img: Image
static var _emi: Image
static var _cx := 2
static var _cy := 2
static var _row_h := 0


static func ensure() -> void:
	if atlas != null:
		return
	_img = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	_emi = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	_img.fill(Color(0, 0, 0, 0))
	_emi.fill(Color(0, 0, 0, 1))
	_cx = 2
	_cy = 2
	_row_h = 0
	regions.clear()
	_build_belts()
	_build_buildings()
	_build_items()
	_build_misc()
	atlas = ImageTexture.create_from_image(_img)
	emissive = ImageTexture.create_from_image(_emi)


## Platz im Atlas reservieren (Regalverfahren, 2 Pixel Abstand)
static func _alloc(name: String, w: int, h: int) -> Vector2i:
	if _cx + w + 2 > SIZE:
		_cx = 2
		_cy += _row_h + 2
		_row_h = 0
	var p := Vector2i(_cx, _cy)
	regions[name] = Rect2i(p, Vector2i(w, h))
	_cx += w + 2
	_row_h = maxi(_row_h, h)
	return p


static func region(name: String) -> Rect2i:
	return regions.get(name, Rect2i(0, 0, 1, 1))


static func has_region(name: String) -> bool:
	return regions.has(name)


# --- Zeichenhilfen -------------------------------------------------------------------------

static func px(o: Vector2i, x: int, y: int, c: Color) -> void:
	var p := o + Vector2i(x, y)
	if p.x >= 0 and p.y >= 0 and p.x < SIZE and p.y < SIZE:
		_img.set_pixelv(p, c)


static func glow(o: Vector2i, x: int, y: int, c: Color) -> void:
	var p := o + Vector2i(x, y)
	if p.x >= 0 and p.y >= 0 and p.x < SIZE and p.y < SIZE:
		_emi.set_pixelv(p, Color(c.r, c.g, c.b, 1.0))


static func rect(o: Vector2i, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			px(o, xx, yy, c)


static func glow_rect(o: Vector2i, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			glow(o, xx, yy, c)


## Kasten mit Umriss und Kante (hell oben/links, dunkel unten/rechts)
static func bevel(o: Vector2i, x: int, y: int, w: int, h: int, fill: Color, hi: Color, lo: Color) -> void:
	rect(o, x, y, w, h, OUT)
	rect(o, x + 1, y + 1, w - 2, h - 2, fill)
	rect(o, x + 1, y + 1, w - 2, 1, hi)
	rect(o, x + 1, y + 1, 1, h - 2, hi)
	rect(o, x + 1, y + h - 2, w - 2, 1, lo)
	rect(o, x + w - 2, y + 1, 1, h - 2, lo)


static func circle(o: Vector2i, cx: float, cy: float, r: float, c: Color, outline := false) -> void:
	for yy in range(int(cy - r - 1), int(cy + r + 2)):
		for xx in range(int(cx - r - 1), int(cx + r + 2)):
			var d := Vector2(xx + 0.5 - cx, yy + 0.5 - cy).length()
			if d <= r:
				px(o, xx, yy, OUT if outline and d > r - 1.0 else c)


static func glow_circle(o: Vector2i, cx: float, cy: float, r: float, c: Color) -> void:
	for yy in range(int(cy - r - 1), int(cy + r + 2)):
		for xx in range(int(cx - r - 1), int(cx + r + 2)):
			if Vector2(xx + 0.5 - cx, yy + 0.5 - cy).length() <= r:
				glow(o, xx, yy, c)


## Ausgabepfeil am rechten Rand (Osten) einer Maschine mit s Feldern
static func arrow(o: Vector2i, s: int) -> void:
	var w := s * T
	var cy := w / 2
	# Dreieck 6 tief, 12 hoch, mit dunklem Umriss – zeigt die Ausgabeseite
	for i in 7:
		var hh := 6 - i
		for yy in range(cy - hh - 1, cy + hh + 1):
			px(o, w - 8 + i, yy, OUT)
	for i in 6:
		var hh := 5 - i
		for yy in range(cy - hh, cy + hh):
			px(o, w - 8 + i, yy, HAZ)
	px(o, w - 8, cy - 5, Color8(255, 236, 140))


## Statuslampe oben links (leuchtet beim Arbeiten)
static func lamp(o: Vector2i, x: int, y: int, c: Color) -> void:
	rect(o, x - 1, y - 1, 4, 4, OUT)
	rect(o, x, y, 2, 2, c.darkened(0.45))
	glow_rect(o, x, y, 2, 2, c)


static func hash2(x: int, y: int, s: int) -> float:
	var h := (x * 374761393 + y * 668265263 + s * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


# --- Bänder ---------------------------------------------------------------------------------

static func _chevron(u: float, v: float, frame: int) -> bool:
	var tip := 3.0 - floorf(absf(v))
	var c := fposmod(u - frame * 4.0 - tip, 8.0)
	return c < 2.0 and absf(v) < 4.0


static func _build_belts() -> void:
	# gerade: 4 Bilder je 16 × 16
	var o := _alloc("band", T * 4, T)
	for f in 4:
		var fo := o + Vector2i(f * T, 0)
		for y in T:
			for x in T:
				var c := Color8(52, 56, 64)
				if y == 0 or y == T - 1:
					c = OUT
				elif y == 1 or y == T - 2:
					c = M_LT if y == 1 else M_DK
				elif y == 2 or y == T - 3:
					c = M_MD
				elif _chevron(x + 0.5, y + 0.5 - 8.0, f):
					c = Color8(108, 114, 126)
				elif (x + f * 4) % 4 == 0:
					c = Color8(44, 48, 55)
				px(fo, x, y, c)
	# Kurven: von links (Norden bei Osten) und von rechts (Süden bei Osten)
	for side in [1, -1]:
		var oc := _alloc("band_kurve_%s" % ("l" if side == 1 else "r"), T * 4, T)
		for f in 4:
			var fo: Vector2i = oc + Vector2i(f * T, 0)
			for y in T:
				for x in T:
					var yy := y if side == 1 else T - 1 - y
					var dx := x + 0.5 - T
					var dy := yy + 0.5
					var r := sqrt(dx * dx + dy * dy)
					if r > 15.0:
						continue
					var c := Color8(52, 56, 64)
					if r < 1.0:
						continue
					if r < 2.0 or r > 14.0:
						c = OUT
					elif r < 3.0:
						c = M_DK
					elif r > 13.0:
						c = M_LT
					elif r < 3.6 or r > 12.4:
						c = M_MD
					else:
						var th := atan2(dy, dx)
						var u := (PI - th) * 8.0
						if _chevron(u, r - 8.0, f):
							c = Color8(108, 114, 126)
					px(fo, x, y, c)


# --- Gebäude ---------------------------------------------------------------------------------

static func _build_buildings() -> void:
	_kern()
	_kreuzung()
	_verteiler()
	_sortierer()
	_mast()
	_bohrer("bohrer", HAZ, Color8(176, 132, 30), ORANGE)
	_bohrer("eisbohrer", Color8(120, 190, 230), Color8(64, 118, 160), Color8(255, 120, 60))
	_solar()
	_solarfeld()
	_akku()
	_magnet()
	_ofen("sinter", Color8(176, 98, 62), Color8(255, 150, 60))
	_ofen("glasofen", Color8(96, 124, 140), Color8(110, 240, 230))
	_schmelze()
	_elektrolyse()
	_reduktion()
	_werkstatt()
	_verfluessiger()
	_rampe()


static func _kern() -> void:
	var o := _alloc("kern", 48, 48)
	# Landebeine
	for p in [Vector2i(2, 2), Vector2i(41, 2), Vector2i(2, 41), Vector2i(41, 41)]:
		rect(o, p.x, p.y, 5, 5, OUT)
		rect(o, p.x + 1, p.y + 1, 3, 3, M_LT)
	for i in 10:
		px(o, 6 + i, 6 + i, M_DK)
		px(o, 41 - i, 6 + i, M_DK)
		px(o, 6 + i, 41 - i, M_DK)
		px(o, 41 - i, 41 - i, M_DK)
	# Achteckiger Körper mit Goldfolie
	for y in range(8, 40):
		for x in range(8, 40):
			var cx := absf(x + 0.5 - 24.0)
			var cy := absf(y + 0.5 - 24.0)
			if cx + cy > 22.0:
				continue
			var c := GOLD
			if cx + cy > 21.0 or x == 8 or y == 8 or x == 39 or y == 39:
				c = OUT
			elif hash2(x / 3, y / 3, 7) > 0.66:
				c = GOLD_DK
			elif hash2(x / 2, y / 2, 3) > 0.85:
				c = Color8(250, 222, 120)
			px(o, x, y, c)
	# Oberstufe (weiß) mit Antennenschüssel
	bevel(o, 16, 16, 16, 16, WHITE, Color.WHITE, M_LT)
	circle(o, 24, 24, 5.5, M_LT, true)
	circle(o, 24, 24, 3.0, M_MD)
	px(o, 24, 24, OUT)
	rect(o, 13, 22, 3, 4, M_DK)
	rect(o, 32, 22, 3, 4, M_DK)
	lamp(o, 18, 18, GREEN)
	lamp(o, 29, 29, RED)
	# Fenster leuchten
	glow_rect(o, 20, 30, 8, 1, Color8(255, 220, 140))
	rect(o, 20, 30, 8, 1, Color8(120, 100, 60))


static func _kreuzung() -> void:
	var o := _alloc("kreuzung", T, T)
	rect(o, 0, 0, T, T, Color8(52, 56, 64))
	rect(o, 0, 0, T, 1, OUT)
	rect(o, 0, T - 1, T, 1, OUT)
	rect(o, 0, 0, 1, T, OUT)
	rect(o, T - 1, 0, 1, T, OUT)
	rect(o, 4, 1, 1, 14, M_MD)
	rect(o, 11, 1, 1, 14, M_MD)
	rect(o, 1, 4, 14, 1, M_MD)
	rect(o, 1, 11, 14, 1, M_MD)
	bevel(o, 5, 5, 6, 6, M_LT, M_HI, M_DK)
	px(o, 7, 7, OUT)
	px(o, 8, 8, OUT)


static func _verteiler() -> void:
	var o := _alloc("verteiler", T, T)
	bevel(o, 0, 0, T, T, M_DK, M_MD, M_VD)
	for i in 14:
		if (i / 2) % 2 == 0:
			px(o, 1 + i, 1, HAZ)
			px(o, 1 + i, T - 2, HAZ)
	circle(o, 8, 8, 4.5, M_LT, true)
	for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0)]:
		px(o, 8 + d.x * 2, 8 + d.y * 2, OUT)
		px(o, 7 + d.x * 2, 7 + d.y * 2, OUT)


static func _sortierer() -> void:
	var o := _alloc("sortierer", T, T)
	bevel(o, 0, 0, T, T, Color8(70, 76, 92), M_MD, M_VD)
	# Pfeil geradeaus und zwei zur Seite
	for i in 4:
		for yy in range(8 - 3 + i, 8 + 3 - i):
			px(o, 10 + i, yy, HAZ)
	rect(o, 3, 7, 7, 2, M_LT)
	rect(o, 6, 2, 2, 5, M_MD)
	rect(o, 6, 9, 2, 5, M_MD)
	px(o, 5, 3, M_MD)
	px(o, 8, 3, M_MD)
	px(o, 5, 12, M_MD)
	px(o, 8, 12, M_MD)
	rect(o, 1, 6, 2, 4, OUT)


static func _mast() -> void:
	var o := _alloc("mast", T, T)
	# Schatten, Gittermast von oben mit Querträger und Isolatoren
	rect(o, 5, 6, 8, 8, Color(0, 0, 0, 0.3))
	rect(o, 4, 4, 8, 8, OUT)
	rect(o, 5, 5, 6, 6, M_MD)
	for i in 6:
		px(o, 5 + i, 5 + i, M_LT)
		px(o, 10 - i, 5 + i, M_LT)
	rect(o, 1, 7, 14, 2, OUT)
	rect(o, 2, 7, 12, 1, M_LT)
	rect(o, 1, 6, 2, 1, OUT)
	rect(o, 13, 6, 2, 1, OUT)
	px(o, 1, 7, CYAN.darkened(0.2))
	px(o, 14, 7, CYAN.darkened(0.2))
	rect(o, 7, 7, 2, 2, RED.darkened(0.4))
	glow_rect(o, 7, 7, 2, 2, RED)


static func _bohrer(name: String, body: Color, dark: Color, heat: Color) -> void:
	var o := _alloc(name, 32 * 4, 32)
	for f in 4:
		var fo := o + Vector2i(f * 32, 0)
		bevel(fo, 0, 0, 32, 32, body, body.lightened(0.3), dark)
		for i in 30:
			if ((i + 1) / 3) % 2 == 0:
				px(fo, 1 + i, 3, OUT)
				px(fo, 1 + i, 28, OUT)
		circle(fo, 16, 16, 10.0, M_VD, true)
		circle(fo, 16, 16, 8.0, M_DK)
		var a0 := f * PI / 8.0
		for k in 3:
			var a := a0 + k * TAU / 3.0
			for r in range(2, 9):
				var p := Vector2(16, 16) + Vector2(cos(a), sin(a)) * r
				px(fo, int(p.x), int(p.y), M_LT if r < 7 else M_HI)
		circle(fo, 16, 16, 2.5, M_HI, true)
		if name == "eisbohrer":
			for k in 4:
				glow(fo, 4 + k * 2, 5, heat)
				px(fo, 4 + k * 2, 5, heat.darkened(0.3))
				glow(fo, 21 + k * 2, 26, heat)
				px(fo, 21 + k * 2, 26, heat.darkened(0.3))
		lamp(fo, 3, 7, GREEN)
		arrow(fo, 2)


static func _solar() -> void:
	var o := _alloc("solar", 32, 32)
	rect(o, 0, 0, 32, 32, OUT)
	rect(o, 1, 1, 30, 30, M_LT)
	for cy in 4:
		for cx in 4:
			var x := 2 + cx * 7
			var y := 2 + cy * 7
			rect(o, x, y, 7, 7, M_MD)
			rect(o, x, y, 6, 6, BLUE)
			rect(o, x, y, 6, 1, Color8(86, 140, 220))
			px(o, x + 1, y + 1, Color8(150, 200, 255))


static func _solarfeld() -> void:
	var o := _alloc("solarfeld", 48, 48)
	rect(o, 0, 0, 48, 48, OUT)
	rect(o, 1, 1, 46, 46, M_LT)
	for cy in 6:
		for cx in 6:
			var x := 2 + cx * 7 + (1 if cx >= 3 else 0)
			var y := 2 + cy * 7 + (1 if cy >= 3 else 0)
			rect(o, x, y, 7, 7, M_MD)
			rect(o, x, y, 6, 6, Color8(30, 40, 96))
			rect(o, x, y, 6, 1, Color8(80, 100, 200))
			px(o, x + 1, y + 1, Color8(170, 180, 255))
	circle(o, 24, 24, 3.5, M_HI, true)


static func _akku() -> void:
	var o := _alloc("akku", T, T)
	bevel(o, 1, 1, 14, 14, Color8(52, 120, 84), Color8(90, 170, 120), Color8(30, 76, 52))
	rect(o, 6, 0, 4, 2, OUT)
	rect(o, 7, 0, 2, 1, M_LT)
	for i in 3:
		rect(o, 4, 4 + i * 3, 8, 2, Color8(30, 60, 40))
		glow_rect(o, 4, 4 + i * 3, 8, 2, GREEN)


static func _machine_base(o: Vector2i, body: Color) -> void:
	bevel(o, 0, 0, 32, 32, body, body.lightened(0.25), body.darkened(0.4))


static func _magnet() -> void:
	var o := _alloc("magnet", 32, 32)
	_machine_base(o, M_MD)
	rect(o, 5, 6, 20, 20, OUT)
	for x in range(6, 24):
		var c := Color8(200, 60, 60) if (x / 3) % 2 == 0 else M_LT
		rect(o, x, 7, 1, 18, c)
	rect(o, 6, 15, 18, 2, OUT)
	lamp(o, 3, 3, GREEN)
	glow_rect(o, 26, 8, 2, 16, Color8(120, 160, 255))
	rect(o, 26, 8, 2, 16, Color8(60, 80, 140))
	arrow(o, 2)


static func _ofen(name: String, body: Color, heat: Color) -> void:
	var o := _alloc(name, 32, 32)
	_machine_base(o, body)
	for y in range(3, 29, 4):
		for x in range(2, 30):
			if (x + (y / 4) * 3) % 6 == 0:
				px(o, x, y, body.darkened(0.35))
		rect(o, 2, y, 28, 1, body.darkened(0.2))
	bevel(o, 8, 9, 15, 14, OUT, M_VD, OUT)
	rect(o, 10, 11, 11, 10, heat.darkened(0.55))
	glow_rect(o, 10, 11, 11, 10, heat)
	glow_rect(o, 12, 13, 7, 6, heat.lightened(0.5))
	rect(o, 22, 2, 5, 6, OUT)
	rect(o, 23, 3, 3, 4, M_DK)
	lamp(o, 3, 3, GREEN)
	arrow(o, 2)


static func _schmelze() -> void:
	var o := _alloc("schmelze", 32, 32)
	_machine_base(o, M_LT)
	circle(o, 15, 16, 11.0, M_DK, true)
	circle(o, 15, 16, 9.0, Color8(40, 100, 190))
	circle(o, 12, 13, 3.0, Color8(90, 160, 240))
	glow_circle(o, 15, 16, 2.0, Color8(255, 130, 50))
	lamp(o, 3, 3, GREEN)
	arrow(o, 2)


static func _elektrolyse() -> void:
	var o := _alloc("elektrolyse", 32 * 4, 32)
	for f in 4:
		var fo := o + Vector2i(f * 32, 0)
		_machine_base(fo, WHITE)
		bevel(fo, 4, 5, 10, 22, Color8(230, 120, 70), Color8(255, 170, 120), Color8(150, 70, 40))
		bevel(fo, 15, 5, 10, 22, Color8(110, 180, 240), Color8(170, 220, 255), Color8(60, 110, 170))
		for k in 3:
			var by := 24 - ((f * 5 + k * 7) % 18)
			px(fo, 8 + k, by, WHITE)
			px(fo, 19 + k, 24 - ((f * 5 + k * 7 + 5) % 18), WHITE)
		lamp(fo, 27, 4, CYAN)
		glow_rect(fo, 27, 12, 2, 12, Color8(120, 220, 255))
		rect(fo, 27, 12, 2, 12, Color8(50, 90, 120))
		arrow(fo, 2)


static func _reduktion() -> void:
	var o := _alloc("reduktion", 32 * 4, 32)
	for f in 4:
		var fo := o + Vector2i(f * 32, 0)
		_machine_base(fo, M_DK)
		circle(fo, 15, 16, 12.0, M_LT, true)
		circle(fo, 15, 16, 9.5, M_MD)
		var r := 4.0 + f * 0.6 if f < 3 else 5.2
		circle(fo, 15, 16, r + 1.0, Color8(120, 40, 20))
		glow_circle(fo, 15, 16, r, Color8(255, 110 + f * 20, 40))
		for k in 8:
			var a := k * TAU / 8.0
			px(fo, int(15 + cos(a) * 10.5), int(16 + sin(a) * 10.5), OUT)
		lamp(fo, 3, 3, GREEN)
		arrow(fo, 2)


static func _werkstatt() -> void:
	var o := _alloc("werkstatt", 32, 32)
	_machine_base(o, Color8(200, 160, 60))
	rect(o, 3, 3, 26, 26, Color8(150, 116, 40))
	for i in 26:
		if (i / 2) % 2 == 0:
			px(o, 3 + i, 3, OUT)
	bevel(o, 6, 8, 18, 16, M_MD, M_LT, M_DK)
	# Roboterarm
	rect(o, 14, 10, 2, 9, OUT)
	rect(o, 14, 10, 8, 2, OUT)
	rect(o, 15, 11, 6, 1, HAZ)
	circle(o, 15, 19, 2.5, M_LT, true)
	glow(o, 21, 12, Color8(120, 255, 160))
	lamp(o, 26, 25, GREEN)
	arrow(o, 2)


static func _verfluessiger() -> void:
	var o := _alloc("verfluessiger", 32, 32)
	_machine_base(o, Color8(200, 220, 236))
	for k in 3:
		var y := 6 + k * 7
		rect(o, 4, y, 20, 4, OUT)
		rect(o, 5, y + 1, 18, 2, M_LT)
		for x in range(5, 23, 3):
			px(o, x, y + 1, WHITE)
	for k in 4:
		glow(o, 26, 6 + k * 6, CYAN)
		px(o, 26, 6 + k * 6, CYAN.darkened(0.4))
	lamp(o, 3, 27, GREEN)
	arrow(o, 2)


static func _rampe() -> void:
	var o := _alloc("rampe", 48, 48)
	rect(o, 0, 0, 48, 48, OUT)
	rect(o, 1, 1, 46, 46, Color8(120, 118, 112))
	for i in 46:
		if (i / 3) % 2 == 0:
			px(o, 1 + i, 1, HAZ)
			px(o, 1 + i, 46, HAZ)
			px(o, 1, 1 + i, HAZ)
			px(o, 46, 1 + i, HAZ)
	circle(o, 24, 24, 13.0, Color8(80, 78, 74), true)
	circle(o, 24, 24, 9.0, Color8(40, 38, 36))
	# Startturm
	bevel(o, 38, 6, 7, 30, M_DK, M_MD, M_VD)
	for y in range(8, 34, 4):
		rect(o, 39, y, 5, 1, OUT)
	rect(o, 33, 14, 6, 2, M_LT)
	rect(o, 33, 26, 6, 2, M_LT)
	for k in 4:
		glow(o, 4 + k * 13, 4, RED)
		px(o, 4 + k * 13, 4, RED.darkened(0.4))


# --- Rohstoffe (8 × 8) ------------------------------------------------------------------------

static func _build_items() -> void:
	for i in range(1, MWDefs.ITEM_COUNT):
		var o := _alloc("item_%d" % i, 8, 8)
		_item(o, i)


static func _item(o: Vector2i, i: int) -> void:
	var c: Color = MWDefs.ITEM_COLORS[i]
	match i:
		MWDefs.REGOLITH:
			circle(o, 3.2, 4.4, 2.8, c, true)
			circle(o, 5.4, 3.4, 2.2, c.lightened(0.1), true)
			px(o, 4, 2, c.lightened(0.4))
		MWDefs.ILMENIT:
			for y in 8:
				for x in 8:
					var d := absf(x + 0.5 - 4.0) * 1.3 + absf(y + 0.5 - 4.0)
					if d < 4.0:
						px(o, x, y, OUT if d > 3.2 else c)
			px(o, 3, 2, Color8(170, 160, 220))
			px(o, 4, 3, Color8(120, 110, 170))
		MWDefs.EIS:
			rect(o, 1, 1, 6, 6, OUT)
			rect(o, 2, 2, 4, 4, c)
			rect(o, 2, 2, 4, 1, Color.WHITE)
			px(o, 2, 3, Color.WHITE)
		MWDefs.WASSER, MWDefs.SAUERSTOFF, MWDefs.WASSERSTOFF, MWDefs.TREIBSTOFF:
			rect(o, 2, 1, 4, 7, OUT)
			rect(o, 1, 2, 6, 5, OUT)
			rect(o, 2, 2, 4, 5, c)
			rect(o, 3, 0, 2, 1, OUT)
			px(o, 2, 2, c.lightened(0.5))
			if i == MWDefs.TREIBSTOFF:
				rect(o, 2, 4, 4, 1, RED)
			elif i == MWDefs.SAUERSTOFF:
				rect(o, 3, 1, 2, 1, Color.WHITE)
			elif i == MWDefs.WASSERSTOFF:
				rect(o, 3, 1, 2, 1, Color8(200, 60, 40))
		MWDefs.EISEN:
			rect(o, 0, 3, 8, 4, OUT)
			rect(o, 1, 2, 6, 1, OUT)
			rect(o, 1, 3, 6, 3, c)
			rect(o, 2, 3, 4, 1, Color.WHITE)
		MWDefs.ZIEGEL:
			rect(o, 0, 2, 8, 5, OUT)
			rect(o, 1, 3, 6, 3, c)
			px(o, 4, 3, c.darkened(0.4))
			px(o, 4, 4, c.darkened(0.4))
			rect(o, 1, 3, 3, 1, c.lightened(0.25))
		MWDefs.GLAS:
			rect(o, 1, 1, 6, 6, OUT)
			rect(o, 2, 2, 4, 4, c)
			px(o, 2, 5, Color.WHITE)
			px(o, 3, 4, Color.WHITE)
			px(o, 4, 3, Color.WHITE)
		MWDefs.BAUTEIL:
			circle(o, 4, 4, 3.6, c, true)
			circle(o, 4, 4, 1.4, OUT)
			px(o, 4, 0, OUT)
			px(o, 0, 4, OUT)
			px(o, 7, 4, OUT)
			px(o, 4, 7, OUT)


# --- Drohne, Rakete, Glanz ---------------------------------------------------------------------

static func _build_misc() -> void:
	# Drohne: 4 Bilder (Rotoren), 20 × 20
	var o := _alloc("drohne", 20 * 4, 20)
	for f in 4:
		var fo := o + Vector2i(f * 20, 0)
		for i in 9:
			px(fo, 4 + i, 4 + i, OUT)
			px(fo, 5 + i, 4 + i, M_DK)
			px(fo, 15 - i, 4 + i, OUT)
			px(fo, 14 - i, 4 + i, M_DK)
		for k in 4:
			var cx := 4 if k % 2 == 0 else 15
			var cy := 4 if k < 2 else 15
			circle(fo, cx + 0.5, cy + 0.5, 3.6, Color(0.8, 0.84, 0.92, 0.35))
			var a := f * PI / 4.0 + k * 0.8
			for r in range(-3, 4):
				if r == 0:
					continue
				px(fo, cx + int(round(cos(a) * r)), cy + int(round(sin(a) * r)), Color(0.92, 0.94, 1.0, 0.85))
			rect(fo, cx - 1, cy - 1, 3, 3, OUT)
			px(fo, cx, cy, ORANGE)
		bevel(fo, 6, 6, 8, 8, WHITE, Color.WHITE, M_MD)
		rect(fo, 8, 8, 4, 2, ORANGE)
		glow_rect(fo, 8, 8, 4, 2, ORANGE)
		px(fo, 9, 11, CYAN)
		glow(fo, 9, 11, CYAN)
	# Rakete (von oben): 16 × 16
	var r := _alloc("rakete", 16, 16)
	circle(r, 8, 8, 6.5, WHITE, true)
	circle(r, 8, 8, 3.5, Color8(210, 214, 222))
	circle(r, 8, 8, 1.5, RED)
	for d in [Vector2i(0, -7), Vector2i(7, 0), Vector2i(0, 7), Vector2i(-7, 0)]:
		rect(r, 8 + d.x - 1, 8 + d.y - 1, 2, 2, M_DK)
	# Flamme (für den Start)
	var fl := _alloc("flamme", 16, 16)
	for y in 16:
		for x in 16:
			var d := Vector2(x + 0.5 - 8, y + 0.5 - 8).length()
			if d < 7.5:
				var k := d / 7.5
				var c := Color(1.0, 0.95 - k * 0.5, 0.6 - k * 0.6, 1.0 - k * 0.7)
				px(fl, x, y, c)
				glow(fl, x, y, c * (1.0 - k))
	# weißer Pixel (Linien, Flächen)
	var wp := _alloc("weiss", 4, 4)
	rect(wp, 0, 0, 4, 4, Color.WHITE)


## Region der Animation (4 Bilder) oder des Standbilds eines Gebäudes
static func building_region(b: MWBuilding) -> String:
	if b.kind == MWDefs.K_BELT:
		if b.curve == 1:
			return "band_kurve_l"
		if b.curve == -1:
			return "band_kurve_r"
		return "band"
	return b.type


static func animated(name: String) -> bool:
	return name.begins_with("band") or name == "bohrer" or name == "eisbohrer" or name == "elektrolyse" or name == "reduktion" or name == "drohne"


## Symbol eines Gebäudes für Bauleiste und Menüs (erstes Bild)
static func icon(type: String) -> AtlasTexture:
	ensure()
	var r := region(type if has_region(type) else "band")
	var w := r.size.y if animated(type) or type == "band" else r.size.x
	var t := AtlasTexture.new()
	t.atlas = atlas
	t.region = Rect2(r.position, Vector2(w, r.size.y))
	return t


static func item_icon(item: int) -> AtlasTexture:
	ensure()
	var t := AtlasTexture.new()
	t.atlas = atlas
	t.region = Rect2(region("item_%d" % item))
	return t


# --- Karte ---------------------------------------------------------------------------------------

## Erzeugt das Kartenbild (16 Pixel je Feld).
static func terrain_image(w: MWWorld) -> Image:
	var tiles := {}
	for t in 6:
		var arr: Array[Image] = []
		for v in 6:
			arr.append(_terrain_tile(t, v))
		tiles[t] = arr
	var img := Image.create(MWWorld.W * T, MWWorld.H * T, false, Image.FORMAT_RGBA8)
	var full := Rect2i(0, 0, T, T)
	for y in MWWorld.H:
		for x in MWWorld.W:
			var t := w.terrain[y * MWWorld.W + x]
			var v := int(hash2(x, y, w.seed_value) * 6.0) % 6
			if t == MWDefs.T_HANG:
				continue
			var arr: Array = tiles[t]
			img.blit_rect(arr[v], full, Vector2i(x * T, y * T))
	_dither_edges(img, w)
	_paint_slope(img, w)
	_paint_craters(img, w)
	return img


static func _terrain_tile(t: int, v: int) -> Image:
	var im := Image.create(T, T, false, Image.FORMAT_RGBA8)
	var base: Color
	match t:
		MWDefs.T_REGOLITH, MWDefs.T_FELS:
			base = Color8(134, 130, 122)
		MWDefs.T_ILMENIT:
			base = Color8(92, 86, 98)
		MWDefs.T_SCHATTEN:
			base = Color8(31, 35, 50)
		MWDefs.T_EIS:
			base = Color8(58, 74, 98)
		_:
			base = Color8(96, 94, 90)
	var s := v * 31 + t * 7
	for y in T:
		for x in T:
			# ruhige Flecken (4-Pixel-Raster, weich gemischt) und wenige Körner
			var fx := x / 4.0
			var fy := y / 4.0
			var ix := int(fx)
			var iy := int(fy)
			var ax := fx - ix
			var ay := fy - iy
			var n00 := hash2(ix % 4, iy % 4, s)
			var n10 := hash2((ix + 1) % 4, iy % 4, s)
			var n01 := hash2(ix % 4, (iy + 1) % 4, s)
			var n11 := hash2((ix + 1) % 4, (iy + 1) % 4, s)
			var n := lerpf(lerpf(n00, n10, ax), lerpf(n01, n11, ax), ay)
			var c := base.lightened((n - 0.5) * 0.09) if n > 0.5 else base.darkened((0.5 - n) * 0.09)
			var g := hash2(x, y, s + 101)
			if g > 0.975:
				c = c.lightened(0.12)
			elif g < 0.03:
				c = c.darkened(0.14)
			im.set_pixel(x, y, c)
	match t:
		MWDefs.T_REGOLITH:
			if hash2(v, 0, 91) > 0.4:
				var px_ := int(hash2(v, 1, 91) * 12) + 2
				var py_ := int(hash2(1, v, 93) * 12) + 2
				im.set_pixel(px_, py_, base.lightened(0.22))
				im.set_pixel(px_ + 1, py_, base.lightened(0.1))
				im.set_pixel(px_, py_ + 1, base.darkened(0.25))
				im.set_pixel(px_ + 1, py_ + 1, base.darkened(0.3))
		MWDefs.T_ILMENIT:
			for k in 4:
				var px_ := int(hash2(v, k, 11) * 14)
				var py_ := int(hash2(k, v, 13) * 14)
				im.set_pixel(px_, py_, Color8(150, 140, 190))
				im.set_pixel(px_ + 1, py_ + 1, Color8(48, 42, 58))
			for k in 6:
				var px2 := int(hash2(v, k, 15) * 15)
				var py2 := int(hash2(k, v, 17) * 15)
				im.set_pixel(px2, py2, Color8(58, 52, 66))
		MWDefs.T_EIS:
			# Reif: zwei helle Kristalle, ein paar hellere Flecken
			for k in 2:
				var px_ := int(hash2(v, k, 21) * 12) + 2
				var py_ := int(hash2(k, v, 23) * 12) + 2
				var ic := Color8(176, 208, 228)
				im.set_pixel(px_, py_, ic)
				im.set_pixel(px_ + 1, py_, ic.darkened(0.25))
				im.set_pixel(px_, py_ + 1, ic.darkened(0.35))
			for k in 5:
				var px3 := int(hash2(v, k, 25) * 15)
				var py3 := int(hash2(k, v, 27) * 15)
				im.set_pixel(px3, py3, base.lightened(0.12))
		MWDefs.T_FELS:
			var cx := 7.5 + (hash2(v, 1, 5) - 0.5) * 2.0
			var cy := 8.0 + (hash2(v, 2, 5) - 0.5) * 2.0
			var r := 5.4 + hash2(v, 3, 5) * 1.5
			for y in T:
				for x in T:
					var d := Vector2(x + 0.5 - cx, (y + 0.5 - cy) * 1.15)
					var l := d.length()
					if l < r + 1.6 and l >= r and d.y > 0:
						im.set_pixel(x, y, im.get_pixel(x, y).darkened(0.35))
					if l < r:
						var sh := clampf(0.5 + (-d.x - d.y) / (r * 2.2), 0.0, 1.0)
						var c := Color8(70, 68, 66).lerp(Color8(176, 172, 164), sh)
						if hash2(x, y, v + 50) > 0.85:
							c = c.darkened(0.15)
						im.set_pixel(x, y, Color8(30, 30, 34) if l > r - 0.9 else c)
	return im


## Weiche Übergänge: an Grenzen zwischen Regolith, Ilmenit, Kraterboden und Eis werden die
## Randpixel zufällig mit dem Nachbarn vermischt (ausgefranste statt gerader Kanten).
static func _dither_edges(img: Image, w: MWWorld) -> void:
	var soft := [MWDefs.T_REGOLITH, MWDefs.T_ILMENIT, MWDefs.T_SCHATTEN, MWDefs.T_EIS]
	var src := img.duplicate() as Image
	for y in MWWorld.H:
		for x in MWWorld.W:
			var t := w.terrain[y * MWWorld.W + x]
			if not soft.has(int(t)):
				continue
			for d in MWDefs.DIRS:
				var nx := x + d.x
				var ny := y + d.y
				if nx < 0 or ny < 0 or nx >= MWWorld.W or ny >= MWWorld.H:
					continue
				var nt := w.terrain[ny * MWWorld.W + nx]
				if nt == t or not soft.has(int(nt)):
					continue
				# nur in eine Richtung mischen (sonst doppelt), Fransen 4 Pixel tief
				if t > nt:
					continue
				for depth in 4:
					for k in T:
						var chance := (4 - depth) / 5.0
						if hash2(x * T + k, y * T + depth, int(d.x * 3 + d.y * 7) + 13) > chance:
							continue
						var lx := k
						var ly := k
						if d.x != 0:
							lx = (T - 1 - depth) if d.x > 0 else depth
						else:
							ly = (T - 1 - depth) if d.y > 0 else depth
						# Pixel des Nachbarn an der gespiegelten Stelle
						var mx := lx
						var my := ly
						if d.x != 0:
							mx = depth if d.x > 0 else T - 1 - depth
						else:
							my = depth if d.y > 0 else T - 1 - depth
						img.set_pixel(x * T + lx, y * T + ly, src.get_pixel(nx * T + mx, ny * T + my))
						# und umgekehrt etwas zurück
						if hash2(x * T + k, y * T + depth, 99) < chance * 0.6:
							img.set_pixel(nx * T + mx, ny * T + my, src.get_pixel(x * T + lx, y * T + ly))


static func _paint_slope(img: Image, w: MWWorld) -> void:
	var c0 := MWGen.CRATER
	for y in MWWorld.H:
		for x in MWWorld.W:
			if w.terrain[y * MWWorld.W + x] != MWDefs.T_HANG:
				continue
			for py in T:
				for pxx in T:
					var p := Vector2(x + (pxx + 0.5) / T, y + (py + 0.5) / T)
					var d := p - c0
					var r := d.length()
					var k := clampf((r - MWGen.CRATER_FLOOR + 1.0) / (MWGen.CRATER_RIM - MWGen.CRATER_FLOOR + 1.5), 0.0, 1.0)
					# Licht kommt flach von Norden-Westen: dem Licht zugewandte Hänge heller
					var facing := (-d.normalized()).dot(Vector2(0.55, 0.83))
					var base := Color8(34, 38, 52).lerp(Color8(108, 104, 98), k)
					base = base.lerp(Color8(150, 146, 138), clampf(facing, 0.0, 1.0) * 0.35 * k)
					var n := hash2(x * T + pxx, y * T + py, 77)
					if n > 0.9:
						base = base.lightened(0.12)
					elif n < 0.1:
						base = base.darkened(0.15)
					if fposmod(r * 2.2 + hash2(int(atan2(d.y, d.x) * 40.0), 0, 3) * 0.6, 1.0) < 0.12:
						base = base.darkened(0.12)
					img.set_pixel(x * T + pxx, y * T + py, base)


static func _paint_craters(img: Image, w: MWWorld) -> void:
	for c in w.craters:
		var cx := c.x * T
		var cy := c.y * T
		var r := c.z * T
		for y in range(int(cy - r - 3), int(cy + r + 4)):
			for x in range(int(cx - r - 3), int(cx + r + 4)):
				if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
					continue
				var tx := x / T
				var ty := y / T
				if w.terrain[ty * MWWorld.W + tx] != MWDefs.T_REGOLITH and w.terrain[ty * MWWorld.W + tx] != MWDefs.T_ILMENIT:
					continue
				var d := Vector2(x + 0.5 - cx, y + 0.5 - cy)
				var l := d.length()
				if l > r + 2.5:
					continue
				var col := img.get_pixel(x, y)
				var lit := d.normalized().dot(Vector2(0.6, 0.8))
				if l < r:
					# Innen: der dem Licht abgewandte Rand (oben links) liegt im Schatten
					var k := 1.0 - l / r
					col = col.darkened(clampf(0.1 + (-lit) * 0.35 * (1.0 - k * 0.5), 0.0, 0.45))
				elif l < r + 2.5:
					col = col.lightened(clampf(lit * 0.25, 0.0, 0.25)) if lit > 0 else col.darkened(0.06)
				img.set_pixel(x, y, col)
