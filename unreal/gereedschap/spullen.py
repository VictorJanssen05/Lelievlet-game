"""Legt in de kuip van de vlet en de schouw wat er in het echt ook ligt: een opgeschoten landvast aan stuurboord en een puts om te hozen aan bakboord.
In de vlet liggen ze net achter de voorste doft, in de schouw half onder de middelste. Zo zijn ze vrij van ieders voeten (aan_boord.bin), ook bij
het hijsen naast de mast, en van de schoten (VLOER in zeilkern/spel/vlet_schoot.cpp). De schouw krijgt ook zijn tweede riem, aan bakboord.

    python3 unreal/gereedschap/spullen.py
Draai dit na gereedschap/export.gd en gereedschap/schoot.py. Nog een keer draaien kan geen kwaad. Meters, in de assen van de boot.
"""
import os

import numpy as np

from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON

TOUW, PUTS = "touw_landvast", "puts_rubber"
STOFFEN = {TOUW: ([0.56, 0.47, 0.31], 0.0, 0.85), PUTS: ([0.020, 0.021, 0.022], 0.0, 0.62)}
DIK = 0.006                         # m, straal van een landvast van 12 mm


# per boot: midden van de landvast en van de puts (x, z), en de hoogte van de buikdenning, gemeten aan het model: hoogte bij x = 0 en hoe hij afloopt
BOTEN = {"vlet_romp": ((0.25, 0.30), (0.23, -0.33), (-0.1100, -0.0275)), "schouw_romp": ((-0.60, 0.42), (-0.60, -0.42), (-0.2150, 0.0))}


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


def landvast(plek, vloer):
    """Zeven bochten die net niet op elkaar liggen, dwars in de boot, met een paar slagen om het midden en het losse eind ernaast."""
    x0, z0, slagen = *plek, 7
    a = np.linspace(0.0, slagen * 2 * np.pi, slagen * 30)
    r = 0.145 + 0.014 * np.sin(a * 0.37 + 0.8) + 0.008 * np.sin(a * 1.13)
    x, z = x0 + r * 0.70 * np.sin(a) + 0.010 * np.cos(a * 0.43), z0 + r * 1.30 * np.cos(a) + 0.010 * np.sin(a * 0.61)
    ring = np.c_[x, vloer(x) + DIK * (1.0 + 1.5 * a / (2 * np.pi)), z]
    b = np.linspace(0.0, 5 * 2 * np.pi, 5 * 16)
    slag = np.c_[x0 - 0.100 + 0.030 * np.sin(b), vloer(x0) + 0.036 + 0.044 * np.cos(b), z0 - 0.025 + 0.05 * b / b[-1]]
    return [touwtje(ring, DIK), touwtje(slag, DIK)]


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


def puts(plek, vloer):
    """Een zwarte rubberen puts van 24 cm hoog, met zijn hengsel om en een eind touw erin."""
    x, z, hoog, onder, boven = *plek, 0.24, 0.095, 0.130
    vorm = [(0.0, 0.0), (onder - 0.004, 0.0), (onder, 0.004)] + [(onder + (boven - onder) * t, hoog * t) for t in (0.1, 0.5, 0.9)]
    vorm += [(boven + 0.006, hoog * 0.93), (boven + 0.007, hoog - 0.004), (boven + 0.003, hoog), (boven - 0.003, hoog - 0.003)]
    vorm += [(onder - 0.005 + (boven - onder) * t, hoog * t) for t in (0.9, 0.5, 0.06)] + [(onder - 0.02, 0.008), (0.0, 0.008)]
    p, n, f = draai(vorm)
    zet = np.array([x, vloer(x), z])
    h = np.linspace(0, np.pi, 24)
    beugel = np.c_[(boven + 0.008) * np.cos(h), hoog - 0.018 + 0.012 * np.sin(h), (boven + 0.016) * np.sin(h)] + zet
    a = np.linspace(0, 3.6 * 2 * np.pi, 90)
    r = 0.068 + 0.012 * np.sin(a * 0.7)
    touw = np.c_[r * np.cos(a), 0.016 + DIK * a / 5.0, r * np.sin(a)] + zet
    op_vloer = lambda u, v, op=0.0: (x + u, vloer(x + u) + DIK + op, z + v)
    over = vloeiend([touw[-2], touw[-1], zet + (0.06, 0.16, 0.09), zet + (0.075, hoog + 0.008, 0.111), zet + (0.09, 0.15, 0.145), op_vloer(0.10, 0.17, 0.02), op_vloer(0.02, 0.20), op_vloer(-0.09, 0.17)])
    return (p + zet, n, f), touwtje(beugel, 0.003), [touwtje(touw, DIK * 0.7), touwtje(over, DIK * 0.7)]


