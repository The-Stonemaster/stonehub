class_name SLGarage
extends Control
## Garage: Auto wählen (8 Karten), Lackierung und Abstimmung. Rechts steht der Wagen auf der Drehbühne mit Daten
## und Wertebalken. Reiter mit L1/R1. Änderungen gelten sofort und werden je Auto gespeichert.

signal closed(car_id: String)

const TABS := ["Autos", "Lackierung", "Abstimmung"]

var active := false
var save: SLSave
var car_id := "kiesel"        ## markiertes Auto
var tab := 0
var row := 0
var _car_i := 0
var _rep_v := SLUi.Repeat.new("sh_up", "sh_down")
var _rep_h := SLUi.Repeat.new("sh_left", "sh_right")
var _opened := -1
var _list: _List
var _tabs: Array[Label] = []
var _tab_hl: Panel
var _title: Label
var _sub: Label
var _data: Label
var _bars: Array[Control] = []
var _stage: _Stage
var _hint: Label
var _lock: Label


func setup(p_save: SLSave) -> void:
	save = p_save
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := _Back.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	SLUi.place(self, SLUi.label("Garage", 40, SLUi.TEXT, 6), Vector2(50, 26))
	_tab_hl = SLUi.highlight()
	SLUi.place(self, _tab_hl, Vector2(50, 92), Vector2(180, 40))
	SLUi.place(self, SLUi.key_icon("L1"), Vector2(50, 97), Vector2(34, 30))
	for i in TABS.size():
		var l := SLUi.label(TABS[i], 22, SLUi.TEXT, 3)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		SLUi.place(self, l, Vector2(94 + i * 160, 92), Vector2(154, 40))
		_tabs.append(l)
	SLUi.place(self, SLUi.key_icon("R1"), Vector2(580, 97), Vector2(34, 30))
	_list = _List.new()
	_list.g = self
	SLUi.place(self, _list, Vector2(50, 148), Vector2(570, 520))
	_hint = SLUi.label("", 18, SLUi.TEXT, 3)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SLUi.place(self, _hint, Vector2(52, 676), Vector2(566, 52))
	_stage = _Stage.new()
	SLUi.place(self, _stage, Vector2(640, 20), Vector2(620, 400))
	_stage.setup(Vector2i(620, 400))
	SLUi.place(self, SLUi.panel(), Vector2(650, 424), Vector2(590, 312))
	_title = SLUi.label("", 30, SLUi.TEXT, 5)
	SLUi.place(self, _title, Vector2(672, 432))
	_sub = SLUi.label("", 16, SLUi.DIM)
	SLUi.place(self, _sub, Vector2(674, 474))
	_data = SLUi.label("", 17, SLUi.TEXT)
	_data.add_theme_constant_override("line_spacing", 5)
	SLUi.place(self, _data, Vector2(674, 508), Vector2(250, 220))
	for i in 6:
		var b := SLUi.stat_bar(SLCars.WERT_NAMES[i], 0.5, 160.0)
		SLUi.place(self, b, Vector2(918, 508 + i * 34))
		_bars.append(b)
	_lock = SLUi.label("", 22, SLUi.RED, 6)
	_lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SLUi.place(self, _lock, Vector2(640, 376), Vector2(620, 34))
	SLUi.place(self, SLUi.hints([["A", "Auswählen"], ["X", "Werkseinstellung"], ["B", "Fertig"]]), Vector2(50, 744))
	visible = false


func open() -> void:
	active = true
	visible = true
	tab = 0
	car_id = save.auto
	_car_i = SLCars.ORDER.find(car_id)
	row = 0
	_opened = Engine.get_process_frames()
	_rep_v.reset()
	_rep_h.reset()
	_show_car()


func close() -> void:
	active = false
	visible = false
	_stage.clear()


