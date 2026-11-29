class_name WWMesher
extends RefCounted
## Baut die Darstellung eines Chunks in Abschnitten zu 16 × 16 × 16 (läuft im Worker-Thread).
##
## Eingabe: Blöcke, Himmels- und Blocklicht des Chunks und seiner 8 Nachbarn (Momentaufnahmen).
## Daraus entsteht eine gepolsterte Säule 18 × 18 × 130 (1 Zelle Rand, unten Grundgestein, oben Luft) –
## so kommen alle Nachbarzugriffe ohne Grenzprüfung aus.
##
## Je Abschnitt bis zu drei Flächengruppen: „op“ undurchsichtig, „cu“ ausgestanzt (Laub, Glas,
## Pflanzen, Fackeln), „wa“ Wasser (durchscheinend). Je Ecke: Himmelslicht, Blocklicht, Verdeckung
## (AO) und Flächenhelligkeit in der Eckfarbe; die Texturebene in UV2.x.

const B = preload("ww_blocks.gd")
const H := 128
const PY := 130
const DZ := 130
const DX := 18 * 130
const DY := 1

const AO := [0.52, 0.68, 0.84, 1.0]
const SHADE := [1.0, 0.52, 0.66, 0.66, 0.82, 0.82]   ## oben, unten, Ost, West, Süd, Nord

## Je Fläche: Nachbar-Versatz, Tangente u, Tangente v (gepolsterte Indizes), Ursprung, u-, v-Vektor
static var _off := PackedInt32Array([DY, -DY, DX, -DX, DZ, -DZ])
static var _tu := PackedInt32Array([DX, DZ, DZ, DY, DY, DX])
static var _tv := PackedInt32Array([DZ, DX, DY, DZ, DX, DY])
static var _org := [Vector3(0, 1, 0), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, 0)]
static var _uvec := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(0, 1, 0), Vector3(1, 0, 0)]
static var _vvec := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)]
const CORNERS := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]


class Surf extends RefCounted:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	func arrays() -> Array:
		if v.is_empty():
			return []
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_INDEX] = idx
		return a


## Gepolsterte Säule aus 9 Chunks bauen: [blocks, sky, blk]
static func pad(blocks9: Array, sky9: Array, blk9: Array) -> Array:
	var pb := PackedByteArray()
	var ps := PackedByteArray()
	var pl := PackedByteArray()
	for px in 18:
		var gx := px - 1
		var dx := -1 if gx < 0 else (1 if gx > 15 else 0)
		var lx := gx & 15
		for pz in 18:
			var gz := pz - 1
			var dz := -1 if gz < 0 else (1 if gz > 15 else 0)
			var lz := gz & 15
			var ci := (dx + 1) * 3 + (dz + 1)
			var col := (lx << 11) | (lz << 7)
			var bsrc: PackedByteArray = blocks9[ci]
			pb.append(B.BEDROCK)
			pb.append_array(bsrc.slice(col, col + H))
			pb.append(B.AIR)
			var ssrc: PackedByteArray = sky9[ci]
			ps.append(0)
			ps.append_array(ssrc.slice(col, col + H))
			ps.append(15)
			var lsrc: PackedByteArray = blk9[ci]
			pl.append(0)
			pl.append_array(lsrc.slice(col, col + H))
			pl.append(0)
	return [pb, ps, pl]


## Baut die Abschnitte aus mask (Bit je Abschnitt). Ergebnis: Array von {s, op, cu, wa}.
static func build(blocks9: Array, sky9: Array, blk9: Array, mask: int) -> Array:
	var padded := pad(blocks9, sky9, blk9)
	var pb: PackedByteArray = padded[0]
	var ps: PackedByteArray = padded[1]
	var pl: PackedByteArray = padded[2]
	var out := []
	for sy in 8:
		if (mask >> sy) & 1 == 0:
			continue
		out.append(_section(pb, ps, pl, sy))
	return out


