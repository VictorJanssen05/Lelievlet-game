# Wijzigingen

Wat er veranderd is, waarom, en waar het in de code zit. Nieuwste bovenaan. Beslissingen die iedereen raken staan ook kort in `DECISIONS.md`.

## 2026-12-19 (avond) – Opruimen

- De oude poppetjes (`person()` in `boat.js`, optie `crew` van `buildLelievlet`) zijn weg; alle bemanning komt uit `character.js`.
- README: duidelijk dat dit de webtak is, met een verwijzing naar de Godot-versie op `main` en naar `OVERDRACHT-NAAR-GODOT.md`.

## 2026-12-19 (avond) – `main` is nu de Godot-versie; deze webversie staat op tak `web`

- Om ~20:18 heeft het team de Godot-versie tot `main` gemaakt. Al het webwerk van vanavond staat op `web` (pushes na 20:18 gaan daarheen).
- **Let op:** GitHub Pages en CI draaien alleen bij pushes naar `main`, dus deze tak wordt niet meer vanzelf online gezet of getest in CI. Lokaal: `npm run check` (en de browsertest).
- **`OVERDRACHT-NAAR-GODOT.md`**: overzicht van alle onderdelen van de webversie (zeilers, lopen, wereld, lessen, insignes, polar, samen spelen) met de bestanden, zodat het Godot-team ze kan overnemen.

## 2026-12-19 (avond) – Clubhuis 's avonds verlicht, schermindeling nagelopen

- 's Avonds hebben ook het **clubhuis en het pannenkoekenhuis verlichte ramen**, en het bord MAASGROEP 18 gloeit zacht.
- **Controleronde** met schermafbeeldingen op laptop (820×520) en telefoon (390×844): beginscherm, hulp (scrollt), lessenmenu (scrollt), varen met les en polardiagram.
  - Gevonden en opgelost: op de laptop lagen de lessenkaart en het polardiagram over elkaar (beide links). De lessenkaart staat op schermen breder dan 600 px nu **bovenin het midden**; op lage schermen (< 720 px hoog) is het polardiagram kleiner (200 px) zodat het het roer niet raakt.

## 2026-12-19 (avond) – Plons, vissende scout, vogelgeluiden

- **Plons met spatwater** als je in het water springt of valt (`emitSpray` rondom je zeiler).
- **Vissende scout** aan de kop van de laatste steiger: zit op de rand met de hengel in beide handen (`reach`), de lijn hangt in het water en af en toe "bijt er een" (de top buigt).
- **Vogelgeluiden** (gesynthetiseerd, `birdCall` in `audio.js`): af en toe een meeuw (alleen als er een in de buurt vliegt, niet bij regen) en eendengekwaak als je bij een eendenfamilie bent. Zacht en zelden.

## 2026-12-19 (avond) – Waterlelies, landen na een sprong, gewicht verplaatsen

- **Waterlelies** (`vegetation.js`): plukjes van 10–30 bladeren (met inkeping) in ondiep, rustig water langs de kant, ~14% met een witte bloem. Niet bij de haven. Telefoon 500, laptop 1300 bladeren (één InstancedMesh).
- **Landen:** na een sprong zakt je zeiler even door de knieën (houding `land`).
- **Stilstaan:** je zeiler verplaatst zijn gewicht langzaam van het ene been naar het andere.

## 2026-12-19 (avond) – Wimpels en scouts in de boten

- **Wimpels** (blauw/geel, taps) op een paaltje aan de kop van elke steiger; ze wapperen en draaien met de wind (`PENNANTS`).
- **Twee scouts zitten in aangemeerde boten** en zijn daar bezig (schuiven wat heen en weer, steken af en toe een hand op).

## 2026-12-19 (avond) – Korte broek, zwaaiende paardenstaart

- **Jouw zeiler, tabblad Kleding:** broek **lang of kort** (kort = blote onderbenen in je huidskleur). Nieuw veld `shorts` in het uiterlijk (ook bij samen varen, `lk[10]`; oude bewaarde zeilers krijgen een lange broek).
- De **paardenstaart** zwaait mee bij lopen en rennen.

## 2026-12-19 (avond) – Verklikkers volgen de 4-DOF-fysica

