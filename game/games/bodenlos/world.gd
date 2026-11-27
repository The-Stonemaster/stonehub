class_name BodenlosWorld
extends Node2D
## Level-Darstellung und Kollisionsabfragen.
## Kacheln: "#" Erde und "B" Stein sind fest. Bäume: "T" Stamm (kletterbar, nicht fest),
## "C" Krone und "K" Krone mit Stamm darin (kletterbar). Die oberste Kronenreihe ist eine
## Einweg-Plattform: von oben fest, von unten springt oder klettert man hindurch.
## Kacheln werden abschnittsweise (16 Spalten) einmal in ein Bild gemalt → wenige Draw-Calls,
## Abschnitte außerhalb des Bildes werden von Godot automatisch übersprungen.

const T := BodenlosArt.TILE
const CHUNK := 16
const HOUSE_OFFSET := 4  ## Spalten zwischen Fahne und Haus

var level: Dictionary
var w := 0
var h := 0
var solid := PackedByteArray()
var coins := {}           ## Vector2i → true (noch nicht eingesammelt)
var coin_total := 0
var springs: Array[Vector2i] = []
var spring_timer := {}    ## Vector2i → Restzeit „gedrückt“
var flag_x := 0
var house_door_x := 0.0   ## Welt-x der Türmitte
var house_open := false

var _anim_time := 0.0
var _dynamic: Node2D
var _house: Sprite2D
var _flag: Sprite2D
var _bg_holder: Node2D
var _bg_layers: Array[Dictionary] = []
var _cloud_time := 0.0


func setup(lvl: Dictionary) -> void:
	BodenlosArt.ensure()
	level = lvl
	w = lvl["width"]
	h = lvl["height"]
	flag_x = lvl["flag_x"]
	solid.resize(w * h)
	var rows: PackedStringArray = lvl["rows"]
	for y in h:
		for x in w:
			var ch := rows[y][x]
			solid[y * w + x] = 1 if (ch == "#" or ch == "B") else 0
			if ch == "o":
				coins[Vector2i(x, y)] = true
			elif ch == "^":
				springs.append(Vector2i(x, y))
	coin_total = coins.size()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_background()
	_build_house_and_flag()
	_build_chunks()
	_dynamic = Node2D.new()
	_dynamic.draw.connect(_draw_dynamic)
	add_child(_dynamic)


func pixel_width() -> float:
	return w * T


func pixel_height() -> float:
	return h * T


## Fest? Links vom Level ist eine Wand, oben und unten ist offen (unten = Abgrund).
func is_solid(cx: int, cy: int) -> bool:
	if cx < 0:
		return true
	if cx >= w or cy < 0 or cy >= h:
		return false
	return solid[cy * w + cx] == 1


func is_climbable(cx: int, cy: int) -> bool:
	var ch := tile_char(cx, cy)
	return ch == "T" or ch == "K"


func is_crown(cx: int, cy: int) -> bool:
	var ch := tile_char(cx, cy)
	return ch == "C" or ch == "K"


## Oberste Kronenreihe = begehbare Fläche.
func is_oneway_top(cx: int, cy: int) -> bool:
	return is_crown(cx, cy) and not is_crown(cx, cy - 1)


## Kletterbare Kachel an (x, y) – mit etwas Spielraum links/rechts. Sonst Vector2i(-1, -1).
func climbable_cell_near(x: float, y: float) -> Vector2i:
	var cy := floori(y / T)
	for dx: float in [0.0, -4.0, 4.0]:
		var cx := floori((x + dx) / T)
		if is_climbable(cx, cy):
			return Vector2i(cx, cy)
	return Vector2i(-1, -1)


## Landung auf einer Krone: Füße gehen von prev_feet nach feet durch deren Oberkante.
## Gibt die Höhe der Oberkante zurück oder -1.
func oneway_landing(x0: float, x1: float, prev_feet: float, feet: float) -> float:
	var best := -1.0
	for cx in range(floori(x0 / T), floori((x1 - 0.001) / T) + 1):
		for cy in range(floori(prev_feet / T), floori(feet / T) + 1):
			var top := float(cy * T)
			if is_oneway_top(cx, cy) and prev_feet <= top + 0.01 and feet >= top:
				if best < 0.0 or top < best:
					best = top
	return best


