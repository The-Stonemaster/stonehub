class_name SLTrackSelect
extends Control
## Streckenwahl: vier Karten mit Streckenplan, Bestwerten und Sperrhinweis.

signal chosen(id: String)
signal back

var active := false
var index := 0
var save: SLSave
var _cards: Array[_Card] = []
var _info: Label
var _repeat := SLUi.Repeat.new("sh_left", "sh_right")
var _opened := -1


func setup(p_save: SLSave) -> void:
	save = p_save
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(SLUi.dim_rect(0.62))
	SLUi.place(self, SLUi.label("Driftstrecken", 40, SLUi.TEXT, 6), Vector2(60, 60))
	var band := SLMenu._Tread.new()
	SLUi.place(self, band, Vector2(60, 122), Vector2(1160, 12))
	for i in SLTracks.ORDER.size():
		var c := _Card.new()
		c.track = SLTracks.ORDER[i]
		c.save = save
		c.path = SLTracks.outline(c.track)
		SLUi.place(self, c, Vector2(60 + i * 295, 166), Vector2(275, 440))
		_cards.append(c)
	_info = SLUi.label("", 20, SLUi.TEXT, 4)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SLUi.place(self, _info, Vector2(62, 630), Vector2(1150, 60))
	SLUi.place(self, SLUi.hints([["A", "Fahren"], ["B", "Zurück"]]), Vector2(60, 730))
	visible = false


func open(id := "") -> void:
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	if SLTracks.ORDER.has(id):
		index = SLTracks.ORDER.find(id)
	_repeat.reset()
	_update()


func close() -> void:
	active = false
	visible = false


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d != 0:
		var n := clampi(index + d, 0, _cards.size() - 1)
		if n != index:
			index = n
			StonehubSound.play("sl_menu_move", -4.0)
			_update()
	if Input.is_action_just_pressed("sh_accept"):
		if save.track_unlocked(SLTracks.ORDER[index]):
			StonehubSound.play("sl_menu_ok", -3.0)
			chosen.emit(SLTracks.ORDER[index])
		else:
			StonehubSound.play("sl_menu_back", -6.0)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("sl_menu_back", -3.0)
		back.emit()


func _update() -> void:
	for i in _cards.size():
		_cards[i].selected = i == index
		_cards[i].queue_redraw()
	var inf: Dictionary = SLTracks.INFO[SLTracks.ORDER[index]]
	_info.text = str(inf["info"])


class _Card extends Control:
	var track := ""
	var save: SLSave
	var path: SLPath
	var selected := false

	func _draw() -> void:
		var inf: Dictionary = SLTracks.INFO[track]
		var free := save.track_unlocked(track)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(SLUi.ACCENT, 0.16) if selected else SLUi.BG
		sb.border_color = SLUi.ACCENT if selected else SLUi.LINE
		sb.set_border_width_all(3 if selected else 2)
		sb.set_corner_radius_all(12)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var f := get_theme_default_font()
		draw_string(f, Vector2(18, 40), str(inf["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 27, SLUi.TEXT if free else SLUi.DIM)
		draw_string(f, Vector2(18, 66), "%s · %s" % [inf["belag"], inf["zeit"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, SLUi.DIM)
		# Streckenplan
		var box := Rect2()
		box.position = Vector2(path.P[0].x, path.P[0].z)
		for p in path.P:
			box = box.expand(Vector2(p.x, p.z))
		var sc := minf(225.0 / box.size.x, 190.0 / box.size.y)
		var mid := Vector2(size.x / 2.0, 182)
		var pts := PackedVector2Array()
		for i in range(0, path.size() + 1, 3):
			var p := path.P[mini(i, path.size()) % path.size()]
			pts.append(mid + (Vector2(p.x, p.z) - box.get_center()) * sc)
		pts.append(pts[0])
		draw_polyline(pts, Color(0, 0, 0, 0.5), 9.0, true)
		draw_polyline(pts, SLUi.SMOKE if free else Color(1, 1, 1, 0.3), 5.0, true)
		draw_circle(pts[0], 6.0, SLUi.ACCENT if free else SLUi.DIM)
		var r: Dictionary = save.rekorde.get("strecke:" + track, {})
		draw_string(f, Vector2(18, 316), "Länge  %s km" % ("%.1f" % (path.length / 1000.0)).replace(".", ","), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SLUi.DIM)
		if free:
			draw_string(f, Vector2(18, 350), "Beste Serie", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SLUi.DIM)
			draw_string(f, Vector2(18, 350), SLUi.fmt_num(float(r.get("serie", 0.0))), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 36, 20, SLUi.GOLD)
			draw_string(f, Vector2(18, 380), "Bester Drift", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SLUi.DIM)
			draw_string(f, Vector2(18, 380), SLUi.fmt_num(float(r.get("drift", 0.0))), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 36, 20, SLUi.GOLD)
		else:
			draw_string(f, Vector2(18, 350), "Gesperrt", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, SLUi.RED)
			draw_string(f, Vector2(18, 378), "ab %s Punkten" % SLUi.fmt_num(float(inf["frei"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, SLUi.TEXT)
			draw_rect(Rect2(18, 400, size.x - 36, 8), Color(1, 1, 1, 0.1))
			draw_rect(Rect2(18, 400, (size.x - 36) * clampf(save.konto / float(inf["frei"]), 0.0, 1.0), 8), SLUi.ACCENT)
