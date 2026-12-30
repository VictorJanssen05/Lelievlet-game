# Waar staat wat?

Begin hier. Zoek het onderwerp op en open alleen dat bestand. `sh unreal/controle.sh` kijkt of elk bestand hier of in `BESTANDEN.md` staat en kort genoeg is.

## Wil je dit veranderen, kijk dan hier

| Onderwerp | Bestand | Functie |
|---|---|---|
| Toetsen en muis | `Source/VletInvoer.cpp` | `LeesInvoer`, `LeesKijken` |
| Welke knop van de controller wat doet, wanneer hij trilt | `spel/pad.cpp` | `varen`, `motorboot`, `lopen`, `tril` |
| Wat er in het actiewiel zit (L3 vasthouden) | `spel/wiel_bladen.cpp` | `zeilen`, `trimmen`, `uitleg`, `rib`, `lopen`, `varen` |
| Het actiewiel met toetsenbord en muis (Tab vasthouden) | `spel/wiel_muis.cpp`, muis uitlezen in `Source/VletPad.cpp` | `met_toets`, `LeesWielMuis` |
| Plaatjes in het actiewiel | `spel/wiel_iconen.cpp` | `wiel_icoon`, `heeft_icoon` |
| Hoe het actiewiel en de knoppenkaart eruitzien | `spel/wiel_beeld.cpp` | `teken_wiel`, `teken_kaart` |
| Namen van de knoppen op Xbox, PlayStation en Nintendo | `spel/pad_namen.cpp` | `zet_pad_soort`, `pad_naam`, `pad_tekst` |
| PlayStation- en Switch-controllers, die Unreal zelf niet kent | `spel/pad_ander.cpp` (indeling van de berichten), `spel/pad_lezer.cpp` (Windows), `Source/VletAnderPad.cpp` (doorgeven aan Unreal) | `lees_pad_bericht`, `volg`, `zoek_pad`, `Beeld` |
| Controller uitlezen, trillen, losgekoppeld, foto's (`-padfoto`) | `Source/VletPad.cpp` | `LeesPad`, `MaakPadBeeld`, `PadAanUit`, `PadFotos` |
| Wind draaien, meer of minder wind | `spel/vlet_bestuur.cpp` | `kies_wind`, `gewone_wind` |
| Wat een toets met de boot doet | `spel/vlet_bestuur.cpp` | `bestuur` |
| Uitleg over het zeilen: wat er aan en uit kan | `spel/uitleg.h` | `Toon`, `Merk`, `Meting` |
| Krachtpijlen (toets X) en zeilpunten (K) | `spel/vlet_uitleg.cpp` | `maak_pijlen`, `maak_punten`, `wissel_uitleg` |
| Druk op het zeil (P), wolletjes, luchtstroom (O) | `spel/vlet_lucht.cpp` | `maak_druk`, `maak_wol`, `naast_doek`, `maak_stroom` |
| Welke meetgegevens er zijn | `spel/vlet_meting.cpp` | `maak_meting` |
| Hoe meetgegevens (T) en grafieken (G) eruitzien | `spel/meetpaneel.cpp` | `lijst`, `polair`, `zeildruk`, `stabiel` |
| Hoe pijlen, punten en stroomlijnen eruitzien | `spel/uitleg_beeld.cpp` | `uitlegbeeld`, `drukkleuren` |
| Uitleg in Unreal: camera, wolletjes en zeilkleur, foto's (`-uitlegfoto`) | `Source/VletUitleg.cpp` | `UitlegBeeld`, `TekenWol`, `KleurZeilen`, `UitlegFotos` |
| Met hoeveel scouts je vaart (toets B) | `spel/vlet_bestuur.cpp`, modellen uit `gereedschap/export/vlet.gd` | `scouts` |
| Camerastanden | `Source/VletCamera.cpp` | `ZetCamera` |
| Welke kaarten en startplekken er zijn | `spel/gebied.h` | `GEBIEDEN`, `STARTPLEKKEN`, `gebied_pad` |
| Naar de andere kaart (Harderhaven) gaan | `Source/VletGebied.cpp` | `Reis`, `KiesPlek`, `LeesGebied` |
| Tijd van de dag, zon, maan en belichting | `Source/VletDag.cpp` | `Dagdelen`, `ZetDag`, `ZonBreed`, `SchaduwContrast`, `LichtContrast` |
| Waar de zon op elk uur staat, en hoeveel wolken er bij welke wind horen | `spel/hemel.cpp` | `zonstand`, `wolkkleur`, `luchtkleur`, `wolkendek`, `drijf` |
| Lantaarns die 's avonds echt licht geven op pad en water | `Source/VletLantaarns.cpp` | `MaakLantaarns`, `KiesLantaarns`, `TekenLantaarns` |
| Wolken: materiaal, schaduw op het water, drijven met de wind | `Python/plas/wolken.py`, `Source/VletWolken.cpp` | `CODE`, `LICHT`, `SCHADUW`; `TekenWolken` |
| Gras, riet en blad waaien met de echte wind mee, met vlagen | `Python/plas/materialen.py`, `Source/VletWaaien.cpp`, `spel/hemel.cpp` | `VLAAG`, `windknoop`; `MaakPlantenwind`; `waai` |
| Wolken: de kaart waar ze uit groeien, en proefbeelden zonder Unreal | `gereedschap/lucht/wolkenkaart.py`, `gereedschap/lucht/proefbeeld.py` | |
| Wat je in het startmenu kiest, onthouden, pauze | `Source/VletKeuzes.cpp` | `MaakKeuzes`, `ZetKeuze`, `OpenMenu` |
| Tekst naast Zeillessen en Parkoersen ("Begin hier", hoeveel er gehaald is) | `spel/oefenweg.cpp`, in beeld `Source/VletMenu.cpp` | `lessen_stand`, `banen_stand`, `Stand` |
| Hoe het startmenu eruitziet en bedient | `Source/VletMenu.cpp` | `Construct`, `OnKeyDown` |
| Beeldkwaliteit Snel, Gewoon, Mooi en de eerste keuze bij de eerste start | `Source/VletBeeldstand.cpp` | `ZetBeeld`, `PassendBeeld` |
| Snelheid tijdens gewoon spelen bijhouden (`Saved/snelheid.txt`) | `Source/VletSnelheid.cpp`, `Source/VletTeller.h` | `VolgSnelheid`, `FTeller` |
| Meters in beeld | `spel/meterbeeld.cpp`, `spel/windroos.cpp` | `meterbeeld`, `snelheid`, `windroos`, `streken` |
| Meters en lessen in beeld zetten, letters | `Source/VletMeters.cpp`, `Laadscherm/VletLetter.cpp` | `OnPaint`, `VletLetter` |
| Waar giek, roer, lijnen en bemanning staan | `spel/vlet_beeld.cpp` | `maak`, `maak_lijn` |
| Vorm van het getekende zeildoek: rond achterlijk, fok langs de mast | `spel/vlet_doek.cpp` | `maak_zeil`, `langs_mast`, `verfijn` |
| Rolrif: het doek om de giek, het stuk zeil erboven en de bindsels | `spel/vlet_rif.cpp`, tekenen in `Source/VletRif.cpp`, `gereedschap/bindsels.py` | `maak_rif`, `maak_rol`, `dikte`, `een_bindsel`, `TekenRif` |
| Gestreken zeilen opgedoekt, met zeilbandjes | `spel/opdoek.h`, `spel/vlet_opdoek.cpp` | `dicht`, `groot`, `fok`, `maak_banden` |
| Het fokkenpakketje: de gestreken fok tegen de voorstag | `spel/vlet_fokpak.cpp`, tekenen in `Source/VletFokpak.cpp` | `maak_fokpak`, `fokpak_stand`, `TekenFokpak` |
| Schoten van het blok door de hand naar de vloer | `spel/vlet_schoot.cpp`, tekenen in `Source/VletSchoot.cpp` | `maak_schoten`, `bocht`, `VLOER`, `TekenSchoten` |
| Vallen op de kikkers aan de mast, met een bos touw | `gereedschap/vallen.py` | `achtjes`, `bos`, `kikkers`; `haven` voor de afgemeerde vletten |
| Waar de zeilen vastzitten: gaffel, voorstag, leuvers, bindsels om mast en giek | `spel/doekrand.h`, `spel/vlet_doek.cpp`, `gereedschap/doekrand.py`, `gereedschap/bindsels.py` | `onder_gaffel`, `voorlijk`, `rijglijn`, `maak_leuvers`, `langs_stag`, `leuver`, `marllijn`, `om_de_mast`, `om_de_giek` |
| Wapperende vlaggen: beweging, waar ze hangen | `spel/vlaggen.cpp` | `begin`, `verder`, `teken` |
| Vlaggen tekenen | `Source/VletVlaggen.cpp`, `Python/plas/vlaggen.py` | `Volg`, `Maak`, `vlaggen` |
| Zwanen, eenden, ganzen en reigers: waar ze zijn, uitwijken, eten, poetsen, rusten | `spel/zwanen.cpp`, `spel/zwaan_plek.cpp`, `spel/zwaan_houding.cpp`, `spel/vlet_zwanen.cpp` | `zet_zwanen`, `plek_vrij`, `langs_vaarweg`, `kies`, `botten` |
| Hoeveel vogels per soort, hoe hard, hoe dicht bij elkaar, houdingen | `spel/vogel_soorten.cpp` | `van` |
| Zwanen en andere vogels tekenen, en foto's ervan (`-zwaanfoto`) | `Source/VletZwanen.cpp`, `Python/plas/zwanen.py` | `Volg`, `ZwaanFotos`, `ZwaanCamera`, `zwanen`, `vogel` |
| Model van de zwaan: maat, botten, hals | `gereedschap/zwaan/maak_zwaan.py`, `gereedschap/zwaan/kijk_zwaan.py` | `buis`, `BUIS_DIK` |
| Model van de eend, gans en reiger: maat, waterlijn, botten | `gereedschap/vogels/maak_vogels.py` | `SOORTEN`, `maak` |
| Verenkleed van het vrouwtje van de eend | `gereedschap/vogels/verenkleed.py`, `Python/plas/zwanen.py` | `veren`, `main`, `ander_kleed` |
| Vaantje op de mast: rimpelen, en hoe groot en hoe hoog | `Python/plas/vlaggen.py`, `gereedschap/vlaggen.py` | `vaandoek`, `vaantje`, `KLEINER`, `LAGER` |
| Kleuren en naam van de vletten van Stella Maris | `Python/plas/stella.py`, `gereedschap/stella_maris.py` | `stella_maris`, `stoffen`, `NAAM`, `randen` |
| Sleper en kajuitboot van Stella Maris | `gereedschap/stella_schepen.py`, `gereedschap/jachten/stella_kajuit.py`, `Python/plas/stella.py`, `Python/plas/haven.py` | `kajuitboot`, `sleper`, `schepen_plaat`, `jachtboten` |
| Foto's van zeilen, lak en vlaggen (`-bootfoto`) | `Source/VletBootfoto.cpp` | `BootFotos`, `VlagCamera` |
| Zeilen en vlaggen vegen uit of krijgen vlekken in de schaduw | `Source/VletDoek.cpp`, `Python/plas/zeildoek.py` | `ZetDoek`, `SchaduwDichtbij`, `doekbeweging` |
| Schaduwinstellingen naast elkaar proberen (`-bootfoto -schaduwproef`) | `Source/VletBootfoto.cpp` | `SchaduwProef` |
| Hoe de boot en de zeilen getekend worden | `Source/VletModellen.cpp` | `Teken`, `TekenZeil`, `TekenLijnen` |
| Stuurman die met de helmstok meebeweegt en van hand wisselt | `spel/stuurman.cpp` | `volg`, `OVERPAK` |
| Bemanning: rondkijken, ademen, tegen de helling in hangen, wie er zit | `spel/bemanning.cpp`, `Source/VletBemanning.cpp` | `Blik::volg`, `ga_verzitten`, `Bemanning::volg`, `TekenBemanning` |
| Overstag en gijpen: bemanning gaat naar de andere kant, bukt voor de giek, hangt uit in een vlaag | `spel/overstap.cpp`, wie waar langs gaat in `spel/bemanning.cpp` | `volg`, `ga`, `kijk_giek`, `zet_voeten`, `voorbij`; test `spel/test_overstap.cpp` |
| Schipper van een motorboot: handen aan het stuurwiel, de helmstok en de gashendel, opzij stappen, meeveren | `spel/rijder.cpp`, waar alles zit in `spel/schipper_beeld.cpp` | `HENDELS`, `pak_over`, `volg`, `zet_schipper`; test `spel/test_rijder.cpp` |
| In en uit een open boot stappen: opstaan, over het boord, gaan zitten, vanuit het water; waar je aan wal komt | `spel/overboord.cpp`, wanneer in `spel/overboord_beeld.cpp`, medespelers in `spel/samen_overstap.cpp`, de plek in `spel/vlet_wal.cpp` | `plan`, `voet_nu`, `begin_overboord`, `uitstap`; test `spel/test_overboord.cpp` |
| Handen aan helmstok en schoot tijdens het overstappen | `spel/overstap_handen.cpp` | `pak_stok`, `stuurhanden`, `fokhanden` |
| Gewicht zelf verplaatsen: de bemanning schuift opzij, of gaat een bank naar voren of achteren zitten; wie waar zit | `spel/zitplan.cpp`, wie eerst mag in `spel/bemanning_plaats.cpp`, wanneer in `spel/vlet_beeld.cpp` | `verdeel`, `plaats`, `opzij`, `mag_gaan`, `gewicht_nu`; test `spel/test_zitplaatsen.cpp` |
| Van bank naar bank lopen in de boot, over de banken heen en onder de giek door | `spel/verzitten.cpp` | `begin`, `voet_nu`, `volg` |
| Zeilen hijsen, strijken en reven: fokkenmaat bij de mast, hand over hand aan de val of aan de giek; de vallen langs de mast | `spel/overstap_hijs.cpp`, de lijnen in `spel/vlet_boot.cpp` | `kijk_zeil`, `ga_staan`, `trek_val`, `aan_giek`; test `spel/test_hijs.cpp`, `spel/test_reven.cpp` |
| Wrikken in beeld: de riem door het wrikgat, de stuurman die staat; ook bij andere boten | `spel/wrikker.cpp`, wanneer in `spel/wrik_beeld.cpp`; de riem uit de romp: `gereedschap/wrikriem.py` (na export.gd) | `volg`, `sta`, `teken_wrikken`, `wrik_ander`; test `spel/test_wrikken.cpp` |
| Roeien: twee man op de voorste doft, elk een riem; de krachten staan in `scripts/core/boat_physics.gd` (`ROEI_`) | `spel/roeier.cpp`, wanneer in `spel/roei_beeld.cpp`, de toetsen in `spel/vlet_roeien.cpp`; de dollen: `gereedschap/dol.py` | `Roeier::volg`, `teken_roeien`, `roei_ander`, `wissel_roeien`, `trek_riemen`; test `spel/test_roeien.cpp` |
| Een vuist om een touw of riem | `spel/vuist.cpp` | `draai_vuist` |
| Iemand die zit verplaatsen: heupen, voeten, handen, ellebogen | `wal/lijf_verzet.cpp`, rekenwerk in `wal/lijf_reken.h` | `verzet`, `werk_op`, `draai_mee`, `palm_in`, `Draai` |
| Mensen lichter tekenen op afstand | `Python/plas/mensen.py` | `LICHTER`, `maak_lichter` |
| Zittende houding laten leven zonder dat de handen loslaten | `wal/lijf_zit.cpp` | `zit`, `uit_zichzelf`, `blijf_erbij`, `tussen` |
| Houdingen van iedereen in de boten (json en bin inlezen) | `spel/aan_boord.cpp`, gemaakt met `gereedschap/mensen/aan_boord.py` | `lees`, `Zoeker` |
| Het model van iedereen (Joe), met skelet en plaatjes | `gereedschap/mensen/maak_mens.py`, `gereedschap/mensen/lijfmodel.py` | `bouw`, `gewichten`, `onder_shirt`, `plaatjes` |
| Elke haarkleur past: haar, geschilderd haar op de hoofdhuid en wenkbrauwen | `gereedschap/mensen/haarkleur.py`, `Python/plas/mensverf.py` | `gezicht`, `licht_haar`, `reliefplaat` |
| Natuurlijk bewegen: opnames van echte mensen inlezen en afspelen | `wal/gebaren.cpp`, gemaakt met `gereedschap/mensen/opnames.py` | `op`, `botten`, `KIES`; test `spel/test_gebaren.cpp` |
| Wat iemand uit zichzelf doet, en waarin mensen verschillen | `wal/gewoonte.cpp` | `word`, `kies`, `eigen`, `volg` |
| Welke kleren scouts aanhebben | `eigen/zeiler.cpp` | `iemand`, `tint` |
| Stoffen van mensen: huid, haar, kleren | `Python/plas/mensverf.py` | `verfstof`, `verf` |
| Uitstappen, instappen, wat de boot dan doet | `spel/vlet_wal.cpp` | `in_uit`, `uitstap`, `loop` |
| Van een varende boot springen, en een lege boot die uitvaart; test voor alles wat in elke boot en te voet moet kunnen | `spel/vlet_wal.cpp`, `spel/vlet_motorboot.cpp`; test `spel/test_altijd.cpp` | `spring_af`, `uit_motorboot_stappen`, `stap_motorboten` |
| Kijken door je eigen ogen, aan boord en te voet | `Source/VletCamera.cpp`, `Source/VletInvoer.cpp` | `ZetCamera`, `KijktOmhoog`, `KlemKijken` |
| Hoe snel je loopt, springen, zwemmen, muren | `wal/loper.cpp` | `stap`, `uit_rompen` |
| Hoogte van grond en steigers, waar muren staan | `wal/loopkaart.cpp` | `op`, `droog`, `muur` |
| Bewegingen van de schipper te voet | `wal/lijf.cpp` | `volg`, `gang`, `vorm` |
| Schipper aan wal tekenen, looptoetsen, foto's | `Source/VletLoper.cpp`, `Source/VletHuid.h` | `TekenLoper`, `LeesLopen`, `WalFotos` |
| Kleur, golven en spiegeling van het water | `Python/plas/water.py` | `water`, `water_code` |
| Licht water voor de stand Snel (`M_Water_Snel`) | `Python/plas/water_snel.py`, rimpels uit `gereedschap/water/rimpelkaart.py`, kiezen in `Source/VletWater.cpp` | `normaal_snel`, `ZetWaterStof` |
| Hoe hoog de golven zijn bij harde wind, en hoe hard het hooguit waait | `spel/plas.cpp`, `net/afspraken.h` | `golfwind`, `reken_golven`; `HARDSTE_WIND` |
| Het water bekijken zonder Unreal | `gereedschap/water/proefwater.py`, getallen uit `gereedschap/water/watergetallen.cpp` | `water_code`, `lees_water`, `glsl` |
| Getallen voor het water per beeld | `Source/VletWater.cpp`, `spel/vlet_water.cpp` | `TekenWater`, `golven`, `zet_wind` |
| Golf en glad spoor achter de boot | `spel/hekgolf.cpp` | `begin`, `blok`, `spoor` |
| Die golven vloeiend in beeld, ook in een bocht en van een tegenligger | `spel/hekbeeld.cpp`, `Source/VletWater.cpp` | `verder`, `af`, `plaat`, `deel`; `TekenHekgolf` |
| Het net van het water dat met de boot meeglijdt | `Python/plas/water.py`, `Source/VletWater.cpp`, `gereedschap/export/water.gd` | `MAAS`, `met_net`; `TekenWater` |
| Golven van andere boten in beeld, en de vlet en motorboten die erop deinen | `spel/golfburen.cpp`, `boten/motorboten.cpp` | `volg`, `til`, `golf_onder`, `kantel_mee` |
| Geen water in de boten: welke rompen, en het plaatje met hun breedte | `spel/rompen.cpp`, `Python/plas/water.py`, `gereedschap/rompatlas.py`, `gereedschap/rompmeten.py` | `erbij`, `klaar`, `romp_code`, `verhoog` |
| Geen water op de weg van het aquaduct | `Python/plas/water.py` | `droog_code` |
| Wit water achter een schroef: natuurkunde en kaart | `spel/schroefwater.cpp`, `spel/schroefkaart.cpp`, `Python/plas/schroef.py` | `straal`, `leg_lint`, `bellen_code` |
| Schuim en woelig spoor van zeilboten, en de boeggolf van motorboten | `spel/vlet_kielzog.cpp` | `volg_kielzog`, `volg_boeg`, `SPIEGEL`, `BOEG`, `BOEG_ZWAAR` |
| Spetters en windstrepen | `spel/spetters.cpp`, `Source/VletEffect.cpp` | `TekenEffecten`, `EffectFotos` |
| Soorten en kleuren van de boten in de jachthavens | `gereedschap/jachten/maak_jachten.py`, `gereedschap/jachten/kleuren.py`, `Python/plas/haven.py` | `keuze`, `KLEUREN`, `_deinend` |
| Boten op de kant: stempels, schragen, trailers, zwaardboten op de vlonder | `gereedschap/jachten/maak_wal.py`, `gereedschap/jachten/onderstel.py`, `Python/plas/haven.py` | `op_de_kant`, `zwaardboot`, `stempels`, `walboten` |
| Afgemeerde vletten deinen, jachthavenboten ook | `spel/deining.h`, `Python/plas/haven.py` | `Deining`, `jachtboten` |
| Vlagen op het water | `spel/vlet_water.cpp`, `Python/plas/water.py` | `reken_vlagen`, `verzacht_vlagen`, `vul_luwte`, `VLAAG` in `water.py` |
| Schuimkoppen en schuim bij de boeg | `Python/plas/water.py` | `water_code`, onderdeel `schuim` |
| Riet, gras, bloemen en varens: wat waar groeit | `wal/groei.cpp`, `wal/groei.h` | `vak`, `volgende` |
| Planten in beeld zetten rond de camera, hoe ver je ze ziet | `Source/VletGroei.cpp` | `Volg`, `Hang`, `VER` |
| Hoe hoog het gras waar is, en hoe een pol eruitziet | `gereedschap/grond/gras.py` (`Bron/graskaart.bin`) | `kaart`, `pol` |
| Grond langs het Schiekanaal en in Harderhaven: welk stuk gras, klinkers, tegels of asfalt is | `gereedschap/grond/kaartgrond.py` (`Bron/kaartgrond/`), materiaal in `Python/plas/kaartgrond.py` | `lagen`, `tint`; `kaartgrond`, `verf_grond` |
| Bruggen langs de vaarroute: hekken, randbalken, liggers | `gereedschap/grond/bruggen.py` | `brug`, `randen` |
| Oever langs de vaarroute: kier achter een kade of gras in het water | `gereedschap/grond/route_grond.py`, `gereedschap/grond/route_rand.py`, `gereedschap/grond/oeverlijn.py` | `hoogtes`, `vakje`, `verfijn` |
| Bomen, huizen en land verder van het Schiekanaal en de Schie, tegen een lege horizon | `gereedschap/grond/achterland.py`, `gereedschap/grond/achterhuizen.py`; `bos_route` in `Python/plas/neerzetten.py` | `Zicht`, `bomen`, `verre_grond`; `huis`, `maak` |
| Bos en land aan de overkant bij Harderhaven, tot 7 km | `gereedschap/grond/harderhaven_ver.py`; `bomen` in `Python/plas/neerzetten.py` | `bomen`, `verre_grond`; maakt `Bron/harderhaven/bos.json` en `grond_ver.glb` |
| Huizen: baksteen, ramen met kamers erachter, deuren, dakpannen, kades | `Python/plas/gevel.py`; welk raam waar zit: `gereedschap/grond/gevels.py` | `KLEUR`, `RAAM`, `PALET_KLEUR`; `gevels`, `verf_stad` |
| Wat je achter de ramen van de huizen ziet: kamers, gordijnen, lamellen, planten, licht | `Python/plas/ruit.py`; maat van elke ruit: `gereedschap/grond/ruiten.py` | `RUIT`, `KLEUR`, `LICHT`; `ruit` |
| Gras en struiken daar | `gereedschap/grond/groen_buiten.py` (`Bron/grasstrook.bin`, `struiken_route.json`, `harderhaven/graskaart.bin`) | `gras`, `struiken`, `bosrand` (eilanden); `Groei::lees_strook` |
| Vaarroute: groene oever in plaats van een stenen kade | `gereedschap/grond/groene_oever.py` | `groene_stukken`, `balk` |
| Vaarroute: hekken, muurtjes en geluidsschermen; waar echt een kademuur staat | `gereedschap/grond/hekken.py` (`Bron/route_hekken.glb`) | `hek`, `scherm`, `kademuren` |
| Geparkeerde auto's: plekken uit de gemeentekaart | `gereedschap/grond/parkeren.py` (`Bron/autos.json`) | `in_vak` |
| Geparkeerde auto's: modellen van Epic neerzetten (alleen op de pc) | `LelievletUnreal/Content/Python/plas/autos.py` | `modellen`, `autos` |
| Vaarroute: struiken uit de hoogtemeting, ruige rand langs het water | `gereedschap/grond/groen_gemeten.py`, `gereedschap/grond/waterkant_route.py` | `groen`, `kandidaten`; `zet` |
| Wat er op de luchtfoto groen of wit is langs de vaarroute | `gereedschap/grond/luchtfoto.py` | `kaarten` |
| Land langs het Schiekanaal tot aan de beschoeiing | `gereedschap/grond/route_rand.py` (`Bron/route_rand.glb`) | `main` |
| Kleur van gras, gelijk aan de grond eronder | `Python/plas/groei.py` | `GRAS_CODE`, `gras_kleur` |
| Bos verder dan 90 m van het water (tegen een lege horizon) | `gereedschap/grond/bos.py` (`Bron/bos.json`) | `te_zien`, `onderhout`, `SOORTEN` |
| Hoe planten eruitzien en buigen in de wind | `Python/plas/groei.py`, modellen uit `gereedschap/export/groei.gd` | `buig_code`, `KLEUR_CODE`, `planten` (elke plant is een onderdeel, `plant_riet` enz.) |
| Kozijnen, deuren en goten van de huizen | `Python/plas/sier.py`, `gereedschap/export/sier.gd` | `sier`, `MODELLEN` |
| Foto's van de oever (`-natuurfoto`) | `Source/VletNatuur.cpp` | `NatuurFotos` |
| Geluid afspelen | `Source/VletGeluid.cpp` | `MaakGeluid`, `SpeelGeluid` |
| Motoren: welke opname bij welke boot, starten en afslaan, op afstand | `spel/geluid.cpp`, `spel/klanken.cpp`, `spel/vlet_klank.cpp` | `motormix`, `motorklank`, `motoren`, `luister_motoren` |
| Galm en verkeer onder een brug, dof in een kajuit | `spel/vlet_klank.cpp`, `Source/VletKlanken.cpp` | `luister_hol`, `Ruimte` |
| Harderhaven: de N302, de Harderbrug en de zeilschool; geluid draagt verder met de wind mee | `spel/vlet_klank.cpp` | `N302`, `luister_wal`, `luister_hol`, `draagt` |
| Riet, vogels, oever, jachthaven, zeilen, gijp, golfklappen, hijsen, wrikken, hozen en aanleggen: hoe hard je ze hoort | `spel/klanken.cpp` | `verder`, `aan_boord`, `eenmalig` |
| Andere zeilboten (romp, klapperende zeilen), kinderen op het strand, kinderboerderij, kerkklokken | `spel/vlet_klank.cpp`, `spel/vogels.cpp` | `luister_anderen`, `luister_wal`, `BOERDERIJ` |
| Wat er om je heen geluid maakt: riet, bomen, masten, motoren van anderen | `spel/vlet_klank.cpp` | `kijk_rond`, `luister` |
| Welke vogel waar en wanneer roept | `spel/vogels.cpp` | `VOGELS`, `zoek` |
| Die geluiden afspelen, van links en rechts | `Source/VletKlanken.cpp` | `MaakKlanken`, `SpeelKlanken` |
| Waar de masten van de jachthavens staan | `gereedschap/masten.py` (`spel/masten.h`) | `masten` |
| Voetstappen: wanneer, hoe hard en waarop | `wal/stappen.cpp` | `stap` |
| Hoe hard wind, water en een klap klinken | `spel/geluid.cpp` | `volg` |
| Startplek, en inlezen van alle bestanden | `spel/vlet_laden.cpp`, `spel/vlet_inlezen.cpp` | `begin`, `laad` |
| Andere boten bij vrij zeilen, en hulp bij voorrang | `spel/vlet_vrij.cpp`; de regels in `wedstrijd/voorrang.cpp`, uitwijken in `wedstrijd/uitwijken.cpp` | `erbij`, `kijk`, `beslis`, `ruim_uitwijken` |
| Welke lessen er zijn, voortgang en diploma's | `lessen/leerlijn.cpp`, inhoud in `data/leerlijn/*.json` | `laad`, `les_open`, `bewaar` |
| Wanneer een opdracht klaar is en hoeveel punten | `lessen/les_opdracht.cpp` | per soort: `vaar`, `aanleg`, ... |
| Verloop van een les, opnieuw beginnen, uitslag | `lessen/les_loop.cpp` | `stap`, `opnieuw` |
| Hoe de computer meehelpt in een les | `lessen/zeil_hulp.cpp` | `na`, `wend`, `kom_los` |
| Wat de instructeur zegt | `lessen/les_coach.cpp` | `kies`, `bij`; test `lessen/test_beginner.cpp` |
| Waardoor iets misging | `lessen/les_oorzaak.cpp`, tekst in `data/leerlijn/oorzaken.json` | `zoek` |
| Robot die een les voordoet | `lessen/les_robot.cpp`, `lessen/les_robot_aanleg.cpp` | `stuur` |
| Schermen van de lessen: wat elke knop doet | `spel/les_scherm.cpp` | `doe`, `open_lijst`, `toon_uitslag` |
| Schermen van de lessen: hoe ze eruitzien | `spel/les_kaarten.cpp`, tijdens het varen `spel/les_balk.cpp` | `teken_lijst`, `teken_kaart`, `balk` |
| Plaatje bij de uitleg van een les | `spel/les_tekening.cpp` | `les_tekening` |
| Een les in het echte spel varen, boeien en steiger klaarleggen | `spel/les_spel.cpp`, `spel/vlet_lessen.cpp` | `klaarzetten`, `leg_spullen`, `koppel_les` |
| Lessen en parkoersen in Unreal: toetsen, muis, boeien neerzetten, bewaren | `Source/VletLessen.cpp` | `WerkLessenBij`, `LeesScherm`, `TekenSpullen` |
| Parkoersen in het echte spel: wind, start, boeien neerleggen, stoppen, beste tijd | `spel/baan_spel.cpp`, `spel/baan_tijden.cpp` | `klaarzetten`, `leg_spullen`, `laat_gaan`, `bewaar` |
| Welke les bij een parkoers hoort, en welk parkoers na een les komt | `spel/oefenweg.cpp`, gekoppeld in `spel/vlet_lessen.cpp` | `les_voor`, `baan_na`, `scherm` |
| Schermen van de parkoersen: lijst, uitleg, uitslag, pauze | `spel/baan_scherm.cpp` | `doe`, `teken_lijst`, `teken_uitslag` |
| Zelf een parkoers maken: wat elke knop doet, klikken en slepen, naam typen | `spel/bouw_scherm.cpp` | `doe`, `klik`, `op_kaart`, `typ` |
| Zelf een parkoers maken: de kaart, schuiven en zoomen | `spel/bouw_kaart.cpp` | `teken_kaart`, `teken_punt`, `zoom` |
| Zelf een parkoers maken: hoe de knoppen links eruitzien | `spel/bouw_paneel.cpp` | `teken_tekenen`, `teken_gegevens`, `teken_stand` |
| Punten van een eigen parkoers: volgorde, draaien, sterrentijden, als bestand | `wedstrijd/ontwerp.cpp` | `zet`, `draai`, `tijden`, `json`, `neem` |
| Eigen parkoersen in de lijst, namen van de bestanden | `spel/eigen_banen.cpp` | `zet_in_lijst`, `bewaar`, `gooi_weg`, `vrije_id` |
| Zelf een parkoers maken in Unreal: bestanden, muis en controller, foto's (`-bouwfoto`) | `Source/VletBouw.cpp` | `Lees`, `Bewaar`, `Invoer`, `Foto` |
| De kaart van de plas onder het parkoers | `gereedschap/plaskaart.py` | `vloeiend`, `teken` |
| Parkoers tijdens het varen: klok, doel, kaartje | `spel/baan_balk.cpp` | `balk`, `kaartje` |
| Parkoers: bij een steiger of drenkeling op tijd zeggen dat de zeilen los of neer moeten | `spel/baan_raad.cpp` | `aanwijzing` |
| Waar de pijl bij een parkoers heen wijst: om de boei heen, door het poortje | `wedstrijd/stuurautomaat.cpp` | `wijs`; test `spel/test_wijzer.cpp` |
| Wedstrijd in het echte spel: vuile wind, plaats, straf | `spel/race_spel.cpp` | `stap`, `plaats` |
| Schermen van een wedstrijd: aftellen, stand, voorrang, uitslag | `spel/race_beeld.cpp` | `race_aftellen`, `race_balk`, `race_uitslag` |
| Hoe de computerboten erbij staan, en hun zeilen | `spel/vlet_anderen.cpp`, `Source/VletAnderen.cpp` | `maak_ander`, `stuur_ander`, `TekenAnderen`, `NamenBeeld`, `naam_plek` |
| Samen zeilen: het scherm, wat elke knop doet, je naam typen | `spel/samen_scherm.cpp`, hoe het eruitziet `spel/samen_kaarten.cpp` | `doe`, `typ`, `kies_eerste`, `teken_lijst`, `teken_spel` |
| Samen zeilen: een spel ingaan of openen, en wat je ziet als dat niet lukt | `spel/samen_poging.cpp`; wie moet bijwerken: `net/afspraken.cpp` | `ga`, `openen`, `werk`, `mislukt`, `teken_mislukt`, `teken_geen_spel`; `versie_zin`, `andere_versie` in `net/zoeker.h` |
| Samen zeilen: wie het spel opende stopt ermee, de vraag vooraf en wat de anderen zien | `spel/samen_stoppen.cpp`; bij de anderen `net/klant.cpp` | `stopt_voor_iedereen`, `weg_en_dan`, `teken_stoppen`; `verder` |
| Samen zeilen: roepen naar de anderen: de zinnen, de lijst in beeld, wat er bij zijn naam komt | `spel/roepen.h`, `spel/roepen.cpp`, doorgeven in `spel/samen_roepen.cpp` en `net/server_spullen.cpp` | `ROEPEN_LIJST`, `volg`, `roep_lijst`, `roep`; test `spel/test_samen_roepen.cpp` |
| Samen zeilen: waar een ander is, hoe ver en welke kant op; op het kaartje | `spel/samen_waar.cpp`, `spel/vlet_minikaart.cpp` | `waar`, `waar_is`, `hier` |
| Samen zeilen: wie de baas wordt als de vorige weggaat, en hoe lang een wedstrijd op de laatsten wacht | `net/server_beheer.cpp`, `net/wedloop.cpp`, `net/wedloop.h` | `nieuwe_baas`; `stap`; `NA_EERSTE`, `NAKOMER` |
| Samen zeilen: meedoen, weggaan, klok, wind, waar je begint | `spel/vlet_samen.cpp` | `verbind`, `weg`, `tik`, `ligplek` |
| Samen zeilen: boten, motorboten en sluizen van anderen, het stuur overnemen | `spel/samen_anderen.cpp` | `kijk`, `maak_boten`, `hinder`, `vraag_motor`, `volg_motorboten`, `vrije_rib`, `nieuwe_sluizen` |
| Samen zeilen: wie er loopt, ook aan dek van een schip dat vaart, en wie er op een sluisdeur staat | `spel/samen_lopers.cpp` | `mijn_loper`, `maak_lopers`, `op_plank` |
| Samen zeilen: de verbinding valt weg en je komt vanzelf terug | `spel/samen_terug.cpp`, op de server `net/server_spullen.cpp` (`ruim_oude`) | `viel_weg`, `probeer_terug`, `weer_binnen` |
| Samen zeilen: de helling en de loods delen, wie de kar heeft | `spel/samen_kar.cpp`, op de server `net/server_spullen.cpp` (`neem_kar`) | `volg_kar`, `meld_kar`, `motor_staat` |
| Andere mensen te voet tekenen: spelers, helpers, klussers, en hoe vaak ze een nieuwe huid krijgen | `Source/VletLopers.cpp` | `TekenLopers`, `Tempo` |
| Een mens met skelet: maken, botten zetten, delen verbergen, terugval zonder skelet | `Source/VletMens.cpp`, inlezen `Python/plas/mensen.py` | `LeesMens`, `MaakMens`, `BeweegMens`, `ToonMensdeel`, `lees_in` |
| Wie de kar over het erf duwt: handen tegen de boot, wie waar staat, en scouts die voor de boot opzij gaan | `spel/duwers.cpp`, `helling/erf.cpp`, `helling/hulp.cpp` | `duw_vast`, `zoek_hout`, `duwplek`, `duwkijk`, `in_de_weg`, `opzij`; test `spel/test_loods.cpp` met `spel/test_duwers.h` |
| Gereedschap in de hand van klussende scouts en andere spelers, precies op de romp of het hout | `spel/klusser_hand.cpp`, de modellen uit `gereedschap/export/klussen.gd` | `geef_in_hand`, `romp_voor`, `hout_voor`, `zoek_hoogte`; test `spel/test_loods.cpp` |
| Samen zeilen: de wedstrijd tegen elkaar | `spel/samen_race.cpp`, op de server `net/wedloop.cpp` | `leg_race`, `race_stap` |
| Samen zeilen: in je eigen vlet, en hoe die van een ander eruitziet | `spel/samen_pas.cpp`, `spel/uiterlijk.h` | `in_eigen`, `kies_boot`, `passen` |
| Samen zeilen: het scherm Bootnamen | `spel/samen_namen.cpp` | `teken_namen`, `meld_naam` |
| Samen zeilen in Unreal: openen, letters, naar de andere kaart | `Source/VletSamen.cpp` | `OpenSamen`, `WerkSamenBij`, `SamenFotos` |
| Berichten tussen spelers en server, poorten, versienummer | `net/afspraken.h` | `VERSIE`, `SPELVERSIE`, `POORT` |
| Server: wie mag erin, sluizen, standen doorgeven | `net/server.cpp` | `hallo`, `verzoek`, `rond` |
| Server: botenkar teruggeven, zien of het stuur vrij is, iemand die terugkomt | `net/server_spullen.cpp` | `neem_kar`, `stuur_vrij`, `ruim_oude` |
| Server: wie welke motorboot vaart, het stuur overnemen en teruggeven | `net/server_boten.cpp` | `neem_motor`, `laat_motor`, `van_boord` |
| Server: de zeilboten van de club zijn van iedereen, ruilen, vastmaken door een ander | `net/server_vloot.cpp` | `neem_boot`, `laat_boot`, `boot_vrij`, `landvast` |
| Samen zeilen: in de lege boot van een ander stappen, die van een ander vast- en losmaken | `spel/samen_boten.cpp` | `leeg`, `krijg`, `neem_boot`, `wissel_ander`, `volg_landvasten`, `kies_wind` |
| Server: wegsturen, andere naam, de wind (van iedereen: `waai`), spel sluiten | `net/server_beheer.cpp` | `stuur_weg`, `hernoem`, `waai`, `zet_wind`, `sluit` |
| Eigen vlet en zeiler naar de anderen: wat er meegaat, klein ingepakt | `net/pas.h`, `net/pas.cpp` | `pak_pas`, `lees_pas` |
| Server: eigen vletten doorgeven, bootnamen nakijken, melden en afkeuren | `net/server_pas.cpp` | `neem_pas`, `kijk_naam`, `meld_bootnaam`, `keur_bootnaam_af` |
| Speler: verbinden, klok gelijk zetten, berichten verwerken | `net/klant.cpp` | `verder`, `klok`, `bericht` |
| Speler: waar de anderen zijn, vloeiend in beeld, ook op slechte wifi | `net/klant_zicht.cpp` | `zien`, `toen`, `neem_stand`, `stel_zicht` |
| Spellen vinden op de wifi of op internet | `net/zoeker.cpp`, de briefjes zelf `net/briefjes.cpp` | `ook`, `open_spel` |
| Eigen spellen van spelers op een server, een spel op je eigen computer | `net/huis.cpp` | `maak_kamer`, `start` |
| Losse server voor een computer die altijd aanstaat | `server/server_main.cpp`, bouwen met `server/server.sh`, instellingen `server/keuzes.cpp` | `main`, `laad`, `bewaar` |
| Beheerpagina: wat de beheerder kan doen | `server/beheer_daden.cpp` | `doe`, `pas_aan`, `race`, `open_spel`, `woord` |
| Beheerpagina: wat de beheerder ziet | `server/beheer_stand.cpp`, hoe het eruitziet `server/pagina/` | `stand`, `toon_spel`, `toon_speler` |
| Beheerpagina: inloggen, wie erbij mag | `server/beheer_web.cpp` | `eigen_netwerk`, `log_in`, `opdracht` |
| Welke namen niet mogen | `net/naam_filter.cpp`, woorden in `data/naamfilter/*.txt` | `oordeel`, `ongepast`, `onzin` |
| Aftellen, stand en uitwijken van de computerboten | `wedstrijd/race.cpp`, uitwijken in `wedstrijd/uitwijken.cpp` | `stap`, `laat_wijken`, `stand` |
| Voorsprong in een wedstrijd: de computerboten starten later | `wedstrijd/race_route.cpp`, kiezen in `spel/baan_scherm.cpp` (`VOORSPRONG`) | `stuur` |
| Route van een computerboot: starten, boeien, opnieuw na een misser | `wedstrijd/race_route.cpp` | `stuur`, `over_een_boeg`, `punten`, `keren` |
| Waar de wedstrijdbanen liggen | `wedstrijd/race_baan.cpp` | `race_baan`, `kruisbaan`, `rondje` |
| Wie voorrang heeft, en of je het goed deed | `wedstrijd/voorrang.cpp` | `beslis`, `kijk` |
| Een nieuwe motorboot erbij | `gereedschap/export/motorboten.gd`, dan `boten/motorboten.cpp` | `motorboten`, `maak_motorboot` |
| Motorboten: natuurkunde (vertaald) | `zeilkern/bron/rib_physics.cpp`, `zeilkern/bron/baldur_physics.cpp`, `zeilkern/bron/thor_physics.cpp`, `zeilkern/bron/wachtschip_physics.cpp` | `_substep`, `_stap` |
| Motorboten: vastliggen, losgooien, omslaan | `boten/motorboot.cpp` | `stap`, `leg` |
| Jeugdbestuursbootje: roeien met de motor omhoog, de kracht van elke slag | `boten/roeiboot.cpp`; test `boten/test_roeiboot.cpp` | `reken`, `haal`, `blad` |
| Jeugdbestuursbootje: riemen en schipper in beeld, de toets | `spel/riemen.cpp`; test `spel/test_riemen.cpp` | `volg_riemen`, `wissel_riemen`, `zet_jeugd_houding` |
| Motorboten: gashendel en stuur per soort | `boten/motorboten.cpp` | `reken`, `toerental`, `zet_hendel` |
| Motorboten: in- en uitstappen, oproepen | `spel/vlet_motorboot.cpp` | `in_motorboot_stappen`, `roep_motorboot`, `stap_motorboten` |
| Met meer mensen in een motorboot: scouts mee, meevaren met een ander, zitten op de Thor; hun gewicht | `spel/meevaren.cpp`, waar je kunt zitten in `spel/zitjes.cpp`, hoe ze bewegen in `spel/bemanning_mee.cpp` | `bezet`, `wissel`, `stap_in`, `enter`, `lading`, `zit_op`, `mee` |
| Slepen: aanhaken en losgooien, welke boot achter welke hangt | `spel/slepen.cpp` | `haak`, `los`, `wissel`, `koppel` |
| Slepen: wat elke lijn trekt, met de echte gewichten | `spel/sleep_trek.cpp` | `trek`, `trek_lijn`, `kg` |
| Slepen: lijnen blijven aan de boot bij overstappen, losgooien door vasthouden, een sleep overgeven | `spel/sleep_verhuis.cpp` | `verhuis`, `knop`, `geef_over` |
| Slepen: de knop en het keuzewiel, en een lijn over een paal tillen | `spel/sleep_doen.cpp` | `bedien`, `wiel`, `til_over` |
| Slepen: welke boot er dichtbij genoeg is, en welke mag | `spel/sleep_wie.cpp` | `zoek`, `zoek_sleper`, `kies`, `mag` |
| Slepen: de lijnen in beeld, en waar ze op elke motorboot vastzitten | `spel/vlet_sleep.cpp` | `sleepmaten`, `teken`, `span_lijn` |
| Slepen: vletten van de computer en boten van de steiger aan de lijn | `spel/sleep_zwerf.cpp` | `volg`, `hinder`, `stap_zwervers` |
| Slepen: de sleepboot van de computer die jou sleept, en zijn weg | `spel/sleep_hulp.cpp`, `spel/sleep_koers.cpp` | `roep_hulp`, `volg_route`, `vaarweg` |
| Slepen bij samen zeilen: wie rekent welke boot uit, de lijnen van anderen | `spel/samen_sleep.cpp` | `neem_over`, `volg_lijnen`, `zet_schaduw` |
| Langszij: de Baldur maakt met drie lijnen naast elk schip vast, en elke motorboot en je zeilboot leggen met een voorlijn en een achterlijn op de Avontuur aan, met meer tegelijk; vast en los, wat de lijnen trekken, landvasten los bij gas | `spel/langszij.cpp`, `spel/langszij.h` | `maak_vast`, `los`, `wissel`, `trek`, `vaar_weg`; tests `spel/test_langszij.cpp` en `spel/test_langszij_avontuur.cpp` |
| Langszij: naast welk schip dat kan, en waar de lijnen vastzitten: de negen bolders van de Avontuur, en haar gangboord | `spel/langszij_waar.cpp` | `zoek`, `past`, `maak`, `OGEN`, `EINDEN`, `BOORD`, `BOLDERS`, `RELING`, `leg_over` (over de reling, vrij van de stootblokken) |
| Langszij: hoe hard een lijn trekt en hoe hij wordt ingehaald | `boten/zijlijnen.cpp`, `boten/zijlijnen.h` | `leg`, `stap` |
| Langszij bij samen zeilen: de schim van een schip dat een ander uitrekent, en hoe hard er geduwd wordt | `spel/samen_langszij.cpp`; de server in `net/server_boten.cpp` | `volg_server`, `volg_schim`, `neem_duw`, `doe_langs`, `buren`; test `spel/test_samen_langszij.cpp` |
| Landvasten van de Avontuur bij samen zeilen: wat wie op het dek staat gooit, naar wie stuurt | `spel/samen_tros.cpp` (berichten: `net/afspraken_boten.cpp`, `Tros` en `LijnStaat`) | `lijnen_van`, `volg_trossen`, `neem_lijnen` |
| Slepen bij samen zeilen: wat de server bijhoudt | `net/server_boten.cpp` | `doe_lijn`, `geef`, `ligt_stil` |
| Lijnen blijven achter een paal haken en liggen er omheen: sleep, landvasten van de Avontuur, neus aan een paal | `boten/omleiding.cpp`, `boten/omleiding.h`; de palen in `spel/vlet_inlezen.cpp` | `volg`, `haak`, `laat_los`, `punten`, `Palen`; test `spel/test_omleiding.cpp` |
| Slepen: hoe hard de lijn trekt | `boten/sleep.cpp` | `stap`, `haak`, `kan` |
| Zeeschouw Aphrodite: model, delen, ligplaats, gewicht en maten uit het model | `gereedschap/aphrodite/maak_aphrodite.py`, `gereedschap/aphrodite/varen.py`, `gereedschap/aphrodite/in_bron.py` | `zakt`, `spanten`, `beeld` |
| Aphrodite op de motor: weerstand, motor en schroef, roer, wind; rollen en stampen; proefvaarten met grenzen | `boten/zeeschouw.cpp`, `boten/zeeschouw_golf.cpp`, `boten/test_zeeschouw.cpp` | `weerstand`, `op_roer`, `deinen` |
| Aphrodite onder zeil: kracht per zeil, schoten, zwaard aan lij, volgorde van hijsen; proefvaarten met grenzen | `boten/zeiltuig.cpp`, `boten/zeeschouw.cpp`, `boten/test_zeiltuig.cpp`; maten: `gereedschap/aphrodite/zeilplan.py` | `stap`, `trim`, `deel`, `bemanning` |
| Aphrodite: zeilen, gaffel, giek, boegspriet, zwaarden en lopend want in beeld, de knop | `spel/zeilbeeld.cpp`, `Source/VletZeeschouw.cpp`; vormen uit het model: `gereedschap/aphrodite/tuigdelen.py`; test `spel/test_zeilbeeld.cpp` | `volg`, `maak`, `wissel_zeilen`, `TekenDoeken` |
| Aphrodite: de schipper aan de helmstok, en wie er meevaart | `spel/zitjes.cpp`; hoe hij meeloopt: `MEE` in `gereedschap/aphrodite/maak_aphrodite.py` | `aan_helmstok`, `IN_APHRODITE` |
| Avontuur: varen, landvasten, stuurhut en meters | `boten/wachtschip.cpp` | `reken`, `wissel_alles`, `wissel_lijn`, `wissel_hut` |
| Avontuur: ondiep en smal water, gewicht, schroef, rollen | `boten/vaarwater.cpp`; diepte per plek: `Plas::vaarwater` in `spel/plas.cpp` | `werk`, `schip`, `grens` |
| Avontuur: gewicht, onderwaterschip en windvang meten aan het model | `gereedschap/avontuur/onderwater.py` | `onderwater`, `roer`, `wind`, `omtrek` |
| Verlijeren van de motorboten: lateraalpunt, windpunt, scheg en loefbijter, wind | `boten/zijvlak.cpp` en `boten/zijvlak.h`; maten meten: `gereedschap/zijvlak.py` | `water`, `wind`, `vinnen`, `lucht` |
| Avontuur: hoe hard een landvast trekt | `boten/trossen.cpp` | `kracht`, `zet` |
| Avontuur in het spel: toetsen, bolders, touwen in beeld | `spel/vlet_avontuur.cpp` | `bestuur_avontuur`, `wissel_bolder`, `maak_trossen`, `hut_waarden` |
| Anker van de Avontuur: ketting, houden en krabben, lier | `boten/anker.cpp` | `stap`, `boog`, `houdt`, `wissel`, `vier`; test `boten/test_anker.cpp` |
| Anker in het spel: knoppen, bij de lier op het voordek, ketting in beeld, geluid, samen zeilen | `spel/vlet_anker.cpp`; wie het schip uitrekent: `net/server_boten.cpp` | `doe_anker`, `bij_lier`, `anker_beeld`, `luister_anker`, `volg_ankers`, `bij_anker`; tests `spel/test_ankeren.cpp`, `spel/test_samen_anker.cpp` |
| Anker, ankerlier en kettingschakel als losse modellen | `gereedschap/avontuur/dekspullen.py` | |
| Avontuur: waar je kunt staan, deuren en loopplank | `wal/avontuurdek.cpp` | `top`, `mag`, `bij_bolder` |
| Avontuur: touwen en licht in de stuurhut tekenen, foto's | `Source/VletAvontuur.cpp` | `TekenTrossen`, `TekenLamp`, `AvontuurFotos` |
| Avontuur op zijn echte maat, en de stootblokken als losse delen | `gereedschap/avontuur_maat.py` | `krimp`, `blokken`, `getallen`, `beeld` |
| Mast, want en kachelpijp van de Avontuur als losse delen, plat onder een lage brug | `gereedschap/avontuur_mast.py`, `zeilkern/spel/vlet_avontuur.cpp`, `zeilkern/spel/motorboot_beeld.cpp` | `MAST_OM`, `MAST_PLAT`, `B_MAST`, `B_WANT_WEG` |
| Avontuur: het model naar de 3D-scan, alle losse delen en hun plek | `gereedschap/avontuur/maak_avontuur.py` | `delen`, `beeld`, `lijnen`, `vorm`, `hoogtes` |
| Avontuur: romp, banden, reling, dek en onderwaterschip | `gereedschap/avontuur/romp.py` | `huid`, `banden`, `vloer`, `onderwater` |
| Avontuur: roefen, luiken, ramen, letters; de stuurhut | `gereedschap/avontuur/opbouw.py`, `gereedschap/avontuur/stuurhut.py` | `lange_roef`, `roef_achter`, `wanden`, `zijden` |
| Avontuur: ankerlier, boeien, touwen; mast, roer, plank, stootblokken | `gereedschap/avontuur/dekspullen.py`, `gereedschap/avontuur/losse_delen.py` | `ankerlier`, `boei`, `roer`, `mast`, `stootblok` |
| Avontuur: kleuren, tranenplaat, zonnepanelen | `gereedschap/avontuur/stoffen.py` | `KLEUREN`, `tranenplaat`, `zonnepaneel` |
| Avontuur: losse delen uit Godot halen | `gereedschap/export/avontuur.gd` | `leg`, `bolders` |
| Rondlopen op een schip: stuur loslaten, meebewegen | `spel/vlet_dek.cpp` | `laat_stuur_los`, `draag` |
| Op een schip staan en lopen, voor elk dek gelijk | `wal/schipdek.cpp` | `vloer`, `loop`, `onthoud` |
| Waar je op de Thor kunt staan, de deur | `wal/scheepsdek.cpp` | `sta`, `mag`, `bij_deur` |
| Motorboten: ligplaats, draaiende delen, getallen | `spel/motorboot_beeld.cpp` | `lees_motorboten`, `meng_motorboten` |
| Motorboten: tekenen, toetsen, foto's | `Source/VletMotorboot.cpp` | `TekenMotorboten`, `LeesMotorboot`, `MotorFotos` |
| RIB: bredere kijkhoek, schudden, tijd van 0 naar 40 | `spel/rib_gevoel.cpp`, camera in `Source/VletCamera.cpp` | `stap`, `vul`, `ZetCamera` |
| Motorboten: de tip dat je klem zit, planeren zonder flikkeren | `spel/motor_tips.h` | `stap`, `klem` |
| Aan wal: pijltjes naar je boot, de motorboten en de loods | `spel/wegwijzer.cpp`, tekenen in `spel/meterbeeld.cpp` | `zoek_wegen` |
| Motorboten: snelheid, gas en waar het roer staat in beeld | `spel/meterbeeld.cpp` | `motorboot`, `vaart_tekst`, `roerstand` |
| Vaarroute: oever, golven en luwte achter de sluis | `route/vaarroute.cpp`, aan de plas gekoppeld in `spel/plas.cpp` | `land_sdf`, `reken_luwte`, `lees_route` |
| Vaarroute: waterstand, schutten, sluisdeuren | `route/sluizen.cpp` | `peil`, `schut`, `deuren_bij` |
| Vaarroute: lage bruggen en de mast ertegenaan | `route/bruggen.cpp` | `boven`, `mast_kracht` |
| Lichtmasten bij de sluizen: waar ze staan | `spel/vlet_sluis.cpp` | `sluismasten` |
| Licht achter de ramen van het sluishuis en het bedieningshuisje | `spel/sluisramen.cpp`, `Source/VletSluisRamen.cpp` | `sluisramen`, `TekenSluisRamen` |
| Sluiswachters: waar ze lopen en wat ze zeggen | `spel/sluiswacht.cpp` | `SluisWacht::stap` |
| De bemanning juicht bij een finish of gehaalde les, en voelt een botsing | `spel/meeleven.cpp`, `wal/lijf_groet.cpp` | `Meeleven::stap`, `Lijf::juich`; test `spel/test_meeleven.cpp` |
| Wie er overboord ligt: water trappelen, naar je kijken, zwaaien | `spel/drenkeling.cpp` | `Drenkeling::stap`; test `spel/test_drenkeling.cpp` |
| Jos, de boze buurman van Aeolus: wanneer hij komt aanrennen, wat hij roept, zijn stootwil | `spel/buurman.cpp`, waar jij bent en hoe hij eruitziet `spel/vlet_buurman.cpp` | `bij_hem`, `stap`, `beweeg`; `zet_buurman`; test `spel/test_buurman.cpp` |
| Pratende mensen in de haven: balkon van Maasgroep 18, sterke verhalen bij Aeolus, wacht bij het welpenlokaal | alle zinnen `spel/praters_zinnen.cpp`; wie waar staat, verhalen en wacht `spel/praters.cpp`; waar het balkon op let `spel/praters_balkon.cpp`; koppeling met het spel `spel/vlet_praters.cpp` | `BALKON_Z`, `VERHALEN`, `WACHT_Z`; `verhalen`, `wacht`, `beweeg`; `nieuws`, `mening`; `zet_praters`; test `spel/test_praters.cpp` |
| Wandelaars die bij de sluizen blijven kijken en zwaaien | `spel/sluiskijkers.cpp` | `SluisKijkers::stap` |
| In de sluis de lijnen vieren en doorhalen | `spel/sluis_lijnen.cpp` | `houd_lijnen`, `kolk_lijnen`, `LAAT`, `HARD`; de handen van de bemanning aan de lijn: `teken_sluislijnen`, `Lijf::houd` |
| Waar de landvasten van elke motorboot heen gaan: de kant waar de wal echt ligt, palen, waar ze aan boord vastzitten | `spel/meerlijnen.cpp`, `spel/meerlijnen.h`, `boten/trossen.cpp` | `ligging`, `zoek_punten` (Avontuur: alleen palen en bolders), `OGEN`, `maak_meerlijnen`, `bij_huis`; test `spel/test_meerlijnen.cpp` |
| Met een tros op het dek van de Avontuur: een lijn om een paal leggen terwijl hij vaart, welke paal en welke lijn, het touw in zijn handen | `spel/voordek.cpp`, `spel/voordek.h`; de krachten in `boten/trossen.cpp` | `vastmaken`, `vind`, `kies_lijn`, `handen`, `leg_om`, `kracht`; test `spel/test_voordek.cpp`, met drie spelers `spel/test_samen_voordek.cpp` |
| Ole, de voordekker van de computer als je alleen vaart: wanneer hij gooit, plaats maken, hoe hij eruitziet | `spel/ole.cpp`, `spel/ole.h` | `stap`, `knop`, `aan_het_werk`, `iemand_voor`, `loop`; test `spel/test_ole.cpp` |
| Zelf een paal of bolder kiezen (kijken of bladeren), en welke er in de buurt zijn | `spel/kiezer.cpp`, `spel/kiezer.h`, `spel/vastpunten.cpp`, `spel/vastpunten.h` | `kies`, `houd`, `punten` |
| Een landvast van de Avontuur strakker of losser | `boten/trossen.cpp`, `spel/voordek.cpp`, bij samen zeilen `spel/samen_tros.cpp` | `verstel`, `zelf_gezet` |
| Waar alle palen en bolders van de kaart staan | `gereedschap/palen.py` (`spel/palen.h`) | `palen`, `sluispalen`, `woonbootpalen`, `havenbolders` |
| De Avontuur in de sluis aan twee lijnen om de bolders | `spel/vlet_avontuur.cpp`, `boten/trossen.cpp` | `sluisbolders`, `om_bolder` |
| De vlet die met je mee de sluis in gaat: wachtplaats, vaarlijn, wanneer hij stopt | `spel/sluisgast.cpp` | `KANTEN`, `kies_plek`, `volg_pad`, `stap` |
| Over de dichte sluisdeuren lopen, met een leuning | `spel/vlet_sluis.cpp`, `wal/loopkaart.cpp` | `leg_planken`, `houdt_tegen` |
| Sloepen van andere mensen: wanneer er een komt en weer gaat, wie er om ze heen vaart, wat er gebeurt als je ertegenaan vaart | `spel/vlet_sloepen.cpp` | `verder`, `zoek_buren`, `hinder` |
| Sloepen: de vaarlijn over de Rotte, door het Kralingseverlaat en de rondjes over de plas | `spel/sloep_weg.cpp` | `RONDJE`, `ERIN_BOEZEM`, `rotte`, `sloep_weg` |
| Sloepen: hoe hard ze varen en hoe ze uitwijken | `spel/sloep_vaart.cpp` | `kijk`, `vaar`, `vaart_hier` |
| Sloepen bij de sluis: wie er eerst mag, wanneer ze op de knop drukken | `spel/sloep_sluis.cpp` | `mag_erin`, `bedien`, `schutten` |
| Sloepen bij samen zeilen: wie ze uitrekent, wat er rondgaat | `spel/samen_sloepen.cpp`, het bericht in `net/sloep_staat.cpp`, op de server `net/server_spullen.cpp` (`neem_sloepen`) | `reken_ik`, `meld`, `neem`, `volg`; test `spel/test_samen_sloepen.cpp` |
| Wat de mensen in een sloep over zwemvesten roepen | `spel/sloep_praat.cpp` | `SCOUTS`, `ZWEMT`, `SLUIS`, `stap` |
| Sloepen: waar de mensen zitten en de stuurman zijn handen heeft, waar de spraakwolk komt, schuim, motorgeluid en geen water in de boot | `spel/sloep_beeld.cpp`, `spel/sloep_beeld.h` | `teken`, `mond`, `zog`, `luister`, `sloep_foto`; test `spel/test_sloepen_boord.cpp` |
| Sloepen tekenen in Unreal, en foto's ervan (`-sloepfoto`) | `Source/VletSloepen.cpp`, `Python/plas/haven.py` (`sloepen`) | `TekenSloepen`, `SloepFotos`, `SloepCamera` |
| Het model van de sloep, in drie kleuren (daarna `gereedschap/rompatlas.py`) | `gereedschap/jachten/maak_sloepen.py` | `KLEUREN`, `sloep`, `console`, `breedte` |
| Spraakwolken: wie er een krijgt (hooguit twee tegelijk), hoe ze eruitzien, vrij van kaartje en meters; iemand iets laten zeggen | `spel/wolken.cpp`, op het scherm gezet in `Source/VletAnderen.cpp`; bekijken met `gereedschap/wolken_svg.cpp` | `Wolken::zeg`, `Wolken::verder`, `spraakwolken`, `bezet_door`, `zoek_plek`; `NamenBeeld` |
| De ene kleine melding in beeld: wat voorgaat, de woorden, en het knopje erbij | `spel/melding.cpp` | `kies_melding`, `teken_melding`, `teken_knop` |
| Vaarroute: sluisknop, wat er in beeld staat, de mast plat | `spel/vlet_route.cpp` | `gids`, `zeg_sluis`, `maak_mast` |
| Sluis: hoe snel het water loopt, de schuiven, de stroming op een boot | `route/sluizen.cpp` | `kolk_peil`, `straal`, `stroom`, `schuif_open` |
| Sluis: vast aan een bolder op de kade, lijnen vieren en inhalen | `spel/vlet_aanleggen.cpp`, de bolders in `route/sluizen.cpp` | `zoek_wal`, `trek_lijnen`, `steiger_v`, `Sluizen::bolder` |
| Sluis: stand van deuren en schuiven, wit water, lekkende deuren, hoe hard je het hoort | `spel/vlet_sluis.cpp` | `sluisdeuren`, `woel_sluis`, `hoor_sluis` |
| Vaarroute: water op het juiste peil, geen water op het land | `Python/plas/water_route.py`, getallen in `Source/VletWater.cpp` | `gebied_code`, `masker_code`, `LegOever` |
| Vaarroute: golven en vlagen rond de boot | `spel/vlet_water.cpp` | `leg_veld`, `vul_veld` |
| Sluisdeuren, schuiven, lampen en natte kolkmuren tekenen | `Source/VletSluis.cpp` | `MaakSluis`, `TekenSluis`, `NatteStof` |
| Foto's van de vaarroute en van het schutten (-routefoto) | `Source/VletSluisFoto.cpp` | `RouteFotos` |
| Foto's van de Avontuur door het Kralingseverlaat (-avontuursluisfoto) | `Source/VletSluisSchip.cpp` | `AvontuurSluisFotos` |
| De schipper die de Avontuur door de sluis vaart, voor foto's en tests | `spel/sluisschipper.cpp` | `SluisSchipper`, `stap`, `vaar` |
| Lichtmasten bij de sluizen laten branden | `Source/VletSluisLicht.cpp` | `TekenSluisLicht` |
| Geluid van de sluis: stromend water, deuren | `spel/vlet_sluis.cpp`, `spel/klanken.cpp`, `Source/VletKlanken.cpp` | `hoor_sluis`, `aan_boord` |
| Sluis: echte maten van de kolken, en waar je tegenaan vaart | `gereedschap/sluis/maat.py`, `gereedschap/sluis/opmaat.py` | `HALF`, `LANG`, `STEIGER`, `maten`, `botsen` |
| Kralingseverlaat: diepte van de vaarlijn onder de brug door | `gereedschap/sluis/vaargeul.py` | `LIJNEN`, `vaargeul` |
| Sluis: deuren en schuiven als model | `gereedschap/sluis/deuren.py` | `blad`, `schuif` |
| Sluis: kolkmuren, touwen, ladders, bolders | `gereedschap/sluis/kolk.py` | `muren`, `touwen`, `ladders` |
| Sluis: kades, seinen, steigers, masten, reddingsboei | `gereedschap/sluis/kade.py` | `kades`, `lampen`, `steiger` |
| Bergsluis: de duwstang uit de witte kast die een deur open en dicht duwt | `gereedschap/sluis/bergkade.py`, `spel/vlet_sluis.cpp` | `stang`, `STANG_UIT`, `sluisdeuren` |
| Kralingseverlaat: de witte cilinders die de deuren duwen | `gereedschap/sluis/kade.py`, `spel/vlet_sluis.cpp` | `cilinder`, `cilindervoeten`; `STANG_UIT`, `sluisdeuren` |
| Tegels op de kades en het terras van de sluizen, geen twee even licht | `Python/plas/sluis.py` | `TEGELS`, `stof` |
| Tekst op de borden bij het Kralingseverlaat | `gereedschap/sluis/letters.py`, gebruikt in `gereedschap/sluis/brug.py` en `gereedschap/sluis/huisjes.py` | `schrijf` |
| Tuin van het sluishuis en het groene prieel naast de Langepadbrug | `gereedschap/sluis/tuin.py`, struiken in `gereedschap/sluis/heesters.py` | `tuin`, `schuur`, `vlonder`, `prieel`, `talud`; `TUIN`, `HAAG` |
| Bergsluis: het betegelde erf om het huisje, en gras tot aan de kade | `gereedschap/sluis/bergkade.py`, `gereedschap/sluis/grondkaart.py` | `erf`, `HELLING`; `vlakken` |
| Bergsluis: lichtmasten, leuningen, witte kasten van de deuren, bedieningshuisje | `gereedschap/sluis/bergkade.py` | `MASTEN`, `KAST`, `KOP`, `H0` |
| Sluis: sluishuis, bedieningshuisje, kas, bloembakken | `gereedschap/sluis/huis.py`, `gereedschap/sluis/huisjes.py` | `huis`, `bedieningshuisje`, `kas` |
| Bergsluis: kademuren ervoor en erachter, wachtplaatsen in het water, geleiding naar de deuren | `gereedschap/sluis/voorhaven.py` | `MUREN`, `WACHTPLAATSEN`, `GELEIDING`, `balken`, `hekwerk`, `botsen` |
| Varens en gras in de muren van de kolk | `gereedschap/sluis/muurgroen.py`, `Python/plas/sluis.py` | `planten`, `groen` |
| De treurwilg en de wilg naast het Kralingseverlaat | `gereedschap/sluis/treurwilg.py` (plek en maat), `treurwilg.mjs` (het model uit TreeGen Studio) | `BOMEN`, `KEER` |
| Struiken naast de sluizen | `gereedschap/sluis/heesters.py` | `GAZON`, `PLANTVAK`, `OEVER` |
| Bergsluis: waar je kunt lopen, en tot waar | `gereedschap/sluis/lopen.py`, `wal/loopkaart.cpp` | `berg`, `buiten`, `houdt_tegen` |
| Sluis: loop je op hout, steen of gras | `spel/vlet_sluis.cpp` | `sluisvloer` |
| Langepadbrug en de beschoeiing langs de vaargeul | `gereedschap/sluis/brug.py` | `brug`, `oever`, `oeverlijnen` |
| Sluis: hoe steen en hout eruitzien, algen, nat tot aan het water, vuile ladders | `Python/plas/sluis.py` | `STOFFEN`, `stof`, `aanslag`, `kade`, `beweegt` |
| Oefenpontons: waar ze liggen, meedraaien met de wind, waar je ertegen botst, welke les erbij hoort | `lessen/pontons.cpp`, inhoud in `data/leerlijn/ponton.json` | `zet_wind`, `als_les`, `passend`, `ruimte` |
| Oefenpontons: een oefening varen, ronde na ronde, boeien, uitslag | `spel/ponton_spel.cpp` | `ronde`, `stap`, `klaar`, `leg_spullen` |
| Oefenpontons: het scherm waar je een oefening kiest (spatie) | `spel/ponton_scherm.cpp` | `doe_open` |
| Oefenpontons in het spel: wanneer je kunt kiezen, dek en botsing bijwerken | `spel/vlet_ponton.cpp` | `kan_oefenen`, `draai_pontons`, `begin_oefening` |
| Oefenpontons: om de beurt bij samen zeilen | `spel/samen_ponton.cpp`, in beeld `spel/ponton_spel.cpp`, op de server `net/server.cpp` | `oefen_rij`, `meld_oefening`, `beurt`, `verzoek` |
| Oefenpontons: tekenen, toplicht en foto's (`-pontonfoto`) | `Source/VletPonton.cpp`, modellen uit `gereedschap/export/haven.gd` | `TekenPontons`, `TekenToplichten`, `PontonFotos`, `_pontons` |
| Installeren en bijwerken: hoe het werkt, uitbrengen, Mac | `installatie/LEESMIJ.md` | |
| Installatie voor Windows of Mac maken | `installatie/windows/installatie_maken.bat`, `installatie/mac/installatie_maken.sh` | |
| Wat de starter (`Lelievlet.exe`) doet en zegt | `installatie/starter/starter.cpp` | `doe`, `werk_bij`, `verwijderen` |
| Bijwerken: alleen stukken die anders zijn, onderbroken download, op zijn plek zetten | `installatie/starter/bijwerken.cpp` | `zet_klaar`, `plaats` |
| Uitleg voor spelers, makers en licenties | `installatie/mee/LEESMIJ.txt`, `installatie/mee/BRONNEN.txt` | |
| Welke bestanden meegaan in de installatie | `installatie/starter/pakken.cpp` | `mee`, `knip` |
| Laadscherm: foto of video, balk en tekst zolang een level laadt | `Laadscherm/VletLaadscherm.cpp`, titel en foto per kaart in `spel/gebied.h` | `ZetKlaar`, `MaakScherm`, `HoeVer` |
| Laadscherm laten staan tot het water en de modellen te zien zijn | `Laadscherm/VletLaadwacht.cpp` | `WachtOpBeeld`, `Kijk`, `Bezig` |
| Waar de gegevens van het spel op de schijf staan | `Laadscherm/VletGegevens.cpp` | `VletGegevensPad` |
| Dronevlucht voor het laadscherm: wie er meevaart en waar de drone hangt | `spel/vlet_film.cpp` | `Film`, `begin_film`, `film_oog` |
| Dronevlucht opnemen (`-laadfilm`) en omzetten naar video | `Source/VletLaadfilm.cpp`, `gereedschap/laadfilm.sh` | `LaadFilm`, `FilmCamera` |
| Hoogte van het water op een plek, met de waterstand achter de sluis | `spel/plas.h` | `water_y` |
| De zeilboten van de club en de zeilschool: naam, nummer, kleur | `boten/vloot.h` | `VLOOT`, `BOOTJES`, `DE_ZEILSCHOOL`, `tegenstander` |
| Van boot wisselen: maten, delen en zwaarden van vlet en schouw | `spel/vlet_boot.cpp` | `neem_boot`, `lees`, `maak_zwaard` |
| Model, kleur, naam en nummer van de boot op het scherm | `Source/VletVloot.cpp` | `VolgBoot`, `VerfBoot`, `VerfBootje`, `ZetBoot` |
| Mijn Vlet en jouw zeiler: wat er bewaard wordt | `eigen/eigen_staat.h`, `eigen/eigen_staat.cpp` | `Profiel`, `profiel_tekst`, `lees_profiel`, `staat_tekst` |
| Mijn Vlet: is de boot waar je in vaart van jou | `spel/vlet_eigen.cpp` | `vaart`, `zet_profiel` |
| Hoe een computerboot kruist, wendt, trimt en zich van de wal duwt | `boten/schipper.cpp`; de duw in `boten/lichte_boot.cpp` | `doelkoers`, `trim`, `afduwen` |
| Hoe een computerboot vaart (lichte berekening) | `boten/lichte_boot.cpp`, zeilen `boten/zeilen.cpp` | `stap`, `krachten`, `zeilen` |
| Wind achter en naast andere boten | `boten/vuile_wind.cpp` | `vuile_wind` |
| Een parkoers inlezen en nakijken | `wedstrijd/baan.cpp`, inhoud in `data/courses/*.json` | `lees` |
| Spelregels van een parkoers: start, poortjes, ronden, straf, sterren | `wedstrijd/baanloop.cpp` | `volg`, `kruist`, `rond`, `sterren` |
| Hoe netjes je aanlegt of iemand oppikt | `wedstrijd/aanlegkeuring.cpp` | `aanleg`, `drenkeling`, `sterren` |
| Computer die een poortje tegen de wind in haalt | `wedstrijd/stuurautomaat_poort.cpp`, test `wedstrijd/test_kruisen.cpp` | `tegen_de_wind`, `door_poort` |
| Computer die een parkoers voordoet | `wedstrijd/stuurautomaat.cpp`, `wedstrijd/stuurautomaat_aanleg.cpp` | `stuur`, `aanleg`, `vaar_uit` (aanloop naar een steiger), `Aanlegmanier` (hoger wal) en `Drijfmanier` (lager wal bij harde wind) in `wedstrijd/aanlegmanier.cpp` |
| Sterren en doelpijl op het scherm | `spel/scherm_delen.cpp` | `sterren_rij`, `doel_pijl` |
| Welke toets wat doet, andere toets kiezen, naam van een toets in een tekst | `spel/toetsen.cpp` | `SOORT`, `zet_toets`, `toetsen_van`, `met_toetsen` |
| Voorkeuren: rondkijken, geluidssterkte, wat er in beeld staat | `spel/voorkeuren.cpp` | `soort`, `wil`, `instel_regel` |
| Tips tijdens het varen (vlaag, helling, giek in het water, boeg te diep, afdrijven, klem liggen; bij vrij zeilen ook stil in de wind en een schoot die verkeerd staat) | `spel/zeil_tips.cpp`, `spel/vlet_spel.cpp` (`zeil_koers`: wat de tips van de boot weten) | `stap`, `kijk` |
| Kaartje op weg naar de Coolhaven, met hoe ver het nog is | `spel/routekaart.cpp`, wanneer `spel/vlet_minikaart.cpp` | `ververs`, `weg`, `beeld`, `voorbij_kaart` |
| Kaartje van de plas met de vlagen (Tab) | `spel/minikaart.cpp`, wie erop staan, en de namen op het grote, `spel/vlet_minikaart.cpp`, plaatjes `gereedschap/plaskaart.py` | `beeld`, `namen`, `ververs`, `kaart_verder`, `teken` |
| Sturen met de muis en de knoppen van de ontwikkelmodus | `spel/bedien_paneel.cpp`, muis lezen in `Source/VletInvoer.cpp`, toepassen in `spel/vlet_bestuur.cpp` | `werk`, `beeld`, `LeesPaneel`, `neem_schuiven` |
| Grotere tekst en meters tijdens het varen | `spel/hud_maat.cpp` | `hud_maat`, `hud_groot` |
| Turbo voor de RIB | `spel/vlet_motorboot.cpp`, natuurkunde in `zeilkern/bron/rib_physics.cpp` | `vaar_motorboot` |
| Beeldhoek (FOV) die de speler kiest | `spel/voorkeuren.cpp`, in Unreal `Source/VletCamera.cpp` | `beeldhoek`, `ZetCamera` |
| Het scherm Instellingen | `spel/instel_scherm.cpp`, in Unreal `Source/VletInstellen.cpp` | `teken_toetsen`, `neem_toets`, `OpenInstellingen`, `BewaarInstellingen` |
| Is een toets van een actie ingedrukt | `Source/VletInstellen.cpp` | `Houdt`, `Drukt` |
| Lijst met toetsen links onder in beeld | `spel/toets_hulp.cpp`, wanneer hij er staat `spel/voorkeuren.cpp` | `varen`, `lopen`, `motor`, `volg` |
| Knoppen kiezen met pijltjes, muis en controller | `spel/knoppen.cpp` | `verwerk`, `stap` |
| Tekst, vlakken en kleuren op het scherm | `spel/tekenlijst.cpp`, met Slate in `Source/VletTekenlijst.cpp` | `Doek`, `TekenLijst` |
| Vastmaken aan een steiger of paal, landvasten | `spel/vlet_aanleggen.cpp` | `zoek_wal`, `wissel_vast`, `trek_lijnen` |
| Botsen met steigers en palen, en eruit als je er dwars in steekt | `spel/vlet_laden.cpp` | `zoek_vormen`, `duw_uit_steiger` |
| Botsen: alle boten tegen elkaar, een steiger of de oever, met hun echte gewicht en zonder terugveren | rekenen: `boten/botsing.cpp`; wie er meedoet: `spel/vlet_botsen.cpp` | `bots`, `bolle_rand`; `reken`, `zeilboot`, `motoren`, `oever_bij`, `voel` |
| Botsen: grip van een stootrand (schuin duwen), en een boot zonder schipper die midden op het water ligt | `boten/motorboot.h`, `spel/botsen_leeg.cpp`; samen zeilen: `spel/samen_sleep.cpp`, `net/server_boten.cpp` | `stroef`; `aan_kant`, `losse`, `gaat_mee`; `duw_weg`, `weggeduwd` |
| Hoe zwaar een motorboot aanvoelt, en wat een stoot met hem doet | `boten/motorboot.cpp`, `boten/motorboten.cpp`, `boten/wachtschip.cpp` | `lichaam`, `stoot`, `massa`, `geef_stoot` |
| Botsen bij samen zeilen: duwen tegen een boot die een ander uitrekent; de kracht gaat mee in `Staat::duw` | `spel/samen_duwen.cpp`, `net/afspraken_boten.cpp`, proef `spel/test_samen_duwen.cpp` | `meet_duw`, `zeg_duw`, `neem_duw`; `Lichaam::ander`; `DUWEN` |
| Houden landvasten een lege motorboot vast: alleen lijnen die je ziet | `spel/meerlijnen.cpp` | `aan_lijnen`, `meerlijnen` |
| Afduwen van een steiger, de wal of een andere boot (S of LT, in een motorboot F of pijltje omlaag) | `spel/vlet_afduwen.cpp` | `zoek_kant`, `zet_af`, `knop` |
| Oever, diepte, luwte | `spel/plas.cpp` | |
| Zon, lucht, wolken, bomen neerzetten | `Python/plas/neerzetten.py` | `licht`, `WOLKEN`, `bomen` |
| Bomen langs de vaarroute op de kant in plaats van in het water | `gereedschap/grond/bomen_droog.py` | `droog` |
| Nalopen of er iets zweeft, in een vijver staat of door een brug steekt, en dat herstellen | `gereedschap/grond/nalopen.py` | `loop`, `naar_de_kant` |
| Kale eilandjes en bochten in het park begroeien | `gereedschap/grond/wilde_oever.py` | `rand`, `main` |
| Huizen die boven de grond zweven een plint geven | `gereedschap/grond/plint.py` | `loop`, `randen` |
| Blad, touw | `Python/plas/materialen.py`; alleen het blad opnieuw: onderdeel `blad` | `doorschijnend`, `lijn_materiaal` |
| Lak, hout, metaal en kleur van de boten | `Python/plas/bootverf.py` | `STOFFEN`, `VAKKEN`, `laag`, `bootkleur`, `romplak`, `bekleed` |
| Lak, kunststof, rubber en metaal van de motorboten en de afgemeerde boten | `Python/plas/motorverf.py` | `motorverf`, `_keus`, `_lak`, `_mat` |
| De Baldur: bruine motorkap met 25, vlaggenstok, zonder kimplaten | `gereedschap/baldur.py`; de vlag zelf in `spel/vlaggen.cpp` | `motor`, `romp`, `cijfer`, `BALDUR` |
| De Baldur klapt achteruit door | `zeilkern/bron/baldur_physics.h`, `zeilkern/bron/baldur_physics.cpp` | `KLAP` |
| De Thor: lak, antislipverf, zwarte onderkant en de stootrand van touw | `Python/plas/thorverf.py`, model en plaatjes uit `gereedschap/thor.py` | `thorstof`, `VAKKEN`, `LAK`, `stootrand`, `antislip` |
| Hoe het zeildoek eruitziet | `Python/plas/zeildoek.py`, plaatjes uit `gereedschap/zeildoek.py` | `zeildoek`, `teken`, `relief` |
| Volgorde van het bouwen van de levels | `Python/plas_bouw.py` | `bouw`, `bouw_niveau`, `onderdelen`, `stap`, `VERSIE` |
| Bouwen in stukken, verder na een herstart, geheugen | `Python/plas/stand.py` | `Stand`, `neem`, `af`, `vol`, `geheugen` |
| Alleen bouwen wat veranderd is | `Python/plas/deel.py` | `ANDERS`, `anders`, `haal_weg` |
| Hoe gras, paden, asfalt, klinkers en tegels eruitzien | `Python/plas/ondergrond.py` | `HARD`, `ZACHT`, `hard`, `zacht` |
| Sluis: grond uit de kolk en onder de oever, dubbele huizen en kades weg | `gereedschap/grond/sluis.py`, `Python/plas/ondergrond.py` | `kolk`, `oever`, `dubbel_weg`, `sluisgras` |
| Waar gras, paden en wegen liggen (gemeentekaart) | `gereedschap/grond/vlakken.py`, `gereedschap/grond/maak_ondergrond.py` | `LAGEN`, `vlakken`, `main` |
| Zandpaden, bosgrond, zand en de tint van het gras | `gereedschap/grond/masker.py` | `_pad`, `_bos`, `_zand`, `tint` |
| Foto's voor de grond ophalen en hun kleur kiezen | `gereedschap/grond/texturen.py` | `SOORTEN`, `kleuren` |
| Lantaarns, banken, bakken, stoplichten: waar ze staan en wat je vanaf het water ziet | plas: `gereedschap/grond/straat.py`, vaarroute: `gereedschap/grond/straat_route.py`, Harderhaven: `gereedschap/grond/straat_harderhaven.py`; neerzetten: `Python/plas/straat.py` | `SOORTEN`, `zichtbaar`, `straat` |
| Oude lantaarns en bankjes uit het model van de stad halen | `gereedschap/grond/stad_dubbel.py` | `MODEL`, `weg_te_halen` |
| Hoe een lantaarn, bank of stoplicht eruitziet | `Python/plas/straat.py` (model van Fab), `gereedschap/grond/straat_vormen.py`, `gereedschap/meubels/polyhaven.py` (bank en picknicktafel) | `fab_model`, `MAAT`, `Vorm`, `lantaarn` |
| Parasols en tafels op het terras bij de molens | `gereedschap/grond/terras.py`, `gereedschap/grond/straat_vormen.py` | `parasol`; plekken in `Bron/terras.json` |
| Draaiende wieken van De Ster en De Lelie | `gereedschap/grond/molens.py`; `wieken` in `Python/plas/neerzetten.py`; `Source/VletEffect.cpp` | `TekenEffecten` |
| Haventerrein van Maasgroep 18 en Stella Maris: kademuur, bolders, hekken, plaat tussen steiger en wal | `gereedschap/haventerrein/terreinkade.py` | `wand`, `bolders`, `overgang`, `hekken` |
| Wat er op dat terrein staat: kajaks, boten op een trailer, vuurplaats, veranda, tafels, reddingsboeien | `gereedschap/haventerrein/terreinboten.py`, `gereedschap/haventerrein/terreinspullen.py` | `kajaks`, `kajak`, `dekzeil`, `trailer`, `romp`; `TAFELS`, `BANKEN`, `STRUIKEN`, `veranda`, `boei` |
| Tegels en gras op dat terrein | `Python/plas/haventerrein.py` | `erf`, `VELD`, `KLEUR` |
| Grassprieten op dat terrein: waar ze staan, en het neerzetten | `gereedschap/haventerrein/terreingras.py`, `Python/plas/haventerrein.py` | `veld`, `pollen`; `sprieten` |
| Harderhaven, zeilschool: waar gras en klinkerpaden liggen, overgetekend van de luchtfoto | `gereedschap/zeilschool/schoolgrond.py` | `TERREIN`, `PADEN`, `PLEINEN`; `verbeter` |
| Harderhaven, zeilschool: hagen, boten op de kant, hek, afdak, banken | `gereedschap/zeilschool/schoolspullen.py`; neerzetten in `Python/plas/haventerrein.py` | `HAGEN`, `VLETTEN`, `PICKNICK`; `zeilschool` |
| Harderhaven, het tonnendepot naast de zeilschool | `gereedschap/zeilschool/schooltonnen.py` | `RIJEN`, `ton` |
| Steigers: waar ze liggen, planken, palen, rechtzetten | `gereedschap/steigers/maak_steigers.py`, vorm in `gereedschap/steigers/planken.py`, recht in `gereedschap/steigers/recht.py` | `maak`, `Hout`, `zet_haaks`, `omtrek_recht` |
| Steigers: het hout in Unreal | `Python/plas/steigers.py` | `hout`, `KLEUR` |
| Steigers: waar je tegenaan vaart en waar je kunt lopen | `gereedschap/steigers/kaart.py` | `obstakels`, `loopkaart` |
| Grond onder water bij de kade van Maasgroep 18 | `gereedschap/grond/haven_nat.py` | `VAKKEN` |
| Overgang van land naar water: gras over de beschoeiing, riet ervoor, bloemen erachter | plekken en model: `gereedschap/grond/waterkant.py`; neerzetten: `Python/plas/waterkant.py` | `rand`, `kruiden`, `model`; `waterkant` |
| Waar op de plas een houten rand hoort (getekend op de kaart of aangevuld) | `gereedschap/grond/oeverrand.py` | `randlijnen`, `aangevuld`, `spelrand` |
| Harderhaven: ruige oever, bloemen, lengte van het gras en lage bosjes | `gereedschap/grond/waterkant_harderhaven.py` (`Bron/harderhaven/waterkant.json`), `gereedschap/grond/groen_buiten.py` | `oever`, `dunner_riet`; `natuurlijk`, `ruig`, `bosjes` |
| Harderhaven: struiken en begroeide dijken uit de hoogtemeting | `gereedschap/grond/groen_harderhaven.py` (`Bron/harderhaven/groenhoogte.png`), `gereedschap/grond/wal_harderhaven.py` | `kaart`, `main`; `begroeid` |
| Harderhaven: damwanden, waar het echte water begint en gazon in de achtertuinen | `gereedschap/grond/wal_harderhaven.py` (`Bron/harderhaven/wal.json`) | `voor_de_wal`, `ondiep`, `tuinen` |
| Woonboten langs de vaarroute (plek en maat; model, ramen en botsen) | `gereedschap/grond/ligplaatsen.py`, `gereedschap/grond/woonboten.py`; ramen neerzetten: `Python/plas/sier.py` | `ligplaatsen`, `boten`, `VRIJ`; `woonboot`, `hek`, `botsen` |
| Echte kleur van opvallende gebouwen langs de vaarroute (tabel) | `gereedschap/grond/gevelkleur.py` | `GEBOUWEN` |
| Ramen in de huizen langs de vaarroute | `gereedschap/grond/route_ramen.py`; neerzetten: `Python/plas/sier.py` | `losse_ramen`, `hoger` (boven twaalf lagen), `raam_in`; `sier` |
| Riet en oevergras in de verte (plas en Harderhaven) | plekken: `gereedschap/grond/oever_ver.py`; neerzetten: `Python/plas/waterkant.py` | `pollen`; `oever_ver` |
| Kattenstaart, margriet en boterbloem: vorm | `gereedschap/grond/bloemen.py` (`Bron/groei_paars.glb`, `groei_wit.glb`, `groei_geel.glb`); kleur: `Python/plas/groei.py` | `kattenstaart`, `weidebloem`; `BLOEM` |
| Riet: vorm van stengels, bladeren en pluimen | `gereedschap/grond/riet.py` (`Bron/groei_riet.glb`) | `pol`, `STENGELS` |
| Riet: kleur | `LelievletUnreal/Content/Python/plas/groei.py` | `deel_kleur`, `RIET_CODE` |
| Boomstammen in een rij rond de eilanden van de Kralingse Plas | plekken: `gereedschap/grond/boomstammen.py`; model: `gereedschap/meubels/boomstam.py`; neerzetten: `Python/plas/boomstammen.py` | `LIJNEN`, `leg`, `hoogste`; `verweer`; `boomstammen` |
| Lijn met witte ballen om het zwemwater | `gereedschap/grond/zwemlijn.py`; neerzetten: `Python/plas/straat.py` | `LIJNEN`, `modellen` |
| Strand en oever van de eilanden die vlak het water in lopen | `gereedschap/grond/strand.py` | `bij_strand`, `bij_eiland`, `ondiep` |
| Houten beschoeiing: planken, palen en dekplank, op de plas en de vaarroute | plekken en modellen: `gereedschap/grond/beschoeiing.py`; neerzetten: `Python/plas/beschoeiing.py` | `model`, `stukken`; `beschoeiing` |
| Struiken langs de waterkant, volle wilgen en elzen tot in het water, het eiland voor de Maasgroep | `gereedschap/grond/struiken.py` | `SOORTEN`, `plekken`; `KROON`, `kronen`; `EILAND`, `eiland`; `TONG`, `lage_rand` |
| De Bootjes die in Harderhaven afgemeerd liggen | `Python/plas/neerzetten.py` | `havenvletten`, `_bootje` |
| Regels voor de naam en het nummer van je vlet, wat er te doen is | `eigen/ontvangst.cpp` | `bootnaam_oordeel`, `nummer_mag`, `ontvang`, `wijzig` |
| Mijn Vlet: het formulier en het paspoort | `spel/vlet_scherm.cpp`, uiterlijk in `spel/vlet_kaarten.cpp` | `teken_formulier`, `teken_paspoort`, `klopt` |
| Jouw zeiler: het scherm | `spel/zeiler_scherm.cpp` | `vakken`, `doe` |
| Jouw zeiler: welke kleuren er zijn | `eigen/zeiler.h`, `eigen/zeiler.cpp` | `HUID`, `HAAR`, `STOF`, `willekeurig`, `tint` |
| Je eigen naam op de boeg | `eigen/naam_plaat.cpp` | `beeld`, `vorm` |
| Je eigen nummer in het zeil | `eigen/zeilnummer.cpp` | `zet` |
| Je profiel bewaren (`Saved`), camera en foto's (`-vletfoto`) | `Source/VletEigen.cpp` | `LeesEigen`, `BewaarEigen`, `KijkEigen`, `EigenFotos` |
| Je vlet en je zeiler verven in Unreal | `Source/VletEigenVerf.cpp` | `VerfEigen`, `VerfVlet`, `KleedZeiler` |
| De vlet en de kleren van een andere speler in Unreal | `Source/VletUiterlijk.cpp` | `TekenUiterlijk` |
| Schade: hoe hard je ergens tegenaan kwam, klap of langsschuren | `eigen/schade_meter.cpp` | `contact`, `stap`, `haal` |
| Schade: wat een klap aanricht, uitleg in beeld, verbrande verf | `eigen/schade_regels.cpp` | `verwerk`, `niveau`, `uitleg`, `verbrand` |
| Schade: een oude kale plek zoals op de reservevlet | `eigen/schade_regels.cpp` | `oude_schram` |
| Schade: meeluisteren in het spel, vuil, vaaruren, wie iets overhoudt | `spel/vlet_schade.cpp` | `begin`, `na_stap`, `verder`, `demo` |
| Schade: alle plekken en deuken van een boot, heet stoken en kloppen | `eigen/boot_schade.cpp` | `neem_over`, `bewaar`, `raak`, `stook`, `sla` |
| Schade: het vel over de romp en de plaatjes voor Unreal | `eigen/schade_vel.cpp` | `maak_vel`, `teken`, `beeld` |
| Deuken in de romp duwen | `eigen/romp_vorm.cpp` | `kuilen`, `duw`, `vervorm`, `op_huid` |
| De vorm van de romp inlezen en erop mikken | `eigen/romp.cpp` | `lees_glb`, `onder`, `raak`, `buitenkant` |
| Klussen: een plek schuren, wassen, spoelen, drogen en verven | `eigen/klus_plek.cpp`, vorm van de kras in `eigen/klus_vorm.cpp` | `werk`, `wacht`, `nodig`, `bezwaar`, `opdracht`, `vorm_van` |
| Klussen: welke spullen er zijn, met hun toets en kleur | `eigen/klus_spullen.cpp` | `SPUL`, `korrel_tip` |
| Schade in Unreal: krassen, deuken en vuil tekenen | `Source/VletSchade.cpp`, foto's (`-schadefoto`) in `Source/VletSchadeFoto.cpp` | `TekenLaag`, `BuigRomp`, `WerkSchade`, `SchadeFotos` |
| Hoe kapotte lak, schuurplekken, natte verf en vuil eruitzien | `Python/plas/schade.py` | `KLEUR`, `RUW`, `GLOED`, `DEKKING`, `VUIL` |
| Klussen in Unreal: verfhoek, handen, stof, geluid, toetsen, camera | `Source/VletKlus.cpp` | `MaakKlus`, `TekenKlus`, `SpeelKlus`, `LeesKlus` |
| Klussen: foto's (`-klusfoto`) | `Source/VletKlusFoto.cpp` | `KlusFotos` |
| Klussen met de controller | `spel/pad.cpp` | `klussen` |
| Schade in Godot meten, om naast de C++ te leggen | `gereedschap/meet_schade.gd` | |
| Botenhelling: de kar op de rails, hoe zwaar hij trekt | `helling/kar.cpp` | `nodig`, `rij`, `gelicht`, `boven_de_kar` |
| Botenloods: de kar los over het erf, waar hij past, parkeren | `helling/erf.cpp` | `past`, `rij`, `parkeer`, `op_rails`, `haal` |
| Helling en loods: scouts die komen helpen | `helling/hulp.cpp` | `roep`, `naar_huis`, `verder` |
| Scouts aan wal bij Maasgroep 18 en Stella Maris: waar ze zitten, kletsen en lopen, waar ze naar kijken en wanneer ze zwaaien | `helling/thuis.cpp`, neerzetten in `spel/scouts_aan_wal.cpp` | `THUIS`, `leef`, `klets`, `let_op`, `zet_thuis`, `kijk_rond`; test `spel/test_walscouts.cpp` |
| Hozen in beeld: scheppen, tillen en aan lij overboord gooien; wie het doet | `spel/hozer.cpp`, wanneer in `spel/hoos_beeld.cpp`; de puts uit de romp: `gereedschap/wrikriem.py` (na export.gd) | `volg`, `schep`, `teken_hozen`, `puts_rust`; test `spel/test_hozen.cpp` |
| Iemand pakt de hendel als het zwaard op of neer gaat | `spel/zwaardhand.cpp`, wie en wanneer in `spel/zwaard_beeld.cpp` | `Zwaardhand::volg`, `pak`, `teken_zwaardhand`, `middelste`; test `spel/test_zwaardhand.cpp` |
| De bemanning hangt de stootwillen buiten en haalt ze binnen; ergens bij reiken vanaf de bank | `spel/stootwillen.cpp`, wie welke in `spel/stootwil_beeld.cpp`, reiken in `spel/reiker.cpp`; het losse model: `gereedschap/wrikriem.py` | `Stootwillen::volg`, `til`, `teken_stootwillen`, `Reiker::reik`; test `spel/test_stootwillen.cpp` |
| De hand van de stuurman aan de helmstok, ook als die ver opzij staat | `spel/stuurhand.cpp` | `Stuurhand::volg`; test `spel/test_bemanning.cpp` |
| Bemanning kijkt naar een andere boot die dichtbij komt, en een van de maten zwaait | `spel/buurboot.cpp`, `spel/bemanning.cpp`, `wal/lijf_groet.cpp` | `zoek_buur`, `Bemanning::groet`, `Lijf::groet`; test `spel/test_groet.cpp` |
| Een scout pakt je lijn aan als je aanlegt | `helling/lijn_aan.cpp`, wanneer in `spel/scouts_aan_wal.cpp`, hurken in `wal/lijf_verzet.cpp` | `pak_lijn`, `lijn_klaar`, `hand_aan_lijn`, `vraag_lijn`, `hurk` |
| Loods: de scouts die er altijd klussen, hun karweien en wat ze zeggen | `helling/klussers.cpp` | `VAST`, `PRAAT`, `karweien`, `kies` |
| Loods: oude schrammen op de reservevlet, bewaren wat er te klussen is, de scouts neerzetten | `spel/vlet_loods.cpp`, in Unreal `Source/VletLoods.cpp` | `OUD`, `schrammen`, `neem_over`, `zet_scouts`, `TekenLoods` |
| De steigers van Maasgroep 18 en van de zeilschool in Harderhaven: welke boten er liggen, waar, en hun lijnen | `spel/ligplaatsen.h`, `spel/ligplaatsen.cpp` | `BOXEN`, `SCHOOLBOXEN`, `box`, `hoort_er`, `deinen` |
| Beginnen op een plek uit het menu, in je zeilboot of een motorboot | `spel/startplek.cpp`, plekken in `spel/gebied.h`; menu: `Source/VletKeuzes.cpp`, `Source/VletGebied.cpp`; test `spel/test_startplek.cpp` | `begin_op`, `KiesBoot`, `MotorNu`, `KiesPlek`, `BeginPlek` |
| Beginnen op de steiger, en van daar in een andere boot stappen | `spel/steiger_begin.cpp` | `leg_klaar`, `naar_steiger`, `stap_in`, `neem` |
| Die boten tekenen, de camera bij het begin, en foto's ervan (`-steigerfoto`) | `Source/VletSteiger.cpp` | `TekenLigplaatsen`, `KijkSteiger`, `SteigerFotos` |
| Over de buitentrap naar het balkon van het hoofdgebouw lopen: vloer, reling, bocht van de trap | `helling/balkon.cpp`, `helling/balkon.h` | `vloer`, `mag`, `loop`, `langs` |
| Bamischijven: pakken bij de frituurpan, opladen, gooien, je arm, plons, tip, samen zeilen | `spel/frituur.cpp`, `spel/frituur.h`; de server in `net/server_spullen.cpp` | `bedien`, `beweeg`, `maak_wereld`, `tips`, `oude_worpen`; tests `spel/test_frituur.cpp`, met vier spelers `spel/test_samen_frituur.cpp` |
| Hoe een bamischijf vliegt, waar hij op valt en hoe lang de vlek blijft | `spel/bamibaan.cpp`, `spel/bamibaan.h` | `snelheid`, `raak`, `ligt` |
| Schijven en vlekken tekenen, en foto's ervan (`-bamifoto`) | `Source/VletFrituur.cpp`, `Source/VletFrituur.h` | `TekenBami`, `BamiFotos` |
| De buitentrap, het balkon, de frituurpan en de bamischijf maken; hoe hoog alles daar is (opnieuw draaien als de haven of een boot verandert) | `gereedschap/balkon/maak_balkon.py`, `gereedschap/balkon/bami.py`, `gereedschap/balkon/hoogtes.py` | |
| Ruilen met de reservevlet, en de boot die je liet staan | `spel/tweede_boot.cpp` | `wissel`, `stap_in`, `herstel`, `zet_boot` |
| Helling en loods: om muren en boten heen lopen | `helling/weg.cpp` | `rooster`, `pad` |
| Helling en loods: plekken, muren en de deur | `helling/terrein.cpp`, de muren uit Godot met `gereedschap/helling_muren.gd` | `geblokt`, `vloer`, `muur` |
| Helling en loods in het spel: boot op de kar, droog, RIB opzij | `spel/vlet_helling.cpp` | `stap`, `probeer_vast`, `zet_boot`, `kleed`, `ruim_rib` |
| Helling en loods: wat de toets Gebruiken (E) doet, tips in beeld | `spel/helling_doen.cpp` | `wat_kan`, `gebruik`, `bedien`, `tips` |
| Helling en loods: waar kar, deuren, touw en helpers staan | `spel/helling_beeld.cpp` | `maak_beeld`, `maak_touw`, `pak_vast`, `zet_mij`, `zet_helpers` |
| Handen op het touw: armen buigen | `wal/lijf_greep.cpp` | `grijp`, `reik`, `buig_arm`, `zoek_gewrichten` |
| Helling en loods in Unreal: tekenen, lampen, camera, foto's (`-loodsfoto`) | `Source/VletHelling.cpp` | `MaakHelling`, `TekenHelling`, `HellingFotos` |
| Botenloods en helling: het gebouw als model, de oude eruit knippen | `gereedschap/loods/maak_loods.py` | `oud`, `meld`, `main` |
| Botenloods van binnen: vloer, wanden, staal, ramen, deuren | `gereedschap/loods/binnenkant.py` | `wanden`, `staal`, `raam`, `glasdeur` |
| Botenloods: werkbank, riemen, masten, zeilzakken, lampen, schoolbord | `gereedschap/loods/inboedel.py`, de foto's en bordjes in `gereedschap/loods/platen.py` | `werkbank`, `riemen`, `onder_plafond`, `bord` |
| Botenloods: gereedschap, zwemvesten, laarzen, kratten | `gereedschap/loods/spullen.py` | `SPUL`, `matrix` |
| Botenloods van buiten, het beton en de rails van de helling, deuren, botenkar, bokken | `gereedschap/loods/buitenkant.py` | `gevel`, `pui`, `talud`, `deur`, `kar`, `wiel` |
| Botenloods: kleuren van alle verf | `gereedschap/loods/bouwer.py` | `VERF`, `PLAAT` |
| Botenloods: materialen in Unreal, vuil en algen | `Python/plas/loods.py` | `STOFFEN`, `VUIL`, `stof`, `glas` |
| Klussen in de loods: beginnen, stoppen, rondkijken, waar de spullen liggen, geluid | `spel/vlet_klus.cpp` | `pak_op`, `stop`, `neem_invoer`, `LIGT`, `klank` |
| Klussen: wat elk gereedschap doet, tips en opdrachten in beeld | `spel/klus_doen.cpp` | `werk`, `doe_plek`, `doe_deuk`, `doe_gaaf`, `zet_stand` |
| Klussen: één plek zelf, daarna doet de leiding de rest van die soort (toets L, vierkantje) | `spel/klus_hulp.cpp`, `BootSchade::leiding` | `zelf_klaar`, `aanbod`, `roep_leiding`, `week_verder` |
| Radio in de loods: nummers, aan en uit (M, N, of bij de radio zelf), hoe hard en wanneer dof | `spel/klus_radio.cpp`, `Source/VletRadio.cpp`; nummers maken: tools/geluid/radio.py; het model: `gereedschap/loods/spullen.py` | `RADIO_NUMMERS`, `radio_verder`, `raak_radio`, `SpeelRadio` |
| Klussen: waaraan, je eigen vlet, de reservevlet of het houtwerk; omdraaien | `spel/klus_waar.cpp` | `kies_waar`, `stand_van`, `draai_om` |
| Klussen: wat Unreal ervan tekent en laat horen | `spel/klus_beeld.h` | `KlusBeeld`, `KlusStand`, `KlusGeluid` |
| Klussen: het scherm met vizier, spullen en stappen | `spel/klus_hud.cpp` | `klus_scherm` |
| Klussen: je handen, kwast dopen, hamerslag, stof | `spel/klus_hand.cpp` | `KlusHand`, `verder`, `stuif`, `maak` |
| De giek en de riem in de loods waar je aan kunt klussen | `eigen/loods_hout.cpp` | `HOUT_INFO`, `hout_vorm`, `oud_hout` |
| Verfhoek, gereedschap en handen uit Godot halen | `gereedschap/export/klussen.gd` | `klussen` |
| Kar, schuifdeuren, bok en vloernummers uit Godot halen | `gereedschap/export/loods.gd` | `loods` |
| Zeilnummer op het grootzeil | `gereedschap/zeildoek.py` | `teken`, `losse_cijfers` |
| Naden, latten, hoeken en lelie op het zeil | `gereedschap/zeildoek.py` | `NADEN`, `LATTEN`, `banen`, `latzak`, `hoeklap`, `lelie` |
| Model van de vlet uit Godot halen | `gereedschap/export/vlet.gd` | `boot`, `scharnieren`, `namen` |
| Model van de lelieschouw uit Godot halen, waar zijn bemanning zit | `gereedschap/export/schouw.gd`, `gereedschap/export_schouw.gd` | `scharnieren`, `ANDERS` |
| Houdingen van de stuurman uit Godot halen | `gereedschap/export/stuurman.gd` | `kant` |
| Bewegingen te voet uit Godot halen | `gereedschap/export/te_voet.gd` | `te_voet` |
| Modellen en ligplaatsen van de motorboten uit Godot halen | `gereedschap/export/motorboten.gd` | `motorboten` |
| Jeugdbestuursbootje: van Victors model naar het spel, met maten, gewicht en ligplaats | `gereedschap/jeugd/maak_jeugd.py` | `LENGTE`, `PLAATS`, `DELEN` |
| Maten en proefvaarten van de motorboten uit Godot halen | `gereedschap/meet_motorboten.gd` | `_vaar`, `_sleep_vaart` |
| Loopkaart uit Godot halen | `gereedschap/export/lopen.gd` | `lopen` |
| Bootjes van de zeilschool uit Godot halen | `gereedschap/export/bootjes.gd` | `bootjes` |
| Harderhaven uit Godot halen (`--kaart=harderhaven`) | `gereedschap/export/gebied_vaart.gd` | |
| Haven en jachthavens uit Godot halen | `gereedschap/export/haven.gd` | `haven` |
| Oever, sluizen en bruggen van de vaarroute uit Godot halen | `gereedschap/export_route.gd` | |
| Land, huizen en bomen langs de vaarroute uit Godot halen | `gereedschap/export/route.gd` | `route` |
| Lampen van de sluizen uit Godot halen | `gereedschap/export/route_sluis.gd` | `sluis` |
| Boeien, lessteiger en doelpijl maken | `gereedschap/export/les.gd` | `les` |
| Huizen en skyline uit Godot halen | `gereedschap/export/stad.gd` | `stad`, `gevel` |
| Bodem en bomen uit Godot halen | `gereedschap/export/natuur.gd` | `grond`, `bomen` |
| Zeilkracht, romp, wind, golven (natuurkunde) | de Godot-code, zie onder "Berekening" | |
| Foto's maken en fps meten | `Source/VletProefvaart.cpp`, van de lessen `Source/VletLessen.cpp` | `Proefvaart`, `LesFotos` |
| Foto's van juichen en van de drenkeling die aan boord klimt (`-reddingfoto`) | `Source/VletRedding.h` | `Foto` |
| Onderdelen uitzetten om te meten (`-zonder=`), dure schaduwen | `Source/VletMeten.cpp` | `Zonder`, `ZonderNu`, `SchaduwLijst` |
| Meten wat elke instelling en elk onderdeel kost, in een rit (`-fpsproef`) | `Source/VletFpsProef.cpp` | `Proeven`, `FpsProef`, `FpsWeg` |

