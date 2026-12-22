class_name SLRecords
extends Control
## Rekorde: beste Serie und höchster Einzeldrift je Strecke und je Auto, Punktekonto, Medaillen, Steine.

signal back

var active := false
var save: SLSave
var _opened := -1
var _sheet: _Sheet


func setup(p_save: SLSave) -> void:
	save = p_save
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(SLUi.dim_rect(0.72))
	SLUi.place(self, SLUi.panel(), Vector2(80, 40), Vector2(1120, 720))
	SLUi.place(self, SLMenu._Tread.new(), Vector2(94, 52), Vector2(1092, 12))
	SLUi.place(self, SLUi.label("Rekorde", 36, SLUi.TEXT, 6), Vector2(110, 70))
	_sheet = _Sheet.new()
	_sheet.save = save
	SLUi.place(self, _sheet, Vector2(80, 40), Vector2(1120, 720))
	SLUi.place(self, SLUi.hints([["B", "Zurück"]]), Vector2(110, 712))
	visible = false


func open() -> void:
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_sheet.queue_redraw()


func close() -> void:
	active = false
	visible = false


func _process(_delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("sl_menu_back", -3.0)
		back.emit()


class _Sheet extends Control:
	var save: SLSave

	func _draw() -> void:
		var f := get_theme_default_font()
		var y := 122.0
		draw_string(f, Vector2(460, y), "Beste Serie", HORIZONTAL_ALIGNMENT_RIGHT, 160, 17, SLUi.DIM)
		draw_string(f, Vector2(620, y), "Bester Drift", HORIZONTAL_ALIGNMENT_RIGHT, 150, 17, SLUi.DIM)
		y += 14.0
		var rows := []
		for id in SLTracks.ORDER:
			rows.append([SLTracks.INFO[id]["name"], "strecke:" + id])
		rows.append(["Schlidderinsel", "strecke:insel"])
		rows.append([])
		for id in SLCars.ORDER:
			rows.append([SLCars.get_car(id)["name"], "auto:" + id])
		for r: Array in rows:
			if r.is_empty():
				y += 16.0
				draw_line(Vector2(34, y - 2), Vector2(770, y - 2), SLUi.LINE, 1.0)
				continue
			y += 38.0
			var e: Dictionary = save.rekorde.get(r[1], {})
			draw_string(f, Vector2(34, y), str(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, SLUi.TEXT)
			for k in 2:
				var v := float(e.get("serie" if k == 0 else "drift", 0.0))
				draw_string(f, Vector2(460 + k * 155, y), SLUi.fmt_num(v) if v > 0.0 else "–", HORIZONTAL_ALIGNMENT_RIGHT, 160, 21, SLUi.GOLD if v > 0.0 else SLUi.DIM)
		# rechte Seite
		var x := 830.0
		draw_line(Vector2(800, 100), Vector2(800, 650), SLUi.LINE, 1.0)
		draw_string(f, Vector2(x, 128), "Punktekonto", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, SLUi.DIM)
		draw_string(f, Vector2(x, 166), SLUi.fmt_num(save.konto), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, SLUi.ACCENT)
		var next := ""
		var need := INF
		for id in SLCars.ORDER:
			var n := float(SLCars.get_car(id)["frei"])
			if n > save.konto and n < need:
				need = n
				next = str(SLCars.get_car(id)["name"])
		for id in SLTracks.ORDER:
			var n := float(SLTracks.INFO[id]["frei"])
			if n > save.konto and n < need:
				need = n
				next = "Strecke %s" % SLTracks.INFO[id]["name"]
		draw_string(f, Vector2(x, 200), "Nächste Freischaltung" if next != "" else "Alles freigeschaltet", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SLUi.DIM)
		if next != "":
			draw_string(f, Vector2(x, 226), next, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, SLUi.TEXT)
			draw_string(f, Vector2(x, 252), "ab %s Punkten" % SLUi.fmt_num(need), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SLUi.DIM)
			draw_rect(Rect2(x, 266, 250, 8), Color(1, 1, 1, 0.1))
			draw_rect(Rect2(x, 266, 250 * clampf(save.konto / need, 0.0, 1.0), 8), SLUi.ACCENT)
		var cnt := [0, 0, 0, 0]
		for id: String in save.medaillen:
			cnt[int(save.medaillen[id]["stufe"])] += 1
		draw_string(f, Vector2(x, 332), "Medaillen (52 Aufgaben)", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, SLUi.DIM)
		for k in 3:
			var lv := 3 - k
			draw_circle(Vector2(x + 14, 362 + k * 38), 12, SLUi.medal_color(lv))
			draw_string(f, Vector2(x + 40, 370 + k * 38), "%s  %d" % [SLUi.medal_name(lv), cnt[lv]], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, SLUi.TEXT)
		draw_string(f, Vector2(x, 510), "Schliddersteine", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, SLUi.DIM)
		draw_string(f, Vector2(x, 542), "%d / 50" % save.steine.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, SLUi.TEXT)
		draw_string(f, Vector2(x, 592), "Gefahren", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, SLUi.DIM)
		draw_string(f, Vector2(x, 622), "%d h %02d min" % [int(save.gefahren_s) / 3600, (int(save.gefahren_s) / 60) % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, SLUi.TEXT)
