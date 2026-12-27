"""Maakt Bron/haventerrein.glb en Bron/haventerrein.json: de kade, de hekken en de spullen op het terrein van Maasgroep 18 en Stella Maris.

    python3 unreal/gereedschap/haventerrein/maak_haventerrein.py      (nodig: numpy, scipy)
Opnieuw draaien na gereedschap/export.gd met haven of lopen, en na steigers/maak_steigers.py: haalt de oude kade en hekken uit haven_<nr>.glb en zet wat er staat
als muur in loopkaart.bin. Vaker draaien kan geen kwaad. De grond zelf blijft in haven_0.glb; hoe die eruitziet staat in Python/plas/haventerrein.py.
"""
import glob
import json
import os

import numpy as np

import terreinboten
import terreingras
import terreinkade
import terreinspullen
from terreinplek import A0, A1, BOLDERS, D0, HEKKEN, INHAM, KADE, Terrein

import bouw      # deze drie komen uit ../sluis en ../steigers
import lopen
import oud_weg

NAAM = "haventerrein"
WAND = 0.3                                 # MaasgroepSite.WALL_T
bouw.STOF.update({
    "hekgroen": ((0.012, 0.035, 0.018), 0.2, 0.5), "band": ((0.014, 0.014, 0.015), 0.0, 0.85), "grijs": ((0.20, 0.21, 0.21), 0.0, 0.6),
    "polyester": ((0.62, 0.62, 0.58), 0.0, 0.28), "stella_blauw": ((0.010, 0.022, 0.085), 0.0, 0.35), "dekzeil": ((0.030, 0.042, 0.055), 0.0, 0.75),
    "zeilblauw": ((0.030, 0.12, 0.33), 0.0, 0.7), "as": ((0.060, 0.056, 0.052), 0.0, 1.0), "kool": ((0.012, 0.010, 0.009), 0.0, 0.95)})


def oude_dozen():
    """Hoekpunten van wat Godot hier neerzette (_quay_wall en _fence in maasgroep_parts.gd), en waar de ronde palen stonden."""
    a0, a1, kop = INHAM
    w, h = WAND, WAND / 2
    dozen, palen = [], [(-0.5, a) for a in BOLDERS]
    for x0, z0, x1, z1, met in ((A0, -h, a0 - h, -h, True), (a1 + h, -h, A1, -h, True), (a0 - h, -h, a0 - h, kop, True), (a1 + h, -h, a1 + h, kop, True),
                                (A0 + h, -h, A0 + h, D0, False), (A1 - h, -h, A1 - h, D0, False)):
        la, ld, a, d = abs(x1 - x0), abs(z1 - z0), (x0 + x1) / 2, (z0 + z1) / 2
        dozen += [(d, a, (KADE - 1.6) / 2, ld + w, KADE + 1.6, la + w), (d, a, KADE + 0.05, ld + 0.36, 0.12, la + 0.36)]
        n = max(1, int(max(la, ld) / 2.0))
        palen += [(z0 + (z1 - z0) * i / n + 0.05, x0 + (x1 - x0) * i / n) for i in range(n + 1)] if met else []
    for x0, z0, x1, z1 in HEKKEN:
        la, ld = abs(x1 - x0), abs(z1 - z0)
        dozen.append(((z0 + z1) / 2, (x0 + x1) / 2, KADE + 0.9, max(ld, 0.04), 1.8, max(la, 0.04)))
        n = max(1, int(max(la, ld) / 2.5))
        palen += [(z0 + (z1 - z0) * i / n, x0 + (x1 - x0) * i / n) for i in range(n + 1)]
    punten = [(d + i * ld / 2, a + k * la / 2, y + j * hoog / 2) for d, a, y, ld, hoog, la in dozen for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    return punten, palen


def main():
    t = Terrein()
    terreinkade.alles(t)
    terreinboten.alles(t)
    terreinspullen.alles(t)
    t.bewaar(NAAM)
    plek = lambda d, a, y=KADE: [round(float(q), 3) for q in t.s.plek(d, a, y)]
    los = {"picknick": [plek(d, a) + [round(t.s.draai(-g), 1)] for d, a, g in terreinspullen.TAFELS],
           "bank": [plek(d, a) + [round(t.s.draai(-g), 1)] for d, a, g in terreinspullen.BANKEN],
           "struiken": [[s, *plek(d, a, KADE - 0.05), h, b, i * 97 % 360] for i, (s, d, a, h, b) in enumerate(terreinspullen.STRUIKEN)]}
    punten, palen = oude_dozen()
    wereld = np.array([t.s.plek(*p) for p in punten])
    for pad in sorted(glob.glob(os.path.join(bouw.BRON, "haven_[0-9].glb"))):
        weg = oud_weg.knip(pad, wereld)
        if weg:      # alleen daar staan ook de oude palen; elders staat op die plek iets anders, zoals de poort
            weg += oud_weg.knip(pad, palen=[t.s.plek(d, a, 0)[[0, 2]] for d, a in palen], straal=0.15, kappen=False)
        print(os.path.basename(pad), "oude kade en hekken weg:", weg, "driehoeken")
    vakjes = lopen.vakjes(NAAM + ".glb", KADE)
    for rij, half in ((terreinspullen.TAFELS, (0.75, 0.85)), (terreinspullen.BANKEN, (0.35, 0.95))):
        for d, a, g in rij:
            h = np.radians(g)
            for l in np.arange(-half[0], half[0], 0.12):
                for z in np.arange(-half[1], half[1], 0.12):
                    p = t.s.plek(d + l * np.cos(h) - z * np.sin(h), a + l * np.sin(h) + z * np.cos(h), 0)
                    vakjes.add((int(np.floor(p[0] / lopen.VAK)), int(np.floor(p[2] / lopen.VAK))))
    lopen.muren(vakjes, KADE)
    los["gras"] = terreingras.pollen(t.s)      # pas nu, want waar een muur staat groeit niets
    with open(os.path.join(bouw.BRON, NAAM + ".json"), "w", encoding="utf-8") as f:
        json.dump(los, f, separators=(",", ":"))
    print(len(los["gras"]), "pollen gras")


if __name__ == "__main__":
    main()
