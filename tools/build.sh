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

set_project_version() { # <project.godot> <version>
	sed -i "s/^config\/version=.*/config\/version=\"$2\"/" "$1"
}

build_game() {
	check_version "$VERSION"
	echo "== Stonehub v$VERSION"
	set_project_version "$ROOT/game/project.godot" "$VERSION"
	rm -rf "$BUILD/game" && mkdir -p "$BUILD/game" "$OUT"
	"$GODOT" --headless --path "$ROOT/game" --import > /dev/null 2>&1
	"$GODOT" --headless --path "$ROOT/game" --export-release "Linux" "$BUILD/game/stonehub.x86_64"
	printf '%s\n' "$VERSION" > "$BUILD/game/VERSION"
	"$GODOT" --headless --script "$ROOT/tools/write_license.gd" -- "$BUILD/game/LICENSE-GODOT.txt" > /dev/null 2>&1
	local zip="$OUT/stonehub-$VERSION.zip"
	rm -f "$zip" "$zip.sha256"
	(cd "$BUILD/game" && zip -q -9 "$zip" stonehub.x86_64 VERSION LICENSE-GODOT.txt)
	(cd "$OUT" && sha256sum "stonehub-$VERSION.zip" > "stonehub-$VERSION.zip.sha256")
	echo "-> $zip"
}

build_starter() {
	check_version "$STARTER_VERSION"
	echo "== Starter v$STARTER_VERSION"
	set_project_version "$ROOT/starter/project.godot" "$STARTER_VERSION"
	rm -rf "$BUILD/starter" && mkdir -p "$BUILD/starter/payload" "$OUT"
	"$GODOT" --headless --path "$ROOT/starter" --import > /dev/null 2>&1
	"$GODOT" --headless --path "$ROOT/starter" --export-release "Linux" "$BUILD/starter/payload/starter-ui.x86_64"
	cp "$ROOT/starter/stonehub-starter" "$BUILD/starter/payload/"
	printf '%s\n' "$STARTER_VERSION" > "$BUILD/starter/payload/STARTER_VERSION"
	"$GODOT" --headless --script "$ROOT/tools/write_license.gd" -- "$BUILD/starter/payload/LICENSE-GODOT.txt" > /dev/null 2>&1
	chmod +x "$BUILD/starter/payload/starter-ui.x86_64" "$BUILD/starter/payload/stonehub-starter"
	local installer="$OUT/stonehub-installer-$STARTER_VERSION.sh"
	sed "s/@STARTER_VERSION@/$STARTER_VERSION/" "$ROOT/installer/install-header.sh" > "$installer"
	tar -C "$BUILD/starter/payload" -czf - . >> "$installer"
	chmod +x "$installer"
	echo "-> $installer"
}

case "${1:-all}" in
	game) build_game ;;
	starter) build_starter ;;
	all) build_game; build_starter ;;
	*) echo "Aufruf: $0 [game|starter|all]" >&2; exit 1 ;;
esac
