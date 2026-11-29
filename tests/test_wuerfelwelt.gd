extends SceneTree
## Tests für Würfelwelt (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_wuerfelwelt.gd
##
## Register (Blöcke, Gegenstände, Rezepte, Texturen, Klänge), Generator (deterministisch, Biome, Höhlen,
## Erze, Bäume, Tiere, Spawn), Licht (Himmel, Fackel, Höhle), Mesher (Flächen, Glas, Pflanzen, Wasser),
## Welt (Nachladen, Blöcke setzen, Licht-Aktualisierung, Entladen, Chunk-Dateien), Wasser, fallender Sand,
## Spieler (Fallen, Wände, Springen, Schleichen, Schwimmen, Fliegen, Fallschaden), Hunger und Leben,
## Abbauen (Zeiten, Ertrag, Werkzeugstufen), Inventar, Rezepte, Ofen, Farmen, Tiere (Anlocken, Zucht,
## Scheren, Melken, Eier, Fleisch), Spielmodus-Wechsel, Spielstände, Ablauf, Rechenzeit.

const B := preload("res://games/wuerfelwelt/ww_blocks.gd")
const SEED := 4242
const DT := 1.0 / 90.0

var failures := 0
var checks := 0
var perf := {}


func _initialize() -> void:
	await process_frame
	WWSave.dir = "user://test_wuerfelwelt"
	WWSave.delete_slot(1)
	WWSave.delete_slot(2)
	WWSave.delete_slot(3)
	WWBlocks.init()
	WWItems.init()
	WWRecipes.init()
	WWTex.build()
	WWIcons.build()
	_test_registry()
	_test_generator()
	_test_light()
	_test_mesher()
	await _test_world()
	await _test_player_and_rules()
	_test_inventory_and_crafting()
	_test_saves()
	await _test_flow()
	_test_performance()
	_cleanup()
	print("")
	print("%d Prüfungen, %d Fehler" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(ok: bool, msg: String) -> void:
	checks += 1
	if ok:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FEHL ", msg)


func _cleanup() -> void:
	for s in [1, 2, 3]:
		WWSave.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(WWSave.dir))


# --- Register --------------------------------------------------------------------------------

func _test_registry() -> void:
	print("Register")
	var unknown := WWTex.layer("unbekannt")
	var bad_tex := []
	for id in B.COUNT:
		if B.DEFINED[id] == 0:
			continue
		if B.RENDER[id] == B.Render.NONE:
			continue
		for f in 6:
			if B.TEX[id * 6 + f] == unknown:
				bad_tex.append(B.NAMES[id])
	check(bad_tex.is_empty(), "alle Blöcke haben eigene Texturen %s" % str(bad_tex))
	var undefined := 0
	for id in B.COUNT:
		if B.DEFINED[id] == 0:
			undefined += 1
	check(undefined == 0, "Block-IDs 0–%d lückenlos vergeben" % (B.COUNT - 1))
	check(B.DEFINED[200] == 0 and B.HARDNESS[200] < 0.0 and not B.breakable(200, false), "unbekannte ID: unzerstörbar (bleibt erhalten)")
	check(WWTex.images.size() == WWTex.NAMES.size() and WWTex.array != null, "Texturatlas mit %d Ebenen" % WWTex.images.size())
	var bad_items := []
	for id in B.COUNT:
		var it := B.ITEM[id]
		if it != "" and not WWItems.has(it):
			bad_items.append(it)
	check(bad_items.is_empty(), "jeder Block-Gegenstand ist registriert %s" % str(bad_items))
	var bad_rec := []
	for r in WWRecipes.list:
		if not WWItems.has(r["out"]):
			bad_rec.append(r["out"])
		for ing in r["ins"]:
			if not WWItems.has(ing[0]) and not WWRecipes.GROUPS.has(ing[0]):
				bad_rec.append(ing[0])
	for k in WWRecipes.SMELT:
		if not WWItems.has(k) or not WWItems.has(WWRecipes.SMELT[k]):
			bad_rec.append(k)
	check(bad_rec.is_empty(), "Rezepte und Ofen nutzen nur bekannte Gegenstände %s" % str(bad_rec))
	check(WWRecipes.list.size() >= 40, "Rezeptliste mit %d Rezepten" % WWRecipes.list.size())
	var no_icon := []
	for id in WWItems.order:
		if WWIcons.rect(id) == WWIcons.rect("?") and id != "?":
			no_icon.append(id)
	check(no_icon.is_empty(), "Symbol für jeden Gegenstand (%d)" % WWItems.order.size())
	var sounds := ["ww_menu_move", "ww_menu_accept", "ww_menu_back", "ww_nope", "ww_craft", "ww_pickup", "ww_hurt",
		"ww_splash", "ww_glass", "ww_tool_break", "ww_eat", "ww_drink", "ww_burp", "ww_hoe", "ww_place_soft",
		"ww_bucket_fill", "ww_bucket_empty", "ww_chest_open", "ww_chest_close", "ww_schaf", "ww_kuh", "ww_huhn",
		"ww_schwein", "ww_shear", "ww_milk", "ww_egg", "ww_poof", "music_wuerfelwelt"]
	for g in ["stone", "wood", "gravel", "sand", "grass", "glass", "wool", "snow"]:
		sounds.append("ww_dig_" + g)
	var missing := []
	for snd in sounds:
		if not ResourceLoader.exists("res://audio/%s.wav" % snd):
			missing.append(snd)
	check(missing.is_empty(), "alle %d Klänge vorhanden %s" % [sounds.size(), str(missing)])
	check(WWItems.def("eisen_spitzhacke")["name"] == "Eisenspitzhacke" and WWItems.def("holz_axt")["name"] == "Holzaxt",
		"Werkzeugnamen deutsch zusammengesetzt (Eisenspitzhacke, Holzaxt)")


# --- Generator -------------------------------------------------------------------------------

