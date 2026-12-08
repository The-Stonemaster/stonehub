class_name PSBattleView
extends PSScreen
## Kampfbildschirm: Hintergrund mit Plattformen, beide Wesen (das eigene gespiegelt), Anzeigen mit LP und
## Erfahrung, Textfeld, Befehle (Kampf, Beutel, Team, Flucht) und Attackenwahl. Spielt die Ereignisse der
## Kampflogik nacheinander ab (Ausfallschritt, Funken nach Typ, Blinken, LP-Balken, Wurf des Fangsteins …).

signal finished(result: String)

const CMDS := ["Kampf", "Beutel", "Team", "Flucht"]
const BOX := Rect2(4, 148, 312, 48)

var battle: PSBattle
var bg := "wiese"
var night := false
var state := "idle"
var queue: Array = []
var cur: Dictionary = {}
var t := 0.0
var dur := 0.0
var msg := ""
var msg_shown := 0.0
var msg_hold := 0.0
var cmd_sel := 0
var move_sel := 0
var shown: Array[int] = [-1, -1]
var disp_hp: Array[float] = [0.0, 0.0]
var disp_max: Array[int] = [1, 1]
var disp_exp := 0.0
var disp_level: Array[int] = [1, 1]
var disp_status: Array[String] = ["", ""]
var vis: Array[bool] = [false, false]
var alpha: Array[float] = [1.0, 1.0]
var off: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var scl: Array[float] = [1.0, 1.0]
var blink: Array[float] = [0.0, 0.0]
var flash := 0.0
var particles: Array = []
var stone := {}
var anim := 0.0
var team_screen: PSScreen
var bag_screen: PSScreen
var level_box := {}
var learn := {}
var hp_from := 0.0
var exp_from := 0.0
var exp_to := 0.0
var exp_wrap := false
var intro_t := 0.0
var rhythm_pop: Array[float] = [0.0, 0.0]
var rhythm_mode: Array[String] = ["", ""]


func begin(b: PSBattle, background: String, is_night: bool) -> void:
	battle = b
	bg = background
	night = is_night
	queue.clear()
	shown = [-1, -1]
	vis = [false, false]
	alpha = [1.0, 1.0]
	off = [Vector2.ZERO, Vector2.ZERO]
	scl = [1.0, 1.0]
	particles.clear()
	stone = {}
	level_box = {}
	learn = {}
	cmd_sel = 0
	move_sel = 0
	msg = ""
	rhythm_mode = ["", ""]
	battle.start()
	queue.append_array(battle.events)
	state = "intro"
	intro_t = 0.0
	open_screen()


func _process(delta: float) -> void:
	if not visible:
		return
	anim += delta
	for s in 2:
		blink[s] = maxf(0.0, blink[s] - delta)
		rhythm_pop[s] = maxf(0.0, rhythm_pop[s] - delta)
	flash = maxf(0.0, flash - delta * 2.5)
	_tick_particles(delta)
	queue_redraw()
	if not active:
		return
	match state:
		"intro":
			intro_t += delta
			if intro_t > 0.5:
				state = "events"
				_next()
		"events":
			_tick_event(delta)
		"command":
			_input_command(delta)
		"moves":
			_input_moves(delta)
		"levelbox":
			if pressed("sh_accept") or pressed("sh_back"):
				level_box = {}
				state = "events"
				_next()
		"learn":
			_input_learn(delta)
		"end":
			t += delta
			if t > 0.4:
				state = "idle"
				close_screen()
				finished.emit(battle.result)


# --- Ereignisse abspielen ------------------------------------------------------------------------------------

