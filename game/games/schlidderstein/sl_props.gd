class_name SLProps
extends RefCounted
## Low-Poly-Modelle der Umgebung: Bäume, Felsen, Laternen, Gebäude, Container, Kräne, Tribünen, Parkhaus …
## Kleinteile (mesh_for) stehen vielfach als MultiMesh, Bauten (solid) werden zu großen Stücken zusammengefasst.

static var _cache := {}


static func mesh_for(kind: String) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var m := SLMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var trunk := Color(0.36, 0.26, 0.18)
	match kind:
		"baum_nadel":
			m.fcone(Vector3(0, -0.3, 0), Vector3.UP, 0.2, 0.12, 1.8, 5, trunk)
			for k in 4:
				var y := 1.0 + k * 1.35
				m.fcone(Vector3(0, y, 0), Vector3.UP, 1.75 - k * 0.38, 0.0, 2.1, 7, Color(0.12, 0.3 + k * 0.035, 0.17), Color(0, 0, 0, 0), k * 0.7, true)
		"baum_laub":
			m.fcone(Vector3(0, -0.3, 0), Vector3.UP, 0.24, 0.15, 2.6, 5, trunk)
			for e: Array in [[Vector3(0, 3.7, 0), 1.75], [Vector3(1.0, 3.1, 0.4), 1.1], [Vector3(-0.8, 3.2, -0.7), 1.15], [Vector3(0.1, 4.9, 0.2), 1.1]]:
				m.fblob(e[0], Vector3(1, 0.85, 1) * float(e[1]), Color(0.4, 0.56, 0.2), rng, 0.13, Color(0.2, 0.36, 0.14), false)
		"baum_kirsche":
			m.fcone(Vector3(0, -0.3, 0), Vector3.UP, 0.2, 0.12, 2.0, 5, Color(0.28, 0.2, 0.2))
			for e: Array in [[Vector3(0, 2.9, 0), 1.5], [Vector3(1.0, 2.5, 0.3), 1.0], [Vector3(-0.9, 2.6, -0.5), 1.05]]:
				m.fblob(e[0], Vector3(1, 0.75, 1) * float(e[1]), Color(0.95, 0.66, 0.76), rng, 0.13, Color(0.7, 0.42, 0.56), false)
		"palme":
			var p := Vector3(0, -0.3, 0)
			for k in 5:
				var q := p + Vector3(0.18 + k * 0.05, 1.05, 0)
				m.fcone(p, q - p, 0.17 - k * 0.015, 0.14 - k * 0.015, p.distance_to(q), 5, SLMesh.shade(Color(0.55, 0.42, 0.28), 1.0 - 0.1 * (k % 2)))
				p = q
			for k in 8:
				var a := TAU * k / 8.0
				var d := Vector3(cos(a), 0, sin(a))
				var s := Vector3(-d.z, 0, d.x) * 0.3
				var c := Color(0.32, 0.55, 0.2) if k % 2 == 0 else Color(0.26, 0.47, 0.18)
				var mid := p + d * 1.1 + Vector3(0, 0.35, 0)
				var tip := p + d * 2.3 - Vector3(0, 0.6, 0)
				m.ftri2(p, mid + s, mid - s, c)
				m.ftri2(mid + s, tip, mid - s, SLMesh.shade(c, 0.9))
		"busch":
			m.fblob(Vector3(0, 0.45, 0), Vector3(0.9, 0.65, 0.85), Color(0.38, 0.52, 0.2), rng, 0.2, Color(0.18, 0.32, 0.13), false)
			m.fblob(Vector3(0.6, 0.3, 0.3), Vector3(0.55, 0.42, 0.55), Color(0.42, 0.55, 0.22), rng, 0.2, Color(0.2, 0.34, 0.14), false)
		"gras":
			for k in 5:
				var a := rng.randf() * TAU
				var o := Vector3(rng.randf_range(-0.4, 0.4), -0.05, rng.randf_range(-0.4, 0.4))
				var s := Vector3(cos(a), 0, sin(a)) * 0.09
				m.ftri2(o - s, o + s, o + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.35, 0.65), rng.randf_range(-0.2, 0.2)), Color(0.52, 0.62, 0.26))
		"fels":
			m.fblob(Vector3(0, 0.35, 0), Vector3(1.0, 0.7, 0.85), Color(0.6, 0.57, 0.53), rng, 0.22, Color(0.36, 0.34, 0.33), false)
		"laterne":
			var c := Color(0.42, 0.45, 0.47)
			m.fcone(Vector3(0, -0.2, 0), Vector3.UP, 0.1, 0.06, 6.4, 6, c)
			m.fbox(Vector3(0.8, 6.2, 0), Vector3(1.8, 0.08, 0.08), c)
			m.fbox(Vector3(1.6, 6.14, 0), Vector3(0.7, 0.1, 0.24), c)
			m.fbox(Vector3(1.6, 6.07, 0), Vector3(0.6, 0.04, 0.18), SLMesh.glow(Color(1.0, 0.84, 0.55), 0.95), Basis.IDENTITY, Color(0, 0, 0, 0), false)
		"kegel":
			m.fbox(Vector3(0, 0.02, 0), Vector3(0.38, 0.04, 0.38), Color(0.1, 0.1, 0.1))
			m.fcone(Vector3(0, 0.03, 0), Vector3.UP, 0.15, 0.11, 0.2, 8, Color(1.0, 0.42, 0.08))
			m.fcone(Vector3(0, 0.23, 0), Vector3.UP, 0.11, 0.075, 0.14, 8, Color(0.96, 0.96, 0.96))
			m.fcone(Vector3(0, 0.37, 0), Vector3.UP, 0.075, 0.03, 0.2, 8, Color(1.0, 0.42, 0.08))
		"pfeil_l", "pfeil_r":
			# Tafel blickt nach +X, Pfeile zeigen in Kurvenrichtung
			for sz: float in [-0.55, 0.55]:
				m.fbox(Vector3(-0.04, 0.45, sz), Vector3(0.06, 0.95, 0.06), Color(0.5, 0.5, 0.52))
			m.fbox(Vector3(0, 1.0, 0), Vector3(0.05, 0.62, 1.5), Color(0.82, 0.12, 0.1))
			var dz := -1.0 if kind == "pfeil_r" else 1.0
			for k in 2:
				var z0 := (-0.35 + k * 0.7) * dz
				for sy: float in [-1.0, 1.0]:
					m.fquad_out(Vector3(0.03, 1.0, z0 + 0.22 * dz), Vector3(0.03, 1.0, z0 + 0.02 * dz), Vector3(0.03, 1.0 + sy * 0.24, z0 - 0.22 * dz), Vector3(0.03, 1.0 + sy * 0.24, z0 - 0.02 * dz),
						SLMesh.glow(Color(1, 1, 1), 0.12), Vector3.RIGHT)
		"fahne":
			m.fcone(Vector3(0, -0.2, 0), Vector3.UP, 0.05, 0.03, 5.4, 5, Color(0.8, 0.82, 0.84))
			for k in 4:
				m.ftri2(Vector3(0.04, 5.0 - k * 0.6, 0), Vector3(0.04, 4.4 - k * 0.6, 0), Vector3(0.95, 4.7 - k * 0.6, 0.1), Color(0.95, 0.5, 0.12) if k % 2 == 0 else Color(0.95, 0.95, 0.95))
				m.ftri2(Vector3(0.04, 5.0 - k * 0.6, 0), Vector3(0.95, 5.0 - k * 0.6, 0.05), Vector3(0.95, 4.7 - k * 0.6, 0.1), Color(0.95, 0.5, 0.12) if k % 2 == 1 else Color(0.95, 0.95, 0.95))
		"schild_p":
			m.fcone(Vector3(0, -0.2, 0), Vector3.UP, 0.05, 0.05, 3.0, 5, Color(0.6, 0.6, 0.62))
			m.fbox(Vector3(0, 2.8, 0), Vector3(1.1, 1.1, 0.08), Color(0.1, 0.32, 0.75))
			for sz: float in [-0.05, 0.05]:
				m.fbox(Vector3(-0.18, 2.8, sz), Vector3(0.14, 0.76, 0.02), Color.WHITE)
				m.fbox(Vector3(0.05, 3.08, sz), Vector3(0.36, 0.12, 0.02), Color.WHITE)
				m.fbox(Vector3(0.05, 2.78, sz), Vector3(0.36, 0.12, 0.02), Color.WHITE)
				m.fbox(Vector3(0.22, 2.93, sz), Vector3(0.12, 0.3, 0.02), Color.WHITE)
	_cache[kind] = m.commit()
	return _cache[kind]


