class_name SFBackground
extends Node2D
## Hintergrund von Steinfall: Farbverlauf mit langsam wogenden Wellenlinien (wie im PSP-Menü)
## und ruhig aufsteigenden Lichtpunkten. Die Farben wechseln je Level mit einer weichen Überblendung.

const SIZE := Vector2(1280, 800)
const FADE := 1.4
const ORBS := 18

var _from: Dictionary = SFArt.THEMES[0]
var _to: Dictionary = SFArt.THEMES[0]
var _k := 1.0
var _t := 0.0
var _orbs: Array = []
var _waves: Array[PackedVector2Array] = []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 2611
	for i in ORBS:
		_orbs.append({
			"p": Vector2(rng.randf_range(0, SIZE.x), rng.randf_range(0, SIZE.y)),
			"r": rng.randf_range(26, 120),
			"a": rng.randf_range(0.035, 0.09),
			"v": rng.randf_range(5, 16),
			"ph": rng.randf_range(0, TAU),
		})
	for i in 3:
		_waves.append(PackedVector2Array())
		_waves[i].resize(int(SIZE.x / 16) + 2)


func set_theme(th: Dictionary, instant := false) -> void:
	if th == _to and not instant:
		return
	_from = current()
	_to = th
	_k = 1.0 if instant else 0.0
	queue_redraw()


## Aktuelle (gemischte) Farben: top, bottom, accent
func current() -> Dictionary:
	return {
		"top": _from["top"].lerp(_to["top"], _k),
		"bottom": _from["bottom"].lerp(_to["bottom"], _k),
		"accent": _from["accent"].lerp(_to["accent"], _k),
	}


func accent() -> Color:
	return _from["accent"].lerp(_to["accent"], _k)


func _process(delta: float) -> void:
	_t += delta
	if _k < 1.0:
		_k = minf(1.0, _k + delta / FADE)
	for o: Dictionary in _orbs:
		var p: Vector2 = o["p"]
		p.y -= o["v"] * delta
		p.x += sin(_t * 0.3 + o["ph"]) * 6.0 * delta
		if p.y < -o["r"]:
			p.y = SIZE.y + o["r"]
		o["p"] = p
	queue_redraw()


func _draw() -> void:
	var c := current()
	var top: Color = c["top"]
	var bottom: Color = c["bottom"]
	var acc: Color = c["accent"]
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(SIZE.x, 0), SIZE, Vector2(0, SIZE.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	# Wellen: langsam wogend, drei Linien
	for i in 3:
		var base := SIZE.y * (0.60 + i * 0.075)
		var amp := 30.0 - i * 7.0
		var phase := i * 1.7 + _t * (0.22 + i * 0.05)
		var line := _waves[i]
		for k in line.size():
			var x := k * 16.0
			line[k] = Vector2(x, base + sin(x / SIZE.x * TAU * 1.15 + phase) * amp
				+ sin(x / SIZE.x * TAU * 0.5 - phase * 0.6) * amp * 0.35)
		draw_polyline(line, Color(acc, 0.13 - i * 0.03), 2.2 - i * 0.5, true)
	var tex := SFArt.orb()
	for o: Dictionary in _orbs:
		var r: float = o["r"]
		var pulse := 0.75 + 0.25 * sin(_t * 0.5 + o["ph"])
		draw_texture_rect(tex, Rect2(o["p"] - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(acc, o["a"] * pulse))
