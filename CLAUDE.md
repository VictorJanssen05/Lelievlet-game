# CLAUDE.md – instructies voor Claude Code (en voor mensen)

Dit is een zeilsimulator: een scouting-**lelievlet** (stalen romp, gaffeltuig met grootzeil + fok, midzwaard, nummer 95, witte lelie) op de **Kralingse Plas** in Rotterdam. Doel: mensen leren zeilen. Speelbaar in de browser op laptop én telefoon.

Lees dit bestand helemaal voordat je iets verandert. Lees ook `DECISIONS.md`.

## Commando's

```bash
npm install          # eenmalig
npm run dev          # spel op http://localhost:5173, herbouwt bij elke wijziging in src/
npm test             # zeilfysica-tests + build-test (±5 s)
npm run lint         # ESLint
npm run check        # lint + test + build: draai dit vóór elke PR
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

## Wie doet wat (eigendom)

| Rol | Mappen | Onderwerpen |
|---|---|---|
| **A – gameplay/fysica** | `src/core/` | fysica, besturing van de boot, assist, multiplayer, game-loop |
| **B – graphics/UI** | `src/render/`, `src/ui/` | water, lucht, boot-graphics, zeilen, post-processing, HUD, kompas, minimap, input |
| **C – wereld/content/audio** | `src/world/`, `src/audio/`, `tools/`, `assets-src/`, `public/` | meer, bomen, gebouwen, molens, haven, AI-boten, geluid, 3D-model pipeline |

- Werk in je eigen map. Moet je iets in andermans map of in **gedeelde bestanden** (`src/core/physics.js` API, `src/manifest.json`, `src/index.html`, `package.json`) veranderen: maak een kleine aparte PR met `shared:` in de titel en tag de eigenaar.
- `src/core/loop.js` is van A maar iedereen haakt erin; houd wijzigingen daar klein.

## Werkwijze (GitHub)

1. Pak een issue van het **Project-bord** (Todo → Bezig → Review → Klaar). Zet jezelf als assignee.
2. Branch vanaf de nieuwste `main`: `git switch main && git pull && git switch -c <a|b|c>/<issue-nr>-<korte-naam>` (bv. `b/7-kielzog-fix`).
3. Kleine commits, duidelijke berichten (`fix: kielzog blijft liggen waar de boot was`).
4. `npm run check` moet slagen. Open een PR, vul de template in, screenshot erbij als je iets ziet.
5. Minimaal 1 review van iemand anders. CI moet groen zijn. Squash-merge.
6. Is `main` intussen veranderd? `git pull --rebase origin main` en conflicten oplossen in je eigen branch.

**Nooit** direct op `main` pushen. **Nooit** `public/*.json` met de hand bewerken.

## Regels voor Claude Code

- Blijf binnen de map van de rol van de persoon met wie je werkt, tenzij die persoon expliciet anders vraagt.
- Verander je fysica-gedrag (snelheden, krachten, constanten in `physics.js`)? Draai `npm test`. Faalt een test omdat het gedrag bewust anders is: pas de grenzen in `tests/sail.test.mjs` aan **en** schrijf de reden in `DECISIONS.md`.
- Een nieuwe beslissing die anderen raakt (bibliotheek, bestandsformaat, eenheden, conventie) → regel in `DECISIONS.md`.
- Test graphics op een kleine telefoon-viewport (bijv. 390×844) en op laptop; de game moet op een middenklasse telefoon 30+ fps halen (`QUALITY` in `src/render/quality.js`).
- Houd bestanden onder ~600 regels; splits anders (en update het manifest).

## Feiten die je nodig hebt

**Coördinaten:** meters. Wereld: x = oost, z = zuid, y = omhoog. Boot-lokaal: +x = voor (boeg), +y = omhoog, +z = stuurboord. Het meer is ~2400 m breed rond (0,0).

**Model** (`tools/build_model.py`, van STL in mm): game = ((x−3475)/1000, z/1000 − 0.291, −y/1000). Mast x 0.895, voet −0.17, lengte 5.39 m; giek 2.88 m; gaffel 2.84 m, klauw op 71% van de mast, gaffelhoek 54°. Roer draait om de scharnieras [−2.255, −0.091, 0] → [−2.865, 0.729, 0]. Midzwaard draaipunt [0.825, −0.279, 0], ophalen = rotation.z −0.52·(1−board). Kleuren: wijnrode romp, gele berghout-streep ±27 cm onder het boord, gevernist boord, honing/beige binnenkant, zwarte antifouling, bruine vlonders en doften.

**Fysica** (`src/core/physics.js`, cannon-es):
- Massa 800 kg. `applyForce(punt)` in cannon-es: het punt is **relatief aan het zwaartepunt** (wereld-oriëntatie), niet absoluut!
- Drijfvermogen op 15 punten uit de spantdoorsneden; rustwaterlijn body-y ≈ −0.057.
- Rompweerstand 7v² + 4v + 560·max(0, v−1.55)² (golfweerstand boven ~3 kn).
- Foils: midzwaard (stall ~0.23 rad), rompsneden, roer. Zeilen: grootzeil 8.2 m², fok 2.6 m², CL/CD-krommen (killen < ~6°, overtrek ~26°). Fokstanden: `normal`, `bak`, `los`.
- Schijnbare wind wordt 0.6 s gefilterd. Uitvoer op het boot-object: `leeway, boardLoad, ce, clr, aoa, jaoa, mainF, jibF, ...`.
- Referentie 4 Bft (6.2 m/s), beste trim: aan de wind 45° ≈ 3.2 kn, halve wind ≈ 3.9 kn, ruim 135° ≈ 3.3 kn.

**Water** (`src/render/water.js`): Gerstner-golven, 8 golftreinen — de formule in GLSL en in JS (`waterHeight` in physics.js) moet **identiek** blijven, anders zweeft of zinkt de boot. Vlaagveld: ruisfunctie (`gustAt`/`windVecAt`) — ook gedeeld tussen shader en JS.

**Shaders:** GLSL `smoothstep(a, b, x)` moet a < b hebben (omgekeerd = undefined → NaN → zwarte blokken door bloom). Er zit een NaN-kill pass vóór de bloom.

**Multiplayer:** gebruikt nu de Claude-artifact `room`-capability (werkt alleen binnen de Claude-artifact). Buiten Claude (GitHub Pages) werkt multiplayer nog niet; daarvoor is een eigen server nodig (zie backlog).

**Debug** in de browserconsole: `__dbg` (status), `__B` (boot), `__P` (fysica), `__cam`, `__input`, `__noPost = true` (post-processing uit).
