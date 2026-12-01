class_name MWMissions
extends Control
## Missionsübersicht (Select): links alle Missionen, rechts Auftrag, Ziel, Freischaltungen.
## Hoch/runter blättert, B oder Select schließt.

signal closed

var world: MWWorld
var index := 0
var _rows: Array[Label] = []
var _hl: Panel
var _title: Label
var _text: Label
var _goal: Label
var _unlock: Label
var _tip: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


const TIPS := [
	"Bohrer auf freien Mondboden stellen (Pfeil = Ausgabe), Förderband vom Pfeil zum Landemodul ziehen: A halten und fliegen. Das Landemodul versorgt die Umgebung mit Strom – weiter weg braucht es Strommasten.",
	"Regolith per Band in einen Magnetabscheider, dessen Ausgabe zum Landemodul. Mehr Strom: Solarmodule (nachts liefern sie nichts).",
	"Sinterofen und Glasofen bekommen Regolith. Ein Bohrer liefert etwa genug für einen Ofen.",
	"Ilmenit liegt in den dunklen, glänzenden Flecken. Ein Bohrer darauf fördert Ilmenit – je mehr Ilmenit unter ihm liegt, desto schneller.",
	"Eis liegt im ewigen Schatten des Kraters. Am Hang gehen nur Bänder und Masten – Strom und Bänder müssen hinunter. Solarmodule liefern unten nichts.",
	"Der Elektrolyseur gibt Wasserstoff und Sauerstoff abwechselnd aus. Beides darf ins Landemodul – oder ein Sortierer trennt es. 30 kW: genug Solar und Akkus für die Mondnacht!",
	"Der Reduktionsreaktor braucht Ilmenit und Wasserstoff und gibt Eisen und Wasser zurück. Das Wasser kann zurück in den Elektrolyseur – ein Kreislauf.",
	"Der Verflüssiger braucht 1 Sauerstoff und 2 Wasserstoff je Treibstoff – genau das, was ein Elektrolyseur aus 2 Wasser macht. Treibstoff per Band in die Startrampe.",
]


func setup(w: MWWorld) -> void:
	world = w
	for c in get_children():
		c.queue_free()
	_rows.clear()
	add_child(MWUi.dim_rect(0.7))
	var p := MWHud.box(Color(0.03, 0.05, 0.07, 0.96), MWUi.GOLD)
	MWUi.place(self, p, Vector2(110, 70), Vector2(1060, 640))
	var t := MWUi.label("Missionen der Bodenkontrolle", 34)
	MWUi.place(self, t, Vector2(140, 88))
	_hl = StonehubStyle.make_highlight()
	add_child(_hl)
	for i in MWDefs.MISSIONS.size() + 1:
		var l := MWUi.label("", 20)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		MWUi.place(self, l, Vector2(150, 150 + i * 52), Vector2(330, 46))
		_rows.append(l)
	_title = MWUi.label("", 26, MWUi.GOLD)
	MWUi.place(self, _title, Vector2(520, 150), Vector2(620, 34))
	_text = MWUi.label("", 18)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(self, _text, Vector2(520, 192), Vector2(620, 80))
	_goal = MWUi.label("", 18)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(self, _goal, Vector2(520, 280), Vector2(620, 90))
	_unlock = MWUi.label("", 17, StonehubStyle.ACCENT)
	_unlock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(self, _unlock, Vector2(520, 376), Vector2(620, 60))
	_tip = MWUi.label("", 16, MWUi.DIM)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(self, _tip, Vector2(520, 446), Vector2(620, 160))
	var h := MWUi.hints([["Hoch/Runter", "Blättern"], ["B", "Schließen"]], 16)
	MWUi.place(self, h, Vector2(140, 662))


func open() -> void:
	visible = true
	index = mini(world.mission, MWDefs.MISSIONS.size())
	_update()


func close() -> void:
	visible = false


func move(dir: int) -> void:
	var n := clampi(index + dir, 0, MWDefs.MISSIONS.size())
	if n != index:
		index = n
		StonehubSound.play("mw_menu_move", -3.0)
		_update()


func _update() -> void:
	var cur := world.mission
	for i in _rows.size():
		var l := _rows[i]
		if i < MWDefs.MISSIONS.size():
			var name := str(MWDefs.MISSIONS[i]["title"])
			if i < cur:
				l.text = "%d  %s  – erfüllt" % [i + 1, name]
				l.add_theme_color_override("font_color", StonehubStyle.ACCENT if i == index else Color(StonehubStyle.ACCENT, 0.6))
			elif i == cur:
				l.text = "%d  %s" % [i + 1, name]
				l.add_theme_color_override("font_color", MWUi.GOLD)
			else:
				l.text = "%d  ???" % (i + 1)
				l.add_theme_color_override("font_color", MWUi.DIM)
		else:
			l.text = "Endlosbetrieb"
			l.add_theme_color_override("font_color", MWUi.GOLD if world.mission_done() else MWUi.DIM)
	_hl.position = Vector2(132, 150 + index * 52)
	_hl.size = Vector2(360, 46)
	if index >= MWDefs.MISSIONS.size():
		_title.text = "Endlosbetrieb"
		if world.mission_done():
			_text.text = "Die Basis läuft. Jede weitere Rakete braucht %d Treibstoff mehr als die vorige." % MWDefs.ROCKET_STEP
			_goal.text = "Raketen gestartet: %d\nNächste Rakete: %d Treibstoff" % [world.launches, world.rocket_target()]
		else:
			_text.text = "Wird nach dem Heimflug freigeschaltet."
			_goal.text = ""
		_unlock.text = ""
		_tip.text = ""
		return
	if index > cur:
		_title.text = "Mission %d" % (index + 1)
		_text.text = "Wird freigeschaltet, sobald die vorige Mission erfüllt ist."
		_goal.text = ""
		_unlock.text = ""
		_tip.text = ""
		return
	var m: Dictionary = MWDefs.MISSIONS[index]
	_title.text = "Mission %d · %s" % [index + 1, m["title"]]
	_text.text = str(m["text"])
	var lines: Array[String] = []
	for k in m["goal"]:
		if typeof(k) == TYPE_STRING:
			lines.append("Rakete starten (%d / %d)" % [mini(world.launches, int(m["goal"][k])), int(m["goal"][k])])
		else:
			lines.append("%s ins Landemodul liefern: %s / %s" % [MWDefs.ITEM_NAMES[int(k)],
				MWUi.fmt(mini(world.delivered[int(k)], int(m["goal"][k]))), MWUi.fmt(int(m["goal"][k]))])
	_goal.text = "Ziel:\n" + "\n".join(lines)
	var un: Array[String] = []
	for t: String in m["unlock"]:
		un.append(str(MWDefs.B[t]["name"]))
	var gift: Dictionary = m["gift"]
	var g := ""
	if not gift.is_empty():
		g = "  ·  Nachschub: " + MWDefs.cost_text(gift)
	_unlock.text = ("Schaltet frei: " + ", ".join(un) if not un.is_empty() else "Danach: Endlosbetrieb") + g
	_tip.text = "Tipp: " + str(TIPS[index]) if index < TIPS.size() else ""
