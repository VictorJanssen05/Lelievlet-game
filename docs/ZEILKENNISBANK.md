# Zeilkennisbank — 6-DOF Simulatie-Handboek (Lelievlet)

> **Bron:** **893 echte 6-DOF simulaties** (`0` NaN/crashes) op `BoatPhysics` + `plas.json` (JONSWAP-golven) + exacte `Berghout`-rompcontour, verdeeld over 3 windsterktes (**2 Bft / 3,0 m/s**, **3 Bft / 5,0 m/s**, **4–5 Bft / 7,5 m/s**), gerichte **+45% windvlagen (±12° draaiing)** en **Monte Carlo-runs** met random startposities, beginsnelheden, starthoeken en dynamische gewichtswisselingen.
>
> Machine-leesbare database: [`data/knowledge/sailing_knowledge.json`](../data/knowledge/sailing_knowledge.json) · Query-API: [`scripts/academy/sailing_knowledge.gd`](../scripts/academy/sailing_knowledge.gd) · In-app weergave: **Leren → Zeilsimulaties & Kennisbank**.

---

## 1. De 10 Belangrijkste Algemene Zeilregels (Direct Toepasbaar)

1. **Niet vol roer bij overstag (wél bij lagerwal-remmen):** bij een overstag remt `100%` roer de boot af (`-2,28 m` hoogte bij 3 Bft) en verdubbelt het verlijeren (`9,6°` vs `4,6°`). Optimaal: **`55–65%`** (3 Bft) en **`65–70%`** (2 en 4–5 Bft). Bij een lagerwal zonder zeilen op de laatste `8,5 m` gooi je het roer wél `100%` plat als waterrem!
2. **Roer kaarsrecht tijdens het aanspringen:** na *fok over* zet je het roer op `0%` tot de zeilen weer trekken (`4,6°` vs `6,5°` verlijeren; Monte Carlo Top-15% gemiddeld `3%` vs Bottom-15% `17%`).
3. **Houd de lelievlet vlak — aan lij zitten bij overstag klopt NIET in een vlet:** onder helling neemt het effectieve zwaardoppervlak en de aspectverhouding af met $\cos\phi$ en raakt het zwaard eerder overtrokken (`cbSep 0,92 → 0,99`). Sterk aan lij zitten kost bij 3 Bft `-0,77 m` hoogte en bij 4–5 Bft `-1,27 m` hoogte, `-0,36 m/s` snelheid én `+2,2°` extra verlijeren! Winnaar: **vlak houden met licht loefgewicht** (zonder tegenhelling).
4. **Blijf langsscheeps in het midden — bij 4–5 Bft + golven iets naar achteren:** voorin zitten (*blok varen*) is op alle windsterktes de grootste snelheids- en hoogtekiller (`-2,4` tot `-3,5 m` bij overstag, `-40%` snelheid in het achtje, `14 m` tekort op MOB!). Bij `4–5 Bft` met golven wint licht achterin (`-25%..-35%`) zelfs van exact midden (`+0,14 m` hoogte, `-0,9°` verlijeren, `rudSep 0,65` vs `0,94`). *Uitzondering:* op het allerlaatste stukje van de lagerwal (zonder zeilen) helpt iets naar voren juist om korter te draaien en harder te remmen (`r = -0,34`).
5. **Houd druk in het grootzeil tijdens oploeven:** losgooien kost `-0,45 m` (3 Bft) tot `-0,91 m` (4–5 Bft) hoogte bij overstag en `-2,3 m` ruimte bij lagerwal.
6. **Fok kort & strak bak (`-15°..-22°`):** te weinig bak (`-5°`) laat je stilvallen; te lang bak (`-38°..-42°`) kost `-0,68 m` hoogte en degradeert je hogerwal-mikpunt van **WSA 4** (`0,45 m`) naar **WSA 2** (`4,19 m`)!
7. **Bij gijpen: fluweelzacht roer (`20–32%`), vóór de gijp aan oude lij (= nieuwe loef) en direct vieren:** hard roer is de #1-oorzaak van uit het roer lopen (`r = +0,59`); blijven zitten aan oude loef geeft in een vlaag `24–28°/s` rol-zwieper en `9,1°` broach.
8. **Killend afremmen aan hogerwal & MOB is sterk windafhankelijk:** bij `2 Bft` vroeg loslaten (glijdt lang door); bij `3 Bft` geleidelijk killen; bij `4–5 Bft` met golven veel langer druk houden (anders val je `5–8 m` te vroeg stil!).
9. **Lagerwal opdraai-afstand is alles (`r = -0,70`):** begin al op **`8–9 m` (~1,5 bootlengte)** met roer `100%` plat — dan daalt de loodrechte snelheid naar **`0,12–0,19 m/s`**, zelfs in een `+45%` windvlaag.
10. **Ga nooit overstag middenin een draaiende windvlaag:** een schralende vlaag (`-12°`) legt je stil (`0,00–0,40 m/s`), een ruimende vlaag (`+12°`) bij 4–5 Bft geeft `44,8°` verlijeren. Timing vóór of ná de vlaag wint altijd!

