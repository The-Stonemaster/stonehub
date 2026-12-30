class_name GGAudio
extends Node
## Ton von Goldgestein: Diesel des gesteuerten Fahrzeugs (mehrere Drehzahlschichten, laufen phasengleich und werden nach
## Drehzahl und Last gemischt), Turbolader, Hydraulik, Schwenkmotor, Ketten Glied für Glied, Schaben, Steine, Schütten auf
## Erde oder in eine Mulde, Anschläge, Rückfahrwarner, Scheibenwischer, Wind und Vögel, die Waschanlage im Raum und
## Ereignisse (Hupe, Kasse, Kauf, Alarm). Im Führerhaus klingt alles gedämpft. Beide Busse hängen am Effekte-Bus.

const DIR := "res://games/goldgestein/snd/"
const BUS_M := "GG Maschine"
const BUS_U := "GG Umgebung"
const LOOPS := ["engine", "turbo", "hydraulic", "swing", "scrape", "pour", "pour_bed", "tracks", "squeak", "wind", "birds"]
const AMBIENT := ["wind", "birds"]
const SHOTS := ["wiper", "valve", "stone", "link", "thud", "clang"]

## Dieselmotor aus Drehzahlschichten. steps = Drehzahl der Schichten ohne Last (1 = 1800/min), dahinter eine für Volllast
class Motor extends RefCounted:
	var stream := AudioStreamSynchronized.new()
	var steps: Array
	var gain := PackedFloat32Array()

	func _init(files: Array, p_steps: Array) -> void:
		steps = p_steps
		stream.stream_count = files.size()
		gain.resize(files.size())
		for i in files.size():
			stream.set_sync_stream(i, GGAudio.looped(files[i]))
			stream.set_sync_stream_volume(i, -60.0)

	func mix(rho: float, load: float, dt: float) -> void:
		var n := steps.size()
		var w := PackedFloat32Array()
		w.resize(n + 1)
		var hi := 0
		while hi < n - 1 and float(steps[hi]) < rho:
			hi += 1
		var lo := maxi(hi - 1, 0)
		var x := clampf((rho - steps[lo]) / maxf(steps[hi] - steps[lo], 0.001), 0.0, 1.0)
		w[lo] = 1.0 - x
		w[hi] = x if hi != lo else 1.0
		var l := smoothstep(0.08, 0.85, load) * smoothstep(steps[0], steps[0] + 0.25, rho)
		for i in n:
			w[i] *= 1.0 - l
		w[n] = l
		for i in n + 1:
			gain[i] = lerpf(gain[i], w[i], minf(1.0, dt * 14.0))
			stream.set_sync_stream_volume(i, linear_to_db(maxf(gain[i], 0.001)))


var cam: GGCamera
var snd := {}
var plant_snd: AudioStreamPlayer3D
var _motors := {}
var _motor: Motor
var _v: GGVehicle
var _playing := false
var _rpm := 0.0
var _power := 0.0
var _power_slow := 0.0
var _spool := 0.0
var _flow := 0.0
var _flow_top := 0.0
var _idle_t := 99.0
var _joints := [0.0, 0.0, 0.0, 0.0]
var _link := [0.0, 0.5]
var _hit_t := 0.0
var _beep_t := 0.0
var _wiper_t := 0.0


