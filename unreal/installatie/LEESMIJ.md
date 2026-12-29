# Installeren en bijwerken

Victor gaf op 2026-12-28 akkoord om de Unreal-versie voor zijn vrienden online te zetten, na een goede test. Het Godot-spel blijft daarnaast de gewone download (`releases/latest`).

## Windows: hoe het werkt

Een speler downloadt één programma, `Lelievlet.exe` (de starter, 1,5 MB). Dat doet alles:

- **Installeren** in `%LOCALAPPDATA%\Programs\Lelievlet`, zonder beheerder, met een snelkoppeling op het bureaublad en in het startmenu.
- **Bijwerken** bij elke start. Het spel is in stukken van ongeveer een halve MB geknipt en alleen de stukken die anders zijn worden gedownload.
  Valt het internet weg, dan gaat hij later verder waar hij was. De oude versie blijft heel tot de nieuwe helemaal binnen en nagekeken is.
- **Starten.** Is er geen internet, dan start de versie die er staat. Staat het spel al open, dan verandert er niets.
- **Verwijderen** via Geïnstalleerde apps van Windows. De voortgang (`%LOCALAPPDATA%\LelievletUnreal`) blijft staan.

Zonder internet installeren kan ook: zet de map `installatie` op een usb-stick en open daar `Lelievlet.exe`.

De blauwe melding "Windows heeft uw pc beschermd" komt nog steeds, een keer, bij de eerste download. Victor koos op 2026-12-23 om dat zo te laten.

## Windows: maken

Op de pc met Unreal, nadat de levels gebouwd zijn:

    unreal\installatie\windows\installatie_maken.bat C:\pad\naar\doelmap 11.1

Dat bouwt de losse versie (Shipping), zet de onderdelen van Visual C++ ernaast, bouwt de starter en maakt `doelmap\installatie`:

| Bestand | Wat |
|---|---|
| `Lelievlet.exe` | de starter |
| `versie.txt` | tijd, nummer, naam en som van de lijst; hier kijkt de starter naar |
| `lijst-<nummer>.txt` | alle bestanden en hun stukken |
| `gegevens-<nummer>.bin` | de stukken zelf |

De uitleg voor spelers en de bronvermelding (`mee/`) en de licentieteksten gaan in de map van het spel mee. Komt er een model, geluid of lettertype bij, zet het dan in `mee/BRONNEN.txt`.

Op PCVictor duurde dit bij versie 58 (de eerste keer) 20 minuten en het uploaden 3 minuten; de download was 1,4 GB.

Met `alleen-inpakken` erachter slaat hij Unreal over en pakt hij de bestaande losse versie in.

Shipping is anders dan Development: er is geen logboek en geen console, en bewaren gaat naar `%LOCALAPPDATA%\LelievletUnreal\Saved`. Kijk de eerste keer dus na of
het spel start, geluid heeft, je keuzes onthoudt en van dichtbij klussen goed toont (`r.SetNearClipPlane` in `VletKlus.cpp`).

## Uitbrengen

De starter kijkt in de release `unreal` van deze repo. Dat moet een voorlopige release zijn, anders denkt het Godot-spel dat dit zijn nieuwe versie is:

    powershell -NoProfile -ExecutionPolicy Bypass -File unreal\installatie\windows\server_pakken.ps1 C:\pad\naar\doelmap\installatie 11.1
    unreal\installatie\windows\uitbrengen.bat C:\pad\naar\doelmap\installatie 11.1

De eerste regel bouwt de server van Clubhuis, vanaf dezelfde commit als het spel. De server haalt dat pakket zelf op zodra `server-versie.txt` online staat; `uitbrengen.bat` zet dat als allerlaatste neer. Zet er dus nooit een proefversie.

