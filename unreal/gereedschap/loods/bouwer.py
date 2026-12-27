"""Bouwen in de assen van het terrein: x = d (naar het water), y omhoog vanaf de tegels, z = a - 12 (langs de kade). Zo stonden de maten ook in Godot.

Elk stuk krijgt in uv 1 (eigen getal van 0 tot 1, nummer van zijn verf). De verf staat in VERF en gaat mee in Bron/loods_verf.json, voor Python/plas/loods.py.
"""
import json
import os
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, "..", "sluis")]
from bouw import Bouw      # noqa: E402

BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
KADE = 0.70                                          # m boven het water
NUL, LANGS, UIT = np.array([-566.6, -68.4]), np.array([-0.4132046, 0.9106383]), np.array([0.9106383, 0.4132046])
# naam: (rood, groen, blauw lineair, metaal, ruwheid)
VERF = {
    "wit": (0.72, 0.70, 0.64, 0, 0.75), "grijs": (0.135, 0.155, 0.17, 0, 0.55), "creme": (0.58, 0.50, 0.38, 0, 0.8), "rood": (0.105, 0.012, 0.009, 0, 0.42),
    "vloer": (1, 1, 1, 0, 0.6), "beton": (0.72, 0.72, 0.70, 0, 0.85), "delen": (0.30, 0.165, 0.085, 0, 0.8), "deurhout": (0.17, 0.082, 0.045, 0, 0.75), "delen_binnen": (0.32, 0.235, 0.165, 0, 0.85),
    "lak": (0.42, 0.155, 0.040, 0, 0.28), "blank": (0.62, 0.37, 0.16, 0, 0.45), "werkbank": (0.50, 0.32, 0.17, 0, 0.7), "kozijn": (0.090, 0.022, 0.013, 0, 0.5),
    "alu": (0.55, 0.56, 0.57, 1, 0.38), "zink": (0.36, 0.38, 0.39, 0.9, 0.46), "ijzer": (0.050, 0.050, 0.052, 0.8, 0.5), "roest": (0.55, 0.52, 0.50, 0.3, 0.8),
    "zwart": (0.012, 0.012, 0.013, 0, 0.6), "rubber": (0.016, 0.016, 0.017, 0, 0.85), "touw": (0.40, 0.32, 0.20, 0, 0.9), "touwblauw": (0.03, 0.10, 0.30, 0, 0.85),
    "olieblauw": (0.012, 0.045, 0.17, 0, 0.35), "brandrood": (0.46, 0.012, 0.010, 0, 0.3), "groen": (0.012, 0.070, 0.042, 0, 0.42), "geel": (0.68, 0.33, 0.010, 0, 0.42),
    "bordgroen": (0.010, 0.085, 0.035, 0, 0.5), "papier": (0.70, 0.69, 0.65, 0, 0.8), "leer": (0.085, 0.035, 0.014, 0, 0.6), "kunststof": (0.66, 0.66, 0.64, 0, 0.4),
    "zak_paars": (0.115, 0.022, 0.13, 0, 0.9), "zak_groen": (0.24, 0.33, 0.018, 0, 0.9), "zak_blauw": (0.016, 0.105, 0.29, 0, 0.9), "zak_wit": (0.52, 0.49, 0.42, 0, 0.9), "zak_rood": (0.17, 0.012, 0.012, 0, 0.9),
}
# plek op de verzamelplaat Bron/loods_beeld.jpg: links, boven, rechts, onder (0 tot 1)
PLAAT = {n: (a / 2048, b / 1536, c / 2048, d / 1536) for n, (a, b, c, d) in {
    **{"groep_%d" % i: (512 * (i % 4), 341 * (i // 4), 512 * (i % 4) + 512, 341 * (i // 4) + 341) for i in range(6)},
    "nooduit": (1024, 512, 1604, 768), "blusser": (1792, 512, 2048, 768), "klussen": (0, 768, 815, 1536)}.items()}
NR = {n: i for i, n in enumerate(VERF)}


def op_kaart(p):
    p = np.asarray(p, float)
    a, d = p[:, 2] + 12.0, p[:, 0]
    xz = NUL + a[:, None] * LANGS + d[:, None] * UIT
    return np.column_stack([xz[:, 0], p[:, 1] + KADE, xz[:, 1]])


class Loods(Bouw):
    def doos(self, stof, verf, x0, x1, y0, y1, z0, z1, af=0.0, los=False):
        """los: de foto loopt door over de stukken heen (muren, vloer); anders volgt hij de langste rib, zoals nerf."""
        h = np.diag([abs(x1 - x0) / 2, abs(y1 - y0) / 2, abs(z1 - z0) / 2])
        lang = int(np.argmax(h.diagonal()))
        self.balk(stof, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), h, None if los else lang, NR[verf], af, langs=(1, 0, 0) if los else None)

    def lat(self, stof, verf, p, q, breed, dik, op=(0, 1, 0), af=0.004):
        """Balk van p naar q; dik is de maat in de richting op."""
        p, q, op = (np.asarray(k, float) for k in (p, q, op))
        r = q - p
        e = r / np.linalg.norm(r)
        op = op - e * (op @ e)
        op /= np.linalg.norm(op)
        self.balk(stof, (p + q) / 2, (r / 2, np.cross(op, e) * breed / 2, op * dik / 2), 0, NR[verf], af)

    def rond(self, stof, verf, punten, straal, hoeken=12, **meer):
        self.buis(stof, punten, straal, hoeken, NR[verf], **meer)

    def draai(self, stof, verf, midden, as_, profiel, hoeken=32):
        """Omwentelingslichaam: profiel = [(langs de as, straal)], harde randen."""
        m, as_ = np.asarray(midden, float), np.asarray(as_, float)
        u = np.cross(as_, (0, 1, 0) if abs(as_[1]) < 0.9 else (1, 0, 0))
        u /= np.linalg.norm(u)
        v, h, tint = np.cross(as_, u), np.arange(hoeken + 1) / hoeken * 2 * np.pi, self.r.random()
        weg = 0.0
        for (l0, r0), (l1, r1) in zip(profiel, profiel[1:]):
            n2 = np.array([-(r1 - r0), l1 - l0])
            lang = np.linalg.norm(n2)
            n2 /= lang
            for i in range(hoeken):
                e = [np.cos(h[k]) * u + np.sin(h[k]) * v for k in (i, i + 1)]
                p = [m + as_ * l0 + e[0] * r0, m + as_ * l0 + e[1] * r0, m + as_ * l1 + e[1] * r1, m + as_ * l1 + e[0] * r1]
                n = [as_ * n2[0] + q * n2[1] for q in (e[0], e[1], e[1], e[0])]
                uv = [(h[i] * r0, weg), (h[i + 1] * r0, weg), (h[i + 1] * r1, weg + lang), (h[i] * r1, weg + lang)]
                houd = [0, 1, 2, 3] if r0 > 1e-6 and r1 > 1e-6 else [0, 1, 2] if r0 > 1e-6 else [0, 2, 3]
                self._erbij(stof, [p[k] for k in houd], np.array([n[k] for k in houd]), [uv[k] for k in houd], tint, NR[verf])
            weg += lang

    def plaat(self, stof, verf, p, n, uv=None):
        self.vlak(stof, p, n, uv, NR[verf])

    def foto(self, naam, p, n):
        """Een stuk van de verzamelplaat (platen.py) op een rechthoek: linksonder, rechtsonder, rechtsboven, linksboven."""
        u0, v0, u1, v1 = PLAAT[naam]
        self.vlak("loods_beeld", p, n, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)])

    def naar_kaart(self):
        """Alles van het terrein naar de kaart, voor wat vast in het level staat."""
        for d in self.delen.values():
            d[0] = [op_kaart(p) for p in d[0]]
            d[1] = [np.column_stack([q[:, 2] * LANGS[0] + q[:, 0] * UIT[0], q[:, 1], q[:, 2] * LANGS[1] + q[:, 0] * UIT[1]]) for q in d[1]]


def bewaar_verf():
    with open(os.path.join(BRON, "loods_verf.json"), "w", encoding="utf-8") as f:
        json.dump(list(VERF.values()), f)