func _next() -> void:
	if queue.is_empty():
		if battle.over:
			state = "end"
			t = 0.0
			return
		if battle.need_switch:
			_open_team(true)
			return
		state = "command"
		msg = "Was soll %s tun?" % battle.mon(0).name()
		msg_shown = 999.0
		return
	cur = queue.pop_front()
	t = 0.0
	dur = 0.0
	var side := int(cur.get("side", 0))
	match String(cur["t"]):
		"text":
			msg = String(cur["s"])
			msg_shown = 0.0
			msg_hold = 0.0
		"send":
			var m: PSMon = battle.teams[side][int(cur["idx"])]
			shown[side] = int(cur["idx"])
			disp_hp[side] = float(m.hp)
			disp_max[side] = m.max_hp()
			disp_level[side] = m.level
			disp_status[side] = m.status
			if side == 0:
				disp_exp = m.exp_ratio()
			vis[side] = true
			alpha[side] = 1.0
			off[side] = Vector2.ZERO
			scl[side] = 0.0
			rhythm_mode[side] = PSBattle.rhythm_for(m, battle.phase, battle.outdoors)
			dur = 0.45
			flash = 0.6 if side == 0 else 0.0
			snd("ps_send" if side == 0 else "ps_appear")
			_cry(m)
		"recall":
			dur = 0.3
			snd("ps_recall")
		"move":
			dur = 0.55
			_move_fx(side, String(cur.get("type", "Normal")))
		"hit":
			dur = 0.32
			blink[side] = 0.32
			var e := float(cur.get("eff", 1.0))
			snd("ps_hit_super" if e >= 2.0 else ("ps_hit_weak" if e < 1.0 else "ps_hit"))
		"miss":
			dur = 0.15
		"hp":
			hp_from = disp_hp[side] if int(cur.get("from", -1)) < 0 else float(cur["from"])
			disp_max[side] = int(cur.get("max", disp_max[side]))
			dur = clampf(absf(float(cur["to"]) - hp_from) / maxf(float(disp_max[side]), 1.0) * 1.1, 0.2, 0.9)
		"faint":
			dur = 0.6
			snd("ps_faint")
		"status":
			disp_status[side] = String(cur["status"])
			dur = 0.25 if String(cur["status"]) != "" else 0.05
			if String(cur["status"]) != "":
				snd("ps_status")
		"stat":
			dur = 0.55
			var up := int(cur["delta"]) > 0
			snd("ps_stat_up" if up else "ps_stat_down")
			for k in 10:
				particles.append({"p": _mon_center(side) + Vector2(randf_range(-20, 20), randf_range(-10, 22) if up else randf_range(-26, 4)),
					"v": Vector2(0, -38 if up else 38), "life": 0.55, "c": Color8(255, 160, 80) if up else Color8(100, 160, 255), "kind": "arrow", "up": up})
		"exp":
			exp_from = float(cur["from"])
			exp_to = float(cur["to"])
			exp_wrap = int(cur["to_level"]) > int(cur["level"])
			dur = 0.0 if int(cur["idx"]) != battle.active[0] else 0.7
			if dur > 0.0:
				snd("ps_exp")
		"levelup":
			if int(cur["idx"]) == battle.active[0]:
				var m2: PSMon = battle.teams[0][int(cur["idx"])]
				disp_level[0] = int(cur["level"])
				disp_max[0] = m2.max_hp()
				disp_hp[0] = float(m2.hp) if int(cur["level"]) == m2.level else disp_hp[0]
				disp_exp = 0.0 if int(cur["level"]) < m2.level else m2.exp_ratio()
			snd("ps_levelup")
			level_box = cur
			state = "levelbox"
			return
		"learn":
			_start_learn(int(cur["idx"]), String(cur["move"]))
			return
		"throw":
			dur = _throw_duration()
			stone = {"t": 0.0, "shakes": int(cur["shakes"]), "caught": bool(cur["caught"])}
			snd("ps_throw")
		"rhythm":
			rhythm_pop[side] = 1.0
			rhythm_mode[side] = String(cur["mode"])
			dur = 0.35
		"need_switch", "end":
			dur = 0.0


