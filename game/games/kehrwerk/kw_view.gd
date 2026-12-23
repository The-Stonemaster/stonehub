class_name KWView
extends Control
## Zeichnet ein Viertel: Meer, Boden, Schrott, Gebäude und Roboter. Der Boden und die Gebäude liegen in Reihen
## (Tiefe x + y). Reihum werden je Bild ein paar Reihen geprüft und nur bei Änderungen neu gezeichnet; dazwischen
## liegen Ebenen für die Roboter, die jedes Bild neu entstehen. Jede Ebene ist ein Zeichenaufruf (KWBatch). Darüber Tageslicht, Wetter, Effekte und der Zeiger.

const ORIGIN := Vector2(568, 152)
const CHECK := 3                         ## so viele Reihen werden je Bild auf Änderungen geprüft
const ROWS := KWTown.W + KWTown.H - 1

class Layer extends Control:
	var paint: Callable
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	func _draw() -> void:
		if paint.is_valid():
			paint.call(self)

var game: KWGame
var town := 0
var cursor := Vector2(12, 9)             ## Zeiger in Feldern
var show_cursor := true
var selected := 0                        ## Nummer des gewählten Roboters
var frac := 1.0                          ## Anteil zwischen zwei Takten
var time := 0.0
var paused := false

var _sea: Layer
var _ground: Array[Layer] = []
var _static: Array[Layer] = []
var _moving: Array[Layer] = []
var _had: Array[bool] = []
var _rows: Array = []                    ## je Tiefe: Roboter dieses Bildes
var _light: Layer
var _top: Layer
var _sign := PackedInt32Array()          ## je Reihe: Kennzahl des zuletzt gezeichneten Stands
var _seen_town := -1
var _next := 0
var _batch := KWBatch.new()
var _fx: Array[Dictionary] = []
var _objects: Array = []                 ## je Tiefe: Gebäude


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sea = _layer(_paint_sea)
	_sign.resize(ROWS)
	for i in ROWS:
		_ground.append(_layer(_paint_ground.bind(i)))
	for i in ROWS:
		_static.append(_layer(_paint_static.bind(i)))
		_moving.append(_layer(_paint_moving.bind(i)))
		_had.append(false)
		_rows.append([])
		_objects.append([])
	_light = _layer(_paint_light)
	_top = _layer(_paint_top)


func _layer(f: Callable) -> Layer:
	var l := Layer.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.paint = f
	add_child(l)
	return l


static func to_screen(c: Vector2) -> Vector2:
	return ORIGIN + Vector2((c.x - c.y) * KWArt.HW, (c.x + c.y) * KWArt.HH + KWArt.HH)


static func to_cell(p: Vector2) -> Vector2:
	var q := p - ORIGIN - Vector2(0, KWArt.HH)
	return Vector2((q.x / KWArt.HW + q.y / KWArt.HH) * 0.5, (q.y / KWArt.HH - q.x / KWArt.HW) * 0.5)


func cursor_cell() -> Vector2i:
	return Vector2i(roundi(cursor.x), roundi(cursor.y))


## Lichterglanz 0 (Tag) … 1 (Abend), auf Zehntel gerundet, damit selten neu gezeichnet wird
func lit() -> float:
	if game == null:
		return 0.0
	return roundf(clampf((game.hour - 17.5) / 2.5, 0.0, 1.0) * 8.0) / 8.0


func town_ref() -> KWTown:
	return game.towns[town]


func robot_pos(r: KWRobot) -> Vector2:
	return to_screen(r.prev.lerp(r.pos, frac))


## Roboter unter einem Bildpunkt (oder null)
func robot_at(p: Vector2, radius := 26.0) -> KWRobot:
	var best: KWRobot = null
	var best_d := radius
	for r in game.robots:
		if r.town == town and r.job != KWRobot.Job.OFF:
			var d := (robot_pos(r) + Vector2(0, -14)).distance_to(p)
			if d < best_d:
				best_d = d
				best = r
	return best


func puff(cell: Vector2, col: Color, words := "") -> void:
	if _fx.size() < 40:
		_fx.append({"p": to_screen(cell), "t": 0.0, "col": col, "text": words, "town": town})


