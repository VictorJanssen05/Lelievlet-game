"""Bouwt de levels (Kralingse Plas en Harderhaven) en de losse delen van de boten, uit de bestanden in de map Bron.

Opnieuw bouwen kan in Unreal onder Output Log > Python:  import plas_bouw; plas_bouw.start()
Alle posities in scene.json zijn in meters in de assen van het spel: x = oost, y = omhoog, z = zuid.
De boot, de zeilen en het water zet de C++-code neer (Source/LelievletUnreal/Vlet*.cpp); hier staan alleen hun modellen en materialen klaar.
De onderdelen staan in de map plas hiernaast; hier staat de volgorde.
"""
import json
import os
import shutil
import time

import unreal

from plas.assen import Assen
from plas import deel, loods, sluis
from plas.basis import BRON, LOG, MAP, PROJECT, eal, probeer, zeg
from plas.bootverf import bekleed, bootkleur, romplak
from plas.eigen import eigen
from plas.groei import planten
from plas.gevel import gevels, verf_stad
from plas.haven import jachtboten, spetters
from plas.haventerrein import haventerrein, zeilschool
from plas.inlezen import bewaar_als, mesh, mesh_eens, nanite, opname, plaatje
from plas.kaartgrond import kaartgrond, verf_grond
from plas.keur import zonder_nanite
from plas.materialen import lijnen_dikker
from plas.neerzetten import bomen, bos_route, havenvletten, licht, struiken_route, wieken, zet, zet_model
from plas.ondergrond import ondergrond
from plas.sier import sier
from plas.steigers import lessteiger, steigers
from plas.stand import VERDER, Stand
from plas.motorverf import motorverf
from plas.straat import straat
from plas.vlaggen import vaantje, vlaggen
from plas.water import water
from plas.zeildoek import MAAT, zeildoek

VERSIE = 50      # hoger maken als de scène opnieuw gebouwd moet worden
GEBIEDEN = (("", "Kralingse_Plas"), ("harderhaven", "Harderhaven"))      # map in Bron en naam van het level, zoals in zeilkern/spel/gebied.h
ZEILBOOT = ("vlet_", "schouw_", "bootje_")
MOTORBOOT = ("rib_", "baldur_", "thor_", "whaly_", "animal_", "avontuur_")
# alleen op de Kralingse Plas; Harderhaven heeft zijn eigen grove grond. kaartgrond en gevels zijn materialen, die komen voor de modellen zelf
OP_DE_PLAS = {"ondergrond": ondergrond, "kaartgrond": kaartgrond, "gevels": gevels, "wieken": wieken, "planten": planten}
MERK = os.path.join(PROJECT, "Saved", "scene_versie.txt")


def bouw(mag_herstarten=False):
    """Bouwt wat er nog niet staat (plas/stand.py). Geeft True als alles geweest is, en False als Unreal eerst opnieuw moet starten."""
    stand = Stand(VERSIE, mag_herstarten)
    if os.path.exists(LOG) and not stand.verder:
        os.remove(LOG)
    zeg(("verder in " if stand.verder else "") + "Unreal " + unreal.SystemLibrary.get_engine_version())
    assen = Assen(mesh("ijk"))
    anders = deel.anders(gebouwd(), VERSIE)      # None: alles
    if anders is not None:
        zeg("deelbouw: " + ", ".join(sorted(anders)))
        deel.modellen_houden()
    scenes = []
    for gebied, _ in GEBIEDEN:
        with open(os.path.join(BRON, gebied, "scene.json"), encoding="utf-8") as f:
            scenes.append(json.load(f))
        scenes[-1]["bladtint"] = scenes[0]["bladtint"]
        scenes[-1]["gebied"] = gebied
    for (gebied, naam), s in zip(GEBIEDEN, scenes):
        if not bouw_niveau(gebied, MAP + "/" + naam, s, assen, stand, anders):
            return False
    gegevens_mee()
    unreal.EditorLoadingAndSavingUtils.save_dirty_packages(True, True)
    fout = stand.s["mislukt"]
    stand.einde()
    if fout:
        zeg("NIET KLAAR: %d onderdelen mislukt: %s" % (len(fout), ", ".join(fout)))
        return True
    os.makedirs(os.path.dirname(MERK), exist_ok=True)
    with open(MERK, "w") as f:
        f.write(str(VERSIE))
    zeg("scene staat")
    return True


