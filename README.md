# Lelievlet op de Kralingse Plas — Godot 4.8 Port ⛵

Volledige Godot 4.8-port van de scouting-lelievlet zeilsimulator op de Kralingse Plas, met een **gecombineerde 6-DOF scheepsbouwkundige physics-engine** die het beste samenbrengt uit:
1. **`Lelievlet-game` (Three.js + Cannon-es)**: 6-DOF golf-drijfvermogen op 15 romppunten, 8-componenten Gerstner-golven (1-op-1 gesynchroniseerd met de water-shader), ruimtelijke vlagen/luwtes + lokale winddraaiingen, oeverluwte/strijklengte (`plas.json`), fok-standen (`normaal` / `bak` / `los`) en soepele oeverbotsing (`landSDF`).
2. **`VletSim` (`vlet_physics.json`)**: horizontale zeilplakjes (4× grootzeil, 3× fok) met hoogtewind (`(z/4)^0.14`), twist, bolling, 3D-vleugelprofielen, klapperen en overtrekken; **spleetwerking & bakken** tussen fok en grootzeil; **ITTC-1957** wrijvingsweerstand + **Delft Systematic Yacht Hull Series** Froude-golfweerstand + hellingtoeslag; **JONSWAP + Faltinsen (1980) × Fujii-Takahashi (1975)** toegevoegde golfweerstand; 3D-vleugels (zwaard, romp, roer) met **Prandtl-neerstroming**, roerdraaisnelheid & toegevoegde-massa **roerkick**, 6-stroken dwarsstromingsweerstand, **Munk-moment**, anisotrope toegevoegde massa, **KN/GZ-stabiliteitskrommen**, realistisch uitzitten per bemanningslid en **vollopen** bij dolboord onder water.

## Openen en spelen in Godot 4.8

1. Open **Godot 4.8** → **Import** → selecteer `project.godot`.
2. Druk op **F5** om `scenes/main.tscn` te starten.

## Headless physics-tests draaien

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_sail.gd
```

## Besturing

| Toets | Functie |
|---|---|
| `A` / `D` of `←` / `→` | Sturen (of sleep de Roer-schuif) |
| `W` / `S` of `↑` / `↓` | Grootschoot aantrekken / vieren |
| `Q` / `E` | Fokkenschoot aantrekken / vieren |
| `F` | Fok: normaal → bak → los |
| `Z` | Midzwaard op / neer |
| `K` | Koers houden aan / uit |
| `C` | Camera (Volgen / Vrij / Aan boord) |
| `V` | Windrichting 45° draaien |
| `+` / `−` | Windkracht harder / zachter |
| `T` | Live VletSim + 6-DOF fysica-telemetrie tonen/verbergen |
| `R` | Reset bij steiger Maasgroep 18 |
| `H` | Bediening & uitleg |
| Linkermuisknop slepen / scroll | Camera draaien & zoomen |
| Klik op minimap | Kaart vergroten / verkleinen |

## Projectstructuur

```
project.godot                     Godot 4.8 projectconfiguratie
data/
  lelievlet.json                  3D STL-onderdelen + 58 rompspanten
  plas.json                       512×512 Kralingse Plas SDF, landgebruik & POI's
  vlet_physics.json               Alle scheepsbouwkundige VletSim-parameters (aanpasbaar)
shaders/
  water.gdshader                  8 Gerstner-golven, boeggolf/Kelvin-zog, vlagen, rimpels, schuim
  sky.gdshader                    Procedurele lucht met zon & FBM-wolken
  hull.gdshader                   Wijnrode romp, gele berghoutstreep, boord & zwarte antifouling
  sail.gdshader                   Geweven doek met tegenlicht-transparantie
  sway.gdshader                   Windbeweging voor bomen & riet
scripts/
  core/                           env_state.gd, model_data.gd, lake_data.gd, boat_physics.gd
  render/                         boat_builder.gd, water_system.gd, spray_and_streaks.gd
  world/                          world_builder.gd (terrein, bomen, skyline, molens, haven, AI, zwanen)
  ui/                             compass_view.gd, minimap_view.gd, hud_controller.gd
  audio/                          sailing_audio.gd (procedurele wind & water-audio)
  main.gd                         Hoofdcontroller
scenes/
  main.tscn                       Hoofdscène
tests/
  test_sail.gd                    Headless fysica-validatiesuite
```
