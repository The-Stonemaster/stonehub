class_name GCGarage
extends Control
## Garage: Schiff auf dem Raster umbauen, Teile aus dem Lager einbauen, drehen, ins Lager legen.
##
## Steuerung: Steuerkreuz/Stick Cursor · A aufnehmen/ablegen (leeres Feld: gewähltes Lager-Teil
## einbauen) · Y drehen · X ins Lager · L1/R1 Lager-Teil wählen · B zurück/verlassen.
## Beim Verlassen: genau ein Cockpit nötig; Teile ohne Verbindung zum Kern kommen (nach Rückfrage)
## ins Lager; der Laderaum darf nicht kleiner als die aktuelle Ladung werden.
## Vorschau: Für das Teil am Cursor zeigt „WERTE“ vorab, was sich beim Einbauen ändert (+25 Laderaum …).

signal finished(design: GCDesign, lager: Dictionary)

const CELL := 40.0
const R := GCDesign.RADIUS
const GRID_POS := Vector2(80, 140)
const PANEL_X := 680.0
const ICON_SIZE := Vector2(60, 26)  ## Teilebild in der Lagerliste
## Werte-Anzeige: [Schlüssel, Name, Spalte, Zeile]. "load" ist die aktuelle Ladung (kein Bauwert).
const STAT_ROWS := [
	["cruise", "Reisetempo", 0, 0], ["boost_speed", "Boost-Tempo", 0, 1],
	["boost_time", "Boost-Dauer", 0, 2], ["turn", "Wendigkeit", 0, 3],
	["cargo", "Laderaum", 1, 0], ["load", "Ladung", 1, 1],
	["drones", "Drohnen", 1, 2], ["thrusters_ok", "Triebwerke", 1, 3],
]
## je Spalte: [x, Versatz Wert, Breite Wert] – die Änderung steht rechts neben dem Wert
const STAT_COLS := [[PANEL_X + 20.0, 120.0, 80.0], [PANEL_X + 296.0, 104.0, 70.0]]
## Werte, deren Änderung die Vorschau zeigt
const DELTA_KEYS := ["cruise", "boost_speed", "boost_time", "turn", "cargo", "drones", "thrusters_ok"]

var active := false
var design: GCDesign
var lager := {}
var cargo := 0
var cursor := Vector2i(0, 1)
var held := {}            ## aus dem Schiff aufgenommenes Teil {id, rot, off}
var place_rot := 0        ## Drehung für Teile aus dem Lager
var sel := 0              ## gewähltes Lager-Teil (Index in lager_ids())

var _grid: _Grid
var _overlay: _Grid
var _parts_layer: Control
var _ghost: GCPartNode
var preview_delta := {}  ## Vorschau: Schlüssel → Änderung beim Einbauen des Teils am Cursor

