# Regels voor Claude op de branch `survival`

**Begin je hier voor het eerst? Lees dan eerst [OVERDRACHT.md](OVERDRACHT.md):** wat er besloten is, wat nog niet bevestigd is, wat af is en wat de volgende stap is.

Dit is de survivalgame in de Biesbosch: een ander spel dan het vletspel op `main`. Het wordt een **Unreal Engine 5-game**. Op deze branch staan het plan, de boten uit het vletspel als voorbeeld en straks de physics-kern in C++. Het Unreal-project zelf hoort in een aparte, besloten repo. Praat Nederlands met de gebruiker.

## Begin van een sessie

1. Lees `MAANDPLAN.md` (welke week, wat zit er wel en niet in) en `STAPPENPLAN.md` (wie doet wat, en welke stap is aan de beurt). Is niet duidelijk of je Unreal, Boten of Spelregels doet, vraag het dan. Is iemand al met jouw spoor bezig, zeg dat dan eerst.
2. Lees alleen de hoofdstukken die bij je stap horen: `GEVECHT.md` voor spoor A, `ZEEGEVECHT.md` voor kanon, lekken, enteren en piraten, `PRESTATIES.md` en hoofdstuk 4, 14.3 en 15 van `SURVIVALPLAN.md` voor spoor B, hoofdstuk 14.2 voor spoor C.
3. Kijk met `git log -n 10 --oneline` wat er net veranderd is.
4. Eén stap per sessie. Zet de naam van de gebruiker in de tabel bovenaan `STAPPENPLAN.md`.

## Wat van wie is

- **Van ons:** de zes plannen, `OVERDRACHT.md`, `tools/`, `data/`, `kern/`, `vletspel/project.godot` en `vletspel/tests/`.
- **Van het vletspel:** alle andere bestanden in `vletspel/` (de lijst staat in `tools/overgenomen.txt`). **Verander die hier nooit**: de volgende overname schrijft eroverheen. Moet er iets aan een boot of de physics anders, doe dat op `main`, volgens de regels daar.
- Lees de bestanden in `vletspel/` alleen als je aan spoor C werkt. Het zijn er ruim 200.
- Voeg `main` en `survival` nooit samen, in geen van beide richtingen. Ze delen geen geschiedenis.

## Boten overnemen uit het vletspel

GitHub doet dit vanzelf na een push naar `main` (`.github/workflows/survival.yml` op `main`). Met de hand:

```
git fetch origin main
python3 tools/haal_vletspel.py --kijk    # wat zou er veranderen?
python3 tools/haal_vletspel.py
godot --headless --path vletspel --import
godot --headless --path vletspel --script res://tests/test_boten.gd
```

Heb je meer uit het vletspel nodig, zet het dan in `tools/onderdelen.txt`. Wat het zelf nodig heeft, komt vanzelf mee. Komt er op `main` een nieuwe `[shader_globals]`-waarde of autoload bij die een boot gebruikt, zet die dan met de hand in `vletspel/project.godot`. Dat bestand nemen we niet over.

## De physics-kern (spoor C)

- Gewone C++ in `kern/`, zonder Unreal, zodat hij met `g++` te bouwen en te testen is.
- **Eerste maand:** de lichte versie, vertaald uit `vletspel/scripts/physics4/`, met `vletspel/tests/physics4_golden.json` als controle. De volledige physics komt daarna.
- Het vletspel heeft gelijk. Vaart de kern anders dan de ijkbanen, dan is de kern fout, niet de ijkbaan.
- In de lichte kern staan de maten van de vlet in `kern/src/intern.h`, net als in het vletspel zelf. De volledige kern leest ze straks uit de JSON-bestanden in `vletspel/data/`.
- Zet in `kern/stand.txt` tot welke commit van `main` de kern bij is. Vergelijk die aan het begin met de tweede regel van `tools/overgenomen.txt`.

**Assen, niet door elkaar halen:** het vletspel gebruikt meters, `+X` oost, `+Y` omhoog, `-Z` noord, en in de boot `+X` boeg en `+Z` stuurboord. Unreal gebruikt centimeters met `Z` omhoog en een linkshandig stelsel. De lichte kern in `kern/` gebruikt weer andere, net als `scripts/physics4/`: `X` noord, `Y` oost, `Z` omlaag, en in de boot `x` boeg, `y` stuurboord. Ze staan bovenaan `kern/include/vlet/vaarkern.h`. Omrekenen gebeurt op één plek, in de Unreal-plugin.

## Spelregels

- De server beslist over schade, buit, bouwen en wezens. Pareren en ontwijken telt zoals de speler het op zijn eigen scherm zag, met een controle.
- Geen vaardigheid of voorwerp verandert de vaarphysics. Gewicht, water in de boot en een duw van buiten mogen wel.
- Regels die Casper later wil kunnen omzetten, staan in `data/spelregels.csv`. Lees ze daaruit en zet ze nooit vast in de code.
- Buit en prijzen staan in `data/buit.csv` en `data/prijzen.csv`. Verander je die, draai dan `tools/reken_buit.py` en `tools/reken_munten.py` en zet de uitkomst in `SURVIVALPLAN.md` (7.4 en 7.5) en `ZEEGEVECHT.md` (6).
- Verander je een getal in `GEVECHT.md`, verander het dan ook in `tools/reken_gevecht.py` en draai dat script.
- We werken met Pro-accounts, dus zuinig: gebruik `MAANDPLAN.md` hoofdstuk 3 voordat je iets zelf maakt, lees alleen de bestanden van je stap, houd testuitvoer kort en zeg het als een klus beter met de hand kan.
- Bouw niets wat in `MAANDPLAN.md`, hoofdstuk 1, onder "Komt later" staat, tenzij de gebruiker erom vraagt.
- Spelregels (schade, rugzak, recepten, bouwen, honger, getij) horen in `kern/`, in gewone C++ met tests. In Unreal komt alleen de laag eromheen.
- Ontwerp het uiterlijk op middel (60 fps op een GTX 1660 Super of RTX 2060), zonder Lumen. Low moet 30 fps halen op een laptop met Intel-graphics, max 60 fps op een nieuwe pc. Blijf binnen het budget in `PRESTATIES.md`, hoofdstuk 3, en maak bij elk model meteen de lichte versie.
- Zoek eerst of iets al bestaat voordat je het maakt. De bronnen staan in `SURVIVALPLAN.md`, hoofdstuk 15.
- **Deze repo is openbaar.** Hier mag alleen eigen werk en materiaal met CC0, CC BY of MIT in. Niets van Fab, Megascans, Paragon, MetaHuman of Mixamo.

## Voor je pusht

1. Draai `test_boten.gd` en de tests van je eigen stap. Schrijf uitvoer naar een bestand in plaats van een pipe: bij een parse-fout blijft Godot anders hangen.
2. Vink je stap af in `STAPPENPLAN.md`.
3. Push naar `survival`, met een duidelijke Nederlandse commit-message. Is de branch intussen veranderd, doe dan eerst `git pull --rebase origin survival`.
