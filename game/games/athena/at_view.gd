class_name ATView
extends Node2D
## Athena – Darstellung der Spielwelt (Faktor 4, unter der Anzeige).
## Der Raum wird je Zustand einmal zu zwei Bildern zusammengesetzt (zwei Animationsbilder für Wasser,
## Strom, Fackeln, Sperren) und als eine Textur gezeichnet; darüber je Bild nur die Figuren, Geschosse,
## Effekte und Laser – wenige Zeichenbefehle. Bewegungen werden zwischen den Physiktakten interpoliert.

const S := ATDefs.SCALE
const T := ATDefs.TILE
const TALL := "#TRHWDFYr|wNtUSAILEZ\"o%kBC"
const OUTDOOR := ["dorf", "wald", "hochland", "ruine"]

var game: ATGame
var show_player := true
var y_offset := float(ATDefs.HUD_H) * ATDefs.SCALE   ## Titelbild: mittig
var _tex: Array[ImageTexture] = [null, null]
var _prev_tex: Array[ImageTexture] = [null, null]
var _built_room := ""
var _built_version := -1
var _parts: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _anim := 0.0
var _shake := Vector2.ZERO
var _room_img: Image
var _imgs: Array[Image] = []
var _animated := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = Vector2(0, ATDefs.HUD_H * S)
	ATArt.ensure()


func set_game(g: ATGame) -> void:
	game = g
	_built_room = ""
	_built_version = -1
	_parts.clear()
	_rings.clear()


func _process(delta: float) -> void:
	if game == null:
		return
	_anim += delta
	if game.room_id != _built_room or game.map_version != _built_version:
		if game.room_id != _built_room and game.mode == "scroll":
			_prev_tex = _tex.duplicate()
		if game.room_id == _built_room and not game.dirty_full and not game.dirty.is_empty() and _imgs.size() == 2:
			_patch_room()
		else:
			_build_room()
	_update_parts(delta)
	if game.shake_t > 0.0:
		_shake = Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5)) * S
	else:
		_shake = Vector2.ZERO
	position = Vector2(0, y_offset) + _shake
	queue_redraw()


func frac() -> float:
	return Engine.get_physics_interpolation_fraction() if game.mode == "play" else 1.0


func ip(prev: Vector2, cur: Vector2) -> Vector2:
	if prev.distance_to(cur) > 24.0:
		return cur
	return prev.lerp(cur, frac())


# =================================================================== Raumbild =================

func _build_room() -> void:
	_built_room = game.room_id
	_built_version = game.map_version
	game.dirty_full = false
	game.dirty.clear()
	_animated = false
	for row: String in game.map:
		for ch in row:
			if ch in "~XtGb":
				_animated = true
	_imgs.clear()
	for f in 2:
		if f == 1 and not _animated:
			_imgs.append(_imgs[0])
			_tex[1] = _tex[0]
			break
		var im := Image.create_empty(ATDefs.ROOM_W, ATDefs.ROOM_H, false, Image.FORMAT_RGBA8)
		im.fill(Color(0, 0, 0, 1))
		_room_img = im
		for ty in ATDefs.ROWS:
			for tx in ATDefs.COLS:
				_compose_tile(tx, ty, f)
		_shadows(Rect2i(0, 0, ATDefs.COLS, ATDefs.ROWS))
		_imgs.append(im)
		_tex[f] = ImageTexture.create_from_image(im)


## Nur geänderte Kacheln neu zusammensetzen (Gebüsch, Töpfe, Gruben)
func _patch_room() -> void:
	_built_version = game.map_version
	var cells := {}
	for t: Vector2i in game.dirty:
		cells[t] = true
		cells[t + Vector2i(0, 1)] = true
	game.dirty.clear()
	var frames := 2 if _animated else 1
	for f in frames:
		_room_img = _imgs[f]
		for t: Vector2i in cells:
			if t.x < 0 or t.y < 0 or t.x >= ATDefs.COLS or t.y >= ATDefs.ROWS:
				continue
			_room_img.fill_rect(Rect2i(t.x * T, t.y * T, T, T), Color(0, 0, 0, 1))
			_compose_tile(t.x, t.y, f)
			_shadows(Rect2i(t.x, t.y, 1, 1))
		_tex[f].update(_room_img)


