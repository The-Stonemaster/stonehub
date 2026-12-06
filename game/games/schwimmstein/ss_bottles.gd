class_name SSBottles
extends Node3D
## Flaschenposten in der endlosen Welt: Der Raumplan legt fest, ob und wo eine Flasche treibt (stille
## Ecken, Kammern, Kanalenden, hinter Beeten, im ruhigen Inneren eines Wasserfalls). Sie schaukelt auf den
## Wellen, funkelt und klingt leise (Raumklang, bis 45 m). Fährt das Boot heran, wird sie eingesammelt.
## Eingesammelte Flaschen bleiben in dieser Welt weg (auch wenn der Raum neu geladen wird).

signal collected(room_id: int)

const CHIME_EVERY := 3.6

var water: SSWater
var world: SSWorld
var taken := {}            ## Raum-ID → true
var bottles := {}          ## Raum-ID → Bottle
var test_mode := false
var _body_mesh: ArrayMesh
var _glass_mesh: ArrayMesh
var _spark_mesh: QuadMesh
var _chime: AudioStream


class Bottle extends Node3D:
	var room_id := 0
	var home := Vector2.ZERO
	var phase := 0.0
	var sparkle: MeshInstance3D
	var audio: AudioStreamPlayer3D
	var chime_t := 0.0


func setup(world_ref: SSWorld, water_ref: SSWater) -> void:
	name = "Flaschenposten"
	world = world_ref
	water = water_ref
	world.room_added.connect(_on_room_added)
	world.room_removed.connect(_on_room_removed)
	var body := SSMesh.new()
	body.set_tiles(0.0)
	body.cylinder(Vector3(0, 0, 0.02), Vector3(0, 0, 1), 0.07, 0.3, 8, Color(0.97, 0.93, 0.80))
	body.cylinder(Vector3(0, 0, -0.26), Vector3(0, 0, 1), 0.045, 0.08, 8, Color(0.74, 0.54, 0.34))
	body.box(Vector3(0, 0.0, 0.02), Vector3(0.15, 0.02, 0.06), Color(0.85, 0.2, 0.18))
	_body_mesh = body.commit()
	var gl := SSMesh.new()
	gl.set_tiles(0.0)
	var gc := Color(0.42, 0.80, 0.56, 0.42)
	gl.cylinder(Vector3(0, 0, 0.04), Vector3(0, 0, 1), 0.1, 0.36, 10, gc)
	gl.cone(Vector3(0, 0, -0.14), Vector3(0, 0, -1), 0.1, 0.045, 0.08, 10, gc, Color(0, 0, 0, 0), 0.0, false)
	gl.cylinder(Vector3(0, 0, -0.25), Vector3(0, 0, 1), 0.045, 0.06, 8, gc, Color(0, 0, 0, 0), false)
	_glass_mesh = gl.commit()
	_spark_mesh = QuadMesh.new()
	_spark_mesh.size = Vector2(1.3, 1.3)
	var path := "res://audio/ss_chime.wav"
	if ResourceLoader.exists(path):
		_chime = load(path)


func reset() -> void:
	for id: int in bottles.keys():
		(bottles[id] as Node3D).queue_free()
	bottles.clear()
	taken.clear()


func _on_room_added(r: SSGen.Room) -> void:
	if r.bottle == Vector2.INF or taken.has(r.id) or bottles.has(r.id):
		return
	var b := Bottle.new()
	b.name = "Flasche_%d" % r.id
	b.room_id = r.id
	b.home = r.bottle
	b.phase = float(r.id % 997) * 0.37
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(b)
	b.position = Vector3(r.bottle.x, 0.0, r.bottle.y)
	var holder := Node3D.new()
	holder.name = "Flasche"
	holder.scale = Vector3.ONE * 1.7
	b.add_child(holder)
	var mi := MeshInstance3D.new()
	mi.mesh = _body_mesh
	mi.material_override = SSArt.world()
	mi.layers = SSArt.LAYER_BOAT
	holder.add_child(mi)
	var g := MeshInstance3D.new()
	g.mesh = _glass_mesh
	g.material_override = SSArt.glass()
	g.layers = SSArt.LAYER_BOAT
	holder.add_child(g)
	b.sparkle = MeshInstance3D.new()
	b.sparkle.mesh = _spark_mesh
	b.sparkle.material_override = SSArt.sparkle()
	b.sparkle.layers = SSArt.LAYER_FX
	b.sparkle.position = Vector3(0, 0.45, 0)
	b.add_child(b.sparkle)
	if _chime != null and not test_mode:
		b.audio = AudioStreamPlayer3D.new()
		b.audio.stream = _chime
		b.audio.bus = "Effekte"
		b.audio.unit_size = 7.0
		b.audio.max_distance = 45.0
		b.audio.volume_db = -6.0
		b.add_child(b.audio)
	b.chime_t = fmod(b.phase, CHIME_EVERY)
	bottles[r.id] = b


func _on_room_removed(r: SSGen.Room) -> void:
	if bottles.has(r.id):
		(bottles[r.id] as Node3D).queue_free()
		bottles.erase(r.id)


## Schaukeln, Funkeln, Klingen und Einsammeln (jedes Bild).
func update(delta: float, boat: SSBoat) -> void:
	var t := water.time
	var grab := -1
	var bp := Vector2.INF
	var reach := 0.0
	if boat != null and not boat.capsized:
		var xf := boat.get_global_transform_interpolated()
		bp = Vector2(xf.origin.x, xf.origin.z)
		var st: Array = boat.def["stations"]
		reach = absf(float(st[0][0]) - float(st[st.size() - 1][0])) * 0.4 + 0.9
	for id: int in bottles:
		var b: Bottle = bottles[id]
		var drift := Vector2(sin(t * 0.21 + b.phase), cos(t * 0.17 + b.phase * 1.3)) * 0.35
		var p := b.home + drift
		var h := water.height_at(p.x, p.y)
		b.position = Vector3(p.x, h - 0.02, p.y)
		b.rotation = Vector3(sin(t * 1.3 + b.phase) * 0.18 + 0.12, t * 0.12 + b.phase, cos(t * 1.1 + b.phase) * 0.22)
		var pulse := 0.65 + 0.35 * sin(t * 3.1 + b.phase) * sin(t * 1.7 + b.phase * 2.0)
		b.sparkle.scale = Vector3.ONE * maxf(0.2, pulse)
		b.sparkle.global_rotation = Vector3.ZERO
		if b.audio != null:
			b.chime_t -= delta
			if b.chime_t <= 0.0:
				b.chime_t = CHIME_EVERY
				b.audio.play()
		if bp != Vector2.INF and grab < 0 and p.distance_to(bp) < reach:
			grab = id
	if grab >= 0:
		collect(grab)


func collect(id: int) -> void:
	if not bottles.has(id):
		return
	var b: Bottle = bottles[id]
	water.emit_ring(b.position.x, b.position.z, 0.03)
	b.queue_free()
	bottles.erase(id)
	taken[id] = true
	collected.emit(id)


## Nächste Flasche (für Tests): Raum-ID oder −1.
func nearest(p: Vector3) -> int:
	var best := -1
	var bd := INF
	for id: int in bottles:
		var d := (bottles[id] as Node3D).position.distance_to(p)
		if d < bd:
			bd = d
			best = id
	return best
