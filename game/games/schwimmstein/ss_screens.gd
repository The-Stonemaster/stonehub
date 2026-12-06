class_name SSScreens
extends RefCounted
## Bildschirme von Schwimmstein im Stonehub-Stil: Bootswahl, Steuerung, Flaschenpost-Album und die Karte
## einer gerade gefundenen Flaschenpost. Alle laufen auch bei angehaltenem Spiel.


## Tasten je Bootsart: [Deck, Tastatur, Bedeutung]
static func controls(kind: String) -> Array:
	var rows: Array = []
	match kind:
		"paddle":
			rows = [["LT", "Q", "Paddelschlag links"], ["RT", "E", "Paddelschlag rechts"],
				["LB/RB", "Z/C", "Rückwärtsschlag links / rechts"], ["L-Stick", "W/A/D", "hoch: abwechselnd · quer: Bogenschlag"]]
		"oars":
			rows = [["LT", "Q", "linker Riemen"], ["RT", "E", "rechter Riemen"],
				["LB/RB", "Z/C", "Riemen rückwärts"], ["L-Stick", "W/A/D", "hoch: beide Riemen · quer: drehen"]]
		"pedal":
			rows = [["RT", "E", "vorwärts treten"], ["LT", "Q", "rückwärts treten"], ["L-Stick", "A/D", "Ruder (wirkt nur in Fahrt)"]]
		"sail":
			rows = [["RT", "E", "Schot dichtholen"], ["LT", "Q", "Schot fieren"], ["L-Stick", "A/D", "Pinne (Ruder)"]]
		"jet":
			rows = [["RT", "E", "Gas"], ["LT", "Q", "Rückwärts"], ["L-Stick", "A/D", "Lenken – nur mit Schub!"]]
		_:
			rows = [["RT", "E", "Gas"], ["LT", "Q", "Rückwärts"], ["L-Stick", "A/D", "Lenken"]]
	rows.append_array([["R-Stick", "Pfeile", "Kamera drehen"], ["R3", "V", "Kamera nah / fern"],
		["Y", "R", "Aufrichten nach dem Kentern"], ["Select", "Tab", "Flaschenposten"], ["Start", "Esc", "Pause"]])
	return rows


## Kurze Tastenzeile für das Spiel.
static func hint_row(kind: String) -> Array:
	match kind:
		"paddle":
			return [["LT", "links"], ["RT", "rechts"], ["LB/RB", "rückwärts"], ["Y", "aufrichten"], ["Start", "Pause"]]
		"oars":
			return [["LT", "linker Riemen"], ["RT", "rechter Riemen"], ["L-Stick", "drehen"], ["Start", "Pause"]]
		"pedal":
			return [["RT", "treten"], ["LT", "rückwärts"], ["L-Stick", "Ruder"], ["Start", "Pause"]]
		"sail":
			return [["RT", "Schot dicht"], ["LT", "Schot auf"], ["L-Stick", "Pinne"], ["Start", "Pause"]]
	return [["RT", "Gas"], ["LT", "rückwärts"], ["L-Stick", "lenken"], ["Y", "aufrichten"], ["Start", "Pause"]]


# --- Bootswahl --------------------------------------------------------------------------

