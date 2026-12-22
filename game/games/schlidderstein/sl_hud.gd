class_name SLHud
extends Control
## Anzeige beim Fahren: oben Serie mit Multiplikator und 4-s-Balken, Mitte Meldungen, unten rechts Drehzahlmesser,
## unten links Punktekonto, Gebiet und markierte Aufgabe, oben rechts die laufende Aufgabe.

const RED_FROM := 0.88

var car: SLCar
var score: SLScore
var save: SLSave
var tasks: SLTasks
var place_name := ""
var compass := NAN            ## Richtung zur markierten Aufgabe (rad, 0 = voraus)
var compass_text := ""
var hold := 0.0               ## Y gehalten (0–1)
var _pts: PixelText
var _mul: PixelText
var _ang: PixelText
var _gear: PixelText
var _spd: PixelText
var _konto: PixelText
var _bar: _Bar
var _gauge: _Gauge
var _msgs: Array = []
var _big: PixelText
var _big2: PixelText
var _big_t := 0.0
var _big_len := 1.0
var _place: Label
var _notes: VBoxContainer
var _task: _TaskBox
var _comp: _Compass
var _hint: Label
var _konto_v := 0.0
var _shown := 0.0
var _pulse := 0.0
var _hint_t := 0.0


func setup(p_save: SLSave) -> void:
	save = p_save
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar = _Bar.new()
	_bar.h = self
	SLUi.place(self, _bar, Vector2(420, 18), Vector2(440, 150))
	_pts = SLUi.pixel("", 6.0, SLUi.SMOKE, PixelText.Align.CENTER)
	_pts.position = Vector2(640, 32)
	_pts.skew = -0.16
	add_child(_pts)
	_mul = SLUi.pixel("", 4.0, SLUi.ACCENT, PixelText.Align.CENTER)
	_mul.position = Vector2(640, 88)
	_mul.skew = -0.16
	add_child(_mul)
	_ang = SLUi.pixel("", 2.4, SLUi.SMOKE, PixelText.Align.CENTER)
	_ang.position = Vector2(640, 146)
	add_child(_ang)
	_gauge = _Gauge.new()
	_gauge.h = self
	SLUi.place(self, _gauge, Vector2(1026, 556), Vector2(230, 230))
	_gear = SLUi.pixel("N", 7.0, SLUi.SMOKE, PixelText.Align.CENTER)
	_gear.position = Vector2(1141, 636)
	add_child(_gear)
	_spd = SLUi.pixel("0", 4.0, SLUi.SMOKE, PixelText.Align.RIGHT)
	_spd.position = Vector2(1166, 716)
	add_child(_spd)
	var kmh := SLUi.pixel("KM/H", 1.6, SLUi.DIM)
	kmh.position = Vector2(1171, 732)
	add_child(kmh)
	SLUi.place(self, SLUi.panel(SLUi.BG_SOFT, SLUi.LINE, 8, 2, false), Vector2(28, 690), Vector2(330, 84))
	_konto = SLUi.pixel("0", 3.0, SLUi.GOLD)
	_konto.position = Vector2(46, 704)
	add_child(_konto)
	_place = SLUi.label("", 18, SLUi.TEXT, 3)
	SLUi.place(self, _place, Vector2(46, 736), Vector2(300, 28))
	_big = SLUi.pixel("", 6.0, SLUi.SMOKE, PixelText.Align.CENTER)
	_big.position = Vector2(640, 226)
	_big.skew = -0.16
	add_child(_big)
	_big2 = SLUi.pixel("", 3.0, SLUi.SMOKE, PixelText.Align.CENTER)
	_big2.position = Vector2(640, 284)
	add_child(_big2)
	_notes = VBoxContainer.new()
	_notes.add_theme_constant_override("separation", 8)
	_notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SLUi.place(self, _notes, Vector2(28, 28), Vector2(360, 200))
	_task = _TaskBox.new()
	_task.h = self
	SLUi.place(self, _task, Vector2(926, 24), Vector2(328, 156))
	_comp = _Compass.new()
	_comp.h = self
	SLUi.place(self, _comp, Vector2(28, 590), Vector2(330, 90))
	_hint = SLUi.label("", 20, SLUi.TEXT, 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.05, 0.72)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_hint.add_theme_stylebox_override("normal", sb)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_hint)
	_hint.position = Vector2(692, 742)


