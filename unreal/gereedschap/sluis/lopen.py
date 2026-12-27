"""Zet de huisjes, hekken en palen op de kade van het Kralingseverlaat als muur in Bron/loopkaart.bin, zodat je er niet doorheen loopt.

    python3 unreal/gereedschap/sluis/lopen.py [andere uitvoer]
Draai dit na maak_sluis.py en na elke nieuwe loopkaart uit Godot (delen=lopen). Nog een keer draaien kan geen kwaad.
De Bergsluis ligt buiten de loopkaart. Over de dichte deuren lopen regelt zeilkern/spel/vlet_sluis.cpp.
"""
import json
import os
import struct
import sys

import numpy as np

from maat import BRON, sluizen

N, TEGEL, VAK, NIETS = 1201, 64, 0.25, -32768      # zoals zeilkern/wal/loopkaart.h
ONDER, BOVEN = 0.35, 1.7                           # m boven de kade: wat daartussen zit houdt je tegen


def driehoeken(naam):
    with open(os.path.join(BRON, naam), "rb") as f:
        b = f.read()
    n = struct.unpack_from("<I", b, 12)[0]
    j, d = json.loads(b[20:20 + n]), b[28 + n:]

    def lees(i, soort, breed):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        return np.frombuffer(d, soort, a["count"] * breed, v.get("byteOffset", 0) + a.get("byteOffset", 0))
    for m in j["meshes"]:
        for p in m["primitives"]:
            q = lees(p["attributes"]["POSITION"], "<f4", 3).reshape(-1, 3)
            i = lees(p["indices"], {5121: "u1", 5123: "<u2", 5125: "<u4"}[j["accessors"][p["indices"]]["componentType"]], 1)
            yield q[i.astype(int)].reshape(-1, 3, 3)


def vakjes(kade, naam="route_kade_0.glb"):
    """De vakjes van 0,25 m waar iets staat dat je tegenhoudt."""
    uit = set()
    for t in driehoeken(naam):
        t = t[(t[:, :, 1].max(1) > kade + ONDER) & (t[:, :, 1].min(1) < kade + BOVEN)]
        for a, b, c in t.astype(float):
            n = max(2, int(max(np.linalg.norm(b - a), np.linalg.norm(c - a), np.linalg.norm(c - b)) / 0.1) + 1)
            u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n))
            m = u + v <= 1.0001
            p = a + u[m][:, None] * (b - a) + v[m][:, None] * (c - a)
            p = p[(p[:, 1] > kade + ONDER) & (p[:, 1] < kade + BOVEN)]
            uit.update(map(tuple, np.unique(np.floor(p[:, [0, 2]] / VAK).astype(int), axis=0)))
    return uit


def main():
    kade = sluizen()[0].kade
    muren(vakjes(kade), kade, sys.argv[1] if len(sys.argv) > 1 else None)


def muren(waar, kade, uit=None):
    """Zet vakjes als muur in de loopkaart; ook gebruikt door ../haventerrein."""
    pad = os.path.join(BRON, "loopkaart.bin")
    with open(pad, "rb") as f:
        b = bytearray(f.read())
    land, per = N * N * 2, 4 + TEGEL * TEGEL * 2
    aantal = struct.unpack_from("<i", b, land)[0]
    plek = {struct.unpack_from("<hh", b, land + 4 + i * per): land + 8 + i * per for i in range(aantal)}
    tel = mis = 0
    for x, z in waar:
        van = plek.get((x >> 6, z >> 6))
        if van is None:
            mis += 1
            continue
        van += ((z & 63) * TEGEL + (x & 63)) * 2
        oud = struct.unpack_from("<h", b, van)[0]
        nieuw = (int(kade * 1000) if oud & ~1 == NIETS else oud) | 1
        tel += nieuw != oud
        struct.pack_into("<h", b, van, nieuw)
    with open(uit or pad, "wb") as f:
        f.write(b)
    print("%d vakjes muur erbij, %d buiten de kaart" % (tel, mis))


if __name__ == "__main__":
    main()
