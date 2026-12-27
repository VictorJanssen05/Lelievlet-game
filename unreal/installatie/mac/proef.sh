#!/bin/sh
# Proef van het inpakken op een Mac, met een nagemaakte app.  sh unreal/installatie/mac/proef.sh <lege map>
set -e
hier=$(cd "$(dirname "$0")" && pwd)
app="$1/Mac/LelievletUnreal.app/Contents"
mkdir -p "$app/MacOS" "$app/UE/bin"
echo 'int main() { return 0; }' > "$1/nep.c"
cc "$1/nep.c" -o "$app/MacOS/LelievletUnreal"
cc -dynamiclib "$1/nep.c" -o "$app/UE/bin/libnep.dylib"
/usr/libexec/PlistBuddy -c "Add :CFBundleExecutable string LelievletUnreal" -c "Add :CFBundleIdentifier string nl.maasgroep18.lelievlet" -c "Add :CFBundlePackageType string APPL" "$app/Info.plist"
sh "$hier/installatie_maken.sh" "$1" 1.1 alleen-inpakken
plek=$(hdiutil attach -nobrowse -readonly "$1/Lelievlet-1.1.dmg" | grep -o '/Volumes/.*')
codesign --verify --deep --strict "$plek/Lelievlet.app"
"$plek/Lelievlet.app/Contents/MacOS/LelievletUnreal"
[ "$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$plek/Lelievlet.app/Contents/Info.plist")" = 1.1 ]
[ -d "$plek/Programma's" ]
hdiutil detach "$plek"
echo "De dmg voor de Mac klopt."
