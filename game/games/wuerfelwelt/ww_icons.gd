class_name WWIcons
extends RefCounted
## Symbole aller Gegenstände (32 × 32) in einem Atlas: Blöcke als kleine isometrische Würfel aus den
## eigenen Texturen, Pflanzen und Fackel flach, Werkzeuge/Essen/Material als eigene Pixelbilder
## (16 × 16, doppelt vergrößert) mit dunkler Kontur.

const SIZE := 32
const PER_ROW := 16
const B := preload("ww_blocks.gd")

static var atlas: ImageTexture
static var _rects := {}
static var _unknown := Rect2()


static func build() -> void:
	if atlas != null:
		return
	WWItems.init()
	WWTex.build()
	var ids: Array[String] = WWItems.order.duplicate()
	ids.append("?")
	var rows := int(ceil(float(ids.size()) / PER_ROW))
	var img := Image.create_empty(PER_ROW * SIZE, rows * SIZE, false, Image.FORMAT_RGBA8)
	for i in ids.size():
		var icon := _make(ids[i])
		var pos := Vector2i((i % PER_ROW) * SIZE, (i / PER_ROW) * SIZE)
		img.blit_rect(icon, Rect2i(0, 0, SIZE, SIZE), pos)
		_rects[ids[i]] = Rect2(pos, Vector2(SIZE, SIZE))
	_unknown = _rects["?"]
	atlas = ImageTexture.create_from_image(img)


static func rect(id: String) -> Rect2:
	return _rects.get(id, _unknown)


## Zeichnet ein Symbol in ein CanvasItem (Leiste, Inventar).
static func draw(ci: CanvasItem, id: String, r: Rect2, modulate := Color(1, 1, 1)) -> void:
	if id == "":
		return
	ci.draw_texture_rect_region(atlas, r, rect(id), modulate)


# --- Erzeugen -----------------------------------------------------------------------------------

static func _make(id: String) -> Image:
	if id == "?":
		return _scale2(_outline(WWTex.ascii(["", "", "", "....oooooo......", "...o......o.....", "..........o.....",
			".........o......", "........o.......", "........o.......", "", "........o......."],
			{"o": Color(0.9, 0.9, 0.9)})))
	var d := WWItems.def(id)
	var bid: int = d.get("block", -1)
	if bid >= 0:
		var r := B.RENDER[bid]
		if r == B.Render.CROSS or r == B.Render.TORCH:
			var tex := WWTex.images[B.TEX[bid * 6]]
			return _scale2(_outline(tex))
		return _iso(bid)
	if d.get("tool", 0) != 0 and d.has("kind"):
		return _scale2(_outline(_tool(str(d["kind"]), str(d["mat"]))))
	return _scale2(_outline(_item(id)))


static func _scale2(img: Image) -> Image:
	var out := img.duplicate() as Image
	out.resize(SIZE, SIZE, Image.INTERPOLATE_NEAREST)
	return out


## Dunkle Kontur um alle sichtbaren Pixel (macht Symbole auf jedem Hintergrund lesbar)
static func _outline(src: Image) -> Image:
	var img := src.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	var line := Color(0.08, 0.07, 0.06, 0.9)
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.5:
				continue
			var near := false
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixel(q.x, q.y).a > 0.5:
					near = true
					break
			if near:
				img.set_pixel(x, y, line)
	return img


