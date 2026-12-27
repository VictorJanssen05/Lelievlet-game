"""Neerzetten op het terrein van de zeilschool: gewoon in x en z van het spel, met de hoogte van de grond eronder."""
import os
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, "..", q) for q in ("haventerrein", "sluis", "steigers", "grond")]

import soortkaart      # noqa: E402
from kade import Kade      # noqa: E402
from terreinplek import KADE, Terrein      # noqa: E402


class Assen:
    """Zoals Assen in haventerrein/terreinplek.py, zodat alles wat daar gemaakt wordt hier ook werkt: d = x, a = z. Na zet() is KADE de grond op die plek."""
    nr, kade = 0, KADE

    def __init__(self):
        self.gebied, self.grond = soortkaart.harderhaven(), KADE

    def land(self, x, z):
        return float(self.gebied.land(np.array([x]), np.array([z]))[0])

    def zet(self, x, z, y=None):
        self.grond = self.land(x, z) if y is None else y

    def plek(self, d, a, y):
        return np.array([d, y - KADE + self.grond, a])

    def assen(self):
        return np.eye(3)

    def draai(self, graden):
        return float(graden)


class School(Terrein):
    def __init__(self):
        Kade.__init__(self, Assen())
