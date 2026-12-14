class_name SKRaceView
extends Node3D
## Grafik eines Rennens: Karts (SKKartView), Item-Kisten und Münzen (je ein MultiMesh), Objekte der Items,
## Gefahren der Strecke, Effekte aus den Rennereignissen, Geist im Zeitfahren. Alles je Bild aus dem Zustand
## von SKRace, weich zwischen den Physiktakten.

var race: SKRace
var fx: SKFx
var cam: SKCamera
var views: Array[SKKartView] = []
var box_mm: MultiMesh
var coin_mm: MultiMesh
var obj_nodes := {}               ## Obj → MeshInstance3D
var obj_pool := {}                ## Art → Array[MeshInstance3D] (frei)
var hazard_nodes: Array[Node3D] = []
var ghost_view: SKKartView
var ghost_kart: SKKart
var quake_node: MeshInstance3D
var cloud_nodes := {}             ## Kart → MeshInstance3D
var heart_nodes := {}
var t := 0.0
var player_view: SKKartView
var event_sink: Callable          ## für Ton und Anzeige (bekommt jedes Ereignis)


func setup(r: SKRace, camera: SKCamera, p_fx: SKFx) -> void:
	race = r
	cam = camera
	fx = p_fx
	name = "Rennen"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for k in r.karts:
		var v := SKKartView.new()
		add_child(v)
		v.setup(k)
		views.append(v)
		if k.is_player:
			player_view = v
	# Item-Kisten und Münzen
	if not r.boxes.is_empty():
		box_mm = _mm(SKItemArt.mesh("box"), r.boxes.size() + 12, "Kisten")
	if not r.coins.is_empty():
		coin_mm = _mm(SKItemArt.mesh("coin"), r.coins.size(), "Muenzen")
	_setup_hazards()
	quake_node = MeshInstance3D.new()
	quake_node.mesh = SKItemArt.mesh("beben")
	quake_node.visible = false
	add_child(quake_node)
	if r.mode == "tt" and r.ghost_play != null:
		ghost_kart = SKKart.new()
		ghost_kart.setup(99, r.ghost_play.char_id, r.ghost_play.kart_id, "150")
		ghost_view = SKKartView.new()
		add_child(ghost_view)
		ghost_view.setup(ghost_kart)
		ghost_view.visible = false
		_ghostify(ghost_view)


func _mm(mesh: Mesh, count: int, nm: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 2000.0
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mmi)
	return mm


func _ghostify(v: SKKartView) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.6, 0.85, 1.0, 0.35)
	mat.vertex_color_use_as_albedo = false
	for n in v.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi != v.shadow:
			mi.material_override = mat


func _setup_hazards() -> void:
	var hz := race.hazards
	for h in hz.items:
		var n := MeshInstance3D.new()
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		match hz.kind:
			"schafe":
				n.mesh = SKHazardArt.sheep()
			"staubteufel":
				n.mesh = SKHazardArt.dust_devil()
			"asteroiden":
				n.mesh = SKHazardArt.asteroid()
			"truemmer":
				n.mesh = SKHazardArt.debris()
		add_child(n)
		hazard_nodes.append(n)


func update(frac: float, dt: float) -> void:
	t += dt
	var cp := cam.global_position if cam != null else Vector3.ZERO
	for v in views:
		v.look_back = v.kart.is_player and v.kart.in_back
		v.update(frac, dt, cp)
		v.hide_for_ghost = v.kart.ghost_t > 0.0 and not v.kart.is_player
	_boxes(dt)
	_coins()
	_objects(frac, dt)
	_hazards(dt)
	_extras(dt)
	if ghost_view != null:
		var smp := race.ghost_play.sample(race.time)
		ghost_view.visible = not smp.is_empty() and race.phase == SKRace.Phase.RACE
		if not smp.is_empty():
			ghost_kart.prev_pos = ghost_kart.pos
			ghost_kart.pos = smp[0]
			ghost_kart.prev_fwd = ghost_kart.fwd
			ghost_kart.fwd = smp[1]
			ghost_kart.speed = 20.0
			ghost_view.update(1.0, dt, cp)
	for e in race.take_events():
		_event(e)
		if event_sink.is_valid():
			event_sink.call(e)
	fx.update(dt)


func _boxes(dt: float) -> void:
	if box_mm == null:
		return
	var n := 0
	for b in race.boxes:
		var rest := float(b["t"])
		if rest > 0.0 and rest < 1e8:
			if rest > 0.4:
				continue
		elif rest >= 1e8:
			continue
		if n >= box_mm.instance_count:
			break
		var sc := 1.0
		if rest > 0.0:
			sc = clampf(1.0 - rest / 0.4, 0.05, 1.0)
		var spin := float(b["spin"]) + t * 1.4
		var p: Vector3 = b["pos"]
		var bb := Basis(Vector3.UP, spin) * Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.FORWARD, 0.35)
		box_mm.set_instance_transform(n, Transform3D(bb.scaled(Vector3(sc, sc, sc) * 1.25), p + Vector3.UP * sin(t * 2.0 + spin) * 0.12))
		n += 1
	box_mm.visible_instance_count = n


