#!/bin/sh
# Legt de bootbesturing in C++ (VletSpel) naast het Godot-spel, zonder Unreal.
#   sh unreal/zeilkern/spel/test.sh [pad naar Godot 4.8]
# Zonder Godot-pad wordt de vorige meting opnieuw gebruikt (in /tmp/zeilkern, of waar ZEILKERN_MAP naar wijst).
set -e
spel=$(cd "$(dirname "$0")/../../.." && pwd)
map=${ZEILKERN_MAP:-/tmp/zeilkern}
mkdir -p "$map/spel"
rm -f "$map"/spel/*.o      # ook van bestanden die niet meer bestaan
if [ -n "$1" ]; then
	"$1" --headless --path "$spel" --script res://unreal/gereedschap/meetspel.gd -- "uit=$map" soort=schouw
	for m in meetspel meetboten meet_namen meet_helling meet_schade; do "$1" --headless --path "$spel" --script "res://unreal/gereedschap/$m.gd" -- "uit=$map"; done
	"$1" --headless --path "$spel" --script res://unreal/gereedschap/naamplaat.gd -- "proef=$map"
fi
for f in "$spel"/unreal/zeilkern/bron/*.cpp "$spel"/unreal/zeilkern/route/*.cpp "$spel"/unreal/zeilkern/boten/*.cpp "$spel"/unreal/zeilkern/wal/*.cpp "$spel"/unreal/zeilkern/lessen/*.cpp "$spel"/unreal/zeilkern/wedstrijd/*.cpp "$spel"/unreal/zeilkern/net/*.cpp "$spel"/unreal/zeilkern/eigen/*.cpp "$spel"/unreal/zeilkern/helling/*.cpp "$spel"/unreal/zeilkern/spel/*.cpp; do
	[ -f "$f" ] && echo "$f" || true
done | xargs -P 4 -I{} sh -c '${CXX:-g++} -std=c++20 -O2 -fno-rtti -ffp-contract=off -Wall -Wextra -Wno-unused-parameter -Wno-unused-variable -Wno-unused-but-set-variable $(case "$1" in (*/enet_alles.cpp) echo -w ;; esac) -I"$0/unreal/zeilkern/net/enet/include" -c "$1" -o "$2/$(basename "$1" .cpp).o"' "$spel" {} "$map/spel"
los=$(cd "$spel/unreal/zeilkern/spel" && grep -l "^int main" test_*.cpp ../*/test_*.cpp | xargs -n1 basename | sed "s/.cpp$//" | grep -v "^test_spel$\|^test_beheer$\|^test_verbind$" | sort -u)      # tests met een eigen main zijn een programma op zich
for t in $los; do mv "$map/spel/$t.o" "$map/"; done
${CXX:-g++} "$map"/spel/*.o -o "$map/test_spel" &
for t in $los; do ${CXX:-g++} "$map/$t.o" $(ls "$map"/spel/*.o | grep -v '/test_') -o "$map/$t" & done
wait
# elke les en elk examen varen, vier tegelijk; "fout" als er een niet te halen is
printf '%s\n' voortgang 1 2 3 4 | xargs -P 4 -I{} sh -c '"$1/test_lessen" "$2" {} > "$1/lessen_{}.txt" || { grep FAIL "$1/lessen_{}.txt"; exit 1; }' sh "$map" "$spel"
echo "Alle lessen en examens zijn te halen."
# WSA 1, 2 en 3 als een kind dat alleen doet wat de instructeur zegt
printf '%s\n' 1 2 3 | xargs -P 3 -I{} sh -c '"$1/test_beginner" "$2" {} > "$1/beginner_{}.txt" || { cat "$1/beginner_{}.txt"; exit 1; }' sh "$map" "$spel"
echo "Wie doet wat de instructeur zegt, haalt de lessen van WSA 1, 2 en 3."
# en in het echte spel, met drie scouts en de golven van de plas: elke vaarles laten voordoen
python3 -c 'import glob, json, sys
for f in sorted(glob.glob(sys.argv[1] + "/data/leerlijn/wsa*.json")):
    def zoek(x):
        if isinstance(x, dict) and "opdrachten" in x: print(x["id"])
        for y in x.values() if isinstance(x, dict) else x if isinstance(x, list) else (): zoek(y)
    zoek(json.load(open(f, encoding="utf-8")))' "$spel" | xargs -P 4 -I{} sh -c '"$1/test_spel" "$2" "$1" voordoen {} > "$1/voordoen_{}.txt" || { cat "$1/voordoen_{}.txt"; exit 1; }' sh "$map" "$spel"
echo "Elke les laat zich in het spel voordoen."
# de parkoersen met de golven van de Godot-test: de tijden moeten op de tiende seconde gelijk zijn
for f in "$spel"/data/courses/t*.json; do basename "$f" .json; done | xargs -P 4 -I{} sh -c '"$1/test_parkoers" "$2" {} godot > "$1/baan_{}.txt" || true' sh "$map" "$spel"
for r in "T1-01: 3:22,6" "T1-02: 4:43,8" "T1-03: 6:48,6" "T1-04: 4:33,7" "T2-03: 0:38,9"; do grep -qh "PASS. $r" "$map"/baan_t*.txt || { echo "FOUT: parkoers $r klopt niet meer met Godot"; exit 1; }; done
echo "De parkoersen geven dezelfde tijden als in Godot."
# aanleggen en de drenkeling doet de stuurautomaat beter dan in Godot; alles moet lukken, met de golven van de test en die van het spel
for f in "$spel"/data/courses/t*.json; do basename "$f" .json; done | xargs -P 4 -I{} sh -c '"$1/test_parkoers" "$2" {} > "$1/spelbaan_{}.txt" || true' sh "$map" "$spel"
grep -h FAIL "$map"/baan_t*.txt "$map"/spelbaan_t*.txt && exit 1
echo "De computer haalt elk parkoers."
# aanleggen bij een steiger die een speler zelf neerzet; het laatste getal is hoe vaak het van de acht keer moet lukken
printf '%s\n' "3 30 hoger 7" "3 -30 hoger 7" "3 50 hoger 7" "3 -50 hoger 7" "3 75 hoger 7" "2 30 hoger 6" "4 30 hoger 7" "4 50 hoger 6" "4 75 hoger 6" "4 -75 hoger 6" "2 75 hoger 5" "5 30 hoger 6" "5 50 hoger 5" "2 90 lager 6" "3 -90 lager 7" "3 75 lager 7" "3 -75 lager 7" "4 75 lager 7" "4 -75 lager 7" "4 90 lager 7" "5 90 lager 7" "5 -75 lager 7" "5 100 lager 6" | xargs -P 4 -L 1 sh -c '"$1/test_aanleg" "$2" "$3" "$4" "$5" "$6"' sh "$map" "$spel" || exit 1
# poortjes tegen de wind in, ook smalle: graden van de wind, m tot het poortje, m breed en m/s
{ for h in 0 10 -20 40 -55 55; do for w in 4.5 10.5; do echo "$h 60 18 $w"; echo "$h 120 18 $w"; done; done; printf '%s\n' "0 80 12 10.5" "-30 80 12 10.5" "30 80 12 10.5" "-10 80 18 4.5" "30 35 18 10.5" "65 80 18 10.5"; } | xargs -P 4 -L 1 sh -c '"$1/test_kruisen" "$2" "$3" "$4" "$5" "$6"' sh "$map" "$spel" || exit 1
# de losse tests naast elkaar, alles met netwerkpoorten achter elkaar; de uitvoer komt per test bij elkaar, en bij een fout stopt alles
cat > "$map/los.txt" <<'LOS'
"$map/test_spel" "$spel" "$map"
"$map/test_spel" "$spel" "$map" wal
"$map/test_spel" "$spel" "$map" sluis
"$map/test_spel" "$spel" "$map" klank
"$map/test_spel" "$spel" "$map" harderhaven
"$map/test_spel" "$spel" "$map" onderweg
"$map/test_spel" "$spel" "$map" avontuursluis
"$map/test_spel" "$spel" "$map" sluisgast
"$map/test_spel" "$spel" "$map" sluisram
"$map/test_spel" "$spel" "$map" sluiskijkers
"$map/test_spel" "$spel" "$map" sluislijnen
"$map/test_spel" "$spel" "$map" overboord
"$map/test_spel" "$spel" "$map" altijd
"$map/test_spel" "$spel" "$map" wrikken
"$map/test_spel" "$spel" "$map" roeien
"$map/test_spel" "$spel" "$map" hozen
"$map/test_spel" "$spel" "$map" gewicht 0
"$map/test_spel" "$spel" "$map" gewicht 1
"$map/test_spel" "$spel" "$map" gewicht 2
"$map/test_spel" "$spel" "$map" gewicht 3
"$map/test_spel" "$spel" "$map" gewicht 4
"$map/test_spel" "$spel" "$map" gewicht 5
"$map/test_spel" "$spel" "$map" gewicht 6
"$map/test_spel" "$spel" "$map" walscouts
"$map/test_spel" "$spel" "$map" buurman
"$map/test_spel" "$spel" "$map" praters
"$map/test_spel" "$spel" "$map" ankeren
"$map/test_spel" "$spel" "$map" drenkeling
"$map/test_spel" "$spel" "$map" loefkant
"$map/test_route" "$spel"
[ ! -f "$map/namen_godot.txt" ] || "$map/test_namen" "$spel" "$map"
{ "$map/test_net" > "$map/net.txt" || { grep FAIL "$map/net.txt"; exit 1; }; "$map/test_pas" > "$map/pas.txt" || { grep FAIL "$map/pas.txt"; exit 1; }; for m in vrij race ponton; do "$map/test_samen" "$spel" $m > "$map/samen_$m.txt" || { grep FOUT "$map/samen_$m.txt"; exit 1; }; done; "$map/test_samen_begin" "$spel" > "$map/samen_begin.txt" || { grep FOUT "$map/samen_begin.txt"; exit 1; }; "$map/test_samen_eigen" "$spel" > "$map/samen_eigen.txt" || { grep FOUT "$map/samen_eigen.txt"; exit 1; }; "$map/test_samen_overstap" "$spel" > "$map/samen_overstap.txt" || { grep FOUT "$map/samen_overstap.txt"; exit 1; }; "$map/test_samen_roepen" "$spel" > "$map/samen_roepen.txt" || { grep FOUT "$map/samen_roepen.txt"; exit 1; }; "$map/test_samen_loods" "$spel" > "$map/samen_loods.txt" || { grep FOUT "$map/samen_loods.txt"; exit 1; }; for m in leeg bemand zelf zeil vlet steiger over "leeg wifi" "bemand wifi"; do "$map/test_samen_sleep" "$spel" $m > "$map/samen_sleep_${m% *}.txt" || { grep FOUT "$map/samen_sleep_${m% *}.txt"; exit 1; }; done; "$map/test_samen_anker" "$spel" > "$map/samen_anker.txt" || { grep FOUT "$map/samen_anker.txt"; exit 1; }; "$map/test_samen_voordek" "$spel" > "$map/samen_voordek.txt" || { grep FOUT "$map/samen_voordek.txt"; exit 1; }; for m in trein boeg haven "trein wifi" "boeg wifi"; do "$map/test_samen_trein" "$spel" $m > "$map/samen_trein_${m% *}.txt" || { grep FOUT "$map/samen_trein_${m% *}.txt"; exit 1; }; done; for m in ophaal varend trekkers "ophaal wifi" "varend wifi" "trekkers wifi"; do "$map/test_samen_ophaal" "$spel" $m > "$map/samen_ophaal_${m% *}.txt" || { grep FOUT "$map/samen_ophaal_${m% *}.txt"; exit 1; }; done; "$map/test_samen_frituur" "$spel" > "$map/samen_frituur.txt" || { grep FOUT "$map/samen_frituur.txt"; exit 1; }; for m in varen sluis; do "$map/test_samen_sloepen" "$spel" $m > "$map/samen_sloepen_$m.txt" || { grep FOUT "$map/samen_sloepen_$m.txt"; exit 1; }; done; "$map/test_samen_boten" "$spel" > "$map/samen_boten.txt" || { grep FOUT "$map/samen_boten.txt"; exit 1; }; "$map/test_samen_stoot" "$spel" > "$map/samen_stoot.txt" || { grep FOUT "$map/samen_stoot.txt"; exit 1; }; "$map/test_samen_stoot" "$spel" wifi > "$map/samen_stoot_wifi.txt" || { grep FOUT "$map/samen_stoot_wifi.txt"; exit 1; }; for m in zij achter thor vast "zij wifi" "achter wifi" "thor wifi"; do "$map/test_samen_duwen" "$spel" $m > "$map/samen_duwen_${m% *}.txt" || { grep FOUT "$map/samen_duwen_${m% *}.txt"; exit 1; }; done; for m in leeg bemand vlet over avontuur "leeg wifi" "bemand wifi" "vlet wifi" "avontuur wifi"; do "$map/test_samen_langszij" "$spel" $m > "$map/samen_langszij_${m% *}.txt" || { grep FOUT "$map/samen_langszij_${m% *}.txt"; exit 1; }; done; "$map/test_samen_steiger" "$spel" > "$map/samen_steiger.txt" || { grep FOUT "$map/samen_steiger.txt"; exit 1; }; "$map/test_samen_meevaren" "$spel" > "$map/samen_meevaren.txt" || { grep FOUT "$map/samen_meevaren.txt"; exit 1; }; for m in race ponton; do "$map/test_samen_halfweg" "$spel" $m > "$map/halfweg_$m.txt" || { grep FOUT "$map/halfweg_$m.txt"; exit 1; }; done; for m in vrij race; do "$map/test_samen_velen" "$spel" $m > "$map/velen_$m.txt" || { grep FOUT "$map/velen_$m.txt"; exit 1; }; "$map/test_samen_wifi" "$spel" $m > "$map/wifi_$m.txt" || { grep FOUT "$map/wifi_$m.txt"; exit 1; }; done; sh "$spel/unreal/zeilkern/server/test.sh" "$map/server"; }
"$map/test_botsing"
"$map/test_spel" "$spel" "$map" botsen
"$map/test_spel" "$spel" "$map" effect
"$map/test_spel" "$spel" "$map" duwen
"$map/test_rib" "$spel"
"$map/test_motorboten" "$spel"
"$map/test_roeiboot" "$spel"
"$map/test_avontuur" "$spel"
"$map/test_vaargedrag" "$spel"
"$map/test_zeeschouw" "$spel"
"$map/test_zeiltuig" "$spel"
"$map/test_zeilbeeld" "$spel"
"$map/test_anker" "$spel"
"$map/test_anker_vast" "$spel" gas
"$map/test_anker_vast" "$spel" over
"$map/test_anker_vast" "$spel" sleep
"$map/test_eigen" "$spel" "$map"
"$map/test_schade" "$spel" "$map"
"$map/test_klus" "$spel"
"$map/test_klus_hulp" "$spel"
"$map/test_radio" "$spel"
"$map/test_loods" "$spel"
"$map/test_reserve" "$spel"
"$map/test_ligplaatsen" "$spel"
"$map/test_meevaren" "$spel"
"$map/test_riemen" "$spel"
"$map/test_slepen" "$spel" gewicht0
"$map/test_slepen" "$spel" gewicht1
"$map/test_slepen" "$spel" gewicht2
"$map/test_slepen" "$spel" gewicht3
"$map/test_slepen" "$spel" kanten0
"$map/test_slepen" "$spel" kanten1
"$map/test_slepen" "$spel" kanten2
"$map/test_slepen_zelf" "$spel"
"$map/test_slepen_zeil" "$spel"
"$map/test_slepen_lang" "$spel" steiger
"$map/test_slepen_lang" "$spel" gemengd
"$map/test_slepen_over" "$spel" motor
"$map/test_slepen_over" "$spel" zeilboot
"$map/test_slepen_over" "$spel" knop
"$map/test_slepen_over" "$spel" trekkers
"$map/test_slepen_over" "$spel" geven
"$map/test_slepen_over" "$spel" naast
"$map/test_langszij" "$spel" rib
"$map/test_langszij" "$spel" thor
"$map/test_langszij" "$spel" avontuur
"$map/test_langszij" "$spel" vlet
"$map/test_langszij" "$spel" haven
"$map/test_langszij_avontuur" "$spel" boten
"$map/test_langszij_avontuur" "$spel" plekken
"$map/test_langszij_avontuur" "$spel" samen
"$map/test_langszij_avontuur" "$spel" zeil
"$map/test_slepen" "$spel" trein
"$map/test_slepen" "$spel" steiger
"$map/test_slepen" "$spel" rondvaarder
"$map/test_slepen" "$spel" hulp
"$map/test_slepen" "$spel" haven
"$map/test_slepen" "$spel" harderhaven
"$map/test_sloepen" "$spel" heen
"$map/test_sloepen" "$spel" terug
"$map/test_sloepen" "$spel" rondje0a
"$map/test_sloepen" "$spel" rondje0b
"$map/test_sloepen" "$spel" rondje1a
"$map/test_sloepen" "$spel" rondje1b
"$map/test_sloepen" "$spel" rondje2a
"$map/test_sloepen" "$spel" rondje2b
"$map/test_sloepen" "$spel" regels
"$map/test_sloepen" "$spel" sluis
"$map/test_sloepen" "$spel" komen
"$map/test_sloepen_boord" "$spel"
"$map/test_startplek" "$spel"
"$map/test_meerlijnen" "$spel"
"$map/test_omleiding" "$spel"
"$map/test_ole" "$spel"
"$map/test_voordek" "$spel"
"$map/test_frituur" "$spel"
[ ! -f "$map/boten_godot.json" ] || "$map/test_boten" "$spel" "$map"
"$map/test_spel" "$spel" "$map" schouw
"$map/test_spel" "$spel" "$map" film
LOS
export map spel
seq "$(wc -l < "$map/los.txt")" | xargs -P 4 -I{} sh -c 'sh -c "$(sed -n {}p "$map/los.txt")" > "$map/los_{}.txt" 2>&1; echo $? > "$map/los_{}.uit"'
for n in $(seq "$(wc -l < "$map/los.txt")"); do cat "$map/los_$n.txt"; [ "$(cat "$map/los_$n.uit")" = 0 ] || { echo "FOUT: $(sed -n ${n}p "$map/los.txt" | cut -c1-80)"; exit 1; }; done
echo "Samen zeilen werkt: twee spelers en een server."
# elke wedstrijdbaan bij vier windrichtingen: alle computerboten halen de finish zonder elkaar te raken. De laatste vijf gingen eerst mis:
# stil tegen de wal, of steeds hetzelfde rondje bij een boei
{ for b in 0 1 2; do for w in 0 90 180 225; do echo "$b $w 3 10.5"; done; done; printf '%s\n' "0 270 4 5" "0 225 4 5" "0 45 4 7" "2 90 4 7" "2 180 4 7" "1 270 3 10.5" "1 270 4 10.5"; } | xargs -P 4 -L 1 sh -c '"$1/test_race" "$2" "$3" "$4" "$5" "$6" | grep FOUT && exit 1; exit 0' sh "$map" "$spel"
echo "Alle computerboten halen de finish."
# de oefenpontons: eerst of ze goed liggen, daarna vaart de robot elke oefening uit
"$map/test_spel" "$spel" "$map" pontons plek
printf '%s\n' hogerwal lagerwal opschieter anker drenkeling overstag gijpen opkruisen stilliggen deinzen | xargs -P 4 -I{} "$map/test_spel" "$spel" "$map" pontons {}
sh "$spel/unreal/controle.sh"
