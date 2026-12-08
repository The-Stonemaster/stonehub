class_name PSSpecialScreen
extends PSScreen
## Besondere Bildschirme: Wahl des Startwesens ("starter"), Entwicklung ("evolve", B bricht ab) und Abspann ("credits").

const STARTERS := ["moosruessel", "glimmigel", "bibbel"]
const STARTER_TEXT := {
	"moosruessel": "Ein Mooskalb aus dem Forschungsgehege. Gutmütig, zäh und bei Sonne besonders munter.",
	"glimmigel": "Ein Funkenigel. Flink und feurig – nachts glimmen seine Stacheln am hellsten.",
	"bibbel": "Ein junger Biber. Neugierig, standhaft, und er wird härter, je öfter man ihn trifft.",
}
const CREDITS := [
	["POKESTEIN", ""], ["Die Spur der ersten Trainer", ""], ["", ""],
	["Ein Spiel in Stonehub", ""], ["", ""],
	["Wesen, Welt und Geschichte", "im Code gezeichnet und erzählt"],
	["Musik und Klänge", "selbst erzeugt"], ["", ""],
	["Ura vom Kieselbach", "die erste Trainerin"], ["Prof. Ilse Feldspat", "Urgeschichte"], ["Lasse", "Assistent und Rivale"],
	["Asa · Brin · Oru · Wela", "Wächter der Fundstätten"], ["Kaan · Siku · Tor", "Wächter der Fundstätten"], ["", ""],
	["Danke fürs Spielen!", ""],
]

var mode := "starter"
var sel := 0
var asking := false
var ask_sel := 0
var evo_from := ""
var evo_to := ""
var evo_name := ""
var t := 0.0
var cancelled := false
var done := false


func open_starter() -> void:
	mode = "starter"
	sel = 0
	asking = false
	open_screen()


func open_evolve(from: String, to: String, mon_name: String) -> void:
	mode = "evolve"
	evo_from = from
	evo_to = to
	evo_name = mon_name
	t = 0.0
	cancelled = false
	done = false
	open_screen()
	StonehubSound.play("ps_evo_start")


func open_credits() -> void:
	mode = "credits"
	t = 0.0
	open_screen()


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	queue_redraw()
	if not active:
		return
	match mode:
		"starter":
			if asking:
				if nav("sh_up", delta) or nav("sh_down", delta):
					ask_sel = 1 - ask_sel
					snd("ps_menu_move")
				elif pressed("sh_back"):
					asking = false
					snd("ps_menu_back")
				elif pressed("sh_accept"):
					if ask_sel == 0:
						snd("ps_fanfare")
						close_screen(STARTERS[sel])
					else:
						asking = false
						snd("ps_menu_back")
				return
			if nav("sh_left", delta):
				sel = (sel + 2) % 3
				snd("ps_menu_move")
			elif nav("sh_right", delta):
				sel = (sel + 1) % 3
				snd("ps_menu_move")
			elif pressed("sh_back"):
				snd("ps_menu_back")
				close_screen(null)
			elif pressed("sh_accept"):
				snd("ps_menu_accept")
				asking = true
				ask_sel = 0
				var sp: String = STARTERS[sel]
				StonehubSound.play("ps_ruf_%d" % (1 + PSSpecies.number(sp) % 6), -2.0, 1.1)
		"evolve":
			if done:
				if t > 1.2 and (pressed("sh_accept") or pressed("sh_back")):
					close_screen(not cancelled)
				return
			if pressed("sh_back") and t < 4.0:
				cancelled = true
				done = true
				t = 0.0
				snd("ps_menu_back")
				return
			if t >= 4.6:
				done = true
				t = 0.0
				snd("ps_evo_done")
		"credits":
			if t > 6.0 and (pressed("sh_accept") or pressed("sh_back")) or t > 40.0:
				close_screen(null)


func _draw() -> void:
	if not visible:
		return
	match mode:
		"starter":
			_draw_starter()
		"evolve":
			_draw_evolve()
		"credits":
			_draw_credits()


