# Waar staat wat?

Begin hier. Zoek het onderwerp op en open alleen dat bestand. `sh unreal/controle.sh` kijkt of elk bestand hieronder staat en kort genoeg is.

## Wil je dit veranderen, kijk dan hier

| Onderwerp | Bestand | Functie |
|---|---|---|
| Toetsen en muis | `Source/VletInvoer.cpp` | `LeesInvoer`, `LeesKijken` |
| Welke knop van de controller wat doet, wanneer hij trilt | `spel/pad.cpp` | `varen`, `motorboot`, `lopen`, `tril` |
| Wat er in het actiewiel zit (L3 vasthouden) | `spel/wiel_bladen.cpp` | `zeilen`, `trimmen`, `uitleg`, `rib`, `varen` |
| Plaatjes in het actiewiel | `spel/wiel_iconen.cpp` | `wiel_icoon`, `heeft_icoon` |
| Hoe het actiewiel en de knoppenkaart eruitzien | `spel/wiel_beeld.cpp` | `teken_wiel`, `teken_kaart` |
| Namen van de knoppen op Xbox, PlayStation en Nintendo | `spel/pad_namen.cpp` | `zet_pad_soort`, `pad_naam`, `pad_tekst` |
| Controller uitlezen, trillen, losgekoppeld, foto's (`-padfoto`) | `Source/VletPad.cpp` | `LeesPad`, `MaakPadBeeld`, `PadAanUit`, `PadFotos` |
| Wind draaien, meer of minder wind | `spel/vlet_bestuur.cpp` | `kies_wind`, `gewone_wind` |
| Wat een toets met de boot doet | `spel/vlet_bestuur.cpp` | `bestuur` |
| Uitleg over het zeilen: wat er aan en uit kan | `spel/uitleg.h` | `Toon`, `Merk`, `Meting` |
| Krachtpijlen (toets X) en zeilpunten (K) | `spel/vlet_uitleg.cpp` | `maak_pijlen`, `maak_punten`, `wissel_uitleg` |
| Druk op het zeil (P), wolletjes, luchtstroom (O) | `spel/vlet_lucht.cpp` | `maak_druk`, `maak_wol`, `maak_stroom` |
| Welke meetgegevens er zijn | `spel/vlet_meting.cpp` | `maak_meting` |
| Hoe meetgegevens (T) en grafieken (G) eruitzien | `spel/meetpaneel.cpp` | `lijst`, `polair`, `zeildruk`, `stabiel` |
| Hoe pijlen, punten en stroomlijnen eruitzien | `spel/uitleg_beeld.cpp` | `uitlegbeeld`, `drukkleuren` |
| Uitleg in Unreal: camera, wolletjes en zeilkleur, foto's (`-uitlegfoto`) | `Source/VletUitleg.cpp` | `UitlegBeeld`, `TekenWol`, `KleurZeilen`, `UitlegFotos` |
| Met hoeveel scouts je vaart (toets B) | `spel/vlet_bestuur.cpp`, modellen uit `gereedschap/export/vlet.gd` | `scouts` |
| Camerastanden | `Source/VletCamera.cpp` | `ZetCamera` |
| Welke kaarten en startplekken er zijn | `spel/gebied.h` | `GEBIEDEN`, `STARTPLEKKEN`, `gebied_pad` |
| Naar de andere kaart (Harderhaven) gaan | `Source/VletGebied.cpp` | `Reis`, `KiesPlek`, `LeesGebied` |
| Tijd van de dag, zon, maan en belichting | `Source/VletDag.cpp` | `Dagdelen`, `ZetDag` |
| Wat je in het startmenu kiest, onthouden, pauze | `Source/VletKeuzes.cpp` | `MaakKeuzes`, `ZetKeuze`, `OpenMenu` |
| Hoe het startmenu eruitziet en bedient | `Source/VletMenu.cpp` | `Construct`, `OnKeyDown` |
| Beeldkwaliteit laag, midden, hoog | `Source/VletKeuzes.cpp` | `ZetBeeld` |
| Meters, waarschuwingen en uitleg in beeld | `spel/meterbeeld.cpp` | `meterbeeld`, `windroos`, `snelheid` |
| Meters en lessen in beeld zetten, letters | `Source/VletMeters.cpp`, `Source/VletLetter.cpp` | `OnPaint`, `VletLetter` |
| Waar giek, roer, lijnen en bemanning staan | `spel/vlet_beeld.cpp` | `maak`, `maak_lijn`, `maak_zeil` |
| Hoe de boot en de zeilen getekend worden | `Source/VletModellen.cpp` | `Teken`, `TekenZeil`, `TekenLijnen` |
| Stuurman die met de helmstok meebeweegt | `spel/stuurman.cpp`, `Source/VletStuurman.cpp` | `volg`, `TekenStuurman` |
| Uitstappen, instappen, wat de boot dan doet | `spel/vlet_wal.cpp` | `in_uit`, `uitstap`, `loop` |
| Hoe snel je loopt, springen, zwemmen, muren | `wal/loper.cpp` | `stap`, `uit_rompen` |
| Hoogte van grond en steigers, waar muren staan | `wal/loopkaart.cpp` | `op`, `droog`, `muur` |
| Bewegingen van de schipper te voet | `wal/lijf.cpp` | `volg`, `gang`, `vorm` |
| Schipper aan wal tekenen, looptoetsen, foto's | `Source/VletLoper.cpp`, `Source/VletHuid.h` | `TekenLoper`, `LeesLopen`, `WalFotos` |
| Kleur, golven en spiegeling van het water | `Python/plas/water.py` | `water`, `water_code` |
| Getallen voor het water per beeld | `Source/VletWater.cpp`, `spel/vlet_water.cpp` | `TekenWater`, `golven`, `zet_wind` |
| Golf en glad spoor achter de boot | `spel/hekgolf.cpp` | `begin`, `blok`, `spoor` |
| Geen water in de boten: welke rompen, en het plaatje met hun breedte | `spel/rompen.cpp`, `Python/plas/water.py`, `gereedschap/rompatlas.py` | `erbij`, `klaar`, `romp_code` |
| Geen water op de weg van het aquaduct | `Python/plas/water.py` | `droog_code` |
| Wit water achter een schroef: natuurkunde en kaart | `spel/schroefwater.cpp`, `spel/schroefkaart.cpp`, `Python/plas/schroef.py` | `straal`, `leg_lint`, `bellen_code` |
| Spetters en windstrepen | `spel/spetters.cpp`, `Source/VletEffect.cpp` | `TekenEffecten`, `EffectFotos` |
| Afgemeerde vletten deinen, jachthavenboten ook | `spel/deining.h`, `Python/plas/haven.py` | `Deining`, `jachtboten` |
| Vlagen op het water | `spel/vlet_water.cpp`, `Python/plas/water.py` | `reken_vlagen`, `vlaag` in `water_code` |
| Schuimkoppen en schuim bij de boeg | `Python/plas/water.py` | `water_code`, onderdeel `schuim` |
| Geluid afspelen | `Source/VletGeluid.cpp` | `MaakGeluid`, `SpeelGeluid` |
| Hoe hard wind, water en een klap klinken | `spel/geluid.cpp` | `volg` |
| Startplek, en inlezen van alle bestanden | `spel/vlet_laden.cpp`, `spel/vlet_spel.cpp` | `begin`, `laad` |
| Welke lessen er zijn, voortgang en diploma's | `lessen/leerlijn.cpp`, inhoud in `data/leerlijn/*.json` | `laad`, `les_open`, `bewaar` |
| Wanneer een opdracht klaar is en hoeveel punten | `lessen/les_opdracht.cpp` | per soort: `vaar`, `aanleg`, ... |
| Verloop van een les, opnieuw beginnen, uitslag | `lessen/les_loop.cpp` | `stap`, `opnieuw` |
| Hoe de computer meehelpt in een les | `lessen/zeil_hulp.cpp` | `na`, `wend`, `kom_los` |
| Wat de instructeur zegt | `lessen/les_coach.cpp` | `kies`, `bij` |
| Waardoor iets misging | `lessen/les_oorzaak.cpp`, tekst in `data/leerlijn/oorzaken.json` | `zoek` |
| Robot die een les voordoet | `lessen/les_robot.cpp`, `lessen/les_robot_aanleg.cpp` | `stuur` |
| Schermen van de lessen: wat elke knop doet | `spel/les_scherm.cpp` | `doe`, `open_lijst`, `toon_uitslag` |
| Schermen van de lessen: hoe ze eruitzien | `spel/les_kaarten.cpp`, tijdens het varen `spel/les_balk.cpp` | `teken_lijst`, `teken_kaart`, `balk` |
| Plaatje bij de uitleg van een les | `spel/les_tekening.cpp` | `les_tekening` |
| Een les in het echte spel varen, boeien en steiger klaarleggen | `spel/les_spel.cpp`, `spel/vlet_lessen.cpp` | `klaarzetten`, `leg_spullen`, `koppel_les` |
| Lessen en parkoersen in Unreal: toetsen, muis, boeien neerzetten, bewaren | `Source/VletLessen.cpp` | `WerkLessenBij`, `LeesScherm`, `TekenSpullen` |
| Parkoersen in het echte spel: wind, start, boeien neerleggen, beste tijd | `spel/baan_spel.cpp` | `klaarzetten`, `leg_spullen`, `bewaar` |
| Schermen van de parkoersen: lijst, uitleg, uitslag, pauze | `spel/baan_scherm.cpp` | `doe`, `teken_lijst`, `teken_uitslag` |
| Parkoers tijdens het varen: klok, doel, kaartje | `spel/baan_balk.cpp` | `balk`, `kaartje` |
| Wedstrijd in het echte spel: computerboten in de weg, vuile wind, plaats, straf | `spel/race_spel.cpp` | `stap`, `leg_in_de_weg`, `plaats` |
| Schermen van een wedstrijd: stand, voorrang, uitslag | `spel/race_beeld.cpp` | `race_balk`, `race_uitslag` |
| Hoe de computerboten erbij staan, en hun zeilen | `spel/vlet_anderen.cpp`, `Source/VletAnderen.cpp` | `maak_ander`, `stuur_ander`, `TekenAnderen`, `NamenBeeld` |
| Samen zeilen: het scherm, wat elke knop doet, je naam typen | `spel/samen_scherm.cpp`, hoe het eruitziet `spel/samen_kaarten.cpp` | `doe`, `typ`, `teken_lijst`, `teken_spel` |
| Samen zeilen: meedoen, weggaan, klok, wind, waar je begint | `spel/vlet_samen.cpp` | `verbind`, `weg`, `tik`, `ligplek` |
| Samen zeilen: boten, lopers, motorboten en sluizen van anderen | `spel/samen_anderen.cpp` | `kijk`, `maak_boten`, `hinder`, `volg_motorboten`, `vrije_rib` |
| Samen zeilen: de wedstrijd tegen elkaar | `spel/samen_race.cpp`, op de server `net/wedloop.cpp` | `leg_race`, `race_stap` |
| Samen zeilen in Unreal: openen, letters, naar de andere kaart, lopers tekenen | `Source/VletSamen.cpp` | `OpenSamen`, `WerkSamenBij`, `TekenAndereLopers`, `SamenFotos` |
| Berichten tussen spelers en server, poorten, versienummer | `net/afspraken.h` | `VERSIE`, `SPELVERSIE`, `POORT` |
| Server: wie mag erin, motorboten, sluizen, standen doorgeven | `net/server.cpp` | `hallo`, `verzoek`, `rond` |
| Server: wegsturen, andere naam, wind, spel sluiten | `net/server_beheer.cpp` | `stuur_weg`, `hernoem`, `zet_wind`, `sluit` |
| Speler: verbinden, klok gelijk zetten, waar de anderen zijn | `net/klant.cpp` | `verder`, `klok`, `toen` |
| Spellen vinden op de wifi of op internet | `net/zoeker.cpp`, de briefjes zelf `net/briefjes.cpp` | `ook`, `open_spel` |
| Eigen spellen van spelers op een server, een spel op je eigen computer | `net/huis.cpp` | `maak_kamer`, `start` |
| Losse server voor een computer die altijd aanstaat | `server/server_main.cpp`, bouwen met `server/server.sh`, instellingen `server/keuzes.cpp` | `main`, `laad`, `bewaar` |
| Beheerpagina: wat de beheerder kan doen | `server/beheer_daden.cpp` | `doe`, `pas_aan`, `race`, `open_spel`, `woord` |
| Beheerpagina: wat de beheerder ziet | `server/beheer_stand.cpp`, hoe het eruitziet `server/pagina/` | `stand`, `toon_spel`, `toon_speler` |
| Beheerpagina: inloggen, wie erbij mag | `server/beheer_web.cpp` | `eigen_netwerk`, `log_in`, `opdracht` |
| Welke namen niet mogen | `net/naam_filter.cpp`, woorden in `data/naamfilter/*.txt` | `oordeel`, `ongepast`, `onzin` |
| Aftellen, stand en uitwijken van de computerboten | `wedstrijd/race.cpp` | `stap`, `laat_wijken`, `stand` |
| Route van een computerboot: starten, boeien, opnieuw na een misser | `wedstrijd/race_route.cpp` | `stuur`, `over_een_boeg`, `punten` |
| Waar de wedstrijdbanen liggen | `wedstrijd/race_baan.cpp` | `race_baan`, `kruisbaan`, `rondje` |
| Wie voorrang heeft, en of je het goed deed | `wedstrijd/voorrang.cpp` | `beslis`, `kijk` |
| Een nieuwe motorboot erbij | `gereedschap/export/motorboten.gd`, dan `boten/motorboten.cpp` | `motorboten`, `maak_motorboot` |
| Motorboten: natuurkunde (vertaald) | `zeilkern/bron/rib_physics.cpp`, `zeilkern/bron/baldur_physics.cpp`, `zeilkern/bron/thor_physics.cpp` | `_substep`, `_stap` |
| Motorboten: vastliggen, losgooien, omslaan | `boten/motorboot.cpp` | `stap`, `leg` |
| Motorboten: gashendel en stuur per soort | `boten/motorboten.cpp` | `reken`, `toerental`, `zet_hendel` |
| Motorboten: in- en uitstappen, oproepen, botsen | `spel/vlet_motorboot.cpp` | `in_motorboot_stappen`, `roep_motorboot`, `stap_motorboten` |
| Slepen: aanhaken, losgooien, de lijn in beeld | `spel/vlet_sleep.cpp` | `wissel_sleep`, `trek_sleep`, `span_lijn` |
| Slepen: hoe hard de lijn trekt | `boten/sleep.cpp` | `stap`, `haak`, `kan` |
| Rondlopen op de Thor: stuur loslaten, meebewegen | `spel/vlet_dek.cpp` | `laat_stuur_los`, `draag` |
| Waar je op de Thor kunt staan, de deur | `wal/scheepsdek.cpp` | `vloer`, `mag`, `bij_deur` |
| Motorboten: ligplaats, draaiende delen, getallen | `spel/motorboot_beeld.cpp` | `lees_motorboten`, `meng_motorboten` |
| Motorboten: tekenen, toetsen, foto's | `Source/VletMotorboot.cpp` | `TekenMotorboten`, `LeesMotorboot`, `MotorFotos` |
| Motorboten: snelheid en gas in beeld | `spel/meterbeeld.cpp` | `motorboot` |
| Vaarroute: oever, golven en luwte achter de sluis | `route/vaarroute.cpp`, aan de plas gekoppeld in `spel/plas.cpp` | `land_sdf`, `reken_luwte`, `lees_route` |
| Vaarroute: waterstand, schutten, sluisdeuren | `route/sluizen.cpp` | `peil`, `schut`, `deuren_bij` |
| Vaarroute: lage bruggen en de mast ertegenaan | `route/bruggen.cpp` | `boven`, `mast_kracht` |
| Vaarroute: sluisknop, wat er in beeld staat, de mast plat, stand van de deuren | `spel/vlet_route.cpp` | `gids`, `zeg_sluis`, `maak_mast`, `sluisdeuren` |
| Vaarroute: water op het juiste peil, geen water op het land | `Python/plas/water_route.py`, getallen in `Source/VletWater.cpp` | `gebied_code`, `masker_code`, `LegOever` |
| Vaarroute: golven en vlagen rond de boot | `spel/vlet_water.cpp` | `leg_veld`, `vul_veld` |
| Sluisdeuren en lampen tekenen, foto's van de route | `Source/VletSluis.cpp` | `MaakSluis`, `TekenSluis`, `RouteFotos` |
| Hoogte van het water op een plek, met de waterstand achter de sluis | `spel/plas.h` | `water_y` |
| De zeilboten van de club en de zeilschool: naam, nummer, kleur | `boten/vloot.h` | `VLOOT`, `BOOTJES`, `DE_ZEILSCHOOL`, `tegenstander` |
| Van boot wisselen: maten, delen en zwaarden van vlet en schouw | `spel/vlet_boot.cpp` | `neem_boot`, `lees`, `maak_zwaard` |
| Model, kleur, naam en nummer van de boot op het scherm | `Source/VletVloot.cpp` | `VolgBoot`, `VerfBoot`, `VerfBootje`, `ZetBoot` |
| Hoe een computerboot kruist, wendt en trimt | `boten/schipper.cpp` | `doelkoers`, `trim` |
| Hoe een computerboot vaart (lichte berekening) | `boten/lichte_boot.cpp`, zeilen `boten/zeilen.cpp` | `stap`, `krachten`, `zeilen` |
| Wind achter en naast andere boten | `boten/vuile_wind.cpp` | `vuile_wind` |
| Een parkoers inlezen en nakijken | `wedstrijd/baan.cpp`, inhoud in `data/courses/*.json` | `lees` |
| Spelregels van een parkoers: start, poortjes, ronden, straf, sterren | `wedstrijd/baanloop.cpp` | `volg`, `kruist`, `rond`, `sterren` |
| Hoe netjes je aanlegt of iemand oppikt | `wedstrijd/aanlegkeuring.cpp` | `aanleg`, `drenkeling`, `sterren` |
| Computer die een parkoers voordoet | `wedstrijd/stuurautomaat.cpp`, `wedstrijd/stuurautomaat_aanleg.cpp` | `stuur`, `aanleg` |
| Sterren en doelpijl op het scherm | `spel/scherm_delen.cpp` | `sterren_rij`, `doel_pijl` |
| Welke toets wat doet, andere toets kiezen, naam van een toets in een tekst | `spel/toetsen.cpp` | `SOORT`, `zet_toets`, `toetsen_van`, `met_toetsen` |
| Voorkeuren: rondkijken, geluidssterkte, wat er in beeld staat | `spel/voorkeuren.cpp` | `soort`, `wil`, `instel_regel` |
| Het scherm Instellingen | `spel/instel_scherm.cpp`, in Unreal `Source/VletInstellen.cpp` | `teken_toetsen`, `neem_toets`, `OpenInstellingen`, `BewaarInstellingen` |
| Is een toets van een actie ingedrukt | `Source/VletInstellen.cpp` | `Houdt`, `Drukt` |
| Lijst met toetsen links onder in beeld | `spel/toets_hulp.cpp`, wanneer hij er staat `spel/voorkeuren.cpp` | `varen`, `lopen`, `motor`, `volg` |
| Knoppen kiezen met pijltjes, muis en controller | `spel/knoppen.cpp` | `verwerk`, `stap` |
| Tekst, vlakken en kleuren op het scherm | `spel/tekenlijst.cpp`, met Slate in `Source/VletTekenlijst.cpp` | `Doek`, `TekenLijst` |
| Vastmaken aan een steiger of paal, landvasten | `spel/vlet_aanleggen.cpp` | `zoek_wal`, `wissel_vast`, `trek_lijnen` |
| Botsen met steigers en palen | `spel/vlet_laden.cpp` | `zoek_vormen` |
| Oever, diepte, luwte | `spel/plas.cpp` | |
| Zon, lucht, wolken, bomen neerzetten | `Python/plas/neerzetten.py` | `licht`, `bomen` |
| Blad, zeildoek, touw | `Python/plas/materialen.py` | `doorschijnend`, `lijn_materiaal`, `bootkleur` |
| Volgorde van het bouwen van de levels | `Python/plas_bouw.py` | `bouw`, `bouw_niveau`, `stap`, `VERSIE` |
| De Bootjes die in Harderhaven afgemeerd liggen | `Python/plas/neerzetten.py` | `havenvletten`, `_bootje` |
| Zeilnummer op het grootzeil | `gereedschap/zeilnummer.py` | `cijfers` |
| Model van de vlet uit Godot halen | `gereedschap/export/vlet.gd` | `boot`, `scharnieren`, `namen` |
| Model van de lelieschouw uit Godot halen, waar zijn bemanning zit | `gereedschap/export/schouw.gd`, `gereedschap/export_schouw.gd` | `scharnieren`, `ANDERS` |
| Houdingen van de stuurman uit Godot halen | `gereedschap/export/stuurman.gd` | `kant` |
| Bewegingen te voet uit Godot halen | `gereedschap/export/te_voet.gd` | `te_voet` |
| Modellen en ligplaatsen van de motorboten uit Godot halen | `gereedschap/export/motorboten.gd` | `motorboten` |
| Maten en proefvaarten van de motorboten uit Godot halen | `gereedschap/meet_motorboten.gd` | `_vaar`, `_sleep_vaart` |
| Loopkaart uit Godot halen | `gereedschap/export/lopen.gd` | `lopen` |
| Bootjes van de zeilschool uit Godot halen | `gereedschap/export/bootjes.gd` | `bootjes` |
| Harderhaven uit Godot halen (`--kaart=harderhaven`) | `gereedschap/export/gebied_vaart.gd` | |
| Haven en jachthavens uit Godot halen | `gereedschap/export/haven.gd` | `haven` |
| Oever, sluizen en bruggen van de vaarroute uit Godot halen | `gereedschap/export_route.gd` | |
| Land, huizen en bomen langs de vaarroute uit Godot halen | `gereedschap/export/route.gd` | `route` |
| Sluizen met hun deuren en lampen uit Godot halen | `gereedschap/export/route_sluis.gd` | `sluis`, `_steen` |
| Boeien, lessteiger en doelpijl maken | `gereedschap/export/les.gd` | `les` |
| Huizen en skyline uit Godot halen | `gereedschap/export/stad.gd` | `stad`, `gevel` |
| Bodem en bomen uit Godot halen | `gereedschap/export/natuur.gd` | `grond`, `bomen` |
| Zeilkracht, romp, wind, golven (natuurkunde) | de Godot-code, zie onder "Berekening" | |
| Foto's maken en fps meten | `Source/VletProefvaart.cpp`, van de lessen `Source/VletLessen.cpp` | `Proefvaart`, `LesFotos` |