`Source/` is `LelievletUnreal/Source/LelievletUnreal/`, `Python/` is `LelievletUnreal/Content/Python/`, `spel/` is `zeilkern/spel/`, `lessen/` is `zeilkern/lessen/`, `wedstrijd/` is `zeilkern/wedstrijd/`, `boten/` is `zeilkern/boten/`, `wal/` is `zeilkern/wal/`, `route/` is `zeilkern/route/`, `net/` is `zeilkern/net/`, `eigen/` is `zeilkern/eigen/`, `helling/` is `zeilkern/helling/`, `helling/` is `zeilkern/helling/`.

## Hoe het samenhangt

    Godot-spel -- gereedschap/export.gd --> LelievletUnreal/Bron -- plas_bouw.py --> level in Unreal
    Godot-spel -- gereedschap/gd2cpp.py --> zeilkern/bron --> zeilkern/spel (VletSpel) --> VletPawn tekent

Alle bestanden per map, met een regel uitleg, staan in [`BESTANDEN.md`](BESTANDEN.md).

## Afspraken

- Eén onderwerp per bestand, met bovenaan één regel die zegt waar het over gaat.
- Hooguit 300 regels. Wordt het langer, knip het dan op.
- Nieuw bestand? Zet het in deze index, met de belangrijkste functie erbij, en in `BESTANDEN.md`. Draai `sh unreal/controle.sh`; die keurt het af als er iets ontbreekt.