def onderdelen(gebied, s):
    """Alles wat in een vaargebied gebouwd wordt, op volgorde; zie stap(). Wat de C++-code overal gebruikt (vlet, water, geluid), hoort bij het eerste."""
    def alles(*voor):
        return [os.path.join(gebied, n).replace(os.sep, "/") for d in s["bestanden"] if d.startswith(voor) for n in s["bestanden"][d]]

    lijst = alles(*ZEILBOOT, *MOTORBOOT, "les_", "loods_", "ponton_")
    lijst += ["bootjes"] if gebied else ["zeildoek", "eigen", "water", "geluid", "gevels"]
    lijst += ["licht"] + alles("stad_") + [n for n in alles("haven") if "haven_vlet_" not in n] + [(gebied + "/" if gebied else "") + "steigers"] + alles("jachtboten") + sorted({q[0] for q in s["haven_vletten"]}) + (alles("grond") + ["harderhaven/grond_ver", "harderhaven/zeilschool"] if gebied else ["haventerrein", "ondergrond", "grond_ver"])
    return lijst + ["bomen", "sier", "straat"] + ([] if gebied else ["wieken", "planten", "kaartgrond", "struiken_route", "bos_route", "route_rand", "route_bruggen"] + achterhuizen()) + alles("route_", "sluis_") + ["start"]


def achterhuizen():
    """De huizen verder van de vaarroute en de woonboten (gereedschap/grond/achterhuizen.py en woonboten.py); hoeveel bestanden het zijn, hangt af van het gebied."""
    return sorted(n[:-len(".glb")] for n in os.listdir(BRON) if n.startswith(("route_huizen_", "route_woonboten")) and n.endswith(".glb"))


def bouw_niveau(gebied, pad, s, assen, stand, anders=None):
    """Een vaargebied, of alleen wat er anders is (plas/deel.py). Geeft False als het geheugen vol raakt; dan is alles tot daar opgeslagen."""
    te_doen = [n for n in onderdelen(gebied, s) if stand.moet_nog(gebied + "|" + n) and deel.raakt(anders, gebied + "|" + n)]
    if not te_doen:
        return True
    niveau = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if eal.does_asset_exist(pad):
        niveau.load_level(pad)
    elif not niveau.new_level(pad):
        raise RuntimeError("nieuw level maken lukte niet: " + pad)
    if not stand.al_begonnen(gebied):
        if anders is None:
            acteurs = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
            acteurs.destroy_actors([a for a in acteurs.get_all_level_actors() if not isinstance(a, (unreal.WorldSettings, unreal.Brush))])
        else:
            deel.haal_weg(te_doen)
        stand.level_leeg(gebied)
    with unreal.ScopedSlowTask(len(te_doen), "%s bouwen..." % os.path.basename(pad)) as balk:
        balk.make_dialog(False)
        for n in te_doen:
            if stand.vol():
                return False
            balk.enter_progress_frame(1, "Bezig met: " + n)
            if stand.neem(gebied + "|" + n):
                if stand.opnieuw():
                    deel.haal_weg([n])
                stand.af(gebied + "|" + n, probeer(n, stap, n, s, assen) is not None)
    probeer("schaduw nakijken", zonder_nanite, os.path.basename(pad))
    zeg("level %s staat: %d onderdelen" % (os.path.basename(pad), len(onderdelen(gebied, s))))
    return True


