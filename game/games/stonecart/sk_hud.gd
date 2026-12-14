class_name SKHud
extends Control
## Anzeige im Rennen (1280×800): Item-Fach mit Rad, Münzen, Rangliste links, Runde und Zeit oben rechts,
## Streckenkarte, großer Platz unten rechts, Countdown, Banner (letzte Runde, Ziel, falsche Richtung),
## Warnung vor dem Jagdkristall, Tinte, Blitz und Regen. Alles je Bild aus dem Zustand des Rennens.

const MAP_RECT := Rect2(1046, 150, 210, 230)
const LIST_Y := 214.0
const ROW_H := 37.0

var race: SKRace
var player: SKKart
var t := 0.0
var outline := PackedVector2Array()
var _map_xf := Transform2D()
var _item_box: Panel
var _item_icon: TextureRect
var _item_fallback: Label
var _item_count: PixelText
var _item_name: Label
var _item_bar: Control
var _item_bar_fill: ColorRect
var _coin_icon: TextureRect
var _coin_text: PixelText
var _lap_text: PixelText
var _time_text: PixelText
var _sub_time: Label
var _place_big: PixelText
var _place_dot: PixelText
var _rows: Array[Control] = []
var _row_icons: Array[TextureRect] = []
var _row_place: Array[Label] = []
var _row_hl: Panel
var _center: PixelText
var _banner: PixelText
var _note: Label
var _warn: Label
var _roulette_last := ""
var _roulette_t := 0.0
var _item_pop := 0.0
var _name_t := 0.0
var _place_pop := 0.0
var _last_place := 0
var _banner_t := 0.0
var _note_t := 0.0
var _flash := 0.0
var _go_t := 0.0
var _wrong_t := 0.0
var _ink_blobs: Array[Vector3] = []
var _rain: Array[Vector2] = []
var _rng := RandomNumberGenerator.new()
var lap_info := ""
var _lap_info_t := 0.0
var record_text := ""


func setup(r: SKRace) -> void:
	race = r
	player = r.player
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 5
	for i in 9:
		_ink_blobs.append(Vector3(_rng.randf_range(260, 1020), _rng.randf_range(170, 620), _rng.randf_range(70, 150)))
	for i in 90:
		_rain.append(Vector2(_rng.randf_range(0, 1280), _rng.randf_range(0, 800)))
	_build_outline()
	# Item-Fach
	_item_box = SKUi.panel(Color(0.03, 0.06, 0.05, 0.78), Color(1, 1, 1, 0.7), 18, 4)
	SKUi.place(self, _item_box, Vector2(26, 20), Vector2(116, 116))
	var inner := SKUi.panel(Color(1, 1, 1, 0.06), Color(SKUi.GOLD, 0.9), 13, 3)
	SKUi.place(_item_box, inner, Vector2(7, 7), Vector2(102, 102))
	_item_icon = TextureRect.new()
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_icon.pivot_offset = Vector2(48, 48)
	SKUi.place(_item_box, _item_icon, Vector2(10, 10), Vector2(96, 96))
	_item_fallback = SKUi.label("", 15, SKUi.TEXT, 4)
	_item_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_item_fallback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SKUi.place(_item_box, _item_fallback, Vector2(8, 8), Vector2(100, 100))
	_item_count = SKUi.pixel("", 4.0, SKUi.GOLD, PixelText.Align.RIGHT)
	_item_count.position = Vector2(132, 106)
	add_child(_item_count)
	_item_name = SKUi.label("", 18, SKUi.TEXT, 5)
	SKUi.place(self, _item_name, Vector2(150, 30), Vector2(420, 30))
	_item_bar = Control.new()
	SKUi.place(self, _item_bar, Vector2(30, 140), Vector2(108, 8))
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.5)
	SKUi.place(_item_bar, bar_bg, Vector2.ZERO, Vector2(108, 8))
	_item_bar_fill = ColorRect.new()
	_item_bar_fill.color = SKUi.GOLD
	SKUi.place(_item_bar, _item_bar_fill, Vector2.ZERO, Vector2(108, 8))
	# Münzen
	_coin_icon = TextureRect.new()
	_coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_coin_icon.texture = SKIcons.item("coin")
	SKUi.place(self, _coin_icon, Vector2(28, 156), Vector2(44, 44))
	_coin_text = SKUi.pixel("×0", 4.0, SKUi.GOLD)
	_coin_text.position = Vector2(76, 164)
	add_child(_coin_text)
	# Rangliste
	if race.mode != "tt":
		var list_bg := SKUi.panel(Color(0.03, 0.06, 0.05, 0.45), Color(1, 1, 1, 0.08), 10, 1)
		SKUi.place(self, list_bg, Vector2(16, LIST_Y - 6), Vector2(106, ROW_H * race.karts.size() + 10))
	_row_hl = SKUi.panel(Color(SKUi.ACCENT, 0.3), SKUi.ACCENT, 8, 2)
	SKUi.place(self, _row_hl, Vector2(20, LIST_Y), Vector2(98, ROW_H - 2))
	for i in race.karts.size():
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		SKUi.place(self, row, Vector2(24, LIST_Y + i * ROW_H), Vector2(96, ROW_H))
		var pl := SKUi.label("", 17, SKUi.TEXT, 4)
		SKUi.place(row, pl, Vector2(2, 2), Vector2(30, 30))
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var frame := ColorRect.new()
		SKUi.place(row, frame, Vector2(34, 1), Vector2(34, 34))
		frame.name = "Farbe"
		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		SKUi.place(row, ic, Vector2(35, 2), Vector2(32, 32))
		_rows.append(row)
		_row_icons.append(ic)
		_row_place.append(pl)
	# Runde und Zeit
	_lap_text = SKUi.pixel("RUNDE 1/3", 5.0, SKUi.TEXT, PixelText.Align.RIGHT)
	_lap_text.position = Vector2(1254, 24)
	add_child(_lap_text)
	_time_text = SKUi.pixel("0:00.00", 4.0, SKUi.GOLD, PixelText.Align.RIGHT)
	_time_text.position = Vector2(1254, 70)
	add_child(_time_text)
	_sub_time = SKUi.label("", 17, SKUi.DIM, 4)
	_sub_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	SKUi.place(self, _sub_time, Vector2(900, 104), Vector2(354, 26))
	# Platz
	_place_big = SKUi.pixel("1", 17.0, SKUi.GOLD, PixelText.Align.RIGHT)
	_place_big.position = Vector2(1198, 640)
	add_child(_place_big)
	_place_dot = SKUi.pixel(".", 17.0, SKUi.GOLD)
	_place_dot.position = Vector2(1200, 640)
	add_child(_place_dot)
	# Mitte
	_center = SKUi.pixel("", 17.0, SKUi.TEXT, PixelText.Align.CENTER)
	_center.position = Vector2(640, 230)
	add_child(_center)
	_banner = SKUi.pixel("", 9.0, SKUi.GOLD, PixelText.Align.CENTER)
	_banner.position = Vector2(640, 190)
	add_child(_banner)
	_note = SKUi.label("", 26, SKUi.TEXT, 6)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SKUi.place(self, _note, Vector2(340, 520), Vector2(600, 40))
	_warn = SKUi.label("", 24, SKUi.RED, 6)
	_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SKUi.place(self, _warn, Vector2(340, 120), Vector2(600, 36))
	if race.mode == "tt":
		for row in _rows:
			row.visible = false
		_row_hl.visible = false


