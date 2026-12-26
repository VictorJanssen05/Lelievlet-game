#!/bin/sh
# Bouwt de zeilkern zonder Unreal en vergelijkt hem met de berekening van het Godot-spel.
#   sh unreal/zeilkern/test.sh [pad naar Godot 4.8]
# Zonder Godot-pad worden de vorige meetvaarten opnieuw gebruikt (in /tmp/zeilkern, of waar ZEILKERN_MAP naar wijst).
set -e
spel=$(cd "$(dirname "$0")/../.." && pwd)
map=${ZEILKERN_MAP:-/tmp/zeilkern}
mkdir -p "$map"
if [ -n "$1" ]; then
	"$1" --headless --path "$spel" --script res://unreal/gereedschap/meetvaarten.gd -- "uit=$map"
fi
for f in "$spel"/unreal/zeilkern/bron/*.cpp "$spel"/unreal/zeilkern/test/vergelijk.cpp; do
	echo "$f"
done | xargs -P 4 -I{} sh -c '${CXX:-g++} -std=c++17 -O2 -ffp-contract=off -Wall -Wextra -Wno-unused-parameter -Wno-unused-variable -Wno-unused-but-set-variable -I"$0" -c "$1" -o "$2/$(basename "$1" .cpp).o"' "$spel/unreal/zeilkern/bron" {} "$map"
${CXX:-g++} "$map"/*.o -o "$map/vergelijk"
"$map/vergelijk" "$spel" "$map"
