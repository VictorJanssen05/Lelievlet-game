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
for f in "$spel"/unreal/zeilkern/bron/*.cpp "$spel"/unreal/zeilkern/lessen/*.cpp "$spel"/unreal/zeilkern/wedstrijd/*.cpp "$spel"/unreal/zeilkern/spel/*.cpp; do
	echo "$f"
done | xargs -P 4 -I{} sh -c '${CXX:-g++} -std=c++20 -O2 -ffp-contract=off -Wall -Wextra -Wno-unused-parameter -Wno-unused-variable -Wno-unused-but-set-variable -c "$1" -o "$2/$(basename "$1" .cpp).o"' "$spel" {} "$map/spel"
mv "$map/spel/test_lessen.o" "$map/spel/test_parkoers.o" "$map/"
${CXX:-g++} "$map/test_parkoers.o" $(ls "$map"/spel/*.o | grep -v '/test_') -o "$map/test_parkoers" &
${CXX:-g++} "$map"/spel/*.o -o "$map/test_spel" &
${CXX:-g++} "$map/test_lessen.o" $(ls "$map"/spel/*.o | grep -v '/test_') -o "$map/test_lessen"
wait
# elke les en elk examen varen, vier tegelijk; "fout" als er een niet te halen is
printf '%s\n' voortgang 1 2 3 4 | xargs -P 4 -I{} sh -c '"$1/test_lessen" "$2" {} > "$1/lessen_{}.txt" || { grep FAIL "$1/lessen_{}.txt"; exit 1; }' sh "$map" "$spel"
echo "Alle lessen en examens zijn te halen."
# de parkoersen met de golven van de Godot-test: de tijden moeten op de tiende seconde gelijk zijn
for f in "$spel"/data/courses/t*.json; do basename "$f" .json; done | xargs -P 4 -I{} sh -c '"$1/test_parkoers" "$2" {} godot > "$1/baan_{}.txt" || true' sh "$map" "$spel"
for r in "T1-01: 3:22,6" "T1-02: 4:43,8" "T1-03: 6:48,6" "T1-04: 4:33,7" "T2-03: 0:38,9"; do grep -qh "PASS. $r" "$map"/baan_t*.txt || { echo "FOUT: parkoers $r klopt niet meer met Godot"; exit 1; }; done
echo "De parkoersen geven dezelfde tijden als in Godot."
"$map/test_spel" "$spel" "$map"
sh "$spel/unreal/controle.sh"