---

## 2. Overstag (`M06` — 258 simulaties)

### 2.1 Hypothesetest: Lij zitten vs. Zwaard-verlijeren ($\cos\phi$)
| Wind | Profiel | Helling inzet / uit | Hoogte totaal | Hoogte na wending (8 s) | `minU` | `u8` | Gem. verlijeren | `cbSep` |
|---:|---|---|---:|---:|---:|---:|---:|---:|
| `5,0 m/s` | **Licht loef (boot vlak)** | `1,8° / 1,3°` | **`+11,05 m`** | **`+3,70 m`** | **`0,67 m/s`** | **`0,81 m/s`** | `5,0°` | `0,15` |
| `5,0 m/s` | Vlak (midden) | `2,1° / 2,7°` | `+11,01 m` | `+3,60 m` | `0,67 m/s` | `0,78 m/s` | `4,8°` | `0,16` |
| `5,0 m/s` | Mild roll-tack (`-0,4 → +0,5`) | `6,2° / 2,9°` | `+10,93 m` | `+3,31 m` | `0,64 m/s` | `0,74 m/s` | `4,5°` | `0,16` |
| `5,0 m/s` | Sterk lij (`-0,85`) | `10,5° / 11,9°` | `+10,88 m` | `+2,93 m` | `0,60 m/s` | `0,63 m/s` | `3,3°` *(traag!)* | `0,15` |
| `7,5 m/s` | **Licht loef (boot vlak)** | `2,4° / 3,3°` | **`+10,97 m`** | **`+3,64 m`** | **`0,65 m/s`** | **`1,15 m/s`** | **`12,0°`** | **`0,92`** |
| `7,5 m/s` | Mild roll-tack (`-0,4 → +0,5`) | `8,0° / 2,4°` | `+10,59 m` | `+3,04 m` | `0,60 m/s` | `1,07 m/s` | `12,7°` | `0,98` |
| `7,5 m/s` | Sterk lij (`-0,85`) | `12,4° / 15,1°` | `+10,01 m` | `+2,37 m` | `0,51 m/s` | `0,79 m/s` | **`14,2°`** | **`0,99`** |
| `7,5 m/s` | Sterk loef (tegenhelling) | `4,9° / 7,1°` | `+10,83 m` | `+3,24 m` | `0,29 m/s` *(NO)* | `0,29 m/s` | `15,4°` | `1,00` |

> **Conclusie:** Jouw zwaard-theorie klopt. Een vlakke boot (licht loefgewicht dat de zeilhelling opheft) wint op elke windsterkte. Overdreven loef-tegenhelling bij 4–5 Bft verhindert juist het door-de-wind draaien.

### 2.2 Overige sleutelfactoren & Monte Carlo (`n = 90`)
- **Beginsnelheid (`start_u`):** #1-factor in Monte Carlo (`r(upw) = +0,75`, `r(minU) = +0,78`, `r(lee) = -0,33`).
- **Roeruitslag (`rud_p0`):** #2-factor (`r(upw) = -0,51`). Optimaal: `65–70%` (2 Bft), `55–65%` (3 Bft), `65–70%` (4–5 Bft).
- **Voor/achter trim:** bij 2–3 Bft **midden** (`+10,95 m` vs voorin `+8,56 m`); bij 4–5 Bft + golven **licht achterin `-35%`** (`+10,72 m`, `lee 11,7°`, `rudSep 0,65` vs voorin `+7,20 m`, `lee 35,6°`!).
- **Aanspringen:** bij 3 Bft rustig (`2,5 s`: `lee 4,6°` vs `5,8°` bij direct strak); bij 4–5 Bft vlotter (`1,2 s`: `u8 1,27 m/s`, `lee 11,4°`, `cbSep 0,90` vs `13,5°` bij te traag `4,2 s`).