static func _section(pb: PackedByteArray, ps: PackedByteArray, pl: PackedByteArray, sy: int) -> Dictionary:
	_tables()
	var render := B.RENDER
	var occl := B.OCCLUDES
	var cull_same := B.CULL_SAME
	var tex := B.TEX
	var off := _off
	var ca := _ca
	var cb := _cb
	var cpos := _cpos
	var cuv := _cuv
	var shade_t := _shade
	var ao_t := _ao
	# Gelände (undurchsichtig + ausgestanzt in einem Material) als lokale Arrays – der heiße Pfad
	var tv := PackedVector3Array()
	var tuv := PackedVector2Array()
	var tuv2 := PackedVector2Array()
	var tcol := PackedColorArray()
	var tidx := PackedInt32Array()
	var extra := Surf.new()   # Pflanzen, Fackeln (seltener)
	var wa := Surf.new()
	var aok := PackedInt32Array([0, 0, 0, 0])
	var y0 := sy * 16
	for lx in 16:
		for lz in 16:
			var base := ((lx + 1) * 18 + (lz + 1)) * PY + 1 + y0
			for ly in 16:
				var p := base + ly
				var b := pb[p]
				if b == 0:
					continue
				var r := render[b]
				if r == B.Render.CUBE or r == B.Render.CUTOUT:
					var same := cull_same[b] == 1
					var cell := Vector3(lx, y0 + ly, lz)
					for f in 6:
						var q := p + off[f]
						var n := pb[q]
						if occl[n] == 1 or (same and n == b):
							continue
						var layer := Vector2(tex[b * 6 + f], 0)
						var shade: float = shade_t[f]
						var qs := ps[q]
						var ql := pl[q]
						var vi := tv.size()
						var f4 := f * 4
						for k in 4:
							var ia := q + ca[f4 + k]
							var ib := q + cb[f4 + k]
							var s1 := occl[pb[ia]]
							var s2 := occl[pb[ib]]
							var ss := qs
							var ll := ql
							var cnt := 1
							var ao := 0
							if s1 == 0 or s2 == 0:
								var ic := ia + ib - q
								var cn := occl[pb[ic]]
								ao = 3 - s1 - s2 - cn
								if cn == 0:
									ss += ps[ic]
									ll += pl[ic]
									cnt += 1
								if s1 == 0:
									ss += ps[ia]
									ll += pl[ia]
									cnt += 1
								if s2 == 0:
									ss += ps[ib]
									ll += pl[ib]
									cnt += 1
							aok[k] = ao
							var inv := 1.0 / (15.0 * cnt)
							tv.append(cell + cpos[f4 + k])
							tuv.append(cuv[f4 + k])
							tuv2.append(layer)
							tcol.append(Color(ss * inv, ll * inv, ao_t[ao], shade))
						if aok[0] + aok[2] < aok[1] + aok[3]:
							tidx.append(vi)
							tidx.append(vi + 1)
							tidx.append(vi + 3)
							tidx.append(vi + 1)
							tidx.append(vi + 2)
							tidx.append(vi + 3)
						else:
							tidx.append(vi)
							tidx.append(vi + 1)
							tidx.append(vi + 2)
							tidx.append(vi)
							tidx.append(vi + 2)
							tidx.append(vi + 3)
				elif r == B.Render.WATER:
					# nur Wasserzellen mit freiliegender Fläche (im Meer sind die meisten ringsum Wasser)
					var vis := false
					for f in 6:
						var n := pb[p + off[f]]
						if render[n] != B.Render.WATER and (occl[n] == 0 or f == 0):
							vis = true
							break
					if vis:
						_water(wa, pb, ps, pl, p, b, lx, y0 + ly, lz, tex[b * 6])
				elif r == B.Render.CROSS:
					_cross(extra, ps[p], pl[p], lx, y0 + ly, lz, tex[b * 6], false)
				elif r == B.Render.CROP:
					_cross(extra, ps[p], pl[p], lx, y0 + ly, lz, tex[b * 6], true)
				elif r == B.Render.TORCH:
					_torch(extra, ps[p], pl[p], b, lx, y0 + ly, lz, tex[b * 6])
	# Pflanzen und Fackeln anhängen
	if not extra.v.is_empty():
		var vb := tv.size()
		tv.append_array(extra.v)
		tuv.append_array(extra.uv)
		tuv2.append_array(extra.uv2)
		tcol.append_array(extra.col)
		for i in extra.idx:
			tidx.append(i + vb)
	var ter := []
	if not tv.is_empty():
		ter.resize(Mesh.ARRAY_MAX)
		ter[Mesh.ARRAY_VERTEX] = tv
		ter[Mesh.ARRAY_TEX_UV] = tuv
		ter[Mesh.ARRAY_TEX_UV2] = tuv2
		ter[Mesh.ARRAY_COLOR] = tcol
		ter[Mesh.ARRAY_INDEX] = tidx
	return {"s": sy, "op": ter, "cu": [], "wa": wa.arrays()}


