class_name PSTafelScreen
extends PSScreen
## Der Urstein mit seinen acht Tafelstücken und den Kapiteln von Uras Geschichte (übersetzt von Prof. Feldspat).
## Modus "view": Kapitel wählen und lesen. Modus "reveal": ein neues Stück fliegt an seinen Platz, dann das Kapitel.

const CHAPTERS := [
	["Der erste Gefährte", "Ich bin Ura vom Clan am Kieselbach. Ich ritze diese Zeichen, damit man sich erinnert.\nIm Winter meines siebten Jahres fand ich im Schnee ein kleines Wesen mit einem Rücken voll Moos. Es zitterte. Ich trug es ans Feuer und teilte mein Fell mit ihm.\nAls der Frühling kam, ging es nicht fort. Es folgte mir zum Bach, in den Wald und wieder zurück. Die Alten sagten: Ein Wesen bleibt nur bei dem, der es nicht festhält.\nSo wurde es mein Gefährte. Und ich wurde seine."],
	["Der Kreis im Moor", "Im Moor stehen die Steine im Kreis. Dort trafen sich die Clans, wenn der Mond rund war.\nWir brachten unsere Gefährten mit. Sie maßen ihre Kräfte – nicht um zu verletzen, sondern um zu zeigen, wer sie sind. Wer verlor, wurde nicht ausgelacht. Wer gewann, teilte das Feuer.\nBrin, die Weise, sagte: Ein Kampf ist ein Gespräch ohne Worte. Seitdem höre ich genauer hin.\nIn jener Nacht sangen die Steine. Wer nicht glaubt, dass Steine singen, war nie im Moor, wenn die Sterne wachen."],
	["Licht in der Tiefe", "Unter dem Wald liegt eine Höhle voller Licht. Die Kristalle dort leuchten von selbst, wie Glut, die nicht wärmt.\nOru zeigte mir die Bilder an den Wänden. Er malte jeden Gefährten, der je mit uns ging, damit keiner vergessen wird.\nIch malte meinen Gefährten dazu, mit dem Moos auf dem Rücken. Oru lachte und sagte, es sehe aus wie ein Hügel mit Beinen.\nSeit jenem Tag weiß ich: Was man malt, stirbt nicht ganz."],
	["Das große Wasser", "Wir wanderten, bis das Land aufhörte. Vor uns lag Wasser ohne Ende, das kam und ging wie Atem.\nDie Leute vom Wasser fingen Fische mit ihren Gefährten. Wela, die Fischerin, schwamm mit einem Wesen, das Blitze in sich trug.\nSie lehrte mich, dass das Wasser nicht unser Feind ist, wenn man seinen Rhythmus kennt. Manche Wesen schlafen bei Tag und wachen bei Nacht. Alles hat seine Zeit.\nDas Meer habe ich nie wieder vergessen. Manchmal höre ich es noch im Schlaf."],
	["Der Feuerberg", "In meinem zwanzigsten Sommer spie der Berg Feuer. Asche fiel wie schwarzer Schnee, und die Erde bebte drei Tage lang.\nKaan, der Feuerhüter, führte die Clans durch die glühenden Täler. Die Gefährten trugen die Alten und die Kinder. Die Feuerwesen gingen voran, denn die Glut tat ihnen nichts.\nNiemand blieb zurück. Als wir am anderen Ufer ankamen, waren wir nicht mehr viele Clans, sondern einer.\nSeitdem tragen wir das Zeichen der Flamme auf der Stirn."],
	["Der lange Winter", "Dann kam der Winter, der nicht enden wollte. Neun Monde lang lag Schnee.\nSiku, die Jägerin, kannte die Wege durch das Eis. Die Wollnashörner trugen die Kinder auf ihren Rücken, und die Feuerwesen hielten die Höhlen warm.\nViele Gefährten gingen in diesem Winter fort, und viele von uns. Wir legten sie in die Erde und gaben ihnen Steine mit, damit sie den Weg finden.\nAls endlich der Frühling kam, weinten wir und lachten zugleich."],
	["Die Sterne", "Ich bin alt geworden. Mein erster Gefährte schläft seit vielen Wintern im Hügel am Bach.\nTor, der Sternenseher, sagte mir: Die Sterne sind die Augen derer, die vor uns gingen. Acht Sterne leuchten über Felsmark, für acht Orte, an denen Gefährten ruhen.\nIch habe meinen Stein in acht Stücke geteilt und sie den Wächtern gegeben. Wer sie alle findet, soll die ganze Geschichte kennen.\nDas letzte Stück aber liegt dort, wo alles begann."],
	["Lithara", "Am Ende meines Weges kam ein letzter Gefährte zu mir. Es wuchs aus dem Stein selbst, aus dem Herzen des Kristalls unter dem ersten Feuer. Ich nannte es Lithara.\nLithara versprach zu wachen, bis jemand kommt, der alle Stücke findet und versteht.\nWer auch immer du bist: Wir waren nie allein. Seit es Menschen gibt, gibt es Gefährten. Vergesst das nicht.\nUra vom Kieselbach, die erste Trainerin."],
]
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const LINES_PER_PAGE := 9

