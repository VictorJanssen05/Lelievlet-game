"""Waarmee de zeilen vastzitten: het model van een fokkenleuver, en de marllijn die het grootzeil strak tegen de gaffel trekt.

    python3 unreal/gereedschap/doekrand.py
De maten staan in zeilkern/spel/doekrand.h. Draai dit na gereedschap/export.gd: in het model uit Godot ligt de marllijn los van de gaffel,
en de leuver staat daar niet in. Nog een keer draaien kan geen kwaad.
"""
import os
import re

import numpy as np

from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON, TAPE

OOG = 0.020 + TAPE / 2      # m: het midden van het oog in het doek
ROND = 10                   # hoekjes rond een staafje
SLAG, LIJN = 0.254, 0.0035  # m: van de ene slag van de marllijn tot de volgende (bij elk oog een), en hoe dik de lijn is


def staaf(pad, dik, dicht=False):
    """Een gebogen staafje langs de punten van pad: punten, normalen en driehoeken."""
    pad = np.asarray(pad, float)
    n = len(pad)
    richting = np.roll(pad, -1, 0) - np.roll(pad, 1, 0) if dicht else np.gradient(pad, axis=0)
    richting /= np.linalg.norm(richting, axis=1)[:, None]
    hoek = np.linspace(0, 2 * np.pi, ROND, endpoint=False)
    p, nor, d = [], [], []
    for q, r in zip(pad, richting):
        a = np.cross(r, [0.0, 0.0, 1.0] if abs(r[2]) < 0.8 else [0.0, 1.0, 0.0])
        a /= np.linalg.norm(a)
        rond = np.outer(np.cos(hoek), a) + np.outer(np.sin(hoek), np.cross(r, a))
        nor.append(rond)
        p.append(q + rond * dik)
    for i in range(n if dicht else n - 1):
        for k in range(ROND):
            a, b, c, e = i * ROND + k, i * ROND + (k + 1) % ROND, (i + 1) % n * ROND + k, (i + 1) % n * ROND + (k + 1) % ROND
            d += [a, b, c, b, e, c]
    p, nor = np.concatenate(p), np.concatenate(nor)
    if not dicht:      # de uiteinden zijn dicht en een beetje bol
        for ring, q, r in ((0, pad[0], -richting[0]), ((n - 1) * ROND, pad[-1], richting[-1])):
            p, nor = np.vstack([p, q + r * dik * 0.5]), np.vstack([nor, r])
            for k in range(ROND):
                a, b = ring + k, ring + (k + 1) % ROND
                d += [len(p) - 1, b, a] if ring == 0 else [len(p) - 1, a, b]
    return p, nor, np.array(d)


def boog(x, y, straal, van, tot, n=14, plat=1.0):
    h = np.radians(np.linspace(van, tot, n))
    return np.stack([x + np.cos(h) * straal, np.full(n, y), np.sin(h) * straal * plat], 1)


def leuver():
    """Een messing schuifleuver: een huis met een pen, een bek om de stag en een beugel door het oog van het zeil.
    De stag loopt langs y door de oorsprong, het doek zit aan de kant van +x."""
    huis = 0.0115      # m: het huis zit achter de stag
    return [staaf([[huis, y, 0.0] for y in (-0.024, -0.012, 0.0, 0.012, 0.020)], 0.0052),
            staaf([[huis, y, 0.0] for y in (0.019, 0.026, 0.034)], 0.0028),
            staaf([[huis, y, 0.0] for y in (0.033, 0.036, 0.039)], 0.0048),                    # de knop van de pen
            staaf(np.vstack([[[huis, 0.012, 0.0035]], boog(0.0, 0.012, 0.0085, 40, 320), [[huis, 0.012, -0.0035]]]), 0.0024),      # de bek
            staaf(np.vstack([boog(OOG, -0.008, 0.0065, -90, 90, 9), boog(huis, -0.008, 0.0065, 90, 270, 9)]), 0.0026, True)]


