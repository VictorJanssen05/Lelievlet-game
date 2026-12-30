# Alle bestanden van de Unreal-versie

Zoek je waar een onderwerp staat? Kijk dan eerst in [`INDEX.md`](INDEX.md). Hier staat per map welk bestand waarvoor is.

## In Unreal: `LelievletUnreal/Source/LelievletUnreal/`

- `VletPawn.h`, `VletPawn.cpp`: opstarten, en elk beeld invoer, rekenen, tekenen, camera; `VletDelen.h`: kleine bundels die daarbij horen
- `VletBouw.h`, `VletBouw.cpp`: zelf een parkoers maken: bestanden, muis, controller en foto's
- `VletAnderPad.h`, `VletAnderPad.cpp`: PlayStation- en Switch-controllers doorgeven aan Unreal
- `VletRedding.h`: `-reddingfoto`, foto's van juichen en van de drenkeling die aan boord klimt
- `VletZeeschouw.cpp`, `VletInvoer.cpp`, `VletPad.cpp`, `VletModellen.cpp`, `VletDoek.cpp`, `VletSchoot.cpp`, `VletRif.cpp`, `VletFokpak.cpp`, `VletBemanning.cpp`, `VletLoper.cpp`, `VletLopers.cpp`, `VletMens.cpp`, `VletWater.cpp`, `VletCamera.cpp`, `VletGebied.cpp`, `VletSluis.cpp`, `VletSluisFoto.cpp`, `VletSluisSchip.cpp`, `VletSluisLicht.cpp`, `VletSluisRamen.cpp`, `VletHelling.cpp`, `VletUitleg.cpp`, `VletEffect.cpp`, `VletNatuur.cpp`, `VletBootfoto.cpp`, `VletGroei.h`, `VletGroei.cpp`, `VletDag.cpp`, `VletWolken.cpp`, `VletWaaien.cpp`, `VletLantaarns.cpp`, `VletGeluid.cpp`, `VletKlanken.cpp`, `VletKeuzes.cpp`, `VletInstellen.cpp`, `VletLessen.cpp`, `VletAnderen.cpp`, `VletUiterlijk.cpp`, `VletSamen.cpp`, `VletLaadfilm.cpp`, `VletVloot.cpp`, `VletMotorboot.cpp`, `VletAvontuur.cpp`, `VletPonton.cpp`, `VletProefvaart.cpp`, `VletMeten.cpp`, `VletFpsProef.cpp`, `VletBeeldstand.cpp`, `VletSnelheid.cpp` (met `VletTeller.h`): de rest van `AVletPawn`, per onderwerp
- `VletEigen.h`, `VletEigen.cpp`, `VletEigenVerf.cpp`: je eigen vlet en je zeiler, bewaren en verven
- `VletSchade.h`, `VletSchade.cpp`, `VletSchadeFoto.cpp`: krassen, deuken en vuil; `VletKlus.cpp`, `VletKlusFoto.cpp`: klussen in de botenloods; `VletRadio.cpp`: de radio in de loods; `VletLoods.cpp`: de boot die je liet staan en de klussende scouts; `VletSteiger.cpp`: de boten aan de steiger van Maasgroep 18
- `VletVlaggen.h`, `VletVlaggen.cpp`: de wapperende vlaggen
- `VletZwanen.h`, `VletZwanen.cpp`: de zwanen, eenden, ganzen en reigers, en de foto's ervan
- `VletSloepen.cpp`: de sloepen van andere mensen, en de foto's ervan
- `VletHuid.h`: een mens tekenen, gedeeld door stuurman en schipper
- `VletHulp.h`: omrekenen van meters en assen van het spel naar Unreal
- `VletMenu.h`, `VletMenu.cpp`: het startmenu
- `VletMeters.h`, `VletMeters.cpp`: meters en lesscherm; `VletTekenlijst.h`, `VletTekenlijst.cpp`: tekent een lijst uit de zeilkern
- `VletScherm.h`, `VletScherm.cpp`: de spelstand en foutmeldingen
- `Zeilkern/`: per `.cpp` van de zeilkern een `Kern_<naam>.cpp` dat hem insluit. Nieuw bestand in de zeilkern? Dan hier ook een. `Zeilkern/Regels.h` zet de waarschuwingen goed.
- `LelievletUnreal.cpp` (kiest ook op welke kaart je begint), `LelievletUnreal.Build.cs`, `Source/LelievletUnreal.Target.cs`, `Source/LelievletUnrealEditor.Target.cs`: vaste onderdelen van een Unreal-project

## Laadscherm: `LelievletUnreal/Source/LelievletLaadscherm/`

Een eigen module, omdat Unreal hem al inlaadt voordat er een venster is. In `INDEX.md` heet deze map `Laadscherm/`.

- `VletLaadscherm.h`, `VletLaadscherm.cpp`: foto of film met een balk; `VletLaadwacht.cpp`: na het laden wachten tot het beeld af is
- `VletGegevens.h`, `VletGegevens.cpp`: bestanden van het spel vinden; `VletLetter.h`, `VletLetter.cpp`: de letters. Het spel zelf gebruikt ze ook.
- `LelievletLaadscherm.cpp`, `LelievletLaadscherm.Build.cs`: aanmelden bij Unreal

## Level bouwen: `LelievletUnreal/Content/Python/`

- `init_unreal.py`: draait als het project opent
- `plas_bouw.py`: volgorde en `VERSIE`
- `plas/basis.py` paden en verslag
- `plas/stand.py` hoe ver het bouwen is
- `plas/inlezen.py` modellen en plaatjes
- `plas/assen.py` assen
- `plas/materialen.py`
- `plas/bootverf.py`
- `plas/motorverf.py`
- `plas/thorverf.py`
- `plas/zeildoek.py`
- `plas/vlaggen.py`
- `plas/stella.py`
- `plas/zwanen.py`
- `plas/water.py`
- `plas/water_snel.py`
- `plas/water_route.py`
- `plas/schroef.py`
- `plas/haven.py`
- `plas/groei.py`
- `plas/gegevens.py`: wat het spel zelf leest, voor de losse versie
- `plas/waterkant.py`
- `plas/beschoeiing.py`; `plas/boomstammen.py`: de stammen rond de eilanden, hoort bij hetzelfde onderdeel
- `plas/kaartgrond.py`
- `plas/gevel.py`
- `plas/sier.py`
- `plas/neerzetten.py`
- `plas/wolken.py`
- `plas/mensen.py`: de mens met skelet (Joe), ook onderdeel `eigen`; los te proberen met `gereedschap/proef_mens.py`; zijn stoffen in `plas/mensverf.py`
- `plas/eigen.py`: verf voor de naam op de boeg, onderdeel `eigen`
- `plas/schade.py`: verf voor krassen, vuil en de gasbrander, ook onderdeel `eigen`
- `plas/keur.py`: noemt na het bouwen de modellen met schaduw zonder Nanite
- `plas/ondergrond.py`: de grond van de plas en zijn materialen; `plas/straat.py`: lantaarns, banken en stoplichten; `plas/deel.py`: alleen bouwen wat veranderd is

## Je eigen vlet: `zeilkern/eigen/` en `zeilkern/helling/`

