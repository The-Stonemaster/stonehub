class_name GGHeap
extends RefCounted
## Haufen in einer Kippmulde: kleines Höhenfeld (Zellen cell × cell) über dem Muldenboden.
## Was hineinfällt, landet in der Zelle darunter und rutscht nach Böschungswinkel; über die Bordwände quillt nur,
## was höher als die Wand liegt (dieses Material fällt als Teilchen herunter). Beim Kippen rutscht der Haufen zum
## offenen Ende und fließt dort aus – umso schneller, je steiler die Mulde steht.
##
## Lokale Lage: Boden der Mulde bei y = 0, Mitte bei x = z = 0, Breite w (x), Länge l (z). Das offene Ende liegt
## bei z = +l/2 (tail_dir = +1, Hinterkipper) oder bei z = −l/2 (tail_dir = −1, Vorderkipper).

const SLIDE_ANGLE := 0.36       ## ab ca. 21° rutscht Kies auf Stahl
const DI: Array[int] = [1, -1, 0, 0]
const DJ: Array[int] = [0, 0, 1, -1]
const FLOW_RATE := 2.6          ## Anteil je Sekunde und Radiant über dem Rutschwinkel

var nx := 1
var nz := 1
var cell := 0.25
var w := 1.0
var l := 1.0
var wall := 0.6
var tail_wall := 0.35
var tail_dir := 1
var cap := 1.0
var hh := PackedFloat32Array()
var gg := PackedFloat32Array()
var kk := PackedByteArray()
var vol := 0.0
var gold := 0.0
var com := Vector3.ZERO
var dirty := false
var spill: Array = []           ## [lokale Lage, Volumen, Gold, Art] – vom Fahrzeug als Teilchen ausgegeben
var _q := PackedInt32Array()
var _inq := PackedByteArray()


func setup(size: Vector3, cell_size: float, tail: int, capacity: float) -> void:
	cell = cell_size
	w = size.x
	l = size.z
	wall = size.y
	tail_wall = size.y * 0.55
	tail_dir = tail
	cap = capacity
	nx = maxi(2, int(roundf(w / cell)))
	nz = maxi(2, int(roundf(l / cell)))
	hh.resize(nx * nz)
	gg.resize(nx * nz)
	kk.resize(nx * nz)
	_inq.resize(nx * nz)
	clear()


func clear() -> void:
	hh.fill(0.0)
	gg.fill(0.0)
	kk.fill(0)
	_inq.fill(0)
	_q.clear()
	vol = 0.0
	gold = 0.0
	com = Vector3.ZERO
	dirty = true


func cell_area() -> float:
	return (w / nx) * (l / nz)


func _cell_of(lp: Vector3) -> int:
	var i := clampi(int((lp.x + w * 0.5) / w * nx), 0, nx - 1)
	var j := clampi(int((lp.z + l * 0.5) / l * nz), 0, nz - 1)
	return j * nx + i


func cell_center(c: int) -> Vector3:
	var i := c % nx
	var j := c / nx
	return Vector3(-w * 0.5 + (i + 0.5) * w / nx, hh[c], -l * 0.5 + (j + 0.5) * l / nz)


func surface_at(lp: Vector3) -> float:
	return hh[_cell_of(lp)]


func contains_xz(lp: Vector3, margin := 0.0) -> bool:
	return absf(lp.x) <= w * 0.5 + margin and absf(lp.z) <= l * 0.5 + margin


func add(lp: Vector3, v: float, g: float, k: int) -> void:
	var c := _cell_of(lp)
	var t := v / cell_area()
	if t >= hh[c]:
		kk[c] = k
	hh[c] += t
	gg[c] += g
	vol += v
	gold += g
	_push(c)
	dirty = true


## Menge gleichmäßig über die ganze Mulde verteilen (Laden eines Spielstands).
func add_spread(v: float, g: float, k: int) -> void:
	var n := nx * nz
	for c in n:
		add(cell_center(c), v / n, g / n, k)
	slump(n * 4)


func _push(c: int) -> void:
	if _inq[c] == 0:
		_inq[c] = 1
		_q.append(c)


## Rutschen innerhalb der Mulde (wie im Gelände), Überquellen über die Wände in spill.
func slump(budget := 160) -> void:
	var done := 0
	var dh_x := 0.75 * w / nx
	var dh_z := 0.75 * l / nz
	var ca := cell_area()
	while not _q.is_empty() and done < budget:
		var c: int = _q[_q.size() - 1]
		_q.remove_at(_q.size() - 1)
		_inq[c] = 0
		done += 1
		var i := c % nx
		var j := c / nx
		var hc := hh[c]
		if hc <= 1e-5:
			continue
		# Überquellen: höher als die Wand am Rand
		var lim := wall
		var edge := i == 0 or i == nx - 1 or j == 0 or j == nz - 1
		if edge:
			if (tail_dir > 0 and j == nz - 1) or (tail_dir < 0 and j == 0):
				lim = tail_wall
			if hc > lim + 0.02:
				var ex := hc - lim
				var gpt := gg[c] / hc
				hh[c] = lim
				gg[c] -= ex * gpt
				var out := cell_center(c)
				out.y = lim
				spill.append([out, ex * ca, ex * gpt, kk[c]])
				vol -= ex * ca
				gold -= ex * gpt
				hc = lim
				dirty = true
		var sum := 0.0
		var nb: Array[int] = []
		var ex_l: Array[float] = []
		for d in 4:
			var ni := i + DI[d]
			var nj := j + DJ[d]
			if ni < 0 or nj < 0 or ni >= nx or nj >= nz:
				continue
			var n := nj * nx + ni
			var e := hc - hh[n] - (dh_x if d < 2 else dh_z)
			if e > 0.002:
				nb.append(n)
				ex_l.append(e)
				sum += e
		if nb.is_empty():
			continue
		var move := minf(hc, sum / float(nb.size() + 1))
		var gpt2 := gg[c] / hc
		for q in nb.size():
			var n := nb[q]
			var m := move * ex_l[q] / sum
			if m >= hh[n]:
				kk[n] = kk[c]
			hh[n] += m
			gg[n] += m * gpt2
			_push(n)
		hh[c] = hc - move
		gg[c] = maxf(0.0, gg[c] - move * gpt2)
		_push(c)
		dirty = true


