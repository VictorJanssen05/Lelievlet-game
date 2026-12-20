# Onderzoek: grafische technieken

Datum: 2026-12-20. Onderzoek door Gemini, aangevuld en deels nagekeken door Claude. Winst (1-10) is een inschatting voor dit spel.
Gemini las alleen zoekresultaten, geen volledige webpagina's.

## De gevraagde begrippen

| Begrip | Wat het is | Nu in het spel | Volgende stap | Winst |
|---|---|---|---|---|
| Displacement mapping | Het oppervlak echt verplaatsen | Ja: 8 golven verplaatsen het water | Grond langs de oever minder vlak maken | 8 |
| Procedural texture | Textuur uit een formule in plaats van een foto | Ja: schuim, lucht, vuil op muren | Zelfde aanpak voor wolkenschaduw en mos | 8 |
| Alpha mask | Vorm van een blad uitsnijden uit een vlak | Ja: bladeren en boomkronen | Dekking op afstand bewaren, anders worden kronen kaal | 8 |
| Fractal tree | Takken die zich steeds kleiner herhalen | Ja: onze terreinbomen groeien zo | Meer soorten, zoals wilg, berk en populier | 7 |
| Soft shadows | Zachte schaduwranden | Deels: vaste zachtheid | Vager met afstand: `zongrootte` (instelbaar, staat uit) | 7 |
| Planar reflection | Spiegelbeeld met een tweede camera | Ja, voor het hele water | Alleen lichte bomen laten spiegelen | 9 |
| Flow map distortion | Water laten stromen volgens een kaart | Nee | Pas nuttig bij de parkoersen met stroming (Tier 4) | 4 |
| Particle system (spray) | Veel losse druppels | Deels: 160 bolletjes via de processor | Druppels en waternevel op de videokaart (`GPUParticles3D`) | 7 |
| Ambient occlusion | Donker in hoeken en kieren | Ja: SSAO en SSIL | Ook in de kaartjesbomen bakken (zit in het prototype) | 8 |
| Volumetric lighting | Zichtbare zonnestralen | Ja, tot 240 m | Verder laten reiken met `mist_ver`, of nevelwolkjes bij de oever | 7 |

## Verwante technieken die de moeite waard zijn

| Techniek | Wat het doet | Kosten | Winst |
|---|---|---|---|
| Impostors | Foto's van bomen op kaartjes | Laag | 10 |
| Levels of detail | Volledige bomen dichtbij, licht halfver, kaartjes ver weg | Laag | 9 |
| Wolkenschaduw | Donkere vlekken schuiven over bos en water | Laag | 9 |
| Verte kleurt mee met de lucht | Overkant lijkt verder weg (`nevel_lucht`) | Laag | 8 |
| Doorschijnend blad | Zon schijnt door bladeren en zeil (zit er deels in) | Laag | 8 |
| Vogels en insecten | Leven boven bos en water | Laag | 8 |
| Natte randen | Donkere, glanzende kade en oever vlak boven het water | Laag | 7 |
| Contactschaduw | Fijne schaduw waar dingen elkaar raken | Middel | 7 |
| Kleurpalet (LUT) | Eén filmische kleursfeer over alles | Laag | 7 |
| Schuim uit golfvorm | Schuim precies waar een golf samenknijpt | Laag | 6 |
| Vlekken en mos (decals) | Breekt strakke muren en steigers | Laag | 5 |
| Lichtbreking in ondiep water | Bodem zichtbaar bij de oever | Middel | 5 |
| Regenringen en druppels | Voor een weersysteem | Laag | 5 |

**Niet doen:** bewegingsonscherpte, kleurranden en filmkorrel (winst 1), FFT-oceaan (te zwaar, bedoeld voor de zee), spiegeling uit het schermbeeld (wij hebben al beter).

## Voorgestelde volgorde

1. Bos met drie afstandslagen (zie [ONDERZOEK-BOS.md](ONDERZOEK-BOS.md)).
2. Nevel en luchtkleur afstemmen.
3. Wolkenschaduw over bos en water.
4. Dekking van ver blad bewaren.
5. Vogels en dwarrelblad.
6. Natte randen en contactschaduw.
7. Spetters en waternevel op de videokaart.
8. Kleurpalet als laatste, als de rest klopt.

## Nog uit te zoeken

- **Wolkenschaduw:** Gemini stelt een projectietextuur op de zon voor. Reken daar niet op; een gedeelde wolkenruis in de shaders van water, bos en grond is de veilige weg.
- **Contactschaduw** vraagt volgens Gemini een projectinstelling en een herstart. Nog niet geprobeerd, dus nog niet in de instellingenlijst.
- **Vereenvoudigen in de verte** (`mesh_lod_threshold`) deed bij onze modellen niets: ze hebben geen vereenvoudigde versies.