func _test_generator() -> void:
	print("Generator")
	var g := WWGen.new(SEED)
	var a := g.generate(3, -2)
	var b := WWGen.new(SEED).generate(3, -2)
	check(a["blocks"] == b["blocks"], "gleicher Seed → gleicher Chunk")
	var c := WWGen.new(SEED + 1).generate(3, -2)
	check(a["blocks"] != c["blocks"], "anderer Seed → andere Welt")
	var bl: PackedByteArray = a["blocks"]
	check(bl.size() == 16 * 16 * 128, "Chunk 16 × 16 × 128")
	var bedrock := true
	for col in 256:
		if bl[(col >> 4) * 2048 + (col & 15) * 128] != B.BEDROCK:
			bedrock = false
	check(bedrock, "Grundgestein in y = 0")
	# Statistik über einige Chunks
	var counts := {}
	var trees := 0
	var caves := 0
	var mobs := 0
	var biomes := {}
	for cx in range(-6, 6, 2):
		for cz in range(-6, 6, 2):
			var d := g.generate(cx, cz)
			var blocks: PackedByteArray = d["blocks"]
			mobs += (d["mobs"] as Array).size()
			biomes[g.biome_at(cx * 16 + 8, cz * 16 + 8)] = true
			for i in blocks.size():
				var v := blocks[i]
				counts[v] = int(counts.get(v, 0)) + 1
			for col in 256:
				var base := (col >> 4) * 2048 + (col & 15) * 128
				var top: int = d["top"][col]
				for y in range(5, maxi(5, top - 8)):
					if blocks[base + y] == B.AIR:
						caves += 1
						break
	for ore in [B.COAL_ORE, B.IRON_ORE]:
		check(int(counts.get(ore, 0)) > 50, "%s kommt vor (%d)" % [B.NAMES[ore], int(counts.get(ore, 0))])
	trees = int(counts.get(B.LOG_OAK, 0)) + int(counts.get(B.LOG_BIRCH, 0)) + int(counts.get(B.LOG_SPRUCE, 0))
	check(trees > 20, "Bäume wachsen (%d Stammblöcke)" % trees)
	check(caves > 50, "Höhlen unter der Oberfläche (%d Säulen)" % caves)
	check(int(counts.get(B.WATER, 0)) > 0 or int(counts.get(B.SAND, 0)) > 0, "Wasser oder Sand vorhanden")
	check(biomes.size() >= 2, "mehrere Biome (%d)" % biomes.size())
	var sp := g.find_spawn()
	var spawn_bio := g.biome_at(sp.x, sp.z)
	check(sp.y > B.SEA and spawn_bio in [WWGen.Biome.PLAINS, WWGen.Biome.FOREST, WWGen.Biome.BIRCH],
		"Startpunkt an Land (%s, y = %d)" % [WWGen.BIOME_NAMES[spawn_bio], sp.y])
	# Tiere: in irgendeinem Chunk
	var any_mobs := mobs > 0
	if not any_mobs:
		for i in 80:
			if not (g.generate(i, i * 3)["mobs"] as Array).is_empty():
				any_mobs = true
				break
	check(any_mobs, "Tierherden beim Erzeugen")
	# Bäume über Chunkgrenzen: Stamm in einem Chunk → Krone ragt korrekt hinüber (deterministisch)
	var t := g.trees_of(0, 0)
	check(t == WWGen.new(SEED).trees_of(0, 0), "Baumliste je Chunk deterministisch")


# --- Licht ------------------------------------------------------------------------------------

func _blank9() -> Array:
	var out := []
	for i in 9:
		var a := PackedByteArray()
		a.resize(16 * 16 * 128)
		out.append(a)
	return out


func _light_of(blocks9: Array, lights: PackedInt32Array) -> Array:
	var sh := []
	var l9 := []
	for i in 9:
		sh.append(WWGen.compute_sky_h(blocks9[i]))
		l9.append(lights if i == 4 else PackedInt32Array())
	return WWLight.compute(blocks9, sh, l9)


func _test_light() -> void:
	print("Licht")
	var b9 := _blank9()
	# Boden aus Stein bis y = 40 überall
	for i in 9:
		var a: PackedByteArray = b9[i]
		for col in 256:
			for y in 41:
				a[(col >> 4) * 2048 + (col & 15) * 128 + y] = B.STONE
	# Höhle im mittleren Chunk: Luftraum y 10–14, x/z 4–11, ganz umschlossen
	var mid: PackedByteArray = b9[4]
	for x in range(4, 12):
		for z in range(4, 12):
			for y in range(10, 15):
				mid[WWChunk.idx(x, y, z)] = B.AIR
	var r := _light_of(b9, PackedInt32Array())
	var sky: PackedByteArray = r[0]
	check(sky[WWChunk.idx(8, 41, 8)] == 15 and sky[WWChunk.idx(8, 100, 8)] == 15, "Himmelslicht 15 über dem Boden")
	check(sky[WWChunk.idx(8, 12, 8)] == 0, "geschlossene Höhle ist dunkel")
	# Fackel in der Höhle
	var ti := WWChunk.idx(8, 10, 8)
	mid[ti] = B.TORCH
	r = _light_of(b9, PackedInt32Array([ti]))
	var blk: PackedByteArray = r[1]
	check(blk[ti] == 14 and blk[WWChunk.idx(9, 10, 8)] == 13 and blk[WWChunk.idx(11, 10, 8)] == 11,
		"Fackel: 14, daneben 13, drei weiter 11")
	check(blk[WWChunk.idx(8, 30, 8)] == 0, "Stein sperrt Fackellicht")
	# Öffnung nach oben: Schacht bei x = 4 … 5
	for y in range(15, 41):
		mid[WWChunk.idx(4, y, 4)] = B.AIR
	mid[ti] = B.AIR
	r = _light_of(b9, PackedInt32Array())
	sky = r[0]
	check(sky[WWChunk.idx(4, 14, 4)] == 15, "senkrechter Schacht: volles Himmelslicht bis unten")
	check(sky[WWChunk.idx(6, 12, 6)] > 0 and sky[WWChunk.idx(6, 12, 6)] < 15, "Licht fällt seitlich in die Höhle (%d)" % sky[WWChunk.idx(6, 12, 6)])
	# Wasser dämpft
	var w9 := _blank9()
	for i in 9:
		var a: PackedByteArray = w9[i]
		for col in 256:
			var base := (col >> 4) * 2048 + (col & 15) * 128
			for y in 30:
				a[base + y] = B.STONE
			for y in range(30, 40):
				a[base + y] = B.WATER
	r = _light_of(w9, PackedInt32Array())
	sky = r[0]
	check(sky[WWChunk.idx(8, 39, 8)] == 14 and sky[WWChunk.idx(8, 30, 8)] == 5, "unter Wasser je Block 1 dunkler (14 … 5)")


# --- Mesher -----------------------------------------------------------------------------------

