class_name WWHud
extends Control
## Anzeige im Spiel: Fadenkreuz, Schnellleiste, Herzen, Hunger (kleine Brotlaibe), Luftblasen,
## Name des gewählten Gegenstands, kurze Meldungen, rotes Aufblinken bei Schaden, blauer Schleier
## unter Wasser. Gezeichnet wird nur, wenn sich etwas ändert (spart Strom).

const SLOT_W := 56.0
const GAP := 4.0

var game: Node        ## Würfelwelt-Hauptknoten (player, inv, sel)
var _font: Font
var _sig := ""
var _toast := ""
var _toast_t := 0.0
var _toast_col := WWUi.TEXT
var _name_t := 0.0
var _last_sel := -1
var _last_item := ""
var _heart: Array[ImageTexture] = []   ## voll, halb, leer
var _food: Array[ImageTexture] = []
var _bubble: ImageTexture
var _hint: Control
var _hint_t := 0.0


func setup(p_game: Node) -> void:
	game = p_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	var heart := ["..##.##..", ".#ww#..#.", "#w#######", "#########", ".#######.", "..#####..", "...###...", "....#....", "........."]
	var bread := [".........", "..#####..", ".#yYyYy#.", "#yyYyYyy#", "#yyyyyyy#", "#yyyyyyy#", ".#######.", ".........", "........."]
	_heart = _variants(heart, {"#": Color8(214, 38, 46), "w": Color8(255, 170, 170)}, Color8(60, 20, 24))
	_food = _variants(bread, {"#": Color8(140, 84, 36), "y": Color8(222, 160, 76), "Y": Color8(250, 210, 130)}, Color8(52, 38, 24))
	var bub := Image.create_empty(9, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		for x in 9:
			var d := Vector2(x - 4, y - 4).length()
			if d <= 4.0:
				bub.set_pixel(x, y, Color8(120, 190, 255) if d > 3.0 else Color8(60, 120, 220, 160))
	bub.set_pixel(2, 2, Color(1, 1, 1))
	bub.set_pixel(3, 2, Color(1, 1, 1))
	_bubble = _tex(bub)
	_hint = WWUi.hints([["RT", "Abbauen"], ["LT", "Setzen/Benutzen"], ["LB/RB", "Leiste"], ["Y", "Inventar"],
		["X", "Herstellen"], ["Start", "Pause"]], 16)
	var bg := WWUi.panel(WWUi.BG_SOFT, Color(1, 1, 1, 0.08), 10)
	WWUi.place(self, bg, Vector2(20, 18), Vector2(910, 42))
	bg.add_child(_hint)
	_hint.position = Vector2(12, 6)
	_hint_root = bg
	bg.visible = false


var _hint_root: Control


func show_hint(seconds := 10.0) -> void:
	_hint_t = seconds
	_hint_root.visible = true
	_hint_root.modulate.a = 1.0


static func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


## Voll, halb (linke Hälfte), leer – aus einer kleinen Pixelvorlage
static func _variants(rows: Array, pal: Dictionary, empty: Color) -> Array[ImageTexture]:
	var full := Image.create_empty(9, 9, false, Image.FORMAT_RGBA8)
	var half := Image.create_empty(9, 9, false, Image.FORMAT_RGBA8)
	var none := Image.create_empty(9, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		var row: String = rows[y]
		for x in 9:
			var ch := row[x]
			if ch == ".":
				continue
			var c: Color = pal.get(ch, pal.values()[0])
			full.set_pixel(x, y, c)
			half.set_pixel(x, y, c if x <= 4 else empty)
			none.set_pixel(x, y, empty)
	return [_tex(full), _tex(half), _tex(none)]


func toast(text: String, col := WWUi.TEXT, seconds := 2.0) -> void:
	_toast = text
	_toast_col = col
	_toast_t = seconds
	queue_redraw()


func _process(delta: float) -> void:
	if game == null:
		return
	if _hint_t > 0.0:
		_hint_t -= delta
		_hint_root.modulate.a = clampf(_hint_t, 0.0, 1.0)
		if _hint_t <= 0.0:
			_hint_root.visible = false
	var p: WWPlayer = game.player
	var inv: WWItems.Inv = game.inv
	var sel: int = game.sel
	var item := inv.ids[sel] if not inv.is_empty(sel) else ""
	if sel != _last_sel or item != _last_item:
		_last_sel = sel
		_last_item = item
		_name_t = 2.2
	var animating := _toast_t > 0.0 or _name_t > 0.0 or p.hurt_t > 0.0
	_toast_t = maxf(0.0, _toast_t - delta)
	_name_t = maxf(0.0, _name_t - delta)
	var sig := "%d|%d|%d|%d|%s|%s|%s|%s|%d" % [sel, p.health, p.hunger, int(ceil(p.air)), str(p.creative),
		str(p.head_in_water), str(inv.counts), str(inv.ids), int(game.hud_flags)]
	if sig != _sig or animating:
		_sig = sig
		queue_redraw()


func _draw() -> void:
	if game == null:
		return
	var p: WWPlayer = game.player
	var inv: WWItems.Inv = game.inv
	var sel: int = game.sel
	var vp := size
	# unter Wasser / Schaden
	if p.head_in_water:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.1, 0.25, 0.6, 0.22))
	if p.hurt_t > 0.0:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.8, 0.05, 0.05, p.hurt_t * 0.5))
	if int(game.hud_flags) & 1 == 0:
		# Fadenkreuz
		var c := (vp / 2.0).round()
		draw_rect(Rect2(c + Vector2(-10, -1), Vector2(20, 3)), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(c + Vector2(-1, -10), Vector2(3, 20)), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(c + Vector2(-9, 0), Vector2(18, 1)), Color(1, 1, 1, 0.9))
		draw_rect(Rect2(c + Vector2(0, -9), Vector2(1, 18)), Color(1, 1, 1, 0.9))
	# Schnellleiste
	var total := 9 * SLOT_W + 8 * GAP
	var x0 := roundf((vp.x - total) / 2.0)
	var y0 := vp.y - SLOT_W - 14.0
	draw_style_box(WWUi.box(Color(0.03, 0.06, 0.04, 0.55), Color(1, 1, 1, 0.08), 10), Rect2(x0 - 8, y0 - 8, total + 16, SLOT_W + 16))
	for i in 9:
		var r := Rect2(x0 + i * (SLOT_W + GAP), y0, SLOT_W, SLOT_W)
		WWUi.draw_slot(self, r, inv.ids[i], inv.counts[i], inv.wear[i], i == sel, _font)
	# Herzen und Hunger
	if not p.creative:
		var hy := y0 - 34.0
		for i in 10:
			var v := p.health - i * 2
			var t: ImageTexture = _heart[0] if v >= 2 else (_heart[1] if v == 1 else _heart[2])
			var shake := Vector2(0, -2) if p.hurt_t > 0.0 and i % 2 == 0 else Vector2.ZERO
			draw_texture_rect(t, Rect2(Vector2(x0 + i * 22, hy) + shake, Vector2(18, 18)), false)
		for i in 10:
			var v := p.hunger - i * 2
			var t: ImageTexture = _food[0] if v >= 2 else (_food[1] if v == 1 else _food[2])
			draw_texture_rect(t, Rect2(Vector2(x0 + total - 18 - i * 22, hy), Vector2(18, 18)), false)
		if p.head_in_water or p.air < WWPlayer.AIR_TIME - 0.01:
			var n := int(ceil(p.air / WWPlayer.AIR_TIME * 10.0))
			for i in n:
				draw_texture_rect(_bubble, Rect2(Vector2(x0 + total - 18 - i * 22, hy - 24), Vector2(18, 18)), false)
	# Name des gewählten Gegenstands
	if _name_t > 0.0 and not inv.is_empty(sel):
		var name := WWItems.name_of(inv.ids[sel])
		var a := clampf(_name_t / 0.4, 0.0, 1.0)
		var w := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var pos := Vector2(roundf((vp.x - w) / 2.0), y0 - (70.0 if not p.creative else 26.0))
		draw_string_outline(_font, pos, name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.8 * a))
		draw_string(_font, pos, name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, a))
	# Meldung
	if _toast_t > 0.0 and _toast != "":
		var a := clampf(_toast_t / 0.3, 0.0, 1.0)
		var tw := _font.get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var r := Rect2(roundf(vp.x / 2.0 - tw / 2.0 - 20.0), 74.0, tw + 40.0, 42.0)
		draw_style_box(WWUi.box(Color(0.03, 0.07, 0.05, 0.8 * a), Color(_toast_col, 0.5 * a), 21), r)
		draw_string(_font, Vector2(r.position.x + 20.0, r.position.y + 29.0), _toast, HORIZONTAL_ALIGNMENT_LEFT,
			-1, 22, Color(_toast_col, a))
