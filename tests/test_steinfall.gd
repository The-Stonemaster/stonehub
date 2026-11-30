extends SceneTree
## Tests für Steinfall (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_steinfall.gd
## 1. Steine: Formen, Drehung um die Boxmitte, Wandsprung-Tabellen (SRS)
## 2. Regeln: 7er-Beutel, Erscheinen, Verschieben, Drehen mit Wandsprüngen, T-Spins (TSD, TST, Mini),
##    Fallgeschwindigkeit, Ablegezeit mit 15 Zügen, Halten, Punkte (Reihen, Back-to-Back, Kombo,
##    Feld leer, Soft/Hard Drop), Level, Modi (Marathon, Endlos, Sprint, Ultra), Spielende
## 3. Eingabe: Verzögerung und Wiederholung (DAS/ARR)
## 4. Bot spielt Marathon, Sprint, Ultra und Endlos durch (Dauerlauf, Leistung)
## 5. Ablauf der Szene: Titelbild, Start, Pause, Spielende, Ergebnis, Rekorde
## 6. Klänge und Musik

const DT := 1.0 / 90.0

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	_test_pieces()
	_test_bag_and_spawn()
	_test_moves_and_kicks()
	_test_tspins()
	_test_gravity_and_lock()
	_test_hold()
	_test_scoring()
	_test_levels_and_modes()
	_test_game_end()
	_test_controls()
	_test_bot()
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


# --- Hilfen -----------------------------------------------------------------------------

## Neues Spiel, bereits im Zustand „Stein fällt“ (ohne Bereit/Los).
func _game(mode := "marathon", lv := 1, seed := 7) -> SFGame:
	var g := SFGame.new()
	g.start(mode, lv, seed)
	g.step(SFGame.READY_TIME + 0.001)
	return g


## Füllt Reihen nach Bauplan (unterste Reihe zuerst): "#" belegt, "." frei.
func _fill(g: SFGame, rows: Array) -> void:
	g.grid.fill(0)
	for y in rows.size():
		var row: String = rows[y]
		for x in SFGame.W:
			if row[x] == "#":
				g.grid[y * SFGame.W + x] = SFPieces.Z


## Setzt den fallenden Stein direkt (für konstruierte Lagen).
func _put(g: SFGame, t: int, r: int, x: int, y: int) -> void:
	g.cur = t
	g.rot = r
	g.px = x
	g.py = y
	g.phase = SFGame.Phase.FALLING
	g._last_rotate = false
	g._last_kick = -1
	g._lock_timer = 0.0
	g._resets_left = SFGame.MOVE_RESETS
	g._lowest = y
	g._landed = false
	g.hold_used = false


func _events_of(g: SFGame, type: String) -> Array:
	var out := []
	for e: Dictionary in g.events:
		if e["type"] == type:
			out.append(e)
	return out


# --- 1. Steine --------------------------------------------------------------------------

func _test_pieces() -> void:
	print("Steine")
	var ok_cells := true
	var ok_rot := true
	for t: int in SFPieces.TYPES:
		var n := SFPieces.box_size(t)
		for r in 4:
			var cells := SFPieces.cells(t, r)
			if cells.size() != 4:
				ok_cells = false
			# Zustand r+1 ist Zustand r um 90° im Uhrzeigersinn um die Boxmitte gedreht: (x, y) → (y, n−1−x)
			if t != SFPieces.O:
				var turned := {}
				for c in cells:
					turned[Vector2i(c.y, n - 1 - c.x)] = true
				for c in SFPieces.cells(t, (r + 1) % 4):
					if not turned.has(c):
						ok_rot = false
	check(ok_cells, "alle Steine haben in jedem Drehzustand 4 Felder")
	check(ok_rot, "Drehzustände sind echte 90°-Drehungen um die Boxmitte")
	check(SFPieces.kicks(SFPieces.T, 0, 1).size() == 5 and SFPieces.kicks(SFPieces.I, 3, 0).size() == 5,
		"je 5 Wandsprung-Versuche (SRS)")
	# Gegenrichtung hebt sich auf: Versuch k von a→b = −(Versuch k von b→a)
	var sym := true
	for tbl: Dictionary in [SFPieces.KICKS_JLSTZ, SFPieces.KICKS_I]:
		for key: String in tbl:
			var back: String = key[1] + key[0]
			for k in 5:
				if tbl[key][k] != -tbl[back][k]:
					sym = false
	check(sym, "Wandsprung-Tabellen symmetrisch (Hin- und Rückdrehung)")
	var b := SFPieces.bounds(SFPieces.I)
	check(b.size == Vector2i(4, 1) and SFPieces.bounds(SFPieces.T).size == Vector2i(3, 2), "Umrisse für die Vorschau")


# --- 2. Regeln --------------------------------------------------------------------------