func _faces(sec: Dictionary, key: String) -> int:
	var arr: Array = sec[key]
	if arr.is_empty():
		return 0
	return (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 6


func _mesh_one(setup: Callable) -> Dictionary:
	var b9 := _blank9()
	setup.call(b9[4])
	var s9 := []
	var l9 := []
	for i in 9:
		var s := PackedByteArray()
		s.resize(16 * 16 * 128)
		s.fill(15)
		s9.append(s)
		var l := PackedByteArray()
		l.resize(16 * 16 * 128)
		l9.append(l)
	var res := WWMesher.build(b9, s9, l9, 1 << 2)
	return res[0]


func _test_mesher() -> void:
	print("Mesher")
	var one := _mesh_one(func(a: PackedByteArray) -> void: a[WWChunk.idx(5, 40, 5)] = B.STONE)
	check(_faces(one, "op") == 6, "einzelner Block: 6 Flächen")
	var two := _mesh_one(func(a: PackedByteArray) -> void:
		a[WWChunk.idx(5, 40, 5)] = B.STONE
		a[WWChunk.idx(6, 40, 5)] = B.STONE)
	check(_faces(two, "op") == 10, "zwei Blöcke nebeneinander: 10 Flächen")
	var glass := _mesh_one(func(a: PackedByteArray) -> void:
		a[WWChunk.idx(5, 40, 5)] = B.GLASS
		a[WWChunk.idx(6, 40, 5)] = B.GLASS)
	check(_faces(glass, "op") == 10, "Glas an Glas: innere Flächen entfallen")
	var plant := _mesh_one(func(a: PackedByteArray) -> void: a[WWChunk.idx(5, 40, 5)] = B.FLOWER_RED)
	check(_faces(plant, "op") == 4, "Blume: zwei gekreuzte, beidseitige Flächen")
	var crop := _mesh_one(func(a: PackedByteArray) -> void: a[WWChunk.idx(5, 40, 5)] = B.WHEAT + 2)
	check(_faces(crop, "op") == 8, "Weizen: vier Flächen im #-Muster, beidseitig")
	var water := _mesh_one(func(a: PackedByteArray) -> void:
		for x in range(4, 8):
			a[WWChunk.idx(x, 40, 5)] = B.WATER)
	check(_faces(water, "wa") == 4 * 6 - 6 and _faces(water, "op") == 0, "Wasser: eigene Gruppe, keine Flächen zwischen Wasser")
	var torch := _mesh_one(func(a: PackedByteArray) -> void: a[WWChunk.idx(5, 40, 5)] = B.TORCH)
	check(_faces(torch, "op") == 5, "Fackel: schmaler Quader (4 Seiten + Deckel)")
	# AO: Block in einer Ecke bekommt dunklere Ecken
	var corner := _mesh_one(func(a: PackedByteArray) -> void:
		a[WWChunk.idx(5, 40, 5)] = B.STONE
		a[WWChunk.idx(5, 41, 6)] = B.STONE)
	var cols: PackedColorArray = corner["op"][Mesh.ARRAY_COLOR]
	var min_ao := 1.0
	for col in cols:
		min_ao = minf(min_ao, col.b)
	check(min_ao < 0.9, "Umgebungsverdeckung an Kanten (AO %.2f)" % min_ao)


# --- Welt -------------------------------------------------------------------------------------

func _settle(w: WWWorld, max_frames := 6000) -> void:
	var f := 0
	while (w.pending_jobs() > 0 or w._need_scan) and f < max_frames:
		await process_frame
		f += 1


func _make_world(view := 3) -> WWWorld:
	var w := WWWorld.new()
	w.setup(SEED, "")
	w.view_radius = view
	root.add_child(w)
	return w


## Ebene Testfläche: Stein bis y0, darüber Luft (size × size um c)
func _flat(w: WWWorld, c: Vector3i, size: int, y0: int) -> void:
	w.begin_batch()
	for x in range(c.x - size, c.x + size + 1):
		for z in range(c.z - size, c.z + size + 1):
			for y in range(y0 - 2, y0 + 1):
				w.set_block(x, y, z, B.STONE, false)
			for y in range(y0 + 1, y0 + 12):
				w.set_block(x, y, z, B.AIR, false)
	w.end_batch()


func _test_world() -> void:
	print("Welt")
	var w := _make_world(3)
	var sp := WWGen.new(SEED).find_spawn()
	w.set_center_pos(Vector3(sp))
	var t0 := Time.get_ticks_msec()
	var f := 0
	while not w.area_ready(2) and f < 6000:
		await process_frame
		f += 1
	check(w.area_ready(2), "Umkreis 2 erzeugt, beleuchtet, dargestellt (%d ms)" % (Time.get_ticks_msec() - t0))
	await _settle(w)
	check(w.chunks.size() >= 49, "Chunks um den Spieler geladen (%d)" % w.chunks.size())
	var rs := w.render_stats()
	perf["render"] = rs
	check(rs["calls"] > 0 and rs["tris"] > 1000, "Darstellung erzeugt (%d Dreiecke, %d Zeichenaufrufe)" % [rs["tris"], rs["calls"]])
	check(w.get_block(sp.x, sp.y - 1, sp.z) != B.AIR, "Boden unter dem Startpunkt")
	var c := Vector3i(sp.x, 70, sp.z)
	_flat(w, c, 10, 70)
	await _settle(w)
	check(w.get_block(c.x, 70, c.z) == B.STONE and w.get_block(c.x, 71, c.z) == B.AIR, "Blöcke setzen und lesen")
	check(w.light_at(c.x, 71, c.z).x == 15, "Himmelslicht auf der Fläche")
	# Fackel unter einem Dach
	for x in range(c.x - 2, c.x + 3):
		for z in range(c.z - 2, c.z + 3):
			w.set_block(x, 74, z, B.STONE, false)
	w.set_block(c.x, 71, c.z, B.TORCH)
	await _settle(w)
	check(w.light_at(c.x, 71, c.z).y == 14 and w.light_at(c.x + 1, 71, c.z).y == 13, "Fackel leuchtet nach dem Setzen (14/13)")
	check(w.light_at(c.x, 73, c.z).x < 15, "unter dem Dach weniger Himmelslicht (%d)" % int(w.light_at(c.x, 73, c.z).x))
	w.set_block(c.x, 71, c.z, B.AIR)
	await _settle(w)
	check(w.light_at(c.x + 1, 71, c.z).y == 0, "Fackel entfernt → Blocklicht weg")
	# Strahl
	var hit := w.raycast(Vector3(c.x + 0.5, 72.6, c.z + 0.5), Vector3(0, -1, 0), 5.0)
	check(not hit.is_empty() and hit["pos"] == Vector3i(c.x, 70, c.z) and hit["normal"] == Vector3i(0, 1, 0),
		"Strahl trifft den Boden von oben")
	# Fallender Sand
	w.set_block(c.x + 3, 74, c.z + 3, B.SAND)
	check(w.get_block(c.x + 3, 74, c.z + 3) == B.AIR, "Sand in der Luft beginnt zu fallen")
	for i in 120:
		w._update_falling(DT)
	check(w.get_block(c.x + 3, 71, c.z + 3) == B.SAND, "Sand landet auf dem Boden")
	# Wasser fließt in eine Rinne und versiegt ohne Quelle
	for x in range(c.x + 5, c.x + 10):
		w.set_block(x, 70, c.z, B.AIR, false)
	w.set_block(c.x + 5, 70, c.z, B.WATER)
	for i in 12:
		w._water_step()
	var flowed := 0
	for x in range(c.x + 6, c.x + 10):
		if B.is_water(w.get_block(x, 70, c.z)):
			flowed += 1
	check(flowed == 4, "Wasser fließt die Rinne entlang (%d von 4)" % flowed)
	check(B.is_water(w.get_block(c.x + 5, 71, c.z)) == false, "Wasser steigt nicht nach oben")
	w.set_block(c.x + 5, 70, c.z, B.AIR)
	for i in 30:
		w._water_step()
	var left := 0
	for x in range(c.x + 5, c.x + 10):
		if B.is_water(w.get_block(x, 70, c.z)):
			left += 1
	check(left == 0, "ohne Quelle versiegt das Wasser")
	# Pflanze verliert den Halt
	w.set_block(c.x - 3, 71, c.z, B.GRASS)
	w.set_block(c.x - 3, 72, c.z, B.FLOWER_RED)
	var dropped := []
	w.drop_handler = func(_p: Vector3, id: String, n: int, _w: int) -> void: dropped.append([id, n])
	w.set_block(c.x - 3, 71, c.z, B.AIR)
	check(w.get_block(c.x - 3, 72, c.z) == B.AIR and dropped.size() == 1 and dropped[0][0] == "mohn", "Blume ohne Erde fällt ab (Mohn)")
	# Setzling wächst zu einem Baum
	w.set_block(c.x - 5, 71, c.z - 5, B.GRASS)
	w.set_block(c.x - 5, 72, c.z - 5, B.SAPLING_OAK)
	check(w.grow_tree(c.x - 5, 72, c.z - 5, 0) and w.get_block(c.x - 5, 72, c.z - 5) == B.LOG_OAK, "Setzling wird zu einer Eiche")
	await _settle(w)
	# Chunk-Datei: speichern und lesen
	var tmp := "user://test_wuerfelwelt/chunk_test"
	WWSave._remove_tree(ProjectSettings.globalize_path(tmp))  # Reste eines abgebrochenen Laufs
	w.save_dir = tmp
	var ch := w.chunk_at(c.x, c.z)
	ch.block_entities[5] = {"art": "truhe", "inv": [["stein", 3, 0]]}
	check(w.save_chunk(ch), "Chunk speichern")
	var back := WWWorld.read_chunk_file(WWWorld.chunk_path(tmp, ch.key))
	check(not back.is_empty() and back["blocks"] == ch.blocks and back["be"][5]["inv"][0][0] == "stein", "Chunk-Datei: Blöcke und Truhe zurückgelesen")
	var path := WWWorld.chunk_path(tmp, ch.key)
	var fbad := FileAccess.open(path, FileAccess.WRITE)
	fbad.store_string("kaputt")
	fbad.close()
	check(WWWorld.read_chunk_file(path).is_empty() and FileAccess.file_exists(path + ".kaputt"), "unlesbare Chunk-Datei: leise verworfen, Kopie behalten")
	w.save_dir = ""
	WWSave._remove_tree(ProjectSettings.globalize_path(tmp))
	# Entladen beim Wegbewegen
	var before := w.chunks.size()
	w.set_center_pos(Vector3(sp) + Vector3(16 * 20, 0, 0))
	check(not w.chunks.has(Vector2i(sp.x >> 4, sp.z >> 4)), "ferne Chunks werden entladen (%d → %d)" % [before, w.chunks.size()])
	await _settle(w)
	w.shutdown()
	w.queue_free()
	await process_frame


# --- Spieler, Regeln, Tiere --------------------------------------------------------------------

func _step(p: WWPlayer, n: int, inp: Dictionary = {}) -> void:
	for i in n:
		p.step(DT, inp)


func _test_player_and_rules() -> void:
	print("Spieler")
	var w := _make_world(2)
	var sp := WWGen.new(SEED).find_spawn()
	var c := Vector3i(sp.x, 70, sp.z)
	w.set_center_pos(Vector3(c))
	var f := 0
	while not w.area_ready(1) and f < 6000:
		await process_frame
		f += 1
	_flat(w, c, 12, 70)
	await _settle(w)
	var p := WWPlayer.new(w)
	p.place_at(Vector3(c.x + 0.5, 74.0, c.z + 0.5))
	_step(p, 120)
	check(p.on_ground and absf(p.pos.y - 71.0) < 0.01, "fällt und landet auf dem Boden (y = %.2f)" % p.pos.y)
	check(p.health == WWPlayer.MAX_HEALTH, "3 Blöcke Fall: kein Schaden")
	# Wand
	w.set_block(c.x + 2, 71, c.z, B.STONE)
	w.set_block(c.x + 2, 72, c.z, B.STONE)
	p.yaw = -PI / 2.0  # Blick nach +x
	_step(p, 120, {"move": Vector2(0, 1)})
	check(p.pos.x < c.x + 2 - WWPlayer.HW + 0.01 and p.pos.x > c.x + 1.5, "läuft nicht durch eine Wand (x = %.2f)" % p.pos.x)
	# Springen: Höhe ≈ 1,25
	p.place_at(Vector3(c.x - 3.5, 71.0, c.z + 0.5))
	_step(p, 5)
	var max_y := 0.0
	var jumped := false
	for i in 60:
		p.step(DT, {"jump": not jumped})
		jumped = true
		max_y = maxf(max_y, p.pos.y - 71.0)
	check(max_y > 1.1 and max_y < 1.4, "Sprunghöhe %.2f Blöcke" % max_y)
	# Schleichen: fällt nicht von der Kante
	for x in range(c.x - 12, c.x + 13):
		for z in range(c.z + 4, c.z + 9):
			w.set_block(x, 70, z, B.AIR, false)
			w.set_block(x, 69, z, B.AIR, false)
	p.place_at(Vector3(c.x + 0.5, 71.0, c.z + 3.0))
	_step(p, 5)
	p.yaw = PI  # Blick nach +z
	_step(p, 200, {"move": Vector2(0, 1), "sneak": true})
	check(p.on_ground and p.pos.y > 70.9 and p.pos.z < c.z + 4.35, "Schleichen: bleibt an der Kante stehen (z = %.2f)" % p.pos.z)
	# Fallschaden: 10 Blöcke tief
	p.place_at(Vector3(c.x + 0.5, 81.0, c.z + 0.5))
	_step(p, 200)
	check(p.health == WWPlayer.MAX_HEALTH - 7, "Fall aus 10 Blöcken: 7 Schaden (%d)" % (WWPlayer.MAX_HEALTH - p.health))
	p.health = WWPlayer.MAX_HEALTH
	p.creative = true
	p.place_at(Vector3(c.x + 0.5, 85.0, c.z + 0.5))
	_step(p, 200)
	check(p.health == WWPlayer.MAX_HEALTH, "Kreativ: kein Fallschaden")
	# Fliegen: zweimal springen
	p.step(DT, {"jump": true})
	p.step(DT, {})
	p.step(DT, {"jump": true})
	check(p.flying, "Kreativ: zweimal springen = fliegen")
	_step(p, 90, {"jump": true})
	check(p.pos.y > 74.0, "Fliegen: A hält steigt (y = %.1f)" % p.pos.y)
	p.creative = false
	p.step(DT, {})
	check(not p.flying, "im Überleben kein Fliegen")
	_step(p, 300)
	# Schwimmen und Ertrinken
	# ummauertes Becken (3 × 3 Wasser, 5 tief, Boden und Wände aus Stein)
	for x in range(c.x - 2, c.x + 3):
		for z in range(c.z - 2, c.z + 3):
			w.set_block(x, 65, z, B.STONE, false)
			for y in range(66, 71):
				var wall: bool = absi(x - c.x) == 2 or absi(z - c.z) == 2
				w.set_block(x, y, z, B.STONE if wall else B.WATER, false)
	p.place_at(Vector3(c.x + 0.5, 66.2, c.z + 0.5))
	_step(p, 10)
	var y0 := p.pos.y
	_step(p, 90, {"jump": true})
	check(p.in_water and p.pos.y > y0 + 1.0, "Schwimmen: A hält nach oben (%.1f → %.1f)" % [y0, p.pos.y])
	p.place_at(Vector3(c.x + 0.5, 66.0, c.z + 0.5))
	p.health = 20
	for i in int(22.0 / DT):
		p.step(DT, {})
	check(p.head_in_water and p.air <= 0.0 and p.health < 20 and p.health > 0,
		"Ertrinken nach 15 s ohne Luft (Leben %d, Luft %.1f, Kopf im Wasser %s, y %.2f)" % [p.health, p.air, str(p.head_in_water), p.pos.y])
	# Hunger
	print("Hunger und Leben")
	var h := WWPlayer.new(w)
	h.place_at(Vector3(c.x - 6.5, 71.0, c.z - 6.5))
	h.saturation = 0.0
	h.exhaustion = 0.0
	h.hunger = 20
	for i in int(3.0 / DT):
		h.step(DT, {"move": Vector2(0, 1), "sprint": true})
	check(h.exhaustion > 0.5 or h.hunger < 20, "Sprinten macht hungrig (Erschöpfung %.2f)" % h.exhaustion)
	h.hunger = 5
	h.eat(int(WWItems.def("brot")["food"]), float(WWItems.def("brot")["sat"]))
	check(h.hunger == 10 and h.saturation > 0.0, "Brot: +5 Hunger")
	h.hunger = 20
	h.health = 10
	for i in int(8.5 / DT):
		h.step(DT, {})
	check(h.health == 12, "volle Sättigung heilt (1 je 4 s, Leben %d)" % h.health)
	h.hunger = 0
	h.saturation = 0.0
	h.health = 3
	for i in int(30.0 / DT):
		h.step(DT, {})
	check(h.health == 1 and not h.dead, "Verhungern bis höchstens ein halbes Herz (nie tödlich)")
	check(h.can_eat(), "hungrig: Essen möglich")
	h.hunger = 20
	check(not h.can_eat(), "satt: kein Essen")
	# Abbauen
	print("Abbauen")
	check(is_equal_approx(WWItems.break_time(B.STONE, ""), 7.5), "Stein mit der Hand: 7,5 s")
	check(is_equal_approx(WWItems.break_time(B.STONE, "holz_spitzhacke"), 1.125), "Stein mit Holzspitzhacke: 1,1 s")
	check(WWItems.break_time(B.DIRT, "eisen_schaufel") < WWItems.break_time(B.DIRT, ""), "Schaufel gräbt Erde schneller")
	var rng := RandomNumberGenerator.new()
	check(WWItems.drops(B.STONE, "", rng).is_empty() and WWItems.drops(B.STONE, "holz_spitzhacke", rng)[0][0] == "pflasterstein",
		"Stein: nur mit Spitzhacke → Pflasterstein")
	check(WWItems.drops(B.IRON_ORE, "holz_spitzhacke", rng).is_empty() and WWItems.drops(B.IRON_ORE, "stein_spitzhacke", rng)[0][0] == "eisenerz",
		"Eisenerz braucht mindestens Steinspitzhacke")
	check(WWItems.drops(B.CRYSTAL_ORE, "eisen_spitzhacke", rng)[0][0] == "kristall", "Kristallerz mit Eisenspitzhacke → Kristall")
	check(WWItems.drops(B.GRASS, "", rng)[0][0] == "erde" and WWItems.drops(B.WHEAT + 3, "", rng)[0][0] == "weizen", "Gras → Erde, reifer Weizen → Weizen")
	check(WWItems.drops(B.LEAVES_OAK, "schere", rng)[0][0] == "eichenlaub", "Schere sammelt Laub")
	# Farmen
	print("Farmen")
	w.set_block(c.x - 8, 70, c.z - 8, B.FARMLAND)
	w.set_block(c.x - 8, 71, c.z - 8, B.WHEAT)
	var ch := w.chunk_at(c.x - 8, c.z - 8)
	await _settle(w)
	for i in 60:
		w._tick_chunk(ch, 60.0)
		if w.get_block(c.x - 8, 71, c.z - 8) == B.WHEAT + 3:
			break
	check(w.get_block(c.x - 8, 71, c.z - 8) == B.WHEAT + 3, "Weizen wächst auf dem Acker bis zur Reife")
	w.set_block(c.x - 8, 72, c.z - 8, B.STONE)
	w.set_block(c.x - 9, 71, c.z - 8, B.WATER, false)
	for i in 40:
		w._tick_farmland(c.x - 8, 70, c.z - 8, w.get_block(c.x - 8, 70, c.z - 8))
	check(w.get_block(c.x - 8, 70, c.z - 8) == B.FARMLAND_WET, "Acker neben Wasser wird feucht")
	await _test_animals(w, c)
	await _test_game_rules(w, c)
	w.shutdown()
	w.queue_free()
	await process_frame


class FakeGame extends Node:
	var drops: Array = []
	var particles := FakeParticles.new()

	func spawn_drop(_p: Vector3, id: String, n: int, _w: int) -> void:
		drops.append([id, n])

	func sfx_at(_n: String, _p: Vector3, _pitch := 1.0) -> void:
		pass


class FakeParticles extends RefCounted:
	func hearts(_p: Vector3, _n := 4) -> void:
		pass

	func poof(_p: Vector3) -> void:
		pass


func _test_animals(w: WWWorld, c: Vector3i) -> void:
	print("Tiere")
	var fg := FakeGame.new()
	root.add_child(fg)
	var mobs := WWMobs.new()
	root.add_child(mobs)
	mobs.setup(w, fg)
	var player := WWPlayer.new(w)
	player.place_at(Vector3(c.x + 0.5, 71.0, c.z + 0.5))
	var sheep := mobs.spawn("schaf", Vector3(c.x + 6.5, 71.0, c.z + 0.5))
	for i in 360:
		mobs.step(DT, player, "weizen")
	check(sheep.pos.distance_to(player.pos) < 3.2, "Weizen in der Hand lockt das Schaf an (%.1f Blöcke)" % sheep.pos.distance_to(player.pos))
	var pig := mobs.spawn("schwein", Vector3(c.x - 6.5, 71.0, c.z + 0.5))
	for i in 180:
		mobs.step(DT, player, "weizen")
	check(pig.pos.distance_to(player.pos) > 3.5, "Schwein folgt nicht dem Weizen (nur Karotten)")
	pig.pos = Vector3(c.x - 6.5, 71.0, c.z + 0.5)
	pig.vel = Vector3.ZERO
	pig.has_target = false
	for i in 360:
		mobs.step(DT, player, "karotte")
	check(pig.pos.distance_to(player.pos) < 3.2, "Karotte lockt das Schwein an (%.1f Blöcke)" % pig.pos.distance_to(player.pos))
	# Zucht
	var s2 := mobs.spawn("schaf", sheep.pos + Vector3(2.0, 0, 0))
	check(mobs.use(sheep, "weizen") == "fuettern" and mobs.use(s2, "weizen") == "fuettern", "zwei Schafe gefüttert")
	var n0 := mobs.animals.size()
	for i in 400:
		mobs.step(DT, player, "")
	check(mobs.animals.size() == n0 + 1 and (mobs.animals[-1] as WWMobs.Animal).baby(), "zwei gefütterte Schafe bekommen ein Lamm")
	check(mobs.use(sheep, "weizen") == "", "nach der Zucht 5 Minuten Pause")
	var lamb: WWMobs.Animal = mobs.animals[-1]
	var age0 := lamb.age
	mobs.use(lamb, "weizen")
	check(lamb.age >= age0 + WWMobs.GROW_TIME * 0.1 - 0.01, "Füttern lässt das Lamm schneller wachsen")
	# Scheren
	fg.drops.clear()
	check(mobs.use(sheep, "schere") == "scheren" and sheep.sheared and fg.drops.size() == 1 and str(fg.drops[0][0]).begins_with("wolle_"),
		"Schere: Schaf gibt Wolle")
	check(mobs.use(sheep, "schere") == "", "geschorenes Schaf gibt keine Wolle mehr")
	# Melken
	var cow := mobs.spawn("kuh", Vector3(c.x + 0.5, 71.0, c.z + 6.5))
	check(mobs.use(cow, "eimer") == "melken", "Eimer an der Kuh: Milch")
	# Eier
	var hen := mobs.spawn("huhn", Vector3(c.x - 3.5, 71.0, c.z - 3.5))
	hen.egg_t = 0.01
	fg.drops.clear()
	mobs.step(DT, player, "")
	check(fg.drops.size() == 1 and fg.drops[0][0] == "ei", "Huhn legt ein Ei")
	# Fleisch
	fg.drops.clear()
	for k in 6:
		mobs.hit(cow, 2, player.pos)
	check(not mobs.animals.has(cow) and fg.drops.size() >= 1 and fg.drops[0][0] == "rohes_rindfleisch", "besiegte Kuh lässt Rindfleisch fallen")
	# Speichern im Chunk
	var key := Vector2i(floori(sheep.pos.x) >> 4, floori(sheep.pos.z) >> 4)
	var saved := mobs.mobs_in_chunk(key)
	check(not saved.is_empty() and saved[0]["art"] in ["schaf", "schwein", "huhn"], "Tiere werden mit ihrem Chunk gespeichert")
	var copy := mobs.spawn_from(mobs.to_dict(sheep))
	check(copy.kind == "schaf" and copy.sheared == sheep.sheared and copy.color == sheep.color, "Tier aus gespeicherten Daten")
	mobs.queue_free()
	fg.queue_free()
	await process_frame


func _test_game_rules(w: WWWorld, c: Vector3i) -> void:
	print("Spielregeln im Spiel")
	var game: Node = load("res://games/wuerfelwelt/wuerfelwelt.tscn").instantiate()
	game._test_mode = true
	game.player_input = false
	root.add_child(game)
	await process_frame
	game.start_menu.close()
	game.meta = WWSave.defaults()
	game._start(SEED, "")
	var gw: WWWorld = game.world
	var gc := Vector3i(c.x, 70, c.z)
	var f := 0
	while not gw.area_ready(2) and f < 6000:
		await process_frame
		f += 1
	_flat(gw, gc, 10, 70)
	await _settle(gw)
	var p: WWPlayer = game.player
	p.place_at(Vector3(gc.x + 0.5, 71.0, gc.z + 0.5))
	p.frozen = false
	p.pitch = -PI / 2.0 + 0.001
	for i in 5:
		await physics_frame
	# Abbauen mit Hand braucht Zeit, mit Spitzhacke schneller
	game.inv.clear()
	game.inv.set_slot(0, "holz_spitzhacke", 1)
	game.sel = 0
	game.test_input = {"mine": true}
	var frames := 0
	while gw.get_block(gc.x, 70, gc.z) == B.STONE and frames < 400:
		await physics_frame
		frames += 1
	game.test_input = {}
	var secs := frames * DT
	check(gw.get_block(gc.x, 70, gc.z) == B.AIR and secs > 0.9 and secs < 1.6, "Stein mit Holzspitzhacke abgebaut (%.2f s)" % secs)
	check(game.inv.wear[0] == 1, "Werkzeug nutzt sich ab")
	for i in 40:
		await physics_frame
	check(game.inv.count("pflasterstein") == 1, "Pflasterstein eingesammelt")
	# Setzen
	game.inv.set_slot(1, "eichenbretter", 5)
	game.sel = 1
	p.place_at(Vector3(gc.x + 4.5, 71.0, gc.z + 4.5))
	game.target_animal = null
	game.target = {"pos": Vector3i(gc.x + 2, 70, gc.z + 2), "normal": Vector3i(0, 1, 0), "block": B.STONE, "dist": 2.0}
	check(game.use_action(true) and gw.get_block(gc.x + 2, 71, gc.z + 2) == B.PLANKS_OAK and game.inv.count("eichenbretter") == 4,
		"Bretter gesetzt (Inventar 5 → 4)")
	game.target = {"pos": Vector3i(gc.x + 4, 70, gc.z + 4), "normal": Vector3i(0, 1, 0), "block": B.STONE, "dist": 1.0}
	check(not game.use_action(true) and gw.get_block(gc.x + 4, 71, gc.z + 4) == B.AIR, "nicht in den Spieler hinein setzen")
	game.inv.set_slot(1, "fackel", 2)
	game.target = {"pos": Vector3i(gc.x + 2, 71, gc.z + 2), "normal": Vector3i(1, 0, 0), "block": B.PLANKS_OAK, "dist": 2.0}
	check(game.use_action(true) and gw.get_block(gc.x + 3, 71, gc.z + 2) == B.TORCH_WALL + 3, "Fackel an der Wand (Stütze im Westen)")
	# Essen
	p.hunger = 10
	game.inv.set_slot(2, "brot", 2)
	game.sel = 2
	p.pitch = PI / 2.0 - 0.01  # in den Himmel – kein Block im Blick
	game.test_input = {"use": true}
	for i in int(1.8 / DT):
		await physics_frame
	game.test_input = {}
	await physics_frame
	check(p.hunger == 15 and game.inv.count("brot") == 1, "Brot gegessen (Hunger 10 → %d)" % p.hunger)
	# Hacke und Säen
	gw.set_block(gc.x - 3, 70, gc.z, B.GRASS)
	game.inv.set_slot(3, "holz_hacke", 1)
	game.inv.set_slot(4, "samen", 3)
	game.target = {"pos": Vector3i(gc.x - 3, 70, gc.z), "normal": Vector3i(0, 1, 0), "block": B.GRASS, "dist": 1.0}
	game.target_animal = null
	game.sel = 3
	check(game.use_action(true) and gw.get_block(gc.x - 3, 70, gc.z) == B.FARMLAND, "Hacke: Gras wird zu Acker")
	game.target["block"] = B.FARMLAND
	game.sel = 4
	check(game.use_action(true) and gw.get_block(gc.x - 3, 71, gc.z) == B.WHEAT and game.inv.count("samen") == 2, "Samen auf den Acker gesät")
	# Eimer
	gw.set_block(gc.x + 5, 70, gc.z, B.WATER)
	game.inv.set_slot(5, "eimer", 1)
	game.sel = 5
	p.place_at(Vector3(gc.x + 5.5, 71.0, gc.z + 1.6))
	p.yaw = 0.0
	p.pitch = -1.2
	check(game.use_action(true) and game.inv.ids[5] == "wassereimer" and gw.get_block(gc.x + 5, 70, gc.z) == B.AIR, "Eimer schöpft Wasser")
	# Werkbank, Truhe, Ofen setzen mit Front zum Spieler
	game.inv.set_slot(6, "ofen", 1)
	game.sel = 6
	p.yaw = 0.0  # Blick nach −z
	game.target = {"pos": Vector3i(gc.x - 6, 70, gc.z - 3), "normal": Vector3i(0, 1, 0), "block": B.STONE, "dist": 2.0}
	check(game.use_action(true) and B.facing(gw.get_block(gc.x - 6, 71, gc.z - 3)) == 2 and not gw.get_be(Vector3i(gc.x - 6, 71, gc.z - 3)).is_empty(),
		"Ofen gesetzt: Front zum Spieler (Süden), mit Inhalt")
	# Spielmodus
	game.set_creative(true)
	check(game.creative and p.creative, "Spielmodus Kreativ")
	game.inv.set_slot(7, "stein", 1)
	game.sel = 7
	game.target = {"pos": Vector3i(gc.x - 6, 70, gc.z + 3), "normal": Vector3i(0, 1, 0), "block": B.STONE, "dist": 2.0}
	game.use_action(true)
	check(game.inv.count("stein") == 1, "Kreativ: Blöcke werden nicht verbraucht")
	game.set_creative(false)
	check(not game.creative and p.no_fall_once, "zurück zu Überleben: erster Aufprall ohne Fallschaden")
	game.world.shutdown()
	game.queue_free()
	await process_frame


# --- Inventar und Rezepte ----------------------------------------------------------------------

func _test_inventory_and_crafting() -> void:
	print("Inventar und Rezepte")
	var inv := WWItems.Inv.new(36)
	check(inv.add("erde", 100) == 0 and inv.counts[0] == 64 and inv.counts[1] == 36, "Stapel bis 64")
	check(inv.add("eisen_spitzhacke", 2) == 0 and inv.counts[2] == 1 and inv.counts[3] == 1, "Werkzeuge stapeln nicht")
	check(inv.remove("erde", 70) == 70 and inv.count("erde") == 30, "Entfernen über Stapel hinweg")
	var full := WWItems.Inv.new(2)
	full.add("stein", 128)
	check(full.add("stein", 5) == 5 and not full.can_add("erde", 1), "volles Inventar: Rest bleibt übrig")
	var raw := inv.to_array()
	raw[10] = ["zukunft_block", 3, 0]
	var inv2 := WWItems.Inv.new(36)
	inv2.from_array(raw)
	check(inv2.ids[10] == "zukunft_block" and inv2.counts[10] == 3, "unbekannter Gegenstand bleibt im Inventar erhalten")
	inv2.from_array(["kaputt", 5, null, [1, 2]])
	check(inv2.is_empty(0) and inv2.is_empty(3), "fehlerhafte Einträge werden leer")
	# Rezepte
	var ci := WWItems.Inv.new(36)
	ci.add("eichenstamm", 2)
	var planks := _recipe("eichenbretter")
	check(WWRecipes.craft(planks, ci, false) == 0 and ci.count("eichenbretter") == 4 and ci.count("eichenstamm") == 1, "Stamm → 4 Bretter (überall)")
	ci.add("birkenbretter", 4)
	var sticks := _recipe("stock")
	WWRecipes.craft(sticks, ci, false)
	check(ci.count("stock") == 4 and ci.count("eichenbretter") + ci.count("birkenbretter") == 6, "Stöcke aus beliebigen Brettern")
	var pick := _recipe("holz_spitzhacke")
	check(not WWRecipes.can_craft(pick, ci, false), "Spitzhacke braucht eine Werkbank")
	check(WWRecipes.can_craft(pick, ci, true), "an der Werkbank herstellbar")
	WWRecipes.craft(pick, ci, true)
	check(ci.count("holz_spitzhacke") == 1 and ci.count("stock") == 2, "Holzspitzhacke hergestellt (3 Bretter + 2 Stöcke)")
	check(not WWRecipes.can_craft(_recipe("werkbank"), ci, false), "Werkbank braucht 4 Bretter")
	# Ofen
	print("Ofen")
	var be := WWRecipes.new_furnace()
	var fi := WWItems.Inv.new(3)
	fi.set_slot(0, "eisenerz", 2)
	fi.set_slot(1, "kohle", 1)
	be["inv"] = fi.to_array()
	var lit := false
	for i in 25:
		lit = WWRecipes.furnace_tick(be, 0.25) or lit
	fi.from_array(be["inv"])
	check(lit and fi.ids[2] == "eisenbarren" and fi.counts[2] == 1 and fi.counts[0] == 1 and fi.is_empty(1), "Eisenerz + Kohle → Eisenbarren nach 5 s")
	for i in 20:
		WWRecipes.furnace_tick(be, 0.25)
	fi.from_array(be["inv"])
	check(fi.counts[2] == 2 and fi.is_empty(0), "Kohle reicht für mehrere Gegenstände")
	var be2 := WWRecipes.new_furnace()
	var fi2 := WWItems.Inv.new(3)
	fi2.set_slot(0, "stein", 1)
	fi2.set_slot(1, "kohle", 1)
	be2["inv"] = fi2.to_array()
	check(not WWRecipes.furnace_tick(be2, 0.25), "nicht Schmelzbares zündet den Ofen nicht")


func _recipe(out: String) -> Dictionary:
	for r in WWRecipes.list:
		if r["out"] == out:
			return r
	return {}


# --- Spielstände -----------------------------------------------------------------------------------

func _test_saves() -> void:
	print("Spielstände")
	check(not WWSave.has_any() and WWSave.slot_info(1)["state"] == "leer", "anfangs keine Welten")
	var d := WWSave.new_world(2, "kreativ", 12345)
	check(WWSave.slot_info(2)["state"] == "ok" and WWSave.slot_info(2)["modus"] == "kreativ", "neue Welt in Slot 2 (Kreativ)")
	d["zeit"] = 0.5
	d["tag"] = 4
	d["spieler"] = {"pos": [1.0, 70.0, 2.0], "leben": 15}
	d["inventar"] = [["stein", 10, 0]]
	d["zukunftsfeld"] = {"x": 1}
	check(WWSave.save_meta(2, d), "Welt speichern")
	var back := WWSave.load_meta(2)
	check(int(back["seed"]) == 12345 and back["modus"] == "kreativ" and int(back["tag"]) == 4 and is_equal_approx(float(back["zeit"]), 0.5),
		"Seed, Modus, Tag und Zeit zurückgelesen")
	check(back.has("_extra") and back["_extra"].has("zukunftsfeld"), "unbekannte Felder bleiben erhalten")
	WWSave.save_meta(2, back)
	var raw: Dictionary = WWSave._read(WWSave.meta_path(2))
	check(raw.has("zukunftsfeld") and int(raw["version"]) == WWSave.VERSION, "beim Speichern zurückgeschrieben")
	raw["version"] = 9
	var f := FileAccess.open(WWSave.meta_path(2), FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	var newer := WWSave.load_meta(2)
	WWSave.save_meta(2, newer)
	check(int(WWSave._read(WWSave.meta_path(2))["version"]) == 9, "Stand aus neuerer Version behält seine Versionsnummer")
	check(WWSave.latest_slot() == 2, "neueste Welt: Slot 2")
	var bad := FileAccess.open(WWSave.meta_path(3), FileAccess.WRITE)
	if bad == null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WWSave.world_dir(3)))
		bad = FileAccess.open(WWSave.meta_path(3), FileAccess.WRITE)
	bad.store_string("{kaputt")
	bad.close()
	check(WWSave.slot_info(3)["state"] == "kaputt" and WWSave.load_meta(3).is_empty(), "unlesbare Welt wird erkannt")
	check(WWSave.delete_slot(3) and WWSave.slot_info(3)["state"] == "leer", "Welt löschen")


