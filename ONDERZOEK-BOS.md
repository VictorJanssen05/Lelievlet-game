# Onderzoek: bos en sfeer rond de Kralingse Plas

**Stand 2026-12-25:** de eigen bomen zijn vervangen door TreeGen Studio (MIT, https://github.com/SamG-Coder/ProcThreeTree). Zelfgemaakte bomen waren te dicht; Victor koos deze naast ez-tree. Werkwijze: `tools/bomen/`.

Datum: 2026-12-20. Onderzoek door Gemini; links, licenties en modelgroottes nagekeken door Claude. Klaar: nevel en luchtkleur, het verre bos en de volledige bomen dichtbij. Volgende: oeverrand (riet, struiken, huizen) en daarna leven en licht.
De cijfers zijn een inschatting, geen meting, tenzij er "gemeten" staat.

## 1. Waar zit het probleem?

Punten: hoe zwaar een onderdeel meetelt voor de sfeer (samen 100) en hoe het er nu voor staat.

| Onderdeel | Gewicht | Nu (1-10) | Wat er mis is |
|---|---|---|---|
| Bosrand en silhouet | 30 | 2 | Ronde bollen op een steel, overal gaten, geen onderbegroeiing |
| Licht en schaduw in het bos | 15 | 2 | De bomen rond de plas geven geen schaduw |
| Nevel en diepte | 15 | 3 | Mist is zo dun dat de overkant even scherp is als de steiger |
| Oeverrand (riet, struiken, overhangende takken) | 15 | 3 | Harde streep tussen water en land |
| Eenheid van kleur | 10 | 3 | Felrood, oranje en groen door elkaar |
| Weerspiegeling van het bos | 5 | 6 | Techniek is er al, bomen op laag 1 spiegelen vanzelf mee |
| Gebouwen aan de oever | 5 | 2 | Blokhuizen met een gat als raam |
| Beweging (blaadjes, vogels, wind, geluid) | 5 | 3 | Weinig leven aan de kant |

Gemeten op een RTX 4060-laptop, niveau Ultra: ongeveer 13 miljoen driehoeken per beeld vanaf de steiger (vooral door het terrein en de boten) en 0,7 tot 0,8 miljoen midden op de plas. Duizenden volledige terreinbomen van elk 60.000 driehoeken of meer passen daar niet bij; impostors wel.

## 2. Tien manieren om een bos te maken

Weging: realisme 30, past bij onze eigen bomen 20, snelheid 25, weinig werk 15, weinig risico 10.

| Manier | Score | Voordeel | Nadeel |
|---|---|---|---|
| Eigen terreinbomen "fotograferen" (impostors), met echte bomen vooraan en een silhouetring achteraan | **85** | Precies dezelfde bomen als op het terrein, heel goedkoop per boom, geen downloads | Fotografeer-script en shader moeten we maken |
| Zelfde aanpak met extra soorten uit ez-tree | 78 | Meer soorten | Moet qua stijl passend worden gemaakt |
| Kruiskaarten (2-3 platte plaatjes per boom) | 72 | Snel klaar | Van opzij en dichtbij zie je de platte kaarten |
| Alleen silhouetringen | 72 | Bijna gratis | Alleen mooi vanaf ongeveer 150 m |
| Volledige terreinbomen overal | 67 | Mooist | 60.000 tot 200.000 driehoeken per boom: niet te draaien |
| Terrain3D met instancer | 65 | Goed onderhouden | Ons terrein moet om; veel werk |
| Huidige bomen opknappen | 62 | Klein werk | Blijft zichtbaar nep |
| Scatter of Spatial Gardener | 62 | Handig plaatsen | Lost alleen het plaatsen op, niet het uiterlijk |
| 360-graden-fotopanorama | 62 | Bijna gratis | Geen diepte als je vaart |
| Poly Haven-fotoscans overal | 49 | Fotorealistisch | 1,7 tot 4,8 miljoen driehoeken per boom |

Een impostor is een plat kaartje met foto's van de boom vanuit meerdere hoeken. Het kaartje kiest zelf de foto die bij je kijkrichting hoort.

## 3. Voorgestelde opbouw

| Afstand tot de camera | Wat er staat |
|---|---|
| Dichtbij (Normaal 25 m, Hoog 50 m, Ultra 80 m) | Volledige terreinbomen met echte takken, losse bladeren en schaduw, plus struiken en riet |
| Halfver (tot 40-220 m) | Lichte 3D-versie van dezelfde bomen |
| Ver (tot 900 m) | Impostors zoals in het prototype |
| Achterste rijen | Een of twee silhouetringen die in de nevel oplossen |

- **Vloeiende overgang:** elke boom houdt op alle afstanden dezelfde plek, vorm, kleur en hoogte, en vervaagt tussen de versies. Alleen de paar bomen binnen de straal zijn zwaar.
- **Instelbaar:** de afstanden staan als `bos_dichtbij` en `bos_halfver` in `scripts/core/beeld_lijst.gd` (nu nog "gepland").
- **Bosrand in lagen:** riet, dan struiken en wilgen, dan hoge bomen van 15 tot 25 m. Geen gaten waar je doorheen kijkt.
- **Kleur:** ongeveer 80% groentinten, 20% goud en bruin. Geen felrood.
- **Huizen:** aan de oever weghalen of achter het bos zetten. Molens, pannenkoekenhuis en skyline blijven als herkenningspunt.
- **Nevel:** meer mist op afstand, een dunne laag boven het water en `fog_aerial_perspective`, zodat bomen de kleur van de lucht krijgen. De watermist (`u_fog_density`) moet gelijk meelopen.
- **Zonnestralen:** volumetrische mist bestaat al op Hoog en Ultra, maar stopt bij 240 m. Voor de verre oever is een goedkope lichtwaas genoeg.
- **Wolken:** de huidige lucht is goed. Wel toevoegen: wolkenschaduw die over bos en water trekt.
- **Leven:** dwarrelende blaadjes rond de camera bij de oever, blaadjes op het water, vogels boven het bos en bosgeluid dat harder wordt bij de kant.

## 4. Bouwstappen

1. Nevel, kleur en huizen. Klein werk, meteen zichtbaar.
2. Fotografeer-script: 4 tot 6 terreinbomen omzetten naar impostors.
3. Nieuw bos in lagen plaatsen, oude bollen weg (`scripts/world/terrein/bos.gd`, `_build_vegetation` in `world_builder.gd`).
4. Oeverrand: riet, struiken, overhangende wilgen.
5. Blaadjes, vogels, geluid, wolkenschaduw.

Na elke stap: beelden vanaf dezelfde vier plekken en het aantal driehoeken vergelijken.

## 5. Gratis materiaal

Bestaan en grootte zijn nagekeken. Poly Haven en ambientCG geven alles uit onder CC0 (vrij te gebruiken, ook in een openbare repo).

| Wat | Link | Oordeel |
|---|---|---|
| Wilgenschors | https://polyhaven.com/a/bark_willow_02 | Bruikbaar (5,7 MB op 1K) |
| Eikenschors | https://polyhaven.com/a/jolcham_oak_bark_01 | Bruikbaar (8,9 MB) |
| Bosgrond met blad | https://polyhaven.com/a/leaves_forest_ground | Bruikbaar (5,4 MB) |
| Varen | https://polyhaven.com/a/fern_02 | Bruikbaar (6.232 driehoeken) |
| Struik | https://polyhaven.com/a/shrub_03 | Bruikbaar (16.955), soort nog bekijken |
| Bladeren | https://ambientcg.com/view?id=LeafSet016 en `LeafSet024` | Bruikbaar, ook voor dwarrelblaadjes |
| Kleine boom | https://polyhaven.com/a/tree_small_02 | Te zwaar (4,7 miljoen); alleen om te fotograferen |
| Eilandboom | https://polyhaven.com/a/island_tree_01 | Te zwaar (3,7 miljoen) en geen Nederlandse boom |
| Bosvogels | https://freesound.org/people/bajko/sounds/385280/ | Licentie niet nagekeken |

| Hulpmiddel | Licentie volgens GitHub | Laatste wijziging |
|---|---|---|
| [godot-imposter](https://github.com/zhangjt93/godot-imposter) | MIT | 2025-08 |
| [ez-tree](https://github.com/dgreenheck/ez-tree) | MIT | 2026-07 |
| [Terrain3D](https://github.com/TokisanGames/Terrain3D) | MIT | 2026-12 |
| [Scatter](https://github.com/HungryProton/scatter) | MIT | 2026-09 |
| [SunshineClouds2](https://github.com/Bonkahe/SunshineClouds2) | MIT | 2026-09 |
| [Spatial Gardener](https://github.com/dreadpon/godot_spatial_gardener) | MIT | 2025-03 |
| [gdTree3D](https://github.com/JekSun97/gdTree3D) en [Sky3D](https://github.com/TokisanGames/Sky3D) | Niet herkend door GitHub: eerst zelf lezen | 2026 |

Geen enkele add-on is door ons getest op Godot 4.8. Niet in de openbare repo zetten: materiaal van Fab/Megascans, de Unity Asset Store of met een NC-licentie.

## 6. Waar we op moeten letten

- **Natuurkunde niet aanraken:** de luwte komt uit `LakeData.shelter_at`. Het nieuwe bos is alleen uiterlijk.
- **Eigen toevalsgenerator:** gebruik voor het bos niet `env.rnd()`, want dan verschuiven andere dingen die dezelfde reeks gebruiken.
- **Spiegeling tekent alles dubbel:** laat de spiegelcamera alleen impostors zien.
- **Verre bladeren verdwijnen** als de doorzichtigheid niet bewaard blijft in de kleinere texturen (importoptie voor alpha-dekking aanzetten).
- **Vier beeldniveaus:** alles moet via `scripts/core/grafisch.gd`, met op Laag alleen impostors en silhouetten.
- **Terrein van Maasgroep 18 vrijhouden** met `site.contains(x, z, 8.0)`.