func _coins() -> void:
	if coin_mm == null:
		return
	var n := 0
	for c in race.coins:
		if float(c["t"]) > 0.0:
			continue
		var p: Vector3 = c["pos"]
		coin_mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, t * 3.0 + p.x).scaled(Vector3(1.3, 1.3, 1.3)), p))
		n += 1
	coin_mm.visible_instance_count = n


func _obj_mesh_key(o: SKItems.Obj) -> String:
	match o.kind:
		"muenze_drop":
			return "coin"
		"kies":
			return "kies_spur"
		"kreis_gruen":
			return "gruen"
		"kreis_rot":
			return "rot"
	return o.kind


func _objects(frac: float, dt: float) -> void:
	var seen := {}
	for o in race.objs:
		if not o.alive:
			continue
		seen[o] = true
		var mi: MeshInstance3D = obj_nodes.get(o, null)
		if mi == null:
			mi = _take(_obj_mesh_key(o))
			obj_nodes[o] = mi
		var p := o.prev.lerp(o.pos, frac)
		var sc := 1.0
		var b := Basis(Vector3.UP, o.spin)
		match o.kind:
			"riesenbanane":
				sc = 2.4
			"riesenstein":
				sc = o.radius
				b = _roll_basis(o)
			"lawine":
				sc = o.radius
				b = Basis(o_track_right(o), o.spin)
				if fmod(t, 0.06) < dt:
					fx.emit("puff", p - Vector3.UP * o.radius * 0.8, Vector3(randf_range(-2, 2), 2.0, randf_range(-2, 2)),
						Color(0.75, 0.68, 0.6, 0.7), 1.2, 2.5, 2.0, -0.5)
			"stachel":
				sc = 1.5
				b = Basis(Vector3.UP, o.spin)
				if fmod(t, 0.05) < dt:
					fx.emit("spark", p, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)), Color(0.4, 0.6, 1.0), 0.4, 0.8, -1.0, 0.0)
			"falle":
				sc = 1.15
				b = Basis(Vector3.UP, t * 1.4) * Basis(Vector3.RIGHT, 0.35)
			"hindernis":
				sc = 1.0
				b = Basis.IDENTITY
			"kies":
				sc = 1.0
				b = Basis.IDENTITY
			"besen":
				b = Basis(Vector3.UP, atan2(-race.track.main().tan_at(race.track.main().wrap_s(race.track.start_s + o.prog)).x,
					-race.track.main().tan_at(race.track.main().wrap_s(race.track.start_s + o.prog)).z))
				sc = 1.6
			"feuer", "eis":
				sc = 0.9
				if fmod(t, 0.05) < dt:
					fx.emit("puff", p, Vector3.UP * 0.5, Color(1.0, 0.5, 0.2, 0.6) if o.kind == "feuer" else Color(0.7, 0.9, 1.0, 0.6), 0.4, 0.5, 0.6)
			"bombe":
				sc = 1.0 + (0.15 * absf(sin(o.age * (6.0 + o.age * 4.0))) if o.state != "held" else 0.0)
			_:
				if o.kind.begins_with("kreis_"):
					sc = 0.7
		mi.transform = Transform3D(b.scaled(Vector3(sc, sc, sc)), p)
		mi.visible = true
	# nicht mehr benutzte zurück in den Pool
	for o in obj_nodes.keys():
		if not seen.has(o):
			var mi: MeshInstance3D = obj_nodes[o]
			mi.visible = false
			var key: String = mi.get_meta("key")
			(obj_pool[key] as Array).append(mi)
			obj_nodes.erase(o)


func o_track_right(o: SKItems.Obj) -> Vector3:
	var m := race.track.main()
	return m.right_at(m.wrap_s(race.track.start_s + o.prog))


func _roll_basis(o: SKItems.Obj) -> Basis:
	var v := Vector3(o.vel.x, 0, o.vel.z)
	if v.length_squared() < 0.01:
		return Basis.IDENTITY
	var axis := v.normalized().cross(Vector3.UP).normalized()
	return Basis(axis, -o.age * v.length() / maxf(o.radius, 0.1))


func _take(key: String) -> MeshInstance3D:
	if not obj_pool.has(key):
		obj_pool[key] = []
	var pool: Array = obj_pool[key]
	if not pool.is_empty():
		return pool.pop_back()
	var mi := MeshInstance3D.new()
	mi.mesh = SKItemArt.mesh(key)
	mi.set_meta("key", key)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	return mi


