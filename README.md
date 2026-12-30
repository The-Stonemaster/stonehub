# Stonehub

Eine Sammlung kleiner Spiele für das Steam Deck (OLED), gebaut mit Godot 4.7.2.
Vorerst für den Eigengebrauch.

Die Spezifikationen liegen im Claude-Projekt „Vibedeck“:
`spezifikation/starter.md` (Starter / Auto-Update), `spezifikation/stonehub-technik.md`,
`spezifikation/bodenlos.md` (Spiel Bodenlos), `spezifikation/galactic-crystal.md` (Spiel Galactic Crystal),
`spezifikation/tractioneer.md` (Spiel Tractioneer), `spezifikation/wuerfelwelt.md` (Spiel Würfelwelt),
`spezifikation/alge-alge-alge.md` (Spiel Alge Alge Alge), `spezifikation/steinfall.md` (Spiel Steinfall)
`spezifikation/poly-evolve.md` (Spiel Poly-evolve),
`spezifikation/cs-no.md` (Spiel CS:NO), `spezifikation/mondwerk.md` (Spiel Mondwerk),
`spezifikation/steinclicker.md` (Spiel Steinclicker), `spezifikation/jumpocalypse.md` (Spiel Jumpocalypse)
`spezifikation/schwimmstein.md` (Spiel Schwimmstein), `spezifikation/athena.md` (Spiel Athena)
`spezifikation/pokestein.md` (Spiel Pokestein), `spezifikation/orbitwerk.md` (Spiel Orbitwerk),
`spezifikation/stonecart.md` (Spiel Stonecart), `spezifikation/goldgestein.md` (Spiel Goldgestein),
`spezifikation/steingott.md` (Spiel Steingott), `spezifikation/schlidderstein.md` (Spiel Schlidderstein)
und `spezifikation/kehrwerk.md` (Spiel Kehrwerk).

## Spiele

