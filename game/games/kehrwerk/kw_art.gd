class_name KWArt
extends RefCounted
## Zeichnungen von Kehrwerk (schräg von oben, 48 × 24 je Feld): Boden, Häuser, Projekte, Schrott und die sechs
## Robotermodelle. Alles aus Polygonen in normalem Canvas-Zeichnen – keine Bilder, keine Shader.
## ci ist ein CanvasItem oder ein KWBatch (sammelt alles zu einem Zeichenaufruf).
## p ist immer die Mitte des Feldes (bei Gebäuden: die obere Ecke der Grundfläche).

const HW := 24.0
const HH := 12.0
const INK := Color8(38, 50, 66)

const WALLS: Array[Color] = [Color8(255, 226, 190), Color8(250, 186, 160), Color8(190, 226, 220), Color8(250, 220, 140),
	Color8(214, 200, 236), Color8(240, 240, 226)]
const ROOFS: Array[Color] = [Color8(226, 98, 82), Color8(58, 128, 140), Color8(196, 104, 72), Color8(92, 112, 168),
	Color8(216, 130, 74), Color8(118, 150, 96)]
const GREY := Color8(134, 132, 128)


static func poly(ci: Variant, pts: Array, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), col)


## Weltpunkt → Bild, relativ zur oberen Ecke; z = Höhe in px
static func v(x: float, y: float, z := 0.0) -> Vector2:
	return Vector2((x - y) * HW, (x + y) * HH - z)


## Quader mit Grundfläche (x, y, w, d) in Feldern, Höhe h in px ab z
static func block(ci: Variant, p: Vector2, x: float, y: float, w: float, d: float, z: float, h: float, col: Color,
		top := Color.TRANSPARENT) -> void:
	var t := z + h
	poly(ci, [p + v(x, y + d, z), p + v(x + w, y + d, z), p + v(x + w, y + d, t), p + v(x, y + d, t)], col)
	poly(ci, [p + v(x + w, y, z), p + v(x + w, y + d, z), p + v(x + w, y + d, t), p + v(x + w, y, t)], col.darkened(0.2))
	poly(ci, [p + v(x, y, t), p + v(x + w, y, t), p + v(x + w, y + d, t), p + v(x, y + d, t)],
		top if top.a > 0.0 else col.lightened(0.18))


## Satteldach über (x, y, w, d), First entlang x
static func gable(ci: Variant, p: Vector2, x: float, y: float, w: float, d: float, z: float, h: float, col: Color, wall: Color) -> void:
	var a := p + v(x, y + d * 0.5, z + h)
	var b := p + v(x + w, y + d * 0.5, z + h)
	poly(ci, [p + v(x, y, z), p + v(x + w, y, z), b, a], col.darkened(0.22))
	poly(ci, [p + v(x + w, y, z), p + v(x + w, y + d, z), b], wall.darkened(0.2))
	poly(ci, [p + v(x, y + d, z), p + v(x + w, y + d, z), b, a], col)
	for i in 3:
		var f := 0.25 * (i + 1)
		ci.draw_line((p + v(x, y + d, z)).lerp(a, f), (p + v(x + w, y + d, z)).lerp(b, f), col.darkened(0.12), 1.0)


static func pyramid(ci: Variant, p: Vector2, x: float, y: float, w: float, z: float, h: float, col: Color) -> void:
	var tip := p + v(x + w * 0.5, y + w * 0.5, z + h)
	poly(ci, [p + v(x, y, z), p + v(x + w, y, z), tip], col.darkened(0.25))
	poly(ci, [p + v(x, y, z), p + v(x, y + w, z), tip], col.lightened(0.1))
	poly(ci, [p + v(x + w, y, z), p + v(x + w, y + w, z), tip], col.darkened(0.18))
	poly(ci, [p + v(x, y + w, z), p + v(x + w, y + w, z), tip], col)


## Fenster auf der linken (Süd-)Wand: a = Anteil 0…1, z Höhe
static func win_s(ci: Variant, p: Vector2, x: float, y: float, z: float, w: float, h: float, col: Color) -> void:
	poly(ci, [p + v(x, y, z), p + v(x + w, y, z), p + v(x + w, y, z + h), p + v(x, y, z + h)], col)


static func win_e(ci: Variant, p: Vector2, x: float, y: float, z: float, w: float, h: float, col: Color) -> void:
	poly(ci, [p + v(x, y, z), p + v(x, y + w, z), p + v(x, y + w, z + h), p + v(x, y, z + h)], col)


static func ellipse(ci: Variant, c: Vector2, rx: float, ry: float, col: Color, n := 14) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := i * TAU / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)


static func fade(col: Color, life: float) -> Color:
	var g := col.get_luminance() * 0.72
	return Color(g * 1.02, g, g * 0.95).lerp(col, 0.25 + 0.75 * life)


# --- Boden -------------------------------------------------------------------------------------

static func tile(ci: Variant, p: Vector2, ch: int, x: int, y: int, life: float) -> void:
	var odd := (x + y) % 2 == 0
	var h := (x * 73 + y * 151) % 17
	var col := Color8(238, 212, 160)
	match ch:
		112: col = Color8(222, 206, 186)       # Pflaster
		103: col = Color8(128, 190, 104)       # Wiese
		104: col = Color8(200, 152, 104)       # Holz
		107: col = Color8(172, 166, 168)       # Fels
		119: col = Color8(70, 172, 188)        # Wasser
	if ch == 119:
		col = Color8(92, 122, 122).lerp(col, 0.35 + 0.65 * life)
	else:
		col = fade(col, life)
	var k := 0.012 if ch == 119 else 0.03
	col = col.lightened(k) if odd else col.darkened(k)
	poly(ci, [p + Vector2(0, -HH), p + Vector2(HW, 0), p + Vector2(0, HH), p + Vector2(-HW, 0)], col)
	match ch:
		112:
			if h < 6:
				ci.draw_line(p + Vector2(-10, -1), p + Vector2(2, 5), col.darkened(0.12), 1.0)
			elif h < 10:
				ci.draw_line(p + Vector2(0, -6), p + Vector2(11, 0), col.darkened(0.1), 1.0)
		104:
			for i in 3:
				var o := Vector2(HW, HH) * (0.25 * (i + 1))
				ci.draw_line(p + Vector2(-HW, 0) + o, p + Vector2(0, -HH) + o, col.darkened(0.16), 1.0)
		115:
			if h < 5:
				ci.draw_circle(p + Vector2(h * 3 - 8, h - 3), 1.2, col.darkened(0.15))
		103:
			for i in 1 + h % 3:
				var q := p + Vector2((h * 7 + i * 13) % 24 - 12, (h * 3 + i * 5) % 10 - 4)
				ci.draw_line(q, q + Vector2(1, -4), col.darkened(0.18), 1.0)
	if life > 0.7 and ch != 119:
		_bloom(ci, p, ch, h, life)


