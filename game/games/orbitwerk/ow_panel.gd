class_name OWPanel
extends Control
## Infotafel rechts: gewählter Himmelskörper und Bauplatz – Gebäude, Stufe, Zustand, Erzeugung und Verbrauch,
## Kosten für den Ausbau, Sonderwerte (Raketen, Starts, Routen, Replikator, Segmente) und Lager/Energie des
## Körpers. Wird nur wenige Male je Sekunde neu geschrieben (Text nur bei Änderung).

const RECT := Rect2(896, 78, 368, 612)
const REFRESH := 0.2

var game: OWGame
var body := "erde"
var slot := 0
var mode := "slot"          ## "slot" (Bauplatz), "build" (Eintrag der Bauliste), "body" (nur Körper)
var build_key := ""         ## Bauliste: gerade gewähltes Gebäude

var _bg: Panel
var _title: Label
var _sub: Label
var _text: RichTextLabel
var _t := 0.0
var _last := ""


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_bg = OWUi.panel(Color8(120, 220, 255))
	OWUi.place(self, _bg, RECT.position, RECT.size)
	_title = OWUi.label("", 28)
	OWUi.place(self, _title, RECT.position + Vector2(22, 12), Vector2(RECT.size.x - 44, 38))
	_sub = OWUi.label("", 15, OWUi.DIM)
	OWUi.place(self, _sub, RECT.position + Vector2(24, 50), Vector2(RECT.size.x - 48, 22))
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.fit_content = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override("normal_font_size", 17)
	_text.add_theme_font_size_override("bold_font_size", 19)
	_text.add_theme_color_override("default_color", OWUi.TEXT)
	_text.add_theme_constant_override("line_separation", 3)
	OWUi.place(self, _text, RECT.position + Vector2(22, 82), Vector2(RECT.size.x - 40, RECT.size.y - 96))


## Panel kürzer machen (z. B. wenn darunter ein Menü liegt)
func set_height(h: float) -> void:
	_bg.size.y = h
	_text.size.y = h - 96.0


func show_now() -> void:
	_t = 0.0
	_update()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or game == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = REFRESH
		_update()


func _update() -> void:
	var d := OWDefs.body(body)
	_title.text = str(d["name"]) if game.opened.get(body, false) else "Unbekannt"
	_title.add_theme_color_override("font_color", d["col"])
	_sub.text = _kind_text(body)
	var s := _content()
	if s != _last:
		_last = s
		_text.text = s


func _kind_text(k: String) -> String:
	var d := OWDefs.body(k)
	var art := {"planet": "Planet", "mond": "Mond", "station": "Raumstation", "asteroid": "Asteroid", "stern": "Stern"}
	var t := str(art.get(str(d["art"]), ""))
	if int(d["slots"]) > 0:
		var used := 0
		for s in game.slots[k]:
			if s["b"] != "":
				used += 1
		t += " · %d von %d Plätzen belegt" % [used, int(d["slots"])]
	return t


static func c(col: Color, s: String) -> String:
	return "[color=#%s]%s[/color]" % [col.to_html(false), s]


func _res(r: String, s: String) -> String:
	return c(OWDefs.RES_COLOR[r], s)


func _content() -> String:
	var d := OWDefs.body(body)
	if body == "sonne":
		return _sun_text()
	if not game.opened.get(body, false):
		var t := str(d["desc"]) + "\n\n" + c(OWUi.GOLD, "Unerforscht.") + "\n"
		for p in OWDefs.PROBES:
			if body in p["opens"]:
				t += "Starte die %s – " % str(p["name"])
				t += "von der Orbitalwerft." if str(p["from"]) == "all" else "von der Startrampe auf der Erde."
		return t
	if (body == "werft" or body == "helios") and not game.stations.get(body, false):
		var cost := game.station_cost(body)
		var ok := game.can_pay("all", cost)
		var t := str(d["desc"]) + "\n\n" + c(OWUi.GOLD, "Kernmodul fehlt.") + "\nKosten: " + c(OWUi.TEXT if ok else OWUi.BAD, OWDefs.cost_text(cost))
		t += "\n\n" + (c(StonehubStyle.ACCENT, "A: Kernmodul bauen") if ok else c(OWUi.DIM, "Aus dem All-Lager zu bezahlen."))
		return t
	if mode == "build":
		return _build_text(build_key) + _footer()
	if mode == "body":
		return str(d["desc"]) + _footer()
	var s: Dictionary = game.slots[body][slot]
	if s["b"] == "":
		var t := c(OWUi.DIM, "Freier Bauplatz %d" % (slot + 1)) + "\n" + str(d["desc"]) + "\n\n" + c(StonehubStyle.ACCENT, "A: bauen")
		var opts := game.buildable(body)
		if not opts.is_empty():
			var names: Array[String] = []
			for b in opts:
				names.append(str(OWDefs.building(b)["name"]))
			t += "\n" + c(OWUi.DIM, "Möglich: " + ", ".join(names))
		return t + _footer()
	return _slot_text(s) + _footer()


