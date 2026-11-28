class_name TRHud
extends Control
## Anzeige während der Fahrt (unten rechts, an gängige Offroad-Simulationen angelehnt): Drehzahlmesser mit Gang,
## Tempo, Kontrollleuchten für Allrad, Sperre, Untersetzung und Handbremse. Dazu kurze Meldungen
## oben in der Mitte und zu Beginn eine Zeile mit der Steuerung.

const PANEL := Rect2(1280 - 372, 800 - 206, 352, 186)
const DIAL_R := 66.0

var truck: TRVehicle
var _font: Font
var _toast := ""
var _toast_t := 0.0
var _toast_col := TRUi.TEXT
var _hint: Control
var _hint_t := 0.0
var _rpm_shown := 0.0


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_hint = TRUi.hints([["RT", "Gas"], ["LT", "Bremse/Rückwärts"], ["X", "Allrad"], ["Y", "Sperre"],
		["LB", "Low"], ["RB", "Handbremse"]], 17)
	var bg := TRUi.panel(TRUi.BG_SOFT, Color(1, 1, 1, 0.08), 10)
	TRUi.place(self, bg, Vector2(20, 800 - 62), Vector2(820, 44))
	bg.add_child(_hint)
	_hint.position = Vector2(14, 7)
	_hint_root = bg


var _hint_root: Control


## Steuerungszeile zu Beginn einblenden (blendet nach einigen Sekunden aus).
func show_hint(seconds := 10.0) -> void:
	_hint_t = seconds
	_hint_root.visible = true
	_hint_root.modulate.a = 1.0


func toast(text: String, col := TRUi.TEXT, seconds := 1.6) -> void:
	_toast = text
	_toast_col = col
	_toast_t = seconds


func _process(delta: float) -> void:
	if _hint_t > 0.0:
		_hint_t -= delta
		_hint_root.modulate.a = clampf(_hint_t / 1.0, 0.0, 1.0)
		if _hint_t <= 0.0:
			_hint_root.visible = false
	if _toast_t > 0.0:
		_toast_t -= delta
	if truck != null:
		_rpm_shown = lerpf(_rpm_shown, truck.drive.rpm(), 1.0 - exp(-14.0 * delta))
	queue_redraw()


func _draw() -> void:
	if _toast_t > 0.0 and _toast != "":
		var a := clampf(_toast_t / 0.3, 0.0, 1.0)
		var tw := _font.get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var r := Rect2(640.0 - tw / 2.0 - 22.0, 34.0, tw + 44.0, 46.0)
		draw_style_box(_box(Color(0.03, 0.07, 0.05, 0.78 * a), Color(_toast_col, 0.5 * a), 23), r)
		draw_string(_font, Vector2(r.position.x + 22.0, r.position.y + 32.0), _toast, HORIZONTAL_ALIGNMENT_LEFT,
			-1, 24, Color(_toast_col, a))
	if truck == null:
		return
	draw_style_box(_box(TRUi.BG_SOFT, Color(1, 1, 1, 0.1), 14), PANEL)
	var dt := truck.drive
	var c := PANEL.position + Vector2(92, 98)
	var a0 := deg_to_rad(135.0)
	var a1 := deg_to_rad(405.0)
	var rmax := dt.max_rpm + 300.0
	draw_arc(c, DIAL_R, a0, a1, 48, Color(1, 1, 1, 0.16), 7.0, true)
	var red0 := lerpf(a0, a1, dt.max_rpm * 0.9 / rmax)
	draw_arc(c, DIAL_R, red0, a1, 16, Color(1.0, 0.36, 0.3, 0.85), 7.0, true)
	var rpm_v := 0
	while rpm_v <= int(rmax):
		var ang := lerpf(a0, a1, rpm_v / rmax)
		var dir := Vector2(cos(ang), sin(ang))
		var big := rpm_v % 1000 == 0
		draw_line(c + dir * (DIAL_R - (13.0 if big else 8.0)), c + dir * (DIAL_R - 3.0), Color(1, 1, 1, 0.7 if big else 0.35), 2.0, true)
		if big:
			var lbl := str(rpm_v / 1000)
			draw_string(_font, c + dir * (DIAL_R - 26.0) + Vector2(-5, 6), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.55))
		rpm_v += 500
	var na := lerpf(a0, a1, clampf(_rpm_shown / rmax, 0.0, 1.0))
	var nd := Vector2(cos(na), sin(na))
	draw_line(c - nd * 10.0, c + nd * (DIAL_R - 6.0), TRUi.ACCENT, 3.5, true)
	draw_circle(c, 6.0, TRUi.ACCENT)
	var gear := dt.gear_label()
	var gw := _font.get_string_size(gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(_font, c + Vector2(-gw / 2.0, 46.0), gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, TRUi.TEXT)
	draw_string(_font, c + Vector2(-26, 70), "x1000", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.4))
	# Tempo
	var kmh := int(round(absf(truck.speed_long) * 3.6))
	var sx := PANEL.position.x + 186.0
	draw_string(_font, Vector2(sx, PANEL.position.y + 70.0), str(kmh), HORIZONTAL_ALIGNMENT_LEFT, -1, 46, TRUi.TEXT)
	draw_string(_font, Vector2(sx + 4.0, PANEL.position.y + 92.0), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TRUi.DIM)
	# Kontrollleuchten
	_lamp(Vector2(sx, PANEL.position.y + 108.0), "ALLRAD", dt.awd, TRUi.LAMP_AWD)
	_lamp(Vector2(sx + 82.0, PANEL.position.y + 108.0), "SPERRE", dt.diff_lock, TRUi.LAMP_DIFF)
	_lamp(Vector2(sx, PANEL.position.y + 144.0), "LOW", truck.is_low(), TRUi.LAMP_AWD)
	_lamp(Vector2(sx + 82.0, PANEL.position.y + 144.0), "BREMSE", truck.handbrake, TRUi.LAMP_BRAKE)


func _lamp(pos: Vector2, text: String, on: bool, col: Color) -> void:
	var r := Rect2(pos, Vector2(76, 28))
	if on:
		draw_style_box(_box(Color(col, 0.9), col, 8), r)
	else:
		draw_style_box(_box(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.22), 8), r)
	var tc := Color(0.05, 0.08, 0.06) if on else Color(1, 1, 1, 0.45)
	var tw := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(_font, pos + Vector2((76.0 - tw) / 2.0, 19.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tc)


var _boxes := {}


## Rahmen-Stil (zwischengespeichert, damit nicht jedes Bild neue Objekte entstehen).
func _box(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var key := "%s|%s|%d" % [bg.to_html(), border.to_html(), radius]
	if _boxes.has(key):
		return _boxes[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if _boxes.size() > 64:
		_boxes.clear()
	_boxes[key] = sb
	return sb
