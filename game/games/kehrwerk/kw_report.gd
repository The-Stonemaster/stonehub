class_name KWReport
extends Control
## Feierabend-Tafel: Abrechnung des Tages, bester Roboter, Stand der Viertel, Wetter für morgen – und das
## Hafenfest, wenn alle Projekte stehen.

signal done

var game: KWGame
var party := false
var active := false
var _opened := -1
var _t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func open(fest := false) -> void:
	party = fest
	active = true
	visible = true
	_t = 0.0
	_opened = Engine.get_process_frames()


func close() -> void:
	active = false
	visible = false


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	queue_redraw()
	if Engine.get_process_frames() != _opened and _t > 0.3 and (Input.is_action_just_pressed("kw_a") or Input.is_action_just_pressed("kw_b")):
		finish()


func finish() -> void:
	if active:
		StonehubSound.play("kw_accept", -3.0)
		close()
		done.emit()


func _draw() -> void:
	if game == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.10, 0.18, 0.62))
	if party:
		_fest()
		return
	KWUi.plate(self, Rect2(120, 60, 1040, 670), KWUi.TEAL, 18)
	KWUi.text(self, Vector2(156, 118), "Feierabend, Tag %d" % game.day, 36)
	KWUi.box(self, Rect2(150, 144, 560, 516), KWUi.CREAM, KWUi.INK, 12, 2)
	var b: Dictionary = game.history[-1] if not game.history.is_empty() else {}
	KWBook.ledger(self, Vector2(176, 186), b, 508)
	KWUi.text(self, Vector2(740, 170), "Fleißigster Roboter", 16, KWUi.GOLD)
	var best: KWRobot = null
	for r in game.robots:
		if best == null or r.today > best.today:
			best = r
	if best != null:
		KWUi.box(self, Rect2(740, 184, 390, 128), Color(KWUi.DEEP, 0.5), Color.TRANSPARENT, 12)
		KWArt.robot(self, Vector2(806, 292), best.model, 1.0, _t, true, false, 1.0, false, 0.6, 1.9)
		KWUi.text(self, Vector2(880, 232), best.title, 24)
		KWUi.text(self, Vector2(880, 260), "%d Einheiten geräumt" % int(best.today), 16, KWUi.DIM)
	KWUi.text(self, Vector2(740, 346), "Deine Viertel", 16, KWUi.GOLD)
	var y := 372.0
	for i in game.towns.size():
		if game.open_towns[i]:
			KWUi.text(self, Vector2(740, y), str(KWDefs.DISTRICTS[i]["name"]), 16)
			KWUi.bar(self, Rect2(910, y - 11, 160, 12), game.towns[i].clean(), KWUi.MINT)
			KWUi.text(self, Vector2(1080, y), "%d %%" % int(game.towns[i].clean() * 100.0), 16)
			y += 28
	KWUi.text(self, Vector2(740, 548), "Morgen", 16, KWUi.GOLD)
	KWUi.weather_icon(self, Vector2(764, 588), game.forecast, 18)
	KWUi.text(self, Vector2(806, 582), str(KWDefs.WEATHER[game.forecast][0]), 20)
	KWUi.para(self, Vector2(806, 606), str(KWDefs.WEATHER[game.forecast][1]), 15, KWUi.DIM, 320)
	KWUi.keys(self, Vector2(156, 696), [["A", "Nächster Tag"]], 18)


func _fest() -> void:
	for i in 60:
		var f := fposmod(_t * (0.12 + i % 5 * 0.03) + i * 0.137, 1.0)
		var p := Vector2(fposmod(i * 211.0, 1280.0) + sin(_t * 2.0 + i) * 18.0, f * 840.0 - 20.0)
		draw_rect(Rect2(p, Vector2(9, 6)), [KWUi.CORAL, KWUi.GOLD, KWUi.MINT, KWUi.CREAM][i % 4])
	KWUi.plate(self, Rect2(240, 130, 800, 520), KWUi.TEAL, 20)
	KWUi.text(self, Vector2(240, 212), "Hafenfest!", 56, KWUi.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 800)
	KWUi.para(self, Vector2(310, 268), "Der Leuchtturm brennt, die Fähre legt an, und auf dem Pavillon spielt jemand sehr laut und fast richtig. Die Stadt gehört wieder den Menschen, den Möwen und deiner Kolonne.", 20, KWUi.CREAM, 660)
	for i in 6:
		KWArt.robot(self, Vector2(330 + i * 124, 488 - absf(sin(_t * 5.0 + i)) * 16.0), KWDefs.MODEL_ORDER[i], 1.0 if i < 3 else -1.0, _t + i, true, false, 1.0, false, 0.0, 1.9)
	KWUi.text(self, Vector2(240, 552), "%d Tage · %d Einheiten Schrott · %d Aufträge" % [game.day, int(game.stats["gesammelt"]), int(game.stats["auftraege"])], 19, KWUi.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 800)
	KWUi.keys(self, Vector2(536, 610), [["A", "Weiterarbeiten"]], 18)
