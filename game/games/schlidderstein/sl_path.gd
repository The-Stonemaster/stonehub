class_name SLPath
extends RefCounted
## Straßenverlauf: Eckpunkte mit Kurvenradius werden zu Geraden und Kreisbögen, dann gleichmäßig abgetastet.
## So haben Kurven genau den Radius, der im Plan steht. Läuft ohne Szenenknoten.

const STEP := 2.0

var P := PackedVector3Array()    ## Mittellinie (y = Fahrbahnhöhe)
var R := PackedVector3Array()    ## Querrichtung nach rechts (waagrecht)
var C := PackedFloat32Array()    ## Krümmung (1/m, rechts positiv)
var length := 0.0
var closed := false
var hw := 4.5                    ## halbe Fahrbahnbreite
var surf := 0
var name_text := ""
var marks := "strasse"           ## Markierung: „strasse“, „strecke“, „keine“


## corners: Vector3(x, z, Radius). Bei offenen Wegen bleiben Anfang und Ende stehen.
func build(corners: PackedVector3Array, p_closed: bool, p_hw := 4.5, p_surf := 0) -> SLPath:
	closed = p_closed
	hw = p_hw
	surf = p_surf
	var raw := PackedVector2Array()
	var n := corners.size()
	for i in n:
		var c := Vector2(corners[i].x, corners[i].y)
		if not closed and (i == 0 or i == n - 1):
			raw.append(c)
			continue
		var a := corners[(i - 1 + n) % n]
		var b := corners[(i + 1) % n]
		var da := Vector2(a.x, a.y) - c
		var db := Vector2(b.x, b.y) - c
		var la := da.length()
		var lb := db.length()
		da /= la
		db /= lb
		var half := acos(clampf(da.dot(db), -1.0, 1.0)) / 2.0
		if half > PI / 2.0 - 0.02:
			raw.append(c)
			continue
		var cut := corners[i].z / tan(half)
		cut = minf(cut, minf(la, lb) * 0.499)
		var r := cut * tan(half)
		var m := c + (da + db).normalized() * (r / sin(half))
		var p0 := c + da * cut - m
		var ang := p0.angle_to(c + db * cut - m)
		var steps := maxi(3, int(absf(ang) * r / 1.5))
		for k in steps + 1:
			raw.append(m + p0.rotated(ang * k / steps))
	if closed:
		raw.append(raw[0])
	_sample(raw)
	return self


func _sample(raw: PackedVector2Array) -> void:
	var total := 0.0
	for i in raw.size() - 1:
		total += raw[i].distance_to(raw[i + 1])
	var cnt := maxi(2, roundi(total / STEP))
	var st := total / cnt
	length = total
	var pts := PackedVector2Array()
	var seg := 0
	var acc := 0.0
	for k in (cnt if closed else cnt + 1):
		var s := k * st
		while seg < raw.size() - 2 and acc + raw[seg].distance_to(raw[seg + 1]) < s:
			acc += raw[seg].distance_to(raw[seg + 1])
			seg += 1
		var l := raw[seg].distance_to(raw[seg + 1])
		pts.append(raw[seg].lerp(raw[seg + 1], clampf((s - acc) / maxf(l, 0.001), 0.0, 1.0)))
	# Übergänge Gerade–Bogen etwas glätten (wie kurze Klothoiden)
	for pass_n in 3:
		var q := pts.duplicate()
		for i in pts.size():
			if not closed and (i == 0 or i == pts.size() - 1):
				continue
			q[i] = pts[i] * 0.5 + (pts[wrapi(i - 1, 0, pts.size())] + pts[wrapi(i + 1, 0, pts.size())]) * 0.25
		pts = q
	P.resize(pts.size())
	for i in pts.size():
		P[i] = Vector3(pts[i].x, 0, pts[i].y)
	_frames()


