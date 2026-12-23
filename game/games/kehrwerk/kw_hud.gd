class_name KWHud
extends Control
## Anzeige über dem Viertel: Tag, Uhr, Wetter, Taler, Ansehen, Lager, Viertel mit Sauberkeit, Teamliste,
## laufende Aufträge, Brief des Stadtrats, Infotafel zum Zeiger, Einblendungen und Tastenzeile.

const TOAST_TIME := 3.6

var game: KWGame
var view: KWView
var tempo := 1
var footer: Array = []
var toasts: Array[Dictionary] = []
var _redraw := 0.0
var _money := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func toast(head: String, body: String, col := KWUi.GOLD) -> void:
	if toasts.size() > 3:
		toasts.pop_front()
	toasts.append({"head": head, "body": body, "col": col, "t": 0.0})


func snap_money() -> void:
	_money = game.money


func _process(delta: float) -> void:
	if game == null or not is_visible_in_tree():
		return
	if not toasts.is_empty():
		toasts[0]["t"] = float(toasts[0]["t"]) + delta * (1.0 if toasts.size() < 2 else 1.6)
		if float(toasts[0]["t"]) > TOAST_TIME:
			toasts.pop_front()
	_money = lerpf(_money, game.money, minf(1.0, delta * 8.0))
	# Einblendungen laufen mit 30 Bildern je Sekunde, sonst reichen 20; hinter Buch und Pause 5
	_redraw -= delta
	if _redraw <= 0.0:
		_redraw = 1.0 / (30.0 if not toasts.is_empty() else (5.0 if view.paused else 20.0))
		queue_redraw()


func _draw() -> void:
	if game == null:
		return
	_top()
	_team()
	_jobs()
	_letter()
	_info()
	_toast()
	KWUi.box(self, Rect2(0, 752, 1280, 48), Color(KWUi.DEEP, 0.82))
	KWUi.keys(self, Vector2(24, 776), footer, 16)


func _top() -> void:
	KWUi.plate(self, Rect2(12, 8, 300, 48))
	KWUi.text(self, Vector2(28, 39), "Tag %d" % game.day, 21, KWUi.GOLD)
	KWUi.text(self, Vector2(104, 39), KWDefs.clock(game.hour), 21)
	KWUi.weather_icon(self, Vector2(188, 32), game.weather)
	KWUi.text(self, Vector2(209, 38), "›", 20, KWUi.DIM)
	KWUi.weather_icon(self, Vector2(236, 32), game.forecast, 8.0)
	var tx := "II" if tempo == 0 else "×%d" % tempo
	KWUi.text(self, Vector2(262, 39), tx, 21, KWUi.CORAL if tempo != 1 else KWUi.DIM, HORIZONTAL_ALIGNMENT_CENTER, 40)
	KWUi.plate(self, Rect2(320, 8, 176, 48))
	KWUi.coin(self, Vector2(345, 32), 12)
	KWUi.text(self, Vector2(364, 39), KWDefs.money(_money), 21)
	KWUi.plate(self, Rect2(504, 8, 108, 48))
	KWUi.star(self, Vector2(528, 32), 12, KWUi.GOLD)
	KWUi.text(self, Vector2(546, 39), str(game.rep), 21)
	KWUi.plate(self, Rect2(620, 8, 250, 48))
	var f := game.stored() / game.storage_max()
	KWUi.text(self, Vector2(636, 28), "Lager", 14, KWUi.DIM)
	KWUi.text(self, Vector2(636, 28), "%d / %d" % [int(game.stored()), int(game.storage_max())], 14, KWUi.BAD if f > 0.92 else KWUi.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 218)
	var x := 636.0
	KWUi.box(self, Rect2(x, 35, 218, 12), Color(0, 0, 0, 0.35), Color.TRANSPARENT, 5)
	for m in 5:
		var n := (game.raw[m] + game.goods[m]) / maxf(game.storage_max(), game.stored()) * 218.0
		draw_rect(Rect2(x, 36, n, 10), KWDefs.MAT_COL[KWDefs.MATS[m]])
		x += n
	KWUi.plate(self, Rect2(878, 8, 390, 48))
	KWUi.keys(self, Vector2(890, 32), [["LB", ""]], 14)
	KWUi.keys(self, Vector2(1224, 32), [["RB", ""]], 14)
	var c := game.towns[view.town].clean()
	KWUi.text(self, Vector2(934, 28), str(KWDefs.DISTRICTS[view.town]["name"]), 17)
	KWUi.text(self, Vector2(934, 28), "%d %% sauber" % int(c * 100.0), 15, KWUi.MINT, HORIZONTAL_ALIGNMENT_RIGHT, 278)
	KWUi.bar(self, Rect2(934, 36, 278, 9), c, KWUi.MINT)


