class_name PSText
extends Node2D
## Text in der Pokestein-Pixelschrift (Bildraster 320×200). Mit Umbruch, Ausrichtung,
## DS-Schatten (rechts, unten, schräg) und Schreibmaschinen-Effekt (visible_chars).
## Gezeichnet wird nur bei Änderungen (Godot hält die Zeichenbefehle bis zum nächsten queue_redraw).

enum Align { LEFT, CENTER, RIGHT }

var text := "":
	set(v):
		if v != text:
			text = v
			_layout()
var color := Color8(64, 64, 72):
	set(v):
		color = v
		queue_redraw()
var shadow_color := Color8(208, 208, 200):
	set(v):
		shadow_color = v
		queue_redraw()
var shadow := true:
	set(v):
		shadow = v
		queue_redraw()
var max_width := 0:            ## 0 = kein Umbruch
	set(v):
		max_width = v
		_layout()
var align := Align.LEFT:
	set(v):
		align = v
		queue_redraw()
var line_h := PSFont.LINE_H:
	set(v):
		line_h = v
		queue_redraw()
var visible_chars := -1:       ## -1 = alles
	set(v):
		if v != visible_chars:
			visible_chars = v
			queue_redraw()

var lines := PackedStringArray()


func _init(t: String = "", c: Color = Color8(64, 64, 72), sh: Variant = Color8(208, 208, 200)) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	color = c
	if sh == null:
		shadow = false
	else:
		shadow_color = sh
	text = t


func _layout() -> void:
	if max_width > 0:
		lines = PSFont.wrap(text, max_width)
	else:
		lines = PSFont.normalize(text).split("\n")
	queue_redraw()


## Anzahl Zeichen ohne Zeilenumbrüche (für den Schreibmaschinen-Effekt).
func char_count() -> int:
	var n := 0
	for l in lines:
		n += l.length()
	return n


func text_width() -> int:
	var w := 0
	for l in lines:
		w = maxi(w, PSFont.width(l))
	return w


func _draw() -> void:
	var left := visible_chars if visible_chars >= 0 else 1 << 30
	var y := 0.0
	for l in lines:
		if left <= 0:
			break
		var shown := l if l.length() <= left else l.substr(0, left)
		left -= l.length()
		var x := 0.0
		var lw := PSFont.width(l)
		if align == Align.CENTER:
			x = -floorf(lw / 2.0)
		elif align == Align.RIGHT:
			x = -lw
		PSText.draw_line_at(self, Vector2(x, y), shown, color, shadow_color if shadow else Color(0, 0, 0, 0))
		y += line_h


## Zeichnet eine Zeile direkt in ein CanvasItem (für Menüs, die selbst zeichnen).
static func draw_line_at(ci: CanvasItem, pos: Vector2, s: String, col: Color, shadow_col: Color = Color(0, 0, 0, 0)) -> void:
	PSFont.ensure()
	var tex := PSFont.atlas
	var x := pos.x
	var has_shadow := shadow_col.a > 0.0
	for ch in s:
		var r := PSFont.region(ch)
		if ch != " ":
			if has_shadow:
				ci.draw_texture_rect_region(tex, Rect2(Vector2(x + 1, pos.y), r.size), r, shadow_col)
				ci.draw_texture_rect_region(tex, Rect2(Vector2(x, pos.y + 1), r.size), r, shadow_col)
				ci.draw_texture_rect_region(tex, Rect2(Vector2(x + 1, pos.y + 1), r.size), r, shadow_col)
			ci.draw_texture_rect_region(tex, Rect2(Vector2(x, pos.y), r.size), r, col)
		x += r.size.x + PSFont.SPACING


## Wie draw_line_at, aber zentriert bzw. rechtsbündig.
static func draw_aligned(ci: CanvasItem, pos: Vector2, s: String, col: Color, shadow_col: Color = Color(0, 0, 0, 0), al: int = Align.LEFT) -> void:
	var t := PSFont.normalize(s)
	var x := pos.x
	if al == Align.CENTER:
		x -= floorf(PSFont.width(t) / 2.0)
	elif al == Align.RIGHT:
		x -= PSFont.width(t)
	draw_line_at(ci, Vector2(x, pos.y), t, col, shadow_col)
