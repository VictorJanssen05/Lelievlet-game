# CLAUDE.md – instructies voor Claude Code (en voor mensen)

Dit is een zeilsimulator: een scouting-**lelievlet** (stalen romp, gaffeltuig met grootzeil + fok, midzwaard, nummer 95, witte lelie) op de **Kralingse Plas** in Rotterdam. Doel: mensen leren zeilen. Speelbaar in de browser op laptop én telefoon.

Lees dit bestand helemaal voordat je iets verandert. Lees ook `DECISIONS.md`.

## Commando's

```bash
npm install          # eenmalig
npm run dev          # spel op http://localhost:5173, herbouwt bij elke wijziging in src/
npm test             # zeilfysica-, polar- en build-tests; browsertest als Playwright + Chromium er zijn (anders overgeslagen)
npm run lint         # ESLint
npm run check        # lint + test + build: draai dit vóór elke push
npm run build        # dist/index.html (laadt three.js en cannon-es van de CDN)
```

## Hoe de code in elkaar zit (belangrijk!)

- Géén bundler. `scripts/build.mjs` plakt de bestanden uit **`src/manifest.json`** in die volgorde aan elkaar tot één `<script type="module">` in `src/index.html` (op de plek van `__CODE__`).
- Alle bestanden delen dus **één scope**: een bestand mag namen gebruiken uit bestanden die eerder in het manifest staan. Gevolgen:
  - Dezelfde `const`/`let`/`function`-naam in twee bestanden = kapotte build. `npm test` vangt dit (build-test).
  - Nieuw bestand? Zet het in `src/manifest.json` op de juiste plek (na alles wat het gebruikt).
  - Gebruik een naam uit een **later** bestand alleen binnen functies die pas in de game-loop draaien.
