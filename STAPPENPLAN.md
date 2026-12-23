# Stappenplan: met 2 of 3 mensen tegelijk

*Versie 3, 23 december 2026. Hoort bij [MAANDPLAN.md](MAANDPLAN.md), [GEVECHT.md](GEVECHT.md), [PRESTATIES.md](PRESTATIES.md) en [SURVIVALPLAN.md](SURVIVALPLAN.md).*

Er zijn drie sporen die los van elkaar kunnen beginnen. Ieder kiest er één en werkt in zijn eigen mappen, zodat je elkaar niet in de weg zit. Op vier momenten komt alles samen.

**De eerste maand volgen we [MAANDPLAN.md](MAANDPLAN.md)**, met drie Pro-accounts. Dat bepaalt de volgorde, wie wat doet en wat er niet in komt. De sporen hieronder zijn de volledige lijst, ook voor daarna. In die maand slaan we B2, B4 en B5 over: mooi maken en eb en vloed komen later.

## Wie doet nu wat

Zet je naam erbij als je begint en haal hem weg als je klaar bent. Dit is de eerste plek waar je kijkt.

| Spoor | Wie | Bezig met | Sinds |
|---|---|---|---|
| A. Vechten | | | |
| B. Wereld en beeld | | | |
| C. Boten en physics | | | |

## In het kort

| | **A. Vechten** | **B. Wereld en beeld** | **C. Boten en physics** |
|---|---|---|---|
| Je maakt | Figuur, zwaard, boog, vijanden | De kaart, bomen, water, licht | Varen in Unreal, precies zoals in het vletspel |
| Je werkt in | Een lege testhal | De echte kreek | Losse code zonder Unreal, daarna een plugin |
| Past bij je als | Je houdt van games die lekker aanvoelen | Je oog hebt voor hoe iets eruitziet | Je de physics van het vletspel kent |
| Pc nodig | Gewone game-pc | **De snelste pc van het team** | Begint op elke pc |
| Hoeveel Claude alleen kan | De helft: code wel, gevoel niet | Een kwart: kaart wel, smaak niet | Bijna alles van C1 tot en met C4 |

**Met z'n drieën in de eerste maand:** Unreal, Boten en Spelregels. Zie [MAANDPLAN.md](MAANDPLAN.md#4-wie-doet-wat). Daarna kan ieder een spoor nemen.

**Met z'n tweeën:** de een werkt in Unreal, de ander maakt alle regels en de vaarphysics als gewone code.

**Casper** heeft een laptop zonder losse videokaart. Bouwen in Unreal gaat daar niet prettig op. Spoor C past dan het best, met Claude, en hij beslist over het vechtgevoel en meet low. A en B zijn voor wie een goede videokaart heeft.

**Wat kan morgen al beginnen, zonder op elkaar te wachten?** A1, B1 en C1. Alle drie.

---

## Stap 0: klaarzetten (één persoon, één keer)

Dit doet degene met de snelste pc. De anderen kunnen intussen al aan A1, B1 en C1 werken.

