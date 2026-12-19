# Beslissingen

Korte log van keuzes die iedereen raken. Nieuwste onderaan. Format: datum – beslissing – waarom.

- **2026-12-19 – Web (three.js + cannon-es), geen Godot/Unreal (voorlopig).** Draait direct op telefoon en laptop zonder installatie, deelbaar via een link, multiplayer via de Claude-artifact. Godot-versie blijft een open vraag (zie backlog).
- **2026-12-19 – Plain JavaScript, geen TypeScript (voorlopig).** De bestaande code is JS; overstappen kan later per map. Open vraag in het plan-document.
- **2026-12-19 – Geen bundler: bestanden worden aan elkaar geplakt volgens `src/manifest.json`.** Zo bleef de werkende game 1-op-1 gelijk na het opsplitsen. Gevolg: één gedeelde scope, unieke namen per bestand. Overstap naar ES-modules + Vite kan later (eigen issue).
- **2026-12-19 – Eigendom per map: A `src/core`, B `src/render` + `src/ui`, C `src/world` + `src/audio` + `tools`.** Minder merge-conflicten; gedeelde wijzigingen via `shared:`-PR's.
- **2026-12-19 – Gegenereerde data in `public/` (lelievlet.json, plas.json), bronnen in `assets-src/`.** Alleen via `tools/` aanpassen. De romp-STL staat gezipt (`kuip_v2.stl.gz`, 19 MB) om de repo klein te houden.
- **2026-12-19 – Fysica-tests in `tests/sail.test.mjs` met bandbreedtes per koers.** Ze bewaken het zeilgevoel; bewust gedrag veranderen = grenzen aanpassen + regel hier.
- **2026-12-19 – Eenheden: meters, seconden, radialen in code; knopen en graden alleen in de HUD.**
- **2026-12-19 – Geen PR-/reviewregels en geen rollen meer: iedereen pusht direct naar `main`.** Sneller werken; afgesproken met Victor. CODEOWNERS en PR-template zijn weg. `npm run check` vóór elke push blijft.
- **2026-12-19 – Vlagen op het water komen uit een textuur die JS vult, niet uit GLSL-ruis.** `fract(sin(x)*43758)` geeft op de GPU (float32) andere getallen dan in JS (float64), dus de donkere plekken lagen niet waar de boot de vlaag voelt. Nu is wat je ziet wat de boot voelt.
- **2026-12-19 – Vlagen drijven met de basiswindrichting, niet met de windschommelingen.** De verschuiving is snelheid × tijd; met een schommelende richting zwaaide het veld zijwaarts met tot ~80 m/s.
- **2026-12-19 – Kielzog: 24 punten, één per 0,5 s (12 s spoor).** Lang genoeg voor Kelvin-armen tot ~30 m achter de boot.
- **2026-12-19 – AI-boten zeilen volgens een polar en kruisen op.** Een leerspel moet geen boten laten zien die recht tegen de wind in varen of twee keer zo snel als jij.
- **2026-12-19 – Roer blijft werken als stuur (links = links), niet als helmstok.** Bewuste keuze (Sasha).
- **2026-12-19 – De boot vertrekt pas na "Beginnen" (eerst "Uitvaren").** De natuurkunde staat stil zolang het beginscherm open is.
- **2026-12-19 – Personages: optie A (figuur uit vormen, bewegingen in code), later optie B (CC0 glTF-figuren).** Gekozen door Sasha. Alles gaat via `makeSailor()` zodat het model te vervangen is zonder lopen, stoelen en besturing te herschrijven.
- **2026-12-19 – Enter = in-/uitstappen, spatie = springen, Shift = rennen.** E was al de fokkenschoot; Enter en spatie doen ook niets meer met een knop die nog focus had.
- **2026-12-19 – Het spel begint te voet op de steiger; de boot ligt langszij aan het eind.** Zo zie je meteen dat je kunt lopen en instappen.

- **2026-12-19 – Nieuwe 4-DOF-fysica in `src/physics/`, achter `USE_NEW_PHYSICS` (standaard uit, `?phys=4dof` om te testen).** De werkende game blijft op `src/core/physics.js` tot het nieuwe model de tests haalt. `src/physics/` is puur (geen THREE, CANNON of DOM), alles zit in één object `Phys4` (gedeelde scope), en `stepBoat4()` heeft dezelfde vorm als `stepBoat()` zodat render, HUD en multiplayer niet veranderen.
- **2026-12-19 – `src/physics/` in JavaScript met JSDoc en `// @ts-check`, geen TypeScript.** Zo blijft de build zonder compileerstap; de types zijn wel te controleren in de editor.
- **2026-12-19 – 4-DOF: `K_GYBE = 9` (lijkmoment bij binnen de wind, `src/physics/sails.js`).** Het stappenplan geeft geen waarde. Gemeten: de wind duwt de giek binnen de wind met ~5,4·q·c naar buiten, dus met 9 slaat de giek vanaf ~19° binnen de wind om (plan: 15–20°). Met 1,2 gijpte de boot nooit.
- **2026-12-19 – 4-DOF fase 6: maten van de tuigage uit het 3D-model en het zeilplan, niet uit de eerste schatting.** Mast x 0.895 (STL), koorden grootzeil 2.80 / 2.60 (giek 2.88 m, gaffel 2.84 m: een gaffelzeil is boven breed), fok op 1/3 hoogte x 2.00 met koorde 1.15, zwaard x 0.39 (STL-zwaard loopt van −0.10 tot 0.85). Met de schatting lag het zeilpunt > 1 m voor het lateraal punt: aan de wind viel de boot af, ook met vol roer.
- **2026-12-19 – 4-DOF: rompstroken alleen dwarsweerstand (CD = 1.15·sin²α), zonder CD(0) = 0.02.** De wrijving van de hele romp zit al in R_fric (S_wet); 0.02 telde die dubbel. Een rechte lijn 0 → 1.15 gaf bij 3° drift meer weerstand dan de hele romp.
- **2026-12-19 – 4-DOF: acceptatietests in `tests/physics4-accept.mjs` (`npm run test:phys4`), nog niet in `npm test`.** 7 van 9 slagen. Open: test 2 (zwaard op geeft 1.47× drift, plan wil 1.7×: met de plan-waarden levert de romp, 1.66 m² met CL 0.30, meer dwarskracht dan het zwaard van 0.225 m²) en test 6 (in een vlaag loeft de boot niet zelf op: hij helt maar ~4–8° en het zeilpunt ligt ~1 m voor het lateraal punt). Keuze bij Victor.