func _hazards(dt: float) -> void:
	var hz := race.hazards
	for i in hazard_nodes.size():
		var h: Dictionary = hz.items[i]
		var n := hazard_nodes[i]
		var p: Vector3 = h["pos"]
		match hz.kind:
			"schafe":
				var m := race.track.main()
				var dir := m.right_at(float(h["s"])) * float(h.get("dir", 1.0))
				n.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), p + Vector3.UP * absf(sin(t * 7.0 + float(h["phase"]))) * 0.08)
			"staubteufel":
				n.transform = Transform3D(Basis(Vector3.UP, t * 6.0), p)
				if fmod(t + float(h["phase"]), 0.08) < dt:
					fx.emit("puff", p + Vector3(randf_range(-1, 1), randf_range(0, 2), randf_range(-1, 1)), Vector3(randf_range(-1, 1), 3.0, randf_range(-1, 1)),
						Color(0.85, 0.65, 0.45, 0.6), 1.0, 1.4, 1.2, -1.0)
			"asteroiden":
				n.transform = Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), t * 0.8 + float(h["phase"])).scaled(Vector3(2.2, 2.2, 2.2)), p)
			"truemmer":
				var st := str(h["state"])
				n.visible = st == "warn" or st == "impact"
				if st == "warn":
					var fall := clampf(float(h["t"]) / 1.3, 0.0, 1.0)
					n.transform = Transform3D(Basis(Vector3.UP, t * 2.0).scaled(Vector3(2.2, 2.2, 2.2)), p + Vector3.UP * (2.0 + fall * 28.0))
					if fmod(t, 0.1) < dt:
						fx.ring(p + Vector3.UP * 0.1, Color(1.0, 0.3, 0.2, 0.8), 2.8, 0.3)
				elif st == "impact":
					n.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(2.2, 2.2, 2.2)), p + Vector3.UP * 1.0)


## Gewitterwolken, Schutzherzen, Bebenblock über den Karts.
func _extras(dt: float) -> void:
	for v in views:
		var k := v.kart
		var cloud: MeshInstance3D = cloud_nodes.get(k, null)
		if k.cloud_t > 0.0:
			if cloud == null:
				cloud = MeshInstance3D.new()
				cloud.mesh = SKItemArt.mesh("wolke")
				add_child(cloud)
				cloud_nodes[k] = cloud
			cloud.visible = true
			cloud.global_position = v.global_position + Vector3.UP * 3.0
			cloud.rotation.y = t
			if k.cloud_t < 2.0 and fmod(t, 0.3) < dt:
				fx.emit("spark", cloud.global_position, Vector3.DOWN * 6.0, Color(1.0, 0.95, 0.5), 0.25, 0.7)
		elif cloud != null:
			cloud.visible = false
		var hearts: MeshInstance3D = heart_nodes.get(k, null)
		if k.hearts > 0:
			if hearts == null:
				hearts = MeshInstance3D.new()
				hearts.mesh = SKItemArt.mesh("herz")
				add_child(hearts)
				heart_nodes[k] = hearts
			hearts.visible = true
			var a := t * 3.0
			hearts.global_transform = Transform3D(Basis(Vector3.UP, a * 2.0).scaled(Vector3(0.7, 0.7, 0.7)),
				v.global_position + Vector3(cos(a) * 1.5, 1.0, sin(a) * 1.5))
		elif hearts != null:
			hearts.visible = false
	if race.quake_t > 0.0 and race.quake_owner != null:
		quake_node.visible = true
		var qv := views[race.quake_owner.id]
		var f := race.quake_t / 1.2
		quake_node.global_transform = Transform3D(Basis(Vector3.UP, t * 3.0).scaled(Vector3.ONE * (1.6 + (1.0 - f) * 0.6)), qv.global_position + Vector3.UP * (3.2 + f))
	else:
		quake_node.visible = false


# --- Ereignisse → Effekte -------------------------------------------------------------------------

