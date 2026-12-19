# Parkoersen (`data/courses/*.json`)

Elk bestand hier is één parkoers. **Makkelijkst: maak het in het spel met de parkoers-editor (knop **"Parkoers maken"** rechtsboven in het spel, F4, of "Zelf een parkoers maken" in het hoofdmenu onder *Parkoers varen*).** Klik op de kaart, test meteen, en sla op. Vanuit de Godot-editor komt het bestand hier terecht (committen!); in het gedownloade spel in `user://courses/` (Windows: `%APPDATA%\Godot\app_userdata\Lelievlet op de Kralingse Plas\courses\`), dat bestand kun je hierheen kopiëren.

 Het spel (`CourseLoader`, WP-3.1) leest ze vanzelf in: een nieuw bestand verschijnt meteen in het keuzescherm (**Y** in het spel) en in het hoofdmenu onder *Parkoers varen*. Test het daarna met `tests/test_course.gd` (die controleert alle bestanden in deze map).

## Voorbeeld

```json
{
	"id": "T1-01",
	"name": "Eerste rak over de plas",
	"tier": 1,
	"order": 1,
	"description": "Uitleg voor de speler (1–2 zinnen).",
	"anchor": "start",
	"wind": {"from_deg": 225, "bft": 3, "seed": 1337},
	"start": {"brg": 0, "dist": 0, "heading_deg": 125},
	"gates": [
		{"type": "start", "brg": 125, "dist": 35, "width": 28},
		{"type": "gate", "brg": 118, "dist": 150, "width": 18},
		{"type": "mark", "brg": 110, "dist": 220, "rounding": "port", "label": "Gele boei"},
		{"type": "finish", "brg": 125, "dist": 390, "width": 24}
	],
	"penalties": {"buoy_hit_s": 5},
	"stars": {"3": 225, "2": 290, "1": 480},
	"time_limit_s": 480
}
```

## Velden

| Veld | Betekenis |
|---|---|
| `id`, `name`, `description` | Code (`T1-01`), naam en uitleg in het keuzescherm. |
| `tier`, `order` | Sortering: tier 0 = test, 1–5 = campagne uit `GAMEPLAN.md` §4.2. |
| `anchor` | Nulpunt voor alle posities. `"start"` = startpunt bij de steiger van Maasgroep 18 (aanrader), `"world"` = midden van de kaart, of `{"x": .., "z": ..}`. |
| `wind` | `from_deg` = waar de wind **vandaan** komt (kompas: 0 = N, 90 = O, 225 = ZW). `bft` (1–6) of `speed_ms`. `seed` = vaste vlagen, zodat iedereen dezelfde wind krijgt. `gusts: false` = geen vlagen. |
| `start` | Waar de boot begint en welke kant hij op wijst (`heading_deg`, kompas). |
| `gates` | De doelen **in volgorde**. Positie met `brg` (kompaskoers vanaf het anker, graden) + `dist` (meters), of met `x` (meters naar het oosten) + `z` (meters naar het zuiden). |
| `type` | `start` (alleen als eerste; oranje boeien, de klok start als je eroverheen vaart), `gate` (rood links, groen rechts), `mark` (één gele boei om te ronden), `finish` (alleen als laatste; witte boeien). |
| `width` | Breedte van een poortje in meters (standaard 18, startlijn 28). |
| `heading_deg` | Richting waarin je door een poortje moet. Weglaten = richting vanaf het vorige punt. |
| `rounding` | Bij `mark`: `"port"` = over bakboord (boei aan je **linker**hand), `"starboard"` = over stuurboord. |
| `label` | Naam in beeld (standaard "Poortje 1", "Boei", ...). |
| `penalties.buoy_hit_s` | Strafseconden per geraakte boei (standaard 5). |
| `stars` | Maximale **nettotijd** (tijd + straf, in seconden) voor 3, 2 en 1 ster. Moet oplopen. |
| `time_limit_s` | Daarna is de rit mislukt. |

## Tips

- Een lelievlet vaart bij 3 Bft ongeveer **1,7 m/s** (halve wind). Reken de 3-sterrentijd daarmee uit en test hem.
- Sterrentijden ijken: `tests/test_tier1.gd` laat de `CourseAutopilot` (`scripts/ai/course_autopilot.gd`) elk Tier 1-parkoers met de echte fysica varen; hij kan ook opkruisen en gijpen. Kopieer die aanpak voor een nieuwe tier en zet 3 sterren ~10 % boven zijn tijd. Opkruisen gaat traag (~0,6 m/s richting de wind, inclusief wenden).
- Vanaf het startpunt ligt het open water tussen kompaskoers ~60° en ~200° (zeker 400 m ver). Ligt een boei op of vlak bij het land, dan meldt de loader dat (zie het Godot-uitvoervenster of `tests/test_course.gd`).
- Halve wind = 90° van `from_deg` af. Met wind uit 225° is 135° halve wind en 125° iets ruimer.

## Aanleggen, drenkeling en steigers (WP-3.3)

Naast `start`/`gate`/`mark`/`finish` zijn er twee doeltypes die door de `DockChecker` (`scripts/gameplay/dock_checker.gd`) beoordeeld worden. Een parkoers mag op een aanlegplek eindigen (dan is er geen `finish` nodig).

```json
{"type": "dock", "brg": 130, "dist": 150, "heading_deg": 225, "side": "port", "length": 8, "depth": 3}
{"type": "mob", "brg": 128, "dist": 90, "radius": 2.0}
```

| Veld (`dock`) | Betekenis |
|---|---|
| positie (`brg`/`dist` of `x`/`z`) | Midden van de **steigerkant** waar je langs komt te liggen. |
| `heading_deg` | Kant waar je boeg naar moet wijzen als je ligt (kompas). Weglaten = richting vanaf het vorige punt. |
| `side` | Steiger aan **bakboord** (`"port"`, standaard) of **stuurboord** (`"starboard"`) van je boot. |
| `length`, `depth` | Aanlegvak in meters: lengte langs de steiger (standaard 8, min. 5,5) en breedte het water in (standaard 3). |
| `jetty` | `false` = geen steiger bouwen (bv. aanleggen langs een bestaande kade). Standaard wordt er een botsbare steiger van `length + 10` m gebouwd (`jetty_length`). |
| `max_angle_deg`, `bow_either_way` | Hoe scheef je mag liggen (standaard 25°) en of de boeg ook andersom mag. |
| `hold_s` | Zo lang moet je stil (< 0,25 m/s) in het vak liggen (standaard 3 s). |
| `wal` | `"hoger"` of `"lager"`. Weglaten = berekend uit de wind (wind waait van de steiger af = hoger wal, op de steiger = lager wal). |

**Beoordeling:** het vak kleurt live groen (< 0,4 m/s), geel (< 0,8) of rood. Aankomen onder 0,4 m/s = 3 sterren, onder 0,8 = 2, anders 1; meer dan `max_angle_deg` scheef = 1 ster minder; een harde klap (≥ 0,8 m/s loodrecht) tegen de steiger = max. 1 ster. De eindscore is de laagste van tijd-sterren en aanleg-sterren. Een harde klap tegen de wal of een andere steiger tijdens de rit geeft ook max. 1 ster.

**Drenkeling (`mob`):** een oranje pop. Opgepikt als hij binnen `radius` (standaard 2 m) van je romp is terwijl je minder dan 0,8 m/s vaart (onder 0,4 = 3 sterren). Te hard langs = melding, gewoon opnieuw proberen.

**Losse steigers** (bv. om vanaf af te varen): op het hoofdniveau van het bestand
`"jetties": [{"brg": 150, "dist": 220, "heading_deg": 90, "length": 24, "width": 1.8}]` (positie = midden van de steiger).

De parkoers-editor in het spel kent `dock`, `mob` en `jetties` nog niet: maak die met de hand in JSON.
