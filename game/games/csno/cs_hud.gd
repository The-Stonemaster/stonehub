class_name CSHud
extends Control
## Anzeige im Spiel (selbst gezeichnet): Leben/Rüstung unten links, Munition unten rechts in
## kräftigen Pixelzahlen (an Shooter der frühen 2000er angelehnt), Spielstand und Rundenzeit oben in der Mitte,
## Radar mit Ortsname und Geld oben links, Abschussliste oben rechts, dynamisches Fadenkreuz,
## Zielfernrohr, Fortschritt beim Legen/Entschärfen, Meldungen, Trefferrichtung, Blendung.

const RADAR_SCALE := 0.62
const RADAR_POS := Vector2(16, 16)

var match_ref: CSMatch
var viewer: CSAgent                ## eigene Figur
var shown: CSAgent                 ## angezeigte Figur (beim Zuschauen ein Teamkamerad)
var fov := 70.0
var radar_tex: ImageTexture
var spectating := false
var hint_text := ""

var _font: Font
var _ptex := {}
var _boxes := {}
var _big := ""
var _big_sub := ""
var _big_col := Color.WHITE
var _big_t := 0.0
var _toast := ""
var _toast_t := 0.0
var _toast_col := CSUi.TEXT
var _money_pops: Array[Dictionary] = []
var _dmg: Array[Dictionary] = []   ## Trefferrichtungen {dir (Welt), t}
var _feed: Array[Dictionary] = []
var _blink := 0.0
var _death_text := ""


func setup(m: CSMatch, v: CSAgent) -> void:
	match_ref = m
	viewer = v
	shown = v
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	radar_tex = ImageTexture.create_from_image(m.map.radar)
	m.event.connect(_on_event)


func big_message(text: String, sub: String, col: Color, seconds := 3.5) -> void:
	_big = text
	_big_sub = sub
	_big_col = col
	_big_t = seconds


func toast(text: String, col := CSUi.TEXT, seconds := 2.0) -> void:
	_toast = text
	_toast_col = col
	_toast_t = seconds


func _on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"kill":
			_feed.append({"e": d, "t": 6.0})
			if _feed.size() > 5:
				_feed.pop_front()
			if d["victim"] == viewer:
				var at: CSAgent = d["attacker"]
				var w := CSWeapons.display_name(str(d["weapon"])) if CSWeapons.has(str(d["weapon"])) else _weapon_word(str(d["weapon"]))
				if at != null and at != viewer:
					_death_text = "Ausgeschaltet von %s (%s%s)" % [at.display_name, w, ", Kopfschuss" if d["headshot"] else ""]
				else:
					_death_text = "Ausgeschaltet (%s)" % w
		"money":
			if d["agent"] == viewer:
				_money_pops.append({"v": d["delta"], "r": d["reason"], "t": 2.2})
				if _money_pops.size() > 3:
					_money_pops.pop_front()
		"damage":
			if d["victim"] == viewer and d["attacker"] != null:
				var at: CSAgent = d["attacker"]
				_dmg.append({"from": at.global_position, "t": 1.2})
		"round_start":
			_feed.clear()
			_death_text = ""
		"buy_fail":
			toast(str(d["text"]), CSUi.RED, 1.6)


static func _weapon_word(id: String) -> String:
	match id:
		"bombe": return "Bombe"
		"fall": return "Sturz"
		"he": return "HE"
	return id


func _process(delta: float) -> void:
	_big_t = maxf(0.0, _big_t - delta)
	_toast_t = maxf(0.0, _toast_t - delta)
	_blink += delta
	for p in _money_pops:
		p["t"] -= delta
	_money_pops = _money_pops.filter(func(p: Dictionary) -> bool: return p["t"] > 0.0)
	for p in _dmg:
		p["t"] -= delta
	_dmg = _dmg.filter(func(p: Dictionary) -> bool: return p["t"] > 0.0)
	for f in _feed:
		f["t"] -= delta
	_feed = _feed.filter(func(f: Dictionary) -> bool: return f["t"] > 0.0)
	queue_redraw()


# --- Zeichnen -------------------------------------------------------------------------------

func _draw() -> void:
	if match_ref == null or viewer == null:
		return
	var a := shown if shown != null else viewer
	if a.scoped and a.alive and not spectating and CSWeapons.weapon_class(a.weapon_id()) == "sniper":
		_draw_scope()
	elif a.alive and not spectating:
		_draw_crosshair(a)
	_draw_damage_dirs()
	_draw_scorebar()
	_draw_radar()
	_draw_feed()
	if a.alive:
		_draw_vitals(a)
		_draw_ammo(a)
		_draw_progress(a)
	_draw_messages(a)
	# Blendung zuletzt (über allem außer nichts)
	if viewer.alive and viewer.flash_t > 0.0 and not spectating:
		var al := clampf(viewer.flash_t / 1.3, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, al))


