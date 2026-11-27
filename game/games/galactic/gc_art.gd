class_name GCArt
extends RefCounted
## Grafik von Galactic Crystal – komplett im Code als Vektorformen gezeichnet (keine fremden Assets).
## Stil (an Weltraum-Bauspiele für Mobilgeräte angelehnt): Draufsicht, dunkle Umrisse, weiche Schattierung, kräftige Akzente,
## leuchtende Kristalle auf einem dunklen, blaugrünen fremden Planeten.
## Godot speichert die Zeichenbefehle je Knoten – gezeichnet wird also nur einmal, nicht pro Bild.

const OUTLINE := Color8(14, 20, 30)
const METAL_L := Color8(204, 214, 226)
const METAL := Color8(150, 162, 178)
const METAL_D := Color8(96, 108, 126)
const METAL_DD := Color8(58, 66, 80)
const GLASS := Color8(110, 222, 255)
const CORE := Color8(110, 246, 162)
const WING := Color8(66, 136, 238)
const WING_L := Color8(156, 200, 255)
const CARGO := Color8(242, 160, 62)
const CARGO_D := Color8(178, 104, 32)
const BAY := Color8(58, 212, 194)
const TANK := Color8(246, 210, 72)
const TANK_D := Color8(186, 146, 30)
const FLAME := Color8(255, 150, 58)
const FLAME_HOT := Color8(255, 236, 160)
const CRYSTAL := Color8(118, 240, 255)
const CRYSTAL_D := Color8(52, 150, 214)
const CRYSTAL_GLOW := Color(0.46, 0.94, 1.0, 0.22)
const WARN := Color8(255, 196, 40)
const SHADOW := Color(0, 0, 0, 0.28)

const OUTLINE_W := 2.0


# --- Grundformen ---------------------------------------------------------------------

static func circle_pts(c: Vector2, r: float, seg := 24, squash := 1.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in seg:
		var a := TAU * i / seg
		pts.append(c + Vector2(cos(a) * r, sin(a) * r * squash))
	return pts


static func rrect_pts(r: Rect2, rad: float, seg := 4) -> PackedVector2Array:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var corners := [
		[r.position + Vector2(r.size.x - rad, rad), -PI / 2],
		[r.position + Vector2(r.size.x - rad, r.size.y - rad), 0.0],
		[r.position + Vector2(rad, r.size.y - rad), PI / 2],
		[r.position + Vector2(rad, rad), PI],
	]
	for c in corners:
		for i in seg + 1:
			var a: float = c[1] + (PI / 2) * i / seg
			pts.append(c[0] + Vector2(cos(a), sin(a)) * rad)
	return pts


static func fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3:
		ci.draw_colored_polygon(pts, col)


static func outline(ci: CanvasItem, pts: PackedVector2Array, col := OUTLINE, w := OUTLINE_W) -> void:
	if pts.size() < 2:
		return
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, col, w, true)


static func shape(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := OUTLINE_W) -> void:
	fill(ci, pts, col)
	outline(ci, pts, OUTLINE, w)


## Metallplatte mit Lichtkante oben und Schatten unten.
static func plate(ci: CanvasItem, r: Rect2, col := METAL, rad := 5.0) -> void:
	fill(ci, rrect_pts(r, rad), col)
	var hl := Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, r.size.y * 0.28))
	fill(ci, rrect_pts(hl, rad * 0.6), Color(1, 1, 1, 0.18))
	var sh := Rect2(r.position + Vector2(3, r.size.y * 0.72), Vector2(r.size.x - 6, r.size.y * 0.28 - 3))
	fill(ci, rrect_pts(sh, rad * 0.6), Color(0, 0, 0, 0.16))
	outline(ci, rrect_pts(r, rad))


static func rivets(ci: CanvasItem, r: Rect2, col := METAL_D) -> void:
	var m := minf(r.size.x, r.size.y) * 0.18
	for p in [r.position + Vector2(m, m), r.position + Vector2(r.size.x - m, m),
			r.position + Vector2(m, r.size.y - m), r.position + r.size - Vector2(m, m)]:
		ci.draw_circle(p, maxf(1.5, m * 0.32), col, true, -1.0, true)


