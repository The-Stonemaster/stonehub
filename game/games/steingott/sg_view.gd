class_name SGView
extends Node2D
## Alles über dem Gelände: Strecken, Städte, Fahrzeuge, Einheiten, Geschosse, Explosionen, Unwetter,
## Meteore und der Zeiger. Drei Ebenen:
##   Strecken  – nur neu gezeichnet, wenn sich die Routen ändern (alle Schwellen, Striche und Bögen in
##               wenigen draw_multiline-Aufrufen)
##   Städte    – viermal je Sekunde: Gebäude wachsen mit der Stufe, ab Stufe 3 eine Stadtmauer, in der
##               Hauptstadt das Wahrzeichen des Volkes, wehende Fahnen, blinkende Fenster
##   Bewegtes  – jedes Bild, nur was im Bild liegt; Lage zwischen zwei Takten weich gemischt.
##               Einheiten mit zwei Animationsbildern (Beine, Flügel, Propeller, Ketten, Tentakel), Züge
##               mit Wagen, Kielwasser hinter Schiffen, Rauch aus Schloten und Dampfmaschinen,
##               Mündungsfeuer, Explosionen mit Feuerball, Trümmern und Druckwelle, sinkende Wracks,
##               abstürzende Flieger, Großbrände.
## Bei weitem Blick (Zoom unter 0,5) werden Einheiten zu Punkten und Städte zu Zeichen in Volksfarbe.

const T := SGMap.T
const FAR := 0.5               ## darunter: Punkte statt Bilder
const FORM: Array[Vector2] = [Vector2(0, 0), Vector2(0.8, 0.5), Vector2(-0.7, 0.6), Vector2(0.5, -0.8), Vector2(-0.6, -0.7),
	Vector2(1.0, -0.1), Vector2(-1.0, 0.1), Vector2(0.1, 1.0), Vector2(-0.2, -1.0)]
const STEAMY := ["dampflaeufer", "panzerlaeufer", "panzerzug", "panzerdampfer"]

var world: SGWorld
var cam: Camera2D
var cursor := Vector2i(-1, -1)
var brush := 0                 ## Pinselradius in Feldern (-1 = kein Kreis)
var cursor_col := Color.WHITE
var highlight_fac := -1        ## Volk hervorheben (Krieg/Frieden wählen)
var time := 0.0

var _routes: Node2D
var _cities: Node2D
var _dyn: Node2D
var _top: Node2D
var _atlas := {}               ## Farbe → gebackener Atlas
var _fatlas: Array = []        ## Volk → Atlas (schneller Zugriff je Bild)
var _route_sig := ""
var _city_t := 0.0
var _city_far := false
var _layouts := {}             ## Stadt → [Stufe, Art, Wahrzeichen, Liste]
var prof := {}                 ## Zeichenzeit je Ebene in µs (für Messungen)


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_routes = _layer(_draw_routes)
	_cities = _layer(_draw_cities)
	_dyn = _layer(_draw_dynamic)
	_top = _layer(_draw_cursor)


func _layer(cb: Callable) -> Node2D:
	var n := Node2D.new()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	n.draw.connect(cb.bind(n))
	return n


func setup(w: SGWorld, c: Camera2D) -> void:
	world = w
	cam = c
	_route_sig = ""
	_layouts.clear()
	_fatlas.clear()
	_routes.queue_redraw()
	_cities.queue_redraw()


func atlas_of(fac: int) -> Dictionary:
	if fac < _fatlas.size() and _fatlas[fac] != null:
		return _fatlas[fac]
	var col: Color = world.factions[fac].color
	var key := col.to_html(false)
	if not _atlas.has(key):
		_atlas[key] = SGArt.bake(col)
	if _fatlas.size() <= fac:
		_fatlas.resize(fac + 1)
	_fatlas[fac] = _atlas[key]
	return _atlas[key]


func visible_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var z := cam.zoom.x
	var size := vs / z
	return Rect2(cam.get_screen_center_position() - size * 0.5, size).grow(40.0)


## Weltpixel je Bildpunkt einer Einheit: ganzzahlig viele Bildschirmpixel, damit die Pixel scharf bleiben;
## bei weitem Blick etwas größer, damit man die Einheiten noch erkennt
func unit_scale() -> float:
	var z := cam.zoom.x
	var kw := clampf(1.25 / z, 0.7, 3.0)
	var s := maxf(1.0, roundf(kw * z))
	return s / z


func far() -> bool:
	return cam.zoom.x < FAR


func _process(delta: float) -> void:
	if world == null:
		return
	time += delta
	var sig := "%d:%d:%d" % [world.routes.size(), world.next_route, world.nav.version]
	if sig != _route_sig:
		_route_sig = sig
		_routes.queue_redraw()
	_city_t -= delta
	if _city_t <= 0.0 or far() != _city_far:
		_city_t = 0.25
		_city_far = far()
		_cities.queue_redraw()
	_dyn.queue_redraw()
	_top.queue_redraw()


func _frame(rate: float, seed_v: int) -> int:
	return int(time * rate + seed_v * 0.37) & 1


# --- Strecken ------------------------------------------------------------------------------------

const RAIL_COL: Array[Color] = [Color8(54, 56, 64), Color8(96, 62, 34), Color8(0, 0, 0), Color8(58, 52, 50), Color8(44, 110, 40)]
const TIE_COL: Array[Color] = [Color8(150, 150, 158), Color8(200, 160, 70), Color8(0, 0, 0), Color8(120, 110, 104), Color8(140, 210, 90)]
const BED_COL: Array[Color] = [Color8(120, 116, 108), Color8(128, 104, 80), Color8(0, 0, 0), Color8(96, 90, 86), Color8(84, 120, 60)]