func _build_text(b: String) -> String:
	if b == "":
		return ""
	var bd := OWDefs.building(b)
	var t := "[b]%s[/b]\n%s\n" % [bd["name"], bd["desc"]]
	t += _io_text(b, 1, 1.0)
	var cost := game.build_cost(b, 0)
	var ok := game.can_pay(game.cost_pool(body), cost)
	t += "\nKosten: " + c(OWUi.TEXT if ok else OWUi.BAD, OWDefs.cost_text(cost))
	if not ok:
		t += "\n" + c(OWUi.DIM, "aus dem Lager " + ("der Erde" if game.cost_pool(body) == "erde" else "im All"))
	return t


## Erzeugung und Verbrauch bei Stufe lvl und Auslastung f
func _io_text(b: String, lvl: int, f: float) -> String:
	var bd := OWDefs.building(b)
	var m := float(lvl) if b == "replikator" else OWGame.level_mult(lvl)
	var bonus := game.out_bonus(b, body)
	var outs: Array[String] = []
	var ins: Array[String] = []
	for r in bd["io"]:
		var v := float(bd["io"][r]) * m
		if r == "energie":
			if v > 0.0:
				outs.append(_res("energie", "+" + OWDefs.power(v * bonus * f)))
			else:
				ins.append(_res("energie", OWDefs.power(-v)))
		elif v > 0.0:
			outs.append(_res(r, "%s %s" % [OWDefs.rate(v * bonus * f), OWDefs.RES_NAME[r]]))
		else:
			ins.append(_res(r, "%s %s" % [OWDefs.rate(v * f), OWDefs.RES_NAME[r]]))
	match b:
		"segmentfabrik":
			outs.append(c(Color8(255, 200, 80), "%s Segmente/min" % OWDefs.fmt(40.0 * m * f / OWDefs.SEGMENT_METAL * 60.0, 1)))
			ins.append(_res("metall", "%s Metall" % OWDefs.rate(-40.0 * m * f)))
		"katapult":
			outs.append(c(Color8(255, 200, 80), "bis %s Segmente/min" % OWDefs.fmt(game.segment_rate_cap(lvl) * 60.0, 1)))
			ins.append(_res("treibstoff", "%s t Treibstoff je Segment" % OWDefs.fmt(OWDefs.SEGMENT_FUEL)))
		"dock":
			outs.append(c(Color8(120, 255, 170), "bis %s t/s zur Werft" % OWDefs.fmt(game.dock_cap(lvl), 1)))
			ins.append(_res("treibstoff", "%s t Treibstoff je t" % OWDefs.fmt(OWDefs.DOCK_FUEL, 2)))
	var t := ""
	if not outs.is_empty():
		t += "Erzeugt: " + "  ".join(outs) + "\n"
	if not ins.is_empty():
		t += "Braucht: " + "  ".join(ins) + "\n"
	return t


