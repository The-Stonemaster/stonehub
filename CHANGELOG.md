# Änderungen

Ausführliches Protokoll mit Ursachen und Entscheidungen: Claude-Projekt „Vibedeck“,
`dokumentation/entwicklungsprotokoll.md`.

## v0.31.0 – 30.12.2026

- **Goldgestein, alle Kipper, Radlader und Raupen neu modelliert**, so fein wie der Bagger: Kabinen mit Sitz, Lenkrad
  oder Hebeln, Spiegeln und Scheibenwischern, Profilreifen, laufende Ketten, Schläuche, Trittstufen, Schmutz und Kratzer
- **Kipplaster ganz neu:** kantige Haube, hochgezogener Stoßfänger, gekantete Mulde mit schräger Stirnwand und gerippter
  Heckklappe, beim K25 Kippzylinder außen. Die Klappe schwenkt beim Kippen auf
- **Radlader** mit beweglichem Umlenkhebel zur Schaufel, **Raupen** mit Schubarmen, Hubzylindern und Aufreißer (R18, R45)
- **Anzeigen in jeder Kabine:** Drehzahl, Tempo und Gang, dazu Ladung und Mulde, Schaufel oder Schild
- **Arbeitslicht** (X, Tastatur L) jetzt bei allen Maschinen
- K25: Mulde und Hinterachsen sitzen 30 cm weiter vorn. Die Mulden aller Kipper liegen tiefer. Spielstände passen weiter
- Technik: `tools/modelle/` baut die Modelle aus den Maßen der Fahrphysik

## v0.30.0 – 27.12.2026

- **Goldgestein neu gebaut, auf Basis des Bagger Simulators:** Erde, Bagger, Kabine, Himmel, Wald und Motorklang kommen
  von dort. Gold, Waschanlage, Schürffelder, Händler und alle 12 Maschinen bleiben
- **Erde:** Zellen von 12,5 statt 50 cm. Boden bricht vor der Schneide auf, rieselt nach, bleibt als Körner im Löffel
  und in der Mulde liegen; Reifen und Ketten hinterlassen Spuren. Radlader und Raupen arbeiten mit derselben Erde
- **Bagger:** neues Modell in drei Größen mit laufenden Ketten, Zylindern und Schläuchen, Kabine mit Bildschirm
- **Steuerung Bagger:** L2/R2 linke und rechte Kette vor, L1/R1 zurück, Steuerkreuz fährt und dreht, L3 Fahrstufe,
  X Arbeitslicht. R3 schaltet bei allen Maschinen das Umsehen mit dem rechten Stick ein und aus
- **Auflösung passt sich an**, wenn die Grafik für 90 Bilder/s zu lange braucht
- **Spielstände beginnen neu.** Ein alter Stand bleibt als Kopie (`.v1`) liegen, wenn auf dem Platz neu begonnen wird
- Technik: Erdphysik als eigene Bibliothek (`native/goldgestein/`), sie liegt im Spielpaket neben dem Programm

## v0.29.2 – 27.12.2026

- **Goldgestein:** Vor den Trichtern der Waschanlage liegt jetzt eine durchgehende Anschlagkante mit Warnstreifen.
  Räder und Ketten kommen nicht mehr darüber, auch nicht mit Schwung oder über einen Haufen. Mulde, Schaufel und
  Löffel reichen weiter über die Kante. Ein Rutschblech schließt den Spalt zwischen Kante und Trichter

## v0.29.1 – 23.12.2026

- **Hauptmenü:** Die neuesten Spiele stehen jetzt oben. Kehrwerk ist der erste Eintrag, Bodenlos das letzte Spiel;
  „Optionen“ und „Über Stonehub“ bleiben ganz unten

## v0.29.0 – 23.12.2026

- **Neues Spiel „Kehrwerk“** (zwanzigster Eintrag im Hauptmenü, unter Schlidderstein): Manager-Spiel mit
  Kehrrobotern, die eine zugemüllte Küstenstadt wieder bewohnbar machen
- **Sechs Robotermodelle** (Murmel, Stelzer, Zwicker, Schlürf, Funkel, Wuchter) mit eigenen Wegen und Stärken, dazu elf
  Eigenheiten, zehn Stufen und vier Module. Sie suchen Schrott, laden ab und laden auf von allein; Viertel, Aufgabe
  und Arbeitstempo bestimmt der Spieler
- **Akku, Verschleiß und Laune:** Ohne Wartung kommt die Panne, zu viel Vollgas kostet Laune
- **Werkhof** mit sechs Ausbauten, Sortieranlage, Markt mit schwankenden Preisen, Selbstverkauf und Zukauf, Aufträge
- **Fünf Viertel** und **zwanzig Projekte**, einige mit Sonderwirkung; saubere Felder blühen auf
- Fünf Wetterlagen mit Vorhersage, Sturmfluten, 16 Fundstücke, 15 Briefe des Stadtrats bis zum Hafenfest
- Tempo ×1, ×2, ×4 und Anhalten, tägliche Abrechnung, Betriebsbuch mit acht Seiten, Bedienung auch per Antippen
- 22 Klänge und zwei Musikstücke; drei Speicherplätze mit Autospeichern, versionsübergreifend

## v0.28.0 – 22.12.2026

- **Neues Spiel „Schlidderstein“** (neunzehnter Eintrag im Hauptmenü, unter Steingott): Low-Poly-Drift-Simulator.
  Wer durchgehend driftet, sammelt eine Serie; länger als 4 Sekunden ohne Drift schreibt sie gut, Wand, Dreher
  und Zurücksetzen verwerfen sie. Multiplikator bis ×10 durch Driftzeit und Richtungswechsel
- **Echte Fahrphysik ohne Fahrhilfen** (90 Hz, vier Unterschritte): Einzelradfederung mit Gewichtsverlagerung,
  Reifen mit kombiniertem Schlupf, Drehmomentkurven, Turboloch, Kupplung zum Anfahren und für den Kupplungskick,
  Abwürgen und Anlasser, Sperrdifferential, Handbremse, sechs Untergründe. Stick in der Mitte heißt „Hände
  locker“: der Nachlauf stellt die Räder in Fahrtrichtung
- **Steuerung:** linker Stick lenkt, R2 Gas, L2 Bremse, X Handbremse, L1 Kupplung, R1/A hoch und runter, rechter
  Stick Kamera, Y Kamerawechsel. **Schaltautomatik** in der Pause wählbar
- **Kamera** blickt ohne Eingabe dorthin, wo der Wagen hindriftet; vier Kameras
- **Acht Autos** (sechs Drifter, zwei Spaßautos) mit Abstimmung (zehn Regler) und sechs Lackierungen in der Garage
- **Vier Driftstrecken:** Kieselring (Tag), Mondpass (Nacht, Scheinwerfer), Hafenbecken (Abend), Steinbruch
  (Schotter und Asphalt)
- **Schlidderinsel**, 1,6 × 1,6 km frei befahrbar: Küstenstraße, Kieselberg mit Serpentinen und Tunnel, Hafenstadt mit
  Kreisverkehr und Parkhaus, Hafen, Industriegebiet, Flugplatz, Steinbruch; 30 Driftzonen, 12 Torläufe,
  10 Serienziele, 50 versteckte Schliddersteine, vier Garagen mit Schnellreise, Karte mit Markierung
- **Freischalten** über das Punktekonto (Autos, Strecken), Steine und Goldmedaillen (Lackierungen)
- Dichter Reifenrauch, Staub, Funken, bleibende Reifenspuren, Vibration, 50 Klänge mit acht Motoren und acht
  Musikstücke
- Fortschritt mit Autospeichern, versionsübergreifend

## v0.27.0 – 22.12.2026

- **Neues Spiel „Steingott“** (achtzehnter Eintrag im Hauptmenü, unter Goldgestein): Gott-Simulation in einer
  Pixelwelt von oben – du steuerst keine Einheiten, du formst die Welt und siehst Völkern beim Wachsen, Handeln
  und Kriegführen zu
