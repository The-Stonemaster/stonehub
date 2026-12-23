class_name KWMenu
extends Control
## Auswahlliste von Kehrwerk (Titel, Pause, Spielstände, Rückfragen): Emaille-Tafel mit Einträgen.
## Steuerkreuz/Stick mit Wiederholung, A wählt, B zurück, Antippen wählt sofort.

signal chosen(index: int)
signal moved(index: int)
signal back

const ROW_H := 52.0
const REPEAT_DELAY := 0.32
const REPEAT_RATE := 0.1

var title := ""
var sub := ""
var items: Array[String] = []
var values: Array[String] = []
var hints := [["A", "Auswählen"], ["B", "Zurück"]]
var rect := Rect2()
var dim := 0.5
var index := 0
var active := false
var _opened := -1
var _repeat := KWRepeat.new()
var _glide := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


## Ohne rect liegt die Tafel mittig, ihre Höhe richtet sich nach den Einträgen.
func setup(head: String, below: String, entries: Array[String], vals: Array[String] = [], w := 600.0, at := Vector2(-1, -1)) -> void:
	title = head
	sub = below
	items = entries
	values = vals
	var top := 24.0 if head == "" else (104.0 if below != "" else 78.0)
	var s := Vector2(w, top + entries.size() * ROW_H + 66.0)
	rect = Rect2(((Vector2(1280, 800) - s) * 0.5).round() if at.x < 0.0 else at, s)
	index = clampi(index, 0, maxi(0, entries.size() - 1))
	queue_redraw()


func open(start := 0) -> void:
	index = clampi(start, 0, maxi(0, items.size() - 1))
	_glide = index
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.hold()
	queue_redraw()


func close() -> void:
	active = false
	visible = false


func row_rect(i: int) -> Rect2:
	return Rect2(rect.position.x + 20, rect.end.y - 58.0 - (items.size() - i) * ROW_H, rect.size.x - 40, ROW_H - 6)


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d.y != 0:
		move_by(d.y)
	if not is_equal_approx(_glide, index):
		_glide = lerpf(_glide, index, minf(1.0, delta * 22.0))
		if absf(_glide - index) < 0.01:
			_glide = index
		queue_redraw()
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("kw_accept", -3.0)
		chosen.emit(index)
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("kw_back", -3.0)
		back.emit()


func move_by(dir: int) -> void:
	var n := clampi(index + dir, 0, items.size() - 1)
	if n != index:
		index = n
		StonehubSound.play("kw_move", -4.0)
		moved.emit(n)
		queue_redraw()


func tap(p: Vector2) -> bool:
	if not active or Engine.get_process_frames() == _opened:
		return false
	for i in items.size():
		if row_rect(i).has_point(p):
			index = i
			_glide = i
			queue_redraw()
			StonehubSound.play("kw_accept", -3.0)
			chosen.emit(i)
			return true
	return false


func _draw() -> void:
	if dim > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.12, 0.16, dim))
	KWUi.plate(self, rect)
	if title != "":
		KWUi.text(self, rect.position + Vector2(34, 52), title, 34)
	if sub != "":
		KWUi.text(self, rect.position + Vector2(34, 82), sub, 17, KWUi.DIM)
	var hl := row_rect(0)
	hl.position.y += _glide * ROW_H
	if not items.is_empty():
		KWUi.box(self, hl, KWUi.CORAL, KWUi.INK, 12, 2)
	for i in items.size():
		var r := row_rect(i)
		var on := i == index
		KWUi.text(self, r.position + Vector2(20, 31), items[i], 24, KWUi.INK if on else KWUi.CREAM)
		if i < values.size():
			KWUi.text(self, r.position + Vector2(20, 30), values[i], 17, KWUi.INK if on else KWUi.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 40)
	KWUi.keys(self, Vector2(rect.position.x + 34, rect.end.y - 32), hints)
