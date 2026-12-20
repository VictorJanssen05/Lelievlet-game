# Materialen van de lelievlet

Eén `.tres` per soort afwerking, gedeeld door alle boten. Gemaakt door `tools/make_materials.gd`
(uit `scripts/render/boat_materials.gd`); bestaande bestanden blijven staan, dus je mag ze in de editor
bijstellen. Opnieuw maken: `godot --headless --path . --script res://tools/make_materials.gd -- --force`.

| Materiaal | Waar | Nu |
|---|---|---|
| `casco_rood` | buitenkant romp, roerkop | shader `shaders/casco.gdshader`: hoogglans verf + lak, antifouling onder de waterlijn, lichte sinaasappelhuid |
| `casco_binnen` | binnenkant, dolboord, dekken, kikkers | hoogglans beige verf + lak |
| `berghout_geel` | berghout | hoogglans geel |
| `antifouling` | roerblad en zwaard onder water | mat zwart |
| `oregon_pine` | mast, giek, gaffel, helmstok, riemen | procedurele nerf, blanke lak |
| `doft` | doften en knieën | warmbruin gelakt |
| `vlonder` | vlonders (buikdenning) | donkerder, minder lak |
| `blok` | houten blokken | gelakt hout |
| `beslag`, `staaldraad` | metaal | metallic |
| `touw` | lijnen | mat |
| `beslag_rondhout` | stalen ringen op de mast, kappen op de giek | hoogglans verf in de kleur van de bak (per boot: `bak_kleur`) |
| `zeil` | Dacron zeilen (`shaders/zeil.gdshader`) | weving, tegenlicht; maps: `textures/zeil/normal_gl.*`, `roughness.*` (1K) |
| `marl`, `val`, `schoot` | marlijn/rijglijn, vallen, schoten (`shaders/lijn.gdshader`) | procedureel: geslagen of gevlochten, geen maps nodig |

## Echte foto-texturen erin zetten

Zet de bestanden in `materials/textures/<materiaal>/`, met deze namen (`.jpg` of `.png`). Het spel pakt
ze vanzelf; de procedurele nerf valt dan weg.

- `albedo` (kleur), `roughness`, `normal_gl` (**OpenGL** normal map: Poly Haven `nor_gl`, ambientCG `NormalGL`),
  `ao`, of `arm` (Poly Haven: AO/ruwheid/metaal in één).
- Heb je alleen een DirectX normal map: zet in het Import-dock `Normal Map Invert Y` aan en herimporteer.
- **1K** is genoeg voor alles (de boot is klein in beeld); **2K** alleen voor `oregon_pine` en `doft` als je
  vaak dichtbij kijkt.
- De nerf moet **horizontaal** in het plaatje lopen (de UV's lopen in de lengte van het hout).

| Map | Pad | Aanrader (CC0) |
|---|---|---|
| Oregon pine | `materials/textures/oregon_pine/` | ambientCG Wood092, of Poly Haven ash_veneer |
| Doften | `materials/textures/doft/` | Poly Haven stained_pine, ambientCG Wood049 |
| Vlonders | `materials/textures/vlonder/` | Poly Haven wood_table_worn of brown_planks_08, ambientCG Wood051 |
| Romp | alleen `normal_gl` in `materials/textures/casco_binnen/` (en de shader-uniform `u_huid` van `casco_rood`) | ambientCG PaintedMetal015 (alleen de normal map) |

Hoe groot een map op het hout valt staat in `ECHTE_MAP_SCHAAL` in `boat_materials.gd` (herhalingen per meter).
