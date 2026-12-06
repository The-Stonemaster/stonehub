class_name ATArt
extends RefCounted
## Athena – Pixelgrafik im Stil der 16-Bit-Heimkonsolen, komplett im Code erzeugt (keine fremden Dateien).
## Ein Atlas (Image + ImageTexture) mit Kacheln aller Themen, Figuren, Gegnern, Bossen, Gegenständen
## und Effekten. Räume werden daraus einmal je Zustand zu einem Bild zusammengesetzt (ATView).
##
## Namen: Kacheln „<thema>/<name>[_<variante>]“, Figuren „spr/<name>“, Gegenstände „item/<id>“.

const ATLAS_W := 512
const ATLAS_H := 768

static var img: Image
static var tex: ImageTexture
static var rects := {}
static var _cx := 0
static var _cy := 0
static var _row_h := 0
static var _rng := RandomNumberGenerator.new()

# --- Farben ----------------------------------------------------------------------------------
const OUT := Color8(24, 20, 32)
const G_BASE := Color8(88, 168, 72)
const G_DARK := Color8(60, 132, 52)
const G_LIGHT := Color8(128, 200, 88)
const G_DEEP := Color8(40, 100, 44)
const PATH := Color8(216, 184, 124)
const PATH_D := Color8(184, 150, 96)
const PATH_L := Color8(236, 212, 160)
const SAND := Color8(234, 216, 156)
const SAND_D := Color8(208, 186, 124)
const WATER := Color8(56, 112, 208)
const WATER_D := Color8(40, 84, 176)
const WATER_L := Color8(150, 200, 248)
const TREE_D := Color8(30, 84, 44)
const TREE_M := Color8(48, 120, 56)
const TREE_L := Color8(92, 168, 72)
const TRUNK := Color8(108, 70, 40)
const ROCK_L := Color8(176, 160, 136)
const ROCK_M := Color8(140, 120, 100)
const ROCK_D := Color8(96, 80, 68)
const ROOF_L := Color8(220, 108, 88)
const ROOF_M := Color8(184, 66, 56)
const ROOF_D := Color8(132, 42, 40)
const PLASTER := Color8(236, 224, 196)
const BEAM := Color8(118, 78, 46)
const WOOD_L := Color8(196, 140, 84)
const WOOD_M := Color8(160, 108, 60)
const WOOD_D := Color8(112, 72, 40)
const GOLD := Color8(248, 200, 64)
const GOLD_D := Color8(184, 128, 32)
const RUIN_L := Color8(164, 168, 176)
const RUIN_M := Color8(128, 132, 144)
const RUIN_D := Color8(88, 92, 108)
const TEM_L := Color8(124, 148, 116)
const TEM_M := Color8(92, 112, 88)
const TEM_D := Color8(60, 76, 60)
const TEM_FL := Color8(118, 126, 104)
const TEM_FD := Color8(90, 98, 80)
const MOSS := Color8(96, 156, 72)
const TUR_WL := Color8(84, 96, 128)
const TUR_WM := Color8(56, 64, 92)
const TUR_WD := Color8(34, 38, 60)
const TUR_FL := Color8(176, 184, 200)
const TUR_FM := Color8(146, 154, 172)
const TUR_FD := Color8(108, 116, 136)
const CYAN := Color8(96, 232, 255)
const CYAN_D := Color8(40, 150, 200)
const RED := Color8(240, 64, 56)
const RED_D := Color8(160, 32, 40)
const IN_FLOOR := Color8(184, 128, 80)
const IN_FLOOR_D := Color8(148, 98, 58)
const IN_WALL := Color8(228, 206, 168)


static func ensure() -> void:
	if tex != null:
		return
	build()