`versie.txt` gaat altijd als laatste. Laat de vorige `gegevens` en `lijst` staan tot iedereen klaar kan zijn met downloaden. Een bestand mag bij GitHub niet groter zijn dan 2 GB; `pakken` knipt de gegevens daarom in delen (`gegevens-11.1.bin`, `gegevens-11.1.bin.1`, ...). De tekst van de downloadpagina staat in `mee/downloadpagina.md`.
Modellen van Fab zitten dan alleen ingepakt in het spel, niet los in de repo.

## Mac (doen we nu niet)

Victor koos op 2026-12-27 voor alleen Windows. Het script is met een nagemaakte app geprobeerd op een Mac van GitHub; de zeilkern is nooit op een Mac getest. Dit blijft staan voor als er later toch een Mac is.

Van Windows uit kun je geen Mac-versie maken. Nodig volgens Epic voor 5.9 (opgezocht op 2026-12-27):

- een Mac met Apple-chip, minstens 16 GB geheugen (32 GB aangeraden) en macOS 14.5; veel vrije schijfruimte. De gratis Macs van GitHub hebben 7 GB geheugen en 14 GB schijf, dat is te weinig;
- Xcode 26.0 of hoger, aangeraden 26.1.1. Met 26.4 werkt Unreal niet;
- een Epic-account op die Mac, met Unreal Engine 5.9.

Maken:

1. Haal de repo op en kopieer `LelievletUnreal/Content` van de pc, met een usb-stick. De levels hoeven dan niet opnieuw gebouwd te worden, en de Fab-modellen blijven buiten de openbare repo.
2. `sh unreal/installatie/mac/installatie_maken.sh ~/lelievlet-mac 11.1`. Dat maakt `Lelievlet-11.1.dmg`.

**Ondertekenen.** Zonder Apple-ontwikkelaarsaccount moet elke speler het spel een keer toestaan bij Systeeminstellingen, Privacy en beveiliging, "Open toch". Met een account (99 dollar per jaar; voor een
erkende non-profit met rechtspersoon kun je vrijstelling vragen) laat je het door Apple keuren en is die stap weg: zie `TEKEN` en `KEUR` boven in het script.

**Beeld.** Lumen werkt vanaf de M1. Nanite en Virtual Shadow Maps zijn op de Mac nog in beta en alleen vanaf de M2, dus op een Mac zien schaduwen en verre modellen er wat eenvoudiger uit. Begin met de gewone instelling (Shader Model 5):
iemand meldde op Epic's forum dat een spel met Shader Model 6 op een M4 grijs bleef.

**Nog niet geregeld of bekeken op de Mac:** bijwerken gaat met een nieuwe dmg; de video van het laadscherm (anders komt de foto); de snelheid; of UAT zonder account wil bouwen.

Bronnen: [eisen voor de Mac](https://dev.epicgames.com/documentation/en-us/unreal-engine/macos-development-requirements-for-unreal-engine),
[Xcode en ondertekenen](https://dev.epicgames.com/documentation/en-us/unreal-engine/using-modern-xcode-in-unreal-engine),
[wat werkt per videokaart](https://dev.epicgames.com/documentation/en-us/unreal-engine/supported-features-by-rendering-path-for-desktop-with-unreal-engine),
[melding over SM6](https://forums.unrealengine.com/t/mac-build-doesnt-work-for-sm6-but-works-for-sm5/2743881),
[Macs van GitHub](https://docs.github.com/en/actions/reference/runners/github-hosted-runners),
[vrijstelling van Apple](https://developer.apple.com/support/fee-waiver),
[een app toch openen](https://support.apple.com/102445).

## Testen

- `sh unreal/installatie/test.sh`: installeren, bijwerken en herstellen met een nagemaakt spel, zonder Windows.
- `sh unreal/installatie/test_gegevens.sh`: zitten alle bestanden die het spel zelf leest in de losse versie? Draai dit als `plas/gegevens.py` of het inlezen verandert.
- `.github/workflows/unreal_installatie.yml` doet bij elke wijziging in deze map hetzelfde echt op een schone Windows (`windows/proef.ps1`). De uitslag staat in de stappen; de run wordt niet rood.