func _test_bag_and_spawn() -> void:
	print("7er-Beutel und Erscheinen")
	var g := SFGame.new()
	g.start("marathon", 1, 42)
	var seq: Array[int] = []
	for i in 700:
		seq.append(g._take_next())
	var bags_ok := true
	for b in 100:
		var seen := {}
		for k in 7:
			seen[seq[b * 7 + k]] = true
		if seen.size() != 7:
			bags_ok = false
	check(bags_ok, "jeder Beutel enthält alle sieben Steine genau einmal (100 Beutel)")
	var max_gap := 0
	var last := {}
	for i in seq.size():
		if last.has(seq[i]):
			max_gap = maxi(max_gap, i - last[seq[i]])
		last[seq[i]] = i
	check(max_gap <= 13, "höchstens 12 andere Steine zwischen zwei gleichen (%d)" % (max_gap - 1))
	check(g.queue.size() > SFGame.PREVIEW, "Vorschau hat immer mindestens 5 Steine")
	var a := SFGame.new()
	a.start("marathon", 1, 5)
	var b2 := SFGame.new()
	b2.start("marathon", 1, 5)
	check(a.queue.slice(0, 7) == b2.queue.slice(0, 7), "gleicher Startwert → gleiche Steinfolge")

	g = SFGame.new()
	g.start("marathon", 1, 3)
	check(g.phase == SFGame.Phase.READY and g.cur == 0, "zuerst „Bereit“, noch kein Stein")
	g.step(1.0)
	check(g.phase == SFGame.Phase.READY, "nach 1 s noch Bereit/Los")
	var first: int = g.queue[0]
	g.step(0.7)
	check(g.phase == SFGame.Phase.FALLING and g.cur == first, "nach 1,6 s erscheint der erste Stein aus der Vorschau")
	var lowest := 99
	var cols := {}
	for c in g.current_cells():
		lowest = mini(lowest, c.y)
		cols[c.x] = true
	check(lowest == SFGame.SPAWN_ROW - 1, "neuer Stein ist sofort eine Reihe tiefer gerutscht (unterste Reihe %d)" % (lowest + 1))
	var expected := [4, 5] if first == SFPieces.O else ([3, 4, 5, 6] if first == SFPieces.I else [3, 4, 5])
	var cols_ok := true
	for x: int in expected:
		if not cols.has(x):
			cols_ok = false
	check(cols_ok and cols.size() == expected.size(), "Startspalten nach Guideline (%s)" % SFPieces.LETTERS[first])
	# Alle Steine: Startlage
	var spawn_ok := true
	for t: int in SFPieces.TYPES:
		var gg := _game()
		gg._spawn(t)
		var lo := 99
		var hi := -99
		for c in gg.current_cells():
			lo = mini(lo, c.y)
			hi = maxi(hi, c.y)
		if lo != 19 or hi > 20 or gg.rot != 0:
			spawn_ok = false
	check(spawn_ok, "alle Steine erscheinen flach in den Reihen 20–21 (nach dem Nachrutschen)")


func _test_moves_and_kicks() -> void:
	print("Verschieben und Drehen")
	var g := _game()
	_fill(g, [])
	_put(g, SFPieces.T, 0, 3, 10)
	var moves := 0
	while g.move(-1):
		moves += 1
	check(moves == 3 and g.px == 0, "nach links bis an die Wand (3 Felder)")
	check(not g.move(-1), "Wand blockiert")
	while g.move(1):
		pass
	check(g.px == 7, "nach rechts bis an die Wand")
	# Drehen in der Luft: kein Wandsprung nötig
	_put(g, SFPieces.T, 0, 3, 10)
	check(g.rotate(1) and g.rot == 1 and g.px == 3 and g.py == 10 and g._last_kick == 0, "Drehen rechts ohne Wandsprung")
	check(g.rotate(-1) and g.rot == 0, "Drehen links zurück")
	check(g.rotate(-1) and g.rot == 3, "Drehen links: Zustand L")
	# O dreht nicht
	_put(g, SFPieces.O, 0, 4, 10)
	check(not g.rotate(1) and g.rot == 0, "O-Stein dreht nicht")
	# I an der rechten Wand: senkrecht → waagerecht braucht einen Wandsprung (Versuch 2: −1, 0)
	_fill(g, [])
	_put(g, SFPieces.I, 1, 7, 0)
	var on_wall := true
	for c in g.current_cells():
		if c.x != 9:
			on_wall = false
	check(on_wall, "I senkrecht an der rechten Wand")
	check(g.rotate(1) and g.rot == 2 and g.px == 6 and g.py == 0 and g._last_kick == 1,
		"I dreht an der Wand mit Wandsprung (Box %d,%d, Versuch %d)" % [g.px, g.py, g._last_kick + 1])
	# Drehen in eine volle Lage schlägt fehl
	_fill(g, ["##########", "##########", "##########", "###....###", "##########"])
	_put(g, SFPieces.I, 0, 3, 1)  # liegt waagerecht in Reihe 3, darüber und darunter alles voll
	check(g.fits(SFPieces.I, 0, 3, 1), "I passt waagerecht in die Lücke")
	check(not g.rotate(1) and g.rot == 0, "Drehen ohne Platz schlägt fehl, Stein bleibt")


