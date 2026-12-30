# Overstap naar Unreal Engine

**Zoek je iets in de code? Begin in [`INDEX.md`](INDEX.md): per onderwerp het bestand en de functie.**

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
- [x] **1. Zeilgedrag.** De berekening van `scripts/core/boat_physics.gd` en `scripts/physics/` in gewone C++, los van Unreal: `zeilkern/`.
      Negen meetvaarten komen in Godot en in C++ tot op de laatste bit gelijk uit (`zeilkern/test.sh`, op Linux). Zie hieronder.
- [~] **2. Eén vlet die zeilt** op de Kralingse Plas: sturen, schoten, overstag, gijpen, toetsen en controller. **Hier meten we de fps op een gewone laptop.**
      Vaart sinds 2026-12-26 op Victors pc (RTX 2080 SUPER): gemiddeld 63 fps op 1920x1080, traagste 1% 51 fps. Laptop en controller nog niet geprobeerd (de besturing met de controller is getest buiten Unreal).
      Losse versie op dezelfde pc: midden 101 fps, laag 200 fps.
- [~] **3. De hele plas.** Gebouwen, steigers, dag en nacht, aanleggen, lopen en in- en uitstappen zitten erin. Nog te doen: alle bomen en het weer.
      Op de plas en in Harderhaven zwemmen elk twaalf zwanen, achttien eenden (mannetjes en vrouwtjes) en twaalf ganzen langs de oever. Ze eten, poetsen, rusten en gaan opzij voor een boot. Zes reigers staan stil aan de kant; wegvliegen kunnen ze niet, daar is geen model voor. Getest buiten Unreal, nog niet bekeken op de pc: foto's met `-zwaanfoto`, uit te zetten met `-zonder=zwanen`.
- [~] **4. Menu's, opslaan en geluid.** Er is een startmenu (boot, plek, wind, tijd, beeld) dat je keuzes onthoudt, en geluid. Onder Instellingen verander je de toetsen, het rondkijken, de geluidssterkte en wat er in beeld staat. Ook sturen met de muis, grotere tekst, en de ontwikkelmodus met de turbo voor de RIB.
- [~] **5. Lessen (WSA 1 tot 4), parkoersen en wedstrijden.** De lessen zitten erin: kiezen, uitleg, vragen, voordoen, varen, uitslag en diploma. Ook de acht parkoersen en drie wedstrijden tegen computerboten (aftellen, voorrang, straf, uitslag) zitten erin. Bekeken in Unreal op 2026-12-27: 86 tot 93 fps.
      Zelf een parkoers maken kan ook: bij Parkoersen, onder Zelf. Je zet boeien, steigers en een drenkeling op een kaart van de plas, probeert het meteen uit en slaat het op. Getest buiten Unreal en gelijk aan de editor van Godot, nog niet bekeken op de pc: foto's met `-bouwfoto`.
      De eigen parkoersen staan als bestand in `Saved/Parkoersen`, in hetzelfde formaat als `data/courses`; een bestand uit het Godot-spel mag je er zo bij zetten. Wat je in het spel weggooit, gaat naar `Weggegooid` in die map.
      Foto's: starten met `-game -lesfoto`.
