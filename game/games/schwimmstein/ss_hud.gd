class_name SSHud
extends Control
## Anzeige während der Fahrt: Boot und Tempo (oben links), je nach Antrieb Schub, Schlagtakt oder
## Wind und Schot, Flaschenposten (oben rechts), Hinweise, Meldungen und die Tastenzeile.

var boat: SSBoat
var msgs: SSMessages
var _name: Label
var _speed: Label
var _unit: Label
var _sub: Label
var _bottles: Label
var _toast: Label
var _toast_t := 0.0
var _center: Label
var _hints: Control
var _hint_t := 0.0
var _gauge: Gauge
var _icon: BottleIcon


class Gauge extends Control:
	var hud: SSHud

	func _draw() -> void:
		var b := hud.boat
		if b == null:
			return
		var k := b.kind
		if k == "sail":
			# Windpfeil relativ zum Boot (oben = Bug), Bootsumriss, Baumstellung
			var c := Vector2(44, 44)
			draw_circle(c, 40.0, Color(1, 1, 1, 0.06))
			draw_arc(c, 40.0, 0.0, TAU, 40, Color(1, 1, 1, 0.25), 2.0)
			var hull := PackedVector2Array([c + Vector2(0, -26), c + Vector2(9, -6), c + Vector2(8, 22), c + Vector2(-8, 22), c + Vector2(-9, -6)])
			draw_colored_polygon(hull, Color(0.9, 0.92, 0.95, 0.85))
			var bd := Vector2(sin(b.boom), cos(b.boom))
			draw_line(c + Vector2(0, -8), c + Vector2(0, -8) + bd * 24.0, Color(0.95, 0.4, 0.3), 3.0)
			var wl := b.wind_local
			if wl.length() > 0.1:
				var dir := wl.normalized()   # Strömung (x rechts, y achtern)
				var a := c - dir * 38.0
				var e := c - dir * 14.0
				draw_line(a, e, SSUi.WATER, 4.0)
				var side := Vector2(-dir.y, dir.x)
				draw_colored_polygon(PackedVector2Array([e + dir * 8.0, e - side * 7.0, e + side * 7.0]), SSUi.WATER)
			# Schot-Balken
			var x0 := 100.0
			draw_rect(Rect2(x0, 30, 150, 10), Color(1, 1, 1, 0.12))
			draw_rect(Rect2(x0, 30, 150.0 * (1.0 - b.sheet), 10), SSUi.ACCENT)
			return
		# Schub bzw. Schlag-Anzeige
		var val := clampf(absf(b.throttle), 0.0, 1.0)
		var col := SSUi.ACCENT if b.throttle >= 0.0 else SSUi.WARN
		draw_rect(Rect2(0, 30, 250, 10), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(0, 30, 250.0 * val, 10), col)
		if k == "paddle":
			var l := 1.0 if b.paddle_side < 0 and b.paddle_t < SSBoat.STROKE_POWER else 0.25
			var r := 1.0 if b.paddle_side > 0 and b.paddle_t < SSBoat.STROKE_POWER else 0.25
			draw_circle(Vector2(8, 60), 7.0, Color(SSUi.WATER, l))
			draw_circle(Vector2(242, 60), 7.0, Color(SSUi.WATER, r))


class BottleIcon extends Control:
	func _draw() -> void:
		var g := Color(0.55, 0.86, 0.66, 0.95)
		draw_rect(Rect2(10, 14, 16, 26), g)
		draw_rect(Rect2(14, 6, 8, 9), g)
		draw_rect(Rect2(14, 2, 8, 5), Color(0.72, 0.52, 0.32))
		draw_rect(Rect2(13, 20, 10, 14), Color(0.97, 0.93, 0.8))


func setup(m: SSMessages) -> void:
	msgs = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := SSUi.panel(SSUi.BG_SOFT, Color(1, 1, 1, 0.12), 12)
	SSUi.place(self, panel, Vector2(24, 20), Vector2(290, 150))
	_name = SSUi.label("", 18, SSUi.DIM)
	SSUi.place(self, _name, Vector2(42, 28), Vector2(260, 24))
	_speed = SSUi.label("0", 46, SSUi.TEXT, 2)
	SSUi.place(self, _speed, Vector2(40, 46), Vector2(130, 56))
	_unit = SSUi.label("km/h", 18, SSUi.DIM)
	SSUi.place(self, _unit, Vector2(150, 70), Vector2(80, 24))
	_gauge = Gauge.new()
	_gauge.hud = self
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SSUi.place(self, _gauge, Vector2(42, 92), Vector2(260, 76))
	_sub = SSUi.label("", 16, SSUi.DIM)
	SSUi.place(self, _sub, Vector2(142, 128), Vector2(170, 24))
	var bp := SSUi.panel(SSUi.BG_SOFT, Color(1, 1, 1, 0.12), 12)
	SSUi.place(self, bp, Vector2(1080, 20), Vector2(176, 58))
	_icon = BottleIcon.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SSUi.place(self, _icon, Vector2(1092, 28), Vector2(36, 44))
	_bottles = SSUi.label("", 26, SSUi.GOLD, 2)
	SSUi.place(self, _bottles, Vector2(1134, 30), Vector2(116, 36))
	_toast = SSUi.label("", 26, SSUi.TEXT, 3)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SSUi.place(self, _toast, Vector2(240, 96), Vector2(800, 40))
	_center = SSUi.label("", 28, SSUi.WARN, 3)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	SSUi.place(self, _center, Vector2(240, 330), Vector2(800, 44))
	_hints = Control.new()
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SSUi.place(self, _hints, Vector2(0, 742), Vector2(1280, 40))


func set_boat(b: SSBoat) -> void:
	boat = b
	_name.text = str(b.def["name"])
	for c in _hints.get_children():
		c.queue_free()
	var row := SSUi.hints(SSScreens.hint_row(b.kind), 17)
	row.position = Vector2(36, 0)
	_hints.add_child(row)


func show_hints(t: float) -> void:
	_hint_t = t


func toast(text: String, col: Color = SSUi.TEXT, t := 3.0) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", col)
	_toast_t = t


func _process(delta: float) -> void:
	if boat == null or not visible:
		return
	var kmh := absf(boat.speed_fwd) * 3.6
	_speed.text = str(int(round(kmh)))
	match boat.kind:
		"sail":
			var trim := "killt" if boat.luff > 0.5 else ("zieht" if boat.sail_load > 0.15 else "schwach")
			_sub.text = "Schot %d %% · %s" % [int(round((1.0 - boat.sheet) * 100.0)), trim]
		"paddle", "oars", "pedal":
			_sub.text = ""
		"hover":
			_sub.text = "über Land" if boat.on_ground else ""
		_:
			_sub.text = "rückwärts" if boat.throttle < -0.05 else ""
	_gauge.queue_redraw()
	_bottles.text = "%d / %d" % [msgs.found.size(), SSMessages.count()]
	_toast_t -= delta
	_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)
	if boat.capsized:
		_center.text = "Gekentert – Y: Aufrichten"
	elif boat.in_fall > 0.3:
		_center.text = ""
	else:
		_center.text = ""
	_hint_t -= delta
	_hints.modulate.a = clampf(_hint_t / 1.0, 0.0, 1.0)