func _tick_event(delta: float) -> void:
	if cur.is_empty():
		_next()
		return
	var kind := String(cur["t"])
	if kind == "text":
		if msg_shown < msg.length():
			msg_shown += delta * 75.0
			if (pressed("sh_accept") or pressed("sh_back")) and msg_shown > 3.0:
				msg_shown = msg.length()
			return
		msg_hold += delta
		if msg_hold > 0.75 or pressed("sh_accept") or pressed("sh_back"):
			cur = {}
			_next()
		return
	t += delta
	var side := int(cur.get("side", 0))
	var k := clampf(t / maxf(dur, 0.001), 0.0, 1.0)
	match kind:
		"send":
			scl[side] = minf(1.0, k * 1.15)
		"recall":
			scl[side] = 1.0 - k
			if k >= 1.0:
				vis[side] = false
		"move":
			var lunge := sin(minf(k * 2.0, 1.0) * PI) * 10.0
			off[side] = Vector2(lunge if side == 0 else -lunge, -lunge * 0.3)
		"hp":
			disp_hp[side] = lerpf(hp_from, float(cur["to"]), k)
		"faint":
			off[side] = Vector2(0, k * 26.0)
			alpha[side] = 1.0 - k
			if k >= 1.0:
				vis[side] = false
		"exp":
			if exp_wrap:
				disp_exp = (exp_from + (1.0 - exp_from + exp_to) * k)
				if disp_exp >= 1.0:
					disp_exp -= 1.0
			else:
				disp_exp = lerpf(exp_from, exp_to, k)
		"throw":
			stone["t"] = t
			_throw_step(t)
	if t >= dur:
		if kind == "move":
			off[side] = Vector2.ZERO
		if kind == "throw":
			_throw_end()
		cur = {}
		_next()


# --- Befehle ----------------------------------------------------------------------------------------------

func _input_command(delta: float) -> void:
	if nav("sh_up", delta) or nav("sh_down", delta):
		cmd_sel = (cmd_sel + 2) % 4
		snd("ps_menu_move")
	elif nav("sh_left", delta) or nav("sh_right", delta):
		cmd_sel = cmd_sel ^ 1
		snd("ps_menu_move")
	elif pressed("sh_accept"):
		snd("ps_menu_accept")
		match cmd_sel:
			0:
				state = "moves"
				move_sel = clampi(move_sel, 0, battle.mon(0).moves.size() - 1)
			1:
				_open_bag()
			2:
				_open_team(false)
			3:
				if battle.kind != "wild":
					_info("Aus diesem Kampf gibt es kein Entkommen!")
				else:
					_act({"type": "run"})


func _input_moves(delta: float) -> void:
	var m := battle.mon(0)
	var n := m.moves.size()
	if pressed("sh_back"):
		state = "command"
		snd("ps_menu_back")
		return
	if nav("sh_up", delta) or nav("sh_down", delta):
		var nm := (move_sel + 2) % 4
		if nm < n:
			move_sel = nm
			snd("ps_menu_move")
	elif nav("sh_left", delta) or nav("sh_right", delta):
		var nm2 := move_sel ^ 1
		if nm2 < n:
			move_sel = nm2
			snd("ps_menu_move")
	elif pressed("sh_accept"):
		if battle.usable_slots(0).is_empty():
			snd("ps_menu_accept")
			_act({"type": "move", "slot": -1})
		elif m.pp[move_sel] <= 0:
			snd("ps_bump")
			_info("Für diese Attacke sind keine Einsätze mehr übrig!")
		else:
			snd("ps_menu_accept")
			_act({"type": "move", "slot": move_sel})


func _info(s: String) -> void:
	queue.append({"t": "text", "s": s})
	state = "events"
	_next()


func _act(a: Dictionary) -> void:
	battle.act(a)
	queue.append_array(battle.events)
	state = "events"
	_next()


func _open_team(forced: bool) -> void:
	state = "sub"
	pause_input()
	team_screen.call("open_team", "forced" if forced else "battle", battle)
	var r = await team_screen.closed
	resume_input()
	if forced:
		var idx := int(r) if r != null else battle._first_alive(0)
		battle.switch_in(idx)
		queue.append_array(battle.events)
		state = "events"
		_next()
		return
	if r == null:
		state = "command"
		return
	_act({"type": "switch", "to": int(r)})


