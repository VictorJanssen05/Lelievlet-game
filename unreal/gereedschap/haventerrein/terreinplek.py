"""Maten en assen van het haventerrein van Maasgroep 18 en Stella Maris, zoals scripts/world/maasgroep_site.gd ze heeft.

d = haaks op de kade (+ is het water op, de rand van de kade ligt op 0), a = langs de kade (+ is naar het zuiden), y = hoogte boven het water.
Omrekenen van de luchtfoto: x = RD-x - 95044, z = 438938 - RD-y. Het terrein in het spel is langs de kade iets langer dan in het echt, dus
kijk op de foto naar wat ernaast staat en niet alleen naar de meters.
"""
import os
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, "..", "sluis"), os.path.join(HIER, "..", "steigers")]

from kade import Kade      # noqa: E402

A0, A1, D0 = -34.0, 44.0, -52.0            # noordrand, zuidrand, kant van het Langepad
KADE, DEK = 0.70, 0.69                     # bovenkant van de tegels en van de steigers
INHAM = (18.5, 22.5, -14.0)                # het haventje met de helling: van a, tot a, kop
GRENS, HAAG = 1.8, 29.45                   # Stella Maris | Maasgroep 18 | de watersportvereniging
STEIGERS = (-12.3, 12.0)                   # a van de twee steigers, 1,8 m breed
BOLDERS = (-20.0, -9.0, -4.0, 3.0, 8.5, 14.5, 25.5, 34.0)
HEKKEN = [(GRENS, D0, GRENS, -47.0), (GRENS, -9.4, GRENS, -0.6), (16.0, -47.0, 18.4, -47.0), (21.6, -47.0, 22.0, -47.0), (A0, D0, -4.0, D0), (-1.5, D0, GRENS, D0),
          (HAAG, -47.0, 33.0, -47.0), (36.0, -47.0, A1, -47.0)]      # (a, d, a, d)


class Assen:
    """Doet zich voor als een sluis (sluis/maat.py), dan werken blok, pijp en boei van sluis/kade.py ook hier."""
    nr, kade = 18, KADE
    # richting van d en van a in het spel (x, z), en waar a = 0, d = 0 ligt
    r, q = np.array([0.91063378, 0.41321437]), np.array([-0.41321437, 0.91063378])
    o = np.array([-566.59985, -68.39957])

    def plek(self, d, a, y):
        p = self.o + self.r * d + self.q * a
        return np.array([p[0], y, p[1]])

    def assen(self):
        return np.array([[self.r[0], 0.0, self.r[1]], [0.0, 1.0, 0.0], [self.q[0], 0.0, self.q[1]]])

    def draai(self, graden):
        """Draaiing in het spel (rotation.y) van iets dat `graden` gedraaid staat ten opzichte van d."""
        return float(graden - np.degrees(np.arctan2(self.r[1], self.r[0])))


class Terrein(Kade):
    def __init__(self):
        super().__init__(Assen())

    def scheef(self, stof, midden, halven, graden, **k):
        """Blok om (d, a, y) dat om de staande as gedraaid staat. halven: half langs, half omhoog, half dwars."""
        h = np.radians(graden)
        e = self.e
        langs, dwars = e[0] * np.cos(h) + e[2] * np.sin(h), e[2] * np.cos(h) - e[0] * np.sin(h)
        self.balk(stof, self.s.plek(*midden), np.array([langs * halven[0], e[1] * halven[1], dwars * halven[2]]), **k)