static func _bloom(ci: Variant, p: Vector2, ch: int, h: int, life: float) -> void:
	if ch == 103 and h < 8 or ch == 112 and h == 3 or ch == 107 and h < 4:
		var cols: Array[Color] = [Color8(255, 140, 150), Color8(255, 226, 120), Color8(255, 255, 255), Color8(190, 160, 255)]
		for i in 2 + h % 2:
			var q := p + Vector2((h * 5 + i * 9) % 26 - 13, (h + i * 4) % 9 - 4)
			ci.draw_line(q, q + Vector2(0, -4), Color8(86, 150, 80), 1.0)
			ci.draw_circle(q + Vector2(0, -5), 2.2 * life, cols[(h + i) % 4])
	elif ch == 115 and h == 9:
		ellipse(ci, p, 4, 3, Color8(255, 170, 150), 8)


# --- Schrott -----------------------------------------------------------------------------------

static func trash(ci: Variant, p: Vector2, m: int, n: float, seed_i: int, water: bool) -> void:
	var s := clampf(0.76 + n * 0.028, 0.78, 1.3)
	var h := (seed_i * 37) % 11
	var fx := 1.0 if h % 2 == 0 else -1.0
	if water:
		ellipse(ci, p, 15 * s, 6 * s, Color(1, 1, 1, 0.22))
	elif m != 3:
		ellipse(ci, p + Vector2(0, 2), 17 * s, 7.5 * s, Color(0.15, 0.13, 0.15, 0.28))
	match m:
		0:  # Kunststoff: Flaschen, Kanister, Netz
			var cols: Array[Color] = [Color8(255, 176, 92), Color8(98, 190, 214), Color8(246, 240, 226), Color8(238, 112, 104)]
			for i in 3 + int(n > 6):
				var q := p + Vector2(((i * 11 + h * 3) % 24 - 12) * s, ((i * 5 + h) % 9 - 4) * s)
				var c := cols[(i + h) % 4]
				if (i + h) % 2 == 0:
					ci.draw_rect(Rect2(q.x - 3 * s, q.y - 9 * s, 6 * s, 10 * s), c)
					ci.draw_rect(Rect2(q.x - 1.5 * s, q.y - 12 * s, 3 * s, 3 * s), c.darkened(0.3))
					ci.draw_rect(Rect2(q.x - 3 * s, q.y - 6 * s, 6 * s, 3 * s), Color(1, 1, 1, 0.5))
				else:
					poly(ci, [q + Vector2(-7, 0) * s, q + Vector2(-4, -6) * s, q + Vector2(6, -5) * s, q + Vector2(7, 1) * s], c)
					ci.draw_line(q + Vector2(-4, -6) * s, q + Vector2(6, -5) * s, c.lightened(0.35), 1.5)
		1:  # Metall: Fass, Rohr, Zahnrad
			var a := Color8(150, 168, 188)
			ci.draw_line(p + Vector2(-15 * fx, 1) * s, p + Vector2(12 * fx, -8) * s, a.darkened(0.3), 5.0 * s)
			ci.draw_line(p + Vector2(-15 * fx, 0) * s, p + Vector2(12 * fx, -9) * s, a, 2.5 * s)
			var b := p + Vector2(5 * fx, -1) * s
			ci.draw_rect(Rect2(b.x - 6 * s, b.y - 13 * s, 12 * s, 14 * s), Color8(196, 112, 84))
			ci.draw_rect(Rect2(b.x - 6 * s, b.y - 9 * s, 12 * s, 2 * s), Color8(150, 80, 66))
			ellipse(ci, b + Vector2(0, -13 * s), 6 * s, 2.6 * s, Color8(224, 146, 112), 10)
			ci.draw_circle(p + Vector2(-8 * fx, 0) * s, 5 * s, a.darkened(0.1))
			ci.draw_circle(p + Vector2(-8 * fx, 0) * s, 2 * s, INK)
		2:  # Elektronik: Röhrenbildschirm und Platine
			var q := p + Vector2(-3 * fx, 0) * s
			ci.draw_rect(Rect2(q.x - 9 * s, q.y - 14 * s, 18 * s, 14 * s), Color8(226, 214, 190))
			ci.draw_rect(Rect2(q.x - 7 * s, q.y - 12 * s, 12 * s, 9 * s), Color8(52, 66, 88))
			ci.draw_line(q + Vector2(-5, -9) * s, q + Vector2(2, -5) * s, Color8(150, 220, 220), 1.2)
			ci.draw_circle(q + Vector2(7, -5) * s, 1.3 * s, Color8(238, 112, 104))
			poly(ci, [p + Vector2(6 * fx, 3) * s, p + Vector2(14 * fx, -1) * s, p + Vector2(17 * fx, 3) * s, p + Vector2(9 * fx, 7) * s], Color8(82, 166, 122))
			ci.draw_polyline(PackedVector2Array([q + Vector2(-8, 0) * s, q + Vector2(-13, 4) * s, q + Vector2(-6, 6) * s]), INK, 1.5)
		3:  # Ölschlick: schillernde Lache
			ellipse(ci, p, 18 * s, 8.5 * s, Color8(62, 54, 80))
			ellipse(ci, p + Vector2(9 * fx, 5) * s, 8 * s, 4 * s, Color8(62, 54, 80))
			ellipse(ci, p + Vector2(-3, -1) * s, 12 * s, 5 * s, Color8(104, 78, 140))
			ellipse(ci, p + Vector2(-4, -1.5) * s, 7 * s, 2.8 * s, Color8(82, 140, 160))
			ci.draw_circle(p + Vector2(6, -2) * s, 2 * s, Color8(210, 200, 230))
		4:  # Sperrgut: Sofa, Reifen, Latten
			if h % 3 == 0:
				for i in 3:
					ellipse(ci, p + Vector2(0, -5.0 * i) * s, 13 * s, 6.5 * s, Color8(66, 68, 78) if i % 2 == 0 else Color8(82, 84, 96))
				ellipse(ci, p + Vector2(0, -10.5) * s, 6 * s, 3 * s, Color8(36, 38, 46))
			else:
				var c := Color8(204, 110, 110) if h % 3 == 1 else Color8(110, 140, 176)
				poly(ci, [p + Vector2(-17, -4) * s, p + Vector2(2, -13) * s, p + Vector2(2, -25) * s, p + Vector2(-17, -16) * s], c.darkened(0.08))
				poly(ci, [p + Vector2(-17, -7) * s, p + Vector2(2, -15) * s, p + Vector2(17, -7) * s, p + Vector2(-2, 2) * s], c.lightened(0.15))
				poly(ci, [p + Vector2(-17, -7) * s, p + Vector2(-2, 2) * s, p + Vector2(-2, 9) * s, p + Vector2(-17, 1) * s], c)
				poly(ci, [p + Vector2(-2, 2) * s, p + Vector2(17, -7) * s, p + Vector2(17, 0) * s, p + Vector2(-2, 9) * s], c.darkened(0.25))
			ci.draw_line(p + Vector2(8, 8) * s, p + Vector2(20, -12) * s, Color8(190, 148, 100), 3.0 * s)