func _draw_starter() -> void:
	draw_rect(Rect2(0, 0, 320, 200), Color8(14, 26, 20))
	PSUI.text(self, Vector2(160, 8), "Wähle deinen Gefährten", PSUI.ACCENT, PSText.Align.CENTER)
	for i in 3:
		var sp: String = STARTERS[i]
		var d := PSSpecies.get_sp(sp)
		var r := Rect2(8 + i * 103, 22, 98, 120)
		var on := i == sel
		PSUI.panel(self, r, PSUI.PANEL_LIGHT if on else PSUI.PANEL, PSUI.ACCENT if on else PSUI.BORDER)
		var bob := roundf(sin(t * 4.0) * 1.5) if on else 0.0
		draw_texture(PSArtMons.sprite(sp), r.position + Vector2(17, 8 + bob), Color(1, 1, 1, 1.0 if on else 0.7))
		PSUI.text(self, r.position + Vector2(49, 76), String(d["n"]), PSUI.TEXT, PSText.Align.CENTER)
		PSUI.type_badge(self, r.position + Vector2(29, 90), String((d["t"] as Array)[0]), 40)
		var rh := String(d["rh"])
		PSUI.phase_icon(self, r.position + Vector2(24, 106), rh if rh != "" else "morgen")
		PSUI.text(self, r.position + Vector2(36, 105), "Tag" if rh == "tag" else ("Nacht" if rh == "nacht" else "Kein Rhythmus"), PSUI.DIM)
	var lines := PSFont.wrap(String(STARTER_TEXT[STARTERS[sel]]), 296)
	PSUI.panel(self, Rect2(4, 148, 312, 48))
	for i in mini(lines.size(), 3):
		PSUI.text(self, Vector2(12, 154 + i * 13), lines[i])
	if asking:
		var d2 := PSSpecies.get_sp(STARTERS[sel])
		var ar := Rect2(214, 100, 100, 44)
		PSUI.panel(self, ar, PSUI.PANEL_LIGHT, PSUI.ACCENT)
		PSUI.text(self, ar.position + Vector2(50, 4), String(d2["n"]) + "?", PSUI.TEXT, PSText.Align.CENTER)
		for i in 2:
			var p := ar.position + Vector2(40, 18 + i * 12)
			if ask_sel == i:
				PSUI.highlight(self, Rect2(ar.position.x + 24, p.y - 2, 52, 12))
				PSUI.text_plain(self, p - Vector2(10, 0), "▶", PSUI.ACCENT)
			PSUI.text(self, p, ["Nehmen", "Nein"][i], PSUI.TEXT if ask_sel == i else PSUI.DIM)


func _draw_evolve() -> void:
	draw_rect(Rect2(0, 0, 320, 200), Color8(10, 12, 18))
	for k in 24:
		var a := k * TAU / 24.0 + t * 0.4
		var rr := 70.0 + sin(t * 3.0 + k) * 8.0
		draw_rect(Rect2(Vector2(160, 84) + Vector2(cos(a), sin(a)) * rr, Vector2(2, 2)), Color(0.8, 0.9, 1.0, 0.5))
	var show_new := false
	if done:
		show_new = not cancelled
	else:
		var speed := 1.5 + t * 2.2
		show_new = sin(t * speed * PI) > 0.0 and t > 1.2
	var sp := evo_to if show_new else evo_from
	var pos := Vector2(128, 52)
	if done:
		draw_texture(PSArtMons.sprite(sp), pos)
	else:
		draw_texture(PSArtMons.silhouette(sp), pos, Color(1, 1, 1, 0.95))
		if t > 4.1:
			draw_rect(Rect2(0, 0, 320, 200), Color(1, 1, 1, clampf((t - 4.1) * 2.0, 0.0, 1.0)))
	PSUI.panel(self, Rect2(4, 148, 312, 48))
	var msg := "Nanu? %s entwickelt sich!" % evo_name
	if done:
		msg = "Geschafft! %s hat sich zu %s entwickelt!" % [evo_name, String(PSSpecies.get_sp(evo_to)["n"])] if not cancelled else "%s hat sich nicht entwickelt." % evo_name
	var lines := PSFont.wrap(msg, 296)
	for i in mini(lines.size(), 3):
		PSUI.text(self, Vector2(12, 154 + i * 13), lines[i])
	if not done:
		PSUI.text(self, Vector2(308, 184), "B: Abbrechen", PSUI.DIM, PSText.Align.RIGHT)


func _draw_credits() -> void:
	draw_rect(Rect2(0, 0, 320, 200), Color8(10, 12, 16))
	var y := 210.0 - t * 16.0
	for e: Array in CREDITS:
		if y > -20 and y < 210:
			PSUI.text(self, Vector2(160, y), String(e[0]), PSUI.GOLD if String(e[1]) == "" else PSUI.TEXT, PSText.Align.CENTER)
			if String(e[1]) != "":
				PSUI.text(self, Vector2(160, y + 11), String(e[1]), PSUI.DIM, PSText.Align.CENTER)
		y += 26
