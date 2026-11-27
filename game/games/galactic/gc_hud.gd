class_name GCHud
extends Control
## Anzeige im Flug: Credits, Laderaum, Boost, Drohnen, Interaktionshinweis, kurze Meldungen.

var _credits: Label
var _cargo_text: Label
var _cargo_bar: GCUi.Bar
var _boost_bar: GCUi.Bar
var _drones: Label
var _prompt_panel: Panel
var _prompt_key: Label
var _prompt: Label
var _toast: Label
var _toast_tween: Tween
var _toast_text := ""
var _toast_ms := 0

const TOAST_Y := 212.0  ## unter der Anzeige oben links (endet bei 192)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	var p := GCUi.panel(GCUi.BG_SOFT)
	GCUi.place(self, p, Vector2(20, 20), Vector2(330, 172))
	var icon := _CrystalIcon.new()
	GCUi.place(self, icon, Vector2(48, 50))
	_credits = GCUi.label("0 Credits", 28, GCUi.GOLD)
	GCUi.place(self, _credits, Vector2(68, 30))

	GCUi.place(self, GCUi.label("Laderaum", 17, GCUi.DIM), Vector2(40, 78))
	_cargo_text = GCUi.label("0 / 10", 17, GCUi.TEXT)
	_cargo_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	GCUi.place(self, _cargo_text, Vector2(190, 78), Vector2(140, 22))
	_cargo_bar = GCUi.Bar.new()
	GCUi.place(self, _cargo_bar, Vector2(40, 102), Vector2(290, 10))

	GCUi.place(self, GCUi.label("Boost", 17, GCUi.DIM), Vector2(40, 118))
	_boost_bar = GCUi.Bar.new()
	_boost_bar.color = GCArt.FLAME
	GCUi.place(self, _boost_bar, Vector2(40, 142), Vector2(290, 10))

	_drones = GCUi.label("Keine Drohnen", 17, GCUi.DIM)
	GCUi.place(self, _drones, Vector2(40, 158))

	_prompt_panel = GCUi.panel(GCUi.BG_SOFT)
	GCUi.place(self, _prompt_panel, Vector2(390, 704), Vector2(500, 52))
	var key := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.12)
	sb.border_color = Color(1, 1, 1, 0.5)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	key.add_theme_stylebox_override("panel", sb)
	GCUi.place(_prompt_panel, key, Vector2(14, 10), Vector2(32, 32))
	_prompt_key = GCUi.label("X", 17)
	_prompt_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_key.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	key.add_child(_prompt_key)
	_prompt = GCUi.label("", 21)
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	GCUi.place(_prompt_panel, _prompt, Vector2(58, 6), Vector2(430, 40))
	_prompt_panel.visible = false

	# Meldung mittig unter der Anzeige oben links, auf dunkler Pille (lesbar über dem Boden)
	_toast = GCUi.label("", 24)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(GCUi.BG_SOFT, 0.85)
	tsb.border_color = Color(1, 1, 1, 0.12)
	tsb.set_border_width_all(2)
	tsb.set_corner_radius_all(22)
	tsb.content_margin_left = 26
	tsb.content_margin_right = 26
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	_toast.add_theme_stylebox_override("normal", tsb)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GCUi.place(self, _toast, Vector2(640, TOAST_Y))
	_toast.modulate.a = 0.0

	# dezenter Verlauf hinter der Tastenzeile
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.0))
	grad.set_color(1, Color(0, 0, 0, 0.5))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0, 0)
	gtex.fill_to = Vector2(0, 1)
	gtex.width = 4
	gtex.height = 64
	shade.texture = gtex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GCUi.place(self, shade, Vector2(0, 716), Vector2(1280, 84))
	move_child(shade, 0)

	var hints := GCUi.hints([["A", "Boost"], ["X", "Interagieren / Abbauen"], ["B", "Drohnen zurück"]])
	GCUi.place(self, hints, Vector2(24, 760))
	hints.modulate.a = 0.75


func set_values(credits: int, cargo: int, capacity: int, boost: float, boost_max: float,
		drones_free: int, drones_total: int) -> void:
	var c := "%s Credits" % GCUi.fmt(credits)
	if _credits.text != c:
		_credits.text = c
	var ct := "%d / %d" % [cargo, capacity]
	if _cargo_text.text != ct:
		_cargo_text.text = ct
		_cargo_text.add_theme_color_override("font_color", GCUi.WARN if cargo >= capacity else GCUi.TEXT)
	_cargo_bar.ratio = float(cargo) / maxf(1.0, capacity)
	_cargo_bar.color = GCUi.WARN if cargo >= capacity else GCUi.ACCENT
	_boost_bar.ratio = boost / boost_max if boost_max > 0.0 else 0.0
	var dt := "Keine Drohnen (Drone Bay im Shop)" if drones_total == 0 else "Drohnen %d / %d bereit" % [drones_free, drones_total]
	if _drones.text != dt:
		_drones.text = dt


## Hinweis unten in der Mitte; leerer Text blendet ihn aus.
func set_prompt(text: String, key := "X") -> void:
	_prompt_panel.visible = text != ""
	if text != "" and _prompt.text != text:
		_prompt.text = text
		_prompt_key.text = key
		var w := clampf(_prompt.get_minimum_size().x + 80.0, 260.0, 900.0)
		_prompt_panel.size.x = w
		_prompt_panel.position.x = (1280.0 - w) / 2.0


## Kurze Meldung oben; gleiche Meldung wird höchstens alle 1,5 s wiederholt.
func toast(text: String, col := GCUi.TEXT) -> void:
	var now := Time.get_ticks_msec()
	if text == _toast_text and now - _toast_ms < 1500:
		return
	_toast_text = text
	_toast_ms = now
	_toast.text = text
	_toast.add_theme_color_override("font_color", col)
	_toast.reset_size()  # Pille passt sich dem Text an, bleibt mittig
	_toast.position = Vector2((1280.0 - _toast.size.x) / 2.0, TOAST_Y)
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.4)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func toast_text() -> String:
	return _toast_text


class _CrystalIcon extends Control:
	func _draw() -> void:
		GCArt.crystal_shape(self, Vector2.ZERO, 11.0, 0.0)