func _put(name: String, tx: int, ty: int) -> void:
	if name == "":
		return
	var r := ATArt.r(name)
	var src := Rect2i(int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y))
	_room_img.blend_rect(ATArt.img, src, Vector2i(tx * T, ty * T))


func _hash(tx: int, ty: int, n: int) -> int:
	return absi((tx * 73856093) ^ (ty * 19349663) ^ (n * 83492791)) % 1000


func _theme() -> String:
	return String(game.meta.get("theme", "dorf"))


func _floor_name(tx: int, ty: int) -> String:
	var th := _theme()
	if th in OUTDOOR:
		return "out/grass_%d" % (_hash(tx, ty, 1) % 4)
	if th == "tempel":
		return "tempel/floor_%d" % (1 if _hash(tx, ty, 2) % 7 == 0 else 0)
	if th == "turm":
		return "turm/floor_%d" % (1 if _hash(tx, ty, 3) % 9 == 0 else 0)
	return "innen/floor"


func _compose_tile(tx: int, ty: int, f: int) -> void:
	var c := game.tile(tx, ty)
	var th := _theme()
	var outdoor := th in OUTDOOR
	var fl := _floor_name(tx, ty)
	var dname := th if th in ["tempel", "turm"] else "tempel"
	match c:
		".":
			_put(fl, tx, ty)
		",":
			if outdoor:
				_put("out/grass_%d" % ((_hash(tx, ty, 5) + 1) % 4), tx, ty)
			elif th == "tempel":
				_put("tempel/moss", tx, ty)
			elif th == "turm":
				_put("turm/circuit", tx, ty)
			else:
				_put("innen/rug", tx, ty)
		";":
			_put("out/flowers_%d" % (_hash(tx, ty, 6) % 2), tx, ty)
		"_":
			_put("out/path_%d" % (_hash(tx, ty, 7) % 2), tx, ty)
			_path_edges(tx, ty)
		":":
			_put("out/sand", tx, ty)
		"=":
			_put("out/bridge", tx, ty)
		"M":
			_put("ruin/floor_%d" % (_hash(tx, ty, 8) % 3), tx, ty)
		"X":
			_put("ruin/electric_%d" % f, tx, ty)
		"P":
			_put(fl if not outdoor else "out/path_0", tx, ty)
			_put(dname + ("/plate_down" if game.flags.has(String(game.meta.get("plate", ""))) else "/plate"), tx, ty)
		"O":
			_put(dname + "/pit", tx, ty)
			_pit_edges(tx, ty)
		"f":
			_put(dname + "/filled", tx, ty)
		"#":
			_wall(tx, ty, th)
		"T":
			_put("out/grass_%d" % (_hash(tx, ty, 1) % 4), tx, ty)
			_put("out/tree_%d" % (_hash(tx, ty, 9) % 2), tx, ty)
		"~":
			_water(tx, ty, f)
		"S":
			_put(fl, tx, ty)
			_put("out/sign" if outdoor else "tempel/tablet", tx, ty)
		"R":
			var up := game.tile(tx, ty - 1) == "R"
			var dn := game.tile(tx, ty + 1) == "R"
			_put("house/roof_top" if not up else ("house/roof_eave" if not dn else "house/roof"), tx, ty)
		"H":
			_put("house/wall", tx, ty)
		"W":
			_put("house/window", tx, ty)
		"D":
			_put("house/door", tx, ty)
		"F":
			_put(fl, tx, ty)
			_put("out/fence", tx, ty)
		"|":
			_put(fl if not outdoor else "ruin/floor_0", tx, ty)
			_put("ruin/pillar", tx, ty)
		"L":
			_put(fl if not outdoor else "ruin/floor_0", tx, ty)
			_put("ruin/laser", tx, ty)
		"E":
			var open := not game.flags.has(String(game.meta.get("eye", "")))
			if outdoor:
				_put("out/cliff_face_0", tx, ty)
				_put("tempel/eye" if open else "tempel/eye_closed", tx, ty)
			else:
				_put(dname + ("/eye" if open else "/eye_closed"), tx, ty)
		"Y":
			_put("ruin/tower_%d" % (_hash(tx, ty, 10) % 2), tx, ty)
		"Z":
			_put("ruin/towerdoor_open" if game.flags.has("turm_offen") else "ruin/towerdoor", tx, ty)
		"r":
			_put("ruin/wall_%d" % (_hash(tx, ty, 11) % 2), tx, ty)
		"w":
			_put(fl, tx, ty)
			_put("out/standing" if outdoor else (dname + "/statue"), tx, ty)
		"A":
			if th == "turm":
				_put(fl, tx, ty)
				_put("turm/core", tx, ty)
			else:
				_put(fl, tx, ty)
				_put("out/runestone" if th == "wald" else "out/altar", tx, ty)
		"C":
			_put(fl, tx, ty)
			if not game._chest_hidden(tx, ty):
				_put("obj/chest_open" if _chest_opened(tx, ty) else "obj/chest", tx, ty)
		"t":
			_put(fl, tx, ty)
			if th == "innen":
				_put("innen/fire", tx, ty)
			_put("obj/torch_%d" % f, tx, ty)
		"I":
			_put(fl, tx, ty)
			_put("innen/anvil" if game.room_id == "in_schmiede" and tx < 10 else "innen/table", tx, ty)
		"U":
			_put(fl, tx, ty)
			_put("innen/bed_low" if game.tile(tx, ty - 1) == "U" else "innen/bed", tx, ty)
		"N":
			_put(fl, tx, ty)
			_put("turm/rack" if th == "turm" else "innen/shelf", tx, ty)
		"Q":
			_put(fl, tx, ty)
			_put("innen/counter", tx, ty)
		"\"":
			_put("out/grass_%d" % (_hash(tx, ty, 1) % 4), tx, ty)
			_put("out/bush", tx, ty)
		"p":
			_put(fl, tx, ty)
			_put("obj/pot", tx, ty)
		"o":
			_put(fl, tx, ty)
			_put("out/boulder", tx, ty)
		"%":
			if game.door_open(tx, ty):
				_put(fl, tx, ty)
			else:
				_put(dname + "/cracked", tx, ty)
		"k", "B":
			if game.door_open(tx, ty):
				_put(fl, tx, ty)
			else:
				_put(dname + ("/lock" if c == "k" else "/bossdoor"), tx, ty)
		"G":
			var open2 := game.gate_open()
			if outdoor:
				_put("out/path_0", tx, ty)
				if not open2:
					_put("tempel/gate", tx, ty)
			elif th == "turm":
				_put(fl, tx, ty)
				if not open2:
					_put("turm/barrier_%d" % f, tx, ty)
			else:
				_put(fl, tx, ty)
				if not open2:
					_put("tempel/gate", tx, ty)
		"b":
			if game._bridge_open():
				_put("out/bridge", tx, ty)
			elif outdoor:
				_water(tx, ty, f)
			else:
				_put(dname + "/pit", tx, ty)
		"*":
			_put(fl, tx, ty)
		"^":
			_put(dname + "/stairs_up", tx, ty)
		"v":
			_put(dname + "/stairs_down", tx, ty)
		_:
			_put(fl, tx, ty)


