# Beeldinstellingen: uitleg voor wie het menu bouwt

De techniek is klaar, het scherm nog niet. In het hoofdmenu zit nu alleen de knop "Beeld: Hoog" die door de niveaus loopt.

## Waar staat wat?

| Bestand | Inhoud |
|---|---|
| [scripts/core/beeld_lijst.gd](scripts/core/beeld_lijst.gd) | **Alle instellingen**: groep, naam, uitleg, bereik of keuzes, waarde per niveau |
| [scripts/core/grafisch.gd](scripts/core/grafisch.gd) | Opvragen, wijzigen, bewaren en toepassen |
| [tests/test_beeld.gd](tests/test_beeld.gd) | Test van de lijst en de werking |
| `user://grafisch.cfg` | Keuzes van de speler: het niveau en alleen wat daarvan afwijkt |

Zet namen, bereiken en waarden dus **niet** in het menu zelf. Lees ze uit de lijst, dan verschijnt een nieuwe instelling vanzelf.

## Het menu opbouwen

```gdscript
for groep in BeeldLijst.GROEPEN:                     # tabblad of kop
	var titel: String = BeeldLijst.GROEPEN[groep]
	for sleutel in Grafisch.in_groep(groep):         # slaat "gepland" over
		var d: Dictionary = BeeldLijst.LIJST[sleutel]
		match d["soort"]:
			"aanuit": pass    # CheckButton
			"keuze":  pass    # OptionButton met d["opties"] = [[waarde, tekst], ...]
			"schuif": pass    # HSlider met d["min"], d["max"], d["stap"]
```

| Wat je wilt | Aanroep |
|---|---|
| Huidige waarde | `Grafisch.wil(sleutel)` |
| Waarde als tekst ("75%", "140 m", "4x") | `Grafisch.tekst(sleutel)` of `Grafisch.tekst(sleutel, waarde)` |
| Waarde wijzigen (bewaart meteen) | `Grafisch.zet_los(sleutel, waarde)` |
| Niveau kiezen (0 = Laag tot 3 = Ultra) | `Grafisch.zet(n)` |
| Niveau opvragen | `Grafisch.niveau()`, `Grafisch.naam()` |
| Wijkt iets af van het niveau? | `Grafisch.is_aangepast()` of `Grafisch.is_aangepast(sleutel)` |
| Eén instelling of alles terugzetten | `Grafisch.herstel(sleutel)` of `Grafisch.herstel()` |
| Moet de wereld opnieuw geladen worden? | `Grafisch.herladen_nodig()` |

## Afspraken

- **Direct of herladen:** bij `direct: true` zie je de wijziging meteen. Bij `direct: false` pas na opnieuw laden van de wereld. Zet dat erbij, en toon een melding als `herladen_nodig()` waar is.
- **Niveau kiezen wist losse afwijkingen**, behalve persoonlijke keuzes (`vast`, zoals kijkhoek en kleur). Vraag dus eerst om bevestiging als `is_aangepast()` waar is. Toon bij afwijkingen "Aangepast" naast het niveau.
- **Kosten** (0 tot 3) is een schatting van hoe zwaar iets is, geen meting. Handig als bolletjes of als woord.
- **`gepland: true`** werkt nog niet en hoort bij het nieuwe bos. Zodra het bos er is, gaat die regel weg en verschijnt de instelling vanzelf.
- **Tijdens het schuiven:** elke `zet_los` schrijft het bestand. Roep hem bij een schuif aan bij loslaten, of hooguit een paar keer per seconde.
- **Controller:** het spel is met een controller te bedienen. Zorg dat elke regel focus kan krijgen.
- **Samen zeilen:** instellingen zijn alleen voor je eigen beeld. Pauzeer het spel daar niet.
- Vervang de knop "Beeld" in [main_menu.gd](scripts/ui/main_menu.gd) door een knop naar het nieuwe scherm. `Grafisch.pas_scherm_toe()` moet in `_ready` blijven staan.

## Een instelling toevoegen

1. Voeg een regel toe in `beeld_lijst.gd`.
2. Gebruik de waarde: `Grafisch.wil("sleutel")` in de code die iets bouwt, of in `Grafisch._wereld()` voor omgeving, zon en viewport.
3. Moet je eigen node live meebewegen? Roep `Grafisch.luister(_pas_beeld_toe)` aan, zoals in [water_system.gd](scripts/render/water_system.gd). Gebruik een gewone functie, geen lambda.
4. Draai `tests/test_beeld.gd`.

## Let op

- De pagina met bootonderdelen heeft een eigen licht en volgt alleen de waterinstellingen.
- Verscherpen en Opschalen doen alleen iets bij een rendergrootte onder 100%. FSR 2 werkt ook op 100%.
- Wat een scene zelf uit heeft staan, blijft uit. Het Manoeuvre-Lab gebruikt bijvoorbeeld geen SSAO, SSIL, zonnestralen en gloed.
