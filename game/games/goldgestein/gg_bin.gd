class_name GGBin
extends RefCounted
## Behälter mit Öffnung nach oben (Aufgabebunker der Waschanlage, Vorratsbunker): Die Erdphysik fängt fallende Körner
## in seiner Öffnung, solange Platz ist; sonst fallen sie daneben. Inhalt als Menge mit Gold und Arten (gut gemischt).

var name := ""
var rect := Rect2()             ## Öffnung (x, z) in Weltkoordinaten
var rim_y := 2.5                ## Oberkante
var floor_y := 0.0
var cap := 5.0
var vol := 0.0
var gold := 0.0
var kv := PackedFloat32Array([0.0, 0.0, 0.0])
var caught := 0.0               ## Statistik: insgesamt aufgenommen (m³)


func setup(p_name: String, p_rect: Rect2, p_rim: float, p_floor: float, p_cap: float) -> void:
	name = p_name
	rect = p_rect
	rim_y = p_rim
	floor_y = p_floor
	cap = p_cap


func fill() -> float:
	return clampf(vol / maxf(cap, 0.001), 0.0, 1.0)


## Höhe der Füllung (für Darstellung): von floor_y bis rim_y.
func level_y() -> float:
	return lerpf(floor_y, rim_y - 0.15, fill())


## Öffnung in der Erdphysik (nr = Nummer des Trichters dort) auf den freien Platz einstellen
func open(soil: GGSoil, nr: int) -> void:
	soil.set_bin(nr, true, rect.position.x, rect.position.y, rect.end.x, rect.end.y, rim_y, maxf(0.0, cap * 1.08 - vol))


## Was seit dem letzten Mal hineingefallen ist, übernehmen
func collect(soil: GGSoil, nr: int) -> void:
	var got: Vector3 = soil.take_bin(nr)
	if got.x > 0.0:
		add(got.x, got.y, int(got.z))


func add(volume: float, g: float, kind: int) -> void:
	vol += volume
	gold += g
	kv[kind] += volume
	caught += volume


## Entnimmt bis zu v m³ (gut gemischt). Rückgabe [Volumen, Gold, Art].
func take(v: float) -> Array:
	if vol <= 1e-6 or v <= 0.0:
		return [0.0, 0.0, 0]
	var t := minf(v, vol)
	var f := t / vol
	var g := gold * f
	var kind := main_kind()
	for k in 3:
		kv[k] *= 1.0 - f
	vol -= t
	gold -= g
	if vol < 1e-6:
		vol = 0.0
		gold = 0.0
		kv.fill(0.0)
	return [t, g, kind]


func main_kind() -> int:
	var best := 0
	for k in 3:
		if kv[k] > kv[best]:
			best = k
	return best


func to_dict() -> Dictionary:
	return {"vol": vol, "gold": gold, "kv": [kv[0], kv[1], kv[2]]}


func from_dict(d: Dictionary) -> void:
	vol = clampf(float(d.get("vol", 0.0)), 0.0, cap * 1.1)
	gold = maxf(0.0, float(d.get("gold", 0.0)))
	var a = d.get("kv", [])
	if a is Array and a.size() == 3:
		for k in 3:
			kv[k] = maxf(0.0, float(a[k]))
	if vol <= 0.0:
		gold = 0.0
		kv.fill(0.0)
