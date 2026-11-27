class_name BodenlosLevels
extends RefCounted
## Die drei Level von Bodenlos.
##
## Raster: 15 Zeilen (0 = oben). Die Bodenoberkante liegt in Zeile 13, man steht also in Zeile 12.
## Zeichen im Ergebnis: "#" Erde, "B" Stein, "^" Feder, "o" Münze, "." leer,
## Bäume: "T" Stamm, "C" Krone, "K" Krone mit Stamm (siehe world.gd).
## Sprungweiten (siehe player.gd): Sprung ≈ 3 Kacheln hoch / 4,5 weit, mit Doppelsprung
## ≈ 5 hoch / 7 weit, Feder ≈ 6 hoch.

const ROWS := 15
const GROUND := 13

const NAMES := ["Wiese", "Klippen", "Baumkronen", "Wald"]


static func count() -> int:
	return NAMES.size()


static func get_level(i: int) -> Dictionary:
	match i:
		0:
			return _wiese()
		1:
			return _klippen()
		2:
			return _baumkronen()
		_:
			return _wald()


# --- Level 1: Wiese – alles lernen, kaum Abgründe ------------------------------

static func _wiese() -> Dictionary:
	var b := Builder.new(NAMES[0], 40.0, 124)
	b.start(2)
	b.ground(0, 24)
	b.coins(6, 9, 11)
	b.block(12, 10, 3)
	b.coins(12, 14, 9)
	b.arc(24, 10, 5)          # über die erste Lücke (25–27)
	b.ground(28, 60)
	b.spring(33)
	b.coin_col(33, 3, 9)
	b.pillar(40, 9)           # nur mit Doppelsprung (oder Feder) drüber
	b.coin(40, 7)
	b.wall(46, 2, 10)         # Wandschacht – unten kann man durchlaufen
	b.wall(50, 2, 10)
	b.coin_col(48, 3, 9)
	b.coins(61, 63, 11)       # Lücke 61–63
	b.ground(64, 123)
	b.block(70, 11, 2)
	b.block(74, 9, 2)
	b.block(78, 7, 2)
	b.coins(70, 71, 10)
	b.coins(74, 75, 8)
	b.coins(78, 79, 6)
	b.spring(84)
	b.coin_col(84, 5, 9)
	b.wall(92, 4, 10)
	b.wall(96, 4, 10)
	b.coin_col(94, 5, 9)
	b.coins(100, 106, 11)
	b.flag(112)
	return b.result()


# --- Level 2: Klippen – Inseln, Federn über Abgründen ----------------------------

static func _klippen() -> Dictionary:
	var b := Builder.new(NAMES[1], 50.0, 160)
	b.start(2)
	b.ground(0, 14)
	b.coins(5, 9, 11)
	b.arc(14, 10, 5)          # Lücke 15–17
	b.ground(18, 21)
	b.arc(21, 10, 5)          # Lücke 22–24
	b.ground(25, 27, 12)      # erhöhte Insel
	b.arc(27, 9, 5)           # Lücke 28–30
	b.ground(31, 60)
	b.spring(33)
	b.coin_col(33, 2, 8)
	b.spring(41)
	b.pillar(44, 7, 2)        # Klippe: Feder davor oder Doppelsprung von der Klippe aus
	b.coins(44, 45, 6)
	b.wall(52, 3, 10)
	b.wall(56, 3, 10)
	b.coin_col(54, 4, 10)
	b.coins(61, 63, 10)       # Lücke 61–63
	b.ground(64, 65)
	b.spring(65)
	b.arc(66, 5, 6)           # Lücke 66–71 – mit der Feder
	b.ground(72, 74)
	b.spring(74)
	b.arc(75, 5, 6)           # Lücke 75–80
	b.ground(81, 110)
	b.block(86, 10, 3)
	b.block(91, 7, 3)
	b.coins(91, 93, 6)
	b.coins(86, 88, 9)
	b.pillar(100, 10)
	b.spring(104)
	b.coin_col(104, 3, 9)
	b.coins(111, 115, 10)     # Lücke 111–115 – Doppelsprung oder Dash
	b.ground(116, 159)
	b.wall(124, 2, 10)
	b.wall(128, 2, 10)
	b.coin_col(126, 3, 9)
	b.coins(132, 140, 11)
	b.flag(148)
	return b.result()