func _test_tspins() -> void:
	print("T-Spins")
	# T-Spin Double: T rutscht senkrecht (Zustand R) in den Schlitz und wird nach rechts gedreht
	var g := _game()
	_fill(g, ["####.#####", "###...####", "####......"])
	_put(g, SFPieces.T, 1, 3, 0)
	g.events.clear()
	check(g.rotate(1) and g.rot == 2 and g.px == 3 and g.py == 0, "T dreht in den Schlitz")
	var before := g.score
	g.hard_drop()
	var cl := _events_of(g, "clear")
	check(cl.size() == 1 and cl[0]["spin"] == SFGame.Spin.FULL and cl[0]["lines"] == 2, "T-Spin Double erkannt")
	check(g.score - before == 1200, "T-Spin Double = 1.200 × Level (%d)" % (g.score - before))
	check(g.b2b, "T-Spin mit Reihen startet Back-to-Back")
	g.step(SFGame.CLEAR_DELAY + 0.01)
	check(g.cell(0, 0) == SFPieces.Z and g.cell(4, 0) == 0 and g.cell(3, 0) == SFPieces.Z,
		"nach dem Abräumen rutscht die Reihe darüber nach unten")

	# T-Spin Triple über den fünften Wandsprung-Versuch (TST-Kick)
	g = _game()
	_fill(g, ["####.#####", "###..#####", "####.#####", "..........", "....#....."])
	_put(g, SFPieces.T, 0, 2, 2)
	check(g.fits(SFPieces.T, 0, 2, 2) and not g.fits(SFPieces.T, 0, 2, 1), "T liegt flach über dem Schacht")
	g.events.clear()
	check(g.rotate(-1) and g.rot == 3 and g.px == 3 and g.py == 0 and g._last_kick == 4,
		"T dreht mit dem fünften Versuch zwei Reihen tief in den Schacht")
	before = g.score
	g.hard_drop()
	cl = _events_of(g, "clear")
	check(cl.size() == 1 and cl[0]["spin"] == SFGame.Spin.FULL and cl[0]["lines"] == 3, "T-Spin Triple erkannt")
	check(g.score - before == 1600, "T-Spin Triple = 1.600 × Level (%d)" % (g.score - before))

	# Mini: nur eine vordere Ecke belegt
	g = _game()
	_fill(g, ["..........", "#........."])
	_put(g, SFPieces.T, 0, 0, -1)  # T flach am Boden links, oben links liegt ein Stein
	g._last_rotate = true
	g._last_kick = 1
	check(g._detect_spin() == SFGame.Spin.MINI, "T-Spin Mini (eine vordere Ecke)")
	g._last_kick = 4
	check(g._detect_spin() == SFGame.Spin.FULL, "TST-Kick macht daraus eine volle T-Spin")
	g._last_rotate = false
	check(g._detect_spin() == SFGame.Spin.NONE, "ohne Drehung zuletzt keine T-Spin")
	g._last_rotate = true
	g._last_kick = 1
	before = g.score
	g.hard_drop()
	cl = _events_of(g, "clear")
	check(cl.size() == 1 and cl[0]["spin"] == SFGame.Spin.MINI and cl[0]["lines"] == 0 and g.score - before == 100,
		"T-Spin Mini ohne Reihe = 100 × Level")
	# Verschieben nach dem Drehen hebt die T-Spin auf
	g = _game()
	_fill(g, [])
	_put(g, SFPieces.T, 0, 3, 10)
	g.rotate(1)
	check(g._last_rotate, "Drehung merkt sich die T-Spin-Möglichkeit")
	g.move(1)
	check(not g._last_rotate, "Verschieben danach hebt sie auf")
	_fill(g, ["####.#####", "###...####", "####......"])
	_put(g, SFPieces.T, 2, 3, 0)
	check(g._detect_spin() == SFGame.Spin.NONE, "im Schlitz, aber nicht hineingedreht: keine T-Spin")


func _test_gravity_and_lock() -> void:
	print("Fallen und Ablegen")
	check(is_equal_approx(SFGame.gravity(1), 1.0), "Level 1: 1 Reihe je Sekunde")
	check(absf(SFGame.gravity(5) - 1.0 / 0.355) < 0.05, "Level 5: ca. 2,8 Reihen je Sekunde (%.2f)" % SFGame.gravity(5))
	check(absf(SFGame.gravity(15) - 141.8) < 1.0, "Level 15: ca. 142 Reihen je Sekunde (%.1f)" % SFGame.gravity(15))
	check(SFGame.gravity(20) == SFGame.MAX_GRAVITY and SFGame.gravity(99) == SFGame.MAX_GRAVITY, "ab Level 20: sofort am Boden (20G)")
	var g := _game()
	var y0 := g.py
	for i in 89:
		g.step(DT)
	check(g.py == y0, "Level 1: nach 0,99 s noch in derselben Reihe")
	g.step(DT * 2)
	check(g.py == y0 - 1, "nach 1 s eine Reihe tiefer")
	g.soft_drop = true
	var s0 := g.score
	for i in 9:
		g.step(DT)
	check(y0 - 1 - g.py == 2, "Soft Drop: 20 Reihen je Sekunde (2 in 0,1 s, %d)" % (y0 - 1 - g.py))
	check(g.score - s0 == 2, "Soft Drop: 1 Punkt je Reihe")
	g.soft_drop = false
	# Ablegen nach 0,5 s Bodenkontakt
	g = _game()
	_fill(g, [])
	_put(g, SFPieces.T, 0, 3, -1)  # liegt am Boden
	for i in 44:
		g.step(DT)
	check(g.cur == SFPieces.T and g.phase == SFGame.Phase.FALLING, "0,49 s am Boden: noch nicht abgelegt")
	g.step(DT * 1.1)
	check(g.cur == 0 and g.phase == SFGame.Phase.ARE, "nach 0,5 s abgelegt")
	g.step(SFGame.ARE + 0.001)
	check(g.phase == SFGame.Phase.FALLING and g.cur != 0, "nach 0,1 s kommt der nächste Stein")
	# 15 Züge setzen die Ablegezeit zurück, danach wird sofort abgelegt
	g = _game()
	_fill(g, [])
	_put(g, SFPieces.T, 0, 3, -1)
	g.step(DT)
	var alive := true
	for k in 14:
		for i in 36:
			g.step(DT)
		if g.cur != SFPieces.T or not g.move(1 if k % 2 == 0 else -1):
			alive = false
	g.step(DT)
	check(alive and g.cur == SFPieces.T, "14 Züge am Boden: Stein liegt noch (über 5 s)")
	check(g.move(1) and g._resets_left == 0, "15. Zug geht noch")
	g.step(DT)
	check(g.cur == 0, "nach dem 15. Zug wird sofort abgelegt")
	# Neue tiefste Reihe gibt wieder 15 Züge
	g = _game()
	_fill(g, ["....######"])
	_put(g, SFPieces.O, 0, 4, 1)  # O liegt auf der Stufe
	g.step(DT)
	for k in 5:
		g.move(1 if k % 2 == 0 else -1)
	check(g._resets_left == 10, "Züge werden gezählt (%d übrig)" % g._resets_left)
	_put(g, SFPieces.O, 0, 4, 1)
	g.step(DT)
	g.move(-1)
	g.move(-1)  # über die Kante
	for i in 120:
		g.step(DT)
	check(g.cur == SFPieces.O and g.py == 0 and g._resets_left == 15, "Fall auf eine tiefere Reihe: wieder 15 Züge")
	# Hard Drop: 2 Punkte je Reihe, sofort abgelegt
	g = _game()
	_fill(g, [])
	var y1 := g.py
	var s1 := g.score
	var low := 99
	for c in g.current_cells():
		low = mini(low, c.y)
	g.events.clear()
	g.hard_drop()
	check(g.score - s1 == 2 * low and g.cur == 0, "Hard Drop: %d Reihen → %d Punkte, sofort abgelegt" % [low, g.score - s1])
	check(_events_of(g, "hard_drop").size() == 1 and _events_of(g, "lock")[0]["hard"], "Hard-Drop- und Ablege-Ereignis")
	check(y1 > 0, "Ausgangslage über dem Boden")
	# Geisterstein
	g = _game()
	_fill(g, ["##########", "##########"])
	_put(g, SFPieces.O, 0, 4, 10)
	check(g.ghost_y() == 2, "Geisterstein landet auf der obersten belegten Reihe")


func _test_hold() -> void:
	print("Halten")
	var g := _game()
	var first := g.cur
	var next: int = g.queue[0]
	check(g.hold() and g.hold_type == first and g.cur == next, "erstes Halten: Stein ins Fach, nächster kommt")
	check(not g.hold() and g.hold_type == first, "zweites Halten beim selben Stein geht nicht")
	check(_events_of(g, "hold_denied").size() == 1, "Ereignis „Halten gesperrt“")
	g.hard_drop()
	g.step(SFGame.ARE + 0.01)
	var now := g.cur
	check(g.hold() and g.cur == first and g.hold_type == now, "nach dem Ablegen: Tausch mit dem gehaltenen Stein")
	check(g.rot == 0 and g.py >= SFGame.SPAWN_ROW - 2, "getauschter Stein beginnt oben in Startlage")
	# Halten während der Pause vor dem Stein wird nachgeholt (IHS)
	g = _game()
	g.hard_drop()
	g.hold()
	var coming: int = g.queue[0]
	g.step(SFGame.ARE + 0.01)
	check(g.hold_type == coming and g.hold_used, "Halten kurz vor dem Erscheinen wird nachgeholt")