- De 4-DOF-fysica (`src/physics/`, standaard aan) rekent zelf uit hoe de verklikkers staan (`telltales`: killen < 6°, goed 6–19°, overtrokken > 19°). De verklikkers op de zeilen (`updateTelltales`) volgen die standen nu; met `?phys=old` zoals eerst (uit de invalshoek).
- Het polardiagram uit de 4-DOF-fysica en de gedeelde bediening (`P4Ctl`) zijn tegelijk door een teamgenoot gebouwd (commit `6b79ad5`); die versie is aangehouden.

## 2026-12-19 (avond) – Meeuwen, eigen records in het polardiagram

- **Meeuwen:** 7 meeuwen cirkelen op 14–32 m hoogte boven de plas, klapperen een tijdje en zweven dan (`updateGulls` in `ai-boats.js`).
- **Eigen records** (`recordPolar` in `polar-chart.js`, `localStorage` `lv_polar`): per windkracht en per 10° koers je hoogste snelheid; kleine oranje stipjes in het polardiagram, zodat je ziet op welke koers je nog sneller kunt.

## 2026-12-19 (avond) – Randgevallen rond zitten

- R (reset) of instappen terwijl je zat: je bleef "vast" aan het bankje. Nu sta je eerst op.
- Andere spelers zien je nu zitten (status `f[8]`), in plaats van staand boven het bankje.

## 2026-12-19 (avond) – Insignes, op de steigerrand zitten, scrollende kaarten

- **Insignes** (12, `BADGES` in `lessons.js`, `localStorage` `lv_insignes`): eerste overstag, eerste gijp, 1 en 10 km gezeild, harder dan 4 kn, omgeslagen, 3 lessen, alle lessen, man over boord gered, wedstrijd binnen 5 min, zeilen bij zonsondergang, zeilen in de regen. Melding "Insigne verdiend" en een overzicht in het lessenmenu (behaalde in kleur).
- **Op de rand van de steiger zitten:** Enter als je vlak bij de rand staat; je zit tussen twee palen met je benen boven het water. Opstaan zet je terug op het dek (niet het water in).
- **Kaarten scrollen** (lessen, hulp, beginscherm) als ze langer zijn dan het scherm; anders viel de knop Sluiten buiten beeld.

## 2026-12-19 (avond) – Op een bankje zitten, zwaaien

- **Bankje:** loop naar een bankje en druk op Enter ("Enter: op het bankje zitten"); je zit met bungelende benen en uitzicht over de haven. Lopen of Enter = opstaan (`sitDown`/`standUp` in `walker.js`).
- **Zwaaien:** toets **Y** (aan wal of op een bankje). Andere spelers zien het ook (zat al in je status).
- **Bemanning van de AI-boten zwaait** als ze binnen 18 m langs je varen (één keer per keer dat ze langskomen).
- Zwaaien kan nu ook zittend (`pose({ mode: 'wave', seated: true })`).

## 2026-12-19 (avond) – Browsertest in CI

- **`tests/browser.test.mjs`**: start het echte spel in een headless Chromium (software-3D), wacht tot het draait, loopt een stukje, opent polar, lessen, "Jouw zeiler", tijd/weer en fotomodus, en controleert dat er **geen fouten** in de browser komen en de spellus blijft lopen. Vangt opstartfouten die `node --check` niet ziet.
- `playwright` staat als devDependency. Zonder browser wordt de test overgeslagen, niet afgekeurd. **Nog te doen (iemand met rechten op workflows, bijv. Victor):** in `.github/workflows/ci.yml` na `- run: npm ci` deze stap toevoegen, dan draait de test ook in CI:
  ```yaml
      - name: Browser voor de browsertest
        run: npx playwright install --with-deps chromium
  ```
  (De mini-pc mocht workflows niet aanpassen: de GitHub-login daar heeft geen `workflow`-recht.) Lokaal: `npx playwright install chromium` en dan `npm test`.

## 2026-12-19 (avond) – Tips voor beginners, lessen vanaf het beginscherm