`Source/` is `LelievletUnreal/Source/LelievletUnreal/`, `Python/` is `LelievletUnreal/Content/Python/`, `spel/` is `zeilkern/spel/`, `lessen/` is `zeilkern/lessen/`, `wedstrijd/` is `zeilkern/wedstrijd/`, `boten/` is `zeilkern/boten/`, `wal/` is `zeilkern/wal/`, `route/` is `zeilkern/route/`, `net/` is `zeilkern/net/`.

## Hoe het samenhangt

    Godot-spel -- gereedschap/export.gd --> LelievletUnreal/Bron -- plas_bouw.py --> level in Unreal
    Godot-spel -- gereedschap/gd2cpp.py --> zeilkern/bron --> zeilkern/spel (VletSpel) --> VletPawn tekent

## Alle bestanden

### In Unreal: `LelievletUnreal/Source/LelievletUnreal/`

- `VletPawn.h`, `VletPawn.cpp`: opstarten, en elk beeld invoer, rekenen, tekenen, camera; `VletDelen.h`: kleine bundels die daarbij horen
- `VletInvoer.cpp`, `VletPad.cpp`, `VletModellen.cpp`, `VletStuurman.cpp`, `VletLoper.cpp`, `VletWater.cpp`, `VletCamera.cpp`, `VletGebied.cpp`, `VletSluis.cpp`, `VletUitleg.cpp`, `VletEffect.cpp`, `VletDag.cpp`, `VletGeluid.cpp`, `VletKeuzes.cpp`, `VletInstellen.cpp`, `VletLessen.cpp`, `VletAnderen.cpp`, `VletSamen.cpp`, `VletVloot.cpp`, `VletMotorboot.cpp`, `VletProefvaart.cpp`: de rest van `AVletPawn`, per onderwerp
- `VletHuid.h`: een mens tekenen, gedeeld door stuurman en schipper
- `VletHulp.h`: omrekenen van meters en assen van het spel naar Unreal
- `VletMenu.h`, `VletMenu.cpp`: het startmenu
- `VletMeters.h`, `VletMeters.cpp`: meters en lesscherm; `VletTekenlijst.h`, `VletTekenlijst.cpp`: tekent een lijst uit de zeilkern; `VletLetter.h`, `VletLetter.cpp`: de letters
- `VletScherm.h`, `VletScherm.cpp`: de spelstand en foutmeldingen
- `Zeilkern/`: per `.cpp` van de zeilkern een `Kern_<naam>.cpp` dat hem insluit. Nieuw bestand in de zeilkern? Dan hier ook een. `Zeilkern/Regels.h` zet de waarschuwingen goed.
- `LelievletUnreal.cpp`, `LelievletUnreal.Build.cs`, `Source/LelievletUnreal.Target.cs`, `Source/LelievletUnrealEditor.Target.cs`: vaste onderdelen van een Unreal-project

