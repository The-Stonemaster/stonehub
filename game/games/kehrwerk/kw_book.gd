class_name KWBook
extends Control
## Das Betriebsbuch (Y): Team, Bewerber, Werkhof, Markt, Aufträge, Viertel, Fundbüro, Bilanz. Links eine Liste,
## rechts Einzelheiten. Die Zeit steht, solange es offen ist. Alle Aktionen laufen über KWGame.

signal closed
signal bought(key: String)

const TABS: Array[String] = ["Team", "Bewerber", "Werkhof", "Markt", "Aufträge", "Viertel", "Fundbüro", "Bilanz"]
const BOX := Rect2(40, 24, 1200, 716)
const LIST := Rect2(62, 104, 540, 572)
const INFO := Rect2(620, 104, 598, 572)
const ROW_H := 44.0
const VISIBLE := 13

var game: KWGame
var town := 0                      ## Viertel, in dem Bewerber anfangen
var tab := 0
var robot: KWRobot = null          ## gesetzt: Blatt dieses Roboters statt der Teamliste
var index := 0
var active := false
var message := ""
var rows: Array[Dictionary] = []   ## {key, text, value, off, head}
var _first := 0
var _msg_t := 0.0
var _opened := -1
var _sure := ""                    ## Aktion, die auf ein zweites A wartet
var _repeat := KWRepeat.new()
var _time := 0.0
var _memory := {}


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func open(t := -1, r: KWRobot = null, key := "") -> void:
	if t >= 0:
		tab = t
	robot = r
	active = true
	visible = true
	message = ""
	_opened = Engine.get_process_frames()
	_repeat.hold()
	index = 0 if r != null else int(_memory.get(tab, 0))
	refresh()
	if key != "":
		for i in rows.size():
			if rows[i]["key"] == key:
				index = i
	_settle()


func close() -> void:
	active = false
	visible = false


func say(s: String) -> void:
	message = s
	_msg_t = 3.0
	queue_redraw()


func set_tab(t: int) -> void:
	_memory[tab] = index
	tab = posmod(t, TABS.size())
	robot = null
	index = int(_memory.get(tab, 0))
	_first = 0
	StonehubSound.play("kw_page", -5.0)
	refresh()
	_settle()


# --- Zeilen --------------------------------------------------------------------------------------

func _row(key: String, words: String, value := "", off := false, head := false) -> void:
	rows.append({"key": key, "text": words, "value": value, "off": off, "head": head})


func refresh() -> void:
	rows.clear()
	match TABS[tab]:
		"Team":
			if robot != null and game.robots.has(robot):
				_robot_rows()
			else:
				robot = null
				for r in game.robots:
					_row(str(r.id), "%s  ·  %s" % [r.title, r.def()["name"]], str(KWRobot.JOB_TEXT[r.job]) if r.job == KWRobot.Job.BROKEN else str(KWDefs.DISTRICTS[r.town]["name"]), r.job == KWRobot.Job.BROKEN)
		"Bewerber":
			for i in game.applicants.size():
				var r := game.applicants[i]
				_row(str(i), "%s  ·  %s" % [r.title, r.def()["name"]], KWDefs.money(game.hire_price(r)), game.money < game.hire_price(r) or game.robots.size() >= game.max_robots())
		"Werkhof":
			for k in KWDefs.YARD_ORDER:
				var top := int(game.yard[k]) >= int(KWDefs.YARD[k][3])
				_row(k, "%s  ·  Stufe %d" % [KWDefs.YARD[k][0], int(game.yard[k])], "Voll ausgebaut" if top else KWDefs.money(game.yard_price(k)), top or game.money < game.yard_price(k))
		"Markt":
			_row("", "Verkaufen", "", false, true)
			for m in 5:
				_row("v%d" % m, "%s  ·  %d" % [KWDefs.MAT_NAME[KWDefs.MATS[m]], int(game.goods[m])], ("Selbst · " if game.auto_sell[m] else "") + KWDefs.comma(game.mat_price(m)) + " T", game.goods[m] < 1.0)
			_row("", "Zukaufen beim Großhändler", "", false, true)
			for m in 5:
				_row("k%d" % m, "10 %s" % KWDefs.MAT_NAME[KWDefs.MATS[m]], KWDefs.money(game.buy_price(m) * 10.0), game.money < game.buy_price(m) * 10.0 or game.stored() + 10.0 > game.storage_max())
		"Aufträge":
			_row("", "Angenommen (%d von 3)" % game.contracts.size(), "", false, true)
			for i in game.contracts.size():
				var c := game.contracts[i]
				_row("c%d" % i, KWGame.contract_text(c), "Liefern!" if game.can_deliver(c) else _days(c), str(c["art"]) == "liefern" and not game.can_deliver(c))
			_row("", "Neue Angebote", "", false, true)
			for i in game.offers.size():
				_row("o%d" % i, KWGame.contract_text(game.offers[i]), KWDefs.money(float(game.offers[i]["geld"])), game.contracts.size() >= 3)
		"Viertel":
			for i in KWDefs.DISTRICTS.size():
				if game.open_towns[i]:
					_row("", "%s  ·  %d %% sauber" % [KWDefs.DISTRICTS[i]["name"], int(game.towns[i].clean() * 100.0)], "", false, true)
					for k in KWDefs.district_projects(i):
						var why := game.project_block(k)
						_row("p:" + k, str(KWDefs.PROJECTS[k]["name"]), "Fertig" if game.built.has(k) else KWDefs.money(float(KWDefs.PROJECTS[k]["geld"])), why != "")
				elif game.open_towns[i - 1]:
					_row("t%d" % i, "%s übernehmen" % KWDefs.DISTRICTS[i]["name"], KWDefs.money(float(KWDefs.DISTRICTS[i]["preis"])), not game.can_open(i))
		"Fundbüro":
			for i in KWDefs.FINDS.size():
				_row("f%d" % i, str(KWDefs.FINDS[i][0]) if game.finds.has(i) else "Noch nicht gefunden", "×%d" % int(game.finds[i]) if game.finds.has(i) else "", not game.finds.has(i))
		"Bilanz":
			_row("heute", "Heute, Tag %d" % game.day, _signed(_sum(game.book)))
			for i in range(game.history.size() - 1, -1, -1):
				if game.night and i == game.history.size() - 1:
					continue
				_row("h%d" % i, "Tag %d" % int(game.history[i].get("tag", 0)), _signed(_sum(game.history[i])))
	index = clampi(index, 0, maxi(0, rows.size() - 1))
	queue_redraw()