- `eigen_staat.h`, `eigen_staat.cpp`: het profiel van de speler; `spel/eigen.h`, `spel/vlet_eigen.cpp`: hetzelfde in het spel
- `ontvangst.h`, `ontvangst.cpp`: een vlet krijgen, naam en nummer keuren; `zeiler.h`, `zeiler.cpp`: wie je bent, huid, haar en kleren
- `naam_plaat.h`, `naam_plaat.cpp`: de naam op de boeg; `zeilnummer.h`, `zeilnummer.cpp`: het nummer in het grootzeil
- `spel/vlet_scherm.h`, `spel/vlet_scherm.cpp`, `spel/vlet_kaarten.cpp`: het formulier en het paspoort; `spel/zeiler_scherm.h`, `spel/zeiler_scherm.cpp`: Jouw zeiler; `spel/tikveld.h`: het invulveld en de kleurvakken
- schade: `schade_meter.h`, `schade_meter.cpp`, `schade_regels.h`, `schade_regels.cpp`, `boot_schade.h`, `boot_schade.cpp`, `schade_vel.cpp`, en in het spel `spel/vlet_schade.cpp`
- de romp: `romp.h`, `romp.cpp`, `romp_vorm.h`, `romp_vorm.cpp`, met `plaats.h` voor het rekenen met punten
- een plek opknappen: `klus_plek.h`, `klus_plek.cpp`, `klus_vorm.cpp`, `klus_spullen.h`, `klus_spullen.cpp`
- `spel/test_schade.cpp`: legt klappen, krassen, deuken en klussen naast Godot, met de metingen van `gereedschap/meet_schade.gd`
- `spel/test_eigen.cpp`: de test van dit alles, met de metingen van `gereedschap/naamplaat.gd`
- `spel/helling.h`: de helling en de botenloods in het spel
- klussen in de loods: `spel/klus.h`, `spel/klus_beeld.h`, `spel/vlet_klus.cpp`, `spel/klus_doen.cpp`, `spel/klus_waar.cpp`, `spel/klus_hulp.cpp`, `spel/klus_radio.cpp`, `spel/klus_hud.cpp`, `spel/klus_hand.h`, `spel/klus_hand.cpp`, en het houtwerk `loods_hout.h`, `loods_hout.cpp`
- `spel/test_klus.cpp`, met de speler in `spel/test_klusser.h`: knapt een plek, een deuk, het vuil en de giek op, van spullen pakken tot bewaren
- `spel/test_klus_hulp.cpp`: één lakplek, één deuk en één plek op de giek zelf doen, en de leiding de rest laten doen
- `spel/test_radio.cpp`: de radio in de loods: binnen, buiten, de knoppen en alle nummers achter elkaar
- `spel/test_bemanning.cpp`, `spel/test_bemanning.h`: handen blijven vast, niemand schokt, iedereen kijkt rond
- `spel/test_overstap.cpp`: vier mensen gaan overstag in de vlet en de schouw; niemand schokt, raakt de giek of de mast, of laat de helmstok te lang los
- `spel/test_gewicht.cpp`: de knoppen voor het gewicht laten de bemanning in het spel echt verzitten
- `spel/test_zitplaatsen.cpp`: gewicht naar opzij, voren en achteren met twee tot vier mensen; niemand loopt door een ander, de giek, de mast of een bank heen
- `spel/test_hijs.cpp`: de fokkenmaat hijst en strijkt in de vlet en de schouw; hij staat op de vloer, houdt de val vast en gaat weer zitten
- `spel/test_reven.cpp`: de fokkenmaat rolt het zeil om de giek en eraf; zijn hand gaat met het doek mee, en daarna zit hij weer
- `spel/wrikker.h`, `spel/wrikker.cpp`, `spel/wrik_beeld.cpp`: staand wrikken met de riem door het wrikgat; `test_wrikken.cpp` meet het na in de vlet en de schouw
- `spel/roeier.h`, `spel/roeier.cpp`, `spel/roei_beeld.cpp`, `spel/vlet_roeien.cpp`: twee man roeien op de voorste doft, de stuurman stuurt of wrikt mee; `test_roeien.cpp` meet het na met drie en vier man
- `spel/hozer.h`, `spel/hozer.cpp`, `spel/hoos_beeld.cpp`: hozen met de puts; `test_hozen.cpp` meet het na in de vlet en de schouw, met drie en vier man
- `spel/zwaardhand.h`, `spel/zwaardhand.cpp`, `spel/zwaard_beeld.cpp`: de hand aan de hendel van het zwaard; `test_zwaardhand.cpp` meet het na (draait mee met `hozen`)
- `spel/stootwillen.h`, `spel/stootwillen.cpp`, `spel/stootwil_beeld.cpp`: stootwillen over het boord tillen; `spel/reiker.h`, `spel/reiker.cpp`: iemand die vanaf zijn bank ergens bij reikt; `test_stootwillen.cpp` meet het na (draait mee met `hozen`)
- `spel/stuurhand.h`, `spel/stuurhand.cpp`: de hand van de stuurman blijft aan de helmstok
- `spel/vuist.h`, `spel/vuist.cpp`: een hand om een touw of riem
- `spel/duwers.cpp`: de handen van wie de kar duwt tegen de boot; `test_duwers.h` meet dat na in `test_loods.cpp`
- `spel/klusser_hand.cpp`: het gereedschap van wie er klust, op de romp of het hout
- `spel/overboord.h`, `spel/overboord.cpp`, `spel/overboord_beeld.cpp`, `spel/samen_overstap.cpp`: in en uit een open boot stappen, voet voor voet; `test_overboord.cpp` meet het na bij elke boot
- `spel/test_rijder.cpp`, `spel/test_rijder.h`: een proefvaart aan het stuur van elke motorboot; zijn handen blijven eraan en niets schokt
- `spel/test_loods.cpp`: de klussende scouts een half uur volgen, hun gereedschap raakt wat ze schuren of verven, en een oude schram op de reservevlet schuren
- `spel/meevaren.h`, `spel/meevaren.cpp`, `spel/zitjes.h`, `spel/zitjes.cpp`, `spel/bemanning_mee.cpp`: wie er naast de stuurman in een motorboot zit en waar; `spel/test_meevaren.cpp` probeert elke boot, `spel/test_samen_meevaren.cpp` doet het met drie spelers
- `spel/riemen.h`, `spel/riemen.cpp`: de riemen en de schipper van het jeugdbestuursbootje; `spel/test_riemen.cpp` vaart, roeit en sleept ermee
- `spel/test_slepen.h`, `spel/test_slepen_zelf.cpp`, `spel/test_slepen_zeil.cpp`, `spel/test_slepen_lang.cpp` (een lange sleep), `spel/test_slepen_over.cpp` (overstappen en losgooien), `spel/test_samen_ophaal.cpp` (met zijn tweeen een sleep maken), `spel/slepen.h`, `spel/slepen.cpp`, `spel/sleep_doen.cpp`, `spel/sleep_trek.cpp`, `spel/sleep_verhuis.cpp`, `spel/sleep_wie.cpp`, `spel/sleep_zwerf.cpp`, `spel/sleep_hulp.cpp`, `spel/sleep_koers.cpp`, `spel/samen_sleep.cpp` (samen zeilen, met `spel/test_samen_sleep.cpp` en `spel/test_samen_trein.cpp`; `spel/test_samen_stoot.cpp` probeert het botsen): slepen met elke motorboot, en een sleepboot van de computer; `spel/test_slepen.cpp` probeert elke combinatie, de haven uit en Harderhaven
- `spel/langszij.h`, `spel/langszij.cpp`, `spel/langszij_waar.cpp`, `spel/samen_langszij.cpp`, met `spel/test_langszij.cpp`, `spel/test_langszij_avontuur.cpp` en `spel/test_samen_langszij.cpp`: de Baldur met drie lijnen langszij een ander schip, en elke boot met twee lijnen op de Avontuur
- `spel/ligplaatsen.h`, `spel/ligplaatsen.cpp`, `spel/steiger_begin.cpp`: de boten aan de steiger van Maasgroep 18, en daar beginnen; `spel/test_ligplaatsen.cpp` speelt het na, `spel/test_samen_steiger.cpp` met twee spelers en `spel/test_samen_boten.cpp` met drie
- `spel/test_reserve.cpp`: met de reservevlet gaan varen, terugruilen aan de steiger en in de loods, en bewaren wat je opknapte

## Boot tussen berekening en beeld: `zeilkern/spel/`

