# Multiplayer: ontwerp en stand van zaken (20 december 2026)

> **Gebouwd:** samen varen op de wifi (stap 1 en 2, en het botsen uit stap 3) en de losse server met installer, in `scripts/net/` en `server/`.
> **Later:** windschaduw en wedstrijden.

Doel (Sasha): samen spelen op dezelfde wifi, en zelf een server kunnen draaien die alles uitrekent, zodat wedstrijden eerlijk zijn.
Dit vult fase 8 van `GAMEPLAN.md` in. De cijfers onder "Wat we hebben gemeten" zijn van vóór het bouwen.

## Advies

**Bouw één server die twee plekken kent.** De server berekent alle boten, de wind, botsingen, boeien en tijden. Spelers sturen alleen hun bediening op (roer, schoten, zwaard). Dezelfde code draait:

1. **op de laptop van een speler**, voor samen spelen op de wifi ("Spel openzetten op deze wifi", bij Instellingen, Scherm en hulp, Voor begeleiders);
2. **los en zonder beeld**, op een oude laptop in het clubhuis of een gehuurde server, voor wedstrijden.

Zo bouwen we het maar één keer, en is wifi-spelen meteen de proef voor de wedstrijdserver.

## Wat we hebben gemeten

Op Sasha's laptop (i7-13620H), zonder beeld, met de echte zeilfysica op 60 stappen per seconde. Per stap is 16,7 ms beschikbaar.

| Boten | Alles op één kern, gemiddeld / drukste 1% | Verdeeld over kernen, gemiddeld / drukste 1% |
|---|---|---|
| 1 | 1,6 / 6 ms | – |
| 8 | 13 / 18 ms (zware stap gespreid; anders 43) | 6,4 / 10 ms |
| 12 | 20 / 27 ms | 6,7 / 9 ms |
| 16 | 26 / 32 ms | 7,3 / 10 ms |

- **Een laptop als deze kan 16 boten aan** als we ze over de kernen verdelen. De uitkomst bleef daarbij exact gelijk.
- **De fysica is herhaalbaar:** twee keer 60 seconden met dezelfde bediening gaf 0,000 m verschil, ook na opnieuw opstarten. Dit is alleen op één computer getest, nog niet tussen verschillende processors of Windows en Linux.
- **Vertraging geeft weinig afwijking.** Komt je bediening later aan op de server, dan liep de boot na 60 s hooguit 0,33 m (50 ms), 0,69 m (100 ms) of 1,33 m (200 ms) uiteen, zonder enige correctie.
- **De wind is al deelbaar:** vlagen en golven volgen uit plaats en tijd. Bij dezelfde klok, windkracht en richting ziet iedereen dezelfde vlaag.

Niet meegenomen: luwte van de wal, botsingen tussen boten, netwerkverkeer en het beeld van een speler die zelf host.

## Hoe het werkt

| Onderdeel | Keuze | Waarom |
|---|---|---|
| Verbinding | Godots ingebouwde `ENetMultiplayerPeer` | Zit al in de engine, werkt over UDP, standaard tot 32 spelers |
| Eigen boot | Reageert meteen op je eigen laptop; de server controleert | Geen vertraging in het roer |
| Bediening | 60 stappen per seconde, met het stapnummer erbij | De server past hem op dezelfde stap toe, dus nauwelijks correctie nodig |
| Correctie | Klein verschil in ± 0,3 s wegwerken, groot verschil direct overnemen | Alles terugspoelen en opnieuw rekenen is te zwaar: 100 ms opnieuw kost ± 10 ms per keer |
| Andere boten | 20 standen per seconde, ± 0,1 s later en vloeiend getoond | Gebruikelijke aanpak; ± 6 kB/s per speler bij 8 boten (schatting) |
| Spel vinden op wifi | Host roept elke seconde "ik ben er" via UDP; intypen van het IP-adres blijft mogelijk | Niet elk netwerk laat zulke berichten door |

De kant-en-klare add-on **netfox** (MIT) regelt voorspellen en terugspoelen. Ons advies is hem nu niet te gebruiken: terugspoelen is juist het dure deel bij onze fysica, en het is extra code van buiten.

## Wat er nu staat

