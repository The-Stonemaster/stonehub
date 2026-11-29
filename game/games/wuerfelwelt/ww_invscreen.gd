class_name WWInvScreen
extends Control
## Inventar mit Cursor (für das Gamepad, an Konsolenfassungen klassischer Würfel-Sandboxspiele angelehnt).
## Modi: Inventar, Truhe, Ofen, Kreativ (Auswahl aller Gegenstände in Reitern).
##
## A: Stapel nehmen / ablegen / tauschen · X: Hälfte nehmen / eins ablegen · Y: schnell verschieben
## LB/RB: Reiter (Kreativ) · B: schließen (Gehaltenes kommt zurück ins Inventar)

signal closed
signal changed   ## Inhalt geändert (Truhe/Ofen speichern)

const COLS := 9
const CAT_ROWS := 5

var game: Node
var mode := "inv"
var active := false
var cursor := 0                ## Index in _slots
var held_id := ""
var held_n := 0
var held_w := 0
var box_inv: WWItems.Inv       ## Truhe oder Ofen
var be: Dictionary = {}        ## Daten des Blocks (Truhe/Ofen)
var tab := 0
var scroll := 0

var _slots: Array = []         ## {inv, i, rect, kind}
var _panel := Rect2()
var _title := ""
var _font: Font
var _repeat := WWUi.Repeat.new()
var _opened := -1
var _cat_items: Array[String] = []


func setup(p_game: Node) -> void:
	game = p_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visible = false


func open(p_mode: String, p_be: Dictionary = {}) -> void:
	mode = p_mode
	be = p_be
	if mode == "chest":
		box_inv = WWItems.Inv.new(27)
		box_inv.from_array(be.get("inv", []))
	elif mode == "furnace":
		box_inv = WWItems.Inv.new(3)
		box_inv.from_array(be.get("inv", []))
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_layout()
	cursor = clampi(cursor, 0, _slots.size() - 1)
	# Start auf dem gewählten Platz der Schnellleiste
	for k in _slots.size():
		var s: Dictionary = _slots[k]
		if s["inv"] == game.inv and s["i"] == game.sel:
			cursor = k
			break
	queue_redraw()


func close() -> void:
	if not active:
		return
	_return_held()
	active = false
	visible = false
	closed.emit()


func _return_held() -> void:
	if held_n <= 0:
		return
	if mode == "creative":
		held_id = ""
		held_n = 0
		return
	var left: int = game.inv.add(held_id, held_n, held_w)
	if left > 0:
		game.drop_from_player(held_id, left, held_w)
	held_id = ""
	held_n = 0
	held_w = 0


# --- Aufbau ------------------------------------------------------------------------------------

func _layout() -> void:
	_slots.clear()
	var s := WWUi.SLOT + 4.0
	var w := COLS * s + 48.0
	var top_h := 0.0
	match mode:
		"chest":
			_title = "Truhe"
			top_h = 3 * s + 44.0
		"furnace":
			_title = "Ofen"
			top_h = 2 * s + 58.0
		"creative":
			_title = "Kreativ"
			top_h = CAT_ROWS * s + 96.0
		_:
			_title = "Inventar"
			top_h = 0.0
	var inv_h := (3 * s + 14.0 + s) if mode != "creative" else s
	var h := 70.0 + top_h + inv_h + 74.0
	_panel = Rect2(roundf((1280.0 - w) / 2.0), roundf((800.0 - h) / 2.0), w, h)
	var x0 := _panel.position.x + 24.0
	var y := _panel.position.y + 64.0
	match mode:
		"chest":
			y += 20.0
			for i in 27:
				_slots.append({"inv": box_inv, "i": i, "rect": Rect2(x0 + (i % COLS) * s, y + (i / COLS) * s, WWUi.SLOT, WWUi.SLOT), "kind": "box"})
			y += 3 * s + 24.0
		"furnace":
			y += 20.0
			var cx := _panel.position.x + w / 2.0
			_slots.append({"inv": box_inv, "i": 0, "rect": Rect2(cx - 150, y, WWUi.SLOT, WWUi.SLOT), "kind": "box"})
			_slots.append({"inv": box_inv, "i": 1, "rect": Rect2(cx - 150, y + s + 10, WWUi.SLOT, WWUi.SLOT), "kind": "box"})
			_slots.append({"inv": box_inv, "i": 2, "rect": Rect2(cx + 90, y + (s + 10) / 2.0, WWUi.SLOT + 8, WWUi.SLOT + 8), "kind": "out"})
			y += 2 * s + 38.0
		"creative":
			y += 70.0
			_cat_items = _creative_items()
			for k in CAT_ROWS * COLS:
				_slots.append({"inv": null, "i": k, "rect": Rect2(x0 + (k % COLS) * s, y + (k / COLS) * s, WWUi.SLOT, WWUi.SLOT), "kind": "cat"})
			y += CAT_ROWS * s + 26.0
	if mode != "creative":
		for i in 27:
			_slots.append({"inv": game.inv, "i": 9 + i, "rect": Rect2(x0 + (i % COLS) * s, y + (i / COLS) * s, WWUi.SLOT, WWUi.SLOT), "kind": "main"})
		y += 3 * s + 14.0
	for i in 9:
		_slots.append({"inv": game.inv, "i": i, "rect": Rect2(x0 + i * s, y, WWUi.SLOT, WWUi.SLOT), "kind": "bar"})


