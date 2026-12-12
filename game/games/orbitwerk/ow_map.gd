class_name OWMap
extends Control
## Sonnensystem-Karte im Stil leuchtender Vektorlinien (alte Vektor-Automaten): schwarzer Raum, Sterne,
## Bahnen, Himmelskörper als Drahtgitter, Bauplätze als Sechsecke mit Vektor-Symbolen, Flüge, Transportrouten
## und die wachsende Dyson-Sphäre. Nur normales Canvas-Zeichnen (auf dem Deck bestätigt): Glühen entsteht aus
## einer breiten, schwachen Linie unter einer dünnen, hellen.
##
## Zwei Ansichten: „body“ (Kamera auf dem gewählten Körper, Bauplätze im Kreis) und „system“ (ganzes System).
## Die Karte bewegt sich mit eigener Bildzeit (unabhängig vom Spieltakt), daher ohne Physik-Interpolation.

const VIEW_CENTER := Vector2(450, 418)
const SYSTEM_ZOOM := 0.56
const SLOT_RING := 150.0
const SLOT_R := 30.0
const STAR_COUNT := 380
const BELT_COUNT := 240
const DYSON_RINGS := 6

var game: OWGame
var selected := "erde"
var slot := 0
var view := "body"                 ## "body" oder "system"
var show_slots := true
var demo := false                  ## Titelbild: langsamer Kameraflug, keine Bauplätze
var center := VIEW_CENTER          ## Bildschirmlage des Blickpunkts