func _draw_routes(n: Node2D) -> void:
	if world == null:
		return
	var t_prof := Time.get_ticks_usec()
	var sea := PackedVector2Array()
	var air := PackedVector2Array()
	for r: SGWorld.Route in world.routes.values():
		var ca: SGWorld.City = world.cities.get(r.a)
		if ca == null:
			continue
		var kind := world.factions[ca.fac].kind
		var pts := PackedVector2Array()
		for p in r.pts:
			pts.append(p * T)
		match r.kind:
			SGDefs.R_RAIL:
				_draw_rail(n, pts, kind)
			SGDefs.R_SEA:
				_dashes(pts, 6.0, 7.0, sea)
			SGDefs.R_AIR:
				_dashes(pts, 10.0, 12.0, air)
	if not sea.is_empty():
		n.draw_multiline(sea, Color(0.85, 0.95, 1.0, 0.3), 1.4)
	if not air.is_empty():
		n.draw_multiline(air, Color(1.0, 1.0, 1.0, 0.18), 1.2)
	prof["strecken"] = Time.get_ticks_usec() - t_prof


func _draw_rail(n: Node2D, pts: PackedVector2Array, kind: int) -> void:
	var ties := PackedVector2Array()
	var tunnel := PackedVector2Array()
	var acc := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var d := b - a
		var ln := d.length()
		if ln < 0.01:
			continue
		var dir := d / ln
		var nrm := dir.orthogonal() * 2.8
		var s := 3.0 - acc
		while s < ln:
			var p := a + dir * s
			var t := world.t_at(int(p.x / T), int(p.y / T))
			if kind == SGDefs.K_STONE and (t == SGDefs.T_MOUNTAIN or t == SGDefs.T_SNOW):
				tunnel.append(p - dir * 1.5)
				tunnel.append(p + dir * 1.5)
			else:
				ties.append(p - nrm)
				ties.append(p + nrm)
			s += 3.0
		acc = fmod(acc + ln, 3.0)
	n.draw_polyline(pts, Color(BED_COL[kind], 0.75), 6.0)
	if not ties.is_empty():
		n.draw_multiline(ties, TIE_COL[kind], 1.2)
	n.draw_polyline(pts, Color(RAIL_COL[kind], 0.95), 2.2)
	if not tunnel.is_empty():
		n.draw_multiline(tunnel, Color(0.05, 0.05, 0.05, 0.9), 3.6)


static func _dashes(pts: PackedVector2Array, dash: float, gap: float, out: PackedVector2Array) -> void:
	var on := true
	var left := dash
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var ln := a.distance_to(b)
		var pos := 0.0
		while pos < ln:
			var step := minf(left, ln - pos)
			if on:
				out.append(a.lerp(b, pos / ln))
				out.append(a.lerp(b, (pos + step) / ln))
			pos += step
			left -= step
			if left <= 0.001:
				on = not on
				left = dash if on else gap


# --- Städte --------------------------------------------------------------------------------------

const BUILD_COUNT: Array[int] = [0, 3, 7, 12, 18]
const BKIND := ["haus", "turm", "fabrik"]
const WALL_COL: Array[Color] = [Color8(150, 152, 156), Color8(176, 96, 60), Color8(240, 150, 200), Color8(110, 104, 100), Color8(46, 112, 46)]
const AIR_SPR: Array[String] = ["piste", "mast", "", "", "horst"]


func _layout(c: SGWorld.City, kind: int) -> Array:
	var cached = _layouts.get(c.id)
	if cached != null and int(cached[0]) == c.level and int(cached[1]) == kind and bool(cached[2]) == c.wonder:
		return cached[3]
	var rng := RandomNumberGenerator.new()
	rng.seed = c.look
	var list: Array = []
	var n := BUILD_COUNT[c.level]
	var start := 0
	if c.wonder:
		list.append(["wunder_%d" % kind, Vector2(0, 4)])
		start = 3
	for i in range(start, n + start):
		var ring := 0.0 if i == 0 else sqrt(float(i)) * 5.6
		var ang := float(i) * 2.4 + rng.randf() * 0.6
		var p := Vector2(cos(ang), sin(ang) * 0.72) * ring + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var b := "haus"
		if i == 0 and c.level >= 3:
			b = "turm"
		elif i % 5 == 3:
			b = "fabrik"
		elif c.level >= 3 and i % 4 == 1:
			b = "turm"
		list.append(["%s_%d" % [b, kind], p])
	list.sort_custom(func(a, b): return float(a[1].y) < float(b[1].y))
	_layouts[c.id] = [c.level, kind, c.wonder, list]
	return list


func _city_radius(c: SGWorld.City) -> float:
	return 6.0 + sqrt(float(BUILD_COUNT[c.level] + (3 if c.wonder else 0))) * 5.6


