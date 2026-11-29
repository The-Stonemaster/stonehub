class_name WWGen
extends RefCounted
## Weltgenerator von Würfelwelt – endlos und deterministisch: Jeder Chunk (16 × 16 × 128) ist eine
## reine Funktion von (Seed, Chunk-Koordinaten). Dadurch kann jeder Chunk unabhängig in einem
## Worker-Thread entstehen. Bäume ragen über Chunkgrenzen: beim Erzeugen eines Chunks werden auch
## die Bäume der 8 Nachbarn berechnet und nur ihr Anteil im eigenen Chunk gesetzt.
##
## Pro Job eine eigene Instanz (eigene Rausch-Objekte) – so teilen sich Threads keinen Zustand.
##
## Zellindex im Chunk: (x << 11) | (z << 7) | y  → eine Säule (y = 0 … 127) liegt zusammenhängend.

const B = preload("ww_blocks.gd")
const H := 128
const SEA := 48

enum Biome { OCEAN, BEACH, PLAINS, FOREST, BIRCH, TAIGA, SNOWY, DESERT, MOUNTAINS }
const BIOME_NAMES := ["Ozean", "Strand", "Wiese", "Wald", "Birkenwald", "Tannenwald", "Schneeland", "Wüste", "Berge"]

var world_seed := 0
var _cont := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _mount := FastNoiseLite.new()
var _peaks := FastNoiseLite.new()
var _temp := FastNoiseLite.new()
var _hum := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _cave_a := FastNoiseLite.new()
var _cave_b := FastNoiseLite.new()
var _cavern := FastNoiseLite.new()

static var _tpl := {}   ## Vorlagen-Säulen je Block (128 × Block-ID)


func _init(p_seed: int) -> void:
	world_seed = p_seed
	_setup(_cont, 1, 0.0016, 3)
	_setup(_hills, 2, 0.0085, 4)
	_setup(_mount, 3, 0.0024, 2)
	_setup(_peaks, 4, 0.011, 3)
	_peaks.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_setup(_temp, 5, 0.0018, 2)
	_setup(_hum, 6, 0.0021, 2)
	_setup(_detail, 7, 0.06, 2)
	_setup(_cave_a, 8, 0.028, 1)
	_setup(_cave_b, 9, 0.028, 1)
	_setup(_cavern, 10, 0.018, 2)


func _setup(n: FastNoiseLite, salt: int, freq: float, octaves: int) -> void:
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = (world_seed * 31 + salt * 7919) & 0x7fffffff
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	n.fractal_octaves = octaves


static func _template(id: int) -> PackedByteArray:
	if not _tpl.has(id):
		var a := PackedByteArray()
		a.resize(H)
		a.fill(id)
		_tpl[id] = a
	return _tpl[id]


## Für den Hauptthread vorab anlegen (Vorlagen werden danach in Threads nur gelesen).
static func prepare() -> void:
	for id in [B.AIR, B.BEDROCK, B.STONE, B.DIRT, B.GRASS, B.SAND, B.SANDSTONE, B.GRAVEL, B.CLAY, B.WATER,
			B.SNOW, B.SNOW_GRASS]:
		_template(id)


# --- Gelände ----------------------------------------------------------------------------------

## Oberflächenhöhe (y des obersten festen Blocks) als Kommazahl, dazu Bergfaktor.
func terrain(x: int, z: int) -> Vector2:
	var fx := float(x)
	var fz := float(z)
	var c := _cont.get_noise_2d(fx, fz)
	var hills := _hills.get_noise_2d(fx, fz)
	var m := _mount.get_noise_2d(fx, fz)
	var land := smoothstep(-0.34, -0.12, c)
	var mf := smoothstep(0.12, 0.55, m) * land
	var base := lerpf(SEA - 15.0 + c * 8.0, SEA + 4.0 + c * 7.0, land)
	var h := base + hills * lerpf(3.0, 8.5, land)
	if mf > 0.0:
		var p := _peaks.get_noise_2d(fx, fz) * 0.5 + 0.5  # gratartig 0..1
		h += mf * (8.0 + p * p * 50.0)
	return Vector2(clampf(h, 6.0, 118.0), mf)


func height_at(x: int, z: int) -> int:
	return int(floor(terrain(x, z).x))


