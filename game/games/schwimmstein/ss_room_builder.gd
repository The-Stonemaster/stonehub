class_name SSRoomBuilder
extends RefCounted
## Baut aus einem fertigen Raumplan (SSGen.Room) die Geometrie und die Kollisionsformen.
## Läuft in Hintergrund-Threads: liefert nur Arrays und Daten, keine Szenenknoten.
##
## Ergebnis (Dictionary):
##   op     – Arrays der festen Geometrie (Fliesenshader): Wände mit Bögen, Pfeilervorlagen, Decke mit
##            Oberlichtern und Ringen, Boden, Stege mit Leitern, Säulen, Beete mit Pflanzen, Ranken, Lampen
##   fall   – Arrays der Wasserfall-Vorhänge (durchscheinend, laufende Schlieren)
##   shaft  – Arrays der Lichtkegel unter Oberlichtern ohne Wasserfall
##   shapes – Kollisionsformen [{"k": "box", "c", "s"} | {"k": "cyl", "c", "r", "h"}]
##   falls  – Wasserfälle (x, z, Radius, Stärke) für Wasser, Gischt und Ton
##   tris   – Dreiecke gesamt (Statistik)

const ARC := 10
const FY := SSGen.FLOOR_Y

var r: SSGen.Room
var rng := RandomNumberGenerator.new()
var op := SSMesh.new()
var veg := SSMesh.new()          ## Pflanzen (eigene Stücke, werden nach der Architektur eingehängt)
var fall := SSMesh.new()
var shaft := SSMesh.new()
var shapes: Array = []
var falls: Array[Vector4] = []
var col_wall := SSArt.TILE_WHITE
var col_band := SSArt.TILE_BLUE
var col_floor := SSArt.TILE_FLOOR
var tile_wall := 0.2


const CHUNK_TRIS := 12000       ## höchstens so viele Dreiecke je Stück (Einhängen verteilt über mehrere Bilder)


static func build(room: SSGen.Room) -> Dictionary:
	var b := SSRoomBuilder.new()
	b.r = room
	b.rng.seed = room.seed ^ 0x5eed
	b._run()
	var chunks: Array = []
	for m: SSMesh in [b.op, b.veg]:
		chunks.append_array(_split(m))
	return {"chunks": chunks, "fall": b.fall.arrays() if not b.fall.is_empty() else [],
		"shaft": b.shaft.arrays() if not b.shaft.is_empty() else [], "shapes": b.shapes, "falls": b.falls,
		"tris": b.op.triangle_count() + b.veg.triangle_count() + b.fall.triangle_count() + b.shaft.triangle_count(),
		"veg_tris": b.veg.triangle_count()}


## Teilt ein Modell in Stücke zu höchstens CHUNK_TRIS Dreiecken (Arrays für add_surface_from_arrays).
static func _split(m: SSMesh) -> Array:
	var out: Array = []
	var n := m.verts.size()
	var step := CHUNK_TRIS * 3
	var i := 0
	while i < n:
		var e := mini(i + step, n)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m.verts.slice(i, e)
		arr[Mesh.ARRAY_NORMAL] = m.norms.slice(i, e)
		arr[Mesh.ARRAY_COLOR] = m.cols.slice(i, e)
		arr[Mesh.ARRAY_TEX_UV] = m.uvs.slice(i, e)
		out.append(arr)
		i = e
	return out


func _run() -> void:
	match r.type:
		SSGen.T.GARDEN:
			col_wall = SSArt.TILE_MINT
			col_band = Color(0.36, 0.62, 0.58)
			col_floor = Color(0.80, 0.92, 0.88)
		SSGen.T.LANES:
			col_band = SSArt.LANE
		SSGen.T.CANAL:
			col_wall = Color(0.80, 0.90, 0.95)
			col_band = SSArt.TILE_DEEP
			col_floor = Color(0.70, 0.86, 0.93)
			tile_wall = 0.25
		SSGen.T.CHAMBER:
			col_wall = Color(0.55, 0.74, 0.80)
			col_band = Color(0.86, 0.92, 0.90)
			col_floor = Color(0.62, 0.80, 0.86)
		SSGen.T.DOME:
			col_band = Color(0.30, 0.56, 0.74)
	_walls()
	_floor()
	if r.type == SSGen.T.DOME:
		_dome()
	else:
		_ceiling(r.inner(), r.height)
	if r.type == SSGen.T.PILLARS or r.type == SSGen.T.GARDEN:
		_beams()
	if r.type == SSGen.T.CANAL:
		_canal_ribs()
	for p in r.pillars:
		_pillar(p, r.height if r.type != SSGen.T.DOME else r.height + 0.01)
	for sk in r.skylights:
		if r.type != SSGen.T.DOME:
			_skylight(sk, r.height)
	for wk in r.walkways:
		_walkway(wk)
	for pl in r.planters:
		_planter(pl)
	if r.island.z > 0.0:
		_island()
	for ln in r.lanes:
		op.set_tiles(0.0)
		op.quad_out(Vector3(ln.position.x, FY + 0.012, ln.position.y), Vector3(ln.end.x, FY + 0.012, ln.position.y),
			Vector3(ln.end.x, FY + 0.012, ln.end.y), Vector3(ln.position.x, FY + 0.012, ln.end.y), SSArt.LANE, Vector3.UP)
	for lp in r.lamps:
		_lamp(lp)
	for v: Array in r.vines:
		_vine(v[0], float(v[1]), int(v[2]))
	_floor_collider()


# --- Wände ------------------------------------------------------------------------------

## Seitenrahmen: Startpunkt auf der Innenfläche, Richtung entlang der Seite, Normale in den Raum.
func _side_frame(s: int) -> Array:
	var inn := r.inner()
	match s:
		0:
			return [Vector2(r.x0(), inn.position.y), Vector2(1, 0), Vector2(0, 1)]
		1:
			return [Vector2(inn.end.x, r.z0()), Vector2(0, 1), Vector2(-1, 0)]
		2:
			return [Vector2(r.x0(), inn.end.y), Vector2(1, 0), Vector2(0, -1)]
		_:
			return [Vector2(inn.position.x, r.z0()), Vector2(0, 1), Vector2(1, 0)]