## Isometrischer Würfel: Deckel und zwei Seiten aus den Blocktexturen, Seiten abgedunkelt.
static func _iso(bid: int) -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var top := WWTex.images[B.TEX[bid * 6 + 0]]
	var left := WWTex.images[B.TEX[bid * 6 + 4]]   # Süden
	var right := WWTex.images[B.TEX[bid * 6 + 2]]  # Osten
	var cutout := B.RENDER[bid] == B.Render.CUTOUT
	# Eckpunkte: oben (16,2), rechts (30,9), unten-mitte (16,16), links (2,9), Höhe 14
	var c := Vector2(16, 2)
	var ex := Vector2(14, 7)    # Richtung entlang x der Textur (nach rechts unten)
	var ez := Vector2(-14, 7)   # Richtung entlang z (nach links unten)
	var ey := Vector2(0, 15)    # nach unten
	for py in SIZE:
		for px in SIZE:
			var p := Vector2(px + 0.5, py + 0.5)
			var col := Color(0, 0, 0, 0)
			# Deckel: p = c + u*ex + v*ez
			var uv := _solve(p - c, ex, ez)
			if uv.x >= 0 and uv.x < 1 and uv.y >= 0 and uv.y < 1:
				col = top.get_pixel(int(uv.x * 16), int(uv.y * 16))
			else:
				# linke Seite (Süden): Ursprung links-unten des Deckels
				var o_l := c + ez
				var lv := _solve(p - o_l, ex, ey)
				if lv.x >= 0 and lv.x < 1 and lv.y >= 0 and lv.y < 1:
					col = left.get_pixel(int(lv.x * 16), int(lv.y * 16))
					col = Color(col.r * 0.78, col.g * 0.78, col.b * 0.78, col.a)
				else:
					var o_r := c + ex
					var rv := _solve(p - o_r, ez, ey)
					if rv.x >= 0 and rv.x < 1 and rv.y >= 0 and rv.y < 1:
						col = right.get_pixel(int((1.0 - rv.x) * 16) % 16, int(rv.y * 16))
						col = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6, col.a)
			if cutout and col.a < 0.5:
				continue
			if col.a > 0.0:
				img.set_pixel(px, py, Color(col.r, col.g, col.b, 1.0))
	return img


## Löst p = a*u + b*v nach (a, b)
static func _solve(p: Vector2, u: Vector2, v: Vector2) -> Vector2:
	var det := u.x * v.y - u.y * v.x
	return Vector2((p.x * v.y - p.y * v.x) / det, (u.x * p.y - u.y * p.x) / det)


# --- Werkzeuge ----------------------------------------------------------------------------------

const MAT_COLS := {
	"holz": [Color8(176, 132, 78), Color8(206, 164, 104), Color8(126, 90, 50)],
	"stein": [Color8(132, 136, 141), Color8(168, 172, 177), Color8(90, 94, 99)],
	"eisen": [Color8(212, 216, 222), Color8(245, 247, 250), Color8(150, 156, 164)],
	"kristall": [Color8(95, 224, 232), Color8(186, 248, 252), Color8(50, 150, 190)],
}


static func _tool(kind: String, mat: String) -> Image:
	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	var m: Array = MAT_COLS.get(mat, MAT_COLS["stein"])
	var hl := Color8(150, 104, 56)
	var hd := Color8(108, 72, 36)
	# Stiel diagonal von links unten nach rechts oben (2 Pixel breit)
	for k in 10:
		_px(img, 2 + k, 14 - k, hl)
		_px(img, 3 + k, 14 - k, hd)
	match kind:
		"spitzhacke":
			# gebogener Kopf quer über dem Stielende
			var pts := [Vector2i(5, 2), Vector2i(6, 1), Vector2i(7, 1), Vector2i(8, 1), Vector2i(9, 1), Vector2i(10, 2),
				Vector2i(11, 2), Vector2i(12, 3), Vector2i(13, 4), Vector2i(14, 5), Vector2i(14, 6), Vector2i(14, 7),
				Vector2i(14, 8), Vector2i(15, 9)]
			for i in pts.size():
				var p: Vector2i = pts[i]
				_px(img, p.x, p.y, m[1])
				_px(img, p.x - (1 if i > 6 else 0), p.y + (0 if i > 6 else 1), m[0])
			_px(img, 4, 3, m[2])
			_px(img, 14, 10, m[2])
			_px(img, 11, 4, m[2])
		"axt":
			for y in range(1, 8):
				var w: int = [2, 3, 4, 4, 4, 3, 2][y - 1]
				for x in range(9, 9 + w):
					_px(img, x, y, m[0] if x > 9 else m[2])
			for y in range(2, 7):
				_px(img, 8 + [2, 3, 4, 4, 3][y - 2], y, m[1])
			_px(img, 8, 4, m[2])
		"schaufel":
			for y in range(1, 7):
				for x in range(10, 15):
					var dx := x - 12
					var dy := y - 3.5
					if dx * dx * 0.9 + dy * dy * 0.7 < 6.0:
						_px(img, x, y, m[0])
			_px(img, 11, 2, m[1])
			_px(img, 12, 1, m[1])
			_px(img, 13, 5, m[2])
			_px(img, 11, 6, m[2])
		"hacke":
			for x in range(8, 14):
				_px(img, x, 2, m[1])
				_px(img, x, 3, m[0])
			_px(img, 13, 4, m[0])
			_px(img, 13, 5, m[2])
			_px(img, 12, 4, m[2])
	return img


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _disc(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color, hi := Color(0, 0, 0, 0)) -> void:
	for y in 16:
		for x in 16:
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				var col := c
				if hi.a > 0.0 and dx < -0.15 and dy < -0.15 and dx * dx + dy * dy < 0.55:
					col = hi
				img.set_pixel(x, y, col)


