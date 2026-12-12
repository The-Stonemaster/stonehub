class_name OWHud
extends Control
## Anzeige über der Karte: Lager-Leiste oben (Erde und All, je mit Rate und Energienetz, Dyson-Anteil),
## Missionszeile unten links mit Fortschritt, Einblendungen (Mission erfüllt, Ankunft, Meilenstein).
## Gezeichnet mit draw_string; Texte werden 5 × je Sekunde neu berechnet, gezeichnet nur bei Änderung.

const BAR_H := 66.0
const MISSION_RECT := Rect2(16, 694, 864, 44)
const REFRESH := 0.2

var game: OWGame
var _font: Font
var _cells: Array = []          ## [[x, Breite, Name, Wert, Rate, Farbe, aktiv]]
var _mission: Array = []        ## [Titel, Text, Anteil, Wert]
var _toasts: Array[Dictionary] = []
var _t := 0.0
var _key := ""


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_font = ThemeDB.fallback_font


func toast(title: String, text: String, kind := "info", dur := 3.6) -> void:
	if _toasts.size() >= 3:
		_toasts.pop_front()
	_toasts.append({"title": title, "text": text, "kind": kind, "t": 0.0, "dur": dur})
	queue_redraw()


func clear_toasts() -> void:
	_toasts.clear()


func refresh_now() -> void:
	_t = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree() or game == null:
		return
	var anim := not _toasts.is_empty()
	var i := 0
	while i < _toasts.size():
		_toasts[i]["t"] = float(_toasts[i]["t"]) + delta
		if float(_toasts[i]["t"]) >= float(_toasts[i]["dur"]):
			_toasts.remove_at(i)
		else:
			i += 1
	_t -= delta
	if _t <= 0.0:
		_t = REFRESH
		_build()
	if anim or _key_changed():
		queue_redraw()


func _key_changed() -> bool:
	var k := str(_cells) + str(_mission)
	if k != _key:
		_key = k
		return true
	return false


func _build() -> void:
	_cells.clear()
	var sky: bool = game.probes.get("mond", false)
	var x := 16.0
	x = _group(x, "ERDE", "erde", ["metall", "treibstoff"], true)
	x += 14.0
	_group(x, "ALL", "all", ["regolith", "metall", "treibstoff", "eis"], sky)
	var m := game.mission
	if m < OWDefs.MISSIONS.size():
		var md: Dictionary = OWDefs.MISSIONS[m]
		_mission = ["Mission %d/%d · %s" % [m + 1, OWDefs.MISSIONS.size(), md["name"]], str(md["text"]),
			game.mission_progress(m), game.mission_value_text(m)]
	else:
		_mission = ["Alle Missionen erfüllt", "Die Sphäre ist geschlossen – ein neues Sonnensystem wartet (Select).", 1.0, ""]


func _group(x: float, title: String, pool: String, res: Array, on: bool) -> float:
	_cells.append([x, 40.0, title, "", "", Color(OWUi.DIM, 1.0 if on else 0.4), on, true])
	x += 46.0
	for r in res:
		var v := float(game.pools[pool][r])
		var rt := float(game.rates[pool][r])
		_cells.append([x, 112.0, OWDefs.RES_NAME[r], OWDefs.t(v) if on else "—", OWDefs.rate(rt) if on and absf(rt) >= 0.05 else "",
			OWDefs.RES_COLOR[r], on, false])
		x += 116.0
	var g: Dictionary = game.grid[pool]
	var ok := float(g["s"]) >= 0.999
	_cells.append([x, 124.0, "Energie", OWDefs.power(float(g["prod"])) if on else "—",
		("Bedarf " + OWDefs.power(float(g["need"]))) if on else "", OWDefs.RES_COLOR["energie"] if ok or not on else OWUi.BAD, on, false])
	x += 128.0
	if pool == "all":
		_cells.append([x, 110.0, "Dyson", OWDefs.pct(game.dyson_frac()) if game.segments > 0 else "—",
			("%s Segm." % OWDefs.fmt(float(game.segments))) if game.segments > 0 else "", Color8(255, 200, 80), game.segments > 0, false])
		x += 114.0
	return x


func _draw() -> void:
	if game == null:
		return
	# Leiste oben
	draw_rect(Rect2(0, 0, 1280, BAR_H), Color(0.0, 0.02, 0.04, 0.82))
	draw_line(Vector2(0, BAR_H), Vector2(1280, BAR_H), Color(0.47, 0.86, 1.0, 0.35), 1.0)
	for cell in _cells:
		var x := float(cell[0])
		var col: Color = cell[5]
		var on: bool = cell[6]
		if bool(cell[7]):
			draw_string(_font, Vector2(x, 40), str(cell[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
			continue
		draw_rect(Rect2(x - 6, 10, 2, 46), Color(col, 0.6 if on else 0.2))
		draw_string(_font, Vector2(x, 24), str(cell[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col, 0.85 if on else 0.35))
		draw_string(_font, Vector2(x, 44), str(cell[3]), HORIZONTAL_ALIGNMENT_LEFT, float(cell[1]), 18, Color(OWUi.TEXT, 1.0 if on else 0.35))
		draw_string(_font, Vector2(x, 60), str(cell[4]), HORIZONTAL_ALIGNMENT_LEFT, float(cell[1]), 12, Color(OWUi.DIM, 0.9))
	# Missionszeile
	if not _mission.is_empty():
		var r := MISSION_RECT
		draw_rect(r, Color(0.0, 0.03, 0.03, 0.8))
		draw_rect(r, Color(StonehubStyle.ACCENT, 0.35), false, 1.0)
		draw_string(_font, r.position + Vector2(12, 18), str(_mission[0]), HORIZONTAL_ALIGNMENT_LEFT, 520, 15, OWUi.GOLD)
		draw_string(_font, r.position + Vector2(12, 37), str(_mission[1]), HORIZONTAL_ALIGNMENT_LEFT, 620, 15, OWUi.TEXT)
		var bar := Rect2(r.end.x - 216, r.position.y + 12, 200, 8)
		draw_rect(bar, Color(1, 1, 1, 0.08))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(_mission[2]), 0.0, 1.0), bar.size.y)), StonehubStyle.ACCENT)
		draw_string(_font, Vector2(bar.position.x, r.position.y + 37), str(_mission[3]), HORIZONTAL_ALIGNMENT_RIGHT, bar.size.x, 13, OWUi.DIM)
	# Einblendungen
	var y := 84.0
	for t in _toasts:
		var a := clampf(minf(float(t["t"]) / 0.2, (float(t["dur"]) - float(t["t"])) / 0.4), 0.0, 1.0)
		var col := OWUi.GOLD if t["kind"] == "gold" else (Color8(120, 220, 255) if t["kind"] == "info" else StonehubStyle.ACCENT)
		var w := 560.0
		var rect := Rect2(450.0 - w * 0.5, y, w, 58)
		draw_rect(rect, Color(0.0, 0.03, 0.04, 0.9 * a))
		draw_rect(rect, Color(col, 0.7 * a), false, 1.5)
		draw_string(_font, rect.position + Vector2(16, 24), str(t["title"]), HORIZONTAL_ALIGNMENT_LEFT, w - 32, 19, Color(col, a))
		draw_string(_font, rect.position + Vector2(16, 46), str(t["text"]), HORIZONTAL_ALIGNMENT_LEFT, w - 32, 15, Color(OWUi.TEXT, a))
		y += 66.0
