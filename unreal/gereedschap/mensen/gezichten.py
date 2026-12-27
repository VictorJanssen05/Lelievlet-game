"""Maakt van Joe een jongen, een meisje of een jonger kind: MakeHuman zegt hoe een hoofd dan verschuift, en Joe houdt zijn eigen huid, ogen en skelet.

Het hoofd van Joe wordt met een handvol vaste plekken (ogen, neus, mond, kin, oren) op dat van MakeHuman gelegd. Daar lees ik per punt de verschuiving af.
De rest van het lijf wordt per bot slanker, zodat elke houding en beweging blijft passen.
"""
import os

import numpy as np
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree

from lijfmodel import GEZICHT, MOND, OGEN, ROMP, SHIRT, SHIRT_RAND, gewrichten, zacht

DATA = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "makehuman", "mensen.npz"))
PER_MH = 0.105              # m: een eenheid van MakeHuman op de maat van Joe
HALS = 7.0                  # hoogte bij MakeHuman die blijft staan
OP_JOE = [(.0300, 1.5811, .1098), (-.0300, 1.5811, .1098), (0, 1.549, .156), (0, 1.512, .142), (0, 1.474, .110), (0, 1.488, .138), (0, 1.60, .138), (0, 1.6937, .045),
          (0, 1.361, .077), (.083, 1.5745, .0232), (-.083, 1.5745, .0232), (0, 1.6061, -.0502)]
OP_MH = [(.293, 8.22, 1.304), (-.293, 8.22, 1.304), (0, 7.805, 1.76), (0, 7.62, 1.61), (0, 7.25, 1.45), (0, 7.42, 1.57), (0, 8.40, 1.57), (0, 9.30, .31),
         (0, 6.90, .91), (.8833, 8.1645, .3894), (-.8833, 8.1645, .3894), (0, 8.2803, -.4471)]


def mh(geslacht, kind):
    """Het lijf van MakeHuman: kind 0 is volwassen, 1 ongeveer elf jaar."""
    return DATA["punten"] + (1.0 - kind) * DATA["naar_%s_young" % geslacht] + kind * DATA["naar_%s_child" % geslacht]


MAN = mh("male", 0.0).astype("f8")
KOP = DATA["huid"][MAN[DATA["huid"]][:, 1] > 6.0]
_naar_mh = RBFInterpolator(np.array(OP_JOE), np.array(OP_MH), kernel="linear", degree=1, smoothing=1e-4)
_naar_joe = RBFInterpolator(np.array(OP_MH), np.array(OP_JOE), kernel="linear", degree=1, smoothing=1e-3)
_boom = cKDTree(MAN[KOP])
_hals = np.abs(MAN[KOP][:, 1] - HALS) < 0.15


