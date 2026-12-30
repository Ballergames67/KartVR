#!/bin/sh
# Baut das Spiel für den Browser nach build/web. Braucht Godot 4.7.2 mit Exportvorlagen und Node ab 20.
#   web/bauen.sh           fertige Fassung
#   web/bauen.sh debug     mit Fehlermeldungen in der Konsole des Browsers
# GODOT zeigt auf das Programm, falls es nicht "godot" heißt.
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
ziel=build/web
art=--export-release
[ "$1" = debug ] && art=--export-debug

node web/pakete.mjs preset
rm -rf "$ziel"
mkdir -p "$ziel"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . "$art" Web "$ziel/index.html"
test -s "$ziel/index.pck" # Godot meldet Fehler beim Export nicht immer.
cp web/kartlader.js web/kartnetz.js web/kartstimme.js web/kartklang.worklet.js web/fremd/* "$ziel/"
node web/pakete.mjs kopieren "$ziel"
node web/pakete.mjs packen "$ziel"
echo "Fertig. Starten: npm start --prefix web"
