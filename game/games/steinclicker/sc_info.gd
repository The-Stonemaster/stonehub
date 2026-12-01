class_name SCInfo
extends Control
## Infotafel in der Mitte unten: zeigt, was gerade ausgewählt ist – den Stein (Wert eines Klopfers),
## ein Upgrade (Preis, Wirkung) oder ein Gebäude (Preis, Leistung je Stück und insgesamt, Anteil).

const RECT := Rect2(452, 318, 400, 384)

var game: SCGame
var mode := "stein"           ## "stein", "upgrade", "gebaeude"
var upgrade := {}
var building := 0
var font: Font
var _redraw_t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font


func show_stone() -> void:
	mode = "stein"
	queue_redraw()


func show_upgrade(u: Dictionary) -> void:
	mode = "upgrade"
	upgrade = u
	queue_redraw()


func show_building(b: int) -> void:
	mode = "gebaeude"
	building = b
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_redraw_t -= delta
	if _redraw_t <= 0.0:
		_redraw_t = 0.2
		queue_redraw()


func _text(p: Vector2, t: String, size := 18, col := StonehubStyle.TEXT, w := 368.0) -> void:
	draw_string(font, RECT.position + p, t, HORIZONTAL_ALIGNMENT_LEFT, w, size, col)


func _wrap(p: Vector2, t: String, size := 18, col := StonehubStyle.TEXT, lines := 4) -> void:
	draw_multiline_string(font, RECT.position + p, t, HORIZONTAL_ALIGNMENT_LEFT, 368.0, size, lines, col)


func _price(p: Vector2, price: float) -> void:
	var can := game.stones >= price
	draw_circle(RECT.position + p + Vector2(7, -7), 7.0, SCArt.STONE)
	_text(p + Vector2(20, 0), SCDefs.stones_count(price), 20, SCShop.OK_COL if can else SCShop.BAD_COL)


func _draw() -> void:
	if game == null:
		return
	SCArt.draw_glass(self, RECT)
	match mode:
		"upgrade":
			_draw_upgrade()
		"gebaeude":
			_draw_building()
		_:
			_draw_stone()


func _draw_stone() -> void:
	SCArt.draw_small_stone(self, RECT.position + Vector2(48, 50), 26.0, SCArt.STONE)
	_text(Vector2(92, 46), "Der Stein", 28)
	_text(Vector2(92, 72), "Klopf drauf – A oder antippen", 16, StonehubStyle.TEXT_DIM)
	var y := 118.0
	_text(Vector2(18, y), "Ein Klopfer bringt", 17, StonehubStyle.TEXT_DIM)
	_text(Vector2(200, y), SCDefs.stones_count(game.click_value(), 1), 19, SCUi.GOLD if game.has_buff("hammerrausch") else StonehubStyle.TEXT)
	y += 32
	_text(Vector2(18, y), "Geklopft (Zeitalter)", 17, StonehubStyle.TEXT_DIM)
	_text(Vector2(200, y), SCDefs.fmt(game.clicks_era) + "-mal", 19)
	y += 32
	_text(Vector2(18, y), "Von Hand gesammelt", 17, StonehubStyle.TEXT_DIM)
	_text(Vector2(200, y), SCDefs.fmt(game.hand_era), 19)
	y += 32
	_text(Vector2(18, y), "Meißel", 17, StonehubStyle.TEXT_DIM)
	_text(Vector2(200, y), "%d (je %s/s)" % [game.owned[0], SCDefs.fmt(game.meissel_each * game.global_mult, 1)], 19)
	y += 46
	if game.click_pct > 0.0:
		_wrap(Vector2(18, y), "Hämmer: jeder Klopfer bringt zusätzlich %s der Steine/s." % SCDefs.fmt_pct(game.click_pct), 16, StonehubStyle.TEXT_DIM, 2)
		y += 48
	_wrap(Vector2(18, y), "Ab und zu blitzt ein Goldstein auf. Schnell zugreifen – mit Y oder antippen!", 16, Color(SCUi.GOLD, 0.8), 3)


