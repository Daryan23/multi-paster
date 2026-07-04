#!/bin/bash
set -e

# Baut die App und richtet sie als Autostart-Programm (Login Item) ein.
DIR="$(cd "$(dirname "$0")" && pwd)"
APP="$DIR/build/MultiPaster.app"

# Bauen, falls noch nicht vorhanden
if [ ! -d "$APP" ]; then
    "$DIR/build.sh"
fi

# In den Programme-Ordner kopieren (stabiler Pfad für Berechtigungen)
DEST="/Applications/MultiPaster.app"
echo "📦 Kopiere nach $DEST ..."
rm -rf "$DEST"
cp -R "$APP" "$DEST"

# Als Login Item registrieren
osascript <<APPLESCRIPT
tell application "System Events"
    if not (exists login item "MultiPaster") then
        make login item at end with properties {path:"$DEST", hidden:true}
    end if
end tell
APPLESCRIPT

# Direkt starten
open "$DEST"

echo ""
echo "✅ MultiPaster ist installiert und startet ab jetzt automatisch beim Anmelden."
echo "   Öffnen der Multi-Zwischenablage:  ⌘⇧V"
echo ""
echo "⚠️  Beim ersten Mal musst du in den Systemeinstellungen zwei Berechtigungen erteilen:"
echo "   Datenschutz & Sicherheit → Bedienungshilfen  → MultiPaster aktivieren (für automatisches Einfügen)"