static func label(ci: CanvasItem, pos: Vector2, text: String, size := 22, col := Color.WHITE) -> void:
	var font := ThemeDB.fallback_font
	var w := 600.0
	var p := pos + Vector2(-w / 2.0, size * 0.35)
	ci.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 6, Color(OUTLINE, 0.9))
	ci.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)


static func crystal_shape(ci: CanvasItem, c: Vector2, s: float, angle := 0.0, col := CRYSTAL, glow := true) -> void:
	if glow:
		ci.draw_circle(c, s * 1.15, CRYSTAL_GLOW, true, -1.0, true)
	var pts := PackedVector2Array()
	for p in [Vector2(0, -1.0), Vector2(0.45, -0.45), Vector2(0.45, 0.55), Vector2(0, 1.0),
			Vector2(-0.45, 0.55), Vector2(-0.45, -0.45)]:
		pts.append(c + (p * s).rotated(angle))
	fill(ci, pts, col)
	var facet := PackedVector2Array([pts[0], pts[1], pts[2], c + (Vector2(0, 0.2) * s).rotated(angle)])
	fill(ci, facet, Color(1, 1, 1, 0.35))
	var dark := PackedVector2Array([pts[3], pts[4], pts[5], c + (Vector2(0, 0.2) * s).rotated(angle)])
	fill(ci, dark, Color(CRYSTAL_D, 0.55))
	outline(ci, pts, OUTLINE, maxf(1.2, s * 0.12))


# --- Schiffsteile ----------------------------------------------------------------------
# Gezeichnet zentriert um (0, 0) in Grundstellung (vorne = oben). Größe w×h Felder à cell Pixel.

