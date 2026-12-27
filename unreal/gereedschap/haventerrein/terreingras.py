"""Waar het gemaaide gras op het haventerrein staat: pollen van groei_weide op dezelfde plekken waar VELD in Python/plas/haventerrein.py gras tekent."""
import os
import struct

import numpy as np

import lopen      # uit ../sluis
from terreinplek import KADE

STAP = 0.36                             # m tussen de pollen; een pol is bij breedte 1 ongeveer 1,6 m breed
GEBIED = (-34.0, -1.0, -9.0, 29.0)      # d van, d tot, a van, a tot
RAND = 0.30                             # zover van de rand van het gras, want die is rafelig


def _vak(d, a, d0, d1, a0, a1):
    return np.minimum(np.minimum(d - d0, d1 - d), np.minimum(a - a0, a1 - a))


def veld(d, a):
    """Meter tot de rand, positief is in het gras. Zelfde sommen als VELD, zonder de rafels."""
    ran = 13.15 + np.maximum(-32.6 - d, 0) * 1.6 + np.maximum(d + 21.6, 0) * 1.2
    v = np.minimum(np.minimum(a - ran, 28.95 - a), np.minimum(d + 33.6, -14.0 - d))
    v = np.minimum(v, -_vak(d, a, -21.0, -10.0, 18.35, 22.75))
    v = np.minimum(v, -np.maximum(_vak(d, a, -40.0, -30.7, 22.9, 30.0), _vak(d, a, -31.5, -26.6, 23.85, 30.0)))
    return np.maximum(v, np.maximum(_vak(d, a, -13.7, -1.05, 23.0, 28.95), _vak(d, a, -30.0, -9.2, -8.8, 1.0)))


def _muren():
    """Leest de loopkaart (zoals lopen.muren hem schrijft): geeft een functie die zegt of er op (x, z) een muur staat."""
    with open(os.path.join(lopen.BRON, "loopkaart.bin"), "rb") as f:
        b = f.read()
    land, per = lopen.N * lopen.N * 2, 4 + lopen.TEGEL * lopen.TEGEL * 2
    plek = {struct.unpack_from("<hh", b, land + 4 + i * per): land + 8 + i * per for i in range(struct.unpack_from("<i", b, land)[0])}

    def muur(x, z):
        x, z = int(np.floor(x / lopen.VAK)), int(np.floor(z / lopen.VAK))
        van = plek.get((x >> 6, z >> 6))
        return van is not None and bool(struct.unpack_from("<h", b, van + ((z & 63) * lopen.TEGEL + (x & 63)) * 2)[0] & 1)
    return muur


def pollen(s):
    """Rijen [x, y, z, draai, breedte, hoogte]. s: Assen uit terreinplek.py."""
    r, muur = np.random.default_rng(18), _muren()
    d0, d1, a0, a1 = GEBIED
    uit = []
    for d in np.arange(d0, d1, STAP):
        for a in np.arange(a0, a1, STAP):
            p, q = d + r.uniform(-0.16, 0.16), a + r.uniform(-0.16, 0.16)
            draai, breed, hoog, v = r.uniform(0, 360), r.uniform(0.50, 0.75), r.uniform(0.06, 0.11), float(veld(p, q))
            if v < RAND:
                continue
            x, _, z = s.plek(p, q, 0)
            if any(muur(x + i, z + k) for i in (-0.2, 0.2) for k in (-0.2, 0.2)):      # een gebouw, bank of hek
                continue
            uit.append([round(float(x), 2), round(KADE - 0.005, 3), round(float(z), 2), round(draai), round(min(breed, 0.25 + v), 2), round(hoog, 3)])
    return uit