| Spiel | Ordner | Kurz |
|---|---|---|
| Bodenlos | `game/games/bodenlos/` | 2D-Jump-&-Run ohne Gegner – Punkte für Aktionen in der Luft |
| Galactic Crystal | `game/games/galactic/` | Modulares Raumschiff von oben: Kristalle farmen, verkaufen, Teile kaufen, umbauen |
| Tractioneer | `game/games/tractioneer/` | Low-Poly-Offroad-LKW (3D): Allrad, Differentialsperre, verformbarer Schlamm |
| Würfelwelt | `game/games/wuerfelwelt/` | Würfel-Sandbox (3D, endlose Welt): abbauen, setzen, craften, farmen, freundliche Tiere; Überleben oder Kreativ |
| Alge Alge Alge | `game/games/alge/` | Spielautomat in einer Low-Poly-Spielhalle der 2000er (3D, 5 × 3 Walzen): Glücksbringer kaufen, ausrüsten, tauschen, aktivieren; endlos |
| Steinfall | `game/games/steinfall/` | Fallende Edelsteine (2D) mit den Standardregeln moderner Fallblock-Spiele: Halten, Geisterstein, SRS, T-Spins; Marathon, Endlos, Sprint, Ultra |
| Poly-evolve | `game/games/polyevolve/` | Panzer-Arena im Stil bekannter Browser-Arenaspiele (2D), offline mit 35 Bots: kompletter Panzerbaum bis Level 45, Formen, Nest, Bosse; FFA, 2/4 Teams, Domination, Mothership, Maze, Sandbox |
| CS:NO | `game/games/csno/` | Taktischer Low-Poly-Teamshooter (3D): 3 gegen 3 mit Bots, Bombe legen/entschärfen, Kaufmenü mit 26 Waffen in 6 Klassen, Zielen mit jeder Waffe, Granaten, Schwierigkeit und Zielhilfe einstellbar |
| Mondwerk | `game/games/mondwerk/` | Automatisierung am Mond-Südpol (2D-Pixelgrafik): Regolith, Ilmenit und Wassereis fördern, Förderbänder, Sortierer, Solar und Akkus für die Mondnacht, Elektrolyse, Wasserstoff-Reduktion, Treibstoff für die Rückkehrrakete; 8 Missionen, danach endlos |
| Steinclicker | `game/games/steinclicker/` | Klickspiel im Stil klassischer Idle-Spiele (2D, glänzend gezeichnet): auf einen Stein klopfen (A oder Touchscreen), 16 Gebäude vom Meißel bis zum Urknall-Labor, 153 Upgrades, Goldsteine mit Effekten, 118 Erfolge, neues Zeitalter gegen Urgestein mit Erbe; drei Spielstände, Offline-Ertrag |
| Jumpocalypse | `game/games/jumpocalypse/` | Endloser Kletter-Plattformer (2D-Pixelgrafik) an überwucherten Wolkenkratzern einer verlassenen Großstadt: Sprung mit Schwung, 3 Herzen, steigender Giftnebel, Mutanten und Krähen, tückische Plattformen, Böen, Trümmerregen, Stromausfall; Versorgungskisten mit Gegenständen; sechs Figuren, freigeschaltet über die Höhe |
| Schwimmstein | `game/games/schwimmstein/` | Boot-Simulator in 3D (Low Poly) in endlosen, überfluteten Fliesenhallen: Säulenhallen mit Wasserfällen aus runden Oberlichtern, Gartenhallen, Bahnenbecken, Kuppelsäle, Kanäle und Kammern, jede Fahrt anders; acht Boote mit eigener Physik (Kajak, Ruderboot, Schwan-Tretboot, Schlauchboot, Sportboot, Jetski, Luftkissenboot, Segeljolle), Auftrieb je Rumpfsäule auf echten Wellen, Kielwasser, Strömung, Kentern; 40 Flaschenposten zum Sammeln |
| Athena | `game/games/athena/` | Pixelabenteuer von oben im Stil der 16-Bit-Heimkonsolen (ca. 30 Minuten Geschichte): Der Steinmagier rettet die KI Athena aus ihrem Turm – Tal mit Dorf, Wald, Fluss, Steinkreis und Ruinenfeld, zwei Dungeons (Wurzeltempel, Athenas Turm) mit Rätseln, Schlüsseln und Bossen; Schwert, Bogen und vier Steinzauber (Steingeschoss, Steinblock, Steinhaut, Beben); drei Spielstände mit Autospeichern |
| Pokestein | `game/games/pokestein/` | Sammel- und Kampf-Rollenspiel im Pixelstil der Handhelds mit zwei Bildschirmen (lange Geschichte): Ein zwölftausend Jahre alter Stein zeigt Menschen der Steinzeit, die schon mit Wesen gemeinsam kämpften – du erkundest acht Fundstätten über und unter der Erde, besiegst die Wächter-Geister, sammelst die Tafelstücke und lüftest Uras Geschichte; 65 eigene Wesen, 15 Typen, Fähigkeiten, eigene Spieluhr mit Tag und Nacht (Wesen mit Tag- oder Nachtrhythmus werden stärker oder schwächer), sechs Feldkräfte, Rivale, Läden, Museum, drei Spielstände |
| Orbitwerk | `game/games/orbitwerk/` | Aufbauspiel im Weltraum vom ersten Sondenstart zur Dyson-Sphäre (Sonnensystem-Karte aus leuchtenden Vektorlinien): Rohstoffe vor Ort abbauen statt teuer von der Erde zu starten – Mond (Regolith, Eis, Treibstoff), Asteroidengürtel (Drohnen, Raffinerien, Frachterrouten), Orbitalwerft mit selbstreplizierenden Fabriken, Helios-Station und Segment für Segment die Sphäre; 22 Missionen, Prestige „Neues Sonnensystem“ mit 10 dauerhaften Technologien, drei Spielstände mit Offline-Ertrag |
| Stonecart | `game/games/stonecart/` | Kart-Rennspiel im Stil der Handheld-Kartrennen der 2000er (3D): detaillierte Low-Poly-Umgebungen, glatte Fahrbahnen, detailreiche Fahrer; 8 Fahrer (4 aus anderen Stonehub-Spielen, 4 Steinwesen), 3 Karts, 4 Strecken (Kieselwiesen, Rotfels-Schlucht, Rankenstadt, Sternenbahn), 45 Items, Drift mit Mini-Turbo durch Gegenlenken, Raketenstart, Windschatten, Münzen; Grand Prix (50/100/150 ccm, Spiegel), Einzelrennen, Zeitfahren mit Geist |
| Goldgestein | `game/games/goldgestein/` | Goldschürf-Simulation in einem Steinbruch (3D) auf Basis des Bagger Simulators: Erde in 12,5-cm-Zellen mit Abraum, Goldkies und Fels, die unter Löffel, Schaufel und Schild bricht, rieselt und als Körner liegen bleibt; 12 Maschinen (Kettenbagger, Muldenkipper, Radlader, Planierraupe je in drei Größen) mit Führerhäusern innen und außen; 5 Schürffelder, Waschanlage in vier Stufen mit Rinnen, Halde und Automatik; Gold verkaufen zum schwankenden Kurs; Tablet mit Karte, Anlage, Händler, Gold, Statistik; drei Spielstände |
| Steingott | `game/games/steingott/` | Gott-Simulation in einer großen Pixelwelt von oben (2D, Gelände aus einem Shader, Zoom von der ganzen Welt bis 6×): Zufallswelt mit Kontinenten, Gebirgen, Wäldern, Wüsten und Polen; fünf Völkerarten – Stählerne Union (Bahn, Häfen, Flughäfen; Panzer, Kriegsschiffe, U-Boote, Überschalljäger), Messing-Dominion (Dampf und Zeppeline, Dampfkolosse, Panzerzüge, Himmelsfestungen), Thron der Tiefe (Unterwasserstädte; Panzerhaie, Kriegskraken, Mantarochen, Leviathane), Bergkönige (Tunnelbahnen, Golems, Magmaschleudern, Bergtitanen) und Ewiger Hain (Baumstädte, Rankenpfade, Greifen, Smaragddrachen) – wachsen, forschen in fünf Zeitaltern, errichten Wahrzeichen, bauen Bahnen, Seewege und Flugrouten mit sichtbarem Handel, schließen Frieden und führen Kriege zu Land, zu Wasser, in der Luft und unter Wasser; der Spieler formt nur die Welt: Gelände malen, Völker und Städte setzen, Göttersturm, Erdenzorn, Sternenfall, Segen, Seuche, Krieg und Frieden erzwingen; drei Spielstände |
| Schlidderstein | `game/games/schlidderstein/` | Low-Poly-Drift-Simulator (3D, eigene Fahrphysik ohne Fahrhilfen, 90 Hz mit vier Unterschritten): acht Hecktriebler vom leichten Coupé bis zum Kastenwagen, Kupplung mit Kupplungskick, Handbremse, sequentielles Getriebe oder Schaltautomatik, Sperrdifferential, Turboloch; durchgehendes Driften füllt eine Serie mit Multiplikator bis ×10, die nach 4 s ohne Drift endet; vier Driftstrecken (Kieselring, Mondpass bei Nacht, Hafenbecken, Steinbruch) und die freie Schlidderinsel (1,6 × 1,6 km) mit Driftzonen, Torläufen, Serienzielen, versteckten Schliddersteinen und vier Garagen; Freischalten über das Punktekonto, Lackierungen, Abstimmung je Auto; Kamera blickt in die Driftrichtung |
| Kehrwerk | `game/games/kehrwerk/` | Manager-Spiel mit Kehrrobotern (2D, schräg von oben): sechs Robotermodelle mit eigenen Fähigkeiten, Eigenheiten, Stufen und Modulen räumen eine zugemüllte Küstenstadt auf; Akku, Verschleiß und Laune im Blick behalten, Schrott sortieren, Rohstoffe verkaufen, Aufträge erfüllen, fünf Viertel übernehmen und zwanzig Projekte wieder aufbauen; Wetter, Sturmfluten, 16 Fundstücke, 15 Briefe des Stadtrats bis zum Hafenfest; drei Speicherplätze |