func _draw_cities(n: Node2D) -> void:
	if world == null:
		return
	var t_prof := Time.get_ticks_usec()
	var vr := visible_rect()
	var fr := far()
	for c: SGWorld.City in world.cities.values():
		var center := c.center() * T
		if not vr.has_point(center):
			continue
		var f := world.factions[c.fac]
		if fr:
			_city_icon(n, c, f, center)
			continue
		var at := atlas_of(c.fac)
		var tex: Texture2D = at["tex"]
		var rects: Dictionary = at["rects"]
		var rad := _city_radius(c)
		var tint := Color(0.82, 1.0, 1.0, 0.86) if c.water else Color.WHITE
		# Grundfläche
		if c.water:
			n.draw_circle(center, rad * 0.9, Color(0.6, 0.95, 1.0, 0.16))
			n.draw_arc(center, rad * 0.9, 0.0, TAU, 32, Color(0.8, 1.0, 1.0, 0.25), 1.0)
		else:
			_ellipse(n, center + Vector2(0, 2), rad * 0.85, rad * 0.6, Color(0.24, 0.19, 0.12, 0.28))
		if c.has_port and not c.water and c.port.x >= 0:
			var pr: Rect2 = rects["hafen"][0]
			n.draw_texture_rect_region(tex, Rect2(Vector2(c.port) * T + Vector2(-pr.size.x * 0.5, 0), pr.size), pr)
		if c.has_air:
			var an: String = AIR_SPR[f.kind] if AIR_SPR[f.kind] != "" else "piste"
			var ar: Rect2 = rects[an][0]
			n.draw_texture_rect_region(tex, Rect2((center + Vector2(rad * 0.75, rad * 0.35)).round(), ar.size), ar)
		var wall := c.level >= 3 and not c.water
		if wall:
			_wall(n, center, rad + 3.0, f.kind, true)
		var ph := _frame(2.0, c.id)
		for e: Array in _layout(c, f.kind):
			var r: Rect2 = rects[str(e[0])][ph]
			var p: Vector2 = center + e[1] - Vector2(r.size.x * 0.5, r.size.y)
			n.draw_texture_rect_region(tex, Rect2(p.round(), r.size), r, tint)
		if wall:
			_wall(n, center, rad + 3.0, f.kind, false)
		var flag: Rect2 = rects["fahne"][ph]
		n.draw_texture_rect_region(tex, Rect2((center + Vector2(-1, -rad * 0.7 - 12)).round(), flag.size), flag)
		if c.capital:
			_crown(n, center + Vector2(4, -rad * 0.7 - 13))
		if c.hp < c.max_hp() * 0.98:
			var wbar := 18.0
			var top := center + Vector2(-wbar * 0.5, rad * 0.62 + 3.0)
			n.draw_rect(Rect2(top, Vector2(wbar, 2.5)), Color(0, 0, 0, 0.7))
			n.draw_rect(Rect2(top, Vector2(wbar * clampf(c.hp / c.max_hp(), 0.0, 1.0), 2.5)), Color8(240, 80, 60))
	prof["staedte"] = Time.get_ticks_usec() - t_prof


## Stadtmauer als Ellipse aus Steinen mit Türmen; hinten (oben) vor den Häusern, vorne danach
func _wall(n: Node2D, center: Vector2, rad: float, kind: int, back: bool) -> void:
	var col := WALL_COL[kind]
	var dark := col.darkened(0.35)
	var rx := rad
	var ry := rad * 0.72
	var steps := int(rx * 1.4)
	for i in steps:
		var a := TAU * float(i) / steps
		var s := sin(a)
		if (s < 0.0) != back:
			continue
		if absf(a - PI * 0.5) < 0.22:
			continue      # Tor unten
		var p := center + Vector2(cos(a) * rx, s * ry)
		n.draw_rect(Rect2(p.round() - Vector2(1, 2), Vector2(3, 3)), dark)
		n.draw_rect(Rect2(p.round() - Vector2(1, 2), Vector2(3, 2)), col)
	for k in 6:
		var a := TAU * (k + 0.5) / 6.0
		var s := sin(a)
		if (s < 0.0) != back:
			continue
		var p := (center + Vector2(cos(a) * rx, s * ry)).round()
		n.draw_rect(Rect2(p - Vector2(2, 6), Vector2(5, 7)), dark)
		n.draw_rect(Rect2(p - Vector2(2, 6), Vector2(4, 6)), col)
		n.draw_rect(Rect2(p - Vector2(2, 7), Vector2(1, 1)), col)
		n.draw_rect(Rect2(p - Vector2(0, 7), Vector2(1, 1)), col)
		n.draw_rect(Rect2(p - Vector2(-2, 7), Vector2(1, 1)), col)


func _crown(n: Node2D, p: Vector2) -> void:
	var g := Color8(252, 214, 80)
	p = p.round()
	n.draw_rect(Rect2(p, Vector2(5, 2)), g)
	n.draw_rect(Rect2(p + Vector2(0, -2), Vector2(1, 2)), g)
	n.draw_rect(Rect2(p + Vector2(2, -3), Vector2(1, 3)), g)
	n.draw_rect(Rect2(p + Vector2(4, -2), Vector2(1, 2)), g)


## Weiter Blick: Stadt als Zeichen in Volksfarbe, Größe nach Stufe, Hauptstadt mit Rahmen
func _city_icon(n: Node2D, c: SGWorld.City, f: SGWorld.Faction, center: Vector2) -> void:
	var z := cam.zoom.x
	var s := (3.0 + c.level * 1.5) / z
	var o := 1.0 / z
	var pts := PackedVector2Array([center + Vector2(0, -s), center + Vector2(s, 0), center + Vector2(0, s), center + Vector2(-s, 0)])
	var out := PackedVector2Array([center + Vector2(0, -s - o * 1.5), center + Vector2(s + o * 1.5, 0), center + Vector2(0, s + o * 1.5), center + Vector2(-s - o * 1.5, 0)])
	n.draw_colored_polygon(out, Color(0, 0, 0, 0.85))
	n.draw_colored_polygon(pts, f.color if not c.water else f.color.lerp(Color(0.7, 1, 1), 0.3))
	if c.capital:
		n.draw_polyline(PackedVector2Array([out[0], out[1], out[2], out[3], out[0]]), Color8(252, 214, 80), 1.5 / z)
	if c.attacked_t > 0.0:
		n.draw_circle(center + Vector2(0, -s - 3.0 / z), 2.0 / z, Color8(255, 120, 40))


