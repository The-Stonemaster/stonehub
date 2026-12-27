#!/bin/bash
# Stonehub – Installationsdatei für den Starter (v@STARTER_VERSION@)
#
# Auf dem Steam Deck im Desktop-Modus ausführen:
#   Konsole öffnen und eingeben:  bash ~/Downloads/stonehub-installer-@STARTER_VERSION@.sh
#
# Installiert nach ~/Stonehub. Vorhandene Spielversionen, state.json, Logs und
# Spielstände bleiben erhalten – die Datei kann also auch erneut ausgeführt werden.
set -uo pipefail

PAYLOAD_SHA256="@PAYLOAD_SHA256@"
FILES="starter-ui.x86_64 stonehub-starter STARTER_VERSION LICENSE-GODOT.txt"

pause() {
	if [ -t 0 ]; then
		read -r -p "  Enter zum Schließen … " _ || true
	fi
}

fail() {
	echo
	echo "  FEHLER: $1"
	echo
	pause
	exit 1
}

echo
echo "  STONEHUB – Starter v@STARTER_VERSION@"

if [ -n "${SUDO_USER:-}" ] || [ -n "${PKEXEC_UID:-}" ]; then
	fail "Bitte ohne sudo ausführen, sonst landet Stonehub im falschen Benutzerordner."
fi
if [ -z "${HOME:-}" ] || [ "${HOME#/}" = "$HOME" ]; then
	fail "HOME ist nicht gesetzt."
fi
for tool in awk tail tar gzip sha256sum mktemp readlink; do
	command -v "$tool" > /dev/null 2>&1 || fail "Benötigtes Programm fehlt: $tool"
done

TARGET="$HOME/Stonehub"
SELF="$(readlink -f "$0")"
[ -f "$SELF" ] || fail "Bitte als Datei ausführen: bash stonehub-installer-@STARTER_VERSION@.sh"
echo "  Installation nach: $TARGET"
echo

PAYLOAD_LINE=$(awk '/^__STONEHUB_PAYLOAD__$/ { print NR + 1; exit 0 }' "$SELF")
[ -n "$PAYLOAD_LINE" ] || fail "Die Datei ist beschädigt (Inhalt fehlt). Bitte erneut übertragen."
ACTUAL_SHA256=$(tail -n +"$PAYLOAD_LINE" "$SELF" | sha256sum | cut -d ' ' -f 1)
[ "$ACTUAL_SHA256" = "$PAYLOAD_SHA256" ] || fail "Die Datei ist beschädigt (Prüfsumme falsch). Bitte erneut übertragen."

mkdir -p "$TARGET/versions" "$TARGET/tmp" "$TARGET/logs" || fail "Ordner $TARGET kann nicht angelegt werden."
STAGE="$(mktemp -d "$TARGET/tmp/install.XXXXXX")" || fail "Temporärer Ordner kann nicht angelegt werden."
trap 'rm -rf "$STAGE"' EXIT

tail -n +"$PAYLOAD_LINE" "$SELF" | tar -xzf - -C "$STAGE" || fail "Entpacken fehlgeschlagen (Speicher voll?)."
for f in $FILES; do
	[ -f "$STAGE/$f" ] || fail "Datei fehlt im Paket: $f"
done
for f in $FILES; do
	mv -f "$STAGE/$f" "$TARGET/$f" || fail "Datei kann nicht nach $TARGET kopiert werden: $f"
done
chmod +x "$TARGET/starter-ui.x86_64" "$TARGET/stonehub-starter" || fail "Ausführrechte können nicht gesetzt werden."

# Startmenü-Eintrag zum Eingeben und Erneuern des Update-Schlüssels
APPS="$HOME/.local/share/applications"
if mkdir -p "$APPS" 2> /dev/null; then
	cat > "$APPS/stonehub-schluessel.desktop" <<- EOF
		[Desktop Entry]
		Type=Application
		Name=Stonehub Update-Schlüssel
		Comment=Schlüssel für Updates eingeben oder erneuern
		Exec="$TARGET/starter-ui.x86_64" -- --mode=key
		Icon=dialog-password
		Categories=Game;
	EOF
fi

echo "  Fertig."
echo
echo "  Jetzt einmalig in Steam eintragen (Desktop-Modus):"
echo "    1. Steam öffnen -> Spiele -> „Ein Nicht-Steam-Spiel zu meiner Bibliothek hinzufügen“"
echo "    2. „Durchsuchen“ -> (ggf. Dateityp „Alle Dateien“) -> diese Datei wählen:"
echo "       $TARGET/stonehub-starter"
echo "    3. Hinzufügen. Danach im Gamemodus unter Bibliothek -> „Nicht-Steam“ starten."
echo
echo "  Beim ersten Start wird Stonehub aus dem Internet geladen (WLAN nötig)."
echo
echo "  Solange das GitHub-Repository privat ist, brauchen Updates einen Schlüssel."
echo "  Eingeben oder erneuern: Startmenü -> „Stonehub Update-Schlüssel“"
echo
if [ -t 0 ] && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
	read -r -p "  Schlüssel jetzt eingeben? [j/N] " answer || answer=""
	case "$answer" in
		[jJ]*) "$TARGET/starter-ui.x86_64" -- --mode=key > /dev/null 2>&1; exit 0 ;;
	esac
fi
pause
exit 0
__STONEHUB_PAYLOAD__