func biome_at(x: int, z: int, h: int = -1, mf: float = -1.0) -> int:
	if h < 0:
		var t := terrain(x, z)
		h = int(floor(t.x))
		mf = t.y
	if h < SEA - 1:
		return Biome.OCEAN
	var temp := _temp.get_noise_2d(float(x), float(z)) - maxf(0.0, float(h - SEA - 24)) * 0.012
	var hum := _hum.get_noise_2d(float(x), float(z))
	if h <= SEA + 1:
		return Biome.BEACH if temp > -0.42 else Biome.SNOWY
	if mf > 0.5 and h > SEA + 26:
		return Biome.MOUNTAINS
	if temp > 0.32 and hum < 0.0:
		return Biome.DESERT
	if temp < -0.36:
		return Biome.SNOWY
	if temp < -0.12:
		return Biome.TAIGA
	if hum > 0.3 and temp > 0.12:
		return Biome.BIRCH
	if hum > 0.08:
		return Biome.FOREST
	return Biome.PLAINS


# --- Chunk ------------------------------------------------------------------------------------

## Erzeugt einen Chunk. Ergebnis: {blocks, top (höchster Block je Säule), sky_h, mobs}
func generate(cx: int, cz: int) -> Dictionary:
	var x0 := cx * 16
	var z0 := cz * 16
	# Höhen und Biome für 18 × 18 (mit Rand, für Steilheit)
	var hs := PackedInt32Array()
	hs.resize(18 * 18)
	var mfs := PackedFloat32Array()
	mfs.resize(18 * 18)
	for ix in 18:
		for iz in 18:
			var t := terrain(x0 + ix - 1, z0 + iz - 1)
			hs[ix * 18 + iz] = int(floor(t.x))
			mfs[ix * 18 + iz] = t.y
	var biomes := PackedByteArray()
	biomes.resize(256)
	var blocks := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, cx, cz, "saeulen"])
	for lx in 16:
		for lz in 16:
			var k := (lx + 1) * 18 + (lz + 1)
			var h: int = hs[k]
			var steep := maxi(maxi(absi(hs[k + 18] - hs[k - 18]), absi(hs[k + 1] - hs[k - 1])), 0)
			var bio := biome_at(x0 + lx, z0 + lz, h, mfs[k])
			biomes[lx * 16 + lz] = bio
			_column(blocks, h, bio, steep, x0 + lx, z0 + lz, rng)
	_carve_caves(blocks, hs, x0, z0)
	_ores(blocks, cx, cz)
	_surface_extras(blocks, hs, biomes, x0, z0, cx, cz)
	var tops := PackedByteArray()
	tops.resize(256)
	for c in 256:
		var base := (c >> 4) * 2048 + (c & 15) * 128
		var y := H - 1
		while y > 0 and blocks[base + y] == B.AIR:
			y -= 1
		tops[c] = y
	var sky := compute_sky_h(blocks)
	var mobs := _animals(blocks, tops, biomes, cx, cz)
	return {"blocks": blocks, "top": tops, "sky_h": sky, "mobs": mobs}


## Höhenkarte für das Himmelslicht: je Säule die erste Höhe, ab der nur noch lichtdurchlässige
## Blöcke (Kosten 1) kommen. Wasser und Laub zählen als dämpfend.
static func compute_sky_h(blocks: PackedByteArray) -> PackedByteArray:
	var cost := B.LIGHT_COST
	var out := PackedByteArray()
	out.resize(256)
	for c in 256:
		var base := (c >> 4) * 2048 + (c & 15) * 128
		var y := H - 1
		while y >= 0 and cost[blocks[base + y]] == 1:
			y -= 1
		out[c] = y + 1
	return out