# --- Bauten ------------------------------------------------------------------------------------

## life 0…1 (Farbe), on = Projekt fertig, lit = Lichter an, t = Zeit für Bewegung
static func building(ci: Variant, p: Vector2, o: Dictionary, life: float, on: bool, lit: float) -> void:
	var art := str(o["art"])
	var w := float(o["w"])
	var d := float(o["h"])
	var n := int(o["v"])
	var glass := Color8(120, 176, 190).lerp(Color8(255, 224, 130), lit)
	if art.begins_with("projekt:"):
		var key := art.substr(8)
		if on:
			_project(ci, p, str(KWDefs.PROJECTS[key]["art"]), glass, lit)
		else:
			_ruin(ci, p, life)
		return
	match art:
		"depot":
			_depot(ci, p, glass)
		"haus":
			var wall := fade(WALLS[n % 6], life)
			var roof := fade(ROOFS[(n * 5 + int(o["x"])) % 6], life)
			var h := 30.0 + (n * 7 + int(o["y"])) % 4 * 6.0
			var g := glass if life > 0.5 else Color8(74, 80, 88)
			block(ci, p, 0.12, 0.12, 1.76, 1.76, 0, h, wall)
			for i in 3:
				win_s(ci, p, 0.3 + i * 0.55, 1.88, h - 18, 0.3, 11, g)
				win_e(ci, p, 1.88, 0.3 + i * 0.55, h - 18, 0.3, 11, g.darkened(0.15))
			win_s(ci, p, 0.85, 1.88, 0, 0.36, 13, roof.darkened(0.35))
			if n % 3 == 2:
				pyramid(ci, p, 0.0, 0.0, 2.0, h, 24, roof)
			else:
				gable(ci, p, 0.0, 0.0, 2.0, 2.0, h, 22, roof, wall)
				block(ci, p, 0.4, 0.35, 0.25, 0.25, h + 8, 16, wall.darkened(0.25))
		"glashaus":
			_glass(ci, p, fade(Color8(170, 220, 214), life), life)
		"container":
			var cols: Array[Color] = [Color8(226, 106, 84), Color8(70, 142, 164), Color8(240, 190, 92), Color8(126, 164, 110)]
			var c := fade(cols[n], 0.3 + 0.7 * life)
			block(ci, p, 0.06, 0.1, w - 0.12, d - 0.2, 0, 21, c)
			for i in int(w) * 4:
				ci.draw_line(p + v(0.2 + i * 0.23, d - 0.1, 2), p + v(0.2 + i * 0.23, d - 0.1, 19), c.darkened(0.15), 1.0)
			if (n + int(o["x"])) % 3 == 0:
				block(ci, p, 0.1, 0.14, w - 0.2, d - 0.28, 21, 20, fade(cols[(n + 1) % 4], 0.3 + 0.7 * life))
		"baum", "busch":
			_tree(ci, p + v(0.5, 0.5), life, n, 0.7 if art == "busch" else 1.0)
		"tanne":
			var q := p + v(0.5, 0.5)
			ellipse(ci, q, 12, 5, Color(0, 0, 0, 0.2))
			ci.draw_rect(Rect2(q.x - 2, q.y - 8, 4, 9), Color8(120, 88, 70))
			var c := fade(Color8(66, 138, 112), life)
			for i in 3:
				var y := q.y - 6 - i * 10
				var r := 14.0 - i * 3.5
				poly(ci, [Vector2(q.x - r, y), Vector2(q.x, y + 4), Vector2(q.x + r, y), Vector2(q.x, y - 17)], c.lightened(i * 0.08))
		"palme":
			var q := p + v(0.5, 0.5)
			ellipse(ci, q, 11, 4.5, Color(0, 0, 0, 0.2))
			var top := q + Vector2(5, -40)
			ci.draw_polyline(PackedVector2Array([q, q + Vector2(1, -20), top]), Color8(170, 126, 90), 5.0)
			var c := fade(Color8(86, 170, 104), life)
			for i in 6:
				var a := i * TAU / 6 + 0.3
				var e := top + Vector2(cos(a) * 20, sin(a) * 8 + 8)
				var m := top + Vector2(cos(a) * 11, sin(a) * 5 - 5)
				poly(ci, [top, m + Vector2(0, -3), e, m + Vector2(0, 4)], c.darkened(0.12 * (i % 2)))
			ci.draw_circle(top + Vector2(-2, 3), 2.6, Color8(150, 100, 70))
		"laterne":
			var q := p + v(0.5, 0.5)
			ci.draw_line(q, q + Vector2(0, -34), INK, 3.0)
			if lit > 0.05:
				ci.draw_circle(q + Vector2(0, -38), 15, Color(1, 0.86, 0.45, 0.16 * lit))
			ci.draw_circle(q + Vector2(0, -38), 5, glass)
			ci.draw_line(q + Vector2(-6, -44), q + Vector2(6, -44), INK, 3.0)
		"poller":
			var q := p + v(0.5, 0.5)
			ci.draw_rect(Rect2(q.x - 5, q.y - 10, 10, 11), Color8(76, 82, 98))
			ellipse(ci, q + Vector2(0, -11), 7, 3.4, Color8(110, 116, 132), 10)
		"fels":
			var q := p + v(0.5, 0.5)
			var c := fade(Color8(166, 162, 172), life)
			ellipse(ci, q, 17, 7, Color(0, 0, 0, 0.18))
			poly(ci, [q + Vector2(-16, 1), q + Vector2(-9, -13 - n * 3), q + Vector2(3, -17 - n * 2), q + Vector2(2, 7)], c.lightened(0.1))
			poly(ci, [q + Vector2(2, 7), q + Vector2(3, -17 - n * 2), q + Vector2(14, -7), q + Vector2(16, 1)], c.darkened(0.16))


