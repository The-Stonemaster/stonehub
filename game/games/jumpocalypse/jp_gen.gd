class_name JPGen
extends RefCounted
## Erzeugt die endlose Wolkenkratzer-Wand Reihe für Reihe nach oben (nur aus dem eigenen Zufall → gleiche
## Saat, gleiche Welt, egal wie gespielt wird).
##
## Jede Reihe hat genau eine **Hauptplattform** (der garantiert erreichbare Weg) und 0–2 Nebenplattformen.
## Abstände des Hauptwegs (aus den Sprungwerten in JPDefs abgeleitet, mit Reserve):
##   Steigung 30–52 px (Laufsprung erreicht ca. 62 px), waagerechte Lücke höchstens 40 + (52 − Steigung) px.
##   Ab 400 m gelegentlich „Sprintsprünge“ mit 54–58 px Steigung (mit Anlauf ca. 75 px).
## Nebenplattformen tragen Versorgungskisten, Matratzen und zusätzliche Kronkorken.

const D = preload("res://games/jumpocalypse/jp_defs.gd")
const T := 16

var run: JPRun
var rng := RandomNumberGenerator.new()
var gen_y := 0.0           ## Oberkante der zuletzt erzeugten Reihe
var path_cx := 0.0         ## Mitte der letzten Hauptplattform
var path_w := 0.0
var last_type := D.Plat.GROUND
var rows := 0
var pending_crate := {}    ## Kiste aus der letzten Reihe – erst gesetzt, wenn die neue Reihe sie nicht verdeckt
var deferred: Array[Dictionary] = []   ## Kisten, die auf die Reihen darüber warten
var last_main := {}
var anchor_y := 0.0        ## letzte feste Hauptplattform (nicht Bröckelbalkon)
var anchor_cx := 0.0
var anchor_w := 0.0


func setup(r: JPRun, seed_value: int) -> void:
	run = r
	rng.seed = seed_value
	gen_y = 0.0
	path_cx = D.WORLD_W * 0.5
	path_w = float(D.PLAY_R - D.PLAY_L)
	last_type = D.Plat.GROUND
	rows = 0
	pending_crate = {}
	deferred = []
	last_main = {}
	anchor_y = 0.0
	anchor_cx = path_cx
	anchor_w = path_w


## Erzeugt Reihen, bis die oberste über y_limit liegt.
func generate_until(y_limit: float) -> void:
	while gen_y > y_limit:
		_make_row()