static func draw_part(ci: CanvasItem, id: String, cell: float, bay_empty := 0) -> void:
	var s := GCParts.size(id, 0)
	var size := Vector2(s) * cell
	var r := Rect2(-size / 2.0, size).grow(-cell * 0.05)
	var u := cell / 32.0
	match id:
		"core":
			plate(ci, r, METAL)
			ci.draw_circle(Vector2.ZERO, cell * 0.34, METAL_DD, true, -1.0, true)
			ci.draw_circle(Vector2.ZERO, cell * 0.26, Color(CORE, 0.35), true, -1.0, true)
			ci.draw_circle(Vector2.ZERO, cell * 0.17, CORE, true, -1.0, true)
			ci.draw_circle(Vector2(-cell * 0.05, -cell * 0.06), cell * 0.06, Color(1, 1, 1, 0.8), true, -1.0, true)
			outline(ci, circle_pts(Vector2.ZERO, cell * 0.34, 20))
		"cockpit":
			var w := r.size.x
			var hull := PackedVector2Array([
				Vector2(-w / 2, r.end.y), Vector2(-w / 2, r.position.y + r.size.y * 0.45),
				Vector2(-w * 0.22, r.position.y + 2 * u), Vector2(w * 0.22, r.position.y + 2 * u),
				Vector2(w / 2, r.position.y + r.size.y * 0.45), Vector2(w / 2, r.end.y)])
			fill(ci, hull, METAL)
			fill(ci, PackedVector2Array([hull[1], hull[2], hull[3], hull[4]]), Color(1, 1, 1, 0.12))
			outline(ci, hull)
			var glass := circle_pts(Vector2(0, -cell * 0.06), cell * 0.27, 20, 1.25)
			fill(ci, glass, GLASS)
			fill(ci, circle_pts(Vector2(-cell * 0.08, -cell * 0.16), cell * 0.09, 12, 1.4), Color(1, 1, 1, 0.55))
			outline(ci, glass)
		"block":
			plate(ci, r, METAL_D)
			rivets(ci, r, METAL_DD)
		"wing_s", "wing_m", "wing_l":
			var fin := Rect2(r.position.x + 2 * u, -cell * 0.32, r.size.x - 4 * u, cell * 0.64)
			shape(ci, rrect_pts(fin, cell * 0.3, 6), WING)
			ci.draw_line(Vector2(fin.position.x + cell * 0.3, -cell * 0.04),
				Vector2(fin.end.x - cell * 0.3, -cell * 0.04), WING_L, 3.0 * u, true)
			ci.draw_line(Vector2(fin.position.x + cell * 0.3, cell * 0.14),
				Vector2(fin.end.x - cell * 0.3, cell * 0.14), Color(0, 0, 0, 0.18), 3.0 * u, true)
			for x in [fin.position.x + cell * 0.22, fin.end.x - cell * 0.22]:
				ci.draw_circle(Vector2(x, 0), 2.5 * u, Color.WHITE, true, -1.0, true)
		"cargo", "cargo_l":
			plate(ci, r, CARGO)
			var inner := r.grow(-cell * 0.16)
			outline(ci, rrect_pts(inner, 3.0), CARGO_D, 2.0 * u)
			ci.draw_line(inner.position, inner.end, CARGO_D, 2.0 * u, true)
			ci.draw_line(Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y), CARGO_D, 2.0 * u, true)
			if id == "cargo_l":
				ci.draw_rect(Rect2(r.position.x + 3, r.get_center().y - cell * 0.12, r.size.x - 6, cell * 0.24),
					Color(METAL_DD, 0.85), true)
		"bay", "bay_2":
			plate(ci, r, METAL)
			for i in s.x:
				var c := Vector2(r.position.x + (i + 0.5) * r.size.x / s.x, 0)
				ci.draw_circle(c, cell * 0.36, METAL_DD, true, -1.0, true)
				ci.draw_circle(c, cell * 0.36, BAY, false, 3.0 * u, true)
				if (bay_empty >> i) & 1 == 0:
					draw_drone(ci, cell * 0.19, c)
		"tank_s", "tank":
			var cap := r.grow(-cell * 0.1)
			shape(ci, rrect_pts(cap, cap.size.x * 0.5, 8), TANK)
			for k in s.y * 2 - 1:
				var y := cap.position.y + cap.size.y * (k + 1) / (s.y * 2)
				ci.draw_line(Vector2(cap.position.x + 2, y), Vector2(cap.end.x - 2, y), TANK_D, 2.0 * u, true)
			ci.draw_line(Vector2(cap.position.x + cap.size.x * 0.3, cap.position.y + cell * 0.25),
				Vector2(cap.position.x + cap.size.x * 0.3, cap.end.y - cell * 0.25), Color(1, 1, 1, 0.5), 3.0 * u, true)
		"thr", "thr_w", "thr_l":
			var body := Rect2(r.position, Vector2(r.size.x, r.size.y - cell * 0.32))
			plate(ci, body, METAL)
			for i in s.x:
				var cx := r.position.x + (i + 0.5) * r.size.x / s.x
				var top_w := r.size.x / s.x * 0.5
				var bot_w := r.size.x / s.x * 0.78
				var y0 := body.end.y - 2 * u
				var noz := PackedVector2Array([Vector2(cx - top_w / 2, y0), Vector2(cx + top_w / 2, y0),
					Vector2(cx + bot_w / 2, r.end.y), Vector2(cx - bot_w / 2, r.end.y)])
				shape(ci, noz, METAL_DD)
				ci.draw_line(Vector2(cx - bot_w * 0.36, r.end.y - 2 * u), Vector2(cx + bot_w * 0.36, r.end.y - 2 * u),
					FLAME, 3.0 * u, true)
			ci.draw_line(Vector2(r.position.x + cell * 0.2, body.position.y + cell * 0.3),
				Vector2(r.end.x - cell * 0.2, body.position.y + cell * 0.3), METAL_D, 2.0 * u, true)
		_:
			plate(ci, r, Color.MAGENTA)