| Bestand in `scripts/net/` | Taak |
|---|---|
| `net_protocol.gd` | Berichten, poorten, versiecontrole. Verandert een bericht, verhoog dan `VERSIE` |
| `net_wereld.gd` | Alle boten, de wind en de klok, zonder beeld |
| `net_vloot.gd` | Wie welke boot van Maasgroep 18 heeft en waar de rest ligt (server) |
| `net_voet.gd` | Te voet: meldt waar jij loopt en hoe je vlet ligt, en laat de anderen lopen |
| `net_server.gd` | De server: spelers toelaten, bediening controleren, standen rondsturen, gevonden worden |
| `server_main.gd` | Begin van het serverprogramma: `-- --server` |
| `net_client.gd` | Verbinding van de speler, klok gelijk houden, verschil met de server wegwerken |
| `net_zoeker.gd` | Spellen op de wifi vinden |
| `lobby_ui.gd`, `net_spel.gd` | Scherm "Samen zeilen" en de andere boten in beeld |
| `net_race.gd` | Race in een eigen spel: baan uit wind en meer, keuzes van de host, aftellen, startschot, uitslag |
| `net_vletten.gd`, `boot_pas.gd` | Persoonlijke vletten: eigendom, namen, schade en reparaties (server), en hun compacte berichten |
| `net_passen.gd` | De vletten van anderen in beeld, met naam, nummer, kleur en schade |
| `net_lijn.gd` | Alleen voor tests: vertraging en verlies nabootsen |