func _build_outline() -> void:
	var m := race.track.main()
	var pts := PackedVector2Array()
	var s := 0.0
	while s < m.length:
		var p := m.pos_at(s)
		pts.append(Vector2(p.x, p.z))
		s += 6.0
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var size := hi - lo
	var sc := minf((MAP_RECT.size.x - 20.0) / maxf(size.x, 1.0), (MAP_RECT.size.y - 20.0) / maxf(size.y, 1.0))
	var off := MAP_RECT.position + MAP_RECT.size / 2.0 - (lo + size / 2.0) * sc
	_map_xf = Transform2D(Vector2(sc, 0), Vector2(0, sc), off)
	for p in pts:
		outline.append(_map_xf * p)
	outline.append(outline[0])


func map_point(p: Vector3) -> Vector2:
	return _map_xf * Vector2(p.x, p.z)


# --- je Bild ---------------------------------------------------------------------------------------------

func update_hud(dt: float) -> void:
	t += dt
	if player == null:
		return
	_update_item(dt)
	_coin_text.text = "×%d" % player.coins
	_coin_icon.visible = race.mode != "tt"
	_coin_text.visible = race.mode != "tt"
	var lap := mini(player.lap + 1, race.laps)
	_lap_text.text = "RUNDE %d/%d" % [lap, race.laps]
	var shown_time := race.time if not player.finished else player.finish_time
	_time_text.text = SKUi.fmt_time(shown_time) if race.phase != SKRace.Phase.COUNTDOWN else "0:00.00"
	_lap_info_t = maxf(0.0, _lap_info_t - dt)
	_sub_time.text = lap_info if _lap_info_t > 0.0 else record_text
	# Platz
	var pl := player.place
	if pl != _last_place:
		if _last_place != 0:
			_place_pop = 1.0
		_last_place = pl
	_place_pop = maxf(0.0, _place_pop - dt * 3.0)
	var pc := SKUi.place_color(pl)
	_place_big.text = str(pl)
	_place_big.color = pc
	_place_dot.color = pc
	var sc := 1.0 + _place_pop * 0.35
	_place_big.scale = Vector2(sc, sc)
	_place_big.visible = race.mode != "tt"
	_place_dot.visible = race.mode != "tt"
	if race.mode != "tt":
		_update_list()
	_update_center(dt)
	_flash = maxf(0.0, _flash - dt * 2.5)
	queue_redraw()


