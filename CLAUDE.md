# CLAUDE.md — Instructies voor Claude Code & AI-assistenten (`main`)

Dit is de **Godot 4.8-versie (op `main`; vroeger branch `godot-port`)** van het scouting-lelievlet zeilspel op de Kralingse Plas. We werken met **meerdere mensen** tegelijk aan deze versie.

**Taalregel:** Communiceer altijd in het **Nederlands** met de gebruiker (tenzij de gebruiker expliciet om Engels vraagt).

> **Op `main` staan twee versies van het spel.** Alles buiten `unreal/` is het Godot-spel, daarover gaat de rest van dit bestand. In `unreal/` staat de nieuwe versie in Unreal Engine: lees daarvoor eerst [`unreal/OVERSTAP.md`](unreal/OVERSTAP.md), zoek in [`unreal/INDEX.md`](unreal/INDEX.md) op in welk bestand je onderwerp staat en open alleen dat. Houd bestanden in `unreal/` onder 300 regels, werk de index bij en draai `sh unreal/controle.sh` voor elke push. Aan de Unreal-versie wordt gewerkt op de branch `claude/project-thread-hshykr`; die gaat naar `main` als Victor dat zegt. Delen van `unreal/zeilkern/bron/` worden gemaakt uit `scripts/` en `data/`.

---

## 1. VERPLICHTE STARTROUTINE (EERST DOEN BIJ ELKE NIEUWE SESSIE!)

Voordat je begint met coderen, plannen of aanpassingen maken, voer je **altijd** deze drie stappen uit:

1. **Synchroniseer & bekijk de laatste stand:**
   - Draai `git fetch origin main` en `git log -n 10 --stat --oneline origin/main` (en `git pull --rebase` als de lokale working tree schoon is).
   - Lees **`UPDATES.md`** (vooral *Actief in bewerking*, *Openstaande aandachtspunten* en de bovenste 3–5 updates).
   - Bekijk de statusvinkjes in **`GAMEPLAN.md`** voor het onderdeel waar de gebruiker aan wil werken.
2. **Brief de gebruiker ALTIJD EERST overzichtelijk over recente updates van anderen:**
   - Begin je allereerste antwoord in een nieuwe sessie met een kort, scanbaar overzicht zodat teamleden niet apart met elkaar hoeven te overleggen:
     - **Wat is er recent veranderd?** (wie heeft wat aangepast, in gewone taal, met `WP-x.y`-nummer als dat er is)
     - **Waar wordt nu aan gewerkt / waar moet je op letten?** (uit *Actief in bewerking* en *Aandachtspunten* in `UPDATES.md` — waarschuw direct als een ander al aan dezelfde bestanden of hetzelfde werkpakket bezig is!)
     - **Huidige status in `GAMEPLAN.md`:** wat is net af en wat is de logische volgende kleine stap?
   - Houd dit overzicht bondig (max. ~6–10 regels), maar volledig genoeg zodat de gebruiker meteen bij is.
3. **Claim het werkpakket (bij grotere wijzigingen):**
   - Als je aan een specifiek werkpakket (`WP-x.y` uit `GAMEPLAN.md`) gaat werken, markeer dat in `UPDATES.md` onder *Actief in bewerking* en zet `[~]` in `GAMEPLAN.md` (of meld het direct in je afsluit-update als het in één sessie klaar is).

---

## 2. VERPLICHTE AFSLUITROUTINE (VÓÓR ELKE PUSH!)

Laat een teamgenoot nooit in het duister tasten. Voordat je een wijziging afrondt en pusht naar `main`:

1. **Draai de tests:**
   ```powershell
   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_sail.gd
   ```
   Draai ook eventuele nieuwe headless tests (zoals `tests/test_manoeuvres.gd` of `tests/test_bpr.gd` zodra die bestaan). Alle asserts moeten **100% groen** zijn!
   - Verander je bewust physics-gedrag? Pas dan de betreffende testgrenzen aan én leg de exacte reden uit in `UPDATES.md`.
2. **Werk `UPDATES.md` bij (bovenaan onder *Recente Updates*!):**
   - Voeg een nieuwe entry toe volgens het vaste sjabloon onderaan `UPDATES.md`:
     - Datum + naam van de gebruiker (of Git-naam)
     - Kort in gewone Nederlandse taal **wat** er is toegevoegd/gewijzigd (2–5 bullets)
     - Welk werkpakket (`WP-x.y`) dit betreft
     - Welke bestanden zijn aangemaakt of gewijzigd
     - Wat **wel** en wat **nog niet** is getest (bv. headless vs. in-editor visuals)
     - Eventuele **aandachtspunten of gevolgen** voor teamgenoten
   - Werk de tabel *Actief in bewerking* en *Openstaande aandachtspunten* bij (haal opgeloste punten weg!).