# --- Level 3: Baumkronen – Plattformen über dem Abgrund ----------------------------

static func _baumkronen() -> Dictionary:
	var b := Builder.new(NAMES[2], 60.0, 180)
	b.start(2)
	b.ground(0, 10)
	b.block(13, 11, 3)
	b.coins(13, 15, 10)
	b.block(19, 9, 3)
	b.coins(19, 21, 8)
	b.block(25, 11, 3)
	b.spring(27, 10)
	b.coin_col(27, 2, 8)
	b.block(32, 8, 4)
	b.coins(32, 35, 7)
	b.ground(40, 50)
	b.wall(44, 1, 9)
	b.wall(48, 1, 9)
	b.coin_col(46, 2, 8)
	b.coins(51, 56, 10)       # Lücke 51–56 – Doppelsprung
	b.ground(57, 62)
	b.spring(61)
	b.block(66, 7, 3)
	b.coins(66, 68, 6)
	b.block(72, 6, 3)
	b.coins(72, 74, 5)
	b.block(78, 7, 3)
	b.coins(78, 80, 6)
	b.block(85, 9, 2)
	b.block(90, 11, 2)
	b.coins(85, 86, 8)
	b.ground(95, 110)
	b.pillar(100, 9)
	b.coin(100, 7)
	b.spring(104)
	b.coin_col(104, 3, 9)
	b.arc(111, 9, 4)          # Lücke 111–114
	b.ground(115, 116)
	b.spring(116)
	b.arc(117, 4, 6)          # Lücke 117–122 – mit der Feder
	b.ground(123, 126)
	b.coins(127, 131, 10)     # Lücke 127–131
	b.ground(132, 179)
	b.wall(140, 2, 10)
	b.wall(144, 2, 10)
	b.coin_col(142, 3, 9)
	b.block(150, 10, 2)
	b.block(155, 8, 2)
	b.coins(150, 151, 9)
	b.coins(155, 156, 7)
	b.flag(165)
	return b.result()


# --- Level 4: Wald – eckige Bäume: Stamm hochklettern, auf der Krone laufen ----------

static func _wald() -> Dictionary:
	var b := Builder.new(NAMES[3], 70.0, 190)
	b.start(2)
	b.ground(0, 30)
	b.tree(9, 8)              # erster Baum: Krone Zeilen 8–9
	b.coins(7, 11, 7)
	b.tree(17, 6)             # höher
	b.coins(15, 19, 5)
	b.tree(26, 6)             # Pflicht: hochklettern, dann über die Kronen
	b.coins(24, 28, 5)
	# Kronenweg über den Abgrund 31–49 – die Stämme reichen bis in die Tiefe (Rettung beim Sturz)
	b.tree(33, 6)
	b.coins(31, 35, 5)
	b.tree(40, 6)
	b.coins(38, 42, 5)
	b.tree(47, 6)
	b.coins(45, 49, 5)
	b.ground(50, 100)
	# Klippe: 8 Kacheln hoch – nur über den Baum davor erreichbar
	b.pillar(64, 5, 3)
	b.tree(61, 4)
	b.coins(64, 66, 4)
	b.spring(72)
	b.tree(76, 5)             # Feder, dann von unten durch die Krone springen
	b.coins(74, 78, 4)
	b.wall(86, 2, 10)
	b.wall(90, 2, 10)
	b.coin_col(88, 3, 9)
	b.tree(96, 7, 3)
	b.coins(95, 97, 6)
	# Lücke 101–110 mit niedriger Krone als Trittstein
	b.tree(104, 9, 3, 1)
	b.coins(103, 105, 8)
	b.ground(111, 140)
	b.tree(116, 4)            # hoher Kronenweg für Kombos (freiwillig)
	b.tree(124, 4)
	b.arc(119, 3, 3)
	b.coins(114, 118, 3)
	b.coins(122, 126, 3)
	b.spring(132)
	b.coin_col(132, 3, 9)
	b.tree(137, 7, 3)         # Einstieg: hochklettern, dann auf den Kronenweg springen
	b.coins(136, 138, 6)
	# letzter Kronenweg über den Abgrund 141–165
	b.tree(144, 8)
	b.coins(142, 146, 7)
	b.tree(151, 7)
	b.coins(149, 153, 6)
	b.tree(158, 8)
	b.coins(156, 160, 7)
	b.ground(166, 189)
	b.coins(168, 172, 11)
	b.flag(176)
	return b.result()


