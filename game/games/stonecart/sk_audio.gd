class_name SKAudio
extends Node
## Ton im Rennen: Motor des eigenen Karts aus zwei Schleifen (tief/hoch, über das Tempo überblendet, Tonhöhe
## folgt dem Tempo), Driftquietschen, die Motoren der drei nächsten Gegner im Raum, Klänge zu den
## Rennereignissen (in der Nähe lauter) und die Musik (Strecke, Glitzerstern, Ziel). Effekte-Bus.

const BUS := "Effekte"
const NEAR := 3                  ## so viele Gegner-Motoren hörbar

const EVENT_SOUNDS := {
	"count": ["sk_count", 0.0], "go": ["sk_go", 0.0], "rocket": ["sk_boost", 0.0], "stall": ["sk_stall", -2.0],
	"box": ["sk_box", -3.0], "coin": ["sk_coin", -5.0], "k_hop": ["sk_hop", -9.0], "k_spark_1": ["sk_spark", -6.0],
	"k_spark_2": ["sk_spark_red", -5.0], "k_boost_mt": ["sk_boost", -3.0], "k_boost_pad": ["sk_boost", -3.0],
	"k_boost_ramp": ["sk_boost", -3.0], "k_boost_slip": ["sk_boost", -4.0], "k_boost_pilz": ["sk_boost", -2.0],
	"k_boost_goldpilz": ["sk_boost", -3.0], "k_land": ["sk_land", -6.0], "k_wall": ["sk_wall", -4.0],
	"k_fall": ["sk_fall", -2.0], "k_respawn_done": ["sk_respawn", -4.0], "k_spin": ["sk_hit", -2.0],
	"k_tumble": ["sk_hit", -1.0], "k_launch": ["sk_hit", 0.0], "k_flat": ["sk_squash", -2.0], "k_freeze": ["sk_freeze", -2.0],
	"use": ["sk_use", -4.0], "throw": ["sk_throw", -4.0], "hold": ["sk_hold", -7.0], "orbit": ["sk_hold", -6.0],
	"explode": ["sk_explode", 0.0], "pop": ["sk_pop", -3.0], "bounce": ["sk_bounce", -8.0], "lightning": ["sk_lightning", 0.0],
	"thunder": ["sk_lightning", -3.0], "ink": ["sk_ink", -2.0], "steal": ["sk_steal", -2.0], "hex": ["sk_steal", -3.0],
	"swap": ["sk_swap", -2.0], "quake_warn": ["sk_quake_warn", -3.0], "quake": ["sk_quake", 0.0], "horn": ["sk_horn", -2.0],
	"tail": ["sk_whip", -4.0], "bite": ["sk_bite", -4.0], "avalanche": ["sk_quake", -4.0], "storm": ["sk_storm", -2.0],
	"crystal_dive": ["sk_crystal", 0.0], "heart_catch": ["sk_heart", -3.0], "squash": ["sk_squash", -3.0],
	"crumble": ["sk_crash", -6.0], "debris_warn": ["sk_quake_warn", -8.0], "debris": ["sk_crash", -3.0],
	"smash": ["sk_hit", -2.0], "bump": ["sk_bump", -5.0], "cloud_pass": ["sk_zap", -4.0], "item_ready": ["sk_item", -5.0],
	"lap": ["sk_lap", -2.0], "final_lap": ["sk_final_lap", 0.0], "finish": ["sk_finish", 0.0],
}
## nur hörbar, wenn es das eigene Kart betrifft
const PLAYER_ONLY := ["item_ready", "lap", "final_lap", "finish", "k_hop", "k_spark_1", "k_spark_2",
	"k_land", "coin", "k_respawn_done", "stall", "rocket", "k_boost_pad", "k_boost_ramp", "k_boost_mt", "k_boost_slip"]

var race: SKRace
var cam: Camera3D
var low: AudioStreamPlayer
var high: AudioStreamPlayer
var drift: AudioStreamPlayer
var others: Array[AudioStreamPlayer3D] = []
var track_music := ""
var music_state := ""            ## "strecke", "stern", "ziel"
var _drift_v := 0.0
var _rev := 0.0
var _rng := RandomNumberGenerator.new()


func setup(r: SKRace, camera: Camera3D, music: String) -> void:
	name = "Ton"
	race = r
	cam = camera
	track_music = music
	low = _player("sk_engine_low")
	high = _player("sk_engine_high")
	drift = _player("sk_drift_loop")
	for i in NEAR:
		var p := AudioStreamPlayer3D.new()
		p.stream = loop_stream("sk_engine_high")
		p.bus = BUS
		p.unit_size = 9.0
		p.max_distance = 70.0
		p.volume_db = -12.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		others.append(p)


