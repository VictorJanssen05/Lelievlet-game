# De golven achter de boten

De golven achter elke boot komen uit de formules van Victor (`matlab/`). `maak_kielzog.m` rekent ze vooraf uit voor elke boot en elke vaart. Het spel (`scripts/physics/kielzog.gd` en `shaders/kielzog.gdshader`) legt die patronen langs de weg die de boot heeft gevaren, zodat de V in een bocht meebuigt. Beeld en andere boten gebruiken dezelfde golven.

## Hoe hoog is een golf?

Niet gekozen maar uitgerekend, voor elke boot op dezelfde manier:

1. De golven nemen precies de energie mee die de boot in het spel aan golfweerstand kwijt is (`reken_weerstand.gd`), en nooit meer dan de theorie van Michell (`matlab/golfweerstand.m`).
2. Een golf die ergens steiler wordt dan 30 graden breekt (Stokes).
3. Vlak naast de romp zakt het water hooguit zo diep als het bij die vaart kan (Bernoulli).

## Opnieuw uitrekenen

Doe dit als de weerstand van een boot verandert:

1. `godot --headless --path . -s tools/kielzog/reken_weerstand.gd`, en zet de getallen in de tabel bovenin `maak_kielzog.m`.
2. In `tools/kielzog`: `octave-cli maak_kielzog.m`. Of per boot met de naam erachter en daarna `samen`; dat kan tegelijk.
3. `godot --headless --path . -s tools/kielzog/maak_ver.gd`, en zet de regel die hij afdrukt in `scripts/physics/kielzog.gd`.
4. Draai `test_bootgolven`, `test_golf_sporen` en `test_deining`.

## Fout in `eigengolf.m`

In de amplitude staat een factor g/V² te veel, ook in `golfsimulatie.html`. `controle_eigengolf.m` rekent dat na tegen `golfweerstand.m`. In `maak_kielzog.m` is het verbeterd, de bestanden in `matlab/` zijn zoals Victor ze gaf.

## Tweede V naast de romp

`eigengolf.m` telt ook golven mee van romp die nog moet komen. Achter het hek klopt dat, maar naast de romp stond er dan een tweede V die naar voren wees. Bij de lange Avontuur zag je hem goed (Victor, 28 december 2026). `golf_vanaf_romp.m` laat de boeggolf bij de boeg beginnen en de hekgolf bij het hek; achter het hek is het patroon gelijk gebleven.
