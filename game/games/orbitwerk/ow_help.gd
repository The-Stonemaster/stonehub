class_name OWHelp
extends Control
## Steuerung auf einen Blick (Steam Deck, Touchscreen und Tastatur). B schließt.

const ROWS := [
	["Bauplatz wählen", "Steuerkreuz / linker Stick", "Pfeiltasten"],
	["Himmelskörper wechseln", "LB / RB", "Q / E"],
	["Bauen, Ausbauen, Starten", "A", "Leertaste / Enter"],
	["Ausbauen wiederholen", "A gedrückt halten", "Leertaste halten"],
	["Abreißen", "X", "X"],
	["Systemansicht an/aus", "Y", "G"],
	["Missionen, Technologien, Statistik", "Select", "Tab"],
	["Zurück / Menü schließen", "B", "Rücktaste"],
	["Bauplatz oder Körper wählen", "antippen", "Mausklick"],
	["Pause", "Start", "Esc / P"],
]


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func setup() -> void:
	add_child(OWUi.dim_rect(0.75))
	var p := OWUi.panel()
	OWUi.place(self, p, Vector2(130, 70), Vector2(1020, 660))
	OWUi.place(self, OWUi.label("Steuerung", 34), Vector2(160, 86))
	OWUi.place(self, OWUi.label("Steam Deck", 17, OWUi.GOLD), Vector2(580, 140))
	OWUi.place(self, OWUi.label("Tastatur / Maus", 17, OWUi.GOLD), Vector2(900, 140))
	for i in ROWS.size():
		var y := 176 + i * 44
		OWUi.place(self, OWUi.label(ROWS[i][0], 19), Vector2(160, y))
		OWUi.place(self, OWUi.label(ROWS[i][1], 19, OWUi.DIM), Vector2(580, y))
		OWUi.place(self, OWUi.label(ROWS[i][2], 19, OWUi.DIM), Vector2(900, y))
	var tip := OWUi.label("Gebäude im All bezahlst du aus dem All-Lager, auf der Erde aus dem Lager der Erde. Was auf Asteroiden entsteht, kommt erst über ein Frachterdock ins All-Lager.", 16, OWUi.DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	OWUi.place(self, tip, Vector2(160, 628), Vector2(960, 48))
	OWUi.place(self, OWUi.hints([["B", "Zurück"]], 16), Vector2(160, 684))
