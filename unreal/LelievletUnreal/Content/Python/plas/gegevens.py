"""Wat het spel zelf leest, voor de losse versie."""
import os
import shutil

from .basis import BRON, PROJECT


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
    for naam in ("graskaart.bin", "grasstrook.bin", "vlet.json", "schouw.json", "scene.json", "route.json", "route.bin", "loopkaart.bin", "bami_hoogte.bin", "groeikaart.bin", "motorboot_beeld.json", "motorboten.json", "aphrodite_zeilen.json", "te_voet.json", "te_voet.bin", "gebaren.json", "gebaren.bin", "aan_boord.json", "aan_boord.bin", "naamplaat.bin", "cijfers.bin", "vlet_romp.glb", "zeil_groot_bb.png", "zeil_groot_sb.png"):
        shutil.copyfile(os.path.join(BRON, naam), os.path.join(doel, naam))
    os.makedirs(os.path.join(doel, "harderhaven"), exist_ok=True)
    for bron, naam in ((BRON, "scene.json"), (BRON, "loopkaart.bin"), (BRON, "groeikaart.bin"), (BRON, "graskaart.bin"), (BRON, "motorboot_beeld.json"), (os.path.join(PROJECT, "..", "..", "data"), "kaart.json")):
        shutil.copyfile(os.path.join(bron, "harderhaven", naam), os.path.join(doel, "harderhaven", naam))
    shutil.copytree(os.path.join(BRON, "menu"), os.path.join(doel, "menu"), dirs_exist_ok=True)
    shutil.copytree(os.path.join(PROJECT, "..", "..", "data", "naamfilter"), os.path.join(doel, "naamfilter"), dirs_exist_ok=True)