func _chest_opened(tx: int, ty: int) -> bool:
	var chests: Dictionary = game.meta.get("chests", {})
	var key := "%d,%d" % [tx, ty]
	return chests.has(key) and game.opened.has(String(chests[key]["id"]))


func _is_wall_like(c: String) -> bool:
	return c in "#rY"


func _wall(tx: int, ty: int, th: String) -> void:
	var below := game.tile(tx, ty + 1)
	var face := not _is_wall_like(below) and ty < ATDefs.ROWS - 1
	var v := _hash(tx, ty, 12) % 2
	if th in OUTDOOR:
		_put("out/cliff_face_%d" % v if face else "out/cliff_top_%d" % v, tx, ty)
	elif th == "tempel":
		_put("tempel/wall_face_%d" % v if face else "tempel/wall_top_%d" % v, tx, ty)
	elif th == "turm":
		_put("turm/wall_face_%d" % v if face else "turm/wall_top_%d" % v, tx, ty)
	else:
		_put("innen/wall_face" if face else "innen/wall_top", tx, ty)


func _water(tx: int, ty: int, f: int) -> void:
	_put("out/water_%d" % f, tx, ty)
	var up := game.tile(tx, ty - 1)
	if not (up in "~b"):
		_room_img.fill_rect(Rect2i(tx * T, ty * T, T, 2), Color8(196, 228, 252))
		_room_img.fill_rect(Rect2i(tx * T, ty * T + 2, T, 1), Color8(110, 160, 230))
	for side in [-1, 1]:
		var n := game.tile(tx + side, ty)
		if not (n in "~b") and n != "#":
			var x := tx * T + (0 if side < 0 else T - 1)
			_room_img.fill_rect(Rect2i(x, ty * T, 1, T), Color8(160, 205, 245))


