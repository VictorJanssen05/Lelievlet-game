"""Maakt de botenloods van Maasgroep 18 en zijn helling: het gebouw van binnen en van buiten, het glas, de schuifdeuren, de botenkar en de bokken.

    python3 unreal/gereedschap/loods/maak_loods.py      (na elke nieuwe export van de haven uit Godot; daarna spullen.py)
Haalt eerst de oude loods en helling uit Bron/haven_0..2.glb. De maten zijn die van scripts/world/botenloods.gd, zodat lopen, botsen en klussen blijven kloppen.
"""
import glob
import os
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HIER, os.path.join(HIER, "..", "steigers")]
from bouwer import BRON, KADE, LANGS, NUL, UIT, Loods, bewaar_verf      # noqa: E402
import binnenkant as binnen      # noqa: E402
import buitenkant as buiten      # noqa: E402
import inboedel      # noqa: E402
import platen      # noqa: E402
from oud_weg import knip      # noqa: E402
import glb      # noqa: E402


def oud(q, naam):
    """Punten van de oude loods en helling, in de maten a (langs de kade) en d (naar het water)."""
    if naam == "mat_78":      # de magnolia, die hangt er met een tak boven
        return np.zeros(len(q), bool)
    xz = q[:, [0, 2]] - NUL
    a, d, y = xz @ LANGS, xz @ UIT, q[:, 1] - KADE

    def vak(a0, a1, d0, d1, y0, y1):
        return (a > a0) & (a < a1) & (d > d0) & (d < d1) & (y > y0) & (y < y1)
    zaal = vak(2.3, 13.28, -20.72, -10.99, -0.01, 2.92) | vak(2.3, 13.35, -20.72, -10.99, 0.02, 0.06) | vak(4.59, 11.01, -11.1, -10.86, -0.01, 2.72)
    gevel = vak(13.2, 13.48, -19.72, -10.88, -0.01, 3.02)
    helling = vak(18.49, 22.51, -20.86, -0.35, -2.4, 0.075) & ~vak(20.64, 21.16, -20.65, -20.05, -1, 1)
    return zaal | gevel | helling


def meld():
    """Alleen modellen die in scene.json staan komen in het level (Python/plas_bouw.py). De rest van dat bestand blijft zoals het is."""
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()
    kop, erbij = '{"bestanden":{', '"haven_loods":["haven_loods","haven_loods_glas","haven_loods_spullen"],'
    assert tekst.startswith(kop)
    if erbij not in tekst:
        with open(pad, "w", encoding="utf-8", newline="") as f:
            f.write(kop + erbij + tekst[len(kop):])


def los(naam, vul, *meer):
    b = Loods(zaad=len(naam))
    vul(b, *meer)
    b.bewaar(naam)


def main():
    for pad in sorted(glob.glob(os.path.join(BRON, "haven_[0-9].glb"))):
        weg = np.concatenate([p[oud(p, naam)] for naam, p, _ in glb.lees(pad)])
        print(os.path.basename(pad), knip(pad, weg), "driehoeken weg")
    b, glas = Loods(), Loods()
    binnen.alles(b, glas)
    inboedel.alles(b)
    buiten.gevel(b)
    buiten.pui(b)
    buiten.talud(b)
    for q, naam in ((b, "haven_loods"), (glas, "haven_loods_glas")):
        q.naar_kaart()
        q.bewaar(naam)
    los("loods_deur_l", buiten.deur, -1)
    los("loods_deur_r", buiten.deur, 1)
    los("loods_kar", buiten.kar)
    los("loods_wiel", buiten.wiel)
    los("loods_bok", buiten.bok)
    platen.maak()
    bewaar_verf()
    meld()


if __name__ == "__main__":
    main()
