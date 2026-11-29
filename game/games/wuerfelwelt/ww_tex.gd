class_name WWTex
extends RefCounted
## Eigene Blocktexturen von Würfelwelt: 16×16-Pixelkunst, komplett im Code erzeugt (keine fremden
## Assets). Eigene Paletten und Muster (geschichteter Stein, Gras mit Halmen, gestrickte Wolle,
## Kristallerz …). Alle Texturen liegen als Ebenen in einem Texture2DArray; die Reihenfolge in NAMES
## bestimmt die Ebene. Ausgabe ist deterministisch (fester Zufallswert je Textur).

const S := 16

const NAMES := [
	"unbekannt", "grundgestein", "stein", "pflasterstein", "erde", "gras_oben", "gras_seite", "sand", "kies", "ton",
	"sandstein_oben", "sandstein_seite", "schnee", "schneegras_seite",
	"eiche_rinde", "eiche_ringe", "birke_rinde", "birke_ringe", "tanne_rinde", "tanne_ringe",
	"eiche_laub", "birke_laub", "tanne_nadeln", "eiche_bretter", "birke_bretter", "tanne_bretter",
	"kohleerz", "eisenerz", "golderz", "kristallerz", "eisenblock", "goldblock", "kristallblock", "kohleblock",
	"glas", "ziegel", "steinziegel", "werkbank_oben", "werkbank_seite", "werkbank_vorne",
	"ofen_vorne", "ofen_vorne_an", "ofen_seite", "ofen_oben", "truhe_vorne", "truhe_seite", "truhe_oben",
	"heu_oben", "heu_seite", "acker_trocken", "acker_feucht", "fackel",
	"grasbueschel", "mohn", "loewenzahn", "kornblume", "eiche_setzling", "birke_setzling", "tanne_setzling", "trockenbusch",
	"weizen_0", "weizen_1", "weizen_2", "weizen_3", "karotte_0", "karotte_1", "karotte_2", "karotte_3",
	"wasser", "wolle_weiss", "wolle_grau", "wolle_braun", "wolle_schwarz", "wolle_rot", "wolle_gelb", "wolle_blau",
	"riss_0", "riss_1", "riss_2", "riss_3", "riss_4", "riss_5", "riss_6", "riss_7", "riss_8", "riss_9",
]

const WOOL_COLORS := {
	"weiss": Color8(236, 233, 224), "grau": Color8(150, 153, 158), "braun": Color8(122, 86, 56),
	"schwarz": Color8(50, 47, 54), "rot": Color8(184, 58, 53), "gelb": Color8(232, 194, 74), "blau": Color8(58, 93, 184),
}

static var _index := {}
static var images: Array[Image] = []
static var array: Texture2DArray
static var avg_colors := PackedColorArray()   ## Durchschnittsfarbe je Ebene (Partikel)


static func layer(name: String) -> int:
	if _index.is_empty():
		for i in NAMES.size():
			_index[NAMES[i]] = i
	return int(_index.get(name, 0))


static func crack_layer(stage: int) -> int:
	return layer("riss_%d" % clampi(stage, 0, 9))


## Erzeugt alle Bilder und das Texture2DArray (einmal, im Hauptthread).
static func build() -> void:
	if array != null:
		return
	images.clear()
	avg_colors.clear()
	var cracks := _cracks()
	for i in NAMES.size():
		var n: String = NAMES[i]
		var img: Image
		if n.begins_with("riss_"):
			img = cracks[int(n.substr(5))]
		else:
			img = make(n)
		avg_colors.append(_average(img))
		images.append(img)
	var mipped: Array[Image] = []
	for img in images:
		var m := img.duplicate() as Image
		m.generate_mipmaps()
		mipped.append(m)
	array = Texture2DArray.new()
	array.create_from_images(mipped)