## Tabellen je Fläche und Ecke (einmal berechnet, danach nur gelesen – auch aus Threads)
static var _ca := PackedInt32Array()
static var _cb := PackedInt32Array()
static var _cpos := PackedVector3Array()
static var _cuv := PackedVector2Array()
static var _shade := PackedFloat32Array(SHADE)
static var _ao := PackedFloat32Array(AO)


static func _tables() -> void:
	if not _ca.is_empty():
		return
	prepare()


## Im Hauptthread vor dem ersten Job aufrufen.
static func prepare() -> void:
	if not _ca.is_empty():
		return
	var ca := PackedInt32Array()
	var cb := PackedInt32Array()
	var cpos := PackedVector3Array()
	var cuv := PackedVector2Array()
	for f in 6:
		for k in 4:
			var cu := 1 if k == 1 or k == 2 else 0
			var cv := 1 if k >= 2 else 0
			ca.append(_tu[f] if cu == 1 else -_tu[f])
			cb.append(_tv[f] if cv == 1 else -_tv[f])
			var pos: Vector3 = _org[f] + _uvec[f] * cu + _vvec[f] * cv
			cpos.append(pos)
			cuv.append(_uv(f, pos))
	_cpos = cpos
	_cuv = cuv
	_cb = cb
	_ca = ca


## Eine Würfelfläche mit weichem Licht und AO je Ecke.
static func _face(s: Surf, pb: PackedByteArray, ps: PackedByteArray, pl: PackedByteArray, p: int, f: int,
		x: int, y: int, z: int, layer: int) -> void:
	var occl := B.OCCLUDES
	var q := p + _off[f]
	var tu := _tu[f]
	var tv := _tv[f]
	var o: Vector3 = _org[f] + Vector3(x, y, z)
	var uvec: Vector3 = _uvec[f]
	var vvec: Vector3 = _vvec[f]
	var start := s.v.size()
	var aos := [0, 0, 0, 0]
	var shade: float = SHADE[f]
	var qs := ps[q]
	var ql := pl[q]
	for k in 4:
		var cu: int = 1 if k == 1 or k == 2 else 0
		var cv: int = 1 if k >= 2 else 0
		var a := tu if cu == 1 else -tu
		var bb := tv if cv == 1 else -tv
		var s1 := occl[pb[q + a]]
		var s2 := occl[pb[q + bb]]
		var cn := occl[pb[q + a + bb]]
		var ao := 0 if (s1 == 1 and s2 == 1) else 3 - (s1 + s2 + cn)
		aos[k] = ao
		var ssum := qs
		var lsum := ql
		var cnt := 1
		if s1 == 0:
			ssum += ps[q + a]
			lsum += pl[q + a]
			cnt += 1
		if s2 == 0:
			ssum += ps[q + bb]
			lsum += pl[q + bb]
			cnt += 1
		if cn == 0 and not (s1 == 1 and s2 == 1):
			ssum += ps[q + a + bb]
			lsum += pl[q + a + bb]
			cnt += 1
		var pos := o + uvec * cu + vvec * cv
		s.v.append(pos)
		s.uv.append(_uv(f, pos - Vector3(x, y, z)))
		s.uv2.append(Vector2(layer, 0))
		s.col.append(Color(float(ssum) / (15.0 * cnt), float(lsum) / (15.0 * cnt), AO[ao], shade))
	if aos[0] + aos[2] < aos[1] + aos[3]:
		s.idx.append_array([start, start + 1, start + 3, start + 1, start + 2, start + 3])
	else:
		s.idx.append_array([start, start + 1, start + 2, start, start + 2, start + 3])