var _lager_box: VBoxContainer
var _preview: Label      ## Hinweis zur Vorschau rechts neben „WERTE“
var _stat_values := {}   ## Schlüssel → Label mit dem Wert
var _stat_deltas := {}   ## Schlüssel → Label mit der Änderung
var _warn: Label
var _msg: Label
var _msg_tween: Tween
var _dialog: GCMenu
var _repeat := GCUi.Repeat.new()
var _opened := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color8(10, 22, 28)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	GCUi.place(self, GCUi.label("GARAGE", 46), Vector2(80, 40))
	GCUi.place(self, GCUi.label("Schiff umbauen – vorne ist, wohin das Cockpit zeigt", 19, GCUi.DIM), Vector2(82, 94))

	_grid = _Grid.new()
	_grid.garage = self
	GCUi.place(self, _grid, GRID_POS, Vector2(CELL * (2 * R + 1), CELL * (2 * R + 1)))
	_parts_layer = Control.new()
	_parts_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GCUi.place(self, _parts_layer, GRID_POS)
	_ghost = GCPartNode.new()
	_ghost.cell = CELL
	_ghost.modulate.a = 0.6
	_parts_layer.add_child(_ghost)
	_overlay = _Grid.new()
	_overlay.garage = self
	_overlay.overlay = true
	GCUi.place(self, _overlay, GRID_POS, Vector2(CELL * (2 * R + 1), CELL * (2 * R + 1)))

	var lp := GCUi.panel(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.1))
	GCUi.place(self, lp, Vector2(PANEL_X, 140), Vector2(540, 290))
	GCUi.place(self, GCUi.label("LAGER", 24, GCUi.ACCENT), Vector2(PANEL_X + 20, 150))
	GCUi.place(self, GCUi.label("L1 / R1 wählen", 17, GCUi.DIM), Vector2(PANEL_X + 380, 156))
	_lager_box = VBoxContainer.new()
	_lager_box.add_theme_constant_override("separation", 2)
	GCUi.place(self, _lager_box, Vector2(PANEL_X + 20, 186), Vector2(500, 230))

	var sp := GCUi.panel(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.1))
	GCUi.place(self, sp, Vector2(PANEL_X, 444), Vector2(540, 222))
	GCUi.place(self, GCUi.label("WERTE", 24, GCUi.ACCENT), Vector2(PANEL_X + 20, 454))
	_preview = GCUi.label("", 16, GCUi.ACCENT)
	_preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	GCUi.place(self, _preview, Vector2(PANEL_X + 130, 461), Vector2(390, 24))
	for row in STAT_ROWS:
		var col: Array = STAT_COLS[row[2]]
		var y: float = 498.0 + row[3] * 38.0
		GCUi.place(self, GCUi.label(row[1], 18, GCUi.DIM), Vector2(col[0], y))
		var v := GCUi.label("", 19)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		GCUi.place(self, v, Vector2(col[0] + col[1], y - 1), Vector2(col[2], 26))
		var dl := GCUi.label("", 19, GCUi.GOOD)
		GCUi.place(self, dl, Vector2(col[0] + col[1] + col[2] + 6, y - 1), Vector2(64, 26))
		_stat_values[row[0]] = v
		_stat_deltas[row[0]] = dl
	_warn = GCUi.label("", 18, GCUi.WARN)
	_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GCUi.place(self, _warn, Vector2(PANEL_X, 676), Vector2(540, 50))
	_msg = GCUi.label("", 22, GCUi.TEXT, 6)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GCUi.place(self, _msg, Vector2(80, 680), Vector2(520, 30))

	GCUi.place(self, GCUi.hints([["A", "Nehmen / Ablegen"], ["Y", "Drehen"], ["X", "Ins Lager"], ["B", "Fertig"]]),
		Vector2(80, 750))

	_dialog = GCMenu.new()
	add_child(_dialog)
	_dialog.setup("Teile ohne Verbindung", "-", ["Ins Lager legen und losfliegen", "Weiter bauen"])
	_dialog.chosen.connect(_on_dialog)
	_dialog.back.connect(func(): _dialog.close())
	visible = false


func open(p_design: GCDesign, p_lager: Dictionary, p_cargo: int) -> void:
	design = p_design.duplicate_design()
	lager = p_lager.duplicate()
	cargo = p_cargo
	held = {}
	place_rot = design.forward_rot()
	cursor = Vector2i(0, 1)
	sel = 0
	active = true
	visible = true
	_opened = Engine.get_process_frames()
	_repeat.reset()
	_refresh()


func lager_ids() -> Array[String]:
	var out: Array[String] = []
	for id in GCParts.ORDER:
		if int(lager.get(id, 0)) > 0:
			out.append(id)
	return out


func selected_id() -> String:
	var ids := lager_ids()
	if ids.is_empty():
		return ""
	return ids[clampi(sel, 0, ids.size() - 1)]


# --- Eingabe ----------------------------------------------------------------------

func _process(delta: float) -> void:
	if not active or _dialog.active or Engine.get_process_frames() == _opened:
		return
	var d := _repeat.poll(delta)
	if d != Vector2i.ZERO:
		var n := Vector2i(clampi(cursor.x + d.x, -R, R), clampi(cursor.y + d.y, -R, R))
		if n != cursor:
			cursor = n
			StonehubSound.play("gc_menu_move", -8.0)
			_refresh()
	if Input.is_action_just_pressed("sh_tab_next"):
		select_step(1)
	elif Input.is_action_just_pressed("sh_tab_prev"):
		select_step(-1)
	elif Input.is_action_just_pressed("gc_rotate"):
		rotate_action()
	elif Input.is_action_just_pressed("sh_accept"):
		accept_action()
	elif Input.is_action_just_pressed("gc_store"):
		store_action()
	elif Input.is_action_just_pressed("sh_back"):
		back_action()


func select_step(dir: int) -> void:
	var ids := lager_ids()
	if ids.is_empty() or not held.is_empty():
		return
	sel = posmod(sel + dir, ids.size())
	StonehubSound.play("gc_menu_move", -4.0)
	_refresh()


