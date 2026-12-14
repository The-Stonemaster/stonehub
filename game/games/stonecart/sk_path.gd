class_name SKPath
extends RefCounted
## Ein befahrbares Band entlang einer Mittellinie (Hauptstrecke oder Abkürzung).
##
## Mittellinie: zentripetaler Catmull-Rom-Spline durch Kontrollpunkte, gleichmäßig in Schritten von etwa 1 m
## abgetastet. Je Abtastpunkt: Lage P, Fahrtrichtung T, Rechts R, Oben U (mit Querneigung), halbe
## Asphaltbreite, befahrbare Ränder links/rechts (Asphalt + Seitenstreifen), Banden, Untergrund daneben.
## Querschnitt in Fahrbahnkoordinaten (s, d, h): s = Weg entlang der Mittellinie, d = quer (+ rechts),
## h = Höhe über der (geneigten) Fahrbahnebene.
##
## Kontrollpunkt: [x, y, z, halbe Breite, Querneigung in Grad (+ = rechts tiefer), Seitenstreifen links,
## Seitenstreifen rechts]. Zonen (von/bis in Kontrollpunkt-Index, auch gebrochen) setzen Banden und Untergrund.

enum Surf { ROAD, GRASS, SAND, DIRT, SNOW, STONE, METAL, GLOW, WATER, CURB, BOOST }

const DS := 1.0
const SHOULDER_SLOPE := 0.05   ## Seitenstreifen steigen nach außen leicht an

var id := 0
var name := ""
var closed := true
var n := 0
var length := 0.0
var step := DS
var P := PackedVector3Array()
var T := PackedVector3Array()
var R := PackedVector3Array()
var U := PackedVector3Array()
var hw := PackedFloat32Array()
var edge_l := PackedFloat32Array()
var edge_r := PackedFloat32Array()
var wall_l := PackedByteArray()
var wall_r := PackedByteArray()
var surf_l := PackedByteArray()
var surf_r := PackedByteArray()
var slope := PackedFloat32Array()      ## Anstieg der Seitenstreifen je Meter
var bank := PackedFloat32Array()       ## Querneigung in Bogenmaß
var kappa := PackedFloat32Array()      ## waagerechte Krümmung (+ = Rechtskurve)
var ctrl_s := PackedFloat32Array()     ## s je Kontrollpunkt
var u_of := PackedFloat32Array()       ## Kontrollpunkt-Parameter je Abtastpunkt
var tunnel := PackedByteArray()        ## 1 = im Tunnel (Decke, Licht)
var no_floor := PackedByteArray()      ## 1 = Lücke (kein Boden, z. B. Sprung über Wasser)
var features: Array[Dictionary] = []   ## Rampen, Turbofelder, Buckel (s0, s1, d0, d1, Art, Werte)
var feat_at := {}                      ## Abtastindex → Array der Merkmal-Indizes
## Abkürzungen: Weg auf dieser Bahn wird auf einen Abschnitt der Hauptstrecke abgebildet
var map_s0 := 0.0
var map_s1 := 0.0
var main_path := true


# --- Aufbau ----------------------------------------------------------------------------------------