- **Große Zufallswelt** (640 × 400 Felder) mit Kontinenten, Inseln, Gebirgsketten, Wäldern, Steppen, Wüsten und
  verschneiten Polen. Das Gelände malt ein Shader Pixel für Pixel: geschwungene Küsten mit Brandung, Wellen
  und Glitzern, Wälder aus einzelnen Bäumen (im Norden Nadelwald), Dünen, Fels mit Licht und Schatten,
  Schneegipfel, Blumenwiesen; Grenzen der Völker als Linien in Volksfarbe
- **Zoom zum Zeiger** von 0,25× (ganze Welt) bis 6×; bei weitem Blick werden Einheiten zu Punkten und Städte zu
  Zeichen in Volksfarbe, mit Zoomanzeige
- **Fünf Völkerarten:** Stählerne Union (Eisenbahn, Häfen, Flughäfen; Kampfpanzer, Großkampfschiffe,
  Jagd-U-Boote, Überschalljäger), Messing-Dominion (Dampf und Zeppeline, Dampfkolosse, Panzerzug Eisenfaust,
  Zahnradtitanen, Himmelsfestungen), Thron der Tiefe (Unterwasserstädte; Mantarochen, Panzerhaie,
  Kriegskraken, Abyss-Seeschlangen, Leviathane), Bergkönige (Tunnelbahnen, Basaltgolems, Magmaschleudern,
  Erdwürmer, Bergtitanen) und Ewiger Hain (Baumstädte, Rankenpfade, Eichenriesen, Greifenreiter,
  Smaragddrachen); sieben Völker zu Beginn, je fünf Zeitalter mit neuen Einheiten und Verkehrsmitteln;
  37 Einheiten zu Land, zu Wasser, in der Luft und unter Wasser
- **Pixelgrafik mit Licht und Bewegung:** alle Einheiten, Fahrzeuge und Gebäude mit Licht von oben links und
  zwei Animationsbildern (Beine, Flügel, Propeller, Ketten, Schaufelräder, Tentakel, wehende Fahnen, blinkende
  Fenster); Städte wachsen mit Stadtmauern und Türmen, Hauptstädte errichten ein Wahrzeichen ihres Volkes
  (Turm der Union, Großes Zahnwerk, Perlenkuppel, Thronberg, Weltenbaum); Züge mit Wagen, Kielwasser,
  Rauch aus Schloten und Dampfmaschinen, Mündungsfeuer, Explosionen mit Feuerball, Trümmern und Druckwelle,
  sinkende Wracks, abstürzende Flieger, Großbrände, Blitze und Lichtblitz bei Meteor und Gewitter
- **Verkehr und Handel:** Völker bauen selbst Bahnen, Häfen mit Seewegen und Flughäfen mit Fluglinien, auch zu
  befreundeten Nachbarn; Züge, Frachter, Walkarawanen, Zeppeline und Greifenboten fahren sichtbar und bringen Gold
- **Diplomatie und Krieg:** Stimmung zwischen Nachbarn, Kriegserklärungen, Frieden und Waffenruhe; Heere ziehen
  über Land und See, Städte werden belagert, erobert oder ausgelöscht, Völker gehen unter; Meldungen in
  wechselnden Worten
- **11 Götterwerkzeuge:** Allsehendes Auge, Weltformen (Land, Meer, Gebirge, Wald, Wüste, Hügel), Volk
  erwecken, Stadt stiften, Göttersturm, Erdenzorn, Sternenfall, Goldener Segen, Schwarze Seuche, Zwietracht
  säen, Götterfrieden; Tempo Pause/1×/2×/4×, Völker-Übersicht
- Welten entstehen und laden im Hintergrund mit Ladebild; feste Rechenraten getrennt von der Darstellung,
  Wegsuche im Hintergrund, Obergrenzen für Einheiten, Fahrzeuge und Effekte (Ziel 90 Bilder je Sekunde)
- Drei Spielstände mit Autospeichern, versionsübergreifend
- 24 eigene Klänge und eine ruhige Musik; alle übrigen Klänge unverändert
- Tests: `test_steingott`; in der Release-Automatik

## v0.26.0 – 21.12.2026

- **Neues Spiel „Goldgestein“** (siebzehnter Eintrag im Hauptmenü, unter Stonecart): Goldschürf-Simulation in
  einem Low-Poly-Steinbruch – an verschiedenen Stellen goldreichen Kies fördern, waschen, Gold verkaufen und
  nach und nach größere Maschinen, Schürffelder und Anlagen kaufen
- **Echte Physik:** verformbarer Boden als Höhenfeld mit Schichten (Abraum, Goldkies mit Gehalt, Fels), Gold im
  Kies zum Fels hin reicher; Schüttgut fliegt als Teilchen, landet in Mulden und Bunkern oder auf dem Boden und
  rutscht nach Böschungswinkel ab; Mengen und Gold gehen nie verloren
- **Fahrzeugphysik:** Räder mit Federung, Reifenreibung, Diesel mit Wandler und Automatik, Knicklenkung;
  Ketten mit Hydromotor; Ladung ändert Masse und Schwerpunkt; Maschinen können kippen (Bergen in der Pause)
- **Hydraulik und Grabkraft:** Bagger mit ISO-Steuerung, Pumpe teilt den Strom, Zylinder bleiben stehen, wenn
  der Boden zu fest ist; der Boden hält Löffel, Schaufel und Schild starr-plastisch fest – bis zur Grenze stützt
  sich die Maschine ab oder wird geschoben, darüber wird geschnitten; Fels ist nicht zu graben
- **12 Maschinen:** Kettenbagger (5, 22, 60 t), Muldenkipper (Dumper, Knicklenker, Starrkipper), Radlader und
  Planierraupen in drei Größen; detailreiche Führerhäuser innen und außen (Sitz, Joysticks, Fahrhebel, Lenkrad,
  Rundinstrumente mit Zeigern, Bildschirme, Schalter, Spiegel, Wischer, Rundumleuchte); Kamera hinter der
  Maschine oder im Führerhaus
- **5 Schürffelder** mit eigenem Abraum, Kies, Gehalt und Härte; **Waschanlage** in vier Stufen (Rinnenwäsche,
  Siebanlage, Trommelanlage, Großanlage) mit Aufgabebunker, Rinnen und Halde; die Halde muss abgetragen werden
- **Automatik des Waschens:** Füllstandsautomatik, Rinnen-Automatik, Vorratsbunker mit Zuteilband, Großbunker,
  langes Haldenband und Schwenkband, dazu Rinnenmatten, Goldraum und Feinkornrinnen für mehr Ausbeute
- **Tablet** (Select): Karte mit Schürffeldern, Anlage, Händler, Gold (Kurs schwankt um ±15 %, Verlauf),
  Statistik; drei Spielstände mit automatischem Speichern, versionsübergreifend
- 17 eigene Klänge und 2 Musikstücke; alle übrigen Klänge unverändert
- Tests: `test_goldgestein` (Daten, Karte, Gelände mit Mengen- und Goldbilanz, Arbeits-Bot mit drei Baggern,
  Fels und Schürffelder, Muldenkipper, Radlader, Raupe, Waschanlage und Automatik, Goldkurs, Spielstände,
  echte Spielszene mit Tastendrücken, Klänge, Rechenzeit); in der Release-Automatik

## v0.25.0 – 14.12.2026

- **Neues Spiel „Stonecart“** (sechzehnter Eintrag im Hauptmenü, unter Orbitwerk): Kart-Rennspiel im Stil der
  Handheld-Kartrennen der 2000er – detaillierte Low-Poly-Umgebungen, glatte, geschwungene Fahrbahnen und
  detailreiche Fahrer
- **8 Fahrer:** Steinmagier (aus Athena), Kim, Bruno und R-7 (aus Jumpocalypse) sowie die neuen Steinwesen
  Kiesel-Kobold, Kristallfee, Basalt-Bär und Bernstein-Fuchs – leicht, mittel, schwer; **3 Karts**
  (Kieselflitzer, Granitrenner, Felsbrecher) mit eigenen Fahrwerten
- **4 Strecken im Kiesel-Cup:** Kieselwiesen (grüne Hügel, Tunnel, Windmühle, Sprung über den Teich),
  Rotfels-Schlucht (Canyon, Steilwand ohne Bande, Felsbögen, Achterschleife unter der Brücke), Rankenstadt
  (überwucherte Großstadt mit Hochhäusern, Autowracks und Trümmerregen) und Sternenbahn (Leuchtbahn im All mit
  Wendel um einen Planeten, Sprung mit wenig Schwerkraft, Asteroiden, Raumstation)