var mode := "view"
var sel := 0
var reading := false
var pages: Array = []
var page := 0
var reveal := 0
var t := 0.0


func open_tafel() -> void:
	mode = "view"
	reading = false
	sel = 0 if game.fragments.is_empty() else int(game.fragments[0]) - 1
	open_screen()


func open_reveal(n: int) -> void:
	mode = "reveal"
	reveal = n
	sel = n - 1
	t = 0.0
	reading = false
	open_screen()
	StonehubSound.play("ps_tafel")


func _open_chapter(i: int) -> void:
	reading = true
	page = 0
	pages.clear()
	var all := PackedStringArray()
	for para in String(CHAPTERS[i][1]).split("\n"):
		for l in PSFont.wrap(para, 288):
			all.append(l)
		all.append("")
	var cur: Array = []
	for l in all:
		cur.append(l)
		if cur.size() >= LINES_PER_PAGE:
			pages.append(cur)
			cur = []
	if not cur.is_empty():
		pages.append(cur)


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	queue_redraw()
	if not active:
		return
	if mode == "reveal" and not reading:
		if t > 2.4 or (t > 0.6 and (pressed("sh_accept") or pressed("sh_back"))):
			_open_chapter(reveal - 1)
		return
	if reading:
		if pressed("sh_accept"):
			snd("ps_text")
			if page < pages.size() - 1:
				page += 1
			elif mode == "reveal":
				close_screen(null)
			else:
				reading = false
		elif pressed("sh_back"):
			snd("ps_menu_back")
			if mode == "reveal":
				close_screen(null)
			else:
				reading = false
		elif nav("sh_left", delta) and page > 0:
			page -= 1
		elif nav("sh_right", delta) and page < pages.size() - 1:
			page += 1
		return
	if nav("sh_up", delta) or nav("sh_left", delta):
		sel = (sel + 7) % 8
		snd("ps_menu_move")
	elif nav("sh_down", delta) or nav("sh_right", delta):
		sel = (sel + 1) % 8
		snd("ps_menu_move")
	elif pressed("sh_back"):
		snd("ps_menu_back")
		close_screen(null)
	elif pressed("sh_accept"):
		if game.fragments.has(sel + 1):
			snd("ps_menu_accept")
			_open_chapter(sel)
		else:
			snd("ps_bump")


## Lage der acht Stücke rund um das Mittelstück
static func slot_pos(i: int) -> Vector2:
	var a := -PI / 2.0 + i * TAU / 8.0
	return Vector2(110, 100) + Vector2(cos(a) * 62.0, sin(a) * 58.0)


func _draw() -> void:
	if not visible:
		return
	draw_rect(Rect2(0, 0, 320, 200), Color8(22, 18, 16))
	for k in 30:
		draw_rect(Rect2(PSArtTiles.hsh(k, 1, 2) * 320, PSArtTiles.hsh(k, 2, 2) * 200, 1, 1), Color(1, 0.9, 0.7, 0.2))
	if reading:
		_draw_reading()
		return
	_draw_stone(110, 100)
	for i in 8:
		var have := game.fragments.has(i + 1)
		var p := slot_pos(i)
		if mode == "reveal" and i == reveal - 1:
			var k := clampf((t - 0.3) / 1.2, 0.0, 1.0)
			var start := Vector2(110, 230)
			p = start.lerp(p, k * k * (3.0 - 2.0 * k))
			have = true
			if k >= 1.0 and t < 2.0:
				draw_circle(p, 18.0 + sin(t * 10.0) * 2.0, Color(1, 0.9, 0.6, 0.18))
		_draw_fragment(p, i, have, i == sel and mode == "view")
	var rx := 210.0
	PSUI.panel(self, Rect2(rx - 6, 8, 112, 184))
	PSUI.text(self, Vector2(rx, 13), "Der Urstein", PSUI.GOLD)
	for i in 8:
		var y := 30 + i * 18
		var have2 := game.fragments.has(i + 1)
		if i == sel and mode == "view":
			PSUI.highlight(self, Rect2(rx - 3, y - 3, 106, 16))
		PSUI.text(self, Vector2(rx, y), ROMAN[i], PSUI.GOLD if have2 else PSUI.DIM)
		PSUI.text(self, Vector2(rx + 20, y), String(CHAPTERS[i][0]) if have2 else "???", PSUI.TEXT if have2 else PSUI.DIM)
	if mode == "view":
		PSUI.text(self, Vector2(rx + 100, 178), "A: Lesen  B: Zurück", PSUI.DIM, PSText.Align.RIGHT)
	else:
		PSUI.text(self, Vector2(110, 186), "Tafelstück %s gefunden!" % ROMAN[reveal - 1], PSUI.GOLD, PSText.Align.CENTER)


