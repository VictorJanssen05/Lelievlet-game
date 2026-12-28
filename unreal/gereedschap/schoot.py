"""Haalt de vaste bochten van de grootschoot uit de romp van de vlet: die ligt nu mee met het echte touw (zeilkern/spel/vlet_schoot.cpp).

    python3 unreal/gereedschap/schoot.py
Draai dit na gereedschap/export.gd. Nog een keer draaien kan geen kwaad. Het stukje door het blok blijft zitten.
"""
import os

import numpy as np

from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON


def los_stuk(punten, hoeken):
    """Per driehoek het nummer van het losse stuk waar hij bij hoort."""
    _, zelfde = np.unique(punten.round(4), axis=0, return_inverse=True)
    h = zelfde.ravel()[hoeken]
    nr = np.arange(h.max() + 1)
    while True:
        was, laagst = nr.copy(), nr[h].min(1)
        for k in range(3):
            np.minimum.at(nr, h[:, k], laagst)
        nr = nr[nr]
        if (nr == was).all():
            return nr[h[:, 0]]


def main():
    pad = os.path.join(BRON, "vlet_romp.glb")
    j, d = lees(pad)
    touw = next(p for m in j["meshes"] for p in m["primitives"] if j["materials"][p["material"]]["name"].startswith("lijn_"))
    punten, hoeken = rij(j, d, touw["attributes"]["POSITION"]), rij(j, d, touw["indices"]).reshape(-1, 3)
    stuk = los_stuk(punten, hoeken)
    over = np.zeros(len(hoeken), bool)
    for s in np.unique(stuk):
        p = punten[hoeken[stuk == s]].reshape(-1, 3)
        over |= (stuk == s) & (np.ptp(p, axis=0).max() < 0.2)      # de bochten zijn een halve meter lang
    if over.all():
        return print("de bochten waren al weg")
    touw["indices"] = erbij(j, d, hoeken[over].reshape(-1, 1), "SCALAR", 34963)
    schrijf(pad, j, d)
    print(int((~over).sum()), "driehoeken weg")


if __name__ == "__main__":
    main()