- `vlet_spel.h`: alles wat Unreal aan het spel vraagt; `beeld.h`: wat het terugkrijgt om te tekenen
- `vlet_binnen.h`: gedeeld binnenwerk (zijn includes staan in `vlet_delen.h`); `schootloop.h`: hoe snel de grootschoot loopt; `plek3.h`: een plek met een stand; `stand3.h`: omrekenen naar `beeld.h`
- `gebied.h`: de vaargebieden en startplekken; `startplek.cpp` begint daar in de gekozen boot, `test_startplek.cpp` probeert elke boot op elke plek en de steiger van de zeilschool; `test_harderhaven.cpp` vaart op de tweede kaart
- `vlet_spel.cpp` vaste rekenstappen en meters, `vlet_boot.cpp` vlet of schouw, `vlet_laden.cpp` (met `klem.h`), `vlet_inlezen.cpp`, `vlet_aanleggen.cpp`, `vlet_bestuur.cpp`, `vlet_beeld.cpp`, `vlet_doek.cpp` (met `doekrand.h`), `vlet_opdoek.cpp` (met `opdoek.h`), `vlet_rif.cpp`, `vlet_fokpak.cpp`, `vlet_schoot.cpp`, `vlet_water.cpp`, `vlet_lessen.cpp`, `vlet_anderen.cpp`, `vlet_wal.cpp`, `vlet_motorboot.cpp`, `vlet_sleep.cpp`, `vlet_dek.cpp`, `vlet_avontuur.cpp`, `vlet_ponton.cpp`, `vlet_film.cpp` (met `film.h`), `vlet_route.cpp`, `vlet_sluis.cpp`, `vlet_uitleg.cpp`, `vlet_lucht.cpp`, `vlet_meting.cpp`, `motorboot_beeld.cpp`; `test_motorvaart.cpp` vaart een rondje met elke motorboot, `test_sleep.cpp` sleept, `test_dek.cpp` loopt over de Thor, `test_wachtschip.cpp` loopt over de Avontuur en vaart ermee, `test_onderweg.cpp` gaat door de sluis en onder een lage brug door, `test_sluis.cpp` schut in beide sluizen heen en terug
- `effect.h`, `vlet_effect.cpp`, `vlet_kielzog.cpp`, `schroefwater.h`, `schroefwater.cpp`, `schroefkaart.cpp`, `spetters.h`, `spetters.cpp`, `deining.h`, `deining.cpp`, `rompen.h`, `rompen.cpp`: wat er op en rond het water beweegt; `test_effect.cpp` vaart ermee
- `sluis_lijnen.cpp`: in de kolk de landvasten vieren en doorhalen, zelf of door de bemanning; `test_sluislijnen.cpp`
- `sloepen.h`, `vlet_sloepen.cpp`, `sloep_vaart.cpp`, `sloep_sluis.cpp`, `sloep_weg.h`, `sloep_weg.cpp`, `sloep_praat.h`, `sloep_praat.cpp`, `samen_sloepen.cpp`, `sloep_beeld.h`, `sloep_beeld.cpp`: de sloepen die af en toe langskomen; `test_sloepen.h`, `test_sloepen.cpp`, `test_sloepen_boord.cpp`, `test_samen_sloepen.cpp`
- `sluisgast.h`, `sluisgast.cpp`: de vlet die met je mee de sluis in gaat; `test_sluisgast.cpp`
- `test_sluisram.cpp`: met vol gas tegen dichte sluisdeuren en kades, geen boot komt erdoor
- `sluisschipper.h`, `sluisschipper.cpp`: de rustige schipper die de Avontuur door de sluis vaart, voor de test en voor -avontuursluisfoto
- `vlet_anker.cpp`: het anker van de Avontuur in het spel; `test_anker_vast.cpp` (vol gas, en overstappen in een andere boot), `test_ankeren.cpp` en `test_samen_anker.cpp` (samen zeilen) proberen het uit
- `test_avontuursluis.cpp`: een rustige schipper vaart de Avontuur door het Kralingseverlaat, heen en terug, en met harde wind eruit
- `sluisramen.cpp`: welke ramen bij het Kralingseverlaat 's avonds verlicht zijn; maten uit `gereedschap/sluis/huis.py`
- `sluiswacht.h`, `sluiswacht.cpp`: de sluiswachter bij elke sluis; `test_sluis.cpp` kijkt of hij bij de deuren staat
- `meeleven.h`, `meeleven.cpp`: juichen als er iets gehaald is en naar voren schieten bij een klap; test `test_meeleven.cpp`
- `drenkeling.h`, `drenkeling.cpp`, `drenkeling_redden.cpp`: de mens die in een les of parkoers overboord ligt; `test_drenkeling.cpp`, `test_loefkant.cpp`; `_redden`: hoe hij aan boord klimt en als vierde gaat zitten
- `test_voordoen.cpp`: "Doe het voor" bij elke vaarles in het echte spel
- `buurman.h`, `buurman.cpp`, `vlet_buurman.cpp`: Jos, de boze buurman van Aeolus; `test_buurman.cpp`
- `praters.h`, `praters.cpp`, `praters_balkon.cpp`, `praters_zinnen.cpp`, `vlet_praters.cpp`: pratende mensen op het balkon, bij Aeolus en bij het welpenlokaal; `test_praters.cpp`
- `sluiskijkers.h`, `sluiskijkers.cpp`: wandelaars die bij de sluizen blijven kijken, en hoe zij en de sluiswachter kijken en zwaaien; `test_sluiskijkers.cpp`
- `hemel.h`, `hemel.cpp`: stand van de zon en het weer in de lucht; `test_hemel.cpp` kijkt dat na
- `vlaggen.h`, `vlaggen.cpp`: wapperende vlaggen; `test_vlaggen.cpp` laat ze hangen en waaien; `test_vlagen.cpp` kijkt naar de windvlagen op het water en of ze vloeiend doorlopen; `test_hekschuif.cpp` of de golf achter de boot niet schokt naast de romp; `test_schoot.cpp` volgt de schoten bij het wisselen van kant; `test_doek.cpp` kijkt of de fok vrij blijft van de mast en het achterlijk rond is
- `zwanen.h`, `zwanen.cpp`, `zwaan_plek.cpp`, `zwaan_houding.cpp`, `vlet_zwanen.cpp`, `vogel_soorten.cpp`, `zwaan_botten.h` (gemaakt met `gereedschap/zwaan/maak_zwaan.py`), `vogel_botten.h` (gemaakt met `gereedschap/vogels/maak_vogels.py`): de vogels op het water; `test_zwanen.cpp` kijkt of ze rustig bewegen, van de kant blijven en opzij gaan
- `klanken.h`, `klanken.cpp`, `vogels.h`, `vogels.cpp`, `vlet_klank.cpp`, `masten.h`: wat je om je heen hoort; `test_klanken.cpp` luistert op de plas, in het riet, in de haven en 's nachts, `test_motorklank.cpp` naar elke motor en onder een brug
- `geluid.h`, `geluid.cpp`, `hekgolf.h`, `hekgolf.cpp`, `hekbeeld.h`, `hekbeeld.cpp`, `golfburen.h`, `golfburen.cpp`, `botser.h`, `vlet_botsen.cpp`, `botsen_leeg.cpp`, `samen_duwen.cpp`, `test_samen_duwen.cpp`, `vlet_afduwen.cpp`, `test_botsen.h`, `test_botsen.cpp`, `test_duwen.cpp`, `plas.h`, `plas.cpp`, `stuurman.h`, `stuurman.cpp`, `bemanning.h`, `bemanning.cpp`, `overstap.h`, `overstap.cpp`, `overstap_handen.cpp`, `overstap_hijs.cpp`, `bemanning_plaats.cpp`, `zitplan.h`, `zitplan.cpp`, `verzitten.h`, `verzitten.cpp`, `rijder.h`, `rijder.cpp`, `schipper_beeld.cpp`, `aan_boord.h`, `aan_boord.cpp`, `meterbeeld.h`, `meterbeeld.cpp`, `melding.h`, `melding.cpp`, `wolken.h`, `wolken.cpp`, `windroos.cpp`
- `tekenlijst.h`, `tekenlijst.cpp`, `letterbreedte.h` (gemaakt met `letterbreedte.py`), `knoppen.h`, `knoppen.cpp`
- `toetsen.h`, `toetsen.cpp`, `voorkeuren.h`, `voorkeuren.cpp`, `instel_scherm.h`, `instel_scherm.cpp`, `toets_hulp.cpp`: toetsen, voorkeuren en het scherm Instellingen; `test_instellen.cpp` wisselt toetsen en klikt door het scherm
- `wegwijzer.h`, `wegwijzer.cpp`: pijltjes voor wie aan wal loopt; `wal/test_wal.cpp` loopt er een achterna
- `motor_tips.h`: wanneer een motorboot klem ligt of planeert; test in `test_motorvaart.cpp`
- `rib_gevoel.h`, `rib_gevoel.cpp`: hoe hard de RIB aanvoelt; `test_ribgevoel.cpp` geeft vol gas en laat hem steigeren
- `vrij.h`, `vlet_vrij.cpp`: de boten die rondvaren bij vrij zeilen; `test_vrij.cpp`
- `tuig.h`: wat er per soort zeilboot anders is, en hoe hij er na een rekenstap bij staat
- `minikaart.h`, `minikaart.cpp`, `vlet_minikaart.cpp`: het kaartje rechts boven; `test_minikaart.cpp`
- `routekaart.h`, `routekaart.cpp`: hetzelfde langs de vaarroute, met hoe ver het nog is
- `zeil_tips.h`, `zeil_tips.cpp`: wanneer een tip in beeld komt en weer weggaat; `test_tips.cpp` kijkt ook of je er bij gewoon zeilen geen last van hebt
- `bedien_paneel.h`, `bedien_paneel.cpp`: schuiven en knoppen voor de muis; `hud_maat.h`, `hud_maat.cpp`: blokken in beeld groter maken; `test_bedienen.cpp` sleept aan elke schuif en vaart met de turbo
- `uitleg.h`, `uitleg_beeld.cpp`, `meetpaneel.cpp`: uitleg over het zeilen; `test_uitleg.cpp` zet alles aan en uit
- `pad.h`, `pad.cpp`, `pad_namen.h`, `pad_namen.cpp`, `wiel_bladen.cpp`, `wiel_iconen.cpp`, `wiel_beeld.cpp`: de controller; `wiel_muis.cpp`: het wiel met toetsenbord en muis (`test_wiel_muis.cpp`); `test_pad.cpp` drukt op de knoppen; `pad_ander.h`, `pad_ander.cpp`, `pad_lezer.h`, `pad_lezer.cpp`: PlayStation- en Switch-controllers; `test_pad_ander.cpp`, en `gereedschap/pad_proef.cpp` om een echte controller te proberen zonder Unreal
- `les_spel.h`, `les_spel.cpp`, `les_scherm.h`, `les_scherm.cpp`, `les_kaarten.cpp`, `les_balk.h`, `les_balk.cpp` (ook voor de pontons), `les_tekening.h`, `les_tekening.cpp`
- `ponton_spel.h`, `ponton_spel.cpp`, `ponton_scherm.h`, `ponton_scherm.cpp`: oefenen bij de pontons van de zeilschool; `test_pontons.cpp` legt ze bij elke wind neer en laat de robot elke oefening uitvaren
- `oefenweg.h`, `oefenweg.cpp`: van les naar parkoers en terug, en de tekst naast de keuzes in het startmenu
- `baan_spel.h`, `baan_spel.cpp`, `baan_tijden.cpp`, `baan_scherm.h`, `baan_scherm.cpp`, `baan_balk.cpp`, `baan_raad.cpp`, `race_spel.h`, `race_spel.cpp`, `race_beeld.cpp`, `scherm_delen.h`, `scherm_delen.cpp`
- zelf een parkoers maken: `bouw_scherm.h`, `bouw_scherm.cpp`, `bouw_kaart.cpp`, `bouw_paneel.cpp`, `eigen_banen.h`, `eigen_banen.cpp`; `test_bouwen.cpp` klikt er een in elkaar en legt de punten naast die van Godot (`test_bouwen_godot.inc`, uit `gereedschap/meet_ontwerp.gd`)
- samen zeilen: `samen.h`, `vlet_samen.cpp`, `samen_anderen.cpp`, `samen_lopers.cpp`, `samen_terug.cpp`, `samen_kar.cpp`, `samen_pas.cpp`, `samen_boten.cpp`, `uiterlijk.h`, `samen_race.cpp`, `samen_ponton.cpp`, `samen_scherm.h`, `samen_scherm.cpp`, `samen_poging.cpp`, `samen_stoppen.cpp`, `samen_waar.cpp`, `roepen.h`, `roepen.cpp`, `samen_roepen.cpp`, `samen_kaarten.cpp`, `samen_namen.cpp`; `test_samen_begin.cpp` loopt langs vinden, meedoen, openen en alles wat daarbij mis kan gaan, en tekent die schermen als svg; `test_samen_halfweg.cpp`, `test_samen_overstap.cpp`, `test_samen_roepen.cpp` laat spelers weggaan en terugkomen midden in een wedstrijd en bij een ponton; `test_samen_eigen.cpp` doet dat met twee eigen vletten; `test_samen_loods.cpp` laat twee spelers de helling en de loods delen; `test_samen.cpp` laat twee keer het hele spel via een server met elkaar varen, ook een wedstrijd tot en met de uitslag (`test_samen.h`: klikken, typen en de klok); `test_samen_velen.cpp` doet het met acht spelers: aan dek van de Avontuur, slepen, de sluis, en een speler van wie de wifi wegvalt (`test_samen_velen.h`); `test_samen_wifi.cpp` doet het met acht spelers op slechte wifi
- `test_spel.cpp`, `test_film.cpp`, `test_aanleggen.cpp`, `test_lesscherm.cpp`, `test_baanscherm.cpp`, `test_wedstrijd.cpp`, `test_wijzer.cpp`, `test_schouw.cpp`, `test.sh`: vergelijkt met Godot; `lees_los.h` leest de bestanden zonder Unreal