func tile_char(cx: int, cy: int) -> String:
	if cx < 0 or cx >= w or cy < 0 or cy >= h:
		return "."
	return level["rows"][cy][cx]


## Prüft ein Rechteck auf feste Kacheln.
func rect_hits_solid(r: Rect2) -> bool:
	var x0 := floori(r.position.x / T)
	var x1 := floori((r.end.x - 0.001) / T)
	var y0 := floori(r.position.y / T)
	var y1 := floori((r.end.y - 0.001) / T)
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			if is_solid(cx, cy):
				return true
	return false


## Münzen im Rechteck einsammeln; gibt die Anzahl zurück.
func collect_coins(r: Rect2) -> int:
	var got := 0
	var x0 := floori(r.position.x / T)
	var x1 := floori(r.end.x / T)
	var y0 := floori(r.position.y / T)
	var y1 := floori(r.end.y / T)
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var c := Vector2i(cx, cy)
			if coins.has(c) and r.intersects(Rect2(cx * T + 3, cy * T + 2, T - 6, T - 4)):
				coins.erase(c)
				got += 1
	return got


## Federn: gibt die getroffene Feder zurück (oder Vector2i(-1, -1)).
## Ausgelöst, wenn die Füße von oben auf die Feder treffen oder man im Lauf auf sie tritt.
func spring_hit(feet_x: float, prev_feet_y: float, feet_y: float, half_w: float) -> Vector2i:
	for s in springs:
		var top := s.y * T + 7.0
		var left := s.x * T + 1.0
		var right := s.x * T + T - 1.0
		if feet_x + half_w > left and feet_x - half_w < right and prev_feet_y <= top + 10.0 and feet_y >= top:
			return s
	return Vector2i(-1, -1)


func press_spring(s: Vector2i) -> void:
	spring_timer[s] = 0.18


func spring_top(s: Vector2i) -> float:
	return s.y * T + 7.0


func goal_x() -> float:
	return flag_x * T + 4.0


func advance(delta: float) -> void:
	_anim_time += delta
	for s in spring_timer.keys():
		spring_timer[s] -= delta
		if spring_timer[s] <= 0.0:
			spring_timer.erase(s)
	_flag.texture = BodenlosArt.flag_frames[int(_anim_time * 4.0) % 2]
	_house.texture = BodenlosArt.house_open if house_open else BodenlosArt.house_closed
	_dynamic.queue_redraw()


# --- Aufbau -------------------------------------------------------------------

func _build_background() -> void:
	# Hintergrund bildschirmfest hinter allem: Himmel, Wolken, zwei Hügelketten.
	# Eigene Parallaxe statt Parallax2D: die Ebenen verschieben sich waagerecht langsamer als die Welt
	# und hängen senkrecht an der Welt (Unterkante = Levelunterkante, keine Kanten sichtbar).
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	_bg_holder = Node2D.new()
	_bg_holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # wird pro Bild gesetzt
	var sky := TextureRect.new()
	sky.texture = BodenlosArt.sky
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(sky)
	_bg_holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(_bg_holder)
	var bottom := pixel_height()
	_add_bg_layer(BodenlosArt.clouds, 0.08, 4.0, 4.0)
	_add_bg_layer(BodenlosArt.hills_far, 0.2, bottom - BodenlosArt.hills_far.get_height(), 0.0)
	_add_bg_layer(BodenlosArt.hills_near, 0.45, bottom - BodenlosArt.hills_near.get_height(), 0.0)


func _add_bg_layer(t: Texture2D, factor: float, world_y: float, drift: float) -> void:
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_bg_holder.add_child(s)
	_bg_layers.append({"sprite": s, "factor": factor, "y": world_y, "drift": drift})


