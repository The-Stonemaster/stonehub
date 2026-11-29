class_name WWLight
extends RefCounted
## Licht von Würfelwelt: Himmelslicht und Blocklicht (Fackeln, Ofen), je 0–15.
##
## Das Licht eines Chunks wird als reine Funktion seiner 3×3-Nachbarschaft (48 × 48 Säulen) berechnet.
## Das ist exakt: Licht reicht höchstens 14 Schritte weit, jeder Weg zu einer Zelle im mittleren Chunk
## bleibt also innerhalb der Nachbarschaft. So braucht es keine fehleranfällige inkrementelle
## Lichtentfernung – nach einer Änderung werden die betroffenen Chunks einfach neu berechnet
## (im Worker-Thread, ca. 1–4 ms je Chunk).
##
## Regeln (an das klassische Vorbild angelehnt):
##   - Himmelslicht 15 oberhalb der Höhenkarte (erste Höhe ohne dämpfende/sperrende Blöcke darüber)
##   - nach unten: 15 bleibt in Luft 15; Wasser und Laub dämpfen um 1 je Block
##   - Ausbreitung zur Seite (und unter Überhängen): −1 je Luftzelle, −2 in Wasser/Laub
##   - feste Blöcke sperren
##
## Bereich: Mitte ± 14 Säulen (weiter reicht kein Licht in die Mitte hinein) = 44 Säulen, dazu ein Rand
## aus „Stein“ (spart Grenzprüfungen) → 46 × 46. Index (rx * 46 + rz) * 128 + y.

const B = preload("ww_blocks.gd")
const H := 128
const R := 46
const REACH := 14        ## Säulen über den mittleren Chunk hinaus
const OFF_X := R * H     ## 5888
const OFF_Z := H         ## 128


## blocks9 / skyh9 / lights9: je 9 Einträge, Index (dx + 1) * 3 + (dz + 1); lights9 = PackedInt32Array
## mit lokalen Zellindizes leuchtender Blöcke. Ergebnis: [sky, blk] für den mittleren Chunk.
static func compute(blocks9: Array, skyh9: Array, lights9: Array) -> Array:
	var cost := B.LIGHT_COST
	_templates()
	var wall: PackedByteArray = _wall
	var rb := PackedByteArray()   # Blöcke im Bereich
	var rs := PackedByteArray()   # Himmelslicht im Bereich
	var hmap := PackedInt32Array()
	hmap.resize(R * R)
	# Randzeilen
	for rz in R:
		rb.append_array(wall)
		rs.append_array(_sky_col[H])
		hmap[rz] = H
	for rx in range(1, R - 1):
		var gx := rx - 1 - REACH          # −14 … 29 relativ zum mittleren Chunk
		var cx := (gx + 16) / 16          # 0, 1, 2
		var lx := (gx + 16) % 16
		rb.append_array(wall)
		rs.append_array(_sky_col[H])
		hmap[rx * R] = H
		# drei zusammenhängende Spaltenstücke (14 + 16 + 14 Säulen) je Zeile
		for part in 3:
			var z_from := 16 - REACH if part == 0 else 0
			var z_to := REACH if part == 2 else 16
			var src: PackedByteArray = blocks9[cx * 3 + part]
			var col0 := (lx << 11) | (z_from << 7)
			rb.append_array(src.slice(col0, col0 + (z_to - z_from) * H))
			var sh: PackedByteArray = skyh9[cx * 3 + part]
			for lz in range(z_from, z_to):
				var h: int = sh[lx * 16 + lz]
				var rz := part * 16 + lz - (16 - REACH) + 1
				hmap[rx * R + rz] = h
				rs.append_array(_sky_col[h])
		rb.append_array(wall)
		rs.append_array(_sky_col[H])
		hmap[rx * R + R - 1] = H
	for rz in R:
		rb.append_array(wall)
		rs.append_array(_sky_col[H])
		hmap[(R - 1) * R + rz] = H

	var queue := PackedInt32Array()
	# Säulen-Durchgang: unter Wasser/Laub/Überhängen von oben nach unten dämpfen
	for rx in range(1, R - 1):
		for rz in range(1, R - 1):
			var h: int = hmap[rx * R + rz]
			if h <= 0:
				continue
			var base := (rx * R + rz) * H
			var k := rx * R + rz
			# Säulen mit gleich hohen Nachbarn (Meer, Inneres einer Baumkrone) geben seitlich nichts
			# Neues weiter – ihre Zellen müssen nicht in die Breitensuche
			var uniform: bool = hmap[k + R] == h and hmap[k - R] == h and hmap[k + 1] == h and hmap[k - 1] == h
			var level := 15
			var y := h - 1
			while y >= 0:
				var c := cost[rb[base + y]]
				if c == 0:
					break
				if c == 2 or level < 15:
					level -= 1
				if level <= 0:
					break
				rs[base + y] = level
				if not uniform:
					queue.append(base + y)
				y -= 1
	# Startzellen an Kanten: offene Zelle neben einer Säule, deren Zellen auf dieser Höhe im Schatten liegen
	for rx in range(1, R - 1):
		for rz in range(1, R - 1):
			var k := rx * R + rz
			var h: int = hmap[k]
			var hmax := maxi(maxi(hmap[k + R], hmap[k - R]), maxi(hmap[k + 1], hmap[k - 1]))
			if hmax <= h:
				continue
			var base := k * H
			for y in range(h, mini(hmax, H)):
				var i := base + y
				if (y < hmap[k + R] and cost[rb[i + OFF_X]] != 0) or (y < hmap[k - R] and cost[rb[i - OFF_X]] != 0) \
						or (y < hmap[k + 1] and cost[rb[i + OFF_Z]] != 0) or (y < hmap[k - 1] and cost[rb[i - OFF_Z]] != 0):
					queue.append(i)
	_spread(queue, rs, rb, cost, true)

	# Blocklicht
	var rl := PackedByteArray()
	rl.resize(R * R * H)
	var lq := PackedInt32Array()
	var emit := B.EMIT
	for ci in 9:
		var list: PackedInt32Array = lights9[ci]
		if list.is_empty():
			continue
		var src: PackedByteArray = blocks9[ci]
		var ox := (ci / 3) * 16 - (16 - REACH) + 1
		var oz := (ci % 3) * 16 - (16 - REACH) + 1
		for li in list:
			var e := emit[src[li]]
			if e == 0:
				continue
			var rx := ox + (li >> 11)
			var rz := oz + ((li >> 7) & 15)
			if rx < 1 or rz < 1 or rx > R - 2 or rz > R - 2:
				continue  # zu weit weg, erreicht die Mitte nicht
			var i := (rx * R + rz) * H + (li & 127)
			if e > rl[i]:
				rl[i] = e
				lq.append(i)
	if not lq.is_empty():
		_spread(lq, rl, rb, cost, false)

	# Mitte herausschneiden (Spalten in Chunk-Reihenfolge)
	var sky := PackedByteArray()
	var blk := PackedByteArray()
	var c0 := REACH + 1
	for lx in 16:
		var b0 := ((c0 + lx) * R + c0) * H
		sky.append_array(rs.slice(b0, b0 + 16 * H))
		blk.append_array(rl.slice(b0, b0 + 16 * H))
	return [sky, blk]


