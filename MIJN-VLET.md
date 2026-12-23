# Mijn Vlet: hoe het werkt, wat is getest en wat (nog) niet kan

Elke speler heeft één eigen Maasgroep 18-vlet, met naam, zeilnummer en beslagkleur. Hij is dezelfde in elke spelvorm, krijgt blijvende krassen, kapotte lak en deuken, en gaat pas weer heel als je hem in de loods repareert.

## Waar staat wat

| Bestand | Taak |
|---|---|
| `scripts/accounts/speler_profiel.gd` | Het profiel in `user://profiel.json`: speler, vlet, schade, uren, afstand, lessen, diploma's |
| `scripts/accounts/naam_filter.gd`, `data/naamfilter/` | Mag deze bootnaam of bijnaam? Woordenlijsten, vermommingen, uitzonderingen. Herkomst en licenties: `BRONNEN.txt` |
| `scripts/ui/mijn_vlet.gd`, `vlet_formulier.gd`, `vlet_paspoort.gd`, `menu_vaart.gd` | Je vlet in ontvangst nemen aan de steiger, en het bootpaspoort |
| `scripts/gameplay/schade_meter.gd` | Maakt van de contactkracht uit de fysica losse klappen en schuren |
| `scripts/gameplay/schade_systeem.gd` | De regels: van klap naar kras, kapotte lak of deuk. Zonder beeld, ook gebruikt door de server |
| `scripts/render/romp_vorm.gd` | De echte deuk in de romp |
| `scripts/render/schade_vel.gd` | Alle krassen en lakschade van één boot in één tekenopdracht |
| `scripts/gameplay/boot_schade.gd`, `klus_mode.gd` | Schade aan de boten in de wereld, en het klussen |
| `scripts/ui/loods_vlet.gd` | Paneel bij de boeg in de loods: naam, nummer, kleur en de volledige onderhoudsbeurt |
| `scripts/core/vloot.gd` (`eigenschappen`) | Wat mag er met welke boot: eigenaar, instappen, aanpassen, blijvende schade |
| `scripts/net/net_vletten.gd`, `boot_pas.gd`, `net_passen.gd` | Samen zeilen: server, compacte berichten, beeld bij de speler |

## Keuzes

- **Een klap, geen healthbar.** De energie komt uit de contactkracht van de vaarfysica. Lang tegen de steiger liggen telt niet steeds opnieuw als klap.
- **Een deuk is een vloeiende kuil** die alleen afhangt van de plek op de boot. Romp, berghout, dolboord en naam buigen daardoor samen mee en er komen geen gaten in. Alleen rond de deuk wordt de plaat fijner verdeeld. De botsvorm en de vaarfysica veranderen niet: schade is alleen te zien.
- **Schade is een korte lijst gebeurtenissen** (plek, richting, straal, diepte, ernst, zaad). Een volle boot (40 plekken en 14 deuken) is 1472 bytes. Is de lijst vol, dan wordt een plek in de buurt erger in plaats van dat er een oude verdwijnt.
- **Uitdeuken:** heet stoken met de gasbrander, dan kloppen met de hamer zolang het staal heet is. De verf verbrandt, dus daarna schuren, schoonmaken, gronden en verven.
- **Clubboten** (schouwen, Avontuur, Thor, RIB, reservevlet) krijgen van botsingen geen blijvende schade, maar kunnen jouw vlet wel beschadigen. De reservevlet in de loods houdt zijn vaste oefenplekken om op te klussen.
- **Vastleggen doe je zelf.** Stap je uit zonder vast te leggen (toets 9), dan drijft je boot weg. Vastleggen kan ook nog vanaf de steiger.

## Onderbouwd of geschat

| | Waarde | Herkomst |
|---|---|---|
| Vloeigrens van de plaat | 235 MPa | gewoon scheepsstaal (S235) |
| Diepte van een deuk | w = √(E / (π·σ·t)) | plastisch membraan |
| Plaatdikte | 3 mm | aanname, niet nagemeten |
| Drempels 28 / 70 / 230 J voor kras, lak en deuk | | geschat, afgesteld op wat er geloofwaardig uitziet |
| Hardheid per materiaal, stootwil laat 22% door | | geschat |
| `ZICHT` 1,5: deuk iets dieper dan de formule | | bewust, zodat je hem van de steiger ziet |

