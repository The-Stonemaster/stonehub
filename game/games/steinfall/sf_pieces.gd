class_name SFPieces
extends RefCounted
## Die sieben Steine von Steinfall mit Drehzuständen und Wandsprüngen nach dem
## Super Rotation System (SRS) der modernen Standardregeln für Fallblock-Spiele.
##
## Koordinaten: x nach rechts, y nach OBEN (y = 0 ist die unterste Reihe des Spielfelds).
## Jeder Stein steckt in einer Box (I: 4×4, O: 2×2, sonst 3×3). Die Position eines Steins ist die
## linke untere Ecke seiner Box; Drehen dreht die Box um ihre Mitte.
## Drehzustände: 0 = Start, 1 = rechts gedreht (R), 2 = auf dem Kopf, 3 = links gedreht (L).

const I := 1
const O := 2
const T := 3
const S := 4
const Z := 5
const J := 6
const L := 7
const TYPES := [I, O, T, S, Z, J, L]
const LETTERS := ["", "I", "O", "T", "S", "Z", "J", "L"]
## Jeder Stein ist ein Edelstein – Farben wie in der Guideline (I türkis, O gelb, T lila …)
const GEM_NAMES := ["", "Aquamarin", "Citrin", "Amethyst", "Smaragd", "Rubin", "Saphir", "Bernstein"]

## Formen je Drehzustand 0, R, 2, L – Zeilen von oben nach unten, „#“ = belegt
const SHAPES := {
	I: [["....", "####", "....", "...."], ["..#.", "..#.", "..#.", "..#."],
		["....", "....", "####", "...."], [".#..", ".#..", ".#..", ".#.."]],
	O: [["##", "##"], ["##", "##"], ["##", "##"], ["##", "##"]],
	T: [[".#.", "###", "..."], [".#.", ".##", ".#."], ["...", "###", ".#."], [".#.", "##.", ".#."]],
	S: [[".##", "##.", "..."], [".#.", ".##", "..#"], ["...", ".##", "##."], ["#..", "##.", ".#."]],
	Z: [["##.", ".##", "..."], ["..#", ".##", ".#."], ["...", "##.", ".##"], [".#.", "##.", "#.."]],
	J: [["#..", "###", "..."], [".##", ".#.", ".#."], ["...", "###", "..#"], [".#.", ".#.", "##."]],
	L: [["..#", "###", "..."], [".#.", ".#.", ".##"], ["...", "###", "#.."], ["##.", ".#.", ".#."]],
}

## Wandsprünge (SRS): Versuche der Reihe nach, der erste freie gilt. Schlüssel „vonnach“,
## y nach oben. Der fünfte Versuch ist der „TST-Kick“ – macht eine T-Spin Mini zur vollen T-Spin.
const KICKS_JLSTZ := {
	"01": [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, -2), Vector2i(-1, -2)],
	"10": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, 2), Vector2i(1, 2)],
	"12": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, 2), Vector2i(1, 2)],
	"21": [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, -2), Vector2i(-1, -2)],
	"23": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, -2), Vector2i(1, -2)],
	"32": [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, 2), Vector2i(-1, 2)],
	"30": [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, 2), Vector2i(-1, 2)],
	"03": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, -2), Vector2i(1, -2)],
}
const KICKS_I := {
	"01": [Vector2i(0, 0), Vector2i(-2, 0), Vector2i(1, 0), Vector2i(-2, -1), Vector2i(1, 2)],
	"10": [Vector2i(0, 0), Vector2i(2, 0), Vector2i(-1, 0), Vector2i(2, 1), Vector2i(-1, -2)],
	"12": [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(2, 0), Vector2i(-1, 2), Vector2i(2, -1)],
	"21": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-2, 0), Vector2i(1, -2), Vector2i(-2, 1)],
	"23": [Vector2i(0, 0), Vector2i(2, 0), Vector2i(-1, 0), Vector2i(2, 1), Vector2i(-1, -2)],
	"32": [Vector2i(0, 0), Vector2i(-2, 0), Vector2i(1, 0), Vector2i(-2, -1), Vector2i(1, 2)],
	"30": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-2, 0), Vector2i(1, -2), Vector2i(-2, 1)],
	"03": [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(2, 0), Vector2i(-1, 2), Vector2i(2, -1)],
}
const NO_KICK := [Vector2i(0, 0)]

static var _cells: Array = []   ## [Stein][Drehzustand] → Array[Vector2i]
static var _min_y: Array = []   ## [Stein][Drehzustand] → unterste belegte Zeile in der Box


static func _ensure() -> void:
	if not _cells.is_empty():
		return
	_cells.resize(TYPES.size() + 1)
	_min_y.resize(TYPES.size() + 1)
	for t: int in TYPES:
		var rots: Array = []
		var mins: Array = []
		for r in 4:
			var rows: Array = SHAPES[t][r]
			var n := rows.size()
			var cells: Array[Vector2i] = []
			var lowest := 99
			for row_i in n:
				var row: String = rows[row_i]
				for col in row.length():
					if row[col] == "#":
						var y := n - 1 - row_i
						cells.append(Vector2i(col, y))
						lowest = mini(lowest, y)
			rots.append(cells)
			mins.append(lowest)
		_cells[t] = rots
		_min_y[t] = mins


## Felder eines Steins im Drehzustand r, relativ zur linken unteren Ecke seiner Box.
static func cells(t: int, r: int) -> Array[Vector2i]:
	_ensure()
	return _cells[t][r]


static func min_y(t: int, r: int) -> int:
	_ensure()
	return _min_y[t][r]


## Wandsprung-Versuche für eine Drehung von → nach.
static func kicks(t: int, from: int, to: int) -> Array:
	if t == O:
		return NO_KICK
	var key := "%d%d" % [from, to]
	return KICKS_I[key] if t == I else KICKS_JLSTZ[key]


## Startspalte der Box: I und O mittig, die übrigen links der Mitte (Guideline).
static func spawn_x(t: int) -> int:
	return 4 if t == O else 3


static func box_size(t: int) -> int:
	return 4 if t == I else (2 if t == O else 3)


## Umriss der belegten Felder (für zentrierte Vorschau): Rect2i(min_x, min_y, breite, höhe)
static func bounds(t: int, r: int = 0) -> Rect2i:
	var mn := Vector2i(99, 99)
	var mx := Vector2i(-99, -99)
	for c in cells(t, r):
		mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
		mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
	return Rect2i(mn, mx - mn + Vector2i.ONE)
