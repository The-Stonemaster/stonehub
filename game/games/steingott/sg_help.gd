class_name SGHelp
extends Control
## Steuerung auf einen Blick (Steam Deck und Tastatur). B schließt.

const ROWS := [
	["Zeiger bewegen", "linker Stick", "W A S D / Maus"],
	["Karte verschieben", "rechter Stick", "I J K L"],
	["Zoom zum Zeiger (bis zur ganzen Welt)", "LT / RT", "+ / − / Mausrad"],
	["Werkzeug wechseln", "LB / RB", "Q / E"],
	["Wirken (Gelände: gehalten malen)", "A", "Leertaste / Maustaste"],
	["Abbrechen", "B", "Rücktaste"],
	["Art / Geländeart wählen", "Steuerkreuz hoch / runter", "1 / 2"],
	["Pinselgröße / Stärke", "Steuerkreuz links / rechts", "3 / 4"],
	["Tempo (Pause, 1×, 2×, 4×)", "X", "T"],
	["Gebiete ein / aus", "Y", "G"],
	["Völker-Übersicht", "Select", "Tab"],
	["Pause", "Start", "Esc / P"],
]


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func setup() -> void:
	add_child(SGUi.dim_rect(0.72))
	SGUi.place(self, SGUi.panel(SGHud.GOLD), Vector2(130, 60), Vector2(1020, 680))
	SGUi.place(self, SGUi.label("Steuerung", 34), Vector2(160, 76))
	SGUi.place(self, SGUi.label("Steam Deck", 17, SGHud.GOLD), Vector2(620, 130))
	SGUi.place(self, SGUi.label("Tastatur", 17, SGHud.GOLD), Vector2(890, 130))
	for i in ROWS.size():
		var y := 162 + i * 40
		SGUi.place(self, SGUi.label(ROWS[i][0], 19), Vector2(160, y))
		SGUi.place(self, SGUi.label(ROWS[i][1], 19, SGUi.DIM), Vector2(620, y))
		SGUi.place(self, SGUi.label(ROWS[i][2], 19, SGUi.DIM), Vector2(890, y))
	var note := SGUi.label("Du bist der Gott dieser Welt: Du lenkst keine Heere – du formst Land und Meer, erweckst Völker und schickst Segen oder Verderben.", 16, SGUi.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SGUi.place(self, note, Vector2(160, 652), Vector2(960, 40))
	SGUi.place(self, SGUi.hints([["B", "Zurück"]], 16), Vector2(160, 698))
