class_name PSWorldView
extends Node2D
## Zeichnet die Oberwelt ins 320 × 200-Bild: Wasser/Lava (animiert), den gebackenen Boden, danach Zeile für Zeile
## Dinge mit Höhe, veränderliche Felder und Figuren; hohes Gras liegt über den Füßen. Die Tageszeit färbt das
## Bild über modulate (Lichter und Dunkelheit zeichnen PSLightView und PSDarkView darüber).

const SW := 320.0
const SH := 200.0

var world: PSWorld
var cam := Vector2.ZERO
var anim_t := 0.0
var anim_rows: Array = []
var _map_ver := -1
var shake := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	PSArtTiles.ensure()
	PSArtChars.ensure()


func _process(delta: float) -> void:
	anim_t += delta
	shake = maxf(0.0, shake - delta)
	queue_redraw()


func _prepare() -> void:
	_map_ver = world.map_changed
	var m := world.map
	anim_rows.clear()
	anim_rows.resize(m.h + 2)
	for i in anim_rows.size():
		anim_rows[i] = []
	for c: Array in m.anim_cells:
		var j := clampi(int(c[1]), 0, anim_rows.size() - 1)
		(anim_rows[j] as Array).append(c)


func compute_camera() -> Vector2:
	var m := world.map
	var p := world.player_pixel() + Vector2(8, 8) - Vector2(SW / 2.0, SH / 2.0)
	var mw := m.w * 16.0
	var mh := m.h * 16.0
	var c := Vector2.ZERO
	c.x = (mw - SW) / 2.0 if mw <= SW else clampf(p.x, 0.0, mw - SW)
	c.y = (mh - SH) / 2.0 if mh <= SH else clampf(p.y, 0.0, mh - SH)
	if shake > 0.0:
		c += Vector2(sin(anim_t * 70.0), cos(anim_t * 53.0)) * 2.0
	return c.round()


func _draw() -> void:
	if world == null or world.map == null:
		return
	if _map_ver != world.map_changed:
		_prepare()
	var m := world.map
	cam = compute_camera()
	draw_rect(Rect2(0, 0, SW, SH), Color8(12, 10, 14))
	draw_set_transform(-cam)
	var tiles := PSArtTiles.atlas
	var x0 := maxi(0, int(floor(cam.x / 16.0)) - 1)
	var x1 := mini(m.w, int(ceil((cam.x + SW) / 16.0)) + 1)
	var y0 := maxi(0, int(floor(cam.y / 16.0)) - 1)
	var y1 := mini(m.h, int(ceil((cam.y + SH) / 16.0)) + 3)
	# Wasser und Lava (animiert, unter dem Boden)
	var frame := int(anim_t * 3.0) % 4
	for j in range(y0, mini(y1 + 1, anim_rows.size())):
		for c: Array in anim_rows[j]:
			var i := int(c[0])
			if i < x0 - 1 or i > x1 + 1:
				continue
			var rg := PSArtTiles.r("m:%s:15:%d" % [c[2], frame])
			draw_texture_rect_region(tiles, Rect2(i * 16 - 8, j * 16 - 8, 16, 16), rg)
	# Gebackener Boden
	var vis := Rect2(cam, Vector2(SW, SH)).intersection(Rect2(Vector2.ZERO, Vector2(m.w * 16, m.h * 16)))
	if vis.size.x > 0 and vis.size.y > 0:
		draw_texture_rect_region(m.ground_tex, vis, vis)
	# Figuren nach Zeilen sammeln
	var chars := {}
	for n in world.npcs:
		if not n["visible"]:
			continue
		var pp := world.npc_pixel(n)
		var row := int(floor((pp.y + 15.0) / 16.0))
		if not chars.has(row):
			chars[row] = []
		(chars[row] as Array).append([pp, n])
	var ppx := world.player_pixel()
	var prow := int(floor((ppx.y + 15.0) / 16.0))
	if not chars.has(prow):
		chars[prow] = []
	(chars[prow] as Array).append([ppx, null])
	# Zeilen
	for y in range(y0, y1):
		for it: Array in m.tall_items[y]:
			var rg2: Rect2 = it[0]
			var pos2: Vector2 = it[1]
			if pos2.x + rg2.size.x < cam.x - 16 or pos2.x > cam.x + SW + 16:
				continue
			draw_texture_rect_region(tiles, Rect2(pos2, rg2.size), rg2)
		_draw_dynamic_row(y, x0, x1)
		if chars.has(y):
			var list: Array = chars[y]
			list.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).y < (b[0] as Vector2).y)
			for e: Array in list:
				_draw_char(e[0], e[1])
	draw_set_transform(Vector2.ZERO)