static var _sky_col: Array[PackedByteArray] = []   ## je Höhe h: unter h dunkel, ab h Himmelslicht 15
static var _wall := PackedByteArray()


## Vorlagen anlegen (im Hauptthread vor dem ersten Job)
static func _templates() -> void:
	if _sky_col.size() == H + 1:
		return
	var cols: Array[PackedByteArray] = []
	for h in H + 1:
		var a := PackedByteArray()
		a.resize(H)
		for y in range(h, H):
			a[y] = 15
		cols.append(a)
	var w := PackedByteArray()
	w.resize(H)
	w.fill(B.STONE)
	_wall = w
	_sky_col = cols


static func prepare() -> void:
	_templates()


## Breitensuche: jede Zelle gibt (Licht − Kosten des Nachbarn) weiter, wenn das heller ist.
static func _spread(queue: PackedInt32Array, light: PackedByteArray, rb: PackedByteArray, cost: PackedByteArray,
		sky: bool) -> void:
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var l := light[i]
		if l <= 1:
			continue
		var y := i & 127
		# unten (Himmelslicht 15 bleibt in Luft 15)
		if y > 0:
			var j := i - 1
			var c := cost[rb[j]]
			if c != 0:
				var nl := l - c
				if sky and l == 15 and c == 1:
					nl = 15
				if nl > light[j]:
					light[j] = nl
					queue.append(j)
		if y < H - 1:
			var j := i + 1
			var c := cost[rb[j]]
			if c != 0 and l - c > light[j]:
				light[j] = l - c
				queue.append(j)
		var j2 := i + OFF_X
		var c2 := cost[rb[j2]]
		if c2 != 0 and l - c2 > light[j2]:
			light[j2] = l - c2
			queue.append(j2)
		j2 = i - OFF_X
		c2 = cost[rb[j2]]
		if c2 != 0 and l - c2 > light[j2]:
			light[j2] = l - c2
			queue.append(j2)
		j2 = i + OFF_Z
		c2 = cost[rb[j2]]
		if c2 != 0 and l - c2 > light[j2]:
			light[j2] = l - c2
			queue.append(j2)
		j2 = i - OFF_Z
		c2 = cost[rb[j2]]
		if c2 != 0 and l - c2 > light[j2]:
			light[j2] = l - c2
			queue.append(j2)
