class_name OWOverview
extends Control
## Übersicht mit drei Reitern (LB/RB): Missionen (alle mit Tipp und Belohnung), Technologien (Sternkarten
## ausgeben, neues Sonnensystem beginnen) und Statistik. Hoch/runter wählt, A kauft bzw. bestätigt, B schließt.

signal closed
signal prestige_requested
signal tech_bought(key: String)

const TABS := ["Missionen", "Technologien", "Statistik"]
const RECT := Rect2(90, 56, 1100, 690)
const LIST := Rect2(120, 150, 560, 520)
const ROW_H := 40.0
const ROWS := 13
const REPEAT_DELAY := 0.3
const REPEAT_RATE := 0.08

var game: OWGame
var tab := 0
var index := 0
var active := false
var _first := 0
var _rows: Array[Label] = []
var _vals: Array[Label] = []
var _tabs: Array[Label] = []
var _hl: Panel
var _detail: RichTextLabel
var _head: Label
var _dir := 0
var _t := 0.0
var _next := 0.0
var _opened := -1
var _refresh_t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false
	add_child(OWUi.dim_rect(0.7))
	OWUi.place(self, OWUi.panel(), RECT.position, RECT.size)
	for i in TABS.size():
		var l := OWUi.label(TABS[i], 26)
		OWUi.place(self, l, Vector2(130 + i * 210, 74))
		_tabs.append(l)
	_head = OWUi.label("", 17, OWUi.GOLD)
	OWUi.place(self, _head, Vector2(124, 116), Vector2(560, 26))
	_hl = StonehubStyle.make_highlight()
	add_child(_hl)
	for i in ROWS:
		var l := OWUi.label("", 19)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		OWUi.place(self, l, Vector2(LIST.position.x + 18, LIST.position.y + i * ROW_H), Vector2(LIST.size.x - 150, ROW_H - 4))
		_rows.append(l)
		var v := OWUi.label("", 16, OWUi.DIM)
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		OWUi.place(self, v, Vector2(LIST.position.x + 18, LIST.position.y + i * ROW_H), Vector2(LIST.size.x - 30, ROW_H - 4))
		_vals.append(v)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.scroll_active = false
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_theme_font_size_override("normal_font_size", 18)
	_detail.add_theme_font_size_override("bold_font_size", 21)
	_detail.add_theme_color_override("default_color", OWUi.TEXT)
	OWUi.place(self, _detail, Vector2(720, 116), Vector2(440, 560))
	OWUi.place(self, OWUi.hints([["LB/RB", "Reiter"], ["A", "Auswählen"], ["B", "Zurück"]], 16), Vector2(124, 692))


func open(t := -1) -> void:
	if t >= 0:
		tab = t
	visible = true
	active = true
	_opened = Engine.get_process_frames()
	index = 0
	if tab == 0 and game != null:
		index = mini(game.mission, OWDefs.MISSIONS.size() - 1)
	_first = 0
	_dir = _poll_dir()
	_render()


func close() -> void:
	visible = false
	active = false


func entries() -> Array:
	var out: Array = []
	match tab:
		0:
			for i in OWDefs.MISSIONS.size():
				var m: Dictionary = OWDefs.MISSIONS[i]
				var v := "erfüllt" if i < game.mission else (game.mission_value_text(i) if i == game.mission else "")
				var title := "%d  %s" % [i + 1, m["name"]] if i <= game.mission else "%d  ???" % (i + 1)
				out.append([title, v, i < game.mission])
		1:
			var gain := game.prestige_gain()
			out.append(["Neues Sonnensystem beginnen", ("+%d Sternkarten" % gain) if gain > 0 else "ab %s Dyson" % OWDefs.pct(OWDefs.PRESTIGE_MIN), gain > 0])
			for t in OWDefs.TECHS:
				var k := str(t["key"])
				var lv := game.tech(k)
				var p := game.tech_price(k)
				var v := "Stufe %d/%d" % [lv, int(t["max"])]
				if p >= 0:
					v += " · %d SK" % p
				out.append([str(t["name"]), v, p >= 0 and game.sternkarten >= p])
		2:
			for line in _stats():
				out.append([line[0], line[1], true])
	return out