func _open_bag() -> void:
	state = "sub"
	pause_input()
	bag_screen.call("open_bag", "battle", battle)
	var r = await bag_screen.closed
	resume_input()
	if r == null or typeof(r) != TYPE_DICTIONARY:
		state = "command"
		return
	var item := String(r["item"])
	if PSItems.get_item(item)["cat"] == "fang" and not battle.can_catch():
		_info("Man kann die Wesen eines Trainers nicht bannen!" if battle.kind != "guardian" else "Ein Geisterwesen lässt sich nicht bannen!")
		return
	_act({"type": "item", "item": item, "target": int(r.get("target", battle.active[0]))})


# --- Neue Attacke lernen -------------------------------------------------------------------------------------

func _start_learn(idx: int, move: String) -> void:
	learn = {"idx": idx, "move": move, "step": "ask", "sel": 0}
	var m: PSMon = battle.teams[0][idx]
	msg = "%s möchte %s lernen, kennt aber schon vier Attacken. Eine vergessen?" % [m.name(), PSMoves.move_name(move)]
	msg_shown = 999.0
	state = "learn"


func _input_learn(delta: float) -> void:
	var m: PSMon = battle.teams[0][int(learn["idx"])]
	var mv := String(learn["move"])
	if learn["step"] == "ask":
		if nav("sh_up", delta) or nav("sh_down", delta):
			learn["sel"] = 1 - int(learn["sel"])
			snd("ps_menu_move")
		elif pressed("sh_accept") or pressed("sh_back"):
			var yes := int(learn["sel"]) == 0 and not pressed("sh_back")
			snd("ps_menu_accept")
			if yes:
				learn["step"] = "pick"
				learn["sel"] = 0
			else:
				_learn_done("%s hat %s nicht gelernt." % [m.name(), PSMoves.move_name(mv)])
		return
	if nav("sh_up", delta):
		learn["sel"] = (int(learn["sel"]) + 4) % 5
		snd("ps_menu_move")
	elif nav("sh_down", delta):
		learn["sel"] = (int(learn["sel"]) + 1) % 5
		snd("ps_menu_move")
	elif pressed("sh_back"):
		learn["step"] = "ask"
		learn["sel"] = 1
	elif pressed("sh_accept"):
		var s := int(learn["sel"])
		snd("ps_menu_accept")
		if s == 4:
			_learn_done("%s hat %s nicht gelernt." % [m.name(), PSMoves.move_name(mv)])
		else:
			var old := PSMoves.move_name(m.moves[s])
			m.learn(mv, s)
			snd("ps_levelup")
			_learn_done("1, 2 und … schwupp! %s hat %s vergessen und %s gelernt!" % [m.name(), old, PSMoves.move_name(mv)])


func _learn_done(text: String) -> void:
	learn = {}
	queue.push_front({"t": "text", "s": text})
	state = "events"
	cur = {}
	_next()


# --- Effekte ------------------------------------------------------------------------------------------------

func _mon_center(side: int) -> Vector2:
	return PSArtBattle.ENEMY_PLAT + Vector2(0, -26) if side == 1 else PSArtBattle.PLAYER_PLAT + Vector2(0, -28)


func _move_fx(side: int, mtype: String) -> void:
	var col: Color = PSDefs.TYPE_COLORS.get(mtype, Color8(220, 220, 220))
	var a := _mon_center(side)
	var b := _mon_center(1 - side)
	snd(_type_sound(mtype))
	for k in 14:
		var delay := k * 0.018
		var p := a.lerp(b, randf_range(0.0, 0.15))
		particles.append({"p": p, "v": (b - a) / 0.32 + Vector2(randf_range(-30, 30), randf_range(-30, 30)), "life": 0.42 + delay,
			"delay": delay, "c": col.lightened(randf_range(0.0, 0.4)), "kind": "spark", "target": b})