func _update_item(dt: float) -> void:
	var k := player
	var id := ""
	var count := 0
	var dim := false
	_item_bar.visible = false
	if k.roulette_t > 0.0:
		_roulette_t -= dt
		if _roulette_t <= 0.0 or _roulette_last == "":
			_roulette_t = 0.075 if k.roulette_t > 0.5 else 0.16
			var ids := SKDefs.item_ids()
			var nid: String = ids[_rng.randi() % ids.size()]
			if nid == _roulette_last:
				nid = ids[(ids.find(nid) + 1) % ids.size()]
			_roulette_last = nid
			if _roulette_t < 0.1:
				StonehubSound.play("sk_roulette", -12.0, 1.0 + _rng.randf() * 0.1)
		id = _roulette_last
	else:
		_roulette_last = ""
		if k.item != "":
			id = k.item
			count = k.item_count
		elif k.active_item != "":
			id = k.active_item
			count = k.active_uses if k.active_uses < 90 else 0
			var full := float(SKItems.TIMED.get(k.active_item, 10.0))
			_item_bar.visible = true
			_item_bar_fill.size.x = 108.0 * clampf(k.active_t / maxf(full, 0.1), 0.0, 1.0)
		elif k.holding and not k.held.is_empty():
			var o: SKItems.Obj = k.held[0]
			id = o.kind
			dim = true
	var tex := SKIcons.item(id) if id != "" else null
	_item_icon.texture = tex
	_item_icon.modulate = Color(1, 1, 1, 0.45 if dim else 1.0)
	_item_fallback.text = SKDefs.item_name(id) if tex == null else ""
	_item_pop = maxf(0.0, _item_pop - dt * 4.0)
	var s := 1.0 + _item_pop * 0.3
	_item_icon.scale = Vector2(s, s)
	_item_count.text = "×%d" % count if count > 1 else ""
	_name_t = maxf(0.0, _name_t - dt)
	_item_name.modulate.a = clampf(_name_t / 0.4, 0.0, 1.0)


## Neues Item im Fach: kurz größer, Name daneben.
func item_ready(id: String) -> void:
	_item_pop = 1.0
	_name_t = 2.6
	var n := SKDefs.item_name(id)
	if id == "muenze":
		n = "Münzen"
	_item_name.text = n


func _update_list() -> void:
	for i in race.order.size():
		var k := race.order[i]
		var row := _rows[k.id]
		var target := LIST_Y + i * ROW_H
		row.position.y = lerpf(row.position.y, target, 0.25)
		_row_place[k.id].text = str(i + 1)
		_row_place[k.id].add_theme_color_override("font_color", SKUi.place_color(i + 1))
		var tex := SKIcons.portrait(k.char_id)
		_row_icons[k.id].texture = tex
		var frame := row.get_node("Farbe") as ColorRect
		frame.color = SKDefs.char_def(k.char_id)["c1"]
		if k == player:
			_row_hl.position.y = row.position.y - 1.0


func _update_center(dt: float) -> void:
	var txt := ""
	var col := SKUi.TEXT
	if race.phase == SKRace.Phase.COUNTDOWN:
		var c := race.countdown
		if c <= 3.0:
			txt = str(int(ceilf(c)))
			col = [SKUi.RED, SKUi.GOLD, SKUi.GOLD][clampi(int(ceilf(c)) - 1, 0, 2)]
			var f := c - floorf(c)
			_center.scale = Vector2.ONE * (1.0 + f * 0.4)
		_go_t = 0.9
	elif _go_t > 0.0 and race.phase == SKRace.Phase.RACE and race.time < 1.2:
		_go_t -= dt
		txt = "LOS!"
		col = SKUi.GREEN
		_center.scale = Vector2.ONE * (1.0 + (0.9 - _go_t) * 0.5)
	else:
		_center.scale = Vector2.ONE
	# falsche Richtung
	if race.phase == SKRace.Phase.RACE and not player.finished and player.respawn_t <= 0.0:
		var m := race.track.main()
		var tan := m.tan_at(player.main_s)
		if player.fwd.dot(tan) < -0.35 and player.speed > 3.0:
			_wrong_t += dt
		else:
			_wrong_t = 0.0
	else:
		_wrong_t = 0.0
	if txt == "" and _wrong_t > 1.4:
		txt = "FALSCHE RICHTUNG" if fmod(t, 0.8) < 0.55 else ""
		col = SKUi.RED
		_center.scale = Vector2.ONE * 0.4
	_center.text = txt
	_center.color = col
	_banner_t = maxf(0.0, _banner_t - dt)
	_banner.visible = _banner_t > 0.0
	_banner.position.x = 640.0 + (1.0 - clampf((2.6 - _banner_t) * 4.0, 0.0, 1.0)) * 900.0
	_note_t = maxf(0.0, _note_t - dt)
	_note.modulate.a = clampf(_note_t / 0.4, 0.0, 1.0)
	# Warnung: Jagdkristall auf dem Weg zur Spitze, wenn der Spieler vorn liegt
	var warn := ""
	for o in race.objs:
		if o.alive and o.kind == "stachel" and o.owner != player and player.place <= 2:
			warn = "Jagdkristall kommt!"
	if race.quake_t > 0.0 and race.quake_owner != player and player.on_ground:
		warn = "Beben – abheben!"
	_warn.text = warn if fmod(t, 0.5) < 0.36 else ""


