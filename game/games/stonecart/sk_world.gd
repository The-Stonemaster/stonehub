class_name SKWorld
extends RefCounted
## Befahrbare Welt einer Strecke: Hauptstrecke und Abkürzungen als Bänder (SKPath), feste Hindernisse
## (Kreise mit Höhe), Abfragen für Boden, Banden und Fortschritt. Keine Physik-Engine: Alles wird aus den
## Bändern berechnet, die auch die sichtbare Fahrbahn erzeugen – was man sieht, ist was man fährt.
##
## Befahrbar ist die Vereinigung aller Bänder (Asphalt + Seitenstreifen). Am Rand eines Bands gibt es eine
## Bande (1), eine Öffnung zu einem anderen Band (2) oder nichts (0 = Absturz).

const CELL := 8.0

## Ergebnis einer Bodenabfrage (wird wiederverwendet, um Speicher zu sparen).
class Hit extends RefCounted:
	var ok := false          ## Boden gefunden (innerhalb eines Bands, keine Lücke)
	var path := 0
	var k := 0
	var s := 0.0
	var d := 0.0
	var h := 0.0             ## Höhe über der Oberfläche (entlang der Normalen)
	var pos := Vector3.ZERO  ## Punkt auf der Oberfläche
	var n := Vector3.UP
	var t := Vector3.FORWARD ## Fahrtrichtung der Strecke an dieser Stelle
	var r := Vector3.RIGHT
	var surf := 0
	var road := true
	var boost := false
	var ramp := false
	var side := 0            ## außerhalb: −1 links, +1 rechts
	var edge := 0.0          ## Rand auf dieser Seite
	var wall := 1            ## Art des Rands auf dieser Seite
	var tunnel := false

	func copy_from(o: Hit) -> void:
		ok = o.ok
		path = o.path
		k = o.k
		s = o.s
		d = o.d
		h = o.h
		pos = o.pos
		n = o.n
		t = o.t
		r = o.r
		surf = o.surf
		road = o.road
		boost = o.boost
		ramp = o.ramp
		side = o.side
		edge = o.edge
		wall = o.wall
		tunnel = o.tunnel


var paths: Array[SKPath] = []
var grid := {}           ## Vector2i → PackedInt32Array (Bandnummer << 20 | Index)
var obstacles: Array[Vector4] = []   ## (x, z, Radius, Höhe oben) – Unterkante egal
var obstacle_base: PackedFloat32Array = PackedFloat32Array()
var ob_grid := {}        ## Vector2i → PackedInt32Array (Hindernis-Indizes)
var gravity := 24.0      ## arcade-typisch kräftig
var low_gravity_zones: Array[Vector3] = []   ## (Band, s0, s1) mit halber Schwerkraft
var fall_y := -40.0      ## unterhalb gilt ein Fahrzeug als abgestürzt
var _tmp := Hit.new()
var _best := Hit.new()


func main() -> SKPath:
	return paths[0]


func add_path(p: SKPath) -> void:
	p.id = paths.size()
	paths.append(p)


## Raster aller Querschnitte (für die Suche ohne Vorwissen).
func build_grid() -> void:
	grid.clear()
	var lo := INF
	for p in paths:
		for k in p.n:
			lo = minf(lo, p.P[k].y)
			var a := -p.edge_l[k] - 4.0
			var b := p.edge_r[k] + 4.0
			var steps := int((b - a) / 3.0) + 1
			var last := Vector2i(1 << 30, 0)
			for j in steps + 1:
				var d := lerpf(a, b, float(j) / steps)
				var w := p.P[k] + p.R[k] * d
				var c := Vector2i(floori(w.x / CELL), floori(w.z / CELL))
				if c == last:
					continue
				last = c
				var code := (p.id << 20) | k
				if not grid.has(c):
					grid[c] = PackedInt32Array()
				var arr: PackedInt32Array = grid[c]
				if arr.is_empty() or arr[arr.size() - 1] != code:
					arr.append(code)
					grid[c] = arr
	fall_y = lo - 30.0


func add_obstacle(x: float, z: float, r: float, y0: float, y1: float) -> void:
	var i := obstacles.size()
	obstacles.append(Vector4(x, z, r, y1))
	obstacle_base.append(y0)
	var c0 := Vector2i(floori((x - r) / CELL), floori((z - r) / CELL))
	var c1 := Vector2i(floori((x + r) / CELL), floori((z + r) / CELL))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			var c := Vector2i(cx, cz)
			if not ob_grid.has(c):
				ob_grid[c] = PackedInt32Array()
			var arr: PackedInt32Array = ob_grid[c]
			arr.append(i)
			ob_grid[c] = arr


