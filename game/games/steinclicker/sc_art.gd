class_name SCArt
extends RefCounted
## Grafik von Steinclicker, komplett im Code: der große Facetten-Stein (glänzend, mit Lichtkante und
## Glanzfleck im Stil der Handheld-Menüs der 2000er), der Goldstein und die Symbole der Gebäude und Upgrades.
## Alles wird mit normalem Canvas-Zeichnen gemalt (auf dem Deck bestätigter Weg).

const LIGHT := Vector2(-0.6, -0.8)
const STONE := Color8(132, 140, 154)
const GOLD := Color8(255, 196, 60)

static var _facets: Array = []       ## [{pts: PackedVector2Array (Einheitskreis), shade: float}]
static var _outline := PackedVector2Array()
static var _gloss := PackedVector2Array()
static var _veins: Array = []
static var _styles := {}


static func _ensure_stone() -> void:
	if not _facets.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311
	var n := 18
	var outer := PackedVector2Array()
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.06, 0.06)
		var r := rng.randf_range(0.88, 1.0)
		var p := Vector2(cos(a), sin(a)) * r
		if p.y > 0.55:
			p.y = lerpf(p.y, 0.62, 0.55)   # flachere Unterseite: der Stein liegt
		p.x *= 1.08
		outer.append(p)
	var inner := PackedVector2Array()
	var off := Vector2(-0.12, -0.16)
	for j in n / 2:
		var a := TAU * (2 * j + 1) / n + rng.randf_range(-0.08, 0.08)
		inner.append(off + Vector2(cos(a) * 1.08, sin(a)) * rng.randf_range(0.42, 0.52))
	var l := LIGHT.normalized()
	for j in n / 2:
		var o0 := outer[2 * j]
		var o1 := outer[(2 * j + 1) % n]
		var o2 := outer[(2 * j + 2) % n]
		var i0 := inner[j]
		var i1 := inner[(j + 1) % (n / 2)]
		for tri in [[o0, o1, i0], [o1, o2, i0], [o2, i1, i0]]:
			var c: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
			var dir := (c - off).normalized()
			var sh := 0.70 + 0.42 * dir.dot(l) + rng.randf_range(-0.07, 0.07)
			_facets.append({"pts": PackedVector2Array(tri), "shade": sh})
	for j in n / 2:
		var a := inner[j]
		var b := inner[(j + 1) % (n / 2)]
		var c := (a + b + off) / 3.0
		var sh := 1.08 + 0.18 * (c - off).normalized().dot(l) + rng.randf_range(-0.05, 0.05)
		_facets.append({"pts": PackedVector2Array([off, a, b]), "shade": sh})
	_outline = outer.duplicate()
	_outline.append(outer[0])
	# Glanzfleck oben links (Ellipse)
	for i in 20:
		var a := TAU * i / 20.0
		_gloss.append(Vector2(-0.30, -0.42) + Vector2(cos(a) * 0.36, sin(a) * 0.17).rotated(-0.5))
	# Quarzadern
	for k in 3:
		var p := PackedVector2Array()
		var start := Vector2(rng.randf_range(-0.6, 0.2), rng.randf_range(-0.1, 0.5))
		var dir := Vector2.from_angle(rng.randf_range(-0.6, 0.6))
		for s in 5:
			p.append(start + dir * s * 0.12 + Vector2(0, rng.randf_range(-0.03, 0.03)))
		_veins.append(p)


static func _shade(base: Color, f: float) -> Color:
	if f >= 1.0:
		return base.lerp(Color.WHITE, clampf((f - 1.0) * 0.9, 0.0, 0.8))
	return base.lerp(Color(0.02, 0.03, 0.05), clampf((1.0 - f) * 0.95, 0.0, 0.9))


