class_name KWFinds
extends RefCounted
## Bilder der sechzehn Fundstücke fürs Fundbüro (gezeichnet, ca. 160 px hoch).


static func paint(ci: CanvasItem, c: Vector2, i: int, have: bool) -> void:
	KWArt.ellipse(ci, c + Vector2(0, 82), 80, 16, Color(0, 0, 0, 0.18), 24)
	if not have:
		KWUi.text(ci, c + Vector2(-60, 40), "?", 120, Color(KWUi.INK, 0.35), HORIZONTAL_ALIGNMENT_CENTER, 120)
		return
	var ink := KWUi.INK
	var gold := Color8(236, 182, 74)
	var red := KWUi.CORAL
	match i:
		0:
			ci.draw_arc(c + Vector2(0, -66), 14, 0, TAU, 20, gold, 6.0)
			ci.draw_circle(c, 58, ink)
			ci.draw_circle(c, 54, gold)
			ci.draw_circle(c, 44, KWUi.CREAM)
			for k in 12:
				var v := Vector2.from_angle(k * TAU / 12)
				ci.draw_line(c + v * 36, c + v * 42, ink, 3.0)
			ci.draw_line(c, c + Vector2(-22, -14), ink, 5.0)
			ci.draw_line(c, c + Vector2(8, -32), red, 4.0)
		1:
			KWArt.poly(ci, [c + Vector2(-30, -74), c + Vector2(18, -74), c + Vector2(20, 26), c + Vector2(66, 44), c + Vector2(68, 72), c + Vector2(-32, 72)], Color8(92, 160, 90))
			ci.draw_rect(Rect2(c + Vector2(-34, -78), Vector2(56, 14)), Color8(60, 116, 64))
			ci.draw_rect(Rect2(c + Vector2(-34, 70), Vector2(104, 12)), ink)
		2:
			KWArt.poly(ci, [c + Vector2(-32, 80), c + Vector2(-32, -20), c + Vector2(-12, -46), c + Vector2(-12, -76), c + Vector2(12, -76), c + Vector2(12, -46), c + Vector2(32, -20), c + Vector2(32, 80)], Color8(120, 196, 160))
			ci.draw_rect(Rect2(c + Vector2(-18, -18), Vector2(36, 82)), KWUi.CREAM)
			for k in 6:
				ci.draw_line(c + Vector2(-12, -8 + k * 12), c + Vector2(12 - k % 3 * 5, -8 + k * 12), ink, 2.0)
			ci.draw_rect(Rect2(c + Vector2(-10, -90), Vector2(20, 20)), Color8(186, 130, 86))
		3:
			ci.draw_rect(Rect2(c + Vector2(-60, 0), Vector2(120, 78)), Color8(150, 84, 90))
			ci.draw_rect(Rect2(c + Vector2(-60, 30), Vector2(120, 8)), gold)
			KWArt.poly(ci, [c + Vector2(-60, 0), c + Vector2(-44, -46), c + Vector2(76, -46), c + Vector2(60, 0)], Color8(186, 108, 112))
			ci.draw_line(c + Vector2(0, 0), c + Vector2(0, -34), ink, 4.0)
			ci.draw_circle(c + Vector2(0, -42), 11, KWUi.CREAM)
			KWArt.poly(ci, [c + Vector2(-18, -4), c + Vector2(0, -32), c + Vector2(18, -4)], red)
		4:
			ci.draw_circle(c, 64, ink)
			ci.draw_circle(c, 60, gold)
			ci.draw_circle(c, 48, KWUi.CREAM)
			KWArt.poly(ci, [c + Vector2(26, -30), c + Vector2(8, 9), c + Vector2(-8, -9)], red)
			KWArt.poly(ci, [c + Vector2(-26, 30), c + Vector2(8, 9), c + Vector2(-8, -9)], ink)
			ci.draw_circle(c, 5, gold)
		5:
			ci.draw_circle(c + Vector2(0, -8), 62, Color8(200, 234, 240))
			KWArt.ellipse(ci, c + Vector2(0, 34), 46, 14, Color.WHITE, 20)
			ci.draw_line(c + Vector2(0, 34), c + Vector2(0, -28), Color8(92, 160, 90), 18.0)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0, 10), c + Vector2(26, 10), c + Vector2(26, -14)]), Color8(92, 160, 90), 11.0)
			for k in 12:
				ci.draw_circle(c + Vector2((k * 37) % 90 - 45, (k * 53) % 76 - 54), 3.5, Color.WHITE)
			KWArt.poly(ci, [c + Vector2(-48, 46), c + Vector2(48, 46), c + Vector2(58, 80), c + Vector2(-58, 80)], Color8(150, 84, 90))
		6:
			KWArt.poly(ci, [c + Vector2(-34, 60), c + Vector2(-20, 6), c + Vector2(-44, -10), c + Vector2(-36, -32), c + Vector2(2, -66), c + Vector2(8, -80), c + Vector2(22, -62), c + Vector2(36, -20), c + Vector2(30, 60)], KWUi.CREAM)
			ci.draw_circle(c + Vector2(-4, -34), 5, ink)
			ci.draw_circle(c + Vector2(-20, -16), 12, Color(1, 0.4, 0.3, 0.5))
			ci.draw_rect(Rect2(c + Vector2(-44, 58), Vector2(88, 20)), Color8(214, 190, 150))
		7:
			ci.draw_circle(c, 60, ink)
			ci.draw_circle(c, 57, Color8(250, 250, 246))
			ci.draw_circle(c + Vector2(14, -4), 28, Color8(70, 160, 180))
			ci.draw_circle(c + Vector2(14, -4), 14, ink)
			ci.draw_circle(c + Vector2(22, -14), 6, Color.WHITE)
		8:
			KWArt.poly(ci, [c + Vector2(-40, -70), c + Vector2(40, -70), c + Vector2(28, -8), c + Vector2(8, 14), c + Vector2(8, 46), c + Vector2(-8, 46), c + Vector2(-8, 14), c + Vector2(-28, -8)], gold)
			ci.draw_arc(c + Vector2(-42, -44), 18, PI * 0.4, PI * 1.6, 14, gold, 7.0)
			ci.draw_arc(c + Vector2(42, -44), 18, -PI * 0.6, PI * 0.6, 14, gold, 7.0)
			ci.draw_rect(Rect2(c + Vector2(-34, 46), Vector2(68, 32)), Color8(150, 84, 90))
			KWArt.ellipse(ci, c + Vector2(-3, -38), 18, 8, Color8(70, 142, 164))
			KWArt.poly(ci, [c + Vector2(12, -38), c + Vector2(26, -47), c + Vector2(26, -29)], Color8(70, 142, 164))
		9:
			ci.draw_arc(c + Vector2(48, 8), 24, -PI * 0.5, PI * 0.5, 16, red, 9.0)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-44, 20), c + Vector2(-66, 0), c + Vector2(-78, -24)]), red, 13.0)
			KWArt.ellipse(ci, c + Vector2(0, 14), 52, 44, red, 24)
			KWArt.ellipse(ci, c + Vector2(0, 56), 32, 9, ink, 20)
			KWArt.ellipse(ci, c + Vector2(0, -26), 26, 8, red.darkened(0.2), 18)
			ci.draw_circle(c + Vector2(0, -40), 8, gold)
		10:
			KWArt.poly(ci, [c + Vector2(-78, -46), c + Vector2(-26, -58), c + Vector2(26, -46), c + Vector2(78, -58), c + Vector2(78, 50), c + Vector2(26, 62), c + Vector2(-26, 50), c + Vector2(-78, 62)], Color8(238, 212, 160))
			for k in 8:
				ci.draw_circle(c + Vector2(-58 + k * 14, 34 - sin(k * 0.9) * 26), 3, ink)
			ci.draw_line(c + Vector2(42, -30), c + Vector2(62, -8), red, 7.0)
			ci.draw_line(c + Vector2(62, -30), c + Vector2(42, -8), red, 7.0)
		11:
			KWArt.ellipse(ci, c + Vector2(0, 30), 60, 40, Color8(112, 184, 104), 24)
			for s: float in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(s * 28, -14), 19, Color8(112, 184, 104))
				ci.draw_circle(c + Vector2(s * 28, -16), 11, KWUi.CREAM)
				ci.draw_circle(c + Vector2(s * 28, -16), 5, ink)
			ci.draw_arc(c + Vector2(0, 18), 32, 0.3, PI - 0.3, 16, ink, 4.0)
			ci.draw_line(c + Vector2(58, 28), c + Vector2(82, 28), gold, 7.0)
			ci.draw_rect(Rect2(c + Vector2(78, 12), Vector2(9, 32)), gold)
		12:
			for s: float in [-1.0, 1.0]:
				KWArt.poly(ci, [c + Vector2(s * 10, -40), c + Vector2(s * 46, -40), c + Vector2(s * 60, 44), c + Vector2(s * 8, 44)], KWUi.CREAM)
				KWArt.ellipse(ci, c + Vector2(s * 34, 44), 27, 10, Color8(70, 160, 180), 18)
				ci.draw_rect(Rect2(c + Vector2(s * 28 - 20, -52), Vector2(40, 14)), gold)
			ci.draw_rect(Rect2(c + Vector2(-12, -18), Vector2(24, 14)), gold)
		13:
			ci.draw_rect(Rect2(c + Vector2(-48, -66), Vector2(100, 136)), KWUi.CREAM)
			ci.draw_rect(Rect2(c + Vector2(-54, -72), Vector2(100, 138)), Color8(58, 92, 140))
			ci.draw_rect(Rect2(c + Vector2(-54, -72), Vector2(16, 138)), Color8(40, 66, 108))
			ci.draw_arc(c + Vector2(4, -8), 18, 0.2, PI - 0.2, 14, gold, 6.0)
			ci.draw_line(c + Vector2(4, -42), c + Vector2(4, 10), gold, 6.0)
			ci.draw_line(c + Vector2(-10, -28), c + Vector2(18, -28), gold, 6.0)
		14:
			ci.draw_line(c + Vector2(0, -88), c + Vector2(6, -30), gold, 5.0)
			for k in 5:
				var q := c + Vector2(-68 + k * 34, -6 + absf(k - 2.0) * -8 + k * 4)
				ci.draw_line(c + Vector2(6, -26), q + Vector2(0, 22), gold, 6.0)
				ci.draw_rect(Rect2(q + Vector2(-5, -6), Vector2(10, 26)), KWUi.CREAM)
				KWArt.ellipse(ci, q + Vector2(0, -12), 5, 9, Color8(255, 170, 70), 10)
				ci.draw_circle(q + Vector2(0, 38), 6, Color8(150, 214, 230))
		15:
			ci.draw_line(c + Vector2(48, -84), c + Vector2(-12, 26), Color8(170, 116, 60), 10.0)
			KWArt.poly(ci, [c + Vector2(-34, 12), c + Vector2(12, 38), c + Vector2(-12, 82), c + Vector2(-74, 50)], gold)
			for k in 5:
				ci.draw_line((c + Vector2(-34, 12)).lerp(c + Vector2(12, 38), k / 4.0), (c + Vector2(-74, 50)).lerp(c + Vector2(-12, 82), k / 4.0), Color8(196, 134, 40), 2.5)
			ci.draw_line(c + Vector2(-34, 12), c + Vector2(12, 38), red, 9.0)
			for k in 4:
				KWUi.star(ci, c + Vector2(-60 + k * 38, -40 + (k % 2) * 30), 8, Color.WHITE)