static func _days(c: Dictionary) -> String:
	return "heute fällig" if int(c["tage"]) <= 1 else "noch %d Tage" % int(c["tage"])


static func _signed(v: float) -> String:
	return ("+" if v > 0.0 else "") + KWDefs.money(v)


static func _sum(b: Dictionary) -> float:
	var s := 0.0
	for k: String in b:
		if not k in ["tag", "geld", "sauber"]:
			s += float(b[k])
	return s


func _robot_rows() -> void:
	var r := robot
	_row("viertel", "Viertel", "‹ %s ›" % KWDefs.DISTRICTS[r.town]["name"], r.job == KWRobot.Job.BROKEN)
	_row("aufgabe", "Aufgabe", "‹ %s ›" % ("Alles" if r.task < 0 else "Nur " + str(KWDefs.MAT_NAME[KWDefs.MATS[r.task]])))
	_row("takt", "Arbeitstempo", "‹ %s ›" % KWDefs.TAKT[r.takt])
	for k in KWDefs.MODULE_ORDER:
		var at := int(r.modules[k])
		var top := at >= KWDefs.MODULE_MAX
		_row("m:" + k, "%s  ·  %d von %d" % [KWDefs.MODULES[k][0], at, KWDefs.MODULE_MAX], "Eingebaut" if top else KWDefs.money(KWRobot.module_price(k, at)), top or game.money < KWRobot.module_price(k, at))
	_row("reparieren", "Im Feld reparieren" if r.job == KWRobot.Job.BROKEN else "Reparieren", KWDefs.money(game.fix_price(r)) if r.health <= 0.97 else "Wie neu", r.health > 0.97 or game.money < game.fix_price(r))
	_row("weg", "Wirklich verabschieden?" if _sure == "weg" else "Verabschieden", "+" + KWDefs.money(r.resale()), game.robots.size() <= 1)


# --- Eingabe -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			message = ""
	queue_redraw()
	if Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d.y != 0:
		_move(d.y)
	elif d.x != 0:
		_turn(d.x)
	if Input.is_action_just_pressed("sh_tab_prev"):
		set_tab(tab - 1)
	elif Input.is_action_just_pressed("sh_tab_next"):
		set_tab(tab + 1)
	elif Input.is_action_just_pressed("kw_a"):
		press()
	elif Input.is_action_just_pressed("kw_x"):
		press_x()
	elif Input.is_action_just_pressed("kw_b") or Input.is_action_just_pressed("kw_pause"):
		back()
	elif Input.is_action_just_pressed("kw_book"):
		_leave()


func back() -> void:
	StonehubSound.play("kw_back", -4.0)
	if robot != null:
		var id := str(robot.id)
		robot = null
		_sure = ""
		refresh()
		for i in rows.size():
			if rows[i]["key"] == id:
				index = i
		_settle()
	else:
		_leave()


