# Plan: personages, rondlopen en op- en afstappen

Status: **gekozen: optie A, later B** (Sasha, 19-12-2026). **Stap 1 en 2 zijn gebouwd** (lopen, zwemmen, in- en uitstappen, stuurman en bemanningslid in de boot). **Stap 3 is gebouwd** ("Jouw zeiler", zonder de extra spullen waar Sasha nog over beslist). **Stap 4 is gebouwd** (19-12-2026 avond): andere spelers lopend zien en meevaren in elkaars boot (alleen in de Claude-versie). Volgende: stap 5 (extra's).

## Wat we willen

- Een eigen personage dat je kunt aanpassen (uiterlijk, kleding).
- Rondlopen over het terrein en over de steigers.
- Op- en afstappen van de boot.
- Het personage zit zichtbaar in de boot tijdens het zeilen (sturen, uithangen).
- Meerdere personages tegelijk in één boot.
- Niet levensecht, wel mooi, en het moet tot de verbeelding spreken.

## Wat andere spellen doen

| Spel | Wat we ervan leren |
|---|---|
| **Sea of Thieves** | Het beste voorbeeld voor ons: je loopt rond óp een varend schip, iedere speler heeft een taak (roer, zeilen). Gestileerde, overdreven figuren naast mooi, echt water. Die combinatie werkt dus. |
| **A Short Hike** | Eenvoudige low-poly figuren, kleine kleurpaletten en een pixelfilter eroverheen. Gemaakt in ongeveer 4 maanden: met weinig middelen veel sfeer. |
| **Lil Gator Game** | Dieren als hoofdpersoon, cartoon maar met echte bewegingen. Verkleden is "de kern van het spel". Gebaseerd op A Short Hike. |
| **Animal Crossing** | Grote hoofden, korte lijfjes, veel kleding en kleur: iedereen herkent zijn eigen figuur meteen. |
| **Roblox / Minecraft** | Heel eenvoudige blokfiguren, maar eindeloos aan te passen. Werkt omdat spelers zichzelf erin kwijt kunnen, niet omdat het mooi getekend is. |
| **Fall Guys** | Eén eenvoudige vorm ("boontje") met honderden pakjes. De vorm blijft herkenbaar, de kleding maakt het persoonlijk. |

Wat deze spellen gemeen hebben:
1. **Grote hoofden en duidelijke vormen**: van een afstand en op een telefoon nog goed te zien.
2. **Weinig details, veel kleur**: het personaliseren zit in kleuren en een paar losse onderdelen (hoed, haar, jas).
3. **Overdreven, levendige bewegingen**: dat geeft karakter, meer dan details in het model.
4. **Bij het thema passende kleding**: bij ons scouting (zwemvest, das in clubkleuren, pet).

## Drie opties

### A. Zelfgemaakt "poppetje" in code (aanrader om mee te beginnen)

Het personage wordt opgebouwd uit eenvoudige vormen, zoals nu al de bemanning in de boot (`person()` in `boat.js`), maar mooier: groot hoofd, ogen, haar, armen en benen die bewegen. De bewegingen (lopen, zitten, sturen, uithangen, zwaaien) worden in code gemaakt.

- **Aanpassen:** huidskleur, 6–8 kapsels, pet/hoed/geen, jaskleur, zwemvest aan/uit, scoutingdas in de kleuren van de groep, broek.
- **Voordelen:** geen bestanden of downloads nodig (past bij hoe het spel nu gebouwd is), heel licht voor telefoons, makkelijk door te sturen bij samen varen (alleen een paar getallen), we bepalen de stijl helemaal zelf.
- **Nadelen:** de bewegingen zijn eenvoudiger dan bij een echt geanimeerd model, en het ontwerp moet goed zijn, anders ziet het er goedkoop uit.

### B. Kant-en-klare low-poly figuren (gratis, CC0)

Gratis pakketten zoals **KayKit Adventurers** of **Quaternius Universal Base Characters**. Die zijn al geanimeerd (75 tot 120+ bewegingen, ook zitten en zwaaien) en vrij te gebruiken (CC0, geen naamsvermelding nodig). Ze worden als `.glb`-bestand geladen met de GLTFLoader van three.js, zonder npm.

- **Aanpassen:** kleuren wisselen en losse spullen (hoeden, tassen) erbij.
- **Voordelen:** ziet er meteen professioneel uit, met goede, vloeiende bewegingen.
- **Nadelen:** extra bestanden om te downloaden (1–3 MB), een bekende "asset-store"-look die ook in veel andere spellen zit, en een eigen houding voor uithangen in de boot moet erbij gemaakt worden.

### C. Dieren van de Kralingse Plas (meest verbeeldend)

Net als Lil Gator Game: je speelt een **eend, fuut, bever, reiger of kikker** met scoutingkleding aan. Je kiest eerst een dier en daarna kleding.

- **Voordelen:** heel eigen en herkenbaar, past bij de plek (Kralingse Plas), en grappig voor kinderen en voor de groep.
- **Nadelen:** het meeste ontwerpwerk (elk dier een eigen model), en de bewegingen moeten per dier kloppen. Kan met code (zoals A) of met modellen uit Blender.

**Combinatie:** begin met A en bouw het zo dat het model later te vervangen is door B of C. De besturing, het lopen, de stoelen in de boot en het samen varen werken dan voor elke optie hetzelfde.

## Hoe het gaat werken (voor alle opties)

**Besturing:**
- Laptop: WASD lopen, muis/slepen kijken, spatie springen, **E** = instappen / uitstappen.
- Telefoon: joystick links, knop "Instappen".

**Lopen:**
- Hoogte van de grond uit `groundH()` (bestaat al).
- Steigers als looppad: `PIERS` bestaat al sinds de botsingen.
- Op het water: niet lopen. Val je erin, dan zwem je.

**Instappen:**
- Sta je binnen 3 m van de boot (aan de steiger of de kant), dan verschijnt "E: instappen".
- Uitstappen kan alleen als de boot stilligt naast een steiger of de kant.

**Stoelen in de boot:**
- **Roer** (stuurt), **midden** (bedient de fok) en **voor** (passagier).
- Wie aan het roer zit, bestuurt de boot zoals nu. Een tweede speler kan de fok doen (zoals in Sea of Thieves: samen een boot varen).
- De figuren hangen vanzelf uit naar de loefkant; dat zit nu al in `poseBoat`.

**Samen varen:**
- Je stuurt mee welk personage je hebt en waar je bent: lopend (x, z, richting) of in de boot van speler X op stoel Y.
- Zo kunnen meerdere spelers in één boot zitten.
- Dit werkt alleen in de Claude-versie, totdat er een eigen server is.

**Camera:**
- Lopend: achter het personage.
- In de boot: zoals nu.

## Bouwvolgorde (na de keuze)

1. **Personage + lopen:** model, loop- en stilstaanbeweging, camera, lopen over gras, paden en steigers (laptop en telefoon).
2. **In- en uitstappen:** stoelen in de boot, de figuur zit aan het roer en hangt uit, uitstappen aan de steiger.
3. **Aanpassen:** scherm "Jouw zeiler" bij de start, keuze bewaard op het apparaat.
4. **Meerdere personages:** samen in één boot (stoel kiezen, fok bedienen), andere spelers lopend zien.
5. **Extra's:** zwemmen na omslaan, zwaaien, het clubhuis in, en spullen die je kunt vinden of verdienen (zoals de verzamelspullen in Lil Gator Game).

## Stap 3: plan van aanpak "Jouw zeiler" (voorstel 19-12-2026)

**Doel:** in een paar tikken een zeiler maken die je herkent als "van jou", op de laptop en op de telefoon, zonder dat het spel daar zwaarder van wordt.

### Hoe het eruitziet
- **Geen apart 3D-venster.** De camera zoomt in op je eigen zeiler op de steiger (van voren, licht van opzij). Zo zie je hem meteen in de echte wereld, en kost het geen extra rekenkracht. Slepen draait het figuur rond.
- **Paneel:** op de laptop rechts, op de telefoon onderin (het figuur blijft dan bovenin zichtbaar). Tabbladen:
  1. **Gezicht:** huidskleur.
  2. **Haar:** kapsel (6) en haarkleur (6).
  3. **Hoofd:** hoed (geen / pet / muts / zonnehoed) en kleur.
  4. **Kleding:** kleur jas en broek.
  5. **Scouting:** zwemvest aan/uit, das met twee kleuren.
  6. **Naam:** het naamveld (staat nu in het hulpscherm) komt hierheen.
- **Knoppen onderin:** 🎲 **Willekeurig**, ↶ **Terug** (vorige keuze), ✔ **Klaar**. Bij Klaar zwaait je zeiler even.
- Kleuren als ronde vakjes, kapsels en hoeden als knoppen met naam. Alles groot genoeg voor een vinger (minstens 44 px).

### Wanneer
- **Eerste keer:** na "Beginnen" opent "Jouw zeiler" vanzelf. Daarna nooit meer vanzelf.
- **Later:** knop 👕 in het rijtje knoppen en toets **P** ("pak"). Alleen te voet; in de boot zegt de knop "Stap eerst uit".
- Terwijl het paneel open is, staat lopen stil en doen de toetsen niets in het spel.

### Opslaan en samen varen
- Bewaard op je eigen apparaat (`localStorage` `lv_look`, zoals nu). Kapotte of oude gegevens worden gerepareerd door `cleanLook()`.
- **Samen varen:** je uiterlijk gaat mee in je status (een rijtje van ~10 getallen). Andere spelers zien dan **jouw zeiler aan het roer van jouw boot**, in plaats van het oude poppetje. Lopend zien van andere spelers blijft voor stap 4.

### Bouwen in deze volgorde
| | Wat | Bestand |
|---|---|---|
| 3a | Paneel met tabbladen, keuzes werken direct op het figuur, opslaan | nieuw `src/ui/wardrobe.js`, CSS in `src/index.html` |
| 3b | Camera-close-up en ronddraaien met slepen, lopen pauzeren | `src/core/walker.js`, `src/core/loop.js` |
| 3c | Willekeurig, Terug, Klaar met zwaaien (nieuwe beweging `wave`) | `src/render/character.js` |
| 3d | Eerste keer vanzelf openen, knop 👕 en toets P, naamveld verhuist | `src/ui/input.js`, `src/core/multiplayer.js` |
| 3e | Uiterlijk meesturen; zeilers aan het roer van andere spelers | `src/core/multiplayer.js` |
| 3f | Testen (laptop, telefoon, licht/donker water op de achtergrond), documenten bijwerken | `WIJZIGINGEN.md`, `CLAUDE.md` |

### Testen
- In de browser (Playwright): paneel openen, elke keuze aanklikken, controleren dat het figuur verandert, pagina herladen en controleren dat de keuze er nog is, kapotte `lv_look` in `localStorage` zetten en controleren dat het spel gewoon start.
- Telefoonformaat 390×844: paneel past, figuur zichtbaar, knoppen groot genoeg. Foto's maken van een paar zeilers.
- `npm run check` groen.

### Te beslissen door Sasha
1. **Extra spullen**, nu of later? Bijvoorbeeld: bril of zonnebril, sproeten, baard, scoutingblouse in plaats van jas, rugzak, zeilhandschoenen.
2. **Kleuren van de das:** moet de das van de Maasgroep er standaard in, en welke kleuren zijn dat?
3. **Bemanningslid** ook kunnen aanpassen, of blijft dat een willekeurige zeiler?

## Bronnen

- [A Short Hike: hoe de look gemaakt is (itch.io)](https://itch.io/post/1081459) · [Edge: The Making Of A Short Hike](https://www.pressreader.com/australia/edge/20200813/281556588171738)
- [Lil Gator Game: animaties](https://gamedeveloper.com/design/the-exaggerated-animations-and-tottering-wobble-bones-of-lil-gator-game) · [Lil Gator Game op Wikipedia](https://www.Wikipedia.org/wiki/Lil_Gator_Game) · [Xbox Wire over Lil Gator Game](https://news.xbox.com/en-us/2023/10/10/fall-ing-for-lil-gator-game/)
- [KayKit Adventurers (CC0)](https://kaylousberg.itch.io/kaykit-adventurers) · [KayKit animaties](https://opengameart.org/content/kaykit-character-animations) · [Quaternius Universal Base Characters (CC0)](https://quaternius.com/packs/universalbasecharacters.html)
