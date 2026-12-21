class_name GGAudio
extends Node
## Ton von Goldgestein: Diesel des gesteuerten Fahrzeugs (Schleife, Tonhöhe folgt der Drehzahl, Lautstärke der
## Last), Hydraulik (Pfeifen unter Druck), Ketten (Klappern nach Kettentempo), Schaben beim Graben, Rückfahrwarner,
## die Waschanlage im Raum (Sieb, Wasser), Schüttgut, das irgendwo landet (in der Nähe der Kamera lauter), und
## Ereignisse (Hupe, Kasse, Kauf, Alarm). Effekte-Bus; Musik über StonehubSound.

const BUS := "Effekte"

var cam: Camera3D
var engine: AudioStreamPlayer
var hyd: AudioStreamPlayer
var tracks: AudioStreamPlayer
var scrape: AudioStreamPlayer
var plant_snd: AudioStreamPlayer3D
var _beep_t := 0.0
var _dump_t := 0.0
var _scrape_v := 0.0


func setup(camera: Camera3D, plant_pos: Vector3) -> void:
	name = "Ton"
	cam = camera
	engine = _loop("gg_diesel")
	hyd = _loop("gg_hydraulik")
	tracks = _loop("gg_kette")
	scrape = _loop("gg_schaben")
	plant_snd = AudioStreamPlayer3D.new()
	plant_snd.stream = loop_stream("gg_anlage")
	plant_snd.bus = BUS
	plant_snd.unit_size = 14.0
	plant_snd.max_distance = 140.0
	plant_snd.volume_db = -80.0
	plant_snd.position = plant_pos + Vector3(0, 3, 0)
	plant_snd.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(plant_snd)


func _loop(sound: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = loop_stream(sound)
	p.bus = BUS
	p.volume_db = -80.0
	add_child(p)
	return p


static func loop_stream(sound: String) -> AudioStreamWAV:
	var path := "res://audio/%s.wav" % sound
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStreamWAV
	if st == null:
		return null
	st = st.duplicate() as AudioStreamWAV
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = st.data.size() / (2 * (2 if st.stereo else 1))
	return st


func _ensure(p: Node) -> void:
	if p is AudioStreamPlayer and not (p as AudioStreamPlayer).playing and (p as AudioStreamPlayer).stream != null:
		(p as AudioStreamPlayer).play()
	elif p is AudioStreamPlayer3D and not (p as AudioStreamPlayer3D).playing and (p as AudioStreamPlayer3D).stream != null:
		(p as AudioStreamPlayer3D).play()


static func _db(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))


## Je Bild: v = gesteuertes Fahrzeug (oder null), plant = Anlage, flow = Schüttgut
func update(dt: float, v: GGVehicle, plant: GGPlant, flow: GGFlow, active: bool) -> void:
	for p: Node in [engine, hyd, tracks, scrape, plant_snd]:
		_ensure(p)
	if not active or v == null:
		for p: AudioStreamPlayer in [engine, hyd, tracks, scrape]:
			p.volume_db = lerpf(p.volume_db, -80.0, minf(1.0, dt * 6.0))
		plant_snd.volume_db = -80.0
		return
	# Diesel: Drehzahl (Leerlauf 800 … 2400) → Tonhöhe, Last → Lautstärke
	var big := str(v.def.get("size", 1)) == "2" or int(v.def.get("size", 1)) >= 2
	var rpm := clampf((v.engine_rpm - 750.0) / 1700.0, 0.0, 1.2)
	engine.pitch_scale = (0.62 if big else 0.8) + rpm * 0.75
	engine.volume_db = lerpf(engine.volume_db, -14.0 + v.engine_load * 8.0, minf(1.0, dt * 5.0))
	# Hydraulik
	var hv := 0.0
	if v is GGExcavator or v is GGLoader or v is GGDozer:
		hv = clampf(v.pressure, 0.0, 1.0)
	hyd.pitch_scale = 0.85 + hv * 0.4
	hyd.volume_db = lerpf(hyd.volume_db, _db(hv * 0.32) if hv > 0.05 else -80.0, minf(1.0, dt * 6.0))
	# Ketten
	var tv := 0.0
	if not v.pads.is_empty():
		tv = clampf((absf(v.belt[0]) + absf(v.belt[1])) * 0.5 / 1.4, 0.0, 1.2)
	tracks.pitch_scale = 0.8 + tv * 0.45
	tracks.volume_db = lerpf(tracks.volume_db, _db(tv * 0.45) if tv > 0.03 else -80.0, minf(1.0, dt * 8.0))
	# Graben
	var cut := 0.0
	if v.get("cutting") != null:
		cut = float(v.get("cutting"))
	_scrape_v = lerpf(_scrape_v, clampf(cut / maxf(dt, 0.001) * 0.6, 0.0, 1.0), minf(1.0, dt * 10.0))
	scrape.volume_db = _db(_scrape_v * 0.5) if _scrape_v > 0.02 else -80.0
	# Rückfahrwarner (Räder)
	if not v.wheels.is_empty() and v.speed_long < -0.25:
		_beep_t -= dt
		if _beep_t <= 0.0:
			_beep_t = 0.85
			StonehubSound.play("gg_piep", -14.0)
	else:
		_beep_t = 0.0
	# Anlage im Raum
	plant_snd.volume_db = lerpf(plant_snd.volume_db, -4.0 if plant.running else -80.0, minf(1.0, dt * 2.0))
	# Schüttgut landet
	_dump_t -= dt
	if flow != null and flow.landed_vol > 0.02 and _dump_t <= 0.0 and cam != null:
		_dump_t = 0.35
		StonehubSound.play("gg_schuett", clampf(-14.0 + flow.landed_vol * 20.0, -14.0, -2.0), randf_range(0.9, 1.1))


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
		"stoss":
			StonehubSound.play("gg_stoss", -4.0)
		"fels":
			StonehubSound.play("gg_fels", -8.0)
		"gold":
			StonehubSound.play("gg_gold", -3.0)


func stop() -> void:
	for p: AudioStreamPlayer in [engine, hyd, tracks, scrape]:
		p.stop()
	plant_snd.stop()