## Großer Stein. squash > 1: breiter und flacher (beim Klopfen). shine 0..1: wandernder Lichtstreifen.
static func draw_stone(ci: CanvasItem, center: Vector2, r: float, base := STONE, squash := 1.0, shine := -1.0,
		alpha := 1.0) -> void:
	_ensure_stone()
	ci.draw_set_transform(center, 0.0, Vector2(r * squash, r / squash))
	# Schatten
	var shadow := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		shadow.append(Vector2(cos(a) * 1.05, 0.72 + sin(a) * 0.16))
	ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.32 * alpha))
	for f in _facets:
		var col := _shade(base, f["shade"])
		col.a = alpha
		ci.draw_colored_polygon(f["pts"], col)
	for v in _veins:
		ci.draw_polyline(v, Color(1, 1, 1, 0.22 * alpha), 2.2 / r, true)
	# Glanz: weicher Fleck + Lichtkante oben
	var gcol := PackedColorArray()
	for i in _gloss.size():
		gcol.append(Color(1, 1, 1, (0.30 if i < 10 else 0.06) * alpha))
	ci.draw_polygon(_gloss, gcol)
	var rim := PackedVector2Array()
	for i in range(9, 16):
		rim.append(_outline[i] * 0.97)
	ci.draw_polyline(rim, Color(1, 1, 1, 0.45 * alpha), 3.0 / r, true)
	ci.draw_polyline(_outline, Color(0.02, 0.03, 0.05, 0.55 * alpha), 3.0 / r, true)
	# wandernder Glanzstreifen
	if shine >= 0.0 and shine <= 1.0:
		var x := lerpf(-1.4, 1.4, shine)
		var band := PackedVector2Array([Vector2(x - 0.12, -1.0), Vector2(x + 0.05, -1.0), Vector2(x - 0.25, 0.7), Vector2(x - 0.42, 0.7)])
		var clip := Geometry2D.intersect_polygons(band, _outline)
		for poly in clip:
			ci.draw_colored_polygon(poly, Color(1, 1, 1, 0.16 * alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Kleiner Stein für Symbole
static func draw_small_stone(ci: CanvasItem, center: Vector2, r: float, base: Color) -> void:
	_ensure_stone()
	ci.draw_set_transform(center, 0.0, Vector2(r, r))
	for f in _facets:
		ci.draw_colored_polygon(f["pts"], _shade(base, f["shade"]))
	ci.draw_polyline(_outline, Color(0, 0, 0, 0.5), 2.0 / r, true)
	var g := PackedColorArray()
	g.resize(_gloss.size())
	g.fill(Color(1, 1, 1, 0.25))
	ci.draw_polygon(_gloss, g)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Goldstein mit Strahlenkranz (t = Zeit für die Drehung und das Pulsieren)
static func draw_gold(ci: CanvasItem, center: Vector2, r: float, t: float, alpha := 1.0) -> void:
	var pulse := 1.0 + 0.06 * sin(t * 6.0)
	for i in 12:
		var a := t * 0.6 + TAU * i / 12.0
		var tip := center + Vector2.from_angle(a) * r * 2.0 * pulse
		var p1 := center + Vector2.from_angle(a - 0.12) * r * 0.8
		var p2 := center + Vector2.from_angle(a + 0.12) * r * 0.8
		ci.draw_colored_polygon(PackedVector2Array([p1, tip, p2]), Color(1.0, 0.86, 0.35, 0.22 * alpha))
	ci.draw_circle(center, r * 1.25 * pulse, Color(1.0, 0.8, 0.3, 0.18 * alpha))
	draw_stone(ci, center, r * pulse, GOLD, 1.0, fposmod(t * 0.5, 1.6), alpha)
	# Funkeln
	for k in 3:
		var ph := fposmod(t * 0.9 + k * 0.33, 1.0)
		var s := sin(ph * PI) * r * 0.28
		var p := center + Vector2(cos(k * 2.1), sin(k * 2.1 + 0.5)) * r * 0.55
		ci.draw_line(p - Vector2(s, 0), p + Vector2(s, 0), Color(1, 1, 1, 0.9 * alpha), 2.0)
		ci.draw_line(p - Vector2(0, s), p + Vector2(0, s), Color(1, 1, 1, 0.9 * alpha), 2.0)


# --- Symbole -------------------------------------------------------------------------------

## Symbol in einem Quadrat (rect). key: Gebäude-Schlüssel, "hammer", "gold", "sorte" (mit color), "urgestein".
static func draw_icon(ci: CanvasItem, key: String, rect: Rect2, color := Color.WHITE, dim := false) -> void:
	var s := rect.size.x / 48.0
	ci.draw_set_transform(rect.position, 0.0, Vector2(s, s))
	match key:
		"meissel":
			_icon_meissel(ci)
		"steinmetz":
			_icon_steinmetz(ci)
		"kiesgrube":
			_icon_kiesgrube(ci)
		"steinbruch":
			_icon_steinbruch(ci)
		"brecherwerk":
			_icon_brecherwerk(ci)
		"sprengmeister":
			_icon_sprengmeister(ci)
		"tunnelbohrer":
			_icon_tunnelbohrer(ci)
		"vulkan":
			_icon_vulkan(ci)
		"tiefenbohrung":
			_icon_tiefenbohrung(ci)
		"meteorfaenger":
			_icon_meteorfaenger(ci)
		"asteroidenmine":
			_icon_asteroidenmine(ci)
		"planetenschmiede":
			_icon_planetenschmiede(ci)
		"zeitbrunnen":
			_icon_zeitbrunnen(ci)
		"neutronenpresse":
			_icon_neutronenpresse(ci)
		"kristallresonator":
			_icon_kristall(ci)
		"urknall":
			_icon_urknall(ci)
		"hammer":
			_icon_hammer(ci)
		"gold":
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_small_stone(ci, rect.get_center() + Vector2(0, 2 * s), 16 * s, GOLD)
			_sparkle(ci, rect.position + Vector2(36, 12) * s, 6 * s)
		"sorte":
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_small_stone(ci, rect.get_center() + Vector2(0, 2 * s), 17 * s, color)
		"urgestein":
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_small_stone(ci, rect.get_center() + Vector2(0, 2 * s), 17 * s, Color8(150, 110, 220))
			_sparkle(ci, rect.position + Vector2(35, 13) * s, 6 * s)
		_:
			ci.draw_rect(Rect2(8, 8, 32, 32), Color(1, 1, 1, 0.2))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if dim:
		ci.draw_rect(rect, Color(0.02, 0.03, 0.05, 0.58))


static func _sparkle(ci: CanvasItem, p: Vector2, s: float) -> void:
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.25, -s * 0.25), p + Vector2(s, 0),
		p + Vector2(s * 0.25, s * 0.25), p + Vector2(0, s), p + Vector2(-s * 0.25, s * 0.25), p + Vector2(-s, 0),
		p + Vector2(-s * 0.25, -s * 0.25)]), Color(1, 1, 1, 0.95))