- **Tips voor beginners** (`beginnerTip` in `hud.js`, standaard aan, uit te zetten in de hulp; `localStorage` `lv_tips`): korte hint als iets duidelijk niet goed gaat: in de no-go zone, te veel helling, zwaard op/neer, killend grootzeil, stilliggen. Elke hint komt hooguit eens per 45 s terug en blijft 5 s staan.
- Beginscherm: knop **"🎓 Beginnen met lessen"** zet je meteen in je boot en opent het lessenmenu.
- Aangemeerde boten deinen een beetje mee (rollen en stampen).
- Gevonden in de browsertest en meteen opgelost (niet gepusht): een instelling werd gelezen voordat hij bestond, waardoor het spel niet startte. Let op: `npm test` vangt alleen syntaxfouten, niet zulke fouten bij het opstarten. Daarom is een browsertest in CI (Playwright) een goed idee (staat in IDEEEN.md).

## 2026-12-19 (avond) – Bukken onder de giek

- Bij overstag en gijpen bukken de zeilers als ze naar de andere kant gaan (nieuwe houding `duck`: laag, voorover, onder de giek door). Geldt voor alle boten.
- `CLAUDE.md` beschrijft nu alle nieuwe onderdelen van vanavond en alle toetsen.

## 2026-12-19 (avond) – Weer: zonnig, bewolkt, regen

- Toets **G** of knoppen in de hulp (`WEATHER`/`setWeather` in `sky.js`, werkt bovenop de tijd van de dag). **Bewolkt:** meer en grijzere wolken, zon bijna weg, zachter licht, meer nevel. **Regen:** nog donkerder en nevelig, regendruppels rond de camera die met de wind meewaaien (`updateRain` in `spray.js`, niet in de waterspiegeling) en het geluid van regen. Bewaard in `localStorage` `lv_weer`.
- De wind (en dus het zeilen) verandert niet met het weer.

## 2026-12-19 (avond) – Telefoon: lessenkaart en meldingen passen

- Op smalle schermen (≤ 600 px) toont de lessenkaart alleen de huidige stap (en de stopwatch), linksonder boven het roer, zodat de schuiven van fok en grootzeil vrij blijven.
- Meldingen staan op de telefoon links onder het kompas (max. 245 px breed) in plaats van over de knoppen.

## 2026-12-19 (avond) – Wedstrijd om de boeien

- In het lessenmenu: **"Wedstrijd: rondje om de boeien"**. Boei 1 (gele vlag) 200 m tegen de wind in, boei 2 (blauwe vlag) halve wind verderop, finish bij boei 3 (witte vlag, de start). Stopwatch in de kaart; je beste tijd wordt bewaard (bij de lessen).
- Boeien hebben nu een eigen vlagkleur per nummer (`makeBuoy(x, z, n)`).

## 2026-12-19 (avond) – Avondlicht, eenden, bungelende benen

- **Avond:** ongeveer 60% van de ramen in de huizen en flats licht warm op (eigen gloedtextuur per gevel), en de lantaarns krijgen een gloed (sprite, ook in de waterspiegeling). Overdag uit. (`GLOW_MATS` in `scene.js`, `applyGlow` in `sky.js`.)
- **Eenden:** 5 families (moeder met groene kop en 2–5 kuikens in een rijtje) zwemmen langs de kant en zwemmen weg als er een boot aankomt (`updateDucks` in `ai-boats.js`).
- **Scouts op de steiger** bungelen met hun benen.

## 2026-12-19 (avond) – Schoten zichtbaar en in handen

- **Grootschoot** van het eind van de giek naar een blok op de achterste doft en dan naar de **voorste hand van de stuurman**; **fokkenschoot** van de schoothoek naar een geleider aan lij en dan naar de **binnenste hand van het bemanningslid** (`updateSheets` in `walker.js`, alleen op je eigen boot). Ligt de boot aangemeerd, dan hangt de grootschoot los bij het blok.
- Nieuwe functie `hand(i, punt)` in `character.js` (wereldpositie van een hand).
- De trimtips ("Grootzeil killt: trek de schoot iets aan") verschijnen nu ook tijdens een les, niet alleen met het polardiagram open.

## 2026-12-19 (avond) – Fotomodus en tijd van de dag

- **Fotomodus** (📷 of **X**): alle knoppen weg, camera vrij; "📸 Foto opslaan" downloadt een PNG van het beeld (`takePhoto`, direct na het tekenen, dus zonder `preserveDrawingBuffer`).
- **Tijd van de dag** (toets **T** of knoppen in de hulp; `TIMES` en `setTimeOfDay` in `src/render/sky.js`): **ochtend** (lage zon in het oosten, nevelig licht), **middag** (zoals het was) en **avond** (zonsondergang in het westen, oranje licht, roze wolken). Zon, zonkleur op het water, lucht, wolken, licht van boven/onder, nevel en belichting veranderen mee. Bewaard in `localStorage` `lv_tijd`.