static func build() -> void:
	_rng.seed = 4271
	img = Image.create_empty(ATLAS_W, ATLAS_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	rects = {}
	_cx = 0
	_cy = 0
	_row_h = 0
	_outdoor_tiles()
	_house_tiles()
	_ruin_tiles()
	_temple_tiles()
	_tower_tiles()
	_interior_tiles()
	_shared_objects()
	_player_sprites()
	_npc_sprites()
	_enemy_sprites()
	_boss_sprites()
	_items()
	_fx()
	tex = ImageTexture.create_from_image(img)


static func r(name: String) -> Rect2:
	return rects.get(name, rects.get("fx/missing", Rect2(0, 0, 16, 16)))


static func has(name: String) -> bool:
	return rects.has(name)


# =================================================================== Werkzeuge ================

static func _cell(name: String, w: int = 16, h: int = 16) -> Vector2i:
	if _cx + w > ATLAS_W:
		_cx = 0
		_cy += _row_h
		_row_h = 0
	var o := Vector2i(_cx, _cy)
	rects[name] = Rect2(o.x, o.y, w, h)
	_cx += w
	_row_h = maxi(_row_h, h)
	return o


static func _px(o: Vector2i, x: int, y: int, c: Color, w: int = 16, h: int = 16) -> void:
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	if c.a >= 1.0:
		img.set_pixel(o.x + x, o.y + y, c)
	elif c.a > 0.0:
		var b := img.get_pixel(o.x + x, o.y + y)
		img.set_pixel(o.x + x, o.y + y, b.blend(c) if b.a > 0.0 else c)


static func _rect(o: Vector2i, x: int, y: int, w: int, h: int, c: Color, cw: int = 16, ch: int = 16) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_px(o, xx, yy, c, cw, ch)


static func _fill(o: Vector2i, c: Color, w: int = 16, h: int = 16) -> void:
	_rect(o, 0, 0, w, h, c, w, h)


static func _disc(o: Vector2i, cx: float, cy: float, rx: float, ry: float, c: Color, cw: int = 16, ch: int = 16) -> void:
	for y in ch:
		for x in cw:
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_px(o, x, y, c, cw, ch)


static func _speckle(o: Vector2i, c: Color, n: int, w: int = 16, h: int = 16, x0: int = 0, y0: int = 0) -> void:
	for i in n:
		_px(o, x0 + _rng.randi_range(0, w - 1), y0 + _rng.randi_range(0, h - 1), c)


## Umriss um alle nicht durchsichtigen Pixel einer Zelle (außen, dunkel)
static func _outline(o: Vector2i, w: int, h: int, c: Color = OUT) -> void:
	var solid := []
	for y in h:
		var row := []
		for x in w:
			row.append(img.get_pixel(o.x + x, o.y + y).a > 0.5)
		solid.append(row)
	for y in h:
		for x in w:
			if solid[y][x]:
				continue
			var near := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x
				var ny := y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and solid[ny][nx]:
					near = true
			if near:
				img.set_pixel(o.x + x, o.y + y, c)


## Sprite aus Textzeilen; pal: Zeichen → Farbe, „.“ = durchsichtig
static func _sprite(name: String, rows: Array, pal: Dictionary, flip: bool = false) -> Vector2i:
	var h := rows.size()
	var w := (rows[0] as String).length()
	var o := _cell(name, w, h)
	for y in h:
		var row: String = rows[y]
		for x in w:
			var ch := row[x]
			if ch == "." or not pal.has(ch):
				continue
			var xx := w - 1 - x if flip else x
			img.set_pixel(o.x + xx, o.y + y, pal[ch])
	return o


## Kopiert eine vorhandene Zelle (optional gespiegelt oder gedreht: rot = Vierteldrehungen im Uhrzeigersinn)
static func _copy(src: String, name: String, flip: bool = false, rot: int = 0) -> void:
	var sr: Rect2 = rects[src]
	var w := int(sr.size.x)
	var h := int(sr.size.y)
	var o := _cell(name, w if rot % 2 == 0 else h, h if rot % 2 == 0 else w)
	for y in h:
		for x in w:
			var c := img.get_pixel(int(sr.position.x) + x, int(sr.position.y) + y)
			var xx := w - 1 - x if flip else x
			var yy := y
			var tx := xx
			var ty := yy
			match rot % 4:
				1:
					tx = h - 1 - yy
					ty = xx
				2:
					tx = w - 1 - xx
					ty = h - 1 - yy
				3:
					tx = yy
					ty = w - 1 - xx
			img.set_pixel(o.x + tx, o.y + ty, c)


static func _shade(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)


# =================================================================== Oberwelt =================

static func _grass(o: Vector2i, seed_v: int) -> void:
	_rng.seed = 1000 + seed_v
	_fill(o, G_BASE)
	for i in 10:
		var x := _rng.randi_range(0, 15)
		var y := _rng.randi_range(1, 15)
		_px(o, x, y, G_DARK)
		_px(o, x, y - 1, G_DARK)
		_px(o, x + 1, y - 1, G_LIGHT)
	_speckle(o, G_LIGHT, 5)


static func _outdoor_tiles() -> void:
	for v in 4:
		_grass(_cell("out/grass_%d" % v), v)
	# Blumen
	for v in 2:
		var o := _cell("out/flowers_%d" % v)
		_grass(o, 10 + v)
		var cols := [Color8(250, 250, 240), Color8(250, 220, 80), Color8(240, 110, 130), Color8(170, 140, 250)]
		for i in 4:
			var x := 2 + (i % 2) * 7 + _rng.randi_range(0, 3)
			var y := 2 + (i / 2) * 7 + _rng.randi_range(0, 3)
			var c: Color = cols[(i + v) % cols.size()]
			_px(o, x, y - 1, c)
			_px(o, x - 1, y, c)
			_px(o, x + 1, y, c)
			_px(o, x, y + 1, c)
			_px(o, x, y, Color8(250, 210, 60))
	# Weg und Sand
	for v in 2:
		var o := _cell("out/path_%d" % v)
		_rng.seed = 2000 + v
		_fill(o, PATH)
		_speckle(o, PATH_D, 14)
		_speckle(o, PATH_L, 8)
		for i in 2:
			var x := _rng.randi_range(2, 13)
			var y := _rng.randi_range(2, 13)
			_rect(o, x, y, 2, 1, PATH_D)
			_px(o, x, y - 1, PATH_L)
	var sd := _cell("out/sand")
	_rng.seed = 2100
	_fill(sd, SAND)
	_speckle(sd, SAND_D, 12)
	_speckle(sd, Color8(248, 236, 190), 6)
	# Wasser (2 Bilder)
	for f in 2:
		var o := _cell("out/water_%d" % f)
		_fill(o, WATER)
		for y in 16:
			for x in 16:
				var wv := sin((x + f * 4) * 0.8 + y * 0.45) + sin(y * 1.3 - f * 1.5)
				if wv > 1.45:
					_px(o, x, y, WATER_L)
				elif wv < -1.3:
					_px(o, x, y, WATER_D)
	# Brücke (Planken quer zum Weg, also senkrechte Bretter)
	var br := _cell("out/bridge")
	_fill(br, WOOD_M)
	for x in 16:
		if x % 4 == 0:
			_rect(br, x, 0, 1, 16, WOOD_D)
		elif x % 4 == 1:
			_rect(br, x, 0, 1, 16, WOOD_L)
	_rect(br, 0, 0, 16, 1, WOOD_D)
	_rect(br, 0, 15, 16, 1, WOOD_D)
	_rect(br, 0, 1, 16, 1, Color8(80, 52, 30))
	for x in [2, 6, 10, 14]:
		_px(br, x, 3, Color8(70, 50, 40))
		_px(br, x, 12, Color8(70, 50, 40))
	# Baum (Krone füllt die Kachel)
	for v in 2:
		var o := _cell("out/tree_%d" % v)
		_rng.seed = 3000 + v
		_disc(o, 8, 8.5, 8.4, 8.2, TREE_D)
		_disc(o, 7.5, 7.5, 7.0, 6.6, TREE_M)
		for i in 7:
			var x := _rng.randi_range(3, 11)
			var y := _rng.randi_range(2, 10)
			_disc(o, x + 0.5, y + 0.5, 2.2, 1.8, TREE_L if i % 3 == 0 else Color8(70, 146, 64))
		_disc(o, 5.5, 4.5, 2.4, 1.8, Color8(126, 196, 92))
		_speckle(o, TREE_D, 6, 12, 10, 2, 3)
		_rect(o, 6, 14, 4, 2, TRUNK)
		_px(o, 7, 14, Color8(140, 96, 56))
	# Gebüsch
	var bu := _cell("out/bush")
	_rng.seed = 3100
	_disc(bu, 8, 9, 7.6, 6.6, Color8(30, 92, 44))
	_disc(bu, 8, 8.5, 6.6, 5.6, Color8(56, 144, 64))
	for i in 6:
		_disc(bu, _rng.randi_range(4, 12) + 0.5, _rng.randi_range(5, 11) + 0.5, 1.8, 1.4, Color8(96, 184, 80))
	_speckle(bu, Color8(36, 104, 48), 6, 10, 8, 3, 5)
	_outline(bu, 16, 16, Color8(24, 60, 32))
	# Fels (Klippe): Oberseite und Wand
	for v in 2:
		var o := _cell("out/cliff_top_%d" % v)
		_rng.seed = 3200 + v
		_fill(o, ROCK_L)
		_speckle(o, ROCK_M, 18)
		_speckle(o, Color8(200, 186, 160), 8)
		for i in 2:
			var x := _rng.randi_range(1, 12)
			var y := _rng.randi_range(1, 12)
			_rect(o, x, y, 3, 1, ROCK_M)
	for v in 2:
		var o := _cell("out/cliff_face_%d" % v)
		_rng.seed = 3300 + v
		_fill(o, ROCK_M)
		for y in 16:
			for x in 16:
				if (x + (y / 4) * 5 + v * 3) % 8 == 0:
					_px(o, x, y, ROCK_D)
		for x in 16:
			if (x + v * 2) % 5 == 0:
				_rect(o, x, 2, 1, 12, ROCK_D)
				_rect(o, x + 1, 2, 1, 12, ROCK_L)
		_rect(o, 0, 0, 16, 2, Color8(196, 180, 150))
		_rect(o, 0, 14, 16, 2, ROCK_D)
	# Zaun
	var fe := _cell("out/fence")
	_rect(fe, 0, 6, 16, 2, WOOD_L)
	_rect(fe, 0, 10, 16, 2, WOOD_M)
	_rect(fe, 0, 8, 16, 1, WOOD_D)
	_rect(fe, 0, 12, 16, 1, WOOD_D)
	for x in [2, 11]:
		_rect(fe, x, 3, 3, 12, WOOD_M)
		_rect(fe, x, 3, 1, 12, WOOD_L)
		_rect(fe, x + 2, 3, 1, 12, WOOD_D)
		_px(fe, x + 1, 2, WOOD_M)
	_outline(fe, 16, 16)
	# Schild
	var si := _cell("out/sign")
	_rect(si, 7, 9, 2, 6, WOOD_D)
	_rect(si, 2, 2, 12, 8, WOOD_L)
	_rect(si, 2, 8, 12, 2, WOOD_M)
	for y in [4, 6]:
		_rect(si, 4, y, 8, 1, WOOD_D)
	_outline(si, 16, 16)
	# Felsbrocken
	var bo := _cell("out/boulder")
	_disc(bo, 8, 9, 7.2, 6.4, ROCK_M)
	_disc(bo, 7, 7.5, 5.6, 4.6, ROCK_L)
	_disc(bo, 5.5, 5.5, 2.0, 1.4, Color8(214, 202, 180))
	_rect(bo, 9, 9, 3, 1, ROCK_D)
	_rect(bo, 4, 11, 2, 1, ROCK_D)
	_outline(bo, 16, 16)
	# Steinsäule (Steinkreis)
	var ws := _cell("out/standing")
	_rect(ws, 4, 1, 8, 14, Color8(150, 150, 160))
	_rect(ws, 4, 1, 3, 14, Color8(186, 186, 196))
	_rect(ws, 10, 1, 2, 14, Color8(104, 104, 120))
	_rect(ws, 5, 0, 6, 1, Color8(186, 186, 196))
	for y in [4, 8, 11]:
		_rect(ws, 6, y, 4, 1, Color8(90, 160, 220))
	_px(ws, 7, 6, Color8(90, 160, 220))
	_outline(ws, 16, 16)
	# Altar
	var al := _cell("out/altar")
	_rect(al, 1, 6, 14, 8, Color8(150, 150, 160))
	_rect(al, 1, 6, 14, 2, Color8(196, 196, 206))
	_rect(al, 1, 12, 14, 2, Color8(100, 100, 116))
	_disc(al, 8, 9.5, 3.0, 2.2, Color8(90, 170, 240))
	_disc(al, 8, 9.5, 1.5, 1.0, Color8(200, 240, 255))
	_outline(al, 16, 16)
	# Runenstein (Tempellichtung)
	var rs := _cell("out/runestone")
	_disc(rs, 8, 9, 6.0, 6.5, Color8(120, 124, 136))
	_disc(rs, 7, 8, 4.6, 5.0, Color8(156, 160, 172))
	for y in [5, 8, 11]:
		_rect(rs, 6, y, 4, 1, Color8(90, 190, 255))
	_outline(rs, 16, 16)


# =================================================================== Häuser ===================

static func _house_tiles() -> void:
	# Dach: Schindelreihen
	var ro := _cell("house/roof")
	_fill(ro, ROOF_M)
	for y in 16:
		if y % 4 == 3:
			_rect(ro, 0, y, 16, 1, ROOF_D)
		elif y % 4 == 0:
			_rect(ro, 0, y, 16, 1, ROOF_L)
	for y in range(0, 16, 4):
		var off := 0 if (y / 4) % 2 == 0 else 4
		for x in range(off, 16, 8):
			_rect(ro, x, y, 1, 3, ROOF_D)
	var rt := _cell("house/roof_top")      # Dachfirst
	_fill(rt, ROOF_M)
	for y in 16:
		if y % 4 == 3:
			_rect(rt, 0, y, 16, 1, ROOF_D)
	_rect(rt, 0, 0, 16, 3, Color8(110, 36, 34))
	_rect(rt, 0, 3, 16, 1, ROOF_L)
	var re := _cell("house/roof_eave")     # Traufe unten
	_fill(re, ROOF_M)
	for y in 12:
		if y % 4 == 3:
			_rect(re, 0, y, 16, 1, ROOF_D)
	_rect(re, 0, 12, 16, 2, ROOF_D)
	_rect(re, 0, 14, 16, 2, Color8(90, 30, 30))
	# Wand mit Fachwerk
	var wa := _cell("house/wall")
	_fill(wa, PLASTER)
	_rect(wa, 0, 0, 16, 2, BEAM)
	_rect(wa, 0, 14, 16, 2, BEAM)
	_rect(wa, 0, 0, 2, 16, BEAM)
	_rect(wa, 14, 0, 2, 16, BEAM)
	for i in 10:
		_px(wa, 3 + i, 3 + i, BEAM)
		_px(wa, 4 + i, 3 + i, BEAM)
	var wi := _cell("house/window")
	_fill(wi, PLASTER)
	_rect(wi, 0, 0, 16, 2, BEAM)
	_rect(wi, 0, 14, 16, 2, BEAM)
	_rect(wi, 3, 3, 10, 9, BEAM)
	_rect(wi, 4, 4, 8, 7, Color8(96, 160, 220))
	_rect(wi, 4, 4, 3, 2, Color8(200, 230, 250))
	_rect(wi, 7, 4, 1, 7, BEAM)
	_rect(wi, 4, 7, 8, 1, BEAM)
	_rect(wi, 2, 12, 12, 1, WOOD_L)
	var dr := _cell("house/door")
	_fill(dr, PLASTER)
	_rect(dr, 0, 0, 16, 2, BEAM)
	_rect(dr, 3, 2, 10, 14, Color8(84, 52, 30))
	_rect(dr, 4, 3, 8, 13, WOOD_M)
	for x in [6, 9]:
		_rect(dr, x, 3, 1, 13, WOOD_D)
	_px(dr, 10, 10, GOLD)
	_px(dr, 10, 9, GOLD_D)
	_rect(dr, 4, 3, 8, 1, WOOD_L)


# =================================================================== Ruinen ===================

static func _ruin_tiles() -> void:
	for v in 3:
		var o := _cell("ruin/floor_%d" % v)
		_rng.seed = 4000 + v
		_fill(o, RUIN_M)
		_rect(o, 0, 0, 16, 1, RUIN_L)
		_rect(o, 0, 0, 1, 16, RUIN_L)
		_rect(o, 0, 15, 16, 1, RUIN_D)
		_rect(o, 15, 0, 1, 16, RUIN_D)
		_rect(o, 8, 1, 1, 7, RUIN_D)
		_rect(o, 1, 8, 14, 1, RUIN_D)
		_speckle(o, RUIN_L, 6)
		_speckle(o, RUIN_D, 5)
		if v == 1:
			for i in 5:
				_px(o, 3 + i * 2, 8 - (i % 2), MOSS)
			_px(o, 5, 7, G_LIGHT)
		if v == 2:
			_rect(o, 10, 3, 1, 4, RUIN_D)
			_rect(o, 11, 6, 2, 1, RUIN_D)
	for v in 2:
		var o := _cell("ruin/wall_%d" % v)
		_rng.seed = 4100 + v
		_fill(o, RUIN_M)
		for y in 16:
			if y % 5 == 4:
				_rect(o, 0, y, 16, 1, RUIN_D)
		for row in 4:
			var off := 0 if row % 2 == 0 else 4
			for x in range(off, 16, 8):
				_rect(o, x, row * 5, 1, 4, RUIN_D)
				_rect(o, x + 1, row * 5, 1, 4, RUIN_L)
		for i in 6:
			_px(o, _rng.randi_range(0, 15), _rng.randi_range(0, 4), MOSS)
		_rect(o, 0, 0, 16, 1, Color8(110, 170, 80))
		_speckle(o, Color8(76, 140, 64), 4, 16, 6)
	var pi := _cell("ruin/pillar")
	_rect(pi, 3, 0, 10, 16, RUIN_M)
	_rect(pi, 3, 0, 3, 16, RUIN_L)
	_rect(pi, 11, 0, 2, 16, RUIN_D)
	_rect(pi, 2, 0, 12, 2, RUIN_L)
	_rect(pi, 2, 14, 12, 2, RUIN_D)
	_px(pi, 6, 6, MOSS)
	_px(pi, 7, 5, MOSS)
	_outline(pi, 16, 16)
	# Stromboden (2 Bilder)
	for f in 2:
		var o := _cell("ruin/electric_%d" % f)
		_fill(o, Color8(48, 54, 78))
		_rect(o, 0, 0, 16, 1, Color8(70, 78, 108))
		_rect(o, 0, 15, 16, 1, Color8(30, 34, 50))
		_rect(o, 1, 1, 14, 14, Color8(56, 62, 90))
		var y := 4 + f * 4
		var pts := [Vector2i(0, y), Vector2i(4, y - 3), Vector2i(7, y + 2), Vector2i(11, y - 2), Vector2i(15, y + 1)]
		for i in pts.size() - 1:
			_line(o, pts[i], pts[i + 1], CYAN)
		_px(o, 3 + f * 6, 12 - f * 7, Color8(200, 250, 255))
		_px(o, 12 - f * 5, 3 + f * 8, CYAN_D)
	# Laserauge
	var la := _cell("ruin/laser")
	_rect(la, 1, 1, 14, 14, Color8(70, 76, 96))
	_rect(la, 1, 1, 14, 2, Color8(110, 118, 140))
	_rect(la, 1, 13, 14, 2, Color8(40, 44, 60))
	_disc(la, 8, 8.5, 4.0, 4.0, Color8(40, 20, 24))
	_disc(la, 8, 8.5, 2.8, 2.8, RED)
	_px(la, 7, 7, Color8(255, 200, 190))
	_outline(la, 16, 16)
	# Turmwand und Turmtor
	for v in 2:
		var o := _cell("ruin/tower_%d" % v)
		_fill(o, Color8(222, 226, 236))
		for y in 16:
			if y % 8 == 7:
				_rect(o, 0, y, 16, 1, Color8(168, 176, 196))
		_rect(o, 0 if v == 0 else 8, 0, 1, 7, Color8(168, 176, 196))
		_rect(o, 8 if v == 0 else 0, 8, 1, 7, Color8(168, 176, 196))
		_rect(o, 3, 3, 3, 1, Color8(110, 200, 255) if v == 0 else Color8(240, 120, 110))
	var td := _cell("ruin/towerdoor")
	_fill(td, Color8(70, 76, 96))
	_rect(td, 0, 0, 16, 2, Color8(120, 130, 160))
	_rect(td, 7, 2, 2, 14, Color8(40, 44, 60))
	for y in range(4, 16, 4):
		_rect(td, 1, y, 14, 1, Color8(56, 60, 80))
	var tdo := _cell("ruin/towerdoor_open")
	_fill(tdo, Color8(16, 18, 28))
	_rect(tdo, 0, 0, 16, 2, Color8(120, 130, 160))
	_rect(tdo, 2, 10, 12, 6, Color8(30, 36, 56))
	var ts := _cell("ruin/socket")       # runde Vertiefung (mittig über beide Torkacheln)
	_disc(ts, 8, 8, 6, 6, Color8(40, 44, 60))
	_disc(ts, 8, 8, 4, 4, Color8(24, 26, 40))
	var tsl := _cell("ruin/socket_lit")
	_disc(tsl, 8, 8, 6, 6, Color8(40, 80, 110))
	_disc(tsl, 8, 8, 4, 4, CYAN)
	_disc(tsl, 7, 7, 1.5, 1.5, Color8(230, 255, 255))


static func _line(o: Vector2i, a: Vector2i, b: Vector2i, c: Color, w: int = 16, h: int = 16) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in n + 1:
		var t := float(i) / maxf(1.0, float(n))
		_px(o, roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)), c, w, h)