## Zeillessen WSA 1 tot 4: `zeilkern/lessen/`

- `les_stand.h`, `les_stand.cpp` (plek en stand van de boot ten opzichte van de wind), `leerlijn.h`, `leerlijn.cpp`, `les_opdracht.h`, `les_opdracht.cpp`, `les_loop.h`, `les_loop.cpp`, `zeil_hulp.h`, `zeil_hulp.cpp`, `les_coach.h`, `les_coach.cpp`, `les_oorzaak.h`, `les_oorzaak.cpp`, `les_robot.h`, `les_robot.cpp`, `les_robot_aanleg.cpp`, `pontons.h`, `pontons.cpp`
- `test_lessen.cpp`: vaart elke les en elk examen; draait mee in `spel/test.sh`
- `test_beginner.cpp`: vaart WSA 1, 2 en 3 als een kind dat alleen doet wat de instructeur zegt; draait mee in `spel/test.sh`

## Parkoersen en wedstrijden: `zeilkern/wedstrijd/`

- `baan.h`, `baan.cpp`, `baanloop.h`, `baanloop.cpp`, `aanlegkeuring.h`, `aanlegkeuring.cpp`, `stuurautomaat.h`, `stuurautomaat.cpp`, `stuurautomaat_aanleg.cpp`, `stuurautomaat_poort.cpp`, `aanlegmanier.h`, `aanlegmanier.cpp`
- `ontwerp.h`, `ontwerp.cpp`: een parkoers dat de speler zelf maakt, in hetzelfde formaat als `data/courses/*.json`
- `test_kruisen.cpp`: poortjes tegen de wind in, zoals een speler ze zelf neerzet
- `test_parkoers.cpp`: vaart een parkoers met de stuurautomaat, met de wind van het spel (windkracht 5) of met `godot` erachter de wind uit het bestand; `spel/test.sh` legt de tijden naast Godot
- `voorrang.h`, `voorrang.cpp`, `uitwijken.h`, `uitwijken.cpp` (proef: `spel/test_uitwijken.cpp`), `race_baan.h`, `race_baan.cpp`, `race.h`, `race.cpp`, `race_route.cpp`: wedstrijden
- `test_aanleg.cpp`: laat de computer aanleggen bij een zelf neergezette steiger, uit acht richtingen
- `test_race.cpp`: laat computerboten een wedstrijd uitvaren

## Vaarroute naar de Coolhaven: `zeilkern/route/`

- `vaarroute.h`, `vaarroute.cpp`, `sluizen.h`, `sluizen.cpp`, `bruggen.h`, `bruggen.cpp`: getallen uit `Bron/route.json` en `Bron/route.bin`
- `test_route.cpp`: legt alles naast Godot (`route_meting.json`) en vaart door een sluis

## Computerboten: `zeilkern/boten/`

- `botsing.h`, `botsing.cpp`: botsen met stoten en gewichten, los van het spel; `test_botsing.cpp`
- `motorboot.h`, `motorboot.cpp`: wat voor elke motorboot gelijk is; `motorboten.h`, `motorboten.cpp`: de RIB, de open boten (Baldur, Whaly, Animal) en de Thor
- `wachtschip.h`, `wachtschip.cpp`: de Avontuur; `vaarwater.h`, `vaarwater.cpp`: wat ondiep en smal water met haar doet; `trossen.h`, `trossen.cpp`: haar vier landvasten; `zijlijnen.h`, `zijlijnen.cpp`: de lijnen waarmee een boot langszij een ander schip ligt; `anker.h`, `anker.cpp`: haar anker aan de ketting, met `test_anker.cpp`
- `zeeschouw.h`, `zeeschouw.cpp`, `zeeschouw_golf.cpp`: zeeschouw Aphrodite; `test_zeeschouw.cpp`: haar proefvaarten op de motor; `zeiltuig.h`, `zeiltuig.cpp`: haar zeilen en zwaarden, met `test_zeiltuig.cpp`; in beeld `spel/zeilbeeld.h`, `spel/zeilbeeld.cpp`, met `spel/test_zeilbeeld.cpp`
- `sleep.h`, `sleep.cpp`: de sleeplijn achter een motorboot
- `volgboot.h`: een motorboot die een andere speler vaart
- `test_vaargedrag.cpp`: proefvaarten met de Avontuur (topsnelheid, uitlopen, stoppen, draaien, wind, ondiep water)
- `roeiboot.h`, `roeiboot.cpp`: het jeugdbestuursbootje, een open boot die ook kan roeien; `test_roeiboot.cpp` kijkt naar snelheid, slag en draaien
- `test_rib.cpp`, `test_motorboten.cpp`, `test_avontuur.cpp`: leggen ze naast de metingen uit Godot (`rib_meting.json`, `motorboten_meting.json`)
- `vloot.h`: de zes vletten, negen Bootjes en drie schouwen waaruit je kiest
- `profiel.h`, `profiel.cpp` (kracht op een zeil, zwaard of roer), `zeilen.h`, `zeilen.cpp`, `lichte_boot.h`, `lichte_boot.cpp`, `vuile_wind.h`, `vuile_wind.cpp`, `schipper.h`, `schipper.cpp`
- `test_boten.cpp`: legt een lichte boot naast Godot. De schipper is bewust beter dan in Godot: daar stond de regel "te ver opzij, dus overstag" verkeerd om, en miste hij bij harde wind de boeien.