func _type_sound(mtype: String) -> String:
	match mtype:
		"Glut":
			return "ps_fx_glut"
		"Flut", "Frost":
			return "ps_fx_flut"
		"Blitz":
			return "ps_fx_blitz"
		"Flora", "Käfer", "Gift":
			return "ps_fx_flora"
		"Geist", "Kristall", "Urzeit":
			return "ps_fx_magie"
		"Wind":
			return "ps_fx_wind"
	return "ps_fx_schlag"


func _tick_particles(delta: float) -> void:
	var keep: Array = []
	for p: Dictionary in particles:
		if p.has("delay") and float(p["delay"]) > 0.0:
			p["delay"] = float(p["delay"]) - delta
			keep.append(p)
			continue
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			continue
		p["p"] = (p["p"] as Vector2) + (p["v"] as Vector2) * delta
		if p.has("target") and (p["p"] as Vector2).distance_to(p["target"]) < 10.0:
			p["v"] = Vector2(randf_range(-60, 60), randf_range(-60, 60))
			p.erase("target")
		keep.append(p)
	particles = keep


func _cry(m: PSMon) -> void:
	var n := PSSpecies.number(m.sp)
	var base := 1 + n % 6
	var pitch := 0.75 + float((n * 37) % 50) / 100.0
	if int(m.data()["st"]) >= 2:
		pitch *= 0.85
	snd_pitch("ps_ruf_%d" % base, pitch)


static func snd_pitch(name: String, pitch: float) -> void:
	StonehubSound.play(name, -2.0, pitch)


func _throw_duration() -> float:
	var sh := int(cur["shakes"])
	if sh < 0:
		return 0.7
	return 0.55 + 0.35 + 0.55 * maxi(sh, 0) + 0.45


func _throw_step(tt: float) -> void:
	var sh := int(stone["shakes"])
	if sh < 0:
		return
	if tt > 0.55 and not stone.has("in"):
		stone["in"] = true
		flash = 0.5
		snd("ps_bann")
	if tt > 0.55:
		scl[1] = maxf(0.0, 1.0 - (tt - 0.55) / 0.3)
	var wob_start := 0.9
	var k := int((tt - wob_start) / 0.55)
	if tt > wob_start and k < sh and not stone.has("w%d" % k):
		stone["w%d" % k] = true
		snd("ps_wackel")


func _throw_end() -> void:
	if int(stone["shakes"]) < 0:
		stone = {}
		return
	if bool(stone["caught"]):
		snd("ps_gefangen")
		for k in 8:
			particles.append({"p": PSArtBattle.ENEMY_PLAT + Vector2(0, -6), "v": Vector2(cos(k * TAU / 8), sin(k * TAU / 8)) * 50.0,
				"life": 0.5, "c": PSUI.GOLD, "kind": "star"})
		stone["done"] = true
	else:
		snd("ps_appear")
		scl[1] = 1.0
		stone = {}


# --- Zeichnen ------------------------------------------------------------------------------------------------

func _draw() -> void:
	if battle == null:
		return
	draw_texture(PSArtBattle.background(bg, night), Vector2.ZERO)
	draw_rect(Rect2(0, 148, 320, 52), Color8(16, 22, 18))
	for s in [1, 0]:
		_draw_mon(s)
	_draw_stone()
	for p: Dictionary in particles:
		if p.has("delay") and float(p["delay"]) > 0.0:
			continue
		var c: Color = p["c"]
		var pp: Vector2 = (p["p"] as Vector2).floor()
		match String(p["kind"]):
			"arrow":
				PSUI.arrow(self, pp, bool(p["up"]), c)
			"star":
				draw_rect(Rect2(pp - Vector2(1, 1), Vector2(3, 3)), c)
			_:
				draw_rect(Rect2(pp, Vector2(2, 2)), c)
	if flash > 0.0:
		draw_rect(Rect2(0, 0, 320, 148), Color(1, 1, 1, flash * 0.6))
	_draw_hud()
	_draw_box()
	if state == "intro":
		var k := clampf(intro_t / 0.5, 0.0, 1.0)
		draw_rect(Rect2(0, 0, 320, 100 * (1.0 - k)), Color8(8, 8, 10))
		draw_rect(Rect2(0, 100 + 100 * k, 320, 100 * (1.0 - k)), Color8(8, 8, 10))


