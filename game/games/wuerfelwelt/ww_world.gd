class_name WWWorld
extends Node3D
## Endlose Welt: lädt Chunks um den Spieler nach, erzeugt Licht und Darstellung in Worker-Threads,
## bietet die Block-Schnittstelle (lesen, setzen, Strahl), lässt Wasser fließen, Pflanzen wachsen,
## Sand fallen und Öfen brennen, und speichert Chunks (alle besuchten – so bleibt die Welt auch dann
## gleich, wenn ein späteres Update den Generator ändert).
##
## Ablauf je Chunk: Erzeugen/Laden (braucht nichts) → Licht (braucht die 8 Nachbarn mit Blöcken)
## → Darstellung (braucht die 8 Nachbarn mit Licht). Höchstens max_jobs Jobs gleichzeitig, damit das
## Deck sparsam bleibt; Änderungen durch den Spieler („dringend“) dürfen sich vordrängeln.

signal chunk_loaded(key: Vector2i)
signal chunk_unloading(key: Vector2i)

const B = preload("ww_blocks.gd")
const H := 128
const CHUNK_FORMAT := 1
const CHUNK_MAGIC := "WWC1"     ## Kennung am Dateianfang (kaputte/fremde Dateien leise erkennen)
const TICK := 0.25            ## Takt für Wasser, Wachstum und Öfen
const SIM_RADIUS := 4         ## Chunks um den Spieler mit Wachstum und Öfen
const APPLY_BUDGET_USEC := 2500

enum Kind { GEN, LIGHT, MESH }

var world_seed := 0
var save_dir := ""            ## "" = nichts speichern (Tests)
var view_radius := 6          ## Darstellung (Chunks)
var max_jobs := 3
var chunks := {}              ## Vector2i → WWChunk
var center := Vector2i.ZERO
var active := true
var daylight := 1.0
var drop_handler: Callable    ## (pos: Vector3, id: String, n: int, wear: int)
var mobs_provider: Callable   ## (key) → Array der Tiere im Chunk (zum Speichern)
var stats := {"gen": 0, "light": 0, "mesh": 0, "gen_us": 0, "light_us": 0, "mesh_us": 0}

var mat_op: ShaderMaterial
var mat_cu: ShaderMaterial
var mat_wa: ShaderMaterial

var _jobs: Array = []
var _serial := 0
var _gen_pending := {}
var _need_scan := true
var _offsets: Array[Vector2i] = []
var _offsets_radius := -1
var _tick_t := 0.0
var _water_q: Array[Vector3i] = []
var _water_set := {}
var _falling: Array = []
var _rng := RandomNumberGenerator.new()
var _batch := 0
var _batch_light := {}
var _batch_mesh := {}


class Job extends RefCounted:
	var kind := 0
	var key := Vector2i.ZERO
	var serial := 0
	var version := 0
	var task := -1
	var urgent := false
	var seed_v := 0
	var path := ""
	var a := []
	var b := []
	var c := []
	var mask := 0
	var chunk: WWChunk = null      ## Chunk beim Start (entladen und neu geladen → Ergebnis verwerfen)
	var result = null
	var usec := 0

	func run() -> void:
		var t0 := Time.get_ticks_usec()
		match kind:
			Kind.GEN:
				result = WWWorld.gen_or_load(seed_v, key, path)
			Kind.LIGHT:
				result = WWLight.compute(a, b, c)
			Kind.MESH:
				result = WWMesher.build(a, b, c, mask)
		a = []
		b = []
		c = []
		usec = Time.get_ticks_usec() - t0


func _init() -> void:
	WWBlocks.init()
	WWItems.init()
	WWRecipes.init()
	WWGen.prepare()
	WWMesher.prepare()
	WWLight.prepare()
	_rng.randomize()


func setup(p_seed: int, p_save_dir: String) -> void:
	world_seed = p_seed
	save_dir = p_save_dir
	WWTex.build()
	_make_materials()


func _exit_tree() -> void:
	shutdown()


## Wartet auf laufende Jobs (vor dem Verlassen – sonst liefen Threads ins Leere).
func shutdown() -> void:
	active = false
	for j: Job in _jobs:
		WorkerThreadPool.wait_for_task_completion(j.task)
	_jobs.clear()


# --- Materialien ------------------------------------------------------------------------------

