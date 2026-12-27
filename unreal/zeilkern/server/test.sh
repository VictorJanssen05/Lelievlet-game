#!/bin/sh
# Bouwt de losse server en probeert de beheerpagina, zonder browser.  sh unreal/zeilkern/server/test.sh [map]
set -e
spel=$(cd "$(dirname "$0")/../../.." && pwd)
map=${1:-/tmp/zeilkern/server}
sh "$spel/unreal/zeilkern/server/server.sh" "$map" test
"$map/test_beheer" "$map" "$spel" > "$map/beheer.txt" || { grep FAIL "$map/beheer.txt"; exit 1; }
echo "De losse server en de beheerpagina werken."