func _slot_text(s: Dictionary) -> String:
	var b := str(s["b"])
	var bd := OWDefs.building(b)
	var lvl := int(s["lvl"])
	var st: Dictionary = game.status[body][slot]
	var t := "[b]%s[/b]  %s\n" % [bd["name"], c(StonehubStyle.ACCENT, "Stufe %d" % lvl)]
	var why := str(st["why"])
	if why != "":
		t += c(OWUi.BAD if why.begins_with("Zu wenig") else OWUi.GOLD, why) + "\n"
	else:
		t += c(Color8(120, 255, 140), "Läuft") + "\n"
	var f := float(st["f"])
	if b in ["kraftwerk", "solar"]:
		f = 1.0
	t += _io_text(b, lvl, f if not (b in ["dock", "katapult"]) else 1.0)
	match b:
		"raketenwerft":
			t += "Raketen bereit: %s\n" % c(OWUi.TEXT, "%d / %d" % [game.rockets, game.rocket_cap()])
			t += "Eine Rakete: %s · %s Metall\n" % [OWDefs.duration(game.rocket_time()), OWDefs.t(OWDefs.ROCKET_COST)]
		"rampe":
			var fc := game.fracht_cost()
			t += "Nutzlast: %s · Pause %s\n" % [OWDefs.t(game.payload()), OWDefs.duration(game.launch_pause())]
			t += "Treibstoff je Fracht: %s" % _res("treibstoff", OWDefs.t(float(fc["erde_t"])) + " Erde")
			if float(fc["all_t"]) > 0.0:
				t += " + " + _res("treibstoff", OWDefs.t(float(fc["all_t"])) + " All")
			t += "\n"
			if game.automatik_unlocked:
				t += "Startautomatik: %s\n" % (c(Color8(120, 255, 140), "An") if game.automatik else c(OWUi.DIM, "Aus"))
			t += c(StonehubStyle.ACCENT, "A: Startliste") + "\n"
		"replikator":
			if lvl < OWDefs.REP_MAX:
				t += "Wächst von selbst: nächste Stufe %s · %s Metall\n" % [OWDefs.pct(minf(float(s["p"]), 1.0)), OWDefs.t(OWGame.rep_grow_cost(lvl))]
			else:
				t += c(OWUi.GOLD, "Voll ausgebaut (Stufe %d)" % OWDefs.REP_MAX) + "\n"
		"dock":
			t += "Lager %s: %s\n" % [OWDefs.body(body)["name"], _pool_text(body)]
		"katapult":
			t += "Segmente bereit: %s\n" % OWDefs.fmt(floorf(game.seg_stock))
	var nxt := 0
	for m in OWDefs.MILESTONES:
		if lvl < m:
			nxt = m
			break
	if b != "replikator" and nxt > 0:
		t += c(OWUi.DIM, "Stufe %d: Leistung × 2" % nxt) + "\n"
	var uc := game.upgrade_cost(body, slot)
	if not uc.is_empty():
		var ok := game.can_pay(game.cost_pool(body), uc)
		t += "\nAusbau auf Stufe %d: %s" % [lvl + 1, c(OWUi.TEXT if ok else OWUi.BAD, OWDefs.cost_text(uc))]
	return t


func _pool_text(p: String) -> String:
	var parts: Array[String] = []
	for r in game.pools[p]:
		var v := float(game.pools[p][r])
		if v >= 0.5:
			parts.append(_res(str(r), "%s %s" % [OWDefs.t(v), OWDefs.RES_NAME[r]]))
	return ", ".join(parts) if not parts.is_empty() else c(OWUi.DIM, "leer")


func _footer() -> String:
	var gk := game.grid_of(body)
	var g: Dictionary = game.grid[gk]
	var t := "\n\n" + c(OWUi.DIM, "Netz %s: " % ("Erde" if gk == "erde" else "All"))
	var ok := float(g["s"]) >= 0.999
	t += c(OWDefs.RES_COLOR["energie"] if ok else OWUi.BAD, "%s / %s" % [OWDefs.power(float(g["prod"])), OWDefs.power(float(g["need"]))])
	if body in OWDefs.ASTEROIDS:
		t += "\n" + c(OWUi.DIM, "Lager hier: ") + _pool_text(body)
	return t


func _sun_text() -> String:
	var t := str(OWDefs.body("sonne")["desc"]) + "\n\n"
	t += "[b]Dyson-Sphäre[/b]  %s\n" % c(Color8(255, 200, 80), OWDefs.pct(game.dyson_frac()))
	t += "Segmente: %s / %s\n" % [OWDefs.fmt(float(game.segments)), OWDefs.fmt(float(OWDefs.DYSON_TOTAL))]
	t += "Bereit zum Start: %s\n" % OWDefs.fmt(floorf(game.seg_stock))
	t += "Energie der Sphäre: %s\n" % _res("energie", OWDefs.power(float(game.segments) * OWDefs.SEGMENT_POWER * (1.0 + 0.2 * game.tech("solar"))))
	if not game.stations.get("helios", false):
		t += "\n" + c(OWUi.DIM, "Segmente entstehen an der Helios-Station nahe der Sonne.")
	if game.can_prestige():
		t += "\n" + c(OWUi.GOLD, "Neues Sonnensystem möglich: +%d Sternkarten" % game.prestige_gain())
		t += "\n" + c(OWUi.DIM, "(Übersicht mit Select)")
	else:
		t += "\n" + c(OWUi.DIM, "Ab %s ist ein neues Sonnensystem möglich." % OWDefs.pct(OWDefs.PRESTIGE_MIN))
	return t
