#!/bin/sh
# Bouwt de losse server van samen zeilen (server_main.cpp) met alles wat erbij hoort in één map.
#   sh unreal/zeilkern/net/server.sh <map> [windows]      windows: een .exe, met mingw (apt install g++-mingw-w64-x86-64-posix)
set -e
hier=$(cd "$(dirname "$0")" && pwd)
doel=${1:?Geef de map waar de server moet komen}
mkdir -p "$doel/naamfilter"
if [ "$2" = windows ]; then
	bouw="x86_64-w64-mingw32-g++-posix -static" naam=lelievlet-server.exe met="-lws2_32 -lwinmm -liphlpapi"
else
	bouw=${CXX:-g++} naam=lelievlet-server met=-pthread
fi
tijdelijk=$(mktemp -d)
trap 'rm -rf "$tijdelijk"' EXIT
for f in "$hier"/*.cpp; do
	case $f in */test_*) ;; *) echo "$f" ;; esac
done | xargs -P 4 -I{} sh -c '$0 -std=c++20 -O2 -w -I"$1/enet/include" -c "$2" -o "$3/$(basename "$2" .cpp).o"' "$bouw" "$hier" {} "$tijdelijk"
$bouw "$tijdelijk"/*.o -o "$doel/$naam" $met
cp "$hier"/../../../data/naamfilter/*.txt "$doel/naamfilter/"
echo "Klaar: $doel/$naam"