func refresh() -> void:
	_seen_town = -1


func _process(delta: float) -> void:
	if game == null or not is_visible_in_tree():
		return
	if not paused:
		time += delta
	for f in _fx:
		f["t"] = float(f["t"]) + delta
	_fx = _fx.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 1.3)
	var all := town != _seen_town
	if all:
		_seen_town = town
		_index_objects()
	for k in (ROWS if all else CHECK):
		_next = (_next + 1) % ROWS
		var sg := _signature(_next)
		if all or sg != _sign[_next]:
			_sign[_next] = sg
			_ground[_next].queue_redraw()
			_static[_next].queue_redraw()
			if _next == 0:
				_sea.queue_redraw()
	for i in ROWS:
		_rows[i].clear()
	for r in game.robots:
		if r.town == town and r.job != KWRobot.Job.OFF:
			var p := r.prev.lerp(r.pos, frac)
			_rows[clampi(ceili(p.x + p.y - 0.2), 0, ROWS - 1)].append(r)
	for i in ROWS:
		var has: bool = not _rows[i].is_empty()
		if has or _had[i]:
			_moving[i].queue_redraw()
		_had[i] = has
	_light.queue_redraw()
	_top.queue_redraw()


## Kennzahl für alles, was in einer Reihe zu sehen ist: ändert sie sich, wird die Reihe neu gezeichnet.
func _signature(row: int) -> int:
	var t := town_ref()
	var s := int(lit() * 8.0) * 101 + int(t.clean() * 25.0)
	for x in range(maxi(0, row - KWTown.H + 1), mini(row, KWTown.W - 1) + 1):
		var i := (row - x) * KWTown.W + x
		s = (s * 31 + t.mat[i] * 640 + int(t.amount[i]) * 16 + int(t.bloom[i] * 12.0)) & 0x3fffffff
	for o: Dictionary in _objects[row]:
		var art := str(o["art"])
		s = (s * 31 + int(_life_at(t, o) * 12.0) * 2 + int(art.begins_with("projekt:") and game.built.has(art.substr(8)))) & 0x3fffffff
	return s


func _index_objects() -> void:
	for i in ROWS:
		_objects[i].clear()
	for o in town_ref().objects:
		_objects[int(o["x"]) + int(o["y"]) + maxi(int(o["w"]), int(o["h"])) - 1 + (1 if int(o["w"]) == 2 and int(o["h"]) == 2 else 0)].append(o)


# --- Ebenen ------------------------------------------------------------------------------------

func _paint_sea(ci: Control) -> void:
	if game == null:
		return
	var s := ci.size
	var c := town_ref().clean()
	var a := Color8(106, 138, 138).lerp(Color8(96, 196, 204), c)
	var b := Color8(80, 108, 116).lerp(Color8(42, 138, 164), c)
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]), PackedColorArray([a, a, b, b]))
	# Sockel des Viertels
	var w := KWTown.W
	var h := KWTown.H
	var o := ORIGIN
	var L := o + KWArt.v(0, h)
	var B := o + KWArt.v(w, h)
	var R := o + KWArt.v(w, 0)
	KWArt.poly(ci, [L + Vector2(-10, 22), B + Vector2(0, 32), R + Vector2(10, 22), o + Vector2(0, -6)], Color(1, 1, 1, 0.12))
	KWArt.poly(ci, [L, B, B + Vector2(0, 20), L + Vector2(0, 20)], Color8(166, 122, 96))
	KWArt.poly(ci, [B, R, R + Vector2(0, 20), B + Vector2(0, 20)], Color8(134, 96, 82))


func _paint_ground(ci: Control, row: int) -> void:
	if game == null:
		return
	var t := town_ref()
	for x in range(maxi(0, row - KWTown.H + 1), mini(row, KWTown.W - 1) + 1):
		var i := (row - x) * KWTown.W + x
		var life := t.bloom[i]
		if t.is_water(i):
			life = maxf(life, t.clean())
		KWArt.tile(_batch, to_screen(Vector2(x, row - x)), t.ground[i], x, row - x, life)
	_batch.flush(ci)