func _creative_items() -> Array[String]:
	var cat: String = WWItems.CATS[tab]
	var out: Array[String] = []
	for id in WWItems.order:
		if WWItems.def(id)["cat"] == cat and id != "wassereimer" and id != "milcheimer":
			out.append(id)
	if cat == "Werkzeuge":
		out.append("wassereimer")
	if cat == "Essen":
		out.append("milcheimer")
	return out


func _cat_id(k: int) -> String:
	var i := scroll * COLS + k
	return _cat_items[i] if i < _cat_items.size() else ""


# --- Eingabe -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not active:
		return
	if mode == "furnace":
		box_inv.from_array(be.get("inv", []))
		queue_redraw()
	if Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d != Vector2i.ZERO:
		_move(d)
	if mode == "creative":
		if Input.is_action_just_pressed("sh_tab_prev"):
			_set_tab(tab - 1)
		elif Input.is_action_just_pressed("sh_tab_next"):
			_set_tab(tab + 1)
	if Input.is_action_just_pressed("sh_accept"):
		press_a()
	elif Input.is_action_just_pressed("ww_ui_half"):
		press_x()
	elif Input.is_action_just_pressed("ww_ui_quick"):
		press_y()
	elif Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("ww_inventory") and mode == "inv":
		StonehubSound.play("ww_menu_back", -4.0)
		close()


func _set_tab(t: int) -> void:
	t = clampi(t, 0, WWItems.CATS.size() - 1)
	if t == tab:
		return
	tab = t
	scroll = 0
	_cat_items = _creative_items()
	StonehubSound.play("ww_menu_move", -6.0)
	queue_redraw()


## Cursor in eine Richtung: nächster Platz in dieser Richtung (nach Lage auf dem Bildschirm)
func _move(d: Vector2i) -> void:
	var cur: Rect2 = _slots[cursor]["rect"]
	var c := cur.get_center()
	var dir := Vector2(d).normalized()
	# Kreativ: am Rand der Auswahl blättern
	if mode == "creative" and _slots[cursor]["kind"] == "cat":
		var k: int = _slots[cursor]["i"]
		if d.y < 0 and k < COLS and scroll > 0:
			scroll -= 1
			StonehubSound.play("ww_menu_move", -8.0)
			queue_redraw()
			return
		if d.y > 0 and k >= (CAT_ROWS - 1) * COLS and (scroll + CAT_ROWS) * COLS < _cat_items.size():
			scroll += 1
			StonehubSound.play("ww_menu_move", -8.0)
			queue_redraw()
			return
	var best := -1
	var best_score := INF
	for k in _slots.size():
		if k == cursor:
			continue
		var v: Vector2 = (_slots[k]["rect"] as Rect2).get_center() - c
		var along := v.dot(dir)
		if along <= 4.0:
			continue
		var perp := absf(v.cross(dir))
		if perp > along * 1.8:
			continue
		var score := along + perp * 2.5
		if score < best_score:
			best_score = score
			best = k
	if best >= 0:
		cursor = best
		StonehubSound.play("ww_menu_move", -8.0)
		queue_redraw()


func _slot_get(s: Dictionary) -> Array:
	if s["kind"] == "cat":
		var id := _cat_id(s["i"])
		return [id, WWItems.stack_of(id) if id != "" else 0, 0]
	var inv: WWItems.Inv = s["inv"]
	var i: int = s["i"]
	return [inv.ids[i], inv.counts[i], inv.wear[i]]


func _slot_set(s: Dictionary, id: String, n: int, w: int) -> void:
	var inv: WWItems.Inv = s["inv"]
	inv.set_slot(s["i"], id, n, w)
	if inv == box_inv:
		be["inv"] = box_inv.to_array()
		changed.emit()