static func _ellipse(n: Node2D, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	n.draw_colored_polygon(pts, col)


# --- Bewegtes ------------------------------------------------------------------------------------

func _draw_sprite(n: Node2D, at: Dictionary, name: String, pos: Vector2, heading: Vector2, k: float,
		mod := Color.WHITE, frame := 0, extra_rot := 0.0) -> void:
	var r: Rect2 = at["rects"][name][frame]
	var size := r.size * k
	if bool(at["rot"][name]):
		n.draw_set_transform(pos, heading.angle() + extra_rot, Vector2.ONE)
		n.draw_texture_rect_region(at["tex"], Rect2(-size * 0.5, size), r, mod)
	else:
		n.draw_set_transform(pos, extra_rot, Vector2.ONE)
		if heading.x < 0.0:
			n.draw_texture_rect_region(at["tex"], Rect2(Vector2(size.x * 0.5, -size.y * 0.5), Vector2(-size.x, size.y)), r, mod)
		else:
			n.draw_texture_rect_region(at["tex"], Rect2(-size * 0.5, size), r, mod)


func _draw_dynamic(n: Node2D) -> void:
	if world == null:
		return
	var t_prof := Time.get_ticks_usec()
	var vr := visible_rect()
	var k := unit_scale()
	if far():
		_draw_dots(n, vr)
	else:
		_draw_city_life(n, vr)
		var t1 := Time.get_ticks_usec()
		prof["leben"] = t1 - t_prof
		_draw_vehicles(n, vr, k)
		var t2 := Time.get_ticks_usec()
		prof["fahrzeuge"] = t2 - t1
		_draw_units(n, vr, k)
		prof["einheiten"] = Time.get_ticks_usec() - t2
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var t3 := Time.get_ticks_usec()
	_draw_fx(n, vr, k)
	_draw_booms(n, vr, k)
	_draw_disasters(n, vr)
	prof["effekte"] = Time.get_ticks_usec() - t3
	# brennende Städte
	for c: SGWorld.City in world.cities.values():
		if c.attacked_t > 0.0:
			var cp := c.center() * T
			if vr.has_point(cp):
				_fire(n, cp, 1.0 + c.level * 0.3, c.id)
	prof["bewegtes"] = Time.get_ticks_usec() - t_prof


## Weiter Blick: Einheiten als Punkte in Volksfarbe
func _draw_dots(n: Node2D, vr: Rect2) -> void:
	var z := cam.zoom.x
	var s := 2.0 / z
	var o := 1.0 / z
	for u in world.units:
		if not u.alive:
			continue
		var p := u.pos * T
		if not vr.has_point(p):
			continue
		var col: Color = world.factions[u.fac].color
		var big := (SGDefs.u_flags(u.type) & SGDefs.F_HEAVY) != 0
		var ss := s * (1.6 if big else 1.0)
		n.draw_rect(Rect2(p - Vector2(ss, ss) * 0.5 - Vector2(o, o), Vector2(ss + o * 2.0, ss + o * 2.0)), Color(0, 0, 0, 0.8))
		n.draw_rect(Rect2(p - Vector2(ss, ss) * 0.5, Vector2(ss, ss)), col.lerp(Color.WHITE, 0.25) if u.domain == SGDefs.D_AIR else col)
	for v in world.vehicles:
		var p := v.pos * T
		if vr.has_point(p):
			n.draw_rect(Rect2(p - Vector2(o, o), Vector2(o * 2.0, o * 2.0)), Color(world.factions[v.fac].color, 0.7))


## Rauch aus Schloten, Blasen über Unterwasserstädten
func _draw_city_life(n: Node2D, vr: Rect2) -> void:
	if cam.zoom.x < 0.8:
		return
	for c: SGWorld.City in world.cities.values():
		var center := c.center() * T
		if not vr.has_point(center):
			continue
		var kind := world.factions[c.fac].kind
		var lay: Array = _layouts.get(c.id, [0, 0, false, []])[3]
		if c.water:
			for i in 4:
				var ph := fmod(time * 0.5 + i * 0.27 + c.id * 0.13, 1.0)
				var bp := center + Vector2(sin(i * 2.3 + c.id) * 10.0, 4.0 - ph * 22.0)
				n.draw_arc(bp, 0.8 + ph * 1.2, 0.0, TAU, 8, Color(0.9, 1.0, 1.0, 0.6 * (1.0 - ph)), 0.6)
			continue
		var at := atlas_of(c.fac)
		for e: Array in lay:
			var name := str(e[0])
			if not SGArt.SMOKE.has(name):
				continue
			var r: Rect2 = at["rects"][name][0]
			var base: Vector2 = center + e[1] - Vector2(r.size.x * 0.5, r.size.y)
			for sp: Vector2 in SGArt.SMOKE[name]:
				_smoke(n, base.round() + sp + Vector2(0.5, 0), c.id * 7 + int(sp.x), 1.0)
		if kind == SGDefs.K_STONE and c.level >= 2:
			# Glut der Schmieden
			var g := 0.5 + 0.5 * sin(time * 3.0 + c.id)
			n.draw_circle(center + Vector2(0, -2), 3.0 + g, Color(1.0, 0.45, 0.1, 0.08 + 0.06 * g))


func _smoke(n: Node2D, p: Vector2, seed_v: int, size: float) -> void:
	for i in 3:
		var ph := fmod(time * 0.45 + i / 3.0 + seed_v * 0.071, 1.0)
		var q := p + Vector2(sin(ph * 5.0 + seed_v) * 1.5 + ph * 4.0, -ph * 12.0) * size
		var r := (1.0 + ph * 2.6) * size
		n.draw_circle(q, r, Color(0.78, 0.76, 0.74, 0.5 * (1.0 - ph)))


func _draw_vehicles(n: Node2D, vr: Rect2, k: float) -> void:
	for v in world.vehicles:
		var tp := v.prev.lerp(v.pos, world.alpha_of(v.upd_t))
		var p := tp * T
		if not vr.has_point(p):
			continue
		var at := atlas_of(v.fac)
		var name := SGArt.vehicle_sprite(v.kind, v.rkind)
		var fr := _frame(6.0, v.route)
		var kk := k * 0.85
		match v.rkind:
			SGDefs.R_AIR:
				_draw_sprite(n, at, name, p + Vector2(3, 6) * k, v.heading, kk, Color(0, 0, 0, 0.25), fr)
				_draw_sprite(n, at, name, p, v.heading, kk, Color.WHITE, fr)
			SGDefs.R_SEA:
				_wake(n, p, v.heading, kk * 7.0)
				_draw_sprite(n, at, name, p, v.heading, kk, Color.WHITE, fr)
			_:
				# Zug: Lok und Wagen folgen der Strecke
				var r: SGWorld.Route = world.routes.get(v.route)
				var wn := SGArt.wagon_sprite(v.kind)
				if r != null and wn != "":
					var s_vis := v.s - v.dir * v.pos.distance_to(tp)
					var gap := 12.5 * kk / T
					for i in 3:
						var a: Array = r.at(s_vis - v.dir * gap * (i + 1))
						var hd: Vector2 = a[1] * float(v.dir)
						_draw_sprite(n, at, wn, a[0] * T, hd, kk, Color.WHITE, 0)
				_draw_sprite(n, at, name, p, v.heading, kk, Color.WHITE, fr)
				if v.kind == SGDefs.K_STEAM:
					_smoke(n, p + v.heading * 5.0 * kk - Vector2(0, 2), v.route, 0.8)


func _draw_units(n: Node2D, vr: Rect2, k: float) -> void:
	var fine := cam.zoom.x >= 1.0      # Kielwasser, Rauch und Lebensbalken nur bei näherem Blick
	# erst Boden und Wasser, dann Flieger mit Schatten
	for pass_i in 2:
		for u in world.units:
			if not u.alive:
				continue
			var air := u.domain == SGDefs.D_AIR
			if air != (pass_i == 1):
				continue
			var tp := u.prev.lerp(u.pos, world.alpha_of(u.upd_t))
			var p := tp * T
			if not vr.has_point(p):
				continue
			# Einheiten auf demselben Weg nicht genau übereinander zeichnen
			if u.rail < 0:
				p += FORM[u.id % FORM.size()] * (T * 0.55 if not air else T * 1.0)
			var at := atlas_of(u.fac)
			var name := SGArt.unit_sprite(u.type)
			var mod := Color.WHITE
			if u.stealth:
				mod.a = 0.45
			elif u.domain == SGDefs.D_SUB:
				mod = Color(0.75, 0.9, 1.0, 0.7)
			if u.flash > 0.0:
				mod = Color(1.8, 1.4, 1.3, mod.a)
			var moving := u.pos.distance_squared_to(u.prev) > 0.000001
			var fr := _frame(9.0 if air else 5.0, u.id) if moving or air else 0
			var kk := k * (1.1 if air else 1.0)
			if air:
				var sh := Vector2(4, 8) * k
				_draw_sprite(n, at, name, p + sh, u.heading, kk, Color(0, 0, 0, 0.26), fr)
				p.y += sin(time * 3.0 + u.id) * 0.7
			elif u.domain == SGDefs.D_SEA and moving and fine:
				_wake(n, p, u.heading, kk * 8.0)
			elif u.domain == SGDefs.D_SUB and moving and fine:
				n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				n.draw_arc(p - u.heading * kk * 6.0, 2.0 + fmod(time * 3.0 + u.id, 1.0) * 3.0, 0.0, TAU, 10, Color(1, 1, 1, 0.25), 0.6)
			# Panzerzug: zwei Wagen dahinter
			if u.rail >= 0:
				var r: SGWorld.Route = world.routes.get(u.rail)
				if r != null:
					var s_vis := u.rail_s - u.rail_dir * u.pos.distance_to(tp)
					var gap := 12.0 * kk / T
					for i in 2:
						var a: Array = r.at(s_vis - u.rail_dir * gap * (i + 1))
						_draw_sprite(n, at, "panzerwagen", a[0] * T, a[1] * float(u.rail_dir), kk, mod, 0)
			_draw_sprite(n, at, name, p, u.heading, kk, mod, fr)
			if not fine:
				continue
			if name in STEAMY and moving:
				var off := Vector2(-u.heading.x * 2.0, -8.0) * kk if not SGArt.SPR[name][1] else -u.heading * 6.0 * kk
				_smoke(n, p + off, u.id, 0.7)
			var mx := SGDefs.u_hp(u.type)
			if u.hp < mx * 0.95 and mx >= 80.0:
				n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				var wb := 12.0 * k
				var top := p + Vector2(-wb * 0.5, -11.0 * k)
				n.draw_rect(Rect2(top, Vector2(wb, 1.6 * k)), Color(0, 0, 0, 0.7))
				n.draw_rect(Rect2(top, Vector2(wb * u.hp / mx, 1.6 * k)), Color8(120, 230, 100))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Kielwasser: zwei Schaumlinien, die hinter dem Heck auseinanderlaufen
func _wake(n: Node2D, p: Vector2, heading: Vector2, ln: float) -> void:
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var back := -heading
	var side := heading.orthogonal()
	var stern := p + back * ln * 0.5
	var lines := PackedVector2Array()
	for sgn: float in [-1.0, 1.0]:
		lines.append(stern)
		lines.append(stern + back * ln * 1.2 + side * sgn * ln * 0.45)
	n.draw_multiline(lines, Color(0.92, 0.97, 1.0, 0.45), 1.0)
	var ph := fmod(time * 1.5, 1.0)
	n.draw_circle(stern + back * ln * ph, 0.9, Color(1, 1, 1, 0.5 * (1.0 - ph)))


func _draw_fx(n: Node2D, vr: Rect2, k: float) -> void:
	var lines := PackedVector2Array()
	var trails := PackedVector2Array()
	for e in world.fx:
		var a := e.a * T
		var b := e.b * T
		if not vr.has_point(a) and not vr.has_point(b):
			continue
		var t := clampf(e.t / e.dur, 0.0, 1.0)
		var p := a.lerp(b, t)
		# Mündungsfeuer
		if e.t < 0.07 and e.kind != SGDefs.P_BITE and e.kind != SGDefs.P_ARROW:
			var dir := (b - a).normalized()
			var fl := 1.0 - e.t / 0.07
			n.draw_circle(a + dir * 3.0, 2.2 * fl * k, Color(1.0, 0.95, 0.6, 0.9 * fl))
			n.draw_circle(a + dir * 4.5, 1.2 * fl * k, Color(1.0, 0.6, 0.2, 0.9 * fl))
		match e.kind:
			SGDefs.P_BULLET:
				var d := (b - a).normalized() * 3.0
				lines.append(p - d)
				lines.append(p)
			SGDefs.P_SHELL:
				var lift := sin(t * PI) * a.distance_to(b) * 0.2
				var q := p - Vector2(0, lift)
				var q0 := a.lerp(b, maxf(0.0, t - 0.12)) - Vector2(0, sin(maxf(0.0, t - 0.12) * PI) * a.distance_to(b) * 0.2)
				trails.append(q0)
				trails.append(q)
				n.draw_circle(q, 1.5, Color8(255, 210, 120))
			SGDefs.P_LAVA:
				var q := p - Vector2(0, sin(t * PI) * a.distance_to(b) * 0.28)
				n.draw_circle(q, 3.2, Color(1.0, 0.4, 0.1, 0.35))
				n.draw_circle(q, 2.0, Color8(255, 110, 30))
				n.draw_circle(q, 1.0, Color8(255, 236, 140))
			SGDefs.P_MISSILE:
				trails.append(a.lerp(b, maxf(0.0, t - 0.3)))
				trails.append(p)
				n.draw_circle(p, 1.3, Color8(255, 255, 255))
				n.draw_circle(p - (b - a).normalized() * 1.5, 1.0, Color8(255, 160, 60))
			SGDefs.P_ARROW:
				var d := (b - a).normalized() * 3.5
				var q := p - Vector2(0, sin(t * PI) * a.distance_to(b) * 0.12)
				n.draw_line(q - d, q, Color8(120, 78, 36), 1.0)
				n.draw_rect(Rect2(q - Vector2(0.5, 0.5), Vector2(1, 1)), Color8(220, 220, 220))
			SGDefs.P_FIRE:
				var cone := a.lerp(b, 0.15 + t * 0.85)
				n.draw_line(a, cone, Color(1.0, 0.45, 0.1, 0.6 * (1.0 - t)), 6.0 * k)
				n.draw_line(a, a.lerp(cone, 0.75), Color(1.0, 0.8, 0.3, 0.8 * (1.0 - t)), 3.0 * k)
				n.draw_line(a, a.lerp(cone, 0.4), Color(1.0, 1.0, 0.8, 0.9 * (1.0 - t)), 1.5 * k)
			SGDefs.P_BITE:
				if t > 0.5:
					var r := 3.0 * (1.0 - t) * 2.0
					n.draw_arc(b, r + 1.0, -0.8, 0.8, 6, Color(1, 1, 1, 0.9), 1.0)
					n.draw_arc(b, r + 1.0, PI - 0.8, PI + 0.8, 6, Color(1, 1, 1, 0.9), 1.0)
					n.draw_circle(b, r * 0.6, Color(1.0, 0.25, 0.25, 0.8))
			SGDefs.P_BOLT:
				var m := a.lerp(b, 0.5) + (b - a).orthogonal().normalized() * 3.0 * sin(time * 40.0)
				n.draw_polyline(PackedVector2Array([a, m, b]), Color(0.6, 1.0, 1.0, 1.0 - t), 1.4)
			SGDefs.P_TORPEDO:
				for i in 4:
					var q := a.lerp(b, maxf(0.0, t - i * 0.07))
					n.draw_arc(q, 0.6 + i * 0.3, 0.0, TAU, 6, Color(1, 1, 1, 0.5 - i * 0.1), 0.6)
				n.draw_circle(p, 1.0, Color8(60, 60, 70))
	if not trails.is_empty():
		n.draw_multiline(trails, Color(0.85, 0.85, 0.85, 0.5), 1.2)
	if not lines.is_empty():
		n.draw_multiline(lines, Color8(255, 236, 150), 1.0)


func _draw_booms(n: Node2D, vr: Rect2, k: float) -> void:
	for b in world.booms:
		var p := b.pos * T
		if not vr.has_point(p):
			continue
		var life := SGWorld.boom_life(b.kind)
		var t := clampf(b.t / life, 0.0, 1.0)
		match b.kind:
			0:
				# Feuerball mit hellem Kern, Rauchring und fliegenden Trümmern
				var r := (2.5 + t * 8.0) * b.size
				n.draw_circle(p - Vector2(0, t * 4.0), r * 1.1, Color(0.3, 0.28, 0.26, 0.4 * (1.0 - t)))
				if t < 0.55:
					var f := t / 0.55
					n.draw_circle(p, r * 0.85, Color(1.0, 0.45 + f * 0.3, 0.12, 0.95 * (1.0 - f)))
					n.draw_circle(p, r * 0.45 * (1.0 - f), Color(1.0, 0.98, 0.8, 1.0 - f))
				for i in 6:
					var a := i * 1.047 + b.size * 3.1 + float(b.pos.x) * 7.0
					var d := Vector2(cos(a), sin(a) * 0.8) * (3.0 + t * 12.0) * b.size
					var q := p + d + Vector2(0, t * t * 10.0)
					n.draw_rect(Rect2(q, Vector2(1.2, 1.2)), Color(0.15, 0.12, 0.1, 1.0 - t))
			1:
				var top := p + Vector2(-8, -90)
				var mid := p + Vector2(6, -46)
				var low := p + Vector2(-4, -18)
				n.draw_polyline(PackedVector2Array([top, mid, low, p]), Color(0.7, 0.8, 1.0, 0.5 * (1.0 - t)), 5.0)
				n.draw_polyline(PackedVector2Array([top, mid, low, p]), Color(1.0, 1.0, 1.0, 1.0 - t), 2.0)
				n.draw_polyline(PackedVector2Array([mid, mid + Vector2(10, 12), mid + Vector2(12, 24)]), Color(0.9, 0.95, 1.0, 0.8 * (1.0 - t)), 1.2)
				n.draw_circle(p, 8.0 * (1.0 - t), Color(1, 1, 0.85, 0.6 * (1.0 - t)))
			2:
				for i in 6:
					var a := i * TAU / 6.0 + time
					var q := p + Vector2(cos(a), sin(a)) * (4.0 + t * 11.0) * b.size - Vector2(0, t * 14.0)
					n.draw_rect(Rect2(q, Vector2(2, 2)), Color(1.0, 0.92, 0.45, 1.0 - t))
				n.draw_circle(p - Vector2(0, t * 10.0), 3.0 * (1.0 - t) * b.size, Color(1.0, 0.95, 0.7, 0.5 * (1.0 - t)))
			3:
				for i in 5:
					var q := p + Vector2(sin(i * 1.7 + time * 2.0) * 8.0, -t * 16.0 - i * 3.0) * b.size
					n.draw_circle(q, 1.8, Color(0.6, 0.3, 0.85, 0.8 * (1.0 - t)))
					n.draw_circle(q + Vector2(3, 2), 1.0, Color(0.35, 0.8, 0.3, 0.7 * (1.0 - t)))
			4:
				n.draw_arc(p, (2.0 + t * 9.0) * b.size, 0.0, TAU, 16, Color(0.9, 0.97, 1.0, 0.8 * (1.0 - t)), 1.2)
				n.draw_arc(p, (1.0 + t * 5.0) * b.size, 0.0, TAU, 12, Color(0.9, 0.97, 1.0, 0.6 * (1.0 - t)), 1.0)
				for i in 4:
					var a := i * 1.57 + b.size
					var q := p + Vector2(cos(a), sin(a)) * t * 6.0 - Vector2(0, sin(t * PI) * 6.0)
					n.draw_rect(Rect2(q, Vector2(1, 1)), Color(1, 1, 1, 1.0 - t))
			5:
				n.draw_circle(p - Vector2(0, t * 20.0), (4.0 + t * 11.0) * b.size, Color(0.4, 0.36, 0.32, 0.35 * (1.0 - t)))
			6:
				# sinkendes Wrack: kippt, wird kleiner und blasser, Blasen und Ölfleck
				if b.sprite != "" and b.fac < world.factions.size():
					var at := atlas_of(b.fac)
					if at["rects"].has(b.sprite):
						var kk := unit_scale() * (1.0 - t * 0.45)
						n.draw_circle(p, (4.0 + t * 8.0) * b.size, Color(0.05, 0.08, 0.1, 0.25 * (1.0 - t)))
						_draw_sprite(n, at, b.sprite, p, b.heading, kk, Color(0.7, 0.7, 0.75, 1.0 - t), 0, t * 0.6)
						n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				for i in 3:
					var ph := fmod(t * 3.0 + i * 0.33, 1.0)
					var q := p + Vector2(sin(i * 2.1) * 4.0, -ph * 8.0)
					n.draw_arc(q, 0.8 + ph, 0.0, TAU, 8, Color(1, 1, 1, 0.6 * (1.0 - ph)), 0.6)
			7:
				# abstürzender Flieger: trudelt, Rauchfahne, Schatten läuft zusammen
				if b.sprite != "" and b.fac < world.factions.size():
					var at := atlas_of(b.fac)
					if at["rects"].has(b.sprite):
						var kk := unit_scale() * (1.0 - t * 0.5)
						var q := p + b.heading * t * 14.0 + Vector2(0, t * t * 10.0)
						for i in 4:
							var sq := q - b.heading * (i + 1) * 3.0 - Vector2(0, i * 1.5)
							n.draw_circle(sq, 1.5 + i * 0.8, Color(0.2, 0.2, 0.2, 0.45 * (1.0 - t)))
						n.draw_circle(q + Vector2(4, 8) * (1.0 - t), 3.0, Color(0, 0, 0, 0.2))
						_draw_sprite(n, at, b.sprite, q, b.heading, kk, Color(0.8, 0.6, 0.5, 1.0 - t * 0.6), 0, t * 9.0)
						n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
						if t > 0.85:
							n.draw_circle(q, 6.0 * b.size, Color(1.0, 0.6, 0.2, (1.0 - t) * 5.0))
			8:
				var r := (3.0 + t * 16.0) * b.size
				n.draw_arc(p, r, 0.0, TAU, 32, Color(1.0, 0.95, 0.8, 0.75 * (1.0 - t)), 2.0)
				n.draw_arc(p, r * 0.8, 0.0, TAU, 28, Color(0.6, 0.55, 0.5, 0.4 * (1.0 - t)), 1.0)
			9:
				_fire(n, p, b.size * (1.0 - t * 0.5), int(b.pos.x * 13.0))


## Feuer: flackernde Flammenpixel und eine Rauchsäule
func _fire(n: Node2D, p: Vector2, size: float, seed_v: int) -> void:
	for i in 6:
		var ph := fmod(time * 1.8 + i / 6.0 + seed_v * 0.13, 1.0)
		var fp := p + Vector2(sin(i * 2.3 + seed_v) * 7.0 * size, -ph * 9.0 * size)
		var c := Color8(255, 220, 90) if ph < 0.3 else (Color8(255, 140, 40) if ph < 0.65 else Color8(200, 60, 30))
		var s := (2.2 - ph * 1.4) * size
		n.draw_rect(Rect2(fp - Vector2(s, s) * 0.5, Vector2(s, s)), Color(c, 1.0 - ph * 0.6))
	for i in 3:
		var ph := fmod(time * 0.35 + i / 3.0 + seed_v * 0.07, 1.0)
		n.draw_circle(p + Vector2(ph * 6.0, -10.0 * size - ph * 22.0), (2.5 + ph * 5.0) * size, Color(0.2, 0.19, 0.18, 0.4 * (1.0 - ph)))


func _draw_disasters(n: Node2D, vr: Rect2) -> void:
	for s in world.storms:
		var p := s.pos * T
		var r := s.r * T
		var fade := clampf(s.life / 2.0, 0.0, 1.0) * clampf((18.0 - s.life) / 1.5, 0.0, 1.0)
		for i in 7:
			var off := Vector2(cos(i * 1.3 + time * 0.3), sin(i * 1.9 + time * 0.25)) * r * 0.38
			n.draw_circle(p + off, r * (0.5 + i * 0.06), Color(0.10, 0.11, 0.16, 0.14 * fade))
		var rain := PackedVector2Array()
		for i in 90:
			var hx := fmod(i * 37.3 + time * 20.0, r * 2.0) - r
			var hy := fmod(i * 53.1 + time * 150.0, r * 2.0) - r
			if hx * hx + hy * hy < r * r:
				var q := p + Vector2(hx, hy)
				rain.append(q)
				rain.append(q + Vector2(-2, 6))
		if not rain.is_empty():
			n.draw_multiline(rain, Color(0.7, 0.8, 1.0, 0.45 * fade), 1.0)
	for m in world.meteors:
		var p := m.pos * T
		var t := clampf(m.t / 1.3, 0.0, 1.0)
		var head := p + Vector2(200, -280) * (1.0 - t)
		var dir := Vector2(200, -280).normalized()
		n.draw_line(head + dir * 80.0, head, Color(1.0, 0.45, 0.15, 0.35), 10.0)
		n.draw_line(head + dir * 50.0, head, Color(1.0, 0.7, 0.3, 0.6), 6.0)
		n.draw_line(head + dir * 24.0, head, Color(1.0, 0.95, 0.75, 0.95), 3.0)
		n.draw_circle(head, 7.0, Color(1.0, 0.6, 0.2, 0.5))
		n.draw_circle(head, 4.5, Color8(255, 246, 220))
		for i in 5:
			var sp := head + dir * (10.0 + i * 9.0) + Vector2(sin(time * 20.0 + i) * 4.0, cos(time * 17.0 + i) * 4.0)
			n.draw_rect(Rect2(sp, Vector2(1.5, 1.5)), Color8(255, 200, 120))
		n.draw_arc(p, 34.0 * (1.0 - t) + 4.0, 0.0, TAU, 32, Color(1.0, 0.3, 0.2, 0.7), 1.5)


# --- Zeiger --------------------------------------------------------------------------------------

func _draw_cursor(n: Node2D) -> void:
	if world == null:
		return
	if highlight_fac >= 0 and highlight_fac < world.factions.size():
		var col: Color = world.factions[highlight_fac].color
		for c: SGWorld.City in world.cities.values():
			if c.fac == highlight_fac:
				n.draw_arc(c.center() * T, _city_radius(c) + 6.0, 0.0, TAU, 32, Color(col, 0.9), 2.0 / maxf(cam.zoom.x, 0.5))
	if cursor.x < 0:
		return
	var p := (Vector2(cursor) + Vector2(0.5, 0.5)) * T
	var pulse := 0.65 + 0.35 * sin(time * 6.0)
	var lw := maxf(1.0, 1.6 / cam.zoom.x)
	if brush > 0:
		n.draw_arc(p, (brush + 0.5) * T, 0.0, TAU, 48, Color(cursor_col, 0.8 * pulse), lw * 1.4)
	n.draw_rect(Rect2(Vector2(cursor) * T, Vector2(T, T)), Color(cursor_col, 0.9), false, lw)
	var arm := 5.0 / cam.zoom.x
	n.draw_line(p + Vector2(-T * 0.5 - arm, 0), p + Vector2(-T * 0.5, 0), Color(cursor_col, 0.9), lw)
	n.draw_line(p + Vector2(T * 0.5, 0), p + Vector2(T * 0.5 + arm, 0), Color(cursor_col, 0.9), lw)
	n.draw_line(p + Vector2(0, -T * 0.5 - arm), p + Vector2(0, -T * 0.5), Color(cursor_col, 0.9), lw)
	n.draw_line(p + Vector2(0, T * 0.5), p + Vector2(0, T * 0.5 + arm), Color(cursor_col, 0.9), lw)