## Läuft pro Bild (nicht im Physiktakt), damit der Hintergrund exakt zur gezeichneten Kamera passt.
func _process(delta: float) -> void:
	_cloud_time += delta
	var xf := get_viewport().get_canvas_transform()
	var zoom := xf.get_scale().x
	var top_left := -xf.origin / zoom
	var view_w := get_viewport().get_visible_rect().size.x / zoom
	_bg_holder.scale = Vector2(zoom, zoom)
	for l: Dictionary in _bg_layers:
		var s: Sprite2D = l["sprite"]
		var w_tex := float(s.texture.get_width())
		var scroll := fposmod(top_left.x * l["factor"] + _cloud_time * l["drift"], w_tex)
		s.region_rect = Rect2(scroll, 0, view_w + 2.0, s.texture.get_height())
		s.position = Vector2(0, l["y"] - top_left.y)


func _build_house_and_flag() -> void:
	var ground_y := _ground_top_at(flag_x) * T
	_flag = Sprite2D.new()
	_flag.texture = BodenlosArt.flag_frames[0]
	_flag.centered = false
	_flag.position = Vector2(flag_x * T + 4, ground_y - 64)
	add_child(_flag)

	var hx := flag_x + HOUSE_OFFSET
	var house_ground := _ground_top_at(hx + 2) * T
	_house = Sprite2D.new()
	_house.texture = BodenlosArt.house_closed
	_house.centered = false
	_house.position = Vector2(hx * T, house_ground - 72)
	add_child(_house)
	house_door_x = hx * T + 32.0


func _ground_top_at(cx: int) -> int:
	for y in h:
		if is_solid(cx, y):
			return y
	return h


func _build_chunks() -> void:
	var rows: PackedStringArray = level["rows"]
	for c0 in range(0, w, CHUNK):
		var cw := mini(CHUNK, w - c0)
		var img := BodenlosArt.blank(cw * T, h * T)
		var any := false
		for y in h:
			for x in range(c0, c0 + cw):
				var ch := rows[y][x]
				if ch == "." or ch == "o" or ch == "^":
					continue
				any = true
				var n := [_same(x, y - 1, ch), _same(x + 1, y, ch), _same(x, y + 1, ch), _same(x - 1, y, ch)]
				BodenlosArt.paint_tile(img, ch, (x - c0) * T, y * T, n, x * 31 + y * 17)
		if not any:
			continue
		var s := Sprite2D.new()
		s.texture = BodenlosArt.tex(img)
		s.centered = false
		s.position = Vector2(c0 * T, 0)
		add_child(s)


## Gleicher Kacheltyp (für Kanten); Erde zählt unten am Rand als durchgehend.
func _same(cx: int, cy: int, ch: String) -> bool:
	if cy >= h and (ch == "#" or ch == "T"):
		return true
	var other := tile_char(cx, cy)
	if ch == "C" or ch == "K":
		return other == "C" or other == "K"
	if ch == "T":
		return other == "T" or other == "K"
	if ch == "#":
		return other == "#" or (other == "B" and cy > 0)
	return other == ch


# --- Bewegte Objekte (Münzen, Federn) – nur sichtbare werden gezeichnet ---------

func _draw_dynamic() -> void:
	var view := _visible_rect()
	var frame := int(_anim_time * 8.0)
	for c: Vector2i in coins:
		var p := Vector2(c.x * T, c.y * T)
		if not view.has_point(p + Vector2(8, 8)):
			continue
		var f := (frame + c.x) % 4
		var bob := 1.0 if ((frame / 4 + c.x) % 2 == 0) else 0.0
		var t: Texture2D = BodenlosArt.coin_frames[f]
		if f == 3:
			_dynamic.draw_texture_rect(t, Rect2(p + Vector2(0, bob), Vector2(-T, T)), false)  # gespiegelt, gleiche Fläche
		else:
			_dynamic.draw_texture(t, p + Vector2(0, bob))
	for s in springs:
		var p := Vector2(s.x * T, s.y * T)
		if view.has_point(p + Vector2(8, 8)):
			_dynamic.draw_texture(BodenlosArt.spring_frames[1 if spring_timer.has(s) else 0], p)


func _visible_rect() -> Rect2:
	var xf := get_viewport().get_canvas_transform().affine_inverse()
	var r := xf * Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	return r.grow(32.0)