func _leave() -> void:
	_memory[tab] = index
	_sure = ""
	close()
	closed.emit()


func _move(dir: int) -> void:
	var n := index + dir
	while n >= 0 and n < rows.size() and bool(rows[n]["head"]):
		n += dir
	if n >= 0 and n < rows.size():
		index = n
		_sure = ""
		StonehubSound.play("kw_move", -5.0)
		if robot != null:
			refresh()
	_scroll()


## Auswahl auf eine echte Zeile setzen (nicht auf eine Überschrift)
func _settle() -> void:
	index = clampi(index, 0, maxi(0, rows.size() - 1))
	while index < rows.size() - 1 and bool(rows[index]["head"]):
		index += 1
	_scroll()


func _scroll() -> void:
	if index < _first + 1:
		_first = index - 1
	elif index > _first + VISIBLE - 2:
		_first = index - VISIBLE + 2
	_first = clampi(_first, 0, maxi(0, rows.size() - VISIBLE))
	queue_redraw()


func key_now() -> String:
	return str(rows[index]["key"]) if index < rows.size() else ""


## Links/rechts: Werte des Roboters ändern
func _turn(dir: int) -> void:
	if robot == null:
		return
	match key_now():
		"viertel":
			for k in range(1, 5):
				var t := posmod(robot.town + dir * k, 5)
				if game.open_towns[t]:
					if not game.assign(robot, t):
						_no("Der Roboter steht mit einer Panne." if robot.job == KWRobot.Job.BROKEN else "Noch kein anderes Viertel übernommen.")
						return
					break
		"aufgabe":
			for k in range(1, 7):
				var m := posmod(robot.task + 1 + dir * k, 6) - 1
				if m < 0 or robot.eff(m) > 0.0:
					game.set_task(robot, m)
					break
		"takt":
			robot.takt = posmod(robot.takt + dir, 3)
		_:
			return
	StonehubSound.play("kw_move", -4.0)
	refresh()


func _no(why: String) -> void:
	StonehubSound.play("kw_error", -5.0)
	say(why)


func _yes(what: String, sound := "kw_buy") -> void:
	StonehubSound.play(sound, -3.0)
	say(what)
	bought.emit(key_now())
	refresh()
	_settle()


func press() -> void:
	if rows.is_empty() or bool(rows[index]["head"]):
		return
	var k := key_now()
	match TABS[tab]:
		"Team":
			if robot != null:
				_press_robot(k)
			else:
				for r in game.robots:
					if str(r.id) == k:
						robot = r
				index = 0
				StonehubSound.play("kw_accept", -4.0)
				refresh()
				_settle()
		"Bewerber":
			var r := game.applicants[k.to_int()]
			if game.hire(k.to_int(), town):
				_yes("%s fängt an: %s." % [r.title, KWDefs.DISTRICTS[r.town]["name"]], "kw_hire")
			else:
				_no("Die Halle ist voll. Baue im Werkhof die Roboterhalle aus." if game.robots.size() >= game.max_robots() else "Zu wenig Taler.")
		"Werkhof":
			if game.buy_yard(k):
				_yes("%s ausgebaut." % KWDefs.YARD[k][0], "kw_build")
			else:
				_no("Höchste Stufe erreicht." if int(game.yard[k]) >= int(KWDefs.YARD[k][3]) else "Zu wenig Taler.")
		"Markt":
			var m := k.substr(1).to_int()
			if k.begins_with("v"):
				var got := game.sell(m, game.goods[m])
				if got > 0.0:
					_yes("%s verkauft: +%s" % [KWDefs.MAT_NAME[KWDefs.MATS[m]], KWDefs.money(got)], "kw_cash")
				else:
					_no("Davon ist nichts sortiert.")
			elif game.buy(m, 10.0):
				_yes("10 %s gekauft." % KWDefs.MAT_NAME[KWDefs.MATS[m]])
			else:
				_no("Das Lager ist voll." if game.stored() + 10.0 > game.storage_max() else "Zu wenig Taler.")
		"Aufträge":
			var i := k.substr(1).to_int()
			if k.begins_with("o"):
				if game.accept_offer(i):
					_yes("Auftrag angenommen.")
				else:
					_no("Mehr als drei Aufträge gehen nicht.")
			elif game.deliver(i):
				_yes("Geliefert!", "kw_cash")
			else:
				_no("Dafür liegt noch nicht genug sortierte Ware im Lager." if str(game.contracts[i]["art"]) == "liefern" else "Zählt von selbst mit, während deine Roboter arbeiten.")
		"Viertel":
			if k.begins_with("p:"):
				var why := game.project_block(k.substr(2))
				if game.build_project(k.substr(2)):
					_yes("%s ist fertig!" % KWDefs.PROJECTS[k.substr(2)]["name"], "kw_project")
				else:
					_no(why + ".")
			else:
				var i := k.substr(1).to_int()
				if game.open_town(i):
					_yes("%s gehört jetzt zu deinem Revier." % KWDefs.DISTRICTS[i]["name"], "kw_project")
				else:
					_no("Dafür brauchst du %d Ansehen." % int(KWDefs.DISTRICTS[i]["rep"]) if game.rep < int(KWDefs.DISTRICTS[i]["rep"]) else "Zu wenig Taler.")


