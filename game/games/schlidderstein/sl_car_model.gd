class_name SLCarModel
extends RefCounted
## Baut die Low-Poly-Modelle der acht Autos aus Längsschnitten: Karosserie mit Radläufen, Glashaus, Leuchten,
## Spiegel, Auspuff, Innenraum mit Fahrer, Räder mit Felgen. Ursprung: Radstandsmitte auf dem Boden, vorn = −Z.

## Form je Auto (Anteile der Länge ab Bug): „top“ = Oberkante der Karosserie, „w“ = Breite, Glashaus:
## Fuß vorn, Dach vorn, Dach hinten, Fuß hinten, Dachhöhe, Dachbreite.
const SHAPES := {
	"kiesel": {"top": [[0, 0.56], [0.03, 0.66], [0.3, 0.8], [0.42, 0.84], [0.78, 0.86], [0.95, 0.88], [1, 0.8]], "glas": [0.31, 0.45, 0.68, 0.9, 1.31, 0.8],
		"nose": 0.06, "lampen": "klapp", "spoiler": 0.0, "grill": 0.12, "low": 0.2},
	"feldspat": {"top": [[0, 0.52], [0.03, 0.64], [0.3, 0.8], [0.42, 0.84], [0.8, 0.88], [0.97, 0.9], [1, 0.82]], "glas": [0.31, 0.46, 0.67, 0.83, 1.28, 0.78],
		"nose": 0.1, "lampen": "schmal", "spoiler": 0.16, "grill": 0.1, "low": 0.17},
	"transporter": {"top": [[0, 0.8], [0.03, 0.92], [0.17, 1.12], [0.3, 1.14], [0.375, 1.16], [0.38, 2.0], [0.97, 2.02], [1, 1.96]], "glas": [0.15, 0.27, 0.385, 0.39, 2.0, 0.86],
		"nose": 0.06, "lampen": "kasten", "spoiler": 0.0, "grill": 0.2, "low": 0.26},
	"kei": {"top": [[0, 0.84], [0.02, 0.98], [0.36, 0.98], [0.4, 0.98], [0.405, 0.74], [1, 0.74]], "glas": [0.01, 0.09, 0.37, 0.4, 1.76, 0.9],
		"nose": 0.03, "lampen": "rund", "spoiler": 0.0, "grill": 0.08, "low": 0.26, "pritsche": true},
	"rotor": {"top": [[0, 0.46], [0.04, 0.6], [0.3, 0.76], [0.42, 0.8], [0.75, 0.86], [0.96, 0.88], [1, 0.76]], "glas": [0.33, 0.48, 0.62, 0.88, 1.21, 0.74],
		"nose": 0.16, "lampen": "schmal", "spoiler": 0.2, "grill": 0.08, "low": 0.15},
	"granit": {"top": [[0, 0.58], [0.03, 0.7], [0.3, 0.84], [0.4, 0.88], [0.8, 0.92], [0.97, 0.94], [1, 0.84]], "glas": [0.3, 0.44, 0.67, 0.84, 1.36, 0.8],
		"nose": 0.08, "lampen": "doppel", "spoiler": 0.05, "grill": 0.14, "low": 0.16},
	"basalt": {"top": [[0, 0.7], [0.02, 0.8], [0.32, 0.92], [0.42, 0.95], [0.8, 0.98], [0.97, 1.0], [1, 0.86]], "glas": [0.34, 0.47, 0.66, 0.85, 1.37, 0.78],
		"nose": 0.04, "lampen": "rund", "spoiler": 0.08, "grill": 0.22, "low": 0.18},
	"obsidian": {"top": [[0, 0.54], [0.03, 0.66], [0.3, 0.82], [0.42, 0.86], [0.8, 0.92], [0.97, 0.94], [1, 0.84]], "glas": [0.32, 0.46, 0.67, 0.84, 1.29, 0.79],
		"nose": 0.1, "lampen": "doppel", "spoiler": 0.34, "grill": 0.18, "low": 0.13, "breit": 0.05},
}

