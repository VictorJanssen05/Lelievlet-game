"""Bouwt het level van de Kralingse Plas en de losse delen van de vlet, uit de bestanden in de map Bron.

Opnieuw bouwen kan in Unreal onder Output Log > Python:  import plas_bouw; plas_bouw.start()
Alle posities in scene.json zijn in meters in de assen van het spel: x = oost, y = omhoog, z = zuid.
De boot, de zeilen en het water zet de C++-code neer (Source/LelievletUnreal/Vlet*.cpp); hier staan alleen hun modellen en materialen klaar.
De onderdelen staan in de map plas hiernaast; hier staat de volgorde.
"""
import json
import os
import shutil

import unreal

from plas.assen import Assen
from plas.basis import BRON, LOG, MAP, NIVEAU, PROJECT, eal, probeer, zeg
from plas.inlezen import bewaar_als, mesh, nanite, opname, plaatje
from plas.materialen import bootkleur, doorschijnend, lijnen_dikker
from plas.neerzetten import bomen, licht, zet, zet_model
from plas.water import water

VERSIE = 29      # hoger maken als de scène opnieuw gebouwd moet worden
MERK = os.path.join(PROJECT, "Saved", "scene_versie.txt")


def bouw():
    if os.path.exists(LOG):
        os.remove(LOG)
    zeg("Unreal " + unreal.SystemLibrary.get_engine_version())
    with open(os.path.join(BRON, "scene.json"), encoding="utf-8") as f:
        s = json.load(f)
    niveau = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if eal.does_asset_exist(NIVEAU):
        niveau.load_level(NIVEAU)
        acteurs = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        acteurs.destroy_actors([a for a in acteurs.get_all_level_actors() if not isinstance(a, (unreal.WorldSettings, unreal.Brush))])
    elif not niveau.new_level(NIVEAU):
        raise RuntimeError("nieuw level maken lukte niet")
    assen = Assen(mesh("ijk"))
    b = s["bestanden"]
    vlet = [n for d in b if d.startswith(("vlet_", "schouw_")) for n in b[d]]
    stappen = vlet + [n for d in b if d.startswith(("rib_", "baldur_", "thor_", "les_")) for n in b[d]] + ["zeildoek", "water", "geluid", "licht"] + [n for d in b if d.startswith("stad_") for n in b[d]] + [n for d in b if d.startswith("haven") for n in b[d]] + b["grond"] + ["bomen"]
    fout = 0
    with unreal.ScopedSlowTask(len(stappen), "De Kralingse Plas bouwen...") as balk:
        balk.make_dialog(False)
        for n in stappen:
            balk.enter_progress_frame(1, "Bezig met: " + n)
            fout += probeer(n, stap, n, s, assen) is None
    gegevens_mee()
    p = s["start"]["plek"]
    zet(unreal.PlayerStart, assen.punt([p[0], 2.0, p[2]]), naam="Start")
    niveau.save_current_level()
    eal.save_directory(MAP)
    if fout:
        zeg("NIET KLAAR: %d onderdelen mislukt" % fout)
        return
    os.makedirs(os.path.dirname(MERK), exist_ok=True)
    with open(MERK, "w") as f:
        f.write(str(VERSIE))
    zeg("scene staat")


def gegevens_mee():
    """De losse versie heeft geen map Bron: zet wat het spel zelf leest in Content/Data, dat gaat mee."""
    doel = os.path.join(PROJECT, "Content", "Data")
    os.makedirs(doel, exist_ok=True)
    for naam in ("lelievlet.json", "vlet_physics.json", "lelieschouw.json", "schouw_physics.json", "plas.json", "kielzog.json", "kielzog.bin"):
        shutil.copyfile(os.path.join(PROJECT, "..", "..", "data", naam), os.path.join(doel, naam))
    for naam in ("wsa1.json", "wsa2.json", "wsa3.json", "wsa4.json", "oorzaken.json"):
        shutil.copyfile(os.path.join(PROJECT, "..", "..", "data", "leerlijn", naam), os.path.join(doel, naam))
    banen = os.path.join(PROJECT, "..", "..", "data", "courses")
    for naam in os.listdir(banen):
        if naam.startswith(("t1_", "t2_")):
            shutil.copyfile(os.path.join(banen, naam), os.path.join(doel, naam))
    for naam in ("vlet.json", "schouw.json", "scene.json", "stuurman.bin", "schouw_stuurman.bin", "loopkaart.bin", "motorboot_beeld.json", "motorboten.json", "te_voet.json", "te_voet.bin"):
        shutil.copyfile(os.path.join(BRON, naam), os.path.join(doel, naam))
    shutil.copytree(os.path.join(BRON, "menu"), os.path.join(doel, "menu"), dirs_exist_ok=True)


