"""Lantaarns, banken, prullenbakken, wegwijzers, stoplichten en fietsnietjes, alleen waar je ze vanaf het water ziet (gereedschap/grond/straat.py)."""
import json
import os

import unreal

from .basis import BRON, probeer, zeg
from .inlezen import mesh, nanite
from .neerzetten import groep


def straat(assen):
    with open(os.path.join(BRON, "straat.json"), encoding="utf-8") as f:
        plekken = {soort: rij for soort, rij in json.load(f).items() if isinstance(rij, list)}
    for soort, rij in plekken.items():
        probeer("straat " + soort, _soort, soort, rij, assen)


def _soort(soort, rij, assen):
    m = mesh("straat_" + soort)      # de vormen komen uit gereedschap/grond/straat_vormen.py
    nanite(m)
    comp = groep("Straat " + soort, m)
    comp.add_instances([unreal.Transform(assen.punt(q[:3]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-q[3]), unreal.Vector(1.0, 1.0, 1.0)) for q in rij], False, True)
    zeg("%s: %d" % (soort, len(rij)))