static func _tree(ci: Variant, q: Vector2, life: float, n: int, s: float) -> void:
	ellipse(ci, q, 13 * s, 5.5 * s, Color(0, 0, 0, 0.2))
	ci.draw_rect(Rect2(q.x - 2.5 * s, q.y - 16 * s, 5 * s, 17 * s), Color8(132, 96, 74))
	var cols: Array[Color] = [Color8(98, 176, 96), Color8(130, 186, 88), Color8(240, 160, 160)]
	var c := fade(cols[n % 3], life)
	if life < 0.25:
		for i in 4:
			ci.draw_line(q + Vector2(0, -14 * s), q + Vector2((i - 1.5) * 9, -30 - (i % 2) * 6) * s, Color8(122, 100, 88), 2.0)
		return
	ci.draw_circle(q + Vector2(-7, -20) * s, 10 * s, c.darkened(0.12))
	ci.draw_circle(q + Vector2(7, -21) * s, 10 * s, c.darkened(0.06))
	ci.draw_circle(q + Vector2(0, -29) * s, 11 * s, c)
	ci.draw_circle(q + Vector2(-3, -32) * s, 5 * s, c.lightened(0.16))


static func _depot(ci: Variant, p: Vector2, glass: Color) -> void:
	block(ci, p, 0.05, 0.05, 1.9, 1.9, 0, 26, Color8(255, 240, 214))
	win_s(ci, p, 0.22, 1.95, 0, 0.7, 20, Color8(34, 84, 94))
	win_s(ci, p, 1.05, 1.95, 0, 0.7, 20, Color8(34, 84, 94))
	for i in 3:
		win_s(ci, p, 0.22, 1.95, 4 + i * 5, 0.7, 1.5, Color8(58, 124, 130))
		win_s(ci, p, 1.05, 1.95, 4 + i * 5, 0.7, 1.5, Color8(58, 124, 130))
	win_e(ci, p, 1.95, 0.3, 10, 1.3, 10, glass)
	block(ci, p, -0.03, -0.03, 2.06, 2.06, 26, 5, Color8(255, 118, 92))
	# Dachschild: Besen auf Zahnrad
	var c := p + v(1, 1, 46)
	ci.draw_line(c + Vector2(0, 12), c + Vector2(0, 20), INK, 3.0)
	for i in 8:
		ci.draw_circle(c + Vector2.from_angle(i * TAU / 8) * 12, 3.4, Color8(255, 202, 92))
	ci.draw_circle(c, 12, Color8(255, 202, 92))
	ci.draw_circle(c, 9, Color8(34, 84, 94))
	ci.draw_line(c + Vector2(5, -7), c + Vector2(-2, 2), Color8(255, 244, 220), 2.0)
	poly(ci, [c + Vector2(-4, 0), c + Vector2(1, 4), c + Vector2(-3, 8), c + Vector2(-8, 4)], Color8(255, 118, 92))


static func _ruin(ci: Variant, p: Vector2, life: float) -> void:
	var c := fade(Color8(196, 176, 156), life * 0.4)
	poly(ci, [p + v(0.05, 0.05), p + v(1.95, 0.05), p + v(1.95, 1.95), p + v(0.05, 1.95)], Color8(124, 114, 108))
	block(ci, p, 0.15, 0.15, 1.7, 0.2, 0, 24, c)
	block(ci, p, 0.15, 0.35, 0.2, 1.4, 0, 15, c.darkened(0.06))
	block(ci, p, 1.55, 0.5, 0.25, 0.4, 0, 18, c)
	block(ci, p, 0.8, 1.2, 0.45, 0.35, 0, 7, c.darkened(0.15))
	# Bauzaun mit Schild
	for i in 4:
		var a := p + v(0.1 + i * 0.6, 1.9)
		ci.draw_line(a, a + Vector2(0, -11), Color8(240, 240, 226), 2.0)
	ci.draw_line(p + v(0.1, 1.9, 8), p + v(1.9, 1.9, 8), Color8(255, 118, 92), 3.0)
	var s := p + v(1, 1.9, 22)
	ci.draw_line(s + Vector2(0, 8), s + Vector2(0, 22), INK, 2.0)
	poly(ci, [s + Vector2(0, -10), s + Vector2(10, 0), s + Vector2(0, 10), s + Vector2(-10, 0)], Color8(255, 202, 92))
	ci.draw_line(s + Vector2(0, -5), s + Vector2(0, 1), INK, 2.5)
	ci.draw_circle(s + Vector2(0, 5), 1.6, INK)


static func _glass(ci: Variant, p: Vector2, c: Color, life: float) -> void:
	poly(ci, [p + v(0.1, 0.1), p + v(1.9, 0.1), p + v(1.9, 1.9), p + v(0.1, 1.9)], fade(Color8(120, 170, 100), life))
	for i in 3:
		_tree(ci, p + v(0.5 + 0.45 * i, 1.0), life, i, 0.6)
	var g := Color(c, 0.55)
	block(ci, p, 0.1, 0.1, 1.8, 1.8, 0, 22, g, Color(c, 0.1))
	gable(ci, p, 0.05, 0.05, 1.9, 1.9, 22, 18, Color(c.lightened(0.2), 0.6), Color(c, 0.6))
	for i in 5:
		ci.draw_line(p + v(0.1 + i * 0.45, 1.9), p + v(0.1 + i * 0.45, 1.9, 22), Color8(240, 250, 246), 1.5)
		ci.draw_line(p + v(1.9, 0.1 + i * 0.45), p + v(1.9, 0.1 + i * 0.45, 22), Color8(210, 230, 226), 1.5)


