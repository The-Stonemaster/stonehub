class_name WWCraft
extends Control
## Rezeptliste (wie in Konsolenfassungen klassischer Würfel-Sandboxspiele): links Reiter und Rezepte, rechts Ergebnis und Zutaten
## mit „vorhanden / nötig“. A stellt her (halten = mehrfach), LB/RB wechselt den Reiter, B schließt.
## Ohne Werkbank sind nur die Grundlagen herstellbar; Rezepte für die Werkbank sind sichtbar, aber
## mit Hinweis gesperrt.

signal closed
signal crafted(id: String, n: int)

const ROW_H := 50.0
const ROWS := 9

var game: Node
var active := false
var at_workbench := false
var tab := 0
var index := 0
var scroll := 0
var _list: Array[Dictionary] = []
var _font: Font
var _repeat := WWUi.Repeat.new()
var _opened := -1
var _hold_t := 0.0
var _panel := Rect2(140, 70, 1000, 660)


func setup(p_game: Node) -> void:
	game = p_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visible = false


func open(workbench: bool) -> void:
	at_workbench = workbench
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_fill()
	queue_redraw()


func close() -> void:
	if not active:
		return
	active = false
	visible = false
	closed.emit()


func _fill() -> void:
	_list = WWRecipes.in_cat(WWRecipes.CATS[tab])
	index = clampi(index, 0, maxi(0, _list.size() - 1))
	_clamp_scroll()


func _clamp_scroll() -> void:
	if index < scroll:
		scroll = index
	if index >= scroll + ROWS:
		scroll = index - ROWS + 1


func current() -> Dictionary:
	return _list[index] if index < _list.size() else {}


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d.y != 0 and not _list.is_empty():
		var n := clampi(index + d.y, 0, _list.size() - 1)
		if n != index:
			index = n
			_clamp_scroll()
			StonehubSound.play("ww_menu_move", -6.0)
			queue_redraw()
	if Input.is_action_just_pressed("sh_tab_prev") or (d.x < 0):
		_set_tab(tab - 1)
	elif Input.is_action_just_pressed("sh_tab_next") or (d.x > 0):
		_set_tab(tab + 1)
	if Input.is_action_just_pressed("sh_accept"):
		_hold_t = 0.0
		craft_once()
	elif Input.is_action_pressed("sh_accept"):
		_hold_t += delta
		if _hold_t > 0.45:
			_hold_t -= 0.12
			craft_once()
	if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("ww_craft"):
		StonehubSound.play("ww_menu_back", -4.0)
		close()


func _set_tab(t: int) -> void:
	t = clampi(t, 0, WWRecipes.CATS.size() - 1)
	if t == tab:
		return
	tab = t
	index = 0
	scroll = 0
	_fill()
	StonehubSound.play("ww_menu_move", -6.0)
	queue_redraw()


## Stellt das gewählte Rezept einmal her. Gibt true zurück, wenn es geklappt hat.
func craft_once() -> bool:
	var r := current()
	if r.is_empty():
		return false
	if not WWRecipes.can_craft(r, game.inv, at_workbench):
		StonehubSound.play("ww_nope", -6.0)
		return false
	var left := WWRecipes.craft(r, game.inv, at_workbench)
	if left > 0:
		game.drop_from_player(r["out"], left, 0)
	StonehubSound.play("ww_craft", -4.0)
	crafted.emit(r["out"], int(r["n"]))
	queue_redraw()
	return true


