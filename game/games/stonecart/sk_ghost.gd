class_name SKGhost
extends RefCounted
## Zeitfahren: Aufnahme und Wiedergabe eines Laufs (Lage und Richtung alle zwei Takte).
## Gespeichert als Gleitkomma-Liste (kompakt, versionsunabhängig): je Probe t, x, y, z, fx, fz.

const STRIDE := 6

var data := PackedFloat32Array()
var char_id := "magier"
var kart_id := "renner"
var total := 0.0
var _n := 0


func record(k: SKKart, t: float) -> void:
	_n += 1
	if _n % 2 != 0:
		return
	data.append_array(PackedFloat32Array([t, k.pos.x, k.pos.y, k.pos.z, k.fwd.x, k.fwd.z]))


## Lage zur Zeit t (interpoliert). Rückgabe: [Lage, Richtung] oder [] vor Beginn/nach Ende.
func sample(t: float) -> Array:
	var n := data.size() / STRIDE
	if n < 2:
		return []
	if t <= data[0]:
		return []
	var lo := 0
	var hi := n - 1
	if t >= data[hi * STRIDE]:
		return []
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if data[mid * STRIDE] <= t:
			lo = mid
		else:
			hi = mid
	var a := lo * STRIDE
	var b := hi * STRIDE
	var f := (t - data[a]) / maxf(data[b] - data[a], 1e-6)
	var pa := Vector3(data[a + 1], data[a + 2], data[a + 3])
	var pb := Vector3(data[b + 1], data[b + 2], data[b + 3])
	var fa := Vector3(data[a + 4], 0, data[a + 5])
	var fb := Vector3(data[b + 4], 0, data[b + 5])
	return [pa.lerp(pb, f), fa.lerp(fb, f).normalized()]


func to_dict() -> Dictionary:
	return {"v": 1, "char": char_id, "kart": kart_id, "total": total, "data": data}


static func from_dict(d: Dictionary) -> SKGhost:
	var g := SKGhost.new()
	if not d.has("data"):
		return null
	var arr = d["data"]
	if arr is PackedFloat32Array:
		g.data = arr
	else:
		return null
	g.char_id = str(d.get("char", "magier"))
	g.kart_id = str(d.get("kart", "renner"))
	g.total = float(d.get("total", 0.0))
	return g
