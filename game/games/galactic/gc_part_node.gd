class_name GCPartNode
extends Node2D
## Zeichnet ein Schiffsteil (zentriert, Grundstellung) und optional seine Triebwerksflamme.

var id := ""
var cell := 32.0
var tint := Color.WHITE
var flame := 0.0:
	set(v):
		if absf(v - flame) > 0.02:
			flame = v
			queue_redraw()
var bay_empty := 0:  ## Drone Bay: Bit k gesetzt = Drohne von Platz k ist unterwegs
	set(v):
		if v != bay_empty:
			bay_empty = v
			queue_redraw()


func _draw() -> void:
	if flame > 0.0 and GCParts.is_thruster(id):
		GCArt.draw_flame(self, id, cell, flame)
	GCArt.draw_part(self, id, cell, bay_empty)
	if tint != Color.WHITE:
		var s := Vector2(GCParts.size(id, 0)) * cell
		draw_rect(Rect2(-s / 2.0, s), tint, true)
