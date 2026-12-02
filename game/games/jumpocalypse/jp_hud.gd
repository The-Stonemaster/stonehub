class_name JPHud
extends Control
## Anzeige im Spiel: Herzen, Deckel, Höhe und Rekord, Punkte, Kronkorken, laufende Gegenstände,
## Warnungen (Böe, Trümmer, Stromausfall), Nebel-Abstand, Zonen- und Freischalt-Banner, Hinweis zum Start.

const D = preload("res://games/jumpocalypse/jp_defs.gd")
const S := 3.0   ## Pixelgröße der Symbole

var run: JPRun
var best_m := 0
var height_t: PixelText
var record_t: PixelText
var score_t: PixelText
var caps_t: PixelText
var warn_t: PixelText
var fog_t: PixelText
var banner_t: PixelText
var banner_sub: PixelText
var hint_t: PixelText
var _banner_time := 0.0
var _hint_time := 0.0
var _warn_text := ""
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	height_t = _txt("0 M", Vector2(640, 22), 6.0, StonehubStyle.TEXT, PixelText.Align.CENTER)
	record_t = _txt("", Vector2(640, 72), 2.5, StonehubStyle.TEXT_DIM, PixelText.Align.CENTER)
	score_t = _txt("0", Vector2(1248, 22), 5.0, StonehubStyle.TEXT, PixelText.Align.RIGHT)
	caps_t = _txt("0", Vector2(1248, 66), 3.0, Color8(255, 220, 110), PixelText.Align.RIGHT)
	warn_t = _txt("", Vector2(640, 128), 4.0, Color8(255, 210, 80), PixelText.Align.CENTER)
	fog_t = _txt("", Vector2(32, 760), 3.0, Color8(226, 244, 110))
	banner_t = _txt("", Vector2(640, 250), 7.0, StonehubStyle.TEXT, PixelText.Align.CENTER)
	banner_sub = _txt("", Vector2(640, 314), 3.5, StonehubStyle.ACCENT, PixelText.Align.CENTER)
	hint_t = _txt("A Springen · X Sprinten · Runter + A Durchfallen · Start Pause", Vector2(640, 700), 2.5, StonehubStyle.TEXT, PixelText.Align.CENTER)


func _txt(t: String, p: Vector2, size_px: float, c: Color, a := PixelText.Align.LEFT) -> PixelText:
	var l := PixelText.new(t, size_px, c, a)
	l.shadow_color = Color(0, 0, 0, 0.7)
	l.position = p
	add_child(l)
	return l


func start(r: JPRun, best: int) -> void:
	run = r
	best_m = best
	_banner_time = 0.0
	banner_t.text = ""
	banner_sub.text = ""
	_hint_time = 6.0
	hint_t.modulate.a = 1.0
	show_banner(D.character(r.chara["id"])["name"], "Klettere, solange du kannst!", 2.2)


func show_banner(big: String, small: String, time: float = 2.6, color: Color = StonehubStyle.TEXT) -> void:
	banner_t.text = big
	banner_t.color = color
	banner_sub.text = small
	_banner_time = time
	banner_t.modulate.a = 1.0
	banner_sub.modulate.a = 1.0


func _process(delta: float) -> void:
	if run == null:
		return
	_t += delta
	height_t.text = "%d M" % run.height_m()
	var rec := maxi(best_m, run.max_m)
	record_t.text = "Höchster Punkt %d M · Rekord %d M" % [run.max_m, rec] if run.max_m > run.height_m() + 2 else "Rekord %d M" % rec
	score_t.text = D.fmt(run.score())
	caps_t.text = "%d" % run.caps
	# Warnungen
	var w := ""
	match run.ev:
		D.Ev.GUST:
			var arrows := ">>>" if run.ev_dir > 0 else "<<<"
			w = ("Böe von links " if run.ev_dir > 0 else "Böe von rechts ") + arrows
		D.Ev.DEBRIS:
			w = "Trümmer von oben!"
		D.Ev.BLACKOUT:
			w = "Stromausfall!" if run.ev_phase == 1 or run.ev_t < 2.0 else ""
	warn_t.text = w
	warn_t.visible = w != "" and int(_t * 4.0) % 4 != 0
	# Nebel-Abstand
	var fog_m := (run.fog_y - run.pos.y) / D.TILE
	if run.fog_active and fog_m < 30.0 and not run.over:
		fog_t.text = "Giftnebel %d M unter dir" % maxi(0, int(fog_m)) if fog_m > 0.5 else "Im Giftnebel!"
		fog_t.color = Color8(226, 244, 110) if fog_m > 10.0 else Color8(255, 140, 110)
	else:
		fog_t.text = ""
	if _banner_time > 0.0:
		_banner_time -= delta
		var a := clampf(_banner_time / 0.5, 0.0, 1.0)
		banner_t.modulate.a = a
		banner_sub.modulate.a = a
	if _hint_time > 0.0:
		_hint_time -= delta
		hint_t.modulate.a = clampf(_hint_time / 0.8, 0.0, 1.0)
	queue_redraw()


func _icon(name: String, pos: Vector2, scale_f: float = S, mod: Color = Color.WHITE) -> void:
	var r := JPArt.region(name)
	draw_texture_rect_region(JPArt.atlas, Rect2(pos, r.size * scale_f), r, mod)


func _draw() -> void:
	if run == null:
		return
	# leichte Leiste oben, damit Zahlen vor hellem Himmel lesbar bleiben
	var c0 := Color(0.02, 0.05, 0.12, 0.42)
	var c1 := Color(0.02, 0.05, 0.12, 0.0)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 120), Vector2(0, 120)]), PackedColorArray([c0, c0, c1, c1]))
	var x := 32.0
	for i in run.max_hearts:
		var full := i < run.hearts
		var bounce := 0.0
		if full and run.hearts == 1:
			bounce = -absf(sin(_t * 6.0)) * 4.0
		_icon("heart_1" if full else "heart_0", Vector2(x, 24.0 + bounce))
		x += 38.0
	if run.shield:
		_icon("item_lid", Vector2(x + 4.0, 20.0))
	# Kronkorken-Symbol neben der Zahl
	var cw := caps_t.width()
	_icon("cap_0", Vector2(1248.0 - cw - 34.0, 60.0), 2.5)
	# laufende Gegenstände
	var y := 70.0
	var items := [["item_boots", run.boots_t, D.BOOTS_TIME], ["item_rocket", run.rocket_t, D.ROCKET_TIME], ["item_mask", run.mask_t, D.MASK_TIME]]
	for it: Array in items:
		var t: float = it[1]
		if t <= 0.0:
			continue
		_icon(it[0], Vector2(32.0, y), 3.0)
		var k := t / float(it[2])
		draw_rect(Rect2(76.0, y + 14.0, 100.0, 8.0), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(76.0, y + 14.0, 100.0 * k, 8.0), StonehubStyle.ACCENT if t > 2.0 or int(_t * 8.0) % 2 == 0 else Color8(255, 140, 110))
		y += 44.0
	# Leiste für den Doppelsprung bzw. das Gleiten
	if run.chara.get("hover", false) and not run.on_ground:
		draw_rect(Rect2(32.0, y + 10.0, 100.0, 6.0), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(32.0, y + 10.0, 100.0 * clampf(run._hover_left / D.HOVER_TIME, 0.0, 1.0), 6.0), Color8(90, 240, 220))