def gegevens_mee():
    """De losse versie heeft geen map Bron: zet wat het spel zelf leest in Content/Data, dat gaat mee."""
    doel = os.path.join(PROJECT, "Content", "Data")
    os.makedirs(doel, exist_ok=True)
    for naam in ("lelievlet.json", "vlet_physics.json", "lelieschouw.json", "schouw_physics.json", "plas.json", "vlet_huid.json", "kielzog.json", "kielzog.bin"):
        shutil.copyfile(os.path.join(PROJECT, "..", "..", "data", naam), os.path.join(doel, naam))
    for naam in ("wsa1.json", "wsa2.json", "wsa3.json", "wsa4.json", "oorzaken.json", "ponton.json"):
        shutil.copyfile(os.path.join(PROJECT, "..", "..", "data", "leerlijn", naam), os.path.join(doel, naam))
    banen = os.path.join(PROJECT, "..", "..", "data", "courses")
    for naam in os.listdir(banen):
        if naam.startswith(("t1_", "t2_")):
            shutil.copyfile(os.path.join(banen, naam), os.path.join(doel, naam))
    for naam in ("graskaart.bin", "grasstrook.bin", "vlet.json", "schouw.json", "scene.json", "route.json", "route.bin", "stuurman.bin", "schouw_stuurman.bin", "loopkaart.bin", "groeikaart.bin", "motorboot_beeld.json", "motorboten.json", "te_voet.json", "te_voet.bin", "naamplaat.bin", "cijfers.bin", "vlet_romp.glb", "zeil_groot_bb.png", "zeil_groot_sb.png"):
        shutil.copyfile(os.path.join(BRON, naam), os.path.join(doel, naam))
    os.makedirs(os.path.join(doel, "harderhaven"), exist_ok=True)
    for bron, naam in ((BRON, "scene.json"), (BRON, "loopkaart.bin"), (BRON, "groeikaart.bin"), (BRON, "graskaart.bin"), (BRON, "motorboot_beeld.json"), (os.path.join(PROJECT, "..", "..", "data"), "kaart.json")):
        shutil.copyfile(os.path.join(bron, "harderhaven", naam), os.path.join(doel, "harderhaven", naam))
    shutil.copytree(os.path.join(BRON, "menu"), os.path.join(doel, "menu"), dirs_exist_ok=True)
    shutil.copytree(os.path.join(PROJECT, "..", "..", "data", "naamfilter"), os.path.join(doel, "naamfilter"), dirs_exist_ok=True)


def stap(n, s, assen):
    naam = os.path.basename(n)      # zonder de map van het gebied
    if n == "licht":
        licht(s, assen)
    elif n == "start":
        p = s["start"]["plek"]
        zet(unreal.PlayerStart, assen.punt([p[0], 2.0, p[2]]), naam="Start")
    elif n == "bomen":
        bomen(s, assen)
    elif n in OP_DE_PLAS:
        OP_DE_PLAS[n](assen)
    elif n == "struiken_route":
        struiken_route(s, assen)
    elif n == "bos_route":
        bos_route(s, assen)
    elif n == "sier":
        sier(s["gebied"], assen)
    elif n == "straat":
        straat(s["gebied"], assen)
    elif n == "water":
        m = mesh("water")
        nanite(m, False)
        m.set_material(0, water(assen))
        bewaar_als(m, "water")
    elif n == "geluid":
        for naam in ("wind", "water", "bots_zacht_1", "bots_zacht_2", "bots_zacht_3", "bots_hard_1", "rib_laag", "rib_hoog", "diesel_klein", "hoorn_klein", "diesel_groot_laag", "diesel_groot_hoog", "hoorn_groot",
                     "klus_schuren", "klus_spons", "klus_kwast", "klus_brander", "klus_hamer_1", "klus_hamer_2", "klus_hamer_3", "klus_hamer_4", "klus_bel_1", "sluis_water", "sluis_deur", "sluis_klap_1", *(f"stap_{grond}_{nr}" for grond in ("hout", "steen", "gras") for nr in range(1, 5))):
            opname(naam, not naam.startswith(("bots_", "klus_hamer", "klus_bel", "sluis_klap", "stap_")))
    elif n == "zeildoek":
        for naam in MAAT:
            for kant in ("_bb", "_sb"):
                zeildoek(naam + kant)
        for bestand in os.listdir(BRON):      # het grootzeil met het nummer van elke boot (gereedschap/zeildoek.py)
            if "zeil_groot_" in bestand and "_nr" in bestand:
                plaatje(bestand[:-len(".png")])
        bootkleur()
        romplak(assen)
        spetters()
        vlaggen()
    elif n == "eigen":
        eigen()
    elif n == "bootjes":      # witte zeilen, het grootzeil met het nummer van elk Bootje
        for bestand in os.listdir(os.path.join(BRON, "harderhaven")):
            if bestand.startswith("bootje_zeil_"):
                plaatje("harderhaven/" + bestand[:-len(".png")])
    elif naam.startswith(ZEILBOOT):
        m = mesh(n)
        if n != "vlet_lijn":      # lijnen worden uitgerekt en zijn te dun voor nanite
            probeer("nanite " + n, nanite, m)
            lijnen_dikker(m, n)
            bekleed(m, naam)
            vaantje(m)
        bewaar_als(m, naam.removeprefix("vlet_"))
    elif naam.startswith(MOTORBOOT):      # motorboten, elk deel los
        m = mesh(n)
        if n.endswith("_touw"):
            lijnen_dikker(m, n)
        else:      # ook de kleine delen: Unreal kan maar weinig losse schaduwen zonder nanite aan
            probeer("nanite " + n, nanite, m, not n.endswith("_glas"))      # doorzichtig kan niet met nanite
            probeer("lak " + n, motorverf, m, naam)
        bewaar_als(m, naam)
    elif n == "route_sluis" or n.startswith("route_kade_"):
        sluis.kade(n, assen)
    elif n.startswith(("sluis_deur_", "sluis_schuif_", "sluis_kolk_")):
        bewaar_als(sluis.beweegt(n, assen), n)
    elif n.startswith(("loods_", "haven_loods")):      # de botenloods en de helling, en wat je bij het klussen vasthoudt
        loods.stap(n, assen)
    elif naam.startswith(("les_", "sluis_", "ponton_")):      # boeien en steigers van een les, lampen van een sluis, de oefenpontons; de C++-code zet ze neer
        m = mesh(n)
        if naam.startswith("ponton_"):
            probeer("nanite " + n, nanite, m)
        if n in ("les_dek", "les_paal"):
            lessteiger(m, n, assen)
        bewaar_als(m, naam)
    elif n in ("haven_0", "haventerrein"):      # de grond zit in haven_0
        haventerrein(n, s, assen)
    elif naam == "zeilschool":
        zeilschool(n, s, assen)
    elif naam == "steigers":
        steigers(n, assen)
    elif naam == "jachtboten":
        jachtboten(mesh(n), n, assen)
    elif n == "haven_boten":
        m = mesh(n)
        probeer("lak " + n, motorverf, m, n)
        probeer("nanite " + n, nanite, m)
        zet_model(m, n)
    elif n.startswith("haven_vlet_"):
        probeer("lak " + n, bekleed, mesh_eens(n), n)
        vaantje(mesh_eens(n))
        havenvletten(n, s, assen)
    else:
        m = mesh(n)
        if n.startswith(("route_", "harderhaven/grond")):
            verf_grond(m)
        if naam.startswith(("stad_", "route_")):
            verf_stad(m)
        probeer("nanite " + n, nanite, m)
        zet_model(m, n)
    return True