var t_vis := 0.0
var cam := Vector2.ZERO
var zoom := 3.0
var _stars: ImageTexture
var _belt: Array = []              ## [Radius, Winkel, Winkelgeschw.]
var _rocks := {}                   ## Asteroid → Umriss (Einheitskreis, gezackt)
var _shots: Array[Dictionary] = [] ## Segmente auf dem Weg zur Sphäre
var _circle64 := PackedVector2Array()
var _circle24 := PackedVector2Array()
var _font: Font
var _cam_init := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_font = ThemeDB.fallback_font
	for i in 65:
		var a := TAU * float(i) / 64.0
		_circle64.append(Vector2(cos(a), sin(a)))
	for i in 25:
		var a := TAU * float(i) / 24.0
		_circle24.append(Vector2(cos(a), sin(a)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7071
	for i in BELT_COUNT:
		var r := rng.randf_range(530.0, 700.0)
		_belt.append([r, rng.randf() * TAU, 0.05 * pow(600.0 / r, 1.5) * rng.randf_range(0.9, 1.1)])
	for k in OWDefs.ASTEROIDS:
		var pts := PackedVector2Array()
		var n := 13
		for i in n + 1:
			var a := TAU * float(i % n) / float(n)
			var rr := rng.randf_range(0.72, 1.08) if i < n else 0.0
			pts.append(Vector2(cos(a), sin(a)) * rr)
		pts[n] = pts[0]
		_rocks[k] = pts
	_stars = _make_stars(rng)


func _make_stars(rng: RandomNumberGenerator) -> ImageTexture:
	var img := Image.create(1280, 800, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in STAR_COUNT:
		var p := Vector2i(rng.randi_range(0, 1279), rng.randi_range(0, 799))
		var b := rng.randf_range(0.15, 0.75) * rng.randf_range(0.5, 1.0)
		var tint := [Color(1, 1, 1), Color(0.75, 0.85, 1.0), Color(1.0, 0.9, 0.75), Color(0.8, 1.0, 0.9)][rng.randi_range(0, 3)] as Color
		img.set_pixelv(p, Color(tint, b))
		if b > 0.55 and p.x < 1279 and p.y < 799:
			img.set_pixel(p.x + 1, p.y, Color(tint, b * 0.4))
			img.set_pixel(p.x, p.y + 1, Color(tint, b * 0.4))
	return ImageTexture.create_from_image(img)


# --- Lage der Körper ---------------------------------------------------------------------------

func body_pos(key: String, t := -1.0) -> Vector2:
	if t < 0.0:
		t = t_vis
	var d := OWDefs.body(key)
	if d.is_empty() or str(d["um"]) == "":
		return Vector2.ZERO
	var a := float(d["phase"]) + TAU * t / float(d["period"])
	return body_pos(str(d["um"]), t) + Vector2(cos(a), sin(a)) * float(d["r"])


func to_screen(w: Vector2) -> Vector2:
	return center + (w - cam) * zoom


func body_px(key: String) -> float:
	var s := float(OWDefs.body(key)["size"])
	return maxf(s * zoom, 3.0)


func target_zoom(key: String) -> float:
	if view == "system" or demo:
		return SYSTEM_ZOOM
	var d := OWDefs.body(key)
	var want := 64.0
	match str(d["art"]):
		"planet":
			want = 66.0
		"stern":
			want = 92.0
		"mond":
			want = 50.0
		_:
			want = 44.0
	return want / float(d["size"])


## Bildschirmlage eines Bauplatzes um den gewählten Körper
func slot_pos(i: int) -> Vector2:
	var n := int(OWDefs.body(selected)["slots"])
	var a := -PI * 0.5 + TAU * float(i) / float(maxi(n, 1))
	return to_screen(body_pos(selected)) + Vector2(cos(a), sin(a)) * SLOT_RING


func slot_count() -> int:
	return int(OWDefs.body(selected)["slots"])


## Nächster Platz in Richtung dir (räumlich); -1 = keiner
func slot_in_dir(from: int, dir: Vector2) -> int:
	var n := slot_count()
	if n <= 1:
		return -1
	var p0 := slot_pos(from)
	var best := -1
	var best_s := INF
	for i in n:
		if i == from:
			continue
		var v := slot_pos(i) - p0
		var cosang := v.normalized().dot(dir.normalized())
		if cosang < 0.35:
			continue
		var s := v.length() * (2.0 - cosang)
		if s < best_s:
			best_s = s
			best = i
	return best


func slot_at(p: Vector2) -> int:
	if view != "body" or not show_slots or game == null or not game.usable(selected):
		return -1
	for i in slot_count():
		if slot_pos(i).distance_to(p) <= SLOT_R + 6.0:
			return i
	return -1


func body_at(p: Vector2) -> String:
	var best := ""
	var best_d := 40.0
	for bd in OWDefs.BODIES:
		var k := str(bd["key"])
		var d := to_screen(body_pos(k)).distance_to(p) - body_px(k)
		if d < best_d:
			best_d = d
			best = k
	return best


func spawn_shots(n: int) -> void:
	var from := body_pos("helios")
	for i in mini(n, 6):
		if _shots.size() >= 40:
			_shots.pop_front()
		var ring := randi() % DYSON_RINGS
		_shots.append({"from": from, "ring": ring, "a": randf() * TAU, "t": 0.0})


# --- je Bild --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t_vis += delta * (0.35 if demo else 1.0)
	var focus := Vector2.ZERO if (view == "system" or demo) else body_pos(selected)
	if demo:
		focus = Vector2(sin(t_vis * 0.05) * 60.0, cos(t_vis * 0.04) * 30.0)
	var tz := target_zoom(selected)
	if not _cam_init:
		cam = focus
		zoom = tz
		_cam_init = true
	var k := 1.0 - exp(-delta * 5.0)
	cam = cam.lerp(focus, k)
	zoom = exp(lerpf(log(zoom), log(tz), k))
	var i := 0
	while i < _shots.size():
		_shots[i]["t"] = float(_shots[i]["t"]) + delta / 1.4
		if float(_shots[i]["t"]) >= 1.0:
			_shots.remove_at(i)
		else:
			i += 1
	queue_redraw()


func snap_camera() -> void:
	_cam_init = false


# --- Zeichnen --------------------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color8(2, 4, 10))
	draw_texture(_stars, Vector2.ZERO)
	if game == null:
		return
	_draw_grid()
	_draw_orbits()
	_draw_belt()
	_draw_routes()
	_draw_sun()
	for bd in OWDefs.BODIES:
		var k := str(bd["key"])
		if k != "sonne":
			_draw_body(k)
	_draw_flights()
	_draw_shots()
	if view == "system" or demo:
		_draw_labels()
	if not demo:
		_draw_selection()
	if view == "body" and show_slots and not demo and slot_count() > 0:
		_draw_slots()


## Glühende Linie: breit und schwach darunter, dünn und hell darüber
func gline(pts: PackedVector2Array, col: Color, w := 1.6, glow := 0.16) -> void:
	if pts.size() < 2:
		return
	if glow > 0.0:
		draw_polyline(pts, Color(col, col.a * glow), w + 5.0, true)
	draw_polyline(pts, col, w, true)


func circle_pts(c: Vector2, r: float, fine := true) -> PackedVector2Array:
	var src := _circle64 if fine or r > 40.0 else _circle24
	var out := PackedVector2Array()
	out.resize(src.size())
	for i in src.size():
		out[i] = c + src[i] * r
	return out


func ellipse_pts(c: Vector2, a: float, b: float, rot: float, from := 0.0, to := TAU, n := 48) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cr := cos(rot)
	var sr := sin(rot)
	for i in n + 1:
		var t := lerpf(from, to, float(i) / float(n))
		var x := cos(t) * a
		var y := sin(t) * b
		out.append(c + Vector2(x * cr - y * sr, x * sr + y * cr))
	return out


func dashed_circle(c: Vector2, r: float, col: Color, dashes := 24, w := 1.2) -> void:
	for i in dashes:
		var a0 := TAU * float(i) / float(dashes)
		draw_arc(c, r, a0, a0 + TAU / float(dashes) * 0.5, 4, col, w, true)


func _draw_grid() -> void:
	var c := to_screen(Vector2.ZERO)
	var col := Color(0.35, 0.9, 1.0, 0.05)
	for r in [200.0, 400.0, 600.0, 800.0]:
		var rp: float = r * zoom
		if rp > 2400.0:
			continue
		draw_arc(c, rp, 0.0, TAU, 96, col, 1.0, true)
	for i in 12:
		var a := TAU * float(i) / 12.0
		draw_line(c + Vector2(cos(a), sin(a)) * 40.0 * zoom, c + Vector2(cos(a), sin(a)) * 800.0 * zoom, col, 1.0, true)


func _draw_orbits() -> void:
	for bd in OWDefs.BODIES:
		var k := str(bd["key"])
		if str(bd["um"]) == "":
			continue
		var c := to_screen(body_pos(str(bd["um"])))
		var r := float(bd["r"]) * zoom
		if r > 3000.0:
			continue
		var col := Color(bd["col"], 0.22 if game.opened.get(k, false) else 0.1)
		if k in OWDefs.ASTEROIDS:
			col.a *= 0.6
		draw_arc(c, r, 0.0, TAU, 128 if r > 200.0 else 64, col, 1.0, true)


func _draw_belt() -> void:
	var c := to_screen(Vector2.ZERO)
	var pts := PackedVector2Array()
	for b in _belt:
		var a := float(b[1]) + t_vis * float(b[2]) * 0.05
		var p := c + Vector2(cos(a), sin(a)) * float(b[0]) * zoom
		if p.x < -20.0 or p.y < -20.0 or p.x > 1300.0 or p.y > 820.0:
			continue
		var tang := Vector2(-sin(a), cos(a)) * maxf(1.2, zoom * 1.1)
		pts.append(p - tang)
		pts.append(p + tang)
	if pts.size() >= 2:
		draw_multiline(pts, Color(1.0, 0.75, 0.4, 0.45), 1.4)


func _draw_sun() -> void:
	var c := to_screen(Vector2.ZERO)
	var r := body_px("sonne")
	var col: Color = OWDefs.body("sonne")["col"]
	draw_circle(c, r, Color(col, col.a * 0.07))
	gline(circle_pts(c, r), col, 2.0, 0.25)
	gline(circle_pts(c, r * 0.72), Color(col, col.a * 0.55), 1.2, 0.1)
	# Korona: rotierende Strahlen
	var rays := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0 + t_vis * 0.05
		var l := r * (1.25 + 0.18 * sin(t_vis * 1.3 + float(i) * 1.7))
		rays.append(c + Vector2(cos(a), sin(a)) * r * 1.08)
		rays.append(c + Vector2(cos(a), sin(a)) * l)
	draw_multiline(rays, Color(col, col.a * 0.5), 1.2)
	_draw_dyson(c, r)


## Sphäre als geneigte Ringe von Kollektoren; gefüllt wird Ring für Ring
func _draw_dyson(c: Vector2, r: float) -> void:
	var frac := game.dyson_frac()
	var per := 1.0 / float(DYSON_RINGS)
	for k in DYSON_RINGS:
		var rr := r * (1.55 + 0.07 * float(k))
		var rot := float(k) * PI / float(DYSON_RINGS) + t_vis * 0.02 * (1.0 if k % 2 == 0 else -1.0)
		var fill := clampf((frac - per * float(k)) / per, 0.0, 1.0)
		var b := rr * (0.92 - 0.12 * float(k))   # Neigung: von fast rund bis flach, nie eine Linie
		var base := Color8(255, 200, 80)
		# Bahn gestrichelt
		var dash := ellipse_pts(c, rr, b, rot, 0.0, TAU, 72)
		var dpts := PackedVector2Array()
		for i in range(0, dash.size() - 1, 2):
			dpts.append(dash[i])
			dpts.append(dash[i + 1])
		draw_multiline(dpts, Color(base, 0.06 if fill <= 0.0 else 0.1), 1.0)
		if fill > 0.0:
			var a0 := t_vis * 0.15 * (1.0 if k % 2 == 0 else -1.0)
			gline(ellipse_pts(c, rr, b, rot, a0, a0 + TAU * fill, maxi(4, int(64.0 * fill))), Color(base, 0.9), 2.2, 0.3)


func _body_color(k: String) -> Color:
	var col: Color = OWDefs.body(k)["col"]
	if not game.opened.get(k, false):
		col = Color(col, col.a * 0.28)
	elif (k == "werft" or k == "helios") and not game.stations.get(k, false):
		col = Color(col, col.a * 0.45)
	return Color(col, col.a * _near_fade(k))


## In der Nahansicht: andere Körper im Bereich der Bauplätze nur schwach zeigen
func _near_fade(k: String) -> float:
	if demo or view != "body" or k == selected or slot_count() == 0:
		return 1.0
	var d := to_screen(body_pos(k)).distance_to(to_screen(body_pos(selected))) - body_px(k)
	return clampf((d - SLOT_RING - SLOT_R) / 90.0, 0.15, 1.0)


func _draw_body(k: String) -> void:
	var d := OWDefs.body(k)
	var c := to_screen(body_pos(k))
	var r := body_px(k)
	if c.x < -r - 200.0 or c.y < -r - 200.0 or c.x > 1280.0 + r + 200.0 or c.y > 800.0 + r + 200.0:
		return
	var col := _body_color(k)
	var known: bool = game.opened.get(k, false)
	var built: bool = not ((k == "werft" or k == "helios") and not game.stations.get(k, false))
	if not known or not built:
		dashed_circle(c, r * 1.1 + 2.0, col, 16 if r > 10.0 else 8, 1.2)
		if r > 14.0 and col.a > 0.2:
			draw_string(_font, c + Vector2(-6, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 0.7), col)
		return
	match str(d["art"]):
		"planet":
			_draw_planet(c, r, col)
		"mond":
			_draw_moon(c, r, col)
		"asteroid":
			_draw_rock(k, c, r, col)
		"station":
			_draw_station(c, r, col, k == "helios")


func _draw_planet(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, Color(col, col.a * 0.06))
	gline(circle_pts(c, r * 1.12, r > 20.0), Color(col, col.a * 0.25), 1.0, 0.0)
	gline(circle_pts(c, r, r > 20.0), col, 1.8 if r > 20.0 else 1.3, 0.3)
	if r < 6.0:
		return
	var w := 1.0 if r > 30.0 else 0.8
	# Breitenkreise
	for lat in [-0.55, 0.0, 0.55]:
		var y: float = lat * r
		var hw := sqrt(maxf(r * r - y * y, 0.0))
		draw_line(c + Vector2(-hw, y), c + Vector2(hw, y), Color(col, col.a * 0.45), w, true)
	# Meridiane drehen sich
	for m in 3:
		var ph := fmod(t_vis * 0.25 + float(m) / 3.0, 1.0)
		var ax := cos(ph * PI) * r
		if absf(ax) < 0.5:
			continue
		var pts := ellipse_pts(c, absf(ax), r, 0.0, -PI * 0.5, PI * 0.5, 20) if ax > 0.0 else ellipse_pts(c, absf(ax), r, 0.0, PI * 0.5, PI * 1.5, 20)
		draw_polyline(pts, Color(col, col.a * 0.55), w, true)


func _draw_moon(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, Color(col, col.a * 0.05))
	gline(circle_pts(c, r, r > 20.0), col, 1.6, 0.25)
	if r < 8.0:
		return
	for cr in [[Vector2(-0.35, -0.3), 0.22], [Vector2(0.3, 0.15), 0.3], [Vector2(-0.1, 0.5), 0.14], [Vector2(0.45, -0.45), 0.12]]:
		var p: Vector2 = c + (cr[0] as Vector2) * r
		draw_arc(p, float(cr[1]) * r, 0.0, TAU, 20, Color(col, col.a * 0.5), 1.0, true)


func _draw_rock(k: String, c: Vector2, r: float, col: Color) -> void:
	var src: PackedVector2Array = _rocks[k]
	var rot := t_vis * 0.12 + float(OWDefs.BODY_INDEX[k])
	var pts := PackedVector2Array()
	for p in src:
		pts.append(c + p.rotated(rot) * r)
	gline(pts, col, 1.6, 0.25)
	if r > 20.0:
		var inner := PackedVector2Array()
		for p in src:
			inner.append(c + p.rotated(rot + 0.4) * r * 0.55)
		draw_polyline(inner, Color(col, col.a * 0.35), 1.0, true)


func _draw_station(c: Vector2, r: float, col: Color, sun: bool) -> void:
	var rot := t_vis * 0.3
	gline(circle_pts(c, r, r > 20.0), col, 1.6, 0.25)
	gline(circle_pts(c, r * 0.35, false), col, 1.2, 0.15)
	for i in 4:
		var a := rot + PI * 0.5 * float(i)
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.35, c + Vector2(cos(a), sin(a)) * r, Color(col, col.a * 0.7), 1.0, true)
	if r > 10.0:
		# Solarflügel
		for sgn in [-1.0, 1.0]:
			var dir: Vector2 = Vector2(cos(rot * 0.3), sin(rot * 0.3)) * float(sgn)
			var nrm := Vector2(-dir.y, dir.x)
			var p0 := c + dir * r * 1.15
			var p1 := c + dir * r * (2.1 if sun else 1.8)
			var quad := PackedVector2Array([p0 + nrm * r * 0.28, p1 + nrm * r * 0.28, p1 - nrm * r * 0.28, p0 - nrm * r * 0.28, p0 + nrm * r * 0.28])
			draw_polyline(quad, Color(col, col.a * 0.8), 1.0, true)
			draw_line((p0 + p1) * 0.5 + nrm * r * 0.28, (p0 + p1) * 0.5 - nrm * r * 0.28, Color(col, col.a * 0.5), 1.0, true)


func _route_target() -> Vector2:
	return body_pos("werft") if game.stations.get("werft", false) else body_pos("mond")


func _draw_routes() -> void:
	var to := to_screen(_route_target())
	for k in OWDefs.ASTEROIDS:
		for i in game.slots[k].size():
			var s: Dictionary = game.slots[k][i]
			if s["b"] != "dock":
				continue
			var from := to_screen(body_pos(k))
			var f := float(game.status[k][i]["f"])
			var col := Color8(120, 255, 170)
			col.a = 0.18 + 0.4 * clampf(f, 0.0, 1.0)
			var v := to - from
			var l := v.length()
			if l < 1.0:
				continue
			var dir := v / l
			var segs := PackedVector2Array()
			var step := 14.0
			var off := fmod(t_vis * 40.0, step)
			var dpos := off
			while dpos < l - 4.0:
				segs.append(from + dir * dpos)
				segs.append(from + dir * minf(dpos + 6.0, l))
				dpos += step
			if segs.size() >= 2:
				draw_multiline(segs, col, 1.3)
			# Frachter-Blips
			if f > 0.01:
				for j in 3:
					var p := fmod(t_vis * 0.06 + float(j) / 3.0 + float(OWDefs.BODY_INDEX[k]) * 0.13, 1.0)
					draw_circle(from + v * p, 2.2, Color(OWDefs.RES_COLOR["metall"], 0.9))


func _flight_path(f: Dictionary) -> Array:
	var from := body_pos("werft") if f["ziel"] == "sonne" else body_pos("erde")
	var to := Vector2.ZERO
	match str(f["ziel"]):
		"mond":
			to = body_pos("mond")
		"guertel":
			to = body_pos("vesta")
		"sonne":
			to = body_pos("helios")
		_:
			to = body_pos("werft")
	return [from, to]


func _bezier(a: Vector2, b: Vector2, t: float) -> Vector2:
	var mid := (a + b) * 0.5
	var n := (b - a).orthogonal() * 0.25
	var c := mid + n
	return a.lerp(c, t).lerp(c.lerp(b, t), t)


func _draw_flights() -> void:
	for f in game.flights:
		var ab := _flight_path(f)
		var p := clampf(float(f["t"]) / float(f["dauer"]), 0.0, 1.0)
		var e := p * p * (3.0 - 2.0 * p)
		var pos := to_screen(_bezier(ab[0], ab[1], e))
		var ahead := to_screen(_bezier(ab[0], ab[1], minf(e + 0.02, 1.0)))
		var dir := (ahead - pos).normalized() if ahead.distance_to(pos) > 0.01 else Vector2.RIGHT
		var probe: bool = f["typ"] == "sonde"
		var col: Color = Color8(120, 255, 255) if probe else OWDefs.RES_COLOR["treibstoff"]
		# Spur
		for j in range(1, 7):
			var tp := maxf(e - 0.025 * float(j), 0.0)
			draw_circle(to_screen(_bezier(ab[0], ab[1], tp)), 1.6, Color(col, 0.5 - 0.07 * float(j)))
		var nrm := dir.orthogonal()
		var s := 7.0
		var tri: PackedVector2Array
		if probe:
			tri = PackedVector2Array([pos + dir * s, pos + nrm * s * 0.6, pos - dir * s * 0.7, pos - nrm * s * 0.6, pos + dir * s])
		else:
			tri = PackedVector2Array([pos + dir * s, pos - dir * s * 0.7 + nrm * s * 0.55, pos - dir * s * 0.7 - nrm * s * 0.55, pos + dir * s])
		gline(tri, col, 1.5, 0.3)


func _draw_shots() -> void:
	var c := Vector2.ZERO
	for sh in _shots:
		var k := int(sh["ring"])
		var rr := float(OWDefs.body("sonne")["size"]) * (1.55 + 0.07 * float(k))
		var target := c + Vector2(cos(float(sh["a"])), sin(float(sh["a"]))) * rr
		var t := float(sh["t"])
		var p := to_screen((sh["from"] as Vector2).lerp(target, t))
		var p2 := to_screen((sh["from"] as Vector2).lerp(target, maxf(t - 0.06, 0.0)))
		draw_line(p2, p, Color(1.0, 0.85, 0.4, 0.9 * (1.0 - t * 0.5)), 2.0, true)


func _draw_labels() -> void:
	for bd in OWDefs.BODIES:
		var k := str(bd["key"])
		var p := to_screen(body_pos(k))
		var r := body_px(k)
		var col := _body_color(k)
		var label_text := str(bd["name"]) if game.opened.get(k, false) else "?"
		var fs := 15
		var off := Vector2(r + 6.0, -r - 4.0)
		if k == "sonne":
			off = Vector2(r * 1.9, -r * 1.2)
		elif k == "mond":
			off = Vector2(r + 6.0, r + 14.0)
		elif k == "werft":
			off = Vector2(-r - 100.0, r + 16.0)
		draw_string(_font, p + off, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, maxf(col.a, 0.55)))


func _draw_selection() -> void:
	var p := to_screen(body_pos(selected))
	var r := body_px(selected) * 1.25 + 8.0
	if view == "body" and show_slots and slot_count() > 0:
		r = body_px(selected) * 1.25 + 6.0
	var col := StonehubStyle.ACCENT
	var a := t_vis * 0.8
	for i in 4:
		var ang := a + PI * 0.5 * float(i)
		draw_arc(p, r, ang, ang + 0.5, 8, Color(col, col.a * 0.85), 2.0, true)


# --- Bauplätze ------------------------------------------------------------------------------------

func _draw_slots() -> void:
	var c := to_screen(body_pos(selected))
	var usable := game.usable(selected)
	var br := body_px(selected)
	for i in slot_count():
		var p := slot_pos(i)
		var s: Dictionary = game.slots[selected][i]
		var b := str(s["b"])
		var sel := i == slot
		var col := building_color(b) if b != "" else Color(0.6, 0.75, 0.8)
		if not usable:
			col = Color(0.5, 0.55, 0.6)
		var alpha := 1.0 if b != "" else 0.5
		if not usable:
			alpha = 0.25
		# Verbindung zum Körper
		var v := (p - c).normalized()
		draw_line(c + v * (br * 1.12 + 4.0), p - v * (SLOT_R + 2.0), Color(col, 0.18 * alpha + (0.25 if sel else 0.0)), 1.0, true)
		var hexp := PackedVector2Array()
		for j in 7:
			var a := PI / 6.0 + PI / 3.0 * float(j)
			hexp.append(p + Vector2(cos(a), sin(a)) * SLOT_R)
		if sel:
			var pulse := 0.5 + 0.5 * sin(t_vis * 5.0)
			draw_colored_polygon(hexp, Color(StonehubStyle.ACCENT, 0.12 + 0.06 * pulse))
			gline(hexp, StonehubStyle.ACCENT, 2.2, 0.35 + 0.15 * pulse)
		else:
			draw_colored_polygon(hexp, Color(0, 0, 0, 0.55))
			gline(hexp, Color(col, 0.75 * alpha), 1.3, 0.12)
		if b == "":
			if usable:
				draw_line(p + Vector2(-7, 0), p + Vector2(7, 0), Color(col, col.a * 0.6), 1.4, true)
				draw_line(p + Vector2(0, -7), p + Vector2(0, 7), Color(col, col.a * 0.6), 1.4, true)
			continue
		draw_icon(b, p + Vector2(0, -4), 13.0, col)
		var lv := str(int(s["lvl"]))
		draw_string(_font, p + Vector2(-20, 22), lv, HORIZONTAL_ALIGNMENT_CENTER, 40, 13, Color(OWUi.TEXT, 0.9))
		# Zustand: grün läuft, gelb wartet, rot ohne Energie
		var st: Dictionary = game.status[selected][i]
		var why := str(st["why"])
		var dot := Color8(120, 255, 140)
		if why.begins_with("Zu wenig Energie"):
			dot = Color8(255, 90, 80)
		elif why != "":
			dot = Color8(255, 200, 70)
		draw_circle(p + Vector2(SLOT_R * 0.62, -SLOT_R * 0.62), 3.2, dot)


static func building_color(b: String) -> Color:
	match b:
		"kraftwerk", "solar":
			return OWDefs.RES_COLOR["energie"]
		"mine", "schmelze", "erzraffinerie":
			return OWDefs.RES_COLOR["metall"]
		"raffinerie", "elektrolyse":
			return OWDefs.RES_COLOR["treibstoff"]
		"bagger", "drohnen":
			return OWDefs.RES_COLOR["regolith"]
		"eisbohrer":
			return OWDefs.RES_COLOR["eis"]
		"dock":
			return Color8(120, 255, 170)
		"replikator":
			return Color8(255, 120, 235)
		"segmentfabrik", "katapult":
			return Color8(255, 200, 80)
	return Color8(235, 240, 255)


## Vektor-Symbol eines Gebäudes (Mittelpunkt c, halbe Größe s)
func draw_icon(b: String, c: Vector2, s: float, col: Color) -> void:
	var L := func(a: Vector2, z: Vector2) -> void:
		draw_line(c + a * s, c + z * s, col, 1.4, true)
	var P := func(pts: Array) -> void:
		var arr := PackedVector2Array()
		for p in pts:
			arr.append(c + (p as Vector2) * s)
		draw_polyline(arr, col, 1.4, true)
	match b:
		"kraftwerk", "solar":
			P.call([Vector2(-1, -0.5), Vector2(1, -0.5), Vector2(0.8, 0.6), Vector2(-0.8, 0.6), Vector2(-1, -0.5)])
			L.call(Vector2(-0.33, -0.5), Vector2(-0.27, 0.6))
			L.call(Vector2(0.33, -0.5), Vector2(0.27, 0.6))
			L.call(Vector2(-0.9, 0.05), Vector2(0.9, 0.05))
			L.call(Vector2(0, 0.6), Vector2(0, 1.0))
		"mine":
			P.call([Vector2(-1, 0.9), Vector2(0, -0.6), Vector2(1, 0.9)])
			P.call([Vector2(-0.6, -0.9), Vector2(0.2, -1.0), Vector2(0.7, -0.6)])
			L.call(Vector2(0.15, -0.95), Vector2(-0.35, 0.3))
		"raffinerie":
			P.call([Vector2(-0.6, 1), Vector2(-0.6, -0.4), Vector2(0.6, -0.4), Vector2(0.6, 1)])
			L.call(Vector2(-0.6, 0.3), Vector2(0.6, 0.3))
			P.call([Vector2(0, -0.5), Vector2(-0.25, -0.8), Vector2(0, -1.1), Vector2(0.25, -0.8), Vector2(0, -0.5)])
		"raketenwerft":
			P.call([Vector2(0, -1.1), Vector2(0.35, -0.5), Vector2(0.35, 0.6), Vector2(-0.35, 0.6), Vector2(-0.35, -0.5), Vector2(0, -1.1)])
			P.call([Vector2(-0.35, 0.2), Vector2(-0.7, 0.8), Vector2(-0.35, 0.6)])
			P.call([Vector2(0.35, 0.2), Vector2(0.7, 0.8), Vector2(0.35, 0.6)])
			L.call(Vector2(-1, 1), Vector2(1, 1))
		"rampe":
			L.call(Vector2(-0.8, 1), Vector2(-0.8, -1))
			L.call(Vector2(-0.8, -0.5), Vector2(-0.2, -0.5))
			L.call(Vector2(-0.8, 0.2), Vector2(-0.2, 0.2))
			P.call([Vector2(0.3, -1), Vector2(0.6, -0.5), Vector2(0.6, 0.8), Vector2(0.0, 0.8), Vector2(0.0, -0.5), Vector2(0.3, -1)])
			L.call(Vector2(-1, 1), Vector2(1, 1))
		"bagger":
			draw_arc(c + Vector2(-0.3, -0.2) * s, 0.6 * s, 0.0, TAU, 14, col, 1.4, true)
			for k in 4:
				var a := PI * 0.25 * float(k)
				L.call(Vector2(-0.3, -0.2) + Vector2(cos(a), sin(a)) * 0.6, Vector2(-0.3, -0.2) - Vector2(cos(a), sin(a)) * 0.6)
			P.call([Vector2(0.2, 0.2), Vector2(1, 0.6), Vector2(1, 1), Vector2(-0.8, 1), Vector2(-0.8, 0.6)])
		"eisbohrer":
			P.call([Vector2(-0.45, -1), Vector2(0.45, -1), Vector2(0, 0.2), Vector2(-0.45, -1)])
			for k in 3:
				var a := PI / 3.0 * float(k)
				L.call(Vector2(0, 0.65) + Vector2(cos(a), sin(a)) * 0.38, Vector2(0, 0.65) - Vector2(cos(a), sin(a)) * 0.38)
		"schmelze":
			P.call([Vector2(-0.8, -0.6), Vector2(-0.6, 0.8), Vector2(0.6, 0.8), Vector2(0.8, -0.6)])
			P.call([Vector2(-0.55, 0.1), Vector2(-0.2, -0.1), Vector2(0.2, 0.1), Vector2(0.55, -0.1)])
			P.call([Vector2(-0.3, -0.7), Vector2(-0.15, -1.0), Vector2(0, -0.7)])
		"elektrolyse":
			draw_arc(c + Vector2(-0.45, 0.25) * s, 0.4 * s, 0.0, TAU, 12, col, 1.4, true)
			draw_arc(c + Vector2(0.45, 0.25) * s, 0.4 * s, 0.0, TAU, 12, col, 1.4, true)
			P.call([Vector2(0.15, -1.1), Vector2(-0.2, -0.45), Vector2(0.15, -0.45), Vector2(-0.15, 0.1)])
		"drohnen":
			L.call(Vector2(-0.6, -0.6), Vector2(0.6, 0.6))
			L.call(Vector2(-0.6, 0.6), Vector2(0.6, -0.6))
			for q in [Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]:
				draw_arc(c + q * s, 0.3 * s, 0.0, TAU, 10, col, 1.2, true)
		"erzraffinerie":
			var pts := []
			for k in 9:
				var a := TAU * float(k % 8) / 8.0 + PI / 8.0
				pts.append(Vector2(cos(a), sin(a)) * 0.95)
			P.call(pts)
			draw_arc(c, 0.4 * s, 0.0, TAU, 12, col, 1.4, true)
		"dock":
			P.call([Vector2(-0.9, -0.5), Vector2(0.9, -0.5), Vector2(0.9, 0.5), Vector2(-0.9, 0.5), Vector2(-0.9, -0.5)])
			P.call([Vector2(-0.4, 0), Vector2(0.5, 0)])
			P.call([Vector2(0.2, -0.3), Vector2(0.5, 0), Vector2(0.2, 0.3)])
			L.call(Vector2(-0.6, 0.5), Vector2(-0.6, 1))
			L.call(Vector2(0.6, 0.5), Vector2(0.6, 1))
		"replikator":
			P.call([Vector2(-0.9, -0.9), Vector2(0.3, -0.9), Vector2(0.3, 0.3), Vector2(-0.9, 0.3), Vector2(-0.9, -0.9)])
			P.call([Vector2(-0.3, -0.3), Vector2(0.9, -0.3), Vector2(0.9, 0.9), Vector2(-0.3, 0.9), Vector2(-0.3, -0.3)])
		"segmentfabrik":
			var pts := []
			for k in 7:
				var a := TAU * float(k % 6) / 6.0
				pts.append(Vector2(cos(a), sin(a)) * 0.95)
			P.call(pts)
			L.call(Vector2(-0.95, 0), Vector2(0.95, 0))
			L.call(Vector2(-0.47, -0.82), Vector2(0.47, 0.82))
			L.call(Vector2(0.47, -0.82), Vector2(-0.47, 0.82))
		"katapult":
			L.call(Vector2(-1, 0.9), Vector2(0.6, -0.7))
			L.call(Vector2(-0.7, 1.0), Vector2(0.8, -0.5))
			P.call([Vector2(0.4, -1.0), Vector2(1.0, -1.0), Vector2(1.0, -0.4)])
		_:
			draw_arc(c, 0.8 * s, 0.0, TAU, 12, col, 1.4, true)
