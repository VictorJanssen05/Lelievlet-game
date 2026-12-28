"""Legt op het voordek van de vlet wat er op een echte vlet ook ligt: een opgeschoten landvast aan het oog op de boeg en een puts om te hozen.

    python3 unreal/gereedschap/spullen.py
Draai dit na gereedschap/export.gd en gereedschap/schoot.py. Nog een keer draaien kan geen kwaad. Meters, in de assen van de boot.
"""
import os

import numpy as np

from vlaggen import erbij, lees, schrijf
from zeildoek import BRON

TOUW, PUTS = "touw_landvast", "puts_rubber"
STOFFEN = {TOUW: ([0.56, 0.47, 0.31], 0.0, 0.85), PUTS: ([0.020, 0.021, 0.022], 0.0, 0.62)}
DIK = 0.006                         # m, straal van een landvast van 12 mm


def dek(x, z):
    """Hoogte van het voordek, gemeten aan vlet_romp.glb: het loopt op naar de boeg en is een beetje bol."""
    return 0.2445 + 0.0555 * x - 0.13 * z * z


def vloeiend(p, per=8):
    """Catmull-Rom door de punten."""
    p = np.array(p, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, 1, per, endpoint=False)[:, None]
    uit = [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(q, q[1:], q[2:], q[3:])]
    return np.vstack([*uit, p[-1:]])


def touwtje(pad, dik, rond=7):
    """Een touw langs de punten van pad. De dwarsrichting draait steeds een beetje mee, dan knijpt het touw nergens dicht."""
    pad = np.asarray(pad, float)
    pad = pad[np.r_[True, np.linalg.norm(np.diff(pad, axis=0), axis=1) > 1e-5]]
    r = np.gradient(pad, axis=0)
    r /= np.linalg.norm(r, axis=1)[:, None]
    a = np.cross(r[0], [0.0, 1.0, 0.0] if abs(r[0][1]) < 0.8 else [1.0, 0.0, 0.0])
    h = np.linspace(0, 2 * np.pi, rond, endpoint=False)
    p, n, f = [], [], []
    for q, w in zip(pad, r):
        a = a - w * (a @ w)
        a /= np.linalg.norm(a)
        n.append(np.outer(np.cos(h), a) + np.outer(np.sin(h), np.cross(w, a)))
        p.append(q + n[-1] * dik)
    for i in range(len(pad) - 1):
        for k in range(rond):
            u, v = i * rond + k, i * rond + (k + 1) % rond
            f += [(u, v, u + rond), (v, v + rond, u + rond)]
    for einde, begin, kant in ((pad[0], 0, -r[0]), (pad[-1], (len(pad) - 1) * rond, r[-1])):
        p.append(einde[None] + kant * dik * 0.6), n.append(kant[None])
        m = len(pad) * rond + (begin > 0)
        f += [(m, begin + (k + 1) % rond, begin + k) if begin == 0 else (m, begin + k, begin + (k + 1) % rond) for k in range(rond)]
    return np.vstack(p), np.vstack(n), np.array(f)


def landvast():
    """Zeven bochten die net niet op elkaar liggen, met een paar slagen om het midden, en het vaste eind naar de boeg."""
    x0, z0, slagen = 1.66, 0.30, 7
    a = np.linspace(0.0, slagen * 2 * np.pi, slagen * 30)
    r = 0.155 + 0.016 * np.sin(a * 0.37 + 0.8) + 0.009 * np.sin(a * 1.13)
    x, z = x0 + r * 1.35 * np.cos(a) + 0.012 * np.sin(a * 0.61), z0 + r * 0.72 * np.sin(a) + 0.012 * np.cos(a * 0.43)
    ring = np.c_[x, dek(x, z) + DIK * (1.0 + 1.5 * a / (2 * np.pi)), z]
    lig = lambda u, v, op=0.0: (u, dek(u, v) + DIK + op, v)
    vast = vloeiend([ring[-2], ring[-1], lig(1.95, 0.33, 0.03), lig(2.12, 0.24), lig(2.26, 0.11), lig(2.42, 0.07), lig(2.52, 0.02), (2.58, 0.425, 0.0)])
    b = np.linspace(0.0, 5 * 2 * np.pi, 5 * 16)
    slag = np.c_[x0 - 0.025 + 0.05 * b / b[-1], dek(x0, z0 + 0.112) + 0.036 + 0.044 * np.cos(b), z0 + 0.112 + 0.030 * np.sin(b)]
    return [touwtje(ring, DIK), touwtje(vast, DIK), touwtje(slag, DIK)]


