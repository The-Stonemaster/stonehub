class_name StonehubSound
extends Node
## Ton für Stonehub. Läuft als Autoload „Sound“ und bleibt über Szenenwechsel bestehen
## (so wird z. B. der Bestätigungsklang beim Start eines Spiels nicht abgeschnitten).
##
## Benutzung von überall:  StonehubSound.play("hub_move")   StonehubSound.music("music_bodenlos")
## Klänge liegen als WAV in res://audio/ (erzeugt von tools/make_audio.py).
## Ohne Autoload (z. B. in Tests) tun die Aufrufe einfach nichts.

const POOL_SIZE := 8
const SFX_DB := -2.0
const MUSIC_DB := -9.0
const MUSIC_DIM_DB := -8.0  ## zusätzlich leiser, z. B. in der Pause

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_name := ""
var _music_tween: Tween
var _cache := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)


# --- Statische Kurzformen ------------------------------------------------------------

static func _inst() -> StonehubSound:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("Sound") as StonehubSound


static func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _inst()
	if s:
		s._play(sound, volume_db, pitch)


static func music(track: String, fade_in: float = 0.4) -> void:
	var s := _inst()
	if s:
		s._play_music(track, fade_in)


static func stop_music(fade_out: float = 0.3) -> void:
	var s := _inst()
	if s:
		s._stop_music(fade_out)


static func dim_music(dim: bool) -> void:
	var s := _inst()
	if s and s._music.playing:
		s._fade_music(MUSIC_DB + (MUSIC_DIM_DB if dim else 0.0), 0.2)


# --- Umsetzung ------------------------------------------------------------------------

func _stream(sound: String) -> AudioStream:
	if not _cache.has(sound):
		var path := "res://audio/%s.wav" % sound
		_cache[sound] = load(path) if ResourceLoader.exists(path) else null
		if _cache[sound] == null:
			push_warning("Klang fehlt: " + path)
	return _cache[sound]


func _play(sound: String, volume_db: float, pitch: float) -> void:
	var st := _stream(sound)
	if st == null:
		return
	# freien Player nehmen, sonst den ältesten überschreiben
	var p: AudioStreamPlayer = null
	for i in POOL_SIZE:
		var c := _pool[(_next + i) % POOL_SIZE]
		if not c.playing:
			p = c
			break
	if p == null:
		p = _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = st
	p.volume_db = SFX_DB + volume_db
	p.pitch_scale = pitch
	p.play()


func _play_music(track: String, fade_in: float) -> void:
	if track == _music_name and _music.playing:
		_fade_music(MUSIC_DB, 0.2)
		return
	var st := _stream(track) as AudioStreamWAV
	if st == null:
		return
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(round(st.get_length() * st.mix_rate))
	_music_name = track
	_music.stream = st
	_music.volume_db = -40.0 if fade_in > 0.0 else MUSIC_DB
	_music.play()
	if fade_in > 0.0:
		_fade_music(MUSIC_DB, fade_in)


func _stop_music(fade_out: float) -> void:
	_music_name = ""
	if not _music.playing:
		return
	if fade_out <= 0.0:
		_music.stop()
		return
	_fade_music(-40.0, fade_out)
	_music_tween.tween_callback(_music.stop)


func _fade_music(db: float, time: float) -> void:
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", db, time)