static func make(n: String) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n) & 0x7fffffff
	if n.begins_with("wolle_"):
		return _wool(rng, WOOL_COLORS[n.substr(6)])
	match n:
		"grundgestein": return _bedrock(rng)
		"stein": return _stone(rng)
		"pflasterstein": return _cobble(rng)
		"erde": return _dirt(rng)
		"gras_oben": return _grass_top(rng)
		"gras_seite": return _grass_side(rng, false)
		"sand": return _sand(rng)
		"kies": return _gravel(rng)
		"ton": return _clay(rng)
		"sandstein_oben": return _sandstone_top(rng)
		"sandstein_seite": return _sandstone_side(rng)
		"schnee": return _snow(rng)
		"schneegras_seite": return _grass_side(rng, true)
		"eiche_rinde": return _bark(rng, [C(94, 67, 41), C(74, 52, 32), C(115, 82, 55), C(58, 40, 25)], 0)
		"birke_rinde": return _bark(rng, [C(232, 228, 218), C(211, 206, 194), C(242, 240, 233), C(58, 53, 48)], 1)
		"tanne_rinde": return _bark(rng, [C(75, 50, 33), C(59, 39, 25), C(92, 61, 40), C(44, 28, 18)], 2)
		"eiche_ringe": return _rings(rng, [C(176, 138, 90), C(156, 119, 74), C(196, 156, 104)], C(94, 67, 41))
		"birke_ringe": return _rings(rng, [C(216, 196, 154), C(198, 176, 132), C(230, 214, 176)], C(222, 218, 208))
		"tanne_ringe": return _rings(rng, [C(142, 107, 69), C(122, 90, 56), C(160, 124, 82)], C(75, 50, 33))
		"eiche_laub": return _leaves(rng, [C(47, 110, 42), C(60, 138, 52), C(79, 165, 68), C(36, 88, 33)], 0.13)
		"birke_laub": return _leaves(rng, [C(92, 145, 57), C(111, 168, 69), C(134, 189, 85), C(74, 122, 46)], 0.16)
		"tanne_nadeln": return _needles(rng)
		"eiche_bretter": return _planks(rng, [C(180, 135, 79), C(160, 118, 69), C(198, 152, 96)], C(124, 88, 50))
		"birke_bretter": return _planks(rng, [C(224, 203, 152), C(205, 182, 131), C(235, 217, 170)], C(168, 146, 95))
		"tanne_bretter": return _planks(rng, [C(126, 86, 52), C(107, 71, 42), C(143, 100, 64)], C(78, 52, 32))
		"kohleerz": return _ore(rng, [C(34, 34, 38), C(60, 60, 66), C(20, 20, 23)], 6, false)
		"eisenerz": return _ore(rng, [C(200, 149, 106), C(224, 176, 138), C(156, 107, 72)], 5, false)
		"golderz": return _ore(rng, [C(242, 200, 50), C(255, 225, 112), C(199, 154, 30)], 4, false)
		"kristallerz": return _ore(rng, [C(95, 224, 232), C(176, 244, 248), C(58, 167, 201)], 4, true)
		"eisenblock": return _metal(rng, [C(216, 220, 224), C(240, 242, 245), C(169, 174, 180), C(191, 196, 202)])
		"goldblock": return _metal(rng, [C(245, 206, 58), C(255, 228, 120), C(212, 166, 35), C(230, 186, 46)])
		"kristallblock": return _crystal_block(rng)
		"kohleblock": return _coal_block(rng)
		"glas": return _glass(rng)
		"ziegel": return _bricks(rng)
		"steinziegel": return _stone_bricks(rng)
		"werkbank_oben": return _workbench_top(rng)
		"werkbank_seite": return _workbench_side(rng)
		"werkbank_vorne": return _workbench_front(rng)
		"ofen_vorne": return _furnace_front(rng, false)
		"ofen_vorne_an": return _furnace_front(rng, true)
		"ofen_seite": return _furnace_side(rng)
		"ofen_oben": return _furnace_top(rng)
		"truhe_vorne": return _chest(rng, 0)
		"truhe_seite": return _chest(rng, 1)
		"truhe_oben": return _chest(rng, 2)
		"heu_oben": return _hay_top(rng)
		"heu_seite": return _hay_side(rng)
		"acker_trocken": return _farmland(rng, false)
		"acker_feucht": return _farmland(rng, true)
		"fackel": return _torch()
		"grasbueschel": return _tall_grass(rng)
		"mohn": return _flower(rng, C(214, 48, 49), C(150, 24, 30), C(40, 30, 30))
		"loewenzahn": return _flower(rng, C(250, 210, 50), C(214, 160, 20), C(240, 160, 30))
		"kornblume": return _flower(rng, C(76, 118, 232), C(48, 78, 180), C(230, 230, 255))
		"eiche_setzling": return _sapling(rng, [C(60, 138, 52), C(47, 110, 42), C(79, 165, 68)], C(94, 67, 41))
		"birke_setzling": return _sapling(rng, [C(111, 168, 69), C(92, 145, 57), C(134, 189, 85)], C(220, 216, 206))
		"tanne_setzling": return _spruce_sapling(rng)
		"trockenbusch": return _dead_bush(rng)
		"weizen_0", "weizen_1", "weizen_2", "weizen_3": return _wheat(rng, int(n.substr(7)))
		"karotte_0", "karotte_1", "karotte_2", "karotte_3": return _carrot(rng, int(n.substr(8)))
		"wasser": return _water(rng)
	return _unknown()


# --- Hilfen ---------------------------------------------------------------------------------

static func C(r: int, g: int, b: int, a: int = 255) -> Color:
	return Color8(r, g, b, a)


static func _new() -> Image:
	return Image.create_empty(S, S, false, Image.FORMAT_RGBA8)


static func _put(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(posmod(x, S), posmod(y, S), c)


static func _pick(rng: RandomNumberGenerator, cols: Array, weights: Array) -> Color:
	var t := rng.randf() * float(weights.reduce(func(a, b): return a + b, 0.0))
	for i in cols.size():
		t -= float(weights[i])
		if t <= 0.0:
			return cols[i]
	return cols[cols.size() - 1]


static func _speckle(img: Image, rng: RandomNumberGenerator, cols: Array, weights: Array) -> void:
	for y in S:
		for x in S:
			img.set_pixel(x, y, _pick(rng, cols, weights))


static func _dark(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, c.a)


static func _mixc(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, t)


static func _average(img: Image) -> Color:
	var sum := Vector3.ZERO
	var n := 0
	for y in S:
		for x in S:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				sum += Vector3(c.r, c.g, c.b)
				n += 1
	if n == 0:
		return Color(0.5, 0.5, 0.5)
	sum /= n
	return Color(sum.x, sum.y, sum.z)


## Kleines Pixelbild aus Text: jedes Zeichen wird über pal auf eine Farbe abgebildet ("." = leer).
static func ascii(rows: Array, pal: Dictionary) -> Image:
	var img := _new()
	for y in mini(rows.size(), S):
		var row: String = rows[y]
		for x in mini(row.length(), S):
			var ch := row[x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch])
	return img


