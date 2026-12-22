#!/usr/bin/env bash
# Geeft het nummer van de versie die nu gebouwd wordt: 10.1, 10.2, 10.3 ... Gebruikt door .github/workflows/release.yml.
# Kijkt naar het hoogste nummer dat al is uitgebracht (naam van de release en de tags v10.x) en telt er één bij op.
# Een mislukte bouw verbruikt dus geen nummer. Naar 11.1? Zet HOOFD hieronder op 11.
set -euo pipefail
HOOFD=10
releases=$(gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" --jq '.[].name')
tags=$(gh api --paginate "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/v$HOOFD." --jq '.[].ref')
hoogste=$(printf '%s\n%s\n' "$releases" "$tags" \
  | sed -nE "s#^(Lelievlet |refs/tags/v)$HOOFD\.([0-9]+)\$#\2#p" | sort -n | tail -1)
echo "$HOOFD.$(( ${hoogste:-0} + 1 ))"