3. **Werk `GAMEPLAN.md` bij:**
   - Vink afgeronde werkpakketten af (`[x]`) of markeer halverwege als `[~]`.
4. **Grafische update? Vernieuw de video van het laadscherm:**
   - Verander je hoe de plas eruitziet (water, lucht, licht, mist, bomen, gebouwen, skyline of boten), dan klopt `assets/laadfilm.ogv` niet meer. Maak hem opnieuw volgens [`tools/laadfilm/LEESMIJ.md`](tools/laadfilm/LEESMIJ.md), één keer als de grafische update af is.
   - Lukt dat niet in deze sessie, meld het dan aan de gebruiker en zet het in `UPDATES.md` onder *Openstaande aandachtspunten*.
5. **Commit & push netjes naar `main`:**
   - Gebruik een duidelijke Nederlandse commit-message.
   - Is `origin/main` intussen bijgewerkt door een teamgenoot? Doe dan eerst `git pull --rebase origin main`, los eventuele conflicten netjes op, controleer de tests opnieuw en push daarna.

---

## 3. Projectoverzicht & Technische Spelregels (`main`)

- **Engine:** Godot **4.8** (Forward+ renderer).
- **Masterplan:** [`GAMEPLAN.md`](GAMEPLAN.md) — bevat het complete ontwerp (Manoeuvre-Lab, Tier 1–5 parkoertjes incl. hoger/lager wal, nauw vaarwater, stromend water & BPR-regels, speltak- & leeftijdsklassementen, #1 Ghost-vlet en Live Multiplayer) opgeknipt in kleine werkpakketten (`WP-1.1` t/m `WP-8.4`).
- **Team-overdracht:** [`UPDATES.md`](UPDATES.md) — chronologisch overzicht voor teamgenoten.

- **Tweede spel op de branch `survival`:** een survivalgame in de Biesbosch, los van dit spel. Lees of wijzig die branch niet als je aan het vletspel werkt, en voeg hem nooit samen met `main`. Wijzigingen aan de boten en hun physics geeft GitHub vanzelf door (`.github/workflows/survival.yml`), daar hoef je niets voor te doen.

### Coördinatenstelsel (kritisch — niet door elkaar halen!)
- **Wereldassen (Godot):** `+X` = Oost, `+Y` = Omhoog, `-Z` = Noord (`+Z` = Zuid).
- **Boot-lokale assen:** `+X` = Boeg (vooruit), `+Y` = Omhoog, `+Z` = Stuurboord (`-Z` = Bakboord).
- **Hoeken:** `yaw = 0` → boeg naar Oost (`+X`), `+PI/2` → boeg naar Noord (`-Z`); `phi > 0` → helling naar stuurboord; `pitch > 0` → boeg omhoog.

### Code-conventies
- **Physics-kern heilig houden:** `scripts/physics/` (`sail_vlm.gd`, `sail_cloth.gd`, `hull_hydrostatics.gd`) en `scripts/core/boat_physics.gd` blijven zuiver natuurkundig en vrij van UI/menu-logica.
- **Modulaire opbouw:** voeg nieuwe spelmodi, parkoersen, BPR-logica, accounts, ghosts en multiplayer toe in de daarvoor bestemde mappen uit `GAMEPLAN.md` (`scripts/gameplay/`, `scripts/academy/`, `scripts/ai/`, `scripts/accounts/`, `scripts/net/`). Houd `scripts/main.gd` en nieuwe scripts overzichtelijk (< ~600 regels per bestand).
- **Datagedreven content:** parkoertjes horen in `data/courses/*.json`, losse manoeuvre-uitleg in `data/manoeuvres/*.json`, speltakken/leeftijdsgroepen in `data/speltakken.json`.
- **Geen gegenereerde data slopen:** bewerk `data/lelievlet.json` en `data/plas.json` niet met de hand; `.uid`-bestanden die Godot aanmaakt netjes meecommitten.
- **Kleine stappen:** pak bij voorkeur één afgebakend werkpakket (`WP-x.y`) per sessie op zodat teamgenoten snel en conflictvrij kunnen doorbouwen.
