"""Waarmee het grootzeil aan de mast en de giek zit: een lijn die door elk oog gaat en strak om het hout ligt.

    python3 unreal/gereedschap/bindsels.py
Draai dit na gereedschap/export.gd: de lijnen uit Godot zijn hoekig, verdwijnen in de mast en lopen uit de pas met de ogen. De ogen tekent
zeildoek.py, elke OGEN m een. De lijn om de mast staat om het hart van de mast, met de ogen aan de kant van -x: rijglijn() in
zeilkern/spel/doekrand.h zet hem neer. Het bindsel langs de gaffel doet doekrand.py. Nog een keer draaien kan geen kwaad.
"""
import os
import shutil

import numpy as np

from doekrand import op_de_lijst
from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON, OGEN, TAPE

LIJN, ROND = 0.003, 8          # m: hoe dik de lijn is, en hoekjes eromheen
BREED = 0.0045                 # m: zo ver steekt de lijn aan elke kant door een oog
# opgemeten in Bron: hoogte van hals en klauw boven de giek, x van het voorlijk daar (het doek waait boven iets naar achteren), en van de mast
# de x van zijn hart en zijn straal bij de giek en wat die per meter dunner wordt
MAST = {"vlet": ((0.028, 2.615), (-0.100, -0.116), -0.0088, (0.0396, 0.0017)), "schouw": ((0.100, 5.024), (-0.100, -0.100), 0.0, (0.0576, 0.0024))}
GIEK = dict(hals=-0.100, schoot=-2.665, hoog=0.028, hart=0.0011, straal=0.0255, band=(-1.898, -1.853, 0.0315))      # band: om het beslag van de schoot


def ogen(lang):
    n = int(np.ceil(lang / OGEN))
    return np.arange(n + 1) / n


def bocht(punten):
    """Een vloeiende lijn door de punten (Catmull-Rom), met extra punten waar hij scherp draait."""
    p = np.vstack([2 * punten[0] - punten[1], punten, 2 * punten[-1] - punten[-2]])
    uit = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        draai = np.dot(b - a, d - c) / np.linalg.norm(b - a) / np.linalg.norm(d - c)
        n = 1 if draai > 0.7 else 4
        t = np.arange(n)[:, None] / n
        uit.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(uit + [punten[-1:]])


def touw(pad):
    """Een buis langs pad, zonder dat hij om zijn as draait: punten, normalen, uv en driehoeken. De uiteinden zijn dicht."""
    r = np.gradient(pad, axis=0)
    r /= np.linalg.norm(r, axis=1)[:, None]
    a = np.cross(r[0], np.eye(3)[np.abs(r[0]).argmin()])
    hoek, ringen = np.linspace(0, 2 * np.pi, ROND + 1), []
    for q in r:
        a = a - q * np.dot(a, q)
        a /= np.linalg.norm(a)
        ringen.append(np.outer(np.cos(hoek), a) + np.outer(np.sin(hoek), np.cross(q, a)))
    nor = np.concatenate(ringen)
    p = np.repeat(pad, ROND + 1, 0) + nor * LIJN
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pad, axis=0), axis=1))]
    uv = np.stack([np.tile(hoek / 2 / np.pi, len(pad)), np.repeat(s, ROND + 1)], 1)
    k = (np.arange(len(pad) - 1)[:, None] * (ROND + 1) + np.arange(ROND)).ravel()
    o = k + ROND + 1
    d = [np.stack([k, k + 1, o], 1), np.stack([k + 1, o + 1, o], 1)]
    for ring, kant in ((0, -1), (len(pad) - 1, 1)):
        i = ring * (ROND + 1) + np.arange(ROND)
        p, nor, uv = np.vstack([p, pad[ring] + r[ring] * LIJN * 0.6 * kant]), np.vstack([nor, r[ring] * kant]), np.vstack([uv, uv[ring * (ROND + 1)]])
        m = np.full(ROND, len(p) - 1)
        d.append(np.stack([m, i, i + 1] if kant > 0 else [m, i + 1, i], 1))
    return p, nor, uv, np.concatenate(d)


def om(straal, van, tot, n):
    """Punten op een cirkel; hoek 0 wijst naar het oog. Geeft (naar het oog, opzij)."""
    h = np.linspace(van, tot, n)
    return straal * np.cos(h), straal * np.sin(h)