func _column(blocks: PackedByteArray, h: int, bio: int, steep: int, wx: int, wz: int, rng: RandomNumberGenerator) -> void:
	var top := B.GRASS
	var filler := B.DIRT
	var depth := 3 + (1 if rng.randf() < 0.5 else 0)
	match bio:
		Biome.OCEAN:
			var d := _detail.get_noise_2d(float(wx), float(wz))
			top = B.SAND if d > -0.25 else (B.GRAVEL if d < -0.55 else B.CLAY)
			if h < SEA - 9 and d < 0.1:
				top = B.GRAVEL
			filler = top if top != B.CLAY else B.SAND
			depth = 3
		Biome.BEACH:
			top = B.SAND
			filler = B.SAND
			depth = 4
		Biome.DESERT:
			top = B.SAND
			filler = B.SAND
			depth = 4
		Biome.SNOWY:
			top = B.SNOW_GRASS
		Biome.MOUNTAINS:
			if h > 92:
				top = B.SNOW
				filler = B.STONE
			elif steep >= 3 or h > SEA + 40:
				top = B.STONE
				filler = B.STONE
	if bio != Biome.MOUNTAINS and steep >= 5 and h > SEA + 8:
		top = B.STONE  # steile Hänge felsig
		filler = B.STONE
	# Säule aus Vorlagen zusammensetzen: Grundgestein, Stein, Füllung, Oberfläche, Wasser, Luft
	var bed := 1 + (1 if rng.randf() < 0.5 else 0) + (1 if rng.randf() < 0.2 else 0)
	blocks.append_array(_template(B.BEDROCK).slice(0, bed))
	var stone_top := maxi(bed, h - depth)
	blocks.append_array(_template(B.STONE).slice(0, stone_top - bed))
	if bio == Biome.DESERT and stone_top - bed > 3:  # Sandstein unter dem Sand
		for i in 3:
			blocks[blocks.size() - 1 - i] = B.SANDSTONE
	blocks.append_array(_template(filler).slice(0, h - stone_top))
	blocks.append(top)
	var water_top := SEA - 1
	if h < water_top:
		blocks.append_array(_template(B.WATER).slice(0, water_top - h))
		blocks.append_array(_template(B.AIR).slice(0, H - water_top - 1))
	else:
		blocks.append_array(_template(B.AIR).slice(0, H - h - 1))


## Höhlen: „Spaghetti“-Tunnel (zwei 3D-Rauschfelder schneiden sich) und weite Kammern in der Tiefe.
func _carve_caves(blocks: PackedByteArray, hs: PackedInt32Array, x0: int, z0: int) -> void:
	var ca := _cave_a
	var cb := _cave_b
	var cv := _cavern
	for lx in 16:
		for lz in 16:
			var h: int = hs[(lx + 1) * 18 + (lz + 1)]
			var ymax := h - 1
			if h < SEA:
				ymax = h - 5  # Meeresboden bleibt dicht
			ymax = mini(ymax, 100)
			var base := (lx << 11) | (lz << 7)
			var wx := float(x0 + lx)
			var wz := float(z0 + lz)
			for y in range(4, ymax + 1):
				var fy := float(y) * 1.6
				var a := ca.get_noise_3d(wx, fy, wz)
				var lim := 0.012 if y < h - 6 else 0.004
				var cave := false
				if a * a < lim * 4.0:
					var b := cb.get_noise_3d(wx, fy, wz)
					cave = a * a + b * b < lim
				if not cave and y < 36:
					cave = cv.get_noise_3d(wx, float(y) * 2.2, wz) > 0.62
				if cave:
					var i := base | y
					var cur := blocks[i]
					if cur != B.BEDROCK and cur != B.WATER:
						blocks[i] = B.AIR


func _ores(blocks: PackedByteArray, cx: int, cz: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, cx, cz, "erze"])
	# [Block, Adern je Chunk, Größe min, max, y min, y max]
	var table := [
		[B.COAL_ORE, 16, 5, 11, 5, 96],
		[B.IRON_ORE, 10, 4, 8, 5, 62],
		[B.GOLD_ORE, 2, 3, 7, 5, 30],
		[B.CRYSTAL_ORE, 1, 2, 5, 4, 16],
		[B.GRAVEL, 3, 10, 22, 5, 70],
		[B.DIRT, 3, 10, 22, 30, 80],
	]
	for row in table:
		var count: int = row[1]
		if row[0] == B.CRYSTAL_ORE and rng.randf() < 0.45:
			count = 0
		for v in count:
			var x := rng.randi_range(1, 14)
			var y := rng.randi_range(row[4], row[5])
			var z := rng.randi_range(1, 14)
			for k in rng.randi_range(row[2], row[3]):
				if x >= 0 and x < 16 and z >= 0 and z < 16 and y > 0 and y < H:
					var i := (x << 11) | (z << 7) | y
					if blocks[i] == B.STONE:
						blocks[i] = row[0]
				match rng.randi_range(0, 5):
					0: x += 1
					1: x -= 1
					2: z += 1
					3: z -= 1
					4: y += 1
					_: y -= 1


# --- Bäume und Pflanzen ---------------------------------------------------------------------