### Level bouwen: `LelievletUnreal/Content/Python/`

- `init_unreal.py`: draait als het project opent
- `plas_bouw.py`: volgorde en `VERSIE`
- `plas/basis.py` paden en verslag, `plas/inlezen.py` modellen en plaatjes, `plas/assen.py` assen, `plas/materialen.py`, `plas/water.py`, `plas/water_route.py`, `plas/schroef.py`, `plas/haven.py`, `plas/neerzetten.py`

### Boot tussen berekening en beeld: `zeilkern/spel/`

- `vlet_spel.h`: alles wat Unreal van de boot ziet
- `vlet_binnen.h`: gedeeld binnenwerk
- `gebied.h`: de vaargebieden en startplekken; `test_harderhaven.cpp` vaart op de tweede kaart
- `vlet_spel.cpp` vaste rekenstappen en meters, `vlet_boot.cpp` vlet of schouw, `vlet_laden.cpp`, `vlet_aanleggen.cpp`, `vlet_bestuur.cpp`, `vlet_beeld.cpp`, `vlet_water.cpp`, `vlet_lessen.cpp`, `vlet_anderen.cpp`, `vlet_wal.cpp`, `vlet_motorboot.cpp`, `vlet_sleep.cpp`, `vlet_dek.cpp`, `vlet_route.cpp`, `vlet_uitleg.cpp`, `vlet_lucht.cpp`, `vlet_meting.cpp`, `motorboot_beeld.cpp`; `test_motorvaart.cpp` vaart een rondje met elke motorboot, `test_sleep.cpp` sleept, `test_dek.cpp` loopt over de Thor, `test_onderweg.cpp` gaat door de sluis en onder een lage brug door
- `effect.h`, `vlet_effect.cpp`, `schroefwater.h`, `schroefwater.cpp`, `schroefkaart.cpp`, `spetters.h`, `spetters.cpp`, `deining.h`, `deining.cpp`, `rompen.h`, `rompen.cpp`: wat er op en rond het water beweegt; `test_effect.cpp` vaart ermee
- `geluid.h`, `geluid.cpp`, `hekgolf.h`, `hekgolf.cpp`, `plas.h`, `plas.cpp`, `stuurman.h`, `stuurman.cpp`, `meterbeeld.h`, `meterbeeld.cpp`
- `tekenlijst.h`, `tekenlijst.cpp`, `letterbreedte.h` (gemaakt met `letterbreedte.py`), `knoppen.h`, `knoppen.cpp`
- `toetsen.h`, `toetsen.cpp`, `voorkeuren.h`, `voorkeuren.cpp`, `instel_scherm.h`, `instel_scherm.cpp`, `toets_hulp.cpp`: toetsen, voorkeuren en het scherm Instellingen; `test_instellen.cpp` wisselt toetsen en klikt door het scherm
- `uitleg.h`, `uitleg_beeld.cpp`, `meetpaneel.cpp`: uitleg over het zeilen; `test_uitleg.cpp` zet alles aan en uit
- `pad.h`, `pad.cpp`, `pad_namen.h`, `pad_namen.cpp`, `wiel_bladen.cpp`, `wiel_iconen.cpp`, `wiel_beeld.cpp`: de controller; `test_pad.cpp` drukt op de knoppen
- `les_spel.h`, `les_spel.cpp`, `les_scherm.h`, `les_scherm.cpp`, `les_kaarten.cpp`, `les_balk.cpp`, `les_tekening.h`, `les_tekening.cpp`
- `baan_spel.h`, `baan_spel.cpp`, `baan_scherm.h`, `baan_scherm.cpp`, `baan_balk.cpp`, `race_spel.h`, `race_spel.cpp`, `race_beeld.cpp`, `scherm_delen.h`, `scherm_delen.cpp`
- samen zeilen: `samen.h`, `vlet_samen.cpp`, `samen_anderen.cpp`, `samen_race.cpp`, `samen_scherm.h`, `samen_scherm.cpp`, `samen_kaarten.cpp`; `test_samen.cpp` laat twee keer het hele spel via een server met elkaar varen, ook een wedstrijd tot en met de uitslag (`test_samen.h`: klikken, typen en de klok)
- `test_spel.cpp`, `test_aanleggen.cpp`, `test_lesscherm.cpp`, `test_baanscherm.cpp`, `test_wedstrijd.cpp`, `test_schouw.cpp`, `test.sh`: vergelijkt met Godot; `lees_los.h` leest de bestanden zonder Unreal