func _walls() -> void:
	var inn := r.inner()
	var h := r.height
	for s in 4:
		var fr := _side_frame(s)
		var o: Vector2 = fr[0]
		var d: Vector2 = fr[1]
		var n: Vector2 = fr[2]
		var u_min := (inn.position.x - r.x0()) if s % 2 == 0 else (inn.position.y - r.z0())
		var u_max := (inn.end.x - r.x0()) if s % 2 == 0 else (inn.end.y - r.z0())
		var bays: Array = r.sides[s]
		for k in bays.size():
			var bay: SSGen.Bay = bays[k]
			var ua := maxf(k * SSGen.CELL, u_min)
			var ub := minf((k + 1) * SSGen.CELL, u_max)
			if not bay.open:
				_strip(o, d, n, ua, ub, FY, h)
				_wall_box(o, d, n, ua, ub, FY - 0.5, h)
			else:
				var uc := (k + 0.5) * SSGen.CELL
				var rad := bay.arch_w / 2.0
				var spring := bay.arch_h - rad
				_strip(o, d, n, ua, uc - rad, FY, h)
				_strip(o, d, n, uc + rad, ub, FY, h)
				_wall_box(o, d, n, ua, uc - rad, FY - 0.5, h)
				_wall_box(o, d, n, uc + rad, ub, FY - 0.5, h)
				_arch(o, d, n, uc, rad, spring, h, bay.soffit)
				# Scheitel für hohe Masten (vereinfacht als Kasten)
				_wall_box(o, d, n, uc - rad, uc + rad, spring + rad * 0.85, h)
			if k > 0:
				_pilaster(o, d, n, k * SSGen.CELL, h)


## Senkrechte Wandfläche zwischen u0 und u1 mit Bändern: unter Wasser, Wasserlinie (Farbband), darüber.
func _strip(o: Vector2, d: Vector2, n: Vector2, u0: float, u1: float, y0: float, y1: float) -> void:
	if u1 - u0 < 0.01:
		return
	var a := o + d * u0
	var b := o + d * u1
	var out := Vector3(n.x, 0, n.y)
	var cuts := [y0, -0.12, 0.5, y1]
	op.set_tiles(tile_wall, 0.75)
	for i in 3:
		var ya: float = maxf(cuts[i], y0)
		var yb: float = minf(cuts[i + 1], y1)
		if yb <= ya:
			continue
		var c := col_band if i == 1 else col_wall
		if i == 2:
			# oben etwas dunkler (Schatten unter der Decke)
			var ct := SSArt.shade(c, 0.86)
			op.quad4(Vector3(a.x, ya, a.y), Vector3(b.x, ya, b.y), Vector3(b.x, yb, b.y), Vector3(a.x, yb, a.y),
				c, c, ct, ct)
		else:
			op.quad_out(Vector3(a.x, ya, a.y), Vector3(b.x, ya, b.y), Vector3(b.x, yb, b.y), Vector3(a.x, yb, a.y), c, out)
	_fix_last_orientation(out)


## quad4 kennt die gewünschte Richtung nicht: die letzten beiden Dreiecke bei Bedarf umdrehen.
func _fix_last_orientation(out: Vector3) -> void:
	var nv := op.verts.size()
	if nv < 6:
		return
	for t in [nv - 6, nv - 3]:
		var i0: int = t
		if op.norms[i0].dot(out) < 0.0:
			var tmp := op.verts[i0 + 1]
			op.verts[i0 + 1] = op.verts[i0 + 2]
			op.verts[i0 + 2] = tmp
			var tc := op.cols[i0 + 1]
			op.cols[i0 + 1] = op.cols[i0 + 2]
			op.cols[i0 + 2] = tc
			for j in 3:
				op.norms[i0 + j] = -op.norms[i0 + j]


func _wall_box(o: Vector2, d: Vector2, n: Vector2, u0: float, u1: float, y0: float, y1: float) -> void:
	if u1 - u0 < 0.05 or y1 - y0 < 0.05:
		return
	var mid := o + d * ((u0 + u1) / 2.0) - n * (SSGen.WALL_T / 4.0)
	var size := Vector3(absf(d.x) * (u1 - u0) + absf(n.x) * SSGen.WALL_T / 2.0, y1 - y0,
		absf(d.y) * (u1 - u0) + absf(n.y) * SSGen.WALL_T / 2.0)
	shapes.append({"k": "box", "c": Vector3(mid.x, (y0 + y1) / 2.0, mid.y), "s": size})


func _pilaster(o: Vector2, d: Vector2, n: Vector2, u: float, h: float) -> void:
	var c := o + d * u + n * 0.14
	var size := Vector3(absf(d.x) * 1.1 + absf(n.x) * 0.28, h - FY, absf(d.y) * 1.1 + absf(n.y) * 0.28)
	op.set_tiles(tile_wall, 0.6)
	op.box(Vector3(c.x, (FY + h) / 2.0, c.y), size, SSArt.shade(col_wall, 0.97), Basis.IDENTITY, Color(0, 0, 0, 0), true)