func _path_edges(tx: int, ty: int) -> void:
	var edge := Color8(178, 146, 92)
	var grass := [".", ",", ";", "\""]
	if game.tile(tx, ty - 1) in grass:
		_room_img.fill_rect(Rect2i(tx * T, ty * T, T, 1), edge)
	if game.tile(tx, ty + 1) in grass:
		_room_img.fill_rect(Rect2i(tx * T, ty * T + T - 1, T, 1), edge)
	if game.tile(tx - 1, ty) in grass:
		_room_img.fill_rect(Rect2i(tx * T, ty * T, 1, T), edge)
	if game.tile(tx + 1, ty) in grass:
		_room_img.fill_rect(Rect2i(tx * T + T - 1, ty * T, 1, T), edge)


func _pit_edges(tx: int, ty: int) -> void:
	var up := game.tile(tx, ty - 1)
	if up == "O" or up == "b" and not game._bridge_open():
		# Unter einer anderen Grube keine Kante: einfach schwarz
		_room_img.fill_rect(Rect2i(tx * T, ty * T, T, T), Color8(12, 14, 12) if _theme() != "turm" else Color8(6, 8, 16))


## Weicher Schatten unter hohen Kacheln (Wände, Bäume, Häuser)
func _shadows(area: Rect2i) -> void:
	for ty in range(maxi(1, area.position.y), area.end.y):
		for tx in range(area.position.x, area.end.x):
			var c := game.tile(tx, ty)
			if c in TALL or c in "~O":
				continue
			var up := game.tile(tx, ty - 1)
			if up in TALL and up != "\"":
				for y in 3:
					var a := 0.28 - y * 0.08
					for x in T:
						var px := tx * T + x
						var py := ty * T + y
						var col := _room_img.get_pixel(px, py)
						_room_img.set_pixel(px, py, col.lerp(Color(0.05, 0.05, 0.1, 1.0), a))


# =================================================================== Zeichnen =================

func _draw() -> void:
	if game == null or _tex[0] == null:
		return
	var f := int(_anim * 2.6) % 2
	var room_rect := Rect2(0, 0, ATDefs.ROOM_W, ATDefs.ROOM_H)
	if game.mode == "scroll" and not game.trans.is_empty():
		_draw_scroll(f)
		return
	draw_texture_rect(_tex[f], _sc(room_rect), false)
	_draw_overlay_tiles()
	_draw_entities()
	_draw_lasers()
	_draw_parts()
	_draw_rings()


func _sc(r: Rect2) -> Rect2:
	return Rect2(r.position * S, r.size * S)


func _spr(name: String, center_bottom: Vector2, mod: Color = Color.WHITE, scale_f: float = 1.0) -> void:
	var r := ATArt.r(name)
	var sz := r.size * scale_f
	var dst := Rect2(Vector2(center_bottom.x - sz.x * 0.5, center_bottom.y - sz.y), sz)
	draw_texture_rect_region(ATArt.tex, _sc(dst), r, mod)


func _spr_c(name: String, center: Vector2, mod: Color = Color.WHITE, scale_f: float = 1.0) -> void:
	var r := ATArt.r(name)
	var sz := r.size * scale_f
	draw_texture_rect_region(ATArt.tex, _sc(Rect2(center - sz * 0.5, sz)), r, mod)


func _draw_scroll(f: int) -> void:
	var t: float = clampf(float(game.trans["t"]), 0.0, 1.0)
	var e := t * t * (3.0 - 2.0 * t)
	var dv: Vector2i = ATWorld.DIRS[String(game.trans["dir"])]
	var size := Vector2(ATDefs.ROOM_W, ATDefs.ROOM_H)
	var d := Vector2(dv) * size
	var old_off := -d * e
	var new_off := d * (1.0 - e)
	if _prev_tex[f] != null:
		draw_texture_rect(_prev_tex[f], _sc(Rect2(old_off, size)), false)
	draw_texture_rect(_tex[f], _sc(Rect2(new_off, size)), false)
	var pf: Vector2 = game.trans["p_from"]
	var pt: Vector2 = (game.trans["p_to"] as Vector2) + d
	var p := pf.lerp(pt, e) + old_off
	_draw_player_at(p)