## Bäume eines Chunks: [[x, z (Welt), Art, Stammhöhe, Zufall]] – nur aus Seed und Gelände berechnet.
func trees_of(cx: int, cz: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, cx, cz, "baeume"])
	var center := biome_at(cx * 16 + 8, cz * 16 + 8)
	var tries := 0
	var chance := 0.0
	match center:
		Biome.FOREST: tries = 9; chance = 0.75
		Biome.BIRCH: tries = 8; chance = 0.75
		Biome.TAIGA: tries = 9; chance = 0.7
		Biome.SNOWY: tries = 3; chance = 0.5
		Biome.PLAINS: tries = 2; chance = 0.22
		Biome.MOUNTAINS: tries = 3; chance = 0.35
	var out := []
	for i in tries:
		var lx := rng.randi_range(2, 13)
		var lz := rng.randi_range(2, 13)
		var roll := rng.randf()
		var kind_roll := rng.randf()
		var hgt := rng.randi_range(0, 3)
		var salt := rng.randi()
		if roll > chance:
			continue
		var wx := cx * 16 + lx
		var wz := cz * 16 + lz
		var t := terrain(wx, wz)
		var h := int(floor(t.x))
		var bio := biome_at(wx, wz, h, t.y)
		if h < SEA or h > 96:
			continue
		var kind := -1
		match bio:
			Biome.FOREST: kind = 1 if kind_roll < 0.25 else 0
			Biome.BIRCH: kind = 1 if kind_roll < 0.8 else 0
			Biome.TAIGA, Biome.SNOWY: kind = 2
			Biome.PLAINS: kind = 0
			Biome.MOUNTAINS: kind = 2 if h > SEA + 20 else 0
		if kind < 0:
			continue
		# zu steil? (Stamm würde in der Luft hängen)
		var hx := height_at(wx + 1, wz)
		var hz := height_at(wx, wz + 1)
		if absi(hx - h) > 1 or absi(hz - h) > 1:
			continue
		var trunk: int = [4, 5, 6][kind] + hgt
		out.append([wx, wz, kind, trunk, salt, h])
	return out


func _surface_extras(blocks: PackedByteArray, hs: PackedInt32Array, biomes: PackedByteArray, x0: int, z0: int,
		cx: int, cz: int) -> void:
	# Bäume aus diesem Chunk und den Nachbarn (feste Reihenfolge → gleiches Ergebnis an den Grenzen)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for t in trees_of(cx + dx, cz + dz):
				_place_tree(blocks, t, x0, z0)
	# Pflanzen
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, cx, cz, "pflanzen"])
	for lx in 16:
		for lz in 16:
			var h: int = hs[(lx + 1) * 18 + (lz + 1)]
			if h < SEA or h >= H - 2:
				continue
			var i := (lx << 11) | (lz << 7) | h
			var ground := blocks[i]
			if blocks[i + 1] != B.AIR:
				continue
			var bio: int = biomes[lx * 16 + lz]
			var r := rng.randf()
			var d := _detail.get_noise_2d(float(x0 + lx) * 0.35, float(z0 + lz) * 0.35)
			if ground == B.GRASS:
				if d > 0.45 and r < 0.35:
					blocks[i + 1] = [B.FLOWER_RED, B.FLOWER_YELLOW, B.FLOWER_BLUE][int((d * 97.0)) % 3]
				elif r < (0.14 if bio == Biome.PLAINS else 0.08):
					blocks[i + 1] = B.TALL_GRASS
				elif d < -0.62 and r < 0.6 and (bio == Biome.PLAINS or bio == Biome.FOREST):
					blocks[i + 1] = B.CARROT + 3  # wilde Karotten
			elif ground == B.SAND and bio == Biome.DESERT and r < 0.015:
				blocks[i + 1] = B.DEAD_BUSH
			elif ground == B.SNOW_GRASS and r < 0.05:
				blocks[i + 1] = B.TALL_GRASS