## Aufbau

| Ordner | Inhalt |
|---|---|
| `game/` | Godot-Projekt Stonehub (Hauptmenü, Optionen, Spiele) |
| `game/games/<spiel>/` | Ein Ordner pro Spiel |
| `game/scripts/` | Hauptmenü und Gemeinsames (Stil, Eingaben, Pixelschrift, Ton) |
| `game/bin/` | Fertig gebaute Bibliothek der Erdphysik von Goldgestein (GDExtension, Linux x86_64) |
| `native/goldgestein/` | Quellen dieser Bibliothek (C++) mit eigenen Tests |
| `game/audio/` | Klänge und Musik (WAV, erzeugt von `tools/make_audio.py`) |
| `starter/` | Godot-Projekt Starter-Oberfläche + Shell-Skript `stonehub-starter` |
| `installer/` | Kopf der selbstentpackenden Installationsdatei |
| `.github/workflows/release.yml` | Automatisches Release bei neuer `VERSION` auf `main` |
| `tools/make_audio.py` | Erzeugt alle Klänge und die Musik als WAV nach `game/audio/` (eigener Synthesizer) |
| `tools/build.sh` | Baut Spielpaket (`game`), Installationsdatei (`starter`) oder beides |
| `tests/test_starter.py` | Abnahme- und Randfalltests des Starters (ohne Bildschirm, lokale Test-Server) |
| `tests/test_hub.gd` | Tests für das Hauptmenü (Reihenfolge, Optionen-Reiter, Lautstärke, Musik) |
| `tests/test_bodenlos.gd` | Tests für Bodenlos (Bot spielt alle Level, Punkteregeln, Ablauf) |
| `tests/test_galactic.gd` | Tests für Galactic Crystal (Bauregeln, Flug, Drohnen, Nachwachsen, Shop, Garage, Speicherslots, Startbildschirm) |
| `tests/test_tractioneer.gd` | Tests für Tractioneer (Antriebsstrang, Fahrwerk, Traktion, Schlamm, Karte, Fahrten auf der Karte, Ablauf) |
| `tests/test_wuerfelwelt.gd` | Tests für Würfelwelt (Generator, Licht, Mesher, Nachladen, Wasser, Spieler, Hunger, Abbauen, Rezepte, Ofen, Farmen, Tiere, Spielstände, Ablauf) |
| `tests/test_alge.gd` | Tests für Alge Alge Alge (Muster, Gewinn, Glück, Glücksbringer, Runden, Theke, Setzkasten, Spielstand, Walzen, Ablauf) |
| `tests/test_steinfall.gd` | Tests für Steinfall (Steine und SRS, 7er-Beutel, T-Spins, Ablegezeit, Punkte, Modi, DAS/ARR, Bot-Dauerlauf, Ablauf, Klänge) |
| `tests/test_polyevolve.gd` | Tests für Poly-evolve (Panzerbaum, Level, Werte, Kampfregeln, alle Waffen, alle Modi, Bots und Rechenzeit, Ablauf, Klänge) |
| `tests/test_csno.gd` | Tests für CS:NO (Waffenwerte und -klassen, Zielen mit Zoom, Karte, Bewegung, Treffer, Granaten, Bombe, Wirtschaft, Seitenwechsel, Bots und Schwierigkeit, Zielhilfe, Ablauf, Rechenzeit) |
| `tests/test_mondwerk.gd` | Tests für Mondwerk (Daten, Karte, Bauregeln, Bänder, Kreuzung/Verteiler/Sortierer, Maschinen, Strom und Mondnacht, Missionen, Rakete, Spielstände, Ablauf; Bot spielt bis zum Raketenstart und misst die Rechenzeit) |
| `tests/test_steinclicker.gd` | Tests für Steinclicker (Daten, Zahlenformat, Preise, Produktion, Upgrades, Goldsteine, Erfolge, Urgestein, Offline-Ertrag, Spielstände, Ablauf mit A-Tasten und Touchscreen; Bot spielt zwei Stunden und misst die Rechenzeit) |
| `tests/test_jumpocalypse.gd` | Tests für Jumpocalypse (Sprungwerte, Weltgenerator mit erreichbarem Hauptweg, Plattformarten, Gegner, Herzen und Absturz, Nebel, Gegenstände, Figuren, Ereignisse, Punkte, Ablauf mit Tastendrücken; Kletter-Bot prüft die Schaffbarkeit und misst die Rechenzeit) |
| `tests/test_schwimmstein.gd` | Tests für Schwimmstein (Wasserformel, Ringwellen, Strömung, Wasserfälle, Luftzug; Weltgenerator lückenlos und zusammenhängend, Bau jeder Raumart; Schwimmlage, Tempo, Trägheit, Lenken, Gleiten, Kentern, Segeln, Luftkissen, Kielwasser, Anstoßen je Boot; Figur, Flaschenposten, Spielstand, Ablauf mit Tastendrücken, Rechenzeit) |
| `tests/test_athena.gd` | Tests für Athena (alle Räume: Größe, Zeichen, Übergänge auf beiden Seiten gleich, Türen, Treppen und Ausgänge; Geschichte von Anfang bis Ende mit echten Eingaben durchgespielt; Rätsel, Zauber, Schlüssel, Gegner, Bosse, Laden, Fallen und Weiter, Spielstand versionsübergreifend, Rechenzeit) |
| `tests/test_pokestein.gd` | Tests für Pokestein (Daten aller Wesen, Attacken und Gegenstände; alle Karten: Zeichen, Bilder, Warps, Kanten auf beiden Seiten; jedes Skript und jeder Verweis; welche Gebiete mit welchen Feldkräften erreichbar sind, Eis- und Lavarätsel lösbar; Kampf, Rhythmus, Fangen, Entwicklung, Uhr, Spielstand versionsübergreifend, Ereignisse mit echter Welt, Rechenzeit, echte Spielszene mit Tastendrücken, alle Klänge) |
| `tests/test_orbitwerk.gd` | Tests für Orbitwerk (Daten, Zahlenformat, Energienetze und Produktion, Eingänge und Zustände, Bauen/Ausbauen/Abreißen, Raketen und Starts, Orbitales Tanken, Startautomatik, Asteroiden-Lager und Routen, Replikatoren, Dyson-Segmente, Missionen, Prestige und Technologien, Offline-Ertrag, Spielstände versionsübergreifend, echte Spielszene mit Tastendrücken und Touchscreen, alle Klänge); der Bot aus `tests/ow_bot.gd` spielt das ganze Spiel bis zur geschlossenen Sphäre und misst die Rechenzeit |
| `tests/test_goldgestein.gd` | Tests für Goldgestein (Daten, Karte, Bibliothek passt zu den Quellen, Gelände mit Mengen- und Goldbilanz, Arbeits-Bot: drei Bagger graben und beladen Muldenkipper, Fels und fremde Schürffelder, Anschlagkante mit allen 12 Maschinen, Radlader und Raupe am Haufen, Waschanlage, Goldkurs, Spielstände, echte Spielszene mit Tastendrücken, Klänge, Rechenzeit); einzelne Teile mit `-- bagger anlage …` |
| `tests/test_stonecart.gd` | Tests für Stonecart (Daten, Streckengeometrie und Startaufstellung, alle Lücken in 50 und 150 ccm schaffbar, Fahrphysik: Gas, Münzen, Hüpfer, Drift mit Mini-Turbo, Raketenstart, Fehlstart, Windschatten, Offroad, Bande, Bergung, Turbo-Schanze; jedes Item, Wirkungen im Einzelnen, Verteilung nach Platz; KI-Rennen mit 8 Karts auf allen Strecken und gespiegelt, Grand-Prix-Wertung, Fortschritt und Geister versionsübergreifend, echte Spielszene mit Tastendrücken, alle Klänge, Rechenzeit) |
| `tests/test_steingott.gd` | Tests für Steingott (Daten, Meldungen und Bilder mit Animationsbildern, Weltgenerator in mehreren Welten, Wegsuche im Hintergrund und Zusammenhang, Wachstum, Zeitalter, Wahrzeichen, Ausbreitung, Bahnen, Seewege und Flugrouten mit Fahrzeugen und Handel, Diplomatie, Kriege mit Eroberung und Untergang, Sonderregeln (Unterwasserstädte, Panzerzüge, Truppentransporte, Tarnung), alle Götterwerkzeuge, Spielstände versionsübergreifend und mit Weltgröße, echte Spielszene mit Laden im Hintergrund, Zoom zum Zeiger und Tastendrücken, alle Klänge, Rechenzeit eines Weltkriegs) |
| `tests/test_schlidderstein.gd` | Tests für Schlidderstein (Wertung mit allen Abbruchgründen, Fahrphysik: Ruhelage, Kupplung, Abwürgen, Schalten, Automatik, Handbremse, Kupplungskick, Nachlauf; Drift-Bot hält mit jedem Auto 60 s Kreisdrift und driftet über den Kieselring, Strecken und Insel mit Parkhaus und Tunnel, Kamera, Aufgaben, Freischalten, Spielstand versionsübergreifend, echte Spielszene mit Tastendrücken, alle Klänge, Rechenzeit) |
| `tests/test_kehrwerk.gd` | Tests für Kehrwerk (Daten, alle Viertel mit erreichbarem Schrott, Arbeit der Roboter mit Mengenbilanz, Akku, Verschleiß und Pannen, Lager, Markt, Team, Aufträge, Projekte, Tageswechsel, Spielstände versionsübergreifend, echte Spielszene mit Tastendrücken und Antippen, gebündeltes Zeichnen, alle Klänge); der Bot aus `tests/kw_bot.gd` spielt bis zum Hafenfest und misst die Rechenzeit |
| `CHANGELOG.md` | Änderungen je Version |
| `VERSION` | Version von Stonehub (Release-Tag `v<VERSION>`) |
| `starter/VERSION` | Version des Starters |

