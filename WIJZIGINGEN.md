# Wijzigingen

Wat er veranderd is, waarom, en waar het in de code zit. Nieuwste bovenaan. Beslissingen die iedereen raken staan ook kort in `DECISIONS.md`.

## 2026-12-19 – "Jouw zeiler" (stap 3 van PLAN-PERSONAGES.md)

- **Paneel "Jouw zeiler"** (`src/ui/wardrobe.js`, CSS in `src/index.html`): tabbladen Gezicht (huidskleur), Haar (kapsel en kleur), Hoofd (hoed en kleur), Kleding (jas, broek), Scouting (zwemvest, das en rand van de das) en Naam. Elke keuze is meteen te zien op je zeiler op de steiger en wordt bewaard op je apparaat.
- Knoppen 🎲 **Willekeurig**, ↶ **Terug** (stap voor stap terug) en ✔ **Klaar**. Bij Klaar zwaait je zeiler (nieuwe beweging `wave`).
- **Eerste keer** opent het paneel vanzelf na "Beginnen". Daarna via de knop 👕 of toets **P**, alleen aan wal. Escape of P sluit het. Terwijl het open is staat lopen stil.
- Camera zoomt in op je zeiler; op de laptop staat het paneel rechts, op de telefoon onderin.
- Het **naamveld** is van het hulpscherm naar het tabblad Naam verhuisd.
- **Samen varen:** je uiterlijk gaat mee (`lk`, 10 getallen) en andere spelers zien jouw zeiler aan het roer van jouw boot. Sta je aan wal, dan zien zij je boot zonder stuurman (lopend zien komt in stap 4).
- Invoervelden zijn weer selecteerbaar (nodig voor typen op de iPhone).

**Getest** in Chromium: paneel opent de eerste keer vanzelf, keuzes veranderen het figuur en worden bewaard, Terug en Willekeurig, naam opslaan, Escape sluit en zwaait, P opent (in de boot niet), na herladen bewaard en niet meer vanzelf open, kapotte opgeslagen gegevens → spel start met het standaarduiterlijk. Laptop 900×560 en telefoon 390×844. `npm run check` groen.
**Nog niet:** de extra spullen (bril, sproeten, baard, scoutingblouse, rugzak, handschoenen) en de Maasgroep-das wachten op Sasha.

## 2026-12-19 – Personage, lopen en in- en uitstappen (stap 1 en 2 van PLAN-PERSONAGES.md)

Gekozen: optie A (eigen figuur in code), later optie B (kant-en-klare figuren).

- **Eigen zeiler** (`src/render/character.js`): groot hoofd met ogen, wenkbrauwen, neus en mond; 6 kapsels, 4 hoeden, kleuren voor huid, haar, jas en broek; zwemvest; scoutingdas in twee kleuren. Bewegingen in code: staan (ademen, rondkijken), lopen, rennen, springen, zwemmen, zitten, sturen en uithangen.
- **Lopen** (`src/core/walker.js`): over gras, paden, het strand en de steigers; de voeten volgen de 3D-grond. Dieper water = zwemmen. Van de steiger stappen = in het water vallen. Laptop: WASD/pijltjes, Shift rennen, spatie springen. Telefoon: joystick en springknop (de zeilknoppen zijn dan weg).
- **In- en uitstappen:** Enter of de knop ⛵. Instappen als je bij je boot staat. Uitstappen alleen als de boot bijna stilligt naast een steiger of de kant; de boot blijft daar dan liggen (aangemeerd, schoten los).
- **In de boot:** jij zit aan het roer, een bemanningslid (willekeurig uiterlijk) zit ervoor. Beiden zitten aan de hoge kant en hangen uit als de boot helt. Bij overstag gaan ze naar de andere kant. In de camera "Aan boord" is je eigen figuur verborgen.
- **Start:** te voet op de middelste steiger, je boot ligt langszij aan het eind. R te voet = terug naar de steiger. De knop op het beginscherm heet nu "Beginnen".
- Hulp, beginscherm en README uitgelegd. Kaartje: wit stipje = jij te voet.

**Getest:** `npm run check` groen. In Chromium (headless): lopen over de steiger (hoogte dek 0,69 m), instappen, uitstappen op de steiger, van de steiger in het water (zwemmen), camera achter het figuur, telefoonformaat met joystick, foto's van het figuur op de steiger en in de boot. Geen fouten in de console.
**Nog niet:** lopen tegen gebouwen en bomen (je loopt erdoorheen), andere spelers lopend zien, je uiterlijk kiezen (stap 3), bewegingen op een echte telefoon beoordelen.

