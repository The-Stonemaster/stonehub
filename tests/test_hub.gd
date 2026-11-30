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
	check(ResourceLoader.exists("res://games/csno/csno.tscn") and main.games.any(func(g): return g["scene"] == "res://games/csno/csno.tscn"), "CS:NO-Szene vorhanden")
	var last_label: Label = main.menu_labels[-1]
	check(last_label.position.y + last_label.size.y <= main.FOOTER_Y, "alle Einträge enden über der Tastenzeile")
	check(items[-2] == "Optionen" and items[-1] == "Über Stonehub", "vorletzter Optionen, letzter Über Stonehub")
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
