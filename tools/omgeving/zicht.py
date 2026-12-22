"""Wat zie je vanaf de plas? Kijkhoeken vanaf punten op het water, met de echte hoogtes (AHN DSM: huizen, dijken en bomen)."""
import math
import numpy as np
from scipy import ndimage as nd
import plek, raster as R

OOG = 2.5      # m boven het water


class Zicht:
    def __init__(self, punten=70):
        dtm = R.vul(R.ahn('dtm_05m', plek.RAND))
        dsm = R.ahn('dsm_05m', plek.RAND)
        h = np.where(np.isnan(dsm), dtm, dsm) - plek.PEIL_NAP
        n = int(plek.RAND)          # cellen van 2 m
        self.h = np.median(h.reshape(n, 4, n, 4).transpose(0, 2, 1, 3).reshape(n, n, 16), 2)      # mediaan: een enkel takje blokkeert niet
        s = R.plas_sdf(240)
        zz, xx = np.nonzero(s < -12.0)
        r = np.random.default_rng(1)
        k = r.choice(len(zz), min(punten, len(zz)), replace=False)
        self.p = np.column_stack([(xx[k] + 0.5) * 10 - 1200, (zz[k] + 0.5) * 10 - 1200]).astype(float)

    def speling(self, x, z, top):
        """Hoeveel meter van het gebouw op zijn best boven alles ervoor uitsteekt (negatief = verstopt)."""
        beste = -1e9
        for px, pz in self.p:
            d = math.hypot(x - px, z - pz)
            t = np.arange(20.0, max(d - 25.0, 21.0), 3.0)
            qx, qz = px + (x - px) * t / d, pz + (z - pz) * t / d
            b = (abs(qx) < plek.RAND - 2) & (abs(qz) < plek.RAND - 2)
            h = self.h[((qz[b] + plek.RAND) / 2).astype(int), ((qx[b] + plek.RAND) / 2).astype(int)]
            hoek = ((h - OOG) / t[b]).max() if b.any() else 0.0
            beste = max(beste, top - (OOG + hoek * d))
        return beste