func _press_robot(k: String) -> void:
	if k in ["viertel", "aufgabe", "takt"]:
		_turn(1)
	elif k.begins_with("m:"):
		if game.buy_module(robot, k.substr(2)):
			_yes("%s eingebaut." % KWDefs.MODULES[k.substr(2)][0], "kw_build")
		else:
			_no("Mehr passt nicht hinein." if int(robot.modules[k.substr(2)]) >= KWDefs.MODULE_MAX else "Zu wenig Taler.")
	elif k == "reparieren":
		if game.repair(robot):
			_yes("%s läuft wieder wie geschmiert." % robot.title, "kw_repair")
		else:
			_no("Nicht nötig." if robot.health > 0.97 else "Zu wenig Taler.")
	elif k == "weg":
		if game.robots.size() <= 1:
			_no("Einer muss bleiben.")
		elif _sure != "weg":
			_sure = "weg"
			StonehubSound.play("kw_accept", -4.0)
			say("Noch einmal A verabschiedet %s endgültig." % robot.title)
			refresh()
		else:
			_sure = ""
			var words := "%s zieht weiter. Mach's gut!" % robot.title
			game.dismiss(robot)
			robot = null
			index = 0
			_yes(words, "kw_back")


## X: Selbstverkauf am Markt an/aus
func press_x() -> void:
	var k := key_now()
	if TABS[tab] == "Markt" and k.begins_with("v"):
		var m := k.substr(1).to_int()
		game.auto_sell[m] = not game.auto_sell[m]
		_yes("%s: Selbstverkauf %s." % [KWDefs.MAT_NAME[KWDefs.MATS[m]], "an" if game.auto_sell[m] else "aus"], "kw_accept")


func tap(p: Vector2) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	for i in TABS.size():
		if _tab_rect(i).has_point(p):
			set_tab(i)
			return
	for i in range(_first, mini(rows.size(), _first + VISIBLE)):
		if Rect2(LIST.position.x, LIST.position.y + (i - _first) * ROW_H, LIST.size.x, ROW_H - 4).has_point(p) and not bool(rows[i]["head"]):
			if i == index:
				press()
			else:
				index = i
				_sure = ""
				StonehubSound.play("kw_move", -5.0)
				_scroll()
			return
	if not BOX.has_point(p):
		back()


# --- Zeichnen ------------------------------------------------------------------------------------

func _tab_rect(i: int) -> Rect2:
	return Rect2(100 + i * 135, 38, 130, 44)


