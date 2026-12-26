# Overstap naar Unreal Engine

Victor koos op 2026-12-26 om helemaal over te gaan naar Unreal Engine 5.9. Er komt niets nieuws meer in de Godot-versie.
Het werk staat in de map `unreal/` op een eigen branch. `main` blijft de speelbare Godot-versie en wordt hiervoor niet aangepast.

## Wat gaat mee, wat moet opnieuw?

| Onderdeel | Nu in Godot | In Unreal |
|---|---|---|
| Boten, scouts, bomen | modellen en `.bin`-bestanden | gaan mee via `gereedschap/export.gd` |
| Kaarten (plas, vaarroute, Harderhaven) | `data/` en `assets/kaarten` | gegevens gaan mee, het neerzetten moet opnieuw |
| Lessen, parkoersen, teksten | 60 JSON-bestanden in `data/` | gaan mee, het inlezen moet opnieuw |
| Geluiden | `assets/geluid` | gaan mee |
| Zeilen, romp, wind en golven | ongeveer 9.000 regels GDScript | opnieuw in C++, met dezelfde getallen |
| Menu's en instellingen | 6.000 regels | opnieuw |
| Lessen, wedstrijden, regels op het water | 21.000 regels | opnieuw |
| Samen zeilen en de clubserver | 6.500 regels | opnieuw |
| Water, lucht, gevels | 4.000 regels shaders | opnieuw, deels met onderdelen van Unreal zelf |

## Volgorde

- [x] **0. Kijkproef.** De Draak op de plas bij avondzon. Gedraaid op Victors pc op 2026-12-26.
- [ ] **1. Zeilgedrag.** De berekening van `scripts/core/boat_physics.gd` en `scripts/physics/` in gewone C++, los van Unreal.
      Klaar als dezelfde vaart in Godot en in C++ op dezelfde plek uitkomt.
- [ ] **2. Eén vlet die zeilt** op de Kralingse Plas: sturen, schoten, overstag, gijpen, toetsen en controller. **Hier meten we de fps op een gewone laptop.**
- [ ] **3. De hele plas:** alle bomen, gebouwen en steigers, dag en nacht, weer, aanleggen, lopen en in- en uitstappen.
- [ ] **4. Menu's, opslaan en geluid.**
- [ ] **5. Lessen (WSA 1 tot 4), parkoersen en wedstrijden.**
- [ ] **6. De andere boten,** Mijn Vlet met schade, de vaarroute en Harderhaven.
- [ ] **7. Samen zeilen** met een nieuwe clubserver, en de beheerpagina.
- [ ] **8. Installeren en bijwerken** voor spelers. Pas daarna vervangt Unreal de Godot-versie.

## Afspraken

- De zeilberekening staat los van Unreal, zodat we hem overal kunnen testen, ook zonder Unreal.
- Vergelijk nieuw zeilgedrag altijd met Godot. Wijkt het af, dan is Godot de waarheid, tenzij Victor anders kiest.
- `data/` blijft de bron voor kaarten en lessen. Niet met de hand kopiëren maar overzetten met een script.
- Wat Unreal zelf maakt (`Content/Proef`, `Saved`, `Intermediate`) komt niet in git; het project bouwt de scène zelf op.

## Nog onzeker

- **Snelheid op de laptops van de scouts.** Nog niet gemeten. Valt het tegen bij stap 2, dan is dat het moment om opnieuw te kiezen.
- **Grootte van de download.** Een Unreal-spel is meestal groter dan nu.
- **Casper** bouwt ook mee aan de Godot-versie en moet dit weten voordat hij verdergaat.
