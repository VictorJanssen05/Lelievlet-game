# Overdracht van de survivalgame

*23 december 2026. Voor wie hier zonder voorgeschiedenis begint, mens of Claude.*

Dit bestand bevat alles wat eerder alleen in het geheugen van het vorige project stond. De uitwerking staat in de plannen. Spreekt iets elkaar tegen, dan geldt wat de opdrachtgever het laatst zei, daarna [MAANDPLAN.md](MAANDPLAN.md), daarna de andere plannen.

**Deze repo is openbaar.** Zet hier geen namen, mailadressen, mappaden of pc-gegevens van mensen in.

## 1. Besloten door de opdrachtgever

**Het spel**
- Een tweede spel naast het vletspel: multiplayer, in de Biesbosch, in **Unreal Engine 5**, met dezelfde boten en vaarphysics.
- **Het hart is een piratengame in vletten.** Kanon of slingshot op je vlet, enteren, rondvarende piraten van de computer en andere spelers aanvallen, met de zeilphysics.
- Een skilltree zoals in Assassin's Creed: per level nieuwe abilities en sterkere aanvallen.
- Vlot vechten: snel ontwijken, veel aanvallen en abilities.
- **Altijd PvP.** Iedereen zit op één open kaart en heeft een eigen basis.
- Ga je dood, dan vallen je spullen in een ton of zak die iedereen kan pakken.
- Eén hongerbalk. Is die leeg, dan verlies je langzaam gezondheid.
- Sterke en zwakke gebieden met verborgen eindbazen. Monsters doen alleen iets als er een speler in de buurt is.

**Buit, munten en bases**
- Kisten op willekeurige plekken met wapens, een boog of materiaal. Verslagen rondlopende NPC's geven buit naar hun level.
- Een werf waar je je boot verbetert of een betere koopt met munten. Munten krijg je door anderen te verslaan, te ruilen en oude wapens te verkopen. Wapens kun je ook slopen voor materiaal.
- De steiger van de werf is een veilige plek.
- Een basis leegroven als niemand van die bemanning speelt: **voor nu nee, maar dat moet later op ja kunnen.** De schakelaar staat in `data/spelregels.csv`.

**Beeld en snelheid**
- Het uiterlijk gaat richting de nieuwste Assassin's Creed. Verfijnen mag later.
- Een gloednieuwe pc haalt 60 fps op max. Low is speelbaar op een laptop zonder losse videokaart. Niet iedereen hoeft op low te spelen.

**Hoe we werken**
- Twee of drie mensen werken tegelijk, met **3 Claude Pro-accounts, één maand**. Daarna moet de basis staan en werken de belangrijkste mechanics een beetje.
- Zo min mogelijk tokens en zoveel mogelijk bestaand, gratis of open source materiaal. De kaart mag zelfgemaakt zijn.
- Eerst de vechtmechanics, daarna de rest.
- **Eerst lokaal bouwen, later pas naar GitHub pushen**, met een mappenstructuur die daar goed in past.
- Plannen in markdown.
- Het spel blijft los van het vletspel: `survival` en `main` nooit samenvoegen, en wie aan het vletspel werkt leest deze branch niet. **Wijzigingen aan de vaarphysics van het vletspel moeten hier wel doorkomen.**
- Raadpleeg bij zeiltechniek en manoeuvres online zeilbronnen, zoals "De grote leidraad voor zeilers" van Hoefnagels en CWO-materiaal.
- Draai de parkoers- en oefeningentests van het vletspel niet. `vletspel/tests/test_boten.gd` hoort daar niet bij en mag wel.

## 2. Onze keuzes, nog niet bevestigd

Hier heeft de opdrachtgever niet zelf ja op gezegd. Verander ze gerust als die iets anders wil.

- De eerste maand gebruiken we de **lichte** vaarphysics (ongeveer 1.000 regels) in plaats van de volledige (ongeveer 4.800).
- Levels tellen tegen andere spelers voor hooguit 20% mee. Wapens tellen helemaal mee.
- Een betere boot heeft meer plekken voor verbeteringen en is niet sneller.
- Zelf wapens maken komt pas na de eerste maand.
- Er komt een **aparte besloten repo** voor het Unreal-project, omdat materiaal van Fab, Megascans, Paragon en Mixamo niet in een openbare repo mag. Voorgestelde naam: `biesbosch-survival`.
- Unreal Engine 5.9. Rolverdeling Unreal, Boten en Spelregels. Middel is het echte spel, zonder Lumen.
- Spelregels en vaarphysics in gewone C++ met tests. In Unreal alleen de laag eromheen.
- Werktitel "Zwart Water".
- Alle getallen over schade, kansen en prijzen zijn beginwaarden.

## 3. Wat er af is

