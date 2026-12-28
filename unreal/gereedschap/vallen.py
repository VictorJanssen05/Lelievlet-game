"""Belegt de vallen op de kikkers aan de mast, met de rest van het touw opgeschoten eraan. In Godot hielden ze in de lucht op.
De vlet heeft drie vallen en vier kikkers in zijn model. De schouw had ze allebei niet: die krijgt twee kikkers van de vlet
en twee vallen langs de voorkant van de mast, waar de klauw van de gaffel er niet langs komt.

    python3 unreal/gereedschap/vallen.py
Draai dit na gereedschap/export.gd en voor gereedschap/doekrand.py. Nog een keer draaien kan geen kwaad. Meters, in de assen van de boot.
"""
import os

import numpy as np

from spullen import samen, touwtje, vloeiend
from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON

DIK = 0.004                                                # m, straal van een val van 8 mm
LANGS, OP = np.array([0.87, 0.5, 0.0]), np.array([-0.5, 0.87, 0.0])      # zo staan de kikkers van de vlet: de horens, en dwars daarop
HOREN = 0.080                                              # m van het midden van een kikker tot de punt van een horen
KIKKER = 2903                                              # punten van een kikker in vlet_romp.glb
# model: per val het midden van de kikker, hoe ver de bos onder de kikker hangt en hoe ver hij ernaast hangt
VLET = (((0.875, 0.397, 0.072), 0.24, 0.030), ((0.915, 0.197, 0.072), 0.20, 0.016), ((0.915, 0.197, -0.072), 0.24, 0.018))
SCHOUW = (((1.120, 0.720, 0.079), 0.29, 0.018), ((1.120, 0.720, -0.079), 0.27, 0.018))
SCHOUW_TOP = ((1.192, 6.27, 0.035), (1.192, 6.24, -0.035))      # daar komen de vallen van de schouw uit de top


def achtjes(plek, slagen=3):
    """Een paar achten om de horens: kruislings over de kikker heen en onder de punten door."""
    plek = np.array(plek)
    uit = np.array([0.0, 0.0, np.sign(plek[2])])
    t = np.linspace(-0.25 * np.pi, (2 * slagen + 0.25) * np.pi, slagen * 40)
    laag = np.clip(t / (2 * np.pi), 0, slagen) * DIK * 1.3
    wijd = HOREN * 0.60 + 0.002 * np.sin(t * 0.7)
    return plek + np.outer(wijd * np.sin(t), LANGS) + np.outer((0.019 + laag * 0.5) * np.sin(2 * t), OP) + np.outer(0.010 + 0.020 * np.cos(2 * t) + laag, uit)


def bos(plek, lang, naast, slagen=8):
    """De rest van de val, opgeschoten in lange bochten die aan de kikker hangen, met een paar slagen er boven omheen."""
    plek = np.array(plek)
    kant = np.sign(plek[2])
    a = np.linspace(0.0, slagen * 2 * np.pi, slagen * 40)
    nr = a / (2 * np.pi)
    half = lang / 2 * (1.0 + 0.05 * np.sin(nr * 2.4) + 0.03 * np.sin(nr * 5.1))
    breed = 0.040 + 0.008 * np.sin(nr * 1.9 + 1.0)
    diep = naast + DIK * 1.9 * (nr % 4) + 0.003 * np.sin(a * 0.31)
    y = np.cos(a)
    x = breed * np.sin(a) * (0.72 - 0.28 * y)              # onderaan wijder dan bovenaan
    ring = np.c_[plek[0] + x + 0.004 * np.sin(nr * 3.3), plek[1] + 0.012 - half * (1.0 - y), plek[2] + kant * diep]
    b = np.linspace(0.0, 4 * 2 * np.pi, 4 * 18)
    om = np.c_[plek[0] + 0.032 * np.cos(b), plek[1] - lang * 0.27 - 0.026 * b / b[-1], plek[2] + kant * (naast + DIK * 2.8 + 0.022 * np.sin(b))]
    e = plek + (0.0, 0.0, kant * (naast + 0.030))
    eind = vloeiend([om[-2], om[-1], e + (0.026, -lang * 0.45, 0.004 * kant), e + (0.034, -lang * 0.8, 0.0), e + (0.022, -lang * 1.05, 0.0)])
    return [ring, om, eind]


def kikkers(plekken):
    """De kikkers van de vlet, op deze plekken."""
    j, d = lees(os.path.join(BRON, "vlet_romp.glb"))
    nr = next(i for i, m in enumerate(j["materials"]) if m["name"].startswith("casco_binnen_"))
    deel = next(q for q in j["meshes"][0]["primitives"] if q["material"] == nr)
    p, n = (rij(j, d, deel["attributes"][k]) for k in ("POSITION", "NORMAL"))
    f = rij(j, d, deel["indices"]).reshape(-1, 3).astype(int)
    uit = []
    for plek in plekken:
        van = np.array([0.915, 0.197, 0.072 * np.sign(plek[2])])
        erin = (np.abs(p - van) < (0.080, 0.050, 0.0235)).all(1)
        g = f[erin[f].all(1)]
        welke, g = np.unique(g, return_inverse=True)
        assert len(welke) == KIKKER, "de kikkers van de vlet zitten niet meer op %s" % van
        uit.append((p[welke] - van + plek, n[welke], g.reshape(-1, 3)))
    return uit


def bij(j, d, vak, stukken):
    p, n, f = samen(stukken)
    buiten = np.einsum("ij,ij->i", np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]), n[f].sum(1)) < 0
    f[buiten] = f[buiten][:, [0, 2, 1]]
    waar = dict(POSITION=erbij(j, d, p, "VEC3", 34962), NORMAL=erbij(j, d, n, "VEC3", 34962), TEXCOORD_0=erbij(j, d, p[:, :2], "VEC2", 34962))
    j["meshes"][0]["primitives"].append(dict(material=vak, attributes=waar, indices=erbij(j, d, f.reshape(-1, 1), "SCALAR", 34963)))
    return len(f)


def zet(model, vallen, toppen=()):
    pad = os.path.join(BRON, model + ".glb")
    j, d = lees(pad)
    if j["asset"].get("extras", {}).get("vallen"):
        return print("%s: de vallen waren al belegd; voor een andere vorm eerst %s.glb uit git terughalen" % (model, model))
    j["asset"].setdefault("extras", {})["vallen"] = True
    vakken = [m["name"] for m in j["materials"]]
    if toppen:
        s, _ = lees(os.path.join(BRON, "vlet_stagen.glb"))
        j["materials"].append(dict(next(m for m in s["materials"] if m["name"].startswith("lijn_")), name="lijn_val"))
        vakken.append("lijn_val")
    paden = [q for plek, lang, naast in vallen for q in [achtjes(plek), *bos(plek, lang, naast)]]
    paden += [np.array([top, np.array(plek) + (0.035, 0.030, 0.0)]) for top, (plek, _, _) in zip(toppen, vallen)]
    aantal = bij(j, d, next(i for i, n in enumerate(vakken) if n.startswith("lijn_")), [touwtje(q, DIK, 6) for q in paden])
    if toppen:
        aantal += bij(j, d, next(i for i, n in enumerate(vakken) if n.startswith("beslag_")), kikkers([v[0] for v in vallen]))
    schrijf(pad, j, d)
    print(model, aantal, "driehoeken")


if __name__ == "__main__":
    zet("vlet_stagen", VLET)
    zet("schouw_mast", SCHOUW, SCHOUW_TOP)
