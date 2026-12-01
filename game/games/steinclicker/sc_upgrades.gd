class_name SCUpgrades
extends Control
## Upgrade-Raster in der Mitte: alle kaufbaren Upgrades nach Preis sortiert, 6 je Reihe, 3 Reihen sichtbar
## (blättert mit der Auswahl). Bezahlbare Upgrades leuchten, die übrigen sind abgedunkelt. Gebäude-Upgrades
## tragen einen Rahmen in der Farbe ihrer Stufe (Bronze … Sternenstaub).

const HEAD := Rect2(452, 72, 400, 34)
const GRID := Rect2(456, 108, 396, 190)
const COLS := 6
const CELL := 64.0
const VIS_ROWS := 3

var game: SCGame
var focused := false
var index := 0
var scroll := 0.0
var font: Font
var grid: Control
var _target := 0.0
var _redraw_t := 0.0
var _flash := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font
	grid = Control.new()
	grid.position = GRID.position
	grid.size = GRID.size
	grid.clip_contents = true
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	grid.draw.connect(_draw_grid)
	add_child(grid)


func items() -> Array[Dictionary]:
	return game.available_upgrades() if game != null else []


func count() -> int:
	return items().size()


func current() -> Dictionary:
	var list := items()
	return list[index] if index >= 0 and index < list.size() else {}


func rows() -> int:
	return int(ceilf(count() / float(COLS)))


## Bewegt die Auswahl; false, wenn es in diese Richtung nicht weitergeht (Rand).
func move(dx: int, dy: int) -> bool:
	var n := count()
	if n == 0:
		return false
	var col := index % COLS
	var row := index / COLS
	if dx != 0:
		var c := col + dx
		if c < 0 or c >= COLS or row * COLS + c >= n:
			return false
		index = row * COLS + c
	if dy != 0:
		var r := row + dy
		if r < 0 or r >= rows():
			return false
		index = mini(r * COLS + col, n - 1)
	_follow()
	refresh()
	return true


func select(i: int) -> void:
	index = clampi(i, 0, maxi(0, count() - 1))
	_follow()
	refresh()


## Nach Änderungen der Liste: Auswahl in den Grenzen halten, möglichst auf demselben Upgrade.
func list_changed(prev_key: String, grew: bool) -> void:
	var list := items()
	var found := -1
	for i in list.size():
		if list[i]["key"] == prev_key:
			found = i
			break
	index = found if found >= 0 else clampi(index, 0, maxi(0, list.size() - 1))
	if grew:
		_flash = 1.2
	_follow()
	refresh()


func scroll_by(r: float) -> void:
	_target = clampf(_target + r, 0.0, maxf(0.0, rows() - VIS_ROWS))
	refresh()


func _follow() -> void:
	var row := index / COLS
	if row < _target:
		_target = row
	elif row > _target + VIS_ROWS - 1:
		_target = row - VIS_ROWS + 1
	_target = clampf(_target, 0.0, maxf(0.0, rows() - VIS_ROWS))


## Upgrade-Index unter dem Punkt, -1 = keins
func cell_at(p: Vector2) -> int:
	if not GRID.has_point(p):
		return -1
	var c := int((p.x - GRID.position.x) / CELL)
	var r := int(floorf((p.y - GRID.position.y) / CELL + scroll))
	if c < 0 or c >= COLS:
		return -1
	var i := r * COLS + c
	return i if i >= 0 and i < count() else -1


func refresh() -> void:
	queue_redraw()
	grid.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if absf(scroll - _target) > 0.001:
		scroll = lerpf(scroll, _target, minf(1.0, delta * 14.0))
		if absf(scroll - _target) < 0.01:
			scroll = _target
		grid.queue_redraw()
	if _flash > 0.0:
		_flash -= delta
		queue_redraw()
	_redraw_t -= delta
	if _redraw_t <= 0.0:
		_redraw_t = 0.1
		refresh()


func _draw() -> void:
	if game == null:
		return
	var col := StonehubStyle.TEXT
	if _flash > 0.0:
		col = StonehubStyle.TEXT.lerp(SCUi.GOLD, absf(sin(_flash * 8.0)))
	draw_string(font, HEAD.position + Vector2(6, 28), "Upgrades", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, col)
	var n := count()
	if n > 0:
		draw_string(font, HEAD.position + Vector2(130, 27), "%d verfügbar" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, StonehubStyle.TEXT_DIM)
	else:
		draw_string(font, GRID.position + Vector2(8, 40), "Noch keine Upgrades.", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, StonehubStyle.TEXT_DIM)
		draw_string(font, GRID.position + Vector2(8, 66), "Kaufe Gebäude und klopf weiter!", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, StonehubStyle.TEXT_DIM)
	if rows() > VIS_ROWS:
		var h := GRID.size.y * VIS_ROWS / rows()
		var y := GRID.position.y + (GRID.size.y - h) * scroll / maxf(1.0, rows() - VIS_ROWS)
		draw_rect(Rect2(GRID.end.x - 2, y, 4, h), Color(1, 1, 1, 0.18))


func _draw_grid() -> void:
	if game == null:
		return
	var list := items()
	var first := int(floorf(scroll)) * COLS
	var last := mini(list.size(), first + (VIS_ROWS + 1) * COLS)
	for i in range(first, last):
		var u: Dictionary = list[i]
		var c := i % COLS
		var r := i / COLS
		var rect := Rect2(c * CELL + 2, (r - scroll) * CELL + 2, CELL - 6, CELL - 6)
		var can := game.stones >= game.upgrade_price(u)
		var frame := Color(1, 1, 1, 0.14)
		if int(u["tier"]) >= 0 and str(u["kind"]) == "geb":
			frame = SCDefs.TIER_COLORS[int(u["tier"])]
		elif str(u["kind"]) == "gold":
			frame = SCArt.GOLD
		elif str(u["kind"]) == "hammer":
			frame = SCDefs.TIER_COLORS[mini(int(u["tier"]), 7)]
		grid.draw_style_box(SCArt.box(Color(0.05, 0.07, 0.1, 0.9), Color(frame, 0.85 if can else 0.4), 8, 2), rect)
		var key := str(u["icon"])
		SCArt.draw_icon(grid, key, Rect2(rect.position + Vector2(5, 5), Vector2(48, 48)), u.get("color", Color.WHITE), not can)
		if i == index:
			var hl := rect.grow(2)
			if focused:
				grid.draw_style_box(SCArt.box(Color(0, 0, 0, 0), StonehubStyle.ACCENT, 10, 3), hl)
			else:
				grid.draw_style_box(SCArt.box(Color(0, 0, 0, 0), Color(1, 1, 1, 0.35), 10, 1), hl)
