class_name PEHud
extends Control
## Anzeige im Spiel, angelehnt an das Vorbild: Name, Punkte- und Levelbalken unten mittig,
## Werte unten links, Panzer-Upgrades oben links, Rangliste oben rechts, Minikarte unten rechts,
## Meldungen oben mittig. Alles in einem _draw (nur die Panzerbilder sind eigene Knoten).

const SCORE_FILL := Color8(108, 240, 162)
const LEVEL_FILL := Color8(255, 222, 67)
const BAR_BG := Color(0.24, 0.24, 0.24, 0.9)
const CARD_COLORS := [Color8(128, 255, 255), Color8(255, 128, 128), Color8(255, 233, 128), Color8(135, 255, 128),
	Color8(128, 172, 255), Color8(181, 128, 255)]
const MAP_SIZE := 160.0
const CARD := 96.0

var world: PEWorld
var player: PEObj
var stat_cursor := 0
var stat_show_t := 0.0
var card_sel := 0
var cards: Array = []            ## aktuelle Upgrade-Möglichkeiten
var messages: Array = []         ## [text, zeit, farbe]
var hint_t := 10.0
var font: Font
var _icons: Array[PETankIcon] = []
var _lb: Array[PEObj] = []
var _lb_t := 0.0
var _map_tex: ImageTexture
var _labels_cache := []


func setup(w: PEWorld) -> void:
	world = w
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font
	for ic in _icons:
		ic.queue_free()
	_icons.clear()
	for i in 6:
		var ic := PETankIcon.new()
		ic.setup("tank", Color8(20, 172, 224), Vector2(CARD - 10, CARD - 26))
		ic.visible = false
		add_child(ic)
		_icons.append(ic)
	messages.clear()
	hint_t = 10.0
	_lb_t = 0.0
	_build_map()


func _build_map() -> void:
	var n := 160
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.8, 0.8, 0.55))
	var sx := n / world.size.x
	for b in world.bases:
		var r: Rect2 = b["rect"]
		var c := world.team_color(int(b["team"]))
		c.a = 0.55
		img.fill_rect(Rect2i(int(r.position.x * sx), int(r.position.y * sx), maxi(1, int(r.size.x * sx)),
			maxi(1, int(r.size.y * sx))), c)
	if world.maze:
		var bs := world.maze.block * sx
		for y in PEMaze.N:
			for x in PEMaze.N:
				if world.maze.blocked[y * PEMaze.N + x] == 1:
					img.fill_rect(Rect2i(int(x * bs), int(y * bs), int(ceil(bs)), int(ceil(bs))), Color(0.45, 0.45, 0.47, 0.9))
	_map_tex = ImageTexture.create_from_image(img)


func notify(text: String, col := Color.WHITE, dur := 3.2) -> void:
	messages.append([text, dur, col])
	if messages.size() > 4:
		messages.pop_front()


func update_hud(dt: float) -> void:
	hint_t -= dt
	stat_show_t -= dt
	for m in messages:
		m[1] -= dt
	while not messages.is_empty() and float(messages[0][1]) <= 0.0:
		messages.pop_front()
	_lb_t -= dt
	if _lb_t <= 0.0:
		_lb_t = 0.5
		_lb = world.leaderboard(10)
	# Upgrade-Karten
	var opts: Array = []
	if player and player.alive and not player.upgrade_skip:
		opts = PETanks.upgrades(player.cls, player.level)
	if opts != cards:
		cards = opts
		card_sel = clampi(card_sel, 0, maxi(0, cards.size() - 1))
	for i in _icons.size():
		var ic := _icons[i]
		ic.visible = i < cards.size()
		if ic.visible:
			if ic.cls != str(cards[i]):
				ic.set_class(str(cards[i]), player.color)
			ic.position = _card_pos(i) + Vector2(5, 4)
	queue_redraw()


func _card_pos(i: int) -> Vector2:
	return Vector2(18 + (i % 2) * (CARD + 10), 18 + (i / 2) * (CARD + 10))


func stats_visible() -> bool:
	return player != null and player.alive and (player.points > 0 or stat_show_t > 0.0)


# --- Zeichnen ------------------------------------------------------------------------------