# =================================================================== Wurzeltempel =============

static func _temple_tiles() -> void:
	for v in 2:
		var o := _cell("tempel/wall_face_%d" % v)
		_fill(o, TEM_M)
		for y in 16:
			if y % 4 == 3:
				_rect(o, 0, y, 16, 1, TEM_D)
		for row in 4:
			var off := (0 if row % 2 == 0 else 4) + v * 2
			for x in range(off % 8, 16, 8):
				_rect(o, x, row * 4, 1, 3, TEM_D)
				_rect(o, x + 1, row * 4, 1, 3, TEM_L)
		_rng.seed = 5000 + v
		for i in 5:
			var x := _rng.randi_range(0, 15)
			_rect(o, x, 0, 1, _rng.randi_range(2, 7), MOSS)
		_rect(o, 0, 14, 16, 2, Color8(42, 54, 44))
	for v in 2:
		var o := _cell("tempel/wall_top_%d" % v)
		_rng.seed = 5100 + v
		_fill(o, Color8(70, 86, 68))
		_speckle(o, Color8(84, 104, 78), 20)
		_speckle(o, MOSS, 6)
		_speckle(o, Color8(52, 64, 50), 8)
	for v in 2:
		var o := _cell("tempel/floor_%d" % v)
		_rng.seed = 5200 + v
		_fill(o, TEM_FL)
		_rect(o, 0, 0, 16, 1, TEM_FD)
		_rect(o, 0, 0, 1, 16, TEM_FD)
		_rect(o, 8, 0, 1, 16, TEM_FD)
		_rect(o, 0, 8, 16, 1, TEM_FD)
		_rect(o, 1, 1, 7, 1, Color8(136, 144, 120))
		_rect(o, 9, 9, 7, 1, Color8(136, 144, 120))
		_speckle(o, TEM_FD, 5)
		if v == 1:
			_px(o, 3, 4, MOSS)
			_px(o, 12, 11, MOSS)
	var mo := _cell("tempel/moss")
	_rng.seed = 5300
	_fill(mo, TEM_FL)
	_disc(mo, 8, 8, 7, 6, Color8(80, 132, 64))
	_speckle(mo, Color8(110, 170, 80), 10, 12, 10, 2, 3)
	for i in 3:
		_line(mo, Vector2i(_rng.randi_range(0, 15), 0), Vector2i(_rng.randi_range(0, 15), 15), Color8(110, 78, 50))
	var pit := _cell("tempel/pit")
	_fill(pit, Color8(12, 14, 12))
	_rect(pit, 0, 0, 16, 4, TEM_D)
	_rect(pit, 0, 4, 16, 2, Color8(30, 36, 30))
	var fl := _cell("tempel/filled")
	_fill(fl, Color8(110, 106, 96))
	_rng.seed = 5400
	for i in 8:
		_disc(fl, _rng.randi_range(2, 13) + 0.5, _rng.randi_range(2, 13) + 0.5, 2.5, 2.0, Color8(140, 136, 124))
	_speckle(fl, Color8(80, 76, 70), 10)
	var st := _cell("tempel/statue")
	_rect(st, 3, 12, 10, 4, TEM_D)
	_disc(st, 8, 7.5, 5.0, 6.0, Color8(130, 140, 124))
	_disc(st, 6, 6, 1.4, 1.4, Color8(250, 200, 80))
	_disc(st, 10, 6, 1.4, 1.4, Color8(250, 200, 80))
	_px(st, 8, 8, Color8(200, 150, 60))
	_rect(st, 4, 1, 2, 2, Color8(130, 140, 124))
	_rect(st, 10, 1, 2, 2, Color8(130, 140, 124))
	_px(st, 5, 11, MOSS)
	_px(st, 11, 10, MOSS)
	_outline(st, 16, 16)
	var ta := _cell("tempel/tablet")
	_rect(ta, 2, 2, 12, 12, Color8(130, 136, 120))
	_rect(ta, 2, 2, 12, 2, Color8(160, 168, 148))
	for y in [6, 8, 10]:
		_rect(ta, 4, y, 8, 1, Color8(80, 86, 72))
	_outline(ta, 16, 16)
	_door_tiles("tempel", TEM_M, TEM_D, TEM_L)


## Türen einer Dungeon-Art: Schloss, große Tür, rissige Wand, Tor/Gitter
static func _door_tiles(theme: String, m: Color, d: Color, l: Color) -> void:
	var k := _cell(theme + "/lock")
	_fill(k, d)
	_rect(k, 1, 1, 14, 14, WOOD_M if theme == "tempel" else Color8(90, 96, 120))
	_rect(k, 1, 1, 14, 2, WOOD_L if theme == "tempel" else Color8(130, 138, 160))
	_disc(k, 8, 8, 3.2, 3.2, GOLD)
	_rect(k, 7, 8, 2, 4, Color8(30, 20, 20))
	_px(k, 7, 7, Color8(30, 20, 20))
	_px(k, 8, 7, Color8(30, 20, 20))
	var b := _cell(theme + "/bossdoor")
	_fill(b, d)
	_rect(b, 1, 1, 14, 14, Color8(120, 40, 40) if theme == "tempel" else Color8(110, 30, 40))
	_rect(b, 1, 1, 14, 2, Color8(170, 70, 60))
	_rect(b, 1, 7, 14, 2, GOLD_D)
	_disc(b, 8, 8, 4.2, 4.2, GOLD)
	_disc(b, 8, 8, 2.4, 2.4, Color8(140, 30, 30))
	_px(b, 8, 8, GOLD)
	var c := _cell(theme + "/cracked")
	_fill(c, m)
	for y in 16:
		if y % 4 == 3:
			_rect(c, 0, y, 16, 1, d)
	_line(c, Vector2i(3, 1), Vector2i(7, 6), Color8(20, 20, 24))
	_line(c, Vector2i(7, 6), Vector2i(5, 10), Color8(20, 20, 24))
	_line(c, Vector2i(7, 6), Vector2i(12, 9), Color8(20, 20, 24))
	_line(c, Vector2i(12, 9), Vector2i(11, 14), Color8(20, 20, 24))
	_line(c, Vector2i(5, 10), Vector2i(2, 14), Color8(20, 20, 24))
	_px(c, 8, 6, l)
	var g := _cell(theme + "/gate")
	if theme == "turm":
		_fill(g, Color(0, 0, 0, 0))
	else:
		_fill(g, Color8(20, 18, 16))
		for x in range(1, 16, 4):
			_rect(g, x, 0, 2, 16, Color8(110, 110, 120))
			_rect(g, x, 0, 1, 16, Color8(170, 170, 180))
		_rect(g, 0, 3, 16, 2, Color8(90, 90, 100))
		_rect(g, 0, 11, 16, 2, Color8(90, 90, 100))
	var e := _cell(theme + "/eye")
	_fill(e, m)
	_rect(e, 0, 0, 16, 2, l)
	_disc(e, 8, 8.5, 6.0, 4.0, Color8(240, 236, 220))
	_disc(e, 8, 8.5, 3.0, 3.0, Color8(200, 60, 40))
	_disc(e, 8, 8.5, 1.4, 1.4, Color8(20, 10, 10))
	_px(e, 7, 7, Color8(255, 255, 255))
	var ec := _cell(theme + "/eye_closed")
	_fill(ec, m)
	_rect(ec, 0, 0, 16, 2, l)
	_line(ec, Vector2i(2, 9), Vector2i(13, 9), Color8(30, 26, 22))
	_line(ec, Vector2i(3, 10), Vector2i(12, 10), d)
	for x in [4, 7, 10]:
		_px(ec, x, 11, Color8(30, 26, 22))
	var pl := _cell(theme + "/plate")
	_rect(pl, 1, 1, 14, 14, d)
	_rect(pl, 3, 3, 10, 10, Color8(170, 160, 120))
	_rect(pl, 3, 3, 10, 1, Color8(210, 200, 160))
	_rect(pl, 3, 12, 10, 1, Color8(120, 110, 80))
	var pp := _cell(theme + "/plate_down")
	_rect(pp, 1, 1, 14, 14, d)
	_rect(pp, 3, 3, 10, 10, Color8(130, 120, 90))
	_rect(pp, 3, 3, 10, 1, Color8(90, 80, 60))
	var up := _cell(theme + "/stairs_up")
	for i in 5:
		_rect(up, 1, 1 + i * 3, 14, 3, _shade(Color8(170, 170, 160), 1.0 - i * 0.12))
		_rect(up, 1, 3 + i * 3, 14, 1, Color8(60, 60, 60))
	_rect(up, 0, 0, 1, 16, d)
	_rect(up, 15, 0, 1, 16, d)
	var dn := _cell(theme + "/stairs_down")
	_fill(dn, Color8(16, 16, 20))
	for i in 4:
		_rect(dn, 1, 2 + i * 3, 14, 2, _shade(Color8(150, 150, 140), 0.85 - i * 0.18))
	_rect(dn, 0, 0, 1, 16, d)
	_rect(dn, 15, 0, 1, 16, d)