def samen(stukken):
    p, n, f, begin = [], [], [], 0
    for a, b, c in stukken:
        p.append(a), n.append(b), f.append(np.asarray(c).reshape(-1, 3) + begin)
        begin += len(a)
    return np.vstack(p), np.vstack(n), np.vstack(f)


def tweede_riem(j, d):
    """De riem van de schouw ligt aan stuurboord op de doften; dezelfde nog eens aan bakboord."""
    nr = next(i for i, m in enumerate(j["materials"]) if m["name"].startswith("oregon_pine"))
    deel = next(q for q in j["meshes"][0]["primitives"] if q["material"] == nr)
    p, n, uv = (rij(j, d, deel["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
    f = rij(j, d, deel["indices"]).reshape(-1, 3).astype(int)
    f = f[(p[f][:, :, 2] > 0.4).all(1)]      # de rest is het stuk hout voor de fok
    welke, f = np.unique(f, return_inverse=True)
    om = np.array([1.0, 1.0, -1.0])
    return p[welke] * om, n[welke] * om, uv[welke], f.reshape(-1, 3)


def zet(boot):
    pad = os.path.join(BRON, boot + ".glb")
    j, d = lees(pad)
    delen = j["meshes"][0]["primitives"]
    namen = [m["name"] for m in j["materials"]]
    if TOUW in namen:
        return print("%s: de spullen lagen er al; voor een andere vorm eerst %s.glb uit git terughalen" % (boot, boot))
    plek_touw, plek_puts, (hoog, af) = BOTEN[boot]

    def vloer(x):
        return hoog + af * x

    def bij(naam, p, n, uv, f):
        buiten = np.einsum("ij,ij->i", np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]), n[f].sum(1)) < 0
        f[buiten] = f[buiten][:, [0, 2, 1]]
        waar = dict(POSITION=erbij(j, d, p, "VEC3", 34962), NORMAL=erbij(j, d, n, "VEC3", 34962), TEXCOORD_0=erbij(j, d, uv, "VEC2", 34962))
        delen.append(dict(material=namen.index(naam), attributes=waar, indices=erbij(j, d, f.reshape(-1, 1), "SCALAR", 34963)))
        print(boot, naam, len(f), "driehoeken")
    if boot == "schouw_romp":
        bij(next(n for n in namen if n.startswith("oregon_pine")), *tweede_riem(j, d))
    emmer, beugel, lijn = puts(plek_puts, vloer)
    for naam, stukken in ((TOUW, landvast(plek_touw, vloer) + lijn), (PUTS, [emmer]), (next(n for n in namen if n.startswith("beslag_")), [beugel])):
        p, n, f = samen(stukken)
        if naam in STOFFEN:
            kleur, metaal, ruw = STOFFEN[naam]
            j["materials"].append(dict(name=naam, pbrMetallicRoughness=dict(baseColorFactor=[*kleur, 1.0], metallicFactor=metaal, roughnessFactor=ruw)))
            namen.append(naam)
        bij(naam, p, n, p[:, [0, 2]], f)
    schrijf(pad, j, d)


if __name__ == "__main__":
    for boot in BOTEN:
        zet(boot)
