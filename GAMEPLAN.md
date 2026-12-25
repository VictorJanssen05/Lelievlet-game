# Masterplan: Lelievlet Zeilgame — Racen, Leren & Multiplayer (Godot 4.8)

*Branch: `main` (vroeger `godot-port`) — Versie 1.0 (19 december 2026)*  
*Status: Levend werkplan. Werkpakketten worden hier stap voor stap afgevinkt (`[x]`) na afronding.*

---

## 1. Visie & Doelen

Deze Godot 4.8-game combineert **twee hoofd­doelen** op basis van één **super-accurate 6-DOF zeilphysics-kern** (3D Vortex Lattice Method + tweeweg FSI-zeildoek + exacte 3D romp-hydrostatica + Gerstner-golven):

1. **Competitief Racen tegen elkaar met lelievletten**
   - Eerlijke 1-op-1 vlet-tegen-vlet races op de Kralingse Plas en extra vaargebieden, waarbij elke boot op exact dezelfde natuurkunde vaart (geen "arcade-snelheidsboosts" — puur trim, koers, vlagen en tactiek).
   - **Live Multiplayer**: tegelijk tegen elkaar racen (zowel op lokaal netwerk in het clubhuis als online via kamercodes).
   - **Asynchroon Racen (één voor één inloggen)**: spelers loggen met hun eigen profiel in (op een gedeelde scouting-laptop of thuis), zetten tijden neer op het **gedeelde scorebord** per parkoers, en racen live tegen de **Ghost-vlet van de allersnelste tijd** om het record te breken.
2. **Interactief Lesmateriaal voor kinderen (Waterscouting / CWO 1–3)**
   - **Losse Manoeuvre-Uitlegmodule ("Manoeuvre-Lab")**: alle zeilmanoeuvres afzonderlijk kunnen bekijken, pauzeren, vertragen (*slow-motion*), draaien en zelf nadoen — ideaal voor leiding op een groot scherm tijdens theorieles én voor kinderen thuis.
   - **Parkoertjes in oplopende moeilijkheidsgraad**: van eerste koersen tot **hoger wal & lager wal aanleggen**, **nauw vaarwater**, **stromend water** en **BPR-voorrangsregels met ander vaarverkeer**.

### Kernprincipes (niet onderhandelbaar)

- **Echte physics blijft heilig**: de 6-DOF kern (`sail_vlm.gd`, `sail_cloth.gd`, `hull_hydrostatics.gd`, `boat_physics.gd`, `env_state.gd`) is de waarheid. Beginners krijgen *hulpmiddelen* (optionele auto-trim, visuele pijlen, slow-motion, koershulp), nooit kapotte natuurkunde. Alle 43+ asserts in `tests/test_sail.gd` blijven altijd groen.
- **Kleine, onafhankelijke bouwstenen**: het hele plan is opgeknipt in **8 fases met 30 kleine werkpakketten (`WP-1.1` t/m `WP-8.4`)**. Elk werkpakket past in één korte werksessie en is los te testen, zodat meerdere mensen tegelijk kunnen bouwen zonder elkaar in de weg te zitten.
- **Nederlands & Scouting-echt**: duidelijke, kindvriendelijke taal (CWO / Waterscouting-termen zoals *oploeven*, *afvallen*, *overstag*, *klapgijp*, *hoger/lager wal*, *verlijeren*, *fok bak*, *hozen*).

---

## 2. Huidige Basis & Doelarchitectuur

### 2.1 Wat er al in `godot-port` staat (het fundament)

| Onderdeel | Bestaande bestanden | Wat werkt al |
|---|---|---|
| **Aerodynamica & Doek** | `scripts/physics/sail_vlm.gd`, `sail_cloth.gd` | 32-paneels 3D VLM, Arvel Gentry spleetwerking, Kirchhoff-overtrek, Verlet+PBD klapperend zeildoek, klapgijp-impuls, giek-in-water, wolletjes (telltales), Biot-Savart stroomlijnen. |
| **Romp & Stabiliteit** | `scripts/physics/hull_hydrostatics.gd`, `scripts/core/boat_physics.gd` | 102-driehoek waterlijn-geclipte hydrostatica, `KB/KG/BM/GM_T/GZ`, vollopen + `FSC` + hozen (`L`), 2–4 scouts (uitzitten + voor/achter trim), ITTC-57 + Delft Froude + ondiep water + roerventilatie + Munk-moment. |
| **Omgeving & Water** | `scripts/core/env_state.gd`, `lake_data.gd`, `scripts/render/water_system.gd`, `shaders/water.gdshader` | 8 Gerstner-golven met 3D orbitaalsnelheden, vlagen, windschaduw/fetch uit `plas.json`, 512×512 `land_sdf`, AAA water-shader met realtime planaire reflecties. |
| **Wereld & Visuals** | `scripts/world/world_builder.gd`, `scripts/world/{stad,sluis}.gd`, `tools/kaart/`, `scripts/render/boat_builder.gd`, `spray_and_streaks.gd`, `shaders/*` | Echte Kralingse Plas uit OpenStreetMap (scherpe oevers, havens, vaargeul + sluis Kralingseverlaat), Maasgroep 18 aan het Langepad, molens op de Plaszoom, gebouwen + skyline uit 3D Rotterdam / 3D BAG, AAA golden-hour belichting, PBR lelievlet, 3D drukkaart (`P`), 3D stroomlijnen (`O`). |
| **UI, Audio & Tests** | `scripts/ui/hud_controller.gd`, `compass_view.gd`, `minimap_view.gd`, `physics_graphs.gd`, `scripts/audio/sailing_audio.gd`, `tests/test_sail.gd` | Glass-HUD, kompas, minikaart, live 3-chart dashboard (`G`), procedurele wind-/water-audio, 43/43 headless physics-tests. |

### 2.2 Nieuwe modulaire architectuur (uitbreiding op `godot-port`)

Om `scripts/main.gd` niet te laten ontploffen splitsen we nieuwe game-onderdelen op in heldere mappen:

```text
data/
  courses/                      # JSON per parkoers (Tier 1..5 + wedstrijdbanen)
  manoeuvres/                   # JSON per losse manoeuvre voor Manoeuvre-Lab
scripts/
  core/
    env_state.gd                # + water_current(x, z, t) + fleet_wind-hook
    boat_physics.gd             # + relatieve watersnelheid (stroming) + botsing-events
    game_state.gd               # Autoload: actief profiel, huidige modus, settings
    save_store.gd               # Lokale JSON/SQLite opslag + sync-wachtrij
  gameplay/
    course_loader.gd            # Laadt data/courses/*.json → bouwt boeien, zones, verkeer
    course_runner.gd            # Beheert start, poortjes, timer, strafseconden, finish
    manoeuvre_detector.gd       # Herkent live: overstag, gijp, klapgijp, oploeven, bijliggen, MOB, aanleggen
    dock_checker.gd             # Beoordeelt hoger-wal / lager-wal aanleggen (snelheid, hoek, botskracht)
    bpr_referee.gd              # BPR-scheidsrechter (Art. 1.04, 6.02, 6.03, 6.09, 6.17) + kindvriendelijke uitleg
    race_manager.gd             # Wedstrijdstart (aftellen, startlijn, OCS), boeironding, live ranglijst
    scoring.gd                  # 1–3 sterren, nettotijd, feedback-debriefing
  academy/
    manoeuvre_lab.gd            # Losse instructiemodule: tijdlijn, pauze, slow-motion, camera's
    demo_autopilot.gd           # Bestuurt de demo-boot natuurgetrouw voor de uitleg-stappen
    explain_overlays.gd         # 3D krachtpijlen (wind, schijnbare wind, lift, drift, roer, zwaard)
    instructor_coach.gd         # Live kindvriendelijke tips tijdens "Nu jij!"-oefening
  ai/
    fleet_wind.gd               # Vuile wind & lijboeg-lift rond andere boten (Arvel Gentry)
    ai_helm.gd                  # AI-stuurman op echte BoatPhysics (kruisen, laylines, racen)
    bpr_vessel.gd               # BPR-verkeersboten (vlet, motorsloep, roeiboot, groot schip ≥20m)
    traffic_manager.gd          # Spawnt en bestuurt BPR-verkeerspatronen per parkoers
  world/
    current_field.gd            # 2D stromingsveld (rivier, geul, keerwater) + visuele stroomstrepen
    canal_builder.gd            # Procedurele nauwe vaarwater-oevers, kribben, steigers, zwemlijnen
    course_props.gd             # 3D wedstrijdboeien, poortjes, aanlegzones, startschip, MOB-pop
  accounts/
    account_manager.gd          # Eén-voor-één inloggen, profielwisselaar, eigen bootstijl/zeilnummer
    leaderboard_client.gd       # Lokaal + online gedeeld scorebord per parkoers & windklasse
    ghost_recorder.gd           # Neemt vaartraject op (10 Hz keyframes, compact ~45 KB)
    ghost_player.gd             # Speelt #1-record (of PR) af als transparante 3D Ghost-vlet + live delta
  net/
    multiplayer_manager.gd      # Godot 4 ENet (LAN) + WebSocket (online kamers met kamercode)
    boat_sync.gd                # 20 Hz state-sync + vloeiende interpolatie, gedeelde wind-seed
    lobby_ui.gd                 # Wachtkamer: kamercode, baan/wind kiezen, spelerslijst, klaar-knop
  ui/
    main_menu.gd                # Hoofdmenu: Manoeuvre-Lab | Parkoertjes | Racen & Multiplayer | Profiel & Scorebord
    course_select_ui.gd         # Level-overzicht (Tier 1..5), sterren, snelste tijd + Ghost-keuze
    debrief_ui.gd               # Eindscherm: tijd, sterren, BPR/manoeuvre-tips, nieuw record-melding
    profile_ui.gd               # Snel wisselen van gebruiker / nieuw scouting-account aanmaken
```

