# Lelievlet op de Kralingse Plas ⛵

Zeilsimulator in de browser: zeil een scouting-lelievlet (nr. 95) vanaf de haven van de Maasgroep over de Kralingse Plas in Rotterdam. Echte zeilfysica (schoten, fok bak, midzwaard, verlijeren, vlagen), werkt op laptop en telefoon.

> **Dit is de webversie (tak `web`).** Sinds 19-12-2026 is `main` de Godot-versie (downloadbaar spel). Deze tak wordt niet meer vanzelf online gezet; wat er per onderdeel in zit staat in [OVERDRACHT-NAAR-GODOT.md](OVERDRACHT-NAAR-GODOT.md).

**Spelen:** lokaal met `npm run dev` (zie hieronder), of de laatste online versie https://victorjanssen05.github.io/Lelievlet-game/ (stand van 19-12-2026 20:00), of de Claude-artifact-versie (met multiplayer).

## Meedoen

```bash
git clone https://github.com/VictorJanssen05/Lelievlet-game.git
cd Lelievlet-game
npm install
npm run dev        # open http://localhost:5173
```

Nodig: [Node.js](https://nodejs.org) 20 of nieuwer en Git. Op je telefoon testen: zelfde wifi, open `http://<ip-van-je-laptop>:5173`.

Technische feiten staan in **[CLAUDE.md](CLAUDE.md)**, gemaakte keuzes in **[DECISIONS.md](DECISIONS.md)**. Wat er veranderd is: **[WIJZIGINGEN.md](WIJZIGINGEN.md)**. Plannen: **[PLAN-PERSONAGES.md](PLAN-PERSONAGES.md)** en **[IDEEEN.md](IDEEEN.md)**. Werkwijze: `git pull` → aanpassen → `npm run check` → commit → `git push` naar `main`.

### Met Claude Code

Open de map in Claude Code; het leest `CLAUDE.md` automatisch. Zeg wat er moet veranderen, bijv.: *"Het kielzog moet blijven liggen waar de boot was."*

## Besturing

| Laptop | Wat |
|---|---|
| WASD / pijltjes | lopen (te voet) · Shift rennen · spatie springen |
| Enter | instappen bij je boot / uitstappen naast steiger of kant / op een bankje zitten |
| Y | zwaaien |
| A / D | sturen |
| W / S | grootschoot aantrekken / vieren |
| Q / E | fokkenschoot zelf aantrekken / vieren (zet de automatische fok uit) |
| J | fok automatisch / zelf |
| F | fok bak (te loevert) aan / uit |
| O | polardiagram |
| L | lessen |
| X | fotomodus (📷: foto opslaan) |
| T | tijd van de dag (ochtend / middag / avond) |
| G | weer (zonnig / bewolkt / regen) |
| Z | midzwaard op/neer |
| K | koershouden aan/uit |
| C | camera · V windrichting · + / − windkracht · R reset · H hulp |

Op de telefoon: schuifregelaars en knoppen op het scherm.

## Mappen

```
src/core/     fysica, speler, multiplayer, game-loop
src/render/   water, lucht, boot, zeilen, effecten
src/ui/       HUD, kompas, minimap, input
src/world/    meer, bomen, gebouwen, haven, AI-boten
src/audio/    geluid
src/manifest.json   volgorde waarin de bestanden aan elkaar geplakt worden
public/       gegenereerde data (3D-model, meer)
assets-src/   bronbestanden: STL's, kaart, foto's
tools/        Python-scripts die public/ genereren (trimesh, opencv)
tests/        zeilfysica-tests en build-test
scripts/      build- en dev-server
```
