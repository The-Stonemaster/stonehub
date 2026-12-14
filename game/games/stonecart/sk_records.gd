class_name SKRecords
extends Control
## Rekorde: Bestzeiten und beste Runden im Zeitfahren je Strecke, Pokale und Wertung je Klasse.
## B oder A schließt.

signal back

var active := false
var _opened := -1


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func open(save: SKSave) -> void:
	for c in get_children():
		c.queue_free()
	add_child(SKUi.dim_rect(0.6))
	var box := SKUi.panel()
	SKUi.place(self, box, Vector2(80, 40), Vector2(1120, 720))
	var band := SKMenu._Checker.new()
	SKUi.place(box, band, Vector2(14, 12), Vector2(1092, 12))
	SKUi.place(box, SKUi.label("Rekorde", 36, SKUi.TEXT, 6), Vector2(30, 30))
	SKUi.place(box, SKUi.label("Zeitfahren", 22, SKUi.GOLD, 3), Vector2(34, 92))
	SKUi.place(box, SKUi.label("Bestzeit", 18, SKUi.DIM), Vector2(380, 96))
	SKUi.place(box, SKUi.label("Beste Runde", 18, SKUi.DIM), Vector2(560, 96))
	SKUi.place(box, SKUi.label("Fahrer", 18, SKUi.DIM), Vector2(760, 96))
	var y := 132.0
	for tid: String in SKDefs.TRACK_ORDER:
		var r := save.record(tid)
		SKUi.place(box, SKUi.label(str(SKTracks.get_def(tid)["name"]), 22, SKUi.TEXT), Vector2(34, y))
		SKUi.place(box, SKUi.label(SKUi.fmt_time(float(r.get("zeit", 0.0))), 22, SKUi.TEXT), Vector2(380, y))
		SKUi.place(box, SKUi.label(SKUi.fmt_time(float(r.get("runde", 0.0))), 22, SKUi.TEXT), Vector2(560, y))
		var who := "–" if r.is_empty() else "%s · %s" % [SKDefs.char_def(str(r.get("fahrer", "")))["name"], SKDefs.kart_def(str(r.get("kart", "")))["name"]]
		SKUi.place(box, SKUi.label(who, 18, SKUi.DIM), Vector2(760, y + 3))
		y += 42.0
	y += 26.0
	SKUi.place(box, SKUi.label("Grand Prix · %s" % SKDefs.CUP_NAME, 22, SKUi.GOLD, 3), Vector2(34, y))
	y += 44.0
	for c: Dictionary in SKDefs.CLASSES:
		var cid := str(c["id"])
		var p: Dictionary = save.pokale.get(cid, {})
		SKUi.place(box, SKUi.label(str(c["name"]), 22, SKUi.TEXT), Vector2(34, y))
		var txt := "noch kein Pokal"
		var col := SKUi.DIM
		if not p.is_empty():
			txt = "%s  ·  Wertung %s  ·  %d Punkte" % [str(p["pokal"]).capitalize(), p["wertung"], int(p.get("punkte", 0))]
			col = {"gold": SKUi.GOLD, "silber": SKUi.SILVER, "bronze": SKUi.BRONZE}.get(str(p["pokal"]), SKUi.TEXT)
		if cid == "spiegel" and not save.mirror_unlocked():
			txt = "gesperrt – Gold im 150-ccm-Pokal schaltet die Spiegel-Klasse frei"
		SKUi.place(box, SKUi.label(txt, 20, col), Vector2(380, y + 2))
		y += 40.0
	SKUi.place(box, SKUi.hints([["B", "Zurück"]]), Vector2(30, 672))
	active = true
	visible = true
	_opened = Engine.get_process_frames()


func close() -> void:
	active = false
	visible = false


func _process(_delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	if Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("sk_menu_back", -3.0)
		back.emit()