func setup(camera: GGCamera, plant_pos: Vector3) -> void:
	name = "Ton"
	cam = camera
	for b: String in [BUS_M, BUS_U]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Effekte")
			AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
	_motors = {
		"motor": Motor.new(["motor_idle", "motor_mid", "motor_high", "motor_load"], [0.5, 0.74, 1.0]),
		"truck": Motor.new(["truck_idle", "truck_load"], [0.36]),
	}
	for n: String in LOOPS + SHOTS:
		var pl := AudioStreamPlayer.new()
		pl.bus = BUS_U if n in AMBIENT else BUS_M
		pl.volume_db = -60.0
		if ResourceLoader.exists(DIR + n + "0.wav"):       # mehrere Varianten, zufällig gewählt
			var rs := AudioStreamRandomizer.new()
			rs.random_pitch = 1.12
			rs.random_volume_offset_db = 2.5
			var k := 0
			while ResourceLoader.exists(DIR + "%s%d.wav" % [n, k]):
				rs.add_stream(-1, load(DIR + "%s%d.wav" % [n, k]))
				k += 1
			pl.stream = rs
			pl.max_polyphony = 6
		elif n in LOOPS and n != "engine":
			pl.stream = looped(n)
		elif n != "engine":
			pl.stream = load(DIR + n + ".wav")
		add_child(pl)
		snd[n] = pl
	plant_snd = AudioStreamPlayer3D.new()
	plant_snd.stream = _loop(load("res://audio/gg_anlage.wav"))
	plant_snd.bus = BUS_U
	plant_snd.unit_size = 14.0
	plant_snd.max_distance = 140.0
	plant_snd.volume_db = -80.0
	plant_snd.position = plant_pos + Vector3(0, 3, 0)
	add_child(plant_snd)


func _exit_tree() -> void:
	for b: String in [BUS_M, BUS_U]:
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			AudioServer.remove_bus(i)


static func looped(n: String) -> AudioStreamWAV:
	return _loop(load(DIR + n + ".wav"))


static func _loop(w: AudioStreamWAV) -> AudioStreamWAV:
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = roundi(w.get_length() * w.mix_rate)
	return w


func _shot(n: String, vol: float, pitch := 1.0) -> void:
	var pl: AudioStreamPlayer = snd[n]
	pl.volume_db = linear_to_db(maxf(vol, 0.001))
	pl.pitch_scale = maxf(pitch, 0.1)
	pl.play()


func _vol(n: String, x: float, dt: float) -> void:
	var pl: AudioStreamPlayer = snd[n]
	pl.volume_db = lerpf(pl.volume_db, linear_to_db(maxf(x, 0.001)), minf(1.0, dt * 12.0))


## Schleifen an- oder abstellen: Am Titelbild und in der Pause läuft nichts mit (spart Rechenzeit).
func _run(on: bool) -> void:
	if on == _playing:
		return
	_playing = on
	for n: String in LOOPS:
		var pl: AudioStreamPlayer = snd[n]
		pl.volume_db = -60.0
		if not on:
			pl.stop()
		elif pl.stream != null:
			pl.play()
	if on:
		plant_snd.play()
	else:
		plant_snd.stop()


func _take(v: GGVehicle) -> void:
	_v = v
	_motor = _motors["truck" if v is GGTruck or v is GGLoader else "motor"]
	var pl: AudioStreamPlayer = snd["engine"]
	pl.stream = _motor.stream
	pl.play()
	_rpm = 0.4
	_joints = _pose(v)
	_flow_top = 0.0


## Stellung der Hydraulik (für die Geschwindigkeit der Zylinder)
static func _pose(v: GGVehicle) -> Array:
	if v is GGExcavator:
		var e := v as GGExcavator
		return [e.q[0], e.q[1], e.q[2], 0.0]
	if v is GGLoader:
		return [(v as GGLoader).arm, (v as GGLoader).tilt, 0.0, 0.0]
	if v is GGDozer:
		return [(v as GGDozer).blade_y * 2.0, (v as GGDozer).blade_tilt * 3.0, 0.0, 0.0]
	return [(v as GGTruck).bed_angle * 2.0, 0.0, 0.0, 0.0]


