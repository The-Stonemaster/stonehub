class_name PSHud
extends Node2D
## Anzeige in der Oberwelt: Ortsschild beim Betreten eines Gebiets, kleine Uhr mit Sonne/Mond (draußen),
## Hinweis beim Wechsel der Tageszeit.

var world: PSWorld
var banner_text := ""
var banner_t := 0.0
var note_text := ""
var note_t := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func banner(text: String) -> void:
	if text == "":
		return
	banner_text = text
	banner_t = 2.6


func notify(text: String) -> void:
	note_text = text
	note_t = 2.4


func _process(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	note_t = maxf(0.0, note_t - delta)
	queue_redraw()


func _draw() -> void:
	if world == null or world.map == null:
		return
	if banner_t > 0.0:
		var k := minf(1.0, minf(banner_t, 2.6 - banner_t) * 4.0)
		var w := PSFont.width(PSFont.normalize(banner_text)) + 20
		var r := Rect2(6, -20 + 26 * k, w, 17)
		PSUI.panel(self, r)
		PSUI.text(self, r.position + Vector2(10, 4), banner_text, PSUI.TEXT)
	if world.map.outdoors:
		var g := world.game
		var ph := PSDefs.phase(g.minute)
		var r2 := Rect2(266, 4, 50, 14)
		PSUI.panel(self, r2, Color(0.055, 0.085, 0.07, 0.75), Color(1, 1, 1, 0.15))
		PSUI.phase_icon(self, r2.position + Vector2(4, 3), ph)
		PSUI.text(self, r2.position + Vector2(14, 3), PSDefs.clock_text(g.minute), PSUI.TEXT)
	if note_t > 0.0:
		var k2 := minf(1.0, minf(note_t, 2.4 - note_t) * 4.0)
		var w2 := PSFont.width(PSFont.normalize(note_text)) + 20
		var r3 := Rect2(160 - w2 / 2.0, 22, w2, 17)
		PSUI.panel(self, r3, Color(0.055, 0.085, 0.07, 0.85 * k2), Color(PSUI.GOLD, 0.6 * k2))
		PSUI.text(self, r3.position + Vector2(10, 4), note_text, Color(PSUI.GOLD, k2))
