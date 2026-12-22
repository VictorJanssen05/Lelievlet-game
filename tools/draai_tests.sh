#!/usr/bin/env bash
# Draait een deel van de tests uit tests/bouw.txt, na elkaar: tools/draai_tests.sh <deel> <aantal delen>
# Alles op één computer: tools/draai_tests.sh 1 1   (andere Godot: GODOT_BIN=/pad/naar/godot)
# Elke test komt in precies één deel. Een rode test stopt de rest niet, zodat je alle fouten in één keer ziet.
set -uo pipefail
deel=${1:?deel}; delen=${2:?aantal delen}
cd "$(dirname "$0")/.."
godot=${GODOT_BIN:-godot}

# Langste eerst, steeds naar het deel dat nog het minste werk heeft
mapfile -t tests < <(grep -vE '^\s*(#|$)' tests/bouw.txt | tr -d '\r' | sort -k2,2nr -k1,1 | awk -v n="$delen" -v d="$deel" '
  { k = 1; for (i = 2; i <= n; i++) if (som[i] + 0 < som[k] + 0) k = i
    som[k] += ($2 > 0 ? $2 : 30); if (k == d) print $1 }')
[ ${#tests[@]} -gt 0 ] || { echo "Geen tests in deel $deel van $delen"; exit 1; }

log=$(mktemp); rood=()
for t in "${tests[@]}"; do
  echo "::group::$t"
  begin=$SECONDS
  "$godot" --headless --path . --script "res://tests/$t.gd" 2>&1 | tee "$log"
  code=${PIPESTATUS[0]}
  echo "::endgroup::"
  # test_sail meldt zijn uitslag alleen zeker in de tekst
  if [ "$t" = test_sail ] && ! grep -q "DONE: 0 failure" "$log"; then code=1; fi
  if [ "$code" -eq 0 ]; then echo "GROEN $t ($((SECONDS - begin)) s)"
  else echo "ROOD  $t (code $code, $((SECONDS - begin)) s)"; grep -E 'FAIL|SCRIPT ERROR|crashed' "$log" | head -20; rood+=("$t"); fi
done
if [ ${#rood[@]} -gt 0 ]; then echo "::error::Rode tests: ${rood[*]}"; exit 1; fi
echo "Alle ${#tests[@]} tests van deel $deel groen"