func _make_row() -> void:
	var m := -gen_y / T
	var d := D.difficulty(m)
	var type := _pick_main_type(m)
	if type == D.Plat.CRUMBLE and last_type == D.Plat.CRUMBLE:
		type = D.Plat.STEEL
	# Nach einem Bröckelbalkon richtet sich die Reihe nach der letzten festen Hauptplattform („Anker“):
	# stürzt der Balkon ein, bleibt der Weg trotzdem erreichbar.
	var base_y := gen_y
	var base_cx := path_cx
	var base_w := path_w
	if last_type == D.Plat.CRUMBLE:
		base_y = anchor_y
		base_cx = anchor_cx
		base_w = anchor_w
	var rise_min := lerpf(30.0, 38.0, d)
	var rise_max := lerpf(44.0, 52.0, clampf(m / 300.0, 0.0, 1.0))
	if rows < 2:
		rise_max = 40.0
	if last_type == D.Plat.SCAFFOLD:
		rise_max = minf(rise_max, 40.0)   # Gerüst sinkt beim Draufstehen – Reserve für den nächsten Sprung
	var rise := float(rng.randi_range(int(rise_min), int(rise_max)))
	var gap_allow := clampf(40.0 + (52.0 - rise), 34.0, 64.0)
	if type == D.Plat.CRUMBLE:
		rise = float(rng.randi_range(18, 28))
		gap_allow = 40.0
	elif m >= 400.0 and _is_static(last_type) and path_w >= 48.0 and rng.randf() < 0.15:
		# Sprintsprung nur von festem Boden mit Platz zum Anlaufen
		rise = float(rng.randi_range(54, 58))
		gap_allow = 40.0
	var y := base_y - rise
	if last_type == D.Plat.CRUMBLE:
		y = minf(y, gen_y - 16.0)
		rise = base_y - y
		gap_allow = clampf(40.0 + (52.0 - rise), 30.0, 64.0)

	# --- Hauptplattform
	var wmin := int(roundf(lerpf(3.0, 2.0, d)))
	var wmax := int(roundf(lerpf(6.0, 3.0, d)))
	var w_tiles := rng.randi_range(wmin, maxi(wmin, wmax))
	if type == D.Plat.HOOK or type == D.Plat.LIFT:
		w_tiles = 3
	var w := float(w_tiles * T)
	var lo := float(D.PLAY_L) + w * 0.5
	var hi := float(D.PLAY_R) - w * 0.5
	var reach := (base_w + w) * 0.5 + gap_allow
	var near := maxf(0.0, (base_w + w) * 0.5 - minf(base_w, w) * 0.8)
	var dist := rng.randf_range(near, reach)
	var dir := -1.0 if rng.randf() < 0.5 else 1.0
	# zur Mitte hin bevorzugen, wenn es an einer Wand eng wird
	if base_cx - dist < lo:
		dir = 1.0
	elif base_cx + dist > hi:
		dir = -1.0
	var cx := clampf(base_cx + dir * dist, lo, hi)
	if last_type == D.Plat.GROUND:
		cx = rng.randf_range(lo, hi)   # die Straße ist überall
	cx = roundf(cx)
	var main := run.add_platform(type, cx - w * 0.5, y, w, true)
	_setup_moving(main, m)
	_decorate(main, m, true)

	# --- Nebenplattformen
	var extras := 0
	var r := rng.randf()
	if r < lerpf(0.35, 0.15, d):
		extras = 2
	elif r < lerpf(0.85, 0.6, d):
		extras = 1
	var placed: Array[Dictionary] = [main]
	for i in extras:
		var ew := float(rng.randi_range(2, 4) * T)
		for attempt in 8:
			var ex := roundf(rng.randf_range(float(D.PLAY_L), float(D.PLAY_R) - ew))
			var ey := y + float(rng.randi_range(-6, 6))
			if _free(placed, ex, ew, ey):
				var et := _pick_extra_type(m)
				var p := run.add_platform(et, ex, ey, ew, false)
				_setup_moving(p, m)
				_decorate(p, m, false)
				placed.append(p)
				break

	# --- Kiste aus der vorigen Reihe prüfen (darf keine neue Plattform verdecken, nicht im Hauptweg liegen)
	if not pending_crate.is_empty():
		var cr := Rect2(pending_crate["x"] - 4.0, pending_crate["y"] - 4.0, T + 8.0, T + 8.0)
		var ok := true
		for p: Dictionary in placed:
			if Rect2(p["x"], p["y"] - 20.0, p["w"], 28.0).intersects(cr):
				ok = false
		var a := minf(base_cx, cx) - 16.0
		var b := maxf(base_cx, cx) + 16.0
		if cr.position.x < b and cr.end.x > a:
			ok = false
		if ok:
			deferred.append(pending_crate)
		pending_crate = {}
	# zurückgestellte Kisten: setzen, sobald alle Reihen in ihrer Höhe stehen und keine Plattform verdeckt wird
	var still: Array[Dictionary] = []
	for dc: Dictionary in deferred:
		if y > dc["y"] - 40.0:
			still.append(dc)
			continue
		var r2 := Rect2(dc["x"] - 4.0, dc["y"] - 4.0, T + 8.0, T + 8.0)
		var free := true
		for p: Dictionary in run.platforms:
			if absf(p["base_y"] - dc["y"]) > 90.0:
				continue
			var ext: float = p["range"] if p["type"] == D.Plat.HOOK else 0.0
			var ext_y: float = p["range"] if p["type"] == D.Plat.LIFT else 0.0
			if Rect2(p["base_x"] - ext, p["base_y"] - 20.0 - ext_y, p["w"] + ext * 2.0, 28.0 + ext_y * 2.0).intersects(r2):
				free = false
				break
		if free:
			run.add_crate(dc["x"], dc["y"], dc["item"])
	deferred = still
	for p: Dictionary in placed:
		if not p["main"] and pending_crate.is_empty() and _is_static(p["type"]) and m > 15.0 and rng.randf() < 0.1:
			var crx := roundf(p["x"] + p["w"] * 0.5 - T * 0.5)
			pending_crate = {"x": crx, "y": p["y"] - 44.0 - T, "item": _pick_loot()}

	path_cx = cx
	path_w = w
	if type != D.Plat.CRUMBLE:
		anchor_y = y
		anchor_cx = cx
		anchor_w = w
	last_type = type
	last_main = main
	gen_y = y
	rows += 1


func _free(placed: Array[Dictionary], x: float, w: float, y: float) -> bool:
	for p: Dictionary in placed:
		var span := 24.0 if p["type"] == D.Plat.HOOK else 16.0
		if x < p["x"] + p["w"] + span and x + w > p["x"] - span and absf(y - p["y"]) < 30.0:
			return false
	return true


