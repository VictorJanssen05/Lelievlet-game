# Opdracht: nieuwe golfgenerator voor het lelievlet-spel

Je bouwt een nieuwe golfgenerator voor een Godot 4.8-spel (GDScript, Forward+). Het spel is een zeilsimulator van een scouting-lelievlet (open houten boot, 5,8 m) op de Kralingse Plas in Rotterdam. De repository is `VictorJanssen05/Lelievlet-game`, branch `main`. Lees eerst `CLAUDE.md`; werk en communiceer in het Nederlands.

De golven worden op twee plekken uitgerekend, die precies hetzelfde moeten geven:
- **in GDScript** (`scripts/core/env_state.gd`), voor de natuurkunde van de boot, de server en het lopen;
- **in de shader** (`shaders/water.gdshader`), voor wat je ziet.

Wat je ziet en wat de boot voelt, moet dezelfde golf zijn.

---

## 1. Wat er nu is (om te vervangen)

- `EnvState.WAVE_SHAPE`: 8 vaste Gerstner-golven `[richting t.o.v. de wind (rad), golflengte (m), relatieve hoogte, fase]`, met golflengtes 1,25 tot 5,2 m.
- `EnvState.rebuild_waves()`: amplitude `a0 = min(0.09, 0.0029 · windsnelheid^1.5)` keer de relatieve hoogte. Dispersie in diep water, `ω = √(g·k)`. Steilheid `Q = 0.5 / (k · a · 8)`, dus samen hooguit 0,5.
- Plaatselijke demping: `amp_scale_cb(x, z)` (`LakeData.amp_scale`) geeft 0,15 tot 1. Dat hangt af van de afstand tot de oever (SDF) en van de strijklengte in de windrichting.
- Shader: `uniform vec4 u_waves[8]` (dx, dz, k, a) en `uniform vec3 u_waves2[8]` (ω, q, fase). Vult `WaterSystem.sync_wave_uniforms()` uit `env.waves`.

**Bekende problemen die je mag oplossen:**
1. De golflengtes veranderen niet met de wind: bij 1 Bft en bij 6 Bft zijn het dezelfde golven, alleen hoger of lager.
2. De golven in beeld zijn ongeveer 2,5 keer zo hoog als wat de natuurkunde zelf uitrekent voor de extra golfweerstand (`BoatPhysics.golven_uit_wind`, JONSWAP). Zie de tabel in paragraaf 4.
3. Met 8 golven zie je herhaling, vooral van bovenaf.

---

## 2. Wat je moet behouden: de interface

Deze functies worden op 24 plekken in 11 scripts gebruikt (boot, romp, RIB, lopen, server, lab, boeien, wereld). Naam, argumenten en betekenis blijven gelijk.

| Functie in `EnvState` | Geeft terug | Eisen |
|---|---|---|
| `rebuild_waves()` | niets | Bouwt alles opnieuw uit `wind_speed` en `wind_from`. Wordt aangeroepen als de wind verandert, niet elke stap. Mag tot ~5 ms duren. |
| `water_height(x, z, t)` | hoogte in m (+Y omhoog) | De hoogte van het wateroppervlak **recht boven** (x, z). Bij Gerstner betekent dat: de horizontale verschuiving terugrekenen (nu 2 rondes, < 0,1 mm fout). Hooguit 1 mm verschil met wat de shader tekent. |
| `gerstner(x, z, t)` | Vector3 verschuiving | Verschuiving van het waterdeeltje dat in rust op (x, z) ligt. |
| `wave_orbital_vel(x, z, y, t)` | Vector3 snelheid (m/s) | Snelheid van het water op diepte y (≤ 0), uitgedoofd met `exp(k·y)`, y begrensd tot −4 m. Op een golftop beweegt het water mee met de golf. |
| `waves` (Array) | | Wat `sync_wave_uniforms()` naar de shader stuurt. Mag een andere vorm krijgen, als je `water_system.gd` en de shader dan ook aanpast. |
| `amp_scale_cb`, `fetch_cb`, `shelter_cb` | | Blijven werken zoals nu: golven kleiner bij de oever en in de luwte. |

Assen (niet door elkaar halen): **+X = oost, +Y = omhoog, −Z = noord**. `wind_from` is waar de wind **vandaan** komt (meteorologisch, in radialen; 225° = zuidwest). `wind_vec()` geeft de richting waar de lucht **heen** gaat.

---

## 3. Harde grenzen

