#!/bin/sh
# Legt de bootbesturing in C++ (VletSpel) naast het Godot-spel, zonder Unreal.
#   sh unreal/zeilkern/spel/test.sh [pad naar Godot 4.8]
# Zonder Godot-pad wordt de vorige meting opnieuw gebruikt (in /tmp/zeilkern, of waar ZEILKERN_MAP naar wijst).
set -e
spel=$(cd "$(dirname "$0")/../../.." && pwd)
map=${ZEILKERN_MAP:-/tmp/zeilkern}
mkdir -p "$map/spel"
if [ -n "$1" ]; then
	"$1" --headless --path "$spel" --script res://unreal/gereedschap/meetspel.gd -- "uit=$map"
fi
for f in "$spel"/unreal/zeilkern/bron/*.cpp "$spel"/unreal/zeilkern/spel/*.cpp; do
	echo "$f"
done | xargs -P 4 -I{} sh -c '${CXX:-g++} -std=c++20 -O2 -ffp-contract=off -Wall -Wextra -Wno-unused-parameter -Wno-unused-variable -Wno-unused-but-set-variable -c "$1" -o "$2/$(basename "$1" .cpp).o"' "$spel" {} "$map/spel"
${CXX:-g++} "$map"/spel/*.o -o "$map/test_spel"
"$map/test_spel" "$spel" "$map"
sh "$spel/unreal/controle.sh"
