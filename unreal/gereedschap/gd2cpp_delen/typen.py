"""Typen, en wat we van elke klasse weten."""
import re

from .woorden import *


def ctype(t):
    t = t.strip()
    m = re.match(r"Array\[(.+)\]$", t)
    if m:
        return "Lijst<%s>" % ctype(m.group(1))
    return TYPES.get(t, t)


def element(t):
    if t in PACKED:
        return PACKED[t]
    m = re.match(r"Lijst<(.+)>$", t or "")
    return m.group(1) if m else "Variant" if t == "Variant" else None


class Klasse:
    def __init__(self, naam):
        self.ouder = None
        self.naam, self.velden, self.consts, self.funcs = naam, {}, {}, {}


    def erf(self, ouder):
        """Alles van de ouder kennen (GDScript: extends)."""
        self.ouder = ouder.naam
        self.velden, self.consts, self.funcs = dict(ouder.velden), dict(ouder.consts), dict(ouder.funcs)


KENNIS = {}
KENNIS["ModelData"] = Klasse("ModelData")
KENNIS["ModelData"].velden = {"meta": "Variant"}
KENNIS["ModelData"].funcs = {"st_at": "double", "jib_geometry": "Lijst<Vector3>", "lees_onderdeel": "bool"}
KENNIS["ModelData"].consts = {"JIB_TOP": "double"}
KENNIS["LakeData"] = Klasse("LakeData")
KENNIS["LakeData"].funcs = {"land_sdf": "double", "land_grad": "Vector2", "heeft_diepte": "bool", "bodem_op": "double",
                             "op_route": "bool", "peil": "double", "onder_brug": "bool", "mast_kracht": "Vector2"}


# ---------------------------------------------------------------- uitdrukkingen
