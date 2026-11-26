class_name StonehubStyle
extends RefCounted
## Gemeinsamer Look von Stonehub: 2000er/2010er-Retro (an PSP-XMB angelehnt), Waldgrün.
## Eine identische Kopie liegt im Starter-Projekt – Änderungen in beiden pflegen.

const BG_TOP := Color8(10, 23, 16)        # #0A1710 – tiefer Wald
const BG_BOTTOM := Color8(23, 51, 35)     # #173323 – Tannengrün
const ACCENT := Color8(120, 208, 140)     # #78D08C – frisches Blattgrün (Auswahl, Balken)
const TEXT := Color8(234, 243, 236)       # #EAF3EC – Text
const TEXT_DIM := Color8(141, 168, 150)   # #8DA896 – Salbei, nicht ausgewählt
const PANEL := Color(1, 1, 1, 0.05)       # Weiß 5 % über dem Hintergrund


## Statischer Hintergrund: Verlauf + ruhige Wellenlinien. Wird nur bei Größenänderung neu gezeichnet.
static func draw_background(ci: CanvasItem, size: Vector2) -> void:
	var colors := PackedColorArray([BG_TOP, BG_TOP, BG_BOTTOM, BG_BOTTOM])
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	ci.draw_polygon(pts, colors)
	for i in 3:
		var line := PackedVector2Array()
		var base := size.y * (0.62 + i * 0.07)
		var amp := 26.0 - i * 6.0
		var phase := i * 1.7
		for x in range(0, int(size.x) + 17, 16):
			line.append(Vector2(x, base + sin(x / size.x * TAU * 1.2 + phase) * amp))
		ci.draw_polyline(line, Color(ACCENT, 0.10 - i * 0.025), 2.0 - i * 0.4, true)


static func make_title(text: String, size: int = 52) -> Label:
	return make_label(text, size, TEXT)


static func make_label(text: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Auswahlbalken hinter dem markierten Eintrag.
static func make_highlight() -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(ACCENT, 0.16)
	sb.border_color = ACCENT
	sb.border_width_left = 5
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_right = 10
	sb.shadow_color = Color(ACCENT, 0.18)
	sb.shadow_size = 12
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func make_panel() -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = Color(1, 1, 1, 0.08)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Schmaler Fortschrittsbalken (Wertebereich 0..1).
static func make_progress_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = PANEL
	bg.border_color = Color(1, 1, 1, 0.10)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar
