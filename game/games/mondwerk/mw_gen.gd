class_name MWGen
extends RefCounted
## Kartenerzeugung für Mondwerk. Feste Grundform, Details aus dem Zufallswert des Spielstands:
##   Westen: sonniger Kraterrand mit dem Landeplatz, Ilmenit-Vorkommen in Reichweite
##   Osten:  Shackleton-Krater – steiler Hang (nur Bänder und Masten), dunkler Kraterboden, Wassereis
## Garantiert: zwei Ilmenit-Vorkommen 7–15 Felder vom Landemodul, mindestens fünf Eisfelder im Krater,
## freier Platz um das Landemodul.

const W := 96
const H := 96
const CORE_X := 21                ## linke obere Ecke des Landemoduls
const CORE_Y := 46
const CRATER := Vector2(70.0, 48.0)
const CRATER_FLOOR := 16.5
const CRATER_RIM := 20.5

var terrain := PackedByteArray()
var craters: Array[Vector3] = []  ## kleine Einschlagkrater (nur Darstellung): x, y, Radius in Feldern
var rng := RandomNumberGenerator.new()


static func generate(seed_value: int) -> MWGen:
	var g := MWGen.new()
	g._run(seed_value)
	return g


func _run(seed_value: int) -> void:
	rng.seed = seed_value
	terrain.resize(W * H)
	terrain.fill(MWDefs.T_REGOLITH)
	var wob := PackedFloat32Array()
	var phase := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	for a in 72:
		var ang := a / 72.0 * TAU
		wob.append(sin(ang * 3.0 + phase[0]) * 0.9 + sin(ang * 5.0 + phase[1]) * 0.6 + sin(ang * 8.0 + phase[2]) * 0.35)
	for y in H:
		for x in W:
			var d := Vector2(x + 0.5, y + 0.5) - CRATER
			var ang := fposmod(atan2(d.y, d.x), TAU)
			var w := wob[int(ang / TAU * 72.0) % 72]
			var r := d.length()
			if r < CRATER_FLOOR + w:
				terrain[y * W + x] = MWDefs.T_SCHATTEN
			elif r < CRATER_RIM + w * 0.8:
				terrain[y * W + x] = MWDefs.T_HANG
	# Wassereis im Kraterboden
	var ice := 0
	var tries := 0
	while (ice < 7 or tries < 9) and tries < 60:
		tries += 1
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(2.0, CRATER_FLOOR - 4.0)
		var c := CRATER + Vector2(cos(ang), sin(ang)) * dist
		var n := _blob(c, rng.randf_range(1.6, 3.4), MWDefs.T_EIS, [MWDefs.T_SCHATTEN])
		if n > 0:
			ice += 1
	# Ilmenit: zwei garantiert in Startnähe, weitere verstreut
	var core_c := Vector2(CORE_X + 1.5, CORE_Y + 1.5)
	var placed := 0
	tries = 0
	while placed < 2 and tries < 200:
		tries += 1
		var ang := rng.randf() * TAU
		var c := core_c + Vector2(cos(ang), sin(ang)) * rng.randf_range(8.0, 14.0)
		if c.x < 4 or c.y < 4 or c.x > W - 4 or c.y > H - 4:
			continue
		if _blob(c, rng.randf_range(2.2, 3.0), MWDefs.T_ILMENIT, [MWDefs.T_REGOLITH], 6) >= 10:
			placed += 1
	for i in 4:
		var c := Vector2(rng.randf_range(5, 44), rng.randf_range(5, H - 5))
		if c.distance_to(core_c) > 9.0:
			_blob(c, rng.randf_range(1.8, 3.2), MWDefs.T_ILMENIT, [MWDefs.T_REGOLITH], 6)
	# Felsbrocken (nicht am Landeplatz, nicht im Kraterboden)
	for i in 230:
		var x := rng.randi_range(0, W - 1)
		var y := rng.randi_range(0, H - 1)
		if Vector2(x + 0.5, y + 0.5).distance_to(core_c) < 7.0:
			continue
		var t := terrain[y * W + x]
		if t == MWDefs.T_REGOLITH or t == MWDefs.T_HANG:
			terrain[y * W + x] = MWDefs.T_FELS
			if rng.randf() < 0.25 and x + 1 < W and terrain[y * W + x + 1] == MWDefs.T_REGOLITH:
				terrain[y * W + x + 1] = MWDefs.T_FELS
	# kleine Krater (nur Darstellung)
	for i in 34:
		var c := Vector3(rng.randf_range(2, W - 2), rng.randf_range(2, H - 2), rng.randf_range(0.8, 2.6))
		if Vector2(c.x, c.y).distance_to(CRATER) > CRATER_RIM + 2.0 and Vector2(c.x, c.y).distance_to(core_c) > 5.0:
			craters.append(c)


## Malt einen unregelmäßigen Fleck. Nur auf Feldern der erlaubten Arten, nie näher als keep
## Felder am Landemodul. Ergebnis: Zahl der gesetzten Felder.
func _blob(c: Vector2, r: float, t: int, allowed: Array, keep := 0) -> int:
	var n := 0
	var core_c := Vector2(CORE_X + 1.5, CORE_Y + 1.5)
	var ph := rng.randf() * TAU
	for y in range(int(c.y - r - 2), int(c.y + r + 3)):
		for x in range(int(c.x - r - 2), int(c.x + r + 3)):
			if x < 0 or y < 0 or x >= W or y >= H:
				continue
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p - c
			var rr := r * (1.0 + 0.25 * sin(atan2(d.y, d.x) * 3.0 + ph))
			if d.length() > rr:
				continue
			if keep > 0 and p.distance_to(core_c) < keep:
				continue
			if allowed.has(int(terrain[y * W + x])):
				terrain[y * W + x] = t
				n += 1
	return n