func _stats() -> Array:
	var s := game.stats
	return [
		["Sonnensystem", "%d · %s" % [game.system_no, OWDefs.system_name(game.system_no)]],
		["Spielzeit in diesem System", OWDefs.duration(game.time_run)],
		["Spielzeit gesamt", OWDefs.duration(game.time_total)],
		["davon offline", OWDefs.duration(game.offline_total)],
		["Starts von der Erde", OWDefs.fmt(float(s.get("starts", 0.0)))],
		["Metall per Fracht ins All", OWDefs.t(float(s.get("fracht_metall", 0.0)))],
		["Metall im All gewonnen", OWDefs.t(float(s.get("all_metall", 0.0)))],
		["Treibstoff im All gewonnen", OWDefs.t(float(s.get("all_treibstoff", 0.0)))],
		["Über Routen geliefert", OWDefs.t(float(s.get("route_t", 0.0)))],
		["Replikatoren (Stufen)", OWDefs.fmt(float(game.levels_of("replikator")))],
		["Dyson-Segmente", "%s / %s" % [OWDefs.fmt(float(game.segments)), OWDefs.fmt(float(OWDefs.DYSON_TOTAL))]],
		["Sternkarten (gesamt erhalten)", "%d (%d)" % [game.sternkarten, game.sternkarten_total]],
	]


func _poll_dir() -> int:
	var d := 0
	if Input.is_action_pressed("sh_up"):
		d -= 1
	if Input.is_action_pressed("sh_down"):
		d += 1
	return d


func _process(delta: float) -> void:
	if not active or game == null:
		return
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.25
		_render()
	if Engine.get_process_frames() == _opened:
		return
	var d := _poll_dir()
	var step := 0
	if d != _dir:
		_dir = d
		_t = 0.0
		_next = REPEAT_DELAY
		step = d
	elif d != 0:
		_t += delta
		if _t >= _next:
			_next += REPEAT_RATE
			step = d
	if step != 0:
		move(step)
	if Input.is_action_just_pressed("sh_tab_prev") or Input.is_action_just_pressed("sh_left"):
		set_tab(posmod(tab - 1, TABS.size()))
	elif Input.is_action_just_pressed("sh_tab_next") or Input.is_action_just_pressed("sh_right"):
		set_tab(posmod(tab + 1, TABS.size()))
	if Input.is_action_just_pressed("sh_accept"):
		choose()
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("ow_menu_back", -2.0)
		closed.emit()


func set_tab(t: int) -> void:
	tab = t
	index = 0 if tab != 0 else mini(game.mission, OWDefs.MISSIONS.size() - 1)
	_first = 0
	StonehubSound.play("ow_menu_move", -3.0)
	_render()


func move(d: int) -> void:
	var n := entries().size()
	var ni := clampi(index + d, 0, maxi(n - 1, 0))
	if ni != index:
		index = ni
		StonehubSound.play("ow_menu_move", -4.0)
		_render()


func choose() -> void:
	if tab != 1:
		return
	if index == 0:
		if game.can_prestige():
			StonehubSound.play("ow_menu_accept", -2.0)
			prestige_requested.emit()
		else:
			StonehubSound.play("ow_error", -6.0)
		return
	var k := str(OWDefs.TECHS[index - 1]["key"])
	if game.buy_tech(k):
		StonehubSound.play("ow_tech", -2.0)
		tech_bought.emit(k)
	else:
		StonehubSound.play("ow_error", -6.0)
	_render()