static func cr_point(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t0 := 0.0
	var t1 := t0 + pow(maxf(p0.distance_to(p1), 1e-4), 0.5)
	var t2 := t1 + pow(maxf(p1.distance_to(p2), 1e-4), 0.5)
	var t3 := t2 + pow(maxf(p2.distance_to(p3), 1e-4), 0.5)
	var tt := t1 + (t2 - t1) * t
	var a1 := p0 * ((t1 - tt) / (t1 - t0)) + p1 * ((tt - t0) / (t1 - t0))
	var a2 := p1 * ((t2 - tt) / (t2 - t1)) + p2 * ((tt - t1) / (t2 - t1))
	var a3 := p2 * ((t3 - tt) / (t3 - t2)) + p3 * ((tt - t2) / (t3 - t2))
	var b1 := a1 * ((t2 - tt) / (t2 - t0)) + a2 * ((tt - t0) / (t2 - t0))
	var b2 := a2 * ((t3 - tt) / (t3 - t1)) + a3 * ((tt - t1) / (t3 - t1))
	return b1 * ((t2 - tt) / (t2 - t1)) + b2 * ((tt - t1) / (t2 - t1))


## Baut das Band. pts: Kontrollpunkte (siehe oben), mirror: an x gespiegelt (Spiegel-Klasse).
func build(pts: Array, is_closed: bool, zones: Array = [], defaults := {}, mirror := false) -> void:
	closed = is_closed
	var m := pts.size()
	var cp: Array[Vector3] = []
	for p: Array in pts:
		cp.append(Vector3(-float(p[0]) if mirror else float(p[0]), float(p[1]), float(p[2])))
	# dicht abtasten
	var dense := PackedVector3Array()
	var dense_u := PackedFloat32Array()
	var segs := m if closed else m - 1
	for i in segs:
		var p1 := cp[i]
		var p2 := cp[(i + 1) % m]
		var p0: Vector3
		var p3: Vector3
		if closed or i > 0:
			p0 = cp[(i - 1 + m) % m]
		else:
			p0 = p1 * 2.0 - p2
		if closed or i + 2 < m:
			p3 = cp[(i + 2) % m]
		else:
			p3 = p2 * 2.0 - p1
		var steps := maxi(8, int(p1.distance_to(p2) / 0.25))
		for k in steps:
			var t := float(k) / steps
			dense.append(SKPath.cr_point(p0, p1, p2, p3, t))
			dense_u.append(i + t)
	if closed:
		dense.append(dense[0])
		dense_u.append(float(m))
	else:
		dense.append(cp[m - 1])
		dense_u.append(float(m - 1))
	var cum := PackedFloat32Array()
	cum.resize(dense.size())
	cum[0] = 0.0
	for k in range(1, dense.size()):
		cum[k] = cum[k - 1] + dense[k - 1].distance_to(dense[k])
	var total := cum[cum.size() - 1]
	if closed:
		n = maxi(8, roundi(total / DS))
		step = total / n
	else:
		n = int(total / DS) + 1
		step = total / (n - 1)
	length = total
	P.resize(n)
	u_of.resize(n)
	var j := 0
	for k in n:
		var s := k * step
		while j < cum.size() - 2 and cum[j + 1] < s:
			j += 1
		var f := (s - cum[j]) / maxf(cum[j + 1] - cum[j], 1e-9)
		P[k] = dense[j].lerp(dense[j + 1], f)
		u_of[k] = lerpf(dense_u[j], dense_u[j + 1], f)
	# s je Kontrollpunkt
	ctrl_s.resize(m)
	for i in m:
		ctrl_s[i] = s_of_u(float(i))
	# Werte je Kontrollpunkt (weich zwischen den Punkten)
	hw.resize(n)
	bank.resize(n)
	edge_l.resize(n)
	edge_r.resize(n)
	slope.resize(n)
	var sh_def := float(defaults.get("shoulder", 5.0))
	for k in n:
		var u := u_of[k]
		hw[k] = _attr(pts, u, 3, 9.0)
		bank[k] = deg_to_rad(_attr(pts, u, 4, 0.0)) * (-1.0 if mirror else 1.0)
		var shl := _attr(pts, u, 5, sh_def)
		var shr := _attr(pts, u, 6, sh_def)
		if mirror:
			var tmp := shl
			shl = shr
			shr = tmp
		edge_l[k] = hw[k] + shl
		edge_r[k] = hw[k] + shr
		slope[k] = float(defaults.get("slope", SHOULDER_SLOPE))
	_frames()
	# Zonen
	wall_l.resize(n)
	wall_r.resize(n)
	surf_l.resize(n)
	surf_r.resize(n)
	tunnel.resize(n)
	no_floor.resize(n)
	var wd := int(defaults.get("wall", 1))
	var sd := int(defaults.get("surf", Surf.GRASS))
	for k in n:
		wall_l[k] = wd
		wall_r[k] = wd
		surf_l[k] = sd
		surf_r[k] = sd
		tunnel[k] = 0
		no_floor[k] = 0
	for z: Dictionary in zones:
		_apply_zone(z, mirror)
	_clamp_inner()


func _attr(pts: Array, u: float, idx: int, def: float) -> float:
	var m := pts.size()
	var i := int(floorf(u))
	var f := u - floorf(u)
	var a: Array = pts[i % m]
	var b: Array = pts[(i + 1) % m] if (closed or i + 1 < m) else pts[m - 1]
	var va := float(a[idx]) if a.size() > idx else def
	var vb := float(b[idx]) if b.size() > idx else def
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(va, vb, f)


func _frames() -> void:
	T.resize(n)
	R.resize(n)
	U.resize(n)
	kappa.resize(n)
	for k in n:
		var a := _idx(k - 1)
		var b := _idx(k + 1)
		var t := (P[b] - P[a]).normalized()
		if not closed and k == 0:
			t = (P[1] - P[0]).normalized()
		elif not closed and k == n - 1:
			t = (P[n - 1] - P[n - 2]).normalized()
		T[k] = t
	# Krümmung aus der Richtungsänderung über ±3 Schritte, geglättet
	var raw := PackedFloat32Array()
	raw.resize(n)
	for k in n:
		var a := _idx(k - 3)
		var b := _idx(k + 3)
		var h1 := atan2(T[a].x, -T[a].z)
		var h2 := atan2(T[b].x, -T[b].z)
		var span := 6.0 * step
		if not closed:
			span = float(b - a) * step
		raw[k] = wrapf(h2 - h1, -PI, PI) / maxf(span, 0.001)
	for k in n:
		var acc := 0.0
		for o in range(-2, 3):
			acc += raw[_idx(k + o)]
		kappa[k] = acc / 5.0
	for k in n:
		var t := T[k]
		var r0 := t.cross(Vector3.UP).normalized()
		var u0 := r0.cross(t).normalized()
		var b := bank[k]
		R[k] = (r0 * cos(b) - u0 * sin(b)).normalized()
		U[k] = (u0 * cos(b) + r0 * sin(b)).normalized()


func _idx(k: int) -> int:
	if closed:
		return posmod(k, n)
	return clampi(k, 0, n - 1)


func _apply_zone(z: Dictionary, mirror: bool) -> void:
	var s0 := s_of_u(float(z["from"]))
	var s1 := s_of_u(float(z["to"]))
	var side_swap := mirror
	for k in _range(s0, s1):
		for key: String in z:
			var v = z[key]
			match key:
				"wall_l":
					if side_swap:
						wall_r[k] = int(v)
					else:
						wall_l[k] = int(v)
				"wall_r":
					if side_swap:
						wall_l[k] = int(v)
					else:
						wall_r[k] = int(v)
				"wall":
					wall_l[k] = int(v)
					wall_r[k] = int(v)
				"surf_l":
					if side_swap:
						surf_r[k] = int(v)
					else:
						surf_l[k] = int(v)
				"surf_r":
					if side_swap:
						surf_l[k] = int(v)
					else:
						surf_r[k] = int(v)
				"surf":
					surf_l[k] = int(v)
					surf_r[k] = int(v)
				"tunnel":
					tunnel[k] = int(v)
				"gap":
					no_floor[k] = int(v)
				"slope":
					slope[k] = float(v)
	# Seitenstreifen-Breite: an den Enden des Abschnitts über 8 m weich überblenden
	for key: String in ["sh", "sh_l", "sh_r"]:
		if not z.has(key):
			continue
		var w := float(z[key])
		var span := s_delta(s0, s1)
		if span < 0.0:
			span += length
		for k in _range(s0 - 8.0, s1 + 8.0):
			var sk := k * step
			var into := s_delta(s0, sk)
			var f := 1.0
			if into < 0.0:
				f = clampf(1.0 + into / 8.0, 0.0, 1.0)
			elif into > span:
				f = clampf(1.0 - (into - span) / 8.0, 0.0, 1.0)
			f = f * f * (3.0 - 2.0 * f)
			var left := key != "sh_r"
			var right := key != "sh_l"
			if side_swap:
				var t := left
				left = right
				right = t
			if left:
				edge_l[k] = lerpf(edge_l[k], hw[k] + w, f)
			if right:
				edge_r[k] = lerpf(edge_r[k], hw[k] + w, f)


## Abtastindizes von s0 bis s1 (bei geschlossenen Bändern auch über den Anfang hinweg).
func _range(s0: float, s1: float) -> Array[int]:
	var out: Array[int] = []
	var k0 := int(floorf(s0 / step))
	var k1 := int(floorf(s1 / step))
	if closed and k1 < k0:
		k1 += n
	for k in range(k0, k1 + 1):
		out.append(_idx(k))
	return out


## Innen in engen Kurven darf der befahrbare Rand nicht über den Kurvenmittelpunkt hinausreichen.
func _clamp_inner() -> void:
	for k in n:
		var kap := kappa[k]
		if absf(kap) < 1e-4:
			continue
		var lim := 0.85 / absf(kap)
		if kap > 0.0:
			edge_r[k] = minf(edge_r[k], maxf(lim, hw[k] + 0.5))
		else:
			edge_l[k] = minf(edge_l[k], maxf(lim, hw[k] + 0.5))


## Weg s für einen Kontrollpunkt-Parameter u (auch gebrochen).
func s_of_u(u: float) -> float:
	# u_of ist monoton steigend
	var lo := 0
	var hi := n - 1
	if u <= u_of[0]:
		return 0.0
	if u >= u_of[n - 1]:
		if closed:
			var f := (u - u_of[n - 1]) / maxf(float(ctrl_count()) - u_of[n - 1], 1e-6)
			return lerpf((n - 1) * step, length, clampf(f, 0.0, 1.0))
		return (n - 1) * step
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if u_of[mid] <= u:
			lo = mid
		else:
			hi = mid
	var f2 := (u - u_of[lo]) / maxf(u_of[hi] - u_of[lo], 1e-9)
	return (lo + f2) * step


func ctrl_count() -> int:
	return ctrl_s.size()


# --- Abfragen ------------------------------------------------------------------------------------

## Weg auf [0, Länge) gebracht (geschlossen) bzw. begrenzt (offen).
func wrap_s(s: float) -> float:
	if closed:
		return fposmod(s, length)
	return clampf(s, 0.0, length)


## Abtastindex und Anteil bis zum nächsten für den Weg s.
func _at(s: float) -> Vector2:
	s = wrap_s(s)
	var fk := s / step
	var k := int(floorf(fk))
	if not closed and k >= n - 1:
		return Vector2(n - 2, 1.0)
	return Vector2(k, fk - k)


func pos_at(s: float) -> Vector3:
	var a := _at(s)
	var k := int(a.x)
	return P[k].lerp(P[_idx(k + 1)], a.y)


func tan_at(s: float) -> Vector3:
	var a := _at(s)
	var k := int(a.x)
	return T[k].lerp(T[_idx(k + 1)], a.y).normalized()


func right_at(s: float) -> Vector3:
	var a := _at(s)
	var k := int(a.x)
	return R[k].lerp(R[_idx(k + 1)], a.y).normalized()


func up_at(s: float) -> Vector3:
	var a := _at(s)
	var k := int(a.x)
	return U[k].lerp(U[_idx(k + 1)], a.y).normalized()


func hw_at(s: float) -> float:
	var a := _at(s)
	var k := int(a.x)
	return lerpf(hw[k], hw[_idx(k + 1)], a.y)


func edge_at(s: float, side: int) -> float:
	var a := _at(s)
	var k := int(a.x)
	if side < 0:
		return lerpf(edge_l[k], edge_l[_idx(k + 1)], a.y)
	return lerpf(edge_r[k], edge_r[_idx(k + 1)], a.y)


func kappa_at(s: float) -> float:
	var a := _at(s)
	var k := int(a.x)
	return lerpf(kappa[k], kappa[_idx(k + 1)], a.y)


## Weltpunkt für Fahrbahnkoordinaten (Oberfläche, ohne Merkmale wie Rampen).
func point(s: float, d: float, h := 0.0) -> Vector3:
	var a := _at(s)
	var k := int(a.x)
	var k2 := _idx(k + 1)
	var p := P[k].lerp(P[k2], a.y)
	var r := R[k].lerp(R[k2], a.y).normalized()
	var u := U[k].lerp(U[k2], a.y).normalized()
	return p + r * d + u * (h + shoulder_z(s, d))


## Höhe des Seitenstreifens über der Fahrbahnebene bei Querlage d.
func shoulder_z(s: float, d: float) -> float:
	var w := hw_at(s)
	var ad := absf(d)
	if ad <= w:
		return 0.0
	var k := int(_at(s).x)
	return (ad - w) * slope[k]


## Sucht ab Abtastindex hint den Querschnitt, in dessen Ebene p liegt. Ergebnis: Vector3(s, d, h)
## (h über der Fahrbahnebene ohne Seitenstreifen). k_out[0] = gefundener Index.
func project(p: Vector3, hint: int, k_out: Array = []) -> Vector3:
	var k := _idx(hint)
	var best_k := k
	var best := INF
	var prev2 := -1
	var prev1 := -1
	for it in 96:
		var along := (p - P[k]).dot(T[k])
		var sc := absf(along)
		if sc < best:
			best = sc
			best_k = k
		var nk := k
		if along > step * 0.5:
			if not closed and k >= n - 1:
				break
			nk = _idx(k + 1)
		elif along < -step * 0.5:
			if not closed and k <= 0:
				break
			nk = _idx(k - 1)
		else:
			break
		if nk == prev1 or nk == prev2:
			break   # pendelt (Innenseite enger Kurven): besten Querschnitt nehmen
		prev2 = prev1
		prev1 = k
		k = nk
	k = best_k
	var k2 := _idx(k + 1)
	var along0 := (p - P[k]).dot(T[k])
	var f := clampf(along0 / step, -0.5, 1.0)
	var s := k * step + f * step
	if not closed:
		s = clampf(s, 0.0, length)
	var pp := P[k].lerp(P[k2], maxf(f, 0.0)) if f >= 0.0 else P[k].lerp(P[_idx(k - 1)], -f)
	var r := R[k].lerp(R[k2], clampf(f, 0.0, 1.0)).normalized()
	var u := U[k].lerp(U[k2], clampf(f, 0.0, 1.0)).normalized()
	var rel := p - pp
	if k_out.size() > 0:
		k_out[0] = k
	return Vector3(wrap_s(s), rel.dot(r), rel.dot(u))


## Merkmale (Rampen, Turbofelder …) registrieren; f: {"kind", "s0", "s1", "d0", "d1", …}.
func add_feature(f: Dictionary) -> void:
	var fi := features.size()
	features.append(f)
	for k in _range(float(f["s0"]), float(f["s1"])):
		if not feat_at.has(k):
			feat_at[k] = []
		(feat_at[k] as Array).append(fi)


## Merkmale am Weg s (Indizes in features).
func features_at(s: float) -> Array:
	var k := int(_at(s).x)
	return feat_at.get(k, [])


## Liegt s im Abschnitt [s0, s1] (bei geschlossenen Bändern auch über den Anfang)?
func s_in(s: float, s0: float, s1: float) -> bool:
	if not closed or s1 >= s0:
		return s >= s0 and s <= s1
	return s >= s0 or s <= s1


## Abstand entlang des Bands von a nach b (geschlossen: kürzester Weg mit Vorzeichen).
func s_delta(a: float, b: float) -> float:
	var d := b - a
	if closed:
		d = wrapf(d, -length / 2.0, length / 2.0)
	return d