func busy() -> bool:
	return not _q.is_empty()


## Beim Kippen (Winkel angle in rad): Material rutscht zum offenen Ende und fließt aus.
## Rückgabe: [Volumen, Gold, Art] des ausgeflossenen Materials in diesem Schritt.
func tip_flow(angle: float, dt: float) -> Array:
	var f := clampf((angle - SLIDE_ANGLE) * FLOW_RATE * dt, 0.0, 0.6)
	if f <= 0.0 or vol <= 1e-6:
		return [0.0, 0.0, 0]
	var ca := cell_area()
	var out_v := 0.0
	var out_g := 0.0
	var kinds := [0.0, 0.0, 0.0]
	# Reihen vom offenen Ende her abarbeiten (jede Menge wandert je Schritt höchstens eine Reihe)
	for r in nz:
		var j := nz - 1 - r if tail_dir > 0 else r
		var j_next := j + tail_dir
		for i in nx:
			var c := j * nx + i
			var hc := hh[c]
			if hc <= 1e-6:
				continue
			var m := hc * f
			var gm := gg[c] * f
			hh[c] = hc - m
			gg[c] -= gm
			if j_next < 0 or j_next >= nz:
				out_v += m * ca
				out_g += gm
				kinds[kk[c]] += m
			else:
				var n := j_next * nx + i
				if m >= hh[n]:
					kk[n] = kk[c]
				hh[n] += m
				gg[n] += gm
	vol = maxf(0.0, vol - out_v)
	gold = maxf(0.0, gold - out_g)
	if vol < 1e-4:
		clear()
	dirty = true
	var best := 0
	for k in 3:
		if kinds[k] > kinds[best]:
			best = k
	return [out_v, out_g, best]


## Schwerpunkt der Ladung (lokal) neu berechnen.
func update_com() -> void:
	var ca := cell_area()
	var sm := Vector3.ZERO
	var tot := 0.0
	for c in nx * nz:
		var v := hh[c]
		if v <= 0.0:
			continue
		var p := cell_center(c)
		p.y = v * 0.5
		sm += p * v
		tot += v
	com = sm / tot if tot > 1e-6 else Vector3.ZERO
	vol = tot * ca


## Art mit dem meisten Volumen.
func main_kind() -> int:
	var kinds := [0.0, 0.0, 0.0]
	for c in nx * nz:
		kinds[kk[c]] += hh[c]
	var best := 0
	for k in 3:
		if kinds[k] > kinds[best]:
			best = k
	return best


# --- Darstellung --------------------------------------------------------------------------------------------

## Oberfläche des Haufens als Mesh (Ecken über den Zellgrenzen, Höhe aus den Nachbarzellen).
func build_mesh(mesh: ArrayMesh) -> void:
	mesh.clear_surfaces()
	if vol <= 1e-4:
		return
	var m := GGMesh.new()
	var vx := nx + 1
	var vz := nz + 1
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	pts.resize(vx * vz)
	cols.resize(vx * vz)
	for j in vz:
		for i in vx:
			var s := 0.0
			var n := 0
			var kind := 0
			for dj in [-1, 0]:
				for di in [-1, 0]:
					var ci: int = i + di
					var cj: int = j + dj
					if ci < 0 or cj < 0 or ci >= nx or cj >= nz:
						continue
					s += hh[cj * nx + ci]
					n += 1
					kind = kk[cj * nx + ci]
			var hv := s / maxf(n, 1)
			var edge := i == 0 or j == 0 or i == nx or j == nz
			if edge:
				hv = minf(hv, wall) * 0.92
			pts[j * vx + i] = Vector3(-w * 0.5 + i * w / nx, maxf(hv, 0.005) - (0.03 if hv < 0.01 else 0.0), -l * 0.5 + j * l / nz)
			cols[j * vx + i] = GGFlow.KIND_COL[kind].lerp(Color(1, 1, 1), 0.0) * (0.92 + 0.16 * fposmod(sin(i * 12.9 + j * 78.2) * 437.5, 1.0))
	for j in nz:
		for i in nx:
			var a := pts[j * vx + i]
			var b := pts[j * vx + i + 1]
			var c := pts[(j + 1) * vx + i + 1]
			var d := pts[(j + 1) * vx + i]
			var ca := cols[j * vx + i]
			m.ftri(a, d, c, ca)
			m.ftri(a, c, b, ca)
	m.commit(mesh)
