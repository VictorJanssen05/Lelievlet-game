"""Zet op de grondkaart bij de Bergsluis gras tot onder de kade en onder het erf (Bron/kaartgrond/route_*_soort.png).

    python3 unreal/gereedschap/sluis/grondkaart.py
De kaart heeft vakjes van een halve meter: naast de kade en om het erf bleef daardoor een golvende rand tegels over. De tegels zelf liggen in het
model (kade.py en erf() in bergkade.py), met een rechte rand. Draai dit na gereedschap/grond/kaartgrond.py. Nog een keer draaien kan geen kwaad.
"""
import glob
import os
import re

import numpy as np
from PIL import Image

from bergkade import ERF, KOP, PAD, PAD_TOT
from maat import BRON, sluizen

VAK, VAK_X, N = 250.0, 50.0, 512      # zie gereedschap/grond/kaartgrond.py
OVER = 0.9                            # m: zo ver steekt het gras buiten de tegels uit


def vlakken(s):
    """Waar tegels van een model liggen: langs en dwars, van en tot (m)."""
    a, b = -s.voor, s.lang + s.voorbij
    yield (a, b), (-s.half - s.breed[0], s.half + s.breed[1])
    for l in ((a, 5.5), (s.lang - 3.0, b)):
        yield l, (-KOP, KOP)
    yield ERF[0], (0.0, ERF[1])
    yield PAD, (0.0, PAD_TOT - 2 * OVER)      # onderaan loopt het pad over in het voetpad


def main():
    s = sluizen()[1]
    for pad in glob.glob(os.path.join(BRON, "kaartgrond", "route_*_soort.png")):
        i, j = map(int, re.findall(r"route_(\d+)_(\d+)_", pad)[0])
        m = (np.arange(N) + 0.5) * VAK / N
        x, z = np.meshgrid((i - 100) * VAK + VAK_X + m, (j - 100) * VAK + m)
        l, d = (x - s.a[0]) * s.r[0] + (z - s.a[1]) * s.r[1], (x - s.a[0]) * s.q[0] + (z - s.a[1]) * s.q[1]
        k = np.zeros(x.shape, bool)
        for (l0, l1), (d0, d1) in vlakken(s):
            k |= (l > l0) & (l < l1) & (d > d0 - OVER) & (d < d1 + OVER) if d0 < 0 else (l > l0 - OVER) & (l < l1 + OVER) & (d > d0) & (d < d1 + OVER)
        if not k.any():
            continue
        t = np.asarray(Image.open(pad).convert("RGB")).copy()
        anders = int((t[k][:, 0] != 255).sum())
        t[k] = np.column_stack([np.full((k.sum(), 2), (255, 0), np.uint8), t[k][:, 2]])
        if anders:
            Image.fromarray(t).save(pad)
        print(os.path.basename(pad), "%d vakjes gras" % anders)


if __name__ == "__main__":
    main()