func _arch(o: Vector2, d: Vector2, n: Vector2, uc: float, rad: float, spring: float, h: float, soffit: bool) -> void:
	var out := Vector3(n.x, 0, n.y)
	op.set_tiles(tile_wall, 0.75)
	var pts: Array[Vector2] = []   # (u, y) auf dem Bogen, von links nach rechts
	for i in ARC + 1:
		var th := PI * (1.0 - float(i) / ARC)
		pts.append(Vector2(uc + cos(th) * rad, spring + sin(th) * rad))
	# Zwickel über dem Bogen bis zur Decke
	for i in ARC:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var a := o + d * p0.x
		var b := o + d * p1.x
		var ct := SSArt.shade(col_wall, 0.86)
		op.quad_out(Vector3(a.x, p0.y, a.y), Vector3(b.x, p1.y, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y), ct, out)
	# Bogenrahmen (Archivolte), steht 0,15 m vor
	var trim := SSArt.shade(col_band, 1.12) if r.type != SSGen.T.CHAMBER else SSArt.TILE_WHITE
	var depth := 0.16
	var wide := 0.55
	op.set_tiles(0.12, 0.6)
	for i in ARC:
		var th0 := PI * (1.0 - float(i) / ARC)
		var th1 := PI * (1.0 - float(i + 1) / ARC)
		var e0 := Vector2(cos(th0), sin(th0))
		var e1 := Vector2(cos(th1), sin(th1))
		var in0 := _p3(o, d, n, uc + e0.x * rad, spring + e0.y * rad, depth)
		var in1 := _p3(o, d, n, uc + e1.x * rad, spring + e1.y * rad, depth)
		var ou0 := _p3(o, d, n, uc + e0.x * (rad + wide), spring + e0.y * (rad + wide), depth)
		var ou1 := _p3(o, d, n, uc + e1.x * (rad + wide), spring + e1.y * (rad + wide), depth)
		op.quad_out(in0, in1, ou1, ou0, trim, out)
		var ou0b := _p3(o, d, n, uc + e0.x * (rad + wide), spring + e0.y * (rad + wide), 0.0)
		var ou1b := _p3(o, d, n, uc + e1.x * (rad + wide), spring + e1.y * (rad + wide), 0.0)
		var mid_e := (e0 + e1).normalized()
		op.quad_out(ou0, ou1, ou1b, ou0b, SSArt.shade(trim, 0.9), Vector3(d.x * mid_e.x, mid_e.y, d.y * mid_e.x))
		var in0b := _p3(o, d, n, uc + e0.x * rad, spring + e0.y * rad, 0.0)
		var in1b := _p3(o, d, n, uc + e1.x * rad, spring + e1.y * rad, 0.0)
		op.quad_out(in0, in1, in1b, in0b, SSArt.shade(trim, 0.85), -Vector3(d.x * mid_e.x, mid_e.y, d.y * mid_e.x))
	# Kämpfer: kleine Platten am Bogenansatz
	for side in [-1.0, 1.0]:
		var u: float = uc + side * (rad + wide * 0.5)
		var c3 := _p3(o, d, n, u, spring - 0.15, 0.12)
		op.set_tiles(0.0)
		op.box(c3, Vector3(absf(d.x) * (wide + 0.3) + absf(n.x) * 0.36, 0.3, absf(d.y) * (wide + 0.3) + absf(n.y) * 0.36),
			SSArt.shade(trim, 0.95))
	if not soffit:
		return
	# Leibung und Gewände durch die Wanddicke (zeichnet nur einer der beiden Räume)
	op.set_tiles(tile_wall, 0.75)
	var t := SSGen.WALL_T
	for side in [-1.0, 1.0]:
		var u: float = uc + side * rad
		var a0 := _p3(o, d, n, u, FY, 0.0)
		var a1 := _p3(o, d, n, u, spring, 0.0)
		var b0 := _p3(o, d, n, u, FY, -t)
		var b1 := _p3(o, d, n, u, spring, -t)
		var inward := Vector3(-d.x * side, 0.0, -d.y * side)
		op.quad_out(a0, b0, b1, a1, SSArt.shade(col_wall, 0.92), inward)
	for i in ARC:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var a0 := _p3(o, d, n, p0.x, p0.y, 0.0)
		var a1 := _p3(o, d, n, p1.x, p1.y, 0.0)
		var b0 := _p3(o, d, n, p0.x, p0.y, -t)
		var b1 := _p3(o, d, n, p1.x, p1.y, -t)
		var mid := Vector2((p0.x + p1.x) / 2.0 - uc, (p0.y + p1.y) / 2.0 - spring).normalized()
		op.quad_out(a0, a1, b1, b0, SSArt.shade(col_wall, 0.84), -Vector3(d.x * mid.x, mid.y, d.y * mid.x))


func _p3(o: Vector2, d: Vector2, n: Vector2, u: float, y: float, v: float) -> Vector3:
	var p := o + d * u + n * v
	return Vector3(p.x, y, p.y)


# --- Boden und Decke ----------------------------------------------------------------------

func _floor() -> void:
	var inn := r.inner()
	op.set_tiles(0.25, 0.65)
	var y := FY
	op.quad_out(Vector3(inn.position.x, y, inn.position.y), Vector3(inn.end.x, y, inn.position.y),
		Vector3(inn.end.x, y, inn.end.y), Vector3(inn.position.x, y, inn.end.y), col_floor, Vector3.UP)
	# Rand aus dunkleren Fliesen entlang der Wände
	var bw := 0.75
	var bc := SSArt.shade(col_band, 1.05)
	var y2 := y + 0.006
	op.quad_out(Vector3(inn.position.x, y2, inn.position.y), Vector3(inn.end.x, y2, inn.position.y),
		Vector3(inn.end.x, y2, inn.position.y + bw), Vector3(inn.position.x, y2, inn.position.y + bw), bc, Vector3.UP)
	op.quad_out(Vector3(inn.position.x, y2, inn.end.y - bw), Vector3(inn.end.x, y2, inn.end.y - bw),
		Vector3(inn.end.x, y2, inn.end.y), Vector3(inn.position.x, y2, inn.end.y), bc, Vector3.UP)
	op.quad_out(Vector3(inn.position.x, y2, inn.position.y + bw), Vector3(inn.position.x + bw, y2, inn.position.y + bw),
		Vector3(inn.position.x + bw, y2, inn.end.y - bw), Vector3(inn.position.x, y2, inn.end.y - bw), bc, Vector3.UP)
	op.quad_out(Vector3(inn.end.x - bw, y2, inn.position.y + bw), Vector3(inn.end.x, y2, inn.position.y + bw),
		Vector3(inn.end.x, y2, inn.end.y - bw), Vector3(inn.end.x - bw, y2, inn.end.y - bw), bc, Vector3.UP)


func _floor_collider() -> void:
	var inn := r.inner()
	shapes.append({"k": "box", "c": Vector3(inn.get_center().x, FY - 1.0, inn.get_center().y),
		"s": Vector3(inn.size.x + 1.2, 2.0, inn.size.y + 1.2)})