func _draw_crosshair(a: CSAgent) -> void:
	var c := (size / 2.0).round()
	var kind := CSArt.hold_kind(a.weapon_id())
	var col := Color(CSUi.ACCENT, 0.95)
	var sh := Color(0, 0, 0, 0.6)
	if kind == "knife" or kind == "nade":
		draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), sh)
		draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), col)
		return
	var inacc := deg_to_rad(a.inaccuracy())
	var gap := clampf(tan(inacc) / tan(deg_to_rad(fov) / 2.0) * (size.y / 2.0), 3.0, 90.0)
	var ln := 8.0
	var t := 2.0
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var p0 := c + d * gap
		var p1 := c + d * (gap + ln)
		var r := Rect2(p0.min(p1) - Vector2(t, t) / 2.0, (p1 - p0).abs() + Vector2(t, t))
		draw_rect(r.grow(1.0), sh)
		draw_rect(r, col)


func _draw_scope() -> void:
	var c := size / 2.0
	var r := size.y * 0.46
	var black := Color(0, 0, 0, 1)
	draw_rect(Rect2(0, 0, c.x - r, size.y), black)
	draw_rect(Rect2(c.x + r, 0, size.x - c.x - r, size.y), black)
	# Ränder des Kreises als Polygon
	var pts := PackedVector2Array()
	var n := 48
	for i in n + 1:
		var ang := PI + PI * i / n
		pts.append(c + Vector2(cos(ang), sin(ang)) * r)
	pts.append(Vector2(c.x + r, 0))
	pts.append(Vector2(c.x - r, 0))
	draw_colored_polygon(pts, black)
	var pts2 := PackedVector2Array()
	for i in n + 1:
		var ang := PI * i / n
		pts2.append(c + Vector2(cos(ang), sin(ang)) * r)
	pts2.append(Vector2(c.x - r, size.y))
	pts2.append(Vector2(c.x + r, size.y))
	draw_colored_polygon(pts2, black)
	draw_arc(c, r, 0, TAU, 64, Color(0, 0, 0), 4.0, true)
	draw_line(Vector2(c.x - r, c.y), Vector2(c.x + r, c.y), Color(0, 0, 0, 0.9), 1.5)
	draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y + r), Color(0, 0, 0, 0.9), 1.5)


func _draw_damage_dirs() -> void:
	if not viewer.alive:
		return
	var c := size / 2.0
	for p in _dmg:
		var from: Vector3 = p["from"]
		var to := from - viewer.global_position
		var ang := atan2(-to.x, -to.z) - viewer.yaw
		# 0 = vorne (oben auf dem Schirm)
		var dir := Vector2(-sin(ang), -cos(ang))
		var a := clampf(float(p["t"]) / 1.2, 0.0, 1.0)
		var base := atan2(dir.y, dir.x)
		draw_arc(c, 150.0, base - 0.35, base + 0.35, 16, Color(1, 0.2, 0.15, 0.75 * a), 9.0, true)


