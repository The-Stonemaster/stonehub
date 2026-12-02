class_name JPView
extends Node2D
## Zeichnet einen Lauf: Himmel, ferne Türme (Parallaxe), Fassaden, Plattformen, Gegner, Gegenstände, Figur,
## Trümmer, Nebel, Partikel; darüber Stromausfall, Blitz, Treffer-Rand.
## Normales Canvas-Zeichnen aus einem Atlas (kein MultiMesh, keine eigenen Shader).
## Interpoliert selbst zwischen den Physiktakten (Kamera, Figur, Plattformen, Gegner); alle Knoten sind von
## Godots Physik-Interpolation ausgenommen.

const D = preload("res://games/jumpocalypse/jp_defs.gd")
const T := 16

var run: JPRun
var world: Node2D
var fx_root: Node2D          ## Einblendungen in der Welt (Pixeltext)
var overlay: Node2D
var parts: Array[Dictionary] = []
var shake := 0.0
var hurt_flash := 0.0
var alpha := 1.0
var cam := 0.0               ## interpolierte Kamera-Oberkante
var _t := 0.0
var _label_cache := {}
var _offset_x := 0.0


func _ready() -> void:
	JPArt.ensure()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world = Node2D.new()
	world.scale = Vector2(D.ZOOM, D.ZOOM)
	world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.draw.connect(_draw_world)
	add_child(world)
	fx_root = Node2D.new()
	fx_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(fx_root)
	overlay = Node2D.new()
	overlay.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	_offset_x = (1280.0 - D.WORLD_W * D.ZOOM) * 0.5


func set_run(r: JPRun) -> void:
	run = r
	parts.clear()
	for c in fx_root.get_children():
		c.queue_free()
	cam = r.cam_top


func _process(delta: float) -> void:
	if run == null:
		return
	_t += delta
	alpha = Engine.get_physics_interpolation_fraction()
	cam = lerpf(run.prev_cam_top, run.cam_top, alpha)
	shake = maxf(shake - delta * 3.0, 0.0)
	hurt_flash = maxf(hurt_flash - delta * 2.5, 0.0)
	var sh := Vector2.ZERO
	if shake > 0.0:
		sh = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 3.0
	world.position = (Vector2(_offset_x, -cam * D.ZOOM) + sh).round()
	_update_parts(delta)
	_ambient(delta)
	world.queue_redraw()
	overlay.queue_redraw()


## Lage zwischen zwei Takten.
func ip(prev: Vector2, cur: Vector2) -> Vector2:
	return prev.lerp(cur, alpha)


func player_pos() -> Vector2:
	if run.snap_view:
		return run.pos
	return ip(run.prev_pos, run.pos)


func player_screen() -> Vector2:
	var p := player_pos() - Vector2(0.0, run.height * 0.5)
	return world.position + p * D.ZOOM


# --- Partikel und Einblendungen --------------------------------------------------------------

func burst(at: Vector2, n: int, color: Color, speed: float = 60.0, kind: String = "dot", life: float = 0.6, grav: float = 160.0) -> void:
	for i in n:
		var a := randf() * TAU
		parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * randf_range(0.3, 1.0) * speed + Vector2(0, -speed * 0.3),
			"life": life * randf_range(0.6, 1.0), "max": life, "c": color, "k": kind, "g": grav})