def om_de_mast(boot):
    """Van oog naar oog omhoog, elke keer om de voorkant van de mast. Om het hart van de mast, met y boven de giek."""
    (laag, hoog), voorlijk, hart, (straal, dunner) = MAST[boot]
    f = ogen(hoog - laag)
    y, d = laag + f * (hoog - laag), hart - np.interp(f, (0, 1), voorlijk) + TAPE / 2
    y[0] += TAPE / 2
    pad = [[-d[0], y[0], -BREED]]
    for i in range(len(f) - 1):
        pad.append([-d[i], y[i], BREED])
        r = straal - dunner * (y[i] + y[i + 1]) / 2 + LIJN
        a, b = np.arccos(r / d[i]), 2 * np.pi - np.arccos(r / d[i + 1])
        naar, opzij = om(r, a, b, 15)
        for u, z, s in zip(naar, opzij, np.linspace(0, 1, 15)):
            pad.append([-u, y[i] + (y[i + 1] - y[i]) * (0.17 + 0.66 * s), z])
        pad.append([-d[i + 1], y[i + 1], -BREED])
    return np.array(pad + [[-d[-1], y[-1], BREED]])


def een_bindsel():
    """Een los stuk van de lijn om de mast van de vlet, van een oog tot in het volgende. Gereefd zet het spel alleen de stukken neer die boven de rol zitten (vlet_rif.cpp)."""
    stuk = om_de_mast("vlet")[2 * 17:3 * 17 + 1].copy()      # 17 punten per oog; vanaf het derde oog
    stuk[:, 1] -= stuk[0, 1]
    return stuk


def om_de_giek():
    """Om de giek, door het oog, en langs de zijkant naar het volgende oog. In de assen van de giek."""
    g, pad = GIEK, []
    x, oog = g["hals"] + ogen(g["hals"] - g["schoot"])[1:] * (g["schoot"] - g["hals"]), g["hoog"] + TAPE / 2
    for i, q in enumerate(x):
        r = (g["band"][2] if g["band"][0] - 0.01 < q < g["band"][1] + 0.01 else g["straal"]) + LIJN
        a = np.arccos(r / oog)
        if i:
            pad.append([q + 0.05, r * np.cos(a), g["hart"] - r * np.sin(a)])
        pad += [[q + 0.004, r * np.cos(a), g["hart"] - r * np.sin(a)], [q, oog, -BREED], [q, oog, BREED]]
        naar, opzij = om(r, a, 2 * np.pi - a, 15)
        pad += [[q - 0.009 * s, u, g["hart"] + z] for u, z, s in zip(naar, opzij, np.linspace(0, 1, 15))]
        if i + 1 < len(x):
            pad.append([q - 0.05, r * np.cos(a), g["hart"] - r * np.sin(a)])
    return np.array(pad)


def zet(naam, vak, pad):
    bestand = os.path.join(BRON, naam + ".glb")
    j, d = lees(bestand)
    deel = next(q for m in j["meshes"] for q in m["primitives"] if j["materials"][q["material"]]["name"] == vak)
    p, nor, uv, hoeken = touw(bocht(pad))
    if j["accessors"][deel["attributes"]["POSITION"]]["count"] == len(p) and np.allclose(rij(j, d, deel["attributes"]["POSITION"]), p, atol=1e-5):
        return print(naam, "was al goed")
    deel["attributes"] = dict(POSITION=erbij(j, d, p, "VEC3", 34962), NORMAL=erbij(j, d, nor, "VEC3", 34962), TEXCOORD_0=erbij(j, d, uv, "VEC2", 34962))
    deel["indices"] = erbij(j, d, hoeken.reshape(-1, 1), "SCALAR", 34963)
    schrijf(bestand, j, d)
    print(naam, len(hoeken), "driehoeken")


if __name__ == "__main__":
    zet("vlet_rijglijn", "lijn_16", om_de_mast("vlet"))
    zet("schouw_rijglijn", "lijn_11", om_de_mast("schouw"))
    zet("vlet_giek", "lijn_16", om_de_giek())
    if not os.path.exists(os.path.join(BRON, "vlet_bindsel.glb")):
        shutil.copy(os.path.join(BRON, "vlet_rijglijn.glb"), os.path.join(BRON, "vlet_bindsel.glb"))
    zet("vlet_bindsel", "lijn_16", een_bindsel())
    op_de_lijst("vlet_bindsel")
