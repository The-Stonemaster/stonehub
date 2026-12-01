class_name SCHud
extends Control
## Anzeige von Steinclicker: Steinzähler und Steine/s links oben, laufende Effekte der Goldsteine unter dem
## Stein, das Nachrichtenband oben in der Mitte und Einblendungen (Erfolge, Goldsteine, Willkommen zurück).

const COUNTER_X := 0.0
const COUNTER_W := 440.0
const BUFF_Y := 606.0
const TICKER := Rect2(452, 14, 400, 46)
const TICKER_SPEED := 70.0

## Nachrichten fürs Band: [ab so vielen Steinen insgesamt, Text]
const NEWS := [
	[0.0, "Ortsansässiger Mensch klopft auf Stein. Nachbarn ratlos."],
	[0.0, "Geologen bestätigen: Dieser Stein ist ein Stein."],
	[0.0, "Umfrage: 9 von 10 Steinen fühlen sich gern beklopft."],
	[50.0, "Erster Meißel gesichtet. Experten sprechen von einer Revolution."],
	[300.0, "Steinmetz-Innung meldet Rekordnachfrage nach Fäusteln."],
	[1000.0, "Kiespreise im Keller – „Wir haben einfach zu viele“, sagt ein Händler."],
	[5000.0, "Wanderer stolpert über Steinhaufen, bleibt aber gelassen."],
	[20000.0, "Steinbruch erhält Auszeichnung für „schönste Felswand des Jahres“."],
	[100000.0, "Brecherwerk-Nachbarn klagen über Lärm, freuen sich aber über Kies."],
	[500000.0, "Neuer Trend: Steine als Haustiere. Fütterung bleibt umstritten."],
	[2.0e6, "Sprengmeister verspricht: „Diesmal nur ein kleiner Knall.“"],
	[1.0e7, "Ganze Bergkette über Nacht verschwunden. Polizei vermutet Tunnelbohrer."],
	[1.0e8, "Wetterdienst warnt vor Steinschauern im Tagesverlauf."],
	[5.0e8, "Vulkan in Betrieb genommen. Anwohner erhalten Sonnenschirme."],
	[1.0e10, "Tiefenbohrung erreicht den Erdmantel – „Es ist warm hier unten.“"],
	[1.0e11, "Sternschnuppe gefangen. Wunsch: noch mehr Steine."],
	[1.0e12, "Asteroidengürtel offiziell zum Steinbruch erklärt."],
	[1.0e13, "Planetenschmiede liefert ersten Mond. Kunde reklamiert die Krater."],
	[1.0e14, "Zeitbrunnen bringt Steinzeit-Steine zurück. Sie sind erstaunlich modern."],
	[1.0e15, "Physiker begeistert: Neutronenpresse macht Sternenstaub griffig."],
	[1.0e16, "Kristalle singen jetzt im Chor. Leider nur ein Lied."],
	[1.0e17, "Urknall-Labor startet neues Universum. Erstes Ergebnis: ein Stein."],
	[1.0e18, "Die Menschheit fragt sich: Wohin mit all den Steinen?"],
	[1.0e20, "Galaxien werden knapp. Steine nicht."],
	[0.0, "Tipp: X wechselt die Kaufmenge zwischen 1, 10 und 100."],
	[0.0, "Tipp: Mit LB und RB springst du zwischen Stein, Upgrades und Gebäuden."],
	[0.0, "Tipp: Select zeigt Erfolge, Statistik und das Urgestein."],
	[1.0e9, "Tipp: Ein neues Zeitalter bringt Urgestein – und jede Stufe +1 % Steine/s."],
	[0.0, "Neue Studie: Klopfen entspannt. Steine sehen das anders."],
	[10000.0, "Kieselsteine fordern mehr Anerkennung. Gespräche laufen."],
	[3.0e6, "Baumarkt meldet: Hämmer ausverkauft."],
	[1.0e9, "Steinclicker-Index steigt erneut. Börse ratlos."],
]

var game: SCGame
var font: Font
var ticker_label: Label
var ticker_clip: Control
var toast_layer: Control
var _ticker_x := 0.0
var _news_i := -1
var _toasts: Array[Dictionary] = []    ## {title, text, kind, life}
var _toast_t := 0.0
var _redraw_t := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font
	_rng.randomize()
	ticker_clip = Control.new()
	ticker_clip.position = TICKER.position + Vector2(12, 0)
	ticker_clip.size = TICKER.size - Vector2(24, 0)
	ticker_clip.clip_contents = true
	ticker_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticker_clip.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(ticker_clip)
	ticker_label = SCUi.label("", 18, Color8(230, 222, 205))
	ticker_label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ticker_label.position = Vector2(ticker_clip.size.x, 10)
	ticker_clip.add_child(ticker_label)
	toast_layer = Control.new()
	toast_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	toast_layer.draw.connect(_draw_toast)
	add_child(toast_layer)


func reset_ticker() -> void:
	_news_i = -1
	_next_news()


func _next_news() -> void:
	var options: Array[int] = []
	var total := game.all_time if game != null else 0.0
	for i in NEWS.size():
		if total >= float(NEWS[i][0]) and i != _news_i:
			options.append(i)
	# Neuere Meldungen bevorzugen
	var best := options[0] if not options.is_empty() else 0
	if not options.is_empty():
		best = options[_rng.randi() % options.size()]
		if _rng.randf() < 0.45:
			var top := -1.0
			for i in options:
				if float(NEWS[i][0]) > top:
					top = float(NEWS[i][0])
					best = i
			if best == _news_i:
				best = options[_rng.randi() % options.size()]
	_news_i = best
	ticker_label.text = str(NEWS[best][1])
	ticker_label.reset_size()
	_ticker_x = ticker_clip.size.x + 10.0
	ticker_label.position.x = _ticker_x