## Texturkoordinaten je Fläche aus der Lage im Block (v läuft auf Seitenflächen von oben nach unten).
static func _uv(f: int, l: Vector3) -> Vector2:
	match f:
		0: return Vector2(l.x, l.z)
		1: return Vector2(l.x, 1.0 - l.z)
		2: return Vector2(1.0 - l.z, 1.0 - l.y)
		3: return Vector2(l.z, 1.0 - l.y)
		4: return Vector2(l.x, 1.0 - l.y)
		_: return Vector2(1.0 - l.x, 1.0 - l.y)


static func water_height(pb: PackedByteArray, p: int, b: int) -> float:
	if B.is_water(pb[p + DY]):
		return 1.0
	var lvl := B.water_level(b)
	if lvl == 8:
		return 1.0
	if lvl == 0:
		return 0.88
	return (8.0 - lvl) / 9.0


static func _water(s: Surf, pb: PackedByteArray, ps: PackedByteArray, pl: PackedByteArray, p: int, b: int,
		x: int, y: int, z: int, layer: int) -> void:
	var occl := B.OCCLUDES
	var h := water_height(pb, p, b)
	var sl := float(ps[p]) / 15.0
	var bl := float(pl[p]) / 15.0
	for f in 6:
		var n := pb[p + _off[f]]
		if B.is_water(n):
			continue
		if f != 0 and occl[n] == 1:
			continue
		if f == 0 and occl[n] == 1 and h >= 1.0:
			continue
		var o: Vector3 = _org[f] + Vector3(x, y, z)
		var uvec: Vector3 = _uvec[f]
		var vvec: Vector3 = _vvec[f]
		if f == 0:
			o.y = y + h
			sl = maxf(sl, float(ps[p + DY]) / 15.0)
			bl = maxf(bl, float(pl[p + DY]) / 15.0)
		var start := s.v.size()
		for k in 4:
			var cu: int = 1 if k == 1 or k == 2 else 0
			var cv: int = 1 if k >= 2 else 0
			var pos := o + uvec * cu + vvec * cv
			if f >= 2 and pos.y > y + h:
				pos.y = y + h
			s.v.append(pos)
			s.uv.append(_uv(f, pos - Vector3(x, y, z)))
			s.uv2.append(Vector2(layer, 0))
			s.col.append(Color(sl, bl, 1.0, SHADE[f]))
		s.idx.append_array([start, start + 1, start + 2, start, start + 2, start + 3])


