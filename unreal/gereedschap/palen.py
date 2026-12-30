"""Zoekt alle palen langs en bij de steigers, de sluizen en de woonboten op, en alle bolders op de kades, en schrijft waar ze staan naar zeilkern/spel/palen.h.
Daar legt de voordekker zijn lijn omheen (spel/vastpunten.cpp). De bolders langs de kolk van een sluis staan er niet in: die geeft route/sluizen.cpp.
Nodig: numpy. Draai na gereedschap/steigers/maak_steigers.py, sluis/maak_sluis.py, haventerrein/maak_haventerrein.py en grond/woonboten.py: python3 unreal/gereedschap/palen.py"""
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
BOLDER = 0.08                        # m, straal van een ijzeren bolder waar de lus ligt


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
    """De sluizen worden nagebouwd zonder iets te bewaren: elke rechte houten paal die uit het water komt, en de bolders op de kade van de voorhavens."""
    sys.path.insert(0, os.path.join(HIER, "sluis"))
    from bouw import Bouw
    from kade import Kade, kade
    from maat import sluizen
    from voorhaven import PAAL
    uit, bolders = [], []

    def buis(self, stof, punten, straal, *a, **k):
        p = np.asarray(punten, float)
        if stof == PAAL and p[0][1] < -0.2 and np.ptp(p[:, [0, 2]], 0).max() < 0.01:
            uit.append((p[0][0], p[0][2], float(np.max(straal)), p[-1][1]))
        elif stof == "ijzer" and np.ndim(straal) == 1 and len(p) == 6 and abs(p[-1][1] - p[0][1] - 0.365) < 1e-6:      # voorhaven.bolder
            bolders.append((p[0][0], p[0][2], BOLDER, p[-1][1]))

    echt = Bouw.buis, Kade.bewaar
    Bouw.buis, Kade.bewaar = buis, lambda self, naam: None
    try:
        for s in sluizen():
            kade(s)
    finally:
        Bouw.buis, Kade.bewaar = echt
    return uit, bolders


def havenbolders():
    """Op de kade van Maasgroep 18 en Stella Maris (terreinkade.bolders)."""
    sys.path.insert(0, os.path.join(HIER, "haventerrein"))
    from terreinkade import BOVEN
    from terreinplek import BOLDERS, Assen
    return [(p[0], p[2], BOLDER, p[1]) for p in (Assen().plek(-0.30, a, BOVEN + 0.345) for a in BOLDERS)]


def woonbootpalen():
    """De vierkante stalen palen waar de woonboten aan liggen: in het model de enige dozen van staal die zo smal zijn en tot onder water gaan."""
    with open(os.path.join(BRON, "route_woonboten.glb"), "rb") as f:
        b = f.read()
    lang = struct.unpack("<I", b[12:16])[0]
    kop, data = json.loads(b[20:20 + lang]), b[28 + lang:]
    stof = [m["name"] for m in kop["materials"]]
    q = next(p for p in kop["meshes"][0]["primitives"] if stof[p["material"]] == "woonboot_staal")
    a = kop["accessors"][q["attributes"]["POSITION"]]
    v = kop["bufferViews"][a["bufferView"]]
    stap = v.get("byteStride", 12) // 4
    ruw = np.frombuffer(data, np.float32, (a["count"] - 1) * stap + 3, v.get("byteOffset", 0) + a.get("byteOffset", 0))
    p = np.stack([ruw[k::stap][:a["count"]] for k in range(3)], 1)
    uit = []
    laag = np.unique(np.round(p, 3), axis=0)
    while len(laag):      # per paal alles binnen 0,16 m van zijn eerste hoek
        bij = np.hypot(laag[:, 0] - laag[0, 0], laag[:, 2] - laag[0, 2]) < 0.29
        d, laag = laag[bij], laag[~bij]
        if np.ptp(d[:, 1]) > 1.9:
            m = (d.min(0) + d.max(0)) / 2
            uit.append((m[0], m[2], 0.12, d[:, 1].max()))
    return uit


def main():
    lijst = palen(os.path.join(BRON, "steigers.glb"))
    sluis, bolders = sluispalen()
    boot = woonbootpalen()
    lijst += [q for q in sluis + boot if min(np.hypot(q[0] - w[0], q[1] - w[1]) for w in lijst) > 0.2]
    bolders += havenbolders()
    print(len(lijst), "palen, waarvan", len(boot), "bij woonboten;", len(bolders), "bolders")
    rij = lambda l: "\n".join("\t{%.2f, %.2f, %.2f, %.2f}," % q for q in l)
    with open(UIT, "w", encoding="utf-8", newline="\n") as f:
        f.write("// Gemaakt uit de modellen met gereedschap/palen.py: alle palen en bolders van de plas en de route. In Harderhaven ligt de Avontuur niet. Niet met de hand veranderen.\n#pragma once\n\nnamespace vletspel {\n\n"
                "struct Paalplek { double x, z, r, top; };      // m; top: boven het water van de plas\ninline constexpr Paalplek PALEN[] = {\n"
                + rij(lijst) + "\n};\ninline constexpr Paalplek BOLDERS[] = {      // op de kade; top: de kop\n" + rij(bolders) + "\n};\n\n}  // namespace vletspel\n")


if __name__ == "__main__":
    main()