def op_de_lijst(naam):
    """Het level bouwt wat in scene.json staat."""
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8") as f:
        s = f.read()
    if '"%s"' % naam not in s:
        with open(pad, "w", encoding="utf-8", newline="\n") as f:
            f.write(s.replace('"vlet_lijn":["vlet_lijn"]', '"%s":["%s"],"vlet_lijn":["vlet_lijn"]' % (naam, naam), 1))


def marllijn(naam, vak, nr, half):
    """Schuif elke slag van de lijn op zijn plek om de gaffel, die niet recht door zijn eigen as loopt. half: de halve dikte van de gaffel in m."""
    pad = os.path.join(BRON, naam + ".glb")
    j, d = lees(pad)
    deel = next(q for m in j["meshes"] for q in m["primitives"] if j["materials"][q["material"]]["name"] == vak)
    if j["materials"][deel["material"]].get("extras"):
        return
    with open(os.path.join(BRON, "..", "..", "zeilkern", "spel", "doekrand.h"), encoding="utf-8") as f:
        kop = f.read()
    stap = [float(g) for g in re.search(r"STAP\[2\] = \{(.*?)\}", kop)[1].split(",")][nr]
    onder = [float(g) for g in re.findall(r"\{(-0\.0[^{}]*)\}", kop)[nr].split(",")]
    p = rij(j, d, deel["attributes"]["POSITION"]).copy()
    slag = np.round((p[:, 1] - 0.12) / SLAG)
    top = np.array([p[slag == k][p[slag == k][:, 0].argmax()] for k in np.unique(slag)])      # waar elke slag over de gaffel heen gaat
    dx = p[:, 0] - np.interp(p[:, 1], top[:, 1], top[:, 0]) + half + LIJN
    hart = np.interp(top[:, 1], 0.1 + stap * np.arange(len(onder)), onder) + half
    dx = np.where(dx < -half, -half + (dx + half) * TAPE / 2 / (-dx.min() - half), dx)      # het stuk onder de gaffel, tot in het oog van het doek
    p[:, 0] = np.interp(p[:, 1], top[:, 1], hart) + dx
    deel["attributes"]["POSITION"] = erbij(j, d, p, "VEC3", 34962)
    j["materials"][deel["material"]]["extras"] = {"strak": True}
    schrijf(pad, j, d)
    print(naam, len(p), "punten van de marllijn verlegd")


if __name__ == "__main__":
    punten, normalen, hoeken = [], [], []
    for p, nor, d in leuver():
        hoeken.append(d + sum(len(q) for q in punten))
        punten.append(p)
        normalen.append(nor)
    j, d = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name="vlet_leuver")], buffers=[{}], bufferViews=[], accessors=[],
                materials=[dict(name="messing", pbrMetallicRoughness=dict(baseColorFactor=[0.62, 0.42, 0.17, 1.0], metallicFactor=1.0, roughnessFactor=0.32))]), bytearray()
    j["meshes"] = [dict(name="vlet_leuver", primitives=[dict(material=0, attributes=dict(
        POSITION=erbij(j, d, np.concatenate(punten), "VEC3", 34962), NORMAL=erbij(j, d, np.concatenate(normalen), "VEC3", 34962),
        TEXCOORD_0=erbij(j, d, np.zeros((sum(map(len, punten)), 2)), "VEC2", 34962)), indices=erbij(j, d, np.concatenate(hoeken).reshape(-1, 1), "SCALAR", 34963))])]
    schrijf(os.path.join(BRON, "vlet_leuver.glb"), j, d)
    op_de_lijst("vlet_leuver")
    print("leuver:", sum(map(len, hoeken)) // 3, "driehoeken")
    marllijn("vlet_gaffel", "lijn_16", 0, 0.0235)
    marllijn("schouw_gaffel", "lijn_11", 1, 0.025)