# --- Ablauf ------------------------------------------------------------------------------------

func _test_flow() -> void:
	print("Ablauf")
	WWSave.delete_slot(1)
	WWSave.delete_slot(2)
	var game: Node = load("res://games/wuerfelwelt/wuerfelwelt.tscn").instantiate()
	game._test_mode = true
	root.add_child(game)
	await process_frame
	check(game.state == game.State.START and game.start_menu.visible, "Startbildschirm")
	check(game.start_menu.items == ["Neue Welt", "Zurück zum Hauptmenü"], "ohne Welten: Neue Welt, Zurück")
	game._on_start_chosen(0)
	check(game.state == game.State.SLOTS and game.slots_ui.visible, "Neue Welt → Platz wählen")
	game._on_slot_chosen(1)
	check(game.state == game.State.MODE and game.mode_menu.visible, "dann Spielmodus wählen")
	game._on_mode_chosen(0)
	check(game.state == game.State.PLAY and game.slot == 1 and not game.creative, "neue Welt im Überleben-Modus")
	var w: WWWorld = game.world
	var f := 0
	while not w.area_ready(2) and f < 6000:
		await process_frame
		f += 1
	for i in 30:
		await physics_frame
	check(not game.player.frozen and game.player.on_ground, "Spieler steht auf dem Boden")
	# einen Block setzen, speichern, neu laden
	var p: WWPlayer = game.player
	var mark := Vector3i(floori(p.pos.x) + 2, floori(p.pos.y) + 3, floori(p.pos.z))
	w.set_block(mark.x, mark.y, mark.z, B.GOLD_BLOCK)
	game.inv.add("kristall", 7)
	game.pause()
	check(game.state == game.State.PAUSE and paused and game.pause_menu.visible, "Pause: Spiel angehalten")
	check(game.pause_menu.items == ["Weiter", "Spielmodus", "Speichern", "Steuerung", "Zurück zum Hauptmenü"], "Pause-Menü mit fünf Einträgen")
	check(game.pause_menu.values[1] == "Überleben", "Pause zeigt den Spielmodus")
	game._on_pause_toggled(1, 1)
	check(game.creative and game.pause_menu.values[1] == "Kreativ", "Spielmodus im Pause-Menü umschalten")
	game._on_pause_toggled(1, 1)
	game._on_pause_chosen(2)
	check(WWSave.slot_info(1)["state"] == "ok", "Speichern aus dem Pause-Menü")
	game._on_pause_chosen(3)
	check(game.help.visible and game.state == game.State.HELP, "Steuerung anzeigen")
	game._close_help()
	game.resume()
	check(not paused and game.state == game.State.PLAY, "weiter spielen")
	game.to_main_menu()
	await process_frame
	await process_frame
	check(current_scene != null and current_scene.name == "Main", "zurück zum Hauptmenü (speichert vorher)")
	# Neu laden: Block und Inventar sind wieder da
	var g2: Node = load("res://games/wuerfelwelt/wuerfelwelt.tscn").instantiate()
	g2._test_mode = true
	root.add_child(g2)
	await process_frame
	check(g2.start_menu.items[0] == "Weiterspielen", "mit Welt: Weiterspielen")
	g2._on_start_chosen(0)
	var w2: WWWorld = g2.world
	f = 0
	while not w2.is_loaded(mark.x, mark.z) and f < 6000:
		await process_frame
		f += 1
	check(w2.get_block(mark.x, mark.y, mark.z) == B.GOLD_BLOCK, "gesetzter Block nach dem Neuladen vorhanden")
	check(g2.inv.count("kristall") == 7, "Inventar nach dem Neuladen")
	check(g2.player.pos.distance_to(p.pos) < 1.0, "Spieler an der gespeicherten Stelle")
	g2.player.dead = true
	await physics_frame
	await physics_frame
	check(g2.state == g2.State.DEAD and g2.death_menu.visible, "Tod: Menü „Du bist gestorben“")
	g2._on_death_chosen(0)
	check(g2.state == g2.State.PLAY and not g2.player.dead and g2.player.health == 20 and g2.inv.count("kristall") == 7,
		"Wiederbeleben: volles Leben, Inventar bleibt")
	perf["stats"] = w2.stats.duplicate()
	g2.to_main_menu()
	await process_frame
	await process_frame


