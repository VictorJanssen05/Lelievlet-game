# Overdracht: onderdelen van de webversie die de Godot-versie kan overnemen

Geschreven 19-12-2026 (avond), na de overstap van `main` naar Godot. De webversie staat op tak `web`. Hieronder staat per onderdeel **wat het doet, hoe het werkt en waar de code staat**, zodat het in Godot (GDScript) nagebouwd kan worden. De details en keuzes staan in `WIJZIGINGEN.md`, `DECISIONS.md` en `CLAUDE.md` op deze tak.

Sommige punten staan al in het GAMEPLAN van de Godot-versie: lessen/manoeuvredetectie, aanleggen, man over boord, wedstrijden. Gebruik dit document dan als voorbeeld van wat er in de webversie al werkte en getest is.

## 1. Zeilers (personages)

`src/render/character.js`, `src/core/walker.js`, `src/ui/wardrobe.js`

- **Figuur uit eenvoudige vormen**, geen model of animatiebestanden. Kijkt naar +x, voeten op y = 0, heup op 0,75 m. Groot hoofd (r 0,19 m, ~1,64 m totaal).
  - Ogen met glinster, knipperen (elke ~4,3 s, soms twee keer), wenkbrauwen, neus, wangen, mond (glimlach; brede lach als je hard vaart; rond "oh" bij hellen, omslaan en zwemmen).
  - Kapsels: kort, lang, staart (zwaait mee), krullen, knot, kaal, pony, stekeltjes.
  - Hoeden: geen, pet, muts, zonnehoed, scoutshoed.
  - Jas met rits en kraag, zwemvest met band, scoutingdas (twee kleuren), riem met gesp, lange of korte broek, sneakers met witte zool.
- **Bewegingen in code** (`pose(state)`): staan (ademen, rondkijken, gewicht verplaatsen), lopen, rennen, springen, landen, zwemmen, zitten (benen bungelen), sturen, uithangen (leunt naar buiten bij hellen), bukken onder de giek (overstag/gijp), zwaaien (staand en zittend).
- **Arm-IK** (`reach(hand, punt)`, twee botten): de stuurman houdt de helmstok vast (beweegt mee met het roer), de bemanning houdt de schoten vast, de visser houdt zijn hengel vast.
- **Uiterlijk kiezen** ("Jouw zeiler", P): tabbladen Gezicht, Haar, Hoofd, Kleding, Scouting, Naam; Willekeurig/Terug/Klaar; camera zoomt in; bewaard op het apparaat; gaat mee bij samen spelen als rijtje van 11 getallen.
- **Snelheid:** detailniveau (> 24 m geen kleine onderdelen, > 170 m niet tekenen) en zeilers niet in de waterspiegeling scheelde 62% tekenopdrachten (1035 → 398).

## 2. Lopen, in- en uitstappen

`src/core/walker.js`, `src/world/solids.js`

- Start op de steiger, boot langszij. WASD/joystick (ten opzichte van de camera), Shift rennen, spatie springen, diep water = zwemmen, van de steiger stappen = vallen (plons met spatwater).
- Enter = instappen (binnen 3 m), uitstappen alleen bijna stil (< 0,8 m/s) naast een droge plek. Zonder bemanning ligt de boot aan een "meertouw" (veer naar de ligplaats) met losse schoten.
- Harde dingen: huizen, clubhuis, boomstammen (~13.000), molens, palen, bankjes. Opgeslagen in een raster van 16 m, `pushOut()` duwt je eruit.
- Zitten op bankjes en op de rand van de steiger (tussen de palen, benen boven het water).

## 3. Wereld en sfeer

`src/world/npcs.js`, `marina.js`, `ai-boats.js`, `vegetation.js`, `src/render/sky.js`, `spray.js`

- **Scouts:** lopen van steiger naar steiger en zwaaien als je langskomt; zitten op steigerranden en een bankje; twee zijn bezig in aangemeerde boten; één vist aan de kop van een steiger.
- **Haven:** meertouwen en stootkussens, gaffels omlaag op aangemeerde boten, wimpels op de steigerkoppen, bord "MAASGROEP 18" op het clubhuis, bankjes en lantaarns.
- **Natuur:** eendenfamilies (moeder plus kuikens in een rijtje, zwemmen weg van boten), meeuwen (cirkelen, klapperen en zweven), waterlelies in plukjes op rustige plekken.
- **Tijd van de dag** (T): ochtend, middag, avond. 's Avonds lichten ramen, lantaarns en het clubhuisbord op.
- **Weer** (G): zonnig, bewolkt, regen (druppels rond de camera, regengeluid).
- **Geluid:** klapperend zeil, voetstappen (hout of gras), plons, meeuwen- en eendengeluiden. Allemaal gesynthetiseerd, zonder geluidsbestanden.

## 4. Leren zeilen

`src/core/lessons.js`, `src/ui/hud.js`, `src/ui/polar-chart.js`, `src/render/boat.js`

- **Acht lessen** (L), met stappen die vanzelf worden afgevinkt:
  1. halve wind
  2. overstag
  3. gijpen
  4. kruisen naar een boei
  5. bijliggen: fok bak, groot vieren, **roer naar de wind toe** (zonder die stap ging de boot gewoon varen)
  6. man over boord
  7. wedstrijd om drie boeien met stopwatch
  8. aanleggen

  Overstag of gijp telt als de wind van kant wisselt bij een ware windhoek onder of boven de 90°.
- **Logboek** (afstand, topsnelheid, overstag, gijpen, omslaan) en **12 insignes**.
- **Tips voor beginners** (uit te zetten): no-go zone, te veel helling, zwaard op/neer, killend zeil, stilliggen.
- **Verklikkers** op groot en fok, die volgen hoe de verklikkers horen te staan volgens de 4-DOF-fysica (killen / goed / overtrokken).
- **Polardiagram** (O) met doelsnelheid per koers, beste hoek aan de wind en voor de wind, en je eigen records per koers. Uit de fysica gerekend met `tools/polar.mjs`.
- **Automatische fok** (bemanning trimt naar de polar) en **fok bak die aan de loefkant blijft**.

## 5. Samen spelen (alleen in de Claude-artifact)

`src/core/multiplayer.js`

- Andere spelers lopen zien (positie, richting, snelheid, zwemmen, springen, zwaaien, zitten), met een naamkaartje.
- **Meevaren in elkaars boot:** maximaal 2 meevaarders zitten als bemanning en hangen uit. Wie met jou meevaart, neemt de plek van je eigen bemanningslid in.

## 6. Tests

- `tests/browser.test.mjs` start het echte spel in Chromium en controleert dat er geen fouten zijn. Hij werd vanavond gebouwd nadat een opstartfout bijna online ging.
- In CI is hij nog uit: de stap `npx playwright install --with-deps chromium` moet in de workflow, en daarvoor heeft de mini-pc geen recht.