class Select extends Control:
	signal changed(index: int)
	signal chosen(index: int)
	signal back
	signal album

	const X := 52.0
	const Y := 44.0
	const W := 500.0
	const H := 712.0
	const ROW_H := 38.0

	var index := 0
	var active := false
	var boats: Array[Dictionary] = []
	var _rows: Array[Label] = []
	var _hl: Panel
	var _info: Label
	var _stats: Array[Label] = []
	var _found: Label
	var _repeat := SSUi.Repeat.new()
	var _top := 0.0
	var _opened := -1

	func setup(list: Array[Dictionary]) -> void:
		boats = list
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		SSUi.place(self, SSUi.panel(SSUi.BG, SSUi.LINE, 14), Vector2(X, Y), Vector2(W, H))
		SSUi.place(self, SSUi.label("SCHWIMMSTEIN", 44, SSUi.TEXT), Vector2(X + 34, Y + 20))
		var line := ColorRect.new()
		line.color = SSUi.WATER
		SSUi.place(self, line, Vector2(X + 36, Y + 80), Vector2(150, 3))
		SSUi.place(self, SSUi.label("Boot wählen", 21, SSUi.DIM), Vector2(X + 36, Y + 90))
		_found = SSUi.label("", 18, SSUi.GOLD)
		_found.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		SSUi.place(self, _found, Vector2(X + W - 236, Y + 92), Vector2(200, 26))
		_top = Y + 130.0
		_hl = SSUi.highlight()
		SSUi.place(self, _hl, Vector2(X + 22, _top), Vector2(W - 44, ROW_H - 4))
		for i in boats.size():
			var b: Dictionary = boats[i]
			var l := SSUi.label(str(b["name"]), 24)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			SSUi.place(self, l, Vector2(X + 46, _top + i * ROW_H), Vector2(270, ROW_H - 4))
			_rows.append(l)
			var tag := SSUi.label(str(b["group"]), 17, SSUi.DIM)
			tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			SSUi.place(self, tag, Vector2(X + W - 210, _top + i * ROW_H), Vector2(170, ROW_H - 4))
		var info_y := _top + boats.size() * ROW_H + 10.0
		_info = SSUi.label("", 17, SSUi.TEXT)
		_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		SSUi.place(self, _info, Vector2(X + 38, info_y), Vector2(W - 76, 80))
		var keys := ["Antrieb", "Gewicht", "Tempo", "Besonders"]
		for k in keys.size():
			var y := info_y + 84.0 + k * 28.0
			SSUi.place(self, SSUi.label(str(keys[k]), 18, SSUi.DIM), Vector2(X + 38, y))
			var v := SSUi.label("", 18, SSUi.TEXT)
			SSUi.place(self, v, Vector2(X + 160, y), Vector2(W - 200, 28))
			_stats.append(v)
		SSUi.place(self, SSUi.hints([["A", "Ablegen"], ["X", "Flaschenposten"], ["B", "Hauptmenü"]], 18), Vector2(X + 34, Y + H - 50))
		visible = false

	func open(start: int, found_text: String) -> void:
		index = clampi(start, 0, boats.size() - 1)
		active = true
		visible = true
		_found.text = found_text
		_opened = Engine.get_process_frames()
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
			var n := clampi(index + d, 0, boats.size() - 1)
			if n != index:
				index = n
				StonehubSound.play("ss_menu_move", -4.0)
				_update()
				changed.emit(index)
		if Input.is_action_just_pressed("sh_accept"):
			StonehubSound.play("ss_menu_accept", -3.0)
			chosen.emit(index)
		elif Input.is_action_just_pressed("ss_album_menu"):
			StonehubSound.play("ss_menu_accept", -3.0)
			album.emit()
		elif Input.is_action_just_pressed("sh_back"):
			StonehubSound.play("ss_menu_back", -3.0)
			back.emit()

	func _update() -> void:
		_hl.position.y = _top + index * ROW_H
		for i in _rows.size():
			_rows[i].add_theme_color_override("font_color", SSUi.TEXT if i == index else SSUi.DIM)
		var b: Dictionary = boats[index]
		_info.text = str(b["info"])
		var st: Array = b["stats"]
		for k in _stats.size():
			_stats[k].text = str(st[k])


# --- Steuerung --------------------------------------------------------------------------

