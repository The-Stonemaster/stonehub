class_name SKResults
extends Control
## Ergebnislisten: Rennergebnis (Platz, Fahrer, Zeit, im Grand Prix die Punkte), Gesamtwertung des Grand Prix
## (Punkte zählen hoch, Reihenfolge rückt nach) und das Zeitfahren (Gesamtzeit, Runden, Rekorde).

const ROW_H := 62.0
const X := 40.0
const W := 720.0

var t := 0.0
var _rows: Array[Control] = []
var _targets: Array[float] = []
var _points_from: Array[int] = []
var _points_to: Array[int] = []
var _point_labels: Array[Label] = []
var _count_t := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func clear() -> void:
	for c in get_children():
		c.queue_free()
	_rows.clear()
	_targets.clear()
	_points_from.clear()
	_points_to.clear()
	_point_labels.clear()
	_count_t = -1.0


func _head(title: String, sub: String) -> void:
	add_child(SKUi.dim_rect(0.3))
	var head := SKUi.panel(SKUi.BG, SKUi.LINE, 0, 0)
	SKUi.place(self, head, Vector2(0, 0), Vector2(1280, 96))
	var band := SKMenu._Checker.new()
	SKUi.place(self, band, Vector2(0, 90), Vector2(1280, 10))
	SKUi.place(self, SKUi.label(title, 38, SKUi.TEXT, 6), Vector2(44, 16))
	SKUi.place(self, SKUi.label(sub, 19, SKUi.GOLD), Vector2(48, 62), Vector2(1000, 26))


func _row(i: int, place: int, k: SKKart, right_text: String, extra := "") -> Control:
	var y := 118.0 + i * ROW_H
	var row := SKUi.panel(Color(0.07, 0.14, 0.1, 0.9) if not k.is_player else Color(SKUi.ACCENT, 0.28),
		Color(1, 1, 1, 0.1) if not k.is_player else SKUi.ACCENT, 10, 2)
	SKUi.place(self, row, Vector2(X, y), Vector2(W, ROW_H - 8))
	var pl := SKUi.pixel("%d." % place, 5.0, SKUi.place_color(place))
	pl.position = Vector2(16, 10)
	row.add_child(pl)
	var c := SKDefs.char_def(k.char_id)
	var sw := ColorRect.new()
	sw.color = c["c1"]
	SKUi.place(row, sw, Vector2(84, 4), Vector2(46, 46))
	var ic := TextureRect.new()
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ic.texture = SKIcons.portrait(k.char_id)
	SKUi.place(row, ic, Vector2(84, 4), Vector2(46, 46))
	var nm := SKUi.label(str(c["name"]) + ("  (du)" if k.is_player else ""), 23, SKUi.TEXT, 3)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	SKUi.place(row, nm, Vector2(146, 0), Vector2(330, ROW_H - 8))
	if extra != "":
		var ex := SKUi.label(extra, 20, SKUi.GOLD, 3)
		ex.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		SKUi.place(row, ex, Vector2(470, 0), Vector2(90, ROW_H - 8))
	var rt := SKUi.label(right_text, 23, SKUi.TEXT, 3)
	rt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	SKUi.place(row, rt, Vector2(500, 0), Vector2(W - 520, ROW_H - 8))
	_rows.append(row)
	_targets.append(y)
	return row


## Rennergebnis. gained: Punkte je Kart-ID (Grand Prix) oder leer.
func show_race(race: SKRace, title: String, sub: String, gained := {}) -> void:
	clear()
	_head(title, sub)
	for i in race.order.size():
		var k := race.order[i]
		var extra := ("+%d" % int(gained.get(k.id, 0))) if not gained.is_empty() else ""
		_row(i, i + 1, k, SKUi.fmt_time(k.finish_time), extra)
	_slide_in()


## Gesamtwertung: totals_before / totals_after je Kart-ID; Reihenfolge nach Punkten (Gleichstand: Startnummer).
func show_standings(race: SKRace, title: String, sub: String, before: Dictionary, after: Dictionary) -> void:
	clear()
	_head(title, sub)
	var ks: Array[SKKart] = race.karts.duplicate()
	ks.sort_custom(func(a: SKKart, b: SKKart) -> bool:
		var pa := int(after.get(a.id, 0))
		var pb := int(after.get(b.id, 0))
		return pa > pb if pa != pb else a.id < b.id)
	for i in ks.size():
		var k := ks[i]
		var place := i + 1
		if i > 0 and int(after.get(k.id, 0)) == int(after.get(ks[i - 1].id, 0)):
			place = int(_rows[i - 1].get_meta("place"))
		var row := _row(i, place, k, "%d" % int(before.get(k.id, 0)))
		row.set_meta("place", place)
		_point_labels.append(row.get_child(row.get_child_count() - 1) as Label)
		_points_from.append(int(before.get(k.id, 0)))
		_points_to.append(int(after.get(k.id, 0)))
	_count_t = 0.0
	_slide_in()


## Zeitfahren: Gesamtzeit, Runden (beste markiert), neue Rekorde.
func show_time_trial(race: SKRace, title: String, rec: Dictionary, old_best: float) -> void:
	clear()
	_head(title, "Zeitfahren · %s" % race.track.def["name"])
	var k := race.player
	var box := SKUi.panel(SKUi.BG, SKUi.LINE, 14, 2)
	SKUi.place(self, box, Vector2(X, 130), Vector2(W, 470))
	var total := SKUi.pixel(SKUi.fmt_time(k.finish_time), 9.0, SKUi.GOLD)
	total.position = Vector2(40, 40)
	box.add_child(total)
	if bool(rec.get("zeit", false)):
		SKUi.place(box, SKUi.label("Neue Bestzeit!", 30, SKUi.GREEN, 5), Vector2(420, 50))
	elif old_best > 0.0:
		SKUi.place(box, SKUi.label("Bestzeit %s" % SKUi.fmt_time(old_best), 22, SKUi.DIM), Vector2(420, 56))
	var best_lap := INF
	for lt in k.lap_times:
		best_lap = minf(best_lap, lt)
	for i in k.lap_times.size():
		var lt: float = k.lap_times[i]
		var col := SKUi.GOLD if lt == best_lap else SKUi.TEXT
		var l := SKUi.label("Runde %d      %s" % [i + 1, SKUi.fmt_time(lt)], 26, col, 3)
		SKUi.place(box, l, Vector2(44, 150 + i * 48))
	if bool(rec.get("runde", false)):
		SKUi.place(box, SKUi.label("Neue beste Runde!", 24, SKUi.GREEN, 4), Vector2(420, 150))
	var c := SKDefs.char_def(k.char_id)
	SKUi.place(box, SKUi.label("%s im %s" % [c["name"], SKDefs.kart_def(k.kart_id)["name"]], 20, SKUi.DIM), Vector2(44, 320))
	if bool(rec.get("zeit", false)):
		SKUi.place(box, SKUi.label("Dein Geist fährt beim nächsten Mal mit.", 20, SKUi.DIM), Vector2(44, 360))


func _slide_in() -> void:
	t = 0.0
	for i in _rows.size():
		_rows[i].position.x = X - 900.0 - i * 120.0


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	for i in _rows.size():
		_rows[i].position.x = lerpf(_rows[i].position.x, X, clampf(delta * 9.0, 0.0, 1.0))
	if _count_t >= 0.0:
		_count_t += delta
		var f := clampf((_count_t - 0.8) / 1.2, 0.0, 1.0)
		for i in _point_labels.size():
			_point_labels[i].text = "%d" % int(roundf(lerpf(_points_from[i], _points_to[i], f)))
		if f >= 1.0:
			_count_t = -1.0