### Gelijk op elke computer (samen zeilen)
- De golven mogen **alleen** afhangen van `wind_speed`, `wind_base_from`/`wind_from`, de vaste meerdata (`data/plas.json`) en `t`. Gebruik geen echte toevalsgetallen, geen kloktijd, niets van de computer zelf. Een vaste seed mag.
- Server en spelers rekenen hetzelfde uit. `tests/test_net.gd` controleert dat twee computers op dezelfde plek en tijd minder dan 1e-9 m van elkaar verschillen.
- Verandert er iets aan wat er over het netwerk gaat, verhoog dan `NetProtocol.VERSIE` in `scripts/net/net_protocol.gd`.

### Snelheid
- De natuurkunde loopt op **60 Hz** (`FIXED_DT = 1/60`), in GDScript. Per boot per stap is `water_height` er nu zo'n 17 keer (15 punten rond de romp, plus kiel en giek), en `wave_orbital_vel` één keer.
- De server rekent tot **8 boten** in een stap. Nu kost dat 7,4 ms van de 16,7 ms. **Een golfopvraag mag niet duurder worden dan nu** (8 golven × 3 rondes). Wil je meer golven, maak dan een goedkope versie voor de natuurkunde, bijvoorbeeld alleen de golven die de boot voelt.
- Shader: werkt op Laag (laptop zonder losse videokaart) tot Ultra. Het water rond de boot is een rooster van 150 m in het rond met 100, 160, 220 of 320 vakjes per kant (instelling `golfdetail`). Vlak bij de boot zijn de vakjes heel klein, aan de rand ~1,8 m. Golven die korter zijn dan 2 vakjes moeten dus in de verte uitdoven, nu tussen 10 en 26 golflengtes van de camera. Het verre water (9 km, grove vakjes) krijgt alleen de normaal per pixel.
- Houd de GPU-tijd van het water gelijk of lager. Meet op Laag en op Ultra.

### Natuurkunde en meer
- Het meer: ongeveer 2,4 × 2,4 km in beeld, waterdiepte **2,5 m** (`data/vlet_physics.json` > `golven.waterdiepte_m`). Strijklengte 12 tot 480 m (`LakeData.fetch_at`). Voor golven tot ~5 m mag je diep water aannemen; mét `tanh(k·d)` is beter.
- Windstanden in het spel (`main.gd` `WIND_LEVELS`): **2,5 / 4,5 / 6,2 / 8,6 / 11,2 m/s** (ongeveer 1-2, 3, 4, 5 en 6 Bft), gemeten op 4 m hoogte.
- Golven lopen ongeveer met de wind mee (spreiding ±60–70°). Vlagen veranderen de golven niet; de wind draait langzaam ±6° (`NetWereld.zet_klok`) en dan worden de golven **niet** opnieuw gebouwd.
- Geen golftoppen die over zichzelf heen vallen: de som van `Q·k·a` blijft onder 1. Nu is die 0,5; laat hem niet ver boven 0,7 komen.

---

## 4. Hoe hoog en hoe lang de golven moeten zijn

| Windstand | m/s | Nu in beeld: hoogste top | Nu in beeld: Hs | JONSWAP, strijklengte 480 m: Hs / Tp / golflengte |
|---|---|---|---|---|
| 1-2 Bft | 2,5 | 0,05 m | 0,05 m | 0,03 m / 0,67 s / 0,7 m |
| 3 Bft | 4,5 | 0,11 m | 0,12 m | 0,06 m / 0,82 s / 1,0 m |
| 4 Bft | 6,2 | 0,18 m | 0,20 m | 0,08 m / 0,91 s / 1,3 m |
| 5 Bft | 8,6 | 0,30 m | 0,32 m | 0,11 m / 1,02 s / 1,6 m |
| 6 Bft | 11,2 | 0,37 m | 0,40 m | 0,14 m / 1,12 s / 1,9 m |

(JONSWAP volgens `BoatPhysics.golven_uit_wind(windsnelheid, strijklengte)`, Hasselmann 1973; bij 100 m strijklengte ongeveer de helft.)

**Doel:**
- De **significante golfhoogte Hs** in het open midden van de plas volgt `golven_uit_wind` met een marge van ±25%. Een kleinere strijklengte, achter de oever en in de luwte, geeft kleinere en kortere golven.
- De **piekgolflengte** groeit met de wind en de strijklengte, zoals in de tabel. Voeg korte rimpelingen (0,2 tot 1 m) toe, zodat het water niet glad lijkt.
- Een spectrum (JONSWAP, γ ≈ 3,3, zoals in `vlet_physics.json` > `golven.spectrum_gamma`) met richtingsspreiding is de bedoeling, niet 8 losse golven. Een vaste set golven per windstand mag, als je hem niet herhaald ziet.
- **Overleg eerst als je in beeld hoger wilt dan de natuurkunde.** Kies je ervoor de golven in beeld hoger te maken dan Hs, doe dat dan met één duidelijke factor (bijvoorbeeld `GOLF_IN_BEELD = 1.0`), en leg uit waarom. De boot moet dezelfde golven voelen als je ziet.