# --- Bauten ------------------------------------------------------------------------------------------

## Pixelschrift als kleine Quader auf einer Wand (Blick entlang +n).
static func sign_text(m: SLMesh, text: String, center: Vector3, right: Vector3, n: Vector3, px: float, col: Color) -> void:
	var img := PixelFont.make_image(text)
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		var x := 0
		while x < w:
			if img.get_pixel(x, y).a < 0.5:
				x += 1
				continue
			var x1 := x
			while x1 < w and img.get_pixel(x1, y).a >= 0.5:
				x1 += 1
			var a := center + right * ((x - w / 2.0) * px) + Vector3.UP * ((h / 2.0 - y) * px)
			var b := center + right * ((x1 - w / 2.0) * px) + Vector3.UP * ((h / 2.0 - y) * px)
			m.fquad_out(a, b, b - Vector3.UP * px, a - Vector3.UP * px, col, n)
			x = x1


static func solid(m: SLMesh, s: Dictionary, w: SLWorld) -> void:
	var kind: String = s["kind"]
	if kind == "wall":
		_wall(m, s)
		return
	if kind == "tunnel":
		_tunnel(m, s, w)
		return
	var c: Vector3 = s["c"]
	var yaw: float = s.get("yaw", 0.0)
	var b := Basis(Vector3.UP, yaw)
	var h: Vector3 = s.get("half", Vector3.ONE)
	var col: Color = s.get("col", Color.WHITE)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.get("seed", 1)) + 17
	var box := func(o: Vector3, sz: Vector3, cc: Color, top := Color(0, 0, 0, 0), bs := Basis.IDENTITY) -> void:
		m.fbox(c + b * o, sz, cc, b * bs, top, false)
	var night_glow := 0.8 if w.night else 0.12
	match kind:
		"container":
			var cols: Array = s["cols"]
			for k in cols.size():
				var cc: Color = cols[k]
				var y := 1.3 + k * 2.6
				var off := rng.randf_range(-0.25, 0.25) if k > 0 else 0.0
				box.call(Vector3(off, y, 0), Vector3(12.1, 2.56, 2.46), cc, SLMesh.shade(cc, 0.9))
				for q in 9:
					for sz: float in [-1.0, 1.0]:
						box.call(Vector3(off - 5.3 + q * 1.32, y, sz * 1.25), Vector3(0.5, 2.3, 0.05), SLMesh.shade(cc, 0.82))
				for sx: float in [-1.0, 1.0]:
					for sz: float in [-1.0, 1.0]:
						box.call(Vector3(off + sx * 5.95, y, sz * 1.18), Vector3(0.22, 2.6, 0.22), SLMesh.shade(cc, 0.7))
		"haus":
			box.call(Vector3(0, h.y, 0), h * 2.0, col, Color(0.36, 0.33, 0.32))
			box.call(Vector3(0, h.y * 2.0 + 0.3, 0), Vector3(h.x * 2.0 + 0.3, 0.6, h.z * 2.0 + 0.3), SLMesh.shade(col, 0.72), Color(0.3, 0.28, 0.28))
			box.call(Vector3(h.x * 0.4, h.y * 2.0 + 1.1, 0), Vector3(2.0, 1.4, 1.8), Color(0.6, 0.6, 0.62))
			var floors := int(h.y * 2.0 / 3.1)
			for fz: float in [-1.0, 1.0]:
				for f in floors:
					for q in 5:
						var lit := rng.randf() < 0.18
						var gc := SLMesh.glow(Color(1.0, 0.85, 0.5), 0.5) if lit else Color(0.17, 0.24, 0.3)
						if f == 0:
							gc = SLMesh.glow(Color(0.75, 0.85, 0.9), 0.2) if q != 2 else Color(0.26, 0.16, 0.1)
						var x := -h.x + (q + 0.5) * h.x * 2.0 / 5.0
						var y := 1.5 + f * 3.1
						box.call(Vector3(x, y, fz * (h.z + 0.02)), Vector3(2.3, 1.9 if f > 0 else 2.4, 0.08), gc)
						if f > 0:
							box.call(Vector3(x, y - 1.05, fz * (h.z + 0.12)), Vector3(2.6, 0.12, 0.3), SLMesh.shade(col, 1.12))
				var aw := Color(0.8, 0.25, 0.2) if rng.randf() < 0.5 else Color(0.2, 0.45, 0.65)
				for q in 6:
					box.call(Vector3(-h.x + (q + 0.5) * h.x / 3.0, 3.0, fz * (h.z + 0.6)), Vector3(h.x / 3.0, 0.1, 1.3), aw if q % 2 == 0 else Color(0.94, 0.93, 0.9), Color(0, 0, 0, 0), Basis(Vector3.RIGHT, fz * 0.3))
		"halle", "garage":
			var dark := SLMesh.shade(col, 0.72)
			box.call(Vector3(0, h.y, 0), h * 2.0, col, dark)
			if s.get("rund", false):
				for k in 8:
					var a0 := PI * k / 8.0
					var a1 := PI * (k + 1) / 8.0
					var p0 := Vector3(0, h.y * 2.0 + sin(a0) * 4.0, cos(a0) * h.z)
					var p1 := Vector3(0, h.y * 2.0 + sin(a1) * 4.0, cos(a1) * h.z)
					var xx := Vector3(h.x, 0, 0)
					m.fquad_out(c + b * (p0 - xx), c + b * (p0 + xx), c + b * (p1 + xx), c + b * (p1 - xx), SLMesh.shade(dark, 0.9 + 0.1 * (k % 2)), b * Vector3(0, sin((a0 + a1) / 2.0), cos((a0 + a1) / 2.0)))
					for sx: float in [-1.0, 1.0]:
						m.ftri_out(c + b * (p0 + xx * sx), c + b * (p1 + xx * sx), c + b * Vector3(sx * h.x, h.y * 2.0, 0), col, b * Vector3(sx, 0, 0))
			else:
				box.call(Vector3(0, h.y * 2.0 + 0.2, 0), Vector3(h.x * 2.0 + 0.6, 0.4, h.z * 2.0 + 0.6), dark, SLMesh.shade(dark, 0.8))
				for k in int(h.x / 6.0):
					box.call(Vector3(-h.x + 5.0 + k * 12.0, h.y * 2.0 + 0.8, 0), Vector3(2.4, 0.9, h.z * 1.4), Color(0.5, 0.53, 0.56), Color(0.62, 0.74, 0.8))
			var gates: int = s.get("tore", 1)
			for fz: float in ([-1.0, 1.0] if kind == "halle" else [1.0]):
				for g in gates:
					var x := -h.x + (g + 0.5) * h.x * 2.0 / gates
					var gw := minf(4.6, h.x * 1.7 / gates)
					var gh := minf(4.2, h.y * 1.5)
					box.call(Vector3(x, gh / 2.0, fz * (h.z + 0.03)), Vector3(gw + 0.4, gh + 0.2, 0.1), Color(0.9, 0.76, 0.2) if kind == "halle" else Color(0.95, 0.95, 0.95))
					for q in 6:
						box.call(Vector3(x, (q + 0.5) * gh / 6.0, fz * (h.z + 0.09)), Vector3(gw, gh / 6.0 - 0.05, 0.08), Color(0.55, 0.58, 0.62) if kind == "halle" else Color(0.2, 0.22, 0.25))
				if s.has("text"):
					var tpx := 0.24 if kind == "halle" else 0.12
					var rt := b * Vector3(fz, 0, 0)
					var n := b * Vector3(0, 0, fz)
					sign_text(m, str(s["text"]), c + b * Vector3(0, h.y * 2.0 - (1.3 if kind == "halle" else 0.55), fz * (h.z + 0.1)), rt, n, tpx, SLMesh.glow(Color(1, 1, 0.94), night_glow))
		"tribuene":
			for k in 6:
				box.call(Vector3(0, 0.45 + k * 0.5, -h.z + 1.0 + k * 1.6), Vector3(h.x * 2.0, 0.9 + k * 1.0, 1.6), Color(0.62, 0.62, 0.62))
				for q in int(h.x * 1.6):
					if rng.randf() < 0.55:
						var pc := Color.from_hsv(rng.randf(), 0.6, 0.85)
						var pp := Vector3(-h.x + 0.6 + q * 1.24, 1.25 + k * 1.0, -h.z + 1.0 + k * 1.6)
						box.call(pp, Vector3(0.42, 0.6, 0.34), pc)
						box.call(pp + Vector3(0, 0.45, 0), Vector3(0.26, 0.28, 0.26), Color(0.88, 0.68, 0.54))
			box.call(Vector3(0, 8.4, 1.0), Vector3(h.x * 2.0 + 1.0, 0.25, h.z * 2.0), col, col, Basis(Vector3.RIGHT, 0.09))
			for q in 5:
				box.call(Vector3(-h.x + q * h.x / 2.0, 4.2, h.z), Vector3(0.3, 8.4, 0.3), Color(0.82, 0.83, 0.85))
		"reifenturm":
			for k in 3:
				for q in 5:
					var a := TAU * q / 5.0 + k * 0.6
					m.fcyl(c + Vector3(cos(a) * 0.68, 0.18 + k * 0.32, sin(a) * 0.68), Vector3.UP, 0.4, 0.3, 9, Color(0.09, 0.09, 0.1), Color(0.14, 0.14, 0.15))
		"kran":
			var yc := Color(0.86, 0.32, 0.12)
			for sx: float in [-8.0, 8.0]:
				for sz: float in [-7.0, 1.5]:
					box.call(Vector3(sx, 9, sz), Vector3(0.9, 18, 0.9), yc)
				box.call(Vector3(sx, 12, -2.7), Vector3(0.6, 0.6, 9), yc)
				m.fbox(c + b * Vector3(sx, 6, -2.7), Vector3(0.35, 0.35, 14.6), SLMesh.shade(yc, 0.85), b * Basis(Vector3.RIGHT, 0.93))
			box.call(Vector3(0, 18, -2.7), Vector3(18, 1.0, 9.6), yc)
			box.call(Vector3(0, 21, 14), Vector3(1.4, 1.2, 46), yc)
			box.call(Vector3(0, 27, -2), Vector3(0.8, 14, 0.8), yc)
			m.fbox(c + b * Vector3(0, 27.4, 15), Vector3(0.25, 0.25, 36), SLMesh.shade(yc, 0.8), b * Basis(Vector3.RIGHT, 0.36))
			box.call(Vector3(2.0, 19.2, 6), Vector3(2.4, 2.4, 3.0), Color(0.85, 0.87, 0.9))
			for sx: float in [-1.0, 1.0]:
				box.call(Vector3(sx, 14, 24), Vector3(0.06, 13, 0.06), Color(0.1, 0.1, 0.1))
			box.call(Vector3(0, 7.4, 24), Vector3(6, 0.4, 2.4), Color(0.9, 0.75, 0.15))
		"schiff":
			var hull := Color(0.16, 0.2, 0.3)
			var sect := [[-62.0, 2.0], [-50.0, 8.5], [44.0, 9.0], [56.0, 7.5]]
			for k in 3:
				var a: Array = sect[k]
				var e: Array = sect[k + 1]
				for sz: float in [-1.0, 1.0]:
					m.fquad_out(c + b * Vector3(a[0], -2, sz * float(a[1]) * 0.8), c + b * Vector3(e[0], -2, sz * float(e[1]) * 0.8), c + b * Vector3(e[0], 7, sz * float(e[1])), c + b * Vector3(a[0], 7, sz * float(a[1])), hull, b * Vector3(-0.2, 0, sz))
					m.fquad_out(c + b * Vector3(a[0], -2, sz * float(a[1]) * 0.81), c + b * Vector3(e[0], -2, sz * float(e[1]) * 0.81), c + b * Vector3(e[0], 1.2, sz * float(e[1]) * 0.88), c + b * Vector3(a[0], 1.2, sz * float(a[1]) * 0.88), Color(0.62, 0.16, 0.13), b * Vector3(0, 0, sz))
				m.fquad_out(c + b * Vector3(a[0], 7, -float(a[1])), c + b * Vector3(e[0], 7, -float(e[1])), c + b * Vector3(e[0], 7, float(e[1])), c + b * Vector3(a[0], 7, float(a[1])), Color(0.4, 0.3, 0.26), Vector3.UP)
			box.call(Vector3(56, 2.5, 0), Vector3(0.2, 9, 15), hull)
			for x in range(-40, 32, 13):
				for z: float in [-5.2, -2.6, 0.0, 2.6, 5.2]:
					var st := 1 + rng.randi() % 3
					for k in st:
						var cc := SLBuild.CONTAINER_COLS[rng.randi() % SLBuild.CONTAINER_COLS.size()]
						box.call(Vector3(x, 8.3 + k * 2.6, z), Vector3(12.0, 2.5, 2.4), cc)
			box.call(Vector3(44, 13, 0), Vector3(9, 12, 15), Color(0.92, 0.92, 0.9))
			box.call(Vector3(40, 17.4, 0), Vector3(1.2, 1.6, 14), Color(0.14, 0.2, 0.26))
			m.fcyl(c + b * Vector3(47, 22, 0), Vector3.UP, 1.8, 7, 10, Color(0.85, 0.35, 0.14))
		"schrein":
			for sx: float in [-1.0, 1.0]:
				m.fcyl(c + b * Vector3(sx * 3, 2.6, 6), Vector3.UP, 0.26, 5.2, 8, col)
			box.call(Vector3(0, 5.3, 6), Vector3(8.6, 0.42, 0.5), Color(0.14, 0.12, 0.13))
			box.call(Vector3(0, 4.3, 6), Vector3(6.6, 0.3, 0.3), col)
			box.call(Vector3(0, 0.4, 0), Vector3(8, 0.8, 6), Color(0.5, 0.5, 0.52))
			box.call(Vector3(0, 2.2, 0), Vector3(5.6, 2.9, 4), Color(0.9, 0.86, 0.78))
			box.call(Vector3(0, 1.9, 2.05), Vector3(2, 2.2, 0.1), SLMesh.glow(Color(1.0, 0.7, 0.3), 0.6))
			for k in 2:
				var y := 3.7 + k * 1.3
				var r := 5.2 - k * 1.9
				m.fcone(c + Vector3(0, y, 0), Vector3.UP, r, r * 0.4, 1.4, 4, Color(0.2, 0.24, 0.26), Color(0, 0, 0, 0), PI / 4.0, true)
		"foerderband":
			m.fbox(c + b * Vector3(0, 5, 0), Vector3(1.6, 0.6, 26), Color(0.82, 0.62, 0.16), b * Basis(Vector3.RIGHT, -0.4))
			m.fbox(c + b * Vector3(0, 5.4, 0), Vector3(1.2, 0.2, 26), Color(0.16, 0.16, 0.17), b * Basis(Vector3.RIGHT, -0.4))
			for q: float in [-8.0, 0.0, 8.0]:
				var y := 5.0 + q * 0.42
				for sx: float in [-0.9, 0.9]:
					box.call(Vector3(sx, y / 2.0, q), Vector3(0.24, y, 0.24), Color(0.5, 0.52, 0.55))
			box.call(Vector3(0, 1.8, 0), Vector3(4, 3.6, 4), Color(0.4, 0.5, 0.56))
			m.fcone(c + b * Vector3(0, -0.4, 16), Vector3.UP, 6.0, 0.0, 6.4, 9, Color(0.62, 0.55, 0.45))
		"bagger":
			var y2 := Color(0.93, 0.7, 0.12)
			for sx: float in [-1.5, 1.5]:
				box.call(Vector3(sx, 0.6, 0), Vector3(0.8, 1.2, 4.8), Color(0.12, 0.12, 0.13))
			box.call(Vector3(0, 2.0, 0.6), Vector3(3.0, 1.5, 4.0), y2)
			box.call(Vector3(-0.85, 3.3, -0.7), Vector3(1.3, 1.6, 1.7), Color(0.2, 0.28, 0.32), y2)
			m.fbox(c + b * Vector3(0.5, 4.4, -3.2), Vector3(0.5, 0.6, 5.2), y2, b * Basis(Vector3.RIGHT, 0.65))
			m.fbox(c + b * Vector3(0.5, 4.2, -6.2), Vector3(0.4, 0.5, 4.2), y2, b * Basis(Vector3.RIGHT, -1.0))
			box.call(Vector3(0.5, 1.9, -7.2), Vector3(1.4, 1.1, 1.0), Color(0.3, 0.3, 0.32))
		"halde":
			m.fcone(c - Vector3(0, 0.6, 0), Vector3.UP, 5.4, 0.6, 4.4, 9, Color(0.62, 0.54, 0.44), Color(0.68, 0.6, 0.5), rng.randf())
			for k in 7:
				var a := rng.randf() * TAU
				m.fblob(c + Vector3(cos(a) * 5.0, 0.2, sin(a) * 5.0), Vector3(0.8, 0.6, 0.7) * rng.randf_range(0.6, 1.4), Color(0.6, 0.56, 0.5), rng, 0.2, Color(0, 0, 0, 0), false)
		"turm":
			box.call(Vector3(0, h.y, 0), Vector3(5, h.y * 2.0, 5), col)
			m.fcone(c + Vector3(0, h.y * 2.0, 0), Vector3.UP, 3.4, 5.0, 2.8, 8, Color(0.2, 0.36, 0.42), Color(0.9, 0.9, 0.92), PI / 8.0)
			m.fcyl(c + Vector3(0, h.y * 2.0 + 3.0, 0), Vector3.UP, 5.2, 0.5, 8, Color(0.92, 0.92, 0.94), Color(0, 0, 0, 0), true, PI / 8.0)
			m.fcyl(c + Vector3(0, h.y * 2.0 + 5.4, 0), Vector3.UP, 0.12, 4.6, 5, Color(0.85, 0.2, 0.16))
		"flugzeug":
			var pc := [Color(0.95, 0.95, 0.96), Color(0.95, 0.8, 0.2), Color(0.8, 0.24, 0.2)][int(s.get("seed", 0)) % 3] as Color
			m.fcone(c + b * Vector3(0, 1.6, -2.6), b * Vector3.BACK, 0.75, 0.22, 6.2, 8, pc, Color(0, 0, 0, 0), 0.0, true)
			m.fcone(c + b * Vector3(0, 1.6, -2.6), b * Vector3.FORWARD, 0.75, 0.2, 0.8, 8, Color(0.3, 0.3, 0.32))
			box.call(Vector3(0, 2.4, -0.9), Vector3(10.4, 0.16, 1.5), pc)
			box.call(Vector3(0, 1.8, 3.2), Vector3(3.6, 0.1, 0.9), pc)
			box.call(Vector3(0, 2.4, 3.3), Vector3(0.1, 1.4, 0.9), Color(0.2, 0.35, 0.7))
			box.call(Vector3(0, 2.1, -1.2), Vector3(1.1, 0.6, 1.5), Color(0.2, 0.3, 0.36))
			box.call(Vector3(0, 1.6, -3.5), Vector3(0.14, 2.0, 0.06), Color(0.12, 0.12, 0.13))
			for q: Vector3 in [Vector3(-1.1, 0.35, -0.8), Vector3(1.1, 0.35, -0.8), Vector3(0, 0.3, -2.8)]:
				m.fcyl(c + b * q, b * Vector3.RIGHT, 0.32, 0.2, 9, Color(0.08, 0.08, 0.09))
		"silo":
			m.fcyl(c + Vector3(0, h.y, 0), Vector3.UP, h.x, h.y * 2.0, 14, col, SLMesh.shade(col, 0.85))
			m.fcone(c + Vector3(0, h.y * 2.0, 0), Vector3.UP, h.x, 0.5, 2.4, 14, SLMesh.shade(col, 0.8))
			for k in 4:
				m.fcyl(c + Vector3(0, 2.0 + k * 4.4, 0), Vector3.UP, h.x + 0.08, 0.3, 14, Color(0.86, 0.5, 0.16), Color(0, 0, 0, 0), false)
		"leuchtturm":
			for k in 5:
				m.fcone(c + Vector3(0, k * 4.4 - 0.5, 0), Vector3.UP, 3.2 - k * 0.32, 2.88 - k * 0.32, 4.4, 12, Color(0.93, 0.93, 0.92) if k % 2 == 0 else Color(0.82, 0.18, 0.15))
			m.fcyl(c + Vector3(0, 21.8, 0), Vector3.UP, 2.5, 0.4, 12, Color(0.2, 0.2, 0.22))
			m.fcyl(c + Vector3(0, 23.2, 0), Vector3.UP, 1.2, 2.4, 10, SLMesh.glow(Color(1, 0.94, 0.7), 0.8))
			m.fcone(c + Vector3(0, 24.4, 0), Vector3.UP, 1.7, 0.1, 1.5, 12, Color(0.82, 0.18, 0.15))
		"windrad":
			m.fcone(c - Vector3(0, 0.6, 0), Vector3.UP, 1.0, 0.5, 29, 9, Color(0.95, 0.95, 0.96))
			m.fbox(c + Vector3(0, 28.6, 0.4), Vector3(1.4, 1.3, 3.4), Color(0.92, 0.92, 0.94))
			for k in 3:
				var a := TAU * k / 3.0 + rng.randf() * 0.4
				m.fbox(c + Vector3(-sin(a) * 6.6, 28.6 + cos(a) * 6.6, -1.5), Vector3(0.7, 12.4, 0.14), Color(0.97, 0.97, 0.97), Basis(Vector3.BACK, a))
		"brunnen":
			m.fcyl(c + Vector3(0, 0.35, 0), Vector3.UP, 2.6, 0.9, 14, Color(0.62, 0.58, 0.53), Color(0.3, 0.6, 0.75))
			m.fcone(c + Vector3(0, 0.4, 0), Vector3.UP, 0.7, 0.35, 2.0, 8, Color(0.66, 0.62, 0.56))
			m.fblob(c + Vector3(0, 3.0, 0), Vector3(0.8, 0.95, 0.8), Color(0.55, 0.62, 0.66), rng, 0.2)
		"bogen":
			var hw: float = s["hw"]
			for sx: float in [-1.0, 1.0]:
				box.call(Vector3(sx * hw, 2.7, 0), Vector3(0.55, 5.6, 0.55), Color(0.16, 0.17, 0.19))
				for k in 4:
					box.call(Vector3(sx * hw, 0.6 + k * 1.2, 0), Vector3(0.6, 0.5, 0.6), Color(0.96, 0.5, 0.12))
			box.call(Vector3(0, 5.6, 0), Vector3(hw * 2.0 + 0.6, 1.5, 0.5), Color(0.1, 0.24, 0.16))
			for q in int(hw * 2.0 / 0.5):
				for k in 2:
					if (q + k) % 2 == 0:
						box.call(Vector3(-hw + 0.5 + q * 0.5, 4.98 - k * 0.24, 0), Vector3(0.5, 0.24, 0.52), Color(0.95, 0.95, 0.95))
			for fz: float in [-1.0, 1.0]:
				sign_text(m, str(s["text"]), c + b * Vector3(0, 5.75, fz * 0.27), b * Vector3(fz, 0, 0), b * Vector3(0, 0, fz), 0.13, SLMesh.glow(Color(1.0, 0.95, 0.85), 0.5))
		"parkhaus":
			_parkhaus(m, s)


