"""Zoekt alle ronde palen langs en bij de steigers en bij de sluizen op en schrijft waar ze staan naar zeilkern/spel/palen.h; daar legt de voordekker zijn lijn omheen (voordek.cpp).
Nodig: numpy. Draai na gereedschap/steigers/maak_steigers.py en gereedschap/sluis/maak_sluis.py: python3 unreal/gereedschap/palen.py"""
import json
import os
import struct
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "../LelievletUnreal/Bron")
UIT = os.path.join(HIER, "../zeilkern/spel/palen.h")
HOEKEN = 16                          # zoveel heeft een paal er in steigers/planken.py
PUNTEN = 4 * (HOEKEN + 1) + HOEKEN   # twee ringen en de kop
SOORT_PAAL = 2.0


def lees(pad):
    """Plek en soort (uv 1) van alle punten van de steigers."""
    with open(pad, "rb") as f:
        b = f.read()
    lang = struct.unpack("<I", b[12:16])[0]
    kop, data = json.loads(b[20:20 + lang]), b[28 + lang:]
    a = kop["meshes"][0]["primitives"][0]["attributes"]

    def rij(naam, breed):
        q = kop["accessors"][a[naam]]
        v = kop["bufferViews"][q["bufferView"]]
        stap = v.get("byteStride", breed * 4) // 4
        ruw = np.frombuffer(data, np.float32, (q["count"] - 1) * stap + breed, v.get("byteOffset", 0) + q.get("byteOffset", 0))
        return np.stack([ruw[k::stap][:q["count"]] for k in range(breed)], 1)

    return rij("POSITION", 3), rij("TEXCOORD_1", 2)


def palen(pad):
    p, w = lees(pad)
    p = p[np.abs(w[:, 1] - SOORT_PAAL) < 0.1]
    assert len(p) and len(p) % PUNTEN == 0, "planken.py maakt de palen nu anders"
    uit = []
    for q in p.reshape(-1, PUNTEN, 3):
        plek = q[:HOEKEN].mean(0)
        r = np.hypot(q[:, 0] - plek[0], q[:, 2] - plek[2]).max()
        assert r < 0.4, "dit is geen paal"
        uit.append((plek[0], plek[2], r, q[:, 1].max()))
    return uit


def sluispalen():
    """De sluizen worden nagebouwd zonder iets te bewaren; elke rechte houten paal die uit het water komt telt mee."""
    sys.path.insert(0, os.path.join(HIER, "sluis"))
    from bouw import Bouw
    from kade import Kade, kade
    from maat import sluizen
    from voorhaven import PAAL
    uit = []

    def buis(self, stof, punten, straal, *a, **k):
        p = np.asarray(punten, float)
        if stof == PAAL and p[0][1] < -0.2 and np.ptp(p[:, [0, 2]], 0).max() < 0.01:
            uit.append((p[0][0], p[0][2], float(np.max(straal)), p[-1][1]))

    echt = Bouw.buis, Kade.bewaar
    Bouw.buis, Kade.bewaar = buis, lambda self, naam: None
    try:
        for s in sluizen():
            kade(s)
    finally:
        Bouw.buis, Kade.bewaar = echt
    return uit


def main():
    lijst = palen(os.path.join(BRON, "steigers.glb"))
    lijst += [q for q in sluispalen() if min(np.hypot(q[0] - w[0], q[1] - w[1]) for w in lijst) > 0.2]
    print(len(lijst), "palen")
    regels = ["\t{%.2f, %.2f, %.2f, %.2f}," % q for q in lijst]
    with open(UIT, "w", encoding="utf-8", newline="\n") as f:
        f.write("// Gemaakt uit steigers.glb en de sluizen met gereedschap/palen.py: alle palen van de plas en de route. In Harderhaven ligt de Avontuur niet. Niet met de hand veranderen.\n#pragma once\n\nnamespace vletspel {\n\n"
                "struct Paalplek { double x, z, r, top; };      // m; top: boven het water van de plas\ninline constexpr Paalplek PALEN[] = {\n"
                + "\n".join(regels) + "\n};\n\n}  // namespace vletspel\n")


if __name__ == "__main__":
    main()
