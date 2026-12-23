# Golfproef

Losse testwereld met alleen water en de RIB, om de nieuwe golven van Victor (23 december 2026) te bekijken naast die van het spel. Het spel zelf gebruikt hier niets van; `tools/` gaat niet mee in de download.

Starten: `godot --path . res://tools/golfproef/golfproef.tscn`. De toetsen staan in beeld.

| Bestand | Wat |
|---|---|
| `matlab/` | de bestanden zoals Victor ze gaf |
| `golf_nieuw.gd`, `water_nieuw.gdshader` | de golven uit `golfsimulatie.html`, voor de boot en voor het beeld |
| `maak_kielzog.m`, `kielzog_rib.bin` | rekent met `eigengolf.m` het kielzog van de RIB vooraf uit, 26 vaarten |
| `kielzog.gd`, `kielzog.gdshader` | legt dat patroon langs het spoor van de boot, zodat het meebuigt in een bocht |
| `spetters.gd` | de spetters uit `golfsimulatie.html` |
| `controle.gd` | golfhoogte, beeld gelijk aan boot, rekentijd |
| `controle_eigengolf.m` | laat de fout in `eigengolf.m` zien (hieronder) |
| `proefvaart.gd` | beelden en film zonder speler |

## Fout in eigengolf.m (en in golfsimulatie.html)

De hoogte van het kielzog klopt niet met `golfweerstand.m`: de energie scheelt een factor `k0^2`, met `k0 = g/V^2`. In de regel

    A = (2/pi) * kg.^2 .* cos(thg) .* H;

staat dus een `k0` te veel. Goed is

    A = (2/pi) * kg ./ cos(thg) .* H;

Bij 3,1 m/s (11 km/u) maakt het toevallig niets uit. Langzamer zijn de golven te hoog, sneller veel te laag (12 keer bij 40 km/u). `maak_kielzog.m` deelt de fout eruit; de bestanden in `matlab/` zijn niet aangepast.

## Als dit naar het spel gaat

- De hoogte van de golven moet dan weer per plek uit de strijklengte komen (`LakeData.golf_at`); hier is hij overal gelijk.
- Een stap van de RIB kost 2,4 ms in plaats van 1,1 ms (gemeten in de cloud, 4 Bft).
- Andere boten, de server en `GolfSporen` voelen het nieuwe kielzog niet. Elke boot heeft een eigen tabel nodig.
- `eigengolf.m` is voor een smalle romp die niet planeert. De hoogte voor de RIB is daarom geijkt op de golfweerstand uit het spel.