## Samen zeilen, het netwerk: `zeilkern/net/`

Ieder rekent zijn eigen boot uit, net als alleen; de server geeft door waar iedereen is. Kent geen beeld en geen boten.

- `pakje.h` (getallen in bytes), `afspraken.h`, `afspraken.cpp`, `nette_naam.cpp` (namen en teksten van spelers opschonen), `verbinding.h`, `verbinding.cpp` (het enige bestand dat ENet kent), `enet_alles.cpp`
- `server.h`, `server.cpp`, `server_beheer.cpp`, `server_spullen.cpp`, `server_boten.cpp`, `server_vloot.cpp`, `afspraken_boten.cpp`, `sloep_staat.h`, `sloep_staat.cpp`, `server_pas.cpp`, `pas.h`, `pas.cpp`, `wedloop.h`, `wedloop.cpp`, `klant.h`, `klant.cpp`, `klant_zicht.cpp`, `briefjes.h`, `briefjes.cpp`, `zoeker.h`, `zoeker.cpp`, `huis.h`, `huis.cpp`
- `naam_filter.h`, `naam_filter.cpp` (zoeken), `naam_woorden.cpp` (inlezen): vertaald uit `scripts/accounts/naam_filter.gd`
- `test_net.cpp`: server en spelers met een slecht net ertussen (`slecht_net.h`); `test_pas.cpp`: de eigen vletten en hun namen; `test_namen.cpp`: het namenfilter naast dat van Godot
- `enet/`: ENet 1.3.17, niet zelf geschreven en niet wijzigen

## Losse server met beheerpagina: `zeilkern/server/`

Een programma op zich, zonder Unreal; Unreal bouwt deze map niet. Gebruikt `net/`.

- `server_main.cpp`, `keuzes.h`, `keuzes.cpp` (server.txt)
- `beheer_daden.h`, `beheer_daden.cpp`, `beheer_stand.cpp`, `beheer_lezen.h` (velden uit een opdracht), `beheer_web.h`, `beheer_web.cpp`
- `pagina/`: de webpagina zelf (html, js, css)
- `server.sh` (bouwen, ook voor Windows), `test.sh`, `test_beheer.cpp` (met `kijken` erachter blijft hij staan voor een browser), `test_verbind.cpp` (proef tegen een server die al draait, niet in `test.sh`)
- `derden/`: cpp-httplib en JSON for Modern C++, niet zelf geschreven en niet wijzigen

## De botenhelling en de botenloods: `zeilkern/helling/`

De regels, zonder beeld. Plekken staan in de assen van het terrein: a langs de kade, d naar het water.

- `terrein.h`, `terrein.cpp`: maten, muren, vloer en de schuifdeur; `muren.cpp`: gemaakt door `gereedschap/helling_muren.gd`, niet met de hand wijzigen
- `kar.h`, `kar.cpp`: de kar op de rails; `erf.h`, `erf.cpp`: de kar los over het erf en in de loods; `hulp.h`, `hulp.cpp`: de scouts die komen helpen; `klussers.h`, `klussers.cpp`: de scouts die altijd in de loods klussen; `weg.h`, `weg.cpp`: hun weg zoeken
- In het spel: `spel/helling.h` (wat de rest van het spel ervan mag vragen, zoals `klusbaar`), `spel/vlet_helling.cpp`, `spel/helling_doen.cpp`, `spel/helling_beeld.h`, `spel/helling_beeld.cpp`, `spel/scouts_aan_wal.cpp` (wie er niet helpt); de reservevlet en de klussers in `spel/loods.h`, `spel/vlet_loods.cpp`, ruilen van boot in `spel/tweede_boot.cpp`
- `helling/thuis.cpp`: wat de scouts aan wal doen als niemand roept; `helling/lijn_aan.cpp`: een scout die je lijn aanpakt; `spel/test_walscouts.cpp`: de test van allebei, los met `test_spel <map> <metingen> walscouts`
- `spel/test_helling.cpp`: de test, een hele rit van het water naar de loods en terug, met de metingen van `gereedschap/meet_helling.gd`; los te draaien met `test_spel <map> <metingen> helling`

## Aan wal: `zeilkern/wal/`

- `loopkaart.h`, `loopkaart.cpp`, `loper.h`, `loper.cpp`, `lijf.h`, `lijf.cpp`, `lijf_greep.cpp` (handen op het touw), `lijf_zit.cpp` (zitten in een boot), `lijf_verzet.cpp` (van zijn plek komen), `lijf_reken.h` (rekenen met botten), `gebaren.h`, `gebaren.cpp` (opnames van echte mensen), `gewoonte.cpp` (wat iemand uit zichzelf doet), `stappen.h`, `stappen.cpp`
- `dek.h`: wat de schipper van een schip moet weten; `schipdek.h`, `schipdek.cpp`: wat voor elk dek gelijk is; `scheepsdek.h`, `scheepsdek.cpp`: het dek en de kajuit van de Thor; `avontuurdek.h`, `avontuurdek.cpp`: dat van de Avontuur, met `avontuurvorm.h` (gemaakt door `maak_avontuur.py`)
- `groei.h`, `groei.cpp`: welke planten er rond de camera staan; `test_groei.cpp` telt ze en tekent een kaartje
- `test_wal.cpp`: legt `plekken.json` (4000 plekken uit Godot) naast de loopkaart en loopt een rondje; draait mee in `spel/test_spel.cpp`

## Berekening: `zeilkern/bron/`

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

## Gereedschap: `gereedschap/`

- `avontuur_maat.py`: brengt de Avontuur na `export.gd`, `vlaggen.py` en `rompmeten.py` op zijn echte maat (23,47 x 3,89 m)
- `avontuur_mast.py`: snijdt daarna mast, want en kachelpijp van de Avontuur los, zodat ze plat kunnen onder een lage brug
- `avontuur/`: maakt na `avontuur_mast.py` het echte model van de Avontuur, naar Victors 3D-scan (daarna `avontuur/onderwater.py`, `zijvlak.py`, `rompmeten.py` en `rompatlas.py` opnieuw)
  - `maak_avontuur.py` schrijft alle `Bron/avontuur_*.glb`, plekken, bolders en `zeilkern/wal/avontuurvorm.h`; `romp.py`, `opbouw.py`, `stuurhut.py`, `dekspullen.py`, `losse_delen.py` maken de delen; `vormen.py` platen, buizen en letters; `stoffen.py` kleuren
  - `meten.py`: mat de huid eenmalig uit de scan (`vorm.json`, met de stand in `stand.json`); `binnen.npz` is het binnenwerk van de stuurhut uit het vorige model
