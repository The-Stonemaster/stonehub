class_name JPArt
extends RefCounted
## Pixelgrafik von Jumpocalypse – alles beim ersten Aufruf im Code erzeugt (keine fremden Assets).
## Stil: postapokalyptische, überwucherte Großstadt (rostiger Stahl, Beton, Efeu, Abendlicht).
## Alle kleinen Bilder liegen in **einem** Atlas (`atlas`, Ausschnitte in `regions`) → wenige Zeichenaufrufe.
## Große, kachelbare Bilder (Hintergrund-Türme, Fassaden, Wolken, Sterne) sind eigene Texturen.
## Figuren entstehen als „Anziehpuppe“ (Kopf, Rumpf, Arme, Beine je Bild) mit automatischem Umriss.

const OUTLINE := Color8(24, 18, 26)

static var _built := false
static var atlas: ImageTexture
static var regions := {}            ## Name → Rect2 im Atlas
static var towers_far: ImageTexture
static var towers_near: ImageTexture
static var facade_l: ImageTexture
static var facade_r: ImageTexture
static var clouds: ImageTexture
static var skyline: ImageTexture
static var stars: ImageTexture
static var light_hole: ImageTexture

static var _img: Image
static var _shelf_x := 0
static var _shelf_y := 0
static var _shelf_h := 0
static var _rng := RandomNumberGenerator.new()

const CHAR_FRAMES := ["idle", "run1", "run2", "run3", "jump", "fall", "hurt", "skid"]


static func ensure() -> void:
	if _built:
		return
	_built = true
	_rng.seed = 20261202
	_img = Image.create(512, 512, false, Image.FORMAT_RGBA8)
	_shelf_x = 0
	_shelf_y = 0
	_shelf_h = 0
	for c: Dictionary in JPDefs.CHARACTERS:
		for f: String in CHAR_FRAMES:
			_add("%s_%s" % [c["id"], f], _make_char(c["id"], f))
	_build_platforms()
	_build_foes()
	_build_items()
	_build_misc()
	atlas = ImageTexture.create_from_image(_img)
	towers_far = ImageTexture.create_from_image(_make_towers(256, 256, true, 3))
	towers_near = ImageTexture.create_from_image(_make_towers(384, 320, false, 7))
	skyline = ImageTexture.create_from_image(_make_skyline())
	facade_l = ImageTexture.create_from_image(_make_facade(false))
	facade_r = ImageTexture.create_from_image(_make_facade(true))
	clouds = ImageTexture.create_from_image(_make_clouds())
	stars = ImageTexture.create_from_image(_make_stars())
	light_hole = ImageTexture.create_from_image(_make_light_hole())


static func region(name: String) -> Rect2:
	return regions.get(name, Rect2(0, 0, 1, 1))


static func has_region(name: String) -> bool:
	return regions.has(name)


## Legt ein Bild im Atlas ab (einfaches Regal-Verfahren, 1 px Abstand).
static func _add(name: String, src: Image) -> void:
	var w := src.get_width()
	var h := src.get_height()
	if _shelf_x + w > _img.get_width():
		_shelf_x = 0
		_shelf_y += _shelf_h + 1
		_shelf_h = 0
	_img.blit_rect(src, Rect2i(0, 0, w, h), Vector2i(_shelf_x, _shelf_y))
	regions[name] = Rect2(_shelf_x, _shelf_y, w, h)
	_shelf_x += w + 1
	_shelf_h = maxi(_shelf_h, h)


# --- Malhilfen -------------------------------------------------------------------------------

static func _new(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_px(img, xx, yy, c)


static func _line(img: Image, a: Vector2i, b: Vector2i, c: Color) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in n + 1:
		var t := float(i) / maxf(n, 1)
		_px(img, roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)), c)


