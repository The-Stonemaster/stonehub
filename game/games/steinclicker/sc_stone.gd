class_name SCStone
extends Control
## Der große Stein links: federt beim Klopfen, Splitter fliegen, „+12“ steigt auf. Um ihn herum klopfen
## die gekauften Meißel (bis zu 60 sichtbar, in zwei Ringen). Wird jedes Bild neu gezeichnet.

const CENTER := Vector2(220, 420)
const RADIUS := 138.0
const MAX_CHIPS := 90
const MAX_FLOATS := 24
const MAX_CHISELS := 60
const CHIP_COLORS: Array[Color] = [Color8(150, 158, 172), Color8(110, 118, 132), Color8(190, 196, 206), Color8(90, 96, 108)]

var center := CENTER
var radius := RADIUS
var game: SCGame
var focused := false
var font: Font

var _squash := 0.0         ## Federweg des Klopfens (0 = Ruhe)
var _squash_v := 0.0
var _shine := -1.0
var _shine_wait := 3.0
var _t := 0.0
var _chips: Array[Dictionary] = []     ## {p, v, r, life, col, rot}
var _floats: Array[Dictionary] = []    ## {p, text, life, gold}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font
	_rng.seed = 99


## Liegt der Punkt auf dem Stein? (etwas großzügiger als die Grafik, für Finger)
func hit(p: Vector2) -> bool:
	var d := (p - center) / Vector2(radius * 1.12, radius * 0.95)
	return d.length() <= 1.05


## Klopfen: Federn, Splitter, aufsteigende Zahl. at = Trefferpunkt (sonst zufällig auf dem Stein).
func knock(amount: float, at := Vector2.INF, gold := false) -> void:
	_squash_v -= 9.0
	if at == Vector2.INF:
		at = center + Vector2(_rng.randf_range(-70, 70), _rng.randf_range(-80, 30))
	for i in 5:
		if _chips.size() >= MAX_CHIPS:
			_chips.pop_front()
		var a := _rng.randf_range(-PI * 0.95, -PI * 0.05)
		_chips.append({"p": at, "v": Vector2.from_angle(a) * _rng.randf_range(160, 380), "r": _rng.randf_range(3.0, 7.0),
			"life": _rng.randf_range(0.6, 1.0), "col": CHIP_COLORS[_rng.randi() % CHIP_COLORS.size()],
			"rot": _rng.randf() * TAU})
	if _floats.size() >= MAX_FLOATS:
		_floats.pop_front()
	_floats.append({"p": at + Vector2(_rng.randf_range(-12, 12), -10), "text": "+" + SCDefs.fmt(amount, 1),
		"life": 1.0, "gold": gold})


## Großer Splitterregen (z. B. beim Glücksfund)
func burst(count: int, col := Color8(255, 205, 80)) -> void:
	for i in count:
		if _chips.size() >= MAX_CHIPS:
			_chips.pop_front()
		var a := _rng.randf() * TAU
		_chips.append({"p": center, "v": Vector2.from_angle(a) * _rng.randf_range(200, 520), "r": _rng.randf_range(3.0, 8.0),
			"life": _rng.randf_range(0.8, 1.3), "col": col, "rot": _rng.randf() * TAU})


