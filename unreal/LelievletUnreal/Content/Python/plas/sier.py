"""Kozijnen, deuren, goten, lijsten en balkons van de huizen langs het water (gereedschap/export/sier.gd), op de plas, langs de vaarroute en in Harderhaven."""
import math
import os
import struct

import unreal

from .basis import BRON, MP, eal, zeg
from .inlezen import mesh_eens, nanite, slots
from .materialen import bewaar, getal, kleur, knoop, nieuw_materiaal, vast
from .neerzetten import groep
from .ruit import ruit

BALK_VER = 65000      # cm, verder weg zie je een goot niet meer
VERF = {}             # materialen die al gemaakt zijn


def sier(gebied, assen):
    _bestand(os.path.join(BRON, gebied, "sier.bin"), "", assen)
    if not gebied:
        _bestand(os.path.join(BRON, "sier_route.bin"), "route ", assen)      # gereedschap/grond/route_ramen.py
        _bestand(os.path.join(BRON, "sier_woonboten.bin"), "woonboten ", assen)      # gereedschap/grond/woonboten.py


def _bestand(pad, waar, assen):
    with open(pad, "rb") as f:
        ramen, balken = struct.unpack("<2i", f.read(8))
        ramen = list(struct.iter_unpack("<8f", f.read(ramen * 32)))
        balken = list(struct.iter_unpack("<9f", f.read(balken * 36)))
    per = {}
    for r in ramen:
        per.setdefault(int(r[6]), []).append(r)
    for model, lijst in sorted(per.items()):
        plekken = [unreal.Transform(assen.punt(r[0:3]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-math.degrees(r[3])), unreal.Vector(r[4], 1.0, r[5])) for r in lijst]
        _zet("Ramen %s%d" % (waar, model), _model("sier_%d" % model, assen), plekken, [r[7] for r in lijst])
    if balken:
        _zet("Ramen %sgoten" % waar if waar else "Goten en lijsten", _model("sier_balk", assen), [_balk(b, assen) for b in balken], [b[8] for b in balken], BALK_VER)
    zeg("%s%d ramen en %d balken" % (waar, len(ramen), len(balken)))


def _kruis(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def _balk(b, assen):
    """Van punt naar punt, met breedte en hoogte."""
    p, q = b[0:3], b[3:6]
    lang = math.dist(p, q)
    x = [(n - m) / max(lang, 1e-6) for m, n in zip(p, q)]
    z = _kruis(x, [0.0, 1.0, 0.0])
    plat = math.hypot(*z)
    z = [n / plat for n in z] if plat > 0.05 else [1.0, 0.0, 0.0]
    draai = unreal.MathLibrary.make_rotation_from_axes(*(assen.richting(w) for w in (x, z, _kruis(z, x))))
    return unreal.Transform(assen.punt([(m + n) * 0.5 for m, n in zip(p, q)]), draai, unreal.Vector(lang + 0.02, b[6], b[7]))


def _zet(naam, m, plekken, kleuren, ver=0):
    c = groep(naam, m)
    c.set_editor_property("cast_shadow", False)
    c.set_editor_property("num_custom_data_floats", 3)
    if ver:
        c.set_editor_property("instance_end_cull_distance", ver)
    c.add_instances(plekken, False, True)
    lineair = {k: [((int(k) >> s & 255) / 255.0) ** 2.2 for s in (16, 8, 0)] for k in set(kleuren)}
    for i, k in enumerate(kleuren):
        for j, w in enumerate(lineair[k]):
            c.set_custom_data_value(i, j, w, i == len(kleuren) - 1 and j == 2)


def _model(naam, assen):
    m = mesh_eens(naam)
    deur = naam.startswith("sier_3")      # het kozijn van een deur is altijd wit, de deur zelf heeft de kleur
    for i, slot in enumerate(slots(m)):
        soort = slot.split("_")[1]
        m.set_material(i, _verf({"lijst": "wit" if deur else "verf", "paneel": "verf"}.get(soort, soort), assen))
    nanite(m)
    eal.save_loaded_asset(m)
    return m


def _verf(soort, assen):
    if soort in VERF:
        return VERF[soort]
    m = nieuw_materiaal("M_sier_" + soort)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("used_with_instanced_static_meshes", True)
    if soort == "glas":
        ruit(m, assen)
        VERF[soort] = bewaar(m)
        return VERF[soort]
    if soort == "verf":
        k = knoop(m, unreal.MaterialExpressionPerInstanceCustomData3Vector, -300, 0, data_index=0, const_default_value=unreal.LinearColor(0.6, 0.6, 0.55, 1.0))
    else:
        k = kleur(m, *{"wit": (0.62, 0.61, 0.56), "dorpel": (0.36, 0.35, 0.32)}[soort])
    vast(k, "", MP.MP_BASE_COLOR)
    vast(getal(m, {"dorpel": 0.85}.get(soort, 0.45), 300), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.4, 400), "", MP.MP_SPECULAR)
    VERF[soort] = bewaar(m)
    return VERF[soort]