func _draw() -> void:
	if not active:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.02, 0.55))
	draw_style_box(WWUi.box(WWUi.BG, WWUi.LINE, 14), _panel)
	var x0 := _panel.position.x + 28.0
	var y0 := _panel.position.y
	draw_string(_font, Vector2(x0, y0 + 48), "Werkbank" if at_workbench else "Herstellen", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, WWUi.TEXT)
	if not at_workbench:
		draw_string(_font, Vector2(x0 + 220, y0 + 46), "An einer Werkbank gibt es mehr Rezepte", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, WWUi.DIM)
	# Reiter
	var tx := x0
	for i in WWRecipes.CATS.size():
		var name: String = WWRecipes.CATS[i]
		var tw := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		if i == tab:
			draw_style_box(WWUi.box(Color(WWUi.ACCENT, 0.18), WWUi.ACCENT, 8), Rect2(tx - 10, y0 + 70, tw + 20, 34))
		draw_string(_font, Vector2(tx, y0 + 94), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, WWUi.TEXT if i == tab else WWUi.DIM)
		tx += tw + 34.0
	# Liste
	var ly := y0 + 124.0
	for row in ROWS:
		var i := scroll + row
		if i >= _list.size():
			break
		var r: Dictionary = _list[i]
		var ok := WWRecipes.can_craft(r, game.inv, at_workbench)
		var rr := Rect2(x0 - 8, ly + row * ROW_H, 440, ROW_H - 4)
		if i == index:
			draw_style_box(WWUi.box(Color(WWUi.ACCENT, 0.16), WWUi.ACCENT, 8), rr)
		WWIcons.draw(self, r["out"], Rect2(rr.position + Vector2(8, 5), Vector2(36, 36)), Color(1, 1, 1, 1.0 if ok else 0.45))
		var label := WWItems.name_of(r["out"]) + ("" if int(r["n"]) == 1 else "  ×%d" % int(r["n"]))
		draw_string(_font, rr.position + Vector2(56, 31), label, HORIZONTAL_ALIGNMENT_LEFT, 360, 20,
			WWUi.TEXT if ok else WWUi.DIM)
	# Pfeile als Dreiecke (die eingebaute Schrift hat keine Pfeilzeichen)
	if scroll > 0:
		var c := Vector2(x0 + 212, ly - 8)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 4), c + Vector2(8, 4), c + Vector2(0, -5)]), WWUi.DIM)
	if scroll + ROWS < _list.size():
		var c := Vector2(x0 + 212, ly + ROWS * ROW_H + 4)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -4), c + Vector2(8, -4), c + Vector2(0, 5)]), WWUi.DIM)
	# Details
	var r := current()
	if not r.is_empty():
		var dx := _panel.position.x + 520.0
		var box := Rect2(dx, y0 + 124, 450, 430)
		draw_style_box(WWUi.box(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.08), 10), box)
		WWIcons.draw(self, r["out"], Rect2(dx + 24, y0 + 146, 72, 72))
		draw_string(_font, Vector2(dx + 112, y0 + 178), WWItems.name_of(r["out"]), HORIZONTAL_ALIGNMENT_LEFT, 320, 26, WWUi.TEXT)
		draw_string(_font, Vector2(dx + 112, y0 + 208), "ergibt %d" % int(r["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, WWUi.DIM)
		draw_string(_font, Vector2(dx + 24, y0 + 262), "Zutaten", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, WWUi.DIM)
		var iy := y0 + 276.0
		for ing in r["ins"]:
			var id: String = ing[0]
			var need := int(ing[1])
			var have := WWRecipes.have(game.inv, id)
			var icon_id: String = WWRecipes.GROUPS[id][0] if WWRecipes.GROUPS.has(id) else id
			WWIcons.draw(self, icon_id, Rect2(dx + 24, iy, 40, 40))
			draw_string(_font, Vector2(dx + 76, iy + 27), WWRecipes.ingredient_name(id), HORIZONTAL_ALIGNMENT_LEFT, 250, 20, WWUi.TEXT)
			var cnt := "%d / %d" % [mini(have, 999), need]
			var cw := _font.get_string_size(cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string(_font, Vector2(dx + 426 - cw, iy + 27), cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
				WWUi.ACCENT if have >= need else WWUi.BAD)
			iy += 50.0
		if r["station"] == "werkbank" and not at_workbench:
			draw_string(_font, Vector2(dx + 24, box.end.y - 24), "Nur an einer Werkbank", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, WWUi.WARN)
	draw_string(_font, Vector2(x0, _panel.end.y - 26), "A Herstellen (halten: mehrfach)   LB/RB Reiter   B Schließen",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, WWUi.DIM)