# =================================================================== Athenas Turm =============

static func _tower_tiles() -> void:
	for v in 2:
		var o := _cell("turm/wall_face_%d" % v)
		_fill(o, TUR_WM)
		_rect(o, 0, 0, 16, 2, TUR_WL)
		_rect(o, 0, 14, 16, 2, TUR_WD)
		_rect(o, 0, 7, 16, 1, TUR_WD)
		_rect(o, 0, 8, 16, 1, TUR_WL)
		_rect(o, 4 + v * 6, 2, 1, 12, TUR_WD)
		_rect(o, 5 + v * 6, 3, 2, 3, CYAN_D)
		_px(o, 5 + v * 6, 3, CYAN)
		_rect(o, 2, 11, 3, 1, CYAN_D if v == 0 else RED_D)
	for v in 2:
		var o := _cell("turm/wall_top_%d" % v)
		_fill(o, TUR_WD)
		_rect(o, 1, 1, 14, 14, Color8(44, 50, 74))
		_rect(o, 7 if v == 0 else 3, 1, 1, 14, Color8(30, 34, 52))
		_px(o, 4, 4, CYAN_D)
	for v in 2:
		var o := _cell("turm/floor_%d" % v)
		_fill(o, TUR_FM)
		_rect(o, 0, 0, 16, 1, TUR_FL)
		_rect(o, 0, 0, 1, 16, TUR_FL)
		_rect(o, 0, 15, 16, 1, TUR_FD)
		_rect(o, 15, 0, 1, 16, TUR_FD)
		_px(o, 2, 2, TUR_FD)
		_px(o, 13, 2, TUR_FD)
		_px(o, 2, 13, TUR_FD)
		_px(o, 13, 13, TUR_FD)
		if v == 1:
			_rect(o, 5, 5, 6, 6, Color8(156, 164, 182))
			_rect(o, 5, 5, 6, 1, TUR_FL)
	var ci := _cell("turm/circuit")
	_fill(ci, TUR_FM)
	_rect(ci, 0, 0, 16, 1, TUR_FL)
	_rect(ci, 0, 0, 1, 16, TUR_FL)
	_rect(ci, 0, 15, 16, 1, TUR_FD)
	_rect(ci, 15, 0, 1, 16, TUR_FD)
	_rect(ci, 3, 3, 10, 10, Color8(60, 120, 150))
	_rect(ci, 4, 4, 8, 8, Color8(80, 190, 230))
	_rect(ci, 4, 4, 8, 1, Color8(180, 245, 255))
	_rect(ci, 6, 6, 4, 4, Color8(130, 230, 255))
	var pit := _cell("turm/pit")
	_fill(pit, Color8(6, 8, 16))
	_rect(pit, 0, 0, 16, 3, TUR_WM)
	_rect(pit, 0, 3, 16, 1, CYAN_D)
	var fl := _cell("turm/filled")
	_fill(fl, Color8(110, 106, 100))
	_rng.seed = 6100
	for i in 7:
		_disc(fl, _rng.randi_range(2, 13) + 0.5, _rng.randi_range(2, 13) + 0.5, 2.4, 2.0, Color8(146, 140, 130))
	var sh := _cell("turm/rack")
	_rect(sh, 1, 0, 14, 16, Color8(40, 44, 64))
	_rect(sh, 1, 0, 14, 1, Color8(90, 98, 128))
	for y in range(2, 15, 3):
		_rect(sh, 2, y, 12, 2, Color8(60, 66, 92))
		_px(sh, 3, y, CYAN if y % 2 == 0 else Color8(120, 255, 140))
		_px(sh, 5, y, RED if y % 3 == 0 else CYAN_D)
	_outline(sh, 16, 16)
	var cr := _cell("turm/crystal_off")
	_rect(cr, 3, 12, 10, 4, Color8(60, 66, 92))
	for y in 11:
		var w := 1 + mini(y, 10 - y) / 2
		_rect(cr, 8 - w, 1 + y, w * 2, 1, Color8(50, 70, 130) if y > 2 else Color8(80, 100, 170))
	_outline(cr, 16, 16)
	var cl := _cell("turm/crystal_on")
	_rect(cl, 3, 12, 10, 4, Color8(60, 66, 92))
	for y in 11:
		var w2 := 1 + mini(y, 10 - y) / 2
		_rect(cl, 8 - w2, 1 + y, w2 * 2, 1, CYAN if y > 2 else Color8(220, 255, 255))
	_px(cl, 7, 4, Color8(255, 255, 255))
	_outline(cl, 16, 16)
	var co := _cell("turm/core")         # Athenas Sockel
	_rect(co, 0, 4, 16, 12, Color8(70, 80, 110))
	_rect(co, 0, 4, 16, 2, Color8(130, 140, 170))
	_rect(co, 2, 8, 12, 4, CYAN_D)
	_rect(co, 3, 9, 10, 2, CYAN)
	var tst := _cell("turm/statue")
	_rect(tst, 4, 10, 8, 6, TUR_WM)
	_rect(tst, 5, 2, 6, 9, Color8(150, 160, 186))
	_rect(tst, 5, 2, 2, 9, Color8(190, 198, 220))
	_disc(tst, 8, 4, 2.4, 2.0, CYAN)
	_outline(tst, 16, 16)
	_door_tiles("turm", TUR_WM, TUR_WD, TUR_WL)
	# Energiesperre (2 Bilder)
	for f in 2:
		var o := _cell("turm/barrier_%d" % f)
		for y in 16:
			for x in 16:
				var v := sin(x * 0.9 + y * 0.6 + f * 2.0) + sin(y * 1.4 - f * 1.3)
				var a := 0.5 + 0.25 * v
				_px(o, x, y, Color(0.4, 0.9, 1.0, clampf(a, 0.25, 0.85)))
		_rect(o, 0, 0, 16, 1, Color(0.8, 1.0, 1.0, 0.9))
		_rect(o, 0, 15, 16, 1, Color(0.8, 1.0, 1.0, 0.9))


# =================================================================== Innenräume ===============

static func _interior_tiles() -> void:
	var fl := _cell("innen/floor")
	_fill(fl, IN_FLOOR)
	for y in range(0, 16, 4):
		_rect(fl, 0, y, 16, 1, IN_FLOOR_D)
		var off := 3 if (y / 4) % 2 == 0 else 10
		_rect(fl, off, y, 1, 4, IN_FLOOR_D)
	_rect(fl, 0, 1, 16, 1, Color8(204, 150, 98))
	var rug := _cell("innen/rug")
	_fill(rug, Color8(160, 50, 60))
	_rect(rug, 0, 0, 16, 2, Color8(220, 180, 80))
	_rect(rug, 0, 14, 16, 2, Color8(220, 180, 80))
	for x in range(1, 16, 4):
		_px(rug, x, 7, Color8(220, 180, 80))
		_px(rug, x + 1, 8, Color8(220, 180, 80))
	var wf := _cell("innen/wall_face")
	_fill(wf, IN_WALL)
	_rect(wf, 0, 0, 16, 1, Color8(200, 176, 136))
	_rect(wf, 0, 11, 16, 5, WOOD_M)
	_rect(wf, 0, 11, 16, 1, WOOD_L)
	_rect(wf, 0, 15, 16, 1, WOOD_D)
	for x in range(0, 16, 8):
		_rect(wf, x, 1, 1, 10, Color8(212, 190, 150))
	var wt := _cell("innen/wall_top")
	_fill(wt, Color8(70, 50, 40))
	_rect(wt, 0, 0, 16, 1, Color8(90, 66, 52))
	var ta := _cell("innen/table")
	_rect(ta, 1, 3, 14, 9, WOOD_L)
	_rect(ta, 1, 3, 14, 2, Color8(220, 170, 110))
	_rect(ta, 1, 10, 14, 2, WOOD_D)
	_rect(ta, 2, 12, 2, 4, WOOD_D)
	_rect(ta, 12, 12, 2, 4, WOOD_D)
	_disc(ta, 6, 6, 2, 1.5, Color8(240, 240, 230))
	_rect(ta, 10, 5, 2, 3, Color8(120, 180, 220))
	_outline(ta, 16, 16)
	var be := _cell("innen/bed")
	_rect(be, 1, 0, 14, 16, WOOD_D)
	_rect(be, 2, 1, 12, 4, Color8(240, 240, 236))
	_rect(be, 2, 5, 12, 11, Color8(70, 110, 180))
	_rect(be, 2, 5, 12, 2, Color8(110, 150, 210))
	_outline(be, 16, 16)
	var bl := _cell("innen/bed_low")
	_rect(bl, 1, 0, 14, 15, WOOD_D)
	_rect(bl, 2, 0, 12, 13, Color8(70, 110, 180))
	_rect(bl, 2, 6, 12, 1, Color8(56, 92, 160))
	_rect(bl, 1, 14, 14, 2, Color8(84, 52, 30))
	_outline(bl, 16, 16)
	var sh := _cell("innen/shelf")
	_rect(sh, 0, 0, 16, 16, WOOD_D)
	_rect(sh, 1, 1, 14, 14, Color8(90, 58, 34))
	var bc := [Color8(180, 60, 60), Color8(60, 120, 180), Color8(220, 180, 70), Color8(90, 160, 90), Color8(150, 90, 170)]
	for row in 3:
		_rect(sh, 1, 5 + row * 5, 14, 1, WOOD_L)
		for i in 6:
			var c: Color = bc[(i + row * 2) % bc.size()]
			_rect(sh, 2 + i * 2, 1 + row * 5, 2, 4, c)
			_px(sh, 2 + i * 2, 1 + row * 5, _shade(c, 1.3))
	var co := _cell("innen/counter")
	_rect(co, 0, 4, 16, 12, WOOD_M)
	_rect(co, 0, 4, 16, 3, Color8(214, 160, 100))
	_rect(co, 0, 7, 16, 1, WOOD_D)
	_rect(co, 0, 15, 16, 1, WOOD_D)
	_rect(co, 7, 8, 2, 7, WOOD_D)
	var fp := _cell("innen/fire")
	_rect(fp, 1, 2, 14, 14, Color8(120, 110, 104))
	_rect(fp, 1, 2, 14, 2, Color8(160, 150, 140))
	_rect(fp, 3, 6, 10, 10, Color8(30, 20, 18))
	_outline(fp, 16, 16)
	var an := _cell("innen/anvil")
	_rect(an, 2, 5, 12, 4, Color8(90, 92, 104))
	_rect(an, 2, 5, 12, 1, Color8(150, 152, 164))
	_rect(an, 0, 5, 3, 2, Color8(90, 92, 104))
	_rect(an, 5, 9, 6, 3, Color8(70, 72, 84))
	_rect(an, 3, 12, 10, 3, Color8(80, 60, 44))
	_outline(an, 16, 16)


