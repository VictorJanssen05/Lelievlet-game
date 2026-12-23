# Maandplan: drie Pro-accounts, vier weken

*Versie 2, 23 december 2026. Dit bestand bepaalt de volgorde en wat er wel en niet in komt. De stappen (A1, B2, C3) staan in [STAPPENPLAN.md](STAPPENPLAN.md). Wijkt een ander bestand af, dan geldt dit bestand.*

**De vraag van Casper:** met drie Claude Pro-accounts van 20 euro in een maand de basis van het spel neerzetten. De belangrijkste mechanics werken, mooi maken komt later.

**Het antwoord:** dat is een haalbaar doel, als we zo veel mogelijk hergebruiken en streng kiezen. **Eerst piraten, dan de rest.** Zeker weten doe ik het pas na week 1. Niemand publiceert hoeveel werk er precies in een Pro-account past.

## Inhoud

1. [Wat er na een maand werkt](#1-wat-er-na-een-maand-werkt)
2. [Veel spel met weinig tokens](#2-veel-spel-met-weinig-tokens)
3. [Wat we hergebruiken](#3-wat-we-hergebruiken)
4. [Wie doet wat](#4-wie-doet-wat)
5. [De vier weken](#5-de-vier-weken)
6. [Loopt het uit? Dit valt als eerste af](#6-loopt-het-uit-dit-valt-als-eerste-af)
7. [Zo ga je om met een Pro-account](#7-zo-ga-je-om-met-een-pro-account)
8. [Bronnen](#8-bronnen)

## 1. Wat er na een maand werkt

Alles is eenvoudig, maar je kunt het hele rondje spelen: varen, vechten, buit pakken, bouwen, sterker worden, en weer uitvaren.

| Mechanic | **Zit erin** | Komt later |
|---|---|---|
| **Zeilen** | De lelievlet met lichte vaarphysics, samen aan boord | De volledige physics, de schouw en de Avontuur |
| **Zeegevecht** | Slingshot en kanon, gaten, hozen, dichten, enteren | Schroot, netten, brandend zeil, platen |
| **Piraten** | Eén soort vlet van de computer die je de pas afsnijdt en entert | Drie soorten, de Kapitein |
| **Vechten** | Zwaard en boog. Licht, zwaar, blokken, pareren, snel ontwijken | Bijl, speer, schild |
| **Tegen elkaar** | Iedereen buiten je bemanning, overal op de kaart | |
| **Doodgaan** | Je spullen vallen in een ton of zak die iedereen kan pakken | |
| **Kisten** | 24 kisten op wisselende plekken, in drie soorten, met wapens, een boog, eten en materiaal | Kisten die drijven, schatkaarten |
| **Buit van vijanden** | Iedereen die je verslaat laat een zak vallen. Hoger level, betere buit | Zeldzame wapens met een eigen kunstje |
| **Munten en de werf** | Eén werf met één menu: wapens kopen, verkopen en slopen, en je boot ombouwen met slingshot, kanon, kist of borstwering. Een stevige vlet te koop | Piratenvlet, lelieschouw, platen, een ruilscherm. Ruilen kan al door iets neer te leggen |
| **Skilltree** | Twee takken met elk vier vakjes: twee nieuwe acties en twee sterkere aanvallen. Tien levels | De andere drie takken |
| **Honger** | Eén balk. Vis en bessen, een kampvuur | Akkers, dieren, recepten |
| **Basis** | 6 bouwdelen: vloer, muur, deur, trap, kist en steiger. Zelf je plek kiezen | Verdediging, verbeteren, dieren |
| **Wereld** | Eén kaart van 1 bij 1 km met een rustig, een gevaarlijk en een heel gevaarlijk gebied | De echte Biesbosch op 2,4 km, eb en vloed |
| **Vijanden op land** | Eén mensachtig monster in drie sterktes, plus één eindbaas in het donkere bos | De monsters uit de volksverhalen |
| **Samen** | 2 tot 6 spelers op één kaart, één pc is de server. De wereld wordt opgeslagen | Een server die altijd aanstaat |
| **Beeld** | Eenvoudig, met gratis bomen en gewoon licht. Draait op low | Alles uit [PRESTATIES.md](PRESTATIES.md) over mooi |

**Zelf wapens maken zit er nog niet in.** In de eerste maand vind je ze in kisten of pak je ze af. Dat scheelt een heel systeem met werkbanken en recepten.

**De slimste besparing zit in de figuren.** Spelers, piraten, monsters en de eindbaas hebben allemaal hetzelfde mensenskelet. Eén keer zwaardvechten maken is dan vier keer klaar.

**De lijst is nu vol.** Komt er iets bij in de eerste maand, dan gaat er iets anders uit. Nieuwe ideeën zijn welkom: die zetten we in de rechterkolom.

## 2. Veel spel met weinig tokens

| | Wat we doen | Waarom |
|---|---|---|
| 1 | **Beginnen met iets dat al werkt.** Zie hoofdstuk 3 | Wat je niet laat maken, kost niets |
| 2 | **De lichte vaarphysics eerst.** Ongeveer 1.000 regels in plaats van 4.800. De computervletten in het vletspel varen er al mee, en er zijn controlewaarden bij | Dit scheelt het grootste stuk vertaalwerk |
| 3 | **Eén skelet, veel figuren.** Een piraat is een speler met andere kleren en een ander brein | Geen nieuwe bewegingen per vijand |
| 4 | **Getallen en teksten in tabellen.** Een sterker monster is een nieuwe regel, geen nieuwe code | Dat typ je zelf |
| 5 | **Regels als tekst, zonder Unreal.** Schade, buit, honger en skilltree staan in C++ in `kern/`, met tests | Claude ziet zelf of het klopt, zonder schermfoto's |
| 6 | **Zelf doen wat klikken is.** Bomen neerzetten, licht kiezen, een model importeren | Een test in Unreal kostte per opdracht 5 tot 10 minuten en samen 15% van een weektegoed |
| 7 | **Kleur en vorm later.** Grijze blokken zijn genoeg om te weten of iets leuk is | Mooi maken wat je daarna weggooit, is dubbel duur |

## 3. Wat we hergebruiken

| Voor | Gebruik | Kosten en licentie | Let op |
|---|---|---|---|
| **Vaarphysics, computerstuurman, hozen, slepen** | Ons eigen vletspel | Van ons | Staat op deze branch |
| **Lopen, slaan, levensbalk, tegenstanders** | De Combat-variant in Unreal | Gratis, zit erin | Startpunt. Niet gemaakt voor meer spelers |
| **Klappen raken** | [MeleeTrace](https://github.com/rlewicki/MeleeTrace) | MIT | Eerst proberen in 5.9 |
| **"Om de beurt" aanvallen** | [UnrealAITokenSystem](https://github.com/Lim-Young/UnrealAITokenSystem) | MIT | Eerst proberen in 5.9 |
| **Vaardigheden en schade over internet** | Gameplay Ability System, met [Narxim-GAS-Example](https://github.com/Narxim/Narxim-GAS-Example) als voorbeeld | In Unreal, voorbeeld is MIT | |
| **Bewegingen** | Game Animation Sample, Paragon, Mixamo | Gratis | Alleen in de besloten repo |
| **Rugzak en bouwen over internet** | [Hearthwake](https://github.com/aymank2020/hearthwake), samen overleven in C++ voor Unreal 5.8 | **Licentie nog nakijken.** Ik kon de pagina niet openen | Past op papier het best. Geen licentie betekent: alleen kijken |
| **Opslaan, tegenstanders, samen spelen** | [Action Roguelike](https://tomlooman.com/unreal-engine-sample-game-action-roguelike) in C++ | Open source, licentie nakijken | Om van te leren |

**Wil je geld uitgeven?** Dan levert één goed pakket waarschijnlijk meer op dan een extra account:

- [CoopKit Combat](https://www.fab.com/listings/7b23bbe4-99a5-432b-ab2f-19ab116e2792): slaan, blokken, pareren en ontwijken over internet, voor Unreal 5.4 tot en met 5.9. Er zitten geen bewegingen bij, en het is gemaakt voor samen tegen monsters. Er zijn nog geen beoordelingen.
- [Easy Building System](https://www.fab.com/listings/b2c5a428-e9af-4c6a-9daf-d10b8b04bddf): bouwen, hakken, repareren en opslaan.

De prijzen kon ik niet zien. **Neem hooguit één groot pakket.** Twee pakketten aan elkaar knopen kost meer dan ze opleveren.

**De regel:** kijk eerst een kwartier of het al bestaat. Kies dan één ding en blijf erbij.

## 4. Wie doet wat

Drie mensen, ieder met een eigen account.

| | **1. Unreal** | **2. Boten** | **3. Spelregels** |
|---|---|---|---|
| Werkt op | De pc met de beste videokaart | Elke pc, of in de cloud | Elke pc, of in de cloud |
| Maakt | Kaart, figuren, bewegingen, menu's, geluid. Sluit alles aan | Vaarphysics, gaten, kanon, enterhaak, piratenstuurman | Vechtregels, buit, skilltree, honger, bouwen, opslaan |
| Raakt nooit aan | `kern/` | `.uasset` en `.umap` | `.uasset` en `.umap` |
| Tegoed gaat op aan | Unreal bedienen. **Dit account is het eerst leeg** | Physics vertalen | Tests en regels |

**Casper past bij 2 of 3.** Dat kan op zijn laptop. Hij beslist ook over het gevoel.

Omdat account 1 het eerst leeg is, schrijven 2 en 3 ook de C++ die in Unreal hun eigen deel aansluit. Persoon 1 bouwt, klikt en test. Heeft nog iemand een goede pc, laat die dan ook Unreal openen in een eigen map.

## 5. De vier weken

Dag 1 is de dag waarop de Unreal-pc klaarstaat. Elke week eindigt met samen spelen.

| | **1. Unreal** | **2. Boten** | **3. Spelregels** | **Samen spelen** |
|---|---|---|---|---|
| **Week 1: vechten** | Klaarzetten. Figuur dat loopt, slaat, blokt en ontwijkt. Eenvoudige laptopproef | Lichte vaarphysics in C++, gelijk aan de controlewaarden | Vechtregels, schade tussen spelers, buit in een zak | Zwaardvechten in een grijze hal. *Voelt het vlot genoeg?* |
| **Week 2: twee boten** | Twee pc's in dezelfde wereld. De vlet in beeld, lopen aan dek | Boot in Unreal, gaten, hozen, het kanon | Skilltree, levels, gedrag van een vijand, buit per level | **Twee vletten schieten elkaar lek.** *De belangrijkste avond* |
| **Week 3: piraten** | De kaart met drie gebieden. Enteren in beeld | Piratenstuurman, enterhaak, slingshot | Kisten, bouwen, honger, opslaan | Een piraat enteren en met de buit naar huis |
| **Week 4: het rondje** | Bouwen, rugzak en het menu van de werf in beeld, eindbaas, geluid | Haperingen op internet, verbeteringen op de boot, snelheid op low | Munten, kopen, verkopen en slopen. Getallen bijstellen | Een hele avond tegen elkaar |

**Vanaf dag 25 komt er niets nieuws bij.** Alleen nog repareren.

**Na week 1 kijken we naar twee getallen:** hoeveel tegoed kostte een stap, en hoeveel fps haalt Caspers laptop. Valt dat tegen, dan gaan we meteen naar hoofdstuk 6. Niet wachten tot week 4.

**Werkt vechten op een varende boot in week 2 niet soepel?** Dan liggen de boten tijdens het enteren stil aan elkaar vast. Dat is minder mooi, maar het spel blijft staan.

## 6. Loopt het uit? Dit valt als eerste af

1. De steiger en de trap als bouwdeel
2. Honger, en drie soorten kisten: dan is er één soort
3. Slopen en de stevige vlet: de werf koopt, verkoopt en zet je kanon erop
4. De eindbaas: een sterk monster met meer leven
5. De slingshot
6. De boog
7. Zelf bouwen: je krijgt een vaste hut met een kist

**Dit schrappen we nooit:** zeilen, kanon, enteren, zwaardvechten, tegen elkaar en buit. Dat is het spel.

## 7. Zo ga je om met een Pro-account

Een Pro-account heeft een grens per vijf uur en een grens per week. Hoe groot die zijn, maakt Anthropic niet bekend. **Alles telt mee, ook gewone gesprekken en deze projectchat.**

1. **Kijk elke dag met `/usage`** hoeveel er over is, en wat het meeste kostte.
2. **Nieuwe taak, nieuwe sessie: `/clear`.** Claude leest bij elk bericht het hele gesprek opnieuw. Een lange chat wordt dus steeds duurder.
3. **Kies model en effort aan het begin.** Wissel je halverwege, dan wordt alles opnieuw ingelezen.
4. **Sonnet voor kleine, duidelijke klussen. Opus voor lastige dingen**, zoals physics en internet. Medium is meestal genoeg. Fable zit niet in Pro.
5. **Noem het bestand en het einddoel.** "Laat in `Kanon.cpp` de kogel zakken door zwaartekracht, test: 1,6 m na 40 m" is veel goedkoper dan "maak het kanon beter".
6. **Laat eerst een plan maken** bij iets groots. Een verkeerd begin is het duurste wat er is.
7. **Twee keer mis? Stop.** Druk op Escape, ga terug en vraag het anders.
8. **Laat tests alleen fouten tonen.** Lange uitvoer blijft de hele sessie meetellen.
9. **Zet Unreal MCP uit** als je het niet gebruikt.
10. **Is je tegoed op?** Dan zoek je spullen uit, zet je bomen neer, vul je tabellen in of speel je. Zet extra betaald tegoed uit bij Settings, Usage, als je niet boven de 20 euro wilt komen.

**Jullie eigen tijd** *(schatting)*: ongeveer 1 tot 2 uur per persoon per dag, en één avond per week samen.

## 8. Bronnen

Geraadpleegd op 23 december 2026.

- Claude Code: [zuinig werken](https://code.claude.com/docs/en/costs), [meer uit een sessie halen](https://claude.com/blog/maximizing-the-value-of-your-claude-code-sessions) en [de grenzen van Pro](https://support.claude.com/en/articles/11145838-use-claude-code-with-your-pro-or-max-plan.md)
- [Wat er wel en niet in Pro zit](https://voyager.so/blog/claude-usage-limits), 10 december 2026
- [Claude laten werken in Unreal, een test van Puget Systems](https://www.pugetsystems.com/blog/2026/07/09/unreal-engine-mcp-hands-on-testing-ai-inside-the-editor/), op een ander abonnement
- [Lijst met gratis onderdelen voor Unreal 5](https://github.com/TimothyVang/awesome-unreal-templates-blueprints), met licenties
- [De makers van Blazing Sails](https://www.unrealengine.com/developer-interviews/a-family-bands-together-to-develop-pirate-battle-royale-game-blazing-sails), een piratenspel van vier mensen. Alleen hun eerste proefversie kostte al een half jaar

**Niet zeker:** de weekindeling is mijn schatting. Er is nog niets in Unreal gebouwd, en geen van de pakketten uit hoofdstuk 3 is al geprobeerd.
