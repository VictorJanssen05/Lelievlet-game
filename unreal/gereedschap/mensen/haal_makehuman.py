#!/usr/bin/env python3
"""Haalt uit een map met MakeHuman 1.3 (data/) alleen wat het spel nodig heeft: het gewone lijf, hoe het verschuift naar meisje en kind, en vier kapsels.

    python3 -I haal_makehuman.py <map met makehuman>/data

Alles is CC0 (makehuman/LEESMIJ.md). De uitkomst, makehuman/mensen.npz en de haarplaatjes, staat in git: dit hoeft alleen opnieuw voor een ander kapsel.
"""
import os
import sys

import numpy as np
from PIL import Image

HIER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "makehuman")
HAAR = {"paardenstaart": "ponytail01", "lang": "long01", "vlecht": "braid01", "kort": "short02"}
SOORTEN = [(s, l) for s in ("male", "female") for l in ("young", "child")]


def lees_obj(pad):
    punten, plaat, vlakken, groep, nu = [], [], [], [], ""
    for regel in open(pad, encoding="utf-8"):
        t = regel.split()
        if not t:
            continue
        if t[0] == "v":
            punten.append([float(x) for x in t[1:4]])
        elif t[0] == "vt":
            plaat.append([float(x) for x in t[1:3]])
        elif t[0] == "g":
            nu = t[1]
        elif t[0] == "f":
            vlakken.append([[int(q or 0) - 1 for q in (x + "/").split("/")[:2]] for x in t[1:]])
            groep.append(nu)
    return np.array(punten), np.array(plaat), vlakken, groep


def lees_doel(pad, aantal):
    uit = np.zeros((aantal, 3))
    for regel in open(pad, encoding="utf-8"):
        t = regel.split()
        if t and t[0][0] != "#":
            uit[int(t[0])] = [float(x) for x in t[1:4]]
    return uit


def lees_kleding(pad):
    """Aan welke drie punten van het lijf elk punt vastzit, met gewicht en afstand, en langs welke maat die afstand meegroeit."""
    vast, maat, lezen = [], np.zeros((3, 3)), False
    for regel in open(pad, encoding="utf-8"):
        t = regel.split()
        if not t or t[0][0] == "#":
            continue
        if t[0] in ("x_scale", "y_scale", "z_scale"):
            maat["xyz".index(t[0][0])] = [float(x) for x in t[1:4]]
        elif t[0].startswith("verts"):
            lezen = True
        elif lezen and t[0].isdigit():
            vast.append([float(x) for x in t[:9]] if len(t) >= 9 else [float(t[0])] * 3 + [1, 0, 0, 0, 0, 0])
        elif lezen and t[0] != "material":
            break
    return np.array(vast), maat


def main():
    van = sys.argv[1]
    punten, _, vlakken, groep = lees_obj(os.path.join(van, "3dobjs", "base.obj"))
    uit = {"punten": punten.astype("f4"), "huid": np.unique([h[0] for v, g in zip(vlakken, groep) if g == "body" for h in v]).astype("i4")}
    for geslacht, leeftijd in SOORTEN:
        map_ = os.path.join(van, "targets", "macrodetails")
        d = lees_doel(os.path.join(map_, "caucasian-%s-%s.target" % (geslacht, leeftijd)), len(punten))
        d += lees_doel(os.path.join(map_, "universal-%s-%s-averagemuscle-averageweight.target" % (geslacht, leeftijd)), len(punten))
        uit["naar_%s_%s" % (geslacht, leeftijd)] = d.astype("f4")
    for naam, mh in HAAR.items():
        map_ = os.path.join(van, "hair", mh)
        p, uv, vlak, _ = lees_obj(os.path.join(map_, mh + ".obj"))
        vast, maat = lees_kleding(os.path.join(map_, mh + ".mhclo"))
        assert len(vast) == len(p), mh
        hoeken = [h for v in vlak for i in range(1, len(v) - 1) for h in (v[0], v[i], v[i + 1])]
        uit[naam + "_vast"], uit[naam + "_maat"] = vast.astype("f4"), maat.astype("f4")
        uit[naam + "_uv"], uit[naam + "_hoek"] = uv.astype("f4"), np.array(hoeken, "i4")
        Image.open(os.path.join(map_, mh + "_diffuse.png")).convert("RGBA").resize((1024, 1024), Image.LANCZOS).save(os.path.join(HIER, naam + ".png"))
    np.savez_compressed(os.path.join(HIER, "mensen.npz"), **uit)
    print({k: v.shape for k, v in uit.items()})


if __name__ == "__main__":
    main()
