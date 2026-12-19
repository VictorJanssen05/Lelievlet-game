#!/usr/bin/env bash
# Eenmalige GitHub-inrichting: labels, backlog-issues, project-bord en bescherming van main.
# Nodig: GitHub CLI (https://cli.github.com), ingelogd:  gh auth login   (en voor het bord: gh auth refresh -s project)
# Draaien vanuit de repo-map:  bash scripts/setup-github.sh
set -euo pipefail
REPO="${REPO:-VictorJanssen05/Lelievlet-game}"
OWNER="${REPO%%/*}"

echo "== labels"
lbl() { gh label create "$1" --repo "$REPO" --color "$2" --description "$3" --force >/dev/null; }
lbl "A-gameplay" "1f6feb" "src/core: fysica, besturing, multiplayer"
lbl "B-graphics" "a371f7" "src/render + src/ui: water, boot, HUD"
lbl "C-wereld"   "2da44e" "src/world, src/audio, tools: meer, content, geluid"
lbl "shared"     "d29922" "raakt gedeelde bestanden"
lbl "taak"       "c5def5" "nieuw of verbetering"
lbl "bug"        "d73a4a" "werkt niet goed"
lbl "fase-0"     "ededed" "fundament"
lbl "fase-1"     "bfd4f2" "speelbaar + leerzaam"
lbl "fase-2"     "fef2c0" "uitbreiding"

echo "== issues"
iss() { gh issue create --repo "$REPO" --title "$1" --label "$2" --body "$3" | tail -1; }
URLS=()
URLS+=("$(iss "Kielzog blijft liggen waar de boot was (draait nu mee)" "bug,B-graphics,fase-0" "Het kielzog draait live mee met de boot. Het moet in wereldcoördinaten blijven liggen op de plek waar de boot langskwam en langzaam vervagen.

- [ ] Wake-punten opslaan als wereldpositie + tijd, niet relatief aan de boot
- [ ] Vervagen en verbreden met de leeftijd")")
URLS+=("$(iss "Boeggolf/spray netter maken" "taak,B-graphics,fase-0" "De spatten bij de boeg zien er rommelig uit. Kleiner, alleen bij snelheid/golven, mooi wit schuim dat met het water meebeweegt.")")
URLS+=("$(iss "Water minder spiegelend zodat vlagen zichtbaar zijn" "taak,B-graphics,fase-0" "Reflectie is te sterk; de donkere vlaagvlekken zijn slecht te zien. Fresnel/reflectie omlaag, vlagen beter zichtbaar (donkerder, ruwer rimpelpatroon).")")
URLS+=("$(iss "Schijnbare wind klopt niet (komt van de verkeerde kant)" "bug,A-gameplay,fase-0" "De gele pijl (schijnbare wind) in het kompas lijkt van de verkeerde kant te komen. Controleer het teken van B.fa/B.fr en de hoek aa = atan2(-fr, -fa) tegenover de ware wind en de boot-koers. Voeg een test toe.")")
URLS+=("$(iss "Snelheden afstemmen op polar van lelievlet/Polyvalk" "taak,A-gameplay,fase-0" "Zoek een polardiagram (lelievlet of vergelijkbaar, bv. Polyvalk) en stem de snelheid per koers/windkracht daarop af. Boot mag iets sneller voor meer actie. Pas tests/sail.test.mjs aan + regel in DECISIONS.md.")")
URLS+=("$(iss "Vlagen: zachtere randen, groter, minder in aantal" "taak,A-gameplay,shared,fase-0" "Overgangen van vlagen zijn te scherp. Vlagen groter, minder, minder variatie, zodat je er tactisch gebruik van kunt maken. gustAt/windVecAt in physics.js én de shader + minimap samen aanpassen (shared).")")
URLS+=("$(iss "Multiplayer buiten Claude (eigen server)" "taak,A-gameplay,fase-1" "Op GitHub Pages werkt de room-capability van de Claude-artifact niet. Kies bv. PartyKit of Supabase Realtime en maak een adapter met dezelfde interface. Leg de keuze vast in DECISIONS.md.")")
URLS+=("$(iss "Lesmodus: opdrachten (overstag, gijpen, aanleggen)" "taak,A-gameplay,fase-1" "Korte lessen met uitleg + checks, bedoeld om mensen te leren zeilen (zeilschool/scouting).")")
URLS+=("$(iss "Boeien en wedstrijdbaan" "taak,C-wereld,fase-1" "Boeien op het meer, rondetijd, startlijn.")")
URLS+=("$(iss "Geluid: wind, water tegen de romp, klapperend zeil" "taak,C-wereld,fase-1" "Geluid afhankelijk van snelheid, windkracht en killen van het zeil.")")
URLS+=("$(iss "Performance-check op telefoon" "taak,B-graphics,fase-1" "Meet fps op een middenklasse telefoon, kwaliteitsniveaus in src/render/quality.js bijstellen. Doel 30+ fps.")")
URLS+=("$(iss "Overstap naar ES-modules + Vite" "taak,shared,fase-1" "Nu worden bestanden aan elkaar geplakt (één scope). Met echte imports/exports zijn afhankelijkheden duidelijker. In kleine stappen per map.")")
URLS+=("$(iss "Onderzoek: Godot-versie?" "taak,shared,fase-2" "Wens: mooiere graphics in Godot. Let op: telefoon = web-export met Compatibility-renderer (minder mooi), multiplayer moet opnieuw. Eerst een proef met water + boot vergelijken.")")

echo "== bescherming van main (PR + 1 review + groene CI verplicht)"
gh api -X PUT "repos/$REPO/branches/main/protection" --input - <<JSON >/dev/null && echo "ok" || echo "!! niet gelukt (bij private repo's op een gratis account kan dit niet; zie README)"
{ "required_status_checks": { "strict": true, "contexts": ["check"] },
  "enforce_admins": false,
  "required_pull_request_reviews": { "required_approving_review_count": 1, "require_code_owner_reviews": false },
  "restrictions": null, "allow_force_pushes": false, "allow_deletions": false }
JSON
gh repo edit "$REPO" --enable-squash-merge --enable-merge-commit=false --enable-rebase-merge=false --delete-branch-on-merge >/dev/null && echo "merge-instellingen ok"

echo "== project-bord"
if PNUM=$(gh project create --owner "$OWNER" --title "Lelievlet game" --format json --jq .number 2>/dev/null); then
  gh project link "$PNUM" --owner "$OWNER" --repo "$REPO" >/dev/null || true
  for u in "${URLS[@]}"; do gh project item-add "$PNUM" --owner "$OWNER" --url "$u" >/dev/null; done
  echo "bord #$PNUM aangemaakt met ${#URLS[@]} issues. Kolommen Todo/In Progress/Done staan er standaard; voeg 'Review' toe via de Status-kolom."
else
  echo "!! bord niet aangemaakt. Eerst: gh auth refresh -s project   en dan dit script opnieuw (issues worden dan dubbel: sla dat deel over)"
fi
echo "klaar"
