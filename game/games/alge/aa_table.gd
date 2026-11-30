class_name AATable
extends Control
## Gewinntabelle (Y): Symbole mit Wert und Chance, Muster mit Faktor und Form, Glück und Aufkleber –
## jeweils mit den Werten der ausgerüsteten Glücksbringer.

var run: AARun
var active := false
var _opened := -1


func setup(p_run: AARun) -> void:
	run = p_run
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open() -> void:
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	queue_redraw()


func close() -> void:
	active = false
	visible = false


func wants_close() -> bool:
	if not active or Engine.get_process_frames() == _opened:
		return false
	return Input.is_action_just_pressed("sh_back") or Input.is_action_just_pressed("aa_table") \
		or Input.is_action_just_pressed("sh_accept")


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, 1280, 800), Color(0.01, 0.02, 0.02, 0.72))
	var p := Rect2(70, 40, 1140, 720)
	draw_style_box(AAUi.box(Color(0.03, 0.06, 0.05, 0.96), AAUi.ACCENT, 14), p)
	draw_string(font, Vector2(100, 92), "Gewinntabelle", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, AAUi.TEXT)
	draw_string(font, Vector2(420, 90), "Gewinn = Symbolwert × Musterfaktor × Einsatz", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, AAUi.DIM)
	var mods := run.mods()
	var w := AAMachine.weights(mods)
	var total := 0
	for v in w:
		total += v
	# Symbole
	draw_string(font, Vector2(100, 136), "SYMBOLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.ACCENT)
	draw_string(font, Vector2(330, 136), "Wert", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.DIM)
	draw_string(font, Vector2(450, 136), "Chance", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.DIM)
	for s in AASym.COUNT:
		var y := 150.0 + s * 52.0
		draw_texture_rect(AATex.symbol_texture(s), Rect2(100, y, 44, 44), false)
		draw_string(font, Vector2(160, y + 30), AASym.NAMES[s], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, AAUi.TEXT)
		var val := AAMachine.symbol_value(mods, s)
		var bonus := val - int(AASym.VALUE[s])
		draw_string(font, Vector2(330, y + 30), str(val), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, AAUi.COIN)
		if bonus != 0:
			draw_string(font, Vector2(372, y + 30), "(%+d)" % bonus, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.GOOD)
		var pct := 100.0 * w[s] / maxf(1.0, total)
		var base_pct := float(AASym.WEIGHT[s])
		draw_string(font, Vector2(450, y + 30), "%.1f %%" % pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
			AAUi.GOOD if pct > base_pct + 0.05 else (AAUi.BAD if pct < base_pct - 0.05 else AAUi.TEXT))
	# Muster
	draw_string(font, Vector2(640, 136), "MUSTER", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.ACCENT)
	draw_string(font, Vector2(1080, 136), "Faktor", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.DIM)
	for i in AASym.PATTERN_ORDER.size():
		var pid: String = AASym.PATTERN_ORDER[i]
		var y := 150.0 + i * 52.0
		_draw_shape(Vector2(640, y + 6), _example(pid))
		draw_string(font, Vector2(730, y + 24), AASym.pattern_name(pid), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, AAUi.TEXT)
		draw_string(font, Vector2(730, y + 44), str(AASym.PATTERNS[pid]["info"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, AAUi.DIM)
		var f := AAMachine.pattern_factor(mods, pid)
		var fb := f - AASym.base_factor(pid)
		draw_string(font, Vector2(1080, y + 30), "× %d" % f, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, AAUi.COIN)
		if fb != 0:
			draw_string(font, Vector2(1140, y + 30), "(%+d)" % fb, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.GOOD)
	# Glück und Aufkleber
	var y0 := 590.0
	draw_line(Vector2(100, y0 - 14), Vector2(1180, y0 - 14), Color(1, 1, 1, 0.12), 1.0)
	var luck := int(mods["glueck"])
	var spark := minf(100.0, AAMachine.SPARK_PCT * float(mods["funken"]))
	draw_string(font, Vector2(100, y0 + 10), "GLÜCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.ACCENT)
	draw_string(font, Vector2(220, y0 + 10), "Ab 3 Glück erzwingt der Automat eine Form aus einem Symbol:",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.TEXT)
	draw_string(font, Vector2(220, y0 + 34), "3 Dreier, Säule oder Schräge · 4 Vierer · 5 Fünfer oder Zickzack · 7 Kreuz · 11 Auge · 15 Jackpot",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.TEXT)
	var luck_line := "Glück je Spin: %d · Funkenflug (+3 oder +4): %s %%" % [luck, _pct(spark)]
	for lc: Array in mods["glueck_chance"]:
		luck_line += " · %d %% Chance auf +%d" % [lc[0], lc[1]]
	draw_string(font, Vector2(220, y0 + 58), luck_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.NEON[3])
	draw_string(font, Vector2(100, y0 + 94), "AUFKLEBER", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.ACCENT)
	draw_string(font, Vector2(220, y0 + 94), "Golden (%s %% je Feld): verdoppelt jedes Muster, in dem es liegt · Ticket (%s %%): +1 Ticket im Muster" %
		[_pct(AAMachine.sticker_pct(mods, AASym.MOD_GOLD)), _pct(AAMachine.sticker_pct(mods, AASym.MOD_TICKET))],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.TEXT)
	draw_string(font, Vector2(100, y0 + 128), "Runde: 7 Spins für 10 × Einsatz · Rundenende: 1 Ticket + √(Gewinn ÷ 10 Einsätze) · Jackpot: +5 Tickets",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.DIM)
	var hint := "B  Schließen"
	draw_string(font, Vector2(1180 - font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 92), hint,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AAUi.DIM)


static func _pct(v: float) -> String:
	return ("%d" % int(v)) if is_equal_approx(v, round(v)) else ("%.1f" % v)


static func _example(pid: String) -> Array:
	match pid:
		"dreier":
			return [5, 6, 7]
		"vierer":
			return [5, 6, 7, 8]
		"fuenfer":
			return [5, 6, 7, 8, 9]
		"saeule":
			return [2, 7, 12]
		"schraege":
			return [1, 7, 13]
		"zickzack":
			return AASym.SHAPE_V
		"auge":
			return AASym.SHAPE_EYE
	var all := []
	for i in AASym.CELLS:
		all.append(i)
	return all


func _draw_shape(pos: Vector2, cells: Array) -> void:
	var s := 12.0
	for c in AASym.CELLS:
		var r := Rect2(pos + Vector2((c % 5) * (s + 2), (c / 5) * (s + 2)), Vector2(s, s))
		draw_rect(r, AAUi.NEON[0] if cells.has(c) else Color(1, 1, 1, 0.12))
