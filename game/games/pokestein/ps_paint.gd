class_name PSPaint
extends RefCounted
## Kleiner Maler für Pixel-Wesen: Formen in einem 64er-Raster (Ellipsen, sich verjüngende Gliedmaßen,
## Vielecke) werden mit Normalen gefüllt und danach in Bändern schattiert (Licht von oben links),
## mit Farbverschiebung (Schatten Richtung Blau/Violett, Lichter Richtung Gelb), Trennlinien zwischen
## überlappenden Teilen und einem dunklen Umriss. Dieselben Befehle ergeben in Maßstab 0,5 ein Symbol.
##
## Modi je Form:
##   NEW   eigene Gruppe (Trennlinie zu Teilen davor)      JOIN  gehört zur vorigen Gruppe
##   PAINT nur umfärben, Normale bleiben (Muster, Flecken)  SOFT  eigene Gruppe ohne Trennlinie

enum { NEW, JOIN, PAINT, SOFT }

const L := Vector3(-0.52, -0.70, 0.49)

var size := 64
var s := 1.0
var cid := PackedInt32Array()
var nxs := PackedFloat32Array()
var nys := PackedFloat32Array()
var grp := PackedInt32Array()
var raw := PackedColorArray()
var has_raw := PackedByteArray()
var slots: Array[Color] = []
var slot_names := {}
var ramps: Array = []
var group_sep := {}
var cur_group := -1
var light := L.normalized()


func _init(scale: float = 1.0, base: int = 64) -> void:
	s = scale
	size = int(round(base * scale))
	var n := size * size
	cid.resize(n)
	cid.fill(-1)
	nxs.resize(n)
	nys.resize(n)
	grp.resize(n)
	grp.fill(-1)
	raw.resize(n)
	has_raw.resize(n)


## Farben festlegen: {"name": Color, …}
func pal(colors: Dictionary) -> void:
	for k: String in colors:
		slot_names[k] = slots.size()
		slots.append(colors[k])
		ramps.append(PSPaint.ramp(colors[k]))


func _slot(name: String) -> int:
	if not slot_names.has(name):
		push_warning("PSPaint: Farbe fehlt: " + name)
		return 0
	return int(slot_names[name])


func _begin(mode: int) -> int:
	if mode == NEW or mode == SOFT:
		cur_group += 1
		group_sep[cur_group] = mode == NEW
	return cur_group


func _put(i: int, slot: int, nx: float, ny: float, mode: int, g: int) -> void:
	if mode == PAINT:
		if cid[i] >= 0:
			cid[i] = slot
		return
	cid[i] = slot
	nxs[i] = nx
	nys[i] = ny
	grp[i] = g
	has_raw[i] = 0


# --- Formen ------------------------------------------------------------------------------------

## Ellipse um (cx, cy) mit Halbachsen rx, ry, gedreht um rot (Bogenmaß).
func ell(cx: float, cy: float, rx: float, ry: float, slot_name: String, rot: float = 0.0, mode: int = NEW, flatness: float = 1.0) -> void:
	var slot := _slot(slot_name)
	var g := _begin(mode)
	var c := Vector2(cx, cy) * s
	var ax := maxf(rx * s, 0.5)
	var ay := maxf(ry * s, 0.5)
	var r := maxf(ax, ay) + 1.0
	var cs := cos(rot)
	var sn := sin(rot)
	for y in range(maxi(0, int(c.y - r)), mini(size, int(c.y + r) + 1)):
		for x in range(maxi(0, int(c.x - r)), mini(size, int(c.x + r) + 1)):
			var dx := x + 0.5 - c.x
			var dy := y + 0.5 - c.y
			var lx := dx * cs + dy * sn
			var ly := -dx * sn + dy * cs
			var ux := lx / ax
			var uy := ly / ay
			if ux * ux + uy * uy <= 1.0:
				_put(y * size + x, slot, (ux * cs - uy * sn) * flatness, (ux * sn + uy * cs) * flatness, mode, g)


func circ(cx: float, cy: float, r: float, slot_name: String, mode: int = NEW) -> void:
	ell(cx, cy, r, r, slot_name, 0.0, mode)


