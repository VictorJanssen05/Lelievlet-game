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