func _draw_overlay_tiles() -> void:
	# Kristallschalter
	for ty in ATDefs.ROWS:
		for tx in ATDefs.COLS:
			if game.tile(tx, ty) == "*":
				var lit := game.crystal_lit(tx, ty)
				var c := game.tile_center(tx, ty)
				_spr("turm/crystal_on" if lit else "turm/crystal_off", c + Vector2(0, 8))
				if lit:
					var rem: float = game.crystals.get("%d,%d" % [tx, ty], 99.0)
					if rem < 3.0 and int(_anim * 8.0) % 2 == 0:
						_spr("turm/crystal_off", c + Vector2(0, 8))
	# Turmtor: runde Vertiefung (leuchtet mit Kern)
	if game.room_id == "ow_4_0":
		var lit2 := game.flags.has("kern")
		_spr_c("ruin/socket_lit" if lit2 else "ruin/socket", Vector2(160, 3 * T + 6))
	# Athenas Kern (Hologramm über dem Sockel)
	if game.room_id == "a3_kammer":
		var y := 2 * T - 4 + sin(_anim * 1.6) * 2.0
		var a := 0.75 + 0.2 * sin(_anim * 3.0)
		_spr_c("spr/athena", Vector2(160, y), Color(1, 1, 1, a))


func _draw_entities() -> void:
	var list: Array = []
	for p in game.pickups:
		list.append({"y": (p["pos"] as Vector2).y, "k": "pick", "o": p})
	if not game.block.is_empty():
		list.append({"y": ip(game.block["prev"], game.block["pos"]).y + 8.0, "k": "block", "o": game.block})
	for n in game.npcs:
		list.append({"y": (n["pos"] as Vector2).y + 6.0, "k": "npc", "o": n})
	for e in game.enemies:
		list.append({"y": (e["pos"] as Vector2).y + 6.0, "k": "enemy", "o": e})
	if show_player:
		list.append({"y": ip(game.prev_pos, game.pos).y + 2.0, "k": "player", "o": null})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) < float(b["y"]))
	for it: Dictionary in list:
		match String(it["k"]):
			"pick":
				_draw_pickup(it["o"])
			"block":
				var bp := ip(game.block["prev"], game.block["pos"])
				_spr("spr/block", bp + Vector2(0, 8))
			"npc":
				_draw_npc(it["o"])
			"enemy":
				_draw_enemy(it["o"])
			"player":
				_draw_player_at(ip(game.prev_pos, game.pos))
	for s in game.shots:
		_draw_shot(s)


func _draw_pickup(p: Dictionary) -> void:
	var life: float = p["life"]
	if life < 2.0 and int(_anim * 10.0) % 2 == 0:
		return
	var pp: Vector2 = p["pos"]
	var bob := -absf(sin(float(p["t"]) * 5.0)) * 3.0 if float(p["t"]) < 0.6 else sin(_anim * 3.0) * 0.8
	_spr("spr/shadow", pp + Vector2(0, 4), Color(1, 1, 1, 0.6), 0.6)
	var name := "item/herz"
	match String(p["kind"]):
		"kristall":
			name = "item/kristall"
		"kiesel":
			name = "item/kiesel"
		"kiesel5":
			name = "item/kiesel5"
		"pfeile":
			name = "item/pfeile_klein"
	_spr(name, pp + Vector2(0, 3 + bob))


func _draw_npc(n: Dictionary) -> void:
	var p: Vector2 = n["pos"]
	_spr("spr/shadow", p + Vector2(0, 7))
	var bob := 0.0 if int(_anim * 1.5 + p.x) % 2 == 0 else -0.25
	_spr("spr/" + String(n["look"]), p + Vector2(0, 6 + bob))


