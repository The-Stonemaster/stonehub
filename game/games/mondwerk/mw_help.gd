class_name MWHelp
extends Control
## Steuerung auf einen Blick (Steam Deck und Tastatur). B schließt.

const ROWS := [
	["Drohne fliegen", "linker Stick", "W A S D"],
	["Feld für Feld", "Steuerkreuz", "Pfeiltasten"],
	["Schneller fliegen", "RT halten", "Umschalt"],
	["Bauen – gehalten: Bänder ziehen", "A", "Leertaste / Enter"],
	["Info zum Gebäude (nichts gewählt)", "A", "Leertaste / Enter"],
	["Abreißen – gehalten: mehrere", "X", "X / Entf"],
	["Drehen", "Y", "R"],
	["Gebäude wählen", "LB / RB", "Q / E"],
	["Auswahl aufheben", "B", "Rücktaste"],
	["Pipette (Gebäude übernehmen)", "LT", "F"],
	["Zoom", "rechter Stick hoch / runter", "+ / −"],
	["Missionen", "Select", "Tab"],
	["Pause", "Start", "Esc / P"],
]


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func setup() -> void:
	add_child(MWUi.dim_rect(0.72))
	var p := MWHud.box(Color(0.03, 0.05, 0.07, 0.96))
	MWUi.place(self, p, Vector2(150, 60), Vector2(980, 680))
	MWUi.place(self, MWUi.label("Steuerung", 34), Vector2(180, 76))
	MWUi.place(self, MWUi.label("Steam Deck", 17, MWUi.GOLD), Vector2(600, 130))
	MWUi.place(self, MWUi.label("Tastatur", 17, MWUi.GOLD), Vector2(900, 130))
	for i in ROWS.size():
		var y := 162 + i * 38
		MWUi.place(self, MWUi.label(ROWS[i][0], 19), Vector2(180, y))
		MWUi.place(self, MWUi.label(ROWS[i][1], 19, MWUi.DIM), Vector2(600, y))
		MWUi.place(self, MWUi.label(ROWS[i][2], 19, MWUi.DIM), Vector2(900, y))
	MWUi.place(self, MWUi.hints([["B", "Zurück"]], 16), Vector2(180, 700))