```mermaid
flowchart TD
    Menu["Hoofdmenu & Profiel-login"] --> Lab["Manoeuvre-Lab (Losse Uitlegmodule)"]
    Menu --> Courses["Parkoertjes (Tier 1 t/m 5)"]
    Menu --> Race["Live Multiplayer & Tijdritten"]

    Lab --> Physics["6-DOF Physics Kern (BoatPhysics + VLM + Cloth + Hydro)"]
    Courses --> Physics
    Race --> Physics

    Physics --> Env["EnvState (Wind, Vlagen, Golven, Stroming, Vlootwind)"]
    Courses --> BPR["BPRReferee & Verkeersboten"]
    Courses --> Dock["DockChecker (Hoger/Lager Wal)"]
    Courses --> Ghost["GhostPlayer (#1 Snelste Tijd)"]
    Race --> Ghost
    Race --> Net["MultiplayerManager (LAN / Online)"]

    Courses --> Board["Gedeeld Scorebord & Profielopslag"]
    Race --> Board
    Board --> Ghost
```

---

## 3. Losse Module: Manoeuvre-Uitleg ("Manoeuvre-Lab")

### 3.1 Gebruikssituaties (Klassikaal én Zelfstandig)

De manoeuvre-module is volledig **los** te starten vanuit het hoofdmenu en heeft twee standen:

1. **Instructeur- / Uitlegstand (ideaal voor op een scherm/beamer met een groep kinderen)**
   - De boot vaart de gekozen manoeuvre **echt op de 6-DOF physics** (via `demo_autopilot.gd` of vooraf opgenomen physics-opname op exact dezelfde wind), met een duidelijke **4-stappen tijdlijn**:
     1. *Situatie & Wind* (waar komt de wind vandaan, hoe staan de zeilen?)
     2. *Voorbereiding & Commando's* (kijken of het vrij is, *"Klaar om te wenden?"*, bemanning klaar)
     3. *Uitvoering* (exacte roerbeweging, schoten vieren/aanhalen, fok overzetten/bak houden, bemanning verzitten)
     4. *Afronding & Veelgemaakte fouten* (koers opvangen, trimmen, wat gaat er vaak mis?)
   - **Afspeelbalk**: `Afspelen / Pauze` (`Spatie`), `Stap terug / Stap vooruit`, **`Slow-motion` (`0.25×` / `0.5×` / `1.0×`)**, en `Herstart`.
   - **Camera-knoppen voor uitleg**:
     - *Tactiekbord-camera (recht van boven)* — perfect om windrichting, koershoeken en bochten uit te leggen.
     - *Stuurman-camera (aan boord)* — laat precies zien wat je op de boot ziet (wolletjes, voorlijk, roer).
     - *Vrije 3D-camera* — ronddraaien terwijl de boot op pauze staat!
   - **Aanzetbare 3D-uitleglagen (`explain_overlays.gd`)**:
     - Blauwe pijl: **Ware wind** | Cyaan pijl: **Schijnbare wind**
     - Groene/rode pijlen: **Zeil-stuwkracht & zijkracht**, **Zwaard-dwarskracht**, **Roerkracht**, **Drifthoek (verlijeren)**
     - Koppeling met bestaande knoppen: **3D Drukkaart (`P`)** en **3D Biot-Savart spleet-stroomlijnen (`O`)**
     - **Live Bediening-indicator op het scherm**: laat visueel een helmstok, groot-/fokkeschoot en zittende scouts zien die in realtime meebewegen met wat de uitlegboot doet.
   - **"Wat gebeurt er als…?"-knoppen** (direct live demonstreren!):
     - *"Zwaard omhoog bij aan de wind"* → kinderen zien de boot direct zijwaarts wegdriften (verlijeren).
     - *"Fok te strak"* → 3D stroomlijnen en grootzeil laten zien dat het grootzeil achter de mast invalt (*bakt*).
     - *"Grootschoot niet vieren bij gijpen"* → zichtbare en voelbare **klapgijp** (hoge helling, giek slaat hard om).
     - *"Bemanning blijft aan lij zitten"* → boot helt gevaarlijk ver door en begint water te scheppen.
2. **"Nu jij!"-Oefenstand (voor kinderen zelf)**
   - Eén klik zet de speler op exact dezelfde startpositie en wind neer.
   - Een rustige checklist aan de zijkant vinkt live af wat goed gaat (bijv. *"1. Oploeven door de wind ✓ → 2. Fok pas overzetten na het door-de-wind gaan ✓ → 3. Nieuwe koers opvangen ✓"*).
   - `InstructorCoach` geeft korte, vriendelijke tips in kindertaal (bijv. *"Je voorlijk wappert — trek je grootschoot iets aan!"* of *"Je stuurt te hard, het roer remt nu af!"*).
   - Na 3 geslaagde pogingen krijgt de speler de manoeuvre-badge!

### 3.2 Volledige Catalogus van Losse Manoeuvres (16 modules)

| # | Categorie | Manoeuvre | Kernuitleg & Physics-focus | "Nu jij!"-succescriterium |
|---|---|---|---|---|
| M01 | Basis | **De Lelievlet verkennen** | Klikbare 3D-tour: romp, mast, giek, gaffel, grootzeil, fok, schoten, midzwaard, helmstok, doften. | Quiz: wijs 5 onderdelen aan. |
| M02 | Basis | **Wind & Schijnbare Wind** | Windvaan, waterrimpels, vlagen, verschil ware vs. schijnbare wind bij snelheid. | Draai de boot en wijs ware & schijnbare wind aan. |
| M03 | Basis | **De 5 Zeilkoersen** | In de wind (dode hoek), aan de wind, halve wind, ruime wind, voor de wind. | Zeil 5 s stabiel op elke koers met juiste schootstand. |
| M04 | Basis | **Oploeven & Afvallen** | Helmstok naar lij = oploeven, naar loef = afvallen; zeilen meebewegen. | Wissel soepel tussen aan de wind en ruime wind. |
| M05 | Basis | **Zeiltrim, Wolletjes & Spleetwerking** | Klapperen vs. aanliggend vs. overtrokken (Kirchhoff), samenwerking fok + grootzeil (Gentry-spleet). | Houd wolletjes 10 s aan beide kanten groen. |
| M06 | Wenden | **Overstag gaan** | Snelheid opbouwen, *"Klaar om te wenden? Ree!"*, rustig roer, fok bak bij weinig vaart, opvangen. | Door de wind zonder stil te vallen (snelheid > 1,0 kn). |
| M07 | Wenden | **Gecontroleerd Gijpen** | Ruim naar voor de wind, grootschoot inhalen, roer rustig, giek gecontroleerd over, weer vieren (vs. **klapgijp**!). | Gijp voltooien met lage giek-impact (`gybe_roll_Nm` onder drempel). |
| M08 | Wenden | **Opkruisen (Kruisen naar bovenwinds)** | Waarom je niet recht tegen de wind in kunt; slagen maken en laylines herkennen. | Bereik de loefboei met maximaal 3 keer overstag. |
| M09 | Wenden | **Opstoppen / In de wind schieten** | Vaart eruit halen door in de wind te draaien, schoten los, uitglij-afstand inschatten. | Kom binnen het doelvak tot stilstand (< 0,3 m/s). |
| M10 | Wenden | **Bijliggen (Even pauzeren op het water)** | Fok bak zetten, grootschoot los, roer aan lij/tegen → boot blijft rustig drijven. | Lig 8 s stabiel bij met snelheid < 0,6 kn. |
| M11 | Wal | **Aanleggen aan Hoger Wal (Loefwal)** | Onder een hoek aan komen varen, op tijd oploeven, in de wind uitschieten naast de steiger. | Stop binnen aanlegzone, snelheid < 0,4 m/s, zachte touch. |
| M12 | Wal | **Aanleggen aan Lager Wal (Lijwal)** | Gevaar van wind in de rug! Op tijd snelheid eruit, zeilen helemaal los / eventueel vroegtijdig opstoppen of gecontroleerd op de wind laten afdrijven zonder harde klap. | Kom binnen aanlegzone aan zonder botsing boven drempel. |
| M13 | Wal | **Afvaren (Hoger & Lager Wal)** | Bij hoger wal rustig afvallen; bij lager wal ruimte maken, fok bak / eerst wegduwen en boeg vrij sturen. | Kom 20 m vrij van de steiger zonder de wal te raken. |
| M14 | Veiligheid | **Man-Over-Boord (MOB)** | Snel reageren, uit het oog verliezen voorkomen, acht-manoeuvre / halve wind → opstoppen aan loef/lij op lage snelheid naast de pop. | Raak de MOB-ophaalzone aan met snelheid < 0,5 m/s. |
| M15 | Veiligheid | **Helling, Vollopen & Hozen** | Uitzitten op het dolboord, schoot vieren in een vlaag, vrije-vloeistofeffect (`FSC`), en hozen (`L`). | Doorsta een harde 5 Bft vlaag zonder om te slaan en hoos leeg. |
| M16 | Verkeer | **BPR-Voorrangsregels in 3D** | Stuurboordwal, Klein voor Groot, Motor/Spier/Zeil, Zeil over bakboord vs. stuurboord, Loef voor Lij, Oplopen. | Los 5 interactieve 3D-kruisingen foutloos op. |