static func _poly(ci: CanvasItem, pts: Array, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), col)


static func _outlined(ci: CanvasItem, pts: Array, col: Color, line := Color(0, 0, 0, 0.55), w := 1.5) -> void:
	var p := PackedVector2Array(pts)
	ci.draw_colored_polygon(p, col)
	p.append(p[0])
	ci.draw_polyline(p, line, w, true)


static func _icon_meissel(ci: CanvasItem) -> void:
	# Griff (Holz) und Klinge (Stahl), schräg
	_outlined(ci, [Vector2(30, 6), Vector2(38, 14), Vector2(26, 26), Vector2(18, 18)], Color8(170, 110, 60))
	_poly(ci, [Vector2(31, 8), Vector2(35, 12), Vector2(26, 21), Vector2(23, 18)], Color8(205, 145, 85))
	_outlined(ci, [Vector2(19, 20), Vector2(24, 25), Vector2(10, 41), Vector2(5, 36)], Color8(170, 180, 195))
	_poly(ci, [Vector2(19, 21), Vector2(21, 23), Vector2(8, 37), Vector2(6, 35)], Color8(230, 236, 245))
	ci.draw_line(Vector2(5, 36), Vector2(10, 41), Color8(255, 255, 255), 2.0)


static func _icon_hammer(ci: CanvasItem) -> void:
	_outlined(ci, [Vector2(22, 18), Vector2(27, 18), Vector2(27, 44), Vector2(22, 44)], Color8(170, 110, 60))
	_outlined(ci, [Vector2(8, 8), Vector2(40, 8), Vector2(40, 20), Vector2(8, 20)], Color8(120, 128, 140))
	_poly(ci, [Vector2(9, 9), Vector2(39, 9), Vector2(39, 12), Vector2(9, 12)], Color8(200, 208, 220))


