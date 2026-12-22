class_name SLMap
extends Control
## Karte der Schlidderinsel: Draufsicht mit Straßen, Aufgaben (Symbol in Medaillenfarbe), gefundenen
## Schliddersteinen und Garagen. Stick bewegt den Zeiger, A markiert eine Aufgabe, X reist zu einer entdeckten Garage.

signal back
signal travel(garage_id: String)

const SIDE := 700.0

var active := false
var tasks: SLTasks
var save: SLSave
var world: SLWorld
var texture: ImageTexture
var marked := {}              ## markierte Aufgabe (bleibt nach dem Schließen)
var cursor := Vector2.ZERO    ## Weltort (x, z)
var hover := {}
var car_pos := Vector3.ZERO
var car_yaw := 0.0
var _opened := -1
var _sheet: _Sheet
var _name: Label
var _text: Label
var _stat: Label


## Draufsicht als Bild (läuft im Hintergrundfaden).
static func render(w: SLWorld, n := 420) -> Image:
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var cols := {SLWorld.Surf.ASPHALT: Color(0.2, 0.21, 0.23), SLWorld.Surf.CONCRETE: Color(0.56, 0.55, 0.52), SLWorld.Surf.COBBLE: Color(0.5, 0.45, 0.42),
		SLWorld.Surf.GRAVEL: Color(0.68, 0.6, 0.46), SLWorld.Surf.DIRT: Color(0.45, 0.35, 0.26), SLWorld.Surf.GRASS: Color(0.25, 0.42, 0.2),
		SLWorld.Surf.SAND: Color(0.82, 0.73, 0.52), SLWorld.Surf.WATER: Color(0.12, 0.3, 0.42)}
	var st := w.size / n
	for y in n:
		var before := 0.0
		for x in n:
			var wx := (x + 0.5) * st - w.size / 2.0
			var wz := (y + 0.5) * st - w.size / 2.0
			var h := w.terrain_h(wx, wz)
			var c: Color = cols[w.surface(wx, wz, h)]
			if h > w.sea:
				var sh := clampf((h - before) * 0.09, -0.35, 0.35)
				c = c.lightened(sh) if sh > 0.0 else c.darkened(-sh)
			before = h
			img.set_pixel(x, y, c)
	return img