---

## 3. Gijp (`M07` — 186 simulaties)

| Factor | Beste praktijk | Fout voorbeeld & 6-DOF straf |
|---|---|---|
| **Roer** | `20–32%` rustig door 180° (`0 Nm`, `0°` broach, `1,56 m/s` bij 3 Bft) | `65–85%` roer: `1238–1430 Nm`, `5,2–6,6°` broach, `-0,29 m/s` (`r(broach) = +0,59`) |
| **Gewicht loef/lij** | Vóór gijp al aan oude lij (= nieuwe loef): `0°` broach, `4°/s` rol | Blijven aan oude loef (= nieuwe lij): `14,5°` helling, `5,9°` broach; in vlaag **`24–28°/s` rol & `9,1°` broach** |
| **Grootschoot vieren** | Direct volledig vieren (`70–85%`) zodra giek over is | `3,0 s` te laat vieren bij 4–5 Bft: `1430 Nm`, `6,0°` broach, `-0,19 m/s` |
| **Voor/achter trim** | Midden (`0%`) (`r(u6) = -0,34` voor voorin) | Sterk voorin (`+70%`): `-0,20 m/s` vaartverlies |
| **Zwaard** | Neer (`1,0`) voor stabiele rol-demping; half op (`0,35–0,50`) geeft bij 4–5 Bft `+0,13 m/s` vaart | Half op geeft iets hogere rol-impuls (`1306` vs `1266 Nm`) |

---

## 4. Hogerwal (`M11` — 114 simulaties)

- **Gewicht loef/lij (`5,0 m/s`):** vlak/loef (`+75%`) = **`0` botsingen, `0,02 m` (2 cm!), `0,14 m/s`, `19,5°` lee**; midden = `0,33 m`; aan lij (`-75%`) = **`1,22 m` tekort (`21,2°` lee)**!
- **Gewicht voor/achter (`5,0 m/s`):** midden = `0,15 m` (`0,45 m` mikpunt); voorin (`+70%`) = **`1,93 m` tekort (`24,6°` lee)**.
- **Overstagkwaliteit → WSA-niveau (`5,0 m/s`):** `COMBO` = **`0,45 m` (WSA 4)**; basis = `1,77 m` (WSA 3); lange bak = `4,19 m` (WSA 2).
- **Killend afremmen per wind:** `2 Bft` = vroeg vieren (`0,15 m`); `3 Bft` = geleidelijk killen (`0,15 m`, `0` impacts); `4–5 Bft` = veel langer druk houden (anders `7,7 m` tekort door golfweerstand!).
- **Eindcurve & `+45%` zijvlaag (`5,0 m/s`):** eindhoek **`~22°–28° TWA`** geeft zelfs bij `+45%` zijvlaag (`0° / +12° / -12°`) **`0` botsingen**, `vn = 0,00 m/s` en `0,38–0,58 m` mikpuntfout (vs `0,87 m` bij `42°`).
- **Monte Carlo (`n = 36`):** aanloopsnelheid is #1 bots-oorzaak (`r(impact) = +0,41`).

---

## 5. Lagerwal (`M12` — 101 simulaties)

| Opdraai-afstand (`roer 100%`) | 3 Bft (`5,0 m/s`) | 4–5 Bft (`7,5 m/s`) | 4–5 Bft + `45%` vlaag |
|---:|---|---|---|
| `3,0–4,5 m` (te laat!) | `1,01 m/s` (`90°` haaks!) | `1,52 m/s` (`89°` haaks!) | `1,56–1,68 m/s` (`83°` haaks!) |
| `5,5 m` | `0,83 m/s` (`74,5°`) | `1,28 m/s` (`75°`) | — |
| **`7,5–8,5 m` (1,5 bootlengte)** | **`0,31 m/s` (`vn 0,12 m/s`, `10,1°` parallel!)** | **`0,40 m/s` (`vn 0,19 m/s`, `19,2°`)** | **`vn 0,23–0,25 m/s`, `7,2°` parallel!** |

