# Stonehub

Eine Sammlung kleiner Spiele für das Steam Deck (OLED), gebaut mit Godot 4.7.2.
Vorerst für den Eigengebrauch.

Die Spezifikationen liegen im Claude-Projekt „Vibedeck“:
`spezifikation/starter.md` (Starter / Auto-Update) und `spezifikation/stonehub-technik.md`.

## Aufbau

| Ordner | Inhalt |
|---|---|
| `game/` | Godot-Projekt Stonehub (Hauptmenü, Optionen, Spiele) |
| `starter/` | Godot-Projekt Starter-Oberfläche + Shell-Skript `stonehub-starter` |
| `installer/` | Kopf der selbstentpackenden Installationsdatei |
| `tools/build.sh` | Baut Spielpaket (`game`), Installationsdatei (`starter`) oder beides |
| `tests/test_starter.py` | Abnahmetests des Starters (ohne Bildschirm, lokaler Test-Server) |
| `VERSION` | Version von Stonehub (Release-Tag `v<VERSION>`) |
| `starter/VERSION` | Version des Starters |

## Release

1. `VERSION` erhöhen (SemVer `0.MINOR.PATCH`)
2. `GODOT=/pfad/zu/godot tools/build.sh game`
3. GitHub-Release `v<VERSION>` mit `build/release/stonehub-<VERSION>.zip` und `.zip.sha256`

Der Starter auf dem Deck holt sich das neueste Release beim nächsten Start automatisch.

## Installation auf dem Deck

Installationsdatei `stonehub-installer-<STARTER_VERSION>.sh` aufs Deck kopieren,
im Desktop-Modus `bash ~/Downloads/stonehub-installer-<…>.sh` ausführen und
`~/Stonehub/stonehub-starter` in Steam als Nicht-Steam-Spiel hinzufügen.