func rotate_action() -> void:
	if not held.is_empty():
		held["rot"] = posmod(int(held["rot"]) + 1, 4)
		held["off"] = Vector2i.ZERO
	elif _part_at(cursor) >= 0 and design.parts[_part_at(cursor)]["id"] != "core":
		if not design.rotate_at(cursor):
			_message("Kein Platz zum Drehen", GCUi.BAD)
			StonehubSound.play("gc_error")
			return
	else:
		place_rot = posmod(place_rot + 1, 4)
	StonehubSound.play("gc_rotate", -3.0)
	_refresh()


func accept_action() -> void:
	if not held.is_empty():
		var a: Vector2i = cursor - held["off"]
		if design.place(held["id"], a.x, a.y, held["rot"]):
			held = {}
			StonehubSound.play("gc_place")
		else:
			_message("Passt hier nicht", GCUi.BAD)
			StonehubSound.play("gc_error")
	elif _part_at(cursor) >= 0:
		var i := _part_at(cursor)
		if design.parts[i]["id"] == "core":
			_message("Der Kern bleibt in der Mitte", GCUi.DIM)
			StonehubSound.play("gc_error")
		else:
			var p: Dictionary = design.parts[i]
			var off := cursor - Vector2i(int(p["x"]), int(p["y"]))
			design.remove_at(cursor)
			held = {"id": p["id"], "rot": int(p["rot"]), "off": off}
			StonehubSound.play("gc_remove", -3.0)
	else:
		var id := selected_id()
		if id == "":
			_message("Lager leer – Teile gibt es im Shop", GCUi.DIM)
			StonehubSound.play("gc_error")
		elif design.place(id, cursor.x, cursor.y, place_rot):
			lager[id] = int(lager[id]) - 1
			if int(lager[id]) <= 0:
				lager.erase(id)
			StonehubSound.play("gc_place")
		else:
			_message("Passt hier nicht", GCUi.BAD)
			StonehubSound.play("gc_error")
	_refresh()


func store_action() -> void:
	if not held.is_empty():
		_to_lager(held["id"])
		held = {}
	elif _part_at(cursor) >= 0:
		var i := _part_at(cursor)
		if design.parts[i]["id"] == "core":
			_message("Der Kern bleibt in der Mitte", GCUi.DIM)
			StonehubSound.play("gc_error")
			return
		var p := design.remove_at(cursor)
		_to_lager(p["id"])
	else:
		return
	StonehubSound.play("gc_remove", -3.0)
	_refresh()


func back_action() -> void:
	if not held.is_empty():
		store_action()
		return
	try_leave()


## Verlassen prüfen. Gibt true zurück, wenn die Garage geschlossen wurde.
func try_leave() -> bool:
	if design.count("cockpit") == 0:
		_message("Ohne Cockpit kannst du nicht losfliegen", GCUi.BAD)
		StonehubSound.play("gc_error")
		return false
	if design.count("cockpit") > 1:
		_message("Nur ein Cockpit erlaubt", GCUi.BAD)
		StonehubSound.play("gc_error")
		return false
	var cap: int = design.stats()["cargo"]
	if cap < cargo:
		_message("Laderaum zu klein für %d Kristalle – erst verkaufen" % cargo, GCUi.BAD)
		StonehubSound.play("gc_error")
		return false
	var loose := design.disconnected_indices()
	if not loose.is_empty():
		_dialog.set_text("%d Teil%s nicht mit dem Kern verbunden und komm%s ins Lager." %
			[loose.size(), "e sind" if loose.size() > 1 else " ist", "en" if loose.size() > 1 else "t"])
		_dialog.open(0)
		return false
	_finish()
	return true


func _on_dialog(i: int) -> void:
	_dialog.close()
	if i != 0:
		return
	var loose := design.disconnected_indices()
	loose.reverse()
	for idx in loose:
		_to_lager(design.parts[idx]["id"])
		design.parts.remove_at(idx)
	_refresh()
	try_leave()


func _finish() -> void:
	active = false
	visible = false
	StonehubSound.play("gc_menu_accept")
	finished.emit(design, lager)


## Kleines Bild eines Teils für die Lagerliste (Grundstellung, passend in ICON_SIZE skaliert).
func _part_icon(id: String, selected: bool) -> Control:
	var box := Control.new()
	box.custom_minimum_size = ICON_SIZE
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := GCPartNode.new()
	n.id = id
	var s := Vector2(GCParts.size(id, 0))
	n.cell = floorf(minf(22.0, minf(ICON_SIZE.x / s.x, ICON_SIZE.y / s.y)))
	n.position = ICON_SIZE / 2.0
	if not selected:
		n.modulate = Color(1, 1, 1, 0.7)
	box.add_child(n)
	return box