static func _icon_steinmetz(ci: CanvasItem) -> void:
	_outlined(ci, [Vector2(14, 44), Vector2(16, 26), Vector2(32, 26), Vector2(34, 44)], Color8(70, 110, 170))
	_poly(ci, [Vector2(19, 30), Vector2(29, 30), Vector2(30, 44), Vector2(18, 44)], Color8(200, 180, 140))
	ci.draw_circle(Vector2(24, 18), 7.0, Color8(240, 200, 160))
	_poly(ci, [Vector2(16, 15), Vector2(32, 15), Vector2(30, 10), Vector2(18, 10)], Color8(230, 230, 220))
	# Fäustel
	ci.draw_line(Vector2(33, 28), Vector2(40, 16), Color8(150, 95, 50), 3.0)
	_outlined(ci, [Vector2(35, 12), Vector2(44, 15), Vector2(42, 20), Vector2(33, 17)], Color8(130, 138, 150))


static func _icon_kiesgrube(ci: CanvasItem) -> void:
	_outlined(ci, [Vector2(2, 30), Vector2(46, 30), Vector2(40, 44), Vector2(8, 44)], Color8(120, 85, 55))
	var pebbles := [[14, 26, 5, 150], [22, 22, 6, 170], [30, 25, 5, 135], [26, 30, 4, 190], [18, 31, 4, 160], [34, 31, 3, 175], [10, 33, 3, 140]]
	for p in pebbles:
		ci.draw_circle(Vector2(p[0], p[1]), p[2], Color8(p[3], p[3] - 4, p[3] - 12))
		ci.draw_circle(Vector2(p[0] - p[2] * 0.3, p[1] - p[2] * 0.35), p[2] * 0.35, Color(1, 1, 1, 0.35))
	ci.draw_line(Vector2(38, 8), Vector2(38, 26), Color8(110, 70, 40), 2.0)
	_outlined(ci, [Vector2(33, 26), Vector2(43, 26), Vector2(41, 30), Vector2(35, 30)], Color8(150, 158, 170))


static func _icon_steinbruch(ci: CanvasItem) -> void:
	_outlined(ci, [Vector2(4, 44), Vector2(4, 30), Vector2(16, 30), Vector2(16, 20), Vector2(28, 20), Vector2(28, 10), Vector2(44, 10), Vector2(44, 44)], Color8(150, 150, 160))
	_poly(ci, [Vector2(4, 30), Vector2(16, 30), Vector2(16, 33), Vector2(4, 33)], Color8(200, 200, 210))
	_poly(ci, [Vector2(16, 20), Vector2(28, 20), Vector2(28, 23), Vector2(16, 23)], Color8(200, 200, 210))
	_poly(ci, [Vector2(28, 10), Vector2(44, 10), Vector2(44, 13), Vector2(28, 13)], Color8(200, 200, 210))
	_outlined(ci, [Vector2(6, 38), Vector2(13, 38), Vector2(13, 44), Vector2(6, 44)], Color8(185, 180, 175))