- **Fahrtechniken:** Hüpfer und Drift, Mini-Turbo durch Gegenlenken (blaue, dann rote Funken),
  Raketenstart und Fehlstart, Windschatten, Münzen (bis zu 10, etwas schneller), Turbofelder und
  Turbo-Schanzen, Offroad bremst, Bergung nach einem Sturz
- **45 Items:** der Satz der DS-Fassung, die weiteren Items der Reihe (unter eigenen Namen) und fünf eigene:
  Funkenstein, Kieselspur, Platztausch-Rune, Felslawine, Sturmstein; Verteilung nach Platz
- **Modi:** Grand Prix (vier Rennen, Punkte, Siegerehrung mit Pokal und Wertung) in 50, 100 und 150 ccm und
  gespiegelt (nach Gold in 150 ccm), Einzelrennen, Zeitfahren mit Geist der Bestzeit; Rekorde
- Gegner fahren die Ideallinie, driften mit Mini-Turbo, nutzen Items und weichen Fallen aus
- Fortschritt (Rekorde, Pokale, Auswahl) und Geister versionsübergreifend gespeichert
- 50 eigene Klänge und 8 Musikstücke; alle übrigen Klänge unverändert
- Tests: `test_stonecart` (Daten, Strecken, Fahrphysik, alle Items, KI-Rennen, Wertung, Fortschritt und Geister,
  echte Spielszene mit Tastendrücken, Klänge, Rechenzeit); in der Release-Automatik

## v0.24.0 – 12.12.2026

- **Neues Spiel „Orbitwerk“** (fünfzehnter Eintrag im Hauptmenü, unter Pokestein): Aufbauspiel im Weltraum vom
  ersten Sondenstart bis zur Dyson-Sphäre. Kernprinzip: Rohstoffe vor Ort abbauen und verarbeiten statt teuer
  von der Erde zu starten – jede Stufe macht das Spiel deutlich schneller
- **Karte:** das Sonnensystem aus leuchtenden Vektorlinien wie bei alten Vektor-Automaten – Erde mit Mond und
  Orbitalwerft, Asteroidengürtel mit Ceres, Vesta und Psyche, Helios-Station und Sonne; jeder Körper zeigt
  seine Anlagen als Sechsecke mit Vektor-Symbolen; Flüge, Transportrouten und die wachsende Sphäre sind zu sehen;
  Nahansicht und Systemansicht
- **Fünf Phasen:** Erde (Kraftwerk, Bergwerk, Raffinerie, Raketenwerft, Startrampe – jeder Start kostet viel
  Treibstoff), Mond (Regolith-Bagger, Schmelze, Eisbohrer, Elektrolyse; Orbitales Tanken spart Erd-Treibstoff),
  Asteroidengürtel (Mining-Drohnen, Erz-Raffinerien, Frachterdocks als Transportrouten), Raumstationen
  (Orbitalwerft mit selbstreplizierenden Fabriken) und die Dyson-Sphäre (Segmentfabrik und Segmentkatapult an
  der Helios-Station, jedes Segment liefert Energie)
- 16 Gebäude mit Stufen (Meilensteine verdoppeln die Leistung), zwei Energienetze, Lager für Erde, All und jeden
  Asteroiden, Ortsboni, Zustandsanzeigen („Wartet auf Regolith“, „Zu wenig Energie“); Sonden, Frachtraketen und
  Startautomatik
- 22 Missionen mit Belohnungen und Tipps; **Prestige „Neues Sonnensystem“** ab 10 % Sphäre: Sternkarten für
  10 dauerhafte Technologien
- Drei Spielstände mit Autospeichern und Offline-Ertrag (auch nach dem Ruhezustand des Decks), versionsübergreifend
- 20 eigene Klänge und eine weite Synthesizer-Musik; alle übrigen Klänge unverändert
- Tests: `test_orbitwerk` (Logik, Spielstände, echte Spielszene mit Tastendrücken, Bot spielt das ganze Spiel
  bis zur Sphäre, Rechenzeit, Klänge); in der Release-Automatik

## v0.23.0 – 08.12.2026

- **Neues Spiel „Pokestein“** (vierzehnter Eintrag im Hauptmenü, unter Athena): Sammel- und Kampf-Rollenspiel
  im Pixelstil der Handhelds mit zwei Bildschirmen (320 × 200, vierfach vergrößert). In der Grabung von Kieselbach
  wurde der Urstein gefunden – zwölftausend Jahre alt, mit Ritzungen von Menschen, die gemeinsam mit Wesen
  kämpften. Prof. Feldspat schickt dich los, die acht Stücke von Uras Tafel zu finden
- **Welt Felsmark:** vier Orte (Kieselbach, Torfmoor, Muschelhafen, Gratheim), sieben Routen und acht
  Fundstätten über und unter der Erde – Hünengrab, Steinkreis im Moor (Zeichenrätsel), Leuchtgrotte
  (Dunkelheit, Kristallschalter und Farbsperren), Brandungshöhle (Strömungen), Glutkammern (Felsblöcke in die
  Lava stemmen), Gletscherhöhle (Eisrutschen), Sternwarte am Gipfel (nur nachts) und die Tiefe unter der
  Grabung; Häuser, Rasthäuser mit Heilquelle und Rasten, Läden, Museum mit Fossil-Maschine
- **Wächter und Geister:** acht Wächter-Geister aus der Steinzeit kämpfen mit Urzeit-Wesen; jedes Tafelstück
  erzählt ein Kapitel aus Uras Leben und bringt eine Feldkraft (Zerschlagen, Leuchten, Schwimmen, Stemmen,
  Klettern, Graben); nachts streifen Steinzeit-Geister als Trainer umher; Rivale Lasse mit dem Startwesen
  mit Typvorteil in sechs Kämpfen; rund 30 Trainer; am Ende das Kristallwesen Lithara und der Abspann
- **Kampf:** 65 eigene Wesen mit Entwicklungen, 15 eigene Typen, rund 140 Attacken, 42 Fähigkeiten, Zustände,
  Werte-Stufen, Volltreffer, Fangsteine (auch Nacht- und Sonnenstein), Erfahrung fürs ganze Team
- **Tag und Nacht:** eigene Spieluhr (24 Spielstunden = 20 Minuten, nicht die Uhr des Decks); Wesen mit
  Tagrhythmus sind bei Tag stärker und nachts schwächer, Nachtwesen umgekehrt; manche Wesen erscheinen oder
  entwickeln sich nur zu ihrer Zeit; Rasten im Rasthaus bis Morgen, Mittag, Abend oder Nacht
- Drei Spielstände mit Autospeichern (versionsübergreifend, unbekannte Felder bleiben erhalten)
- Grafik komplett im Code gezeichnet (Wesen, Kacheln, Figuren, Kampfhintergründe); 58 eigene Klänge und zehn
  eigene Musikstücke; alle übrigen Klänge unverändert
- Tests: `test_pokestein` (Daten, Karten, Skripte, Fortschritt je Feldkraft, Kampf, Uhr, Spielstand,
  Ereignisse, Rechenzeit, echte Spielszene, Klänge); in der Release-Automatik

## v0.22.0 – 06.12.2026

- **Neues Spiel „Athena“** (dreizehnter Eintrag im Hauptmenü): Pixelabenteuer von oben im Stil der
  16-Bit-Heimkonsolen mit rund 30 Minuten Geschichte – der Steinmagier rettet die KI Athena aus ihrem Turm,
  den das Kriegsprogramm ARES an sich gerissen hat
- **Welt:** Tal Kieselgrund mit Dorf (Hütte, Dorfälteste, Schmiede, Laden), Seeufer, Flüsterwald, Fluss mit
  versunkener Brücke, Steinkreis, Hochland und elektrisch geladenem Ruinenfeld; Raumwechsel über den Rand mit
  Bildlauf, Türen und Treppen mit Blende
