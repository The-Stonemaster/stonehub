# Stonehub

Eine Sammlung kleiner Spiele für das Steam Deck (OLED), gebaut mit Godot 4.7.2.
Vorerst für den Eigengebrauch.

Die Spezifikationen liegen im Claude-Projekt „Vibedeck“:
`spezifikation/starter.md` (Starter / Auto-Update), `spezifikation/stonehub-technik.md` und
`spezifikation/bodenlos.md` (Spiel Bodenlos).

## Spiele

| Spiel | Ordner | Kurz |
|---|---|---|
| Bodenlos | `game/games/bodenlos/` | 2D-Jump-&-Run ohne Gegner – Punkte für Aktionen in der Luft |

## Aufbau

| Ordner | Inhalt |
|---|---|
| `game/` | Godot-Projekt Stonehub (Hauptmenü, Optionen, Spiele) |
| `game/games/<spiel>/` | Ein Ordner pro Spiel |
| `game/scripts/` | Hauptmenü und Gemeinsames (Stil, Eingaben, Pixelschrift) |
| `starter/` | Godot-Projekt Starter-Oberfläche + Shell-Skript `stonehub-starter` |
| `installer/` | Kopf der selbstentpackenden Installationsdatei |
| `tools/build.sh` | Baut Spielpaket (`game`), Installationsdatei (`starter`) oder beides |
| `tests/test_starter.py` | Abnahme- und Randfalltests des Starters (ohne Bildschirm, lokale Test-Server) |
| `tests/test_bodenlos.gd` | Tests für Bodenlos (Bot spielt alle Level, Punkteregeln, Ablauf) |
| `VERSION` | Version von Stonehub (Release-Tag `v<VERSION>`) |
| `starter/VERSION` | Version des Starters |

## Bauen und testen

```bash
GODOT=/pfad/zu/godot-4.7.2 tools/build.sh all
python3 tests/test_starter.py
$GODOT --headless --path game --script ../tests/test_bodenlos.gd
```

Voraussetzung: offizielle Linux-Export-Vorlagen 4.7.2 in
`~/.local/share/godot/export_templates/4.7.2.stable/`.

## Release erstellen (vorerst von Hand)

1. `VERSION` erhöhen (SemVer `0.MINOR.PATCH`), `tools/build.sh game`, Code nach `main` pushen
2. GitHub → **Releases** → **Draft a new release** → „Choose a tag“: `v<VERSION>` eintippen →
   „Create new tag on publish“ (Ziel: `main`)
3. `build/release/stonehub-<VERSION>.zip` und `stonehub-<VERSION>.zip.sha256` anhängen
4. Nicht als Pre-Release markieren → **Publish release**

Der Starter auf dem Deck holt sich das neueste Release beim nächsten Start automatisch.
Ein veröffentlichtes Release nie nachträglich ändern – immer eine neue Versionsnummer verwenden.

## Installation auf dem Deck

1. `stonehub-installer-<STARTER_VERSION>.sh` aufs Deck kopieren (z. B. per LocalSend)
2. Desktop-Modus → Konsole: `bash ~/Downloads/stonehub-installer-<STARTER_VERSION>.sh`
3. In Steam: „Ein Nicht-Steam-Spiel hinzufügen“ → `~/Stonehub/stonehub-starter`

## Deinstallation

`~/Stonehub` löschen (Starter, Versionen, Logs), Spielstände liegen in `~/.local/share/stonehub`.
Den Eintrag in Steam entfernen.