## 2026-12-19 – Ronde fouten opgelost (Sasha + Claude)

Na het weghalen van de samenwerkingsregels is het hele spel nagelezen op fouten. Opgelost en direct naar `main` gepusht:

| # | Wat was er mis | Wat is er nu | Waar |
|---|---|---|---|
| 1 | De gele pijl (schijnbare wind) in het kompas stond gespiegeld: wind van stuurboord werd aan bakboord getekend. | Pijl staat aan de goede kant. De berekening was goed, alleen de tekening niet. | `src/ui/compass.js` |
| 2a | Vlagen schoven na verloop van tijd met tientallen m/s zijwaarts over het water (verschuiving = windsnelheid × tijd, met een schommelende windrichting). Elke 2 uur sprong het patroon. | Vlagen drijven met de basiswindrichting mee (`ENV.windBaseFrom`); de vlagenklok loopt door als de golvenklok rondgaat (`ENV.gustBase`, één sprong per dag). | `src/core/physics.js`, `src/core/loop.js` |
| 2b | De donkere vlagplekken op het water werden met een GLSL-kopie van de ruis gemaakt. Door de lagere precisie op de GPU lagen ze ergens anders dan waar de boot de vlaag voelde. | JS berekent het vlagveld en de lokale windrichting en zet die in een textuur (`gustTex`, 128×128); de shader leest die. Gemeten: textuur = natuurkunde (verschil ≤ 0,001). | `src/render/water.js` |
| 3 | Na reset (R / ⟲) stuurde "koers houden" terug naar de koers van vóór de reset; roer, zwaard en fok bleven staan. | Reset zet koers houden, roer, zwaard (neer), fok (normaal) en schoten terug. | `src/core/player.js` |
| 4 | Typen in het naamveld bediende de boot (h sloot de hulp, r = reset, enz.). | Toetsen in een invoerveld worden genegeerd. | `src/ui/input.js` |
| 5 | Bij windstand 5 met een vlaag stond er "-1 Bft". | Beaufort-tabel loopt door tot 12. | `src/ui/hud.js` |
| 6 | Eerste tik op 🔊 zette het geluid uit als het nog niet gestart was. | Eerste tik zet het geluid aan. | `src/audio/audio.js` |
| 7 | AI-boten voeren ~8–9 kn in een vast rondje, ook recht tegen de wind in. | Rondje van 8 boeien, snelheid uit een polar (gem. ~3 kn, max ~4,5 kn), kruisen op en gaan overstag (ook bij de kant), stoppen voor de speler. Getest: 10 min varen, nooit dichter dan 149 m bij de kant. | `src/world/ai-boats.js` |
| 8 | Kielzog en Kelvin-golven draaiden mee met de boot. | Kelvin-armen volgen het spoor in wereldcoördinaten (24 punten, elke 0,5 s). Het stukje golf dat aan de boot vastzit is kort gemaakt. | `src/render/water.js`, `src/core/loop.js` |
| 9 | Je voer overal doorheen, behalve de kant. | Botsen met andere boten, spelers, aangemeerde boten en steigers; zwanen zwemmen weg. Melding "Botsing! Stuur vrij." | `src/core/collide.js` (nieuw), `src/world/start.js`, `src/world/marina.js` |
| 10 | Na omslaan bleef de boot liggen tot je zelf R drukte. | Melding "Omgeslagen!", na 5 s rechtop op dezelfde plek met gevierde schoten. | `src/core/loop.js`, `src/core/player.js`, `src/ui/hud.js` |

Ook:
- **Hulp en beginscherm kloppen weer:** samen varen werkt alleen in de Claude-versie; "loeft op in een vlaag" geldt alleen zonder koers houden; botsen en omslaan uitgelegd; toets H staat erbij. (`src/index.html`)
- **De boot vertrekt pas na "Uitvaren"** en ligt nu 38 m uit de kant, net voorbij de middelste steiger (die is 30 m lang). (`src/core/loop.js`, `src/world/start.js`)
- **Bewust niet veranderd:** het roer werkt als een stuur (links slepen = naar links), niet als een helmstok.

**Getest:** `npm run check` (lint, 7 zeiltests, build) groen. In Chromium (headless, software-3D): geen fouten in de console, boot wacht achter het beginscherm, naamveld, reset, rechtzetten, botsen met de steiger, vlagtextuur = natuurkunde, AI 10 minuten gesimuleerd.
**Niet getest:** hoe het eruitziet en voelt op een echte telefoon/laptop met videokaart (het kielzog en de vlagen op het water vooral), en de frames per seconde. Graag even spelen en melden.