## 2026-12-19 (avond) – Man over boord, logboek, meer kapsels en een scoutshoed

- **Les 7 "Man over boord"** (`lessons.js`): 25 m achter de boot ligt een zwemmende drenkeling met een reddingsboei. Terugdraaien en binnen 3,5 m stilliggen (< 1 kn).
- **Logboek** (onder in het lessenmenu): afstand gezeild, hoogste snelheid, aantal keer overstag, gijpen en omgeslagen. Telt altijd mee als je aan het roer zit; bewaard in `localStorage` `lv_log`.
- **Jouw zeiler:** kapsels **pony** en **stekeltjes**, en een **scoutshoed** (brede rand, ingedeukte bol, band). Nieuwe keuzes staan achteraan de lijsten, dus bewaarde zeilers blijven hetzelfde.

## 2026-12-19 (avond) – Lesmodus: zes lessen

Knop 🎓 of toets **L** (`src/core/lessons.js`). Begin in je boot; de stappen worden vanzelf afgevinkt, met een tip per les. Oranje boeien (ook op de kaart) liggen altijd in open water. Gehaalde lessen en je snelste tijd worden bewaard (`localStorage` `lv_lessen`).
1. **Halve wind varen:** dwars op de wind, zeil goed (groen), naar de boei.
2. **Overstag gaan:** aan de wind, overstag, aan de wind op de andere boeg.
3. **Gijpen:** ruime wind, gijpen, ruim op de andere boeg.
4. **Kruisen naar een boei:** boei 150 m tegen de wind in, minstens twee keer overstag.
5. **Bijliggen:** fok bak, grootzeil vieren, **roer naar de wind toe vasthouden**, 8 s bijna stil. (Zonder die roerstap ging de boot gewoon varen, ~2 kn; met roer ligt hij stabiel bij met ~0,7 kn, nagerekend met de fysica.)
6. **Aanleggen:** naar de steigers, binnen 3 m en < 1 kn zonder botsing, uitstappen op de steiger.

Overstag en gijpen worden geteld als de wind van kant wisselt (alleen als hij duidelijk van één kant komt, zodat wiebelen niet telt): door de wind = overstag, met de achterkant = gijp.
**Getest** in de browser: menu, les starten (te voet: eerst instappen), boei geplaatst, overstag geteld, bijliggen tot stilliggen.

## 2026-12-19 (avond) – Geluid: klapperend zeil, voetstappen, plons

- **Klapperend zeil** (`src/audio/audio.js`): ruis die snel aan en uit gaat (zoals doek dat heen en weer slaat) als het grootzeil killt of de fok los staat. Harder en sneller bij meer wind; alleen bij je eigen boot.
- **Voetstappen**: hout op de steiger, zachter op gras en zand, plonsjes bij het zwemmen; sneller als je rent. Een **plons** als je in het water valt.
- **Scouts** lopen niet meer door je heen.

## 2026-12-19 (avond) – Sneller: 62% minder tekenopdrachten

Met ~19 zeilers in beeld (elk ~45 onderdelen) werd het zwaar. Gemeten bij het beginbeeld (`renderer.info.render.calls`): **1035 → 398** tekenopdrachten per beeld (de waterspiegeling alleen: 467 → 122).
- Zeilers staan op **laag 2**: de gewone camera en de schaduw van de zon zien ze, de waterspiegeling niet (`scene.js`).
- **Detailniveau** (`pose()` in `character.js`): verder dan 24 m verdwijnen de kleine onderdelen (ogen, wangen, duim, zool, riem, rits...), verder dan 170 m wordt de zeiler niet getekend. Kleine onderdelen werpen geen schaduw.

## 2026-12-19 (avond) – Verklikkers, gezichten, clubhuis en kant

