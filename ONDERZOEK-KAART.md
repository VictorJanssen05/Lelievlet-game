# Onderzoek: de echte Kralingse Plas in het spel

*21 december 2026, Sasha (met Claude Code). Gemini kon niet meedoen: het weektegoed van de Antigravity-CLI was op (weer beschikbaar rond 28 december). Het onderzoek is daarom met open kaart- en 3D-gegevens gedaan.*

## Waarom

- De oude kaart (`data/plas.json`) kwam uit een schermafbeelding van een kaartsite van ±650 pixels. Die is vervaagd en geschaald op de aanname "de plas is 1 km²". Daardoor waren de oevers wazig en was alles ±7% te klein.
- De grond in het spel had maar één punt per 9,2 m. Een oever kan dan niet scherp zijn.
- Het terrein van Maasgroep 18 stond ongeveer bij de uitkijktoren, niet aan het Langepad.
- Er was geen sluis en de skyline bestond uit 26 verzonnen torens.

## Bronnen

| Wat | Bron | Licentie |
|---|---|---|
| Oevers, eilandjes, havens, vaargeul, sluisdeuren, brug, landgebruik, paden, molens, horeca | OpenStreetMap via Overpass (`tools/kaart/bron/*.json.gz`, vragen in `overpass_*.txt`) | ODbL: "© OpenStreetMap-bijdragers" vermelden |
| Ligplaatsen in de jachthavens: hoeveel boten, waar en welke soort (`tools/kaart/maak_havens.py` → `data/havens.json`) | PDOK Luchtfoto, laag *Actueel_orthoHR*; met de hand afgelezen. De steigers zelf komen uit OpenStreetMap | CC BY 4.0 (Beeldmateriaal Nederland) |
| Adres Maasgroep 18 | PDOK Locatieserver: *Langepad 43, 3062CJ Rotterdam* → 51,93625 N 4,50679 O (RD 94456, 439010) | open |
| Gebouwen binnen 2 km | **3D Rotterdam**, thema "Gebouwen (model – LOD1)", als 3D Tiles ([rotterdam.nl/rotterdam-in-3d](https://www.rotterdam.nl/rotterdam-in-3d)) | vrij te gebruiken, gratis |
| Hoge gebouwen tot 7 km (skyline) | **3D BAG** LoD1.3 via WFS ([3dbag.nl](https://3dbag.nl), `BAG3D:lod13`) | CC BY 4.0 |
| Echte omgeving (`tools/omgeving` → `data/omgeving`): vormen en daken van de gebouwen, bouwjaar | **3D BAG** LoD2.2 en LoD1.3 ([3dbag.nl](https://3dbag.nl)), © 3DBAG door tudelft3d en 3DGI | CC BY 4.0 |
| Hoogte van de grond, boomhoogtes, bruggen | **AHN** DTM en DSM 0,5 m via PDOK | CC0 |
| Nieuwe Maas en havens onder de skyline (`tools/omgeving/maak_maas.py` → `data/omgeving/maas.json`) | **BRT TOP10NL** via PDOK, Kadaster | CC BY 4.0 |
| Vorm van Erasmusbrug, Willemsbrug, De Hef en Euromast (`scripts/world/omgeving/iconen.gd`) | opgemeten uit **AHN** DSM en **Luchtfoto** via PDOK | CC0 / CC BY 4.0 |
| Wegen, stoepen, paden, gras, bomen, steigers, hekken, beschoeiing, lantaarns | **BGT** via PDOK | CC0 |
| Kleur van de grond in de verte en van de daken | **Luchtfoto** via PDOK, © Beeldmateriaal Nederland | CC BY 4.0 |
| Wat er langs de oever groeit: riet, gras, ruigte (`tools/omgeving/maak_oever.py` → `data/omgeving/oever.png`) | met de hand ingetekend op de **luchtfoto 2025** via PDOK, © Beeldmateriaal Nederland; waterlijn uit de **BGT** | CC BY 4.0 / CC0 |
| Vaarroute naar de Coolhaven (`tools/route` → `data/route`): water, bruggen, kades, steigers, grond, gebouwen, bomen | **BGT** en **AHN** (CC0) en **luchtfoto** (CC BY 4.0) via PDOK, **3D BAG** (CC BY 4.0) | zie links |
| Baksteen, dakpannen, klinkers, gras en andere oppervlakken | **Poly Haven** ([polyhaven.com](https://polyhaven.com)) | CC0 |

Wat **niet** is gebruikt: Google Street View, Google-satellietbeelden en losse foto's. Daar is geen open toegang voor zonder sleutel, en de licentie staat niet toe dat je ze overtrekt. OpenStreetMap is wel van luchtfoto's overgetrokken (PDOK), dus de oevers zijn tot op een paar meter goed.

## Bevindingen

**De plas** (OSM-relatie 1825553): 1,14 km² water, 17 eilandjes, oeverlengte 6,3 km. Hij is ongeveer vierkant en staat scheef: ±1,3 × 1,3 km in de scheve richting, 1,5 km oost-west en 1,6 km noord-zuid. Het midden ligt op RD (95044, 438938). Dat is nu de oorsprong (0, 0) van de spelwereld; daar lag ook ongeveer het midden van de oude kaart (86% overlap).

**Maasgroep 18** (OSM-punt 2802979978, Langepad 43) ligt aan de westkant, aan het eind van een eigen haventje: x = −581, z = −68 in het spel. De kade ligt 14 m oostelijker. De twee echte steigers voor de kade vallen precies op de steigers van ons terrein (`MaasgroepSite`), en Stella Maris zit in de noordhoek. De **uitkijktoren** (OSM 1951043753) staat ±125 m oostelijker op het schiereilandje tussen het haventje en de plas. Daar stond ons terrein eerst ongeveer.

**Sluis Kralingseverlaat** (OSM-way 451455537): de verbinding tussen de plas en de Boezem, die naar de Rotte loopt. De sluis ligt ±300 m ten zuidwesten van de Maasgroep, aan het eind van een vaargeul van ±250 m langs de jachthavens (WSVR, RZV). Volgens OSM is de kolk **maximaal 25 m lang en 4 m breed**, met puntdeuren aan beide kanten. Vlak voor de binnendeur ligt de vaste **Langepadbrug**. Een vlet met staande mast kan daar in het echt niet onderdoor.

**Molens:** De Lelie en De Ster staan op de **Plaszoom**, de smalle dijk tussen de oostkant van de plas en de sloot erachter (x ≈ 400–430, z ≈ 370–460). Ze stonden eerst ±450 m te ver naar het zuiden.

**Verder:** Pannenkoekenhuis De Nachtegaal en De Schone Lei liggen aan de noordoostkant. Het strand ligt in het noordwesten, Fun Forest (klimbos) in het noordwesten achter het strand en Tennispark Kralingen in het zuidwesten.

**Gebouwen:** het LOD1-model van 3D Rotterdam heeft één hoogte per pand. Hoge torens met een lage onderbouw worden dan één blok op een middelhoogte (de toren van 167 m bij de Zalmhaven werd een blok van 93 m). Voor gebouwen boven 25 m komen de delen en hoogtes daarom uit de 3D BAG LoD1.3. Die geeft bijvoorbeeld een sokkel van 33 m met torendelen van 100 tot 167 m. Beide modellen komen uit dezelfde bronnen: de BAG voor de plattegrond en laserhoogtes (AHN) voor de hoogte.

## Wat er in het spel is veranderd

- `data/plas.json` wordt nu gemaakt door `tools/kaart/maak_plas.py`, uit OSM, met 1024×1024 cellen van 2,3 m (was 512, uit een plaatje). Water is alles wat met de plas verbonden is, dus ook de havens, de vaargeul, de sluiskolk en een stuk Boezem. De buitenste sluisdeur is een dam van 2 m.
- De grond heeft langs het water vakjes van 2,3 m in plaats van 9,2 m (`scripts/world/terrein/grond_mesh.gd`).
- `scripts/world/sluis.gd`: de eenvoudige sluis zonder vaarroute. Met de route staat de sluis in `scripts/world/route/`.
- `scripts/world/stad.gd` + `data/stad.json` (`tools/kaart/maak_stad.py`): 9.899 panden uit 3D Rotterdam binnen 2 km en 1.163 hoge panden uit de 3D BAG tot 7 km, als blokken met ramen in de shader.
- Bomen staan niet meer op wegen, paden, sportvelden en in de stad. Op grasland staan ze alleen langs het water.

## De sluizen en de waterstanden (23 december 2026)

| Wat | Waarde | Bron |
|---|---|---|
| Kolk Kralingseverlaat | 25,00 x 4,00 m, 1,40 m diep, brug 2,50 m hoog | [Brug & sluis](https://sites.google.com/site/brugsluisrivier/), OSM |
| Bediening | knop, op afstand bediend | [WSVR](https://wsvr.nl/nieuws/sluis-kralingse-verlaat-vaker-in-gebruik) |
| Plas en Boezem | NAP -2,35 m en NAP -1,00 m, dus 1,35 m verschil; AHN laat ongeveer hetzelfde zien | zie boven |
| Bergsluis | 85 m lang, 5,9 m breed | [Waterkaart](https://waterkaart.net/gids/sluis.php?naam=Bergsluis) |
| Schie | NAP -0,40 m | **schatting** |
| Deuren, wachtsteiger aan de plaskant, vultijd van 26 s | | **eigen invulling** |

De brede vaargeul voor de sluis komt uit de BGT (`tools/route/maak_geul.py`), de hoogtes rond de sluis uit `tools/omgeving/sluis_peil.py`. Die moet gelijk lopen met `Vaarroute.PEIL` en `SluisBouw.KADE`. De vaarroute zelf: `tools/route/haal.py`, `maak_water.py`, `maak_geul.py`, `maak_vakken.py`, in die volgorde.

## Opnieuw maken

```powershell
python tools/kaart/maak_plas.py                      # data/plas.json + tools/kaart/plas_controle.png
python tools/kaart/zoek_vertrekpunt.py               # na een nieuw parkoers: past alles nog?
python tools/kaart/maak_stad.py --tegels=C:/tmp/r3d --download   # haalt 86 tegels (±18 MB) van 3D Rotterdam binnen 2 km (niet in git)
```

Nodig: Python met `numpy scipy shapely pyproj pillow`.

## Nog niet gedaan / ideeën

- De jachthavens aan de westkant (Aeolus, WSVR, de kade naar de sluis en RZV) staan in het spel; de andere steigers rond de plas nog niet.
- De gebouwen hebben nog geen botsing en geen echte gevels. Ze staan allemaal op dezelfde grondhoogte.
- Bomen uit 3D Rotterdam ("Bomen (model)") zouden het bos nog echter kunnen maken.
