#!/usr/bin/env bash
# Draait een deel van de tests, na elkaar: tools/draai_tests.sh <deel> <aantal delen> [lijst]
# Zonder lijst: tests/bouw.txt. Alles op één computer: tools/draai_tests.sh 1 1   (andere Godot: GODOT_BIN=/pad/naar/godot)
# Regel in een lijst: naam, seconden (voor de verdeling) en eventueel het aantal fouten dat al bekend is.
# Elke test komt in precies één deel. Een rode test stopt de rest niet, zodat je alle fouten in één keer ziet.
set -uo pipefail
deel=${1:?deel}; delen=${2:?aantal delen}
cd "$(dirname "$0")/.."
lijst=${3:-tests/bouw.txt}
godot=${GODOT_BIN:-godot}

# Langste eerst, steeds naar het deel dat nog het minste werk heeft
mapfile -t tests < <(grep -vE '^\s*(#|$)' "$lijst" | tr -d '\r' | sort -k2,2nr -k1,1 | awk -v n="$delen" -v d="$deel" '
  { k = 1; for (i = 2; i <= n; i++) if (som[i] + 0 < som[k] + 0) k = i
    som[k] += ($2 > 0 ? $2 : 30); if (k == d) print $1, $3 + 0 }')
[ ${#tests[@]} -gt 0 ] || { echo "Geen tests in deel $deel van $delen"; exit 1; }

meld() { echo "$1"; [ -z "${GITHUB_STEP_SUMMARY:-}" ] || echo "- $1" >> "$GITHUB_STEP_SUMMARY"; }

log=$(mktemp); rood=()
for regel in "${tests[@]}"; do
  read -r t bekend <<<"$regel"
  echo "::group::$t"
  begin=$SECONDS
  "$godot" --headless --path . --script "res://tests/$t.gd" 2>&1 | tee "$log"
  code=${PIPESTATUS[0]}
  echo "::endgroup::"
  # test_sail meldt zijn uitslag alleen zeker in de tekst
  if [ "$t" = test_sail ] && ! grep -q "DONE: 0 failure" "$log"; then code=1; fi
  fouten=$(grep -cE '^\s*\[?FAIL' "$log")
  duur="$((SECONDS - begin)) s"
  if [ "$code" -eq 0 ]; then
    meld "GROEN $t ($duur)"
    [ "$bekend" -eq 0 ] || echo "::notice::$t is weer groen; haal de $bekend bekende fouten weg uit $lijst"
  # een crash (code vanaf 128) of een fout zonder FAIL-regel is nooit "al bekend"
  elif [ "$code" -lt 128 ] && [ "$fouten" -gt 0 ] && [ "$fouten" -le "$bekend" ]; then
    meld "AL BEKEND $t: $fouten van $bekend bekende fouten ($duur)"
  else
    meld "NIEUW ROOD $t: $fouten fouten, $bekend bekend (code $code, $duur)"
    grep -E 'FAIL|SCRIPT ERROR|crashed' "$log" | head -20
    rood+=("$t")
  fi
done
if [ ${#rood[@]} -gt 0 ]; then echo "::error::Rode tests: ${rood[*]}"; exit 1; fi
echo "Deel $deel klaar: ${#tests[@]} tests, geen nieuwe fouten"