- **Zwei Dungeons:** Wurzeltempel (Schlüssel, Druckplatte, Gruben, Steinaugen, großer Schlüssel, Boss
  Mooskoloss) und Athenas Turm über drei Etagen (Rostwächter, Laser, Stromboden, rissige Wände,
  Kristallschalter, Boss ARES mit Schildknoten und Laserstrahl)
- **Ausrüstung:** Sternenklinge, Bogen der Alten und vier Steinzauber – Steingeschoss, Steinblock (Platten
  beschweren, Gruben füllen, Laser aufhalten, schieben), Steinhaut (halber Schaden, schützt vor Strom), Beben
  (betäubt, bricht rissige Wände und Felsbrocken); Magie lädt sich langsam auf
- Herzen in Vierteln, Herzcontainer nach jedem Boss, Herzteil und Heiltrank bei Tilda, Kiesel als Währung,
  Fallen mit „Weiter“ am Dungeon-Eingang bzw. im Dorf
- Figuren, Texte und Zwischensequenzen (Einleitung, Athena spricht durch Runensteine und Steinkreis, ARES
  spottet), Abspann mit Spielzeit; danach weiter im Tal
- Drei Spielstände mit Autospeichern bei jedem Raumwechsel und wichtigen Funden (versionsübergreifend)
- Pause mit aktuellem Ziel, Ausrüstung und Karte des Gebiets
- Pixelgrafik komplett im Code erzeugt; 43 eigene Klänge und sechs eigene Musikstücke (Oberwelt, Dorf,
  Tempel, Turm, Boss, Athenas Thema); alle übrigen Klänge unverändert
- Tests: `test_athena` (Räume und Übergänge, Mechaniken, Spielstand, ein Bot spielt die ganze Geschichte
  mit echten Eingaben durch, Rechenzeit, echte Spielszene); in der Release-Automatik

## v0.21.0 – 02.12.2026

- **Neues Spiel „Schwimmstein“** (zwölfter Eintrag im Hauptmenü): Boot-Simulator in 3D (Low Poly) nach Leons
  Vorlagebild – überflutete, helle Fliesenhallen mit dicken Säulen, Wasserfällen aus runden Oberlichtern,
  Ranken und Pflanzeninseln, türkisem Wasser mit Lichtnetz am Boden
- **Endlos erzeugt, jede Fahrt anders:** Säulenhallen, Gartenhallen, Bahnenbecken, Kuppelsäle mit großem
  Wasserfall oder Insel, Kanäle (teils mit Strömung) und kleine Kammern, verbunden durch Bögen; alle Räume sind
  miteinander verbunden. Räume werden beim Fahren im Hintergrund gebaut und hinter dir wieder entfernt
- **Acht Boote mit eigener Physik:** Kajak (LT/RT paddeln links/rechts), Ruderboot (rückwärts sitzend, dreht auf
  der Stelle), Schwan-Tretboot, Schlauchboot mit Außenborder, Sportboot mit Z-Antrieb, Jetski (lenkt nur mit
  Schub), Luftkissenboot (rutscht, fährt über die Stege) und Segeljolle (Schot trimmen, nicht gegen den Wind)
- **Wasserphysik:** Auftrieb je Rumpfsäule auf den echten Wellen (Krängen, Stampfen, Schaukeln), Widerstand
  längs/quer, mitbewegte Wassermasse (Trägheit), Wellenwiderstand und Gleiten, Kielwasser aus Ringwellen,
  in dem andere Boote und das eigene später schaukeln, Wasserfälle drücken und treiben weg, Strömung, Kentern
  und Aufrichten (Y)
- **Die Fahrerin aus der Vorlage** (blaue Jacke, Zopf, Rucksack) paddelt, rudert, tritt, lenkt und reitet aus
- **40 Flaschenposten:** treiben in stillen Ecken, hinter Wasserfällen und in Kammern, funkeln und klingen
  leise; jede enthält die nächste Botschaft einer kleinen Geschichte; Album (Select), Sammlung wird gespeichert
- Spiegelung der Halle im Wasser (in der Pause abschaltbar), Gischt, eigene Klänge und verträumte Musik
- `test_schwimmstein`: 109 Prüfungen (Wasser, Welt, alle Boote, Figur, Flaschenposten, Ablauf mit
  Tastendrücken, Rechenzeit); `test_hub` prüft Schwimmstein unter Jumpocalypse

## v0.20.1 – 02.12.2026

- **Jumpocalypse: neuer Look** nach Leons Vorlage – sonnige, verlassene Großstadt im Anime-Stil statt Abenddämmerung:
  kräftig blauer Himmel mit Quellwolken, ferne Skyline mit abgebrochenen Spitzen, helle bemooste Betontürme mit
  blauen Glasfenstern, Laubbüscheln und Ranken, Dunst für die Tiefe; Fassaden mit rostigem Fallrohr und Leitern
- Rostorange Geländer und Körbe, helle Betonbalkone, Rankenbrücken mit Blüten; alle Plattformen mit dunklem Umriss,
  damit sie sich vom hellen Hintergrund abheben
- Unten ein Kanal mit Lichtreflexen, Pflaster mit Grasbüscheln und eine Wäscheleine zwischen den Laternen
- Tageszeit wandert mit der Höhe: Tag, Nachmittag, Sonnenuntergang ab 500 m, Nacht ab 750 m
- Kim mit langen schwarzen Haaren, weißem Shirt und Jeansshorts; Giftnebel jetzt giftig gelbgrün (hebt sich vom Laub ab)
- Schriftzug weiß-himmelblau mit tiefblauem Umriss; leichte Leiste hinter der Anzeige oben

## v0.20.0 – 02.12.2026

- **Neues Spiel „Jumpocalypse“** (elfter Eintrag im Hauptmenü): endloser Kletter-Plattformer in Pixelgrafik –
  an den Fassaden überwucherter Wolkenkratzer einer verlassenen Großstadt immer weiter nach oben
- **Sprung mit Schwung:** A springt, gehalten höher; mit Anlauf (X, RB oder RT halten) noch höher.
  Plattformen sind von unten durchspringbar, Runter + A lässt durchfallen. Die Kamera fährt nur nach oben
- **3 Herzen:** Gegner, Dornen, Trümmer und Giftnebel kosten ein Herz; ein Absturz unter den Bildrand kostet
  ein Herz, danach geht es auf einer sicheren Plattform im Bild weiter
- **Erschwernisse:** steigender Giftnebel (wird mit der Höhe schneller), Mutanten (draufspringen; mehrere ohne
  Landung zählen mehr), Dornenranken, herabstoßende Krähen; Bröckelbalkone, sinkende Rostgerüste, Kranhaken,
  Lastenkörbe und einziehende Rankenbrücken; ab 120 m Trümmerregen mit Warnung, ab 200 m Sturmböen, ab 500 m
  Stromausfall mit Lichtkreis und Blitzen
- **Gegenstände:** Kronkorken, Versorgungskisten (von unten anstoßen) mit Konservendose (Herz), Sprungstiefeln,
  Raketenrucksack, Gasmaske und Mülltonnendeckel (Schild); Matratzen schleudern hoch
- **Sechs Figuren**, freigeschaltet über die erreichte Höhe: Kim, Rocco (150 m, 4 Herzen), Mila (300 m, schnell,
  2 Herzen), Bruno (500 m, Hund mit Doppelsprung), Ada (750 m, Botanikerin), R-7 (1000 m, gleitet, Magnet)
- Sechs Zonen von der Straßenschlucht bis über die Wolken mit eigenem Himmel; Höhenschilder alle 50 m,
  500 Punkte je 100 m; Rekorde je Figur und Statistik werden gespeichert
- Titelbild mit Vorführung (ein Bot klettert im Hintergrund), Figurenwahl, Steuerung, Pause, Ergebnis;
  33 eigene Klänge und eine treibende Chiptune-Musik (alle übrigen Klänge bitgleich)
- Pixelschrift um „<“ und „>“ ergänzt
- `test_jumpocalypse`: 124 Prüfungen inkl. Kletter-Bot in vier Welten; `test_hub` prüft Jumpocalypse unter Steinclicker

## v0.19.0 – 01.12.2026