### Zeillessen WSA 1 tot 4: `zeilkern/lessen/`

- `les_stand.h`, `les_stand.cpp` (plek en stand van de boot ten opzichte van de wind), `leerlijn.h`, `leerlijn.cpp`, `les_opdracht.h`, `les_opdracht.cpp`, `les_loop.h`, `les_loop.cpp`, `zeil_hulp.h`, `zeil_hulp.cpp`, `les_coach.h`, `les_coach.cpp`, `les_oorzaak.h`, `les_oorzaak.cpp`, `les_robot.h`, `les_robot.cpp`, `les_robot_aanleg.cpp`
- `test_lessen.cpp`: vaart elke les en elk examen; draait mee in `spel/test.sh`

### Parkoersen en wedstrijden: `zeilkern/wedstrijd/`

- `baan.h`, `baan.cpp`, `baanloop.h`, `baanloop.cpp`, `aanlegkeuring.h`, `aanlegkeuring.cpp`, `stuurautomaat.h`, `stuurautomaat.cpp`, `stuurautomaat_aanleg.cpp`
- `test_parkoers.cpp`: vaart een parkoers met de stuurautomaat; `spel/test.sh` legt de tijden naast Godot
- `voorrang.h`, `voorrang.cpp`, `race_baan.h`, `race_baan.cpp`, `race.h`, `race.cpp`, `race_route.cpp`: wedstrijden
- `test_race.cpp`: laat computerboten een wedstrijd uitvaren

