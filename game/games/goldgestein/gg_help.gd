class_name GGHelp
extends Control
## Steuerung je Fahrzeugart (L1/R1 blättert: Allgemein, Bagger, Muldenkipper, Radlader, Raupe) und Tipps zum
## Ablauf im Steinbruch. B oder A schließt.

signal back

const PAGES := [
	{"title": "Allgemein", "rows": [
		["Tablet (Karte, Anlage, Händler, Gold)", "Select", "Tab"],
		["Fahrzeug wechseln", "B", "V"],
		["Kamera: Verfolger / Führerhaus", "Y", "C"],
		["Umsehen an / aus (rechter Stick)", "R3 (oder L1 halten, außer Bagger)", "Strg + Pfeiltasten"],
		["Zoom (Verfolger)", "Steuerkreuz ↑ / ↓", "Bild ↑ / Bild ↓"],
		["Hupe · Arbeitslicht", "A · X", "H · L"],
		["Pause, Speichern, Bergen", "Start", "Esc"],
	], "tips": [
		"Graben → Waschen → Verkaufen: Goldkies (hellbraun) liegt unter dem Abraum (dunkelbraun). Abraum bringt nichts – schieb ihn beiseite oder kipp ihn auf eine Halde.",
		"Kippe den Kies in den Aufgabebunker der Anlage (Bühne über der Rampe). Die Rinnen halten das Gold, bis sie voll sind: im Tablet leeren, dann verkaufen.",
		"Die Waschberge landen auf der Halde hinter der Anlage. Wird sie zu hoch, steht die Anlage – Radlader oder Raupe tragen sie ab.",
	]},
	{"title": "Kettenbagger", "rows": [
		["Oberwagen schwenken", "linker Stick ← →", "A / D"],
		["Stiel aus / ein", "linker Stick ↑ / ↓", "W / S"],
		["Ausleger senken / heben", "rechter Stick ↑ / ↓", "↑ / ↓"],
		["Löffel ankippen / auskippen", "rechter Stick ← / →", "← / →"],
		["Linke Kette vor / zurück", "L2 / L1", "Q / Alt"],
		["Rechte Kette vor / zurück", "R2 / R1", "E / Umschalt"],
		["Fahren und drehen", "Steuerkreuz", "Bild ↑ / ↓ · Z / X"],
		["Fahrstufe", "L3", "G"],
	], "tips": [
		"ISO-Steuerung wie auf der Baustelle. Gegraben wird, wenn die Zähne durch den Boden gezogen werden – mit dem Stiel zur Maschine hin, Löffel dabei ankippen.",
		"Ein voller Löffel weit draußen über der Seite kann die Maschine kippen. Harter Kies und Fels bremsen die Hydraulik bis zum Stillstand.",
	]},
	{"title": "Muldenkipper", "rows": [
		["Gas / Bremse (im Stand: rückwärts)", "R2 / L2", "E / Q"],
		["Lenken", "linker Stick", "A / D"],
		["Mulde kippen / senken", "rechter Stick ↑ / ↓", "↑ / ↓"],
	], "tips": [
		"Beladen lässt sich vom Bagger oder Radlader. Je voller, desto schwerer und langsamer – bergauf braucht es Kraft.",
		"Zum Abkippen rückwärts bis an die Anschlagkante fahren (Vorderkipper: vorwärts) und die Mulde hochfahren.",
	]},
	{"title": "Radlader", "rows": [
		["Gas / Bremse (im Stand: rückwärts)", "R2 / L2", "E / Q"],
		["Lenken (Knicklenkung)", "linker Stick", "A / D"],
		["Hubgerüst heben / senken", "rechter Stick ↑ / ↓", "↑ / ↓"],
		["Schaufel ankippen / auskippen", "rechter Stick ← / →", "← / →"],
	], "tips": [
		"Schaufel flach auf den Boden, in den Haufen fahren, dabei ankippen und heben. Drehen die Räder durch, ist der Haufen zu fest.",
		"Hoch erhobene volle Schaufel: langsam fahren, sonst kippelt der Lader.",
	]},
	{"title": "Planierraupe", "rows": [
		["Vorwärts / rückwärts", "R2 / L2", "E / Q"],
		["Lenken (Ketten gegenläufig)", "linker Stick ← →", "A / D"],
		["Schild senken / heben", "rechter Stick ↓ / ↑", "↓ / ↑"],
		["Schild neigen", "rechter Stick ← →", "← / →"],
	], "tips": [
		"Schild knapp unter die Oberfläche senken und schieben – was über die Schildkante quillt, bleibt liegen.",
		"Zu viel Material vor dem Schild: die Ketten rutschen. Etwas anheben, dann weiter.",
	]},
]

var active := false
var page := 0
var _opened := -1
var _box: Panel


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(GGUi.dim_rect(0.72))
	visible = false


func _build() -> void:
	if _box != null:
		_box.queue_free()
	_box = GGUi.panel()
	GGUi.place(self, _box, Vector2(80, 40), Vector2(1120, 720))
	var band := GGTablet._Stripes.new()
	GGUi.place(_box, band, Vector2(14, 12), Vector2(1092, 12))
	var p: Dictionary = PAGES[page]
	GGUi.place(_box, GGUi.label("Steuerung – %s" % p["title"], 34, GGUi.TEXT, 6), Vector2(30, 30))
	GGUi.place(_box, GGUi.label("%d / %d" % [page + 1, PAGES.size()], 18, GGUi.DIM), Vector2(1000, 44))
	GGUi.place(_box, GGUi.label("Steam Deck", 19, GGUi.ACCENT), Vector2(470, 92))
	GGUi.place(_box, GGUi.label("Tastatur", 19, GGUi.ACCENT), Vector2(860, 92))
	var rows: Array = p["rows"]
	for i in rows.size():
		var r: Array = rows[i]
		var y := 124 + i * 36
		GGUi.place(_box, GGUi.label(str(r[0]), 20, GGUi.TEXT), Vector2(34, y))
		GGUi.place(_box, GGUi.label(str(r[1]), 20, GGUi.DIM), Vector2(470, y))
		GGUi.place(_box, GGUi.label(str(r[2]), 20, GGUi.DIM), Vector2(860, y))
	var y2 := 140.0 + rows.size() * 36.0
	GGUi.place(_box, GGUi.label("Tipps", 24, GGUi.ACCENT, 4), Vector2(30, y2))
	y2 += 38.0
	for tip: String in p["tips"]:
		var l := GGUi.label("·  " + tip, 17, GGUi.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		GGUi.place(_box, l, Vector2(34, y2), Vector2(1050, 60))
		y2 += 52.0 if tip.length() > 110 else 30.0
	GGUi.place(_box, GGUi.hints([["L1", ""], ["R1", "Blättern"], ["B", "Zurück"]]), Vector2(30, 672))


func open(start := 0) -> void:
	page = clampi(start, 0, PAGES.size() - 1)
	_build()
	active = true
	visible = true
	_opened = Engine.get_process_frames()


func close() -> void:
	active = false
	visible = false


func _process(_delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	if Input.is_action_just_pressed("sh_tab_next") or Input.is_action_just_pressed("sh_right"):
		page = wrapi(page + 1, 0, PAGES.size())
		StonehubSound.play("gg_menu_move", -4.0)
		_build()
	elif Input.is_action_just_pressed("sh_tab_prev") or Input.is_action_just_pressed("sh_left"):
		page = wrapi(page - 1, 0, PAGES.size())
		StonehubSound.play("gg_menu_move", -4.0)
		_build()
	elif Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("gg_menu_back", -3.0)
		back.emit()
