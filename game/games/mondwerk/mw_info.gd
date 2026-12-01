class_name MWInfo
extends Control
## Info-Fenster (A auf einem Gebäude, ohne gewähltes Gebäude): Zustand, Rezept, Vorrat, Fortschritt,
## Strom. Beim Sortierer wählt links/rechts den Rohstoff, der geradeaus geht. Läuft neben dem Spiel weiter.

var world: MWWorld
var building: MWBuilding
var _panel: Panel
var _icon: TextureRect
var _title: Label
var _status: Label
var _lines: Label
var _bar: ProgressBar
var _bar_label: Label
var _hints: Control


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func setup(w: MWWorld) -> void:
	world = w
	for c in get_children():
		c.queue_free()
	var x := 1280.0 - 14.0 - 380.0
	_panel = MWHud.box(Color(0.03, 0.05, 0.07, 0.94))
	MWUi.place(self, _panel, Vector2(x, 270), Vector2(380, 330))
	_icon = MWHud.icon_rect(null, 48)
	MWUi.place(self, _icon, Vector2(x + 18, 284))
	_title = MWUi.label("", 24)
	MWUi.place(self, _title, Vector2(x + 78, 284), Vector2(290, 30))
	_status = MWUi.label("", 16)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(self, _status, Vector2(x + 78, 314), Vector2(290, 44))
	_lines = MWUi.label("", 16, MWUi.TEXT)
	_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MWUi.place(self, _lines, Vector2(x + 20, 366), Vector2(342, 170))
	_bar = StonehubStyle.make_progress_bar()
	MWUi.place(self, _bar, Vector2(x + 20, 546), Vector2(250, 10))
	_bar_label = MWUi.label("", 14, MWUi.DIM)
	MWUi.place(self, _bar_label, Vector2(x + 278, 540), Vector2(90, 20))
	_hints = Control.new()
	add_child(_hints)
	_hints.position = Vector2(x + 20, 566)


func open(b: MWBuilding) -> void:
	building = b
	visible = true
	_icon.texture = MWArt.icon(b.type)
	_title.text = str(MWDefs.B[b.type]["name"])
	for c in _hints.get_children():
		c.queue_free()
	var items := [["B", "Schließen"]]
	if b.kind == MWDefs.K_SORTER:
		items = [["Links/Rechts", "Rohstoff"], ["B", "Schließen"]]
	_hints.add_child(MWUi.hints(items, 14))
	refresh()


func close() -> void:
	visible = false
	building = null


## links/rechts beim Sortierer: nächster Rohstoff (0 = keiner)
func cycle_filter(dir: int) -> void:
	if building == null or building.kind != MWDefs.K_SORTER:
		return
	world.set_filter(building, posmod(building.filter + dir, MWDefs.ITEM_COUNT))


func refresh() -> void:
	var b := building
	if b == null:
		return
	if not world.buildings.has(b.id):
		close()
		return
	var st: Array = world.status(b)
	_status.text = str(st[0])
	_status.add_theme_color_override("font_color", StonehubStyle.ACCENT if st[1] else MWUi.BAD)
	var t: Array[String] = []
	var d: Dictionary = MWDefs.B[b.type]
	_bar.visible = false
	_bar_label.text = ""
	match b.kind:
		MWDefs.K_CORE:
			t.append("Nimmt alles an, was ein Band hineinbringt.")
			t.append("Versorgt Gebäude bis 3 Felder um sich mit Strom.")
			var parts: Array[String] = []
			for i in range(1, MWDefs.ITEM_COUNT):
				if world.delivered[i] > 0:
					parts.append("%s %s" % [MWUi.fmt(world.delivered[i]), MWDefs.ITEM_NAMES[i]])
			t.append("Geliefert: " + (", ".join(parts) if not parts.is_empty() else "noch nichts"))
		MWDefs.K_BELT:
			t.append("Teile auf diesem Feld: %d von 4" % b.items.size())
			t.append("Tempo: 2 Felder pro Sekunde (8 Teile/s).")
		MWDefs.K_SORTER:
			t.append("Rohstoff geradeaus:  < %s >" % (MWDefs.ITEM_NAMES[b.filter] if b.filter != 0 else "keiner"))
			t.append("Nimmt nur von hinten. Alles andere geht abwechselnd nach links und rechts.")
		MWDefs.K_CROSS:
			t.append("Teile laufen geradeaus durch – waagerecht und senkrecht getrennt.")
		MWDefs.K_SPLIT:
			t.append("Teile gehen reihum nach links, geradeaus und rechts – dorthin, wo Platz ist.")
		MWDefs.K_POLE:
			t.append("Versorgt Gebäude im Quadrat 7 × 7.")
			t.append("Verbindet sich mit Masten bis %d Felder entfernt." % int(MWDefs.POLE_LINK))
		MWDefs.K_SOLAR:
			t.append("Höchstleistung %s kW, jetzt %s kW." % [str(d["gen"]).replace(".0", ""),
				MWHud._kw(float(d["gen"]) * world.sun * b.sun_factor)])
		MWDefs.K_BATTERY:
			_bar.visible = true
			_bar.value = b.charge / float(d["cap"])
			_bar_label.text = "%s MJ" % MWHud._mj(b.charge)
			t.append("Speicher %s MJ, laden/entladen bis %s kW." % [MWHud._mj(float(d["cap"])), str(d["rate"]).replace(".0", "")])
		MWDefs.K_PAD:
			_bar.visible = true
			_bar.value = float(b.fuel) / float(world.rocket_target())
			_bar_label.text = "%d / %d" % [b.fuel, world.rocket_target()]
			t.append("Rakete %d braucht %d Treibstoff." % [world.launches + 1, world.rocket_target()])
			t.append("Gestartet: %d" % world.launches)
		MWDefs.K_DRILL:
			if b.drill_item != 0:
				t.append("Fördert %s: 1 alle %s s" % [MWDefs.ITEM_NAMES[b.drill_item], ("%.1f" % b.drill_time).replace(".", ",")])
			t.append("Strom: %s kW beim Arbeiten" % str(d["power"]).replace(".0", ""))
			t.append(_out_text(b))
			_bar.visible = true
			_bar.value = b.progress
		MWDefs.K_MACHINE:
			t.append(MWDefs.recipe_text(b.type))
			t.append("Strom: %s kW beim Arbeiten" % str(d["power"]).replace(".0", ""))
			var r: Dictionary = d["recipe"]
			var parts2: Array[String] = []
			for item: int in r["in"]:
				parts2.append("%d %s" % [b.inbuf[item], MWDefs.ITEM_NAMES[item]])
			t.append("Vorrat: " + ", ".join(parts2))
			t.append(_out_text(b))
			_bar.visible = true
			_bar.value = b.progress
	if b.kind == MWDefs.K_DRILL or b.kind == MWDefs.K_MACHINE:
		_bar_label.text = "%d hergestellt" % b.produced
	_lines.text = "\n".join(t)


static func _out_text(b: MWBuilding) -> String:
	if b.outq.is_empty():
		return "Fertig zum Abholen: nichts"
	var counts := {}
	for item in b.outq:
		counts[item] = int(counts.get(item, 0)) + 1
	var parts: Array[String] = []
	for item: int in counts:
		parts.append("%d %s" % [int(counts[item]), MWDefs.ITEM_NAMES[item]])
	return "Fertig zum Abholen: " + ", ".join(parts)
