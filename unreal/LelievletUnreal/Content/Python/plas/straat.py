"""Lantaarns, banken, prullenbakken, wegwijzers, stoplichten en fietsnietjes, alleen waar je ze vanaf het water ziet (gereedschap/grond/straat.py, straat_route.py en straat_harderhaven.py)."""
import json
import os

import unreal

from .autos import autos
from .basis import BRON, MAP, PROJECT, eal, probeer, zeg
from .inlezen import importeer, mesh, nanite
from .neerzetten import groep

FAB = os.path.join(PROJECT, "Fab")      # niet in git; per soort een map met het uitgepakte model, zoals Fab/bank/
# soort: (echte hoogte in m, graden draaien tot de voorkant naar het pad wijst). Nakijken op een foto als er een nieuw model in de map komt.
MAAT = {"bank": (0.85, 0.0), "stoplicht": (3.5, 0.0), "lantaarn": (5.7, 0.0), "fietsen": (1.05, 0.0)}


def fab_model(soort):
    """Het model van Fab als dat op deze pc staat, met zijn schaal en draaiing; anders None."""
    map_ = os.path.join(FAB, soort)
    if soort not in MAAT or not os.path.isdir(map_):
        return None
    bestanden = sorted(os.path.join(d, n) for d, _, namen in os.walk(map_) for n in namen if n.lower().endswith((".glb", ".gltf", ".fbx")))
    if not bestanden:
        return None
    doel = MAP + "/fab_" + soort
    if eal.does_directory_exist(doel):
        eal.delete_directory(doel)
    modellen = [a for a in importeer(bestanden[0], doel) if isinstance(a, unreal.StaticMesh)]
    if len(modellen) != 1:
        zeg("LET OP: %s van Fab heeft %d modellen, het eigen model blijft staan" % (soort, len(modellen)))
        return None
    doos = modellen[0].get_bounding_box()
    hoog, draai = MAAT[soort]
    zeg("%s van Fab: %s" % (soort, os.path.basename(bestanden[0])))
    return modellen[0], hoog * 100.0 / max(doos.max.z - doos.min.z, 0.01), draai


def straat(gebied, assen):
    plekken = {}
    for bestand in ("harderhaven/straat.json",) if gebied else ("straat.json", "straat_route.json"):      # de plas en de vaarroute
        with open(os.path.join(BRON, bestand), encoding="utf-8") as f:
            for soort, rij in json.load(f).items():
                if isinstance(rij, list):
                    plekken.setdefault(soort, []).extend(rij)
    if not gebied:
        with open(os.path.join(BRON, "terras.json"), encoding="utf-8") as f:      # parasols (gereedschap/grond/terras.py)
            plekken.update(json.load(f))
        with open(os.path.join(BRON, "zwemlijn.json"), encoding="utf-8") as f:      # de ballen bij het strand (gereedschap/grond/zwemlijn.py)
            plekken.update(json.load(f))
        probeer("auto's", autos, assen)
    for soort, rij in plekken.items():
        if not rij:
            continue
        probeer("straat " + soort, _soort, soort, rij, assen)


def _soort(soort, rij, assen):
    m, schaal, draai = probeer("Fab " + soort, fab_model, soort) or (mesh("straat_" + soort), 1.0, 0.0)      # terugval: gereedschap/grond/straat_vormen.py
    nanite(m)
    comp = groep("Straat " + soort, m)
    comp.add_instances([unreal.Transform(assen.punt(q[:3]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=draai - q[3]), unreal.Vector(schaal, schaal, schaal)) for q in rij], False, True)
    zeg("%s: %d" % (soort, len(rij)))