- **Neues Spiel „Steinclicker“** (zehnter Eintrag im Hauptmenü): Klickspiel im Stil klassischer Idle-Spiele.
  Ein großer, glänzend gezeichneter Facetten-Stein – mit A (Auswahl auf dem Stein) oder durch Antippen am
  Touchscreen darauf klopfen; Splitter fliegen, die Zahl steigt auf, gekaufte Meißel klopfen im Kreis mit
- **16 Gebäude** vom Meißel über Steinmetz, Kiesgrube, Steinbruch, Brecherwerk, Sprengmeister, Tunnelbohrer,
  Vulkan und Tiefenbohrung bis zu Meteorfänger, Asteroidenmine, Planetenschmiede, Zeitbrunnen, Neutronenpresse,
  Kristallresonator und Urknall-Labor; jedes weitere kostet 15 % mehr, Kaufmenge 1 / 10 / 100 (X)
- **153 Upgrades:** acht Stufen je Gebäude (Bronze bis Sternenstaub, je × 2), Meißel-Reihe (Meißel und Klopfer
  × 2, „Tausend Meißel“: +0,1 je anderes Gebäude), Hämmer (Klopfer +1 % der Steine/s), 14 Steinsorten
  (Sandstein bis Diamant, +5 bis +20 %), drei Goldstein-Upgrades
- **Goldsteine** erscheinen alle 2–5 Minuten für 13 Sekunden: Glücksfund, Goldader (Steine/s × 7 für 77 s)
  oder Hammerrausch (Klopfer × 777 für 13 s); fangen mit Y oder antippen
- **118 Erfolge** (je +1 % Steine/s), **Statistik** und **Urgestein:** ein neues Zeitalter setzt Steine,
  Gebäude und Upgrades zurück und bringt Urgestein (Stufe = Kubikwurzel aller Steine / 1 Bio., je Stufe +1 %);
  mit Urgestein gibt es 9 dauerhafte Erbe-Verbesserungen (u. a. mehr Offline-Ertrag, billigere Gebäude)
- **Drei Spielstände** (versionsübergreifend, Autospeichern alle 30 s) und **Offline-Ertrag:** 25 % der
  Steine/s für die Zeit, in der das Spiel geschlossen war oder das Deck geschlafen hat (höchstens 7 Tage;
  mit Erbe bis 75 %)
- **Steuerung fürs Deck:** Stein, Upgrades und Gebäude mit Steuerkreuz/Stick oder LB/RB, A klopft bzw.
  kauft (gehalten: mehrfach), B zurück zum Stein, Select Übersicht, Start Pause; Touchscreen und Maus
  (Gebäude antippen kauft, Upgrades zweimal antippen, Listen ziehen)
- Nachrichtenband mit Meldungen aus der Steinwelt, Einblendungen für Erfolge und Goldsteine, Titelbild mit
  glänzendem Schriftzug; 16 eigene Klänge und eine entspannte Lithophon-Lounge als Musik (alle übrigen Klänge bitgleich)
- `test_steinclicker`: 167 Prüfungen inkl. Bot, der zwei Stunden spielt; `test_hub` prüft Steinclicker unter Mondwerk
- **Mondwerk: Rückfragen bei den Spielständen funktionieren mit A.** „Slot überschreiben?“ und „Slot löschen?“
  ließen sich mit A nicht bestätigen – die Slot-Liste darunter wertete denselben Tastendruck aus und öffnete die
  Rückfrage sofort wieder („Ja“ sprang zurück auf „Nein“). Die Liste ruht jetzt während der Rückfrage;
  `test_mondwerk` prüft das mit echten Tastendrücken (116 Prüfungen)

## v0.18.1 – 01.12.2026

- **Mondwerk: Gebäude auf dem Steam Deck wieder sichtbar.** Gebäude und Teile auf Bändern wurden über ein
  2D-MultiMesh mit eigenem Shader gezeichnet – auf dem Deck blieb das unsichtbar (im Software-OpenGL der
  Tests nicht). Jetzt nur noch normales Canvas-Zeichnen in Abschnitten von 12 × 12 Feldern: ruhende Gebäude
  nur bei Änderungen, Bänder und arbeitende Maschinen mit 8 Bildern/s, Nachtleuchten als additive Ebene,
  Abdunkeln über die Tönung statt per Shader
- **Ausrichtung beim Platzieren deutlicher:** großer pulsierender Pfeil an der Vorschau, Ausgabefelder gelb
  markiert (Band: Pfeil in Laufrichtung bis ins nächste Feld), im Baumodus Ausgabepfeile an allen Maschinen,
  Bohrern und Sortierern im Bild, größerer Pfeil mit Umriss in den Gebäudegrafiken, Bauleiste nennt die
  Richtung („Ausgabe nach unten“, „läuft nach rechts“)
- `test_mondwerk`: 111 Prüfungen (Darstellung ohne MultiMesh und eigene Shader, Richtung in der Bauleiste)

## v0.18.0 – 01.12.2026

- **Neues Spiel „Mondwerk“** (neunter Eintrag im Hauptmenü): Automatisierung am Mond-Südpol in 2D-Pixelgrafik.
  Ein Landemodul setzt am Rand des Shackleton-Kraters auf; mit einer Baudrohne entsteht eine ISRU-Anlage,
  die aus Mondgestein und Eis Treibstoff für die Rückkehrrakete macht
- **Rohstoffe und Rezepte:** Regolith, Ilmenit (dunkle Vorkommen) und Wassereis (nur im ewigen Kraterschatten);
  Magnetabscheider (gediegenes Eisen aus Regolith), Sinterofen, Glasofen, Eisschmelze, Elektrolyseur
  (2 Wasser → 2 Wasserstoff + 1 Sauerstoff), Reduktionsreaktor (Ilmenit + Wasserstoff → Eisen + Wasser, Wasserstoff
  im Kreislauf), Werkstatt (Bauteile), Verflüssiger (Sauerstoff + 2 Wasserstoff → Treibstoff), Startrampe
- **Logistik:** Förderbänder (2 Felder/s, Kurven, seitliches Einfädeln), Kreuzung, Verteiler, Sortierer; Maschinen geben
  nach vorne ab (auch direkt in die nächste Maschine), mehrere Erzeugnisse kommen abwechselnd heraus
- **Strom:** Strommasten (Versorgung 7 × 7, Leitung bis 9 Felder, Kabel als Spannbaum), Solarmodul und großes Solarfeld,
  Akkus; die Sonne kreist am Horizont – 6 Minuten je Umlauf, davon 1 Minute Mondnacht. Bei Mangel arbeiten alle
  Maschinen eines Netzes anteilig langsamer
- **Karte** 96 × 96 Felder je Spielstand neu: sonniger Kraterrand mit Landeplatz, Ilmenit in Startnähe, steiler Kraterhang
  (nur Bänder und Masten), dunkler Kraterboden mit Eis, Felsbrocken, kleine Krater
- **8 Missionen der Bodenkontrolle** schalten die Gebäude nach und nach frei (mit Nachschub-Lieferungen); nach dem
  Heimflug Endlosbetrieb, jede Rakete braucht 40 Treibstoff mehr
- **Steuerung für das Deck:** Drohne mit dem linken Stick, Steuerkreuz Feld für Feld, A bauen (gehalten: Bänder in
  Flugrichtung ziehen), X abreißen, Y drehen, LB/RB Bauleiste, LT Pipette, rechter Stick Zoom, Select Missionen
- **Anzeige:** Lager, Feld unter dem Cursor, Sonnenuhr mit Mondnacht, Strom und Akkus des Netzes, Missionsfortschritt,
  Bauleiste mit Kosten und Rezept, Info-Fenster je Gebäude (Sortierer-Filter wählen), Missionsübersicht mit Tipps
- **Drei Spielstände** (nach Datum und Uhrzeit benannt, löschbar, versionsübergreifend), Autospeichern jede Minute;
  Titelbild zeigt die eigene Basis im Hintergrund
- Grafik komplett im Code: Mondboden mit ausgefransten Übergängen, schattierter Kraterhang, Gebäude-Atlas mit
  Leuchtschicht (nachts leuchten Lampen und Glut), animierte Bänder, Bohrer und Elektrolyseure; alles in zwei
  MultiMesh-Zeichenaufrufen
