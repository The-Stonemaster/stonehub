class_name SSAudio
extends Node3D
## Klangkulisse: Motor bzw. Gebläse oder Schaufelrad je Boot (Tonhöhe nach Schub), Rauschen am Rumpf
## nach Tempo, Plätschern im Stand, Luftzug, die nächsten Wasserfälle als Raumklang (vom Vorhang aus,
## der der Kamera am nächsten ist) und eine ruhige Hallen-Atmosphäre. Alles über den Effekte-Bus.

const BUS := "Effekte"
const FALL_PLAYERS := 4

var boat: SSBoat
var engine: AudioStreamPlayer3D
var rush: AudioStreamPlayer3D
var lap: AudioStreamPlayer3D
var wind: AudioStreamPlayer
var ambient: AudioStreamPlayer
var falls: Array[AudioStreamPlayer3D] = []
var _engine_kind := ""
var _scan_t := 0.0
var _rush := 0.0
var _active := false


func setup() -> void:
	name = "Ton"
	engine = _player3d("")
	rush = _player3d("ss_rush_loop")
	lap = _player3d("ss_water_loop")
	wind = AudioStreamPlayer.new()
	wind.stream = loop_stream("ss_wind_loop")
	wind.bus = BUS
	wind.volume_db = -80.0
	add_child(wind)
	ambient = AudioStreamPlayer.new()
	ambient.stream = loop_stream("ss_ambient")
	ambient.bus = BUS
	ambient.volume_db = -15.0
	add_child(ambient)
	for i in FALL_PLAYERS:
		var p := _player3d("ss_waterfall_loop")
		p.unit_size = 9.0
		p.max_distance = 70.0
		p.top_level = true
		falls.append(p)


func _player3d(sound: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = loop_stream(sound) if sound != "" else null
	p.bus = BUS
	p.unit_size = 10.0
	p.max_db = 3.0
	p.volume_db = -80.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(p)
	return p


static func loop_stream(sound: String) -> AudioStreamWAV:
	var path := "res://audio/%s.wav" % sound
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStreamWAV
	if st == null:
		return null
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(round(st.get_length() * st.mix_rate))
	return st


func set_boat(b: SSBoat) -> void:
	boat = b
	var k := b.kind
	var snd := ""
	match k:
		"outboard":
			snd = "ss_outboard_loop"
		"sterndrive":
			snd = "ss_inboard_loop"
		"jet":
			snd = "ss_jet_loop"
		"hover":
			snd = "ss_fan_loop"
		"pedal":
			snd = "ss_pedal_loop"
	if snd != _engine_kind:
		_engine_kind = snd
		engine.stop()
		engine.stream = loop_stream(snd) if snd != "" else null
		if _active and engine.stream != null:
			engine.play()


func start() -> void:
	_active = true
	for p in [engine, rush, lap]:
		var pl: AudioStreamPlayer3D = p
		if pl.stream != null and not pl.playing:
			pl.play()
	for p in [wind, ambient]:
		var pl: AudioStreamPlayer = p
		if pl.stream != null and not pl.playing:
			pl.play()


func stop() -> void:
	_active = false
	for p in [engine, rush, lap]:
		(p as AudioStreamPlayer3D).stop()
	wind.stop()
	for p in falls:
		p.stop()


func update(delta: float, water: SSWater, cam_pos: Vector3) -> void:
	if boat == null or not is_instance_valid(boat):
		return
	global_position = boat.get_global_transform_interpolated().origin + Vector3(0, 0.6, 0)
	var spd := absf(boat.speed_fwd)
	var thr := absf(boat.throttle)
	if engine.stream != null:
		var pitch := 1.0
		var vol := -80.0
		match boat.kind:
			"outboard":
				pitch = 0.7 + 1.0 * thr + spd * 0.025
				vol = -9.0 + 8.0 * thr
			"sterndrive":
				pitch = 0.6 + 0.7 * thr + spd * 0.018
				vol = -8.0 + 7.0 * thr
			"jet":
				pitch = 0.65 + 0.95 * thr + spd * 0.01
				vol = -9.0 + 9.0 * thr
			"hover":
				pitch = 0.8 + 0.55 * thr
				vol = -6.0 + 4.0 * thr
			"pedal":
				pitch = 0.6 + absf(boat.cadence) * 0.7
				vol = linear_to_db(maxf(0.0005, absf(boat.cadence))) - 6.0
		engine.pitch_scale = clampf(pitch, 0.4, 3.0)
		engine.volume_db = vol
	_rush = lerpf(_rush, clampf((spd - 0.8) / 9.0, 0.0, 1.0) * boat.wet * 1.4, 1.0 - exp(-5.0 * delta))
	rush.volume_db = linear_to_db(maxf(0.0005, _rush)) - 2.0
	rush.pitch_scale = 0.8 + spd * 0.025
	var calm := clampf(1.0 - spd / 4.0, 0.15, 1.0) * clampf(boat.wet * 2.0, 0.0, 1.0)
	lap.volume_db = linear_to_db(maxf(0.0005, calm)) - 10.0
	var wv := 0.0
	if boat.kind == "sail":
		wv = clampf(boat.wind_local.length() / 9.0, 0.0, 1.0)
	else:
		wv = clampf((spd - 6.0) / 14.0, 0.0, 1.0)
	wind.volume_db = linear_to_db(maxf(0.0005, wv)) - 12.0
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.4
		_place_falls(water, cam_pos)


func _place_falls(water: SSWater, cam: Vector3) -> void:
	var list: Array[Vector4] = water.falls.duplicate()
	list.sort_custom(func(a: Vector4, b: Vector4) -> bool:
		return Vector2(a.x - cam.x, a.y - cam.z).length_squared() < Vector2(b.x - cam.x, b.y - cam.z).length_squared())
	for i in FALL_PLAYERS:
		var p := falls[i]
		if i < list.size() and Vector2(list[i].x - cam.x, list[i].y - cam.z).length() < 75.0 and _active:
			var f := list[i]
			var c := Vector2(f.x, f.y)
			var to := Vector2(cam.x, cam.z) - c
			var edge := c + (to.normalized() if to.length() > 0.1 else Vector2.RIGHT) * minf(f.z, to.length())
			p.global_position = Vector3(edge.x, 1.2, edge.y)
			p.volume_db = -4.0 + 4.0 * f.w
			if p.stream != null and not p.playing:
				p.play(randf() * 2.0)
		elif p.playing:
			p.stop()


## Einmal-Klänge aus den Ereignissen des Boots.
func play_events(test_mode: bool) -> void:
	if boat == null:
		return
	for e in boat.events:
		if test_mode:
			continue
		match e:
			"paddle":
				StonehubSound.play("ss_paddle", -6.0, randf_range(0.92, 1.08))
			"oar":
				StonehubSound.play("ss_oar", -5.0, randf_range(0.95, 1.05))
			"splash":
				StonehubSound.play("ss_splash", clampf(-12.0 + boat.slam * 3.0, -12.0, 0.0), randf_range(0.9, 1.1))
			"bump":
				StonehubSound.play("ss_bump", clampf(-14.0 + boat.bump * 3.0, -14.0, 0.0), randf_range(0.9, 1.1))
			"capsize":
				StonehubSound.play("ss_capsize", -2.0)
			"upright":
				StonehubSound.play("ss_upright", -3.0)
			"tack":
				StonehubSound.play("ss_tack", -5.0)
	boat.events.clear()