## Helligkeit der Decke: dunkler an den Wänden, heller um Oberlichter.
func _ceil_col(x: float, z: float, base: Color) -> Color:
	var inn := r.inner()
	var dw := minf(minf(x - inn.position.x, inn.end.x - x), minf(z - inn.position.y, inn.end.y - z))
	var f := lerpf(0.80, 1.0, clampf(dw / 5.0, 0.0, 1.0))
	for sk in r.skylights:
		var d := Vector2(sk.x, sk.y).distance_to(Vector2(x, z)) - sk.z
		f += 0.1 * clampf(1.0 - d / 6.0, 0.0, 1.0)
	return SSArt.shade(base, minf(f, 1.08))


func _ceiling(area: Rect2, h: float) -> void:
	op.set_tiles(0.0)
	var base := SSArt.CEILING
	var step := 4.0
	var nx := maxi(1, int(ceil(area.size.x / step)))
	var nz := maxi(1, int(ceil(area.size.y / step)))
	var sx := area.size.x / nx
	var sz := area.size.y / nz
	for j in nz:
		for i in nx:
			var x0 := area.position.x + i * sx
			var z0 := area.position.y + j * sz
			var x1 := x0 + sx
			var z1 := z0 + sz
			var cc := Vector2((x0 + x1) / 2.0, (z0 + z1) / 2.0)
			var hole := false
			for sk in r.skylights:
				if Vector2(sk.x, sk.y).distance_to(cc) < sk.z + 2.9:
					hole = true
			if hole:
				continue
			_ceil_quad(x0, z0, x1, z1, h, base)
	for sk in r.skylights:
		_ceiling_ring(sk, h, base, area)


func _ceil_quad(x0: float, z0: float, x1: float, z1: float, h: float, base: Color) -> void:
	var a := Vector3(x0, h, z0)
	var b := Vector3(x1, h, z0)
	var c := Vector3(x1, h, z1)
	var dd := Vector3(x0, h, z1)
	op.tri3(a, b, c, _ceil_col(x0, z0, base), _ceil_col(x1, z0, base), _ceil_col(x1, z1, base))
	op.tri3(a, c, dd, _ceil_col(x0, z0, base), _ceil_col(x1, z1, base), _ceil_col(x0, z1, base))


## Deckenfläche zwischen dem ausgesparten Quadrat (Kantenlänge so, dass es ins 4-m-Raster passt) und dem
## runden Oberlicht.
func _ceiling_ring(sk: Vector4, h: float, base: Color, area: Rect2) -> void:
	# Ausgespart wurden alle 4-m-Zellen mit Mittelpunkt näher als Radius + 2,9 m: diese Zellen hier füllen
	var step_x := area.size.x / maxi(1, int(ceil(area.size.x / 4.0)))
	var step_z := area.size.y / maxi(1, int(ceil(area.size.y / 4.0)))
	var c := Vector2(sk.x, sk.y)
	var rad := sk.z
	var i0 := int(floor((c.x - rad - 4.0 - area.position.x) / step_x))
	var i1 := int(ceil((c.x + rad + 4.0 - area.position.x) / step_x))
	var j0 := int(floor((c.y - rad - 4.0 - area.position.y) / step_z))
	var j1 := int(ceil((c.y + rad + 4.0 - area.position.y) / step_z))
	var seg := 28
	for j in range(maxi(j0, 0), mini(j1, int(round(area.size.y / step_z)))):
		for i in range(maxi(i0, 0), mini(i1, int(round(area.size.x / step_x)))):
			var x0 := area.position.x + i * step_x
			var z0 := area.position.y + j * step_z
			var cc := Vector2(x0 + step_x / 2.0, z0 + step_z / 2.0)
			if c.distance_to(cc) >= rad + 2.9:
				continue
			# Gehört die Zelle zu einem anderen, näheren Oberlicht? Dann baut jenes sie.
			var mine := true
			for o in r.skylights:
				if o != sk and Vector2(o.x, o.y).distance_to(cc) - o.z < c.distance_to(cc) - rad:
					mine = false
			if not mine:
				continue
			_ring_cell(Rect2(x0, z0, step_x, step_z), c, rad, h, base, seg)
	_skylight_rim(sk, h)