func _paint_static(ci: Control, row: int) -> void:
	if game == null:
		return
	var t := town_ref()
	var light := lit()
	for x in range(maxi(0, row - KWTown.H + 1), mini(row, KWTown.W - 1) + 1):
		var i := (row - x) * KWTown.W + x
		if t.mat[i] != 0:
			KWArt.trash(_batch, to_screen(Vector2(x, row - x)), t.mat[i] - 1, t.amount[i], i, t.is_water(i))
	for o: Dictionary in _objects[row]:
		var art := str(o["art"])
		KWArt.building(_batch, ORIGIN + KWArt.v(float(o["x"]), float(o["y"])), o, _life_at(t, o),
			art.begins_with("projekt:") and game.built.has(art.substr(8)), light)
	_batch.flush(ci)


## Gebäude bekommen Farbe, wenn ihre Umgebung sauber ist.
func _life_at(t: KWTown, o: Dictionary) -> float:
	var s := 0.0
	var n := 0
	for y in range(int(o["y"]) - 1, int(o["y"]) + int(o["h"]) + 1):
		for x in range(int(o["x"]) - 1, int(o["x"]) + int(o["w"]) + 1):
			if t.inside(Vector2i(x, y)) and t.solid[y * KWTown.W + x] == 0:
				s += t.bloom[y * KWTown.W + x]
				n += 1
	return s / maxi(n, 1)


func _paint_moving(ci: Control, row: int) -> void:
	for r: KWRobot in _rows[row]:
		var p := robot_pos(r)
		if r.id == selected:
			_batch.draw_arc(p, 20, 0, TAU, 28, KWUi.CORAL, 3.0)
		KWArt.robot(_batch, p, r.model, r.face, time + r.id * 1.7, r.job in [KWRobot.Job.GO, KWRobot.Job.HOME], r.job == KWRobot.Job.PICK,
			r.mood, r.job == KWRobot.Job.BROKEN, r.carried() / r.capacity())
	_batch.flush(ci)


func _paint_light(ci: Control) -> void:
	if game == null:
		return
	var h := game.hour
	var full := Rect2(Vector2.ZERO, ci.size)
	if h < 8.0:
		ci.draw_rect(full, Color(1.0, 0.72, 0.5, 0.16 * (8.0 - h) / 2.0))
	elif h > 16.5:
		ci.draw_rect(full, Color(1.0, 0.5, 0.3, 0.10 * clampf((h - 16.5) / 2.0, 0.0, 1.0)))
		ci.draw_rect(full, Color(0.06, 0.08, 0.30, 0.42 * clampf((h - 18.0) / 2.5, 0.0, 1.0)))
	_glow(ci)
	var w := game.weather
	if w == "wolken":
		ci.draw_rect(full, Color(0.4, 0.46, 0.55, 0.08))
	elif w == "hitze":
		ci.draw_rect(full, Color(1.0, 0.8, 0.3, 0.08))
	elif w == "regen" or w == "sturm":
		ci.draw_rect(full, Color(0.16, 0.22, 0.36, 0.2 if w == "regen" else 0.3))
		var pts := PackedVector2Array()
		var n := 70 if w == "regen" else 130
		var slant := Vector2(-5, 16) if w == "regen" else Vector2(-14, 15)
		for i in n:
			var x := fposmod(i * 197.3 - time * (120.0 if w == "regen" else 520.0), ci.size.x + 60.0)
			var y := fposmod(i * 91.7 + time * (620.0 + i % 5 * 40.0), ci.size.y)
			pts.append(Vector2(x, y))
			pts.append(Vector2(x, y) + slant)
		ci.draw_multiline(pts, Color(0.8, 0.92, 1.0, 0.4), 1.5)