- **Compactheid:** bij `2 Bft` lukt een schone aanleg al vanaf **`11 m`** (`0` impacts, `0,26 m/s`, `417 m²`); bij `3 Bft` `16–19 m`; bij `4–5 Bft` `20–24 m`.
- **Roer 100% plat:** remt `0,06–0,14 m/s` sterker dan half roer.
- **Gewicht iets naar voren tijdens opdraaien:** verlaagt aankomstsnelheid op alle 3 windsterktes en draait `2–3°` sneller parallel (`r(earlyImp) = -0,34`).
- **Fok uit bak bij `105–115°`:** voorkomt doorschieten (`parErr 14,9°` vs `27,2°` bij `175°` op 2 Bft).

---

## 6. Man over Boord (`M14` — 105 simulaties)

- **Compactheid per startkoers & wind (`r(maxD) = +0,53`):**
  - **Ruime wind (`135°`):** `1,3–2,1 s` om af te vallen → **`2,5–3` bootlengtes (`14–17 m`)** (`3 Bft`: `OK`, `LOEF`, `1,98 m`, `0,35 m/s`, `324 m²`, `61,9 s`).
  - **Halve wind (`90°`):** **`2,5–3,5` bootlengtes** (`3 Bft`: `OK`, `LOEF`, `1,15 m`, `397 m²`, `65,2 s`).
  - **Aan de wind (`55°`):** **`3,5–4` bootlengtes** bij `3 Bft` (`OK`, `LOEF`, `2,20 m`, `0,28 m/s`), maar korter (**`2,5` lengtes**) bij `4–5 Bft` (`OK`, `LOEF`, `1,86 m`, `27,4 m`, `53,6 s`).
- **Fase 1 vol aan loef (`+90%`):** versnelt het afvallen met **`0,9 s`** (`4,1` vs `5,0 s`; `3,2` vs `4,1 s`) en bespaart `44 m²` oppervlak bij 4–5 Bft.
- **Sliplijn:** vlak/loef (`+75%`) + langsscheeps **midden** (`0%`, voorin kost `14 m` bij 4–5 Bft!) + pas vanaf **`~9 m`** echt killend remmen (`OK`, `LOEF`, `2,20 m`, `0,26 m/s`).

---

## 7. Basismodules (`129` simulaties: Boei-rondje, 3-boeien Driehoek, Achtje)

| Oefening | Grootste winstfactor | Grootste valkuil |
|---|---|---|
| **Boei-rondje (360°)** | Vlak houden (`7,5 m/s`: `1,54` vs `1,33 m/s`, `-5,5°` lee) + kordaat roer in golven (`61,8 s`, `1,77 m/s`) | Te losse zeilen (`-37%` vaart, `31,4°` lee) & voorin zitten (`-23%` vaart) |
| **3-boeien Driehoek** | Ruime boeironding (`7 m` vs `2,5 m`: `1,19` vs `0,74 m/s`, `+61%`!) + licht achterin & zwaard `35%` voor de wind bij `4–5 Bft` | Te losse zeilen op kruisrak (`0,37 m/s`, `41,8°–48,4°` lee) & aan lij hangen (`22,2°` vs `13,4°` lee) |
| **Achtje (2 boeien)** | Gewicht midden (`2–3 Bft`) / licht achterin (`4–5 Bft`) + actief schoten trimmen | Voorin zitten (`-40%` vaart, `16,4°` lee) & klapgijpen bij vlagen (`3×` zonder actief inhalen) |

---

## 8. Exacte Deelfase-Optima (`86` Gerichte Gap-Fill Runs — totaal `979` runs)