func _show_car() -> void:
	var d := SLCars.get_car(car_id)
	_title.text = str(d["name"])
	_sub.text = str(d["typ"])
	_data.text = "%s\n%d PS · %d Nm\n%s kg · %d/%d\n%d Gänge\nDifferential %s\nLenkwinkel %d°" % [str(d["motor"]).replace(", Turbo", " Turbo"), d["ps"], d["nm"],
		SLUi.fmt_num(float(d["kg"])), roundi(float(d["vorn"]) * 100.0), roundi(100.0 - float(d["vorn"]) * 100.0), (d["gears"] as Array).size(),
		"verschweißt" if float(d["diff"]) >= 1.0 else "%d %%" % roundi(float(d["diff"]) * 100.0), roundi(float(d["lock"]))]
	for i in 6:
		SLUi.set_stat(_bars[i], float(d["werte"][i]), 160.0)
	_stage.show_car(car_id, int(save.car_data(car_id)["lack"]) if save.car_unlocked(car_id) else 0)
	_lock.text = "" if save.car_unlocked(car_id) else "Gesperrt – ab %s Punkten" % SLUi.fmt_num(float(d["frei"]))
	_update()


func _update() -> void:
	for i in 3:
		_tabs[i].add_theme_color_override("font_color", SLUi.TEXT if i == tab else SLUi.DIM)
	_tab_hl.position.x = 94 + tab * 160
	_tab_hl.size.x = 154
	match tab:
		0:
			_hint.text = str(SLCars.get_car(car_id)["info"])
		1:
			var k := save.paints_unlocked()
			_hint.text = "Frei für alle Autos." if row <= k else "Je 10 Schliddersteine und je 10 Goldmedaillen schalten eine Lackierung frei (%d Steine, %d Gold)." % [save.steine.size(), save.gold_count()]
		2:
			_hint.text = str(SLCars.TUNE[row][4])
	_list.queue_redraw()


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var dv := _rep_v.poll(delta)
	var dh := _rep_h.poll(delta)
	var dt := int(Input.is_action_just_pressed("sh_tab_next")) - int(Input.is_action_just_pressed("sh_tab_prev"))
	if dt != 0:
		var n := clampi(tab + dt, 0, 2)
		if n != tab:
			tab = n
			# Lack und Abstimmung nur für freie Autos
			if not save.car_unlocked(car_id):
				car_id = save.auto
				_car_i = SLCars.ORDER.find(car_id)
			row = int(save.car_data(car_id)["lack"]) if tab == 1 else 0
			StonehubSound.play("sl_menu_move", -4.0)
			_show_car()
		return
	if tab == 0 and (dv != 0 or dh != 0):
		var n := _car_i + dv * 2 + dh
		if dh != 0 and n / 2 != _car_i / 2:
			n = _car_i
		if n >= 0 and n < 8 and n != _car_i:
			_car_i = n
			car_id = SLCars.ORDER[n]
			StonehubSound.play("sl_menu_move", -4.0)
			_show_car()
	elif tab == 1 and dv != 0:
		row = clampi(row + dv, 0, SLCars.PAINTS.size() - 1)
		StonehubSound.play("sl_menu_move", -4.0)
		_stage.set_paint(row)
		_update()
	elif tab == 2:
		if dv != 0:
			row = clampi(row + dv, 0, SLCars.TUNE.size() - 1)
			StonehubSound.play("sl_menu_move", -4.0)
			_update()
		if dh != 0:
			var key := str(SLCars.TUNE[row][0])
			var tu: Dictionary = save.car_data(car_id)["tune"]
			var v := clampi(int(tu.get(key, 0)) + dh, int(SLCars.TUNE[row][2]), int(SLCars.TUNE[row][3]))
			if v != int(tu.get(key, 0)):
				tu[key] = v
				StonehubSound.play("sl_menu_move", -6.0, 1.0 + v * 0.03)
				_update()
	if Input.is_action_just_pressed("sh_accept"):
		if tab == 0:
			if save.car_unlocked(car_id):
				save.auto = car_id
				StonehubSound.play("sl_menu_ok", -3.0)
				_update()
			else:
				StonehubSound.play("sl_menu_back", -6.0)
		elif tab == 1:
			if row <= save.paints_unlocked():
				save.car_data(car_id)["lack"] = row
				StonehubSound.play("sl_menu_ok", -3.0)
				_update()
			else:
				StonehubSound.play("sl_menu_back", -6.0)
	elif tab == 2 and Input.is_action_just_pressed("sl_hand"):
		save.car_data(car_id)["tune"] = SLCars.default_tune()
		StonehubSound.play("sl_menu_ok", -3.0)
		_update()
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("sl_menu_back", -3.0)
		closed.emit(save.auto)


