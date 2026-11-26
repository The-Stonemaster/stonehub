class_name PixelText
extends Node2D
## Zeichnet Text in der Pixelschrift. Die Textur wird nur bei Textänderung neu erzeugt.

enum Align { LEFT, CENTER, RIGHT }

var text := "":
	set(v):
		if v == text:
			return
		text = v
		_rebuild()
var px := 3.0:  ## Größe eines Schrift-Pixels
	set(v):
		px = v
		queue_redraw()
var color := Color.WHITE:
	set(v):
		color = v
		queue_redraw()
var shadow := true
var shadow_color := Color(0, 0, 0, 0.55)
var align := Align.LEFT

var _tex: ImageTexture


func _init(t: String = "", size_px: float = 3.0, c: Color = Color.WHITE, a: Align = Align.LEFT) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	px = size_px
	color = c
	align = a
	text = t


## Breite in Pixeln des Elternkoordinatensystems.
func width() -> float:
	return PixelFont.text_width(text) * px


func height() -> float:
	return PixelFont.H * px


func _rebuild() -> void:
	if text == "":
		_tex = null
	else:
		var img := PixelFont.make_image(text)
		if _tex and _tex.get_size() == Vector2(img.get_size()):
			_tex.update(img)
		else:
			_tex = ImageTexture.create_from_image(img)
	queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	var s := Vector2(_tex.get_size()) * px
	var off := Vector2.ZERO
	if align == Align.CENTER:
		off.x = -round(s.x / 2.0 / px) * px
	elif align == Align.RIGHT:
		off.x = -s.x
	if shadow:
		draw_texture_rect(_tex, Rect2(off + Vector2(px, px), s), false, shadow_color)
	draw_texture_rect(_tex, Rect2(off, s), false, color)
