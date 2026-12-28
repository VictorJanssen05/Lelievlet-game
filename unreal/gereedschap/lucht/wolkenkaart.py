"""Maakt de twee plaatjes waar de wolken uit groeien (plas/wolken.py). Alles herhaalt zich naadloos.

    python3 unreal/gereedschap/lucht/wolkenkaart.py
Bron/wolken/kaart.png: rood is waar de wolken zitten, groen waar het in het groot meer of minder bewolkt is. Elke waarde komt even vaak voor: bij een bedekking van 0,3
hoort dus precies de helderste 30 procent. Bron/wolken/korrel.png: ruis in lagen; groen is de laag boven rood, dan kost een punt in de ruimte een keer lezen.
"""
import os

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

UIT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../LelievletUnreal/Bron/wolken')
N = 1024
LAAG = (37, 17)      # zoveel vakjes schuift een laag op; staat ook in plas/wolken.py


def golf(r, vakken):
    """Vloeiende ruis met zoveel vakken over de kaart."""
    g = nd.zoom(np.pad(r.random((vakken, vakken)), 3, mode='wrap'), N / vakken, order=3, mode='grid-wrap', grid_mode=True)
    k = round(3 * N / vakken)
    return g[k:k + N, k:k + N]


def bollen(r, vakken):
    """Ronde koppen: 1 in het midden van een bol, 0 waar hij ophoudt."""
    j, i = np.mgrid[0:vakken, 0:vakken]
    p = (np.stack([i, j], -1).reshape(-1, 2) + r.random((vakken * vakken, 2))) / vakken
    y, x = (np.mgrid[0:N, 0:N] + 0.5) / N
    d = cKDTree(p % 1.0, boxsize=1.0).query(np.stack([x, y], -1).reshape(-1, 2), workers=-1)[0]
    return 1.0 - np.clip(d.reshape(N, N) * vakken, 0, 1)


def gelijk(a):
    """Elke waarde even vaak."""
    return (np.argsort(np.argsort(a.ravel())).reshape(a.shape) + 0.5) / a.size


def main():
    r = np.random.default_rng(12)
    wolk = 1.0 * golf(r, 5) + 0.55 * golf(r, 11) + 0.50 * bollen(r, 14) + 0.28 * bollen(r, 29) + 0.12 * bollen(r, 61)
    groot = golf(r, 3) + 0.5 * golf(r, 6)
    os.makedirs(UIT, exist_ok=True)
    kaart = np.stack([gelijk(wolk), gelijk(groot), np.zeros((N, N))], -1)
    Image.fromarray(np.uint8(np.clip(kaart * 256, 0, 255))).save(UIT + '/kaart.png')
    k = np.uint8(r.integers(0, 256, (256, 256)))
    Image.fromarray(np.stack([k, np.roll(k, (-LAAG[1], -LAAG[0]), (0, 1)), k * 0], -1)).save(UIT + '/korrel.png')


if __name__ == '__main__':
    main()
