# Prestaties: van Caspers laptop tot een topcomputer

*Versie 2, 23 december 2026. Geldt voor alle sporen in [STAPPENPLAN.md](STAPPENPLAN.md).*

**De eis van Casper:** 60 beelden per seconde (fps) op max met een gloednieuwe pc, en op low nog speelbaar op een laptop zonder losse videokaart. En het moet mooi zijn zonder zwaar te zijn, zodat niet iedereen op low hoeft.

**Het antwoord:** dat kan waarschijnlijk, als we low vanaf dag één meebouwen. Op zijn laptop is 30 fps een reëel doel, op een lagere resolutie die wordt opgeschaald. 60 fps op die laptop beloof ik niet. Of 30 lukt, meten we met **de laptopproef**, voordat er een bos of een kaart gebouwd wordt.

**In de eerste maand gaat het om de mechanics.** Het beeld is dan eenvoudig, maar draait wel op low. Dit bestand is vooral voor daarna. De laptopproef doen we in week 1, in een eenvoudige vorm.

**Middel is het echte spel.** We ontwerpen het uiterlijk voor een gewone game-pc van een paar jaar oud. Hoog en max voegen daar iets aan toe, low haalt er iets af. Hoe het mooi blijft zonder zwaar te worden, staat in [hoofdstuk 5](#5-mooi-en-toch-licht).

## 1. Waar de ondergrens ligt

Caspers laptop: Intel Core Ultra 7 255U, 24 GB geheugen, geen losse videokaart.

| Wat | Gegeven | Wat het betekent |
|---|---|---|
| Processor | 12 kernen, waarvan 2 snelle | Goed genoeg |
| Grafische chip | Intel Graphics met 4 Xe-kernen, tot 2,1 GHz | **Hier zit de grens** |
| Techniek | DirectX 12 Ultimate | Alles van Unreal 5 kan erop starten. Dat zegt niets over de snelheid |
| Vermogen | 15 watt normaal, tot 57 watt even | De snelheid hangt sterk af van de koeling. Tussen laptops met deze chip zit veel verschil |

**Hoe snel is dat?** Ik vond geen metingen van Unreal 5-spellen op precies deze chip. Wel dit:

- Een desktopprocessor met ook 4 Xe-kernen scoort in een test iets boven een Steam Deck. Die processor haalt 34 fps in Shadow of the Tomb Raider op 1080p laag. Een laptop heeft minder stroom en is dus eerder iets langzamer.
- Op een Steam Deck haalt **Palworld** (samen overleven, Unreal 5) ongeveer 30 fps op laag, op 720p met opschalen. In grote bases zakt het naar 20 tot 25.
- Op dezelfde Steam Deck haalt **Enshrouded** (samen overleven, eigen engine) ongeveer 30 fps op de allerlaagste stand, op maar 832 bij 520 beeldpunten. In het bos zakt het eronder.
- De nieuwste **Assassin's Creed** (Black Flag Resynced) vraagt voor 30 fps op laag minstens een GTX 1660. Dat spel mikt dus niet op laptops zoals deze. **Onze low moet lager kunnen dan die van hen, en ziet er dus ook eenvoudiger uit.**

30 fps is dus haalbaar, maar alleen als we zuinig zijn met bos, licht en grote bases.

## 2. Vier standen

| | **Low** | **Middel** (het echte spel) | **Hoog** | **Max** |
|---|---|---|---|---|
| Meetcomputer | Caspers laptop | Pc met een GTX 1660 Super of RTX 2060 | Laptop met RTX 4060, of een pc met RTX 3060 | Gloednieuwe pc, RTX 5080 of beter |
| Doel | **30 fps** | **60 fps** | 60 fps | **60 fps** |
| Scherm | 1080p | 1080p | 1080p tot 1440p | 4K |
| Echt berekend op | 540p tot 720p | ongeveer 720p | ongeveer 800p tot 960p | ongeveer 1440p |

**Wie speelt op wat?** De RTX 3060 is de meest gebruikte videokaart bij spelers op Steam, met de RTX 4060 vlak erachter. Die zitten bij ons op hoog. Low is alleen voor computers zonder losse videokaart. Is zo'n computer nieuwer en sneller dan die van Casper, dan is middel op 30 fps het proberen waard.

Opschalen betekent: het spel tekent minder beeldpunten en maakt er slim een groter beeld van. Ook op max is dat nodig. Zelfs op de duurste videokaarten van nu halen nieuwe spellen 60 fps in 4K vaak alleen met opschalen.

### Wat gaat aan en uit

| Onderdeel | Low | Middel | Hoog | Max |
|---|---|---|---|---|
| **Licht dat weerkaatst** | Vast omgevingslicht per tijd van de dag | Zelfde, met zachte schaduw onder struiken en steigers | Lumen Lite | Lumen op zijn hoogst, met raytracing |
| **Schaduw** | Alleen van de zon, tot 40 m | Tot 80 m | Tot 150 m, ook van je eigen lantaarn | Overal, van elke lantaarn |
| **Detail van modellen (Nanite)** | Uit | Uit *(de proef beslist)* | Aan | Aan, volle detail |
| **Bomen** | Vol tot 25 m, daarna een plaatje van de boom | Vol tot 50 m, daarna het plaatje | Vol tot 120 m | Alles vol, bladeren bewegen los |
| **Riet en gras** | 40% van de sprieten | 70% | 100% | 100%, verder weg |
| **Water** | Kleur, golven en een vaste spiegeling van de lucht | Spiegelt ook wat in beeld is | Zelfde, met schuim | Spiegelt alles, met schuim en spetters |
| **Mist** | Eenvoudige laag | Lichtbundels, grof | Lichtbundels | Lichtbundels van elke lantaarn |
| **Mensen** | Eenvoudig haar, minder detail | Eenvoudig haar | Echt haar dichtbij | Echt haar |
| **Texturen** | Half | Vol | Vol | Vol |
| **Zeil** | Bolt en klappert, grof net | Zelfde | Fijn net | Fijn net |

### Wat op elke stand hetzelfde blijft

Anders is samen spelen niet eerlijk.

- **Evenveel vijanden**, met dezelfde aanvallen en dezelfde signalen.
- **Riet waarin je je kunt verstoppen**, staat er op low ook. Dat riet telt niet mee in de 40%.
- **Even ver kijken.** Je ziet een boot of een licht op elke stand op dezelfde afstand.
- **Dezelfde vaarphysics.** Die draait op de processor, niet op de videokaart.
- **Dezelfde kleuren, lucht en mist.** Die maken de sfeer en kosten bijna niets.

## 3. Het budget

Elk beeld mag maar zo lang duren. Wie iets toevoegt, blijft binnen zijn vak. Dit is mijn eerste verdeling. Na de laptopproef passen we hem aan.

| Videokaart, in milliseconden per beeld | **Low** (30 fps) | **Middel** (60 fps) | **Max** (60 fps) |
|---|---|---|---|
| Grond, gebouwen, boten | 6 | 3 | 2,5 |
| Bos en riet | 7 | 4 | 3 |
| Water | 3 | 1,5 | 1,5 |
| Licht en schaduw | 5 | 2,5 | 4,5 |
| Lucht, mist en effecten | 2 | 1,5 | 1 |
| Mensen en monsters | 2 | 1 | 1 |
| Opschalen en afwerking | 3 | 1,5 | 1,5 |
| **Samen** | **28** | **15** | **15** |
| Mag hooguit | 33,3 | 16,7 | 16,7 |

Elke kolom geldt voor de meetcomputer van die stand. 3 ms op een RTX 2060 is dus veel minder werk dan 3 ms op een RTX 5080.

De rest is speling, voor drukke momenten en een laptop die warm wordt.

**Processor op low:** hooguit 20 ms per beeld, waarvan 4 voor de boten en 4 voor vijanden.

**Geheugen op low:** hooguit 10 GB, want de grafische chip en Windows delen dezelfde 24 GB.

**De zwakste laptop is nooit de server.** Wie de server is, rekent ook alle vijanden en boten uit. Laat dat iemand met een game-pc doen.

## 4. De laptopproef

**Dit is de eerste echte beslissing van het project.** De proef komt meteen na het klaarzetten van Unreal, en vóór het bos, de kaart en de mooie spullen.

**Wie doet wat:** iemand met een goede videokaart bouwt de proef. Casper start hem op zijn laptop, zonder Unreal te installeren. Het is een gewoon programma.

**Wat erin zit.** Het hoeft niet mooi te zijn, wel even zwaar als het echte spel:

- een stuk oever van 100 bij 100 meter met 150 bomen en dicht riet
- water met golven, een lucht, mist en een laagstaande zon
- een lelievlet, 2 spelers en 5 vijanden die rondlopen
- een camera die vanzelf een vaste route aflegt, zodat elke meting hetzelfde is

**Vier varianten**, die het programma zelf achter elkaar afspeelt:

| Variant | Lumen | Nanite | Wat we willen weten |
|---|---|---|---|
| 1 | Uit | Uit | De ondergrens. Dit is de verwachte low, en de basis van middel |
| 2 | Uit | Aan | Kunnen we de eenvoudige modellen overslaan? Dat scheelt veel werk |
| 3 | Lite | Uit | Is mooi licht betaalbaar? Epic mikt met Lumen Lite op 60 fps op een Switch 2 |
| 4 | Lite | Aan | Alles van hoog, op lage resolutie |

Elke variant draait op 540p en op 720p, opgeschaald naar 1080p. Eerst aan de stroom, daarna op de accu. Na tien minuten nog een keer, want dan is de laptop warm. Het programma schrijft de cijfers in een bestand. Heeft iemand in het team een oudere videokaart, dan draait hij de proef daar ook. Dat is de meting voor middel.

**Wat we met de uitslag doen**

| Uitslag van de beste variant, warm en aan de stroom | Dan |
|---|---|
| Gemiddeld 35 fps of meer, zelden onder 25 | We bouwen verder. De snelste variant die goed oogt wordt low |
| 25 tot 35 fps | Low wordt eenvoudiger: 540p, minder bomen, kortere schaduw. Daarna opnieuw meten |
| Onder 25 fps, ook op 540p met alles uit | Stoppen en kiezen, samen met Casper |

**Als het niet lukt, zijn er drie uitwegen:**

1. **Meespelen via een andere pc.** Het spel draait bij een vriend met een sterke pc en komt als video naar de laptop. Dat werkt met gratis programma's zoals Steam Remote Play, en vraagt alleen goed internet.
2. **Een eenvoudigere tekenmanier van Unreal**, bedoeld voor telefoons en VR. Dan verliest low veel sfeer en is er dubbel werk aan materialen.
3. **De ondergrens omhoog**, naar een laptop met een losse videokaart.

Een andere engine is geen uitweg die ik aanraad: dan raak je de kant-en-klare Unreal-spullen kwijt waar het hele uiterlijk op rust.

## 5. Mooi en toch licht

### Welke games dit al goed doen

| Game | Hoe licht | Wat ze anders doen |
|---|---|---|
| **ARC Raiders** (Unreal 5, samen spelen) | Minimaal een GTX 1050 Ti. Op een Steam Deck 40 tot 50 fps op laag, op het scherm van 1280 bij 800 | Zij lieten juist de drie zwaarste nieuwe dingen van Unreal weg: Lumen, Nanite en de nieuwe schaduwen. Alles heeft een vast budget en ze meten voortdurend |
| **Kingdom Come: Deliverance 2** (grote bossen) | Gemiddeld 96 fps op 1080p hoog, zonder opschalen, op een gewone Intel-videokaart (Arc A770) | Geen raytracing. Spiegelingen en zachte schaduwen worden op een eenvoudigere manier berekend, en het oogt toch goed |
| **Valheim** (samen overleven) | Grove texturen en simpele modellen | Oogt toch sfeervol door zonlicht, mist, weer en een sterk landschap |

**De les: sfeer komt van licht, mist, kleur en compositie. Zwaar wordt het van losse details.** Dat komt ons goed uit. De Biesbosch is mist, tegenlicht en spiegelend water.

### Wat wij dus doen

1. **Zes vaste lichtstemmingen**: ochtendmist, helder, bewolkt, avondzon, maannacht en vloedstorm. Iemand kiest bij elke stemming met de hand de zon, de mist en de kleuren. Het spel loopt vloeiend van de een naar de ander. Dat kost bijna niets en ziet er op elke computer goed uit.
2. **Mist doet dubbel werk.** Hij maakt het mooi en verbergt wat ver weg eenvoudiger is.
3. **Verre bomen zijn plaatjes die van alle kanten kloppen.** In Unreal 5.9 zit daar een gereedschap voor, de Impostor Baker. Fortnite gebruikt deze plaatjes voor bomen als Nanite uitstaat.
4. **Een kleine doos met spullen, vaak gebruikt.** Voor de eerste kaart hooguit 5 bomen, 4 soorten riet en struiken, 6 grondsoorten en één set planken en palen. Draaien, schalen en een andere kleur geven genoeg variatie.
5. **Weinig verschillende materialen.** Eén materiaal voor alles van hout, één voor alles van steen, één voor alle planten. Nat, modderig en bemost zijn standen van datzelfde materiaal.
6. **Mooi waar je kijkt.** Je eigen boot, je handen, je wapen en je kampvuur krijgen het meeste detail. De overkant niet.
7. **Kleine kreken helpen.** Je kijkt zelden ver. Wat achter een bocht ligt, hoeft niet getekend.

**Wat we niet doen:** de lichttechniek van ARC Raiders overnemen (RTXGI). Zij hebben er een eigen versie van Unreal voor. De losse plugin krijgt voor nieuwe versies alleen nog reparaties van hobbyisten, en daar zitten nog fouten in.

### Scheelt dit ook werk om het spel te maken?

| | Scheelt het? |
|---|---|
| Kleine doos met spullen | **Ja, het meest.** Minder zoeken, minder ombouwen en minder bestanden |
| Weinig materialen | **Ja.** Unreal hoeft minder voor te bereiden, dus openen en bouwen gaat sneller |
| Vaste lichtstemmingen | **Ja.** Zes keer goed kiezen in plaats van overal lampen bijstellen |
| Zonder Nanite op low en middel | **Nee, dat kost iets.** Elk model heeft dan eenvoudigere versies nodig. Unreal maakt die grotendeels zelf, maar je moet ze nakijken |

Slaagt variant 2 van de laptopproef, dan mag Nanite overal aan en vervalt dat laatste werk ook.

### Zo houden we het snel

1. **Elk model en elke boom krijgt meteen een eenvoudige versie.** Achteraf maken is veel meer werk.
2. **Eerst goed op middel, dan pas extra's voor hoog en max.** Is iets alleen mooi met Lumen aan, dan is het nog niet af.
3. **Elke week meten** op Caspers laptop, op een gewone game-pc en op de snelste pc, met dezelfde vaste cameraroute.
4. **Is een onderdeel over zijn budget, dan wordt het eerst lichter** voordat er iets nieuws bij komt.
5. **Bases hebben een grens.** Palworld laat zien dat grote bases het eerst traag worden. We tellen bouwdelen en laten zien hoe vol je zit.
6. **Het spel kiest zelf een stand** bij de eerste start, zoals het vletspel nu al doet.

## 6. Twee dingen over Caspers laptop

- **Het spel spelen: ja, als de proef goed uitpakt. Het spel bouwen in Unreal: niet prettig.** Epic raadt voor de Unreal-editor 32 GB geheugen en een videokaart met 8 GB aan. Casper kan wel de vechtregels, tabellen, teksten en physics-kern doen, en is de vaste tester van low.
- **Kijk of het geheugen in twee stukken zit.** De grafische chip gebruikt het gewone geheugen. Zit alles in één stuk, dan is hij een stuk langzamer. Je ziet het in Taakbeheer, Prestaties, Geheugen, bij "Gebruikte sleuven".

**Nu al een eerste idee?** Start het vletspel op Laag en zet de FPS-teller aan (Instellingen, Beeld). Op een oudere ingebouwde Intel-chip haalde dat 42 tot 51 fps op 720p, zonder de zeilphysics mee te rekenen.

## 7. Gelezen bronnen

Geraadpleegd op 23 december 2026.

- [Intel: Core Ultra 7 255U](https://www.intel.com/content/www/us/en/products/sku/241860/intel-core-ultra-7-processor-255u-12m-cache-up-to-5-20-ghz/specifications.html) en [Notebookcheck: de grafische chip met 4 kernen](https://www.notebookcheck.net/Intel-Graphics-4-Cores-iGPU-Arc-Benchmarks-and-Specs.782932.0.html)
- [Notebookcheck: grote verschillen tussen laptops met de 255U](https://www.notebookcheck.pl/Core-Ultra-7-255U-moze-dzialac-znacznie-wolniej-niz-Core-Ultra-7-155U-w-zaleznosci-od-laptopa.1163625.0.html)
- [Club386](https://www.club386.com/?p=140993) en [Wccftech](https://wccftech.com/intel-core-ultra-250k-plus-4-igpu-cores-faster-vs-steam-deck-can-play-games-at-1080p/): metingen aan 4 Xe-kernen in een desktop
- Steam Deck: [Palworld](https://www.switchbladegaming.com/game-settings/palworld-steam-deck-settings-2026/) en [Enshrouded](https://steamdeckhq.com/game-reviews/steam-deck/enshrouded-early-access/)
- ARC Raiders: [zonder Lumen, Nanite en de nieuwe schaduwen](https://tech4gamers.com/arc-raiders-unreal-engine-5-optimization/), [systeemeisen en populaire videokaarten](https://www.pcgamer.com/hardware/arc-raiders-and-battlefield-6-prove-that-great-performance-and-low-system-requirements-are-king-for-multiplayer-pc-games-in-2025/), [Steam Deck](https://www.pcgamesn.com/arc-raiders/best-settings-for-pc-steam-deck) en [de makers over hun werkwijze](https://www.unrealengine.com/en-US/developer-interviews/embark-studios-build-the-award-winning-arc-raiders-with-unreal-engine)
- [Kingdom Come: Deliverance 2 zonder de nieuwste techniek](https://pcgamer.com/hardware/kingdom-come-deliverance-2-is-proof-if-any-was-ever-needed-that-you-dont-need-the-latest-graphics-technology-to-have-a-great-looking-game-that-also-runs-well)
- [Waarom Valheim er goed uitziet met simpele modellen](https://screenrant.com/valheim-good-graphics-lighting-low-resolution-textures/) en [sfeer maken met weinig middelen](https://unity.com/blog/how-to-create-atmospheric-environments-on-a-budget)
- [Impostor Baker in Unreal 5.9](https://dev.epicgames.com/documentation/en-us/unreal-engine/impostor-baker-plugin-in-unreal-engine) en [de stand van RTXGI voor nieuwe versies van Unreal](https://forums.unrealengine.com/t/trying-to-bring-rtxgi-to-5-7/2673996)
- [Systeemeisen van Black Flag Resynced](https://www.tweaktown.com/news/111247/ubisoft-confirms-pc-requirements-for-assassins-creed-black-flag-resynced/index.html)
- [4K en 60 fps op een RTX 5090, alleen met opschalen](https://en.gamegpu.com/news/igry/tolko-dlss-pozvolil-rtx-5090-i-rtx-4090-dostich-60-fps-v-4k-v-the-blood-of-dawnwalker) (alleen de kop gelezen)
- Epic: [Lumen en Lumen Lite](https://dev.epicgames.com/documentation/unreal-engine/lumen-performance-guide-for-unreal-engine), [schaalbare instellingen](https://dev.epicgames.com/documentation/unreal-engine/scalability-reference-for-unreal-engine), [Nanite Foliage](https://dev.epicgames.com/documentation/en-us/unreal-engine/nanite-foliage) en [wat werkt op welke tekenmanier](https://dev.epicgames.com/documentation/en-us/unreal-engine/supported-features-by-rendering-path-for-desktop-with-unreal-engine)
- [Intel: Unreal Engine 5 sneller maken op Intel-chips](https://www.intel.com/content/www/us/en/developer/articles/technical/unreal-engine-optimization-chapter-2.html)
- Meting van het vletspel op een ingebouwde Intel-chip: `UPDATES.md` op `main`

**Niet zeker:** alle budgetten, afstanden en percentages in dit bestand zijn mijn beginwaarden. Dat geldt ook voor welke videokaart bij welke stand hoort. Er is nog niets gemeten in Unreal.
