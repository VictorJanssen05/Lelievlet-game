# Golfproef

Losse testwereld met alleen water en de RIB, om de nieuwe golven van Victor (23 december 2026) te bekijken naast die van het spel. Het spel zelf gebruikt hier niets van; `tools/` gaat niet mee in de download.

Starten: `godot --path . res://tools/golfproef/golfproef.tscn`. De toetsen staan in beeld.

| Bestand | Wat |
|---|---|
| `matlab/` | de bestanden zoals Victor ze gaf |
| `golf_nieuw.gd`, `water_nieuw.gdshader` | de golven uit `golfsimulatie.html`, voor de boot en voor het beeld |
| `maak_kielzog.m`, `kielzog_<boot>.bin` | rekent met `eigengolf.m` het kielzog van elke boot vooraf uit, per vaart |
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

## Hoe hoog is de golf achter een boot?

Niet gekozen maar uitgerekend, voor elke boot op dezelfde manier (`maak_kielzog.m`):

1. De golven nemen precies de energie mee die de boot in de natuurkunde van het spel aan golfweerstand kwijt is (`tools/reken_golfhoogte.gd`), en nooit meer dan Michell (`golfweerstand.m`).
2. Een golf die ergens steiler wordt dan 30 graden breekt (Stokes). De kortste golfjes verdwijnen dan als schuim, de rest wordt daar niet hoger van.

De eerste versie rekende de energie op diep water en veegde overal evenveel. Daardoor was de RIB te laag bij rustig varen (15 tot 20 %) en bij volgas (30 %). Rond 20 km/u klopte hij: daar is de golf al zo steil als water kan zijn.
