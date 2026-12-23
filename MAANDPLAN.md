# Maandplan: twee Claude-accounts, vier weken

*Versie 1, 23 december 2026. Dit bestand bepaalt de volgorde en wat er wel en niet in komt. De stappen zelf (A1, B2, C3) staan in [STAPPENPLAN.md](STAPPENPLAN.md).*

**De vraag van Casper:** richt het plan zo in dat twee Claude-accounts binnen een maand het grootste deel van het spel af kunnen krijgen.

**Het antwoord:** in vier weken kan er een kleine, complete survivalgame staan. Je vaart, hakt, bouwt, overleeft de nacht en verslaat samen een baas, op één kaart. **Dat is het grootste deel van hoe het spel speelt, niet het grootste deel van alles in het grote plan.** De hele Biesbosch, het verhaal en de meeste monsters komen daarna. Die passen niet in een maand.

## Inhoud

1. [Waarom dit kan, en waar het vastloopt](#1-waarom-dit-kan-en-waar-het-vastloopt)
2. [Wat er na een maand is](#2-wat-er-na-een-maand-is)
3. [Wie doet wat](#3-wie-doet-wat)
4. [De vier weken](#4-de-vier-weken)
5. [Loopt het uit? Dit valt als eerste af](#5-loopt-het-uit-dit-valt-als-eerste-af)
6. [Zuinig met de accounts](#6-zuinig-met-de-accounts)
7. [Wat jullie zelf moeten doen](#7-wat-jullie-zelf-moeten-doen)
8. [Bronnen](#8-bronnen)

## 1. Waarom dit kan, en waar het vastloopt

| | Wat we weten | Wat het betekent |
|---|---|---|
| **Code gaat heel snel** | Het vletspel groeide met Claude in 5 dagen van niets naar ruim 77.000 regels, in 409 stappen. Daar werkten wel meer mensen aan dan twee | Spelregels, vaarphysics en tabellen zijn niet het probleem |
| **Werken in Unreal gaat langzaam** | Bij een test in juli 2026 duurde een opdracht aan Claude in Unreal meestal 5 tot 10 minuten. Een kamer bouwen lukte, een besturing aanpassen niet. De proef kostte 15% van het weektegoed | Zo weinig mogelijk ín Unreal doen, zo veel mogelijk als tekst |
| **Gevoel kan Claude niet testen** | Of een klap lekker is, merk je alleen met de muis in je hand | **Jullie speeltijd is de grens**, niet het aantal accounts |
| **Vergelijk** | Night of the Dead, een survivalgame in Unreal van twee mensen met gekochte spullen, kostte volgens de makers bijna twee jaar. Dat was zonder Claude | Een maand is krap. Daarom kiezen we hard |

Twee keuzes volgen hieruit:

1. **Spelregels in gewone C++ in de map `kern/`, net als de vaarphysics.** Denk aan schade, rugzak, recepten, honger, eb en vloed, en of een hut blijft staan. Dat is tekst, het is te testen zonder Unreal, en twee mensen kunnen het samenvoegen. In Unreal komt alleen een dunne laag eromheen. Het Gameplay Ability System van Unreal start de acties en stuurt ze naar de andere spelers, de berekening komt uit `kern/`.
2. **Bomen en riet zet een script neer**, niet een PCG-schema. In de test van juli kreeg Claude zo'n schema niet zelf gebouwd. Een script met regels als "riet staat tot een halve meter boven het water" kan hij wel schrijven.

## 2. Wat er na een maand is

| Onderdeel | **Zit erin** | Komt later |
|---|---|---|
| **Kaart** | Eén stuk van ongeveer 1 bij 1 km: een kreek, twee eilanden, een griend en een oude keet. Van de ene naar de andere kant zeilen duurt met een gewone bries ongeveer 10 minuten | De hele kaart van 2,4 bij 2,4 km |
| **Boten** | De lelievlet: zeilen, roeien, aanleggen, samen aan boord. De lelieschouw als er tijd over is | De Avontuur als varende basis. Hij ligt wel al vast in de modder, als eindpunt van de kaart |
| **Vechten** | Zwaard, bijl, speer en boog. Blokken, pareren, ontwijken, elkaar overeind helpen | Pikhaak, schild, vuurpot, vechten vanaf de boot |
| **Vijanden** | Verdronkene, Slijker en één baas: de Bullebak | Alle andere monsters |
| **Vaardigheden** | Twee takken met elk drie acties: Zwaardvechter en Boogschutter | Sluiper, Schipper, Griendwerker en de insignes |
| **Overleven** | Hout, riet en klei, een rugzak, 20 recepten, eten, warmte en een kampvuur | Ziektes, seizoenen, akkers |
| **Bouwen** | 12 bouwdelen op palen: vloer, muur, dak, deur, trap, steiger, kist, bed, vuur, hok, hek en lantaarn | Grote bases, vallen, versieringen |
| **Dieren** | Kippen die eieren leggen | Varkens, vissen, een hond |
| **NPC's** | Eén persoon in de keet, die je drie opdrachten geeft in tekst | Andere plekken, gesproken tekst, het verhaal |
| **Wereld** | Eb en vloed, dag en nacht, drie van de zes lichtstemmingen | Storm, stroming, droogvallen |
| **Samen** | 2 tot 4 spelers, een van jullie is de server. De wereld wordt opgeslagen | 8 spelers, een losse server |
| **Beeld** | Middel af. Low speelbaar. Hoog is middel met Lumen Lite erbij | Max op 4K, echt haar, eigen gezichten |

**Afgemeten aan het grote plan** is dat fase 1 zonder de grote boten, het grootste deel van fase 2 en een stukje van fase 3. Er zijn [zeven fases](SURVIVALPLAN.md#16-bouwvolgorde).

## 3. Wie doet wat

De verdeling is **per pc**, niet per onderwerp. Zo hebben de twee accounts bijna nooit hetzelfde bestand nodig.

| | **Account 1: Unreal** | **Account 2: regels** |
|---|---|---|
| Werkt op | De pc met de beste videokaart, met Unreal open | Elke computer, ook Caspers laptop, of in de cloud |
| Maakt | Wereld, licht, figuren, bewegingen, geluid, menu's. Sluit de regels aan op wat je ziet | Vaarphysics, vechtregels, rugzak, recepten, bouwen, honger, eb en vloed, opslaan, kaartscripts, teksten |
| Levert | Een spel dat elke avond opstart | Code met groene tests, en tabellen |
| Raakt nooit aan | `kern/` | `.uasset` en `.umap` |
| Uit het stappenplan | A1 tot A7, A12, B2, B3, B6, C5 tot C9 | B1, C1 tot C3, en de regels en tabellen onder A4, A8, A9, A11 en B5 |

**Mijn voorstel:** Casper neemt account 2 en beslist over het gevoel. Wie de snelste pc heeft, neemt account 1.

**Een derde persoon zonder account** is heel welkom: spullen uitzoeken op Fab, geluid opnemen, en vooral elke avond spelen en opschrijven wat er niet klopt.

**Zo sluiten de twee op elkaar aan.** Aan het begin van elke week spreken jullie af welke regels Unreal gaat vragen, bijvoorbeeld "hoeveel schade doet deze klap" en "mag deze plank hier". Account 2 levert eerst een leeg antwoord dat altijd hetzelfde zegt, zodat account 1 meteen door kan. Het echte antwoord komt later die week.

## 4. De vier weken

Dag 1 is de dag waarop de Unreal-pc klaarstaat, niet vandaag. Elke week eindigt met een speelavond en een keuze.

### Week 1: is het leuk en haalbaar?

| Account 1: Unreal | Account 2: regels |
|---|---|
| Klaarzetten (stap 0) en de laptopproef (P1) | IJkbanen (C1), romp en water in de kern (C2) |
| Figuur dat goed loopt, slaan, blokken en pareren (A1 tot A5) | Vechtregels en alle getallen als code met tests (A4) |
| De Verdronkene, in een grijze hal (A6) | Het script dat de echte Biesbosch ophaalt (B1) |

**Speelavond 1: de vechtavond.** Casper beslist of het vechten goed voelt. De cijfers van de laptopproef liggen er. *Voelt het vechten niet goed, dan gaat week 2 daaraan op en vervalt de baas in week 4.*

### Week 2: de kreek en de boot

| Account 1: Unreal | Account 2: regels |
|---|---|
| Eén hoekje zo mooi mogelijk op middel (B2), daarna de kaart in Unreal (B3) | Zeil, zwaard en roer in de kern (C3) |
| De boot drijft, vaart en is te zien (C5 tot C7) | Eb en vloed (B5), en het script voor bomen en riet |
| Met z'n tweeën in dezelfde wereld (A7) | Rugzak, recepten, honger en warmte |

**Speelavond 2: varen en vechten in de kreek.** Dit is de belangrijkste avond. *Haalt low geen 25 fps, dan kiezen jullie een uitweg uit [PRESTATIES.md](PRESTATIES.md#4-de-laptopproef) voordat er iets bij komt.*

### Week 3: overleven en bouwen

| Account 1: Unreal | Account 2: regels |
|---|---|
| Hakken, oprapen, vuur maken, de rugzak in beeld | Bouwregels: wat past waar en wat blijft staan |
| Bouwdelen neerzetten, met een voorbeeld in groen of rood | De wereld opslaan en weer laden |
| Lopen aan dek en samen varen (C8, C9). Dag en nacht (B6) | Gedrag van de Slijker en groepen vijanden (A8), en van kippen |

**Speelavond 3: de eerste nacht.** Jullie bouwen een hut en overleven een nacht. *Wat dan niet werkt, gaat in week 4 voor op alles wat nieuw is.*

### Week 4: afmaken

| Account 1: Unreal | Account 2: regels |
|---|---|
| De boog, de keet met één persoon, de Bullebak (A9, B8, A12) | Zes vaardigheden (A11), drie opdrachten, de baasregels |
| Geluid, menu, instellingen voor low, middel en hoog | Getallen bijstellen na elke speelavond |
| **Dag 25 en later: niets nieuws meer**, alleen repareren | **Dag 25 en later: niets nieuws meer**, alleen repareren |

**Speelavond 4: het hele rondje.** Aankomen, hut bouwen, nacht overleven, naar de keet varen, de Bullebak verslaan. Daarna kiezen jullie wat maand 2 wordt.

## 5. Loopt het uit? Dit valt als eerste af

Van boven naar beneden schrappen. De eerste vier mis je nauwelijks.

1. De lelieschouw
2. Kippen
3. De drie opdrachten: de persoon in de keet zegt dan alleen iets
4. De speer
5. Hoog: iedereen speelt dan op middel of low
6. Vaardigheden: van zes naar twee
7. De Bullebak: een sterke Verdronkene wordt de baas

**Dit schrappen we nooit:** samen spelen, varen met de echte physics, pareren, een hut bouwen en opslaan. Zonder die vijf is het een ander spel.

## 6. Zuinig met de accounts

Claude heeft een tegoed per week. Werken in Unreal kost er veel van, want Claude leest dan steeds de toestand van het project en maakt schermfoto's.

1. **Eerst zelf klikken wat je in een minuut kunt.** Een lamp verschuiven doe je sneller met de hand.
2. **Eén kleine opdracht per keer**, met een duidelijk einde. "Laat de deur opengaan met E" werkt. "Maak de keet af" niet.
3. **Een nieuwe sessie per stap.** Een lange chat wordt duur en vergeetachtig.
4. **Gewoon werk op medium.** Hoger alleen voor de vaarphysics en voor fouten waar je niet uitkomt.
5. **Eerst kopen of downloaden, dan pas maken.** Zie [hoofdstuk 15 van het grote plan](SURVIVALPLAN.md#15-kant-en-klare-spullen).
6. **Elke avond in Git.** Unreal MCP is experimenteel. Gaat er iets stuk, dan ga je een dag terug en niet een week.

Hoe ver het weektegoed reikt, hangt af van jullie abonnement. Na week 1 weten we hoeveel een stap echt kost. Dan passen we de lijst in hoofdstuk 2 aan.

## 7. Wat jullie zelf moeten doen

Dit kan Claude niet voor jullie doen, en het bepaalt of de maand lukt.

| Wat | Hoeveel *(schatting)* |
|---|---|
| Account 1: opdrachten geven, kijken en bijsturen in Unreal | 2 uur per dag |
| Account 2: opdrachten geven en uitkomsten bekijken | 1 uur per dag |
| Samen spelen en opschrijven wat er niet klopt | 1 avond per week |
| Casper: beslissen over gevoel en uiterlijk | Binnen een dag, anders staat het werk stil |

Hebben jullie minder tijd, dan wordt het geen slechter spel, maar duurt het langer. **Schrap dan niet de speelavonden.**

## 8. Bronnen

Geraadpleegd op 23 december 2026.

- De groei van het vletspel: geteld in de Git-geschiedenis van `main`, 19 tot en met 23 december 2026
- [Puget Systems: Claude laten werken in Unreal, juli 2026](https://www.pugetsystems.com/blog/2026/07/09/unreal-engine-mcp-hands-on-testing-ai-inside-the-editor/)
- [Epic: een team van twee maakt Night of the Dead](https://www.unrealengine.com/developer-interviews/learn-how-a-team-of-two-are-developing-indie-sensation-night-of-the-dead)
- [Epic: van ontwerp naar prototype met Claude Code in Unreal 5.9](https://forums.unrealengine.com/t/community-tutorial-claude-code-unreal-engine-5-9-from-gdd-to-prototype-with-an-ai-agent/2885611)

**Niet zeker:** de weekindeling en de uren zijn mijn schatting. Er is nog niets in Unreal gebouwd. Speelavond 1 is het eerste moment waarop we echt weten hoe snel het gaat.