### 3.3 Datagedreven formaat (`data/manoeuvres/*.json`)

Elke manoeuvre is één JSON-bestand met:
- `id`, `titel`, `categorie`, `moeilijkheid` (`1..3`), `korte_uitleg`
- `start_setup`: `{wind_speed, wind_from, current, boat_pos, boat_yaw, boat_speed, sail_trim, props[]}`
- `stappen[]`: lijst van `{t_start, t_end, titel, tekst, camera_preset, overlays[], controls_hint, demo_actions[]}`
- `experimenten[]`: lijst van `"Wat gebeurt er als..."` presets met tijdelijke physics/trim-overrides
- `oefen_criteria`: voorwaarden voor `ManoeuvreDetector` in de *"Nu jij!"*-stand.

---

## 4. Parkoertjes & Level-Campagne (Oplopende Moeilijkheid)

Alle parkoertjes worden gedefinieerd als losse JSON-bestanden in `data/courses/` en geladen door `course_loader.gd`. Spelers kunnen de campagne stap voor stap doorlopen (1–3 sterren per parkoers), maar er is ook een **"Instructeur-ontgrendeling"** zodat leiding elk gewenst parkoers direct kan openen.

### 4.1 Herbruikbare Parkoers-Bouwblokken

1. **Poortjes & Boeien (`course_props.gd`)**:
   - Groene/rode poortjes met richtingpijl en zachte 3D-lichtkolom voor het *volgende* poortje.
   - Enkele rondingsboeien (linksom / rechtsom ronden met duidelijke pijl op het water).
   - **Strafregel**: boei raken = `+5 s` tijdstraf (configureerbaar per level).
2. **Aanlegzones (`dock_checker.gd`)**:
   - Gemarkeerd vak naast een steiger of wal, gekleurd op basis van actuele snelheid (rood = te hard, geel = bijna goed, groen = veilig aanleggen).
   - Meet: **naderingssnelheid** (< 0,4 m/s voor 3 sterren), **hoek t.o.v. de steiger**, **botsimpuls** (geen harde klap!), en of de boot **3 seconden stabiel** in het vak blijft liggen.
3. **Nauw Vaarwater (`canal_builder.gd` + `lake_data.gd`)**:
   - Extra vaarwater-corridors (geul, rietkragen, houten beschoeiing, kribben, smalle brugdoorvaart) die dynamisch op de `land_sdf` / ondieptekaart worden gelegd, inclusief realistische windschaduw van de hoge oevers/bomen!
   - Ondiepe randen: raak je met het midzwaard omlaag de ondiepe oeverrand, dan hoor je geschraap en remt de boot af (zwaard iets ophalen helpt!).
4. **Stromend Water (`current_field.gd` + `env_state.gd`)**:
   - **Natuurkundige implementatie (cruciaal voor realisme!)**:
     - Nieuwe functie `EnvState.water_current(x: float, z: float, t: float) -> Vector2` (m/s stroomvector in wereldcoördinaten `(vx, vz)`).
     - Ondersteunt: constante rivierstroom, **parabolisch stroomprofiel** (harder in het midden van de geul, zwakker bij de oevers!), en **keerwater** achter kribben/steigers.
     - In `BoatPhysics`: alle hydrodynamische berekeningen (rompweerstand, dwarsstroom, midzwaard, roer, Munk-moment) gebruiken de **snelheid door het water**:
       `v_door_water = v_over_grond - v_stroom(x, z, t)`
     - Wind (`v_schijnbaar`) en positie-integratie (`pos += v_over_grond * dt`) blijven in **wereldcoördinaten**!
     - **Gevolg — 100% authentiek zeilgedrag**:
       - Bij dwarsstroom zie je direct het verschil tussen **voorliggende koers** (boeg) en **grondkoers** (spoor op de minikaart / water).
       - **Lee-bow effect** werkt automatisch: stroom schuin van voren aan de lijzijde duwt de boot hoger op de wind!
       - **Stroomvisualisatie**: subtiele stromingsstrepen in `water.gdshader`, drijvende belletjes/blaadjes, schuin trekkende boeien met stroomzog, en optionele stroompijlen op de minikaart.
5. **BPR-Regels & AI-Vaarverkeer (`bpr_referee.gd` + `bpr_vessel.gd` + `traffic_manager.gd`)**:
   - **4 typen AI-schepen** met herkenbare 3D-modellen en vaste of reactieve routes:
     - **Kleine Zeilvlet** (ander zeilnummer; duidelijke giek/zeilstand aan bakboord of stuurboord!)
     - **Klein Motorschip** (motorsloep / buitenboordboot met hekgolf)
     - **Spierkrachtschip** (roeiboot / kano)
     - **Groot Schip (≥ 20 m)** (beroepsvaart / rondvaartboot / sleepboot — onmiskenbaar groot, zwaar geluidssignaal)
   - **Exacte BPR-hiërarchie in `bpr_referee.gd`** (getest tegen CWO & Binnenvaartpolitiereglement):
     1. **Goed zeemanschap (Art. 1.04)**: een botsing is *altijd* fout — ook als je eigenlijk voorrang had!
     2. **Stuurboordwal (Art. 6.03 / 6.17 lid 1)**: in nauw vaarwater rechts houden; een klein schip dat de stuurboordwal volgt heeft voorrang op een kruisend klein schip.
     3. **Klein wijkt voor Groot (Art. 6.02)**: jouw lelievlet (< 20 m) wijkt **altijd** voor grote schepen (≥ 20 m).
     4. **Kleine schepen onderling (Art. 6.17 lid 3–4)**: **Motor** wijkt voor **Spierkracht** en **Zeil**; **Spierkracht** wijkt voor **Zeil** (ezelsbruggetje: *Zeil → Spier → Motor*).
     5. **Zeil vs. Zeil (Art. 6.17 lid 5)**:
        - *Verschillende boeg*: **zeil over bakboord** (wind van stuurboord) heeft **voorrang** op **zeil over stuurboord** (wind van bakboord).
        - *Dezelfde boeg*: **loef wijkt voor lij**.
     6. **Oplopen / Inhalen (Art. 6.09)**: het oplopende schip wijkt altijd uit voor het opgelopene (ook als jij zeilt en een langzame motorboot inhaalt!).
   - **Hoe de scheidsrechter beoordeelt (CPA — Closest Point of Approach)**:
     - Berekent continu voor elke nabije boot of er gevaar voor aanvaring bestaat (`CPA < 14 m` binnen `18 s`).
     - Bepaalt via de BPR-boom wie **wijkschip** en wie **koershoudend schip** is.
     - **Leer-modus (Tier 5 instap)**: toont op verzoek een subtiele groene ("Jij hebt voorrang — houd koers!") of oranje ("Jij moet wijken — stuur tijdig achterlangs!") indicator met de korte regelnaam.
     - **Examen-/Racemodus**: geen hints vooraf, maar bij een overtreding (te dicht voorlangs snijden of botsing) verschijnt een heldere **BPR-uitlegkaart** (bv. *"Overtreding BPR Art. 6.17: Jouw zeil stond over stuurboord (wind van bakboord), dus de andere vlet had voorrang. Stuur de volgende keer ruim achterlangs!"*) + tijdstraf/ster-aftrek.
     - Een correcte, ruime uitwijkmanoeuvre achterlangs wordt beloond met een groene bevestiging (*"Netjes uitgeweken — BPR ✓"*).

### 4.2 Volledige Level-Campagne (5 Moeilijkheidstiers, 19 Parkoertjes)