func _frames() -> void:
	var n := P.size()
	R.resize(n)
	C.resize(n)
	for i in n:
		var a := P[_i(i - 1)]
		var b := P[_i(i + 1)]
		var t := b - a
		t.y = 0
		t = t.normalized()
		R[i] = Vector3(-t.z, 0, t.x)
	for i in n:
		var t0 := P[i] - P[_i(i - 1)]
		var t1 := P[_i(i + 1)] - P[i]
		var a0 := atan2(t0.x, -t0.z)
		var a1 := atan2(t1.x, -t1.z)
		C[i] = wrapf(a1 - a0, -PI, PI) / STEP if t0.length() > 0.1 and t1.length() > 0.1 else 0.0


func _i(i: int) -> int:
	return wrapi(i, 0, P.size()) if closed else clampi(i, 0, P.size() - 1)


func size() -> int:
	return P.size()


func at(s: float) -> Vector3:
	var f := s / (length / (P.size() if closed else P.size() - 1))
	var i := int(floorf(f))
	return P[_i(i)].lerp(P[_i(i + 1)], f - floorf(f))


func dir(i: int) -> Vector3:
	var r := R[_i(i)]
	return Vector3(r.z, 0, -r.x)


func yaw(i: int) -> float:
	var t := dir(i)
	return atan2(-t.x, -t.z)


## Nächster Abtastpunkt; hint ≥ 0 sucht nur in der Nähe.
func nearest(p: Vector3, hint := -1, reach := 12) -> int:
	var best := 0
	var bd := INF
	if hint >= 0:
		for k in range(-reach, reach + 1):
			var i := _i(hint + k)
			var dd := Vector2(P[i].x - p.x, P[i].z - p.z).length_squared()
			if dd < bd:
				bd = dd
				best = i
		return best
	for i in P.size():
		var dd := Vector2(P[i].x - p.x, P[i].z - p.z).length_squared()
		if dd < bd:
			bd = dd
			best = i
	return best


## Höhen aus einer Funktion (x, z) → y nehmen, glätten und die Steigung begrenzen. h0/h1 halten die Enden fest.
func heights(fn: Callable, smooth := 14, h0 := NAN, h1 := NAN) -> void:
	var n := P.size()
	var h := PackedFloat32Array()
	h.resize(n)
	for i in n:
		h[i] = fn.call(P[i].x, P[i].z)
	if not is_nan(h0):
		h[0] = h0
	if not is_nan(h1):
		h[n - 1] = h1
	for k in smooth * 6:
		var q := h.duplicate()
		for i in n:
			if not closed and (i == 0 or i == n - 1):
				continue
			q[i] = h[_i(i - 1)] * 0.3 + h[i] * 0.4 + h[_i(i + 1)] * 0.3
		h = q
	for i in n:
		P[i].y = h[i]


## Höhen aus Stützstellen (Anteil der Länge 0–1, Höhe), weich verbunden.
func heights_keys(keys: PackedVector2Array) -> void:
	var n := P.size()
	for i in n:
		var u := float(i) / n
		for k in keys.size() - 1:
			if u >= keys[k].x and u <= keys[k + 1].x:
				P[i].y = lerpf(keys[k].y, keys[k + 1].y, (u - keys[k].x) / (keys[k + 1].x - keys[k].x))
				break
	for k in 60:
		var q := P.duplicate()
		for i in n:
			if not closed and (i == 0 or i == n - 1):
				continue
			q[i].y = P[_i(i - 1)].y * 0.3 + P[i].y * 0.4 + P[_i(i + 1)].y * 0.3
		P = q


## Teilstück als eigener (offener) Weg – für Belagwechsel, Tunnel und Driftzonen.
func part(u0: float, u1: float) -> SLPath:
	var q := SLPath.new()
	q.hw = hw
	q.surf = surf
	q.marks = marks
	for i in range(int(u0 * P.size()), int(u1 * P.size()) + 1):
		q.P.append(P[_i(i)])
	q.length = (q.P.size() - 1) * length / (P.size() if closed else P.size() - 1)
	q._frames()
	return q
