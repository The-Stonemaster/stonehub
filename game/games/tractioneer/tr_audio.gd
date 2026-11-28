class_name TRAudio
extends Node3D
## Fahrgeräusche: Diesel aus zwei Schleifen (Leerlauf / hohe Drehzahl, über die Drehzahl überblendet
## und in der Tonhöhe angepasst, unter Last lauter), Schmatzen im Schlamm, Plätschern im Wasser und
## eine ruhige Naturkulisse (Wind, Vögel). Alles läuft über den Effekte-Bus.

const BUS := "Effekte"

var truck: TRVehicle
var low: AudioStreamPlayer3D
var high: AudioStreamPlayer3D
var mud: AudioStreamPlayer3D
var water: AudioStreamPlayer3D
var ambient: AudioStreamPlayer
var _load := 0.0
var _mud := 0.0
var _water := 0.0


func setup() -> void:
	name = "Ton"
	low = _player3d("tr_engine_low")
	high = _player3d("tr_engine_high")
	mud = _player3d("tr_mud_loop")
	water = _player3d("tr_water_loop")
	ambient = AudioStreamPlayer.new()
	ambient.stream = loop_stream("tr_ambient")
	ambient.bus = BUS
	ambient.volume_db = -14.0
	add_child(ambient)


func start() -> void:
	for p in [low, high, mud, water]:
		var pl: AudioStreamPlayer3D = p
		if pl.stream != null and not pl.playing:
			pl.play()
	if ambient.stream != null and not ambient.playing:
		ambient.play()


func _player3d(sound: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = loop_stream(sound)
	p.bus = BUS
	p.unit_size = 14.0
	p.max_db = 4.0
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


func update(delta: float) -> void:
	if truck == null or not is_instance_valid(truck):
		return
	global_position = truck.get_global_transform_interpolated().origin + Vector3(0, 1.0, 0)
	var eng: Dictionary = truck.def["engine"]
	var pitch := float(eng["sound_pitch"])
	var rpm := truck.drive.rpm()
	_load = lerpf(_load, truck.throttle_eff * (0.4 + 0.6 * truck.drive.clutch), 1.0 - exp(-6.0 * delta))
	var w_high := smoothstep(850.0, 1750.0, rpm)
	low.pitch_scale = clampf(rpm / 700.0 * pitch, 0.5, 3.0)
	high.pitch_scale = clampf(rpm / 1500.0 * pitch, 0.5, 2.6)
	low.volume_db = linear_to_db(maxf(0.0005, lerpf(1.0, 0.22, w_high) * (0.75 + 0.35 * _load))) - 6.0
	high.volume_db = linear_to_db(maxf(0.0005, w_high * (0.5 + 0.55 * _load))) - 5.0
	_mud = lerpf(_mud, clampf((truck.mud_slip - 0.8) / 4.0, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
	mud.volume_db = linear_to_db(maxf(0.0005, _mud)) - 4.0
	mud.pitch_scale = 0.85 + _mud * 0.35
	_water = lerpf(_water, clampf((truck.water_splash - 0.8) / 5.0, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
	water.volume_db = linear_to_db(maxf(0.0005, _water)) - 3.0