- **"Spel openzetten" start hetzelfde programma nog een keer, zonder beeld, als server.** De host is daar gewoon een speler van. De losse server is dus geen nieuw programma, alleen een andere manier van starten.
- **Poorten:** het spel gebruikt UDP 48780, het zoeken UDP 48777 (bezet: 48778 of 48779), eigen spellen UDP 48781–48788. De beheerpagina van de losse server gebruikt TCP 48790.
- **Eigen spellen (kamers):** op de losse server opent een speler via "Samen zeilen" een eigen spel, race of vrij zeilen. Dat gaat over het zoekkanaal (`LELIEVLET-MAAK` + JSON); de server start er een extra `NetServer` voor in hetzelfde programma, op de volgende vrije poort, en zet hem in zijn antwoord op "wie is er?". Spelers thuis hoeven dus niets aan hun router te doen. Eén nieuw spel per adres per 10 s; leeg na een minuut = weg.
- **Race:** `NetRace` berekent een baan in open water: startlijn 50 m dwars op de wind, loefboei (80–300 m, standaard 120) en ontwijkboei over bakboord, finish over dezelfde lijn. Fasen: klaarliggen in het startvak, aftellen, varen, 25 s uitslag, opnieuw. Per boot een `CourseRunner` (zelfde regels als de parkoersen); fase, baan, voortgang en uitslag gaan als bericht `RACE`. Wie binnen een minuut na het startschot binnenkomt, start nog mee; later kijkt hij toe vanuit het startvak.
- **Host van een eigen spel:** het antwoord op `LELIEVLET-MAAK` bevat een sleutel. Wie daarmee binnenkomt, is beheerder: hij mag de wind zetten en de opdracht `race` sturen (`afstand`, `aftellen`, `zelf_start`, `start`, `opnieuw`). Is de host weg, dan start de race weer vanzelf.
- **RIB:** opdracht `rib` (`wat`: `in`, `uit`, `weg` of `water` = uit de loods in het haventje). De server rekent `RibPhysics`; de RIB's staan in het bericht `LOS`. Je vlet blijft liggen waar je hem achterliet. De trim van de motor reist mee in het veld `outhaul`, het gas in `lever`.
- **Te voet en vastliggen:** in vrij zeilen draait hetzelfde lopen als in je eentje (`Walker`, `HellingMode`, `LoodsMode`). De speler meldt 20 keer per seconde met `LOPER` waar hij loopt, of zijn boot vastligt en waar, en of die op de kar of in de loods staat. Je plek te voet gelooft de server; je boot niet: een ligplaats telt alleen vlak bij de boot, en alleen op de kar of in de loods van Maasgroep 18 zet de speler hem zelf neer. Elke ligplaats heeft een volgnummer (`nr`), zodat een melding die nog onderweg was de nieuwe ligplaats niet overschrijft.
- **De vloot:** de server houdt bij wie welke boot heeft (`VLOOT`), dus iedereen ziet dezelfde boten liggen en twee mensen kunnen niet dezelfde nemen (opdracht `wissel`). Kom je binnen, dan ligt je boot meteen vast in een box met de zeilen omlaag. Opdracht `steiger` legt je boot in een vrije box; het antwoord is `LIGPLAATS`. Ga je weg, dan gaat je boot terug naar een box.
- **`LOS`:** het tweede bericht van elke stand, met de RIB's, de lopers, de botenkar, de Avontuur en de motorboten (Baldur, Whaly en Animal). Zo blijven beide berichten onder de 1300 bytes.
- **Avontuur en botenkar:** wie de Avontuur stuurt, rekent hem zelf uit en stuurt de stand (`AVONTUUR`); de server geeft hem door en gebruikt hem als rand om tegen te botsen. De botenkar is van één speler tegelijk. Motorboot Baldur werkt net zo (opdracht `baldur`, bericht `BALDUR`), met de druk van zijn romp erbij, zodat iedereen dezelfde golven krijgt. Slepen: de server houdt de sleep bij (opdracht `haak`, net als bij de Thor) en rekent de vletten uit; de kracht op de Baldur zelf rekent zijn stuurman uit. De lijnen staan achteraan in `LOS`. De Whaly en de Animal gaan door dezelfde code (`net_motorboot.gd`): elk bericht noemt welke van de drie het is.
- **Persoonlijke vletten:** bij binnenkomst stuurt een speler zijn pas mee (naam, nummer, kleur, schade); de server keurt hem en stuurt nieuwkomers de passen van iedereen (`PAS`), daarna alleen wat verandert (`SCHADE`). De server bepaalt de schade van een botsing, één keer. Opdrachten: `pas`, `stootwillen`, `meld_naam`, `keur_naam_af`, `woord`. De server keurt ook bijnamen (een foute wordt "Zeiler") en namen van eigen spellen. Zie [`MIJN-VLET.md`](MIJN-VLET.md).
- **Alleen op je eigen scherm:** deuren, en schade aan clubboten.
- **Thor en sleep:** de server rekent ook de sleepboot Thor (`ThorPhysics`) en de sleeplijnen (`Sleep`). Opdrachten `thor` en `haak` (`aan`: ja/nee). Achter de boten in `STAND` staat de Thor met wie hem stuurt en per lijn de lengte en de kracht. Wie aan een lijn hangt, rekent vooruit met die laatst bekende kracht; hij rekent de stijve lijn niet zelf na, want met vertraging gaat dat trillen. Wie stuurt, voorspelt de Thor in plaats van zijn vlet. Niet bij een race.
- **Zoeken:** de speler roept "wie is er?" en de server antwoordt. Alleen de host hoeft daardoor iets toe te staan in de firewall.
- **Servers op internet:** `internet-servers.json` in de repo (op GitHub aan te passen, zonder nieuwe spelversie). Het spel haalt de lijst op bij "Samen zeilen" en stuurt die servers dezelfde "wie is er?"-vraag; draait er een, dan staat hij gewoon in de lijst. Op de router moeten UDP 48777–48789 doorgestuurd zijn.
- **Tailscale:** staat het aan bij de host, dan staat dat adres (`100.…`) ook in het boordpaneel, tabblad Omgeving. Vinden via de lijst werkt daar niet, het adres typen wel.
- **De server starten met de hand:** `Lelievlet.exe --headless -- --server --naam=Clubhuis --poort=48780 --max=8 --wind=2`, of met `--config=server.json` (zelfde namen).
- Gemeten op de laptop van Sasha: 8 boten kosten 3 tot 4 ms per stap (van de 16,7). Met 100 ms vertraging en 2% verlies bleef de eigen boot binnen 0,15 m van de server.

## Losse server met installer

Op de downloadpagina staat naast het spel `Lelievlet-Server-Setup.exe`, met uitleg in `SERVER-LEESMIJ.txt`. Dubbelklikken, één keer "Ja" bij de vraag van Windows, klaar. Zonder certificaat waarschuwt Windows voor een onbekende uitgever, net als bij het spel.

