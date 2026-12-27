#!/bin/sh
# Maakt op een Mac de installatie: Lelievlet.dmg, met het spel om naar Programma's te slepen.
#   sh unreal/installatie/mac/installatie_maken.sh <doelmap> <nummer> [alleen-inpakken]
# Nodig: Unreal Engine 5.9, Xcode, en LelievletUnreal/Content van Victors pc (zie ../LEESMIJ.md).
# Met een Apple-ontwikkelaarsaccount ook ondertekenen en laten keuren, dan opent hij zonder waarschuwing:
#   TEKEN="Developer ID Application: Naam (TEAMCODE)" KEUR=<naam uit "xcrun notarytool store-credentials">
set -e
[ -n "$2" ] || { echo "Gebruik: installatie_maken.sh <doelmap> <nummer> [alleen-inpakken]"; exit 1; }
hier=$(cd "$(dirname "$0")" && pwd)
project=$(cd "$hier/../../LelievletUnreal" && pwd)
mkdir -p "$1"
doel=$(cd "$1" && pwd)
unreal=${UE_MAP:-/Users/Shared/Epic Games/UE_5.9}
if [ "$3" != alleen-inpakken ]; then
	[ "$(uname)" = Darwin ] || { echo "Dit kan alleen op een Mac."; exit 1; }
	xcodebuild -version || { echo "Installeer eerst Xcode en open het een keer."; exit 1; }
	[ -x "$unreal/Engine/Build/BatchFiles/RunUAT.sh" ] || { echo "Unreal niet gevonden in $unreal; zet UE_MAP goed."; exit 1; }
	[ -f "$project/Content/Plas/Kralingse_Plas.umap" ] || { echo "De levels ontbreken: kopieer LelievletUnreal/Content van de pc."; exit 1; }
	"$unreal/Engine/Build/BatchFiles/RunUAT.sh" BuildCookRun -project="$project/LelievletUnreal.uproject" -noP4 -platform=Mac -clientconfig=Shipping -build -cook -stage -pak -compressed -archive -archivedirectory="$doel" -nodebuginfo
fi
app=$(find "$doel/Mac" -maxdepth 2 -name '*.app' | head -1)
[ -n "$app" ] || { echo "Geen .app gevonden in $doel/Mac"; exit 1; }
klaar="$doel/dmg"
[ ! -d "$klaar/Lelievlet.app" ] || rm -r "$klaar/Lelievlet.app"
mkdir -p "$klaar"
ditto "$app" "$klaar/Lelievlet.app"
app="$klaar/Lelievlet.app"
info="$app/Contents/Info.plist"
zet() { /usr/libexec/PlistBuddy -c "Set :$1 $2" "$info" 2>/dev/null || /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$info"; }
zet CFBundleDisplayName Lelievlet
zet CFBundleShortVersionString "$2"
zet NSLocalNetworkUsageDescription "Nodig om samen te zeilen met anderen op dezelfde wifi."

# van binnen naar buiten tekenen: eerst elk los onderdeel, de app als laatste. "-" is zonder account.
teken=${TEKEN:--}
if [ "$teken" = - ]; then extra=""; else extra="--timestamp --options runtime"; fi
# shellcheck disable=SC2086
find "$app/Contents" -type f \( -name '*.dylib' -o -perm +111 \) | while IFS= read -r f; do
	if file "$f" | grep -q Mach-O; then codesign --force $extra --sign "$teken" "$f"; fi
done
# shellcheck disable=SC2086
codesign --force $extra --entitlements "$hier/spel.entitlements" --sign "$teken" "$app"
codesign --verify --deep --strict "$app"

[ -e "$klaar/Programma's" ] || ln -s /Applications "$klaar/Programma's"
dmg="$doel/Lelievlet-$2.dmg"
hdiutil create -volname Lelievlet -srcfolder "$klaar" -ov -format UDZO "$dmg"
if [ "$teken" != - ]; then
	codesign --force --timestamp --sign "$teken" "$dmg"
	if [ -n "$KEUR" ]; then
		xcrun notarytool submit "$dmg" --keychain-profile "$KEUR" --wait
		xcrun stapler staple "$dmg"
	fi
fi
echo "Klaar: $dmg"