## Wat de beveiliging wel en niet doet

- Het profiel staat op de computer van de speler. Er is een controlesom en een reservekopie tegen een **beschadigd** bestand, niet tegen valsspelen: wie zijn bestand aanpast, kan in zijn eentje zijn schade wissen.
- Samen beslist de server: hij keurt naam en nummer zelf, bepaalt de schade van een botsing, laat alleen de eigenaar iets aan zijn vlet doen en gelooft een reparatie alleen als de boot in de loods staat. Hij onthoudt per vlet de laatste stand (`user://vletten_server.dat`), dus een oud profiel terugzetten helpt op die server niet.
- Niet dicht: een nieuwe vlet beginnen, een zelfgemaakt profiel met een hoger versienummer, en van server wisselen (servers kennen elkaar niet). Daar is een centrale database voor nodig, en die is er bewust niet.
- Het naamfilter houdt niet alles tegen. Dubbelzinnige grappen en nieuwe straattaal komen erdoor; daarvoor is melden en afkeuren.

## Voor de serverbeheerder

- Esc-menu, **Bootnamen**: spelers kunnen een naam melden. Na drie verschillende melders ziet iedereen een neutrale naam. De beheerder kan een naam afkeuren (de speler moet een nieuwe kiezen) en een woord verbieden.
- Extra woorden staan in `user://naamfilter_extra.txt` (één per regel), meldingen in `user://naam_meldingen.txt`.
- Het protocol is nu versie 10: spel en server moeten allebei bijgewerkt zijn.

## Getest

Draaien met `godot --headless --path . --script res://tests/<naam>.gd`.

| Test | Wat |
|---|---|
| `test_naamfilter` | 11.849 vermomde ongepaste namen: allemaal gestopt. 4.218 gewone namen: 1 ten onrechte geweigerd ("Dick Bruna"). De vermommingen zijn door ons bedacht uit dezelfde woordenlijsten; dit is dus **geen** bewijs dat het filter waterdicht is |
| `test_profiel` | ontvangst, bewaren, reservekopie bij een kapot bestand, oude saves |
| `test_schade` | zacht, schampend, hard; deuk; stootwillen; lang schuren; geen schade aan andere boten |
| `test_mijn_vlet_spel` | in het echte spel: losraken en vastleggen, stoken en kloppen, paneel in de loods, onderhoudsbeurt |
| `test_net_vlet` | server met meerdere spelers: later binnenkomen, zelfde schade bij iedereen, weigeren van wat niet mag |

## Prestaties

Gemeten op een bouwcomputer **zonder videokaart**, dus de beeldtijden zeggen alleen iets als vergelijking. Kwaliteit laag.

| | Voor | Na |
|---|---|---|
| Hoofdmenu | 2,47 ms per beeld | 2,42 ms |
| Varen | 507 ms, 2133 tekenopdrachten, 2,73 mln driehoeken | 503 ms, 2114 tekenopdrachten, 2,81 mln driehoeken |

- **20 vletten met samen 260 plekken en 122 deuken** (`tools/meet_schade_vloot.gd`), tegenover 20 gave: 343 in plaats van 214 tekenopdrachten, 15% meer driehoeken, 14% meer tijd per beeld.
- Een nieuwe deuk is na ongeveer 0,3 s te zien. Het rekenen loopt op een andere kern; het beeld zelf kost één keer ongeveer 20 ms.
- Een zwaar gebutste boot kost ruim een seconde rekenen, één boot tegelijk. Kom je in een haven met 20 wrakken, dan verschijnen de deuken dus in de loop van een halve minuut.
- Naamcontrole: 0,13 ms per naam.

## Nog niet gedaan

- Niet geprobeerd op een echte videokaart, met twee echte computers, of met een geëxporteerde versie.
- Schade die het varen beïnvloedt, en bemanning uitnodigen: bewust later.
