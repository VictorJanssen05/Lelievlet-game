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
- Vanaf het startpunt ligt het open water tussen kompaskoers ~60° en ~200° (zeker 400 m ver). Ligt een boei op of vlak bij het land, dan meldt de loader dat (zie het Godot-uitvoervenster of `tests/test_course.gd`).
- Halve wind = 90° van `from_deg` af. Met wind uit 225° is 135° halve wind en 125° iets ruimer.