func _draw() -> void:
	if world == null:
		return
	var s := size
	if player and player.alive:
		_draw_bottom(s)
		if stats_visible():
			_draw_stats(s)
		if not cards.is_empty():
			_draw_cards()
	_draw_leaderboard(s)
	_draw_map(s)
	_draw_mode(s)
	_draw_messages(s)
	if hint_t > 0.0 and player and player.alive:
		var a := clampf(hint_t, 0.0, 1.0)
		var t := "L-Stick fahren · R-Stick zielen · RT feuern · Steuerkreuz Werte · Start Pause"
		if world.mode == PEWorld.Mode.SANDBOX:
			t = "Sandbox: Select = Level +1 · Start → Panzer wählen"
		_text(Vector2(s.x * 0.5, s.y - 128), t, 17, Color(1, 1, 1, a), true)


func _text(p: Vector2, t: String, fs: int, col := Color.WHITE, center := false, outline := 4) -> void:
	var at := p
	if center:
		at.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	at = at.round()
	if outline > 0:
		draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, Color(0.2, 0.2, 0.2, col.a))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


var _boxes := {}


## Stilbox je Farbe, Rundung und Rahmen nur einmal anlegen (nicht in jedem Bild).
func _box(bg: Color, radius: int, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var key := "%s|%d|%s|%d" % [bg.to_html(), radius, border.to_html(), bw]
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = bg
		sb.set_corner_radius_all(radius)
		if bw > 0:
			sb.border_color = border
			sb.set_border_width_all(bw)
		_boxes[key] = sb
	return sb


func _bar(r: Rect2, k: float, fill: Color) -> void:
	draw_style_box(_box(BAR_BG, int(r.size.y * 0.5)), r)
	if k > 0.0:
		var inner := Rect2(r.position + Vector2(2, 2), Vector2(maxf((r.size.x - 4) * clampf(k, 0, 1), r.size.y - 4), r.size.y - 4))
		draw_style_box(_box(fill, int(inner.size.y * 0.5)), inner)


func _draw_bottom(s: Vector2) -> void:
	var cx := s.x * 0.5
	_text(Vector2(cx, s.y - 82), player.name, 34, Color.WHITE, true, 7)
	var top_score := maxf(player.score, _lb[0].score if not _lb.is_empty() else 1.0)
	_bar(Rect2(cx - 170, s.y - 70, 340, 18), player.score / maxf(top_score, 1.0), SCORE_FILL)
	_text(Vector2(cx, s.y - 56), "Punkte: " + PEUi.fmt(int(player.score)), 14, Color.WHITE, true, 3)
	var lv := player.level
	var k := 1.0
	if lv < PETanks.MAX_LEVEL:
		var a := float(PETanks.score_for_level(lv))
		var b := float(PETanks.score_for_level(lv + 1))
		k = (player.score - a) / (b - a)
	_bar(Rect2(cx - 220, s.y - 46, 440, 24), k, LEVEL_FILL)
	_text(Vector2(cx, s.y - 28), "Level %d %s" % [lv, PETanks.display_name(player.cls)], 16, Color.WHITE, true, 3)
	var flags := []
	if player.auto_fire:
		flags.append("Auto-Feuer")
	if player.auto_spin:
		flags.append("Auto-Drehen")
	if not flags.is_empty():
		_text(Vector2(cx, s.y - 102), " · ".join(flags), 15, Color(1, 1, 1, 0.85), true, 3)


func _draw_stats(s: Vector2) -> void:
	var labels := PETanks.stat_labels(player.cls)
	var x := 14.0
	var row := 25.0
	var y0 := s.y - 16.0 - PETanks.STAT_COUNT * row
	if player.points > 0:
		_text(Vector2(x + 268, y0 - 4), "×%d" % player.points, 26, Color.WHITE, false, 5)
	for i in PETanks.STAT_COUNT:
		var mx := PETanks.stat_max(player.cls, i)
		var r := Rect2(x, y0 + i * row, 264, 21)
		var bg := BAR_BG if mx > 0 else Color(0.24, 0.24, 0.24, 0.45)
		draw_style_box(_box(bg, 10, Color.WHITE, 2 if i == stat_cursor else 0), r)
		if mx > 0:
			var seg := (r.size.x - 6) / mx
			var col: Color = PETanks.STAT_COLORS[i]
			for k in player.stats[i]:
				var sr := Rect2(r.position.x + 3 + k * seg, r.position.y + 3, seg - 2, r.size.y - 6)
				draw_rect(sr, col)
		var name: String = labels[i] if mx > 0 else "—"
		_text(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 15), name, 13, Color.WHITE, true, 3)
		_text(Vector2(r.end.x + 6, r.position.y + 16), "[%d]" % (i + 1), 13, Color(1, 1, 1, 0.7), false, 3)


