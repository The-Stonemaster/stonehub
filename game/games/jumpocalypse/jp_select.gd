class_name JPSelect
extends Control
## Figurenwahl: sechs Karten nebeneinander (links/rechts), gesperrte Figuren als Schatten mit nötiger Höhe.
## A wählt eine freigeschaltete Figur, B zurück.

signal chosen(id: String)
signal back

const D = preload("res://games/jumpocalypse/jp_defs.gd")
const CARD_W := 184.0
const CARD_H := 300.0
const TOP := 150.0

var index := 0
var active := false
var best_m := 0
var records := {}           ## id → [Höhe, Punkte]
var _opened_frame := -1
var _hold_dir := 0
var _hold_t := 0.0
var _t := 0.0
var name_t: PixelText
var title_t: PixelText
var stats_t: PixelText
var desc_l: Label
var lock_t: PixelText


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.05, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var t := PixelText.new("Figur wählen", 7.0, StonehubStyle.TEXT, PixelText.Align.CENTER)
	t.position = Vector2(640, 50)
	add_child(t)
	var panel := JPMenu.make_panel()
	panel.position = Vector2(120, 476)
	panel.size = Vector2(1040, 220)
	add_child(panel)
	name_t = PixelText.new("", 6.0, StonehubStyle.TEXT)
	name_t.position = Vector2(160, 500)
	add_child(name_t)
	title_t = PixelText.new("", 3.0, StonehubStyle.ACCENT)
	title_t.position = Vector2(164, 552)
	add_child(title_t)
	stats_t = PixelText.new("", 3.0, StonehubStyle.TEXT_DIM, PixelText.Align.RIGHT)
	stats_t.position = Vector2(1120, 506)
	add_child(stats_t)
	lock_t = PixelText.new("", 3.0, Color8(255, 190, 110), PixelText.Align.RIGHT)
	lock_t.position = Vector2(1120, 552)
	add_child(lock_t)
	desc_l = StonehubStyle.make_label("", 26, StonehubStyle.TEXT)
	desc_l.position = Vector2(160, 596)
	desc_l.size = Vector2(960, 90)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(desc_l)
	var footer := Node2D.new()
	footer.position = Vector2(120, 732)
	add_child(footer)
	footer.add_child(JPMenu.button_hint("A", "Wählen", 0.0))
	footer.add_child(JPMenu.button_hint("B", "Zurück", 220.0))
	visible = false


func unlocked(i: int) -> bool:
	return best_m >= int(D.CHARACTERS[i]["unlock"])


func open(current_id: String, best: int, recs: Dictionary) -> void:
	best_m = best
	records = recs
	index = D.character_index(current_id)
	visible = true
	active = true
	_opened_frame = Engine.get_process_frames()
	_hold_dir = 0
	_refresh()


func close() -> void:
	visible = false
	active = false


func _refresh() -> void:
	var c: Dictionary = D.CHARACTERS[index]
	var ok := unlocked(index)
	name_t.text = c["name"] if ok else "???"
	title_t.text = c["title"] if ok else "Noch gesperrt"
	var rec: Array = records.get(c["id"], [0, 0])
	stats_t.text = "Herzen %d · Bestes %d M / %s" % [c["hearts"], rec[0], D.fmt(rec[1])] if ok else ""
	lock_t.text = "" if ok else "Freischalten: %d M erreichen (bisher %d M)" % [c["unlock"], best_m]
	desc_l.text = c["text"] if ok else "Erreiche mit einer beliebigen Figur %d Meter Höhe." % c["unlock"]
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if visible:
		queue_redraw()
	if not active or Engine.get_process_frames() == _opened_frame:
		return
	var l := Input.is_action_pressed("sh_left")
	var r := Input.is_action_pressed("sh_right")
	var dir := 0
	if l != r:
		dir = -1 if l else 1
	if dir != _hold_dir:
		_hold_dir = dir
		_hold_t = 0.0
		if dir != 0:
			_move(dir)
	elif dir != 0:
		_hold_t += delta
		if _hold_t > 0.35:
			_hold_t -= 0.12
			_move(dir)
	if Input.is_action_just_pressed("sh_accept"):
		if unlocked(index):
			StonehubSound.play("jp_menu_accept")
			chosen.emit(D.CHARACTERS[index]["id"])
		else:
			StonehubSound.play("jp_locked")
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("jp_menu_back")
		back.emit()


func _move(dir: int) -> void:
	var n := clampi(index + dir, 0, D.CHARACTERS.size() - 1)
	if n != index:
		index = n
		StonehubSound.play("jp_menu_move")
		_refresh()


func _draw() -> void:
	var n := D.CHARACTERS.size()
	var gap := 12.0
	var x0 := 640.0 - (n * CARD_W + (n - 1) * gap) * 0.5
	for i in n:
		var c: Dictionary = D.CHARACTERS[i]
		var sel := i == index
		var ok := unlocked(i)
		var r := Rect2(x0 + i * (CARD_W + gap), TOP - (10.0 if sel else 0.0), CARD_W, CARD_H)
		draw_rect(r, Color(0.07, 0.10, 0.09, 0.95))
		draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.45)), Color(1, 1, 1, 0.05))
		draw_rect(r, StonehubStyle.ACCENT if sel else Color(1, 1, 1, 0.15), false, 3.0 if sel else 1.0)
		# Figur groß (läuft, wenn ausgewählt)
		var fr := "idle"
		if sel and ok:
			fr = ["run1", "run2", "run3", "run2"][int(_t * 8.0) % 4]
		var reg := JPArt.region("%s_%s" % [c["id"], fr])
		var sz := reg.size * 9.0
		var mod := Color.WHITE if ok else Color(0, 0, 0, 0.85)
		draw_texture_rect_region(JPArt.atlas, Rect2(r.position + Vector2((CARD_W - sz.x) * 0.5, 30.0), sz), reg, mod)
		var lbl: String = c["name"] if ok else "???"
		_text(lbl, r.position + Vector2(CARD_W * 0.5, 196.0), 4.0, StonehubStyle.TEXT if sel else StonehubStyle.TEXT_DIM)
		if ok:
			for h in int(c["hearts"]):
				var hr := JPArt.region("heart_1")
				var hw := hr.size.x * 2.0 + 4.0
				var hx := r.position.x + CARD_W * 0.5 - (int(c["hearts"]) * hw) * 0.5 + h * hw
				draw_texture_rect_region(JPArt.atlas, Rect2(Vector2(hx, r.position.y + 240.0), hr.size * 2.0), hr)
		else:
			_text("%d M" % c["unlock"], r.position + Vector2(CARD_W * 0.5, 244.0), 3.0, Color8(255, 190, 110))


var _tex_cache := {}


func _text(t: String, center: Vector2, px: float, c: Color) -> void:
	if not _tex_cache.has(t):
		_tex_cache[t] = ImageTexture.create_from_image(PixelFont.make_image(t))
	var tex: ImageTexture = _tex_cache[t]
	var sz := Vector2(tex.get_size()) * px
	draw_texture_rect(tex, Rect2(center - Vector2(sz.x * 0.5, 0) + Vector2(px, px), sz), false, Color(0, 0, 0, 0.6))
	draw_texture_rect(tex, Rect2(center - Vector2(sz.x * 0.5, 0), sz), false, c)