- 13 eigene Klänge (u. a. Funk-Piepser wie im Apollo-Sprechfunk bei erfüllter Mission, Raketenstart) und eine weite,
  ruhige Weltraum-Musik; alle übrigen Klänge bitgleich
- `test_mondwerk`: 107 Prüfungen – darunter ein Bot, der vom Start bis zum ersten Raketenstart spielt (echte Kosten und
  Strom, ca. 25 min Spielzeit) und die Rechenzeit misst; läuft in der Release-Automatik mit

## v0.17.0 – 30.11.2026

- **CS:NO – Zielen mit jeder Waffe (LT halten):** Vergrößerung je Waffenklasse – Pistolen und
  Maschinenpistolen 1,25-fach, Schrotflinten 1,0 (kein Zoom), Sturm- und Maschinengewehre 2,0-fach,
  Scharfschützengewehre 4,0-fach mit Zielfernrohr. Beim Zielen weniger Streuung und Rückstoß, dafür
  langsameres Gehen (je stärker der Zoom, desto deutlicher); der Zoom blendet weich ein, die Waffe rückt
  mittig vor das Auge, Umsehen wird im Verhältnis langsamer
- **Kaufmenü mit 8 Reitern:** Pistolen · MPs · Schrot · Gewehre · MGs · Scharfschützen · Ausrüstung · Granaten;
  jede Seite hat in jeder Waffenklasse mindestens 3 Waffen, sortiert nach Preis; zu jeder Waffe Klasse und Zoom
- **18 neue Waffen** (eigene Low-Poly-Modelle, Werte an klassische Taktik-Shooter angelehnt):
  Pistolen Hornisse 9 (T), Otter 57 (CT) · Maschinenpistolen Igel 10 (T), Frettchen 9 (CT), Biber 45 ·
  Schrotflinten Eber (T, abgesägt), Grizzly (CT, Steckmagazin), Bulle (Selbstlader) ·
  Sturmgewehre Schakal und Gepard (T), Puma und Uhu (CT) · Maschinengewehre Nashorn (150 Schuss), Elch, Büffel ·
  Scharfschützengewehre Sperber (leicht), Kondor (T) und Bussard (CT) als Selbstlader – diese bleiben nach dem Schuss im Zielfernrohr
- Bots kaufen die neuen Waffen (je nach Geld, manchmal MG oder Scharfschützengewehr) und zielen mit Gewehren und MGs auf Entfernung
- `test_csno`: 168 Prüfungen (u. a. je Seite mindestens 3 Waffen pro Klasse, vollständige Werte und Modelle, Zoom je Klasse, Zielen mit allen Klassen)

## v0.16.0 – 30.11.2026

- **Hauptmenü:** Die Spieleliste bleibt groß – Zeilen wieder 66 px, Schrift 34 px, egal wie viele Spiele
  dazukommen (seit v0.13.0 wurden die Zeilen mit jedem Spiel enger, zuletzt 46 px)
- Höchstens 7 Einträge sind gleichzeitig zu sehen; die Liste blättert mit der Auswahl, sodass darüber
  und darunter je zwei Einträge sichtbar bleiben
- Oben und unten blendet die Liste weich aus, wo weitere Einträge folgen (am Anfang nur unten, am Ende nur oben)
- `test_hub`: feste Zeilenhöhe und Schrift, Auswahl beim Durchblättern immer ganz sichtbar, Ausblendung nur
  an Kanten mit weiteren Einträgen – auch mit 33 Test-Spielen

## v0.15.0 – 30.11.2026

- **Neues Spiel „CS:NO“** (achter Eintrag im Hauptmenü): taktischer Low-Poly-Teamshooter –
  3 gegen 3, du und zwei Bots gegen drei Bots, Bombe legen und entschärfen
- **Match im kompakten 2-gegen-2-Turnierformat (hier 3 gegen 3):** 16 Runden, Seitenwechsel nach 8, Sieg mit 9 Runden (8 : 8 = Unentschieden).
  Kaufphase 6 s, Runde 1:30, Bombe 40 s, Legen 3,2 s, Entschärfen 10 s (mit Entschärfer 5 s)
- **Kaufmenü mit Geld** wie in klassischen Taktik-Shootern: Start mit 800 $, Rundensieg 3250/3500 $, Niederlagenbonus 1400–3400 $,
  Abschussprämie je Waffe (Messer 1500 $, Maschinenpistole 600 $, Schrot 900 $, Scharfschütze 100 $),
  300 $ fürs Legen und Entschärfen, höchstens 16 000 $
- **Waffen** (eigene Namen, Werte an klassische Taktik-Shooter angelehnt): Pistolen Marder 18 (T), Falke 12 (CT), Kobra .50;
  Wiesel MP, Schrotflinte Keiler; Sturmgewehre Wolf (T) und Luchs (CT); Scharfschützengewehr Adler mit
  Zielfernrohr; Messer. Rückstoß mit Sprühmuster, Streuung beim Laufen und Springen, Trefferzonen
  (Kopf ×4), Weste und Helm
- **Granaten:** HE (Splitter), Blendgranate (blendet, wer hinschaut), Rauch (Low-Poly-Rauchwolke,
  versperrt die Sicht – auch den Bots)
- **Bots** mit vier Schwierigkeitsstufen (Leicht, Normal, Schwer, Experte): kaufen nach ihrer Wirtschaft,
  T warten auf Ausgangspositionen, werfen Granaten und greifen über Gasse, Tunnel oder Mitte an, CT halten
  Posten und drehen auf Meldungen, erobern zurück und entschärfen
- **Zielhilfe für den Stick** einstellbar (Aus, Schwach, Mittel, Stark): bremst über Gegnern und zieht
  leicht mit – nicht bei Maus oder Gyro. Dazu Empfindlichkeit 1–10
- **Karte „Oase“:** kompaktes Wüstendorf mit einem Bombenplatz, Gasse mit Tor, abgeknicktem Tunnel,
  Hof mit Treppe, Mitte, Säulengang am Platz
- Anzeige im Retro-Stil (Bernstein-Pixelzahlen wie in Shootern der frühen 2000er): Radar, Abschussliste, Spielstand,
  Punktetabelle, Zuschauen nach dem Tod; eigene Klänge (Schüsse je Waffe, Helm-„Dink“, Bombe) und
  treibende Menümusik

## v0.14.0 – 30.11.2026

- **Neues Spiel „Poly-evolve“** (Eintrag unter Steinfall): Panzer-Arena nach dem Vorbild bekannter Browser-Arenaspiele,
  offline mit 35 Bots wie auf einem vollen Server (gemischte Stärke) – Formen abschießen, aufsteigen, Werte verteilen
- **Kompletter Panzerbaum bis Level 45:** 48 Panzer wie im Vorbild – Kugeln, Drohnen, Fallen, Autotürme,
  Minions (Factory), Necromancer-Quadrate, Raketen, Skimmer, Smasher, Unsichtbarkeit (Stalker, Manager, Landmine)
- **Sieben Modi:** FFA, 2 Teams, 4 Teams (Basen mit Schutzdrohnen), Domination (4 Dominatoren),
  Mothership, Maze (Labyrinth) und Sandbox (jeden Panzer wählen, Level frei erhöhen)
- Formen (Quadrat, Dreieck, Fünfeck), Nest mit Alpha-Fünfecken und Crashern, fünf Bosse, Arena-Schließer beim Rundensieg
- Optik nah am Original: heller Rastergrund, flache Formen mit dunklem Rand; Anzeige mit Punkten, Level,
  Werten, Upgrade-Karten, Rangliste und Minikarte; alles in einem Zeichenaufruf (MultiMesh mit Abstandsfeld-Shader)
- Eigene Klänge und Menümusik (im Spiel ohne Musik wie im Vorbild)

## v0.13.0 – 30.11.2026

- **Neues Spiel „Steinfall“** (Eintrag unter Alge Alge Alge): fallende Steine mit der Mechanik der
  modernen Standardregeln für Fallblock-Spiele (wie in aktuellen Handheld- und Konsolenversionen) – Halten, Geisterstein, Hard und Soft Drop,
  Drehen mit Wandsprüngen (SRS), 7er-Beutel, 5 Vorschausteine, Ablegezeit mit 15 Zügen