func _is_static(t: int) -> bool:
	return t == D.Plat.STEEL or t == D.Plat.BALCONY


func _pick_main_type(m: float) -> int:
	var tricky := clampf((m - 60.0) / 700.0, 0.0, 0.5)
	if rng.randf() >= tricky:
		return D.Plat.STEEL if rng.randf() < 0.55 else D.Plat.BALCONY
	return _pick_tricky(m)


func _pick_extra_type(m: float) -> int:
	if rng.randf() < 0.6:
		return D.Plat.STEEL if rng.randf() < 0.5 else D.Plat.BALCONY
	return _pick_tricky(m)


func _pick_tricky(m: float) -> int:
	var opts: Array[int] = []
	if m >= 60.0:
		opts.append_array([D.Plat.CRUMBLE, D.Plat.CRUMBLE, D.Plat.HOOK])
	if m >= 150.0:
		opts.append_array([D.Plat.VINE, D.Plat.VINE, D.Plat.SCAFFOLD, D.Plat.LIFT])
	if opts.is_empty():
		return D.Plat.STEEL
	return opts[rng.randi_range(0, opts.size() - 1)]


func _setup_moving(p: Dictionary, m: float) -> void:
	var d := D.difficulty(m)
	match int(p["type"]):
		D.Plat.HOOK:
			p["range"] = float(rng.randi_range(36, 64))
			p["speed"] = rng.randf_range(0.7, 1.0) * lerpf(1.0, 1.5, d)   # rad/s
			p["phase"] = rng.randf_range(0.0, TAU)
			# Ausschlag innerhalb der Wände halten
			var cx: float = p["base_x"] + p["w"] * 0.5
			var room := minf(cx - p["w"] * 0.5 - D.PLAY_L, D.PLAY_R - (cx + p["w"] * 0.5))
			p["range"] = clampf(p["range"], 0.0, maxf(room, 0.0))
		D.Plat.LIFT:
			p["range"] = float(rng.randi_range(24, 34))
			p["speed"] = rng.randf_range(1.5, 2.1)
			p["phase"] = rng.randf_range(0.0, TAU)
		D.Plat.VINE:
			p["phase"] = rng.randf_range(0.0, D.VINE_ON + D.VINE_WARN + D.VINE_OFF + D.VINE_GROW)


## Kronkorken, Gegner, Matratzen, Dosen auf einer Plattform.
func _decorate(p: Dictionary, m: float, main: bool) -> void:
	var d := D.difficulty(m)
	var tiles := int(p["w"] / T)
	var static_p := _is_static(p["type"])
	var has_foe := false
	# Gegner
	if static_p and m > 25.0:
		if tiles >= 4 and m >= 120.0 and rng.randf() < lerpf(0.08, 0.2, d):
			var left := rng.randf() < 0.5
			var tx: float = p["x"] + 2.0 if left else p["x"] + p["w"] - 14.0
			run.add_foe(D.Foe.THORN, tx, p["y"], p)
			has_foe = true
		elif tiles >= (4 if main else 3) and rng.randf() < lerpf(0.12, 0.3, d):
			run.add_foe(D.Foe.MUTANT, p["x"] + rng.randf_range(2.0, p["w"] - 14.0), p["y"], p)
			has_foe = true
	# Matratze (nur Nebenplattformen)
	if not main and static_p and not has_foe and tiles >= 3 and m > 30.0 and rng.randf() < 0.07:
		run.add_spring(p, rng.randf_range(4.0, p["w"] - 20.0))
		return
	# Kronkorken im Bogen
	if rng.randf() < 0.35:
		var n := rng.randi_range(3, 5)
		var cx: float = p["x"] + p["w"] * 0.5
		for i in n:
			var k := (float(i) / maxf(n - 1, 1)) * 2.0 - 1.0
			run.add_pickup(D.Item.CAP, cx + k * 22.0, p["y"] - 18.0 - (1.0 - k * k) * 14.0)
	elif not main and m > 50.0 and rng.randf() < 0.04:
		run.add_pickup(D.Item.CAN, p["x"] + p["w"] * 0.5, p["y"] - 14.0)


func _pick_loot() -> int:
	var total := 0
	for e: Array in D.CRATE_LOOT:
		total += int(e[1])
	var r := rng.randi_range(0, total - 1)
	for e: Array in D.CRATE_LOOT:
		r -= int(e[1])
		if r < 0:
			return int(e[0])
	return D.Item.CAP