func _draw_dynamic_row(y: int, x0: int, x1: int) -> void:
	var m := world.map
	var tiles := PSArtTiles.atlas
	for x in range(x0, x1):
		var c := m.ch(x, y)
		match c:
			"X":
				draw_texture_rect_region(tiles, Rect2(x * 16, y * 16, 16, 16), PSArtTiles.r("rock:riss"))
			"O":
				draw_texture_rect_region(tiles, Rect2(x * 16, y * 16, 16, 16), PSArtTiles.r("rock:schiebe"))
			"D":
				draw_texture_rect_region(tiles, Rect2(x * 16, y * 16, 16, 16), PSArtTiles.r("erde"))
	for o in m.objects:
		if int(o["y"]) != y:
			continue
		var ox := int(o["x"])
		if ox < x0 or ox >= x1:
			continue
		if o.has("show") and not world.game.check(String(o["show"]), m.outdoors):
			continue
		var p := Vector2(ox * 16, y * 16)
		if o.has("mon"):
			var mt := PSArtMons.sprite(String(o["mon"]))
			var bobm := roundf(sin(anim_t * 2.0) * 2.0)
			draw_texture(mt, p + Vector2(-24, -46 + bobm))
		elif o.has("item"):
			if not world.game.flag(world.item_flag(o)) and not o.get("hidden", false):
				draw_texture_rect_region(tiles, Rect2(p, Vector2(16, 16)), PSArtTiles.r("beutel"))
		elif o.has("sign"):
			draw_texture_rect_region(tiles, Rect2(p, Vector2(16, 16)), PSArtTiles.r("schild"))
		elif o.has("glyph"):
			var on := world.game.flag(String(o.get("on_flag", "")))
			draw_texture_rect_region(tiles, Rect2(p, Vector2(16, 16)), PSArtTiles.r("glyphe:%d" % (1 if on else 0)))
		elif o.has("kschalter"):
			var col := 0 if world.barrier_red else 1
			draw_texture_rect_region(tiles, Rect2(p + Vector2(0, -4), Vector2(16, 20)), PSArtTiles.r("kschalter:%d" % col))
		elif o.has("sperre"):
			var red := String(o["sperre"]) == "rot"
			var up := world.barrier_up(o)
			var rg := PSArtTiles.r("sperre:%d:%d" % [0 if red else 1, 1 if up else 0])
			draw_texture_rect_region(tiles, Rect2(p + Vector2(0, 16 - rg.size.y), rg.size), rg)
		elif o.has("anim"):
			var frames: Array = o["anim"]
			var fr := String(frames[int(anim_t * 2.0) % frames.size()])
			var rg3 := PSArtTiles.r(fr)
			draw_texture_rect_region(tiles, Rect2(p + Vector2(int(o.get("dx", 0)), 16 - rg3.size.y + int(o.get("dy", 0))), rg3.size), rg3)
		elif o.has("altar"):
			draw_texture_rect_region(tiles, Rect2(p + Vector2(0, -4), Vector2(16, 20)), PSArtTiles.r("altar"))
			if not world.game.flag(String(o.get("taken", ""))):
				var bob := sin(anim_t * 3.0) * 1.5
				draw_texture_rect_region(tiles, Rect2(p + Vector2(0, -10 + bob), Vector2(16, 16)), PSArtTiles.r("tafelstueck"))
		if o.has("dug_hole") and world.game.cell_cleared(m.id, ox, y):
			draw_texture_rect_region(tiles, Rect2(p, Vector2(16, 16)), PSArtTiles.r("loch"))