func _draw() -> void:
	if game == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.12, 0.16, 0.6))
	KWUi.plate(self, BOX, KWUi.TEAL, 18)
	KWUi.keys(self, Vector2(58, 60), [["LB", ""]], 14)
	KWUi.keys(self, Vector2(1188, 60), [["RB", ""]], 14)
	for i in TABS.size():
		var r := _tab_rect(i)
		if i == tab:
			KWUi.box(self, r, KWUi.CREAM, KWUi.INK, 10, 2)
		KWUi.text(self, r.position + Vector2(0, 28), TABS[i], 18, KWUi.INK if i == tab else KWUi.CREAM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	KWUi.box(self, INFO, KWUi.CREAM, KWUi.INK, 12, 2)
	for i in range(_first, mini(rows.size(), _first + VISIBLE)):
		_draw_row(i, Rect2(LIST.position.x, LIST.position.y + (i - _first) * ROW_H, LIST.size.x, ROW_H - 4))
	if rows.size() > VISIBLE:
		var h := LIST.size.y * VISIBLE / rows.size()
		KWUi.box(self, Rect2(LIST.end.x + 5, LIST.position.y + LIST.size.y * _first / rows.size(), 5, h), Color(KWUi.CREAM, 0.6), Color.TRANSPARENT, 2)
	_draw_info()
	if message != "":
		KWUi.text(self, Vector2(62, 712), message, 18, KWUi.GOLD)
	else:
		KWUi.keys(self, Vector2(62, 708), _hints(), 16)
	KWUi.coin(self, Vector2(1010, 708), 12)
	KWUi.text(self, Vector2(1030, 715), KWDefs.money(game.money), 20)
	KWUi.star(self, Vector2(1148, 708), 11, KWUi.GOLD)
	KWUi.text(self, Vector2(1166, 715), str(game.rep), 20)


func _hints() -> Array:
	var h := []
	match TABS[tab]:
		"Team": h = [["A", "Ändern" if robot != null else "Öffnen"]]
		"Bewerber": h = [["A", "Einstellen"]]
		"Werkhof": h = [["A", "Ausbauen"]]
		"Markt": h = [["A", "Alles verkaufen"], ["X", "Selbstverkauf"]] if key_now().begins_with("v") else [["A", "Kaufen"]]
		"Aufträge": h = [["A", "Annehmen" if key_now().begins_with("o") else "Liefern"]]
		"Viertel": h = [["A", "Übernehmen" if key_now().begins_with("t") else "Aufbauen"]]
	h.append(["B", "Zurück"])
	return h


func _draw_row(i: int, r: Rect2) -> void:
	var e := rows[i]
	if bool(e["head"]):
		KWUi.text(self, r.position + Vector2(4, 28), str(e["text"]), 16, KWUi.GOLD)
		draw_line(r.position + Vector2(4, 36), Vector2(r.end.x, r.position.y + 36), Color(KWUi.GOLD, 0.4), 1.0)
		return
	var on := i == index
	KWUi.box(self, r, KWUi.CORAL if on else Color(KWUi.DEEP, 0.45), KWUi.INK if on else Color.TRANSPARENT, 9, 2)
	var col := KWUi.INK if on else (Color(KWUi.CREAM, 0.55) if bool(e["off"]) else KWUi.CREAM)
	KWUi.text(self, r.position + Vector2(14, 27), str(e["text"]), 18, col, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 160)
	KWUi.text(self, r.position + Vector2(14, 27), str(e["value"]), 16, KWUi.INK if on else (Color(KWUi.DIM, 0.7) if bool(e["off"]) else KWUi.GOLD), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 28)


func _p(x: float, y: float) -> Vector2:
	return INFO.position + Vector2(x, y)


func _draw_info() -> void:
	var k := key_now()
	if rows.is_empty() or k == "":
		KWUi.text(self, _p(28, 50), "Hier gibt es gerade nichts zu tun.", 18, KWUi.INK)
		return
	match TABS[tab]:
		"Team":
			var r := robot
			if r == null:
				for o in game.robots:
					if str(o.id) == k:
						r = o
			_info_robot(r, true)
		"Bewerber":
			_info_robot(game.applicants[k.to_int()], false)
		"Werkhof":
			_info_yard(k)
		"Markt":
			_info_market(k.substr(1).to_int())
		"Aufträge":
			_info_contract(k)
		"Viertel":
			if k.begins_with("p:"):
				_info_project(k.substr(2))
			else:
				_info_town(k.substr(1).to_int())
		"Fundbüro":
			var i := k.substr(1).to_int()
			var have := game.finds.has(i)
			_head(str(KWDefs.FINDS[i][0]) if have else "Noch nicht gefunden", "%d von %d Fundstücken entdeckt" % [game.finds.size(), KWDefs.FINDS.size()])
			_info_find(i, have)
			KWUi.para(self, _p(28, 400), str(KWDefs.FINDS[i][1]) if have else "Irgendwo unter dem Schrott liegt es noch. Spürnasen finden mehr.", 19, KWUi.INK, 540)
			KWUi.para(self, _p(28, 480), "Neue Fundstücke bringen 1 Ansehen, doppelte kauft ein Sammler für 60 Taler.", 15, KWUi.TEAL_L, 540)
		"Bilanz":
			_info_book(k)


func _head(t: String, s: String) -> void:
	KWUi.text(self, _p(28, 46), t, 28, KWUi.INK)
	KWUi.text(self, _p(28, 72), s, 16, KWUi.TEAL_L)


func _info_robot(r: KWRobot, mine: bool) -> void:
	if r == null:
		return
	var d := r.def()
	_head(r.title, "%s · Stufe %d%s" % [d["name"], r.level, " · " + str(KWRobot.JOB_TEXT[r.job]) if mine else ""])
	KWUi.box(self, Rect2(_p(28, 90), Vector2(180, 150)), Color8(150, 214, 210), KWUi.INK, 12, 2)
	KWArt.ellipse(self, _p(118, 212), 62, 18, Color8(238, 212, 160), 24)
	KWArt.robot(self, _p(118, 212), r.model, 1.0, _time, mine and r.job != KWRobot.Job.BROKEN, false, r.mood, r.job == KWRobot.Job.BROKEN, 0.4, 2.1)
	KWUi.para(self, _p(226, 108), str(d["text"]), 15, KWUi.INK, 350)
	KWUi.text(self, _p(226, 180), str(KWDefs.TRAITS[r.trait_key][0]), 18, KWUi.CORAL.darkened(0.15))
	KWUi.para(self, _p(226, 202), str(KWDefs.TRAITS[r.trait_key][1]), 15, KWUi.INK, 350)
	var y := 276.0
	if mine:
		var bars := [["Akku", r.battery, Color8(70, 176, 130)], ["Zustand", r.health, Color8(226, 160, 50)], ["Laune", r.mood, KWUi.CORAL],
			["Erfahrung", 1.0 if r.level >= KWDefs.LEVEL_MAX else r.xp / r.xp_need(), Color8(110, 130, 210)]]
		for i in 4:
			var q := _p(28 + (i % 2) * 280, y + (i / 2) * 32)
			KWUi.text(self, q, str(bars[i][0]), 15, KWUi.INK)
			KWUi.bar(self, Rect2(q.x + 84, q.y - 11, 160, 12), float(bars[i][1]), bars[i][2])
		y += 78.0
	KWUi.text(self, _p(28, y), "Räumleistung", 16, KWUi.TEAL_L)
	for m in 5:
		var q := _p(28, y + 28 + m * 27)
		KWUi.mat_icon(self, q + Vector2(10, -5), m, 8)
		KWUi.text(self, q + Vector2(28, 0), KWDefs.MAT_NAME[KWDefs.MATS[m]], 15, KWUi.INK)
		if r.eff(m) > 0.0:
			KWUi.bar(self, Rect2(q.x + 130, q.y - 11, 130, 12), r.eff(m) / 2.1, KWDefs.MAT_COL[KWDefs.MATS[m]])
		else:
			KWUi.text(self, q + Vector2(130, 0), "kann er nicht", 14, Color(KWUi.INK, 0.5))
	var ways := {"land": "Nur an Land", "waten": "Watet durchs Wasser", "luft": "Fliegt überall hin"}
	var facts := ["Tempo %s Felder/s" % KWDefs.comma(float(d["tempo"]) * (1.0 + 0.12 * int(r.modules["motor"]))), "Trägt %d Einheiten" % int(r.capacity()), str(ways[d["weg"]])]
	if mine:
		facts.append("Heute %d geräumt" % int(r.today))
		facts.append("Insgesamt %d" % int(r.total))
	else:
		facts.append("Beginnt in: %s" % KWDefs.DISTRICTS[town]["name"])
		facts.append("Halle: %d von %d Plätzen" % [game.robots.size(), game.max_robots()])
	for i in facts.size():
		KWUi.text(self, _p(320, y + 28 + i * 27), str(facts[i]), 15, KWUi.INK)


func _info_yard(k: String) -> void:
	var lv := int(game.yard[k])
	_head(str(KWDefs.YARD[k][0]), "Stufe %d von %d" % [lv, int(KWDefs.YARD[k][3])])
	KWUi.para(self, _p(28, 112), str(KWDefs.YARD[k][1]), 18, KWUi.INK, 540)
	var now := ""
	match k:
		"halle": now = "Jetzt: %d Plätze, %d belegt" % [game.max_robots(), game.robots.size()]
		"sortier": now = "Jetzt: %s Einheiten je Sekunde, %d warten" % [KWDefs.comma(game.sort_rate()), int(game.raw[0] + game.raw[1] + game.raw[2] + game.raw[3] + game.raw[4])]
		"lager": now = "Jetzt: %d von %d belegt" % [int(game.stored()), int(game.storage_max())]
		"laden": now = "Jetzt: %d Ladesäulen je Viertel" % game.chargers()
		"werkstatt": now = "Jetzt: Roboter warten sich %s" % ("bei 30 % Zustand selbst" if lv > 0 else "nicht selbst, repariere sie im Team-Blatt")
		"solar": now = "Jetzt: Strom kostet %d %% des Normalpreises" % roundi(maxf(0.1, 1.0 - 0.18 * lv) * 100.0)
	KWUi.para(self, _p(28, 190), now, 18, KWUi.CORAL.darkened(0.2), 540)
	for i in int(KWDefs.YARD[k][3]):
		KWUi.box(self, Rect2(_p(28 + i * 46, 240), Vector2(38, 20)), KWUi.CORAL if i < lv else KWUi.SAND, KWUi.INK, 6, 2)
	KWArt.building(self, _p(299, 390), {"art": "depot", "x": 0, "y": 0, "w": 2, "h": 2, "v": 0}, 1.0, true, 0.0)


func _info_market(m: int) -> void:
	_head(KWDefs.MAT_NAME[KWDefs.MATS[m]], "Tagespreis %s Taler je Einheit" % KWDefs.comma(game.mat_price(m)))
	KWUi.mat_icon(self, _p(540, 48), m, 20)
	var f := game.price[m]
	KWUi.text(self, _p(28, 118), "Heute gefragt, guter Verkaufstag." if f > 1.12 else ("Gerade billig, Lagern lohnt sich." if f < 0.88 else "Üblicher Preis."), 18, KWUi.CORAL.darkened(0.2))
	KWUi.text(self, _p(28, 150), "Billig", 14, KWUi.INK)
	KWUi.text(self, _p(530, 150), "Teuer", 14, KWUi.INK)
	KWUi.bar(self, Rect2(_p(80, 138), Vector2(436, 14)), (f - 0.4) / 1.2, KWUi.CORAL)
	KWUi.para(self, _p(28, 200), "Wer viel auf einmal verkauft, drückt den Preis. Über Nacht erholt er sich.\n\nSelbstverkauf (X): Nach Feierabend geht alles über %d Einheiten für 8 %% weniger weg." % int(game.keep), 16, KWUi.INK, 540)
	KWUi.text(self, _p(28, 350), "Lager", 16, KWUi.TEAL_L)
	for i in 5:
		var q := _p(28, 380 + i * 30)
		KWUi.mat_icon(self, q + Vector2(10, -5), i, 8)
		KWUi.text(self, q + Vector2(28, 0), KWDefs.MAT_NAME[KWDefs.MATS[i]], 16, KWUi.INK)
		KWUi.text(self, q + Vector2(180, 0), "%d sortiert" % int(game.goods[i]), 16, KWUi.INK)
		KWUi.text(self, q + Vector2(320, 0), "%d in der Anlage" % int(game.raw[i]), 16, Color(KWUi.INK, 0.6))


func _info_contract(k: String) -> void:
	var mine := k.begins_with("c")
	var i := k.substr(1).to_int()
	var c: Dictionary = game.contracts[i] if mine else game.offers[i]
	_head(KWGame.contract_text(c), _days(c) if mine else "Laufzeit %d %s" % [int(c["tage"]), "Tag" if int(c["tage"]) == 1 else "Tage"])
	var how := {"sammeln": "Zählt, was deine Roboter ab jetzt in allen Vierteln aufsammeln. Die Ware behältst du.",
		"liefern": "Sortierte Ware aus dem Lager abgeben: hier mit A.", "raeumen": "Zählt jedes Feld, das ab jetzt in diesem Viertel sauber wird."}
	KWUi.para(self, _p(28, 116), str(how[c["art"]]), 18, KWUi.INK, 540)
	KWUi.text(self, _p(28, 220), "Lohn", 16, KWUi.TEAL_L)
	KWUi.coin(self, _p(42, 250), 13)
	KWUi.text(self, _p(64, 257), KWDefs.money(float(c["geld"])), 22, KWUi.INK)
	KWUi.star(self, _p(200, 250), 13, Color8(226, 160, 50))
	KWUi.text(self, _p(222, 257), "+%d Ansehen" % int(c["rep"]), 22, KWUi.INK)
	if mine:
		var have := float(c["stand"]) if c["art"] != "liefern" else game.goods[int(c["was"])]
		KWUi.bar(self, Rect2(_p(28, 300), Vector2(420, 18)), have / float(c["ziel"]), KWUi.CORAL)
		KWUi.text(self, _p(462, 316), "%d / %d" % [int(have), int(c["ziel"])], 18, KWUi.INK)
	KWUi.para(self, _p(28, 380), "Verpasste Aufträge kosten 1 Ansehen. Jeden Morgen gibt es neue Angebote.", 15, KWUi.TEAL_L, 540)


func _info_project(k: String) -> void:
	var p: Dictionary = KWDefs.PROJECTS[k]
	var done := game.built.has(k)
	_head(str(p["name"]), "Fertig" if done else str(KWDefs.DISTRICTS[int(p["ort"])]["name"]))
	KWUi.box(self, Rect2(_p(28, 90), Vector2(542, 170)), Color8(150, 214, 210), KWUi.INK, 12, 2)
	KWArt.poly(self, [_p(299, 142), _p(395, 190), _p(299, 238), _p(203, 190)], Color8(222, 206, 186))
	KWArt.building(self, _p(299, 166), {"art": "projekt:" + k, "x": 0, "y": 0, "w": 2, "h": 2, "v": 0}, 1.0, done or fmod(_time, 3.0) < 2.0, 0.4)
	KWUi.para(self, _p(28, 292), str(p["text"]), 17, KWUi.INK, 540)
	KWUi.text(self, _p(28, 356), "+%s Pacht am Tag   ·   +%d Ansehen" % [KWDefs.money(float(p["pacht"])), int(p["rep"])], 18, KWUi.CORAL.darkened(0.2))
	if done:
		return
	var y := 394.0
	var c := game.towns[int(p["ort"])].clean()
	_need(y, -1, "Sauberkeit", "%d / %d %%" % [int(c * 100.0), roundi(float(p["sauber"]) * 100.0)], c >= float(p["sauber"]))
	_need(y + 32, -2, "Taler", "%s / %s" % [KWDefs.money(game.money), KWDefs.money(float(p["geld"]))], game.money >= float(p["geld"]))
	y += 64
	for m: String in p["mat"]:
		var i := KWDefs.MATS.find(m)
		_need(y, i, KWDefs.MAT_NAME[m], "%d / %d" % [int(game.goods[i]), int(p["mat"][m])], game.goods[i] >= float(p["mat"][m]))
		y += 32


func _need(y: float, icon: int, words: String, value: String, ok: bool) -> void:
	if icon >= 0:
		KWUi.mat_icon(self, _p(40, y - 6), icon, 9)
	elif icon == -2:
		KWUi.coin(self, _p(40, y - 6), 9)
	else:
		KWUi.star(self, _p(40, y - 6), 9, Color8(70, 176, 130))
	KWUi.text(self, _p(62, y), words, 17, KWUi.INK)
	KWUi.text(self, _p(230, y), value, 17, Color8(40, 130, 90) if ok else Color8(206, 70, 50))


func _info_town(i: int) -> void:
	var d: Dictionary = KWDefs.DISTRICTS[i]
	_head(str(d["name"]), "Neues Viertel")
	KWUi.para(self, _p(28, 116), str(d["text"]), 18, KWUi.INK, 540)
	KWUi.text(self, _p(28, 220), "Schrott dort", 16, KWUi.TEAL_L)
	var y := 250.0
	for m: String in d["mix"]:
		KWUi.mat_icon(self, _p(40, y - 6), KWDefs.MATS.find(m), 9)
		KWUi.text(self, _p(62, y), KWDefs.MAT_NAME[m], 16, KWUi.INK)
		KWUi.bar(self, Rect2(_p(180, y - 11), Vector2(220, 12)), float(d["mix"][m]), KWDefs.MAT_COL[m])
		y += 30
	_need(y + 24, -1, "Ansehen", "%d / %d" % [game.rep, int(d["rep"])], game.rep >= int(d["rep"]))
	_need(y + 56, -2, "Taler", "%s / %s" % [KWDefs.money(game.money), KWDefs.money(float(d["preis"]))], game.money >= float(d["preis"]))


func _info_find(i: int, have: bool) -> void:
	KWUi.box(self, Rect2(_p(149, 100), Vector2(300, 250)), Color8(150, 214, 210) if have else KWUi.SAND, KWUi.INK, 12, 2)
	KWFinds.paint(self, _p(299, 225), i, have)


func _info_book(k: String) -> void:
	var b: Dictionary = game.book if k == "heute" else game.history[k.substr(1).to_int()]
	_head("Heute" if k == "heute" else "Tag %d" % int(b.get("tag", 0)), "Einnahmen und Ausgaben")
	KWBook.ledger(self, _p(28, 112), b, 540)


## Abrechnung als Liste (auch für den Feierabend)
static func ledger(ci: CanvasItem, p: Vector2, b: Dictionary, w: float) -> float:
	var names := {"verkauf": "Verkaufte Rohstoffe", "praemie": "Prämie für saubere Felder", "auftraege": "Aufträge", "pacht": "Pacht aus Projekten",
		"briefe": "Belohnungen des Stadtrats", "funde": "Doppelte Fundstücke", "strom": "Strom", "wartung": "Wartung", "betrieb": "Betriebskosten",
		"roboter": "Roboter", "ausbau": "Ausbau und Module", "projekte": "Projekte", "viertel": "Neue Viertel", "zukauf": "Zugekaufte Rohstoffe"}
	var y := 0.0
	for k: String in names:
		if b.has(k) and absf(float(b[k])) >= 0.5:
			KWUi.text(ci, p + Vector2(0, y), str(names[k]), 17, KWUi.INK)
			KWUi.text(ci, p + Vector2(0, y), _signed(float(b[k])), 17, Color8(40, 130, 90) if float(b[k]) > 0.0 else Color8(206, 70, 50), HORIZONTAL_ALIGNMENT_RIGHT, w)
			y += 28
	ci.draw_line(p + Vector2(0, y - 12), p + Vector2(w, y - 12), KWUi.INK, 2.0)
	KWUi.text(ci, p + Vector2(0, y + 14), "Ergebnis", 20, KWUi.INK)
	KWUi.text(ci, p + Vector2(0, y + 14), _signed(_sum(b)), 20, KWUi.INK, HORIZONTAL_ALIGNMENT_RIGHT, w)
	return y + 30
