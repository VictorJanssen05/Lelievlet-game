# Plan: survivalgame in de Biesbosch

*Werktitel: **Zwart Water**. Versie 2, 23 december 2026. Voor Casper, geschreven door Claude.*

Dit is het plan voor een tweede game, los van het vletspel. **Een piratengame in lelievletten.** Je zeilt door een ondergelopen Biesbosch, zet een kanon op je vlet, entert piraten en andere spelers, bouwt een basis en vecht met wat er uit het water komt. Het wordt een **Unreal Engine 5-game** met realistische graphics. De boten varen met dezelfde physics als in het vletspel.

| Bestand | Wat erin staat | Hoe ver |
|---|---|---|
| **[ZEEGEVECHT.md](ZEEGEVECHT.md)** | Kanon, slingshot, lekken, enteren en piraten | Uitgewerkt. **Dit is het hart van het spel** |
| **[GEVECHT.md](GEVECHT.md)** | Zwaardvechten, boog, vijanden, tegen elkaar, buit en skilltree | Uitgewerkt met jouw antwoorden |
| **[MAANDPLAN.md](MAANDPLAN.md)** | Wat er in één maand af kan met drie Claude Pro-accounts | Uitgewerkt per week |
| **[STAPPENPLAN.md](STAPPENPLAN.md)** | Wie wat bouwt, met 2 of 3 mensen tegelijk | Uitgewerkt tot en met de eerste speelavond |
| **[PRESTATIES.md](PRESTATIES.md)** | Van Caspers laptop op low tot een topcomputer op max | Uitgewerkt, met een hoofdstuk over mooi en toch licht. De laptopproef beslist of het klopt |
| **Dit bestand** | De rest van het spel | Schets voor na de eerste maand. Spreekt dit een van de andere bestanden tegen, dan gelden die |