func popup(text: String, at: Vector2, color: Color, size_px: float = 1.0) -> void:
	var p := PixelText.new(text, size_px, color, PixelText.Align.CENTER)
	p.shadow_color = Color(0, 0, 0, 0.7)
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.position = at + Vector2(0, -6)
	fx_root.add_child(p)
	var tw := p.create_tween()
	tw.set_parallel()
	tw.tween_property(p, "position:y", p.position.y - 14.0, 0.9)
	tw.tween_property(p, "modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.chain().tween_callback(p.queue_free)


func _update_parts(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for q: Dictionary in parts:
		q["life"] -= dt
		if q["life"] <= 0.0:
			continue
		q["v"] += Vector2(0, q["g"]) * dt
		q["p"] += q["v"] * dt
		keep.append(q)
	parts = keep


## Hintergrund-Partikel: Blätter bei Böen, Blasen im Nebel, Raketenflamme.
func _ambient(dt: float) -> void:
	if run.over:
		return
	if run.ev == D.Ev.GUST and randf() < (0.5 if run.ev_phase == 1 else 1.0):
		var x := -4.0 if run.ev_dir > 0 else D.WORLD_W + 4.0
		parts.append({"p": Vector2(x, cam + randf_range(0, D.VIEW_H)), "v": Vector2(run.ev_dir * randf_range(160, 260), randf_range(-20, 20)),
			"life": 2.2, "max": 2.2, "c": Color8(120, 190, 90) if randf() < 0.6 else Color8(220, 220, 210), "k": "leaf" if randf() < 0.6 else "dot", "g": 0.0})
	if run.fog_y < cam + D.VIEW_H + 10.0 and randf() < 0.4:
		parts.append({"p": Vector2(randf_range(D.PLAY_L, D.PLAY_R), run.fog_y + randf_range(4, 30)), "v": Vector2(randf_range(-6, 6), randf_range(-18, -8)),
			"life": 1.2, "max": 1.2, "c": Color8(236, 250, 120), "k": "dot", "g": 0.0})
	if run.rocket_t > 0.0 or run.hovering:
		var pp := player_pos()
		parts.append({"p": pp + Vector2(randf_range(-3, 3), 0), "v": Vector2(randf_range(-15, 15), randf_range(60, 120)),
			"life": 0.35, "max": 0.35, "c": Color8(255, 200, 80) if randf() < 0.6 else Color8(255, 110, 50), "k": "dot", "g": 0.0})


# --- Welt zeichnen -------------------------------------------------------------------------------

func _spr(name: String, pos: Vector2, flip: bool = false, mod: Color = Color.WHITE) -> void:
	var r := JPArt.region(name)
	var dst := Rect2(pos.round(), r.size)
	if flip:
		dst.size.x = -dst.size.x
	world.draw_texture_rect_region(JPArt.atlas, dst, r, mod)


func _zone_colors(m: float) -> Array:
	var z := D.zone_index(m)
	var a: Dictionary = D.ZONES[z]
	if z + 1 < D.ZONES.size():
		var b: Dictionary = D.ZONES[z + 1]
		var k := clampf((m - (float(b["from"]) - 40.0)) / 40.0, 0.0, 1.0)
		return [(a["sky_top"] as Color).lerp(b["sky_top"], k), (a["sky_bottom"] as Color).lerp(b["sky_bottom"], k),
			(a["haze"] as Color).lerp(b["haze"], k), (a["tint"] as Color).lerp(b["tint"], k)]
	return [a["sky_top"], a["sky_bottom"], a["haze"], a["tint"]]


## Kachelbare Ebene mit Parallaxe f (0 = steht still auf dem Bild, 1 = bewegt sich mit der Welt).
func _layer(tex: Texture2D, f: float, x0: float, width: float, mod: Color, y_off: float = 0.0) -> void:
	var th := float(tex.get_height())
	var origin := cam * (1.0 - f) + y_off
	var start := origin + floorf((cam - origin) / th) * th
	world.draw_texture_rect(tex, Rect2(x0, start, width, D.VIEW_H + th), true, mod)


func _draw_world() -> void:
	if run == null:
		return
	var m := -cam / T + D.VIEW_H / T * 0.5
	m = maxf(m, 0.0)
	var zc := _zone_colors(m)
	var view := Rect2(-_offset_x / D.ZOOM - 2.0, cam - 2.0, D.VIEW_W + 4.0, D.VIEW_H + 4.0)
	var haze: Color = zc[2]
	var tint: Color = zc[3]
	# Himmel
	world.draw_polygon(PackedVector2Array([view.position, Vector2(view.end.x, view.position.y), view.end, Vector2(view.position.x, view.end.y)]),
		PackedColorArray([zc[0], zc[0], zc[1], zc[1]]))
	var night := clampf((m - 760.0) / 140.0, 0.0, 1.0)
	if night > 0.0:
		_layer(JPArt.stars, 0.03, view.position.x, view.size.x, Color(1, 1, 1, night))
	# Quellwolken und ferne Skyline: stehen fast still und versinken beim Klettern langsam
	var sink := minf(m * 0.24, 420.0)
	var cloud_mod := Color(1, 1, 1).lerp(tint, 0.6)
	cloud_mod.a = 1.0 - night * 0.6
	var cw := float(JPArt.clouds.get_width())
	world.draw_texture_rect(JPArt.clouds, Rect2(view.position.x - fmod(_t * 2.5, cw), cam - 20.0 + sink * 0.55, view.size.x + cw, JPArt.clouds.get_height()), true, cloud_mod)
	var sky_a := 1.0 - clampf((m - 700.0) / 200.0, 0.0, 1.0)
	if sky_a > 0.0:
		var sw := float(JPArt.skyline.get_width())
		world.draw_texture_rect(JPArt.skyline, Rect2(view.position.x - 60.0, cam + 72.0 + sink, view.size.x + sw, JPArt.skyline.get_height()), true, Color(tint, sky_a))
	_haze(view, haze, 0.55, 0.25)
	# Hochhäuser in zwei Ebenen (Parallaxe), ferne stark im Dunst; über den Wolken blassen sie aus
	var tower_a := 1.0 - clampf((m - 950.0) / 200.0, 0.0, 0.8)
	_layer(JPArt.towers_far, 0.12, view.position.x - 40.0, view.size.x + 80.0, Color(tint, tower_a))
	_haze(view, haze, 0.58, 0.42)
	var cloud_a := clampf((m - 420.0) / 200.0, 0.0, 0.7)
	if cloud_a > 0.0:
		var low := Color(1, 1, 1).lerp(tint, 0.6)
		low.a = cloud_a
		_layer(JPArt.clouds, 0.2, view.position.x - fmod(_t * 6.0, cw), view.size.x + cw, low, 40.0)
	_layer(JPArt.towers_near, 0.3, view.position.x - 70.0, view.size.x + 140.0, Color(tint, tower_a))
	_haze(view, haze, 0.34, 0.24)
	# Straße mit Kanal
	if cam + D.VIEW_H > -60.0:
		_draw_street()
	# Fassaden links und rechts
	var fac := tint.darkened(night * 0.3)
	_layer(JPArt.facade_l, 1.0, D.PLAY_L - 40.0, 40.0, fac)
	_layer(JPArt.facade_r, 1.0, D.PLAY_R, 40.0, fac)
	world.draw_rect(Rect2(D.PLAY_L - 1.0, view.position.y, 1.0, view.size.y), Color(0, 0, 0, 0.25))
	world.draw_rect(Rect2(D.PLAY_R, view.position.y, 1.0, view.size.y), Color(0, 0, 0, 0.25))
	_draw_markers()
	_draw_platforms()
	_draw_objects()
	_draw_foes()
	_draw_player()
	_draw_debris()
	_draw_parts()
	_draw_fog()


## Dunst (Luftperspektive): Farbe des Horizonts, oben schwächer, unten stärker.
func _haze(view: Rect2, c: Color, a_bottom: float, a_top: float) -> void:
	var top := Color(c, a_top)
	var bot := Color(c, a_bottom)
	world.draw_polygon(PackedVector2Array([view.position, Vector2(view.end.x, view.position.y), view.end, Vector2(view.position.x, view.end.y)]),
		PackedColorArray([top, top, bot, bot]))


func _draw_street() -> void:
	var x0 := -_offset_x / D.ZOOM - 4.0
	var w := D.WORLD_W + _offset_x / D.ZOOM * 2.0 + 8.0
	# Kanal mit Lichtreflexen
	world.draw_rect(Rect2(x0, 14, w, 120), Color8(52, 132, 206))
	world.draw_rect(Rect2(x0, 16, w, 6), Color8(84, 162, 226))
	for i in 7:
		var yy := 24.0 + i * 8.0
		var off := fmod(_t * (6.0 + i), 40.0)
		for xx in range(int(x0) - 40, int(x0 + w), 40):
			world.draw_rect(Rect2(xx + off + (i % 2) * 17.0, yy, 9.0 - i * 0.6, 1), Color8(170, 220, 250, 200))
	# Uferkante und Pflaster
	world.draw_rect(Rect2(x0, 10, w, 4), Color8(176, 168, 152))
	world.draw_rect(Rect2(x0, 13, w, 1), Color8(120, 110, 96))
	world.draw_rect(Rect2(x0, 0, w, 10), Color8(224, 216, 200))
	world.draw_rect(Rect2(x0, 5, w, 1), Color8(190, 180, 164))
	for xx in range(int(x0), int(x0 + w), 10):
		world.draw_rect(Rect2(xx, 0, 1, 10), Color8(190, 180, 164))
		if (xx / 10) % 3 == 0:
			world.draw_rect(Rect2(xx + 1, 4, 3, 2), Color8(96, 176, 80))
			world.draw_rect(Rect2(xx + 2, 3, 1, 1), Color8(140, 210, 96))
	# Wäscheleine zwischen den Laternen
	var a := Vector2(56, -44)
	var b := Vector2(360, -44)
	var pts := PackedVector2Array()
	for i in 21:
		var k := i / 20.0
		pts.append(a.lerp(b, k) + Vector2(0, sin(k * PI) * 6.0))
	world.draw_polyline(pts, Color8(90, 90, 96), 1.0)
	var sway := sin(_t * 1.3) * 0.6
	for c: Array in [["jacke", 0.22], ["shirt", 0.3], ["shirt_blau", 0.62], ["jeans", 0.7]]:
		var k: float = c[1]
		var p := a.lerp(b, k) + Vector2(0, sin(k * PI) * 6.0)
		_spr("laundry_" + String(c[0]), p + Vector2(-7 + sway, -1))
	_spr("lamp", Vector2(48, -48))
	_spr("lamp", Vector2(356, -48), true)
	_spr("car", Vector2(120, -18))
	_spr("bush", Vector2(250, -14))
	_spr("bush", Vector2(300, -14), true)
	_spr("bush", Vector2(36, -12))


func _label(text: String) -> ImageTexture:
	if not _label_cache.has(text):
		_label_cache[text] = ImageTexture.create_from_image(PixelFont.make_image(text))
	return _label_cache[text]


## Höhenmarken: alle 50 m Schild auf der linken Fassade, alle 100 m eine Linie quer über das Feld.
func _draw_markers() -> void:
	var top_m := int(floorf(-(cam + D.VIEW_H) / T / 50.0)) * 50
	var m := maxi(top_m, 50)
	while float(-m * T) > cam - 20.0:
		var y := float(-m * T)
		if y < cam + D.VIEW_H + 20.0:
			var tex := _label("%dM" % m)
			var w := float(tex.get_width()) + 6.0
			world.draw_rect(Rect2(D.PLAY_L - w - 3.0, y - 6.0, w, 11.0), Color8(46, 120, 76))
			world.draw_rect(Rect2(D.PLAY_L - w - 2.0, y - 5.0, w - 2.0, 9.0), Color8(58, 150, 94))
			world.draw_texture_rect(tex, Rect2(D.PLAY_L - w, y - 4.0, tex.get_width(), tex.get_height()), false, Color8(234, 243, 236))
			if m % 100 == 0:
				for x in range(int(D.PLAY_L), int(D.PLAY_R), 8):
					world.draw_rect(Rect2(x, y, 4, 1), Color(1, 1, 1, 0.12))
		m += 50


func _plat_prefix(t: int) -> String:
	match t:
		D.Plat.STEEL:
			return "steel"
		D.Plat.BALCONY:
			return "balcony"
		D.Plat.CRUMBLE:
			return "crumble"
		D.Plat.SCAFFOLD:
			return "scaffold"
		D.Plat.HOOK:
			return "hook"
		D.Plat.LIFT:
			return "lift"
		D.Plat.VINE:
			return "vine"
		D.Plat.RESCUE:
			return "rescue"
	return "steel"


func _draw_platforms() -> void:
	for p: Dictionary in run.platforms:
		var t: int = p["type"]
		if t == D.Plat.GROUND:
			continue
		var pp := ip(Vector2(p["px"], p["py"]), Vector2(p["x"], p["y"]))
		if pp.y < cam - 30.0 or pp.y > cam + D.VIEW_H + 20.0:
			continue
		var n := int(p["w"] / T)
		var mod := Color.WHITE
		var off := Vector2.ZERO
		var pre := _plat_prefix(t)
		match t:
			D.Plat.CRUMBLE:
				if p["state"] == 1:
					off.x = sin(_t * 90.0) * 1.0
				elif p["state"] == 2:
					mod.a = clampf(1.0 - p["fall_v"] / 420.0, 0.2, 1.0)
			D.Plat.RESCUE:
				if p["state"] == 0 and p["life"] < 2.0 and int(_t * 8.0) % 2 == 0:
					mod.a = 0.5
				elif p["state"] >= 1:
					off.x = sin(_t * 90.0)
			D.Plat.HOOK:
				var cx: float = pp.x + p["w"] * 0.5
				world.draw_line(Vector2(cx, cam - 4.0), Vector2(cx, pp.y - 10.0), Color8(60, 60, 70), 1.0)
				_spr("hook_top", Vector2(cx - 4.0, pp.y - 11.0))
			D.Plat.LIFT:
				for x in [pp.x + 1.0, pp.x + p["w"] - 1.0]:
					world.draw_line(Vector2(x, cam - 4.0), Vector2(x, pp.y - 12.0), Color8(60, 60, 70), 1.0)
				for i in n:
					_spr("cage", pp + Vector2(i * T, -12.0), false, Color(1, 1, 1, 0.8))
			D.Plat.VINE:
				var vs := run.vine_state(p)
				if vs == 1:
					mod = Color8(200, 160, 90) if int(_t * 12.0) % 2 == 0 else Color8(170, 120, 70)
				elif vs == 2:
					_spr("vine_stub", pp + Vector2(-3, -2))
					_spr("vine_stub", pp + Vector2(p["w"] - 5.0, -2))
					continue
				elif vs == 3:
					var k := clampf((p["t"] - (D.VINE_ON + D.VINE_WARN + D.VINE_OFF)) / D.VINE_GROW, 0.0, 1.0)
					var half := int(ceilf(n * 0.5 * k))
					for i in n:
						if i < half or i >= n - half:
							_spr("vine_" + _part(i, n), pp + Vector2(i * T, -2.0), false, Color(1, 1, 1, 0.7))
					continue
			D.Plat.BALCONY:
				for i in n:
					_spr("rail_" + _part(i, n), pp + Vector2(i * T, -9.0))
		for i in n:
			_spr(pre + "_" + _part(i, n), pp + off + Vector2(i * T, -2.0), false, mod)


func _part(i: int, n: int) -> String:
	if i == 0:
		return "l"
	if i == n - 1:
		return "r"
	return "m"


func _draw_objects() -> void:
	for s: Dictionary in run.springs:
		var sp: Dictionary = s["plat"]
		var pp := ip(Vector2(sp["px"], sp["py"]), Vector2(sp["x"], sp["y"]))
		_spr("mattress_1" if s["squash"] > 0.0 else "mattress_0", Vector2(pp.x + s["offx"], pp.y - 8.0))
	for c: Dictionary in run.crates:
		var bump: float = c["bump"]
		_spr("crate_1" if c["used"] else "crate_0", Vector2(c["x"], c["y"] - sin(bump / 0.18 * PI) * 3.0))
	for it: Dictionary in run.pickups:
		var p := ip(Vector2(it["px"], it["py"]), Vector2(it["x"], it["y"]))
		var k: int = it["kind"]
		var tt: float = it["t"]
		if k == D.Item.CAP:
			_spr("cap_%d" % (int(tt * 8.0) % 4), p - Vector2(6, 6))
		else:
			var names := ["", "item_can", "item_boots", "item_rocket", "item_mask", "item_lid"]
			var bob := sin(tt * 3.0) * 1.5
			world.draw_circle(p + Vector2(0, bob), 8.0, Color(1, 1, 0.7, 0.16 + 0.08 * sin(tt * 5.0)))
			_spr(names[k], p - Vector2(6, 6 - bob))


func _draw_foes() -> void:
	for f: Dictionary in run.foes:
		var p := ip(Vector2(f["px"], f["py"]), Vector2(f["x"], f["y"]))
		var anim: float = f["anim"]
		var mod := Color(1, 1, 1, 1.0 - clampf(f["dead_t"] / 1.0, 0.0, 1.0)) if f["dead"] else Color.WHITE
		match int(f["kind"]):
			D.Foe.MUTANT:
				var fr := 2 if f["dead"] else int(anim * 6.0) % 2
				_spr("mutant_%d" % fr, p + Vector2(-1, -13), f["dir"] < 0, mod)
			D.Foe.THORN:
				_spr("thorn_%d" % (int(anim * 2.5) % 2), p + Vector2(-1, -11), false, mod)
			D.Foe.CROW:
				var fr2 := 2 if f["state"] == 1 else int(anim * 8.0) % 2
				var flip: bool = (f["vx"] < 0.0) if f["state"] == 1 else (f["dir"] < 0)
				_spr("crow_%d" % fr2, p - Vector2(8, 6), flip, mod)


func _draw_player() -> void:
	var p := player_pos()
	var id: String = run.chara["id"]
	var fr := "idle"
	if run.over:
		fr = "hurt"
	elif not run.on_ground:
		if run.invuln > D.HURT_INVULN - 0.4 and run.hits > 0 and run.vel.y < 0.0:
			fr = "hurt"
		elif run.vel.y < 0.0 or run.rocket_t > 0.0:
			fr = "jump"
		else:
			fr = "fall"
	elif run.skidding:
		fr = "skid"
	elif absf(run.vel.x) > 10.0:
		var cyc := ["run1", "run2", "run3", "run2"]
		fr = cyc[int(_t * (6.0 + absf(run.vel.x) / 14.0)) % 4]
	var mod := Color.WHITE
	if run.invuln > 0.0 and not run.over and int(_t * 14.0) % 2 == 0:
		mod.a = 0.35
	if run.rocket_t > 0.0:
		_spr("item_rocket", p + Vector2(-6 - run.facing * 3, -14), run.facing < 0)
	var flip := run.facing < 0
	_spr("%s_%s" % [id, fr], p + Vector2(-8, -16), flip, mod)
	if run.shield and not run.over:
		world.draw_arc(p + Vector2(0, -run.height * 0.5), 11.0, 0.0, TAU, 20, Color(0.75, 0.85, 0.95, 0.55 + 0.2 * sin(_t * 6.0)), 1.0)
	if run.mask_t > 0.0 and not run.over:
		_spr("item_mask", p + Vector2(-6, -27), false, Color(1, 1, 1, 0.8))
	if run.boots_t > 0.0 and not run.over:
		world.draw_rect(Rect2(p.x - 5, p.y - 1, 10, 1), Color(0.5, 0.85, 1.0, 0.8))


func _draw_debris() -> void:
	for b: Dictionary in run.debris:
		match int(b["state"]):
			1:
				if int(_t * 10.0) % 2 == 0:
					_spr("warn", Vector2(b["x"] - 6.0, cam + 4.0))
				world.draw_rect(Rect2(b["x"] - 0.5, cam + 16.0, 1.0, D.VIEW_H), Color(1.0, 0.85, 0.2, 0.10))
			2:
				var p := ip(Vector2(b["px"], b["py"]), Vector2(b["x"], b["y"]))
				var r := JPArt.region("debris_%d" % b["shape"])
				world.draw_set_transform(p.round(), b["rot"], Vector2.ONE)
				world.draw_texture_rect_region(JPArt.atlas, Rect2(-7, -7, 14, 14), r)
				world.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_parts() -> void:
	for q: Dictionary in parts:
		var c: Color = q["c"]
		c.a *= clampf(q["life"] / (q["max"] * 0.5), 0.0, 1.0)
		var r := JPArt.region(q["k"])
		world.draw_texture_rect_region(JPArt.atlas, Rect2((q["p"] as Vector2).round(), r.size), r, c)


func _draw_fog() -> void:
	var fy := lerpf(run.prev_fog_y, run.fog_y, alpha)
	var bottom := cam + D.VIEW_H + 10.0
	if fy > bottom:
		return
	var top := PackedVector2Array()
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var x0 := -_offset_x / D.ZOOM - 4.0
	var x1 := D.WORLD_W + _offset_x / D.ZOOM + 4.0
	var x := x0
	while x <= x1 + 0.1:
		top.append(Vector2(x, fy + sin(x * 0.05 + _t * 2.0) * 2.5 + sin(x * 0.13 - _t * 3.0) * 1.5))
		x += 8.0
	var c_top := Color(0.82, 0.90, 0.28, 0.55)
	var c_bot := Color(0.40, 0.46, 0.12, 0.9)
	for v: Vector2 in top:
		pts.append(v)
		cols.append(c_top)
	pts.append(Vector2(x1, bottom))
	cols.append(c_bot)
	pts.append(Vector2(x0, bottom))
	cols.append(c_bot)
	world.draw_polygon(pts, cols)
	world.draw_polyline(top, Color(0.96, 1.0, 0.58, 0.95), 1.0)


# --- Überlagerung (Bildschirm) --------------------------------------------------------------------

func _draw_overlay() -> void:
	if run == null:
		return
	var d := run.dark
	if run.ev == D.Ev.BLACKOUT and run.ev_phase == 1:
		d = 0.6 if int(_t * 15.0) % 3 == 0 else 0.0
	if d > 0.0:
		var c := player_screen()
		var rad := D.LIGHT_R * D.ZOOM * (1.0 + 0.04 * sin(_t * 9.0))
		var size := rad * 2.6
		var r := Rect2(c - Vector2(size, size) * 0.5, Vector2(size, size))
		var black := Color(0.01, 0.01, 0.03, 0.96 * d)
		overlay.draw_texture_rect(JPArt.light_hole, r, false, Color(1, 1, 1, d))
		overlay.draw_rect(Rect2(-10, -10, 1300, r.position.y + 10), black)
		overlay.draw_rect(Rect2(-10, r.end.y, 1300, 820 - r.end.y), black)
		overlay.draw_rect(Rect2(-10, r.position.y, r.position.x + 10, r.size.y), black)
		overlay.draw_rect(Rect2(r.end.x, r.position.y, 1290 - r.end.x, r.size.y), black)
	if run.flash > 0.0:
		overlay.draw_rect(Rect2(0, 0, 1280, 800), Color(0.85, 0.9, 1.0, run.flash / 0.18 * 0.55))
	if hurt_flash > 0.0:
		var hc := Color(0.9, 0.1, 0.1, hurt_flash * 0.45)
		overlay.draw_rect(Rect2(0, 0, 1280, 24), hc)
		overlay.draw_rect(Rect2(0, 776, 1280, 24), hc)
		overlay.draw_rect(Rect2(0, 24, 24, 752), hc)
		overlay.draw_rect(Rect2(1256, 24, 24, 752), hc)
	if run.in_fog() and not run.over:
		overlay.draw_rect(Rect2(0, 0, 1280, 800), Color(0.75, 0.82, 0.2, 0.14 + 0.05 * sin(_t * 6.0)))


# --- Reaktion auf Ereignisse des Laufs ------------------------------------------------------------

func on_event(e: Dictionary) -> void:
	var at := Vector2(e.get("x", run.pos.x), e.get("y", run.pos.y))
	match String(e["t"]):
		"land":
			burst(at, 4, Color8(200, 190, 170), 30.0, "dot", 0.35, 60.0)
		"stomp":
			burst(at + Vector2(6, -6), 10, Color8(140, 190, 110), 70.0)
			var chain: int = e["chain"]
			popup("+%d" % e["pts"] + (" ×%d" % chain if chain > 1 else ""), at + Vector2(6, -10), Color8(255, 226, 120))
			shake = maxf(shake, 0.3)
		"hurt", "fog_hurt":
			hurt_flash = 1.0
			shake = maxf(shake, 0.8)
			burst(at + Vector2(0, -8), 8, Color8(255, 90, 80), 60.0)
		"shield":
			burst(at + Vector2(0, -8), 12, Color8(200, 220, 240), 80.0)
			popup("Deckel!", at + Vector2(0, -16), Color8(200, 220, 240))
		"fall":
			hurt_flash = 1.0
		"respawn":
			burst(at + Vector2(0, -8), 14, Color8(120, 208, 140), 50.0, "dot", 0.7, 0.0)
		"crumble", "crumble_start":
			burst(at, 6, Color8(170, 160, 150), 40.0, "dot", 0.6, 200.0)
		"vine_off":
			burst(at, 8, Color8(110, 160, 70), 30.0, "leaf", 0.8, 80.0)
		"pickup":
			var k: int = e["item"]
			if k == D.Item.CAP:
				burst(at, 4, Color8(255, 220, 90), 40.0, "dot", 0.4, 0.0)
			else:
				burst(at, 14, Color8(255, 240, 160), 70.0, "dot", 0.6, 0.0)
				popup(D.ITEM_NAMES[k], at + Vector2(0, -8), Color8(255, 240, 180))
		"crate_caps":
			popup("+5 Kronkorken", at + Vector2(0, -6), Color8(255, 220, 90))
			burst(at, 8, Color8(255, 220, 90), 50.0)
		"crate_item":
			burst(at, 6, Color8(230, 200, 150), 40.0)
		"spring":
			burst(at, 5, Color8(220, 210, 190), 40.0, "dot", 0.4, 60.0)
		"debris_fall":
			pass
		"milestone":
			popup("%d M!" % e["m"], player_pos() + Vector2(0, -22), Color8(120, 208, 140), 1.5)
		"death":
			shake = 1.2
			hurt_flash = 1.0
			burst(at + Vector2(0, -8), 20, Color8(255, 120, 100), 90.0)
		"thunder":
			shake = maxf(shake, 0.4)