## Bauen und testen

```bash
GODOT=/pfad/zu/godot-4.7.2 tools/build.sh all
python3 tests/test_starter.py
$GODOT --headless --path game --script ../tests/test_hub.gd
$GODOT --headless --path game --script ../tests/test_bodenlos.gd
$GODOT --headless --path game --script ../tests/test_galactic.gd
$GODOT --headless --fixed-fps 90 --path game --script ../tests/test_tractioneer.gd
$GODOT --headless --path game --script ../tests/test_wuerfelwelt.gd
$GODOT --headless --path game --script ../tests/test_alge.gd
$GODOT --headless --path game --script ../tests/test_csno.gd
$GODOT --headless --path game --script ../tests/test_mondwerk.gd
$GODOT --headless --path game --script ../tests/test_steinclicker.gd
$GODOT --headless --path game --script ../tests/test_jumpocalypse.gd
$GODOT --headless --fixed-fps 90 --path game --script ../tests/test_schwimmstein.gd
$GODOT --headless --path game --script ../tests/test_athena.gd
```

`--fixed-fps 90` bei Tractioneer: Die Fahrphysik läuft über die Physik-Engine – so gibt es einen
Physikschritt pro Bild, und der Test läuft so schnell wie möglich statt in Echtzeit.

### Erdphysik von Goldgestein

