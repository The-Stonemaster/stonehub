class_name MWOverlay
extends Node2D
## Overlay über den Gebäuden: Stromleitungen, Rakete auf der Startrampe, Versorgungsbereiche,
## Bauvorschau, Cursor und die Baudrohne. Wird jedes Bild neu gezeichnet (wenige Aufrufe).

const T := 16.0
const CABLE := Color(0.08, 0.08, 0.1, 0.85)
const CABLE_HI := Color(0.55, 0.5, 0.42, 0.9)
const OK := Color(0.45, 1.0, 0.55)
const BAD := Color(1.0, 0.35, 0.3)

var render: MWRender


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	var w := render.world
	if w == null:
		return
	var amb := render.ambient
	_draw_cables(w, amb)
	_draw_rocket(w, amb)
	if render.show_power:
		_draw_power_areas(w)
	if render.show_cursor and render.ghost_type != "" and not render.demolish_mode:
		_draw_outputs(w)
	if render.show_cursor:
		_draw_ghost(w)
		_draw_cursor(w)
	_draw_drone(amb)


func _draw_cables(w: MWWorld, amb: Color) -> void:
	var v := render.view.grow(T * 10.0)
	var col := Color(CABLE_HI.r * amb.r, CABLE_HI.g * amb.g, CABLE_HI.b * amb.b, CABLE_HI.a)
	for link in w.power_links:
		var a: Vector2 = link[0] * T + Vector2(0, -3)
		var b: Vector2 = link[1] * T + Vector2(0, -3)
		if not v.has_point(a) and not v.has_point(b):
			continue
		var pts := PackedVector2Array()
		var sag := minf(a.distance_to(b) * 0.06, 6.0)
		for i in 7:
			var t := i / 6.0
			pts.append(a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
		draw_polyline(pts, CABLE, 1.6)
		draw_polyline(pts, col, 0.6)


func _draw_rocket(w: MWWorld, amb: Color) -> void:
	var p := w.pad
	if p == null:
		return
	var c := p.center() * T
	var r := MWArt.region("rakete")
	var fl := MWArt.region("flamme")
	var tint := Color(amb.r, amb.g, amb.b)
	match p.pad_state:
		0, 1:
			var shake := Vector2.ZERO
			if p.pad_state == 1 and p.pad_t < 3.0:
				shake = Vector2(sin(render.drone_t * 60.0), cos(render.drone_t * 47.0)) * 0.6
				draw_texture_rect_region(MWArt.atlas, Rect2(c - Vector2(10, 10), Vector2(20, 20)), Rect2(fl), Color(1, 1, 1, 0.5))
			# Füllstand als Ring
			var k := clampf(float(p.fuel) / float(w.rocket_target()), 0.0, 1.0)
			draw_arc(c, 11.0, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(1.0, 0.85, 0.3, 0.9), 1.5)
			draw_texture_rect_region(MWArt.atlas, Rect2(c - Vector2(9, 9) + shake, Vector2(18, 18)), Rect2(r), tint)
		2:
			var t := 1.0 - p.pad_t / MWDefs.LAUNCH_TIME
			var lift := t * t
			var size := 18.0 * (1.0 + lift * 2.5)
			var pos := c + Vector2(0, -lift * 220.0)
			for i in 6:
				var sm := c + Vector2(sin(i * 2.1) * (6.0 + t * 30.0), cos(i * 1.7) * (6.0 + t * 30.0))
				draw_circle(sm, 4.0 + t * 10.0, Color(0.8, 0.8, 0.82, 0.5 * (1.0 - t)))
			var fs := size * 1.4
			draw_texture_rect_region(MWArt.atlas, Rect2(pos + Vector2(-fs * 0.5, size * 0.1), Vector2(fs, fs)), Rect2(fl))
			draw_texture_rect_region(MWArt.atlas, Rect2(pos - Vector2(size, size) * 0.5, Vector2(size, size)), Rect2(r),
				Color(1, 1, 1, clampf(1.6 - t * 1.4, 0.0, 1.0)))
		3:
			var t3 := 1.0 - p.pad_t / MWDefs.RELOAD_TIME
			draw_texture_rect_region(MWArt.atlas, Rect2(c - Vector2(9, 9), Vector2(18, 18)), Rect2(r), Color(tint, clampf(t3 * 2.0 - 1.0, 0.0, 1.0)))


func _draw_power_areas(w: MWWorld) -> void:
	var v := render.view.grow(T * 6.0)
	for b: MWBuilding in w.buildings.values():
		if b.kind != MWDefs.K_POLE and b.kind != MWDefs.K_CORE:
			continue
		var r := MWDefs.POLE_AREA if b.kind == MWDefs.K_POLE else MWDefs.CORE_AREA
		var rect := Rect2(Vector2(b.x - r, b.y - r) * T, Vector2(b.size + r * 2, b.size + r * 2) * T)
		if not v.intersects(rect):
			continue
		draw_rect(rect, Color(0.4, 0.8, 1.0, 0.07))
		draw_rect(rect, Color(0.4, 0.8, 1.0, 0.35), false, 1.0)
	# Versorgte Gebäude ohne Netz markieren
	for b: MWBuilding in w.buildings.values():
		if MWWorld._uses_power(b) and b.net < 0:
			var c := b.center() * T
			if v.has_point(c):
				draw_circle(c, 4.0, Color(1.0, 0.3, 0.2, 0.85))
				draw_line(c + Vector2(-2, -2), c + Vector2(2, 2), Color.WHITE, 1.0)


func _draw_ghost(w: MWWorld) -> void:
	var cells := render.ghost_cells
	if render.ghost_type == "" or render.demolish_mode:
		return
	var type := render.ghost_type
	var s := MWDefs.size_of(type)
	var name := type
	var r := MWArt.region(name)
	if MWArt.animated(name):
		r.size.x = r.size.x / 4
	var kind := int(MWDefs.def(type)["kind"])
	var dir: bool = kind == MWDefs.K_BELT or kind == MWDefs.K_MACHINE or kind == MWDefs.K_DRILL or kind == MWDefs.K_SORTER
	if cells.is_empty():
		cells = [render.cursor]
	for cell in cells:
		var col := Color(OK, 0.7) if render.ghost_ok else Color(BAD, 0.7)
		var c := (Vector2(cell) + Vector2(s, s) * 0.5) * T
		draw_set_transform(c, (render.ghost_rot * PI * 0.5) if dir else 0.0, Vector2.ONE)
		draw_texture_rect_region(MWArt.atlas, Rect2(-Vector2(s, s) * T * 0.5, Vector2(s, s) * T), Rect2(r), col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if dir:
			_draw_ghost_direction(cell, s, render.ghost_rot, kind)
	if type == "mast":
		var c2 := (Vector2(render.cursor) + Vector2(0.5, 0.5)) * T
		draw_arc(c2, MWDefs.POLE_LINK * T, 0, TAU, 64, Color(0.4, 0.8, 1.0, 0.4), 1.0)
		var a := MWDefs.POLE_AREA
		draw_rect(Rect2((Vector2(render.cursor) - Vector2(a, a)) * T, Vector2(a * 2 + 1, a * 2 + 1) * T), Color(0.4, 0.8, 1.0, 0.5), false, 1.0)
		# Leitung zum nächsten Mast jedes Netzes in Reichweite
		var nearest := {}
		var here := Vector2(render.cursor) + Vector2(0.5, 0.5)
		for b: MWBuilding in w.buildings.values():
			if b.kind == MWDefs.K_POLE or b.kind == MWDefs.K_CORE:
				var lim := MWDefs.POLE_LINK + (1.0 if b.kind == MWDefs.K_CORE else 0.0)
				var d := b.center().distance_to(here)
				if d <= lim and (not nearest.has(b.net) or d < float(nearest[b.net][0])):
					nearest[b.net] = [d, b.center()]
		for k in nearest:
			draw_line(c2, nearest[k][1] * T, Color(0.5, 0.9, 1.0, 0.7), 1.0)


## Ausrichtung der Vorschau: Ausgabefelder gelb markiert, großer pulsierender Pfeil von der Mitte
## über den Rand hinaus (Band: Pfeil in Laufrichtung)
func _draw_ghost_direction(cell: Vector2i, s: int, rot: int, kind: int) -> void:
	var d := Vector2(MWDefs.DIRS[rot])
	var c := (Vector2(cell) + Vector2(s, s) * 0.5) * T
	var pulse := 0.65 + 0.35 * sin(render.drone_t * 7.0)
	if kind != MWDefs.K_BELT:
		var dummy := MWBuilding.new()
		dummy.x = cell.x
		dummy.y = cell.y
		dummy.size = s
		dummy.rot = rot
		for k in s:
			var ft := render.world._front_tile(dummy, k)
			var fr := Rect2(Vector2(ft) * T, Vector2(T, T))
			draw_rect(fr, Color(1.0, 0.82, 0.25, 0.28 * pulse + 0.1))
			draw_rect(fr.grow(-0.5), Color(1.0, 0.85, 0.3, 0.9), false, 1.0)
			_arrow(fr.get_center() - d * 4.0, d, 8.0, 2.0, 3.5, Color(1.0, 0.9, 0.4, 0.95))
		var start := c + d * (s * T * 0.5 - T * 0.55)
		_arrow(start, d, T * 0.95, 3.0, 6.0, Color(1.0, 0.95, 0.6, pulse))
	else:
		_arrow(c - d * T * 0.3, d, T * 1.15, 2.2, 5.0, Color(1.0, 0.95, 0.6, pulse))


## Im Baumodus: kleiner Ausgabepfeil an jeder Maschine, jedem Bohrer und Sortierer im Bild
func _draw_outputs(w: MWWorld) -> void:
	var v := render.view.grow(T * 2.0)
	for ch in render.visible_chunks():
		for b in ch.others:
			if b.kind != MWDefs.K_MACHINE and b.kind != MWDefs.K_DRILL and b.kind != MWDefs.K_SORTER:
				continue
			var c := b.center() * T
			if not v.has_point(c):
				continue
			var d := Vector2(MWDefs.DIRS[b.rot])
			var edge := c + d * b.size * T * 0.5
			_arrow(edge - d * 3.0, d, 9.0, 1.6, 3.5, Color(1.0, 0.85, 0.3, 0.95))


## Pfeil mit dunklem Rand: Schaft von start in Richtung d, Gesamtlänge len, Spitze halbe Breite head
func _arrow(start: Vector2, d: Vector2, len: float, half_w: float, head: float, col: Color) -> void:
	var n := Vector2(-d.y, d.x)
	var tip := start + d * len
	var base := tip - d * head * 1.3
	var pts := PackedVector2Array([start + n * half_w, base + n * half_w, base + n * head, tip,
		base - n * head, base - n * half_w, start - n * half_w])
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_colored_polygon(pts, col)
	draw_polyline(outline, Color(0.05, 0.05, 0.08, col.a * 0.9), 1.0)


func _draw_cursor(w: MWWorld) -> void:
	var cur := render.cursor
	if not w.in_map(cur.x, cur.y):
		return
	var b := w.building_at(cur.x, cur.y)
	var rect: Rect2
	if b != null and (render.ghost_type == "" or render.demolish_mode):
		rect = Rect2(Vector2(b.x, b.y) * T, Vector2(b.size, b.size) * T)
	else:
		var s := MWDefs.size_of(render.ghost_type) if render.ghost_type != "" else 1
		rect = Rect2(Vector2(cur) * T, Vector2(s, s) * T)
	var col := BAD if render.demolish_mode else Color(1, 1, 1)
	var pulse := 0.6 + 0.4 * sin(render.drone_t * 6.0)
	var r := rect.grow(1.0)
	var l := 4.0
	var c := Color(col, pulse)
	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var sx := 1.0 if corner.x <= r.position.x + 0.1 else -1.0
		var sy := 1.0 if corner.y <= r.position.y + 0.1 else -1.0
		draw_line(corner, corner + Vector2(l * sx, 0), c, 1.0)
		draw_line(corner, corner + Vector2(0, l * sy), c, 1.0)
	# Ausgaberichtung des Gebäudes unter dem Cursor
	if b != null and render.ghost_type == "" and MWRender._directional(b) and b.kind != MWDefs.K_BELT:
		var d := Vector2(MWDefs.DIRS[b.rot])
		var tip := b.center() * T + d * (b.size * T * 0.5 + 5.0)
		draw_line(tip - d * 5.0, tip, Color(1, 0.85, 0.3, pulse), 1.0)


func _draw_drone(amb: Color) -> void:
	var p := render.drone_pos
	var bob := sin(render.drone_t * 3.0) * 1.0
	var night := 1.0 - amb.g
	if night > 0.05:
		# Scheinwerfer
		for i in 4:
			draw_circle(p + Vector2(0, 2), 26.0 - i * 6.0, Color(1.0, 0.95, 0.8, 0.035 * night * (i + 1)))
	draw_circle(p + Vector2(3, 6), 6.5, Color(0, 0, 0, 0.35))
	var r := MWArt.region("drohne")
	var fw := r.size.x / 4
	var f := int(render.drone_t * 24.0) % 4
	var src := Rect2(r.position + Vector2i(f * fw, 0), Vector2(fw, r.size.y))
	draw_texture_rect_region(MWArt.atlas, Rect2((p + Vector2(-10, -13 + bob)).round(), Vector2(20, 20)), src)
