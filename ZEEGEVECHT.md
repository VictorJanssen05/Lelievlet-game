# Zeegevechten: piraten in lelievletten

*Versie 1, 23 december 2026. Dit is het hart van het spel. Casper: "Wat me het allervetste lijkt, is een soort piratengame."*

Je bouwt je vlet om tot piratenboot, met een kanon of een slingshot voorop. Je jaagt op piraten en op andere spelers, schiet ze lek, entert ze en neemt hun buit mee. De boten zeilen de hele tijd met echte vaarphysics. Dat heeft bijna geen ander spel.

Alle getallen zijn beginwaarden om mee te gaan spelen, tenzij er staat dat ze gemeten of uitgerekend zijn.

## 1. Zo gaat een gevecht

| Tijd | Wat er gebeurt |
|---|---|
| 0 min | Je ziet een zwart zeil achter het riet. Jij zeilt, je vriend laadt het kanon |
| 2 min | Je snijdt hem de pas af. Eronder of erboven langs? Wie aan de loefkant zit, pakt de ander zijn wind af |
| 3 min | 40 meter. Je vriend schiet. Raak, vlak onder de waterlijn |
| 3,5 min | Hij schiet terug. Er zit een gat in jullie boot. Hozen of doorschieten? |
| 4,5 min | Hij ligt diep en is traag. Je draait langszij en gooit de enterhaak |
| 5 min | Zwaardvechten op een dek dat meebeweegt. Pas op voor de giek |
| 6 min | De buit is van jullie, als niemand het gehoord heeft |

## 2. Varen als wapen

- **Je kunt niet recht achter iemand aan.** Twee vletten zijn even snel. Je moet voorspellen waar hij heen gaat.
- **Wind afpakken werkt echt.** Vaar je aan de loefkant dicht langs een ander, dan krijgt hij vuile wind en wordt hij langzamer. Dat zit al in de physics van het vletspel.
- **Waar je schiet, hangt af van je koers.** Het kanon staat voorop en draait 60 graden naar elke kant. Ligt de ander dwars van je of achter je, dan moet je eerst draaien.
- **Schuin liggen telt mee.** Bij helling komt de ene kant hoger uit het water en de andere kant lager. Een gat net boven de waterlijn lekt pas als je die kant op helt. Ga je overstag, dan stopt het lek, of begint het juist.
- **Ondiep riet is een schuilplaats.** Zwaard omhoog en erin.

**Al geprobeerd:** ik heb de computerstuurman uit het vletspel laten jagen op een vlet die een ronde zeilt. Vanaf vier startplekken kwam hij in 80 tot 200 seconden binnen 40 meter, eerlijk zeilend met dezelfde wind. Stuurt hij recht op je af in plaats van je de pas af te snijden, dan duurt het bijna 5 minuten. Deze proef draait voortaan mee in `vletspel/tests/test_boten.gd`.

## 3. Wapens aan boord

Er past één groot wapen op je voordek.

| | **Slingshot** | **Kanon** |
|---|---|---|
| Krijg je | Vroeg: uit een kist, of maken van hout, touw en leer | Later: uit een zwarte kist, van een sterke piraat of van de eindbaas |
| Weegt | 15 kg | 60 kg, dus je boot ligt voorop dieper |
| Laden | 2,5 s | 6 s, met kruit en kogel |
| Goed bereik | tot 30 m, met een flinke boog | tot 50 m, bijna recht |
| Raakt | Mensen en zeil. Maakt geen gat in de romp | De romp: één gat per rake kogel |
| Schiet met | Stenen, vuurpotten, netten | Kogels, en schroot tegen mensen |

**Uitgerekend:** een kanonkogel van 70 m/s doet 0,6 seconde over 40 meter en zakt dan 1,6 meter. Je moet dus vóór hem richten en iets hoger. De terugslag remt een vlet maar 0,08 m/s. Hij geeft wel een duidelijke zwieper opzij.

## 4. Schade: lek schieten in plaats van een levensbalk

Een boot heeft geen levenspunten. **Er komt echt water in, en de physics doet de rest.**