Alles hieronder is een voorstel. Getallen met *(begin)* erachter zijn beginwaarden om mee te gaan spelen, geen metingen. De vragen aan jou staan in [hoofdstuk 17](#17-brainstormvragen-voor-casper).

## Inhoud

1. [Het spel in het kort](#1-het-spel-in-het-kort)
2. [Het verhaal](#2-het-verhaal)
3. [Zo speelt het](#3-zo-speelt-het)
4. [De wereld](#4-de-wereld)
5. [Plekken en NPC's](#5-plekken-en-npcs)
6. [De boten](#6-de-boten)
7. [Overleven en spullen maken](#7-overleven-en-spullen-maken)
8. [Je basis bouwen](#8-je-basis-bouwen)
9. [Dieren](#9-dieren)
10. [Monsters](#10-monsters)
11. [Vechten](#11-vechten)
12. [Levels en vaardigheden](#12-levels-en-vaardigheden)
13. [Samen spelen](#13-samen-spelen)
14. [Techniek](#14-techniek)
15. [Kant-en-klare spullen](#15-kant-en-klare-spullen)
16. [Bouwvolgorde](#16-bouwvolgorde)
17. [Brainstormvragen voor Casper](#17-brainstormvragen-voor-casper)
18. [Risico's](#18-risicos)
19. [Gelezen bronnen](#19-gelezen-bronnen)

---

## 1. Het spel in het kort

| | Voorstel |
|---|---|
| Soort spel | Piraten en survival in een open wereld, in de derde persoon. Iedereen op dezelfde kaart, en je kunt altijd tegen elkaar vechten |
| Spelers | 1 tot 8 samen, net als het vletspel. We beginnen met 2 tot 4 |
| Plek | Een samengeperste Biesbosch van 2,4 bij 2,4 km, met bestaande plekken |
| Boten | Lelievlet, lelieschouw en de Avontuur, met de physics van het vletspel |
| Doel | Zelf bepalen: sterker worden, buit verzamelen en de verborgen eindbazen vinden. Het verhaal uit hoofdstuk 2 is een extra voor later |
| Engine | Unreal Engine 5.9. Het vletspel blijft in Godot |
| Draait op | 60 fps op max met een gloednieuwe pc, 30 fps op low op een laptop zonder losse videokaart. Zie [PRESTATIES.md](PRESTATIES.md) |
| Uiterlijk | Realistisch, richting de nieuwste Assassin's Creed. Wat daarvan haalbaar is, staat in [14.3](#143-hoe-dicht-komen-we-bij-assassins-creed) |

**Vijf regels waar we elk idee aan toetsen**

1. **Water is de weg.** Bijna alles wat je wilt, ligt aan de overkant. Zonder boot kom je nergens.
2. **Eb en vloed bepalen de dag.** Het water opent en sluit paden, brengt spullen mee en brengt monsters mee.
3. **Zeilen blijft echt.** Een vaardigheid maakt een boot nooit sneller dan de physics toelaat. Je wordt beter doordat je het zelf leert.
4. **Een bemanning is sterker dan een eenling.** Eén stuurt, één hoost, één schiet. Alleen spelen kan ook.
5. **Je herkent de Biesbosch.** Echte plekken, echte dieren, monsters uit Nederlandse volksverhalen.

## 2. Het verhaal

*Voor later. Casper kiest voor een open wereld met sterke en zwakke gebieden en verborgen eindbazen. Het verhaal is geen verplichting: het geeft de plekken en bazen een achtergrond.*

In 1421 brak de Sint-Elisabethsvloed de dijken en verdween het land onder water. Zo ontstond de Biesbosch. Tot 1970 ging het water er elke dag ongeveer twee meter op en neer. Daarna sloten de Deltawerken het Haringvliet af en bleef er weinig getij over.

**In het spel** is jouw scoutinggroep op zomerkamp op de Vischplaat. 's Nachts valt de stroom uit, de sluizen gaan open en het oude getij komt terug. Het water is zwart. De Avontuur slaat los en loopt vast op een zandplaat. De kampstaf is weg, de groep is uit elkaar gedreven en langs de kreken hoor je dingen die alleen in oude verhalen bestonden.

Jij spoelt aan met een natte slaapzak, een zakmes en een lelievlet met een gat erin.

**Hoe het verder gaat, in vijf hoofdstukken**

| Hoofdstuk | Level | Wat je doet | Wat je erbij krijgt |
|---|---|---|---|
| 1. Aangespoeld | 1–5 | Vuur maken, de vlet repareren, de eerste nacht overleven | De lelievlet |
| 2. De kreken | 5–10 | Kampgenoten zoeken, een basis op palen bouwen, de eerste NPC's helpen | Kippen, varkens, de boog |
| 3. De jungle | 10–18 | Het wilgenvloedbos in, het labyrint van de Wassende Maan oplossen | De lelieschouw, ijzeren wapens |
| 4. De Avontuur | 18–24 | Onderdelen en diesel zoeken, het schip bij springtij vlottrekken | De Avontuur als varende basis |
| 5. De Waterwolf | 24–30 | De Spieringsluis herstellen en in één nacht de vloed tegenhouden | Het einde, en daarna vrij spelen |

De Waterwolf is in het Nederlands van oudsher de naam voor water dat land opvreet. Hier krijgt hij tanden.

## 3. Zo speelt het

**Een dag duurt 48 minuten** *(begin)*: 32 minuten licht en 16 minuten donker. Het is twee keer per dag hoogwater, dus elke 24 minuten.

| Moment | Wat er gebeurt |
|---|---|
| Ochtend, laagwater | Slikken vallen droog. Je raapt wrakhout, klei en spullen die de vloed achterliet |
| Dag, opkomend water | Je vaart met de vloed de smalle kreken in, hakt hout, jaagt, vist en bezoekt een NPC |
| Middag | Terug naar je basis: bouwen, koken, dieren voeren, wapens repareren |
| Avond | Licht aan, hek dicht, boot vastleggen. Buiten wordt het gevaarlijk en juist dan is de buit het best |
| Nacht, hoogwater | Monsters komen met het water mee. Je verdedigt je basis of gaat zelf op jacht |

**Om de zeven nachten komt de Zwarte Vloed** *(begin)*. Dan stijgt het water twee meter, net als voor 1970. Wat te laag gebouwd is, loopt onder. Je ziet hem aankomen: de vogels vertrekken overdag en de NPC's waarschuwen je.

**Het eerste kwartier**

1. Je wordt wakker op het strandje van de Vischplaat. Je bent nat en koud.
2. Je raapt wrakhout en riet en maakt een vuur.
3. Je vindt de lelievlet, half vol water. Je hoost hem leeg en dicht het gat.
4. Je zeilt naar het licht aan de overkant. Dat is de griendkeet.
5. Het wordt donker voordat je er bent, en er zwemt iets mee.

## 4. De wereld

### 4.1 De kaart

De echte Biesbosch is ongeveer 90 km². Dat is te groot: een lelievlet deed in onze test 1,25 m/s op halve wind bij windkracht 3. Een kilometer kost dan ruim 13 minuten.

| Boot | Snelheid | Van de ene naar de andere kant (2,4 km) |
|---|---|---|
| Lelievlet, halve wind, windkracht 3 | 1,25 m/s (gemeten op deze branch) | ongeveer 32 minuten |
| Lelieschouw, halve wind, windkracht 3 | 1,84 m/s (gemeten op deze branch) | ongeveer 22 minuten |
| Avontuur | ongeveer 9 km/u | ongeveer 16 minuten |

Daarom **persen we de Biesbosch samen**. We nemen echte stukken op ware grootte en leggen ze dichter bij elkaar. De vormen kloppen, de afstanden ertussen niet.

**We tekenen de kaart niet met de hand.** Je kunt geen kant-en-klare Biesbosch voor Unreal downloaden, maar wel alle gegevens om hem te maken. De overheid geeft de hoogte van de grond (elke halve meter), de bodem van de rivieren (elke meter) en alle oevers gratis weg. Een script maakt daar een landschap van voor Unreal. Zie [15.4](#154-de-echte-kaart).

**Vier soorten water**

| Water | Breedte *(begin)* | Hoe je er komt |
|---|---|---|
| Rivier (Nieuwe Merwede, Amer) | 150 m of meer | Zeilen, veel wind, later stroming |
| Grote kreek | 30–60 m | Zeilen en opkruisen |
| Smalle kreek | 8–20 m | Weinig wind tussen de bomen: zeil strijken en wrikken |
| Slenk | 2–5 m | Alleen bij hoogwater met een boot, bij laagwater lopend door de modder |

**Vier gebieden, van makkelijk naar moeilijk.** Je mag overal meteen heen, maar je merkt snel genoeg dat je er nog niet hoort. Hoe gevaarlijker, hoe beter de buit. De eindbazen zitten op verborgen plekken: diep in het donkere bos, in een kelder van een fort, of in een grot onder een dijk. Zie [hoofdstuk 10](#10-monsters).

| Gebied | Hoe het eruitziet | Gevaar | Getij |
|---|---|---|---|
| Open platen en riet | Slikken, rietvelden, veel lucht en vogels | Laag | Klein, ongeveer 30 cm |
| Polders en terpen | Verdronken weilanden, boerderijen, dijken | Middel | Klein, ongeveer 30 cm |
| De jungle | Wilgenvloedbos: scheve stammen, klimplanten, mist, weinig licht | Hoog | Groot, ongeveer 80 cm |
| Forten en spaarbekken | Baksteen, beton, hoge dijken, tunnels | Hoog, met bazen | Buiten wel, binnen niet |

De 30 en 80 cm zijn de echte verschillen van nu in de Brabantse en de Sliedrechtse Biesbosch. De twee meter van de Zwarte Vloed is het echte verschil van voor 1970. "De jungle" is dus gewoon het echte wilgenvloedbos, maar dan verwilderd.

### 4.2 Weer

- De wind werkt zoals in het vletspel: vlagen, luwte achter bomen, golven die bij de wind passen.
- **Mist** maakt de jungle gevaarlijk en verbergt je ook voor monsters.
- **Regen** vult je waterton en dooft je vuur.
- **Storm** (windkracht 6 en hoger) maakt zeilen met vol tuig riskant en spoelt wrakstukken aan.

## 5. Plekken en NPC's

De plekken bestaan echt. De NPC's en hun namen zijn verzonnen.

| Plek | In het echt | In het spel | Wie je er vindt |
|---|---|---|---|
| **Vischplaat** | Eiland midden in de Biesbosch, met camping en veerpont | Beginplek en eerste kamp | **Wil**, de kampkok. Leert je vuur maken en koken |
| **Griendkeet (Rattenkeet)** | Houten hut in polder Jannezand waar griendwerkers doordeweeks sliepen | Eerste veilige dak | **Ome Sjaak**, griendwerker. Leert je hakken, vlechten en bouwen |
| **Haven van Drimmelen** | Jachthaven aan de Amer | **De werf**: boot ombouwen of kopen, handel, slopen. Zie [7.5](#75-muntjes-verkopen-en-slopen) | **Bep**, havenmeester. Regelt handel en nieuws |
| **Biesbosch MuseumEiland** | Museum over bewoners, ambachten en smokkelroutes in de oorlog | Kaarten, dagboeken, uitleg over de monsters | **Doctor Noor**, onderzoeker. Wil van elk monster iets weten |
| **Spieringsluis** | Sluis die 's zomers met de hand bediend wordt | Poort naar de jungle, en de plek van het slot | **Joris**, sluiswachter. Vertrouwt niemand, tot je hem helpt |
| **Noordwaard** | Polder teruggegeven aan de rivier, huizen op terpen, waterbuffels | Kippen, varkens, zaden, melk | **Familie Van der Terp**, boeren die niet weg willen |
| **Polder Maltha** | Sinds 1998 onder water gezet, vol zilverreigers en lepelaars | Vogelgebied, beste plek voor veren | **Arend**, vogelaar. Leert je boogschieten |
| **De Wassende Maan** | Landschapskunst in de vorm van een labyrint, ongeveer 4 hectare | Doolhof dat verandert met het getij | De **Witte Wieven** |
| **Fort Bakkerskil en de Papsluis** | Klein fort van de Nieuwe Hollandse Waterlinie, met een sluis om land onder water te zetten | Smederij en eerste baas in de kelders | **Hanna**, smid. Maakt je eerste ijzeren zwaard |
| **Petrusplaat** | Spaarbekken voor drinkwater, met hoge dijken en een uitkijktoren | Schoon water, hoog en droog, ver uitzicht | **De Wacht**, een groep die het water bewaakt en tol vraagt |
| **Tongplaat** | Teruggegeven aan de natuur, met zeearenden | Zeldzame spullen, moeilijk bereikbaar | Niemand. Dat is ook een antwoord |
| **Zandplaat in de Nieuwe Merwede** | De rivier die in de 19e eeuw dwars door het gebied is gegraven | Hier ligt de Avontuur vast | **Machinist Kees**, die weigert van boord te gaan |

**Hoe NPC's werken**

- Een NPC onthoudt wat je groep voor hem deed. Vertrouwen heeft vijf stappen en opent handel, recepten en vaardigheden.
- Drie NPC's kun je overhalen om in jouw basis te komen wonen. Zij koken, smeden of houden de wacht.
- Gesprekken zijn kort, met twee tot vier antwoorden. De teksten staan in losse bestanden, dus jij kunt ze zelf herschrijven.

**Een opdracht met een echt verhaal.** In de winter van 1944 op 1945 voeren liniecrossers 's nachts door de Biesbosch, langs Duitse posten. Er zijn 374 overtochten geteld. In het museum vind je een verzonnen dagboek en vaar je zo'n tocht na: zonder licht, zonder geluid, met gestreken zeil. We gebruiken geen namen van echte mensen.

## 6. De boten

**Je vlet ombouwen, een kanon erop en enteren** staat in [ZEEGEVECHT.md](ZEEGEVECHT.md).

Alle drie varen ze met de physics van het vletspel. Wordt de vlet daar beter, dan wordt hij hier ook beter (zie [14.2](#142-gescheiden-van-het-vletspel-maar-wel-dezelfde-physics)).

| Boot | Rol | Hoe je hem krijgt | Sterk | Zwak |
|---|---|---|---|---|
| **Lelievlet** | Je eerste boot, en de wendbaarste | De kale vlet is gratis, betere koop je op de werf | Wendbaar, je kunt hem wrikken in smalle kreken | Weinig ruimte voor spullen |
| **Lelieschouw** | Vracht, en een sterke piratenboot | Kopen op de werf, 1.500 munten | Veel ruimte, sneller op halve wind in onze test | Breder, lastiger in smal water |
| **Avontuur** | Varende basis voor de hele groep | Hoofdstuk 4: vlottrekken | Bedden, werkbank, opslag, licht | Heeft diesel nodig, kan alleen in diep water |

**Wat je met boten doet**

- **Repareren.** Het vletspel kent al krassen, deuken en lakschade. Hier komt een lek erbij: de physics houdt al bij hoeveel water er in de boot staat, dus een gat kan water toevoegen en jij kunt hozen.
- **Uitrusten.** Lantaarn aan de mast, viskist, dreganker, rek voor pijlen, houten borstwering. Alles heeft gewicht.
- **Vastleggen.** Leg je je boot niet vast, dan drijft hij weg. Met een getij van twee meter moet je ook ruimte in je lijnen laten.
- **Vechten vanaf het water.** Eén speler stuurt, een ander schiet. Dit is iets wat andere survivalgames niet hebben.
- **Slepen.** Het slepen uit het vletspel kunnen we gebruiken om boomstammen of een lekke boot mee te nemen.

De RIB en de sleepboot Thor komen technisch mee, omdat de physics-bestanden naar elkaar verwijzen. Ik laat ze voorlopig buiten het spel.

**Uitleg over zeilen** nemen we over uit het vletspel en toetsen we aan zeilbronnen, zoals de Leidraad van Hoefnagels en CWO-materiaal.

## 7. Overleven en spullen maken

### 7.1 Wat je in de gaten houdt

| Meter | Zakt door | Vul je met | Bij nul |
|---|---|---|---|
| Gezondheid | Klappen, een lege hongerbalk | Verband, slaap, eten | Je bent uitgeschakeld |
| Honger | Tijd, hard werken | Eten | Je verliest 1 gezondheid per 5 seconden *(begin)*, tot je eet |
| Uithouding | Rennen, slaan, wrikken | Even rust | Je kunt niet slaan of rennen |

**Dorst en kou zitten er niet in.** Casper wil één hongerbalk. Van vol naar leeg duurt ongeveer één speldag *(begin)*. In de bodem van de echte Biesbosch ligt nog vervuild slib van de Rijn, uit de jaren vijftig tot tachtig. In het spel is dat de reden dat het water zwart werd.

### 7.2 Grondstoffen

| Grondstof | Waar | Waarvoor |
|---|---|---|
| Wilgentenen | Griend. Groeit binnen drie speldagen terug | Vlechtwerk, manden, fuiken, pijlen |
| Wilgenhout | Jungle, oude knotwilgen | Palen, planken, brandhout |
| Riet | Oevers | Dak, isolatie, fluit, ademhalen onder water |
| Biezen | Ondiep water | Touw en matten. De Biesbosch is ernaar genoemd |
| Klei | Slikken bij laagwater | Oven, potten, bakstenen |
| Wrakhout en zeildoek | Vloedlijn, na elke storm | Bootreparatie, zeilen, tent |
| IJzer | Wrakken, forten, oude gemalen | Wapens, gereedschap, spijkers |
| Veren, leer, botten | Dieren | Pijlen, kleding, lijm |
| Zwartslib | Monsters | Vuurpotten, sterke wapens |
| Dwaallicht | Dwaallichten, 's nachts | Lampen die monsters op afstand houden |
| Diesel | Haven, wrakken, handel | Alleen voor de Avontuur |

### 7.3 Wat je maakt, in vier stappen

| Stap | Werkplek | Voorbeelden |
|---|---|---|
| 1. Handwerk | Geen | Fakkel, stenen bijl, touw, verband, houten zwaard |
| 2. Werkbank | Werkbank van planken | Boog, schild, fuik, kist, roeiriem, peddel |
| 3. Smidse | Oven van klei en een aambeeld | IJzeren zwaard, bijl, pikhaak, anker, beslag |
| 4. Werf | Helling bij je basis of de Avontuur | Lekken dichten, nieuwe mast, borstwering, diesellijn |

**Hakken heeft gevolgen.** Hak je in de griend netjes boven de knot, dan groeit de boom terug. Hak je hem om, dan is hij weg. Kap je te veel, dan worden de Witte Wieven kwaad.

### 7.4 Kisten en buit

Wapens en spullen krijg je op drie manieren: **vinden in kisten, afpakken van wie je verslaat, of zelf maken.** Alles hieronder zijn beginwaarden.

**Kisten op willekeurige plekken**

| Kist | Waar | Er staan er | Wat erin zit | Kans op een wapen | Openen |
|---|---|---|---|---|---|
| **Houten kist** | Rustig gebied, langs de vloedlijn | 12 | 2 dingen, vooral materiaal en eten | 28% | 1 seconde |
| **IJzeren kist** | Gevaarlijk gebied, bij wrakken en hutten | 8 | 3 dingen | 49% | 3 seconden |
| **Zwarte kist** | Heel gevaarlijk gebied, altijd bewaakt | 4 | 4 dingen, soms een kanon | 76% | 8 seconden, met lawaai |

- **Nooit op dezelfde plek.** Op de kaart van 1 bij 1 km liggen ongeveer 80 mogelijke plekken, en op 24 daarvan staat een kist. Is hij leeg, dan verdwijnt hij. Een kwartier later staat er ergens anders een nieuwe, nooit in het zicht van een speler.
- **Sommige kisten drijven.** Die vis je met je boot op, als niemand je voor is.
- **De allereerste kist** op het beginstrand geeft altijd een houten zwaard, zodat iedereen kan beginnen.
- **Een zwarte kist hoor je van ver.** Wie hem openbreekt, krijgt dus misschien bezoek.

**Buit van wie je verslaat.** Dit geldt voor monsters, piraten en andere vijanden die rondlopen. Hoe hoger het level, hoe meer en hoe beter.

| Vijand | Hoeveel dingen | Kans op een wapen | Vooral |
|---|---|---|---|
| Level 1 tot 3 | 1, soms niets | 5% | Een beetje materiaal |
| Level 4 tot 6 | 2 | 19% | Munitie, een boog of ijzeren zwaard |
| Level 7 tot 10 | 3 | 39% | IJzeren zwaard, boog, heel soms een kanon |
| Eindbaas | 5 | Altijd een ijzeren zwaard, 24% kans op een kanon | Het beste van alles |

- **Elk level telt mee.** Materiaal en munitie krijg je in stapeltjes van 1 plus het level. Een vijand van level 6 geeft dus zeven stuks hout waar een van level 1 er twee geeft.
- **Je ziet wat je kunt winnen.** Loopt een vijand met een boog, dan heb je los van de tabel 1 kans op 4 dat hij die laat vallen.
- **De buit ligt in een zak op de grond.** Wie hem pakt, heeft hem. Dat is dezelfde zak als wanneer een speler doodgaat, dus we hoeven hem maar één keer te maken.

**Hoe lang zoek je naar een boog?** Uitgerekend: na 7 houten kisten heeft de helft van de spelers er een, na 4 ijzeren kisten ook.

**Waarom een gevonden wapen wel volop telt tegen andere spelers, en je level bijna niet:** een wapen kun je weer kwijtraken, een level niet.

Alle kansen staan in [`data/buit.csv`](data/buit.csv). Die tabel kun je zelf in Excel aanpassen. `python3 tools/reken_buit.py` laat daarna zien hoe vaak je iets vindt.

### 7.5 Muntjes, verkopen en slopen

**De werf** is de plek waar alles samenkomt: een oude scheepswerf in de haven van Drimmelen, van havenmeester Bep. Je legt aan, en dan kun je vier dingen: **kopen, verkopen, slopen en je boot ombouwen**. Wat je met je boot kunt, staat in [ZEEGEVECHT.md](ZEEGEVECHT.md#6-de-werf-je-boot-verbeteren-of-een-betere-kopen).

**Zo kom je aan munten**

| Hoe | Hoeveel *(begin)* |
|---|---|
| **Vijanden verslaan** | Level 1 tot 3: 2 tot 8. Level 4 tot 6: 12 tot 25. Level 7 tot 10: 30 tot 60. Eindbaas: 150 tot 200 |
| **Kisten openen** | Houten 5 tot 12, ijzeren 15 tot 35, zwarte 40 tot 90 |
| **Andere spelers verslaan** | Alle munten die ze bij zich hebben |
| **Een piratenvlet kapen** en naar de werf slepen | 120. Onderweg ben je traag, en iedereen ziet wat je achter je hebt |
| **Oude wapens verkopen** | 40% van wat ze nieuw kosten |
| **Materiaal en vis verkopen** | 1 tot 4 per stuk |
| **Ruilen met spelers** | Wat je samen afspreekt |

**Oude wapens: verkopen of slopen?** Allebei kan, en je moet kiezen. Verkopen geeft munten. Slopen geeft de helft van het materiaal terug, en dat heb je nodig om je boot om te bouwen.

| Wapen | Kopen | Verkopen | Of slopen voor |
|---|---|---|---|
| Houten zwaard | 10 | 4 | 1 hout |
| Boog | 50 | 20 | 2 hout, 2 touw |
| Slingshot | 60 | 24 | 4 hout, 3 touw |
| IJzeren zwaard | 90 | 36 | 1 hout, 1 touw, 3 ijzer |
| Kanon | 400 | 160 | 3 hout, 15 ijzer |

**Regels die het eerlijk houden**

- **Munten die je bij je hebt, kun je kwijtraken.** Munten in je kist thuis zijn veilig zolang niemand je basis binnenkomt. Dus: op tijd naar huis.
- **Een speler verslaan maakt geen nieuwe munten.** Je krijgt alleen wat hij bij zich had. Anders verslaan twee vrienden elkaar de hele avond en zijn ze rijk.
- **Een kale vlet is niets waard.** Die krijg je gratis, dus verkopen zou geld uit het niets zijn.
- **Op de steiger van de werf kun je elkaar niet raken**, binnen 30 meter. Daarbuiten wel, dus kijk uit bij het wegvaren. Zo kan er niemand op de steiger liggen wachten. De afstand staat in [`data/spelregels.csv`](data/spelregels.csv).
- **Geen echt geld.** Munten verdien je alleen in het spel.

**Hoe snel word je rijk?** Uitgerekend, met een schatting van hoeveel je in een uur doet:

| Gebied | Munten per uur | Kanon (400) | Piratenvlet (900) |
|---|---|---|---|
| Rustig | 170 | 2,4 uur | 5,3 uur |
| Gevaarlijk | 480 | 50 minuten | 1,9 uur |
| Heel gevaarlijk | 830 | half uur | 1,1 uur |

Dat is als je nooit doodgaat. In het gevaarlijke gebied raak je dus ook vaak iets kwijt.

Alle prijzen staan in [`data/prijzen.csv`](data/prijzen.csv) en de munten in [`data/buit.csv`](data/buit.csv). `python3 tools/reken_munten.py` rekent alles na, en controleert dat je met kopen, verkopen en slopen nooit winst uit het niets maakt.

## 8. Je basis bouwen

**Het water dwingt je om na te denken.** Je bouwt op drie manieren:

- **Op palen**: goedkoop, veilig voor de vloed, maar monsters kunnen aan de palen knagen.
- **Op een terp**: je hoogt eerst grond op. Duur, maar stevig en geschikt voor dieren.
- **Op de Avontuur**: veilig en verplaatsbaar, maar met weinig ruimte.

**Bouwdelen klikken aan elkaar** op een vast rooster van 2 bij 2 meter *(begin)*.

| Groep | Delen |
|---|---|
| Constructie | Paal, vloer, wand, deur, raam, trap, dak, ladder |
| Verdediging | Vlechtwerk hek, palissade, poort, uitkijktoren, alarmbel, lantaarnpaal |
| Water | Steiger, meerpaal, botenhelling, fuik, waterton, drijvend platform |
| Werk | Kampvuur, werkbank, oven, smidse, droogrek, rookhok |
| Leven | Bed, kist, tafel, vlaggenmast, moestuin, kippenhok, varkenshok |

| Materiaal | Sterkte *(begin)* | Kan niet tegen |
|---|---|---|
| Vlechtwerk en riet | 1 | Vuur, zware monsters |
| Planken | 3 | Vuur |
| Baksteen | 8 | Duur en zwaar om te vervoeren |

**Aanvallen op je basis.** Monsters worden pas wakker als er een speler in de buurt is, binnen ongeveer 120 meter *(begin)*. Een lege basis vallen ze dus niet aan. **Andere spelers** kunnen je basis alleen leegroven als er iemand van je bemanning speelt. Dat is een schakelaar in [`data/spelregels.csv`](data/spelregels.csv): zet `basis_leegroven_als_niemand_speelt` op `ja` en het mag altijd. De server leest dit bij het starten, dus je hoeft het spel er niet voor te veranderen.

**De vlaggenmast** is het hart van je basis. Daar word je weer wakker als je uitgeschakeld bent, en daar hangt de vlag van je groep.

## 9. Dieren

| Dier | In het echt in de Biesbosch? | In het spel |
|---|---|---|
| **Kip** | Boerderijdier | Vangen of ruilen. Eieren en veren. Slaapt in het hok, anders pakt de vos hem |
| **Varken** | Boerderijdier | Ontsnapte varkens van verdronken boerderijen. Temmen met eten, of jagen |
| **Verwilderd zwijn** | Niet bevestigd, ik vond er geen bron voor | Valt aan als je te dichtbij komt. Geeft leer en vlees |
| **Waterbuffel** | Ja, graast in de Noordwaard | Sterk en rustig. Kan later zware dingen trekken |
| **Bever** | Ja, meer dan 300 | Beschermd. Zijn dammen leveren hout op en houden water tegen |
| **Otter** | Terug in Brabant | Steelt vis uit je fuik |
| **Zeearend en visarend** | Ja, allebei broeden er | Cirkelen boven visplekken en wijzen je zo de weg |
| **IJsvogel, reiger, lepelaar** | Ja | Sfeer. Vliegen op als er een monster nadert |
| **Snoek, paling, meerval** | Algemene zoetwatervissen, niet apart nagezocht | Vissen met hengel of fuik |

**Beschermde dieren jaag je niet.** Schiet je toch een bever of arend, dan verlies je vertrouwen bij alle NPC's. Eerlijk tegenover de natuur, en het past bij scouting.

**Dieren houden** gaat in drie stappen: vangen of lokken, een hok met eten en water, en daarna fokken. Een dier dat honger heeft, geeft niets. Bij hoogwater moeten je dieren op het droge staan.

## 10. Monsters

De mooiste monsters hebben we zelf al, in Nederlandse volksverhalen. Bij elk monster staat of het daaruit komt of door mij is verzonnen.

| Monster | Herkomst | Waar en wanneer | Wat het doet | Zwakke plek |
|---|---|---|---|---|
| **Slijker** | Verzonnen, van vervuild slib | Slikken, 's nachts bij laagwater | Kruipt in groepjes naar je toe, houdt je vast | Traag. Vuur droogt hem uit |
| **Dwaallicht** | Volksverhaal | Boven het water, in mist | Lokt je boot naar ondiep water | Je eigen lantaarn. Vaar op je kompas |
| **Bullebak** | Volksverhaal: loert bij sloten en vaarten en trekt kinderen het water in | Onder steigers en langs oevers | Grijpt je als je te lang aan de rand staat | Ogen boven water: pijl en boog |
| **Ossaert** | Volksverhaal: een plagende watergeest | Smalle kreken | Springt op je rug of je boot en maakt je zwaar | Afschudden: rollen of overstag gaan |
| **Verdronkene** | Verzonnen, bewoners van 1421 | Verdronken polders, Zwarte Vloed | Loopt in groepen, slaat met oud gereedschap | Zwaard, zware klap |
| **Modderzwijn** | Verzonnen, zwijn dat zwart water dronk | Jungle, dag en nacht | Stormt recht op je af | Opzij rollen, dan van achteren |
| **Reuzenmeerval** | Verzonnen | Diepe kreken | Ramt je boot, slokt eenden op | Lokken met aas, dan speer |
| **Witte Wieven** | Volksverhaal: wijze vrouwen en genezers | De Wassende Maan, mist | Geen vijand, tenzij je de griend vernielt | Praten helpt, slaan niet |

**Drie bazen**

| Baas | Herkomst | Plek | Het gevecht |
|---|---|---|---|
| **Lange Wapper** | Volksverhaal: reus en bedrieger uit de streek rond Antwerpen | Fort Bakkerskil | Hij groeit zolang hij in het donker staat. Je moet lampen aansteken en intussen overleven |
| **De Oude Meerval** | Verzonnen | Spaarbekken Petrusplaat | Een gevecht vanaf twee boten: één lokt, één harpoeneert |
| **De Waterwolf** | Oude naam voor water dat land opvreet | Spieringsluis | De vloed zelf. Hij bestaat uit golven, en je verslaat hem door samen de sluis dicht te krijgen |

**Regels voor monsters**

- **Ze slapen tot er een speler in de buurt is.** Dat scheelt ook rekenwerk.
- **Elk gebied heeft zijn eigen sterkte.** Je ziet aan een monster hoe sterk het is, voordat je begint.
- Ze volgen het water. Bij eb trekken ze zich terug, bij vloed komen ze hoger.
- Licht, rook en lawaai trekken ze aan. Zeilen en wrikken zijn stil, een motor niet.
- Met meer spelers komen er meer monsters, niet monsters met meer leven.

## 11. Vechten

Dit is helemaal uitgewerkt in **[GEVECHT.md](GEVECHT.md)**. In het kort:

- Je vecht in de derde persoon. Goed kijken wint van hard klikken.
- Lichte en zware slagen, blokken, pareren op het laatste moment, ontwijken en rollen.
- Pareer je goed, dan wankelt een vijand en doe je dubbele schade.
- Acht wapens die elk anders spelen, van houten zwaard tot pikhaak en boog.
- Je kunt vechten vanaf een varende boot, terwijl een ander stuurt.
- Raak je uitgeschakeld, dan kan je bemanning je overeind helpen. Lukt dat niet, dan kan iedereen je spullen pakken.

## 12. Levels en vaardigheden

### 12.1 Is een skilltree een goed idee als je samen speelt?

**Ja.** Je krijgt nieuwe abilities en sterkere aanvallen. Tegen monsters tellen die volop, tegen andere spelers maar een beetje. Ik heb gekeken hoe Enshrouded, Valheim, Sea of Thieves, Deep Rock Galactic en Assassin's Creed Shadows het doen. De uitleg, onze zes regels en tien andere ideeën staan in [GEVECHT.md, hoofdstuk 12](GEVECHT.md#12-is-een-skilltree-een-goed-idee).

**Zo kom je een level hoger.** Je krijgt ervaring voor alles wat bij het spel hoort: een nieuwe plek vinden, een opdracht afmaken, een gebouw afmaken, een dier temmen, netjes aanleggen in een storm, en vechten.

- **Hoogste level: 30.** Voor het volgende level heb je 100 + 40 × je level aan ervaring nodig *(begin)*. Samen is dat 20.300. Met ongeveer 650 per uur ben je zo'n 31 uur bezig.
- **Elk level geeft één punt**, en het verhaal geeft er nog één. Zo kom je op 30 punten.
- **Een hele tak kost 15 punten.** Je kunt dus precies twee takken vol maken, of van alles wat nemen. In een groep vul je elkaar aan.
- **Ervaring is voor de hele groep.** Wie achterloopt, krijgt dubbel tot hij is bijgetrokken.
- **Spijt?** Bij je eigen kampvuur verdeel je je punten opnieuw, gratis.

### 12.2 De vijf takken

Het idee lijkt op Assassin's Creed Odyssey, met takken als Warrior, Hunter en Assassin. Wij hebben er twee bij die alleen in dit spel passen: de Schipper en de Griendwerker. Daarnaast verdien je **insignes**, zoals bij scouting: niet met punten, maar door iets vaak te doen. Rang 1 kost 1 punt per vaardigheid, rang 2 kost 2 punten (vanaf level 8) en rang 3 kost 3 punten (vanaf level 18). **Vet** is een actie die je zelf inzet, de rest werkt altijd.

| Tak | Rang 1 (1 punt) | Rang 2 (2 punten) | Rang 3 (3 punten) |
|---|---|---|---|
| **Zwaardvechter**<br>vooraan staan | Stevige greep: zware slag kost minder uithouding<br>Pareren: tegenstander wankelt langer<br>**Uithaal**: brede slag om je heen | **Schildmuur**: jij en wie achter je staat krijgen minder schade<br>**Haal binnen**: trek een vijand naar je toe<br>Harde kop: één keer per dag zelf opstaan | **Dijkbreker**: klap op de grond, alles valt om<br>Onverzettelijk: met weinig leven krijg je uithouding terug bij elke rake slag |
| **Boogschutter**<br>afstand houden | Vaste hand: minder trillen bij het richten<br>Pijlen terugvinden<br>**Vuurpijl** | **Dubbelschot**<br>**Netpijl**: houdt een vijand vast<br>Dekzicht: rustig richten vanaf een varende boot | **Arendsoog**: vijanden in het riet lichten op voor de hele groep<br>**Pijlenregen** |
| **Sluiper**<br>niet gezien worden | Zachte voeten<br>Verrassingsklap: extra schade van achteren<br>**Rietadem**: een minuut onder water met een rietstengel | **Rookpot**<br>Mistloper: in mist bijna onzichtbaar<br>Klimmer: sneller en stiller in masten en bomen | **Schim**: een schaduw die vijanden weglokt<br>Stille bemanning: met gestreken zeil horen monsters jullie niet |
| **Schipper**<br>baas op het water | Snelle knopen: sneller vastleggen<br>Weerman: je ziet de volgende windvlaag aankomen<br>**Noodprop**: een lek dichten tijdens het varen | Zeebenen: aan boord val je niet om<br>**Lantaarnlicht**: dwaallichten vluchten<br>Stouwen: meer kisten kwijt, het gewicht telt gewoon mee | **Alle hens**: de hele bemanning krijgt uithouding terug<br>Getijdenkenner: diepte en waterstand op de kaart |
| **Griendwerker**<br>bouwen en verzorgen | Scherpe bijl: meer hout per boom<br>Vlechter: vlechtwerk kost de helft<br>Kampkok: eten werkt langer | Dierenvriend: temmen gaat sneller<br>**Strik**: een val die een vijand laat wankelen<br>Smid en steigerbouwer: ijzeren wapens verbeteren en drijvende steigers | **Vloedmuur**: een tijdelijke wal van wilgentenen<br>**Meesterbouwer**: baksteen, en je hele basis in één keer repareren |

Je kunt vier acties tegelijk klaarzetten. Ze kosten **moed**: een balk die volloopt als je raak slaat, op tijd ontwijkt, een ander helpt of goed zeilt.

**Geen enkele vaardigheid verandert de physics van een boot.** De Schipper ziet meer en doet handelingen sneller, maar zijn vlet vaart niet harder.

### 12.3 Combinaties in een groep

- **Schipper en Boogschutter:** de een houdt de boot stil, de ander schiet.
- **Zwaardvechter en Sluiper:** de een trekt de aandacht, de ander komt van achteren.
- **Griendwerker en Schipper:** steigers en een werf op plekken waar anderen niet kunnen komen.

## 13. Samen spelen

- **Eén wereld, meerdere bemanningen.** Iedereen zit op dezelfde kaart en bouwt zijn eigen basis. 2 tot 8 spelers.
- **Iedereen buiten je bemanning kun je aanvallen**, op het land en op het water. Hoe dat eerlijk blijft, staat in [GEVECHT.md](GEVECHT.md#10-samen-en-tegen-elkaar-vechten).
- **Een bemanning** is 1 tot 4 spelers. Je mag wisselen, maar niet tijdens een gevecht.
- **Buit is van wie hem pakt**, uit een kist, van een vijand of van een andere speler. Zie [7.4](#74-kisten-en-buit).
- **Meedoen:** eerst speelt één van jullie voor server en doen de anderen mee met een code. De wereld bestaat dan alleen als die pc aanstaat. Een losse server die altijd aanstaat, komt later.
- **Alleen spelen** werkt precies hetzelfde. Dan zijn er alleen piraten van de computer.
- **Praten** gaat met vaste signalen: "help", "hier", "vijand", "geef je over". Geen open chat, want er spelen ook kinderen. Namen gaan door het naamfilter van het vletspel.
- **Later: vlaggenroof.** Twee ploegen, twee bases, elkaars vlag stelen met de boot.

## 14. Techniek

### 14.1 Unreal Engine 5

We gebruiken **Unreal Engine 5.9**, de nieuwste versie. Voor ons is hij gratis: je betaalt pas 5% als een spel meer dan een miljoen dollar opbrengt.

| Onderdeel van Unreal | Waarvoor wij het gebruiken |
|---|---|
| **Lumen** | Licht dat vanzelf weerkaatst: avondzon door de wilgen, een lantaarn in de mist. **Een extraatje voor hoog en max.** Op middel en low werken we met vaste lichtstemmingen |
| **Nanite** | Bomen, stenen en bakstenen met heel veel detail. Op hoog en max. De laptopproef beslist of het ook op middel en low kan |
| **Impostor Baker** | Verre bomen als plaatje dat van alle kanten klopt |
| **PCG** | Bos en riet vanzelf laten groeien volgens regels. In de eerste maand doet een eigen script dit |
| **Gameplay Ability System** | Vaardigheden, uithouding en schade, ook als je samen speelt |
| **StateTree** | Gedrag van dieren en monsters |
| **MetaHuman** | Realistische mensen voor spelers en NPC's |
| **Motion Matching** | Vloeiend lopen, rennen en klimmen |

**Wat ik niet kan vanuit dit project:** Unreal openen. Mijn werkomgeving in de cloud heeft er geen videokaart voor. Het Unreal-deel gebeurt dus op jullie eigen pc's, waar Claude Code via Unreal MCP in het open project meewerkt. Wat ik hier wel kan: de physics-kern, de kaartscripts, tabellen, teksten en plannen.

### 14.2 Gescheiden van het vletspel, maar wel dezelfde physics

| Wat jij wilt | Hoe het geregeld is |
|---|---|
| Wie aan het vletspel werkt, laadt de survivalgame niet in | De branch **`survival`** heeft een eigen begin en deelt niets met `main`. Op `main` staat geen enkel bestand van de survivalgame |
| Physics-updates komen wel door | GitHub neemt elke wijziging aan de boten vanzelf over in de map `vletspel/` op `survival`, en test of ze nog varen |
| Het Unreal-project blijft apart | Dat komt in een eigen, besloten repo. Zie [STAPPENPLAN.md](STAPPENPLAN.md#waarom-een-aparte-besloten-repo) |

**Eerlijk over Unreal:** het vletspel is Godot, en die code draait niet in Unreal. De physics moet dus één keer worden vertaald, en elke latere wijziging aan de rekenregels ook. Dat gaat niet helemaal vanzelf. Zo houden we het klein:

1. **De kern in gewone C++** (map `kern/`). Alleen rekenwerk, geen Unreal erin. Daardoor kan ik hem hier maken en testen, zonder jullie pc's.
2. **IJkbanen.** Het vletspel vaart twintig vaste tochten en schrijft op waar de boot elke tel is. De C++-kern moet dezelfde tochten varen, met hooguit 2% verschil.
3. **Een update op `main`** komt vanzelf op `survival` binnen en ververst de ijkbanen.
   - Zijn alleen **getallen** veranderd, zoals gewicht of zeiloppervlak? Dan leest de kern de nieuwe getallen en is het klaar.
   - Zijn de **rekenregels** veranderd? Dan wordt de ijktest rood. Claude vertaalt de wijziging tot hij weer groen is.
4. Pas als alles groen is, gaat de nieuwe kern naar het Unreal-project.

De richting is altijd van het vletspel naar de survivalgame, nooit terug. **Iets aan een boot verbeteren doe je op `main`.**

*Stand nu: het overnemen werkt en is getest met de vlet, de schouw en de Avontuur. De kern en de ijkbanen zijn spoor C in het stappenplan.*

*Ik heb ook gekeken naar Godot laten meedraaien binnen Unreal. Dan hoef je niets te vertalen, maar dan sleep je een hele tweede engine mee en wordt samen spelen lastig. Dat raad ik af.*

### 14.3 Hoe dicht komen we bij Assassin's Creed?

**Dichterbij dan je denkt met de omgeving, verder weg met al het andere.** Assassin's Creed Shadows kostte meer dan 100 miljoen euro. Wij zijn met twee of drie mensen. Dankzij Unreal en gratis scans hebben we voor een deel wel hetzelfde soort materiaal.

| Onderdeel | Haalbaar met 3 mensen? | Waarom |
|---|---|---|
| **Licht, mist en lucht** | **Ja** | Zit in Unreal, en de Biesbosch bestaat voor de helft uit licht en mist |
| **Grond, modder, schors, baksteen** | **Ja** | Megascans zijn scans van echte dingen, en sinds november 2026 weer helemaal gratis |
| **Bomen** | **Grotendeels** | Gratis realistische bomen van Quixel, waaronder een wilg, populier, es, els en eik. Het gereedschap erbij is nog experimenteel |
| **Water** | **Grotendeels** | Rustig kreekwater kan heel mooi. Golven, boeggolven en schuim zijn veel werk |
| **Onze boten** | **Ja, met werk** | De modellen zijn er al. Ze hebben betere materialen nodig voor dichtbij |
| **Mensen** | **Gezichten ja, kleding half** | MetaHuman is gratis. Een scoutingblouse met das moeten we zelf maken |
| **Bewegingen** | **Lopen ja, vechten half** | Meer dan 500 gratis bewegingen om te lopen en klimmen. Voor zwaardvechten is het bij elkaar zoeken |
| **Monsters** | **Een paar** | Goede eigen monsters zijn het duurste onderdeel. Liever vier heel goede dan twintig matige |
| **Een enorme wereld vol verschillende plekken** | **Nee** | Daarvoor heb je honderden mensen nodig. Daarom een kleine, dichte kaart |

**Daarom doen we eerst de laptopproef (P1) en maken we daarna één hoekje van 50 bij 50 meter zo mooi mogelijk** (stap B2). Dan zien we het verschil met eigen ogen, voordat we de hele kaart maken.

**We ontwerpen het uiterlijk op middel**, voor een gewone game-pc van een paar jaar oud. De sfeer komt uit licht, mist en kleur, en die zijn op elke stand hetzelfde. Hoog en max krijgen weerkaatst licht en meer detail erbij. Low, voor Caspers laptop, krijgt minder sprieten en eerder een plaatje van een boom. De uitwerking staat in [PRESTATIES.md](PRESTATIES.md).

### 14.4 Eb en vloed: al geprobeerd

Ik heb in het vletspel getest of de vlet met het getij meegaat zonder iets aan de physics te veranderen. Dat werkt: bij een meter eb zakte de boot mee en werd hij door de smaller wordende kreek naar het midden geduwd. **Droogvallen kan nog niet:** hij schuift nu altijd naar dieper water in plaats van op de modder te blijven liggen.

### 14.5 Wat eerst in het vletspel moet

| Wat | Waarom | Stand |
|---|---|---|
| Stroming | Een kreek met getij stroomt | Staat al in het gameplan van het vletspel als `WP-4.3`, nog niet gebouwd |
| Lading | Hout en stenen moeten de boot zwaarder maken | Nieuw en klein. Zonder lading verandert er in het vletspel niets |
| Droogvallen | De boot moet op de modder kunnen blijven liggen | Nieuw. Ook leuk voor het vletspel |
| Fout bij ruime wind | De physics kan vastlopen met een ver gevierde schoot | Staat al bij de aandachtspunten van het vletspel. In een wereld die blijft bestaan is dit belangrijker |

### 14.6 Samen spelen, technisch

- **Eén speler is de server** (listen server), liefst degene met de snelste pc. Dat werkt met de gewone versie van Unreal. Een losse server vraagt dat we Unreal zelf uit de broncode bouwen, dus dat komt pas in fase 7.
- De server beslist over schade, buit, bouwen en monsters. Voor pareren en ontwijken telt wat jij op je eigen scherm zag, zie [GEVECHT.md](GEVECHT.md#10-samen-en-tegen-elkaar-vechten).
- **De boot** wordt uitgerekend door de server. Wie aan het roer staat, rekent alvast mee, zodat sturen meteen reageert.
- **Beginregels:** hooguit 40 wakkere monsters en dieren tegelijk. Alles ver weg slaapt. Een vastgelegde boot rekent niet mee.

### 14.7 Welke bestanden waar staan

De indeling van beide repo's staat in [STAPPENPLAN.md](STAPPENPLAN.md#mappen).

## 15. Kant-en-klare spullen

**De regel: zoeken, dan pas maken.** Alles wat al goed bestaat, gebruiken we. Zelf maken doen we alleen wat ons spel bijzonder maakt: de kaart, onze boten en een paar monsters.

**Open source is niet hetzelfde als gratis.** Er zijn twee soorten, en het verschil bepaalt waar het mag staan:

| Soort | Voorbeelden | Mag in de openbare repo? |
|---|---|---|
| **Echt open** (CC0, CC BY, MIT) | AHN, Poly Haven, ambientCG, Rocketbox | Ja. Bij CC BY met de naam van de maker |
| **Gratis te gebruiken, niet te verspreiden** | Megascans, Paragon, MetaHuman, Mixamo, alles op Fab | **Nee.** Alleen in een besloten repo. Wel in het spel dat je uitbrengt |

De mooiste spullen voor Unreal zitten bijna allemaal in de tweede soort. Daarom heeft het Unreal-project een besloten repo nodig.

### 15.1 Mensen en bewegingen

| Bron | Wat je krijgt | Prijs en licentie | Waarvoor |
|---|---|---|---|
| [Game Animation Sample](https://www.unrealengine.com/blog/game-animation-sample) (Epic) | Meer dan 500 bewegingen: lopen, rennen, springen, klimmen, vallen en opstaan. In 5.8 kwamen duwen en omverlopen erbij | Gratis | Basis van de speler |
| [Paragon](https://www.unrealengine.com/en-US/paragon) (Epic) | 39 helden met bewegingen, effecten en geluid, plus meer dan 1.500 stukken omgeving | Gratis, alleen in Unreal | Zwaard, boog, eerste monsters |
| [Mixamo](https://community.adobe.com/questions-696/mixamo-faq-licensing-royalties-ownership-eula-and-tos-589400) (Adobe) | Veel losse bewegingen, ook vechten | Gratis, ook voor verkoop. Losse bestanden niet verspreiden | Gaten opvullen: blokken, hakken, vissen, zitten |
| [Combat-variant](https://www.unrealengine.com/en-US/news/updated-game-templates-for-unreal-engine-5-6available-now) (Epic) | Werkend vuistgevecht met tegenstanders, geraakt worden en omvallen | Zit in Unreal | Eerste proefopstelling |
| [MetaHuman](https://www.metahuman.com/license) (Epic) | Realistische mensen op maat | Gratis onder een miljoen dollar omzet | Spelers en NPC's |
| [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) | 115 mensen en 417 bewegingen | MIT, echt open | Mensen op de achtergrond |

### 15.2 Dieren en monsters

Dit is het moeilijkste onderdeel. **Een gratis, realistische, bewegende kip, varken of zwijn met een duidelijke licentie heb ik niet gevonden.**

| Bron | Wat je krijgt | Prijs en licentie | Opmerking |
|---|---|---|---|
| Paragon, waaronder [Minions and Jungle Creeps](https://forums.unrealengine.com/t/12-million-worth-of-paragon-assets-released-updated/108140) | Grote en kleine wezens met aanvallen | Gratis, alleen in Unreal | Tijdelijk als Slijker, Modderzwijn en baas |
| [Gratis op Fab, elke twee weken nieuw](https://forums.unrealengine.com/t/fab-limited-time-free-content/2738884/10) | Drie pakketten per keer. In oktober zat er een bewegende stenen reus bij | Gratis als je op tijd bent | **Zet elke twee weken een wekker.** Wat je pakt, houd je |
| [Animals Vol 01](https://www.fab.com/listings/d2c4b03a-f38d-4366-a233-02a1d49796d5) | Hert, vos, wolf, beer en meer, realistisch | Betaald of gratis: de prijs kon ik niet zien | Vos bij het kippenhok, hert |
| [Boar](https://opengameart.org/content/boar) en [Quaternius](https://quaternius.itch.io/lowpoly-animated-animals) | Zwijn, varken en koe met bewegingen | CC0, echt open | Eenvoudige vormen. Alleen als vulling tot we iets beters hebben |

**Mijn voorstel:** eerst spelen met de eenvoudige dieren. Als het spel leuk is, één goed boerderijpakket kopen. Dat scheelt weken werk.

De Bullebak, de Ossaert en de Waterwolf bestaan nergens. Die ontwerpen we zelf. Het worden de gezichten van ons spel.

### 15.3 Natuur, gebouwen en voorwerpen

| Bron | Wat je krijgt | Prijs en licentie |
|---|---|---|
| [Megascans](https://digitalproduction.com/2026/11/13/quixel-megascans-free-again) | Meer dan 20.000 scans van echte grond, modder, schors, planten, stenen en hout | Gratis via Fab sinds november 2026 |
| Megaplants: [wilg](https://forums.unrealengine.com/t/quixel-megaplants-megaplants-arroyo-willow/2883798), [zwarte populier](https://forums.unrealengine.com/t/quixel-megaplants-megaplants-black-poplar/2739854), [es](https://forums.unrealengine.com/t/quixel-megaplants-megaplants-european-ash/2883796), [eik](https://forums.unrealengine.com/t/quixel-megaplants-megaplants-english-oak/2702708), en [els, hazelaar en esp](https://80.lv/articles/create-lush-nanite-foliage-ready-forests-with-this-free-quixel-asset-pack) | Realistische bomen die meebewegen in de wind | Gratis via Fab |
| [Poly Haven](https://polyhaven.com/license) en [ambientCG](https://ambientcg.com) | Foto-echte oppervlakken, luchten en voorwerpen | CC0, echt open |
| Dorpen en boerderijen | Epic gaf in december 2025 een [middeleeuws dorp van 400 stukken](https://www.cgchannel.com/tag/medieval-village) gratis weg, tot het eind van dat jaar | Heeft een van jullie het toen gepakt? Kijk in je Fab-bibliotheek |

De wilg van Megaplants is een Amerikaanse soort. Voor de knotwilgen van de Biesbosch moeten we hem aanpassen. Riet in de juiste hoogte heb ik nog niet gevonden.

### 15.4 De echte kaart

Alles is open data van de overheid. We hoeven dus niets over te tekenen.

| Bron | Wat | Licentie |
|---|---|---|
| [AHN](https://data.overheid.nl/dataset/47567-actueel-hoogtebestand-nederland--ahn--dtm) | Hoogte van de grond, elke halve meter | CC0 |
| [Bodem van de binnenwateren](https://data.overheid.nl/dataset/79796-bathymetrie-nederland---binnenwateren-1-mtr--nederland---juni-2026) (Rijkswaterstaat) | Diepte van de rivieren, elke meter | CC0 |
| [BGT](https://data.overheid.nl/dataset/43122-basisregistratie--grootschalige-topografie--bgt---donl-) | Oevers, kreken, bos, riet, dijken, steigers en gebouwen | CC BY 4.0, dus de bron vermelden |
| Luchtfoto via PDOK | Kleur van de grond, om te vergelijken | CC BY 4.0 |

**Zo wordt het een landschap in Unreal:** het script plakt land en rivierbodem aan elkaar, vult de smalle kreken in met een geschatte diepte en maakt een hoogtekaart van 4033 bij 4033 punten, één punt per 60 cm. Daarnaast maakt het kaartjes van waar riet, bos, gras en slik hoort. Unreal leest die in en laat daar het bos op groeien.

*Of de diepte van de kleine kreken ergens in zit, weet ik nog niet. Dat zien we bij stap B1.*

### 15.5 Geluid

| Bron | Wat | Licentie |
|---|---|---|
| [Sonniss GDC-bundel 2026](https://bedroomproducersblog.com/2026/03/16/sonniss-gdc-2026-bundle/) | 7,47 GB aan geluiden | Gratis te gebruiken in een spel. De losse geluiden niet verspreiden |
| Freesound | Losse opnames: riet, kikkers, regen | Verschilt per geluid. Alleen CC0 en CC BY kiezen |

### 15.6 Code om van te leren

| Bron | Wat | Opmerking |
|---|---|---|
| [Lyra](https://dev.epicgames.com/documentation/unreal-engine/lyra-sample-game-in-unreal-engine) (Epic) | Voorbeeldspel om samen te spelen | Groot en ingewikkeld. Als naslagwerk |
| [Action Roguelike](https://tomlooman.com/unreal-engine-sample-game-action-roguelike) | Samen vechten tegen monsters, in C++ | Goed om van te leren |
| [GASDocumentation](https://github.com/tranek/GASDocumentation) | Uitleg en voorbeeld van het Gameplay Ability System | MIT |
| [Unreal Melee Combat System](https://github.com/georgehuan1994/Unreal-Melee-Combat-System) | Slaan, blokken, rollen, lock-on | MIT, voor 5.1, werkt niet met meer spelers en wordt niet meer bijgehouden |
| [ALIS](https://github.com/fallintodusk/alis) | Survivalspel in Unreal 5 met rugzak en overleven, in ontwikkeling | Eerst de licentie per onderdeel lezen |

Er bestaan ook complete survival-pakketten te koop op Fab. Die raad ik af: je krijgt duizenden regels van een ander waar onze boten en het getij niet in passen.

### 15.7 Niet gebruiken

- **Namen, plaatjes of muziek uit Assassin's Creed.** Het idee van takken mag, hun spullen niet.
- **Alles met "NC" (niet-commercieel) of zonder licentie.**
- **Modellen van sites die andermans werk opnieuw aanbieden.** Bij het zoeken kwam ik er een paar tegen.

## 16. Bouwvolgorde

**De eerste maand** staat in [MAANDPLAN.md](MAANDPLAN.md): van elke belangrijke mechanic een eenvoudige versie, met de piraten voorop. Die gaat voor op de fases hieronder.

Fase 1 staat helemaal uitgewerkt in **[STAPPENPLAN.md](STAPPENPLAN.md)**, met drie sporen naast elkaar. De rest is een schets. We werken een fase pas uit als de vorige leuk is.

| Fase | Wat | Klaar als |
|---|---|---|
| **1. De basis** | Het maandplan: varen, zeegevechten, vechten, buit, skilltree, bouwen, op een eenvoudige kaart | Jullie hebben een speelavond gehad en willen door |
| **2. Overleven en bouwen** | Hakken, vuur, eten, warmte, recepten, bouwen op palen, opslaan, kippen en varkens | Je met z'n tweeën drie nachten overleeft in een hut die je zelf bouwde |
| **3. Vaardigheden en monsters** | Alle vijf de takken, insignes, Dwaallicht, Ossaert, vechten vanaf de boot | Elk monster een andere aanpak vraagt |
| **4. De hele Biesbosch** | De kaart van 2,4 km, de plekken uit hoofdstuk 5, NPC's en opdrachten | Hoofdstuk 1 en 2 van het verhaal speelbaar zijn |
| **5. De grote boten** | Lading, de schouw als vrachtboot, de Avontuur als varende basis, stroming | Je groep aan boord slaapt, kookt en vaart |
| **6. Verhaal en bazen** | Zwarte Vloed, Lange Wapper, Oude Meerval, Waterwolf, vlaggenroof | Je het einde kunt halen |
| **7. Uitgeven** | Losse server, geluid en muziek, soepel draaien, download | Iemand buiten het team het kan installeren en spelen |

**Fase 2 in sporen**, zodat jullie ook daarna naast elkaar kunnen werken:

| Spoor | Na de speelavond |
|---|---|
| A | Rugzak, hakken, recepten, eten en warmte |
| B | Bouwdelen op palen, vuur en licht, dag en nacht |
| C | Lekke boot, wereld opslaan, dieren die kunnen zwemmen en meevaren |

**Wat er in de eerste versie niet in zit:** magie, vuurwapens, auto's, een oneindige wereld en spelen op een telefoon.

## 17. Brainstormvragen voor Casper

Bij elke vraag staat wat ik doe als je niets zegt. Je hoeft dus alleen te antwoorden waar je het anders wilt.

Over het vechten staan acht vragen in [GEVECHT.md](GEVECHT.md#14-vragen-aan-casper). **Begin daar.** Deze kunnen later.

**De grote keuzes**

1. **Mag er een besloten repo bij** voor het Unreal-project? *Mijn voorstel: ja. Zonder die repo mogen we Megascans, Paragon en Mixamo niet gebruiken.*
2. **Voor wie is het?** Welpen, scouts, explorers, of ook volwassenen? *Mijn voorstel: scouts vanaf 11 jaar.*
3. **Hoe eng mag het zijn?** En het slachten van dieren? *Mijn voorstel: spannend, maar slachten gebeurt buiten beeld.*
4. **Mag er geld bij?** Bijvoorbeeld één zwaardpakket en één dierenpakket. *Mijn voorstel: pas na de speelavond.*
5. **In welke tijd speelt het?** Nu, met een zomerkamp dat misgaat, of vlak na de vloed van 1421? *Mijn voorstel: nu. Dan passen de vletten en de Avontuur.*

**De wereld**

6. **Mag de kaart samengeperst worden**, of wil je de afstanden echt hebben, ook als je dan lang vaart? *Mijn voorstel: samengeperst.*
7. **Welke plek in de Biesbosch ken je zelf** en moet er absoluut in? Ging jouw groep er op kamp?
8. **Moet Maasgroep 18 erin voorkomen**, met jullie eigen vletten, namen en dassen? *Mijn voorstel: ja, jullie zijn de groep op kamp.*
9. **Hoe lang duurt een nacht?** *Mijn voorstel: 16 minuten.*

**Overleven en bouwen**

10. ~~Hoe streng is het overleven?~~ **Beantwoord:** één hongerbalk. Leeg betekent langzaam gezondheid verliezen.
11. ~~Wat gebeurt er als je uitgeschakeld bent?~~ **Beantwoord:** je spullen vallen in een ton of zak die iedereen kan pakken.
12. ~~Mogen andere spelers je basis leegroven als je niet speelt?~~ **Beantwoord:** voor nu nee, met een schakelaar om het later aan te zetten.
13. **Wat wil je allemaal kunnen bouwen** dat nog niet in hoofdstuk 8 staat?

**Vechten en vaardigheden**

14. **Kloppen de vijf takken?** Zwaardvechter, Boogschutter, Sluiper, Schipper en Griendwerker. Mis je er een, zoals een genezer of een dierentemmer?
15. **Welk monster lijkt je het gaafst?** Dat maken we als eerste goed. Heb je er zelf een in je hoofd?
16. **Wil je iets magisch**, zoals krachten van de Witte Wieven, of blijft het bij gereedschap en slimmigheid? *Mijn voorstel: geen magie voor spelers.*

**De boten**

17. **Moeten de RIB en Thor ook in het spel?** *Mijn voorstel: nog niet.*
18. **Hoe moeilijk mag het zeilen zijn** voor iemand die het nog nooit deed? Komt er een hulpstand? *Mijn voorstel: ja, een maat aan boord die de fok en de schoot voor je doet.*

**Het project**

19. **Hoe heet het spel?** Ideeën: *Zwart Water*, *Hoogwater*, *De Vloed*, *Biesbosch: Het Zomerkamp*.
20. **Wie doen er mee, en welke videokaart heeft ieder precies?** Casper heeft een laptop zonder losse videokaart, de meeste anderen een goede. Bouwen in Unreal vraagt 32 GB geheugen en een videokaart met 8 GB.

## 18. Risico's

| Risico | Wat we eraan doen |
|---|---|
| **Het wordt te groot.** Dit plan is veel meer werk dan het vletspel | De eerste maand heeft een vaste lijst, en een volgorde om te schrappen. Zie [MAANDPLAN.md](MAANDPLAN.md#6-loopt-het-uit-dit-valt-als-eerste-af) |
| **"AAA" valt tegen** | Eerst één hoekje zo mooi mogelijk (B2). Dan kiezen we met open ogen |
| **De physics loopt uit elkaar** tussen Godot en Unreal | De ijkbanen maken het verschil zichtbaar, elke keer opnieuw |
| **Twee mensen in hetzelfde bestand.** Unreal-bestanden kun je niet samenvoegen | Eigen mappen, sloten, logica in C++ |
| **De gratis ruimte op GitHub is op** (10 GB per maand). Dan ligt het tot de volgende maand stil | Grote pakketten niet in Git, ieder haalt ze zelf van Fab |
| **Low haalt geen 30 fps op Caspers laptop** | De laptopproef komt vóór het bos en de kaart. De uitwegen staan in [PRESTATIES.md](PRESTATIES.md#4-de-laptopproef) |
| **Een pc is te traag om in Unreal te bouwen** | Eerst de pc's op een rij (vraag 20), dan de sporen verdelen |
| **Unreal MCP is nog experimenteel** | Alles in Git voordat Claude iets groots doet |
| **Stijlen botsen.** Spullen van tien verschillende makers | Eén persoon (spoor B) bewaakt het uiterlijk |
| **Vechten op een varende boot hapert over internet** | Al in week 2 proberen. Lukt het niet, dan liggen de boten bij het enteren stil aan elkaar vast |
| **Sterke spelers pesten nieuwe** | Levels tellen weinig tegen spelers, je kist thuis blijft van jou, en je krijgt altijd een nieuwe vlet |
| **Het tegoed van de Pro-accounts is op** | Hergebruiken, schrappen in een vaste volgorde, en na week 1 bijstellen |
| **Zeilen is te moeilijk voor wie wil vechten** | Hulpstand, wrikken als alternatief, en stukken die je lopend doet |
| **Een bestand met de verkeerde licentie** in een openbare repo | `EXTERN.md` met één regel per bron. In de openbare repo alleen eigen werk en echt open bestanden |

## 19. Gelezen bronnen

Geraadpleegd op 23 december 2026.

**De Biesbosch**
- [Wikipedia: De Biesbosch National Park](https://en.wikipedia.org/wiki/De_Biesbosch_National_Park): grootte, delen, getij
- [Vroege Vogels: het ontstaan van een natuurgebied](https://www.bnnvara.nl/vroegevogels/artikelen/de-biesbosch-het-ontstaan-van-een-natuurgebied) en [zoetwatergetijde in de Biesbosch](https://www.bnnvara.nl/vroegevogels/artikelen/zoetwatergetijde-in-de-biesbosch): vloed van 1421, getij, vervuild slib
- [Elisabethroute](https://assets.plaece.nl/odp-biesbosch/other/elisabethroute_3844555025.pdf) en [ANWB: waar water het wint van land](https://www.anwb.nl/wandelen/routes/waar-water-het-wint-van-land): plekken, forten, sluizen, bevers
- [Omroep Brabant: griendwerkers](https://www.omroepbrabant.nl/nieuws/4026545/griendwerkers-in-de-biesbosch-een-eeuwenoud-ambacht-dat-nog-steeds-bestaat), [de Rattenkeet](https://www.omroepbrabant.nl/nieuws/3133391/Door-brand-verwoeste-Rattenkeet-in-de-Biesbosch-wordt-herbouwd) en [teruggekeerde dieren](https://www.omroepbrabant.nl/nieuws/4017649/van-bever-tot-wolf-veel-dieren-zijn-teruggekeerd-in-brabant)
- [Beleef de Biesbosch: geschiedenis](https://www.beleefdebiesbosch.nl/english-information/history): griendwerkers en de naam
- [Europe Remembers: the line-crossers of the Biesbosch](https://www.europeremembers.com/pois/1674/the-line-crossers-of-the-biesbosch): 374 overtochten

**Volksverhalen**
- [NH Nieuws: de Bullebak](https://www.nhnieuws.nl/nieuws/361875/noord-holland-kende-zijn-eigen-monster-pas-op-voor-de-bullebak)
- [Wikipedia: Dutch folklore](https://en.wikipedia.org/wiki/Dutch_folklore) en [Waterwolf](https://en.wikipedia.org/wiki/Waterwolf)

**Spelontwerp**
- [Stevivor: takken in Assassin's Creed Odyssey](https://stevivor.com/news/assassins-creed-odyssey-skill-tree-has-warrior-assassin-and-hunter-paths/)
- [80 Level: Assassin's Creed Shadows kostte meer dan 100 miljoen euro](https://80.lv/articles/assassin-s-creed-shadows-cost-ubisoft-over-eur100-million)
- De bronnen over vechten en skilltrees staan in [GEVECHT.md](GEVECHT.md#15-gelezen-bronnen)

**Unreal**
- [Wat er verandert in de licentie met 5.9](https://www.unrealengine.com/en-US/news/whats-changing-in-the-unreal-engine-eula-with-5-9)
- [Unreal MCP](https://dev.epicgames.com/documentation/unreal-engine/unreal-mcp-in-unreal-editor) en [systeemeisen](https://dev.epicgames.com/documentation/unreal-engine/hardware-and-software-specifications-for-unreal-engine)
- [Licenties op Fab](https://dev.epicgames.com/documentation/fab/licenses-and-pricing-in-fab)

**Niet zeker**
- Of er wilde zwijnen in de Biesbosch leven, heb ik niet kunnen vinden.
- Bronnen verschillen over het getij: 20 tot 80 cm, of 30 en 80 cm per gebied. Ik gebruik de laatste.
- Van alle spullen in hoofdstuk 15 heb ik alleen de webpagina gelezen. Er is nog niets in Unreal geprobeerd.
- Bij de Megaplants zag ik "gratis" niet op elke pagina staan. Controleer dat op Fab.
