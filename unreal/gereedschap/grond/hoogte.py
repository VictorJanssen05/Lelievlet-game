"""Hoogte van het land en van de bodem onder water, op een rooster van 2 m."""
import json, os, struct, zlib
import numpy as np
from scipy import ndimage as nd

import plek
import raster as R

N = 1201
RAND = 0.24      # m boven het water: tot net onder de bovenkant van de beschoeiing
OEVER = 12.0     # m van het water: alleen hier houden we het land boven water; de polders verderop liggen echt lager dan de plas
KANT = 1.3       # m onder water: zo diep begint de bodem bij de beschoeiing


def _fijn():
    b = open(os.path.join(plek.UIT, 'hoogte.bin'), 'rb').read()
    n = struct.unpack('<I', b[4:8])[0]
    w = json.loads(b[8:8 + n])['delen'][0]['fijn']
    return np.frombuffer(zlib.decompress(b[8 + n:])[w[1]:w[1] + w[2]], '<f4').reshape(N, N).astype(np.float64)


class Hoogte:
    def __init__(self, terrein):
        """terrein: vlak van het erf van Maasgroep 18; dat heeft zijn eigen grond, dus daar blijft deze eronder."""
        import shapely
        h = _fijn()
        self.s4 = R.plas_sdf(4800)
        k = np.minimum(np.arange(N) * 4, 4799)
        s = self.s4[np.ix_(k, k)]
        nat = s < 0.6      # vlak bij de oever loopt het rooster al omlaag: neem de eerste echte hoogte erachter
        i = nd.distance_transform_edt(nat, return_distances=False, return_indices=True)
        self.land = np.where(s < OEVER, np.maximum(h[tuple(i)], RAND), h)
        self.bodem = np.minimum(h, -KANT)
        x, z = np.meshgrid(np.arange(N) * 2.0 - 1200, np.arange(N) * 2.0 - 1200)
        op = shapely.contains_xy(terrein.buffer(1.0), x, z)
        self.land[op] = np.minimum(self.land[op], 0.38)

    def sdf(self, p):
        q = np.clip(((np.asarray(p) + 1200) * 2).astype(int), 0, 4799)
        return self.s4[q[:, 1], q[:, 0]]

    def grof(self, grof_cel):
        """Naast grote cellen (4 m) liggen de tussenpunten precies op hun rand, anders zitten daar kieren."""
        bij = np.zeros((N, N), bool)
        for a in (0, 1, 2):
            for b in (0, 1, 2):
                bij[a:a + 2 * 600:2, b:b + 2 * 600:2] |= grof_cel
        for h in (self.land, self.bodem):
            g = h[::2, ::2]
            z = nd.zoom(g, (N / 601, N / 601), order=1, grid_mode=False)
            z[::2, ::2] = g
            z[1::2, ::2] = (g[:-1] + g[1:]) / 2
            z[::2, 1::2] = (g[:, :-1] + g[:, 1:]) / 2
            z[1::2, 1::2] = (g[:-1, :-1] + g[1:, :-1] + g[:-1, 1:] + g[1:, 1:]) / 4
            h[bij] = z[bij]

    @staticmethod
    def op(h, p):
        """Hoogte en normaal op punten (x, z)."""
        q = np.clip((p + 1200) / 2, 0, N - 1.000001)
        i = q.astype(int)
        f = q - i
        a, b, c, d = h[i[:, 1], i[:, 0]], h[i[:, 1], i[:, 0] + 1], h[i[:, 1] + 1, i[:, 0]], h[i[:, 1] + 1, i[:, 0] + 1]
        y = (a * (1 - f[:, 0]) + b * f[:, 0]) * (1 - f[:, 1]) + (c * (1 - f[:, 0]) + d * f[:, 0]) * f[:, 1]
        gz, gx = Hoogte.helling(h)
        k = np.round(q).astype(int)
        n = np.column_stack([-gx[k[:, 1], k[:, 0]], np.ones(len(p)), -gz[k[:, 1], k[:, 0]]])
        return y, n / np.linalg.norm(n, axis=1)[:, None]

    _h = {}

    @staticmethod
    def helling(h):
        if id(h) not in Hoogte._h:
            Hoogte._h[id(h)] = np.gradient(h, 2.0)
        return Hoogte._h[id(h)]