## Füllt eine 4-m-Deckenzelle außerhalb des Kreises (Mitte c, Radius rad) in Winkelstücken.
func _ring_cell(cell: Rect2, c: Vector2, rad: float, h: float, base: Color, seg: int) -> void:
	# Ecken außerhalb des Kreises: einfache Unterteilung 4 × 4, Teilstücke im Kreis weglassen bzw. an den Kreis schieben
	var n := 4
	for j in n:
		for i in n:
			var x0 := cell.position.x + cell.size.x * i / n
			var z0 := cell.position.y + cell.size.y * j / n
			var x1 := x0 + cell.size.x / n
			var z1 := z0 + cell.size.y / n
			var pts: Array[Vector2] = [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
			var inside := 0
			for p in pts:
				if p.distance_to(c) < rad:
					inside += 1
			if inside == 4:
				continue
			if inside > 0:
				for k in 4:
					if pts[k].distance_to(c) < rad:
						pts[k] = c + (pts[k] - c).normalized() * rad
			var a := Vector3(pts[0].x, h, pts[0].y)
			var b := Vector3(pts[1].x, h, pts[1].y)
			var cc := Vector3(pts[2].x, h, pts[2].y)
			var dd := Vector3(pts[3].x, h, pts[3].y)
			op.tri3(a, b, cc, _ceil_col(a.x, a.z, base), _ceil_col(b.x, b.z, base), _ceil_col(cc.x, cc.z, base))
			op.tri3(a, cc, dd, _ceil_col(a.x, a.z, base), _ceil_col(cc.x, cc.z, base), _ceil_col(dd.x, dd.z, base))


## Dicker weißer Ring unter dem Oberlicht, Schacht nach oben, Grün am Dachrand.
func _skylight_rim(sk: Vector4, h: float) -> void:
	var c := Vector3(sk.x, h, sk.y)
	var rad := sk.z
	var seg := 28
	var ring_w := 0.9
	var drop := 0.6
	var col := SSArt.TILE_WHITE
	op.set_tiles(0.12, 0.5)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var e0 := Vector3(cos(a0), 0, sin(a0))
		var e1 := Vector3(cos(a1), 0, sin(a1))
		var em := (e0 + e1).normalized()
		# Außenseite des Rings
		op.quad_out(c + e0 * (rad + ring_w) + Vector3.DOWN * drop, c + e1 * (rad + ring_w) + Vector3.DOWN * drop,
			c + e1 * (rad + ring_w), c + e0 * (rad + ring_w), SSArt.shade(col, 0.95), em)
		# Unterseite
		op.quad_out(c + e0 * rad + Vector3.DOWN * drop, c + e1 * rad + Vector3.DOWN * drop,
			c + e1 * (rad + ring_w) + Vector3.DOWN * drop, c + e0 * (rad + ring_w) + Vector3.DOWN * drop,
			SSArt.shade(col, 1.04), Vector3.DOWN)
		# Schacht (innen)
		op.quad_out(c + e0 * rad + Vector3.DOWN * drop, c + e1 * rad + Vector3.DOWN * drop,
			c + e1 * rad + Vector3.UP * 1.7, c + e0 * rad + Vector3.UP * 1.7, SSArt.shade(col, 1.0), -em)
	# Grün am Dachrand (von unten durch das Oberlicht sichtbar)
	var n := rng.randi_range(3, 5)
	for i in n:
		var a := rng.randf() * TAU
		var bs := rng.randf_range(1.2, 2.2)
		var p := c + Vector3(cos(a), 0, sin(a)) * (rad + rng.randf_range(0.6, 1.8)) + Vector3.UP * (1.75 + bs * 0.85)
		veg.set_tiles(0.0)
		var lc: Color = SSArt.LEAF[rng.randi() % 4]
		veg.blob(p, Vector3.ONE * bs, lc, rng, 0.25, SSArt.LEAF_DARK, false)


func _skylight(sk: Vector4, h: float) -> void:
	if sk.w > 0.0:
		_waterfall(Vector2(sk.x, sk.y), sk.z - 0.35, h + 1.5, sk.w)
	else:
		_shaft(Vector2(sk.x, sk.y), sk.z, h)


func _waterfall(c: Vector2, rad: float, top: float, strength: float) -> void:
	var seg := 32
	var bottom := -0.3
	var circ := TAU * rad
	fall.set_tiles(0.0)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(c.x + cos(a0) * rad, 0, c.y + sin(a0) * rad)
		var p1 := Vector3(c.x + cos(a1) * rad, 0, c.y + sin(a1) * rad)
		var u0 := circ * i / seg
		var u1 := circ * (i + 1) / seg
		_fall_quad(p0, p1, u0, u1, top, bottom, strength)
	falls.append(Vector4(c.x, c.y, rad, strength))


func _fall_quad(p0: Vector3, p1: Vector3, u0: float, u1: float, top: float, bottom: float, s: float) -> void:
	var col := Color(1, 1, 1, s)
	var verts := [Vector3(p0.x, top, p0.z), Vector3(p1.x, top, p1.z), Vector3(p1.x, bottom, p1.z), Vector3(p0.x, bottom, p0.z)]
	var uv := [Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, top - bottom), Vector2(u0, top - bottom)]
	var nrm := ((p0 + p1) / 2.0).normalized()
	for t in [[0, 1, 2], [0, 2, 3]]:
		for k: int in t:
			fall.verts.append(verts[k])
			fall.norms.append(nrm)
			fall.cols.append(col)
			fall.uvs.append(uv[k])