func _team() -> void:
	var list: Array[KWRobot] = []
	for r in game.robots:
		if r.town == view.town:
			list.append(r)
	var shown := mini(list.size(), 8)
	KWUi.box(self, Rect2(12, 66, 212, 34 + shown * 27), Color(KWUi.DEEP, 0.72), Color.TRANSPARENT, 12)
	KWUi.text(self, Vector2(24, 88), "Team hier", 15, KWUi.GOLD)
	KWUi.text(self, Vector2(24, 88), "%d von %d" % [list.size(), game.robots.size()], 14, KWUi.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 188)
	for i in shown:
		var r := list[i]
		var y := 96.0 + i * 27
		if r.id == view.selected:
			KWUi.box(self, Rect2(16, y, 204, 25), Color(KWUi.CORAL, 0.55), Color.TRANSPARENT, 8)
		var col := KWUi.BAD if r.job == KWRobot.Job.BROKEN or r.health < 0.25 else (KWUi.GOLD if r.job == KWRobot.Job.WAIT else KWUi.CREAM)
		KWUi.text(self, Vector2(24, y + 18), r.title, 15, col, HORIZONTAL_ALIGNMENT_LEFT, 68)
		KWUi.text(self, Vector2(97, y + 18), "Lager voll" if r.job == KWRobot.Job.WAIT else str(KWRobot.JOB_TEXT[r.job]), 12, KWUi.DIM, HORIZONTAL_ALIGNMENT_LEFT, 80)
		KWUi.bar(self, Rect2(180, y + 6, 34, 5), r.battery, KWUi.MINT)
		KWUi.bar(self, Rect2(180, y + 14, 34, 5), r.health, KWUi.GOLD if r.health > 0.3 else KWUi.BAD)


func _jobs() -> void:
	if game.contracts.is_empty():
		return
	var h := 32.0 + game.contracts.size() * 42
	KWUi.box(self, Rect2(1016, 66, 252, h), Color(KWUi.DEEP, 0.72), Color.TRANSPARENT, 12)
	KWUi.text(self, Vector2(1028, 88), "Aufträge", 15, KWUi.GOLD)
	for i in game.contracts.size():
		var c := game.contracts[i]
		var y := 96.0 + i * 42
		KWUi.text(self, Vector2(1028, y + 14), KWGame.contract_text(c), 13, KWUi.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 228)
		var have := float(c["stand"]) if c["art"] != "liefern" else game.goods[int(c["was"])]
		KWUi.bar(self, Rect2(1028, y + 21, 160, 7), have / float(c["ziel"]), KWUi.MINT if have >= float(c["ziel"]) else KWUi.CORAL)
		KWUi.text(self, Vector2(1196, y + 30), "%d T." % int(c["tage"]) if int(c["tage"]) > 1 else "heute", 13, KWUi.DIM if int(c["tage"]) > 1 else KWUi.BAD)


func _letter() -> void:
	if game.letter >= KWDefs.LETTERS.size():
		return
	var l: Dictionary = KWDefs.LETTERS[game.letter]
	KWUi.plate(self, Rect2(12, 616, 352, 124), KWUi.CREAM, 10)
	KWUi.text(self, Vector2(30, 643), "Brief vom Stadtrat", 13, KWUi.CORAL.darkened(0.2))
	KWUi.text(self, Vector2(30, 666), str(l["titel"]), 20, KWUi.INK)
	KWUi.para(self, Vector2(30, 686), str(l["text"]), 14, KWUi.INK.lightened(0.15), 318)
	var v := game.letter_value(str(l["key"]))
	KWUi.bar(self, Rect2(30, 720, 230, 8), v / float(l["wert"]), KWUi.CORAL)
	KWUi.text(self, Vector2(268, 729), "%d / %d" % [int(minf(v, float(l["wert"]))), int(l["wert"])], 13, KWUi.INK, HORIZONTAL_ALIGNMENT_RIGHT, 78)