func clear_effects() -> void:
	_chips.clear()
	_floats.clear()
	_squash = 0.0
	_squash_v = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	# Feder: zurück in die Ruhelage
	_squash_v += (-_squash * 260.0 - _squash_v * 16.0) * delta
	_squash += _squash_v * delta
	_squash = clampf(_squash, -0.16, 0.16)
	if _shine < 0.0:
		_shine_wait -= delta
		if _shine_wait <= 0.0:
			_shine = 0.0
	else:
		_shine += delta * 0.9
		if _shine > 1.0:
			_shine = -1.0
			_shine_wait = _rng.randf_range(4.0, 8.0)
	for i in range(_chips.size() - 1, -1, -1):
		var c := _chips[i]
		c["life"] = float(c["life"]) - delta
		if float(c["life"]) <= 0.0:
			_chips.remove_at(i)
			continue
		c["v"] = Vector2(c["v"]) + Vector2(0, 900.0 * delta)
		c["p"] = Vector2(c["p"]) + Vector2(c["v"]) * delta
		c["rot"] = float(c["rot"]) + delta * 8.0
	for i in range(_floats.size() - 1, -1, -1):
		var f := _floats[i]
		f["life"] = float(f["life"]) - delta * 0.9
		f["p"] = Vector2(f["p"]) + Vector2(0, -70.0 * delta)
		if float(f["life"]) <= 0.0:
			_floats.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var frenzy := game != null and game.has_buff("goldader")
	var click_frenzy := game != null and game.has_buff("hammerrausch")
	# Aura bei Effekten
	if frenzy or click_frenzy:
		var col := Color(1.0, 0.8, 0.25) if frenzy else Color(1.0, 0.45, 0.25)
		for i in 4:
			draw_circle(center, radius * (1.25 + i * 0.12 + 0.03 * sin(_t * 4.0 + i)), Color(col, 0.05))
	if focused:
		draw_arc(center + Vector2(0, 6), radius * 1.22, 0, TAU, 64, Color(StonehubStyle.ACCENT, 0.35 + 0.15 * sin(_t * 4.0)), 3.0, true)
	_draw_chisels(true)
	var squash := 1.0 + _squash
	var base := SCArt.STONE
	if click_frenzy:
		base = base.lerp(Color8(255, 150, 110), 0.25)
	elif frenzy:
		base = base.lerp(SCArt.GOLD, 0.2)
	SCArt.draw_stone(self, center + Vector2(0, -_squash * 40.0), radius, base, squash, _shine)
	_draw_chisels(false)
	for c in _chips:
		var p: Vector2 = c["p"]
		var r: float = c["r"]
		var a: float = c["rot"]
		var col: Color = c["col"]
		col.a = clampf(float(c["life"]) * 2.0, 0.0, 1.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a) * r, p + Vector2.from_angle(a + 2.3) * r * 0.8,
			p + Vector2.from_angle(a + 4.1) * r * 0.9]), col)
	for f in _floats:
		var a := clampf(float(f["life"]) * 1.6, 0.0, 1.0)
		var col := Color(1.0, 0.86, 0.4, a) if f["gold"] else Color(1, 1, 1, a)
		var p: Vector2 = f["p"]
		draw_string_outline(font, p + Vector2(-60, 0), str(f["text"]), HORIZONTAL_ALIGNMENT_CENTER, 120, 24, 5, Color(0, 0, 0, a * 0.7))
		draw_string(font, p + Vector2(-60, 0), str(f["text"]), HORIZONTAL_ALIGNMENT_CENTER, 120, 24, col)


## Meißel im Kreis um den Stein: hintere Hälfte vor dem Stein gezeichnet, vordere danach
func _draw_chisels(back: bool) -> void:
	if game == null or game.owned.is_empty():
		return
	var n := mini(game.owned[0], MAX_CHISELS)
	for i in n:
		var ring := 0 if i < 30 else 1
		var k := i if ring == 0 else i - 30
		var per := mini(n - ring * 30, 30)
		var a := -PI * 0.5 + TAU * k / maxf(per, 1.0) + _t * (0.08 if ring == 0 else -0.06) + ring * 0.1
		var is_back := sin(a) < -0.15
		if is_back != back:
			continue
		var rx := radius * (1.32 + ring * 0.2)
		var ry := radius * (1.10 + ring * 0.17)
		var phase := fposmod(_t * 1.3 + i * 0.37, 1.0)
		var poke := maxf(0.0, sin(phase * TAU)) * 10.0 if phase < 0.5 else 0.0
		var dir := Vector2(cos(a), sin(a))
		var p := center + Vector2(dir.x * rx, dir.y * ry) - dir * poke
		var tip := p - dir * 18.0
		var side := Vector2(-dir.y, dir.x)
		var alpha := 0.55 if back else 1.0
		draw_line(p + dir * 10.0, p, Color(Color8(170, 110, 60), alpha), 5.0)
		draw_colored_polygon(PackedVector2Array([p + side * 3.0, p - side * 3.0, tip - side * 1.0, tip + side * 1.0]),
			Color(Color8(200, 208, 222), alpha))
