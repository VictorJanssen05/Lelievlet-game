# Lelievlet op de Kralingse Plas ⛵

Zeilsimulator in de browser: zeil een scouting-lelievlet (nr. 95) vanaf de haven van de Maasgroep over de Kralingse Plas in Rotterdam. Echte zeilfysica (schoten, fok bak, midzwaard, verlijeren, vlagen), werkt op laptop en telefoon.

**Spelen:** https://victorjanssen05.github.io/lelievlet-game/ (na de eerste deploy) of de Claude-artifact-versie (met multiplayer).

## Meedoen

```bash
git clone https://github.com/VictorJanssen05/lelievlet-game.git
cd lelievlet-game
npm install
npm run dev        # open http://localhost:5173
```

Nodig: [Node.js](https://nodejs.org) 20 of nieuwer en Git. Op je telefoon testen: zelfde wifi, open `http://<ip-van-je-laptop>:5173`.

Werkafspraken, wie wat doet en alle technische feiten staan in **[CLAUDE.md](CLAUDE.md)**. Gemaakte keuzes in **[DECISIONS.md](DECISIONS.md)**. Kort:

1. Pak een issue van het Project-bord en wijs hem aan jezelf toe.
2. `git switch -c b/7-korte-naam` (letter = jouw rol A/B/C).
3. `npm run check` → push → Pull Request → 1 review → merge.

### Met Claude Code

Open de map in Claude Code; het leest `CLAUDE.md` automatisch. Zeg erbij welke rol je hebt, bijv.: *"Ik ben B. Pak issue #7: het kielzog moet blijven liggen waar de boot was."*

## Besturing

| Laptop | Wat |
|---|---|
| A / D | sturen |
| W / S | grootschoot aantrekken / vieren |
| Q / E | fokkenschoot aantrekken / vieren |
| F | fok: normaal → bak → los |
| Z | midzwaard op/neer |
| K | koershouden aan/uit |
| C | camera · V windrichting · + / − windkracht · R reset · H hulp |

Op de telefoon: schuifregelaars en knoppen op het scherm.

## Mappen

```
src/core/     fysica, speler, multiplayer, game-loop        (A)
src/render/   water, lucht, boot, zeilen, effecten          (B)
src/ui/       HUD, kompas, minimap, input                   (B)
src/world/    meer, bomen, gebouwen, haven, AI-boten        (C)
src/audio/    geluid                                        (C)
src/manifest.json   volgorde waarin de bestanden aan elkaar geplakt worden
public/       gegenereerde data (3D-model, meer)            (C, via tools/)
assets-src/   bronbestanden: STL's, kaart, foto's
tools/        Python-scripts die public/ genereren (trimesh, opencv)
tests/        zeilfysica-tests en build-test
scripts/      build- en dev-server
```
