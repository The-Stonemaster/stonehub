class_name SGHud
extends Control
## Anzeige von Steingott: Werkzeug oben links, Jahr und Tempo oben rechts, Meldungen rechts,
## Werkzeugleiste unten, darüber die Infozeile zum Feld unter dem Zeiger, mittig oben Hinweise.
## Texte werden nur bei Änderung gesetzt; die Leiste wird nur bei Werkzeugwechsel neu gezeichnet.

const GOLD := Color8(255, 216, 120)
const BAD := Color8(255, 130, 110)
const TICKER := 6
const EVENT_LIFE := 9.0

var tool := 0
var _tool_name: Label
var _tool_sub: Label
var _tool_help: Label
var _tool_icon: Control
var _year: Label
var _speed: Label
var _peoples: Label
var _info: Label
var _info_panel: Panel
var _banner: Label
var _banner_panel: Panel
var _banner_t := 0.0
var _bar: Control
var _ticker: Array[Label] = []
var _ticker_ev: Array[Dictionary] = []
var _last_event := -1
var _hints: HBoxContainer
var _zoom := 1.0
var _zoom_t := 0.0
var _zoom_box: Control


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func setup() -> void:
	# Werkzeug
	var tp := SGUi.panel(GOLD)
	SGUi.place(self, tp, Vector2(16, 14), Vector2(430, 124))
	_tool_icon = Control.new()
	_tool_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SGUi.place(self, _tool_icon, Vector2(28, 26), Vector2(56, 56))
	_tool_icon.draw.connect(func(): draw_tool_icon(_tool_icon, tool, Rect2(Vector2.ZERO, _tool_icon.size), GOLD))
	_tool_name = SGUi.label("", 26)
	SGUi.place(self, _tool_name, Vector2(96, 20))
	_tool_sub = SGUi.label("", 18, GOLD)
	SGUi.place(self, _tool_sub, Vector2(97, 54))
	_tool_help = SGUi.label("", 14, SGUi.DIM)
	_tool_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SGUi.place(self, _tool_help, Vector2(28, 84), Vector2(410, 40))
	# Jahr und Tempo
	var ip := SGUi.panel()
	SGUi.place(self, ip, Vector2(980, 14), Vector2(284, 96))
	_year = SGUi.label("Jahr 0", 26)
	SGUi.place(self, _year, Vector2(996, 20))
	_speed = SGUi.label("", 18, StonehubStyle.ACCENT)
	SGUi.place(self, _speed, Vector2(997, 54))
	_peoples = SGUi.label("", 15, SGUi.DIM)
	SGUi.place(self, _peoples, Vector2(997, 80))
	# Meldungen
	for i in TICKER:
		var l := SGUi.label("", 15, SGUi.TEXT, 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		SGUi.place(self, l, Vector2(470, 122 + i * 24), Vector2(794, 22))
		_ticker.append(l)
	# Hinweis mittig oben
	_banner_panel = SGUi.panel(GOLD)
	SGUi.place(self, _banner_panel, Vector2(440, 128), Vector2(400, 40))
	_banner = SGUi.label("", 19, GOLD)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SGUi.place(self, _banner, Vector2(440, 135), Vector2(400, 28))
	_banner_panel.visible = false
	_banner.visible = false
	# Infozeile
	_info_panel = SGUi.panel()
	SGUi.place(self, _info_panel, Vector2(16, 626), Vector2(760, 34))
	_info = SGUi.label("", 16)
	SGUi.place(self, _info, Vector2(30, 632), Vector2(740, 24))
	# Werkzeugleiste
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SGUi.place(self, _bar, Vector2(16, 668), Vector2(SGDefs.TOOL_COUNT * 62 + 8, 72))
	_bar.draw.connect(_draw_bar)
	# Zoomanzeige (unten rechts; nach einer Änderung kurz hell)
	_zoom_box = Control.new()
	_zoom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SGUi.place(self, _zoom_box, Vector2(1044, 676), Vector2(220, 52))
	_zoom_box.draw.connect(_draw_zoom)
	_hints = SGUi.hints([["A", "Wirken"], ["B", "Abbrechen"], ["LB/RB", "Werkzeug"], ["X", "Tempo"], ["Select", "Völker"], ["Start", "Pause"]], 15)
	SGUi.place(self, _hints, Vector2(18, 752))


func show_zoom(z: float) -> void:
	_zoom = z
	_zoom_t = 1.6
	_zoom_box.queue_redraw()


func _process(delta: float) -> void:
	if _zoom_t > 0.0:
		_zoom_t = maxf(0.0, _zoom_t - delta)
		_zoom_box.queue_redraw()


func _draw_zoom() -> void:
	var lit := clampf(_zoom_t / 0.6, 0.0, 1.0)
	var r := Rect2(Vector2.ZERO, _zoom_box.size)
	var sb := SGUi.box(Color(0.02, 0.05, 0.04, 0.55 + 0.3 * lit), Color(GOLD, 0.25 + 0.6 * lit), 10, 1)
	_zoom_box.draw_style_box(sb, r)
	var font := ThemeDB.fallback_font
	var txt := "Zoom %s×" % String.num(_zoom, 1 if _zoom < 10.0 else 0).replace(".", ",")
	_zoom_box.draw_string(font, Vector2(12, 22), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(SGUi.TEXT, 0.7 + 0.3 * lit))
	_zoom_box.draw_string(font, Vector2(120, 22), "LT / RT", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(SGUi.DIM, 0.8))
	# Leiste von ganz fern (links) bis ganz nah (rechts), logarithmisch
	var x0 := 12.0
	var x1 := r.size.x - 12.0
	var y := 36.0
	_zoom_box.draw_rect(Rect2(x0, y, x1 - x0, 4), Color(1, 1, 1, 0.15))
	var f := clampf(log(_zoom / 0.25) / log(6.0 / 0.25), 0.0, 1.0)
	_zoom_box.draw_rect(Rect2(x0, y, (x1 - x0) * f, 4), Color(GOLD, 0.55 + 0.4 * lit))
	_zoom_box.draw_rect(Rect2(x0 + (x1 - x0) * f - 3, y - 3, 6, 10), Color(GOLD, 0.8 + 0.2 * lit))


func set_tool(t: int, sub: String) -> void:
	if t != tool:
		tool = t
		_bar.queue_redraw()
		_tool_icon.queue_redraw()
	tool = t
	_tool_name.text = SGDefs.TOOL_NAMES[t]
	_tool_sub.text = sub
	_tool_help.text = SGDefs.TOOL_HELP[t]


func set_status(w: SGWorld, speed: int) -> void:
	var y := "Jahr %d" % w.year()
	if _year.text != y:
		_year.text = y
	var sp := "Pause" if speed == 0 else "Tempo %d×" % speed
	if _speed.text != sp:
		_speed.text = sp
	var alive := w.alive_factions().size()
	var wars := 0
	for r: Dictionary in w.relations.values():
		if bool(r["war"]):
			wars += 1
	var pe := "%d Völker · %d Städte · %d %s" % [alive, w.cities.size(), wars, "Krieg" if wars == 1 else "Kriege"]
	if _peoples.text != pe:
		_peoples.text = pe


func set_info(text: String) -> void:
	if _info.text != text:
		_info.text = text
	_info_panel.visible = text != ""
	_info.visible = text != ""


func banner(text: String, sec := 2.5, bad := false) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", BAD if bad else GOLD)
	_banner_t = sec
	_banner.visible = text != ""
	_banner_panel.visible = text != ""


## Meldungen der Welt übernehmen (neue unten anhängen, alte verblassen)
func update_events(w: SGWorld, delta: float) -> void:
	for e: Dictionary in w.events:
		if int(e["n"]) > _last_event:
			_last_event = int(e["n"])
			if bool(e.get("quiet", false)):
				continue
			var copy := e.duplicate()
			copy["life"] = EVENT_LIFE
			_ticker_ev.append(copy)
	while _ticker_ev.size() > TICKER:
		_ticker_ev.remove_at(0)
	var i := 0
	while i < _ticker_ev.size():
		_ticker_ev[i]["life"] = float(_ticker_ev[i]["life"]) - delta
		if float(_ticker_ev[i]["life"]) <= 0.0:
			_ticker_ev.remove_at(i)
		else:
			i += 1
	for k in TICKER:
		var l := _ticker[k]
		if k < _ticker_ev.size():
			var e := _ticker_ev[k]
			l.text = str(e["text"])
			var col: Color = e["col"]
			col = col.lerp(Color.WHITE, 0.35)
			col.a = clampf(float(e["life"]), 0.0, 1.0)
			l.add_theme_color_override("font_color", col)
			l.visible = true
		else:
			l.visible = false
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0:
			_banner.visible = false
			_banner_panel.visible = false


func skip_old_events(w: SGWorld) -> void:
	_last_event = w.event_count - 1
	_ticker_ev.clear()


func _draw_bar() -> void:
	for t in SGDefs.TOOL_COUNT:
		var r := Rect2(t * 62, 6, 56, 56)
		var sel := t == tool
		var sb := SGUi.box(Color(0.02, 0.05, 0.04, 0.9 if sel else 0.75), Color(GOLD if sel else Color(1, 1, 1, 0.2)), 10, 3 if sel else 1)
		_bar.draw_style_box(sb, r)
		draw_tool_icon(_bar, t, r.grow(-8), GOLD if sel else SGUi.DIM)


## Einfache Vektor-Symbole für die Werkzeuge
static func draw_tool_icon(ci: CanvasItem, t: int, r: Rect2, col: Color) -> void:
	var c := r.get_center()
	var s := r.size.x * 0.5
	match t:
		SGDefs.TOOL_LOOK:
			ci.draw_arc(c + Vector2(-0.15, -0.15) * s, s * 0.5, 0, TAU, 20, col, 3.0, true)
			ci.draw_line(c + Vector2(0.2, 0.2) * s, c + Vector2(0.75, 0.75) * s, col, 4.0, true)
		SGDefs.TOOL_TERRAIN:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.9, 0.6) * s, c + Vector2(-0.2, -0.6) * s,
				c + Vector2(0.2, 0.0) * s, c + Vector2(0.45, -0.35) * s, c + Vector2(0.9, 0.6) * s]), col)
			ci.draw_line(c + Vector2(-0.9, 0.8) * s, c + Vector2(0.9, 0.8) * s, Color(0.4, 0.7, 1.0), 3.0)
		SGDefs.TOOL_FACTION:
			ci.draw_line(c + Vector2(-0.5, -0.8) * s, c + Vector2(-0.5, 0.85) * s, col, 3.0)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.45, -0.8) * s, c + Vector2(0.7, -0.5) * s, c + Vector2(-0.45, -0.15) * s]), col)
			ci.draw_line(c + Vector2(-0.85, 0.85) * s, c + Vector2(-0.15, 0.85) * s, col, 3.0)
		SGDefs.TOOL_CITY:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.8, -0.05) * s, c + Vector2(-0.3, -0.55) * s, c + Vector2(0.2, -0.05) * s]), col)
			ci.draw_rect(Rect2(c + Vector2(-0.7, -0.05) * s, Vector2(0.8, 0.8) * s), col)
			ci.draw_rect(Rect2(c + Vector2(0.3, -0.75) * s, Vector2(0.45, 1.5) * s), col)
		SGDefs.TOOL_STORM:
			ci.draw_circle(c + Vector2(-0.35, -0.3) * s, s * 0.35, col)
			ci.draw_circle(c + Vector2(0.2, -0.4) * s, s * 0.42, col)
			ci.draw_rect(Rect2(c + Vector2(-0.7, -0.35) * s, Vector2(1.3, 0.35) * s), col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0.0, 0.05) * s, c + Vector2(-0.25, 0.45) * s,
				c + Vector2(0.1, 0.45) * s, c + Vector2(-0.15, 0.9) * s]), Color8(255, 240, 120), 3.0)
		SGDefs.TOOL_QUAKE:
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.9, 0.1) * s, c + Vector2(-0.5, -0.4) * s,
				c + Vector2(-0.2, 0.5) * s, c + Vector2(0.15, -0.6) * s, c + Vector2(0.45, 0.4) * s, c + Vector2(0.9, -0.1) * s]), col, 3.5)
			ci.draw_line(c + Vector2(-0.9, 0.85) * s, c + Vector2(0.9, 0.85) * s, col, 3.0)
		SGDefs.TOOL_METEOR:
			ci.draw_line(c + Vector2(0.9, -0.9) * s, c + Vector2(-0.1, 0.1) * s, Color(col, 0.6), 6.0)
			ci.draw_circle(c + Vector2(-0.3, 0.3) * s, s * 0.4, col)
		SGDefs.TOOL_BLESS:
			for i in 8:
				var a := i * TAU / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.45, c + Vector2(cos(a), sin(a)) * s * 0.9, col, 2.5)
			ci.draw_circle(c, s * 0.35, col)
		SGDefs.TOOL_CURSE:
			ci.draw_circle(c + Vector2(0, -0.15) * s, s * 0.6, col)
			ci.draw_rect(Rect2(c + Vector2(-0.35, 0.3) * s, Vector2(0.7, 0.45) * s), col)
			var dark := Color(0.05, 0.05, 0.08)
			ci.draw_circle(c + Vector2(-0.25, -0.2) * s, s * 0.15, dark)
			ci.draw_circle(c + Vector2(0.25, -0.2) * s, s * 0.15, dark)
		SGDefs.TOOL_WAR:
			ci.draw_line(c + Vector2(-0.8, -0.8) * s, c + Vector2(0.8, 0.8) * s, col, 4.0)
			ci.draw_line(c + Vector2(0.8, -0.8) * s, c + Vector2(-0.8, 0.8) * s, col, 4.0)
			ci.draw_line(c + Vector2(-0.75, 0.35) * s, c + Vector2(-0.35, 0.75) * s, col, 4.0)
			ci.draw_line(c + Vector2(0.75, 0.35) * s, c + Vector2(0.35, 0.75) * s, col, 4.0)
		SGDefs.TOOL_PEACE:
			ci.draw_arc(c, s * 0.8, 0, TAU, 28, col, 3.5, true)
			ci.draw_line(c + Vector2(0, -0.8) * s, c + Vector2(0, 0.8) * s, col, 3.5)
			ci.draw_line(c, c + Vector2(-0.56, 0.56) * s, col, 3.5)
			ci.draw_line(c, c + Vector2(0.56, 0.56) * s, col, 3.5)