Die Bibliothek liegt fertig gebaut in `game/bin/`, für Spiel, Tests und Release muss nichts übersetzt werden. Nach
Änderungen in `native/goldgestein/` neu bauen und mit einchecken (`test_goldgestein` vergleicht die Prüfsumme der Quellen):

```bash
GCPP=/pfad/godot-cpp GCPP_BUILD=/pfad/godot-cpp-build CXX="zig c++ -target x86_64-linux-gnu.2.28" sh native/goldgestein/build.sh
sh native/goldgestein/build.sh test   # Mengen, Gold und Werkzeuge ohne Godot
```

Im Spielpaket liegt `libgoldgestein.linux.x86_64.so` neben dem Programm.

### Maschinenmodelle von Goldgestein

Kipper, Radlader und Raupen liegen fertig als `.glb` in `game/games/goldgestein/models/`. `tools/modelle/` baut sie neu und
liest die Maße aus `gg_defs.gd`. Nach Änderungen an Maßen oder Modellbauer das betroffene Modell neu bauen und mit einchecken:

```bash
pip install bpy
python3 tools/modelle/fahrzeuge.py k25 game/games/goldgestein/models/k25.glb
```

Voraussetzung für den Export: offizielle Linux-Export-Vorlagen 4.7.2 in
`~/.local/share/godot/export_templates/4.7.2.stable/`.