func _draw_mon(side: int) -> void:
	if not vis[side] or shown[side] < 0:
		return
	if blink[side] > 0.0 and int(blink[side] * 20.0) % 2 == 0:
		return
	var m: PSMon = battle.teams[side][shown[side]]
	var tex := PSArtMons.ancient(m.sp) if m.ancient else PSArtMons.sprite(m.sp)
	var base := PSArtBattle.ENEMY_PLAT if side == 1 else PSArtBattle.PLAYER_PLAT
	var bob := 0.0
	if state == "command" or state == "moves":
		bob = roundf(sin(anim * 3.0 + side) * 0.8)
	var s := scl[side]
	var sz := Vector2(64, 64) * s
	var pos := base + Vector2(-sz.x / 2.0, -sz.y + 6 + bob) + off[side]
	if m.status == "schlaf" and side == 1:
		bob = 0.0
	var col := Color(1, 1, 1, alpha[side])
	if m.ancient:
		col = Color(1, 1, 1, alpha[side] * (0.82 + 0.1 * sin(anim * 2.0)))
	if side == 0:
		draw_texture_rect(tex, Rect2(pos, Vector2(-sz.x, sz.y)), false, col)
	else:
		draw_texture_rect(tex, Rect2(pos, sz), false, col)
	if rhythm_pop[side] > 0.0:
		var ip := Vector2(base.x - 4, roundf(pos.y + PSArtMons.top(m.sp) * s) - 13)
		PSUI.panel(self, Rect2(ip - Vector2(4, 3), Vector2(18, 14)), PSUI.PANEL)
		PSUI.phase_icon(self, ip, battle.phase)
		PSUI.arrow(self, ip + Vector2(9, 1), rhythm_mode[side] == "gut", PSUI.GOLD if rhythm_mode[side] == "gut" else PSUI.BLUE)


func _draw_stone() -> void:
	if stone.is_empty():
		return
	var tt := float(stone["t"])
	var target := PSArtBattle.ENEMY_PLAT + Vector2(0, -8)
	var p: Vector2
	if tt < 0.55 and not stone.get("done", false):
		var k := tt / 0.55
		var a := Vector2(40, 170)
		p = a.lerp(target, k) + Vector2(0, -sin(k * PI) * 60.0)
	else:
		p = target
		var wob := 0.0
		if tt > 0.9:
			var ph := fmod(tt - 0.9, 0.55)
			if ph < 0.25:
				wob = sin(ph / 0.25 * TAU) * 2.0
		p += Vector2(wob, 0)
	draw_rect(Rect2(p - Vector2(4, 4), Vector2(9, 9)), Color8(150, 140, 130))
	draw_rect(Rect2(p - Vector2(3, 5), Vector2(7, 1)), Color8(200, 190, 176))
	draw_rect(Rect2(p - Vector2(2, 1), Vector2(5, 1)), Color8(160, 60, 40))
	draw_rect(Rect2(p - Vector2(5, -5), Vector2(11, 1)), Color(0, 0, 0, 0.3))