## Hindernisse in der Nähe von p (Indizes).
func obstacles_near(p: Vector3) -> PackedInt32Array:
	return ob_grid.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), PackedInt32Array())


# --- Boden ---------------------------------------------------------------------------------------

## Oberfläche eines Bands bei (s, d): Höhe z über der Fahrbahnebene, Steigungen, Untergrund.
## Rückgabe: Vector4(z, dz/ds, dz/dd, Untergrund); Untergrund −1 = kein Boden.
func surface(p: SKPath, s: float, d: float) -> Vector4:
	var k := int(p._at(s).x)
	if p.no_floor[k] != 0:
		# Lücke: Boden nur dort, wo ein Merkmal „bridge“ liegt
		var bridged := false
		for fi: int in p.features_at(s):
			var f: Dictionary = p.features[fi]
			if f["kind"] == "bridge" and d >= float(f["d0"]) and d <= float(f["d1"]):
				bridged = true
		if not bridged:
			return Vector4(0, 0, 0, -1)
	var w := p.hw_at(s)
	var ad := absf(d)
	var z := 0.0
	var dzd := 0.0
	var st := SKPath.Surf.ROAD
	if ad > w:
		var sl := p.slope[k]
		z = (ad - w) * sl
		dzd = sl * signf(d)
		st = p.surf_l[k] if d < 0.0 else p.surf_r[k]
	var dzs := 0.0
	for fi: int in p.features_at(s):
		var f: Dictionary = p.features[fi]
		var d0 := float(f["d0"])
		var d1 := float(f["d1"])
		if d < d0 or d > d1:
			continue
		var s0 := float(f["s0"])
		var s1 := float(f["s1"])
		var span := p.s_delta(s0, s1)
		var x := p.s_delta(s0, s) / maxf(span, 0.01)
		if x < 0.0 or x > 1.0:
			continue
		match str(f["kind"]):
			"ramp":
				var hh := float(f["h"])
				var e := pow(x, 1.6)
				z += hh * e
				dzs += hh * 1.6 * pow(maxf(x, 0.0001), 0.6) / maxf(span, 0.01)
			"bump":
				var hb := float(f["h"])
				z += hb * sin(x * PI)
				dzs += hb * PI * cos(x * PI) / maxf(span, 0.01)
			"boost":
				st = SKPath.Surf.BOOST
			"surf":
				st = int(f["surf"])
	return Vector4(z, dzs, dzd, st)


## Wertet ein Band an der Stelle p aus (Abtastindex hint als Startwert). Schreibt in out.
## Rückgabe: true, wenn p innerhalb der befahrbaren Fläche liegt (Boden kann trotzdem fehlen: Lücke).
func eval_path(p: SKPath, pos: Vector3, hint: int, out: Hit) -> bool:
	var ko := [hint]
	var c := p.project(pos, hint, ko)
	var s := c.x
	var d := c.y
	out.path = p.id
	out.k = ko[0]
	out.s = s
	out.d = d
	var a := p._at(s)
	var k := int(a.x)
	var k2 := p._idx(k + 1)
	var t := p.T[k].lerp(p.T[k2], a.y).normalized()
	var r := p.R[k].lerp(p.R[k2], a.y).normalized()
	var u := p.U[k].lerp(p.U[k2], a.y).normalized()
	out.t = t
	out.r = r
	out.tunnel = p.tunnel[k] != 0
	var el := lerpf(p.edge_l[k], p.edge_l[k2], a.y)
	var er := lerpf(p.edge_r[k], p.edge_r[k2], a.y)
	var inside := d >= -el and d <= er
	if d < 0.0:
		out.side = -1
		out.edge = el
		out.wall = p.wall_l[k]
	else:
		out.side = 1
		out.edge = er
		out.wall = p.wall_r[k]
	var sf := surface(p, s, clampf(d, -el, er))
	var base := p.P[k].lerp(p.P[k2], a.y)
	var dd := clampf(d, -el, er)
	out.pos = base + r * dd + u * sf.x
	var nn := (u - t * sf.y - r * sf.z).normalized()
	out.n = nn
	out.h = (pos - out.pos).dot(nn)
	out.surf = int(sf.w)
	out.road = sf.w == SKPath.Surf.ROAD or sf.w == SKPath.Surf.BOOST or sf.w == SKPath.Surf.CURB \
		or sf.w == SKPath.Surf.GLOW or sf.w == SKPath.Surf.METAL
	out.boost = sf.w == SKPath.Surf.BOOST
	out.ok = inside and sf.w >= 0.0
	out.ramp = false
	if out.ok:
		for fi: int in p.features_at(s):
			if p.features[fi]["kind"] == "ramp":
				out.ramp = true
	return inside


