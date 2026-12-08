class_name PSLightView
extends Node2D
## Lichter am Abend und in der Nacht (Laternen, Fenster, Lagerfeuer) – additiv über der getönten Welt –
## und die Dunkelheit in finsteren Höhlen (Lichtkreis um die Spielfigur; mit „Leuchten“ viel größer).

var world: PSWorld
var view: PSWorldView
var dark_mode := false        ## true: zeichnet die Dunkelheit statt der Lichter
var _hole: ImageTexture


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not dark_mode:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
	else:
		var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
				var a := clampf((d - 0.55) / 0.45, 0.0, 1.0)
				a = floor(a * 4.0) / 4.0
				img.set_pixel(x, y, Color(0.02, 0.01, 0.03, a))
		_hole = ImageTexture.create_from_image(img)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if world == null or world.map == null:
		return
	var m := world.map
	var cam := view.cam
	if dark_mode:
		if not m.dark:
			return
		var r := 92.0 if world.game.powers.has("leuchten") else 26.0
		var c := world.player_pixel() + Vector2(8, 4) - cam
		var rect := Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
		var black := Color(0.02, 0.01, 0.03, 1.0)
		draw_rect(Rect2(0, 0, 320, rect.position.y), black)
		draw_rect(Rect2(0, rect.end.y, 320, 200 - rect.end.y), black)
		draw_rect(Rect2(0, rect.position.y, rect.position.x, rect.size.y), black)
		draw_rect(Rect2(rect.end.x, rect.position.y, 320 - rect.end.x, rect.size.y), black)
		draw_texture_rect(_hole, rect, false)
		return
	var strength := PSWorldView.light_for(world.game.minute, m.outdoors)
	if strength <= 0.0:
		return
	var glow := PSArtTiles.r("schein")
	var tiles := PSArtTiles.atlas
	var flick := 0.92 + 0.08 * sin(view.anim_t * 7.0)
	for o in m.objects:
		if not o.get("light", false):
			continue
		var p := Vector2(int(o["x"]) * 16 + 8, int(o["y"]) * 16 + int(o.get("light_dy", -8))) - cam
		if p.x < -40 or p.y < -40 or p.x > 360 or p.y > 240:
			continue
		draw_texture_rect_region(tiles, Rect2(p - Vector2(24, 24), Vector2(48, 48)), glow, Color(1, 1, 1, strength * flick))
	for b in m.buildings:
		var bd: Dictionary = PSArtTiles.BUILDINGS[b["b"]]
		if String(b["b"]) in ["zelt", "huegelgrab"]:
			continue
		var door: Vector2i = bd["door"]
		for i in int(bd["w"]):
			if i == door.x:
				continue
			var p2 := Vector2((int(b["x"]) + i) * 16 + 8, (int(b["y"]) + int(bd["h"])) * 16 - 26) - cam
			if p2.x < -40 or p2.y < -40 or p2.x > 360 or p2.y > 240:
				continue
			draw_texture_rect_region(tiles, Rect2(p2 - Vector2(12, 12), Vector2(24, 24)), glow, Color(1, 1, 1, strength * 0.7))