# =================================================================== Gemeinsame Dinge =========

static func _shared_objects() -> void:
	for open: bool in [false, true]:
		var c := _cell("obj/chest_open" if open else "obj/chest")
		_rect(c, 1, 5, 14, 10, WOOD_M)
		_rect(c, 1, 13, 14, 2, WOOD_D)
		if open:
			_rect(c, 1, 2, 14, 4, Color8(40, 26, 18))
			_rect(c, 1, 1, 14, 2, WOOD_L)
		else:
			_rect(c, 1, 3, 14, 4, WOOD_L)
			_rect(c, 1, 3, 14, 1, Color8(222, 170, 110))
		_rect(c, 1, 7, 14, 1, GOLD_D)
		_rect(c, 0, 3, 2, 12, GOLD)
		_rect(c, 14, 3, 2, 12, GOLD)
		if not open:
			_rect(c, 7, 6, 2, 3, GOLD)
			_px(c, 7, 8, Color8(40, 30, 20))
		_outline(c, 16, 16)
	var pot := _cell("obj/pot")
	_disc(pot, 8, 10, 6.0, 5.4, Color8(176, 104, 64))
	_disc(pot, 7, 9, 4.0, 3.6, Color8(206, 134, 86))
	_rect(pot, 5, 3, 6, 2, Color8(150, 86, 52))
	_rect(pot, 4, 2, 8, 1, Color8(206, 134, 86))
	_rect(pot, 4, 11, 8, 1, Color8(130, 74, 44))
	_outline(pot, 16, 16)
	for f in 2:
		var t := _cell("obj/torch_%d" % f)
		_rect(t, 4, 9, 8, 6, Color8(90, 84, 80))
		_rect(t, 4, 9, 8, 1, Color8(140, 132, 124))
		_rect(t, 6, 14, 4, 2, Color8(70, 64, 60))
		_disc(t, 8, 6.5 - f * 0.5, 3.4, 4.2, Color8(240, 120, 40))
		_disc(t, 8, 7.5 - f * 0.5, 2.0, 2.6, Color8(255, 210, 90))
		_px(t, 7 + f, 3, Color8(255, 240, 180))
		_outline(t, 16, 16)
	var miss := _cell("fx/missing")
	_fill(miss, Color8(255, 0, 255))


# =================================================================== Spieler ==================

const P_PAL := {
	"k": Color8(24, 20, 32), "H": Color8(96, 120, 168), "h": Color8(62, 80, 124), "j": Color8(40, 52, 88),
	"f": Color8(244, 200, 156), "F": Color8(204, 146, 104), "e": Color8(30, 24, 40), "r": Color8(84, 108, 150),
	"R": Color8(54, 72, 110), "b": Color8(124, 80, 46), "g": Color8(248, 204, 72), "c": Color8(120, 230, 210),
	"w": Color8(92, 60, 40), "W": Color8(60, 40, 28), "s": Color8(200, 200, 210), "x": Color8(150, 220, 255),
}

const P_DOWN := [
	"......kkkk......",
	"....kkHHHHkk....",
	"...kHHHHHHHHk...",
	"..kHHhHHHHhHHk..",
	"..khhjjjjjjhhk..",
	"..khjffffffjhk..",
	"..kjfeffffefjk..",
	"..kjFffffffFjk..",
	"...kkFffffFkk...",
	"..krRkkFFkkRrk..",
	".krrrRkcckRrrrk.",
	".kfkrrrkkrrrkfk.",
	"..kkbbbgbbbbkk..",
	"...krrrrrrrrk...",
	"...kRrrkkrrRk...",
	"...kwwk..kwwk...",
]
const P_UP := [
	"......kkkk......",
	"....kkHHHHkk....",
	"...kHHHHHHHHk...",
	"..kHHHHHHHHHHk..",
	"..kHHHhhhhHHHk..",
	"..khHhhhhhhHhk..",
	"..khhhhhhhhhhk..",
	"..kjhhhhhhhhjk..",
	"...kjhhhhhhjk...",
	"..krkjhhhhjkrk..",
	".krrrkjhhjkrrrk.",
	".kfkrrrrrrrrkfk.",
	"..kkbbbbbbbbkk..",
	"...krrrrrrrrk...",
	"...kRrrkkrrRk...",
	"...kwwk..kwwk...",
]
const P_SIDE := [
	".....kkkk.......",
	"...kkHHHHkk.....",
	"..kHHHHHHHHk....",
	".kHHHHhHHHHHk...",
	".khHHhjjjjjhk...",
	".khHhjffffffk...",
	".khhjfffffefk...",
	".kjhjfffffFFk...",
	"..kjjkFffFkk....",
	"..kjRrkkkk......",
	".kjRrrrrrk......",
	".kjRrrrfkk......",
	"..kbbbbgbk......",
	"..krrrrrrk......",
	"..kRrrkRrk......",
	"..kwwk.kwwk.....",
]


static func _legs(rows: Array, frame: int, side: bool) -> Array:
	var out := rows.duplicate()
	if side:
		if frame == 1:
			out[14] = "..kRrrrRk......."
			out[15] = "..kwwkwwk......."
		elif frame == 2:
			out[14] = ".kRrrk.kRk......"
			out[15] = "kwwk...kwwk....."
		return out
	if frame == 1:
		out[14] = "...kRrrkkrrk...."
		out[15] = "...kwwk..kk....."
	elif frame == 2:
		out[14] = "....krrkkrrRk..."
		out[15] = ".....kk..kwwk..."
	return out


static func _player_sprites() -> void:
	for f in 3:
		_sprite("spr/p_down_%d" % f, _legs(P_DOWN, f, false), P_PAL)
		_sprite("spr/p_up_%d" % f, _legs(P_UP, f, false), P_PAL)
		_sprite("spr/p_right_%d" % f, _legs(P_SIDE, f, true), P_PAL)
		_sprite("spr/p_left_%d" % f, _legs(P_SIDE, f, true), P_PAL, true)
	# Zaubern / Gegenstand hochhalten: Arme oben
	var cast := P_DOWN.duplicate()
	cast[9] = ".kfkRkkFFkkRkfk."
	cast[10] = ".kfrrRkcckRrrfk."
	cast[11] = "..krrrrkkrrrrk.."
	_sprite("spr/p_cast", cast, P_PAL)
	var hold := P_DOWN.duplicate()
	hold[0] = ".kk...kkkk...kk."
	hold[1] = ".kfkkkHHHHkkkfk."
	hold[2] = ".kfkHHHHHHHHkfk."
	hold[3] = "..kHHhHHHHhHHk.."
	hold[9] = "..krRkkFFkkRrk.."
	hold[10] = "..krrRkcckRrrk.."
	hold[11] = "..kkrrrkkrrrkk.."
	_sprite("spr/p_hold", hold, P_PAL)
	# Schwert: Klinge in 8 Richtungen (24 × 24, Griff in der Mitte)
	for i in 8:
		var o := _cell("spr/sword_%d" % i, 24, 24)
		var a := i * TAU / 8.0
		var d := Vector2.from_angle(a)
		var n := Vector2(-d.y, d.x)
		for s in range(-2, 14):
			var p := Vector2(12, 12) + d * s
			var col := Color8(220, 230, 240) if s > 2 else (GOLD if s >= 0 else Color8(120, 80, 50))
			if s == 1 or s == 2:
				for k in range(-3, 4):
					var q := p + n * k
					_px(o, roundi(q.x), roundi(q.y), GOLD if absi(k) < 3 else GOLD_D, 24, 24)
			else:
				_px(o, roundi(p.x), roundi(p.y), col, 24, 24)
				if s > 2:
					var q2 := p + n * 0.8
					_px(o, roundi(q2.x), roundi(q2.y), Color8(150, 170, 200) if s < 13 else col, 24, 24)
		_outline(o, 24, 24)
	# Bogen (für die Schussbewegung)
	var bw := _cell("spr/bow")
	for y in 14:
		var x := 3 + roundi(3.0 * sin(y / 13.0 * PI))
		_px(bw, x, y + 1, WOOD_L)
		_px(bw, x + 1, y + 1, WOOD_D)
	_rect(bw, 3, 1, 1, 14, Color8(230, 230, 230))
	_outline(bw, 16, 16)


# =================================================================== Figuren ==================

## Dorfbewohner: Grundkörper mit eigenen Farben und Kopf
static func _villager(name: String, hair: Color, skin: Color, cloth: Color, cloth_d: Color, top: Array,
		extra: Dictionary = {}) -> void:
	var rows := [
		"......kkkk......",
		"....kkHHHHkk....",
		"...kHHHHHHHHk...",
		"...kHHHHHHHHk...",
		"..kHHffffffHHk..",
		"..kHfeffffefHk..",
		"..kHffffffffHk..",
		"...kkffFFffkk...",
		"..kccckkkkccck..",
		".kccCccccccCcck.",
		".kfkcccccccckfk.",
		"..kkcCccccCckk..",
		"..kccccccccccK..",
		"..kCccccccccCk..",
		"...kCCkkkkCCk...",
		"....kk....kk....",
	]
	for i in top.size():
		rows[i] = top[i]
	var pal := {"k": OUT, "K": OUT, "H": hair, "f": skin, "F": _shade(skin, 0.8), "e": Color8(30, 24, 40),
		"c": cloth, "C": cloth_d}
	for k in extra:
		pal[k] = extra[k]
	_sprite("spr/" + name, rows, pal)