| Tier | ID | Parkoersnaam | Omstandigheden | Leerdoel & Uitdaging |
|---|---|---|---|---|
| **Tier 1: Basis (CWO 1)** | `T1-01` | *Eerste Rak over de Plas* | 3 Bft, vlak water, brede poortjes | Sturen, koers houden en halve wind zeilen. |
| | `T1-02` | *Oploeven & Afvallen Slalom* | 3 Bft, afwisselende poortjes | Schoten meebewegen met de koers; wolletjes groen houden. |
| | `T1-03` | *Opkruisen naar de Loefboei* | 3–4 Bft, bovenwindse boei | Eerste keer opkruisen met nette overstag-wendingen. |
| | `T1-04` | *Veilig Gijpen & Finish* | 3–4 Bft, voor-de-wind rak | Gecontroleerd gijpen rond de lijboei zonder klapgijp. |
| **Tier 2: Aanleggen & Precisie** | `T2-01` | *Aanleggen aan Hoger Wal* | 3 Bft, steiger Maasgroep 18 (wind vanaf de wal) | Op tijd oploeven, uitschieten en zacht naast de steiger stoppen. |
| | `T2-02` | *Aanleggen aan Lager Wal* | 3 Bft, wind **richting** de steiger | De klassieke uitdaging: tijdig vaart eruit, grootzeil los / gecontroleerd afdrijven zonder harde botsing! |
| | `T2-03` | *Afvaren vanaf Lager Wal* | 3–4 Bft, starten tegen de lijwal | Fok bak / ruimte maken en vrij zeilen zonder terug op de wal te waaien. |
| | `T2-04` | *Man-Over-Boord Reddingsactie* | 4 Bft, open plas | Terugkeren naar de drijvende MOB-pop en met < 0,5 m/s langszij stilvallen. |
| **Tier 3: Nauw Vaarwater** | `T3-01` | *De Smalle Vaargeul* | 3–4 Bft, 22 m breed kanaal, halve wind | Strak sturen tussen ondiepe rietkragen + windschaduw-vlagen opvangen. |
| | `T3-02` | *Korte Slagen (Opkruisen in Nauw Vaarwater)* | 4 Bft recht tegen de geul in (26 m breed) | Timing van korte slagen, vaart houden in de wending, niet vastlopen op de kant. |
| | `T3-03` | *Steigerlabyrint & Havenuitgang* | 3–4 Bft, luwte tussen clubhuis & steigers | Omgaan met plotselinge luwte en vlagen tussen obstakels, eindigend met aanleggen. |
| **Tier 4: Stromend Water** | `T4-01` | *De Stromende Rivier Oversteken* | 3–4 Bft + 0,8 m/s dwarsstroom | Leren "opsturen" (hoger richten dan het poortje) om dwarsstroom te compenseren. |
| | `T4-02` | *Stroom Mee, Stroom Tegen (Lee-Bow)* | 4 Bft + 1,0 m/s parabolische rivierstroom | Opkruisen met stroom: gebruik de zwakkere oeverstroom tegen de stroom in en pak het midden mee! |
| | `T4-03` | *Aanleggen op Stromend Water* | 3 Bft + 0,7 m/s stroom langs de steiger | Altijd **tegen de stroom in** aanleggen (gecombineerd met hoger/lager wal!). |
| | `T4-04` | *De Stromende Geul & Kribben* | 4 Bft + 1,1 m/s stroom + keerwater achter kribben | Combinatie van nauw vaarwater, kribben en stroomversnelling. |
| **Tier 5: BPR & Druk Vaarwater** | `T5-01` | *Bakboord vs. Stuurboord* | 3–4 Bft, 4 kruisende AI-vletten | Herkennen wie zeil over bakboord/stuurboord heeft; op tijd achterlangs sturen. |
| | `T5-02` | *Loef wijkt voor Lij & Inhalen* | 4 Bft, parallelle vletten + trage sloep | Loef/lij toepassen en netjes vrij blijven als oploper (Art. 6.09). |
| | `T5-03` | *Drukke Vaargeul (Motor & Groot Schip)* | 4 Bft, nauwe geul + rondvaartboot (≥20 m) + sloepen + roeiers | Stuurboordwal houden + altijd wijken voor groot schip + koers houden t.o.v. motorboten. |
| | `T5-04` | *Eindexamen: Zondagmiddag op de Plas* | 4–5 Bft vlagen + lichte stroom + gemengd BPR-verkeer + lager-wal finish | Alles-in-één meesterproef! |

---

## 5. Profielen (Eén-voor-één Inloggen), Gedeeld Scorebord & Allersnelste-Tijd Ghost

### 5.1 Eén-voor-één Inloggen & Scouting-Profielen (`scripts/accounts/account_manager.gd`)

Het spel moet soepel werken in **twee praktijksituaties**:
- **Clubhuis-modus (één gedeelde laptop)**: kinderen loggen snel één voor één in en uit (via een overzichtelijk profielscherm met naam + korte 4-cijferige PIN, zonder ingewikkeld e-mailgedoe).
- **Thuis / Eigen laptop**: eigen account gekoppeld aan de centrale server, zodat tijden thuis én op de scouting op hetzelfde scorebord verschijnen.

