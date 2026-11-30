class_name AARecords
extends Control
## Rekorde (bleiben bei „Neues Spiel“) und Statistik des laufenden Spiels.

var run: AARun
var active := false
var _opened := -1


func setup(p_run: AARun) -> void:
	run = p_run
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
	var p := Rect2(250, 90, 780, 620)
	draw_style_box(AAUi.box(Color(0.03, 0.06, 0.05, 0.96), AAUi.ACCENT, 14), p)
	draw_string(font, Vector2(282, 142), "Rekorde", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, AAUi.TEXT)
	var rk := run.rekorde
	var rows := [
		["Höchster Kontostand", AAUi.coins_text(int(rk.get("kontostand", 0))), AAUi.COIN],
		["Größter Gewinn mit einem Spin", AAUi.coins_text(int(rk.get("gewinn", 0))), AAUi.COIN],
		["Meiste Muster in einem Spin", AAUi.fmt(int(rk.get("muster", 0))), AAUi.TEXT],
		["Jackpots insgesamt", AAUi.fmt(int(rk.get("jackpots", 0))), AAUi.NEON[3]],
		["Höchster Einsatz", AAUi.fmt(int(rk.get("einsatz", 1))), AAUi.TEXT],
		["Meiste Runden in einem Spiel", AAUi.fmt(int(rk.get("runden", 0))), AAUi.TEXT],
	]
	var y := 196.0
	for r: Array in rows:
		draw_string(font, Vector2(290, y), str(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, AAUi.DIM)
		draw_string(font, Vector2(700, y), str(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, r[2])
		y += 40.0
	y += 14.0
	draw_string(font, Vector2(282, y), "DIESES SPIEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, AAUi.ACCENT)
	y += 34.0
	var st := run.statistik
	var srows := [
		["Runden · Spins", "%s · %s" % [AAUi.fmt(int(st.get("runden", 0))), AAUi.fmt(int(st.get("spins", 0)))]],
		["Insgesamt gewonnen", AAUi.coins_text(int(st.get("gewonnen", 0)))],
		["Jackpots · Freirunden", "%s · %s" % [AAUi.fmt(int(st.get("jackpots", 0))), AAUi.fmt(int(st.get("freirunden", 0)))]],
		["Gekauft · verkauft · aktiviert", "%s · %s · %s" % [AAUi.fmt(int(st.get("gekauft", 0))),
			AAUi.fmt(int(st.get("verkauft", 0))), AAUi.fmt(int(st.get("aktiviert", 0)))]],
	]
	for r: Array in srows:
		draw_string(font, Vector2(290, y), str(r[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AAUi.DIM)
		draw_string(font, Vector2(700, y), str(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AAUi.TEXT)
		y += 34.0
	draw_string(font, Vector2(860, 686), "B  Zurück", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AAUi.DIM)
