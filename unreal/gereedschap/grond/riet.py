"""Maakt Bron/groei_riet.glb: een pol riet zoals in de zomer, met dunne stengels, smalle bladeren die doorbuigen en een losse, hangende pluim.

    python3 unreal/gereedschap/grond/riet.py      (na export.gd, die er een grovere pol neerzet)
Breedtes in m; de hoogte is 1 en wordt pas bij het neerzetten echt (ongeveer 2 m). Maten: stengel 5 tot 8 mm, blad 20 tot 45 cm lang en 1 tot 3 cm breed
(gewoon riet, Phragmites australis); hier aan de dikke kant, want een pol staat voor een stuk van 20 bij 20 cm of meer.
uv: hoogte in de plant (voor de wind), en welk deel het is: 0 stengel, 0.5 blad, 1 pluim (materiaal in Python/plas/groei.py).
"""
import os
import numpy as np

import glb

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'LelievletUnreal', 'Bron')
STENGELS, BLADEREN, SLIERTEN = 11, 5, 10
STRAAL = 0.42                       # m: hoe breed de pol is
HOOG = 2.0                          # m: hoogte waar de verhoudingen voor gemaakt zijn
STENGEL, BLAD = 0.005, 0.026        # m: straal van de stengel en breedte van het blad
WIND = np.array([0.86, 0.0, 0.51])  # de bladeren en pluimen waaien meestal deze kant op


def richting(a):
    return np.array([np.cos(a), 0.0, np.sin(a)])


class Pol:
    def __init__(self):
        self.V, self.N, self.U, self.F = [], [], [], []

    def lint(self, midden, dwars, breed, hoogtes, deel):
        """Een smalle strook langs de punten midden, met een spitse punt."""
        n = len(self.V)
        for m, b, h in zip(midden, breed, hoogtes):
            for kant in ((-1, 1) if b > 0 else (0,)):
                self.V.append(m + dwars * b / 2 * kant)
                self.U.append((h, deel))
        k = len(midden) - 1
        for i in range(k - 1):
            a = n + 2 * i
            self.F += [(a, a + 1, a + 3), (a, a + 3, a + 2)]
        a = n + 2 * (k - 1)
        self.F.append((a, a + 1, a + 2))
        vlak = np.cross(dwars, midden[1] - midden[0])
        vlak = vlak / max(np.linalg.norm(vlak), 1e-6)
        self.N += [vlak * np.sign(vlak[1] or 1.0)] * (len(self.V) - n)

    def stengel(self, voet, top, buig, h):
        n = len(self.V)
        for t in (0.0, 0.5, 1.0):
            m = voet + (top - voet) * t - buig * t * (1 - t)
            for i in range(3):
                r = richting(i * 2 * np.pi / 3)
                self.V.append(m + r * STENGEL * (1.0 - 0.45 * t))
                self.N.append(r)
                self.U.append((h * t, 0.0))
        for a in (n, n + 3):
            for i in range(3):
                j = (i + 1) % 3
                self.F += [(a + i, a + 3 + i, a + 3 + j), (a + i, a + 3 + j, a + j)]


def pol(r):
    p = Pol()
    for s in range(STENGELS):
        voet = richting(r.uniform(0, 2 * np.pi)) * STRAAL * np.sqrt(r.random())
        h = r.uniform(0.70, 0.98)
        over = richting(r.uniform(0, 2 * np.pi)) * r.uniform(0.02, 0.10) + WIND * 0.05
        top, buig = voet + over + [0, h * HOOG, 0], over * 0.6
        langs = lambda t: voet + (top - voet) * t - buig * t * (1 - t)
        p.stengel(voet, top, buig, h)
        kant = r.uniform(0, 2 * np.pi)
        for b in range(BLADEREN):
            t = 0.28 + 0.62 * (b + r.uniform(0.1, 0.9)) / BLADEREN
            uit = richting(kant + np.pi * b + r.uniform(-0.5, 0.5)) + WIND * 0.45
            uit /= np.linalg.norm(uit)
            lang, op = r.uniform(0.26, 0.46), r.uniform(0.7, 1.3)      # eerst schuin omhoog, dan omgebogen
            w = np.array([0.0, 0.35, 0.72, 1.0])
            m = [langs(t) + uit * lang * q * 0.9 + np.array([0, lang * (op * q - (op + r.uniform(-0.1, 0.25)) * q * q * 0.95), 0]) for q in w]
            p.lint(m, np.cross(uit, [0, 1, 0]), BLAD * r.uniform(0.75, 1.1) * np.array([0.55, 1.0, 0.7, 0.0]), [h * t] * 4, 0.5)
        if s % 4 != 3:      # niet elke stengel bloeit
            for a in range(SLIERTEN):
                q = (a + 0.5) / SLIERTEN
                v = top + np.array([0, 0.17 * q - 0.05, 0])
                uit = richting(r.uniform(0, 2 * np.pi)) * 0.7 + WIND
                uit /= np.linalg.norm(uit)
                lang = r.uniform(0.09, 0.15) * (1.15 - 0.6 * q)
                m = [v, v + uit * lang * 0.5 + [0, lang * 0.55, 0], v + uit * lang + [0, lang * 0.35, 0]]
                p.lint(m, np.cross(uit, [0, 1, 0]), [0.004, 0.011, 0.0], [h] * 3, 1.0)
    V = np.array(p.V)
    V[:, 1] /= HOOG
    return V, np.array(p.N), np.array(p.U, float), np.array(p.F)


if __name__ == '__main__':
    V, N, U, F = pol(np.random.default_rng(6))
    b = glb.schrijf(os.path.join(BRON, 'groei_riet.glb'), 'groei_riet', [('riet', V, N, U, F)])
    print(len(F), 'driehoeken,', b, 'bytes, hoogte', V[:, 1].max().round(2))
