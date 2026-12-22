class_name SLBuild
extends RefCounted
## Gemeinsame Bauhilfen für Strecken und Insel: Leitplanken, Bewuchs, Laternen, Gebäude, Container.
## Trägt immer beides ein: Hindernis (SLWorld.walls) und Darstellung (props, solids).

var w: SLWorld
var rng := RandomNumberGenerator.new()


func _init(world: SLWorld, seed_n: int) -> void:
	w = world
	rng.seed = seed_n


func h(x: float, z: float) -> float:
	return w.terrain_h(x, z)


## Wand entlang eines Wegs. side: −1 links, +1 rechts; u0–u1 Anteil der Länge; off = Abstand vom Fahrbahnrand.
func rail(p: SLPath, side: float, u0: float, u1: float, off := 0.9, art := "planke", hgt := 0.85) -> void:
	var pts := PackedVector3Array()
	var i0 := int(u0 * p.size())
	var i1 := int(u1 * p.size())
	if not p.closed:
		i1 = mini(i1, p.size() - 1)
	var step := 2
	var i := i0
	while i <= i1:
		var k := p._i(i)
		# in engen Innenkurven nicht über den Mittelpunkt hinaus
		var lim := 1e9
		if p.C[k] * side > 0.001:
			lim = 0.9 / absf(p.C[k])
		var o := p.P[k] + p.R[k] * side * minf(p.hw + off, lim)
		o.y = h(o.x, o.z)
		if pts.is_empty() or pts[pts.size() - 1].distance_to(o) > 1.5:
			pts.append(o)
		i += step
	wall(pts, art, hgt)


func wall(pts: PackedVector3Array, art := "planke", hgt := 0.85) -> void:
	for k in pts.size() - 1:
		w.add_rail(pts[k], pts[k + 1], hgt, art)
	w.solids.append({"kind": "wall", "pts": pts, "art": art, "h": hgt})


func rect_wall(c: Vector3, half: Vector2, yaw: float, art := "zaun", hgt := 1.6) -> void:
	var b := Basis(Vector3.UP, yaw)
	var pts := PackedVector3Array()
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		pts.append(c + b * Vector3(q.x * half.x, 0, q.y * half.y))
	wall(pts, art, hgt)


## Deko; r > 0 macht sie zum Hindernis.
func prop(kind: String, x: float, z: float, yaw := 0.0, s := 1.0, r := 0.0, y := NAN) -> void:
	var p := Vector3(x, h(x, z) if is_nan(y) else y, z)
	w.props.append({"kind": kind, "p": p, "yaw": yaw, "s": s})
	if r > 0.0:
		w.add_post(p, r, 3.0, "baum" if kind.begins_with("baum") else kind)


## Gebäude oder Container: Quader mit Hindernis. c = Bodenmitte.
func block(kind: String, c: Vector3, half: Vector3, yaw := 0.0, col := Color.WHITE, extra := {}) -> void:
	var s := {"kind": kind, "c": c, "half": half, "yaw": yaw, "col": col, "seed": rng.randi() % 10000}
	s.merge(extra)
	w.solids.append(s)
	w.add_box(c + Vector3(0, half.y, 0), half, yaw, kind)


const CONTAINER_COLS: Array[Color] = [Color8(196, 62, 48), Color8(40, 98, 160), Color8(224, 150, 46), Color8(54, 128, 92),
	Color8(150, 154, 160), Color8(120, 60, 110), Color8(232, 226, 210)]


func container(x: float, z: float, yaw: float, stack := 1, y := NAN) -> void:
	var g := h(x, z) if is_nan(y) else y
	var cols := []
	for k in stack:
		cols.append(CONTAINER_COLS[rng.randi() % CONTAINER_COLS.size()])
	block("container", Vector3(x, g, z), Vector3(6.1, 1.3 * stack, 1.25), yaw, cols[0], {"cols": cols})


## Bewuchs streuen: Bäume, Büsche, Felsen; hält Abstand zu Belägen und zum Wasser.
func scatter(count: int, kinds: Array, dist: float, solid := true, area := Rect2(), density := Callable()) -> void:
	var o := w.size / 2.0 - 6.0
	var r := area if area.size.x > 0.0 else Rect2(-o, -o, o * 2.0, o * 2.0)
	for k in count:
		var x := rng.randf_range(r.position.x, r.end.x)
		var z := rng.randf_range(r.position.y, r.end.y)
		if w.paved_dist(x, z) < dist:
			continue
		if density.is_valid() and rng.randf() > float(density.call(x, z)):
			continue
		var g := w._terrain(x, z)
		if g.x < w.sea + 1.2 or g.z < 0.72:
			continue
		var kind: String = kinds[rng.randi() % kinds.size()]
		var s := rng.randf_range(0.75, 1.35)
		var rad := 0.0
		if solid and w.paved_dist(x, z) < 45.0:
			rad = 0.35 if kind.begins_with("baum") else (0.8 * s if kind == "fels" else 0.0)
		prop(kind, x, z, rng.randf() * TAU, s, rad, g.x - 0.05)


## Laternen entlang eines Wegs.
func lamps(p: SLPath, every := 34.0, side := 1.0, off := 1.8, u0 := 0.0, u1 := 1.0) -> void:
	var s := u0 * p.length + every * 0.5
	while s < u1 * p.length:
		var i := p._i(int(s / SLPath.STEP))
		var sd := side
		if absf(p.C[i]) > 0.02:
			sd = -signf(p.C[i])
		var q := p.P[i] + p.R[i] * sd * (p.hw + off)
		if w.paved_dist(q.x, q.z) > 0.6:
			var toward := -p.R[i] * sd
			prop("laterne", q.x, q.z, atan2(-toward.z, toward.x), 1.0, 0.15)
		s += every


## Pfeiltafeln an der Außenseite enger Kurven.
func arrows(p: SLPath, limit := 0.03, off := 2.0) -> void:
	var i := 0
	while i < p.size():
		if absf(p.C[i]) > limit:
			var sd := -signf(p.C[i])
			var q := p.P[i] + p.R[i] * sd * (p.hw + off)
			var t := p.R[i] * -sd
			prop("pfeil_r" if p.C[i] > 0.0 else "pfeil_l", q.x, q.z, atan2(-t.z, t.x), 1.0, 0.0)
			i += 4
		else:
			i += 1


## Startbogen quer über den Weg bei Index i.
func gate(p: SLPath, i: int, text: String) -> void:
	var c := p.P[i]
	w.solids.append({"kind": "bogen", "c": c, "yaw": p.yaw(i), "hw": p.hw + 1.4, "text": text})
	for sd: float in [-1.0, 1.0]:
		var q := c + p.R[i] * sd * (p.hw + 1.4)
		w.add_post(q, 0.3, 5.0, "pfosten")
