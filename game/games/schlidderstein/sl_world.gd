class_name SLWorld
extends RefCounted
## Befahrbare Welt (Strecke oder Insel): ein Höhenraster, vier Abstandsfelder für die Beläge, zusätzliche Decks
## (Parkhaus, Rampen) und Hindernisse. Optik und Physik lesen dieselben Raster – was man sieht, ist, was man fährt.
## Läuft ohne Szenenknoten und lässt sich in einem Hintergrundfaden bauen.
##
## Abstandsfelder: Meter bis zum Rand des Belags, innen negativ. Kanäle: Schotter, Beton, Pflaster, Asphalt.

enum Surf { ASPHALT, CONCRETE, COBBLE, GRAVEL, DIRT, GRASS, SAND, WATER }
enum Ch { GRAVEL, CONCRETE, COBBLE, ASPHALT }

const SURF_MU: Array[float] = [1.0, 0.95, 0.85, 0.65, 0.6, 0.5, 0.48, 0.3]
const SURF_SOFT: Array[float] = [1.0, 1.0, 1.1, 1.9, 1.9, 1.7, 2.0, 2.0]    ## weicher Schlupfaufbau
const SURF_ROLL: Array[float] = [0.012, 0.012, 0.018, 0.03, 0.035, 0.04, 0.07, 0.4]
const SURF_NAME: Array[String] = ["Asphalt", "Beton", "Pflaster", "Schotter", "Erde", "Gras", "Sand", "Wasser"]
const CH_SURF: Array[int] = [Surf.GRAVEL, Surf.CONCRETE, Surf.COBBLE, Surf.ASPHALT]
const FAR := 8.0             ## Abstandsfelder sind auf ±8 m begrenzt
const HASH := 16.0

var id := ""
var title := ""
var size := 700.0            ## Kantenlänge in m, Mitte bei (0, 0)
var cell := 2.0
var n := 351                 ## Rasterpunkte je Kante
var heights := PackedFloat32Array()
var sdf: Array[PackedFloat32Array] = []
var nat := PackedByteArray()     ## Naturboden je Punkt (GRASS, DIRT, SAND)
var sea := -INF              ## Meeresspiegel (−INF = kein Meer)
var night := false
var paths: Array[SLPath] = []
var main_path: SLPath        ## Rundkurs für Zurücksetzen und Bot
var spawn := Vector3.ZERO
var spawn_yaw := 0.0
var needs_track := false     ## Verlassen der Fahrbahn bricht die Serie ab
var props: Array = []        ## {"kind", "p", "yaw", "s", "c"} – Deko für die Darstellung
var solids: Array = []       ## Bauten für die Darstellung {"kind", …}
var decks: Array = []        ## {"kind": "rect"/"helix", …}
var walls: Array = []        ## Hindernisse, siehe _add
var _w := PackedFloat32Array()
var _hs := PackedFloat32Array()
var _e := PackedFloat32Array()
var _hash := {}


func init_grid(p_size: float, p_cell: float) -> void:
	size = p_size
	cell = p_cell
	n = int(size / cell) + 1
	size = (n - 1) * cell
	var m := n * n
	heights.resize(m)
	nat.resize(m)
	nat.fill(Surf.GRASS)
	_w.resize(m)
	_hs.resize(m)
	_e.resize(m)
	_e.fill(1000.0)
	sdf.clear()
	for c in 4:
		var a := PackedFloat32Array()
		a.resize(m)
		a.fill(FAR)
		sdf.append(a)


# --- Beläge einprägen --------------------------------------------------------------------------------

func _stamp(k: int, e: float, h: float, ch: int, band: float) -> void:
	if e > band:
		return
	var o := maxf(e, 0.0) + 0.35
	var w := 1.0 / (o * o * o * o)
	_w[k] += w
	_hs[k] += w * h
	if e < _e[k]:
		_e[k] = e
	if ch >= 0 and e < sdf[ch][k]:
		sdf[ch][k] = maxf(e, -FAR)