## Release erstellen (automatisch)

1. `VERSION` erhöhen (SemVer `0.MINOR.PATCH`) und nach `main` pushen
2. Der Workflow `.github/workflows/release.yml` testet, baut und veröffentlicht Release `v<VERSION>`
   mit `stonehub-<VERSION>.zip` und `stonehub-<VERSION>.zip.sha256` (Dauer ca. 3–5 Minuten)
3. Der Starter auf dem Deck holt sich das neueste Release beim nächsten Start automatisch

Gibt es das Release schon, passiert nichts. Schlagen Tests oder Build fehl, entsteht kein Release.
Manuell anstoßen: GitHub → **Actions** → **Release** → **Run workflow**.
Ein veröffentlichtes Release nie nachträglich ändern – immer eine neue Versionsnummer verwenden.

## Installation auf dem Deck

1. `stonehub-installer-<STARTER_VERSION>.sh` aufs Deck kopieren (z. B. per LocalSend)
2. Desktop-Modus → Konsole: `bash ~/Downloads/stonehub-installer-<STARTER_VERSION>.sh`
3. In Steam: „Ein Nicht-Steam-Spiel hinzufügen“ → `~/Stonehub/stonehub-starter`

## Deinstallation

`~/Stonehub` löschen (Starter, Versionen, Logs), Spielstände liegen in `~/.local/share/stonehub`.
Den Eintrag in Steam entfernen.