static func _wall(m: SLMesh, s: Dictionary) -> void:
	var pts: PackedVector3Array = s["pts"]
	var art: String = s["art"]
	var h: float = s["h"]
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var t := b - a
		var l := t.length()
		if l < 0.1:
			continue
		var bs := Basis.looking_at(t / l, Vector3.UP)
		match art:
			"planke":
				var c := (a + b) / 2.0
				m.fbox(c + Vector3(0, 0.62, 0), Vector3(0.08, 0.3, l + 0.06), Color(0.66, 0.69, 0.72), bs, Color(0.78, 0.8, 0.83))
				m.fbox(c + Vector3(0, 0.62, 0), Vector3(0.14, 0.09, l + 0.06), Color(0.52, 0.55, 0.58), bs)
				m.fbox(a + Vector3(0, 0.3, 0), Vector3(0.12, 0.9, 0.12), Color(0.45, 0.47, 0.5), bs)
				if k % 4 == 0:
					m.fbox(a + Vector3(0, 0.62, 0), Vector3(0.18, 0.08, 0.06), SLMesh.glow(Color(1.0, 0.45, 0.15), 0.35), bs)
			"beton":
				var c := (a + b) / 2.0
				var cc := Color(0.7, 0.69, 0.66) if k % 2 == 0 else Color(0.8, 0.3, 0.2)
				m.fbox(c + Vector3(0, 0.16, 0), Vector3(0.6, 0.36, l), SLMesh.shade(cc, 0.86), bs)
				m.fbox(c + Vector3(0, 0.55, 0), Vector3(0.26, 0.62, l), cc, bs)
			"reifen":
				var n := maxi(1, int(l / 0.72))
				for q in n:
					var p := a.lerp(b, (q + 0.5) / n)
					for y in 3:
						var tc := Color(0.1, 0.1, 0.11) if (k + q / 3) % 2 == 0 or y == 1 else (Color(0.86, 0.86, 0.84) if (k % 4) < 2 else Color(0.8, 0.16, 0.12))
						m.fcyl(p + Vector3(0, 0.16 + y * 0.3, 0), Vector3.UP, 0.36, 0.29, 7, tc, SLMesh.shade(tc, 0.7))
			"zaun":
				var n := maxi(1, int(l / 3.0))
				for q in n + 1:
					m.fbox(a.lerp(b, float(q) / n) + Vector3(0, h / 2.0, 0), Vector3(0.09, h, 0.09), Color(0.5, 0.53, 0.55), bs)
				for y: float in [0.15, h * 0.5, h - 0.05]:
					m.fbox((a + b) / 2.0 + Vector3(0, y, 0), Vector3(0.05, 0.06, l), Color(0.56, 0.6, 0.62), bs)
			"kai":
				var n := maxi(1, int(l / 2.0))
				for q in n:
					m.fbox(a.lerp(b, (q + 0.5) / n) + Vector3(0, 0.2, 0), Vector3(0.7, 0.5, l / n), Color(0.95, 0.76, 0.12) if q % 2 == 0 else Color(0.12, 0.12, 0.13), bs)
				m.fquad_out(a + Vector3(0, 0, 3.4), b + Vector3(0, 0, 3.4), b + Vector3(0, -10, 3.4), a + Vector3(0, -10, 3.4), Color(0.45, 0.44, 0.42), Vector3(0, 0, 1))
				m.fquad_out(a + Vector3(0, 0.02, -0.5), b + Vector3(0, 0.02, -0.5), b + Vector3(0, 0.02, 3.4), a + Vector3(0, 0.02, 3.4), Color(0.56, 0.55, 0.52), Vector3.UP)