const TERRAIN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
uniform sampler2DArray atlas : source_color, filter_nearest_mipmap, repeat_enable;
uniform float daylight = 1.0;
uniform vec3 sky_tint : source_color = vec3(1.0);
uniform vec3 fog_color : source_color = vec3(0.62, 0.78, 0.96);
uniform float fog_near = 60.0;
uniform float fog_far = 100.0;
varying vec3 v_light;
varying float v_fog;
float curve(float l) { return mix(0.05, 1.0, pow(clamp(l, 0.0, 1.0), 1.45)); }
float curve_blk(float l) { return mix(0.05, 1.0, pow(clamp(l, 0.0, 1.0), 1.05)); }
void vertex() {
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_fog = clamp((length(vp) - fog_near) / max(fog_far - fog_near, 0.01), 0.0, 1.0);
	vec3 sky = sky_tint * curve(COLOR.r * daylight);
	vec3 blk = vec3(1.0, 0.88, 0.7) * curve_blk(COLOR.g);
	v_light = max(sky, blk) * COLOR.b * COLOR.a;
}
void fragment() {
	vec4 t = texture(atlas, vec3(UV, UV2.x));
	//CUTOUT
	ALBEDO = mix(t.rgb * v_light, fog_color, v_fog);
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2DArray atlas : source_color, filter_nearest_mipmap, repeat_enable;
uniform float daylight = 1.0;
uniform vec3 sky_tint : source_color = vec3(1.0);
uniform vec3 fog_color : source_color = vec3(0.62, 0.78, 0.96);
uniform float fog_near = 60.0;
uniform float fog_far = 100.0;
varying vec3 v_light;
varying float v_fog;
float curve(float l) { return mix(0.05, 1.0, pow(clamp(l, 0.0, 1.0), 1.45)); }
float curve_blk(float l) { return mix(0.05, 1.0, pow(clamp(l, 0.0, 1.0), 1.05)); }
void vertex() {
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_fog = clamp((length(vp) - fog_near) / max(fog_far - fog_near, 0.01), 0.0, 1.0);
	vec3 sky = sky_tint * curve(COLOR.r * daylight);
	vec3 blk = vec3(1.0, 0.88, 0.7) * curve_blk(COLOR.g);
	v_light = max(sky, blk) * COLOR.a;
}
void fragment() {
	vec2 uv = UV + vec2(TIME * 0.035 + sin(TIME * 0.7 + UV.y * 3.0) * 0.03, TIME * 0.05);
	vec4 t = texture(atlas, vec3(uv, UV2.x));
	ALBEDO = mix(t.rgb * v_light, fog_color, v_fog);
	ALPHA = mix(t.a, 1.0, v_fog);
}
"""


func _make_materials() -> void:
	# Ein Material für alles Feste (Würfel, Laub, Glas, Pflanzen): weniger Zeichenaufrufe
	mat_op = _material(TERRAIN_SHADER.replace("//CUTOUT", "if (t.a < 0.5) discard;"))
	mat_cu = mat_op
	mat_wa = _material(WATER_SHADER)


func _material(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("atlas", WWTex.array)
	return m


## Licht- und Nebelwerte für alle Weltmaterialien (vom Himmel/Spieler gesetzt).
func set_look(p_daylight: float, sky_tint: Color, fog: Color, fog_near: float, fog_far: float) -> void:
	daylight = p_daylight
	for m in [mat_op, mat_wa]:
		m.set_shader_parameter("daylight", p_daylight)
		m.set_shader_parameter("sky_tint", sky_tint)
		m.set_shader_parameter("fog_color", fog)
		m.set_shader_parameter("fog_near", fog_near)
		m.set_shader_parameter("fog_far", fog_far)


# --- Erzeugen / Laden (Worker) ----------------------------------------------------------------

static func chunk_path(dir: String, key: Vector2i) -> String:
	return dir.path_join("chunks/r_%d_%d/c_%d_%d.bin" % [key.x >> 5, key.y >> 5, key.x, key.y])


## Im Worker: Chunk aus Datei laden oder neu erzeugen.
static func gen_or_load(seed_v: int, key: Vector2i, path: String) -> Dictionary:
	var d := {}
	if path != "" and FileAccess.file_exists(path):
		d = read_chunk_file(path)
	if d.is_empty():
		var g := WWGen.new(seed_v)
		d = g.generate(key.x, key.y)
		d["neu"] = true
	else:
		d["sky_h"] = WWGen.compute_sky_h(d["blocks"])
		var tops := PackedByteArray()
		tops.resize(256)
		var blocks: PackedByteArray = d["blocks"]
		for c in 256:
			var base := (c >> 4) * 2048 + (c & 15) * 128
			var y := H - 1
			while y > 0 and blocks[base + y] == 0:
				y -= 1
			tops[c] = y
		d["top"] = tops
	var sc := WWChunk.scan(d["blocks"])
	d["lights"] = sc[0]
	d["ticks"] = sc[1]
	return d


## Liest eine Chunk-Datei leise. Unlesbar → {} (die Datei wird als .kaputt aufbewahrt).
static func read_chunk_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw = null
	var size := f.get_length()
	if size >= 12 and size < 4_000_000 and f.get_buffer(4).get_string_from_ascii() == CHUNK_MAGIC:
		var n := f.get_32()          # Länge des folgenden Werts (wie von store_var geschrieben)
		if n == size - 8:
			f.seek(4)
			raw = f.get_var(false)
	f.close()
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("b")) != TYPE_PACKED_BYTE_ARRAY:
		_keep_broken(path)
		return {}
	var blocks: PackedByteArray = (raw["b"] as PackedByteArray).decompress(16 * 16 * H, FileAccess.COMPRESSION_ZSTD)
	if blocks.size() != 16 * 16 * H:
		_keep_broken(path)
		return {}
	var extra := {}
	for k in raw.keys():
		if not str(k) in ["v", "b", "n", "mobs", "be"]:
			extra[k] = raw[k]
	var be := {}
	var raw_be = raw.get("be", {})
	if typeof(raw_be) == TYPE_DICTIONARY:
		for k in raw_be.keys():
			if typeof(raw_be[k]) == TYPE_DICTIONARY and (typeof(k) == TYPE_INT) and k >= 0 and k < 16 * 16 * H:
				be[k] = raw_be[k]
	var mobs = raw.get("mobs", [])
	return {"blocks": blocks, "mobs": mobs if typeof(mobs) == TYPE_ARRAY else [], "be": be, "extra": extra,
		"v": int(raw.get("v", 1))}


static func _keep_broken(path: String) -> void:
	var abs := ProjectSettings.globalize_path(path)
	DirAccess.rename_absolute(abs, abs + ".kaputt")


func save_chunk(c: WWChunk) -> bool:
	if save_dir == "":
		return false
	var d := c.extra.duplicate()
	d["v"] = CHUNK_FORMAT
	d["b"] = c.blocks.compress(FileAccess.COMPRESSION_ZSTD)
	d["n"] = c.blocks.size()
	var mobs: Array = c.mobs
	if mobs_provider.is_valid():
		mobs = mobs_provider.call(c.key)
	d["mobs"] = mobs
	d["be"] = c.block_entities
	var path := chunk_path(save_dir, c.key)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(CHUNK_MAGIC.to_ascii_buffer())
	f.store_var(d, false)
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) != OK:
		return false
	c.modified = false
	return true


## Speichert alle geänderten Chunks (und solche mit Tieren, deren Positionen sich ändern).
func save_all() -> int:
	var n := 0
	for key in chunks:
		var c: WWChunk = chunks[key]
		var has_mobs := false
		if mobs_provider.is_valid():
			has_mobs = not (mobs_provider.call(key) as Array).is_empty()
		if c.modified or has_mobs:
			if save_chunk(c):
				n += 1
	return n


# --- Nachladen ---------------------------------------------------------------------------------

func set_center_pos(p: Vector3) -> void:
	var k := Vector2i(floori(p.x) >> 4, floori(p.z) >> 4)
	if k != center:
		center = k
		_need_scan = true
		_unload_far()


func _ensure_offsets() -> void:
	var r := view_radius + 3
	if _offsets_radius == r:
		return
	_offsets_radius = r
	_offsets.clear()
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if dx * dx + dz * dz <= (view_radius + 2.5) * (view_radius + 2.5):
				_offsets.append(Vector2i(dx, dz))
	_offsets.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())


func _process(_delta: float) -> void:
	if not active:
		return
	_apply_results()
	if _need_scan:
		_schedule()


func _physics_process(delta: float) -> void:
	if not active:
		return
	_update_falling(delta)
	_tick_t += delta
	if _tick_t >= TICK:
		_tick_t -= TICK
		_tick(TICK)


func pending_jobs() -> int:
	return _jobs.size()


## Sind Darstellung und Licht im Umkreis r fertig? (Ladebildschirm)
func area_ready(r: int) -> bool:
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if dx * dx + dz * dz > r * r:
				continue
			var c: WWChunk = chunks.get(center + Vector2i(dx, dz))
			if c == null or not c.lit or c.mesh_dirty != 0 or c.mesh_jobs > 0:
				return false
	return true


## Fortschritt 0..1 für den Ladebildschirm
func area_progress(r: int) -> float:
	var total := 0
	var done := 0.0
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if dx * dx + dz * dz > r * r:
				continue
			total += 1
			var c: WWChunk = chunks.get(center + Vector2i(dx, dz))
			if c != null:
				done += 0.34 + (0.33 if c.lit else 0.0) + (0.33 if c.mesh_dirty == 0 and c.lit else 0.0)
	return done / maxf(1.0, total)


func _schedule() -> void:
	_ensure_offsets()
	var running := 0
	for j: Job in _jobs:
		if not j.urgent:
			running += 1
	var full := false
	var r_mesh := (view_radius + 0.5) * (view_radius + 0.5)
	var r_light := (view_radius + 1.5) * (view_radius + 1.5)
	for off in _offsets:
		if running >= max_jobs:
			full = true
			break
		var key := center + off
		var d2 := off.length_squared()
		var c: WWChunk = chunks.get(key)
		if c == null:
			if not _gen_pending.has(key):
				_start_gen(key, false)
				running += 1
			continue
		if (not c.lit or c.light_dirty) and d2 <= r_light and _neighbors_exist(key):
			if c.light_jobs == 0:
				_start_light(c, false)
				running += 1
		elif c.lit and c.mesh_dirty != 0 and d2 <= r_mesh and _neighbors_lit(key):
			_start_mesh(c, false)
			running += 1
	_need_scan = full


func _neighbors_exist(key: Vector2i) -> bool:
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if not chunks.has(key + Vector2i(dx, dz)):
				return false
	return true


func _neighbors_lit(key: Vector2i) -> bool:
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var n: WWChunk = chunks.get(key + Vector2i(dx, dz))
			if n == null or not n.lit:
				return false
	return true


func _new_job(kind: int, key: Vector2i, urgent: bool) -> Job:
	var j := Job.new()
	j.kind = kind
	j.key = key
	j.urgent = urgent
	_serial += 1
	j.serial = _serial
	return j


func _submit(j: Job) -> void:
	j.task = WorkerThreadPool.add_task(j.run, j.urgent, "Würfelwelt")
	_jobs.append(j)


func _start_gen(key: Vector2i, urgent: bool) -> void:
	var j := _new_job(Kind.GEN, key, urgent)
	j.seed_v = world_seed
	j.path = chunk_path(save_dir, key) if save_dir != "" else ""
	_gen_pending[key] = true
	_submit(j)


func _start_light(c: WWChunk, urgent: bool) -> void:
	var j := _new_job(Kind.LIGHT, c.key, urgent)
	j.version = c.version
	j.chunk = c
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var n: WWChunk = chunks[c.key + Vector2i(dx, dz)]
			j.a.append(n.blocks)
			j.b.append(n.sky_h)
			j.c.append(n.lights)
	c.light_dirty = false
	c.light_jobs += 1
	_submit(j)


func _start_mesh(c: WWChunk, urgent: bool) -> void:
	var j := _new_job(Kind.MESH, c.key, urgent)
	j.chunk = c
	j.mask = c.mesh_dirty
	c.mesh_dirty = 0
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var n: WWChunk = chunks[c.key + Vector2i(dx, dz)]
			j.a.append(n.blocks)
			j.b.append(n.sky)
			j.c.append(n.blk)
	c.mesh_jobs += 1
	_submit(j)


func _apply_results() -> void:
	var t0 := Time.get_ticks_usec()
	var i := 0
	while i < _jobs.size():
		var j: Job = _jobs[i]
		if not WorkerThreadPool.is_task_completed(j.task):
			i += 1
			continue
		WorkerThreadPool.wait_for_task_completion(j.task)
		_jobs.remove_at(i)
		_need_scan = true
		match j.kind:
			Kind.GEN:
				_apply_gen(j)
			Kind.LIGHT:
				_apply_light(j)
			Kind.MESH:
				_apply_mesh(j)
		if Time.get_ticks_usec() - t0 > APPLY_BUDGET_USEC:
			break


func _apply_gen(j: Job) -> void:
	_gen_pending.erase(j.key)
	stats["gen"] += 1
	stats["gen_us"] += j.usec
	if chunks.has(j.key) or _far(j.key, view_radius + 4):
		return
	var d: Dictionary = j.result
	var c := WWChunk.new()
	c.key = j.key
	c.blocks = d["blocks"]
	c.sky_h = d["sky_h"]
	var tops: PackedByteArray = d["top"]
	var mt := 0
	for v in tops:
		mt = maxi(mt, v)
	c.max_top = mt
	c.lights = d["lights"]
	for t in d["ticks"]:
		c.ticking[t] = true
	c.mobs = d.get("mobs", [])
	c.block_entities = d.get("be", {})
	for k in c.block_entities:
		if str(c.block_entities[k].get("art", "")) == "ofen":
			c.ticking[k] = true
	c.extra = d.get("extra", {})
	c.modified = d.get("neu", false)
	c.sky.resize(16 * 16 * H)
	c.blk.resize(16 * 16 * H)
	c.mesh_dirty = c.section_mask()
	chunks[j.key] = c
	chunk_loaded.emit(j.key)


func _apply_light(j: Job) -> void:
	stats["light"] += 1
	stats["light_us"] += j.usec
	var c: WWChunk = j.chunk
	c.light_jobs -= 1
	if chunks.get(j.key) != c:
		return
	if j.serial < c.light_serial:
		return
	c.light_serial = j.serial
	var res: Array = j.result
	var new_sky: PackedByteArray = res[0]
	var new_blk: PackedByteArray = res[1]
	var was_lit := c.lit
	var changed := 0
	if was_lit:
		for s in 8:
			if s * 16 > c.max_top + 1:
				continue
			# Abschnitt vergleichen: 16 × 16 Säulen, je 16 Zellen
			if _section_differs(c.sky, new_sky, s) or _section_differs(c.blk, new_blk, s):
				changed |= 1 << s
	c.sky = new_sky
	c.blk = new_blk
	c.lit = true
	if j.version != c.version and c.light_jobs == 0:
		c.light_dirty = true  # in der Zwischenzeit geändert und kein neuerer Job unterwegs → noch einmal
	if was_lit and changed != 0:
		c.mesh_dirty |= changed
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if dx == 0 and dz == 0:
					continue
				var n: WWChunk = chunks.get(j.key + Vector2i(dx, dz))
				if n != null and n.lit:
					n.mesh_dirty |= changed & n.section_mask()
		if j.urgent:
			_urgent_mesh_area(j.key)


func _section_differs(a: PackedByteArray, b: PackedByteArray, s: int) -> bool:
	if a.size() != b.size():
		return true
	var y0 := s * 16
	for col in 256:
		var base := (col >> 4) * 2048 + (col & 15) * 128 + y0
		if a.slice(base, base + 16) != b.slice(base, base + 16):
			return true
	return false


func _apply_mesh(j: Job) -> void:
	stats["mesh"] += 1
	stats["mesh_us"] += j.usec
	var c: WWChunk = j.chunk
	c.mesh_jobs -= 1
	if chunks.get(j.key) != c:
		return
	if _far(j.key, view_radius + 1.5):
		return
	for sec: Dictionary in j.result:
		var s: int = sec["s"]
		if j.serial <= c.section_serial[s]:
			continue
		c.section_serial[s] = j.serial
		_set_section(c, s, sec)


func _set_section(c: WWChunk, s: int, sec: Dictionary) -> void:
	var am: ArrayMesh = null
	for pair in [["op", mat_op], ["cu", mat_cu], ["wa", mat_wa]]:
		var arr: Array = sec[pair[0]]
		if arr.is_empty():
			continue
		if am == null:
			am = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, pair[1])
	var mi: MeshInstance3D = c.sections[s]
	if am == null:
		if mi != null:
			mi.queue_free()
			c.sections[s] = null
		return
	if mi == null:
		mi = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.position = Vector3(c.key.x * 16, 0, c.key.y * 16)
		add_child(mi)
		c.sections[s] = mi
	mi.mesh = am


func _far(key: Vector2i, r: float) -> bool:
	return (key - center).length_squared() > r * r


func _unload_far() -> void:
	var drop_r := view_radius + 4
	var mesh_r := view_radius + 1.5
	for key in chunks.keys():
		var c: WWChunk = chunks[key]
		if _far(key, drop_r):
			# erst speichern (mit den Tieren darin), dann entfernen die Tiere ihre Darstellung
			if c.modified or (mobs_provider.is_valid() and not (mobs_provider.call(key) as Array).is_empty()):
				save_chunk(c)
			chunk_unloading.emit(key)
			_free_sections(c)
			chunks.erase(key)
		elif _far(key, mesh_r):
			if _free_sections(c):
				c.mesh_dirty = c.section_mask()


func _free_sections(c: WWChunk) -> bool:
	var had := false
	for s in 8:
		if c.sections[s] != null:
			c.sections[s].queue_free()
			c.sections[s] = null
			c.section_serial[s] = -1
			had = true
	return had


## Anzahl Dreiecke und Zeichenaufrufe der vorhandenen Abschnitte (für Messungen)
func render_stats() -> Dictionary:
	var tris := 0
	var calls := 0
	var verts := 0
	for key in chunks:
		var c: WWChunk = chunks[key]
		for mi in c.sections:
			if mi == null:
				continue
			var m: ArrayMesh = mi.mesh
			for s in m.get_surface_count():
				var a := m.surface_get_arrays(s)
				tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				verts += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				calls += 1
	return {"tris": tris, "calls": calls, "verts": verts}


# --- Block-Schnittstelle ----------------------------------------------------------------------

func chunk_at(x: int, z: int) -> WWChunk:
	return chunks.get(Vector2i(x >> 4, z >> 4))


## Block an einer Weltposition; missing = Rückgabe für nicht geladene Chunks.
func get_block(x: int, y: int, z: int, missing: int = B.AIR) -> int:
	if y < 0 or y >= H:
		return B.AIR if y >= H else B.BEDROCK
	var c: WWChunk = chunks.get(Vector2i(x >> 4, z >> 4))
	if c == null:
		return missing
	return c.blocks[((x & 15) << 11) | ((z & 15) << 7) | y]


func get_blockv(p: Vector3i, missing: int = B.AIR) -> int:
	return get_block(p.x, p.y, p.z, missing)


func is_loaded(x: int, z: int) -> bool:
	return chunks.has(Vector2i(x >> 4, z >> 4))


## Ist ein Chunk fertig (mit Licht)? Für Spieler und Tiere: vorher nicht bewegen.
func is_ready_at(x: int, z: int) -> bool:
	var c: WWChunk = chunks.get(Vector2i(x >> 4, z >> 4))
	return c != null and c.lit


## Licht an einer Zelle: Vector2(Himmel, Block) je 0–15
func light_at(x: int, y: int, z: int) -> Vector2:
	if y >= H:
		return Vector2(15, 0)
	if y < 0:
		return Vector2(0, 0)
	var c: WWChunk = chunks.get(Vector2i(x >> 4, z >> 4))
	if c == null or not c.lit:
		return Vector2(15, 0)
	var i := ((x & 15) << 11) | ((z & 15) << 7) | y
	return Vector2(c.sky[i], c.blk[i])


## Helligkeit 0..1 an einer Position (für Tiere, Gegenstände, Hand)
func brightness_at(p: Vector3) -> float:
	var l := light_at(floori(p.x), floori(p.y), floori(p.z))
	var sky := l.x / 15.0 * daylight
	var blk := l.y / 15.0
	return maxf(mix_curve(sky), lerpf(0.05, 1.0, pow(clampf(blk, 0.0, 1.0), 1.05)))


static func mix_curve(l: float) -> float:
	return lerpf(0.05, 1.0, pow(clampf(l, 0.0, 1.0), 1.45))


func begin_batch() -> void:
	_batch += 1


func end_batch() -> void:
	_batch -= 1
	if _batch > 0:
		return
	for key in _batch_light:
		var c: WWChunk = chunks.get(key)
		if c != null and c.lit and _neighbors_exist(key):
			_start_light(c, true)
	for key in _batch_mesh:
		var c: WWChunk = chunks.get(key)
		if c != null and c.mesh_dirty != 0 and c.lit and _neighbors_lit(key):
			_start_mesh(c, true)
	_batch_light.clear()
	_batch_mesh.clear()
	_need_scan = true


## Setzt einen Block. update = Nachbarn reagieren (Wasser, Sand, Pflanzen, Fackeln).
## Gibt false zurück, wenn der Chunk nicht geladen ist.
func set_block(x: int, y: int, z: int, id: int, update: bool = true) -> bool:
	if y < 0 or y >= H:
		return false
	var c: WWChunk = chunks.get(Vector2i(x >> 4, z >> 4))
	if c == null:
		return false
	var lx := x & 15
	var lz := z & 15
	var i := (lx << 11) | (lz << 7) | y
	var old := c.blocks[i]
	if old == id:
		return true
	c.blocks[i] = id
	c.version += 1
	c.modified = true
	if y > c.max_top:
		c.max_top = y
	# Höhenkarte für das Himmelslicht
	var col := lx * 16 + lz
	var sh := c.sky_h[col]
	if B.LIGHT_COST[id] != 1:
		if y >= sh:
			c.sky_h[col] = y + 1
	elif y == sh - 1:
		var yy := y - 1
		var base := (lx << 11) | (lz << 7)
		while yy >= 0 and B.LIGHT_COST[c.blocks[base + yy]] == 1:
			yy -= 1
		c.sky_h[col] = yy + 1
	# leuchtende und tickende Zellen
	if B.EMIT[old] > 0:
		var k := c.lights.find(i)
		if k >= 0:
			c.lights.remove_at(k)
	if B.EMIT[id] > 0:
		c.lights.append(i)
	c.ticking.erase(i)
	if B.is_crop(id) or B.is_sapling(id) or B.is_farmland(id) or (B.is_furnace(id) and c.block_entities.has(i)):
		c.ticking[i] = true
	# Truhe/Ofen entfernt → Inhalt fällt heraus
	if c.block_entities.has(i) and not (B.is_chest(id) or B.is_furnace(id)):
		_spill(c.block_entities[i], Vector3(x + 0.5, y + 0.5, z + 0.5))
		c.block_entities.erase(i)
	var light_change := B.LIGHT_COST[old] != B.LIGHT_COST[id] or B.EMIT[old] != B.EMIT[id]
	_mark_edit(x, y, z, light_change)
	if update:
		_neighbor_updates(x, y, z, id)
	return true


func set_blockv(p: Vector3i, id: int, update: bool = true) -> bool:
	return set_block(p.x, p.y, p.z, id, update)


## Darstellung (sofort, mit altem Licht) und Licht der betroffenen Chunks neu berechnen.
func _mark_edit(x: int, y: int, z: int, light_change: bool) -> void:
	var touched := {}
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var key := Vector2i((x + dx) >> 4, (z + dz) >> 4)
			var c: WWChunk = chunks.get(key)
			if c == null:
				continue
			for dy in [-1, 0, 1]:
				var yy: int = y + dy
				if yy >= 0 and yy < H:
					c.mesh_dirty |= 1 << (yy >> 4)
			touched[key] = true
	if light_change:
		var lx := x & 15
		var lz := z & 15
		var cx := x >> 4
		var cz := z >> 4
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				# Abstand der Änderung zum Nachbarchunk (Licht reicht 14 Schritte)
				var ddx := 0 if dx == 0 else (lx + 1 if dx < 0 else 16 - lx)
				var ddz := 0 if dz == 0 else (lz + 1 if dz < 0 else 16 - lz)
				if ddx + ddz > 14:
					continue
				var key := Vector2i(cx + dx, cz + dz)
				var c: WWChunk = chunks.get(key)
				if c != null and c.lit:
					c.light_dirty = true
					if _batch > 0:
						_batch_light[key] = true
					elif _neighbors_exist(key):
						_start_light(c, true)
	for key in touched:
		if _batch > 0:
			_batch_mesh[key] = true
		else:
			var c: WWChunk = chunks[key]
			if c.lit and _neighbors_lit(key):
				_start_mesh(c, true)
	_need_scan = true


func _urgent_mesh_area(key: Vector2i) -> void:
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var k := key + Vector2i(dx, dz)
			var c: WWChunk = chunks.get(k)
			if c != null and c.lit and c.mesh_dirty != 0 and _neighbors_lit(k) and not _far(k, view_radius + 0.5):
				_start_mesh(c, true)


func _spill(be: Dictionary, p: Vector3) -> void:
	if not drop_handler.is_valid():
		return
	var inv := WWItems.Inv.new(27)
	inv.from_array(be.get("inv", []))
	for k in inv.size():
		if not inv.is_empty(k):
			drop_handler.call(p, inv.ids[k], inv.counts[k], inv.wear[k])


func _drop_block(x: int, y: int, z: int, b: int) -> void:
	if drop_handler.is_valid():
		for d in WWItems.drops(b, "", _rng):
			if int(d[1]) > 0:
				drop_handler.call(Vector3(x + 0.5, y + 0.3, z + 0.5), d[0], d[1], 0)


## Nachbarn reagieren auf eine Änderung
func _neighbor_updates(x: int, y: int, z: int, id: int) -> void:
	var solid := B.SOLID[id] == 1
	# Pflanze/Fackel oben verliert den Halt
	var above := get_block(x, y + 1, z)
	if above != B.AIR:
		var lose := false
		if B.needs_soil(above) and not B.is_soil(id):
			lose = true
		elif B.is_crop(above) and not (B.is_farmland(id) or id == B.GRASS or id == B.DIRT):
			lose = true
		elif above == B.TORCH and not solid:
			lose = true
		elif above == B.DEAD_BUSH and id != B.SAND:
			lose = true
		if lose:
			_drop_block(x, y + 1, z, above)
			set_block(x, y + 1, z, B.AIR)
	# Wandfackeln an diesem Block
	if not solid:
		for d in 4:
			var tx: int = x - B.DIR_X[d]
			var tz: int = z - B.DIR_Z[d]
			if get_block(tx, y, tz) == B.TORCH_WALL + d:
				_drop_block(tx, y, tz, B.TORCH_WALL + d)
				set_block(tx, y, tz, B.AIR)
	# Sand und Kies fallen
	if not solid or B.is_water(id):
		var up := get_block(x, y + 1, z)
		if up == B.SAND or up == B.GRAVEL:
			start_falling(x, y + 1, z)
	if (id == B.SAND or id == B.GRAVEL) and _can_fall_into(get_block(x, y - 1, z, B.STONE)):
		start_falling(x, y, z)
	# Wasser
	_water_touch(x, y, z)


func _can_fall_into(b: int) -> bool:
	return b == B.AIR or B.is_water(b) or (B.SOLID[b] == 0 and B.RENDER[b] == B.Render.CROSS)


# --- Strahl -------------------------------------------------------------------------------------

## Voxel-Strahl (Amanatides & Woo). Ergebnis: {} oder {pos, normal, block, dist}.
func raycast(origin: Vector3, dir: Vector3, max_dist: float, include_water: bool = false) -> Dictionary:
	var p := Vector3i(floori(origin.x), floori(origin.y), floori(origin.z))
	var step := Vector3i(int(signf(dir.x)), int(signf(dir.y)), int(signf(dir.z)))
	var t_max := Vector3(INF, INF, INF)
	var t_delta := Vector3(INF, INF, INF)
	for a in 3:
		if dir[a] != 0.0:
			var nb := float(p[a] + (1 if step[a] > 0 else 0))
			t_max[a] = (nb - origin[a]) / dir[a]
			t_delta[a] = absf(1.0 / dir[a])
	var normal := Vector3i.ZERO
	var t := 0.0
	for k in 64:
		var b := get_block(p.x, p.y, p.z, -1)
		if b < 0:
			return {}
		if B.selectable(b) or (include_water and b == B.WATER):
			return {"pos": p, "normal": normal, "block": b, "dist": t}
		var a := 0
		if t_max.y < t_max[a]:
			a = 1
		if t_max.z < t_max[a]:
			a = 2
		t = t_max[a]
		if t > max_dist:
			return {}
		p[a] += step[a]
		t_max[a] += t_delta[a]
		normal = Vector3i.ZERO
		normal[a] = -step[a]
	return {}


# --- Truhen und Öfen ----------------------------------------------------------------------------

func get_be(p: Vector3i) -> Dictionary:
	var c := chunk_at(p.x, p.z)
	if c == null:
		return {}
	var i := WWChunk.idx(p.x & 15, p.y, p.z & 15)
	return c.block_entities.get(i, {})


func set_be(p: Vector3i, data: Dictionary) -> void:
	var c := chunk_at(p.x, p.z)
	if c == null:
		return
	var i := WWChunk.idx(p.x & 15, p.y, p.z & 15)
	if data.is_empty():
		c.block_entities.erase(i)
	else:
		c.block_entities[i] = data
		if data.get("art", "") == "ofen":
			c.ticking[i] = true
	c.modified = true


# --- Takt: Wasser, Wachstum, Öfen ----------------------------------------------------------------

func _tick(dt: float) -> void:
	_water_step()
	for dx in range(-SIM_RADIUS, SIM_RADIUS + 1):
		for dz in range(-SIM_RADIUS, SIM_RADIUS + 1):
			var key := center + Vector2i(dx, dz)
			var c: WWChunk = chunks.get(key)
			if c == null or not c.lit:
				continue
			_tick_chunk(c, dt)


func _tick_chunk(c: WWChunk, dt: float) -> void:
	var x0 := c.key.x * 16
	var z0 := c.key.y * 16
	if not c.ticking.is_empty():
		for i in c.ticking.keys():
			var b := c.blocks[i]
			var x: int = x0 + (i >> 11)
			var z: int = z0 + ((i >> 7) & 15)
			var y: int = i & 127
			if c.block_entities.has(i) and B.is_furnace(b):
				_tick_furnace(c, i, x, y, z, b, dt)
			elif B.is_crop(b):
				var stage := B.crop_stage(b)
				if stage < 3 and maxi(c.sky[i], c.blk[i]) >= 9:
					var below := get_block(x, y - 1, z)
					var t := 110.0 if below == B.FARMLAND_WET else 220.0
					if B.is_farmland(below) and _rng.randf() < dt / t:
						set_block(x, y, z, b + 1, false)
			elif B.is_sapling(b):
				if maxi(c.sky[i], c.blk[i]) >= 9 and _rng.randf() < dt / 200.0:
					grow_tree(x, y, z, b - B.SAPLING_OAK)
			elif B.is_farmland(b):
				if _rng.randf() < dt / 4.0:
					_tick_farmland(x, y, z, b)
			else:
				c.ticking.erase(i)
	# Gras breitet sich aus, unter Blöcken wird es zu Erde
	for k in 2:
		var col := _rng.randi_range(0, 255)
		var y: int = c.sky_h[col] - 1
		if y < 1:
			continue
		var x := x0 + (col >> 4)
		var z := z0 + (col & 15)
		var b := c.blocks[((col >> 4) << 11) | ((col & 15) << 7) | y]
		if b == B.DIRT and light_at(x, y + 1, z).x >= 9:
			for t in 4:
				var g := get_block(x + _rng.randi_range(-1, 1), y + _rng.randi_range(-1, 1), z + _rng.randi_range(-1, 1))
				if g == B.GRASS:
					set_block(x, y, z, B.GRASS, false)
					break


func _tick_farmland(x: int, y: int, z: int, b: int) -> void:
	var wet := false
	for dx in range(-4, 5):
		for dz in range(-4, 5):
			for dy in [0, 1]:
				if B.is_water(get_block(x + dx, y + dy, z + dz)):
					wet = true
					break
			if wet:
				break
		if wet:
			break
	if wet and b == B.FARMLAND:
		set_block(x, y, z, B.FARMLAND_WET, false)
	elif not wet and b == B.FARMLAND_WET:
		set_block(x, y, z, B.FARMLAND, false)
	elif not wet and b == B.FARMLAND and not B.is_crop(get_block(x, y + 1, z)) and _rng.randf() < 0.08:
		set_block(x, y, z, B.DIRT)


func _tick_furnace(c: WWChunk, i: int, x: int, y: int, z: int, b: int, dt: float) -> void:
	var be: Dictionary = c.block_entities[i]
	var lit := WWRecipes.furnace_tick(be, dt)
	c.modified = true
	var facing := B.facing(b)
	var want := (B.FURNACE_LIT if lit else B.FURNACE) + facing
	if want != b:
		set_block(x, y, z, want, false)


## Baum wachsen lassen (Setzling). kind: 0 Eiche, 1 Birke, 2 Tanne. Gibt false zurück ohne Platz.
func grow_tree(x: int, y: int, z: int, kind: int) -> bool:
	var trunk: int = [4, 5, 6][kind] + _rng.randi_range(0, 2)
	if y + trunk + 2 >= H:
		return false
	for k in range(1, trunk + 2):
		var b := get_block(x, y + k, z, B.STONE)
		if b != B.AIR and not B.is_leaves(b):
			return false
	var log_id: int = [B.LOG_OAK, B.LOG_BIRCH, B.LOG_SPRUCE][kind]
	var leaf: int = [B.LEAVES_OAK, B.LEAVES_BIRCH, B.LEAVES_SPRUCE][kind]
	var top := y + trunk
	begin_batch()
	if kind == 2:
		for yy in range(y + 2, top + 2):
			var rr: int = [0, 1, 1, 2, 1, 2, 2, 3, 2, 3][clampi(top + 1 - yy, 0, 9)]
			_leaf_disk(x, yy, z, rr, leaf)
		_set_leaf(x, top + 2, z, leaf)
	else:
		for yy in range(top - 2, top + 2):
			_leaf_disk(x, yy, z, 2 if yy < top else 1, leaf)
	for yy in range(y, top):
		set_block(x, yy, z, log_id, false)
	end_batch()
	return true


func _leaf_disk(x: int, y: int, z: int, r: int, leaf: int) -> void:
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			if r > 1 and absi(dx) == r and absi(dz) == r and _rng.randf() < 0.6:
				continue
			_set_leaf(x + dx, y, z + dz, leaf)


func _set_leaf(x: int, y: int, z: int, leaf: int) -> void:
	var b := get_block(x, y, z, B.STONE)
	if b == B.AIR or b == B.TALL_GRASS:
		set_block(x, y, z, leaf, false)


# --- Wasser ---------------------------------------------------------------------------------------

## Wasser in der Nähe einer Änderung neu bewerten
func _water_touch(x: int, y: int, z: int) -> void:
	for d in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
			Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
		var p: Vector3i = Vector3i(x, y, z) + d
		if B.is_water(get_block(p.x, p.y, p.z)):
			queue_water(p)


func queue_water(p: Vector3i) -> void:
	if not _water_set.has(p):
		_water_set[p] = true
		_water_q.append(p)


## Nimmt Wasser die Zelle ein? (Luft, Pflanzen, Fackeln werden weggespült)
func _water_can_enter(b: int) -> bool:
	if b == B.AIR:
		return true
	return B.SOLID[b] == 0 and not B.is_water(b) and B.RENDER[b] != B.Render.NONE


func _water_step() -> void:
	if _water_q.is_empty():
		return
	var batch := _water_q
	_water_q = []
	_water_set.clear()
	var n := 0
	begin_batch()
	for p in batch:
		n += 1
		if n > 400:
			queue_water(p)
			continue
		_water_update(p)
	end_batch()


func _water_update(p: Vector3i) -> void:
	var b := get_block(p.x, p.y, p.z, -1)
	if b < 0 or not B.is_water(b):
		return
	var lvl := B.water_level(b)
	if lvl != 0:
		# erwartete Stufe aus den Nachbarn
		var expect := -1
		var above := get_block(p.x, p.y + 1, p.z)
		if B.is_water(above):
			expect = 8
		else:
			var best := 99
			var sources := 0
			for d in 4:
				var n := get_block(p.x + B.DIR_X[d], p.y, p.z + B.DIR_Z[d])
				var nl := B.water_level(n)
				if nl < 0:
					continue
				if nl == 0:
					sources += 1
				best = mini(best, 0 if nl == 8 else nl)
			var below := get_block(p.x, p.y - 1, p.z, B.STONE)
			if sources >= 2 and (B.SOLID[below] == 1 or below == B.WATER):
				expect = 0
			elif best < 7:
				expect = best + 1
		if expect != lvl:
			var nid := B.AIR
			if expect == 0:
				nid = B.WATER
			elif expect == 8:
				nid = B.WATER_FALL
			elif expect > 0:
				nid = B.WATER_FLOW + expect - 1
			set_block(p.x, p.y, p.z, nid, false)
			_water_touch(p.x, p.y, p.z)
			if nid == B.AIR:
				return
			lvl = expect
	# Ausbreiten
	var below2 := get_block(p.x, p.y - 1, p.z, B.STONE)
	if p.y > 0 and _water_can_enter(below2):
		_wash(p.x, p.y - 1, p.z, below2)
		set_block(p.x, p.y - 1, p.z, B.WATER_FALL, false)
		queue_water(Vector3i(p.x, p.y - 1, p.z))
		return
	if B.is_water(below2) and lvl != 0:
		return  # fällt in Wasser, breitet sich nicht seitlich aus
	var spread := 1 if lvl == 8 or lvl == 0 else lvl + 1
	if spread > 7:
		return
	for d in 4:
		var q := Vector3i(p.x + B.DIR_X[d], p.y, p.z + B.DIR_Z[d])
		var nb := get_block(q.x, q.y, q.z, -1)
		if nb < 0:
			continue
		var nl := B.water_level(nb)
		if _water_can_enter(nb) or (nl > spread and nl != 8):
			if nl < 0:
				_wash(q.x, q.y, q.z, nb)
			set_block(q.x, q.y, q.z, B.WATER_FLOW + spread - 1, false)
			queue_water(q)


func _wash(x: int, y: int, z: int, b: int) -> void:
	if b != B.AIR and not B.is_water(b):
		_drop_block(x, y, z, b)


# --- Fallender Sand -------------------------------------------------------------------------------

func start_falling(x: int, y: int, z: int) -> void:
	var b := get_block(x, y, z)
	if b != B.SAND and b != B.GRAVEL:
		return
	set_block(x, y, z, B.AIR, false)
	var node := MeshInstance3D.new()
	node.mesh = cube_mesh(b)
	node.material_override = mat_op
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position = Vector3(x, y, z)
	_falling.append({"b": b, "x": x, "z": z, "y": float(y), "v": 0.0, "node": node})
	# was darüber liegt, fällt mit
	var up := get_block(x, y + 1, z)
	if up == B.SAND or up == B.GRAVEL:
		start_falling(x, y + 1, z)
	_neighbor_updates(x, y, z, B.AIR)


func _update_falling(delta: float) -> void:
	var i := 0
	while i < _falling.size():
		var f: Dictionary = _falling[i]
		f["v"] = minf(f["v"] + 28.0 * delta, 40.0)
		var ny: float = f["y"] - f["v"] * delta
		var cell := floori(ny)
		if cell < 0 or not _can_fall_into(get_block(f["x"], cell, f["z"], B.STONE)):
			var land := cell + 1
			var at := get_block(f["x"], land, f["z"], B.STONE)
			if _can_fall_into(at):
				if at != B.AIR and not B.is_water(at):
					_drop_block(f["x"], land, f["z"], at)
				set_block(f["x"], land, f["z"], f["b"])
			elif drop_handler.is_valid():
				drop_handler.call(Vector3(f["x"] + 0.5, land + 0.5, f["z"] + 0.5), B.ITEM[f["b"]], 1, 0)
			(f["node"] as Node).queue_free()
			_falling.remove_at(i)
			continue
		f["y"] = ny
		(f["node"] as Node3D).position = Vector3(f["x"], ny, f["z"])
		i += 1


## Würfel mit den Texturen eines Blocks (für fallende Blöcke, Gegenstände, Hand). Ecke bei (0,0,0).
static func cube_mesh(b: int, size: float = 1.0, offset: Vector3 = Vector3.ZERO, light: float = 1.0) -> ArrayMesh:
	var s := WWMesher.Surf.new()
	for f in 6:
		var o: Vector3 = WWMesher._org[f]
		var u: Vector3 = WWMesher._uvec[f]
		var v: Vector3 = WWMesher._vvec[f]
		var start := s.v.size()
		for k in 4:
			var cu := 1 if k == 1 or k == 2 else 0
			var cv := 1 if k >= 2 else 0
			var pos := o + u * cu + v * cv
			s.v.append(pos * size + offset)
			s.uv.append(WWMesher._uv(f, pos))
			s.uv2.append(Vector2(B.TEX[b * 6 + f], 0))
			s.col.append(Color(light, 0.0, 1.0, WWMesher.SHADE[f]))
		s.idx.append_array([start, start + 1, start + 2, start, start + 2, start + 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s.arrays())
	return m