- Libraries: `THREE` (three.js 0.160), `three/addons/...`, `CANNON` (cannon-es 0.20) via importmap.
- Data: `public/lelievlet.json` (3D-model, base64) en `public/plas.json` (meer: afstandsveld + landgebruik + POI's) worden met `fetch` geladen. Deze bestanden worden **gegenereerd** door `tools/` — niet met de hand bewerken.

## Werkwijze

- Werk direct op `main`: `git pull`, aanpassen, `npm run check`, committen, `git push`. Geen branches, Pull Requests of reviews nodig.
- Is `main` intussen veranderd? `git pull --rebase` en daarna pushen.
- **Nooit** `public/*.json` met de hand bewerken (gegenereerd door `tools/`).

## Regels voor Claude Code

- Verander je fysica-gedrag (snelheden, krachten, constanten in `physics.js`)? Draai `npm test`. Faalt een test omdat het gedrag bewust anders is: pas de grenzen in `tests/sail.test.mjs` aan **en** schrijf de reden in `DECISIONS.md`.
- Een nieuwe beslissing die anderen raakt (bibliotheek, bestandsformaat, eenheden, conventie) → regel in `DECISIONS.md`.
- Test graphics op een kleine telefoon-viewport (bijv. 390×844) en op laptop; de game moet op een middenklasse telefoon 30+ fps halen (`QUALITY` in `src/render/quality.js`).
- Houd bestanden onder ~600 regels; splits anders (en update het manifest).

## Feiten die je nodig hebt

**Coördinaten:** meters. Wereld: x = oost, z = zuid, y = omhoog. Boot-lokaal: +x = voor (boeg), +y = omhoog, +z = stuurboord. Het meer is ~2400 m breed rond (0,0).

**Model** (`tools/build_model.py`, van STL in mm): game = ((x−3475)/1000, z/1000 − 0.291, −y/1000). Mast x 0.895, voet −0.17, lengte 5.39 m; giek 2.88 m; gaffel 2.84 m, klauw op 71% van de mast, gaffelhoek 54°. Roer draait om de scharnieras [−2.255, −0.091, 0] → [−2.865, 0.729, 0]. Midzwaard draaipunt [0.825, −0.279, 0], ophalen = rotation.z −0.52·(1−board). Kleuren: wijnrode romp, gele berghout-streep ±27 cm onder het boord, gevernist boord, honing/beige binnenkant, zwarte antifouling, bruine vlonders en doften.

**Oude fysica** (`src/core/physics.js`, cannon-es; alleen nog met `?phys=old`, golfhoogte/vlagen hieruit worden door beide gebruikt):
- Massa 800 kg. `applyForce(punt)` in cannon-es: het punt is **relatief aan het zwaartepunt** (wereld-oriëntatie), niet absoluut!
- Drijfvermogen op 15 punten uit de spantdoorsneden; rustwaterlijn body-y ≈ −0.057.
- Rompweerstand 7v² + 4v + 560·max(0, v−1.55)² (golfweerstand boven ~3 kn).
- Foils: midzwaard (stall ~0.23 rad), rompsneden, roer. Zeilen: grootzeil 8.2 m², fok 2.6 m², CL/CD-krommen (killen < ~6°, overtrek ~26°). Fokstanden: `normal`, `bak`, `los`.
- Schijnbare wind wordt 0.6 s gefilterd. Uitvoer op het boot-object: `leeway, boardLoad, ce, clr, aoa, jaoa, mainF, jibF, ...`.
- Referentie 4 Bft (6.2 m/s), beste trim: aan de wind 45° ≈ 3.2 kn, halve wind ≈ 3.9 kn, ruim 135° ≈ 3.3 kn.

**Nieuwe fysica (standaard aan):** `src/physics/` = 4-DOF-model (surge, sway, yaw, roll), puur JS met JSDoc, per bestand één object (`P4M`, `P4C`, `P4Foil`, `P4Hull`, `P4Stab`, `P4Sails`, `P4Fleet`, `P4Solver`, `P4Ctl`). `P4Ctl` (controls.js) = de game-bediening → solver; game, polar en tests gebruiken hem alle drie. `P4Fleet` (fleetWind.js) = vlootwind: andere boten verstoren de wind op je zeilen. Schakelaar `USE_NEW_PHYSICS` (`src/physics/flag.js`): standaard aan, `?phys=old` = terug naar de oude cannon-es-fysica. De koppeling met de game staat in `src/core/boat4.js`: `stepBoat4()` heeft dezelfde vorm als `stepBoat()`, het cannon-lichaam is dan STATIC en krijgt zijn houding uit de solver. Tests: `tests/physics4.test.mjs` (in `npm test`) en `npm run test:phys4` (acceptatie).

**Water** (`src/render/water.js`): Gerstner-golven, 8 golftreinen — de formule in GLSL en in JS (`waterHeight` in physics.js) moet **identiek** blijven, anders zweeft of zinkt de boot. Vlaagveld: ruisfunctie (`gustAt`/`windDirOffset` in physics.js) wordt **alleen in JS** berekend; `updateGustTex()` in water.js zet het elke paar frames in een textuur (`uGust`) die de shader leest. Niet terug naar een GLSL-kopie van de ruis: de GPU rekent met minder precisie en geeft dan andere vlagen dan de boot voelt. Vlagen drijven mee met de basiswindrichting (`ENV.windBaseFrom`), niet met de kleine windschommelingen; `ENV.gustBase` laat de vlagenklok doorlopen als de golvenklok (2 uur) rondgaat.

**Kielzog:** `wake` in loop.js, elke `WAKE_DT` s een punt in wereldcoördinaten (`WAKE_N` punten). De Kelvin-armen in de fragment shader volgen dat spoor (afstand langs het spoor → armen op 0.36× die afstand opzij), zodat ze blijven liggen waar de boot voer. Het stukje golf dat aan de boot vastzit (`boatH`) is bewust kort.

**Botsen** (`src/core/collide.js`): romp = 3 cirkels; andere boten, aangemeerde boten en steigers (`PIERS`, gevuld in marina.js) = lijnstukken met halve breedte. Veer + demping, vóór `world.step`. Zwanen zwemmen weg.

**AI-boten** (`src/world/ai-boats.js`): varen een rondje van 8 boeien, snelheid uit een eenvoudige polar (`AI_POLAR`, binnen ~40° van de wind 0), kruisen op met overstag (46°), gaan overstag bij de kant, stoppen als de speler vlak voor ze ligt.

**Personages en lopen** (zie `PLAN-PERSONAGES.md`, gekozen: optie A, later B):
- `src/render/character.js`: `makeSailor(look)` → `{ group, setLook, pose(state) }`, figuur uit eenvoudige vormen, bewegingen in code (`stand, walk, run, jump, swim, sit, helm, hike`). Kijkt naar +x, voeten op y = 0, heup op `HIP_H`. **Houd deze interface aan** als het figuur later een glTF-model wordt (optie B).
- `look` = `{ skin, hair, hairCol, hat, hatCol, jacket, pants, vest, das:[c1,c2] }` (indexen in de `LOOK_*`-lijsten), bewaard in `localStorage` `lv_look`; `cleanLook()` repareert oude of kapotte waarden.
- `src/core/walker.js`: `me.mode` = `'foot'` of `'boat'`. Lopen ten opzichte van de camera, hoogte uit `groundMeshH()` (dezelfde 3D-grond als terrain.js) en steigers (`PIERS`, dek 0.695 m), dieper dan 0.45 m = zwemmen. Enter = `toggleAboard()`: instappen binnen `BOARD_R` van de boot, uitstappen alleen bijna stil (< 0.8 m/s) naast een droge plek (steiger/kant). Zonder iemand aan boord ligt de boot aan `B.moor` (veer) met losse schoten (`unmanned`). Start: op de middelste steiger, boot langszij (`mooredStart()`); R te voet = terug naar de steiger.
- `src/ui/wardrobe.js`: paneel "Jouw zeiler" (tabbladen Gezicht, Haar, Hoofd, Kleding, Scouting, Naam). Opent vanzelf na "Beginnen" als er nog geen `lv_look` is, daarna via 👕 of P (alleen aan wal). Camera zoomt in (`cam.offSide` schuift het figuur links van het paneel). Uiterlijk gaat mee bij samen varen als `lk` (`lookToArr`/`arrToLook`); andere spelers zien jouw zeiler aan het roer (`m: 'foot'` = verborgen).
- Gebouwen, bomen, molens en palen blokkeren lopen via `src/world/solids.js` (`addSolidCircle`/`addSolidBox`, `pushOut`). Scouts aan wal: `src/world/npcs.js`.
- Lopen door elkaar heen (spelers, scouts) kan nog; andere spelers lopend zien kan nog niet (alleen hun boot).

**Polar en trim:** `tools/polar.mjs` (`npm run polar`, ~10 min) zoekt met de echte fysica per windsterkte en koers de snelste schoten en schrijft `src/core/polar-data.js` (snelheid, invalshoek groot/fok, schoten). **Na elke fysica-wijziging opnieuw draaien**; `tests/polar.test.mjs` faalt als tabel en fysica uit elkaar lopen. `polarAt(twa, wind)` in `src/core/polar.js`. Gebruikt voor: het polardiagram (`src/ui/polar-chart.js`, knop 📈 / O), de kleur van de invalshoek in het kompas (beste hoek per koers) en de automatische fok (`input.jibAuto`, standaard aan).
**Fok:** `input.jibMode` `normal` | `bak` | `los`; `input.jibAuto` (alleen bij normal). Bak staat op `input.bakSide` (loefkant op het moment van bak zetten) en blijft daar, ook als de boeg door de wind gaat. Toetsen: F = bak aan/uit, J = auto/zelf, Q/E = zelf trimmen.
**Model-fixes in code** (het STL zelf is niet aangepast): mast omgedraaid (tap zat boven), gaffel een halve slag om zijn lengteas (klauw naar de mast), stations-piek bij x = 0,55 m gladgestreken (`smoothStations` in model-data.js), geen gele rand op de spiegel, roer en zwaard zwart onder de waterlijn (`antifoulMaterial`).

**Zeilers in de boot:** `seat(S, x, side, mode, t, heel)` (walker.js) zet een zeiler op het zijdek; `holdTiller` legt de achterste hand van de stuurman op de helmstok (`parts.tillerTip`); `updateSheets` tekent groot- en fokkenschoot naar de handen. `character.js` heeft `reach(hand, punt)` (arm-IK) en `hand(i, punt)`. Gezicht: `pose({ mood: 'happy' | 'oh' })`, knipperen vanzelf.
**Verklikkers:** `parts.tells` (alleen eigen boot), `updateTelltales(parts, {aoa, jaoa, jibMode}, t)` in boat.js.
**Detail en snelheid:** zeilers op laag 2 (camera + zonschaduw, niet in de waterspiegeling); detailniveau in `pose()` (> 24 m geen kleine onderdelen, > 170 m niet tekenen). Nieuwe objecten met veel kleine onderdelen ook zo doen.
**Wereld:** `src/world/solids.js` (harde dingen, `pushOut`), `src/world/npcs.js` (scouts lopen/zitten/zwaaien), haven met meertouwen/stootkussens/bankjes/lantaarns/clubhuisbord in `marina.js` (`BENCHES` in start.js), eenden in `ai-boats.js` (`updateDucks`).
**Lessen en wedstrijd:** `src/core/lessons.js`: `LESSONS` (id, titel, intro, tip, optioneel `setup`/`start`, `steps[{txt, ok(state, dt)}]`), boeien met `makeBuoy`, `openWaterPoint` voor veilige plekken, `held()` voor "x seconden volhouden". Logboek (`logbook`, `lv_log`). Overstag/gijp = wind wisselt van kant (twa < 90 / > 90).
**Sfeer:** tijd van de dag `TIMES`/`setTimeOfDay` en weer `WEATHER`/`setWeather` in sky.js (lucht-uniforms, zon, licht, nevel, `GLOW_MATS` voor ramen/lantaarns 's avonds); regen in spray.js; fotomodus (`togglePhoto`, `takePhoto`) in input.js; geluiden (`sfx`, klapperend zeil, regen) in audio.js.
**Samen spelen:** presence heeft `id`, `m` (`boat`/`foot`/`ride`), `f` (lopen), `ride` (id van de schipper), `lk` (uiterlijk). `placePeerSailor`/`hostBoat`/`ridersOf` in multiplayer.js; meevaren = `me.mode = 'ride'` (walker.js).
**Toetsen** (alle): WASD/pijltjes, Shift, spatie, Enter (in/uit/meevaren), Q/E, F (bak), J (fok auto), Z, K, C, V, +/−, R, H, P (zeiler), O (polar), L (lessen), X (foto), T (tijd), G (weer). Kies voor nieuwe toetsen een vrije letter en zet hem in de hulp en de README.

**Omslaan:** ligt de boot > 1 s plat (up.y < 0.35) dan melding, na 5 s `rightBoat()` (rechtop op dezelfde plek, schoten gevierd).

**Shaders:** GLSL `smoothstep(a, b, x)` moet a < b hebben (omgekeerd = undefined → NaN → zwarte blokken door bloom). Er zit een NaN-kill pass vóór de bloom.

**Multiplayer:** gebruikt nu de Claude-artifact `room`-capability (werkt alleen binnen de Claude-artifact). Buiten Claude (GitHub Pages) werkt multiplayer nog niet; daarvoor is een eigen server nodig (zie backlog).

**Debug** in de browserconsole: `__dbg` (status), `__B` (boot), `__P` (fysica), `__cam`, `__input`, `__noPost = true` (post-processing uit).