- `export.gd`: modellen uit Godot halen, met `export/basis.gd` (materialen, glb schrijven), `export/onderdeel.gd` (een model met zijn materialen), `export/vlet.gd`, `export/stootwillen.gd`, `export/stuurman.gd`, `export/te_voet.gd`, `export/loods.gd`, `export/lopen.gd`, `export/motorboten.gd` en `export/avontuur.gd` (met een scherm: xvfb-run), `export/stad.gd`, `export/haven.gd`, `export/natuur.gd`, `export/groei.gd`, `export/sier.gd`, `export/gebied_vaart.gd`, `export/bootjes.gd`, `export/water.gd`, `export/les.gd`, `export/route.gd`, `export/route_sluis.gd`
- `export_schouw.gd`: de lelieschouw, met `export/schouw.gd`; een eigen begin omdat de bemanning er anders zit (ook met een scherm)
- `export_route.gd`: `Bron/route.json`, `Bron/route.bin` en met `meet_route.gd` de metingen voor `test_route.cpp`
- `gd2cpp.py`: GDScript naar C++, met `gd2cpp_delen/woorden.py` (welke klassen, welke namen), `gd2cpp_delen/pleisters.py` `gd2cpp_delen/pleister_oorzaak.py`, `gd2cpp_delen/pleister_motorboten.py` en `gd2cpp_delen/pleister_rib.py` (wat bewust anders is), `gd2cpp_delen/lezen.py`, `gd2cpp_delen/typen.py`, `gd2cpp_delen/zin.py`, `gd2cpp_delen/vertaler.py`, `gd2cpp_delen/klasse.py`
- `proef_mens.py`: in Unreal proberen of de mens met skelet inleest
- `mensen/maak_mens.py`, `mensen/aan_boord.py` en `mensen/opnames.py`: het model van iedereen, hoe ze in elke boot zitten en hoe ze bewegen, met `mensen/lijfmodel.py` (Joe inlezen, gewrichten) en `mensen/haarkleur.py` (haar en wenkbrauwen in elke kleur)
- `laadfilm.sh`: beelden van `-laadfilm` omzetten naar de video van het laadscherm
- `tweezijdig.py`: dunne delen van een model ook een achterkant geven, na een nieuwe export van de boten of de parasols
- `meters_svg.cpp`, `lessen_svg.cpp`, `pad_svg.cpp`, `uitleg_svg.cpp`, `instel_svg.cpp`, `vlet_svg.cpp`, `ponton_svg.cpp`, `bedien_svg.cpp`, met `svg.h`: de meters, de schermen van de lessen, het actiewiel, de uitleg over het zeilen, de instellingen, Mijn Vlet, het oefenen bij de pontons en het sturen met de muis bekijken zonder Unreal
- `bouw_svg.cpp`: de schermen van zelf een parkoers maken bekijken zonder Unreal
- `plaskaart.py`: de kaart van de plas onder een eigen parkoers, naar `Bron/menu/plaskaart.png`
- `meet_ontwerp.gd`: hetzelfde parkoers in de editor van Godot, voor `test_bouwen.cpp`
- `rompmeten.py`: meet de romp van de RIB en de Avontuur uit hun model, na `meet_motorboten.gd` draaien
- `jeugd/`: `maak_jeugd.py` zet het jeugdbestuursbootje (`bron.glb`, Victors model) in het spel; na `export.gd`, `meet_motorboten.gd` of `thor.py` draaien, en daarna `rompatlas.py`
- `rompatlas.py`: de breedte van elke romp in een plaatje, na `export.gd` of `meet_motorboten.gd` draaien
- `paspoort_svg.cpp`: het paspoort van je vlet bekijken zonder Unreal
- `letterbreedte.py`: hoe breed elke letter is, voor `letterbreedte.h`
- `menuplaatjes.gd`: plaatjes van het startmenu naar `Bron/menu/`
- `meetvaarten.gd`, `meetspel.gd`, `meetboten.gd`, `meet_rib.gd`, `meet_motorboten.gd` met `meet_avontuur.gd`, `meet_namen.gd`: metingen in Godot voor de tests
- `naamplaat.gd`: de strook van de boeg en de letters naar `Bron/naamplaat.bin`, voor `eigen/naam_plaat.h`
- `zeildoek.py`: het doek van alle zeilen, met het nummer van elke boot uit `boten/vloot.h`, na `export.gd` draaien; ook de losse cijfers naar `Bron/cijfers.bin`, voor je eigen nummer
- `vlaggen.py`: haalt de stilstaande vlaggen uit de modellen en maakt de plaatjes van de vlaggen, na `export.gd` draaien
- `stella_maris.py`: eigen vakken voor dolboord en stootrand van de afgemeerde vlet, en de naam van Stella Maris; na `vlaggen.py` draaien
- `stella_schepen.py`: dezelfde kleuren op de sleper en de kajuitboot van Stella Maris, na `stella_maris.py` draaien
- `jachten/`: de boten in de jachthavens, elk anders; `maak_jachten.py` na `stella_schepen.py` draaien (kiest per boot model en kleuren, op de plek van de boot van Godot), `motorboten.py` en `zeilboten.py` (de soorten), `uitrusting.py` (reling, tuig, tent), `vormen.py` (romp en opbouw), `kleuren.py` (het palet); `maak_sloepen.py` voor de sloepen die langsvaren; daarna `maak_wal.py` voor de boten op de kant, met `onderstel.py` (kiel, schroef, stempels, trailers)
- `jachten/stella_kajuit.py`: de kajuitboot van Stella Maris opnieuw, met banken, helmstok en grootschoot; na `maak_jachten.py` draaien
- `baldur.py`: haalt de kimplaten van de Baldur, maakt zijn motorkap bruin met 25 achterop en zet de vlaggenstok op de beting; ook na een export draaien
- `thor.py`: maakt van de houten stootrand van de Thor een touw, en de plaatjes van de antislipverf; ook na een export draaien
- `schoot.py`: haalt de vaste bochten touw uit de romp van de vlet; ook na een export draaien
- `spullen.py`: legt een landvast en een puts in de kuip van de vlet en de schouw, en de tweede riem in de schouw; na `schoot.py` draaien
- `vallen.py`: belegt de vallen op de kikkers aan de mast van de vlet en de schouw, en geeft de afgemeerde vletten hun stagen, vallen, schoot, riemen, puts en landvast; na `spullen.py` draaien
- `dol.py`: maakt de losse dol van de vlet (`vlet_dol.glb`), die alleen in het boord staat als er geroeid wordt
- `bindsels.py`: de lijn door de ogen van het grootzeil, om mast en giek
- `doekrand.py`: het model van een fokkenleuver, en de marllijn strak om de gaffel; daarna draaien
- `bootfoto.py`: foto's van hout en weefsel voor de boten naar `Bron/boot/`, van polyhaven.com (CC0)

## De zwaan: `gereedschap/zwaan/`

- `white-swan.glb`: het model zoals opgehaald, "White Swan" van mint.gg (CC0)
- `maak_zwaan.py`: brengt hem op ware grootte (0,99 m lang), zet botten in de hals en schrijft `Bron/zwaan.glb`, `zwaan_kleur.jpg`, `zwaan_relief.jpg` en `zeilkern/spel/zwaan_botten.h`
- `kijk_zwaan.py`: plaatje van alle houdingen, zonder Unreal; ook van de eend, gans en reiger

## De andere vogels: `gereedschap/vogels/`

- `mallard-duck.glb`, `canada-goose.glb`, `grey-heron.glb`: de modellen zoals opgehaald, van mint.gg (CC0)
- `maak_vogels.py`: brengt ze op ware grootte, zet botten in hun hals en schrijft `Bron/eend.glb`, `gans.glb`, `reiger.glb` met hun plaatjes, en `zeilkern/spel/vogel_botten.h`
- `verenkleed.py`: het bruine verenkleed van het vrouwtje van de eend, `Bron/eend_vrouw_kleur.jpg`; draai het na `maak_vogels.py`

## De echte grond van de plas: `gereedschap/grond/`

Uit open kaarten: gemeentekaart (BGT), hoogtes (AHN) en luchtfoto. Eerst `tools/omgeving/haal.py ahn foto bgt`, met `OMGEVING_CACHE=<map>` voor alles hieronder.