func _test_scoring() -> void:
	print("Punkte")
	var g := _game()
	# Vierer auf leerem Feld → Feld leer (Perfect Clear)
	_fill(g, [".#########", ".#########", ".#########", ".#########"])
	_put(g, SFPieces.I, 3, -1, 0)
	var s := g.score
	g.hard_drop()
	var cl := _events_of(g, "clear")
	check(cl.size() == 1 and cl[0]["lines"] == 4 and cl[0]["all_clear"], "Vierer räumt das ganze Feld ab")
	check(g.score - s == 800 + 2000, "Vierer 800 + Feld leer 2.000 (%d)" % (g.score - s))
	g.step(SFGame.CLEAR_DELAY + 0.01)
	# zweiter Vierer direkt danach: Back-to-Back ×1,5 + Kombo 1
	_fill(g, [".#########", ".#########", ".#########", ".#########", ".........#"])
	_put(g, SFPieces.I, 3, -1, 0)
	g.events.clear()
	s = g.score
	g.hard_drop()
	cl = _events_of(g, "clear")
	check(cl[0]["b2b"] and cl[0]["combo"] == 1 and not cl[0]["all_clear"], "Back-to-Back und Kombo erkannt")
	check(g.score - s == 1200 + 50, "Back-to-Back-Vierer 1.200 + Kombo 50 (%d)" % (g.score - s))
	g.step(SFGame.CLEAR_DELAY + 0.01)
	# einfache Reihe bricht Back-to-Back, Kombo läuft weiter
	_fill(g, [".#########", ".........#"])
	_put(g, SFPieces.I, 3, -1, 0)
	g.events.clear()
	s = g.score
	g.hard_drop()
	check(g.score - s == 100 + 100 and not g.b2b and g.combo == 2, "Einzel 100 + Kombo 2 × 50, Back-to-Back vorbei (%d)" % (g.score - s))
	g.step(SFGame.CLEAR_DELAY + 0.01)
	# Ablegen ohne Reihe beendet die Kombo
	_fill(g, [])
	_put(g, SFPieces.O, 0, 0, 0)
	g.hard_drop()
	check(g.combo == -1, "Ablegen ohne Reihe beendet die Kombo")
	g.step(SFGame.ARE + 0.01)
	# Level-Faktor
	g = _game("marathon", 3)
	_fill(g, ["#########.", "#########.", "#########."])
	_put(g, SFPieces.I, 1, 7, 0)
	s = g.score
	g.hard_drop()
	check(g.score - s == 500 * 3, "Dreifach auf Level 3 = 1.500 (%d)" % (g.score - s))
	check(g.stats["triples"] == 1 and g.lines == 3, "Statistik zählt Dreifach und Reihen")
	g.step(SFGame.CLEAR_DELAY + 0.01)
	_fill(g, ["##.#######", "##.#######"])
	_put(g, SFPieces.I, 1, 0, 0)
	s = g.score
	g.hard_drop()
	check(g.score - s == 300 * 3 + 50 * 3, "Doppel 900 + Kombo 150 (%d)" % (g.score - s))


func _test_levels_and_modes() -> void:
	print("Level und Modi")
	var g := _game("marathon", 1)
	g.lines = 9
	_fill(g, ["#########."])
	_put(g, SFPieces.I, 1, 7, 0)
	g.events.clear()
	g.hard_drop()
	check(g.level == 2 and _events_of(g, "level_up").size() == 1, "nach 10 Reihen Level 2")
	g = _game("marathon", 15)
	g.lines = 30
	_fill(g, ["#########."])
	_put(g, SFPieces.I, 1, 7, 0)
	g.hard_drop()
	check(g.level == 15, "Marathon bleibt höchstens auf Level 15")
	g = _game("marathon", 1)
	g.lines = 149
	_fill(g, ["#########."])
	_put(g, SFPieces.I, 1, 7, 0)
	g.hard_drop()
	check(g.goal_reached and g.phase == SFGame.Phase.CLEARING, "Marathon: 150. Reihe erreicht")
	g.step(SFGame.CLEAR_DELAY + 0.01)
	check(g.phase == SFGame.Phase.DONE and g.end_reason == "goal", "Marathon geschafft nach 150 Reihen")
	g = _game("endlos", 15)
	g.lines = 9
	_fill(g, ["#########."])
	_put(g, SFPieces.I, 1, 7, 0)
	g.hard_drop()
	check(g.level == 16, "Endlos geht über Level 15 hinaus")
	g = _game("sprint", 9)
	check(g.level == 1 and g.start_level == 1, "Sprint immer Level 1")
	g.lines = 39
	g.time = 61.25
	_fill(g, ["#########."])
	_put(g, SFPieces.I, 1, 7, 0)
	g.hard_drop()
	var t := g.time
	g.step(SFGame.CLEAR_DELAY + 0.01)
	check(g.phase == SFGame.Phase.DONE and g.end_reason == "goal" and g.time == t, "Sprint: Zeit stoppt mit der 40. Reihe")
	g = _game("ultra")
	g.time = 119.95
	g.step(0.1)
	check(g.phase == SFGame.Phase.DONE and g.end_reason == "time" and g.time == SFGame.ULTRA_TIME, "Ultra endet nach 2 Minuten")
	g = _game("ultra")
	g.lines = 15
	_fill(g, ["#########."])
	_put(g, SFPieces.I, 1, 7, 0)
	g.hard_drop()
	check(g.level == 1, "Ultra bleibt auf Level 1")


