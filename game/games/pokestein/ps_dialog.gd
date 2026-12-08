class_name PSDialog
extends Node2D
## Textbox unten im Bild mit Schreibmaschinen-Effekt, Seiten zu je drei Zeilen und optionaler Auswahl.
## A: Text sofort ganz zeigen bzw. weiter · B: wie A (bei einer Auswahl: letzte Wahl = Abbrechen).

signal finished(choice: int)

const BOX := Rect2(4, 148, 312, 48)
const LINES := 3
const SPEED := 70.0

var active := false
var pages: Array = []        ## je Seite PackedStringArray mit bis zu drei Zeilen
var page := 0
var shown := 0.0
var speaker := ""
var choices: Array[String] = []
var choice := 0
var choosing := false
var result := -1
var auto_close := -1.0       ## > 0: schließt sich nach so vielen Sekunden selbst (Kampftexte)
var _opened_frame := -1
var _blink := 0.0
var _hold := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func say(text: String, who: String = "", opts: Array = []) -> void:
	speaker = who
	var lines := PSFont.wrap(text, int(BOX.size.x) - 16)
	pages.clear()
	var cur := PackedStringArray()
	for l in lines:
		cur.append(l)
		if cur.size() == LINES:
			pages.append(cur)
			cur = PackedStringArray()
	if cur.size() > 0:
		pages.append(cur)
	page = 0
	shown = 0.0
	choices.clear()
	for o in opts:
		choices.append(String(o))
	choice = 0
	choosing = false
	result = -1
	active = true
	visible = true
	_opened_frame = Engine.get_process_frames()
	queue_redraw()


func close() -> void:
	active = false
	visible = false


func _page_len() -> int:
	var n := 0
	for l: String in pages[page]:
		n += l.length()
	return n


func page_complete() -> bool:
	return shown >= _page_len()


func _process(delta: float) -> void:
	if not active:
		return
	_blink += delta
	var accept := Input.is_action_just_pressed("sh_accept")
	var back := Input.is_action_just_pressed("sh_back")
	if Engine.get_process_frames() == _opened_frame:
		accept = false
		back = false
	if Input.is_action_pressed("sh_accept") or Input.is_action_pressed("sh_back"):
		_hold += delta
	else:
		_hold = 0.0
	if not page_complete():
		var spd := SPEED * (3.0 if _hold > 0.25 else 1.0)
		shown = minf(shown + delta * spd, float(_page_len()))
		if (accept or back) and shown > 2.0:
			shown = float(_page_len())
		queue_redraw()
		return
	if choosing:
		if Input.is_action_just_pressed("sh_up"):
			choice = (choice - 1 + choices.size()) % choices.size()
			StonehubSound.play("ps_menu_move")
			queue_redraw()
		elif Input.is_action_just_pressed("sh_down"):
			choice = (choice + 1) % choices.size()
			StonehubSound.play("ps_menu_move")
			queue_redraw()
		elif accept:
			StonehubSound.play("ps_menu_accept")
			_finish(choice)
		elif back:
			StonehubSound.play("ps_menu_back")
			_finish(choices.size() - 1)
		return
	if auto_close > 0.0:
		auto_close -= delta
		if auto_close <= 0.0:
			_next()
			return
	if accept or back:
		_next()
	queue_redraw()


func _next() -> void:
	if page < pages.size() - 1:
		page += 1
		shown = 0.0
		StonehubSound.play("ps_text", -6.0)
		queue_redraw()
		return
	if choices.size() > 0 and not choosing:
		choosing = true
		queue_redraw()
		return
	_finish(-1)


func _finish(c: int) -> void:
	result = c
	active = false
	visible = false
	finished.emit(c)


## Für Tests: sofort bestätigen
func skip() -> void:
	shown = float(_page_len())
	_next()


func _draw() -> void:
	if not active:
		return
	PSUI.panel(self, BOX)
	if speaker != "":
		var sw := PSFont.width(PSFont.normalize(speaker)) + 12
		PSUI.panel(self, Rect2(BOX.position + Vector2(6, -11), Vector2(sw, 13)), PSUI.PANEL_LIGHT)
		PSUI.text(self, BOX.position + Vector2(12, -9), speaker, PSUI.ACCENT)
	var left := int(shown)
	var y := BOX.position.y + 5
	for l: String in pages[page]:
		if left <= 0:
			break
		var part := l if l.length() <= left else l.substr(0, left)
		left -= l.length()
		PSUI.text(self, Vector2(BOX.position.x + 8, y), part)
		y += PSFont.LINE_H + 2
	if page_complete() and not choosing and choices.is_empty() and fmod(_blink, 0.8) < 0.5:
		PSUI.text_plain(self, BOX.end - Vector2(12, 11), "▼", PSUI.ACCENT)
	elif page_complete() and page < pages.size() - 1 and fmod(_blink, 0.8) < 0.5:
		PSUI.text_plain(self, BOX.end - Vector2(12, 11), "▼", PSUI.ACCENT)
	if choosing:
		var w := 0
		for c in choices:
			w = maxi(w, PSFont.width(PSFont.normalize(c)))
		var r := Rect2(BOX.end.x - w - 26, BOX.position.y - choices.size() * 12 - 10, w + 26, choices.size() * 12 + 8)
		PSUI.panel(self, r)
		for i in choices.size():
			var p := r.position + Vector2(14, 5 + i * 12)
			if i == choice:
				PSUI.highlight(self, Rect2(r.position.x + 3, p.y - 1, r.size.x - 6, 11))
				PSUI.text_plain(self, p - Vector2(8, 0), "▶", PSUI.ACCENT)
			PSUI.text(self, p, choices[i], PSUI.TEXT if i == choice else PSUI.DIM)