static func _project(ci: Variant, p: Vector2, art: String, glass: Color, lit: float) -> void:
	match art:
		"laden":
			block(ci, p, 0.1, 0.1, 1.8, 1.8, 0, 32, Color8(255, 236, 206))
			win_s(ci, p, 0.25, 1.9, 5, 0.85, 14, glass)
			win_s(ci, p, 1.3, 1.9, 0, 0.38, 19, Color8(58, 128, 140))
			win_e(ci, p, 1.9, 0.35, 6, 1.1, 14, glass.darkened(0.12))
			for i in 6:
				var a := 0.1 + i * 0.3
				poly(ci, [p + v(a, 1.9, 27), p + v(a + 0.3, 1.9, 27), p + v(a + 0.3, 2.25, 19), p + v(a, 2.25, 19)],
					Color8(255, 118, 92) if i % 2 == 0 else Color8(255, 250, 240))
			block(ci, p, 0.02, 0.02, 1.96, 1.96, 32, 4, Color8(58, 128, 140))
			ci.draw_circle(p + v(1, 1, 50), 9, Color8(255, 202, 92))
			ci.draw_circle(p + v(1, 1, 50), 5, Color8(255, 250, 240))
		"koerbe":
			poly(ci, [p + v(0, 0), p + v(2, 0), p + v(2, 2), p + v(0, 2)], Color8(246, 224, 176))
			for i in 4:
				var x := 0.15 + (i % 2) * 0.95
				var y := 0.15 + (i / 2) * 0.95
				var c: Color = [Color8(255, 118, 92), Color8(70, 160, 180), Color8(255, 202, 92), Color8(150, 200, 130)][i]
				block(ci, p, x, y + 0.25, 0.7, 0.35, 0, 8, Color8(250, 240, 222))
				block(ci, p, x, y, 0.7, 0.25, 0, 25, c)
		"pavillon":
			block(ci, p, 0.15, 0.15, 1.7, 1.7, 0, 6, Color8(240, 230, 214))
			for q: Vector2 in [Vector2(0.25, 0.25), Vector2(1.7, 0.25), Vector2(0.25, 1.7), Vector2(1.7, 1.7)]:
				ci.draw_line(p + v(q.x, q.y, 6), p + v(q.x, q.y, 34), Color8(255, 250, 240), 4.0)
			pyramid(ci, p, 0.05, 0.05, 1.9, 34, 24, Color8(70, 160, 168))
			ci.draw_circle(p + v(1, 1, 60), 3.5, Color8(255, 202, 92))
		"turm":
			block(ci, p, 0.0, 0.0, 2.0, 2.0, 0, 6, Color8(206, 158, 108))
			block(ci, p, 0.3, 0.3, 0.9, 0.9, 6, 26, Color8(255, 250, 240))
			win_s(ci, p, 0.5, 1.2, 14, 0.5, 9, glass)
			pyramid(ci, p, 0.2, 0.2, 1.1, 32, 16, Color8(255, 118, 92))
			ci.draw_line(p + v(1.6, 1.6, 6), p + v(1.6, 1.6, 42), INK, 2.0)
			poly(ci, [p + v(1.6, 1.6, 42), p + v(1.6, 1.6, 32), p + v(1.6, 1.6, 37) + Vector2(15, 0)], Color8(255, 202, 92))
		"laternen":
			block(ci, p, 0.2, 0.2, 1.6, 1.6, 0, 26, Color8(92, 112, 168))
			win_s(ci, p, 0.4, 1.8, 4, 1.1, 15, glass)
			block(ci, p, 0.1, 0.1, 1.8, 1.8, 26, 4, Color8(240, 220, 170))
			for i in 4:
				var a := p + v(0.35 + i * 0.42, 0.9, 44 + (i % 2) * 8)
				ci.draw_line(a, p + v(0.35 + i * 0.42, 0.9, 30), INK, 2.0)
				ci.draw_circle(a, 9, Color(1, 0.86, 0.45, 0.2 + 0.2 * lit))
				ci.draw_circle(a, 5, Color8(255, 214, 110))
		"brunnen":
			ellipse(ci, p + v(1, 1), 44, 22, Color8(214, 206, 200), 20)
			ellipse(ci, p + v(1, 1, 6), 42, 20, Color8(238, 230, 222), 20)
			ellipse(ci, p + v(1, 1, 6), 34, 16, Color8(96, 196, 212), 20)
			ci.draw_line(p + v(1, 1, 4), p + v(1, 1, 28), Color8(226, 218, 210), 8.0)
			ellipse(ci, p + v(1, 1, 28), 16, 7, Color8(238, 230, 222), 14)
			for i in 6:
				var a := i * TAU / 6
				ci.draw_arc(p + v(1, 1, 24) + Vector2(cos(a) * 11, 0), 12, PI, TAU, 8, Color(0.8, 0.97, 1, 0.8), 2.0)
		"schule":
			block(ci, p, 0.05, 0.3, 1.9, 1.5, 0, 34, Color8(250, 214, 150))
			for i in 4:
				win_s(ci, p, 0.2 + i * 0.44, 1.8, 17, 0.28, 11, glass)
			win_s(ci, p, 0.85, 1.8, 0, 0.35, 13, Color8(150, 84, 70))
			gable(ci, p, 0.0, 0.2, 2.0, 1.7, 34, 18, Color8(92, 112, 168), Color8(250, 214, 150))
			block(ci, p, 0.8, 0.8, 0.4, 0.4, 46, 16, Color8(255, 250, 240))
			pyramid(ci, p, 0.72, 0.72, 0.56, 62, 14, Color8(255, 118, 92))
		"werft":
			for i in 3:
				ci.draw_line(p + v(0.2 + i * 0.7, 0.2), p + v(0.2 + i * 0.7, 1.8), Color8(150, 108, 78), 5.0)
			var b := Color8(70, 142, 164)
			poly(ci, [p + v(0.0, 1.5, 8), p + v(1.9, 1.5, 8), p + v(2.25, 1.2, 30), p + v(0.0, 1.8, 26)], b)
			poly(ci, [p + v(0.0, 1.8, 26), p + v(2.25, 1.2, 30), p + v(1.9, 0.7, 28), p + v(0.0, 0.6, 26)], Color8(224, 180, 130))
			block(ci, p, 0.35, 0.85, 0.6, 0.6, 27, 16, Color8(255, 250, 240))
			ci.draw_line(p + v(1.3, 1.1, 26), p + v(1.3, 1.1, 74), Color8(150, 108, 78), 3.5)
			poly(ci, [p + v(1.3, 1.1, 72), p + v(1.3, 1.1, 34), p + v(1.3, 1.1, 34) + Vector2(24, 4)], Color8(255, 244, 220))
		"kran":
			block(ci, p, 0.3, 0.3, 1.4, 1.4, 0, 8, Color8(150, 156, 170))
			var c := Color8(255, 190, 80)
			ci.draw_line(p + v(0.6, 1.2, 8), p + v(0.8, 1.0, 84), c, 5.0)
			ci.draw_line(p + v(1.2, 0.8, 8), p + v(1.0, 1.0, 84), c.darkened(0.15), 5.0)
			for i in 5:
				ci.draw_line(p + v(0.62 + i * 0.03, 1.18 - i * 0.03, 14 + i * 14), p + v(1.18 - i * 0.04, 0.82 + i * 0.04, 24 + i * 14), c.darkened(0.25), 2.0)
			block(ci, p, 0.7, 0.75, 0.5, 0.5, 78, 14, Color8(255, 118, 92))
			ci.draw_line(p + v(0.9, 0.9, 94), p + v(0.9, 0.9, 94) + Vector2(56, 14), c, 5.0)
			ci.draw_line(p + v(0.9, 0.9, 94), p + v(0.9, 0.9, 94) + Vector2(-26, -6), c, 5.0)
			ci.draw_line(p + v(0.9, 0.9, 94) + Vector2(50, 12), p + v(0.9, 0.9, 94) + Vector2(50, 48), INK, 1.5)
			ci.draw_rect(Rect2(p + v(0.9, 0.9, 94) + Vector2(42, 48), Vector2(16, 11)), Color8(70, 142, 164))
		"beete":
			for i in 3:
				block(ci, p, 0.1, 0.12 + i * 0.63, 1.8, 0.5, 0, 6, Color8(176, 124, 84), Color8(112, 80, 62))
				for k in 5:
					var q := p + v(0.3 + k * 0.35, 0.37 + i * 0.63, 7)
					ci.draw_circle(q + Vector2(0, -3), 5, Color8(98, 176, 96))
					ci.draw_circle(q + Vector2(1, -5), 2.4, [Color8(255, 118, 92), Color8(255, 202, 92), Color8(240, 240, 226)][i])
		"glashaus":
			_glass(ci, p, Color8(176, 232, 224), 1.0)
			pyramid(ci, p, 0.6, 0.6, 0.8, 38, 22, Color8(255, 202, 92))
		"leuchtturm":
			block(ci, p, 0.1, 0.1, 1.8, 1.8, 0, 9, Color8(196, 190, 196))
			for i in 5:
				var a := 21.0 - i * 2.0
				var y := p.y + HH * 2 - 9 - i * 21
				poly(ci, [Vector2(p.x - a, y), Vector2(p.x, y + 6), Vector2(p.x + a, y), Vector2(p.x + a - 2, y - 21), Vector2(p.x - a + 2, y - 21)],
					Color8(255, 250, 240) if i % 2 == 0 else Color8(255, 118, 92))
				poly(ci, [Vector2(p.x + a * 0.3, y + 4), Vector2(p.x + a, y), Vector2(p.x + a - 2, y - 21), Vector2(p.x + a * 0.3, y - 21)], Color(0.1, 0.15, 0.3, 0.13))
			var top := p + Vector2(0, HH * 2 - 114)
			ci.draw_rect(Rect2(top.x - 15, top.y - 3, 30, 5), INK)
			if lit > 0.05:
				poly(ci, [top + Vector2(0, -14), top + Vector2(-220, -50), top + Vector2(-220, 20)], Color(1, 0.92, 0.6, 0.16 * lit))
			ci.draw_rect(Rect2(top.x - 9, top.y - 21, 18, 18), Color8(255, 224, 130))
			ci.draw_line(top + Vector2(0, -21), top + Vector2(0, -3), INK, 1.5)
			poly(ci, [top + Vector2(-13, -20), top + Vector2(13, -20), top + Vector2(0, -36)], Color8(58, 128, 140))