## Karten bzw. Zeilen des aktuellen Reiters.
class _List extends Control:
	var g: SLGarage

	func _card(r: Rect2, sel: bool, chosen: bool) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(SLUi.ACCENT, 0.17) if sel else SLUi.BG
		sb.border_color = SLUi.ACCENT if sel else (SLUi.GREEN if chosen else SLUi.LINE)
		sb.set_border_width_all(3 if sel else 2)
		sb.set_corner_radius_all(9)
		draw_style_box(sb, r)

	func _draw() -> void:
		var f := get_theme_default_font()
		var s := g.save
		match g.tab:
			0:
				for i in 8:
					var id := SLCars.ORDER[i]
					var d := SLCars.get_car(id)
					var free := s.car_unlocked(id)
					var r := Rect2((i % 2) * 288, (i / 2) * 130, 280, 122)
					_card(r, i == g._car_i, s.auto == id)
					var tc := SLUi.TEXT if free else Color(SLUi.DIM, 0.6)
					draw_string(f, r.position + Vector2(14, 34), str(d["name"]), HORIZONTAL_ALIGNMENT_LEFT, 252, 23, tc)
					draw_rect(Rect2(r.position + Vector2(14, 48), Vector2(60, 7)), (d["farbe"] as Color) if free else Color(0.3, 0.33, 0.31))
					draw_string(f, r.position + Vector2(14, 80), "%d PS · %s kg" % [d["ps"], SLUi.fmt_num(float(d["kg"]))], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SLUi.DIM)
					if not free:
						draw_string(f, r.position + Vector2(14, 106), "ab %s Punkten" % SLUi.fmt_num(float(d["frei"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SLUi.RED)
					elif s.auto == id:
						draw_string(f, r.position + Vector2(14, 106), "gewählt", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SLUi.GREEN)
			1:
				var cur := int(s.car_data(g.car_id)["lack"])
				for i in SLCars.PAINTS.size():
					var p: Dictionary = SLCars.PAINTS[i]
					var free := i <= s.paints_unlocked()
					var r := Rect2(0, i * 74, 568, 66)
					_card(r, i == g.row, cur == i)
					var a: Color = p.get("a", SLCars.get_car(g.car_id)["farbe"])
					var b: Color = p.get("b", a)
					draw_rect(Rect2(r.position + Vector2(18, 16), Vector2(52, 34)), a)
					draw_rect(Rect2(r.position + Vector2(70, 16), Vector2(26, 34)), b)
					draw_string(f, r.position + Vector2(118, 41), str(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, SLUi.TEXT if free else SLUi.DIM)
					var st := "gewählt" if cur == i else ("" if free else "gesperrt")
					draw_string(f, r.position + Vector2(0, 41), st, HORIZONTAL_ALIGNMENT_RIGHT, 546, 18, SLUi.GREEN if free else SLUi.RED)
			2:
				var tu: Dictionary = s.car_data(g.car_id)["tune"]
				for i in SLCars.TUNE.size():
					var t: Array = SLCars.TUNE[i]
					var v := int(tu.get(t[0], 0))
					var r := Rect2(0, i * 51, 568, 46)
					_card(r, i == g.row, false)
					draw_string(f, r.position + Vector2(16, 31), str(t[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, SLUi.TEXT)
					var x0 := 250.0
					draw_rect(Rect2(r.position + Vector2(x0, 20), Vector2(240, 6)), Color(1, 1, 1, 0.14))
					draw_rect(Rect2(r.position + Vector2(x0 + 119, 14), Vector2(2, 18)), Color(1, 1, 1, 0.4))
					var kx := x0 + 120.0 + v * 23.0
					draw_rect(Rect2(r.position + Vector2(minf(kx, x0 + 120.0), 20), Vector2(absf(v) * 23.0, 6)), SLUi.ACCENT)
					draw_rect(Rect2(r.position + Vector2(kx - 5, 11), Vector2(10, 24)), SLUi.ACCENT if i == g.row else SLUi.SMOKE)
					draw_string(f, r.position + Vector2(0, 31), "%+d" % v if v != 0 else "Werk", HORIZONTAL_ALIGNMENT_RIGHT, 554, 19, SLUi.DIM if v == 0 else SLUi.TEXT)


class _Back extends Control:
	func _draw() -> void:
		StonehubStyle.draw_background(self, size)


## Drehbühne in eigener kleiner 3D-Welt.
class _Stage extends SubViewportContainer:
	var vp: SubViewport
	var root: Node3D
	var view: SLCarView
	var turn := 0.6

	func setup(px: Vector2i) -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		vp = SubViewport.new()
		vp.size = px
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		add_child(vp)
		root = Node3D.new()
		vp.add_child(root)
		var we := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.78, 0.84, 0.92)
		e.ambient_light_energy = 0.55
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_white = 2.4
		we.environment = e
		root.add_child(we)
		for l: Array in [[Vector3(-46, -40, 0), 1.0, Color(1, 0.97, 0.9)], [Vector3(-14, 150, 0), 0.6, Color(1.0, 0.6, 0.3)]]:
			var s := DirectionalLight3D.new()
			s.rotation_degrees = l[0]
			s.light_energy = l[1]
			s.light_color = l[2]
			s.light_specular = 0.4
			root.add_child(s)
		var m := SLMesh.new()
		m.fcyl(Vector3(0, -0.12, 0), Vector3.UP, 3.0, 0.24, 40, Color(0.16, 0.2, 0.18), Color(0.13, 0.15, 0.15))
		for i in 40:
			var a0 := TAU * i / 40.0
			var a1 := TAU * (i + 0.6) / 40.0
			m.fquad_out(Vector3(cos(a0) * 2.75, 0.01, sin(a0) * 2.75), Vector3(cos(a1) * 2.75, 0.01, sin(a1) * 2.75), Vector3(cos(a1) * 2.92, 0.01, sin(a1) * 2.92),
				Vector3(cos(a0) * 2.92, 0.01, sin(a0) * 2.92), SLMesh.glow(SLUi.ACCENT, 0.6), Vector3.UP)
		var disc := MeshInstance3D.new()
		disc.mesh = m.commit()
		disc.material_override = SLArt.lit()
		root.add_child(disc)
		var cam := Camera3D.new()
		cam.fov = 30.0
		root.add_child(cam)
		cam.position = Vector3(0, 2.6, 10.2)
		cam.look_at(Vector3(0, 0.62, 0), Vector3.UP)
		cam.current = true

	func clear() -> void:
		if view != null:
			view.queue_free()
			view = null

	func show_car(id: String, lack: int) -> void:
		clear()
		var car := SLCar.new()
		car.world = SLWorld.new()
		car.setup(id)
		car.world = null
		car.place(Vector3.ZERO, 0.0)
		for i in 4:
			car.comp[i] = car.att[i].y + float(car.d["h"]) - car.radius
			car.comp[i] = car.rest - car.comp[i]
		car.prev_pos = car.pos
		car.prev_basis = car.basis
		view = SLCarView.new()
		root.add_child(view)
		view.setup(car, lack)

	func set_paint(lack: int) -> void:
		if view != null:
			view.set_paint(lack)

	func _process(delta: float) -> void:
		if view == null or not is_visible_in_tree():
			return
		turn += delta * 0.5
		var c := view.car
		c.prev_basis = Basis(Vector3.UP, turn)
		c.basis = c.prev_basis
		c.steer = sin(turn * 1.3) * 0.5
		view.update_view(delta, 1.0)