func _player(sound: String) -> AudioStreamPlayer:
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
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(round(st.get_length() * st.mix_rate))
	return st


func start() -> void:
	for p: Node in [low, high, drift]:
		var pl := p as AudioStreamPlayer
		if pl.stream != null and not pl.playing:
			pl.play()
	for p in others:
		if p.stream != null and not p.playing:
			p.play()


func stop() -> void:
	for p: Node in [low, high, drift]:
		(p as AudioStreamPlayer).stop()
	for p in others:
		p.stop()


func music_track() -> void:
	music_state = "strecke"
	StonehubSound.music(track_music, 0.6)


func update(dt: float) -> void:
	if race == null or race.player == null:
		return
	var k := race.player
	var vmax := maxf(k.vmax, 1.0)
	var sp := absf(k.speed) / vmax
	if race.phase == SKRace.Phase.COUNTDOWN:
		# im Stand: Gas lässt den Motor aufheulen
		_rev = lerpf(_rev, 0.75 if k.in_gas else 0.0, 1.0 - exp(-5.0 * dt))
		sp = _rev
	var thr := 1.0 if k.in_gas else 0.4
	var w_high := smoothstep(0.25, 0.8, sp)
	low.pitch_scale = clampf(0.7 + sp * 0.9, 0.5, 2.5)
	high.pitch_scale = clampf(0.75 + sp * 0.75 + (0.12 if k.boost_t > 0.0 else 0.0), 0.5, 2.5)
	if k.respawn_t > 0.0:
		low.volume_db = -80.0
		high.volume_db = -80.0
	else:
		low.volume_db = linear_to_db(maxf(0.0005, lerpf(1.0, 0.25, w_high) * (0.6 + 0.4 * thr))) - 9.0
		high.volume_db = linear_to_db(maxf(0.0005, w_high * (0.55 + 0.45 * thr))) - 10.0
	var drifting := k.drift_dir != 0 and k.on_ground
	_drift_v = lerpf(_drift_v, 1.0 if drifting else 0.0, 1.0 - exp(-14.0 * dt))
	drift.volume_db = linear_to_db(maxf(0.0005, _drift_v)) - 14.0
	drift.pitch_scale = 0.9 + 0.12 * k.sparks
	# Gegner in der Nähe
	var near: Array[SKKart] = []
	for o in race.karts:
		if o != k:
			near.append(o)
	near.sort_custom(func(a: SKKart, b: SKKart) -> bool:
		return a.pos.distance_squared_to(k.pos) < b.pos.distance_squared_to(k.pos))
	for i in others.size():
		var p := others[i]
		if i < near.size():
			var o := near[i]
			p.global_position = o.pos
			p.pitch_scale = clampf(0.75 + absf(o.speed) / maxf(o.vmax, 1.0) * 0.7, 0.5, 2.0) * (0.96 + 0.03 * i)
			p.volume_db = -13.0
		else:
			p.volume_db = -80.0
	# Musik: Glitzerstern
	if music_state == "strecke" and k.star_t > 0.0:
		music_state = "stern"
		StonehubSound.music("music_stonecart_stern", 0.1)
	elif music_state == "stern" and k.star_t <= 0.0:
		music_track()


func event(e: Dictionary) -> void:
	var tp := str(e["type"])
	if not EVENT_SOUNDS.has(tp):
		if tp.begins_with("active_"):
			tp = "use"
		else:
			return
	var k: SKKart = e.get("kart", null)
	var mine := k != null and k == race.player
	if PLAYER_ONLY.has(tp) and not mine:
		return
	var def: Array = EVENT_SOUNDS[tp]
	var db := float(def[1])
	var pitch := 1.0 + _rng.randf_range(-0.04, 0.04)
	if not mine and e.has("pos") and cam != null and not (tp in ["count", "go", "lightning", "quake", "crystal_dive"]):
		var d := (e["pos"] as Vector3).distance_to(race.player.pos)
		if d > 60.0:
			return
		db -= d * 0.28
	if tp == "finish" and not mine:
		return
	if tp == "count":
		pitch = 1.0
	StonehubSound.play(str(def[0]), db, pitch)
	# Stimmen
	if mine and tp in ["k_spin", "k_tumble", "k_launch", "k_flat"]:
		StonehubSound.play("sk_voice_hit", -4.0, float(SKDefs.char_def(k.char_id)["voice"]))
	if mine and tp == "finish" and k.place <= 3:
		StonehubSound.play("sk_voice_yes", -2.0, float(SKDefs.char_def(k.char_id)["voice"]))
