class_name CSHelp
extends Control
## Übersicht der Steuerung (aus Startbildschirm und Pause). A oder B = zurück.

signal back

const W := 980.0
const H := 640.0

## [Taste am Deck, Tastatur/Maus, Bedeutung]
const ROWS := [
	["L-Stick", "W A S D", "Laufen (leicht gedrückt: leise gehen)"],
	["R-Stick", "Maus", "Umsehen (Gyro über Steam Input als Maus möglich)"],
	["RT", "Linke Maust.", "Schießen · Granate werfen · Messer"],
	["LT", "Rechte Maust.", "Zielfernrohr (Adler, halten) · Granate kurz werfen"],
	["A", "Leertaste", "Springen"],
	["B", "Strg", "Ducken (halten)"],
	["X", "R / E", "Nachladen · halten: Bombe legen / entschärfen"],
	["Y", "Q · 1 / 2", "Hauptwaffe ↔ Pistole"],
	["LB", "3", "Messer"],
	["RB", "4", "Granaten durchschalten"],
	["↑", "B", "Kaufmenü (in der Kaufzone, während der Kaufzeit)"],
	["↓", "G", "Waffe fallen lassen"],
	["→", "H", "Bombe fallen lassen"],
	["Ansicht", "Tab", "Punktetabelle (halten)"],
	["Start", "Esc", "Pause"],
]

var active := false
var _opened := -1


func setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(CSUi.dim_rect(0.65))
	var pos := Vector2((1280.0 - W) / 2.0, (800.0 - H) / 2.0).round()
	CSUi.place(self, CSUi.panel(), pos, Vector2(W, H))
	CSUi.place(self, CSUi.label("Steuerung", 38), pos + Vector2(36, 18))
	CSUi.place(self, CSUi.label("Steam Deck", 16, CSUi.DIM), pos + Vector2(40, 72))
	CSUi.place(self, CSUi.label("Tastatur / Maus", 16, CSUi.DIM), pos + Vector2(170, 72))
	for i in ROWS.size():
		var r: Array = ROWS[i]
		var y := pos.y + 100.0 + i * 33.0
		CSUi.place(self, CSUi.key_icon(str(r[0])), Vector2(pos.x + 40, y))
		CSUi.place(self, CSUi.label(str(r[1]), 17, CSUi.DIM), Vector2(pos.x + 170, y + 4))
		CSUi.place(self, CSUi.label(str(r[2]), 19), Vector2(pos.x + 330, y + 3))
	CSUi.place(self, CSUi.hints([["B", "Zurück"]]), Vector2(pos.x + 36, pos.y + H - 50))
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
		StonehubSound.play("cs_menu_back", -3.0)
		back.emit()
