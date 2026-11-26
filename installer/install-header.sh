#!/bin/bash
# Stonehub – Installationsdatei für den Starter (v@STARTER_VERSION@)
#
# Auf dem Steam Deck im Desktop-Modus ausführen:
#   Konsole öffnen und eingeben:  bash ~/Downloads/stonehub-installer-@STARTER_VERSION@.sh
#
# Installiert nach ~/Stonehub. Vorhandene Spielversionen, state.json, Logs und
# Spielstände bleiben erhalten – die Datei kann also auch erneut ausgeführt werden.
set -euo pipefail

TARGET="$HOME/Stonehub"
echo
echo "  STONEHUB – Starter v@STARTER_VERSION@"
echo "  Installation nach: $TARGET"
echo

mkdir -p "$TARGET/versions" "$TARGET/tmp" "$TARGET/logs"
STAGE="$(mktemp -d "$TARGET/.install.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT

PAYLOAD_LINE=$(awk '/^__STONEHUB_PAYLOAD__$/ { print NR + 1; exit 0 }' "$0")
tail -n +"$PAYLOAD_LINE" "$0" | tar -xzf - -C "$STAGE"

for f in starter-ui.x86_64 stonehub-starter STARTER_VERSION LICENSE-GODOT.txt; do
	mv -f "$STAGE/$f" "$TARGET/$f"
done
chmod +x "$TARGET/starter-ui.x86_64" "$TARGET/stonehub-starter"

echo "  Fertig."
echo
echo "  Jetzt einmalig in Steam eintragen (Desktop-Modus):"
echo "    1. Steam öffnen -> Spiele -> „Ein Nicht-Steam-Spiel zu meiner Bibliothek hinzufügen“"
echo "    2. „Durchsuchen“ -> Dateityp „Alle Dateien“ -> diese Datei wählen:"
echo "       $TARGET/stonehub-starter"
echo "    3. Hinzufügen. Danach im Gamemodus unter Bibliothek -> „Nicht-Steam“ starten."
echo
echo "  Beim ersten Start wird Stonehub aus dem Internet geladen (WLAN nötig)."
echo
if [ -t 0 ]; then
	read -r -p "  Enter zum Schließen … " _ || true
fi
exit 0
__STONEHUB_PAYLOAD__