| Gaten van 5 cm, 20 cm onder water | Water erin | Vol na | Met één die hoost |
|---|---|---|---|
| 1 | 2,3 liter per seconde | ruim 3 minuten | Je wint |
| 2 | 4,7 liter per seconde | anderhalve minuut | Je houdt het net bij |
| 3 | 7 liter per seconde | 1 minuut | Je verliest, na bijna 4 minuten |

*Uitgerekend met de gewone formule voor water door een gat. Vol is 450 kg, dat getal komt uit het vletspel. Een emmer hoost bij ons 5 liter per seconde.*

- **Dichten:** plank erop, 4 seconden bij het gat blijven. Dan vecht en hoos je dus even niet.
- **Vol is niet weg.** Een lelievlet heeft luchtkasten en blijft drijven. Je ligt stil, je kanon is nat en iedereen kan aan boord.
- **Zeil:** gaten maken je langzamer. Een vuurpot kan het zeil laten branden. Met water blus je het.
- **Roer en mast** gaan in de eerste versie niet kapot.

## 5. Enteren

1. Kom binnen 6 meter en gooi de **enterhaak**.
2. De lijn trekt de boten naar elkaar toe. Dat is een echte trekkracht, dus je bootsnelheid telt.
3. De ander kan de lijn **doorhakken** in 2 seconden.
4. Lig je langszij, dan **spring** je over. Mis je, dan lig je in het water.
5. Aan boord vecht je met alles uit [GEVECHT.md](GEVECHT.md).

De giek blijft gevaarlijk: laat de stuurman hem overkomen, dan ligt iedereen die niet bukt in het water.

**Heb je gewonnen**, dan pak je wat in de kist aan boord ligt. Je mag de boot ook meenemen, met hem op sleeptouw of iemand aan het roer. **Wie zijn vlet kwijt is, krijgt bij zijn basis altijd weer een kale vlet.** Anders kun je niet meer meedoen.

## 6. De werf: je boot verbeteren of een betere kopen