func _render() -> void:
	if game == null:
		return
	for i in _tabs.size():
		_tabs[i].add_theme_color_override("font_color", OWUi.TEXT if i == tab else OWUi.DIM)
	var e := entries()
	index = clampi(index, 0, maxi(e.size() - 1, 0))
	if index < _first:
		_first = index
	elif index >= _first + ROWS:
		_first = index - ROWS + 1
	_first = clampi(_first, 0, maxi(e.size() - ROWS, 0))
	for i in ROWS:
		var k := _first + i
		if k < e.size():
			var sel := k == index
			_rows[i].text = str(e[k][0])
			_vals[i].text = str(e[k][1])
			var ok: bool = e[k][2]
			_rows[i].add_theme_color_override("font_color", OWUi.TEXT if sel else (OWUi.DIM if ok or tab != 1 else Color(OWUi.DIM, 0.55)))
			_vals[i].add_theme_color_override("font_color", StonehubStyle.ACCENT if sel else OWUi.DIM)
		else:
			_rows[i].text = ""
			_vals[i].text = ""
	_hl.position = Vector2(LIST.position.x, LIST.position.y + (index - _first) * ROW_H)
	_hl.size = Vector2(LIST.size.x, ROW_H - 4)
	_hl.visible = e.size() > 0
	match tab:
		0:
			_head.text = "Mission %d von %d" % [mini(game.mission + 1, OWDefs.MISSIONS.size()), OWDefs.MISSIONS.size()]
		1:
			_head.text = "Sternkarten: %d · System %d (%s)" % [game.sternkarten, game.system_no, OWDefs.system_name(game.system_no)]
		2:
			_head.text = "Statistik"
	_detail.text = _detail_text()


func _detail_text() -> String:
	match tab:
		0:
			var m: Dictionary = OWDefs.MISSIONS[index]
			if index > game.mission:
				return OWPanel.c(OWUi.DIM, "Noch nicht freigeschaltet.")
			var t := "[b]%s[/b]\n%s\n\n" % [m["name"], m["text"]]
			t += OWPanel.c(OWUi.DIM, str(m["tipp"])) + "\n\n"
			var rw: Dictionary = m.get("reward", {})
			var parts: Array[String] = []
			for p in rw:
				for r in rw[p]:
					parts.append("%s %s (%s)" % [OWDefs.t(float(rw[p][r])), OWDefs.RES_NAME[r], "Erde" if p == "erde" else "All"])
			match str(m.get("unlock", "")):
				"automatik":
					parts.append("Startautomatik")
				"tanken":
					parts.append("Orbitales Tanken")
			if not parts.is_empty():
				t += "Belohnung: " + OWPanel.c(OWUi.GOLD, ", ".join(parts))
			if index < game.mission:
				t += "\n\n" + OWPanel.c(Color8(120, 255, 140), "Erfüllt.")
			return t
		1:
			if index == 0:
				var t := "[b]Neues Sonnensystem[/b]\nDu ziehst weiter: Lager, Gebäude, Stationen und die Sphäre bleiben zurück. "
				t += "Sternkarten und Technologien nimmst du mit.\n\n"
				t += "Sternkarten: 2 je 10 % der Sphäre, +10 für eine vollständige Sphäre.\n\n"
				if game.can_prestige():
					t += OWPanel.c(OWUi.GOLD, "Jetzt: +%d Sternkarten" % game.prestige_gain())
				else:
					t += OWPanel.c(OWUi.DIM, "Noch nicht möglich – die Sphäre ist bei %s." % OWDefs.pct(game.dyson_frac()))
				return t
			var td: Dictionary = OWDefs.TECHS[index - 1]
			var k := str(td["key"])
			var t2 := "[b]%s[/b]\n%s\n\nStufe %d von %d" % [td["name"], td["desc"], game.tech(k), int(td["max"])]
			var p := game.tech_price(k)
			if p >= 0:
				t2 += "\nNächste Stufe: " + OWPanel.c(OWUi.GOLD if game.sternkarten >= p else OWUi.BAD, "%d Sternkarten" % p)
			else:
				t2 += "\n" + OWPanel.c(Color8(120, 255, 140), "Voll ausgebaut.")
			return t2
	return OWPanel.c(OWUi.DIM, "Alles, was bisher geschah.")


## Antippen: Reiter oder Zeile
func tap(p: Vector2) -> void:
	for i in _tabs.size():
		if Rect2(_tabs[i].position - Vector2(10, 6), Vector2(190, 44)).has_point(p):
			set_tab(i)
			return
	if LIST.has_point(p):
		var k := _first + int((p.y - LIST.position.y) / ROW_H)
		if k < entries().size():
			if k == index:
				choose()
			else:
				index = k
				_render()