func attach(p_car: SLCar, p_score: SLScore, p_tasks: SLTasks) -> void:
	car = p_car
	score = p_score
	tasks = p_tasks
	_konto_v = save.konto
	_shown = 0.0
	_big_t = 0.0
	_big.text = ""
	_big2.text = ""
	_hint_t = 0.0
	for c in _notes.get_children():
		c.queue_free()


## Große Meldung in der Mitte.
func big(text: String, sub := "", col := SLUi.SMOKE, time := 1.4) -> void:
	_big.text = text
	_big.color = col
	_big.px = 6.0 if text.length() < 18 else 4.5
	_big2.text = sub
	_big2.color = col.lightened(0.3)
	_big_t = time
	_big_len = time


## Kleine Meldung oben links (Freischaltungen, Rekorde).
func note(text: String, col := SLUi.GOLD) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = SLUi.BG
	sb.border_color = col
	sb.border_width_left = 5
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(SLUi.label(text, 19, SLUi.TEXT))
	p.set_meta("t", 5.0)
	_notes.add_child(p)
	if _notes.get_child_count() > 5:
		_notes.get_child(0).queue_free()


func hint(text: String, time := 3.0) -> void:
	_hint.text = text
	_hint.reset_size()
	_hint.position.x = 692.0 - _hint.size.x / 2.0
	_hint_t = time


func update(dt: float) -> void:
	if car == null:
		return
	_pulse += dt
	# Serie
	var on := score.active
	_shown = lerpf(_shown, score.open_points, 1.0 - exp(-14.0 * dt)) if on else 0.0
	_pts.visible = on
	_mul.visible = on
	_ang.visible = on
	_bar.visible = on
	if on:
		_pts.text = SLUi.fmt_num(maxf(_shown, 0.0))
		_mul.text = ("×%.1f" % score.mult).replace(".", ",")
		var k := clampf((score.mult - 1.0) / 9.0, 0.0, 1.0)
		_mul.px = 3.6 + k * 2.4
		_mul.color = SLUi.ACCENT.lerp(SLUi.GOLD, k)
		_ang.text = "%d°   +%s" % [int(score.angle), SLUi.fmt_num(score.drift_points)] if score.drifting else ""
		_ang.text = _ang.text.replace("°", " GRAD")
		_bar.queue_redraw()
	# Drehzahlmesser
	_gauge.queue_redraw()
	_gear.text = "R" if car.gear < 0 else ("N" if car.gear == 0 else str(car.gear))
	_gear.color = SLUi.RED if car.rpm > float(car.d["red"]) * 0.95 else SLUi.SMOKE
	_spd.text = str(int(car.kmh()))
	# Konto
	_konto_v = save.konto if absf(save.konto - _konto_v) < 1.0 else lerpf(_konto_v, save.konto, 1.0 - exp(-5.0 * dt))
	_konto.text = SLUi.fmt_num(_konto_v)
	_place.text = place_name
	# Meldungen
	if _big_t > 0.0:
		_big_t -= dt
		var a := clampf(_big_t * 3.0, 0.0, 1.0)
		var s := 1.0 + 0.35 * clampf(1.0 - (_big_len - _big_t) * 7.0, 0.0, 1.0)
		_big.modulate.a = a
		_big2.modulate.a = a
		_big.scale = Vector2(s, s)
		if _big_t <= 0.0:
			_big.text = ""
			_big2.text = ""
	if _hint_t > 0.0:
		_hint_t -= dt
		_hint.modulate.a = clampf(_hint_t * 2.0, 0.0, 1.0)
	else:
		_hint.modulate.a = 0.0
	for c: Control in _notes.get_children():
		var t: float = float(c.get_meta("t")) - dt
		c.set_meta("t", t)
		c.modulate.a = clampf(t * 2.0, 0.0, 1.0)
		if t <= 0.0:
			c.queue_free()
	_task.visible = tasks != null and not tasks.current.is_empty()
	if _task.visible:
		_task.queue_redraw()
	_comp.visible = not is_nan(compass)
	if _comp.visible:
		_comp.queue_redraw()