- **Punkte nach Guideline:** Einzel bis Vierer, T-Spins (auch Mini), Back-to-Back, Kombos, Feld leer – alles × Level
- **Vier Modi:** Marathon (15 Level, 150 Reihen, Startlevel wählbar), Endlos, Sprint (40 Reihen auf Zeit),
  Ultra (2 Minuten); Rekord bzw. Bestzeit je Modus
- **Optik im 2000er/2010er-Stil:** Steine als geschliffene Edelsteine, Schriftzug aus fallenden Steinen,
  wogende Wellen wie in Handheld-Menüs der 2000er mit neuer Farbe je Level, Abräum-Funken, Spur beim Hard Drop,
  graue Steine beim Spielende
- Eigene Klänge (Glas und Glocken) und Korobeiniki als eigenes Chiptune-Arrangement
- Hauptmenü: Einträge werden bei vielen Spielen etwas enger, damit die Liste über der Tastenzeile endet

## v0.12.0 – 30.11.2026

- **Neues Spiel „Alge Alge Alge“** (fünfter Eintrag im Hauptmenü): Spielautomaten-Simulation in einer
  Low-Poly-Spielhalle der 2000er – Teppich mit Neonmustern, Neonschriften, Nachbarautomaten,
  Greifautomat, Preistheke mit Plüschtieren. Glücksbringer wie in modernen Roguelike-Automatenspielen
- **Automat mit 5 × 3 Walzen:** echte Trommeln mit Pixel-Symbolen (Kirsche, Zitrone, Traube, Melone,
  Glocke, BAR, Sieben und die seltene Alge), Hebel, Lauflichter, LED-Anzeigen. Muster: Dreier, Vierer,
  Fünfer, Säule, Schräge, Zickzack, Auge, Jackpot; goldene Symbole verdoppeln, Ticket-Symbole geben Tickets
- **Endlos und entspannt:** Runden mit 7 Spins (10 × Einsatz), Einsatz 1-2-5 bis 1 Billion;
  wer pleite ist, bekommt eine Freirunde. Rekorde (Kontostand, größter Gewinn, Jackpots …)
- **31 Glücksbringer plus Batterie:** an der Preistheke mit Tickets kaufen (Angebot wechselt jede Runde
  oder gegen Münzen), im Setzkasten ausrüsten, in die Ablage legen, tauschen und verkaufen; aktive
  Glücksbringer mit Ladungen aktivieren (Würfelbecher, Taschenrechner, Klapphandy, Radiergummi,
  Glückskeks), die Batterie lädt sie sofort wieder auf. Bis zu 8 Plätze (weitere für Münzen freischalten)
- **Glück:** Ab 3 Glück erzwingt der Automat Muster – bis zum Jackpot bei 15; Funkenflug gibt ab und zu
  Glück dazu
- Gewinntabelle mit den aktuellen Werten, versionsübergreifender Spielstand mit Autospeichern
- Eigene Klänge (Hebel, Walzen, Münzen, Glocken, Jackpot-Fanfare, Ticketdrucker, Kasse) und eine
  Spielhallen-Lounge-Musik

## v0.11.0 – 29.11.2026

- **Neues Spiel „Würfelwelt“** (vierter Eintrag im Hauptmenü): Würfel-Sandbox wie eine frühe Version des
  großen Vorbilds – mit eigenen Texturen, nur der Oberwelt und ganz ohne feindselige Monster
- **Endlose Welt:** Kontinente und Meere, Hügel und Berge mit Schneegipfeln, Wiese, Wald, Birkenwald,
  Tannenwald, Schneeland, Wüste, Strand; Höhlen mit Kohle, Eisen, Gold und Kristall; Bäume, Blumen,
  wilde Karotten. Chunks werden um den Spieler nachgeladen (Erzeugen, Licht und Darstellung in
  Worker-Threads)
- **Abbauen und Setzen** mit Werkzeugen (Holz, Stein, Eisen, Kristall: Spitzhacke, Axt, Schaufel, Hacke),
  Abnutzung, Rissen und Bruchstücken; Ertrag fällt heraus und wird eingesammelt
- **Rezeptliste** wie in Konsolenfassungen klassischer Würfel-Sandboxspiele (X), an der Werkbank alle Rezepte; **Ofen** zum Schmelzen
  und Braten, **Truhen**, Inventar mit Cursor fürs Gamepad
- **Farmen:** Hacke macht Acker, Weizen und Karotten wachsen (schneller auf feuchtem Acker), Setzlinge
  werden zu Bäumen, Heuballen und Brot
- **Freundliche Tiere:** Schaf (scheren, Wolle wächst nach), Kuh (melken), Huhn (legt Eier), Schwein.
  Mit dem passenden Futter in der Hand folgen sie (Anlocken), zwei gefütterte Tiere bekommen ein Junges;
  besiegt geben sie Fleisch
- **Überleben** mit Leben und langsam sinkendem Hunger, Fallschaden und Ertrinken – oder **Kreativ** mit
  Fliegen und allen Blöcken. Umschaltbar jederzeit im Pause-Menü
- Tag und Nacht (20 Minuten, Nacht mit Mondlicht), Fackeln, fließendes Wasser, fallender Sand und Kies,
  blockige Wolken
- Drei Welten (Slots), versionsübergreifende Spielstände; alle besuchten Chunks werden gespeichert
- Eigene Klänge (Abbauen je Material, Essen, Eimer, Truhe, Tierlaute) und ruhige Musik

## v0.10.0 – 28.11.2026

- **Neues Spiel „Tractioneer“** (dritter Eintrag im Hauptmenü): Low-Poly-Offroad-Simulation mit LKW,
  angelehnt an bekannte Offroad-Simulationen. Vorerst gibt es nur das Fahren, Aufgaben kommen später
- **Zwei LKW zur Wahl:** Bison 6×6 (schwer, drei Achsen, Pritsche) und Dachs 4×4 (kompakt, wendig).
  Fahrzeugwahl vor der Fahrt, dabei kreist die Kamera um den LKW
- **Fahrphysik:** Einzelradaufhängung an jedem Rad (Feder, Dämpfer, Anschlag, Stabilisator), Reifen mit
  Haft- und Gleitreibung je Untergrund, Dieselmotor mit Leerlaufregler, automatische Kupplung,
  Automatik mit Untersetzung (Low), zuschaltbarer Allrad und Differentialsperre. Offene Differentiale
  lassen ein entlastetes Rad durchdrehen, die Sperre zwingt beide Räder einer Achse auf dieselbe Drehzahl
- **Verformbarer Schlamm:** Räder sinken je nach Gewicht ein, graben sich beim Durchdrehen bis auf den
  festen Boden, neben der Spur entsteht ein Wall. Die Spuren bleiben, solange man im Spiel ist; im tiefen
  Schlamm sitzt der Unterboden auf
- **Karte** (288 × 288 m): drei Hügel (Rundhügel, Steilhang bis 32°, Felskuppe), Feldweg-Rundkurs mit zwei
  Schlammpfützen, Tal mit Matschteich und Schlammpiste, Bach mit Furt, Buckelpiste, Bäume und Felsen
- Steuerung wie in gängigen Offroad-Simulationen: RT Gas, LT Bremse (im Stand halten: rückwärts), X Allrad, Y Sperre,
  LB Untersetzung, RB Handbremse, rechter Stick Kamera, R3 nah/fern, Start Pause
- Anzeige mit Drehzahlmesser, Gang, Tempo und Kontrollleuchten; Pause mit „LKW aufrichten“,
  „Zurück zum Start“, „Fahrzeug wechseln“ und einer Übersicht der Steuerung
- Eigene Klänge: Diesel (zwei Schleifen je nach Drehzahl), Anlasser, Schalter, Druckluft, Schlamm, Wasser,
  Naturkulisse; ruhige Folk-Musik in der Fahrzeugwahl und in der Pause
- Technik: 3D-Physik mit Jolt (betrifft nur 3D, die 2D-Spiele bleiben unverändert)

## v0.9.0 – 27.11.2026