func _place_tree(blocks: PackedByteArray, t: Array, x0: int, z0: int) -> void:
	var wx: int = t[0]
	var wz: int = t[1]
	var kind: int = t[2]
	var trunk: int = t[3]
	var salt: int = t[4]
	var base: int = t[5] + 1
	var log_id: int = [B.LOG_OAK, B.LOG_BIRCH, B.LOG_SPRUCE][kind]
	var leaf_id: int = [B.LEAVES_OAK, B.LEAVES_BIRCH, B.LEAVES_SPRUCE][kind]
	var top := base + trunk
	if top + 2 >= H:
		return
	# Krone
	if kind == 2:  # Tanne: kegelförmig
		var r := 0
		var y := top + 1
		while y > base + 1:
			var rr: int = [0, 1, 1, 2, 1, 2, 2, 3, 2, 3][clampi(top + 1 - y, 0, 9)]
			_leaf_disk(blocks, wx, y, wz, rr, leaf_id, x0, z0, salt + y, rr >= 2)
			y -= 1
		_set_if(blocks, wx, top + 2, wz, leaf_id, x0, z0, true)
	else:
		var rad := 2
		for y in range(top - 2, top + 2):
			var rr := rad if y < top else 1
			_leaf_disk(blocks, wx, y, wz, rr, leaf_id, x0, z0, salt + y, true)
	# Stamm (überschreibt Laub)
	for y in range(base, top + (0 if kind == 2 else 0)):
		_set_if(blocks, wx, y, wz, log_id, x0, z0, false)


func _leaf_disk(blocks: PackedByteArray, wx: int, y: int, wz: int, r: int, leaf: int, x0: int, z0: int,
		salt: int, round_corners: bool) -> void:
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if round_corners and r > 0 and absi(dx) == r and absi(dz) == r:
				# Ecken zufällig weglassen (deterministisch aus der Position)
				if (hash([salt, dx, dz]) & 3) != 0:
					continue
			_set_if(blocks, wx + dx, y, wz + dz, leaf, x0, z0, true)


## Setzt einen Block, falls er im Chunk liegt. only_air: nur in Luft/Pflanzen (Laub), sonst
## überschreibt er Luft, Pflanzen und Laub (Stamm).
func _set_if(blocks: PackedByteArray, wx: int, y: int, wz: int, id: int, x0: int, z0: int, only_air: bool) -> void:
	var lx := wx - x0
	var lz := wz - z0
	if lx < 0 or lx > 15 or lz < 0 or lz > 15 or y < 1 or y >= H:
		return
	var i := (lx << 11) | (lz << 7) | y
	var cur := blocks[i]
	if cur == B.AIR or cur == B.TALL_GRASS or (cur >= B.FLOWER_RED and cur <= B.FLOWER_BLUE):
		blocks[i] = id
	elif not only_air and B.is_leaves(cur):
		blocks[i] = id


# --- Tiere ------------------------------------------------------------------------------------

func _animals(blocks: PackedByteArray, tops: PackedByteArray, biomes: PackedByteArray, cx: int, cz: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, cx, cz, "tiere"])
	if rng.randf() > 0.075:
		return []
	var bio: int = biomes[8 * 16 + 8]
	var kinds := []
	match bio:
		Biome.PLAINS: kinds = ["schaf", "kuh", "schwein", "huhn"]
		Biome.FOREST, Biome.BIRCH: kinds = ["schwein", "huhn", "kuh"]
		Biome.TAIGA, Biome.SNOWY: kinds = ["schaf", "schaf", "kuh"]
		Biome.MOUNTAINS: kinds = ["schaf"]
		_: return []
	var kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
	var out := []
	for i in rng.randi_range(2, 4):
		var lx := rng.randi_range(1, 14)
		var lz := rng.randi_range(1, 14)
		var c := lx * 16 + lz
		var y: int = tops[c]
		var g := blocks[(lx << 11) | (lz << 7) | y]
		if g != B.GRASS and g != B.SNOW_GRASS:
			continue
		out.append({"art": kind, "x": cx * 16 + lx + 0.5, "y": float(y + 1), "z": cz * 16 + lz + 0.5,
			"farbe": rng.randi_range(0, 99)})
	return out


## Sicherer Startpunkt in der Nähe von (0, 0): Wiese/Wald über dem Meer, nicht im Wasser.
func find_spawn() -> Vector3i:
	for ring in range(0, 64):
		var r := ring * 12
		var steps := maxi(1, ring * 8)
		for s in steps:
			var a := TAU * float(s) / float(steps)
			var x := int(round(cos(a) * r))
			var z := int(round(sin(a) * r))
			var t := terrain(x, z)
			var h := int(floor(t.x))
			var bio := biome_at(x, z, h, t.y)
			if h >= SEA + 1 and h < SEA + 24 and (bio == Biome.PLAINS or bio == Biome.FOREST or bio == Biome.BIRCH):
				return Vector3i(x, h + 1, z)
	var h0 := height_at(0, 0)
	return Vector3i(0, maxi(h0, SEA) + 1, 0)