func _test_game_end() -> void:
	print("Spielende")
	var g := _game()
	g.hard_drop()
	g.step(SFGame.ARE + 0.01)
	g.cur = 0
	for x in range(3, 7):
		g.grid[20 * SFGame.W + x] = SFPieces.Z
	g.phase = SFGame.Phase.ARE
	g.phase_time = 0.0
	g.events.clear()
	g.step(SFGame.ARE + 0.01)
	check(g.phase == SFGame.Phase.OVER and g.end_reason == "block_out", "Block Out: Startplatz belegt → Spielende")
	g = _game()
	_fill(g, [])
	_put(g, SFPieces.O, 0, 4, 21)
	for y in 21:
		g.grid[y * SFGame.W + 4] = SFPieces.J
	g.hard_drop()
	check(g.phase == SFGame.Phase.OVER and g.end_reason == "lock_out", "Lock Out: ganz über dem Feld abgelegt → Spielende")
	check(not g.move(1) and not g.rotate(1) and not g.hard_drop(), "nach dem Ende keine Aktionen mehr")


# --- 3. Eingabe -------------------------------------------------------------------------

func _test_controls() -> void:
	print("Eingabe (DAS/ARR)")
	var c := SFControls.new()
	var moves: Array[int] = []
	for i in 30:
		moves.append(c.update_shift(false, true, DT))
	check(moves[0] == 1, "Antippen verschiebt sofort")
	var first_auto := -1
	for i in range(1, 30):
		if moves[i] != 0:
			first_auto = i
			break
	check(first_auto == 15, "Wiederholung nach 167 ms (Takt %d)" % first_auto)
	var gaps := []
	var last := first_auto
	for i in range(first_auto + 1, 30):
		if moves[i] != 0:
			gaps.append(i - last)
			last = i
	check(not gaps.is_empty() and gaps.all(func(x): return x == 3), "danach alle 33 ms ein Feld %s" % str(gaps))
	check(c.update_shift(true, true, DT) == -1, "zusätzlich links gedrückt: links gewinnt sofort")
	check(c.update_shift(true, true, DT) == 0, "kein Doppelzug")
	check(c.update_shift(false, true, DT) == 1, "links losgelassen: rechts übernimmt sofort")
	check(c.update_shift(false, false, DT) == 0, "losgelassen: nichts")
	c.reset()
	var n := 0
	for i in 45:
		n += absi(c.update_shift(true, false, DT))
	check(n == 1 + 1 + 9, "0,5 s gehalten: 1 + Wiederholungen (%d Felder)" % n)


# --- 4. Bot ---------------------------------------------------------------------------

## Bewertung einer Lage (bekannte Gewichte: Höhe, Reihen, Löcher, Unebenheit).
func _evaluate(g: SFGame, cells: Array[Vector2i], t: int) -> float:
	var grid := g.grid.duplicate()
	for c in cells:
		grid[c.y * SFGame.W + c.x] = t
	var full := 0
	var keep: Array[int] = []
	for y in 24:
		var f := true
		for x in SFGame.W:
			if grid[y * SFGame.W + x] == 0:
				f = false
				break
		if f:
			full += 1
		else:
			keep.append(y)
	var heights: Array[int] = []
	var holes := 0
	for x in SFGame.W:
		var h := 0
		var seen := false
		for i in range(keep.size() - 1, -1, -1):
			var y := keep[i]
			if grid[y * SFGame.W + x] != 0:
				if not seen:
					h = i + 1
					seen = true
			elif seen:
				holes += 1
		heights.append(h)
	var agg := 0
	var bump := 0
	for x in SFGame.W:
		agg += heights[x]
		if x > 0:
			bump += absi(heights[x] - heights[x - 1])
	return -0.51 * agg + 0.76 * full - 0.36 * holes - 0.18 * bump


## Plant den aktuellen Stein: beste Lage (Drehzustand, Spalte) nach der Bewertung.
func _bot_plan(g: SFGame) -> Vector2i:
	var t := g.cur
	var best := -INF
	var plan := Vector2i(0, g.px)
	for r in (1 if t == SFPieces.O else 4):
		for x in range(-2, SFGame.W):
			var y := SFGame.SPAWN_ROW
			if not g.fits(t, r, x, y):
				continue
			while g.fits(t, r, x, y - 1):
				y -= 1
			var v := _evaluate(g, g.cells_at(t, r, x, y), t)
			if v > best:
				best = v
				plan = Vector2i(r, x)
	return plan


## Führt den Plan aus wie ein Spieler: drehen, verschieben, Hard Drop.
func _bot_do(g: SFGame, plan: Vector2i) -> void:
	if plan.x == 3:
		g.rotate(-1)
	else:
		for i in plan.x:
			g.rotate(1)
	var guard := 0
	while g.px != plan.y and guard < 12:
		if not g.move(signi(plan.y - g.px)):
			break
		guard += 1
	g.hard_drop()