- `maak_ondergrond.py`: `Bron/ondergrond.glb`, met `vlakken.py` (kaart naar materialen), `hoogte.py` (hoogte van land en bodem), `snijden.py` (vlakken in driehoeken), `glb.py` (modellen lezen en schrijven)
- `sluis.py`: haalt de grond uit de kolk van de twee sluizen en onder de beschoeiing vandaan, zet bomen achter de kade, en haalt het effen sluishuis en de oude kades weg; draaien na `maak_ondergrond.py`, na de export van de route of de stad, en na `sluis/maak_sluis.py`
- `masker.py`: `Bron/ondergrond_masker.png` en `Bron/ondergrond_tint.png`
- `texturen.py`: `Bron/ondergrond/*.jpg`, van polyhaven.com (CC0)
- `haven_nat.py`: legt in `ondergrond.glb` de grond voor de kade van Maasgroep 18 en in het haventje met de helling onder water; na `maak_ondergrond.py`
- `oeverrand.py`: de lijnen waar een houten rand hoort; gebruikt door `beschoeiing.py` en `waterkant.py`
- `oever_ver.py`: `Bron/oever_ver.json` en `Bron/harderhaven/oever_ver.json`; na `export.gd`
- `waterkant.py`: `Bron/waterkant.json` en `waterkant_gras.glb`, en de losse boom op de landtong in `scene.json`; na `gras.py`, en opnieuw na `export.gd`
- `waterkant_harderhaven.py`: hoog gras, riet en bloemen op de oevers daar; draai het na `groen_buiten.py` en daarna `oever_ver.py`
- `groen_harderhaven.py`: struiken erbij in `harderhaven/struiken.json`, na `groen_buiten.py` en voor `waterkant_harderhaven.py`; met `kaart` erachter haalt het de hoogtemeting opnieuw op (`GROEN_CACHE`)
- `wal_harderhaven.py`: muren van Harderhaven en het water ervoor. Na een wijziging `kaartgrond.py`, `groen_buiten.py`, `groen_harderhaven.py`, `waterkant_harderhaven.py`, `oever_ver.py`, `beschoeiing.py` en `harderhaven_ver.py` draaien
- `ligplaatsen.py`: waar woonboten liggen (BAG) en hoe groot ze zijn (AHN); hoort bij `woonboten.py`
- `woonboten.py`: `Bron/route_woonboten.glb`, `Bron/sier_woonboten.bin` en de woonboten in "obstakels" van `scene.json`; opnieuw na `export.gd`
- `gevelkleur.py`: gebouwen langs de vaarroute die op de luchtfoto een andere kleur hebben; na `gevels.py`, voor `route_ramen.py`
- `route_ramen.py`: `Bron/sier_route.bin` en ramen in grote blinde muren van `route_<n>.glb`; na `gevelkleur.py`, voor `achterland.py`
- `ruiten.py`: zet op de ruiten van `Bron/sier_*.glb` waar je bent en hoe groot de ruit is; na `export.gd`
- `wilde_oever.py`: gras, bloemen, riet en struiken op stukken oever van de plas die kaal bleven, zoals kleine eilandjes in het park; na `waterkant.py` en `beschoeiing.py`, voor `plint.py` en `nalopen.py`
- `plint.py`: trekt de muren van huizen die boven de grond zweven door tot in de grond, op beide kaarten; na `gevels.py`, `route_ramen.py` en alles wat grond maakt, vlak voor `nalopen.py`
- `nalopen.py`: haalt fouten eruit in alles wat op de grond staat (zwevende bomen, bomen in een vijver of door een brug, lantaarns onder een brug), op beide kaarten; als allerlaatste draaien, na alles wat grond, planten of straatspullen maakt
- `bomen_droog.py`: bomen langs de vaarroute die met hun stam in het water stonden, in `scene.json`; na `export.gd` en `sluis.py`
- `boomstammen.py`: `Bron/boomstammen.json` en obstakels in `scene.json`; na `struiken.py`, `bos.py` en `waterkant.py`, daarna `beschoeiing.py`, `strand.py` en `masker.py`
- `zwemlijn.py`: `Bron/zwemlijn.json`, `straat_zwembal.glb` en `straat_ankerbal.glb`; hangt nergens van af
- `strand.py`: laat in `Bron/ondergrond.glb` het strand en de eilanden het water in lopen; na `maak_ondergrond.py`, `haven_nat.py` en een nieuwe loopkaart
- `beschoeiing.py`: `Bron/beschoeiing.json` en `beschoeiing_<nr>.glb`, losse planken, palen en dekplank; opnieuw na een export van `stad_*.glb`
- `straat_harderhaven.py`: `Bron/harderhaven/straat.json`: lantaarns, banken, bakken en borden in Harderhaven
- `straat_route.py`: `Bron/straat_route.json`, straatspullen langs de vaarroute tot en met de Coolhaven
- `struiken.py`: `Bron/struiken.json`
- `straat.py`: `Bron/straat.json`, plekken uit de gemeentekaart en OpenStreetMap; `straat_vormen.py`: `Bron/straat_<soort>.glb`; `terras.py`: parasols en picknicktafels in `Bron/terras.json` in plaats van planken in `sier.bin` (na `export.gd`)
- `bos.py`: `Bron/bos.json`, bomen en struiken verder dan 90 m van het water die je vanaf de plas ziet
- `soortkaart.py`: wat er op de grond ligt langs de vaarroute en in Harderhaven (`Gebied`), voor de drie hieronder; na `export.gd` opnieuw draaien
- `kaartgrond.py`: `Bron/kaartgrond/`, de kaarten voor het materiaal; `groen_buiten.py`: gras en struiken daar; `route_rand.py`: `Bron/route_rand.glb`, het land tot aan de beschoeiing
- `gras.py`: `Bron/graskaart.bin` en `Bron/groei_weide.glb` en `groei_kort*.glb` (gemaaid, drie soorten) en `groei_gazon.glb` (vlak om je heen; na `export.gd` opnieuw draaien), het gras tot 260 m van de camera; draai `masker.py` na `struiken.py` en `bos.py`
- `achterland_ophalen.py`: haalt hoogtes (AHN) en huizen (BGT) tot 1 km van de vaarroute op; `achterland.py`: `Bron/bos_route.json` en `route_ver.glb` (na `export.gd` opnieuw draaien), met `achterhuizen.py` ook `Bron/route_huizen_*.glb`; na `gevels.py` draaien
- `../meubels/boomstam.py`: `Bron/boomstam_<nr>.glb`, een ingescande stam van Poly Haven (CC0)
- `../meubels/polyhaven.py`: `Bron/straat_bank.glb` en `straat_picknick.glb` van Poly Haven (CC0)
- `harderhaven_ver.py`: bomen en land over het Veluwemeer tot 7 km (AHN, BGT); haalt zijn gegevens zelf op. Na `export.gd` en `groen_buiten.py` opnieuw draaien, met `PLEK=harderhaven`
- `molens.py`: haalt de wieken uit `Bron/stad_zo.glb` en maakt `Bron/wieken_ster.glb`, `wieken_lelie.glb` en `wieken.json`. Na `export.gd` en `gevels.py` opnieuw draaien
- `route_grond.py`: de grond in `Bron/route_<n>.glb` opnieuw, met de oever op de goede plek; na `export.gd` en `gevels.py`, daarna `route_rand.py`, `groen_buiten.py` en `achterland.py`; `oeverlijn.py`: waar de kademuren en de beschoeiing precies staan, gebruikt door `soortkaart.py`
- `groene_oever.py`: haalt de stenen kade uit `Bron/route_<n>.glb` waar gras of plantsoen ligt; na `gevels.py`, daarna `route_grond.py`, `route_rand.py`, `groen_buiten.py`, `groen_gemeten.py`, `waterkant.py`, `beschoeiing.py`, `waterkant_route.py` en `straat_route.py`
- `hekken.py`: `Bron/route_hekken.glb` uit de gemeentekaart, met `ACHTERLAND_CACHE`; na `route_grond.py`
- `parkeren.py`: `Bron/autos.json`, met `ACHTERLAND_CACHE`; na `route_grond.py`
- `bloemen.py`: `Bron/groei_paars.glb`, `groei_wit.glb` en `groei_geel.glb`; opnieuw draaien na `export.gd`
- `riet.py`: `Bron/groei_riet.glb`; opnieuw draaien na `export.gd`, die er een grovere pol neerzet
- `luchtfoto.py`: haalt de luchtfoto langs de vaarroute op; `groen_gemeten.py`: struiken erbij in `struiken_route.json`, na `groen_buiten.py`; `waterkant_route.py`: hoge halmen in `waterkant.json`, na `waterkant.py`. Alle drie met `ACHTERLAND_CACHE`
- `bruggen.py`: `Bron/route_bruggen.glb`, uit `data/route/route.json`
- `gevels.py`: voegt de gevels in `Bron/stad_*.glb`, `route_*.glb` en `harderhaven/stad_*.glb` samen tot één materiaal, met in de uv's welk raam waar zit; na `export.gd`, `stad_dubbel.py` en `maak_steigers.py` draaien, nog een keer draaien kan geen kwaad
- `stad_dubbel.py`: haalt uit `Bron/stad_*.glb` wat ook in `straat.json` staat; na `export.gd` en na `straat.py` draaien
- `buiten.py`: `Bron/grond_ver.glb`, het deel van `grond.glb` buiten de kaart; na `export.gd` draaien

## De lucht: `gereedschap/lucht/`

- `wolkenkaart.py`: maakt `Bron/wolken/kaart.png` en `korrel.png`, waar de wolken uit groeien
- `proefbeeld.py`: tekent de wolken met de code uit `plas/wolken.py` in een browser zonder venster, om ze te bekijken zonder Unreal

## De botenloods en de helling: `gereedschap/loods/`

- `maak_loods.py`: draai dit na elke export van de haven, na `steigers/maak_steigers.py`. Haalt de oude loods en helling uit `Bron/haven_0..2.glb` en maakt `haven_loods.glb`, `haven_loods_glas.glb`, `loods_deur_l/r.glb`, `loods_kar.glb`, `loods_wiel.glb` en `loods_bok.glb`; na de export van `loods.gd` ook, want die zet de oude kar en deuren terug
- `binnenkant.py`, `inboedel.py`, `buitenkant.py`: de onderdelen, in de maten van `scripts/world/botenloods.gd`; `bouwer.py`: de bouwstenen en de verf (`Bron/loods_verf.json`), bovenop `sluis/bouw.py`
- `platen.py`: `Bron/loods_beeld.jpg` met de foto's uit `fotos/` (beelden uit het spel), het schoolbord en de bordjes
- `spullen.py`: `Bron/haven_loods_spullen.glb` van modellen van Poly Haven (CC0): bench_vice_01, metal_toolbox, hand_plane_no4, Drill_01, handsaw_wood, cross_pein_hammer, plastic_broom, rubber_boots, life_jacket, lifebuoy, plastic_crate_02, metal_jerrycan_green, wall_clock
- `proefbeeld.py`: beelden van de loods met Blender, zonder Unreal

## De sluizen: `gereedschap/sluis/`

