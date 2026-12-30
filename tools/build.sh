#!/bin/bash
# Baut Stonehub (Spielpaket) und den Starter (Installationsdatei).
#
#   tools/build.sh game      -> build/release/stonehub-<VERSION>.zip (+ .sha256)
#   tools/build.sh starter   -> build/release/stonehub-installer-<STARTER_VERSION>.sh
#   tools/build.sh all
#
# Voraussetzungen: Godot 4.7.2 (Variable GODOT oder `godot` im PATH) und die
# offiziellen Linux-Export-Vorlagen 4.7.2 in ~/.local/share/godot/export_templates/4.7.2.stable/
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
BUILD="$ROOT/build"
OUT="$BUILD/release"
VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
STARTER_VERSION="$(tr -d '[:space:]' < "$ROOT/starter/VERSION")"

check_version() {
	[[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Ungültige Version: $1" >&2; exit 1; }
}

require_file() { # <datei> [log]
	if [ ! -s "$1" ]; then
		echo "Fehler: $1 wurde nicht erzeugt" >&2
		[ -n "${2:-}" ] && tail -n 30 "$2" >&2
		exit 1
	fi
}

set_project_version() { # <project.godot> <version>
	sed -i "s/^config\/version=.*/config\/version=\"$2\"/" "$1"
}

build_game() {
	check_version "$VERSION"
	echo "== Stonehub v$VERSION"
	set_project_version "$ROOT/game/project.godot" "$VERSION"
	rm -rf "$BUILD/game" && mkdir -p "$BUILD/game" "$OUT"
	"$GODOT" --headless --path "$ROOT/game" --import > "$BUILD/game-import.log" 2>&1 || true
	"$GODOT" --headless --path "$ROOT/game" --export-release "Linux" "$BUILD/game/stonehub.x86_64" > "$BUILD/game-export.log" 2>&1 || true
	require_file "$BUILD/game/stonehub.x86_64" "$BUILD/game-export.log"
	require_file "$BUILD/game/libgoldgestein.linux.x86_64.so" "$BUILD/game-export.log"
	printf '%s\n' "$VERSION" > "$BUILD/game/VERSION"
	"$GODOT" --headless --script "$ROOT/tools/write_license.gd" -- "$BUILD/game/LICENSE-GODOT.txt" > /dev/null 2>&1 || true
	require_file "$BUILD/game/LICENSE-GODOT.txt"
	local zip="$OUT/stonehub-$VERSION.zip"
	rm -f "$zip" "$zip.sha256"
	(cd "$BUILD/game" && zip -q -X -9 "$zip" stonehub.x86_64 libgoldgestein.linux.x86_64.so VERSION LICENSE-GODOT.txt)
	(cd "$OUT" && sha256sum "stonehub-$VERSION.zip" > "stonehub-$VERSION.zip.sha256")
	echo "-> $zip"
	echo "-> $zip.sha256"
}

build_starter() {
	check_version "$STARTER_VERSION"
	echo "== Starter v$STARTER_VERSION"
	set_project_version "$ROOT/starter/project.godot" "$STARTER_VERSION"
	rm -rf "$BUILD/starter" && mkdir -p "$BUILD/starter/payload" "$OUT"
	"$GODOT" --headless --path "$ROOT/starter" --import > "$BUILD/starter-import.log" 2>&1 || true
	"$GODOT" --headless --path "$ROOT/starter" --export-release "Linux" "$BUILD/starter/payload/starter-ui.x86_64" > "$BUILD/starter-export.log" 2>&1 || true
	require_file "$BUILD/starter/payload/starter-ui.x86_64" "$BUILD/starter-export.log"
	cp "$ROOT/starter/stonehub-starter" "$BUILD/starter/payload/"
	printf '%s\n' "$STARTER_VERSION" > "$BUILD/starter/payload/STARTER_VERSION"
	"$GODOT" --headless --script "$ROOT/tools/write_license.gd" -- "$BUILD/starter/payload/LICENSE-GODOT.txt" > /dev/null 2>&1 || true
	require_file "$BUILD/starter/payload/LICENSE-GODOT.txt"
	chmod 755 "$BUILD/starter/payload/starter-ui.x86_64" "$BUILD/starter/payload/stonehub-starter"
	local payload="$BUILD/starter/payload.tar.gz"
	tar -C "$BUILD/starter/payload" --owner=0 --group=0 -czf "$payload" .
	local sha
	sha=$(sha256sum "$payload" | cut -d ' ' -f 1)
	local installer="$OUT/stonehub-installer-$STARTER_VERSION.sh"
	sed -e "s/@STARTER_VERSION@/$STARTER_VERSION/g" -e "s/@PAYLOAD_SHA256@/$sha/" "$ROOT/installer/install-header.sh" > "$installer"
	cat "$payload" >> "$installer"
	chmod +x "$installer"
	echo "-> $installer"
}

case "${1:-all}" in
	game) build_game ;;
	starter) build_starter ;;
	all) build_game; build_starter ;;
	*) echo "Aufruf: $0 [game|starter|all]" >&2; exit 1 ;;
esac