class Help extends Control:
	signal back

	const W := 860.0
	const H := 600.0

	var active := false
	var _opened := -1
	var _box: Control

	func setup() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(SSUi.dim_rect(0.6))
		var pos := Vector2((1280.0 - W) / 2.0, (800.0 - H) / 2.0).round()
		SSUi.place(self, SSUi.panel(), pos, Vector2(W, H))
		SSUi.place(self, SSUi.label("Steuerung", 40), pos + Vector2(36, 22))
		SSUi.place(self, SSUi.label("Steam Deck", 17, SSUi.DIM), pos + Vector2(40, 82))
		SSUi.place(self, SSUi.label("Tastatur", 17, SSUi.DIM), pos + Vector2(190, 82))
		_box = Control.new()
		_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		SSUi.place(self, _box, pos, Vector2(W, H))
		SSUi.place(self, SSUi.hints([["B", "Zurück"]]), Vector2(pos.x + 36, pos.y + H - 52))
		visible = false

	func open(kind: String) -> void:
		for c in _box.get_children():
			c.queue_free()
		var rows := SSScreens.controls(kind)
		for i in rows.size():
			var r: Array = rows[i]
			var y := 112.0 + i * 36.0
			SSUi.place(_box, SSUi.key_icon(str(r[0])), Vector2(40, y))
			SSUi.place(_box, SSUi.label(str(r[1]), 17, SSUi.DIM), Vector2(190, y + 4))
			SSUi.place(_box, SSUi.label(str(r[2]), 20), Vector2(300, y + 2))
		active = true
		visible = true
		_opened = Engine.get_process_frames()

	func close() -> void:
		active = false
		visible = false

	func _process(_delta: float) -> void:
		if not active or Engine.get_process_frames() == _opened:
			return
		if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept"):
			StonehubSound.play("ss_menu_back", -3.0)
			back.emit()


# --- Flaschenpost-Album -------------------------------------------------------------------

class Album extends Control:
	signal back

	const W := 1100.0
	const H := 640.0
	const ROWS := 12
	const ROW_H := 38.0

	var active := false
	var index := 0
	var msgs: SSMessages
	var _first := 0
	var _rows: Array[Label] = []
	var _hl: Panel
	var _title: Label
	var _text: Label
	var _from: Label
	var _count: Label
	var _repeat := SSUi.Repeat.new()
	var _opened := -1
	var _pos := Vector2.ZERO

	func setup(m: SSMessages) -> void:
		msgs = m
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(SSUi.dim_rect(0.62))
		_pos = Vector2((1280.0 - W) / 2.0, (800.0 - H) / 2.0).round()
		SSUi.place(self, SSUi.panel(), _pos, Vector2(W, H))
		SSUi.place(self, SSUi.label("Flaschenposten", 38), _pos + Vector2(36, 20))
		_count = SSUi.label("", 19, SSUi.GOLD)
		SSUi.place(self, _count, _pos + Vector2(40, 74), Vector2(420, 28))
		_hl = SSUi.highlight()
		SSUi.place(self, _hl, _pos + Vector2(24, 112), Vector2(400, ROW_H - 4))
		for i in ROWS:
			var l := SSUi.label("", 19)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.clip_text = true
			SSUi.place(self, l, _pos + Vector2(42, 112 + i * ROW_H), Vector2(370, ROW_H - 4))
			_rows.append(l)
		var paper := ColorRect.new()
		paper.color = Color(0.96, 0.92, 0.80)
		SSUi.place(self, paper, _pos + Vector2(452, 112), Vector2(612, 440))
		_title = SSUi.label("", 22, Color(0.36, 0.25, 0.14))
		SSUi.place(self, _title, _pos + Vector2(482, 132), Vector2(560, 32))
		_text = SSUi.label("", 22, Color(0.22, 0.16, 0.10))
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		SSUi.place(self, _text, _pos + Vector2(482, 180), Vector2(556, 300))
		_from = SSUi.label("", 20, Color(0.40, 0.30, 0.18))
		_from.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		SSUi.place(self, _from, _pos + Vector2(482, 500), Vector2(556, 30))
		SSUi.place(self, SSUi.hints([["Hoch/Runter", "Blättern"], ["B", "Zurück"]]), _pos + Vector2(36, H - 52))
		visible = false

	func open(start := -1) -> void:
		index = start if start >= 0 else (msgs.found[msgs.found.size() - 1] if not msgs.found.is_empty() else 0)
		index = clampi(index, 0, SSMessages.count() - 1)
		_first = clampi(index - ROWS / 2, 0, SSMessages.count() - ROWS)
		active = true
		visible = true
		_opened = Engine.get_process_frames()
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
			var n := clampi(index + d, 0, SSMessages.count() - 1)
			if n != index:
				index = n
				StonehubSound.play("ss_menu_move", -4.0)
				_update()
		if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("ss_album_menu"):
			StonehubSound.play("ss_menu_back", -3.0)
			back.emit()

	func _update() -> void:
		if index < _first + 1:
			_first = maxi(0, index - 1)
		elif index > _first + ROWS - 2:
			_first = mini(SSMessages.count() - ROWS, index - ROWS + 2)
		for i in ROWS:
			var k := _first + i
			var l := _rows[i]
			if msgs.has_found(k):
				var t := SSMessages.text(k)
				l.text = "%2d  %s" % [k + 1, t.substr(0, 26) + ("…" if t.length() > 26 else "")]
			else:
				l.text = "%2d  ???" % (k + 1)
			l.add_theme_color_override("font_color", SSUi.TEXT if k == index else SSUi.DIM)
		_hl.position.y = _pos.y + 112 + (index - _first) * ROW_H
		_count.text = "%d von %d Botschaften · %d Flaschen gefunden" % [msgs.found.size(), SSMessages.count(), msgs.bottles]
		if msgs.has_found(index):
			_title.text = "Flaschenpost Nr. %d" % (index + 1)
			_text.text = SSMessages.text(index)
			_from.text = "– " + SSMessages.sender(index)
		else:
			_title.text = "Flaschenpost Nr. %d" % (index + 1)
			_text.text = "Noch nicht gefunden.\n\nFlaschenposten treiben in stillen Ecken: in Kammern, am Ende von Kanälen, hinter Beeten – und hinter Wasserfällen. Achte auf ein Funkeln und ein leises Klingen."
			_from.text = ""