## Sich verjüngende Gliedmaße von (x0, y0) mit Radius r0 nach (x1, y1) mit Radius r1 (zylindrisch schattiert).
func cap(x0: float, y0: float, x1: float, y1: float, r0: float, r1: float, slot_name: String, mode: int = NEW) -> void:
	var slot := _slot(slot_name)
	var g := _begin(mode)
	var a := Vector2(x0, y0) * s
	var b := Vector2(x1, y1) * s
	var ra := maxf(r0 * s, 0.5)
	var rb := maxf(r1 * s, 0.5)
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.0001)
	var rm := maxf(ra, rb) + 1.0
	var minx := maxi(0, int(minf(a.x, b.x) - rm))
	var maxx := mini(size - 1, int(maxf(a.x, b.x) + rm))
	var miny := maxi(0, int(minf(a.y, b.y) - rm))
	var maxy := mini(size - 1, int(maxf(a.y, b.y) + rm))
	for y in range(miny, maxy + 1):
		for x in range(minx, maxx + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			var q := a + ab * t
			var rr := lerpf(ra, rb, t)
			var d := p - q
			if d.length_squared() <= rr * rr:
				var nv := d / rr
				_put(y * size + x, slot, nv.x, nv.y, mode, g)


## Gefülltes Vieleck (Punkte im 64er-Raster); Normale aus der umgebenden Ellipse (soft < 1 = flacher).
func poly(pts: PackedVector2Array, slot_name: String, mode: int = NEW, soft: float = 0.85) -> void:
	var slot := _slot(slot_name)
	var g := _begin(mode)
	var sp := PackedVector2Array()
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in pts:
		var q := p * s
		sp.append(q)
		lo = lo.min(q)
		hi = hi.max(q)
	var c := (lo + hi) * 0.5
	var rad := ((hi - lo) * 0.5).max(Vector2(0.5, 0.5))
	for y in range(maxi(0, int(lo.y)), mini(size, int(hi.y) + 2)):
		for x in range(maxi(0, int(lo.x)), mini(size, int(hi.x) + 2)):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), sp):
				var nv := (Vector2(x + 0.5, y + 0.5) - c) / rad
				if nv.length_squared() > 1.0:
					nv = nv.normalized()
				_put(y * size + x, slot, nv.x * soft, nv.y * soft, mode, g)


func tri(a: Vector2, b: Vector2, c: Vector2, slot_name: String, mode: int = NEW, soft: float = 0.85) -> void:
	poly(PackedVector2Array([a, b, c]), slot_name, mode, soft)


func rect(x: float, y: float, w: float, h: float, slot_name: String, mode: int = NEW, soft: float = 0.6) -> void:
	poly(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), slot_name, mode, soft)


## Gebogener Stachel/Horn als Dreieck mit Spitze (bx, by), Basis um (x, y) mit Breite w quer zur Richtung.
func spike(x: float, y: float, bx: float, by: float, w: float, slot_name: String, mode: int = NEW) -> void:
	var d := Vector2(bx - x, by - y)
	var n := Vector2(-d.y, d.x).normalized() * (w * 0.5)
	tri(Vector2(x, y) + n, Vector2(x, y) - n, Vector2(bx, by), slot_name, mode, 0.7)


# --- Einzelpixel (ohne Schattierung) --------------------------------------------------------------

func px(x: float, y: float, col: Color) -> void:
	var ix := int(floor(x * s))
	var iy := int(floor(y * s))
	if ix < 0 or iy < 0 or ix >= size or iy >= size:
		return
	var i := iy * size + ix
	raw[i] = col
	has_raw[i] = 1
	if cid[i] < 0:
		cid[i] = 0
		grp[i] = -2


