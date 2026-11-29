class_name WWHelp
extends Control
## Übersicht der Steuerung (aus dem Pause-Menü). A oder B = zurück.

signal back

const W := 900.0
const H := 640.0

## [Taste am Deck, Tastatur, Bedeutung]
const ROWS := [
	["L-Stick", "W A S D", "Laufen (L3 / Strg: Sprinten)"],
	["R-Stick", "Maus / Pfeile", "Umschauen"],
	["A", "Leertaste", "Springen · Kreativ: zweimal = Fliegen, halten = steigen"],
	["B", "Umschalt", "Schleichen (nicht von Kanten fallen) · Fliegen: sinken"],
	["RT", "Linke Maus", "Abbauen / Tier schlagen"],
	["LT", "Rechte Maus", "Setzen · Benutzen (Werkbank, Ofen, Truhe) · Essen · Füttern"],
	["LB / RB", "Mausrad, 1–9", "Schnellleiste wechseln (auch Steuerkreuz links/rechts)"],
	["Y", "E", "Inventar"],
	["X", "C", "Herstellen (an einer Werkbank: alle Rezepte)"],
	["Kreuz unten", "Q", "Gegenstand fallen lassen"],
	["Start", "Esc", "Pause (Spielmodus wechseln, Speichern)"],
]

var active := false
var _opened := -1


func setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(WWUi.dim_rect(0.6))
	var pos := Vector2((1280.0 - W) / 2.0, (800.0 - H) / 2.0).round()
	WWUi.place(self, WWUi.panel(), pos, Vector2(W, H))
	WWUi.place(self, WWUi.label("Steuerung", 40), pos + Vector2(36, 22))
	WWUi.place(self, WWUi.label("Steam Deck", 17, WWUi.DIM), pos + Vector2(40, 82))
	WWUi.place(self, WWUi.label("Tastatur", 17, WWUi.DIM), pos + Vector2(206, 82))
	for i in ROWS.size():
		var r: Array = ROWS[i]
		var y := pos.y + 112.0 + i * 41.0
		WWUi.place(self, WWUi.key_icon(str(r[0])), Vector2(pos.x + 40, y))
		WWUi.place(self, WWUi.label(str(r[1]), 17, WWUi.DIM), Vector2(pos.x + 206, y + 4))
		WWUi.place(self, WWUi.label(str(r[2]), 19), Vector2(pos.x + 360, y + 2))
	WWUi.place(self, WWUi.hints([["B", "Zurück"]]), Vector2(pos.x + 36, pos.y + H - 52))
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
		StonehubSound.play("ww_menu_back", -3.0)
		back.emit()