## Schwache Bänder/Wellen als Helligkeitsverlauf
static func _band(x: int, y: int, fx: float, fy: float, phase: float) -> float:
	return sin(x * fx + y * fy + phase)


# --- Natur ----------------------------------------------------------------------------------

static func _unknown() -> Image:
	var img := _new()
	for y in S:
		for x in S:
			img.set_pixel(x, y, C(200, 40, 200) if ((x >> 2) + (y >> 2)) % 2 == 0 else C(30, 20, 30))
	return img


static func _bedrock(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	_speckle(img, rng, [C(46, 47, 51), C(69, 71, 76), C(30, 31, 34), C(88, 90, 96)], [5, 3, 3, 1])
	for i in 5:  # Risse
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		for k in rng.randi_range(3, 6):
			_put(img, x, y, C(18, 18, 20))
			x += rng.randi_range(-1, 1)
			y += 1
	return img


static func _stone(rng: RandomNumberGenerator) -> Image:
	# Geschichteter Stein: ruhige waagerechte Bänder, kurze dunkle Adern, helle Splitter
	var img := _new()
	var pal := [C(94, 99, 104), C(106, 111, 116), C(118, 123, 128), C(130, 135, 140)]
	var ph := rng.randf() * TAU
	for y in S:
		for x in S:
			var v := 1.5 + 0.9 * _band(x, y, 0.25, 1.15, ph + 0.6 * sin(x * 0.7)) + rng.randf_range(-0.7, 0.7)
			img.set_pixel(x, y, pal[clampi(int(round(v)), 0, 3)])
	for i in 7:
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		for k in rng.randi_range(2, 4):
			_put(img, x + k, y, C(82, 86, 91))
	for i in 5:
		_put(img, rng.randi_range(0, 15), rng.randi_range(0, 15), C(148, 152, 158))
	return img


## Zellen um zufällige Punkte (für Pflaster und Kies). Gibt je Pixel die nächste Zelle zurück.
static func _cells(rng: RandomNumberGenerator, count: int) -> Array:
	var pts := []
	for i in count:
		pts.append(Vector2(rng.randf() * S, rng.randf() * S))
	var owner := []
	var edge := []
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5)
			var best := 1e9
			var second := 1e9
			var bi := 0
			for i in pts.size():
				for ox in [-S, 0, S]:
					for oy in [-S, 0, S]:
						var d := p.distance_to(pts[i] + Vector2(ox, oy))
						if d < best:
							second = best
							best = d
							bi = i
						elif d < second:
							second = d
			owner.append(bi)
			edge.append(second - best)
	return [owner, edge, pts]