## Lässt den Bot spielen; gemessen wird nur die Spiellogik (Aktionen + Takt), nicht die Planung.
func _run_bot(g: SFGame, max_pieces: int) -> Dictionary:
	var pieces := 0
	var ticks := 0
	var logic_us := 0
	var worst := 0
	while not g.ended() and pieces < max_pieces and ticks < 90 * 900:
		var plan := Vector2i(-1, 0)
		if g.phase == SFGame.Phase.FALLING and g.cur != 0:
			plan = _bot_plan(g)
		var ts := Time.get_ticks_usec()
		if plan.x >= 0:
			_bot_do(g, plan)
			pieces += 1
		g.step(DT)
		g.take_events()
		var us := Time.get_ticks_usec() - ts
		logic_us += us
		worst = maxi(worst, us)
		ticks += 1
	return {"pieces": pieces, "ticks": ticks, "us": float(logic_us) / maxi(ticks, 1), "worst": worst}


func _test_bot() -> void:
	print("Bot (Dauerlauf)")
	var g := SFGame.new()
	g.start("marathon", 1, 11)
	var r := _run_bot(g, 2000)
	check(g.phase == SFGame.Phase.DONE and g.end_reason == "goal" and g.lines >= 150,
		"Bot schafft Marathon: %d Reihen, %d Steine, Level %d, %s Punkte" % [g.lines, r["pieces"], g.level, g.score])
	check(g.level == 15, "Marathon endet auf Level 15")
	print("       Logik je Takt: Ø %.1f µs, höchstens %d µs (Budget 11.111 µs)" % [r["us"], r["worst"]])
	check(r["worst"] < 4000, "Logik je Takt deutlich unter dem 90-Hz-Budget")
	g = SFGame.new()
	g.start("sprint", 1, 12)
	r = _run_bot(g, 500)
	check(g.phase == SFGame.Phase.DONE and g.lines >= 40, "Bot schafft Sprint: %d Reihen in %.1f s" % [g.lines, g.time])
	g = SFGame.new()
	g.start("ultra", 1, 13)
	r = _run_bot(g, 5000)
	check(g.phase == SFGame.Phase.DONE and g.end_reason == "time" and g.score > 0, "Ultra endet nach 2 Minuten (%s Punkte, %d Reihen)" % [g.score, g.lines])
	g = SFGame.new()
	g.start("endlos", 14, 14)
	r = _run_bot(g, 600)
	check(g.level >= 16 and g.stats["pieces"] >= 300, "Endlos ab Level 14: Level %d nach %d Steinen" % [g.level, g.stats["pieces"]])


# --- 5. Ablauf ------------------------------------------------------------------------