## Schräger Rahmen mit Chromkante.
static func frame(ci: CanvasItem, r: Rect2, cut := 16.0) -> void:
	var a := r.position
	var b := r.end
	var pts := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(cut, 0), Vector2(a.x, b.y)])
	ci.draw_colored_polygon(pts, Color(0.03, 0.06, 0.05, 0.72))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(0.1, 0.12, 0.12, 0.9), 4.0, true)
	ci.draw_polyline(pts, Color(0.82, 0.88, 0.9, 0.85), 1.6, true)


class _Bar extends Control:
	var h: SLHud

	func _draw() -> void:
		SLHud.frame(self, Rect2(0, 0, size.x, 104))
		var k := h.score.time_left() / SLScore.PAUSE_MAX
		var w := size.x - 60.0
		var y := 111.0
		draw_rect(Rect2(20, y, w + 8, 13), Color(0.03, 0.05, 0.05, 0.8))
		var c := SLUi.GREEN if h.score.drifting else SLUi.ACCENT
		if h.score.time_left() < 1.0:
			c = SLUi.RED.lightened(0.35 * (0.5 + 0.5 * sin(h._pulse * 22.0)))
		draw_rect(Rect2(24, y + 3, w * k, 7), c)


class _Gauge extends Control:
	var h: SLHud
	const A0 := PI * 0.75
	const A1 := PI * 2.12

	func _draw() -> void:
		var car := h.car
		var c := size / 2.0
		var r := 106.0
		var red := float(car.d["red"])
		var top := ceilf(red * 1.08 / 1000.0) * 1000.0
		draw_circle(c, r, Color(0.03, 0.05, 0.05, 0.75))
		draw_arc(c, r, 0, TAU, 64, Color(0.12, 0.14, 0.14), 7.0, true)
		draw_arc(c, r, 0, TAU, 64, Color(0.8, 0.86, 0.88), 2.2, true)
		draw_arc(c, r - 14.0, lerpf(A0, A1, red * SLHud.RED_FROM / top), A1, 20, SLUi.RED, 8.0, true)
		var f := get_theme_default_font()
		for i in int(top / 1000.0) + 1:
			var a := lerpf(A0, A1, i * 1000.0 / top)
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * (r - 9.0), c + d * (r - 21.0), SLUi.SMOKE, 2.5, true)
			draw_string(f, c + d * (r - 34.0) + Vector2(-8, 6), str(i), HORIZONTAL_ALIGNMENT_CENTER, 16, 15, SLUi.DIM)
		if float(car.d["turbo"]) > 0.0:
			draw_arc(c, r - 48.0, PI * 0.8, PI * 1.35, 20, Color(1, 1, 1, 0.15), 5.0, true)
			draw_arc(c, r - 48.0, PI * 0.8, PI * (0.8 + 0.55 * clampf(car.boost, 0.02, 1.0)), 20, SLUi.BLUE, 5.0, true)
		var a := lerpf(A0, A1, clampf(car.rpm / top, 0.0, 1.0))
		var d := Vector2(cos(a), sin(a))
		draw_line(c + d * 40.0, c + d * (r - 12.0), SLUi.ACCENT, 4.0, true)
		if car.rpm > red * 0.93:
			draw_circle(c + Vector2(0, -r - 1.0), 8.0, SLUi.RED if fmod(h._pulse, 0.12) < 0.07 else Color(0.3, 0.05, 0.05))
		if car.stalled:
			draw_string(f, Vector2(0, size.y - 6), "Abgewürgt – Kupplung", HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, SLUi.RED)
		elif car.automatic:
			draw_string(f, Vector2(0, size.y - 24), "AUTO", HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, SLUi.GREEN)