# --- Roboter -----------------------------------------------------------------------------------

## p = Bodenpunkt, face ±1, t = Zeit, move = fährt/läuft, work = räumt, mood 0…1, tired = Panne
static func robot(ci: Variant, p: Vector2, model: String, face: float, t: float, move: bool, work: bool, mood: float,
		broken: bool, load_f: float, s := 1.0) -> void:
	var bob := absf(sin(t * 9.0)) * 2.0 if move else sin(t * 2.0) * 0.6
	if broken:
		bob = 0.0
	if work:
		bob += absf(sin(t * 16.0)) * 1.5
	var xf := Transform2D(0.0, Vector2(s * face, s), 0.0, p)
	if model != "funkel" or broken:
		ellipse(ci, p, 14 * s, 6 * s, Color(0.1, 0.1, 0.15, 0.3))
	else:
		ellipse(ci, p, 9 * s, 4 * s, Color(0.1, 0.1, 0.15, 0.22))
	ci.draw_set_transform_matrix(xf)
	match model:
		"murmel": _murmel(ci, t, move, bob, load_f)
		"stelzer": _stelzer(ci, t, move, work, bob)
		"zwicker": _zwicker(ci, t, move, work, bob, load_f)
		"schluerf": _schluerf(ci, t, move, work, load_f)
		"funkel": _funkel(ci, t, work, broken)
		"wuchter": _wuchter(ci, t, move, work, bob, load_f)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	if broken:
		for i in 3:
			var f := fmod(t * 0.6 + i * 0.33, 1.0)
			ci.draw_circle(p + Vector2(sin(i * 2.0 + t) * 5, -24 - f * 26) * s, (3 + f * 6) * s, Color(0.35, 0.35, 0.4, 0.5 * (1.0 - f)))
	elif mood < 0.25:
		ci.draw_arc(p + Vector2(0, -44) * s, 5 * s, 0.3, 5.0, 10, Color8(120, 130, 170), 2.0)


