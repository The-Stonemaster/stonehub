class_name SKHelp
extends Control
## Steuerung und Fahrtechniken (aus dem Spielmenü und der Pause). B oder A schließt.

signal back

const ROWS := [
	["Gas", "A  oder  R2", "W"],
	["Bremsen / Rückwärts", "B  oder  L2", "S"],
	["Lenken", "linker Stick / Steuerkreuz", "A / D  oder  ← →"],
	["Hüpfen und Driften", "R1 (halten)", "Leertaste"],
	["Item benutzen / halten", "L1  oder  X", "E"],
	["Item nach vorn / hinten", "Stick hoch / runter beim Benutzen", "↑ / ↓"],
	["Zurückschauen", "Y", "Q"],
	["Pause", "Start", "Esc"],
]

const TIPS := [
	"Drift: R1 in der Kurve halten. Beim Driften im Wechsel in die Kurve und dagegen lenken – nach zwei Wechseln blaue, nach vier rote Funken. Bei roten Funken R1 loslassen: Mini-Turbo.",
	"Raketenstart: Gas genau geben, wenn die 2 verschwindet. Wer zu früh drückt, säuft ab.",
	"Windschatten: dicht hinter einem anderen Kart bleiben – nach kurzer Zeit gibt es Schub.",
	"Münzen machen etwas schneller (höchstens 10). Bei Treffern fallen welche heraus.",
	"Turbo-Schanzen und orange Felder geben Schub. Über die Kante gefallen? Die Bergung setzt dich zurück.",
]

var active := false
var _opened := -1


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(SKUi.dim_rect(0.72))
	var box := SKUi.panel()
	SKUi.place(self, box, Vector2(80, 40), Vector2(1120, 720))
	var band := SKMenu._Checker.new()
	SKUi.place(box, band, Vector2(14, 12), Vector2(1092, 12))
	SKUi.place(box, SKUi.label("Steuerung", 36, SKUi.TEXT, 6), Vector2(30, 30))
	SKUi.place(box, SKUi.label("Steam Deck", 19, SKUi.GOLD), Vector2(380, 88))
	SKUi.place(box, SKUi.label("Tastatur", 19, SKUi.GOLD), Vector2(820, 88))
	for i in ROWS.size():
		var r: Array = ROWS[i]
		var y := 120 + i * 36
		SKUi.place(box, SKUi.label(str(r[0]), 20, SKUi.TEXT), Vector2(34, y))
		SKUi.place(box, SKUi.label(str(r[1]), 20, SKUi.DIM), Vector2(380, y))
		SKUi.place(box, SKUi.label(str(r[2]), 20, SKUi.DIM), Vector2(820, y))
	SKUi.place(box, SKUi.label("Fahrtechnik", 24, SKUi.GOLD, 4), Vector2(30, 418))
	var y2 := 456.0
	for tip: String in TIPS:
		var l := SKUi.label("·  " + tip, 17, SKUi.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		SKUi.place(box, l, Vector2(34, y2), Vector2(1050, 50))
		y2 += 46.0 if tip.length() > 110 else 30.0
	SKUi.place(box, SKUi.hints([["B", "Zurück"]]), Vector2(30, 672))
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
		StonehubSound.play("sk_menu_back", -3.0)
		back.emit()