| Manoeuvre / Deelfase | 2 Bft (`3,0 m/s`) | 3 Bft (`5,0 m/s`) | 4–5 Bft (`7,5 m/s`) |
|---|---|---|---|
| **Overstag fijngrid** (100% OK) | `roer 68%`, `bak -24°`, **`tx 0,00`**, vlak (`+9,89 m`, `minU 0,57`, `lee 6,7°`) | `roer 58%`, `bak -18°`, **`tx 0,00`**, `hp0 +0,45` (`+11,41 m`, `minU 0,71`, `u8 0,90`) | `roer 68%`, `bak -18°`, **`tx -0,15`** (heel licht achterin!), `hp2 +0,35` (`+10,72 m`, `minU 0,65`, `u8 1,34`, `lee 11,0°`) |
| **Hogerwal remprofiel** | Vroeg vieren (`endC 0,15 m`) | Geleidelijk killen (`0,25→0,85→1,00`, `0,05 m`, `0` bots) | **`0,35→0,45→0,55`** (langer druk houden!: `0` bots, `endC 0,67 m`, `vEnd 0,28 m/s`; niet losgooien!) |
| **Lagerwal opdraai-venster** | **`5,0–7,0 m`**, fok `12–14 m` (`0` bots, `vn 0,11 m/s`, `4,7°` par.) | **`7,5–9,0 m`**, fok `15–16 m` (`vn 0,13–0,19 m/s`, `3,4°` par., `> 10,5 m` = scheef!) | **`8,5–9,0 m`**, fok `16 m`, `tx +0,45` (`vn 0,20 m/s`; `≥ 12,5 m` = `71°` scheef!) |
| **MOB compact & zacht** (125 s, 100% LOEF) | `2,5–3,5L`, rem **`10–13 m`** (`d 0,81 m`, `v 0,41 m/s`, `maxD 31,3 m`) | `3,5L`, rem **`13 m`** (`d 1,09 m`, `v 0,44 m/s`, `74 s`; `7 m` = te snel!) | `2,5–3,5L`, rem **`10–13 m`** (`v 0,30–0,46 m/s`, `51–57 s`, `maxD 27,7 m`) |

---

## 9. Causale Foutketens, Praktijkfouten & Scenario-Triage (`139` Counterfactual Runs — totaal **`1118`** runs)

Gebruikt door [`scripts/academy/root_cause_analyzer.gd`](../scripts/academy/root_cause_analyzer.gd) (max **3** feedbackpunten, altijd gesorteerd op hoogste verbeterwinst):

- **Triage-regel 1 — Harde botsing (`speed_only`):** ramt iemand met bv. **`7 km/u`** en **`3 m`** naast het mikpunt, dan geeft de engine **ALLEEN** feedback op de **snelheid en WAAROM** (bv. *te laat overstag → te ruime lijn*, *zeilen niet killend*, *grootzeil/fok nog op*, *opdraai verpest*), en **onderdrukt** alle locatie-/mikpunt-tips.
- **Triage-regel 2 — Alle 11 Praktijkfouten + Verborgen Fouten (`root_cause`):**
  - **Hogerwal (4 praktijkfouten + 6 verborgen):**
    1. *Verlijeren ná de overstag:* vol roer / lang bak / lij / bijsturen bij aanspringen → **`4,6–9,7 m` naast mikpunt**.
    2. *Verlijeren bij uitvaren van de lijn:* zeilen te vroeg helemaal los (onder kritische snelheid: `26°–34°` lee, **`3,1–12,2 m` tekort**), onrustig zigzag sturen (`22,3°` lee), aan lij hangen (`-1,0..3,7 m`).
    3. *Te vroeg overstag:* `2e overstag` nodig (`34,7°` lee, `6,8 m` fout) of `1 slag` te laag (`3,6–5,1 m` naast; `14,8 m` tekort bij 4–5 Bft).
    4. *Te laat overstag → te ruime lijn & hoge snelheid:* `slipTWA 62°–75°` → **`1,43–1,65 m/s` (`5–6 km/u`)**, 10× harder dan optimaal (`0,14 m/s`)!
    5. *Verborgen fouten:* doodvallen in overstag (`minU 0,28–0,34 m/s` → **`20–28 m` tekort!**), knijpen `< 37°` (`24°–51°` lee, `2,2–11,9 m` tekort), scheve zeilbalans (alleen grootzeil los = lijgierig tot `106°` & `1,07 m/s`; alleen fok los = loefgierig `25,9°` lee), fok te lang bak (`5,5 m` mis), abrupte opschieter (`79°` haaks).
  - **Lagerwal (3 praktijkfouten + 3 verborgen):**
    1. *Al uit de wind draaien tijdens grootzeil strijken:* `+3,0 m` opzij (`3 Bft`) tot **`64°` scheef** (`2 Bft`).
    2. *Niet boven het mikpunt beginnen:* werkt bijna **1-op-1** door (`±10 m` → `16–19 m` naast mikpunt!).
    3. *Opdraai verpesten:* te laat `3,2 m` (`0,99 m/s`, `89,7°`), te vroeg `13 m` (`37°–69°` teruggewaaid), half roer `45%` (`0,72–0,94 m/s`), te ver doordraaien (`25,5°` scheef bij `4–5 Bft`).
    4. *Verborgen fouten:* geen fok bak na grootzeil strijken (**`11,9 m` tekort, `90°` stuurloos!**), fok te vroeg gestreken bij `2 Bft` (`turnSpd 0,41 m/s`, geen roerwerking → `7,8 m` tekort), te dicht bij lagerwal beginnen (`10–13 m` → `1,32 m/s` aanloop).
  - **MOB (4 praktijkfouten + 2 verborgen):**
    1. *Niet snel genoeg afvallen (fase 1):* `5,4–7,6 s` → oppiksnelheid verdubbelt/verdrievoudigt naar **`0,93–1,14 m/s`**!
    2. *Te kort (`1,2L`) vs te ver (`6L`) voor de wind:* `1,2L` → krappe lijn `100° TWA` & **`0,96 m/s`**; `6L` → `43,7 m` lus, **`10,1–14,0 m` mis, `LIJ`**.
    3. *Fouten in dwarspeiling:* te laat voorbij dwarspeiling (`68°`) → `50 m` lus & **`1,45–1,79 m/s`**; te vroeg + knijpen → `23°–42°` lee & **`7–10 m` mis**.
    4. *Sliplijnfouten (= hogerwal):* verlijeren na overstag (`35°` lee, `9,8 m` mis, `LIJ`), zeilen te vroeg los (**`20,2–22,8 m` tekort!**), zwaard omhoog (`+9,75 m`, `#1` enkele fout!).
    5. *Verborgen fouten:* onbedoelde klapgijp in fase 1 (**`14,3 m` mis!**), oploeven met losse zeilen (`0,47 m/s` → bij `4–5 Bft` **`36,4 m` mis & `63 m` lus**!).