### Vaarroute naar de Coolhaven: `zeilkern/route/`

- `vaarroute.h`, `vaarroute.cpp`, `sluizen.h`, `sluizen.cpp`, `bruggen.h`, `bruggen.cpp`: getallen uit `Bron/route.json` en `Bron/route.bin`
- `test_route.cpp`: legt alles naast Godot (`route_meting.json`) en vaart door een sluis

### Computerboten: `zeilkern/boten/`

- `motorboot.h`, `motorboot.cpp`: wat voor elke motorboot gelijk is; `motorboten.h`, `motorboten.cpp`: de RIB, de open boten (Baldur, Whaly, Animal) en de Thor
- `sleep.h`, `sleep.cpp`: de sleeplijn achter een motorboot
- `volgboot.h`: een motorboot die een andere speler vaart
- `test_rib.cpp`, `test_motorboten.cpp`: leggen ze naast de metingen uit Godot (`rib_meting.json`, `motorboten_meting.json`)
- `vloot.h`: de zes vletten, negen Bootjes en drie schouwen waaruit je kiest
- `profiel.h`, `profiel.cpp` (kracht op een zeil, zwaard of roer), `zeilen.h`, `zeilen.cpp`, `lichte_boot.h`, `lichte_boot.cpp`, `vuile_wind.h`, `vuile_wind.cpp`, `schipper.h`, `schipper.cpp`
- `test_boten.cpp`: legt een lichte boot naast Godot. De schipper is bewust beter dan in Godot: daar stond de regel "te ver opzij, dus overstag" verkeerd om, en miste hij bij harde wind de boeien.

