class_name SLAudio
extends Node
## Ton beim Fahren: Motor aus zwei Schleifen (tief/hoch, nach Drehzahl überblendet, lauter unter Last), Turbo,
## Reifenquietschen nach Schlupf, Schotter, Wind, Schleifen an Wänden und die Klänge zu Ereignissen.

const BUS := "Effekte"
const REF_LOW := 2000.0      ## Drehzahl, mit der die Schleifen erzeugt sind (tools/make_audio.py)
const REF_HIGH := 5000.0
const LOOPS := {"wind": "sl_wind", "turbo": "sl_turbo", "reifen_a": "sl_reifen_a", "reifen_b": "sl_reifen_b", "schotter": "sl_schotter", "schleif": "sl_schleifen"}

var car: SLCar
var p := {}
var _v := {}
var _gas := 0.0
var _boost := 0.0
var _scrape := 0.0
var _hand := false
var _limit := 0.0
var _pop := 0.0
var _rng := RandomNumberGenerator.new()


func setup() -> void:
	name = "Ton"
	for k: String in LOOPS:
		p[k] = _player(LOOPS[k])
		_v[k] = 0.0
	p["tief"] = _player("")
	p["hoch"] = _player("")


func _player(sound: String) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.bus = BUS
	a.volume_db = -80.0
	if sound != "":
		a.stream = loop_stream(sound)
	add_child(a)
	return a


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


func attach(c: SLCar) -> void:
	car = c
	(p["tief"] as AudioStreamPlayer).stream = loop_stream("sl_motor_%s_tief" % c.d["ton"])
	(p["hoch"] as AudioStreamPlayer).stream = loop_stream("sl_motor_%s_hoch" % c.d["ton"])
	_boost = 0.0


func start() -> void:
	for k: String in p:
		var a: AudioStreamPlayer = p[k]
		a.volume_db = -80.0
		if a.stream != null and not a.playing:
			a.play()


func stop() -> void:
	for k: String in p:
		(p[k] as AudioStreamPlayer).stop()


func _loop(k: String, vol: float, pitch: float, dt: float, quick := 14.0) -> void:
	_v[k] = lerpf(_v.get(k, 0.0), vol, 1.0 - exp(-quick * dt))
	var a: AudioStreamPlayer = p[k]
	a.volume_db = linear_to_db(maxf(0.0003, float(_v[k])))
	a.pitch_scale = clampf(pitch, 0.3, 3.0)


## Rückgabe: true, wenn der Auspuff gerade knallt (für die Flammen).
func update(dt: float) -> bool:
	if car == null:
		return false
	var rpm := car.rpm
	var gas0 := _gas
	_gas = lerpf(_gas, car.gas, 1.0 - exp(-18.0 * dt))
	var w := smoothstep(2300.0, 4300.0, rpm)
	var run := 0.0 if car.stalled else 1.0
	var ld := 0.42 + 0.58 * _gas
	_loop("tief", run * (1.0 - w * 0.85) * ld * 0.42, rpm / REF_LOW, dt, 25.0)
	_loop("hoch", run * w * ld * 0.4, rpm / REF_HIGH, dt, 25.0)
	var turbo := float(car.d["turbo"]) > 0.0
	_loop("turbo", car.boost * 0.13 * _gas if turbo else 0.0, 0.6 + car.boost * 0.8, dt)
	_loop("wind", clampf(car.speed / 45.0, 0.0, 1.0) * 0.16, 0.8 + car.speed * 0.008, dt, 5.0)
	# Reifen: je lauter und tiefer, desto mehr Schlupf
	var paved := 0.0
	var loose := 0.0
	var front := 0.0
	for i in 4:
		if not car.grounded[i]:
			continue
		var s := clampf((car.slip[i] - 1.6) / 9.0, 0.0, 1.0)
		if car.surf[i] <= SLWorld.Surf.COBBLE:
			paved += s * 0.25 * (1.5 if i >= 2 else 0.5)
			if i < 2:
				front += s * 0.5
		else:
			loose += clampf(car.slip[i] / 8.0 + car.speed / 50.0, 0.0, 1.0) * 0.25
	paved = minf(paved, 1.0)
	_loop("reifen_a", sqrt(paved) * 0.24, 1.12 - paved * 0.24 + sin(rpm * 0.002) * 0.015, dt)
	_loop("reifen_b", front * 0.16, 1.05 - front * 0.12, dt)
	_loop("schotter", loose * 0.42, 0.75 + car.speed * 0.012, dt, 9.0)
	_scrape = maxf(0.0, _scrape - dt * 4.0)
	_loop("schleif", _scrape * 0.3, 0.8 + car.speed * 0.01, dt, 20.0)
	_limit = maxf(0.0, _limit - dt)
	_pop = maxf(0.0, _pop - dt)
	# Gas weg: Abblasen und Knallen
	var fired := false
	if gas0 > 0.55 and car.gas < 0.15 and _pop <= 0.0:
		if turbo and _boost > 0.45:
			StonehubSound.play("sl_abblasen", -6.0, _rng.randf_range(0.94, 1.06))
			_pop = 0.45
		if str(car.d["ton"]) in ["t4", "wk", "t6", "v8"] and rpm > float(car.d["red"]) * 0.6:
			StonehubSound.play("sl_knall", -5.0, _rng.randf_range(0.85, 1.15))
			_pop = 0.45
			fired = true
	_boost = car.boost
	var h := car.in_hand > 0.5
	if h and not _hand:
		StonehubSound.play("sl_handbremse", -6.0)
	_hand = h
	return fired


func event(e: Dictionary) -> void:
	match str(e["type"]):
		"gang":
			StonehubSound.play("sl_schalten", -5.0, 1.05 if e["up"] else 0.94)
		"begrenzer":
			if _limit <= 0.0:
				_limit = 0.11
				StonehubSound.play("sl_begrenzer", -10.0, _rng.randf_range(0.96, 1.04))
		"abgewuergt":
			StonehubSound.play("sl_abwuergen", -3.0)
		"anlasser":
			StonehubSound.play("sl_anlasser", -4.0)
		"aufprall":
			var dv: float = e["dv"]
			if dv < 0.6:
				return
			var vol := clampf(-12.0 + dv * 1.6, -12.0, 1.0)
			StonehubSound.play("sl_aufprall_schwer" if dv > 4.0 else "sl_aufprall_leicht", vol, _rng.randf_range(0.92, 1.08))
			if str(e["art"]) in ["planke", "zaun", "container"]:
				StonehubSound.play("sl_planke", vol - 3.0, _rng.randf_range(0.9, 1.1))
		"schleifen":
			_scrape = clampf(car.speed / 12.0, 0.2, 1.0)