func _shaft(c: Vector2, rad: float, h: float) -> void:
	var seg := 20
	var y1 := 0.3
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var e0 := Vector3(cos(a0), 0, sin(a0))
		var e1 := Vector3(cos(a1), 0, sin(a1))
		var t0 := Vector3(c.x, h, c.y) + e0 * rad * 0.95
		var t1 := Vector3(c.x, h, c.y) + e1 * rad * 0.95
		var b0 := Vector3(c.x, y1, c.y) + e0 * rad * 1.18
		var b1 := Vector3(c.x, y1, c.y) + e1 * rad * 1.18
		var nrm := (e0 + e1).normalized()
		var col := Color(1, 1, 1, 0.8)
		var vs := [t0, t1, b1, b0]
		var uv := [Vector2(0, 0), Vector2(0, 0), Vector2(0, 1), Vector2(0, 1)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			for k: int in t:
				shaft.verts.append(vs[k])
				shaft.norms.append(nrm)
				shaft.cols.append(col)
				shaft.uvs.append(uv[k])


func _beams() -> void:
	# Unterzüge zwischen den Säulen entlang der Rasterlinien
	var inn := r.inner()
	var h := r.height
	op.set_tiles(0.0)
	var col := SSArt.shade(SSArt.CEILING, 0.93)
	for i in range(1, r.rect.size.x):
		var x := r.x0() + i * SSGen.CELL
		op.box(Vector3(x, h - 0.4, inn.get_center().y), Vector3(0.9, 0.8, inn.size.y), col, Basis.IDENTITY, Color(0, 0, 0, 0))
	for j in range(1, r.rect.size.y):
		var z := r.z0() + j * SSGen.CELL
		op.box(Vector3(inn.get_center().x, h - 0.45, z), Vector3(inn.size.x, 0.7, 0.9), col, Basis.IDENTITY, Color(0, 0, 0, 0))


func _canal_ribs() -> void:
	var inn := r.inner()
	var h := r.height
	var n := r.rect.size.x if r.axis == 0 else r.rect.size.y
	var width := inn.size.y if r.axis == 0 else inn.size.x
	var rad := width / 2.0
	var spring := h - rad
	op.set_tiles(0.12, 0.5)
	for k in range(0, n + 1):
		var along := (r.x0() if r.axis == 0 else r.z0()) + k * SSGen.CELL
		along = clampf(along, (inn.position.x if r.axis == 0 else inn.position.y) + 0.5,
			(inn.end.x if r.axis == 0 else inn.end.y) - 0.5)
		for i in ARC:
			var th0 := PI * float(i) / ARC
			var th1 := PI * float(i + 1) / ARC
			var p0 := Vector2(cos(th0) * rad, spring + sin(th0) * rad)
			var p1 := Vector2(cos(th1) * rad, spring + sin(th1) * rad)
			var q0 := Vector2(cos(th0) * (rad - 0.6), spring + sin(th0) * (rad - 0.6))
			var q1 := Vector2(cos(th1) * (rad - 0.6), spring + sin(th1) * (rad - 0.6))
			var mid_e := Vector2(cos((th0 + th1) / 2.0), sin((th0 + th1) / 2.0))
			var col := SSArt.shade(col_wall, 0.95)
			for face in [-0.4, 0.4]:
				var f: float = face
				op.quad_out(_cr(along + f, p0), _cr(along + f, p1), _cr(along + f, q1), _cr(along + f, q0), col,
					_axis_vec(f))
			op.quad_out(_cr(along - 0.4, q0), _cr(along - 0.4, q1), _cr(along + 0.4, q1), _cr(along + 0.4, q0),
				SSArt.shade(col, 0.9), -_cr_dir(mid_e))


## Punkt im Kanalquerschnitt: along entlang der Achse, q = (quer zur Mitte, Höhe).
func _cr(along: float, q: Vector2) -> Vector3:
	var inn := r.inner()
	if r.axis == 0:
		return Vector3(along, q.y, inn.get_center().y + q.x)
	return Vector3(inn.get_center().x + q.x, q.y, along)


func _cr_dir(e: Vector2) -> Vector3:
	if r.axis == 0:
		return Vector3(0, e.y, e.x)
	return Vector3(e.x, e.y, 0)


func _axis_vec(sign_v: float) -> Vector3:
	return Vector3(signf(sign_v), 0, 0) if r.axis == 0 else Vector3(0, 0, signf(sign_v))


# --- Kuppel und Insel ---------------------------------------------------------------------

func _dome() -> void:
	var inn := r.inner()
	var h := r.height
	var c := Vector2(r.dome.x, r.dome.y)
	var rad := r.dome.z
	# flache Decke außerhalb des Kuppelkreises
	op.set_tiles(0.0)
	var base := SSArt.CEILING
	var step := 4.0
	var nx := int(ceil(inn.size.x / step))
	var nz := int(ceil(inn.size.y / step))
	var sx := inn.size.x / nx
	var sz := inn.size.y / nz
	for j in nz:
		for i in nx:
			var cell := Rect2(inn.position.x + i * sx, inn.position.y + j * sz, sx, sz)
			var far := 0
			for p in [cell.position, Vector2(cell.end.x, cell.position.y), cell.end, Vector2(cell.position.x, cell.end.y)]:
				if (p as Vector2).distance_to(c) > rad:
					far += 1
			if far == 0:
				continue
			_ring_cell(cell, c, rad, h, base, 32)
	# Kuppel: Ringe bis zum Opaion
	var ocu: Vector4 = r.skylights[0]
	var rings := 6
	var seg := 32
	var top_h := h + rad * 0.62
	op.set_tiles(0.15, 0.55)
	for k in rings:
		var f0 := float(k) / rings
		var f1 := float(k + 1) / rings
		var r0 := lerpf(rad, ocu.z, f0)
		var r1 := lerpf(rad, ocu.z, f1)
		var y0 := h + (top_h - h) * sin(f0 * PI / 2.0)
		var y1 := h + (top_h - h) * sin(f1 * PI / 2.0)
		var col := SSArt.TILE_BLUE.lerp(SSArt.TILE_WHITE, f0 * 0.8)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var e0 := Vector3(cos(a0), 0, sin(a0))
			var e1 := Vector3(cos(a1), 0, sin(a1))
			var p00 := Vector3(c.x, y0, c.y) + e0 * r0
			var p01 := Vector3(c.x, y0, c.y) + e1 * r0
			var p10 := Vector3(c.x, y1, c.y) + e1 * r1
			var p11 := Vector3(c.x, y1, c.y) + e0 * r1
			var inward := -(e0 + e1).normalized() + Vector3.DOWN * 0.5
			op.quad_out(p00, p01, p10, p11, col if (i + k) % 2 == 0 else SSArt.shade(col, 0.96), inward)
	_skylight_rim(Vector4(c.x, c.y, ocu.z, ocu.w), top_h)
	if ocu.w > 0.0:
		_waterfall(c, ocu.z - 0.35, top_h + 1.5, ocu.w)
	else:
		_shaft(c, ocu.z, top_h)
	# Ring unter dem Kuppelansatz
	op.set_tiles(0.12, 0.5)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var e0 := Vector3(cos(a0), 0, sin(a0))
		var e1 := Vector3(cos(a1), 0, sin(a1))
		var cc := Vector3(c.x, h, c.y)
		op.quad_out(cc + e0 * rad + Vector3.DOWN * 0.7, cc + e1 * rad + Vector3.DOWN * 0.7, cc + e1 * rad,
			cc + e0 * rad, SSArt.shade(col_band, 1.1), -(e0 + e1))
		op.quad_out(cc + e0 * rad + Vector3.DOWN * 0.7, cc + e1 * rad + Vector3.DOWN * 0.7,
			cc + e1 * (rad + 0.9) + Vector3.DOWN * 0.7, cc + e0 * (rad + 0.9) + Vector3.DOWN * 0.7,
			SSArt.shade(col_band, 1.2), Vector3.DOWN)


func _island() -> void:
	var c := Vector3(r.island.x, 0, r.island.y)
	var rad := r.island.z
	var seg := 24
	op.set_tiles(0.18, 0.7)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var e0 := Vector3(cos(a0), 0, sin(a0))
		var e1 := Vector3(cos(a1), 0, sin(a1))
		op.quad_out(c + e0 * rad + Vector3.UP * FY, c + e1 * rad + Vector3.UP * FY, c + e1 * rad + Vector3.UP * 0.6,
			c + e0 * rad + Vector3.UP * 0.6, SSArt.TILE_WHITE, e0 + e1)
		op.quad_out(c + e0 * rad + Vector3.UP * 0.6, c + e1 * rad + Vector3.UP * 0.6,
			c + e1 * (rad - 0.4) + Vector3.UP * 0.6, c + e0 * (rad - 0.4) + Vector3.UP * 0.6, SSArt.TILE_BLUE, Vector3.UP)
		op.set_tiles(0.0)
		op.tri_out(c + Vector3.UP * 0.75, c + e0 * (rad - 0.4) + Vector3.UP * 0.6, c + e1 * (rad - 0.4) + Vector3.UP * 0.6,
			Color(0.42, 0.62, 0.30), Vector3.UP)
		op.set_tiles(0.18, 0.7)
	shapes.append({"k": "cyl", "c": Vector3(c.x, (FY + 0.6) / 2.0 - 0.3, c.z), "r": rad, "h": 0.6 - FY + 0.6})
	_tree(c + Vector3.UP * 0.7, rng.randf_range(7.0, 10.0), 1.6)
	for i in rng.randi_range(5, 8):
		var a := rng.randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.5, rad - 1.0) + Vector3.UP * 0.7
		_bush(p, rng.randf_range(0.6, 1.2))