## Warme Lichtkreise um Laternen, Werkhof und fertige Projekte, wenn es dunkel wird
func _glow(ci: Control) -> void:
	var l := lit()
	if l <= 0.0:
		return
	for o in town_ref().objects:
		var art := str(o["art"])
		var p := ORIGIN + KWArt.v(float(o["x"]) + float(o["w"]) * 0.5, float(o["y"]) + float(o["h"]) * 0.5)
		if art == "laterne":
			for r: float in [34.0, 20.0, 9.0]:
				_batch.draw_circle(p + Vector2(0, -38), r, Color(1.0, 0.82, 0.42, 0.16 * l))
			KWArt.ellipse(_batch, p, 40, 19, Color(1.0, 0.82, 0.42, 0.13 * l))
		elif art == "depot" or art.begins_with("projekt:") and game.built.has(art.substr(8)):
			for r: float in [62.0, 42.0]:
				KWArt.ellipse(_batch, p + Vector2(0, 8), r, r * 0.55, Color(1.0, 0.80, 0.45, 0.12 * l), 22)
		elif art == "haus" and int(o["v"]) % 2 == 0:
			KWArt.ellipse(_batch, p + Vector2(-14, 12), 22, 13, Color(1.0, 0.82, 0.45, 0.16 * l))
	_batch.flush(ci)


func _paint_top(ci: Control) -> void:
	if game == null:
		return
	var t := town_ref()
	for c in t.flags:
		var p := to_screen(Vector2(c))
		ci.draw_line(p, p + Vector2(0, -32), KWUi.INK, 2.5)
		var wv := sin(time * 5.0) * 2.0
		KWArt.poly(ci, [p + Vector2(1, -32), p + Vector2(17, -27 + wv), p + Vector2(1, -21)], KWUi.CORAL)
	if show_cursor:
		var c := cursor_cell()
		var p := to_screen(Vector2(c))
		var g := 1.0 + sin(time * 5.0) * 0.06
		var pts := PackedVector2Array([p + Vector2(0, -12) * g, p + Vector2(24, 0) * g, p + Vector2(0, 12) * g, p + Vector2(-24, 0) * g, p + Vector2(0, -12) * g])
		ci.draw_polyline(pts, KWUi.INK, 6.0)
		ci.draw_polyline(pts, KWUi.CREAM, 3.0)
	for r in game.robots:
		if r.town != town or r.job == KWRobot.Job.OFF:
			continue
		var p := robot_pos(r) + Vector2(0, -52)
		if r.job == KWRobot.Job.BROKEN:
			ci.draw_circle(p + Vector2(0, sin(time * 6.0) * 3.0), 12, KWUi.BAD)
			KWUi.text(ci, p + Vector2(-12, 7 + sin(time * 6.0) * 3.0), "!", 20, KWUi.INK, HORIZONTAL_ALIGNMENT_CENTER, 24)
		elif r.job == KWRobot.Job.CHARGE or r.job == KWRobot.Job.SERVICE or r.job == KWRobot.Job.WAIT:
			var v := r.battery if r.job == KWRobot.Job.CHARGE else (1.0 - r.timer / 9.0 if r.job == KWRobot.Job.SERVICE else 1.0)
			KWUi.bar(ci, Rect2(p.x - 14, p.y, 28, 6), v, KWUi.MINT if r.job == KWRobot.Job.CHARGE else (KWUi.GOLD if r.job == KWRobot.Job.SERVICE else KWUi.BAD))
		if r.id == selected:
			var w := KWUi.text_w(r.title, 15) + 16
			KWUi.box(ci, Rect2(p.x - w * 0.5, p.y - 24, w, 21), KWUi.INK, Color.TRANSPARENT, 10)
			KWUi.text(ci, Vector2(p.x - w * 0.5, p.y - 8), r.title, 15, KWUi.CREAM, HORIZONTAL_ALIGNMENT_CENTER, w)
	for f in _fx:
		if int(f["town"]) != town:
			continue
		var k := float(f["t"]) / 1.3
		var p: Vector2 = f["p"]
		var col: Color = f["col"]
		for i in 5:
			var d := Vector2.from_angle(i * TAU / 5 + 0.4) * Vector2(1, 0.55) * (6 + 24 * k)
			KWUi.star(ci, p + d + Vector2(0, -8 - 14 * k), 4.0 * (1.0 - k) + 0.6, Color(col, 1.0 - k))
		if str(f["text"]) != "":
			KWUi.text(ci, p + Vector2(-40, -22 - 26 * k), str(f["text"]), 16, Color(KWUi.CREAM, 1.0 - k), HORIZONTAL_ALIGNMENT_CENTER, 80)
