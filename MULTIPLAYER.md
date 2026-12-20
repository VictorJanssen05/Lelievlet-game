# Multiplayer: onderzoek en voorstel (20 december 2026)

Doel (Sasha): samen spelen op dezelfde wifi, en zelf een server kunnen draaien die alles uitrekent, zodat wedstrijden eerlijk zijn.
Dit is een voorstel. Er is nog niets van gebouwd. Het vult fase 8 van `GAMEPLAN.md` in.

## Advies

**Bouw één server die twee plekken kent.** De server berekent alle boten, de wind, botsingen, boeien en tijden. Spelers sturen alleen hun bediening op (roer, schoten, zwaard). Dezelfde code draait:

1. **op de laptop van een speler**, voor samen spelen op de wifi ("Spel openzetten" in het menu);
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

## Wat eerst moet veranderen in het spel

- `scripts/main.gd` gaat uit van één boot en doet besturing, fysica en beeld door elkaar. De wereld (boten, wind, klok) moet los, zodat die zonder beeld kan draaien.
- Botsen tussen boten onderling en elkaars wind afpakken zitten nog niet in de gewone fysica. Voor een echte wedstrijd zijn die nodig.
- `CourseRunner` (klok, boeien) en `BPRReferee` (voorrang) moeten per boot op de server draaien.

## Stappen

1. **Wereld losmaken** (bij WP-8.1): `scripts/net/wereld.gd` met N boten over de kernen. *Klaar als:* los varen voelt gelijk, alle tests blijven groen en 8 boten halen 60 stappen per seconde.
2. **Samen varen op de wifi** (WP-8.1): hosten, zoeken, meedoen, elkaar zien. *Klaar als:* twee laptops samen varen, ook met nagebootste vertraging van 100 ms en 2% verlies.
3. **Botsen en windschaduw tussen boten.**
4. **Wedstrijd:** wachtkamer, baan en wind kiezen, gezamenlijke start, uitslag van de server.
5. **Losse server:** `-- --server`, instelbestand, kamercodes, logboek, terugkijken, en een korte installatie-uitleg.
6. **Via internet** (WP-8.3): poort open of gehuurde server. Een relay is dan niet nodig.

De server moet bij elke nieuwe spelversie mee bijwerken, omdat het spel dat bij de spelers ook automatisch doet.

## Nog te beslissen met het team

- Hoeveel boten per wedstrijd? Voorstel: eerst 8, later 16.
- Mogen spelers ook te voet en in de RIB samen rondlopen en varen, of eerst alleen zeilen? Voorstel: eerst zeilen.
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