## Visier: ein breiter Leuchtstreifen, der blinzelt
static func _visor(ci: Variant, r: Rect2, t: float, col: Color) -> void:
	ci.draw_rect(r, INK)
	if fmod(t + r.position.y, 3.7) > 0.14:
		ci.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.25, 1.2), Vector2(r.size.x * 0.65, r.size.y - 2.4)), col)


static func _murmel(ci: Variant, t: float, move: bool, bob: float, load_f: float) -> void:
	var a := t * 7.0 if move else 0.4
	var c := Vector2(0, -12)
	ci.draw_circle(c, 13, INK)
	ci.draw_circle(c, 11.5, Color8(64, 176, 172))
	for i in 3:       # rollende Streifen
		var y := sin(a + i * TAU / 3) * 9.0
		if cos(a + i * TAU / 3) > 0.0:
			var w := sqrt(maxf(0.0, 121.0 - y * y))
			ci.draw_line(c + Vector2(-w, y), c + Vector2(w, y), Color8(255, 244, 220), 3.0)
	var h := Vector2(0, -23 - bob)
	poly(ci, [h + Vector2(-9, 3), h + Vector2(-8, -5), h + Vector2(-2, -9), h + Vector2(6, -7), h + Vector2(9, 3)], Color8(255, 118, 92))
	poly(ci, [h + Vector2(4, 0), h + Vector2(17, 1), h + Vector2(9, 5)], Color8(214, 86, 70))
	_visor(ci, Rect2(h.x - 6, h.y + 2, 15, 5), t, Color8(255, 230, 140))
	if load_f > 0.1:
		ci.draw_circle(Vector2(-12, -18), 4 + 4 * load_f, Color8(206, 170, 120))


static func _stelzer(ci: Variant, t: float, move: bool, work: bool, bob: float) -> void:
	var sw := sin(t * 11.0) * 7.0 if move else 0.0
	for k in 2:
		var o := sw if k == 0 else -sw
		var hip := Vector2(-3 + k * 5, -26 - bob)
		var knee := Vector2(-6 + k * 5 + o * 0.4, -13)
		var foot := Vector2(-2 + k * 5 + o, 0)
		ci.draw_polyline(PackedVector2Array([hip, knee, foot, foot + Vector2(5, 0)]), Color8(226, 110, 84), 2.5)
	var b := Vector2(0, -31 - bob)
	poly(ci, [b + Vector2(-15, -5), b + Vector2(-5, -8), b + Vector2(8, -5), b + Vector2(9, 3), b + Vector2(-3, 7), b + Vector2(-11, 3)], INK)
	poly(ci, [b + Vector2(-13, -4), b + Vector2(-5, -6.5), b + Vector2(7, -4), b + Vector2(7, 2), b + Vector2(-3, 5.5), b + Vector2(-10, 2)], Color8(250, 246, 234))
	poly(ci, [b + Vector2(-13, -4), b + Vector2(-2, -4), b + Vector2(-5, 4), b + Vector2(-10, 2)], Color8(92, 132, 190))
	var dip := (0.5 + 0.5 * sin(t * 9.0)) if work else 0.0
	var head := b + Vector2(12, -13).lerp(Vector2(15, 12), dip)
	ci.draw_line(b + Vector2(6, -3), head, Color8(250, 246, 234), 4.0)
	ci.draw_circle(head, 5.5, INK)
	ci.draw_circle(head, 4.5, Color8(250, 246, 234))
	var beak := Vector2(14, 1).lerp(Vector2(4, 13), dip)
	poly(ci, [head + Vector2(3, -2), head + beak, head + Vector2(2, 3)], Color8(255, 176, 72))
	ci.draw_circle(head + Vector2(1.5, -1), 1.7, INK)


static func _zwicker(ci: Variant, t: float, move: bool, work: bool, bob: float, load_f: float) -> void:
	for i in 3:
		var o := sin(t * 14.0 + i * 2.1) * 3.0 if move else 0.0
		for sd: float in [-1.0, 1.0]:
			var a := Vector2(sd * 8, -8 - bob)
			ci.draw_polyline(PackedVector2Array([a, Vector2(sd * (14 + i * 2), -11 + i * 3), Vector2(sd * (15 + i * 3) + o * sd, 1 + i)]), Color8(190, 74, 62), 2.5)
	ellipse(ci, Vector2(0, -11 - bob), 15.5, 9.5, INK)
	ellipse(ci, Vector2(0, -11.5 - bob), 14, 8, Color8(240, 104, 82))
	ellipse(ci, Vector2(-3, -14 - bob), 7, 3, Color8(255, 156, 128))
	for sd: float in [-1.0, 1.0]:
		var open := 3.0 + (sin(t * 18.0) * 3.0 if work else 0.0)
		var q := Vector2(sd * 17, -18 - bob - (4.0 if work else 0.0))
		ci.draw_line(Vector2(sd * 11, -13 - bob), q, Color8(190, 74, 62), 4.0)
		poly(ci, [q, q + Vector2(sd * 3 - open, -11), q + Vector2(-1, -4)], Color8(255, 202, 92))
		poly(ci, [q, q + Vector2(sd * 3 + open, -11), q + Vector2(1, -4)], Color8(236, 170, 66))
	for sd: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(sd * 4 + 2, -17 - bob), Vector2(sd * 4 + 2, -23 - bob), INK, 2.0)
		ci.draw_circle(Vector2(sd * 4 + 2, -24 - bob), 3, Color8(255, 250, 240))
		ci.draw_circle(Vector2(sd * 4 + 3, -24 - bob), 1.4, INK)
	if load_f > 0.1:
		ci.draw_rect(Rect2(-7, -19 - bob - 5 * load_f, 8, 5 * load_f + 2), Color8(168, 190, 214))