func _draw_cards() -> void:
	for i in cards.size():
		var p := _card_pos(i)
		var c: Color = CARD_COLORS[i % CARD_COLORS.size()]
		var border := Color.WHITE if i == card_sel else c * Color(0.6, 0.6, 0.6)
		draw_style_box(_box(c, 6, border, 4 if i == card_sel else 3), Rect2(p, Vector2(CARD, CARD)))
		_text(p + Vector2(CARD * 0.5, CARD - 8), PETanks.display_name(str(cards[i])), 14, Color.WHITE, true, 3)
	var rows := (cards.size() + 1) / 2
	_text(Vector2(18, 18 + rows * (CARD + 10) + 14), "LB/RB wählen · Y entwickeln", 15, Color.WHITE, false, 3)


func _draw_leaderboard(s: Vector2) -> void:
	if _lb.is_empty():
		return
	var x := s.x - 250.0
	var y := 16.0
	_text(Vector2(x + 117, y + 22), "Rangliste", 22, Color.WHITE, true, 5)
	y += 34.0
	var top := maxf(_lb[0].score, 1.0)
	for i in _lb.size():
		var t := _lb[i]
		if not t.alive:
			continue
		var c := t.color
		if world.teams.is_empty() and t != player:
			c = PEWorld.ENEMY_RED
		_bar(Rect2(x, y, 234, 20), t.score / top, c)
		var label := "%s - %s" % [t.name, _short(t.score)]
		_text(Vector2(x + 117, y + 15), label, 13, Color.WHITE, true, 3)
		y += 23.0


static func _short(v: float) -> String:
	if v >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if v >= 1000.0:
		return ("%.1fk" % (v / 1000.0)).replace(".", ",")
	return str(int(v))


func _draw_map(s: Vector2) -> void:
	var r := Rect2(s.x - MAP_SIZE - 16, s.y - MAP_SIZE - 16, MAP_SIZE, MAP_SIZE)
	if _map_tex:
		draw_texture_rect(_map_tex, r, false)
	draw_rect(r.grow(1.5), Color(0.33, 0.33, 0.33, 0.9), false, 3.0)
	var k := MAP_SIZE / world.size.x
	for d in world.dominators:
		var c := world.team_color(d.team) if d.team != 0 else Color(0.5, 0.5, 0.5)
		draw_circle(r.position + d.pos * k, 4.5, c)
	for m in world.motherships:
		if m.alive:
			draw_circle(r.position + m.pos * k, 6.0, world.team_color(m.team))
	if world.boss and world.boss.alive:
		draw_circle(r.position + world.boss.pos * k, 3.5, Color(0.2, 0.2, 0.2))
	if player and player.alive:
		var p := r.position + player.pos * k
		var dir := player.aim
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([p + dir * 7, p - dir * 4 + side * 4.5, p - dir * 4 - side * 4.5]), Color(0.1, 0.1, 0.1))


func _draw_mode(s: Vector2) -> void:
	var cx := s.x * 0.5
	if world.mode == PEWorld.Mode.DOMINATION:
		var x := cx - 2 * 34 + 17
		for d in world.dominators:
			var c := world.team_color(d.team) if d.team != 0 else Color(0.6, 0.6, 0.6)
			draw_circle(Vector2(x, 26), 12, c)
			draw_arc(Vector2(x, 26), 12, 0, TAU, 24, c * Color(0.75, 0.75, 0.75), 3.0, true)
			x += 34
	elif world.mode == PEWorld.Mode.MOTHERSHIP:
		var x := cx - 210
		for m in world.motherships:
			var k := m.hp / m.max_hp if m.alive else 0.0
			_bar(Rect2(x, 16, 190, 20), k, world.team_color(m.team))
			_text(Vector2(x + 95, 31), "Mutterschiff " + str(PEWorld.TEAM_NAMES.get(m.team, "")), 13, Color.WHITE, true, 3)
			x += 230


func _draw_messages(s: Vector2) -> void:
	var y := 76.0 if world.mode in [PEWorld.Mode.DOMINATION, PEWorld.Mode.MOTHERSHIP] else 46.0
	for m in messages:
		var a := clampf(float(m[1]) / 0.5, 0.0, 1.0)
		var c: Color = m[2]
		c.a = a
		_text(Vector2(s.x * 0.5, y), str(m[0]), 22, c, true, 5)
		y += 30.0