def gebouwd():
    """De versie van de levels die er nu staan, of None als er (nog) geen hele levels zijn."""
    if not all(eal.does_asset_exist(MAP + "/" + n) for _, n in GEBIEDEN):
        return None
    try:
        with open(MERK) as f:
            return int(f.read())
    except (OSError, ValueError):
        return None


def nodig():
    """Staat de scène er nog niet, of is hij van een oudere versie?"""
    versie = gebouwd()
    return versie is None or versie < VERSIE


def start(daarna=None):
    """Wacht tot de editor helemaal open is en begint dan."""
    stand = {"n": 0}

    def tik(_dt):
        stand["n"] += 1
        if stand["n"] < 60:
            return
        unreal.unregister_slate_post_tick_callback(greep)
        if probeer("bouwen", bouw, daarna is not None) is None and os.path.exists(VERDER):
            os.remove(VERDER)      # een fout buiten de onderdelen gaat niet over door opnieuw te starten
        if daarna:
            sluit_straks(daarna)

    greep = unreal.register_slate_post_tick_callback(tik)


def sluit_straks(sluit):
    """Sluit als de Editor weer een tijdje gedraaid heeft: pas dan vinkt Unreal op nieuwe materialen aan dat Nanite ze gebruikt. Zonder dat vinkje
    is het model in het spel grijs of weg, dus daarna nog een keer opslaan."""
    stand = {"n": 0, "begin": time.monotonic()}

    def tik(_dt):
        stand["n"] += 1
        if stand["n"] >= 120 and time.monotonic() - stand["begin"] > 15.0:
            unreal.unregister_slate_post_tick_callback(greep)
            unreal.EditorLoadingAndSavingUtils.save_dirty_packages(True, True)
            sluit()

    greep = unreal.register_slate_post_tick_callback(tik)
