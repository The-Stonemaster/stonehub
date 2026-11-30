class_name PENames
extends Node2D
## Namen über den Panzern (Bildschirmkoordinaten, weiß mit dunklem Rand wie im Vorbild).

var render: PERender
var font: Font


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font


func _draw() -> void:
	if render == null or render.world == null:
		return
	var w := render.world
	var size := 17
	for t in w.tanks:
		if t.name == "" or t.alpha < 0.3 or t.role == PEObj.R.DOMINATOR:
			continue
		if t == w.player:
			continue
		var p := render.world_to_screen(t.draw_pos(render._f))
		if p.x < -100 or p.y < -100 or p.x > render.screen.x + 100 or p.y > render.screen.y + 100:
			continue
		var r := t.radius * render.zoom
		var fs := size + 4 if t.role == PEObj.R.BOSS or t.role == PEObj.R.MOTHERSHIP else size
		var tw := font.get_string_size(t.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2(p.x - tw * 0.5, p.y - r - 12.0).round()
		draw_string_outline(font, at, t.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.2, 0.2, 0.2, t.alpha))
		draw_string(font, at, t.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, t.alpha))