## Straße samt Böschung (band = Breite des Übergangs ins Gelände).
func stamp_path(p: SLPath, ch: int, band := 16.0) -> void:
	var o := size / 2.0
	var cnt := p.size()
	var stride := maxi(1, int(cell / SLPath.STEP))
	var i := 0
	var last := cnt if p.closed else cnt - 1
	while i < last:
		var a := p.P[i]
		var j := mini(i + stride, last)
		var b := p.P[p._i(j)]
		i = j
		var r := p.hw + band
		var x0 := maxi(0, int(ceilf((minf(a.x, b.x) - r + o) / cell)))
		var x1 := mini(n - 1, int((maxf(a.x, b.x) + r + o) / cell))
		var z0 := maxi(0, int(ceilf((minf(a.z, b.z) - r + o) / cell)))
		var z1 := mini(n - 1, int((maxf(a.z, b.z) + r + o) / cell))
		var dx := b.x - a.x
		var dz := b.z - a.z
		var l2 := maxf(dx * dx + dz * dz, 0.0001)
		for z in range(z0, z1 + 1):
			var pz := z * cell - o - a.z
			for x in range(x0, x1 + 1):
				var px := x * cell - o - a.x
				var t := clampf((px * dx + pz * dz) / l2, 0.0, 1.0)
				var qx := px - dx * t
				var qz := pz - dz * t
				var e := sqrt(qx * qx + qz * qz) - p.hw
				if e < band:
					_stamp(z * n + x, e, a.y + (b.y - a.y) * t, ch, band)


## Rechteckige Fläche (Parkplatz, Flugfeld, Hafen).
func stamp_rect(c: Vector3, half: Vector2, yaw: float, ch: int, band := 14.0) -> void:
	var o := size / 2.0
	var r := half.length() + band
	var ca := cos(yaw)
	var sa := sin(yaw)
	for z in range(maxi(0, int((c.z - r + o) / cell)), mini(n - 1, int((c.z + r + o) / cell) + 1) + 1):
		for x in range(maxi(0, int((c.x - r + o) / cell)), mini(n - 1, int((c.x + r + o) / cell) + 1) + 1):
			var px := x * cell - o - c.x
			var pz := z * cell - o - c.z
			var lx := absf(px * ca - pz * sa) - half.x
			var lz := absf(px * sa + pz * ca) - half.y
			var e := Vector2(maxf(lx, 0.0), maxf(lz, 0.0)).length() + minf(maxf(lx, lz), 0.0)
			_stamp(z * n + x, e, c.y, ch, band)


func stamp_disc(c: Vector3, radius: float, ch: int, band := 14.0) -> void:
	var o := size / 2.0
	var r := radius + band
	for z in range(maxi(0, int((c.z - r + o) / cell)), mini(n - 1, int((c.z + r + o) / cell) + 1) + 1):
		for x in range(maxi(0, int((c.x - r + o) / cell)), mini(n - 1, int((c.x + r + o) / cell) + 1) + 1):
			var e := Vector2(x * cell - o - c.x, z * cell - o - c.z).length() - radius
			_stamp(z * n + x, e, c.y, ch, band)


## Grasinsel in einem Belag (Mitte eines Kreisverkehrs).
func cut_disc(c: Vector3, radius: float) -> void:
	var o := size / 2.0
	var r := radius + FAR
	for z in range(maxi(0, int((c.z - r + o) / cell)), mini(n - 1, int((c.z + r + o) / cell) + 1) + 1):
		for x in range(maxi(0, int((c.x - r + o) / cell)), mini(n - 1, int((c.x + r + o) / cell) + 1) + 1):
			var e := radius - Vector2(x * cell - o - c.x, z * cell - o - c.z).length()
			for ch in 4:
				sdf[ch][z * n + x] = maxf(sdf[ch][z * n + x], clampf(e, -FAR, FAR))