class _TaskBox extends Control:
	var h: SLHud

	func _draw() -> void:
		var t := h.tasks
		if t == null or t.current.is_empty():
			return
		SLHud.frame(self, Rect2(Vector2.ZERO, size))
		var f := get_theme_default_font()
		var e := t.current
		draw_string(f, Vector2(26, 32), str(e["name"]), HORIZONTAL_ALIGNMENT_LEFT, 280, 21, SLUi.ACCENT)
		if t.kind == "serie":
			draw_multiline_string(f, Vector2(22, 60), str(e["text"]), HORIZONTAL_ALIGNMENT_LEFT, 290, 17, 2, SLUi.TEXT)
			var g := float(e["wert"])
			draw_rect(Rect2(20, 104, 280, 10), Color(1, 1, 1, 0.12))
			draw_rect(Rect2(20, 104, 280 * clampf(t.progress / g, 0.0, 1.0), 10), SLUi.GOLD)
			var txt := SLUi.fmt_num(t.progress) if g >= 100.0 else ("%.1f" % t.progress).replace(".", ",")
			draw_string(f, Vector2(18, 140), "%s / %s" % [txt, SLUi.fmt_num(g)], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, SLUi.TEXT)
			return
		var v := t.points if t.kind == "zone" else float(t.hits)
		var z: Array = e["ziele"]
		var lv := SLTasks.level_for(e, v)
		var main := SLUi.fmt_num(v) if t.kind == "zone" else "%d Treffer · Tor %d/%d" % [t.hits, t.gate_i + 1, (e["gates"] as Array).size()]
		draw_string(f, Vector2(22, 68), main, HORIZONTAL_ALIGNMENT_LEFT, -1, 28 if t.kind == "zone" else 21, SLUi.medal_color(lv) if lv > 0 else SLUi.TEXT)
		if t.kind == "zone":
			draw_string(f, Vector2(22, 66), ("×%.1f" % t.zmult).replace(".", ","), HORIZONTAL_ALIGNMENT_RIGHT, 284, 20, SLUi.ACCENT)
		var gold := float(z[2])
		draw_rect(Rect2(18, 88, 286, 9), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(18, 88, 286 * clampf(v / gold, 0.0, 1.0), 9), SLUi.ACCENT)
		for k in 3:
			var x := 18.0 + 286.0 * float(z[k]) / gold
			draw_rect(Rect2(x - 2, 84, 3, 17), SLUi.medal_color(k + 1))
			draw_circle(Vector2(26 + k * 98, 124), 7, SLUi.medal_color(k + 1))
			draw_string(f, Vector2(38 + k * 98, 130), SLUi.fmt_num(z[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, SLUi.DIM)
		if h.hold > 0.15:
			draw_arc(Vector2(300, 26), 11, -PI / 2.0, -PI / 2.0 + TAU * h.hold, 20, SLUi.ACCENT, 4.0, true)


class _Compass extends Control:
	var h: SLHud

	func _draw() -> void:
		SLHud.frame(self, Rect2(0, 10, size.x, 74))
		var c := Vector2(50, 47)
		var d := Vector2(sin(h.compass), -cos(h.compass))
		var r := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([c + d * 24, c - d * 14 + r * 15, c - d * 6, c - d * 14 - r * 15]), SLUi.ACCENT)
		var f := get_theme_default_font()
		draw_multiline_string(f, Vector2(92, 42), h.compass_text, HORIZONTAL_ALIGNMENT_LEFT, 226, 17, 2, SLUi.TEXT)