func _to_lager(id: String) -> void:
	lager[id] = int(lager.get(id, 0)) + 1


func _part_at(cell: Vector2i) -> int:
	return design.index_at(cell)


func _message(t: String, col: Color) -> void:
	_msg.text = t
	_msg.add_theme_color_override("font_color", col)
	if _msg_tween:
		_msg_tween.kill()
	_msg.modulate.a = 1.0
	_msg_tween = create_tween()
	_msg_tween.tween_interval(2.0)
	_msg_tween.tween_property(_msg, "modulate:a", 0.0, 0.5)


# --- Anzeige ----------------------------------------------------------------------

func cell_pos(c: Vector2i) -> Vector2:
	return Vector2(c + Vector2i(R, R)) * CELL


func _refresh() -> void:
	for n in _parts_layer.get_children():
		if n != _ghost:
			n.queue_free()
	var conn := design.connected_indices()
	for i in design.parts.size():
		var p: Dictionary = design.parts[i]
		var n := GCPartNode.new()
		n.id = p["id"]
		n.cell = CELL
		var r := int(p["rot"])
		var s := GCParts.size(p["id"], r)
		n.position = cell_pos(Vector2i(int(p["x"]), int(p["y"]))) + Vector2(s) * CELL / 2.0
		n.rotation = r * PI / 2.0
		if not conn.has(i):
			n.tint = Color(1, 0.2, 0.2, 0.35)
		elif GCParts.is_thruster(p["id"]) and not design.thruster_effective(p):
			n.tint = Color(1, 0.7, 0.1, 0.3)
		_parts_layer.add_child(n)
	_parts_layer.move_child(_ghost, -1)

	# Vorschau des Teils, das abgelegt würde
	var gid := ""
	var grot := 0
	var ganchor := cursor
	if not held.is_empty():
		gid = held["id"]
		grot = held["rot"]
		ganchor = cursor - held["off"]
	elif _part_at(cursor) < 0:
		gid = selected_id()
		grot = place_rot
	_ghost.visible = gid != ""
	if gid != "":
		var s := GCParts.size(gid, grot)
		_ghost.id = gid
		_ghost.rotation = grot * PI / 2.0
		_ghost.position = cell_pos(ganchor) + Vector2(s) * CELL / 2.0
		var ok := design.can_place(gid, ganchor.x, ganchor.y, grot)
		_ghost.tint = Color(0.3, 1, 0.5, 0.25) if ok else Color(1, 0.2, 0.2, 0.4)
		_ghost.queue_redraw()

	# Lager
	for c in _lager_box.get_children():
		c.queue_free()
	var ids := lager_ids()
	if ids.is_empty():
		_lager_box.add_child(GCUi.label("Leer – Teile gibt es im Shop", 19, GCUi.DIM))
	else:
		sel = clampi(sel, 0, ids.size() - 1)
		var first := clampi(sel - 4, 0, maxi(0, ids.size() - 8))
		for k in range(first, mini(ids.size(), first + 8)):
			var id := ids[k]
			var mark := "›  " if k == sel and held.is_empty() else "    "
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var m := GCUi.label(mark, 19, GCUi.TEXT)
			m.custom_minimum_size = Vector2(18, 0)
			row.add_child(m)
			row.add_child(_part_icon(id, k == sel))
			var l := GCUi.label("%s  ×%d   (%s)" % [GCParts.display_name(id), int(lager[id]), GCParts.size_text(id)], 19,
				GCUi.TEXT if k == sel else GCUi.DIM)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(l)
			_lager_box.add_child(row)

	# Werte, daneben die Vorschau: was ändert das Teil am Cursor beim Einbauen?
	var st := design.stats()
	_update_preview(st, gid, grot, ganchor)
	_set_stat("cruise", "%d" % int(st["cruise"]))
	_set_stat("boost_speed", "%d" % int(st["boost_speed"]))
	_set_stat("boost_time", "%s s" % _dec(st["boost_time"]))
	_set_stat("turn", "%d °/s" % int(st["turn"]))
	_set_stat("cargo", "%d" % st["cargo"])
	_set_stat("load", "%d" % cargo, GCUi.BAD if cargo > int(st["cargo"]) else GCUi.TEXT)
	_set_stat("drones", "%d" % st["drones"])
	_set_stat("thrusters_ok", "%d / %d" % [st["thrusters_ok"], st["thrusters_all"]])
	var w: Array[String] = design.problems()
	w.append_array(design.warnings())
	_warn.text = "\n".join(w)
	_grid.queue_redraw()
	_overlay.queue_redraw()