func _draw_enemy(e: Dictionary) -> void:
	var p := ip(e["prev"], e["pos"])
	var type: String = e["type"]
	var mod := Color.WHITE
	if float(e["flash"]) > 0.0 and int(_anim * 30.0) % 2 == 0:
		mod = Color(2.4, 2.4, 2.4)
	var f := int(_anim * 6.0 + float(e["phase"])) % 2
	var stunned: bool = float(e["stun"]) > 0.0 or (type == "waechter" and e["state"] == "tired")
	match type:
		"schleim":
			_spr("spr/shadow", p + Vector2(0, 6), Color(1, 1, 1, 0.7))
			var hop: bool = e["state"] == "hop"
			var lift := -sin(clampf(1.0 - float(e["t"]) / 0.36, 0.0, 1.0) * PI) * 5.0 if hop else 0.0
			_spr("spr/schleim_%d" % (0 if hop else f), p + Vector2(0, 7 + lift), mod)
		"kaefer":
			var dn: String = ["s", "n", "w", "e"][int(e["dir"])]
			_spr_c("spr/kaefer_%s_%d" % [dn, f if not stunned else 0], p, mod)
		"spross":
			_spr("spr/spross_%d" % (1 if e["state"] == "spit" else 0), p + Vector2(0, 7), mod)
		"flatterer":
			_spr("spr/shadow", p + Vector2(0, 12), Color(1, 1, 1, 0.4), 0.6)
			_spr_c("spr/flatterer_%d" % (int(_anim * 10.0 + float(e["phase"])) % 2), p + Vector2(0, -4), mod)
		"drohne":
			_spr("spr/shadow", p + Vector2(0, 12), Color(1, 1, 1, 0.45), 0.7)
			_spr_c("spr/drohne_%d" % (int(_anim * 16.0) % 2), p + Vector2(0, -4 + sin(_anim * 4.0 + float(e["phase"])) * 1.5), mod)
		"waechter":
			_spr("spr/shadow", p + Vector2(0, 7))
			var dn2: String = ["s", "n", "w", "e"][int(e["dir"])]
			_spr("spr/waechter_%s_%d" % [dn2, f if not stunned else 0], p + Vector2(0, 7), mod)
		"orb":
			_spr_c("spr/orb_%d" % (int(_anim * 8.0) % 2), p, mod)
		"koloss":
			_spr("spr/shadow", p + Vector2(0, 14), Color(1, 1, 1, 0.8), 3.0)
			var v := ""
			if e["state"] == "stun":
				v = "_betaeubt"
			elif bool(e.get("eye", false)):
				v = "_auge"
			var sh := Vector2.ZERO
			if e["state"] == "windup":
				sh = Vector2(sin(_anim * 60.0) * 1.0, -2.0)
			_spr("spr/koloss" + v, p + Vector2(0, 14) + sh, mod)
		"ares":
			_spr("spr/shadow", (e["base"] as Vector2) + Vector2(0, 40), Color(1, 1, 1, 0.5), 3.0)
			var v2 := ""
			if e["state"] == "down":
				v2 = "_boden"
			elif bool(e.get("eye", false)):
				v2 = "_auge"
			_spr_c("spr/ares" + v2, p, mod)
			if e["state"] == "laser":
				_draw_ares_beam(e)
	if stunned and type != "koloss" and type != "ares":
		for i in 3:
			var a := _anim * 5.0 + i * TAU / 3.0
			_spr_c("fx/sparkle", p + Vector2(cos(a) * 6.0, -12 + sin(a) * 2.0), Color(1, 1, 0.6))
	if type == "koloss" and e["state"] == "stun":
		for i in 4:
			var a2 := _anim * 4.0 + i * TAU / 4.0
			_spr_c("fx/sparkle", p + Vector2(cos(a2) * 14.0, -34 + sin(a2) * 3.0), Color(1, 1, 0.6))


func _draw_ares_beam(e: Dictionary) -> void:
	var b := game.ares_beam(e)
	var c: Vector2 = b[0]
	var w := 2.5 + sin(_anim * 40.0) * 0.6
	for k in [1, 2]:
		var end: Vector2 = b[k]
		var st := c + (end - c).normalized() * 18.0
		draw_line(st * S, end * S, Color(1.0, 0.25, 0.2, 0.55), w * S * 1.8)
		draw_line(st * S, end * S, Color(1.0, 0.85, 0.75, 0.95), w * S * 0.6)


func _draw_shot(s: Dictionary) -> void:
	var p := ip(s["prev"], s["pos"])
	match String(s["kind"]):
		"arrow":
			var v: Vector2 = s["vel"]
			var dn := "e"
			if absf(v.y) > absf(v.x):
				dn = "s" if v.y > 0 else "n"
			elif v.x < 0:
				dn = "w"
			_spr_c("spr/arrow_" + dn, p)
		"stone":
			_spr_c("spr/stone", p)
		"seed":
			_spr_c("spr/seed", p)
		"bolt":
			_spr_c("spr/bolt", p, Color(1, 1, 1, 0.8 + 0.2 * sin(_anim * 30.0)))
		"rock":
			_spr("spr/shadow", p + Vector2(0, 10), Color(1, 1, 1, 0.5), 0.6)
			_spr_c("spr/rock", p)


