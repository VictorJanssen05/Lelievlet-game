# Vechten

*Uitwerking van de vechtmechanics. Versie 1, 23 december 2026. Voor Casper, geschreven door Claude.*

Dit is het eerste stuk van het plan dat helemaal is uitgewerkt, zodat jij erop kunt reageren voordat er iets gebouwd wordt. De rest van het spel staat in [SURVIVALPLAN.md](SURVIVALPLAN.md), en wie wat bouwt in [STAPPENPLAN.md](STAPPENPLAN.md).

**Weinig tijd? Lees hoofdstuk 1 en 2 en beantwoord de [vragen onderaan](#14-vragen-aan-casper).**

Alle getallen zijn beginwaarden om mee te gaan spelen. Ze zijn nagerekend met [`tools/reken_gevecht.py`](tools/reken_gevecht.py), maar nog door niemand gevoeld.

## Inhoud

1. [Het idee](#1-het-idee)
2. [Zo gaat een gevecht](#2-zo-gaat-een-gevecht)
3. [Besturing](#3-besturing)
4. [Slaan](#4-slaan)
5. [Verdedigen](#5-verdedigen)
6. [Uithouding, balans en moed](#6-uithouding-balans-en-moed)
7. [Wapens](#7-wapens)
8. [Boogschieten](#8-boogschieten)
9. [Vijanden](#9-vijanden)
10. [Samen en tegen elkaar vechten](#10-samen-en-tegen-elkaar-vechten)
11. [Vechten op en in het water](#11-vechten-op-en-in-het-water)
12. [Is een skilltree een goed idee?](#12-is-een-skilltree-een-goed-idee)
13. [Zo bouwen we het in Unreal](#13-zo-bouwen-we-het-in-unreal)
14. [Vragen aan Casper](#14-vragen-aan-casper)
15. [Gelezen bronnen](#15-gelezen-bronnen)

---

## 1. Het idee

**Vlot, met veel aanvallen, snel ontwijken en abilities.** Dat is de keuze van Casper. En goed kijken wint van hard klikken. Elke vijand laat zien wat hij gaat doen. Wie dat leest en op tijd pareert of ontwijkt, wint snel en ongeschonden. Wie alleen klikt, wint soms ook, maar komt er gehavend uit.

| Je neemt mee uit | Wat |
|---|---|
| Assassin's Creed | Lichte en zware slagen, pareren, ontwijken, gekleurde signalen bij gevaarlijke aanvallen, takken met vaardigheden |
| Valheim | Pareren op het laatste moment laat een vijand wankelen, en dan doe je dubbele schade |
| Ons eigen spel | Vechten vanaf een varende boot, en vijanden die met het getij meekomen |

**Vijf regels**

1. **Je weet altijd waarom je geraakt werd.** Elke aanval kondigt zich minstens een halve seconde van tevoren aan.
2. **Elk wapen speelt anders.** Een beter wapen is niet alleen een hoger getal.
3. **Nooit door een muur van vijanden.** Er vallen er hooguit twee tegelijk dezelfde speler aan.
4. **Jouw scherm heeft gelijk.** Zag jij dat je op tijd pareerde, dan telt dat, ook met een trage verbinding.
5. **Iedereen kan meedoen.** Hoe streng het pareren is, stelt elke speler voor zichzelf in.

## 2. Zo gaat een gevecht

Je staat 's avonds op de steiger met een houten zwaard. Er komt een Verdronkene het water uit, met een hooivork.

| Tijd | Wat je ziet | Wat je doet |
|---|---|---|
| 0 s | Hij kijkt je aan en komt op je af | Je zet hem vast in beeld met lock-on |
| 1,5 s | Hij trekt de vork naar achteren | Je wacht |
| 2,0 s | De vork komt naar voren | **Je pareert.** Een klank, een vonk, hij schrikt terug |
| 2,3 s | Zijn balans is bijna op | Vier snelle slagen |
| 4,5 s | **Hij wankelt**, op één knie | Twee zware slagen, allebei dubbele schade |
| 7 s | Nog één tik en hij zakt uiteen in modder en water | Je raapt het ijzer op dat hij achterlaat |

Met alleen klikken duurt ditzelfde gevecht ongeveer 11 seconden en word je drie keer geraakt. Dat kost ruim de helft van je gezondheid.

## 3. Besturing

| Actie | Muis en toetsenbord | Controller |
|---|---|---|
| Lichte slag | Linkermuisknop | R1 |
| Zware slag (vasthouden is opladen) | Linkermuisknop vasthouden | R2 |
| Blokken (op het laatste moment is pareren) | Rechtermuisknop | L1 |
| Ontwijken (vasthouden is rollen). Buiten een gevecht springen | Spatie | Rondje |
| Vijand vasthouden in beeld | Middelste muisknop | Rechterstick indrukken |
| Boog of speer richten | Rechtermuisknop met boog of speer vast | L2 |
| Vier vaardigheden | 1, 2, 3, 4 | L1 vasthouden en een knop |
| Wapen wisselen | Muiswiel | Pijltjes links en rechts |
| Vriend overeind helpen | E | Vierkantje |

Alle toetsen kun je veranderen.

## 4. Slaan

| Slag | Aanloop | Raakt | Daarna open | Bijzonder |
|---|---|---|---|---|
| **Licht** | 0,15 s | 0,10 s | 0,30 s | Drie achter elkaar vormen een reeks. De derde doet anderhalf keer zoveel schade |
| **Zwaar** | 0,45 s | 0,15 s | 0,50 s | Haalt veel balans weg |
| **Opgeladen** | tot 1,2 s vasthouden | 0,15 s | 0,60 s | Anderhalf keer een zware slag. Breekt een schild |
| **Uit een sprint** | 0,20 s | 0,15 s | 0,45 s | Overbrugt drie meter |
| **Van boven** | tijdens een val | bij landen | 0,60 s | Vanaf een steiger, dijk of mast. Telt als opgeladen |

- **In het stuk "daarna open" ben je kwetsbaar.** Je kunt het afbreken door te ontwijken, niet door nog een keer te slaan.
- **Wapens vegen echt door de lucht.** De punt van je zwaard tekent een boog en wat hij onderweg raakt, is geraakt. Eén slag raakt dezelfde vijand maar één keer.
- **Je voelt dat het raak is.** Beeld en beweging staan 60 tot 90 milliseconden stil, met een klap, spetters modder en een korte trilling in de controller. Dit kleine trucje maakt het verschil tussen "zwaaien" en "slaan".
- **Niet door je eigen bemanning heen.** Je zwaard doet hun niets. Andere spelers raak je wel.

## 5. Verdedigen

| Actie | Hoe | Wat het doet | Kost |
|---|---|---|---|
| **Blokken** | Knop vasthouden, vijand voor je | Een wapen vangt 60% op, een schild 90% | Uithouding: evenveel als de opgevangen schade |
| **Pareren** | Blokken in de laatste **0,20 s** voor de klap | Geen schade, vijand verliest 40 balans | Niets. Je krijgt 10 uithouding terug |
| **Ontwijken** | Kort tikken | Snelle stap, 0,25 s onraakbaar. Twee keer achter elkaar kan, en je kunt er meteen uit slaan | 8 uithouding |
| **Perfect ontwijken** | Ontwijken in de laatste **0,25 s** | De vijand ligt 1,5 s open: anderhalf keer schade | 8 uithouding |
| **Rollen** | Vasthouden | Vier meter weg, ook onder een brede zwaai door | 22 uithouding |

Is je uithouding op terwijl je blokt, dan breekt je verdediging en sta je 1,5 seconde te wankelen.

**Drie signalen**

| Signaal | Betekent | Wat werkt |
|---|---|---|
| Geen kleur, alleen de beweging | Gewone klap | Alles |
| **Blauw**, met een hoge tik | Een reeks van twee of drie klappen | Pareer ze allemaal. De laatste haalt dubbel zoveel balans weg |
| **Rood**, met een lage dreun | Niet te blokken of te pareren | Ontwijken of rollen |

De kleur komt altijd samen met een geluid en een vorm (blauw een ring, rood een punt), zodat het ook werkt als je kleurenblind bent.

**Drie standen, per speler te kiezen**

| Stand | Pareren | Schade die je krijgt | Vijanden tegelijk op jou |
|---|---|---|---|
| Rustig | 0,30 s | 60% | 1 |
| Normaal | 0,20 s | 100% | 2 |
| Stevig | 0,15 s | 140% | 3 |

Zo spelen een jong broertje en een ervaren gamer in dezelfde wereld, ieder op zijn eigen stand.

## 6. Uithouding, balans en moed

**Uithouding (100)** is je adem. Je gebruikt hem voor slaan, blokken en ontwijken. Rust je een halve seconde, dan komt er 35 per seconde terug. Je hebt dus genoeg voor ongeveer tien lichte slagen.

**Balans** hebben vijanden. Elke klap en elke parade haalt er wat af. Is hij op, dan **wankelt** de vijand 2,5 seconden en doe je **dubbele schade**. Een stevige vijand die nog niet wankelt, vangt een deel van je klappen op. Daarom loont kijken.

**Moed (100)** is de balk voor je vaardigheden.

| Wat je doet | Moed erbij |
|---|---|
| Lichte slag raak | 8 |
| Zware slag raak | 14 |
| Perfect ontwijken | 20 |
| Pareren | 25 |
| Een vriend overeind helpen | 25 |

Een vaardigheid kost 30 tot 60 moed. Moed loopt pas weg als je een minuut niet vecht.

## 7. Wapens

| Wapen | Licht | Zwaar | Balans licht / zwaar | Duur licht / zwaar | Bereik | Waarom je dit kiest |
|---|---|---|---|---|---|---|
| **Houten zwaard** | 10 | 20 | 6 / 20 | 0,55 / 1,1 s | 1,6 m | Om mee te beginnen |
| **IJzeren zwaard** | 18 | 36 | 8 / 24 | 0,55 / 1,1 s | 1,7 m | Allround, beste om mee te pareren |
| **Bijl** | 26 | 52 | 14 / 36 | 0,80 / 1,4 s | 1,5 m | Traag en zwaar. Breekt schilden en hakt ook hout |
| **Speer** | 16 | 30 | 5 / 16 | 0,60 / 1,1 s | 2,4 m | Vijanden op afstand houden. Gooien doet 40. Werkt ook in het water |
| **Pikhaak** | 14 | 26 | 8 / 24 | 0,75 / 1,2 s | 2,8 m | Trekt lichte vijanden en boten naar je toe |
| **Boog** | 12 | 36 | 5 / 20 | 0,4 / 1,0 s | tot 60 m | Zie hoofdstuk 8 |
| **Schild** | 8 | 16 | 10 / 25 | 0,50 / 0,9 s | 1,0 m | In je linkerhand. Blokt 90%, pareert ruimer (0,25 s) maar haalt 25 balans weg in plaats van 40 |
| **Vuurpot** | 25 | | 15 | 0,9 s | gooien | Drie seconden brand op 2 meter rondom. Brandt ook op het water |

**Hoe lang duurt het met één tegenstander?**

| | Slijker | Verdronkene | Bullebak (kleine baas) |
|---|---|---|---|
| Houten zwaard, alleen klikken | 3 s | 11 s, 3 keer geraakt | niet te doen: 24 keer geraakt |
| Houten zwaard, alles pareren | 3 s | 6 s | 43 s |
| IJzeren zwaard, alleen klikken | 2 s | 8 s, 2 keer geraakt | niet te doen: 11 keer geraakt |
| IJzeren zwaard, alles pareren | 2 s | 4 s | 26 s |

Een Slijker sla je dus gewoon weg. Vanaf de Verdronkene moet je leren kijken.

**Wapens slijten niet kapot.** Ze worden bot: na veel gevechten doen ze 20% minder, tot je ze slijpt bij een wetsteen. Een zwaard dat je midden in een gevecht kwijtraakt, vind ik niet leuk en past niet bij "je weet waarom je geraakt werd".

## 8. Boogschieten

- **Spannen duurt 1 seconde.** Los je eerder, dan is de pijl zwakker en valt hij sneller.
- **De pijl vliegt in een boog.** Op 30 meter moet je iets hoger richten. Zijwind duwt hem weg: dezelfde wind waar je op zeilt.
- **Vasthouden kost uithouding.** Na 3 seconden ga je trillen.
- **Zwakke plekken** doen dubbele schade: de ogen van een Bullebak, de lichtende kern van een Slijker.
- **Pijlen raap je terug op.** Ongeveer twee van de drie zijn nog heel.
- **Komt er iemand dichtbij**, dan geeft de boogschutter een duw met de boog (30 balans, geen schade) en stapt weg. Een boogschutter kan dus wel iets, maar wint het niet van dichtbij.

| Pijl | Gemaakt van | Doet |
|---|---|---|
| Gewoon | Wilgenteen, veer, steen | Schade |
| Brandpijl | Plus vet | Brandt drie seconden. Dooft in de regen |
| Stompe pijl | Met een houten kop | Weinig schade, maar haalt 20 balans weg |
| Lijnpijl | Plus lang touw | Legt een lijn naar een boot, boom of steiger |

## 9. Vijanden

Dit zijn de eerste vier. Elk leert je iets nieuws, dus we bouwen ze in deze volgorde. De andere monsters en de bazen staan in [SURVIVALPLAN.md](SURVIVALPLAN.md#10-monsters).

### Slijker: leert je bewegen
50 leven, 30 balans. Komt in groepjes van twee tot vijf.

| Aanval | Aankondiging | Schade | Signaal |
|---|---|---|---|
| Graai | 0,7 s, arm omhoog | 12 | Geen |
| Vastpakken | 0,9 s, zakt in elkaar | 5 per seconde, tot 2 s | **Rood** |

Word je vastgepakt, dan ruk je je los met ontwijken. Een vriend die hem raakt, bevrijdt je meteen. Vuur doet hem de helft extra.

### Verdronkene: leert je pareren
110 leven, 60 balans, vangt 40% op zolang hij stevig staat.

| Aanval | Aankondiging | Schade | Signaal |
|---|---|---|---|
| Stoot met de hooivork | 0,6 s | 18 | Geen |
| Drie halen | 0,5 s, daarna elke 0,5 s | 3 × 10 | **Blauw** |
| Klap van boven | 1,0 s | 30 | **Rood** |

Sommige dragen een staldeur als schild. Pijlen van voren doen dan niets: loop eromheen of sla hem open met een bijl.

### Modderzwijn: leert je de omgeving gebruiken
180 leven, 90 balans, vangt 50% op.

| Aanval | Aankondiging | Schade | Signaal |
|---|---|---|---|
| Stormloop, 12 meter recht vooruit | 1,0 s, schraapt met zijn poot | 30 | **Rood** |
| Kopstoot | 0,5 s | 15 | Geen |

Ga voor een dikke wilg staan en stap op tijd weg. Ramt hij de boom, dan wankelt hij meteen.

### Bullebak: leert je samenwerken
420 leven, 140 balans, vangt 60% op. Kleine baas, zit onder een steiger.

| Aanval | Aankondiging | Schade | Signaal |
|---|---|---|---|
| Grijpen vanuit het water | 0,9 s, luchtbellen | Sleept je mee, 8 per seconde | **Rood** |
| Zwiepen | 0,6 s | 2 × 15 | **Blauw** |
| Onderduiken | | | Komt na 3 s ergens anders boven |

Alleen zijn ogen steken soms boven water. Een boogschutter raakt die, en als hij wankelt trek je hem met de pikhaak de kant op. Alleen lukt het ook, maar dan duurt het lang.

### Hoe vijanden zich gedragen

- **Om de beurt.** Hooguit twee vijanden vallen dezelfde speler tegelijk aan. De rest cirkelt, dreigt of loopt om.
- **Ze komen niet uit het niets.** Wie achter je staat en gaat aanvallen, hoor je. Aan de rand van je beeld licht een streepje op.
- **Ze volgen het water.** Bij eb gaan ze terug. Vluchten naar droog land werkt dus, maar niet bij vloed.
- **Ze reageren op licht en lawaai.** Je kunt langs ze heen sluipen, of ze weglokken.

## 10. Samen en tegen elkaar vechten

**Je bemanning** is de groep waarmee je speelt. Die kun je geen pijn doen. **Iedereen daarbuiten wel, altijd en overal op de kaart.**

| Samen kan | Hoe |
|---|---|
| **Wankelen delen** | Jij maakt hem wankel, je vriend geeft de dubbele klap |
| **Uit een greep bevrijden** | Eén klap op de vijand is genoeg |
| **Aandacht trekken** | Wie het laatst pareerde, heeft de aandacht van monsters. Zo krijgt de boogschutter ruimte |
| **Olie en vuur** | De een gooit een pot met vet, de ander schiet er een brandpijl in |
| **Overeind helpen** | 4 seconden bij je vriend blijven. Hij komt terug met 40 gezondheid |

**Meer spelers betekent meer monsters, niet monsters met meer leven.** Voor elke speler extra komt er ongeveer 60% bij. Alleen bazen krijgen meer leven: de helft erbij per extra speler.

**Tegen een andere speler** *(beginwaarden)*

| Wat | Hoe | Waarom |
|---|---|---|
| Schade | 60% van de schade tegen monsters. Met een ijzeren zwaard sla je iemand in 9 rake slagen neer, minstens 5 seconden | Anders is het voorbij voordat je kunt reageren |
| Sterkere aanvallen uit de skilltree | Tellen tegen spelers samen voor hooguit 20% mee | Level 3 moet van level 10 kunnen winnen |
| Pareren | Voor iedereen 0,20 s. De standen Rustig en Stevig gelden alleen tegen monsters | Eerlijk |
| Wankelen | 1 seconde in plaats van 2,5 | Je moet terug kunnen vechten |
| Net terug | 10 seconden onraakbaar, tot je zelf aanvalt | Geen mensen opwachten bij hun bed |

### Doodgaan en buit

1. Je ligt eerst 20 seconden op de grond. Je bemanning kan je overeind helpen, een vijand kan je afmaken.
2. Daarna word je wakker in je basis, of op het beginstrand als je er geen hebt.
3. **Alles uit je rugzak en je wapens valt in een zak.** Op het water is het een ton die blijft drijven. **Iedereen kan hem pakken**, ook wie jou versloeg.
4. De zak blijft 20 minuten liggen. Jij ziet hem op je kaart.
5. **Level, vaardigheden en kleren houd je altijd.** Je begint dus nooit helemaal opnieuw.

**Vijanden laten ook een zak vallen.** Hoe hoger hun level, hoe beter de buit. De kansen staan in [SURVIVALPLAN.md, 7.4](SURVIVALPLAN.md#74-kisten-en-buit).

Wat thuis in je kist ligt, ben je niet kwijt. Dat maakt het spannend: vaar je met volle buit naar huis, of pak je nog één piraat mee?

### Wie beslist er, met internet ertussen?

| Wat | Wie beslist | Waarom |
|---|---|---|
| Of jij op tijd pareerde of ontweek | Jouw eigen computer. De server controleert of het binnen 0,15 s kan kloppen | Anders voelt het oneerlijk met een trage verbinding |
| Of jouw zwaard raakte | Jouw computer meldt het. De server controleert afstand, richting en tijd | Zelfde reden |
| Hoeveel schade | De server | Dan klopt het voor iedereen |
| Wat vijanden doen | De server | Iedereen ziet dezelfde vijand |
| Vonken, geluid en het korte stilstaan | Jouw computer, meteen | Je mag nooit op internet wachten om iets te voelen |

**Tegen andere spelers is de server strenger.** Hij rekent na waar iedereen stond op het moment van de slag, en gaat hooguit 0,1 seconde mee met jouw scherm. Speelt een van jullie als server, dan heeft die speler altijd een klein voordeel. Onder vrienden is dat goed genoeg. Voor vreemden heb je later een losse server nodig.

## 11. Vechten op en in het water

Kanonnen, lekken en enteren staan in **[ZEEGEVECHT.md](ZEEGEVECHT.md)**. Dit hoofdstuk gaat over vechten met je eigen wapens aan boord.

Dit is wat andere games niet hebben. De boot blijft gewoon varen met de physics van het vletspel terwijl je vecht.

| Situatie | Hoe het werkt |
|---|---|
| **Staan op een varende boot** | Je loopt mee met het dek. Bij veel helling of een hoge golf moet je je vasthouden, anders glijd je |
| **Rollen verdelen** | Eén stuurt, één bedient de fok, de rest vecht. De stuurman kan slaan met één hand, maar niet blokken |
| **Overstag tijdens een gevecht** | De giek veegt alles van het dek wat niet bukt, ook vijanden. De stuurman roept eerst, net als in het echt |
| **Iets hangt aan je boot** | Dat telt als gewicht aan die kant. De boot gaat dus echt scheef hangen |
| **Een ram van de meerval** | De boot krijgt een echte duw en kan een gat oplopen |
| **Zwemmen** | Alleen de speer en een mes werken. Je bent traag: het water is van hen |
| **Aan boord klimmen** | 2 seconden, en dan ben je kwetsbaar. Een vriend maakt er 0,5 van door je hand te pakken |
| **Enteren met de pikhaak** | Trek een andere boot of een vlot langszij |

**Geen enkel wapen of vaardigheid maakt een boot sneller.** Gewicht, water in de boot en een duw van buiten mogen wel, want dat is echte natuurkunde.

## 12. Is een skilltree een goed idee?

**Ja, en hij komt er.** Casper kiest voor een boom zoals in Assassin's Creed: met een hoger level krijg je nieuwe abilities en sterkere aanvallen. Omdat je altijd tegen elkaar kunt vechten, werkt dat verschil volop tegen monsters en maar een beetje tegen spelers.

### Wat andere games laten zien

| Game | Hoe zij het doen | Wat wij ervan leren |
|---|---|---|
| **Enshrouded** (samen overleven, met een grote skilltree) | Twaalf richtingen in één boom. Je punten opnieuw verdelen is goedkoop. Level is van jou, de wereld is van iedereen | Het kan prima samen. Wel klaagden spelers dat één iemand het verhaal kon afmaken terwijl de rest niet online was |
| **Valheim** | Geen punten. Je wordt beter in wat je veel doet | Simpel en eerlijk, maar je kiest niets |
| **Sea of Thieves** | Niemand wordt sterker, je verdient alleen uiterlijk | Nieuwe en oude spelers kunnen altijd samen spelen |
| **Deep Rock Galactic** | Vier vaste rollen die elkaar nodig hebben | Rollen maken samenwerken leuk, maar een groep mag niet vastlopen als er een ontbreekt |
| **Assassin's Creed Shadows** | Een boom per wapen, altijd terug te draaien. Voor hogere vaardigheden moet je ook rustige dingen doen | Ontdekken en helpen moeten ook meetellen |

### Onze zes regels

1. **Nieuwe abilities en sterkere aanvallen.** Tegen monsters maken al je punten samen je tot 50% sterker. Tegen spelers tellen ze voor hooguit 20% mee.
2. **Omruilen is gratis** bij je eigen kampvuur. Je mag dus proberen.
3. **Ervaring is voor je hele bemanning.** Wie achterloopt, krijgt dubbele ervaring tot hij is bijgetrokken.
4. **Niemand is verplicht.** Elke baas en elke deur kan zonder een bepaalde tak. Met de juiste tak gaat het handiger.
5. **Doodgaan kost geen levels.** Je verliest je spullen, nooit wat je geleerd hebt.
6. **Niet alleen vechten levert op.** Ook bouwen, ontdekken, een dier temmen en netjes aanleggen.

### De vaardigheden om mee te vechten

De hele boom staat in [SURVIVALPLAN.md](SURVIVALPLAN.md#12-levels-en-vaardigheden). Dit zijn de acties die je in een gevecht inzet.

| Tak | Vaardigheid | Moed | Wat het doet |
|---|---|---|---|
| **Zwaardvechter** | Uithaal | 40 | Brede slag, raakt alles binnen 2,5 m en haalt 30 balans weg |
| | Schildmuur | 40 | 6 seconden lang half zoveel schade, ook voor wie achter je staat |
| | Haal binnen | 30 | Trekt een vijand van 8 m naar je toe |
| | Dijkbreker | 60 | Klap op de grond: 60 balans weg bij alles binnen 4 m |
| **Boogschutter** | Vuurpijl | 30 | Barst open in vlammen, 2 m rondom |
| | Dubbelschot | 30 | Twee pijlen, twee doelen |
| | Netpijl | 40 | Houdt een vijand 4 seconden vast |
| | Pijlenregen | 60 | 3 seconden pijlen op een cirkel van 5 m |
| **Sluiper** | Verrassingsklap | geen | Drie keer schade op wie je niet zag |
| | Rookpot | 30 | Vijanden zijn je 5 seconden kwijt |
| | Schim | 50 | Een schaduw lokt ze 6 seconden weg |
| **Schipper** | Lantaarnlicht | 30 | Verblindt alles voor je, 2 seconden |
| | Alle hens | 60 | De hele groep krijgt zijn uithouding terug |
| **Griendwerker** | Vloedmuur | 40 | Muur van wilgentenen, 4 m breed, 12 seconden |
| | Strik | 30 | Val die de eerste vijand laat wankelen |

Je zet er vier klaar en wisselt ze in je kamp.

### Andere ideeën die erbij kunnen

| Idee | Zoals in | Bij ons |
|---|---|---|
| **Insignes** | Scouting zelf | Naast de boom. Leg 20 knopen en je krijgt het insigne Knopen, dat je op je blouse draagt. Een klein voordeel, zoals sneller vastleggen. **Dit vind ik zelf het beste idee van de lijst** |
| **Uitgerust zijn** | Valheim | Samen bij het kampvuur zitten geeft een uur lang meer uithouding. Hoe gezelliger je basis, hoe langer |
| **Vaste taken aan boord** | Sea of Thieves | Roer, fok, uitkijk en hozen. Je wisselt wanneer je wilt |
| **Drankjes en eten** | Veel survivalgames | Snert tegen de kou, wilgenbast tegen pijn |
| **Sluipen met licht en schaduw** | Assassin's Creed Shadows | Lantaarn uit, zeil gestreken, door het riet |
| **Klimmen en slingeren** | Assassin's Creed | Met lijnpijl en pikhaak: van mast naar boom naar uitkijktoren |
| **Een maat die meegaat** | Veel games | Een hond die monsters ruikt, of een tamme kraai die vooruit vliegt |
| **Monsters verzwakken met kennis** | Boek vol wezens | Doctor Noor ontleedt wat je meebrengt en vertelt je de zwakke plek |
| **Wapens met een eigen kunstje** | Assassin's Creed | Elk bijzonder wapen heeft één eigenschap, zoals een bijl die vonken geeft |
| **Schatkaarten** | Sea of Thieves | Oude smokkelkaarten met kruispeilingen, die je echt met een kompas oplost |

## 13. Zo bouwen we het in Unreal

### Wat er al bestaat en wat wij erin stoppen

| Onderdeel | Kant-en-klaar | Zelf doen |
|---|---|---|
| **Lopen, rennen, klimmen, springen** | Game Animation Sample van Epic: meer dan 500 gratis bewegingen, met Motion Matching | Aansluiten op ons figuur |
| **Zwaardbewegingen** | Paragon-figuren van Epic (gratis, bijvoorbeeld Greystone met 154 bewegingen) en Mixamo (gratis) | Uitkiezen, inkorten, ombouwen naar ons skelet |
| **Boogbewegingen** | Paragon Sparrow (gratis, 152 bewegingen) | Hetzelfde |
| **Geraakt worden, vallen, eenvoudig vuistgevecht** | De Combat-variant in de standaardsjablonen van Unreal: reeks, tegenstanders, levensbalk | Als eerste proefopstelling |
| **Vaardigheden, schade, uithouding, moed** | Gameplay Ability System, zit in Unreal | Onze regels en getallen erin |
| **Gedrag van vijanden** | StateTree, zit in Unreal | De aanvallen uit hoofdstuk 9 en "om de beurt" |
| **Gezichten en mensen** | MetaHuman, gratis onder een miljoen dollar omzet | Kleding: scoutingblouse, das, oliejas |
| **Eerste monsters** | Paragon heeft monsters en "Minions and Jungle Creeps". Fab geeft elke twee weken andere spullen gratis weg | Tijdelijk. De Bullebak en de Waterwolf maken we zelf |
| **Voorbeeldcode** | [Action Roguelike](https://tomlooman.com/unreal-engine-sample-game-action-roguelike) (samen spelen, in C++) en [GASDocumentation](https://github.com/tranek/GASDocumentation) (MIT) | Lezen en leren, niet klakkeloos overnemen |

**Let op**

- Welk wapen elk Paragon-figuur draagt, weet ik uit mijn hoofd. De winkelpagina's noemen het niet. **Stap 1 is dus: alles in Unreal bekijken en een lijst maken.**
- Paragon mag alleen in Unreal-games. De naam Paragon mag je niet gebruiken om reclame te maken. De pagina van Sparrow noemt Unreal tot en met 5.3, dus in 5.9 moeten we het eerst proberen.
- Van Mixamo mag je de losse bestanden niet verspreiden. Binnen je eigen team delen mag. Ook daarom hoort het Unreal-project in een **besloten** repo.
- Gratis blok- en parreerbewegingen die mooi genoeg zijn voor jouw doel zijn waarschijnlijk het lastigst. **Als je ergens geld aan uitgeeft, dan aan één goed zwaardpakket.**

### Hoe de code in elkaar zit

- **Regels in C++, uiterlijk in Blueprint.** C++ is tekst: dat kun je samenvoegen in Git en Claude kan het goed lezen. Blueprints zijn dat niet.
- **Alle getallen in één tabel** (`DT_Wapens`, `DT_Vijanden`), ingelezen uit een CSV. Balans aanpassen kan dus zonder code.
- **Elke aanval is een montage met drie stukken**: aanloop, raak, open. Het stuk "raak" zet de veeg van het wapen aan.
- **Schade komt pas na het akkoord van de server.** Het Gameplay Ability System kan een actie vooruit laten lopen, maar schade die al is uitgedeeld kan het niet terugdraaien. Vonken en geluid gaan wel meteen.
- **Begin met één speler als server** (listen server). Dat werkt met de gewone Unreal. Een losse server vraagt dat we Unreal zelf bouwen, dus dat komt later.

### Wanneer is het goed?

We meten dit op een speelavond, met mensen die het nog niet kennen:

| Vraag | Goed als |
|---|---|
| Snapt iemand pareren zonder uitleg? | Binnen 5 minuten de eerste gelukte parade |
| Is het te doen? | 30 tot 50% van de pogingen lukt na een half uur |
| Voelt het eerlijk? | Bij 8 van de 10 klappen kan iemand zeggen wat er misging |
| Is klikken te sterk? | Wie alleen klikt, verliest van drie Verdronkenen |
| Voelt het goed met internet ertussen? | Pareren lukt met 100 ms vertraging even vaak als zonder |

## 14. Vragen aan Casper

Bij elke vraag staat wat ik doe als je niets zegt.

1. ~~Hoe snel moet het zijn?~~ **Beantwoord:** vlot, snel ontwijken, veel aanvallen en abilities.
2. **Hoe heftig mag het eruitzien?** Bloed, of modder en water? *Nu: geen bloed. Dan kunnen ook jongere scouts meedoen.*
3. **Is pareren de kern, of liever ontwijken?** *Nu: allebei, met pareren als sterkste.*
4. ~~Mag je tegen elkaar vechten?~~ **Beantwoord:** ja, altijd. Alleen je eigen bemanning niet.
5. **Klopt "hooguit twee tegelijk op jou"**, of wil je echt overspoeld worden? *Nu: twee.*
6. **Welk wapen mis je?** Iets van jullie eigen boot of kamp, zoals een peddel, een bijltje of een roeispaan?
7. **Welke vijand wil je het liefst als eerste?** *Nu: de Slijker, omdat die het makkelijkst te maken is.*
8. **Insignes naast de skilltree, ja of nee?** *Nu: ja.*

## 15. Gelezen bronnen

Geraadpleegd op 23 december 2026.

- Assassin's Creed Shadows: [uitleg van het vechten door Ubisoft](https://www.ubisoft.com/en-us/game/assassins-creed/news/1zutGco21KjZ5PUe6EYnpf/assassins-creed-shadows-combat-gameplay-overview). De nieuwste game is de herbouwde Black Flag van juli 2026, met [vernieuwd vechten](https://www.gamesradar.com/games/assassin-s-creed/assassins-creed-black-flag-resynced-releases-in-july-and-has-been-rebuilt-from-the-ground-up-with-a-reworked-combat-system-new-quests-and-storylines-and-more/)
- Enshrouded: [de makers over het gedeelde verhaal](https://enshrouded.com/en-US/news/on-quest-progression) en [de klachten erover](https://www.gamesradar.com/enshrouded-players-frustrated-to-discover-that-one-player-can-progress-quests-for-everyone-on-the-survival-rpgs-16-person-servers-even-if-youre-not-actually-online)
- Valheim: [pareren](https://shockbyte.com/nl/blog/valheim-how-to-parry-like-a-pro) en [vaardigheden](https://gamever.io/knowledge-base/valheims-skill-system-all-21-skills-and-what-a-level-is-worth)
- Sea of Thieves: [hoe je er vooruitkomt](https://www.windowscentral.com/microsoft-puts-sea-thieves-progression-mechanics-spotlight)
- Onderzoek naar het eerlijk maken van spellen met verschil in niveau: [doi 10.1145/3613904.3642441](https://doi.org/10.1145/3613904.3642441)
- Epic: [Combat-variant in de sjablonen](https://www.unrealengine.com/en-US/news/updated-game-templates-for-unreal-engine-5-6available-now), [Game Animation Sample](https://www.unrealengine.com/blog/game-animation-sample), [Paragon](https://www.unrealengine.com/en-US/paragon) en de [lijst met figuren](https://forums.unrealengine.com/t/12-million-worth-of-paragon-assets-released-updated/108140)
- Winkelpagina's van [Greystone](https://docs.unrealengine.com/marketplace/ja/product/paragon-greystone?lang=ja) en [Sparrow](https://docs.unrealengine.com/marketplace/ja/product/paragon-sparrow)
- [Mixamo: vragen over de licentie](https://community.adobe.com/questions-696/mixamo-faq-licensing-royalties-ownership-eula-and-tos-589400) (bericht uit 2022, dus vlak voor gebruik nog eens nakijken)
- [Gratis spullen op Fab, elke twee weken nieuw](https://forums.unrealengine.com/t/fab-limited-time-free-content/2738884/10)
