class_name PSChronikScreen
extends PSScreen
## Chronik der Wesen (Feldbuch): Liste aller 65 Arten, rechts das gewählte Wesen. Gesehen: Bild, Name, Typen,
## Fundorte mit Tageszeit. Gebannt: dazu Gattung, Rhythmus und Chronik-Text.

const ROWS := 13

var sel := 0
var scroll := 0
static var _habitats := {}


func open_chronik() -> void:
	open_screen()


static func habitats(sp: String) -> Array[String]:
	if _habitats.is_empty():
		for id in PSMaps.all_ids():
			var d := PSMaps.get_map(id)
			var enc: Dictionary = d.get("enc", {})
			for kind: String in enc:
				for e: Array in enc[kind]:
					var s := String(e[0])
					var z := String(e[4]) if e.size() > 4 else ""
					var label := String(d.get("name", id)) + (" (Tag)" if z == "tag" else (" (Nacht)" if z == "nacht" else ""))
					if not _habitats.has(s):
						_habitats[s] = []
					if not (_habitats[s] as Array).has(label):
						(_habitats[s] as Array).append(label)
	var out: Array[String] = []
	for l in _habitats.get(sp, []):
		out.append(String(l))
	return out


func _process(delta: float) -> void:
	if not active:
		return
	var n := PSSpecies.ORDER.size()
	if nav("sh_up", delta):
		sel = (sel - 1 + n) % n
		snd("ps_menu_move")
	elif nav("sh_down", delta):
		sel = (sel + 1) % n
		snd("ps_menu_move")
	elif nav("sh_left", delta) or pressed("sh_tab_prev"):
		sel = maxi(0, sel - ROWS)
		snd("ps_menu_move")
	elif nav("sh_right", delta) or pressed("sh_tab_next"):
		sel = mini(n - 1, sel + ROWS)
		snd("ps_menu_move")
	elif pressed("sh_back") or pressed("sh_accept"):
		snd("ps_menu_back")
		close_screen(null)
		return
	if sel < scroll:
		scroll = sel
	if sel >= scroll + ROWS:
		scroll = sel - ROWS + 1
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	draw_rect(Rect2(0, 0, 320, 200), Color8(14, 26, 20))
	PSUI.text(self, Vector2(10, 5), "Chronik", PSUI.ACCENT)
	PSUI.text(self, Vector2(310, 5), "Gesehen %d · Gebannt %d" % [game.seen.size(), game.caught.size()], PSUI.DIM, PSText.Align.RIGHT)
	var lr := Rect2(4, 18, 120, ROWS * 13 + 6)
	PSUI.panel(self, lr)
	for k in ROWS:
		var i := scroll + k
		if i >= PSSpecies.ORDER.size():
			break
		var sp: String = PSSpecies.ORDER[i]
		var p := lr.position + Vector2(8, 4 + k * 13)
		if i == sel:
			PSUI.highlight(self, Rect2(lr.position.x + 3, p.y - 2, lr.size.x - 6, 13))
		var known := game.seen.has(sp)
		PSUI.text(self, p, "%03d" % (i + 1), PSUI.DIM)
		PSUI.text(self, p + Vector2(22, 0), String(PSSpecies.get_sp(sp)["n"]) if known else "???", PSUI.TEXT if known else PSUI.DIM)
		if game.caught.has(sp):
			draw_rect(Rect2(p + Vector2(106, 2), Vector2(4, 4)), Color8(200, 70, 60))
	var sp2: String = PSSpecies.ORDER[sel]
	var d := PSSpecies.get_sp(sp2)
	var rr := Rect2(128, 18, 188, 178)
	PSUI.panel(self, rr)
	var seen := game.seen.has(sp2)
	var caught := game.caught.has(sp2)
	PSUI.panel(self, Rect2(rr.position + Vector2(6, 6), Vector2(70, 70)), Color(0.12, 0.2, 0.16, 0.9))
	if seen:
		draw_texture(PSArtMons.sprite(sp2), rr.position + Vector2(9, 9))
	else:
		draw_texture(PSArtMons.silhouette(sp2), rr.position + Vector2(9, 9), Color(1, 1, 1, 0.5))
	var x := rr.position.x + 82
	PSUI.text(self, Vector2(x, rr.position.y + 6), "Nr. %03d" % (sel + 1), PSUI.DIM)
	PSUI.text(self, Vector2(x, rr.position.y + 18), String(d["n"]) if seen else "???", PSUI.TEXT)
	if seen:
		var tx := x
		for t: String in d["t"]:
			PSUI.type_badge(self, Vector2(tx, rr.position.y + 31), t, 46)
			tx += 50
	if caught:
		PSUI.text(self, Vector2(x, rr.position.y + 46), String(d["art"]) + "-Wesen", PSUI.DIM)
		var rh := String(d["rh"])
		PSUI.phase_icon(self, Vector2(x, rr.position.y + 59), rh if rh != "" else "morgen")
		PSUI.text(self, Vector2(x + 11, rr.position.y + 58), "Tagaktiv" if rh == "tag" else ("Nachtaktiv" if rh == "nacht" else "Kein Rhythmus"), PSUI.TEXT)
	var y := rr.position.y + 82
	if seen:
		PSUI.text(self, Vector2(rr.position.x + 8, y), "Fundorte:", PSUI.ACCENT)
		var hab := habitats(sp2)
		var line := ""
		if hab.is_empty():
			line = "Unbekannt" if not d.get("fossil", false) else "Aus einem Fossil"
			if d.get("legend", false):
				line = "Unbekannt"
			if PSSpecies.pre_evolution(sp2) != "" and hab.is_empty():
				line = "Durch Entwicklung"
		else:
			line = ", ".join(hab)
		var hl := PSFont.wrap(line, 172)
		for i in mini(hl.size(), 3):
			PSUI.text(self, Vector2(rr.position.x + 8, y + 11 + i * 11), hl[i], PSUI.TEXT)
		y += 11 + mini(hl.size(), 3) * 11 + 4
	if caught:
		var tl := PSFont.wrap(String(d["txt"]), 172)
		for i in mini(tl.size(), 5):
			PSUI.text(self, Vector2(rr.position.x + 8, y + i * 11), tl[i], PSUI.TEXT)
	elif seen:
		PSUI.text(self, Vector2(rr.position.x + 8, y), "Banne es, um mehr zu erfahren.", PSUI.DIM)
