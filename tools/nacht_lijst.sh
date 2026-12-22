#!/usr/bin/env bash
# Schrijft de lijst voor de nachtronde: alle tests die niet in de bouw zitten (tests/bouw.txt en de andere workflows).
# Tijden en bekende fouten komen uit tests/nacht.txt; een test die daar niet in staat, doet gewoon mee.
set -euo pipefail
cd "$(dirname "$0")/.."
bouw=$( { grep -oE '^test_\w+' tests/bouw.txt; grep -ohE 'tests/test_\w+' .github/workflows/*.yml | sed 's#tests/##'; } | sort -u)
for f in tests/test_*.gd; do
  t=$(basename "$f" .gd)
  grep -qx "$t" <<<"$bouw" && continue
  ! grep -qE '^extends Node' "$f" || continue      # hulpscript, geen losse test
  grep -E "^$t([[:space:]]|\$)" tests/nacht.txt | tr -d '\r' || echo "$t 30"
done