def draai(lijn, n=36):
    """Een lijn (straal, hoogte) rondgedraaid."""
    lijn = np.array(lijn, float)
    h = np.linspace(0, 2 * np.pi, n + 1)
    p = np.stack([lijn[:, :1] * np.cos(h), np.repeat(lijn[:, 1:], n + 1, 1), lijn[:, :1] * np.sin(h)], -1)
    langs = np.gradient(lijn, axis=0)
    nm = np.stack([langs[:, 1:] * np.cos(h), np.repeat(-langs[:, :1], n + 1, 1), langs[:, 1:] * np.sin(h)], -1)
    nm /= np.maximum(np.linalg.norm(nm, axis=-1, keepdims=True), 1e-9)
    i, j = np.meshgrid(np.arange(len(lijn) - 1), np.arange(n), indexing="ij")
    k = (i * (n + 1) + j).ravel()
    f = np.vstack([np.c_[k, k + n + 1, k + 1], np.c_[k + 1, k + n + 1, k + n + 2]])
    return p.reshape(-1, 3), nm.reshape(-1, 3), f


def puts():
    """Een zwarte rubberen puts van 24 cm hoog, met zijn hengsel om en een eind touw erin."""
    x, z, hoog, onder, boven = 2.02, -0.33, 0.24, 0.095, 0.130
    vorm = [(0.0, 0.0), (onder - 0.004, 0.0), (onder, 0.004)] + [(onder + (boven - onder) * t, hoog * t) for t in (0.1, 0.5, 0.9)]
    vorm += [(boven + 0.006, hoog * 0.93), (boven + 0.007, hoog - 0.004), (boven + 0.003, hoog), (boven - 0.003, hoog - 0.003)]
    vorm += [(onder - 0.005 + (boven - onder) * t, hoog * t) for t in (0.9, 0.5, 0.06)] + [(onder - 0.02, 0.008), (0.0, 0.008)]
    p, n, f = draai(vorm)
    zet = np.array([x, dek(x, z), z])
    h = np.linspace(0, np.pi, 24)
    beugel = np.c_[(boven + 0.008) * np.cos(h), hoog - 0.018 + 0.012 * np.sin(h), (boven + 0.016) * np.sin(h)] + zet
    a = np.linspace(0, 3.6 * 2 * np.pi, 90)
    r = 0.068 + 0.012 * np.sin(a * 0.7)
    touw = np.c_[r * np.cos(a), 0.016 + DIK * a / 5.0, r * np.sin(a)] + zet
    op_dek = lambda u, v, op=0.0: (x + u, dek(x + u, z + v) + DIK + op, z + v)
    over = vloeiend([touw[-2], touw[-1], zet + (0.06, 0.16, 0.09), zet + (0.075, hoog + 0.008, 0.111), zet + (0.09, 0.15, 0.145), op_dek(0.10, 0.17, 0.02), op_dek(0.02, 0.20), op_dek(-0.09, 0.17)])
    return (p + zet, n, f), touwtje(beugel, 0.003), [touwtje(touw, DIK * 0.7), touwtje(over, DIK * 0.7)]


def samen(stukken):
    p, n, f, begin = [], [], [], 0
    for a, b, c in stukken:
        p.append(a), n.append(b), f.append(np.asarray(c).reshape(-1, 3) + begin)
        begin += len(a)
    return np.vstack(p), np.vstack(n), np.vstack(f)


def main():
    pad = os.path.join(BRON, "vlet_romp.glb")
    j, d = lees(pad)
    delen = j["meshes"][0]["primitives"]
    namen = [m["name"] for m in j["materials"]]
    if TOUW in namen:
        return print("de spullen lagen er al; voor een andere vorm eerst vlet_romp.glb uit git terughalen")
    emmer, beugel, lijn = puts()
    for naam, stukken in ((TOUW, landvast() + lijn), (PUTS, [emmer]), (next(n for n in namen if n.startswith("beslag_")), [beugel])):
        p, n, f = samen(stukken)
        buiten = np.einsum("ij,ij->i", np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]), n[f].sum(1)) < 0
        f[buiten] = f[buiten][:, [0, 2, 1]]
        if naam in STOFFEN:
            kleur, metaal, ruw = STOFFEN[naam]
            j["materials"].append(dict(name=naam, pbrMetallicRoughness=dict(baseColorFactor=[*kleur, 1.0], metallicFactor=metaal, roughnessFactor=ruw)))
            namen.append(naam)
        waar = dict(POSITION=erbij(j, d, p, "VEC3", 34962), NORMAL=erbij(j, d, n, "VEC3", 34962), TEXCOORD_0=erbij(j, d, p[:, [0, 2]], "VEC2", 34962))
        delen.append(dict(material=namen.index(naam), attributes=waar, indices=erbij(j, d, f.reshape(-1, 1), "SCALAR", 34963)))
        print(naam, len(f), "driehoeken")
    schrijf(pad, j, d)


if __name__ == "__main__":
    main()