## Flamme hinter den Düsen eines Triebwerks (in Grundstellung unten), strength 0..1.
static func draw_flame(ci: CanvasItem, id: String, cell: float, strength: float) -> void:
	if strength <= 0.01:
		return
	var s := GCParts.size(id, 0)
	var size := Vector2(s) * cell
	var base_y := size.y / 2.0
	for i in s.x:
		var cx := -size.x / 2.0 + (i + 0.5) * cell
		var w := cell * 0.34
		var l := cell * (0.35 + 0.95 * strength)
		var outer := PackedVector2Array([Vector2(cx - w, base_y), Vector2(cx + w, base_y), Vector2(cx, base_y + l)])
		fill(ci, outer, Color(FLAME, 0.75))
		var inner := PackedVector2Array([Vector2(cx - w * 0.5, base_y), Vector2(cx + w * 0.5, base_y),
			Vector2(cx, base_y + l * 0.6)])
		fill(ci, inner, FLAME_HOT)


## Kleiner Quadcopter (von oben): Arme über Kreuz, vier Rotoren, Rumpf mit Auge in Bay-Farbe.
static func draw_drone(ci: CanvasItem, r: float, c := Vector2.ZERO) -> void:
	var w := maxf(1.2, r * 0.18)
	fill(ci, circle_pts(c + Vector2(3, 4), r * 1.45, 16), SHADOW)
	for i in 4:
		var d := Vector2.from_angle(PI / 4 + i * PI / 2) * r * 1.2
		ci.draw_line(c, c + d, OUTLINE, r * 0.5, true)
		ci.draw_line(c, c + d, METAL_D, r * 0.24, true)
	for i in 4:
		var p := c + Vector2.from_angle(PI / 4 + i * PI / 2) * r * 1.2
		shape(ci, circle_pts(p, r * 0.48, 12), Color(METAL_L, 0.92), w)
		ci.draw_line(p - Vector2(r * 0.36, 0), p + Vector2(r * 0.36, 0), Color(1, 1, 1, 0.7), 1.0, true)
	shape(ci, circle_pts(c, r * 0.78, 16), METAL_L, w)
	ci.draw_circle(c, r * 0.42, BAY, true, -1.0, true)
	ci.draw_circle(c + Vector2(-r * 0.14, -r * 0.16), r * 0.14, Color(1, 1, 1, 0.85), true, -1.0, true)


# --- Vorkommen und Kristalle -------------------------------------------------------------

static func draw_tree(ci: CanvasItem, r: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var teal := rng.randf() < 0.45
	var base := Color8(36, 104, 112) if teal else Color8(70, 50, 120)
	var light := Color8(66, 150, 150) if teal else Color8(106, 78, 168)
	fill(ci, circle_pts(Vector2(6, 8), r, 22, 0.9), SHADOW)
	var crown := PackedVector2Array()
	var lobes := 7
	for i in lobes * 3:
		var a := TAU * i / (lobes * 3)
		var bump := 1.0 + 0.09 * sin(a * lobes + rng.randf() * 0.4)
		crown.append(Vector2(cos(a), sin(a)) * r * bump)
	shape(ci, crown, base, 2.5)
	for k in 5:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.15, 0.5) * r
		fill(ci, circle_pts(Vector2(cos(a), sin(a)) * d + Vector2(-r * 0.12, -r * 0.14), r * rng.randf_range(0.22, 0.34), 14), light)
	fill(ci, circle_pts(Vector2(-r * 0.3, -r * 0.35), r * 0.18, 12), Color(1, 1, 1, 0.12))
	for k in 3:
		var a := rng.randf() * TAU
		crystal_shape(ci, Vector2(cos(a), sin(a)) * r * rng.randf_range(0.25, 0.6), r * 0.14, rng.randf() * PI, CRYSTAL, false)


