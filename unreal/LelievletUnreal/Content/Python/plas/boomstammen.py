"""De stammen die in een rij rond vier eilanden van de Kralingse Plas liggen. Waar: gereedschap/grond/boomstammen.py; model: gereedschap/meubels/boomstam.py.

Hoort bij het onderdeel "beschoeiing" en heet daarom in het level ook zo.
"""
import json
import os

import unreal

from .basis import BRON, probeer, zeg
from .inlezen import mesh, nanite
from .neerzetten import groep, schaduw_vast


def boomstammen(assen):
    with open(os.path.join(BRON, "boomstammen.json"), encoding="utf-8") as f:
        rijen = json.load(f)
    for nr in sorted({t[0] for t in rijen}):
        m = mesh("boomstam_%d" % nr)
        nanite(m)
        comp = groep("Beschoeiing stam %d" % nr, m)
        probeer("schaduw boomstammen", schaduw_vast, comp)
        comp.add_instances([unreal.Transform(assen.punt(t[1:4]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-t[4]), unreal.Vector(t[5], t[6], t[6])) for t in rijen if t[0] == nr], False, True)
    zeg("boomstammen: %d" % len(rijen))