- [ ] **0.1 Besloten repo maken.** Bijvoorbeeld `biesbosch-survival`. Waarom een aparte, staat [hieronder](#waarom-een-aparte-besloten-repo). *Klaar als:* iedereen erin kan en Claude er toegang toe heeft.
- [ ] **0.2 Unreal-project maken.** Unreal Engine 5.9, sjabloon Third Person met de **Combat**-variant, als **C++**-project. *Klaar als:* je figuur loopt en slaat.
- [ ] **0.3 Git LFS aanzetten, met sloten.** Voor `.uasset` en `.umap`. *Klaar als:* twee mensen hetzelfde bestand niet tegelijk kunnen aanpassen.
- [ ] **0.4 "One File Per Actor" aanzetten** voor elke map. Dan is elk voorwerp in de wereld een eigen bestand en kun je met z'n tweeën in dezelfde kaart werken.
- [ ] **0.5 Claude koppelen aan Unreal** ([zo doe je dat](#claude-aan-unreal-koppelen)). *Klaar als:* Claude op jouw pc een blokje in de kaart zet.
- [ ] **0.6 Mappen aanmaken** ([de indeling](#mappen)) en een `CLAUDE.md` met de regels uit dit bestand.

## Stap P1: de laptopproef (meteen na stap 0)

- [ ] **P1 Meten of low kan.** Een stuk oever met bomen, riet, water, een vlet en vijf vijanden, als los programma op Caspers laptop. Wat erin moet en wat we met de uitslag doen, staat in [PRESTATIES.md](PRESTATIES.md#4-de-laptopproef). *Klaar als:* de cijfers van alle vier de varianten in PRESTATIES.md staan en vaststaat hoe low eruitziet.

**Wacht hierop met B2, B3 en B4.** De uitslag bepaalt hoe we bomen, licht en modellen maken. A en C kunnen gewoon doorwerken, en B1 ook.

---

## Spoor A: vechten

Alles gebeurt in één grijze testhal, `L_Vechtproef`. Geen water, geen bos, geen mooie spullen. Als het in een grijze hal niet leuk is, wordt het dat ook niet met bomen.

| Stap | Wat | Klaar als | Nodig |
|---|---|---|---|
| [ ] **A1** | **Bewegingen verzamelen.** Paragon, Mixamo, Game Animation Sample en de Combat-variant in Unreal bekijken. Lijst maken: welke beweging voor welke slag, en wat ontbreekt | Achter elke slag uit GEVECHT.md een naam staat, of "ontbreekt" | Alleen Unreal |
| [ ] **A2** | **Figuur dat goed loopt.** Game Animation Sample overnemen, lock-on erbij | Lopen, rennen en om een vijand heen draaien vloeiend gaat | 0.2, A1 |
| [ ] **A3** | **Slaan.** Lichte reeks, zwaar, opgeladen, met de veeg van het wapen | Een pop raak slaan lekker voelt, ook zonder geluid | A2 |
| [ ] **A4** | **Uithouding, balans, gezondheid.** In het Gameplay Ability System, getallen uit een tabel | Een getal in de tabel veranderen het gevecht verandert | A3 |
| [ ] **A5** | **Blokken, pareren, ontwijken** | Een oefenpop die elke 2 seconden slaat, te pareren is | A4 |
| [ ] **A6** | **De Verdronkene**, met drie aanvallen en de signalen. Eerst als gewoon mensfiguur | Je hem met alleen houten zwaard en pareren in 10 seconden verslaat | A5 |
| [ ] **A7** | **Met z'n tweeën**, één speler als server | Twee pc's samen vechten, en pareren lukt met 100 ms vertraging | A6 |
| | **⏸ Samenkomst 1: de vechtavond.** Iedereen speelt, Casper beslist over het gevoel | | |
| [ ] **A8** | **De Slijker en "om de beurt".** Groepen vijanden | Vijf Slijkers druk zijn, maar eerlijk, ook op low | A7 |
| [ ] **A9** | **Boog en pijlen** | Een pijl in een boog vliegt en je hem terugraapt | A7 |
| [ ] **A10** | **De andere wapens**: bijl, speer, pikhaak, schild, vuurpot | Elk wapen anders speelt | A8 |
| [ ] **A11** | **Moed en de eerste zes vaardigheden** | Zwaardvechter en Boogschutter elk drie acties hebben | A9 |
| [ ] **A12** | **Modderzwijn en Bullebak** | De Bullebak met z'n tweeën een feest is | A10 |
| [ ] **A13** | **Uitgeschakeld en overeind helpen** | Je vriend je redt | A7 |
| [ ] **L1** | **De zak met buit.** Eén zak voor spelers en vijanden, gevuld uit [`data/buit.csv`](data/buit.csv) | Een vijand van level 7 zichtbaar meer geeft dan een van level 1, en iedereen de zak kan pakken | A4 |
| [ ] **L2** | **Kisten op wisselende plekken**, volgens [SURVIVALPLAN.md, 7.4](SURVIVALPLAN.md#74-kisten-en-buit) | Een lege kist verdwijnt en er een kwartier later ergens anders een staat, ook als je met z'n tweeën speelt | L1 |
| [ ] **L3** | **De werf**: munten, kopen, verkopen, slopen en je boot ombouwen, volgens [ZEEGEVECHT.md](ZEEGEVECHT.md#6-de-werf-je-boot-verbeteren-of-een-betere-kopen) en [`data/prijzen.csv`](data/prijzen.csv) | Je een gevonden zwaard verkoopt, een slingshot koopt en er meteen mee schiet | L1, Z1 |
| [ ] **L4** | **Schakelaars voor de server** uit [`data/spelregels.csv`](data/spelregels.csv): leegroven als niemand speelt, en de veilige werf | De regel van `nee` naar `ja` zetten en opnieuw starten genoeg is | L1 |

De Verdronkene komt hier vóór de Slijker, omdat hij een mens is. Daarvoor bestaan al bewegingen en je leert er het pareren mee testen.

---

## Spoor B: wereld en beeld

| Stap | Wat | Klaar als | Nodig |
|---|---|---|---|
| [ ] **B1** | **Kaartgegevens ophalen.** Hoogte (AHN), bodem van de rivieren (Rijkswaterstaat) en oevers (BGT). Alles is open data. Claude schrijft het script | Er één hoogtekaart is van een stuk echte Biesbosch van 600 bij 600 meter | Alleen internet |
| [ ] **B2** | **Sfeerbeeld.** Eén hoekje van 50 bij 50 meter, zo mooi mogelijk **op middel**: wilgen, riet, modder, mist, avondlicht. Met de kleine doos spullen en twee lichtstemmingen uit [PRESTATIES.md](PRESTATIES.md#5-mooi-en-toch-licht) | Casper zegt: zo moet het hele spel eruitzien. Er is ook een versie voor low, en allebei blijven binnen het budget | P1 |
| [ ] **B3** | **De kreek.** De hoogtekaart in Unreal, met modder, gras en slik op de goede plek | Je er doorheen kunt lopen met het figuur van spoor A | B1, P1 |
| [ ] **B4** | **Bos en riet vanzelf laten groeien** met een eigen script, op basis van hoogte en afstand tot het water. De PCG-gereedschappen van Unreal zijn het alternatief, maar die kreeg Claude in een test niet zelf ingericht | Een ander stuk kaart in een minuut begroeid is | B2, B3 |
| [ ] **B5** | **Water met eb en vloed** | De slikken droogvallen en onderlopen | B3 |
| | **⏸ Samenkomst 2: vechten in de kreek.** A7 en B3 in dezelfde kaart | | |
| [ ] **B6** | **Dag, nacht en weer** | Een dag van 48 minuten rond gaat, met mist | B2 |
| [ ] **B7** | **De hele kreek binnen budget** op Caspers laptop, op een gewone game-pc en op de snelste pc | Low haalt 30 fps op de laptop, middel 60 fps op de gewone game-pc en max 60 fps op de snelste pc | B4, B5 |
| [ ] **B8** | **Eerste plek: de griendkeet** | Je naar binnen kunt en er brandt een kachel | B4 |
| [ ] **B9** | **De hele kaart** van 2,4 bij 2,4 km, samengeperst uit echte stukken | Je de Vischplaat en de Spieringsluis herkent | B7 |

**B2 is de belangrijkste stap van dit spoor.** Daarmee zien we vroeg hoe dicht we bij "Assassin's Creed" komen, voordat er bijna 6 vierkante kilometer gemaakt is.

---

## Spoor C: boten en physics

| Stap | Wat | Klaar als | Nodig |
|---|---|---|---|
| [x] **C0** | **De boten van het vletspel los laten varen**, zonder de Kralingse Plas | Vlet, schouw en Avontuur varen in een test op deze branch | |
| [x] **C1a** | **Eerste maand: de lichte kern.** `scripts/physics4/` uit het vletspel naar C++ in `kern/` | De C++-code dezelfde waarden geeft als `vletspel/tests/physics4_golden.json` | C0 |
| [ ] **Z1** | **Gaten, hozen en het kanon**, volgens [ZEEGEVECHT.md](ZEEGEVECHT.md) | Een vlet met drie gaten in een minuut vol is, en je hem met één gat drijvend houdt | C1a |
| [ ] **Z2** | **Twee vletten in Unreal, op twee pc's** | Jullie elkaar lek kunnen schieten | Z1, A7 |
| [ ] **Z3** | **Piratenstuurman**, naar `ai_skipper.gd`, die je de pas afsnijdt | Hij je vanaf 150 m binnen 4 minuten op schootsafstand heeft | C1a |
| [ ] **Z4** | **Enterhaak en vechten aan boord** | Je overspringt en het zwaardvechten niet hapert | Z2, A7 |
| [ ] **C1** | **Na de eerste maand: ijkbanen maken** voor de volledige physics. Het vletspel vaart twintig vaste tochten en schrijft op waar de boot elke tel is | De tochten als bestand op deze branch staan en vanzelf worden ververst | C0 |
| [ ] **C2** | **De kern: romp en water** in gewone C++ (map `kern/`) | De boot in C++ net zo drijft, helt en rolt als in het vletspel | C1 |
| [ ] **C3** | **De kern: zeil, zwaard en roer** | De vlet in C++ alle ijkbanen vaart met hooguit 2% verschil | C2 |
| [ ] **C4** | **De kern: schouw en Avontuur**, en golven | Alle ijkbanen van alle boten groen zijn | C3 |
| [ ] **C5** | **Plugin voor Unreal** met de kern erin | Er een doos op het water drijft in een lege kaart | 0.2, C2 |
| [ ] **C6** | **De boten zien.** De modellen uit het vletspel naar Unreal, met mooiere materialen | De vlet er op 2 meter afstand echt uitziet | C5 |
| [ ] **C7** | **Zeil dat bolt en klappert** | Je aan het zeil ziet of je goed vaart | C6 |
| | **⏸ Samenkomst 3: varen in de kreek.** B5 en C7 in dezelfde kaart | | |
| [ ] **C8** | **Lopen aan dek, in- en uitstappen, sturen** | Het figuur van spoor A aan boord kan | A2, C6 |
| [ ] **C9** | **Samen varen** | Twee spelers op één boot, de een stuurt en de ander loopt | A7, C8 |
| [ ] **C10** | **Droogvallen en stroming**, eerst in het vletspel op `main` | De boot bij eb op de modder blijft liggen | B5, C4 |
| | **⏸ Samenkomst 4: de speelavond.** Varen, aanleggen, vechten, terug. Daarna beslissen we of en hoe we doorgaan | | |

C1 tot en met C4 hebben geen Unreal nodig. Dat kan Claude hier in de cloud maken en testen.

---

## Wanneer wacht je op een ander?

Bijna nooit, als je deze volgorde aanhoudt:

| Samenkomst | Wat er samenkomt | Wat je doet als de ander nog niet klaar is |
|---|---|---|
| 1. Vechtavond | Alleen A | B en C werken gewoon door |
| 2. Vechten in de kreek | A7 en B3 | A gaat verder met A8 in de testhal |
| 3. Varen in de kreek | B5 en C7 | C vaart in een lege kaart met vlak water |
| 4. Speelavond | A7, B5, C9 | A en B hebben genoeg losse stappen over |

**Daarna** komen de andere onderdelen uit het [SURVIVALPLAN](SURVIVALPLAN.md#16-bouwvolgorde) aan de beurt: hout hakken, bouwen, dieren, NPC's en het verhaal. Die werken we uit als we weten of de basis leuk is.

---

## Zo werk je samen in GitHub

**Het grootste probleem met Unreal en Git:** bijna alle bestanden (`.uasset` en `.umap`) zijn geen tekst. Hebben twee mensen hetzelfde bestand aangepast, dan kun je die niet samenvoegen. Een van de twee is dan zijn werk kwijt. Deze regels voorkomen dat.

1. **Blijf in je eigen map.** Heb je iets nodig uit de map van een ander, vraag het of maak een eigen kopie.
2. **Zet een slot op een bestand** voordat je het aanpast: `git lfs lock Content/Vechten/BP_Speler.uasset`. Haal het eraf na je push. De Git-plugin voor Unreal doet dit vanzelf.
3. **Zet logica in C++, niet in Blueprint.** C++ is tekst en kun je wel samenvoegen.
4. **Zet getallen in CSV-tabellen.** Ook tekst.
5. **Kleine stappen, elke dag naar `main`.** Een eigen branch leeft hooguit een paar dagen.
6. **`main` opent altijd.** Start het project en speel één minuut voordat je pusht.
7. **Haal eerst de nieuwste versie op** voordat je Unreal opent, niet terwijl het openstaat.
8. **Verplaats of hernoem niets van een ander.** Unreal laat dan verwijzingen achter die stil kapotgaan.
9. **Pas nooit iets aan in `Content/Extern`.** Maak in je eigen map een variant.
10. **Alles is eerst goed op middel en krijgt meteen een versie voor low.** Bij elke samenkomst meten we op Caspers laptop.

### Mappen

```
biesbosch-survival/            besloten repo, het Unreal-project
  Source/Survival/
    Vechten/      spoor A
    Wereld/       spoor B
    Boten/        spoor C
    Gedeeld/      van iedereen: overleg voordat je hier iets verandert
  Content/
    Vechten/  Wereld/  Boten/  Gedeeld/
    Extern/       alles van Fab, Paragon, Mixamo en Megascans, onaangeraakt
    Data/         CSV-tabellen: wapens, vijanden, vaardigheden
  Plugins/VletBoten/           de physics-kern uit deze branch
  EXTERN.md                    lijst: wat, waarvandaan, licentie, wie heeft het erin gezet

lelievlet-game, branch survival     openbaar, hier ben je nu
  GEVECHT.md  ZEEGEVECHT.md  MAANDPLAN.md  PRESTATIES.md  STAPPENPLAN.md  SURVIVALPLAN.md
  vletspel/                    de boten uit het vletspel, vanzelf bijgewerkt
  data/                        tabellen, zoals buit, prijzen en spelregels
  kern/                        vaarphysics en spelregels in C++ (vanaf C2)
  tools/
```

### Waarom een aparte, besloten repo?

- **Het moet van de licenties.** Spullen van Fab, Megascans en Mixamo mag je delen met je team, maar niet openbaar zetten. `lelievlet-game` is openbaar.
- **Het vletspel blijft klein.** Een Unreal-project is al snel vele gigabytes.
- De branch `survival` blijft wel in `lelievlet-game`, omdat daar de physics vandaan komt.

**Let op de ruimte.** Een gratis GitHub-account heeft 10 GB opslag en 10 GB downloaden per maand voor grote bestanden (Git LFS). Met drie mensen is dat snel op. Daarom gaan de grote pakketten van Fab en Megascans **niet** in Git. Ze staan in `EXTERN.md` en ieder voegt ze zelf toe via Fab, op dezelfde plek. Alleen wat we zelf maken of ombouwen gaat in Git.

### Claude aan Unreal koppelen

Claude kan in een open Unreal-project meewerken: voorwerpen neerzetten, Blueprints en materialen maken, C++ opnieuw laten bouwen. Dat draait op jouw eigen pc. **Vanuit dit project in de cloud kan ik Unreal niet openen.**

1. Zet in Unreal bij Plugins **Unreal MCP** en **All Toolsets** aan.
2. Ga naar Editor Preferences, Agentic Workflows, Model Context Protocol en klik op **Generate Client Config**.
3. Installeer in Claude Code de plugin **Unreal Engine Skills**.
4. Start Claude Code in de map van het project, terwijl Unreal openstaat.

Epic noemt dit nog experimenteel. Zet dus alles in Git voordat Claude iets groots doet.

**Eén sessie van Claude per spoor.** Zeg in je eerste zin welk spoor en welke stap je doet, bijvoorbeeld: "Ik doe spoor A, stap A3."

### Wat heb je nodig?

| | Voor spoor A en C | Voor spoor B |
|---|---|---|
| Geheugen | 32 GB | 32 GB of meer |
| Videokaart | 8 GB, RTX 2000-serie of nieuwer | Liefst 12 GB of meer |
| Schijf | 200 GB vrij op een SSD *(schatting)* | 300 GB of meer *(schatting)* |

Dit is om te **bouwen**, niet om te spelen. Een laptop met een RTX 4060 kan meedoen aan A en C. Zonder losse videokaart kun je C1 tot en met C4, tabellen, teksten, geluid en het testen van low doen.

---

## Volgende stap

1. Casper kijkt of de lijst in [MAANDPLAN.md](MAANDPLAN.md#1-wat-er-na-een-maand-werkt) klopt.
2. Jullie spreken af wie Unreal, Boten en Spelregels doet en vullen de tabel bovenaan in.
3. C1a is klaar: de lichte vaarkern staat in [`kern/`](kern/README.md). Daarna komen Z1 (gaten, hozen, kanon) en Z3 (piratenstuurman).

**Bronnen:** [Unreal MCP](https://dev.epicgames.com/documentation/unreal-engine/unreal-mcp-in-unreal-editor), [systeemeisen van Unreal](https://dev.epicgames.com/documentation/unreal-engine/hardware-and-software-specifications-for-unreal-engine), [Git LFS bij GitHub](https://docs.github.com/en/billing/concepts/product-billing/git-lfs), [sloten in Git LFS](https://github.com/git-lfs/git-lfs/wiki/File-Locking), [Git-plugin voor Unreal](https://www.github.com/ProjectBorealis/UEGitPlugin), [licenties op Fab](https://dev.epicgames.com/documentation/fab/licenses-and-pricing-in-fab).