func _draw_upgrade() -> void:
	var u := upgrade
	if u.is_empty():
		_draw_stone()
		return
	var icon := Rect2(RECT.position + Vector2(16, 16), Vector2(64, 64))
	draw_style_box(SCArt.box(Color(0.05, 0.07, 0.1, 0.9), Color(1, 1, 1, 0.2), 10, 1), icon)
	SCArt.draw_icon(self, str(u["icon"]), icon.grow(-6), u.get("color", Color.WHITE))
	_text(Vector2(96, 44), str(u["name"]), 24)
	var kind := ""
	match str(u["kind"]):
		"geb":
			kind = "Gebäude-Upgrade · Stufe %d" % (int(u["tier"]) + 1)
		"x2", "plus", "plusmul":
			kind = "Meißel und Klopfen"
		"hammer":
			kind = "Hammer"
		"sorte":
			kind = "Steinsorte"
		"gold":
			kind = "Goldstein"
	_text(Vector2(96, 70), kind, 16, StonehubStyle.TEXT_DIM)
	_price(Vector2(18, 122), game.upgrade_price(u))
	_wrap(Vector2(18, 164), str(u["desc"]), 19, StonehubStyle.TEXT, 4)
	var y := 270.0
	if str(u["kind"]) == "geb":
		var b := int(u["b"])
		_wrap(Vector2(18, y), "%s erzeugen jetzt %s Steine/s." % [SCDefs.BUILDINGS[b]["plural"],
			SCDefs.fmt(game.building_cps[b] * game.global_mult, 1)], 16, StonehubStyle.TEXT_DIM, 2)
	_text(Vector2(18, 360), "A: Kaufen" if game.stones >= game.upgrade_price(u) else "Noch zu teuer", 16,
		StonehubStyle.ACCENT if game.stones >= game.upgrade_price(u) else StonehubStyle.TEXT_DIM)


func _draw_building() -> void:
	var b := building
	var bd: Dictionary = SCDefs.BUILDINGS[b]
	var icon := Rect2(RECT.position + Vector2(16, 16), Vector2(64, 64))
	draw_style_box(SCArt.box(Color(0.05, 0.07, 0.1, 0.9), Color(1, 1, 1, 0.2), 10, 1), icon)
	SCArt.draw_icon(self, str(bd["key"]), icon.grow(-6))
	_text(Vector2(96, 44), str(bd["name"]), 26)
	_text(Vector2(96, 70), "Besitzt du: %d" % game.owned[b], 16, StonehubStyle.TEXT_DIM)
	_price(Vector2(18, 122), game.building_price(b))
	if game.buy_amount > 1:
		_text(Vector2(250, 122), "für %d Stück" % game.buy_amount, 16, StonehubStyle.TEXT_DIM)
	_wrap(Vector2(18, 164), str(bd["desc"]), 19, StonehubStyle.TEXT, 2)
	var each := 0.0
	if game.owned[b] > 0:
		each = game.building_cps[b] / game.owned[b] * game.global_mult
	elif b == 0:
		each = game.meissel_each * game.global_mult
	else:
		each = float(bd["cps"]) * game.global_mult
	var y := 236.0
	_text(Vector2(18, y), "Jedes Stück", 17, StonehubStyle.TEXT_DIM)
	_text(Vector2(190, y), SCDefs.fmt(each, 1) + " Steine/s", 18)
	y += 30
	if game.owned[b] > 0:
		_text(Vector2(18, y), "Alle zusammen", 17, StonehubStyle.TEXT_DIM)
		_text(Vector2(190, y), SCDefs.fmt(game.building_cps[b] * game.global_mult, 1) + " Steine/s", 18)
		y += 30
		_text(Vector2(18, y), "Anteil", 17, StonehubStyle.TEXT_DIM)
		_text(Vector2(190, y), SCDefs.fmt_pct(game.building_share(b)) + " der Produktion", 18)
	var can := game.stones >= game.building_price(b)
	_text(Vector2(18, 360), ("A: Kaufen (×%d)" % game.buy_amount) if can else "Noch zu teuer · X: Menge ändern", 16,
		StonehubStyle.ACCENT if can else StonehubStyle.TEXT_DIM)