func _info() -> void:
	var r: KWRobot = null
	for o in game.robots:
		if o.id == view.selected and o.town == view.town:
			r = o
	var box := Rect2(940, 616, 328, 124)
	if r != null:
		KWUi.plate(self, box)
		KWUi.text(self, Vector2(958, 643), r.title, 20)
		KWUi.text(self, Vector2(958, 643), "%s · Stufe %d" % [r.def()["name"], r.level], 14, KWUi.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 292)
		KWUi.text(self, Vector2(958, 663), "%s · %s" % [KWRobot.JOB_TEXT[r.job], KWDefs.TRAITS[r.trait_key][0]], 14, KWUi.DIM)
		var rows := [["Akku", r.battery, KWUi.MINT], ["Zustand", r.health, KWUi.GOLD if r.health > 0.3 else KWUi.BAD],
			["Laune", r.mood, KWUi.CORAL], ["Ladung", r.carried() / r.capacity(), Color8(150, 190, 230)]]
		for i in 4:
			var p := Vector2(958 + (i % 2) * 150, 686 + (i / 2) * 26)
			KWUi.text(self, p, str(rows[i][0]), 13, KWUi.CREAM)
			KWUi.bar(self, Rect2(p.x + 58, p.y - 8, 76, 8), float(rows[i][1]), rows[i][2])
		return
	var c := view.cursor_cell()
	var t := game.towns[view.town]
	if not t.inside(c):
		return
	var i := t.idx(c)
	var head := ""
	var body := ""
	var m := -1
	if t.solid[i] == 1:
		for o in t.objects:
			if Rect2i(int(o["x"]), int(o["y"]), int(o["w"]), int(o["h"])).has_point(c):
				var art := str(o["art"])
				if art == "depot":
					head = "Werkhof"
					body = "Hier wird abgeladen, geladen und gewartet. A öffnet den Werkhof."
				elif art.begins_with("projekt:"):
					var k := art.substr(8)
					var pr: Dictionary = KWDefs.PROJECTS[k]
					head = str(pr["name"])
					body = str(pr["text"]) if game.built.has(k) else "Ruine. %s" % (game.project_block(k) if game.project_block(k) != "" else "Bereit zum Aufbau! A öffnet das Projekt.")
	elif t.mat[i] != 0:
		m = t.mat[i] - 1
		head = KWDefs.MAT_NAME[KWDefs.MATS[m]]
		body = "%d Einheiten. %s" % [ceili(t.amount[i]), "Fähnchen: wird zuerst geräumt." if t.flags.has(c) else _who(m, t, i)]
	if head == "":
		return
	KWUi.plate(self, box)
	if m >= 0:
		KWUi.mat_icon(self, Vector2(970, 638), m, 10)
	KWUi.text(self, Vector2(992 if m >= 0 else 958, 645), head, 20)
	KWUi.para(self, Vector2(958, 671), body, 15, KWUi.DIM, 292)


func _who(m: int, t: KWTown, i: int) -> String:
	var names: Array[String] = []
	for k in KWDefs.MODEL_ORDER:
		var d: Dictionary = KWDefs.MODELS[k]
		if float(d["kann"][KWDefs.MATS[m]]) >= 0.35 and t.reach[str(d["weg"])][i] != 0:
			names.append(str(d["name"]))
	return "Geeignet: " + ", ".join(names) + "."


func _toast() -> void:
	if toasts.is_empty():
		return
	var e := toasts[0]
	var t := float(e["t"])
	var k := clampf(minf(t * 5.0, (TOAST_TIME - t) * 5.0), 0.0, 1.0)
	var w := maxf(300.0, maxf(KWUi.text_w(str(e["head"]), 21), KWUi.text_w(str(e["body"]), 15)) + 48.0)
	var p := Vector2(640.0 - w * 0.5, 66.0 - (1.0 - k) * 90.0)
	KWUi.plate(self, Rect2(p, Vector2(w, 60)), KWUi.DEEP)
	KWUi.text(self, p + Vector2(0, 28), str(e["head"]), 21, e["col"], HORIZONTAL_ALIGNMENT_CENTER, w)
	KWUi.text(self, p + Vector2(0, 49), str(e["body"]), 15, KWUi.CREAM, HORIZONTAL_ALIGNMENT_CENTER, w)