func banner(text: String, col := SKUi.GOLD) -> void:
	_banner.text = text
	_banner.color = col
	_banner_t = 2.6


func note(text: String, col := SKUi.TEXT) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", col)
	_note_t = 1.8


func flash() -> void:
	_flash = 1.0


func show_lap(n: int, time_s: float) -> void:
	lap_info = "Runde %d: %s" % [n, SKUi.fmt_time(time_s)]
	_lap_info_t = 3.0


func _draw() -> void:
	if player == null:
		return
	# Streckenkarte
	draw_rect(MAP_RECT.grow(6), Color(0.01, 0.03, 0.02, 0.35))
	draw_polyline(outline, Color(0.01, 0.03, 0.02, 0.85), 9.0, true)
	draw_polyline(outline, Color(0.92, 0.94, 1.0, 0.95), 5.0, true)
	var sp := map_point(race.track.main().pos_at(race.track.start_s))
	draw_circle(sp, 4.0, SKUi.GOLD)
	for k in race.karts:
		if k == player:
			continue
		var c: Color = SKDefs.char_def(k.char_id)["c1"]
		var mp := map_point(k.pos)
		draw_circle(mp, 6.5, Color(0.01, 0.03, 0.02, 0.9))
		draw_circle(mp, 5.0, c.lightened(0.15))
	for o in race.objs:
		if o.alive and (o.kind == "stachel" or o.kind == "lawine" or o.kind == "besen"):
			draw_circle(map_point(o.pos), 4.5, SKUi.BLUE if o.kind == "stachel" else SKUi.RED)
	var pp := map_point(player.pos)
	var dir := Vector2(player.fwd.x, player.fwd.z).normalized()
	var side := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([pp + dir * 12.0, pp - dir * 7.0 + side * 7.5, pp - dir * 7.0 - side * 7.5])
	draw_colored_polygon(tri, Color(0.01, 0.03, 0.02, 0.95))
	var tri2 := PackedVector2Array([pp + dir * 9.0, pp - dir * 5.0 + side * 5.5, pp - dir * 5.0 - side * 5.5])
	draw_colored_polygon(tri2, SKUi.GOLD)
	# Regen (Sturmstein)
	if race.rain_t > 0.0:
		var a := clampf(race.rain_t, 0.0, 1.0)
		draw_rect(Rect2(0, 0, 1280, 800), Color(0.3, 0.4, 0.6, 0.12 * a))
		for drop in _rain:
			var y := fposmod(drop.y + t * 900.0, 800.0)
			var x := fposmod(drop.x - t * 200.0, 1280.0)
			draw_line(Vector2(x, y), Vector2(x - 8, y + 30), Color(0.8, 0.88, 1.0, 0.35 * a), 2.0)
	# Tinte
	if player.ink_t > 0.0:
		var ia := clampf(player.ink_t / 1.2, 0.0, 1.0)
		for b in _ink_blobs:
			var wob := 1.0 + sin(t * 2.0 + b.x) * 0.04
			draw_circle(Vector2(b.x, b.y), b.z * wob, Color(0.1, 0.04, 0.14, 0.88 * ia))
			draw_circle(Vector2(b.x + b.z * 0.5, b.y + b.z * 0.6), b.z * 0.4, Color(0.1, 0.04, 0.14, 0.88 * ia))
	# Blitz
	if _flash > 0.0:
		draw_rect(Rect2(0, 0, 1280, 800), Color(1, 1, 0.92, _flash * 0.75))
	# Rückspiegel
	if player.in_back and race.phase == SKRace.Phase.RACE:
		draw_rect(Rect2(540, 744, 200, 34), Color(0.01, 0.03, 0.02, 0.6))
		draw_string(ThemeDB.fallback_font, Vector2(556, 768), "Blick zurück", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, SKUi.TEXT)