func _draw_hud() -> void:
	# Gegner oben links
	if shown[1] >= 0 and (vis[1] or state == "end"):
		var e: PSMon = battle.teams[1][shown[1]]
		var r := Rect2(6, 8, 134, 32)
		PSUI.panel(self, r)
		PSUI.text(self, r.position + Vector2(6, 4), e.name(), PSUI.TEXT)
		PSUI.text(self, r.position + Vector2(r.size.x - 6, 4), "Lv.%d" % disp_level[1], PSUI.DIM, PSText.Align.RIGHT)
		if battle.kind == "wild" and battle.game_caught(e.sp):
			draw_rect(Rect2(r.position + Vector2(r.size.x - 44, 6), Vector2(5, 5)), Color8(200, 70, 60))
		PSUI.hp_bar(self, r.position + Vector2(6, 18), 92, disp_hp[1] / maxf(disp_max[1], 1.0))
		PSUI.status_badge(self, r.position + Vector2(104, 16), disp_status[1])
		if rhythm_mode[1] != "":
			PSUI.phase_icon(self, r.position + Vector2(r.size.x + 3, 4), battle.phase)
			PSUI.arrow(self, r.position + Vector2(r.size.x + 4, 13), rhythm_mode[1] == "gut", PSUI.GOLD if rhythm_mode[1] == "gut" else PSUI.BLUE)
	# Eigenes Wesen rechts
	if shown[0] >= 0 and vis[0]:
		var m: PSMon = battle.teams[0][shown[0]]
		var r2 := Rect2(178, 100, 136, 42)
		PSUI.panel(self, r2)
		PSUI.text(self, r2.position + Vector2(6, 4), m.name(), PSUI.TEXT)
		PSUI.text(self, r2.position + Vector2(r2.size.x - 6, 4), "Lv.%d" % disp_level[0], PSUI.DIM, PSText.Align.RIGHT)
		PSUI.hp_bar(self, r2.position + Vector2(6, 17), 92, disp_hp[0] / maxf(disp_max[0], 1.0))
		PSUI.status_badge(self, r2.position + Vector2(104, 15), disp_status[0])
		PSUI.text(self, r2.position + Vector2(98, 25), "%d/%d" % [int(round(disp_hp[0])), disp_max[0]], PSUI.TEXT, PSText.Align.RIGHT)
		PSUI.bar(self, Rect2(r2.position + Vector2(6, 36), Vector2(124, 3)), disp_exp, Color8(110, 170, 250))
		if rhythm_mode[0] != "":
			PSUI.phase_icon(self, r2.position + Vector2(-11, 4), battle.phase)
			PSUI.arrow(self, r2.position + Vector2(-10, 13), rhythm_mode[0] == "gut", PSUI.GOLD if rhythm_mode[0] == "gut" else PSUI.BLUE)
	if not level_box.is_empty():
		var lb := Rect2(196, 30, 118, 66)
		PSUI.panel(self, lb, PSUI.PANEL_LIGHT)
		var old: Dictionary = level_box["old"]
		var nw: Dictionary = level_box["new"]
		var keys := ["lp", "kraft", "haerte", "essenz", "wille", "tempo"]
		for i in 6:
			var k: String = keys[i]
			var y := lb.position.y + 4 + i * 10
			PSUI.text(self, Vector2(lb.position.x + 6, y), String(PSDefs.STAT_NAMES[k]), PSUI.DIM)
			PSUI.text(self, Vector2(lb.position.x + 82, y), str(int(nw[k])), PSUI.TEXT, PSText.Align.RIGHT)
			PSUI.text(self, Vector2(lb.position.x + 112, y), "+%d" % (int(nw[k]) - int(old[k])), PSUI.ACCENT, PSText.Align.RIGHT)