func _event(e: Dictionary) -> void:
	var tp := str(e["type"])
	var p: Vector3 = e.get("pos", Vector3.ZERO)
	var k: SKKart = e.get("kart", null)
	var is_p := k != null and k.is_player
	match tp:
		"box":
			fx.burst(p, Color(1.0, 0.9, 0.5), 14, 4, 0, 6.0)
			for i in 10:
				fx.emit("confetti", p, Vector3(randf_range(-4, 4), randf_range(2, 6), randf_range(-4, 4)), Color.from_hsv(randf(), 0.6, 1.0), 0.8, 1.2, 0.0, 9.0)
		"coin":
			fx.emit("spark", p + Vector3.UP, Vector3.UP * 3.0, Color(1.0, 0.85, 0.3), 0.4, 1.0, -1.0)
		"explode":
			fx.burst(p, Color(1.0, 0.6, 0.2), 30, 14, 8, 11.0)
			fx.ring(p + Vector3.UP * 0.3, Color(1.0, 0.7, 0.3, 0.9), float(e.get("radius", 5.0)), 0.45)
			_shake(p, 1.0)
		"hit", "k_tumble", "k_launch":
			fx.burst(p + Vector3.UP * 0.6, Color(1.0, 1.0, 0.8), 12, 5, 0, 6.0)
			if is_p:
				_shake(p, 0.6)
		"k_spin":
			fx.burst(p + Vector3.UP * 0.4, Color(1.0, 0.95, 0.6), 6, 3, 0, 4.0)
		"k_flat", "squash":
			fx.burst(p, Color(0.8, 0.8, 0.8), 4, 8, 4, 5.0)
			if is_p:
				_shake(p, 0.7)
		"pop":
			fx.burst(p, Color(1.0, 1.0, 1.0), 8, 3, 2, 5.0)
		"bounce":
			fx.emit("spark", p, Vector3.UP * 2.0, Color(1, 1, 1), 0.2, 0.6)
		"k_wall":
			fx.burst(p + Vector3.UP * 0.4, Color(1.0, 0.85, 0.5), 8, 2, 0, 4.0)
		"k_boost_mt", "k_boost_pad", "k_boost_rocket", "k_boost_slip":
			var c := Color(0.4, 0.6, 1.0) if tp == "k_boost_mt" else Color(1.0, 0.6, 0.2)
			for i in 6:
				fx.emit("spark", p + Vector3.UP * 0.4, Vector3(randf_range(-2, 2), randf_range(1, 3), randf_range(-2, 2)), c, 0.4, 0.8, -1.0)
		"k_land":
			for i in 5:
				fx.emit("puff", p, Vector3(randf_range(-3, 3), 0.8, randf_range(-3, 3)), Color(0.9, 0.88, 0.82, 0.6), 0.6, 0.9, 1.2)
		"k_fall":
			if k != null and k.splash:
				for i in 16:
					fx.emit("puff", p, Vector3(randf_range(-3, 3), randf_range(4, 8), randf_range(-3, 3)), Color(0.7, 0.85, 1.0, 0.8), 0.9, 0.8, 0.6, 14.0)
		"lightning":
			for v in views:
				if v.kart != k and v.kart.shrink_t > 0.0:
					fx.emit("spark", v.global_position + Vector3.UP * 2.0, Vector3.DOWN * 8.0, Color(1.0, 1.0, 0.6), 0.3, 2.0, -2.0)
		"quake":
			fx.ring(p, Color(1.0, 0.6, 0.2, 0.9), 40.0, 0.7)
			_shake(p, 1.2)
		"horn":
			fx.ring(p + Vector3.UP * 0.5, Color(1.0, 0.9, 0.4, 0.9), 8.0, 0.35)
		"tail":
			fx.ring(p + Vector3.UP * 0.5, Color(1.0, 0.8, 0.5, 0.7), 2.8, 0.25)
		"swap":
			var o: SKKart = e.get("other", null)
			fx.ring(p + Vector3.UP * 0.5, Color(0.8, 0.4, 1.0, 0.9), 4.0, 0.4)
			if o != null:
				fx.ring(o.pos + Vector3.UP * 0.5, Color(0.8, 0.4, 1.0, 0.9), 4.0, 0.4)
		"debris":
			fx.burst(p, Color(0.7, 0.66, 0.6), 10, 12, 10, 9.0)
			_shake(p, 0.8)
		"crumble":
			fx.burst(p, Color(0.6, 0.55, 0.5), 6, 14, 14, 8.0)
		"heart_catch":
			fx.burst(p + Vector3.UP, Color(1.0, 0.4, 0.5), 12, 0, 0, 5.0)
		"steal", "hex":
			fx.burst(p + Vector3.UP, Color(0.7, 0.4, 1.0), 14, 6, 0, 5.0)
		"finish":
			if is_p:
				for i in 60:
					fx.emit("confetti", p + Vector3.UP * 4.0, Vector3(randf_range(-6, 6), randf_range(2, 10), randf_range(-6, 6)),
						Color.from_hsv(randf(), 0.7, 1.0), 3.0, 1.5, 0.0, 6.0)


func _shake(p: Vector3, amount: float) -> void:
	if cam == null:
		return
	var d := cam.global_position.distance_to(p)
	cam.shake = maxf(cam.shake, amount * clampf(1.0 - d / 40.0, 0.0, 1.0))
