class_name PEHelp
extends Control
## Übersicht der Steuerung (Titelmenü und Pause). A oder B = zurück.

signal back

const W := 960.0
const H := 680.0

## [Taste am Deck, Tastatur, Bedeutung]
const ROWS := [
	["L-Stick", "W A S D", "Fahren"],
	["R-Stick", "Maus", "Zielen (Drohnen: Ausschlag = Entfernung des Zielpunkts)"],
	["RT", "Linke Maus / Leertaste", "Feuern (Drohnen und Minions greifen den Zielpunkt an)"],
	["LT", "Rechte Maus / Umschalt", "Drohnen abstoßen · Predator: weit voraus blicken"],
	["Kreuz hoch/runter", "Pfeil hoch/runter", "Wert auswählen"],
	["Kreuz rechts", "Pfeil rechts, 1–8", "Punkt in den Wert stecken"],
	["LB / RB", "Z / V", "Neuen Panzer auswählen (ab Level 15, 30, 45)"],
	["Y", "F", "Zum ausgewählten Panzer weiterentwickeln"],
	["X", "E", "Auto-Feuer an/aus"],
	["B", "C", "Auto-Drehen an/aus"],
	["Select", "K", "Sandbox: Level +1"],
	["Start", "Esc", "Pause"],
]

var active := false
var _opened := -1


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(PEUi.dim_rect(0.62))
	var pos := Vector2((1280.0 - W) / 2.0, (800.0 - H) / 2.0).round()
	PEUi.place(self, PEUi.panel(), pos, Vector2(W, H))
	PEUi.place(self, PEUi.label("Steuerung", 40), pos + Vector2(36, 20))
	PEUi.place(self, PEUi.label("Steam Deck", 17, PEUi.DIM), pos + Vector2(40, 80))
	PEUi.place(self, PEUi.label("Tastatur", 17, PEUi.DIM), pos + Vector2(250, 80))
	for i in ROWS.size():
		var r: Array = ROWS[i]
		var y := pos.y + 110.0 + i * 41.0
		PEUi.place(self, PEUi.key_icon(str(r[0])), Vector2(pos.x + 40, y))
		PEUi.place(self, PEUi.label(str(r[1]), 16, PEUi.DIM), Vector2(pos.x + 250, y + 5))
		PEUi.place(self, PEUi.label(str(r[2]), 18), Vector2(pos.x + 460, y + 3))
	PEUi.place(self, PEUi.hints([["B", "Zurück"]]), Vector2(pos.x + 36, pos.y + H - 52))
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
		StonehubSound.play("pe_menu_back", -2.0)
		back.emit()