const BLACK := Color(0.045, 0.045, 0.05)
const TRIM := Color(0.1, 0.1, 0.11)
const CHROME := Color(0.72, 0.74, 0.78)

static var _cache := {}


static func _key(list: Array, u: float) -> float:
	for k in list.size() - 1:
		var a: Array = list[k]
		var b: Array = list[k + 1]
		if u <= float(b[0]):
			return lerpf(a[1], b[1], clampf((u - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0))
	return list[list.size() - 1][1]


## {"paint", "parts", "glass", "head", "tail", "disc": ArrayMesh, "exhaust": [Orte], "headlights": [Orte]}
static func build(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var d := SLCars.get_car(id)
	var s: Dictionary = SHAPES[id]
	var L := float(d["len"])
	var W := float(d["wid"]) / 2.0
	var r := float(d["r"])
	var base := float(d["base"])
	# Überhang vorn etwas kürzer als hinten
	var z0 := -L * 0.5 + (0.03 * L if id != "kei" else 0.0)
	var zf := -base / 2.0
	var zr := base / 2.0
	var arch := r + 0.055
	var low := float(s["low"])
	var P := SLMesh.new()
	var B := SLMesh.new()
	var gl := SLMesh.new()
	var head := SLMesh.new()
	var tail := SLMesh.new()
	# --- Karosserie ---
	var st: Array[float] = [0.0, 0.015, 0.05, 0.1, 1.0, 0.985, 0.95, 0.9, 0.3, 0.375, 0.3801, 0.4, 0.4051, 0.5]
	for zc: float in [zf, zr]:
		for k in 11:
			st.append((zc - cos(PI * k / 10.0) * arch - z0) / L)
		st.append((zc - arch - 0.02 - z0) / L)
		st.append((zc + arch + 0.02 - z0) / L)
	st.sort()
	var rows: Array = []
	for u in st:
		if u < 0.0 or u > 1.0:
			continue
		var z := z0 + u * L
		var top := _key(s["top"], u)
		var nose := float(s["nose"])
		var w := W
		if u < 0.12:
			w -= nose * pow(1.0 - u / 0.12, 2.0)
		elif u > 0.9:
			w -= nose * 0.7 * pow((u - 0.9) / 0.1, 2.0)
		var bot := low + (0.05 if u < 0.02 or u > 0.98 else 0.0)
		for zc: float in [zf, zr]:
			var dz := z - zc
			if absf(dz) < arch:
				bot = maxf(bot, r + sqrt(arch * arch - dz * dz))
				w += float(s.get("breit", 0.02))
		var sh := top - 0.09
		bot = minf(bot, sh - 0.05)
		var mid := lerpf(bot, sh, 0.55)
		rows.append([z, PackedVector2Array([Vector2(w * 0.965, bot), Vector2(w, mid), Vector2(w * 0.985, sh), Vector2(w * 0.9, top), Vector2(w * 0.45, top + 0.025), Vector2(0, top + 0.035)])])
	for k in rows.size() - 1:
		var a: Array = rows[k]
		var b: Array = rows[k + 1]
		var pa: PackedVector2Array = a[1]
		var pb: PackedVector2Array = b[1]
		for j in 5:
			for sx: float in [-1.0, 1.0]:
				var q0 := Vector3(pa[j].x * sx, pa[j].y, a[0])
				var q1 := Vector3(pb[j].x * sx, pb[j].y, b[0])
				var q2 := Vector3(pb[j + 1].x * sx, pb[j + 1].y, b[0])
				var q3 := Vector3(pa[j + 1].x * sx, pa[j + 1].y, a[0])
				var out := Vector3(sx, 0.2, 0) if j < 3 else Vector3(sx * 0.05, 1, 0)
				if absf(float(b[0]) - float(a[0])) < 0.02 and absf(pa[3].y - pb[3].y) > 0.1:
					out = Vector3(0, 0, -1.0 if pb[3].y > pa[3].y else 1.0)
				P.fquad_out(q0, q1, q2, q3, Color.WHITE, out)
	for e: int in [0, rows.size() - 1]:
		var pp: PackedVector2Array = rows[e][1]
		var z: float = rows[e][0]
		for j in 5:
			P.fquad_out(Vector3(-pp[j].x, pp[j].y, z), Vector3(pp[j].x, pp[j].y, z), Vector3(pp[j + 1].x, pp[j + 1].y, z), Vector3(-pp[j + 1].x, pp[j + 1].y, z),
				Color.WHITE, Vector3(0, 0, -1 if e == 0 else 1))
	# Unterboden, Radkästen, Schweller
	B.fbox(Vector3(0, low + 0.06, z0 + L * 0.5), Vector3(W * 1.5, 0.12, L * 0.9), BLACK, Basis.IDENTITY, BLACK, false)
	for zc: float in [zf, zr]:
		var wt := minf(r + arch + 0.02, minf(_key(s["top"], (zc - arch - z0) / L), _key(s["top"], (zc + arch - z0) / L)) - 0.1)
		B.fbox(Vector3(0, (low + wt) / 2.0, zc), Vector3(W * 1.84, wt - low, arch * 1.9), BLACK, Basis.IDENTITY, BLACK, false)
	for sx: float in [-1.0, 1.0]:
		B.fbox(Vector3(sx * W * 0.965, low + 0.02, 0), Vector3(0.05, 0.1, base - arch * 2.1), TRIM)
	# Stoßfänger, Kühlergrill, Kennzeichen
	var ftop := _key(s["top"], 0.0)
	var wn := W - float(s["nose"])
	B.fbox(Vector3(0, low + 0.06, z0 - 0.03), Vector3(wn * 1.8, 0.09, 0.14), TRIM)
	B.fbox(Vector3(0, low + 0.16 + float(s["grill"]) * 0.4, z0 - 0.012), Vector3(wn * 1.1, float(s["grill"]), 0.03), BLACK)
	for k in 3:
		B.fbox(Vector3(0, low + 0.12 + float(s["grill"]) * (0.1 + k * 0.33), z0 - 0.03), Vector3(wn * 1.08, 0.012, 0.02), CHROME)
	B.fbox(Vector3(0, low + 0.1, z0 - 0.105), Vector3(0.4, 0.09, 0.01), Color(0.92, 0.92, 0.88))
	var zb := z0 + L
	var rtop := _key(s["top"], 1.0)
	B.fbox(Vector3(0, low + 0.07, zb + 0.02), Vector3(W * 1.75, 0.12, 0.12), TRIM)
	B.fbox(Vector3(0, low + 0.26, zb + 0.012), Vector3(0.44, 0.1, 0.01), Color(0.92, 0.92, 0.88))
	# --- Leuchten ---
	var lamp := SLMesh.glow(Color(1.0, 0.97, 0.86), 0.75)
	var hy := ftop - 0.09
	var hl: Array = []
	for sx: float in [-1.0, 1.0]:
		var hx := sx * wn * 0.72
		match str(s["lampen"]):
			"klapp":
				var bb := Basis(Vector3.RIGHT, 0.12)
				P.fbox(Vector3(hx, ftop + 0.13, z0 + 0.27), Vector3(0.34, 0.13, 0.22), Color.WHITE, bb)
				head.fbox(Vector3(hx, ftop + 0.12, z0 + 0.152), Vector3(0.27, 0.095, 0.02), lamp, bb, lamp, false)
				B.fbox(Vector3(hx, hy, z0 - 0.012), Vector3(0.3, 0.05, 0.02), Color(0.95, 0.5, 0.1))
				hy = ftop + 0.1
			"rund":
				for ring in 2:
					head.fcyl(Vector3(hx * (1.0 if ring == 0 else 0.62), hy - 0.03, z0 - 0.01), Vector3.FORWARD, 0.085 if ring == 0 else 0.055, 0.05, 12, lamp)
				B.fcyl(Vector3(hx, hy - 0.03, z0 + 0.005), Vector3.FORWARD, 0.105, 0.05, 12, CHROME)
			"kasten":
				head.fbox(Vector3(hx, hy - 0.1, z0 - 0.008), Vector3(0.24, 0.2, 0.04), lamp, Basis.IDENTITY, lamp, false)
				B.fbox(Vector3(sx * wn * 0.92, hy - 0.1, z0 + 0.012), Vector3(0.08, 0.2, 0.04), Color(0.95, 0.5, 0.1))
			"doppel":
				B.fbox(Vector3(hx, hy, z0 - 0.004), Vector3(0.42, 0.13, 0.03), BLACK)
				for q: float in [-0.1, 0.09]:
					head.fcyl(Vector3(hx + sx * q, hy, z0 - 0.016), Vector3.FORWARD, 0.05, 0.03, 10, lamp)
			_:
				B.fbox(Vector3(hx, hy, z0 - 0.002), Vector3(0.44, 0.1, 0.03), BLACK)
				head.fbox(Vector3(hx, hy, z0 - 0.016), Vector3(0.38, 0.06, 0.03), lamp, Basis(Vector3.FORWARD, sx * 0.08), lamp, false)
		hl.append(Vector3(hx, hy, z0))
		var red := Color(0.8, 0.05, 0.04)
		var ty := (rtop - 0.12) if id != "transporter" else 1.05
		var tw := 0.42 if id not in ["transporter", "kei"] else 0.12
		tail.fbox(Vector3(sx * (W * 0.9 - tw / 2.0 - float(s["nose"]) * 0.5), ty, zb + 0.006), Vector3(tw, 0.1 if tw > 0.2 else 0.3, 0.03), red, Basis.IDENTITY, red, false)
	# --- Glashaus ---
	var g: Array = s["glas"]
	var gf := z0 + float(g[0]) * L
	var rf := z0 + float(g[1]) * L
	var rr := z0 + float(g[2]) * L
	var gb := z0 + float(g[3]) * L
	var ry := float(g[4])
	var rw := W * float(g[5])
	var by := _key(s["top"], float(g[0])) - 0.02
	var by2 := _key(s["top"], float(g[3])) - 0.02
	if id == "transporter":
		by2 = by
	elif id == "kei":
		by2 = 0.96
	var bw := W * 0.93
	var A0 := [Vector3(-bw * 0.94, by, gf), Vector3(bw * 0.94, by, gf), Vector3(bw * 0.95, by2, gb), Vector3(-bw * 0.95, by2, gb)]
	var R0 := [Vector3(-rw, ry - 0.03, rf), Vector3(rw, ry - 0.03, rf), Vector3(rw * 0.98, ry - 0.03, rr), Vector3(-rw * 0.98, ry - 0.03, rr)]
	var up := Vector3(0, 0.045, 0)
	P.fquad_out(R0[0] * Vector3(0.9, 1, 1) + up, R0[1] * Vector3(0.9, 1, 1) + up, R0[2] * Vector3(0.9, 1, 1) + up, R0[3] * Vector3(0.9, 1, 1) + up, Color.WHITE, Vector3.UP)
	var RI := [R0[0] * Vector3(0.9, 1, 1) + up, R0[1] * Vector3(0.9, 1, 1) + up, R0[2] * Vector3(0.9, 1, 1) + up, R0[3] * Vector3(0.9, 1, 1) + up]
	for k in 4:
		var n := (k + 1) % 4
		P.fquad_out(R0[k], R0[n], RI[n], RI[k], Color.WHITE, (R0[k] + R0[n]) * Vector3(1, 0, 1) - Vector3(0, 0, (rf + rr)) + Vector3.UP * 0.3)
	# Scheiben und Säulen je Seite: Rahmen in Wagenfarbe, Glas eingesetzt
	for k in 4:
		if id == "transporter" and k == 2:
			continue
		var n := (k + 1) % 4
		var a: Vector3 = A0[k]
		var b: Vector3 = A0[n]
		var c: Vector3 = R0[n]
		var e: Vector3 = R0[k]
		var out := [Vector3(0, 0.4, -1), Vector3(1, 0.3, 0), Vector3(0, 0.4, 1), Vector3(-1, 0.3, 0)][k] as Vector3
		var splits := [[0.0, 1.0]]
		if k == 1 or k == 3:
			splits = [[0.0, 0.58], [0.58, 1.0]] if id not in ["kei", "transporter"] else [[0.0, 1.0]]
			if k == 3:
				splits = [[0.0, 0.42], [0.42, 1.0]] if id not in ["kei", "transporter"] else [[0.0, 1.0]]
		for sp: Array in splits:
			var q := [a.lerp(b, sp[0]), a.lerp(b, sp[1]), e.lerp(c, sp[1]), e.lerp(c, sp[0])]
			_frame(P, gl, q, 0.055, out)
	# --- Innenraum mit Fahrer ---
	var seat := Color(0.12, 0.12, 0.14)
	var cz := lerpf(rf, rr, 0.55) + 0.08
	if id == "kei" or id == "transporter":
		cz = lerpf(gf, gb, 0.62)
	var sy := by - 0.42
	for sx: float in [-1.0, 1.0]:
		B.rounded_box(Vector3(sx * W * 0.42, sy + 0.1, cz), Vector3(0.44, 0.14, 0.46), 0.05, seat, Basis.IDENTITY, 2)
		B.rounded_box(Vector3(sx * W * 0.42, sy + 0.42, cz + 0.24), Vector3(0.42, 0.62, 0.12), 0.05, seat, Basis(Vector3.RIGHT, 0.2), 2)
	B.fbox(Vector3(0, by - 0.07, gf + 0.32), Vector3(bw * 1.7, 0.16, 0.34), TRIM)
	var dx := -W * 0.42
	var suit := Color(0.85, 0.3, 0.16)
	B.capsule(Vector3(dx, sy + 0.2, cz + 0.08), Vector3(dx, sy + 0.52, cz + 0.14), 0.15, 0.16, suit, 10, 3)
	B.ellipsoid(Vector3(dx, sy + 0.8, cz + 0.12), Vector3(0.115, 0.135, 0.13), Color(0.95, 0.95, 0.95), Basis.IDENTITY, 12, 8)
	B.fbox(Vector3(dx, sy + 0.8, cz + 0.005), Vector3(0.17, 0.07, 0.05), BLACK)
	for sx: float in [-1.0, 1.0]:
		B.capsule(Vector3(dx + sx * 0.17, sy + 0.55, cz + 0.1), Vector3(dx + sx * 0.14, sy + 0.42, cz - 0.24), 0.05, 0.045, suit, 8, 2)
	# --- Anbauteile ---
	for sx: float in [-1.0, 1.0]:
		var mz := gf + 0.34 if id != "kei" else gf + 0.12
		P.fbox(Vector3(sx * (W + 0.09), by + 0.09, mz), Vector3(0.17, 0.11, 0.09), Color.WHITE)
		B.fbox(Vector3(sx * (W + 0.09), by + 0.09, mz + 0.048), Vector3(0.14, 0.08, 0.01), CHROME)
		B.fbox(Vector3(sx * W * 0.995, by - 0.18, 0.12), Vector3(0.02, 0.025, 0.14), CHROME)
	var spo := float(s["spoiler"])
	if spo > 0.0:
		var ty2 := _key(s["top"], 0.95)
		P.fbox(Vector3(0, ty2 + spo, zb - 0.16), Vector3(W * 1.7, 0.03, 0.24), Color.WHITE, Basis(Vector3.RIGHT, -0.1), Color.WHITE, false)
		if spo > 0.1:
			for sx: float in [-1.0, 1.0]:
				P.fbox(Vector3(sx * W * 0.62, ty2 + spo * 0.5, zb - 0.15), Vector3(0.04, spo, 0.14), Color.WHITE)
				P.fbox(Vector3(sx * W * 0.85, ty2 + spo + 0.02, zb - 0.16), Vector3(0.02, 0.12, 0.26), Color.WHITE)
	if s.get("pritsche", false):
		var pz := z0 + L * 0.7
		var pl := L * 0.58
		for sx: float in [-1.0, 1.0]:
			P.fbox(Vector3(sx * (W - 0.03), 0.9, pz), Vector3(0.04, 0.3, pl), Color.WHITE, Basis.IDENTITY, Color.WHITE, false)
		P.fbox(Vector3(0, 0.9, zb - 0.03), Vector3(W * 2.0, 0.3, 0.04), Color.WHITE)
		B.fbox(Vector3(0, 0.79, pz), Vector3(W * 1.9, 0.02, pl), Color(0.35, 0.36, 0.38))
		var rg := RandomNumberGenerator.new()
		rg.seed = 3
		for k in 7:
			B.fblob(Vector3(rg.randf_range(-0.4, 0.4), 0.88, pz + rg.randf_range(-0.6, 0.6)), Vector3(0.17, 0.13, 0.16) * rg.randf_range(0.7, 1.3), Color(0.5, 0.48, 0.45), rg, 0.15, Color(0, 0, 0, 0), false)
	if id == "transporter":
		# Seitenleisten und Hecktüren
		for sx: float in [-1.0, 1.0]:
			B.fbox(Vector3(sx * W * 1.0, 0.72, 0.7), Vector3(0.03, 0.08, L * 0.38), TRIM)
		B.fbox(Vector3(0, 1.25, zb + 0.004), Vector3(0.02, 1.3, 0.01), TRIM)
		for sx: float in [-1.0, 1.0]:
			gl.fbox(Vector3(sx * 0.4, 1.6, zb + 0.008), Vector3(0.5, 0.36, 0.012), Color.WHITE)
	if id == "basalt":
		P.fbox(Vector3(0, _key(s["top"], 0.2) + 0.06, z0 + L * 0.2), Vector3(0.6, 0.08, 0.7), Color.WHITE)
		B.fbox(Vector3(0, _key(s["top"], 0.14) + 0.05, z0 + L * 0.126), Vector3(0.5, 0.06, 0.02), BLACK)
	var ex: Array = []
	for sx: float in ([-1.0, 1.0] if id in ["basalt", "granit", "obsidian"] else [1.0]):
		var ep := Vector3(sx * W * 0.6, low + 0.03, zb + 0.06)
		B.fcyl(ep, Vector3.BACK, 0.05, 0.18, 10, CHROME, BLACK)
		ex.append(ep + Vector3(0, 0, 0.1))
	var out_d := {"paint": P.commit(), "parts": B.commit(), "glass": gl.commit(), "head": head.commit(), "tail": tail.commit(),
		"exhaust": ex, "headlights": hl, "tris": P.triangle_count() + B.triangle_count() + gl.triangle_count() + head.triangle_count() + tail.triangle_count(),
		"wheel": _wheel(id, r), "steer": _steering_wheel(), "steer_pos": Vector3(dx, sy + 0.45, cz - 0.28)}
	_cache[id] = out_d
	return out_d


## Rahmen (Wagenfarbe) mit eingesetzter Scheibe. q: vier Ecken im Umlauf.
static func _frame(P: SLMesh, gl: SLMesh, q: Array, t: float, out: Vector3) -> void:
	var c: Vector3 = (q[0] + q[1] + q[2] + q[3]) / 4.0
	var inn: Array[Vector3] = []
	for v: Vector3 in q:
		var dv := c - v
		inn.append(v + dv.normalized() * minf(t * 1.5, dv.length() * 0.4))
	for k in 4:
		var n := (k + 1) % 4
		P.fquad_out(q[k], q[n], inn[n], inn[k], Color.WHITE, out)
	var off := out.normalized() * 0.004
	gl.fquad_out(inn[0] + off, inn[1] + off, inn[2] + off, inn[3] + off, Color.WHITE, out)


static func _steering_wheel() -> ArrayMesh:
	var m := SLMesh.new()
	for k in 14:
		var a0 := TAU * k / 14.0
		var a1 := TAU * (k + 1) / 14.0
		var p0 := Vector3(cos(a0), sin(a0), 0) * 0.17
		var p1 := Vector3(cos(a1), sin(a1), 0) * 0.17
		m.fcyl((p0 + p1) / 2.0, p1 - p0, 0.016, p0.distance_to(p1) * 1.1, 5, BLACK, BLACK, false)
	for k in 3:
		var a := TAU * k / 3.0 - PI / 2.0
		m.fbox(Vector3(cos(a), sin(a), 0) * 0.08, Vector3(0.16, 0.025, 0.012), Color(0.5, 0.5, 0.52), Basis(Vector3.BACK, a))
	return m.commit()


## Rad: Reifen mit Schulter, Felge mit Speichen, Bremsscheibe. Achse = X, Außenseite +X.
static func _wheel(id: String, r: float) -> ArrayMesh:
	var m := SLMesh.new()
	var w := 0.19 if id in ["kiesel", "kei"] else 0.24
	var bs := Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))   # y → +x
	var rim := r * 0.7
	var rub := Color(0.05, 0.05, 0.055)
	m.lathe(Vector3.ZERO, PackedVector2Array([Vector2(rim, -w / 2.0), Vector2(r * 0.94, -w / 2.0), Vector2(r, -w * 0.32), Vector2(r, w * 0.32), Vector2(r * 0.94, w / 2.0), Vector2(rim, w / 2.0)]),
		PackedColorArray([rub]), bs, 22, false, false)
	var rc := {"kiesel": Color(0.92, 0.92, 0.9), "kei": Color(0.9, 0.9, 0.92), "transporter": Color(0.55, 0.56, 0.58), "rotor": Color(0.85, 0.72, 0.36),
		"basalt": Color(0.2, 0.2, 0.22), "obsidian": Color(0.8, 0.5, 0.24)}.get(id, Color(0.72, 0.74, 0.78)) as Color
	m.lathe(Vector3.ZERO, PackedVector2Array([Vector2(rim, w * 0.5), Vector2(rim * 0.94, w * 0.44), Vector2(rim * 0.9, w * 0.1)]), PackedColorArray([SLMesh.shade(rc, 1.05), rc, SLMesh.shade(rc, 0.5)]), bs, 22, false, false)
	m.fcyl(Vector3(-w * 0.05, 0, 0), Vector3.RIGHT, rim * 0.92, 0.03, 20, Color(0.09, 0.09, 0.1))
	m.fcyl(Vector3(w * 0.02, 0, 0), Vector3.RIGHT, rim * 0.62, 0.02, 18, Color(0.45, 0.45, 0.47))
	var spokes: int = {"kiesel": 8, "transporter": 6, "kei": 4, "rotor": 5, "granit": 10, "obsidian": 6}.get(id, 5)
	for k in spokes:
		var a := TAU * k / spokes
		var bb := Basis(Vector3.RIGHT, a)
		m.fbox(bb * Vector3(w * 0.3, rim * 0.52, 0), Vector3(0.03, rim * 0.9, rim * (0.9 / spokes + 0.06)), rc, bb, rc, false)
	m.fcyl(Vector3(w * 0.32, 0, 0), Vector3.RIGHT, rim * 0.2, 0.05, 10, SLMesh.shade(rc, 0.8))
	return m.commit()