# --- Karte einer gefundenen Flaschenpost -----------------------------------------------------

class Reader extends Control:
	signal closed

	var active := false
	var _opened := -1
	var _title: Label
	var _text: Label
	var _from: Label

	func setup() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(SSUi.dim_rect(0.45))
		var pos := Vector2(300, 170)
		var shadow := ColorRect.new()
		shadow.color = Color(0, 0, 0, 0.35)
		SSUi.place(self, shadow, pos + Vector2(10, 12), Vector2(680, 440))
		var paper := ColorRect.new()
		paper.color = Color(0.96, 0.92, 0.80)
		SSUi.place(self, paper, pos, Vector2(680, 440))
		var edge := ColorRect.new()
		edge.color = Color(0.86, 0.78, 0.60)
		SSUi.place(self, edge, pos, Vector2(680, 10))
		var edge2 := ColorRect.new()
		edge2.color = Color(0.86, 0.78, 0.60)
		SSUi.place(self, edge2, pos + Vector2(0, 430), Vector2(680, 10))
		_title = SSUi.label("", 24, Color(0.36, 0.25, 0.14))
		SSUi.place(self, _title, pos + Vector2(40, 34), Vector2(600, 34))
		_text = SSUi.label("", 25, Color(0.22, 0.16, 0.10))
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		SSUi.place(self, _text, pos + Vector2(40, 90), Vector2(600, 260))
		_from = SSUi.label("", 22, Color(0.40, 0.30, 0.18))
		_from.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		SSUi.place(self, _from, pos + Vector2(40, 370), Vector2(600, 32))
		SSUi.place(self, SSUi.hints([["A", "Weiter"]]), Vector2(pos.x + 4, pos.y + 458))
		visible = false

	func open(msg: int, nr_found: int) -> void:
		if msg >= 0:
			_title.text = "Flaschenpost Nr. %d   (%d / %d)" % [msg + 1, nr_found, SSMessages.count()]
			_text.text = SSMessages.text(msg)
			_from.text = "– " + SSMessages.sender(msg)
		else:
			_title.text = "Eine leere Flasche"
			_text.text = "Darin nur ein bisschen Licht. Du hast alle Botschaften gefunden – die Hallen gehören jetzt auch dir."
			_from.text = ""
		active = true
		visible = true
		_opened = Engine.get_process_frames()

	func close() -> void:
		active = false
		visible = false

	func _process(_delta: float) -> void:
		if not active or Engine.get_process_frames() - _opened < 20:
			return
		if Input.is_action_just_pressed("sh_accept") or Input.is_action_just_pressed("sh_back"):
			StonehubSound.play("ss_menu_back", -3.0)
			closed.emit()
