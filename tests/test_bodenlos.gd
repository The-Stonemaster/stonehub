extends SceneTree
## Tests für Bodenlos (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_bodenlos.gd
## 1. Jedes Level ist schaffbar: ein einfacher Bot läuft nach rechts, springt über Lücken und Hindernisse.
## 2. Punkte: Kombo × Grundpunkte, gleiche Quelle zählt nicht doppelt, Abgrund löscht Kombo.
## 3. Ablauf: Levelauswahl → Ziel → Feier → Haus → Endmenü → Nochmal / Hauptmenü.

const DT := 1.0 / 90.0

var failures := 0
var checks := 0
var takeoff_y := 0.0  ## Bot: Höhe beim letzten Absprung


func _initialize() -> void:
	await process_frame
	for i in BodenlosLevels.count():
		await _test_level_bot(i)
	await _test_scoring()
	await _test_flow()
	_test_sounds()
	print("")
	print("%d Prüfungen, %d Fehler" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(ok: bool, msg: String) -> void:
	checks += 1
	if ok:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FEHL ", msg)


# --- 1. Bot -------------------------------------------------------------------

func _make(level_i: int) -> Array:
	var w := BodenlosWorld.new()
	root.add_child(w)
	w.setup(BodenlosLevels.get_level(level_i))
	var p := BodenlosPlayer.new()
	p.world = w
	w.add_child(p)
	var s: Vector2i = w.level["start"]
	p.place(Vector2(s.x * 16 + 8, (s.y + 1) * 16))
	return [w, p]


func _test_level_bot(i: int) -> void:
	print("Level %d (%s)" % [i + 1, BodenlosLevels.NAMES[i]])
	var lv := BodenlosLevels.get_level(i)
	check(lv["flag_x"] > 0 and lv["flag_x"] + 8 < lv["width"], "Fahne und Haus liegen im Level")
	for row: String in lv["rows"]:
		if row.length() != lv["width"]:
			check(false, "Zeilenlänge")
	var made := _make(i)
	var w: BodenlosWorld = made[0]
	var p: BodenlosPlayer = made[1]
	var falls := [0]
	var safe := [p.position]
	p.fell.connect(func():
		falls[0] += 1
		p.place(safe[0]))
	var hold := 0
	var steps := 0
	var max_x := 0.0
	var stuck := 0
	while steps < 90 * 240 and p.position.x < w.goal_x():
		hold = _bot(p, w, hold)
		p.step(DT)
		w.advance(DT)
		if p.on_ground:
			safe[0] = p.position
		steps += 1
		if p.position.x > max_x + 1.0:
			max_x = p.position.x
			stuck = 0
		else:
			stuck += 1
			if stuck > 90 * 8:
				break
	var t := steps * DT
	check(p.position.x >= w.goal_x(), "Bot erreicht das Ziel (%.1f s, %d× gefallen, bei x=%d/%d)" % [t, falls[0], int(p.position.x / 16), w.flag_x])
	check(t < lv["par"], "Bot schneller als Zielzeit %.0f s" % lv["par"])
	w.queue_free()
	await process_frame


## Sehr einfacher Bot: immer nach rechts; springt vor Lücken und Wänden, läuft über Federn; Doppelsprung/Dash im Notfall.
func _bot(p: BodenlosPlayer, w: BodenlosWorld, hold: int) -> int:
	p.input_x = 1.0
	p.input_jump_pressed = false
	p.input_dash_pressed = false
	p.input_jump_held = hold > 0
	hold = maxi(hold - 1, 0)
	var feet := p.position
	var row := floori((feet.y - 1.0) / 16.0)
	if p.on_ground:
		var pit := not _ground_below(w, feet.x + 14.0, row)
		var wall := w.rect_hits_solid(Rect2(feet.x + 5.0, feet.y - 30.0, 8.0, 28.0))
		if pit or wall:
			p.input_jump_pressed = true
			p.input_jump_held = true
			hold = 30
	if p.on_ground:
		takeoff_y = feet.y
	elif p.vel.y > -40.0:
		var pit := p.vel.y > 30.0 and feet.y > takeoff_y - 6.0 and not _ground_below(w, feet.x + 4.0, row) \
				and not _ground_below(w, feet.x + 22.0, row)
		var wall := w.rect_hits_solid(Rect2(feet.x + 5.0, feet.y - 14.0, 12.0, 14.0))
		if pit or wall:
			if p.can_double:
				p.input_jump_pressed = true
				p.input_jump_held = true
				hold = 30
			elif p.can_dash and pit:
				p.input_dash_pressed = true
	return hold


func _ground_below(w: BodenlosWorld, x: float, row: int) -> bool:
	var cx := floori(x / 16.0)
	for y in range(row + 1, w.h):
		if w.is_solid(cx, y) or w.tile_char(cx, y) == "^":
			return true
	return false


# --- 2. Punkte ------------------------------------------------------------------

func _test_scoring() -> void:
	print("Punkte")
	var scene: Node = load("res://games/bodenlos/bodenlos.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene._start_level(0)
	scene._on_action("double", "")
	scene._on_action("wall", "w1_46")
	scene._on_action("wall", "w1_46")  # gleiche Wand → zählt nicht
	scene._on_action("dash", "")
	check(scene.combo_count == 3, "Kombo zählt 3 Aktionen (gleiche Wand nur einmal)")
	scene._bank()
	check(scene.score == (100 + 150 + 100) * 3, "Landung schreibt Punkte × Kombo gut (%d)" % scene.score)
	check(scene.combo_count == 0 and scene.best_combo == 3, "Kombo danach zurückgesetzt, beste Kombo gemerkt")
	scene._on_action("wall", "w1_46")
	check(scene.combo_count == 1, "nach der Landung zählt dieselbe Wand wieder")
	scene._on_fell()
	check(scene.combo_count == 0 and scene.score == 1050, "Abgrund: offene Kombo verloren, Punkte bleiben")
	var r_right := BodenlosPlayer.sprite_rect(Vector2.ZERO, 1)
	var r_left := BodenlosPlayer.sprite_rect(Vector2.ZERO, -1)
	check(r_left.position == r_right.position and r_left.size.x == -r_right.size.x and r_right.position.x == -8.0,
		"Figur gespiegelt an gleicher Stelle (nicht in der Wand)")
	check(scene._fmt(1234567) == "1.234.567" and scene._fmt(12) == "12", "Zahlenformat mit Tausenderpunkt")
	check(scene._fmt_time(83.45) == "1:23.5" or scene._fmt_time(83.45) == "1:23.4", "Zeitformat m:ss.s")
	scene.queue_free()
	await process_frame


# --- 3. Ablauf ---------------------------------------------------------------------

func _test_flow() -> void:
	print("Ablauf")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://bodenlos.cfg"))
	var scene: Node = load("res://games/bodenlos/bodenlos.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.state == scene.State.SELECT and scene.menu_select.visible, "Start in der Levelauswahl")
	check(not OS.low_processor_usage_mode, "Stromsparmodus im Spiel aus (jedes Bild wird gezeichnet)")
	scene._on_select_chosen(1)
	check(scene.state == scene.State.PLAY and scene.level_index == 1, "Level 2 gestartet")
	scene.time = 20.0
	scene.score = 5000
	scene.player.place(Vector2(scene.world.goal_x() + 1.0, scene.player.position.y))
	await physics_frame
	await physics_frame
	check(scene.state == scene.State.GOAL and scene.goal_layer.visible, "Ziel erreicht → Feier")
	var par: float = scene.level["par"]
	check(scene.time_bonus == int((par - scene.time) * 100), "Zeitbonus = 100 je Sekunde unter Zielzeit")
	check(scene.new_record and scene.records[1] == scene.total, "Erster Lauf ist neuer Rekord")
	var cfg := ConfigFile.new()
	check(cfg.load("user://bodenlos.cfg") == OK and cfg.get_value("rekorde", "level_2", 0) == scene.total, "Rekord gespeichert")
	scene.goal_time = 5.0
	scene._start_walk()
	var frames := 0
	while scene.state == scene.State.WALK and frames < 90 * 10:
		await physics_frame
		frames += 1
	check(scene.state == scene.State.END and scene.menu_end.visible, "Figur geht ins Haus → Endmenü (%.1f s)" % (frames / 90.0))
	check(not scene.player.visible_player, "Figur ist im Haus verschwunden")
	scene._on_end_chosen(0)
	check(scene.state == scene.State.PLAY and scene.score == 0 and scene.level_index == 1, "Nochmal spielen startet dasselbe Level neu")
	check(scene.world.coins.size() == scene.world.coin_total, "Münzen wieder vollständig")
	scene._pause()
	check(scene.state == scene.State.PAUSE and scene.menu_pause.visible, "Pause geöffnet")
	scene._resume()
	check(scene.state == scene.State.PLAY, "Pause beendet")
	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://bodenlos.cfg"))


# --- 4. Klänge --------------------------------------------------------------------------

## Alle im Code verwendeten Klänge müssen als Datei existieren.
func _test_sounds() -> void:
	print("Klänge")
	var re := RegEx.create_from_string("StonehubSound\\.(?:play|music)\\(\"([a-z_]+)\"|sound\\.emit\\(\"([a-z_]+)\"|const MUSIC := \"([a-z_]+)\"")
	var names := {}
	for path in ["res://scripts/main.gd", "res://games/bodenlos/bodenlos.gd", "res://games/bodenlos/player.gd", "res://games/bodenlos/menu.gd"]:
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			for g in [1, 2, 3]:
				if m.get_string(g) != "":
					names[m.get_string(g)] = true
	var missing := []
	for n: String in names:
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(names.size() >= 20, "%d Klänge im Code gefunden" % names.size())
	check(missing.is_empty(), "alle Klangdateien vorhanden %s" % ("" if missing.is_empty() else str(missing)))
	var music := load("res://audio/music_bodenlos.wav") as AudioStreamWAV
	check(music != null and music.get_length() > 20.0, "Musik Bodenlos geladen (%.1f s)" % (music.get_length() if music else 0.0))
	var snd := root.get_node_or_null("Sound")
	check(snd != null, "Autoload Sound vorhanden")
	if snd:
		StonehubSound.play("bl_jump")
		StonehubSound.music("music_bodenlos", 0.0)
		check(snd._music.playing and snd._music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Musik läuft in Schleife")
		StonehubSound.stop_music(0.0)
		check(not snd._music.playing, "Musik gestoppt")
