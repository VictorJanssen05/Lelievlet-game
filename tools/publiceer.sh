#!/usr/bin/env bash
# Zet de bestanden uit build/ als nieuwste download op GitHub. Gebruikt door .github/workflows/release.yml.
# Eerst komt de nieuwe download er helemaal op te staan, daarna gaat de oude pas weg. Mislukt er iets, dan blijft
# de oude dus gewoon staan. Daarom heeft elke uitgave een eigen tag (bouw-<nummer>). Het spel merkt daar niets van:
# dat kijkt naar releases/latest.
# De tag komt op de laatste stand van main en niet op de gebouwde commit: GitHub weigert (403) een tag op een commit
# waarvan de workflowbestanden anders zijn dan nu op main. Welke commit er echt in zit staat in versie.txt en de tekst.
set -euo pipefail

nieuw="bouw-${GITHUB_RUN_NUMBER}"
bestanden=(build/Lelievlet-Windows.zip build/Lelievlet-Linux.zip build/Lelievlet.pck build/versie.txt)
if [ -f build/Lelievlet-Server-Setup.exe ]; then
  bestanden+=(build/Lelievlet-Server-Setup.exe server/SERVER-LEESMIJ.txt)
else
  echo "::warning::De installer van de server is niet gelukt en staat niet bij deze download"
fi

gelukt=nee
for poging in 1 2 3; do
  # Resten van een eerdere poging van deze zelfde bouw (nooit de download van een andere bouw)
  gh release delete "$nieuw" --yes --cleanup-tag 2>/dev/null || true
  if gh release create "$nieuw" "${bestanden[@]}" \
      --target main --title "Lelievlet – nieuwste versie" --latest \
      --notes "Automatisch gebouwd uit main (${GITHUB_SHA::7}). Windows: zip uitpakken, Lelievlet.exe dubbelklikken. Daarna werkt het spel zichzelf bij bij elke start. Een eigen server voor Samen zeilen: Lelievlet-Server-Setup.exe, uitleg in SERVER-LEESMIJ.txt."; then
    gelukt=ja
    break
  fi
  echo "Publiceren lukte niet (poging $poging van 3)"
  sleep "${WACHT:-20}"
done
if [ "$gelukt" != ja ]; then
  echo "::error::Publiceren is niet gelukt. De vorige download staat er nog."
  exit 1
fi

# Oude downloads van deze workflow opruimen. Andere releases blijven staan.
gh release list --limit 50 --json tagName --jq '.[].tagName' | while read -r tag; do
  case "$tag" in
    "$nieuw") ;;
    nieuwste|bouw-*) gh release delete "$tag" --yes --cleanup-tag </dev/null || echo "::warning::Oude download $tag kon niet weg" ;;
  esac
done
