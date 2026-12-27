"""Maten van de twee sluizen van de vaarroute. De plekken komen uit Bron/route.json, de hoogten horen bij zeilkern/route/sluizen.h en spel/vlet_sluis.cpp.

Assen van een sluis: l = langs de kolk vanaf de deuren aan de Boezem, d = dwars (+ is de kant van het sluishuis), y = hoogte boven de plas.
"""
import json
import os

import numpy as np

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "LelievletUnreal", "Bron")
PLAS, BOEZEM, SCHIE = 0.0, 1.35, 1.95      # m, de drie waterstanden
DEUR_ONDER, BODEM = -1.8, -2.4             # m
DEKSTEEN = 0.19                            # m dik
HOEK = 0.32                                # rad: zo schuin staan de dichte deuren; HOEK in zeilkern/route/sluizen.cpp
KAS = 0.42                                 # m: zo diep is de nis in de muur waar een open deur in valt


class Sluis:
    def __init__(self, nr, kade, deur_boven, uit, breed, hoog_zijde, buiten):
        with open(os.path.join(BRON, "route.json"), encoding="utf-8") as f:
            s = json.load(f)["sluizen"][nr]
        self.nr, self.half, self.kade, self.deur_boven = nr, s["half"], kade, deur_boven
        self.a, self.b = np.array(s["a"]), np.array(s["b"])
        self.lang = float(np.linalg.norm(self.b - self.a))
        self.r = (self.b - self.a) / self.lang
        self.q = np.array([self.r[1], -self.r[0]])
        self.voor, self.voorbij = uit      # m: zo ver steken de muren uit voor en voorbij de deuren
        self.breed = breed                 # m kade aan de kant d < 0 en d > 0
        self.hoog = hoog_zijde             # -1: het hoge water staat aan de kant van a
        self.buiten = buiten               # waterstand voor deur a en voorbij deur b
        self.blad = self.half / np.cos(HOEK)

    def plek(self, l, d, y):
        p = self.a + self.r * l + self.q * d
        return np.array([p[0], y, p[1]])

    def assen(self):
        """Langs, omhoog en dwars als richtingen in het spel."""
        return np.array([[self.r[0], 0.0, self.r[1]], [0.0, 1.0, 0.0], [self.q[0], 0.0, self.q[1]]])

    def nissen(self):
        """Van en tot waar langs de kolk een open deur in de muur valt."""
        n = self.blad + 0.18
        return [(-n, 0.16), (self.lang - n, self.lang + 0.16)] if self.hoog < 0 else [(-0.16, n), (self.lang - 0.16, self.lang + n)]


def sluizen():
    return [Sluis(0, 2.2, 2.15, (5.0, 2.6), (3.7, 4.6), -1, (BOEZEM, PLAS)), Sluis(1, 2.6, 2.5, (4.0, 4.0), (2.4, 2.4), 1, (BOEZEM, SCHIE))]
