class_name StonehubStyle
extends RefCounted
## Gemeinsamer Look von Stonehub (2000er/2010er-Retro, an PSP-XMB angelehnt).
## Eine Kopie dieser Datei liegt auch im Starter-Projekt – Änderungen in beiden pflegen.

const BG_TOP := Color(0.039, 0.055, 0.110)
const BG_BOTTOM := Color(0.075, 0.125, 0.220)
const ACCENT := Color(0.310, 0.820, 1.000)
const TEXT := Color(0.910, 0.933, 0.973)
const TEXT_DIM := Color(0.490, 0.541, 0.647)
const PANEL := Color(1, 1, 1, 0.05)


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


## Kopfzeile mit Schriftzug „STONEHUB“.
static func make_title(text: String, size: int = 52) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TEXT)
	l.add_theme_constant_override("outline_size", 0)
	return l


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
