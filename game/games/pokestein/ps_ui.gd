class_name PSUI
extends RefCounted
## Zeichenhilfen für die Oberfläche von Pokestein im 320 × 200-Bild, im Stonehub-Stil (dunkle, leicht
## durchscheinende Panels, Blattgrün als Akzent, helle Pixelschrift mit dunklem Schatten).

const PANEL := Color(0.055, 0.085, 0.07, 0.94)
const PANEL_LIGHT := Color(0.10, 0.15, 0.12, 0.96)
const BORDER := Color(0.47, 0.82, 0.55, 0.55)
const ACCENT := Color8(120, 208, 140)
const TEXT := Color8(234, 243, 236)
const DIM := Color8(141, 168, 150)
const SHADOW := Color(0, 0, 0, 0.6)
const GOLD := Color8(255, 216, 110)
const RED := Color8(240, 110, 100)
const BLUE := Color8(120, 180, 250)


static func panel(ci: CanvasItem, r: Rect2, fill: Color = PANEL, border: Color = BORDER) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	ci.draw_rect(Rect2(x + 2, y, w - 4, h), fill)
	ci.draw_rect(Rect2(x, y + 2, 2, h - 4), fill)
	ci.draw_rect(Rect2(x + w - 2, y + 2, 2, h - 4), fill)
	ci.draw_rect(Rect2(x + 2, y, w - 4, 1), border)
	ci.draw_rect(Rect2(x + 2, y + h - 1, w - 4, 1), border)
	ci.draw_rect(Rect2(x, y + 2, 1, h - 4), border)
	ci.draw_rect(Rect2(x + w - 1, y + 2, 1, h - 4), border)
	ci.draw_rect(Rect2(x + 1, y + 1, 1, 1), border)
	ci.draw_rect(Rect2(x + w - 2, y + 1, 1, 1), border)
	ci.draw_rect(Rect2(x + 1, y + h - 2, 1, 1), border)
	ci.draw_rect(Rect2(x + w - 2, y + h - 2, 1, 1), border)


## Auswahlbalken wie im Stonehub-Hauptmenü
static func highlight(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, Color(ACCENT, 0.18))
	ci.draw_rect(Rect2(r.position, Vector2(2, r.size.y)), ACCENT)


static func text(ci: CanvasItem, pos: Vector2, s: String, col: Color = TEXT, al: int = PSText.Align.LEFT) -> void:
	PSText.draw_aligned(ci, pos, s, col, SHADOW, al)


static func text_plain(ci: CanvasItem, pos: Vector2, s: String, col: Color = TEXT, al: int = PSText.Align.LEFT) -> void:
	PSText.draw_aligned(ci, pos, s, col, Color(0, 0, 0, 0), al)


static func hp_color(ratio: float) -> Color:
	if ratio > 0.5:
		return Color8(96, 214, 120)
	if ratio > 0.2:
		return Color8(236, 196, 60)
	return Color8(232, 84, 72)


static func bar(ci: CanvasItem, r: Rect2, ratio: float, col: Color) -> void:
	ci.draw_rect(r, Color(0, 0, 0, 0.55))
	ci.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, r.size.y - 2)), Color(0.18, 0.22, 0.2))
	var fw := floorf((r.size.x - 2) * clampf(ratio, 0.0, 1.0))
	if fw > 0:
		ci.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(fw, r.size.y - 2)), col)
		ci.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(fw, 1)), col.lightened(0.35))


static func hp_bar(ci: CanvasItem, pos: Vector2, w: float, ratio: float) -> void:
	text_plain(ci, pos + Vector2(0, -2), "LP", GOLD)
	bar(ci, Rect2(pos + Vector2(11, 0), Vector2(w - 11, 5)), ratio, hp_color(ratio))


