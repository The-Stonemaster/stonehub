class_name KWHelp
extends Control
## Steuerung und die wichtigsten Regeln auf einer Tafel.

const KEYS := [["L-Stick", "Zeiger bewegen"], ["Kreuz ◂ ▸", "Roboter in diesem Viertel wählen"], ["Kreuz ▴ ▾", "Zeit schneller oder langsamer"],
	["A", "Öffnen oder Schrott markieren"], ["B", "Auswahl aufheben"], ["X", "Tempo ×1, ×2, ×4"], ["Y", "Betriebsbuch"],
	["LB / RB", "Viertel wechseln"], ["Select", "Zeit anhalten"], ["Start", "Pause"]]
const RULES: Array[String] = ["Roboter arbeiten allein: Sie suchen Schrott, laden im Werkhof ab und fahren an die Ladesäule. Du bestimmst Viertel, Aufgabe und Tempo.",
	"Jedes Modell kann anderes. Für Ölschlick brauchst du Schlürf, für Sperrgut Wuchter, fürs Wasser Stelzer oder Funkel.",
	"Verschleiß führt zur Panne. Repariere rechtzeitig im Team-Blatt oder baue eine Werkstatt.",
	"Die Sortieranlage macht aus Schrott Rohstoffe: verkaufen, liefern oder für Projekte aufheben.",
	"Nachts spült das Meer Neues an, nach einer Sturmflut besonders viel."]


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.12, 0.16, 0.6))
	KWUi.plate(self, Rect2(60, 50, 1160, 700), KWUi.TEAL, 18)
	KWUi.text(self, Vector2(96, 108), "Steuerung", 34)
	for i in KEYS.size():
		var y := 158.0 + i * 50
		KWUi.keys(self, Vector2(96, y), [[KEYS[i][0], ""]], 17)
		KWUi.para(self, Vector2(222, y + 6), str(KEYS[i][1]), 17, KWUi.CREAM, 380)
	KWUi.box(self, Rect2(640, 90, 548, 580), KWUi.CREAM, KWUi.INK, 12, 2)
	KWUi.text(self, Vector2(668, 134), "So läuft der Betrieb", 24, KWUi.INK)
	var y := 172.0
	for i in RULES.size():
		KWArt.robot(self, Vector2(690, y + 34), KWDefs.MODEL_ORDER[i], 1.0, 0.4, false, false, 1.0, false, 0.4)
		y += maxf(KWUi.para(self, Vector2(730, y), RULES[i], 17, KWUi.INK, 430), 60.0) + 22.0
	KWUi.text(self, Vector2(222, 684), "Tastatur: Pfeile, Leertaste, X, Tab, Q/E, J/K, P", 15, KWUi.DIM, HORIZONTAL_ALIGNMENT_LEFT, 400)
	KWUi.keys(self, Vector2(96, 720), [["B", "Zurück"]], 17)
