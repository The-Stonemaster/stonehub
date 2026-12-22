class_name SLHelp
extends Control
## Steuerung und Fahrtechnik (aus dem Titelbild und der Pause). B oder A schließt.

signal back

const ROWS := [
	["Lenken", "linker Stick (Mitte = Hände locker)", "A / D"],
	["Gas / Bremse", "R2 / L2", "W / S"],
	["Handbremse", "X", "Leertaste"],
	["Kupplung (tippen = Kupplungskick)", "L1", "Umschalt"],
	["Hochschalten / Runterschalten", "R1 / A", "E / Q"],
	["Umsehen", "rechter Stick", "Pfeiltasten"],
	["Kamera wechseln", "Y", "C"],
	["Aufgabe neu starten", "Y eine Sekunde halten", "C halten"],
	["Karte (Freie Fahrt)", "Select", "M"],
	["Pause", "Start", "Esc / P"],
]

const TIPS := [
	"Punkte: Ab 12° Driftwinkel und 30 km/h zählt der Drift. Wer länger als 4 Sekunden nicht driftet, beendet die Serie – die Punkte werden gutgeschrieben. Wand, Dreher und Zurücksetzen verwerfen sie.",
	"Einleiten: zügig anbremsen und einlenken, kurz die Handbremse ziehen, oder Kupplung antippen und Vollgas geben.",
	"Halten: gegenlenken und den Winkel mit dem Gas steuern. Stick loslassen heißt Hände locker – die Räder stellen sich selbst in Fahrtrichtung.",
	"Wechseln: Gas weg, das Heck schwingen lassen, dann wieder ans Gas. Jeder Richtungswechsel gibt +0,5 auf den Multiplikator.",
	"Rückwärts: im Stand aus dem ersten Gang runterschalten. Abgewürgt? Kupplung treten. Die Schaltautomatik gibt es in der Pause.",
]

var active := false
var _opened := -1


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(SLUi.dim_rect(0.72))
	var box := SLUi.panel()
	SLUi.place(self, box, Vector2(80, 40), Vector2(1120, 720))
	var band := SLMenu._Tread.new()
	SLUi.place(box, band, Vector2(14, 12), Vector2(1092, 12))
	SLUi.place(box, SLUi.label("Steuerung", 36, SLUi.TEXT, 6), Vector2(30, 30))
	SLUi.place(box, SLUi.label("Steam Deck", 19, SLUi.GOLD), Vector2(440, 82))
	SLUi.place(box, SLUi.label("Tastatur", 19, SLUi.GOLD), Vector2(860, 82))
	for i in ROWS.size():
		var r: Array = ROWS[i]
		var y := 112 + i * 31
		SLUi.place(box, SLUi.label(str(r[0]), 20, SLUi.TEXT), Vector2(34, y))
		SLUi.place(box, SLUi.label(str(r[1]), 20, SLUi.DIM), Vector2(440, y))
		SLUi.place(box, SLUi.label(str(r[2]), 20, SLUi.DIM), Vector2(860, y))
	SLUi.place(box, SLUi.label("Fahrtechnik", 24, SLUi.GOLD, 4), Vector2(30, 430))
	var y2 := 466.0
	for tip: String in TIPS:
		var l := SLUi.label("·  " + tip, 17, SLUi.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		SLUi.place(box, l, Vector2(34, y2), Vector2(1050, 50))
		y2 += 46.0 if tip.length() > 115 else 30.0
	SLUi.place(box, SLUi.hints([["B", "Zurück"]]), Vector2(30, 672))
	visible = false


func open() -> void:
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
		StonehubSound.play("sl_menu_back", -3.0)
		back.emit()
