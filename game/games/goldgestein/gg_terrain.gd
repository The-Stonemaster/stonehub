class_name GGTerrain
extends RefCounted
## Verformbares Gelände von Goldgestein: Höhenfeld aus NP × NP Punkten im Abstand RES (256 × 256 m).
##
## Je Punkt liegen übereinander:
##   Fels (bis base) · Goldkies (base … pay, Gehalt grade, zum Fels hin reicher) · Abraum (pay … nat0)
##   gewachsener Boden reicht bis nat (fällt beim Graben, steigt nie) · darauf lose Masse loose (Gold lgold, Art lkind)
## Oberfläche h = nat + loose. Jeder Punkt steht für eine Fläche von RES × RES.
##
## Rutschen (Böschungswinkel): Ist lose Masse steiler als ca. 37°, rutscht sie zu den Nachbarn (8 Richtungen).
## Gewachsener Boden steht bis ca. 64°; wird er unterschnitten, bricht der Überhang nach und wird lose. Fels bleibt.
## Nur Punkte in einer Warteschlange werden geprüft (höchstens SLUMP_BUDGET je Takt) – im Stillstand kostet das nichts.
##
## Mengen und Gold bleiben erhalten: Was aus dem Gelände genommen wird, steht in out_vol / out_gold / out_kv
## (Volumen je Art) und wird vom Werkzeug weitergegeben; abgelegt wird mit deposit().

const RES := 0.5
const AREA := RES * RES
const N := 512
const NP := N + 1
const X0 := -128.0
const Z0 := -128.0
const TILE := 64
const TILES := N / TILE
const DH_LOOSE := 0.375          ## tan(36,9°) · 0,5 m
const DH_LOOSE_D := 0.53
const DH_NAT := 1.03             ## ca. 64°
const DH_NAT_D := 1.46
const SLUMP_BUDGET := 420
const QCAP := 131072

## Sichtbare Art eines Punkts (Farbe im Shader, Reibung für Räder)
enum VK { GRAS, WALDBODEN, WEG, BANK, FELS, ABRAUM, KIES, ABRAUM_LOSE, KIES_LOSE, WASCH, SAND, SCHLAMM, BETON, FELS_HELL }
const LOOSE_VK := [VK.ABRAUM_LOSE, VK.KIES_LOSE, VK.WASCH]
## Haftreibung und Rollwiderstand je sichtbarer Art
const MU := [0.62, 0.6, 0.72, 0.7, 0.75, 0.6, 0.62, 0.55, 0.55, 0.56, 0.5, 0.38, 0.8, 0.75]
const ROLL := [0.035, 0.035, 0.02, 0.022, 0.02, 0.04, 0.035, 0.07, 0.065, 0.06, 0.06, 0.09, 0.015, 0.02]

const OFF_I := [1, -1, 0, 0, 1, -1, 1, -1]
const OFF_J := [0, 0, 1, -1, 1, 1, -1, -1]

var nat0 := PackedFloat32Array()
var nat := PackedFloat32Array()
var base := PackedFloat32Array()
var pay := PackedFloat32Array()
var grade := PackedFloat32Array()
var claim := PackedByteArray()
var skind := PackedByteArray()
var loose := PackedFloat32Array()
var lgold := PackedFloat32Array()
var lkind := PackedByteArray()
var h := PackedFloat32Array()
var vk := PackedByteArray()
var tile_dirty := PackedByteArray()
var dirty_count := 0
var owned := PackedByteArray()          ## je Schürffeld-Nummer 1 = gehört dir
var claim_k := PackedFloat32Array()     ## Härte des Goldkieses je Schürffeld

var water_y := -0.45
var water_rect := Rect2()               ## Teich: Bereich (x, z), in dem Wasser stehen kann

var out_vol := 0.0
var out_gold := 0.0
var out_kv := PackedFloat32Array([0.0, 0.0, 0.0])
var out_rock := false                   ## beim letzten Schnitt Fels erreicht
var out_blocked := 0                    ## Schürffeld ohne Recht (Nummer), sonst 0

var _q := PackedInt32Array()
var _qh := 0
var _qn := 0
var _inq := PackedByteArray()
var _ex := PackedFloat32Array()
var _offs := PackedInt32Array()
var slump_moves := 0                    ## Anzahl Umlagerungen (Statistik/Tests)


