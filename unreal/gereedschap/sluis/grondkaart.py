"""Zet op de grondkaart bij de Bergsluis gras tot onder de kade en onder het erf (Bron/kaartgrond/route_*_soort.png), en haalt gras uit de tegels bij het Kralingseverlaat.

    python3 unreal/gereedschap/sluis/grondkaart.py
De kaart heeft vakjes van een halve meter: naast de kade en om het erf bleef daardoor een golvende rand tegels over. De tegels zelf liggen in het
model (kade.py en erf() in bergkade.py), met een rechte rand. Draai dit na gereedschap/grond/kaartgrond.py en gras.py. Nog een keer draaien kan geen kwaad.
"""
import glob
import os
import re

import numpy as np
from PIL import Image

from bergkade import ERF, KOP, PAD, PAD_TOT, SCHIEPAD, SCHIEPAD_HELLING
import tuin
from maat import BRON, sluizen
from tuin import OPRIT, PRIEEL, SCHUUR, TERRAS, VLONDER

VAK, VAK_X, N = 250.0, 50.0, 512      # zie gereedschap/grond/kaartgrond.py
OVER = 0.9                            # m: zo ver steekt het gras buiten de tegels uit


def vlakken(s):
    """Waar tegels van een model liggen: langs en dwars, van en tot (m)."""
    a, b = -s.voor, s.lang + s.voorbij
    yield (a, b), (-s.half - s.breed[0], s.half + s.breed[1])
    for l in ((a, 5.5), (s.lang - 3.0, b)):
        yield l, (-KOP, KOP)
    yield ERF[0], (0.0, ERF[1])
    yield SCHIEPAD, (SCHIEPAD_HELLING[0][0] + 2 * OVER, 0.0)
    yield PAD, (0.0, PAD_TOT - 2 * OVER)      # onderaan loopt het pad over in het voetpad


def pak(a):
    """Achter elkaar gelijke waarden als aantal (u16) en waarde (u8), zoals pak() in gereedschap/grond/gras.py."""
    a = a.ravel()
    begin = np.flatnonzero(np.r_[True, a[1:] != a[:-1]])
    uit = bytearray()
    for w, n in zip(a[begin].tolist(), np.diff(np.r_[begin, len(a)]).tolist()):
        while n:
            k = min(n, 65535)
            uit += k.to_bytes(2, "little") + bytes([w])
            n -= k
    return bytes(uit)


def geen_gras():
    """Bron/graskaart.bin: geen sprieten door de tegels, de vlonder en de schuur bij het Kralingseverlaat. De kaart is van gereedschap/grond/gras.py."""
    with open(os.path.join(BRON, "graskaart.bin"), "rb") as f:
        b = np.frombuffer(f.read(), np.dtype([("n", "<u2"), ("w", "u1")]))
    k = np.repeat(b["w"], b["n"]).reshape(2400, 2400).copy()
    s = sluizen()[0].godot()
    m = np.arange(2400) - 1200 + 0.5
    x, z = np.meshgrid(m, m)
    l, d = (x - s.a[0]) * s.r[0] + (z - s.a[1]) * s.r[1], (x - s.a[0]) * s.q[0] + (z - s.a[1]) * s.q[1]
    t = np.zeros(k.shape, bool)
    for (l0, l1), (d0, d1) in (TERRAS, tuin.PAD, OPRIT, SCHUUR[:2], VLONDER[:2]):
        t |= (l > l0 - 0.5) & (l < l1 + 0.5) & (d > d0 - 0.5) & (d < d1 + 0.5)      # een pol gras is 1 m breed
    (l0, d0), r = PRIEEL[:2]
    t |= abs(l - l0) + abs(d - d0) < (r + 0.8) * 1.414
    print("graskaart: %d m2 gras weg" % (k[t] > 0).sum())
    if (k[t] > 0).any():
        k[t] = 0
        with open(os.path.join(BRON, "graskaart.bin"), "wb") as f:
            f.write(pak(k))


def main():
    geen_gras()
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
