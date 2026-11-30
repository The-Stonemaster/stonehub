class_name AAHud
extends Control
## Anzeige im Spiel: Münzen und Tickets (oben links), Runde, Spins und Einsatz (oben rechts),
## Glücksbringer-Leiste mit Ladungen (unten), Hinweiszeile, Meldungen, Gewinn-Einblendungen und die
## Rundenübersicht.

const BAR_Y := 698.0
const SLOT := 72.0
const SLOT_GAP := 12.0
const ICON := 64.0

var run: AARun
var selected_slot := -1          ## markierter aktiver Glücksbringer (während der Runde)
var show_bar := true:
	set(v):
		show_bar = v
		redraw()
var _coins_shown := 0.0
var _coins_target := 0
var _coins_label: Label
var _tickets_label: Label
var _round_label: Label
var _stake_label: Label
var _spins_y := 0.0
var _toast: Label
var _toast_panel: Panel
var _toast_t := 0.0
var _caption: Label
var _prompt_panel: Panel
var _prompt: HBoxContainer
var _big: Label
var _big_t := 0.0
var _summary: Control
var _summary_lines: VBoxContainer
var _summary_title: Label
var _top_left: Panel
var _top_right: Panel
var _pulse := 0.0
var _ov: Control   ## zeichnet Spins und Leiste über den Panels


func setup(p_run: AARun) -> void:
	run = p_run
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_left = AAUi.panel(AAUi.BG_SOFT, Color(AAUi.COIN, 0.35), 12)
	AAUi.place(self, _top_left, Vector2(18, 14), Vector2(300, 104))
	AAUi.place(self, AAUi.label("MÜNZEN", 15, AAUi.DIM), Vector2(34, 20))
	_coins_label = AAUi.label("0", 38, AAUi.COIN, 6)
	AAUi.place(self, _coins_label, Vector2(32, 34))
	AAUi.place(self, AAUi.label("TICKETS", 15, AAUi.DIM), Vector2(34, 84))
	_tickets_label = AAUi.label("0", 22, AAUi.TICKET, 4)
	AAUi.place(self, _tickets_label, Vector2(112, 78))
	_top_right = AAUi.panel(AAUi.BG_SOFT, Color(AAUi.NEON[2], 0.35), 12)
	AAUi.place(self, _top_right, Vector2(962, 14), Vector2(300, 104))
	_round_label = AAUi.label("RUNDE 1", 22, AAUi.TEXT, 4)
	AAUi.place(self, _round_label, Vector2(980, 20))
	_stake_label = AAUi.label("Einsatz 1", 19, AAUi.NEON[3], 4)
	AAUi.place(self, _stake_label, Vector2(980, 84))
	_spins_y = 66.0
	_caption = AAUi.label("", 24, AAUi.TEXT, 8)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	AAUi.place(self, _caption, Vector2(330, 64), Vector2(620, 36))
	_toast_panel = AAUi.panel(Color(0.02, 0.03, 0.05, 0.86), Color(AAUi.ACCENT, 0.6), 18)
	AAUi.place(self, _toast_panel, Vector2(340, 16), Vector2(600, 40))
	_toast = AAUi.label("", 20, AAUi.TEXT)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	AAUi.place(self, _toast, Vector2(340, 16), Vector2(600, 40))
	_toast_panel.visible = false
	_toast.visible = false
	_prompt_panel = AAUi.panel(Color(0.02, 0.03, 0.05, 0.78), Color(1, 1, 1, 0.12), 18)
	add_child(_prompt_panel)
	_prompt = HBoxContainer.new()
	_prompt.add_theme_constant_override("separation", 22)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt)
	_big = AAUi.label("", 72, AAUi.COIN, 12)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	AAUi.place(self, _big, Vector2(240, 340), Vector2(800, 110))
	_big.pivot_offset = Vector2(400, 55)
	_big.visible = false
	_ov = Control.new()
	_ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ov.draw.connect(_draw_overlay)
	add_child(_ov)
	_build_summary()
	_coins_shown = run.muenzen
	refresh(true)


func _build_summary() -> void:
	_summary = Control.new()
	_summary.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_summary)
	var p := AAUi.panel(Color(0.03, 0.06, 0.05, 0.94), AAUi.ACCENT, 14)
	AAUi.place(_summary, p, Vector2(400, 230), Vector2(480, 300))
	_summary_title = AAUi.label("RUNDE 1 VORBEI", 32, AAUi.TEXT)
	AAUi.place(_summary, _summary_title, Vector2(430, 248))
	_summary_lines = VBoxContainer.new()
	_summary_lines.add_theme_constant_override("separation", 6)
	AAUi.place(_summary, _summary_lines, Vector2(434, 304), Vector2(420, 160))
	AAUi.place(_summary, AAUi.hints([["A", "Weiter"]]), Vector2(430, 480))
	_summary.visible = false


