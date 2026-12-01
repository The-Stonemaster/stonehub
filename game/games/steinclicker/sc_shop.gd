class_name SCShop
extends Control
## Gebäude-Liste rechts: Symbol, Name, Preis (grün = bezahlbar), Anzahl. Oben die Kaufmenge 1 / 10 / 100.
## Blättert mit der Auswahl (animiert), lässt sich per Finger ziehen. Nach dem letzten sichtbaren Gebäude
## steht ein verdecktes „???“. Wird zehnmal je Sekunde und bei Änderungen neu gezeichnet.

const HEAD := Rect2(864, 14, 400, 48)
const LIST := Rect2(864, 70, 400, 620)
const ROW_H := 62.0
const OK_COL := Color8(140, 230, 150)
const BAD_COL := Color8(235, 125, 115)

var game: SCGame
var focused := false
var index := 0
var scroll := 0.0             ## oberste Zeile (in Zeilen, animiert)
var font: Font
var list: Control
var _target := 0.0
var _redraw_t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font
	list = Control.new()
	list.position = LIST.position
	list.size = LIST.size
	list.clip_contents = true
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	list.draw.connect(_draw_list)
	add_child(list)


func visible_rows() -> int:
	return floori(LIST.size.y / ROW_H)


## Zeilen in der Liste (sichtbare Gebäude + „???“)
func row_count() -> int:
	if game == null:
		return 0
	return mini(game.revealed + 1, game.owned.size())


func select(i: int, animate := true) -> void:
	index = clampi(i, 0, maxi(0, game.revealed - 1))
	var vis := visible_rows()
	if index < _target + 1:
		_target = maxf(0.0, index - 1)
	elif index > _target + vis - 2:
		_target = index - vis + 2
	_target = clampf(_target, 0.0, maxf(0.0, row_count() - vis))
	if not animate:
		scroll = _target
	refresh()


func scroll_by(rows: float) -> void:
	_target = clampf(_target + rows, 0.0, maxf(0.0, row_count() - visible_rows()))
	refresh()


## Zeile unter dem Punkt (Bildschirm), -1 = keine
func row_at(p: Vector2) -> int:
	if not LIST.has_point(p):
		return -1
	var r := int(floorf((p.y - LIST.position.y) / ROW_H + scroll))
	return r if r >= 0 and r < row_count() else -1


## Kaufmengen-Schalter: Index 0..2 unter dem Punkt, -1 = keiner
func amount_at(p: Vector2) -> int:
	for i in 3:
		if _amount_rect(i).grow(4).has_point(p):
			return i
	return -1


func _amount_rect(i: int) -> Rect2:
	return Rect2(HEAD.end.x - 3 * 62 + i * 62, HEAD.position.y + 8, 56, 34)


func refresh() -> void:
	queue_redraw()
	list.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if absf(scroll - _target) > 0.001:
		scroll = lerpf(scroll, _target, minf(1.0, delta * 14.0))
		if absf(scroll - _target) < 0.01:
			scroll = _target
		list.queue_redraw()
	_redraw_t -= delta
	if _redraw_t <= 0.0:
		_redraw_t = 0.1
		refresh()


func _draw() -> void:
	if game == null:
		return
	draw_string(font, HEAD.position + Vector2(6, 34), "Gebäude", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, StonehubStyle.TEXT)
	draw_string(font, HEAD.position + Vector2(140, 33), "Menge", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, StonehubStyle.TEXT_DIM)
	for i in 3:
		var r := _amount_rect(i)
		var on := SCDefs.BUY_AMOUNTS[i] == game.buy_amount
		draw_style_box(SCArt.box(Color(StonehubStyle.ACCENT, 0.22) if on else Color(1, 1, 1, 0.05),
			StonehubStyle.ACCENT if on else Color(1, 1, 1, 0.12), 8, 2 if on else 1), r)
		draw_string(font, r.position + Vector2(0, 24), "×%d" % SCDefs.BUY_AMOUNTS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18,
			StonehubStyle.TEXT if on else StonehubStyle.TEXT_DIM)
	# Bildlaufleiste
	var n := row_count()
	var vis := visible_rows()
	if n > vis:
		var h := LIST.size.y * vis / n
		var y := LIST.position.y + (LIST.size.y - h) * scroll / maxf(1.0, n - vis)
		draw_rect(Rect2(LIST.end.x + 4, y, 4, h), Color(1, 1, 1, 0.18))


func _draw_list() -> void:
	if game == null:
		return
	var n := row_count()
	var first := int(floorf(scroll))
	for r in range(first, mini(n, first + visible_rows() + 2)):
		var y := (r - scroll) * ROW_H
		_draw_row(r, Rect2(0, y + 2, LIST.size.x - 6, ROW_H - 4))


func _draw_row(b: int, rect: Rect2) -> void:
	var locked := b >= game.revealed
	var sel := focused and b == index and not locked
	var bd: Dictionary = SCDefs.BUILDINGS[b]
	if sel:
		list.draw_style_box(SCArt.box(Color(0.08, 0.18, 0.12, 0.94), StonehubStyle.ACCENT, 10, 2), rect)
	elif b == index and not locked:
		list.draw_style_box(SCArt.box(Color(0.09, 0.11, 0.15, 0.9), Color(1, 1, 1, 0.22), 10, 1), rect)
	else:
		list.draw_style_box(SCArt.box(Color(0.06, 0.08, 0.12, 0.82), Color(1, 1, 1, 0.07), 10, 1), rect)
	var price := game.building_price(b)
	var can := not locked and game.stones >= price
	var icon_r := Rect2(rect.position + Vector2(8, 5), Vector2(48, 48))
	SCArt.draw_icon(list, str(bd["key"]), icon_r, Color.WHITE, locked)
	if locked:
		list.draw_rect(icon_r, Color(0.02, 0.03, 0.05, 0.9))
		list.draw_string(font, icon_r.position + Vector2(0, 34), "?", HORIZONTAL_ALIGNMENT_CENTER, 48, 30, Color(1, 1, 1, 0.3))
	var name := "???" if locked else str(bd["name"])
	list.draw_string(font, rect.position + Vector2(66, 27), name, HORIZONTAL_ALIGNMENT_LEFT, 240, 22,
		StonehubStyle.TEXT if (sel or can) else StonehubStyle.TEXT_DIM)
	var pcol := OK_COL if can else (BAD_COL if not locked else Color(1, 1, 1, 0.3))
	list.draw_circle(rect.position + Vector2(73, 43), 5.0, Color(SCArt.STONE, 0.9 if not locked else 0.3))
	var ptext := SCDefs.fmt(price)
	if game.buy_amount > 1 and not locked:
		ptext += "  (×%d)" % game.buy_amount
	list.draw_string(font, rect.position + Vector2(84, 49), ptext, HORIZONTAL_ALIGNMENT_LEFT, 240, 17, pcol)
	if not locked and game.owned[b] > 0:
		list.draw_string(font, rect.position + Vector2(0, 42), str(game.owned[b]), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 12, 34,
			Color(1, 1, 1, 0.55 if sel else 0.35))