### Samen zeilen, het netwerk: `zeilkern/net/`

Ieder rekent zijn eigen boot uit, net als alleen; de server geeft door waar iedereen is. Kent geen beeld en geen boten.

- `pakje.h` (getallen in bytes), `afspraken.h`, `afspraken.cpp`, `verbinding.h`, `verbinding.cpp` (het enige bestand dat ENet kent), `enet_alles.cpp`
- `server.h`, `server.cpp`, `server_beheer.cpp`, `wedloop.h`, `wedloop.cpp`, `klant.h`, `klant.cpp`, `briefjes.h`, `briefjes.cpp`, `zoeker.h`, `zoeker.cpp`, `huis.h`, `huis.cpp`
- `naam_filter.h`, `naam_filter.cpp` (zoeken), `naam_woorden.cpp` (inlezen): vertaald uit `scripts/accounts/naam_filter.gd`
- `test_net.cpp`: server en spelers met een slecht net ertussen; `test_namen.cpp`: het namenfilter naast dat van Godot
- `enet/`: ENet 1.3.17, niet zelf geschreven en niet wijzigen

### Losse server met beheerpagina: `zeilkern/server/`

Een programma op zich, zonder Unreal; Unreal bouwt deze map niet. Gebruikt `net/`.

- `server_main.cpp`, `keuzes.h`, `keuzes.cpp` (server.txt)
- `beheer_daden.h`, `beheer_daden.cpp`, `beheer_stand.cpp`, `beheer_lezen.h` (velden uit een opdracht), `beheer_web.h`, `beheer_web.cpp`
- `pagina/`: de webpagina zelf (html, js, css)
- `server.sh` (bouwen, ook voor Windows), `test.sh`, `test_beheer.cpp` (met `kijken` erachter blijft hij staan voor een browser)
- `derden/`: cpp-httplib en JSON for Modern C++, niet zelf geschreven en niet wijzigen

