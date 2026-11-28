class_name TRHelp
extends Control
## Übersicht der Steuerung (aus dem Pause-Menü). B = zurück.

signal back

const W := 820.0
const H := 560.0

## [Taste am Deck, Tastatur, Bedeutung]
const ROWS := [
	["L-Stick", "A / D", "Lenken"],
	["RT", "W", "Gas"],
	["LT", "S", "Bremse – im Stand halten: rückwärts"],
	["R-Stick", "Pfeile", "Kamera drehen"],
	["R3", "C", "Kamera nah / fern"],
	["X", "E", "Allrad an / aus"],
	["Y", "Q", "Differentialsperre an / aus"],
	["LB", "L", "Untersetzung (Low) an / aus"],
	["RB", "Leer", "Handbremse an / aus"],
	["Start", "Esc", "Pause"],
]

var active := false
var _opened := -1


func setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(TRUi.dim_rect(0.6))
	var pos := Vector2((1280.0 - W) / 2.0, (800.0 - H) / 2.0).round()
	TRUi.place(self, TRUi.panel(), pos, Vector2(W, H))
	TRUi.place(self, TRUi.label("Steuerung", 40), pos + Vector2(36, 22))
	TRUi.place(self, TRUi.label("Steam Deck", 17, TRUi.DIM), pos + Vector2(40, 82))
	TRUi.place(self, TRUi.label("Tastatur", 17, TRUi.DIM), pos + Vector2(170, 82))
	for i in ROWS.size():
		var r: Array = ROWS[i]
		var y := pos.y + 112.0 + i * 37.0
		var icon := TRUi.key_icon(str(r[0]))
		TRUi.place(self, icon, Vector2(pos.x + 40, y))
		TRUi.place(self, TRUi.label(str(r[1]), 18, TRUi.DIM), Vector2(pos.x + 170, y + 3))
		TRUi.place(self, TRUi.label(str(r[2]), 21), Vector2(pos.x + 290, y + 1))
	TRUi.place(self, TRUi.hints([["B", "Zurück"]]), Vector2(pos.x + 36, pos.y + H - 52))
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
		StonehubSound.play("tr_menu_back", -3.0)
		back.emit()