## Linie in Bildpixeln (für Münder, Zeichnungen).
func line(x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
	var a := Vector2(x0, y0) * s
	var b := Vector2(x1, y1) * s
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for k in n + 1:
		var t := float(k) / float(maxi(n, 1))
		var p := a.lerp(b, t)
		_raw_px(int(floor(p.x)), int(floor(p.y)), col)


func _raw_px(ix: int, iy: int, col: Color) -> void:
	if ix < 0 or iy < 0 or ix >= size or iy >= size:
		return
	var i := iy * size + ix
	raw[i] = col
	has_raw[i] = 1
	if cid[i] < 0:
		cid[i] = 0
		grp[i] = -2


## Auge mit Glanzlicht; look = Blickrichtung in x (−1 links … 1 rechts). Kleine Maßstäbe vereinfacht.
func eye(x: float, y: float, r: float = 2.6, look: float = -0.5, iris: Color = Color8(30, 26, 40), white: Color = Color8(250, 250, 246)) -> void:
	var cx := x * s
	var cy := y * s
	var rr := r * s
	if rr < 1.7:
		var ix := int(floor(cx))
		var iy := int(floor(cy))
		_raw_px(ix, iy, iris)
		_raw_px(ix, iy - 1, iris)
		if rr >= 1.1:
			_raw_px(ix + (1 if look > 0 else -1), iy, iris)
			_raw_px(ix + (1 if look > 0 else -1), iy - 1, white)
		return
	var rx := rr * 0.78
	for yy in range(int(cy - rr - 1), int(cy + rr + 2)):
		for xx in range(int(cx - rx - 1), int(cx + rx + 2)):
			var u := (xx + 0.5 - cx) / rx
			var v := (yy + 0.5 - cy) / rr
			if u * u + v * v <= 1.0:
				_raw_px(xx, yy, white)
	var pcx := cx + look * rx * 0.45
	var pr := rr * 0.62
	for yy in range(int(cy - pr - 1), int(cy + pr + 2)):
		for xx in range(int(pcx - pr - 1), int(pcx + pr + 2)):
			var u := (xx + 0.5 - pcx) / (pr * 0.85)
			var v := (yy + 0.5 - cy - rr * 0.1) / pr
			if u * u + v * v <= 1.0:
				_raw_px(xx, yy, iris)
	_raw_px(int(floor(pcx - pr * 0.35)), int(floor(cy - pr * 0.45)), white)


## Geschlossenes, fröhliches Auge (Bogen).
func eye_closed(x: float, y: float, r: float, col: Color) -> void:
	line(x - r, y, x - r * 0.4, y - r * 0.6, col)
	line(x - r * 0.4, y - r * 0.6, x + r * 0.4, y - r * 0.6, col)
	line(x + r * 0.4, y - r * 0.6, x + r, y, col)


# --- Fertigstellen -------------------------------------------------------------------------------

## Farbrampe: [dunkel, Schatten, Grund, Licht, Glanz] mit Farbverschiebung.
static func ramp(c: Color) -> Array:
	var h := c.h
	var sa := c.s
	var v := c.v
	var to_blue := _hue_toward(h, 0.70, 0.10)
	var to_yel := _hue_toward(h, 0.13, 0.07)
	var dark := Color.from_hsv(_hue_toward(h, 0.72, 0.16), clampf(sa * 1.05 + 0.10, 0.0, 1.0), v * 0.42)
	var shadow := Color.from_hsv(to_blue, clampf(sa * 1.08 + 0.06, 0.0, 1.0), v * 0.70)
	var lit := Color.from_hsv(to_yel, clampf(sa * 0.88, 0.0, 1.0), clampf(v * 1.10 + 0.07, 0.0, 1.0))
	var hi := Color.from_hsv(_hue_toward(h, 0.13, 0.12), clampf(sa * 0.55, 0.0, 1.0), clampf(v * 1.22 + 0.16, 0.0, 1.0))
	return [dark, shadow, c, lit, hi]


static func _hue_toward(h: float, target: float, amt: float) -> float:
	var d := fposmod(target - h + 0.5, 1.0) - 0.5
	return fposmod(h + d * amt, 1.0)


func finish() -> Image:
	var n := size * size
	var out := PackedColorArray()
	out.resize(n)
	var filled := PackedByteArray()
	filled.resize(n)
	for i in n:
		if cid[i] < 0:
			out[i] = Color(0, 0, 0, 0)
			continue
		filled[i] = 1
		if has_raw[i] == 1:
			out[i] = raw[i]
			continue
		var nx := nxs[i]
		var ny := nys[i]
		var nz := sqrt(maxf(0.0, 1.0 - nx * nx - ny * ny))
		var d := nx * light.x + ny * light.y + nz * light.z
		var lvl := 2
		if d > 0.86:
			lvl = 4
		elif d > 0.55:
			lvl = 3
		elif d < 0.12:
			lvl = 1
		var rp: Array = ramps[cid[i]]
		out[i] = rp[lvl]
	# Trennlinien: Pixel einer Gruppe, die an eine später gezeichnete Gruppe grenzen, werden dunkel
	var sep := out.duplicate()
	for y in size:
		for x in size:
			var i := y * size + x
			var g := grp[i]
			if g < 0 or has_raw[i] == 1:
				continue
			var front := false
			for k in 4:
				var xx := x + (1 if k == 0 else (-1 if k == 1 else 0))
				var yy := y + (1 if k == 2 else (-1 if k == 3 else 0))
				if xx < 0 or yy < 0 or xx >= size or yy >= size:
					continue
				var j := yy * size + xx
				var g2 := grp[j]
				if g2 > g and bool(group_sep.get(g2, true)) and cid[j] >= 0:
					front = true
					break
			if front:
				sep[i] = (ramps[cid[i]] as Array)[0]
	out = sep
	# Umriss: leere Pixel neben gefüllten
	var final := out.duplicate()
	for y in size:
		for x in size:
			var i := y * size + x
			if filled[i] == 1:
				continue
			var best := -1
			var bottom_right := false
			for k in 4:
				var xx := x + (1 if k == 0 else (-1 if k == 1 else 0))
				var yy := y + (1 if k == 2 else (-1 if k == 3 else 0))
				if xx < 0 or yy < 0 or xx >= size or yy >= size:
					continue
				var j := yy * size + xx
				if filled[j] == 1:
					best = j
					bottom_right = k == 1 or k == 3   # Nachbar links/oben → wir liegen rechts/unten
			if best >= 0:
				var base: Color = out[best]
				if cid[best] >= 0 and has_raw[best] == 0:
					base = (ramps[cid[best]] as Array)[0]
				var f := 0.55 if bottom_right else 0.72
				final[i] = Color(base.r * f, base.g * f, base.b * f, 1.0)
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, final[y * size + x])
	return img


## Färbt ein fertiges Bild in die „Urform“ um: Stein und Ocker wie eine Höhlenmalerei.
static func to_ancient(img: Image) -> Image:
	var out := img.duplicate() as Image
	var stone := [Color8(52, 40, 34), Color8(108, 88, 72), Color8(158, 134, 108), Color8(204, 180, 146), Color8(236, 220, 186)]
	var ochre := Color8(186, 74, 40)
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var lum := c.get_luminance()
			var idx := clampi(int(lum * 5.0), 0, 4)
			var base: Color = stone[idx]
			var t := clampf(c.s * 0.55, 0.0, 0.55) if idx >= 1 else 0.0
			out.set_pixel(x, y, base.lerp(ochre, t))
	return out