| Wat | Waar | Getest |
|---|---|---|
| Zes plannen | `MAANDPLAN.md` (gaat voor), `STAPPENPLAN.md`, `ZEEGEVECHT.md`, `GEVECHT.md`, `PRESTATIES.md`, `SURVIVALPLAN.md` | Links kloppen |
| Buit, prijzen en schakelaars | `data/` | Nagerekend met `tools/reken_buit.py`, `tools/reken_munten.py` en `tools/reken_gevecht.py`; geen manier om gratis munten te maken |
| Boten uit het vletspel, automatisch bijgehouden | `vletspel/`, via `.github/workflows/survival.yml` op `main` | `test_boten.gd` groen, ook een computerpiraat die een vlet de pas afsnijdt |
| **Stap C1a:** lichte vaarphysics in C++ | [`kern/`](kern/README.md), commit `dd95c30` | Krachten en twee proeftochten gelijk aan het vletspel, met g++ en clang++ op Linux. **Nog niet met Visual Studio op Windows** |

Er is nog niets in Unreal gebouwd vanaf deze branch, en er is nog niets aan snelheid gemeten. Alle getallen in `PRESTATIES.md` zijn schattingen en bronnen van anderen.

## 4. Volgende stappen

1. **Projectmap en Unreal-project** (stappen 0.1 tot en met 0.3 in `STAPPENPLAN.md`). Neem de plannen, `data/`, `tools/reken_*.py` en `kern/` mee. `vletspel/` blijft hier: dat is een automatische kopie.
2. **Z1: gaten, hozen en het kanon** in `kern/`. Nog niet begonnen, er staat geen code. Zie hoofdstuk 5.
3. **Z3: de piratenstuurman** in C++, naar `vletspel/scripts/ai/ai_skipper.gd`. Voorbeeld van het afsnijden: `_piraat()` in `vletspel/tests/test_boten.gd`.
4. **A1:** de testhal voor het vechten, in Unreal.

Z1 en Z3 kunnen zonder Unreal, dus ook in een cloudomgeving. Unreal zelf draait daar niet; dat werk gebeurt op een eigen pc.

## 5. Voorwerk voor Z1

Alleen uitgezocht, nog niet gebouwd of getest:

- **Lading als puntgewicht.** De kern rekent de bemanning al als losse gewichten met een plaats. Kanon, buit en water kunnen op dezelfde manier mee in gewicht, traagheid en helling. Zonder lading moeten de controlewaarden precies gelijk blijven.
- **Water loopt naar de lage kant.** Dat maakt de boot minder stabiel. Voorbeeld: `step_bilge()` in `vletspel/scripts/physics/hull_hydrostatics.gd`. Water over het boord staat in `step_flooding()`. Vol is daar 450 kg. Let op: hozen gaat daar met 24 kg per seconde, ons plan zegt 5.
- **Let op, "vol ligt stil" gaat niet vanzelf.** 450 kg water laat de vlet volgens de lichte kern maar ruim 6 cm zakken, en die kern remt een diepere boot nog niet af. Dat moet er dus bij, deels als spelregel.
- **De terugslag** van 0,08 m/s uit het plan hoort bij een kogel van ongeveer 1,4 kg. De "duidelijke zwieper opzij" komt met de hand gerekend maar op 1 à 2 graden uit. Reken dat na voordat je erop bouwt.
- **Klaar als:** een vlet met drie gaten in ongeveer een minuut vol is, en je hem met één gat drijvend houdt.

## 6. Bekende fout

In de lichte physics van het vletspel duwt de extra weerstand door helling bij **achteruit varen** de verkeerde kant op (`r_heel` in `scripts/physics4/p4_hull.gd`). Het effect is klein. De C++-kern doet bewust hetzelfde, anders klopt de controle niet. Herstel het eerst op `main`, ververs dan de controlewaarden en daarna de kern.

## 7. Nog open

- Mag de besloten repo er komen, en onder welke naam?
- Wie doet Unreal, Boten en Spelregels, en wie heeft een pc met een goede videokaart? Bouwen in Unreal gaat niet prettig zonder.
- De vragen in [GEVECHT.md, hoofdstuk 14](GEVECHT.md) en [SURVIVALPLAN.md, hoofdstuk 17](SURVIVALPLAN.md). Bij elke vraag staat wat we doen als er geen antwoord komt.
- De licentie van Hearthwake, een voorbeeldproject uit het plan, is niet gecontroleerd. Gebruik er niets uit voordat dat gebeurd is.
- In de cloudomgeving van het vorige project waren PDOK, Poly Haven, Quaternius en OpenGameArt geblokkeerd. Haal dat materiaal op een eigen pc op, of zet die sites open in de instellingen van de omgeving.
