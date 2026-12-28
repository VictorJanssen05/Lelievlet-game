"""Bouwt onderdelen van een sluis uit balken, buizen en platen, en schrijft ze als glb.

uv 0 = meters op de foto (hout: dwars op de nerf en langs de nerf; steen: opzij en omlaag). uv 1 = (eigen getal van 0 tot 1 voor de tint,
welk water erbij hoort: 0 de kolk, 1 en 2 het water buiten; van een deur 1 de hoge en 2 de lage kant). Zie Python/plas/sluis.py.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "grond"))
import glb      # noqa: E402

from maat import BRON      # noqa: E402

# effen verf en metaal: (kleur lineair, metaal, ruwheid). De stoffen met een foto staan in Python/plas/sluis.py
STOF = {
    "zink": ((0.34, 0.36, 0.37), 0.85, 0.42), "ijzer": ((0.030, 0.029, 0.028), 0.6, 0.55), "roest": ((0.12, 0.052, 0.026), 0.35, 0.75),
    "groen": ((0.012, 0.085, 0.062), 0.0, 0.42), "wit": ((0.70, 0.70, 0.67), 0.0, 0.45), "rood": ((0.46, 0.014, 0.012), 0.0, 0.42),
    "roze": ((0.80, 0.075, 0.21), 0.0, 0.5), "oranje": ((0.80, 0.075, 0.012), 0.0, 0.5), "geel": ((0.72, 0.36, 0.012), 0.0, 0.45),
    "blauw": ((0.008, 0.045, 0.24), 0.0, 0.4), "zwart": ((0.010, 0.010, 0.011), 0.0, 0.5), "touw": ((0.36, 0.28, 0.17), 0.0, 0.9),
    "glas": ((0.016, 0.022, 0.024), 0.0, 0.06), "dakleer": ((0.050, 0.048, 0.045), 0.0, 0.9), "grond": ((0.030, 0.019, 0.010), 0.0, 0.95),
    "nok": ((0.150, 0.075, 0.050), 0.0, 0.85),
    "golfplaat": ((0.058, 0.086, 0.125), 0.0, 0.75), "tentdoek": ((0.006, 0.105, 0.066), 0.0, 0.7), "tentdak": ((0.030, 0.300, 0.190), 0.0, 0.6), "grijs": ((0.30, 0.31, 0.32), 0.0, 0.7),
    "blad": ((0.035, 0.080, 0.014), 0.0, 0.8), "terracotta": ((0.33, 0.105, 0.045), 0.0, 0.8), "kunststof": ((0.52, 0.58, 0.55), 0.0, 0.25),
}


class Bouw:
    def __init__(self, zaad=7):
        self.delen, self.r = {}, np.random.default_rng(zaad)

    def _erbij(self, stof, p, n, uv, tint, water):
        """Een bol vlak; n wijst naar buiten."""
        p, uv = np.asarray(p, float), np.asarray(uv, float)
        n = np.asarray(n, float)
        gem = n if n.ndim == 1 else n.mean(0)
        if np.cross(p[1] - p[0], p[2] - p[0]) @ gem < 0:
            p, uv = p[::-1], uv[::-1]
            n = n if n.ndim == 1 else n[::-1]
        d = self.delen.setdefault(stof, [[], [], [], [], [], 0])
        k = len(p)
        for lijst, w in zip(d, (p, np.broadcast_to(n, (k, 3)), uv, np.tile((tint, water), (k, 1)), [(d[5], d[5] + i, d[5] + i + 1) for i in range(1, k - 1)])):
            lijst.append(np.asarray(w))
        d[5] += k

    def balk(self, stof, midden, halven, nerf=None, water=0, af=0.0, langs=None, tint=None):
        """Blok met drie halve ribben (vectoren). nerf: welke rib met de nerf mee loopt. af: afgeschuinde randen (m). langs: vaste richting, dan loopt de foto door."""
        m, h = np.asarray(midden, float), np.asarray(halven, float)
        lang = np.linalg.norm(h, axis=1)
        e = h / lang[:, None]
        tint = self.r.random() if tint is None else tint
        los = self.r.random(2) * 7
        af = min(af, lang.min() * 0.45)

        def uv(p, as_):
            if nerf is None:
                p = np.asarray(p)
                v = np.asarray(langs if langs is not None else e[0])
                w = np.cross(v, [0, 1, 0])
                return np.column_stack([p @ (v if abs(e[as_] @ v) < 0.7 else w), p @ w if abs(e[as_][1]) > 0.7 else -p[:, 1]])
            t = nerf if as_ != nerf else (nerf + 1) % 3
            return np.column_stack([(p - m) @ e[3 - as_ - t], (p - m) @ e[t]]) + los
        for i in range(3):
            j, k = (i + 1) % 3, (i + 2) % 3
            for s in (-1, 1):
                c = [m + e[i] * s * lang[i] + e[j] * a * (lang[j] - af) + e[k] * b * (lang[k] - af) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                self._erbij(stof, c, e[i] * s, uv(np.array(c), i), tint, water)
                if af:
                    for t in (-1, 1):      # de schuine rand tussen dit vlak en dat van rib j
                        c = [m + e[i] * s * (lang[i] - af * x) + e[j] * t * (lang[j] - af * (1 - x)) + e[k] * b * (lang[k] - af) for x, b in ((0, -1), (0, 1), (1, 1), (1, -1))]
                        self._erbij(stof, c, (e[i] * s + e[j] * t) / np.sqrt(2), uv(np.array(c), i), tint, water)
        if af:
            for s in np.ndindex(2, 2, 2):
                t = np.array(s) * 2 - 1
                c = [m + sum(e[i] * t[i] * (lang[i] - (0 if i == j else af)) for i in range(3)) for j in range(3)]
                self._erbij(stof, c, (t[:, None] * e).sum(0) / np.sqrt(3), uv(np.array(c), 0), tint, water)

    def buis(self, stof, punten, straal, hoeken=8, water=0, dicht=True, strak=False):
        """Ronde buis langs punten, met een straal of een straal per punt. strak: elk stuk apart, voor een bocht met een knik."""
        p = np.asarray(punten, float)
        s = np.broadcast_to(straal, len(p)).astype(float)
        if strak:
            for i in range(len(p) - 1):
                self.buis(stof, p[i:i + 2], s[i:i + 2], hoeken, water, dicht)
            return
        ri = np.gradient(p, axis=0) if len(p) > 2 else np.tile(p[1] - p[0], (2, 1))
        ri /= np.linalg.norm(ri, axis=1)[:, None]
        u = np.cross(ri[0], [0, 1, 0] if abs(ri[0][1]) < 0.9 else [1, 0, 0])
        ringen, tint, los = [], self.r.random(), self.r.random(2) * 7
        h = np.arange(hoeken + 1) / hoeken * 2 * np.pi
        weg = 0.0
        for i in range(len(p)):
            u = u - ri[i] * (u @ ri[i])
            u /= np.linalg.norm(u)
            n = np.cos(h)[:, None] * u + np.sin(h)[:, None] * np.cross(ri[i], u)
            weg += np.linalg.norm(p[i] - p[i - 1]) if i else 0.0
            ringen.append((p[i] + n * s[i], n, np.column_stack([h * s[i], np.full(hoeken + 1, weg)]) + los))
        for a, b in zip(ringen, ringen[1:]):
            for i in range(hoeken):
                self._erbij(stof, [a[0][i], a[0][i + 1], b[0][i + 1], b[0][i]], [a[1][i], a[1][i + 1], b[1][i + 1], b[1][i]], [a[2][i], a[2][i + 1], b[2][i + 1], b[2][i]], tint, water)
        if dicht:
            for k, op in ((0, -1), (-1, 1)):
                if s[k] > 0.004:
                    self._erbij(stof, ringen[k][0][:-1], ri[k] * op, ringen[k][2][:-1], tint, water)

    def vlak(self, stof, p, n, uv=None, water=0, tint=None):
        p = np.asarray(p, float)
        self._erbij(stof, p, np.asarray(n, float), p[:, [0, 2]] if uv is None else uv, self.r.random() if tint is None else tint, water)

    def bewaar(self, naam):
        uit, tel = [], 0
        for stof, d in sorted(self.delen.items()):
            p, n, uv, uv1, f = (np.concatenate(q) for q in d[:5])
            uit.append((stof, p, n, uv, f, uv1))
            tel += len(f)
        b = glb.schrijf(os.path.join(BRON, naam + ".glb"), naam, uit, STOF)
        print("%s: %d driehoeken, %d kB" % (naam, tel, b // 1024))
