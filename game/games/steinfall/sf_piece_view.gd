class_name SFPieceView
extends Node2D
## Zeigt einen einzelnen Stein mittig in einem Feld (Halten, Vorschau).
## Wird nur neu gezeichnet, wenn sich Stein oder Zustand ändert.

var box := Vector2(120, 80)   ## Größe des Felds, der Stein wird darin zentriert
var cell := 24
var piece := 0
var dimmed := false


func _init(p_box := Vector2(120, 80), p_cell := 24) -> void:
	box = p_box
	cell = p_cell
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func show_piece(t: int, dim := false) -> void:
	if t == piece and dim == dimmed:
		return
	piece = t
	dimmed = dim
	queue_redraw()


func _draw() -> void:
	if piece == 0:
		return
	var atlas := SFArt.atlas(cell)
	var b := SFPieces.bounds(piece)
	var size := Vector2(b.size) * cell
	var origin := ((box - size) * 0.5).round()
	var mod := Color(0.55, 0.55, 0.58, 0.7) if dimmed else Color.WHITE
	var tile := SFArt.TILE_GRAY if dimmed else piece
	for c in SFPieces.cells(piece, 0):
		# y nach oben → Bildschirm nach unten
		var pos := origin + Vector2((c.x - b.position.x) * cell, (b.position.y + b.size.y - 1 - c.y) * cell)
		draw_texture_rect_region(atlas, Rect2(pos, Vector2(cell, cell)), SFArt.tile_rect(cell, tile), mod)