# --- Rechenzeit ----------------------------------------------------------------------------------

func _test_performance() -> void:
	print("Rechenzeit")
	var g := WWGen.new(SEED)
	var times := {"gen": [], "light": [], "mesh": []}
	for k in 4:
		var b9 := []
		var s9 := []
		var l9 := []
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var t0 := Time.get_ticks_usec()
				var d := g.generate(k * 7 + dx, k * 5 + dz)
				times["gen"].append(Time.get_ticks_usec() - t0)
				b9.append(d["blocks"])
				s9.append(d["sky_h"])
				l9.append(PackedInt32Array())
		var t1 := Time.get_ticks_usec()
		var lr := WWLight.compute(b9, s9, l9)
		times["light"].append(Time.get_ticks_usec() - t1)
		var sk := []
		var bl := []
		for i in 9:
			sk.append(lr[0])
			bl.append(lr[1])
		var t2 := Time.get_ticks_usec()
		WWMesher.build(b9, sk, bl, 255)
		times["mesh"].append(Time.get_ticks_usec() - t2)
	var avg := {}
	for k in times:
		var s := 0
		for v in times[k]:
			s += v
		avg[k] = s / maxi(1, (times[k] as Array).size()) / 1000.0
	print("  je Chunk (ein Thread): Erzeugen %.1f ms, Licht %.1f ms, Darstellung %.1f ms" % [avg["gen"], avg["light"], avg["mesh"]])
	if perf.has("render"):
		print("  Darstellung Sichtweite: %d Dreiecke, %d Zeichenaufrufe" % [perf["render"]["tris"], perf["render"]["calls"]])
	check(avg["gen"] < 40.0 and avg["light"] < 40.0 and avg["mesh"] < 60.0, "Chunk-Arbeit bleibt im Rahmen (Worker-Threads)")
