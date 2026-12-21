class_name GGHud
extends Control
## Anzeige im Spiel: oben links Geld, Tresor und Goldkurs; oben rechts die Waschanlage (Zustand, Bunker, Rinne,
## Vorrat); unten links das gesteuerte Fahrzeug (Tempo, Gang, Drehzahl, Hydraulikdruck, Ladung); unten rechts
## Tasten-Hinweise; dazu kurze Meldungen in der Mitte unten. Texte werden höchstens zehnmal je Sekunde neu gesetzt.

var _money: Label
var _safe: Label
var _price: Label
var _plant_state: Label
var _bars := {}                  ## Name → [Hintergrund, Füllung, Text]
var _veh_name: Label
var _veh_line: Label
var _veh_bars := {}
var _hint: HBoxContainer
var _msg: Label
var _msg_t := 0.0
var _msgs: Array[String] = []
var _t := 0.0
var _last_price := 0.0


func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Geld
	var p1 := GGUi.panel(GGUi.BG_SOFT, GGUi.LINE, 10, 2)
	GGUi.place(self, p1, Vector2(20, 18), Vector2(330, 112))
	_money = GGUi.label("", 32, GGUi.ACCENT, 4)
	GGUi.place(p1, _money, Vector2(18, 8), Vector2(300, 40))
	_safe = GGUi.label("", 19, GGUi.TEXT, 3)
	GGUi.place(p1, _safe, Vector2(18, 50), Vector2(300, 26))
	_price = GGUi.label("", 17, GGUi.DIM, 3)
	GGUi.place(p1, _price, Vector2(18, 76), Vector2(300, 24))
	# Anlage
	var p2 := GGUi.panel(GGUi.BG_SOFT, GGUi.LINE, 10, 2)
	GGUi.place(self, p2, Vector2(1280 - 20 - 320, 18), Vector2(320, 150))
	var t2 := GGUi.label("Waschanlage", 18, GGUi.DIM, 3)
	GGUi.place(p2, t2, Vector2(16, 8), Vector2(290, 24))
	_plant_state = GGUi.label("", 19, GGUi.TEXT, 3)
	GGUi.place(p2, _plant_state, Vector2(16, 32), Vector2(290, 26))
	_bars["bunker"] = _bar(p2, "Bunker", Vector2(16, 64))
	_bars["rinne"] = _bar(p2, "Rinne", Vector2(16, 92))
	_bars["vorrat"] = _bar(p2, "Vorrat", Vector2(16, 120))
	# Fahrzeug
	var p3 := GGUi.panel(GGUi.BG_SOFT, GGUi.LINE, 10, 2)
	GGUi.place(self, p3, Vector2(20, 800 - 20 - 150), Vector2(360, 150))
	_veh_name = GGUi.label("", 21, GGUi.ACCENT, 3)
	GGUi.place(p3, _veh_name, Vector2(16, 8), Vector2(330, 28))
	_veh_line = GGUi.label("", 18, GGUi.TEXT, 3)
	GGUi.place(p3, _veh_line, Vector2(16, 36), Vector2(330, 26))
	_veh_bars["motor"] = _bar(p3, "Motor", Vector2(16, 66), 230.0)
	_veh_bars["druck"] = _bar(p3, "Druck", Vector2(16, 94), 230.0)
	_veh_bars["ladung"] = _bar(p3, "Ladung", Vector2(16, 122), 230.0)
	# Hinweise
	_hint = GGUi.hints([["Select", "Tablet"], ["Y", "Kamera"], ["B", "Fahrzeuge"], ["Start", "Pause"]], 16)
	GGUi.place_right(self, _hint, 1280.0 - 20.0, 800.0 - 50.0)
	# Meldungen
	_msg = GGUi.label("", 22, GGUi.TEXT, 5)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GGUi.place(self, _msg, Vector2(240, 800 - 230), Vector2(800, 34))
	_msg.modulate.a = 0.0


func _bar(parent: Control, name: String, pos: Vector2, w := 200.0) -> Array:
	var l := GGUi.label(name, 15, GGUi.DIM, 2)
	GGUi.place(parent, l, pos + Vector2(0, -2), Vector2(70, 22))
	var bg := GGUi.panel(Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.14), 4, 1, false)
	GGUi.place(parent, bg, pos + Vector2(72, 3), Vector2(w - 72 + 60, 14))
	var fill := GGUi.panel(GGUi.ACCENT, Color(1, 1, 1, 0.3), 4, 1, false)
	GGUi.place(parent, fill, pos + Vector2(72, 3), Vector2(8, 14))
	var txt := GGUi.label("", 13, GGUi.TEXT, 3)
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	GGUi.place(parent, txt, pos + Vector2(72, -1), Vector2(w - 72 + 56, 20))
	return [bg, fill, txt, l]