- [~] **6. De andere boten.** De zes vletten en drie lelieschouwen van de club zijn te kiezen in het startmenu, elk met eigen naam en nummer. Je begint op de steiger van Maasgroep 18, waar ze allemaal liggen met je eigen vlet erbij; van daar stap je zo in een andere (`spel/ligplaatsen.cpp`). De boten die rondvaren zijn dan van een andere groep, zonder naam of nummer. Lessen, parkoersen en wedstrijden vaar je altijd in een vlet. De RIB, de Baldur en sleepboot Thor varen: loop erheen en druk op Enter, F6 roept de RIB op. Je eigen boot slepen (toets 9) en rondlopen op de Thor kan ook; zijn deur gaat vanzelf open, in Godot met E. De vaarroute naar de Coolhaven staat klaar: hoger water achter de sluis, twee sluizen die schutten (toets G), lage bruggen waar de mast voor plat gaat, en land, huizen en bomen langs het water; nog niet bekeken in Unreal (`-routefoto`). Verder dan 1150 m van het midden kun je nog niet aan wal lopen. Mijn Vlet staat klaar: naam, nummer en kleur, krassen, deuken en vuil, de botenhelling, de botenloods en het klussen daarin; getest buiten Unreal en nog niet bekeken (`-vletfoto`, `-schadefoto`, `-loodsfoto`, `-klusfoto`). In de loods staat altijd de reservevlet met oude schrammen om aan te klussen, en er klussen drie scouts. Je kunt van boot ruilen met de reservevlet en ermee gaan varen; wat je aan hem, de giek en de riem opknapt blijft bewaard. Naam, kleur en schade van andere spelers komen met samen zeilen mee.
      De Avontuur vaart ook: over de loopplank aan boord, door een deur naar het stuurwiel, vier landvasten die je los van elkaar losgooit (toets 1 tot 4, 9 voor allemaal, of 9 bij een bolder), een stuurhut die omlaag kan (toets U), en een anker (toets K laat het zakken en haalt het op, L geeft meer ketting; te voet bij de lier met E). Getest buiten Unreal en gelijk aan Godot, nog niet bekeken op de pc: foto's met `-avontuurfoto`. Anders dan in Godot: de motor start vanzelf als je het stuur pakt, de deuren gaan vanzelf open, en het olielampje en de urenteller staan stil.
      Harderhaven is een tweede level: kies in het startmenu bij Plek voor Harderhaven, of start met `-harderhaven`. Daar vaar je de negen Bootjes van de zeilschool, de Whaly en de Animal, en oefen je bij de drie pontons.