---

## 5. Bestanden

**Mag je aanpassen:**
- `scripts/core/env_state.gd` (de golfwiskunde; wind en vlagen in hetzelfde bestand laat je zoals ze zijn)
- `shaders/water.gdshader` (alleen het golfdeel: `vertex()`, `wave_normal_px()`, de golf-uniforms)
- `scripts/render/water_system.gd` (`sync_wave_uniforms()`, eventueel een textuur in plaats van arrays)
- `scripts/core/lake_data.gd` (`rebuild_fetch`, `amp_scale`), als de oeverdemping anders moet
- een nieuw bestand, bijvoorbeeld `scripts/core/golf_spectrum.gd` (houd scripts < ~600 regels)
- een nieuwe test, bijvoorbeeld `tests/test_golven.gd`

**Niet aanraken:**
- `scripts/physics/` en `scripts/core/boat_physics.gd`: de natuurkunde van de boot. Die vraagt alleen `water_height` en `wave_orbital_vel` op. Moet daar toch iets veranderen, vraag het dan eerst.
- `data/lelievlet.json` en `data/plas.json`: dit zijn gegenereerde bestanden.
- Menu's, instellingen en invoer (`scripts/ui/`, `scripts/input/`).

---

## 6. Hoe je laat zien dat het klopt

Draai headless (`Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/<naam>.gd`). Deze tests moeten **100% groen** blijven:
`test_sail`, `test_physics4`, `test_force_centres`, `test_vlm_solver_guards`, `test_bpr`, `test_menu`, `test_course_editor`, `test_explain`, `test_strijken`, `test_pad`, `test_instellingen` (dezelfde set als de build op GitHub), en ook `test_net`, `test_rib`, `test_kade`, `test_dock`, `test_walker`.
- `test_sail` blok 9 controleert de waterbeweging: op de top meer dan +0,12 m/s mee met de golf, in het dal meer dan 0,12 m/s terug, en op 2,5 m diepte minder dan een kwart van aan het oppervlak (bij 8,6 m/s wind).
- `test_tier1`/`test_tier2` falen al (stuurautomaat nog niet afgesteld). Zorg dat het niet méér fouten worden.

Maak een nieuwe test (`tests/test_golven.gd`) die laat zien:
1. Hs per windstand, gemeten uit `water_height` op een rooster midden op de plas, binnen ±25% van `golven_uit_wind`.
2. `water_height` komt overeen met `gerstner` (de top van het verschoven deeltje), < 1 mm.
3. Twee `EnvState`'s met dezelfde wind geven precies hetzelfde (< 1e-9 m).
4. Tijd per opvraag van `water_height` en `wave_orbital_vel` (gemiddeld over 10.000 keer): niet trager dan de oude versie.
5. Kleinere golven vlak bij de oever en in de luwte dan midden op de plas.

**In beeld (in de editor of met schermbeelden):**
- vanaf de boot en van bovenaf (camera "Tactiekbord"), bij 2,5, 6,2 en 11,2 m/s;
- geen herhaling te zien, geen golven die door de romp heen komen, geen vierkant rond de camera waar het water anders is;
- de boot deint mee met wat je ziet (geen zweven, niet erdoorheen zakken).

---

## 7. Wat je oplevert

1. De code, met korte Nederlandse uitleg in het script: welke formule en welke bron.
2. `tests/test_golven.gd` en de uitslag van alle tests hierboven.
3. Een tabel: Hs, piekperiode en golflengte per windstand, oud tegen nieuw.
4. Snelheid oud tegen nieuw: GDScript per opvraag, de 8-boten-stap uit `test_net` en de GPU-tijd van het water op Laag en Ultra.
5. Een nieuwe update bovenaan `UPDATES.md` (sjabloon onderaan dat bestand): wat, bestanden, wat wel en niet getest is, en waar teamgenoten op moeten letten.
6. Werk op een eigen branch (bijvoorbeeld `proef/golven`; dan bouwt GitHub alles zonder het te publiceren). Push niet naar `main` zonder akkoord.
