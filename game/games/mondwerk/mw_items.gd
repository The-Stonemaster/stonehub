class_name MWItems
extends Node2D
## Teile auf Bändern, in Kreuzungen, Verteilern und Sortierern sowie das Filter-Symbol der Sortierer.
## Jedes Bild neu, aber nur in den sichtbaren Abschnitten.

const T := 16.0
const S := 8.0

var render: MWRender
static var draw_usec := 0               ## Messung: Rechenzeit seit dem Zurücksetzen
var _src: Array[Rect2] = []


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	var w := render.world
	if w == null:
		return
	var t0 := Time.get_ticks_usec()
	var tex := MWArt.atlas
	if _src.is_empty():
		_src.append(Rect2())
		for i in range(1, MWDefs.ITEM_COUNT):
			_src.append(Rect2(MWArt.region("item_%d" % i)))
	var src := _src
	var half := Vector2(S, S) * 0.5
	var n := 0
	var vis := render.view.grow(T)
	for ch in render.visible_chunks():
		for b in ch.belts:
			var cnt := b.items.size()
			if cnt == 0:
				continue
			var c := (Vector2(b.x, b.y) + Vector2(0.5, 0.5)) * T
			if not vis.has_point(c):
				continue
			var tint := render.shade_of(b)
			for j in cnt:
				var p := c + MWRender._belt_point(b, b.pos[j]) * T
				draw_texture_rect_region(tex, Rect2((p - half).round(), Vector2(S, S)), src[b.items[j]], tint)
				n += 1
		for b in ch.others:
			if b.kind != MWDefs.K_CROSS and b.kind != MWDefs.K_SPLIT and b.kind != MWDefs.K_SORTER:
				continue
			var c2 := (Vector2(b.x, b.y) + Vector2(0.5, 0.5)) * T
			for j in b.pass_items.size():
				var item := b.pass_items[j]
				if item != 0:
					var d := Vector2(MWDefs.DIRS[b.pass_from[j]])
					var f := clampf(b.pass_t[j] / MWDefs.PASS_TIME, 0.0, 1.0)
					var p2 := c2 + d * (0.5 - f) * 0.5 * T
					draw_texture_rect_region(tex, Rect2((p2 - half).round(), Vector2(S, S)), src[item], render.shade_of(b))
					n += 1
			if b.kind == MWDefs.K_SORTER and b.filter != 0:
				var d2 := Vector2(MWDefs.DIRS[b.rot])
				var p3 := c2 - d2 * 0.18 * T
				draw_texture_rect_region(tex, Rect2((p3 - Vector2(3, 3)).round(), Vector2(6, 6)), src[b.filter])
	render.instances_i = n
	draw_usec += Time.get_ticks_usec() - t0