static func _set_bar(b: Array, v: float, text: String, col := GGUi.ACCENT) -> void:
	var bg := b[0] as Control
	var fill := b[1] as Panel
	fill.size.x = maxf(6.0, bg.size.x * clampf(v, 0.0, 1.0))
	(fill.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = col
	(b[2] as Label).text = text


static func _show_bar(b: Array, on: bool) -> void:
	for n in b:
		(n as Control).visible = on


func message(text: String) -> void:
	if _msgs.has(text) or (_msg.text == text and _msg_t > 0.0):
		return
	_msgs.append(text)


func update_hud(dt: float, state: GGState, plant: GGPlant, v: GGVehicle) -> void:
	# Meldungen
	if _msg_t > 0.0:
		_msg_t -= dt
		_msg.modulate.a = clampf(_msg_t / 0.4, 0.0, 1.0)
	elif not _msgs.is_empty():
		_msg.text = _msgs.pop_front()
		_msg_t = 3.2
		_msg.modulate.a = 1.0
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.1
	_money.text = GGDefs.money(state.money)
	_safe.text = "Tresor  %s" % GGDefs.grams(state.gold_safe)
	var arrow := ""
	if state.price_hist.size() >= 2:
		var d := float(state.price_hist[state.price_hist.size() - 1]) - float(state.price_hist[state.price_hist.size() - 2])
		arrow = " ▲" if d > 0.01 else (" ▼" if d < -0.01 else "")
	_price.text = "Goldkurs  %s €/g%s" % [("%.2f" % state.price).replace(".", ","), arrow]
	# Anlage
	_plant_state.text = plant.status_text()
	var warn := plant.blocked or plant.sluice_full
	_plant_state.add_theme_color_override("font_color", GGUi.RED if warn else (GGUi.GREEN if plant.running else GGUi.TEXT))
	_set_bar(_bars["bunker"], plant.hopper.fill(), "%s / %s m³" % [GGDefs.num1(plant.hopper.vol), GGDefs.num1(plant.hopper.cap)])
	var sf := plant.sluice_gold / maxf(plant.sluice_cap(), 1.0)
	_set_bar(_bars["rinne"], sf, GGDefs.grams(plant.sluice_gold), GGUi.RED if sf > 0.95 else GGUi.ACCENT)
	_show_bar(_bars["vorrat"], plant.bunker != null)
	if plant.bunker != null:
		_set_bar(_bars["vorrat"], plant.bunker.fill(), "%s m³" % GGDefs.num1(plant.bunker.vol))
	# Fahrzeug
	visible_vehicle(v != null)
	if v == null:
		return
	_veh_name.text = str(v.def["name"])
	var kmh := absf(v.speed_long) * 3.6
	var line := "%d km/h" % int(roundf(kmh))
	if not v.wheels.is_empty():
		line += "   Gang %s" % v.gear_text()
	if v.is_flipped():
		line = "Umgekippt – Pause → Bergen"
	_veh_line.text = line
	_set_bar(_veh_bars["motor"], clampf((v.engine_rpm - 600.0) / 1900.0, 0.0, 1.0), "%d U/min" % int(v.engine_rpm))
	var press := clampf(v.pressure, 0.0, 1.0)
	_show_bar(_veh_bars["druck"], v is GGExcavator or v is GGLoader or v is GGDozer)
	_set_bar(_veh_bars["druck"], press, "%d bar" % int(press * 350.0), GGUi.RED if press > 0.92 else GGUi.ACCENT)
	var lv := 0.0
	var cap := 1.0
	var kind := ""
	if v is GGExcavator:
		var e := v as GGExcavator
		lv = e.bucket_vol
		cap = e.cap
		kind = GGDefs.KIND_NAMES[e.main_kind()] if lv > 0.01 else ""
	elif v is GGLoader:
		var l := v as GGLoader
		lv = l.bucket_vol
		cap = l.cap
		kind = GGDefs.KIND_NAMES[l.main_kind()] if lv > 0.01 else ""
	elif v is GGTruck:
		var t := v as GGTruck
		lv = t.heap.vol
		cap = float(t.def["cap"])
		kind = GGDefs.KIND_NAMES[t.heap.main_kind()] if lv > 0.01 else ""
	elif v is GGDozer:
		var z := v as GGDozer
		lv = z.pushed
		cap = float(z.def["blade_w"]) * float(z.def["blade_h"]) * 1.5
		kind = "vor dem Schild"
	_set_bar(_veh_bars["ladung"], lv / maxf(cap, 0.01), "%s m³ %s" % [GGDefs.num1(lv), kind])


func visible_vehicle(on: bool) -> void:
	for n in [_veh_name, _veh_line]:
		(n as Control).get_parent().visible = on