static func draw_rock(ci: CanvasItem, r: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pts := PackedVector2Array()
	var n := 9
	var off := rng.randf() * TAU
	for i in n:
		var a := off + TAU * i / n
		pts.append(Vector2(cos(a), sin(a)) * r * rng.randf_range(0.82, 1.05))
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(6, 8))
	fill(ci, shadow, SHADOW)
	shape(ci, pts, Color8(96, 90, 120), 2.5)
	var top := PackedVector2Array()
	for p in pts:
		top.append(p * 0.62 + Vector2(-r * 0.12, -r * 0.16))
	fill(ci, top, Color8(128, 122, 156))
	ci.draw_line(pts[2] * 0.7, pts[6] * 0.35, Color(OUTLINE, 0.45), 2.0, true)
	for k in 3:
		var p := pts[rng.randi() % n] * 0.72
		crystal_shape(ci, p, r * rng.randf_range(0.18, 0.26), p.angle() + PI / 2, CRYSTAL, k == 0)


static func draw_crystal_item(ci: CanvasItem, s: float, angle: float) -> void:
	crystal_shape(ci, Vector2.ZERO, s, angle)


## Lebensbalken über einem beschädigten Vorkommen.
static func draw_hp(ci: CanvasItem, r: float, ratio: float) -> void:
	var w := r * 1.6
	var rect := Rect2(Vector2(-w / 2, -r - 16), Vector2(w, 7))
	ci.draw_rect(rect.grow(1.5), Color(OUTLINE, 0.85), true)
	ci.draw_rect(Rect2(rect.position, Vector2(w * clampf(ratio, 0.0, 1.0), rect.size.y)), CRYSTAL, true)


# --- Gebäude ---------------------------------------------------------------------------

static func draw_platform(ci: CanvasItem, c: Vector2, radius: float) -> void:
	fill(ci, circle_pts(c, radius + 14, 96), Color(0, 0, 0, 0.25))
	fill(ci, circle_pts(c, radius, 96), Color8(52, 60, 72))
	fill(ci, circle_pts(c, radius * 0.66, 72), Color8(60, 69, 82))
	fill(ci, circle_pts(c, radius * 0.34, 48), Color8(68, 78, 92))
	for i in 24:
		var a := TAU * i / 24.0
		ci.draw_line(c + Vector2.from_angle(a) * radius * 0.34, c + Vector2.from_angle(a) * radius, Color(0, 0, 0, 0.22), 2.0, true)
	for f in [0.34, 0.66]:
		outline(ci, circle_pts(c, radius * f, 72), Color(0, 0, 0, 0.3), 3.0)
	outline(ci, circle_pts(c, radius, 96), Color(CRYSTAL, 0.18), 18.0)
	outline(ci, circle_pts(c, radius, 96), Color(CRYSTAL, 0.65), 4.0)
	for i in 12:
		var a := TAU * i / 12.0 + PI / 12
		ci.draw_circle(c + Vector2.from_angle(a) * (radius - 22), 5.0, Color(CRYSTAL, 0.8), true, -1.0, true)


static func draw_fountain(ci: CanvasItem, c: Vector2, r: float) -> void:
	fill(ci, circle_pts(c + Vector2(8, 10), r, 40), SHADOW)
	shape(ci, circle_pts(c, r, 40), Color8(122, 130, 146), 3.0)
	fill(ci, circle_pts(c, r * 0.8, 40), Color8(30, 120, 150))
	fill(ci, circle_pts(c, r * 0.62, 36), Color8(46, 170, 196))
	outline(ci, circle_pts(c, r * 0.8, 40), Color(OUTLINE, 0.6), 2.0)
	for k in 3:
		outline(ci, circle_pts(c, r * (0.3 + 0.14 * k), 32), Color(1, 1, 1, 0.12), 2.0)
	crystal_shape(ci, c + Vector2(-14, 6), 18, -0.35)
	crystal_shape(ci, c + Vector2(14, 8), 16, 0.4)
	crystal_shape(ci, c + Vector2(0, -6), 26, 0.0, Color8(160, 248, 255))