## Aktualisiert alle Werte. snap = Münzen sofort (ohne Hochzählen).
func refresh(snap := false) -> void:
	_coins_target = run.muenzen
	if snap:
		_coins_shown = run.muenzen
	_coins_label.text = AAUi.fmt(int(round(_coins_shown)))
	_tickets_label.text = AAUi.fmt(run.tickets)
	if run.in_runde:
		_round_label.text = "RUNDE %d" % (run.runde + 1)
		_stake_label.text = "Einsatz %s" % AAUi.fmt(run.rundeneinsatz)
	else:
		_round_label.text = "ZWISCHEN DEN RUNDEN" if run.runde > 0 else "BEREIT"
		_stake_label.text = "Einsatz %s · Runde kostet %s" % [AAUi.fmt(run.einsatz), AAUi.fmt(run.round_cost())]
	if _ov != null:
		_ov.queue_redraw()


## Leiste und Spins neu zeichnen.
func redraw() -> void:
	if _ov != null:
		_ov.queue_redraw()


## Münzanzeige vorerst auf einem Wert halten (der Gewinn zählt erst bei der Wertung hoch).
func hold_coins(v: int) -> void:
	_coins_target = v


func set_prompt(items: Array) -> void:
	AAUi.fill_hints(_prompt, items, 19)
	_prompt_panel.visible = not items.is_empty()
	_prompt.visible = not items.is_empty()
	await get_tree().process_frame
	if not is_instance_valid(_prompt):
		return
	var w := _prompt.get_combined_minimum_size().x
	_prompt.position = Vector2(roundf((1280.0 - w) / 2.0), 648)
	_prompt_panel.position = Vector2(_prompt.position.x - 18, 642)
	_prompt_panel.size = Vector2(w + 36, 42)


func toast(text: String, col := AAUi.TEXT, time := 2.2) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", col)
	_toast.visible = true
	_toast_panel.visible = true
	_toast_t = time
	var w := maxf(260.0, _toast.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 48.0)
	w = minf(w, 620.0)
	_toast_panel.size.x = w
	_toast_panel.position.x = roundf((1280.0 - w) / 2.0)
	_toast.size.x = w
	_toast.position.x = _toast_panel.position.x


func caption(text: String, col := AAUi.TEXT) -> void:
	_caption.text = text
	_caption.add_theme_color_override("font_color", col)


## Schwebende Zahl an einer Bildschirmstelle.
func popup(text: String, pos: Vector2, col: Color, size := 30) -> void:
	var l := AAUi.label(text, size, col, 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(260, 44)
	l.position = pos - Vector2(130, 22)
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 54.0, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)