# --- Säulen, Stege, Beete -------------------------------------------------------------------

func _pillar(p: Vector3, h: float) -> void:
	var c := Vector3(p.x, 0, p.y)
	var rad := p.z
	var seg := 14
	op.set_tiles(0.18, 0.7)
	# Schaft mit Band an der Wasserlinie
	op.cylinder(c + Vector3.UP * ((FY + (-0.12)) / 2.0), Vector3.UP, rad + 0.18, -0.12 - FY, seg, col_wall, Color(0, 0, 0, 0), false)
	op.cylinder(c + Vector3.UP * 0.19, Vector3.UP, rad + 0.18, 0.62, seg, col_band, Color(0, 0, 0, 0), false)
	op.cone(c + Vector3.UP * 0.5, Vector3.UP, rad + 0.18, rad, 0.3, seg, SSArt.shade(col_band, 1.1), Color(0, 0, 0, 0), 0.0, false)
	var top := h - 1.3
	op.cylinder(c + Vector3.UP * ((0.8 + top) / 2.0), Vector3.UP, rad, top - 0.8, seg, col_wall, Color(0, 0, 0, 0), false)
	# Kapitell
	op.cone(c + Vector3.UP * top, Vector3.UP, rad, rad + 0.45, 0.9, seg, SSArt.shade(col_wall, 0.94), Color(0, 0, 0, 0), 0.0, false)
	op.cylinder(c + Vector3.UP * (h - 0.2), Vector3.UP, rad + 0.55, 0.4, seg, SSArt.shade(col_wall, 0.9), Color(0, 0, 0, 0), false)
	shapes.append({"k": "cyl", "c": Vector3(c.x, (FY + h) / 2.0, c.z), "r": rad + 0.12, "h": h - FY + 1.0})


func _walkway(wk: Rect2) -> void:
	var inn := r.inner()
	var top := SSGen.WALK_Y
	op.set_tiles(0.3, 0.55)
	op.aabb(Vector3(wk.position.x, FY, wk.position.y), Vector3(wk.end.x, top, wk.end.y), col_wall, Color(0.95, 0.94, 0.90), true)
	shapes.append({"k": "box", "c": Vector3(wk.get_center().x, (FY - 0.5 + top) / 2.0, wk.get_center().y),
		"s": Vector3(wk.size.x, top - FY + 0.5, wk.size.y)})
	# Kante zum Wasser (Abschlussfliesen) und Leitern
	var edge := Vector2.ZERO
	var along_x := wk.size.x >= wk.size.y
	if along_x:
		edge = Vector2(0, 1) if absf(wk.position.y - inn.position.y) < 0.1 else Vector2(0, -1)
	else:
		edge = Vector2(1, 0) if absf(wk.position.x - inn.position.x) < 0.1 else Vector2(-1, 0)
	op.set_tiles(0.0)
	var coping := SSArt.shade(col_band, 1.15)
	if along_x:
		var z := wk.end.y if edge.y > 0.0 else wk.position.y
		op.aabb(Vector3(wk.position.x, top - 0.02, z - 0.18), Vector3(wk.end.x, top + 0.07, z + 0.18), coping)
	else:
		var x := wk.end.x if edge.x > 0.0 else wk.position.x
		op.aabb(Vector3(x - 0.18, top - 0.02, wk.position.y), Vector3(x + 0.18, top + 0.07, wk.end.y), coping)
	var length := maxf(wk.size.x, wk.size.y)
	if length > 9.0:
		var count := int(length / 18.0) + 1
		for i in count:
			if rng.randf() > 0.6:
				continue
			var f := (i + 0.5) / count
			var p := Vector2.ZERO
			if along_x:
				p = Vector2(lerpf(wk.position.x, wk.end.x, f), wk.end.y if edge.y > 0.0 else wk.position.y)
			else:
				p = Vector2(wk.end.x if edge.x > 0.0 else wk.position.x, lerpf(wk.position.y, wk.end.y, f))
			_ladder(p, edge, along_x)


func _ladder(p: Vector2, edge: Vector2, along_x: bool) -> void:
	var side := Vector2(1, 0) if along_x else Vector2(0, 1)
	op.set_tiles(0.0)
	for s in [-0.3, 0.3]:
		var q: Vector2 = p + side * s
		var base := Vector3(q.x, 0, q.y)
		var ed := Vector3(edge.x, 0, edge.y)
		op.cylinder(base + ed * 0.12 + Vector3.UP * (FY + 1.6) / 2.0 + Vector3.UP * 0.25, Vector3.UP, 0.035, 1.9, 6, SSArt.STEEL)
		op.cylinder(base - ed * 0.15 + Vector3.UP * (SSGen.WALK_Y + 0.55), ed, 0.035, 0.6, 6, SSArt.STEEL)
		op.cylinder(base - ed * 0.42 + Vector3.UP * (SSGen.WALK_Y + 0.3), Vector3.UP, 0.035, 0.5, 6, SSArt.STEEL)
	for k in 3:
		var y := -0.9 + k * 0.35
		var a := Vector3(p.x, y, p.y) + Vector3(edge.x, 0, edge.y) * 0.12
		op.box(a, Vector3(absf(side.x) * 0.6 + absf(side.y) * 0.12, 0.05, absf(side.y) * 0.6 + absf(side.x) * 0.12), SSArt.STEEL)