func _draw_box() -> void:
	PSUI.panel(self, BOX)
	match state:
		"command":
			PSUI.text(self, BOX.position + Vector2(8, 6), msg)
			var r := Rect2(196, 150, 118, 44)
			PSUI.panel(self, r, PSUI.PANEL_LIGHT)
			for i in 4:
				var p := r.position + Vector2(14 + (i % 2) * 54, 8 + (i / 2) * 18)
				if i == cmd_sel:
					PSUI.highlight(self, Rect2(p.x - 10, p.y - 2, 52, 13))
					PSUI.text_plain(self, p - Vector2(8, 0), "▶", PSUI.ACCENT)
				PSUI.text(self, p, CMDS[i], PSUI.TEXT if i == cmd_sel else PSUI.DIM)
		"moves":
			var m := battle.mon(0)
			for i in 4:
				var p2 := BOX.position + Vector2(14 + (i % 2) * 104, 8 + (i / 2) * 19)
				if i >= m.moves.size():
					PSUI.text(self, p2, "–", PSUI.DIM)
					continue
				var md := PSMoves.get_move(m.moves[i])
				if i == move_sel:
					PSUI.highlight(self, Rect2(p2.x - 10, p2.y - 3, 100, 15))
				draw_rect(Rect2(p2.x - 7, p2.y, 3, 9), PSDefs.TYPE_COLORS.get(md["t"], Color.GRAY))
				PSUI.text(self, p2, String(md["n"]), PSUI.TEXT if i == move_sel else PSUI.DIM)
			if move_sel < m.moves.size():
				var md2 := PSMoves.get_move(m.moves[move_sel])
				var ix := BOX.position.x + 216
				PSUI.type_badge(self, Vector2(ix, BOX.position.y + 5), String(md2["t"]), 40)
				var cat: String = {"K": "Körper", "E": "Element", "S": "Status"}[String(md2["c"])]
				PSUI.text(self, Vector2(ix + 44, BOX.position.y + 6), cat, PSUI.DIM)
				var ppc := PSUI.TEXT if m.pp[move_sel] > 0 else PSUI.RED
				PSUI.text(self, Vector2(ix, BOX.position.y + 20), "AE %d/%d" % [m.pp[move_sel], m.max_pp(move_sel)], ppc)
				var pw := "–" if int(md2["p"]) <= 1 else str(int(md2["p"]))
				PSUI.text(self, Vector2(ix, BOX.position.y + 32), "Stärke " + pw, PSUI.DIM)
		"learn":
			PSUI.text(self, BOX.position + Vector2(8, 5), "", PSUI.TEXT)
			var lines := PSFont.wrap(msg, 200)
			for i in mini(lines.size(), 3):
				PSUI.text(self, BOX.position + Vector2(8, 5 + i * 13), lines[i])
			if learn["step"] == "ask":
				var r3 := Rect2(260, 102, 54, 40)
				PSUI.panel(self, r3)
				for i in 2:
					var p3 := r3.position + Vector2(16, 7 + i * 14)
					if int(learn["sel"]) == i:
						PSUI.highlight(self, Rect2(r3.position.x + 3, p3.y - 2, 48, 12))
						PSUI.text_plain(self, p3 - Vector2(9, 0), "▶", PSUI.ACCENT)
					PSUI.text(self, p3, ["Ja", "Nein"][i])
			else:
				var m3: PSMon = battle.teams[0][int(learn["idx"])]
				var r4 := Rect2(150, 30, 164, 112)
				PSUI.panel(self, r4)
				PSUI.text(self, r4.position + Vector2(8, 4), "Welche Attacke vergessen?", PSUI.ACCENT)
				for i in 5:
					var mid: String = m3.moves[i] if i < 4 else String(learn["move"])
					var p4 := r4.position + Vector2(16, 20 + i * 15 + (4 if i == 4 else 0))
					if int(learn["sel"]) == i:
						PSUI.highlight(self, Rect2(r4.position.x + 3, p4.y - 2, r4.size.x - 6, 13))
					var md3 := PSMoves.get_move(mid)
					draw_rect(Rect2(p4.x - 7, p4.y, 3, 9), PSDefs.TYPE_COLORS.get(md3["t"], Color.GRAY))
					PSUI.text(self, p4, String(md3["n"]) + (" (neu)" if i == 4 else ""), PSUI.TEXT if int(learn["sel"]) == i else PSUI.DIM)
					PSUI.text(self, p4 + Vector2(r4.size.x - 26, 0), "–" if int(md3["p"]) <= 1 else str(int(md3["p"])), PSUI.DIM, PSText.Align.RIGHT)
		_:
			var shown_txt := msg.substr(0, int(msg_shown))
			var lines2 := PSFont.wrap(shown_txt, int(BOX.size.x) - 16)
			for i in mini(lines2.size(), 3):
				PSUI.text(self, BOX.position + Vector2(8, 5 + i * 13), lines2[i])