static func _tunnel(m: SLMesh, s: Dictionary, w: SLWorld) -> void:
	var pts: PackedVector3Array = s["pts"]
	var rs: PackedVector3Array = s["rs"]
	var hw: float = s["hw"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var ring := func(i: int, r: float, hh: float) -> Array[Vector3]:
		var out: Array[Vector3] = []
		for k in 9:
			var a := PI * k / 8.0
			out.append(pts[i] + rs[i] * (-cos(a) * r) + Vector3.UP * (minf(sin(a) * 1.35, 1.0) * hh))
		return out
	var last := pts.size() - 1
	var rock := {}
	var hump := func(i: int) -> Array[Vector3]:
		if not rock.has(i):
			var out: Array[Vector3] = []
			var u := float(i) / last
			for k in 9:
				var a := PI * k / 8.0
				var r := hw + 11.0 + rng.randf_range(-1.5, 2.5)
				var p := pts[i] + rs[i] * (-cos(a) * r)
				var g := w.terrain_h(p.x, p.z)
				p.y = maxf(g - 0.6, pts[i].y + sin(a) * (9.0 + 4.0 * sin(u * PI)) + rng.randf_range(-0.8, 1.0)) if k > 0 and k < 8 else g - 1.5
				out.append(p)
			rock[i] = out
		return rock[i]
	var i := 0
	while i < last:
		var j := mini(i + 4, last)
		var a: Array[Vector3] = ring.call(i, hw + 0.2, 5.6)
		var b: Array[Vector3] = ring.call(j, hw + 0.2, 5.6)
		var c: Array[Vector3] = hump.call(i)
		var d: Array[Vector3] = hump.call(j)
		for k in 8:
			var mid := (a[k] + b[k + 1]) / 2.0
			m.fquad_out(a[k], b[k], b[k + 1], a[k + 1], Color(0.5, 0.49, 0.47) if k > 0 and k < 7 else Color(0.62, 0.6, 0.55), pts[i] + Vector3(0, 2, 0) - mid)
			var rc := Color(0.45, 0.44, 0.4).lerp(Color(0.34, 0.46, 0.22), clampf((c[k].y - pts[i].y) / 14.0, 0.0, 1.0))
			m.fquad_out(c[k], d[k], d[k + 1], c[k + 1], SLMesh.shade(rc, rng.randf_range(0.9, 1.1)), (c[k] + d[k + 1]) / 2.0 - pts[i])
		if (i / 4) % 2 == 0:
			for sd: float in [-2.6, 2.6]:
				m.fbox(pts[i] + rs[i] * sd + Vector3(0, 5.2, 0), Vector3(0.5, 0.12, 1.6), SLMesh.glow(Color(1.0, 0.78, 0.4), 0.95), Basis.looking_at((pts[j] - pts[i]).normalized(), Vector3.UP), Color(0, 0, 0, 0), false)
		i = j
	for e: int in [0, last]:
		var a: Array[Vector3] = ring.call(e, hw + 0.2, 5.6)
		var c: Array[Vector3] = hump.call(e)
		var out := (pts[0] - pts[2]) if e == 0 else (pts[last] - pts[last - 2])
		for k in 8:
			m.fquad_out(a[k], a[k + 1], c[k + 1], c[k], Color(0.55, 0.53, 0.5), out)


static func _parkhaus(m: SLMesh, s: Dictionary) -> void:
	var c: Vector3 = s["c"]
	var bc: Vector3 = s["bc"]
	var hx: float = s["hx"]
	var hz: float = s["hz"]
	var con := Color(0.66, 0.65, 0.62)
	var lv := SLIsland.PARK_LEVEL
	for k in 3:
		var y := c.y + lv * k
		if k > 0:
			m.fbox(bc + Vector3(0, lv * k - 0.18, 0), Vector3(hx * 2.0, 0.36, hz * 2.0), con, Basis.IDENTITY, Color(0.52, 0.52, 0.5), false)
			var rail := Color(0.86, 0.84, 0.78)
			for sz: float in [-1.0, 1.0]:
				m.fbox(bc + Vector3(0, lv * k + 0.45, sz * (hz - 0.2)), Vector3(hx * 2.0, 0.9, 0.25), rail)
				m.fbox(bc + Vector3(0, lv * k + 0.62, sz * (hz - 0.06)), Vector3(hx * 2.0, 0.2, 0.06), Color(0.2, 0.5, 0.75))
				m.fbox(bc + Vector3(-hx + 0.2, lv * k + 0.45, sz * (hz + 9.4) / 2.0), Vector3(0.25, 0.9, hz - 9.4), rail)
			m.fbox(bc + Vector3(hx - 0.2, lv * k + 0.45, 0), Vector3(0.25, 0.9, hz * 2.0), rail)
		# Parkbuchten
		for q in 9:
			for sz: float in [-1.0, 1.0]:
				m.fbox(Vector3(bc.x - 15.0 + q * 4.4, y + 0.02, bc.z + sz * (hz - 3.0)), Vector3(0.12, 0.02, 4.8), Color(0.92, 0.92, 0.9))
	for i in 4:
		for sz: float in [-1.0, 1.0]:
			m.fbox(Vector3(bc.x - 18.0 + i * 12.0, c.y + 3.5, c.z + sz * 9.6), Vector3(0.7, 7.0, 0.7), con)
	# Wendel
	m.fcyl(c + Vector3(0, 4.6, 0), Vector3.UP, 4.9, 9.4, 18, con, SLMesh.shade(con, 0.8))
	sign_text(m, "P", c + Vector3(-4.95, 7.0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), 0.4, Color(0.2, 0.5, 0.75))
	for lap in 2:
		for k in 32:
			var t0 := k / 32.0
			var t1 := (k + 1) / 32.0
			var y0 := c.y + (lap + clampf((t0 - 0.125) / 0.75, 0.0, 1.0)) * lv
			var y1 := c.y + (lap + clampf((t1 - 0.125) / 0.75, 0.0, 1.0)) * lv
			var d0 := Vector3(cos(t0 * TAU), 0, sin(t0 * TAU))
			var d1 := Vector3(cos(t1 * TAU), 0, sin(t1 * TAU))
			var a := Vector3(c.x, y0, c.z) + d0 * 4.9
			var b := Vector3(c.x, y0, c.z) + d0 * 12.4
			var e := Vector3(c.x, y1, c.z) + d1 * 12.4
			var f := Vector3(c.x, y1, c.z) + d1 * 4.9
			var up := Vector3(0, 0.0, 0)
			m.fquad_out(a + up, b + up, e + up, f + up, Color(0.52, 0.52, 0.5), Vector3.UP)
			if y0 > c.y + 0.5:
				var dn := Vector3(0, -0.3, 0)
				m.fquad_out(a + dn, b + dn, e + dn, f + dn, con, Vector3.DOWN)
			if t0 >= 0.12 and t1 <= 0.88:
				var hh := Vector3(0, 0.95, 0)
				m.fquad_out(b - Vector3(0, 0.3, 0), e - Vector3(0, 0.3, 0), e + hh, b + hh, Color(0.86, 0.84, 0.78), d0)
				m.fquad_out(b, e, e + hh, b + hh, Color(0.76, 0.74, 0.68), -d0)