## A: nehmen, ablegen, zusammenlegen oder tauschen
func press_a() -> void:
	var s: Dictionary = _slots[cursor]
	var cur := _slot_get(s)
	var id: String = cur[0]
	var n: int = cur[1]
	if s["kind"] == "cat":
		if held_n > 0 and held_id != id:
			held_id = ""     # Kreativ: Gehaltenes auf die Auswahl legen = wegwerfen
			held_n = 0
		elif id != "":
			if held_id == id:
				held_n = mini(held_n + WWItems.stack_of(id), WWItems.stack_of(id))
			else:
				held_id = id
				held_n = WWItems.stack_of(id)
				held_w = 0
		_click()
		return
	if s["kind"] == "out":
		if id == "":
			return
		if held_n == 0:
			held_id = id
			held_n = n
			held_w = 0
			_slot_set(s, "", 0, 0)
		elif held_id == id and held_n + n <= WWItems.stack_of(id):
			held_n += n
			_slot_set(s, "", 0, 0)
		_click()
		return
	if held_n == 0:
		if id == "":
			return
		held_id = id
		held_n = n
		held_w = cur[2]
		_slot_set(s, "", 0, 0)
	elif id == "":
		_slot_set(s, held_id, held_n, held_w)
		held_id = ""
		held_n = 0
	elif id == held_id and WWItems.stack_of(id) > 1:
		var room := WWItems.stack_of(id) - n
		var put := mini(room, held_n)
		_slot_set(s, id, n + put, 0)
		held_n -= put
		if held_n == 0:
			held_id = ""
	else:
		var t := [held_id, held_n, held_w]
		held_id = id
		held_n = n
		held_w = cur[2]
		_slot_set(s, t[0], t[1], t[2])
	_click()


## X: Hälfte nehmen (Hand leer) oder ein Stück ablegen
func press_x() -> void:
	var s: Dictionary = _slots[cursor]
	var cur := _slot_get(s)
	var id: String = cur[0]
	var n: int = cur[1]
	if s["kind"] == "cat":
		if id != "" and (held_n == 0 or held_id == id):
			held_id = id
			held_n = mini(held_n + 1, WWItems.stack_of(id))
			_click()
		return
	if s["kind"] == "out":
		press_a()
		return
	if held_n == 0:
		if id == "" or n <= 0:
			return
		var take := int(ceil(n / 2.0))
		held_id = id
		held_n = take
		held_w = cur[2]
		_slot_set(s, id, n - take, cur[2])
	else:
		if id == "":
			_slot_set(s, held_id, 1, held_w)
		elif id == held_id and n < WWItems.stack_of(id):
			_slot_set(s, id, n + 1, cur[2])
		else:
			return
		held_n -= 1
		if held_n == 0:
			held_id = ""
	_click()


## Y: Stapel in den anderen Bereich verschieben
func press_y() -> void:
	var s: Dictionary = _slots[cursor]
	var cur := _slot_get(s)
	var id: String = cur[0]
	var n: int = cur[1]
	if id == "" or n <= 0:
		return
	var kind: String = s["kind"]
	if kind == "cat":
		var left: int = game.inv.add(id, WWItems.stack_of(id))
		_click()
		return
	var targets: Array = []   # [Inv, von, bis]
	match mode:
		"inv":
			targets = [[game.inv, 0, 9]] if kind == "main" else [[game.inv, 9, 36]]
		"creative":
			_slot_set(s, "", 0, 0)
			_click()
			return
		"chest":
			targets = [[box_inv, 0, 27]] if kind != "box" else [[game.inv, 0, 36]]
		"furnace":
			if kind == "box" or kind == "out":
				targets = [[game.inv, 0, 36]]
			elif WWRecipes.smelt_result(id) != "":
				targets = [[box_inv, 0, 1]]
			elif WWRecipes.fuel_of(id) > 0.0:
				targets = [[box_inv, 1, 2]]
			else:
				targets = [[game.inv, 0, 9]] if kind == "main" else [[game.inv, 9, 36]]
	var rest := n
	for t in targets:
		rest = _put_range(t[0], t[1], t[2], id, rest, cur[2])
	if rest != n:
		_slot_set(s, id if rest > 0 else "", rest, cur[2])
		if box_inv != null and targets[0][0] == box_inv:
			be["inv"] = box_inv.to_array()
			changed.emit()
		_click()


func _put_range(inv: WWItems.Inv, from: int, to: int, id: String, n: int, w: int) -> int:
	var stack := WWItems.stack_of(id)
	if stack > 1:
		for i in range(from, to):
			if inv.ids[i] == id and inv.counts[i] < stack:
				var put := mini(n, stack - inv.counts[i])
				inv.counts[i] += put
				n -= put
				if n == 0:
					return 0
	for i in range(from, to):
		if inv.is_empty(i):
			var put := mini(n, stack)
			inv.set_slot(i, id, put, w)
			n -= put
			if n == 0:
				return 0
	return n


func _click() -> void:
	StonehubSound.play("ww_menu_move", -4.0)
	queue_redraw()


# --- Zeichnen ----------------------------------------------------------------------------------