func setup_arrays() -> void:
	var count := NP * NP
	for arr in [nat0, nat, base, pay, grade, loose, lgold, h]:
		arr.resize(count)
		arr.fill(0.0)
	for arr in [claim, skind, lkind, vk]:
		arr.resize(count)
		arr.fill(0)
	_inq.resize(count)
	_inq.fill(0)
	_q.resize(QCAP)
	_qh = 0
	_qn = 0
	_ex.resize(8)
	_offs.resize(8)
	for d in 8:
		_offs[d] = OFF_I[d] + OFF_J[d] * NP
	tile_dirty.resize(TILES * TILES)
	tile_dirty.fill(1)
	dirty_count = TILES * TILES
	owned.resize(8)
	owned.fill(0)
	owned[1] = 1                          # Feld 1 gehört dir von Anfang an
	claim_k.resize(8)
	claim_k.fill(GGDefs.K_ABRAUM)
	for c: Dictionary in GGDefs.CLAIMS:
		claim_k[int(c["id"])] = float(c["k"])


## Nach dem Erzeugen: gewachsener Boden = Ursprung, Höhen und Farben neu.
func finish_generation() -> void:
	nat = nat0.duplicate()
	loose.fill(0.0)
	lgold.fill(0.0)
	lkind.fill(0)
	for k in NP * NP:
		h[k] = nat[k]
		_vis(k)


# --- Abfragen ------------------------------------------------------------------------------------------------

static func idx(i: int, j: int) -> int:
	return j * NP + i


func index_at(x: float, z: float) -> int:
	var i := int(roundf((x - X0) / RES))
	var j := int(roundf((z - Z0) / RES))
	if i < 1 or j < 1 or i > N - 1 or j > N - 1:
		return -1
	return j * NP + i


func pos_of(k: int) -> Vector3:
	return Vector3(X0 + (k % NP) * RES, h[k], Z0 + (k / NP) * RES)


func inside(x: float, z: float) -> bool:
	return x > X0 + RES and z > Z0 + RES and x < X0 + (N - 1) * RES and z < Z0 + (N - 1) * RES


