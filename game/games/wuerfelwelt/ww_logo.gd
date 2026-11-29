class_name WWLogo
extends Control
## Hintergrund des Startbildschirms: Stonehub-Verlauf und ein Schriftzug „WÜRFELWELT“ aus kleinen
## Würfeln (Grasdeckel, Erdseiten) – aus der 5×7-Pixelschrift von Stonehub gebaut. Statisch gezeichnet.

const TEXT := "WÜRFELWELT"
const CELL := 12.0


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _draw() -> void:
	StonehubStyle.draw_background(self, size)
	var glyph_w := PixelFont.W + PixelFont.SPACING
	var total := TEXT.length() * glyph_w * CELL
	var x0 := roundf((size.x - total) / 2.0)
	var y0 := 92.0
	var top := Color8(102, 180, 68)
	var top_hi := Color8(126, 200, 82)
	var front := Color8(122, 82, 51)
	var side := Color8(92, 60, 36)
	for i in TEXT.length():
		var g: String = PixelFont.GLYPHS.get(TEXT[i], "")
		if g == "":
			continue
		var rows := g.split("|")
		for ry in rows.size():
			var row: String = rows[ry]
			for rx in row.length():
				if row[rx] != "#":
					continue
				var p := Vector2(x0 + (i * glyph_w + rx) * CELL, y0 + ry * CELL)
				var d := 4.0
				# Seite rechts, Deckel oben, Front
				draw_colored_polygon(PackedVector2Array([p + Vector2(CELL, 0), p + Vector2(CELL + d, -d),
					p + Vector2(CELL + d, CELL - d), p + Vector2(CELL, CELL)]), side)
				draw_colored_polygon(PackedVector2Array([p, p + Vector2(d, -d), p + Vector2(CELL + d, -d),
					p + Vector2(CELL, 0)]), top_hi if (rx + ry) % 2 == 0 else top)
				draw_rect(Rect2(p, Vector2(CELL, CELL)), front)
				draw_rect(Rect2(p, Vector2(CELL, 3)), top)
	var sub := "Eine Welt aus Würfeln"
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(f, Vector2(roundf((size.x - w) / 2.0), y0 + 7 * CELL + 46), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, StonehubStyle.TEXT_DIM)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
