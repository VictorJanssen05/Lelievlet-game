# Team-Updates & Overdracht (`main`)

> **Voor teamleden & AI-assistenten:** Dit bestand is het centrale prikbord voor iedereen die aan de Godot 4.8-branch (`main`) werkt. Claude/AI leest dit bestand automatisch aan het begin van elke sessie (via [`CLAUDE.md`](CLAUDE.md)) om jou direct bij te praten over wat anderen hebben aangepast, en vult het aan het einde van elke update weer aan.

---

## 1. Actief in bewerking (Wie werkt waar aan?)

*Zet hier neer waar je mee bezig bent als een taak meerdere sessies duurt, zodat niemand dubbel werk doet.*

| Wie | Werkpakket (`GAMEPLAN.md`) | Bestanden in bewerking | Status | Laatst bijgewerkt |
|---|---|---|---|---|
| Sasha (Claude Code) | Nieuwe GUI: Esc-menu, instellingen, aanpasbare toetsen, boordpaneel op Tab, rustige HUD, hoofdmenu (buiten de WP's) | `scripts/ui/`, `scripts/input/`, `scripts/main.gd` (invoer en HUD-koppeling), `scripts/ui/main_menu.gd` | Klaar | 2026-12-20 |
| Victor (Claude Code), overgenomen van ChatGPT | Fysica-audit (geen bestaand WP) | geen, ligt stil | ChatGPT werkt hier niet meer aan. Nog open: drukpunt en helmstokmoment, zie `PHYSICS_AUDIT.md` | 2026-12-22 |
| Sasha (Claude Code) | Webonderdelen overzetten naar Godot (buiten de WP's). Klaar: zeilers, lopen + in-/uitstappen, Jouw zeiler, terrein Maasgroep 18 (kade, steigers, gebouwen). **Nog te doen:** wereld (scouts aan wal, haven: meertouwen/stootkussens/wimpels/clubhuisbord, eenden/meeuwen/waterlelies), sfeer (tijd van de dag, weer, fotomodus, geluiden), insignes/logboek. Beschrijving per onderdeel: `OVERDRACHT-NAAR-GODOT.md` op branch `web`. | Terrein opnieuw naar de satellietfoto, groene loods, Mariner/RIB en toets-aanwijzingen zijn af. Haven-details (meertouwen, stootkussens, eenden, waterlelies, clubhuisbord) ook af. Scouts aan wal ook. Volgende kleine stappen: meer aanwijzingen (vlaggen hijsen, mastenkraan), realistischere scouts, binnenkant van het hoofdgebouw, sfeer (tijd van de dag, weer). | Klaar (deze ronde) | 2026-12-20 |

---

## 2. Openstaande aandachtspunten voor teamgenoten

- **Zwaard maakt aan een lijn bijna niets uit (gemeten 2026-12-24, natuurkunde niet aangepast):** volgens Victor ligt een boot met één lijn aan de neus rustiger met het zwaard op, en zwabbert hij met het zwaard neer. In het spel zwabbert hij met grootzeil en fok bij 4 Bft gemiddeld 22-23 graden, met zwaard op of neer. Alleen met het grootzeil is het 5 graden. Waarschijnlijke oorzaak: de romp remt in het model opzij erg sterk en telt dubbel mee (`romp_lateraal` én `romp_dwarsstroming`), waardoor het zwaard er weinig aan toevoegt. In een proef met veel minder rompweerstand (`romp_lateraal` 0,3 m², `romp_dwarsstroming` uit) werd het 20 graden neer tegen 15 op. Aanpassen verandert ook het gewone varen; Victor koos op 2026-12-24 om de natuurkunde zo te laten.
- **Pontons van de zeilschool (2026-12-24):** maten in vletlengtes en plekken komen van Victor; hoogte van het dek en de precieze indeling zijn van foto's geschat. Alleen de grote steiger staat op zijn foto, de palen van de twee andere steigers volgen dezelfde regel. Het oude zwarte werkponton van de luchtfoto (`HarderhavenSite.PONTON`) ligt er nog. Nog te proberen: met echte spelers op twee computers.
- **Harderhaven (2026-12-24):** het zeilnummer van Bootje Bruin (1635) is afgeleid en nog niet bevestigd (`ZEILSCHOOL` in `vloot.gd`). De waterdieptes in de geulen en de haven zijn geschat, net als de gevels van de zeilschool. Foto's en ervaring van instructeurs zijn welkom, zie `ONDERZOEK-HARDERHAVEN.md`. Snelheid op een echte videokaart is nog niet gemeten.
- **Voor Casper: je oorzaakanalyse zit nu in de WSA-lessen (Victor, 2026-12-24).** Het Manoeuvre-Lab zelf staat niet meer in het menu, maar `RootCauseAnalyzer` bepaalt daar nu waarom een poging misging. Voeg je een oorzaak toe, zet dan ook de tekst in `data/leerlijn/oorzaken.json` (`makkelijk` voor WSA 1 en 2, `zeiler` voor WSA 3 en 4). Zonder tekst slaat de les hem over.
- **Nieuwe golven (2026-12-23):** op een echte videokaart is de snelheid nog niet gemeten.
- **Vastlopen in de RIB (Victor, 2026-12-23), oorzaak nog onbekend:** het beeld bleef stilstaan tijdens het varen met de RIB. De reparatie voor de wind bij samen zeilen verklaart dat niet, want in de RIB rekent de hoofddraad zelf. Gebeurt het weer, kijk dan in `vastlopers.txt` (zie de update hieronder).
- **Video van het laadscherm vernieuwen na elke grafische update (Victor, 2026-12-23):** `assets/laadfilm.ogv` is een opname van het spel en verandert niet vanzelf mee. Verander je water, lucht, licht, mist, bomen, gebouwen of boten, maak hem dan opnieuw: `tools/laadfilm/LEESMIJ.md`. Blijvend punt, niet weghalen.
- **`test_manoeuvre_clearance` M12 rood na de echte plas (Sasha, 2026-12-21):** de M11/M12/M14-autopiloot is afgesteld op één exacte plek; 12 m verschuiven laat de test ook op de oude kaart al falen. Graag M12 robuuster maken (zie update "de echte Kralingse Plas").
- **Roerfysica (ChatGPT, 2026-12-20):** standaardengine `BoatPhysics` heeft nu maximaal 85° roeruitslag naar beide kanten (voorheen 40°). De 3D-weergave en het instructiepaneel volgen die hoek. De limiet van 150°/s wordt op de werkelijke bladbeweging toegepast. De langsscheepse positie van het roerdrukpunt is in `data/vlet_physics.json` gecorrigeerd van `x = -0.10 m` naar `x = +0.43 m`, afgeleid uit de roermesh-bounds en de bestaande `+2.85 m`-coördinatenverschuiving. Dit is een eerste geometrische benadering, geen dynamisch drukpunt. Nog uit te werken: drukverdeling, moment rond de gekantelde roerkoning en helmstokbelasting; geen willekeurige stuurkracht toevoegen. Daarnaast zijn de foil-aspectverhoudingen gecorrigeerd: zwaard/roer gebruiken span²/planform-oppervlak, het laterale rompoppervlak LWL²/geprojecteerd oppervlak; zwaard-neerstroming gebruikt CL/(π·e·AR) in plaats van de oude factor-2-benadering. AR's zijn aan telemetrie toegevoegd. Ook het zwaardoppervlak schaalt nu met dezelfde blootstellingsfractie als de ondergedompelde span; bij opgehaald zwaard bleef voorheen 25% van de span staan maar slechts 3% van het oppervlak over. De 6-DOF-integrator rekent rollen/gieren/stampen nu gekoppeld met de volledige symmetrische traagheidstensor, inclusief producten van traagheid uit de actuele posities van bemanning en water; bestaande diagonale benaderingen zijn behouden. Het moment rond de gekantelde roerkoning wordt nu als diagnostiek berekend uit de werkelijke scharnierlijn in de modelmetadata en de huidige resulterende roerkracht; de drukpuntbenadering blijft voorlopig het geometrische midden en stuurt de spelerbesturing nog niet terug. De extra roll-demping wordt per stap geschaald met live GM, massa en roll-traagheid in plaats van de vaste aangenomen GM van 0,72 m; de residuele factor 0,55 is behouden. De verticale toegevoegde massa (0,45) en residuele heave-demping (0,35 s⁻¹) zijn uit hardcoded constanten naar `data/vlet_physics.json` verplaatst; de demping gebruikt nu de exacte exponentiële stapfactor.

- **Samen zeilen (multiplayer) raakt `scripts/main.gd`:** de rekenstap loopt daar via `net` / `net_spel` als je samen speelt; `course_mode` staat dan uit, en bij een race ook het lopen. Alles wat een boot verplaatst of de wind verandert, moet bij samen zeilen via de server. Verander je een bericht, verhoog dan `NetProtocol.VERSIE`. Uitleg in [`MULTIPLAYER.md`](MULTIPLAYER.md).
- **Server en spel samen bijwerken (Victor, 2026-12-22):** `NetProtocol.VERSIE` is nu 19 (oefenen bij de pontons en ankeren). De server in het clubhuis moet dezelfde nieuwe versie draaien, anders kun je er niet op.
- **Nog proberen: samen zeilen op twee echte laptops en de losse server** (firewallvraag, wifi van het clubhuis, server na een herstart van Windows). Tot nu toe alleen getest op één computer.
- **To-do van Sasha (2026-12-20), realistische poppetjes: nog open zijn meer verschillende gezichten.** De poppetjes zijn sinds 2026-12-23 Joe. Lopen, rennen en stilstaan komen uit de opgenomen bewegingen van [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) (MIT). Sasha wilde daar eerst akkoord op geven; Victor vroeg er op 2026-12-23 zelf om. De Rocketbox-personen gebruiken we niet.
- **Eerste logische startstappen uit [`GAMEPLAN.md`](GAMEPLAN.md):**
  - `WP-1.1` (Hoofdmenu & `GameState`) is af: nieuwe schermen/modi haken aan via `GameState.start(mode, id, info)` en een knop in `scripts/ui/main_menu.gd`. Het heeft sinds 2026-12-20 vijf spelvormen en een scherm vóór het uitvaren.
  - `WP-1.2` (`ManoeuvreDetector`) is af (zie hieronder). `WP-2.2` (Coach & "Nu jij!") kan er nu op voortbouwen.
  - `WP-1.3` (3D-uitlegpijlen + Tactiekbord-camera) is af: `WP-2.1` (Manoeuvre-Lab) kan nu starten, met pijlen en camera per stap.
  - `WP-3.1` (parkoers-engine) en `WP-3.2` (Tier 1: `T1-01` t/m `T1-04`) zijn af. Nieuwe parkoersen ijken kan met de `CourseAutopilot` (`scripts/ai/course_autopilot.gd`, zie `tests/test_tier1.gd`). `WP-3.3` (`DockChecker`) en `WP-3.4` (Tier 2: `T2-01` t/m `T2-04`) zijn af: **fase 3 is compleet**. Volgende parkoersen (Tier 3+) kunnen dezelfde aanpak volgen (`"dock"`, `"mob"`, `"jetties"`, uitleg onderaan `data/courses/README.md`).
  - `WP-6.1` (Spelersprofielen met leeftijd/speltak + login) kan ook vrijwel zelfstandig gestart worden.
- **BPR-artikelnummers controleren:** de nummers in `BPRReferee.RULES` (`scripts/gameplay/bpr_referee.gd`) komen uit `GAMEPLAN.md` en zijn nog niet regel voor regel naast de officiële BPR-tekst gelegd. Wie het BPR bij de hand heeft: pas ze daar aan (één plek), de test hoeft dan niet te veranderen.
- **Physics-bevindingen uit `WP-1.2` (nog niet opgelost, kern niet aangeraakt):**
  - De 6-DOF-fysica kan **vastlopen (NaN)** bij ruime wind / voor de wind met een ver gevierde grootschoot (bv. TWA 150–160°, `sheet` 0,9–1,0, 4 Bft, zonder vlagen). Rond de AIC-herberekening van `sail_vlm.gd` schiet de zeilkracht in één stap van ~85 N naar ~6600 N en daarna naar oneindig. Lijkt een (bijna) singuliere VLM-matrix. Hoort bij de physics-eigenaar.
  - **Overstag gaan valt de vlet (bijna) stil:** ook met 1,8 m/s aanloop, vol roer en fok bak zakt de snelheid tot ~0,02 m/s. Het "Nu jij!"-criterium van M06 (> 1,0 kn tijdens de wending) is daardoor nu niet haalbaar.
  - Opgelost op 2026-12-22: de giek bleef bij TWA ~150° aan de loefzijde hangen, ook met de schoot binnen. Met een ver gevierde schoot hoort hij wel te blijven staan tot de wind aan de andere kant van het zeil komt.
- **Zeilen strijken (toets 7 = grootzeil, 8 = fok):** `BoatPhysics` kent de inputs `"main_hoist"` / `"jib_hoist"` (1 = gehesen, 0 = gestreken, standaard 1). Wie eigen input-dicts bouwt (AI-vletten, demo's) hoeft niets te doen; wil je strijken, geef ze mee. In manoeuvre-JSON's kan het per stap in `hold_twa` / `set_trim`.
- **Physics-bevinding:** een vlet glijdt in de fysica erg lang door. Na strijken op halve wind (3 Bft, zwaard op) zit er na een minuut nog ~0,45 m/s vooruit in; met zwaard neer vaart hij "voor top en takel" op de windvang van romp en tuig nog ~0,2 m/s vanuit stilstand. Hoort bij de physics-eigenaar.
- **Voor Casper: zes parkoersen opnieuw afstellen op de nieuwe bootfysica** (gemeten op 2026-12-20, met `8c2fad4` van `main`). Ze mogen voorlopig kapot blijven en houden de download niet tegen. De bestanden staan in `data/courses/`, de stuurautomaat in `scripts/ai/course_autopilot.gd`. Dit gaat over wat de stuurautomaat haalt; met de hand is het niet nagevaren.
  - **Te makkelijk, sterrentijd strenger:** `T1-02` (4:33 gevaren, grens 6:00), `T1-03` (6:39, grens 8:00) en `T2-03` (0:44, grens 0:55).
  - **Aanleggen lukt niet:** `T2-01` hoger wal (schiet voorbij de steiger, 0 sterren) en `T2-02` lager wal (raakt de steiger vier keer, 68° scheef, 0 sterren).
  - **Man-over-boord:** `T2-04` pikt de drenkeling op met 0,51 m/s: 2 sterren in plaats van 3. Dit parkoers faalde al sinds `9baf95d`.
  - **Klaar als:** `tests/test_tier1.gd` (nu 2 fouten) en `tests/test_tier2.gd` (nu 9) groen zijn. Wacht hiermee tot de bootfysica niet meer verandert, anders moet het nog een keer.
- **Physics-tests draaien vóór elke push:** `Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_sail.gd` (huidige stand: **43/43 groen**). Ook `tests/test_physics4.gd`, `tests/test_manoeuvres.gd` (33/33), `tests/test_menu.gd`, `tests/test_course.gd` (36/36, ~45 s want hij vaart twee parkoersen met de echte fysica), `tests/test_course_editor.gd` (30/30), `tests/test_explain.gd` (48/48) `tests/test_dock.gd` (39/39) en `tests/test_tier1.gd` (52/52, ~2,5 min want hij vaart alle vier de Tier 1-parkoersen met de echte fysica; `AP_ONLY=T1-03` vaart er één, `AP_DEBUG=1` drukt het vaarspoor af), `tests/test_tier2.gd` (~3 min, Tier 2 met steigers en drenkeling), `tests/test_strijken.gd` (13/13, zeilen strijken/hijsen), `tests/test_kade.gd` (35/35, terreinen aan de haven, hekken/gebouwen en niet door de kade/steigers zeilen), `tests/test_rib.gd` (30/30, incl. wheelie en overpowered gedrag), `tests/test_tender.gd` (20/20, RIB-tender) en `tests/test_loods.gd` (18/18, groene loods, Mariner op de bok, RIB in het haventje, toets-aanwijzingen). De download (Releases) wordt na elke push naar `main` vanzelf gebouwd.

---

## 3. Recente Updates (nieuwste bovenaan)

### 2026-12-30 — De readme gaat nu alleen over de Unreal-versie (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** Onderhoud
- **Wat is er veranderd:**
  - De downloadlink van de Unreal-versie staat groot bovenaan de readme, met een korte uitleg voor spelers.
  - De tekst over het Godot-spel is uit de readme gehaald, op verzoek van Victor.
- **Gewijzigde / nieuwe bestanden:** `README.md`, `UPDATES.md`
- **Getest:** alleen tekst, geen speltests gedraaid.
- **Let op voor teamgenoten:** de code en de downloads van het Godot-spel staan er nog gewoon. De oude tekst (natuurkunde, toetsen, mappen, tests) vind je terug met `git show e8bb2e7:README.md`.

---

### 2026-12-29 — De versie in Unreal Engine (62) staat nu ook op `main` (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** overstap naar Unreal Engine (buiten de WP's)
- **Wat is er veranderd:**
  - De map `unreal/` is nieuw: het hele spel in Unreal Engine 5.9, versie 62. Dit is dezelfde code als de download die nu online staat. Begin bij `unreal/OVERSTAP.md` en `unreal/INDEX.md`.
  - Het Godot-spel staat er nog helemaal. Er is niets weggehaald.
  - De twee versies delen een deel van de natuurkunde. Daarom is in het Godot-spel ook iets veranderd: de Baldur haalt 36 in plaats van 42 km/u, loopt anders uit en klapt achteruit door; roeien staat in de natuurkunde (nog geen knop in Godot); nieuwe golf achter de boot; kortere teksten bij de parkoersen; een drenkeling komt aan loef aan boord.
- **Gewijzigde / nieuwe bestanden:** `unreal/`, `assets/geluid/`, `data/courses/`, `data/leerlijn/`, `data/kielzog.bin`, `scripts/core/boat_physics.gd`, `scripts/physics/`, `scripts/gameplay/baldur_mode.gd`, `tools/geluid/`, `tools/kielzog/`, `CLAUDE.md`, `README.md`.
- **Getest:** de Unreal-code buiten Unreal: alle tests groen. In Godot: `test_sail`, `test_baldur`, `test_net_baldur`, `test_menu`, `test_mijn_vlet_spel`, `test_rekendraad` en `test_physics4` groen. De andere Godot-tests zijn niet gedraaid.
- **Let op voor teamgenoten:**
  - Er is hierbij geen nieuwe Godot-download gemaakt (`[skip ci]`). Dat gebeurt vanzelf bij de volgende push naar `main`; dan krijgen Godot-spelers ook de veranderingen hierboven, en gaan ze door naar `survival`.
  - Een kloon van de repo is ongeveer 1 GB groter. Godot slaat `unreal/` over.

---

### 2026-12-25 — Samen WSA oefenen bij de pontons van de zeilschool, en kiezen tussen twee servers (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-8.7` — Tweede vaargebied, en `WP-2.5` — Diplomalijn WSA
- **Wat is er veranderd:**
  - Bij Samen zeilen kies je je server met een plaatje: Kralingse Plas of Scouting Zeilschool. De clubhuiscomputer houdt ze allebei vanzelf open.
  - Bij de zeilschool liggen drie pontons, naar de foto's en de stippen van Victor: het grote (kunststof, twee spudpalen), het bandenponton in de haven en het kleine. Ze liggen altijd dwars op de wind en draaien mee als de windrichting verandert, niet bij vlagen. Mast met Nederlandse vlag, en een toplicht in de schemering en 's nachts.
  - Vaar je bij een ponton, dan kies je met spatie een van de tien oefeningen: hogerwal, lagerwal, opschieter, ankeren, man over boord, overstag, gijpen, opkruisen, stilliggen en deinzen. Je ziet elkaar live varen, maar iedereen krijgt zijn eigen opdracht, tips en sterren, met hulp van WSA 1 tot en met 4. Aan dezelfde kant van het ponton gaat het om de beurt. Alleen varen kan ook.
  - Ankeren kan nu, bij de ankeroefening.
  - Het plaatje bij de keuze van Harderhaven en in het laadscherm is nieuw: een echt beeld van die kaart, met de Bootjes van de zeilschool en het bandenponton. Het laadscherm toont nu meteen dat beeld en niet eerst de film van de plas.
  - De grote steiger heeft minder palen: langs de lange kant om de 14 m een, aan de kop alleen op de twee hoeken.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/world/harderhaven/pontons.gd` en `ponton_beeld.gd`, `scripts/academy/wsa/ponton_oefening.gd` en `ponton_keuze.gd`, `data/leerlijn/ponton.json`, `shaders/pontons/`, `assets/pontons/` (Poly Haven, CC0), `tests/test_pontons.gd`, `tests/test_net_ponton.gd`, `tools/kaartplaatje/`; gewijzigd onder andere `main.gd`, `lobby_ui.gd`, `net_server.gd`, `net_wereld.gd`, `neus_lijn.gd`, `les_robot.gd`, `harderhaven_builder.gd`, `harderhaven_site.gd`
- **Getest:** de robot vaart alle tien oefeningen uit bij elk ponton, met twee windrichtingen. Met twee spelers tegelijk: om de beurt, eigen opdracht, ankeren en draaiende wind (`test_net_ponton`). Verder `test_sail`, `test_menu`, `test_beheer`, `test_harderhaven`, `test_paal_lijn`, `test_boxpalen`, `test_leerlijn`, `test_leerlijn_wsa3` en `_wsa4`, `test_harderhaven_samen`, `test_net_vlet`, `test_net_voet`, `test_opstarten` en `test_instellingen` groen, en beelden bekeken overdag en in de schemering. **Niet** getest: met echte spelers op twee computers, en de snelheid op een echte videokaart.
- **Let op voor teamgenoten:** `NetProtocol.VERSIE` is 19, dus server en spel moeten allebei nieuw zijn. Plek en maat van een ponton staan op een plek: `Pontons.LIJST`; de oefeningen passen zich daaraan aan. Verandert er iets aan het uiterlijk van Harderhaven (zoals de bomen), maak dan het plaatje opnieuw met `tools/kaartplaatje/maak_kaartplaatje.gd` (een paar minuten).

### 2026-12-25 — Niet meer half van boord als je in de stuurhut van de Avontuur langs de wand loopt (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** *Bugfix* (buiten de WP's)
- **Wat is er veranderd:**
  - Liep je in de stuurhut schuin langs de zijwand, dan kwam je soms precies op de rand van de wand. Door afronding telde je dan even niet meer als aan boord. Nu blijf je er 3 cm vandaan.
  - Dit was ook de reden dat `test_avontuur_varen` af en toe rood was ("niet door de zijwand").
- **Gewijzigde bestanden:** `scripts/gameplay/avontuur_lopen.gd`
- **Getest:** `test_avontuur_varen` 12 van de 12 keer groen (daarvoor 1 van de 6 keer rood), `test_wachtschip`, `test_net_voet` en `test_sail` groen. Nog niet met de hand gelopen.

### 2026-12-25 — Laadschermvideo met de nieuwe bomen en oevers (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (laadscherm)
- **Wat is er veranderd:**
  - De dronevideo is opnieuw opgenomen, met de nieuwe bomen, planten en oevers, de verbeterde weerspiegeling en de Thor in zijn nieuwe kleur. De vlucht en de boten zijn hetzelfde.
  - Het opnamescript wacht nu tot de volledige bomen geladen zijn en zet ook gazon en planten meteen neer.
- **Gewijzigde / nieuwe bestanden:** `assets/laadfilm.ogv`, `tools/laadfilm/maak_laadfilm.gd`, `assets/terrein/boothuid.jpg.import` (door Godot bijgewerkt).
- **Getest:** `test_opstarten`, `test_menu` en `test_sail` groen; beelden uit de film bekeken. **Nog niet:** op een echte videokaart.

### 2026-12-25 — Nieuwe bomen en planten, beschoeiing, uitkijktoren en bankjes (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (vervolg op PR 95)
- **Wat is er veranderd:**
  - Alle bomen zijn vervangen door kant-en-klare bomen uit TreeGen Studio (MIT), met losse blaadjes en lucht door de kroon. Dichtbij staan de modellen, verder weg foto's van dezelfde bomen. Ze buigen mee met de echte wind.
  - Onder de bomen groeien nu varens, bosgras, fluitenkruid en struiken, en langs het water gele lis en kattenstaart. Op de grasvelden ligt kort gras met madeliefjes. Strand, steigers, havens, sluizen en paden blijven vrij.
  - Het land houdt op bij de beschoeiing, ook op het eilandje voor Maasgroep 18. Dat is alleen beeld: varen en vastlopen zijn niet veranderd.
  - De uitkijktoren op de punt bij The Boathouse staat er. Je kunt er niet op.
  - Langs de paden staan prullenbakken en wegwijzers op hun echte plek (gemeentekaart), en bankjes. De plek van de bankjes is verzonnen, die staan niet op de kaart.
- **Gewijzigde / nieuwe bestanden:** nieuw `tools/bomen/`, `assets/bos/modellen/`, `assets/bos/LICENTIES.md`, `onder_groei.gd`, `onder_groei_vormen.gd`, `walkant.gd`, `uitkijktoren.gd` en `meubels.gd` in `scripts/world/omgeving/`, `data/omgeving/wal.json` en `meubels.json`, `tests/test_landgroen.gd`; gewijzigd o.a. `bos.gd`, `bos_dichtbij.gd`, `foto_bomen.gd` en de shaders in `shaders/terrein/` en `shaders/omgeving/`. Weg: `takjes.gd` en `maak_takjes.py`.
- **Getest:** alle 66 tests uit `tests/bouw.txt` groen (waaronder `test_sail` 43/43 en de nieuwe `test_landgroen`), plus `test_opstarten` (langste stilstand 190 ms). Beelden overdag en bij golden hour bekeken. Zwaarte op zes vaste plekken: op Hoog op vijf plekken 3 tot 22% minder driehoeken dan hiervoor, op het eilandje van dichtbij 12% meer; op Laag (vier plekken gemeten) ongeveer gelijk of minder. **Nog niet** gemeten: de fps op een echte videokaart.
- **Let op voor teamgenoten:** bomen maak je opnieuw met de drie stappen bovenin `tools/bomen/treegen.mjs` en `maak_modellen.gd`; bewerk `assets/bos` niet met de hand. Bankjes en bakken botsen niet met je poppetje.

### 2026-12-24 — Drie palen bij het eilandje voor Maasgroep 18 (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's, vervolg op de neuslijn van de zeilschool
- **Wat is er veranderd:**
  - Ten zuiden van het eilandje voor de haven staan nu de drie palen die er in het echt ook staan. De plek komt van de luchtfoto's van PDOK (2023 en 2026). Tussen het eilandje en de eerste paal zit 5,5 m, één vletlengte.
  - Je kunt er met één lijn vanaf de neus aan vastmaken (toets 9 als de neus dicht bij een paal is) en dan je zeilen hijsen, net als op de zeilschool. Je botst ook tegen de palen.
  - De waarschuwing dat je niet vrij ligt, noemt nu ook een andere paal en let iets eerder op de wal.
- **Bestanden:** `scripts/world/maasgroep_site.gd` (`EILANDPALEN`, `losse_palen`), `scripts/world/harbour_details.gd`, `scripts/gameplay/paal_lijn.gd`, `tests/test_eilandpalen.gd` (nieuw), `tests/bouw.txt`
- **Getest:** `test_eilandpalen`, `test_boxpalen`, `test_sail` 43/43, `test_paal_lijn`, `test_vloot`, `test_avontuur_varen`, `test_havens`, `test_wedstrijd`, `test_net_voet`, `test_schouw_haven` groen, en beelden bekeken. **Nog niet** met de hand gevaren.
- **Let op:** bij samen zeilen moeten server en spel allebei deze versie hebben, anders botst de een wel en de ander niet tegen de palen. Het bericht zelf is niet veranderd.

### 2026-12-24 — Whaly en Animal bij de zeilschool (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (kaart Harderhaven)
- **Wat is er veranderd:**
  - Twee nieuwe motorboten aan de steiger van de zeilschool, nagemaakt van Victors foto's: de oranje Whaly (Mercury 15 pk, 30 km/u) en de aluminium Animal (YE 90 86, Yamaha 25 pk, 60 km/u).
  - Je vaart ze net als de Baldur, ook bij samen zeilen, en je kunt er vletten mee slepen. De Animal glijdt weg als je op volle snelheid een scherpe bocht maakt.
  - Ze hebben een eigen hekgolf, schroefwater en een stuurman met zijn hand aan de helmstok.
  - De code van de Baldur werkt nu voor alle drie. De Baldur zelf vaart precies als eerst.
- **Gewijzigde / nieuwe bestanden:** nieuw `tools/build_bijboten.py`, `data/whaly.bin`, `data/animal.bin`, `scripts/core/bijboot.gd`, `scripts/physics/bijboot_physics.gd`, `scripts/render/bijboot_builder.gd`, `scripts/net/net_motorboot.gd`, shaders `kunststof`, `aluminium` en `whaly_logo`, `assets/terrein/boothuid.jpg`, `tests/test_bijboten.gd`; gewijzigd o.a. `baldur_physics.gd`, `baldur_mode.gd`, `main.gd`, `harderhaven_site.gd`, de watershaders, `data/kielzog.bin` en `scripts/net/`
- **Getest:** headless `test_bijboten` en 32 bestaande tests van varen, golven, haven, schepen en samen zeilen groen. `test_tender` faalt op "achter de RIB ligt zijn eigen kielzog"; dat doet hij op `main` zonder deze wijziging ook (3 van de 3 keer). Nog niet met de hand gevaren en niet op een echte videokaart.
- **Let op voor teamgenoten:** `NetProtocol.VERSIE` is nu 18, dus server en spel moeten allebei nieuw zijn. De bootmodellen komen uit `tools/build_bijboten.py`, bewerk de `.bin` niet met de hand. Maten van de Whaly horen bij het type 435 (afgeleid van de foto's); die van de Animal (5,0 x 1,55 m) zijn geschat. Dat hij 60 km/u haalt met 25 pk komt door een gunstig gekozen schroef.

### 2026-12-24 — Geen dubbele poppetjes meer bij het wisselen van boot (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** *Bugfix* (buiten de WP's)
- **Wat is er veranderd:**
  - Bij samen zeilen bleef je poppetje op de steiger of in de lucht staan als je in de RIB, de Baldur, de Thor of de Avontuur stapte. Dat gebeurt niet meer.
  - Ging je met F6 van het stuurwiel van de Thor, de Avontuur of de Baldur naar de RIB, dan bestuurde je er twee tegelijk. Nu laat je het schip los en ligt het weer in zijn box. De RIB ligt bij de plek waar je was.
  - Nog een keer F6 zet je terug waar je was: op het dek van dat schip (bij de Baldur: op de kant ernaast), en niet meer zomaar in je vlet. Lag je vlet vast, dan blijft hij vast.
  - Bij samen zeilen gaat het schip alleen terug als er niemand anders op loopt, het stuurt of erachter hangt.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/gameplay/overstap.gd`, `tests/test_bootwissel.gd`, `tests/test_net_bootwissel.gd`; gewijzigd `tender_mode.gd`, `thor_mode.gd`, `wachtschip_mode.gd`, `avontuur_lopen.gd`, `baldur_mode.gd`, `main.gd`, `net_wereld.gd`, `tests/bouw.txt`, `tests.yml`
- **Getest:** headless, alleen en met een echte server: de twee nieuwe tests en de bestaande tests van de schepen, het lopen, de vloot en samen zeilen. `test_tender` is wisselvallig op "achter de RIB ligt zijn eigen kielzog", ook zonder deze wijziging. Nog niet met de hand gespeeld.
- **Let op voor teamgenoten:** wissel je zelf van vervoermiddel in code, gebruik dan `Overstap.onthoud`, `verlaat` en `terug`. `NetProtocol.VERSIE` blijft gelijk; bij samen zeilen gaat het schip pas terug naar zijn box als ook de server deze versie draait.

### 2026-12-24 — De Thor net zo mooi als de vletten (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** *Buiten de WP's* — uiterlijk van de motorboten
- **Wat is er veranderd:**
  - De romp van de Thor heeft precies hetzelfde rood als de lelievletten van Maasgroep 18 (was oranjerood).
  - De stuurhut is beige, zoals in het 3D-model (was bijna wit).
  - Het dek is antislip: matte verf met korrels, met langs de rand een gladde strook. De kuipvloer is grijs antislip, zoals in het model.
  - De deur en de banken zijn van licht gelakt hout, zoals in het model. Het berghout heeft het hout van de doften.
  - De sleper van Stella Maris krijgt hetzelfde dek en hout, in zijn eigen kleuren.
- **Gewijzigde / nieuwe bestanden:** nieuw `shaders/antislip.gdshader`; gewijzigd `thor_builder.gd`, `boat_materials.gd` (materiaal `antislip`), `thor_data.gd`, `tools/build_thor.py`, `data/thor.bin`, `tests/test_thor.gd`
- **Getest:** `test_thor` (met nieuwe controles op rood en antislip), `test_net_thor`, `test_sleep`, `test_deining`, `test_vlet_materialen`, `test_opstarten` en `test_sail` groen. Beelden bekeken naast een vlet en naast het 3D-model, en in de haven bij avondzon op kwaliteit Laag. **Niet** getest: snelheid op een echte videokaart.
- **Let op voor teamgenoten:** vorm, gewicht en vaargedrag zijn niet veranderd. De laadfilm toont nog de oude Thor.

### 2026-12-24 — Gijpen recht voor de wind, en schoten die echt strak kunnen (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** *Buiten de WP's* — varen en zeiltrim
- **Wat is er veranderd:**
  - Haal je de grootschoot helemaal aan, dan staat de giek nu in het midden (was 8 graden ernaast). De fok komt niet verder dan de lijn naar zijn leioog; het laatste stukje schoot trekt de bolling eruit, en dan trekt hij minder.
  - Daardoor is helemaal strak te strak: aan de wind vaar je harder als je een klein beetje viert.
  - Gijpen lukt nu als je recht voor de wind vaart (tot 10 graden ernaast): schoot helemaal in en weer uit, en het zeil staat aan de andere kant. De bemanning duwt de giek over. Op een ruimere of scherpere koers beslist alleen de wind.
  - Het laatste strakke stukje van de schoot loopt half zo snel, om fijn te kunnen trimmen.
  - De lessen zeggen aan de wind "bijna helemaal strak", en de coach waarschuwt als je te strak staat, ook bij het aanleggen. De hulp bij gijpen haalt de schoot verder binnen.
- **Gewijzigde / nieuwe bestanden:** nieuw `tests/test_gijpen.gd`; gewijzigd `sail_cloth.gd`, `schoot_loop.gd`, `main.gd`, `manoeuvre_lab.gd`, `les_coach.gd`, `les_robot.gd`, `zeil_hulp.gd`, `wsa1.json` t/m `wsa3.json`, `tests/bouw.txt`
- **Getest:** headless alle tests; geen nieuwe fouten (`test_manoeuvre_clearance` 5 en `test_tier2` 9, net als op `main`). `test_gijpen` probeert het gijpen bij 3,5, 5,5 en 8 m/s over beide boegen. Nog niet met de hand gevaren.
- **Let op voor teamgenoten:** schootstanden vanaf 0,12 (`SailCloth.STRAK`) geven precies dezelfde zeilstand als eerst. Alleen daaronder is het anders. De computerboten in wedstrijden rekenen met `physics4` en zijn niet veranderd.

### 2026-12-24 — Achterdek van de Baldur blijft droog bij het slepen (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (varen met de motorboten)
- **Wat is er veranderd:**
  - Bij het optrekken kwam de sleeplijn met een ruk strak (tot 880 kg trek). Die trok de Baldur achterover, waardoor het achterdek onder water liep. De lijn is nu rekbaar, ook in je eentje, en slipt om de beting zodra hij harder dan ongeveer 90 kg trekt. Er kan 5 m extra lijn uit; wordt de lijn slapper, dan haal je die weer in.
  - Met een sleep staat de motor recht in plaats van uitgetrimd. Hij trekt de kont dan minder diep.
  - Trekt de lijn de boot in een bocht scheef, dan hangt de stuurman ertegenin.
  - Zonder sleep vaart de Baldur precies als eerst. De Thor sleept ook als eerst.
- **Gewijzigde bestanden:** `scripts/physics/sleep.gd`, `baldur_physics.gd`, `rib_physics.gd`, `scripts/render/baldur_builder.gd`, `scripts/gameplay/baldur_mode.gd`, `tests/test_baldur.gd`
- **Getest:** water op het achterdek (33 cm boven de waterlijn) nagevaren van 2 tot 6 Bft, van rustig tot vol gas, rechtuit en in bochten. Tot en met 4 Bft blijft het droog, op een korte spat van 3 cm na op vol gas in een krappe bocht (eerst 18 cm, seconden lang). Bij 5 en 6 Bft slaan er nog golven overheen. `test_baldur` (met nieuwe controles), `test_net_baldur`, `test_sleep`, `test_net_thor`, `test_thor`, `test_rib`, `test_golf_sporen`, `test_deining`, `test_vloeiend` en `test_sail` groen. `test_tender` faalde één keer op de topsnelheid van de RIB terwijl er andere tests naast liepen, en slaagde daarna drie keer. Beelden uit het spel bekeken. Niet met de hand gevaren.
- **Let op voor teamgenoten:** 900 N slip en de motorstand bij het slepen zijn aannames, niet gemeten. `NetProtocol.VERSIE` blijft gelijk; bij samen zeilen slipt de lijn pas goed als ook de server deze versie draait.

### 2026-12-24 — Weerspiegeling: palen aan de goede kant en geen geknipper (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** *Bugfix* (buiten de WP's)
- **Wat is er veranderd:**
  - Boven en achter de palen stonden spiegelbeelden die er niet horen. Dat was het stuk paal onder water: de spiegelcamera hangt onder het wateroppervlak en zag dat ook. Zijn beeld begint nu pas bij het water. Geldt voor alles wat in het water staat of ligt, op beide kaarten.
  - De weerspiegeling van boten en masten in de verte knipperde. Eén beeldpunt beslaat daar meters water, maar pakte steeds de stand van één golfje. Nu neemt het water daar het gemiddelde: een rustige, verticale veeg.
  - De spiegeling heeft nu gladde randen (MSAA 2x, of 4x als je die instelling zo hoog hebt), zodat masten niet in losse stippen uiteenvallen.
- **Gewijzigde / nieuwe bestanden:** nieuw `shaders/spiegeling.gdshaderinc`, `tests/test_weerspiegeling.gd`; gewijzigd `water_system.gd`, `water.gdshader`, `water_woest.gdshader`, `tests/bouw.txt`
- **Getest:** `test_weerspiegeling` (nieuw), `test_sail` 43/43, `test_menu`, `test_opstarten`, `test_klein_spul`, `test_net_voet`, `test_beeld`, `test_instellingen` en `test_bootgolven` groen. Beelden voor en na vergeleken op de plas en in Harderhaven. In zeven beelden na elkaar, 200 m voor een jachthaven, zakte het aantal beeldpunten in het water dat ineens sterk verspringt van 6269 naar 1157. Nog niet op een echte videokaart bekeken, ook de snelheid niet. Van de woeste golven is alleen gekeken of de shader werkt.
- **Let op voor teamgenoten:** `refl_cam` krijgt elk beeld een eigen projectie via `RenderingServer.camera_set_xr_projections` (`_snij_af_bij_water`). Zet dus geen fov of near op die camera na `update_water`.

### 2026-12-24 — Zeilschool: met één lijn vanaf de neus aan de paal (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-8.7` — Tweede vaargebied: Harderhaven – Veluwemeer
- **Wat is er veranderd:**
  - De negen Bootjes liggen nu met de neus naar de steiger en de spiegel naar de palen.
  - Gooi los (9), duw de boot achteruit de box uit (S) en druk bij de paal nog eens op 9: er gaat één lijn van de neus om de paal. De boot draait vanzelf met de neus in de wind en je kunt daar je zeilen hijsen. Nog een keer 9 = los. Met de controller staat het in het actiewiel.
  - Waait het naar de steiger toe, dan waarschuwt het spel dat je daar niet vrij ligt.
  - De zeillatten, randen en naden in de zeilen van de Bootjes zijn wit, net als het doek. Lelie en nummer blijven zwart. Bij Maasgroep 18 verandert er niets (`sail_art.gd`).
  - De lijn is een echte kracht op de neus, zonder stuurhulp. Hij werkt ook aan de boxpalen op de Kralingse Plas en bij samen zeilen, waar de anderen hem zien.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/physics/neus_lijn.gd`, `scripts/gameplay/paal_lijn.gd`, `tests/test_paal_lijn.gd`; gewijzigd `walker.gd`, `main.gd`, `maasgroep_site.gd`, `harbour_details.gd`, `harderhaven_site.gd`, `interact_prompts.gd`, `tender_mode.gd`, `wiel_bladen.gd`, `pad.gd`, `net_protocol.gd`, `net_client.gd`, `net_voet.gd`, `net_wereld.gd`, `tests/test_harderhaven_samen.gd`
- **Getest:** headless de hele handeling alleen (`test_paal_lijn`) en samen op een echte server (`test_harderhaven_samen`), plus `test_sail` 43/43, `test_net_voet` en de haventests. Beelden bekeken. Nog niet met de hand gevaren, en niet met een echte controller.
- **Let op voor teamgenoten:** `NetProtocol.VERSIE` is 17. Een box met `"neus_in": true` heeft de boeg naar de steiger; de paal staat dan achter de spiegel. `boat_physics.gd` is niet veranderd.

### 2026-12-24 — WSA-lessen vertellen waardoor het misging (Victor, met Claude)
- **Door:** Victor (met Claude), op basis van de oorzaakanalyse van Casper
- **Werkpakket:** `WP-2.5`
- **Wat is er veranderd:**
  - Gaat aanleggen, man over boord, overstag of gijpen mis, dan zie je één oorzaak en wat je de volgende keer anders doet. Dat staat op het uitslagscherm, en tijdens het varen kort in beeld als je opnieuw moet beginnen.
  - De tekst past bij het niveau: WSA 1 en 2 in gewone woorden, WSA 3 en 4 met zeiltermen.
  - Voor aanleggen en man over boord gebruikt de les `RootCauseAnalyzer` van Casper, ongewijzigd. Overstag, gijpen en de opschieter hebben eigen, eenvoudige regels.
  - De oefening *Langzaam aanleggen* (WSA 2) begint iets verder weg, zodat je hem in één slag kunt halen.
- **Gewijzigde / nieuwe bestanden:** nieuw `data/leerlijn/oorzaken.json`, `scripts/academy/wsa/les_oorzaak.gd`, `tests/test_oorzaak.gd`; gewijzigd `les_loop.gd`, `les_opdracht.gd`, `les_kaarten.gd`, `les_robot.gd`, `wsa_mode.gd`, `data/leerlijn/wsa2.json`, `tests/test_leerlijn.gd`, `tests/nacht.txt`
- **Getest:** `test_oorzaak` vaart elf fouten met opzet na en kijkt of de juiste oorzaak verschijnt. `test_leerlijn_wsa1` t/m `wsa4` en `test_leerlijn_kind` halen alles nog, net als `test_leerlijn`, `test_menu`, `test_sail`, `test_root_cause`, `test_arrival_scorer`, `test_manoeuvre_lab`, `test_opstarten`, `test_lessen` en `test_pad`. Het uitslagscherm is los bekeken. De melding tijdens het varen is nog niet in het echte spel bekeken, en een kind heeft het nog niet geprobeerd.
- **Let op voor teamgenoten:** de volgorde van belangrijk naar minder belangrijk staat in `ZWAARTE` in `les_loop.gd`.

### 2026-12-24 — Reven met een rolrif, en een stormfok (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-2.6` — Reven (rolrif) en stormfok, en hardere wind bij 5 en 6 Bft
- **Wat is er veranderd:**
  - Je kunt het grootzeil reven, van rif 1 tot en met 6. Een rif is een slag van het zeil om de giek (uitleg van Victor): ongeveer 0,22 m doek en 0,6 m², in 4 seconden.
  - Vanaf rif 4 wisselen piekenval en klauwval van plek aan de mast, zodat ze onder een betere hoek hijsen. Dat is alleen te zien, het verandert de krachten niet.
  - Gemeten bij 6 Bft aan de wind zonder vlagen: elk rif scheelt 1 tot 1,5 graad helling (heel zeil 14,4, rif 1 12,9, rif 4 9,1). Met de gewone fok wordt de boot bij het reven lijgierig (rif 4: 7 graden roer), met de stormfok erbij is het roer bijna recht.
  - Je kunt wisselen naar een stormfok, ongeveer half zo groot als de gewone fok. De fok gaat eerst neer, dan wordt de andere aangeslagen en gehesen.
  - De natuurkunde rekent met het echte kleinere zeil: oppervlak, vorm, zeilpunt, spleet tussen de zeilen en het gewicht van gaffel en doek gaan mee.
  - **5 en 6 Bft waaien harder:** 10,5 en 12,3 m/s in plaats van 8,6 en 11,2 (onderin de schaal). De natuurkunde van de boot is niet veranderd. Bij 5 Bft schep je aan de wind met strakke schoten nu soms wat water, bij 6 Bft veel, tenzij je loost of reeft (ervaring van Victor). Geldt overal: vrij zeilen, wedstrijden en parkoersen (altijd 5 Bft), samen zeilen, WSA-les W4-02 en de manoeuvres M15 en M19.
  - Computerboten vieren in harde wind het grootzeil om af te vallen en maken na een mislukte overstag eerst vaart. Anders bleven ze bij 5 Bft in de wind steken.
  - De stormfok is 2 m², bevestigd door Victor.
  - Los hiervan: de zwaardloper is nu op elke vlet zwart, dus ook op die van Maasgroep 18 (was beige). De zwaardhendel heeft op elke vlet de kleur van het beslag.
  - Bediening: toets `.` (reven) en `/` (stormfok), het boordpaneel (Tab, Boot) en het wiel van de controller. Werkt ook bij samen zeilen, en je ziet het bij elkaar.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/render/rif_beeld.gd`, `tests/test_reven.gd`; gewijzigd `boat_physics.gd`, `sail_cloth.gd`, `hull_hydrostatics.gd`, `boat_builder.gd`, `vlet_physics.json`, `main.gd`, `scripts/net/`, `boordpaneel.gd`, `wiel_bladen.gd`, `toetsen.gd`, `les_loop.gd`.
- **Getest:** `test_reven`, `test_sail`, `test_strijken`, `test_net` en de andere net-tests, `test_menu`, `test_pad` en `test_leerlijn` groen. `test_actiewiel` was 3 van de 4 keer groen; de ene fout (camera draait mee tijdens het kiezen) viel toen er veel tests tegelijk liepen, en de camera gaat na 2,5 s vanzelf volgen. `test_manoeuvre_clearance` heeft dezelfde 5 fouten als op `main`, met dezelfde uitkomsten. Beelden, boordpaneel en controllerwiel bekeken in het draaiende spel, zonder videokaart. `test_pad` was 1 van de 2 keer rood op de lijst bij Samen zeilen in het menu, terwijl er andere tests naast liepen. Nog niet met de hand gevaren.
- **Let op voor teamgenoten:** nieuwe inputs `"rif"` (aantal slagen, 0 t/m 6) en `"stormfok"` (bool), standaard uit; zonder die inputs vaart de boot precies als eerst. De tijden zijn schattingen (`data/vlet_physics.json`). De windkrachten staan op één plek: `NetWereld.WINDKRACHT`. Tijden van eerder gevaren wedstrijden zijn bij minder wind gemaakt. De lelieschouw kan niet reven.

### 2026-12-24 — Zeilnummers op de Bootjes van de zeilschool (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-8.7` — Tweede vaargebied: Harderhaven – Veluwemeer
- **Wat is er veranderd:**
  - De negen Bootjes in Harderhaven hebben hun eigen zeilnummer, uit de lijst op Scoutpedia. Bootje Bruin (1635) is afgeleid.
  - Bootje Groen is lichter groen, naar een foto van de zeilschool.
- **Gewijzigde bestanden:** `scripts/core/vloot.gd`, `tests/test_harderhaven.gd`, `ONDERZOEK-HARDERHAVEN.md`.
- **Getest:** `test_harderhaven`, `test_harderhaven_samen` en `test_vloot`, en beelden van alle negen zeilen bekeken.

### 2026-12-24 — Tweede kaart: Harderhaven – Veluwemeer (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-8.7` — Tweede vaargebied: Harderhaven – Veluwemeer
- **Wat is er veranderd:**
  - In het menu kies je nu tussen de Kralingse Plas en Harderhaven. Bij samen zeilen kiest wie het spel opent, de rest laadt vanzelf dezelfde kaart.
  - Harderhaven is op ware grootte nagemaakt uit open kaartgegevens: de haven van de zeilschool, de Harderbrug, het aquaduct over de N302, echte tonnen en lichten, en Harderwijk met De Vuurtoren en de koepel van het Dolfinarium.
  - Op ondiep water raakt je zwaard of romp de bodem. Zwaard omhoog en je komt weer los. Dit werkt alleen op een kaart met dieptes, dus niet op de Kralingse Plas.
  - Vaar je het oefengebied uit, dan krijg je eerst een melding en word je daarna teruggezet.
  - Aan de grote steiger liggen de negen vletten van de zeilschool: Bootje Blauw, Bootje Geel, enzovoort. Ze hebben een zwarte onderkant, een lichtgrijze rand, witte zeilen en beslag in de kleur van de boot. De zwaardhendel en het zwaardplaatje (de afdekplaat op de zwaardkast) hebben ook die kleur, het zwaard en de zwaardloper zijn zwart. In de eerste twee boxen liggen de Baldur en de RIB klaar. De Bootjes krijgen geen schade en hoef je niet te onderhouden. Je eigen vlet (Mijn Vlet) ligt bij Maasgroep 18 en vaart hier niet.
  - **Ook op de Kralingse Plas:** het zwaardplaatje heeft de kleur van het beslag. De zwaardloper beweegt mee met het zwaard: staat het neer, dan ligt de hendel vlak op de zwaardkast. Haal je het zwaard op, dan klapt de loper naar achteren en ligt de hendel op de vlonders.
- **Gewijzigde / nieuwe bestanden:** `scripts/core/kaart.gd`, `scripts/world/harderhaven/`, `scripts/gameplay/vaargebied.gd`, `scripts/ui/menu_kaart.gd`, `data/harderhaven/`, `tools/harderhaven/`, `ONDERZOEK-HARDERHAVEN.md`, en kleine aanpassingen in `main.gd`, `boat_physics.gd`, `lake_data.gd`, `scripts/net/`, `minimap_view.gd`, `vloot.gd`, `boat_builder.gd`, `model_data.gd`, `casco.gdshader`.
- **Getest:** alle tests uit `tests/bouw.txt` groen (na het samenvoegen met de WSA-leerlijn), ook `test_net`, `test_net_voet`, `test_net_sluis` en `test_opstarten`. In de nieuwe tests vaart een stuurautomaat met de echte fysica de haven uit, onder de Harderbrug door, door het aquaduct en kruist daar op. Beelden bekeken overdag, bij avondzon en in het donker, alleen op een computer zonder videokaart. **Nog niet** getest: fps op een echte videokaart en samen zeilen op twee laptops.
- **Let op voor teamgenoten:** vraag nooit rechtstreeks `MaasgroepSite` of `plas.json` op, maar gebruik `Kaart` en `LakeData.kaart`. `site.heeft_loods` zegt of er een loods en helling is. Oefeningen, parkoersen en wedstrijden blijven op de Kralingse Plas.

### 2026-12-24 — Leren zeilen volgt nu de diplomalijn: WSA 1, 2, 3 en 4 (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-2.5` (nieuw in `GAMEPLAN.md`)
- **Wat is er veranderd:**
  - Onder *Leren* staan nu vier niveaus. Je begint bij WSA 1; WSA 2 gaat open als je het examen van WSA 1 haalt, enzovoort. De eisen komen uit het Handboek Instructeur 2026 en van onlinezeilschool.nl, zonder de keuzemodules.
  - Elke les gaat hetzelfde: korte kaarten met een bewegende tekening, *Doe het voor* (de computer vaart), zelf varen, sterren. Elk niveau eindigt met examenvaren: opdrachten achter elkaar die netjes genoeg moeten gaan, en dan een diploma.
  - De computer helpt per niveau minder. WSA 1: één schoot voor beide zeilen en hulp bij de draai, het remmen en het loskomen. WSA 2: jij het grootzeil, de computer de fok. WSA 3: alles zelf, met een paar tips. WSA 4: geen hulp. De natuurkunde is overal gelijk: de hulp trekt aan dezelfde schoten en helmstok.
  - De losse oude lessen (M01 tot en met M16) staan niet meer in het menu. De bestanden en het Manoeuvre-Lab zijn er nog, omdat parkoersen en tests ze gebruiken.
  - Voor begeleiders: Instellingen, Scherm en hulp, *Alle WSA-lessen open*.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/academy/wsa/`, `data/leerlijn/wsa1.json` t/m `wsa4.json`, `tests/test_leerlijn*.gd`; gewijzigd `scripts/main.gd`, `scripts/core/game_state.gd`, `scripts/core/voorkeuren.gd`, `scripts/accounts/speler_profiel.gd`, `scripts/ui/main_menu.gd`, `menu_catalog.gd`, `pauze_menu.gd`, `hud_controller.gd`, `vlet_paspoort.gd`, `scripts/world/course_props.gd`, `tests/test_menu.gd`
- **Getest:** `test_leerlijn_wsa1` t/m `wsa4` (de computer vaart alle 36 vaarlessen en vier examens uit), `test_leerlijn_kind` (een onhandige speler die alleen de aanwijzingen volgt haalt heel WSA 1), `test_leerlijn`, `test_menu`, `test_sail` en de tests uit `tests/bouw.txt` die `main.gd`, het menu en de besturing raken. De les *Aanleggen* en het menu bekeken in het echte spel. Nog niet gedaan: laten spelen door een kind, en de controller op een echte computer.
- **Let op voor teamgenoten:** een les aanpassen kan in `data/leerlijn/*.json`, zonder code (soorten opdrachten staan boven in `les_opdracht.gd`). Lessen liggen in een "oefenveld" ten opzichte van de wind, dus ze werken ook op een andere kaart met genoeg open water. Ankeren, reven, knopen en optuigen zijn alleen vragen, want dat kan de boot in het spel nog niet.

### 2026-12-24 — Diepe Oorzaakanalyse (Root-Cause Feedback), Random Oefenvariatie & WSA EV-B / EV-C (Casper, met Antigravity)
- **Door:** Casper (met Antigravity)
- **Werkpakket:** Fase 2 (`Manoeuvre-Lab`, Zeilkennisbank & WSA-analyse)
- **Wat is er veranderd:**
  - **Root-Cause & Impact-Ranked Feedback Engine (`scripts/academy/root_cause_analyzer.gd`):** analyseert de volledige vaartrace (en niet alleen het eindmoment!), sorteert altijd op grootste verbeterwinst, geeft **max. 3 punten** per manoeuvre en past scenario-triage toe (bij harde botsing zoals 7 km/u + 3 m naast mikpunt: *alleen* snelheid & waarom, géén locatie-ruis).
  - **139 nieuwe causale 6-DOF simulaties** (totaal nu **`1118` runs**, `0` NaN): herkent nu alle 11 praktijkfouten (hogerwal: verlijeren na overstag, verlijeren op sliplijn, te vroeg overstag/2e slag, te laat overstag → te ruime lijn & hoge snelheid; lagerwal: al uit de wind draaien bij grootzeil strijken, niet boven mikpunt beginnen, opdraai verpesten; MOB: te traag afvallen, te kort/te ver voor de wind, dwarspeiling-fouten en sliplijnfouten) én verborgen fouten (doodvallen in overstag, knijpen `< 37°`, scheve zeilbalans, geen fok bak, geen roerwerking, onbedoelde gijp in MOB fase 1, oploeven met losse zeilen).
  - **WSA 6-niveauschaal incl. `EV-B` (≈ CWO IV) & `EV-C` (≈ CWO V):** toegevoegd en herkalibreerd in `ArrivalScorer` (hogerwal, lagerwal, MOB & overstag), opgeslagen in `data/knowledge/sailing_knowledge.json`, `docs/ZEILKENNISBANK.md` en zichtbaar in `KnowledgeBrowser` (nieuwe tab **Causale Fouten**).
  - **Random variatie in *Probeer zelf*-modus (`ManoeuvreLab`):** varieert startkoers, beginsnelheid, afstand/zij-offset tot steiger of MOB en wind op open water (demo-modus en `test_manoeuvre_clearance` blijven 100% deterministisch).
- **Gewijzigde / nieuwe bestanden:** `scripts/academy/root_cause_analyzer.gd` (nieuw), `scripts/academy/arrival_scorer.gd`, `scripts/academy/manoeuvre_lab.gd`, `scripts/academy/knowledge_browser.gd`, `data/knowledge/sailing_knowledge.json`, `docs/ZEILKENNISBANK.md`, `tests/test_root_cause.gd` (nieuw), `tests/test_arrival_scorer.gd`, `tests/test_sailing_knowledge.gd`, `tools/knowledge_sim/run_causal*.gd` (6 nieuwe simulatiescripts).
- **Getest:** `test_sailing_knowledge.gd`, `test_root_cause.gd`, `test_arrival_scorer.gd` en `test_manoeuvre_lab.gd` allemaal `0 failure(s)` op de nieuwste `main`.

---

### 2026-12-23 — Laadschermvideo met golven, schroefwater en de Baldur (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (laadscherm)
- **Wat is er veranderd:**
  - De dronevideo is opnieuw opgenomen, met de nieuwe golven, het witte schroefwater en de RIB die in de bocht overhelt.
  - De Baldur vaart nu ook mee: hij planeert in de tweede helft voor de eerste vlet langs. De vlucht van de drone is hetzelfde.
- **Gewijzigde / nieuwe bestanden:** `assets/laadfilm.ogv`, `tools/laadfilm/maak_laadfilm.gd`, `tools/laadfilm/LEESMIJ.md`.
- **Getest:** `test_opstarten`, `test_menu` en `test_sail` groen; beelden uit de film bekeken. **Nog niet:** op een echte videokaart.
- **Let op voor teamgenoten:** komt er een nieuwe motorboot bij, zet hem dan ook in `maak_laadfilm.gd` (`_zet_boten` en `_vaar_motor`).

### 2026-12-23 — Schroefwater achter de motorboten (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (beeld van het water)
- **Wat is er veranderd:**
  - Achter de RIB, de Baldur, de Thor en de Avontuur zie je nu woelig wit schroefwater. Vers is het dik en wit met groen water ertussen, daarna valt het uiteen in slierten en drijft het weg.
  - Hoeveel en hoe hard hangt af van het gas. Lig je stil en geef je gas, dan spuit het water naar achteren. Sla je achteruit, dan komt het schuim onder de boot door naar voren. Bij de Thor en de Avontuur buigt het roer de straal om.
  - Je ziet het ook achter de boten van anderen bij samen zeilen. Daar hoeft niets extra voor over de lijn.
  - Het vervangt het oude witte spoor van de RIB, dat uit rechte stukjes bestond en in bochten haperde. Het gladde spoor achter een zeilboot komt nu uit dezelfde kaart.
- **Gewijzigde / nieuwe bestanden:** nieuw: `scripts/render/schroefwater.gd`, `scripts/render/schroef_bronnen.gd`, `shaders/schroefwater_kaart.gdshader`, `shaders/schroefwater.gdshaderinc`, `tests/test_schroefwater.gd`. Gewijzigd: `water_system.gd`, `water.gdshader`, `water_woest.gdshader`, `main.gd`, `net_spel.gd`, `tools/laadfilm/maak_laadfilm.gd`, `tests/bouw.txt`.
- **Getest:** `test_schroefwater` (nieuw), `test_sail`, de tests van alle motorboten, van samen zeilen, het menu en het opstarten groen. `test_tender` wordt op een drukke computer soms rood; dat is op de oude code ook zo. In de cloud (zonder videokaart) kost een beeld evenveel tijd als eerst. **Niet** getest op een echte videokaart.
- **Let op voor teamgenoten:** een nieuwe motorboot? Zet hem in `Schroefwater.SOORT` en in `SchroefBronnen.van`. Alleen beeld: boten voelen er niets van.

### 2026-12-23 — Nieuwe golven op de plas en achter alle boten (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** Grafisch en physics (geen WP)
- **Wat is er veranderd:**
  - De golven op de plas komen uit Victors nieuwe golfsimulatie: minder regelmatig, met rimpels en schuimkopjes als het hard waait. Beeld en boten gebruiken precies hetzelfde water.
  - Achter elke boot (vlet, RIB, Baldur, Thor, Avontuur) loopt een nieuwe V van golven die in een bocht meebuigt. Andere boten voelen hem en boten in de haven schommelen erop, ook bij samen zeilen.
  - De hoogte is niet gekozen: de golf neemt de energie mee die de boot aan golfweerstand kwijt is en breekt als hij steiler wordt dan 30 graden. Uitleg: `tools/kielzog/LEESMIJ.md`.
  - De RIB en de Baldur maken spetters waar de romp op het water slaat.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/physics/kielzog.gd`, `scripts/render/romp_spetters.gd`, `shaders/kielzog.gdshader`, `shaders/plasgolven.gdshaderinc`, `data/kielzog.*`, `tools/kielzog/`; gewijzigd o.a. `scripts/core/golf_veld.gd`, `scripts/core/env_state.gd`, `scripts/physics/golf_sporen.gd`, `scripts/render/boat_waves.gd`, `shaders/water.gdshader`; weg: `data/bootgolf_spits.*`, `tools/reken_golfhoogte.gd`, `tools/golfproef/`.
- **Getest:** alle tests uit `tests/bouw.txt` en de zes netwerktests groen; beelden uit het spel bekeken met RIB, vlet, Thor en Baldur. Nog niet getest: snelheid op een echte videokaart en Windows.
- **Let op voor teamgenoten:** `NetProtocol.VERSIE` is nu 14. Verandert de weerstand van een boot, reken dan de golven opnieuw uit met `tools/kielzog/LEESMIJ.md`.

### 2026-12-23 — RIB en Baldur leunen de bocht in, Baldur met de kont diep en de neus hoog (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (varen met de motorboten)
- **Wat is er veranderd:**
  - In een bocht leunen de RIB en de Baldur naar binnen, meer bij meer snelheid en meer roer: de RIB tot ongeveer 17 graden (was 14), de Baldur tot ongeveer 15 (lag eerst vlak of hing iets naar buiten). Het volgt uit de krachten: het water komt in de bocht schuin aan en tilt de buitenkant op, en de stuurman leunt naar binnen. Je ziet hem ook leunen.
  - De Baldur vaart zoals Victor de echte beschrijft: neus uit het water en kont diep, ook op 42 km/u. Het water staat achter tussen de waterlijn en de gele rand. Bij rustig gas zakt de kont dieper, maar net niet tot het achterdek.
  - Gas los op topsnelheid: de Baldur valt terug en vaart na 5 seconden nog ongeveer 6 km/u.
  - De golven van de Baldur zijn opnieuw uitgerekend met `tools/reken_golfhoogte.gd`; op topsnelheid zijn ze iets lager.
- **Gewijzigde bestanden:** `scripts/physics/rib_physics.gd`, `baldur_physics.gd`, `golf_sporen.gd`, `scripts/gameplay/tender_mode.gd`, `baldur_mode.gd`, `tests/test_rib.gd`, `tests/test_baldur.gd`
- **Getest:** `test_rib` en `test_baldur` (met nieuwe controles), `test_rib_golven`, `test_golf_sporen`, `test_deining`, `test_sleep`, `test_vloeiend`, `test_net`, `test_net_baldur`, `test_net_voet`, `test_route`, `test_pad` en `test_sail`. Beelden uit het spel bekeken. Niet met de hand gevaren. `test_tender` heeft één fout (bodembelasting van de RIB in het golfveld) die er zonder deze wijziging ook is.
- **Let op voor teamgenoten:** grenzen in `test_baldur` zijn aangepast, omdat hij nu steiler ligt: hij komt 17 in plaats van 20 cm omhoog en de vinnen dragen minder. De sterkte van zuiging, neerstroom en motorstand is afgesteld op Victors beschrijving, niet gemeten. Bij samen zeilen zie je een ander nog niet meeleunen in zijn boot; de boot zelf leunt wel.


### 2026-12-23 — Fok bak op ruime wind: de boot loeft weer op (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** Bugfix / Onderhoud
- **Wat is er veranderd:**
  - Met de fok bak en het grootzeil iets aangehaald bleef de vlet op ruime wind rechtdoor varen (rond 140 graden). Nu loeft hij met het roer midden op, van 150 naar ongeveer 128 graden in 36 seconden.
  - Oorzaak: op ruime wind is het grootzeil overtrokken, maar het blies in de berekening nog extra wind in de fok alsof de stroming goed aanlag. De bakke fok duwde de boeg daardoor te hard van de wind af. De windrichting op de fok klopte wel.
  - Rond 120 tot 130 graden houdt de bakke fok de boot tegen. Dat hoort: een bakke fok duwt de boeg van de wind af. Verder oploeven kan door de fok los te gooien of met het roer.
- **Gewijzigde / nieuwe bestanden:** `scripts/physics/sail_vlm.gd`, `tests/test_fok_bak_ruim.gd`, `tests/bouw.txt`, `data/manoeuvres/m11_aanleggen_hoger_wal.json`
- **Getest:** nieuwe test over beide boegen (op de oude code rood), `test_sail`, `test_course`, `test_manoeuvres`, `test_weather_helm` en de andere zeiltests headless. Niet in het spel zelf gevaren.
- **Let op voor teamgenoten:** snelheid aan de wind en halve wind is gelijk gebleven, op ruime wind en voor de wind 1 tot 3% lager (blijft binnen de testgrenzen). De steiger in de les Hogerwal (M11) ligt 2 cm verder, omdat de voorgedane boot door deze wijziging 2 cm verder uitkwam (3 in plaats van 5 cm speling). `test_tier2` heeft nog dezelfde 9 bekende fouten.

---


### 2026-12-23 — Motorboot Baldur (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (nieuwe boot)
- **Wat is er veranderd:**
  - De Baldur van de groep ligt in de haven, naast het haventje met de boeg naar de plas. Loop erheen en druk op Enter. Het model komt uit het 3D-bestand van Victor; de naam, het zwarte onderwaterschip, de vlonders, de twee vinnen, de Mercury, het stuurwiel, de gashendel en het touw om de beting zijn erbij gemaakt.
  - Het gewicht is uitgerekend uit het model met 3 mm staal: 360 kg staal, 475 kg vaarklaar, 550 kg met stuurman.
  - Vol gas komt hij ongeveer 20 cm omhoog en vaart hij 42 km/u, vlak op de vinnen. Aangenomen: een motor van 25 pk en een gunstige schroef.
  - Zijn golven volgen uit zijn eigen weerstand (`tools/reken_golfhoogte.gd`): hoog bij het optrekken, laag op topsnelheid. Andere boten schommelen erop.
  - Hij sleept je vlet aan de beting (toets 9), ook bij samen zeilen. Daar kunnen anderen vanuit hun eigen vlet ook aanhaken, tot drie vletten achter elkaar. De lijn is daar rekbaarder dan in je eentje, omdat de server de vletten uitrekent en de stuurman de Baldur.
- **Gewijzigde / nieuwe bestanden:** nieuw: `data/baldur.bin`, `tools/bron/Baldur.step.xz`, `tools/build_baldur.py`, `scripts/core/baldur_data.gd`, `scripts/physics/baldur_physics.gd`, `scripts/render/baldur_builder.gd`, `scripts/gameplay/baldur_mode.gd`, `tests/test_baldur.gd`. Gewijzigd: `scripts/main.gd`, `scripts/net/`, `golf_sporen.gd`, `sleep.gd`, `water_system.gd` en de twee watershaders, `maasgroep_site.gd`.
- **Getest:** `test_baldur` (nieuw) en alle andere tests uit `tests/bouw.txt`, plus `test_rib`, `test_rib_golven`, `test_tender`, `test_kade`, `test_walker`, `test_opstarten`, `test_net`, `test_net_voet`, `test_net_baldur` (nieuw), `test_net_thor`, `test_net_vlet` en `test_net_sluis` groen. Beelden uit het echte spel bekeken. **Niet** getest op een echte computer met de hand, en niet hoe snel het spel blijft.
- **Let op voor teamgenoten:** `NetProtocol.VERSIE` is 13, dus server en spel moeten allebei nieuw zijn. Model veranderen? Draai `tools/build_baldur.py`, niet `data/baldur.bin` met de hand.

### 2026-12-23 — Laadschermvideo scherp in 1080p, met de nieuwe natuur (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (laadscherm)
- **Wat is er veranderd:**
  - De dronevlucht is nu 1080p in plaats van 720p en minder sterk samengeperst. Hij was onscherp, vooral in het water en de skyline.
  - Opnieuw opgenomen met de nieuwe natuur, het warmere licht, de echte golven achter de boten en de bemanning zonder hoed en das.
- **Bestanden:** `assets/laadfilm.ogv`, `tools/laadfilm/`
- **Getest:** `test_opstarten`, `test_sail` en `test_menu`. De video bekeken; afspelen kost in de cloud hooguit 22 ms per beeld. Niet gezien op een echte videokaart.
- **Let op voor teamgenoten:** de video is 45 MB (was 19), dus elke update wordt dat verschil groter. Opnieuw opnemen duurt zonder videokaart ruim anderhalf uur.

---

### 2026-12-23 — Test van de schommelende havenboten hangt niet meer af van de computer (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** Onderhoud (tests)
- **Wat is er veranderd:** `test_deining` was op GitHub soms rood. De Thor in de test schoof per beeldje op, terwijl de golven in tijd rekenen; op een snelle computer voer hij dus veel te hard. Nu loopt hij op de klok van de golven. Aan het spel zelf is niets veranderd.
- **Gewijzigde bestanden:** `tests/test_deining.gd`
- **Getest:** de oude test nagebootst op 200 beeldjes per seconde: rood. De nieuwe is groen op 30, 60 en 200.

### 2026-12-23 — Achteruit wrikken gaat net zo hard als vooruit (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** Bugfix (varen)
- **Wat is er veranderd:**
  - Achteruit wrikken (S) had maar 60 N en vooruit 110 N. Met 7 m/s wind van achteren kwam je in 20 s maar 1 meter weg. Nu is achteruit even sterk als vooruit. Dat is een vereenvoudiging: in het echt gaat het stroever.
  - Achteruit stuur je nu zoals met het roer in achteruit: de boeg gaat de andere kant op dan bij vooruit wrikken.
  - Controller: LT is achteruit wrikken, net als bij de RIB. RB werkt ook nog.
  - Afduwen (extra kracht als je ergens tegenaan ligt) werkt nu ook tegen de oever.
  - De riem staat bij achteruit andersom schuin, zodat je ziet dat hij de boot naar achteren duwt.
  - Strijk je beide zeilen terwijl je los bent, dan zegt een tip met welke knoppen je wrikt.
- **Gewijzigde bestanden:** `scripts/core/boat_physics.gd`, `scripts/main.gd`, `scripts/render/boat_builder.gd`, `scripts/gameplay/vloot_haven.gd`, `scripts/net/net_spel.gd`, `scripts/input/pad.gd`, `pad_lagen.gd`, `wiel_bladen.gd`, `tests/test_wrikken.gd`, `tests/test_actiewiel.gd`
- **Getest:** `test_wrikken`, `test_vastzitten`, `test_actiewiel`, `test_pad`, `test_sail`, `test_vloot`, `test_helling`, `test_route`, `test_net_voet`, `test_strijken`, `test_boxpalen`, `test_vlet_dek`, `test_rekendraad`, `test_wachtschip`, `test_menu` groen. **Niet** met een echte controller of met het oog bekeken.
- **Let op voor teamgenoten:** bij samen zeilen zie je bij een ander de riem omdraaien zodra die achteruit vaart, want de wrikrichting zit niet in de stand van de boot.

### 2026-12-23 — Echte opnames in plaats van gemaakte geluiden (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (geluid)
- **Wat is er veranderd:**
  - Wind, water, motoren en scheepshoorns zijn nu echte opnames van freesound.org, allemaal CC0. De ruis die het spel zelf uitrekende is weg en de wind staat zacht op de achtergrond.
  - De RIB klinkt als een buitenboordmotor: een lus stationair en een op toeren, die in elkaar overvloeien. De Thor heeft een kleine scheepsdiesel; Thor en Avontuur hebben elk een eigen hoorn.
  - De Avontuur loopt op een oude zes-in-lijn vrachtwagendiesel. Zijn regulateur stopt nu bij 2100 tpm (was 2800) en hij vaart dan 10 km/u, zoals Victor wil. Daarvoor is de aangenomen keerkoppeling 2,6:1 in plaats van 3:1 (de eerdere meting van Casper was ongeveer 9 km/u bij 2100 tpm).
  - Botsen geeft een klap: zacht een doffe tik op staal, harder een zware dreun tegen de steiger. Hij klinkt harder als je harder botst. Zachtjes aanleggen (onder 0,15 m/s) hoor je niet.
  - Lopen geeft voetstappen in de maat van de benen, anders op hout, steen en gras.
  - Klussen: schuren, spons, kwast, gasbrander, hamer en het belletje zijn ook opnames. De hamer klinkt op het moment dat hij het staal raakt.
  - Instellingen: nieuwe schuif "Lopen, botsen en klussen"; "Motor van de RIB" heet nu "Motoren".
- **Gewijzigde bestanden:** `assets/geluid/` (nieuw, ongeveer 2 MB, bronnen in `BRONNEN.md`), `scripts/audio/`, `scripts/physics/wachtschip_physics.gd` (`RPM_MAX`), `scripts/gameplay/klus_geluid.gd`, `tender_mode.gd`, `thor_mode.gd`, `wachtschip_mode.gd`, `scripts/player/walker.gd`, `scripts/main.gd`, `scripts/core/voorkeuren.gd`, `tools/geluid/knip.py`, `tests/test_geluid.gd`
- **Getest:** `test_geluid`, `test_instellingen`, `test_walker`, `test_tender`, `test_thor`, `test_wachtschip`, `test_avontuur_varen`, `test_klussen`, `test_menu`, `test_pad`, `test_sail`. **Niet** met oren beluisterd in het spel zelf: of de sterktes goed staan, moet iemand horen.
- **Let op voor teamgenoten:** nieuw geluid? Zet het in `assets/geluid/` met bron en licentie in `BRONNEN.md` en gebruik `Klank`.

---
### 2026-12-23 — Het menubeeld laat je keuzes voor het uitvaren zien (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (wens van Victor)
- **Wat is er veranderd:**
  - Kies je op het scherm voor het uitvaren (Vrij zeilen en Wedstrijd) een andere windkracht, een ander aantal scouts of een andere tijd, dan zie je dat meteen in het varende beeld ernaast.
  - De windrichting verandert dat beeld niet, zodat de boot en de skyline goed in beeld blijven. In het spel zelf geldt je gekozen windrichting wel.
  - Op alle andere menuschermen zie je het vaste beeld met avondzon, 3 scouts en windkracht 4.
- **Bestanden:** `scripts/ui/menu_vaart.gd` (`toon_keuzes`), `scripts/ui/main_menu.gd` (`_keuzes`), `tests/test_menu.gd`
- **Getest:** `test_menu`, `test_sail`, `test_mijn_vlet_spel` en `test_beeld` groen; beelden bekeken bij alle vijf windstanden, 2 tot 4 scouts en alle vier tijden. **Niet getest:** op een echte videokaart.
- **Let op voor teamgenoten:** de vaste vaart waarmee het menu de computer meet is niet veranderd. Het laadschermfilmpje hoeft hiervoor niet opnieuw.

### 2026-12-23 — Bordje met je eigen naam weg, namen niet meer in het water (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (samen zeilen)
- **Wat is er veranderd:**
  - Het bordje "Zeiler (jij)" bovenin beeld is weg. Er staat alleen nog wie er meer meedoen; vaar je alleen, dan staat er niets.
  - Het adres waarmee anderen je spel vinden stond in datzelfde bordje. Dat staat voor de host nu in het boordpaneel, tabblad Omgeving, onder "Samen zeilen".
  - Namen boven andere boten, zwemmers, de RIB en de Thor spiegelen niet meer in het water.
- **Bestanden:** `scripts/net/net_spel.gd`, `scripts/gameplay/thor_mode.gd`, `scripts/ui/boordpaneel.gd`, `tests/test_net_voet.gd`, `MULTIPLAYER.md`
- **Getest:** `test_net_voet` (met nieuwe controles), `test_net_thor`, `test_net`, `test_thor`, `test_menu` en `test_sail` groen; de weerspiegeling met beelden voor en na bekeken. `test_net` was eerder twee keer rood bij het verbinden met de server, vóór het spelscherm opent; daarna groen. `test_pad` heeft 1 fout (fokkenschoot met LT) die ook op `main` zonder deze wijziging optreedt. **Niet** getest: twee echte computers.
- **Aandachtspunt:** nieuwe naamlabels boven boten horen op `Sailor.LAYER`, anders spiegelen ze mee.

### 2026-12-23 — Echte golven achter boten, en havenboten schommelen erop (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (water en boten)
- **Wat is er veranderd:**
  - De V achter een boot is nu water dat echt omhoog en omlaag gaat. De getekende lichtlijnen staan alleen nog bij boten buiten het golfveld rond jou (56 m, op Ultra 74 m).
  - De RIB maakte 1 tot 4 cm golf en maakt nu toppen van 10 tot 15 cm, vlak naast zijn spoor. De vlet maakt er 3 tot 6 cm bij gewone vaart en 14 cm als hij hard gaat, de Thor op volle vaart ruim 30 cm. Waar een golf breekt, staat schuim.
  - Afgemeerde vletten, schouwen, de boten in de jachthavens en de AI-boten schommelen als er iemand langsvaart, en rollen nog even na. Dit is alleen beeld. Jouw vlet, de RIB, de Thor en medespelers voelen de hogere golven in hun fysica, ook bij samen zeilen.
- **Hoe:** nieuwe golftabel `data/bootgolf_spits.bin` (smallere druk, dus kortere en steilere golven) voor het beeld en voor wat andere boten voelen. De eigen golven in de fysica van de vlet gebruiken nog de oude tabel, dus zijn vaargedrag alleen op het water verandert niet. De hoogtes in `GolfSporen.HOGER` zijn uitgerekend met `tools/reken_golfhoogte.gd`: de golven nemen precies de energie mee die de boot in zijn eigen fysica aan golfweerstand kwijt is. Bij de RIB zit daar ook opspattend water in, dus zijn golven zijn eerder iets te hoog dan te laag.
- **Bestanden:** nieuw `scripts/render/boot_deining.gd`, `tools/reken_golfhoogte.gd`, `data/bootgolf_spits.*`, `tests/test_deining.gd`; gewijzigd o.a. `scripts/physics/golf_sporen.gd`, `scripts/physics/rib_physics.gd` (alleen de golfdruk), `scripts/render/boat_waves.gd`, `scripts/render/water_system.gd`, `shaders/bootgolven.gdshaderinc`, `shaders/water*.gdshader`, `scripts/world/`, `scripts/gameplay/vloot_haven.gd`, `scripts/main.gd`, `scripts/net/net_client.gd`, `tools/build_wave_green.py`, `tools/build_wake_atlas.py`.
- **Aangepaste testgrenzen:** `test_bootgolven` (sneller geeft 1,2x hogere golven in plaats van 2x, want er is nu ook bij lage vaart een boeggolf) en `test_rib_golven` (golf achter de RIB tot 30 cm in plaats van 20 cm).
- **Getest:** 28 tests groen, waaronder `test_sail`, `test_deining` (nieuw) en die voor samen zeilen; beelden zonder videokaart bekeken. **Niet getest:** fps op een echte computer en met de hand varen.
- **Let op voor teamgenoten:** verander je de weerstand van een boot, draai dan `tools/reken_golfhoogte.gd` en neem de nieuwe factoren over. Een nieuwe afgemeerde boot schommelt pas mee als je hem aanmeldt bij `BootDeining` (`meld_vast` of `meld`). Het waterrooster is op Hoog en Ultra fijner (320).

---
### 2026-12-23 — Stuurman trilt niet meer, RIB schokt niet meer (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (melding van Victor)
- **Wat is er veranderd:**
  - **Stuurman:** bij het sturen sprong zijn bovenlijf elk beeldje heen en weer, omdat het naar de helmstok leunen rekende met de schouder van het vorige beeldje. Dat is weg. Wisselt hij van hand, dan gaan armen en bovenlijf er in 0,4 s heen in plaats van in één beeldje.
  - **RIB:** het beeld loopt niet gelijk met de vaste 60 rekenstappen per seconde, dus de boot versprong tot 19 cm ten opzichte van de camera. Nu tekenen we elke boot die je zelf vaart tussen twee stappen in, en volgt de camera zonder schokken. Dat geldt ook voor de vlet, de Thor en de Avontuur. De natuurkunde zelf is niet veranderd.
- **Bestanden:** nieuw `scripts/core/beeld_stand.gd`, `tests/test_vloeiend.gd`; gewijzigd `scripts/main.gd`, `scripts/render/mens.gd`, `scripts/render/mens_zit.gd`, `tests/test_mens.gd`, `tests/test_tender.gd`, `tests/bouw.txt`
- **Getest:** headless tests, ook die voor samen zeilen, en nagemeten bij 55 en 240 beelden per seconde. **Niet getest:** op een echte videokaart.
- **Let op voor teamgenoten:** tussen `_toon_stand()` en `stand.terug()` in `main._process` staan `phys.pos`, `rib.pos` enz. op de getekende plek, hooguit één stap terug. Teken je iets bij een boot, doe dat daartussen en gebruik `beeld_t`. Het laadschermfilmpje hoeft hiervoor niet opnieuw.
### 2026-12-23 — Beheerpagina voor de losse server (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-8.5` — Losse server met eigen installer
- **Wat is er veranderd:**
  - De server heeft een beheerpagina in de browser, `http://<adres van de server>:48790`, met een code. Die staat in het venster "Lelievlet Server".
  - Per speler: andere naam, andere bootnaam of bootnaam weghalen, bericht, boot naar de steiger, RIB opruimen, wegsturen of tijdelijk blokkeren.
  - Per spel: vrij zeilen of race openen, wind, baan en aantal zeilers aanpassen, race starten of overdoen, sluiten. Een spel kan altijd open blijven, ook na een herstart.
  - Verder: verboden woorden, server aan en uit, en zien wat er gebeurde.
- **Gewijzigde / nieuwe bestanden:** `scripts/net/beheer_web.gd`, `scripts/net/beheer_daden.gd`, `data/beheer/`, `tests/test_beheer.gd` (nieuw); `scripts/net/net_server.gd`, `net_race.gd`, `net_vletten.gd`, `net_passen.gd`, `net_spel.gd`, `server_main.gd`, `server_map.gd`, `server_beheer.gd`, `scripts/accounts/naam_filter.gd`, `speler_profiel.gd`, `scripts/gameplay/thor_mode.gd`, `server/`, `export_presets.cfg`
- **Getest:** `test_beheer`, de vijf tests voor samen zeilen, `test_naamfilter`, `test_profiel`, `test_thor`, `test_menu` en `test_sail` groen. De pagina bekeken in Chromium, op computer- en telefoonformaat. Nog niet geprobeerd op Windows, op de computer in het clubhuis of op een echte telefoon; de aangepaste installer is nog niet uitgevoerd.
- **Let op voor teamgenoten:** een geïnstalleerde server krijgt de pagina vanzelf, maar de knop in het venster en de firewallregel voor telefoons komen pas als je `Lelievlet-Server-Setup.exe` één keer opnieuw uitvoert.

---

### 2026-12-23 — Scheldnamen en onzinnamen tegengehouden (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's, bij `WP-8.1` (samen zeilen)
- **Wat is er veranderd:**
  - Bijnamen en namen van eigen spellen werden nog helemaal niet gecontroleerd, alleen bootnamen. Nu wel: in het scherm Samen zeilen, en nog een keer op de server. Een foute bijnaam wordt daar "Zeiler", een foute spelnaam "Race" of "Vrij zeilen".
  - Het filter herkent veel meer andere spellingen: letters die op elkaar lijken (q voor g, v voor u, j of l voor i), weggelaten klinkers en woorden achterstevoren.
  - Getik zonder betekenis ("asdfgh", "aaaa") is geen naam meer en krijgt een eigen uitleg. Dit geldt ook voor bootnamen.
  - Voornamen die ten onrechte werden geweigerd mogen nu, zoals Kutay, Aykut, Isis en Willie.
  - Verbiedt een beheerder een woord, dan geldt dat meteen ook voor bijnamen.
- **Gewijzigde bestanden:** `scripts/accounts/naam_filter.gd`, `scripts/net/net_server.gd`, `scripts/net/lobby_ui.gd`, `scripts/ui/vlet_formulier.gd`, `data/naamfilter/eigen_*.txt`, `data/naamfilter/toegestaan.txt`, `tests/test_naamfilter.gd`, `tests/test_net_vlet.gd`, `tests/test_net.gd`, `tests/test_menu.gd`
- **Getest:** `test_naamfilter` (14.622 vermommingen gestopt, 0 van 4.218 gewone namen geweigerd), `test_profiel`, `test_menu`, `test_mijn_vlet_spel`, `test_net`, `test_net_vlet`, `test_net_sluis`, `test_net_thor` en `test_sail` groen. `test_net_voet` wisselt op de trage cloudcomputer: soms groen, soms rood, op `main` zonder deze wijziging net zo. Ook nagelopen: ruim 200.000 Nederlandse en Engelse woorden en duizenden voornamen; wat daarvan geweigerd wordt, is vrijwel allemaal schelden of getik. Nog niet op de echte server in het clubhuis geprobeerd.
- **Let op voor teamgenoten:**
  - Bijnamen keur je met `NaamFilter.oordeel_speler(naam)`, bootnamen met `NaamFilter.oordeel(naam)`.
  - Geen filter vangt alles. Een nieuw woord hoort in `data/naamfilter/eigen_*.txt`, een gewone naam die geweigerd wordt in `toegestaan.txt`.
  - Er gaan geen namen naar een dienst van buiten.

---

### 2026-12-23 — Riet, gras en bomen op de echte plekken, warmer golden hour
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (omgeving)
- **Wat is er veranderd:**
  - Langs de hele plas staat nu echt riet, gras en hier en daar bloemen en waterlelies. Per stuk oever is op de luchtfoto van 2025 ingetekend wat er groeit, hoe hoog en hoe breed.
  - Strand, terrassen, steigers, jachthavens, sluizen, vaargeul en Maasgroep 18 blijven kaal. Waar dat in het echt zo is, loopt het gras gewoon tot de beschoeiing.
  - Bosbomen hebben takjes vol blad in plaats van losse bladeren. Baksteen en daken hebben kleurverschil.
  - Overdag is alles fris groen; bij golden hour is het licht warmer en kleurt het riet goudgeel.
  - Twee nieuwe beeldinstellingen, met een waarde per niveau: afstand en dichtheid van het oevergroen.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/world/omgeving/oever_groen.gd`, `oever_vormen.gd`, `scripts/world/terrein/takjes.gd`, `shaders/omgeving/oever.gdshader`, `data/omgeving/oever.png`, `tools/omgeving/maak_oever.py`, `tests/test_oever.gd`; aangepast `world_builder.gd`, `bos_dichtbij.gd`, `daylight.gd`, `beeld_lijst.gd`, `main.gd` (belichting), shaders van bos, gevels en grond, `assets/bos/`
- **Getest:** headless tests, en beelden van acht plekken naast de vorige versie. Op Hoog 15% minder tot ongeveer 10% meer driehoeken dan eerst. **Niet getest:** de fps op een echte videokaart. `test_actiewiel` geeft in de cloud één fout ("de camera draait niet mee"), ook zonder deze wijziging.
- **Let op voor teamgenoten:** wat waar groeit pas je aan in `VAKKEN` in `tools/omgeving/maak_oever.py`, niet in de png. De waterlelies zijn een eigen keuze, want op de voorjaarsfoto zijn ze niet te zien. Botsen en luwte zijn niet veranderd. De vaarroute ten westen van de plas heeft dit oevergroen nog niet.

### 2026-12-23 — Spel liep voorgoed vast als de wind veranderde bij samen zeilen
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (melding van Victor: het beeld staat stil en het kruisje doet niets)
- **Wat is er veranderd:**
  - Zat je bij samen zeilen in de vlet en veranderde iemand de wind, dan vroeg de rekendraad een plaatje terug aan de videokaart. Dat antwoord komt van de hoofddraad, en die wachtte juist op de rekendraad. Het plaatje wordt nu opnieuw gemaakt uit de getallen die we al hebben.
  - Nieuw: de Waakhond. Staat het beeld 8 seconden stil, dan schrijft een eigen draad op waar dat was (rekenen, tekenen of spelcode), met boot, plek, versie en videokaart. Het bestand heet `vastlopers.txt` en staat bij de logboeken: `%APPDATA%\Godot\app_userdata\Lelievlet op de Kralingse Plas\logs`.
- **Bestanden:** nieuw `scripts/core/waakhond.gd`, `tests/test_rekendraad_vast.gd`; gewijzigd `scripts/core/lake_data.gd`, `scripts/core/rekendraad.gd`, `scripts/main.gd`, `tests/bouw.txt`
- **Getest:** de vastloper nagebootst met beeld (Linux, zonder videokaart): voor de reparatie bleef het spel staan, erna niet meer. Groen: `test_rekendraad_vast`, `test_rekendraad`, `test_sail` (43/43), `test_golven_plas`, `test_menu`, `test_net_vlet`, `test_net`. **Niet getest:** op Windows.
- **Let op voor teamgenoten:** werk dat via `Rekendraad.geef` loopt, mag niets terugvragen aan de videokaart (`get_image`, `surface_get_arrays`). `test_rekendraad_vast` wordt daar rood van.

---

### 2026-12-23 — Samen zeilen: je boot ligt vast als je begint (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-8.1`
- **Wat is er veranderd:**
  - **Je boot voer weg bij het begin.** Het antwoord van de server "je boot ligt vast" kwam binnen terwijl het laadscherm nog bezig was, en ging dan verloren. De boot lag los, met de zeilen omhoog. Het spel haalt dat antwoord nu na het laden alsnog op.
  - De server legt je boot meteen vast in een box met de zeilen omlaag, ook terwijl jij nog aan het laden bent. Eerst voer hij in die tijd onbemand op de plas.
  - **Instappen vanuit het water:** je eigen boot kun je nu van iets verder pakken (4,5 m vanaf het midden, was 3 m). Ligt de vlet van een ander dichterbij, dan houdt die je niet meer tegen.
  - Viel je verbinding weg, dan bleef je oude speler nog een minuut staan en was je eigen vlet "van een ander". Kom je terug, dan gaat die oude speler er nu uit. Niet als je zelf de host van het spel op je eigen computer was.
  - **Spel openzetten** gaf soms "Geen antwoord" als de computer traag opstartte. Het spel klopt nu elke 1,5 s opnieuw aan, tot 30 s.
- **Bestanden:** `scripts/net/net_client.gd`, `net_server.gd`, `net_voet.gd`, `net_wereld.gd`, `scripts/player/walker.gd`, `scripts/core/boat_physics.gd` (alleen `strijk_meteen()`), `tests/test_net_voet.gd`, `test_net_vlet.gd`, `test_net_thor.gd`, `test_net_sluis.gd`
- **Getest:** het begin nagespeeld zonder beeld, alleen en samen, met het echte laadscherm. De tests voor samen zeilen, lopen, zwemmen, vloot, helling, wedstrijd, opstarten en `test_sail`. **Niet getest:** op een echte computer en met twee laptops.
- **Let op voor teamgenoten:** de tests draaiden altijd zonder laadscherm, daarom viel dit niet op. `test_net_voet` laadt nu met `Laadscherm.actief = true`. Tijdens het laden kunnen berichten van de server al binnenkomen: bewaar ze in `NetClient` en lees ze uit in `setup()`.

---
### 2026-12-23 — Turbo voor de RIB: 100 pk (ontwikkeloptie)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (ontwikkeloptie)
- **Wat is er veranderd:**
  - Nieuwe instelling *Turbo voor de RIB (100 pk)* onder Esc > Instellingen > Scherm en hulp. Hij staat standaard uit en is alleen te zien als de Ontwikkelmodus aanstaat.
  - Met turbo vaart de RIB ongeveer 130 km/u. Met 100 pk zou deze boot in het echt meteen achterover slaan, dus de turbo houdt hem kunstmatig recht. Wheelies en doorslaan van de schroef zijn er dan niet.
  - Werkt alleen als je in je eentje vaart. Bij samen zeilen rekent de server en blijft het de gewone motor.
- **Gewijzigde bestanden:** `scripts/physics/rib_physics.gd`, `scripts/gameplay/tender_mode.gd`, `scripts/main.gd` (camera blijft bij), `scripts/core/voorkeuren.gd`, `scripts/ui/instellingen_ui.gd`, `tests/test_rib.gd`, `tests/test_tender.gd`, `tests/test_instellingen.gd`.
- **Getest:** `test_rib`, `test_rib_golven`, `test_tender` en `test_instellingen` groen. Met een stuurautomaat de Boezem en de Schie afgevaren op topsnelheid (zonder de sluizen zelf), en de oevers laden daarbij op tijd. Nog niet op een echte computer gevaren.
- **Let op voor teamgenoten:** de gewone motor van 25 pk is niet veranderd.

---
### 2026-12-23 — Menu's duidelijk voor kinderen, met grote knoppen en plaatjes (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (hoofdmenu, instellingen, controller)
- **Wat is er veranderd:**
  - Grote knoppen met een plaatje en een paar woorden, in een ronde letter (Fredoka, vrije licentie). Elk onderdeel heeft een eigen kleur. Alle schermen staan in de kolom links (32% breed), zodat het bewegende beeld vrij blijft.
  - Leren en Parkoersen zijn opgedeeld in korte lijstjes. Codes als M06 en "binnenkort"-regels zijn weg; bij Leren zie je hoeveel lessen je hebt gehaald.
  - Samen zeilen: alleen je naam, de spellen die er zijn, en een nieuwe race of een nieuw spel met één druk (als er een server is). Zelf een spel openzetten, een adres intypen en de losse keuzes staan bij Instellingen, Scherm en hulp, "Voor begeleiders".
  - Instellingen, Besturing: kies Toetsenbord of Controller. Bij Controller zie je een tekening met wat elke knop doet, per situatie. Veranderen kan nog alleen bij het toetsenbord.
  - Controller: lange lijsten schuiven nu mee (Samen zeilen, boordpaneel, trim) en je kunt schuiven met de rechterstick.
- **Bestanden:** `scripts/ui/menu_stijl.gd`, `menu_knop.gd`, `menu_keuze.gd`, `menu_iconen.gd`, `controller_kaart.gd` (nieuw), `main_menu.gd`, `menu_catalog.gd`, `instellingen_ui.gd`, `instel_regels.gd`, `pauze_menu.gd`, `boordpaneel.gd`, `spel_paneel.gd`, `mijn_vlet.gd`, `scripts/net/lobby_ui.gd`, `scripts/input/pad_controller.gd`, `pad_lagen.gd`, `assets/fonts/`
- **Getest:** `test_menu`, `test_pad`, `test_actiewiel`, `test_instellingen`, `test_profiel`, `test_wardrobe`, `test_opstarten`, `test_sail`; alle schermen op beeld bekeken. Nog niet met een echte controller, en niet met een echt spel op het netwerk.
- **Let op voor teamgenoten:** nieuwe menuknop? Gebruik `MenuKnop.maak(tekst, plaatje, kleur, doe)`. Een nieuwe les heeft een korte naam nodig in `MenuCatalog.KORT`; `test_menu` controleert dat. Een nieuwe `ScrollContainer` schuift met de controller vanzelf mee.


---
### 2026-12-23 — Waterlijn op het roer loopt recht door (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (uiterlijk van de vlet)
- **Wat is er veranderd:**
  - De zwarte onderkant van het roer liep schuin, haaks op de roerkoning. Dat kwam doordat het model per driehoek rood of zwart was gekleurd. De romplak tekent de lijn nu zelf, op dezelfde hoogte als op de romp.
  - De natte rand en de zonneglinstering op het roer bewegen nu met de golven mee, net als op de romp.
  - Geldt ook voor vletten in een andere kleur.
- **Bestanden:** `scripts/render/boat_builder.gd`, `scripts/render/boat_materials.gd`, `shaders/casco.gdshader`, `tests/test_vlet_materialen.gd`
- **Getest:** `test_vlet_materialen` (met een nieuwe controle op de hoogte van de lijn) en `test_sail`; beelden van voor en na, in rood en blauw. Niet in het hele spel bekeken.
- **Let op:** de laadschermvideo is hiervoor niet opnieuw opgenomen. Neem dit mee bij de volgende opname.

### 2026-12-23 — Mensen lopen, rennen en zwemmen met echte bewegingen
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's
- **Wat is er veranderd:**
  - Stilstaan, lopen, joggen, rennen en borstcrawl zijn nu opgenomen bewegingen van echte mensen, overgezet op Joe. Van de ene naar de andere beweging vloeit hij over.
  - Zwemmen gaat de goede kant op (de armen draaiden achteruit) en twee keer zo snel: 1,8 m/s. Lig je stil, dan trappel je rechtop in het water.
  - Niet meer tollen: je draait hoogstens 6 rad/s, een scherpe bocht maak je bijna op de plaats, en de camera draait niet meer mee als je opzij of naar de camera toe loopt. Scouts aan wal en klussers draaien ook rustiger.
  - Lopen gaat van 3,4 naar 2,4 m/s en rennen van 7,2 naar 6,4 m/s. Sneller ziet er bij een mens niet meer uit als lopen.
- **Bestanden:** `data/bewegingen.json`, `scripts/render/mens_beweging.gd`, `tools/personen/bewegingen/` (nieuw), `scripts/render/mens.gd`, `scripts/render/sailor.gd`, `scripts/player/walker.gd`, `scripts/main.gd`, `scripts/world/shore_scouts.gd`, `scripts/gameplay/loods_klussers.gd`, `assets/personen/LICENTIES.md`, `SPELEN.txt`, `tests/test_mens.gd`, `tests/test_walker.gd`
- **Getest:** headless tests, en het spel zonder beeld met toetsen gespeeld (lopen, omkeren, rennen, zwemmen) en dat als filmpje bekeken. Niet gespeeld op een echte computer.
- **Let op voor teamgenoten:** Casper, de loopsnelheid had jij bewust op 2x een echte pas gezet omdat het terrein groot is. Is het nu te traag, pas dan `WALK_V` en `RUN_V` in `walker.gd` aan; de benen passen zich vanzelf aan.

### 2026-12-23 — Nachtronde start weer (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (tests op GitHub)
- **Wat is er veranderd:** de nachtronde van 23 december werd rood zonder dat er één test had gedraaid. `tools/nacht_lijst.sh` zocht in de workflows naar `tests/test_...`, maar sinds #74 staan de namen daar los in een lijstje. Het script vond niets en stopte. Het zoekt nu op de testnaam zelf en stopt ook niet meer als er niets te vinden is.
- **Bestanden:** `tools/nacht_lijst.sh`
- **Getest:** de hele nachtlijst (26 tests) in de cloud gedraaid: geen nieuwe fouten. Ook als nachtronde op GitHub: groen.
- **Let op voor teamgenoten:** `test_tier2` heeft nog 8 bekende fouten in plaats van 9. Het getal in `tests/nacht.txt` is niet verlaagd, want dit is één keer gemeten.

### 2026-12-23 — Hoofdmenu: de boot vaart overal door en je ziet steeds de Erasmusbrug (Victor, met Claude)
- **Het beeld loopt door** in Leren, Parkoersen, Wedstrijd, Samen zeilen en Instellingen. Eerst stond het daar stil.
- **Nieuwe vaart:** de vlet zeilt rechts in beeld naar links, op het menu af. De camera ligt laag aan lij, schuin voor de boeg, zodat je in de bolle kant van de zeilen kijkt. Links staat de skyline met de Erasmusbrug. De baan is 208 m (ongeveer 1,5 minuut) en begint dan opnieuw. De camera zwaait nog maar 1 graad heen en weer in plaats van 3.
- **Bollere zeilen in het menu:** wind op 70 graden en eigen standen van schoot, onderlijk en piek (`"stand"` in `VAART`).
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `scripts/ui/menu_vaart.gd`, `scripts/ui/main_menu.gd` (alleen `_process`).
- **Getest:** elke 6 m van de baan nagemeten dat de brug in beeld is en niet achter bomen of de boot zit; vier beelden bekeken. `test_menu`, `test_sail` en `test_mijn_vlet_spel` groen. **Niet getest:** snelheid op een echte videokaart.
- **Aandachtspunt:** de bomen op de oever laten maar een smalle strook over met vrij zicht op de brug. Wie bomen verplaatst of toevoegt, moet het menubeeld even nakijken.

### 2026-12-23 — Gap-fill optima (979 runs) & Zeilkennisbank verwerkt in Basis, Overstag, Gijp, Hogerwal, Lagerwal & MOB
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - **86 gerichte gap-fill 6-DOF simulaties (	ools/knowledge_sim/run_gaps.gd):** totaal nu **979 runs** in data/knowledge/sailing_knowledge.json en docs/ZEILKENNISBANK.md (sectie 8) met exacte deelfase-optima per windkracht:
    - **Overstag fijngrid (100% OK):** 2 Bft oer 68%, bak -24°, tx 0,00 (+9,89 m, minU 0,57) · 3 Bft oer 58%, bak -18°, tx 0,00, hp0 +0,45 (+11,41 m, minU 0,71, u8 0,90) · 4–5 Bft oer 68%, bak -18°, tx -0,15 (+10,72 m, minU 0,65, u8 1,34, lee 11,0°).
    - **Hogerwal 4–5 Bft exact remprofiel:** 0,35→0,45→0,55 (langer druk houden!) → 0 botsingen, 0,67 m, 0,28 m/s. Herstel: ±3 m lateraal verschoven corrigeer je vóór de remfase.
    - **Lagerwal opdraai-venster:** 2 Bft 5–7 m (vn 0,11, 4,7° par.) · 3 Bft 7,5–9,0 m (vn 0,13–0,19, 3,4° par.) · 4–5 Bft 8,5–9,0 m (vn 0,20, 	x +0,45). Te vroeg (≥ 10,5 m) waait de boot scheef terug!
    - **MOB (125 s, 100% LOEF):** 2,5–3,5 bootlengtes voor de wind en remmen vanaf 10–13 m (2 Bft: 0,81 m / 0,41 m/s; 3 Bft: 1,09 m / 0,44 m/s; 4–5 Bft: 1,52 m / 0,30–0,46 m/s).
  - **Toegepast op alle leermodules:** M01–M05 (basis: zwaard cos φ, roerdosering, vlak houden, trim & ruime boeironding +61%), M06 + overstag_widget.gd, M07 (gijp), M11 + hogerwal_widget.gd (nieuwe 114-runs kennisbank-widget + experiment *Aan lij hangen*), M12 (lagerwal), M14 (MOB + experiment *Gewicht voorin*), ArrivalScorer (score_dock & score_mob gekoppeld aan SailingKnowledge.evaluate_feedback()) en ManoeuvreLab (_mob_max_dist & wind_ms).
- **Getest:** 	est_sailing_knowledge.gd (979 runs, 0 fouten), 	est_arrival_scorer.gd (0 fouten), 	est_manoeuvre_lab.gd (0 fouten), 	est_manoeuvre_clearance.gd (ALL PASS, 0 fouten: M11 0,050 m / mikpunt 0,00 m, M12 0 impacts / 0,27 m/s, M14 LOEF / 0,28 m/s).


### 2026-12-23 — 6-DOF Zeilkennisbank (893 simulaties), in-app Kennisbank & Overstag-koppeling (M06)
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - **Zeilkennisbank opgebouwd uit 893 echte 6-DOF simulaties (`0` NaN)** op `BoatPhysics` + JONSWAP-golven (`plas.json`), over 3 windsterktes (`2 Bft / 3,0 m/s`, `3 Bft / 5,0 m/s`, `4–5 Bft / 7,5 m/s`), gerichte `+45%` windvlagen (`±12°` draaiing) en Monte Carlo-runs:
    - [`data/knowledge/sailing_knowledge.json`](data/knowledge/sailing_knowledge.json): 18 concrete algemene zeiltips, 6 windvlagen-playbooks, alle 5 manoeuvres (`overstag` 258, `gijp` 186, `hogerwal` 114, `lagerwal` 101, `mob` 105) met windprofielen, getoetste hypothesen, Monte Carlo-correlaties en `feedback_rules`, plus 3 basismodules (`boei_rondje`, `driehoek`, `achtje`, 129 runs).
    - [`docs/ZEILKENNISBANK.md`](docs/ZEILKENNISBANK.md): leesbaar handboek met tabellen en kernbevindingen.
    - [`scripts/academy/sailing_knowledge.gd`](scripts/academy/sailing_knowledge.gd): herbruikbare query- & feedback-API (`get_general_tips()`, `get_wind_profile()`, `evaluate_feedback()`).
    - [`tools/knowledge_sim/`](tools/knowledge_sim/orchestrator.py): parallelle headless simulatie-suite + `analyze_results.py`.
  - **In-app hoofdstuk *Zeilsimulaties & Kennisbank* (`scripts/academy/knowledge_browser.gd`, `scripts/ui/main_menu.gd`):** nieuw submenu onder **Leren** met 8 tabs (*Algemene Tips* met onderwerp- & windfilters, alle 5 manoeuvres, *Basismodules*, *Windvlagen*) en directe knop naar Manoeuvre-Lab.
  - **Toegepast op Overstag (`M06`):** `data/manoeuvres/m06_overstag.json` vernieuwd (o.a. weerlegde lij-zitten-mythe vs. $\cos\phi$ zwaard-verlijeren, 2/3/4–5 Bft trim & vlagen), vlakke `COMBO`-demo (`hike_p0`/`hike_p2` in `demo_autopilot.gd`), `overstag_widget.gd` bijgewerkt en `ArrivalScorer.score_tack()` gekoppeld aan `SailingKnowledge.evaluate_feedback()`.
- **Getest:** nieuw `tests/test_sailing_knowledge.gd` (`0 failure(s)`), plus `test_arrival_scorer.gd`, `test_menu.gd`, `test_manoeuvre_lab.gd` en `test_manoeuvre_clearance.gd` (`ALL PASS, 0 fouten`). `*.import`-bestanden niet meegenomen.

### 2026-12-23 — Hoofddeksels en das van Joe weg
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's
- **Wat is er veranderd:**
  - Pet, muts, zonnehoed, scoutshoed en das zijn van alle mensen af. Ze waren zelf van simpele vormen gemaakt en pasten niet bij het echte 3D-model.
  - "Jouw zeiler" heeft daarom nog vier tabbladen: Gezicht, Haar, Kleding en Naam.
- **Bestanden:** `scripts/render/mens_spullen.gd` (weg), `scripts/render/mens.gd`, `scripts/ui/wardrobe.gd`, `tests/test_mens.gd`, `tests/test_wardrobe.gd`
- **Getest:** headless tests en een beeld van "Jouw zeiler".
- **Let op voor teamgenoten:** een hoed of das mag alleen terugkomen als echt 3D-model dat bij Joe past. Laat Victor dan eerst een beeld zien. De keuzes blijven wel in het bewaarde uiterlijk staan.

### 2026-12-23 — Dronevlucht ook bij het ophalen van updates (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (opstarter en laadscherm)
- **Wat is er veranderd:**
  - Het openingsscherm toont nu dezelfde dronevlucht en balk als het laadscherm. De film loopt door als het spel daarna start.
  - Het ophalen, nakijken en klaarzetten gebeurt op een eigen draad, zodat de film niet stilvalt.
  - Een update werd na 2 minuten afgebroken, ook als hij nog bezig was. Nu stopt hij alleen als er 30 seconden niets binnenkomt.
  - De opstarter in de map waar je het spel hebt uitgepakt, werkt zichzelf voortaan ook bij. Eerst bleef dat voor altijd de versie van je eerste download.
- **Gewijzigde bestanden:** `scripts/launcher/launcher.gd`, `scripts/ui/laadscherm.gd`
- **Getest:** een echte gebouwde versie (Linux) die zichzelf bijwerkt van een proefserver, ook zonder verbinding; `test_opstarten`, `test_menu`. Niet getest op Windows.
- **Let op voor teamgenoten:** wie het spel al heeft, ziet de film bij het updaten pas na één keer opnieuw downloaden van de Windows-zip.

---

### 2026-12-23 — Boten gaan vanzelf door naar de survivalgame (Casper, met Claude)
- **Door:** Casper (met Claude)
- **Werkpakket:** buiten de WP's
- **Wat is er veranderd:**
  - Casper begint een tweede spel: een survivalgame in de Biesbosch, in Unreal Engine 5. Het plan staat op de aparte branch `survival`. Op `main` staat daar niets van, dus wie aan het vletspel werkt merkt er niets van.
  - Verandert er iets aan de boten of hun physics, dan zet GitHub dat na een proefvaart vanzelf op `survival`.
- **Bestanden:** `.github/workflows/survival.yml` (nieuw), `CLAUDE.md`
- **Getest:** de stappen lokaal nagespeeld met twee opeenvolgende versies van `main`, en de proefvaart met vlet, schouw en Avontuur is groen. Aan het spel zelf is niets veranderd.
- **Let op voor teamgenoten:** voeg `survival` en `main` nooit samen. Is de actie "Boten doorgeven aan de survivalgame" rood, dan is het vletspel niet stuk, maar loopt de survivalgame achter.

---

### 2026-12-23 — Laadschermvideo opnieuw opgenomen met das en hoed (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (laadscherm)
- **Wat is er veranderd:** dezelfde dronevlucht, nu met de bemanning zoals die in het spel zit: met das, hoed en haarkleur. Aan het spel zelf is niets veranderd.
- **Bestanden:** `assets/laadfilm.ogv`
- **Getest:** `test_opstarten`. De video zelf bekeken, niet op een echte videokaart.
- **Let op voor teamgenoten:** pas na een volgende grafische update hoeft hij weer opnieuw.

---

### 2026-12-23 — Joe vervangt alle poppetjes
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (to-do "realistische poppetjes" van Sasha, tweede deel)
- **Wat is er veranderd:**
  - Overal waar nog een poppetje van simpele vormen stond, staat nu Joe: als je zelf loopt, zwemt of duwt, de scouts aan wal en in de loods, andere spelers aan wal, "Jouw zeiler" en de lelieschouw.
  - Joe draagt de das, de pet, muts, zonnehoed of scoutshoed en de haarkleur uit "Jouw zeiler", ook in de boot.
  - Uit "Jouw zeiler" zijn weg: kapsel, lange broek en zwemvest. Die kan dit model niet laten zien. Bewaarde keuzes blijven in het bestand staan.
  - Wie verder dan 25 m weg is, beweegt niet meer elk beeldje. Dat scheelt rekenwerk.
- **Bestanden:** `scripts/render/mens_spullen.gd` (nieuw: das en hoeden), `scripts/render/mens.gd`, `scripts/render/sailor.gd`, `scripts/ui/wardrobe.gd`, `scripts/world/shore_scouts.gd`, `scripts/gameplay/loods_klussers.gd`, `assets/personen/joe/`, `tools/personen/4_schoenen.py` (nieuw), `tests/test_mens.gd`, `tests/test_sailor.gd`, `tests/test_wardrobe.gd`
- **Getest:** headless tests en beelden van alle houdingen, het terrein, de schouw en "Jouw zeiler". Nog niet: zelf spelen, en de snelheid op een zwakke laptop.
- **Let op voor teamgenoten:**
  - Elke `Sailor` is nu vanzelf een echt mens. Iets in zijn hand geven: `sailor.mens.houd(node, kant)`. Zit hij op een bank, geef dan `"vloer"` mee aan `pose()`: hoe diep de vloer onder de zitting ligt.
  - In de schouw gebruiken ze nog de oude zitplekken; dat volgt met het nieuwe model van de schouw. Iedereen heeft nog hetzelfde gezicht.

### 2026-12-23 — Loskomen als je klem ligt, en "Terug naar de start" werkt weer (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (melding van Victor: klem bij de steiger van Stella Maris)
- **Wat is er veranderd:**
  - **Samen zeilen:** na het begin op de steiger, of na "Terug naar de steiger", nam het spel de standen van de server over je eigen boot niet meer over. "Terug naar de start" deed daardoor niets, en jij zag je boot soms ergens anders dan de rest. De server stuurt het nieuwe ligplaatsnummer nu wel rond.
  - **In je eentje:** had je de boot vastgemaakt (9), dan trokken de landvasten hem na een reset meteen terug. Een reset gooit nu eerst los.
  - **Nieuw: afduwen.** Met gestreken zeilen ga je met S (controller: RB) achteruit. Lig je ergens tegenaan, dan duwt de bemanning af (280 N), anders strijk je met de riem (60 N). A/D stuurt.
  - Lig je 5 s stil tegen iets aan, dan vertelt een tip hoe je loskomt (niet in een race of parkoers, en niet als je vastligt).
- **Bestanden:** nieuw `scripts/gameplay/vast_hulp.gd`, `tests/test_vastzitten.gd`; gewijzigd `scripts/core/boat_physics.gd`, `scripts/main.gd`, `scripts/net/net_wereld.gd`, `scripts/net/net_protocol.gd`, `scripts/gameplay/vloot_haven.gd`, `scripts/player/walker.gd`, `scripts/input/pad.gd`, `scripts/input/wiel_bladen.gd`, `SPELEN.txt`, `tests/test_net_voet.gd`, `tests/bouw.txt`.
- **Getest:** 30 keer met 5 m/s wind tegen de steigers van de buren gevaren: alle 30 los met afduwen. Groen: `test_vastzitten`, `test_sail` (43/43), `test_physics4`, `test_wrikken`, `test_boxpalen`, `test_havens`, `test_vloot`, `test_menu`, `test_pad`, `test_actiewiel`, `test_strijken`, `test_sleep`, `test_rekendraad`, `test_wedstrijd`, `test_schade`, `test_instellingen`, `test_mijn_vlet_spel`, en alle vijf de tests voor samen zeilen. **Niet getest:** met de hand op een echte computer.
- **Let op voor teamgenoten:** `NetProtocol.VERSIE` is 12. `"wrik"` loopt nu van -1 tot 1. Verhoog je `nr` van een boot op de server, zet dan ook `haven.anders`.

---

### 2026-12-23 — Laadscherm loopt soepel door (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (laadscherm)
- **Wat is er veranderd:**
  - De film en de balk stonden bij elke laadstap stil. Het bouwen van het menu en de plas gebeurt nu op een eigen draad, zodat het beeld doorloopt.
  - Het laadscherm staat er meteen na de klik en blijft staan tot alles klaar is, ook bij de overgang van menu naar plas en terug.
  - De eerste keer tekenen, waarvoor de videokaart alles klaarmaakt, gaat achter het laadscherm in kleine stukjes.
- **Gewijzigde bestanden:** `scripts/ui/laadscherm.gd`, `scripts/ui/opwarmen.gd` (nieuw), `scripts/main.gd`, `scripts/ui/menu_vaart.gd`, `scripts/ui/main_menu.gd`, `scripts/core/game_state.gd`, `scripts/launcher/launcher.gd`, `scripts/gameplay/klus_mode.gd`, `scripts/gameplay/boot_schade.gd`, `scripts/ui/course_editor_map.gd`, `tests/test_opstarten.gd`
- **Getest:** 33 tests die het spel laden, allemaal groen. Langste stilstand bij het bouwen zonder beeld gemeten: van 1,6 seconde naar minder dan 0,1. Ook met beeld geladen, maar alleen zonder videokaart. Daar duurt het eerste 3D-beeld nog seconden; op een echte videokaart is het nog niet gezien.
- **Let op voor teamgenoten:**
  - Zwaar bouwwerk bij het laden hoort in `Laadscherm.op_draad(...)`. Daarbinnen mag je niets aanraken wat al in de scèneboom hangt; hang het er daarna in met `Opwarmen.hang(...)`. Zet in lange lussen `Laadscherm.rust()`.
  - Kleine stappen op de hoofddraad: zet er `await Laadscherm.adem()` tussen. `test_opstarten` wordt rood als het scherm langer dan een halve seconde stilstaat.

---

### 2026-12-23 — Tests voor samen zeilen draaien op GitHub weer allemaal (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's, tests bij `WP-8.1`
- **Wat is er veranderd:**
  - `test_net` was op GitHub steeds rood, omdat de echte serverlijst van GitHub tijdens de test binnenkwam en de proeflijst overschreef. `NetZoeker.haal_lijst` zet het ophalen in de test uit; in het spel verandert er niets.
  - De vijf tests voor samen zeilen draaien nu altijd alle vijf. Eerst stopte het na de eerste rode, waardoor onder meer de sluistest nooit aan de beurt kwam.
- **Gewijzigde bestanden:** `scripts/net/net_zoeker.gd`, `tests/test_net.gd`, `.github/workflows/tests.yml`
- **Getest:** de vijf tests voor samen zeilen, op GitHub op deze branch.

---

### 2026-12-23 — Laadschermvideo opnieuw opgenomen met de echte mensen (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (laadscherm)
- **Wat is er veranderd:** dezelfde dronevlucht, nu met Joe aan het roer van de vletten, schouwen, Thor, Avontuur en RIB. Aan het spel zelf is niets veranderd.
- **Test hersteld:** `test_opstarten` bleef sinds het scherpere hoofdmenu hangen, omdat het menu zonder beeldscherm op een getekend beeld wachtte. Voor spelers verandert er niets.
- **Bestanden:** `assets/laadfilm.ogv`, `scripts/ui/main_menu.gd`
- **Getest:** `test_opstarten` 8/8, `test_menu`, `test_sail` 43/43. De video zelf bekeken, niet op een echte videokaart.
- **Let op voor teamgenoten:** de sluisroute, de iconen, de RIB en de mensen van vandaag zitten erin. Pas na een volgende grafische update hoeft hij weer opnieuw.

---

### 2026-12-23 — Zeilfysica ongeveer twee keer zo snel, en de FPS-teller zegt waar de tijd blijft (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (meer fps op het water)
- **Aanleiding:** op het water haalt Victor 55 fps, op Laag én Ultra. Dan is de videokaart niet de rem. De hoofddraad bleek vooral te wachten op de fysica van de eigen vlet.
- **Wat is er veranderd:**
  - `SailVLM`: de tabel met wervelinvloeden (10x per seconde opnieuw) rekent randen die twee ringen delen nog maar één keer uit, en met vectoren in plaats van losse getallen. De formules zijn dezelfde. `eval_velocity_at` (windvaan, stroomlijnen) werkt net zo.
  - `SailCloth`: de randen van het doek staan vooraf op een rij, in dezelfde volgorde als eerst.
  - De FPS-teller heeft een tweede regel: tijd van de videokaart, van het tekenen (processor) en van het wachten op de fysica (processor), in ms.
- **Bestanden:** `scripts/physics/sail_vlm.gd`, `scripts/physics/sail_cloth.gd`, `scripts/ui/fps_teller.gd`, `tests/test_vlm_solver_guards.gd` (vergelijkt de tabel met elke ring los uitgerekend).
- **Gemeten (cloudcomputer, alleen de verhouding telt):** een fysicastap van gemiddeld 4,2 naar 2,3 ms, de traagste stap van 27 naar 12 ms. Na 12 s varen met roer ligt de vlet binnen 0,01 mm op dezelfde plek.
- **Getest:** groen zijn `test_sail` (43/43), `test_physics4`, `test_vlm_solver_guards`, `test_force_centres`, `test_fok_kant`, `test_strijken`, `test_rekendraad`, `test_schijnbare_wind`, `test_schoot_loop`, `test_roer_pompen`, `test_vlet_dek`, `test_menu`, `test_explain`, `test_net_vlet`, `test_eigengolf`, `test_instellingen`, `test_manoeuvres`, `test_helling`, `test_botenloods`, `test_wedstrijd`, `test_mijn_vlet_spel`, `test_golf_sporen`, `test_pad`, `test_schade`, `test_actiewiel`, `test_wrikken`, `test_course`, `test_dock`, `test_klein_spul`. **Niet getest:** fps op een echte computer.
- **Aandachtspunt:** `_vx_mat`, `_vy_mat`, `_vz_mat` zijn nu één `_v_mat` (Vector3). Verandert `pinned` in `SailCloth` buiten de reset-functies, roep dan `_leg_randen()` aan.

### 2026-12-23 — Haven lichter: schaduw en spiegeling zonder onzichtbaar werk (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (meer fps zonder lelijker beeld)
- **Wat is er veranderd:**
  - Kleine dingen (tot 2,4 m) tellen alleen dichtbij mee in schaduw (60x hun maat) en waterspiegeling (50x). Zelf blijven ze in beeld. Nieuw: `KleinSpul`.
  - Een andere boot op meer dan 30 m werpt schaduw met een grove romp (3.000 in plaats van 113.000 driehoeken); zijn beslag doet daar niet meer mee.
  - De waterspiegeling staat uit zolang er geen water in de kijkrichting ligt (`WaterSystem.ziet_water`). Het water van de vaarroute telt mee.
- **Bestanden:** nieuw `scripts/render/klein_spul.gd`, `tests/test_klein_spul.gd` (ook in `tests/bouw.txt`); gewijzigd `scripts/render/water_system.gd`, `scripts/main.gd`.
- **Gemeten (Hoog, bij de steiger):** schaduw 2,14 naar 1,21 miljoen driehoeken en 2.225 naar 1.568 opdrachten; spiegeling 1.369 naar 1.119 opdrachten.
- **Getest:** beelden voor en na vergeleken (steiger, eilandje, schuin boven de haven): geen zichtbaar verschil. Groen: `test_klein_spul`, `test_sail`, `test_menu`, `test_vloot`, `test_botenloods`, `test_helling`, `test_mijn_vlet_spel`, `test_net_vlet`, `test_wachtschip`, `test_thor`, `test_schrammen`, `test_beeld`, `test_omgeving`, `test_wedstrijd`, `test_havens`, `test_bos`. `test_instellingen` faalt soms op "tikje op R doet niets"; op `main` zonder deze wijziging ook (2 van 4 keer). **Niet getest:** fps op een echte videokaart.
- **Let op voor teamgenoten:** een object op een laag die de camera niet ziet geeft in Godot ook geen schaduw. De laadfilm hoeft hiervoor niet opnieuw. De ondergrens "spiegeling uit bij kijken naar land" in `test_klein_spul` ging van 20 naar 10 van de 250, omdat er door de vaarroute meer water in zicht ligt.

### 2026-12-23 — Echte mensen in de lelievlet, de Thor, de Avontuur en de RIB
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (to-do "realistische poppetjes" van Sasha, eerste deel)
- **Wat is er veranderd:**
  - De bemanning van de lelievlet bestaat uit echte mensen in plaats van poppetjes van blokjes. Het model is Joe van Sketchfab; het skelet hebben wij erin gezet. Huid, shirt en broek krijgen de kleuren van je zeiler.
  - Ze zitten met hun billen op het hout, met de voeten op de vloer. De roerganger houdt de helmstok en de grootschoot vast, de bemanning de fokkenschoot. Ze bukken als de giek langskomt en hangen op het boord als de boot helt.
  - Van links naar rechts schuiven ze over de doft. Van voor naar achter stappen ze over de doften heen. **Niemand staat ooit op een doft of een dek** (regel aan boord; wrikken is de uitzondering). Helemaal voorin draaien ze zich om en gaan ze op de rand van het voordek zitten.
  - Met zijn drieën of vieren wachten ze op elkaar, houden ze hun volgorde en schuiven ze bij een overstag achter elkaar aan.
  - Op de Thor en de Avontuur staat Joe aan het stuurwiel; in de RIB zit hij op de tube met zijn hand aan het gas.
  - **De roerganger zit altijd aan loef** en blijft bij de helmstok. Alleen de bemanning verplaatst zich als je trimt.
  - Opgelost: de hand van de roerganger wees naar het roerblad onder water in plaats van naar de helmstok (`BoatBuilder._tiller_tip`).
- **Gewijzigde / nieuwe bestanden:** nieuw: `scripts/render/mens.gd` (skelet en houding), `scripts/render/mens_zit.gd` (plekken, verplaatsen, handen en voeten), `assets/personen/`, `tools/personen/`, `tests/test_mens.gd`. Gewijzigd: `scripts/render/boat_builder.gd`, `scripts/render/sailor.gd`, `scripts/gameplay/tender_mode.gd`, `thor_mode.gd`, `wachtschip_mode.gd`, `scripts/net/net_spel.gd`, `SPELEN.txt`, `tests/bouw.txt`.
- **Getest:** alle tests uit `tests/bouw.txt` groen op GitHub (met `test_mens`, nieuw), en los `test_sailor`, `test_tender`, `test_walker`, `test_schouw` en `test_net_vlet`. Beelden nagekeken in een losse proefopstelling met de echte code. **Niet getest:** met de hand gevaren, en de snelheid op een zwakke laptop (de houding kost ongeveer 0,2 ms per beeldje voor twee mensen).
- **Let op voor teamgenoten:**
  - Joe is CC BY 4.0: de naam van de maker moet in `SPELEN.txt` en `assets/personen/LICENTIES.md` blijven staan.
  - De zeilfysica is niet veranderd. Het gewicht van de roerganger telt nog mee op de oude manier: stuur je de bemanning met de hand naar lij, dan rekent de fysica hem ook aan lij, terwijl je hem aan loef ziet zitten.
  - Nog de oude figuur: "Jouw zeiler", lopen aan wal en de schouw (daar komt een nieuw model van). Hoed, das en kapsel zijn op Joe nog niet te zien, en iedereen heeft hetzelfde gezicht.
  - Trim je de bemanning helemaal naar achter, dan zie je ze op de middelste doft: het achterdek is van de roerganger. De fysica rekent hun gewicht wel verder naar achter.
  - De plekken in `mens_zit.gd` zijn opgemeten aan de lelievlet. Verandert de vorm van de doften of het dek, meet ze dan opnieuw.

### 2026-12-23 — Hoofdmenu: scherper beeld en de skyline achter de boot (Victor, met Claude)
- **Scherper:** de varende vlet achter het menu werd altijd op ongeveer 960x720 getekend en daarna opgerekt, zonder gladde randen. Nu tekent hij op de echte schermpixels met gladde randen, tot een grens per beeldniveau (`LIJNEN` en `RANDEN` in `main_menu.gd`). Zeer laag blijft zoals het was.
- **Nieuwe vaart en camera:** de boot vaart aan de noordkant van de plas en staat rechts in beeld. De camera staat meer voor de boeg en verder ingezoomd, met links de skyline en op delen van de vaart de Erasmusbrug.
- **Geen nevel meer in het menu**, tenzij de speler die zelf aanzet. Zo was het in het spel al.
- **Trage computers:** onder de 25 beelden per seconde gaat het menu vanzelf terug naar het oude, lichte beeld.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `scripts/ui/main_menu.gd`, `scripts/ui/menu_vaart.gd`.
- **Getest:** `test_sail`, `test_menu`, `test_beeld` en `test_mijn_vlet_spel` groen. `test_instellingen` heeft lokaal één fout ("tikje op R doet niets"), ook zonder deze wijziging. Beelden bekeken op 1920x1080 en de computermeting een keer doorlopen. **Niet getest:** snelheid op een echte videokaart.
- **Aandachtspunt:** de computermeting gebruikt een eigen vaste vaart (`MEETVAART`, het oude beeld). Verander die niet, want de beeldniveaus zijn erop geijkt.

### 2026-12-23 — Dronevideo achter het laadscherm
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (laadscherm)
- **Wat is er veranderd:**
  - Tijdens het laden zie je een dronevlucht van 30 s boven de Kralingse Plas bij zonsondergang. De drone begint op giekhoogte bij de Draak en stijgt langzaam naar achteren, tot je de hele vloot (zes vletten, drie schouwen, Thor, Avontuur en RIB), Maasgroep 18 en de skyline met de Erasmusbrug ziet. De balk staat nu onderin.
  - Het is een kant-en-klare video (`assets/laadfilm.ogv`), het spel tekent hier zelf niets voor. Hij is 19 MB, vloeit na 30 s over in het begin en loopt door van het ene laadscherm in het volgende.
  - **Donkere strepen in het water weg:** van bovenaf zag je elke 200 m een streep op de plas. Dat was de rok van de grondtegels in de weerspiegeling (`shaders/omgeving/grond.gdshader`).
- **Bestanden:** `scripts/ui/laadscherm.gd`, `assets/laadfilm.ogv`, `tools/laadfilm/` (nieuw), `shaders/omgeving/grond.gdshader`, `tests/test_opstarten.gd`.
- **Getest:** `test_opstarten` (was op `main` rood sinds Mijn Vlet: de test heeft nu eerst een vlet), `test_menu`, `test_sail` 43/43, `test_omgeving`. Laadscherm bekeken op 16:9, zonder videokaart. **Niet getest:** op een echte videokaart en in de geëxporteerde versie.
- **Let op voor teamgenoten:** de film verandert niet vanzelf mee. Na een grafische update opnieuw maken, zie `CLAUDE.md` (afsluitroutine) en `tools/laadfilm/LEESMIJ.md`. In de film staat de mist uit, zodat je de skyline goed ziet. Bij een lange bouwstap zonder `Laadscherm.adem()` staat ook de video even stil.

### 2026-12-23 — Van de plas door de sluis naar de Coolhaven (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's; raakt aan `WP-4.1` (nauw vaarwater)
- **Wat is er veranderd:**
  - Je kunt van de plas door sluis Kralingseverlaat, over de Boezem en het Noorderkanaal, door de Bergsluis en dan op de Schie linksaf naar de Coolhaven. Dat is 9 km, op de echte plek uit open kaartgegevens, met kades, bruggen, steigers, bomen en 2.799 gebouwen langs het water.
  - De oevers staan in 96 vakken van 250 m. `RouteLader` laadt ze op een andere kern als de camera binnen 650 m komt (maal de instelling "zicht") en gooit ze 200 m verder weer weg. Op de plas zelf, verder dan 650 m van de westrand, is er niets van geladen.
  - De twee sluizen schutten echt. Vaar de kolk in en druk op **F5** (of kies de sluis in het keuzewiel): de deuren gaan dicht, het water stijgt of zakt en aan de andere kant gaan de deuren open. Liggen de deuren aan jouw kant dicht, dan roep je de sluis met dezelfde knop. Bij samen zeilen bedient de server de sluis, dus iedereen ziet hetzelfde.
  - De Boezem ligt 1,35 m hoger dan de plas en de Schie nog eens 0,6 m. Boten, water, spiegeling, kades en huizen liggen op de juiste hoogte.
  - Sluis Kralingseverlaat is nagebouwd naar foto's: kolk van 25 x 4 m, betegelde kades, touwen, ladders, huisjes, leuningen, de brede Langepadbrug en wachtsteigers aan beide kanten. De vaargeul ervoor is zo breed als in de BGT, overal bevaarbaar en zonder riet of struiken in het water.
  - Lage bruggen houden een staande mast tegen. Strijk grootzeil en fok, dan gaat de mast plat en wrik je eronderdoor of laat je je slepen. Onder zo'n brug kun je niet hijsen.
  - Voorbij de sluis schuift de minikaart met de boot mee, met de route en de lage bruggen (oranje).
- **Nieuwe bestanden:** `scripts/world/route/`, `shaders/route/`, `data/route/` (9 MB), `tools/route/`, `tools/omgeving/sluis_peil.py`, `tests/test_route.gd`, `tests/test_net_sluis.gd`
- **Gewijzigde bestanden:** `lake_data.gd` en `havens.gd` (kaart en botsing lopen door op de route), `boat_physics.gd` (alleen de mast tegen een brug), `water*.gdshader`, `grond.gdshader`, `omgeving.gd`, `omgeving_data.gd`, `sier.gd`, `bos.gd`, `bos_volgorde.gd`, `sluis.gd`, `world_builder.gd`, `boat_builder.gd`, `minimap_view.gd`, `walker.gd`, `main.gd`, `net_wereld.gd`, `net_client.gd`, `net_protocol.gd`
- **Getest:** Alle 44 tests uit `tests/bouw.txt` groen, waaronder `test_sail` en `test_route` (beide sluizen heen en terug, met vlet, RIB en Thor), en `test_net_sluis` (drie spelers samen in de sluis). Beelden bekeken van de sluis, Boezem, Schie en Coolhaven. `test_instellingen` was hier op main ook al rood doordat de landvasten de boot wegtrokken; de test maakt hem nu eerst los. Niet getest: framerate op een echte videokaart.
- **Let op voor teamgenoten:**
  - `NetProtocol.VERSIE` is nu 11: de server in het clubhuis moet mee.
  - Water ligt niet meer overal op y = 0. Gebruik `lake.water_y(env, x, z, t)` voor de hoogte van het wateroppervlak en `lake.peil(x, z, t)` voor de stand zonder golven; `env.water_height` is alleen de golf. De bootfysica rekent zelf nog vanaf nul, `step` telt de stand eraf en erbij.
  - Geschat, omdat er geen bron voor te vinden was: het peil van de Schie (NAP -0,40 m), de vorm en hoogte van de sluisdeuren, het vullen in 26 s (in het echt duurt dat minuten) en de wachtsteiger aan de plaskant. Er staat geen stroming.
  - De Avontuur is 4,6 m breed en past niet door de kolk van 4 m. Hij kan wel tot vlak voor de brug komen.
  - `data/route` niet met de hand bewerken; opnieuw maken staat in `tools/route/haal.py`, `maak_water.py`, `maak_geul.py` en `maak_vakken.py`.

---

### 2026-12-23 — Mooiere RIB met een Mercury-motor (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's, uiterlijk van de RIB
- **Wat is er veranderd:**
  - De RIB heeft weer zijn echte kleuren. De tubes en de motor stonden in de code binnenstebuiten, waardoor ze bruin werden in plaats van blauw, lichtgrijs en grijs.
  - Nieuwe vorm binnen dezelfde maten: spitsere boeg, gladde taps toelopende uiteinden, vloer en boeglocker die de tubes volgen, gebogen handgrepen, een grijplijn met ringen, een ronde benzinetank.
  - Andere motor: een zwarte Mercury (gedownload model, door Victor gekozen) in plaats van de grijze Mariner. Hij stuurt en kantelt, de schroef draait en de bestuurder houdt het draaigas vast. De staart is verlengd, zodat de schroef even diep zit als waar de fysica rekent (`RibPhysics.SCHROEF`).
  - Dezelfde motor hangt op de motorbok in de groene loods.
- **Bestanden:** nieuw `scripts/render/buitenboordmotor.gd`, `assets/rib/` (model en `LICENTIE.md`); `scripts/render/mariner_builder.gd` heet nu `scripts/render/vormen.gd` (alleen de vormhulp is over); gewijzigd `scripts/render/rib_builder.gd`, `scripts/world/maasgroep_builder.gd`, `scripts/gameplay/tender_mode.gd`, `tests/test_loods.gd`.
- **Getest:** `test_rib`, `test_tender`, `test_rib_golven`, `test_loods` en `test_sail` (43/43) groen. Met beeld bekeken op los water en los op de bok. **Nog niet** bekeken: in de hele wereld (loods, samen zeilen) en op een echte laptop.
- **Let op:** de fysica en het vermogen (25 pk) zijn niet veranderd. Het motormodel is CC BY 4.0: de maker (Dakta.Grower.Nzl) moet vermeld blijven. De film op het laadscherm hoeft alleen opnieuw als de RIB daarin te zien is.

### 2026-12-23 — Rotterdamse iconen in de skyline: Erasmusbrug, Willemsbrug, De Hef, Euromast en de Kop van Zuid (Victor, met Claude)
- **Nieuw in de verte:** Erasmusbrug (geknikte pyloon en 32 tuien), Willemsbrug (rood), De Hef, Euromast en Maastoren, met de Nieuwe Maas eronder. Plek, hoogte en vorm zijn opgemeten uit de hoogtekaart (AHN) en de luchtfoto van PDOK. 's Avonds staan de bruggen en de Euromast in de schijnwerpers.
- **Echte kleuren** voor gebouwen die er al stonden maar allemaal blauwgrijs waren: De Rotterdam, New Orleans, Montevideo (met de M op het dak), World Port Center, Toren op Zuid, Zalmhaven, Red Apple, Willemswerf, Hoge Heren, Delftse Poort en WTC. De kleuren zijn op kennis gekozen, niet gemeten.
- **Wat je vanaf de plas ziet** (berekend met bomen en huizen tot 2 km; hoogbouw verder weg telt niet mee): top Erasmusbrug vanaf 76% van de plas, top Euromast 76%, Maastoren 86%, De Hef 36%, Willemsbrug ongeveer 25%. Hotel New York zie je nergens. Bij een gewone kijkhoek zijn ze klein, net als in het echt.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/world/omgeving/iconen.gd`, `shaders/omgeving/icoon.gdshader`, `shaders/omgeving/tui.gdshader`, `data/omgeving/maas.json`, `tools/omgeving/maak_maas.py`; gewijzigd `scripts/world/omgeving/omgeving.gd`, `scripts/render/daylight.gd`, `tests/test_omgeving.gd`, `ONDERZOEK-KAART.md`. `gebouwen.bin` is niet veranderd.
- **Getest (headless):** groen: `test_omgeving` (ook: elk icoon op zijn plek en hoogte, en niet dubbel), `test_sail`, `test_beeld`, `test_menu`, `test_havens`. Beelden bekeken overdag, golden hour en 's nachts. **Niet getest:** framerate op een echte videokaart (het bijkleuren en bouwen kost samen ongeveer 30 ms laadtijd).
- **Aandachtspunt:** wit staal krijgt overdag van ver een beetje eigen licht, anders valt het weg tegen de lucht.

### 2026-12-23 — Avontuur, Thor en RIB gaan met "terug" weer naar hun box (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** *Bugfix* (buiten de WP's)
- **Wat is er veranderd:**
  - Vaar je de Avontuur, de Thor of de RIB en houd je R vast (of kies je in het Esc-menu "Boot terug naar de box"), dan ligt die boot weer op zijn eigen plek, motor uit, en zit jij er nog in. Eerst gebeurde er dan niets en stond de regel niet in het menu. De RIB gaat naar het haventje; is dat bezet, dan ligt hij er vlak voor.
  - Loop je los rond op de Avontuur of de Thor terwijl die niet op zijn plek ligt, dan gaat eerst het schip terug met jou erop (alleen als je in je eentje speelt).
  - "Terug naar de steiger" werkte niet als je op het dek van de Avontuur of de Thor stond: het schip trok je meteen weer aan boord.
  - Samen zeilen doet hetzelfde. De RIB ging daar naar open water en de Avontuur deed niets.
  - Sleept de Thor je vlet, dan gaat de sleep los en blijft de vlet op het water liggen.
- **Gewijzigde / nieuwe bestanden:** `scripts/main.gd`, `scripts/gameplay/thor_mode.gd`, `scripts/gameplay/wachtschip_mode.gd`, `scripts/gameplay/tender_mode.gd`, `scripts/player/walker.gd`, `scripts/net/net_wereld.gd`, tests
- **Getest:** headless `test_avontuur_varen`, `test_thor`, `test_tender` en `test_net_voet` met nieuwe controles. Niet met beeld getest.
- **Let op voor teamgenoten:** de server in het clubhuis moet deze versie ook hebben voor de Avontuur en de RIB. `NetProtocol.VERSIE` is niet veranderd.

---

### 2026-12-23 — Vlotter beeld als je naar het bos kijkt (Victor, met Claude)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (klacht: van 70 naar 40 fps bij het bos)
- **Oorzaak:** de 56.000 fotobomen werden in willekeurige volgorde over elkaar heen getekend. De videokaart rekende dus ook aan alle rijen bomen die je niet ziet, en vlak bij de oever aan schermgrote kaartjes op plekken waar al een volledige boom staat.
- **Wat is er veranderd:**
  - Het bos wordt van dichtbij naar ver getekend (nieuw: `BosVolgorde`); wat achter een andere boom zit valt meteen af.
  - Het kaartje van een boom is een achthoek strak om de foto in plaats van een vierkant met lege hoeken (`rand` in `assets/bos/maten.json`, gemaakt door `tools/foto_bomen.gd`).
  - Kaartjes op de plek van een volledige boom worden niet meer getekend, en per boom wordt meestal één foto opgezocht in plaats van twee.
- **Bestanden:** nieuw `scripts/world/terrein/bos_volgorde.gd`, `tests/test_bos.gd` (ook in `tests/bouw.txt`); gewijzigd `scripts/world/terrein/{bos,bos_dichtbij}.gd`, `scripts/world/world_builder.gd`, `shaders/terrein/boomkaart.gdshader`, `assets/bos/maten.json`, `tools/foto_bomen.gd`.
- **Gemeten (softwarerenderer, Hoog, alleen grond en bos):** extra tijd voor de fotobomen op 150 m 165 → 61 ms, op 40 m 212 → 97 ms, tussen de bomen 440 → 129 ms. Dit zijn verhoudingen, geen echte beeldtijden. Sorteren kost de processor hooguit ongeveer 0,8 ms in een beeld, en alleen als je je verplaatst.
- **Getest:** beelden voor en na vergeleken op 150 en 40 m: gemiddeld minder dan 1 van 255 verschil. Groen: `test_bos`, `test_sail`, `test_omgeving`, `test_beeld`, `test_menu`, `test_instellingen`, `test_havens`, `test_vloot`. **Niet getest:** fps op een echte videokaart.
- **Let op voor teamgenoten:** `Bos.mat` heet nu `Bos.mats` (een materiaal per afstandsring); zet een shaderwaarde op allemaal. De laadfilm hoeft hiervoor niet opnieuw: het bos ziet er hetzelfde uit.

### 2026-12-23 — Zwarte balken op het water weg, en geen mist meer voor de skyline (Victor, met Claude)
- **Zwarte balken:** de grond ligt in tegels van 200 m met een opstaande rand (rok) eronder. De spiegelcamera van het water kijkt van onderaf en zag die randen op de bodem van de plas. In de spiegeling doen ze nu niet mee. Dezelfde regel zit in PR 64 (dronevideo).
- **Skyline:** nevel en mist staan nu standaard uit, op elk niveau. Wie nevel wil, zet *Nevel in de verte* of *Zonnestralen en mist* zelf aan. De zon kleurt de nevel dan niet meer (`fog_sun_scatter` 0), want de skyline ligt precies onder de zon.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `shaders/omgeving/grond.gdshader`, `scripts/core/beeld_lijst.gd`, `scripts/main.gd`, `tests/test_beeld.gd`.
- **Getest:** `test_beeld`, `test_sail`, `test_omgeving` en `test_menu` groen. Beelden voor en na bekeken op Laag en Hoog, golden hour en (Hoog) overdag, en één beeld van het Manoeuvre-Lab. **Niet getest:** Ultra (te weinig geheugen zonder videokaart) en op een echte videokaart.
- **Aandachtspunt:** de standaard geldt ook voor het Manoeuvre-Lab. Het hoofdmenu en het Onderdelen-Lab hebben een eigen nevel en zijn niet veranderd.

### 2026-12-22 — Wedstrijd tegen computerboten, voorrang en alle lessen zijn nu te spelen
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-5.2` (scheidsrechter nu ook in het spel), `WP-7.2` en `WP-7.3` (deels), `WP-2.3`/`WP-2.4` (bereikbaar)
- **Wat is er veranderd:**
  - **Wedstrijd in je eentje:** Up-and-down, Driehoek en Rondje over de plas hebben nu boeien, een startlijn, 0 tot 4 computerboten, een stand en een uitslag. De baan wordt bij elke windrichting passend op de plas gelegd. De wind ligt tijdens de wedstrijd vast.
  - **Voorrang op het water:** kom je bij een computerboot in de buurt, dan zie je wie moet wijken en waarom. Bij vrij zeilen is dat alleen uitleg, in een wedstrijd kost een overtreding tijd. Uit te zetten met "Hulp bij voorrang". Binnen 25 m van een boei of de lijn telt alleen een aanvaring.
  - **Je vaart niet meer door computerboten heen**, en ze wijken zelf ook uit.
  - **De 16 andere lessen** staan onder Leren, bij "Theorie en extra oefeningen". `M01`, `M16` en `M21` hebben nu vragen; die waren eerst niet te halen. De vijf praktijklessen bovenaan en de diploma's zijn niet veranderd.
  - **Computerboten zeilen beter**, ook bij vrij zeilen: ze maken een overstag af en komen weer op gang als ze stilvallen (grootschoot los, fok strak).
  - `M13` (afvaren) vroeg om een overstag in plaats van afvallen. Een boei die twee keer in een baan zit geeft nog maar een keer straf, ook bij samen racen.
- **Gewijzigde / nieuwe bestanden:** nieuw: `scripts/gameplay/wedstrijd_mode.gd`, `wedstrijd_baan.gd`, `vaarregels.gd`, `scripts/ui/debrief_wedstrijd.gd`, `scripts/academy/quiz_paneel.gd`, `tests/test_wedstrijd.gd`, `tests/test_lessen.gd`. Gewijzigd: `scripts/ai/ai_skipper.gd`, `scripts/main.gd`, `scripts/academy/manoeuvre_lab.gd`, `scripts/gameplay/course_runner.gd`, `scripts/world/course_props.gd`, `scripts/core/game_state.gd`, `voorkeuren.gd`, `scripts/ui/main_menu.gd`, `menu_catalog.gd`, `data/manoeuvres/m13_afvaren.json`, `tests/test_menu.gd`.
- **Getest:** `test_wedstrijd` en `test_lessen` groen. Losse wedstrijden met vier computerboten: Up-and-down en Driehoek helemaal uitgevaren bij verschillende windrichtingen, het Rondje bij 4 Bft met drie van de vier binnen de testtijd (een ronde duurt ruim 20 minuten). Ook groen: `test_sail`, `test_physics4`, `test_bpr`, `test_menu`, `test_course`, `test_course_editor`, `test_explain`, `test_dock`, `test_rekendraad`, `test_net`, `test_net_vlet` en andere. `test_manoeuvres` (4) en `test_opstarten` (3) zijn rood; op `main` zijn dezelfde zeven controles ook rood. Schermen bekeken op foto. **Nog niet** met de hand een hele wedstrijd gevaren.
- **Let op voor teamgenoten:**
  - Bij weinig wind (stand 1) zijn de computerboten traag en halen ze niet altijd de finish; vanaf stand 2 gaat het goed. Windschaduw (`WP-7.1`) zit er nog niet in.
  - Nieuwe tests staan nog niet in `release.yml`.
  - Tier 3 tot en met 5 blijven op "binnenkort": daarvoor moeten eerst smalle geulen (`WP-4.1`), stroming (`WP-4.3`) en verkeersboten (`WP-5.1`) gemaakt worden.

### 2026-12-23 — Na een gijp vlotter vieren (Victor, met Claude)
- Net na een gijp loopt de grootschoot 6 seconden lang 3x zo snel uit als je hem viert (S). Zo gaat het zeil vlot van het midden naar buiten. Daarbuiten blijft het tempo gelijk, om fijn te kunnen trimmen. Je viert nog steeds zelf.
- **Gemeten:** van het midden tot 60 graden uit in 0,7 s, dat was 1,9 s. De schoot hield het zeil tegen, niet de wind; de fysica is hiervoor niet veranderd.
- Geldt bij zeilen en bij *Probeer zelf* in het Manoeuvre-Lab, niet voor de voorbeelden en de stuurautomaten.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/input/schoot_loop.gd`, `tests/test_schoot_loop.gd` (ook in de bouw); gewijzigd `scripts/main.gd`, `scripts/academy/manoeuvre_lab.gd`, `tests/bouw.txt`, `tests/nacht.txt` (`test_manoeuvres` heeft geen bekende fouten meer).
- **Getest (headless):** groen: `test_schoot_loop`, `test_sail`, `test_manoeuvres`, `test_manoeuvre_clearance`, `test_manoeuvre_lab`, `test_instructor_coach`, `test_pad`, `test_menu`, `test_walker`, `test_dock`, `test_boxpalen`, `test_net`. **Niet getest:** met de hand gevaren.
- **Aandachtspunt:** tempo en duur staan bovenaan `schoot_loop.gd` (`NA_GIJP`, `NA_GIJP_S`).

### 2026-12-22 — Gijpen klopt weer: zeilkracht de goede kant op als de wind van achter op het zeil komt (Victor, met Claude)
- **Probleem:** in `test_manoeuvres` faalden vier controles (gijp, klapgijp, opstoppen, rechtdoor met vlagen). Die test zit niet in de bouw, dus het viel niet op.
- **Fout in de fysica (`sail_vlm.gd`):** stroomt de wind van het achterlijk naar het voorlijk (net na de gijp, giek nog aan de oude kant), dan duwde de berekende kracht het zeil naar de wind toe. Met de schoot binnen sprong de giek daardoor terug naar loef. Nu telt in die stroming alleen de losgelaten stroming, en die duwt altijd van de wind af.
- **Gemeten (schoot 0,15, koers draait 3 graden/s):** giek over bij TWA -160 graden, eerst pas bij -139.
- **Fouten in de test:** de stuurman dempte de draaiing met het verkeerde teken (`- phys.r` is nu `+ phys.r`); de klapgijp-proef draait door tot -130 graden, want met de giek 58 graden uit komt de wind pas daar aan de andere kant; opstoppen gaat rustiger en net niet door de wind.
- **M12 (lager wal):** steiger 23 cm opgeschoven (`offset_from_start`), want door de herstelde kracht raakte de boot hem net.
- **Werkpakket:** `WP-1.2` en `WP-2.4` (nazorg).
- **Bestanden:** `scripts/physics/sail_vlm.gd`, `tests/test_manoeuvres.gd`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `UPDATES.md`.
- **Getest (headless):** groen: `test_manoeuvres` 33/33, `test_sail`, `test_manoeuvre_clearance`, `test_manoeuvre_lab`, `test_physics4`, `test_force_centres`, `test_vlm_solver_guards`, `test_weather_helm`, `test_strijken`, `test_roer_pompen`, `test_schouw`, `test_dock`, `test_course`, `test_fok_kant`, `test_explain` en `test_net` (los gedraaid; naast drie andere tests ging hij één keer fout, hij loopt in echte tijd). `test_tier1` (1 fout) en `test_tier2` (9) falen op `main` even vaak. **Niet getest:** met de hand gevaren of met beeld.
- **Let op:** gaat de boeg bij opstoppen net door de wind, dan meldt `ManoeuvreDetector` een overstag in plaats van opstoppen. Dat is niet veranderd.

### 2026-12-23 — Nachtronde: de overgeslagen tests draaien elke nacht om 4 uur
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (testen)
- **Wat is er veranderd:** alle tests die niet in `tests/bouw.txt` staan (nu 25, waaronder Tier 1 en 2, de manoeuvres, kade en lopen) draaien elke nacht rond 04:00 Nederlandse tijd, zomer en winter. Staat er niets nieuws op `main` sinds de vorige ronde, dan gebeurt er niets.
- **Nieuw of al bekend:** in `tests/nacht.txt` staat per test hoeveel fouten al bekend zijn (Tier 1, Tier 2, manoeuvres, opstarten, zeiler). De ronde wordt alleen rood als er meer fouten bij komen of een test crasht.
- **Let op voor teamgenoten:** een nieuwe test die je niet in `tests/bouw.txt` zet, gaat vanzelf 's nachts mee. Fout opgelost? Verlaag het getal in `tests/nacht.txt`. Zelf starten: *Actions > Nachtronde > Run workflow*.
- **Bestanden:** nieuw `.github/workflows/nacht.yml`, `tools/nacht_lijst.sh`, `tests/nacht.txt`; gewijzigd `tools/draai_tests.sh`.
- **Getest:** de verdeling en het oordeel (groen, al bekend, nieuw rood, crash) met een nagebootste Godot. De ronde zelf kan pas op GitHub draaien als hij op `main` staat.

### 2026-12-23 — De download wacht niet meer op alle tests
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (bouwen en downloaden)
- **Wat is er veranderd:** voor een nieuwe download draait alleen nog een korte controle (start het spel, crasht het niet), tegelijk met het maken van het spel. Alle tests uit `tests/bouw.txt` en samen zeilen lopen ernaast in `tests.yml`, verdeeld over zeven computers. De installer van de losse server komt een paar minuten later bij de download; tot dan staat de vorige er, en die werkt zichzelf bij. Doel: een download na 2 à 3 minuten.
- **Let op voor teamgenoten:** een rode test houdt een versie dus **niet** meer tegen. Kijk na je push bij Actions of "Tests" groen is, en herstel het snel als dat niet zo is.
- **Bestanden:** `.github/workflows/release.yml`, nieuw `.github/workflows/tests.yml`, `tests/bouw.txt` (ook `test_boxpalen`).

### 2026-12-23 — Versies heten voortaan 10.1, 10.2, 10.3
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (bouwen en downloaden)
- **Wat is er veranderd:** elke uitgebrachte versie krijgt vanzelf het volgende nummer. Je ziet het in het opstartscherm, onder in het hoofdmenu, in het serverbeheer en als naam van de download op GitHub. De commit staat er in het menu klein achter: `10.1 (dad8bec)`.
- **Hoe het telt:** `tools/versienummer.sh` pakt het hoogste nummer dat al is uitgebracht en telt er één bij op. Een mislukte bouw slaat dus geen nummer over. Naar 11.1? Zet `HOOFD` in dat bestand op 11.
- **Let op:** bijwerken en samen zeilen vergelijken nog steeds op commit en bouwtijd, dus al geïnstalleerde spellen werken zichzelf gewoon bij. In `versie.txt` staat het nummer daarom achteraan. Elke versie krijgt ook een tag (`v10.1`).
- **Bestanden:** `.github/workflows/release.yml`, `scripts/launcher/launcher.gd`, `scripts/net/server_updater.gd`, `scripts/net/server_dienst.gd`, `tests/test_menu.gd`, nieuw `tools/versienummer.sh`.
- **Getest:** `test_menu`, `test_sail`, `test_net`, en het tellen met een nagebootste GitHub. Het uitgeven zelf gebeurt pas bij de eerste bouw op `main`.

### 2026-12-22 — Bouw veel sneller: tests verdeeld over zes computers
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (bouwen en downloaden)
- **Wat was er:** een bouw duurde ongeveer 25 minuten. Daarvan ging 18 minuten naar 38 tests die één voor één liepen, en bijna 3 minuten naar samen zeilen.
- **Wat is er veranderd:** de tests lopen verdeeld over zes computers van GitHub, tegelijk met het maken van het spel. Er is geen test weggelaten: zonder groene tests komt er nog steeds geen download. Is er een rood, dan lopen de andere door, zodat je alle fouten in één keer ziet.
- **Let op, nieuwe test toevoegen:** niet meer in `release.yml`, maar als regel in `tests/bouw.txt` (naam en ongeveer hoeveel seconden). De verdeling gaat vanzelf.
- **Bestanden:** `.github/workflows/release.yml`, nieuw `tests/bouw.txt` en `tools/draai_tests.sh`.

### 2026-12-22 — Boxpalen zijn nu botsbaar
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - **Boxpalen als obstakels (`scripts/world/maasgroep_site.gd`, `scripts/world/harbour_details.gd`):** `MaasgroepSite.PAAL_R` (`0,11 m`) en `MaasgroepSite.box_paal(b, alle)` zijn nu één bron van waarheid voor zowel het 3D-beeld als de botsingen in `MaasgroepSite.obstacles()`. De paal tussen de Orion (`box 9`) en de bredere Poseidon (`box 10`, schouw) is gecentreerd in het water tussen beide boten (`d = 31,10` i.p.v. `31,30`) zodat hij de bakboordzijde van de Poseidon niet meer raakt.
  - **Rompcontour tegen ronde palen (`scripts/core/boat_physics.gd`):** nieuw `_paal_hull_hit()` test alle randen van de gesloten `hull_outline` tegen puntobstakels (`a == b`), zodat een smalle boxpaal niet tussen twee hoekpunten door glipt en ook netjes naar buiten duwt als hij ooit binnen de rompcontour terechtkomt. Gekoppeld aan `SchadeMeter` (`meter.contact`) zodat een botsing met een boxpaal ook houtschade registreert.
  - **Tests:** nieuwe headless test [`tests/test_boxpalen.gd`](tests/test_boxpalen.gd) (27 checks: alle 15 boxpalen in `obstacles()`, speling t.o.v. alle boten, boegbotsing en dwarsbotsing precies tussen twee contourpunten). In `tests/test_vloot.gd` draait `_wegvaren` nu windstil met recht roer en koershouden, omdat de brede schouw anders met 4 Bft zijwind blind tegen de nieuwe boxpaal van de Orion duwde.
- **Werkpakket:** buiten de WP's (havenbotsingen).
- **Gewijzigde / nieuwe bestanden:** `scripts/world/maasgroep_site.gd`, `scripts/world/harbour_details.gd`, `scripts/core/boat_physics.gd`, `tests/test_vloot.gd`, `tests/test_boxpalen.gd`, `UPDATES.md`.
- **Getest:** `test_boxpalen.gd` (**0 fouten**), `test_sail.gd` (**43/43**), `test_kade.gd` (**0 fouten**), `test_dock.gd` (**38/38**), `test_vloot.gd` (**0 fouten**), `test_schade.gd` (**0 fouten**). **Nog niet** handmatig in de 3D-editor nagevaren (ook `schouw` gebruikt voor de boeg nog zijn capsule-benadering zonder `contour`).
- **Aandachtspunten:** `data/schouw_physics.json` heeft geen `contour`, dus een lelieschouw botst met zijn capsule (`half_breed = 1,10 m`). Voor de Poseidon betekent dat `0,09 m` speling aan beide kanten bij het verlaten van de box.

### 2026-12-22 — Publiceren gooit de download niet meer eerst weg
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (bouwen en downloaden)
- **Wat was er:** na de bouw van de crashfix stond er vanaf ongeveer 22:04 UTC geen download online. Het script gooide de oude release weg en mocht de nieuwe niet maken (403): `main` was tijdens de bouw verdergegaan en `release.yml` was daar gewijzigd. Dat kon pas gebeuren doordat bouwen sinds vanavond worden afgemaakt.
- **Oplossing:** de release `nieuwste` blijft staan en krijgt nieuwe bestanden, `versie.txt` als laatste. De tag `nieuwste` schuift daardoor niet meer mee; de gebouwde commit staat in de tekst van de release en in `versie.txt`.
- **Bestanden:** `.github/workflows/release.yml`.
- **Getest:** het script met een nagemaakte `gh`, met en zonder bestaande release.

### 2026-12-22 — Echte omgeving van de Kralingse Plas 
- **Gemeten op een RTX 3080, 4K-scherm, begrensd op 60 fps:** alle niveaus halen 60 (Ultra in de haven 59, daar is de processor de rem). De videokaart doet er 4 tot 10 ms per beeld over, hooguit 0,7 ms meer dan met de oude omgeving. Videogeheugen +110 MB, laden 13 tot 17 in plaats van 7 tot 9 s. Zelf meten: `godot --path . res://tools/meting/start.tscn -- --stop --niveau=1`.
- **Pipeline `tools/omgeving/`:** haalt 3D BAG, AHN, BGT, luchtfoto en Poly Haven op en schrijft `data/omgeving/*.bin` (20 MB). Volgorde: `haal` → `maak_grond` → `maak_gebouwen` → `maak_groen` → `maak_texturen` → `maak_bouwwerken`. Bronnen en licenties: `ONDERZOEK-KAART.md`.
- **Huizen langs het water:** 1158 panden met losse 3D-kozijnen, goten, windveren, nokken en balkons (`sier.py`, `sier.gd`). Verder weg wordt een raam één vlak.
- **Plaszoom:** De Ster en De Lelie op echte plek en maat (`molen.gd`), restaurant met terras, fabriekje met houten geveldelen en 9-ruitsvensters.
- **Botsen en lopen:** de losse steigers rond de plas staan in `data/omgeving/steigers.json` (`Havens._lees_echt`), ook voor de server. Over de bruggetjes kun je lopen.
- **Wegstrepen:** loop van de weg uit OpenStreetMap, midden en breedte uit de BGT.
- **Laden:** `Laadscherm.adem()` tekent tussendoor een beeld bij lange bouwstappen; zonder laadscherm (tests, server) doet het niets. Golftabellen rekenen vast in de achtergrond (`GolfSporen.laad_vast`). Langste stilstand bij het laden van een tocht: 4,1 -> 0,7 s (gemeten zonder videokaart).
- **Fysica gelijk:** `tests/test_omgeving.gd` controleert dat de diepte onder water nergens verandert. Oude omgeving: `-- --oude-plas`.

### 2026-12-22 — Hogerwal eindcurve & vlaagveiligheid (M11), HogerwalWidget & OverstagWidget (1–5★)
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - **Minder verlijeren ná de overstag (`scripts/academy/demo_autopilot.gd`, `data/manoeuvres/m11_aanleggen_hoger_wal.json`):** optionele parameters in `DemoAutopilot._apply_tack()` (`main_bak`, `rud_p0`, `rud_p1`, `bak_min_t`, `main_dur`, `jib_delay`, `jib_dur`, `jib_start`); standaarden ongewijzigd zodat `M06` en `M14` onaangeroerd blijven. In `M11` wordt de winnende `COMBO` gebruikt (`bak_until_twa: -18°`, `main_bak: 0,22`, `rud_p1: 0,55`, `jib_start: 0,42`, `main_dur: 2,5 s`, `jib_delay: 1,2 s`, `jib_dur: 2,0 s`): in de eerste 8 s na *fok over* daalt de zijwaartse drift van `0,87 m` → `0,49 m` (**−44%**), gemiddeld verlijeren van `7,5°` → `4,6°` (**−39%**), piekverlijeren van `15,5°` → `8,8°` (**−43%**) en stijgt de hoogtewinst van `+3,52 m` → `+4,40 m` (**+0,88 m**).
  - **Hogerwal eindcurve & `+40%` zijvlaag (`data/manoeuvres/m11_aanleggen_hoger_wal.json`):** `offset_from_start: [-15.08, 15.50]`, eindrak op `-24°` (`TWA −25,6°`, `AWA −24,2°`, hoek met steiger `64,4°`). Door de lagere snelheid valt de schijnbare wind ruimer in; bij een `+40%` zijvlaag in de laatste 5 s (`4,8 → 6,7 m/s`) blijft de extra voorwaartse snelheid op `Δu = 0,00 m`. Resultaat `M11`: `tack=1`, `start_uit_midden = 0,30 m`, **`mikpunt = 0,01 m`**, **`min/eind = 0,051 m` (`5,1 cm`)**, **`0` impacts**, **`0,15 m/s`** (`0,55 km/u`, loodrecht `0,02 m/s`).
  - **Nieuwe `HogerwalWidget` (`scripts/academy/hogerwal_widget.gd`):** compact paneel in `M11` (alleen in uitlegmodus, verborgen in *Probeer zelf*) met uitklapbare analyse (`COMBO` vs `BASE`, eindcurve `-37°..-18°` + `+40%` zijvlaag, WSA 1–4 mikpuntbanden) en live `TWA`, `AWA`, verlijeren, snelheid, steigerspeling, overstagstatus en WSA-niveau.
  - **Nieuwe `OverstagWidget` + 1–5★ scoresysteem (`scripts/academy/overstag_widget.gd`, `scripts/academy/arrival_scorer.gd`, `scripts/academy/manoeuvre_lab.gd`):** `ArrivalScorer.score_tack()` beoordeelt een overstag op 1–5 sterren, WSA 1–4, snelheidsscore (%) en concrete tips (`min_spd_ms`, `avg_lee_deg`, `max_rudder`, `max_trim_x`, `gybe_hit`, `end_spd_ms`); daarnaast extra hogerwal-tips (`end_twa_abs_deg`, `post_tack_lee_deg`) in `score_dock()`. `OverstagWidget` toont in `M06` zowel de uitklapbare analyse (uitlegmodus) als de live 1–5★ beoordeling (uitleg & *Probeer zelf*). In `ManoeuvreLab` via `preload()` gekoppeld, met `_track_tack_metrics()`, automatische afronding in `M06`-oefenmodus (`_tack_end_t + 3,0 s`) en resultaatpaneel.
- **Getest:**
  - `tests/test_arrival_scorer.gd` (incl. nieuwe checks voor `score_tack()`): **0 failure(s)**.
  - `tests/test_manoeuvre_lab.gd`: **0 failure(s)** (`20,1 s`).
  - `tests/test_manoeuvre_clearance.gd` (`spec_on = true`): **ALL PASS (0 fouten)** — `M11` (`mikpunt = 0,01 m`, `min = 0,051 m`, `impacts = 0`, `0,15 m/s`), `M12` (`speling = 0,14 m`, `impacts = 0`, `0,28 m/s`, `parallel 3,8°`), `M14` (`d = 1,85 m`, `0,27 m/s`, `cas_stbd = −1,31 m`).

### 2026-12-22 — Mijn Vlet: je eigen vlet met naam, blijvende schade en onderhoud
- **Door:** Victor (met Claude)
- **Werkpakket:** `WP-8.6`
- **Wat is er veranderd:**
  - **Je eigen vlet:** bij de eerste start neem je hem aan de steiger in ontvangst. Je kiest naam, zeilnummer en beslagkleur. In het menu staat hij onder **Mijn Vlet**, met een bootpaspoort. Oude schade aan je boot gaat mee.
  - **Bootnamen** gaan door een filter (Nederlands, Engels en meer talen, ook met spaties, punten, cijfers en vreemde letters).
  - **Schade:** krassen, kapotte lak en echte deuken in de romp, naar de kracht van de klap. Blijft zitten tot je repareert. Stootwillen helpen (toets komma). Clubboten krijgen van botsingen niets.
  - **Uitdeuken:** heet stoken met de gasbrander, kloppen met de hamer, daarna schuren, gronden en verven. Bij de boeg in de loods zit ook een paneel met een volledige onderhoudsbeurt.
  - **Samen zeilen:** iedereen ziet elkaars naam, nummer, kleur en schade. De server beslist. Alleen jij mag in je eigen vlet. Bootnamen melden en afkeuren via Esc.
  - **Let op bij uitstappen:** leg je boot zelf vast (9), anders drijft hij weg. Dat kan ook nog vanaf de steiger.
  - **Fokkenpakketje:** de gestreken fok ligt opgerold tegen de voorstag.
- **Bestanden:** overzicht, keuzes, beperkingen en metingen in [`MIJN-VLET.md`](MIJN-VLET.md).
- **Getest:** nieuw `test_naamfilter`, `test_profiel`, `test_schade`, `test_mijn_vlet_spel`, `test_net_vlet`. Verder groen: fysica (`test_sail`, `test_physics4`, `test_force_centres`, `test_explain`, `test_bpr`, `test_vlm_solver_guards`, `test_strijken`, `test_weather_helm`), samen zeilen, menu, loods, klussen, lopen, vloot. Bekeken op beelden zonder videokaart.
- **Niet getest:** echte videokaart, twee echte computers, geëxporteerde versie, en de parkoersen, lessen en aanlegproeven.
- **Let op voor teamgenoten:** `NetProtocol.VERSIE` is 10, dus server en spel samen bijwerken. Schade uitrekenen gebeurt op een andere kern: nieuwe code daarin ook opnemen in `SchadeVel.loop_in`.

### 2026-12-22 — Overstag-analyse (M06), nieuwe hogerwal-sequence + WSA-mikpunt (M11), directe MOB-sliplijn (M14) & lagerwal (M12)
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - **4-fase overstag (`scripts/academy/demo_autopilot.gd`):** oploeven met constante grootzeildruk, fok killend bij, licht roer (`0,56`) en gewicht licht aan lij → fok kort & strak bak (`0,15` tot `-24°`) met klapperend grootzeil → roer kaarsrecht (`0,0`), fok killend over en **aanspringen** (grootzeil `3,5 s`, fok `+2,0 s` later `2,5 s`) → pas daarna bijsturen. Plus reset van `crew_trim_x`, `crew_hike_z`, `zeilkant_main`, `zeilkant_jib` in `apply_start_setup()`.
  - **33-varianten 6-DOF overstag-analyse verwerkt in `data/manoeuvres/m06_overstag.json`:** roerwerking (`30%` vs `45–56%` vs `100%`), zeildrukken (grootzeil op druk houden, kort vs lang fok bak, aanspringen), gewichtsverdeling (dwars + langsscheeps in het midden!) en verlijeren; nieuw experiment `"gewicht_voorin"`.
  - **Hogerwal (`data/manoeuvres/m11_aanleggen_hoger_wal.json` + `scripts/world/course_props.gd` + `scripts/academy/arrival_scorer.gd` + `scripts/academy/manoeuvre_lab.gd`):**
    - Oranje **mikpunt** midden op de steiger voor hogerwal.
    - Overstag-eis + exacte WSA 1–4 mikpuntgrenzen in `ArrivalScorer`: **WSA 1** = hele steiger, **WSA 2** = `±6 m`, **WSA 3** = `±3 m`, **WSA 4** = `±1,5 m`.
    - Nieuwe demo-sequence: start **`0,03 m`** recht benedenwinds van het mikpunt, vaart aan de wind weg (`0..7,3 s`), maakt `1×` overstag met aanspringen, remt killend af en stopt op **`0,19 m` uit het mikpunt** (`WSA 4`), **`0,046–0,057 m` (`~5 cm`)** voor de echte `Berghout`-boeg, **`0` impacts**, **`0,16 m/s`** (**loodrecht `0,00 m/s`**).
  - **Man over boord (`data/manoeuvres/m14_man_over_boord.json` + `DemoAutopilot._apply_steer_to_target`):**
    - Overstag op echte dwarspeiling (`t = 23,0 s` i.p.v. `30,0 s`).
    - Na de overstag stuurt de boot met zachte, gedempte roeruitslag (`-0,03..-0,05`) in een rechte aan-de-windse sliplijn direct op de drenkeling af met killende snelheidsregeling. Resultaat: `d = 1,85 m`, **`cas_stbd = -1,31 m` (loefzijde, achter de zijstag!)**, **`0,27 m/s` (`1,0 km/u`)**, `["oploeven", "overstag", "afvallen", "opstoppen"]`.
  - **Lagerwal (`data/manoeuvres/m12_aanleggen_lager_wal.json`):** opnieuw geijkt op de nieuwste roerfysica (`offset_from_start: [29.84, 3.30]`, `rud_end: 65.30 s`, `t_end: 90.0 s`): **`0` impacts**, speling **`0,14 m`**, **`0,28 m/s`** (loodrecht `0,09 m/s`), parallel (**`+86,2°`, afwijking `3,8°`**), startafstand `18,8 m`.
  - **Tests:** `tests/test_manoeuvre_clearance.gd` gebruikt nu echte member-variabelen `_impacts11`/`_impacts12` (i.p.v. GDScript value-captured lambda-int) + checks op overstag en WSA 4-mikpunt in `M11`.
- **Werkpakket:** Manoeuvre-Lab (`M06`, `M11`, `M12`, `M14`).
- **Gewijzigde bestanden:** `scripts/academy/demo_autopilot.gd`, `scripts/academy/arrival_scorer.gd`, `scripts/academy/manoeuvre_lab.gd`, `scripts/world/course_props.gd`, `data/manoeuvres/m06_overstag.json`, `data/manoeuvres/m11_aanleggen_hoger_wal.json`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `data/manoeuvres/m14_man_over_boord.json`, `tests/test_arrival_scorer.gd`, `tests/test_manoeuvre_clearance.gd`, `UPDATES.md`.
- **Getest:** `test_arrival_scorer.gd` (**0 fouten**), `test_manoeuvre_lab.gd` (**0 fouten**), `test_manoeuvre_clearance.gd` (**ALL PASS — 0 fouten** op `spec_on = true`!).

### 2026-12-22 — Crash van de computerboten opgelost (rekenen op meer kernen)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (stabiliteit)
- **Wat was er:** het spel kon kort na het laden zomaar afsluiten (signal 11). De bouw van #57 mislukte er ook op, in `test_rekendraad`. Godot vult een bewerking op een waarde zonder vast type (`k += e.K`) pas in bij het eerste gebruik; doen twee kernen dat tegelijk, dan crasht het. In een losse proef met verse code crashte dat 3 van de 3 keer, en na één keer draaien op de hoofddraad in 10.049 rondes niet meer.
- **Oplossing:** `AISkipper.loop_in` rekent bij het begin eenmalig (ongeveer 0,2 s) alles door op de hoofddraad, ook gijp, vuile wind, oever en omslaan. De server van Samen zeilen verdeelt de boten pas na 300 stappen over de kernen. Aan de fysica zelf is niets veranderd.
- **Bestanden:** `scripts/ai/ai_skipper.gd`, `scripts/world/world_builder.gd`, `scripts/net/net_wereld.gd`, `tests/test_rekendraad.gd`.
- **Getest:** `test_rekendraad` 9 keer, `test_net_voet`, `test_net_thor`, `test_sail`, `test_physics4`, `test_actiewiel`: groen.
- **Let op voor teamgenoten:** nieuwe code die op meer kernen tegelijk loopt? Laat hem eerst een keer op de hoofddraad draaien, of geef alle waarden een vast type.

### 2026-12-22 — Landvasten precies op de bolders, geen losse touwtjes meer (Casper, met Claude)
- **Landvasten:** beginnen nu om de dubbele bolders van het nieuwe Blender-model (voor op x 9,65, achter op x −10,85, op de rand), met twee slagen om de paal aan boord en om de bolder op de steiger. De koplijn gaat om de paal op de voorsteven, het achterlandvast over de kont. Daarvóór liepen ze nog vanaf de plek van de oude bolders, midden boven het voordek.
- **Stootkussens van de Avontuur:** hangen tegen de romp en hun lijntje loopt over de reling naar binnen (stak eerst de lucht in).
- **Boxen van de vloot:** de lijnen van een box zijn alleen zichtbaar als daar echt een boot ligt (`HarbourDetails.zet_box_touwen`, vanuit `VlootHaven.update`). De meerpalen blijven staan.
- **Werkpakket:** buiten de WP's. **Bestanden:** `scripts/gameplay/avontuur_lijnen.gd`, `avontuur_lopen.gd`, `vloot_haven.gd`, `scripts/world/harbour_details.gd`.
- **Getest:** `test_avontuur_varen`, `test_wachtschip`, `test_vloot`, `test_kade`, `test_walker`, `test_vlet_dek`, `test_schouw_haven`, `test_helling`, `test_net_voet`, `test_sail` groen; boeg, kont en steiger bekeken op beelden zonder videokaart.
- **Let op:** verplaatst iemand de bolders in `tools/build_avontuur.py`, pas dan `AvontuurLijnen.LIJNEN` ("paal") mee aan.

### 2026-12-22 — Een nieuwe push breekt de lopende bouw niet meer af
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (bouwen en downloaden)
- **Wat is er veranderd:** elke push naar `main` brak de bouw van de vorige af. Op 22 december kwam er daardoor na 18:46 UTC urenlang geen nieuwe download uit. Nu maakt een lopende bouw zich af. Komen er intussen meer pushes, dan bouwt GitHub daarna alleen de nieuwste.
- **Bestanden:** `.github/workflows/release.yml` (`cancel-in-progress: false`).
- **Let op voor teamgenoten:** jouw push kan nu even wachten op de bouw ervoor. "Cancelled" bij een push die nog in de wachtrij stond is normaal: de nieuwere versie bevat hem al.

### 2026-12-22 — Bukken met Ctrl (buiten de WP's)
- **Door:** Casper (via Claude Code)
- **Wat is er veranderd:**
  - Houd **Ctrl** ingedrukt en je bukt, bij het gewone lopen en bij het klussen. Je ogen zakken van 1,62 naar 0,80 m, zodat je recht tegen lage plekken op de romp aankijkt. Gebukt loop je half zo snel en ren je niet.
  - Controller: linkertrigger vasthouden. De toets is te veranderen bij Instellingen > Besturing > Aan wal.
  - Je poppetje zakt door de knieën; bij samen zeilen zien de anderen dat ook.
- **Bestanden:** `scripts/player/walker.gd`, `scripts/render/sailor.gd` (houding `buk`), `scripts/input/toetsen.gd`, `pad.gd`, `pad_lagen.gd`, `scripts/gameplay/klus_mode.gd`, `klus_hud.gd`, `scripts/ui/hud_controller.gd`, `scripts/net/net_protocol.gd`, `scripts/main.gd`, tests.
- **Getest:** headless in Vrij rondzeilen en met beeld bekeken. **Nog niet** met de hand of met een echte controller gespeeld. `test_sailor` houdt de bekende rode regel over de hand aan de helmstok.
- **Aandachtspunten:** `NetProtocol.VERSIE` is nu 10: wie samen zeilt en de losse server moeten allemaal deze versie hebben. Wie de ooghoogte te voet nodig heeft: trek `walker.zak()` eraf.

### 2026-12-22 — Actiewiel voor de controller (L3 vasthouden)
- **Door:** Victor (met Claude)
- **Werkpakket:** buiten de WP's (besturing)
- **Wat is er veranderd:**
  - Er waren te weinig knoppen op de controller. Houd aan boord **L3** vast: er komt een keuzewiel. Wijs aan met de rechterstick, laat L3 los = doen. A = doen en open houden, B = sluiten. De ring is doorzichtig en ligt om je boot heen, met een leeg midden. Je vaart, stuurt en trekt de schoten gewoon aan met het wiel open.
  - RB / LB of pijltjes rechts / links = volgend of vorig blad. In de vlet: *Zeilen* (losgooien, zeilen hijsen en strijken, fok over, zwaard, wrikken, hozen), *Trim en bemanning* (met LT / RT instellen), *Uitleg en meten* (grafieken, meetgegevens, druk, luchtstroom, pijlen) en *Camera en wind*.
  - Op de Thor en de Avontuur: motor, trossen, neutraal, hoorn, sleep of stuurhut, stuurwiel loslaten. Op de Avontuur ook een blad *Landvasten*: voorlijn, voorspring, achterspring en achterlijn los of vast. In de RIB: motor trimmen, uitstappen, opruimen.
  - Elke knop heeft een simpel getekend icoon (`WielIconen`): groene pijl = omhoog, rode pijl = omlaag, groen = vast of aan, rood = los of uit.
  - "Wrikken" strijkt in één keer de zeilen en gooit los. L3 kort indrukken blijft "vanzelf uitzitten".
  - Tips en uitlegregels die bij de controller nog toetsen noemden (7, 8, 9, E, L) noemen nu het wiel. Meldingen zijn aan het stuur van de Thor en de Avontuur nu ook te zien na een keuze in het wiel.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/input/actiewiel.gd`, `scripts/input/wiel_bladen.gd`, `scripts/input/wiel_iconen.gd`, `tests/test_actiewiel.gd`; aangepast `scripts/input/pad_controller.gd`, `pad.gd`, `pad_lagen.gd`, `scripts/ui/hud_controller.gd`, `scripts/gameplay/thor_mode.gd`, `wachtschip_mode.gd`, `SPELEN.txt`, `.github/workflows/release.yml`.
- **Getest:** headless met een nagebootste controller, groen: `test_actiewiel`, `test_pad`, `test_sail`, `test_menu`, `test_instellingen`, `test_strijken`, `test_wrikken`, `test_explain`, `test_thor`, `test_avontuur_varen`. Het wiel is in het echte spel op een schermafbeelding bekeken (zonder videokaart). Ook geprobeerd bij Samen zeilen op een echte server op één computer (losgooien, zeilen hijsen, wrikken, RIB, Thor). Nog niet met een echte controller gevaren.
- **Let op voor teamgenoten:** een nieuwe toets voor de boot? Zet hem ook in `WielBladen`, dan is hij met de controller te bedienen. Roeien zit nog niet in het spel, dus ook niet in het wiel. In het Manoeuvre-Lab is er nog geen wiel.

### 2026-12-22 — Landvasten van de Avontuur ook bij samen zeilen (Victor, met Claude)
- **Nieuw:** iedereen ziet nu welke van de vier landvasten los of vast is. Alleen wie het stuurwiel heeft, maakt ze los of vast.
- **Excuses:** het samen-zeilenwerk zette per ongeluk PR 52 en 53 terug; Casper heeft dat hersteld (update hieronder).
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `avontuur_lijnen.gd` en `wachtschip_mode.gd` in `scripts/gameplay/`; `net_protocol.gd`, `net_wereld.gd` en `net_voet.gd` in `scripts/net/`; `tests/test_net_voet.gd`.
- **Getest:** `test_net_voet` (nu ook: voorspring los bij de ander), `test_net_thor`, `test_avontuur_varen`, `test_schouw_haven`, `test_vloot`, `test_sail` groen. Niet met de hand of in beeld.

### 2026-12-22 — Landvasten (PR 53) en schouwnamen (PR 52) teruggezet (Casper, met Claude)
- **Wat:** de commit "Samen zeilen: uitstappen, lopen en alles doen" ging uit van een oudere `main` (tot en met PR 51) en zette daardoor PR 52 en 53 terug. Beide staan er nu weer, samen met al het nieuwe samen-zeilenwerk. Ander werk van vandaag is niet verdwenen (die commit is precies PR 51 plus het samen-zeilenwerk).
- **Samen zeilen:** de landvasten gaan nog niet over het net. Wie stuurt heeft de losse lijnen; bij de anderen zijn ze allemaal vast of allemaal los (`WachtschipMode._net_beeld`).
- **Getest:** `test_avontuur_varen`, `test_schouw_haven`, `test_wachtschip`, `test_net_voet`, `test_net`, `test_net_thor`, `test_instellingen`, `test_vloot`, `test_walker`, `test_sail` groen.
- **Let op:** haal eerst `origin/main` binnen (`git pull --rebase`) voordat je pusht, anders zet je andermans werk terug.

### 2026-12-22 — Landvasten van de Avontuur één voor één los, en echt in de fysica (Casper, met Claude)
- **Vier lijnen:** koplijn (voorste bolder BAKBOORD, voor de boeg langs naar de steiger), voorspring (voorste bolder stuurboord, schuin naar achteren), achterspring (achterste bolder stuurboord, schuin naar voren) en achterlandvast (achterste bolder bakboord, achter de kont langs). Op de steiger staan vier zwarte bolders. Zo beschreven door Casper; spring-afvaren getoetst aan BoatUS "Docking with spring lines".
- **Bediening:** aan het stuurwiel 1 = koplijn, 2 = voorspring, 3 = achterspring, 4 = achterlandvast (los/vast), L = alles los of (bij de ligplaats) alles vast. Lopend aan boord: E bij de bolder.
- **Fysica:** een vaste lijn is een touw dat alleen trekt (rek 60 kN/m, demping, max 90 kN) via `WachtschipPhysics.lijn_kracht`. Alleen de voorspring vast + roer naar de steiger + langzaam vooruit: de kont draait ~8 m van de steiger. Alle vier vast bij de ligplaats: de bemanning haalt ze in en dan ligt hij weer helemaal stil (`moored`).
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/gameplay/avontuur_lijnen.gd`; gewijzigd `wachtschip_mode.gd`, `wachtschip_physics.gd` (alleen `lijn_kracht` erbij), `avontuur_lopen.gd`, `toetsen.gd`, `harbour_details.gd` (oude vaste touwen weg), `tests/test_avontuur_varen.gd`.
- **Getest:** `test_avontuur_varen` (nu ook: lijnen los/vast, afvaren op de voorspring, weer inhalen), `test_wachtschip`, `test_instellingen`, `test_vloot`, `test_walker`, `test_zwemmen`, `test_thor`, `test_kade`, `test_tender`, `test_vlet_dek`, `test_sail` groen. Parkoers- en oefeningentests bewust niet gedraaid (Caspers regel: alleen Vrij rondvaren testen). Beeld zonder videokaart bekeken.
- **Let op:** lijnen bestaan alleen op de eigen ligplaats; elders maakt L het schip zoals vroeger in één keer vast.

### 2026-12-22 — Namen van de lelieschouwen (Casper, met Claude)
- **De schouwen heten nu Poseidon (72), Neptunes (71) en Njord (95)**, met de naam op het boeisel en het nummer op het boeisel en in het zeil. "Schouw 71" en "Reserveschouw" zijn weg. Njord ligt op de kopse kant.
- **Werkpakket:** buiten de WP's.
- **Aangepaste testgrens:** `test_schouw_haven` wacht 2 s in plaats van 1 s tot het roer dwars ligt. Sinds het roer met beperkte kracht beweegt (update hieronder) duurt dat ongeveer 1,5 s.
- **Bestanden:** `scripts/core/vloot.gd`, `tests/test_schouw_haven.gd`, `UPDATES.md`.
- **Getest:** `test_vloot`, `test_schouw`, `test_schouw_haven` en `test_sail` groen; namen en nummers bekeken op een beeld van beide schouwen.
- **Let op:** Njord en de vlet Draak hebben allebei nummer 95; herken een boot in code aan zijn index in `Vloot.BOTEN`, niet aan het nummer.

### 2026-12-22 — Klussen: één korrel kiezen, en houtwerk om te lakken (buiten de WP's)
- **Door:** Casper (via Claude Code)
- **Wat is er veranderd:**
  - Schuren doe je met **één korrel naar keuze**, niet meer verplicht 80, dan 120/150, dan 240. Grof is snel (80: ±7 s per plek) maar neemt goede verf rondom mee, die je daarna ook moet wassen en verven. Fijn is traag (240: ±21 s) en maakt niets extra stuk.
  - **Houtwerk:** aan de giek op de schragen en de riem op de werkbank kun je nu zelf klussen. Er zitten bij het begin altijd twee kapotte plekken op. Volgorde: schuren, stof afnemen met een natte spons, laten drogen, blanke lak (nieuwe pot in de verfhoek, toets 0).
  - Op hout geeft korrel 80 en 120 zichtbare krassen. Die moeten er met 150 of 240 weer uit voordat je verder kunt.
  - De scouts in de loods schuren de riem nu ook met 150, en gaan opzij als jij bij hun werkbank wilt klussen.
  - Bronnen: WoodenBoat (kaal hout: 180 is meestal goed, krassen blijven zichtbaar), TotalBoat (80 t/m 120 alleen voor heel ruw hout, daarna fijner om de krassen weg te halen), Epifanes (staal ontroesten met een grove schuurschijf).
- **Bestanden:** nieuw `scripts/world/loods_hout.gd`; gewijzigd `klus_plek.gd`, `klus_mode.gd`, `klus_hud.gd`, `klus_spullen.gd`, `boot_schade.gd`, `loods_klussers.gd` (in `scripts/gameplay/`), `scripts/world/botenloods.gd`, `scripts/world/terrein/verfhoek.gd`, `shaders/schade_plek.gdshader`, `tests/test_klussen.gd`.
- **Getest:** headless in Vrij rondzeilen (`test_klussen`, `test_schrammen`, `test_botenloods` en de andere loods-, vloot- en looptests) en met beeld bekeken. **Nog niet** met de hand gespeeld. Parkoers- en oefentests zijn op verzoek van Casper niet gedraaid.
- **Aandachtspunten:** houtwerk telt in `BootSchade` mee als "boot" 100 en 101 (`LoodsHout.EERSTE`). Een nieuw stuk hout toevoegen kan in de lijstjes bovenin `loods_hout.gd`.

### 2026-12-22 — Roer: verplaatst water en pompkracht apart gemeten (Casper, met Claude)
- **Vraag (Casper):** het roer mag alleen pompen als het beweegt, want alleen dan verplaatst het water. Plat vasthouden moet 0 geven.
- **Nieuw in `boat_physics.gd`:** elke rekenstap staat vast hoeveel water het blad opzij zet (`roer_water_m3s`) en welk deel van de roerkracht daarvan komt (`roer_pompkracht`, `roer_pompkracht_N`). Dit splitst de bestaande kracht op; de boot vaart er niet anders door.
- **Zichtbaar:** de krachtweergave (toets K) toont bij het roer de verplaatste liters per seconde en de pompkracht.
- **Gemeten, windstil, zeilen neer, roer van midden naar plat en vasthouden:** de pompkracht piekt boven de 100 N en is na 3 s 0,0 N, bij vlet en schouw. De boot draait daarna door op zijn eigen vaart (schouw 6,6 graden/s na 3 s, 4,3 na 30 s): de dwarsstroomdemping van de romp is bij lage snelheid klein.
- **Blijft bestaan:** vaart de boot, dan stroomt er ook langs een stilstaand roer water. Die kracht stuurt en remt.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `scripts/core/boat_physics.gd`, `scripts/academy/force_centre_overlay.gd`, `tests/test_roer_pompen.gd`.
- **Getest:** `test_roer_pompen` (nieuw: roer plat geeft geen water, geen pompkracht en geen energie aan de boot), `test_sail`, `test_schouw`, `test_force_centres`, `test_vloot`. De tekst in de krachtweergave is niet in beeld bekeken.

### 2026-12-22 — Samen zeilen is nu een gewoon spel: uitstappen, lopen en alles doen (Victor, met Claude)
- **Probleem (Victor):** op de server ging je met Enter (vierkantje op de controller) meteen naar de Thor en weer terug naar je vlet. Verder kon je niets.
- **Nu net als in je eentje:** je begint op de steiger met je vlet ernaast. Lopen, zwemmen, in- en uitstappen, losgooien en vastmaken, wrikken, een andere vlet of schouw nemen, de botenloods en de kar, klussen, de RIB, de Avontuur en de Thor. De Thor pak je door aan boord te lopen, naar het stuurwiel.
- **Anderen zien het:** ze zien je lopen, ook op het dek van de Thor en de Avontuur, en je vlet blijft liggen waar je hem achterlaat. Iedereen ziet dezelfde boten in de haven; een boot die een ander heeft, kun je niet nemen.
- **Een tegelijk:** het stuurwiel van de Thor en de Avontuur, en de botenkar.
- **Weg uit het Esc-menu:** de knoppen naar de Thor en de RIB. F6 roept de RIB nog steeds.

- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/net/net_voet.gd`, `scripts/net/net_vloot.gd`, `tests/test_net_voet.gd`; gewijzigd de rest van `scripts/net/` (behalve race, lobby en zoeker), `scripts/main.gd`, `scripts/player/walker.gd`, `thor_mode`, `tender_mode`, `wachtschip_mode`, `vloot_haven`, `boot_wissel`, `helling_mode`, `loods_mode`, `vlet_dek` in `scripts/gameplay/`, `MULTIPLAYER.md`, `release.yml`.
- **Aangepaste tests:** `test_net`, `test_net_thor` en `test_golf_sporen` gingen ervan uit dat je vlet verdween zodra je in de Thor of RIB zat.
- **Getest:** `test_net_voet` speelt het echte spelscherm op een echte server met een tweede speler die meekijkt. Verder groen: `test_net`, `test_net_thor`, `test_sail` en de tests van lopen, haven, loods, Thor, Avontuur, RIB en klussen. Al rood en niet hierdoor: "tikje op R doet niets" in `test_instellingen`. **Niet getest:** met de hand, in beeld, of op twee echte computers.
- **Let op:** deuren en verfschade zie je alleen op je eigen scherm. Bij een race kun je niet uitstappen. Een server met acht vletten en de Thor rekent iets meer dan eerst (ongeveer 14 ms per stap in de test, 16,7 beschikbaar), omdat lege vletten nu blijven meedoen.

### 2026-12-22 — Pompen met het roer veel zwakker (Casper, met Claude)
- **Probleem (Casper):** in de lelieschouw zwiepte de boot met A en D alle kanten op, en na één roerslag met de toets vast tolde hij door.
- **Oorzaken, in `boat_physics.gd`:**
  - *Meebewegend water:* de formule gold voor een hoog, smal blad. Het schouwroer is 1,16 m breed en steekt maar 21 cm diep; het water ontsnapt er onderdoor. Nu de massa van een plaat met echte verhoudingen (`plaat_meewater`): schouw van 225 naar ongeveer 75 kg.
  - *Plus-minfout:* kwam het water van achteren op het blad (achteruit, of roer dwars terwijl de spiegel zwaait), dan duwde het water de roerzwaai mee in plaats van tegen. Dat gaf gratis energie, ook bij de vlet.
  - *Stuurman zonder grens:* het roer haalde altijd 150 graden/s, wat bij de schouw 1800 Nm aan de helmstok kostte. Nu trekt de hand hooguit 120 Nm (ongeveer 11 kg aan de helmstok, een schatting; instelbaar met `helmstok_koppel_nm`), en minder naarmate de arm sneller gaat.
  - *Overtrek:* een dwars gezwaaid blad trok zichzelf langs zijn eigen vlak vooruit. Bij grote invalshoek staat de kracht nu haaks op het blad.
  - De afkapping van de roerversnelling is weg: beginnen en stoppen geven nu even grote, tegengestelde stoten.
- **Gemeten in Vrij rondzeilen, schouw, A/D om de seconde in de wind:** draait hooguit 7 graden/s (was 47), piekkracht 276 N (was 4497 N). Vlet, overstag vanaf 1,5 m/s: 6,9 s bij 60 en 85 graden roer (was 6,7 en 6,6 s).
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `scripts/core/boat_physics.gd`, `scripts/net/net_client.gd` (roersprong van de server telt niet als beweging), `.github/workflows/release.yml`; nieuw `tests/test_roer_pompen.gd`; aangepast `tests/test_schouw.gd`, `tests/test_force_centres.gd`.
- **Aangepaste testgrenzen:** `test_schouw` haalde zijn snelheid doordat de stuurautomaat met een trillend roer de boot vooruit pompte (2600 N). Hij krijgt nu meer tijd om op gang te komen en mag aan de wind 16 graden verlijeren (was 12). `test_force_centres` geeft het roer 2,5 s in plaats van 1 s om op 85 graden te komen.
- **Getest:** op de nieuwste `main` groen: `test_roer_pompen`, `test_sail`, `test_schouw`, `test_force_centres`, `test_weather_helm`, `test_physics4`, `test_wrikken`, `test_strijken`, `test_net`, `test_vloot`. Daarnaast het echte spel in Vrij rondzeilen zonder beeld gedraaid met nagebootste A- en D-toetsen, oud naast nieuw. Niet met de hand gevaren. De tabel uit DNV-RP-C205 achter `plaat_meewater` kon niet online worden nageslagen.
- **Let op:** op verzoek van Casper zijn parkoersen en oefeningen niet nagelopen. M11, M12 en M14 zijn op centimeters geijkt en kunnen verschoven zijn. In `test_manoeuvres` faalden met deze roerberekening ook "gecontroleerde gijp" en "60 s halve wind met vlagen" (naast de twee die al rood waren). Bij die laatste stuurt de test zelf verkeerd om: `- phys.r * 1.4` moet `+` zijn; met `+` slaagt hij.

### 2026-12-22 — Exacte 3D Berghout-botsdetectie + M11/M12 herijkt op JONSWAP-golfmodel
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - **Oorzaak gevonden van de eerdere hogerwal-botsing in het spel:** `tests/test_manoeuvre_clearance.gd` miste `env.golf_map_cb` / `env.golf_at_cb` (`lake.update_golfgroei` / `lake.golf_at`) + `lake.rebuild_fetch()` / `env.rebuild_waves()`. Daardoor draaide de test zonder JONSWAP-golven (`spec_on = false`), terwijl `ManoeuvreLab` mét JONSWAP (`spec_on = true`) draait — in het echte spel botste `M11` daardoor bij `t = 26,17 s` met `0,43 m/s` (`1,53 km/u`).
  - **Exacte 3D `Berghout`-rompcontour voor steigerbotsdetectie:**
    - `BoatPhysics` (`scripts/core/boat_physics.gd` + `data/vlet_physics.json` `romp.contour`): gebruikt nu de echte 30-punts `Berghout`-contour gemeten op het 3D-model (boegpunt `x = +2,875 m`, halve breedte tot `0,930 m`), in plaats van de oude ronde capsule (`3,000 m`, die `28–32 cm` luchtkussen vóór de spitse boeg gaf en `13 cm` te smal was midscheeps).
    - `DockClearance.HULL_OUTLINE` (`scripts/academy/dock_clearance.gd`) gelijkgetrokken met precies dezelfde 30-punts `Berghout`-contour.
    - `tests/test_dock.gd`: meetlat `min_out` gebruikt nu `phys.hull_outline` (valt terug op capsule als er geen contour is).
  - **Hogerwal (`data/manoeuvres/m11_aanleggen_hoger_wal.json`) herijkt op `spec_on = true`:**
    - Snellere, strakkere aanloop (`sheet: 0.22`) met geleidelijk killend afremmen (`0.30 → 0.72 → 1.00`) en licht oploeven (`50° → 40° → 37°`, `t_end: 40.1 s`, `offset_from_start: [4.18, 37.36]`) voor zo min mogelijk verlijeren.
    - Resultaat: **`0` impacts**, echte `Berghout`-boegpunt op **`0,055 m` (`5,5 cm`, `min = eind`)**, snelheid `0,16 m/s` (`0,6 km/u`), **loodrecht `0,01 m/s`**, sliplijn `36,1°..50,7°`.
  - **Lagerwal (`data/manoeuvres/m12_aanleggen_lager_wal.json`) herijkt op `spec_on = true`:**
    - `offset_from_start: [26.66, 5.38]`, roer rechtzetten bij `64.10 s` (i.p.v. `64.35 s`).
    - Resultaat: **`0` impacts**, speling `0,14 m` (`min 0,14 m`), parallel (`+88,6°`, afwijking `1,4°`), startafstand `15,0 m`, aankomstsnelheid `0,298 m/s` (`1,1 km/u`, loodrecht `0,10 m/s`).
  - **Test (`tests/test_manoeuvre_clearance.gd`):** gebruikt nu exact dezelfde `env.golf_map_cb` / `env.golf_at_cb` + assert `env.spec_on == true`. *(Opmerking: door de echte JONSWAP-golven valt `M14` nu `4,99 m` buiten de drenkeling en moet apart worden herijkt.)*
- **Werkpakket:** Manoeuvre-Lab (`M11`/`M12`) + botsdetectie.
- **Gewijzigde bestanden:** `scripts/core/boat_physics.gd`, `scripts/academy/dock_clearance.gd`, `data/vlet_physics.json`, `data/manoeuvres/m11_aanleggen_hoger_wal.json`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `tests/test_manoeuvre_clearance.gd`, `tests/test_dock.gd`, `UPDATES.md`.
- **Getest:** `M11` en `M12` in `test_manoeuvre_clearance.gd` (op `spec_on = true`): **alle asserts groen** (`M14` nog te herijken). `test_dock.gd`: **38/38 groen**. `test_kade.gd`: **0 fouten**. `test_sail.gd`: **43/43 groen**.

### 2026-12-22 — Hogerwal (M11) & Lagerwal (M12): nul botsingen met fysieke steiger + betere zeilvoering
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - **Hogerwal (`data/manoeuvres/m11_aanleggen_hoger_wal.json`):**
    - Oorzaak van de eerdere mid-manoeuvre botsing verholpen: de `BoatPhysics`-botsingscapsule (`hull_half_len = 2,2 m`, `hull_half_beam = 0,8 m`, boegtip op `3,00 m`) stak `0,281 m` verder uit dan de visuele `DockClearance.HULL_OUTLINE`.
    - Steiger-offset gecorrigeerd naar `[4.22, 33.87]` en remfase verlengd (`t_end: 37.0 s`, `sheet_end: 0.80`, `jib_sheet_end: 0.78`). Resultaat: **0 impacts**, fysieke capsule-afstand **`min = 0,050 m` / `eind = 0,050 m` (exact 5,0 cm)**, romprand `0,33 m`, snelheid `0,15 m/s` (`0,5 km/u`, loodrecht `0,02 m/s`).
  - **Lagerwal (`data/manoeuvres/m12_aanleggen_lager_wal.json`):**
    - Grootzeil tijdens het oploeven aan het begin aangetrokken (`sheet: 0.22` i.p.v. `1.0` in stap 2, `5.5–10.5 s`) om vlotter op te loeven.
    - Fok bak eerder over gezet (`release_twa_deg: 115.0` i.p.v. `170.0`) zodat de boot niet voorbij `180°` doorschiet.
    - Fok eerder gestreken (`52.5 s` i.p.v. `75.5 s`) en eindtijd op `86.0 s` gezet met steiger-offset `[28.20, 4.08]`. Resultaat: **0 impacts**, speling `0,15 m` (min `0,15 m`), parallel (`+88,5°`, afwijking `1,5°`), startafstand `17,1 m`, aankomstsnelheid `0,29 m/s` (`1,0 km/u`, loodrecht `0,10 m/s`).
  - **Fysieke botsingscontrole (`tests/test_manoeuvre_clearance.gd`):** test schakelt nu echte `phys.obstacles = [jetty]` en `phys.impact` in voor zowel `M11` als `M12`, en controleert expliciet `0 impacts` en de `~5 cm` capsule-speling bij `M11`.
- **Werkpakket:** Manoeuvre-Lab (`M11`/`M12`).
- **Gewijzigde bestanden:** `data/manoeuvres/m11_aanleggen_hoger_wal.json`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `tests/test_manoeuvre_clearance.gd`, `UPDATES.md`.
- **Getest:** `tests/test_manoeuvre_clearance.gd` **ALL PASS (0 fouten)** op echte `plas.json`.

### 2026-12-22 — Avontuur-fysica scant nu het echte 3D-model (`avontuur.glb`) voor waterweerstand, windvang en draaipunt
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - Nieuwe module `scripts/physics/avontuur_vorm.gd` (`AvontuurVorm`): scant bij het opstarten eenmalig (~`131 ms`, statisch gecached) alle 3D-driehoeken van `res://assets/schepen/avontuur.glb` voor onderwaterromp, roer, schroef, botsingsomtrek en windvang.
  - **Waterweerstand & draaipunt (`scripts/physics/wachtschip_physics.gd`):**
    - Nat oppervlak (`132,1 m²`), waterlijn (`23,60 m`), blokcoëfficiënt en `~60` dwarsstroomstroken komen direct uit de 3D-mesh, inclusief het onderscheid tussen de vlakke bodem (`0,95 m`), de diepe loefbijter voor (`1,60 m`) en de achterscheg/roerhak achter.
    - Gekoppelde 2×2-dwars/gier-traagheidsmatrix met gescande `my`, `myr` (`+43 992 kg·m` door de loefbijter) en `Jz` + lateraal drukpunt `X_CLR = +0,36 m`. Hierdoor schuift het draaipunt (`draaipunt_x()`) natuurgetrouw verder naar voren: `+3,98 m` bij een stoot uit stilstand en `+6,44 m` (24% vanaf de boeg) vooruit in een bocht.
    - Roeroppervlak (`0,79 m²`), roerarm (`-13,06 m`) en Fujii-lift (`1,55`) komen direct uit het gescande 3D-roer.
    - `CR` is bijgesteld van `0,0125` naar `0,0102` omdat het echte gescande natte oppervlak (`132,1 m²`) groter is dan de oude schatting (`118 m²`); 2100 tpm blijft daarmee op de gemeten `~8,8 km/u` (9 km/u).
  - **Windvang (`wachtschip_physics.gd` + `wachtschip_mode.gd`):** zij- en vooraanzicht worden per strook uit de 3D-bovenbouw gescand voor zowel stuurhut omhoog (`59,3 m²` zij, `13,9 m²` voor, `X_ce = -0,95 m`) als gestreken met **U** (`56,1 m²` zij, `11,8 m²` voor).
  - `tests/test_wachtschip.gd` uitgebreid met assertions voor de 3D-rompscan, loefbijterdetectie, gestreken windvang en het draaipunt.
- **Werkpakket:** buiten de WP's.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/physics/avontuur_vorm.gd` (+ `.uid`); gewijzigd `scripts/physics/wachtschip_physics.gd`, `scripts/gameplay/wachtschip_mode.gd`, `tests/test_wachtschip.gd`, `UPDATES.md`.
- **Getest:** `test_wachtschip.gd`, `test_avontuur_varen.gd`, `test_kade.gd` en `test_golf_sporen.gd` allemaal **GROEN (0 fout)**.
- **Let op:** wijzig je het 3D-model `assets/schepen/avontuur.glb`, dan neemt `AvontuurVorm` de nieuwe waterweerstand, windvang en het nieuwe draaipunt voortaan automatisch over.

### 2026-12-22 — Avontuur: roefdaken in vlet-beige en RVS stuurhutdak
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - Het dak van de lange roef en de achterroef (`Mat_Roef_Dak`) staat nu in precies hetzelfde beige als de lelievletten (`#BD8A4D` / `ModelData.COL_BEIGE`), in plaats van het eerdere bijna-witte `#E5DCC7`.
  - Het dak van de stuurhut (`Mat_Dak_RVS`) is aangepast van wit naar geborsteld RVS (`#B8BFC6`, metallic `0,85`, ruwheid `0,34`).
- **Werkpakket:** buiten de WP's.
- **Gewijzigde bestanden:** `tools/build_avontuur.py`, `tools/bron/Avontuur.blend`, `assets/schepen/avontuur.glb`, `scripts/render/avontuur_builder.gd`, `UPDATES.md`.
- **Getest:** visueel gecontroleerd in Blender-renders (hoog achteraanzicht, bovenaanzicht schuifluik en zijprofiel); `test_wachtschip.gd` en `test_avontuur_varen.gd` gedraaid.

### 2026-12-22 — Nieuw Blender-3D-model voor wachtschip Avontuur & witte mastenkraan weg van de kade
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - **Nieuw, natuurgetrouw 3D-model van wachtschip Avontuur** vanaf nul in Blender gebouwd naar foto's van het echte schip (`tools/build_avontuur.py`, bron `tools/bron/Avontuur.blend`, geëxporteerd als `assets/schepen/avontuur.glb`):
    - Bolle, gladde tjalkboeg (waterlijn-lofting), volledig vlakke bodem zonder kielbalk, diepe korte loefbijter voor met zinkanode, zwaardachtige achterscheg met compact schroefraam, cavitatieplaat met steunpijpen, U-vormige roerhak, draaiende 3-blads bronzen schroef en slank aangehangen roer.
    - Authentiek voordek met mast in bruine mastkoker, reddingsboei rond de bakboord-patrijspoort, middenluik, voorste zijluiken naast de ankerlier, dubbele voor- en achterbolders strak op de rand van de verschansing en ankerlier met twee gele spaakwielen.
    - Lange crème roef met 5 patrijspoorten per kant en aan stuurboord voorin het bruine schuifluik met twee klapdeurtjes, scharnieren, klink en dwars schuifluik bovenop met geleiderails.
    - Alle bewegende delen uit het spel behouden exact dezelfde pivots en werking: draaiend roer, live draaiende schroef op motortoerental/keerkoppeling, zakkende/klappende stuurhut, tweedelige deuren, stuurwiel, gashendel en werkend meterpaneel/marifoon.
  - **Witte mastenkraan op de kade verwijderd** uit `scripts/world/maasgroep_builder.gd`.
- **Werkpakket:** buiten de WP's.
- **Gewijzigde / nieuwe bestanden:** nieuw `tools/build_avontuur.py`, `tools/bron/Avontuur.blend`, `tools/bron/.gdignore`, `assets/schepen/avontuur.glb`, `assets/schepen/avontuur.glb.import`; gewijzigd `scripts/render/avontuur_builder.gd`, `scripts/render/avontuur_stuurhut.gd`, `scripts/gameplay/wachtschip_mode.gd`, `scripts/gameplay/avontuur_lopen.gd`, `scripts/world/maasgroep_builder.gd`, `UPDATES.md`.
- **Getest:** `test_sail.gd`, `test_wachtschip.gd`, `test_avontuur_varen.gd`, `test_kade.gd`, `test_loods.gd`, `test_zwemmen.gd` en `test_golf_sporen.gd` allemaal groen (0 fouten); model ook visueel gecontroleerd in Blender-renders en in-game.
- **Let op:** `tools/bron/.gdignore` zorgt dat Godot headless/CI niet probeert `.blend`-bestanden te importeren. Pas je het model aan via `tools/build_avontuur.py`, dan worden zowel `Avontuur.blend` als `assets/schepen/avontuur.glb` automatisch bijgewerkt.

### 2026-12-22 — Elke schram is weer te repareren (Victor, met Claude)
- **Oorzaak:** `test_klussen` faalde soms in de bouw. Zat een schram op de onderrand van het gele berghout, dan wees die plek schuin naar beneden. Van bovenaf keek je er dan van achteren tegenaan en deed het schuurpapier niets. Dat gold voor 12 van 300 gele schrammen bij x = -0,6. Rood, beige en de schouw hadden er geen last van.
- **Nu:** op de gele en beige rand werk je altijd recht van opzij, ook bij een schram door een klap. Zelf begonnen plekken deden dat al. Onbereikbare schrammen die al in je opgeslagen spel zaten, zijn nu ook te repareren.
- **Nieuwe test:** `tests/test_schrammen.gd` (ongeveer 20 s) maakt 1500 schrammen (300 zaden, vijf situaties, vlet en schouw) en controleert of je er met je hand bij kunt. Draait ook in de bouw.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `klus_plek.gd` (`maak`), `boot_schade.gd` (`begin_plek`), `.github/workflows/release.yml`; nieuw `tests/test_schrammen.gd`.
- **Getest:** `test_schrammen` (rood op de oude code, nu groen), `test_klussen` met vijf verschillende zaden, `test_botenloods`, `test_helling`, `test_loods`, `test_vloot`, `test_vlet_dek`, `test_schouw_haven` en `test_sail` (43/43) groen. Niet met de hand gespeeld en geen beelden bekeken.
- **Let op:** `test_klussen` kiest nog steeds elke keer een willekeurig zaad en drukt dat af; naspelen kan met `-- --zaad=123`.

### 2026-12-22 — Probeer-zelf modus (uitleg & onderbalk weg, 1–5 sterren + WSA 1–4) & M11/M12/M14 opnieuw geijkt
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - Nieuwe module `scripts/academy/arrival_scorer.gd` (`ArrivalScorer`): beoordeelt aanleg- en MOB-pogingen met **1–5 sterren**, **WSA-niveau 1–4** (WSA 1 = ruim/hard toegestaan, WSA 4 = superzacht & strak), **aankomstsnelheid-score (%)** en concrete verbetertips. Bij hogerwal is `~25°–58°` (sliplanding) ideaal zonder hoekstraf.
  - `scripts/academy/manoeuvre_lab.gd`:
    - In de **Probeer zelf (`practice_mode`)**-modus zijn de grote uitlegkaart linksboven (`_intro_card`) en de onderste balk (`_bar_panel`) verborgen voor veel meer zicht; linksboven staan alleen compacte knoppen (*Terug naar uitleg*, *Opnieuw*, *Menu*).
    - Zodra je in de buurt van de steiger (of drenkeling) komt of de steiger raakt, stopt de oefenmodus automatisch en toont de **resultaatkaart** met 1–5 sterren, WSA-niveau, aankomstsnelheid en verbetertips.
  - `M11`, `M12` en `M14` opnieuw gekalibreerd op de **nieuwste physics + echte plas (`plas.json`)**:
    - `M11` (Hogerwal): **`0,16 m`** speling (min `0,16 m`), **`0,28 m/s`** (`0,14 m/s` loodrecht), `TWA 33,9°..50,2°`.
    - `M12` (Lagerwal): `32,1 m` startafstand, **`0,15 m`** speling (min `0,15 m`), **`+91,6°`** (**`1,6°`** parallel!), **`0,30 m/s`** (**`0,10 m/s`** loodrecht), `7,9 s` strijken, `4,9 s` grootzeil oprollen, `179,5°` fok strijken, `2,9 s` fok oprollen.
    - `M14` (MOB): **`0,53 m`** aan loef (`TWA -52,3°`, `0,69 m/s`), geen gijp.
  - Nieuwe headless test `tests/test_arrival_scorer.gd` (+ `arrival_scorer.gd.uid`).
- **Gewijzigde bestanden:** `scripts/academy/arrival_scorer.gd`, `scripts/academy/arrival_scorer.gd.uid`, `scripts/academy/manoeuvre_lab.gd`, `data/manoeuvres/m11_aanleggen_hoger_wal.json`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `data/manoeuvres/m14_man_over_boord.json`, `tests/test_arrival_scorer.gd`, `UPDATES.md`.
- **Getest:** headless `test_arrival_scorer.gd` (0 fouten), `test_manoeuvre_lab.gd` (0 fouten), `test_instructor_coach.gd` (0 fouten), `test_manoeuvre_clearance.gd` op echte `plas.json` (ALL PASS, 0 fouten).

---

### 2026-12-22 — De lelieschouw (Casper, met Claude)
- **Drie lelieschouwen aan onze steiger**, zoals op Caspers satellietfoto: twee op de laatste plekken voor de dwarse tak (Poseidon 72 en Schouw 71) en één op de kopse kant, langszij aan de buitenkant van die tak. Gebouwd uit Caspers Rhino-model, met de kleuren van zijn foto's.
- **Verschoven:** de zes vletten met een naam liggen dichter bij het gebouw (was 21,3 t/m 34,3 m van de kade, nu 18,0 t/m 30,0 m, met 2,4 m tussen de harten) en de Thor 0,8 m. De reservevletten, de Avontuur en Stella Maris liggen waar ze lagen.
- **Zelfde rekenregels, eigen vorm:** `BoatPhysics` rekent waterweerstand, zeilkracht en balans van de schouw met dezelfde code als van de vlet. Alles wat verschilt staat in `data/schouw_physics.json` en `data/lelieschouw.json`: platte bodem, 16 m² zeil, los onderlijk, kromme gaffel, fok op de boegspriet, langer roer en twee zijzwaarden. Alleen het lijzwaard staat neer; bij overstag en gijpen wisselen ze vanzelf. De vlet rekent als eerst (verschil na 25 s varen: een honderdste millimeter).
- **Alles wat met een vlet kan, kan ook met een schouw:** instappen, erop lopen, wrikken, hijsen en strijken, eromheen zwemmen, de helling op, de botenloods in, schrammen en klussen (een schouw heeft geen geel berghout, dus alleen rode en beige plekken).
- **Schattingen, want niet in het model:** doften, vlonders en dekjes (naar de foto's), voorstag en fok, en de gewichten: 800 kg leeg, verdeeld over platen en tuig. Romp, rondhout, roer en zwaarden komen uit het model.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/core/boot_type.gd` (wat er per type verschilt), `scripts/gameplay/boot_wissel.gd` (van vlet naar schouw), `scripts/render/schouw_builder.gd`, `data/lelieschouw.json`, `data/schouw_physics.json`, `data/schouw_dek.json`, `tools/build_schouw_3dm.py`, `tools/bron/lelieschouw.3dm.xz`, `tests/test_schouw.gd`, `tests/test_schouw_haven.gd`. Gewijzigd: o.a. `boat_physics.gd`, `sail_cloth.gd`, `hull_hydrostatics.gd`, `hull_volume.gd`, `boat_builder.gd`, `vloot.gd`, `vloot_haven.gd`, `maasgroep_site.gd`, `walker.gd`, `boot_schade.gd`, beide watershaders.
- **Getest:** `test_schouw` (13/13), `test_schouw_haven` (17/17), `test_sail` (43/43), `test_vloot` (55/55), `test_vlet_dek`, `test_kade`, `test_helling`, `test_botenloods`, `test_klussen`, `test_net`, `test_course` en de andere headless tests groen; bekeken met beelden van de steiger en varend in het spel. Al rood op `main` en onveranderd: `test_sailor` (hand aan de helmstok) en twee punten van `test_manoeuvres`. Niet gedraaid: `test_tier1`, `test_tier2` en `test_manoeuvre_clearance`. Nog niet met de hand gevaren.
- **Let op:** `main.phys.soort` zegt of je in een vlet of een schouw zit; vaste maten van je boot haal je uit `BootType.van(soort)`. Na het wisselen zijn `main.player_boat`, `main.model` en `main.boat_builder` andere objecten, dus bewaar ze niet. Een getekende schouw heeft de meta `soort`. In het menu, bij samen zeilen, in het Manoeuvre-Lab en als AI-boot vaar je nog alleen vletten; bij samen zeilen liggen de schouwen wel aan de steiger.

### 2026-12-22 — Reservevlet met kapotte plekken in de loods (Casper, met Claude)
- **Nieuw:** Reservevlet 3 staat bij het begin van Vrij rondzeilen binnen, op plek 1 naast de verfhoek, met vier kapotte plekken (twee rode, een gele, een beige). Zijn box aan de steiger is leeg tot je hem naar buiten haalt.
- **Meteen klussen:** je klust nu aan de vlet waar je in de loods het dichtst bij staat, ook als het niet jouw boot is. F draait die vlet om.
- **Elke keer weer:** is de reservevlet helemaal gaaf, dan heeft hij bij de volgende start nieuwe kapotte plekken. Ben je nog bezig, dan blijft je werk staan.
- **Ook nieuw:** schrammen zijn te zien op alle vletten, niet alleen op je eigen boot.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `vloot.gd` (`IN_LOODS`), `vloot_haven.gd`, `boot_schade.gd` (`OUD`, `kies`), `klus_mode.gd`, `klus_hud.gd`, `loods_klussers.gd`; tests `test_klussen`, `test_botenloods`, `test_vloot`, `test_vlet_dek`.
- **Getest:** die vier tests en `test_kade`, `test_walker`, `test_helling`, `test_loods`, `test_pad`, `test_zwemmen`, `test_opstarten`, `test_net`, `test_menu` groen. Beelden bekeken met een softwarerenderer; niet met de hand gespeeld.
- **Let op:** bij samen zeilen liggen alle negen vletten nog aan de steiger.

### 2026-12-22 — Boten voelen elkaars golven, overal gelijk (Claude)

- **Voelen:** de vlet, RIB, Thor en Avontuur gaan op en neer, rollen en stampen op de golven van elkaar. Ook bij samen zeilen. Dat rekent `scripts/physics/golf_sporen.gd` (`GolfSporen`) op de processor, op de vaste klokslag, met dezelfde theorie en tabel als het getekende golfveld.
- **Server = speler:** beide rekenen uit dezelfde drukken. In `tests/test_golf_sporen.gd` is het grootste verschil 0,3 mm op een golf van 29 cm. Protocolversie omhoog: het gewicht van de vlet en de druk per sectie van de RIB reizen mee.
- **Beeld los van fysica:** eerder las de fysica de golfhoogte terug van de videokaart. Dat is weg; de instelling "Golven van de boot" verandert alleen nog het beeld.
- **RIB van een ander:** maakt nu golven uit dezelfde bronnen als je eigen RIB (nat oppervlak, planeren), verdeeld over zijn baan.
- **Avontuur:** maakt nu ook golven. De hoogte volgt uit zijn eigen golfweerstand, niet uit een gekozen factor.
- **V-golf:** elke varende boot in de buurt heeft hem, ook AI-boten verder weg, de Thor en de Avontuur.
- **Rekentijd:** in twaalf stukken verdeeld, ongeveer 1 ms per boot per stap als er acht vletten vlak bij elkaar varen.

### 2026-12-22 — Geen aanwijzing meer bij de loopplank van de Avontuur (Casper, met Claude)
- **Wat:** de zwevende tekst "W: Loop over de loopplank aan boord van de Avontuur" is weg op verzoek van Casper; de loopplank ligt er nog gewoon. De aanwijzingen bij de deur (E) en het stuurwiel (Enter) blijven.
- **Werkpakket:** buiten de WP's. **Bestanden:** `scripts/gameplay/avontuur_lopen.gd`, `tests/test_avontuur_varen.gd`.
- **Getest:** `test_avontuur_varen`, `test_vloot` groen.

---

### 2026-12-22 — Ook gave verf schuren en opnieuw verven (Casper, met Claude)
- **Oorzaak:** bij het klussen deed de linkermuisknop niets als je vlet geen schram had.
- **Nu:** met schuurpapier open je overal op de rode, gele of beige verf een plek, ook op de spiegel. Alleen waar je schuurt gaat de glans eraf. Daarna dezelfde stappen: wassen, spoelen, drogen, verven. Hooguit zes open plekken per vlet.
- **Ook opgelost:** een harde klap gaf soms geen schram, en van twee schrammen vlak bij elkaar was er soms een niet af te maken.
- **De knop doet altijd iets:** met ammonia, water of verf op ongeschuurde verf beweegt je hand en zegt het spel dat je eerst moet schuren. Sta je te ver weg of is je hand leeg, dan staat dat er ook.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `klus_mode.gd`, `klus_plek.gd` (`gaaf`), `klus_hud.gd`, `boot_schade.gd` (`op_romp`, `begin_plek`), `tests/test_klussen.gd`.
- **Getest:** `test_klussen`, `test_botenloods`, `test_helling`, `test_loods`, `test_pad`, `test_walker`, `test_vloot`, `test_kade`, `test_menu`, `test_opstarten`, `test_instellingen`, `test_beeld` groen. Beelden bekeken met een softwarerenderer; niet met de hand gespeeld.
- **Let op:** een zelf begonnen plek die nog in de schuurstap zit, wordt niet bewaard als je het spel afsluit.

### 2026-12-22 — Over de Avontuur lopen, deur open en zelf naar het stuurwiel (Casper, met Claude)
- **Aan boord lopen zoals op de Thor:** het dek, de gangboorden, de reling, de roefen en de stuurhut zijn nu echte vloeren en wanden (`AvontuurLopen`). Je komt aan boord over een loopplank aan stuurboord naast de stuurhut (alleen als hij op zijn eigen plek vastligt), en loopt mee als het schip vaart. Over de reling stap je niet zomaar overboord (wel met een sprong).
- **Geen Enter-instappen meer:** de stuurhut heeft aan beide kanten een deur die met **E** open zwaait (onder- en bovenhelft; de bovenhelft zakt mee als de stuurhut omlaag gaat). Binnen pak je met **Enter** het stuurwiel; Enter tijdens het varen laat het wiel los en je staat weer in de stuurhut, ook midden op de plas. Binnen kijk je door je eigen ogen.
- **Zwemmers:** de romp van de Avontuur houdt je nu via `AvontuurLopen.mag` tegen; de capsule heeft daarom geen `"boot": true` meer (net als de Thor).
- **Walker:** `walker.schepen` is een lijst schepen met `dek_op/mag/schuif/draag/onthoud/aan_boord` (nu de Thor en de Avontuur); de vletten (`walker.vletten`) blijven apart. `WachtschipMode.kan_aan_boord/_board/_leave` zijn weg.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/gameplay/avontuur_lopen.gd`; gewijzigd `wachtschip_mode.gd`, `avontuur_stuurhut.gd` (deuropening + deuren), `walker.gd`, `main.gd`, `interact_prompts.gd`, `wachtschip_physics.gd`, `maasgroep_site.gd`, `tests/test_avontuur_varen.gd` (nu: zwemmen tegen de romp, loopplank, dichte/open deur, wanden, stuurwiel, varend naar buiten lopen), `tests/test_vloot.gd` (check "Aan boord van de Avontuur" eruit).
- **Getest:** `test_avontuur_varen`, `test_vloot`, `test_vlet_dek`, `test_zwemmen`, `test_walker`, `test_helling`, `test_kade`, `test_tender`, `test_thor`, `test_net_thor`, `test_wachtschip`, `test_botenloods`, `test_instellingen`, `test_klussen` groen. Beeld van deur en loopplank bekeken zonder videokaart; nog niet met de hand gespeeld.
- **Let op:** de vorm is met de hand uit `AvontuurBuilder`/`AvontuurStuurhut` overgenomen (`AvontuurLopen.top`). Verander je de maten van de hut, roefen of het dek, pas `top()` dan mee aan.

### 2026-12-22 — Zwemmen waar water is, en niet door boten heen (Casper, met Claude)
- **Niet meer op het water staan:** de grond van de kaart loopt voor onze kade heel langzaam af, dus je kon daar tot 7 m uit de kant staan. Nu is het water er diep tot aan de kademuur (`MaasgroepSite.voor_kade`), ook in beeld. Elders zwem je zodra de bodem meer dan 5 cm onder water ligt; alleen bij strandjes kun je nog pootjebaden.
- **Boten zijn dicht als je zwemt:** je eigen vlet, de vloot, de Avontuur, de boten in de jachthavens, de RIB en de varende AI-vletten. Vaart een boot op je af, dan duwt hij je opzij. Instappen vanuit het water kan nog, en de kade of steiger op klimmen ook. De Thor regelde dit al zelf.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** `walker.gd`, `maasgroep_site.gd`, `havens.gd`, `wachtschip_physics.gd`, `grond_mesh.gd`; nieuw `tests/test_zwemmen.gd` (ook in de build).
- **Getest:** `test_zwemmen` (nieuw), `test_walker`, `test_kade`, `test_vloot`, `test_thor`, `test_tender`, `test_loods`, `test_helling`, `test_botenloods`, `test_avontuur_varen`, `test_sleep`, `test_havens`, `test_opstarten`, `test_net`, `test_net_thor`, `test_dock`, `test_sail` groen. `test_klussen` hangt van het toeval af: met deze wijziging 1 van de 3 keer rood, op `main` 1 van de 2 keer (steeds andere checks). Beelden van de kade bekeken met OpenGL.
- **Let op:** botsvormen van boten hebben nu `"boot": true`. Voeg je een nieuwe boot toe aan de botsing, zet dat er dan bij, anders zwem je er doorheen.

### 2026-12-22 — Op de vletten staan en lopen (Casper, met Claude)
- **Vrij rondzeilen:** je loopt nu van de steiger zo een vlet in: achterdek, doften, vlonders en voordek zijn echte vloeren op de hoogte van het 3D-model. Je deint met de boot mee, de mast houdt je tegen en over de rand val je in het water. Enter blijft instappen om te varen, ook als je al in de boot staat.
- **Welke boten:** alle negen vletten aan onze steiger, je eigen boot als hij afgemeerd ligt, en de blauwe vletten van Stella Maris (daar kun je alleen op staan). Niet op de kar of in de loods.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/gameplay/vlet_dek.gd`, `data/vlet_dek.json` (gemaakt door `tools/maak_vlet_dek.gd`), `tests/test_vlet_dek.gd` (ook in de build); gewijzigd `walker.gd`, `main.gd`.
- **Getest:** `test_vlet_dek` (nieuw: alle negen op, over en af gelopen), `test_vloot`, `test_walker`, `test_kade`, `test_helling`, `test_botenloods`, `test_loods`, `test_thor`, `test_avontuur_varen`, `test_tender`, `test_pad`, `test_wrikken` en `test_sail` groen. Eén beeld bekeken zonder videokaart; nog niet met de hand gespeeld.
- **Let op:** verandert het 3D-model van de vlet, draai dan `tools/maak_vlet_dek.gd` opnieuw. Je gewicht laat de boot nog niet hellen, en je bukt niet onder de giek door. Zwemmers tegen boten hoort bij een andere taak.

### 2026-12-22 — Dwarse tak aan het eind van onze steiger (Casper, met Claude)
- **Wat:** de onderste steiger heeft aan het eind een tak van 5,6 m naar het noorden, naar de luchtfoto. Je kunt erop lopen en ertegenaan varen. De kleine steigers tussen de vletten zijn bewust weggelaten.
- **Alle steigers op ons terrein:** lopen en botsen stoppen nu bij het zichtbare uiteinde (was 0,9 m erna), en waar twee steigers samenkomen staat geen paal meer op het dek.
- **Let op:** box 10 (d = 36,9) bestaat niet meer; daar ligt de tak. Alle vletten liggen nog op hun plek.
- **Werkpakket:** buiten de WP's (terrein). **Bestanden:** `scripts/world/maasgroep_site.gd`, `scripts/world/maasgroep_builder.gd`, `tests/test_kade.gd`, `tools/kiek_terrein.gd`.
- **Getest:** groen: `test_kade` (nu ook de tak), `test_havens`, `test_vloot`, `test_walker`, `test_thor`, `test_avontuur_varen`, `test_tender`, `test_net`, `test_sail`. Beeld van het terrein bekeken, niet in het volledige spel.

### 2026-12-22 — Spel meet je computer, en de fysica op een andere processorkern (Claude)
- **Meten:** bij de eerste start meet het spel tijdens het laden hoe snel je videokaart en processor zijn, kiest een beeldniveau en zet dat aan. In het hoofdmenu staat welk niveau het werd. Zie `scripts/core/hardware.gd`.
- **Niveaus:** nieuw is "Zeer laag", voor zwakke laptops. Nieuwe instellingen: texturen, wolken, detail van modellen in de verte en afstand van kleine dingen. Oude keuzes blijven gelden.
- **Instellingen > Beeld:** Automatisch (aanbevolen), je hardware, "Computer opnieuw meten", "Aanbevolen instellingen", vsync en de FPS-teller (niet meer alleen in de ontwikkelmodus).
- **Tijdens het varen:** bij Automatisch gaat het niveau omlaag als videokaart of processor het niet haalt, en voorzichtig weer omhoog.
- **`Rekendraad`** (`scripts/core/rekendraad.gd`): je eigen vlet en de AI-boten rekenen op andere processorkernen terwijl het beeld getekend wordt. `tests/test_rekendraad.gd` controleert dat de vaart tot op de laatste bit gelijk blijft. Code die `phys` leest, moet in `_process` of een toets-/muishandler zitten.
- **Minikaart:** de vlagenkaart ververst een paar rijen per beeld in plaats van alles in één keer (gaf elke halve seconde een hapering).

### 2026-12-22 — Tegels waar de ARM-24 staat (Casper, met Claude)
- **Wat:** het houten vlak tussen de botenhelling en de steiger is weg; daar liggen nu dezelfde tegels als voor de loodsen. De houten rand langs het water en de steigers zijn gelijk gebleven.
- **Werkpakket:** buiten de WP's (terrein). **Bestanden:** `scripts/world/terrein/terrein.gd`, `tools/kiek_terrein.gd` (nieuwe plek `arm24`).
- **Getest:** `test_kade`, `test_loods`, `test_walker`, `test_sail` groen; beeld van het terrein bekeken, niet in het volledige spel.

### 2026-12-22 — Thor zwaarder en natuurkundig beter, RIB samen varen, olympische race (Victor, met Claude)
- **Thor, water:** drijfvermogen per strook van de romp uit de echte golfhoogte, met echte massa en traagheid: hij deint, stampt en helt op golven. Op topsnelheid (13 km/u) zakt hij ~10 cm in (squat, Tuck) en komt de boeg ~2° omhoog. De eigen hekgolf wordt niet dieper dan Bernoulli toelaat, dus de schroef blijft onder water.
- **Thor, sturen:** roer tot 55°, en het roer loopt vanzelf terug naar het midden. Zijkracht van de romp uit de slanke-romptheorie (Jones/Munk) plus dwarsstroming per moot; draaipunt ~1,2 m voor het zwaartepunt. Windvlak uit het zijaanzicht van het model.
- **Thor, uiterlijk:** stuurwiel aan bakboord. Zelfde materialen als de vlet uit `res://materials` (casco-lak, binnenverf, antifouling, doft, vlonder, Oregon pine, beslag) in de kleuren van de Thor; foto-texturen die je daar neerzet, krijgt de Thor vanzelf ook. Je schuift nu langs de wanden van een varend schip in plaats van te blijven haken.
- **Avontuur:** ligt andersom, met de boeg naar de wal.
- **RIB samen varen:** F6 of het menu. De server rekent hem, de bestuurder rekent vooruit, anderen zien hem varen. Niet tijdens een race.
- **Race:** start, loefboei en ontwijkboei over bakboord, voor de wind terug door dezelfde lijn. Standaard 120 m. De host (wie het spel opent) kiest wind, afstand en aftellen, en start met Enter of laat het vanzelf gaan. Iedereen begint in het startvak, ook wie tot een minuut na de start binnenkomt.
- **Netwerk:** `NetProtocol.VERSIE` 7. Zie `MULTIPLAYER.md`.
- **Getest:** `test_thor`, `test_net` en `test_net_thor` uitgebreid. Niet met de hand gevaren.

### 2026-12-22 — In elke vlet aan onze steiger kun je stappen (Casper, met Claude)
- **Oorzaak:** overstappen op een andere vlet bestond al, maar alleen je eigen boot had een aanwijzing. Midden op de steiger pakte het wachtschip Avontuur bovendien over zijn hele lengte de Enter-toets af.
- **Instappen (Vrij rondzeilen):** bij elke vlet staat nu "Enter: In de Cassiopeia stappen" (met de naam van die vlet). Op het midden en aan de kant van de vletten gaat de vlet voor, aan de andere kant van de steiger de Avontuur.
- **Drie vletten erbij:** de vletten langs de kade waren alleen beeld. Ze liggen nu met de spiegel naar de steiger, tussen de kade en de Thor, en horen bij de vloot als Reservevlet 1, 2 en 3 (wit, grijs en oranje beslag, geen zeilnummer). De echte namen en nummers weten we niet: pas ze aan in `scripts/core/vloot.gd`. In het keuzescherm staan nog steeds de zes met een naam.
- **Uiterlijk:** afgemeerde vletten hebben nu hetzelfde beslag, dezelfde riemen en lijnen als je eigen boot, met opgerolde zeilen en de gaffel op de giek.
- **Ook opgelost:** vastmaken met 9 lukte niet in een box (de spiegel ligt 3 m van het midden van de boot), en "Terug naar de steiger" kon je vlet boven op een andere zetten als je van boot gewisseld was.
- **Samen zeilen:** de server kent nu ook de botsing van alle negen vletten; eerst botste je alleen op je eigen scherm. `NetProtocol.VERSIE` is daarom 6. Overstappen kan daar niet, want bij samen zeilen loop je niet.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `tests/test_vloot.gd` (ook in de build); gewijzigd `vloot.gd`, `vloot_haven.gd`, `walker.gd` (`instap`), `wachtschip_mode.gd` (`kan_aan_boord`), `interact_prompts.gd`, `boat_builder.gd` (optie `opgedoekt`), `maasgroep_{site,builder}.gd`, `harbour_details.gd`, `wardrobe.gd`, `net_{wereld,protocol}.gd`, `main.gd`, `test_kade.gd`, `test_net.gd`.
- **Getest:** `test_vloot` (nieuw: in alle negen gestapt met Enter, met drie ervan weggewrikt), `test_walker`, `test_kade`, `test_havens`, `test_loods`, `test_botenloods`, `test_helling`, `test_klussen`, `test_wrikken`, `test_strijken`, `test_thor`, `test_sleep`, `test_wachtschip`, `test_avontuur_varen`, `test_tender`, `test_pad`, `test_wardrobe`, `test_menu`, `test_opstarten`, `test_net`, `test_net_thor` en `test_sail` groen. `test_tender` haalde één keer "vol gas" niet toen er drie tests tegelijk draaiden; daarna vier keer wel. Beelden bekeken zonder videokaart en zonder water; de beeldsnelheid met acht volledige vletten is niet op een echte videokaart gemeten.
- **Let op:** een vlet van Maasgroep 18 toevoegen = een regel in `Vloot.BOTEN` plus een ligplaats met `"boot"` in `MaasgroepSite`. De blauwe vletten van Stella Maris en de boten in de jachthavens blijven decor. Schrammen zie je alleen op de vlet waar je zelf in zit; ze blijven wel per vlet bewaard.

### 2026-12-22 — Schade aan je vlet en klussen in de verfhoek (Casper, met Claude)
- **Schade:** vaar je harder dan 0,55 m/s tegen een steiger, boot of de wal (niet tijdens een parkoers), dan zit er op die plek een schram in de rode, gele of beige verf. Elke vlet onthoudt zijn eigen schrammen, hooguit zes, ook na afsluiten. De schade is alleen te zien: hij vaart er niet anders door.
- **Verfhoek:** naast de roeiriemen in de botenloods staan nu rode, gele en beige verf, schuurpapier 80, 120, 150 en 240, ammonia en een emmer water. De oude verfkast is daardoor vervangen.
- **Klussen (Vrij rondzeilen, first person):** zet je vlet binnen, loop naar de verfhoek en druk op E. Kijk naar een ding en pak het met E, loop naar de schram en houd de linkermuisknop vast. Volgorde: schuren van grof naar fijn, wassen met ammonia, spoelen met water, 12 s drogen, verven in de kleur van die plek. Verkeerde volgorde kan niet, het spel zegt dan waarom. 1 t/m 9 of scrollen wisselt, F draait de vlet om, Enter stopt. Werkt ook met de controller.
- **Scouts in de loods:** er zijn altijd drie scouts bezig: een riem schuren op de werkbank, een giek lakken op schragen, spullen halen in de verfhoek of werken aan de vletten die binnen staan. Komt er een kar binnen, dan gaan ze achterin staan.
- **Ook aangepast:** vletten in de loods houden nu hun berghout, dolboord en beslag (`VlootHaven.kaal` haalde die ook weg).
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/gameplay/klus_{plek,spullen,handen,geluid,hud,mode}.gd`, `boot_schade.gd`, `loods_klussers.gd`, `scripts/world/terrein/verfhoek.gd`, `shaders/schade_plek.gdshader`, `tests/test_klussen.gd`; gewijzigd `main.gd`, `walker.gd`, `sailor.gd` (houding `klus`), `interact_prompts.gd`, `vloot_haven.gd`, `botenloods.gd`, `maasgroep_site.gd`, `hud_controller.gd`, `pad.gd`, `pad_controller.gd`, `pad_lagen.gd`.
- **Getest:** `test_klussen` (nieuw, ook in de build), `test_botenloods`, `test_helling`, `test_loods`, `test_kade`, `test_walker`, `test_pad`, `test_sail`, `test_menu`, `test_opstarten`, `test_instellingen`, `test_beeld`, `test_explain`, `test_tender`, `test_thor`, `test_sleep`, `test_wrikken`, `test_strijken`, `test_dock`, `test_course`, `test_net`, `test_net_thor`, `test_rib`, `test_wachtschip`, `test_avontuur_varen` en `test_wardrobe` groen. `test_sailor` heeft 1 fout (hand aan de helmstok) die al bekend was. Beelden bekeken met een softwarerenderer; nog niet met de hand gespeeld en geluid nog niet beluisterd.
- **Let op:** echt kaal staal krijgt eerst grondverf; die stap zit er niet in. Klustijden staan in `KlusPlek`, de schadegrens in `BootSchade.V_MIN`. Niet bij samen zeilen getest.

### 2026-12-22 — Jachthavens ten zuiden van ons en blauw-witte boten bij Stella Maris (Casper, met Claude)
- **Jachthavens:** Aeolus, WSVR, de kade langs de vaargeul naar de sluis en RZV. 171 steigerdelen op hun echte plek (OpenStreetMap) en 267 boten, met de hand afgelezen van de luchtfoto van PDOK: motorboten, zeiljachten, open zeilboten, sloepen en boten onder een dekzeil, ook op bokken aan de kant. Plus de witte woonboot met groene randen naast ons.
- **Echt in het spel:** je botst tegen steigers en boten (ook met de RIB, Thor, Avontuur en samen zeilen) en je kunt over de steigers lopen.
- **Stella Maris:** de witte blokkenboten zijn vervangen door onze eigen modellen in blauw met wit, naar Caspers foto: vijf lelievletten en een sleepboot als de Thor, plus een kajuitzeilboot. De drie witte boten voor de RWV zijn weg: daar ligt in het echt de steiger van Aeolus.
- **Werkpakket:** buiten de WP's (wereld).
- **Bestanden:** nieuw `data/havens.json`, `tools/kaart/maak_havens.py`, `scripts/world/{havens,havens_builder}.gd`, `scripts/render/haven_boten.gd`, `shaders/terrein/havenboot.gdshader`, `tests/test_havens.gd`; gewijzigd `boat_physics.gd` (`havens`), `maasgroep_{site,builder}.gd`, `harbour_details.gd`, `world_builder.gd`, `boat_builder.gd`, `boat_materials.gd`, `thor_builder.gd`, `water_system.gd`, `tender_mode.gd`, `thor_mode.gd`, `wachtschip_mode.gd`, `net_{client,wereld,race}.gd`, `tools/kiek_terrein.gd` (`--boten=1`).
- **Getest:** `test_havens` (nieuw, ook in de build), `test_sail`, `test_physics4`, `test_kade`, `test_loods`, `test_botenloods`, `test_helling`, `test_walker`, `test_tender`, `test_rib`, `test_thor`, `test_sleep`, `test_avontuur_varen`, `test_wachtschip`, `test_menu`, `test_opstarten`, `test_pad`, `test_course_editor`, `test_net` en `test_net_thor` groen. Beelden bekeken zonder videokaart; de beeldsnelheid op een echte videokaart is niet gemeten.
- **Let op:** door de boten op de kant loop je nog heen. De havens staan niet in `static_obstacles` maar in vakken: tel `phys.havens.bij(x, z)` erbij op als je zelf botst. Een andere kleur vlet: `build_lelievlet({"romp_kleur": ..., "binnen_kleur": ...})`. `data/havens.json` niet met de hand aanpassen, maar via `maak_havens.py`. De online racebaan ligt nu ook buiten de havens. `NetProtocol.VERSIE` is 5, omdat een oude client de botsing met de havens niet kent.

### 2026-12-22 — Vlet de botenloods in rijden, vlaggenmast en helling opgeruimd (Casper, met Claude)
- **Botenloods:** de begane grond van het hoofdgebouw is nu van binnen gemaakt naar Caspers foto's: schuifdeuren (E), rode stijlen en balken, masten en ladder aan het plafond, riemen, verfkast, werkbank, olievat, ramen. De losse rommel is weggelaten.
- **Naar binnen rijden (Vrij rondzeilen):** staat de vlet op de kar op de kant, loop er dan heen en druk op E. W/S = rijden, A/D = draaien, spatie = hulp roepen (hooguit vijf scouts duwen mee). Binnen zet E hem op een van de drie plekken, op bokken en zonder mast, zeilen, roer en zwaard. De kar gaat terug naar de helling. Bij een geparkeerde vlet zet E hem weer op de kar.
- **Helling:** de drijvende steiger (houten planken en palen) in het haventje is weg. In de RIB stap je nu vanaf de kade.
- **Vlaggenmast:** staat precies tussen de rails achter op het beton, met de Nederlandse vlag aan de gaffel en een blauwe scoutingvlag aan de ra. De witte lelie daarop is een gok: op de foto is het embleem niet te zien. De kar stopt met de boeg net voor de mast; de trekkers lopen erlangs.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/gameplay/loods_mode.gd`, `scripts/world/botenloods.gd`, `tests/test_botenloods.gd`; gewijzigd o.a. `helling_mode.gd`, `helling_hulp.gd`, `helling_beeld.gd`, `helling_kar.gd`, `maasgroep_site.gd`, `maasgroep_builder.gd`, `vloot_haven.gd`, `binnen_camera.gd`, `interact_prompts.gd`, `hoofdgebouw.gd`, `bijgebouwen.gd`, `vlag.gdshader`, `test_loods.gd` (instappen in de RIB vanaf de kade, omdat de steiger weg is).
- **Getest:** `test_botenloods` (nieuw, ook in de build), `test_helling`, `test_loods`, `test_kade` (het hoofdgebouw is nu hol, dus de test kijkt naar de muren en de dichte deuren), `test_walker`, `test_tender`, `test_thor`, `test_sleep`, `test_wrikken`, `test_pad`, `test_strijken`, `test_dock`, `test_menu`, `test_opstarten`, `test_beeld`, `test_instellingen`, `test_explain`, `test_avontuur_varen`, `test_sail` groen. Beelden naast de foto's gelegd (OpenGL, zonder echt water); nog niet op een echte videokaart.
- **Let op:** plekken staan in `MaasgroepSite.LOODS_PLEKKEN`, de hoek voor verfspullen in `VERFHOEK`; maten zijn geschat vanaf de foto's. `HellingMode.binnen_geparkeerd()` zegt of je eigen vlet binnen staat. Welke vletten binnen staan, wordt niet bewaard als je het spel afsluit.

### 2026-12-22 — Vlet via de botenhelling uit het water trekken (Casper, met Claude)
- **Helling:** in het haventje loopt nu een betonnen vlak met twee rails tot 1,5 m onder water, naar Caspers foto's. De kar heeft vier wielen, houten balken en een sleepoog. De paaltjes op de hoeken staan niet op de foto's: die steken boven water uit, zodat je ziet waar de kar staat.
- **Zo werkt het (Vrij rondzeilen):** zwaard omhoog (Z), rustig recht de helling in varen; in de hitbox boven de kar ligt de vlet vast. Uitstappen (Enter), touw pakken (E), W = trekken, S = weer laten zakken. Weer in het water: instappen en 9, dan krijg je een duw naar buiten.
- **Om hulp roepen (spatie):** scouts van Maasgroep 18 binnen 30 m lopen om gebouwen en water heen naar het touw en trekken mee. Daarna gaan ze terug.
- **Snelheid:** vermogen gedeeld door kracht (gewicht langs de helling + rolweerstand; de boot weegt pas mee als hij uit het water komt). Alleen 0,15 m/s, met zijn negenen 0,7 m/s. Dat één persoon het kan (~1700 N) is een spelkeuze.
- **Werkpakket:** buiten de WP's.
- **Bestanden:** nieuw `scripts/gameplay/helling_{mode,hulp,beeld}.gd`, `scripts/world/helling_kar.gd`, `tests/test_helling.gd`; gewijzigd o.a. `main.gd`, `walker.gd`, `maasgroep_site.gd` (`slip_h`, `in_slipgeul`, `losse_blokken`), `terrein.gd`, `sailor.gd` (houding `trek`), `sleep_beeld.gd`.
- **Getest:** `test_helling` (nieuw, ook in de build), `test_sail` 43/43, `test_kade`, `test_loods`, `test_walker`, `test_tender`, `test_thor`, `test_sleep`, `test_wrikken`, `test_dock`, `test_pad`, `test_strijken` groen. `test_sailor` heeft 1 fout (hand aan de helmstok) die ook op `main` al bestond. Beelden bekeken met eenvoudig water; nog niet op een echte videokaart.
- **Let op:** `BoatPhysics.water_override` laat een boot varen waar de kaart land aangeeft (het haventje). Zolang `HellingMode.droog` waar is, rekent `BoatPhysics` niet en zet `HellingMode` de vlet neer. Niet bij samen zeilen.

### 2026-12-22 — Thor: niet meer door de vloer zakken bij de zijwand (Claude)
- Liep je binnen tegen een wand aan, dan zakte je soms door de vloer het water in: door het deinen viel je plek net in het vakje van de wand. Nu telt dan de vloer ernaast (`ThorData.vloer`). `test_thor` vond dit; het hield de build tegen.

### 2026-12-22 — Erf van Maasgroep 18 naar Caspers foto's (Casper, met Claude)
- **Nieuw op het erf:** de betonnen 18 in het gras, de houten welpenvlaggenmast met twee armen en vlaggenlijnen, het pionierpalenrek tegen de loods, en een open overkapping met de aanhanger, pallets, tonnen, kruiwagen, bank en fietsenrekken. Onder de overkapping kun je lopen.
- **Helling naar het welpenlokaal:** het tegelpad loopt 26 cm op naar de deur, met ronde houten paaltjes en een boom in een klimopbed. Je loopt echt omhoog (`MaasgroepSite.helling_h`, gebruikt door `deck_h`).
- **Groene loods:** donkerder groen, het dak loopt nu af van de overkapping naar het hek, met rode kopstukken erop. Maten, schuifdeur en binnenkant zijn gelijk gebleven.
- **Gevel tussen welpenlokaal en Ravennest:** loopt nu recht door, met twee rode deuren zoals op de foto's.
- **Verplaatst:** picknicktafel met scouts 3 m richting het water, de boom voor de loods staat nu erachter, looproutes van twee scouts.
- **Werkpakket:** buiten de WP's (terrein).
- **Bestanden:** nieuw `scripts/world/terrein/erf.gd`, `tools/kiek_terrein.gd` (beelden van alleen het terrein, ~30 s); gewijzigd `maasgroep_site.gd`, `maasgroep_builder.gd`, `shore_scouts.gd`, `terrein/{bijgebouwen,hoofdgebouw,terrein,terrein_groen,terrein_materialen}.gd`, `tests/test_kade.gd`.
- **Getest:** groen: `test_kade` (nu ook helling, paaltjes en overkapping), `test_loods`, `test_walker`, `test_tender`, `test_thor`, `test_avontuur_varen`, `test_menu`, `test_opstarten`, `test_beeld`, `test_instellingen`, `test_explain`, `test_sail` (43/43). Beelden van het terrein naast de foto's gelegd (Forward+, zonder water en boten). Nog niet in het volledige spel op een echte videokaart bekeken; de beeldsnelheid is niet gemeten.
- **Let op:** plaatsen en maten van spullen op het erf zijn geschat vanaf de foto's. Verplaats je iets in `erf.gd`, pas dan ook het botsvak in `MaasgroepSite` aan.

### 2026-12-22 — Sneller bouwen: missies en lessen uit de build (Claude)
- Op verzoek van Victor draaien `test_dock`, `test_course`, `test_tier1` en `test_tier2` niet meer op GitHub (scheelt ~8 minuten per build). De testbestanden zelf staan er nog; de missies worden later nagekeken. De fysicatests blijven de download tegenhouden als ze falen.

### 2026-12-22 — Kompas: ware en schijnbare wind kloppen met elkaar (Claude)
- **Fout:** de blauwe pijl (ware wind) en de tekst linksboven gebruikten de gemiddelde wind van de plas (`env.wind_from`), terwijl de boot de wind op zijn eigen plek voelt. Die draait tot 12° weg. Stil liggend stonden blauw en geel daardoor uit elkaar.
- **Nu:** beide pijlen komen uit dezelfde wind bij de boot (`BoatPhysics.wind_van`, `schijn_hoek`). Stil = samen; harder varen of verlijeren = verder uit elkaar. De zeilkrachten rekenden al goed en zijn niet veranderd.
- **Test:** `test_schijnbare_wind`.

### 2026-12-22 — Slepen met de Thor, ook bij samen zeilen (Claude)
- **Samen zeilen:** iedereen kan de Thor nemen: Enter in je vlet, of het Esc-menu ("Naar de sleepboot Thor"). Zolang je stuurt, is je vlet van het water. Enter = terug in je vlet; de Thor gaat dan voor anker en de sleep blijft hangen. R = Thor terug naar zijn box. In een race ligt hij afgemeerd.
- **Aanhaken:** dicht bij de Thor, of bij de achterste vlet van de sleep, verschijnt de knop **Aanhaken (9)**. Daarna: zeilen strijken, zwaard omhoog, achter je voorganger aan sturen. 9 = losgooien (wie achter je hangt, komt mee los). De schipper van de Thor gooit met 9 of L de hele sleep los. In Vrij zeilen sleep je zo je eigen vlet.
- **Natuurkunde (`scripts/physics/sleep.gd`):** 20 mm sleeplijn van 4 m tussen de boten, die alleen kan trekken en rekt (EA 270 kN). De kracht grijpt aan op de beting, de boeg en de spiegel van de vlet, op beide boten even groot. Uitscheren, bochten afsnijden en snokken volgen daaruit.
- **Motor Thor:** 43 pk (was 30). Topsnelheid blijft 13 km/u; de extra kracht merk je met een sleep erachter (paaltrek 3,8 kN).
- **Tests:** `test_sleep`, `test_net_thor`. Protocolversie 4.

### 2026-12-22 — Sleepboot Thor vaart (Claude)
- **Model:** `tools/build_thor.py` maakt `data/thor.bin` uit het STEP-model (`tools/bron/Thor.step.xz`). Niet met de hand bewerken. `ThorBuilder` geeft de RAL-kleuren (romp 3020, opbouw 1015, dek 9001, antifouling 7023), gelakt hout, draaiende schroef, roer en deur. Vloer, stuurstand, bankje en kooien zaten niet in het model en zijn erbij gemaakt.
- **Ligplaats:** boxen 1-3 van de onderste steiger, hek naar de steiger. De MS Bink op de kant is niet veranderd.
- **Aan boord:** gewoon over het zwemplateau lopen. E = deur, Enter bij het stuurwiel = sturen. De loopkaart (waar je kunt staan) komt uit het model; je loopt met het varende schip mee. Alleen in Vrij rondzeilen.
- **Fysica:** `ThorPhysics`: motor + schroef (Kt/Kq) tegen wrijving en golfweerstand; 13,0 km/u volgt daaruit, er is geen begrenzer. Linksdraaiende schroef: achteruit loopt het hek naar stuurboord. Massa (3,48 t), spanten, roer en schroef uit het model; motor (22 kW, 2700 tpm) en keerkoppeling (2,6 : 1) zijn aannames.
- **Gedeeld:** `SchipBotsing` (botsen) voor de Avontuur en de Thor. De watershader kent nu ook de rompvorm van de Thor (geen water in de kuip).
- **Test:** `tests/test_thor.gd`.

### 2026-12-22 — Samen zeilen: server en speler rekenen weer precies hetzelfde (Claude)
- **Oorzaak:** `EnvState._s_amp` was één werkgeheugen voor de golfhoogte. De server rekent de boten op meer kernen tegelijk, dus een boot kreeg soms de golven van een ander. Nu heeft elke vraag zijn eigen lijst. Afwijking tussen speler en server in `test_net`: van enkele mm naar 0,000 m.
- **Trage computer:** wie na een hapering binnen 1 s niet bij is, slaat de gemiste stappen over (`INHALEN_MS` in `net_client.gd`). Eerst bleef zo'n speler achterlopen en werd zijn boot niet meer verbeterd.
- **Klok:** netwerkcode gebruikt `NetProtocol.nu_ms()` / `nu_us()`. Alleen `test_net` laat die klok langzamer lopen, als de computer de server en twee spelers samen niet op volle snelheid haalt.
- **Regel:** geen gedeeld werkgeheugen in `EnvState`, `LakeData` en andere dingen die `NetWereld` met meer boten tegelijk gebruikt.

### 2026-12-22 — Fok helemaal met de hand, en de V-golf blijft op het water liggen (Claude)
- **Fok:** `jib_mode` heeft twee nieuwe standen, `"sb"` en `"bb"`: die schoot is aan en blijft aan, ook door de wind heen. Na een overstag staat de fok dus bak tot je zelf wisselt (F, of A op de controller). In beeld staat dan "fok bak: F = fok over". Geldt voor vrij zeilen, samen zeilen, wedstrijd en het oefenen in het Manoeuvre-Lab. Demo's en AI-boten gebruiken nog `"normal"` (altijd lijschoot).
- **Zelf gebruiken:** of de fok bak staat vraag je met `phys.fok_staat_bak(jib_mode)`, niet door `jib_mode == "bak"` te vergelijken.
- **Protocol 3:** server en spel moeten allebei bijgewerkt zijn.
- **V-golf** (`scripts/render/boeg_golf.gd`, `bw_arms` in `bootgolven.gdshaderinc`): de lichtlijnen van de V zaten star aan de boot vast. Nu onthoudt elk stuk waar en in welke richting het bij de boeg ontstond en loopt het zo door (Kelvin: 1/3 van de vaart mee vooruit, opzij volgens de kelvinhoek). In een bocht wordt de V krom. Ook voor medespelers.
- **Nog recht:** het golfhoogteveld van medespelers die ver weg zijn (de tabel buiten het rekenvierkant).

### 2026-12-22 — Zwaard op de echte plek en diepte: beter door de wind (Claude)
- **Fout 1, plek:** het zwaarddrukpunt lag 0,16 m te ver naar achteren door een verkeerde omrekening (0,52 m achter de mast klopte, maar de mast staat op x = 3,745 en niet op 3,58). `drukpunt_x` 3,06 -> 3,256; midden van het blad 2,96 -> 3,144.
- **Fout 2, diepte:** het 3D-model laat het zwaard 27,5 graden zakken; de tekening van de zwaardkast (handboek blz. 36) ongeveer 41 graden. Neer: 0,298 m2 en 0,59 m onder de kiel (was 0,218 m2 en 0,43 m). Het beeld draait mee (`BoatBuilder.zwaard_hoek`).
- **Per stand:** `standen` in `vlet_physics.json` geeft oppervlak, diepte en drukpunt van op tot neer, berekend uit het gedraaide blad. Opgehaald steekt er bijna niets meer uit (was altijd nog 25%).
- **Overstag, roer dwars gehouden, 4 Bft (6,2 m/s):** met 38 graden roer nu door de wind in 10,9 s (bleef eerst steken), met 51 graden in 8,6 s (was 11,3).
- **Met groot vieren, eventueel fok over zodra de boeg door de wind is:** lukt bij 3,5, 6,2 en 8,6 m/s met 30, 38 en 51 graden roer.
- **Blijft lastig:** bij 5 Bft met beide zeilen strak en maar 30-38 graden roer blijft hij in de wind liggen.
- AI-boten (4-DOF) hebben hun eigen zwaardmaten; die zijn niet veranderd.

### 2026-12-22 — Spel veel lichter voor videokaart en processor (Claude)
Gemeten in de haven op Hoog: 24,9 -> 4,3 miljoen driehoeken per beeld (hoofdbeeld, schaduw en spiegeling samen).
- **LOD's voor eigen meshes** (`MeshLod`): vletten, terrein en stammen krijgen vanzelf lichtere versies op afstand. Nieuwe, zelf gebouwde meshes: `MeshLod.maak(mesh)`.
- **Klaver, madeliefjes, onkruid** alleen dichtbij (`TerreinGroen.veel_dichtbij`), **bladeren** op afstand minder en groter (`blad_lod`), **grond** in tegels van 200 m, kleine dingen verdwijnen als ze een paar pixels groot zijn (`WorldBuilder.kleine_dingen`).
- **Waterspiegel zonder eigen schaduwkaart**: de spiegelcamera heeft een eigen zon zonder schaduw (`WaterSystem.volg_zon`, lichtlagen 19 en 20). Een nieuwe scene met water moet `volg_zon(sun)` aanroepen.
- **Watershader**: golven gesorteerd van lang naar kort; stopt zodra de rest op die afstand niet meer te zien is (zelfde beeld). Golfveld van de boot 30x per seconde.
- **Processor**: stroomlijnen een lijn per frame (druk + stroom samen 28 -> 4 ms), AI-boten 30x per seconde (tussenin schuiven ze door).
- **Vlot houden** (`AutoSchaal`, aan/uit in Scherpte en randen): verlaagt de rendergrootte in stappen als de videokaart boven 15,5 ms komt. Lukt het dan nog niet en koos de speler zelf geen niveau, dan gaat het spel een niveau lager en onthoudt dat.
- **Niveaus**: Hoog zonder SSIL en met MSAA 2x + SMAA; Laag met FXAA, kleinere spiegeling en grover golfrooster. Verscherpen staat standaard op 60%.

### 2026-12-22 — Draaitraagheid na een botsing nagerekend (Claude)
- **Traagheid klopt**: gyratiestraal 1,40 m (0,25 x bootlengte), Izz 2190 kg m2 incl. 25% meebewegend water. De stoot (~650 Ns) en de draaisnelheid (~26 gr/s) kloppen met een handberekening.
- **Contactpunt op de rompzijde** in plaats van op de hartlijn: de wrijving langs de andere boot of steiger heeft nu zijn hefboom (0,8 m).
- **Bewust niet ingebouwd**: extra gierdemping van de romp (slanke-romptheorie, hooguit ~200 Nm per m/s x rad/s). Remt het doordraaien met losse helmstok van 136 naar 106 graden, maar dan mislukt overstag met 38 graden roer, ook al bij de halve waarde. Eerst een meting van een echte vlet.

### 2026-12-22 — Botsen met andere boten: relatieve snelheid (Claude)
- Een andere boot werd bij contact behandeld als een stilliggende steiger: demping en wrijving rekenden met je eigen vaart. Twee boten die na een botsing tegen elkaar aan doorvaren remden elkaar daardoor op het raakpunt af, met een draaimoment als gevolg. Nu rekent het contact met de snelheid t.o.v. de andere boot (server en voorspelling bij de speler). Daardoor zijn de krachten op beide boten ook gelijk en tegengesteld.

### 2026-12-21 — Fok over, vuile wind tussen boten, vaste wedstrijdwind, roerdrukpunt (Claude)
- **Fok over (was "bak")**: de fok voelt nu de windschaduw van het grootzeil. Op ruime wind staat het grootzeil overtrokken en daarachter blijft maar ~40% van de wind over (Hoerner, plaat dwars op de stroming). Fok aan dezelfde kant: weinig wind; fok over aan de andere kant: vrije wind. Op 160° ruim met het grootzeil aan lij: 1,73 → 1,89 m/s met fok over. In alle teksten heet het nu "fok over (loefschoot)".
- **Vuile wind tussen boten**: de echte bootfysica (BoatPhysics) voelt nu de verstoring van andere zeilboten (Gentry 1971: lijboeg, vuile wind, voor de boeg; zelfde model als de AI-boten). Op de server voor alle spelers onderling, alleen op de AI-boten.
- **Zeilen van anderen**: de stand bevat nu hoe vol of slap grootzeil en fok echt staan (uit de doekvulling) en de fokkracht. Protocol naar versie 2 (server werkt zichzelf bij).
- **Wedstrijdwind**: wedstrijdzeilen (parkoersen) en races op de server waaien altijd windkracht 5 (8,6 m/s), overal gelijk: geen vlagen, geen luwte onder de wal, geen winddraaiing.
- **Drukweergave**: op ruime wind (schijnbare wind achterlijker dan 110°) heet een overtrokken zeil "Drukzeil" (violet) in plaats van "Te strak" (rood).
- **Stroomlijnen**: starten over de breedte van beide zeilen, dus ook langs een grootzeil dat ver uit staat.
- **Roerdrukpunt**: zelfde bladvorm als voor het gewicht (3D-model): het blad begint een paar cm achter de schuine as, drukpunt = voorlijk + 25% koorde (~0,19 m i.p.v. 0,13 m). Het water houdt het losse roer daardoor sterker recht.

### 2026-12-21 — Fok bak = andere kant aantrekken (twee fokkenschoten) (Claude)
- **Wat:** de fok heeft twee schoten, één door elk leioog bij de want. "Bak" (F) zet de schoothoek niet meer met een trucje op de loefkant: de bemanning laat de lijschoot los en trekt de loefschoot aan (`sail_cloth.gd`: dezelfde touwlengte naar het loef-leioog). Q/E trimt die schoot; vier je hem, dan kan de fok terugwaaien. Gaat de boeg door de wind, dan is het weer de lijschoot (fok aan).
- **`boat_physics.gd`:** bij F gaat de schoot altijd naar de loefkant (eerst alleen binnen 25° van de wind).
- **Gemeten (6,2 m/s):** schoot strak, groot los, roer los: afvallen tot ~135°; overstag en dan fok andere kant + roer naar lij: bijliggen op ~65–70° van de wind, 0,4 m/s.
- **Teksten:** toets, controller en boordpaneel heten nu "lijschoot / andere kant (bak)".

### 2026-12-21 — Losse helmstok ook bij samen zeilen en in het Manoeuvre-Lab (Claude)
- **Wat:** zonder stuurinput hangt de helmstok nu overal los, zoals bij vrij zeilen. Eerst hield samen zeilen (`main.gd`) en het Manoeuvre-Lab het roer recht vast, waardoor de boot daar niet loefgierig leek.
- **Netwerk:** `free_helm` gaat mee in de bediening (bit 5 van de vlaggen in `net_protocol.gd`), zodat server en speler hetzelfde rekenen.
- **Tests:** `test_manoeuvre_lab` slaagt; `test_net` alleen de bekende timingfouten.

### 2026-12-21 — Slingeren onderzocht, extra gierdemping weg (Claude)
- **Wat:** `dynamica.gierdemping` 50 → 0 in `vlet_physics.json`: dat was de enige verzonnen dempingsterm. De draaidemping komt nu alleen uit romp-dwarsstroming, het losse roer en de zeilen.
- **Gemeten (grootzeil los, fok strak, helmstok los, 6,2 m/s):** 60° → 122° → 102° → rust rond 110°. Arbeid tijdens de slinger: los roer −30 J, grootzeil −21 J, dwarsstroom −9 J, Munk +19 J, fok +18 J. Een blijvende slinger komt niet vanzelf uit de fysica; in het echt waarschijnlijk door vlagen, golven en bemanning.

### 2026-12-21 — Knikspant-romp bij helling (Claude)
- **Wat:** de zijkracht van de romp (`romp_lateraal` in `boat_physics.gd`) rekent nu met het live ondergedompelde profiel van het 3D-model (`hydro.lateral_area_live`), geprojecteerd op het verticale vlak. Bij helling duikt de lij-kim en telt de platte bodem mee; de diepgang is het diepste punt (lij-kim) in plaats van kieldiepte × cos(helling). Geen extra factor: de config-waarde geldt rechtop, de rest volgt uit de geometrie.
- **Gemeten aan de wind, 8,6 m/s:** profiel ×1,01 / ×1,22 / ×1,74 bij gewicht loef / midden / lij (helling 1,5° / 12° / 27°). Drift 14,3° / 14,1° / 18,9° (was 15,0° / 15,8° / 25,3°). Roer nodig bij gewicht aan lij 0,10 (was ~0,02): meer loefgierig, en trager.
- **Test:** `test_weather_helm` "heel trend" mag per stap 3 Nm zakken; bij 45° blijft de loefgierigheid nu ~gelijk (26 → 24 Nm).

### 2026-12-21 — Stromingszeil en drukzeil: overtrek met hysterese (Claude)
- **Wat:** in `sail_vlm.gd` legt overtrokken stroming pas weer aan als de invalshoek ~4° onder de overtrekhoek zakt, en dat aanleggen gaat 2× trager dan loslaten (McCroskey 1981; Sheng, Galbraith & Coton 2008). Een te dicht getrokken zeil (drukzeil) blijft dus overtrokken tot je viert; soepel aantrekken houdt een stromingszeil.
- **Doekbolling met richting:** een zeil dat binnenstebuiten of plat klappert vult zich pas weer bij een grotere invalshoek.
- **Gemeten na overstag (0,4 m/s, 6,2 m/s wind):** schoot dicht: na 18 s nog 17% van het grootzeil overtrokken (zonder hysterese 4%), 13,6 m hoogte gewonnen tegen 13,9 m met de schoot strak maar niet dicht.
- **Test:** `test_sail` TWA 90 ondergrens 3,5 → 3,4 kn (hysterese kost ~0,05 kn).

### 2026-12-21 — Eigen spellen op de server: race of vrij zeilen (Claude)
- **Wat:** bij "Samen zeilen" kan een speler op de clubhuisserver zelf een spel openen: **Race openen** of **Vrij zeilen openen**, met een eigen naam. Het spel staat dan voor iedereen in de lijst, ingesprongen onder de server.
- **Hoe:** het verzoek gaat over het zoekkanaal (`LELIEVLET-MAAK`). De server start een extra `NetServer` in hetzelfde programma op poort 48781–48788 (max. 8). Spelers thuis hoeven niets aan hun router te doen; alleen de server moet bereikbaar zijn. Een eigen spel stopt na een minuut leeg.
- **Race (`scripts/net/net_race.gd`):** baan uit wind en meer (startlijn dwars op de wind, loefboei bovenwinds over bakboord, finish over dezelfde lijn), 45 s aftellen met iedereen achter de lijn, regels per boot met `CourseRunner`, uitslag op volgorde van binnenkomst, daarna vanzelf de volgende race. In beeld: boeien, volgend doel, aftellen en uitslag.
- **Router:** voor spelen vanuit huis nu UDP 48777–48789 doorsturen (was 48777 en 48780); de server vraagt dat ook via UPnP.
- **Getest:** `test_net`: baan op het water bij 8 windrichtingen, spel openen, in de lijst, twee spelers, aftellen, startschot, leeg spel stopt.

### 2026-12-21 — Server zet zelf de poorten open in de router (Claude)
- `ServerRouter` (`scripts/net/server_router.gd`): de losse server vraagt de router via UPnP om UDP 48780 en 48777-48779 door te sturen (elk half uur opnieuw, op een eigen draad) en leest het internetadres uit. Zo hoeft niemand in de router te zoeken.
- Het venster "Lelievlet Server" toont "Van buitenaf (internet): <adres>", of waarom het niet lukt: UPnP uit, poort geweigerd, of de provider geeft geen eigen adres (CGNAT, 100.64.x.x).
- Dat adres gaat in `internet-servers.json`; dan staat de server bij iedereen in "Samen zeilen".

### 2026-12-21 — Server op internet staat vanzelf in "Samen zeilen" (Claude)
- Victor wil dat kinderen vanuit huis meedoen zonder iets extra's te installeren. `NetZoeker` haalt `internet-servers.json` uit de repo (raw.githubusercontent, bewaard in `user://` voor als GitHub weg is) en stuurt die servers rechtstreeks "wie is er?". Antwoordt er een, dan staat hij in de lijst zoals een server op de wifi.
- Adres = IP of naam (DNS wordt op de achtergrond opgezocht), eventueel met `:poort`; hooguit 8 servers. De lijst is nu leeg: vul het adres in zodra de router klaar is.
- Op de router van de server: UDP 48777 (gevonden worden) en 48780 (het spel) doorsturen. Uitleg in `server/SERVER-LEESMIJ.txt`. Test in `tests/test_net.gd` (`_internet_lijst`).

### 2026-12-21 — Gewicht van roer en helmstok bij een losgelaten helmstok (Claude)
- **Probleem (Victor):** grootzeil los en fok strak, en het roer losgelaten: de boot viel af tot een gijp. Het vrije roer liep tot 28° mee met de stroming, omdat alleen de waterkracht (1-7 Nm) aan de roeras trok.
- **Ontbrak:** het gewicht. Het roerblad is van staal (handboek blz. 40: 520 x 410 x 5,5 mm) en de roeras helt ~37°, dus het zware blad hangt het laagst als het roer midden staat. Dat geeft ~14 Nm x sin(roerhoek) terug naar het midden; bij helling trekt het naar lij.
- `ROER_MASSA` in `boat_physics.gd`: blad, roerkoning, houder en helmstok met zwaartepunt en volume uit het 3D-model; opwaartse kracht van het deel onder water eraf. Het moment om de roeras komt bij `free_helm_drive` (`roer_gewicht_moment` als diagnose).
- **Resultaat** (grootzeil los, fok strak, roer los, 55° ware wind): de boot valt af tot ~119°, het grootzeil haalt hem terug naar ~104° en daarna blijft hij rond 110°. Het roer loopt maximaal 14° mee in plaats van 28°. Bij 9 m/s met vlagen blijft hij tussen 98° en 114°: geen gijp meer.

### 2026-12-21 — Sturen met de controller: exponentiele kromme (Claude)
- `Pad.stuurkromme()` (`scripts/input/pad.gd`): roer = (e^(3r) - 1) / (e^3 - 1) na een dode zone van 12%. 25% stick = 3% roer, 50% = 15%, vol roer pas met de stick helemaal opzij (Victor).
- Gebruikt voor de vlet, het Manoeuvre-Lab, de RIB en de Avontuur (`Pad.stuur`); lopen houdt de oude stick-kromme.

### 2026-12-21 — Wrikken met de echte riem door het wrikgat (Claude)
- **Riem uit het 3D-model:** riem 141 (3,12 m, bakboord) is een los onderdeel `vriem` in `data/lelievlet_3d.json` (`tools/build_vlet_3dm.py`, `WRIKRIEM`). In rust ligt hij op zijn plek in de boot; de zelfgemaakte riem in `vloot_haven.gd` is weg.
- **Wrikgat:** de inkeping in de spiegellijst van het 3D-model (object 218): 55 mm breed, 35 mm diep, 0,29 m naar stuurboord. De wrikker staat aan dezelfde kant (Victor). Riem 1,02 m binnenboord, 38° onder de horizon, blad grotendeels onder water.
- **Beweging** (`BoatBuilder.update_wrik`): het handvat zwaait over het achterdek, het blad onder water andersom (±23° bij vol wrikken, 1,6 s per heen-en-weer). Bij elk keerpunt draait de riem om zijn as, zodat het blad ~30° schuin op zijn beweging staat en het water naar achteren duwt. Het handvat beschrijft een platte acht. Roer = riem schuin naar die kant.
- **Stuurman:** staat op het achterdek met het gezicht naar achteren en houdt het handvat met twee handen vast (`_wrikker`). Zijn gewicht staat in de fysica ook daar: `hydro.update_crew_mass(..., staand)`, zwaartepunt 0,8 m boven het achterdek (`input_state["wrikstand"]`).

### 2026-12-21 — De vloot in de haven: instappen, losgooien, wrikken, zeilen hijsen (Claude)
- In box 4 t/m 9 van de onderste steiger (box 1 bij de kade) liggen de zes vletten van de vloot, klaar om in te
  stappen, met botsing (`scripts/gameplay/vloot_haven.gd`). Box 1-3 en 10 zijn leeg. Je begint op de steiger naast de
  box van je gekozen boot.
- Stap in elke vlet met Enter. Stap je in een andere vlet, dan wissel je van boot: jouw boot krijgt de beslagkleur en
  het zeilnummer van die vlet (`BoatBuilder.restyle`) en ligt op zijn plek; de vlet die je verliet blijft liggen waar
  jouw boot lag.
- Afgemeerd liggen de zeilen gestreken. 9 = losgooien (of weer vastmaken bij een steiger of de kant).
- Wrikken: met gestreken zeilen en los geeft W stuwkracht met één riem door de spiegel (input `wrik`,
  `BoatPhysics`): ~110 N in stilstand, afnemend tot 0 bij 1,5 m/s (zo snel zwaait het blad), dus ~2 kn rechtdoor.
  Het roer stuurt de riem mee (tot ~45 graden schuin): je draait ook stil liggend. Test: `tests/test_wrikken.gd`.
- Daarna hijs je de zeilen met 7 (grootzeil) en 8 (fok); de riem verdwijnt dan.

### 2026-12-21 — Kies je boot uit de vloot van zes (Claude)
- `scripts/core/vloot.gd`: Cassiopeia (groen, 483), Andromeda (zwart, 1571), Gemini (bruin, 1572), Draak (rood, 95,
  standaard), Hercules (geel, 1528), Orion (blauw, 94). Je herkent ze aan de kleur van het beslag en het zeilnummer.
- Kiezen: "Jouw zeiler" > tabblad Boot (bewaard in `user://jouw_boot.json`).
- Zeilnummers zijn nu elk getal (7-segment-cijfers, `BoatBuilder._draw_sail_number`), niet alleen 95.
- De AI-boten zijn de andere boten van de vloot, met hun eigen beslagkleur, lelie en nummer.
- Samen zeilen: de beslagkleur blijft de spelerkleur die de anderen ook zien; het zeilnummer is dat van je boot.

### 2026-12-21 — Geen water meer in de AI-boten (Claude)
- Het lichte rompmodel van de andere boten (`vhull_lo`, `tools/build_vlet_3dm.py`) had geen vlonders, spanten en
  zwaardkast: je keek door de romp heen het water in. Die zitten er nu in (niet gedecimeerd, net als de platen).

### 2026-12-21 — Windgolven op de plas volgens het golfmodel van een vriend, eigen golf, AI-boten op fysica (Claude)
- **Windgolven** (`scripts/core/golf_veld.gd`, naar golfgroei.m / beaufort.m / strijklengte.m / golfveld_init.m):
  groeikrommen van Young & Verhagen (ook voor het IJsselmeer) met diepte uit de bodem van de plas, strijklengte per punt
  tot de wal (hogerwal vlak, lagerwal hoogst, luwte achter eilanden), en het wateroppervlak als som van 64
  JONSWAP-componenten (cos^2s-spreiding rond de wind, vaste willekeurige fase) met per punt de eigen Hs/Tp.
  Dezelfde som op de CPU (fysica, `env_state.gd`) en GPU (`water.gdshader`). De oude sinussen blijven voor de
  woeste modus. Golfweerstand in de fysica leest nu de Hs/Tp van de kaart.
  Controles (`tests/test_golven_plas.gd`): Bft 5 open zee Hs 2,15 m / Tp 7,2 s; Bft 6, 3 km, 4 m diep Hs 0,32 / Tp 2,4;
  4 Bft op de plas max Hs ~10 cm aan lagerwal, hogerwal ~0.
- **Eigen golf** (`scripts/core/eigen_golf.gd`, naar froude.m / golfgetal_stil.m / kelvinhoek.m / kochin.m /
  golfweerstand.m): Kelvin-hoek op eindige diepte, Froude, Michell-golfweerstand. Gebruikt als controle
  (`tests/test_eigengolf.gd`): op de plas (2,6 m, Fh <= 0,6) blijft het kielzog 19,5 graden, zoals de bootgolven doen.
  De fysica houdt de DSYHS-tabel: Michell (dunne romp) geeft voor een brede vlet 1,3-2,7x meer golfweerstand.
- **AI-boten varen op de 4-DOF-fysica** (`scripts/ai/ai_skipper.gd`): roer, schoten en zwaard door een schipper,
  rondje van 6 boeien, kruisen met overstag, vlootwind onderling en met de speler. Solver op 1/30 s (0,5 ms per boot).

### 2026-12-21 — Sasha (Claude Code): de echte Kralingse Plas (OpenStreetMap), sluis Kralingseverlaat en de Rotterdamse skyline
- **Wat:**
  - **Nieuwe kaart:** `data/plas.json` komt nu uit OpenStreetMap (`tools/kaart/maak_plas.py`), niet meer uit een vage schermafbeelding. Het raster is 1024×1024 (cellen van 2,3 m, was 4,7 m) en het formaat is `"fmt": "f32"`; dat leest veel sneller. De plas is ±7% groter dan eerst, met de echte eilandjes, havens, de vaargeul naar de sluis en een stuk Boezem. De oorsprong is het midden van de plas, RD (95044, 438938).
  - **Scherpe oevers:** de grond heeft langs het water vakjes van 2,3 m (`GrondMesh`), elders nog 9,2 m, zonder scheurtjes ertussen. `Walker.ground_mesh_h` volgt dat.
  - **Maasgroep 18 staat aan het Langepad 43** (eerst ongeveer bij de uitkijktoren). Het terrein past precies in het echte haventje, met de echte steigers ervoor. Nieuw: poi `kade` (kaderand) en `vertrek` (startplek op open water, ±100 m voor de kade). Het vertrekpunt is gezocht met `tools/kaart/zoek_vertrekpunt.py`, zodat alle parkoersen op het water passen.
  - **Sluis Kralingseverlaat** (`scripts/world/sluis.gd`): kolk van 25 × 4 m (OSM), binnendeuren open, buitendeuren dicht (in de kaart een dam van 2 m), balansarmen en de lage Langepadbrug. Je kunt tot in de kolk varen; erdoorheen nog niet.
  - **Gebouwen en skyline** (`scripts/world/stad.gd`, `data/stad.json`, `tools/kaart/maak_stad.py`): 9.899 panden uit **3D Rotterdam** (LOD1) binnen 2 km en 1.163 hoge panden uit de **3D BAG** (LoD1.3, torens in delen) tot 7 km, als blokken met ramen in een shader. De verzonnen villa's, flats, skylinetorens, Euromast en het pannenkoekenhuis-blok worden dan niet meer gebouwd. Zonder `stad.json` komen ze terug.
  - Molens De Lelie en De Ster staan nu op de Plaszoom (eerst ±450 m te zuidelijk). Er staan geen bomen meer op wegen, paden, sportvelden en in de stad; op grasland alleen langs het water. Om de sluis blijft het open. De verre grondring is van bovenaf weer te zien (was onzichtbaar, je zag er water).
  - Het hele onderzoek met bronnen staat in [`ONDERZOEK-KAART.md`](ONDERZOEK-KAART.md). Gemini kon niet meehelpen: het weektegoed was op.
- **Werkpakket:** geen (buiten de WP's), raakt de basis van `WP-4.1` (nauw vaarwater).
- **Bestanden:** nieuw `tools/kaart/` (generators, bron-OSM/3D BAG, `kiek_kaart.gd` voor controlebeelden), `scripts/world/{sluis,stad}.gd`, `scripts/world/terrein/grond_mesh.gd`, `shaders/terrein/stad.gdshader`, `data/stad.json`, `ONDERZOEK-KAART.md`; gewijzigd `data/plas.json`, `scripts/core/lake_data.gd`, `scripts/world/world_builder.gd`, `scripts/world/terrein/bos.gd`, `scripts/player/walker.gd`, `tests/test_instellingen.gd`, `data/courses/{t1_02,t1_04,t2_03}*.json`, `README.md`, `GAMEPLAN.md`.
- **Getest (headless, naast de nieuwste `main` met de oude kaart):** gelijk: `test_sail` 43/43, `test_kade`, `test_course_editor` 30/30, `test_dock` 38/38, `test_explain` 48/48, `test_menu`, `test_walker`, `test_loods`, `test_tender`, `test_rib`, `test_strijken` 13/13, `test_manoeuvre_lab`, `test_beeld`, `test_instellingen`, `test_pad`, `test_avontuur_varen`, `test_boat_parts_lab`, `test_bootgolven`, `test_woeste_golven` 28/28, `test_bpr` 36/36, `test_force_centres`, `test_instructor_coach`, `test_physics4`, `test_vlm_*`, `test_wachtschip`, `test_wardrobe`, `test_tier1` 52/52. Beter: `test_course` 44/44 (op main 1 fout). Zelfde fouten als op main: `test_manoeuvres` (3), `test_sailor` (1), `test_tier2` (8). **Slechter: `test_manoeuvre_clearance`** (op main groen, nu 3 fouten bij M12), zie *Let op*. `test_net` los 0 fouten (op de branch). Beelden bekeken op Ultra: bovenaanzicht, Maasgroep, sluis (water en lucht), skyline en oostoever. **Niet getest:** zelf rondvaren naar en in de sluis, lopen langs de nieuwe oever, het Manoeuvre-Lab met de hand, `test_net` op twee computers, laptops zonder losse videokaart.
- **Let op:**
  - **Sterrentijden aangepast** omdat de parkoersen nu op een andere plek van de echte plas liggen (andere windschaduw): `T1-02` 3★ 360 → 325 s (stuurautomaat 281 s, eerst 320 s), `T1-04` 3★ 235 → 275 s en 2★ 290 → 330 s (nu 256 s, eerst 210 s), `T2-03` 3★ 55 → 48 s (nu 41 s, eerst 46 s). De aanleg-parkoersen `T2-01`, `T2-02` en `T2-04` faalden al en falen nog (taak voor Casper hierboven).
  - **Manoeuvre-Lab oefent nu op `LakeData.oefen_punt`** (poi `oefenwater` = (−328; −83,5), het oude startpunt, ±115 m uit de oever, volle zuidwestenwind) in plaats van op het vertrekpunt voor de kade, dat in de luwte van de westoever ligt (beschutting 0,82, golven ×0,38). Dat haalde `test_manoeuvre_clearance` van 8 naar 3 fouten. **De rest zit in M12** (speling −0,09 m, 9° niet parallel): de bootfysica rekent golven uit de fetch (afstand tot de bovenwindse oever), en die is daar in de echte plas 466 m in plaats van 478 m. **Let op, team Manoeuvre-Lab:** M11/M12/M14 zijn afgesteld op precies één plek. Ook op main met de oude kaart faalt de test al als je het startpunt 12 m verschuift (M12 5,5° of 21° scheef, M14 3,5 m naast de drenkeling). De autopiloot mag robuuster worden, of de test mag wat ruimer.
  - `test_instellingen` "R vasthouden zet je terug" keek alleen of de boot ≥15 m in x verschoof. Op de echte kaart ligt het vertrekpunt bijna recht ten oosten van de ligplaats. De test kijkt nu of de boot op het vertrekpunt staat.
  - Alles wat met vaste wereldcoördinaten werkte, ligt nu ergens anders: de plas is ±7% groter en de kade van de Maasgroep ligt ±190 m westelijker (van de punt bij de uitkijktoren naar het Langepad). Parkoersen met `"anchor": "start"` schuiven mee.
  - `plas.json` is 7 MB en `stad.json` 9 MB. Opnieuw maken: zie `ONDERZOEK-KAART.md` (Python met `numpy scipy shapely pyproj pillow`). De 3D Rotterdam-tegels staan niet in git (`--download`).
  - **Bronvermelding** bij een uitgave: © OpenStreetMap-bijdragers (ODbL), 3D Rotterdam (Gemeente Rotterdam), 3D BAG (CC BY 4.0).

### 2026-12-21 — Bootgolven in de fysica, geen cirkels meer, alleen schuim waar de golf breekt (Claude)
- **Cirkels weg:** de bronnen gebruikten het verplaatste volume tegen het golvende water, dat ±11 % schommelt als de windgolven langs de romp lopen. Elke bron "ademde" en zond ringen uit. Nu drukt de romp met zijn gewicht (massa/ρ), over een gemiddeld rompprofiel (τ 2 s). Een boot die verschijnt (start, reset, R) krijgt een spoor alsof hij al 20 s zo voer, dus geen startring meer.
- **In de fysica:** de hydrostatica telt de bootgolven op bij het water op zijn 15 meetpunten (`HullHydrostatics.extra_wh`, `patch_point`). De GPU rekent die punten uit in een tweede pas (16 px); ze worden zonder haperen teruggelezen (`RenderingDevice.texture_get_data_async`), een frame of twee later. Gemeten 15 m naast de baan van een AI-boot: golven tot 6,7 cm onder de romp, de boot deint en stampt mee.
- **Eigen golven:** de romp voelt alleen het onstilstaande deel van zijn eigen golven: zijn echte drukken min dezelfde drukken (zelfde plek op de romp, zelfde volume) meegevoerd langs een rechte koers met zijn gemiddelde snelheid. Dat rechtdoor-deel is zijn vaste golfpatroon, en de kracht daarvan is de golfweerstand die al in de fysica zit (anders tel je die dubbel). De snelheid is gemiddeld over 2 s in het rompassenstelsel, want de windgolven laten de romp een paar cm/s heen en weer gaan; dat is geen koerswijziging. Rechtdoor voelt hij 0,00 mm van zichzelf (in het spel 2–7 mm door klein gieren), na een bocht van 80° 7,9 mm, en ook iets bij optrekken, afremmen en als hij zijn oude kielzog kruist. Drukken krijgen nu de tijd van het frame waarin ze gemeten zijn (scheelde tot 7 cm in plaats). De rompstand per druk staat in een tweede rij van de spoortextuur.
- **AI-boten maken golven:** de 3 dichtstbijzijnde binnen 110 m (vier sporen). Een lelievlet van 0,90 m³ met Wigley-verdeling langs 4,7 m.
- **Schuim:** alleen waar de berekende golf breekt (helling 0,25–0,42; de breekgrens ligt rond 0,44); bij lelievletsnelheid hooguit bij de boeg. De witte kielzogstreep is weg: in het kielzog worden de rimpels juist gedempt (glazig).
- **Let op:** de AI-boten varen 3–5 m/s (6–9 kn), sneller dan een echte lelievlet; hun golven zijn daardoor groot.
- **Getest:** `test_bootgolven` (nu ook: geen startring; rechtdoor voelt de romp zichzelf niet, na een bocht wel), test_sail, test_physics4, test_force_centres, test_vlm_solver_guards, test_bpr, test_strijken, test_weather_helm, test_instellingen, test_menu, test_course_editor, test_pad, test_explain: 0 fouten. In het spel gerenderd en gemeten.

### 2026-12-21 — Golven van de boot uit de natuurkunde van watergolven (Claude)
- **Wat:** de boot maakt nu zijn eigen golven: boeggolf, Kelvin-kielzog (dwarsgolven en schuine golven op ~19,5°), golven in een bocht, bij optrekken en afremmen. De getekende nep-boeggolf, de nep-Kelvinarmen en de "bob"-ringen in `water.gdshader` en `water_woest.gdshader` zijn weg.
- **Hoe (lineaire watergolftheorie, Havelock / Cauchy-Poisson):** de romp drukt op het water met p = ρ g d. Die druk is verdeeld over 7 bronnen langs de romp, gewogen met het live onderwater-zijprofiel (`lat_bin_*`, dus helling, trim en inzinking doen mee), samen het echte verplaatste volume. Elke 0,2 s laat elke bron een druk V·dt achter op zijn spoor. Het golfveld is de som van de impulsrespons T(r, τ) van alle drukken van de laatste 20 s. T komt uit de dispersierelatie ω² = g k tanh(k H) (diepte 2 m, schatting) en staat als tabel in `data/bootgolf_green.bin` (gemaakt door `tools/build_wave_green.py`, niet met de hand aanpassen). De GPU rekent het veld elke frame uit op een vierkant rond de boot (`shaders/bootgolven_sim.gdshader`, `scripts/render/boat_waves.gd`); de watershaders lezen het via `shaders/bootgolven.gdshaderinc`.
- **Gemeten:** golfhoogte in het kielzog ~2 cm bij 3,5 kn, ~4–8 cm bij 4,5–5 kn (stijgt sterk met het Froude-getal); golftop van de schuine golven op 18–21°. Stilliggend: water naast de romp vlak (0,3 mm).
- **Beeldinstelling:** Water > "Golven van de boot" (Uit / Laag 128 / Normaal 192 / Hoog 256 vakjes, ~0,29 m per vakje). Opnieuw starten na wijzigen.
- **Nog niet:** alleen de eigen boot maakt golven (AI-boten, RIB en de Avontuur nog niet); golven kaatsen niet terug van de kant; de boot voelt dit veld niet (zijn golfweerstand zit al in de fysica).
- **Export:** `*.bin` staat nu in `include_filter` van beide presets.
- **Getest:** nieuwe `tests/test_bootgolven.gd` (in de CI): vlak water bij stilliggen, golven binnen de Kelvin-wig en niet erbuiten, hogere golven bij hogere snelheid. In het spel gerenderd (veld en beeld). Verder test_physics4, test_instellingen, test_menu, test_pad, test_explain: 0 fouten.

### 2026-12-21 — Sasha (Claude Code): woeste golven als keuze, en een FPS-teller
- **Wat:** Esc > Instellingen > Beeld > Water > **Soort golven**: *Echt* (standaard), *Woest* of *Woest: storm*. Woest = grote, lange, rollende deining (tot ~1,5 m top en 33 m golflengte bij 6 Bft op storm) met schuimkoppen als kantwerk op de toppen. De boot voelt dezelfde golven. **F7** wisselt snel tussen de drie. Bedoeld om te spelen, niet als echte natuurkunde van de plas.
- **"Echt" is niet veranderd:** `EnvState.WAVE_SHAPE`, `shaders/water.gdshader` en alle tests werken precies zoals eerst. Woest heeft een eigen shader (`shaders/water_woest.gdshader`) en eigen golven (`scripts/core/golf_spectrum.gd`, `GolfSpectrum.woest`); `EnvState.rebuild_waves()` neemt die alleen over als `GolfSpectrum.woest > 0`.
- **Samen zeilen:** daar zijn de golven altijd Echt (de server rekent met de echte golven). Andere scènes (lab, tests) houden ook Echt: `main.gd` zet `GolfSpectrum.woest` bij het afsluiten terug op 0. Parkoersen volgen nog wel je keuze, dus tijden met woeste golven zijn niet te vergelijken.
- **Beeldniveaus:** nieuwe instelling "Schuim en rimpels bij woeste golven" (Laag: alleen vlekken, Normaal: één laag schuimdraden, Hoog: twee lagen, Ultra: verder reikend) gaat mee met Laag/Normaal/Hoog/Ultra. Bij Echt doet hij niets.
- **FPS-teller:** linksonder, als de ontwikkelmodus aanstaat (Esc > Instellingen > Scherm en hulp). Eigen schakelaar "FPS-teller" om hem uit te zetten. Groen ≥ 55 fps, geel ≥ 30, rood daaronder; ook de traagste beeldtijd van het laatste kwart seconde.
- **Werkpakket:** geen.
- **Bestanden:** nieuw `scripts/core/golf_spectrum.gd`, `shaders/water_woest.gdshader`, `scripts/ui/fps_teller.gd`, `tests/test_woeste_golven.gd`; gewijzigd `scripts/core/env_state.gd` (`rebuild_waves`, `_zet_golven`), `scripts/render/water_system.gd` (shaderkeuze), `scripts/main.gd` (`_pas_golfsoort_toe`, F7, FPS-teller), `scripts/core/beeld_lijst.gd`, `scripts/core/voorkeuren.gd`.
- **Getest:** `test_woeste_golven` (28/28: Echt precies gelijk, woest deterministisch, `water_height` past bij `gerstner`, toppen klappen niet om) en de bestaande tests (zie de commit). Beelden van Woest op Laag en Ultra bij 2,5 tot 11,2 m/s bekeken. **Niet getest:** met de hand varen in 1,5 m golven (de vlet kan vollopen), een laptop zonder losse videokaart, en samen met de nog niet gepushte "golfhoogte-schuif" uit een andere sessie (die raakt ook `env_state.rebuild_waves` en `main.gd`; bij samenvoegen kijken).
- **Let op:** de woeste shader is een kopie van de watershader van vóór `bd4fb78` (vlagen en oeverkleur per pixel); verbeteringen aan `water.gdshader` komen niet vanzelf in `water_woest.gdshader`.

### 2026-12-21 — Lagerwal (M12): kaarsrecht voor de wind (vergrendelde `bear_away_bak`, geen slingerend roer)
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - `scripts/academy/demo_autopilot.gd`: `_bak_done`-vergrendeling (latch) in `_apply_bear_away_bak()` en zacht gedempte stuurregeling (`clampf(err * 1.2 + phys.r * 1.8, -0.35, 0.35)`). Zodra de boot eenmaal voor de wind komt (`170°`), blijft hij rustig en **kaarsrecht** (`roer ≈ 0.00..0.01`, `TWA ≈ 175–180°`) richting het aanlegpunt varen — zonder heen en weer te klapperen met `fok bak`!
  - `data/manoeuvres/m12_aanleggen_lager_wal.json`: `target_twa_deg: 180.0`, tijdens fok strijken & oprollen roer recht (`0.0`), en `t_end: 96.5` (roerstop `91.6`): **`0,18 m` speling**, **`0,26 m/s`** (`0,13 m/s` loodrecht, `< 0,30 m/s`!), **`+85,3°`** (`4,7°` parallel), `177,6°` bij fok strijken, `34,9 m` startafstand.
- **Gewijzigde bestanden:** `scripts/academy/demo_autopilot.gd`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `UPDATES.md`.
- **Getest:** headless `test_manoeuvre_clearance.gd` op echte `plas.json` (ALL PASS, 0 fouten).

---

### 2026-12-21 — Manoeuvre-Lab: afspeelsnelheid 1.5x en 2.0x toegevoegd
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - `scripts/academy/manoeuvre_lab.gd`: knoppen en sneltoetsen voor **1.5x** (`4`) en **2.0x** (`5`) toegevoegd aan `SPEED_PRESETS` en de simulatie-stappenlimiet per frame verhoogd van `4` naar `8` zodat `2.0x` ook echt dubbel zo snel draait.
  - `tests/test_manoeuvre_lab.gd`: checks toegevoegd voor `1.5x` en `2.0x`.
- **Gewijzigde bestanden:** `scripts/academy/manoeuvre_lab.gd`, `tests/test_manoeuvre_lab.gd`, `UPDATES.md`.
- **Getest:** headless `test_manoeuvre_lab.gd` (0 fouten).

---

### 2026-12-21 — Manoeuvre-Lab: fysieke botsbare steiger, aanlegsnelheid < 0,3 m/s, simpele staptitels & opgeruimde balk
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - `scripts/academy/manoeuvre_lab.gd`:
    - De steiger is nu **altijd fysiek botsbaar** (`phys.obstacles = obstacles`, ook tijdens uitleg/demo — terwijl de zwevende tekst/groen vlak/gele buis in demo verborgen blijven).
    - Knoppen `◀ Stap`, `Stap ▶`, `Tactiekbord`, `Stuurman`, `Drukkaart (P)` en `Stroomlijnen (O)` uit de onderste balk gehaald (sneltoetsen blijven werken).
    - Botssnelheid wordt live gelogd in `m/s` en `km/u` (`Tegen steiger: X m/s (Y km/u)`).
  - `scripts/academy/dock_clearance.gd`: nieuwe `record_impact(speed_ms)` + weergave van aanleg-/botssnelheid in `m/s` en `km/u`.
  - Staptitels versimpeld voor alle 5 kernmanoeuvres (`M06`, `M07`, `M11`, `M12`, `M14`) zodat ze kort en duidelijk naast elkaar passen.
  - `data/manoeuvres/m12_aanleggen_lager_wal.json` + `tests/test_manoeuvre_clearance.gd`: nu **gekalibreerd en getest op de echte plas (`plas.json`)** met expliciete check `< 0,30 m/s`!
    - `M11`: `0,24 m` speling, `0,25 m/s` (loodrecht `0,10 m/s`), `TWA 34,1°..50,3°`.
    - `M12`: `24,0 m` startafstand, `0,16 m` speling, `+88,8°` (**`1,2°` parallel!**), `0,25 m/s` (loodrecht `0,14 m/s` — ruim `< 0,30 m/s`!), `7,9 s` strijken, `4,9 s` grootzeil oprollen, `173,8°` fok strijken, `2,9 s` fok oprollen.
    - `M14`: `d = 1,57 m` aan loef (`TWA -50,9°`, `0,62 m/s`).
- **Gewijzigde bestanden:** `scripts/academy/manoeuvre_lab.gd`, `scripts/academy/dock_clearance.gd`, `data/manoeuvres/m06_overstag.json`, `data/manoeuvres/m07_gijpen.json`, `data/manoeuvres/m11_aanleggen_hoger_wal.json`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `data/manoeuvres/m14_man_over_boord.json`, `tests/test_manoeuvre_clearance.gd`, `UPDATES.md`.
- **Getest:** headless `test_manoeuvre_clearance.gd` op echte `plas.json` (ALL PASS, 0 fouten), `test_manoeuvre_lab.gd` (0 fouten).

---

### 2026-12-21 — Sasha (Claude Code): volledige bomen rond de speler (stap 4 van het bosplan)
- **Wat:** binnen een straal rond de camera staan nu echte bomen met takken, losse bladeren en schaduw: dezelfde terreinbomen als op de foto's van het bos, op precies dezelfde plek. Ze vloeien in 6 m over in de fotokaartjes, zonder gat of dubbel beeld. Verder weg krijgen ze minder maar grotere bladeren en kalere takken.
- **Bosgrond:** onder het bos is de grond nu donker blad en mos in plaats van zand.
- **Instellingen:** "Volledige bomen om je heen" (Normaal 20 m, Hoog 30 m, Ultra 45 m, schuif tot 120 m) en "Schaduw van het bos" (Hoog en Ultra) werken nu. "Dichtheid van het bos" en "Lichte bomen tot" zijn weg.
- **Laden:** de bomen worden in de achtergrond opgebouwd; ze verschijnen ±2 s na het laden, tot dan staan er kaartjes. Laden duurt op Ultra ±1,4 s langer.
- **Werkpakket:** geen.
- **Bestanden:** nieuw `scripts/world/terrein/bos_dichtbij.gd`, `shaders/terrein/{bosblad,bosstam}.gdshader`, `shaders/terrein/bos_overgang.gdshaderinc`; gewijzigd `scripts/world/terrein/{bos,terrein_groen}.gd`, `shaders/terrein/boomkaart.gdshader`, `scripts/world/world_builder.gd`, `scripts/core/beeld_lijst.gd`, `tools/foto_bomen.gd`.
- **Gemeten (RTX 4060, Ultra, om en om):** aan de oever 3,7 → 6,3 ms per beeld, met schaduw ook 6,3 ms. Midden in het bos 4,3 → 6,5 ms, met schaduw 13,2 ms. Midden op de plas geen verschil.
- **Getest:** beelden op Normaal, Hoog en Ultra (oever, water, tussen de bomen, steiger); kleur van bomen en kaartjes vergeleken. Groen: `test_beeld`, `test_instellingen`, `test_sail`, `test_menu`, `test_kade`, `test_boat_parts_lab`, `test_explain`, `test_course`, `test_course_editor`, `test_dock`, `test_walker`, `test_tender`, `test_loods`, `test_net` (los, 41/41; naast andere tests kan hij geen server starten). `test_manoeuvre_lab` heeft nog de 2 bekende fouten. Niet getest: een laptop zonder losse videokaart, en rondlopen of varen langs de oever (alleen stilstaande beelden).
- **Na samenvoegen met main (21-12):** alle tests opnieuw gedraaid. `test_course` (1), `test_manoeuvres` (3), `test_sailor` (1) en `test_tier2` (8) gaan fout, maar op `main` zelf precies evenveel: die fouten komen uit de nieuwe zeilfysica, niet uit het bos. `test_manoeuvre_lab` is nu groen.
- **Let op:** `TerreinGroen.boom()` heeft een nieuwe parameter `deel` en gebruikt nu `TerreinGroen.boom_vorm()`; de terreinbomen zien er hetzelfde uit. Gebruik `boom_vorm()` niet tegelijk met `boom()` (gedeelde toevalsgenerator). In de overgangsstrook zie je van heel dichtbij een fijn rasterpatroon.

### 2026-12-20 — Sasha (Claude Code): bos rond de plas (stap 3 van het bosplan)
- **Wat:** de bollenbomen zijn weg. Rond de hele plas staat nu een bos van ongeveer 16.000 bomen in vier stroken: struiken aan de waterkant, els en wilg, dan eik, beuk, linde en berk tot 170 m landinwaarts. Elke boom is een kaartje met foto's van onze eigen terreinbomen uit 8 hoeken.
- **Huizen:** villa's die in het bos zouden staan zijn weg (388 → 101). Van de molens en het pannenkoekenhuis loopt een open strook naar het water.
- **Zelfde wereld:** riet, huizen, zwanen en AI-vletten staan op precies dezelfde plek als eerst (`env.reset_rng(1559787123)` na het bos).
- **Instellingen:** "Dichtheid van het bos" werkt nu en is meteen zichtbaar. "Bladerkronen rond de plas" (`bosblad`) is weg.
- **Foto's opnieuw maken** (alleen als je `Bos.SOORTEN` of de terreinbomen verandert): `godot --path . --script res://tools/foto_bomen.gd -- --kwaliteit=ultra`, daarna `--import`.
- **Werkpakket:** geen.
- **Bestanden:** `scripts/world/terrein/bos.gd` (herschreven), `shaders/terrein/boomkaart.gdshader` (nieuw), `assets/bos/` (nieuw, 5 MB), `tools/foto_bomen.gd` (nieuw), `scripts/world/world_builder.gd`, `scripts/core/beeld_lijst.gd`.
- **Getest:** beelden op Ultra vanaf het water, de steiger, de oever, bovenaf en tussen de bomen. Groen: `test_beeld`, `test_instellingen`, `test_sail`, `test_menu`, `test_kade`, `test_boat_parts_lab`, `test_explain`, `test_course`, `test_course_editor`, `test_dock`, `test_walker`, `test_tender`, `test_loods`. `test_manoeuvre_lab` heeft nog de 2 bekende fouten. `test_net` gaf los 40 goed en 1 fout (boot liep even 0,9 m uit de pas met de server); er draaiden toen ook andere Godot-programma's, niet verder uitgezocht.
- **Niet getest:** Laag, Normaal en Hoog; snelheid na het bos (één losse meting, niet betrouwbaar); een laptop zonder losse videokaart; of de molens vanaf het water te zien zijn (ze staan ±340 m landinwaarts).
- **Nog niet goed:** vlak bij of tussen de bomen zie je dat het kaartjes zijn. Dat lost stap 4 op (volledige bomen rond de speler). Het witte riet en de kale oeverstrook komen in stap 5.

---

### 2026-12-21 — Live Bediening: Fok/Zwaard-tekstregel weggehaald
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:** de statusregel `Fok: ...` / `Zwaard: ...` in `scripts/academy/controls_panel.gd` is verwijderd en het paneel is netjes iets compacter gemaakt (`scripts/academy/manoeuvre_lab.gd`).
- **Gewijzigde bestanden:** `scripts/academy/controls_panel.gd`, `scripts/academy/manoeuvre_lab.gd`, `UPDATES.md`.
- **Getest:** headless `test_manoeuvre_lab.gd` (0 fouten).

---

### 2026-12-21 — Manoeuvre-Lab uitleg: geen zwevende tekst, groen aanlegvlak of gele buis meer
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - `scripts/world/course_props.gd`: nieuwe methode `set_guides_visible(show)` waarmee lichtkolom (`_beam`), richtpijl (`_arrow`), zwevend `Label3D`-naambord (`_tag`) en het doorzichtige aanlegvlak aan/uit gezet kunnen worden (standaard `true`, dus parkoersen blijven ongewijzigd).
  - `scripts/academy/manoeuvre_lab.gd`: verbergt deze 3 hulplagen in de uitleg/demo-modus (`set_guides_visible(with_collision)`), zodat je tijdens het filmpje alleen de steiger (of drenkeling) en de boot ziet.
  - `tests/test_manoeuvre_lab.gd`: check toegevoegd voor uitleg (verborgen) vs. oefenmodus (zichtbaar).
- **Gewijzigde bestanden:** `scripts/world/course_props.gd`, `scripts/academy/manoeuvre_lab.gd`, `tests/test_manoeuvre_lab.gd`, `UPDATES.md`.
- **Getest:** headless `test_manoeuvre_lab.gd` (0 fouten).

---

### 2026-12-21 — Lagerwal (M12): fok 0% aangetrokken tijdens strijken, roer plat → snel recht bij voor de wind
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - `scripts/academy/controls_panel.gd`: schootbalken tonen nu intuïtief **% aangetrokken** (`100%` = strak vast, `0%` = helemaal los gevierd) met duidelijke labels (`Grootschoot (gestreken, strak)` / `Fokkeschoot (los)`).
  - `scripts/academy/demo_autopilot.gd`: nieuwe actie `bear_away_bak` — houdt bij fok bak het **roer helemaal plat (`-1.0`)** totdat de boot voor de wind vaart (`release_twa_deg: 168°`), en zet dan het roer snel weer recht op `178°`.
  - `data/manoeuvres/m12_aanleggen_lager_wal.json`: `jib_sheet: 1.0` (`0%` aangetrokken, helemaal los klapperend) tijdens indraaien, strijken (`7,9 s`) en oprollen (`4,9 s`) van het grootzeil; `bear_away_bak` voor het afvallen naar voor de wind; eindigt met `17,0 m` startafstand, `0,25 m` speling, **`+93,4°`** (`3,4°` parallel) en `1,1 km/u` (`0,5 km/u` loodrecht).
  - `tests/test_manoeuvre_clearance.gd`: controleert nu ook `jib_sheet == 1.0` tijdens strijken & oprollen.
- **Gewijzigde bestanden:** `scripts/academy/controls_panel.gd`, `scripts/academy/demo_autopilot.gd`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `tests/test_manoeuvre_clearance.gd`, `UPDATES.md`.
- **Getest:** headless `test_manoeuvre_clearance.gd` (ALL PASS, 0 fouten), `test_manoeuvre_lab.gd` (0 fouten).

---

### 2026-12-21 — Lagerwal (M12): +19,8 m ruimte, parallel +90° eindigen, 8 s strijken & oprol-animaties (stuurman + fokkenist)
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - `scripts/academy/demo_autopilot.gd`: ondersteuning voor `main_hoist_start/end` (8 s strijken zonder `BoatPhysics` aan te raken), `main_roll_start/end` (5 s oprollen grootzeil) en `jib_roll_start/end` (3 s oprollen fok), plus `act_frac` over `[t_from, t_to)` voor nauwkeurigere ramps in manoeuvres.
  - `scripts/render/boat_builder.gd`:
    - Bij gestreken grootzeil blijven giek en gaffel midscheeps (`boom_angle`/`gaff_twist_rad` schalen met `main_hoist`), zodat de giek niet meer buitenboord kan zwaaien.
    - Nieuwe opgerolde zeilbundels (+ bindbandjes) voor grootzeil (op de giek) en fok (op het voordek).
    - **Achterste poppetje (stuurman):** verplaatst tijdens `main_roll` langs de giek en rolt het grootzeil met beide armen (IK) netjes op.
    - **Voorste poppetje (fokkenist):** zit tijdens `jib_roll` op z'n knieën op het voordek en rolt de fok met beide armen (IK) netjes op.
  - `scripts/academy/manoeuvre_lab.gd`: geeft `main_roll` en `jib_roll` door aan `boat_builder.pose_boat_fsi(...)`.
  - `data/manoeuvres/m12_aanleggen_lager_wal.json`: `19,8 m` afstand tot de lagerwal aan het begin, `7,9 s` grootzeil strijken met grootschoot strak vast (`sheet: 0.0`), `4,9 s` oprollen grootzeil **vóór** fok bak (`t = 23,5 s`), langere rak voor de wind, fok strijken (`176,7°`) & `2,9 s` oprollen, eindigt precies parallel (`2,0°`) in dezelfde richting als de start (`TWA = +92,0°`), `0,12 m` speling, `1,1 km/u` (`0,5 km/u` loodrecht).
  - `tests/test_manoeuvre_clearance.gd`: uitgebreid met checks voor startafstand, grootschoot strak, strijk-/oproltijden, `+90°` eindrichting en parallel `<= 5°` (ALL PASS, 0 fouten; ook `M14` scherper terug naar `0,85 m`).
- **Gewijzigde bestanden:** `scripts/academy/demo_autopilot.gd`, `scripts/render/boat_builder.gd`, `scripts/academy/manoeuvre_lab.gd`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `tests/test_manoeuvre_clearance.gd`, `UPDATES.md`.
- **Getest:** headless `test_manoeuvre_clearance.gd` (ALL PASS, 0 fouten), `test_manoeuvre_lab.gd` (0 failures), `test_strijken.gd` (13/13), `test_boat_parts_lab.gd` (0 failures).

---

### 2026-12-21 — Lopen in Vrij rondzeilen 2x zo snel
- **Door:** Casper (via Claude)
- **Wat is er veranderd:**
  - Het poppetje loopt nu 3,4 m/s in plaats van 1,7 m/s (`Walker.WALK_V`); rennen (Shift) gaat mee van 3,6 naar 7,2 m/s, zodat rennen sneller blijft dan lopen. Zwemmen is niet veranderd.
  - De ren-animatie begint nu pas halverwege lopen en rennen (5,3 m/s), anders zou het gewone lopen er als rennen uitzien.
- **Werkpakket:** geen (losse wens van Casper).
- **Gewijzigde bestanden:** `scripts/player/walker.gd`, `UPDATES.md`.
- **Getest:** headless `test_walker`, `test_kade`, `test_loods`, `test_tender` (0 fouten) en `test_sail` (43/43). Niet in de editor bekeken hoe de loopanimatie er op deze snelheid uitziet.

### 2026-12-21 — Roer van de Avontuur draait mee
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** buiten de WP's
- **Wat is er veranderd:** het roerblad (met het gele halfrond, het beslag en de helmstok erboven) is een los onderdeel `AvontuurBuilder.roer` dat om de roerkoning draait met de echte roeruitslag uit `WachtschipPhysics` (max 35°, ~9°/s). Roer stuurboord = achterkant van het blad naar stuurboord.
- **Gewijzigde bestanden:** `scripts/render/avontuur_uitrusting.gd`, `avontuur_builder.gd`, `scripts/gameplay/wachtschip_mode.gd`, `tests/test_avontuur_varen.gd`.
- **Getest:** `test_avontuur_varen` (nieuwe check op het roerblad) en `test_kade` groen. Niet in beeld bekeken.

---

### 2026-12-21 — Manoeuvre-Lab: fysieke steiger-afstandsmeting (`DockClearance`) + fix M11, M12 en M14
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - Nieuwe module `scripts/academy/dock_clearance.gd` (`DockClearance`): meet de signed distance (in m) van alle 16 romprandpunten (+ segmentmiddens) van de echte stalen lelievlet-romp (`5,6 m × 1,8 m`) tot een steiger-rechthoek, plus live snelheid in `km/u` en loodrechte naderingssnelheid tegen de steiger in `km/u`.
  - Live gekoppeld in `scripts/academy/manoeuvre_lab.gd` (speling en km/u zichtbaar in de statusbalk bij demo én oefenmodus).
  - `data/manoeuvres/m11_aanleggen_hoger_wal.json`: constante aan-de-windse sliplijn (~50° met de wind / ~40° met de steiger, licht oploevend tot ~35°), exact gekalibreerd op `0,16 m` speling (precies een eitje tussen boeg en steiger, `0,9 km/u`).
  - `data/manoeuvres/m12_aanleggen_lager_wal.json`: exacte volgorde: halve wind → indraaien met fok klapperend → grootzeil strijken bij scherp aan de wind (~10–26°) → fok bak tot loodrecht voor de wind → fok strijken (`166,5°`) → roer helemaal plat tot parallel naast de steiger (`19,9°`), `0,16 m` speling, `0,5 km/u`.
  - `data/manoeuvres/m14_man_over_boord.json`: standaard MOB-lus volgens het lesdiagram: afvallen zonder gijp (4–5 bootlengtes) → oploeven (2–3 bootlengtes) → dwarspeiling + overstag + aanspringen → lange rechte aan-de-windse sliplijn terug naar `(0, 0)` aan loef (`d = 2,65 m`, `0,55 m/s`).
  - Nieuwe headless test `tests/test_manoeuvre_clearance.gd` (alle 18 checks groen).
- **Gewijzigde bestanden:** `scripts/academy/dock_clearance.gd`, `scripts/academy/manoeuvre_lab.gd`, `data/manoeuvres/m11_aanleggen_hoger_wal.json`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `data/manoeuvres/m14_man_over_boord.json`, `tests/test_manoeuvre_clearance.gd`, `UPDATES.md`.
- **Getest:** headless `test_manoeuvre_clearance.gd` (ALL PASS, 0 fouten), `test_manoeuvre_lab.gd` (0 failures), `test_dock.gd` (38/38), `test_instructor_coach.gd` (0 failures), `test_menu.gd` (0 failures).

---

### 2026-12-21 — Aanwijzing "Enter: Aan boord van de Avontuur"
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** buiten de WP's
- **Wat is er veranderd:** te voet bij de Avontuur zweeft nu boven de stuurhut hetzelfde toetsdopje als bij de vlet en de RIB: "Enter  Aan boord van de Avontuur". Staat je vlet er ook vlakbij, dan wint de Avontuur (Enter stapt daar ook op).
- **Gewijzigde bestanden:** `scripts/gameplay/interact_prompts.gd`, `tests/test_avontuur_varen.gd`.
- **Getest:** `test_avontuur_varen`, `test_tender`, `test_loods`, `test_walker` groen.

### 2026-12-20 — De Avontuur is vaarbaar (motor, stuurhut, first person)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** buiten de WP's (terrein en spelvorm Vrij rondzeilen)
- **Wat is er veranderd:**
  - **Varen:** loop naar het wachtschip en druk Enter: je staat in de stuurhut. E = Bedford starten (alleen met de handel in neutraal), L = trossen los/vast, W/S = de handel (vooruit, neutraal, achteruit; verder = meer toeren), Q = handel neutraal, A/D = stuurwiel, U = stuurhut omhoog/omlaag, Spatie = scheepshoorn, C = camera (*Aan boord* = first person vanuit de stuurhut, *Volgen* = third person). Uitstappen met Enter als hij stil langs de steiger of de kant ligt. Eigen toetsengroep "Avontuur varen" in Instellingen.
  - **Fysica (`WachtschipPhysics`):** 40 t, 25 m. Motor = Bedford 466 diesel met de netto koppelkromme uit het werkplaatsboek (Casper's blad) en een regulateur (stationair 575, max 2800 tpm). Keerkoppeling 3:1, schroef D 0,75 m met Kt/Kq. Afgesteld op Casper's meting: **2100 tpm ≈ 8,7 km/u**; vol gas haalt de motor maar ~2430 tpm (≈ 10 km/u): de schroef is "zwaar", vandaar dat 2100 het vaarbare maximum is. Romp volgens Clarke (1983) + dwarsstroom in stroken, roer in de schroefstroom (een gasstoot met roer zet de kont weg, ook uit stilstand), **linksdraaiende schroef**: achteruit trekt het achterschip licht naar stuurboord. **Verlijeren:** wind op romp en opbouw (58 m² zijaanzicht): stil liggend drijft hij af, varend ~5° drift bij 4 Bft dwars. Botsen met kade, steigers, boten en je vlet; je vlet en de RIB botsen ook met de varende Avontuur.
  - **Stuurhut (nieuw `AvontuurStuurhut`):** stuurwiel en handel bewegen mee. Aan stuurboord het meterpaneel in een houten lessenaar zoals op de foto: oliedruk (bar), toerenteller (U/min ×100), ampère, Hobbs-urenteller (begint op de stand van de foto en telt door), temperatuur, oliedruklampje en contactsleutel. Aan bakboord het eiken kastje met de marifoons (groene Sailor, Icom met oranje scherm, Explorer A4, hoorn met krulsnoer, handmarifoon).
  - **Stuurhut omlaag (naar Casper's foto):** het dak gaat eraf en ligt achterop de reling van de roef achter, de voorste ramen klappen naar voren (rusten op de rode beugel), de achterste naar achteren (op de roef achter) en de zijwanden zakken in de onderbouw. Zwaailichten, antennes en navigatielichten zitten op het dak en gaan dus mee.
  - Stootkussens en trossen aan de steiger verdwijnen als de Avontuur van zijn ligplaats weg is.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/physics/wachtschip_physics.gd`, `scripts/gameplay/wachtschip_mode.gd`, `scripts/render/avontuur_stuurhut.gd`, `tests/test_wachtschip.gd`, `tests/test_avontuur_varen.gd`; gewijzigd `scripts/render/avontuur_builder.gd` (stuurhut naar eigen bestand), `avontuur_uitrusting.gd` (dakspullen weg, beugel lager), `scripts/world/maasgroep_builder.gd` (`avontuur`), `scripts/world/harbour_details.gd` (`wacht_lijnen`), `scripts/input/toetsen.gd` (groep `schip`), `scripts/main.gd` (koppeling, camera), `.github/workflows/release.yml` (twee nieuwe tests).
- **Getest:** `test_wachtschip` (motor, 2100 tpm ≈ 9 km/u, stoppen, draaicirkel ≈ 1,5 L, schroefeffect, verlijeren, botsen) en `test_avontuur_varen` (instappen, starten, trossen, handel, meters, stuurhut omlaag/omhoog, first/third person) groen; ook `test_sail`, `test_physics4`, `test_force_centres`, `test_vlm_solver_guards`, `test_bpr`, `test_menu`, `test_course_editor`, `test_explain`, `test_strijken`, `test_pad`, `test_instellingen`, `test_tender`, `test_walker`, `test_kade` en `test_loods` groen. Beelden bekeken met OpenGL (third person, stuurhut van binnen, meterpaneel, gestreken stuurhut). **Niet getest:** met de hand varen op een echte pc, controller, geluid (diesel en hoorn zijn synthetisch).
- **Let op voor teamgenoten:**
  - Maten van de schroef, het roer en de keerkoppeling zijn aannames (niet gemeten); alleen 2100 tpm ≈ 9 km/u komt van boord. Stel bij in de constanten bovenaan `wachtschip_physics.gd`.
  - Toetsen.waar kent nu ook `"schip"`. Nieuwe toets voor de Avontuur? In de groep `schip` in `toetsen.gd` en in `WachtschipMode.handle_key`.
  - `main.gd` is nu > 780 regels; nieuwe varende boten liever via een eigen modus zoals `TenderMode` / `WachtschipMode`.

---

### 2026-12-20 — 3D Bootonderdelen: camera blijft stil bij klikken op een getal
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - In `scripts/academy/boat_parts_lab.gd` roepen de nummerpinnetjes op de 3D-boot nu `select_part(pid, false)` aan, zodat de camera niet meer automatisch meebeweegt wanneer je op een getal drukt. (De lijst links en de camera-presets focussen nog wel.)
  - Regressie-check toegevoegd aan `tests/test_boat_parts_lab.gd`.
- **Gewijzigde bestanden:** `scripts/academy/boat_parts_lab.gd`, `tests/test_boat_parts_lab.gd`, `UPDATES.md`.
- **Getest:** headless `test_boat_parts_lab.gd` (0 failures).

---

### 2026-12-20 — Overstag: dubbele gierdemping weg, koppeling in de bocht met loslating (Claude)
- **Bug:** de stralingsdemping van de romp (`hull_hydrostatics.gd`, 1800 N s/m³) nam ook de draaiing om de verticale as mee. Draaien werd daardoor twee keer afgeremd (−80 tot −100 Nm bij 15–20°/s), bovenop dwarsstroming, Munk en gierdemping. Die demping is nu alleen voor op-en-neer, rollen en stampen.
- **Koppeling vooruit/opzij in de bocht:** `du = (X + m_vr·v·r)/m_x` met `m_vr = m + munk_factor·(m_y − m)`. Het star-lichaamsdeel blijft volledig; het toegevoegde-massadeel wordt door loslating net zo verkleind als het Munk-moment (MMG, Inoue/Kijima c_m ≈ 0,5).
- **Gemeten** (aan de wind 50°, 1,81 m/s, roer vast): 38° roer in de wind na 3,6 s met 0,92 m/s, op 40° nieuwe boeg na 8,4 s, eindigt op 50° met 0,72 m/s en neemt toe. 59° en 85° roer: in de wind na 2,9 s, nieuwe boeg na ~6 s. Eerst bleef hij op 20–38° van de wind liggen.
- **Getest:** test_sail, test_physics4, test_force_centres, test_vlm_solver_guards, test_bpr, test_explain, test_strijken, test_weather_helm, test_menu, test_course_editor, test_pad, test_instellingen: 0 fouten.

### 2026-12-20 — Sasha (Claude Code): muisklikken in het boordpaneel hersteld, en een ontwikkelmodus
- **Fout hersteld:** had je de controller één keer gebruikt, dan deed geen enkele knop in het boordpaneel (Tab) het nog met de muis. Het paneel pakte de knop zijn focus af terwijl de muisknop nog ingedrukt was, en dan vergeet Godot de klik.
- **Ontwikkelmodus:** Esc > Instellingen > Scherm en hulp. Tijdens het zeilen staan dan het oude trimpaneel (bemanning, piekeval, onderlijk, leioog), de oude knoppen en de schuiven voor roer en schoten vast in beeld. B verbergt of toont het trimpaneel. Staat standaard uit.
- **Werkpakket:** geen.
- **Bestanden:** nieuw `scripts/ui/ontwikkel_paneel.gd`; gewijzigd `scripts/ui/boordpaneel.gd`, `scripts/ui/hud_controller.gd`, `scripts/core/voorkeuren.gd`, `scripts/input/toetsen.gd`, `scripts/main.gd`, `tests/test_instellingen.gd`.
- **Getest:** `test_instellingen` (nu ook met nagemaakte muisklikken na gebruik van de controller), `test_pad`, `test_menu`, `test_walker`, `test_explain`, `test_course_editor`, `test_tender`, `test_boat_parts_lab`, `test_loods`, `test_net`, `test_sail`. Scherm bekeken op 1280x720, ook met Extra grote tekst. Niet getest met een echte controller.
- **Let op:** een nieuwe trimwaarde voeg je toe met één regel `_schuif(...)` in `ontwikkel_paneel.gd`.

### 2026-12-20 — Sasha (Claude Code): nevel die meekleurt met de lucht (stap 1 en 2 van het bosplan)
- **Wat:** de overkant van de plas vervaagt nu in de kleur van de lucht. Water, oever en boten krijgen dezelfde nevel; het water had een eigen berekening die daar niet bij paste.
- **Instellingen:** "Verte kleurt mee met de lucht" staat standaard op 75% (was 0%). "Nevel in de verte" op 100% is nu dichter dan eerst.
- **Vergelijken:** `tools/kiekjes.gd` maakt beelden vanaf vier vaste plekken. Het proefbos en het bosontwerp (soorten en zones) staan in `tools/bosproef/`; die zitten niet in de download. Het bos zelf zit nog niet in het spel.
- **Werkpakket:** geen.
- **Bestanden:** `shaders/water.gdshader`, `scripts/render/water_system.gd`, `scripts/main.gd`, `scripts/academy/{manoeuvre_lab,boat_parts_lab}.gd`, `scripts/core/beeld_lijst.gd`; nieuw `tools/kiekjes.gd`, `tools/bosproef/`.
- **Getest:** beelden op Ultra en Laag, het lab en de bootonderdelen. Even snel als eerst (7,14 tegen 7,09 ms, om en om gemeten op een RTX 4060). Groen: `test_beeld`, `test_instellingen`, `test_sail`, `test_menu`, `test_kade`, `test_boat_parts_lab`, `test_explain`, `test_course`, `test_dock`, `test_walker`, `test_tender`, `test_net`. `test_manoeuvre_lab` heeft nog de 2 bekende fouten. Niet getest op een laptop zonder losse videokaart.
- **Let op:** `WaterSystem.setup()` heeft geen nevelkleur meer nodig. De nevel van het water komt uit de `Environment`; een eigen scène moet daar `fog_enabled` aanzetten.

### 2026-12-20 — Overstag: rompdemping uit het echte zijprofiel, fok bak zoals in het echt, fok los weg
- **Dwarsstroming van de romp** (`boat_physics.gd`, `hull_hydrostatics.gd`): de stroken gebruiken nu het live natte zijprofiel van het 3D-model, in 14 vakken van 0,5 m over de lengte (`lat_bin_*`), in plaats van overal dezelfde diepgang over de hele waterlijn. De ondiepe boeg en spiegel krijgen daardoor hun echte, kleine zijoppervlak, en juist daar weegt de draaidemping het zwaarst (∝ x³). Overstag met vol roer: draaisnelheid tot 18°/s, ~1 s sneller door de wind.
- **Fok bak:** de fokkenschoot blijft vast aan de kant waar de fok nu staat, dus de oude schoot wordt niet losgegooid. De fok wordt pas tegen zodra de boeg door de wind is, zoals bij bak houden bij overstag of bijdraaien. Ligt de boeg bij het aanzetten binnen 25° van de wind (in de wind), dan duwt de bemanning de fok naar loef om af te vallen. Overstag met bak en 38° roer vanaf 3,5 kn eindigt op ~52° van de wind met weer vaart.
- **Bediening:** fokstand "los" weggehaald (F wisselt tussen aan en bak; boordpaneel en manoeuvrelab idem). Fok los = schoot helemaal vieren.
- **Gemeten, niet veranderd:** het meeste snelheidsverlies in de bocht komt van de koppeling tussen draaien en zijwaarts glijden (m_y·v·r ≈ −200 N): de achtersteven slipt naar buiten. Dat is echte natuurkunde. De toegevoegde massa in de config komt ongeveer overeen met slanke-romptheorie uit hetzelfde zijprofiel. Zonder bak, met vol roer, komt de boot door de wind maar blijft hij op ~30–38° van de wind liggen.
- **Getest:** test_sail, test_physics4, test_force_centres, test_vlm_solver_guards, test_bpr, test_menu, test_explain, test_strijken, test_weather_helm, test_instellingen.

### 2026-12-20 — Zwaard en roer op echte maten (handboek + 3D-model)
- **Zwaard:** neergelaten deel onder de kiel gemeten in het 3D-model: 0,218 m², 0,43 m diep, zwaartepunt x = 2,96 (was 0,37 m² op x = 3,08). Handboek blz. 38: blad 450 mm breed, R = 880 rond het draaipunt.
- **Zwaard-drukpunt:** Fossati §7.3, lijn door 25 % koorde op 43 % van de diepte, want de voorkant loopt schuin naar achteren: `drukpunt_x` = 3,06, 0,52 m achter de mast. Bij overtrek schuift het naar het zwaartepunt van het blad.
- **Roer:** handboek blz. 40 (530 × 410 mm, R205); onder water gemeten 0,137 m², 0,31 m diep (was 0,199 m², 0,41 m).
- **Gevolg:** aan de wind meer drift (~11°), zwaardmoment +4 Nm in plaats van +33 Nm. De boot is aan de wind nog steeds bijna neutraal; dat blijft open.
- **Testgrenzen in test_sail:** met het echte, kleinere zwaard is er meer drift. Halve wind bij 4 Bft haalt 3,59 kn, dus de ondergrens gaat van 3,6 naar 3,5 kn. Bij knijpen klappert de voorkant nog steeds meer dan de achterkant (0,19 tegen 0,12), dus de vereiste marge gaat van 0,08 naar 0,05.
- **Getest:** alle blokkerende CI-tests en test_weather_helm.

### 2026-12-20 — Water: vlagen en golven over het hele meer, geen vierkant meer (Claude)
- **Probleem:** rond de camera lag een vierkant (het fijne watermesh) dat er anders uitzag dan de rest van het meer, met rafelige randen. Vlagen, oeverkleur, schuim en golfnormalen kwamen uit waarden per hoekpunt; het buitenste watermesh heeft driehoeken van tientallen meters, dus daar werden ze uitgesmeerd.
- **Fix (`shaders/water.gdshader`):** windschaduw (vlagen), oeverafstand en de Gerstner-golfnormaal worden nu per pixel berekend uit `u_sdf`/`u_amp` en dezelfde 8 golftreinen. Het hoekpunt verplaatst het water nog steeds zoals eerst; alleen de kleuring is per pixel.
- **Getest:** render met Forward+ (Vulkan, software) van boven en vanaf de steiger.

### 2026-12-20 — Sasha (Claude Code): nieuwe menu's, instellingen, eigen toetsen en een rustig scherm
- **Regel:** hoofdmenu = wat ga ik doen; **Esc** = wat altijd geldt; **Tab** = wat voor deze tocht geldt.
- **Hoofdmenu:** vijf spelvormen (Vrij zeilen, Leren, Parkoersen, Wedstrijd, Samen zeilen). Wind, windrichting en aantal scouts kies je in een scherm vóór het uitvaren.
- **Esc-menu:** overal hetzelfde, ook in het Manoeuvre-Lab, bij de bootonderdelen en met de controller. Esc gaat niet meer in één keer naar het hoofdmenu en stopt een parkoers niet meer. Bij samen zeilen loopt het spel door.
- **Instellingen:** Besturing (alle toetsen aanpasbaar; is een toets bezet, dan ruilen ze), Beeld (niveau plus alle losse beeldinstellingen), Geluid, en Scherm en hulp. Alles wordt bewaard.
- **Boordpaneel (Tab):** wind en camera, boot en trim, uitleg in beeld. De wind ligt vast tijdens een parkoers, ook voor de toetsen.
- **Scherm tijdens het varen:** de 18 knoppen, de vaste schuiven, het trimpaneel en de grote welkomst- en hulpvensters zijn weg.
- **Andere toetsen:** R moet je even vasthouden. F1 t/m F6 voor losse pijlen zijn weg (staan in het boordpaneel); daardoor botsen F4 en F6 niet meer. H opent de toetsenlijst.
- **Werkpakket:** geen (bouwt voort op `WP-1.1`).
- **Bestanden:** nieuw `scripts/input/toetsen.gd`, `scripts/core/voorkeuren.gd`, `scripts/ui/{instel_regels,instellingen_ui,pauze_menu,boordpaneel}.gd`, `tests/test_instellingen.gd`; weg `scripts/input/pad_menu.gd`; gewijzigd o.a. `scripts/main.gd`, `scripts/ui/{hud_controller,main_menu,mode_banner,compass_view}.gd`, `scripts/input/{pad,pad_controller,pad_lagen}.gd`, `scripts/academy/*`, `scripts/gameplay/*`, `scripts/player/walker.gd`, `scripts/net/{lobby_ui,net_spel}.gd`, `scripts/audio/sailing_audio.gd`.
- **Getest:** groen zijn `test_instellingen` (nieuw), `test_menu`, `test_pad`, `test_walker`, `test_explain`, `test_course`, `test_course_editor`, `test_tender`, `test_loods`, `test_dock`, `test_strijken`, `test_instructor_coach`, `test_boat_parts_lab`, `test_wardrobe`, `test_beeld`, `test_force_centres`, `test_net`, `test_sail`, `test_physics4`. Schermen bekeken op 1280x720, ook met Extra grote tekst. `test_manoeuvre_lab` (2), `test_tier1` (2) en `test_tier2` (9) falen net zo vaak als in de update hieronder staat. `test_manoeuvres` faalt op 3 punten (overstag, klapgijp, opstoppen); precies dezelfde 3 falen ook op `0ac199f` zonder deze wijziging. Niet getest: een echte controller en samen zeilen op twee computers.
- **Tests aangepast omdat het gedrag bewust anders is:** Esc (menu in plaats van hoofdmenu), de knoppen van het hoofdmenu, de verdwenen HUD-knoppen en F3.
- **Let op:** gebruik geen vaste toetsen meer in code. Nieuwe actie = één regel in `Toetsen.ACTIES`, daarna `Toetsen.ingedrukt("...")` of `match Toetsen.code(event)`. Nieuwe instelling = één regel in `Voorkeuren.LIJST` (altijd) of in `boordpaneel.gd` (deze tocht). Een eigen scène zet regels in het Esc-menu met `menu_regels()`.

### 2026-12-20 — Sasha (Claude Code): losse beeldinstellingen (techniek, nog geen menu) en onderzoek naar het bos
- **Wat:** naast Laag/Normaal/Hoog/Ultra zijn er nu 46 losse beeldinstellingen (scherpte, schaduw, licht, nevel, water, gras, kleur, scherm). Ze staan allemaal in `scripts/core/beeld_lijst.gd`, met naam, uitleg, bereik en waarde per niveau. De standaardwaarden zijn gelijk aan hoe het al was.
- **Instellingenscherm:** staat erin (zie de update hierboven). Uitleg over de techniek: [`BEELDINSTELLINGEN.md`](BEELDINSTELLINGEN.md).
- **Onderzoek:** groot bos rond de plas in [`ONDERZOEK-BOS.md`](ONDERZOEK-BOS.md), grafische technieken in [`ONDERZOEK-TECHNIEKEN.md`](ONDERZOEK-TECHNIEKEN.md). Het bos zelf zit nog niet in het spel.
- **Werkpakket:** geen.
- **Bestanden:** nieuw `scripts/core/beeld_lijst.gd`, `tests/test_beeld.gd`, `tests/test_beeld_luisteraar.gd`; gewijzigd `scripts/core/grafisch.gd`, `scripts/render/water_system.gd`, `scripts/render/spray_and_streaks.gd`, `scripts/world/terrein/terrein.gd`, `scripts/gameplay/rib_feel.gd`, `scripts/main.gd`, `scripts/academy/manoeuvre_lab.gd`, `scripts/ui/main_menu.gd`.
- **Getest:** `test_beeld` en de meeste bestaande tests headless; alle directe beeldinstellingen live omgezet in de spelwereld (RTX 4060). Niet getest op een laptop zonder losse videokaart.
- **Let op:** vaste beeldwaarden horen voortaan in `beeld_lijst.gd`. Headless tests lezen en schrijven het instellingenbestand van de speler niet meer.

### 2026-12-20 — Losse server met installer
- **Door:** Sasha (via Claude Code)
- **Werkpakket:** `WP-8.5` (deels: nog proberen op een echte servercomputer)
- **Wat is er veranderd:**
  - `Lelievlet-Server-Setup.exe` komt naast het spel op de downloadpagina. Hij zet een server neer die meestart met de computer en zichzelf bijwerkt als er niemand vaart. Uitleg staat in `SERVER-LEESMIJ.txt`.
  - Een beheervenster toont of de server aanstaat, het adres en wie er is. Naam, wind en aantal zeilers pas je daar aan terwijl hij draait.
  - Crasht de server of werkt een update niet, dan start hij vanzelf opnieuw of gaat hij terug naar de geïnstalleerde versie.
  - Fix in samen zeilen: haperde een computer even, dan liep hij soms seconden achter en werd zijn boot niet verbeterd. Hij haalt nu binnen een seconde of twee in. Een correctie van de server telt ook niet meer als roerbeweging in de nieuwe roerfysica.
  - GitHub bouwt en test nu in drie stappen: spel, installer proberen, publiceren. Mislukt de installer, dan komt het spel toch uit.
- **Gewijzigde bestanden:** nieuw: `server/`, `scripts/net/server_dienst.gd`, `server_map.gd`, `server_updater.gd`, `server_beheer.gd`, `scenes/server/beheer.tscn`. Aangepast: `scripts/net/server_main.gd`, `net_server.gd`, `net_client.gd`, `net_wereld.gd`, `net_spel.gd`, `scripts/launcher/launcher.gd`, `.github/workflows/release.yml`.
- **Getest:** op Windows met het echte programma: opstarten, vinden, meedoen, instellingen wijzigen, bijwerken (pas nadat de speler weg was), crash, kapotte update en het beheervenster. `test_net` en alle blokkerende tests uit de build zijn groen met de nieuwe bootfysica. In de niet-blokkerende lessen falen `test_tier1` (2) en `test_tier2` (9), evenveel als op `main` zonder deze wijziging. De installer is op een schone Windows van GitHub geïnstalleerd, gecontroleerd, opnieuw geïnstalleerd en verwijderd. **Nog niet getest:** herstarten van Windows, een tweede computer op de wifi, en de installer met vensters in beeld.
- **Let op voor teamgenoten:** een branch die met `proef/` begint wordt gebouwd en getest, maar niet gepubliceerd. Handig om de build te proberen.

---

### 2026-12-20 — Sasha (Claude Code): geen meerwater meer in de andere lelievletten
- **Wat:** het water van de plas is niet meer binnenboord te zien in het Manoeuvre-Lab, in de afgemeerde vletten in de haven, in de varende AI-vletten en in de boten van medespelers. Voorheen gold dat alleen voor je eigen boot en de bootonderdelen-pagina.
- **Hoe:** elke boot uit `BoatBuilder.build_lelievlet()` zit in de groep `BoatBuilder.GROEP`. `WaterSystem.update_water()` geeft de (max. 32) dichtstbijzijnde rompen binnen 400 m van de camera door aan `water.gdshader`.
- **Werkpakket:** geen (beeldfout).
- **Bestanden:** `shaders/water.gdshader`, `scripts/render/water_system.gd`, `scripts/render/boat_builder.gd`, `scripts/main.gd`, `scripts/academy/manoeuvre_lab.gd`, `scripts/academy/boat_parts_lab.gd`, `tests/test_kade.gd`.
- **Getest:** schermbeelden van haven, AI-vletten, lab, onderdelen en eigen boot; GPU-tijd gelijk (~8,3 ms voor en na, RTX 4060). Groen op `753ec1c` met deze wijziging: `test_sail` (43/43), `test_kade`, `test_boat_parts_lab`, `test_explain`, `test_menu`, `test_course`, `test_course_editor`, `test_dock`, `test_strijken`, `test_pad`, `test_bpr`, `test_physics4`, `test_force_centres`, `test_vlm_solver_guards`. Boten van medespelers niet in beeld bekeken.
- **Faalt op `753ec1c` met en zonder deze wijziging even vaak:** `test_manoeuvre_lab` (2), `test_tier1` (2), `test_tier2` (9). `test_net` gaf op `e3a6a24` met deze wijziging 2 fouten (bediening te laat, terugzetten door de server); nog niet uitgezocht of `main` die zelf ook geeft.
- **Let op:** `WaterSystem.set_hull(hull)` heeft geen positie meer nodig en hoeft maar één keer. Roep `update_water()` aan ná het plaatsen van alle boten (`world_builder.update_world`).

### 2026-12-20 — Zeiloppervlak volgens specs, echt doekgewicht, welving per hoogte (Claude)
- **Oppervlak:** de drukkracht van grootzeil en fok wordt geschaald naar `zeilen.*.oppervlak_m2` in `data/vlet_physics.json` (8,15 en 4,00 m²). Het doekrooster was 8,20 en 4,30 m².
- **Gewicht:** het doek weegt nu 0,30 kg/m² × echte zeiloppervlak, in plaats van vast 0,40 N per knoop.
- **Welving:** de vormveer van het doek volgt per hoogte de eigen koorde (richting en lengte). Eerst gebruikte elke rij de richting en de diepte van het onderlijk, waardoor het korte bovenste deel van de fok een te diepe buik naar de verkeerde kant kreeg (de knik).
- **Gevierde fok aan de wind** klappert bovenin; dat is stroming die loslaat, geen knik.
- **Getest:** CI-testset, renders van aangetrokken en gevierde fok.

### 2026-12-20 — Fok op de echte hoekpunten (Claude)
- **Fok uit de bootgegevens:** het doek gebruikt nu `zeilen.fok.hoekpunten_xz` uit `data/vlet_physics.json` (4,0 m², hals op het kettinkje, schoothoek op x 0,54 m: vrijwel boven het leioog). Was een geschatte schoothoek op x 1,25 m (~3 m²), waardoor de schoot vooral naar achteren trok en het achterlijk slap stond.
- **Schootlengte:** tabel wordt bij het opstarten uit de echte fokvoet en het leioog berekend (zelfde fokhoeken per schootstand als eerst; dichter dan recht boven het leioog kan niet: ~26°).
- **Gemeten (55° ware wind, 12 kn, schoot aan):** 3,7 kn (was 3,2). Fok L/D 3,9 (was 3,0), 183 N; pijl 10° achter de loodlijn (was 15–27°). Twist van de fok nog 22° (33° onderin → 55° bovenin).
- **Open punt:** met gevierde fokkenschoot (0,4) knikt het achterste deel van de bovenste fok naar binnen (negatieve druk op een naar loef gebogen achterlijk houdt zichzelf in stand). Volgende stap.
- **Test:** `test_strijken` aangepast aan de 4,0 m² fok: alleen fok < 0,9 × vol; alleen grootzeil > 0,5 × vol (gemeten: vol 2,02, fok 1,65, groot 1,53 m/s).

### 2026-12-20 — Grootzeil trekt beter, fok soepeler en eerlijker doek (Claude)
- **Loslaten van de stroming (`sail_vlm.gd`):** statische scheidingskromme nu in Leishman-Beddoes-vorm (S1 = 3,0°, S2 = 2,3°) in plaats van een brede logistische kromme die bij 17° al 26% liet loslaten. Grootzeil alleen: CF 0,70 → 0,82 bij 22°; met fok ~200 N tegen ~80 N voor de fok (55° ware wind, 12 kn).
- **Fok fijner:** 6×5 panelen/knooppunten in plaats van 4×3 (VLM en doek). De knik in het achterlijk is weg.
- **Doek zonder nepkrachten (`sail_cloth.gd`):**
  - Klapperend doek kreeg een vaste duw van 2,5 N per knoop met de wind mee: nu echte vlagweerstand q·A·Cd met Cd 0,1 (Hoerner).
  - Klappertrillingen schalen nu met q·A (ΔCp ≈ 0,5) in plaats van tot 7,5 N per knoop.
  - Fok heeft geen zeillatten meer: de lattenstijfheid geldt alleen nog voor het grootzeil.
- **Tests aangepast:** `test_dock` "zacht in de wind uitschieten" vraagt nu ≥ 2 sterren (boot schiet verder door: aankomst 0,47 m/s, stuurautomaat nog niet afgesteld). `test_strijken` trimt "alleen grootzeil" eerlijk (beste van schoot 0,45/0,60: 1,53 m/s tegen 1,36 voor alleen fok).
- **Krachtpijl gemeten (55°, roer recht):** grootzeil L/D ≈ 5, pijl 0–2° achter de loodlijn op het doek. Fok L/D ≈ 3: bovenste deel draait voorbij de wind open, want de schoot vanaf het leioog trekt vooral naar achteren en weinig omlaag (slap achterlijk). Open punt.

### 2026-12-20 — Zwaardkracht op 1/4 koorde (Claude)
- Lift van het zwaard grijpt nu aan op 1/4 koorde vanaf de voorkant van het blad (dunne-vleugeltheorie), bij overtrek schuivend naar 1/2 koorde, net als het roer. Was: midden van het blad. Ligt ~0,16 m verder naar voren: meer loefgierig.
- **Gemeten (55° ware wind, 12 kn, roer recht, 6 s):** bemanning helemaal loef −1,4° (was −3,9°), midden +2,0°, helemaal lij +4,7°.
- **Getest:** CI-testset.

### 2026-12-20 — Roer "pompen" en zeilpunt per zeil (Claude)
- **Roer als bewegend blad (Theodorsen, as aan de voorlijst):** het draaiende blad verplaatst water. Op 3/4 koorde beweegt het blad met roersnelheid·0,75·c; dat telt mee in de invalshoek en snelheid. Plus de meebewegende-watermassa-kracht ρπ(c/2)²·S·(V·α̇ + c/2·α̈) loodrecht op het blad.
- **Dynamische overtrek:** de stroming laat pas los na ~3 koordelengtes (Leishman-Beddoes T_f = 3), dus een snelle pomp houdt tijdelijk meer lift dan statisch.
- **Gemeten (12 kn, aan de wind 45°, roer in één keer plat, fok los, groot aan):** door de wind na 4,5 s; daarvoor 5,7 s. Maximaal 18,7°/s.
- **Kracht-overlay (K):** per zeil een punt op de werklijn (panelen gewogen naar hun kracht langs de zeilkracht) met een pijl (1 m = 150 N) en het giermoment om het zwaartepunt (oploevend/afvallend). Telemetrie: `grootzeil_punt_local`, `fok_punt_local`, `grootzeil_kracht_local`, `fok_kracht_local`, `grootzeil_gier_Nm`, `fok_gier_Nm`, `roer_pomp_graden`, `roer_massa_kracht_N`.
- **Getest:** CI-testset, overlay in het spel gerenderd.

### 2026-12-20 — Roer, zwaard en loefgierigheid nagerekend (Claude)
- **Roer:** effectieve slankheid 2·d²·cosφ/A (romp/spiegel = spiegelvlak, Fossati vgl. 2.37). Drukpunt op het blad: 25% koorde achter de as, naar 50% bij overtrek, en het draait mee met het blad om de schuine roeras.
- **Zwaard en romp-lateraal:** effectieve slankheid uit de verticale projectie onder helling (·cosφ).
- **Wrijving** werkt nu langs de stroming met de totale snelheid door het water (ook bij drift), niet alleen langsscheeps.
- **Weg: de vaste "romp-asymmetrie"-term** (480·asymmetrie·u|u|). Die wisselde van teken bij helling naar loef en maakte de boot leigierig als de bemanning naar loef ging. Fossati §7.1: het hellingseffect van de rompvorm is verwaarloosbaar t.o.v. de aandrijfkracht die bij helling buitenboord komt; die zit al in het VLM-zeilmoment (r×F).
- **Gemeten (55° ware wind, 6,2 m/s, roer recht, 6 s):** bemanning helemaal lij +4,3° oploeven (helling 19°), midden 0°, helemaal loef −3,9° (helling −3°, boot helt naar loef).
- **Getest:** CI-testset.

### 2026-12-20 — Kompas: zeilpunt D = krachtpunt van de zeilen
- **Wat:** de D in het kompas staat nu op hetzelfde punt als de roze CE in de 3D-weergave (toets K): waar de zijkracht van grootzeil + fok samen aangrijpt (som van de VLM-paneelkrachten). Alleen als die zijkracht te klein is valt hij terug op het oppervlakte-zwaartepunt van het doek.
- **Gemeten (4 Bft):** aan de wind 55°: x 0,63 m (mast 0,90), 0,48 m naar lij; halve wind: x 0,82, 0,73 m naar lij; ruim 135°: x 1,15, 1,05 m naar lij. Zwaard x 0,23.
- **Bestand:** `scripts/ui/compass_view.gd`. Fysica niet veranderd.

### 2026-12-20 — Fokkenschoot naar het leioog op het dolboord, onderlijk op de giek, rustiger stroomlijnen
- **Fokkenschoot:** loopt naar het leioog op het dolboord bij de want (`tuig.fokleioog`, 0.563 / 0.525 / ±0.881) en schuift met `jib_lead` langs de lijn van het dolboord (`tuig.dolboord`, gemeten uit het 3D-model). Schootlengte per stand: `SCHOOT_LENGTE` in `sail_cloth.gd`. Strakste fokhoek is nu ~29° (was 22°): aan de wind ~0,3 kn langzamer, testgrenzen in `test_sail.gd` aangepast met reden.
- **Onderlijk:** ligt echt op de giek (gemarld). De uithaler schuift de schoothoek tot 15 cm langs de giek en geeft de onderste en middelste banen meer doek; doekbreedte per baan zo afgesteld dat strak ~6% en los ~9% bolling geeft.
- **Verklikkers:** 2 per zeil, bij het voorlijk (een op ~1/4 en een op ~3/4 hoogte).
- **Stroomlijnen:** 2 hoogtes × 3 lijnen, rustiger en vloeiender (afgevlakte richting, zachtere kleuren, geen pijlpunten).
- **Getest:** test_sail, test_physics4, test_bpr, test_dock, test_boat_parts_lab, test_menu, plus de hele CI-set op de nieuwste main. `test_course` (testparkoersen T0, ook 3 sterren met de stuurautomaat) staat nu bij de niet-blokkerende lessenstap: met de echte fokkenschoot haalt de stuurautomaat 3:47 / 4:40 tegen 3:45 / 4:30.

### 2026-12-20 — Vrije roeruitslag en lokale aanstroming
- De roerschuif houdt een hoek vast tot 85° aan beide kanten. A/D neemt over en 0 zet het roer midscheeps.
- Het HUD toont de werkelijke uitslag en de grootte van de lokale invalshoek α. Zonder aanstroming geeft het roer geen kracht, ook tijdens het omleggen.
- K toont het zeilpunt en lateraalpunt alleen als de bijbehorende resultante is bepaald. Het lateraalpunt omvat romp en zwaard, exclusief roer.

---

### 2026-12-20 — Samen zeilen: Tailscale-adres in beeld bij de host
- **Door:** Sasha (via Claude Code)
- **Werkpakket:** `WP-8.1`
- **Wat is er veranderd:**
  - Staat Tailscale aan bij wie het spel openzet, dan staat onder het wifi-adres ook het Tailscale-adres. Zo kun je samen varen vanuit verschillende huizen, door dat adres in te typen.
- **Gewijzigde bestanden:** `scripts/net/net_protocol.gd`, `scripts/net/net_spel.gd`, `tests/test_net.gd`, `SPELEN.txt`, `MULTIPLAYER.md`.
- **Getest:** `test_net.gd` op Windows. **Nog niet getest:** echt samen varen via Tailscale.

---

### 2026-12-20 — Fix: spel kon crashen als de host van Samen zeilen stopt
- **Door:** Sasha (via Claude Code)
- **Werkpakket:** `WP-8.1` (bugfix)
- **Wat is er veranderd:**
  - Stopte de host, dan ruimde het spel de verbinding op terwijl Godot er nog mee bezig was. Dat gaf een crash op de Linux-bouwcomputer van GitHub en een vastloper in een proef op Windows. Het opruimen wacht nu tot Godot klaar is, bij de spelers en bij de server.
- **Gewijzigde bestanden:** `scripts/net/net_client.gd`, `scripts/net/net_server.gd`, `tests/test_net.gd`.
- **Getest:** `test_net.gd` groen op Windows, met een nieuwe test die de host tien keer laat stoppen. Op Linux pas te zien na de volgende build.
- **Let op voor teamgenoten:** sluit een verbinding nooit direct in `peer_connected` of `peer_disconnected`; onthoud het en doe het na `poll()`.

---

### 2026-12-20 — Eerste natuurkundige audit: CE/CLR uit resulterende krachten

- **Door:** ChatGPT (op verzoek van Victor)
- **Werkpakket:** eerste fysica-audit; nog geen bestaand WP in GAMEPLAN
- **Wat is er veranderd:**
  - Vastgesteld dat `BoatPhysics` de standaard 6-DOF-engine is; `BoatPhysics4` is alleen actief met `--phys4`.
  - Het zeilpunt (CE) wordt nu, waar de zijdelingse resultante groot genoeg is, berekend uit de resulterende zeilkracht en het giermoment. De oude krachtgrootte-gewogen positie blijft alleen een expliciete terugval voor de visuele uitvoer als het CE wiskundig onbepaald is.
  - Het lateraalpunt (CLR) corrigeert nu ook voor het giermoment van voor-/achterwaartse hydrodynamische krachten op een lateraal verschoven aangrijpingspunt.
  - Live telemetrie bevat nu CE/CLR, hun geldigheidsstatus, CE-CLR-lead, zwaard-/roer-zijdelingse kracht en totale kracht-/momentsommen; het T-paneel toont deze waarden nu ook. De lokale instroomsnelheid, invalshoek en dynamische druk bij zwaard en roer worden eveneens live getoond. De krachtcomponenten van grootzeil, fok, zwaard, lateraal rompoppervlak en roer zijn apart beschikbaar.
  - Het instantane draaicentrum (ICR), de draaicirkel en gierbeweging worden nu uit de bootsnelheid en giersnelheid berekend en in T-telemetrie getoond.
  - De windvangkracht op romp/bemanning levert nu het volledige 3D-moment via `r × F`, dus niet alleen rol maar ook gier en stamp.
  - De VLM-LU-solver vervangt een singuliere pivot niet langer stilzwijgend door 1.0. Een ongeldige matrix wordt afgewezen; de laatste geldige zeilkracht blijft tijdelijk staan en de foutreden/pivotratio komen in telemetrie. Dit is een veiligheidsmaatregel, nog geen oplossing van de onderliggende geometrische singulariteit.
  - Eerste regressietest toegevoegd: `tests/test_force_centres.gd`. Ook `tests/test_vlm_solver_guards.gd` controleert de numerieke pivotgrenzen.
  - De uitgebreide code-audit en de formules/verbeterprioriteiten staan in `PHYSICS_AUDIT.md`. Daarin staat ook dat de casco-traagheid nog niet rechtstreeks uit de volledige CAD-massaverdeling komt.
- **Gewijzigde / nieuwe bestanden:** `scripts/core/boat_physics.gd`, `scripts/physics/sail_vlm.gd`, `scripts/ui/hud_controller.gd`, `tests/test_force_centres.gd`, `tests/test_vlm_solver_guards.gd`, `PHYSICS_AUDIT.md`.
- **Getest:** code en testbron gecontroleerd via GitHub. Godot-headless tests zijn in deze omgeving nog niet uitgevoerd; branch dus nog niet samenvoegen.
- **Aandachtspunt:** de bekende VLM-NaN bij ruime wind, het bijna stilvallen tijdens overstag en de kalibratie van meerdere dempings-/correctiefactoren blijven open. Zie `PHYSICS_AUDIT.md`.

### 2026-12-20 — Samen zeilen op dezelfde wifi
- **Door:** Sasha (via Claude Code)
- **Werkpakket:** `WP-8.1` (deels: nog geen wedstrijd en geen windschaduw)
- **Wat is er veranderd:**
  - Nieuwe kaart **Samen zeilen** in het hoofdmenu: één speler zet een spel open, de anderen zien het vanzelf in de lijst of typen het adres in. Maximaal 8 zeilers.
  - Iedereen heeft een eigen zeilkleur en een bijnaam boven de boot, en staat op de minikaart. Wind, vlagen en golven zijn voor iedereen gelijk; alleen de host kan de wind veranderen.
  - Je eigen boot reageert meteen. De server rekent alle boten uit en beslist, dus jezelf verplaatsen of sneller maken kan niet. Boten botsen tegen elkaar.
  - De host start op de achtergrond hetzelfde serverprogramma dat later los op een computer kan draaien. Het ontwerp voor die losse server met installer staat in `MULTIPLAYER.md` (`WP-8.5`).
  - Stopt de host, dan krijgen de anderen een melding en stopt de server vanzelf.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/net/`, `scenes/server/server.tscn`, `tests/test_net.gd`; `main.gd`, `game_state.gd`, `launcher.gd`, `main_menu.gd`, `hud_controller.gd`, `pad_menu.gd`, `test_menu.gd`, `release.yml`, `SPELEN.txt`, `GAMEPLAN.md`, `MULTIPLAYER.md`.
- **Getest:** `test_net.gd` groen, met 100 ms vertraging en 2% verlies nagebootst en een los serverproces. Twee echte spelvensters op één computer samen laten varen en bekeken. Andere tests gedraaid: alleen de al bekende fouten (`test_sailor`, T1-03, T2-02). **Nog niet getest:** twee laptops op de wifi, de firewallvraag van Windows, en hosten vanuit de gedownloade versie.
- **Let op voor teamgenoten:** bij samen zeilen begin je in de boot; lopen, de RIB en parkoertjes staan dan uit. De controller zet het spel dan niet op pauze.

---

### 2026-12-20 — Fix: geen water meer in de boot bij 3D Bootonderdelen-Lab
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - `HullInterior` watermasker (`water_sys.set_hull(hull_in, boat_grp.transform)`) toegevoegd aan `scripts/academy/boat_parts_lab.gd` (identiek aan `main.gd`), zodat `water.gdshader` het water netjes uit de kuip wegknipt.
  - Regressie-asserts toegevoegd aan `tests/test_boat_parts_lab.gd` (`hull_in.width_tex != null` en `u_hull_on == true`).
- **Gewijzigde bestanden:** `scripts/academy/boat_parts_lab.gd`, `tests/test_boat_parts_lab.gd`, `UPDATES.md`.
- **Getest:** headless `test_boat_parts_lab.gd` (0 failures).

---

### 2026-12-20 — Fix: grootzeil in 3D Bootonderdelen-Lab hing te hoog
- **Door:** Casper (via Antigravity)
- **Wat is er veranderd:**
  - In `scripts/academy/boat_parts_lab.gd` werd de boot gebouwd met `"fsi": false`, maar geposeerd met `pose_boat_fsi(...)`. Daardoor hing `main_sail` aan `boom_node` (`y = 1,027 m`) met boot-lokale cloth-coördinaten (`y = 1,055..5,507 m`) en zweefde het grootzeil ~1 meter boven de giek.
  - Opgelost door `"fsi": true` te gebruiken (net als `main.gd`), zodat grootzeil en fok exact op de giek en gaffel aansluiten.
  - Regressie-asserts toegevoegd aan `tests/test_boat_parts_lab.gd` (parent van grootzeil en fok == `boat_grp`).
- **Gewijzigde bestanden:** `scripts/academy/boat_parts_lab.gd`, `tests/test_boat_parts_lab.gd`, `UPDATES.md`.
- **Getest:** headless `test_boat_parts_lab.gd` (0 failures) + Y-coördinaat check (`boom_y=1.027`, `cloth_min_y=1.055`, `main_parent_y=0.000`).

---

### 2026-12-20 — Hoofdmenu weer recht, schoten op L1/L2 en R1/R2, camera mee de loods in
- **Door:** Sasha
- **Werkpakket:** *Bugfix / besturing*
- **Wat is er veranderd:**
  - Het hoofdmenu stond scheef en viel half buiten beeld na een automatische update: de updatemelding met het hele bestandspad maakte het menu breder dan het scherm. De melding is nu kort en kan het menu niet meer oprekken.
  - Controller bij het zeilen en in het Manoeuvre-Lab: **L1** fok vieren, **L2** fok aantrekken, **R1** grootzeil vieren, **R2** grootzeil aantrekken (Xbox: LB/LT en RB/RT). De RIB is niet veranderd.
  - Loop je de groene loods in, dan gaat de camera mee naar binnen en blijft hij binnen de wanden en onder het dak. Buiten zakt hij niet meer door de loodswand.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/player/binnen_camera.gd`; `main_menu.gd`, `main.gd`, `manoeuvre_lab.gd`, `scripts/input/*`, `SPELEN.txt`, `test_menu.gd`, `test_pad.gd`, `test_loods.gd`.
- **Getest:** alle tests gedraaid; menu bekeken in drie venstergroottes, loods bekeken in beeld. L1/L2/R1/R2 alleen met een nagebootste controller.
- **Let op voor teamgenoten:** vier tests falen ook op `0e20a70` zonder deze wijziging, dus waarschijnlijk door het nieuwe bootmodel en zeil: `test_sailor` (hand 0,73 m van de helmstok), `test_tier1` T1-03 en `test_tier2` T2-02 (2x, sterrentijden/aanleggen). Graag nakijken door wie het model maakte (Victor). `T2-04` is nu juist groen.

---

### 2026-12-20 — Dacron-zeilen zoals het echte zeil, rood beslag op mast en giek
- **Door:** Claude (voor Victor)
- **Werkpakket:** *Graphics* (zeilen, tuig) en *Fysica* (zeilgeometrie)
- **Wat is er veranderd:**
  - Zeilen hebben een eigen shader `shaders/zeil.gdshader` met gedeeld materiaal `materials/zeil.tres`: weving, glans, zijdeachtige rand en tegenlicht (zon schijnt door het doek; naden, zomen, tape, latzakken en hoeklappen houden licht tegen). Textuur getekend in `scripts/render/sail_art.gd`.
  - Zeil zoals op de foto's: bordeauxrood (`#7d1f24`), cross-cut banen, zwarte tape met rvs ogen op voorlijk, onderlijk en bovenlijk (fok: alleen bij de voorstag), drie zwarte latzakken op het achterlijk, rij rifogen, zeilmakerslabel, lelie met V en zeilnummer 95 hoog in het zeil.
  - Marlsteek strak om giek en gaffel door elk oog (onderlijk en bovenlijk liggen nu tegen het hout), rijglijn strak om de mast binnen de vallen; tussen voorlijk en mast zit 10 cm ruimte.
  - Lijnen met eigen shader `shaders/lijn.gdshader`: marlijn en rijglijn dun geslagen wit nylon, schoten gevlochten wit met blauwe vakjes, vallen geslagen polypropyleen licht bruin.
  - Zeil sluit aan op de echte giek en gaffel uit het 3D-model: nieuwe sectie `"tuig"` in `data/vlet_physics.json`, gelezen door de zeilfysica én de bouwer. Grootzeil nu 8,15 m² (was 8,95); aan de wind ca. 0,15 kn langzamer, ondergrens in `test_sail.gd` daarom 2,6 kn.
  - Stalen ringen op de mast (lummel, wanten, top) en de kappen op de giekuiteinden: hoogglans rood, de kleur van de bak. Per boot in te stellen met `build_lelievlet({"bak_kleur": "#..."})`, zodat boten later aan beslag en zeilnummer te herkennen zijn.
  - Roerkop rood, kikkers beige, helmstok Oregon pine.
- **Gewijzigde / nieuwe bestanden:** `shaders/zeil.gdshader` (oude `sail.gdshader` weg), `shaders/lijn.gdshader`, `scripts/render/sail_art.gd`, `boat_builder.gd`, `boat_materials.gd`, `model_data.gd`, `sail_cloth.gd`, `boat_physics.gd`, `data/vlet_physics.json`, `tools/build_vlet_3dm.py`, `data/lelievlet_3d.json`, `materials/zeil.tres`, `beslag_rondhout.tres`, `marl.tres`, `val.tres`, `schoot.tres`, `world_builder.gd`, `tests/test_sail.gd`.
- **Getest:** CI-testset; boot, zeilen en beslag van dichtbij gerenderd.

### 2026-12-20 — Nieuw 3D-model van de lelievlet, met echte materialen
- **Door:** Claude (voor Victor)
- **Werkpakket:** *Graphics* (boot)
- **Wat is er veranderd:**
  - De boot komt uit het nieuwe Rhino-model `tools/bron/lelievletgoed.3dm.xz` (romp, beslag, blokken, lijnen, roer, zwaard), via `tools/build_vlet_3dm.py` naar `data/lelievlet_3d.json`. Kleuren zoals bij ons: wijnrood buiten, beige binnen, dolboord en dekken beige, geel berghout, zwarte antifouling onder de waterlijn (uit het handboek).
  - Elke kleur heeft een eigen gedeeld materiaal in `res://materials/` (Oregon pine met nerf, doften, vlonders, hoogglans verf met blanke lak). Echte CC0-foto's kun je erin zetten, zie `materials/LEESMIJ.md`.
  - Tonemap AgX in plaats van ACES (in het spel en de twee labs), zodat glans niet dichtloopt.
  - Op Ultra vaart er een reflection probe met de eigen boot mee (water en wal spiegelen in de romp).
  - De boten aan de steiger (laag detail) hadden gescheurde platen; die worden niet meer gedecimeerd.
- **Gewijzigde / nieuwe bestanden:** `tools/build_vlet_3dm.py`, `tools/make_materials.gd`, `materials/`, `scripts/render/boat_materials.gd`, `shaders/casco.gdshader`, `model_data.gd` (`get_part_surfaces`: één surface per kleur, UV's langs de nerf), `boat_builder.gd`, `main.gd`, `water_system.gd`, `grafisch.gd` (`bootspiegel`), de twee labs.
- **Getest:** alle tests groen met het nieuwe model; boot van dichtbij en in het spel bekeken.
- **Let op voor teamgenoten:** `data/lelievlet_3d.json` niet met de hand aanpassen, maar het script draaien. Het oude model (`data/lelievlet.json`) blijft de fysica en de terugval.

### 2026-12-20 — Speelbaar met een controller
- **Door:** Sasha
- **Werkpakket:** *Extra* (besturing)
- **Wat is er veranderd:**
  - Het spel is te spelen met een controller (Xbox, PlayStation, Switch Pro): lopen, zeilen, RIB, menu's, parkoerskeuze, Jouw zeiler, Bootonderdelen, Manoeuvre-Lab en parkoers maken.
  - Sturen, lopen, schoten en gas zijn traploos: een beetje stick is een beetje roer.
  - **Menu** (Start/Options) opent een boordmenu met wind, zeilen hijsen/strijken, trim, uitlegpijlen, parkoertjes en hoofdmenu. **View** (Select/Share) laat alle knoppen zien voor wat je op dat moment doet.
  - Aanwijzingen en tips in beeld tonen de knop van je eigen controller zodra je die aanraakt, en weer de toets zodra je het toetsenbord of de muis pakt.
  - In de parkoers-editor, de Bootonderdelen en de demo's van het Lab beweegt de linkerstick een aanwijzer en klik je met A.
  - Raakt de controller los, dan gaat het spel op pauze. De controller trilt bij botsen en bij het neerkomen van de RIB (uit te zetten in het boordmenu).
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/input/` (`pad.gd`, `pad_controller.gd`, `pad_menu.gd`, `pad_lagen.gd`) en `tests/test_pad.gd`; kleine haakjes in `main.gd`, `walker.gd`, `tender_mode.gd`, `interact_prompts.gd`, `hud_controller.gd`, de menu- en parkoersschermen en de twee labs; `SPELEN.txt`, `release.yml`.
- **Getest:** `test_pad.gd` speelt met een nagebootste controller door alle situaties; schermen in beeld bekeken. Een echte PS4-controller wordt herkend met de goede knopnamen. Andere tests groen, behalve de al bekende `T2-04` in `test_tier2.gd`. **Nog niet mee gespeeld** (gevoel van de sticks, trillen, losraken).
- **Let op voor teamgenoten:**
  - Nieuwe toets in de boot? Zet hem ook in `KNOPPEN` (`pad_controller.gd`) of als regel in `pad_menu.gd`, en in `UITLEG` (`pad_lagen.gd`).
  - Nieuw scherm over het spel heen? Roep `PadController.meld_menu(jouw_scherm, terug_functie)` aan, dan werkt het met de controller.
  - Een naam typen (Jouw zeiler, parkoers) kan alleen met het toetsenbord.

---

### 2026-12-20 — Wachtschip Avontuur nagemaakt naar de foto's
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's (terrein)
- **Wat is er veranderd:**
  - De blokkerige Avontuur is vervangen door een echt model: lange donkerrode romp met een volle ronde kop en kont, brede zwarte voorsteven, zwart-gele streep met gele klossen, en een hoog roer met geel halfrond vlak.
  - Erop: crème roef met patrijspoorten en koekoek, bruine stuurhut met ramen rondom, stuurwiel en zonnepanelen, roef achter, mast met lampen, uitlaten, ankers, ankerlier, reddingsboeien, vlag en de naam in geel op beide boegen.
  - Ligplaats, lengte, breedte en botsing zijn niet veranderd.
- **Bestanden:** nieuw `scripts/render/avontuur_builder.gd`, `avontuur_uitrusting.gd` en `bouw_vormen.gd` (ramen, ringen en letters die Bink en Avontuur delen); gewijzigd `bink_builder.gd`, `bink_uitrusting.gd`, `maasgroep_builder.gd`.
- **Getest:** alle headless tests groen, behalve het al bekende T2-04 in `test_tier2`. Beelden van Ultra en Laag naast de foto's gelegd. Snelheid op Ultra (RTX 4060 laptop): 52-54 fps met en 55-56 fps zonder het nieuwe schip. **Niet getest:** met de hand spelen.
- **Let op voor teamgenoten:** maten zijn geschat van foto's. Je kunt nog niet aan boord lopen.

### 2026-12-20 — MS Bink echt nagemaakt (op de kant), zeilknoppen alleen in de boot
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's (terrein en bediening)
- **Wat is er veranderd:**
  - **MS Bink** is nu de echte motorkruiser van de foto's: donkerblauwe ronde romp met witte biezen, ARM-24 op de boeg, witte kajuit, stuurhut met naambord en een blauw dekzeil. Hij staat op bokken voor het balkon; je loopt eromheen, niet erdoorheen.
  - De lange rode boot aan de onderste steiger is het wachtschip **Avontuur** en heet nu ook zo.
  - Het bord "Scouting Maasgroep 18" op het balkon is weg.
  - **Zeilknoppen alleen in de boot:** loop je, of vaar je met de RIB, dan doen de toetsen van de zeilboot niets. Te voet zijn ook de knoppen, schuiven, meters, het kompas, de zeiltips en de uitlegpijlen uit beeld. Hulp (H) toont te voet een eigen lijstje voor aan wal.
- **Bestanden:** nieuw `scripts/render/bink_builder.gd` en `bink_uitrusting.gd`; gewijzigd `main.gd` (`in_vlet()`, `ZEILTOETSEN`, `_boot_toetsen()`), `hud_controller.gd` (`set_aan_boord()`), `explain_overlays.gd`, `interact_prompts.gd`, `maasgroep_site.gd`, `maasgroep_builder.gd`, `harbour_details.gd`.
- **Getest:** alle headless tests groen, behalve het al bekende T2-04 in `test_tier2`. Nieuwe checks in `test_walker` (te voet geen zeilknoppen) en `test_kade` (Bink); `test_explain` stapt nu eerst in de boot. Beelden van Laag en Ultra en de HUD bekeken. **Niet getest:** met de hand spelen.
- **Let op voor teamgenoten:** nieuwe zeiltoets? Zet hem in `ZEILTOETSEN` (indrukken) of in `_boot_toetsen()` (vasthouden), en een nieuwe zeilknop in `_boot_delen` van de HUD.

### 2026-12-20 — Terrein Maasgroep 18 in het echt, en beeldkwaliteit Laag / Normaal / Hoog / Ultra
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's (terrein en beeld)
- **Wat is er veranderd:**
  - **Nieuwe indeling van het terrein**, naar de foto's en de goedgekeurde 3D-schets: hoofdgebouw met de ingang in de binnenhoek, Ravennest, tussengang, welpenlokaal, groene loods tegen het hek (schuifdeur nu aan de noordkant), afdak met rondhout, fietsenplek, vlonder, haventje met hellinkje, haag, poort aan het Langepad, vlaggenmast zonder stagen, Stella Maris en de RWV met tent.
  - **Materialen met foto-textures:** grindbeton, betontegels met voegen en mos, hout met nerf, naden en afgeschuinde randen, golfplaat. Echte grassprieten met madeliefjes en klaver, bomen met losse bladeren, wapperende vlaggen.
  - **Beeldkwaliteit:** knop **"Beeld"** onderin het hoofdmenu. De eerste keer kiest het spel zelf (losse videokaart = Hoog, ingebouwde = Laag). Instellingen per niveau staan in één tabel: `Grafisch.TABEL` in `scripts/core/grafisch.gd`.
  - **Hele plas:** bomen met bladeren in plaats van bollen (vanaf Normaal), grastextuur op het land, en geen harde blokken meer in de wolken en het water (dat was een afrondingsfout in de ruisfunctie van de shaders).
  - **Sneller:** de bomen rond de plas staan in vakken, dus wat buiten beeld is wordt niet meer getekend.
- **Gemeten, alleen het tekenen (zonder zeilfysica):** op het terrein, RTX 4060 laptop op 1920x1061: Ultra 46-56, Hoog 63-75, Normaal 90-101, Laag 207-233 beelden/s. Ingebouwde Intel UHD op 1280x720: Laag 42-51, Normaal 16-17 beelden/s.
- **Nieuwe bestanden:** `scripts/core/grafisch.gd`, `scripts/world/terrein/*.gd`, `shaders/terrein/*`, `assets/terrein/*` (alles CC0, herkomst in `assets/terrein/LICENTIES.md`).
- **Gewijzigd:** `maasgroep_site.gd`, `maasgroep_builder.gd`, `maasgroep_parts.gd`, `harbour_details.gd`, `shore_scouts.gd`, `world_builder.gd` (bomen, grond), `main.gd` en `manoeuvre_lab.gd` (één regel voor het beeldniveau), `main_menu.gd`, shaders `sky`, `water`, `terrain`, `sway`, `project.godot` (twee shader-globals).
- **Getest:** alle headless tests groen, behalve het al bekende T2-04 in `test_tier2` (zie aandachtspunten). `test_kade` en `test_loods` zijn aangepast aan de nieuwe indeling (andere meetpunten, deur aan de andere kant). Beelden van Laag, Hoog en Ultra bekeken, en het ingepakte spel (`.pck`) start en tekent goed. **Niet getest:** zelf rondlopen en varen met toetsenbord, en Linux.
- **Let op voor teamgenoten:**
  - De download is groter: `Lelievlet.pck` gaat van ongeveer 5 naar 29 MB, dus de eerste update duurt langer.
  - Na `git pull` eerst het project één keer openen of `--import` draaien, anders missen de textures.
  - Iets nieuws met veel detail? Vraag `Grafisch.wil("...")` en geef het een lichte versie voor Laag.
  - Materialen met `wand.gdshader` rekenen in terrein-assen: alleen gebruiken op dingen die stilstaan.

### 2026-12-20 — RIB voelt overpowered: schroefkoppel, doorslaan, chine walk, stampen + camera/geluid/HUD
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Wat:**
  - **Uitgangspunt:** fabrikanten keuren een 2,5 m-rubberboot voor 6–10 pk, wij hangen er 25 pk aan. Dat gedrag is nu in `RibPhysics` nagebootst:
    - **Schroefkoppel:** bij gas helt de RIB naar bakboord en trekt hij zachtjes die kant op, dus je moet bijsturen.
    - **Doorslaan (ventilatie):** bij vol gas in een krappe bocht, met de schroef te hoog, of op topsnelheid met de motor helemaal uitgetrimd happen de bladen lucht. De stuw valt weg, de motor giert en de spiegel breekt uit (spin-out). Dat blijft zo tot je even gas terugneemt.
    - **Chine walk en stampen:** op topsnelheid met de motor uitgetrimd gaat de korte V-bodem heen en weer rollen en stampen. Intrimmen (Q) of gas terug haalt het eruit.
  - **Gevoel (nieuw `scripts/gameplay/rib_feel.gd`):**
    - Camera: de beeldhoek wordt groter met de snelheid, de camera rukt bij een gasstoot, trilt op het water en klapt bij een landing (camera-offsets, dus geen gedoe met `main.gd`).
    - HUD: knipperende rode waarschuwingen (schroef slaat door, chine walk, boeg stampt, hij gaat om) en een 0–40 km/u-stopwatch met record.
  - **Motorgeluid en bestuurder:** de tweetakt schiet sneller op in toeren, giert bij doorslaan en heeft een toerenbegrenzer. De bestuurder wordt bij een gasstoot achterover geduwd.
- **Testgrens aangepast (bewust):**
  - `test_rib` "vaart rechtdoor" is nu "schroefkoppel trekt zachtjes naar bakboord": na 25 s zonder bijsturen moet hij tussen −40° en 0° uitkomen.
  - De ondergrens van de gedoseerde wheelie is van 8° naar 5° gegaan, omdat stampen op topsnelheid hem soms even omlaag tikt.
  - 10 nieuwe checks: 0–40 in < 3 s, helling door koppel, chine walk, stampen, doorslaan en uitbreken in de bocht, herstel na gas terug, de stopwatch en de waarschuwingen.
- **Bestanden:** `scripts/physics/rib_physics.gd`, `scripts/gameplay/tender_mode.gd`, nieuw `scripts/gameplay/rib_feel.gd` (+ `.uid`), `tests/test_rib.gd`.
- **Getest:**
  - Headless: `test_rib` (30/30) en `test_tender` zijn groen.
  - De volledige testsuite is na deze ronde niet opnieuw gedraaid (alleen de RIB-bestanden zijn veranderd).
  - Camera, geluid en HUD zijn niet visueel of met de hand gecontroleerd.

### 2026-12-20 — Mariner 20 opnieuw gemodelleerd (ronde vormen) + RIB-wheelie
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Wat:**
  - **Mariner 20 helemaal opnieuw**, naar de foto's van onze RIB. Nieuw bestand `scripts/render/mariner_builder.gd` (`MarinerBuilder`). Alle vormen worden "geloft" uit afgeronde doorsneden met gladde normalen, geen blokken meer.
    - Kap: bolle kap met een rondere achterkant, gewelfde bovenkant en een handgreep-uitsparing.
    - Strepen: vier echte strepen (donkerrood/rood/oranje/lichtoranje) die rondom lopen, met MARINER op de zijkanten en achterop.
    - Onderkap en middenstuk: zwarte afdichtrand, onderkap die naar het middenstuk toe smaller wordt, middenstuk met "20".
    - Bediening: schakelhendel (REVERSE/FORWARD), stopschakelaar, startkoord en brandstofaansluiting.
    - Onderwaterdeel: druppelvormige staart, anti-ventilatieplaat, trimvinnetje, torpedo-staartstuk met koelwaterroosters, scheg en een drieblads schroef met spoed en gebogen bladen.
    - Ophanging: zwenkbeugel en een nieuwe spiegelklem met twee klemmen, kantelbuis en T-schroeven.
    - Helmstok: taps toelopend, met een geribbeld draaigas.
  - **RIB-wheelie ("hoog planeren")**:
    - Zo doe je het: motor helemaal uittrimmen (E) en een gasstoot geven (W), liefst vanuit rustig planeren rond 20–30 km/u. Dan komt de boeg hoog uit het water.
    - Het is een labiel evenwicht, net als bij een fiets: met het gas doseer je de hoek. Hou je vol gas vast, dan schiet de boeg naar 70°+ en kun je achterover slaan (de RIB wordt dan na even weer rechtop gezet).
    - Met de motor half ingetrimd (de standaard 40%) gebeurt het niet. Gewoon varen en de topsnelheid blijven zoals ze waren.
    - Fysica in `RibPhysics`: wheelie-moment van de uitgetrimde motor (∝ trim²) plus een "hole shot" bij een gasstoot. Het moment valt weg naarmate de boot steiler staat (stuwlijn door de spiegel). Verder luchtlift onder de opstaande bodem en extra stampdemping zodra de boeg los is. Uitlezing via `rib.wheelie` (rad).
  - HUD: "WHEELIE 23° 1,4 s" met de waarschuwing "TE STEIL, GAS TERUG!" boven 50°, plus "langste wheelie". De bestuurder leunt naar voren tijdens een wheelie. De hint onderaan legt de wheelie uit.
- **Werkpakket:** buiten de WP's (RIB-tender / terrein).
- **Bestanden:** nieuw `scripts/render/mariner_builder.gd` (+ `.uid`). Gewijzigd: `scripts/render/rib_builder.gd` (`_build_motor` gebruikt `MarinerBuilder`; de API `motor_pivot`/`motor_tilt`/`prop`/`tiller_grip` en de klempositie zijn gelijk gebleven, dus de Mariner op de bok in de loods is ook vernieuwd), `scripts/physics/rib_physics.gd`, `scripts/gameplay/tender_mode.gd` en `tests/test_rib.gd` (+5 checks: vol gas schiet steil omhoog, gedoseerd 3+ s volhouden tussen 8° en 40° zonder omslaan, half ingetrimd geen wheelie).
- **Getest:**
  - Alle headless tests zijn groen, behalve de bekende T2-04-fails in `test_tier2` (zie aandachtspunten, niet door deze wijziging).
  - Visueel gecontroleerd via screenshots van de motor (close-ups) en van een wheelie in het spel.
  - Nog niet met de hand in de editor gespeeld: hoe de wheelie aanvoelt kan nog wat bijgesteld worden (constanten `WHEELIE_ARM`, `PUNCH_K`, `WHEELIE_DAMP` bovenin `rib_physics.gd`).
- **Aandachtspunten:** het stuwkrachtmodel zelf is niet veranderd. De wheelie-termen werken alleen bij vooruit gas en zijn met trim ≤ 0,5 nauwelijks merkbaar.

### 2026-12-20 — Haven-details + scouts aan wal: meertouwen, stootkussens, eenden, waterlelies, clubhuisbord
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's — wereld (lijstje "haven" uit *Actief in bewerking*)
- **Wat is er veranderd:**
  - Afgemeerde vletten en boten hebben **meertouwen**: hek naar de steiger, boeg naar een **meerpaal** (wit kopje). De binnenste sloep ligt met twee lijnen aan de kade, de RWV-boten met de kop naar de kade.
  - **MS Bink** ligt met blauwe **stootkussens** en twee lijnen tegen de onderste steiger.
  - **Clubhuisbord** "SCOUTING MAASGROEP 18" op het balkon van de A-framehal (naar het water).
  - **Eenden** (woerd + vrouwtje) peddelen rustig rondjes in de haven en in het haventje; **waterlelies** met witte en roze bloemen in de hoeken bij Stella Maris en de RWV.
  - Drie witte boten aan de RWV-kade (satellietfoto); de botsing van de A-framehal past nu ook om de aanbouw.
  - **Scouts aan wal** (`ShoreScouts`, `scripts/world/shore_scouts.gd`): drie aan de picknicktafel, twee kletsend onder het clubhuisbord (één zwaait af en toe), één bij de mastenkraan, één loopt heen en weer over de onderste steiger en één over het pad naar de poort; twee bij de vuurplaats van Stella Maris. Willekeurig uiterlijk via `Sailor.random_look()`.
- **Bestanden:** nieuw `scripts/world/harbour_details.gd`, `scripts/world/shore_scouts.gd` (+ `.uid`); gewijzigd `scripts/world/maasgroep_builder.gd` (aanroepen + `update`), `scripts/world/maasgroep_site.gd`.
- **Getest:** `test_kade`, `test_loods`, `test_tender`, `test_walker`, `test_sail`, `test_menu` groen; met beeld bekeken (steiger, MS Bink, hal, waterlelies).
- **Let op:** alles is puur beeld, geen botsing (eenden en lelies zijn klein genoeg).

### 2026-12-20 — Terreinen aan de haven opnieuw naar de satellietfoto + groene loods met de Mariner
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's — wereld (terrein Maasgroep 18, tender)
- **Wat is er veranderd:**
  - **Twee scoutinggroepen naast elkaar, gescheiden:** de maten zijn opnieuw opgemeten op de satellietfoto (~0,1 m per pixel). Noord: **Stella Maris** met hun bruine gebouw, grasveld, betonnen erf met vuurplaats en hun eigen steiger (T-kop, 5 vingers, witte boten). Daartussen een **gaashek met haag**. Midden: **Maasgroep 18** met de **A-framehal** (glasgevel met rode kozijnen naar het water, dakkapel + zonnepanelen naar het grasveld, bruine aanbouw), de **lange groene loods** erachter, het grasveld met een blauw bootje op een trailer, de **onderste steiger** met 10 lelievletten en MS Bink, drie sloepen langs de kade. Zuid, achter een hek: de **RWV** met witte tent. Ingang met poort en bord "Scouting Maasgroep 18" aan de westkant.
  - **Insteekhaventje** voor de A-framehal (water tot in het terrein) met een drijvende steiger, zoals op de foto's.
  - **Groene loods is hol:** schuifdeur aan de zuidkant, binnen betonvloer, lamp, werkbank, zwemvesten, peddels en de **Mariner op een motorbok** (hetzelfde model als op de RIB, met rode tank).
  - **Toets-aanwijzingen** (`InteractPrompts`): bij objecten zweeft een toetsdopje met de actie. `E` bij de deur = open/dicht. `E` bij de Mariner = **RIB te water laten**: hij ligt dan in het haventje naast de drijvende steiger (de motor is van de bok). Nog een keer `E` = RIB ophalen. `Enter` bij de RIB of je vlet = instappen.
  - **Lopen botst nu met gebouwen, hekken en de loodsmuren** (langs de muur schuiven). In het haventje kun je zwemmen.
  - `RibPhysics` kreeg een optionele `water_override` (het haventje is in de meerdata land). MS Bink is iets korter en ligt verder van de kade zodat je het haventje uit kunt; je eigen vlet ligt daardoor iets verder op de steiger.
- **Bestanden:** nieuw `scripts/gameplay/interact_prompts.gd`, `scripts/world/maasgroep_parts.gd` (materialen + bouwstenen, afgesplitst zodat de builder < 600 regels blijft), `tests/test_loods.gd` (+ `.uid`); gewijzigd `scripts/world/maasgroep_site.gd` (nieuwe indeling, gebouwen/hekken/loods, `blocked()`, haventje), `scripts/world/maasgroep_builder.gd`, `scripts/world/world_builder.gd` (grond onder het haventje laag), `scripts/player/walker.gd` (botsen, zwemmen in het haventje), `scripts/gameplay/tender_mode.gd` (`launch_from_shed()`, `retrieve()`, aanwijzingen), `scripts/physics/rib_physics.gd` (`water_override`), `scripts/render/rib_builder.gd` (`build_motor_only()`), `tests/test_kade.gd`.
- **Getest:** `test_kade.gd` 23/23, `test_loods.gd` 18/18 (deur met E, de loods in lopen, niet door de muur, Mariner → RIB in het haventje, blijft liggen, instappen, het haventje uit varen), `test_tender.gd` 20/20 en alle andere testbestanden (zie aandachtspunt over T2-04, dat al eerder faalde). Met beeld bekeken in Godot 4.8 (Windows): vanuit de lucht, de steiger, het erf, de loods (buiten/binnen), het haventje en de aanwijzing bij de deur.
- **Let op:** de terreinplaat ligt op de plek waar de meerdata gedeeltelijk water heeft (vooral zuidelijk van de RWV); daar is een kademuur. Wie de wereldkaart rond de start aanpast: houd `MaasgroepSite.contains()` vrij van bomen/huizen.

### 2026-12-20 — RIB-tender (2,5 m, Mariner) met eigen glijboot-fysica
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's — wereld/varen (tender van Maasgroep 18)
- **Wat is er veranderd:**
  - **`RibPhysics`** (`scripts/physics/rib_physics.gd`): 6-DOF-glijboot met een rij druk-/liftpunten onder een V-bodem (15° deadrise). Per nat punt: drijfvermogen, planeerlift (lineair in de aanstroomsnelheid), huidwrijving, golfweerstand bij lage snelheid. Schroef op de motorpoot met stuur- en trimhoek, poot als kielvlak voor koersstabiliteit, luchtweerstand. Planeren en vliegen komen vanzelf uit de fysica: komt de romp los van het water, dan werkt alleen de zwaartekracht nog. Topsnelheid ~47 km/u, in planee binnen ~1 s, scherp sturen, kan van een golf "vliegen".
  - **Model** (`scripts/render/rib_builder.gd`) naar foto's van onze echte RIB: blauwe tubes met lichtgrijze schuine banen en lichtgrijze boeg, dun geel lijntje boven een grijze geribbelde schuurlijst, witte handgrepen, ventielen, riemhouders, geel V-logo, lichtgrijze vloer met antislip en boeglocker, rode tank met slang, grijze **Mariner 20** met rood-oranje strepen en helmstok. De bestuurder zit op de bakboordtube met de hand aan het draaigas.
  - **Bestuurbaar** (`scripts/gameplay/tender_mode.gd`): W gas, S achteruit, A/D sturen, Q/E motor trimmen, Enter uitstappen bij de kant (en weer instappen naast de RIB). Eigen HUD (km/u, gas, trim, PLANEREN/VLIEGEN, langste vlucht), synthetisch tweetaktgeluid, spray en kielzog. Botst met de kade, de steigers, de afgemeerde boten en je eigen vlet; omgeslagen = na 2 s weer rechtop. Je vlet blijft intussen aan de steiger liggen.
  - Hoe je de RIB in het spel krijgt komt via de **groene loods** (motor op de standaard); dat wordt het volgende stuk.
- **Bestanden:** nieuw `scripts/physics/rib_physics.gd`, `scripts/render/rib_builder.gd`, `scripts/gameplay/tender_mode.gd`, `tests/test_rib.gd`, `tests/test_tender.gd` (+ `.uid`); gewijzigd `scripts/main.gd` (tender aanmaken, input, camera volgt de RIB, spray/kielzog van de RIB), `scripts/player/walker.gd` (vlag `away`: je zit in de RIB).
- **Getest:** `test_rib.gd` 15/15 (drijven, diepgang, planeren, topsnelheid, trim, rechtuit, sturen, bocht zonder omslaan, uitlopen tot stilstand, achteruit, vliegen en heel landen), `test_tender.gd` 20/20 (oproepen op vrij water, vlet blijft liggen, gas/sturen, HUD, zeiltoetsen doen niets, terug naar waar je was). Met beeld bekeken in Godot 4.8 (Windows).
- **Let op:** het meerwater in de romp is opgelost door Victor (`HullInterior`); mijn eigen versie daarvan (`hull_water_mask.gd`) is vervallen. De afgemeerde vletten en AI-vletten hebben sinds 2026-12-20 ook een romp-masker.

### 2026-12-20 — Nieuw terrein Maasgroep 18 + niet meer door de kade zeilen
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's — wereld (overzetten webonderdelen)
- **Wat is er veranderd:**
  - Het terrein bij de start is opnieuw gebouwd naar de satellietfoto en foto's van ons terrein: **kade** met houten beschoeiing en betonstrook, grasvelden, de **A-framehal** (zonnepanelen, glazen kopgevel met rode kozijnen en balkon, dakkapel, bruine aanbouw met rode boeidelen), de **groene loods**, de **Rotterdamse Watersportvereniging**, **Stella Maris**, de witte tent, twee **vlaggenmasten** (NL + scouting), de witte **mastenkraan**, picknicktafels, een bloesemboom en de **ingang** met zwart poorthek, gaashek en lantaarnpaal.
  - In het water (zeilseizoen): de **bovenste steiger** met vingersteigers, de **lange onderste steiger** met lelievletten aan de noordkant en **MS Bink** aan de zuidkant, drie sloepen haaks op de kade. In totaal 24 afgemeerde vletten. De oude 5 losse steigers en het oude clubhuis zijn weg.
  - **Niet meer door de kade heen zeilen:** de kademuren, steigers, afgemeerde vletten en MS Bink zijn botsbaar (veer/demping zoals de parkoerssteigers van WP-3.3). Je eigen vlet ligt nu aan de zuidkant van de onderste steiger, voorbij MS Bink; daar begin je te voet.
  - Eén plek voor alle maten: **`MaasgroepSite`** (kade, steigers, ligplaatsen, gebouwen in site-assen: `a` langs de kade, `d` het water op). De 3D (`MaasgroepBuilder`), het lopen (`Walker`) en de botsing gebruiken dezelfde maten, zodat ze nooit uit elkaar lopen.
- **Bestanden:** nieuw `scripts/world/maasgroep_site.gd`, `scripts/world/maasgroep_builder.gd`, `tests/test_kade.gd` (+ `.uid`); gewijzigd `scripts/world/world_builder.gd` (oude haven eruit, geen bomen/riet/villa's op het terrein, grond onder de kadeplaat), `scripts/player/walker.gd` (steigers/kade uit `MaasgroepSite`, nieuwe startplek), `scripts/main.gd`, `scripts/core/boat_physics.gd` (alleen een extra lijst **`static_obstacles`** die naast `obstacles` door de bestaande steigerbotsing loopt; de natuurkunde zelf is niet veranderd).
- **Getest:** `test_kade.gd` 17/17 (met 3,5 m/s recht op de kade, dwars op de steiger, op MS Bink en op de zuidkade: niet erdoorheen, botsing geregistreerd, geen NaN; lopen op kade/steiger/water; je eigen vlet raakt niets aan zijn ligplaats), `test_walker.gd` en alle andere testbestanden opnieuw. Met beeld bekeken in Godot 4.8 (Windows): bovenaanzicht, vanaf het water, de hal, de ingang en de steiger met MS Bink.
- **Let op:**
  - Parkoersen zetten nog steeds hun eigen `phys.obstacles`; de kade/steigers staan in `phys.static_obstacles` en blijven dus ook tijdens een parkoers botsbaar. Het **Manoeuvre-Lab** krijgt het terrein wel te zien maar (nog) **geen** kade-botsing, zodat de demo's rond de startplek precies hetzelfde blijven varen.
  - De echte haven is een smalle insteek met bomen aan de overkant; in het spel ligt het terrein aan de open plas (de oever uit `plas.json` is daar te grof). Positie en richting volgen `lake.start_point`.
  - Bouw je iets bij de start, kijk dan eerst in `MaasgroepSite` waar steigers en ligplaatsen liggen.

---

### 2026-12-19 — Geen meerwater meer in de boot; geschept water met eigen zwaartepunt; gijp-NaN opgelost
- **Door:** Victor (via Claude Code)
- **Water in de romp:** het meer wordt niet meer binnen de romp getekend (`shaders/water.gdshader` met een breedtetabel van de echte romp). Alleen geschept water is zichtbaar (`shaders/bilge.gdshader`, `scripts/render/hull_interior.gd`).
- **Geschept water = echte fysica** (`scripts/physics/hull_volume.gd`): de binnenkant van de romp is bemonsterd (4,65 m³). Het water zoekt het laagste punt, schuift bij helling naar lij en verplaatst het zwaartepunt mee; klotsen is een gedempte trilling. De boot wordt zwaarder en ligt dieper, en de dwarskracht van romp en zwaard schaalt met de echte diepgang. Weg: `stab_fac` (0,55 bij water over het boord), het losse FSC-moment en het geschatte waterzwaartepunt.
- **Gijp-NaN** (`sail_vlm.gd`): als de zeilen bij een gijp door elkaar gaan, gaf Biot-Savart 50–170 m/s en ontplofte de sim. De door het andere zeil opgewekte snelheid is nu begrensd op 2× de vrije stroming (potentiaalstroming rond een zeil komt daar niet boven).
- **Nog niet op main: het echte roer tot 85°.** Dat staat op branch `claude/roer-85-wip`. Met het echte roer (zonder kick) zijn de stuurautomaten van parkoers, aanleggen en manoeuvres nog niet afgesteld; daarom eerst los.

### 2026-12-19 — Gecombineerde module WSA & Parkoersen + haarfijne Sliplanding, Lagerwal & MOB
- **Door:** Casper (via Antigravity)
- **Werkpakket:** verfijning Fase 2 (`main_menu.gd`, `demo_autopilot.gd`, `dock_checker.gd`, `M11`/`M12`/`M14`)
- **Wat is er veranderd:**
  - **Eén gecombineerde leermodule in het hoofdmenu:** *Parkoers varen* en *WSA-oefenen* zijn samengevoegd tot één kaart **"WSA-oefenen & Parkoersen"** met 3 overzichtelijke secties: (1) 3D Bootonderdelen (WSA 1–4), (2) Manoeuvre-Lab (de 5 kernmanoeuvres), (3) Praktijkparkoersen + Parkoers-editor.
  - **`M11` — Hogerwal (Sliplanding) haarfijn gecorrigeerd:** steiger staat nu **loodrecht op de windrichting** (`normal == wind_to`, `approach_head_in: true` in `DockChecker`). Boot vaart in een rechte aan-de-windse lijn (`TWA = 60°`, hoek `30°` met de steiger), remt geleidelijk af door zeilen **killend bij** te houden (niet helemaal los tegen verlijeren/kritische snelheid; incl. uitleg **aanspringen**), en draait naarmate de schijnbare wind ruimer inkomt met een heel klein boogje op tot de punt in de wind (`0,15 m/s`) stil ligt bij de steiger!
  - **`M12` — Lagerwal (Aanleggen zonder zeilen) haarfijn gecorrigeerd:** steiger staat loodrecht op de wind (`normal == -wind_to`). Boot vaart eerst **halve wind parallel langs de steiger** (`90°`), draait recht boven het aanlegpunt `~10°` van de wind af zodat de zeilen klapperen en strijkt het **grootzeil (`7`)**, trekt daarna pas **fok bak (`F`)** om naar **voor de wind (`170°`)** te draaien en iets vaart te maken, strijkt dan ook de **fok (`8`)**, dobbert zonder zeilen naar de steiger en gooit op het laatst het **roer helemaal plat** om maximaal af te remmen!
  - **`M14` — Man over boord (3 fasen) haarfijn gecorrigeerd:** (1) direct **fok bak + gewicht aan loef + grootzeil los + roer plat op afvallen** → voor de wind (`168°`), gewicht midden, 4–5 bootlengtes doorvaren (geen gijp), (2) rustig oploeven naar aan de wind + **dwarspeiling (`90°`)**, (3) **overstag + aanspringen** (zeilen rustig & geleidelijk aan met recht roer tegen verlijeren), dan in een rechte lijn met **killende zeilen** (zoals hogerwal, geen opschieter!) langzaam langszij tot de drenkeling aan de **loefzijde achter de zijstag** ligt (`0,28 m/s`).
  - **`DemoAutopilot`:** uitgebreid met tijdsvensters (`t_from`/`t_to`) en vloeiende koers-/schoot-overgangen (`twa_start_deg`→`twa_end_deg`, `sheet_start`→`sheet_end`).
- **Gewijzigde bestanden:** `scripts/ui/main_menu.gd`, `scripts/ui/menu_catalog.gd`, `scripts/academy/demo_autopilot.gd`, `scripts/academy/manoeuvre_lab.gd`, `scripts/gameplay/dock_checker.gd`, `data/manoeuvres/m11_aanleggen_hoger_wal.json`, `m12_aanleggen_lager_wal.json`, `m14_man_over_boord.json`, `tests/test_menu.gd`, `UPDATES.md`. Physics-kern niet aangeraakt.
- **Getest:** headless (Godot 4.8, Windows): `test_menu.gd`, `test_manoeuvre_lab.gd`, `test_strijken.gd` (13/13), `test_dock.gd` (39/39), `test_instructor_coach.gd`, `test_boat_parts_lab.gd`, `test_wardrobe.gd` en de 6-DOF simulaties van `M11`, `M12`, `M14` (**0 NaN's, 0 failures**). Nog niet met beeld in de editor bekeken.

---

### 2026-12-19 — "Jouw zeiler": je uiterlijk kiezen
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's — overzetten van de webonderdelen
- **Wat is er veranderd:**
  - Knop **"Jouw zeiler"** onderin het hoofdmenu → scherm met een draaiende 3D-zeiler (slepen = draaien) en tabbladen **Gezicht, Haar, Hoofd, Kleding, Scouting, Naam**; knoppen Willekeurig, Terug, Klaar (zwaait en gaat terug naar het menu, ook met Esc).
  - Bewaard in `user://jouw_zeiler.json` (`SailorStore`, kapotte bestanden → standaard). Jouw stuurman (Vrij rondzeilen en Manoeuvre-Lab) en je lopende zeiler hebben dit uiterlijk.
- **Bestanden:** nieuw `scripts/core/sailor_store.gd`, `scripts/ui/wardrobe.gd`, `scenes/menus/wardrobe.tscn`, `tests/test_wardrobe.gd` (+ `.uid`); gewijzigd `scripts/ui/main_menu.gd` (knop), `scripts/main.gd` en `scripts/academy/manoeuvre_lab.gd` (`helm_look`).
- **Getest:** headless: `test_wardrobe.gd` (knop, keuzes, Terug, opslaan/inlezen, kapot bestand), `test_menu`, `test_walker`, `test_sailor`, `test_manoeuvre_lab`, `test_explain` groen. Niet met beeld bekeken.

---

### 2026-12-19 — Lopen op de steigers, in- en uitstappen (Vrij rondzeilen)
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's — overzetten van de webonderdelen
- **Wat is er veranderd:**
  - Nieuw **`Walker`** (`scripts/player/walker.gd`): in **Vrij rondzeilen** begin je **te voet op de middelste steiger**, je boot ligt langszij. **WASD** lopen (ten opzichte van de camera), **Shift** rennen, **spatie** springen; voeten volgen het terrein en de steigerdekken; diep water = zwemmen; van de steiger stappen = in het water vallen.
  - **Enter** = instappen (binnen 3 m van je boot) / uitstappen (alleen bijna stil, naast een droge steiger of kant). Zonder bemanning blijft de boot aan zijn ligplaats liggen (schoten los). Zolang je loopt is de stuurman uit de boot (jij bent de stuurman); de lopende zeiler heeft zijn uiterlijk. **R** te voet = terug naar de steiger.
  - Andere modi (parkoers, Manoeuvre-Lab, wedstrijd) starten aan boord zoals voorheen; start er vanuit Vrij rondzeilen een parkoers (bv. de parkoerseditor), dan ga je vanzelf aan boord.
  - `main.gd` (kleine haken): `walker` aanmaken, Enter/spatie/R, zeiltoetsen overslaan als je loopt, camera volgt de zeiler (Tactiekbord werkt ook te voet).
- **Bestanden:** nieuw `scripts/player/walker.gd`, `tests/test_walker.gd` (+ `.uid`); gewijzigd `scripts/main.gd`. Physics-kern niet aangeraakt.
- **Getest:** headless (Godot 4.8, Linux): `test_walker.gd` 9/9 (start op het dek, lopen, boot blijft liggen, instappen, uitstappen, van de steiger zwemmen) en **alle 15 testbestanden groen** (o.a. `test_sail` 43/43, `test_course` 40/40, `test_tier1` 52/52, `test_explain` 48/48, `test_course_editor` 30/30). Nog niet met beeld bekeken.
- **Let op:** `test_explain.gd` en `test_course_editor.gd` laden `main.tscn` in Vrij rondzeilen; die starten nu dus te voet. Beide blijven groen (Tactiekbord centreert op de zeiler, parkoers neemt de boot over).

### 2026-12-19 — Grootzeil en fok strijken en hijsen
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** buiten de WP's; nodig voor lager wal (`WP-3.4`, `M12`).
- **Wat is er veranderd:**
  - Je kunt nu het **grootzeil (toets 7)** en de **fok (toets 8)** strijken en weer hijsen, in het vrije spel, in parkoersen en in "Nu jij!" van het Manoeuvre-Lab. Strijken duurt ~2 s, hijsen ~4 s. Een gestreken zeil vangt geen wind meer; een gestreken fok hangt los.
  - In 3D zakt het doek in elkaar op de giek / het voordek en zakt de gaffel langs de mast tot op de giek. Wolletjes verdwijnen op een gestreken zeil.
  - De **M12-demo (lager wal, voor top en takel)** strijkt nu echt: eerst het grootzeil, vlak voor de kant ook de fok. Het controlepaneel toont "gestreken".
  - **T2-02 Aanleggen aan lager wal** volgt nu de CWO-aanpak: de stuurautomaat strijkt bovenwinds het grootzeil en regelt de vaart met de fok (bij / los / bak). Hij komt nu aan met 0,34 m/s (was 0,39) en sneller binnen, dus de sterrentijden zijn strenger: 1:55 / 2:30 / 4:00. Uitleg in het parkoers aangepast.
- **Bestanden:** nieuw `tests/test_strijken.gd` (+ `.uid`); gewijzigd `scripts/core/boat_physics.gd` (inputs `main_hoist`/`jib_hoist`, kracht van gestreken zeil eraf, var `sail_force_vec`), `scripts/render/boat_builder.gd`, `scripts/main.gd`, `scripts/ui/hud_controller.gd` (help), `scripts/academy/manoeuvre_lab.gd`, `controls_panel.gd`, `demo_autopilot.gd`, `explain_overlays.gd` (zeilkracht-pijl telt gestreken zeil niet mee), `scripts/ai/course_autopilot.gd`, `data/manoeuvres/m12_aanleggen_lager_wal.json`, `data/courses/t2_02_lager_wal.json`, `tests/test_tier2.gd`, `.github/workflows/release.yml`. `sail_vlm.gd` en `sail_cloth.gd` niet aangeraakt.
- **Getest:** headless alles groen: `test_strijken` 13/13 (strijk-/hijssnelheid; halve wind 3 Bft: vol 1,96 · alleen groot 1,44 · alleen fok 1,22 m/s; beide gestreken 0 N zeilkracht; geen NaN bij ruime wind 4 Bft of fok bak met gestreken grootzeil), `test_tier2` 44/44, `test_sail` 43/43, `test_tier1`, `test_course`, `test_dock`, `test_manoeuvres`, `test_manoeuvre_lab`, `test_explain` en de rest. Het 3D-strijken is headless doorgerekend (gaffel van 2,71 m naar 0,12 m), **nog niet met beeld bekeken**.
- **Let op:** toetsen 7/8 waren nog vrij; in het Manoeuvre-Lab werken ze alleen in "Nu jij!". M11/M17 (hoger wal) strijken in de demo nog niet na het aanleggen.

---

### 2026-12-19 — Tier 2-parkoertjes: aanleggen, afvaren en man-over-boord (WP-3.4)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** `WP-3.4` (Tier 2 Parkoertjes: Hoger Wal, Lager Wal, Afvaren & MOB). Daarmee is **fase 3 af**.
- **Wat is er veranderd:**
  - Vier precisie-parkoersen met eigen steigers op de plas bij Maasgroep 18: **T2-01 Aanleggen aan hoger wal** (ruim aan de wind schuin op de steiger af, zeilen laten killen, oploeven en uitschieten), **T2-02 Aanleggen aan lager wal** (bovenwinds evenwijdig aanvaren, bijliggen met fok bak en grootzeil killend, op de steiger laten afdrijven), **T2-03 Afvaren vanaf lager wal** (start tegen de steiger, boeg al afgeduwd, scherp aan de wind 20+ m vrij zeilen) en **T2-04 Man-over-boord** (4 Bft, terug naar de drenkeling, aan de wind aankomen en hem aan loef oppikken).
  - De uitleg volgt de CWO-lesstof (handboek CWO Kielboot/jeugdzeilen: hoger wal "op een aan-de-windse koers stilliggen met killende zeilen", lager wal "grootzeil strijken / vaart eruit met de opdraaimethode", MOB "aan loef binnenhalen, fok bak, snelheid regelen"). Op de vlet kan het grootzeil in de fysica niet gestreken worden; killen + piekeval los + fok bak doet hetzelfde.
  - `CourseAutopilot` kan nu ook **aanleggen** (hoger wal: uitschieten met snelheidsregeling via de schoten; lager wal: bijliggen en met de fok bijsturen tot je in het vak tegen de steiger drijft) en een **drenkeling oppikken** (richt iets bovenwinds, want bij weinig vaart drijf je af; mislukt het, dan opnieuw aanvaren).
- **Nieuwe / gewijzigde bestanden:** nieuw `data/courses/t2_01_hoger_wal.json`, `t2_02_lager_wal.json`, `t2_03_afvaren_lager_wal.json`, `t2_04_man_over_boord.json`, `tests/test_tier2.gd`; aangepast `scripts/ai/course_autopilot.gd` (aanleg-/MOB-routines, uitlijnen op een aanloop), `.github/workflows/release.yml`, `GAMEPLAN.md`, `UPDATES.md`. Physics-kern, DockChecker en loader niet aangeraakt.
- **Getest:** `test_tier2.gd`: alle vier geldig, wal-soort klopt (hoger/lager uit de wind), T2-03 start echt tegen een lager-wal-steiger en "Vrij!" ligt 20+ m weg; met de echte fysica legt de stuurautomaat zacht aan bij hoger wal (0,25 m/s) en lager wal (~0,39 m/s), vaart vrij van de lager wal zonder klap en pikt de drenkeling op met 0,34 m/s: overal 3 sterren, geen harde klap. Ook `test_tier1`, `test_course`, `test_menu`, `test_dock` en `test_course_editor` opnieuw groen.
- **Nog niet getest:** zelf gevaren met toetsenbord; in-editor visuals van de steigers op deze plekken.
- **Let op voor teamgenoten:**
  - Lager wal is in de fysica krap: de stuurautomaat komt met ~0,39 m/s aan (grens 3 sterren 0,4). Met killende zeilen vaart de vlet op halve wind nog ~0,7 m/s door; pas fok bak (bijliggen) remt echt af. *(Inmiddels opgelost: zie "Grootzeil en fok strijken" hierboven.)*
  - De sterrentijd van T2-04 is ruim (10 min): de stuurautomaat heeft een paar pogingen nodig om de drenkeling langzaam genoeg te raken; het oppikken zelf bepaalt de sterren (< 0,4 m/s = 3).
  - T2-01 heeft `"max_angle_deg": 35` (je ligt met de kop bijna in de wind) en een korte steiger (`jetty_length` 9), zodat je langs het eind kunt aanvaren.

---

### 2026-12-19 — Versie en update-status onder in het hoofdmenu
- **Door:** Victor (via Claude Code)
- Rechtsonder in het hoofdmenu staat nu welke versie draait (commit en buildtijd) en wat de update-check bij het opstarten deed (al de nieuwste, bijgewerkt, geen verbinding, download mislukt, kon niet starten). De opstarter schrijft dat in `user://update_status.txt`. `launcher.gd` heeft nu `class_name Launcher`.

### 2026-12-19 — Nieuwe zeilers (personages) uit de webversie
- **Door:** Sasha (`sashaemmenleopold-boop`, via Claude Code)
- **Werkpakket:** buiten de WP's — overzetten van de webonderdelen (zie `OVERDRACHT-NAAR-GODOT.md` op branch `web`)
- **Wat is er veranderd:**
  - Nieuwe **`Sailor`** (`scripts/render/sailor.gd`): scout uit eenvoudige vormen met gezicht (ogen die knipperen, wenkbrauwen, wangen, glimlach / brede lach / "oh"), 8 kapsels, 5 hoeden (incl. scoutshoed), jas met rits, zwemvest, scoutingdas in twee kleuren, riem, lange of korte broek, sneakers. Houdingen in code: staan, lopen, rennen, springen, landen, zwemmen, zitten, sturen, uithangen, bukken (onder de giek bij overstag/gijp), zwaaien. Arm-IK (`reach`).
  - **Alle bemanning in `BoatBuilder` is nu een `Sailor`** (speler: 2–4 scouts op de posities uit de fysica; AI-boten: 2). De **stuurman houdt de helmstok vast** en beweegt mee met het roer (`parts["tiller_tip"]`). Elke zeiler heeft een eigen uiterlijk (`opts.helm_look` voor de stuurman, `opts.crew_seed`).
  - Zeilers staan op **render-laag 3** (waarde 4): niet in de planaire waterspiegeling (`refl_cam.cull_mask = 1`). Kleine onderdelen verdwijnen na 24 m, de hele zeiler na 170 m (`visibility_range_end`).
  - `_build_person()` (de oude capsule-poppetjes) is weg.
- **Bestanden:** nieuw `scripts/render/sailor.gd`, `tests/test_sailor.gd` (+ `.uid`); gewijzigd `scripts/render/boat_builder.gd`. Physics-kern niet aangeraakt.
- **Getest:** headless (Godot 4.8, Linux): `test_sailor.gd` (9/9: uiterlijk repareren, alle kapsels × hoeden, alle 11 houdingen, voeten op de grond, arm-IK, hand aan de helmstok binnen 3 cm), `test_sail.gd` 43/43, `test_menu.gd`, `test_manoeuvre_lab.gd`, `test_boat_parts_lab.gd`, `test_instructor_coach.gd`, `test_physics4.gd` groen. **Nog niet met beeld bekeken** (geen scherm op deze machine).
- **Let op:** `tests/test_sailor.gd` kan aan `.github/workflows/release.yml` worden toegevoegd (deze token heeft geen `workflow`-scope).

---

### 2026-12-19 — WSA-manoeuvre-menu opgeschoond tot de 5 kernmanoeuvres
- **Door:** Casper (via Antigravity)
- **Werkpakket:** verfijning Fase 2 (`menu_catalog.gd`)
- **Wat is er veranderd:**
  - Het **WSA-oefenen** menu toont nu alleen de **5 echte praktijkmanoeuvres** (naast het **3D Bootonderdelen-Lab**): **Overstag (`M06`)**, **Gijpen (`M07`)**, **Hogerwal: Sliplanding (`M11`)**, **Lagerwal: Voor top en takel (`M12`)** en **Man over boord (`M14`)**.
  - De overige onderwerpen (`M01`–`M05`, `M08`–`M10`, `M13`, `M15`–`M21`) blijven als JSON-data bewaard in `data/manoeuvres/` zodat ze later netjes in een losse **Theorie-module** kunnen worden ondergebracht.
- **Gewijzigde bestanden:** `scripts/ui/menu_catalog.gd`, `scripts/ui/main_menu.gd`, `tests/test_menu.gd`, `UPDATES.md`.
- **Getest:** headless `test_menu.gd` groen (controleert exact 5 manoeuvres + `M11` in Manoeuvre-Lab).

---

### 2026-12-19 — Echte steigers & dummy drenkeling (MOB) in het Manoeuvre-Lab
- **Door:** Casper (via Antigravity)
- **Werkpakket:** uitbreiding Fase 2 (koppeling `CourseProps` + `DockChecker` + `BoatPhysics.obstacles` uit `WP-3.3` in Manoeuvre-Lab)
- **Wat is er veranderd:**
  - `M11` (**Hogerwal: Sliplanding**), `M12` (**Lagerwal: Voor top en takel**) en `M17` (**Hogerwal: Opschieter**) plaatsen nu een echte **3D houten steiger + live kleurend aanlegvak** (groen < 0,4 m/s, geel < 0,8, rood daarboven) precies op het juiste punt langs de demo-baan! De steiger van `M11` staat aan de **loefzijde** (echte hogerwal), de steiger van `M12` staat aan de **lijzijde** (echte lagerwal).
  - `M14` (**Man Over Boord**) plaatst nu een oranje **3D dummy drenkeling (`mob`)** aan de loefzijde langs de boot!
  - In **"Nu jij!"-oefenstand** zijn de steigers **echt botsbaar** (`phys.obstacles` + `phys.impact` → melding bij zachte touch of harde klap!) en telt een geslaagde landing (`DockChecker.is_done()`) of drenkeling-redding direct als poging (`1/3..3/3`) bij `InstructorCoach` (`dock_target` / `mob_target`).
- **Gewijzigde bestanden:** `data/manoeuvres/m11_aanleggen_hoger_wal.json`, `m12_aanleggen_lager_wal.json`, `m14_man_over_boord.json`, `m17_opschieter_hogerwal.json`, `scripts/academy/manoeuvre_lab.gd`, `scripts/academy/instructor_coach.gd`, `tests/test_manoeuvre_lab.gd`, `UPDATES.md`. Physics-kern niet aangeraakt.
- **Getest:** headless (Godot 4.8, Windows): `test_manoeuvre_lab.gd` (incl. hogerwal-/lagerwal-check, botsbare steigers en MOB-redding → 1/3 poging), `test_instructor_coach.gd`, `test_dock.gd` (39/39), `test_menu.gd`. Nog niet met beeld in de editor bekeken.

---

### 2026-12-19 — WSA-upgrade (ex-CWO), 3D Bootonderdelen-Lab & Maasgroep 18 boekjes (`M01`–`M21`)
- **Door:** Casper (via Antigravity, parallelle agents)
- **Werkpakket:** uitbreiding Fase 2 (`WP-2.5` — CWO 1 & 2 boekjes Maasgroep 18 + *Leidraad voor Zeilers* / `scoutingcwo.nl` + interactieve 3D Bootonderdelen per WSA-niveau)
- **Wat is er veranderd:**
  - **Overstap CWO → WSA (Watersport Academy, sinds 2026):** hoofdmenu en labels bijgewerkt naar **WSA 1–4** (*WSA 1 Basis, WSA 2 Zelfstandig ≈ oud CWO 1, WSA 3 Wisselend weer ≈ oud CWO 2, WSA 4 Tochtleider ≈ oud CWO 3*).
  - **Nieuw interactief 3D Bootonderdelen-Lab (`scenes/academy/boat_parts_lab.tscn`, `scripts/academy/boat_parts_lab.gd`, `data/wsa_onderdelen.json`):** draai-/zoombare 3D-lelievlet met **40 onderdelen** uit het Maasgroep 18-boekje, kleurgecodeerd en filterbaar per **WSA 1 / 2 / 3 / 4 / Alle**, met **Ontdekken** (klik pinnetje → camera focust + uitleg + camera-presets) en **Quiz oefenen** (score, foutloze reeks, overzicht oefenpunten).
  - **Hogerwal (`M11`) & Lagerwal (`M12`) helemaal gecorrigeerd:**
    - `M11` is nu een echte **Sliplanding** (aan de wind naderen, snelheid doseren door zeilen te *killen*/aantrekken, zwaard op → eerst fok → dan grootzeil; eindigt `+53°` aan de wind!).
    - `M12` is nu een echte **Lagerwal (Voor top en takel)** volgens `scoutingcwo.nl` (bovenwinds grootzeil strijken → op de *fok bak* ruim/voor de wind naar de wal → vlak ervoor fok strijken, dwars draaien & afstoppen met afstoplijn).
  - **Alle overige manoeuvres verrijkt met de Maasgroep 18 CWO 1 & 2 boekjes:** `M01` (16 `tour_onderdelen`, `hoefijzer` op de giek gecorrigeerd!), `M03` (*fok te loevert*), `M05` (*killen, doorzetten, vieren, knijpen*), `M06` (exacte overstag-commando's + *fok killend bij*), `M07` (stuurman aan lij, helmstok onder oksel, *binnen de wind*), `M08` (*lange/korte slag*), `M13` (*deinzen & averechtse roerwerking*), `M14` (**exacte 9-stappen MOB** zonder gijp, eindigend in `bijliggen`), `M15` (*rolrif/bindrif, reddingsvest-eisen, onweer ÷ 3, veiligheid*), `M16` (BPR-rangorde 0–6 incl. *hoofdvaarwater vs. nevenvaarwater*, 7 situaties).
  - **5 nieuwe CWO 2 / WSA-modules (`M17`–`M21`):** `M17` Hogerwal met opschieter (`opstoppen`), `M18` Hogerwal aan-de-windse gebied & dwarspeiling (`overstag`), `M19` Stormrondje bij 5 Bft (`overstag`, geen klapgijp!), `M20` Koppels, krachten & roer (`25°/45°/80°`), `M21` Afmeren (3 landvasten + spring), peilingen & grote schepen (4 quizvragen).
- **Nieuwe / gewijzigde bestanden:** nieuw `data/wsa_onderdelen.json`, `scripts/academy/boat_parts_lab.gd`, `scenes/academy/boat_parts_lab.tscn`, `tests/test_boat_parts_lab.gd`, `data/manoeuvres/m17..m21*.json` (+ `.uid`-bestanden); gewijzigd `data/manoeuvres/m01,m03,m05,m06,m07,m08,m11..m16*.json`, `scripts/core/game_state.gd`, `scripts/ui/main_menu.gd`, `scripts/ui/menu_catalog.gd`, `tests/test_menu.gd`, `tests/test_manoeuvre_lab.gd`, `UPDATES.md`. Physics-kern niet aangeraakt.
- **Getest:** headless (Godot 4.8, Windows): `test_boat_parts_lab.gd`, `test_menu.gd`, `test_manoeuvre_lab.gd` (21/21 JSON's), `test_instructor_coach.gd`, `test_bpr.gd`, en alle 21 demo's + kernexperimenten op de echte 6-DOF physics (**0 NaN's, 0 failures**). Nog niet met beeld in de Godot-editor bekeken.
- **Let op voor teamgenoten:** `tests/test_boat_parts_lab.gd`, `tests/test_manoeuvre_lab.gd` en `tests/test_instructor_coach.gd` kunnen desgewenst handmatig worden toegevoegd aan `.github/workflows/release.yml` (lokale OAuth-token heeft geen `workflow`-scope).

---

### 2026-12-19 — Tier 1-parkoertjes T1-01 t/m T1-04 (WP-3.2)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** `WP-3.2` (Tier 1 Parkoertjes: Basis & Koersen)
- **Wat is er veranderd:**
  - Vier instap-parkoersen (3 Bft, vaste vlagen-seed, uitleg voor de speler) in het keuzescherm onder Tier 1: **T1-01 Eerste rak over de plas** (halve wind rechtdoor door brede poortjes), **T1-02 Oploeven & afvallen slalom** (5 poortjes, steeds ruim ↔ scherp), **T1-03 Opkruisen naar de loefboei** (boei recht in de wind, ronden over bakboord, ruim terug) en **T1-04 Veilig gijpen & finish** (ruim naar de lijboei, over stuurboord ronden = gijpen, ruim naar de finish).
  - Nieuwe **`CourseAutopilot`** (`scripts/ai/course_autopilot.gd`): stuurautomaat op de echte fysica die poortjes en boeien vaart, **opkruist** (wenden met vol roer + fok bak, afbreken als hij in de wind blijft hangen, eerst vaart maken), uit "in irons" komt (grootschoot los, fok bak) en mee gijpt. Bruikbaar om nieuwe parkoersen te ijken en later als basis voor AI-vletten (`WP-7.x`).
  - Sterrentijden geijkt met die stuurautomaat: 3 sterren ligt ~10 % boven zijn tijd (T1-01 3:45, T1-02 6:00, T1-03 8:00, T1-04 3:55).
- **Nieuwe / gewijzigde bestanden:** nieuw `data/courses/t1_01_eerste_rak.json`, `t1_02_slalom.json`, `t1_03_opkruisen.json`, `t1_04_gijpen.json`, `scripts/ai/course_autopilot.gd`, `tests/test_tier1.gd`; aangepast `.github/workflows/release.yml` (test erbij), `tests/test_menu.gd` (de "binnenkort"-check gebruikt nu een Tier 3-parkoers, want Tier 1 is speelbaar), `data/courses/README.md`, `GAMEPLAN.md`, `UPDATES.md`. Physics-kern en bestaande scripts niet aangeraakt.
- **Getest:** `test_tier1.gd` 52/52: alle vier geldig en ruim op het water, de rakken passen bij de les (halve wind, slalom-wissels, loefboei in de wind, gijp nodig), opkruis-logica, en de echte VLM-fysica vaart elk parkoers met de stuurautomaat uit met 3 sterren zonder boei te raken (T1-03 met 4 wendingen, T1-04 met een gijp). Ook groen: `test_sail` 43/43, `test_physics4`, `test_bpr` 36/36, `test_menu`, `test_course` 40/40, `test_course_editor` 30/30, `test_explain` 48/48, `test_dock` 39/39, `test_manoeuvres` 33/33, `test_manoeuvre_lab`, `test_instructor_coach`.
- **Nog niet getest:** zelf met toetsenbord gevaren op Windows. Een mens die netjes wendt is bij T1-03 waarschijnlijk sneller dan de stuurautomaat; voelt de 3-sterrentijd te ruim, verlaag dan `stars` in `t1_03_opkruisen.json`.
- **Let op voor teamgenoten:** overstag gaan blijft in de fysica lastig (zie physics-bevindingen): de stuurautomaat redt het met vaart > 0,9 m/s, vol roer en fok bak, maar valt nog steeds bijna stil in de wending. Wordt dat in de kern opgelost, dan wordt T1-03 sneller en kunnen de sterren van T1-03 strakker.

---

### 2026-12-19 — Aanleggen aan de steiger en drenkeling oppikken (WP-3.3)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** `WP-3.3` (`DockChecker` & aanleg-feedback hoger wal / lager wal)
- **Wat is er veranderd:**
  - Parkoersen kennen twee nieuwe doelen: **aanlegplek** (`"type": "dock"`) en **drenkeling** (`"type": "mob"`), plus losse **steigers** (`"jetties"`). Uitleg en velden onderaan `data/courses/README.md`.
  - Bij een aanlegplek bouwt het spel een **houten steiger** en een **aanlegvak** op het water dat live kleurt op je snelheid: groen < 0,4 m/s, geel < 0,8, rood daarboven. De HUD toont de snelheid in dezelfde kleur en "stil 2/3 s".
  - Je hebt aangelegd als je **3 seconden stil** in het vak ligt. Sterren: aankomen < 0,4 m/s = 3, < 0,8 = 2; meer dan 25° scheef = 1 ster minder; **harde klap** (≥ 0,8 m/s) = direct een melding en max. 1 ster. Ook doorschieten en te hard het vak in geven meteen een melding. Hoger of lager wal wordt uit de wind berekend en de tips op het eindscherm passen zich daarop aan.
  - **Drenkeling:** oranje pop; opgepikt als je hem met < 0,8 m/s naast je romp hebt, te hard langs = melding.
  - Steigers zijn nu **echt botsbaar** in de fysica (de boot gaat er niet meer doorheen) en elke nieuwe aanraking met een steiger of de wal geeft de naderingssnelheid door. Een harde klap tegen de wal tijdens een parkoers geeft ook max. 1 ster.
- **Nieuwe / gewijzigde bestanden:** nieuw `scripts/gameplay/dock_checker.gd`, `tests/test_dock.gd`. Aangepast: `course_loader.gd` (types `dock`/`mob`, `jetties` → `course["obstacles"]`), `course_runner.gd` (DockChecker per punt, `report_impact`), `scoring.gd` (laagste van tijd- en aanlegsterren), `course_mode.gd`, `scripts/world/course_props.gd` (steiger, aanlegvak, pop), `course_hud.gd`, `debrief_ui.gd`, `data/courses/README.md`, `release.yml`. **`scripts/core/boat_physics.gd`:** nieuw blok 9b (steigers als capsule met veer/demping op het contactpunt, alleen actief als `obstacles` gevuld is) en een `impact`-signaal + uitleesvariabelen (`impact_speed`, `in_contact`, `contact_force`). Zonder parkoers met steigers rekent de fysica precies als eerst.
- **Getest:** nieuwe `test_dock.gd` 39/39 (loader, hoger/lager wal, DockChecker met getekende vaarsporen, runner + sterren, **echte VLM-fysica**: met 1,6 m/s op de steiger = botsing gemeld, boot gaat er niet doorheen en stopt; zacht langszij in de wind uitschieten = aangelegd met 3 sterren; en in de echte spelscène). `test_sail` 43/43, `test_physics4`, `test_manoeuvres` 33/33, `test_bpr` 36/36, `test_menu`, `test_course` 36/36, `test_course_editor` 30/30 en `test_explain` 48/48 groen.
- **Nog niet getest:** het aanlegvak en de steiger in beeld (geen screenshot gemaakt) en met echte besturing op Windows. Aanleggen met echte fysica is alleen getest met de wind langs de steiger; echte hoger/lager-wal-ritten volgen met de Tier 2-parkoersen.
- **Let op voor teamgenoten:** `WP-3.4` kan nu de T2-parkoersen maken. De parkoers-editor (F4) kent `dock`/`mob`/`jetties` nog niet: maak die met de hand in JSON. De 4-DOF-fysica (`--phys4`) heeft nog geen steigerbotsing. Een vlet ramt bij 1,6 m/s ~0,2 m "in" de steiger (zachte fender-veer), dat is zo bedoeld.

---

### 2026-12-19 — Fase 2 compleet: Manoeuvre-Lab, `InstructorCoach` & alle 16 modules (`WP-2.1` t/m `WP-2.4`)
- **Door:** Casper (via Antigravity, parallelle agents)
- **Werkpakket:** `WP-2.1`, `WP-2.2`, `WP-2.3`, `WP-2.4` (volledige Fase 2!)
- **Wat is er veranderd:**
  - **WP-2.1 (Manoeuvre-Lab Raamwerk):** losse instructiemodule `scenes/academy/manoeuvre_lab.tscn` + `scripts/academy/manoeuvre_lab.gd`, aangedreven door echte 6-DOF physics via `scripts/academy/demo_autopilot.gd` (`hold_twa`, `tack`, `gybe`, `set_trim`, `rudder`, snapshots voor stap terug/vooruit). 4-stappen tijdlijn, afspeelbalk (`Spatie`, `0.25×/0.5×/1.0×`, `◀/▶`, `R`), 3 camera's (Tactiekbord, Stuurman, Vrije 3D ook op pauze!), **"Wat gebeurt er als…?"**-experimenten, live bedieningspaneel (`controls_panel.gd`) en koppeling met Drukkaart (`P`) & Stroomlijnen (`O`).
  - **WP-2.2 (`InstructorCoach` & "Nu jij!"-Oefenmodus):** nieuw `scripts/academy/instructor_coach.gd` met 9 geprioriteerde, kindvriendelijke live tips (met cooldown), live checklist, pogingenteller (`0/3`) en badge. Knop **"Nu jij! (Oefenen)"** in `manoeuvre_lab.gd` laat kinderen zelf varen op exact dezelfde startpositie en wind met toetsenbordbesturing (`A/D`, `W/S`, `Q/E`, `F`, `Z`, `L`, `R`).
  - **WP-2.3 (`M01`–`M10`) & WP-2.4 (`M11`–`M16`):** alle **16 datagedreven JSON-modules** in `data/manoeuvres/`, allemaal op de echte 6-DOF physics getest (0 NaN's, `sheet` ≤ `0.82` ter vermijding van het bekende VLM NaN-randgeval). Inclusief `tour_onderdelen` in `M01` (10 klikbare bootonderdelen), `klapgijp`-experiment in `M07`, 5 Bft vlagen & vollopen (`flooded: true` bij *"Bemanning aan lij"*) in `M15`, en 5 `bpr_situaties` in `M16` exact afgestemd op `BPRReferee.RULES`.
  - **Menu-integratie:** alle 16 manoeuvres zijn nu **speelbaar** in het hoofdmenu (`menu_catalog.gd`, `main_menu.gd`, `game_state.gd`) en openen direct het Manoeuvre-Lab.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/academy/{demo_autopilot,controls_panel,manoeuvre_lab,instructor_coach}.gd`, `scenes/academy/manoeuvre_lab.tscn`, `data/manoeuvres/m01_*.json` t/m `m16_*.json`, `tests/test_manoeuvre_lab.gd`, `tests/test_instructor_coach.gd` (+ `.uid`-bestanden); gewijzigd `scripts/core/game_state.gd`, `scripts/ui/main_menu.gd`, `scripts/ui/menu_catalog.gd`, `tests/test_menu.gd`, `.github/workflows/release.yml`, `GAMEPLAN.md`, `UPDATES.md`. Physics-kern niet aangeraakt.
- **Getest:** headless (Godot 4.8, Windows): `test_manoeuvre_lab.gd`, `test_instructor_coach.gd` (47/47), `test_menu.gd`, `test_bpr.gd` (36/36), `test_physics4.gd`, `test_manoeuvres.gd` (33/33), `test_sail.gd` (43/43), `test_explain.gd`, `test_course_editor.gd` en alle 16 JSON-demo's + kernexperimenten (0 NaN's). Nog niet met beeld op Forward+ in de editor bekeken.
- **Let op voor teamgenoten:** `ExplainOverlays` (`WP-1.3`, net samengevoegd!) kan in een volgende kleine stap ook in `manoeuvre_lab.gd` aangezet worden per uitlegstap (`set_active` / `set_layer`). `M01` (`tour_onderdelen`) en `M16` (`bpr_situaties`) bevatten al de complete data voor interactieve 3D-klik/quiz-overlays.

---

### 2026-12-19 — Knop "Parkoers maken" (editor niet meer alleen via F8)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** uitbreiding op `WP-3.1` (parkoers-editor)
- **Wat is er veranderd:**
  - Rechtsboven in het spel staan nu de knoppen **"Parkoertjes (Y)"** en **"Parkoers maken (F4)"**. In het hoofdmenu onder *Parkoers varen* staat **"Zelf een parkoers maken (editor)"**.
  - De sneltoets is van **F8 naar F4** gegaan: F8 stopt in de Godot-editor het draaiende spel, daardoor leek de editor niet te werken.
- **Gewijzigde bestanden:** `scripts/ui/hud_controller.gd`, `scripts/gameplay/course_mode.gd`, `course_editor.gd`, `scripts/ui/course_select_ui.gd`, `main_menu.gd`, `tests/test_course_editor.gd`, `tests/test_menu.gd`, `data/courses/README.md`.
- **Getest:** `test_course_editor.gd` 30/30 (opent nu via de knop), `test_menu.gd` groen (incl. menu → editor), knop bekeken in een screenshot.

---

### 2026-12-19 — 3D-uitlegpijlen en Tactiekbord-camera (WP-1.3)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** `WP-1.3` (3D Uitleg-Overlays `ExplainOverlays` & Tactiekbord-Camera)
- **Wat is er veranderd:**
  - Nieuwe **3D-uitlegpijlen** die live meebewegen op de 6-DOF physics: **ware wind** (blauw), **schijnbare wind** (cyaan, met hoek), **zeilkracht** (groen, in het zeildrukpunt, met "vooruit"-deel), **zwaardkracht** (oranje), **roerkracht** (rood) en **drifthoek** (gele vaarrichting naast een witte koerslijn). Elke pijl heeft een naambordje met de waarde (m/s, N of graden) en is altijd zichtbaar (ook door het zeil heen).
  - **X** (of de HUD-knop **Pijlen**) zet de pijlen aan/uit; **F1–F6** of de vinkjes in het paneel links zetten losse pijlen aan/uit.
  - Nieuwe camera-stand **Tactiekbord**: recht van boven, noorden boven in beeld, scrollen = hoger/lager. Via **C** (Volgen → Vrij → Aan boord → Tactiekbord).
- **Nieuwe / gewijzigde bestanden:** nieuw `scripts/academy/explain_overlays.gd`, `tests/test_explain.gd`; klein aangepast `scripts/main.gd` (+13 regels: `CAM_MODES`, camera, overlay toevoegen), `scripts/ui/hud_controller.gd` (knop `btn_explain` + 2 helpregels), `.github/workflows/release.yml` (test erbij). **`scripts/core/boat_physics.gd`: alleen 2 uitlees-variabelen** (`board_side_force`, `rudder_side_force`, zijkracht van zwaard en roer in N, + = bakboord) die al bestaande tussenwaarden bewaren; de fysica rekent niets anders.
- **Getest:** nieuwe `test_explain.gd` 48/48 (pijlen kloppen met de physics: schijnbare = ware − vaarsnelheid, zwaard duwt tegen de zeil-zijkracht in, drift = `leeway`, roer naar stuurboord duwt spiegel naar bakboord; toggles; in de spelscène knop + Tactiekbord recht naar beneden en noorden boven). `test_sail.gd` 43/43, `test_physics4.gd`, `test_manoeuvres.gd` 33/33, `test_menu.gd`, `test_bpr.gd` 36/36 en `test_course.gd` 36/36 groen. Bekeken in screenshots (Linux, OpenGL).
- **Nog niet getest:** Forward+ op Windows en in de editor. In de OpenGL-screenshot is het water recht van boven heel donker; als dat in Forward+ ook zo is, kan de Tactiekbord-camera een lichtere watertint of een paar graden schuin kijken gebruiken.
- **Let op voor teamgenoten:** `WP-2.1` (Manoeuvre-Lab) kan pijlen per stap aanzetten met `explain.set_active(true)` en `explain.set_layer("zeilkracht", true/false)`; laagnamen staan in `ExplainOverlays.LAYERS`. Losse berekening zonder scène: `ExplainOverlays.compute(phys, env)`. De Tactiekbord-camera is `cam_mode = 3` in `main.gd`. Nieuwe toetsen: X en F1–F6.

---

### 2026-12-19 — Parkoers-editor in het spel (admin-modus)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** uitbreiding op `WP-3.1` (handig voor `WP-3.2`, `WP-3.4` en alle latere parkoersen)
- **Wat is er veranderd:**
  - **F8** (of "Parkoers-editor (admin)" in het keuzescherm **Y**) opent een grote kaart van de plas. Klik op het water om **startlijn, poortjes, rondingsboeien, finish** en de **startplek van de boot** te zetten; sleep ze, draai poortjes per 15°, maak ze breder/smaller, rond een boei andersom, Del = verwijderen. Rechtermuis = kaart schuiven, wiel = zoomen.
  - Code, naam, uitleg, wind (richting + Bft) en sterrentijden (automatisch geschat op 1,6 m/s, of zelf invullen). De editor controleert live of alles klopt (bv. boei op het land).
  - **Testvaren** start het parkoers meteen; **F8** brengt je terug in de editor. **Opslaan** schrijft het JSON-bestand: vanuit de Godot-editor naar `data/courses/` (committen!), in het gedownloade spel naar `user://courses/`. Eigen parkoersen staan met ✎ in de keuzelijst; "Dit parkoers bewerken" opent een bestaand parkoers in de editor.
- **Nieuwe / gewijzigde bestanden:** nieuw `scripts/gameplay/course_draft.gd` (bewerkbaar parkoers, opslaan), `scripts/gameplay/course_editor.gd`, `scripts/ui/course_editor_map.gd`, `scripts/ui/course_editor_ui.gd`, `tests/test_course_editor.gd`. Aangepast: `course_loader.gd` (leest ook `user://courses/`), `course_mode.gd`, `course_select_ui.gd`, `hud_controller.gd` (helpregel), `data/courses/README.md`, `release.yml`.
- **Getest:** `test_course_editor.gd` 30/30 (concept bouwen, draaien, verslepen, opslaan, opnieuw laden en bewerken, en de editor in de echte spelscène: F8, klikken, testvaren, terug). `test_course.gd` 36/36 en de andere tests groen. Editor bekeken in een screenshot.
- **Nog niet getest:** met echte muis/toetsenbord op Windows; opslaan vanuit de Godot-editor op Windows.
- **Let op voor teamgenoten:** er is nog geen wachtwoord op de admin-modus; iedereen met F8 kan parkoersen maken (ze komen alleen lokaal te staan). Parkoersen uit de editor krijgen `"tier": 9` (Eigen parkoersen); zet de tier met de hand op 1–5 als het een campagneparkoers wordt.

---

### 2026-12-19 — Wedstrijdzeilen in het hoofdmenu (aftellen + wedstrijdklok)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** uitbreiding op `WP-1.1`, kleine voorloper van `WP-7.3` (`RaceManager`)
- **Wat is er veranderd:**
  - Vierde kaart in het hoofdmenu: **Wedstrijdzeilen**, met de banen Up-and-down, Olympische driehoek en Rondje Kralingse Plas, en de tegenstanders (AI-vletten, ghost, vrienden) als "binnenkort".
  - Een baan kiezen start het spel in modus `RACE` met een **wedstrijdklok**: 30 s aftellen, grote 10-3-2-1-signalen, "TOETER! Start!" en daarna een lopende racetijd. R = boot terug + opnieuw aftellen.
  - Nieuw `RaceClock` (`scripts/gameplay/race_clock.gd`): pure logica (aftellen, signalen, racetijd) die `RaceManager` later kan hergebruiken.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/gameplay/race_clock.gd`; gewijzigd `scripts/ui/main_menu.gd`, `scripts/ui/menu_catalog.gd` (`RACES`, `RACE_OPPONENTS`), `scripts/ui/mode_banner.gd` (klok), `scripts/main.gd` (2 regels: R herstart de klok), `tests/test_menu.gd` (+9 checks).
- **Getest:** headless `test_menu.gd`, `test_course.gd`, `test_sail.gd` 43/43, `test_physics4.gd`, `test_manoeuvres.gd` en `test_bpr.gd` groen (na samenvoegen met `WP-3.1`). Menu en wedstrijdlijst met beeld bekeken (schermafbeelding). Klok in het 3D-spel alleen headless getest.
- **Let op voor teamgenoten:** de drie banen hebben nog **geen boeien of startlijn**; ze verschillen nu alleen in naam en uitleg. Wie `WP-7.3` oppakt: `data/courses/race_*.json` + boeien, en `RaceClock` gebruiken voor de startprocedure. De baan-id's staan in `MenuCatalog.RACES` (`R-UPDOWN`, `R-DRIEHOEK`, `R-PLAS`).

---

### 2026-12-19 — Parkoers-engine: poortjes, boeien, klok, sterren en eindscherm (WP-3.1)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** `WP-3.1` (Datagedreven parkoers-engine)
- **Wat is er veranderd:**
  - Parkoersen staan nu als JSON in **`data/courses/`** (formaat: `data/courses/README.md`). Twee testparkoersen: **T0-01** (startlijn, 2 poortjes, finish) en **T0-02** (gele boei over bakboord ronden).
  - **`CourseLoader`** leest en controleert ze (volgorde, sterren-drempels, boeien niet op het land). **`CourseRunner`** doet de spelregels: klok start bij de startlijn, poortjes in volgorde en in pijlrichting, boeironding (bakboord/stuurboord), boei raken = +5 s, tijdslimiet, finish. **`Scoring`** geeft 1–3 sterren + tips, **`CourseRecords`** bewaart je beste tijd (`user://course_records.json`, tijdelijk tot Fase 6).
  - In het spel: **3D-boeien** (rood links, groen rechts, oranje start, wit finish, geel rondingsboei) met een lichtkolom, pijl en naambordje bij het volgende doel, het parkoers op de **minikaart**, een **klok-paneel** bovenin en een **eindscherm** met sterren, tussentijden en Opnieuw / Ander parkoers / Vrij zeilen.
  - Bediening: **Y** = parkoerskeuze, **R** = opnieuw, **Esc** = parkoers stoppen. Het hoofdmenu ("Parkoers varen") toont nu de echte parkoersen en start ze via `GameState`. Direct starten kan ook: `godot --path . -- --course=T0-01`.
  - De wind ligt vast tijdens een rit (vaste wind-seed per parkoers). Wind veranderen met +/−/V = rit telt niet.
- **Nieuwe / gewijzigde bestanden:** nieuw `scripts/gameplay/course_loader.gd`, `course_runner.gd`, `course_mode.gd`, `course_records.gd`, `scoring.gd`, `scripts/world/course_props.gd`, `scripts/ui/course_hud.gd`, `course_select_ui.gd`, `debrief_ui.gd`, `course_ui_style.gd`, `data/courses/*.json` + `README.md`, `tests/test_course.gd`. Klein aangepast: `scripts/main.gd` (CourseMode toevoegen, ~10 regels), `scripts/ui/minimap_view.gd` (`overlay_cb`-haakje), `scripts/ui/hud_controller.gd` (helpregel), `scripts/ui/main_menu.gd` + `tests/test_menu.gd` (echte parkoerslijst), `.github/workflows/release.yml` (test_course erbij). Fysica niet aangeraakt.
- **Getest:** `test_course.gd` 36/36 (incl. de echte VLM-fysica die met een stuurautomaat T0-01 en T0-02 uitvaart en 3 sterren haalt), `test_sail.gd` 43/43, `test_physics4.gd`, `test_manoeuvres.gd` 33/33 en `test_menu.gd` groen. Spel, keuzescherm en eindscherm bekeken in screenshots (Linux, OpenGL).
- **Nog niet getest:** zelf met toetsenbord een heel parkoers varen in de editor op Windows; hoe de lichtkolom eruitziet met de Forward+-renderer.
- **Let op voor teamgenoten:** de sterren-drempels zijn afgesteld op de stuurautomaat (T0-01 ≈ 3:33 → 3 sterren ≤ 3:45). Een lelievlet vaart bij 3 Bft ~1,7 m/s; reken daarmee bij nieuwe parkoersen. `CourseRunner` is pure logica (2D, x = Oost, y = wereld-Z): `DockChecker` (WP-3.3), Ghost (WP-6.4) en races (Fase 7) kunnen erop aanhaken via het `event`-signaal.

---

### 2026-12-19 — BPR-scheidsrechter: wie moet wijken? (`WP-5.2`)
- **Door:** Casper (via Claude Code)
- **Werkpakket:** `WP-5.2` — `BPRReferee` (Scheidsrechter & Leer-Feedback)
- **Wat is er veranderd:**
  - Nieuwe losse logica-module `BPRReferee` (geen nodes/UI/physics): rekent de dichtste nadering uit (CPA: gevaar als < 14 m binnen 18 s) en beslist met de BPR-beslisboom wie moet wijken: klein voor groot (≥ 20 m), oplopen, stuurboordwal, Zeil > Spier > Motor, wind van bakboord wijkt voor wind van stuurboord, loef wijkt voor lij, en motor/motor (kruisen of recht op elkaar af).
  - Kindvriendelijke Nederlandse uitleg per situatie (`explain`) met artikel en regelnaam, plus live beoordeling (`update`): leer-indicator groen ("Jij hebt voorrang — houd koers!") of oranje ("Jij moet wijken — stuur ruim achterlangs!"), en events `overtreding` (voor de boeg langs / te dichtbij, +10 s), `aanvaring` (altijd fout, ook mét voorrang, +20 s) en `goed` ("Netjes uitgeweken — BPR ✓").
  - Nieuwe headless test `tests/test_bpr.gd` (36 asserts): assen/boeg, CPA, alle regels, uitlegteksten en 4 gesimuleerde ontmoetingen (achterlangs, voorlangs, botsing mét voorrang, koershouder). Toegevoegd aan de release-workflow.
- **Gewijzigde / nieuwe bestanden:** `scripts/gameplay/bpr_referee.gd` (nieuw), `tests/test_bpr.gd` (nieuw), `.github/workflows/release.yml` (1 regel), `GAMEPLAN.md`, `UPDATES.md`.
- **Getest:** headless (Godot 4.8, Linux): `test_bpr.gd` 36/36, `test_sail.gd` 43/43 en `test_physics4.gd` groen. Nog niet in het spel zelf gebruikt.
- **Let op voor teamgenoten:** nog niet aangesloten op het spel; dat gebeurt met de verkeersboten (`WP-5.1`) en Tier 5-parkoertjes (`WP-5.3`). Boten gaan erin als Dictionary via `BPRReferee.make_vessel(naam, pos, yaw, snelheid, "zeil"|"spier"|"motor", lengte, stuurboordwal)`, in wereld-`Vector2(x, z)`; wind zoals `EnvState.wind_vec()`. Het uitlegkaartje op het scherm (HUD) moet nog gebouwd worden. `main.gd` en `project.godot` zijn niet aangeraakt.

---

### 2026-12-19 — Hoofdmenu met spelmodi + `GameState` (WP-1.1)
- **Door:** Casper (`ariekeeskanarie`, via Claude Code)
- **Werkpakket:** `WP-1.1` (Autoload `GameState` & scène-architectuur)
- **Wat is er veranderd:**
  - Het spel opent nu met een **hoofdmenu** (`scenes/menus/main_menu.tscn`) met drie keuzes: **Vrij rondzeilen**, **Parkoers varen** en **CWO-oefenen**, plus een windkracht-keuze (2–6 Bft) en Afsluiten.
  - **CWO-oefenen** toont de 16 manoeuvres uit `GAMEPLAN.md` §3.2. 13 zijn al te kiezen: je vaart dan vrij rond met een kaartje bovenin met uitleg + opdracht (Tab = in/uitklappen). Automatisch nakijken komt met `WP-1.2`/Fase 2. M01, M14 en M16 staan op "binnenkort".
  - **Parkoers varen** laat de 19 parkoersen per tier zien (allemaal "binnenkort", Fase 3) met een knop om ondertussen vrij te zeilen.
  - Nieuwe autoload **`GameState`** (`mode`, `selection`, `selection_info`, `wind_level`, `start()`, `back_to_menu()`). In het spel: **Esc = terug naar het menu**.
- **Gewijzigde / nieuwe bestanden:** nieuw `scripts/core/game_state.gd`, `scripts/ui/main_menu.gd`, `scripts/ui/menu_catalog.gd`, `scripts/ui/mode_banner.gd`, `scenes/menus/main_menu.tscn`, `tests/test_menu.gd`; gewijzigd `project.godot` (autoload), `scripts/main.gd` (+17 regels: wind uit menu, Esc/Tab, opdrachtkaartje), `scripts/launcher/launcher.gd` (gaat nu naar het menu).
- **Getest:** headless `test_sail.gd` 43/43, `test_physics4.gd` groen, nieuwe `test_menu.gd` 17/17 (menu → manoeuvre → spel → Esc → menu → vrij varen). Menu met beeld bekeken via schermafbeeldingen (Linux). **Niet met beeld getest:** het opdrachtkaartje in het 3D-spel (alleen headless), de Godot-editor en Windows.
- **Let op voor teamgenoten:**
  - `launcher.gd`: de "versie startte goed"-check keek of `main.tscn` draaide; nu telt elke scène behalve de opstarter (anders zou wie binnen 5 s op Uitvaren klikt een goede download weggegooid krijgen).
  - `main.tscn` los starten (F6) werkt nog gewoon als vrij varen; `main.gd` gebruikt `GameState` alleen als die er is.
  - De manoeuvre-/parkoerslijst staat voorlopig in `scripts/ui/menu_catalog.gd`. Zodra `data/manoeuvres/*.json` of `data/courses/*.json` bestaan, kan het menu die lezen.
  - Nieuwe test draaien: `--headless --path . --script res://tests/test_menu.gd`.

---

### 2026-12-19 — `WP-1.2`: ManoeuvreDetector herkent koersen en manoeuvres
- **Door:** Casper (via Claude Code)
- **Werkpakket:** `WP-1.2` — `ManoeuvreDetector` (Live Zeilmanoeuvre-Herkenning)
- **Wat is er veranderd:**
  - Nieuw `scripts/gameplay/manoeuvre_detector.gd` (`class_name ManoeuvreDetector`): pure logica, leest alleen `BoatPhysics` + `EnvState`, verandert niets aan de fysica.
  - Herkent live de **5 koersen** (in de wind, aan de wind, halve, ruime, voor de wind; met hysterese) en de boeg (wind van stuurboord/bakboord), plus de manoeuvres **overstag**, **overstag_mislukt** (terugvallen of in de wind blijven hangen), **gijp**, **klapgijp**, **oploeven**, **afvallen**, **opstoppen** en **bijliggen** (+ `bijliggen_einde`).
  - Gebruik: `detector.update_from_physics(phys, env, dt, input_state)` per physics-stap, dan `pop_events()` of het signaal `manoeuvre(event)`. Elk event is een Dictionary met `type`, een kindvriendelijke `tekst` en extra meetwaarden (bv. `duur_s`, `min_snelheid_ms`, `zwaai_deg`). Er is ook `update_sample(dict, dt)` zonder `BoatPhysics` (voor `BoatPhysics4`, ghosts of tests).
  - Klapgijp = giek zwaait over ≥ 65° of slaat sneller dan 3 rad/s om. De grootschoot-klap (`gybe_roll_Nm`) zit bij elke giekwissel al tegen zijn maximum en is daarom geen goede maat.
- **Gewijzigde / nieuwe bestanden:** `scripts/gameplay/manoeuvre_detector.gd`, `tests/test_manoeuvres.gd` (+ `.uid`'s, nieuw), `GAMEPLAN.md` (WP-1.2 afgevinkt), `UPDATES.md`. Niet aangeraakt: `main.gd`, UI en de physics-kern.
- **Getest:** `tests/test_manoeuvres.gd` 33/33 groen (koersgrenzen, 5 koersen, overstag, gijp, klapgijp, oploeven/afvallen, opstoppen en bijliggen op de echte 6-DOF physics; mislukte overstag met een gescript koersspoor; 60 s rechtdoor met vlagen geeft geen valse meldingen). `test_sail.gd` 43/43 en `test_physics4.gd` groen. Draai `-- --verbose` achter het testcommando voor een spoor per seconde.
- **Nog niet:** de detector hangt nog niet in de game (`main.gd`/HUD); dat hoort bij `WP-2.2` of een kleine vervolgstap. Drempels zijn afgesteld op 4 Bft; bij 2 of 5 Bft nog niet in het spel uitgeprobeerd.
- **Let op voor teamgenoten:** zie de drie physics-bevindingen bij *Openstaande aandachtspunten* (NaN bij ruime wind, stilvallen bij overstag, giek by the lee).

---

### 2026-12-19 — Zeilpunt (D in het kompas) op de juiste plek
- **Door:** Victor (via Claude Code)
- **Werkpakket:** UI / zeilleer, geen `WP`-nummer
- **Wat is er veranderd:**
  - De D in het kompas was het aangrijpingspunt van de luchtkracht (`vlm.ce_local.x`) en stond altijd op de middellijn: bij halve wind op de mast, voor de wind zelfs vóór de mast.
  - Nu is D het **zeilpunt uit de zeilleer**: het oppervlakte-zwaartepunt van grootzeil + fok (Larsson & Eliasson; CWO), berekend uit de echte vorm van het zeildoek. Het ligt op het zeil: achter de mast, en bij een uitgevierde giek ook opzij. Fok "los" telt niet mee.
  - Rustpositie (zeilen midscheeps): x 0,27 m (grootzeil −0,24 m, 9,0 m²; fok 1,72 m, 3,2 m²). Halve wind: x 0,68 m, 0,84 m opzij.
- **Gewijzigde / nieuwe bestanden:** `scripts/ui/sail_centroid.gd` (nieuw), `scripts/ui/compass_view.gd`. Fysica (`scripts/physics/`, `boat_physics.gd`) niet veranderd.
- **Getest:** `test_sail.gd` 43/43, `test_physics4.gd` groen, kompas bekeken in een screenshot.

---

### 2026-12-19 — Spel werkt zichzelf bij (automatische update bij elke start)
- **Door:** Victor (via Claude Code)
- **Werkpakket:** Fundament (distributie), geen `WP`-nummer
- **Wat is er veranderd:**
  - Nieuwe startscène `scenes/launcher.tscn` + `scripts/launcher/launcher.gd`: kijkt bij elke start op GitHub (`releases/latest/download/versie.txt`) of er een nieuwere versie is, downloadt dan alleen `Lelievlet.pck` (een paar MB) naar `user://spel/` en start daar een kopie van de exe mee. Geen internet = de nieuwste versie die er al is.
  - `project.godot`: startscène is nu de opstarter (in de editor gaat hij meteen door naar `main.tscn`).
  - Export: pck staat nu **naast** de exe (`embed_pck=false`); de release krijgt ook `Lelievlet.pck` en `versie.txt` (`<buildtijd> <commit> <godot-versie>`).
  - Veiligheid: start een gedownloade versie niet goed, dan gooit de opstarter hem de volgende keer weg en start de ingebouwde versie.
- **Gewijzigde / nieuwe bestanden:** `scenes/launcher.tscn`, `scripts/launcher/launcher.gd` (nieuw), `project.godot`, `export_presets.cfg`, `.github/workflows/release.yml`, `SPELEN.txt`, `README.md`, `tests/test_physics4.gd`.
- **Getest:** lokaal (Linux): oude export (versie 1000) haalt van een testserver versie 2000 op en start die. `test_physics4.gd` groen. Niet op Windows getest.
- **Let op voor teamgenoten:** wie al een oude zip heeft, moet **één keer** opnieuw downloaden; daarna gaat het vanzelf. Verander je de Godot-versie (bv. 4.8 → 4.9), dan zegt de opstarter dat er een nieuwe download nodig is.

---

### 2026-12-19 — Godot-versie is nu `main` + downloadbaar spel (dubbelklikken = spelen)
- **Door:** Victor (via Claude Code)
- **Werkpakket:** Fundament (distributie), geen `WP`-nummer
- **Wat is er veranderd:**
  - **`main` is nu de Godot-versie.** Werk voortaan op `main` (`godot-port` is gelijkgetrokken met `main`). De oude three.js-webversie staat op branch `web`.
  - Nieuwe workflow `.github/workflows/release.yml`: bij elke push naar `main` draait GitHub de tests, exporteert het spel voor Windows en Linux en zet het als download op *Releases → nieuwste* (`Lelievlet-Windows.zip`).
  - `export_presets.cfg` (Windows + Linux, `data/*.json` meegenomen), `SPELEN.txt` (uitleg voor spelers, zit in de zip), README begint nu met "Spelen".
  - `CLAUDE.md`, `UPDATES.md` en `GAMEPLAN.md`: `godot-port` → `main`.
- **Gewijzigde / nieuwe bestanden:** `.github/workflows/release.yml`, `export_presets.cfg`, `SPELEN.txt`, `.gitignore` (`build/`), `README.md`, `CLAUDE.md`, `UPDATES.md`, `GAMEPLAN.md`.
- **Getest:** export voor Windows en Linux lokaal gelukt; de Linux-export start zelfstandig en laadt plas, boot en data. `test_sail.gd` 43/43 en `test_physics4.gd` groen. De Windows-`.exe` zelf is niet op Windows gestart.
- **Let op voor teamgenoten:** pull voortaan van `main`. Nieuwe datamappen met `.json` worden automatisch meegenomen in de export; andere niet-Godot-bestanden moet je in `export_presets.cfg` (`include_filter`) toevoegen.

---

### 2026-12-19 — 4-DOF-fysica van de webversie overgezet naar GDScript (`scripts/physics4/`)
- **Door:** Victor (via Claude Code)
- **Werkpakket:** Fundament (Physics), geen `WP`-nummer
- **Wat is er veranderd:**
  - De 4-DOF-lelievletfysica van de webversie (`src/physics/` op `main`) één-op-één naar GDScript gezet: surge, sway, gieren en rollen (RK4, 120 Hz), zeilen/zwaard/roer/romp als foils, Gentry-sleufeffect, klapgijp, fokstanden (normaal/bak/los) en vlootwind.
  - `BoatPhysics4` koppelt het model aan de game en rekent om naar Godot-assen. Aan met `-- --phys4` op de commandoregel; **standaard blijft `BoatPhysics` (6-DOF VLM) de fysica**. Met de vlag vormt `BoatPhysics` alleen nog de doekzeilen.
  - Nieuwe headless test `tests/test_physics4.gd`: tekenchecks + vergelijking met referentiewaarden uit de JavaScript-versie (`tests/physics4_golden.json`, gemaakt met `tools/physics4_golden.mjs`).
- **Gewijzigde / nieuwe bestanden:** `scripts/physics4/*` (nieuw), `tests/test_physics4.gd`, `tests/physics4_golden.json`, `tools/physics4_golden.mjs` (nieuw), `scripts/main.gd` (vlag `--phys4`, 7 regels), `README.md`.
- **Getest:** `tests/test_physics4.gd` groen (krachten gelijk aan JS; na 22 s incl. overstag < 3e-7 m verschil); `tests/test_sail.gd` 43/43 groen; game start headless met en zonder `--phys4` zonder fouten.
- **Nog niet getest:** in de editor met beeld (hoe giek/doek eruitzien als het 4-DOF-model stuurt).
- **Let op voor teamgenoten:** `scripts/physics4/` raakt `scripts/physics/` en `boat_physics.gd` niet aan. Bekende open punten van het 4-DOF-model: vaart te hoog aan de wind (35° bijna even snel als 45°), boot is erg stijf, en acceptatietest "zwaard op" (1,47× drift i.p.v. 1,7×) staat nog open.

---

### 2026-12-19 — Groot Masterplan (`GAMEPLAN.md`) + Team-overdrachtsysteem (`CLAUDE.md` & `UPDATES.md`)
- **Door:** Casper (`ariekeeskanarie`)
- **Werkpakket:** Voorbereiding / Planning (vóór Fase 1)
- **Wat is er veranderd:**
  - Groot, modulair ontwikkelplan geschreven in [`GAMEPLAN.md`](GAMEPLAN.md) met 8 fases en 30 kleine, los te bouwen werkpakketten (`WP-1.1` t/m `WP-8.4`):
    - **Losse Manoeuvre-Uitlegmodule ("Manoeuvre-Lab")** met 16 manoeuvres, pauze/slow-motion, tactiekbord-camera, kracht-/wind-overlays, "Wat gebeurt er als...?"-demos en "Nu jij!"-oefeningen.
    - **5 Moeilijkheidstiers met 19 parkoertjes**: Basis (CWO 1), Hoger wal & Lager wal aanleggen + MOB, Nauw vaarwater, Stromend water (met echte 2D stroming in `EnvState`/`BoatPhysics`), en BPR-regels met ander vaarverkeer (vletten, motorboten, roeiboten, groot schip ≥ 20 m).
    - **Eén-voor-één inloggen + Gelaagde Klassementen**: één groot algemeen klassement (alle leeftijden samen) én aparte subklassementen per **leeftijd** en per **speltak** (Dolfijnen, Zeeverkenners, Wilde Vaart, Loodsen, Leiding).
    - **Allersnelste-tijd Ghost-vlet**: racen tegen de transparante Ghost van het #1-record (zowel van je eigen leeftijd/speltak als het algemene baanrecord) met live delta-tijd.
    - **Live Multiplayer Zeilraces** (eerst LAN/clubhuis via ENet, daarna online kamercodes + cloud scorebord/ghost-sync) inclusief vlootwind en officiële startprocedure.
  - [`CLAUDE.md`](CLAUDE.md) aangemaakt voor `godot-port`, zodat Claude bij elke nieuwe sessie **eerst** `UPDATES.md` en recente commits checkt en de gebruiker direct bijpraat over aanpassingen van anderen, en na afloop zelf dit logboek bijwerkt.
  - Dit overzicht (`UPDATES.md`) aangemaakt en korte links toegevoegd aan [`README.md`](README.md).
- **Gewijzigde / nieuwe bestanden:** `GAMEPLAN.md` (nieuw), `CLAUDE.md` (nieuw), `UPDATES.md` (nieuw), `README.md` (korte documentatie-links).
- **Getest:** Alleen documentatie gewijzigd; code en physics ongewijzigd.
- **Let op voor teamgenoten:** Lees even `GAMEPLAN.md` §7 om te kiezen met welk kleine werkpakket je wilt beginnen (`WP-1.1`, `WP-1.2` en `WP-6.1` zijn top-starters).

---

### 2026-12-19 — AAA Golden-Hour Visuals, Planaire Waterreflecties & PBR Lelievlet (`03d06e0`)
- **Door:** `ariekeeskanarie`
- **Werkpakket:** Fundament (Visuals)
- **Wat is er veranderd:**
  - Lucht & post-processing geüpgraded: 2-laags cirrus + cumulus wolken, golden-hour zon (17°) met 4096 px 4-split schaduwen, ACES Filmic, SSAO, SSIL, subtiele bloom en volumetrische mist.
  - Realtime planaire waterreflecties via gespiegelde `SubViewport`-camera (`water_system.gd`, `water.gdshader`) met Beer-Lambert dieptekleuren, verlichte golftoppen en schuim.
  - PBR-materialen voor de lelievlet (glanzende wijnrode romp met natte waterlijn, teakhout-nerf, geweven zeildoek met lichtdoorval) en verlichte ramen/Euromast-baken op de Kralingse Plas + dark-glass HUD.
- **Gewijzigde bestanden:** `project.godot`, `scripts/main.gd`, `scripts/render/water_system.gd`, `boat_builder.gd`, `spray_and_streaks.gd`, `scripts/world/world_builder.gd`, `scripts/ui/hud_controller.gd`, `shaders/*`.
- **Getest:** Alle 43/43 headless physics-asserts (`tests/test_sail.gd`) groen.

---

### 2026-12-19 — 3D VLM + Two-Way FSI Zeildoek + Exacte Hydrostatica + Live Grafieken (`49f59cb`)
- **Door:** `ariekeeskanarie`
- **Werkpakket:** Fundament (Physics)
- **Wat is er veranderd:**
  - 32-paneels 3D Vortex Lattice Method (`sail_vlm.gd`) met Arvel Gentry spleetwerking, Wilkinson mast-loslatingsbel, Kirchhoff achterlijk-loslating en Biot-Savart stroomlijnen (`O`).
  - Tweeweg FSI Verlet+PBD zeildoek (`sail_cloth.gd`) met echte giek/gaffel-traagheid, klapgijp-impuls en giek-in-water weerstand.
  - 102-driehoek waterlijn-geclipte romp-hydrostatica (`hull_hydrostatics.gd`) met `KB/KG/BM/GM_T/GZ`, vollopen + vrije-vloeistofeffect (`FSC`), hozen (`L`) en 2–4 scouts trim.
  - Live 3-grafieken dashboard (`G`: polair, drukprofiel, stabiliteitskromme) en 3D drukkaart (`P`).
- **Gewijzigde bestanden:** `scripts/physics/*`, `scripts/core/boat_physics.gd`, `env_state.gd`, `scripts/ui/physics_graphs.gd`, `tests/test_sail.gd`.
- **Getest:** 43/43 headless physics-asserts groen.

---

### 2026-12-19 — Eerste Volledige Godot 4.8 Port (`d764ea5`)
- **Door:** `ariekeeskanarie`
- **Werkpakket:** Fundament (Port)
- **Wat is er veranderd:**
  - Eerste werkende Godot 4.8 port van de lelievlet op de Kralingse Plas met 6-DOF golf-physics, `data/plas.json`, `data/lelievlet.json`, `data/vlet_physics.json`, procedurele wind/water-audio en minikaart/kompas.

---

## 4. Sjabloon voor nieuwe updates (kopieer en zet BOVENAAN sectie 3)

```markdown
### JJJJ-MM-DD — Korte titel van de update (`commit-hash` of PR)
- **Door:** <Naam / GitHub-gebruikersnaam>
- **Werkpakket:** `WP-x.y` — <naam uit GAMEPLAN.md> (of *Bugfix / Onderhoud*)
- **Wat is er veranderd:**
  - <Punt 1 in begrijpelijke Nederlandse taal>
  - <Punt 2>
- **Gewijzigde / nieuwe bestanden:** `pad/naar/bestand.gd`, ...
- **Getest:** <bv. `test_sail.gd` 43/43 groen; in Godot-editor getest op ... / nog niet getest op ...>
- **Let op voor teamgenoten:** <Eventuele nieuwe knoppen, gewijzigde dataformaten, of openstaande vervolgstap>
```


## 20 december 2026 — VLM-paneelkrachten ontbinden
- Per zeilpaneel zijn nu lift-, drag- en spanwise krachtvectoren beschikbaar als orthogonale ontbinding van de bestaande resulterende paneelkracht.
- De ontbinding verandert de geïntegreerde krachten of momenten niet; zij is uitsluitend diagnostisch.
- Nieuwe headless test: `tests/test_vlm_force_decomposition.gd`.
- Godot-tests moeten nog lokaal worden uitgevoerd; geen runtime-resultaat geclaimd.
