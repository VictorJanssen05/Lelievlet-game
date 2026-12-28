"""Maakt Bron/groei_paars.glb, groei_wit.glb en groei_geel.glb: kattenstaart, margriet en boterbloem met losse bloemblaadjes.

    python3 unreal/gereedschap/grond/bloemen.py      (na export.gd, die er gladde kegels en plaatjes voor neerzet)
Breedtes in m; de hoogte is ongeveer 1 en wordt pas bij het neerzetten echt (kattenstaart rond 80 cm, de andere rond 50 cm). HOOG is de hoogte waar de
verhoudingen voor gemaakt zijn. Maten: aar 15 tot 35 cm lang met bloemetjes van 1,5 tot 2 cm; margriet 4 tot 5 cm breed, boterbloem 2 tot 3 cm.
uv: hoogte in de plant (voor de wind), en welk deel het is: 0 groen, 0.5 hart, 1 bloemblad (materiaal in Python/plas/groei.py).
"""
import os
import numpy as np

import glb
from riet import BRON, richting

GROEN, HART, BLOEM = 0.0, 0.5, 1.0
OP = np.array([0.0, 1.0, 0.0])


class Plant:
    def __init__(self, hoog):
        self.hoog, self.V, self.N, self.U, self.F = hoog, [], [], [], []

    def drie(self, punten, normaal, deel, h):
        n = len(self.V)
        self.V += [np.array([p[0], p[1] / self.hoog, p[2]]) for p in punten]
        self.N += [normaal / np.linalg.norm(normaal)] * 3
        self.U += [(h, deel)] * 3 if np.isscalar(h) else [(q, deel) for q in h]
        self.F.append((n, n + 1, n + 2))

    def steel(self, voet, top, dik):
        """Drie smalle vlakken die naar boven toe spits worden."""
        h = min(top[1] / self.hoog, 1.0)
        for i in range(3):
            a, b = richting(i * 2.0944), richting((i + 1) * 2.0944)
            self.drie((voet + a * dik, voet + b * dik, top), a + b, GROEN, (0.0, 0.0, h))

    def blad(self, plek, uit, lang, breed):
        """Smal blad: schuin omhoog en aan het eind omgebogen."""
        dwars, h = np.cross(uit, OP) * breed / 2, min(plek[1] / self.hoog, 1.0)
        midden, punt = plek + uit * lang * 0.5 + OP * lang * 0.30, plek + uit * lang + OP * lang * 0.18
        n = OP + uit * -0.4
        self.drie((plek, midden - dwars, midden + dwars), n, GROEN, h)
        self.drie((midden - dwars, punt, midden + dwars), n, GROEN, h)

    def bloem(self, plek, kant, straal, bladen, smal, hart, komt):
        """Bloemblaadjes rond kant (de richting waar de bloem naar kijkt). komt: hoe ver de punten naar voren staan."""
        a = np.cross(kant, OP if abs(kant[1]) < 0.9 else richting(0.0))
        a /= np.linalg.norm(a)
        b, h = np.cross(kant, a), min(plek[1] / self.hoog, 1.0)
        rond = lambda q, r, voor=0.0: plek + (a * np.cos(q) + b * np.sin(q)) * r + kant * voor
        for i in range(bladen):
            q = 2 * np.pi * i / bladen
            if bladen < 5:      # een klein bloemetje in een aar: een driehoek per blad is genoeg
                self.drie((plek, rond(q - smal, straal, komt), rond(q + smal, straal, komt)), kant, BLOEM, h)
                continue
            l, r, top = rond(q - smal, straal * 0.72, komt * 0.7), rond(q + smal, straal * 0.72, komt * 0.7), rond(q, straal, komt)
            self.drie((plek, l, r), kant, BLOEM, h)
            self.drie((l, top, r), kant, BLOEM, h)
        for i in range(5 if hart else 0):
            self.drie((plek + kant * hart * 0.6, rond(i * 1.2566, hart, hart * 0.2), rond((i + 1) * 1.2566, hart, hart * 0.2)), kant, HART, h)

    def schrijf(self, naam):
        n = glb.schrijf(os.path.join(BRON, 'groei_%s.glb' % naam), 'groei_' + naam, [(naam, *(np.array(q, t) for q, t in ((self.V, '<f4'), (self.N, '<f4'), (self.U, '<f4'), (self.F, '<u4'))))])
        print('groei_%s: %d driehoeken, %d kB, tot %.2f hoog' % (naam, len(self.F), n // 1024, np.array(self.V)[:, 1].max()))


def kattenstaart(r):
    p = Plant(0.8)
    for _ in range(6):
        voet, h = richting(r.uniform(0, 6.28)) * 0.17 * np.sqrt(r.random()), r.uniform(0.62, 1.05)
        top = voet + richting(r.uniform(0, 6.28)) * 0.05 + OP * h
        langs, aar, draai = lambda t: voet + (top - voet) * t, r.uniform(0.52, 0.66), r.uniform(0, 6.28)
        p.steel(voet, top, 0.004)
        for k in range(7):      # twee aan twee tegenover elkaar, steeds een kwart gedraaid
            for kant in (0.0, np.pi):
                p.blad(langs(0.12 + (aar - 0.12) * k / 6.5), richting(draai + k * np.pi / 2 + kant), 0.085 * (1.0 - 0.06 * k), 0.017)
        lagen = int((1.0 - aar) * h / 0.021)
        for k in range(lagen):
            t = k / lagen
            for i in range(4):
                uit = richting(draai + k * 0.9 + i * np.pi / 2 + r.uniform(-0.3, 0.3)) + OP * r.uniform(0.1, 0.6)
                uit /= np.linalg.norm(uit)
                p.bloem(langs(aar + (1 - aar) * t) + uit * 0.011 * (1.15 - t), uit, 0.0125 * (1.12 - 0.72 * t) * r.uniform(0.85, 1.15), 4, 0.42, 0.0, 0.004)
    p.schrijf('paars')


def weidebloem(r, naam, stelen, straal, bladen, smal, hart, komt):
    p = Plant(0.5)
    for _ in range(stelen):
        voet, h = richting(r.uniform(0, 6.28)) * 0.19 * np.sqrt(r.random()), r.uniform(0.34, 0.56)
        top = voet + richting(r.uniform(0, 6.28)) * 0.05 + OP * h
        p.steel(voet, top, 0.003)
        for k in range(4):
            p.blad(voet + (top - voet) * (0.06 + 0.17 * k), richting(r.uniform(0, 6.28)), 0.07 - 0.01 * k, 0.014)
        kant = OP + richting(r.uniform(0, 6.28)) * r.uniform(0.1, 0.5)
        p.bloem(top, kant / np.linalg.norm(kant), straal * r.uniform(0.85, 1.1), bladen, smal, hart, komt)
    p.schrijf(naam)


if __name__ == '__main__':
    kattenstaart(np.random.default_rng(5))
    weidebloem(np.random.default_rng(6), 'wit', 6, 0.024, 13, 0.20, 0.008, 0.0)
    weidebloem(np.random.default_rng(7), 'geel', 7, 0.014, 5, 0.52, 0.004, 0.006)
