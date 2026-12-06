class_name ATHud
extends Node2D
## Athena – Anzeige oben (Magie, Zauber, Bogen, Kiesel, Schlüssel, Herzen), Bossleiste, kurze Hinweise,
## Textfenster im Stil der 16-Bit-Rollenspiele (Schreibmaschine, Name des Sprechers), Erzähltexte auf
## Schwarz und Blenden. Alles in Bildschirmkoordinaten (1280 × 800), Pixelgrafik mit Faktor 4.

const S := ATDefs.SCALE
const CHARS_PER_S := 55.0
const BOX_BG := Color8(18, 24, 64, 240)
const BOX_EDGE := Color8(232, 232, 248)
const BOX_EDGE2 := Color8(110, 130, 200)

var game: ATGame
var _text: Label
var _name: Label
var _crawl: Label
var _toast: Label
var _shown := 0.0
var _last_text := ""
var _anim := 0.0
var _nums := {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ATArt.ensure()
	_text = _label(28, Color8(244, 244, 252))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size = Vector2(1080, 150)
	_text.add_theme_constant_override("line_spacing", 6)
	_name = _label(26, Color8(255, 220, 120))
	_crawl = _label(32, Color8(236, 240, 255))
	_crawl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_crawl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crawl.size = Vector2(980, 300)
	_crawl.position = Vector2(150, 300)
	_toast = _label(24, Color8(255, 250, 230))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.size = Vector2(1280, 40)
	for k in ["kiesel", "pfeile", "schluessel"]:
		var t := PixelText.new("", 4.0, Color8(244, 244, 252))
		add_child(t)
		_nums[k] = t
	var life := PixelText.new("- LEBEN -", 3.0, Color8(250, 200, 120), PixelText.Align.CENTER)
	life.position = Vector2(1280.0 - 10 * 9 * S * 0.5 - 24, 10)
	add_child(life)
	_nums["leben"] = life


func _label(sz: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func set_game(g: ATGame) -> void:
	game = g


func _process(delta: float) -> void:
	if game == null:
		return
	_anim += delta
	var txt := ""
	if not game.dialog.is_empty():
		txt = String(game.dialog["text"])
	elif game.crawl != "":
		txt = game.crawl
	if txt != _last_text:
		_last_text = txt
		_shown = 0.0
	if txt != "":
		_shown += delta * CHARS_PER_S
	_update_labels()
	queue_redraw()


## Text sofort ganz zeigen (erster A-Druck); true, wenn schon alles sichtbar war
func reveal() -> bool:
	if _last_text == "":
		return true
	if _shown >= _last_text.length():
		return true
	_shown = _last_text.length()
	return false


func text_complete() -> bool:
	return _last_text == "" or _shown >= _last_text.length()


func _box_rect() -> Rect2:
	var top := game.pos.y > ATDefs.ROOM_H * 0.58 and game.crawl == ""
	if top:
		return Rect2(40, ATDefs.HUD_H * S + 28, 1200, 210)
	return Rect2(40, 800 - 238, 1200, 210)


func _update_labels() -> void:
	var d := game.dialog
	var in_dialog := not d.is_empty()
	_text.visible = in_dialog
	_name.visible = in_dialog and String(d.get("speaker", "")) != ""
	_crawl.visible = game.crawl != ""
	if in_dialog:
		var r := _box_rect()
		var sp: String = d.get("speaker", "")
		var has_name := sp != ""
		_name.text = sp
		_name.add_theme_color_override("font_color", ATStory.SPEAKER_COLORS.get(sp, Color8(255, 220, 120)))
		_name.position = r.position + Vector2(40, 18)
		_text.position = r.position + Vector2(40, 58 if has_name else 34)
		if d.has("item"):
			_text.position.x = r.position.x + 130
			_text.size.x = 1020
		else:
			_text.size.x = 1110
		_text.text = String(d["text"])
		_text.visible_characters = int(_shown)
	if game.crawl != "":
		_crawl.text = game.crawl
		_crawl.visible_characters = int(_shown)
	var show_toast := game.toast_t > 0.0 and game.mode == "play"
	_toast.visible = show_toast
	if show_toast:
		_toast.text = game.toast
		_toast.position = Vector2(0, 800 - 66)
		_toast.modulate.a = clampf(game.toast_t * 2.0, 0.0, 1.0)
	# Zahlen der Anzeige
	var hud_on := not game.black
	(_nums["leben"] as PixelText).visible = hud_on
	(_nums["kiesel"] as PixelText).text = "%03d" % game.kiesel
	(_nums["kiesel"] as PixelText).position = Vector2(66 * S + 44, 10 * S)
	(_nums["kiesel"] as PixelText).visible = hud_on
	var pf: PixelText = _nums["pfeile"]
	pf.visible = hud_on and game.flags.has("bogen")
	pf.text = "%02d" % game.arrows
	pf.position = Vector2(41 * S + 2, 14 * S + 2)
	pf.px = 3.0
	var ka := ATWorld.key_area(game.room_id)
	var ks: PixelText = _nums["schluessel"]
	ks.visible = hud_on and ka != ""
	ks.text = "%d" % int(game.keys.get(ka, 0)) if ka != "" else ""
	ks.position = Vector2(104 * S + 40, 10 * S)


# =================================================================== Zeichnen =================

func _draw() -> void:
	if game == null:
		return
	if game.black:
		draw_rect(Rect2(0, 0, 1280, 800), Color(0, 0, 0, 1))
	else:
		_draw_bar()
		_draw_boss()
	_draw_fade()
	if game.crawl != "":
		draw_rect(Rect2(0, 0, 1280, 800), Color(0, 0, 0, 1))
	if not game.dialog.is_empty():
		_draw_box(_box_rect())
	if _toast.visible:
		var w := 30.0 + _toast.get_theme_font("font").get_string_size(game.toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_rect(Rect2(640 - w * 0.5, 800 - 70, w, 44), Color(0.04, 0.05, 0.12, 0.78 * _toast.modulate.a))


func _spr(name: String, pos: Vector2, scale_f: float = S, mod: Color = Color.WHITE) -> void:
	var r := ATArt.r(name)
	draw_texture_rect_region(ATArt.tex, Rect2(pos, r.size * scale_f), r, mod)


func _draw_bar() -> void:
	var h := ATDefs.HUD_H * S
	draw_rect(Rect2(0, 0, 1280, h), Color8(14, 16, 30))
	draw_rect(Rect2(0, h - 8, 1280, 4), Color8(40, 46, 84))
	draw_rect(Rect2(0, h - 4, 1280, 4), Color8(8, 8, 16))
	# Magie: senkrechter Balken
	var mx := 6.0 * S
	var my := 3.0 * S
	var mh := 18.0 * S
	draw_rect(Rect2(mx - 4, my - 4, 7 * S + 8, mh + 8), Color8(232, 232, 248))
	draw_rect(Rect2(mx, my, 7 * S, mh), Color8(20, 24, 40))
	var fill := mh * float(game.mana) / float(ATDefs.MANA_MAX)
	draw_rect(Rect2(mx, my + mh - fill, 7 * S, fill), Color8(70, 210, 120))
	draw_rect(Rect2(mx, my + mh - fill, 2 * S, fill), Color8(150, 250, 170))
	# Zauber (Y) und Bogen (X)
	_item_box(Vector2(18 * S, 2 * S), "Y")
	if game.known_spell(game.spell):
		var sn: String = ["item/steingeschoss", "item/steinblock", "item/steinhaut", "item/beben"][game.spell]
		_spr(sn, Vector2(19 * S, 3 * S))
		if game.mana < ATDefs.spell_cost(game.spell):
			draw_rect(Rect2(19 * S, 3 * S, 16 * S, 16 * S), Color(0, 0, 0, 0.5))
	_item_box(Vector2(40 * S, 2 * S), "X")
	if game.flags.has("bogen"):
		_spr("item/bogen", Vector2(41 * S, 1 * S))
	# Kiesel
	_spr("item/kiesel", Vector2(66 * S, 9 * S))
	# Schlüssel im Dungeon
	var ka := ATWorld.key_area(game.room_id)
	if ka != "":
		_spr("item/schluessel", Vector2(98 * S, 5 * S), S * 0.75)
		if game.big_keys.get(ka, false):
			_spr("item/grosser_schluessel", Vector2(118 * S, 4 * S))
	if game.potions > 0:
		_spr("item/trank", Vector2(138 * S, 4 * S))
	# Herzen (bis 10 je Reihe)
	var hearts := game.max_hp / 4
	var x0 := 1280.0 - 10 * 9 * S - 20
	for i in hearts:
		var q := clampi(game.hp - i * 4, 0, 4)
		var row := i / 10
		var col := i % 10
		var shake := Vector2.ZERO
		if game.hp <= 4 and q > 0 and int(_anim * 4.0) % 2 == 0:
			shake = Vector2(0, -S)
		_spr("hud/heart_%d" % q, Vector2(x0 + col * 9 * S, 8 * S + row * 8 * S) + shake, S * (0.9 if hearts > 10 else 1.0))


func _item_box(p: Vector2, btn: String) -> void:
	var sz := Vector2(18 * S, 18 * S)
	draw_rect(Rect2(p - Vector2(4, 4), sz + Vector2(8, 8)), Color8(232, 232, 248))
	draw_rect(Rect2(p, sz), Color8(26, 30, 60))
	draw_rect(Rect2(p, Vector2(sz.x, 4)), Color8(56, 64, 120))
	var c := p + Vector2(sz.x - 10, sz.y - 10)
	draw_circle(c, 15, Color8(232, 232, 248))
	draw_circle(c, 12, Color8(60, 140, 80) if btn == "Y" else Color8(60, 90, 190))
	_glyph(btn, c - Vector2(5, 7))


func _glyph(ch: String, at: Vector2) -> void:
	var img := PixelFont.make_image(ch)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				draw_rect(Rect2(at + Vector2(x * 2, y * 2), Vector2(2, 2)), Color.WHITE)


func _draw_boss() -> void:
	if game.boss.is_empty() or game.boss["dead"] or game.mode == "script":
		return
	var k := clampf(float(game.boss["hp"]) / float(maxi(1, game.boss_max)), 0.0, 1.0)
	var w := 220.0
	var x := 646.0
	var y := 52.0
	var name: String = ATDefs.ENEMY[String(game.boss["type"])]["name"]
	draw_string(ThemeDB.fallback_font, Vector2(x, 38), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color8(255, 150, 140))
	draw_rect(Rect2(x - 6, y - 6, w + 12, 28), Color8(232, 232, 248))
	draw_rect(Rect2(x - 2, y - 2, w + 4, 20), Color8(20, 16, 24))
	draw_rect(Rect2(x, y, w * k, 16), Color8(220, 50, 60))
	draw_rect(Rect2(x, y, w * k, 5), Color8(255, 130, 120))


func _draw_fade() -> void:
	if game.mode != "fade" or game.trans.is_empty():
		return
	var t: float = game.trans["t"]
	var a := t if t < 1.0 else 2.0 - t
	draw_rect(Rect2(0, ATDefs.HUD_H * S, 1280, 800), Color(0, 0, 0, clampf(a, 0.0, 1.0)))


func _draw_box(r: Rect2) -> void:
	draw_rect(r.grow(6), Color8(10, 10, 20, 230))
	draw_rect(r.grow(2), BOX_EDGE)
	draw_rect(r, BOX_EDGE2)
	draw_rect(r.grow(-4), BOX_BG)
	for i in 6:
		var y := r.position.y + 4 + i * (r.size.y - 8) / 6.0
		draw_rect(Rect2(r.position.x + 4, y, r.size.x - 8, 2), Color(1, 1, 1, 0.02 + 0.01 * i))
	if game.dialog.has("item"):
		var id: String = game.dialog["item"]
		var ip := r.position + Vector2(36, 50)
		draw_rect(Rect2(ip - Vector2(6, 6), Vector2(76, 76)), Color(1, 1, 1, 0.08))
		_spr("item/" + id, ip, 4.0)
	if text_complete() and int(_anim * 3.0) % 2 == 0:
		var c := r.position + r.size - Vector2(40, 26)
		draw_colored_polygon(PackedVector2Array([c, c + Vector2(20, 0), c + Vector2(10, 12)]), BOX_EDGE)