class Vorm:
    """kracht: hoe ver hij van Joe af gaat, 1 is precies wat MakeHuman zegt. slank: hoe dun de rest van zijn lijf is, 1 is als Joe.
    fris: grotere ogen, een kleinere neus en een smallere kaak, 0 tot 1."""

    def __init__(self, geslacht="male", kind=0.0, kracht=1.0, slank=1.0, schouder=0.0, buste=0.0, fris=0.0):
        self.lijf = mh(geslacht, kind)
        self.slank, self.schouder, self.buste, self.fris = slank, schouder, buste, fris
        d = (self.lijf - MAN)[KOP]
        self.weg = (d - d[_hals].mean(0)) * kracht
        self.los = d[_hals].mean(0)
        self.boom = cKDTree(self.lijf[KOP])

    def _hoofd(self, p):
        ver, i = _boom.query(_naar_mh(p), k=16)
        w = np.exp(-(ver / 0.13) ** 2) + 1e-9
        w /= w.sum(1, keepdims=True)
        return (self.weg[i] * w[..., None]).sum(1) * PER_MH * zacht(1.33, 1.45, p[:, 1])[:, None] + self._frisser(p) * self.fris

    def _frisser(self, p):
        """Een jonger en zachter gezicht dan MakeHuman ervan maakt: Joe heeft een zware kaak en diepe ogen."""
        weg = np.zeros_like(p)

        def om(plek, straal, maat):
            d = p - np.array(plek)
            return d * (np.array(maat) - 1.0) * np.exp(-((d / np.array(straal)) ** 2).sum(1))[:, None]
        for s in (-1, 1):
            weg += om((s * 0.030, 1.581, 0.115), (0.022, 0.017, 0.040), (1.20, 1.28, 1.10))
            boog = np.exp(-((p[:, 0] - s * 0.020) / 0.016) ** 2 - ((p[:, 1] - 1.599) / 0.010) ** 2) * (p[:, 2] > 0.08)
            weg[:, 1] += 0.0045 * boog      # de wenkbrauwen van binnen hoger: minder boos
            weg[:, 2] -= 0.0040 * boog
            buiten = np.exp(-((p[:, 0] - s * 0.047) / 0.016) ** 2 - ((p[:, 1] - 1.600) / 0.012) ** 2) * (p[:, 2] > 0.06)
            weg[:, 1] -= 0.0015 * buiten
        weg += om((0.0, 1.552, 0.130), (0.024, 0.020, 0.040), (0.78, 0.92, 0.80))
        weg += om((0.0, 1.512, 0.130), (0.024, 0.012, 0.030), (0.98, 1.16, 1.06))
        kaak = zacht(1.535, 1.485, p[:, 1]) * zacht(1.42, 1.46, p[:, 1])
        weg[:, 0] -= p[:, 0] * 0.13 * kaak * zacht(-0.03, 0.05, p[:, 2])
        kin = np.exp(-(p[:, 0] / 0.03) ** 2 - ((p[:, 1] - 1.480) / 0.014) ** 2) * (p[:, 2] > 0.08)
        weg[:, 1] += 0.0045 * kin
        weg[:, 2] -= 0.0030 * kin
        return weg

    def zet(self, nr, deel):
        """De punten van deel nr (lijfmodel.py) in deze vorm."""
        p = deel.p
        if nr in (OGEN, MOND):      # ogen en gebit houden hun vorm, alleen plek en maat veranderen
            uit = p.copy()
            for kant in ([p[:, 0] > 0, p[:, 0] <= 0] if nr == OGEN else [np.ones(len(p), bool)]):
                a, b = p[kant], p[kant] + self._hoofd(p[kant])
                ma, mb = a.mean(0), b.mean(0)
                uit[kant] = mb + (a - ma) * (((a - ma) * (b - mb)).sum() / ((a - ma) ** 2).sum())
            return uit
        return self._dunner(p + self._hoofd(p), deel) if nr != GEZICHT else self._dunner(p + self._hoofd(p), deel, True)

    def _dunner(self, p, deel, gezicht=False):
        j = gewrichten()
        eind = {0: 7, 7: 8, 8: 17, 1: 2, 2: 3, 4: 5, 5: 6, 10: 11, 11: 12, 20: 21, 21: 22, 17: 18}
        w = deel.gewicht / deel.gewicht.sum(1, keepdims=True)
        uit = np.zeros_like(p)
        for b in range(len(j)):
            deel_van = np.where(deel.bot == b, w, 0.0).sum(1)
            if not deel_van.any():
                continue
            nieuw = p.copy()
            f = self.slank
            if b in (0, 7, 8, 9, 19):      # de romp: om zijn eigen as, de armen gaan straks een stukje naar binnen
                nieuw[:, 0] *= f + (1.0 - f) * 0.35
                nieuw[:, 2] = -0.01 + (p[:, 2] + 0.01) * (f + (1.0 - f) * 0.3)
            elif b in eind:
                a, as_ = j[b], j[eind[b]] - j[b]
                op = a + np.outer(np.clip((p - a) @ as_ / (as_ @ as_), 0.0, 1.0), as_)
                hoeveel = f if b != 17 else 1.0 - (1.0 - f) * (1.0 if self.buste else 0.8)
                nieuw = op + (p - op) * hoeveel
            uit += nieuw * deel_van[:, None]
        # smallere schouders: de bovenarm schuift naar binnen en komt bij de elleboog weer uit op zijn oude plek
        naar = zacht(1.17, 1.36, p[:, 1]) * zacht(0.05, 0.17, np.abs(p[:, 0]))
        uit[:, 0] -= np.sign(p[:, 0]) * self.schouder * naar
        if self.buste:
            voor = zacht(0.02, 0.07, p[:, 2])
            for s in (-0.07, 0.07):
                uit[:, 2] += self.buste * voor * np.exp(-((p[:, 0] - s) / 0.05) ** 2 - ((p[:, 1] - 1.235) / 0.055) ** 2)
            uit[:, [0, 2]] *= (1.0 - 0.09 * np.exp(-((p[:, 1] - 1.08) / 0.07) ** 2) * (np.abs(p[:, 0]) < 0.2))[:, None]
        return uit

    def haar_plek(self, q):
        """Van MakeHuman met deze vorm naar Joe met deze vorm."""
        _, i = self.boom.query(q, k=8)
        weg = (self.weg[i]).mean(1)
        return _naar_joe(q - ((self.lijf - MAN)[KOP][i]).mean(1)) + weg * PER_MH