- **Verklikkers** (lintjes op grootzeil en fok, groen en rood aan de twee kanten, alleen op je eigen boot; `updateTelltales` in `boat.js`): stromen naar achteren als het zeil goed staat; de verklikker aan de loefkant fladdert als het zeil killt, die aan de lijzijde als het overtrokken is. Uitleg in de hulp.
- **Gezichten:** brede lach als je hard vaart (> 1,9 m/s) of zwaait, rond "oh!"-mondje met grote ogen als de boot bijna omgaat, bij omslaan, zwemmen en springen.
- **Clubhuis:** bord "MAASGROEP 18 · scouting · waterwerk · Kralingse Plas" met de lelie aan de waterkant.
- **Kant:** 5 bankjes langs het water (met een scout die van het uitzicht geniet) en lantaarnpalen; bankjes en palen zijn hard.
- **Aangemeerde boten:** de gaffel ligt omlaag op de giek (stond rechtop zonder zeil).

## 2026-12-19 (avond) – Samen spelen: andere spelers lopen, meevaren in elkaars boot (stap 4)

Werkt alleen in de Claude-versie (daar zit samen spelen), getest met nagemaakte spelers.
- **Andere spelers lopend zien:** je status stuurt nu ook mee waar je loopt (`f`: plek, richting, snelheid, zwemmen, springen, zwaaien). Anderen zien je zeiler lopen met je naamkaartje boven je hoofd.
- **Meevaren:** sta je naast de boot van iemand die aan het roer zit, dan zegt het spel "Enter: meevaren met …". Je zit dan als bemanning in hun boot (aan de hoge kant, je hangt uit); de camera volgt hun boot. Enter = uitstappen bij een steiger of de kant. Je eigen boot blijft aangemeerd liggen. Maximaal 2 meevaarders per boot.
- **Iemand vaart met jou mee:** die neemt de plek van je eigen bemanningslid in (dat stapt dan even "uit").
- Gaat de schipper weg terwijl je meevaart, dan lig je in het water op die plek (niet vast).
- Code: `placePeerSailor`, `hostBoat`, `ridersOf` in `src/core/multiplayer.js`; `rideWith`/`leaveRide` en `me.mode = 'ride'` in `src/core/walker.js`. Elke speler heeft een eigen `id` (per tabblad).

## 2026-12-19 (avond) – Haven: meertouwen en stootkussens

- Aangemeerde boten liggen met een **voor- en achterlijn** (doorhangend touw) aan de rand van de steiger en hebben twee witte **stootkussens** aan de steigerkant (`src/world/marina.js`).
- **Je eigen boot** krijgt meertouwen naar de dichtstbijzijnde steigerrand zolang hij aangemeerd ligt en jij aan wal bent (`updateMyLines` in `walker.js`); stap je in, dan zijn ze weg.

## 2026-12-19 (avond) – Leven aan wal en niet meer door huizen en bomen lopen

- **Harde dingen** (`src/world/solids.js`): huizen, flats, het clubhuis, het pannenkoekenhuis, boomstammen (~13.000), de molens, de vlaggenmast en de palen van de steigers. Opgeslagen in een raster van 16 m, zodat zoeken snel blijft. Lopen (en de scouts) worden eruit geduwd met `pushOut()`.
- **Palen van de steigers** staan nu langs beide randen (zoals meerpalen) in plaats van midden op het dek, zodat je over de steiger kunt lopen.
- **Scouts aan wal** (`src/world/npcs.js`): 4 scouts lopen van steiger naar steiger (via de kant), blijven even staan en kijken rond, en zwaaien als je langs loopt. 3 scouts zitten op de rand van een steiger met hun benen boven het water. Ver weg (> 140 m) worden ze niet bewogen (sneller).

## 2026-12-19 (avond) – Zeilers mooier, hand aan de helmstok, nieuwe bemanning op de andere boten

- **Zeiler** (`src/render/character.js`): sneakers met witte zool en neus, wanthanden met duim, rits en kraag op de jas, riem met gesp, en de ogen **knipperen** (soms twee keer). Nieuwe functie `reach(hand, punt)` (twee-delige arm-IK) om een hand ergens op te leggen.
- **Stuurman houdt de helmstok vast:** zijn achterste hand ligt op het eind van de helmstok en beweegt mee als je stuurt (`holdTiller` in `walker.js`, punt `parts.tillerTip` uit het roermodel).
- **Andere boten** (AI en andere spelers) hebben nu ook de nieuwe zeilers: stuurman met hand aan de helmstok en een bemanningslid, die naar de hoge kant gaan en uithangen. De oude poppetjes zitten nergens meer in.

