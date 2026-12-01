class_name SCHelp
extends Control
## Steuerung auf einen Blick (Steam Deck, Touchscreen und Tastatur). B schließt.

const ROWS := [
	["Auf den Stein klopfen", "A (Auswahl auf dem Stein)", "Leertaste"],
	["Stein antippen", "Touchscreen", "Mausklick"],
	["Kaufen (gehalten: mehrfach)", "A", "Leertaste / Enter"],
	["Auswahl bewegen", "Steuerkreuz / linker Stick", "Pfeiltasten"],
	["Stein / Upgrades / Gebäude", "LB / RB", "Q / E"],
	["Zurück zum Stein", "B", "Rücktaste"],
	["Kaufmenge 1 / 10 / 100", "X", "X"],
	["Goldstein fangen", "Y – oder antippen", "G"],
	["Erfolge, Statistik, Urgestein", "Select", "Tab"],
	["Gebäude oder Upgrade kaufen", "antippen (Upgrade: 2×)", "Mausklick"],
	["Pause", "Start", "Esc / P"],
]


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func setup() -> void:
	add_child(SCUi.dim_rect(0.72))
	var p := SCUi.panel()
	SCUi.place(self, p, Vector2(130, 70), Vector2(1020, 660))
	SCUi.place(self, SCUi.label("Steuerung", 34), Vector2(160, 86))
	SCUi.place(self, SCUi.label("Steam Deck", 17, SCUi.GOLD), Vector2(560, 140))
	SCUi.place(self, SCUi.label("Tastatur / Maus", 17, SCUi.GOLD), Vector2(890, 140))
	for i in ROWS.size():
		var y := 174 + i * 42
		SCUi.place(self, SCUi.label(ROWS[i][0], 19), Vector2(160, y))
		SCUi.place(self, SCUi.label(ROWS[i][1], 19, SCUi.DIM), Vector2(560, y))
		SCUi.place(self, SCUi.label(ROWS[i][2], 19, SCUi.DIM), Vector2(890, y))
	SCUi.place(self, SCUi.hints([["B", "Zurück"]], 16), Vector2(160, 680))