### Aan wal: `zeilkern/wal/`

- `loopkaart.h`, `loopkaart.cpp`, `loper.h`, `loper.cpp`, `lijf.h`, `lijf.cpp`
- `dek.h`: wat de schipper van een schip moet weten; `scheepsdek.h`, `scheepsdek.cpp`: het dek en de kajuit van de Thor
- `test_wal.cpp`: legt `plekken.json` (4000 plekken uit Godot) naast de loopkaart en loopt een rondje; draait mee in `spel/test_spel.cpp`

### Berekening: `zeilkern/bron/`

Vertaald uit Godot, dus lang en niet met de hand te wijzigen. Pas de Godot-code aan en draai `gereedschap/gd2cpp.py`.

| C++ | Godot | Waarover |
|---|---|---|
| `boat_physics` | `scripts/core/boat_physics.gd` | de hele boot, elke rekenstap |
| `hull_volume`, `hull_hydrostatics` | `scripts/physics/` | drijven, helling, water in de boot |
| `sail_vlm`, `sail_cloth` | `scripts/physics/` | wind op het zeil, vorm van het doek |
| `oorzaak_zoeker` | `scripts/academy/root_cause_analyzer.gd` | waardoor een manoeuvre misging, zonder de teksten |
| `env_state`, `golf_veld` | `scripts/core/` | wind, vlagen, golven |