static func _icon_brecherwerk(ci: CanvasItem) -> void:
	_outlined(ci, [Vector2(4, 44), Vector2(4, 22), Vector2(30, 22), Vector2(30, 44)], Color8(180, 120, 60))
	_outlined(ci, [Vector2(32, 44), Vector2(32, 8), Vector2(40, 8), Vector2(40, 44)], Color8(140, 90, 50))
	ci.draw_circle(Vector2(38, 5), 4.0, Color(0.8, 0.8, 0.8, 0.6))
	# Brecherbacken
	_poly(ci, [Vector2(8, 26), Vector2(16, 26), Vector2(13, 38)], Color8(90, 95, 105))
	_poly(ci, [Vector2(26, 26), Vector2(18, 26), Vector2(21, 38)], Color8(90, 95, 105))
	ci.draw_circle(Vector2(17, 41), 2.5, Color8(170, 170, 175))
	ci.draw_rect(Rect2(41, 36, 6, 8), Color8(60, 60, 70))


static func _icon_sprengmeister(ci: CanvasItem) -> void:
	for i in 3:
		var x := 12 + i * 9
		_outlined(ci, [Vector2(x, 18), Vector2(x + 8, 18), Vector2(x + 8, 44), Vector2(x, 44)], Color8(210, 50, 45))
		ci.draw_rect(Rect2(x + 1, 19, 2, 24), Color(1, 1, 1, 0.25))
	ci.draw_rect(Rect2(11, 28, 27, 4), Color8(60, 40, 30))
	ci.draw_polyline(PackedVector2Array([Vector2(24, 18), Vector2(28, 12), Vector2(34, 10), Vector2(38, 6)]), Color8(60, 50, 40), 2.0)
	_sparkle(ci, Vector2(39, 5), 5.0)
	ci.draw_circle(Vector2(39, 5), 2.5, Color8(255, 200, 60))


static func _icon_tunnelbohrer(ci: CanvasItem) -> void:
	_outlined(ci, [Vector2(16, 14), Vector2(44, 14), Vector2(44, 38), Vector2(16, 38)], Color8(230, 180, 40))
	ci.draw_rect(Rect2(16, 30, 28, 3), Color8(40, 40, 40))
	ci.draw_circle(Vector2(14, 26), 12.0, Color8(80, 85, 95))
	ci.draw_arc(Vector2(14, 26), 12.0, 0, TAU, 24, Color(0, 0, 0, 0.5), 1.5)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		ci.draw_line(Vector2(14, 26), Vector2(14, 26) + Vector2.from_angle(a) * 11.0, Color8(180, 185, 195), 2.0)
	ci.draw_circle(Vector2(14, 26), 3.0, Color8(220, 220, 230))


static func _icon_vulkan(ci: CanvasItem) -> void:
	ci.draw_circle(Vector2(20, 9), 5.0, Color(0.6, 0.6, 0.65, 0.7))
	ci.draw_circle(Vector2(28, 6), 4.0, Color(0.6, 0.6, 0.65, 0.5))
	_outlined(ci, [Vector2(2, 44), Vector2(18, 16), Vector2(30, 16), Vector2(46, 44)], Color8(110, 75, 60))
	_poly(ci, [Vector2(18, 16), Vector2(30, 16), Vector2(27, 22), Vector2(25, 34), Vector2(23, 22), Vector2(21, 28)], Color8(255, 120, 30))
	_poly(ci, [Vector2(19, 15), Vector2(29, 15), Vector2(27, 18), Vector2(21, 18)], Color8(255, 210, 80))