## Alles Eingeprägte ins Gelände übernehmen (nach allen stamp_…-Aufrufen).
func finish_stamps(flat := 2.2, band := 14.0) -> void:
	for k in n * n:
		if _w[k] <= 0.0:
			continue
		var h := _hs[k] / _w[k]
		var t := clampf((_e[k] - flat) / (band - flat), 0.0, 1.0)
		t = t * t * (3.0 - 2.0 * t)
		heights[k] = lerpf(h, heights[k], t)


func free_build_data() -> void:
	_w = PackedFloat32Array()
	_hs = PackedFloat32Array()


## Abstand zum nächsten befestigten Belag (für Bewuchs; nur während des Bauens und danach grob nutzbar).
func paved_dist(x: float, z: float) -> float:
	var o := size / 2.0
	var ix := clampi(roundi((x + o) / cell), 0, n - 1)
	var iz := clampi(roundi((z + o) / cell), 0, n - 1)
	return _e[iz * n + ix]


# --- Abfragen ----------------------------------------------------------------------------------------

## Höhe des Geländes (ohne Decks), genau auf den sichtbaren Dreiecken.
func terrain_h(x: float, z: float) -> float:
	return _terrain(x, z).x


func _terrain(x: float, z: float) -> Vector4:
	var fx := clampf((x + size * 0.5) / cell, 0.0, n - 1.001)
	var fz := clampf((z + size * 0.5) / cell, 0.0, n - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	fx -= ix
	fz -= iz
	var k := iz * n + ix
	var h10 := heights[k + 1]
	var h01 := heights[k + n]
	var gx: float
	var gz: float
	var h: float
	# Diagonale von (1,0) nach (0,1)
	if fx + fz <= 1.0:
		var h00 := heights[k]
		gx = h10 - h00
		gz = h01 - h00
		h = h00 + gx * fx + gz * fz
	else:
		var h11 := heights[k + n + 1]
		gx = h11 - h01
		gz = h11 - h10
		h = h11 - gx * (1.0 - fx) - gz * (1.0 - fz)
	gx /= cell
	gz /= cell
	var l := 1.0 / sqrt(gx * gx + gz * gz + 1.0)
	return Vector4(h, -gx * l, l, -gz * l)


## Boden unter (x, z): höchste Fläche, die nicht über ymax liegt. Rückgabe (Höhe, Normale).
func ground(x: float, z: float, ymax: float) -> Vector4:
	var g := _terrain(x, z)
	for d: Dictionary in decks:
		var c: Vector3 = d["c"]
		var dx := x - c.x
		var dz := z - c.z
		if absf(dx) > float(d["r"]) or absf(dz) > float(d["r"]):
			continue
		if d["kind"] == "rect":
			var ca: float = d["ca"]
			var sa: float = d["sa"]
			var lx := dx * ca - dz * sa
			var lz := dx * sa + dz * ca
			if absf(lx) > float(d["hx"]) or absf(lz) > float(d["hz"]):
				continue
			var slope: float = d["slope"]
			var h := c.y + lz * slope
			if h > g.x and h <= ymax:
				var l := 1.0 / sqrt(1.0 + slope * slope)
				g = Vector4(h, -slope * sa * l, l, -slope * ca * l)
		else:
			# Wendel: Winkel ab a0, je Umdrehung „rise“ höher
			var rr := sqrt(dx * dx + dz * dz)
			if rr < float(d["r0"]) or rr > float(d["r1"]):
				continue
			# Auf dem Achtel links und rechts der Ausfahrt liegt die Wendel waagrecht
			var turn := fposmod(atan2(dz, dx) - float(d["a0"]), TAU) / TAU
			var a := clampf((turn - 0.125) / 0.75, 0.0, 1.0)
			var ramp := turn > 0.125 and turn < 0.875
			var rise: float = d["rise"]
			var turns: float = d["turns"]
			var lap := 0.0
			while lap + a <= turns + 0.001:
				var h := c.y + (lap + a) * rise
				if h > g.x and h <= ymax:
					var sl := rise / (TAU * rr * 0.75) if ramp else 0.0
					var l := 1.0 / sqrt(1.0 + sl * sl)
					g = Vector4(h, dz / rr * sl * l, l, -dx / rr * sl * l)
				lap += 1.0
	return g


## Belag an (x, z); h = Höhe des Bodens dort (auf Decks immer Beton).
func surface(x: float, z: float, h: float) -> int:
	if not decks.is_empty() and h > terrain_h(x, z) + 0.05:
		return Surf.CONCRETE
	if h < sea - 0.1:
		return Surf.WATER
	var fx := clampf((x + size * 0.5) / cell, 0.0, n - 1.001)
	var fz := clampf((z + size * 0.5) / cell, 0.0, n - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	fx -= ix
	fz -= iz
	var k := iz * n + ix
	var a := (1.0 - fx) * (1.0 - fz)
	var b := fx * (1.0 - fz)
	var c := (1.0 - fx) * fz
	var e := fx * fz
	for ch: int in [3, 2, 1, 0]:
		var s := sdf[ch]
		if s[k] * a + s[k + 1] * b + s[k + n] * c + s[k + n + 1] * e < 0.0:
			return CH_SURF[ch]
	return nat[(iz + roundi(fz)) * n + ix + roundi(fx)]


static func is_paved(s: int) -> bool:
	return s <= Surf.GRAVEL


# --- Hindernisse -------------------------------------------------------------------------------------

func _add(w: Array, x0: float, z0: float, x1: float, z1: float) -> void:
	var i := walls.size()
	walls.append(w)
	for cx in range(floori((x0 - 3.2) / HASH), floori((x1 + 3.2) / HASH) + 1):
		for cz in range(floori((z0 - 3.2) / HASH), floori((z1 + 3.2) / HASH) + 1):
			var key := cx * 4096 + cz
			if not _hash.has(key):
				_hash[key] = []
			_hash[key].append(i)


## Quader: Mitte (y = Mitte), halbe Maße, Gierwinkel.
func add_box(c: Vector3, half: Vector3, yaw := 0.0, art := "wand") -> void:
	var r := Vector2(half.x, half.z).length()
	_add([0, Vector2(c.x, c.z), Vector2(cos(yaw), -sin(yaw)), Vector2(sin(yaw), cos(yaw)), half.x, half.z,
		c.y - half.y, c.y + half.y, art], c.x - r, c.z - r, c.x + r, c.z + r)


## Dünne Wand (Leitplanke, Mauer) von a nach b.
func add_rail(a: Vector3, b: Vector3, h := 0.9, art := "planke") -> void:
	var t := Vector2(b.x - a.x, b.z - a.z)
	var l := t.length()
	if l < 0.05:
		return
	t /= l
	_add([1, Vector2(a.x, a.z), t, Vector2(-t.y, t.x), l, 0.12, minf(a.y, b.y) - 0.5, maxf(a.y, b.y) + h, art],
		minf(a.x, b.x), minf(a.z, b.z), maxf(a.x, b.x), maxf(a.z, b.z))


func add_post(p: Vector3, r: float, h: float, art := "pfosten") -> void:
	_add([2, Vector2(p.x, p.z), Vector2.ZERO, Vector2.ZERO, r, 0.0, p.y - 1.0, p.y + h, art], p.x - r, p.z - r, p.x + r, p.z + r)


## Berührungen der Karosserie: [Normale, Eindringtiefe, Stelle relativ zum Schwerpunkt, Art].
func hits(pos: Vector3, basis: Basis, half: Vector3) -> Array:
	var out := []
	var key := floori(pos.x / HASH) * 4096 + floori(pos.z / HASH)
	if not _hash.has(key):
		return out
	var c := Vector2(pos.x, pos.z)
	var ax := Vector2(basis.x.x, basis.x.z).normalized()
	var az := Vector2(-ax.y, ax.x)
	var hx := half.x
	var hz := half.z
	var y0 := pos.y - 0.25
	var y1 := pos.y + 0.7
	for i: int in _hash[key]:
		var w: Array = walls[i]
		if y1 < w[6] or y0 > w[7]:
			continue
		var wc: Vector2 = w[1]
		var kind: int = w[0]
		if kind == 2:
			var dl := c - wc
			var lx := clampf(-dl.dot(ax), -hx, hx)
			var lz := clampf(-dl.dot(az), -hz, hz)
			var q := c + ax * lx + az * lz
			var dq := q - wc
			var dist := dq.length()
			var rad: float = w[4]
			if dist < rad:
				var nn := dq / dist if dist > 0.01 else dl.normalized()
				out.append([Vector3(nn.x, 0, nn.y), rad - dist, Vector3(q.x - c.x, -0.05, q.y - c.y), w[8]])
			continue
		var u: Vector2 = w[2]
		var v: Vector2 = w[3]
		var rel := c - wc
		if kind == 1:
			var t := rel.dot(u)
			var ln: float = w[4]
			var s := rel.dot(v)
			var sup := hx * absf(ax.dot(v)) + hz * absf(az.dot(v))
			var pen := sup + 0.12 - absf(s)
			if pen <= 0.0 or pen > 1.6:
				continue
			var ext := hx * absf(ax.dot(u)) + hz * absf(az.dot(u))
			if t < -ext or t > ln + ext:
				continue
			var nn := v * (1.0 if s >= 0.0 else -1.0)
			var cx := -clampf(ax.dot(nn) * 6.0, -1.0, 1.0) * hx
			var cz := -clampf(az.dot(nn) * 6.0, -1.0, 1.0) * hz
			var r := ax * cx + az * cz
			var tc := t + r.dot(u)
			if tc < -0.3 or tc > ln + 0.3:
				# Kontaktstelle liegt neben dem Stück – das Nachbarstück ist zuständig, außer am Ende der Wand
				if t < 0.0 or t > ln:
					continue
				r += u * (clampf(tc, 0.0, ln) - tc)
			out.append([Vector3(nn.x, 0, nn.y), pen, Vector3(r.x, -0.05, r.y), w[8]])
			continue
		# Quader gegen Quader (trennende Achsen)
		var bx: float = w[4]
		var bz: float = w[5]
		var best := INF
		var bn := Vector2.ZERO
		var sep := false
		for axis: Vector2 in [ax, az, u, v]:
			var s := rel.dot(axis)
			var o := hx * absf(ax.dot(axis)) + hz * absf(az.dot(axis)) + bx * absf(u.dot(axis)) + bz * absf(v.dot(axis)) - absf(s)
			if o <= 0.0:
				sep = true
				break
			if o < best:
				best = o
				bn = axis * (1.0 if s >= 0.0 else -1.0)
		if sep:
			continue
		var sum := Vector2.ZERO
		var cnt := 0
		for k in 4:
			var q := c + ax * (hx if k & 1 else -hx) + az * (hz if k & 2 else -hz)
			var ql := q - wc
			if absf(ql.dot(u)) <= bx + 0.02 and absf(ql.dot(v)) <= bz + 0.02:
				sum += q
				cnt += 1
			var qb := wc + u * (bx if k & 1 else -bx) + v * (bz if k & 2 else -bz)
			var qc := qb - c
			if absf(qc.dot(ax)) <= hx + 0.02 and absf(qc.dot(az)) <= hz + 0.02:
				sum += qb
				cnt += 1
		var at := sum / cnt - c if cnt > 0 else -bn * minf(hx, hz)
		out.append([Vector3(bn.x, 0, bn.y), minf(best, 0.6), Vector3(at.x, -0.05, at.y), w[8]])
	return out


## Ist der Punkt frei von Hindernissen (für Marker, Steine, Tests)?
func is_free(p: Vector3, r := 1.0) -> bool:
	return hits(p + Vector3(0, 0.4, 0), Basis.IDENTITY, Vector3(r, 0.5, r)).is_empty()


## Einfache Ebene für Tests und das Titelbild.
static func flat_world(p_size := 400.0, ch := Ch.ASPHALT) -> SLWorld:
	var w := SLWorld.new()
	w.init_grid(p_size, 4.0)
	w.sdf[ch].fill(-FAR)
	return w
