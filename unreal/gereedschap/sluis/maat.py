"""Maten van de twee sluizen van de vaarroute. De plekken komen uit Bron/route.json, de hoogten horen bij zeilkern/route/sluizen.h en spel/vlet_sluis.cpp.

Assen van een sluis: l = langs de kolk vanaf de deuren aan de Boezem, d = dwars (+ is de kant van het sluishuis), y = hoogte boven de plas.
"""
import copy
import json
import os

import numpy as np

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "LelievletUnreal", "Bron")
PLAS, BOEZEM, SCHIE = 0.0, 1.35, 1.95      # m, de drie waterstanden
DEUR_ONDER, BODEM = -1.8, -2.4             # m
DEKSTEEN = 0.19                            # m dik
HOEK = 0.32                                # rad: zo schuin staan de dichte deuren; HOEK in zeilkern/route/sluizen.cpp
KAS = 0.42                                 # m: zo diep is de nis in de muur waar een open deur in valt
TOT = 15.5                                 # m voorbij de deur aan de plas: zover lopen de muren onder de Langepadbrug door

# De echte maten (waterkaart.net, Wikipedia): Kralingseverlaat 25 x 4,00 m, Bergsluis 85 x 5,90 m. Godot tekent ze iets anders; opmaat.py zet ze goed.
HALF = (2.0, 2.95)                         # m: half zo breed als de kolk
LANG = 25.0 + HALF[0] / np.cos(HOEK)       # m van deur tot deur: 25 m voor de boten, en de deuren aan de plas draaien naar binnen
GODOT_LANG = 28.6435                       # m: zo lang komt het Kralingseverlaat uit Godot
STEIGER = ((-5.3, 6.2), (-26.4, 3.95), (-38.0, 4.4))      # wachtsteiger aan de Boezem, tegen de oever: langs en dwars in de assen van godot()
STEIGER_BREED = 1.2                        # m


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

    def godot(self):
        """De assen van de kolk zoals hij uit Godot komt. Wat naast de sluis staat blijft daarmee op zijn plek, zoals het sluishuis."""
        s = copy.copy(self)
        if not self.nr:
            s.a, s.lang = self.b - self.r * GODOT_LANG, GODOT_LANG
        return s

    def assen(self):
        """Langs, omhoog en dwars als richtingen in het spel."""
        return np.array([[self.r[0], 0.0, self.r[1]], [0.0, 1.0, 0.0], [self.q[0], 0.0, self.q[1]]])

    def nissen(self):
        """Van en tot waar langs de kolk een open deur in de muur valt."""
        n = self.blad + 0.18
        return [(-n, 0.16), (self.lang - n, self.lang + 0.16)] if self.hoog < 0 else [(-0.16, n), (self.lang - 0.16, self.lang + n)]


def sluizen():
    return [Sluis(0, 2.2, 2.15, (5.0 + GODOT_LANG - LANG, 2.6), (3.92, 4.82), -1, (BOEZEM, PLAS)), Sluis(1, 2.6, 2.5, (4.0, 6.1), (1.95, 2.85), 1, (BOEZEM, SCHIE))]
