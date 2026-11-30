class_name CSAudio
extends Node3D
## Raumklang für CS:NO: Schüsse, Schritte, Granaten und die Bombe kommen aus ihrer Richtung und
## werden mit der Entfernung leiser und dumpfer. Eigene Klänge (eigene Waffe, Treffer, Meldungen)
## laufen ohne Raumklang über StonehubSound. Alles auf dem Bus „Effekte“.

const POOL := 20

var match_ref: CSMatch
var viewer: CSAgent                ## eigene Figur
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0
var _cache := {}
var enabled := true


func setup(m: CSMatch) -> void:
	match_ref = m
	name = "Raumklang"
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Effekte"
		p.unit_size = 7.0
		p.max_distance = 95.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = 5000.0
		p.attenuation_filter_db = -16.0
		p.panning_strength = 1.0
		add_child(p)
		_players.append(p)
	m.event.connect(_on_event)


func _stream(nm: String) -> AudioStream:
	if not _cache.has(nm):
		var path := "res://audio/%s.wav" % nm
		_cache[nm] = load(path) if ResourceLoader.exists(path) else null
	return _cache[nm]


func play_at(nm: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	if not enabled:
		return
	var st := _stream(nm)
	if st == null:
		return
	var p: AudioStreamPlayer3D = null
	for i in POOL:
		var c := _players[(_next + i) % POOL]
		if not c.playing:
			p = c
			break
	if p == null:
		p = _players[_next]
	_next = (_next + 1) % POOL
	p.stream = st
	p.global_position = pos
	p.volume_db = -2.0 + db
	p.pitch_scale = pitch
	p.play()


func play2d(nm: String, db := 0.0, pitch := 1.0) -> void:
	if enabled:
		StonehubSound.play(nm, db, pitch)


func _on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"shot":
			var a: CSAgent = d["agent"]
			var snd: String = d["sound"]
			var pitch := float(d["pitch"]) * randf_range(0.97, 1.03)
			if a == viewer:
				play2d(snd, -1.0, pitch)
			else:
				play_at(snd, a.eye_pos(), 2.0, pitch)
		"agent_sound":
			var a: CSAgent = d["agent"]
			var nm := ""
			var db := 0.0
			match str(d["kind"]):
				"step":
					nm = "cs_step"
					db = -6.0 if a == viewer else -2.0
				"land":
					nm = "cs_land"
					db = -4.0
				"reload":
					nm = "cs_reload"
				"draw":
					nm = "cs_draw"
					db = -4.0
				"dry":
					nm = "cs_dry"
				"shell":
					nm = "cs_shell"
					db = -3.0
				"knife":
					nm = "cs_knife"
				"knife_hit":
					nm = "cs_knife_hit"
				"pin":
					nm = "cs_pin"
				"plant_start":
					nm = "cs_plant"
				"defuse_start":
					nm = "cs_defuse"
			if nm == "":
				return
			var pitch := randf_range(0.92, 1.08) if nm == "cs_step" else 1.0
			if a == viewer:
				play2d(nm, db, pitch)
			else:
				play_at(nm, a.global_position + Vector3(0, 0.5, 0), db, pitch)
		"damage":
			var victim: CSAgent = d["victim"]
			var attacker: CSAgent = d["attacker"]
			if victim == viewer:
				play2d("cs_hurt", -2.0, randf_range(0.95, 1.05))
			elif attacker == viewer:
				if d["hit"] == CSWeapons.Hit.HEAD:
					play2d("cs_headshot", -1.0 if d["armor"] else 0.0, 1.15 if d["armor"] else 1.0)
				else:
					play2d("cs_hit_armor" if d["armor"] else "cs_hit", -3.0)
			else:
				play_at("cs_hit", victim.global_position + Vector3(0, 1.2, 0), -4.0)
		"kill":
			var victim: CSAgent = d["victim"]
			if victim == viewer:
				play2d("cs_death", -2.0)
			else:
				play_at("cs_death", victim.global_position + Vector3(0, 1.0, 0), -3.0, randf_range(0.9, 1.1))
		"explosion":
			match str(d["kind"]):
				"he": play_at("cs_he_boom", d["pos"], 4.0)
				"blend": play_at("cs_flash_pop", d["pos"], 2.0)
				"rauch": play_at("cs_smoke_pop", d["pos"], 0.0)
				"bomb": play2d("cs_bomb_boom", 2.0)
		"flashed":
			if d["agent"] == viewer and float(d["seconds"]) > 1.0:
				play2d("cs_ear_ring", -6.0)
		"beep":
			play_at("cs_bomb_beep", d["pos"], 2.0)
		"planted":
			play2d("cs_bomb_planted", -1.0)
		"defused":
			play2d("cs_bomb_defused", -1.0)
		"throw":
			var a: CSAgent = d["agent"]
			if a == viewer:
				play2d("cs_throw", -2.0)
			else:
				play_at("cs_throw", a.eye_pos(), -2.0)
		"world_sound":
			play_at(d["sound"], d["pos"], d["db"], d["pitch"])
		"buy":
			if d["agent"] == viewer:
				play2d("cs_buy", -3.0)
		"pickup", "bomb_pickup":
			if d["agent"] == viewer:
				play2d("cs_pickup", -3.0)