static func draw_garage(ci: CanvasItem, rect: Rect2, door_right: bool) -> void:
	fill(ci, rrect_pts(Rect2(rect.position + Vector2(10, 12), rect.size), 10), SHADOW)
	plate(ci, rect, METAL_D, 10)
	for i in range(1, 5):
		var x := rect.position.x + rect.size.x * i / 5.0
		ci.draw_line(Vector2(x, rect.position.y + 8), Vector2(x, rect.end.y - 8), Color(0, 0, 0, 0.18), 3.0, true)
	var roof := rect.grow(-22)
	fill(ci, rrect_pts(roof, 8), Color8(84, 96, 114))
	outline(ci, rrect_pts(roof, 8), Color(OUTLINE, 0.5), 2.0)
	var door_h := rect.size.y * 0.62
	var door := Rect2(Vector2(rect.end.x - 18 if door_right else rect.position.x, rect.get_center().y - door_h / 2), Vector2(18, door_h))
	_stripes(ci, door)
	label(ci, rect.get_center() + Vector2(0, -6), "GARAGE", 26)


static func draw_shop(ci: CanvasItem, rect: Rect2, door_right: bool) -> void:
	fill(ci, rrect_pts(Rect2(rect.position + Vector2(10, 12), rect.size), 10), SHADOW)
	plate(ci, rect, Color8(176, 186, 200), 10)
	var roof := rect.grow(-18)
	fill(ci, rrect_pts(roof, 8), Color8(196, 66, 150))
	outline(ci, rrect_pts(roof, 8), Color(OUTLINE, 0.5), 2.0)
	var aw_w := 30.0
	var aw := Rect2(Vector2(rect.end.x - aw_w if door_right else rect.position.x, rect.position.y + 14), Vector2(aw_w, rect.size.y - 28))
	var n := 7
	for i in n:
		var seg := Rect2(aw.position + Vector2(0, aw.size.y * i / n), Vector2(aw.size.x, aw.size.y / n))
		ci.draw_rect(seg, Color.WHITE if i % 2 == 0 else Color8(196, 66, 150), true)
	outline(ci, rrect_pts(aw, 2), OUTLINE, 2.0)
	crystal_shape(ci, rect.get_center() + Vector2(0, -24), 16, 0.0)
	label(ci, rect.get_center() + Vector2(0, 20), "SHOP", 28)


static func draw_site(ci: CanvasItem, rect: Rect2) -> void:
	fill(ci, rrect_pts(rect, 6), Color8(86, 70, 52))
	for k in 18:
		var p := rect.position + Vector2(fmod(k * 97.0, rect.size.x), fmod(k * 61.0, rect.size.y))
		ci.draw_circle(p, 3.0 + k % 3, Color8(70, 56, 42), true, -1.0, true)
	var frame := rect.grow(-30)
	for x in [frame.position.x, frame.end.x]:
		ci.draw_line(Vector2(x, frame.position.y), Vector2(x, frame.end.y), METAL_L, 4.0, true)
	for y in [frame.position.y, frame.get_center().y, frame.end.y]:
		ci.draw_line(Vector2(frame.position.x, y), Vector2(frame.end.x, y), METAL_L, 4.0, true)
	ci.draw_line(frame.position, Vector2(frame.end.x, frame.get_center().y), METAL, 3.0, true)
	_crane(ci, rect)
	for p in [rect.position + Vector2(24, rect.size.y - 22), rect.end - Vector2(26, 24)]:
		shape(ci, PackedVector2Array([p + Vector2(0, -16), p + Vector2(11, 10), p + Vector2(-11, 10)]), Color8(255, 130, 40))
	_stripe_border(ci, rect)
	label(ci, rect.get_center() + Vector2(0, -rect.size.y / 2 - 22), "BAUSTELLE", 22, WARN)