static func _icon_tiefenbohrung(ci: CanvasItem) -> void:
	var c := Color8(200, 205, 215)
	ci.draw_line(Vector2(12, 42), Vector2(22, 4), c, 2.0)
	ci.draw_line(Vector2(36, 42), Vector2(26, 4), c, 2.0)
	for y in [14, 24, 34]:
		var t := (float(y) - 4.0) / 38.0
		ci.draw_line(Vector2(lerpf(22, 12, t), y), Vector2(lerpf(26, 36, t), y), c, 1.5)
	ci.draw_line(Vector2(15, 30), Vector2(33, 18), c, 1.0)
	ci.draw_line(Vector2(33, 30), Vector2(15, 18), c, 1.0)
	ci.draw_rect(Rect2(4, 42, 40, 4), Color8(110, 80, 55))
	ci.draw_line(Vector2(24, 4), Vector2(24, 46), Color8(230, 120, 40), 2.0)


static func _icon_meteorfaenger(ci: CanvasItem) -> void:
	# Schweif und Meteor
	_poly(ci, [Vector2(44, 2), Vector2(46, 6), Vector2(28, 20), Vector2(26, 16)], Color(1.0, 0.7, 0.3, 0.5))
	ci.draw_circle(Vector2(26, 19), 5.0, Color8(150, 110, 90))
	# Netzschale
	ci.draw_arc(Vector2(22, 26), 18.0, 0.15, PI - 0.15, 16, Color8(200, 210, 230), 2.5)
	for i in 5:
		var a := 0.3 + i * 0.6
		ci.draw_line(Vector2(22, 26), Vector2(22, 26) + Vector2.from_angle(a) * 17.0, Color(0.8, 0.85, 0.95, 0.6), 1.0)
	ci.draw_line(Vector2(22, 44), Vector2(22, 34), Color8(150, 150, 160), 3.0)
	ci.draw_rect(Rect2(14, 43, 16, 3), Color8(120, 120, 130))


static func _icon_asteroidenmine(ci: CanvasItem) -> void:
	for i in 10:
		ci.draw_circle(Vector2((i * 37) % 46 + 1, (i * 23) % 46 + 1), 0.8, Color(1, 1, 1, 0.6))
	_outlined(ci, [Vector2(6, 26), Vector2(12, 14), Vector2(26, 10), Vector2(40, 16), Vector2(44, 30), Vector2(34, 42), Vector2(16, 42)], Color8(120, 110, 105))
	ci.draw_circle(Vector2(18, 24), 4.0, Color8(90, 82, 80))
	ci.draw_circle(Vector2(32, 32), 3.0, Color8(90, 82, 80))
	ci.draw_line(Vector2(28, 12), Vector2(30, 0), Color8(220, 220, 230), 1.5)
	_poly(ci, [Vector2(30, 0), Vector2(38, 3), Vector2(30, 6)], Color8(120, 208, 140))


static func _icon_planetenschmiede(ci: CanvasItem) -> void:
	ci.draw_circle(Vector2(24, 16), 12.0, Color8(90, 140, 200))
	ci.draw_circle(Vector2(20, 12), 4.0, Color(1, 1, 1, 0.3))
	ci.draw_arc(Vector2(24, 16), 18.0, -0.3, 0.3, 6, Color8(230, 200, 140), 2.0)
	ci.draw_arc(Vector2(24, 16), 18.0, PI - 0.3, PI + 0.3, 6, Color8(230, 200, 140), 2.0)
	# Amboss
	_outlined(ci, [Vector2(8, 32), Vector2(40, 32), Vector2(36, 37), Vector2(30, 37), Vector2(32, 44), Vector2(16, 44), Vector2(18, 37), Vector2(12, 37)], Color8(70, 74, 84))


static func _icon_zeitbrunnen(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(10, 4, 28, 4), Color8(170, 120, 60))
	ci.draw_rect(Rect2(10, 40, 28, 4), Color8(170, 120, 60))
	_outlined(ci, [Vector2(13, 8), Vector2(35, 8), Vector2(26, 24), Vector2(35, 40), Vector2(13, 40), Vector2(22, 24)], Color(0.75, 0.9, 1.0, 0.35), Color(0.8, 0.9, 1.0, 0.8))
	_poly(ci, [Vector2(17, 13), Vector2(31, 13), Vector2(24, 22)], Color8(225, 190, 120))
	_poly(ci, [Vector2(15, 39), Vector2(33, 39), Vector2(24, 32)], Color8(225, 190, 120))
	ci.draw_line(Vector2(24, 23), Vector2(24, 33), Color8(225, 190, 120), 1.0)