static func type_badge(ci: CanvasItem, pos: Vector2, t: String, w: float = 34.0) -> void:
	var c: Color = PSDefs.TYPE_COLORS.get(t, Color.GRAY)
	ci.draw_rect(Rect2(pos + Vector2(1, 0), Vector2(w - 2, 11)), c.darkened(0.15))
	ci.draw_rect(Rect2(pos + Vector2(0, 1), Vector2(w, 9)), c.darkened(0.15))
	ci.draw_rect(Rect2(pos + Vector2(1, 1), Vector2(w - 2, 4)), c)
	PSText.draw_aligned(ci, pos + Vector2(w / 2.0, 1), t, Color8(255, 255, 255), Color(0, 0, 0, 0.45), PSText.Align.CENTER)


static func status_badge(ci: CanvasItem, pos: Vector2, st: String) -> void:
	if st == "":
		return
	var c: Color = PSDefs.STATUS_COLORS[st]
	ci.draw_rect(Rect2(pos, Vector2(19, 9)), c.darkened(0.2))
	ci.draw_rect(Rect2(pos + Vector2(1, 1), Vector2(17, 7)), c)
	PSText.draw_aligned(ci, pos + Vector2(10, 0), String(PSDefs.STATUS_SHORT[st]), Color8(255, 255, 255), Color(0, 0, 0, 0.4), PSText.Align.CENTER)


## Knopf-Hinweis (Kreis mit Buchstabe, Text daneben); liefert die Breite
static func button(ci: CanvasItem, pos: Vector2, btn: String, label: String) -> float:
	ci.draw_circle(pos + Vector2(5, 5), 5.5, Color(1, 1, 1, 0.16))
	ci.draw_arc(pos + Vector2(5, 5), 5.5, 0, TAU, 16, Color(1, 1, 1, 0.45), 1.0)
	PSText.draw_aligned(ci, pos + Vector2(5.5, 1), btn, TEXT, Color(0, 0, 0, 0), PSText.Align.CENTER)
	PSText.draw_aligned(ci, pos + Vector2(14, 1), label, DIM, SHADOW)
	return 14.0 + PSFont.width(PSFont.normalize(label)) + 10.0


## Sonne/Mond-Symbol (7 × 7)
static func phase_icon(ci: CanvasItem, pos: Vector2, phase: String) -> void:
	match phase:
		"tag":
			ci.draw_circle(pos + Vector2(3.5, 3.5), 2.6, GOLD)
			for k in 8:
				var a := k * TAU / 8.0
				ci.draw_rect(Rect2((pos + Vector2(3.5, 3.5) + Vector2(cos(a), sin(a)) * 4.0).floor(), Vector2(1, 1)), GOLD)
		"nacht":
			ci.draw_circle(pos + Vector2(3.5, 3.5), 3.2, Color8(220, 226, 255))
			ci.draw_circle(pos + Vector2(5.0, 2.5), 2.6, PANEL)
		"morgen", "abend":
			ci.draw_circle(pos + Vector2(3.5, 4.5), 2.6, Color8(255, 170, 110))
			ci.draw_rect(Rect2(pos + Vector2(0, 5), Vector2(8, 3)), PANEL)
			ci.draw_rect(Rect2(pos + Vector2(0, 5), Vector2(8, 1)), Color8(255, 170, 110))
		_:
			ci.draw_rect(Rect2(pos + Vector2(1, 1), Vector2(6, 6)), Color8(150, 120, 90))
			ci.draw_rect(Rect2(pos + Vector2(2, 3), Vector2(4, 4)), Color8(40, 30, 26))


## Kleiner Pfeil nach oben/unten für Wertänderungen
static func arrow(ci: CanvasItem, pos: Vector2, up: bool, col: Color) -> void:
	for k in 3:
		var y := pos.y + (k if up else 2 - k)
		ci.draw_rect(Rect2(pos.x + 2 - k, y, 1 + k * 2, 1), col)
	ci.draw_rect(Rect2(pos.x + 2, pos.y + (3 if up else -2), 1, 2), col)