func _draw_stone(cx: float, cy: float) -> void:
	var pts := PackedVector2Array()
	for k in 9:
		var a := k * TAU / 9.0
		var r := 30.0 + PSArtTiles.hsh(k, 3, 3) * 8.0
		pts.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, Color8(150, 132, 108))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color8(90, 76, 62), 1.0)
	var c := Color8(160, 60, 40)
	# Mensch und Wesen Seite an Seite, darüber der achtzackige Stern
	draw_circle(Vector2(cx - 9, cy - 4), 2.5, c)
	draw_line(Vector2(cx - 9, cy - 1), Vector2(cx - 9, cy + 9), c, 1.0)
	draw_line(Vector2(cx - 13, cy + 3), Vector2(cx - 5, cy + 3), c, 1.0)
	draw_line(Vector2(cx - 9, cy + 9), Vector2(cx - 12, cy + 14), c, 1.0)
	draw_line(Vector2(cx - 9, cy + 9), Vector2(cx - 6, cy + 14), c, 1.0)
	draw_arc(Vector2(cx + 7, cy + 6), 6.0, PI, TAU, 10, c, 1.0)
	draw_line(Vector2(cx + 1, cy + 6), Vector2(cx + 1, cy + 12), c, 1.0)
	draw_line(Vector2(cx + 13, cy + 6), Vector2(cx + 13, cy + 12), c, 1.0)
	for k in 8:
		var a2 := k * TAU / 8.0
		draw_line(Vector2(cx, cy - 18), Vector2(cx, cy - 18) + Vector2(cos(a2), sin(a2)) * 5.0, c, 1.0)


func _draw_fragment(p: Vector2, i: int, have: bool, selected: bool) -> void:
	var pts := PackedVector2Array()
	for k in 6:
		var a := k * TAU / 6.0 + i
		var r := 13.0 + PSArtTiles.hsh(i, k, 7) * 4.0
		pts.append(p + Vector2(cos(a), sin(a)) * r)
	if have:
		draw_colored_polygon(pts, Color8(176, 158, 128))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color8(104, 88, 70), 1.0)
		_pictogram(p, i, Color8(160, 60, 40))
	else:
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.18), 1.0)
	if selected:
		draw_polyline(pts + PackedVector2Array([pts[0]]), PSUI.ACCENT, 1.0)


func _pictogram(p: Vector2, i: int, c: Color) -> void:
	match i:
		0:
			draw_circle(p + Vector2(-4, -3), 1.5, c)
			draw_line(p + Vector2(-4, -1), p + Vector2(-4, 5), c, 1.0)
			draw_arc(p + Vector2(4, 3), 4.0, PI, TAU, 8, c, 1.0)
		1:
			for k in 6:
				var a := k * TAU / 6.0
				draw_rect(Rect2(p + Vector2(cos(a), sin(a)) * 6.0 - Vector2(1, 2), Vector2(2, 4)), c)
		2:
			draw_line(p + Vector2(0, -7), p + Vector2(4, 0), c, 1.0)
			draw_line(p + Vector2(4, 0), p + Vector2(0, 7), c, 1.0)
			draw_line(p + Vector2(0, 7), p + Vector2(-4, 0), c, 1.0)
			draw_line(p + Vector2(-4, 0), p + Vector2(0, -7), c, 1.0)
		3:
			for k in 3:
				draw_arc(p + Vector2(-5 + k * 5, -2 + k % 2 * 3), 3.0, PI, TAU, 6, c, 1.0)
		4:
			draw_line(p + Vector2(-7, 6), p + Vector2(0, -5), c, 1.0)
			draw_line(p + Vector2(0, -5), p + Vector2(7, 6), c, 1.0)
			draw_line(p + Vector2(-1, -7), p + Vector2(-2, -10), c, 1.0)
			draw_line(p + Vector2(1, -7), p + Vector2(3, -10), c, 1.0)
		5:
			for k in 3:
				var a3 := k * PI / 3.0
				draw_line(p - Vector2(cos(a3), sin(a3)) * 6.0, p + Vector2(cos(a3), sin(a3)) * 6.0, c, 1.0)
		6:
			for k in 3:
				draw_rect(Rect2(p + Vector2(-6 + k * 6, -4 + (k % 2) * 6), Vector2(2, 2)), c)
		7:
			draw_circle(p, 3.0, c)
			for k in 4:
				var a4 := k * PI / 2.0 + PI / 4.0
				draw_line(p + Vector2(cos(a4), sin(a4)) * 4.0, p + Vector2(cos(a4), sin(a4)) * 8.0, c, 1.0)


func _draw_reading() -> void:
	var i := sel if mode == "view" else reveal - 1
	PSUI.panel(self, Rect2(6, 6, 308, 188), Color(0.16, 0.12, 0.09, 0.97), Color8(200, 170, 120))
	PSUI.text(self, Vector2(14, 12), "Tafelstück %s – %s" % [ROMAN[i], String(CHAPTERS[i][0])], PSUI.GOLD)
	var lines: Array = pages[page] if page < pages.size() else []
	for k in lines.size():
		PSUI.text(self, Vector2(16, 30 + k * 15), String(lines[k]), Color8(240, 228, 206))
	PSUI.text(self, Vector2(14, 180), "Übersetzung: Prof. Feldspat", Color8(170, 150, 120))
	PSUI.text(self, Vector2(306, 180), "Seite %d/%d · A: weiter" % [page + 1, pages.size()], Color8(170, 150, 120), PSText.Align.RIGHT)