def stap(n, s, assen):
    if n == "licht":
        licht(s, assen)
    elif n == "bomen":
        bomen(s, assen)
    elif n == "water":
        m = mesh("water")
        nanite(m, False)
        m.set_material(0, water(assen))
        bewaar_als(m, "water")
    elif n == "geluid":
        for naam in ("wind", "water", "bots_zacht_1", "bots_zacht_2", "bots_zacht_3", "bots_hard_1", "rib_laag", "rib_hoog", "diesel_klein", "hoorn_klein"):
            opname(naam, not naam.startswith("bots_"))
    elif n == "zeildoek":
        for naam in ("zeil_groot_bb", "zeil_groot_sb", "zeil_fok_bb", "zeil_fok_sb", "schouw_zeil_groot_bb", "schouw_zeil_groot_sb", "schouw_zeil_fok_bb", "schouw_zeil_fok_sb"):
            # voor- en achterkant liggen op dezelfde plek en zijn elk maar van een kant te zien, anders schijnt de 95 er in spiegelbeeld doorheen
            doorschijnend("M_" + naam, plaatje(naam), (1.0, 1.0, 1.0), (0.5, 0.42, 0.34), 0.62, False, dubbel=False)
        for bestand in os.listdir(BRON):      # het grootzeil met het nummer van elke boot (gereedschap/zeilnummer.py)
            if "zeil_groot_" in bestand and "_nr" in bestand:
                plaatje(bestand[:-len(".png")])
        bootkleur()
    elif n.startswith(("vlet_", "schouw_")):
        m = mesh(n)
        if n != "vlet_lijn":      # lijnen worden uitgerekt en zijn te dun voor nanite
            probeer("nanite " + n, nanite, m)
            lijnen_dikker(m, n)
        bewaar_als(m, n.removeprefix("vlet_"))
    elif n.startswith(("rib_", "baldur_", "thor_")):      # motorboten, elk deel los
        m = mesh(n)
        if n.endswith(("_romp", "_motor", "_man", "_glas")):
            probeer("nanite " + n, nanite, m, not n.endswith("_glas"))      # doorzichtig kan niet met nanite
        bewaar_als(m, n)
    elif n.startswith("les_"):      # boeien en steigers; de C++-code zet ze neer als een les ze nodig heeft
        bewaar_als(mesh(n), n)
    elif n.startswith("haven_vlet_"):      # een model, op meer plekken
        m = mesh(n)
        probeer("nanite " + n, nanite, m)
        for nr, p in enumerate(q for q in s["haven_vletten"] if q[0] == n):
            c = zet_model(m, "%s %d" % (n, nr + 1))
            c.get_owner().set_actor_location_and_rotation(assen.punt(p[1:4]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-p[4]), False, True)
    else:
        m = mesh(n)
        probeer("nanite " + n, nanite, m)
        zet_model(m, n)
    return True


def nodig():
    """Staat de scène er nog niet, of is hij van een oudere versie?"""
    if not eal.does_asset_exist(NIVEAU):
        return True
    try:
        with open(MERK) as f:
            return int(f.read()) < VERSIE
    except (OSError, ValueError):
        return True


def start(daarna=None):
    """Wacht tot de editor helemaal open is en begint dan."""
    stand = {"n": 0}

    def tik(_dt):
        stand["n"] += 1
        if stand["n"] < 60:
            return
        unreal.unregister_slate_post_tick_callback(greep)
        probeer("bouwen", bouw)
        if daarna:
            daarna()

    greep = unreal.register_slate_post_tick_callback(tik)


def sluit_straks(sluit):
    """Er was niets te bouwen: sluit zodra de editor helemaal open is."""
    stand = {"n": 0}

    def tik(_dt):
        stand["n"] += 1
        if stand["n"] >= 60:
            unreal.unregister_slate_post_tick_callback(greep)
            sluit()

    greep = unreal.register_slate_post_tick_callback(tik)
