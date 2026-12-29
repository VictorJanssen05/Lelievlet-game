"""Maakt Bron/bami_hoogte.bin: hoe hoog alles rond het balkon van Maasgroep 18 is, en de boten van bovenaf. Zo weet het spel waar een bamischijf op valt.

    python3 unreal/gereedschap/balkon/hoogtes.py      (na maak_balkon.py, en als de haven of een romp een ander model krijgt; duurt ongeveer een minuut)
Vorm: het aantal rasters, en van elk: naam (12 letters), x en z van de hoek, maat van een vakje (m, float32), rijen lang en breed (int32), en de hoogtes in cm
(int16, NIKS waar niets is), rij voor rij langs x. Het eerste is de haven op de kaart, de rest zijn boten in hun eigen assen. Gelezen door zeilkern/spel/bamibaan.cpp.
"""
import json
import os
import struct
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, "..", "sluis"), os.path.join(HIER, "..", "loods")]
import sluisraster      # noqa: E402
from bouwer import BRON, op_kaart      # noqa: E402

ROND, VAK, BOOTVAK, HOOGST = 42.0, 0.25, 0.10, 12.0      # m rond het balkon; m per vakje; hogere dingen (bomen, masten) tellen niet mee
NIKS = -30000
VAST = ("haven_0", "haven_1", "haven_2", "haven_loods", "haven_loods_balkon", "haven_loods_frituur", "haventerrein", "jachtboten_wal", "haven_boten")
BOOM = ("mat_78", "blad", "schors")      # de magnolia
BOTEN = {"vlet": ("vlet_romp",), "schouw": ("schouw_romp",), "aphrodite": ("haven_aphrodite",)}
DELEN = ("romp", "motor", "dak", "pijp", "zijwand_bb", "zijwand_sb", "voorraam", "achterraam", "deur")


def driehoeken(naam):
    import glb
    for stof, p, f in glb.lees(os.path.join(BRON, naam + ".glb")):
        if not stof.startswith(BOOM):
            yield p[f].astype(float)


def raster(stukken, vak, x0, z0, nx, nz, hoogst):
    """stukken: driehoeken (n, 3, 3). De rekenmethode staat in gereedschap/sluis/sluisraster.py."""
    oud = sluisraster.driehoeken
    sluisraster.driehoeken = lambda naam, stoffen: [stukken[naam]]
    try:
        top = sluisraster.hoogte(range(len(stukken)), ("",), x0, z0, nx, nz, vak, hoogst)
    finally:
        sluisraster.driehoeken = oud
    return np.where(top <= sluisraster.NIKS + 0.01, NIKS, np.round(top * 100)).astype("<i2")


def boot(delen):
    """delen: [(model, verschuiving)]."""
    stukken = [t + np.asarray(weg, float) for naam, weg in delen for t in driehoeken(naam)]
    p = np.concatenate(stukken).reshape(-1, 3)
    laag, hoog = np.floor(p.min(0) / BOOTVAK).astype(int), np.ceil(p.max(0) / BOOTVAK).astype(int)
    return stukken, BOOTVAK, int(laag[0]), int(laag[2]), int(hoog[0] - laag[0]), int(hoog[2] - laag[2]), 99.0


def motorboten():
    with open(os.path.join(BRON, "motorboot_beeld.json"), encoding="utf-8") as f:
        for b in json.load(f)["boten"]:
            plek = {}
            for d in b["delen"]:
                plek[d["deel"]] = np.asarray(d["plek"], float) + plek.get(d["ouder"], 0.0)
            yield b["sleutel"], [(b["sleutel"] + "_" + d, plek[d]) for d in DELEN if d in plek]


def main():
    midden = op_kaart([(-9.5, 0.0, -4.0)])[0]
    x0, z0, n = int((midden[0] - ROND) // VAK), int((midden[2] - ROND) // VAK), int(2 * ROND / VAK)
    werk = {"haven": ([t for naam in VAST for t in driehoeken(naam)], VAK, x0, z0, n, n, HOOGST)}
    for naam, delen in BOTEN.items():
        werk[naam] = boot([(d, (0, 0, 0)) for d in delen])
    for naam, delen in motorboten():
        werk[naam] = boot(delen)
    uit = [struct.pack("<i", len(werk))]
    for naam, (stukken, vak, x, z, nx, nz, hoogst) in werk.items():
        top = raster(stukken, vak, x, z, nx, nz, hoogst)
        er = top[top > NIKS]
        print("%-10s %4d bij %4d, %.2f tot %.2f m" % (naam, nx, nz, er.min() / 100, er.max() / 100))
        uit.append(struct.pack("<12s3f2i", naam.encode(), x * vak, z * vak, vak, nx, nz) + top.tobytes())
    with open(os.path.join(BRON, "bami_hoogte.bin"), "wb") as f:
        f.write(b"".join(uit))


if __name__ == "__main__":
    main()