Alles van de twee sluizen, naar foto's van Victor. Draai `maak_sluis.py` en daarna `grond/sluis.py` als je iets verandert; samen een kwart minuut.

- `maat.py`: plek, maten en waterstanden; `bouw.py`: balken, buizen en platen, en de effen kleuren (`STOF`)
- `deuren.py`: `Bron/sluis_deur_<nr>.glb` en `Bron/sluis_schuif_<nr>.glb`; `kolk.py`: `Bron/sluis_kolk_<nr>.glb`; deze zet de C++-code neer
- `kade.py`, `bergkade.py` (alleen de Bergsluis, naar de luchtfoto), `huis.py`, `huisjes.py`: `Bron/route_kade_<nr>.glb`; `brug.py`: `Bron/route_sluis.glb`, de Langepadbrug en de beschoeiing langs de vaargeul
- `muurgroen.py`: varens en gras in de voegen van de kolkmuren, in `Bron/sluisgroen.json`; draaien na `maak_sluis.py`
- `letters.py`: tekst als vlakjes, voor de borden bij het Kralingseverlaat (`brug.py`, `huisjes.py`)
- `tuin.py`: terras, vlonder, schuur en oprit van het sluishuis, en het prieel naast de Langepadbrug; `kade.py` en `brug.py` gebruiken dit
- `grondkaart.py`: gras tot onder de kade van de Bergsluis in `Bron/kaartgrond/`; draai dit na `grond/kaartgrond.py`
- `treurwilg.mjs`, `treurwilg.py`: de twee grote wilgen naast het Kralingseverlaat (model uit TreeGen Studio, MIT), in `Bron/scene.json`; draaien na elke nieuwe `scene.json`
- `heesters.py`: struiken naast de sluizen, in `Bron/struiken_route.json`; draaien na `groen_buiten.py` en `groen_gemeten.py`
- `maat.py`: alle maten van de sluizen; `opmaat.py`: zet de sluizen in `route.json` en `scene.json` op hun echte maat, met de wachtsteiger tegen de oever; `vaargeul.py`: maakt de vaarlijn door het Kralingseverlaat diep genoeg. Alle drie draaien mee in `maak_sluis.py`
- `voorhaven.py`: het water voor en achter de Bergsluis, in `Bron/route_kade_1.glb`; zet ook de wachtplaatsen en de geleiding in `obstakels` van `Bron/scene.json`, dus na een nieuwe export van de haven `maak_sluis.py` draaien
- `lopen.py`: lopen bij de sluizen in `Bron/loopkaart.bin`: huisjes, hekken en palen als muur, en vakjes voor heel de omgeving van de Bergsluis, die buiten het raster ligt; draaien na `maak_sluis.py`, na nieuwe grond en na een nieuwe loopkaart (`delen=lopen`, `steigers/`); `sluisraster.py`: hoe hoog modellen liggen, van bovenaf
- `Python/plas/sluis.py`: steen, hout en dakpannen in Unreal

## De steigers: `gereedschap/steigers/`

Draai `maak_steigers.py` opnieuw na `export.gd` met haven, stad, lopen of les: die export zet de oude steigers terug. Het duurt een kwart minuut en kan vaker achter elkaar.

- `maak_steigers.py`: `Bron/steigers.glb` van beide kaarten, `Bron/les_dek.glb` en `Bron/les_paal.glb`, en past `scene.json`, `loopkaart.bin`, `haven*.glb` en `stad_*.glb` aan
- `bronnen.py`: waar elke steiger ligt; `omtrek.json`: de omtrek uit de gemeentekaart (BGT, CC0), gehaald met `omtrek_ophalen.py`
- `recht.py`: zet steigers haaks op elkaar en trekt ingemeten randen recht; `planken.py`: planken, balken en palen
- `oud_weg.py`: haalt de oude steigers uit de modellen; `kaart.py`: botsen en lopen
- `Python/plas/steigers.py`: het hout in Unreal

## Het haventerrein: `gereedschap/haventerrein/`

De kade en de spullen op het terrein van Maasgroep 18 en Stella Maris, naar de luchtfoto's van PDOK. Draai `maak_haventerrein.py` opnieuw na `export.gd` met haven of lopen en na `maak_steigers.py`: de export zet de oude kade terug. Het duurt een paar tellen en kan vaker achter elkaar.

- `maak_haventerrein.py`: `Bron/haventerrein.glb` en `haventerrein.json` (tafels, banken, struiken), haalt de oude kade en hekken uit `haven_<nr>.glb` en zet muren in `loopkaart.bin` (met `sluis/lopen.py`)
- `terreinplek.py`: maten en assen van het terrein; `terreinkade.py`: kade en hekken; `terreinboten.py`: boten, kajaks en trailers; `terreinspullen.py`: de rest
- `terreingras.py`: waar de graspollen staan; verander je `VELD` in `Python/plas/haventerrein.py`, verander dan ook `veld` hier
- `Python/plas/haventerrein.py`: tegels, gras en het neerzetten in Unreal

## De zeilschool in Harderhaven: `gereedschap/zeilschool/`

Het terrein van de zeilschool en het tonnendepot ernaast, naar de luchtfoto's van PDOK van 2023 en 2026. Draai `maak_zeilschool.py` opnieuw na `export.gd` voor Harderhaven, en daarna `grond/groen_buiten.py`. Muren komen er alleen bij: verzet je iets, zet dan eerst `harderhaven/loopkaart.bin` terug.

- `maak_zeilschool.py`: `Bron/harderhaven/zeilschool.glb` en `zeilschool.json` (tafels, banken, hagen), haalt oude hagen, tafels en losse eenden uit `haven.glb`, zet muren in `loopkaart.bin` en gazon in `groeikaart.bin`
- `schoolgrond.py`: waar gras en klinkers liggen; `grond/soortkaart.py` gebruikt dit. Na een wijziging ook `grond/kaartgrond.py` en `grond/groen_buiten.py` draaien
- `schoolplek.py`: neerzetten op de hoogte van de grond, met de vormen uit `gereedschap/haventerrein/`
- `schoolspullen.py`: boten, hek, afdak, reddingsboeien
- `schooltonnen.py`: de rijen tonnen van Rijkswaterstaat

## Overig

- `OVERSTAP.md`: plan, stand en leerpunten
- `gereedschap/voeg_scene.py`: lost een samenvoegconflict in `Bron/scene.json` op, per waarde.
- `gereedschap/namen_controle.py`: zoekt namen in de C++ die een lid van `AVletPawn` verbergen, want daar bouwt Unreal niet mee.
- `controle.sh`: controleert deze index en de lengte van de bestanden, met `gereedschap/index_controle.py` (staat elke functie uit de tabel echt in dat bestand) en `gereedschap/glb_controle.py`, `gereedschap/anders_controle.py` (bestaat elk onderdeel uit `ANDERS`)
- `LelievletUnreal/Bron/`: gemaakte modellen, `scene.json` en `vlet.json`; `harderhaven/` is wat daar anders is; niet lezen, wel groot
- `LelievletUnreal/LosseVersie/`: `.bat`-bestanden voor de losse versie
- `LelievletUnreal/Config/`: instellingen van het project

## Installeren en bijwerken: `installatie/`

- `LEESMIJ.md`: hoe het werkt, maken, uitbrengen, de Mac
- `starter/starter.cpp`: `Lelievlet.exe`; `venster.h`, `venster.cpp`: zijn venster; `plek.h`, `plek.cpp`: snelkoppelingen en Geïnstalleerde apps; `web.h`, `web.cpp`: downloaden
- `starter/bijwerken.h`, `bijwerken.cpp`: een versie klaarzetten en plaatsen; `lijst.h`, `lijst.cpp`: de lijst met bestanden en stukken; `som.h`, `som.cpp`: SHA-256
- `starter/pakken.cpp`: een losse versie in stukken knippen; `starter/bouwen.sh`: starter en pakker bouwen op Linux
- `starter/test_bijwerken.cpp`, `test.sh`: test zonder Windows
- `test_gegevens.sh` met `zet_gegevens_klaar.py` en `test_gegevens.cpp`: zit alles wat het spel zelf leest in de losse versie
- `mee/`: `LEESMIJ.txt` (uitleg voor spelers) en `BRONNEN.txt` (makers en licenties), gaan met het spel mee; `downloadpagina.md`, de tekst op GitHub
- `windows/`: `installatie_maken.bat`, `uitbrengen.bat` (online zetten), `server_pakken.ps1` (de server die zichzelf op stam bijwerkt), `starter_bouwen.bat`, en de proef `proef.ps1` met `proefserver.py`; `naam_weg.ps1` haalt de gebruikersnaam van de pc uit het programma; `proef_download.ps1` installeert wat er echt online staat
- `mac/`: `installatie_maken.sh` en de proef `proef.sh`
