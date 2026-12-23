# De vaarkern

De lichte vaarphysics van de lelievlet in gewone C++17. Geen Unreal, geen andere bibliotheken. Vertaald uit `scripts/physics4/` van het vletspel: elk `.cpp`-bestand heeft dezelfde naam als zijn voorbeeld daar.

## Bouwen en testen

Met CMake (zit ook in Visual Studio, bij "Desktop development with C++"):

```
cmake -S kern -B kern/build
cmake --build kern/build --config Release
ctest --test-dir kern/build -C Release --output-on-failure
```

Zonder CMake, vanuit de map `kern`:

```
g++ -std=c++17 -O2 -Iinclude -Isrc src/*.cpp tests/test_vaarkern.cpp -o test_vaarkern
./test_vaarkern referentie/physics4_golden.json
```

Alles moet groen zijn. Pas nooit `referentie/` of de grenzen in de test aan om dat te bereiken.

## Gebruiken

```cpp
#include "vlet/vaarkern.h"

vlet::Vlet boot;
vlet::Bediening bediening;
vlet::Omgeving omg;
omg.wind_x = -5.2;                       // wind uit het noorden, 5,2 m/s
omg.fleet = {{20.0, 6.0, 0.4}};          // andere boten: geeft vuile wind
omg.ext = {200.0, 0.0, 0.0};             // enterhaak trekt met 200 N vooruit

vlet::Invoer in;                         // roer -1..1, schoten en zwaard 0..1
in.rudder = 0.2;
boot.vooruit(bediening.zet_om(in, boot.phi, boot.meting(), dt), omg, dt);
```

De assen staan bovenaan `include/vlet/vaarkern.h`. Omrekenen naar Unreal gebeurt op een plek: in de plugin.

## Wat erin zit

Romp, zwaard, roer, grootzeil in twee delen, fok, gijpen, vuile wind van andere boten, meehangende bemanning en een trekkracht van buiten. **Nog niet:** water in de boot, golven (alleen beeld), stroming, de schouw en de Avontuur. Water in de boot is stap Z1.

## Bijhouden

- `stand.txt` zegt tot welke versie van het vletspel deze kern bij is. Verschilt die van de tweede regel van `tools/overgenomen.txt`, kijk dan of er iets in `vletspel/scripts/physics4/` veranderd is.
- `referentie/physics4_golden.json` is een kopie van `vletspel/tests/physics4_golden.json`.
- **Bekend:** de extra weerstand door helling heeft bij achteruit varen het verkeerde teken, ook in het vletspel. Dat is een klein effect. Herstel het eerst daar en ververs dan de referentie.
