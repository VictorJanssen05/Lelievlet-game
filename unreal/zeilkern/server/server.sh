#!/bin/sh
# Bouwt de losse server van samen zeilen (server_main.cpp) met alles wat erbij hoort in één map.
#   sh unreal/zeilkern/server/server.sh <map> [windows]      windows: een .exe, met mingw (apt install g++-mingw-w64-x86-64-posix)
# <map>/test_beheer komt er ook in met: sh unreal/zeilkern/server/server.sh <map> test
set -e
kern=$(cd "$(dirname "$0")/.." && pwd)
doel=${1:?Geef de map waar de server moet komen}
mkdir -p "$doel/naamfilter" "$doel/pagina"
if [ "$2" = windows ]; then
	bouw="x86_64-w64-mingw32-g++-posix -static" naam=lelievlet-server.exe met="-lws2_32 -lwinmm -liphlpapi"
else
	bouw=${CXX:-g++} naam=lelievlet-server met=-pthread
fi
tijdelijk=$(mktemp -d)
trap 'rm -rf "$tijdelijk"' EXIT
for f in "$kern"/net/*.cpp "$kern"/eigen/eigen_staat.cpp "$kern"/eigen/ontvangst.cpp "$kern"/eigen/zeiler.cpp "$kern"/server/*.cpp; do
	case $f in */test_beheer.cpp) if [ "$2" = test ]; then echo "$f"; fi ;; */test_*) ;; *) echo "$f" ;; esac
done | xargs -P 4 -I{} sh -c '$0 -std=c++20 -O2 $(case "$2" in (*/enet_alles.cpp) echo -w ;; (*) echo -Wall -Wextra ;; esac) -I"$1/net/enet/include" -isystem "$1/server/derden" -c "$2" -o "$3/$(basename "$2" .cpp).o"' "$bouw" "$kern" {} "$tijdelijk"
if [ "$2" = test ]; then
	mv "$tijdelijk/server_main.o" "$tijdelijk/server_main.los"
	$bouw "$tijdelijk"/*.o -o "$doel/test_beheer" $met
	mv "$tijdelijk/server_main.los" "$tijdelijk/server_main.o"
	rm "$tijdelijk/test_beheer.o"
fi
$bouw "$tijdelijk"/*.o -o "$doel/$naam" $met
cp "$kern"/../../data/naamfilter/*.txt "$doel/naamfilter/"
cp "$kern"/server/pagina/* "$doel/pagina/"
echo "Klaar: $doel/$naam"
