"""Maakt een dol: de gaffel van gegalvaniseerd staal waar een roeiriem in ligt, met zijn pen in een potje op het boord (Bron/vlet_dol.glb).
In het model van de vlet zaten geen dollen. De maten volgen uit de riem: die is op die plek 6 cm dik (vlet_riem.glb).

    python3 unreal/gereedschap/dol.py
Het nulpunt is het hart van de riem, x wijst langs het boord naar de boeg en y omhoog. Waar hij staat: DOL in zeilkern/spel/roeier.cpp.
"""
import os

import numpy as np

from bindsels import bocht
from doekrand import op_de_lijst
from vlaggen import erbij, schrijf
from zeildoek import BRON

WIJD, DIK = 0.040, 0.0075          # m: van het midden tot het hart van een poot, en de straal van het staal
BOORD = -0.060                     # m: zo ver ligt het boord onder het hart van de riem
ROND = 14


def buis(pad, straal):
    """Een ronde staaf langs pad, met een straal per punt en dichte einden: punten, normalen en driehoeken."""
    r = np.gradient(pad, axis=0)
    r /= np.linalg.norm(r, axis=1)[:, None]
    hoek, zij = np.linspace(0, 2 * np.pi, ROND, endpoint=False), np.array([0.0, 0.0, 1.0])      # de staaf blijft in het vlak x, y
    nor = np.concatenate([np.outer(np.cos(hoek), np.cross(zij, q)) + np.outer(np.sin(hoek), zij) for q in r])
    p = np.repeat(pad, ROND, 0) + nor * np.repeat(np.broadcast_to(straal, len(pad)), ROND)[:, None]
    i, volgende = np.arange(ROND), (np.arange(ROND) + 1) % ROND
    d = [np.stack([[a + i, a + volgende, a + ROND + i], [a + volgende, a + ROND + volgende, a + ROND + i]], 2).reshape(-1, 3) for a in range(0, (len(pad) - 1) * ROND, ROND)]
    for a, kant, k in ((0, -1.0, 0), ((len(pad) - 1) * ROND, 1.0, -1)):      # de deksels, met een eigen rand
        n = len(p)
        p, nor = np.vstack([p, p[a:a + ROND], pad[k]]), np.vstack([nor, np.tile(r[k] * kant, (ROND + 1, 1))])
        d.append(np.stack([n + (volgende if kant < 0 else i), n + (i if kant < 0 else volgende), np.full(ROND, n + ROND)], 1))
    return p, nor, np.concatenate(d)


def main():
    poot = [(WIJD + 0.012, 0.052, 0.0), (WIJD + 0.002, 0.030, 0.0), (WIJD, 0.004, 0.0), (0.030, -0.026, 0.0), (0.0, -0.040, 0.0)]
    gaffel = bocht(np.array(poot + [(-x, y, z) for x, y, z in poot[-2::-1]]))
    recht = lambda *y: np.array([(0.0, q, 0.0) for q in y])
    stukken = [buis(gaffel, DIK), buis(recht(-0.040, BOORD, BOORD - 0.05), 0.0065),      # de gaffel met zijn pen
        buis(recht(BOORD - 0.004, BOORD + 0.003, BOORD + 0.006), np.array([0.024, 0.024, 0.021]))]      # het potje op het boord
    punten = np.concatenate([p for p, _, _ in stukken])
    normaal = np.concatenate([n for _, n, _ in stukken])
    begin = np.cumsum([0] + [len(p) for p, _, _ in stukken[:-1]])
    hoeken = np.concatenate([d + b for (_, _, d), b in zip(stukken, begin)])
    # met de klok mee of ertegenin: de voorkant wijst naar buiten
    vlak = np.cross(punten[hoeken[:, 1]] - punten[hoeken[:, 0]], punten[hoeken[:, 2]] - punten[hoeken[:, 0]])
    om = (vlak * normaal[hoeken].sum(1)).sum(1) < 0
    hoeken[om] = hoeken[om][:, ::-1]
    j, d = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name="vlet_dol")], buffers=[{}], bufferViews=[], accessors=[],
        materials=[dict(name="beslag_dol", pbrMetallicRoughness=dict(baseColorFactor=[0.48, 0.51, 0.54, 1.0], metallicFactor=1.0, roughnessFactor=0.5))]), bytearray()
    j["meshes"] = [dict(name="vlet_dol", primitives=[dict(material=0, attributes=dict(POSITION=erbij(j, d, punten, "VEC3", 34962), NORMAL=erbij(j, d, normaal, "VEC3", 34962),
        TEXCOORD_0=erbij(j, d, punten[:, :2] * 10.0, "VEC2", 34962)), indices=erbij(j, d, hoeken.reshape(-1, 1), "SCALAR", 34963))])]
    schrijf(os.path.join(BRON, "vlet_dol.glb"), j, d)
    op_de_lijst("vlet_dol")
    print("vlet_dol", len(hoeken), "driehoeken")


if __name__ == "__main__":
    main()