## Hilfsklasse zum Bauen eines Levels.
class Builder:
	var name: String
	var par: float
	var w: int
	var grid: Array = []  # Zeilen aus einzelnen Zeichen
	var start_cell := Vector2i(2, GROUND - 1)
	var flag_x := -1

	func _init(level_name: String, par_seconds: float, width: int) -> void:
		name = level_name
		par = par_seconds
		w = width
		for y in ROWS:
			var row := []
			row.resize(w)
			row.fill(".")
			grid.append(row)

	func put(x: int, y: int, ch: String) -> void:
		if x >= 0 and x < w and y >= 0 and y < ROWS:
			grid[y][x] = ch

	## Boden von x0 bis x1 (einschließlich), Oberkante in Zeile top.
	func ground(x0: int, x1: int, top: int = GROUND) -> void:
		for x in range(x0, x1 + 1):
			for y in range(top, ROWS):
				put(x, y, "#")

	## Steinblock: linke obere Ecke (x, y), Breite bw, Höhe bh.
	func block(x: int, y: int, bw: int = 1, bh: int = 1) -> void:
		for xx in range(x, x + bw):
			for yy in range(y, y + bh):
				put(xx, yy, "B")

	## Steinsäule vom Boden bis Zeile top.
	func pillar(x: int, top: int, bw: int = 1) -> void:
		block(x, top, bw, GROUND - top)

	## Senkrechte Wand von Zeile top bis bottom (einschließlich).
	func wall(x: int, top: int, bottom: int) -> void:
		block(x, top, 1, bottom - top + 1)

	func spring(x: int, y: int = GROUND - 1) -> void:
		put(x, y, "^")

	func coin(x: int, y: int) -> void:
		put(x, y, "o")

	func coins(x0: int, x1: int, y: int) -> void:
		for x in range(x0, x1 + 1):
			coin(x, y)

	## Münzen senkrecht, jede zweite Zeile.
	func coin_col(x: int, y0: int, y1: int) -> void:
		for y in range(y0, y1 + 1, 2):
			coin(x, y)

	## Münzbogen aus n Münzen ab x, Grundlinie y, zwei Kacheln hoch.
	func arc(x: int, y: int, n: int) -> void:
		for i in n:
			var t := float(i) / maxf(n - 1, 1)
			coin(x + i, y - roundi(sin(t * PI) * 2.0))

	## Eckiger Baum: Krone (Breite cw, Höhe ch) mit Oberkante in Zeile top, Stamm in Spalte x
	## von unter der Krone bis zum Boden – über einem Abgrund bis ganz nach unten.
	## Nach ground() aufrufen, damit der Stamm am Boden endet.
	func tree(x: int, top: int, cw: int = 5, ch: int = 2) -> void:
		var x0 := x - cw / 2
		for yy in range(top, top + ch):
			for xx in range(x0, x0 + cw):
				put(xx, yy, "K" if xx == x else "C")
		var yy := top + ch
		while yy < ROWS and grid[yy][x] != "#" and grid[yy][x] != "B":
			put(x, yy, "T")
			yy += 1

	func start(x: int, y: int = GROUND - 1) -> void:
		start_cell = Vector2i(x, y)

	func flag(x: int) -> void:
		flag_x = x

	func result() -> Dictionary:
		var rows := PackedStringArray()
		for row: Array in grid:
			rows.append("".join(PackedStringArray(row)))
		return {
			"name": name,
			"par": par,
			"rows": rows,
			"width": w,
			"height": ROWS,
			"start": start_cell,
			"flag_x": flag_x,
		}