**Wat zit er in een spelersprofiel?**
- `player_id` (UUID), `display_name` (bijv. *"Casper"*), `geboortejaar` (of actuele leeftijd), **`speltak`** (bijv. *Dolfijnen/Welpen*, *Zeeverkenners*, *Wilde Vaart*, *Loodsen/Stam*, *Leiding/Gast* — vrij configureerbaar per groep), optionele `groep` (bijv. *"Maasgroep 18"*), en `pin_hash` (of wachtwoordhash bij online account).
- Bootpersonalisatie: **zeilnummer** (bijv. `95`, `412`), **rompkleur/accent** en **standaard bemanning** (2–4 scouts).
- Voortgang: behaalde manoeuvre-badges, sterren per parkoers (Tier 1–5), en persoonlijke records (PR's).
- **Offline-first ontwerp**: als er geen internet is (bijv. op zomerkamp), wordt alles lokaal opgeslagen (`user://profiles.json` + `user://scores.json` + `user://ghosts/*.vghost`) en automatisch gesynchroniseerd zodra er weer verbinding is.

### 5.2 Gedeeld Scorebord, Speltakken & Leeftijdsklassementen (`scripts/accounts/leaderboard_client.gd`)

Omdat er bij de scouting **meerdere speltakken en veel verschillende leeftijden** meespelen, moet ieder kind eerlijk kunnen strijden tegen leeftijdsgenoten én kunnen zien hoe hoog het staat in de hele groep. Daarom krijgt elk parkoers (en elke wedstrijdbaan) een **gelaagd klassementssysteem**:

1. **Het Grote Algemene Klassement (*Alle leeftijden*)**:
   - Alle spelers door elkaar op één groot groepsscorebord — hier staat het absolute **#1 Baanrecord** van de hele vereniging.
2. **Speltak-Subklassementen**:
   - Eigen ranglijst per speltak (standaard Waterscouting-indeling, aanpasbaar in `data/speltakken.json`):
     - **Dolfijnen / Welpen** (ca. 7–11 jaar)
     - **Zeeverkenners / Scouts** (ca. 11–15 jaar)
     - **Wilde Vaart / Explorers** (ca. 15–18 jaar)
     - **Loodsen / Stam** (ca. 18–21 jaar)
     - **Leiding / Staf & Gasten** (21+ / instructeurs)
3. **Leeftijds-Subklassementen**:
   - Aparte ranglijst **per exacte leeftijd** (bijv. *10 jaar*, *11 jaar*, *12 jaar*, ...) én **per leeftijdsbracket** (bijv. *t/m 9 jr*, *10–11 jr*, *12–13 jr*, *14–15 jr*, *16–17 jr*, *18+ jr*), automatisch berekend uit `geboortejaar` (of actuele leeftijd op het moment van varen).
   - Zo kan een 11-jarige eerlijk strijden om **#1 bij de 11-jarigen** en **#1 bij de Zeeverkenners**, zonder ontmoedigd te raken door tijden van 17-jarigen of ervaren leiding!
4. **Speltak-Beker (optioneel totaaloverzicht)**:
   - Overkoepelend klassement over alle parkoertjes heen (gemiddelde of top-3 tijden/sterren per speltak) voor gezonde groepscompetitie op kamp of clubavonden.

- **Filterbaar op windklasse** (`3 Bft` / `4 Bft` / `5 Bft` — of *Parkoers-standaardwind* zodat iedereen onder 100% identieke condities strijdt!).
  - *Belangrijk voor eerlijkheid*: elk officieel scorebord-parkoers heeft een vaste `wind_seed`, `wind_speed` en `wind_from`, zodat elke speler precies dezelfde vlagen krijgt!
- **Opgeslagen per run**:
  - `player_id`, `display_name`, `speltak`, `age_at_run` (leeftijd bij het zetten van de tijd), `sail_number`
  - `raw_time_s`, `penalty_s` (boei/BPR), `total_time_s`
  - `stars` (`1..3`), `max_speed_kn`, `tacks_count`, `physics_version` (voorkomt oneerlijke vergelijking na physics-updates!)
  - `ghost_id` (verwijzing naar de opgeslagen vaartraject-opname!)
  - `created_at`
- **Speler-ervaring**: direct na de finish zie je jouw rang in **beide** werelden tegelijk — bijv.:
  - *Algemeen: **#7 van 34** (nog 4,1 s achter het grote record)*
  - *Jouw leeftijd (12 jaar): **#2 van 9** (nog 0,6 s achter #1 — bijna de snelste!)*
  - *Jouw speltak (Zeeverkenners): **#3 van 16***
  Met 1-klik knoppen om direct opnieuw te varen tegen de **#1 van jouw leeftijd/speltak** óf tegen het **#1 Algemene Record**.

### 5.3 Allersnelste-Tijd Ghost-Boot (`ghost_recorder.gd` & `ghost_player.gd`)

De **snelste tijd van het parkoers** (algemeen én per leeftijd/speltak!) vaart letterlijk als half-transparante **Ghost-vlet** met je mee op het water!

- **Opname (`GhostRecorder`)**:
  - Neemt tijdens een parkoers/race met **10 Hz** compacte frames op:
    `[t, pos.x, pos.y, pos.z, yaw, pitch, phi, boom_angle, jib_angle, rudder, board_down, crew_z]`
  - Een rit van 3 minuten = `1800 frames × 12 floats (16-bit quantized)` ≈ **43 KB** (met gzip/zstd slechts **~15 KB**!) — razendsnel op te slaan in de database en te downloaden.
- **Weergave (`GhostPlayer`)**:
  - Gebruikt de bestaande `BoatBuilder` met een speciale **Ghost-shader** (gouden Fresnel-gloed voor `#1 Algemeen`, cyaan/zilver voor `#1 Eigen leeftijd/speltak`, zonder botsingen!).
  - Zwevend 3D-label boven de mast: bijv. **`★ #1 Algemeen: Victor — 01:42.3`** of **`★ #1 (12 jr): Lotte — 01:48.7`**.
  - **Live Delta-teller op de HUD**: vergelijkt jouw afstand/voortgang langs het parkoers met de gekozen Ghost op hetzelfde punt (`-1.2 s` groen = je ligt voor op het record! / `+0.9 s` rood = je moet harder trimmen!).
  - **Keuzemenu vóór de start**:
    1. **#1 Eigen leeftijd / speltak** *(standaard voor jeugdleden — eerlijk & haalbaar doel!)*
    2. **#1 Algemeen Baanrecord** *(de absolute allersnelste tijd van iedereen!)*
    3. **Rivaal net boven mij** (de speler 1 plek boven jou in jouw klassement — super motiverend!)
    4. **Eigen PR** (verbeter jezelf)
    5. **Geen Ghost**
  - **Record verbroken!** → Zodra een speler sneller finisht dan de #1 van zijn **leeftijd**, **speltak** of het **algemene klassement** (zonder diskwalificatie), wordt diens `.vghost`-bestand automatisch de nieuwe `#1`-Ghost in dat klassement (met een feestelijke melding)!

---

## 6. Live Multiplayer Zeilraces & AI-Tegenstanders

### 6.1 Eerlijke Wedstrijd-Engine (`scripts/gameplay/race_manager.gd`)

- **Wedstrijdbanen (op de Kralingse Plas + uitbreidbaar)**:
  1. *Up-and-Down* (loefboei + gate bij lijboei, 2 rondes)
  2. *Olympische Driehoek* (kruisrak → ruim rak → voordewind → kruisrak)
  3. *Rondje Kralingse Plas* (lange afstand langs de molens, eilandjes en windschaduw)
  4. *Alle Tier 1–5 Parkoertjes* zijn ook als directe multiplayer-wedstrijd te starten!
- **Startprocedure**:
  - Verkorte officiële wedstrijdstart: **`30s` (voorbereiding) → `10s` → `3-2-1-TOETER!`** met vlaggen op het startschip en geluidssignalen.
  - **Startlijn-laser** op het water tussen startschip en pin-end boei.
  - **OCS (Valse start)**: ga je vóór de toeter over de lijn, dan moet je terug onder de lijn door (zichtbare pijl) voordat je race telt.
- **Vlootwind (`scripts/ai/fleet_wind.gd`)**:
  - Elke andere vlet (live speler of AI) creëert een realistische **vuile-windkegel** aan lij/achter (tot ~3,5 bootlengtes, snelheid ×0,72–0,97 en schraler) en een lichte **lijboeg-lift** ervoor (Arvel Gentry fig. 17 — reeds bewezen op `main`!).
  - Gekoppeld aan `EnvState` zodat elke zeiler tactisch kan afdekken of vrij water moet zoeken.
- **Botsingen & Strafregels**:
  - Zachte romp-op-romp botsingen (elastische stoot zonder vast te haken).
  - Optionele **Wedstrijdregels (RRS/BPR)**: veroorzaak je een overtreding, dan maak je een **360°-strafrondje** (of krijg je `+10 s` tijdstraf in de vriendschappelijke stand).

### 6.2 AI-Wedstrijdvletten (`scripts/ai/ai_helm.gd`)

- Varen op **dezelfde `BoatPhysics`** (dus ze klapperen, hellen, overstag gaan en verliezen vaart net als de speler!).
- Opbouw in 3 lagen:
  1. *Autopiloot*: koers houden + optimale zeiltrim + bemanning uitzitten.
  2. *Navigator*: VMG-polair uit `test_sail.gd`, opkruisen langs laylines, oever (`land_sdf`) mijden.
  3. *Tacticus*: startlijn timen, boeien krap ronden, vuile wind mijden, BPR-voorrang respecteren.
- 3 moeilijkheidsgraden: **Matroos** (rustig), **Schipper** (degelijk), **Wedstrijdzeiler** (strakke trim & laylines).

### 6.3 Live Multiplayer Architectuur (`scripts/net/`)

We bouwen multiplayer bewust in **twee overzichtelijke stappen** zodat het vroeg speelbaar is:

- **Stap A — Lokaal Netwerk / LAN (`ENetMultiplayerPeer`)**:
  - Ingebouwd in Godot 4.8 — nul externe dependencies!
  - Eén laptop drukt op **"Host Race"** (kiest baan, wind, aantal rondes, wel/geen AI-vulling) → toont lokaal IP / automatische LAN-broadcast (UDP discovery op poort `48777`).
  - Andere laptops op dezelfde Wi-Fi (clubhuis / kamp!) zien de kamer direct staan en klikken op **"Meedoen"**.
- **Stap B — Online Multiplayer + Gedeeld Scorebord/Ghost-Server**:
  - Lichte backend-stack (keuze nog te bevestigen bij Fase 7, bijv. **Supabase / PocketBase** voor Accounts + Scorebord + `.vghost` opslag via HTTPS REST API, plus een kleine **Godot 4 headless Dedicated Relay/Server** over `WebSocketMultiplayerPeer` voor kamercodes zoals `MG18-42`).
- **Synchronisatie zonder lag**:
  - **Deterministische omgeving**: de host stuurt `wind_seed`, `wind_speed`, `wind_from` en `race_start_sim_t` mee → iedereen heeft op exact dezelfde seconde dezelfde golven en windvlagen!
  - **Lokale 60 Hz physics**: jouw eigen boot reageert met `0 ms` vertraging.
  - **20 Hz compacte state-pakketten** per speler (`pos, vel, yaw, pitch, phi, boom, jib, rudder, crew_z, checkpoint_idx`) met vloeiende Hermite/linear interpolatie (100 ms jitter-buffer) op andere clients.
  - **Anti-desync**: starttijd, poort-passages en eindtijd worden door de host/server geverifieerd.

---

## 7. Stapsgewijs Implementatieplan in Kleine Stukjes

Elk werkpakket (`WP-x.y`) is bewust klein gehouden (ca. 1–3 uur / 1 afgeronde sessie) met duidelijke bestanden en een concrete test.  
**Legenda:** `[ ]` Nog te doen · `[~]` Bezig · `[x]` Klaar

### Fase 1 — Fundament: Menu, Spelmodi & Manoeuvre-Herkenning
*Doel: de huidige vrij-varen sandbox omzetten naar een nette app-structuur zonder iets kapot te maken.*

- [x] **WP-1.1 — Autoload `GameState` & Scène-architectuur**
  - *Doel*: Centrale state (`Vrij Varen`, `Manoeuvre-Lab`, `Parkoers`, `Race`) en schoon hoofdmenu zodat `main.tscn` in elke modus gestart kan worden.
  - *Bestanden*: nieuw `scripts/core/game_state.gd`, `scripts/ui/main_menu.gd`, `scenes/menus/main_menu.tscn`, aanpassing `project.godot` & `scripts/main.gd`.
  - *Klaar als*: spel opent met hoofdmenu, knop "Vrij Varen" start de huidige Kralingse Plas zonder regressies en `tests/test_sail.gd` blijft 43/43 groen.
- [x] **WP-1.2 — `ManoeuvreDetector` (Live Zeilmanoeuvre-Herkenning)**
  - *Doel*: Pure logica-module die uit `BoatPhysics` + `EnvState` herkent: actuele koers (in de wind / aan de wind / halve / ruim / voor de wind), overstag, gecontroleerde gijp, klapgijp, oploeven, afvallen, opstoppen en bijliggen.
  - *Bestanden*: nieuw `scripts/gameplay/manoeuvre_detector.gd`, uitbreiding `tests/test_manoeuvres.gd` (headless).
  - *Klaar als*: headless test bevestigt detectie van overstag, gijp, klapgijp, bijliggen en alle 5 koersen.
- [x] **WP-1.3 — 3D Uitleg-Overlays (`ExplainOverlays`) & Tactiekbord-Camera**
  - *Doel*: Schakelbare 3D pijlen voor ware wind, schijnbare wind, zeilkracht, zwaardkracht, roerkracht en drifthoek + nieuwe camera-stand "Tactiekbord (Bovenaf)".
  - *Bestanden*: nieuw `scripts/academy/explain_overlays.gd`, kleine toevoeging aan `scripts/main.gd` (`CAM_MODES`) en `scripts/ui/hud_controller.gd`.
  - *Klaar als*: pijlen bewegen live mee op de 6-DOF physics en zijn per toggle aan/uit te zetten.

### Fase 2 — Losse Manoeuvre-Uitlegmodule ("Manoeuvre-Lab")
*Doel: direct bruikbaar lesmateriaal voor kinderen en leiding op het scherm!*

- [x] **WP-2.1 — Manoeuvre-Lab Raamwerk (Tijdlijn, Pauze & Slow-Motion)**
  - *Doel*: Losse scène/controller met afspeelbalk (Pauze, `0.25×/0.5×/1.0×`, Stap vooruit/terug), stap-tekstkaart, camera-knoppen en visueel live bedieningspaneel (helmstok + schoten + bemanning).
  - *Bestanden*: nieuw `scripts/academy/manoeuvre_lab.gd`, `scripts/academy/demo_autopilot.gd`, `scenes/academy/manoeuvre_lab.tscn`.
  - *Klaar als*: één voorbeeldmanoeuvre (*Overstag gaan*) speelt soepel af met pauze, slow-motion en vrije camera.
- [x] **WP-2.2 — `InstructorCoach` & "Nu jij!"-Oefenmodus**
  - *Doel*: Live kindvriendelijke tips tijdens het zeilen (klapperend zeil, te veel roer, te veel helling, goede spleet) + checklist die met `ManoeuvreDetector` afvinkt wanneer een poging lukt.
  - *Bestanden*: nieuw `scripts/academy/instructor_coach.gd`, koppeling in `scripts/academy/manoeuvre_lab.gd`.
  - *Klaar als*: na demo kun je op "Nu jij!" drukken, krijg je live tips en telt de module 3 geslaagde pogingen.
- [x] **WP-2.3 — Manoeuvre-Pakket 1: Basis & Wenden (`M01`–`M10`)**
  - *Doel*: JSON-definities en demo-scripts voor de eerste 10 manoeuvres (incl. klikbare 3D-tour van de vlet, 5 koersen, trim/wolletjes, overstag, gijpen vs. klapgijp, opkruisen, opstoppen, bijliggen) + "Wat gebeurt er als…?"-knoppen.
  - *Bestanden*: nieuw `data/manoeuvres/m01_*.json` t/m `m10_*.json`.
  - *Klaar als*: alle 10 modules starten zonder fout, demo loopt natuurgetrouw af en "Nu jij!" is haalbaar.
- [x] **WP-2.4 — Manoeuvre-Pakket 2: Wal, Veiligheid & BPR-uitleg (`M11`–`M16`)**
  - *Doel*: Aanleggen hoger wal, aanleggen lager wal, afvaren, MOB, helling/vollopen/hozen, en visuele BPR-uitleg.
  - *Bestanden*: nieuw `data/manoeuvres/m11_*.json` t/m `m16_*.json`.
  - *Klaar als*: alle 16 losse manoeuvre-uitlegmodules werken compleet vanuit het Manoeuvre-Lab menu.

- [x] **WP-2.5 — Diplomalijn WSA 1 t/m 4**
  - *Doel*: lesgeven volgens de Watersport Academy (kielboot): per module uitleg, voordoen, zelf varen en aan het eind examenvaren voor een diploma. De computer helpt per niveau minder; de natuurkunde blijft gelijk. Zonder de keuzemodules.
  - *Bestanden*: `scripts/academy/wsa/`, `data/leerlijn/wsa1.json` t/m `wsa4.json`, `tests/test_leerlijn*.gd`.
  - *Nog open*: ankeren, knopen en optuigen zijn alleen vragen, omdat de boot in het spel dat nog niet kan. Reven kan de boot sinds WP-2.6 wel, maar in de lessen is het nog een vraag.
- [x] **WP-2.6 — Reven (rolrif) en stormfok**
  - *Doel*: bij windkracht 5 en 6 het zeil kleiner maken, met natuurkunde die meegaat: oppervlak, zeilpunt, helling en gewicht.
  - *Bestanden*: `scripts/core/boat_physics.gd`, `scripts/physics/sail_cloth.gd`, `scripts/render/rif_beeld.gd`, `data/vlet_physics.json` (`reven`, `zeilen.stormfok`), `tests/test_reven.gd`.
  - *Nog open*: een les over reven.

### Fase 3 — Parkoers-Systeem, Tier 1 (Basis) & Tier 2 (Hoger/Lager Wal + MOB)
*Doel: de eerste 8 speelbare parkoertjes met sterren, timer en debriefing.*

- [x] **WP-3.1 — Datagedreven Parkoers-Engine (`CourseLoader`, `CourseRunner`, `CourseProps`)**
  - *Doel*: Laadt een parkoers uit `data/courses/*.json`, plaatst boeien/poortjes met lichtkolom & minikaart-markers, start/stopt de timer, registreert poort-passages en berekent 1–3 sterren.
  - *Bestanden*: nieuw `scripts/gameplay/course_loader.gd`, `course_runner.gd`, `scoring.gd`, `scripts/world/course_props.gd`, `scripts/ui/course_select_ui.gd`, `debrief_ui.gd`.
  - *Klaar als*: een test-parkoers van 3 poortjes werkt van selectiescherm t/m eindscore en opnieuw spelen.
- [x] **WP-3.2 — Tier 1 Parkoertjes: Basis & Koersen (`T1-01` t/m `T1-04`)**
  - *Doel*: 4 instap-parkoertjes met vaste wind-seed en sterren-drempels.
  - *Bestanden*: nieuw `data/courses/t1_01_eerste_rak.json` t/m `t1_04_gijpen.json`, `scripts/ai/course_autopilot.gd`, `tests/test_tier1.gd`.
  - *Klaar als*: alle 4 parkoertjes zijn speelbaar en met 3 sterren haalbaar getest.
- [x] **WP-3.3 — `DockChecker` & Aanleg-Feedback (Hoger Wal & Lager Wal)**
  - *Doel*: 3D aanlegvak naast steiger met live kleur-snelheidsindicator, botskracht-meting, hoek-check en 3-seconden stilstand-detectie + aparte MOB-ophaalzone.
  - *Bestanden*: nieuw `scripts/gameplay/dock_checker.gd`, aanpassing `scripts/core/boat_physics.gd` (botsimpuls-signaal bij wal/steiger).
  - *Klaar als*: zacht aanleggen (< 0,4 m/s) geeft 3 sterren; te hard tegen de steiger knallen geeft direct feedback.
- [x] **WP-3.4 — Tier 2 Parkoertjes: Hoger Wal, Lager Wal, Afvaren & MOB (`T2-01` t/m `T2-04`)**
  - *Doel*: De 4 precisie-parkoertjes rond Maasgroep 18 en op de plas.
  - *Bestanden*: nieuw `data/courses/t2_01_hoger_wal.json` t/m `t2_04_man_over_boord.json`, aanleg-/MOB-routines in `scripts/ai/course_autopilot.gd`, `tests/test_tier2.gd`.
  - *Klaar als*: zowel hoger wal als lager wal aanleggen en afvaren voelen realistisch en zijn getest.

### Fase 4 — Nauw Vaarwater & Stromend Water (Tier 3 & Tier 4)
*Doel: uitdagende vaarwater-omgevingen met echte stromingsphysics en smalle geulen.*

- [ ] **WP-4.1 — `CanalBuilder` & Dynamische Nauwe Vaarwater-Geulen**
  - *Doel*: Procedurele smalle vaargeul (oevers, beschoeiing, rietkragen, kribben, ondiepe randen + windschaduw) die `LakeData.land_sdf` en `shelter_at` voor het parkoers uitbreidt.
  - *Bestanden*: nieuw `scripts/world/canal_builder.gd`, uitbreiding `scripts/core/lake_data.gd` (extra obstacle/corridor SDF-laag).
  - *Klaar als*: een 22 m brede geul geeft correcte collision/gronding aan de randen én voelbare windschaduw.
- [ ] **WP-4.2 — Tier 3 Parkoertjes: Nauw Vaarwater (`T3-01` t/m `T3-03`)**
  - *Doel*: Smalle vaargeul (halve wind), korte slagen opkruisen in nauw vaarwater, en steigerlabyrint.
  - *Bestanden*: nieuw `data/courses/t3_01.json` t/m `t3_03.json`.
  - *Klaar als*: korte slagen opkruisen in `T3-02` is uitdagend maar goed haalbaar zonder vast te lopen.
- [ ] **WP-4.3 — Echte Stromingsphysics (`CurrentField` + `EnvState` + `BoatPhysics`)**
  - *Doel*: 2D stromingsveld (rivierstroom, parabolisch dwarsprofiel, keerwater achter kribben) gekoppeld aan relatieve watersnelheid in `BoatPhysics` + visuele stroomstrepen op het water en de minikaart.
  - *Bestanden*: nieuw `scripts/world/current_field.gd`, aanpassing `scripts/core/env_state.gd`, `scripts/core/boat_physics.gd`, `shaders/water.gdshader`, `scripts/ui/minimap_view.gd`, plus headless tests in `tests/test_sail.gd` (stroom-validatie!).
  - *Klaar als*: een stilstaande boot zonder wind drijft exact met `v_current` mee; dwarsstroom verlegt de grondkoers; bestaande 43 asserts blijven 100% groen (bij `current = 0`).
- [ ] **WP-4.4 — Tier 4 Parkoertjes: Stromend Water (`T4-01` t/m `T4-04`)**
  - *Doel*: Rivier oversteken, lee-bow opkruisen met/tegen stroom, aanleggen tegen de stroom in, en stromende nauwe geul met kribben.
  - *Bestanden*: nieuw `data/courses/t4_01.json` t/m `t4_04.json`.
  - *Klaar als*: alle 4 stroom-parkoertjes tonen duidelijke stroming en belonen correct opsturen/aanleggen.

### Fase 5 — BPR-Regels & Druk Vaarwater (Tier 5)
*Doel: realistisch vaarverkeer op de plas en speels de BPR-voorrangsregels leren toepassen.*

- [ ] **WP-5.1 — BPR-Verkeersboten (`BPRVessel` & `TrafficManager`)**
  - *Doel*: 4 herkenbare boottypes (Zeilvlet met duidelijke giekstand, Motorsloep, Roeiboot/Kano, Groot schip ≥ 20 m) die realistische routes varen met snelheid, koers en optioneel uitwijkgedrag als zíj moeten wijken.
  - *Bestanden*: nieuw `scripts/ai/bpr_vessel.gd`, `scripts/ai/traffic_manager.gd`, extra boot-meshes in `scripts/render/boat_builder.gd` (of los `vessel_builder.gd`).
  - *Klaar als*: alle 4 boottypes varen vloeiend rond met zichtbare romp-collision en herkenbare zeil-/boot-identiteit.
- [x] **WP-5.2 — `BPRReferee` (Scheidsrechter & Leer-Feedback)**
  - *Doel*: CPA-berekening + volledige BPR-beslisboom (Art. 1.04, 6.02, 6.03, 6.09, 6.17), leer-indicator (aan/uit) en heldere Nederlandse uitlegkaart bij overtreding of correct uitwijken.
  - *Bestanden*: nieuw `scripts/gameplay/bpr_referee.gd`, unit-tests `tests/test_bpr.gd` (headless).
  - *Klaar als*: headless `test_bpr.gd` bewijst 100% juiste beslissingen voor alle 7 BPR-regels (incl. bakboord-zeil vs. stuurboord-zeil, loef/lij, oplopen, groot vs. klein, stuurboordwal).
- [ ] **WP-5.3 — Tier 5 Parkoertjes: BPR & Eindexamen (`T5-01` t/m `T5-04`)**
  - *Doel*: 4 verkeers-parkoertjes eindigend met de combinatie-meesterproef *Zondagmiddag op de Plas*.
  - *Bestanden*: nieuw `data/courses/t5_01.json` t/m `t5_04.json`.
  - *Klaar als*: alle 4 levels draaien stabiel met nette BPR-beoordeling en zonder vastlopende AI-schepen.

### Fase 6 — Profielen (Eén-voor-één Inloggen), Lokaal Scorebord & Allersnelste-Tijd Ghost
*Doel: iedereen kan inloggen, tijden opslaan en direct tegen de snelste Ghost-vlet racen!*

- [ ] **WP-6.1 — Spelersprofielen, Leeftijd/Speltak & Snelle Login (`AccountManager` & `ProfileUI`)**
  - *Doel*: Gebruiker aanmaken en inloggen (naam + geboortejaar/leeftijd + speltak uit `data/speltakken.json` + 4-cijferige PIN), snel wisselen op gedeelde laptop, zeilnummer & rompkleur kiezen, lokale opslag in `user://`.
  - *Bestanden*: nieuw `data/speltakken.json`, `scripts/accounts/account_manager.gd`, `scripts/core/save_store.gd`, `scripts/ui/profile_ui.gd`.
  - *Klaar als*: spelers van verschillende leeftijden en speltakken kunnen na elkaar inloggen met elk hun eigen zeilnummer, kleur, leeftijdscategorie en voortgang.
- [ ] **WP-6.2 — `GhostRecorder` & Transparante `GhostPlayer` (Allersnelste Tijd)**
  - *Doel*: 10 Hz compacte traject-opname (`.vghost`), semi-transparante lichtgevende Ghost-vlet (goud voor #1 Algemeen, cyaan voor #1 Leeftijd/Speltak) met 3D-naamlabel en live voor-/achterstand-delta (`-1.2 s` / `+0.8 s`) op de HUD.
  - *Bestanden*: nieuw `scripts/accounts/ghost_recorder.gd`, `ghost_player.gd`, nieuw `shaders/ghost.gdshader`.
  - *Klaar als*: na één volledige run op een parkoers vaart je eigen snelste rit bij de volgende poging vloeiend mee als Ghost-vlet met werkende delta-teller.
- [ ] **WP-6.3 — Algemeen Klassement, Leeftijds-/Speltak-Subklassementen & #1-Record Ghost**
  - *Doel*: Gelaagd scorebord per parkoers met tabbladen voor **Algemeen (alle leeftijden)**, **Per Speltak** (*Dolfijnen, Zeeverkenners, Wilde Vaart, Loodsen, Leiding*) en **Per Leeftijd / Leeftijdsgroep**, keuze tussen `#1 Eigen leeftijd/speltak`, `#1 Algemeen`, `Rivaal boven mij` of `Eigen PR` als Ghost, en feestelijke record-melding per klassement.
  - *Bestanden*: nieuw `scripts/accounts/leaderboard_client.gd`, uitbreiding `scripts/ui/course_select_ui.gd` & `debrief_ui.gd`.
  - *Klaar als*: Speler A (16 jr, Wilde Vaart) en Speler B & C (11 jr, Zeeverkenners) verschijnen samen in het grote algemene klassement, terwijl B en C eerlijk om #1 strijden in hun eigen 11-jarigen- en Zeeverkenners-subklassement — elk met de juiste #1-Ghost!

### Fase 7 — Wedstrijdmodus, Vlootwind & AI-Tegenstanders
*Doel: echte vlet-tegen-vlet zeilwedstrijden (eerst singleplayer tegen AI, klaar voor multiplayer).*

- [ ] **WP-7.1 — Vlootwind (`FleetWind`)**
  - *Doel*: Andere vletten verstoren de wind (vuile wind achter/lij + lijboeg-lift) via `EnvState`.
  - *Bestanden*: nieuw `scripts/ai/fleet_wind.gd`, koppeling in `scripts/core/env_state.gd`, unit-test in `tests/test_sail.gd`.
  - *Klaar als*: een vlet in de vuile wind van een voorligger verliest meetbaar snelheid en hoogte.
- [~] **WP-7.2 — `AIHelm` (AI-Wedstrijdvletten op echte `BoatPhysics`)**
  - *Doel*: AI-boten zeilen met echte 6-DOF fysica (of lichte polair-stand voor >8 boten), kruisen op laylines, ronden boeien en hebben 3 niveaus.
  - *Bestanden*: nieuw `scripts/ai/ai_helm.gd`, aanpassing `scripts/world/world_builder.gd`.
  - *Klaar als*: 3 AI-vletten varen een complete Up-and-Down baan zonder vast te lopen op de oever.
- [~] **WP-7.3 — `RaceManager` (Startprocedure, OCS, Boeironding & Live Stand)**
  - *Doel*: Aftellen (`30s → 10s → toeter`), startlijn-laser, valse-start detectie (OCS), rondingspijlen, live positie (1e/2e/3e) en wedstrijduitslag.
  - *Bestanden*: nieuw `scripts/gameplay/race_manager.gd`, wedstrijdbanen `data/courses/race_*.json`.
  - *Klaar als*: complete 2-ronde wedstrijd tegen 3 AI-vletten van aftellen tot finish & uitslag werkt.

### Fase 8 — Live Multiplayer & Gedeelde Online Scorebord/Ghost-Sync
*Doel: live met meerdere spelers tegelijk racen (clubhuis LAN én online) en wereld-/groepsrecords delen.*

> **Voorstel met metingen (2026-12-20): zie [`MULTIPLAYER.md`](MULTIPLAYER.md).** Eén server die alles berekent, zowel voor wifi als voor wedstrijden. Samen varen op de wifi is gebouwd; de losse server met installer ook; wedstrijden komen later.

- [~] **WP-8.1 — LAN Multiplayer (`ENetMultiplayerPeer` + `BoatSync` + Lobby)**
  - *Doel*: Host & Join op lokaal netwerk met automatische LAN-discovery, wachtkamer (baan/wind kiezen, spelerslijst), gedeelde `wind_seed` en 20 Hz vloeiende boot-interpolatie + vlootwind tussen spelers.
  - *Bestanden*: `scripts/net/` (indeling in `MULTIPLAYER.md`), `tests/test_net.gd`.
  - *Stand*: hosten, vinden, meedoen, elkaar zien, zelfde wind en botsen werken. Nog te doen: windschaduw (WP-7.1), wachtkamer met baankeuze en de wedstrijd zelf (WP-7.3).
  - *Klaar als*: 2 instanties van Godot 4.8 racen live tegen elkaar over localhost/LAN met 0 ms lokale stuurvertraging en identieke windvlagen.
- [x] **WP-8.6 — Mijn Vlet: eigen vlet, personalisatie, blijvende schade en onderhoud**
  - *Doel*: elke speler één eigen Maasgroep 18-vlet met naam, nummer en beslagkleur; krassen, lakschade en echte deuken die blijven tot je ze in de loods repareert; ook zichtbaar voor anderen.
  - *Bestanden*: overzicht, keuzes, beperkingen en tests in [`MIJN-VLET.md`](MIJN-VLET.md).
  - *Later*: bemanning uitnodigen, schade die het varen beïnvloedt, centrale opslag tussen servers.
- [ ] **WP-8.2 — Online Gedeeld Scorebord & Ghost-Cloud Sync**
  - *Doel*: Koppeling van `AccountManager` en `LeaderboardClient` aan een lichte centrale backend (bijv. Supabase / PocketBase REST API) zodat spelers op verschillende laptops elkaars tijden én `#1`-Ghost automatisch binnenhalen.
  - *Bestanden*: uitbreiding `scripts/accounts/account_manager.gd`, `leaderboard_client.gd`, config `data/server_config.json`.
  - *Klaar als*: een record gezet op Laptop A verschijnt binnen seconden als #1-Ghost op Laptop B (met nette offline fallback).
- [ ] **WP-8.3 — Online Live Kamers (Kamercodes via WebSocket Relay)**
  - *Doel*: Online races starten vanaf thuis via simpele 6-teken kamercode (bijv. `MG18-42`) met een lichte Godot headless relay-server.
  - *Bestanden*: uitbreiding `scripts/net/multiplayer_manager.gd`, `server/` (kleine headless Godot-relay + deploy-handleiding).
  - *Klaar als*: twee spelers op verschillende netwerken starten samen een race via kamercode.
- [~] **WP-8.5 — Losse server met eigen installer**
  - *Doel*: `Lelievlet-Server-Setup.exe` op de downloadpagina naast het spel: dubbelklikken en de server draait, start mee met de computer en werkt zichzelf bij.
  - *Bestanden*: `server/` (installer, uitleg, proef), `scripts/net/server_*.gd`, `.github/workflows/release.yml`. Indeling in `MULTIPLAYER.md`.
  - *Stand*: server, zelf bijwerken, beheervenster en installatiescript zijn er. GitHub installeert, controleert en verwijdert hem bij elke build op een schone Windows. Nog te proberen: een echte servercomputer, herstarten van Windows en meedoen vanaf een tweede computer.
  - *Beheerpagina (2026-12-23)*: `scripts/net/beheer_*.gd` en `data/beheer/`: namen, spelers, spellen en races beheren in de browser. Nog te proberen op de servercomputer en vanaf een telefoon.
  - *Klaar als*: iemand zonder technische kennis hem op een schone Windows-computer installeert en een laptop op dezelfde wifi hem meteen vindt.
- [~] **WP-8.7 — Tweede vaargebied: Harderhaven – Veluwemeer**
  - *Klaar (2026-12-24)*: drie oefenpontons waar je samen WSA-manoeuvres oefent met eigen tips, ankeren, en kiezen tussen de server Kralingse Plas en Scouting Zeilschool.
  - *Doel*: oefenen op het water van de zeilschool in Harderhaven, schaal 1:1: haven met steigers, Harderbrug, aquaduct, tonnen en Harderwijk aan de horizon. Kiezen in het menu, ook bij samen zeilen.
  - *Bestanden*: `scripts/core/kaart.gd` (alle verschillen tussen de kaarten), `scripts/world/harderhaven/`, `scripts/gameplay/vaargebied.gd`, `data/harderhaven/`, `tools/harderhaven/`, `tests/test_harderhaven.gd`, `tests/test_harderhaven_samen.gd`. Bronnen en wat geschat is: [`ONDERZOEK-HARDERHAVEN.md`](ONDERZOEK-HARDERHAVEN.md).
  - *Afmeren aan de paal (2026-12-24)*: losgooien, achteruit de box uit duwen en met één lijn vanaf de neus aan de boxpaal (`scripts/gameplay/paal_lijn.gd`, `tests/test_paal_lijn.gd`). Bij Maasgroep 18 staan daarvoor drie palen bij het eilandje (`tests/test_eilandpalen.gd`).
  - *Nog te doen*: foto's van de zeilschool verwerken, snelheid meten op een echte videokaart, waterdieptes laten nakijken. Oefeningen, parkoersen en wedstrijden zijn er alleen op de Kralingse Plas.
  - *Klaar als*: Victor de kaart heeft bekeken en een instructeur de haven herkent.
- [ ] **WP-8.4 — Afwerking, Geluid, Performance & Release-Build**
  - *Doel*: Extra geluiden (starttoeter, boei-bel, klapgijp-klap, BPR-scheepshoorn, water langs steiger), grafische kwaliteits-presets (Laag voor oudere laptops t/m Ultra), top-down race-replay, en Windows-export (`.exe` zip) om met de scoutinggroep te delen.
  - *Bestanden*: uitbreiding `scripts/audio/sailing_audio.gd`, instellingenmenu, Godot export-preset.
  - *Klaar als*: standalone Windows-build start direct, haalt 30–60 fps op gewone laptops en alle tests zijn groen.

---

## 8. Parallel Werken & Aanbevolen Startvolgorde

Omdat we met meerdere mensen aan `godot-port` werken, laat dit diagram zien welke blokken **tegelijk naast elkaar** gebouwd kunnen worden zonder merge-conflicten:

```mermaid
flowchart LR
    WP11["WP-1.1 Hoofdmenu & GameState"] --> WP21["Fase 2: Manoeuvre-Lab"]
    WP11 --> WP31["Fase 3: Parkoersen Tier 1-2"]
    WP11 --> WP61["Fase 6: Profielen & Ghost"]
    WP12["WP-1.2 ManoeuvreDetector"] --> WP22["WP-2.2 Coach & Nu Jij"]
    WP13["WP-1.3 3D Pijlen & Camera"] --> WP21
    WP31 --> WP41["Fase 4: Nauw Vaarwater & Stroom"]
    WP31 --> WP51["Fase 5: BPR & Verkeer"]
    WP31 --> WP71["Fase 7: Wedstrijden & AI"]
    WP61 --> WP82["WP-8.2 Online Scorebord/Ghost"]
    WP73["WP-7.3 RaceManager"] --> WP81["WP-8.1 LAN/Online Multiplayer"]
```

### Beste eerste 5 kleine sessies om direct mee te beginnen
1. **`WP-1.1`** — Hoofdmenu & `GameState` (maakt de plek vrij voor alle andere schermen).
2. **`WP-1.2`** — `ManoeuvreDetector` + headless test (puur losse code, nul conflicten met UI).
3. **`WP-3.1`** — Parkoers-engine (`CourseLoader` + `CourseRunner` + eerste test-poortjes).
4. **`WP-6.1` + `WP-6.2`** — Profiel-login & Ghost-recorder/player (direct superleuk voor de groep om elkaars tijden te verbreken!).
5. **`WP-2.1`** — Manoeuvre-Lab tijdlijn met pauze, slow-motion en tactiekbord-camera.

> **Tip voor samenwerking:** Kijk vóór het starten van een werkpakket altijd in [`UPDATES.md`](UPDATES.md) om te zien wat teamgenoten net hebben afgerond en of iemand al met dat `WP`-nummer bezig is. Claude controleert dit automatisch via [`CLAUDE.md`](CLAUDE.md).