- **Bodenlos – „Nächstes Level“:** Im Endmenü steht nach dem Ziel jetzt „Nächstes Level“
  an erster Stelle und ist vorausgewählt (mit Name des nächsten Levels). Nach dem letzten
  Level entfällt der Eintrag
- **Bodenlos – neues Level 4 „Wald“** (Zielzeit 1:10): eckige Bäume, deren Stamm man mit
  „hoch“ hinaufklettert (A springt ab, „runter“ klettert hinunter). Auf der Baumkrone läuft
  man wie auf einer Plattform; von unten springt oder klettert man durch sie hindurch.
  Zwei Kronenwege über Abgründe, eine Klippe nur über einen Baum erreichbar, Stämme aus dem
  Abgrund zum Festhalten
- Klettern ist punktneutral: Die Kombo bleibt offen, Klettern gibt keine Punkte; Greifen
  lädt Doppelsprung und Dash wieder auf. Ankommen auf der Krone zählt als Landung
- Kronen gelten als sichere Rückkehrpunkte nach einem Sturz
- Tastatur: Springen nur noch mit der Leertaste (Pfeil hoch/W = klettern)
- Beim Wiedererscheinen werden Zwischenzustände der Figur zurückgesetzt (z. B. gekürzter Sprung)
- Neuer Klang „Stamm greifen“

## v0.8.0 – 27.11.2026

- **Galactic Crystal – Drohnen einzeln:** Jedes X schickt genau eine freie Drohne zum markierten
  Vorkommen. So lassen sich mehrere Quellen gleichzeitig abbauen oder mehrere Drohnen auf eine
  Quelle setzen. Hinweis unten: „Drohne losschicken (2 frei, 1 baut hier ab)“; B ruft weiter alle zurück
- **Neuer Spielstand:** 50 Kristalle (statt 500) und Startschiff mit einfacher Drone Bay hinter dem Kern
- **Garage:** Im Lager steht neben jedem Teil ein kleines Bild des Teils

## v0.7.1 – 27.11.2026

- **Galactic Crystal – Fix Zittern:** Das Schiff sprang beim Fliegen um 1 Pixel gegen die Welt hin
  und her, die Welt scrollte ungleichmäßig (z. B. 2-2-1 Pixel je Bild) und beim Drehen wackelten die
  Schiffsteile gegeneinander. Ursache war das Pixel-Snapping aus den Projekteinstellungen (für
  Pixelgrafik wie Bodenlos gedacht), das Schiff, Teile und Kamera einzeln auf ganze Pixel rundet.
  Galactic Crystal schaltet es jetzt ab und beim Verlassen wieder ein; Bodenlos bleibt unverändert

## v0.7.0 – 27.11.2026

- **Galactic Crystal – Währung Kristalle:** statt Credits; ein eingesammelter Kristall bringt am
  Brunnen 1 Kristall, alle Preise sind ein Zehntel (Block 2, Boost-Triebwerk groß 65).
  Neue Spiele starten mit 500 Kristallen
- **Galactic Crystal – drei Speicherslots:** Startbildschirm mit Weiterspielen (neuester Stand),
  Neues Spiel, Laden; im Pause-Menü Speichern und Laden. Slots sind nach Datum und Uhrzeit
  benannt und lassen sich mit X löschen; Überschreiben und Löschen fragen nach.
  Automatisch gespeichert wird weiterhin, und zwar in den aktuellen Slot
- **Versionsübergreifende Spielstände:** Jede Datei trägt ihre Formatversion, ältere Formate werden
  beim Laden umgewandelt; Unbekanntes aus neueren Versionen bleibt beim Speichern erhalten
- Der bisherige Spielstand (`galactic_crystal.json`) wird beim ersten Start in Slot 1 übernommen
  (Credits ÷ 10, gleicher Wert); die alte Datei bleibt als `.uebernommen` liegen

## v0.6.0 – 27.11.2026

- **Galactic Crystal – Garage:** Vorschau vor dem Einbauen – neben den Werten steht, was das Teil
  am Cursor ändert (z. B. „+25“ beim Laderaum); Hinweis, wenn es nicht passt, keine Verbindung
  zum Kern hat, als Triebwerk nicht nach hinten zeigt oder ein Wert schon am Höchstwert ist
- **Galactic Crystal – Flug:** Kleiner Pfeil am Bildschirmrand zeigt außerhalb der Spawnzone
  die Richtung zurück (rückt an der Anzeige oben links vorbei)
- Brunnen-Hinweis jetzt „4 Kristalle verkaufen (+40 Credits)“; Pfeil- und Dreieckszeichen ersetzt,
  die in der eingebauten Schrift fehlen (wären nur über Systemschriften sichtbar gewesen)

## v0.5.0 – 27.11.2026

- **Neues Spiel „Galactic Crystal“** (zweiter Eintrag im Hauptmenü):
  modulares Raumschiff von oben, Kristalle farmen, verkaufen, Teile kaufen, umbauen
- Steuerung „Drehen + Nachgleiten“, Boost mit A (begrenzt, Tanks verlängern),
  frei drehbares Cockpit – Triebwerke wirken nur nach hinten
- Feste Karte (9600 × 9600) mit drei Ringen: außen mehr Ertrag, zähere Vorkommen;
  abgebaute Bäume und Felsen wachsen nach 45–90 s woanders im selben Ring nach
- Drohnen bauen Felsen und Bäume ab; fliegt das Schiff zu weit weg, kehren sie
  zurück (Fortschritt bleibt). Elemente sind vorbereitet (derzeit neutral)
- Spawnzone mit Brunnen (Verkauf), Shop (13 Teile), Garage (Umbau auf 13 × 13 Raster
  mit Lager) und Baustelle als Platzhalter; Gebäude haben Kollision
- Eigene Klänge und Musik, Spielstand in `galactic_crystal.json`
  (atomar gespeichert, unlesbarer Stand bleibt als `.kaputt`-Kopie erhalten)
- Neuer Test `tests/test_galactic.gd` (99 Prüfungen), läuft in der Release-Automatik mit

## v0.4.1 – 27.11.2026

- **Fix:** Die Optionen-Seiten „Info“ und „Ton“ lagen sichtbar über dem Hauptmenü
  (wurden am falschen Element eingehängt)
- Test prüft je Bildschirm, dass nur dessen Inhalte sichtbar sind
- Release-Automatik bricht ab, wenn Godot im Testlauf Fehler meldet

## v0.4.0 – 27.11.2026

- Ruhige Hintergrundmusik im Hauptmenü
- Optionen mit Reitern „Info“ und „Ton“ (Wechsel mit L1/R1)
- Lautstärke Musik und Effekte je 0–10, gespeichert in `einstellungen.cfg`
- Neuer Test `tests/test_hub.gd`

## v0.3.0 – 27.11.2026

- **Fix Bodenlos:** Schaute die Figur nach links, wurde sie eine Kachel zu weit rechts
  gezeichnet – an einer Wand rechts rutschte sie dadurch optisch in der Mauer
  (gleicher Fehler bei der Münzdrehung)
- Klänge in Bodenlos (Sprünge, Dash, Feder, Münze, Kombo, Ziel, Rekord, Tür)
- Hintergrundmusik in Bodenlos
- Menüklänge: weich im Hauptmenü, 8-Bit in Bodenlos
- Alle Klänge selbst erzeugt (`tools/make_audio.py`), Autoload „Sound“

## v0.2.0 – 27.11.2026

- Neues Spiel **Bodenlos**: 2D-Jump-&-Run ohne Gegner, Kombo-Punkte für Luftaktionen
  (Doppelsprung, Wandsprung, Dash, Feder, Münze), Zeitbonus, 3 Level, Rekorde,
  Ziel-Feier und Gang ins Haus
- Pixelgrafik und Pixelschrift im Code erzeugt
- Physik-Interpolation und Pixel-Snapping aktiviert
- Releases ab jetzt automatisch per GitHub Actions (`.github/workflows/release.yml`)

## v0.1.0 – 26.11.2026

- Hauptmenü, Optionen (Info, „Jetzt nach Updates suchen“), „Über Stonehub“
- Zusammenspiel mit dem Starter (Version, Bereit-Signal, Exit-Code 10)