static func _circle(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	for y in range(floori(cy - r), ceili(cy + r) + 1):
		for x in range(floori(cx - r), ceili(cx + r) + 1):
			if (x + 0.5 - cx) * (x + 0.5 - cx) + (y + 0.5 - cy) * (y + 0.5 - cy) <= r * r:
				_px(img, x, y, c)


## Umriss: jedes leere Pixel neben einem gefüllten wird dunkel.
static func _outline(img: Image, c: Color = OUTLINE) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var marks: Array[Vector2i] = []
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.01:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x
				var ny := y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and img.get_pixel(nx, ny).a > 0.5 and img.get_pixel(nx, ny) != c:
					marks.append(Vector2i(x, y))
					break
	for m: Vector2i in marks:
		img.set_pixel(m.x, m.y, c)


static func _flip(img: Image) -> Image:
	var o := img.duplicate() as Image
	o.flip_x()
	return o


# --- Figuren -----------------------------------------------------------------------------------

## Farben je Figur: s Haut, h Haare/Mütze, j Jacke, J Jacke hell, p Hose, b Schuhe, a Akzent
static func _palette(id: String) -> Dictionary:
	match id:
		"rocco":
			return {"s": Color8(214, 160, 120), "h": Color8(70, 90, 60), "H": Color8(100, 124, 82), "j": Color8(150, 96, 52), "J": Color8(188, 128, 74),
				"p": Color8(72, 74, 92), "b": Color8(58, 40, 30), "a": Color8(120, 110, 96), "g": Color8(96, 104, 70)}
		"mila":
			return {"s": Color8(236, 196, 160), "h": Color8(126, 64, 140), "H": Color8(170, 98, 180), "j": Color8(126, 64, 140), "J": Color8(170, 98, 180),
				"p": Color8(40, 44, 60), "b": Color8(230, 230, 230), "a": Color8(250, 210, 80), "g": Color8(0, 0, 0, 0)}
		"ada":
			return {"s": Color8(180, 124, 92), "h": Color8(170, 132, 70), "H": Color8(208, 170, 100), "j": Color8(84, 130, 80), "J": Color8(118, 168, 104),
				"p": Color8(110, 86, 60), "b": Color8(70, 50, 36), "a": Color8(96, 190, 90), "g": Color8(150, 110, 70)}
		"r7":
			return {"s": Color8(150, 162, 176), "h": Color8(110, 122, 140), "H": Color8(190, 200, 214), "j": Color8(236, 170, 50), "J": Color8(255, 210, 100),
				"p": Color8(100, 110, 126), "b": Color8(70, 76, 90), "a": Color8(90, 240, 220), "g": Color8(0, 0, 0, 0)}
		_:  # kim
			return {"s": Color8(248, 216, 188), "h": Color8(34, 36, 58), "H": Color8(80, 90, 134), "j": Color8(226, 232, 238), "J": Color8(252, 253, 255),
				"p": Color8(74, 116, 180), "b": Color8(236, 238, 240), "a": Color8(214, 60, 52), "g": Color8(0, 0, 0, 0), "shorts": true}


static func _make_char(id: String, frame: String) -> Image:
	if id == "bruno":
		return _make_dog(frame)
	var img := _new(16, 16)
	var P := _palette(id)
	var robot := id == "r7"
	# Beine (Füße enden in Zeile 14, Zeile 15 bleibt für den Umriss)
	var legs := {
		"idle": [[6, 11, 0], [8, 11, 0]], "run1": [[4, 11, -1], [9, 11, 1]], "run2": [[6, 11, 0], [8, 10, 0]],
		"run3": [[8, 11, 1], [5, 11, -1]], "jump": [[5, 11, -1], [9, 10, 2]], "fall": [[5, 11, -1], [9, 11, 1]],
		"hurt": [[5, 11, -1], [9, 11, 1]], "skid": [[5, 11, -1], [9, 11, 1]],
	}
	for leg: Array in legs[frame]:
		var lx: int = leg[0]
		var ly: int = leg[1]
		var kick: int = leg[2]
		var bottom := 14 if kick != 2 else 12
		_rect(img, lx, ly, 2, bottom - ly - 1, P["p"])
		if P.get("shorts", false):
			_rect(img, lx, ly + 1, 2, bottom - ly - 2, P["s"])   # Shorts: Beine darunter frei
		var fx := lx + (1 if kick >= 0 else -1)
		_rect(img, mini(lx, fx), bottom - 1, 3, 2, P["b"])
	# Rumpf
	_rect(img, 6, 7, 4, 4, P["j"])
	_rect(img, 7, 7, 2, 1, P["J"])
	if id == "rocco":
		_rect(img, 3, 6, 3, 5, P["g"])        # großer Rucksack
		_px(img, 4, 7, P["a"])
	elif id == "ada":
		_rect(img, 4, 7, 2, 3, P["g"])        # Tasche
	elif robot:
		_rect(img, 6, 8, 4, 2, P["J"])
		_px(img, 7, 9, P["a"])
	# Kopf
	_rect(img, 6, 2, 5, 5, P["s"])
	if robot:
		_rect(img, 6, 2, 5, 5, P["h"])
		_rect(img, 8, 3, 3, 2, P["a"])        # Visier
		_px(img, 7, 0, P["H"])
		_px(img, 7, 1, P["H"])               # Antenne
		_rect(img, 6, 6, 5, 1, P["H"])
	else:
		_px(img, 9, 4, OUTLINE)               # Auge
		if frame == "hurt":
			_px(img, 9, 3, OUTLINE)
			_px(img, 10, 5, OUTLINE)
		match id:
			"kim":
				# lange schwarze Haare, wehen beim Laufen und Springen nach hinten
				_rect(img, 6, 1, 5, 2, P["h"])
				_px(img, 10, 3, P["h"])           # Pony
				_rect(img, 5, 2, 2, 7, P["h"])
				var flow := 2 if frame in ["run1", "run3", "jump", "fall", "skid"] else 0
				_rect(img, 4 - flow, 4, 2 + flow, 5, P["h"])
				_rect(img, 4 - flow, 9, 2, 1 + (1 if flow == 0 else 0), P["h"])
				_px(img, 7, 1, P["H"])
				_px(img, 8, 1, P["H"])
				_px(img, 5, 4, P["H"])
			"rocco":
				_rect(img, 6, 1, 5, 2, P["h"])    # Mütze
				_rect(img, 6, 2, 5, 1, P["H"])
				_rect(img, 8, 5, 3, 2, P["a"])    # Bart
				_px(img, 9, 4, OUTLINE)
			"mila":
				_rect(img, 5, 1, 6, 2, P["h"])    # Kapuze
				_rect(img, 5, 3, 2, 4, P["h"])
				_px(img, 10, 2, P["H"])
				_rect(img, 8, 6, 3, 1, P["a"])    # Schal
			"ada":
				_rect(img, 4, 2, 9, 1, P["h"])    # breiter Hut
				_rect(img, 6, 0, 5, 2, P["h"])
				_rect(img, 6, 1, 5, 1, P["H"])
				_px(img, 5, 1, P["a"])
				_px(img, 4, 1, P["a"])            # Blätter am Hut
				_rect(img, 6, 3, 1, 4, P["H"])
	# vorderer Arm
	var arm := {"idle": [8, 8, 0], "run1": [9, 8, 1], "run2": [8, 8, 0], "run3": [7, 8, -1], "jump": [9, 4, 2],
		"fall": [10, 5, 2], "hurt": [10, 4, 2], "skid": [5, 8, -1]}
	var a: Array = arm[frame]
	var ax: int = a[0]
	var ay: int = a[1]
	match int(a[2]):
		2:
			_rect(img, ax, ay, 2, 4, P["j"])
			_rect(img, ax, ay - 1, 2, 1, P["s"])
		1:
			_rect(img, ax, ay, 2, 2, P["j"])
			_rect(img, ax + 1, ay + 2, 2, 1, P["s"])
		-1:
			_rect(img, ax, ay, 2, 2, P["j"])
			_rect(img, ax - 1, ay + 2, 2, 1, P["s"])
		_:
			_rect(img, ax, ay, 2, 3, P["J"])
			_rect(img, ax, ay + 3, 2, 1, P["s"])
	if robot and (frame == "jump" or frame == "fall"):
		_px(img, 7, 15, Color8(255, 190, 60))
	_outline(img)
	return img


static func _make_dog(frame: String) -> Image:
	var img := _new(16, 16)
	var fur := Color8(176, 120, 66)
	var fur_l := Color8(214, 164, 104)
	var dark := Color8(110, 70, 40)
	var body_y := 8 if frame != "jump" else 7
	_rect(img, 3, body_y, 9, 4, fur)
	_rect(img, 4, body_y, 7, 1, fur_l)
	_rect(img, 10, body_y - 3, 4, 4, fur)       # Kopf
	_rect(img, 13, body_y - 1, 2, 2, fur_l)     # Schnauze
	_px(img, 14, body_y - 1, OUTLINE)           # Nase
	_px(img, 12, body_y - 2, OUTLINE if frame != "hurt" else Color8(255, 255, 255))
	_rect(img, 10, body_y - 4, 2, 2, dark)      # Ohr
	_px(img, 2, body_y - 1, fur)                # Schwanz
	_px(img, 1, body_y - 2, fur)
	_rect(img, 5, body_y + 1, 3, 1, Color8(200, 60, 50))  # Halstuch-Rest am Rücken
	var legs := {"idle": [3, 5, 9, 11], "run1": [2, 5, 10, 12], "run2": [4, 5, 9, 10], "run3": [3, 6, 8, 11],
		"jump": [2, 4, 11, 12], "fall": [3, 4, 11, 12], "hurt": [2, 4, 11, 12], "skid": [2, 4, 9, 10]}
	var lx: Array = legs[frame]
	var leg_top := body_y + 4
	for x: int in lx:
		_rect(img, x, leg_top, 1, 14 - leg_top + 1, dark)
	_outline(img)
	return img


# --- Plattformen --------------------------------------------------------------------------------
## Jede Plattformart als links/mitte/rechts, 16 × 12; die Lauffläche liegt in Zeile 2 des Bildes.

static func _build_platforms() -> void:
	var rust := Color8(196, 94, 46)
	var rust_l := Color8(236, 140, 72)
	var rust_d := Color8(130, 58, 34)
	var conc := Color8(204, 196, 178)
	var conc_l := Color8(236, 230, 214)
	var conc_d := Color8(150, 140, 124)
	var leaf := Color8(70, 160, 70)
	var leaf_l := Color8(132, 210, 92)
	var leaf_d := Color8(38, 110, 58)
	for part in ["l", "m", "r"]:
		# Stahlträger (Doppel-T)
		var s := _new(16, 12)
		_rect(s, 0, 2, 16, 2, rust_l)
		_rect(s, 0, 4, 16, 1, rust)
		_rect(s, 0, 5, 16, 3, rust_d)
		_rect(s, 0, 8, 16, 2, rust)
		for x in [3, 12]:
			_px(s, x, 3, Color8(240, 170, 110))
			_px(s, x, 9, Color8(200, 110, 70))
		_rect(s, 6, 6, 4, 1, Color8(70, 30, 24))
		if part == "m" and _rng.randf() < 1.0:
			_rect(s, 4, 1, 3, 1, leaf)            # Moos auf der Oberkante
		_edge(s, part)
		_add("steel_" + part, s)
		# Balkon (Betonplatte mit Geländer – Geländer wird separat dahinter gezeichnet)
		var b := _new(16, 12)
		_rect(b, 0, 2, 16, 1, conc_l)
		_rect(b, 0, 3, 16, 3, conc)
		_rect(b, 0, 6, 16, 1, conc_d)
		_rect(b, 1, 7, 14, 2, Color8(120, 112, 100))
		_px(b, 5, 7, Color8(176, 100, 60))
		_px(b, 5, 8, Color8(176, 100, 60))
		_px(b, 12, 7, Color8(176, 100, 60))
		if part != "m":
			_rect(b, 3 if part == "l" else 11, 3, 2, 2, conc_d)
		_px(b, 9, 7, leaf)
		_px(b, 9, 8, leaf)
		_px(b, 10, 9, leaf_d)
		_edge(b, part)
		_add("balcony_" + part, b)
		var rail := _new(16, 9)
		_rect(rail, 0, 0, 16, 1, Color8(220, 116, 56))
		_rect(rail, 0, 1, 16, 1, Color8(150, 72, 40))
		for x in [1, 5, 9, 13]:
			_rect(rail, x, 2, 1, 7, Color8(170, 84, 44))
		if part == "l":
			_rect(rail, 0, 0, 1, 9, Color8(200, 102, 50))
		if part == "r":
			_rect(rail, 15, 0, 1, 9, Color8(200, 102, 50))
		_rect(rail, 6, 1, 3, 2, leaf)
		_add("rail_" + part, rail)
		# Bröckelbalkon
		var c := _new(16, 12)
		_rect(c, 0, 2, 16, 1, Color8(232, 214, 186))
		_rect(c, 0, 3, 16, 3, Color8(198, 176, 148))
		_rect(c, 0, 6, 16, 1, Color8(140, 120, 100))
		_line(c, Vector2i(4, 2), Vector2i(6, 5), Color8(70, 58, 52))
		_line(c, Vector2i(11, 3), Vector2i(10, 6), Color8(70, 58, 52))
		if part == "l":
			_rect(c, 0, 5, 3, 2, Color(0, 0, 0, 0))
		if part == "r":
			_rect(c, 13, 5, 3, 2, Color(0, 0, 0, 0))
		_rect(c, 7, 7, 1, 3, Color8(120, 70, 50))  # Bewehrungsstahl
		_edge(c, part)
		_add("crumble_" + part, c)
		# Rostgerüst (Bretter auf Rohren)
		var g := _new(16, 12)
		_rect(g, 0, 2, 16, 2, Color8(196, 150, 96))
		_rect(g, 0, 4, 16, 1, Color8(132, 94, 58))
		for x in [5, 11]:
			_px(g, x, 2, Color8(130, 90, 54))
		_line(g, Vector2i(1, 5), Vector2i(14, 11), Color8(206, 108, 54))
		_line(g, Vector2i(14, 5), Vector2i(1, 11), Color8(160, 80, 44))
		_edge(g, part)
		_add("scaffold_" + part, g)
		# Kranhaken-Palette
		var h := _new(16, 12)
		_rect(h, 0, 2, 16, 2, Color8(70, 130, 200))
		_rect(h, 0, 4, 16, 2, Color8(46, 94, 156))
		for x in [2, 7, 12]:
			_rect(h, x, 6, 2, 2, Color8(46, 94, 156))
		_rect(h, 0, 2, 16, 1, Color8(150, 200, 240))
		_edge(h, part)
		_add("hook_" + part, h)
		# Lastenkorb
		var lf := _new(16, 12)
		_rect(lf, 0, 2, 16, 2, Color8(226, 130, 64))
		_rect(lf, 0, 4, 16, 2, Color8(160, 82, 44))
		for x in range(0, 16, 4):
			_rect(lf, x, 4, 2, 2, Color8(40, 36, 30))
		_edge(lf, part)
		_add("lift_" + part, lf)
		# Rankenbrücke
		var v := _new(16, 12)
		for x in 16:
			var y1 := 3 + int(roundf(sin(x * 0.8) * 1.0))
			var y2 := 4 + int(roundf(sin(x * 0.8 + 2.4) * 1.0))
			_px(v, x, y1, leaf_l)
			_px(v, x, y1 + 1, leaf)
			_px(v, x, y2, leaf_d)
			_px(v, x, y2 + 1, leaf)
		_rect(v, 0, 2, 16, 1, leaf_l)
		for x in [2, 7, 12]:
			_px(v, x, 1, leaf_l)
			_px(v, x + 1, 1, leaf)
			_px(v, x, 7, leaf)
			_px(v, x, 8, leaf_d)
		_px(v, 5, 2, Color8(255, 236, 250))      # kleine Blüten
		_px(v, 10, 3, Color8(255, 220, 90))
		_px(v, 14, 2, Color8(250, 150, 190))
		_edge(v, part)
		_add("vine_" + part, v)
		# Rettungsbrett
		var rs := _new(16, 12)
		_rect(rs, 0, 2, 16, 3, Color8(196, 150, 90))
		_rect(rs, 0, 2, 16, 1, Color8(232, 190, 120))
		_rect(rs, 0, 5, 16, 1, Color8(130, 92, 54))
		_edge(rs, part)
		_add("rescue_" + part, rs)
	# Korb-Gitter (hinter der Figur) und Kranhaken
	var cage := _new(16, 14)
	for x in [0, 5, 10, 15]:
		_rect(cage, x, 0, 1, 14, Color8(170, 88, 46))
	_rect(cage, 0, 0, 16, 1, Color8(220, 120, 60))
	_add("cage", cage)
	var hook := _new(9, 10)
	_rect(hook, 3, 0, 3, 3, Color8(220, 180, 50))
	_rect(hook, 4, 3, 1, 3, Color8(160, 160, 170))
	_line(hook, Vector2i(4, 6), Vector2i(1, 8), Color8(160, 160, 170))
	_line(hook, Vector2i(4, 6), Vector2i(7, 8), Color8(160, 160, 170))
	_outline(hook)
	_add("hook_top", hook)
	# eingezogene Ranke (Stummel)
	var stub := _new(8, 8)
	_circle(stub, 4, 4, 2.6, leaf_d)
	_px(stub, 4, 2, leaf)
	_px(stub, 5, 3, leaf_l)
	_outline(stub)
	_add("vine_stub", stub)
	# Matratze
	for k in 2:
		var mt := _new(16, 8)
		var top := 1 if k == 0 else 4
		_rect(mt, 0, top, 16, 8 - top - 1, Color8(220, 210, 190))
		for x in range(1, 16, 4):
			_rect(mt, x, top, 2, 8 - top - 1, Color8(110, 140, 190))
		_rect(mt, 0, 7, 16, 1, Color8(150, 140, 120))
		_add("mattress_%d" % k, mt)
	# Versorgungskiste (voll / leer)
	for used in 2:
		var cr := _new(16, 16)
		var wood := Color8(176, 126, 68) if used == 0 else Color8(96, 82, 70)
		var wood_d := Color8(120, 82, 44) if used == 0 else Color8(70, 60, 54)
		_rect(cr, 0, 0, 16, 16, wood)
		_rect(cr, 0, 0, 16, 2, wood_d)
		_rect(cr, 0, 14, 16, 2, wood_d)
		_rect(cr, 0, 0, 2, 16, wood_d)
		_rect(cr, 14, 0, 2, 16, wood_d)
		if used == 0:
			_rect(cr, 6, 4, 4, 8, Color8(230, 70, 60))   # rotes Kreuz = Versorgung
			_rect(cr, 4, 6, 8, 4, Color8(230, 70, 60))
			_rect(cr, 6, 4, 4, 1, Color8(255, 130, 110))
		else:
			_line(cr, Vector2i(3, 3), Vector2i(12, 12), wood_d)
		_px(cr, 1, 1, Color8(220, 200, 160))
		_px(cr, 14, 1, Color8(220, 200, 160))
		_add("crate_%d" % used, cr)


## Seitenabschluss der Plattform: Ecken abgerundet, dunkler Umriss oben, unten und an den Außenseiten
## (hebt die Plattform vom hellen, belebten Hintergrund ab; zwischen den Kacheln keine Naht).
static func _edge(img: Image, part: String) -> void:
	if part == "l":
		_px(img, 0, 2, Color(0, 0, 0, 0))
	elif part == "r":
		_px(img, 15, 2, Color(0, 0, 0, 0))
	var oc := Color(OUTLINE, 0.9)
	var marks: Array[Vector2i] = []
	for x in 16:
		for y in range(11, 0, -1):
			if img.get_pixel(x, y).a > 0.5:
				marks.append(Vector2i(x, y + 1))
				break
		for y in range(0, 12):
			if img.get_pixel(x, y).a > 0.5:
				if y > 0:
					marks.append(Vector2i(x, y - 1))
				break
	for y in 12:
		if part == "l":
			for x in 16:
				if img.get_pixel(x, y).a > 0.5:
					if x > 0:
						marks.append(Vector2i(x - 1, y))
					break
		elif part == "r":
			for x in range(15, -1, -1):
				if img.get_pixel(x, y).a > 0.5:
					if x < 15:
						marks.append(Vector2i(x + 1, y))
					break
	for mk: Vector2i in marks:
		if mk.x >= 0 and mk.y >= 0 and mk.x < img.get_width() and mk.y < img.get_height() and img.get_pixel(mk.x, mk.y).a < 0.5:
			_px(img, mk.x, mk.y, oc)


# --- Gegner ----------------------------------------------------------------------------------------

static func _build_foes() -> void:
	# Wucherer (Mutant): gebeugter, moosbewachsener Klotz mit glühenden Augen
	for k in 3:
		var m := _new(14, 14)
		var skin := Color8(120, 140, 110)
		var moss := Color8(70, 130, 60)
		_circle(m, 7, 7, 5.2, skin)
		_rect(m, 3, 7, 8, 4, skin)
		_circle(m, 5, 4, 2.4, moss)
		_circle(m, 9, 3.5, 1.8, moss)
		_px(m, 10, 2, Color8(220, 90, 140))     # kleine Blüte
		_px(m, 4, 2, Color8(240, 220, 120))
		if k == 2:
			_rect(m, 8, 6, 2, 1, OUTLINE)
			_rect(m, 11, 6, 1, 1, OUTLINE)
		else:
			_px(m, 9, 6, Color8(255, 230, 80))
			_px(m, 11, 6, Color8(255, 230, 80))
		_rect(m, 8, 9, 3, 1, Color8(60, 50, 50))  # Maul
		var lx := [3, 9] if k == 0 else ([4, 8] if k == 1 else [3, 9])
		for x: int in lx:
			_rect(m, x, 11, 2, 2, Color8(90, 100, 80))
		_outline(m)
		_add("mutant_%d" % k, m)
	# Dornenranke
	for k in 2:
		var t := _new(14, 12)
		var stem := Color8(96, 120, 60)
		var thorn := Color8(220, 200, 170)
		for i in 3:
			var bx := 3 + i * 4
			var sway := (1 if (k + i) % 2 == 0 else -1)
			_line(t, Vector2i(bx, 11), Vector2i(bx + sway, 3 + i % 2 * 2), stem)
			_px(t, bx + sway, 2 + i % 2 * 2, Color8(170, 60, 120))
			_px(t, bx - 1, 7, thorn)
			_px(t, bx + 1, 5 + i % 2, thorn)
		_rect(t, 1, 10, 12, 2, Color8(70, 90, 50))
		_outline(t)
		_add("thorn_%d" % k, t)
	# Krähe (Flügel oben / unten / Sturzflug)
	for k in 3:
		var c := _new(16, 12)
		var black := Color8(40, 40, 56)
		var sheen := Color8(80, 84, 120)
		_rect(c, 4, 5, 8, 3, black)
		_rect(c, 11, 4, 3, 3, black)          # Kopf
		_px(c, 14, 5, Color8(230, 170, 60))   # Schnabel
		_px(c, 15, 5, Color8(230, 170, 60))
		_px(c, 12, 4, Color8(255, 80, 60))    # rotes Auge
		_rect(c, 1, 6, 3, 1, black)           # Schwanz
		match k:
			0:
				_line(c, Vector2i(6, 5), Vector2i(3, 0), black)
				_line(c, Vector2i(7, 5), Vector2i(5, 1), sheen)
				_line(c, Vector2i(8, 5), Vector2i(6, 1), black)
			1:
				_line(c, Vector2i(6, 7), Vector2i(3, 11), black)
				_line(c, Vector2i(7, 7), Vector2i(5, 11), sheen)
			_:
				_rect(c, 3, 4, 7, 1, sheen)
		_outline(c)
		_add("crow_%d" % k, c)


# --- Gegenstände -----------------------------------------------------------------------------------

static func _build_items() -> void:
	# Kronkorken (4 Bilder Drehung)
	for k in 4:
		var cap := _new(12, 12)
		var wdt: float = [4.5, 3.4, 1.4, 3.4][k]
		for y in 12:
			for x in 12:
				var dx: float = (x + 0.5 - 6.0) / wdt
				var dy := (y + 0.5 - 6.0) / 4.5
				var r: float = dx * dx + dy * dy
				if r <= 1.0:
					_px(cap, x, y, Color8(240, 200, 70) if r < 0.45 else Color8(196, 140, 40))
		if k != 2:
			_px(cap, 5, 4, Color8(255, 250, 200))
			_px(cap, 6, 5, Color8(220, 60, 50))
		_outline(cap)
		_add("cap_%d" % k, cap)
	# Konservendose
	var can := _new(12, 12)
	_rect(can, 3, 2, 6, 9, Color8(180, 186, 196))
	_rect(can, 3, 4, 6, 5, Color8(220, 80, 60))
	_rect(can, 4, 5, 4, 2, Color8(250, 220, 120))
	_rect(can, 3, 2, 6, 1, Color8(230, 234, 240))
	_outline(can)
	_add("item_can", can)
	# Sprungstiefel
	var boots := _new(12, 12)
	_rect(boots, 3, 1, 4, 6, Color8(60, 140, 200))
	_rect(boots, 3, 6, 7, 2, Color8(60, 140, 200))
	_rect(boots, 3, 1, 4, 1, Color8(140, 200, 240))
	for i in 3:
		_rect(boots, 4 + (i % 2) * 2, 8 + i, 3, 1, Color8(200, 200, 210))
	_outline(boots)
	_add("item_boots", boots)
	# Raketenrucksack
	var rocket := _new(12, 12)
	_rect(rocket, 2, 1, 3, 8, Color8(200, 60, 50))
	_rect(rocket, 7, 1, 3, 8, Color8(200, 60, 50))
	_rect(rocket, 4, 3, 4, 4, Color8(130, 130, 140))
	_px(rocket, 3, 1, Color8(255, 140, 120))
	_px(rocket, 8, 1, Color8(255, 140, 120))
	_rect(rocket, 2, 9, 3, 2, Color8(255, 190, 60))
	_rect(rocket, 7, 9, 3, 2, Color8(255, 190, 60))
	_outline(rocket)
	_add("item_rocket", rocket)
	# Gasmaske
	var mask := _new(12, 12)
	_circle(mask, 6, 5, 4.2, Color8(80, 90, 80))
	_circle(mask, 4, 4, 1.4, Color8(150, 220, 230))
	_circle(mask, 8, 4, 1.4, Color8(150, 220, 230))
	_rect(mask, 5, 8, 3, 3, Color8(120, 120, 110))
	_outline(mask)
	_add("item_mask", mask)
	# Mülltonnendeckel
	var lid := _new(12, 12)
	_circle(lid, 6, 6, 5.0, Color8(150, 160, 166))
	_circle(lid, 6, 6, 3.0, Color8(186, 196, 200))
	_rect(lid, 4, 5, 4, 2, Color8(100, 106, 110))
	_outline(lid)
	_add("item_lid", lid)
	# Herzen und Schild für die Anzeige
	for full in 2:
		var hrt := _new(11, 10)
		var hc := Color8(230, 60, 70) if full == 1 else Color8(70, 54, 64)
		_circle(hrt, 3.2, 3.2, 2.6, hc)
		_circle(hrt, 7.8, 3.2, 2.6, hc)
		for y in range(3, 9):
			var half := 5 - (y - 3)
			_rect(hrt, 5 - half, y, half * 2 + 1, 1, hc)
		if full == 1:
			_px(hrt, 2, 2, Color8(255, 170, 170))
		_outline(hrt)
		_add("heart_%d" % full, hrt)


# --- Sonstiges ------------------------------------------------------------------------------------

static func _build_misc() -> void:
	# Trümmerbrocken
	for k in 3:
		var d := _new(14, 14)
		var cc: Color = [Color8(150, 140, 130), Color8(120, 110, 104), Color8(170, 90, 60)][k]
		match k:
			0:
				_circle(d, 7, 7, 5.0, cc)
				_rect(d, 3, 3, 3, 3, Color(0, 0, 0, 0))
			1:
				_rect(d, 3, 4, 8, 6, cc)
				_rect(d, 2, 6, 2, 3, cc)
			_:
				_rect(d, 2, 5, 10, 3, cc)    # Stück Stahlträger
				_rect(d, 2, 4, 10, 1, Color8(214, 120, 70))
		_px(d, 6, 6, Color8(210, 205, 196))
		_outline(d)
		_add("debris_%d" % k, d)
	# Warnzeichen
	var warn := _new(12, 12)
	for y in 10:
		var half := int(y * 0.55)
		_rect(warn, 6 - half, y + 1, half * 2 + 1, 1, Color8(250, 200, 50))
	_rect(warn, 5, 4, 2, 4, OUTLINE)
	_rect(warn, 5, 9, 2, 1, OUTLINE)
	_add("warn", warn)
	# Straßendeko: Autowrack, Busch, Laterne
	var car := _new(40, 18)
	_rect(car, 2, 8, 36, 7, Color8(150, 70, 56))
	_rect(car, 8, 3, 20, 6, Color8(150, 70, 56))
	_rect(car, 10, 4, 7, 4, Color8(60, 80, 90))
	_rect(car, 19, 4, 7, 4, Color8(60, 80, 90))
	_rect(car, 2, 8, 36, 1, Color8(196, 110, 84))
	_circle(car, 9, 15, 3.0, Color8(30, 30, 34))
	_circle(car, 31, 15, 3.0, Color8(30, 30, 34))
	_rect(car, 14, 1, 10, 3, Color8(70, 150, 70))      # Pflanzen auf dem Dach
	_px(car, 16, 0, Color8(110, 196, 96))
	_px(car, 21, 0, Color8(230, 200, 80))
	_outline(car)
	_add("car", car)
	var bush := _new(24, 14)
	_circle(bush, 7, 8, 5.5, Color8(60, 130, 64))
	_circle(bush, 15, 7, 6.5, Color8(76, 150, 70))
	_circle(bush, 13, 5, 3.0, Color8(118, 190, 96))
	_px(bush, 9, 6, Color8(230, 120, 160))
	_outline(bush)
	_add("bush", bush)
	var lamp := _new(12, 48)
	_rect(lamp, 5, 4, 2, 44, Color8(176, 92, 50))
	_rect(lamp, 5, 2, 6, 2, Color8(176, 92, 50))
	_rect(lamp, 9, 4, 2, 2, Color8(200, 190, 120))
	for y in range(10, 44, 5):
		_px(lamp, 4 + (y % 3), y, Color8(80, 160, 70))
		_px(lamp, 6, y + 1, Color8(60, 130, 64))
	_outline(lamp)
	_add("lamp", lamp)
	# Wäsche an der Leine (Gruß an die Vorlage): Trainingsjacke, Shirt, Shirt blau, Jeans
	var cloth := [["jacke", Color8(240, 242, 246), Color8(60, 118, 196)], ["shirt", Color8(244, 246, 248), Color8(214, 220, 228)],
		["shirt_blau", Color8(56, 96, 190), Color8(40, 74, 156)], ["jeans", Color8(110, 150, 206), Color8(80, 118, 176)]]
	for c: Array in cloth:
		var im := _new(14, 16)
		var c1: Color = c[1]
		var c2: Color = c[2]
		_rect(im, 6, 0, 2, 2, Color8(150, 110, 70))            # Bügel
		if c[0] == "jeans":
			_rect(im, 3, 2, 8, 3, c1)
			_rect(im, 3, 5, 3, 10, c1)
			_rect(im, 8, 5, 3, 10, c1)
			_rect(im, 4, 5, 1, 10, c2)
			_rect(im, 9, 5, 1, 10, c2)
		else:
			_rect(im, 1, 2, 12, 4, c1)                          # Ärmel
			_rect(im, 3, 2, 8, 11, c1)
			_rect(im, 9, 3, 2, 10, c2)
			if c[0] == "jacke":
				_rect(im, 3, 8, 8, 5, c2)
				_rect(im, 6, 2, 1, 11, Color8(200, 60, 60))
		_outline(im)
		_add("laundry_" + String(c[0]), im)
	# Schild für Höhenmarken
	var sign := _new(30, 14)
	_rect(sign, 0, 0, 30, 12, Color8(46, 120, 76))
	_rect(sign, 1, 1, 28, 10, Color8(58, 150, 94))
	_rect(sign, 6, 12, 2, 2, Color8(110, 116, 120))
	_rect(sign, 22, 12, 2, 2, Color8(110, 116, 120))
	_px(sign, 3, 9, Color8(80, 170, 80))
	_px(sign, 4, 10, Color8(60, 130, 64))
	_add("sign", sign)
	# kleine Partikel
	var dot := _new(2, 2)
	_rect(dot, 0, 0, 2, 2, Color.WHITE)
	_add("dot", dot)
	var leafp := _new(3, 3)
	_px(leafp, 1, 0, Color.WHITE)
	_rect(leafp, 0, 1, 3, 1, Color.WHITE)
	_px(leafp, 1, 2, Color.WHITE)
	_add("leaf", leafp)


# --- Große Texturen -----------------------------------------------------------------------------
## Stil (Vorlage Leon, 02.12.): sonnige, verlassene Großstadt im Anime-Look – heller Beton mit Moos,
## blaue Glasfenster, rostorange Rohre, üppiges Grün, Quellwolken am kräftig blauen Himmel.

const TOWER_BASES := [Color8(204, 202, 190), Color8(184, 198, 184), Color8(212, 198, 172), Color8(192, 192, 204), Color8(198, 204, 196)]
const BRICK := Color8(184, 104, 76)
const GLASS := Color8(78, 142, 206)
const GLASS_SHADE := Color8(56, 108, 170)
const GLASS_SHINE := Color8(168, 214, 248)
const GLASS_BROKEN := Color8(38, 52, 72)
const MOSS := Color8(70, 152, 74)
const MOSS_L := Color8(128, 200, 88)
const MOSS_D := Color8(40, 106, 60)
const RUST := Color8(186, 98, 52)


static func _mix(a: Color, b: Color, k: float) -> Color:
	return a.lerp(b, k)


## Laubbüschel: dunkler Körper, helle Blätter oben links (auch über die Kachelkante hinweg).
static func _bush(img: Image, cx: float, cy: float, r: float, rr: RandomNumberGenerator, wrap_h: int = 0) -> void:
	var offs := [0.0]
	if wrap_h > 0:
		offs = [0.0, float(wrap_h), -float(wrap_h)]
	for o: float in offs:
		_circle(img, cx, cy + o, r, MOSS_D)
		_circle(img, cx - r * 0.25, cy - r * 0.25 + o, r * 0.75, MOSS)
		for i in int(r * 2.0):
			var a := rr.randf() * TAU
			var d := rr.randf() * r * 0.7
			_px(img, int(cx + cos(a) * d - r * 0.3), int(cy + sin(a) * d - r * 0.35 + o), MOSS_L)


## Kachelbare Hochhäuser (senkrecht endlos): heller Beton mit Licht- und Schattenseite, Geschossbänder,
## blaue Glasfenster mit Glanz, Moos auf Simsen, Rostspuren, Ranken und Laubbüschel, abgebrochene Stellen.
static func _make_towers(w: int, h: int, far: bool, seed_k: int) -> Image:
	var img := _new(w, h)
	var r := RandomNumberGenerator.new()
	r.seed = 1000 + seed_k
	var fh := 8 if far else 16          # Geschosshöhe – teilt die Bildhöhe genau (nahtlos)
	var x := r.randi_range(0, 16)
	while x < w - 18:
		var tw := r.randi_range(22, 40) if far else r.randi_range(34, 60)
		tw = mini(tw, w - x - 2)
		var base: Color = TOWER_BASES[r.randi_range(0, TOWER_BASES.size() - 1)]
		if far and r.randf() < 0.2:
			base = BRICK
		var shade := base.darkened(0.24)
		var sw := int(tw * 0.32)
		_rect(img, x, 0, tw - sw, h, base)
		_rect(img, x + tw - sw, 0, sw, h, shade)
		_rect(img, x, 0, 1, h, base.lightened(0.3))
		var ww := 1 if far else 3
		var step := 3 if far else 5
		for fy in range(0, h, fh):
			_rect(img, x, fy, tw, 1, base.lightened(0.2))
			_rect(img, x, fy + 1, tw, 1, base.darkened(0.12))
			var wx := x + 2
			while wx + ww < x + tw - 1:
				var in_shade := wx >= x + tw - sw
				var roll := r.randf()
				if roll > 0.08:
					var g := GLASS_SHADE if in_shade else GLASS
					if roll < 0.2:
						g = GLASS_BROKEN
					_rect(img, wx, fy + 3, ww, fh - 5, g)
					if g != GLASS_BROKEN and not far:
						_px(img, wx, fy + 3, GLASS_SHINE)
						_px(img, wx + 1, fy + 4, GLASS_SHINE.lerp(g, 0.5))
				wx += step
			# Moos auf dem Sims, Rostfahnen darunter
			var mx := x
			while mx < x + tw:
				var run := r.randi_range(2, 9)
				if r.randf() < 0.45:
					_rect(img, mx, fy - 1, mini(run, x + tw - mx), 2, MOSS if r.randf() < 0.6 else MOSS_L)
				elif r.randf() < 0.25 and not far:
					var sx := mx + r.randi_range(0, 2)
					for k in r.randi_range(2, 7):
						_px(img, sx, (fy + 2 + k) % h, base.lerp(RUST, 0.55))
				mx += run
		# Ranken
		for i in r.randi_range(2, 6):
			var vx := x + r.randi_range(0, tw - 1)
			var vy := r.randi_range(0, h - 1)
			var vl := r.randi_range(16, 90 if not far else 40)
			for k in vl:
				var xx := vx + int(sin(k * 0.3 + i) * 1.5)
				_px(img, xx, (vy + k) % h, MOSS_D if k % 4 else MOSS)
				if k % 3 == 0:
					_px(img, xx + 1, (vy + k) % h, MOSS_L)
		# Laubbüschel
		if not far:
			for i in r.randi_range(2, 5):
				_bush(img, x + r.randf_range(2, tw - 2), float(r.randi_range(0, h / fh - 1) * fh), r.randf_range(3.0, 6.5), r, h)
		# abgebrochene Stellen
		if r.randf() < 0.5:
			var hy := r.randi_range(0, h - 30)
			var hx := x + (0 if r.randf() < 0.5 else tw - 8)
			_rect(img, hx, hy, r.randi_range(4, 9), r.randi_range(6, 18), Color(0, 0, 0, 0))
		x += tw + (r.randi_range(16, 44) if far else r.randi_range(56, 120))
	return img


## Ferne Skyline mit abgebrochenen Spitzen (nicht senkrecht kachelbar): versinkt beim Klettern langsam.
static func _make_skyline() -> Image:
	var w := 512
	var h := 200
	var img := _new(w, h)
	var r := RandomNumberGenerator.new()
	r.seed = 3131
	var x := 0
	while x < w:
		var tw := r.randi_range(18, 46)
		var top := r.randi_range(10, 120)
		var base: Color = TOWER_BASES[r.randi_range(0, TOWER_BASES.size() - 1)]
		var shade := base.darkened(0.2)
		for xx in range(x, mini(x + tw, w)):
			# zerklüftete Oberkante: Stufen und Bruchkanten
			var t := top + (r.randi_range(0, 4) if (xx - x) % 6 < 3 else 0)
			if (xx - x) > tw * 0.6 and r.randf() < 0.3:
				t += r.randi_range(2, 10)
			for yy in range(t, h):
				_px(img, xx, yy, shade if xx > x + tw * 0.68 else base)
		for fy in range(top + 4, h, 6):
			for wx in range(x + 2, x + tw - 2, 3):
				if r.randf() < 0.8:
					_px(img, wx, fy, GLASS_SHADE if wx > x + tw * 0.68 else GLASS)
		if r.randf() < 0.35:
			_rect(img, x + tw / 2, top - r.randi_range(6, 16), 1, 16, base.darkened(0.3))   # Antenne
		for i in r.randi_range(1, 3):
			_circle(img, x + r.randf_range(2, tw - 2), top + r.randf_range(0, 3), r.randf_range(2.0, 4.5), MOSS)
		x += tw + r.randi_range(2, 12)
	return img


## Quellwolken (waagerecht kachelbar): flache Unterkante, weiße Kuppen, blaugraue Schattenseite unten.
static func _make_clouds() -> Image:
	var w := 512
	var h := 170
	var img := _new(w, h)
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var white := Color8(255, 255, 255)
	var shade := Color8(208, 224, 244)
	var shade2 := Color8(184, 204, 232)
	for c in 3:
		var cx := 60.0 + c * 170.0 + r.randf_range(-20, 20)
		var base_y := r.randf_range(110, 150)
		var span := r.randf_range(80, 140)
		var puffs: Array[Vector3] = []
		for i in 9:
			var k := float(i) / 8.0
			var rad := r.randf_range(12, 26) * (1.0 - absf(k - 0.5) * 0.9)
			var px := cx - span * 0.5 + k * span
			puffs.append(Vector3(px, base_y - rad * 0.6 - r.randf_range(0, 14) * (1.0 - absf(k - 0.5) * 1.6), rad))
		puffs.append(Vector3(cx + r.randf_range(-15, 15), base_y - 46, r.randf_range(22, 30)))
		for dx in [-w, 0, w]:
			for p: Vector3 in puffs:
				for y in range(int(p.y - p.z), int(minf(p.y + p.z, base_y)) + 1):
					for xx in range(int(p.x - p.z) + dx, int(p.x + p.z) + 1 + dx):
						var ddx: float = xx - dx + 0.5 - p.x
						var ddy := y + 0.5 - p.y
						if ddx * ddx + ddy * ddy <= p.z * p.z and xx >= 0 and xx < w:
							var lower := (y - (p.y - p.z * 0.1)) / maxf(p.z, 1.0)
							var col := white
							if y > base_y - 7:
								col = shade2
							elif lower > 0.35:
								col = shade
							var cur := img.get_pixel(xx, y)
							if cur.a < 0.5 or col == white:
								img.set_pixel(xx, y, col)
	return img


## Fassade am Rand des Spielfelds (40 × 384, senkrecht kachelbar): heller Beton, blaue Fenster,
## rostiges Fallrohr, Klimageräte, Leiterstücke, Rostspuren und üppiges Grün.
static func _make_facade(right: bool) -> Image:
	var w := 40
	var h := 384
	var img := _new(w, h)
	var r := RandomNumberGenerator.new()
	r.seed = 77 if right else 55
	var conc := Color8(212, 204, 188)
	_rect(img, 0, 0, w, h, conc)
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if r.randf() < 0.14:
				_px(img, x, y + r.randi_range(0, 1), conc.darkened(r.randf_range(0.04, 0.12)))
	# zur Spielfeldseite hin (rechts) leicht schattiert
	for x in range(30, w):
		for y in h:
			img.set_pixel(x, y, img.get_pixel(x, y).darkened((x - 30) * 0.03))
	var floor_h := 32
	for fy in range(0, h, floor_h):
		_rect(img, 0, fy, w, 2, conc.lightened(0.15))
		_rect(img, 0, fy + 2, w, 1, conc.darkened(0.25))
		for wx in [3, 17]:
			var broken := r.randf() < 0.25
			_rect(img, wx, fy + 8, 11, 15, Color8(150, 140, 126))
			_rect(img, wx + 1, fy + 9, 9, 13, GLASS_BROKEN if broken else GLASS)
			if not broken:
				_rect(img, wx + 1, fy + 9, 9, 1, GLASS_SHINE)
				_line(img, Vector2i(wx + 2, fy + 20), Vector2i(wx + 7, fy + 11), GLASS_SHINE.lerp(GLASS, 0.4))
				_rect(img, wx + 5, fy + 9, 1, 13, Color8(150, 140, 126))
			_rect(img, wx - 1, fy + 23, 13, 2, conc.lightened(0.2))
			for k in r.randi_range(2, 8):
				_px(img, wx + r.randi_range(1, 9), fy + 25 + k, conc.lerp(RUST, 0.45))
		if r.randf() < 0.3:
			var ax := r.randi_range(2, 18)
			_rect(img, ax, fy + 25, 10, 6, Color8(220, 222, 216))
			_rect(img, ax + 2, fy + 26, 6, 3, Color8(150, 154, 150))
			_px(img, ax + 9, fy + 31, RUST)
	# rostiges Fallrohr nahe der Spielfeldkante, mit Schellen
	_rect(img, 33, 0, 3, h, RUST)
	_rect(img, 33, 0, 1, h, Color8(226, 140, 82))
	_rect(img, 35, 0, 1, h, Color8(130, 64, 36))
	for y in range(10, h, 48):
		_rect(img, 32, y, 5, 2, Color8(110, 60, 40))
	# Leiterstück
	var ly := r.randi_range(0, h - 100)
	for y in range(ly, ly + 90):
		_px(img, 26, y, Color8(150, 82, 48))
		_px(img, 30, y, Color8(150, 82, 48))
		if (y - ly) % 6 == 0:
			_rect(img, 26, y, 5, 1, Color8(176, 96, 56))
	# Efeu-Bahnen und Büsche
	for i in 6:
		var vx := r.randi_range(0, w - 1)
		var vy := r.randi_range(0, h - 1)
		var vl := r.randi_range(50, 170)
		for k in vl:
			var yy := (vy + k) % h
			var xx := vx + int(sin(k * 0.12 + i) * 5.0)
			for d in range(-2, 3):
				if r.randf() < 0.5:
					_px(img, clampi(xx + d, 0, w - 1), yy, MOSS if r.randf() < 0.55 else (MOSS_L if r.randf() < 0.6 else MOSS_D))
	for i in 7:
		_bush(img, r.randf_range(0, w), float(r.randi_range(0, h / floor_h - 1) * floor_h + 1), r.randf_range(3.5, 7.0), r, h)
	if right:
		img.flip_x()
	return img


static func _make_stars() -> Image:
	var img := _new(128, 128)
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for i in 70:
		var c := Color(1, 1, 1, r.randf_range(0.3, 1.0))
		_px(img, r.randi_range(0, 127), r.randi_range(0, 127), c)
	return img


## Dunkelheit mit weichem Lichtkreis in der Mitte (Stromausfall).
static func _make_light_hole() -> Image:
	var n := 128
	var img := _new(n, n)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			var a := clampf((d - 0.45) / 0.55, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(0.01, 0.01, 0.03, a * 0.96))
	return img