func _planter(pl: Rect2) -> void:
	var top := 0.75
	op.set_tiles(0.2, 0.7)
	op.aabb(Vector3(pl.position.x, FY, pl.position.y), Vector3(pl.end.x, top, pl.end.y), col_wall, SSArt.shade(col_band, 1.1), true)
	op.set_tiles(0.0)
	op.aabb(Vector3(pl.position.x + 0.3, top, pl.position.y + 0.3), Vector3(pl.end.x - 0.3, top + 0.05, pl.end.y - 0.3), SSArt.SOIL)
	shapes.append({"k": "box", "c": Vector3(pl.get_center().x, (FY - 0.5 + top) / 2.0, pl.get_center().y),
		"s": Vector3(pl.size.x, top - FY + 0.5, pl.size.y)})
	var c := Vector3(pl.get_center().x, top + 0.05, pl.get_center().y)
	if minf(pl.size.x, pl.size.y) > 5.5 and rng.randf() < 0.75:
		_tree(c, rng.randf_range(4.0, 6.5), 1.0)
	var n := rng.randi_range(4, 8)
	for i in n:
		var p := Vector3(rng.randf_range(pl.position.x + 0.9, pl.end.x - 0.9), top + 0.05,
			rng.randf_range(pl.position.y + 0.9, pl.end.y - 0.9))
		if rng.randf() < 0.55:
			_bush(p, rng.randf_range(0.5, 1.1))
		else:
			_fern(p, rng.randf_range(0.7, 1.3))
	for i in rng.randi_range(2, 5):
		var p := Vector3(rng.randf_range(pl.position.x + 0.6, pl.end.x - 0.6), top + 0.25,
			rng.randf_range(pl.position.y + 0.6, pl.end.y - 0.6))
		var fc := [Color(0.98, 0.86, 0.36), Color(0.96, 0.62, 0.72), Color(1.0, 1.0, 0.96)][rng.randi() % 3] as Color
		veg.blob(p, Vector3.ONE * 0.16, fc, null, 0.0, Color(0, 0, 0, 0), false)


func _tree(base: Vector3, height: float, girth: float) -> void:
	veg.set_tiles(0.0)
	var lean := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
	var top := base + Vector3.UP * height * 0.7 + lean
	var steps := 4
	for i in steps:
		var a := base.lerp(top, float(i) / steps)
		var b := base.lerp(top, float(i + 1) / steps)
		veg.cone(a, (b - a).normalized(), 0.22 * girth * (1.0 - 0.15 * i), 0.22 * girth * (1.0 - 0.15 * (i + 1)),
			a.distance_to(b), 6, SSArt.TRUNK, Color(0, 0, 0, 0), 0.0, false)
	var crowns := rng.randi_range(3, 4)
	for i in crowns:
		var off := Vector3(rng.randf_range(-1.4, 1.4), rng.randf_range(-0.5, 1.4), rng.randf_range(-1.4, 1.4)) * girth
		var s := rng.randf_range(1.3, 2.1) * girth
		veg.blob(top + off, Vector3(s, s * 0.8, s), SSArt.LEAF[rng.randi() % 4], rng, 0.2, SSArt.LEAF_DARK, i == 0)


func _bush(p: Vector3, s: float) -> void:
	veg.set_tiles(0.0)
	veg.blob(p + Vector3.UP * s * 0.5, Vector3(s, s * 0.75, s), SSArt.LEAF[rng.randi() % 4], rng, 0.25, SSArt.LEAF_DARK, false)


func _fern(p: Vector3, s: float) -> void:
	veg.set_tiles(0.0)
	var n := rng.randi_range(6, 9)
	var col: Color = SSArt.LEAF[rng.randi() % 4]
	for i in n:
		var a := TAU * i / n + rng.randf() * 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * 0.12 * s
		var tip := p + dir * s * 1.1 + Vector3.UP * s * 0.35
		var mid := p + dir * s * 0.55 + Vector3.UP * s * 0.55
		veg.tri2(p + Vector3.UP * 0.05, mid + side, mid - side, col)
		veg.tri2(mid + side, tip, mid - side, SSArt.shade(col, 0.9))


func _lamp(lp: Vector3) -> void:
	var inn := r.inner()
	var out := Vector3.ZERO
	if absf(lp.x - inn.position.x) < 0.3:
		out = Vector3.RIGHT
	elif absf(lp.x - inn.end.x) < 0.3:
		out = Vector3.LEFT
	elif absf(lp.z - inn.position.y) < 0.3:
		out = Vector3.BACK
	else:
		out = Vector3.FORWARD
	op.set_tiles(0.0)
	op.box(lp + out * 0.15, Vector3(0.12, 0.12, 0.12) + Vector3(absf(out.x), 0, absf(out.z)) * 0.18, SSArt.BRASS)
	op.blob(lp + out * 0.38, Vector3.ONE * 0.2, Color(1.0, 0.93, 0.74, 0.25))


func _vine(anchor: Vector3, length: float, seed_v: int) -> void:
	var vr := RandomNumberGenerator.new()
	vr.seed = seed_v
	var n := int(length / 0.26)
	var base_a := vr.randf() * TAU
	var drift := Vector3(vr.randf_range(-0.04, 0.04), 0, vr.randf_range(-0.04, 0.04))
	var tint := vr.randf_range(0.92, 1.12)
	for i in n:
		var t := float(i) / maxf(1.0, n - 1)
		var p := anchor + Vector3.DOWN * (i * 0.26) + drift * i
		veg.set_tiles(0.0, -t)
		for leaf in 2:
			var a := base_a + i * 2.4 + leaf * PI
			var dir := Vector3(cos(a), 0, sin(a))
			var size := lerpf(0.4, 0.25, t) * vr.randf_range(0.8, 1.25)
			var col := SSArt.shade(SSArt.LEAF[vr.randi() % 4], tint * vr.randf_range(0.95, 1.12))
			var tip := p + dir * size * 1.35 + Vector3.DOWN * size * 0.5
			var side := Vector3(-dir.z, 0, dir.x) * size * 0.42
			veg.tri2(p + side * 0.3, tip, p + dir * size * 0.6 - side + Vector3.DOWN * size * 0.15, col, SSArt.shade(col, 0.8))
	veg.set_tiles(0.0)