static func _npc_sprites() -> void:
	var skin := Color8(244, 200, 156)
	_villager("mira", Color8(232, 232, 240), skin, Color8(140, 90, 170), Color8(96, 58, 124), [])
	_villager("gerold", Color8(150, 90, 50), Color8(230, 170, 120), Color8(110, 80, 60), Color8(70, 50, 40), [
		"................",
		"......kkkk......",
		"....kkffffkk....",
		"...kffffffffk...",
		"..kffffffffffk..",
		"..kffeffffeffk..",
		"..kHffffffffHk..",
		"...kHHHHHHHHk...",
		"..kccckHHkccck..",
	])
	_villager("tilda", Color8(220, 120, 60), skin, Color8(70, 150, 90), Color8(44, 104, 60), [
		"......kkkk......",
		"....kkbbbbkk....",
		"...kbbbbbbbbk...",
		"...kHbbbbbbHk...",
	], {"b": Color8(240, 220, 120)})
	_villager("pip", Color8(110, 70, 40), skin, Color8(70, 120, 200), Color8(44, 80, 150), [
		"................",
		"......kkkk......",
		"....kkRRRRkk....",
		"...kRRRRRRRRk...",
		"..kkkkkkkkRRRk..",
	], {"R": Color8(220, 60, 50)})
	_villager("hedda", Color8(200, 200, 210), skin, Color8(170, 110, 90), Color8(120, 70, 60), [], {})
	_villager("ole", Color8(150, 120, 80), Color8(230, 170, 120), Color8(70, 100, 140), Color8(44, 70, 104), [
		"................",
		"....kkkkkkkk....",
		"..kkYYYYYYYYkk..",
		".kYYYYYYYYYYYYk.",
		"..kkkkkkkkkkkk..",
	], {"Y": Color8(240, 200, 60)})
	_villager("bruno", Color8(90, 60, 40), skin, Color8(150, 60, 50), Color8(100, 36, 32), [
		"......kkkk......",
		"....kkSSSSkk....",
		"...kSSSSSSSSk...",
		"...kSSSSSSSSk...",
		"..kSSffffffSSk..",
	], {"S": Color8(176, 180, 196)})
	# Athena als Hologramm-Eule (32 × 32)
	var o := _cell("spr/athena", 32, 32)
	var c1 := Color(0.45, 0.9, 1.0, 0.85)
	var c2 := Color(0.75, 1.0, 1.0, 0.95)
	var c3 := Color(0.2, 0.55, 0.85, 0.8)
	_disc(o, 16, 19, 11, 12, c3, 32, 32)
	_disc(o, 16, 18, 9.5, 10.5, c1, 32, 32)
	_disc(o, 16, 23, 6, 6, c2, 32, 32)
	for i in 4:
		_rect(o, 12, 20 + i * 2, 8, 1, c3, 32, 32)
	_disc(o, 11, 13, 4.2, 4.2, Color(1, 1, 1, 0.95), 32, 32)
	_disc(o, 21, 13, 4.2, 4.2, Color(1, 1, 1, 0.95), 32, 32)
	_disc(o, 11, 13, 2.2, 2.2, Color(0.1, 0.3, 0.6, 1), 32, 32)
	_disc(o, 21, 13, 2.2, 2.2, Color(0.1, 0.3, 0.6, 1), 32, 32)
	_rect(o, 15, 15, 2, 3, Color(1.0, 0.85, 0.4, 1), 32, 32)
	_rect(o, 7, 4, 3, 5, c1, 32, 32)
	_rect(o, 22, 4, 3, 5, c1, 32, 32)
	_disc(o, 5, 22, 3, 7, c3, 32, 32)
	_disc(o, 27, 22, 3, 7, c3, 32, 32)
	for y in range(0, 32, 3):
		for x in 32:
			var p := img.get_pixel(o.x + x, o.y + y)
			if p.a > 0.0:
				img.set_pixel(o.x + x, o.y + y, Color(p.r, p.g, p.b, p.a * 0.6))


# =================================================================== Gegner ===================

static func _enemy_sprites() -> void:
	# Moosschleim (2 Bilder)
	for f in 2:
		var o := _cell("spr/schleim_%d" % f)
		var h := 6.0 if f == 0 else 5.0
		var w := 6.5 if f == 0 else 7.4
		_disc(o, 8, 15 - h, w, h, Color8(70, 160, 70))
		_disc(o, 7, 13.5 - h, w * 0.6, h * 0.55, Color8(120, 210, 100))
		_disc(o, 5.5, 11.5 - h * 0.6, 1.4, 1.0, Color8(230, 255, 220))
		_rect(o, 5, int(15 - h) + 1, 2, 2, OUT)
		_rect(o, 9, int(15 - h) + 1, 2, 2, OUT)
		_px(o, 3, 14, Color8(60, 140, 60))
		_px(o, 12, 14, Color8(60, 140, 60))
		_outline(o, 16, 16, Color8(24, 60, 30))
	# Dornkäfer (von oben, Kopf nach unten; 2 Bilder, gedreht für die Richtungen)
	for f in 2:
		var o := _cell("spr/kaefer_s_%d" % f)
		for i in 3:
			var y := 5 + i * 3
			var dx := 1 if (i + f) % 2 == 0 else 0
			_rect(o, 1 + dx, y, 3, 1, OUT)
			_rect(o, 12 - dx, y, 3, 1, OUT)
		_disc(o, 8, 7.5, 5.4, 6.4, Color8(150, 50, 40))
		_disc(o, 7, 6, 3.4, 4.0, Color8(200, 80, 60))
		_rect(o, 8, 2, 1, 11, Color8(90, 24, 24))
		_disc(o, 8, 13, 3.0, 2.2, Color8(40, 30, 40))
		_px(o, 6, 13, Color8(250, 230, 120))
		_px(o, 10, 13, Color8(250, 230, 120))
		_px(o, 5, 3, Color8(250, 250, 250))
		_rect(o, 7, 15, 1, 1, OUT)
		_rect(o, 9, 15, 1, 1, OUT)
		_outline(o, 16, 16)
	for f in 2:
		_copy("spr/kaefer_s_%d" % f, "spr/kaefer_w_%d" % f, false, 1)
		_copy("spr/kaefer_s_%d" % f, "spr/kaefer_n_%d" % f, false, 2)
		_copy("spr/kaefer_s_%d" % f, "spr/kaefer_e_%d" % f, false, 3)
	# Wurzelspross
	for f in 2:
		var o := _cell("spr/spross_%d" % f)
		for i in 5:
			var a := i * TAU / 5.0 + 0.3
			_disc(o, 8 + cos(a) * 5.0, 10 + sin(a) * 3.0, 3.0, 2.0, Color8(60, 140, 60))
		_disc(o, 8, 8, 5.0, 5.0, Color8(200, 70, 110))
		_disc(o, 7, 7, 3.0, 2.6, Color8(240, 120, 150))
		if f == 1:
			_disc(o, 8, 9, 2.4, 2.0, Color8(60, 10, 30))
			_px(o, 7, 8, Color8(250, 250, 250))
			_px(o, 9, 8, Color8(250, 250, 250))
		else:
			_rect(o, 6, 9, 5, 1, Color8(60, 10, 30))
		_px(o, 6, 6, OUT)
		_px(o, 10, 6, OUT)
		_outline(o, 16, 16, Color8(30, 50, 30))
	# Höhlenflatterer
	for f in 2:
		var o := _cell("spr/flatterer_%d" % f)
		_disc(o, 8, 8, 3.0, 3.0, Color8(80, 60, 100))
		var wy := 4 if f == 0 else 10
		for i in 6:
			_px(o, 4 - i / 2, 7 + (wy - 7) * i / 6, Color8(110, 80, 140))
			_px(o, 11 + i / 2, 7 + (wy - 7) * i / 6, Color8(110, 80, 140))
			_rect(o, 5 - i / 2, 7 + (wy - 7) * i / 6, 2, 2, Color8(90, 66, 120))
			_rect(o, 9 + i / 2, 7 + (wy - 7) * i / 6, 2, 2, Color8(90, 66, 120))
		_px(o, 7, 7, Color8(255, 220, 80))
		_px(o, 9, 7, Color8(255, 220, 80))
		_px(o, 6, 4, Color8(80, 60, 100))
		_px(o, 10, 4, Color8(80, 60, 100))
		_outline(o, 16, 16)
	# Rostdrohne
	for f in 2:
		var o := _cell("spr/drohne_%d" % f)
		_rect(o, 1 if f == 0 else 3, 2, 14 if f == 0 else 10, 1, Color(0.8, 0.8, 0.9, 0.8))
		_rect(o, 7, 2, 2, 3, Color8(90, 90, 100))
		_disc(o, 8, 9, 5.4, 4.8, Color8(150, 110, 80))
		_disc(o, 7, 8, 3.6, 3.0, Color8(190, 150, 110))
		_rect(o, 3, 9, 10, 1, Color8(110, 70, 50))
		_disc(o, 8, 10, 2.0, 2.0, Color8(40, 20, 24))
		_disc(o, 8, 10, 1.2, 1.2, RED)
		_rect(o, 4, 13, 2, 2, Color8(90, 70, 60))
		_rect(o, 10, 13, 2, 2, Color8(90, 70, 60))
		_outline(o, 16, 16)
	# Rostwächter (vorne, hinten, seitlich; 2 Schrittbilder)
	for f in 2:
		_guard("s", f)
		_guard("n", f)
		_guard("e", f)
		_copy("spr/waechter_e_%d" % f, "spr/waechter_w_%d" % f, true)
	# Schildknoten
	for f in 2:
		var o := _cell("spr/orb_%d" % f)
		_disc(o, 8, 8, 6.0, 6.0, Color8(120, 30, 40))
		_disc(o, 8, 8, 4.4, 4.4, Color8(230, 70, 60) if f == 0 else Color8(255, 120, 90))
		_disc(o, 7, 7, 1.6, 1.6, Color8(255, 220, 200))
		_rect(o, 1, 8, 2, 1, Color8(200, 200, 220))
		_rect(o, 13, 8, 2, 1, Color8(200, 200, 220))
		_rect(o, 8, 1, 1, 2, Color8(200, 200, 220))
		_rect(o, 8, 13, 1, 2, Color8(200, 200, 220))
		_outline(o, 16, 16)