- [~] **7. Samen zeilen** met een nieuwe clubserver, en de beheerpagina. Vrij zeilen en wedstrijden met hooguit acht spelers op een server: boten, lopers, motorboten, sluizen, botsen, wind en golven zijn voor iedereen gelijk. De helling en de loods deel je: er is één kar, wie hem het eerst pakt heeft hem, en de boten van de anderen staan op hun eigen plek. Valt je verbinding weg, dan kom je vanzelf terug waar je was. Getest buiten Unreal met twee tot acht spelers en een server (`zeilkern/spel/test_samen.cpp`, `test_samen_loods.cpp`, `test_samen_velen.cpp`), ook op slechte wifi (`test_samen_wifi.cpp`).
      Proberen op een computer: start het spel twee keer, met `-naam=Anna` en `-naam=Bram`. Foto's: twee keer tegelijk, met `-samenfoto=open -naam=Anna` en `-samenfoto=mee -naam=Bram`. Poorten: UDP 48800 tot 48808 (spelen) en 48790 tot 48792 (vinden), dus naast de Godot-server. Er is een losse server (`sh unreal/zeilkern/server/server.sh <map> [windows]`), nog niet op de clubcomputer gezet. Zijn beheerpagina staat op poort 48793 (TCP) en gaat alleen open op het eigen netwerk; het adres en de code staan in het venster van de server. Voor spelen via internet moeten de UDP-poorten open in de router, de beheerpagina juist niet.
      Iedere speler kan met F6 een eigen RIB oproepen: er liggen er meer klaar dan je ziet (`Motorplek::extra`), tot acht motorboten per gebied. Je ziet ook de sleeplijn van een ander. Beide zijn getest buiten Unreal, nog niet bekeken op de pc.
      In elke motorboot met banken kun je met meer mensen varen (`zeilkern/spel/meevaren.cpp`): scouts mee met B of het keuzewiel, met Enter meevaren bij een ander, en op de Thor zitten in de kuip. Hoeveel scouts er meevaren reist mee op de plek van `W_DEUR` in `MotorStaat`; een passagier is een loper met `ZIT` en `dek`. `net::VERSIE` bleef daarom gelijk.
      De zeilboten van de club zijn van iedereen: van de kant stap je in elke boot waar niemand in zit, ook als een ander hem net achterliet (die heeft dan de jouwe), en wat je achterlaat blijft voor iedereen liggen. Vanaf de kant maak je ook de boot van een ander vast of los. Alleen iemands eigen vlet blijft van hem. Iedereen kiest de wind, behalve in een wedstrijd. Getest buiten Unreal (`test_samen_boten.cpp`), nog niet op de pc bekeken.
      Slepen kan met elke boot, ook met je zeilboot (zeil los of vast): aan de lijn mag je eigen boot, een motorboot, een boot van de steiger of een vlet die rondvaart. Elke boot hangt aan de boot ervoor, dus een tweede komt achter de eerste (toets 9, of [ voor een boot erbij), tot twaalf achter de sleper. De Avontuur pak je bij de voorkant of de achterkant, wat het dichtst bij is. In je zeilboot roept het keuzewiel een sleepboot van de computer, die je een rondje sleept. Elke boot telt met zijn echte gewicht, en alles wat achter hem hangt telt mee. Zit een boot midden in de sleep vier tellen klem achter een paal, dan gaat zijn lijn eroverheen; de voorste lijn blijft haken. Bij samen zeilen mag iedereen elke boot aanhaken en losgooien, ook als een ander erin vaart, behalve een zeilboot die aan het zeilen is. Een lege boot rekent de sleper uit, een boot met iemand erin die speler zelf (`spel/samen_sleep.cpp`). Berichten versie 11, dus de server moet mee. Getest buiten Unreal, nog niet op de pc bekeken.
      De Baldur kan ook langszij een ander schip vastmaken, met een voorlijn, een spring en een achterlijn (`spel/langszij.h`): vaar er stil naast en druk op vastmaken (9 of B), of kies het in het keuzewiel. Dan duwt, remt en draait hij het schip met het echte gewicht; geeft hij gas, dan gaan de landvasten van dat schip los. Beide schepen kunnen losgooien. Bij samen zeilen kan het ook met een schip waar een ander in vaart, behalve als die onder zeil is. Daarvoor zijn de berichten versie 12, dus de server moet tegelijk vernieuwd worden.
      Op de Avontuur kan elke motorboot en je eigen zeilboot aanleggen, met een voorlijn en een achterlijn (dezelfde knop, of het keuzewiel). De lijnen gaan naar een van haar negen bolders als die goed staat, en anders naar het gangboord. Er kunnen er zoveel tegelijk liggen als er passen, ook van andere spelers, en ze blijven vast als je op een andere boot stapt. Wie aanlegde gooit zelf los; vanaf de Avontuur gaat dat in het keuzewiel.
      Anderen zien je eigen vlet met naam, nummer, beslag, schade en vuil, je kleren en je stootwillen. Een bootnaam gaat door het namenfilter; spelers kunnen er een melden, wie het spel opende en de beheerpagina kunnen hem afkeuren (de anderen zien dan Naamloos, tot de server herstart). Getest buiten Unreal (`test_samen_eigen.cpp`, `test_pas.cpp`), nog niet bekeken: `-samenfoto` maakt er ook een foto van. Anders dan in Godot: de schade rekent ieder zelf uit en de server bewaart geen register van vletten.
- [~] **8. Installeren en bijwerken** voor spelers. Pas daarna vervangt Unreal de Godot-versie. Voor Windows is er één programma dat installeert, bijwerkt en start, geprobeerd met een nagemaakt spel op een schone Windows; nog niet met het echte spel. Een Mac-versie komt er voorlopig niet (Victor, 2026-12-27). Zie [`installatie/LEESMIJ.md`](installatie/LEESMIJ.md).

## De zeilkern

- `zeilkern/bron/` is gewone C++17 zonder Unreal. De bestanden met "Gemaakt uit ..." bovenaan komen uit `gereedschap/gd2cpp.py`:
  die vertaalt de GDScript. Wijzig ze niet met de hand, maar pas de vertaler of de Godot-code aan en draai de vertaler opnieuw.
- `gd.h`, `model_data` en `lake_data.h` zijn met de hand geschreven.
- Testen: `sh unreal/zeilkern/test.sh <pad naar Godot 4.8>`. Dat vaart `test/vaarten.json` in Godot en in C++ en vergelijkt elke stap.
- Op een andere compiler of processor (Windows) rondt het rekenwerk net anders af. Bij rustig zeilen blijft het verschil onder
  een centimeter, maar bij volslaan en klapgijpen in harde wind groeit het uit tot een iets andere vaart. Dat is geen fout.
- Nog niet overgezet, staat in de vertaler onder `pleisters`: wind van andere boten, bruggen en sluizen, de vele steigers van de
  havens, schade meten en de woeste golven. Losse steigers, palen, ondiep water en de wal werken wel.

## De vlet in Unreal

- `zeilkern/spel/` is de laag tussen berekening en beeld: `VletSpel` neemt de besturing over, rekent in vaste stappen en vertelt waar
  elk onderdeel, elke lijn en het zeildoek staat. Ook zonder Unreal te testen: `sh unreal/zeilkern/spel/test.sh <pad naar Godot 4.8>`.
- De levels bouwen: dubbelklik op `LelievletUnreal/Levels bouwen.bat`. Unreal gebruikt steeds meer geheugen tijdens het bouwen (tot 21 GB, op een pc met 32 GB te veel). Daarom slaat het bouwen na elk onderdeel op, en start Unreal opnieuw als het 4 GB gegroeid is of als er minder dan 4 GB vrij is. Hoe ver het is, staat in `Saved/bouw_stand.json`. Open je het project gewoon in Unreal, dan bouwt het zonder herstarten.
- Snel iets te spelen hebben: `LelievletUnreal/Alleen de plas bouwen.bat` stopt na de Kralingse Plas. `Spelen.bat` start het spel uit de werkkopie, zonder installatie. Draai later `Levels bouwen.bat`, die maakt Harderhaven af.
- `zeilkern/spel/plas.*` leest `data/plas.json`: oever, bodem, luwte en golven per plek. Ten westen van x = -1200 neemt `zeilkern/route/vaarroute.*` het over.
  Hoogte 0 is het water van de plas. Achter de sluis staat het hoger: teken alles wat op het water ligt met `plas.water_y`, niet met `env.water_height`.
- De twee sluizen schutten echt: `zeilkern/route` rekent het water dat door de schuiven stroomt, `VletSluis.cpp` tekent de deuren, schuiven en natte muren. De modellen komen uit `gereedschap/sluis/maak_sluis.py`; draai na een nieuwe export of nieuwe grond eerst dat, daarna `gereedschap/grond/sluis.py` en als laatste `gereedschap/sluis/lopen.py`. Ook als alleen de obstakels in `scene.json` of de loopkaart nieuw zijn, want de wachtsteigers van de Bergsluis en waar je daar loopt staan erin. Foto's van het hele schutten: `-routefoto`.
- `LelievletUnreal/Source/` tekent alleen: `VletPawn`, met per onderwerp een eigen `Vlet*.cpp`, `VletMenu` en `VletMeters`.
- Het water rekent met dezelfde 48 golven als de boot. De formule staat in `Content/Python/plas/water.py`, de getallen komen elk beeld uit `VletSpel::golven`.
- `zeilkern/spel/hekgolf.*` rekent de golf achter de boot uit, met dezelfde patronen (`data/kielzog.bin`) en dezelfde som als `scripts/physics/kielzog.gd`. Waar de boot rechtuit voer slaat hij ver opzij stukken baan over (`kies`); dat scheelt hooguit een paar mm. De som is het zwaarste rekenwerk van het spel en loopt daarom op een paar kernen, niet op alle (`TekenHekgolf`). Net zo gaat het met de kaart van het schroefwater (`TekenSchroef`). Wat elk beeld een nieuw net naar de videokaart stuurt, kost de tekendraad tijd per punt: stuur niet meer punten dan er te zien zijn (`TekenSpatten`, `VletVlaggen.cpp`).
- De haven van Maasgroep 18 en de jachthavens komen uit `export.gd` met `delen=haven`. Waar je tegenaan vaart staat als `obstakels` in `scene.json`.
- `gereedschap/export.gd` haalt modellen en plekken uit het Godot-spel (`delen=vlet,les,stad,haven,grond,bomen,water`; de schouw met `export_schouw.gd`), `Content/Python/plas_bouw.py`
  bouwt daar het level van. Draai na `haven`, `stad`, `lopen` of `les` ook `gereedschap/steigers/maak_steigers.py`. Na `haven` of `loods` ook `gereedschap/loods/maak_loods.py`. Na een nieuwe export van de boten of de parasols `gereedschap/tweezijdig.py`. Als allerlaatste, na alle andere scripts die grond, huizen of planten maken: `gereedschap/grond/plint.py` (muren tot in de grond) en dan `gereedschap/grond/nalopen.py` (alles op de grond).
- Unreal vernieuwt bij opnieuw inlezen de materialen van een model niet; `inlezen.py` gooit daarom eerst de oude weg.
- Verander je `plas_bouw.py`, iets in de map `plas` of de map `Bron`, maak dan `VERSIE` in `plas_bouw.py` hoger. Dan bouwt Unreal het level opnieuw.
- Het water is het Unreal-model "Single Layer Water". `Opacity` is daar het schuim: 0 is water, en bij 1 telt de eigen kleur van het water niet mee.
- Geluid: de opnames uit `assets/geluid`, afgespeeld door `VletGeluid.cpp` en, voor alles om je heen, `VletKlanken.cpp`. Een nieuwe opname in die map gaat vanzelf mee in het onderdeel `|geluid`; eindigt de naam op een cijfer, dan klinkt hij een keer, anders loopt hij door. F7 zet het uit. Een proefvaart is stil, behalve met `-geluid`; dan staat in het log elke 5 s wat er te horen is ("Te horen:").
- Tijd van de dag en belichting staan in `VletDag.cpp` (F8, of `-tijd=overdag`, `avondzon`, `schemering`, `donker`). Proberen kan bij een proefvaart met `-belichting=`, `-waterkleur=`, `-waterruw=` (hoe wazig het water spiegelt, nu 0.09) en `-waterfase=` (van -0,95 tot 0,95: hoeveel groener water in de zon is dan in de schaduw).
- Meten waar de beeldsnelheid blijft: `-zonder=spetters,strepen,schroef,rompen,boten,groei,mensen,skelet` zet bij een proefvaart onderdelen uit (`VletMeten.cpp`). In `proefvaart.txt` staat ook welke modellen zonder Nanite een schaduw maken; dat moeten er weinig zijn.
- Meer fps zoeken: start met `-game -fpsproef -kwaliteit=hoog -windowed -ResX=1920 -ResY=1080`. Dat duurt vijf minuten en zet om de beurt 30 instellingen en onderdelen om (`VletFpsProef.cpp`, `Proeven`). In `Beelden/hoog/fpsproef/fpsproef.txt` staat per proef wat het scheelt en wie de rem is: spel, tekenen, rhi of videokaart; in het logboek staat daarna de lijst van Unreal zelf (ProfileGPU en stat dumpave). `-proeven=schaduw` doet alleen de proeven met dat woord in de naam. Met `-haven` erbij ligt de boot stil aan de steiger van Maasgroep 18, waar het spel begint, in plaats van te varen op de open plas.
- Mensen: iedereen is Joe (`Bron/mens.glb`, 27 botten), het model dat Victor heeft gedeeld, met zijn eigen plaatjes op volle grootte (`Bron/joe_*`). Alleen de kleuren verschillen. Victor wil geen zelfgemaakte of andere mensen en geen zwemvesten. Hoe iedereen in een boot zit staat in `Bron/aan_boord.bin`, hoe ze uit zichzelf bewegen in `Bron/gebaren.bin`. Na elke export uit Godot van de vlet, de schouw, de motorboten of `te_voet`: eerst `gereedschap/mensen/maak_mens.py <joe-origineel.glb>`, dan `gereedschap/mensen/aan_boord.py` (die haalt ook de oude, grote modellen van de bemanning weer weg).
- Meters: `meterbeeld.cpp` maakt een lijst van lijnen en teksten. Bekijken zonder Unreal kan met `gereedschap/meters_svg.cpp`.
- Controller: Unreal geeft alleen door wat er ingedrukt is, `zeilkern/spel/pad.cpp` beslist wat dat doet, met dezelfde knoppen als in Godot. L3 vasthouden opent het actiewiel (op het toetsenbord Tab vasthouden en met de muis kiezen), View toont alle knoppen.
  Foto's met `-padfoto` (daar is geen controller voor nodig), bekijken zonder Unreal met `gereedschap/pad_svg.cpp`. Unreal leest op Windows alleen Xbox-controllers; PlayStation 4 en 5 (kabel en bluetooth) en de Switch Pro (bluetooth) leest het spel zelf uit, zonder trillen. Met een echte PlayStation-controller geprobeerd in versie 59. Let op: Unreal draait van alle sticks alleen `Gamepad_RightY` om (omhoog is -1).
- Uitleg over het zeilen: X krachtpijlen, K zeilpunten, P druk op het zeil, O luchtstroom, T meetgegevens, G grafieken (bij de sluis is G de sluisknop). Ook in het actiewiel.
  De zeilkern maakt de pijlen en vraagt aan Unreal waar ze op het scherm komen. Bekijken zonder Unreal met `gereedschap/uitleg_svg.cpp`, foto's met `-uitlegfoto`.
- Water in de boten: het watermateriaal laat het water weg in de 24 dichtstbijzijnde rompen (`rompen.cpp`), en tot 25 cm boven het boord zolang de boot vrij recht ligt. Een nieuwe soort boot is een naam in `VORMEN` en `rompatlas.py` draaien; heeft hij in Godot geen gat in het water, dan eerst een regel in `rompmeten.py`.
- Schroefwater, spetters, windstrepen, deinende boten en stootwillen (toets komma): foto's met `-effectfoto`. Spetters en windstrepen kun je uitzetten bij Instellingen.
- Riet, gras, bloemen en varens staan niet in het level: het spel zet ze neer in vakken rond de camera, een vak tegelijk (`VletGroei.cpp`). `groeikaart.bin` zegt per vierkante meter wat er mag groeien.
  Hoe ver je ze ziet, hangt af van Beeld in het menu. Foto's en de fps per plek met `-natuurfoto`. De modellen van de planten en de kozijnen (`sier_*.glb`) horen bij beide kaarten.
- Aphrodite: na elke `export.gd` (en na `gereedschap/jeugd/maak_jeugd.py`) ook `gereedschap/aphrodite/maak_aphrodite.py` en daarna `gereedschap/rompatlas.py` en `gereedschap/zijvlak.py`. Ze vaart op de motor (na het jeugdbestuursbootje, nummer 5 geteld vanaf 0, altijd achteraan in `motorboot_beeld.json`); zeilen volgt. Ze neemt de plek van een extra RIB in bij samen zeilen.
- Baldur: na elke `export.gd` ook `gereedschap/baldur.py` (kimplaten eraf, bruine motorkap met 25, vlaggenstok).
- Thor: na elke `export.gd` ook `gereedschap/thor.py` (stootrand van touw, motorkist, plaatjes van de antislipverf). De verf staat in `Python/plas/thorverf.py`.
- Jeugdbestuursbootje: bestaat niet in Godot. Na elke `export.gd` of `meet_motorboten.gd` en na `thor.py` ook `gereedschap/jeugd/maak_jeugd.py`, en daarna `rompatlas.py`. De lengte (3,20 m) en het gewicht (200 kg) zijn van Victor, de breedte volgt uit het model; ze staan bovenin dat script.
- Zeilen, lak en vlaggen: na elke `export.gd` ook `gereedschap/zeildoek.py`, `gereedschap/vlaggen.py`, `gereedschap/stella_maris.py`, `gereedschap/stella_schepen.py`, `gereedschap/jachten/maak_jachten.py`, `gereedschap/jachten/stella_kajuit.py`, `gereedschap/jachten/maak_wal.py`, `gereedschap/schoot.py`, `gereedschap/spullen.py`, `gereedschap/vallen.py`, `gereedschap/wrikriem.py` en `gereedschap/bindsels.py`, `gereedschap/doekrand.py` draaien (in die volgorde), anders komen de oude zeilen en de stilstaande vlaggen terug. Foto's met `-bootfoto`, ook met `-harderhaven`.
  De fok wordt alleen in beeld om de mast gelegd (`langs_mast`), de zeilberekening is niet veranderd. Hout en weefsel zijn foto's van polyhaven.com (CC0, `gereedschap/bootfoto.py`).
- Bemanning: B kiest drie of vier aan boord in de vlet (in de schouw ook twee). Iedereen is een eigen model (`mensen` is de fokkenmaat, dan `mens3` en `mens4`). In lessen en wedstrijden zijn het er altijd drie.
- Vastmaken: toets 9 of X. Aan een steiger twee lijnen, aan een paal een lijn vanaf de neus. Anders dan in Godot wordt de boot niet op zijn plek gezet: de lijnen trekken echt, hij beweegt nog een beetje.
- Water bekijken zonder Unreal: `gereedschap/water/proefwater.py` tekent het echte materiaal met golven uit de echte berekening (hoe staat bovenin). Doe dat bij elke wijziging in `water_code`: in versie 52 tot 60 maakten kleine rimpels, een wazige spiegeling en een bruingroene kleur het water dof, en dat vond Victor lelijk.
- Vlagen: het plaatje `Veld` heeft per vak ook de vlaag die de boot daar voelt. `vlaag` in `water_code` maakt het water daar ruw en kantelt het naar je toe: zo zie je een vlaag als donkere plek aankomen.
- Oefenpontons (Harderhaven): binnen 75 m kies je met de spatiebalk een van de tien oefeningen en hoeveel hulp je krijgt. De pontons draaien mee met de wind en horen dus niet bij de haven, de loopkaart of de obstakels in `scene.json`. Bekijken zonder Unreal met `gereedschap/ponton_svg.cpp`, foto's met `-harderhaven -pontonfoto`. Bij samen zeilen gaat het aan het ponton om de beurt; de server houdt de volgorde bij.
- Stuurautomaat: aanleggen (T2-01, T2-02) en de drenkeling (T2-04) mislukken in Godot nog steeds; `wedstrijd/stuurautomaat_aanleg.cpp` is hier bewust anders. Hij loeft op zodra zijn uitloop past bij de afstand, remt aan lager wal met een bakke fok, en vaart na een poortje eerst door. Naar een steiger vaart hij eerst ruim uit (`vaar_uit`) en komt dan in een rechte lijn aan. Hoe hij bij hoger wal aankomt hangt af van de wind en de ligging van de steiger (`aanlegmanier.cpp`): met losse zeilen in de wind opdraaien, het laatste stuk met de schoten stilhouden, of bij windkracht 5 op de fok met het grootzeil neer. Bij windkracht 5 en een steiger meer dan 50 graden van de wind lukt het niet: daar drijft een stilliggende vlet sneller weg dan een parkoers toestaat. Aan lager wal strijkt hij bij harde wind op tijd beide zeilen en laat hij zich naar de steiger waaien (`Drijfmanier`). Staat een poortje tegen de wind in, dan kiest hij eerst de laatste rechte lijn ertussendoor en gaat hij daar overstag (`stuurautomaat_poort.cpp`); in Godot kruiste hij op goed geluk en raakte hij vaak een boei. Met `zoals_godot` doet hij dat nog, om de tijden te kunnen vergelijken. Parkoersen zijn in het spel altijd windkracht 5, ook als in het bestand minder staat.
- Laadscherm: een eigen module, `Source/LelievletLaadscherm`, die Unreal inlaadt voordat er een venster is. `VletLaadwacht.cpp` laat de foto na het laden staan tot de shaders klaar zijn, want tot dan tekent Unreal geen water en modellen (het logboek meldt hoe lang). `VletLaadscherm.cpp` toont een foto uit `Bron/menu` met een balk, of de video `Content/Movies/laadfilm.mp4` als die er is. De balk loopt op de tijd die dit level de vorige keer nodig had. Het werkt alleen buiten de Editor (losse versie, of met `-game`).
- Laadfilm opnieuw maken, één keer als een grafische update af is: start met `-game -laadfilm -UseFixedTimeStep -FPS=30 -kwaliteit=hoog -windowed -ResX=1920 -ResY=1080`. Dat schrijft 930 beelden in `Beelden/laadfilm`, zo'n 3 GB. Daarna `sh unreal/gereedschap/laadfilm.sh` (ffmpeg nodig); dat maakt de video en de foto. De beelden mogen dan weg.
- Twee kaarten: een gebied staat in `zeilkern/spel/gebied.h`, heeft een eigen map in `Bron` en een eigen level. Harderhaven haal je uit Godot met `export.gd -- --kaart=harderhaven`.
  Een andere kaart kiezen laadt het andere level (`VletGebied.cpp`); lessen en parkoersen zijn altijd op de plas.
- Startmenu: `VletMenu` is het uiterlijk, `VletKeuzes.cpp` de keuzes. Esc opent het, onderweg is het een pauze. Een nieuwe keuze is een regel in `Keuzes` en een geval in `ZetKeuze`.
  `-menufoto` maakt vier foto's van het menu en stopt dan.

## De losse versie

Voor spelers: `installatie/windows/installatie_maken.bat`, zie [`installatie/LEESMIJ.md`](installatie/LEESMIJ.md). Hieronder de versie om te proberen en te meten.

Bouw eerst het level (VERSIE), en maak daarna een map die op elke Windows-computer met DirectX 12 start:

    RunUAT.bat BuildCookRun -project=<pad>\LelievletUnreal.uproject -noP4 -platform=Win64 -clientconfig=Development -build -cook -stage -pak -archive -archivedirectory=<doel> -prereqs -nodebuginfo

Kopieer de `.bat`-bestanden uit `LelievletUnreal/LosseVersie/` ernaast. `Varen.bat` start het spel, `Snelheid meten.bat` vaart op hoog, midden en laag.

## Afspraken

- Eén onderwerp per bestand, hooguit 300 regels, en elk bestand in `INDEX.md` of `BESTANDEN.md`. `sh unreal/controle.sh` kijkt dat na, ook aan het eind van `zeilkern/spel/test.sh`.
- De zeilberekening staat los van Unreal, zodat we hem overal kunnen testen, ook zonder Unreal.
- Vergelijk nieuw zeilgedrag altijd met Godot. Wijkt het af, dan is Godot de waarheid, tenzij Victor anders kiest.
- `data/` blijft de bron voor kaarten en lessen. Niet met de hand kopiëren maar overzetten met een script.
- Wat Unreal zelf maakt (`Content/Plas`, `Saved`, `Intermediate`) komt niet in git; het project bouwt de scène zelf op.

## Met meer threads tegelijk

- Iedereen werkt op een eigen branch vanaf `claude/project-thread-hshykr`. De hoofdthread voegt samen, draait alle tests en is de enige die op de pc bouwt.
- Heb je een nieuw level nodig? Laat `VERSIE` met rust en schrijf in je bericht welke onderdelen anders zijn, als `gebied|naam` (zie `onderdelen` in `plas_bouw.py`; in Harderhaven is dat bijvoorbeeld `harderhaven|harderhaven/haven`). De hoofdthread zet ze bij `ANDERS` in `plas/deel.py`; dan bouwt de pc alleen die onderdelen.
- Zet een nieuw model in een eigen onderdeel, en hernoem bestaande onderdelen liever niet: dat scheelt een hele bouwronde.
- Stuur erbij: de commit, met welke starter je foto's maakt, en waar we op de beelden op moeten letten.

## Nog onzeker

- **Snelheid op de laptops van de scouts.** Nog niet gemeten. Valt het tegen bij stap 2, dan is dat het moment om opnieuw te kiezen.
- **Grootte van de download.** Een Unreal-spel is meestal groter dan nu.
- **Casper** bouwt ook mee aan de Godot-versie en moet dit weten voordat hij verdergaat.
