# Team-Updates & Overdracht (`godot-port`)

> **Voor teamleden & AI-assistenten:** Dit bestand is het centrale prikbord voor iedereen die aan de Godot 4.8-branch (`godot-port`) werkt. Claude/AI leest dit bestand automatisch aan het begin van elke sessie (via [`CLAUDE.md`](CLAUDE.md)) om jou direct bij te praten over wat anderen hebben aangepast, en vult het aan het einde van elke update weer aan.

---

## 1. Actief in bewerking (Wie werkt waar aan?)

*Zet hier neer waar je mee bezig bent als een taak meerdere sessies duurt, zodat niemand dubbel werk doet.*

| Wie | Werkpakket (`GAMEPLAN.md`) | Bestanden in bewerking | Status | Laatst bijgewerkt |
|---|---|---|---|---|
| *(niemand actief — kies vrij een open `WP` uit `GAMEPLAN.md`!)* | — | — | Vrij | 2026-12-19 |

---

## 2. Openstaande aandachtspunten voor teamgenoten

- **Eerste logische startstappen uit [`GAMEPLAN.md`](GAMEPLAN.md):**
  - `WP-1.1` (Hoofdmenu & `GameState` autoload) is de basis waarop alle andere schermen aanhaken.
  - `WP-1.2` (`ManoeuvreDetector` + headless test) kan volledig parallel en conflictvrij naast `WP-1.1` gebouwd worden.
  - `WP-6.1` (Spelersprofielen met leeftijd/speltak + login) kan ook vrijwel zelfstandig gestart worden.
- **Physics-tests draaien vóór elke push:** `Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_sail.gd` (huidige stand: **43/43 groen**).

---

## 3. Recente Updates (nieuwste bovenaan)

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