static func _guard(d: String, f: int) -> void:
	var o := _cell("spr/waechter_%s_%d" % [d, f])
	var rust := Color8(150, 96, 66)
	var rust_l := Color8(196, 134, 92)
	var steel := Color8(140, 146, 160)
	var steel_l := Color8(196, 202, 216)
	# Beine
	var lo := 1 if f == 1 else 0
	_rect(o, 5, 12 + lo, 2, 3 - lo, Color8(80, 80, 90))
	_rect(o, 9, 12 + (1 - lo), 2, 3 - (1 - lo), Color8(80, 80, 90))
	# Körper und Kopf
	_rect(o, 4, 6, 8, 7, rust)
	_rect(o, 4, 6, 8, 2, rust_l)
	_rect(o, 5, 1, 6, 5, steel)
	_rect(o, 5, 1, 6, 1, steel_l)
	if d == "s":
		_rect(o, 6, 3, 4, 1, RED)
		# Schild vorn
		_rect(o, 3, 7, 10, 7, steel)
		_rect(o, 3, 7, 10, 1, steel_l)
		_rect(o, 7, 8, 2, 5, GOLD_D)
		_rect(o, 5, 10, 6, 1, GOLD_D)
	elif d == "n":
		_rect(o, 5, 2, 6, 3, Color8(110, 114, 128))
		_rect(o, 13, 6, 2, 7, steel)
		_rect(o, 1, 4, 1, 10, Color8(200, 200, 210))
	else:
		_rect(o, 8, 3, 3, 1, RED)
		_rect(o, 10, 5, 4, 9, steel)
		_rect(o, 10, 5, 4, 1, steel_l)
		_rect(o, 11, 7, 1, 5, GOLD_D)
	_outline(o, 16, 16)


# =================================================================== Bosse ====================

static func _boss_sprites() -> void:
	# Mooskoloss 48 × 48 (Bilder: normal, Auge offen, betäubt)
	for v: String in ["", "_auge", "_betaeubt"]:
		var o := _cell("spr/koloss" + v, 48, 48)
		var body := Color8(110, 104, 90)
		var body_l := Color8(150, 144, 124)
		var body_d := Color8(70, 66, 58)
		var dy := 6 if v == "_betaeubt" else 0
		# Beine
		_disc(o, 15, 42, 7, 5, body_d, 48, 48)
		_disc(o, 33, 42, 7, 5, body_d, 48, 48)
		# Rumpf
		_disc(o, 24, 26 + dy, 18, 15, body, 48, 48)
		_disc(o, 21, 22 + dy, 13, 10, body_l, 48, 48)
		# Arme
		_disc(o, 6, 28 + dy * 1.5, 6, 9, body_d, 48, 48)
		_disc(o, 42, 28 + dy * 1.5, 6, 9, body_d, 48, 48)
		_disc(o, 6, 26 + dy * 1.5, 4, 6, body, 48, 48)
		_disc(o, 42, 26 + dy * 1.5, 4, 6, body, 48, 48)
		# Kopf
		_disc(o, 24, 10 + dy, 9, 7, body, 48, 48)
		_disc(o, 22, 8 + dy, 6, 4, body_l, 48, 48)
		_rect(o, 18, 10 + dy, 4, 2, Color8(255, 200, 80) if v != "_betaeubt" else Color8(90, 80, 60), 48, 48)
		_rect(o, 26, 10 + dy, 4, 2, Color8(255, 200, 80) if v != "_betaeubt" else Color8(90, 80, 60), 48, 48)
		# Moos
		_rng.seed = 7000
		for i in 22:
			var x := _rng.randi_range(8, 40)
			var y := _rng.randi_range(4, 30)
			if img.get_pixel(o.x + x, o.y + y + dy).a > 0:
				_disc(o, x + 0.5, y + 0.5 + dy, 2.2, 1.6, MOSS if i % 3 else Color8(130, 196, 90), 48, 48)
		# Kristallauge in der Brust
		if v == "_auge":
			_disc(o, 24, 26 + dy, 6, 5, Color8(40, 30, 30), 48, 48)
			_disc(o, 24, 26 + dy, 4.4, 3.8, Color8(80, 230, 255), 48, 48)
			_disc(o, 23, 25 + dy, 1.6, 1.4, Color8(255, 255, 255), 48, 48)
		else:
			_disc(o, 24, 26 + dy, 5, 4, Color8(60, 56, 50), 48, 48)
			_line(o, Vector2i(20, 26 + dy), Vector2i(28, 26 + dy), Color8(30, 26, 22), 48, 48)
		_outline(o, 48, 48)
	# ARES 64 × 48 (Bilder: geschlossen, Auge offen, am Boden)
	for v: String in ["", "_auge", "_boden"]:
		var o := _cell("spr/ares" + v, 64, 48)
		var m := Color8(70, 74, 92)
		var ml := Color8(130, 136, 160)
		var md := Color8(40, 42, 56)
		# Kabel
		for i in 4:
			var x0 := 8 + i * 16
			for y in range(28, 47):
				var x := x0 + roundi(sin(y * 0.4 + i) * 3.0)
				_px(o, x, y, Color8(60, 30, 40), 64, 48)
				_px(o, x + 1, y, Color8(100, 40, 50), 64, 48)
		# Panzerplatten
		_disc(o, 32, 22, 26, 18, md, 64, 48)
		_disc(o, 32, 21, 23, 15, m, 64, 48)
		_disc(o, 28, 16, 14, 7, ml, 64, 48)
		for x in [12, 22, 42, 52]:
			_rect(o, x, 8, 1, 26, md, 64, 48)
		_rect(o, 8, 30, 48, 2, md, 64, 48)
		# Auge
		var eye_open := v == "_auge"
		_disc(o, 32, 22, 9, 8, Color8(20, 16, 24), 64, 48)
		if eye_open:
			_disc(o, 32, 22, 7.4, 6.4, Color8(255, 80, 60), 64, 48)
			_disc(o, 32, 22, 3.4, 3.4, Color8(255, 230, 200), 64, 48)
			_disc(o, 32, 22, 1.6, 1.6, Color8(40, 0, 0), 64, 48)
		elif v == "_boden":
			_disc(o, 32, 22, 7, 6, Color8(90, 30, 30), 64, 48)
			_line(o, Vector2i(25, 22), Vector2i(39, 22), Color8(40, 10, 10), 64, 48)
		else:
			_rect(o, 24, 21, 17, 2, Color8(200, 40, 40), 64, 48)
			_rect(o, 26, 19, 13, 2, md, 64, 48)
			_rect(o, 26, 24, 13, 2, md, 64, 48)
		for x in [16, 48]:
			_disc(o, x, 20, 2.0, 2.0, RED if v != "_boden" else Color8(90, 40, 40), 64, 48)
		_outline(o, 64, 48)


# =================================================================== Gegenstände ==============

static func _items() -> void:
	# Herzen für die Anzeige (8 × 8): 0–4 Viertel
	var heart := [
		".kk.kk..",
		"kRRkRRk.",
		"kRWRRRk.",
		"kRRRRRk.",
		".kRRRk..",
		"..kRk...",
		"...k....",
		"........",
	]
	for q in 5:
		var rows := []
		for y in 8:
			var line := ""
			for x in 8:
				var ch: String = heart[y][x]
				if ch == "R" or ch == "W":
					var filled := false
					if q >= 4:
						filled = true
					elif q == 3:
						filled = not (x >= 4 and y >= 4)
					elif q == 2:
						filled = x < 4
					elif q == 1:
						filled = x < 4 and y < 4
					ch = ch if filled else "E"
				line += ch
			rows.append(line)
		_sprite("hud/heart_%d" % q, rows, {"k": OUT, "R": Color8(232, 48, 56), "W": Color8(255, 190, 190),
			"E": Color8(70, 50, 60)})
	# Aufsammelbares
	_sprite("item/herz", [
		"..........",
		".kk..kk...",
		"kRRkkRRk..",
		"kRWRRRRk..",
		"kRRRRRRk..",
		".kRRRRk...",
		"..kRRk....",
		"...kk.....",
	], {"k": OUT, "R": Color8(232, 48, 56), "W": Color8(255, 200, 200)})
	_sprite("item/kristall", [
		"...kk...",
		"..kCCk..",
		".kCWCCk.",
		"kCWCCCck",
		"kCCCCCck",
		".kCCCck.",
		"..kCck..",
		"...kk...",
	], {"k": OUT, "C": Color8(80, 160, 250), "c": Color8(40, 100, 200), "W": Color8(220, 240, 255)})
	_sprite("item/kiesel", [
		"........",
		"..kkkk..",
		".kGGGgk.",
		"kGWGGGgk",
		"kGGGGggk",
		".kGggggk",
		"..kkkkk.",
		"........",
	], {"k": OUT, "G": Color8(150, 180, 210), "g": Color8(100, 126, 160), "W": Color8(240, 250, 255)})
	_sprite("item/kiesel5", [
		"........",
		"..kkkk..",
		".kGGGgk.",
		"kGWGGGgk",
		"kGGGGggk",
		".kGggggk",
		"..kkkkk.",
		"........",
	], {"k": OUT, "G": GOLD, "g": GOLD_D, "W": Color8(255, 250, 220)})
	_sprite("item/pfeile_klein", [
		"......kk",
		".....kWk",
		"....kWk.",
		"k..kbk..",
		".kkbk...",
		".kbk....",
		"kbkk....",
		"kk..k...",
	], {"k": OUT, "W": Color8(230, 230, 240), "b": WOOD_L})
	# Große Gegenstände (16 × 16)
	_item_sword()
	_item_bow()
	_item_simple()


static func _item_sword() -> void:
	var o := _cell("item/schwert")
	for i in 11:
		_px(o, 3 + i, 12 - i, Color8(220, 230, 240))
		_px(o, 4 + i, 12 - i, Color8(150, 170, 200))
	_line(o, Vector2i(1, 11), Vector2i(5, 15), GOLD)
	_line(o, Vector2i(2, 11), Vector2i(5, 14), GOLD_D)
	_rect(o, 1, 13, 2, 2, Color8(120, 80, 50))
	_px(o, 0, 15, GOLD)
	_outline(o, 16, 16)


static func _item_bow() -> void:
	var o := _cell("item/bogen")
	for i in 14:
		var t := i / 13.0
		var x := 2 + roundi(t * 12)
		var y := 14 - roundi(t * 12)
		var bend := roundi(sin(t * PI) * 3.0)
		_px(o, x - bend, y - bend, WOOD_L)
		_px(o, x - bend + 1, y - bend, WOOD_D)
	_line(o, Vector2i(2, 14), Vector2i(14, 2), Color8(240, 240, 240))
	_outline(o, 16, 16)
	var pf := _cell("item/pfeile")
	for k in 3:
		_line(pf, Vector2i(2 + k * 2, 14), Vector2i(10 + k * 2, 2), WOOD_L)
		_px(pf, 10 + k * 2, 2, Color8(230, 230, 240))
		_px(pf, 11 + k * 2, 1, Color8(230, 230, 240))
		_px(pf, 2 + k * 2, 14, Color8(240, 240, 240))
	_outline(pf, 16, 16)