func _draw_char(p: Vector2, n) -> void:
	var w := world
	var id := ""
	var d := "s"
	var frame := 0
	var hop := 0.0
	var swim := false
	if n == null:
		id = w.game.sprite_id()
		d = w.dir
		if w.moving and (w.mkind == "walk" or w.mkind == "run" or w.mkind == "climb"):
			if w.mt > 0.2 and w.mt < 0.8:
				frame = 1 + w.step_parity
		hop = w.hop()
		swim = w.swimming
	else:
		id = String((n["obj"] as Dictionary)["npc"])
		d = String(n["dir"])
		if n["moving"] and float(n["t"]) > 0.2 and float(n["t"]) < 0.8:
			frame = 1 + (int(n["x"]) + int(n["y"])) % 2
	var rg := PSArtChars.region(id, d, frame)
	var tex := PSArtChars.atlas
	var pos := p + Vector2(0, -8 - hop)
	if hop > 0.0:
		draw_circle(p + Vector2(8, 14), 5.0 - hop * 0.2, Color(0, 0, 0, 0.25))
	if swim:
		var bob := roundf(sin(anim_t * 4.0))
		var part := Rect2(rg.position, Vector2(16, 15))
		draw_texture_rect_region(tex, Rect2(pos + Vector2(0, 5 + bob), Vector2(16, 15)), part)
		draw_rect(Rect2(p + Vector2(1, 13 + bob), Vector2(14, 2)), Color(0.85, 0.95, 1.0, 0.8))
		draw_rect(Rect2(p + Vector2(3, 15 + bob), Vector2(10, 1)), Color(0.85, 0.95, 1.0, 0.5))
		return
	draw_texture_rect_region(tex, Rect2(pos, Vector2(16, 24)), rg)
	# Hohes Gras über den Füßen
	var cell := Vector2i(int(round(p.x / 16.0)), int(round(p.y / 16.0)))
	if w.map.is_tall_grass(cell.x, cell.y) and hop <= 0.0:
		var g := w.map.tileset if w.map.tileset in ["wiese", "moor", "wald", "berg"] else "wiese"
		var gr := PSArtTiles.r("tall:%s:%d" % [g, int(anim_t * 2.0) % 2])
		draw_texture_rect_region(PSArtTiles.atlas, Rect2(Vector2(cell.x * 16, cell.y * 16 + 9), Vector2(16, 7)), Rect2(gr.position + Vector2(0, 9), Vector2(16, 7)))
	if n != null and float(n["emote"]) > 0.0:
		var bp := p + Vector2(4, -20)
		draw_rect(Rect2(bp, Vector2(9, 11)), Color8(250, 250, 250))
		draw_rect(Rect2(bp, Vector2(9, 11)), Color8(60, 50, 60), false, 1.0)
		draw_rect(Rect2(bp + Vector2(4, 2), Vector2(1, 5)), Color8(220, 50, 50))
		draw_rect(Rect2(bp + Vector2(4, 8), Vector2(1, 1)), Color8(220, 50, 50))


## Farbe der Tageszeit (nur draußen)
static func tint_for(minute: int, outdoors: bool) -> Color:
	if not outdoors:
		return Color(1, 1, 1)
	var h := minute / 60.0
	var day := Color(1, 1, 1)
	var dawn := Color(1.0, 0.84, 0.76)
	var dusk := Color(0.98, 0.74, 0.66)
	var night := Color(0.40, 0.45, 0.72)
	if h < 4.5:
		return night
	if h < 5.5:
		return night.lerp(dawn, h - 4.5)
	if h < 7.0:
		return dawn.lerp(day, (h - 5.5) / 1.5)
	if h < 18.0:
		return day
	if h < 19.5:
		return day.lerp(dusk, (h - 18.0) / 1.5)
	if h < 21.0:
		return dusk.lerp(night, (h - 19.5) / 1.5)
	return night


## Stärke der Lichter (0 bei Tag, 1 nachts)
static func light_for(minute: int, outdoors: bool) -> float:
	if not outdoors:
		return 0.0
	var h := minute / 60.0
	if h >= 21.0 or h < 4.5:
		return 1.0
	if h >= 19.0:
		return (h - 19.0) / 2.0
	if h < 6.5:
		return 1.0 - (h - 4.5) / 2.0
	return 0.0