## 2026-12-19 – Boot-model, fok, invalshoek per koers en polardiagram (lijst van Sasha)

**Hoe de boot eruitziet** (`src/render/boat.js`, `src/core/model-data.js`):
- **Mast stond ondersteboven:** de tap (het plaatje dat in de mastvoet hoort) zat bovenaan. Nu omgedraaid; beslag en windvaantje zitten boven.
- **Gaffel:** de klauw wees van de mast af; nu een halve slag om zijn lengte gedraaid, zodat de klauw om de mast zit.
- **Gele rand op de achterkant (spiegel):** weg. De rand loopt alleen nog langs de zijkanten.
- **Knik in de gele rand en het dolboord:** kwam door één verkeerd meetpunt van de romp (x = 0,55 m, ~3,5 cm te hoog). Wordt bij het laden gladgestreken (`smoothStations`).
- **Roer en zwaard** zijn onder de waterlijn zwart (antifouling), net als de romp.

**Zeilen** (`src/core/physics.js`):
- **Invalshoek per koers:** het zeil overtrekt nu bij ~23° (was 26°). De beste invalshoek volgt uit de natuurkunde en verschilt per koers, zoals in het echt: aan de wind ~17–20° (bij harde wind kleiner, 6–12°: laten killen om minder te hellen), halve wind ~20–25°, ruime wind 30–60°, voor de wind ~80° (overtrokken, het zeil duwt). Het kompas kleurt de invalshoek nu groen bij de beste hoek **voor jouw koers** (was altijd 12–40°) en toont `groot 19° (best 20°)`.
- **Fok bak** blijft aan de loefkant waar je hem bak zette (`input.bakSide`), ook als de boeg door de wind gaat. Eerst sprong hij mee en werkte hij overstag tegen. Bijliggen en de boeg wegduwen werken zoals voorheen (~6° per seconde vanuit kop in de wind).
- **Fok automatisch** (standaard): de bemanning trimt de fok naar de beste stand uit de polar. **J** = automatisch/zelf, **Q/E** of de schuif = zelf trimmen (zet automatisch uit), **F** = fok bak aan/uit. De knop ⛵ wisselt auto → zelf → bak → los.

**Polardiagram** (knop 📈 of **O**; `src/ui/polar-chart.js`, `src/core/polar.js`):
- Hoe hard de boot kan op elke koers bij de huidige windkracht, jouw snelheid (oranje), het doel voor jouw koers (wit rondje, met percentage), de beste hoek aan de wind en voor de wind (blauw) en de beste invalshoek.
- De tabel (`src/core/polar-data.js`) wordt gemaakt door **`npm run polar`** (`tools/polar.mjs`, ~10 min): die zoekt met de echte fysica per windkracht en koers de snelste schoten. Na een fysica-wijziging opnieuw draaien; `tests/polar.test.mjs` waarschuwt als tabel en fysica niet meer kloppen.
- Bij beam reach 4 Bft: 3,5 kn; aan de wind 45°: 3,2 kn; voor de wind: 3,3 kn.