## Vorschau berechnen: Teil gid probeweise an ganchor einbauen und die Werte vergleichen.
func _update_preview(st: Dictionary, gid: String, grot: int, ganchor: Vector2i) -> void:
	preview_delta = {}
	var note := ""
	var col := GCUi.ACCENT
	if gid != "":
		var pname := GCParts.display_name(gid)
		if not design.can_place(gid, ganchor.x, ganchor.y, grot):
			note = "%s passt hier nicht" % pname
			col = GCUi.BAD
		else:
			var d2 := design.duplicate_design()
			d2.place(gid, ganchor.x, ganchor.y, grot)
			var st2 := d2.stats()
			for k in DELTA_KEYS:
				var diff := float(st2[k]) - float(st[k])
				if absf(diff) > 0.001:
					preview_delta[k] = diff
			var i := d2.parts.size() - 1
			if not d2.connected_indices().has(i):
				note = "Ohne Verbindung zum Kern – keine Wirkung"
				col = GCUi.WARN
			elif GCParts.is_thruster(gid) and not d2.thruster_effective(d2.parts[i]):
				note = "Zeigt nicht nach hinten – kein Schub"
				col = GCUi.WARN
			elif preview_delta.is_empty():
				if _has_effect(gid):
					note = "Schon am Höchstwert – keine Verbesserung"
					col = GCUi.WARN
				else:
					note = "%s ändert keine Werte" % pname
					col = GCUi.DIM
			else:
				note = "Vorschau: %s" % pname
	_preview.text = note
	_preview.add_theme_color_override("font_color", col)


func _set_stat(key: String, value: String, col := GCUi.TEXT) -> void:
	var v: Label = _stat_values[key]
	v.text = value
	v.add_theme_color_override("font_color", col)
	var dl: Label = _stat_deltas[key]
	if preview_delta.has(key):
		var diff: float = preview_delta[key]
		var amount := ("%s s" % _dec(absf(diff))) if key == "boost_time" else str(roundi(absf(diff)))
		dl.text = ("+" if diff > 0.0 else "−") + amount
		dl.add_theme_color_override("font_color", GCUi.GOOD if diff > 0.0 else GCUi.BAD)
	else:
		dl.text = ""


## Hat das Teil überhaupt einen Wert (Wendigkeit, Laderaum, Drohnen, Boost, Schub)?
static func _has_effect(id: String) -> bool:
	for k in ["turn", "cargo", "drones", "boost", "thrust"]:
		if GCParts.stat(id, k) != 0.0:
			return true
	return false


## Eine Nachkommastelle mit Komma (3,0).
static func _dec(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


class _Grid extends Control:
	var garage: GCGarage
	var overlay := false  ## false: Raster unter den Teilen, true: Pfeil und Cursor darüber

	func _draw() -> void:
		var n := 2 * GCGarage.R + 1
		var c := GCGarage.CELL
		if overlay:
			_draw_overlay(c)
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.03), true)
		for i in n + 1:
			var col := Color(1, 1, 1, 0.07)
			draw_line(Vector2(i * c, 0), Vector2(i * c, n * c), col, 1.0)
			draw_line(Vector2(0, i * c), Vector2(n * c, i * c), col, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(GCUi.ACCENT, 0.3), false, 2.0)

	func _draw_overlay(c: float) -> void:
		if garage == null or garage.design == null:
			return
		# Pfeil „vorne“ vor dem Cockpit
		var cp := garage.design.cockpit()
		if not cp.is_empty():
			var f := Vector2(GCParts.facing(int(cp["rot"])))
			var center := garage.cell_pos(Vector2i(int(cp["x"]), int(cp["y"]))) + Vector2(c, c) / 2.0
			var tip := center + f * c * 1.05
			var side := Vector2(-f.y, f.x) * c * 0.22
			var base := center + f * c * 0.68
			GCArt.fill(self, PackedVector2Array([tip, base + side, base - side]), Color(GCUi.ACCENT, 0.9))
		# Cursor
		var cr := Rect2(garage.cell_pos(garage.cursor), Vector2(c, c))
		draw_rect(cr.grow(2), Color(GCUi.WARN, 0.95), false, 3.0)