## Einblendung oben: kind "erfolg", "gold", "info"
func toast(title: String, text: String, kind := "info", time := 3.4) -> void:
	_toasts.append({"title": title, "text": text, "kind": kind, "life": time, "time": time})
	if _toasts.size() > 6:
		_toasts.pop_front()


func clear_toasts() -> void:
	_toasts.clear()
	toast_layer.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_ticker_x -= TICKER_SPEED * delta
	ticker_label.position.x = roundf(_ticker_x)
	if _ticker_x < -ticker_label.size.x - 20.0:
		_next_news()
	if not _toasts.is_empty():
		_toasts[0]["life"] = float(_toasts[0]["life"]) - delta
		if float(_toasts[0]["life"]) <= 0.0:
			_toasts.pop_front()
		toast_layer.queue_redraw()
	_redraw_t -= delta
	if _redraw_t <= 0.0:
		_redraw_t = 1.0 / 30.0
		queue_redraw()


func _draw() -> void:
	if game == null:
		return
	# Nachrichtenband
	SCArt.draw_glass(self, TICKER, Color(1, 1, 1, 0.12), 10)
	# Zähler
	var s := SCDefs.fmt(game.stones)
	var size := 48 if s.length() <= 11 else (40 if s.length() <= 14 else 34)
	var p := Vector2(COUNTER_X, 92)
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, COUNTER_W, size, 8, Color(0, 0, 0, 0.55))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, COUNTER_W, size, StonehubStyle.TEXT)
	draw_string(font, Vector2(COUNTER_X, 126), "Steine", HORIZONTAL_ALIGNMENT_CENTER, COUNTER_W, 24, Color8(200, 205, 215))
	var cps_text := "je Sekunde: " + SCDefs.fmt(game.cps, 1)
	var col := StonehubStyle.TEXT_DIM
	if game.has_buff("goldader"):
		cps_text += "  (× 7)"
		col = SCUi.GOLD
	draw_string(font, Vector2(COUNTER_X, 162), cps_text, HORIZONTAL_ALIGNMENT_CENTER, COUNTER_W, 21, col)
	_draw_buffs()


func _draw_buffs() -> void:
	var n := game.buffs.size()
	if n == 0:
		return
	var w := 200.0
	var x0 := COUNTER_W * 0.5 - (n * w + (n - 1) * 10.0) * 0.5
	for i in n:
		var b: Dictionary = game.buffs[i]
		var r := Rect2(x0 + i * (w + 10.0), BUFF_Y, w, 46)
		var frenzy := str(b["typ"]) == "goldader"
		var col := SCUi.GOLD if frenzy else Color8(255, 140, 100)
		draw_style_box(SCArt.box(Color(0.06, 0.05, 0.03, 0.85), Color(col, 0.8), 10, 2), r)
		var frac := clampf(float(b["rest"]) / maxf(float(b["dauer"]), 0.01), 0.0, 1.0)
		draw_rect(Rect2(r.position + Vector2(6, 38), Vector2((r.size.x - 12) * frac, 3)), col)
		draw_string(font, r.position + Vector2(12, 24), "Goldader × 7" if frenzy else "Hammerrausch × 777",
			HORIZONTAL_ALIGNMENT_LEFT, w - 60, 16, col)
		draw_string(font, r.position + Vector2(0, 24), "%d s" % int(ceilf(float(b["rest"]))), HORIZONTAL_ALIGNMENT_RIGHT, w - 10, 16, StonehubStyle.TEXT)


func _draw_toast() -> void:
	if _toasts.is_empty():
		return
	var t: Dictionary = _toasts[0]
	var life: float = t["life"]
	var total: float = t["time"]
	var k := minf(1.0, minf((total - life) * 5.0, life * 4.0))
	var w := 560.0
	var r := Rect2(640 - w * 0.5, lerpf(-90.0, 16.0, k), w, 74)
	var col := StonehubStyle.ACCENT
	match str(t["kind"]):
		"erfolg":
			col = SCUi.GOLD
		"gold":
			col = Color8(255, 200, 80)
	toast_layer.draw_style_box(SCArt.box(Color(0.03, 0.05, 0.08, 1.0), col, 14, 2), r)
	if str(t["kind"]) == "erfolg":
		SCArt.draw_icon(toast_layer, "gold", Rect2(r.position + Vector2(12, 13), Vector2(48, 48)))
	elif str(t["kind"]) == "gold":
		SCArt.draw_gold(toast_layer, r.position + Vector2(36, 37), 15.0, _t, 1.0)
	else:
		SCArt.draw_small_stone(toast_layer, r.position + Vector2(36, 39), 18.0, SCArt.STONE)
	toast_layer.draw_string(font, r.position + Vector2(74, 31), str(t["title"]), HORIZONTAL_ALIGNMENT_LEFT, w - 90, 22, col)
	toast_layer.draw_string(font, r.position + Vector2(74, 58), str(t["text"]), HORIZONTAL_ALIGNMENT_LEFT, w - 90, 17, StonehubStyle.TEXT)