**Tests:** 11 groen: de bestaande zeiltests, 3 nieuwe polartests (tabel compleet, invalshoek groeit van aan de wind naar voor de wind, fysica = polar) en 1 nieuwe test voor de fok bak die aan zijn kant blijft. In de browser: mast, gaffel, spiegel, romp zonder knik, zwart onderwaterschip (boot even opgetild), fokknop en -toetsen, polardiagram.
**Bronnen voor de invalshoek:** [Forces on sails (Wikipedia)](https://www.Wikipedia.org/wiki/Effort_on_sail), [Point of sail](https://Www.Wikipedia.org/wiki/Dead_run), [Telltales (PBO)](https://www.pbo.co.uk/seamanship/troubleshooting-your-telltales-24274), [Force generation of downwind sails (Strathclyde)](https://strathprints.strath.ac.uk/75835/1/Arredondo_Galeana_HPYD_2021_Force_generation_mechanisms_of_downwind_sails.pdf).

## 2026-12-19 – "Jouw zeiler" (stap 3 van PLAN-PERSONAGES.md)

- **Paneel "Jouw zeiler"** (`src/ui/wardrobe.js`, CSS in `src/index.html`): tabbladen Gezicht (huidskleur), Haar (kapsel en kleur), Hoofd (hoed en kleur), Kleding (jas, broek), Scouting (zwemvest, das en rand van de das) en Naam. Elke keuze is meteen te zien op je zeiler op de steiger en wordt bewaard op je apparaat.
- Knoppen 🎲 **Willekeurig**, ↶ **Terug** (stap voor stap terug) en ✔ **Klaar**. Bij Klaar zwaait je zeiler (nieuwe beweging `wave`).
- **Eerste keer** opent het paneel vanzelf na "Beginnen". Daarna via de knop 👕 of toets **P**, alleen aan wal. Escape of P sluit het. Terwijl het open is staat lopen stil.
- Camera zoomt in op je zeiler; op de laptop staat het paneel rechts, op de telefoon onderin.
- Het **naamveld** is van het hulpscherm naar het tabblad Naam verhuisd.
- **Samen varen:** je uiterlijk gaat mee (`lk`, 10 getallen) en andere spelers zien jouw zeiler aan het roer van jouw boot. Sta je aan wal, dan zien zij je boot zonder stuurman (lopend zien komt in stap 4).
- Invoervelden zijn weer selecteerbaar (nodig voor typen op de iPhone).

**Getest** in Chromium: paneel opent de eerste keer vanzelf, keuzes veranderen het figuur en worden bewaard, Terug en Willekeurig, naam opslaan, Escape sluit en zwaait, P opent (in de boot niet), na herladen bewaard en niet meer vanzelf open, kapotte opgeslagen gegevens → spel start met het standaarduiterlijk. Laptop 900×560 en telefoon 390×844. `npm run check` groen.
**Nog niet:** de extra spullen (bril, sproeten, baard, scoutingblouse, rugzak, handschoenen) en de Maasgroep-das wachten op Sasha.

## 2026-12-19 – Personage, lopen en in- en uitstappen (stap 1 en 2 van PLAN-PERSONAGES.md)

Gekozen: optie A (eigen figuur in code), later optie B (kant-en-klare figuren).

- **Eigen zeiler** (`src/render/character.js`): groot hoofd met ogen, wenkbrauwen, neus en mond; 6 kapsels, 4 hoeden, kleuren voor huid, haar, jas en broek; zwemvest; scoutingdas in twee kleuren. Bewegingen in code: staan (ademen, rondkijken), lopen, rennen, springen, zwemmen, zitten, sturen en uithangen.
- **Lopen** (`src/core/walker.js`): over gras, paden, het strand en de steigers; de voeten volgen de 3D-grond. Dieper water = zwemmen. Van de steiger stappen = in het water vallen. Laptop: WASD/pijltjes, Shift rennen, spatie springen. Telefoon: joystick en springknop (de zeilknoppen zijn dan weg).
- **In- en uitstappen:** Enter of de knop ⛵. Instappen als je bij je boot staat. Uitstappen alleen als de boot bijna stilligt naast een steiger of de kant; de boot blijft daar dan liggen (aangemeerd, schoten los).
- **In de boot:** jij zit aan het roer, een bemanningslid (willekeurig uiterlijk) zit ervoor. Beiden zitten aan de hoge kant en hangen uit als de boot helt. Bij overstag gaan ze naar de andere kant. In de camera "Aan boord" is je eigen figuur verborgen.
- **Start:** te voet op de middelste steiger, je boot ligt langszij aan het eind. R te voet = terug naar de steiger. De knop op het beginscherm heet nu "Beginnen".
- Hulp, beginscherm en README uitgelegd. Kaartje: wit stipje = jij te voet.

**Getest:** `npm run check` groen. In Chromium (headless): lopen over de steiger (hoogte dek 0,69 m), instappen, uitstappen op de steiger, van de steiger in het water (zwemmen), camera achter het figuur, telefoonformaat met joystick, foto's van het figuur op de steiger en in de boot. Geen fouten in de console.
**Nog niet:** lopen tegen gebouwen en bomen (je loopt erdoorheen), andere spelers lopend zien, je uiterlijk kiezen (stap 3), bewegingen op een echte telefoon beoordelen.

## 2026-12-19 – Ronde fouten opgelost (Sasha + Claude)

Na het weghalen van de samenwerkingsregels is het hele spel nagelezen op fouten. Opgelost en direct naar `main` gepusht:

| # | Wat was er mis | Wat is er nu | Waar |
|---|---|---|---|
| 1 | De gele pijl (schijnbare wind) in het kompas stond gespiegeld: wind van stuurboord werd aan bakboord getekend. | Pijl staat aan de goede kant. De berekening was goed, alleen de tekening niet. | `src/ui/compass.js` |
| 2a | Vlagen schoven na verloop van tijd met tientallen m/s zijwaarts over het water (verschuiving = windsnelheid × tijd, met een schommelende windrichting). Elke 2 uur sprong het patroon. | Vlagen drijven met de basiswindrichting mee (`ENV.windBaseFrom`); de vlagenklok loopt door als de golvenklok rondgaat (`ENV.gustBase`, één sprong per dag). | `src/core/physics.js`, `src/core/loop.js` |
| 2b | De donkere vlagplekken op het water werden met een GLSL-kopie van de ruis gemaakt. Door de lagere precisie op de GPU lagen ze ergens anders dan waar de boot de vlaag voelde. | JS berekent het vlagveld en de lokale windrichting en zet die in een textuur (`gustTex`, 128×128); de shader leest die. Gemeten: textuur = natuurkunde (verschil ≤ 0,001). | `src/render/water.js` |
| 3 | Na reset (R / ⟲) stuurde "koers houden" terug naar de koers van vóór de reset; roer, zwaard en fok bleven staan. | Reset zet koers houden, roer, zwaard (neer), fok (normaal) en schoten terug. | `src/core/player.js` |
| 4 | Typen in het naamveld bediende de boot (h sloot de hulp, r = reset, enz.). | Toetsen in een invoerveld worden genegeerd. | `src/ui/input.js` |
| 5 | Bij windstand 5 met een vlaag stond er "-1 Bft". | Beaufort-tabel loopt door tot 12. | `src/ui/hud.js` |
| 6 | Eerste tik op 🔊 zette het geluid uit als het nog niet gestart was. | Eerste tik zet het geluid aan. | `src/audio/audio.js` |
| 7 | AI-boten voeren ~8–9 kn in een vast rondje, ook recht tegen de wind in. | Rondje van 8 boeien, snelheid uit een polar (gem. ~3 kn, max ~4,5 kn), kruisen op en gaan overstag (ook bij de kant), stoppen voor de speler. Getest: 10 min varen, nooit dichter dan 149 m bij de kant. | `src/world/ai-boats.js` |
| 8 | Kielzog en Kelvin-golven draaiden mee met de boot. | Kelvin-armen volgen het spoor in wereldcoördinaten (24 punten, elke 0,5 s). Het stukje golf dat aan de boot vastzit is kort gemaakt. | `src/render/water.js`, `src/core/loop.js` |
| 9 | Je voer overal doorheen, behalve de kant. | Botsen met andere boten, spelers, aangemeerde boten en steigers; zwanen zwemmen weg. Melding "Botsing! Stuur vrij." | `src/core/collide.js` (nieuw), `src/world/start.js`, `src/world/marina.js` |
| 10 | Na omslaan bleef de boot liggen tot je zelf R drukte. | Melding "Omgeslagen!", na 5 s rechtop op dezelfde plek met gevierde schoten. | `src/core/loop.js`, `src/core/player.js`, `src/ui/hud.js` |

Ook:
- **Hulp en beginscherm kloppen weer:** samen varen werkt alleen in de Claude-versie; "loeft op in een vlaag" geldt alleen zonder koers houden; botsen en omslaan uitgelegd; toets H staat erbij. (`src/index.html`)
- **De boot vertrekt pas na "Uitvaren"** en ligt nu 38 m uit de kant, net voorbij de middelste steiger (die is 30 m lang). (`src/core/loop.js`, `src/world/start.js`)
- **Bewust niet veranderd:** het roer werkt als een stuur (links slepen = naar links), niet als een helmstok.

**Getest:** `npm run check` (lint, 7 zeiltests, build) groen. In Chromium (headless, software-3D): geen fouten in de console, boot wacht achter het beginscherm, naamveld, reset, rechtzetten, botsen met de steiger, vlagtextuur = natuurkunde, AI 10 minuten gesimuleerd.
**Niet getest:** hoe het eruitziet en voelt op een echte telefoon/laptop met videokaart (het kielzog en de vlagen op het water vooral), en de frames per seconde. Graag even spelen en melden.
