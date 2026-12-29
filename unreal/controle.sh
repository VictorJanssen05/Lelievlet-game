#!/bin/sh
# Kijkt of elk zelfgeschreven bestand in INDEX.md of BESTANDEN.md staat en niet te lang is.  sh unreal/controle.sh
cd "$(dirname "$0")" || exit 1
grens=300
fout=0
for f in $(find gereedschap zeilkern installatie LelievletUnreal/Source LelievletUnreal/Content/Python -type f -not -path '*/net/enet/*' -not -path '*/server/derden/*' \( -name '*.cpp' -o -name '*.h' -o -name '*.py' -o -name '*.gd' -o -name '*.sh' -o -name '*.cs' \) | sort); do
	naam=$(basename "$f")
	case $naam in __init__.py | Kern_*.cpp) continue ;; esac
	if head -1 "$f" | grep -q '^// Gemaakt uit'; then continue; fi      # vertaald uit Godot
	regels=$(wc -l < "$f")
	if [ "$regels" -gt "$grens" ]; then echo "TE LANG: $f ($regels regels, hooguit $grens)"; fout=1; fi
	if ! grep -Eq "[\`/]$naam\`" INDEX.md BESTANDEN.md; then echo "NIET IN DE INDEX: $f"; fout=1; fi
done
for f in $(ls zeilkern/helling/*.cpp 2>/dev/null) zeilkern/bron/*.cpp zeilkern/route/*.cpp zeilkern/boten/*.cpp zeilkern/wal/*.cpp zeilkern/lessen/*.cpp zeilkern/wedstrijd/*.cpp zeilkern/net/*.cpp zeilkern/eigen/*.cpp zeilkern/spel/*.cpp; do
	naam=$(basename "$f")
	case $naam in test_*) continue ;; esac
	if ! grep -rqs "/$naam\"" LelievletUnreal/Source/LelievletUnreal/Zeilkern; then echo "NIET IN UNREAL: $f (maak Zeilkern/Kern_${naam})"; fout=1; fi
done
# Unreal bouwt zonder RTTI: een dynamic_cast laat het spel daar vallen, terwijl de losse tests goed gaan
if grep -rnE "dynamic_cast|typeid\(" zeilkern LelievletUnreal/Source --include=*.cpp --include=*.h | grep -v "/net/enet/\|/server/derden/\|/test_"; then echo "MAG NIET IN UNREAL: gebruik een virtuele functie"; fout=1; fi
# namen in de index die niet meer bestaan
for n in $(grep -hEo '`[A-Za-z0-9_/.]+\.(cpp|h|py|gd|sh|cs)`' INDEX.md BESTANDEN.md | tr -d '`' | sort -u); do
	if [ -z "$(find . ../scripts -name "$(basename "$n")" -print -quit)" ]; then echo "BESTAAT NIET MEER: $n"; fout=1; fi
done
if command -v python3 > /dev/null; then python3 gereedschap/index_controle.py || fout=1; fi      # de functies uit de tabel
if command -v python3 > /dev/null; then python3 gereedschap/anders_controle.py || fout=1; fi      # de onderdelen die opnieuw gebouwd worden
if command -v python3 > /dev/null; then python3 gereedschap/glb_controle.py || fout=1; fi      # modellen die Unreal leeg zou inlezen
if command -v python3 > /dev/null; then python3 gereedschap/namen_controle.py || fout=1; fi      # namen waar Unreal niet mee bouwt
[ $fout = 0 ] && echo "Index klopt en alle bestanden zijn kort genoeg."
exit $fout
