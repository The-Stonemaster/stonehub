extends SceneTree
## Tests für das Hauptmenü (ohne Bildschirm):
##   godot --headless --path game --script ../tests/test_hub.gd
## Menüreihenfolge, Optionen mit Reitern Info/Ton, Lautstärke (speichern, stumm), Hub-Musik.

var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	var cfg_path := ProjectSettings.globalize_path("user://einstellungen.cfg")
	DirAccess.remove_absolute(cfg_path)
	var snd: StonehubSound = root.get_node_or_null("Sound")
	check(snd != null, "Autoload Sound vorhanden")
	snd._load_settings()
	snd.volume = StonehubSound.VOLUME_DEFAULT.duplicate()
	snd._apply_volume()

	var main: Control = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var items: Array = main.menu_items
	check(items[0] == "Bodenlos", "erster Eintrag: Bodenlos")
	check(items[1] == "Galactic Crystal", "zweiter Eintrag: Galactic Crystal")
	check(items[2] == "Tractioneer", "dritter Eintrag: Tractioneer")
	check(items[3] == "Würfelwelt", "vierter Eintrag: Würfelwelt")
	check(items[4] == "Alge Alge Alge", "fünfter Eintrag: Alge Alge Alge")
	check(items.has("Steinfall") and items.find("Steinfall") > 4, "Steinfall unter Alge Alge Alge")
	check(items.has("Poly-evolve") and items.find("Poly-evolve") > items.find("Steinfall"), "Poly-evolve unter Steinfall")
	check(items.has("CS:NO") and items.find("CS:NO") > items.find("Poly-evolve"), "CS:NO unter Poly-evolve")
	check(items.has("Mondwerk") and items.find("Mondwerk") > items.find("CS:NO"), "Mondwerk unter CS:NO")
	check(ResourceLoader.exists("res://games/mondwerk/mondwerk.tscn") and main.games.any(func(g): return g["scene"] == "res://games/mondwerk/mondwerk.tscn"), "Mondwerk-Szene vorhanden")
	check(items.has("Steinclicker") and items.find("Steinclicker") > items.find("Mondwerk"), "Steinclicker unter Mondwerk")
	check(items.has("Jumpocalypse") and items.find("Jumpocalypse") == items.find("Steinclicker") + 1, "Jumpocalypse unter Steinclicker")
	check(items.has("Schwimmstein") and items.find("Schwimmstein") == items.find("Jumpocalypse") + 1, "Schwimmstein unter Jumpocalypse")
	check(items.has("Athena") and items.find("Athena") == items.find("Schwimmstein") + 1, "Athena unter Schwimmstein")
	check(items.has("Pokestein") and items.find("Pokestein") == items.find("Athena") + 1, "Pokestein unter Athena")
	check(items.has("Orbitwerk") and items.find("Orbitwerk") == items.find("Pokestein") + 1, "Orbitwerk unter Pokestein")
	check(items.has("Stonecart") and items.find("Stonecart") == items.find("Orbitwerk") + 1, "Stonecart unter Orbitwerk")
	check(items.has("Goldgestein") and items.find("Goldgestein") == items.find("Stonecart") + 1, "Goldgestein unter Stonecart")
	check(items.has("Steingott") and items.find("Steingott") == items.find("Goldgestein") + 1, "Steingott unter Goldgestein")
	check(items.has("Schlidderstein") and items.find("Schlidderstein") == items.find("Steingott") + 1, "Schlidderstein unter Steingott")
	check(items.has("Kehrwerk") and items.find("Kehrwerk") == items.find("Schlidderstein") + 1 and items.find("Kehrwerk") == items.size() - 3, "Kehrwerk unter Schlidderstein, letztes Spiel")
	check(ResourceLoader.exists("res://games/kehrwerk/kehrwerk.tscn") and main.games.any(func(g): return g["scene"] == "res://games/kehrwerk/kehrwerk.tscn"), "Kehrwerk-Szene vorhanden")
	check(ResourceLoader.exists("res://games/schlidderstein/schlidderstein.tscn") and main.games.any(func(g): return g["scene"] == "res://games/schlidderstein/schlidderstein.tscn"), "Schlidderstein-Szene vorhanden")
	check(ResourceLoader.exists("res://games/steingott/steingott.tscn") and main.games.any(func(g): return g["scene"] == "res://games/steingott/steingott.tscn"), "Steingott-Szene vorhanden")
	check(ResourceLoader.exists("res://games/goldgestein/goldgestein.tscn") and main.games.any(func(g): return g["scene"] == "res://games/goldgestein/goldgestein.tscn"), "Goldgestein-Szene vorhanden")
	check(ResourceLoader.exists("res://games/stonecart/stonecart.tscn") and main.games.any(func(g): return g["scene"] == "res://games/stonecart/stonecart.tscn"), "Stonecart-Szene vorhanden")
	check(ResourceLoader.exists("res://games/orbitwerk/orbitwerk.tscn") and main.games.any(func(g): return g["scene"] == "res://games/orbitwerk/orbitwerk.tscn"), "Orbitwerk-Szene vorhanden")
	check(ResourceLoader.exists("res://games/pokestein/pokestein.tscn") and main.games.any(func(g): return g["scene"] == "res://games/pokestein/pokestein.tscn"), "Pokestein-Szene vorhanden")
	check(ResourceLoader.exists("res://games/athena/athena.tscn") and main.games.any(func(g): return g["scene"] == "res://games/athena/athena.tscn"), "Athena-Szene vorhanden")
	check(ResourceLoader.exists("res://games/schwimmstein/schwimmstein.tscn") and main.games.any(func(g): return g["scene"] == "res://games/schwimmstein/schwimmstein.tscn"), "Schwimmstein-Szene vorhanden")
	check(ResourceLoader.exists("res://games/jumpocalypse/jumpocalypse.tscn") and main.games.any(func(g): return g["scene"] == "res://games/jumpocalypse/jumpocalypse.tscn"), "Jumpocalypse-Szene vorhanden")
	check(ResourceLoader.exists("res://games/steinclicker/steinclicker.tscn") and main.games.any(func(g): return g["scene"] == "res://games/steinclicker/steinclicker.tscn"), "Steinclicker-Szene vorhanden")
	check(ResourceLoader.exists("res://games/csno/csno.tscn") and main.games.any(func(g): return g["scene"] == "res://games/csno/csno.tscn"), "CS:NO-Szene vorhanden")
	check(items[-2] == "Optionen" and items[-1] == "Über Stonehub", "vorletzter Optionen, letzter Über Stonehub")
	_check_menu_list(main, "Hauptmenü")
	check(snd._music.playing and snd._music_name == "music_hub", "Hub-Musik läuft")
	check(_only_screen_visible(main, "menu"), "Hauptmenü: nur das Menü sichtbar, keine Optionen-Inhalte")
	main._show("about")
	check(_only_screen_visible(main, "about"), "Über Stonehub: keine Optionen-Inhalte")

	main._show("options")
	check(_only_screen_visible(main, "options"), "Optionen: nur Optionen sichtbar")
	check(main.options_tab == 0 and main.TABS[0] == "Info", "Optionen öffnen mit Reiter Info (erster Reiter)")
	check(main.info_page.visible and not main.sound_page.visible, "Info-Seite sichtbar")
	main._option_set_tab(1, true)
	check(main.options_tab == 1 and main.sound_page.visible and main.options_focus == 1, "L1/R1 → Reiter Ton, Zeile Musik")
	var before := StonehubSound.get_volume("musik")
	main._option_horizontal(-1)
	check(StonehubSound.get_volume("musik") == before - 1, "links: Musik leiser (%d → %d)" % [before, before - 1])
	main._option_move(1)
	for i in 20:
		main._option_horizontal(-1)
	check(StonehubSound.get_volume("effekte") == 0, "Effekte bis 0 heruntergeregelt")
	var fx_bus := AudioServer.get_bus_index("Effekte")
	check(AudioServer.is_bus_mute(fx_bus), "Effekte bei 0 stumm")
	check(main.volume_widgets[1]["value"].text == "Aus", "Anzeige „Aus“ bei 0")
	main._option_horizontal(1)
	check(not AudioServer.is_bus_mute(fx_bus) and StonehubSound.get_volume("effekte") == 1, "rechts: wieder hörbar")
	var cfg := ConfigFile.new()
	check(cfg.load("user://einstellungen.cfg") == OK and cfg.get_value("ton", "effekte") == 1
		and cfg.get_value("ton", "musik") == before - 1, "Lautstärke gespeichert")
	snd.volume = {"musik": 0, "effekte": 0}
	snd._load_settings()
	check(snd.volume["effekte"] == 1 and snd.volume["musik"] == before - 1, "Lautstärke wird beim Start geladen")
	main._option_move(-5)
	check(main.options_focus == 0 and main.tab_highlight.visible, "hoch bis zur Reiterleiste")
	main._option_horizontal(-1)
	check(main.options_tab == 0 and main.info_page.visible, "links auf der Reiterleiste → Info")

	main._show("menu")
	check(_only_screen_visible(main, "menu"), "zurück im Hauptmenü: Optionen wieder ausgeblendet")

	# Viele Spiele: Zeilen bleiben gleich groß, die Liste blättert
	var many: Control = load("res://main.tscn").instantiate()
	for i in 25:
		many.games.append({"name": "Testspiel %d" % (i + 1), "scene": "res://main.tscn"})
	root.add_child(many)
	await process_frame
	_check_menu_list(many, "%d Spiele" % many.games.size())
	many.queue_free()
	await process_frame
	DirAccess.remove_absolute(cfg_path)
	print("")
	print("%d Prüfungen, %d Fehler" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(ok: bool, msg: String) -> void:
	checks += 1
	if ok:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FEHL ", msg)


## Hauptliste: feste Zeilenhöhe und Schrift, sichtbarer Bereich über der Tastenzeile; beim Durchlaufen
## (runter bis ans Ende, wieder hoch) liegt die Auswahl immer ganz im unverblassten Bereich, und
## ausgeblendet wird nur an Kanten, hinter denen weitere Einträge folgen.
func _check_menu_list(m: Control, what: String) -> void:
	var n: int = m.menu_items.size()
	var same := true
	for l: Label in m.menu_labels:
		same = same and l.size.y == m.ROW_H and l.get_theme_font_size("font_size") == m.MENU_FONT
	check(same, "%s: alle Zeilen %d px hoch, Schrift %d px – unabhängig von der Zahl der Einträge" % [what, m.ROW_H, m.MENU_FONT])
	check(m.list_bottom() <= m.FOOTER_Y, "%s: sichtbarer Listenbereich endet über der Tastenzeile" % what)
	var ok := true
	var fades_ok := true
	var path: Array[int] = []
	for i in n - 1:
		path.append(1)
	for i in n - 1:
		path.append(-1)
	m._update_menu(false)
	for step in path:
		m._move(step)
		m._update_menu(false)  # Animation überspringen: Ziellage prüfen
		var top: float = m.row_top_on_screen(m.menu_index)
		var fade_top: float = m.menu_fade.get_shader_parameter("fade_top")
		var fade_bottom: float = m.menu_fade.get_shader_parameter("fade_bottom")
		ok = ok and top >= m.MENU_TOP + fade_top and top + m.ROW_H <= m.list_bottom() - fade_bottom
		var hidden_above: bool = m.menu_first > 0
		var hidden_below: bool = m.menu_first + m.MENU_ROWS < n
		fades_ok = fades_ok and (fade_top > 0.0) == hidden_above and (fade_bottom > 0.0) == hidden_below
	check(ok, "%s: Auswahl beim Durchlaufen immer ganz sichtbar und nicht ausgeblendet" % what)
	check(fades_ok, "%s: ausgeblendet nur oben/unten, wo weitere Einträge folgen" % what)
	if n > m.MENU_ROWS:
		m.menu_index = n - 1
		m._update_menu(false)
		check(m.menu_first == n - m.MENU_ROWS and m.row_top_on_screen(n - 1) + m.ROW_H == m.list_bottom(),
			"%s: am Ende steht „Über Stonehub“ ganz unten im Bereich" % what)
		m.menu_index = 0
		m._update_menu(false)
	check(m.menu_index == 0 and m.menu_first == 0 and m.menu_list.position.y == m.MENU_TOP,
		"%s: zurück am Anfang liegt die Liste wieder oben" % what)


## Prüft, dass nur die Elemente des angegebenen Bildschirms im Baum sichtbar sind.
func _only_screen_visible(main: Control, screen: String) -> bool:
	var roots := {"menu": main.menu_root, "options": main.options_root, "about": main.about_root}
	for name: String in roots:
		if roots[name].is_visible_in_tree() != (name == screen):
			return false
	# Seiten der Optionen müssen in der Optionen-Seite hängen (sonst wären sie immer sichtbar)
	for page: Control in [main.info_page, main.sound_page]:
		if page.get_parent() != main.options_root:
			return false
		if screen != "options" and page.is_visible_in_tree():
			return false
	# Keine weiteren sichtbaren Flächen direkt am Hauptmenü außer den drei Bildschirmen und der Fußzeile
	for c in main.get_children():
		if c is Control and c.visible and not (c in roots.values()) and not (c is HBoxContainer):
			return false
	return true