func _draw_player_at(p: Vector2) -> void:
	var g := game
	if g.p_state == "fall":
		var k := clampf(1.0 - g.p_t / 0.55, 0.05, 1.0)
		_spr("spr/p_down_0", p + Vector2(0, 4 + (1.0 - k) * 4.0), Color(1, 1, 1, k), k)
		return
	if g.inv_t > 0.0 and int(_anim * 20.0) % 2 == 0 and g.mode == "play":
		return
	_spr("spr/shadow", p + Vector2(0, 4))
	var dnames := ["down", "up", "left", "right"]
	var dn: String = dnames[g.dir]
	var fr := 0
	if g.p_state == "walk" or g.mode == "scroll":
		fr = 1 + int(g.walk_t * 7.0) % 2
	var name := "spr/p_%s_%d" % [dn, fr]
	var mod := Color.WHITE
	if g.skin_t > 0.0:
		var blink := g.skin_t < 2.0 and int(_anim * 10.0) % 2 == 0
		mod = Color(0.62, 0.64, 0.72) if not blink else Color.WHITE
		if not blink:
			draw_circle((p + Vector2(0, -6)) * S, 11.0 * S, Color(0.75, 0.78, 0.9, 0.18 + 0.06 * sin(_anim * 6.0)))
	var foot := p + Vector2(0, 4)
	match g.p_state:
		"sword":
			var t := clampf(g.p_t / ATDefs.SWORD_TIME, 0.0, 1.0)
			var base: float = [PI * 0.5, -PI * 0.5, PI, 0.0][g.dir]
			var a := base - 1.15 + t * 2.3 if g.dir != 2 else base + 1.15 - t * 2.3
			var idx := posmod(roundi(a / (TAU / 8.0)), 8)
			var sc := p + Vector2(0, -5) + Vector2.from_angle(a) * 4.0
			name = "spr/p_%s_1" % dn
			if g.dir == 1:
				_spr_c("spr/sword_%d" % idx, sc)
				_spr(name, foot, mod)
			else:
				_spr(name, foot, mod)
				_spr_c("spr/sword_%d" % idx, sc)
			return
		"bow":
			_spr("spr/p_%s_0" % dn, foot, mod)
			var bp := p + Vector2(0, -5) + ATGame.DIR_VEC[g.dir] * 7.0
			var rot: int = [1, 3, 2, 0][g.dir]
			var r := ATArt.r("spr/bow")
			draw_set_transform(bp * S, rot * PI * 0.5, Vector2(S, S))
			draw_texture_rect_region(ATArt.tex, Rect2(-8, -8, 16, 16), r)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		"cast":
			_spr("spr/p_cast" if g.dir == 0 else "spr/p_%s_0" % dn, foot, mod)
			for i in 4:
				var a2 := _anim * 9.0 + i * TAU / 4.0
				_spr_c("fx/sparkle", p + Vector2(cos(a2) * 8.0, -8 + sin(a2) * 4.0), Color(0.7, 0.95, 1.0))
			return
		"hold":
			_spr("spr/p_hold", foot)
			if g.hold_item != "":
				_spr("item/" + g.hold_item, p + Vector2(0, -14))
			return
	_spr(name, foot, mod)
	if g.skin_t > 0.0 and int(_anim * 6.0) % 3 == 0:
		_spr_c("fx/sparkle", p + Vector2(randf_range(-6, 6), randf_range(-14, 0)), Color(0.85, 0.85, 1.0))


func _draw_lasers() -> void:
	for l in game.lasers:
		var a: Vector2 = l["from"]
		var b: Vector2 = l["to"]
		if a.distance_to(b) < 1.0:
			continue
		var w := 3.0 + sin(_anim * 35.0) * 0.8
		draw_line(a * S, b * S, Color(1.0, 0.2, 0.15, 0.5), w * S)
		draw_line(a * S, b * S, Color(1.0, 0.9, 0.8, 0.95), w * S * 0.35)


# =================================================================== Effekte ==================