func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _test_flow() -> void:
	print("Ablauf")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://steinfall.cfg"))
	var s: Node = load("res://games/steinfall/steinfall.tscn").instantiate()
	root.add_child(s)
	await _frames(3)
	check(not OS.low_processor_usage_mode, "im Spiel Stromsparmodus aus")
	check(s.state == s.State.TITLE and s.title_root.visible and not s.game_root.visible, "Titelbild sichtbar")
	check(root.get_node("Sound")._music_name == "music_steinfall", "Musik Steinfall läuft")
	check(s.title_menu.items.size() == 5 and s.title_menu.items[4] == "Steuerung", "Titel: 4 Modi + Steuerung")
	# Startlevel
	s.title_menu.index = 0
	s._on_title_changed(0, 1)
	s._on_title_changed(0, 1)
	check(s.start_levels["marathon"] == 3 and s.title_menu.values[0] == "Level 3", "Startlevel mit links/rechts (Level 3)")
	s._on_title_changed(0, -5)
	check(s.start_levels["marathon"] == 1, "Startlevel nicht unter 1")
	s._on_title_changed(0, 1)
	var cfg := ConfigFile.new()
	check(cfg.load("user://steinfall.cfg") == OK and cfg.get_value("einstellungen", "startlevel_marathon") == 2, "Startlevel gespeichert")
	s._on_title_changed(0, -1)
	# Steuerung
	s._on_title_chosen(4)
	check(s.state == s.State.HELP and s.help_root.visible, "Steuerung öffnet sich")
	s._close_help()
	check(s.state == s.State.TITLE and s.title_menu.active, "zurück zum Titelbild")
	# Spiel starten
	s._on_title_chosen(0)
	check(s.state == s.State.PLAY and s.game.mode == "marathon" and s.game.phase == SFGame.Phase.READY, "Marathon startet mit Bereit")
	check(s.game_root.visible and not s.title_root.visible, "Spielfeld sichtbar, Titel ausgeblendet")
	await _frames(int(SFGame.READY_TIME * 90) + 5)
	check(s.game.phase == SFGame.Phase.FALLING and s.game.cur != 0, "nach Bereit/Los fällt der erste Stein")
	check(s.next_views[0].piece == s.game.queue[0], "Vorschau zeigt den nächsten Stein")
	s.game.hard_drop()
	await _frames(2)
	check(s.game.stats["pieces"] == 1, "Hard Drop über die Szene")
	# Pause
	s._pause()
	check(s.state == s.State.PAUSE and s.pause_menu.visible and not s.board.visible, "Pause: Menü offen, Feld verdeckt")
	var t: float = s.game.time
	await _frames(20)
	check(s.game.time == t, "in der Pause steht die Zeit")
	s._on_pause_chosen(s.PAUSE_ITEMS.find("Steuerung"))
	check(s.state == s.State.HELP, "Steuerung aus der Pause")
	s._close_help()
	check(s.state == s.State.PAUSE and s.pause_menu.active, "zurück in die Pause")
	s._on_pause_chosen(0)
	check(s.state == s.State.PLAY and s.board.visible and s.input_block > 0.0, "Weiter: Spiel läuft, Tasten kurz gesperrt")
	# Spielende erzwingen: Startplatz belegen
	for x in range(3, 7):
		s.game.grid[20 * SFGame.W + x] = SFPieces.Z
		s.game.grid[21 * SFGame.W + x] = SFPieces.Z
	s.game.hard_drop()
	await _frames(30)
	check(s.state == s.State.OVER and s.game.phase == SFGame.Phase.OVER, "Spielende: graue Steine von unten")
	await _frames(int(s.OVER_TIME * 90) + 20)
	await process_frame
	check(s.state == s.State.RESULT and s.result_root.visible and s.result_menu.active, "Ergebnis erscheint")
	check(s.result_labels["title"].text == "Game Over", "Titel „Game Over“")
	check(s.records.has("marathon") == (s.game.score > 0), "Rekord gespeichert, wenn Punkte erzielt")
	# Nochmal
	s._on_result_chosen(0)
	check(s.state == s.State.PLAY and s.game.phase == SFGame.Phase.READY and not s.result_root.visible, "Nochmal: neues Spiel")
	# Sprint geschafft → Bestzeit
	s._on_pause_chosen(s.PAUSE_ITEMS.find("Moduswahl"))
	check(s.state == s.State.TITLE, "Moduswahl: zurück zum Titelbild")
	s._start_game("sprint")
	await _frames(int(SFGame.READY_TIME * 90) + 5)
	s.game.lines = 39
	s.game.time = 75.5
	var g: SFGame = s.game
	g.grid.fill(0)
	for x in 9:
		g.grid[x] = SFPieces.Z
	g.cur = SFPieces.I
	g.rot = 1
	g.px = 7
	g.py = 0
	g.hard_drop()
	await _frames(40)
	check(s.state == s.State.OVER and s._end_kind == "finish", "Sprint: 40. Reihe → Funkenregen")
	for i in 400:
		await physics_frame
		if s.state == s.State.RESULT:
			break
	await process_frame
	check(s.state == s.State.RESULT and s.result_labels["title"].text == "Geschafft!", "Sprint geschafft")
	check(s.new_record and absf(float(s.records["sprint"]["zeit"]) - 75.5) < 0.01, "Bestzeit 1:15.50 gespeichert")
	check(s.result_labels["main"].text == "1:15.50", "Ergebnis zeigt die Zeit")
	var s2: Node = load("res://games/steinfall/steinfall.tscn").instantiate()
	root.add_child(s2)
	await _frames(2)
	check(s2.records.has("sprint") and s2._record_text("sprint") == "Bestzeit 1:15.50", "Bestzeit nach Neustart geladen")
	s2.queue_free()
	# Stick-Auswertung
	check(s.stick_dir(Vector2(0, -1)) == 4 and s.stick_dir(Vector2(0.6, -0.8)) == 0, "Hard Drop nur bei deutlich senkrechtem Stick (schräg oben: nichts)")
	check(s.stick_dir(Vector2(-0.9, 0.2)) == 1 and s.stick_dir(Vector2(0.1, 0.9)) == 3 and s.stick_dir(Vector2(0.2, 0.2)) == 0,
		"Stick: links, runter, Mitte")
	s.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://steinfall.cfg"))


# --- 6. Klänge ------------------------------------------------------------------------

func _test_sounds() -> void:
	print("Klänge")
	var names := {}
	var re := RegEx.create_from_string("\"((?:sf|music)_[a-z0-9_]+)\"")
	for f in DirAccess.get_files_at("res://games/steinfall"):
		if not f.ends_with(".gd"):
			continue
		var src := FileAccess.get_file_as_string("res://games/steinfall/" + f)
		for m in re.search_all(src):
			names[m.get_string(1)] = true
	for n in range(1, 5):
		names["sf_clear%d" % n] = true
	names.erase("sf_clear")
	for n: String in names.keys():
		if InputMap.has_action(n):
			names.erase(n)  # Eingabe-Aktionen, keine Klänge
	var missing := []
	for n: String in names:
		if not ResourceLoader.exists("res://audio/%s.wav" % n):
			missing.append(n)
	check(names.size() >= 25 and missing.is_empty(), "alle %d Klänge vorhanden %s" % [names.size(), str(missing)])
	var mus: AudioStreamWAV = load("res://audio/music_steinfall.wav")
	check(mus != null and mus.get_length() > 50.0, "Musik Korobeiniki (%.0f s)" % (mus.get_length() if mus else 0.0))
