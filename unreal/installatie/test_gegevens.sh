#!/bin/sh
# Zitten alle bestanden die het spel zelf leest straks in de losse versie? Zet ze klaar zoals Unreal dat doet en laat het spel ze lezen.
#   sh unreal/installatie/test_gegevens.sh
set -e
hier=$(cd "$(dirname "$0")" && pwd)
spel=$(cd "$hier/../.." && pwd)
map=${INSTALLATIE_MAP:-/tmp/installatie}/gegevens
rm -rf "$map"
mkdir -p "$map/o"
python3 "$hier/zet_gegevens_klaar.py" "$map/Data"
cd "$spel/unreal/zeilkern"
for f in bron/*.cpp route/*.cpp boten/*.cpp wal/*.cpp lessen/*.cpp wedstrijd/*.cpp net/*.cpp eigen/*.cpp helling/*.cpp spel/*.cpp "$hier/test_gegevens.cpp"; do
	case $(basename "$f") in test_gegevens.cpp) ;; test_*) continue ;; esac
	[ -f "$f" ] && echo "$f"
done | xargs -P 4 -I{} sh -c '${CXX:-g++} -std=c++20 -O1 -w -Inet/enet/include -c "$1" -o "$0/$(basename "$1" .cpp).o"' "$map/o" {}
${CXX:-g++} "$map"/o/*.o -o "$map/test_gegevens"
"$map/test_gegevens" "$map/Data"
