#!/bin/sh
# Test het installeren en bijwerken zonder Windows, met een nagemaakt spel.  sh unreal/installatie/test.sh
set -e
hier=$(cd "$(dirname "$0")/starter" && pwd)
w=$(mktemp -d)
trap 'rm -rf "$w"' EXIT
bouw="${CXX:-g++} -std=c++20 -O2 -Wall -Wextra"
$bouw "$hier"/pakken.cpp "$hier"/lijst.cpp "$hier"/som.cpp -o "$w/pakken" &
$bouw "$hier"/test_bijwerken.cpp "$hier"/bijwerken.cpp "$hier"/lijst.cpp "$hier"/som.cpp -o "$w/test" -pthread &
wait
mkdir -p "$w/spel1/Engine/Extras" "$w/spel1/LelievletUnreal/Saved" "$w/spel1/leeg"
head -c 40000000 /dev/urandom > "$w/spel1/groot.bin"
echo start > "$w/spel1/start.exe"; echo weg > "$w/spel1/oud.txt"; : > "$w/spel1/leeg/leeg.txt"
echo nee > "$w/spel1/Engine/Extras/vc.exe"; echo nee > "$w/spel1/LelievletUnreal/Saved/log.txt"
cp -r "$w/spel1" "$w/spel2"
rm "$w/spel2/oud.txt"; echo nieuw > "$w/spel2/start.exe"
{ head -c 15000000 "$w/spel1/groot.bin"; echo "hier komt iets tussen"; tail -c +15000001 "$w/spel1/groot.bin"; } > "$w/spel2/groot.bin"
"$w/pakken" "$w/spel1" "$w/uit1" 1.1 start.exe 7000000
"$w/pakken" "$w/spel2" "$w/uit2" 1.2 start.exe 9000000      # in delen, zoals bij een spel van meer dan 2 GB
[ -f "$w/uit2/gegevens-1.2.bin.2" ] || { echo "FOUT: niet in delen geknipt"; exit 1; }
if grep -q "Extras\|Saved" "$w"/uit1/lijst-*; then echo "FOUT: er gaat iets mee dat niet mee mag"; exit 1; fi
"$w/test" "$w"