---

## 10. Watersport Academy (WSA) 6-Niveauschaal (incl. `EV-B` & `EV-C`)

Gebruikt door [`scripts/academy/arrival_scorer.gd`](../scripts/academy/arrival_scorer.gd) (gekalibreerd op de Watersportverbond / Scouting Nederland WSA-diploma's per 2026):

| Niveau | Code | Omschrijving | Oud CWO | Windbereik | Hogerwal mikpunt | Snelheids- & kwaliteitseis |
|---|---|---|---|---|---|---|
| **1** | **WSA 1** | Kielboot 1 (Instap) | Instap | t/m `3 Bft` | Ergens op steiger | Aankomen (iets hard oké; beter dan 3 m tekort) |
| **2** | **WSA 2** | Kielboot 2 (Basis) | CWO I | t/m `3–4 Bft` | **`±6,0 m`** (`12 m`) | `≤ 0,60 m/s` · hoekfout `≤ 25°` |
| **3** | **WSA 3** | Kielboot 3 (Wisselend) | CWO II | t/m `4 Bft` | **`±3,0 m`** (`6 m`) | `≤ 0,38 m/s` · hoekfout `≤ 15°` |
| **4** | **WSA 4** | Kielboot 4 (Gevorderd) | CWO III | t/m `6 Bft` | **`±1,5 m`** (`3 m`) | `≤ 0,26 m/s` · hoekfout `≤ 10°` · speling `≤ 0,45 m` |
| **5** | **EV-B** | Eigen Vaardigheid B (Instructeur / EZVW) | **CWO IV** | `7–25 kn` (`6 Bft`) | **`±0,8 m`** (`1,6 m`) | `≤ 0,18 m/s` · impact `≤ 0,15` · speling `≤ 0,25 m` · `1` strakke overstag, geen grote trace-fouten |
| **6** | **EV-C** | Eigen Vaardigheid C (Top / Opleider) | **CWO V** | Alle (`6–7 Bft`) | **`±0,4 m`** (`0,8 m`) | `≤ 0,12 m/s` · `0` botsingen · speling `≤ 0,15 m` · foutloze trace |
