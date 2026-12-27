# Herkomst van de mensen in deze map

| Map | Origineel | Maker | Licentie |
|---|---|---|---|
| `joe/` | [Joe \| Realistic Human 3D Model](https://sketchfab.com/3d-models/joe-realistic-human-3d-model-2a108401fe5547409a3ad666b9b7d6b3) | [Arjun P Krishna](https://sketchfab.com/arjunpkrishna) (Sketchfab) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `data/bewegingen.json`: stilstaan, lopen, rennen | [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) | Microsoft | MIT (tekst onderaan) |
| `data/bewegingen.json`: borstcrawl | [CMU Graphics Lab Motion Capture Database](http://mocap.cs.cmu.edu), opname 126_12 | Carnegie Mellon University | vrij te gebruiken, ook in een spel; ze vragen om vermelding |

**Naamsvermelding is verplicht** (ook voor spelers: zie `SPELEN.txt`). Haal die dus nooit weg zolang Joe in het spel zit.

Wat wij aan Joe hebben veranderd: skelet met vingers toegevoegd, van ongeveer 53.000 naar 28.000 driehoeken gebracht,
een lichte versie van 5.000 driehoeken voor op afstand gemaakt, textures verkleind en de korte broek grijs gemaakt
zodat het spel hem kan kleuren. De scripts daarvoor staan in `tools/personen/`.

Van Rocketbox gebruiken we alleen bewegingen, geen personen. Ze zijn omgezet naar het skelet van Joe: `tools/personen/bewegingen/`, en voor
Unreal `unreal/LelievletUnreal/Bron/gebaren.bin` (uit `unreal/gereedschap/mensen/opnames.py`). In Unreal houdt Joe zijn 53.000 driehoeken
en zijn plaatjes op volle grootte (`Bron/mens.glb` en `Bron/joe_*`); alleen de broek is daar grijs gemaakt en de hals ligt iets dieper onder de kraag.

## Licentie van Microsoft Rocketbox

MIT License

Copyright (c) 2020 Microsoft

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