func big(text: String, col := AAUi.COIN, time := 1.1) -> void:
	_big.text = text
	_big.add_theme_color_override("font_color", col)
	_big.visible = true
	_big.modulate.a = 1.0
	_big.scale = Vector2(0.6, 0.6)
	_big_t = time
	var tw := create_tween()
	tw.tween_property(_big, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_big() -> void:
	_big.visible = false
	_big_t = 0.0


func show_summary(sum: Dictionary) -> void:
	_summary_title.text = "RUNDE %d VORBEI" % int(sum.get("runde", 0))
	for c in _summary_lines.get_children():
		c.queue_free()
	_line("Gewinn", "+" + AAUi.fmt(int(sum["gewinn"])), AAUi.COIN)
	_line("Tickets", "+" + AAUi.fmt(int(sum["tickets"])), AAUi.TICKET)
	if int(sum.get("zinsen", 0)) > 0:
		_line("Zinsen (Sparschwein)", "+" + AAUi.fmt(int(sum["zinsen"])), AAUi.COIN)
	var charged: Array = sum.get("aufgeladen", [])
	if not charged.is_empty():
		var names := []
		for id in charged:
			names.append(AACharms.display_name(str(id)))
		_line("Aufgeladen", ", ".join(names), AAUi.NEON[2])
	if sum.get("rekord", false):
		_line("Neuer Rekord", "Kontostand!", AAUi.GOOD)
	_summary.visible = true


func _line(a: String, b: String, col: Color) -> void:
	var row := HBoxContainer.new()
	var l := AAUi.label(a, 22, AAUi.DIM)
	l.custom_minimum_size = Vector2(220, 0)
	row.add_child(l)
	row.add_child(AAUi.label(b, 22, col))
	_summary_lines.add_child(row)


func hide_summary() -> void:
	_summary.visible = false


func summary_visible() -> bool:
	return _summary.visible


func set_top_visible(v: bool) -> void:
	for n in [_top_left, _top_right, _coins_label, _tickets_label, _round_label, _stake_label]:
		n.visible = v
	for c in get_children():
		if c is Label and c.text in ["MÜNZEN", "TICKETS"]:
			c.visible = v


func coins_animating() -> bool:
	return absf(_coins_shown - _coins_target) > 0.5


func _process(delta: float) -> void:
	if absf(_coins_shown - _coins_target) > 0.01:
		var diff := float(_coins_target) - _coins_shown
		var step := maxf(absf(diff) * minf(1.0, delta * 5.0), minf(absf(diff), maxf(1.0, delta * 60.0)))
		_coins_shown += signf(diff) * minf(step, absf(diff))
		_coins_label.text = AAUi.fmt(int(round(_coins_shown)))
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast.visible = false
			_toast_panel.visible = false
	if _big_t > 0.0:
		_big_t -= delta
		if _big_t < 0.3:
			_big.modulate.a = maxf(0.0, _big_t / 0.3)
		if _big_t <= 0.0:
			_big.visible = false
	if selected_slot >= 0:
		_pulse += delta
		_ov.queue_redraw()


func _draw_overlay() -> void:
	var ov := _ov
	if run == null:
		return
	# Spins der Runde als Punkte
	if run.in_runde and _top_right.visible:
		var n := run.spins_runde
		var left := run.spins_uebrig
		var r := 7.0 if n <= 12 else 5.0
		var gap := 20.0 if n <= 12 else 14.0
		for i in mini(n, 16):
			var c := Vector2(988 + i * gap, _spins_y)
			ov.draw_circle(c, r, AAUi.NEON[2] if i < left else Color(1, 1, 1, 0.18))
		if n > 16:
			ov.draw_string(ThemeDB.fallback_font, Vector2(988 + 16 * gap, _spins_y + 6), "+%d" % (n - 16),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, AAUi.DIM)
	elif _top_right.visible:
		ov.draw_string(ThemeDB.fallback_font, Vector2(980, _spins_y + 7), "%d Spins je Runde" % (AARun.SPINS_JE_RUNDE +
			int(run.mods()["spins"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AAUi.DIM)
	if not show_bar:
		return
	# Glücksbringer-Leiste
	var n_slots := AARun.PLAETZE_MAX
	var total := n_slots * SLOT + (n_slots - 1) * SLOT_GAP
	var x0 := roundf((1280.0 - total) / 2.0)
	var bg := Rect2(x0 - 12, BAR_Y - 10, total + 24, SLOT + 20)
	ov.draw_style_box(AAUi.box(Color(0.02, 0.03, 0.05, 0.72), Color(1, 1, 1, 0.12), 14), bg)
	for i in n_slots:
		var r := Rect2(x0 + i * (SLOT + SLOT_GAP), BAR_Y, SLOT, SLOT)
		var locked := i >= run.plaetze
		var e = run.ausgeruestet[i]
		var sel := i == selected_slot
		var border := Color(1, 1, 1, 0.16)
		if sel:
			border = AAUi.NEON[0].lerp(Color.WHITE, 0.3 + 0.3 * sin(_pulse * 6.0))
		ov.draw_style_box(AAUi.box(Color(0, 0, 0, 0.5 if not locked else 0.25), border, 8, 3 if sel else 2), r)
		if locked:
			AAUi.draw_icon(ov, "schloss", Rect2(r.position + Vector2(20, 20), Vector2(32, 32)), Color(1, 1, 1, 0.35))
			continue
		if e == null:
			continue
		var id := str(e["id"])
		var shown := id if AACharms.has(id) else "unbekannt"
		var active := AACharms.is_active(id)
		var dim := active and run.in_runde and int(e["ladungen"]) <= 0
		AAUi.draw_icon(ov, shown, Rect2(r.position + Vector2(4, 2), Vector2(ICON, ICON)),
			Color(1, 1, 1, 0.45) if dim else Color.WHITE)
		if active:
			var mx := AACharms.max_charges(id)
			for k in mx:
				var c := Vector2(r.position.x + SLOT / 2.0 - (mx - 1) * 7.0 + k * 14.0, r.end.y - 6)
				ov.draw_circle(c, 5.0, Color(0, 0, 0, 0.8))
				ov.draw_circle(c, 3.6, AAUi.NEON[3] if k < int(e["ladungen"]) else Color(1, 1, 1, 0.2))


## Bildschirmrechteck eines Platzes in der Leiste (für Tests und Effekte).
func slot_rect(i: int) -> Rect2:
	var total := AARun.PLAETZE_MAX * SLOT + (AARun.PLAETZE_MAX - 1) * SLOT_GAP
	var x0 := roundf((1280.0 - total) / 2.0)
	return Rect2(x0 + i * (SLOT + SLOT_GAP), BAR_Y, SLOT, SLOT)