func _draw_scorebar() -> void:
	var m := match_ref
	var cx := size.x / 2.0
	var my_side := viewer.team
	var other := CSTeam.other(my_side)
	var my_squad := 0
	var c_me := CSTeam.color(my_side)
	var c_ot := CSTeam.color(other)
	# Mitte: Zeit
	var box := Rect2(cx - 74, 8, 148, 58)
	draw_style_box(_box(CSUi.BG_SOFT, Color(1, 1, 1, 0.12), 8), box)
	var tcol := Color.WHITE
	var ttxt := ""
	if m.phase == CSMatch.Phase.FREEZE:
		ttxt = _clock(m.phase_t)
		tcol = Color(0.8, 0.9, 1.0)
	elif m.phase == CSMatch.Phase.PLANTED or (m.phase == CSMatch.Phase.ROUND_END and m.bomb_state in ["planted", "exploded"]):
		ttxt = ""
	else:
		ttxt = _clock(m.round_time_left)
		if m.round_time_left < 10.0 and m.phase == CSMatch.Phase.LIVE:
			tcol = CSUi.RED
	if ttxt != "":
		_ptext(ttxt, Vector2(cx, 18), 4.0, tcol, 1)
	else:
		# Bombe gelegt: blinkendes Symbol
		var on := fmod(_blink, 0.8) < 0.5
		_bomb_icon(Vector2(cx - 18, 20), 36, CSUi.RED if on else CSUi.RED.darkened(0.5))
	var sub := "KAUFPHASE" if m.phase == CSMatch.Phase.FREEZE else "RUNDE %d" % m.round_no
	_ptext(sub, Vector2(cx, 52), 1.6, CSUi.DIM, 1)
	# Seiten mit Stand
	var lbox := Rect2(cx - 74 - 96, 8, 92, 58)
	var rbox := Rect2(cx + 74 + 4, 8, 92, 58)
	draw_style_box(_box(Color(c_me.darkened(0.6), 0.75), Color(c_me, 0.6), 8), lbox)
	draw_style_box(_box(Color(c_ot.darkened(0.6), 0.75), Color(c_ot, 0.6), 8), rbox)
	_ptext(str(m.score[my_squad]), Vector2(lbox.get_center().x, 16), 4.0, c_me.lightened(0.3), 1)
	_ptext(str(m.score[1 - my_squad]), Vector2(rbox.get_center().x, 16), 4.0, c_ot.lightened(0.3), 1)
	_ptext(CSTeam.SHORT[my_side], Vector2(lbox.get_center().x, 50), 1.6, c_me, 1)
	_ptext(CSTeam.SHORT[other], Vector2(rbox.get_center().x, 50), 1.6, c_ot, 1)
	# lebende Spieler als Punkte
	var lx := lbox.position.x - 14.0
	var rx := rbox.end.x + 14.0
	var k_l := 0
	var k_r := 0
	for ag in m.agents:
		if ag.team == my_side:
			var p := Vector2(lx - k_l * 18.0, 37)
			_player_dot(p, ag, c_me)
			k_l += 1
		else:
			var p := Vector2(rx + k_r * 18.0, 37)
			_player_dot(p, ag, c_ot)
			k_r += 1


func _player_dot(p: Vector2, ag: CSAgent, col: Color) -> void:
	if ag.alive:
		draw_circle(p, 7.0, Color(0, 0, 0, 0.5))
		draw_circle(p, 6.0, col)
		if ag == viewer:
			draw_circle(p, 2.5, Color.WHITE)
	else:
		draw_arc(p, 6.0, 0, TAU, 16, Color(col, 0.35), 2.0, true)


func _draw_radar() -> void:
	var m := match_ref
	var sz := Vector2(radar_tex.get_size()) * RADAR_SCALE
	var r := Rect2(RADAR_POS, sz)
	draw_style_box(_box(Color(0.02, 0.03, 0.02, 0.55), Color(1, 1, 1, 0.15), 8), r.grow(6))
	draw_texture_rect(radar_tex, r, false, Color(1, 1, 1, 0.92))
	var me := shown if shown != null else viewer
	# Bombe
	if m.bomb_state == "planted" or (m.bomb_state == "dropped" and viewer.team == CSTeam.T) or m.bomb_state == "defused":
		var bp := RADAR_POS + CSMap.radar_pos(m.bomb_pos) * RADAR_SCALE
		var on := m.bomb_state != "planted" or fmod(_blink, 0.6) < 0.35
		if on:
			_bomb_icon(bp - Vector2(7, 5), 14, CSUi.RED)
	for ag in m.agents:
		if not ag.alive:
			continue
		var p := RADAR_POS + CSMap.radar_pos(ag.global_position) * RADAR_SCALE
		if ag.team == viewer.team:
			var col := CSTeam.color(ag.team)
			if ag == me:
				_arrow(p, ag.yaw, Color.WHITE)
			else:
				draw_circle(p, 4.5, Color(0, 0, 0, 0.6))
				draw_circle(p, 3.5, col)
			if ag.has_bomb:
				_bomb_icon(p + Vector2(4, -10), 10, CSUi.RED)
		elif m.spotted(viewer.team, ag):
			draw_circle(p, 4.5, Color(0, 0, 0, 0.6))
			draw_circle(p, 3.5, CSUi.RED)
	# Ort und Geld darunter
	var y := r.end.y + 12.0
	var zone := m.map.zone_name(me.global_position)
	_ptext(zone, Vector2(RADAR_POS.x, y), 2.0, CSUi.DIM, 0)
	if viewer.alive or m.phase == CSMatch.Phase.FREEZE:
		_ptext(CSUi.money_text(viewer.money).replace(" $", "").insert(0, "$ "), Vector2(RADAR_POS.x, y + 24), 3.0, CSUi.MONEY, 0)
		var py := y + 56.0
		for p in _money_pops:
			var v := int(p["v"])
			var txt := ("+" if v >= 0 else "-") + " $" + str(absi(v)) + "  " + str(p["r"])
			var al := clampf(float(p["t"]) / 0.5, 0.0, 1.0)
			draw_string(_font, Vector2(RADAR_POS.x, py), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(CSUi.MONEY if v >= 0 else CSUi.RED, al))
			py += 22.0