func setup(p_save: SLSave) -> void:
	save = p_save
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(SLUi.dim_rect(0.78))
	_sheet = _Sheet.new()
	_sheet.m = self
	SLUi.place(self, _sheet, Vector2(40, 50), Vector2(SIDE, SIDE))
	SLUi.place(self, SLUi.panel(), Vector2(764, 50), Vector2(476, 700))
	SLUi.place(self, SLMenu._Tread.new(), Vector2(778, 62), Vector2(448, 12))
	SLUi.place(self, SLUi.label("Schlidderinsel", 32, SLUi.TEXT, 6), Vector2(790, 82))
	_stat = SLUi.label("", 18, SLUi.DIM)
	_stat.add_theme_constant_override("line_spacing", 6)
	SLUi.place(self, _stat, Vector2(792, 134), Vector2(420, 120))
	_name = SLUi.label("", 27, SLUi.ACCENT, 5)
	SLUi.place(self, _name, Vector2(790, 262), Vector2(430, 40))
	_text = SLUi.label("", 19, SLUi.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_constant_override("line_spacing", 6)
	SLUi.place(self, _text, Vector2(792, 304), Vector2(424, 200))
	var leg := _Legend.new()
	SLUi.place(self, leg, Vector2(790, 526), Vector2(430, 130))
	SLUi.place(self, SLUi.hints([["A", "Markieren"], ["X", "Hinreisen"], ["B", "Zurück"]]), Vector2(786, 700))
	visible = false


func open(p: Vector3, yaw: float) -> void:
	car_pos = p
	car_yaw = yaw
	cursor = Vector2(p.x, p.z)
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_stat.text = "Punktekonto  %s\nGold  %d von 52\nSchliddersteine  %d von 50" % [SLUi.fmt_num(save.konto), save.gold_count(), save.steine.size()]
	_find()


func close() -> void:
	active = false
	visible = false


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var v := Input.get_vector("sh_left", "sh_right", "sh_up", "sh_down", 0.2)
	if v != Vector2.ZERO:
		var slow := 0.45 if not hover.is_empty() else 1.0
		cursor = (cursor + v * delta * 620.0 * slow).clamp(Vector2(-790, -790), Vector2(790, 790))
		_find()
	elif not hover.is_empty():
		cursor = cursor.lerp(_at(hover), 1.0 - exp(-10.0 * delta))
	_sheet.queue_redraw()
	if Input.is_action_just_pressed("sh_accept"):
		if hover.has("yaw"):
			StonehubSound.play("sl_menu_back", -6.0)
		elif hover.is_empty() or marked == hover:
			marked = {}
			StonehubSound.play("sl_menu_back", -5.0)
		else:
			marked = hover
			StonehubSound.play("sl_menu_ok", -3.0)
	elif Input.is_action_just_pressed("sl_hand") and hover.has("yaw"):
		if save.garagen.has(hover["id"]):
			StonehubSound.play("sl_menu_ok", -3.0)
			travel.emit(str(hover["id"]))
		else:
			StonehubSound.play("sl_menu_back", -6.0)
	elif Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sl_map"):
		StonehubSound.play("sl_menu_back", -3.0)
		back.emit()


static func _at(e: Dictionary) -> Vector2:
	if e["p"] is Vector2:
		return e["p"]
	var p: Vector3 = e["p"]
	return Vector2(p.x, p.z)


func _find() -> void:
	var best := 26.0
	var old := hover
	hover = {}
	for e: Dictionary in SLIsland.GARAGES + tasks.all():
		var d := _at(e).distance_to(cursor)
		if d < best:
			best = d
			hover = e
	if hover != old and not hover.is_empty():
		StonehubSound.play("sl_menu_move", -8.0)
	if hover.is_empty():
		_name.text = SLIsland.area_name(Vector3(cursor.x, 0, cursor.y))
		_text.text = "Wähle eine Aufgabe aus und markiere sie. Ein Pfeil zeigt dann beim Fahren die Richtung."
		return
	_name.text = str(hover["name"])
	if hover.has("yaw"):
		_text.text = "Auto, Lackierung und Abstimmung wechseln.\n" + ("Schnellreise möglich." if save.garagen.has(hover["id"]) else "Noch nicht entdeckt – fahre einmal hin.")
		return
	_text.text = describe(hover, save)


static func describe(t: Dictionary, s: SLSave) -> String:
	var id := str(t["id"])
	var m: Dictionary = s.medaillen.get(id, {})
	var best := SLUi.medal_name(int(m.get("stufe", 0)))
	match SLTasks.kind_of(id):
		"zone":
			var z: Array = t["ziele"]
			return "Driftzone: sammle auf dem Abschnitt so viele Driftpunkte wie möglich.\nBronze %s · Silber %s · Gold %s\nBestwert %s · Medaille %s" % [SLUi.fmt_num(z[0]), SLUi.fmt_num(z[1]), SLUi.fmt_num(z[2]), SLUi.fmt_num(float(m.get("punkte", 0.0))), best]
		"tor":
			var z: Array = t["ziele"]
			return "Torlauf: durchfahre die %d Tore im Drift. Rote Tore verlangen das Heck (über 30°).\nBronze %d · Silber %d · Gold %d Tore\nBestwert %d · Medaille %s" % [(t["gates"] as Array).size(), z[0], z[1], z[2], int(m.get("punkte", 0.0)), best]
	return "Serienziel: %s.\n%s" % [t["text"], "Geschafft." if int(m.get("stufe", 0)) == 3 else "Noch offen."]


## Zeichen einer Aufgabe: Raute (Zone), Tor, Stern.
static func draw_icon(ci: CanvasItem, kind: String, p: Vector2, r: float, col: Color) -> void:
	var dark := Color(0, 0, 0, 0.75)
	match kind:
		"zone":
			for k in 2:
				var q := r + 2.5 if k == 0 else r
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -q), p + Vector2(q, 0), p + Vector2(0, q), p + Vector2(-q, 0)]), dark if k == 0 else col)
		"tor":
			ci.draw_rect(Rect2(p - Vector2(r + 2, r), Vector2(r * 2 + 4, r * 2)), dark)
			ci.draw_rect(Rect2(p + Vector2(-r, -r + 2), Vector2(r * 0.55, r * 2 - 4)), col)
			ci.draw_rect(Rect2(p + Vector2(r * 0.45, -r + 2), Vector2(r * 0.55, r * 2 - 4)), col)
		"serie":
			for k in 2:
				var pts := PackedVector2Array()
				var q := r * 1.2 + (2.5 if k == 0 else 0.0)
				for i in 10:
					var a := -PI / 2.0 + PI * i / 5.0
					pts.append(p + Vector2(cos(a), sin(a)) * (q if i % 2 == 0 else q * 0.5))
				ci.draw_colored_polygon(pts, dark if k == 0 else col)
		"garage":
			ci.draw_rect(Rect2(p - Vector2(r + 2, r + 2), Vector2(r * 2 + 4, r * 2 + 4)), dark)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-r, -r * 0.2), p + Vector2(0, -r), p + Vector2(r, -r * 0.2), p + Vector2(r, r), p + Vector2(-r, r)]), col)
			ci.draw_rect(Rect2(p + Vector2(-r * 0.55, r * 0.1), Vector2(r * 1.1, r * 0.9)), dark)