func on_event(e: Dictionary) -> void:
	if String(e.get("t", "")) != "fx":
		return
	var p: Vector2 = e.get("p", Vector2.ZERO)
	match String(e["k"]):
		"poof":
			_burst(p, 1, "poof", Color.WHITE, 0.0, 0.36)
			_burst(p, 6, "dot", Color(1, 1, 1, 0.9), 40.0, 0.4)
		"leaves":
			_burst(p, 8, "leaf", Color.WHITE, 50.0, 0.6)
		"shards":
			_burst(p, 7, "shard", Color.WHITE, 55.0, 0.55)
		"rubble":
			_burst(p, 9, "rubble", Color.WHITE, 50.0, 0.6)
		"pebble":
			_burst(p, 4, "rubble", Color.WHITE, 35.0, 0.35)
		"spark":
			_burst(p, 5, "dot", Color(1, 0.95, 0.6), 60.0, 0.3)
			_burst(p, 1, "spark", Color.WHITE, 0.0, 0.18)
		"zap":
			_burst(p, 8, "dot", Color(0.5, 0.95, 1.0), 70.0, 0.35)
		"summon":
			_burst(p, 10, "dot", Color(0.75, 0.95, 1.0), 45.0, 0.45)
			_rings.append({"p": p, "t": 0.0, "dur": 0.3, "r": 14.0, "c": Color(0.7, 0.9, 1.0)})
		"skin":
			_rings.append({"p": p + Vector2(0, -6), "t": 0.0, "dur": 0.4, "r": 16.0, "c": Color(0.85, 0.85, 0.95)})
		"quake":
			_rings.append({"p": p, "t": 0.0, "dur": 0.5, "r": ATDefs.QUAKE_RADIUS, "c": Color(0.95, 0.85, 0.6)})
			_burst(p, 16, "rubble", Color.WHITE, 90.0, 0.6)
		"slam":
			_rings.append({"p": p + Vector2(0, 12), "t": 0.0, "dur": 0.45, "r": 48.0, "c": Color(0.9, 0.8, 0.6)})
			_burst(p + Vector2(0, 12), 14, "rubble", Color.WHITE, 90.0, 0.6)
		"boss_die":
			for i in 6:
				_burst(p + Vector2(randf_range(-20, 20), randf_range(-20, 10)), 1, "poof", Color.WHITE, 0.0, 0.5 + i * 0.1)
			_burst(p, 30, "dot", Color(1, 0.9, 0.6), 110.0, 0.9)


func _burst(p: Vector2, n: int, kind: String, c: Color, speed: float, life: float) -> void:
	for i in n:
		var v := Vector2.from_angle(randf() * TAU) * speed * randf_range(0.4, 1.0)
		_parts.append({"p": p, "v": v + Vector2(0, -speed * 0.4), "life": life, "max": life, "k": kind, "c": c})


func _update_parts(dt: float) -> void:
	var i := 0
	while i < _parts.size():
		var p: Dictionary = _parts[i]
		p["life"] = float(p["life"]) - dt
		if float(p["life"]) <= 0.0:
			_parts.remove_at(i)
			continue
		p["p"] = (p["p"] as Vector2) + (p["v"] as Vector2) * dt
		if p["k"] in ["leaf", "shard", "rubble", "dot"]:
			p["v"] = (p["v"] as Vector2) + Vector2(0, 160.0 * dt)
		i += 1
	var j := 0
	while j < _rings.size():
		_rings[j]["t"] = float(_rings[j]["t"]) + dt
		if float(_rings[j]["t"]) >= float(_rings[j]["dur"]):
			_rings.remove_at(j)
		else:
			j += 1


func _draw_parts() -> void:
	for p in _parts:
		var k: String = p["k"]
		var a := float(p["life"]) / float(p["max"])
		var c: Color = p["c"]
		c.a *= minf(1.0, a * 2.0)
		match k:
			"poof":
				var fr := clampi(int((1.0 - a) * 3.0), 0, 2)
				_spr_c("fx/poof_%d" % fr, p["p"], c)
			"spark":
				_spr_c("fx/spark", p["p"], c)
			_:
				_spr_c("fx/" + k, p["p"], c)


func _draw_rings() -> void:
	for r in _rings:
		var t := float(r["t"]) / float(r["dur"])
		var rad: float = float(r["r"]) * (0.3 + 0.7 * t)
		var c: Color = r["c"]
		c.a = 0.8 * (1.0 - t)
		draw_arc((r["p"] as Vector2) * S, rad * S, 0.0, TAU, 40, c, 2.0 * S)