## Boden unter pos. hint: (Band, Index) vom letzten Takt oder (−1, 0) für eine Suche im Raster.
## Wählt bei mehreren Ebenen (Brücken) die Oberfläche, die knapp unter bzw. an pos liegt.
func query(pos: Vector3, hint_path: int, hint_k: int, out: Hit, max_below := 2.5) -> bool:
	# schneller Weg: weiter auf dem bisherigen Band
	if hint_path >= 0 and hint_path < paths.size():
		var inside := eval_path(paths[hint_path], pos, hint_k, out)
		if inside and out.ok and out.h > -max_below and out.h < 6.0:
			return true
	return search(pos, out, max_below)


## Suche ohne Vorwissen über das Raster.
func search(pos: Vector3, out: Hit, max_below := 2.5) -> bool:
	var cell := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	var arr: PackedInt32Array = grid.get(cell, PackedInt32Array())
	var found := false
	var best_score := INF
	var have_any := false
	# Kandidaten je Band in Gruppen aufeinanderfolgender Indizes zerlegen (Brücken = andere Gruppe)
	var groups := {}
	for code in arr:
		var pid := code >> 20
		var k := code & 0xFFFFF
		if not groups.has(pid):
			groups[pid] = []
		(groups[pid] as Array).append(k)
	for pid: int in groups:
		var ks: Array = groups[pid]
		ks.sort()
		var p := paths[pid]
		var start := 0
		for j in range(1, ks.size() + 1):
			var split := j == ks.size() or int(ks[j]) - int(ks[j - 1]) > 25
			if not split:
				continue
			var hint := int(ks[(start + j - 1) / 2])
			start = j
			var inside := eval_path(p, pos, hint, _tmp)
			var score: float
			if inside and _tmp.ok and _tmp.h > -max_below:
				score = absf(_tmp.h) if _tmp.h >= -0.6 else 10.0 + absf(_tmp.h)
			elif inside:
				score = 1000.0 + absf(_tmp.h)
			else:
				score = 100000.0 + absf(absf(_tmp.d) - _tmp.edge) * 10.0 + absf(_tmp.h)
			if score < best_score:
				best_score = score
				_best.copy_from(_tmp)
				have_any = true
				found = inside and _tmp.ok and _tmp.h > -max_below
	if have_any:
		out.copy_from(_best)
	else:
		out.ok = false
		out.h = 1000.0
	return found


## Ist pos innerhalb irgendeines Bands (ohne Höhenprüfung, nur in der Nähe der Höhe)?
func inside_any(pos: Vector3, except_path := -1) -> bool:
	var cell := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	var arr: PackedInt32Array = grid.get(cell, PackedInt32Array())
	var tried := {}
	for code in arr:
		var pid := code >> 20
		if pid == except_path:
			continue
		var k := code & 0xFFFFF
		var key := pid * 100000 + k / 25
		if tried.has(key):
			continue
		tried[key] = true
		if eval_path(paths[pid], pos, k, _tmp) and absf(_tmp.h) < 4.0:
			return true
	return false


## Fortschritt auf der Hauptstrecke für eine Stelle auf Band path mit Weg s.
func main_s(path: int, s: float) -> float:
	if path == 0:
		return s
	var p := paths[path]
	var m := paths[0]
	var span := m.s_delta(p.map_s0, p.map_s1)
	if span < 0.0:
		span += m.length
	return m.wrap_s(p.map_s0 + span * (s / maxf(p.length, 0.01)))


func is_low_gravity(path: int, s: float) -> bool:
	for z in low_gravity_zones:
		if int(z.x) == path and paths[path].s_in(s, z.y, z.z):
			return true
	return false
