class_name AAHelp
extends Control
## Steuerung (aus Pause und Startbildschirm): Steam Deck und Tastatur.

var active := false
var _opened := -1

const ROWS := [
	["AM AUTOMATEN", "", ""],
	["Runde starten · Hebel ziehen", "A", "Leertaste / Enter"],
	["Walzen sofort anhalten · Wertung überspringen", "A", "Leertaste / Enter"],
	["Einsatz ändern (zwischen den Runden)", "▲ ▼", "Pfeil hoch/runter"],
	["Aktiven Glücksbringer wählen (in der Runde)", "◀ ▶", "Pfeil links/rechts"],
	["Glücksbringer aktivieren", "X", "F"],
	["Zur Preistheke · zum Setzkasten", "LB · RB", "Q · E"],
	["Gewinntabelle", "Y", "T / Tab"],
	["Pause", "Start", "Esc / P"],
	["PREISTHEKE", "", ""],
	["Ware wählen · kaufen", "◀ ▶ · A", "Pfeile · Enter"],
	["Neu bestücken (kostet Münzen)", "X", "F"],
	["SETZKASTEN", "", ""],
	["Fach wählen", "Steuerkreuz", "Pfeile"],
	["Nehmen · ablegen (tauscht Plätze und Ablage)", "A", "Enter"],
	["Verkaufen (halber Preis in Tickets)", "X", "F"],
	["Zurück zum Automaten", "B", "Esc"],
]


func setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open() -> void:
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	queue_redraw()


func close() -> void:
	active = false
	visible = false


func wants_close() -> bool:
	if not active or Engine.get_process_frames() == _opened:
		return false
	return Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("sh_accept")


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, 1280, 800), Color(0.01, 0.02, 0.02, 0.72))
	var p := Rect2(110, 34, 1060, 732)
	draw_style_box(AAUi.box(Color(0.03, 0.06, 0.05, 0.96), AAUi.ACCENT, 14), p)
	draw_string(font, Vector2(140, 86), "Steuerung", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, AAUi.TEXT)
	draw_string(font, Vector2(780, 86), "Steam Deck", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AAUi.DIM)
	draw_string(font, Vector2(960, 86), "Tastatur", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AAUi.DIM)
	var y := 128.0
	for r: Array in ROWS:
		if r[1] == "":
			y += 6.0
			draw_string(font, Vector2(140, y + 14), str(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, AAUi.ACCENT)
			y += 26.0
			continue
		draw_string(font, Vector2(150, y + 16), str(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AAUi.TEXT)
		draw_string(font, Vector2(780, y + 16), str(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AAUi.NEON[3])
		draw_string(font, Vector2(960, y + 16), str(r[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AAUi.DIM)
		y += 34.0
	draw_string(font, Vector2(980, 742), "B  Zurück", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AAUi.DIM)
