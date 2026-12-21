class_name GGFlow
extends Node3D
## Schüttgut im Flug: Was aus Löffel, Schaufel, Mulde, Band oder Rinne fällt, wird zu Teilchen (Klumpen aus
## Steinen), die unter der Schwerkraft fallen, bis sie in einem Behälter (Mulde, Bunker) oder auf dem Gelände
## landen. Dort werden sie Teil des Haufens (Höhenfeld) und rutschen nach Böschungswinkel weiter.
## Jedes Teilchen trägt Volumen, Gold und Art – Mengen und Gold gehen nie verloren.
##
## Physik im festen Takt (step), Darstellung je Bild in einem MultiMesh (ein Zeichenaufruf), zwischen den Takten
## weich (eigene Interpolation, der Knoten ist von Godots Interpolation ausgenommen).

const MAX := 1400
const DRAG := 0.04
const GRAVITY := 9.81
const LIFE := 8.0

## Behälter: Objekte mit catch_particle(p, v, vol, gold, kind) -> bool und world_aabb() -> AABB
var sinks: Array = []
var terrain: GGTerrain
var count := 0
var pos := PackedVector3Array()
var prev := PackedVector3Array()
var vel := PackedVector3Array()
var vol := PackedFloat32Array()
var gold := PackedFloat32Array()
var kind := PackedByteArray()
var age := PackedFloat32Array()
var seedv := PackedFloat32Array()
var landed_vol := 0.0           ## Statistik: zuletzt gelandetes Volumen (für Klang)
var landed_events := 0
var mm: MultiMesh
var mmi: MultiMeshInstance3D
var _buf := PackedFloat32Array()
var _sink_boxes: Array[AABB] = []
const KIND_COL := [Color(0.43, 0.34, 0.25), Color(0.7, 0.56, 0.33), Color(0.7, 0.68, 0.63)]


func setup(t: GGTerrain) -> void:
	terrain = t
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for arr in [pos, prev, vel]:
		arr.resize(MAX)
	for arr in [vol, gold, age, seedv]:
		arr.resize(MAX)
	kind.resize(MAX)
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _clump_mesh()
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = GGArt.lit(0.9, 0.15, true)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.custom_aabb = AABB(Vector3(-130, -20, -130), Vector3(260, 80, 260))
	add_child(mmi)
	_buf.resize(MAX * 16)


## Klumpen aus drei kleinen Steinen (Einheitsgröße ca. 1 m), Farbe kommt je Teilchen.
static func _clump_mesh() -> ArrayMesh:
	var m := GGMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	m.fblob(Vector3(0, 0, 0), Vector3(0.42, 0.34, 0.4), Color(1, 1, 1), rng, 0.25, Color(0, 0, 0, 0), false)
	m.fblob(Vector3(0.3, 0.12, 0.18), Vector3(0.26, 0.22, 0.27), Color(0.92, 0.92, 0.92), rng, 0.3, Color(0, 0, 0, 0), false)
	m.fblob(Vector3(-0.22, 0.1, -0.24), Vector3(0.24, 0.2, 0.22), Color(0.85, 0.85, 0.85), rng, 0.3, Color(0, 0, 0, 0), false)
	m.fblob(Vector3(0.05, -0.18, 0.3), Vector3(0.2, 0.17, 0.19), Color(0.95, 0.95, 0.95), rng, 0.3, Color(0, 0, 0, 0), false)
	return m.commit()


func emit(p: Vector3, v: Vector3, volume: float, g: float, k: int) -> void:
	if volume <= 0.0:
		return
	if count >= MAX:
		# Kein Platz mehr: sofort ablegen, damit nichts verloren geht
		_land(p, volume, g, k)
		return
	var i := count
	pos[i] = p
	prev[i] = p
	vel[i] = v
	vol[i] = volume
	gold[i] = g
	kind[i] = k
	age[i] = 0.0
	seedv[i] = randf() * 100.0
	count += 1


## Teilt eine Menge in Teilchen passender Größe (ca. size m³ je Teilchen) entlang einer Kante.
func emit_spread(center: Vector3, side: Vector3, half_w: float, v: Vector3, volume: float, g: float, k: int,
		size: float = 0.035) -> void:
	if volume <= 0.0:
		return
	var n := clampi(int(ceilf(volume / size)), 1, 24)
	var vv := volume / n
	var gg := g / n
	for i in n:
		var s := (randf() * 2.0 - 1.0) * half_w
		var jitter := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.4
		emit(center + side * s, v + jitter, vv, gg, k)


func step(dt: float) -> void:
	landed_vol = 0.0
	if count == 0:
		return
	_sink_boxes.clear()
	for s in sinks:
		_sink_boxes.append(s.world_aabb())
	var i := 0
	var t := terrain
	while i < count:
		var p := pos[i]
		var v := vel[i]
		prev[i] = p
		v.y -= GRAVITY * dt
		v *= 1.0 - DRAG * dt
		p += v * dt
		age[i] += dt
		var done := false
		for s_i in _sink_boxes.size():
			if _sink_boxes[s_i].has_point(p):
				if sinks[s_i].catch_particle(p, v, vol[i], gold[i], kind[i]):
					done = true
					break
		if not done:
			var gh := t.height_at(p.x, p.z)
			if p.y <= gh or age[i] > LIFE or not t.inside(p.x, p.z):
				_land(Vector3(p.x, gh, p.z), vol[i], gold[i], kind[i])
				done = true
		if done:
			landed_vol += vol[i]
			landed_events += 1
			count -= 1
			if i < count:
				pos[i] = pos[count]
				prev[i] = prev[count]
				vel[i] = vel[count]
				vol[i] = vol[count]
				gold[i] = gold[count]
				kind[i] = kind[count]
				age[i] = age[count]
				seedv[i] = seedv[count]
			continue
		pos[i] = p
		vel[i] = v
		i += 1


func _land(p: Vector3, volume: float, g: float, k: int) -> void:
	terrain.deposit_at(p.x, p.z, volume, g, k)


## Menge, die gerade in der Luft ist (Bilanz in Tests).
func airborne() -> Vector2:
	var v := 0.0
	var g := 0.0
	for i in count:
		v += vol[i]
		g += gold[i]
	return Vector2(v, g)


func update_visual() -> void:
	mm.visible_instance_count = count
	if count == 0:
		return
	var f := Engine.get_physics_interpolation_fraction()
	var tnow := Time.get_ticks_msec() * 0.001
	for i in count:
		var p := prev[i].lerp(pos[i], f)
		var s := pow(vol[i], 1.0 / 3.0) * 1.35
		var a := seedv[i] + tnow * 3.0
		var ca := cos(a) * s
		var sa := sin(a) * s
		var b := i * 16
		# Basis: Drehung um eine schräge Achse (genügt für taumelnde Klumpen)
		_buf[b] = ca
		_buf[b + 1] = 0.0
		_buf[b + 2] = sa
		_buf[b + 3] = p.x
		_buf[b + 4] = sa * 0.3
		_buf[b + 5] = s
		_buf[b + 6] = -ca * 0.3
		_buf[b + 7] = p.y
		_buf[b + 8] = -sa
		_buf[b + 9] = 0.0
		_buf[b + 10] = ca
		_buf[b + 11] = p.z
		var c: Color = KIND_COL[kind[i]]
		var shade := 0.85 + 0.3 * fmod(seedv[i], 1.0)
		_buf[b + 12] = c.r * shade
		_buf[b + 13] = c.g * shade
		_buf[b + 14] = c.b * shade
		_buf[b + 15] = 1.0
	RenderingServer.multimesh_set_buffer(mm.get_rid(), _buf)