## Turmdrehkran von oben: Mast, gelber Gitterausleger, Gegengewicht, Laufkatze.
static func _crane(ci: CanvasItem, rect: Rect2) -> void:
	var m := rect.position + Vector2(rect.size.x * 0.74, rect.size.y * 0.62)
	var dir := Vector2.from_angle(deg_to_rad(-150.0))
	var jib_end := m + dir * rect.size.x * 0.78
	var ctr_end := m - dir * 56.0
	var nrm := dir.orthogonal()
	ci.draw_line(ctr_end + Vector2(8, 10), jib_end + Vector2(8, 10), SHADOW, 14.0, true)
	ci.draw_line(ctr_end, jib_end, OUTLINE, 16.0, true)
	ci.draw_line(ctr_end, jib_end, WARN, 11.0, true)
	var n := 12
	for i in n:
		var a := m.lerp(jib_end, float(i) / n)
		var b := m.lerp(jib_end, float(i + 1) / n)
		ci.draw_line(a + nrm * 4.0, b - nrm * 4.0, Color8(150, 110, 20), 2.0, true)
	var cw := PackedVector2Array([ctr_end + dir * 14 + nrm * 16, ctr_end + dir * 14 - nrm * 16,
		ctr_end - dir * 10 - nrm * 16, ctr_end - dir * 10 + nrm * 16])
	shape(ci, cw, METAL_D)
	var t := m.lerp(jib_end, 0.62)
	shape(ci, rrect_pts(Rect2(t - Vector2(9, 9), Vector2(18, 18)), 3), METAL)
	ci.draw_circle(t, 3.0, OUTLINE, true, -1.0, true)
	shape(ci, rrect_pts(Rect2(m - Vector2(14, 14), Vector2(28, 28)), 4), METAL_L)
	ci.draw_circle(m, 6.0, METAL_D, true, -1.0, true)


static func _stripes(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, Color8(30, 30, 30), true)
	var n := int(r.size.y / 14.0)
	for i in n:
		if i % 2 == 0:
			ci.draw_rect(Rect2(r.position + Vector2(0, i * r.size.y / n), Vector2(r.size.x, r.size.y / n)), WARN, true)
	outline(ci, rrect_pts(r, 2), OUTLINE, 2.0)


static func _stripe_border(ci: CanvasItem, r: Rect2) -> void:
	var w := 10.0
	var seg := 22.0
	var edges := [
		[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
		[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]
	for e in edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n := int(a.distance_to(b) / seg)
		for i in n:
			var p0 := a.lerp(b, float(i) / n)
			var p1 := a.lerp(b, float(i + 1) / n)
			ci.draw_line(p0, p1, WARN if i % 2 == 0 else Color8(30, 30, 30), w, false)


# --- Boden ---------------------------------------------------------------------------

## Kachelbare Bodentexturen (werden von Godot im Hintergrund erzeugt).
static func ground_textures() -> Array:
	var base := NoiseTexture2D.new()
	base.width = 1024
	base.height = 1024
	base.seamless = true
	var n1 := FastNoiseLite.new()
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n1.frequency = 0.004
	n1.fractal_octaves = 4
	n1.seed = 7
	base.noise = n1
	var g1 := Gradient.new()
	g1.offsets = PackedFloat32Array([0.0, 0.42, 0.6, 1.0])
	g1.colors = PackedColorArray([Color8(14, 38, 40), Color8(20, 52, 52), Color8(26, 62, 58), Color8(34, 74, 64)])
	base.color_ramp = g1

	var detail := NoiseTexture2D.new()
	detail.width = 512
	detail.height = 512
	detail.seamless = true
	var n2 := FastNoiseLite.new()
	n2.noise_type = FastNoiseLite.TYPE_CELLULAR
	n2.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	n2.frequency = 0.03
	n2.seed = 11
	detail.noise = n2
	var g2 := Gradient.new()
	g2.offsets = PackedFloat32Array([0.0, 0.06, 0.1, 1.0])
	g2.colors = PackedColorArray([Color(0.55, 0.75, 0.68, 0.32), Color(0.4, 0.6, 0.55, 0.16), Color(0, 0, 0, 0), Color(0, 0, 0, 0)])
	detail.color_ramp = g2
	return [base, detail]