static func icon_color(e: Dictionary, s: SLSave) -> Color:
	if e.has("yaw"):
		return SLUi.BLUE if s.garagen.has(e["id"]) else Color(0.55, 0.6, 0.65)
	var lv := s.medal(str(e["id"]))
	return SLUi.medal_color(lv) if lv > 0 else SLUi.SMOKE


class _Sheet extends Control:
	var m: SLMap

	func _to(p: Vector2) -> Vector2:
		return (p / m.world.size + Vector2(0.5, 0.5)) * size

	func _draw() -> void:
		if m.world == null or m.texture == null:
			return
		draw_rect(Rect2(-4, -4, size.x + 8, size.y + 8), SLUi.LINE)
		draw_texture_rect(m.texture, Rect2(Vector2.ZERO, size), false)
		for s: Dictionary in m.tasks.data["steine"]:
			if m.save.steine.has(s["id"]):
				var q: Vector3 = s["p"]
				draw_circle(_to(Vector2(q.x, q.z)), 4.0, Color(0, 0, 0, 0.6))
				draw_circle(_to(Vector2(q.x, q.z)), 2.6, SLUi.GREEN)
		for e: Dictionary in m.tasks.all():
			SLMap.draw_icon(self, SLTasks.kind_of(str(e["id"])), _to(SLMap._at(e)), 6.5, SLMap.icon_color(e, m.save))
		for e: Dictionary in SLIsland.GARAGES:
			SLMap.draw_icon(self, "garage", _to(e["p"]), 8.5, SLMap.icon_color(e, m.save))
		if not m.marked.is_empty():
			draw_arc(_to(SLMap._at(m.marked)), 15.0, 0, TAU, 28, SLUi.ACCENT, 3.0, true)
		var c := _to(Vector2(m.car_pos.x, m.car_pos.z))
		var f := Vector2(-sin(m.car_yaw), -cos(m.car_yaw))
		var r := Vector2(-f.y, f.x)
		draw_colored_polygon(PackedVector2Array([c + f * 15, c - f * 9 + r * 10, c - f * 9 - r * 10]), Color(0, 0, 0, 0.8))
		draw_colored_polygon(PackedVector2Array([c + f * 12, c - f * 7 + r * 7, c - f * 7 - r * 7]), SLUi.ACCENT)
		var k := _to(m.cursor)
		draw_arc(k, 11.0, 0, TAU, 24, Color.WHITE, 2.0, true)
		for a in 4:
			var d := Vector2.RIGHT.rotated(PI / 2.0 * a)
			draw_line(k + d * 11.0, k + d * 19.0, Color.WHITE, 2.0)


class _Legend extends Control:
	func _draw() -> void:
		var f := get_theme_default_font()
		var i := 0
		for e: Array in [["zone", "Driftzone"], ["tor", "Torlauf"], ["serie", "Serienziel"], ["garage", "Garage"]]:
			var p := Vector2(12 + (i % 2) * 200, 16 + (i / 2) * 36)
			SLMap.draw_icon(self, e[0], p, 8.0, SLUi.BLUE if e[0] == "garage" else SLUi.SMOKE)
			draw_string(f, p + Vector2(22, 6), e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, SLUi.DIM)
			i += 1
		draw_circle(Vector2(12, 90), 5.0, SLUi.GREEN)
		draw_string(f, Vector2(34, 96), "gefundener Schlidderstein", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, SLUi.DIM)