func _draw() -> void:
	if not active:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.02, 0.55))
	draw_style_box(WWUi.box(WWUi.BG, WWUi.LINE, 14), _panel)
	var x0 := _panel.position.x + 24.0
	var title := _title
	if mode == "creative":
		title = "Kreativ"
	draw_string(_font, Vector2(x0, _panel.position.y + 44.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, WWUi.TEXT)
	if mode == "creative":
		var tx := x0 + 8.0
		var ty := _panel.position.y + 66.0
		for i in WWItems.CATS.size():
			var name: String = WWItems.CATS[i]
			var tw := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			if i == tab:
				draw_style_box(WWUi.box(Color(WWUi.ACCENT, 0.18), WWUi.ACCENT, 8), Rect2(tx - 8, ty, tw + 16, 30))
			draw_string(_font, Vector2(tx, ty + 21.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19,
				WWUi.TEXT if i == tab else WWUi.DIM)
			tx += tw + 26.0
		var lb := "LB/RB: Reiter"
		var lw := _font.get_string_size(lb, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(_font, Vector2(_panel.end.x - 24.0 - lw, _panel.position.y + 42.0), lb, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WWUi.DIM)
	if mode == "furnace":
		_draw_furnace()
	for k in _slots.size():
		var s: Dictionary = _slots[k]
		var cur := _slot_get(s)
		WWUi.draw_slot(self, s["rect"], cur[0], cur[1] if s["kind"] != "cat" else 1, cur[2], k == cursor, _font)
	# Name unter dem Cursor
	var cur := _slot_get(_slots[cursor])
	var info := ""
	if held_n > 0:
		info = "In der Hand: %s ×%d" % [WWItems.name_of(held_id), held_n]
	elif cur[0] != "":
		info = WWItems.name_of(cur[0])
	draw_string(_font, Vector2(x0, _panel.end.y - 52.0), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, WWUi.TEXT)
	var hint := "A Nehmen/Ablegen   X Hälfte/Eins   Y Verschieben   B Schließen"
	if mode == "creative":
		hint = "A Nehmen/Ablegen   X Eins   Y In die Leiste   B Schließen"
	draw_string(_font, Vector2(x0, _panel.end.y - 22.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, WWUi.DIM)
	# Gehaltener Stapel am Cursor
	if held_n > 0:
		var r: Rect2 = _slots[cursor]["rect"]
		var hr := Rect2(r.position + Vector2(18, -20), Vector2(44, 44))
		WWIcons.draw(self, held_id, hr)
		if held_n > 1:
			var t := str(held_n)
			draw_string_outline(_font, hr.end - Vector2(18, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 4, Color(0, 0, 0, 0.9))
			draw_string(_font, hr.end - Vector2(18, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, WWUi.TEXT)


func _draw_furnace() -> void:
	var a: Rect2 = _slots[0]["rect"]
	var o: Rect2 = _slots[2]["rect"]
	var burn := float(be.get("brennt", 0.0))
	var burn_max := maxf(float(be.get("brenn_max", 1.0)), 0.01)
	var prog := float(be.get("fortschritt", 0.0)) / WWRecipes.SMELT_TIME
	# Flamme zwischen Zutat und Brennstoff
	var fr := Rect2(a.position + Vector2(a.size.x + 12, 28), Vector2(22, 26))
	draw_rect(fr, Color(1, 1, 1, 0.08))
	if burn > 0.0:
		var f := clampf(burn / burn_max, 0.0, 1.0)
		draw_rect(Rect2(fr.position + Vector2(0, fr.size.y * (1.0 - f)), Vector2(fr.size.x, fr.size.y * f)), Color8(255, 150, 40))
	# Pfeil mit Fortschritt
	var ar := Rect2(Vector2(a.end.x + 50, o.get_center().y - 8), Vector2(o.position.x - a.end.x - 66, 16))
	draw_rect(ar, Color(1, 1, 1, 0.12))
	draw_rect(Rect2(ar.position, Vector2(ar.size.x * clampf(prog, 0.0, 1.0), ar.size.y)), WWUi.ACCENT)
	var tip := PackedVector2Array([ar.end + Vector2(0, -20), ar.end + Vector2(16, -8), ar.end + Vector2(0, 4)])
	draw_colored_polygon(tip, WWUi.ACCENT if prog >= 0.99 else Color(1, 1, 1, 0.2))
	draw_string(_font, Vector2(a.position.x - 4, a.position.y - 6), "Zutat", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WWUi.DIM)
	draw_string(_font, Vector2(a.position.x - 4, _slots[1]["rect"].end.y + 18), "Brennstoff", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WWUi.DIM)
	draw_string(_font, Vector2(o.position.x, o.position.y - 6), "Ergebnis", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WWUi.DIM)