## Höhe der Oberfläche (bilinear).
func height_at(x: float, z: float) -> float:
	var fx := clampf((x - X0) / RES, 0.0, N - 0.001)
	var fz := clampf((z - Z0) / RES, 0.0, N - 0.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var k := j * NP + i
	var a := h[k] + (h[k + 1] - h[k]) * tx
	var c := h[k + NP] + (h[k + NP + 1] - h[k + NP]) * tx
	return a + (c - a) * tz


func normal_at(x: float, z: float) -> Vector3:
	var e := RES
	var hx0 := height_at(x - e, z)
	var hx1 := height_at(x + e, z)
	var hz0 := height_at(x, z - e)
	var hz1 := height_at(x, z + e)
	return Vector3((hx0 - hx1) / (2.0 * e), 1.0, (hz0 - hz1) / (2.0 * e)).normalized()


func surface_kind_at(x: float, z: float) -> int:
	var k := index_at(x, z)
	return VK.FELS if k < 0 else vk[k]


func water_depth(x: float, z: float) -> float:
	if not water_rect.has_point(Vector2(x, z)):
		return 0.0
	return maxf(0.0, water_y - height_at(x, z))


## Widerstand des Bodens (N/m²) an Punkt k in Höhe y – lose, Abraum, Goldkies (je Feld) oder Fels.
func hardness(k: int, y: float) -> float:
	if y >= nat[k] - 0.01:
		return GGDefs.K_LOOSE
	if y < base[k] - 0.02:
		return GGDefs.K_FELS
	if y < pay[k]:
		return claim_k[claim[k]]
	return GGDefs.K_ABRAUM


## Darf gewachsener Boden an Punkt k gegraben werden? (Schürffeld ohne Recht: nein)
func can_dig_native(k: int) -> bool:
	var c := claim[k]
	return c == 0 or owned[c] == 1


## Gehalt (g/m³) des Goldkieses an Punkt k in Höhe y – zum Fels hin reicher (1,5 × … 0,5 × Mittelwert).
func grade_at(k: int, y: float) -> float:
	var b := base[k]
	var p := pay[k]
	if p <= b + 0.001 or y > p or y < b:
		return 0.0
	return grade[k] * (1.5 - (y - b) / (p - b))


## Gold (g) im Goldkies an Punkt k zwischen lo und hi.
func _pay_gold(k: int, lo: float, hi: float) -> float:
	var b := base[k]
	var p := pay[k]
	if p <= b + 0.0005:
		return 0.0
	lo = maxf(lo, b)
	hi = minf(hi, p)
	if hi <= lo:
		return 0.0
	var th := p - b
	var t0 := (lo - b) / th
	var t1 := (hi - b) / th
	return grade[k] * (1.5 * (t1 - t0) - 0.5 * (t1 * t1 - t0 * t0)) * th * AREA


# --- Graben und Ablegen ---------------------------------------------------------------------------------------

func begin_take() -> void:
	out_vol = 0.0
	out_gold = 0.0
	out_kv[0] = 0.0
	out_kv[1] = 0.0
	out_kv[2] = 0.0
	out_rock = false
	out_blocked = 0


## Nimmt an Punkt k alles oberhalb von y weg (höchstens max_vol m³), zuerst lose Masse, dann gewachsenen Boden
## (nie Fels). Ergebnis wird zu out_* addiert. Rückgabe: entnommenes Volumen in m³.
func take(k: int, y: float, max_vol: float = INF) -> float:
	var l := loose[k]
	var n := nat[k]
	var top := n + l
	if top <= y + 0.0005:
		return 0.0
	var need := minf(top - y, max_vol / AREA)
	if need <= 0.0:
		return 0.0
	var vol := 0.0
	if l > 0.0:
		var t := minf(l, need)
		var g := lgold[k] * t / l
		loose[k] = l - t
		lgold[k] = maxf(0.0, lgold[k] - g)
		if loose[k] < 1e-5:
			loose[k] = 0.0
			lgold[k] = 0.0
		out_gold += g
		out_kv[lkind[k]] += t * AREA
		vol += t
		need -= t
	if need > 1e-6:
		var lo := maxf(n - need, base[k])
		if y < base[k] - 0.01:
			out_rock = true
		if n > lo + 1e-6:
			if not can_dig_native(k):
				out_blocked = claim[k]
			else:
				var p := pay[k]
				var kies := maxf(0.0, minf(n, p) - maxf(lo, base[k]))
				var abr := (n - lo) - kies
				out_gold += _pay_gold(k, lo, n)
				out_kv[GGDefs.Kind.KIES] += kies * AREA
				out_kv[GGDefs.Kind.ABRAUM] += abr * AREA
				vol += n - lo
				nat[k] = lo
	if vol > 0.0:
		out_vol += vol * AREA
		_changed(k, true)
	return vol * AREA


## Legt lose Masse an Punkt k ab (Volumen in m³, Gold in g, Art).
func deposit(k: int, vol: float, gold: float, kind: int) -> void:
	if vol <= 0.0 or k < 0:
		return
	var t := vol / AREA
	if t >= loose[k]:
		lkind[k] = kind
	loose[k] += t
	lgold[k] += gold
	_changed(k, false)


func deposit_at(x: float, z: float, vol: float, gold: float, kind: int) -> void:
	var k := index_at(x, z)
	if k < 0:
		k = index_at(clampf(x, X0 + 1.0, X0 + (N - 1) * RES), clampf(z, Z0 + 1.0, Z0 + (N - 1) * RES))
	deposit(k, vol, gold, kind)


## Art mit dem größten Volumen in out_kv.
func out_kind() -> int:
	var best := 0
	for i in 3:
		if out_kv[i] > out_kv[best]:
			best = i
	return best


# --- Änderungen, Farbe, Warteschlange ---------------------------------------------------------------------------

func _changed(k: int, lowered: bool) -> void:
	h[k] = nat[k] + loose[k]
	_vis(k)
	_mark_tile(k)
	_push(k)
	if lowered:
		for d in 8:
			_push(k + _offs[d])


func _vis(k: int) -> void:
	var v := skind[k]
	if loose[k] > 0.04:
		v = LOOSE_VK[lkind[k]]
	elif nat[k] < nat0[k] - 0.03:
		if nat[k] <= base[k] + 0.02:
			v = VK.FELS_HELL
		elif nat[k] <= pay[k]:
			v = VK.KIES
		else:
			v = VK.ABRAUM
	vk[k] = v


func _mark_tile(k: int) -> void:
	var i := k % NP
	var j := k / NP
	var ti := mini(i / TILE, TILES - 1)
	var tj := mini(j / TILE, TILES - 1)
	_mark(ti, tj)
	var ei := i % TILE == 0 and i > 0 and i < N
	var ej := j % TILE == 0 and j > 0 and j < N
	if ei:
		_mark(ti - 1, tj)
	if ej:
		_mark(ti, tj - 1)
	if ei and ej:
		_mark(ti - 1, tj - 1)


func _mark(ti: int, tj: int) -> void:
	var t := tj * TILES + ti
	if tile_dirty[t] == 0:
		tile_dirty[t] = 1
		dirty_count += 1


func _push(k: int) -> void:
	if _inq[k] != 0 or _qn >= QCAP:
		return
	var i := k % NP
	var j := k / NP
	if i < 1 or j < 1 or i > N - 1 or j > N - 1:
		return
	_inq[k] = 1
	_q[(_qh + _qn) % QCAP] = k
	_qn += 1


func pending() -> int:
	return _qn


## Zurück zum unberührten Gelände (neues Spiel; vor dem Laden eines Spielstands).
func reset() -> void:
	for k in nat.size():
		nat[k] = nat0[k]
		loose[k] = 0.0
		lgold[k] = 0.0
		lkind[k] = 0
		h[k] = nat[k]
		_vis(k)
	_qh = 0
	_qn = 0
	_inq.fill(0)
	tile_dirty.fill(1)
	dirty_count = TILES * TILES
	owned.fill(0)
	owned[1] = 1


## Rutschen: bis zu budget Punkte aus der Warteschlange prüfen.
func slump_step(budget: int = SLUMP_BUDGET) -> int:
	var done := 0
	while _qn > 0 and done < budget:
		var k := _q[_qh]
		_qh = (_qh + 1) % QCAP
		_qn -= 1
		_inq[k] = 0
		done += 1
		_slump(k)
	return done


## Alles ausrutschen lassen (Tests, Laden).
func settle(max_points: int = 2000000) -> void:
	var n := 0
	while _qn > 0 and n < max_points:
		n += slump_step(4096)


func _slump(k: int) -> void:
	var hk := h[k]
	var nk := nat[k]
	# 1) Gewachsener Boden: Überhang bricht nach (nicht Fels)
	if nk > base[k] + 0.01:
		var worst := 0.0
		for d in 8:
			var e := nk - h[k + _offs[d]] - (DH_NAT if d < 4 else DH_NAT_D)
			if e > worst:
				worst = e
		if worst > 0.002:
			var x := minf(worst * 0.5 + 0.01, nk - base[k])
			var lo := nk - x
			var g := _pay_gold(k, lo, nk)
			var kies := maxf(0.0, minf(nk, pay[k]) - maxf(lo, base[k]))
			var kind := GGDefs.Kind.KIES if kies > x * 0.5 else GGDefs.Kind.ABRAUM
			nat[k] = lo
			if x >= loose[k]:
				lkind[k] = kind
			loose[k] += x
			lgold[k] += g
			hk = nat[k] + loose[k]
			h[k] = hk
	# 2) Lose Masse rutscht ab
	var l := loose[k]
	if l <= 1e-5:
		if h[k] != hk:
			h[k] = hk
		return
	var sum := 0.0
	var cnt := 0
	for d in 8:
		var e := hk - h[k + _offs[d]] - (DH_LOOSE if d < 4 else DH_LOOSE_D)
		if e > 0.0005:
			_ex[d] = e
			sum += e
			cnt += 1
		else:
			_ex[d] = 0.0
	if cnt == 0:
		_vis(k)
		_mark_tile(k)
		return
	var move := minf(l, sum / float(cnt + 1))
	var gpt := lgold[k] / l
	var kind_k := lkind[k]
	for d in 8:
		var e := _ex[d]
		if e <= 0.0:
			continue
		var nb := k + _offs[d]
		var m := move * e / sum
		if m >= loose[nb]:
			lkind[nb] = kind_k
		loose[nb] += m
		lgold[nb] += m * gpt
		_changed(nb, false)
	loose[k] = l - move
	lgold[k] = maxf(0.0, lgold[k] - move * gpt)
	if loose[k] < 1e-5:
		loose[k] = 0.0
		lgold[k] = 0.0
	slump_moves += 1
	_changed(k, true)


# --- Bilanz und Spielstand -----------------------------------------------------------------------------------

## Summe der losen Masse (m³) und ihres Golds (g) im Rechteck (Weltkoordinaten) – für Tests und Anzeige.
func loose_sum(rect: Rect2) -> Vector2:
	var i0 := clampi(int((rect.position.x - X0) / RES), 0, N)
	var j0 := clampi(int((rect.position.y - Z0) / RES), 0, N)
	var i1 := clampi(int((rect.end.x - X0) / RES), 0, N)
	var j1 := clampi(int((rect.end.y - Z0) / RES), 0, N)
	var v := 0.0
	var g := 0.0
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * NP + i
			v += loose[k]
			g += lgold[k]
	return Vector2(v * AREA, g)


## Volumen des gewachsenen Bodens, das seit dem Anfang fehlt (m³), im Rechteck.
func dug_sum(rect: Rect2) -> float:
	var i0 := clampi(int((rect.position.x - X0) / RES), 0, N)
	var j0 := clampi(int((rect.position.y - Z0) / RES), 0, N)
	var i1 := clampi(int((rect.end.x - X0) / RES), 0, N)
	var j1 := clampi(int((rect.end.y - Z0) / RES), 0, N)
	var v := 0.0
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * NP + i
			v += nat0[k] - nat[k]
	return v * AREA


## Gold, das noch im gewachsenen Goldkies steckt (g), im Rechteck.
func native_gold(rect: Rect2) -> float:
	var i0 := clampi(int((rect.position.x - X0) / RES), 0, N)
	var j0 := clampi(int((rect.position.y - Z0) / RES), 0, N)
	var i1 := clampi(int((rect.end.x - X0) / RES), 0, N)
	var j1 := clampi(int((rect.end.y - Z0) / RES), 0, N)
	var g := 0.0
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * NP + i
			g += _pay_gold(k, base[k], nat[k])
	return g


## Veränderungen gegenüber der erzeugten Karte (komprimiert).
func to_bytes() -> PackedByteArray:
	var dn := PackedFloat32Array()
	dn.resize(NP * NP)
	for k in NP * NP:
		dn[k] = nat0[k] - nat[k]
	var raw := PackedByteArray()
	raw.append_array(dn.to_byte_array())
	raw.append_array(loose.to_byte_array())
	raw.append_array(lgold.to_byte_array())
	raw.append_array(lkind)
	var out := PackedByteArray("GGT1".to_ascii_buffer())
	out.append_array(PackedInt32Array([raw.size()]).to_byte_array())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## Gegenstück zu to_bytes(); false, wenn die Daten nicht passen (dann bleibt das Gelände unverändert).
func from_bytes(data: PackedByteArray) -> bool:
	if data.size() < 8 or data.slice(0, 4).get_string_from_ascii() != "GGT1":
		return false
	var head := data.slice(4, 8)
	var size := head.decode_s32(0)
	var count := NP * NP
	if size != count * 13:
		return false
	var raw := data.slice(8).decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size:
		return false
	var dn := raw.slice(0, count * 4).to_float32_array()
	var lo := raw.slice(count * 4, count * 8).to_float32_array()
	var lg := raw.slice(count * 8, count * 12).to_float32_array()
	var lk := raw.slice(count * 12, count * 13)
	if dn.size() != count or lo.size() != count or lg.size() != count:
		return false
	for k in count:
		var d := clampf(dn[k], 0.0, nat0[k] - base[k])
		nat[k] = nat0[k] - d
		loose[k] = maxf(0.0, lo[k]) if is_finite(lo[k]) else 0.0
		lgold[k] = maxf(0.0, lg[k]) if is_finite(lg[k]) else 0.0
		lkind[k] = mini(lk[k], 2)
		h[k] = nat[k] + loose[k]
		_vis(k)
	tile_dirty.fill(1)
	dirty_count = TILES * TILES
	return true