static func _icon_neutronenpresse(ci: CanvasItem) -> void:
	_outlined(ci, [Vector2(6, 4), Vector2(42, 4), Vector2(42, 12), Vector2(6, 12)], Color8(110, 115, 130))
	_outlined(ci, [Vector2(6, 36), Vector2(42, 36), Vector2(42, 44), Vector2(6, 44)], Color8(110, 115, 130))
	ci.draw_line(Vector2(24, 0), Vector2(24, 4), Color8(150, 150, 160), 4.0)
	ci.draw_circle(Vector2(24, 24), 10.0, Color(0.6, 0.8, 1.0, 0.35))
	ci.draw_circle(Vector2(24, 24), 6.0, Color8(200, 230, 255))
	_sparkle(ci, Vector2(24, 24), 9.0)


static func _icon_kristall(ci: CanvasItem) -> void:
	ci.draw_arc(Vector2(24, 30), 20.0, PI + 0.5, TAU - 0.5, 12, Color(0.6, 0.95, 1.0, 0.5), 1.5)
	ci.draw_arc(Vector2(24, 30), 15.0, PI + 0.6, TAU - 0.6, 12, Color(0.6, 0.95, 1.0, 0.35), 1.5)
	_outlined(ci, [Vector2(20, 44), Vector2(18, 20), Vector2(24, 8), Vector2(30, 20), Vector2(28, 44)], Color8(120, 220, 245))
	_outlined(ci, [Vector2(10, 44), Vector2(9, 30), Vector2(14, 22), Vector2(18, 30), Vector2(18, 44)], Color8(90, 190, 230))
	_outlined(ci, [Vector2(30, 44), Vector2(30, 28), Vector2(35, 20), Vector2(40, 28), Vector2(38, 44)], Color8(150, 235, 255))
	_poly(ci, [Vector2(21, 22), Vector2(24, 12), Vector2(25, 22)], Color(1, 1, 1, 0.6))


static func _icon_urknall(ci: CanvasItem) -> void:
	var pts := []
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(Vector2(24, 24) + Vector2.from_angle(a) * (21.0 if i % 2 == 0 else 10.0))
	_poly(ci, pts, Color8(255, 150, 60))
	var inner := []
	for i in 16:
		var a := TAU * i / 16.0 + 0.2
		inner.append(Vector2(24, 24) + Vector2.from_angle(a) * (13.0 if i % 2 == 0 else 7.0))
	_poly(ci, inner, Color8(255, 230, 120))
	ci.draw_circle(Vector2(24, 24), 4.0, Color.WHITE)
	for k in 5:
		ci.draw_circle(Vector2(24, 24) + Vector2.from_angle(k * 1.3) * 19.0, 2.0, Color8(150, 220, 255))


# --- Oberfläche ----------------------------------------------------------------------------

## Zwischengespeicherte Stilbox (nicht in jedem _draw neu anlegen)
static func box(bg: Color, border: Color, radius := 10, width := 2) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d" % [bg.to_html(), border.to_html(), radius, width]
	if _styles.has(key):
		return _styles[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	_styles[key] = sb
	return sb


## Glanz-Panel im Handheld-Stil: dunkles Glas, helle obere Hälfte, feine Kante
static func draw_glass(ci: CanvasItem, r: Rect2, accent := Color(1, 1, 1, 0.14), radius := 12) -> void:
	ci.draw_style_box(box(Color(0.03, 0.05, 0.08, 0.78), accent, radius, 1), r)
	var top := Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, minf(r.size.y * 0.45, 40)))
	ci.draw_style_box(box(Color(1, 1, 1, 0.045), Color(0, 0, 0, 0), radius - 2, 0), top)