| Onderdeel | Taak |
|---|---|
| `server/server.nsi` | De installer (NSIS): programma, firewall, Windows-taak, snelkoppelingen, verwijderen. `/S` = stil |
| `server/taak.xml` | De Windows-taak: start bij het aanzetten van de computer, als Local Service (bijna geen rechten) |
| `server/proef.ps1` | Proef die GitHub op een schone Windows draait: installeren, vinden, rechten, nog eens installeren, verwijderen |
| `scripts/net/server_dienst.gd` | `-- --server --dienst`: start de server, en opnieuw na een crash of als hij hangt. Zet updates klaar en draait een kapotte terug |
| `scripts/net/server_main.gd` | `--kind`: de server zelf; volgt `server.json` terwijl hij draait en schrijft `status.json` |
| `scripts/net/server_updater.gd` | Kijkt elke 10 minuten naar een nieuwe versie, en meteen als een speler met een andere versie aanklopt |
| `scripts/net/server_beheer.gd` | `-- --serverbeheer`: het beheervenster. Heeft geen beheerdersrechten nodig |
| `scripts/net/server_map.gd` | De bestanden in `C:\ProgramData\Lelievlet Server` |
| `scripts/net/beheer_web.gd` | De beheerpagina: kleine webserver, inloggen met de code uit `beheer.json` |
| `scripts/net/beheer_daden.gd` | Wat de beheerder ziet en kan doen |
| `data/beheer/` | De pagina zelf (HTML, CSS, JavaScript) |

- **Bijwerken gebeurt pas als er niemand vaart.** Komt er een nieuwe Godot-versie, dan kan dat niet vanzelf en zegt het beheervenster dat je de installer opnieuw moet downloaden.
- **Gewone gebruikers mogen alleen `server.json` wijzigen.** In `update\` mag alleen de server zelf schrijven, anders kan iemand er een ander programma neerzetten.
- **Lukt de installer niet op GitHub, dan komt het spel gewoon uit** zonder nieuwe server. Een branch `proef/...` bouwt en test alles zonder te publiceren.
- **Proberen zonder installer:** `Lelievlet.exe --headless -- --server --dienst --map=C:/een/map`, en het venster met `-- --serverbeheer --map=C:/een/map`.
- Gemeten op de laptop van Sasha: zonder spelers 1 tot 8% van één kern en ongeveer 200 MB geheugen, dienst en server samen.

### Twee servers: Kralingse Plas en Scouting Zeilschool

Bij Samen zeilen kiest een speler uit twee vaste servers, een per kaart. Het is dezelfde computer en hetzelfde programma: `server_main.gd` opent bij het starten met `NetServer.open_kaarten()` voor elke kaart een spel, met `vast` erbij in het antwoord aan zoekende spelers. Andere spellen staan er gewoon onder.

### Samen oefenen bij de pontons

Bij de Scouting Zeilschool liggen drie pontons (`Pontons`). Hoe ze liggen volgt uit de ingestelde wind, dus daar gaat geen bericht over. Een speler meldt `oefen` met het ponton en de oefening. De server bewaart alleen dat en een volgnummer (wie het eerst begon, is het eerst aan de beurt) en stuurt het mee in de spelerslijst. Opdrachten, hulp, tips en sterren rekent iedere speler zelf uit (`PontonOefening`). Het anker is een neuslijn van 8 m die de server meerekent.

### Beheerpagina

`http://<adres van de server>:48790`, of de knop "Openen" in het beheervenster. De beheerder kan spelers en hun vlet een andere naam geven, berichten sturen, boten verplaatsen, spelers wegsturen of blokkeren, spellen en races openen, aanpassen, starten en sluiten, woorden verbieden en de server uitzetten.

- **Wie mag erbij:** alleen adressen van het eigen netwerk en Tailscale, met een code van 12 tekens. Vijf foute codes = een minuut wachten. Een apparaat blijft 30 dagen ingelogd. De router krijgt deze poort niet door.
- **Zwakke plek:** het is gewoon http. Wie op dezelfde wifi kan afluisteren, kan de code zien. Iedereen met een account op de servercomputer kan de code lezen.
- **Een nieuwe daad toevoegen:** in `BeheerDaden._met_spel` of `_met_speler`, een knop in `data/beheer/beheer.js`, en een regel in `tests/test_beheer.gd`.
- **Alleen in het geheugen** (weg na een herstart): blokkades, gegeven spelersnamen en de lijst met gebeurtenissen. Spellen met "Blijft open" staan in `beheer.json` en komen terug.

## Wat maakt een wedstrijd eerlijk