static func _schluerf(ci: Variant, t: float, move: bool, work: bool, load_f: float) -> void:
	var w := sin(t * 6.0) * 1.5 if move else 0.0
	poly(ci, [Vector2(-18 - w, 1), Vector2(-12, -6), Vector2(8, -7), Vector2(16 + w, -14), Vector2(20 + w, -10), Vector2(17 + w, 1)], INK)
	poly(ci, [Vector2(-15 - w, 0), Vector2(-11, -5), Vector2(8, -5.5), Vector2(16 + w, -12), Vector2(18.5 + w, -9), Vector2(16 + w, 0)], Color8(186, 214, 120))
	var c := Vector2(-3, -17)
	ci.draw_circle(c, 14, INK)
	ci.draw_circle(c, 12.5, Color8(255, 236, 196))
	if load_f > 0.02:       # Füllstand im Glashaus
		var y := 11.0 - 22.0 * load_f
		var pts := PackedVector2Array()
		var a0 := asin(clampf(y / 11.0, -0.99, 0.99))
		for i in 11:
			var a := a0 + (PI - 2.0 * a0) * i / 10.0
			pts.append(c + Vector2(cos(a), sin(a)) * 11.0)
		ci.draw_colored_polygon(pts, Color8(120, 100, 160))
	ci.draw_arc(c, 8, 0.5, 5.6, 16, Color8(222, 140, 92), 2.5)
	ci.draw_arc(c + Vector2(1, 0), 4, 2.0, 7.0, 10, Color8(222, 140, 92), 2.5)
	for i in 2:
		var e := Vector2(16 + i * 4 + w, -22 - i * 2 + sin(t * 3.0 + i))
		ci.draw_line(Vector2(15 + i * 3 + w, -11), e, Color8(150, 182, 90), 2.0)
		ci.draw_circle(e, 2.8, Color8(255, 118, 92))
	var n := Vector2(24 + w, 0) + (Vector2(sin(t * 20.0) * 2.0, 0) if work else Vector2.ZERO)
	ci.draw_line(Vector2(18 + w, -6), n, INK, 3.5)


static func _funkel(ci: Variant, t: float, work: bool, broken: bool) -> void:
	var y := -4.0 if broken else -34.0 + sin(t * 3.0) * 3.0 + (8.0 if work else 0.0)
	var f := 0.1 if broken else absf(sin(t * 26.0))
	for sd: float in [-1.0, 1.0]:
		var tip := Vector2(sd * 19, y - 14 + f * 18)
		poly(ci, [Vector2(sd * 3, y - 4), tip, Vector2(sd * 15, y + 4 + f * 6), Vector2(sd * 3, y + 3)], Color(0.80, 0.70, 1.0, 0.85))
		ci.draw_line(Vector2(sd * 3, y - 4), tip, Color8(120, 90, 180), 1.5)
	if not broken:
		ci.draw_circle(Vector2(0, y + 7), 10, Color(1, 0.88, 0.5, 0.18))
	ellipse(ci, Vector2(0, y + 6), 5.5, 7.5, INK, 12)
	ellipse(ci, Vector2(0, y + 6), 4.3, 6.3, Color8(255, 220, 120) if not broken else GREY, 12)
	ci.draw_circle(Vector2(0, y - 5), 7, INK)
	ci.draw_circle(Vector2(0, y - 5), 5.8, Color8(150, 116, 206))
	_visor(ci, Rect2(-4, y - 7, 9, 4), t, Color8(160, 255, 230))
	for sd: float in [-1.0, 1.0]:
		ci.draw_polyline(PackedVector2Array([Vector2(sd * 2, y - 11), Vector2(sd * 5, y - 18), Vector2(sd * 9, y - 19)]), INK, 1.5)
	if work:
		ci.draw_line(Vector2(0, y + 13), Vector2(sin(t * 12.0) * 4.0, -3), Color(1, 0.92, 0.6, 0.6), 3.0)


static func _wuchter(ci: Variant, t: float, move: bool, work: bool, bob: float, load_f: float) -> void:
	for i in 4:
		var o := sin(t * 8.0 + i * PI * 0.5) * 3.0 if move else 0.0
		var x := -14.0 + i * 8.0
		ci.draw_rect(Rect2(x + o - 3, -11, 7, 12), INK if i % 2 == 0 else Color8(70, 78, 104))
	var y := -bob * 0.5
	poly(ci, [Vector2(-22, -10 + y), Vector2(-20, -29 + y), Vector2(-6, -34 + y), Vector2(12, -30 + y), Vector2(19, -18 + y), Vector2(14, -7 + y)], INK)
	poly(ci, [Vector2(-20, -10 + y), Vector2(-18, -28 + y), Vector2(-6, -32 + y), Vector2(11, -28 + y), Vector2(17, -18 + y), Vector2(13, -8 + y)], Color8(122, 142, 188))
	poly(ci, [Vector2(-18, -28 + y), Vector2(-6, -32 + y), Vector2(-5, -9 + y), Vector2(-20, -10 + y)], Color8(255, 202, 92))
	ci.draw_line(Vector2(-13, -30 + y), Vector2(-13, -9 + y), Color8(214, 156, 60), 2.0)
	if load_f > 0.1:
		poly(ci, [Vector2(-17, -29 + y), Vector2(-12, -31 - 9 * load_f + y), Vector2(-2, -33 - 6 * load_f + y), Vector2(4, -30 + y)], Color8(196, 140, 110))
	_visor(ci, Rect2(5, -24 + y, 11, 5), t, Color8(255, 230, 140))
	var lift := absf(sin(t * 7.0)) * 8.0 if work else 0.0
	var h := Vector2(17, -14 + y)
	poly(ci, [h, h + Vector2(13, 6 - lift), h + Vector2(15, 14 - lift), h + Vector2(-1, 7)], INK)
	poly(ci, [h + Vector2(12, 6 - lift), h + Vector2(17, -8 - lift), h + Vector2(16, 13 - lift)], Color8(255, 244, 220))
	ci.draw_line(Vector2(-3, -33 + y), Vector2(-3, -40 + y), INK, 2.0)
	ci.draw_circle(Vector2(-3, -41 + y), 2.6, Color8(255, 118, 92) if fmod(t, 1.0) < 0.5 else Color8(160, 80, 70))