Met de hand geschreven: `gd.h`, `gd.cpp` (Godot-typen in C++), `model_data.h`, `model_data.cpp`, `lake_data.h`.
`zeilkern/test.sh` en `zeilkern/test/vergelijk.cpp` vergelijken met de meetvaarten in `zeilkern/test/vaarten.json`.

### Gereedschap: `gereedschap/`

- `export.gd`: modellen uit Godot halen, met `export/basis.gd` (materialen, glb schrijven), `export/onderdeel.gd` (een model met zijn materialen), `export/vlet.gd`, `export/stootwillen.gd`, `export/stuurman.gd`, `export/te_voet.gd`, `export/lopen.gd`, `export/motorboten.gd` (met een scherm: xvfb-run), `export/stad.gd`, `export/haven.gd`, `export/natuur.gd`, `export/gebied_vaart.gd`, `export/bootjes.gd`, `export/water.gd`, `export/les.gd`, `export/route.gd`, `export/route_sluis.gd`
- `export_schouw.gd`: de lelieschouw, met `export/schouw.gd`; een eigen begin omdat de bemanning er anders zit (ook met een scherm)
- `export_route.gd`: `Bron/route.json`, `Bron/route.bin` en met `meet_route.gd` de metingen voor `test_route.cpp`
- `gd2cpp.py`: GDScript naar C++, met `gd2cpp_delen/woorden.py` (welke klassen, welke namen), `gd2cpp_delen/pleisters.py` `gd2cpp_delen/pleister_oorzaak.py`, `gd2cpp_delen/pleister_motorboten.py` en `gd2cpp_delen/pleister_rib.py` (wat bewust anders is), `gd2cpp_delen/lezen.py`, `gd2cpp_delen/typen.py`, `gd2cpp_delen/zin.py`, `gd2cpp_delen/vertaler.py`, `gd2cpp_delen/klasse.py`
- `meters_svg.cpp`, `lessen_svg.cpp`, `pad_svg.cpp`, `uitleg_svg.cpp`, `instel_svg.cpp`, met `svg.h`: de meters, de schermen van de lessen, het actiewiel, de uitleg over het zeilen en de instellingen bekijken zonder Unreal
- `rompatlas.py`: de breedte van elke romp in een plaatje, na `export.gd` of `meet_motorboten.gd` draaien
- `letterbreedte.py`: hoe breed elke letter is, voor `letterbreedte.h`
- `menuplaatjes.gd`: plaatjes van het startmenu naar `Bron/menu/`
- `meetvaarten.gd`, `meetspel.gd`, `meetboten.gd`, `meet_rib.gd`, `meet_motorboten.gd`, `meet_namen.gd`: metingen in Godot voor de tests
- `zeilnummer.py`: het grootzeil met het nummer van elke boot uit `boten/vloot.h`, na `export.gd` draaien

### Overig

- `OVERSTAP.md`: plan, stand en leerpunten
- `controle.sh`: controleert deze index en de lengte van de bestanden, met `gereedschap/index_controle.py` (staat elke functie uit de tabel echt in dat bestand)
- `LelievletUnreal/Bron/`: gemaakte modellen, `scene.json` en `vlet.json`; `harderhaven/` is wat daar anders is; niet lezen, wel groot
- `LelievletUnreal/LosseVersie/`: `.bat`-bestanden voor de losse versie
- `LelievletUnreal/Config/`: instellingen van het project

## Afspraken

- Eén onderwerp per bestand, met bovenaan één regel die zegt waar het over gaat.
- Hooguit 300 regels. Wordt het langer, knip het dan op.
- Nieuw bestand? Zet het in deze index, met de belangrijkste functie erbij. Draai `sh unreal/controle.sh`; die keurt het af als er iets ontbreekt.