func _arrow(p: Vector2, yaw: float, col: Color) -> void:
	var f := Vector2(-sin(yaw), -cos(yaw))
	var s := Vector2(-f.y, f.x)
	var pts := PackedVector2Array([p + f * 8.0, p - f * 5.0 + s * 5.0, p - f * 2.0, p - f * 5.0 - s * 5.0])
	draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
	var pts2 := PackedVector2Array([p + f * 6.5, p - f * 4.0 + s * 3.8, p - f * 1.5, p - f * 4.0 - s * 3.8])
	draw_colored_polygon(pts2, col)


func _draw_feed() -> void:
	var y := 12.0
	for f in _feed:
		var e: Dictionary = f["e"]
		var at: CSAgent = e["attacker"]
		var vic: CSAgent = e["victim"]
		var wid := str(e["weapon"])
		var wname := CSWeapons.display_name(wid) if CSWeapons.has(wid) else _weapon_word(wid)
		var a_name := at.display_name if at != null and at != vic else ""
		var mid := "  [" + wname + (" · Kopf" if e["headshot"] else "") + "]  "
		var fs := 18
		var w1 := _font.get_string_size(a_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var w2 := _font.get_string_size(mid, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var w3 := _font.get_string_size(vic.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var total := w1 + w2 + w3 + 24.0
		var x := size.x - 16.0 - total
		var al := clampf(float(f["t"]) / 0.6, 0.0, 1.0)
		var involved := at == viewer or vic == viewer
		draw_style_box(_box(Color(0.02, 0.03, 0.02, 0.62 * al), Color(CSUi.RED, 0.8 * al) if involved else Color(1, 1, 1, 0.0), 6),
			Rect2(x, y, total, 30))
		var tx := x + 12.0
		if a_name != "":
			draw_string(_font, Vector2(tx, y + 22), a_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(CSTeam.color(at.team), al))
		tx += w1
		draw_string(_font, Vector2(tx, y + 22), mid, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85 * al))
		tx += w2
		draw_string(_font, Vector2(tx, y + 22), vic.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(CSTeam.color(vic.team), al))
		y += 36.0


func _draw_vitals(a: CSAgent) -> void:
	var base := Vector2(22, size.y - 66)
	draw_style_box(_box(CSUi.BG_SOFT, Color(1, 1, 1, 0.08), 10), Rect2(base - Vector2(8, 10), Vector2(330, 60)))
	var hp := int(ceil(a.health))
	var hcol := CSUi.AMBER if hp > 25 else CSUi.RED
	# Kreuz
	draw_rect(Rect2(base + Vector2(8, 4), Vector2(10, 30)), hcol)
	draw_rect(Rect2(base + Vector2(-2, 14), Vector2(30, 10)), hcol)
	_ptext(str(hp), Vector2(base.x + 38, base.y + 2), 5.0, hcol, 0)
	# Schild
	var sx := base.x + 160.0
	var acol := CSUi.AMBER if a.armor > 0.0 else Color(CSUi.AMBER, 0.35)
	var sh := PackedVector2Array([Vector2(sx, base.y + 4), Vector2(sx + 26, base.y + 4), Vector2(sx + 26, base.y + 20),
		Vector2(sx + 13, base.y + 36), Vector2(sx, base.y + 20)])
	draw_colored_polygon(sh, acol)
	if a.helmet:
		draw_rect(Rect2(sx + 8, base.y + 10, 10, 6), Color(0, 0, 0, 0.5))
	_ptext(str(int(ceil(a.armor))), Vector2(sx + 38, base.y + 2), 5.0, acol, 0)


func _draw_ammo(a: CSAgent) -> void:
	var id := a.weapon_id()
	var right := size.x - 22.0
	var y := size.y - 64.0
	draw_style_box(_box(CSUi.BG_SOFT, Color(1, 1, 1, 0.08), 10), Rect2(right - 330, y - 12, 338, 60))
	var d := CSWeapons.get_def(id)
	if d.has("mag"):
		var mg := a.mag()
		var col := CSUi.AMBER if mg > int(d["mag"]) * 0.2 else CSUi.RED
		var rs := str(a.reserve())
		var rw := PixelFont.text_width(rs) * 3.0
		_ptext(rs, Vector2(right - rw, y + 14), 3.0, Color(CSUi.AMBER, 0.75), 0)
		_ptext("|", Vector2(right - rw - 22, y + 6), 4.0, Color(CSUi.AMBER, 0.5), 0)
		var ms := str(mg)
		var mw := PixelFont.text_width(ms) * 5.0
		_ptext(ms, Vector2(right - rw - 34 - mw, y + 2), 5.0, col, 0)
	var nm := CSWeapons.display_name(id) if id != "" else ""
	if a.reload_t > 0.0:
		nm = "Nachladen …"
	draw_string(_font, Vector2(right - 320, y + 30), nm, HORIZONTAL_ALIGNMENT_LEFT, 150, 18, CSUi.TEXT)
	# Granaten, Bombe, Entschärfer darüber
	var x := right - 8.0
	var gy := y - 40.0
	var order := ["rauch", "blend", "he"]
	for gid: String in order:
		var n := a.grenade_count(gid)
		for i in n:
			x -= 26.0
			var on := a.active == "grenade" and a.active_grenade == gid
			_nade_icon(Vector2(x, gy), gid, on)
	if a.has_kit:
		x -= 34.0
		draw_style_box(_box(Color(0.1, 0.1, 0.1, 0.8), Color(0.9, 0.8, 0.3, 0.9), 4), Rect2(x, gy + 2, 26, 18))
		draw_string(_font, Vector2(x + 4, gy + 17), "KIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.85, 0.3))
	if a.has_bomb:
		x -= 40.0
		var on: bool = a.match_ref != null and a.match_ref.map.in_plant_zone(a.global_position)
		_bomb_icon(Vector2(x, gy), 32, CSUi.RED if not on or fmod(_blink, 0.6) < 0.4 else Color.WHITE)


func _nade_icon(p: Vector2, id: String, on: bool) -> void:
	var col := Color8(130, 150, 96)
	match id:
		"blend": col = Color8(220, 224, 230)
		"rauch": col = Color8(150, 160, 150)
	if on:
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(24, 28)), Color(CSUi.ACCENT, 0.5))
	if id == "he":
		draw_circle(p + Vector2(9, 13), 8.0, col)
	else:
		draw_rect(Rect2(p + Vector2(3, 4), Vector2(12, 18)), col)
	draw_rect(Rect2(p + Vector2(6, 0), Vector2(6, 5)), Color(0.4, 0.4, 0.4))


func _bomb_icon(p: Vector2, w: float, col: Color) -> void:
	var h := w * 0.6
	draw_rect(Rect2(p, Vector2(w, h)), col)
	draw_rect(Rect2(p + Vector2(w * 0.12, h * 0.2), Vector2(w * 0.76, h * 0.3)), Color(0, 0, 0, 0.55))
	draw_line(p + Vector2(w * 0.33, 0), p + Vector2(w * 0.33, h), Color(0, 0, 0, 0.4), 1.0)
	draw_line(p + Vector2(w * 0.66, 0), p + Vector2(w * 0.66, h), Color(0, 0, 0, 0.4), 1.0)


func _draw_progress(a: CSAgent) -> void:
	var txt := ""
	var k := 0.0
	if a.planting:
		txt = "Bombe wird gelegt"
		k = a.plant_t / CSAgent.PLANT_TIME
	elif a.defusing:
		txt = "Entschärfen" + (" (mit Entschärfer)" if a.has_kit else "")
		k = a.defuse_t / a.defuse_time()
	if txt == "":
		return
	var w := 360.0
	var r := Rect2(size.x / 2.0 - w / 2.0, size.y * 0.66, w, 14)
	draw_string(_font, Vector2(r.position.x, r.position.y - 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, CSUi.TEXT)
	draw_style_box(_box(Color(0, 0, 0, 0.6), Color(1, 1, 1, 0.3), 5), r)
	draw_style_box(_box(CSUi.ACCENT, CSUi.ACCENT, 5), Rect2(r.position, Vector2(maxf(r.size.x * clampf(k, 0, 1), 10.0), r.size.y)))


func _draw_messages(a: CSAgent) -> void:
	# große Meldung (Rundenende, Seitenwechsel)
	if _big_t > 0.0:
		var al := clampf(_big_t / 0.4, 0.0, 1.0)
		var y := size.y * 0.3
		var w := PixelFont.text_width(_big) * 5.0 + 60.0
		draw_style_box(_box(Color(0.02, 0.03, 0.02, 0.7 * al), Color(_big_col, 0.6 * al), 10), Rect2(size.x / 2.0 - w / 2.0, y - 18, w, 96))
		_ptext(_big, Vector2(size.x / 2.0, y), 5.0, Color(_big_col, al), 1)
		if _big_sub != "":
			var sw := _font.get_string_size(_big_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string(_font, Vector2(size.x / 2.0 - sw / 2.0, y + 66), _big_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.9 * al))
	# Hinweis (Kaufen, Legen, Entschärfen …)
	if hint_text != "" and a.alive:
		var hw := _font.get_string_size(hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var r := Rect2(size.x / 2.0 - hw / 2.0 - 16, size.y - 126, hw + 32, 34)
		draw_style_box(_box(Color(0.02, 0.03, 0.02, 0.6), Color(1, 1, 1, 0.12), 17), r)
		draw_string(_font, Vector2(r.position.x + 16, r.position.y + 24), hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, CSUi.TEXT)
	if _toast_t > 0.0:
		var al := clampf(_toast_t / 0.3, 0.0, 1.0)
		var tw := _font.get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var r := Rect2(size.x / 2.0 - tw / 2.0 - 20, 84, tw + 40, 40)
		draw_style_box(_box(Color(0.03, 0.06, 0.04, 0.8 * al), Color(_toast_col, 0.5 * al), 20), r)
		draw_string(_font, Vector2(r.position.x + 20, r.position.y + 28), _toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(_toast_col, al))
	# Zuschauen
	if spectating:
		var t := _death_text
		var s := "Du beobachtest: " + (shown.display_name if shown != null and shown != viewer else "–")
		var y := size.y - 92.0
		if t != "":
			var tw := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_style_box(_box(Color(0.02, 0.03, 0.02, 0.7), Color(CSUi.RED, 0.5), 16), Rect2(size.x / 2.0 - tw / 2.0 - 16, y - 58, tw + 32, 34))
			draw_string(_font, Vector2(size.x / 2.0 - tw / 2.0, y - 34), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, CSUi.RED.lightened(0.15))
		var sw := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var r := Rect2(size.x / 2.0 - sw / 2.0 - 20, y - 6, sw + 40, 40)
		draw_style_box(_box(Color(0.02, 0.03, 0.02, 0.7), Color(1, 1, 1, 0.15), 20), r)
		draw_string(_font, Vector2(r.position.x + 20, r.position.y + 28), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, CSUi.TEXT)
		var h := "LB / RB: wechseln"
		var hw2 := _font.get_string_size(h, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_style_box(_box(Color(0.02, 0.03, 0.02, 0.6), Color(1, 1, 1, 0.0), 12), Rect2(size.x / 2.0 - hw2 / 2.0 - 12, y + 38, hw2 + 24, 26))
		draw_string(_font, Vector2(size.x / 2.0 - hw2 / 2.0, y + 56), h, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CSUi.TEXT)


# --- Hilfen ---------------------------------------------------------------------------------

static func _clock(t: float) -> String:
	var s := int(ceil(maxf(t, 0.0)))
	return "%d:%02d" % [s / 60, s % 60]


## Text in der Pixelschrift (align: 0 links, 1 Mitte, 2 rechts).
func _ptext(text: String, pos: Vector2, px: float, col: Color, align: int) -> void:
	if text == "":
		return
	var tex: ImageTexture = _ptex.get(text)
	if tex == null:
		if _ptex.size() > 160:
			_ptex.clear()
		tex = ImageTexture.create_from_image(PixelFont.make_image(text))
		_ptex[text] = tex
	var s := Vector2(tex.get_size()) * px
	var p := pos
	if align == 1:
		p.x -= round(s.x / 2.0)
	elif align == 2:
		p.x -= s.x
	draw_texture_rect(tex, Rect2(p + Vector2(px, px) * 0.6, s), false, Color(0, 0, 0, 0.55 * col.a))
	draw_texture_rect(tex, Rect2(p, s), false, col)


func _box(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var key := "%s|%s|%d" % [bg.to_html(), border.to_html(), radius]
	if _boxes.has(key):
		return _boxes[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2 if border.a > 0.0 else 0)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if _boxes.size() > 96:
		_boxes.clear()
	_boxes[key] = sb
	return sb
