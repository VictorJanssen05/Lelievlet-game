"""De houten beschoeiing rond de plas en langs de vaarroute: losse planken, palen en een dekplank. Waar en welk model: gereedschap/grond/beschoeiing.py.

Het onderdeel "beschoeiing", los van het gras dat eroverheen hangt (waterkant.py); in Harderhaven met "harderhaven/" ervoor.
"""
import json
import os

import unreal

from .basis import BRON, eal, probeer, zeg
from .boomstammen import boomstammen
from .inlezen import mesh_eerst, nanite
from .neerzetten import groep, schaduw_vast
from .steigers import hout

# hoogte boven het water van dat stuk: de Boezem en de Schie liggen hoger dan de plas (zeilkern/route)
BOVEN_WATER = "float w = P.y - (P.x < -3440.0 ? 1.95 : P.x < -850.0 ? 1.35 : 0.0);\n"


def beschoeiing(assen, gebied="", label="Beschoeiing "):
    with open(os.path.join(BRON, gebied, "beschoeiing.json"), encoding="utf-8") as f:
        rijen = json.load(f)
    stof = None
    for nr in sorted({t[0] for t in rijen}):
        m, vers = mesh_eerst("beschoeiing_%d" % nr, not gebied)
        if vers:
            stof = stof or hout("beschoeiing", assen, BOVEN_WATER, 0.22)
            m.set_material(0, stof)
            nanite(m)
            eal.save_loaded_asset(m)
        comp = groep("%s%d" % (label, nr), m, unreal.HierarchicalInstancedStaticMeshComponent)
        probeer("schaduw beschoeiing", schaduw_vast, comp)
        comp.add_instances([unreal.Transform(assen.punt(t[1:4]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-t[4]), unreal.Vector(1.0, t[5], 1.0)) for t in rijen if t[0] == nr], False, True)
    zeg("beschoeiing: %d stukken" % len(rijen))
    if not gebied:
        probeer("boomstammen", boomstammen, assen)