## Pflanzen: zwei gekreuzte Flächen (crop = Feldfrucht: vier Flächen im #-Muster), beidseitig.
static func _cross(s: Surf, sky: int, blk: int, x: int, y: int, z: int, layer: int, crop: bool) -> void:
	var c := Color(float(sky) / 15.0, float(blk) / 15.0, 1.0, 0.94)
	var o := Vector3(x, y, z)
	var planes := []
	if crop:
		planes = [[Vector3(0.25, 0, 0), Vector3(0.25, 0, 1)], [Vector3(0.75, 0, 1), Vector3(0.75, 0, 0)],
			[Vector3(0, 0, 0.75), Vector3(1, 0, 0.75)], [Vector3(1, 0, 0.25), Vector3(0, 0, 0.25)]]
	else:
		planes = [[Vector3(0.12, 0, 0.12), Vector3(0.88, 0, 0.88)], [Vector3(0.88, 0, 0.12), Vector3(0.12, 0, 0.88)]]
	for pl in planes:
		var a: Vector3 = o + pl[0]
		var b: Vector3 = o + pl[1]
		var up := Vector3(0, 1, 0)
		_quad2(s, a, b, b + up, a + up, layer, c)


## Beidseitiges Viereck (Pflanzen): a, b unten, c, d oben.
static func _quad2(s: Surf, a: Vector3, b: Vector3, c: Vector3, d: Vector3, layer: int, col: Color) -> void:
	var start := s.v.size()
	s.v.append_array([a, b, c, d])
	s.uv.append_array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	for k in 4:
		s.uv2.append(Vector2(layer, 0))
		s.col.append(col)
	s.idx.append_array([start, start + 3, start + 2, start, start + 2, start + 1,
		start, start + 1, start + 2, start, start + 2, start + 3])


## Fackel: schmaler Quader (2/16 × 10/16), an der Wand gekippt.
static func _torch(s: Surf, sky: int, blk: int, b: int, x: int, y: int, z: int, layer: int) -> void:
	var col := Color(float(sky) / 15.0, maxf(float(blk) / 15.0, 0.9), 1.0, 1.0)
	var w := 1.0 / 16.0
	var h := 10.0 / 16.0
	var xf := Transform3D.IDENTITY
	if b >= B.TORCH_WALL:
		var d := b - B.TORCH_WALL
		var dir := Vector3(B.DIR_X[d], 0, B.DIR_Z[d])        # Richtung zur Stütze
		var axis := Vector3(0, 1, 0).cross(dir).normalized()  # kippt vom Stützblock weg
		xf = Transform3D(Basis(axis, -0.38), Vector3.ZERO)
		xf.origin = dir * 0.36 + Vector3(0, 0.2, 0)
	var center := Vector3(x + 0.5, y, z + 0.5)
	# Ecken des Quaders relativ zur Fußmitte
	var c := [Vector3(-w, 0, -w), Vector3(w, 0, -w), Vector3(w, 0, w), Vector3(-w, 0, w),
		Vector3(-w, h, -w), Vector3(w, h, -w), Vector3(w, h, w), Vector3(-w, h, w)]
	for i in 8:
		c[i] = center + xf * c[i]
	var u0 := 7.0 / 16.0
	var u1 := 9.0 / 16.0
	var v0 := 6.0 / 16.0
	# Seiten (je 4 Ecken, im Uhrzeigersinn von außen) und Deckel
	var faces := [[0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]
	for fc in faces:
		var start := s.v.size()
		s.v.append_array([c[fc[0]], c[fc[1]], c[fc[2]], c[fc[3]]])
		s.uv.append_array([Vector2(u1, 1), Vector2(u1, v0), Vector2(u0, v0), Vector2(u0, 1)])
		for k in 4:
			s.uv2.append(Vector2(layer, 0))
			s.col.append(col)
		s.idx.append_array([start, start + 1, start + 2, start, start + 2, start + 3])
	var start := s.v.size()
	s.v.append_array([c[4], c[7], c[6], c[5]])
	s.uv.append_array([Vector2(u0, v0), Vector2(u0, v0 + 2.0 / 16.0), Vector2(u1, v0 + 2.0 / 16.0), Vector2(u1, v0)])
	for k in 4:
		s.uv2.append(Vector2(layer, 0))
		s.col.append(col)
	s.idx.append_array([start, start + 1, start + 2, start, start + 2, start + 3])