## Je Bild: v = gesteuertes Fahrzeug (oder null), plant = Anlage, vehicles = alle Fahrzeuge
func update(dt: float, v: GGVehicle, plant: GGPlant, vehicles: Array[GGVehicle], active: bool) -> void:
	_run(active and v != null)
	if not _playing:
		return
	if v != _v:
		_take(v)
	var inside := cam.mode == GGCamera.Mode.CAB
	var size := int(v.def.get("size", 1))
	var deep: float = [1.2, 1.0, 0.87][clampi(size, 0, 2)]      # große Maschinen klingen tiefer
	var tm := Time.get_ticks_msec() * 0.001
	# Hydraulik: Bewegung der Zylinder
	var pose := _pose(v)
	var mv := 0.0
	for i in 4:
		mv += absf(pose[i] - _joints[i])
	_joints = pose
	_flow = lerpf(_flow, clampf(mv / maxf(dt, 0.001) * 0.8, 0.0, 1.0), minf(1.0, dt * 14.0))
	var sw := absf((v as GGExcavator).s[33]) if v is GGExcavator else 0.0
	var vl := absf(v.belt[0])
	var vr := absf(v.belt[1])
	var drive := (vl + vr) * 0.5
	var load := clampf(v.pressure, 0.0, 1.2)
	# Motor: Ketten- und Baumaschinen halten die Drehzahl und fallen nach vier Sekunden in den Leerlauf. Greift die
	# Hydraulik zu, bricht die Drehzahl kurz ein und der Regler gibt Gas. Räder: Drehzahl aus dem Antrieb.
	var gas: float
	var x: float
	if v.wheels.is_empty():
		_idle_t = 0.0 if _flow > 0.04 or sw > 0.05 or drive > 0.05 else _idle_t + dt
		_power = lerpf(_power, clampf(load * 0.75 + _flow * 0.42 + minf(sw, 1.0) * 0.20 + minf(drive, 2.0) * 0.16, 0.0, 1.0), minf(1.0, dt * 9.0))
		_power_slow = lerpf(_power_slow, _power, minf(1.0, dt * 1.8))
		var base := 0.5 if _idle_t > 4.0 else 1.0
		var want := base - 0.06 * _power - 0.26 * clampf(_power - _power_slow, -0.25, 1.0)
		_rpm = lerpf(_rpm, want, minf(1.0, dt * (3.0 if want > _rpm else (1.4 if base < 0.9 else 7.0))))
		x = smoothstep(0.55, 0.90, _rpm)
		gas = clampf(_power + maxf(base - 0.06 - _rpm, 0.0) * 1.6, 0.0, 1.0)
	else:
		var top := float(v.def["engine"]["max"])
		var idle := float(v.def["engine"]["idle"])
		_rpm = lerpf(_rpm, lerpf(0.36, 0.86, clampf((v.engine_rpm - idle) / (top - idle), 0.0, 1.05)), minf(1.0, dt * 8.0))
		x = smoothstep(0.45, 0.80, _rpm)
		gas = clampf(v.engine_load, 0.0, 1.0)
	var hunt := (1.0 - 0.7 * x) * (0.007 * sin(tm * 2.3) + 0.005 * sin(tm * 5.9)) + 0.002 * sin(tm * 3.7)
	_motor.mix(_rpm, gas, dt)
	snd.engine.pitch_scale = maxf(0.1, _rpm * deep * (1.0 + hunt))
	_vol("engine", 0.50 + 0.10 * x + 0.32 * gas, dt)
	_spool = lerpf(_spool, x * (0.25 + 0.75 * gas), minf(1.0, dt * (1.6 if gas > _spool else 0.8)))
	snd.turbo.pitch_scale = 0.55 + 0.55 * _spool
	_vol("turbo", 0.09 * _spool * _spool, dt)
	snd.hydraulic.pitch_scale = maxf(0.2, lerpf(0.75, 1.0, x) * deep * (0.94 + 0.10 * _flow - 0.07 * load))
	_vol("hydraulic", (x * 0.05 if v.wheels.is_empty() else 0.0) + 0.20 * _flow + 0.12 * load, dt)
	snd.swing.pitch_scale = clampf(0.35 + sw * 0.75, 0.35, 1.5) * deep
	_vol("swing", clampf(sw * 0.35, 0.0, 0.20), dt)
	_flow_top = maxf(_flow_top - dt * 0.8, _flow)
	if _flow_top > 0.30 and _flow < 0.05:
		_shot("valve", 0.16 + 0.12 * _flow_top, deep)
		_flow_top = 0.0
	# Erde: Schaben, einzelne Steine, Schütten (nahe Mulden, die sich füllen, klingen nach Blech)
	var cut := float(v.get("cutting")) if v.get("cutting") != null else 0.0
	snd.scrape.pitch_scale = (0.85 + 0.25 * cut) * deep
	_vol("scrape", cut * 0.85, dt)
	if cut > 0.2 and randf() < dt * (1.0 + 8.0 * cut):
		_shot("stone", randf_range(0.06, 0.24) * (0.4 + cut), deep)
	var pour := (v as GGExcavator).pour if v is GGExcavator else 0.0
	var in_bed := 0.0
	for o in vehicles:
		var near := clampf(1.3 - o.global_position.distance_to(cam.global_position) / 45.0, 0.0, 1.0)
		if near <= 0.0:
			continue
		if o is GGTruck:
			in_bed = maxf(in_bed, clampf((o as GGTruck).filling * 0.8, 0.0, 1.0) * near)
			pour = maxf(pour, clampf((o as GGTruck).pour * 0.6, 0.0, 1.0) * near)
		elif o is GGLoader:
			pour = maxf(pour, clampf((o as GGLoader).pour * 0.8, 0.0, 1.0) * near)
	_vol("pour", pour * 0.75 * (1.0 - 0.45 * in_bed), dt)
	_vol("pour_bed", in_bed * 0.75, dt)
	# Ketten: jedes Glied, das über das Rad läuft, klackt einzeln
	if not v.pads.is_empty() or v is GGExcavator:
		for i in 2:
			_link[i] += (vl if i == 0 else vr) * dt * deep / 0.178
			if _link[i] >= 1.0:
				_link[i] = fmod(_link[i], 1.0)
				_shot("link", 0.10 + 0.07 * minf(drive, 2.0), deep * randf_range(0.97, 1.03))
	snd.tracks.pitch_scale = (0.85 + 0.15 * minf(drive, 2.0)) * deep
	_vol("tracks", clampf(drive * 0.42, 0.0, 0.55), dt)
	snd.squeak.pitch_scale = clampf(0.7 + drive * 0.25, 0.7, 1.2) * deep
	_vol("squeak", clampf(absf(v.belt[0] - v.belt[1]) * 0.14 + drive * 0.03, 0.0, 0.22), dt)
	# Anschläge: Blech, wenn eine andere Maschine in Reichweite steht, sonst dumpf auf Erde
	_hit_t -= dt
	var hit := float(v.get("impact_hit")) if v.get("impact_hit") != null else 0.0
	if hit > 0.25 and _hit_t <= 0.0:
		_hit_t = 0.35
		var metal := vehicles.any(func(o: GGVehicle) -> bool: return o != v and o.global_position.distance_to(v.global_position) < 11.0)
		_shot("clang" if metal else "thud", clampf(hit, 0.1, 0.8) * (0.8 if metal else 1.0), deep * randf_range(0.92, 1.08))
	if not v.wheels.is_empty() and v.speed_long < -0.25:
		_beep_t -= dt
		if _beep_t <= 0.0:
			_beep_t = 0.85
			StonehubSound.play("gg_piep", -14.0)
	else:
		_beep_t = 0.0
	_wiper_t -= dt
	if v is GGExcavator and (v as GGExcavator).view != null and (v as GGExcavator).view.wiping:
		if _wiper_t <= 0.0:
			_wiper_t = GGExcavatorArt.WIPE_T
			_shot("wiper", 0.30 if inside else 0.12)
	# Umgebung
	var k := 0.55 if inside else 1.0
	_vol("wind", 0.40 * k, dt)
	_vol("birds", 0.30 * k, dt)
	plant_snd.volume_db = lerpf(plant_snd.volume_db, -4.0 if plant.running else -80.0, minf(1.0, dt * 2.0))
	for b: Array in [[BUS_M, 1300.0, 15000.0], [BUS_U, 1800.0, 18000.0]]:
		var f: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index(b[0]), 0)
		f.cutoff_hz = lerpf(f.cutoff_hz, b[1] if inside else b[2], minf(1.0, dt * 10.0))


func event(what: String) -> void:
	match what:
		"hupe":
			StonehubSound.play("gg_hupe", -3.0)
		"kasse":
			StonehubSound.play("gg_kasse", -2.0)
		"kauf":
			StonehubSound.play("gg_kauf", -3.0)
		"alarm":
			StonehubSound.play("gg_alarm", -5.0)
		"fels":
			StonehubSound.play("gg_fels", -8.0)
		"gold":
			StonehubSound.play("gg_gold", -3.0)
