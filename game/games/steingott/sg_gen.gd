class_name SGGen
extends RefCounted
## Zufallswelt für Steingott: Kontinente und Inseln aus Rauschen, Gebirgsketten aus „Kamm-Rauschen“,
## Feuchte für Wald, Steppe und Wüste, Pole mit Schnee. Gleicher Zufallswert = gleiche Welt.
## Ergebnis: Höhe, Feuchte und Wald je Feld (je ein PackedByteArray der Größe W × H).

const WATER_SHARE := 0.56     ## Anteil Wasser – der Meeresspiegel wird so gelegt, dass er passt


static func generate(seed_value: int) -> Dictionary:
	var w := SGDefs.W
	var h := SGDefs.H
	var base := FastNoiseLite.new()
	base.seed = seed_value
	base.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	base.frequency = 0.0042
	base.fractal_type = FastNoiseLite.FRACTAL_FBM
	base.fractal_octaves = 6
	var ridge := FastNoiseLite.new()
	ridge.seed = seed_value + 101
	ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ridge.frequency = 0.0075
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 4
	var moist_n := FastNoiseLite.new()
	moist_n.seed = seed_value + 202
	moist_n.frequency = 0.0065
	moist_n.fractal_octaves = 3
	var forest_n := FastNoiseLite.new()
	forest_n.seed = seed_value + 303
	forest_n.frequency = 0.032
	forest_n.fractal_octaves = 2

	# Rauschen als Bilder (in C++ erzeugt, deutlich schneller als einzelne Aufrufe)
	var base_d := base.get_image(w, h, false, false, false).get_data()
	var ridge_d := ridge.get_image(w, h, false, false, false).get_data()
	var moist_d := moist_n.get_image(w, h, false, false, true).get_data()
	var forest_d := forest_n.get_image(w, h, false, false, false).get_data()
	var raw := PackedFloat32Array()
	raw.resize(w * h)
	for y in h:
		var dy := minf(y, h - 1 - y) / 30.0
		for x in w:
			var e := base_d[y * w + x] / 255.0
			# Ränder der Karte werden Meer
			var dx := minf(x, w - 1 - x) / 36.0
			var edge := clampf(minf(dx, dy), 0.0, 1.0)
			e = e * (0.35 + 0.65 * edge) - (1.0 - edge) * 0.18
			raw[y * w + x] = e
	# Meeresspiegel nach Anteil legen
	var sorted := raw.duplicate()
	sorted.sort()
	var sea := sorted[int(sorted.size() * WATER_SHARE)]
	var lo := sorted[0]
	var hi := sorted[sorted.size() - 1]

	var heights := PackedByteArray()
	heights.resize(w * h)
	var moist := PackedByteArray()
	moist.resize(w * h)
	var forest := PackedByteArray()
	forest.resize(w * h)
	for y in h:
		for x in w:
			var i := y * w + x
			var e := raw[i]
			var hv := 0.0
			if e < sea:
				hv = 30.0 + (e - lo) / maxf(0.0001, sea - lo) * 69.0
			else:
				var land := (e - sea) / maxf(0.0001, hi - sea)
				hv = 100.0 + land * 70.0
				# Gebirgsketten: Kamm-Rauschen, nur im Landesinneren
				var r := ridge_d[i] / 255.0
				var inland := clampf(land * 4.0, 0.0, 1.0)
				hv += maxf(0.0, r - 0.55) * 260.0 * inland
			heights[i] = clampi(int(hv), 0, 255)
			moist[i] = moist_d[i]
			var lat := absf(y - h * 0.5) / (h * 0.5)
			var fv := forest_d[i] / 127.5 - 1.0
			var mv := int(moist[i])
			var hh := int(heights[i])
			var f := hh >= 104 and hh < 160 and lat < 0.82 and mv > 118 and fv + (mv - 140) / 200.0 > 0.02
			forest[i] = 1 if f else 0
	return {"heights": heights, "moist": moist, "forest": forest}