Op de werf bij de haven leg je aan en kies je wat je wilt. Hoe je aan munten komt, staat in [SURVIVALPLAN.md, 7.5](SURVIVALPLAN.md#75-muntjes-verkopen-en-slopen).

**Boten.** Een betere boot heeft meer plekken voor verbeteringen. Hij is niet vanzelf sneller.

| Boot | Munten | Plekken | Bijzonder |
|---|---|---|---|
| **Kale vlet** | Gratis | 1 | Krijg je altijd weer, ook als je alles kwijt bent |
| **Stevige vlet** | 300 | 3 | Genoeg voor een kanon en een borstwering |
| **Piratenvlet** | 900 | 5 | Zwarte romp, zwart zeil |
| **Lelieschouw** | 1.500 | 6 | Andere boot: sneller op halve wind in onze test, maar breder. Komt later |
| **Avontuur** | Niet te koop | | Die moet je samen vlottrekken. Komt later |

**Verbeteringen.** Je betaalt munten én materiaal. Alles heeft gewicht, en dat voel je in het zeilen.

| Verbetering | Munten | Materiaal | Plekken | Doet | Nadeel |
|---|---|---|---|---|---|
| **Slingshot** | 60 | 8 hout, 6 touw | 1 | Schieten op mensen en zeil | 15 kg voorop |
| **Kanon** | 400 | 6 hout, 30 ijzer | 2 | Gaten schieten | 60 kg voorop |
| **Houten borstwering** | 80 | 24 hout, 4 touw | 1 | Je zit half achter dekking | 40 kg, en je ligt lager |
| **IJzeren platen** | 200 | 4 hout, 24 ijzer | 1 | Kleinere gaten | 80 kg, je trekt trager op |
| **Grotere kist** | 60 | 16 hout, 4 touw | 1 | Meer buit mee | Hoe voller, hoe trager |
| **Tweede emmer** | 10 | 4 hout | geen | Twee mensen kunnen hozen | Geen |
| **Zeil in je eigen kleur** | 15 | 2 touw | geen | Iedereen weet wie eraan komt | Iedereen weet wie eraan komt |

- **Heb je al een kanon of slingshot gevonden?** Dan zet de werf hem er gratis op.
- **Er is geen verbetering "vaart 10% sneller".** Wil je sneller, gooi dan iets overboord of zeil beter.
- **Boot kwijt?** Je begint weer met de kale vlet. Een boot die je al eens gekocht had, koop je terug voor een derde van de prijs. De verbeteringen ben je kwijt, want die heeft de ander nu.
- **Gekaapte piratenvlet?** Sleep hem naar de werf voor 120 munten, of haal zijn kanon eraf.

## 7. Piraten van de computer

| Soort | Waar | Bemanning | Gedrag |
|---|---|---|---|
| **Strandjutters** | Rustige water | 1 of 2, slingshot | Vallen alleen aan als je veel buit hebt, vluchten bij één gat |
| **Zwarte zeilen** | Middengebied | 2 of 3, kanon | Snijden je de pas af, enteren als je langzaam wordt |
| **De Kapitein** | Bij het donkere bos | 4, kanon en platen | Baas op het water. Laat zijn kanon achter |

Ze varen met dezelfde physics en dezelfde wind als jij. Ze schieten eerst mis: het eerste schot is altijd een waarschuwing. Is er niemand binnen 300 meter, dan rekent het spel ze niet uit.

## 8. Tegen andere spelers

- **Iedereen buiten je eigen bemanning kun je aanvallen**, altijd en overal. Je eigen bemanning kun je geen pijn doen.
- **De server beslist** of een kogel raak is. Kogels vliegen langzaam genoeg om dat eerlijk te doen.
- **Uitloggen helpt niet.** Je boot blijft na een gevecht nog 60 seconden liggen.
- **Je buit is te zien.** Wie veel bij zich heeft, ligt dieper. Dat hoeven we niet te verzinnen, dat doet het water.

De rest over doodgaan en buit staat in [GEVECHT.md, hoofdstuk 10](GEVECHT.md#10-samen-en-tegen-elkaar-vechten).

## 9. Zo bouwen we het

| Onderdeel | Hoe | Al klaar? |
|---|---|---|
| Varen | De lichte vaarphysics van het vletspel, naar C++ | Voorbeeld en controlewaarden staan op deze branch |
| Piratenstuurman | `ai_skipper.gd` uit het vletspel, plus "snij de pas af" | Werkt in Godot, moet naar C++ |
| Water in de boot | Extra gewicht aan de goede kant, plus gaten | De volledige physics kent water aan boord. In de lichte moeten we het toevoegen |
| Kogels | Een vaste baan: snelheid en zwaartekracht. De server rekent | Nieuw, klein |
| Enterhaak | Een lijn die trekt, zoals het slepen in het vletspel | Voorbeeld in `sleep.gd` |
| **Vechten op een bewegend dek, met internet** | Je plaats wordt bijgehouden ten opzichte van de boot, niet van de wereld | **Het moeilijkste stuk.** Op het forum van Unreal klagen veel makers over schokkende spelers op bewegende vloeren. Daarom proberen we dit al in week 2 |

**Eerst zonder mooi beeld.** Twee vletten, vlak water, een kanon dat een bal schiet. Is dat al leuk, dan wordt de rest dat ook.

## 10. Bronnen

- [Zeegevechten in Sea of Thieves](https://seaofthieves.wiki.gg/wiki/Naval_Combat): gaten onder de waterlijn, planken, hozen en enteren
- [Uitleg wedstrijdzeilen van de Katwijkse Zeeverkenners](https://katwijksezeeverkenners.nl/wp-content/uploads/2015/07/wedstrijdzeilen.pdf): vuile wind, wind afnemen en dekken
- Unreal-forum: [spelers die schokken op een bewegende vloer](https://forums.unrealengine.com/t/multiplayer-how-to-get-smooth-character-interpolation-on-moving-platforms-without-jittering/108500) en [varen met meer spelers](https://forums.unrealengine.com/t/multiplayer-simulating-boat-physics-for-a-multiplayer-game/122209) (alleen de koppen gelezen)
- Watergewicht, luchtkasten en slepen: `vletspel/scripts/physics/`
