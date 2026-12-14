class_name SKTrackSelect
extends Control
## Streckenwahl (Einzelrennen, Zeitfahren) und Pokal-Übersicht (Grand Prix): vier Karten mit Streckenplan,
## Name, kurzer Beschreibung und – im Zeitfahren – Bestzeit, beste Runde und Geist.

signal chosen(track_id: String)
signal back

const INFO := {
	"wiesen": "Grüne Hügel, Tunnel durch den Berg, Sprung über den Teich",
	"schlucht": "Roter Canyon: Steilwand ohne Bande, Achterschleife unter der Brücke",
	"stadt": "Überwucherte Großstadt mit Hochstraße und Trümmerregen",
	"sterne": "Leuchtbahn im All: kaum Banden, Wendel, Sprung mit wenig Schwerkraft",
}

static var _outlines := {}

var mode := "wahl"            ## "wahl" oder "pokal"
var active := false
var index := 0
var save: SKSave
var _cards: Array[Panel] = []
var _hl: Panel
var _root: Control
var _title: Label
var _sub: Label
var _rep_v := SKUi.Repeat.new("sh_up", "sh_down")
var _rep_h := SKUi.Repeat.new("sh_left", "sh_right")
var _opened := -1


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(SKUi.dim_rect(0.4))
	var head := SKUi.panel(SKUi.BG, SKUi.LINE, 0, 0)
	SKUi.place(self, head, Vector2(0, 0), Vector2(1280, 96))
	var band := SKMenu._Checker.new()
	SKUi.place(self, band, Vector2(0, 90), Vector2(1280, 10))
	_title = SKUi.label("", 38, SKUi.TEXT, 6)
	SKUi.place(self, _title, Vector2(44, 16))
	_sub = SKUi.label("", 19, SKUi.GOLD)
	SKUi.place(self, _sub, Vector2(48, 62), Vector2(900, 26))
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SKUi.place(self, _root, Vector2.ZERO, Vector2(1280, 800))
	visible = false


## Streckenplan (von oben) als Punktliste im Rechteck 0..1.
static func outline(track_id: String) -> PackedVector2Array:
	if _outlines.has(track_id):
		return _outlines[track_id]
	var def := SKTracks.get_def(track_id)
	var p := SKPath.new()
	p.build(def["pts"], true, def.get("zones", []), def.get("defaults", {}))
	var pts := PackedVector2Array()
	var s := 0.0
	while s < p.length:
		var q := p.pos_at(s)
		pts.append(Vector2(q.x, q.z))
		s += 8.0
	var lo := pts[0]
	var hi := pts[0]
	for q in pts:
		lo = lo.min(q)
		hi = hi.max(q)
	var size := hi - lo
	var big := maxf(size.x, size.y)
	var out := PackedVector2Array()
	for q in pts:
		out.append((q - lo - size / 2.0) / big + Vector2(0.5, 0.5))
	out.append(out[0])
	_outlines[track_id] = out
	return out


func open(p_mode: String, title: String, subtitle: String, p_save: SKSave, start_id := "wiesen") -> void:
	mode = p_mode
	save = p_save
	_title.text = title
	_sub.text = subtitle
	for c in _root.get_children():
		c.queue_free()
	_cards.clear()
	var ids := SKDefs.TRACK_ORDER
	for i in ids.size():
		var tid: String = ids[i]
		var def := SKTracks.get_def(tid)
		var pos := Vector2(40 + (i % 2) * 608, 120 + (i / 2) * 318)
		var card := SKUi.panel(Color(0.07, 0.14, 0.1, 0.9), Color(1, 1, 1, 0.14), 14, 2)
		SKUi.place(_root, card, pos, Vector2(592, 300))
		_cards.append(card)
		var map := _Map.new()
		map.pts = outline(tid)
		map.look = str(def["theme"])
		SKUi.place(card, map, Vector2(16, 16), Vector2(250, 250))
		var num := SKUi.label("%d" % (i + 1), 22, SKUi.GOLD, 4)
		SKUi.place(card, num, Vector2(24, 14))
		SKUi.place(card, SKUi.label(str(def["name"]), 30, SKUi.TEXT, 4), Vector2(286, 20), Vector2(300, 40))
		var info := SKUi.label(str(INFO.get(tid, "")), 17, SKUi.DIM)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		SKUi.place(card, info, Vector2(288, 66), Vector2(290, 80))
		if mode == "wahl" and save != null:
			var r := save.record(tid)
			var lines := "Bestzeit  %s\nBeste Runde  %s" % [SKUi.fmt_time(float(r.get("zeit", 0.0))), SKUi.fmt_time(float(r.get("runde", 0.0)))]
			var rec := SKUi.label(lines, 18, SKUi.TEXT)
			SKUi.place(card, rec, Vector2(288, 160), Vector2(290, 60))
			if not r.is_empty():
				var who := SKUi.label("mit %s" % SKDefs.char_def(str(r.get("fahrer", "")))["name"], 16, SKUi.GOLD)
				SKUi.place(card, who, Vector2(288, 222), Vector2(290, 24))
		if tid == start_id:
			index = i
	_hl = SKUi.panel(Color(0, 0, 0, 0), SKUi.ACCENT, 16, 4, false)
	_root.add_child(_hl)
	var hint := [["A", "Los geht's" if mode == "pokal" else "Auswählen"], ["B", "Zurück"]]
	SKUi.place(_root, SKUi.hints(hint), Vector2(44, 754))
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_rep_v.reset()
	_rep_h.reset()
	_refresh()


func close() -> void:
	active = false
	visible = false


func _process(delta: float) -> void:
	if not active or Engine.get_process_frames() == _opened:
		return
	if mode == "wahl":
		var old := index
		var dh := _rep_h.poll(delta)
		var dv := _rep_v.poll(delta)
		if dh != 0 and (index % 2) + dh >= 0 and (index % 2) + dh <= 1:
			index += dh
		if dv != 0 and index + dv * 2 >= 0 and index + dv * 2 < _cards.size():
			index += dv * 2
		if old != index:
			StonehubSound.play("sk_menu_move", -4.0)
			_refresh()
	if Input.is_action_just_pressed("sh_accept"):
		StonehubSound.play("sk_menu_ok", -3.0)
		chosen.emit(SKDefs.TRACK_ORDER[index] if mode == "wahl" else SKDefs.TRACK_ORDER[0])
	elif Input.is_action_just_pressed("sh_back"):
		StonehubSound.play("sk_menu_back", -3.0)
		back.emit()


func _refresh() -> void:
	if mode == "pokal":
		_hl.visible = false
		return
	var c := _cards[index]
	_hl.visible = true
	_hl.position = c.position - Vector2(4, 4)
	_hl.size = c.size + Vector2(8, 8)


## Streckenplan in einer Karte.
class _Map extends Control:
	var pts := PackedVector2Array()
	var look := "huegel"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var bg: Color = {"huegel": Color(0.2, 0.36, 0.18), "wueste": Color(0.5, 0.3, 0.18), "stadt": Color(0.22, 0.28, 0.3),
			"all": Color(0.06, 0.05, 0.16)}.get(look, Color(0.1, 0.1, 0.2))
		draw_rect(Rect2(Vector2.ZERO, size), bg)
		var sc := size * 0.86
		var off := size * 0.07
		var line := PackedVector2Array()
		for p in pts:
			line.append(off + p * sc)
		draw_polyline(line, Color(0.01, 0.03, 0.02, 0.8), 12.0, true)
		draw_polyline(line, Color(0.95, 0.95, 1.0), 6.0, true)
		if not line.is_empty():
			draw_circle(line[0], 7.0, SKUi.GOLD)