static func _cobble(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var cells := _cells(rng, 9)
	var shades := []
	for i in 9:
		shades.append([C(125, 129, 134), C(144, 148, 153), C(108, 112, 117), C(133, 128, 122)][rng.randi_range(0, 3)])
	for y in S:
		for x in S:
			var i := y * S + x
			var e: float = cells[1][i]
			var c: Color = shades[cells[0][i]]
			if e < 0.9:
				c = C(70, 73, 77)
			elif e < 1.8:
				c = _dark(c, 0.86)
			elif rng.randf() < 0.18:
				c = _dark(c, 1.08)
			img.set_pixel(x, y, c)
	return img


static func _dirt(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	_speckle(img, rng, [C(122, 82, 51), C(106, 70, 43), C(140, 98, 63), C(92, 60, 36)], [6, 4, 3, 1])
	for i in 6:  # Klumpen
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		_put(img, x, y, C(86, 56, 34))
		_put(img, x + 1, y, C(86, 56, 34))
		_put(img, x, y - 1, C(150, 108, 72))
	for i in 3:  # Kiesel
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		_put(img, x, y, C(168, 139, 110))
		_put(img, x, y + 1, C(110, 86, 64))
	return img


static func _grass_top(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	_speckle(img, rng, [C(87, 163, 58), C(74, 146, 50), C(102, 180, 68), C(62, 128, 44)], [6, 4, 3, 2])
	for i in 14:  # Halme: kurze helle Striche nach oben
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		_put(img, x, y, C(126, 200, 82))
		_put(img, x, y + 1, C(108, 186, 72))
	for i in 6:
		_put(img, rng.randi_range(0, 15), rng.randi_range(0, 15), C(52, 112, 38))
	_put(img, rng.randi_range(2, 13), rng.randi_range(2, 13), C(244, 233, 168))  # kleine Blüte
	return img


static func _grass_side(rng: RandomNumberGenerator, snow: bool) -> Image:
	var img := _dirt(rng)
	var top := [C(87, 163, 58), C(74, 146, 50), C(102, 180, 68)]
	if snow:
		top = [C(244, 248, 251), C(227, 236, 243), C(255, 255, 255)]
	for x in S:
		var depth := 3 + (1 if rng.randf() < 0.5 else 0) + (2 if rng.randf() < 0.22 else 0)
		for y in depth:
			img.set_pixel(x, y, top[rng.randi_range(0, 2)])
		img.set_pixel(x, depth, _dark(top[0], 0.78) if not snow else C(213, 225, 234))
	return img


static func _sand(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	_speckle(img, rng, [C(227, 212, 154), C(214, 196, 135), C(237, 224, 174), C(201, 181, 122)], [6, 4, 3, 1])
	var ph := rng.randf() * TAU
	for y in S:
		for x in S:
			if _band(x, y, 0.6, 0.9, ph) > 0.93:
				img.set_pixel(x, y, C(243, 233, 190))
	return img


static func _gravel(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var cells := _cells(rng, 14)
	var shades := []
	for i in 14:
		shades.append([C(138, 133, 128), C(111, 106, 102), C(161, 156, 150), C(125, 112, 100), C(150, 140, 126)][rng.randi_range(0, 4)])
	for y in S:
		for x in S:
			var i := y * S + x
			var c: Color = shades[cells[0][i]]
			if cells[1][i] < 0.8:
				c = C(84, 80, 77)
			img.set_pixel(x, y, c)
	return img


static func _clay(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var ph := rng.randf() * TAU
	for y in S:
		for x in S:
			var v := _band(x, y, 0.15, 0.8, ph) * 0.5 + rng.randf_range(-0.4, 0.4)
			img.set_pixel(x, y, C(157, 164, 179) if v < 0.1 else (C(146, 153, 168) if v < 0.5 else C(171, 178, 192)))
	return img


static func _sandstone_top(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	_speckle(img, rng, [C(217, 198, 142), C(205, 184, 126), C(228, 212, 160)], [6, 3, 2])
	return img


static func _sandstone_side(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	_speckle(img, rng, [C(217, 198, 142), C(205, 184, 126), C(228, 212, 160)], [6, 3, 2])
	for x in S:
		img.set_pixel(x, 0, C(232, 216, 165))
		img.set_pixel(x, 1, C(230, 214, 162))
		img.set_pixel(x, 3, C(178, 156, 104))
		img.set_pixel(x, 11, C(190, 168, 114))
		img.set_pixel(x, 15, C(170, 148, 98))
		if (x + 2) % 5 == 0:
			img.set_pixel(x, 7, C(195, 173, 118))
	return img


static func _snow(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	_speckle(img, rng, [C(244, 248, 251), C(232, 240, 246), C(255, 255, 255), C(213, 225, 234)], [6, 3, 3, 1])
	return img


static func _bark(rng: RandomNumberGenerator, p: Array, kind: int) -> Image:
	var img := _new()
	if kind == 1:  # Birke: hell mit dunklen Querstrichen
		_speckle(img, rng, [p[0], p[1], p[2]], [5, 3, 2])
		for i in 7:
			var x := rng.randi_range(0, 15)
			var y := rng.randi_range(0, 15)
			for k in rng.randi_range(2, 5):
				_put(img, x + k, y, p[3])
			if rng.randf() < 0.5:
				_put(img, x + 1, y + 1, _dark(p[3], 1.4))
		return img
	# Eiche/Tanne: senkrechte Furchen
	var groove := []
	for x in S:
		groove.append(rng.randf() < 0.35)
	for y in S:
		var off := int(round(sin(y * 0.55 + rng.randf() * 0.3) * 0.8))
		for x in S:
			var g: bool = groove[posmod(x + off, S)]
			var c: Color = p[3] if g else _pick(rng, [p[0], p[1], p[2]], [5, 3, 2])
			if kind == 2 and not g and (y + x * 3) % 7 == 0:
				c = p[2]
			img.set_pixel(x, y, c)
	return img


static func _rings(rng: RandomNumberGenerator, p: Array, bark: Color) -> Image:
	var img := _new()
	var cx := 7.5 + rng.randf_range(-0.6, 0.6)
	var cy := 7.5 + rng.randf_range(-0.6, 0.6)
	for y in S:
		for x in S:
			var d := Vector2(x - cx, y - cy).length() + rng.randf_range(-0.3, 0.3)
			var r := int(d) % 3
			img.set_pixel(x, y, p[2] if r == 0 else (p[0] if r == 1 else p[1]))
			if x == 0 or y == 0 or x == 15 or y == 15:
				img.set_pixel(x, y, bark)
	img.set_pixel(int(cx), int(cy), _dark(p[1], 0.8))
	return img


static func _leaves(rng: RandomNumberGenerator, p: Array, holes: float) -> Image:
	var img := _new()
	for y in S:
		for x in S:
			if rng.randf() < holes:
				continue
			img.set_pixel(x, y, _pick(rng, [p[0], p[1], p[2], p[3]], [5, 4, 2, 2]))
	for i in 10:  # Blattbüschel mit Glanzlicht oben links
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		_put(img, x, y, p[2])
		_put(img, x + 1, y, p[1])
		_put(img, x, y + 1, p[1])
		_put(img, x + 1, y + 1, p[3])
	return img


static func _needles(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var p := [C(46, 94, 62), C(35, 74, 49), C(59, 115, 80), C(28, 58, 40)]
	for y in S:
		for x in S:
			if rng.randf() < 0.16:
				continue
			# diagonale Nadelreihen
			var c: Color = p[0] if (x + y * 2) % 4 != 0 else p[2]
			if rng.randf() < 0.25:
				c = p[1]
			if rng.randf() < 0.08:
				c = p[3]
			img.set_pixel(x, y, c)
	return img


static func _planks(rng: RandomNumberGenerator, p: Array, seam: Color) -> Image:
	# Vier Bretter à 4 Pixel, versetzte Stoßfugen, Maserung und Nagelköpfe
	var img := _new()
	for b in 4:
		var y0 := b * 4
		var joint := (b * 7 + rng.randi_range(2, 5)) % 16
		for y in range(y0, y0 + 4):
			for x in S:
				var c: Color = _pick(rng, [p[0], p[1], p[2]], [6, 2, 2])
				if y == y0 + 3:
					c = seam
				elif x == joint:
					c = seam
				img.set_pixel(x, y, c)
		for k in 2:  # Maserung
			var gx := rng.randi_range(0, 12)
			for i in rng.randi_range(2, 4):
				_put(img, gx + i, y0 + 1 + k, _dark(p[0], 0.86))
		_put(img, joint + 1, y0 + 1, _dark(seam, 0.75))  # Nagel
		_put(img, joint - 2, y0 + 1, _dark(seam, 0.75))
	return img


static func _ore(rng: RandomNumberGenerator, p: Array, clusters: int, crystal: bool) -> Image:
	var img := _stone(rng)
	for i in clusters:
		var x := rng.randi_range(1, 14)
		var y := rng.randi_range(1, 14)
		if crystal:  # spitze Splitter, diagonal
			var len := rng.randi_range(2, 3)
			for k in len:
				_put(img, x + k, y - k, p[0])
				_put(img, x + k + 1, y - k, p[2])
			_put(img, x + len - 1, y - len + 1, p[1])
			_put(img, x, y + 1, C(176, 124, 240))
		else:
			var pts := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
			for q in pts:
				if rng.randf() < 0.8:
					_put(img, x + q.x, y + q.y, p[0])
			_put(img, x, y, p[1])
			_put(img, x + 1, y + 1, p[2])
			if rng.randf() < 0.5:
				_put(img, x + 2, y + 1, p[0])
	return img


static func _metal(rng: RandomNumberGenerator, p: Array) -> Image:
	var img := _new()
	for y in S:
		for x in S:
			var c: Color = p[0]
			if x == 0 or y == 0:
				c = p[1]
			elif x == 15 or y == 15:
				c = p[2]
			elif (x == 7 or y == 7):
				c = p[3]
			elif (x + y) % 9 == 0:
				c = _mixc(p[0], p[1], 0.5)
			img.set_pixel(x, y, c)
	for q in [Vector2i(2, 2), Vector2i(12, 2), Vector2i(2, 12), Vector2i(12, 12)]:  # Nieten
		img.set_pixel(q.x, q.y, p[1])
		img.set_pixel(q.x + 1, q.y + 1, p[2])
		img.set_pixel(q.x + 1, q.y, p[3])
	return img


static func _crystal_block(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var p := [C(107, 227, 238), C(168, 245, 250), C(63, 178, 208), C(140, 120, 240)]
	for y in S:
		for x in S:
			var f := (x + y) % 8
			var g := (x - y + 16) % 8
			var c: Color = p[0]
			if f == 0 or g == 0:
				c = p[2]
			elif f == 1 and g < 4:
				c = p[1]
			elif (x * 7 + y * 3) % 23 == 0:
				c = p[3]
			img.set_pixel(x, y, c)
	img.set_pixel(4, 3, C(255, 255, 255))
	img.set_pixel(11, 10, C(255, 255, 255))
	return img


static func _coal_block(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	_speckle(img, rng, [C(30, 30, 34), C(40, 40, 45), C(22, 22, 25)], [5, 3, 2])
	for i in 8:
		_put(img, rng.randi_range(0, 15), rng.randi_range(0, 15), C(92, 92, 104))
	return img


static func _glass(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var frame := C(207, 233, 242)
	var dark := C(150, 190, 206)
	for i in S:
		img.set_pixel(i, 0, frame)
		img.set_pixel(0, i, frame)
		img.set_pixel(i, 15, dark)
		img.set_pixel(15, i, dark)
	for k in 4:  # Glanzstreifen
		img.set_pixel(3 + k, 6 - k, C(232, 247, 252))
		img.set_pixel(9 + k, 12 - k, C(232, 247, 252))
	img.set_pixel(10, 4, C(232, 247, 252))
	return img


static func _bricks(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var mortar := C(201, 185, 166)
	for row in 4:
		var y0 := row * 4
		var off := 0 if row % 2 == 0 else 4
		var shade := []
		for b in 3:
			shade.append([C(168, 84, 63), C(147, 71, 58), C(182, 96, 72)][rng.randi_range(0, 2)])
		for y in range(y0, y0 + 4):
			for x in S:
				var c: Color = shade[posmod(x + off, 16) / 8]
				if y == y0 + 3 or posmod(x + off, 8) == 0:
					c = mortar
				elif rng.randf() < 0.12:
					c = _dark(c, 0.88)
				img.set_pixel(x, y, c)
	return img


static func _stone_bricks(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	for row in 2:
		var y0 := row * 8
		var off := 0 if row == 0 else 4
		for y in range(y0, y0 + 8):
			for x in S:
				var lx := posmod(x + off, 8)
				var ly := y - y0
				var c := C(127, 132, 137) if rng.randf() < 0.7 else C(116, 121, 126)
				if ly == 0 or lx == 0:
					c = C(150, 155, 160)
				if ly == 7 or lx == 7:
					c = C(85, 89, 93)
				img.set_pixel(x, y, c)
	return img


# --- Gebaute Blöcke ---------------------------------------------------------------------------

static func _workbench_top(rng: RandomNumberGenerator) -> Image:
	var img := _planks(rng, [C(186, 140, 84), C(166, 123, 72), C(204, 158, 100)], C(124, 88, 50))
	for i in S:  # dunkler Rahmen
		for k in [0, 15]:
			img.set_pixel(i, k, C(98, 68, 40))
			img.set_pixel(k, i, C(98, 68, 40))
	# Hammer (grauer Kopf, Stiel) und Säge (Zähne)
	for k in 6:
		img.set_pixel(4 + k, 10 - k, C(110, 74, 44))
	for q in [Vector2i(8, 3), Vector2i(9, 3), Vector2i(10, 3), Vector2i(9, 4), Vector2i(10, 4), Vector2i(11, 4), Vector2i(10, 2)]:
		img.set_pixel(q.x, q.y, C(160, 166, 172))
	for k in 7:
		img.set_pixel(3 + k, 12, C(196, 200, 206))
		if k % 2 == 0:
			img.set_pixel(3 + k, 13, C(140, 146, 152))
	img.set_pixel(11, 12, C(110, 74, 44))
	img.set_pixel(12, 12, C(110, 74, 44))
	return img


static func _workbench_side(rng: RandomNumberGenerator) -> Image:
	var img := _planks(rng, [C(180, 135, 79), C(160, 118, 69), C(198, 152, 96)], C(124, 88, 50))
	for x in S:
		img.set_pixel(x, 0, C(98, 68, 40))
		img.set_pixel(x, 1, C(150, 108, 62))
	for y in range(3, 12):  # hängende Zange
		img.set_pixel(5, y, C(120, 124, 130))
		img.set_pixel(7, y, C(120, 124, 130))
	img.set_pixel(6, 3, C(150, 154, 160))
	for y in range(4, 11):  # Lineal
		img.set_pixel(11, y, C(222, 196, 120))
		if y % 2 == 0:
			img.set_pixel(12, y, C(160, 120, 60))
	return img


static func _workbench_front(rng: RandomNumberGenerator) -> Image:
	var img := _planks(rng, [C(180, 135, 79), C(160, 118, 69), C(198, 152, 96)], C(124, 88, 50))
	for x in S:
		img.set_pixel(x, 0, C(98, 68, 40))
		img.set_pixel(x, 1, C(150, 108, 62))
	for d in 2:  # zwei Schubladen mit Knauf
		var y0 := 4 + d * 6
		for x in range(2, 14):
			img.set_pixel(x, y0, C(98, 68, 40))
			img.set_pixel(x, y0 + 4, C(98, 68, 40))
		for y in range(y0, y0 + 5):
			img.set_pixel(2, y, C(98, 68, 40))
			img.set_pixel(13, y, C(98, 68, 40))
		img.set_pixel(7, y0 + 2, C(220, 190, 90))
		img.set_pixel(8, y0 + 2, C(170, 140, 60))
	return img


static func _furnace_side(rng: RandomNumberGenerator) -> Image:
	return _stone_bricks(rng)


static func _furnace_top(rng: RandomNumberGenerator) -> Image:
	var img := _stone(rng)
	for y in range(5, 11):
		for x in range(5, 11):
			img.set_pixel(x, y, C(70, 72, 76) if (x + y) % 2 == 0 else C(58, 60, 64))
	return img


static func _furnace_front(rng: RandomNumberGenerator, lit: bool) -> Image:
	var img := _stone_bricks(rng)
	# Bogenöffnung unten mittig
	for y in range(7, 14):
		for x in range(3, 13):
			var inside := y >= 9 or (y == 8 and x >= 4 and x <= 11) or (y == 7 and x >= 5 and x <= 10)
			if not inside:
				continue
			var c := C(26, 24, 24)
			if lit:
				var t := float(y - 7) / 6.0
				c = C(255, 230, 120) if (y >= 12 and rng.randf() < 0.7) else (C(255, 160, 50) if rng.randf() < 0.55 + t * 0.3 else C(200, 70, 20))
				if y <= 9 and rng.randf() < 0.5:
					c = C(60, 30, 20)
			img.set_pixel(x, y, c)
	for x in range(2, 14):  # Sims
		img.set_pixel(x, 14, C(95, 99, 104))
	for x in range(5, 11):
		img.set_pixel(x, 6, C(95, 99, 104))
	return img


static func _chest(rng: RandomNumberGenerator, kind: int) -> Image:
	var img := _planks(rng, [C(160, 112, 58), C(142, 98, 50), C(176, 126, 68)], C(102, 70, 36))
	var band := C(120, 124, 130)
	var band_l := C(170, 174, 180)
	for i in S:
		img.set_pixel(i, 0, band)
		img.set_pixel(i, 15, band)
		img.set_pixel(0, i, band)
		img.set_pixel(15, i, band)
	if kind == 0:  # Front: Deckelfuge und Schloss
		for x in range(1, 15):
			img.set_pixel(x, 5, C(70, 46, 22))
		for y in range(4, 9):
			for x in range(6, 10):
				img.set_pixel(x, y, C(226, 190, 80))
		img.set_pixel(7, 7, C(60, 50, 20))
		img.set_pixel(8, 7, C(60, 50, 20))
		img.set_pixel(6, 4, C(255, 230, 140))
	elif kind == 1:
		for x in range(1, 15):
			img.set_pixel(x, 5, C(70, 46, 22))
	else:
		for i in range(1, 15):
			img.set_pixel(i, 7, band)
			img.set_pixel(i, 8, band_l)
	return img


static func _hay_top(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	_speckle(img, rng, [C(217, 184, 74), C(196, 162, 60), C(232, 204, 98)], [5, 3, 2])
	var c := Vector2(7.5, 7.5)
	for y in S:
		for x in S:
			var d := Vector2(x, y).distance_to(c)
			if int(d * 1.3) % 3 == 0:
				img.set_pixel(x, y, C(178, 140, 48))
	return img


static func _hay_side(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	for x in S:
		for y in S:
			var c: Color = [C(217, 184, 74), C(196, 162, 60), C(232, 204, 98)][(x * 5 + rng.randi_range(0, 2)) % 3]
			img.set_pixel(x, y, c)
	for x in S:
		for yy in [4, 11]:
			img.set_pixel(x, yy, C(142, 106, 42))
			img.set_pixel(x, yy + 1, C(120, 88, 34))
	return img


static func _farmland(rng: RandomNumberGenerator, wet: bool) -> Image:
	var img := _new()
	var a := C(90, 60, 37) if not wet else C(64, 42, 28)
	var b := C(112, 78, 50) if not wet else C(82, 56, 38)
	var d := C(70, 46, 28) if not wet else C(46, 30, 20)
	for y in S:
		for x in S:
			var r := y % 4
			var c: Color = b if r == 0 else (a if r < 3 else d)
			if rng.randf() < 0.15:
				c = _dark(c, 0.9)
			img.set_pixel(x, y, c)
	return img


static func _torch() -> Image:
	# Der Fackel-Quader nutzt die Spalten 7–8 ab Zeile 6: oben Flamme, darunter Stiel
	return ascii([
		"................",
		"................",
		"................",
		"................",
		"................",
		"................",
		".......WY.......",
		".......YW.......",
		".......oo.......",
		".......Ss.......",
		".......Ss.......",
		".......Ss.......",
		".......Ss.......",
		".......Ss.......",
		".......Ss.......",
		".......Ss.......",
		".......Ss.......",
		".......ss.......",
	], {"y": C(255, 200, 60), "W": C(255, 248, 200), "Y": C(255, 220, 80), "o": C(255, 140, 40),
		"S": C(150, 108, 60), "s": C(110, 76, 40)})


static func _tall_grass(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var cols := [C(87, 163, 58), C(102, 180, 68), C(74, 146, 50), C(126, 200, 82)]
	for blade in 9:
		var x := float(rng.randi_range(1, 14))
		var h := rng.randi_range(4, 10)
		var lean := rng.randf_range(-0.35, 0.35)
		var c: Color = cols[rng.randi_range(0, 3)]
		for k in h:
			img.set_pixel(clampi(int(round(x + lean * k)), 0, 15), 15 - k, c if k < h - 1 else _dark(c, 1.15))
	return img


static func _flower(rng: RandomNumberGenerator, petal: Color, dark: Color, center: Color) -> Image:
	var img := _new()
	var stem := C(64, 132, 46)
	for y in range(8, 16):
		img.set_pixel(7, y, stem)
	img.set_pixel(8, 11, C(87, 163, 58))
	img.set_pixel(9, 10, C(87, 163, 58))
	img.set_pixel(6, 13, C(87, 163, 58))
	img.set_pixel(5, 12, C(87, 163, 58))
	for q in [Vector2i(7, 3), Vector2i(6, 4), Vector2i(8, 4), Vector2i(5, 5), Vector2i(9, 5), Vector2i(6, 6),
			Vector2i(8, 6), Vector2i(7, 7), Vector2i(6, 5), Vector2i(8, 5), Vector2i(7, 4), Vector2i(7, 6)]:
		img.set_pixel(q.x, q.y, petal)
	img.set_pixel(5, 5, dark)
	img.set_pixel(9, 5, dark)
	img.set_pixel(7, 7, dark)
	img.set_pixel(7, 5, center)
	return img


static func _sapling(rng: RandomNumberGenerator, leaf: Array, trunk: Color) -> Image:
	var img := _new()
	for y in range(9, 16):
		img.set_pixel(7, y, trunk)
	img.set_pixel(8, 12, trunk)
	for y in range(2, 11):
		for x in range(3, 13):
			var d := Vector2(x - 7.5, (y - 6.0) * 1.2).length()
			if d < 4.6 and rng.randf() < 0.85:
				img.set_pixel(x, y, leaf[rng.randi_range(0, 2)])
	return img


static func _spruce_sapling(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	for y in range(11, 16):
		img.set_pixel(7, y, C(75, 50, 33))
	for y in range(2, 13):
		var w := (y - 2) / 2 + 1
		for x in range(7 - w, 8 + w):
			if rng.randf() < 0.9:
				img.set_pixel(clampi(x, 0, 15), y, C(46, 94, 62) if (x + y) % 3 else C(59, 115, 80))
	return img


static func _dead_bush(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var c := C(140, 98, 52)
	for k in 7:
		img.set_pixel(7, 15 - k, c)
	for branch in [[7, 11, -1], [7, 10, 1], [7, 13, 1], [7, 8, -1], [7, 9, 1]]:
		var x: int = branch[0]
		var y: int = branch[1]
		for k in rng.randi_range(3, 5):
			x += branch[2]
			y -= 1 if k % 2 == 0 else 0
			img.set_pixel(clampi(x, 0, 15), clampi(y, 0, 15), c if k < 3 else C(112, 76, 40))
	return img


static func _wheat(rng: RandomNumberGenerator, stage: int) -> Image:
	var img := _new()
	var green := [C(87, 163, 58), C(74, 146, 50), C(110, 180, 70)]
	var gold := [C(222, 186, 70), C(200, 160, 50), C(240, 210, 110)]
	var heights := [4, 7, 11, 14]
	for stalk in 5:
		var x := 1 + stalk * 3 + rng.randi_range(0, 1)
		var h: int = heights[stage] - rng.randi_range(0, 2)
		for k in h:
			var c: Color = green[rng.randi_range(0, 2)]
			if stage == 3:
				c = gold[rng.randi_range(0, 2)] if k > 2 else C(170, 150, 60)
			elif stage == 2 and k > h - 3:
				c = C(180, 190, 80)
			img.set_pixel(clampi(x, 0, 15), 15 - k, c)
		if stage == 3:  # Ähren
			for k in 4:
				img.set_pixel(clampi(x - 1, 0, 15), 15 - h + k + 1, gold[2])
				img.set_pixel(clampi(x + 1, 0, 15), 15 - h + k + 2, gold[1])
	return img


static func _carrot(rng: RandomNumberGenerator, stage: int) -> Image:
	var img := _new()
	var heights := [3, 5, 7, 9]
	for plant in 4:
		var x := 2 + plant * 4
		var h: int = heights[stage]
		for k in h:
			img.set_pixel(x, 15 - k, C(74, 146, 50))
			if k > 1 and k % 2 == 0:
				img.set_pixel(clampi(x - 1, 0, 15), 15 - k, C(102, 180, 68))
				img.set_pixel(clampi(x + 1, 0, 15), 14 - k, C(87, 163, 58))
		if stage == 3:
			img.set_pixel(x, 15, C(240, 130, 40))
			img.set_pixel(x, 14, C(255, 150, 50))
			img.set_pixel(clampi(x + 1, 0, 15), 15, C(220, 110, 30))
	return img


static func _water(rng: RandomNumberGenerator) -> Image:
	var img := _new()
	var ph := rng.randf() * TAU
	for y in S:
		for x in S:
			var w := _band(x, y, 0.4, 0.75, ph) + 0.6 * sin(x * 0.9 - y * 0.3 + ph * 2.0)
			var c := C(47, 111, 208, 190)
			if w > 1.15:
				c = C(141, 184, 242, 200)
			elif w > 0.7:
				c = C(90, 147, 230, 195)
			elif w < -1.1:
				c = C(36, 92, 184, 195)
			img.set_pixel(x, y, c)
	return img


## Gestrickte Wolle: Maschen als kleine V-Formen in Reihen
static func _wool(rng: RandomNumberGenerator, base: Color) -> Image:
	var img := _new()
	var light := base.lightened(0.14)
	var dark := base.darkened(0.2)
	for y in S:
		for x in S:
			var lx := x % 4
			var ly := y % 4
			var c := base
			if (lx == 0 and ly == 1) or (lx == 3 and ly == 1) or (lx == 1 and ly == 2) or (lx == 2 and ly == 2):
				c = dark
			elif ly == 0 and (lx == 1 or lx == 2):
				c = light
			if rng.randf() < 0.06:
				c = c.darkened(0.06)
			img.set_pixel(x, (y + (x / 4) % 2 * 2) % S, c)
	return img


## Rissbilder für das Abbauen (10 Stufen, wachsen von der Mitte nach außen)
static func _cracks() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var order := {}
	var n := 0
	var starts := [Vector2i(7, 7), Vector2i(8, 8)]
	for s in starts:
		for arm in 3:
			var p: Vector2i = s
			var dir := Vector2i(1 if rng.randf() < 0.5 else -1, 1 if rng.randf() < 0.5 else -1)
			for k in 12:
				if not order.has(p):
					order[p] = n
					n += 1
				if rng.randf() < 0.5:
					p.x += dir.x
				else:
					p.y += dir.y
				if p.x < 0 or p.y < 0 or p.x > 15 or p.y > 15:
					break
				if rng.randf() < 0.15:
					var side: Vector2i = p + Vector2i(dir.y, -dir.x)
					if side.x >= 0 and side.y >= 0 and side.x < 16 and side.y < 16 and not order.has(side):
						order[side] = n
						n += 1
	var out := []
	for stage in 10:
		var img := _new()
		var limit := int(ceil(float(n) * float(stage + 1) / 10.0))
		for p in order:
			if order[p] < limit:
				img.set_pixel(p.x, p.y, Color(0.05, 0.05, 0.05, 0.85))
		out.append(img)
	return out