# --- Gegenstände ----------------------------------------------------------------------------------

static func _item(id: String) -> Image:
	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	match id:
		"stock":
			for k in 10:
				_px(img, 3 + k, 13 - k, Color8(150, 104, 56))
				_px(img, 4 + k, 13 - k, Color8(108, 72, 36))
		"kohle":
			_disc(img, 8, 8.5, 5.5, 5, Color8(40, 40, 46), Color8(90, 90, 104))
			_px(img, 6, 10, Color8(24, 24, 28))
			_px(img, 10, 7, Color8(70, 70, 80))
		"eisenbarren", "goldbarren":
			var c := [Color8(214, 218, 224), Color8(246, 248, 250), Color8(150, 156, 164)] if id == "eisenbarren" else [Color8(240, 196, 52), Color8(255, 232, 130), Color8(196, 150, 30)]
			for y in range(5, 12):
				var inset := (11 - y) / 2
				for x in range(2 + inset, 14 - inset):
					img.set_pixel(x, y, c[1] if y == 5 or y == 6 else (c[2] if y == 11 else c[0]))
		"kristall":
			var pts := {Vector2i(8, 2): 1, Vector2i(7, 3): 0, Vector2i(9, 3): 0}
			for y in range(2, 14):
				var w := 1 + (y - 2) if y < 7 else 13 - y
				for x in range(8 - w, 8 + w + 1):
					var col := Color8(95, 224, 232)
					if x < 8 - w / 2:
						col = Color8(186, 248, 252)
					elif x > 8 + w / 2:
						col = Color8(50, 150, 190)
					_px(img, x, y, col)
		"ton":
			_disc(img, 8, 8.5, 5, 4.5, Color8(160, 168, 184), Color8(196, 202, 214))
		"ziegel":
			for y in range(6, 11):
				for x in range(2, 14):
					img.set_pixel(x, y, Color8(180, 92, 70) if y > 6 else Color8(206, 120, 94))
			for x in range(2, 14):
				img.set_pixel(x, 10, Color8(130, 62, 48))
		"weizen":
			for s in 5:
				var x0 := 4 + s * 2
				for y in range(6, 15):
					_px(img, x0 + (1 if y < 9 and s == 4 else 0) - (1 if y < 9 and s == 0 else 0), y, Color8(196, 160, 60))
				for y in range(1, 7):
					_px(img, x0, y, Color8(236, 204, 100) if y % 2 == 0 else Color8(214, 176, 70))
			for x in range(4, 13):
				_px(img, x, 10, Color8(140, 100, 40))
		"samen":
			for p in [Vector2i(5, 7), Vector2i(8, 5), Vector2i(10, 8), Vector2i(6, 10), Vector2i(9, 11), Vector2i(11, 5)]:
				_px(img, p.x, p.y, Color8(120, 150, 60))
				_px(img, p.x + 1, p.y, Color8(90, 112, 44))
				_px(img, p.x, p.y + 1, Color8(150, 180, 80))
		"karotte":
			for k in 9:
				var w := 2 if k < 6 else 1
				for t in w:
					_px(img, 3 + k + t, 13 - k, Color8(240, 130, 40) if t == 0 else Color8(200, 96, 24))
			for p in [Vector2i(12, 4), Vector2i(13, 3), Vector2i(12, 2), Vector2i(14, 4), Vector2i(11, 3), Vector2i(13, 1)]:
				_px(img, p.x, p.y, Color8(74, 146, 50))
		"apfel":
			_disc(img, 8, 9, 5.5, 5, Color8(206, 40, 42), Color8(255, 120, 110))
			_px(img, 8, 3, Color8(110, 74, 40))
			_px(img, 8, 2, Color8(110, 74, 40))
			_px(img, 9, 2, Color8(80, 160, 60))
			_px(img, 10, 2, Color8(80, 160, 60))
		"brot":
			for y in range(6, 12):
				for x in range(2, 14):
					var edge := (x == 2 or x == 13) and (y == 6 or y == 11)
					if not edge:
						img.set_pixel(x, y, Color8(208, 150, 74) if y > 7 else Color8(230, 178, 98))
			for x in [5, 8, 11]:
				img.set_pixel(x, 7, Color8(160, 104, 44))
				img.set_pixel(x - 1, 8, Color8(160, 104, 44))
		"rohes_rindfleisch", "steak", "rohes_hammelfleisch", "hammelbraten", "rohes_schweinefleisch", "schweinebraten":
			var raw := id.begins_with("roh")
			var base := Color8(214, 72, 70) if raw else Color8(150, 88, 52)
			if id.contains("schwein") and raw:
				base = Color8(236, 140, 140)
			if id.contains("hammel") and raw:
				base = Color8(200, 60, 64)
			_disc(img, 8, 8.5, 6, 4.5, base, base.lightened(0.25))
			var fat := Color8(250, 240, 236) if raw else Color8(210, 160, 110)
			_px(img, 5, 8, fat)
			_px(img, 6, 9, fat)
			_px(img, 10, 7, fat)
			_px(img, 11, 10, fat)
		"rohes_haehnchen", "brathaehnchen":
			var c := Color8(244, 196, 176) if id == "rohes_haehnchen" else Color8(206, 140, 66)
			_disc(img, 6.5, 7, 4.5, 4.5, c, c.lightened(0.2))
			for k in 5:
				_px(img, 9 + k, 10 + k / 2, Color8(240, 236, 226))
			_px(img, 14, 12, Color8(250, 248, 240))
			_px(img, 13, 13, Color8(250, 248, 240))
		"ei":
			_disc(img, 8, 8.5, 4, 5.5, Color8(244, 236, 220), Color8(255, 252, 245))
			_px(img, 9, 10, Color8(200, 170, 130))
			_px(img, 6, 11, Color8(200, 170, 130))
		"spiegelei":
			_disc(img, 8, 8.5, 6.5, 5, Color8(250, 250, 246))
			_disc(img, 8.5, 8, 2.5, 2.3, Color8(252, 196, 40), Color8(255, 230, 120))
		"eimer", "wassereimer", "milcheimer":
			for y in range(5, 14):
				var inset := (y - 5) / 4
				for x in range(3 + inset, 13 - inset):
					img.set_pixel(x, y, Color8(176, 182, 190) if x > 4 + inset else Color8(214, 218, 224))
			for x in range(3, 13):
				var top := Color8(70, 74, 80)
				if id == "wassereimer":
					top = Color8(60, 120, 220)
				elif id == "milcheimer":
					top = Color8(250, 250, 250)
				img.set_pixel(x, 5, top)
				img.set_pixel(x, 6, top if id != "eimer" else Color8(110, 114, 120))
			for p in [Vector2i(3, 4), Vector2i(4, 2), Vector2i(6, 1), Vector2i(9, 1), Vector2i(11, 2), Vector2i(12, 4)]:
				_px(img, p.x, p.y, Color8(120, 124, 130))
		"schere":
			for k in 7:
				_px(img, 4 + k, 3 + k, Color8(214, 218, 224))
				_px(img, 11 - k, 3 + k, Color8(190, 196, 204))
			_disc(img, 4, 12, 2.2, 2.2, Color8(200, 50, 50))
			_disc(img, 12, 12, 2.2, 2.2, Color8(200, 50, 50))
		"farbstoff_rot", "farbstoff_gelb", "farbstoff_blau":
			var col := Color8(214, 48, 49)
			if id == "farbstoff_gelb":
				col = Color8(250, 210, 50)
			elif id == "farbstoff_blau":
				col = Color8(60, 100, 220)
			# kleines Fläschchen
			for y in range(6, 14):
				for x in range(4, 12):
					var dx := x - 7.5
					var dy := y - 10.0
					if dx * dx + dy * dy < 14.0:
						img.set_pixel(x, y, col if x > 5 else col.lightened(0.35))
			for y in range(3, 6):
				img.set_pixel(7, y, Color8(220, 230, 236))
				img.set_pixel(8, y, Color8(190, 200, 210))
			img.set_pixel(7, 2, Color8(140, 100, 60))
			img.set_pixel(8, 2, Color8(140, 100, 60))
		_:
			_disc(img, 8, 8, 4, 4, Color(0.8, 0.2, 0.8))
	return img
