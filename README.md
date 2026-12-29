# Lelievlet op de Kralingse Plas ⛵

## Nieuw: de versie in Unreal Engine (Windows)

Download **[Lelievlet.exe](https://github.com/VictorJanssen05/Lelievlet-game/releases/download/unreal/Lelievlet.exe)** en dubbelklik erop.
Hij haalt zelf het spel op (ongeveer 1,4 GB) en werkt zichzelf bij. De code staat in [`unreal/`](unreal/OVERSTAP.md).

## Het spel in Godot (zonder iets te installeren)

1. Download **[Lelievlet-Windows.zip](https://github.com/VictorJanssen05/Lelievlet-game/releases/latest/download/Lelievlet-Windows.zip)**
   (Linux: [Lelievlet-Linux.zip](https://github.com/VictorJanssen05/Lelievlet-game/releases/latest/download/Lelievlet-Linux.zip)).
2. Pak de zip uit (rechtsklik → *Alles uitpakken*).
3. Dubbelklik **`Lelievlet.exe`** en klik op **Uitvaren**.
   Zegt Windows "Windows heeft uw pc beschermd"? Klik *Meer informatie* → *Toch uitvoeren*.

Je hoeft maar één keer te downloaden: het spel zoekt bij elke start zelf de nieuwste versie op en haalt die binnen
(`scripts/launcher/launcher.gd`). Die versie bouwt GitHub vanzelf bij elke push naar `main` (`.github/workflows/release.yml`).
Toetsen: A/D roer, W/S grootschoot, Q/E fokkenschoot, F fok, Z zwaard, C camera, H hulp.

> De oude webversie (three.js, speelbaar in de browser) staat op branch [`web`](https://github.com/VictorJanssen05/Lelievlet-game/tree/web).

**Gebruikte 3D-modellen:** buitenboordmotor van de RIB: ["Game-ready-outboard-motor"](https://sketchfab.com/3d-models/game-ready-outboard-motor-d71fc2461dd0424fadae9a2fd90a3e8d)
van Dakta.Grower.Nzl, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), aangepast.

**Geluiden:** echte opnames van freesound.org (CC0), zie [`assets/geluid/BRONNEN.md`](assets/geluid/BRONNEN.md).

---

## Over de Godot-versie (3D VLM + FSI Zeilfysica)

> **Planning & Samenwerking:**  
> - [**`GAMEPLAN.md`**](GAMEPLAN.md) — Groot masterplan & stapsgewijze werkpakketten (`WP-1.1` t/m `WP-8.4`)  
> - [**`UPDATES.md`**](UPDATES.md) — Overzicht van recente updates van teamgenoten (wat is er nieuw?)  
> - [**`CLAUDE.md`**](CLAUDE.md) — Instructies voor Claude/AI (o.a. verplichte start-briefing uit `UPDATES.md`)

Volledige Godot 4.8-port van de scouting-lelievlet zeilsimulator op de Kralingse Plas met een **geavanceerd 6-DOF scheepsbouwkundig & aerodynamisch fysicamodel**:

1. **Gekoppelde 3D Vortex Lattice Method (`scripts/physics/sail_vlm.gd`)**:
   - 32 gekoppelde Katz & Plotkin wervelring-panelen (`5×4` grootzeil + `4×3` fok) met Vatistas-wervelkernen, **wateroppervlak-spiegelvlak (*Katz & Plotkin H. 12*)**, **Prandtl 3D geïnduceerde weerstand** uit strookcirculatie, en **Wagner instationaire circulatievertraging** (`0,65 ms/frame` gemiddeld).
   - **Kirchhoff–Leishman–Beddoes achterlijk-loslating** met **Goman–Khrabrov state-space vertraging**: berekent per verticale zeilstrook het werkelijke loslaatpunt `f_sep(j) ∈ [0, 1]` zodat een juist getrimd bol zeil volledig groen aanliggend blijft en overtrek realistisch vanaf het achterlijk naar voren kruipt.
   - **Arvel Gentry-spleetwerking & Wilkinson (1984) mast-loslatingsbel**: wederzijdse circulatie-inductie (positieve opstroom op de fok, neerstroming langs het grootzeilvoorlijk die de loslatingsbel achter de ronde 95 mm houten mast verkleint).
   - **Viola & Flay (2011) / Arredondo-Galeana & Viola (2018)**: viskeus begrensde voorlijk-zuigkracht aan de wind + Leading-Edge Vortex (LEV) lift op ruime koersen.
   - **Schijnbare wind + verlijeren**: 3D schijnbare wind met hoogteprofiel `(z/4)^0.14`, rotatiesnelheden `ω × r`, tweeweg FSI-doeksnelheidsdemping en expliciete detectie van stroming vanaf de verkeerde (lij-)kant bij sterk verlijeren.
   - **Dubbele wolletjes (telltales)** en exacte 3D Biot-Savart snelheidsquery (`eval_velocity_at()`) voor live 3D spleet-stroomlijnen en masttop-windvaan.
2. **Vervormbare FSI Zeildoek-Mesh & Echte Schootdynamica (`scripts/physics/sail_cloth.gd`)**:
   - Verlet + PBD trek-alleen doekveren (geen drukstijfheid → echt klapperen/invallen van het voorlijk), zeillat- en bollingscurve, en live doeksnelheden teruggekoppeld aan de VLM.
   - **Echte giek- & gaffeldynamica** (`I·α = τ_VLM - c·ω`) met live schootspanningen (N), **klapgijp-impuls (`gybe_roll_Nm`/`gybe_yaw_Nm`)** en **giek-in-het-water weerstand** bij diepe helling.
   - Volledige trim: **grootschoot**, **fokkenschoot**, **fok-standen** (`normaal` / `bak` / `los`), **piekeval** (gaffel-twist), **onderlijkspanning** (bolling) en **fok-leioog** (voor/achter op de dekrail).
3. **3D Waterlijn-Geclipte Romp-Hydrostatica & Scheepsbouwkundige Stabiliteit (`scripts/physics/hull_hydrostatics.gd`)**:
   - 102 georiënteerde rompdriehoeken uit de 58 echte lelievlet-spanten met nul-allocatie waterlijn-clipping en exact 2/3-diepte drukkingspunt over flat-array Gerstner-golven (`0,16 ms/stap`, rusttrim `-0.000°`, exact `0.900 m³`).
   - **Exacte live stabiliteitsgrootheden (*Rawson & Tupper*; *Larsson & Eliasson*)**: `KB`, `KG`, `BM_T = I_xx / V`, `BM_L = I_yy / V`, `GM_T`, `GZ`, en analytische **Free-Surface Correction `FSC = I_fs / V`** bij vollopen + actief **hozen (`L`)**.
   - **Kiesbare bemanning (2–4 scouts, 900–1050 kg)**, verschuifbaar voor/achter (`I/J` → "blok in het water" vs. "spiegel sleept") én automatisch/handmatig uitzitten (`U`, `N/M`).
4. **Hydrodynamica & Golven (*TU Delft DSYHS / Keuning & Sonnenberg 1998*; *Faltinsen 1980*)**:
   - **3D Gerstner golf-orbitaalsnelheden** (`env_state.gd`: voorwaartse stuw op golftoppen → echt golfsurfen!), **ITTC-1957**, **Delft Froude** + ondiep-water toeslag, **Keuning / ORC VPP Effectieve Diepgang `T_e`**, **JONSWAP + Faltinsen-Fujii-Takahashi**, Prandtl-neerstroming, roerkick, **roerventilatie** (>24° helling) en Munk-moment.
5. **Live 3D Windtunnel & Scheepsbouwkundig Dashboard (`scripts/ui/physics_graphs.gd`)**:
   - **`P`**: 3D Drukkaart + drukpijlen + live oranje `CG` & blauwe `CB` stabiliteitsbollen.
   - **`O`**: 3D Biot-Savart spleet-stroomlijnen.
   - **`G`**: Live **Polair Diagram** (vs. `VletSim` 4 Bft ref + VMG), **Koorde-drukprofiel `Δp(u)`** met Kirchhoff `f_sep`-lijn, en **Stabiliteitskromme `GZ(φ)`** met `GM_T` en `FSC`.

## Openen en spelen in Godot 4.8

1. Open **Godot 4.8** → **Import** → selecteer `project.godot`.
2. Druk op **F5**: je komt in het hoofdmenu (Vrij zeilen, Leren, Parkoersen, Wedstrijd, Samen zeilen). In het spel: Esc = menu en instellingen, Tab = boordpaneel (wind, trim, uitleg).

## Headless 30-punts physics-validatie draaien

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_sail.gd
```

## Fysica-audit en krachtcentra

Zie [`PHYSICS_AUDIT.md`](PHYSICS_AUDIT.md) voor de eerste technische audit van de standaard 6-DOF-engine, de krachtenbalans, CE/CLR-formules en het validatieplan.

## 4-DOF-fysica uit de webversie (`scripts/physics4/`)

De 4-DOF-lelievletfysica van de webversie (`src/physics/` op `main`) is één-op-één naar GDScript overgezet:
surge, sway, gieren en rollen (RK4, 120 Hz), zeilen als foils met Gentry-sleufeffect, klapgijp, fokstanden
(normaal / bak / los), vlootwind van andere boten. Zelfde formules, zelfde constanten.

- `p4_math.gd`, `p4_constants.gd`, `p4_foil.gd`, `p4_hull.gd`, `p4_stability.gd`, `p4_sails.gd`,
  `p4_fleet_wind.gd`, `p4_solver.gd`, `p4_controls.gd`: het model, puur (geen nodes), SNAME-assen
  (X noord, Y oost, Z omlaag).
- `boat_physics4.gd` (`BoatPhysics4`): de koppeling met de game, rekent om naar Godot-assen.
- Spelen met de 4-DOF-fysica (`BoatPhysics` vormt dan alleen nog de doekzeilen):

```powershell
Godot_v4.8-stable_win64_console.exe --path . -- --phys4
```

- Test (vergelijkt met de JavaScript-versie tot op ~1e-7 m na een overstag):

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_physics4.gd

# Regressietest voor het resulterende zeilpunt (CE) en lateraalpunt (CLR)
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_force_centres.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_vlm_solver_guards.gd
```

- Fysica in de webversie veranderd? Maak de referentiewaarden opnieuw (vanuit de webrepository):
  `node <godot-repo>/tools/physics4_golden.mjs . > <godot-repo>/tests/physics4_golden.json`

## Besturing

| Toets | Functie |
|---|---|
| `A` / `D` of `←` / `→` | Roer (of sleep de Roer-schuif) |
| `W` / `S` of `↑` / `↓` | Grootschoot aantrekken / vieren |
| `Q` / `E` | Fokkenschoot aantrekken / vieren |
| `F` | Fok: normaal → bak → los |
| `Z` | Midzwaard op / neer |
| `L` | Water hozen (`-24 kg/s`) bij vollopen |
| `P` | **3D Drukkaart** + drukpijlen + live `CG` (oranje) & `CB` (blauw) markers |
| `O` | **3D VLM Stroomlijnen** (live Biot-Savart spleetwerking rond fok & grootzeil) |
| `G` | **Live Grafieken** (Polair + VMG, Koorde-drukprofiel `Δp(u)` + `f_sep`, Stabiliteitskromme `GZ(φ)` + `GM_T`) |
| `B` | **Trim & Bemanning paneel** (2–4 scouts, bemanning voor/achter, uitzitten, piekeval, onderlijk, fok-leioog) |
| `T` | **Live VLM + FSI + Romp Telemetrie** (koorde-`Δp`, schootspanningen, drift `ΔAWA`, weerstanden) |
| `I` / `J` | Bemanning naar voren ('blok') / achteren ('spiegel') schuiven |
| `U` | Auto-uitzitten aan / uit |
| `N` / `M` | Handmatig uitzitten bakboord / stuurboord |
| `1` / `2` | Piekeval losser / strakker (gaffel-twist) |
| `3` / `4` | Onderlijk losser / strakker (zeilbolling) |
| `5` / `6` | Fok-leioog naar voren / achteren (spleetgeometrie) |
| `C` | Camera (Volgen / Vrij / Aan boord) |
| `V` / `+` / `−` | Windrichting 45° draaien / windkracht harder & zachter |
| `R` / `H` | Reset bij Maasgroep 18 / Bediening & uitleg |

## Projectstructuur

```
project.godot                     Godot 4.8 projectconfiguratie
data/
  lelievlet.json                  3D STL-onderdelen + 58 rompspanten
  plas.json                       1024×1024 Kralingse Plas SDF uit OpenStreetMap, landgebruik & POI's (tools/kaart/maak_plas.py)
  stad.json                       gebouwen rond de plas + skyline (3D Rotterdam + 3D BAG, tools/kaart/maak_stad.py)
  vlet_physics.json               Alle scheepsbouwkundige VletSim-parameters
shaders/
  water.gdshader                  8 Gerstner-golven, Kelvin-zog, vlagen, rimpels, schuim
  sky.gdshader                    Procedurele lucht met zon & FBM-wolken
  hull.gdshader                   Wijnrode romp, gele berghoutstreep, boord & antifouling
  sail.gdshader                   Geweven doek + live VLM 3D-drukkaart overlay
  sway.gdshader                   Windbeweging voor bomen & riet
scripts/
  physics/                        sail_vlm.gd, sail_cloth.gd, hull_hydrostatics.gd
  core/                           env_state.gd, model_data.gd, lake_data.gd, boat_physics.gd
  render/                         boat_builder.gd, water_system.gd, spray_and_streaks.gd
  world/                          world_builder.gd (Kralingse Plas, molens, haven, AI, zwanen)
  ui/                             compass_view.gd, minimap_view.gd, hud_controller.gd
  audio/                          sailing_audio.gd (procedurele wind- & water-audio)
  main.gd                         Hoofdcontroller
scenes/
  main.tscn                       Hoofdscène (het zeilen zelf)
  menus/main_menu.tscn            Hoofdmenu met spelmodi (GameState-autoload)
tests/
  test_sail.gd                    30-punts headless natuurkunde-validatiesuite
  test_menu.gd                    hoofdmenu → spelmodus → Esc-menu → hoofdmenu
  test_instellingen.gd            eigen toetsen, instellingen, boordpaneel, HUD
  test_physics4.gd                4-DOF-fysica: tekenchecks + gelijk aan de JavaScript-versie
  physics4_golden.json            referentiewaarden uit de JavaScript-versie (tools/physics4_golden.mjs)
```
