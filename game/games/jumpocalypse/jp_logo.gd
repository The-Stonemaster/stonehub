class_name JPLogo
extends Node2D
## Schriftzug „JUMPOCALYPSE“ in Pixelschrift: weiß nach himmelblau, tiefblauer Umriss und Schatten
## (Anime-Titel vor blauem Himmel), herabhängende Ranken und tropfender Nebel.

const TEXT := "JUMPOCALYPSE"

var px := 13.0
var _tex: ImageTexture
var _img: Image
var _t := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_img = PixelFont.make_image(TEXT)
	_tex = ImageTexture.create_from_image(_img)


func width() -> float:
	return _img.get_width() * px


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w := float(_img.get_width())
	var h := float(_img.get_height())
	var x0 := -w * px * 0.5
	# Schatten und Umriss
	var navy := Color8(16, 36, 92)
	draw_texture_rect(_tex, Rect2(x0 + px, px * 1.6, w * px, h * px), false, Color(navy, 0.9))
	var o := px * 0.35
	for d: Vector2 in [Vector2(-o, 0), Vector2(o, 0), Vector2(0, -o), Vector2(0, o)]:
		draw_texture_rect(_tex, Rect2(Vector2(x0, 0) + d, Vector2(w * px, h * px)), false, navy)
	# Verlauf zeilenweise
	var top := Color8(255, 255, 250)
	var bottom := Color8(140, 202, 250)
	for row in int(h):
		var k := row / maxf(h - 1.0, 1.0)
		draw_texture_rect_region(_tex, Rect2(x0, row * px, w * px, px), Rect2(0, row, w, 1), top.lerp(bottom, k))
	# Glanzkante
	draw_texture_rect_region(_tex, Rect2(x0, 0, w * px, px * 0.3), Rect2(0, 0, w, 1), Color(1, 1, 1, 0.9))
	# Ranken und Tropfen an einigen Buchstaben
	for i in [0, 3, 6, 9, 11]:
		var cx: float = x0 + (i * 6 + 2) * px
		var len := 2.0 + float((i * 7) % 4)
		for k in int(len):
			var yy := h * px + k * px * 0.6
			draw_rect(Rect2(cx + sin(k + i) * px * 0.3, yy, px * 0.5, px * 0.6), Color8(70, 150, 70))
		draw_rect(Rect2(cx + px * 0.4, h * px + len * px * 0.6, px * 0.5, px * 0.5), Color8(118, 196, 96))
	for i in [1, 5, 8]:
		var dx: float = x0 + (i * 6 + 3) * px
		var drop := fmod(_t * 0.7 + i * 0.37, 1.0)
		draw_rect(Rect2(dx, h * px + drop * px * 4.0, px * 0.45, px * 0.6), Color(0.9, 1.0, 0.4, 1.0 - drop))