static func _item_simple() -> void:
	var st := _cell("item/steingeschoss")
	_disc(st, 8, 8, 5, 5, ROCK_M)
	_disc(st, 7, 7, 3.4, 3.2, ROCK_L)
	_px(st, 6, 5, Color8(230, 220, 200))
	for i in 3:
		_px(st, 1 + i, 12 + i % 2, Color8(200, 200, 210))
		_px(st, 12 + i % 2, 1 + i, Color8(200, 200, 210))
	_outline(st, 16, 16)
	var bl := _cell("item/steinblock")
	_block_art(bl)
	var sk := _cell("item/steinhaut")
	_disc(sk, 8, 8, 6.4, 7.0, Color8(130, 130, 140))
	_disc(sk, 8, 8, 4.6, 5.2, Color8(180, 180, 190))
	_line(sk, Vector2i(5, 5), Vector2i(8, 9), Color8(100, 100, 110))
	_line(sk, Vector2i(8, 9), Vector2i(11, 7), Color8(100, 100, 110))
	_disc(sk, 8, 8, 1.6, 1.6, Color8(120, 220, 255))
	_outline(sk, 16, 16)
	var qu := _cell("item/beben")
	_rect(qu, 1, 10, 14, 5, ROCK_M)
	_rect(qu, 1, 10, 14, 1, ROCK_L)
	_line(qu, Vector2i(3, 10), Vector2i(7, 14), Color8(40, 30, 30))
	_line(qu, Vector2i(7, 14), Vector2i(10, 11), Color8(40, 30, 30))
	_line(qu, Vector2i(10, 11), Vector2i(13, 14), Color8(40, 30, 30))
	for x in [3, 8, 13]:
		_rect(qu, x, 3, 1, 4, Color8(250, 220, 120))
	_px(qu, 5, 6, Color8(250, 220, 120))
	_px(qu, 11, 6, Color8(250, 220, 120))
	_outline(qu, 16, 16)
	var ke := _cell("item/kern")
	_disc(ke, 8, 8, 6.5, 6.5, Color8(30, 90, 140))
	_disc(ke, 8, 8, 5.0, 5.0, CYAN)
	_disc(ke, 7, 7, 2.6, 2.6, Color8(200, 250, 255))
	_px(ke, 6, 5, Color8(255, 255, 255))
	_outline(ke, 16, 16)
	var hc := _cell("item/herzcontainer")
	_disc(hc, 5, 6, 4.2, 4.2, Color8(232, 48, 56))
	_disc(hc, 11, 6, 4.2, 4.2, Color8(232, 48, 56))
	for y in 8:
		_rect(hc, 1 + y, 7 + y, 14 - y * 2, 1, Color8(232, 48, 56))
	_disc(hc, 5, 5, 1.6, 1.4, Color8(255, 210, 210))
	_outline(hc, 16, 16, Color8(250, 220, 120))
	var hp := _cell("item/herzteil")
	_disc(hp, 5, 6, 4.2, 4.2, Color8(232, 48, 56))
	for y in 8:
		_rect(hp, 1 + y, 7 + y, 7 - y, 1, Color8(232, 48, 56))
	_disc(hp, 11, 6, 4.2, 4.2, Color8(80, 60, 70))
	for y in 8:
		_rect(hp, 8, 7 + y, maxi(0, 7 - y), 1, Color8(80, 60, 70))
	_outline(hp, 16, 16)
	var tr := _cell("item/trank")
	_rect(tr, 6, 1, 4, 3, Color8(160, 110, 70))
	_rect(tr, 7, 4, 2, 2, Color8(200, 220, 240))
	_disc(tr, 8, 10.5, 5, 5, Color8(200, 220, 240))
	_disc(tr, 8, 11.5, 4, 3.5, Color8(230, 60, 90))
	_px(tr, 6, 9, Color8(255, 255, 255))
	_outline(tr, 16, 16)
	var k := _cell("item/schluessel")
	_disc(k, 5, 5, 3.5, 3.5, GOLD)
	_disc(k, 5, 5, 1.5, 1.5, Color(0, 0, 0, 0))
	img.set_pixel(k.x + 5, k.y + 5, Color(0, 0, 0, 0))
	img.set_pixel(k.x + 4, k.y + 5, Color(0, 0, 0, 0))
	_line(k, Vector2i(7, 7), Vector2i(13, 13), GOLD)
	_line(k, Vector2i(8, 7), Vector2i(14, 13), GOLD_D)
	_rect(k, 10, 12, 2, 2, GOLD)
	_rect(k, 12, 10, 2, 2, GOLD)
	_outline(k, 16, 16)
	var bk := _cell("item/grosser_schluessel")
	_disc(bk, 5, 5, 4.6, 4.6, GOLD)
	_disc(bk, 5, 5, 2.0, 2.0, Color8(200, 40, 50))
	_line(bk, Vector2i(8, 8), Vector2i(14, 14), GOLD)
	_line(bk, Vector2i(9, 8), Vector2i(15, 14), GOLD_D)
	_line(bk, Vector2i(7, 9), Vector2i(13, 15), GOLD_D)
	_rect(bk, 11, 13, 2, 3, GOLD)
	_rect(bk, 13, 11, 3, 2, GOLD)
	_outline(bk, 16, 16)
	for n: String in ["kiesel20", "kiesel50"]:
		var o := _cell("item/" + n)
		_disc(o, 8, 10, 6, 5, Color8(150, 110, 70))
		_disc(o, 7, 9, 4, 3, Color8(190, 146, 96))
		_rect(o, 6, 3, 4, 3, Color8(150, 110, 70))
		_rect(o, 5, 5, 6, 1, Color8(110, 76, 46))
		_disc(o, 8, 11, 2.0, 1.6, GOLD if n == "kiesel50" else Color8(170, 200, 230))
		_outline(o, 16, 16)
	# Steinblock (Spielobjekt) und Geschosse
	var sb := _cell("spr/block")
	_block_art(sb)
	var ar := _cell("spr/arrow_e")
	_rect(ar, 2, 7, 11, 1, WOOD_L)
	_rect(ar, 2, 8, 11, 1, WOOD_D)
	_rect(ar, 12, 6, 2, 4, Color8(220, 220, 230))
	_px(ar, 14, 7, Color8(220, 220, 230))
	_px(ar, 14, 8, Color8(220, 220, 230))
	_rect(ar, 1, 6, 2, 1, Color8(240, 240, 240))
	_rect(ar, 1, 9, 2, 1, Color8(240, 240, 240))
	_outline(ar, 16, 16)
	_copy("spr/arrow_e", "spr/arrow_s", false, 1)
	_copy("spr/arrow_e", "spr/arrow_w", false, 2)
	_copy("spr/arrow_e", "spr/arrow_n", false, 3)
	var sh := _cell("spr/stone", 8, 8)
	_disc(sh, 4, 4, 3.2, 3.0, ROCK_M, 8, 8)
	_disc(sh, 3.5, 3.5, 2.0, 1.8, ROCK_L, 8, 8)
	_outline(sh, 8, 8)
	var se := _cell("spr/seed", 8, 8)
	_disc(se, 4, 4, 2.6, 2.6, Color8(140, 200, 60), 8, 8)
	_px(se, 3, 3, Color8(220, 255, 160), 8, 8)
	_outline(se, 8, 8)
	var bo := _cell("spr/bolt", 8, 8)
	_disc(bo, 4, 4, 3.4, 3.4, Color(1.0, 0.35, 0.25, 0.6), 8, 8)
	_disc(bo, 4, 4, 2.0, 2.0, Color8(255, 200, 150), 8, 8)
	var rk := _cell("spr/rock", 12, 12)
	_disc(rk, 6, 6, 5, 4.6, ROCK_M, 12, 12)
	_disc(rk, 5, 5, 3, 2.6, ROCK_L, 12, 12)
	_px(rk, 7, 5, MOSS, 12, 12)
	_outline(rk, 12, 12)
	var shd := _cell("spr/shadow", 16, 6)
	_disc(shd, 8, 3, 7, 2.6, Color(0, 0, 0, 0.3), 16, 6)


static func _block_art(o: Vector2i) -> void:
	_rect(o, 1, 1, 14, 14, Color8(150, 146, 136))
	_rect(o, 1, 1, 14, 3, Color8(196, 192, 180))
	_rect(o, 1, 12, 14, 3, Color8(104, 100, 92))
	_rect(o, 1, 1, 2, 14, Color8(176, 172, 160))
	_rect(o, 13, 1, 2, 14, Color8(116, 112, 104))
	_line(o, Vector2i(5, 5), Vector2i(8, 8), Color8(100, 96, 90))
	_line(o, Vector2i(8, 8), Vector2i(7, 11), Color8(100, 96, 90))
	_px(o, 10, 5, Color8(120, 220, 255))
	_px(o, 11, 6, Color8(120, 220, 255))
	_outline(o, 16, 16)


# =================================================================== Effekte ==================

static func _fx() -> void:
	for f in 3:
		var o := _cell("fx/poof_%d" % f)
		var rr := 3.0 + f * 2.2
		for i in 5:
			var a := i * TAU / 5.0 + f * 0.4
			_disc(o, 8 + cos(a) * rr * 0.7, 8 + sin(a) * rr * 0.7, 3.4 - f * 0.8, 3.4 - f * 0.8,
				Color(1, 1, 1, 0.95 - f * 0.25))
	var sp := _cell("fx/spark", 8, 8)
	_rect(sp, 3, 0, 2, 8, Color8(255, 250, 200), 8, 8)
	_rect(sp, 0, 3, 8, 2, Color8(255, 250, 200), 8, 8)
	_rect(sp, 3, 3, 2, 2, Color8(255, 255, 255), 8, 8)
	var lf := _cell("fx/leaf", 4, 4)
	_rect(lf, 0, 1, 4, 2, Color8(80, 170, 70), 4, 4)
	_px(lf, 1, 0, Color8(120, 210, 90), 4, 4)
	var sd := _cell("fx/shard", 4, 4)
	_rect(sd, 0, 0, 3, 3, Color8(200, 130, 80), 4, 4)
	_px(sd, 0, 0, Color8(230, 170, 120), 4, 4)
	var rb := _cell("fx/rubble", 4, 4)
	_rect(rb, 0, 0, 4, 3, ROCK_M, 4, 4)
	_px(rb, 1, 0, ROCK_L, 4, 4)
	var dot := _cell("fx/dot", 2, 2)
	_rect(dot, 0, 0, 2, 2, Color.WHITE, 2, 2)
	var sk := _cell("fx/sparkle", 8, 8)
	_px(sk, 3, 0, Color.WHITE, 8, 8)
	_rect(sk, 3, 2, 1, 4, Color.WHITE, 8, 8)
	_rect(sk, 1, 3, 5, 1, Color.WHITE, 8, 8)
	_px(sk, 3, 7, Color.WHITE, 8, 8)
