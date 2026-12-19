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
- **2026-12-19 – Zeil overtrekt bij ~23° invalshoek (was 26°).** Aan de wind is de beste invalshoek nu ~17–20° (echt: 15–20°), halve wind ~20–25°, ruime wind groter, voor de wind ~80° (overtrokken, het zeil duwt). Bron: krachten op zeilen (lift aan de wind, weerstand voor de wind). Zeiltests zijn ongewijzigd groen.
- **2026-12-19 – Polar uit de eigen fysica (`tools/polar.mjs`), niet uit een tabel van internet.** Dan klopt het doel altijd met hoe de boot in het spel vaart. Nadeel: na fysica-wijzigingen opnieuw genereren (de test waarschuwt).
- **2026-12-19 – Fok standaard automatisch.** Grootzeil en fok tegelijk trimmen was te lastig; de bemanning trimt de fok naar de polar. Zelf trimmen kan (J, Q/E, schuif). Bak en los blijven.
- **2026-12-19 – Fok bak blijft aan de kant waar hij bak gezet is.** Hij sprong eerst mee als de boeg door de wind ging en werkte overstag dan tegen. F = bak aan/uit (was: normaal → bak → los).
- **2026-12-19 – Fouten in het 3D-model worden in code rechtgezet** (mast, gaffel, stations), omdat `public/lelievlet.json` alleen via `tools/` gemaakt mag worden en de STL's daar nodig voor zijn. Beter later in `tools/build_model.py`.
- **2026-12-19 – Zeilers niet in de waterspiegeling (laag 2) en met detailniveau.** Scheelt ~60% tekenopdrachten; nodig om op telefoons 30+ fps te halen. Nieuwe objecten met veel kleine onderdelen: ook op laag 2 zetten.