- De server beslist over snelheid, positie, startlijn, boeien, botsingen, straffen en finishtijd. Een aangepaste versie van het spel kan daar niet aan komen.
- Elke opdracht wordt gecontroleerd: waarden binnen de grenzen, niet te veel berichten, alleen voor je eigen boot. Dit raadt ook Godot aan.
- Iedereen krijgt dezelfde wind, dezelfde instellingen en hetzelfde startsein.
- Server en spelers moeten dezelfde spelversie hebben; anders volgt een melding.
- De server bewaart alle bediening, zodat je een protest kunt terugkijken.
- **Voor officiële wedstrijden een losse server.** Wie op zijn eigen laptop host en meevaart, heeft geen vertraging en zou kunnen knoeien.
- Wat hiermee **niet** kan: zien of iemand een computer laat sturen. Daar helpen alleen terugkijken en samen in één ruimte zitten.

Voor een spel met kinderen: bijnamen in plaats van echte namen, kamers met een code, geen chat, en IP-adressen niet bewaren.

## Waar draait de server

| Plek | Kosten | Let op |
|---|---|---|
| Laptop van een speler, zelfde wifi | Niets | Windows vraagt toestemming voor het netwerk; gastwifi blokkeert vaak verkeer tussen apparaten |
| Oude laptop in het clubhuis | Stroom | Beste begin voor wedstrijden. Voor spelers van buiten moet een UDP-poort in de router open |
| Gehuurde server (Hetzner, 2 gedeelde kernen) | vanaf € 5,99 p/m excl. btw | Goedkoopste stond op 20-12-2026 op "niet beschikbaar". Eerst meten: waarschijnlijk minder boten dan op de laptop |
| Gehuurde server met 2 eigen kernen | vanaf € 36,99 p/m excl. btw | Pas nodig als de goedkope te traag is |

Een videokaart is niet nodig: Godot draait met `--headless`. De Linux-versie die GitHub al bouwt kan dus ook de server worden.

## Wat nog moet veranderen voor wedstrijden

- Elkaars wind afpakken zit nog niet in de gewone fysica. Voor een echte wedstrijd is dat nodig.
- Botsen is nu eenvoudig: elke boot ziet de andere als een vaste stootrand, zonder de snelheid van de ander mee te rekenen.
- `CourseRunner` (klok, boeien) en `BPRReferee` (voorrang) moeten per boot op de server draaien.

## Stappen

1. ✅ **Wereld losmaken** (bij WP-8.1): `scripts/net/net_wereld.gd` met N boten over de kernen. *Klaar als:* los varen voelt gelijk, alle tests blijven groen en 8 boten halen 60 stappen per seconde.
2. ✅ **Samen varen op de wifi** (WP-8.1; nog wel proberen met twee echte laptops): hosten, zoeken, meedoen, elkaar zien. *Klaar als:* twee laptops samen varen, ook met nagebootste vertraging van 100 ms en 2% verlies.
3. **Windschaduw tussen boten.** Botsen zit er al in.
4. **Wedstrijd:** wachtkamer, baan en wind kiezen, gezamenlijke start, uitslag van de server.
5. **Losse server met installer** (zie hierboven) is gebouwd. Nog te doen: kamercodes, logboek en terugkijken.
6. **Via internet** (WP-8.3): poort open of gehuurde server. Een relay is dan niet nodig.

De server moet bij elke nieuwe spelversie mee bijwerken, omdat het spel dat bij de spelers ook automatisch doet.

## Nog te beslissen met het team

- Hoeveel boten per wedstrijd? Voorstel: eerst 8, later 16.
- Wie beheert en betaalt een eventuele server?

## Bronnen

- [Godot: high-level multiplayer](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html) (UDP-poort, controleren van invoer)
- [Godot: ENetMultiplayerPeer](https://docs.godotengine.org/en/stable/classes/class_enetmultiplayerpeer.html)
- [Godot 4.8: exporteren voor een losse server](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_dedicated_servers.html)
- [Godot: PacketPeerUDP](https://docs.godotengine.org/en/latest/classes/class_packetpeerudp.html) (zoeken op het netwerk)
- [Gabriel Gambetta: voorspellen en corrigeren](https://gabrielgambetta.com/client-side-prediction-server-reconciliation.html) en [andere spelers vloeiend tonen](https://gabrielgambetta.com/entity-interpolation.html)
- [netfox](https://github.com/foxssake/netfox)
- Hetzner: [goedkoopste servers](https://www.hetzner.com/cloud/cost-optimized/) en [eigen kernen](https://www.hetzner.com/cloud/general-purpose/)

De opmerkingen over gastwifi, de Windows-firewall en het vermogen van een gehuurde server zijn algemene kennis of schatting, niet getest.
